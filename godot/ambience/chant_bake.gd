extends SceneTree
## Offline, native instrument render. Run from the project with
## godot --headless --script res://ambience/chant_bake.gd
const RATE:=24000
const PARTS={
 "strings":[1.,.26,.29,.065,.113,.068,.042,.038,.022,.014,.008],
 "harp":[1.,.39,.14,.03,.05,.01],
 "bass":[1.,.64,.28,.10,.14,.08,.035],
 "rotor":[1.,.58,.20,.08,.17,.087,.051,.063]
}
const CHARMS=[293.66,440.,587.33,659.25,880.,659.25,587.33,440.,493.88,659.25]
const STARS=[293.66,369.99,440.,587.33,659.25,880.,587.33]
var bank=preload("res://ambience/chant_bank.gd").new()
var waves:={}
var state:=1
var target:=PackedFloat32Array()

func random()->float:
	state=(state+0x6d2b79f5)&0xffffffff
	var t:=((state^(state>>15))*(1|state))&0xffffffff
	t=((t+((t^(t>>7))*(61|t)))^t)&0xffffffff
	return float(t^(t>>14))/4294967296.

func pcm(data:PackedFloat32Array,hz:int,loop:=false,stereo:=false,norm:=false)->AudioStreamWAV:
	var peak:=.01 if norm else 1.
	for x in data:peak=maxf(absf(x),peak)
	var bytes:=PackedByteArray()
	bytes.resize(data.size()*2)
	for i in data.size():bytes.encode_s16(i*2,roundi(data[i]*32760./peak))
	var wav:=AudioStreamWAV.new()
	wav.mix_rate=hz
	wav.stereo=stereo
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.data=bytes
	if loop:
		wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
		wav.loop_end=data.size()
	return wav


func build_table(mode:String):
	var table:=PackedFloat32Array()
	table.resize(8192)
	var peak:=0.
	for i in table.size():
		for j in PARTS[mode].size():
			table[i]+=sin(TAU*i*(j+1)/8192.)*PARTS[mode][j]
		peak=maxf(absf(table[i]),peak)
	for i in table.size():table[i]/=peak
	waves[mode]=table

func tone(at:float,hz:float,end:float,span:float,gain:float,mode:String,pan:float,rise:float,sustain:float,slide:=.76):
	sweep(at,hz,end,span,gain,0.,pan,rise,mode,sustain,slide)

func sweep(at:float,start:float,finish:float,span:float,gain:float,q:float,pan:float,rise:float,mode:String="band",sustain:=.08,slide:=.69):
	target.resize(maxi(target.size(),2*(roundi(at*RATE)+int(span*RATE))))
	var knee:=rise+(span-rise)*sustain
	var left:=cos((pan+1.)*PI*.25)
	var right:=sin((pan+1.)*PI*.25)
	if is_zero_approx(pan):
		left=1.
		right=1.
	var table:PackedFloat32Array=waves.get(mode,PackedFloat32Array())
	var phase:=0.
	var x1:=0.
	var x2:=0.
	var y1:=0.
	var y2:=0.
	for i in int(span*RATE):
		var t:=float(i)/RATE
		var hz:=start*pow(finish/start,minf(1.,t/(span*slide)))
		var env:=t/rise if t<rise else lerpf(1.,.79,(t-rise)/(knee-rise)) if t<knee else .79*pow(.0001/(.79*gain),(t-knee)/(span-knee))
		var v:float
		var w:=TAU*hz/RATE
		if mode=="band":
			var x:float=(random()*2.-1.)*.93*sqrt(float(RATE)/44100.)
			var a:=sin(w)/(2.*q)
			var b:=cos(w)
			var input:=a*(x-x2)
			v=(input+2.*b*y1-(1.-a)*y2)/(1.+a)
			x2=x1
			x1=x
			y2=y1
			y1=v
		else:
			phase+=w
			v=sin(phase) if table.is_empty() else table[int(phase*8192./TAU)&8191]
		var j:=2*(i+roundi(at*RATE))
		target[j]+=v*gain*left*env
		target[j+1]+=v*gain*right*env

func clip()->AudioStreamWAV:
	var wav:=pcm(target,RATE,false,true)
	target.clear()
	return wav

