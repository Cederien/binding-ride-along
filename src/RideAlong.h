#pragma once

// Keeps a passenger (the dom) seated on a horse the player rides.
//
// A horse takes one rider, and SetVehicle does not carry an actor along with another actor, so the
// passenger is pinned instead: after the Character::Update of the passenger (and of the horse) it is
// placed on the horse's SaddleBone (measured once when attaching, in the horse's own frame) plus a
// forward/up offset, facing the horse's heading. Its character controller is taken out of the Havok
// world while seated (DetachCharController, as SexLab P+ does; MoveHavok re-attaches it on
// dismount), the horse gets kNotPushable.
namespace RideAlong
{
	void InstallHooks();
	void SetMainThread();  // call from kDataLoaded

	bool Attach(RE::Actor* a_passenger, RE::Actor* a_horse, float a_forward, float a_up);
	void SetOffset(RE::Actor* a_passenger, float a_forward, float a_up);
	void Detach(RE::Actor* a_passenger);
	bool IsAttached(RE::Actor* a_passenger);

	// save/load lifecycle
	void ClearAll();
	void OnGameLoaded();
	// kSaveGame (sent before the save is written): put each passenger beside the horse, so the save
	// never holds her inside the horse; the next frame's pin puts her back in the seat
	void OnSaving();
}
