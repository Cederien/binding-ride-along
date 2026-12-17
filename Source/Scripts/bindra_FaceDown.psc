Scriptname bindra_FaceDown extends Quest
{Binding Ride Along: "Riding Rule:Face Down", an external Binding rule (BindingPublicAPI).
While the rule is in force the player is in FaceDownFaction; the OAR submod BindingRideAlong/FaceDown
swaps the horse rider animations for the face-down pose, so every horse is ridden face down.
On every ride (Binding's BindingRideChanged, sent after Binding's Riding Outfit is on) the horse gets
the riding frame (slot 45, the saddle slot) and the player the rider ropes (slot 61); both come off on
the dismount and whatever they displaced is put back. A NiOverride offset and scale on the player's
NPC node fit the rider under the frame.
Settings (StorageUtil, global): bindra_rider_y / bindra_rider_z (rider offsets, MCM sliders),
bindra_rider_scale_fit (1: scale the rider to the reference size), bindra_rider_ref (head-pelvis
distance in the pose of the reference rider, 52.93 = a Nord).}

Actor property PlayerRef auto
Faction property FaceDownFaction auto
Armor property HorseFrame auto
Armor property RiderRopes auto

string property MOD_PREFIX = "BindingRideAlong" autoReadOnly
string property RULE_NAME = "Riding Rule:Face Down" autoReadOnly
string property NODE = "NPC" autoReadOnly
string property NIO_KEY = "bindra_facedown" autoReadOnly
; defaults fitted in game on a Nord (12-2026)
float property DEFAULT_Y = 16.0 autoReadOnly
float property DEFAULT_Z = 1.0 autoReadOnly
float property DEFAULT_REF = 52.93 autoReadOnly

int ruleId = -1
int conditional = 0 ;0 off, 1 in force, 2 suspended (BindingExtRuleChanged)
Actor rideHorse
Form horsePrevSaddle
Form playerPrevSlot61
bool gearOn
bool busy
bool removingGear

bindra_FaceDown function Get() global
    return Quest.GetQuest("bindra_FaceDownQuest") as bindra_FaceDown
endfunction

event OnInit()
    RegisterEvents()
endevent

;unregister first so a re-run can never stack handlers
function RegisterEvents()
    UnregisterForModEvent("BindingRegisterExtRules")
    UnregisterForModEvent("BindingExtRuleChanged")
    UnregisterForModEvent("BindingRideChanged")
    RegisterForModEvent("BindingRegisterExtRules", "OnExtRulesRegister")
    RegisterForModEvent("BindingExtRuleChanged", "OnExtRuleChanged")
    RegisterForModEvent("BindingRideChanged", "OnRideChanged")
endfunction

;Binding broadcasts this ~30s after every load: (re)register here so the rule stays in the pool
event OnExtRulesRegister()
    MigrateSettings()
    ruleId = BindingPublicAPI.RegisterRule(MOD_PREFIX, RULE_NAME, "While in force, the sub rides every horse tied face down beneath it, strapped to a frame under the saddle. The rider position is set in the Binding Ride Along MCM.")
    if ruleId < 100
        ;-2: this Binding build still has the face-down rule built in (rule 22) - it handles the ride itself
        Log("RegisterRule refused: " + ruleId)
        SetConditional(0)
        return
    endif
    Log("registered rule id " + ruleId)
    ;Binding does not re-send the state after a load
    SetConditional(bindc_Rules.GetBehaviorRuleConditionalByIndex(ruleId))
endevent

event OnExtRuleChanged(int id, string ruleName, int value)
    if ruleId >= 100 && id == ruleId
        Log("rule state: " + value)
        SetConditional(value)
    endif
endevent

;Binding: mounted 1 after its Riding Outfit is on, 0 before it is released
event OnRideChanged(int mounted, Form horse)
    if mounted == 1
        if conditional == 1 && !gearOn
            GearOn(horse as Actor)
        endif
    elseif gearOn
        GearOff()
    endif
endevent

;player alias, after every load
function OnPlayerLoaded()
    if gearOn && !PlayerRef.IsOnMount()
        GearOff() ;thrown off, or a save made in the saddle loaded on foot
    endif
endfunction

function SetConditional(int value)
    conditional = value
    if value == 1
        if !PlayerRef.IsInFaction(FaceDownFaction)
            PlayerRef.SetFactionRank(FaceDownFaction, 0)
        endif
        if PlayerRef.IsOnMount() && !gearOn
            GearOn(Game.GetPlayersLastRiddenHorse())
        elseif gearOn && !PlayerRef.IsOnMount()
            GearOff()
        endif
    else
        if PlayerRef.IsInFaction(FaceDownFaction)
            PlayerRef.RemoveFromFaction(FaceDownFaction)
        endif
        if gearOn
            GearOff()
        endif
    endif
