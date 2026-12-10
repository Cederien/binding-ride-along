#include "PCH.h"

#include "src/RideAlong.h"

namespace RideAlong
{
	namespace
	{
		struct Pin
		{
			RE::ObjectRefHandle passenger;
			RE::ObjectRefHandle horse;
			RE::FormID          passengerID{ 0 };
			RE::FormID          horseID{ 0 };
			RE::NiPoint3        saddle{};  // SaddleBone in the horse's frame: x right, y forward, z up
			float               forward{ 0.0f };
			float               up{ 0.0f };
			std::uint32_t       addedHorseFlags{ 0 };  // controller bits we set on the horse
			// live SaddleBone lookup, refreshed when the horse's 3D changes
			RE::NiPointer<RE::NiAVObject> horseRoot;
			RE::NiPointer<RE::NiAVObject> saddleBone;
		};

		constexpr float kFallbackSaddleHeight = 118.0f;

		constexpr std::uint32_t kHorseFlags =
			static_cast<std::uint32_t>(RE::CHARACTER_FLAGS::kNotPushable);

		std::recursive_mutex g_lock;  // MoveHavok could re-enter from inside a pin
		std::vector<Pin>  g_pins;
		std::atomic<bool> g_active{ false };
		thread_local bool g_inPin{ false };
		std::thread::id   g_mainThread{};
		std::atomic<int>  g_passengerUpdating{ 0 };  // pinned passengers inside their own Update right now

		// Skyrim heading: 0 = north (+Y), clockwise. forward = (sin h, cos h), right = (cos h, -sin h).
		RE::NiPoint3 ToLocal(const RE::NiPoint3& a_delta, float a_heading)
		{
			const float s = std::sin(a_heading);
			const float c = std::cos(a_heading);
			return { a_delta.x * c - a_delta.y * s, a_delta.x * s + a_delta.y * c, a_delta.z };
		}

		RE::NiPoint3 ToWorld(const RE::NiPoint3& a_base, float a_heading, const RE::NiPoint3& a_local)
		{
			const float s = std::sin(a_heading);
			const float c = std::cos(a_heading);
			return { a_base.x + a_local.x * c + a_local.y * s,
				a_base.y - a_local.x * s + a_local.y * c,
				a_base.z + a_local.z };
		}

		std::uint32_t AddControllerFlags(RE::Actor* a_actor, std::uint32_t a_bits)
		{
			auto* cc = a_actor ? a_actor->GetCharController() : nullptr;
			if (!cc) {
				return 0;
			}
			const auto old = static_cast<std::uint32_t>(cc->flags.underlying());
			const auto added = a_bits & ~old;
			if (added) {
				cc->flags = static_cast<RE::CHARACTER_FLAGS>(old | a_bits);
			}
			return added;
		}

		void RemoveControllerFlags(RE::Actor* a_actor, std::uint32_t a_bits)
		{
			auto* cc = a_actor && a_bits ? a_actor->GetCharController() : nullptr;
			if (!cc) {
				return;
			}
			const auto old = static_cast<std::uint32_t>(cc->flags.underlying());
			cc->flags = static_cast<RE::CHARACTER_FLAGS>(old & ~a_bits);
		}

		RE::Actor* AsActor(const RE::NiPointer<RE::TESObjectREFR>& a_ref)
		{
			return a_ref ? a_ref->As<RE::Actor>() : nullptr;
		}

		bool IsPinnedPassenger(RE::FormID a_id)
		{
			if (!g_active.load(std::memory_order_acquire)) {
				return false;
			}
			std::scoped_lock lock(g_lock);
			return std::ranges::any_of(g_pins, [&](const Pin& p) { return p.passengerID == a_id; });
		}

		// Same technique as SexLab P+ (CollisionHandler, PR #84): take the passenger's character
		// controller out of the Havok world, as the engine does for ragdolls. Without this the
		// capsule fights the per-frame pin (jitter) and shoves the horse (drift).
		void ZeroControllerMotion(RE::Actor* a_actor, bool a_locking)
		{
			auto* cc = a_actor->GetCharController();
			if (!cc) {
				return;
			}
			const RE::hkVector4 zero{};
			cc->SetLinearVelocityImpl(zero);
			cc->outVelocity = zero;
			cc->initialVelocity = zero;
			cc->velocityMod = zero;
			cc->pushDelta = zero;
			cc->surfaceInfo.surfaceVelocity = zero;
			if (a_locking) {
				cc->pitchAngle = 0.0f;
				cc->rollAngle = 0.0f;
			}
		}

