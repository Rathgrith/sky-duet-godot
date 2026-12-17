extends Resource
## Finite native PCM, keyed by earned step, pilot and burst phase.
## Start the brush and pitch-shifted note together. Leading silence allows
## the mixer to time the strike even below 25 FPS.
const LEAD:=.080
const OFFSET:=.039
@export var graze:Dictionary
@export var cues:Dictionary