endfunction

;the settings used to live in Binding (bindc_ride_facedown_*) - keep what the player had set
function MigrateSettings()
    if StorageUtil.GetIntValue(none, "bindra_rider_migrated", 0) == 1
        return
    endif
    StorageUtil.SetIntValue(none, "bindra_rider_migrated", 1)
    if StorageUtil.HasFloatValue(none, "bindc_ride_facedown_y")
        StorageUtil.SetFloatValue(none, "bindra_rider_y", StorageUtil.GetFloatValue(none, "bindc_ride_facedown_y"))
    endif
    if StorageUtil.HasFloatValue(none, "bindc_ride_facedown_z")
        StorageUtil.SetFloatValue(none, "bindra_rider_z", StorageUtil.GetFloatValue(none, "bindc_ride_facedown_z"))
    endif
    if StorageUtil.HasIntValue(none, "bindc_ride_facedown_scale_fit")
        StorageUtil.SetIntValue(none, "bindra_rider_scale_fit", StorageUtil.GetIntValue(none, "bindc_ride_facedown_scale_fit"))
    endif
    if StorageUtil.HasFloatValue(none, "bindc_ride_facedown_ref")
        StorageUtil.SetFloatValue(none, "bindra_rider_ref", StorageUtil.GetFloatValue(none, "bindc_ride_facedown_ref"))
    endif
endfunction

function GearOn(Actor horse)
    if busy
        return
    endif
    busy = true
    if !horse && PlayerRef.IsOnMount()
        horse = Game.GetPlayersLastRiddenHorse()
    endif
    if !horse || conditional != 1
        busy = false
        return
    endif
    rideHorse = horse
    gearOn = true

    horsePrevSaddle = horse.GetWornForm(Armor.GetMaskForSlot(45))
    if horsePrevSaddle == HorseFrame
        horsePrevSaddle = none
    endif
    if horse.GetItemCount(HorseFrame) == 0
        horse.AddItem(HorseFrame, 1, true)
    endif
    horse.EquipItem(HorseFrame, false, true)

    playerPrevSlot61 = PlayerRef.GetWornForm(Armor.GetMaskForSlot(61))
    if playerPrevSlot61 == RiderRopes
        playerPrevSlot61 = none
    endif
    if PlayerRef.GetItemCount(RiderRopes) == 0
        PlayerRef.AddItem(RiderRopes, 1, true)
    endif
    PlayerRef.EquipItem(RiderRopes, false, true)

    ApplyOffset()
    ApplyScale()
    ;Ride Along keeps its fade-to-black until this is set
    StorageUtil.SetIntValue(PlayerRef, "bindra_facedown_gear", 1)
    Log("gear on, horse: " + horse + " prev saddle: " + horsePrevSaddle + " prev slot61: " + playerPrevSlot61)
    SkyrimNetEvent(true)
    busy = false
endfunction

function GearOff()
    gearOn = false
    removingGear = true
    StorageUtil.UnsetIntValue(PlayerRef, "bindra_facedown_gear")
    SkyrimNetEvent(false)

    bool isFemale = PlayerRef.GetActorBase().GetSex() == 1
    NiOverride.RemoveNodeTransformScale(PlayerRef, false, isFemale, NODE, NIO_KEY)
    NiOverride.RemoveNodeTransformPosition(PlayerRef, false, isFemale, NODE, NIO_KEY)
    NiOverride.UpdateNodeTransform(PlayerRef, false, isFemale, NODE)

    if PlayerRef.GetItemCount(RiderRopes) > 0
        PlayerRef.UnequipItem(RiderRopes, false, true)
        PlayerRef.RemoveItem(RiderRopes, PlayerRef.GetItemCount(RiderRopes), true)
    endif
    ;only into an empty slot: Binding may have put on another outfit meanwhile
    if playerPrevSlot61 && PlayerRef.GetItemCount(playerPrevSlot61) > 0 && !PlayerRef.GetWornForm(Armor.GetMaskForSlot(61))
        PlayerRef.EquipItem(playerPrevSlot61, false, true)
    endif
    playerPrevSlot61 = none

    if rideHorse
        if rideHorse.GetItemCount(HorseFrame) > 0
            rideHorse.UnequipItem(HorseFrame, false, true)
            rideHorse.RemoveItem(HorseFrame, rideHorse.GetItemCount(HorseFrame), true)
        endif
        if horsePrevSaddle && rideHorse.GetItemCount(horsePrevSaddle) > 0
            rideHorse.EquipItem(horsePrevSaddle, false, true)
        endif
    endif
    Log("gear off, horse: " + rideHorse)
    rideHorse = none
    horsePrevSaddle = none
    removingGear = false
endfunction

