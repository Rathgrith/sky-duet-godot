extends RefCounted
## Display copies are sampled by the same clock as the edit. The encounter,
## player and objective positions never move while the introduction plays.
const Barrier = preload("res://cinema/barrier.gd")
const Crown = preload("res://cinema/crown.gd")
const Shrine = preload("res://cinema/shrine.gd")
const Strip = preload("res://cinema/strip.gd")
const CROWN_LENGTH = 30./7.
const FORT_LENGTH = 40./7.
var strip = Strip.new()
var reel
var saved := []
var caption := ""

func _barrier(g) -> bool:
	# Ignore the later guard formation, which also uses the "entry" tag.
	return g.phase==3 and g.part==0 and (g.air.scene=="pass" or g.training_active())

func duration(g,id,normal):
	if g.mission==0:
		if id=="entry" and _barrier(g):return Barrier.LENGTH
		if g.phase==6 and id=="fort": return FORT_LENGTH
		if g.phase==7 and id=="entry": return CROWN_LENGTH
	return normal

func _match(g) -> bool:
	return g.mission==0 and ((g.phase==6 and g.cut=="fort") or ((g.phase==7 or _barrier(g)) and g.cut=="entry"))

func _hide(obj):
	if is_instance_valid(obj) and obj.visible:
		saved.append(obj)
		obj.hide()

func compose(g,_dt) -> bool:
	if not _match(g): return false
	if not reel:
		var scene = Node3D.new()
		scene.name = "ChapterReveal"
		g.add_child(scene)
		_hide(g.hero)
		_hide(g.pilot)
		for u in g.enemies+g.friends: _hide(u.body)
		match g.phase:
			3:
				caption="relay"
				reel=Barrier.new()
			6:
				caption=g.calls.reveal_line(g)
				reel=Shrine.new()
			7:
				caption="two"
				reel=Crown.new()
		reel.build(g,scene)
	var t:float = clampf(g.cut_duration-g.cut_left,0.,g.cut_duration)
	reel.sample(g,t,t/g.cut_duration)
	return true

func draw(ui,g) -> bool:
	if not _match(g): return false
	strip.draw(ui,g,caption)
	return true

func clear(_g):
	if not reel: return
	if is_instance_valid(reel.root):
		reel.root.hide()
		reel.root.queue_free()
	for obj in saved:
		if is_instance_valid(obj): obj.show()
	saved.clear()
	reel = null
	caption = ""
