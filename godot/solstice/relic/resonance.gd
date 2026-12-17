extends "res://ambience/chant_bake.gd"
## Offline stereo effects for the two opposing motions of the same crystal.
## Rebuild with godot --headless --script res://solstice/relic/resonance.gd
var ok:=true

func finish(key:String):
	# A single early reflection in the opposite channel, then a soft tail.
	var dry:=target.duplicate()
	var peak:=.0
	for tap in 4:
		var skip:=2*int([.079,.127,.224,.39][tap]*RATE)
		var gain:=.17*pow(.57,tap)
		for i in range(0,dry.size()-skip,2):
			target[i+skip]+=dry[i+1]*gain
			target[i+1+skip]+=dry[i]*gain*.93
	for x in target:peak=maxf(peak,absf(x))
	for i in target.size():target[i]*=.89/maxf(.001,peak)
	var cue:=clip()
	if ResourceSaver.save(cue,"res://solstice/relic/"+key+".res",ResourceSaver.FLAG_COMPRESS)!=OK:ok=false
	print(key,"  ",cue.get_length()," s")

func _initialize():
	for voice in PARTS:build_table(voice)
	# Spun glass, four stereo plucks converging on the same note. The
	# central bell answers when the particle bundle reaches the player.
	chime(0.,391.995,-.4,.19,.71)
	tone(.0,196.,293.66,.53,.166,"harp",.23,.018,.08,.69)
	for i in 4:
		var f:float=[493.88,587.33,739.99,783.99][i]
		var pan:float=[.71,-.53,.39,-.19][i]
		chime(.099+i*.104,f,pan,.132,.74)
		sweep(i*.108,380.+87.*i,2310.+260.*i,.29,.147,1.73,pan,.121)
	sweep(.094,257.,2950.,.65,.238,1.24,.0,.45)
	tone(.521,358.,392.,.92,.136,"strings",.0,.059,.088,.21)
	tone(.579,97.99,97.99,.65,.19,"bass",.0,.007,.054)
	chime(.582,1174.66,.19,.205,1.17)
	chime(.624,1567.98,-.33,.119,1.1)
	chime(.704,1975.53,.46,.058,.82)
	finish("gather")
	# The reverse gesture folds into a muted low fifth.
	for i in 3:
		var hz:float=[783.99,587.33,391.995][i]
		var p:float=[.58,-.42,.0][i]
		tone(i*.095,hz,hz*.5,.57,.121,"harp",p,.008,.09,.33)
		sweep(i*.081,2950.,170.+i*80.,.72,.255,.95,p,.041)
	tone(.18,176.,65.4,1.12,.268,"rotor",.0,.093,.23,.58)
	tone(.34,146.83,73.42,.92,.184,"bass",.0,.014,.12,.3)
	tone(.35,195.99,97.99,1.22,.114,"sine",-.28,.012,.2,.31)
	sweep(.34,1190.,131.,.81,.44,.88,.0,.012)
	finish("eclipse")
	quit(int(not ok))
