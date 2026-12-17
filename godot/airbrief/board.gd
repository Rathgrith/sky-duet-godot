extends RefCounted
# Mission 01's narration, relief pass and clickable controls live only on
# this page. No battle objects or checkpoint changes are needed to seek.
const Chart = preload("res://airbrief/chart.gd")
const KEYS = ["brief1","brief2","brief3","brief4"]
const TITLES = ["不明机群","呼叫无应答","升空拦截","与隼队会合"]
const NOTES = ["妖怪之山上空 · 3 架","已呼叫 3 次","掩护侦察机","DUET 07    /    FALCON"]
const WORDS = ["十分钟前，妖怪之山上空出现不明机群。","三次呼叫，对方均未回应。","立即拦截，掩护侦察机查明来路。","与隼队会合。祝各位好运。"]
const WHITE = Color("eff9ff")
const BLUE = Color("97e9f3")
const DIM = Color("a8bfd0")
const LINE = Color("85bbd83d")
const DARK = Color("05182c")
const PANEL = Rect2(88,155,944,474)
var script_keys=KEYS.duplicate()
var step = 0
var elapsed = 0.
var time = 0.
var paused = false
var spoken = false
var done = false
var timing = [5.79,5.4,5.4,5.4]
var viewport: SubViewport
var chart: Node2D
var last_frame = []
var gradients = {}
var pair = preload("res://airbrief/formation.gd").new()

func pair_input(h):
	return pair.handle(h,self)

func reset(h):
	time = 0.
	script_keys[2]="engage" if h.training else KEYS[2]
	for i in 4:
		if script_keys[i] in h.audio.lines:
			timing[i] = maxf(5.4,h.audio.lines[script_keys[i]][3]+1.46)
	jump(h,0)

func close(h):
	pair.clear()
	h.audio.hold(false)
	h.audio.silence()
	paused = false
	if is_instance_valid(viewport):
		viewport.queue_free()
	viewport = null
	chart = null
	last_frame = []

func jump(h,index):
	h.audio.hold(false)
	h.audio.silence()
	step = clampi(index,0,3)
	elapsed = 0.
	spoken = false
	paused = false
	done = false

func toggle(h):
	if done:
		jump(h,0)
		return
	paused = not paused
	h.audio.hold(paused)

func advance(h):
	if step==3: depart(h)
	else: jump(h,step+1)

func depart(h):
	h.choice = 0
	h.activate()

func tick(h,dt):
	if pair.viewport:
		pair.tick(dt)
		return
	if paused or done: return
	time += dt
	elapsed = minf(timing[step],elapsed+dt)
	if not spoken and elapsed>=.26:
		h.audio.say(script_keys[step],true)
		spoken = true
	if elapsed>=timing[step]:
		if step<3: jump(h,step+1)
		else: done = true

func _update_chart(ui,h):
	if not is_instance_valid(viewport):
		viewport = SubViewport.new()
		viewport.size = Vector2i(1250,628)
		viewport.own_world_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		ui.add_child(viewport)
		chart = Chart.new()
		viewport.add_child(chart)
		chart.training=h.training
		chart.build(ui.heavy)
		last_frame = []
	var state = [step,elapsed if h.hud_shake else 6.,time if h.hud_shake else 1.,h.night]
	if state!=last_frame:
		chart.frame(state[0],state[1],state[2],state[3])
		last_frame = state
	ui.draw_texture_rect(viewport.get_texture(),PANEL,false)
	ui.draw_rect(PANEL,Color("96d7f458"),false,1.)
	for x in [-1,1]:
		for y in [-1,1]:
			var p = PANEL.get_center()+PANEL.size*Vector2(x,y)*.5
			ui.bar(p,p-Vector2(x*19,0),Color("bceeffaa"),2.)
			ui.bar(p,p-Vector2(0,y*19),Color("bceeffaa"),2.)

func _wash(ui,rect,a,b,radial=false):
	if not gradients.has(a):
		var tex = GradientTexture2D.new()
		tex.gradient = Gradient.new()
		tex.gradient.colors = PackedColorArray([Color(a),Color(b)])
		tex.width = 512
		tex.height = 256 if radial else 64
		if radial:
			tex.fill = GradientTexture2D.FILL_RADIAL
			tex.fill_from = Vector2(.12,0)
			tex.fill_to = Vector2(.91,.12)
		else:
			tex.fill_to = Vector2(1,.22)
		gradients[a] = tex
	ui.draw_texture_rect(gradients[a],rect,false)

func _button(ui,h,rect,action):
	h.clicks.append([rect,action])
	if not h.pad and rect.has_point(ui.get_local_mouse_position()):
		ui.draw_rect(rect,Color("8edbff19"))
		ui.draw_rect(rect,Color("a9e7ff83"),false,1.)

