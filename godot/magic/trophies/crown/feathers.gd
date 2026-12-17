extends Node3D
## A single forged feather mesh is shared by the six folding vanes.
## All luminous strokes are transient. Repeating draw() does not move,
## acquire, release or spend a feather.
const Path=preload("res://magic/trophies/crown/choreography.gd")
const Forge=preload("res://magic/ordnance/forge.gd")
const Ink=preload("res://magic/trophies/crown/filigree.gdshader")
const SUN:=Color(2.4,1.16,.15)
const IVORY:=Color(1.93,1.69,.81)
const RED:=Color(1.73,.054,.17)
const COLORS:=[SUN,Color(1.96,.34,.47),Color(.16,1.53,2.11)]
var quills:Array[MeshInstance3D]=[]
var metal:=ShaderMaterial.new()

func _shape()->ArrayMesh:
	var k=Forge.new()
	k.setup(Color("ffb732"))
	# Tapered black lacquer barbs bound in gold, with inset ivory tips.
	for side in [-1.,1.]:
		for j in 6:
			var y:float=-.657+j*.202
			var w:float=(.087+.215*sin(.22+j*.504))*(1. if side>0. else .83)
			var lift:=.32+.082*cos(float(j))
			var a:=Vector3(.011*side,y,.0)
			var b:=Vector3(w*side,y+lift,.0)
			var c:=Vector3(w*.91*side,y+lift+.146,.0)
			var d:=a+Vector3.UP*.171
			k.plate([a,b,c,d],.039,"gold")
			k.plate([a.lerp(d,.24),b.lerp(c,.13),b.lerp(c,.68),a.lerp(d,.87)],.044,"black" if j%3!=2 else "dark")
			k.plate([a.lerp(d,.77),b.lerp(c,.82),c,d],.048,"glow" if j%2==0 else "gold")
	k.rod(Vector3.DOWN*.87,Vector3.UP*.99,.034,"gold",.009,8)
	k.plate([Vector3(-.085,.49,0.),Vector3(0.,1.079,0.),Vector3(.085,.49,0.),Vector3(.0,.29,.0)],.054,"light")
	k.ring(Vector3.DOWN*.63,.093,.019,"gold")
	k.egg(Vector3.DOWN*.63,Vector3(.068,.098,.072),"glow")
	return k.bake()

func _init():
	metal.shader=Ink
	var mesh:=_shape()
	for i in 6:
		var node:=MeshInstance3D.new()
		node.mesh=mesh
		node.name="Quill%d"%(i+1)
		node.material_override=metal
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		quills.append(node)
		add_child(node)
		node.hide()

func _fan(g,s,b:Basis,k:float,strong:bool):
	var t:float=s.age
	var size:float=k*(1.21 if strong else .96)
	for i in 6:
		var side:=2.*(i%2)-1.
		var level:=float(i>>1)
		var pose:=Basis.from_euler(Vector3(.093+.15*sin(t*4.+level),side*.22,-side*(.93-.21*level+.057*sin(4.7*t))))
		var p:Vector3=g.pos+b*Path.perch(i,t)
		quills[i].visible=k>.005
		quills[i].transform=Transform3D((b*pose).scaled_local(Vector3.ONE*maxf(.001,size)),p)
		var pin:=p-b*pose.y*(.63*size)
		var last:Vector3=g.pos+b*Path.perch(i-2,t) if i>=2 else g.pos+b*Vector3(.43*side,-.27,.0)
		g.fx._line(0,last,pin,.018,.037,Color(SUN,.68*k),1.54)
		g.fx.orb(pin,.19*size,IVORY)
		var tip:=p+b*pose.y*size
		g.fx._sprite(1,tip,.16*size,SUN,2.,1.,1.,t,1.48)
		if strong:
			g.fx._line(0,pin,p+.79*size*(b*pose.y),.048,.016,Color(IVORY,.86),2.)
	# A three-spiked crown appears over the pilot at the release window.
	if strong:
		var start:Vector3=g.pos+b*Vector3(.0,1.43,-.05)
		var prev:=start
		for j in 7:
			var x:=float(j-3)*.197
			var y:=.0 if j%2==0 else .31 if j==3 else .208
			var point:=start+b*Vector3(x,y,.0)
			if j:g.fx._line(0,prev,point,.021,.021,IVORY,2.12)
			if j%2==1:g.fx.orb(point,.101,IVORY)
			prev=point

