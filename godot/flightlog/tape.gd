extends RefCounted
## A separate short log for effects. Only value types cross the boundary.
## The full-flight aircraft and formation history never retains these frames.
const SPAN:=7.2
const CAPACITY:=128
const STEP:=1./15.
const MAX_SHOTS:=280
const MAX_BLASTS:=128
const MAX_IMPACTS:=32
const GLOW:=1
const GUIDED:=2
const COLD:=4
const STREAM:=8
const NEAR:=16
const BEAD:=32
const ALLY:=64
const SPELL:=128

class Frame:
	var t:float
	var positions:PackedVector3Array
	var velocity:PackedVector3Array
	var colors:PackedColorArray
	var tags:PackedByteArray
	var link:PackedInt32Array
	var exhaust:PackedFloat32Array
	var moment:float
	var beam:=Vector3.ZERO
	var power:=0.
	var pulse:=0.
	var warning:=Vector3.ZERO
	var eta:=INF
	var sigil:Dictionary={}
	var pattern:Dictionary={}
	var boss:Transform3D
	var camera:Transform3D
	var fov:float
	var outside:=true
	var player:Vector3
	var human:bool
	var segment:int

class Impact:
	var t:float
	var loss:float
	var kind:String
	var pos:Vector3
	var source:Vector3
	var pilot:bool
	var zone:String
	var angle:float
	var label:String
	var segment:int

var frames:Array[Frame]=[]
var count:=0
var start:=0
var next:=-INF
class Blast:
	var t:float
	var p:Vector3
	var r:float
	var segment:int

var bursts:Array[Blast]=[]
var hits:Array[Impact]=[]
var frozen:=false
var _game
var _segment:=0
var _break:=false
var _last:Dictionary={}

func attach(g):
	frames.resize(CAPACITY)
	_game=g
	g.fx.erupted.connect(_burst)
	g.struck.connect(_struck)

func detach():
	if is_instance_valid(_game):
		if _game.struck.is_connected(_struck): _game.struck.disconnect(_struck)
		if is_instance_valid(_game.fx) and _game.fx.erupted.is_connected(_burst):
			_game.fx.erupted.disconnect(_burst)
	_game=null
	frozen=true

func _burst(p:Vector3,radius:float):
	if frozen or _game.cut not in ["","final","kill"]: return
	if bursts.size()>=MAX_BLASTS: bursts.pop_front()
	var event:=Blast.new()
	event.t=_game.time
	event.p=p
	event.r=radius
	event.segment=_segment+int(_break)
	bursts.append(event)

func _struck(kind:String,source:Vector3,loss:float,human_form:bool):
	if frozen or loss<=0.: return
	var g=_game
	var hit:=Impact.new()
	hit.t=g.time
	hit.loss=loss
	hit.pilot=human_form
	hit.kind=kind
	hit.pos=g.pos
	hit.source=source if kind!="FIELD" else g.pos
	hit.segment=_segment+int(_break)
	var local:Vector3=g.hero.basis.inverse()*(hit.source-hit.pos)
	hit.zone="搭档" if human_form else "机身" if absf(local.x)<3. or absf(local.x)<absf(local.z)*.42 else "左翼" if local.x<0 else "右翼"
	hit.angle=atan2(local.z,local.x)
	match kind:
		"MSL","SP": hit.label="导弹"
		"FIELD": hit.label="术式"
		"MAGIC","SPELL","DRUM","RIBBON": hit.label="弹幕"
		_: hit.label="炮火"
	if hits.size()>=MAX_IMPACTS: hits.pop_front()
	hits.append(hit)
	next=-INF

func at(i:int) -> Frame: return frames[(start+i)%CAPACITY]

func index(t:float) -> int:
	if not count or t<at(0).t-.0001 or t>at(count-1).t+.18: return -1
	var low:=0
	var high:=count
	while low+1<high:
		var mid:=(low+high)>>1
		if at(mid).t<=t+.00001: low=mid
		else: high=mid
	return low