func _key(ui,x,y,s,w,c):
	ui.draw_rect(Rect2(x,y-14,w,28),Color(c,.55),false,1.)
	ui.txt(x+w*.5,y+6,s,16,c,true,1)

func _header(ui,h,stripe):
	_wash(ui,Rect2(0,0,1600,900),"0a1a2b","040e1a")
	_wash(ui,Rect2(0,0,1600,900),"153a5599","153a5500",true)
	ui.draw_colored_polygon([Vector2(88,57),Vector2(94,45),Vector2(112,45),Vector2(106,57)],stripe)
	ui.txt(124,58,"M I S S I O N   0 1     /    B R I E F I N G",16,BLUE,true)
	ui.txt(85,119,"云上截击",52,WHITE,true)
	ui.txt(324,114,"妖怪之山上空",20,Color("d4e2ee"))
	ui.txt(1180,66,("短程演练　 /　 " if h.training else "对空作战　 /　 ")+h.RANKS[h.difficulty],18,Color("b0c5d7"),true,2)
	var join_x = 1184-ui.heavy.get_string_size(h.PARTNERS[h.pilot],0,-1,30).x-30.
	ui.txt(join_x-30,116,h.PLANES[h.plane],32,WHITE,true,2)
	ui.txt(join_x,116,"×",31,stripe,true,1)
	ui.txt(1184,116,h.PARTNERS[h.pilot],30,WHITE,true,2)
	ui.emblem(1212,84,138)
	var x = 1372
	var box = Rect2(x,57,140,53)
	ui.draw_rect(box,Color("102b3e"))
	ui.draw_rect(box,Color("94c8ea70"),false,1.)
	_key(ui,x+10,83,"View" if h.pad else "C",46 if h.pad else 29,BLUE)
	ui.txt(x+130,90,"调整编队",17 if h.pad else 18,BLUE,true,2)
	_button(ui,h,box,pair.begin.bind(h,self))
	_button(ui,h,Rect2(1208,32,148,104),func(): h.pilot=1-h.pilot)
	_button(ui,h,Rect2(join_x-160,78,135,51),func(): h.plane=posmod(h.plane+1,4))
	_button(ui,h,Rect2(1074,36,117,38),func(): h.difficulty=posmod(h.difficulty+1,3))

func _sky(ui,h):
	var x = 1202
	ui.draw_rect(Rect2(x,152,202,41),Color("85bbd85c"),false,1.)
	for i in 2:
		var rect = Rect2(x+2+i*80,154,80,37)
		var active = int(h.night)==i
		if active: ui.draw_rect(rect,Color("cde8ff") if i else Color("ffeac7"))
		var c = DARK if active else Color("bed6ea")
		var p = rect.position+Vector2(19,18)
		if i:
			ui.draw_circle(p,7,c,true,-1,true)
			ui.draw_circle(p+Vector2(3,-3),6.2,Color("cde8ff") if active else Color("061422"),true,-1,true)
		else:
			ui.draw_circle(p,4,c,true,-1,true)
			for j in 8:
				var dir = Vector2.from_angle(j*PI/4.)
				ui.bar(p+dir*6,p+dir*9,c,1.8)
		ui.txt(p.x+15,p.y+6,"月夜" if i else "原景",17,c,true)
		_button(ui,h,rect,func(): h.night=bool(i))
	_key(ui,x+165,172,"RS" if h.pad else "L",32,DIM)
	_button(ui,h,Rect2(x+162,152,40,41),func(): h.night=not h.night)

func _chapters(ui,h,stripe):
	ui.txt(1083,180,"作战简报",23,WHITE,true)
	_sky(ui,h)
	ui.txt(1512,179,"READY" if done else "PAUSE" if paused else "0%d / 04"%(step+1),18,BLUE,true,2)
	ui.box(1083,203,429,1,LINE)
	ui.box(1093,257,1,319,Color("76b7d46e"))
	for i in 4:
		var y = 205+i*106
		var rect = Rect2(1114,y,398,106)
		var active = step==i
		var d = 9 if active else 6
		var p = Vector2(1093.5,y+53)
		var diamond = PackedVector2Array([p-Vector2(0,d),p+Vector2(d,0),p+Vector2(0,d),p-Vector2(d,0),p-Vector2(0,d)])
		ui.draw_colored_polygon(diamond.slice(0,4),stripe if active else BLUE if step>i else Color("071526"))
		ui.draw_polyline(diamond,Color("ffffff90") if active else Color("709ebc"),1.,true)
		if active:
			_wash(ui,rect,"fcfeff","c8e7fc")
			ui.box(1114,y,6,106,stripe)
			ui.box(1114,y+102,398,4,Color("9fc5df"))
			ui.box(1114,y+102,398*elapsed/timing[i],4,Color("087898"))
		else:
			ui.box(1114,y+105,398,1,LINE)
		var offset = -5.*(1.-smoothstep(0.,.17,elapsed)) if active and h.hud_shake else 0.
		ui.txt(1152,y+65,"0%d"%(i+1),30,Color("095075") if active else BLUE if step>i else Color("89a9c5"),true,1)
		ui.txt(1191+offset,y+47,"拦截演练" if h.training and i==2 else TITLES[i],24,DARK if active else Color("b6cbdf"),true)
		ui.txt(1191+offset,y+78,"空战与要塞战" if h.training and i==2 else NOTES[i],18,Color("254564") if active else DIM,active)
		_button(ui,h,rect,jump.bind(h,i))