		void ApplyLock(RE::Actor* a_actor, bool a_locked)
		{
			ZeroControllerMotion(a_actor, a_locked);
			if (a_locked) {
				a_actor->DetachCharController();
			} else {
				a_actor->MoveHavok(false);  // re-align and reconnect, as on get-up
			}
		}

		void SetLockedQueued(RE::Actor* a_actor, bool a_locked)
		{
			auto task = [handle = a_actor->GetHandle(), a_locked]() {
				const auto ref = handle.get();
				auto*      actor = AsActor(ref);
				if (!actor || IsPinnedPassenger(actor->GetFormID()) != a_locked) {
					return;  // state changed meanwhile
				}
				ApplyLock(actor, a_locked);
			};
			if (RE::TaskQueueInterface::ShouldUseTaskQueue()) {
				SKSE::GetTaskInterface()->AddTask(std::move(task));
			} else {
				task();
			}
		}

		bool MeasureSaddle(RE::Actor* a_horse, RE::NiPoint3& a_out)
		{
			auto* root = a_horse->Get3D(false);
			if (!root) {
				return false;
			}
			static const RE::BSFixedString saddleName{ "SaddleBone" };
			auto* bone = root->GetObjectByName(saddleName);
			if (!bone) {
				return false;
			}
			a_out = ToLocal(bone->world.translate - a_horse->GetPosition(), a_horse->GetAngleZ());
			return true;
		}

		bool SameSpace(RE::Actor* a_a, RE::Actor* a_b)
		{
			auto* ca = a_a->GetParentCell();
			auto* cb = a_b->GetParentCell();
			if (!ca || !cb) {
				return false;
			}
			if (ca->IsInteriorCell() || cb->IsInteriorCell()) {
				return ca == cb;
			}
			return a_a->GetWorldspace() == a_b->GetWorldspace();
		}

		RE::NiAVObject* SaddleBoneOf(Pin& a_pin, RE::Actor* a_horse, RE::NiAVObject*& a_root)
		{
			a_root = a_horse->Get3D(false);
			if (!a_root) {
				return nullptr;
			}
			if (a_pin.horseRoot.get() != a_root) {
				static const RE::BSFixedString saddleName{ "SaddleBone" };
				a_pin.horseRoot.reset(a_root);
				a_pin.saddleBone.reset(a_root->GetObjectByName(saddleName));
			}
			return a_pin.saddleBone.get();
		}

		// Anchor = the horse's current position + the LIVE SaddleBone offset from the horse's 3D
		// root (follows body pitch on slopes and the gait bob), then forward/up in the heading frame.
		void ApplyPin(Pin& a_pin, RE::Actor* a_passenger, RE::Actor* a_horse, bool a_late)
		{
			if (!a_passenger->Is3DLoaded() || !a_horse->Is3DLoaded() || !SameSpace(a_passenger, a_horse)) {
				return;
			}
			const float  heading = a_horse->GetAngleZ();
			RE::NiPoint3 anchor = a_horse->GetPosition();
			RE::NiAVObject* root = nullptr;
			if (auto* bone = SaddleBoneOf(a_pin, a_horse, root)) {
				anchor += bone->world.translate - root->world.translate;
			} else {
				anchor = ToWorld(anchor, heading, a_pin.saddle);
			}
			const auto target = ToWorld(anchor, heading, { 0.0f, a_pin.forward, a_pin.up });

			a_passenger->SetRotationZ(heading);
			a_passenger->SetPosition(target, true);
			if (a_late) {
				a_passenger->Update3DPosition(false);  // this frame renders the new spot
			}
		}

