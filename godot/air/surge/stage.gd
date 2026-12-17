extends Node3D
## World-space marks and trails, with the same phase and path as collisions.
const Batch=preload("res://duet/portal.gd").Batch
const Ribbon=preload("res://duet/portal_ray.gdshader")
const Pulse=preload("res://vfx/light.gdshader")
const Bead=preload("res://citadel/pattern/bead.gdshader")
var lines:Batch
var glow:Batch
var prongs:Batch
var rose:=Color("ff1343").srgb_to_linear()
var amber:=Color("ff9927").srgb_to_linear()
var indigo:=Color("7d5bff").srgb_to_linear()
var cyan:=Color("24e8ff").srgb_to_linear()
var snow:=Color("bafaff").srgb_to_linear()
var quiet:=1.

func _init():
	lines=Batch.new(self,Ribbon,1152,7)
	glow=Batch.new(self,Pulse,196,9)
	prongs=Batch.new(self,Bead,72,8)
	for batch in [lines,glow,prongs]:
		batch.data.custom_aabb=AABB(Vector3.ONE*-21000.,Vector3.ONE*42000.)

func spoke(s,angle:float)->Vector3:
	return s.right*cos(angle)+s.above*sin(angle)

func circle(s,center:Vector3,r:float,t:float,c:Color,a:float,width:float,dash:=0):
	for j in 48:
		if dash>0 and j%dash==0:continue
		var x:=TAU*j/48.+t
		lines.line(center+spoke(s,x)*r,center+spoke(s,x+TAU/48.)*r,width,c,a,2.4)

func render(g,s):
	quiet=1. if g.host.hud_shake else .48
	var phase:float=clampf(s.age/s.charge,0.,1.)
	var t:float=s.age-s.charge
	var load_:float=smoothstep(0.,.25,s.age)
	if s.kind==s.RAIL:_column(s,t,phase,load_)
	else:_flock(s,t,phase,load_)
	lines.publish()
	prongs.publish()
	glow.publish()

func _column(s,t:float,k:float,a:float):
	var origin:Vector3=s.start
	var direction:Vector3=origin.direction_to(s.mark)
	var rush:=smoothstep(.0,.35,k)
	var shrink:=1.-smoothstep(.04,.56,t)
	var dt:float=s.age
	var spin:float=dt*.92+2.2*k*k
	# Three concentric vanes turn in opposite directions. The inner set
	# collapses along the axis, then the outer ring recoils down the shaft.
	for j in 3:
		var radius:float=(97.+j*48.)*(.71+.29*rush)*(1.-.42*k*k)+maxf(.0,t)*144.
		var center:Vector3=origin+direction*(35.+j*111.+(1.-k)*66.+maxf(.0,t)*160.)
		var f:float=spin*(-1. if j==1 else 1.)+j*PI/3.
		var c:=cyan if j!=1 else indigo
		var alpha:float=shrink*a
		circle(s,center,radius,f,c,alpha,3.8,6)
		circle(s,center,radius*.93,-f,snow,alpha*.49,1.6,3)
		for i in 6:
			var q:Vector3=spoke(s,f+TAU*i/6.)
			var tip:Vector3=center+q*radius
			var foot:Vector3=center+q*radius*.69-direction*19.
			lines.line(foot,tip,6.,c,alpha,3.,1.25)
			lines.line(tip,center+spoke(s,f+TAU*i/6.+.22)*radius*.77,3.,c,alpha,4.)
			glow.sprite(tip,33.,c,alpha*.68,3.,2.6,1.,-f)
			if j==2:lines.line(tip,origin+direction*410.,2.3,cyan,alpha*rush*.76,3.,1.)
	if t<0.:
		var focal:Vector3=origin+direction*407.
		glow.sprite(focal,94.*(.17+k),cyan,a*.7,0.,2.)
		glow.sprite(focal,190.*k,snow,a*.8*quiet,3.,2.,1.,-spin*.43,1.64)
		for i in 40:
			var angle:=i*2.4+dt*.9
			var u:=fposmod(i*.247+dt*.73,1.)
			var v:=spoke(s,angle)
			var p:Vector3=focal+(v*294.-direction*331.)*(1.-u)
			lines.line(p,p.lerp(focal,.145),2.22,cyan,a*.83,2.,.19)
		# A narrow red axis foretells the actual column before it fires.
		lines.line(focal,s.mark+direction*760.,.83+1.38*k,rose,.72*a,3.3)
		var lock:Vector3=s.mark-direction*134.
		circle(s,lock,s.radius+35.*(1.-k),-dt,rose,.85*a,1.56,4)
		return
	var life:=1.-smoothstep(.19,.68,t)
	var power:float=life*quiet
	var w:float=s.radius*(.8+.2*exp(-t*11.))*life
	lines.line(origin,s.end,2.16*w,indigo,.65*power,2.35)
	lines.line(origin,s.end,1.12*w,cyan,.93*life,4.3*quiet)
	lines.line(origin,s.end,.43*w,Color.WHITE,power,6.)
	glow.sprite(origin,410.,snow,power,3.,5.,.6,t*.5,3.)
	for j in 3:
		var prev:=origin
		for i in range(1,55):
			var u:=float(i)/54.
			var v:=spoke(s,j*TAU/3.+u*31.-t*17.)
			var r:=w*(1.04+.26*sin(i*47.+j*13.+floorf(t*22.)*2.))
			var p:Vector3=origin.lerp(s.end,u)+v*r
			lines.line(prev,p,2.9,snow if j==1 else cyan,power*.85,3.7)
			prev=p
		var ring:Vector3=origin.lerp(s.end,clampf(t*2.08-j*.065,0.,1.))
		circle(s,ring,w*(2.4+j*.5),spin,cyan,.66*power,2.8,8)

func _flock(s,t:float,k:float,a:float):
	if t<.0:
		for i in 3:
			var f:float=s.age*(1.7+i*.17)
			var r:float=74.+33.*i-39.*k
			circle(s,s.start,r,f,amber if i==0 else rose,a*.83,2.56,4+i)
		for j in 7:
			var v:=spoke(s,TAU*j/7.+s.age*.7)
			glow.sprite(s.start+v*(182.-78.*k),31.,amber,.91*a,3.,3.,1.,s.age)
		glow.sprite(s.start,119.,rose,k*.68*quiet,0.,3.)
		return
	for f in s.flight:
		if f.dead or not f.fired:continue
		var body:Vector3=s.point(f,t)
		var fade:float=1.-smoothstep(f.arrival+.31,f.arrival+.55,t)
		var hot:=rose if f.site==0 else indigo if f.site==1 else amber
		var last:=body
		for q in range(1,19):
			var u:=float(q)/18.
			var moment:=t-u*.69
			var tail:Vector3=s.point(f,moment)
			var alpha:=fade*pow(1.-u,1.14)
			lines.line(tail,last,3.15+u*4.8,hot,alpha*.57,2.9*quiet)
			lines.line(tail,last,1.2,Color("ffe5bd"),alpha*.88,1.85*quiet)
			last=tail
			if moment<=f.delay:break
		var dir:Vector3=s.point(f,t-.01).direction_to(body)
		lines.line(body-dir*15.,body,1.97,hot,fade,3.,.63)
		prongs.sprite(body,4.35,hot,fade,1.,2.45)
		glow.sprite(body,19.,hot,fade*.76*quiet,3.,3.,1.,t*2.3)
		if t-f.delay<.25:
			glow.sprite(f.origin,82.,hot,quiet*(1.-smoothstep(.0,.25,t-f.delay)),3.,3.)
