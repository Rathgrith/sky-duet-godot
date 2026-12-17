extends RefCounted
# This editor keeps its draft and camera local. The saved pairing and
# voice playback head must survive both cancellation and pilot changes.
const Cover = preload("res://cover/cover.gd")
const PLATE = preload("res://airbrief/flight_line.gdshader")
const JETS = ["FLANKER-E   /   制空","SUPER HORNET   /   支援","TOMCAT   /   截击","RAFALE   /   敏捷"]
const COATS = ["博丽朱印","夜樱","原厂涂装","黄金彗星","星图","原厂涂装"]
const BLUE = Color("a1f5ff")
const WHITE = Color("f7fcff")
const DARK = Color("042337")
const DIM = Color("bdd4e6")
var viewport
var stage
var row = 0
var plane = 0
var pilot = 0
var difficulty = 0
var night = false
var hud_shake = true
var livery = []
var resume = false
var bias = 1.
var stick_time = 0
var gradients={}
var badges={}
var previous=-1
const PALETTE=[["eeece2","cb122f","2a3349"],["192139","9a173d","ff8b9f"],["96a7b6","546276","334258"],["16172e","7657b8","fca62b"],["e9f7fa","234484","38d5df"],["96a7b6","546276","334258"]]
# The mirrored plan views are the four source paths from hangar.js.
const AIRFRAMES=[
	['M0 1Q-3 5-3 14L-5 21-10 29-29 43-29 47-11 44-9 51-16 58-16 61-6 58-5 61-3 61-1.5 56 0 63','M-4 38-25 44-10 42ZM-7 43-9 55-5 51Z'],
	['M0 2Q-4 7-3 16L-9 29-10 32-24 41-24 46-8 44-8 50-15 56-15 60-5 56-3 61 0 61','M-8 37-22 44-10 42ZM-7 45-11 53-6 50Z'],
	['M0 2Q-4 7-3 16L-9 24-12 32-30 42-30 47-9 41-9 48-18 56-18 60-9 57-8 61-3 61-2 53 0 54','M-8 29-11 36-7 47-5 50-5 29ZM-8 48-12 55-7 53Z'],
	['M0 2Q-3 8-3 18L-11 22-11 25-5 25-6 28-11 31-24 54-24 57-6 52-5 60 0 60','M-5 35-20 53-12 51ZM-3 40-5 49-3 56Z'],
]

func title_item(): return "start"

func begin(h,board):
	if viewport: return
	resume = not board.done and not board.paused
	if resume: board.toggle(h)
	h.clicks.clear()
	row = 0
	plane = h.plane
	pilot = h.pilot
	difficulty = h.difficulty
	night = h.night
	hud_shake = h.hud_shake
	livery = h.livery.duplicate()
	bias = 1.
	viewport = SubViewport.new()
	viewport.size = Vector2i(1600,900)
	viewport.own_world_3d = true
	if h.quality>0:viewport.msaa_3d=Viewport.MSAA_2X
	h.hud.add_child(viewport)
	stage = Cover.new()
	viewport.add_child(stage)
	stage.build(self)
	stage.clock=1.14
	stage.backdrop.shader=PLATE
	stage.backdrop.set_shader_parameter("sun",load("res://cover/day.res"))
	stage.backdrop.set_shader_parameter("moon",load("res://cover/moon.res"))
	stage.light.light_specular=.24
	stage.bounce.light_specular=.32
	stage.key.light_specular=.17
	previous=-1
	tick(0.)

func clear():
	if is_instance_valid(viewport):
		stage.host = null
		viewport.queue_free()
	stage = null
	viewport = null

func finish(h,board,apply):
	if apply:
		h.plane = plane
		h.pilot = pilot
		h.difficulty = difficulty
		h.save()
	h.clicks.clear()
	clear()
	if resume: board.toggle(h)