func recent(t:float,limit:=.6) -> Impact:
	for i in range(hits.size()-1,-1,-1):
		var dt:=t-hits[i].t
		if dt>limit: break
		if dt>=-.00001: return hits[i]
	return null

func _sample_shots(g,f:Frame,prev:Frame):
	# Keep stable IDs within a single interval. Dense distant AA cannot
	# evict shots passing close to the player or a guided launch.
	var current:Dictionary={}
	var crowded:bool=g.projectiles.size()>MAX_SHOTS
	for pass_id in (2 if crowded else 1):
		for shot in g.projectiles:
			var d:float=f.player.distance_squared_to(shot.p)
			if d>36000000.: continue
			if crowded and (pass_id==0)!=(d<2250000. or shot.guided or shot.side==0): continue
			var idx:=f.positions.size()
			var id:int=shot.get_instance_id()
			current[id]=idx
			if prev and _last.has(id): prev.link[_last[id]]=idx
			var flag:=0
			if shot.kind in ["MAGIC","SPELL","RIBBON","DRUM"]: flag|=GLOW
			if shot.guided: flag|=GUIDED
			if shot.cold>0.: flag|=COLD
			if shot.kind=="SPELL": flag|=SPELL
			if shot.ground_stream or shot.deck_id>=0:
				flag|=STREAM
				if shot.deck_id>=2 or shot.close_lamp: flag|=NEAR
				if shot.bead%5==0: flag|=BEAD
				if shot.who: flag|=ALLY
			f.positions.append(shot.p)
			f.velocity.append(shot.v)
			f.colors.append(shot.color)
			f.tags.append(flag)
			f.link.append(-1)
			if idx+1==MAX_SHOTS: break
		if f.positions.size()>=MAX_SHOTS: break
	_last=current

func sample(g):
	if frozen: return
	if g.cut and not g.down and g.cut!="kill":
		_break=true
		return
	var t:float=g.time
	var prev:Frame=at(count-1) if count else null
	if prev and t<=prev.t+.00001: return
	if g.cut=="kill":
		# A cinematic replaces the normal emitter for a retiring ace.
		# Store an impact without advancing the combat clock.
		if not bursts or absf(bursts[-1].t-t)>.001 or bursts[-1].p.distance_squared_to(g.subject)>1.:
			_burst(g.subject,49.)
	elif prev and not _break and not g.down and t+.00001<next and g.human==prev.human:
		return
	if _break or prev and (t-prev.t>.5 or g.pos.distance_squared_to(prev.player)>90000.):
		_segment+=1
		_break=false
		prev=null
	next=t+STEP
	var f:=Frame.new()
	f.segment=_segment
	f.t=t
	f.player=g.pos
	f.human=g.human
	f.camera=g.cam.transform
	f.fov=g.cam.fov
	f.outside=not g.host.cockpit or g.human
	f.pulse=g.pulse
	if g.incoming:
		f.warning=g.warning_pos
		f.eta=g.warning_eta
	if g.flash>0. and g.human:
		f.beam=g.beam_tip
		f.power=smoothstep(0.,.32,g.flash)*smoothstep(0.,.15,2.41-g.flash)
	_sample_shots(g,f,prev)
	# This is the numeric trail geometry (world-space rings and ages),
	# never a texture readback. The simulation reuses its own mutable rows.
	f.moment=g.plumes.moment
	if g.plumes.visible: f.exhaust=g.plumes.samples.duplicate()
	if g.sigil.active:
		f.sigil=g.sigil.active.duplicate()
		f.sigil.source={"pos":g.sigil.active.source.pos}
	if g.storm_pattern.pattern and g.boss and is_instance_valid(g.boss.body):
		f.pattern=g.storm_pattern.pattern.duplicate()
		f.boss=g.boss.body.transform
	while count and (count>=CAPACITY or t-at(0).t>SPAN):
		frames[start]=null
		start=(start+1)%CAPACITY
		count-=1
	frames[(start+count)%CAPACITY]=f
	count+=1
	while bursts and t-bursts[0].t>SPAN+4.1:
		bursts.pop_front()
	while hits and t-hits[0].t>SPAN+.6: hits.pop_front()
	if g.down: frozen=true
