extends RefCounted
## Sweep points on the actual airframe between two simulation poses. The
## look-ahead only feeds the HUD, camera and sound. It never steers the jet.
const DIMENSIONS:=[Vector3(10.3,7.32,5.86),Vector3(8.8,6.73,3.72),Vector3(9.35,5.9,7.49),Vector3(7.45,5.46,5.1)]
const SOLO:=[Vector3(0,-.86,0),Vector3(0,.87,0)]
var probes:=[]
var alert:=false
var next:=0.
var tone:=0.
var water:=false

func _init():
	for d in DIMENSIONS:
		probes.append([Vector3(0,-1.38,0),Vector3(0,1.18,0),Vector3(0,0,-d.x),Vector3(0,0,d.x*.89),Vector3(0,3.35,d.x*.75),
			Vector3(d.y,0,d.z),Vector3(-d.y,0,d.z),Vector3(.54*d.y,-.49,.64*d.z),Vector3(-.54*d.y,-.49,.64*d.z)])

func _height(g,p:Vector3)->float:
	var h:float=g.sky.height_at(p.x,p.z)
	if g.mission==1 and p.y<2460.:
		h=maxf(h,g.ridge.surfaces.height(p,g.ridge.age))
	if g.mission==3 and p.y<690. and g.ferry:h=maxf(h,g.ferry.height(p))
	return h

# Outer summits in the valley rise well above 2600 m. The height texture
# encodes terrain in eighths of a metre with a -2048 m offset, up to 6144.
func _ceiling(g)->float:
	return 6160. if g.mission==1 else 2600.

func hit(g,old:Vector3,before:Basis,solo:bool)->float:
	water=false
	if minf(g.pos.y,old.y)>_ceiling(g):return -1.
	var after:Basis=Basis.IDENTITY if solo else g.hero.basis.orthonormalized()
	var turn:=0. if solo else before.get_rotation_quaternion().angle_to(after.get_rotation_quaternion())*11.
	var steps:=maxi(1,ceili((old.distance_to(g.pos)+turn)/1.72))
	var earliest:=1.01
	for offset:Vector3 in (SOLO if solo else probes[g.host.plane]):
		var a:=old+before*offset
		var b:Vector3=g.pos+after*offset
		for i in range(1,steps+1):
			var u:=float(i)/steps
			if u>=earliest:break
			var p:=a.lerp(b,u)
			var h:=_height(g,p)
			if p.y<=h:
				earliest=u
				water=absf(g.sky.water_level-h)<.01
				break
		if g.sky.harbor:
			var edge:float=g.scenery_fraction(a,b)
			if edge<earliest:
				earliest=edge
				water=false
		elif earliest>1. and g.hits_scenery(a,b):
			earliest=1.
			water=false
	return earliest if earliest<=1. else -1.

func contact(g,old:Vector3,before:Basis,solo:bool):
	var at:=hit(g,old,before,solo)
	if at<0.:return
	g.pos=old.lerp(g.pos,at)
	if solo:g.pilot.position=g.pos
	else:g.hero.position=g.pos
	g.ended(false,"触水坠毁" if water else "撞击地形")

func _approach(g,p:Vector3,ahead:float,margin:float)->float:
	var end:Vector3=p+g.velocity*ahead
	var low:=Vector3.UP*margin
	return ahead*minf(g.scenery_fraction(p,end),g.scenery_fraction(p-low,end-low))

func estimate(g)->float:
	var wide:bool=not g.human and not g.duo.recall and g.pos.y<2110.
	var l:Vector3=g.hero.basis*probes[g.host.plane][5] if wide else Vector3.ZERO
	var r:Vector3=g.hero.basis*probes[g.host.plane][6] if wide else Vector3.ZERO
	var lead:=INF
	if g.sky.harbor:
		lead=_approach(g,g.pos,1.92,2.4)
		if wide:
			for tip in [g.pos+l,g.pos+r]:
				lead=minf(lead,_approach(g,tip,1.2,1.2))
	var count:=maxi(12,ceili(g.velocity.length()*.24))
	for j in range(1,count+1):
		var t:=j*1.92/count
		if t>=lead:return lead
		var p:Vector3=g.pos+g.velocity*t
		if p.y<=_height(g,p)+2.4:return t
		if wide and t<1.2 and (p.y+l.y<=_height(g,p+l)+1.2 or p.y+r.y<=_height(g,p+r)+1.2):return t
	if g.sky.harbor:return lead
	if g.hits_scenery(g.pos,g.pos+g.velocity*1.92):return 1.92
	if wide and (g.hits_scenery(g.pos+l,g.pos+l+g.velocity*1.2) or g.hits_scenery(g.pos+r,g.pos+r+g.velocity*1.2)):return 1.2
	return INF

func update(g):
	if g.pos.y>_ceiling(g) or g.down or g.cut:
		alert=false
		return
	if g.time<next:return
	next=g.time+.067
	var eta:=estimate(g)
	alert=is_finite(eta)
	if alert and g.time>=tone:
		tone=g.time+(.42 if eta<.64 else .81)
		g.sound.play("danger",-11,.83)
