#include "PCH.h"

#include "src/Papyrus.h"
#include "src/RideAlong.h"

// Script side: Source/Scripts/bindra_Native.psc (Scriptname bindra_Native Hidden, all global native).
namespace RideAlong::Papyrus
{
	namespace
	{
		constexpr std::string_view kClass = "bindra_Native"sv;

		bool PapyrusAttach(RE::StaticFunctionTag*, RE::Actor* a_passenger, RE::Actor* a_horse, float a_forward, float a_up)
		{
			return RideAlong::Attach(a_passenger, a_horse, a_forward, a_up);
		}

		void PapyrusSetOffset(RE::StaticFunctionTag*, RE::Actor* a_passenger, float a_forward, float a_up)
		{
			RideAlong::SetOffset(a_passenger, a_forward, a_up);
		}

		void PapyrusDetach(RE::StaticFunctionTag*, RE::Actor* a_passenger)
		{
			RideAlong::Detach(a_passenger);
		}

		bool PapyrusIsAttached(RE::StaticFunctionTag*, RE::Actor* a_passenger)
		{
			return RideAlong::IsAttached(a_passenger);
		}

		RE::BSFixedString PapyrusGetVersion(RE::StaticFunctionTag*)
		{
			return PLUGIN_VERSION_STRING;
		}
	}

	bool Register(RE::BSScript::IVirtualMachine* a_vm)
	{
		a_vm->RegisterFunction("Attach"sv, kClass, PapyrusAttach);
		a_vm->RegisterFunction("SetOffset"sv, kClass, PapyrusSetOffset);
		a_vm->RegisterFunction("Detach"sv, kClass, PapyrusDetach);
		a_vm->RegisterFunction("IsAttached"sv, kClass, PapyrusIsAttached);
		a_vm->RegisterFunction("GetVersion"sv, kClass, PapyrusGetVersion);
		logger::info("papyrus functions registered ({})", kClass);
		return true;
	}
}
