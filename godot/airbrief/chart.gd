extends Node2D
# Perspective mission table. The terrain shader and the symbols share the
# same camera, including height at each surface tether and route vertex.
const W = 1000.
const H = 502.
const VIEWS = [
	[485,274,.99,.38,-.15,50],
	[509,265,1.1,.66,.042,58],
	[714,184,2.21,.86,-.168,68],
	[503,306,1.1,.64,.08,56],
	[343,387,1.86,.86,-.142,64]
]
const CYAN = Color("5be7ff")
const GOLD = Color("ffca6c")
const RED = Color("ff5061")
const WHITE = Color("d7efff")
const INK = Color("05111f")
const FIXES = [Vector3(244,440,51),Vector3(415,376,74),Vector3(562,284,92)]
const GROUP = [Vector3(-30,21,84),Vector3(5,-41,89),Vector3(35,23,78)]
const FIGHTER = [Vector2(0,-16),Vector2(1.6,-13),Vector2(2.1,-6),Vector2(4,-4),Vector2(12,3),Vector2(12,6),Vector2(4,4),Vector2(3,7),Vector2(7,11),Vector2(7,13),Vector2(3,12),Vector2(2,13),Vector2(-2,13),Vector2(-3,12),Vector2(-7,13),Vector2(-7,11),Vector2(-3,7),Vector2(-4,4),Vector2(-12,6),Vector2(-12,3),Vector2(-4,-4),Vector2(-2.1,-6),Vector2(-1.6,-13)]
const SCOUT = [Vector2(0,-16),Vector2(1.5,-14),Vector2(2,-5),Vector2(16,1),Vector2(16,4),Vector2(2,1),Vector2(1.8,9),Vector2(6,11),Vector2(6,13),Vector2(0,12),Vector2(-6,13),Vector2(-6,11),Vector2(-1.8,9),Vector2(-2,1),Vector2(-16,4),Vector2(-16,1),Vector2(-2,-5),Vector2(-1.5,-14)]
var field: Image
var mat = ShaderMaterial.new()
var glow = GradientTexture2D.new()
var font: Font
var step = 0
var elapsed = 0.
var clock = 0.
var zoom = 1.
var yaw = 0.
var tilt = 0.
var dist = 1.
var centre = Vector3.ZERO
var across = Vector3.RIGHT
var down = Vector3.UP
var eye = Vector3.BACK
var alpha = 1.

var training:=false

func build(face: Font):
	font = face
	var viewport = get_viewport()
	scale = Vector2(viewport.size)/Vector2(W,H)
	var cam = Camera3D.new()
	cam.position.z = 3
	viewport.add_child(cam)
	var grid = PlaneMesh.new()
	grid.orientation = PlaneMesh.FACE_Z
	grid.subdivide_width = 511
	grid.subdivide_depth = 287
	var sheet = MeshInstance3D.new()
	sheet.mesh = grid
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field = load("res://airbrief/relief.res")
	if not field.has_mipmaps(): field.generate_mipmaps()
	mat.shader = preload("res://airbrief/relief.gdshader")
	mat.set_shader_parameter("field",ImageTexture.create_from_image(field))
	sheet.material_override = mat
	viewport.add_child(sheet)
	glow.gradient = Gradient.new()
	glow.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.width = 128
	glow.height = 128
	glow.fill_from = Vector2(.5,.5)
	glow.fill_to = Vector2(1,.5)

func extent(screen: float,h: float) -> Vector2:
	var y = screen/zoom
	var z = h-centre.z
	var v = (y*(1.-z*cos(tilt)/dist)+z*sin(tilt))/(cos(tilt)+y*sin(tilt)/dist)
	return Vector2(W*.54/zoom*(1.-(v*sin(tilt)-centre.z*cos(tilt))/dist),v)

func frame(chapter: int,t: float,now: float,night: bool):
	step = chapter
	elapsed = t
	clock = now
	var p = .91*smoothstep(0.,3.7 if step==0 else 1.46,t)+.09*smoothstep(0.,6.,t)
	var a = VIEWS[step]
	var b = VIEWS[step+1]
	centre = Vector3(a[0],a[1],a[5]).lerp(Vector3(b[0],b[1],b[5]),p)
	zoom = a[2]*pow(b[2]/a[2],p)
	tilt = lerpf(a[3],b[3],p)
	yaw = lerpf(a[4],b[4],p)
	dist = 1320./zoom
	across = Vector3(cos(yaw),-sin(yaw),0)
	down = Vector3(sin(yaw)*cos(tilt),cos(yaw)*cos(tilt),-sin(tilt))
	eye = across.cross(down)
	var far_edge = extent(-H*.54,0)
	var near_edge = extent(H*.54,154)
	mat.set_shader_parameter("centre",centre)
	mat.set_shader_parameter("across",across)
	mat.set_shader_parameter("down",down)
	mat.set_shader_parameter("eye",eye)
	mat.set_shader_parameter("extent",Vector4(far_edge.x,far_edge.y,near_edge.x,near_edge.y))
	mat.set_shader_parameter("chart_scale",Vector2(2.*zoom/W,2.*zoom/H))
	mat.set_shader_parameter("distance_to_eye",dist)
	mat.set_shader_parameter("clock",clock)
	mat.set_shader_parameter("moon",float(night))
	get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()

