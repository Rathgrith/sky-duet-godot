extends RefCounted
## One 100 Hz, 460 ms history for a burning station. Fixed-size world-space
## samples do not turn with the wing. Reuse the sortie's three draw batches.
const STEP:=.01
const LIFE:=.46
const LIMIT:=47
var last:=-INF
var first:=.0
var tip:=Vector3.ZERO
var speed:=Vector3.ZERO
var count:=0
var path:=PackedVector3Array()
var carry:=PackedVector3Array()

func _init():
	path.resize(LIMIT)
	carry.resize(LIMIT)

func _push(t:float,p:Vector3,v:Vector3):
	var dt:=t-last
	if dt<0. or dt>.13 or tip.distance_squared_to(p)>65.*65.:
		count=0
		first=t
	var end:=floori((t-first+.000001)/STEP)
	while count<=end:
		var k:=clampf((first+count*STEP-last)/dt,0.,1.) if count and dt>0. else 1.
		path[count%LIMIT]=tip.lerp(p,k)
		carry[count%LIMIT]=speed.lerp(v,k)
		count+=1
	last=t
	tip=p
	speed=v

func draw(g,t:float,source:Vector3,slot:int,loss:float,age:float,linger:bool):
	var quiet:bool=not g.host.hud_shake
	var weight:=(.48+.56*smoothstep(4.,33.,loss))*smoothstep(0.,3.,loss)
	var tail:=.52*(1.-smoothstep(14.,34.,g.health)) if linger else .0
	var strength:=weight*maxf(tail,1.-smoothstep(.34,2.56,age))*(.55 if quiet else 1.)
	if strength<.006:return
	_push(t,source,g.jet_ai.vel if g.human or g.duo.recall else g.velocity)
	var eye:Vector3=g.cam.global_position
	var gain:=smoothstep(3.,11.,source.distance_to(eye))*strength
	var flash:=1.-smoothstep(.016,.28,age)
	var burn:=1.-smoothstep(.33,1.54,age)
	var seed:=slot*3.73+t
	var fx=g.fx
	if not quiet and burn>0.:
		fx._sprite(1,source,1.83*weight+1.52*flash,Color(1.,.162,.009,gain*burn*(.31+flash)),0.,0.)
		if flash>0.:fx._sprite(1,source,4.8*weight,Color(1.,.708,.292,gain*flash),3.,0.,.65,-.16,1.24)
	for i in range(maxi(0,count-LIMIT),count):
		var at:=first+i*STEP
		var elapsed:=maxf(.0,t-at)
		var u:=elapsed/LIFE
		var n:=at*109.+slot*17.2
		var drag:=.69*elapsed/(1.+1.46*elapsed)
		var w:=(.42+elapsed*4.9)*(.95+.29*sin(n))*(.73+.49*weight)
		var p:=path[i%LIMIT]+carry[i%LIMIT]*drag
		p+=elapsed*Vector3(.52+sin(n*2.6)*.55,3.9+sin(5.*seed+n)*1.46,.87*cos(2.3*n))
		var d:=eye.distance_to(p)
		var vfx:=strength*smoothstep(3.+w*1.44,11.+w*1.73,d)*(1.-smoothstep(.25,1.,u))
		if vfx<.004:continue
		var tint:=Color(.038,.031,.042) if sin(n)>.2 else Color(.010,.012,.019)
		tint.a=(.39+.105*cos(n*4.))*vfx
		fx._sprite(2,p,w,tint,2.,.0,1.19,n+u)
		if elapsed<.087 and burn>0. and not quiet:
			var shine:=vfx*burn*(1.-smoothstep(.008,.086,elapsed))*(.66+.28*cos(3.1*n))*(.37+flash)
			fx._sprite(1,p,w*1.55,Color(1.,.141,.01,shine),11.,.0,1.,n+u)
	if quiet or age>.71:return
	var basis:Basis=g.hero.global_basis
	var side:float=-1. if slot%2 else 1.
	for j in 26:
		var n:=slot*3.3+j*2.4
		var elapsed:=age-j*j*.00051
		if elapsed<=0. or elapsed>.375:continue
		var k:=elapsed/.375
		var x:=side*(3.6+10.4*sin(n))
		var y:=3.7+7.7*cos(n*1.91)
		var drag:=29.+25.*(1.+cos(6.92*n))
		var p:=source+basis*Vector3(x,y,drag*(.56+1.5*k))*elapsed
		p.y-=21.*elapsed*elapsed
		var alpha:=gain*smoothstep(3.4,9.4,p.distance_to(eye))*(1.-smoothstep(.33,1.,k))
		if alpha<=.003:continue
		var v:=basis*Vector3(x,y,drag*(.56+3.*k))
		v.y-=42.*elapsed
		fx._line(0,p,p-v*minf(elapsed,.013+.008*sin(n)),.018+.014*weight,.003,Color(1.,.266,.019,alpha),3.52)
		if j%3==0:
			fx._sprite(2,p,.045+.046*weight,Color(.034,.033,.053,alpha),12.,1.24,.56,n+elapsed*22.)
		else:
			fx._sprite(1,p,.163,Color(1.,.49,.078,alpha*.8),.0,.91)
