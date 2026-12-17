extends RefCounted
## Short radio intercepts and a single, source-anchored tell. No camera cut.
const CAST=["crownCast","stormCast","prismCast","lensCast","phoenixCast","railCast"]
const STUN=["crownStun","stormStun","prismStun","lensStun"]
const INK=[Color("ffb347"),Color("bf9bff"),Color("74f6fd"),Color("ff773e")]
var actor
var slot:=-1
var broken:=false
var age:=0.
var pending:=""
var ttl:=0.

func _free(g)->bool:
	return not g.cut and not g.down and is_instance_valid(actor) and actor.alive and not actor.retreat

func _try(g):
	if not g.sound.intercept(pending):
		# If the main frequency will stay busy past the cue, use the
		# quieter secondary receiver. Never cut or reorder a briefing.
		if g.sound.shout_time>0. or g.sound.paused:return
		if not g.sound.spoken and g.sound.talk_time<ttl:return
		g.sound.voice(pending)
		if g.sound.shout_key!=pending:return
	g.calls.seen[pending]=true
	pending=""

func callout(g,id:int,u)->bool:
	if u!=actor or id!=slot or not _free(g) or g.calls.spell_preview:return false
	var key:String=STUN[id] if broken else CAST[id]
	if g.calls.seen.has(key) or not g.sound.available(key):return false
	pending=key
	# A quick counter can come before the pilot finishes calling the attack.
	# Let the pilot finish. A queued exchange always takes precedence.
	ttl=minf(1.32,g.sound.talk_time+.14) if broken and g.sound.current==CAST[id] else .52
	_try(g)
	return true

func _cue(id:int,u,hit:bool):
	slot=id
	actor=u
	broken=hit
	pending=""
	age=0.

func begin(g,id:int,u,defer_voice:=false):
	_cue(id,u,false)
	if not defer_voice:callout(g,id,u)

func counter(g,id:int,u)->bool:
	_cue(id,u,true)
	return callout(g,id,u)

func _casting(g)->bool:
	match slot:
		0:return g.special_attack.live and not g.special_attack.released
		1:return g.ridge.storm.guiding
		2:return g.ferry.prism.live
		3:return g.solstice.refraction.live
		4:return g.ridge.phoenix.casting()
		5:return g.special_attack.live and not g.special_attack.released
	return false

func advance(g,dt:float):
	if not actor:return
	if not _free(g) or not broken and not _casting(g):
		actor=null
		pending=""
		return
	age+=dt
	if pending:
		ttl-=dt
		if ttl<=0.:pending=""
		else:_try(g)
	var t:=age/(.48 if broken else .84)
	if t>=1.:
		# On the first mirror pass AWACS explains the counter first.
		if not pending and (slot!=3 or broken or g.solstice.refraction.talk):actor=null
		return
	# The fire wheel and railgun have their own large in-world effects.
	if slot>=4 or not g.host.hud_shake or g.host.cockpit and not g.human:return
	var p:Vector3=actor.pos
	var d:float=p.distance_to(g.cam.global_position)
	if d<88. or d>8400. or g.cam.is_position_behind(p) or not g.clear_path(g.pos,p):return
	var k:=clampf(.041*d,23.,195.)
	var b:Basis=g.cam.global_basis
	var x:=b.x*k
	var y:=b.y*k
	var open:=1.-pow(1.-t,3.)
	var color:=Color(Color("83ffe1") if broken else INK[slot],smoothstep(.0,.1,t)*(1.-smoothstep(.42,1.,t)))
	# Leave the centre clear so the aircraft silhouette and lead pip stay legible.
	for side in [-1.,1.]:
		var a:Vector3=x*side
		if broken:
			for i in 4:
				var v:=a.rotated(b.z,(i-1.5)*.68)
				g.fx._line(0,p+v*(.28+open*.81),p+v*(.41+open),.045*k,.005*k,color,1.7)
		elif slot==0:
			for i in 3:
				var root:=p+a*(.16+i*.05)-y*i*.072
				var tip:=root+(a*(.92-i*.17)+y*(.71-i*.19))*open
				g.fx._line(0,root,tip,.052*k,.003*k,color,1.9)
		elif slot==1:
			var root:=p+a*.2
			for v in [a*.55+y*.43,a*.48+y*.27,a*.94+y*.76,a*1.04+y*.5]:
				var end:Vector3=p+v*open
				g.fx._line(0,root,end,.027*k,.017*k,color,2.)
				root=end
		elif slot==2:
			for i in 5:
				var v:=y.rotated(b.z,side*(.36+i*.35)*open)
				g.fx._line(0,p+v*.36,p+v*(.92+.1*sin(PI*i/4.)),.006*k,.037*k,color,1.7)
		else:
			for sign_ in [-1.,1.]:
				g.fx._line(0,p+a*(1.21-open*.58),p+y*sign_*(.3+open*.62),.033*k,.006*k,color,2.)
			g.fx._sprite(1,p+a*(1.21-open*.58),.16*k,color,0.,1.,.39,0.,1.8)
