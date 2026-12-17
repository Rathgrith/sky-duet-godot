extends "res://ambience/chant_bake.gd"
## Offline stereo cues for the golden eclipse. Render with
## --headless --script res://solstice/raptor/score.gd
var result:=OK

func store_cue(id:String):
	var wav:=pcm(target,RATE,false,true,true)
	target.clear()
	var err:=ResourceSaver.save(wav,"res://solstice/raptor/"+id+".res",ResourceSaver.FLAG_COMPRESS)
	if err!=OK:result=err
	print("CORONA  ",id,"  ",wav.get_length()," s")

func _initialize():
	for key in PARTS:build_table(key)
	# Metallic bell, rising harmonics and a closing pair of sung vowels.
	tone(.0,152.,82.41,1.88,.38,"bass",.0,.026,.28,.23)
	for i in 2:
		var p:=1. if i else -1.
		tone(.09,82.+p*.32,164.81+p*.64,2.12,.22,"strings",p*.83,.61,.61,.68)
		tone(.51,123.5+p*.51,329.6-p*1.03,1.61,.156,"rotor",p*.48,.72,.64,.85)
		sweep(.0,126.+i*316.,2610.,2.09,.32,1.31,p*.71,1.54)
	for i in 3:
		chime(.11+i*.36,329.6*(1.+i*.5),.43-i*.43,.13+i*.035,1.32)
	store_cue("zenith")
	# A double triplet identifies the window to move but keeps the bass
	# clear for the wingman and airframe.
	for i in 2:
		for j in 3:
			var at:=i*.57+j*.143
			tone(at,896.,659.26,.171,.24,"sine",.0,.004,.15,.32)
			sweep(at,5200.,1760.,.097,.54,1.08,.0,.002)
		chime(i*.57,1318.51,.0,.17,.45)
	store_cue("arc")
	# A low punch opens into a sustained flare with a panned fly-through.
	tone(.0,216.,41.2,1.04,.43,"bass",.0,.008,.25,.28)
	sweep(.0,1530.,119.,1.12,.8,.8,.0,.012)
	for i in 2:
		var p:=.83 if i else -.83
		sweep(.03,228.,1580.+i*540.,1.61,.54,1.06,p,.98)
		sweep(.91+i*.095,1450.,170.,1.14,.45,.74,-p,.135)
		tone(.36,123.47,61.73,1.37,.155,"rotor",p,.67,.18,.7)
		for j in 23:
			sweep(.21+j*.052+random()*.092,6180.,1400.,.14,.28*random(),.71,p,.002)
	tone(1.04,124.,37.,.94,.33,"bass",.0,.013,.11)
	store_cue("sunfall")
	sweep(.0,687.,3980.,.59,.6,.63,.0,.01)
	tone(.0,138.,41.2,.88,.21,"bass",.0,.007,.19)
	for i in 8:
		var hz:float=[659.,830.61,987.76,1318.51][i%4]
		chime(.017+i*.059,hz*(1.5 if i>=4 else 1.),(.76 if i%2 else -.76),.15,.88)
	store_cue("dispel")
	quit(int(result!=OK))