func _radio(ui,h):
	_wash(ui,Rect2(88,654,1424,113),"133e5a","0b1c30")
	ui.portrait(88,654,113,0)
	ui.draw_colored_polygon([Vector2(201,654),Vector2(202,654),Vector2(202,767),Vector2(188,767)],Color("123b56"))
	ui.box(88,654,1424,1,LINE)
	ui.box(88,766,1424,1,LINE)
	ui.txt(218,704,"AWACS　苍穹",15,BLUE,true)
	ui.txt(218,735,"SKYLINE",25,WHITE,true)
	var on_air = spoken and not paused and h.audio.talk_time>0.
	for i in 12:
		var size = 4.
		if on_air and h.hud_shake:
			size = 44.*minf(1.,.09+h.audio.signal_bin(i)*1.12)
		ui.box(344+i*5,710-size*.5,2.5,size,Color("8af6ff") if on_air else Color("85b6d2"))
	ui.box(430,683,1,55,Color("94c8ea4f"))
	var words = h.audio.lines[script_keys[step]][1] if script_keys[step] in h.audio.lines else WORDS[step]
	ui.txt(462,719,words,26,WHITE,true)
	for i in 2:
		var box = Rect2(1370+i*62,685,51,51)
		var p = box.get_center()
		var c = Color("b2f5ff") if i else Color("d2ebff")
		ui.draw_rect(box,Color("87dfff26") if i else Color("4081b026"))
		ui.draw_rect(box,Color("a5dcff5c"),false,1.)
		if not i or done:
			ui.draw_arc(p,10.,-2.92,2.6,40,c,2.,true)
			ui.draw_polyline([p-Vector2(10,10),p-Vector2(10,1),p-Vector2(1,1)],c,2.,true)
		elif paused:
			ui.draw_colored_polygon([p+Vector2(-6,-10),p+Vector2(10,0),p+Vector2(-6,10)],c)
		else:
			for j in [-1,1]: ui.box(p.x+j*5-2,p.y-9,4,18,c)
		_button(ui,h,box,toggle.bind(h) if i else jump.bind(h,step))
		ui.txt(p.x,756,("Y" if h.pad else "P") if i else ("X" if h.pad else "R"),13,DIM,true,1)

func _footer(ui,h):
	var last = step==3
	for i in 5:
		var x = [88,251,475,956,1247][i]
		var w = [145,196,203,266,265][i]
		var rect = Rect2(x,792,w,72)
		var key = (["B","LS","START","◀" if last else "A","A" if last else "LT"] if h.pad else ["Esc","T","X","←" if last else "Enter","Enter" if last else "Space"])[i]
		var title = ["返回","操控试飞","直接出击","上一段" if last else "下一段  ›","编队起飞  »"][i]
		var color = BLUE if i==1 else WHITE if i>=3 else Color("c0d5e5")
		if i>=2:
			if i==4: _wash(ui,rect,"c91938","f6394b")
			else: ui.draw_rect(rect,Color("11335366"))
			ui.draw_rect(rect,Color("ff6877") if i==4 else LINE,false,1.)
		var kw = maxf(34,ui.heavy.get_string_size(key,0,-1,16).x+19)
		var size = 22 if i>=3 else 19
		var start = x if i==0 else x+(w-kw-16.-ui.heavy.get_string_size(title,0,-1,size).x)*.5
		_key(ui,start,828,key,kw,color)
		ui.txt(start+kw+16,836,title,size,color,true)
		var action = [h.back,h.start_lesson,h.direct,jump.bind(h,2) if last else advance.bind(h),depart.bind(h)][i]
		_button(ui,h,rect,action)
	ui.box(232,812,1,32,LINE)
	ui.txt(814,824,"LB / RB    机型" if h.pad else "Q / E    切换机型",16,DIM,true,1)
	ui.txt(814,849,"十字键    选择章节" if h.pad else "Tab    调整难度",15,DIM,false,1)

func draw(ui,h):
	if pair.viewport:
		pair.draw(ui,h,self)
		return
	var stripe = Color("ffcd57") if h.pilot else Color("ff4650")
	_header(ui,h,stripe)
	_update_chart(ui,h)
	_chapters(ui,h,stripe)
	_radio(ui,h)
	_footer(ui,h)
