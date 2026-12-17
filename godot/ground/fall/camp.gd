extends Node3D
## Floating shrines surrounding the twelve relay crystals. Geometry and motion
## follow camp-view.js. The posts share four draws even during a cascade.
const CRESTS := {
	"AA": preload("res://ground/fall/camp_pinwheel.res"),
	"SAM": preload("res://ground/fall/camp_lotus.res"),
	"FLAK": preload("res://ground/fall/camp_thunder.res")
}
const TINT := {"AA": Color("61dcff"), "SAM": Color("ea78ff"), "FLAK": Color("ff8530")}
const SPIN := {"AA": 2.13, "SAM": 1.21, "FLAK": .46}

class Batch:
	var mesh := MultiMesh.new()
	var count := 0

	func _init(parent: Node3D, model: Mesh, paint: Material, capacity: int):
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_custom_data = true
		mesh.mesh = model
		mesh.instance_count = capacity
		mesh.visible_instance_count = 0
		var view := MultiMeshInstance3D.new()
		view.multimesh = mesh
		view.material_override = paint
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(view)

	func place(p: Vector3, rot: Vector3, size: float, gain: Color, paint: float):
		var basis := Basis.from_euler(rot, EULER_ORDER_YXZ).scaled(Vector3.ONE * size)
		mesh.set_instance_transform(count, Transform3D(basis, p))
		mesh.set_instance_custom_data(count, Color(gain, paint))
		count += 1

	func flush():
		mesh.visible_instance_count = count
		count = 0

class Post:
	var source
	var center: Vector3
	var crest: Batch
	var tint: Color
	var spin: float
	var tilt: float
	var phase: float
	var health: float
	var slot: int
	var lost := -1.
	var impact := -10.
	# The same ash and spray samplers serve both the central relay and its wards.
	var radius := 21.
	var core := false
	var summit := false

var posts: Array[Post] = []
var cup: Batch
var emblems: Dictionary = {}

func setup(g):
	var tally := {}
	var slot := 0
	for u in g.enemies:
		if u.kind == "RELAY":
			slot += 1
			continue
		if not u.owner_ or u.owner_.kind != "RELAY" or not CRESTS.has(u.kind):
			continue
		var s := Post.new()
		s.source = u
		s.slot = slot
		s.phase = slot * 2.4
		s.center = g.aim(u)
		s.health = u.hp
		s.tint = TINT[u.kind].srgb_to_linear()
		s.spin = SPIN[u.kind]
		s.tilt = .0 if u.kind == "SAM" else .16
		posts.append(s)
		tally[u.kind] = tally.get(u.kind, 0) + 1
		u.body.hide()
		slot += 1
	if posts.is_empty(): return
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://ground/fall/camp.gdshader")
	cup = Batch.new(self, preload("res://ground/fall/camp_dais.res"), paint, posts.size())
	for kind in tally:
		emblems[kind] = Batch.new(self, CRESTS[kind], paint, tally[kind])
	for s in posts:
		s.crest = emblems[s.source.kind]

func _pose(s: Post, t: float, age: float, fx):
	var power := .0 if s.source.offline else 1. - smoothstep(.0, .38, age)
	var hit := 1. - smoothstep(.0, .16, age) if s.lost >= .0 else maxf(.0, 1. - (t - s.impact) * 5.5)
	var flash := power * clampf(s.source.flash, .0, 1.)
	var phase := s.phase
	var pulse := power * (.93 + .14 * sin(4.4 * (t + phase))) + flash * 2.2 + hit * 1.6
	var fall := smoothstep(.61, 1.33, age)
	var scale_factor := .87 * (1. - fall)
	var paint := (.64 + .36 * power) * (1. - .65 * fall) + hit * 3. + flash
	var p := s.center + Vector3.UP * (-3. + power * 2.6 * sin(2.1 * (t + phase)))
	cup.place(p - Vector3.UP * (73. * age * age), Vector3(.49 * age, phase - .43 * t, age * 2.16),
			scale_factor, s.tint * (.017 + pulse), paint)
	var arc := age * 33.
	var crest := p + Vector3(arc * sin(phase), -3.5 * flash + age * (43. - 65. * age), arc * cos(phase))
	s.crest.place(crest, Vector3(s.tilt + age * 4.2, phase + s.spin * t, -age * 3.),
			scale_factor * (1. + .14 * flash + .06 * hit), Color.WHITE * (.018 + pulse), paint)
	# A narrow bloom at the lit centre, using the existing additive batch.
	if pulse > .01:
		fx.lamp(crest + Vector3.UP * 6., 83. + 43. * flash + 26. * hit, Color(s.tint, .185 * pulse))

func _fall(s: Post, age: float, fx):
	var d := s.center.distance_to(fx.eye)
	var r := s.radius
	var fade := smoothstep(r * 1.48, r * 4.34, d) * (1. - smoothstep(r * 111., r * 197., d))
	if fade < .01: return
	# Save the long-lived volume slots for the main relays and the four cores.
	fx._billows(s, age, fade)
	if fx.level and not fx.quiet: fx._cinders(s, age, fade, d)
	if age >= 1.87: return
	fx._spray(s, age, fade, fx.level > 1 and d < 2400.)
	var life := age / 1.09
	if life >= 1.: return
	var pulse := (1. - smoothstep(.0, .5, life)) * fade * (.36 if fx.quiet else .76)
	fx.lamp(s.center, r * 3.3, Color(1., .162, .025, pulse * .6))
	fx.lamp(s.center, r * 3.3, Color(1., .717, .279, pulse * exp(-life * 12.)), 3.)
	fx._fireball(s.center + Vector3.UP * r * (life * .94 - .19), r * 1.38, life, s.slot + .4, d)

func sample(t: float, fx):
	if not cup: return
	for s in posts:
		# A contact can die directly or after a disconnected relay. Never
		# follow the owner's life or access the disposable placeholder mesh.
		if s.lost < .0:
			if not s.source.alive: s.lost = t
			elif s.health > s.source.hp: s.impact = t
			s.health = s.source.hp
		var age := t - s.lost if s.lost >= .0 else .0
		if age < 1.33: _pose(s, t, age, fx)
		if s.lost >= .0 and age < 5.3: _fall(s, age, fx)
	cup.flush()
	for head: Batch in emblems.values():
		head.flush()
