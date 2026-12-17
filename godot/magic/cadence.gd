extends RefCounted
## The seven-note opening and its slower replies use the same simulation
## time as the pilot's cooldowns. Wall-clock time would drift during a cast.
const DURATION:=5.2
const OPENING:=1.26
const BEAT:=.18
const ECHO:=.54

static func note(age:float)->int:
	if age<OPENING:return floori(maxf(0.,age)/BEAT)
	return 7+floori((age-OPENING)/ECHO)

static func phase(age:float)->float:
	var i:=note(age)
	var start:=i*BEAT if i<7 else OPENING+(i-7)*ECHO
	return clampf((age-start)/(BEAT if i<7 else ECHO),0.,1.)