func tick(dt):
	if hud_shake: stage.clock+=dt
	var t=stage.clock
	stage._weather(t,dt,hud_shake)
	stage._aircraft(t,0.)
	stage.jet.thrust=.29
	if not night:
		stage.lens.environment.ambient_light_color=Color("cee0ff")
		stage.lens.environment.ambient_light_energy=.82
		stage.bounce.light_color=Color("e7ecff")
		stage.key.light_color=Color("f9f5ff")
	bias = lerpf(bias,[1.,-1.,0.][row],1.-exp(-8.*dt) if hud_shake else 1.)
	stage.trail.clear_surfaces()
	stage.lens.fov = 40.-bias*.9
	var height = 2.*tan(deg_to_rad(stage.lens.fov)*.5)
	var width = height*16./9.
	var eye=Basis.from_euler(Vector3(-.033+.009*sin(t*.19),-.404+atan(.23*width)-.012*sin(t*.16),-.022+.014*cos(t*.23)))
	var sun=eye.transposed()*Vector3(.381,.247,-.892)
	stage.backdrop.set_shader_parameter("source",Vector2(.5-sun.x/(sun.z*width),.5+sun.y/(sun.z*height)))
	var z = Cover.FUSELAGE[plane]/(width*(.374 if pilot else .398)*(1.+.046*bias))
	var x = (.586 if pilot else .594)+.005*sin(t*.43)+.005*bias
	var y = (.371 if pilot else .412)+.012*cos(t*.47)
	stage.jet.position = Vector3((x-.5)*width*z,(.5-y)*height*z,-z)
	stage.jet.rotation = Vector3(.053+.026*cos(t*.39),2.235-.069*sin(t*.31),.884+.077*sin(t*.54)+.053*bias)
	for i in 2:
		stage.charms[i].visible = false
		var actor = stage.actors[i]
		actor.visible = i==pilot
		if i!=pilot: continue
		var size = minf(.552,.271*16./9.) if i else .578
		x = (.818 if i else .844)+.004*sin(t*.79)+.008*bias
		y = (.558 if i else .516)+.01*sin(t*1.13)
		z = 2.08/(height*size*(1.-.071*bias))
		actor.position = Vector3((x-.5)*width*z,(.5-y)*height*z,-z)
		actor.rotation = Vector3(.064+.018*sin(t*.7),(2.57 if i else 2.511)-.06*sin(t*.56),-.146+.047*cos(t*.62))

		actor.time=t
		actor.turn=.103+.051*sin(t*.86)
		actor.thrust=.52+.061*sin(t*.67)
		var frame={"night":night,"active":true,"human":true,"pair":true,"travel":actor.thrust,"bank":actor.turn,"unfold":1.,
			"vel":-actor.basis.z*actor.thrust*99.,"reset":previous!=pilot}
		actor.actor_pose.apply(actor,dt,frame)
		if actor.broom:actor.broom.flutter(t,.7*actor.thrust)
		# The selector uses the untonemapped cover viewport. Apply the
		# film curve only to the portrait, retaining full flight motion.
		actor.finish_fx.update(actor,dt,{"active":false,"pair":true,"night":night,"unfold":1.})
		previous=pilot

func choose(h,index,val):
	row = index
	match row:
		0: plane = posmod(val,4)
		1:
			pilot = posmod(val,2)
			stage.who = float(pilot)
		2: difficulty = posmod(val,3)
	h.audio.play("move")

func handle(h,board):
	if not viewport:
		if not Input.is_action_just_pressed("standard"): return false
		begin(h,board)
		return true
	if Input.is_action_just_pressed("cancel"):
		finish(h,board,false)
	elif Input.is_action_just_pressed("confirm"):
		finish(h,board,true)
	else:
		var dx = int(Input.is_action_just_pressed("nav_right"))-int(Input.is_action_just_pressed("nav_left"))
		var dy = int(Input.is_action_just_pressed("nav_down") or Input.is_action_just_pressed("cycle"))-int(Input.is_action_just_pressed("nav_up"))
		if h.pad and h.device>=0:
			var stick = Vector2(Input.get_joy_axis(h.device,JOY_AXIS_LEFT_X),Input.get_joy_axis(h.device,JOY_AXIS_LEFT_Y))
			if stick.length()<.35: stick_time = 0
			if stick.length()>.65 and Time.get_ticks_msec()>stick_time:
				if absf(stick.x)>absf(stick.y): dx = signi(roundi(stick.x))
				else: dy = signi(roundi(stick.y))
				stick_time = Time.get_ticks_msec()+250
		if dy:
			row = posmod(row+dy,3)
			h.audio.play("move")
		elif dx:
			choose(h,row,[plane,pilot,difficulty][row]+dx)
	return true