func project(p: Vector3) -> Vector2:
	var v = p-centre
	return Vector2(W,H)*.5+Vector2(v.dot(across),v.dot(down))*zoom/(1.-v.dot(eye)/dist)

func floor_at(x: float,y: float):
	return maxf(0.,field.get_pixel(roundi((x+100)*1.28),roundi((y+120)*1.28)).a*170.-30.)

func tint(c: Color,k=1.):
	return Color(c,clampf(alpha*k,0.,1.))

func halo(p,r,c):
	draw_texture_rect(glow,Rect2(p-Vector2(r,r),Vector2(r,r)*2),false,tint(c,.31))

func ring(p,r,c,w=1.,k=1.,a=0.,b=TAU):
	draw_arc(p,r,a,b,clampi(ceili((b-a)*sqrt(r)*1.85),6,150),tint(c,k),w,true)

func corners(p,r,c,w=2.):
	for j in 4:
		var angle = j*TAU*.25
		var d = Vector2.from_angle(angle)
		ring(p,r,c,w,1.,angle-.21,angle+.21)
		draw_line(p+d*(r-4.),p+d*(r+6.),tint(c),w,true)

func tether(pos,c):
	var a = project(pos)
	var b = project(Vector3(pos.x,pos.y,floor_at(pos.x,pos.y)))
	if a.distance_to(b)<11.: return
	draw_line(a,b,tint(c,.61),1.5,true)
	halo(b,23,c)
	ring(b,6,c,1.,.74)
	draw_circle(b,2.7,tint(c))

func text(p,s,px,c):
	draw_string_outline(font,p,s,0,-1,px,3,tint(INK,.92))
	draw_string(font,p,s,0,-1,px,tint(c))

func label(p,delta,title,c,detail=""):
	if not Rect2(0,0,W,H).has_point(p): return
	var w = ceilf(maxf(font.get_string_size(title,0,-1,20).x,font.get_string_size(detail,0,-1,17).x))+24
	var height = 54 if detail else 33
	var side = signf(delta.x)
	var left = -w if side<0 else 0.
	var q = (p+delta).clamp(Vector2(12-left,height+17),Vector2(W-12-w-left,H-13))
	var origin = q+Vector2(left,-height)
	draw_polyline([p,q-Vector2(side*11,0),q+Vector2(side*w,0)],tint(c,.73),1.2,true)
	draw_rect(Rect2(origin,Vector2(w,height)),tint(INK,.88))
	draw_rect(Rect2(q+Vector2(-3 if side<0 else 0,-height),Vector2(3,height)),tint(c))
	text(origin+Vector2(11,24),title,20,Color("ffb3b6") if c==RED else c)
	if detail: text(origin+Vector2(11,46),detail,17,WHITE)

func shape(p,points,angle,s,c,edge=INK,w=2.):
	var poly = PackedVector2Array()
	for pt in points:
		poly.append(p+pt.rotated(angle)*s)
	draw_colored_polygon(poly,tint(c))
	poly.append(poly[0])
	draw_polyline(poly,tint(edge),w,true)

func aircraft(p,angle,s,c,scout=false):
	var poly = PackedVector2Array()
	var colors = PackedColorArray()
	for pt in (SCOUT if scout else FIGHTER):
		poly.append(p+pt.rotated(angle)*s)
		colors.append(tint(c.lerp(Color.WHITE,clampf(-pt.y/16.,0.,1.))))
	var outline = poly.duplicate()
	outline.append(poly[0])
	draw_polyline(outline,tint(INK),3*s,true)
	draw_polygon(poly,colors)
	draw_polyline(outline,tint(Color("ffada4") if c==RED else Color("d8ffff")),.84*s,true)
	if not scout:
		draw_line(p+Vector2(0,-10).rotated(angle)*s,p+Vector2(0,-3).rotated(angle)*s,tint(INK,.64),2.*s,true)
		for i in [-1,1]:
			draw_line(p+Vector2(2*i,3).rotated(angle)*s,p+Vector2(8*i,4).rotated(angle)*s,tint(INK,.55),2.*s,true)

func trail(p,delta,c,ticks=false):
	for i in 16:
		var a = p+delta*(i/16.)
		var k = .85*(1.-i/16.)
		draw_line(a,a+delta/16.,tint(c,k),2.,true)
		if ticks: draw_line(a,a+delta/100.,tint(c,k),6.,true)

