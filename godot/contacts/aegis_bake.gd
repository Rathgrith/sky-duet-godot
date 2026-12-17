extends "res://ambience/chant_bake.gd"
## Native render of the metal catch, split glass and Black Crown latch.
## Nine stereo positions keep the uneven partials on their own bearings.
var cues=preload("res://contacts/aegis_bank.gd").new()

func _wave(mode:String,partials:Array):
	var table:=PackedFloat32Array()
	table.resize(8192)
	var peak:=0.
	for i in 8192:
		var t:=TAU*i/8192.
		if partials.is_empty():table[i]=2.*asin(sin(t))/PI
		for j in partials.size():table[i]+=partials[j]*sin((j+1)*t)
		peak=maxf(peak,absf(table[i]))
	for i in 8192:table[i]/=peak
	waves[mode]=table

func _sound(index:int,p:float):
	if index==0:
		tone(0.,186.,57.,.239,.125,"rotor",p*.46,.003,.046,.31)
		sweep(0.,2040.,290.,.146,.18,.82,p,.003)
		tone(.009,324.,298.,.243,.061,"triangle",p,.004,.052,.23)
		tone(.012,807.,761.,.136,.033,"sine",p-.18,.003,.037)
		sweep(.053,1080.,418.,.094,.129,1.37,p+.23,.003)
		tone(.059,188.,107.,.137,.061,"bass",p+.19,.004,.063,.35)
	elif index==1:
		tone(0.,384.,112.,.214,.09,"harp",p*.53,.006,.053,.42)
		sweep(0.,790.,2460.,.198,.115,1.16,p,.017)
		tone(.007,592.,579.,.348,.069,"sine",p-.31,.005,.071)
		tone(.012,588.,606.,.311,.054,"sine",p+.31,.008,.069)
		tone(.037,995.,776.,.167,.03,"sine",p+.24,.004,.051)
		tone(.063,442.,434.,.273,.049,"bell",p-.17,.006,.055)
	else:
		tone(0.,207.,247.,.144,.059,"reed",-p*.52,.012,.21,.62)
		sweep(0.,318.,1090.,.18,.082,1.21,p,.063)
		if index==2:
			tone(.092,196.,147.,.236,.082,"rotor",p,.006,.13,.32)
			tone(.096,324.,298.,.184,.049,"triangle",p,.004,.064,.23)
		else:
			tone(.092,369.,440.,.266,.069,"bell",p,.012,.14,.24)
			tone(.101,584.,592.,.232,.039,"sine",p+.23,.017,.096)
	cues.clips.append(clip())

func _initialize():
	for mode in PARTS:build_table(mode)
	_wave("triangle",[])
	_wave("bell",[1.,.09,.26,.04,.017,.048])
	_wave("reed",[1.,.37,.24,.125,.101,.065,.03,.02])
	for i in 4:
		for p in range(-4,5):_sound(i,p*.13)
	quit(ResourceSaver.save(cues,"res://contacts/aegis_bank.res",ResourceSaver.FLAG_COMPRESS))
