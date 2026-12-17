extends Node3D
## Seekable effects scene. Uses a private emitter and the game's original
## plume, sigil and storm renderers. No simulation or game RNG is advanced.
const Tape=preload("res://flightlog/tape.gd")
const FX=preload("res://effects.gd")
const Plumes=preload("res://air/plumes.gd")
const Sigil=preload("res://magic/sigil.gd")
const Storm=preload("res://citadel/pattern/display.gd")
const Lamp=preload("res://citadel/watch.gd")

var fx:=FX.new()
var plume:Plumes
var sigil:=Sigil.new()
var storm:Storm
var lamp:=Lamp.new()
var _memo:Dictionary={}
var _last: Tape.Frame
var _ray:Dictionary={"age":1.,"left":1.}
var _state:Dictionary={}
var _seen:=Vector3.INF
var current:Tape.Frame
var hit:Tape.Impact
var phase:=0.
var count:=0
var blasts:=0
var age:=0.
var _blend:=0.
var _next:Tape.Frame

func _ready():
	add_child(fx)

func _streaks(a:Tape.Frame,b:Tape.Frame,u:float,dt:float):
	for i in a.positions.size():
		var k:=a.link[i]
		var v:=a.velocity[i]
		var p:=a.positions[i]
		if k>=0 and b!=a:
			p=p.lerp(b.positions[k],u)
			v=v.lerp(b.velocity[k],u)
		elif b!=a:
			# A terminating shot must never cross the obstruction that
			# removed it. Keep its last observed segment for one interval.
			if u>.55: continue
		count+=1
		var flags:=a.tags[i]
		var c:=a.colors[i]
		if flags&Tape.STREAM:
			_ray.v=v
			_ray.bead=0 if flags&Tape.BEAD else 1
			_ray.color=c
			_ray.close_lamp=bool(flags&Tape.NEAR)
			_ray.deck_id=-1
			_ray.who=bool(flags&Tape.ALLY)
			lamp.draw(_state,_ray,p)
			continue
		if flags&Tape.GLOW:
			fx.orb(p,2.6,c)
			fx.orb(p,5.8,Color(c,.3))
		if flags&Tape.GUIDED and not flags&Tape.SPELL:
			if not flags&Tape.COLD:
				fx._sprite(1,p,6.2,Color(1.,.48,.107,.59),0.,3.,1.,0.,1.5)
				fx.streak(p-v*dt,p,.69,c)
		else:
			var spell:=bool(flags&Tape.SPELL)
			fx.streak(p-v*(dt+(.044 if spell else .016)),p,1.1 if spell else .55,c)

func _trails(g,a:Tape.Frame,t:float,wind:float):
	if not a.exhaust:
		if plume: plume.hide()
		_last=null
		return
	if not plume:
		plume=Plumes.new()
		add_child(plume)
		plume.setup(g)
		plume.mesh=plume._vessel([4,6,8][g.host.quality])
	if _last!=a:
		plume.samples=a.exhaust
		plume.texture.update(plume._snapshot())
		_last=a
	plume.show()
	plume.film.set_shader_parameter("clock",a.moment+t-a.t)
	plume.film.set_shader_parameter("wind",wind)
	plume.film.set_shader_parameter("observer",_state.pos)
	plume.film.set_shader_parameter("motion",1. if g.host.hud_shake else .26)

func _spells(g,a:Tape.Frame,b:Tape.Frame,u:float,t:float,basis:Basis):
	if a.pulse>0.: fx.orb(_state.pos,(.62-a.pulse)*470.,Color(.15,.8,1,a.pulse*.6))
	if a.power>0. and not a.beam.is_zero_approx():
		var endpoint:=a.beam.lerp(b.beam,u) if b.power>0. else a.beam
		var origin:Vector3=_state.pos+(_state.pos.direction_to(endpoint))*1.1
		for i in 7:
			var angle:=TAU*i/7.+t*5.
			var radial:Vector3=(basis.x*cos(angle)+basis.y*sin(angle))*a.power
			fx.streak(origin+radial*.34,endpoint+radial*39.,.31,Color(g.SPECTRUM[i],.84))
		fx.streak(origin,endpoint,1.2*a.power,Color(2.,1.6,.77))
		fx.streak(origin,endpoint,2.7*a.power,Color(1.,.42,.1,.37))
		fx.orb(origin,1.6*a.power,Color(1.4,.75,.13,.75))
	if a.sigil:
		var s:=a.sigil.duplicate()
		s.age+=t-a.t
		sigil.active=s
		if _seen!=s.center:
			sigil._prepare(_state,Sigil.RULES[s.kind])
			_seen=s.center
		sigil._draw(_state,s)
	elif is_instance_valid(sigil._plane): sigil._plane.hide()
	if a.pattern:
		if not storm:
			storm=Storm.new()
			add_child(storm)
		storm.show()
		var p:=a.pattern.duplicate()
		p.age+=t-a.t
		if b.pattern and b.pattern.kind==p.kind: p.center=p.center.lerp(b.pattern.center,u)
		_state.boss={"pos":a.boss.origin,"body":{"basis":a.boss.basis}}
		storm.draw_spell(_state,p)
	elif storm: storm.hide()

