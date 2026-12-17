extends RefCounted
## Short, isolated exercise in the Crown trio's real resonance turn.
## Only the initial geometry and lead-in differ from the campaign.
const Motion=preload("res://air/motion.gd")
var wing
var observed:=false
var cut:=false
var switched:=false
var left:=0.
var last_hit:=-1.
var reason:=""

func stage(g,marked:Array):
	var yaw:=Motion.bearing(g.front)
	var axis:=Motion.attitude(yaw)
	for u in g.enemies:
		if u.kind!="CROWN":continue
		# Follow the pair into their first braid, with 03 high on the right.
		var delta:Vector3=[Vector3(5.,-19.,-555.),Vector3(-60.,-65.,-1005.),Vector3(762.,347.,-1730.)][u.site]
		u.pos=g.pos+axis*delta
		u.body.position=u.pos
		Motion.enter(u,yaw+[.012,-.014,-.22][u.site],0.,164.,yaw,1 if u.site==1 else -1,0)
		u.cued=true
		u.delay=19.
		if u.site==1:wing=u
	# Let the normal squad AI pick and move the ward. Isolate the drill
	# from the unrelated missile salvo and other spells.
	g.squad.update(g,0.)
	g.squad.until=1.75
	# The first two lock cycles take place during the pair's straight
	# formation pass. Their normal evasive reactions resume after it.
	for u in [g.boss,wing]:
		g.squad._paths[u].level=5.9
		u.motion.rest=5.9
	g.sigil._restart(g)
	g.sigil._delay=18.
	g.special_attack.advance(g,0.)
	g.special_attack.wait=18.
	g.cards.intro=true # The salvo card belongs to the unrestricted Crown duel.
	g.calls.once(g,"crownLink")
	g.calls.spell_preview=true
	marked.assign([g.boss,wing])

func _fail(text:String)->int:
	reason=text
	return -1

func test(g)->int:
	if g.down and not g.victory:return _fail("机体损毁")
	var lead=g.boss
	if not cut:
		if not lead or not lead.alive or (lead.guard<=0. and g.squad.directive!="金翼断裂"):
			return _fail("先破金线另一端的架势，再追击一号")
		if g.link==wing:observed=true
		if observed and g.squad.directive=="金翼断裂":
			if wing.last_attack!=0:return _fail("用战机击破二号架势，断线后再切到搭档")
			cut=true
			last_hit=lead.feedback_at
			left=minf(lead.armor_time,g.squad.OPENING)
		elif not wing.alive or (observed and g.squad.phase!=1):
			return _fail("金线消失。连线时锁定二号，打破它的架势")
		else:return 0
	left=clampf(lead.armor_time,0.,left)
	if left<=0.:return _fail("一号恢复了架势。断线后立即切回一号，再放出搭档")
	if g.target==lead and g.human:switched=true
	if switched and lead.last_attack==1 and (lead.feedback_at>last_hit or not lead.alive):return 1
	if not lead.alive:return _fail("断线后需用搭档命中一号")
	last_hit=lead.feedback_at
	return 0

func hint(g,pad:bool)->String:
	var pick:="十字键左" if pad else "B"
	if cut:
		if g.target!=g.boss:return pick+"   切回 01"
		if not g.human:return ("X" if pad else "V")+"   放出搭档"
		if not g.selection.in_range(g,g.boss):return "靠近 01 至 %d 米"%g.reach(g.boss)
		return ("A" if pad else "J")+"   命中 01"
	if not g.link:return "等待金线出现" if not observed else "靠近 01 · 等待重连"
	if g.human:return ("X" if pad else "V")+"   回到战机"
	if g.target==wing:
		if g.lock<1.:return "保持机头朝向 02"
		return ("B" if pad else "F")+"   破 02 架势"
	return pick+("   选中 02" if g.target==g.boss else "   先选 01")