func hostile():
	var drift = 1.-.68*smoothstep(0.,5.4,elapsed) if step==0 else .32*(1.-smoothstep(0.,2.2,elapsed)) if step==1 else 0.
	var origin = Vector3(664+35*drift,194-25*drift,0)
	var p = project(origin+Vector3(0,0,85))
	var r = zoom*70
	alpha = smoothstep(.14,.72,elapsed) if step==0 else 1.-smoothstep(0.,.82,elapsed) if step==3 else 1.
	if alpha<=0: return
	halo(p,r*1.75,RED)
	if step<=1:
		var radius = r*2.34
		var scan = fmod(clock*.44,1.)*TAU
		var fan = PackedVector2Array([p])
		var colors = PackedColorArray([tint(CYAN,.08)])
		for i in 31:
			fan.append(p+Vector2.from_angle(scan-1.38+i*.046)*radius)
			colors.append(tint(WHITE,i*.005))
		draw_polygon(fan,colors)
		draw_line(p,p+Vector2.from_angle(scan)*radius,tint(WHITE,.46),1.,true)
		for i in 72:
			var dir = Vector2.from_angle(TAU*i/72.)
			draw_line(p+dir*radius,p+dir*(radius+(3 if i%3 else 6 if i%9 else 12)),tint(WHITE,.44),1.,true)
		ring(p,radius,CYAN,1.,.38)
		ring(p,radius,WHITE,1.8,.81,scan-.2,scan)
		ring(p,r*3.25,CYAN,1.,.18)
	ring(p,r,RED,1.,.6)
	corners(p,r,RED)
	var focus = smoothstep(.62,1.18,elapsed) if step==1 else 1.-smoothstep(0.,.63,elapsed) if step==2 else 0.
	for d in GROUP: tether(origin+d,RED)
	for d in GROUP:
		var a = project(origin+d)
		trail(a,Vector2(r,-r*.78),RED,true)
		halo(a,sqrt(zoom)*31,RED)
		aircraft(a,-2.12+yaw,sqrt(zoom)*(1.18+.23*focus),RED)
	if step<2:
		label(p+Vector2(.73,-.65)*r,Vector2(28,-25),"不明机群  ×3",RED)
	if focus<=0: return
	alpha *= focus
	var calls = 6. if step==2 else elapsed
	var count = 0
	for i in 3:
		var a = calls-.76-i*1.22
		if a<0.: continue
		count+=1
		if a<1.24:
			for j in 3:
				ring(p,r*(1.08+(1.-a/1.24)*1.52+j*.098),GOLD,1.9,.74*(1.-smoothstep(.54,1.24,a)),1.93,3.08)
	var pos = Vector2(minf(p.x+r+34.,W-149.),p.y+7.)
	draw_rect(Rect2(pos-Vector2(13,21),Vector2(154,91 if calls>3.88 else 54)),tint(INK,.83))
	text(pos+Vector2(0,7),"呼叫  0%d / 03"%count,20,GOLD)
	for i in 3: draw_rect(Rect2(pos+Vector2(i*40,19),Vector2(33,3)),tint(GOLD,1. if i<count else .27))
	if calls>3.88: text(pos+Vector2(0,56),"无应答",21,Color("ff8291"))

func leg(i,t):
	return project(FIXES[i].lerp(FIXES[i+1],t)+Vector3(0,0,50*t*(1.-t)))

