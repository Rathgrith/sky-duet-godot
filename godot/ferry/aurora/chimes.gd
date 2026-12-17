extends "res://ambience/chant_bake.gd"
## Offline score for the prism. Render from the project using
## --headless --script res://ferry/aurora/chimes.gd
## Five short stereo cues keep their rhythm even through a time dilation.
var result:=OK

func save_cue(id:String):
	var audio:=clip()
	var error:=ResourceSaver.save(audio,"res://ferry/aurora/"+id+".res",ResourceSaver.FLAG_COMPRESS)
	if error!=OK:result=error
	print("PRISM    ",id,"    ",snappedf(audio.get_length(),.01)," s")

func _initialize():
	for mode in PARTS:build_table(mode)
	# An open fifth separates into two voices, then a high glass harmonic
	# closes at the instant the three waves commit to their paths.
	tone(.0,87.3,146.83,.94,.22,"bass",0.,.011,.17,.57)
	for i in 2:
		var p:=.76 if i else -.76
		var pitch:=440. if i else 293.66
		sweep(.06,253.,1930.+380.*i,1.23,.47,1.38,p,.42)
		tone(.04,147.,pitch,1.37,.108,"strings",p,.37,.22,.56)
		chime(.077+i*.076,pitch*2.,p,.17,1.03)
		chime(.4+i*.125,pitch*3.,p,.094,.87)
	sweep(.68,420.,3820.,.52,.38,1.51,0.,.22)
	chime(.93,1174.64,0.,.24,.78)
	save_cue("divide")
	# The two echoes have opposite stereo pans. The original sings the
	# lower tonic from the middle, with more body and a longer decay.
	for i in 3:
		var pan:float=[-.77,.77,0.][i]
		var base:float=[587.33,440.,293.66][i]
		var gain:=1. if i<2 else 1.26
		tone(0.,base*2.,base,.55,.154,"sine",pan,.016,.18,.34)
		tone(.016,base*.5,base*.125,.64,.19*gain,"rotor",pan*.46,.026,.23)
		sweep(0.,3820.,420.,.83,.44*gain,.97,pan,.06)
		sweep(.21,357.,2560.,.91,.31,1.58,pan*.54,.34)
		chime(.21,base*2.,-pan*.43,.11,.94)
		# Wind rising to a single soft crack as the fold crosses the player.
		sweep(.52,366.,3620.,.43,.42,1.13,-pan*.43,.22)
		tone(.733,216.,49.,.49,.24*gain,"bass",0.,.006,.068,.47)
		sweep(.731,2780.,150.,.48,.43*gain,.86,pan*.72,.008)
		save_cue(["west","east","coda"][i])
	for i in 12:
		var side:=1. if i%2 else -1.
		var tone_:float=[1174.66,1318.51,1760.,2349.32,2637.02,3520.][i%6]
		chime(.042*i,tone_*(.5 if i>5 else 1.),side*(.31+.04*i),.116,.75)
	sweep(.0,3780.,734.,.61,.59,.84,0.,.007)
	tone(.0,293.66,146.83,.85,.19,"harp",0.,.013,.19)
	save_cue("shatter")
	quit(int(result!=OK))
