extends RefCounted
## This flight is visual only until the next encounter takes over.
const M=preload("res://air/motion.gd")
const Livery=preload("res://cinema/crown.gd")
const PORTS=[Vector3(116,64,139),Vector3(-143,65,136),Vector3(171,57,131)]
const TIMES=[.33,.57,.83]
const TINTS=[Color("ffcc65"),Color("ff5645"),Color("78d3ff")]

static func depart(g,i:int,lead):
	var jet=g.Aircraft.make_jet(4,2)
	var paint=ShaderMaterial.new()
	paint.shader=Livery.SKIN
	paint.set_shader_parameter("tailArt",Livery.CREST)
	paint.set_shader_parameter("crownCodes",Livery.CODES)
	paint.set_shader_parameter("crownNo",i+1)
	Livery.new()._paint(jet,paint)
	g.add_child(jet)
	var start:Vector3=g.boss.body.transform*PORTS[i]
	var side:float=[0.,-1.,1.][i]
	var axis:Basis=lead.axis if lead else g.bastion.q
	var form:=Vector3.ZERO
	if lead: form=axis.inverse()*(lead.start-start)+Vector3(side*71.,side*26.+37.*i,52.*i)
	return {"id":i+1,"slot":-101-i,"at":TIMES[i],"jet":jet,"axis":axis,"start":start,
		"side":side,"form":form,"pos":start,"q":axis}

static func path(j,a:float)->Vector3:
	var t:=maxf(0.,a)
	var peel:=pow(maxf(0.,t-3.54),2.)
	var point:=Vector3(137.*t-39.*t*t+1.95*t*t*t+j.side*peel*17.,111.*t-6.*t*t+17.*peel,176.*t+15.*t*t-8.*peel)
	return point+j.form*smoothstep(.05,3.9,t)

static func rotation(j,t:float,delta:Vector3)->Basis:
	var d:=(path(j,t+.002)-delta).normalized()
	var bank:float=.27+.74*sin(t*1.18+j.side*.4)-j.side*.67*smoothstep(3.6,5.,t)
	return j.axis*M.attitude(M.bearing(d),asin(clampf(d.y,-1.,1.)),bank)

# Evaluate the recent trajectory backwards, independent of frame rate. Both
# tips reuse each sampled pose and stop exactly at the launch door.
static func vapour(g,j,t:float,i:int):
	var k:=smoothstep(68.,520.,g.cam.position.distance_to(j.pos))
	var power:=.28+.72*k
	var duration:=.82+.38*k
	var steps:=24 if g.host.quality else 12
	var seed_:int=1+j.id*42
	var pale:=Color("91bbff" if g.host.night else "d8ebff")
	var previous=[Vector3.ZERO,Vector3.ZERO]
	for n in steps+1:
		var u:=float(n)/steps
		var a:=t-duration*u
		if a<0.: break
		var delta:=path(j,a)
		var q:=rotation(j,a,delta)
		var center:Vector3=j.start+j.axis*delta
		var alpha:float=(1.-smoothstep(.05,1.,u))*power
		for side in 2:
			var p:=center+q*Vector3((11.8614+1.9*u)*(2*side-1),.076+1.4*sin(n*.37+seed_)*u,7.8864)
			if n:
				var w:=.52+1.22*u
				g.fx._line(3,previous[side],p,w,w,Color(pale,.79*alpha),1.42)
				g.fx._line(3,previous[side],p,2.69+6.*u,2.69+6.*u,Color("b6ccff",.27*alpha),1.)
			previous[side]=p
	var spark:=pow(maxf(0.,cos(2.9*t-.36*seed_)),14.)
	var dim:=1. if g.host.hud_shake else .55
	g.fx._sprite(1,j.pos+j.q*Vector3(0,2.41,-8.73),13.,Color(TINTS[i],dim*(.09+spark)*power),3.,1.,.52,-.14)

static func advance(g,clock:float,jets:Array):
	for i in 3:
		var t:float=clock-TIMES[i]
		if t<0.: break
		if jets.size()<=i: jets.append(depart(g,i,jets[0] if i else null))
		var j=jets[i]
		var delta:=path(j,t)
		j.pos=j.start+j.axis*delta
		j.q=rotation(j,t,delta)
		vapour(g,j,t,i)
		j.jet.transform=Transform3D(j.q.scaled(Vector3.ONE*1.59),j.pos)
		g.Aircraft.animate_unit(j.jet,0.,0.,true)
		var flare:=smoothstep(0.,.08,t)*(1.-smoothstep(.17,.65,t))
		if flare>.001:
			g.fx._sprite(1,j.start,97.,Color("ffa251",flare*.62),3.,0.,.42)
			for k in 9:
				var p:Vector3=j.start+j.axis*Vector3(27.*cos(43.+42*i+k*2.4),18.*sin(k*1.2),-47.*t)
				g.fx._sprite(2,p,18.+71.*t,Color("d8ebff",flare*.41),2.,0.,.75,k*2.1)
		for side in [-1.,1.]:
			var engine:Vector3=j.pos+j.q*Vector3(side*2.38,0.,14.6)
			g.fx._sprite(1,engine,7.7,Color("926fff",.45),0.,1.6)
			g.fx._line(0,engine,engine+j.q.z*10.,2.7,.08,Color(TINTS[i],.83),1.24)
			g.fx._sprite(1,j.jet.transform*Vector3(side*7.46,.03,4.96),3.,Color(TINTS[i],.83),3.,1.8)
