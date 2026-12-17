Scriptname bindra_Main extends Quest
{Binding addon "Ride Along": the dom rides on the player's horse.
While the face-down riding rule (bindra_FaceDown, this addon) is in force the dom sits in the saddle and the player, hanging
face down beneath, steers; otherwise the dom sits behind the player. BindingRideAlong.dll keeps the
dom on the horse; the OAR submod BindingRideAlong/Passenger (bindra_PassengerFaction) turns the cart
driver idle the dom plays into the horse rider idle.
Settings (StorageUtil, global): bindra_enabled (1), bindra_facedown_fwd / _up (seat in the saddle),
bindra_behind_fwd / _up (seat behind the player), bindra_dismount_on_load (1: a save made while
riding loads with the player dismounted), bindra_fade (1: black screen while the dom gets on and
during that dismount), bindra_fade_gear_wait (8.0: longest wait in black for the face-down gear).}

Actor property PlayerRef auto
Faction property bindra_PassengerFaction auto
Faction property FaceDownFaction auto ;BindingRideAlong.esp 000802 bindra_FaceDownFaction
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
float loadingSince
ImageSpaceModifier fadeHoldImod  ;vanilla FadeToBlackHoldImod / FadeToBlackBackImod

ImageSpaceModifier fadeBackImod
bool faded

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
    ;setup runs more than once per load (dll + alias); the first one does the work. A real-time
    ;stamp, not a bool: a flag caught in a save would block every later load
    float now = Utility.GetCurrentRealTime()
    if loadingSince > 0.0 && now >= loadingSince && now - loadingSince < 20.0
        return
    endif
    loadingSince = now
    faded = false ;a fade is not kept in a save
    Log("setup - dll " + bindra_Native.GetVersion() + ", seated " + seated + ", mounted " + PlayerRef.IsOnMount())
    if PlayerRef.IsOnMount() && StorageUtil.GetIntValue(none, "bindra_dismount_on_load", 1) == 1
        ;a save made in the saddle loads with broken rider/horse physics (vanilla bug: you slide or
        ;fly off; the fix mods only soften it) - start on foot, mounting again rides normally
        bool fading = FadeEnabled()
        if fading
            FadeHoldNow()
        endif
        Release() ;the pin is not kept in the save: the dom starts on foot beside the horse
        int tries = 0
        while PlayerRef.IsOnMount() && tries < 10
            PlayerRef.Dismount()
            Utility.Wait(0.5)
            tries += 1
        endwhile
        Log("loaded while mounted - player dismounted: " + !PlayerRef.IsOnMount() + " (" + tries + " tries)")
        if fading
            Utility.Wait(1.0)
            FadeIn()
        endif
    elseif seated
        Release()
    endif
    loadingSince = 0.0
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
        Release(true)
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

    Actor dom = StorageUtil.GetFormValue(none, "bindc_dom") as Actor
    bool boarding = CanBoard(dom)
    ;the face-down rule changes gear and pose on the same mount: hide that as well
    bool faceDownGear = PlayerRef.IsInFaction(FaceDownFaction)
    bool fading = (boarding || faceDownGear) && FadeEnabled()
    if fading
        FadeHoldNow() ;black at once: a slow fade still showed the mount and the seat change (tested 12-11)
    endif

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

    if horse && boarding && !horse.Is3DLoaded()
        Log("horse " + horse + " not loaded - " + dom.GetDisplayName() + " stays on foot")
        boarding = false
    endif
    if horse && (boarding || fading)
        ;hold the horse still while the dom gets on (and while the screen is black)
        Game.DisablePlayerControls(true, false, false, false, false, false, false, false)
        if boarding
            if Seat(dom, horse)
                rideDom = dom
                rideHorse = horse
                seated = true
                RegisterForSingleUpdate(CHECK_INTERVAL)
                BoardSkyrimNetEvent(dom)
            else
                Unseat(dom)
            endif
        endif
        if fading && faceDownGear
            ;the gear flag comes last, so the seat had seconds to settle: no extra hold (user 12-11: shorter black)
            WaitForFaceDownGear()
            Utility.Wait(0.2)
        else
            Utility.Wait(1.0)
        endif
        Game.EnablePlayerControls(true, false, false, false, false, false, false, false)
    endif
    if fading
        FadeIn()
    endif
    busy = false
endfunction

;bindra_FaceDown sets this once the ropes and horse frame are on (after Binding's riding outfit)
function WaitForFaceDownGear()
    float limit = StorageUtil.GetFloatValue(none, "bindra_fade_gear_wait", 8.0)
    float waited = 0.0
    while waited < limit && StorageUtil.GetIntValue(PlayerRef, "bindra_facedown_gear", 0) == 0
        Utility.Wait(0.1)
        waited += 0.1
    endwhile
    if StorageUtil.GetIntValue(PlayerRef, "bindra_facedown_gear", 0) == 0
        Log("face-down gear not reported on after " + limit + "s - fading in anyway")
    endif
endfunction

;--- fade to black (vanilla image space modifiers; bindra_fade = 0 turns it off)

bool function FadeEnabled()
    if StorageUtil.GetIntValue(none, "bindra_fade", 1) == 0
        return false
    endif
    if !fadeHoldImod
        fadeHoldImod = Game.GetFormFromFile(0x0F756E, "Skyrim.esm") as ImageSpaceModifier
        fadeBackImod = Game.GetFormFromFile(0x0F756F, "Skyrim.esm") as ImageSpaceModifier
    endif
    return fadeHoldImod && fadeBackImod
endfunction

;black at once, until FadeIn
function FadeHoldNow()
    fadeHoldImod.Apply()
    faded = true
endfunction

function FadeIn()
    if faded
        faded = false
        fadeHoldImod.PopTo(fadeBackImod)
    endif
endfunction

bool function Seat(Actor dom, Actor horse)
    rideFaceDown = PlayerRef.IsInFaction(FaceDownFaction)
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

function Release(bool toFight = false)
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
    ;one SkyrimNet event per boarding and per getting off, never while riding
    string msg = dom.GetDisplayName() + " gets down from " + PlayerRef.GetDisplayName() + "'s horse"
    if toFight
        msg += " to fight"
    endif
    bindc_Util.WriteSkyrimNetEvent(msg + ".", dom, PlayerRef)
endfunction

;face down: bindra_FaceDown sends its own event about the rider hanging beneath the horse
function BoardSkyrimNetEvent(Actor dom)
    string sub = PlayerRef.GetDisplayName()
    string msg
    if rideFaceDown
        msg = dom.GetDisplayName() + " climbs into the saddle of " + sub + "'s horse and takes the reins."
    else
        msg = dom.GetDisplayName() + " climbs up behind " + sub + " and rides along on " + sub + "'s horse."
    endif
    bindc_Util.WriteSkyrimNetEvent(msg, dom, PlayerRef)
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
