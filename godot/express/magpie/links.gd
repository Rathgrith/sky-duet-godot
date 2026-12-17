extends Node3D
## Every interlocking diamond is placed on the same axis used for cutting.
## The two batches hold a complete paused frame without a separate clock.
const Batch=preload("res://duet/portal.gd").Batch
const Silver:=Color(.74,1.16,1.47)
const Aqua:=Color(.032,1.09,.8)
const Amber:=Color(1.8,.71,.035)
const Blue:=Color(.024,.37,1.24)
var rays:Batch
var stars:Batch
var last_a:Vector3
var last_b:Vector3
var last_eye:Vector3

func _init():
	name=&"MagpieChain"
	rays=Batch.new(self,preload("res://duet/portal_ray.gdshader"),480,6)
	stars=Batch.new(self,preload("res://vfx/light.gdshader"),122,8)
	for batch in [rays,stars]:
		batch.data.custom_aabb=AABB(-Vector3.ONE*24000.,Vector3.ONE*48000.)
	hide()

func _ring(eye:Vector3,x:Vector3,y:Vector3,r:float,t:float,width:float,color:Color,strength:float):
	for i in 4:
		var angle:=t+PI*.5*i
		var p:=eye+r*(x*cos(angle)+y*sin(angle))
		for k in range(1,8):
			angle+=.176
			var q:=eye+r*(x*cos(angle)+y*sin(angle))
			rays.line(p,q,width,color,strength,1.28)
			p=q
		rays.line(p,p+(p-eye)*.126,width*1.65,Silver,strength,1.65)

func draw(g,s):
	var t:float=s.elapsed
	var active:bool=s.casting
	if active:
		last_a=s.anchor
		last_b=s.endpoint
		last_eye=s.point
	var a:=last_a
	var b:=last_b
	var mid:=last_eye
	var d:=b-a
	if d.length_squared()<1.:
		hide()
		return
	show()
	var dir:=d.normalized()
	var x:=dir.cross(Vector3.UP if absf(dir.y)<.95 else Vector3.RIGHT).normalized()
	var y:=x.cross(dir)
	var pulse:bool=s.pulse
	var age:float=s.cast_age
	var gain:=smoothstep(.0,.27,age)
	var broken:float=.0 if active else clampf(s.after/.89,.0,1.)
	var fade:=gain*(1.-smoothstep(.16,1.,broken))
	var closest:=Geometry3D.get_closest_point_to_segment(g.cam.position,a,b)
	fade*=smoothstep(36.,141.,g.cam.position.distance_to(closest))
	var tint:=Amber if pulse else Aqua
	var nodes:=clampi(roundi(d.length()/93.),6,19)
	var wave:=fmod(age*.78,1.)
	var weight:=minf(38.,d.length()/nodes*.32)
	if active:
		rays.line(a,b,15.,Blue,.22*fade,1.77)
		rays.line(a,b,3.6,tint,.93*fade,1.98)
		rays.line(a,b,1.61,Silver,.88*fade,1.24)
	for i in nodes:
		var f:float=(i+.5)/nodes
		var rad:=t*.95+PI*.5*(i%2)+f*1.78
		var side:=x*cos(rad)+y*sin(rad)
		var flow:=exp(-pow((wave-f)*8.,2.))
		var center:=a+d*f+side*broken*(58.+sin(i*13.)*44.)+dir*broken*(f-.5)*192.
		var reach:=d*(.626/nodes)*(1.-.49*broken)
		var spread:=side*weight
		var along:=reach*.25
		var ink:=Silver if i%2 else tint
		var width:=3.4+1.73*flow
		for sign_ in [-1.,1.]:
			var q:Vector3=center+spread*sign_
			rays.line(center-reach,q-along,width,ink,fade*.94,1.29)
			rays.line(q-along,q+along,width,ink,fade*.94,1.29)
			rays.line(q+along,center+reach,width,ink,fade*.94,1.29)
		stars.sprite(center,24.+flow*29.,tint,fade*(.48+.46*flow),2.,1.7)
		stars.sprite(center-reach,8.+flow*12.,Silver,.72*fade,0.,1.05)
	for j in 23:
		var f:=fmod(j*.762+t*.39,1.)
		var twist:=f*9.+j*3.3
		var weave:=x*sin(twist)+y*cos(twist)
		var p:=a+d*f+weave*(weight*(1.21+.44*cos(j))+broken*165.)
		rays.line(p,p-dir*25.,2.5,tint,fade*.72,1.3,.03)
		stars.sprite(p,16.+11.*cos(j*4.07),Silver,.86*fade,3.,1.5)
	if active:
		var beat:=a+d*wave
		stars.sprite(beat,125.,tint,.59*fade,0.,5.)
		stars.sprite(beat,73.,Silver,.93*fade,3.,4.)
	# A rotating compass at the closest safe cutting location, and wavelets
	# expanding over the carriage roof. Fade the inner rim near the camera.
	var room:=smoothstep(34.,218.,g.cam.position.distance_to(mid))
	var ring:=float(s.radius)+127.*broken
	_ring(mid,x,y,ring,t*1.1,5.1,tint,fade*room)
	_ring(mid,x,y,ring*.878,-.904*t,2.,Silver,fade*room*.72)
	_ring(a,Vector3.RIGHT,Vector3.BACK,83.+75.*wave,t,3.4,tint,(1.-wave)*fade)
	_ring(b,x,y,43.+14.*cos(age*3.),-1.68*t,3.,tint,fade)
	# The roof has an independent blue fountain. The cutting line starts
	# at the floating clasp, safely above the suspension cables.
	var roof:=a-Vector3.UP*(float(s.RISE)-18.)
	_ring(roof,Vector3.RIGHT,Vector3.BACK,65.,-t*1.42,3.,Aqua,fade)
	for j in 24:
		var f:=fmod(t*.72+j*.341,1.)
		var angle:=j*5.+f*3.9
		var p:=roof.lerp(a,f)+Vector3(cos(angle),0.,sin(angle))*(49.-36.*f)
		rays.line(p,p-Vector3.UP*(49.+j%4*7.),3.7,Aqua,.81*fade,1.28,.1)
		stars.sprite(p,23.,Silver,fade*.58,3.,1.33)
	for p in [a,b]:
		stars.sprite(p,90.,tint,.41*fade,0.,3.)
		stars.sprite(p,44.,Silver,.94*fade,2.,2.)
	rays.publish()
	stars.publish()
