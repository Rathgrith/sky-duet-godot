extends "res://ambience/chant_bake.gd"
## Offline only. Reuse the same native oscillator tables and filters as
## the spell score. Run with --headless --script res://ambience/pass_bake.gd.
var samples=preload("res://ambience/pass_bank.gd").new()

func brush(key:String):
	var data:=PackedFloat32Array()
	var wind:=key=="brush"
	data.resize(4992 if wind else 7936)
	state=6619
	var slow:=0.
	var fast:=0.
	for i in data.size():
		var t:=i/32000.
		var n:=random()*2.-1.
		slow+=.064*(n-slow)
		fast+=(.17+.39*exp(-64.*t))*(n-fast)
		var breath:=fast-slow
		var y:float
		if wind:
			var swish:=exp(-59.*absf(t-.017))+.39*exp(-49.*absf(t-.047))
			var bend:=TAU*(154.*t+4.2*(1.-exp(-56.*t)))
			y=(2.5*breath+.87*slow+.123*sin(bend))*swish
		else:
			var a:=TAU*(587.33*t+.13*(1.-exp(-110.*t)))
			var rim:=.26*sin(a*2.18)+.51*sin(.5*a) if key=="jet" else .33*sin(a*2.01)+.19*sin(a*2.74) if key=="bell" else .41*sin(a*1.5)+.21*sin(a*3.005)
			y=sin(a)*exp(-22.*t)+rim*exp(-34.*t)+.52*breath*exp(-144.*t)
			if key=="glass" and t>.034:y+=.32*sin(a*2.)*smoothstep(.034,.041,t)*exp(-40.*(t-.041))
		data[i]=y*minf(1.,minf(i/63.,(data.size()-1-i)/528.))
	if not wind:
		var head:=PackedFloat32Array()
		head.resize(roundi(samples.LEAD*32000.))
		head.append_array(data)
		data=head
	samples.graze[key]=pcm(data,32000,false,false,true)

func low(at:float,start:float,finish:float,span:float,gain:float,q:float,rise:float):
	var offset:=roundi(at*RATE)
	target.resize(maxi(target.size(),2*(offset+int(span*RATE))))
	var knee:=rise+(span-rise)*.08
	var x1:=0.
	var x2:=0.
	var y1:=0.
	var y2:=0.
	for i in int(span*RATE):
		var t:=float(i)/RATE
		var hz:=start*pow(finish/start,minf(1.,t/(span*.69)))
		var w:=TAU*hz/RATE
		var a:=sin(w)/(2.*q)
		var b:=cos(w)
		var x:float=(random()*2.-1.)*.93*sqrt(float(RATE)/44100.)
		var v:=((1.-b)*.5*(x+2.*x1+x2)+2.*b*y1-(1.-a)*y2)/(1.+a)
		x2=x1
		x1=x
		y2=y1
		y1=v
		var env:=t/rise if t<rise else lerpf(1.,.79,(t-rise)/(knee-rise)) if t<knee else .79*pow(.0001/(.79*gain),(t-knee)/(span-knee))
		target[2*(i+offset)]+=v*gain*env
		target[2*(i+offset)+1]+=v*gain*env

func signal_notes(at:float,notes:Array,step:float,volume:float,wave:="bell"):
	for i in notes.size():
		var hz:=440.*pow(2.,(notes[i]-69)/12.)
		tone(at+i*step,hz,hz,.54,volume,wave,.17 if i%2 else -.17,.006,.053)

func save(name_:String):
	samples.cues[name_]=clip()

func relay():
	signal_notes(0.,[76,83],.085,.055,"harp")
	save("ready")
	signal_notes(.08,[62,69,76,81],.051,.071,"harp")
	save("link")
	for i in 2:
		signal_notes(0.,[74+i*4],0.,.052)
		save("spirit%d"%(i+1))
	signal_notes(0.,[74,78,81],.074,.077)
	save("spirit3")
	signal_notes(.19,[81,78,74,69],.085,.078,"harp")
	save("bank")
	signal_notes(0.,[74,79,81],.046,.069)
	save("pair")
	signal_notes(0.,[74,81,86,90],.057,.108)
	save("sync")