;player alias: something took the ropes off mid-ride (an outfit change Binding did not hold back)
function RopesUnequipped()
    if !gearOn || removingGear || busy
        return
    endif
    Utility.Wait(0.5)
    if gearOn && !removingGear && PlayerRef.IsOnMount() && !PlayerRef.IsEquipped(RiderRopes)
        if PlayerRef.GetItemCount(RiderRopes) == 0
            PlayerRef.AddItem(RiderRopes, 1, true)
        endif
        PlayerRef.EquipItem(RiderRopes, false, true)
        Log("ropes were taken off mid-ride - put back on")
    endif
endfunction

;one SkyrimNet event when the gear goes on and one when it comes off (no repeats while riding)
function SkyrimNetEvent(bool on)
    Actor dom = BindingPublicAPI.GetDom()
    string sub = PlayerRef.GetDisplayName()
    string msg
    if on
        msg = sub + " is tied face down beneath the belly of the horse, strapped to a frame under the saddle, and has to ride hanging there"
        if dom
            msg += ", as " + dom.GetDisplayName() + "'s riding rule demands"
        endif
        msg += "."
    else
        msg = sub + " is untied from the frame beneath the horse."
    endif
    if dom
        bindc_Util.WriteSkyrimNetEvent(msg, dom, PlayerRef)
    else
        bindc_Util.WriteSkyrimNetEvent(msg, PlayerRef)
    endif
endfunction

function ApplyOffset()
    bool isFemale = PlayerRef.GetActorBase().GetSex() == 1
    float y = StorageUtil.GetFloatValue(none, "bindra_rider_y", DEFAULT_Y)
    float z = StorageUtil.GetFloatValue(none, "bindra_rider_z", DEFAULT_Z)
    if (y == 0.0 && z == 0.0) || !gearOn
        NiOverride.RemoveNodeTransformPosition(PlayerRef, false, isFemale, NODE, NIO_KEY)
    else
        float[] pos = new float[3]
        pos[0] = 0.0
        pos[1] = y
        pos[2] = z
        NiOverride.AddNodeTransformPosition(PlayerRef, false, isFemale, NODE, NIO_KEY, pos)
    endif
    NiOverride.UpdateNodeTransform(PlayerRef, false, isFemale, NODE)
endfunction

; Riders come in different sizes (race height, NPC height, RaceMenu), the frame on the horse does
; not, so the rider is scaled to a reference size while riding. Everyone plays the same static
; face-down pose, so the head-pelvis distance in that pose measures body size.
float function Measure()
    float[] a = new float[3]
    float[] b = new float[3]
    if !NetImmerse.GetNodeWorldPosition(PlayerRef, "NPC Head [Head]", a, false)
        return 0.0
    endif
    if !NetImmerse.GetNodeWorldPosition(PlayerRef, "NPC Pelvis [Pelv]", b, false)
        return 0.0
    endif
    float dx = a[0] - b[0]
    float dy = a[1] - b[1]
    float dz = a[2] - b[2]
    return Math.Sqrt(dx * dx + dy * dy + dz * dz)
endfunction

function ApplyScale()
    bool isFemale = PlayerRef.GetActorBase().GetSex() == 1
    NiOverride.RemoveNodeTransformScale(PlayerRef, false, isFemale, NODE, NIO_KEY)
    NiOverride.UpdateNodeTransform(PlayerRef, false, isFemale, NODE)
    if !gearOn || StorageUtil.GetIntValue(none, "bindra_rider_scale_fit", 1) == 0
        return
    endif
    Utility.Wait(0.5) ;let the face-down pose blend in before measuring
    float d = Measure()
    if d < 5.0
        Log("size measure failed: " + d)
        return
    endif
    float ref = StorageUtil.GetFloatValue(none, "bindra_rider_ref", DEFAULT_REF)
    if ref <= 0.0
        ref = DEFAULT_REF
    endif
    float f = ref / d
    if f < 0.8
        f = 0.8
    elseif f > 1.25
        f = 1.25
    endif
    if f < 0.995 || f > 1.005
        NiOverride.AddNodeTransformScale(PlayerRef, false, isFemale, NODE, NIO_KEY, f)
        NiOverride.UpdateNodeTransform(PlayerRef, false, isFemale, NODE)
    endif
    StorageUtil.SetFloatValue(none, "bindra_rider_last_measure", d)
    Log("size measure: " + d + " reference: " + ref + " scale: " + f)
endfunction

;MCM: rider settings changed
function SettingsChanged()
    if gearOn
        ApplyOffset()
        RegisterForSingleUpdate(0.1) ;the scale waits for the pose: not inside the menu
    endif
endfunction

event OnUpdate()
    if gearOn
        ApplyScale()
    endif
endevent

bool function IsGearOn()
    return gearOn
endfunction

function Log(string msg)
    BindingPublicAPI.WriteInformation("[bindra] face down - " + msg)
endfunction