		void PinWhere(bool a_late, RE::FormID a_passengerOnly)
		{
			std::scoped_lock lock(g_lock);
			for (auto& pin : g_pins) {
				if (a_passengerOnly && pin.passengerID != a_passengerOnly) {
					continue;
				}
				const auto passengerRef = pin.passenger.get();
				const auto horseRef = pin.horse.get();
				auto*      passenger = AsActor(passengerRef);
				auto*      horse = AsActor(horseRef);
				if (!passenger || !horse) {
					continue;
				}
				g_inPin = true;
				ApplyPin(pin, passenger, horse, a_late);
				g_inPin = false;
			}
		}
		struct CharacterUpdate
		{
			static void thunk(RE::Character* a_this, float a_delta)
			{
				const bool pinned = a_this && !g_inPin && IsPinnedPassenger(a_this->GetFormID());
				if (!pinned) {
					func(a_this, a_delta);
					return;
				}
				g_passengerUpdating.fetch_add(1, std::memory_order_acq_rel);
				func(a_this, a_delta);
				PinWhere(false, a_this->GetFormID());  // keeps her ref position sane for AI/scripts
				g_passengerUpdating.fetch_sub(1, std::memory_order_acq_rel);
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};

		// Late pin: the camera updates on the main thread once per frame after all actors moved
		// (it has to follow the mounted player), so the horse's position is final here.
		struct CameraUpdate
		{
			static void thunk(RE::PlayerCamera* a_this)
			{
				func(a_this);
				if (g_active.load(std::memory_order_acquire) && g_passengerUpdating.load(std::memory_order_acquire) == 0 &&
					std::this_thread::get_id() == g_mainThread) {
					PinWhere(true, 0);
				}
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};

		// 3D rebuilds (equip, undress, skin) call MoveHavok, which puts the controller back
		// into the world: detach again right away.
		struct CharacterMoveHavok
		{
			static void thunk(RE::Character* a_this, bool a_forceRec)
			{
				func(a_this, a_forceRec);
				if (a_this && IsPinnedPassenger(a_this->GetFormID())) {
					ApplyLock(a_this, true);
				}
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};

		// Movement application (consumes the movement controller output) - skipped for pinned
		// passengers so no root motion or package movement nudges her between pins.
		struct ApplyMovementDelta
		{
			static void thunk(RE::Actor* a_actor, float a_delta)
			{
				if (a_actor && IsPinnedPassenger(a_actor->GetFormID())) {
					return;
				}
				func(a_actor, a_delta);
			}
			static inline REL::Relocation<decltype(thunk)> func;
		};
	}

	void InstallHooks()
	{
		if (REL::Module::IsVR()) {
			logger::error("Skyrim VR is not supported - no hook installed");
			return;
		}
		REL::Relocation<std::uintptr_t> vtbl{ RE::VTABLE_Character[0] };
		CharacterUpdate::func = vtbl.write_vfunc(0xAD, CharacterUpdate::thunk);
		CharacterMoveHavok::func = vtbl.write_vfunc(0x85, CharacterMoveHavok::thunk);
		logger::info("hooked Character::Update (0xAD) and Character::MoveHavok (0x85)");
		REL::Relocation<std::uintptr_t> camVtbl{ RE::VTABLE_PlayerCamera[0] };
		CameraUpdate::func = camVtbl.write_vfunc(0x2, CameraUpdate::thunk);
		logger::info("hooked PlayerCamera::Update (0x2) for the late pin");

		// call site from SexLab P+; verify it really is a CALL on this runtime before patching
		REL::Relocation<std::uintptr_t> target{ RELOCATION_ID(36359, 37350) };
		const auto site = target.address() + REL::Relocate(0xF0, 0xFB);
		if (*reinterpret_cast<const std::uint8_t*>(site) == 0xE8) {
			SKSE::AllocTrampoline(14);
			ApplyMovementDelta::func = SKSE::GetTrampoline().write_call<5>(site, ApplyMovementDelta::thunk);
			logger::info("hooked movement application at {:X}", site - REL::Module::get().base());
		} else {
			logger::warn("movement application call not found at {:X} - hook skipped (pin still works)",
				site - REL::Module::get().base());
		}
	}

	void SetMainThread()
	{
		g_mainThread = std::this_thread::get_id();
	}