func dock():
	for pilot in 2:
		sweep(0.,185.,3710.,.71,.344,.83,0.,.198)
		tone(.075,81.,493.,.68,.18,"bass",0.,.078,.21)
		if pilot:
			signal_notes(.117,[62,69,76,81,86],.067,.072)
			tone(.28,987.,1480.,.46,.049,"sine",.32,.073,.11)
		else:
			signal_notes(.132,[62,67,69,74],.077,.086,"harp")
			for j in 3:sweep(.2+j*.111,3250.,1020.,.118,.096,1.26,.37 if j%2 else -.37,.012)
		save("detach%d"%pilot)
	sweep(0.,2440.,183.,.59,.342,.7,0.,.037)
	tone(0.,336.,65.,.55,.18,"rotor",0.,.022,.14)
	signal_notes(.062,[76,69,62],.058,.076,"harp")
	save("recall")
	for pilot in 3:
		sweep(0.,1790.,420.,.225,.086,.75,0.,.003)
		tone(0.,139.,66.,.255,.102,"bass",0.,.012,.08)
		if pilot<2:signal_notes(.015,[81,86,93] if pilot else [69,74,81],.068,.081,"bell" if pilot else "harp")
		save("contact%d"%pilot)

func dash(pilot:int,angle:int):
	var pan:=angle*.25
	sweep(0.,3456.,266.,.419,.306,.81,pan*.51,.022)
	tone(0.,436.,71.,.356,.084,"triangle",-pan*.25,.006,.001)
	var level:=.105 if pilot else .149
	sweep(.048,1180. if pilot else 1720.,363.,.257,level,.79,-pan*.54,.044)
	sweep(.243,755. if pilot else 1035.,278.,.232,level*.82,.67,pan*.4,.02)
	if pilot:
		for i in 3:
			var f:float=[880.,1318.51,1760.][i]
			tone(.036+i*.048,f*.992,f,.34-i*.041,.061-i*.012,"bell",pan*(.31+i*.22),.009,.001)
	else:
		tone(.027,587.,588.,.28,.071,"harp",pan*.43,.006,.001)
		tone(.084,880.,882.,.29,.047,"harp",pan*.72,.006,.001)
		for i in 3:sweep(.074+.065*i,5420.,1850.,.113,.122-i*.023,1.18,pan*(.36+.21*i),.011)
	save("dash%d_%d"%[pilot,angle])

func launch(pilot:int,units:int):
	var k:=.78+.105*units
	tone(0.,171.,49.,.31,.167*k,"rotor",0.,.003,.05,.27)
	low(0.,860.,135.,.27,.35*k,.73,.005)
	var f:=377. if pilot else 269.
	for side in [-1.,1.]:
		var at:=.039 if side>0. else .011
		sweep(at,398.,1710.+units*220.,.279,.148*k,.93,side*.59,.026)
		tone(at,f*.48,f*k*(1.+side*.018),.307,.043*k,"triangle" if pilot else "sine",side*.41,.017,.23,.84)
	save("ignite%d_%d"%[pilot,units])

func erase(pilot:int,n:int,refill:bool):
	var side:float=(1. if n%2 else -1.)*(-.57 if pilot else .57)
	var f:float=(1280. if pilot else 960.)*(1.+.067*(n%3))
	sweep(0.,4130.,764.,.088,.147,1.23,side,.002)
	tone(0.,f,f*.47,.103,.043,"sine",side*.73,.002,.06,.36)
	tone(.014,207.,96.,.088,.054,"triangle",side*.29,.003,.08,.51)
	if refill:sweep(.068,2170.,373.,.063,.112,1.4,-side*.36,.002)
	save("clear%d_%d"%[pilot,6 if refill else n])

func cutoff(pilot:int):
	sweep(0.,1850.,214.,.225,.199,.84,0.,.007)
	tone(0.,356. if pilot else 284.,85.,.262,.079,"triangle",0.,.006,.14,.54)
	tone(.061,119.,38.,.32,.117,"rotor",0.,.012,.09,.46)
	low(.074,422.,82.,.31,.26,.83,.02)
	save("end%d"%pilot)

func _initialize():
	for mode in PARTS:build_table(mode)
	var bell:=PackedFloat32Array()
	var tri:=PackedFloat32Array()
	bell.resize(8192)
	tri.resize(8192)
	var peak:=0.
	for i in 8192:
		var a:=TAU*i/8192.
		tri[i]=2.*asin(sin(a))/PI
		bell[i]=sin(a)+.09*sin(2.*a)+.26*sin(3.*a)+.04*sin(4.*a)+.017*sin(5.*a)+.048*sin(6.*a)
		peak=maxf(peak,absf(bell[i]))
	for i in 8192:bell[i]/=peak
	waves["bell"]=bell
	waves["triangle"]=tri
	for key in ["brush","jet","bell","glass"]:brush(key)
	relay()
	dock()
	for i in 2:
		for angle in range(-4,5):dash(i,angle)
		for units in range(1,4):launch(i,units)
		for n in 6:erase(i,n,false)
		erase(i,0,true)
		cutoff(i)
	quit(ResourceSaver.save(samples,"res://ambience/pass_bank.res",ResourceSaver.FLAG_COMPRESS))