func route():
	var e = elapsed if step==2 else 6.
	var focus = smoothstep(.18,1.34,elapsed) if step==3 else 0.
	alpha = smoothstep(1.04,1.47,e)
	if alpha<=0: return
	var origin = project(FIXES[0])
	var mid = project(FIXES[1])
	var target = project(FIXES[2])
	var prog = smoothstep(1.1,3.05,e)
	var join = smoothstep(.97,4.8,elapsed) if step==3 else 0.
	tether(FIXES[0],CYAN)
	if prog>.45: tether(FIXES[1],CYAN)
	if prog>.94: tether(FIXES[2],GOLD)
	for i in 2:
		var c = GOLD if i else CYAN
		var l = clampf(prog*2.-i,0.,1.)
		var points = PackedVector2Array()
		for j in 21:
			points.append(leg(i,j*l/20.))
			if j<20: draw_line(leg(i,j/20.),leg(i,(j+.5)/20.),tint(c,.57),1.,true)
		if l<=0.: continue
		draw_polyline(points,tint(c,.15),10.,true)
		draw_polyline(points,tint(INK),4.3,true)
		draw_polyline(points,tint(c),2.4,true)
		if l<1:
			halo(points[-1],26,c)
			draw_circle(points[-1],3.5,tint(WHITE))
		if i:
			draw_circle(mid,5,tint(INK))
			ring(mid,5,c,1.65)
		var u = .27+fmod(.44*clock,1.)*.47
		if l>=u and (i or focus<.5):
			shape(leg(i,u),[Vector2(-6,-6),Vector2(6,0),Vector2(-6,6),Vector2(-3,0)],(leg(i,1.)-leg(i,0.)).angle(),1.,c,INK,1.)
	if prog>=.94:
		halo(target,36,GOLD)
		shape(target,[Vector2(-7,-7),Vector2(7,-7),Vector2(7,7),Vector2(-7,7)],PI/4.,1.,INK,GOLD,2.8)
		corners(target,17,GOLD)
		if focus<.3: label(target-Vector2(12,11),Vector2(-37,-27),"拦截点",GOLD)
	var pulse = fmod(clock*.52,1.)
	halo(origin,74,CYAN)
	ring(origin,34,CYAN,1.28,.67)
	ring(origin,37.+52.*pulse,CYAN,1.,1.-pulse)
	corners(origin,34,CYAN)
	var own = leg(0,join*maxf(.45,1.-63./maxf(1.,mid.distance_to(origin))))
	if join>0.:
		draw_circle(origin,5,tint(CYAN))
		halo(own,40,CYAN)
	aircraft(own,1.2,1.23,CYAN)
	var offset = smoothstep(0.,.54,join)
	label(own+Vector2(-24,lerpf(-24,4,offset)),Vector2(-27,lerpf(-21,4,offset)),"DUET 07",CYAN,"我机" if join>0. else "出击点")
	if not training and focus<.18 and e>=1.65:
		var guard = smoothstep(1.65,4.01,e)
		var scout = Vector3(753-65*guard,446-49*guard,63)
		var point = project(scout)
		alpha = (1.-smoothstep(0.,.18,focus))*smoothstep(1.65,2.62,e)
		tether(scout,CYAN)
		draw_dashed_line(project(Vector3(858,522,63)),point,tint(CYAN,.6),1.65,8)
		for j in 18: ring(point,36,CYAN,1.55,.81,j*TAU/18.,(j+.68)*TAU/18.)
		ring(point,44,CYAN,1.,.38)
		halo(point,54,CYAN)
		aircraft(point,-.98,1.18,CYAN,true)
		label(point+Vector2(27,-23),Vector2(29,-23),"掩护侦察机",CYAN)
	if focus<=0.: return
	var wing = project(Vector3(313,476,51)).lerp(mid+Vector2(3,44),join)
	alpha = smoothstep(.3,1.,focus)
	draw_dashed_line(wing,mid,tint(CYAN,.67),1.5,8)
	var tone = CYAN if join>=1. else GOLD
	halo(mid,52,tone)
	ring(mid,19,tone)
	corners(mid,19,tone,2.4)
	if join>=1.:
		var burst = smoothstep(4.8,5.42,elapsed)
		ring(mid,19.+burst*65.,tone,2.,1.-burst)
		draw_circle(mid,5,tint(tone))
	label(mid-Vector2(15,13),Vector2(-27,-26),"会合完成" if join>=1. else "会合点",tone)
	halo(wing,65,CYAN)
	for delta in [Vector2(-25,26),Vector2.ZERO]:
		trail(wing+delta,Vector2(-46,54),CYAN)
		aircraft(wing+delta,.73,.93,CYAN)
	label(wing+Vector2(18,6),Vector2(30,22),"FALCON",CYAN,"隼队")

func _draw():
	if not field: return
	alpha = 1.
	var compass = Vector2(55,65)
	var angle = atan2(-across.y,down.y)
	draw_circle(compass,25,tint(INK,.58))
	ring(compass,25,WHITE,1.,.6)
	text(compass+Vector2(-6,-31).rotated(angle),"N",16,WHITE)
	shape(compass,[Vector2(0,-21),Vector2(-8,13),Vector2(0,7),Vector2(8,13)],angle,1.,WHITE,WHITE,1.)
	shape(compass,[Vector2(0,-21),Vector2(0,7),Vector2(8,13)],angle,1.,Color("548ea8"),WHITE,1.)
	if step!=1 or elapsed<.5:
		var peak = project(Vector3(360,205,floor_at(360,205)))
		alpha = [.95,1.-smoothstep(0.,.47,elapsed),.85*smoothstep(.98,1.35,elapsed),.85*(1.-smoothstep(0.,.88,elapsed))][step]
		shape(peak,[Vector2(0,-8),Vector2(8,6),Vector2(-8,6)],0.,1.,INK,WHITE,1.4)
		draw_circle(peak+Vector2.DOWN,1.6,tint(WHITE))
		label(peak+Vector2(-7,6),Vector2(-34,35),"妖怪之山",WHITE)
	hostile()
	if step>=2: route()
