Scriptname bindra_FaceDownPlayer extends ReferenceAlias
{Player alias of bindra_FaceDownQuest: load check and rope guard for the face-down riding rule.}

event OnPlayerLoadGame()
    bindra_FaceDown q = GetOwningQuest() as bindra_FaceDown
    if q
        q.OnPlayerLoaded()
    endif
endevent

event OnObjectUnequipped(Form akBaseObject, ObjectReference akReference)
    bindra_FaceDown q = GetOwningQuest() as bindra_FaceDown
    if q && akBaseObject == q.RiderRopes
        q.RopesUnequipped()
    endif
endevent