func _gradient(name,stops,colors,axis):
	if gradients.has(name):return gradients[name]
	var ramp=Gradient.new()
	ramp.offsets=PackedFloat32Array(stops)
	var tints=PackedColorArray()
	for c in colors:tints.append(Color(c))
	ramp.colors=tints
	var tex=GradientTexture2D.new()
	tex.gradient=ramp
	tex.width=1 if axis==Vector2.DOWN else 512
	tex.height=1 if axis==Vector2.RIGHT else 512
	tex.fill_to=axis
	gradients[name]=tex
	return tex

func _badge(i,c):
	var id=str(i)+c.to_html(false)
	if badges.has(id):return badges[id]
	var half='<path fill="#%s" d="%sZ"/><path fill="#143551" opacity=".6" d="%s"/>'%[c.to_html(false),AIRFRAMES[i][0],AIRFRAMES[i][1]]
	var source='<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="-48 -16 96 96"><g transform="rotate(42 0 32)">'+half+'<g transform="scale(-1 1)">'+half+'</g><path d="M0 1V60" stroke="#'+c.to_html(false)+'" stroke-width=".75"/><path d="M0 10Q-4 15 0 24Q4 15 0 10" fill="#143551"/><path d="M0 30V52" stroke="#143551" stroke-width="1.3" opacity=".5"/></g></svg>'
	var im=Image.new()
	im.load_svg_from_string(source,2.)
	im.resize(83,83,Image.INTERPOLATE_LANCZOS)
	badges[id]=ImageTexture.create_from_image(im)
	return badges[id]

func _key(ui,x,y,legend,width,tint):
	ui.draw_rect(Rect2(x,y-14,width,28),Color(tint,.67),false,1.5)
	ui.txt(x+width*.5,y+6,legend,14,tint,true,1)

func _footer(ui,h,board):
	ui.box(80,776,1440,1.7,Color("c0e7f249"))
	var cancel=Rect2(80,801,155,59)
	ui.draw_rect(cancel,Color("102b41b8"))
	ui.draw_rect(cancel,Color("badcee61"),false,1.45)
	_key(ui,107,831,"B" if h.pad else "Esc",43,WHITE)
	ui.txt(168,837,"取消",18,WHITE,true)
	board._button(ui,h,cancel,finish.bind(h,board,false))
	_key(ui,275,831,"▲ ▼" if h.pad else "↑ ↓",39,DIM)
	ui.txt(321,836,"选择项目",15,DIM)
	_key(ui,407,831,"◀ ▶" if h.pad else "← →",50,DIM)
	ui.txt(467,836,"切换",15,DIM)
	var confirm=Rect2(1290,801,230,59)
	ui.draw_rect(confirm,BLUE)
	ui.txt(1317,837,"确认编队",18,DARK,true)
	_key(ui,1438,831,"A" if h.pad else "Enter",54,DARK)
	board._button(ui,h,confirm,finish.bind(h,board,true))

