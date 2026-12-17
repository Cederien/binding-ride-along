Scriptname bindra_Mcm extends SKI_ConfigBase
{Binding Ride Along MCM: rider position for the face-down rule, the dom's seats and the ride options.
Everything is a global StorageUtil value; the scripts read them when they need them.}

int oRiderZ
int oRiderY
int oScaleFit
int oEnabled
int oFdFwd
int oFdUp
int oBhFwd
int oBhUp
int oFade
int oDismountLoad

event OnConfigInit()
    ModName = "Binding Ride Along"
endevent

event OnPageReset(string page)
    SetCursorFillMode(TOP_TO_BOTTOM)
    AddHeaderOption("Riding Rule: Face Down")
    oRiderZ = AddSliderOption("Rider height", GetF("bindra_rider_z", 1.0), "{0}")
    oRiderY = AddSliderOption("Rider forward/back", GetF("bindra_rider_y", 16.0), "{0}")
    oScaleFit = AddToggleOption("Scale the rider to fit the frame", GetI("bindra_rider_scale_fit", 1) == 1)

    SetCursorPosition(1)
    AddHeaderOption("Dom Rides Along")
    oEnabled = AddToggleOption("Dom rides on your horse", GetI("bindra_enabled", 1) == 1)
    oFdFwd = AddSliderOption("Seat in the saddle: forward", GetF("bindra_facedown_fwd", 12.0), "{0}")
    oFdUp = AddSliderOption("Seat in the saddle: up", GetF("bindra_facedown_up", -10.0), "{0}")
    oBhFwd = AddSliderOption("Seat behind you: forward", GetF("bindra_behind_fwd", -25.0), "{0}")
    oBhUp = AddSliderOption("Seat behind you: up", GetF("bindra_behind_up", -2.0), "{0}")
    oFade = AddToggleOption("Black screen while the dom gets on", GetI("bindra_fade", 1) == 1)
    oDismountLoad = AddToggleOption("Saves made riding load on foot", GetI("bindra_dismount_on_load", 1) == 1)
endevent

event OnOptionSliderOpen(int option)
    if option == oRiderZ
        Slider(GetF("bindra_rider_z", 1.0), 1.0, -20.0, 40.0)
    elseif option == oRiderY
        Slider(GetF("bindra_rider_y", 16.0), 16.0, -40.0, 40.0)
    elseif option == oFdFwd
        Slider(GetF("bindra_facedown_fwd", 12.0), 12.0, -60.0, 60.0)
    elseif option == oFdUp
        Slider(GetF("bindra_facedown_up", -10.0), -10.0, -60.0, 60.0)
    elseif option == oBhFwd
        Slider(GetF("bindra_behind_fwd", -25.0), -25.0, -60.0, 60.0)
    elseif option == oBhUp
        Slider(GetF("bindra_behind_up", -2.0), -2.0, -60.0, 60.0)
    endif
endevent

event OnOptionSliderAccept(int option, float value)
    string k = ""
    if option == oRiderZ
        k = "bindra_rider_z"
    elseif option == oRiderY
        k = "bindra_rider_y"
    elseif option == oFdFwd
        k = "bindra_facedown_fwd"
    elseif option == oFdUp
        k = "bindra_facedown_up"
    elseif option == oBhFwd
        k = "bindra_behind_fwd"
    elseif option == oBhUp
        k = "bindra_behind_up"
    endif
    if k == ""
        return
    endif
    StorageUtil.SetFloatValue(none, k, value)
    SetSliderOptionValue(option, value, "{0}")
    if option == oRiderZ || option == oRiderY
        RiderChanged()
    endif
endevent

event OnOptionSelect(int option)
    string k = ""
    if option == oScaleFit
        k = "bindra_rider_scale_fit"
    elseif option == oEnabled
        k = "bindra_enabled"
    elseif option == oFade
        k = "bindra_fade"
    elseif option == oDismountLoad
        k = "bindra_dismount_on_load"
    endif
    if k == ""
        return
    endif
    bool on = GetI(k, 1) != 1
    if on
        StorageUtil.SetIntValue(none, k, 1)
    else
        StorageUtil.SetIntValue(none, k, 0)
    endif
    SetToggleOptionValue(option, on)
    if option == oScaleFit
        RiderChanged()
    endif
endevent

event OnOptionHighlight(int option)
    if option == oRiderZ
        SetInfoText("Raises (positive) or lowers (negative) the rider while riding face down. Applied right away if you are already riding.")
    elseif option == oRiderY
        SetInfoText("Moves the rider towards the horse's head (positive) or tail (negative) while riding face down. Applied right away if you are already riding.")
    elseif option == oScaleFit
        SetInfoText("Scales the rider to a Nord's size while riding face down, so smaller and larger characters fit the frame.")
    elseif option == oEnabled
        SetInfoText("When you get on a horse, your dom gets on with you if they are close by and not fighting.")
    elseif option == oFdFwd || option == oFdUp
        SetInfoText("Where the dom sits while you ride face down beneath the horse. Applied within two seconds while riding.")
    elseif option == oBhFwd || option == oBhUp
        SetInfoText("Where the dom sits behind you when you ride normally. Applied within two seconds while riding.")
    elseif option == oFade
        SetInfoText("Keeps the screen black while the dom climbs on and the face-down gear goes on.")
    elseif option == oDismountLoad
        SetInfoText("A save made in the saddle loads with broken horse physics (a vanilla bug). With this on you start on foot next to the horse.")
    endif
endevent

function RiderChanged()
    bindra_FaceDown q = bindra_FaceDown.Get()
    if q
        q.SettingsChanged()
    endif
endfunction

function Slider(float startValue, float defaultValue, float minValue, float maxValue)
    SetSliderDialogStartValue(startValue)
    SetSliderDialogDefaultValue(defaultValue)
    SetSliderDialogRange(minValue, maxValue)
    SetSliderDialogInterval(1.0)
endfunction

float function GetF(string k, float def)
    return StorageUtil.GetFloatValue(none, k, def)
endfunction

int function GetI(string k, int def)
    return StorageUtil.GetIntValue(none, k, def)
endfunction
