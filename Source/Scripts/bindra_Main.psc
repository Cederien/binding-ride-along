Scriptname bindra_Main extends Quest
{Binding addon "Ride Along": the dom rides on the player's horse.
While Binding's face-down riding rule is in force the dom sits in the saddle and the player, hanging
face down beneath, steers; otherwise the dom sits behind the player. BindingRideAlong.dll keeps the
dom on the horse; the OAR submod BindingRideAlong/Passenger (bindra_PassengerFaction) turns the cart
driver idle the dom plays into the horse rider idle.
Settings (StorageUtil, global): bindra_enabled (1), bindra_facedown_fwd / _up (seat in the saddle),
bindra_behind_fwd / _up (seat behind the player), bindra_dismount_on_load (1: a save made while
riding loads with the player dismounted).}

Actor property PlayerRef auto
Faction property bindra_PassengerFaction auto
Faction property BindingRideFaceDownFaction auto ;BindingUpdated.esm 03B03D
Package property BindingDoNothing auto ;BindingUpdated.esm 000891 bindc_PackageDoNothing

float property RANGE = 2048.0 autoReadOnly
float property FACEDOWN_FWD = 12.0 autoReadOnly ; from the live SaddleBone; tests: -10 back, +24/+14 forward
float property FACEDOWN_UP = -10.0 autoReadOnly
float property BEHIND_FWD = -25.0 autoReadOnly
float property BEHIND_UP = -2.0 autoReadOnly
float property CHECK_INTERVAL = 2.0 autoReadOnly

Actor rideDom
Actor rideHorse
bool seated
bool busy
bool rideFaceDown
bool pendingDismount

event OnInit()
    Setup()
endevent

;called by BindingRideAlong.dll after every game load
function OnGameLoaded() global
    bindra_Main q = Quest.GetQuest("bindra_Quest") as bindra_Main
    if q
        q.Setup()
    endif
endfunction

function Setup()
    UnregisterForAnimationEvent(PlayerRef, "tailHorseMount")
    UnregisterForAnimationEvent(PlayerRef, "tailHorseDismount")
    RegisterForAnimationEvent(PlayerRef, "tailHorseMount")
    RegisterForAnimationEvent(PlayerRef, "tailHorseDismount")
    Log("setup - dll " + bindra_Native.GetVersion() + ", seated " + seated + ", mounted " + PlayerRef.IsOnMount())
    if seated
        Release() ;the pin is not kept in the save: the dom starts on foot beside the horse
    endif
    if PlayerRef.IsOnMount() && StorageUtil.GetIntValue(none, "bindra_dismount_on_load", 1) == 1
        ;a save made in the saddle loads with broken rider/horse physics (vanilla bug: you slide or
        ;fly off; the fix mods only soften it) - start on foot, mounting again rides normally
        if PlayerRef.Dismount()
            Log("loaded while mounted - player dismounted")
        else
            Log("loaded while mounted - dismount refused, retrying")
            pendingDismount = true
            RegisterForSingleUpdate(1.0)
        endif
    endif
endfunction

event OnAnimationEvent(ObjectReference akSource, string asEventName)
    if akSource != PlayerRef
        return
    endif
    if asEventName == "tailHorseMount"
        Board()
    elseif asEventName == "tailHorseDismount"
        Release()
    endif
endevent

;while riding: catch a ride that ended without a dismount event (thrown off, killed) and a dom
;that has to fight
event OnUpdate()
    if pendingDismount
        pendingDismount = false
        if PlayerRef.IsOnMount()
            Log("dismount retry: " + PlayerRef.Dismount())
        endif
        if !seated
            return
        endif
    endif
    if !seated
        return
    endif
    if !PlayerRef.IsOnMount()
        Log("player no longer mounted")
        Release()
        return
    endif
    if rideDom && rideDom.IsInCombat()
        Log(rideDom.GetDisplayName() + " is fighting - off the horse")
        Release()
        return
    endif
    bindra_Native.SetOffset(rideDom, SeatForward(), SeatUp()) ;settings may have changed
    RegisterForSingleUpdate(CHECK_INTERVAL)
endevent