func draw(ui,h,board):
	var full=Rect2(0,0,1600,900)
	ui.draw_texture_rect(viewport.get_texture(),full,false)
	ui.draw_texture_rect(_gradient("border",[0,.19,.72,.84,1],["07162970","07182e00","07182e00","07182e44","041120e8"],Vector2.DOWN),full,false)
	ui.draw_texture_rect(_gradient(night,[0,.18,.32,.41,.46 if night else .56],["04111ff7","071a2bfa","041421e6","071e342b" if night else "071e3494","071e3400"],Vector2.RIGHT),full,false)
	ui.draw_colored_polygon([Vector2(80,74),Vector2(86,61),Vector2(103,61),Vector2(97,74)],Color("ffcd57") if pilot else Color("ff4650"))
	ui.txt(116,74,"M I S S I O N  01    /    F O R M A T I O N",15,BLUE,true)
	for i in 4:ui.txt(80+i*59,144,"出击编队"[i],54,WHITE,true)
	ui.shadowed=true
	ui.txt(1520,85,"DUET 07",28,WHITE,true,2)
	var coat=COATS[stage.paint]
	ui.txt(1520,117,coat,17,WHITE,true,2)
	ui.shadowed=false
	var x=1520.-ui.heavy.get_string_size(coat,0,-1,17).x-59.
	for color in PALETTE[stage.paint]:
		ui.draw_colored_polygon([Vector2(x,116),Vector2(x+6,104),Vector2(x+22,104),Vector2(x+16,116)],Color(color))
		x+=16.
	var tags=[JETS[plane],["乐园的巫女","普通的魔法使"][pilot],["攻势较缓","常规攻势","攻势猛烈"][difficulty]]
	var labels=[h.PLANES,h.PARTNERS,h.RANKS]
	for r in 3:
		var y=[220,456,676][r]
		var n=[4,2,3][r]
		var bh=[102,85,54][r]
		var bw=534./n-8.
		if row==r:ui.draw_colored_polygon([Vector2(55,y-14),Vector2(64,y-8),Vector2(55,y-1)],BLUE)
		ui.txt(80,y,["战 机","搭 档","难 度"][r],20,BLUE if r==row else WHITE,true)
		ui.txt(606,y-2,tags[r],16,DIM,true,2)
		for i in n:
			var box=Rect2(80+i*(bw+8),y+17,bw,bh)
			var focus=[plane,pilot,difficulty][r]==i
			var active=focus and r==row
			var c=DARK if active else WHITE if focus else Color("c8dbea")
			var p=box.get_center()
			if active:
				for j in 10:ui.draw_rect(box.grow(j*2.),Color("52c6ff",.018*(1.-.1*j)))
				ui.draw_texture_rect(_gradient("active",[0,1],["c3fbff","89e7fb"],Vector2(1,.55)),box,false)
			elif focus:ui.draw_rect(box,Color("83e6ff24"))
			else:ui.draw_texture_rect(_gradient("idle",[0,1],["5583a726","a4d6f50c"],Vector2(1,.48)),box,false)
			ui.draw_rect(box,WHITE if active else Color("a1e4ef9c") if focus else Color("bbdef040"),false,1.45)
			if focus and not active:ui.box(box.position.x,box.end.y-3,bw,3,BLUE)
			match r:
				0:
					ui.draw_texture_rect(_badge(i,c),Rect2(p.x-42,p.y-51,84,84),false)
					ui.txt(p.x,p.y+38,labels[r][i],18,c,true,1)
				1:
					var left=p.x-(109 if i else 100)
					ui.draw_texture_rect(ui.CREST[i],Rect2(left,p.y-26,89,52),false)
					ui.txt(left+101,p.y-3,labels[r][i],18,c,true)
					ui.txt(left+101,p.y+19,["HAKUREI REIMU","KIRISAME MARISA"][i],13,Color(c,.86),true)
				2:
					var left=p.x-[38,50,42][i]
					ui.txt(left,p.y+6,labels[r][i],17,c,true)
					ui.txt(left+45,p.y+5,["EASY","NORMAL","HARD"][i],13,Color(c,.86),true)
			board._button(ui,h,box,choose.bind(h,r,i))
		if r==0:
			ui.txt(80,370,h.sp_name(plane),16,Color("ffdc94"),true)
			ui.txt(159,370,h.Rack.description(h.sp_for(plane),plane),16,WHITE)
		elif r==1:
			ui.txt(80,589,["灵符「梦想封印」","恋符「极限火花」"][pilot],16,Color("ffdc94"),true)
			ui.txt(223,589,["集火主目标，牵制附近两架敌机","施放时瞄准目标，贯穿整列敌机"][pilot],16,WHITE)
	_footer(ui,h,board)