	bool Attach(RE::Actor* a_passenger, RE::Actor* a_horse, float a_forward, float a_up)
	{
		if (!a_passenger || !a_horse || a_passenger == a_horse) {
			logger::warn("attach refused: passenger {} horse {}", static_cast<void*>(a_passenger), static_cast<void*>(a_horse));
			return false;
		}
		if (!a_passenger->Is3DLoaded() || !a_horse->Is3DLoaded()) {
			logger::warn("attach refused: {:08X} or horse {:08X} has no 3D", a_passenger->GetFormID(), a_horse->GetFormID());
			return false;
		}

		Detach(a_passenger);

		Pin pin;
		pin.passenger = a_passenger->GetHandle();
		pin.horse = a_horse->GetHandle();
		pin.passengerID = a_passenger->GetFormID();
		pin.horseID = a_horse->GetFormID();
		pin.forward = a_forward;
		pin.up = a_up;
		if (!MeasureSaddle(a_horse, pin.saddle)) {
			pin.saddle = { 0.0f, 0.0f, kFallbackSaddleHeight };
			logger::warn("no SaddleBone on horse {:08X}, fallback height {}", a_horse->GetFormID(), kFallbackSaddleHeight);
		}
		pin.addedHorseFlags = AddControllerFlags(a_horse, kHorseFlags);

		{
			std::scoped_lock lock(g_lock);
			g_pins.push_back(pin);
			g_active.store(true, std::memory_order_release);
		}
		SetLockedQueued(a_passenger, true);
		logger::info("attach {} ({:08X}) to horse {:08X}: saddle {:.1f}/{:.1f}/{:.1f} offset fwd {:.1f} up {:.1f}, controller detached, horse flags +{:X}",
			a_passenger->GetName(), pin.passengerID, pin.horseID, pin.saddle.x, pin.saddle.y, pin.saddle.z,
			a_forward, a_up, pin.addedHorseFlags);
		return true;
	}

	void SetOffset(RE::Actor* a_passenger, float a_forward, float a_up)
	{
		if (!a_passenger) {
			return;
		}
		std::scoped_lock lock(g_lock);
		for (auto& pin : g_pins) {
			if (pin.passengerID == a_passenger->GetFormID()) {
				pin.forward = a_forward;
				pin.up = a_up;
			}
		}
	}

	void Detach(RE::Actor* a_passenger)
	{
		if (!a_passenger) {
			return;
		}
		Pin  pin;
		bool found = false;
		bool horseStillUsed = false;
		{
			std::scoped_lock lock(g_lock);
			const auto it = std::ranges::find_if(g_pins, [&](const Pin& p) { return p.passengerID == a_passenger->GetFormID(); });
			if (it != g_pins.end()) {
				pin = *it;
				found = true;
				g_pins.erase(it);
			}
			horseStillUsed = std::ranges::any_of(g_pins, [&](const Pin& p) { return p.horseID == pin.horseID; });
			g_active.store(!g_pins.empty(), std::memory_order_release);
		}
		if (!found) {
			return;
		}
		SetLockedQueued(a_passenger, false);
		if (!horseStillUsed) {
			const auto horseRef = pin.horse.get();
			RemoveControllerFlags(AsActor(horseRef), pin.addedHorseFlags);
		}
		logger::info("detach {} ({:08X}), controller reattached", a_passenger->GetName(), pin.passengerID);
	}

	bool IsAttached(RE::Actor* a_passenger)
	{
		return a_passenger && IsPinnedPassenger(a_passenger->GetFormID());
	}

	void ClearAll()
	{
		std::scoped_lock lock(g_lock);
		if (!g_pins.empty()) {
			logger::info("game load: {} pin(s) dropped", g_pins.size());
		}
		g_pins.clear();
		g_active.store(false, std::memory_order_release);
	}

	void OnGameLoaded()
	{
		auto* vm = RE::BSScript::Internal::VirtualMachine::GetSingleton();
		if (!vm) {
			return;
		}
		RE::BSTSmartPointer<RE::BSScript::IStackCallbackFunctor> callback;
		auto* args = RE::MakeFunctionArguments();
		if (!vm->DispatchStaticCall("bindra_Main"sv, "OnGameLoaded"sv, args, callback)) {
			logger::warn("could not dispatch bindra_Main.OnGameLoaded");
		}
	}
}