# Keep birth conditions and solve drag at the requested age. Calling
# finish(0) uses exactly the same sprite envelopes as the live battle.
func _burst(pos:Vector3,radius:float,elapsed:float,id:int):
	if elapsed<-.00001 or elapsed>4.06: return
	var recipe:Array
	if _memo.has(id): recipe=_memo[id]
	else:
		if _memo.size()>=32: _memo.erase(_memo.keys()[0])
		recipe=[]
		var n:=fx.streams.size()
		fx._rng.seed=613+id
		fx._last_flash=-10.
		fx.burst(pos,radius)
		for j in range(n,fx.streams.size()):
			var particle:=fx.streams[j]
			recipe.append([particle,particle.p,particle.v])
		fx.streams.resize(n)
		_memo[id]=recipe
	var t:=maxf(0.,elapsed)
	var drag:=exp(-t*1.21)
	var air:=exp(-t*.71)
	for row in recipe:
		var f:FX.Particle=row[0]
		if t>=f.life: continue
		f.age=t
		var friction:=1.21 if f.kind in [FX.CINDER,FX.FIREBALL] else .71 if f.kind==FX.FRAGMENT else 0.
		var gravity:=34. if f.kind==FX.CINDER else 40. if f.kind==FX.FRAGMENT else 0.
		if friction>0.:
			var decay:=air if f.kind==FX.FRAGMENT else drag
			var terminal:=Vector3.DOWN*gravity/friction
			f.p=row[1]+(row[2]-terminal)*((1.-decay)/friction)+terminal*t
			f.v=(row[2]-terminal)*decay+terminal
		else:
			f.p=row[1]+row[2]*t
			f.v=row[2]
		fx.streams.append(f)
	blasts+=1

func draw(tape:Tape,g,t:float,player:Vector3,basis:Basis,wind:float):
	var idx:=tape.index(t)
	visible=idx>=0
	count=0
	blasts=0
	hit=null
	current=null
	if not visible: return
	var a:=tape.at(idx)
	var b:=tape.at(mini(idx+1,tape.count-1))
	if b.segment!=a.segment: b=a
	var dt:=clampf(b.t-a.t,.008,.033)
	var u:=clampf((t-a.t)/maxf(.001,b.t-a.t),0.,1.)
	current=a
	_blend=u
	_next=b
	_state={"pos":player,"host":g.host,"fx":fx}
	fx.begin()
	fx._clock=t
	fx.streams.clear()
	_streaks(a,b,u,dt)
	_trails(g,a,t,wind)
	_spells(g,a,b,u,t,basis)
	for i in range(tape.bursts.size()-1,-1,-1):
		var item:=tape.bursts[i]
		if t-item.t>4.06 or blasts>=14: break
		if item.segment==a.segment: _burst(item.p,item.r,t-item.t,i)
	hit=tape.recent(t)
	if hit and hit.segment!=a.segment: hit=null
	if hit:
		age=maxf(0.,t-hit.t)
		phase=1.-smoothstep(.06,.6,age)
		if hit.kind!="FIELD":
			var v:=hit.pos-hit.source
			var p:=hit.source+v*.58
			if age<.13: fx.streak(p-v,hit.pos,.87,Color(1.,.42,.12,phase))
			fx.orb(hit.pos,8.*phase,Color(1.,.44,.11,.83*phase))
	fx._lifetimes=Vector2.ZERO
	for light in fx._lamps: light.hide()
	fx.finish(0.)

func align_camera(cam:Camera3D):
	if not current or not current.outside: return
	var u:=_blend if current.human==_next.human and _next.outside else 0.
	cam.transform=current.camera.interpolate_with(_next.camera,u)
	cam.fov=lerpf(current.fov,_next.fov,u)

func feedback(h,box:Rect2,full:bool):
	if not visible or not current: return
	var danger:=not hit and current.eta<2.75
	if not hit and not danger: return
	var c:=Color("ff826e") if hit else Color("ffcb8e")
	var offset:=.5*box.size.x
	var center:=box.get_center()
	var y:=box.position.y+(145. if full else 67.)
	var at:=Vector2(center.x,y)
	var message:String
	if hit:
		c.a=phase
		message="%s  ·  %s受击    −%s HP"%[hit.label,hit.zone,String.num(hit.loss,1).trim_suffix(".0")]
		if hit.kind!="FIELD":
			var r:=minf(offset*.38,box.size.y*.27)
			h.draw_arc(center,r,hit.angle-.53,hit.angle+.53,35,Color("350712",.6*phase),7.,true)
			h.draw_arc(center,r,hit.angle-.53,hit.angle+.53,35,c,3.,true)
	else:
		message="MISSILE    %.1f s"%maxf(.0,current.eta)
	var font_size:=18 if full else 15
	var width:float=h.heavy.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x+24.
	h.box(at.x-width*.5,at.y-16,width,30,Color("0a1326",.76*c.a))
	h.box(at.x-width*.5,at.y+14,width,2,c)
	h.txt(at.x,at.y+5,message,font_size,c,true,1)
