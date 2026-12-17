extends RefCounted
## Each familiar releases a cloud parcel in turn. Interpolate the launch
## point at a fixed rate, preserving motion across a change of direction.
const Glass=preload("res://cockpit/glass_weather.gd")
const RATE:=108.
const LIFE:=.2
const SIZE:=23
class Parcel:
	var pos:Vector3
	var vel:Vector3
	var axis:Vector3
	var amount:float

var ring:Array[Parcel]=[]
var heads:=[Vector3.ZERO,Vector3.ZERO]
var pos:Vector3
var vel:Vector3
var last:=-INF
var amount:=.0
var humid:=-INF
var first:=0
var visible:=0

func _init():
	for i in SIZE:ring.append(Parcel.new())

func clear():
	last=-INF
	amount=0.
	visible=0

func draw(f,g):
	if not g.human or g.detach>0. or g.return_t>0. or g.duo.recall or not g.magic.pivot.visible or f.quiet:
		clear()
		return
	sample(f,g,Glass.field_at(g.sky,g.pos) if DisplayServer.get_name()!="headless" else Color(0,1,1))

func _tick(t:float)->int:return floori(t*RATE+.0000001)

func sample(f,g,field:Color):
	visible=0
	var t:float=f.clock
	var p:Vector3=g.pilot.global_position
	var gain:=smoothstep(.13,.45,field.r)*smoothstep(12.,88.,g.speed)
	if gain>0.:humid=t
	elif last==-INF or t-humid>LIFE:
		clear()
		return
	var left:Vector3=g.magic.arms[0][0].global_position
	var right:Vector3=g.magic.arms[1][0].global_position
	if t<last or t-last>LIFE or p.distance_squared_to(pos)>6400.:
		if gain==0.:
			clear()
			return
		first=_tick(t)+1
	elif t>last:
		for i in range(_tick(last)+1,_tick(t)+1):
			var k:=(i/RATE-last)/(t-last)
			var side:=i&1
			var w:=ring[i%SIZE]
			w.pos=heads[side].lerp(right if side else left,k)
			w.vel=vel.lerp(g.velocity,k)
			w.axis=(w.pos-pos.lerp(p,k)).normalized()
			w.amount=lerpf(amount,gain,k)
	pos=p
	vel=g.velocity
	last=t
	amount=gain
	heads[0]=left
	heads[1]=right
	var sky=g.sky
	var cover:float=sky.lane.cover
	var red:float=sky._dusk
	var gold:float=sky._weather.w
	var light:=Vector3(.29+.21*red,.46-.11*red,.86) if g.host.night else Vector3(1.17+.51*red-.56*cover+.39*gold,1.27-.34*red-.46*cover+.04*gold,1.47-.31*red-.24*cover-.52*gold)
	light*=.54+.26*field.g+.2*field.b+.42*sky.lane.flash
	var tint:=Color(light.x,light.y,light.z)
	var inv:Basis=g.cam.global_basis.inverse()
	var body:Vector3=inv*(p-f.eye)
	if body.z>=-.5:return
	for i in range(maxi(first,_tick(t-LIFE)+1),_tick(t)+1):
		if g.host.quality==0 and (i&2):continue
		var w:=ring[i%SIZE]
		if w.amount<.025:continue
		var age:=t-i/RATE
		var u:=age/LIFE
		var phase:=i*2.39996
		var ripple:=sin(phase+u*4.3)
		var point:=w.pos+w.vel*(.86*age/(1.+3.3*age))+w.axis*(.08+u*(1.92+.31*ripple))
		point.y+=u*(.23+.39*cos(phase*1.7+u*4.6))
		var eye:Vector3=inv*(point-f.eye)
		if eye.z>=-1.5:continue
		var r:=(.31+.88*u)*(.96+.17*ripple)
		var scale:=body.z/eye.z
		var x:=eye.x*scale-body.x
		var y:=eye.y*scale-body.y
		# Project the whole card onto the pilot's depth plane. Keep the
		# face, hat and feet clear even with an orbiting camera.
		var gap:=maxf(absf(x)-(.75 if f.pilot else .61),absf(y)-1.1)-r*scale
		var fade:=smoothstep(.0,.14,u)*(1.-smoothstep(.35,1.,u))*w.amount*smoothstep(.0,.36,gap)*smoothstep(1.5,3.35,-eye.z)
		if fade<.025:continue
		f.card(point,r,tint,(.215+.04*ripple)*fade,15.,.0,.43+.21*u,atan2(y,x)+.28*ripple,.83)
		visible+=1
