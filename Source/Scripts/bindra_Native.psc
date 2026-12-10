Scriptname bindra_Native Hidden
{Native functions of BindingRideAlong.dll (SKSE). A passenger attached to a horse is kept on the
horse's SaddleBone every frame, shifted by afForward (towards the head) and afUp, facing the way the
horse faces, with actor-actor collisions off so the two never shove each other.}

; Attach akPassenger to akHorse. False if either is None, the same actor or not loaded.
bool Function Attach(Actor akPassenger, Actor akHorse, float afForward, float afUp) global native

; Change the seat offset of an attached passenger.
Function SetOffset(Actor akPassenger, float afForward, float afUp) global native

; Let go of akPassenger and give back its collisions. Nothing happens if it is not attached.
Function Detach(Actor akPassenger) global native

bool Function IsAttached(Actor akPassenger) global native

string Function GetVersion() global native