bool function CanBoard(Actor dom)
    if !dom
        return false
    endif
    if StorageUtil.GetIntValue(none, "bindra_enabled", 1) == 0
        return false
    endif
    if dom.IsDead() || dom.IsDisabled() || !dom.Is3DLoaded() || dom.IsOnMount() || dom.IsInCombat()
        Log(dom.GetDisplayName() + " stays on foot - dead/disabled/unloaded/mounted/fighting")
        return false
    endif
    float d = dom.GetDistance(PlayerRef)
    if d > RANGE
        Log(dom.GetDisplayName() + " stays on foot - too far (" + d + ")")
        return false
    endif
    if bindc_Util.IsInSexScene(dom)
        Log(dom.GetDisplayName() + " stays on foot - SexLab scene")
        return false
    endif
    return true
endfunction

function Board()
    if seated || busy
        return
    endif
    busy = true

    ;tailHorseMount fires when the mount starts - wait for it to finish
    Actor horse = none
    int i = 0
    while i < 40 && !horse
        if PlayerRef.IsOnMount()
            horse = Game.GetPlayersLastRiddenHorse()
        endif
        if !horse
            Utility.Wait(0.1)
        endif
        i += 1
    endwhile

    Actor dom = StorageUtil.GetFormValue(none, "bindc_dom") as Actor
    if !horse || !CanBoard(dom)
        busy = false
        return
    endif
    if !horse.Is3DLoaded()
        Log("horse " + horse + " not loaded - " + dom.GetDisplayName() + " stays on foot")
        busy = false
        return
    endif

    ;hold the horse still while the dom gets on
    Game.DisablePlayerControls(true, false, false, false, false, false, false, false)
    if Seat(dom, horse)
        rideDom = dom
        rideHorse = horse
        seated = true
        RegisterForSingleUpdate(CHECK_INTERVAL)
    else
        Unseat(dom)
    endif
    Utility.Wait(1.0)
    Game.EnablePlayerControls(true, false, false, false, false, false, false, false)
    busy = false
endfunction

bool function Seat(Actor dom, Actor horse)
    rideFaceDown = PlayerRef.IsInFaction(BindingRideFaceDownFaction)
    if !dom.IsInFaction(bindra_PassengerFaction)
        dom.SetFactionRank(bindra_PassengerFaction, 0)
    endif
    ActorUtil.AddPackageOverride(dom, BindingDoNothing, 100)
    dom.EvaluatePackage()
    if !bindra_Native.Attach(dom, horse, SeatForward(), SeatUp())
        Log("attach failed - " + dom.GetDisplayName() + " on " + horse)
        return false
    endif
    Debug.SendAnimationEvent(dom, "IdleCartDriverSway")
    string where = "behind the player"
    if rideFaceDown
        where = "in the saddle"
    endif
    Log(dom.GetDisplayName() + " rides along on " + horse + ", " + where)
    return true
endfunction

function Unseat(Actor dom)
    bindra_Native.Detach(dom)
    if dom.IsInFaction(bindra_PassengerFaction)
        dom.RemoveFromFaction(bindra_PassengerFaction)
    endif
    Debug.SendAnimationEvent(dom, "IdleForceDefaultState")
    ActorUtil.RemovePackageOverride(dom, BindingDoNothing)
    dom.EvaluatePackage()
endfunction

function Release()
    if !seated
        return
    endif
    seated = false
    Actor dom = rideDom
    Actor horse = rideHorse
    rideDom = none
    rideHorse = none
    if !dom
        return
    endif
    Unseat(dom)
    if horse
        ;step off on the horse's right side - the player gets off on the left
        float a = horse.GetAngleZ()
        dom.MoveTo(horse, Math.Cos(a) * 110.0, -Math.Sin(a) * 110.0, 0.0)
        dom.EvaluatePackage()
    endif
    Log(dom.GetDisplayName() + " off the horse")
endfunction

float function SeatForward()
    if rideFaceDown
        return StorageUtil.GetFloatValue(none, "bindra_facedown_fwd", FACEDOWN_FWD)
    endif
    return StorageUtil.GetFloatValue(none, "bindra_behind_fwd", BEHIND_FWD)
endfunction

float function SeatUp()
    if rideFaceDown
        return StorageUtil.GetFloatValue(none, "bindra_facedown_up", FACEDOWN_UP)
    endif
    return StorageUtil.GetFloatValue(none, "bindra_behind_up", BEHIND_UP)
endfunction

function Log(string msg)
    Debug.Trace("[bindra] " + msg)
endfunction