func chime(t:float,f:float,pan:float,level:float,span:float):
	tone(t,f*1.006,f,span,level,"sine",pan,.005,.051,.16)
	tone(t+.017,f*.996,f*.994,span*.86,level*.43,"sine",-pan*.68,.024,.045)
	tone(t,f*2.71,f*2.69,span*.29,level*.27,"sine",pan,.003,.037)

func charms(i:int):
	var pan:=-.64*cos(TAU*i/10.)
	if i==0:
		tone(0.,168.,73.,.49,.108,"bass",0.,.009,.063,.38)
		sweep(0.,336.,1820.,.61,.164,.91,.17,.086)
	var strong:=i%2==0
	chime(0.,CHARMS[i],pan,.095 if i==0 else .067 if strong else .044,.93 if strong else .58)
	sweep(0.,1730.,376.,.133,.12 if strong else .079,1.21,pan,.009)
	if strong:tone(0.,294.,147.,.16,.045,"harp",pan*.56,.004,.053,.47)
	bank.dream.append(clip())

func stars(i:int):
	var start:=i<7
	var pan:=.71*cos(i*PI/6.) if start else .54*cos(i*PI/2.)
	var f:float=STARS[i] if start else 440. if i%2 else 587.33
	var g:float=STARS[6-i]*.5 if start else 146.83 if i%2 else 220.
	chime(0.,f,pan,.056 if start else .032,.72 if start else 1.06)
	tone(.021,g*.97,g,.46 if start else 1.16,.054 if start else .035,"strings",-pan,.035,.18,.19)
	if i==0:
		sweep(0.,174.,1570.,.74,.231,.76,0.,.123)
		tone(0.,73.,147.,.57,.089,"bass",0.,.053,.27)
	if i==3:
		tone(0.,177.,48.,.76,.146,"rotor",0.,.005,.075,.28)
		for side in [-1.,1.]:sweep(0.,1260.,173.,.69,.192,.73,side*.61,.016)
	bank.lead.append(pcm(target,RATE,false,true))
	if is_zero_approx(pan):
		bank.mirror.append(bank.lead.back())
		target.clear()
		return
	for n in range(0,target.size(),2):
		var t:=target[n]
		target[n]=target[n+1]
		target[n+1]=t
	bank.mirror.append(clip())

func beam_layers():
	for wave in ["rotor","strings","air"]:
		var a:=PackedFloat32Array()
		a.resize(ceili(RATE*(3.717 if wave=="air" else 4.5)))
		var hz:=73. if wave=="rotor" else 148.
		for n in a.size():
			a[n]=(random()*2.-1.)*.93*sqrt(float(RATE)/44100.) if wave=="air" else waves[wave][int(n*hz*8192./RATE)&8191]
		bank.layers.append(pcm(a,RATE))
	tone(0.,202.,47.,.65,.149,"rotor",0.,.005,.072,.31)
	bank.cues.low=clip()
	sweep(0.,1610.,112.,.59,.285,.76,0.,.006)
	bank.cues.near=clip()
	tone(0.,81.,440.,.52,.092,"strings",0.,.032,.26,.54)
	sweep(.034,203.,1460.,.66,.217,.84,0.,.064)
	bank.cues.far=clip()
	tone(0.,147.,45.,.65,.083,"bass",0.,.011,.08)
	sweep(0.,1340.,142.,.67,.19,.83,0.,.022)
	bank.cues.release=clip()

func _initialize():
	for mode in PARTS:build_table(mode)
	for i in 10:charms(i)
	for i in 11:stars(i)
	chime(0.,293.66,0.,.072,1.54)
	chime(.072,587.33,.31,.037,1.17)
	bank.cues.home=clip()
	chime(0.,440.,-.41,.047,1.12)
	tone(.041,220.,146.83,1.29,.064,"harp",.41,.024,.14,.26)
	bank.cues.outro=clip()
	beam_layers()
	for key in ["beam","hit"]:
		sweep(0.,1180.,282.,.15,.108,.84,0.,.006)
		if key=="hit":tone(0.,589.,441.,.19,.033,"harp",0.,.005,.045)
		bank.cues[key]=clip()
	quit(ResourceSaver.save(bank,"res://ambience/chant_bank.res",ResourceSaver.FLAG_COMPRESS))