func _marks(g,s):
	for i in s.marks.size():
		var u=s.marks[i]
		if not u.alive:continue
		var p:Vector3=g.aim(u)
		var d:Vector3=p-g.pos
		var b:=Path.frame(d)
		var r:float=maxf(u.radius+10.,d.length()*.034)
		var tint:Color=COLORS[i]
		for side in [-1.,1.]:
			var tip:Vector3=p+b.x*side*r
			for up in [-1.,1.]:
				var corner:Vector3=tip+b.y*up*r*.26+b.x*side*r*.24
				g.fx._line(0,corner,tip,r*.016,r*.049,Color(tint,.86),1.79)
			g.fx.orb(tip,r*.13,Color(tint,.88))

func _impact(g,p:Vector3,b:Basis,k:float,color:Color):
	var r:=11.+52.*sqrt(k)
	var light:=1.-smoothstep(.03,1.,k)
	for j in 7:
		var v:=b.x.rotated(b.z,TAU*j/7.+.44*k)
		var tip:=p+v*r*(.72 if j%2 else 1.)
		g.fx._line(0,p+v*r*.45,tip,2.14*light,.19,Color(color,light),1.87)
	g.fx._sprite(1,p,r*.79,Color(IVORY,.8*light),2.,2.,1.,k*1.9,1.62)

func _flight(g,s,b:Basis):
	var time:float=s.age-s.launch
	for i in 6:
		var f:Dictionary=s.flight[i]
		var color:Color=SUN if s.gold else Color(1.52,.57,.18)
		var node:=quills[i]
		node.visible=time<f.stop
		var t:=minf(time,f.stop)
		var p:=Path.point(f,t)
		var k:=smoothstep(.0,.23,t-f.delay)
		var side:=2.*(i%2)-1.
		var fade:=1.-smoothstep(.0,.28,time-t)
		if node.visible:
			var direction:=p.direction_to(Path.point(f,t+.017))
			var arrow:=Path.frame(direction)*Basis(Vector3.RIGHT,-PI*.5)*Basis(Vector3.UP,side*2.21*t)
			var out:=b*Basis(Vector3.BACK,-side*(.93-.21*float(i>>1)))
			var scale_:=1.+k*4.35
			node.transform=Transform3D(out.slerp(arrow,k).scaled_local(Vector3.ONE*scale_),p)
			var flare:float=smoothstep(.64,.99,(t-f.delay)/f.travel)
			var core:float=scale_*.52+flare*(17. if s.gold else 9.)
			g.fx.orb(p,core,color)
			if flare>.01:
				for j in 3:
					var spark:=b.x.rotated(b.z,side*t*3.4+TAU*j/3.)
					g.fx._line(0,p+spark*core*.32,p+spark*core*1.95,core*.19,.54,IVORY,1.55)
		elif f.impact:_impact(g,p,b,clampf((time-t)/s.FADE,.0,1.),color)
		if fade<=.0:continue
		var prev:=p
		for j in range(1,13):
			var phase:=float(j)/12.
			var q:=Path.point(f,maxf(.0,t-phase*.36))
			if q.is_equal_approx(prev):break
			var span:=smoothstep(.0,.15,t-f.delay-phase*.36)
			var size:float=(.078+3.44*k*span)*(1.13-phase)
			g.fx._line(0,q,prev,size*.68,size,Color(color,fade*(1.-phase*.92)),1.86)
			if j<10:
				var offset:=b.x*side*k*span*(2.8+2.9*phase)
				g.fx._line(0,q+offset,prev+offset,size*.33,size*.52,Color(RED,.81*fade*(1.-phase)),1.62)
			prev=q

func draw(g,s):
	var b:=Path.frame(g.front)
	var strong:bool=s.gold or s.launch<.0 and s.age>=s.GOLD_START and s.age<=s.GOLD_END
	metal.set_shader_parameter("clock",s.age)
	metal.set_shader_parameter("shine",1. if strong else .34)
	if s.launch<.0:
		_fan(g,s,b,smoothstep(.0,s.OPEN,s.age),strong)
		_marks(g,s)
	else:_flight(g,s,b)
