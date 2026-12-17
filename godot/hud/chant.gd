extends Node2D
## The cut-in uses the combat clock. It owns no timer, so the portrait
## never skips ahead while the pilot is reading a pause or radio screen.
const FACE=[preload("res://hud/chant_reimu.res"),preload("res://hud/chant_marisa.res")]
const PATCH=[preload("res://hud/chant_patch_reimu.res"),preload("res://hud/chant_patch_marisa.res")]
const PILOT=["REIMU","MARISA"]
const SPELL=["灵符「梦想封印」","恋符「极限火花」"]
const JET=["Su-35","F/A-18F","F-14","Rafale"]
const GOLD=Color("ffce67")
const ICE=Color("85f6ff")
const PAPER=Color("fff9e8")
const INK=Color("071127")
const BASE=[Color("901333"),Color("694096")]
const SHADE=[Color("350f27"),Color("211447")]
const LIGHT=[Color("ffddd6"),Color("fff1bc")]
const W:=384.
const S:=1.06
const FLOOR_Y:=900.*.485-50.*S
# Right half of each plan, wing facets, fin facets and exhaust offsets.
const PLANS=[
	[[0,1,2,5,3,14,5,21,10,29,29,43,29,47,11,44,9,51,16,58,16,61,6,58,5,61,3,61,1.5,56,0,63],
	[5,33,26,44,11,42],[7,43,9,55,5,51],4],
	[[0,2,2.5,7,3,16,9,29,10,32,23,39,23,46,8,44,8,50,15,56,15,60,5,56,3,61,0,61],
	[6,30,10,35,21,41,21,44,10,42],[7,45,11,53,6,50],2],
	[[0,2,2.5,7,3,16,9,24,12,30,33,37,33,42,9,39,9,48,18,56,18,60,9,57,8,61,3,61,2,53,0,54],
	[8,29,11,36,7,47,5,50,5,29],[8,48,12,55,7,53],5],
	[[0,2,2,8,3,18,11,22,11,25,5,25,6,28,11,31,24,54,24,57,6,52,5,60,0,60],
	[5,35,20,53,12,51],[3,40,5,49,3,56],2.6],
]
var reserved:Array[Vector2]=[]
var mask_panel:=Polygon2D.new()
var art:=Node2D.new()
var rim:=Node2D.new()
var glow:=GradientTexture2D.new()
var compact:=false
var duo:=false
var pilot:=0
var plane:=0
var phase:=0.
var age:=0.
var motion:=true
var eye_light:=0.
var thick:=0.
var depth:=0.
var tint:=GOLD
var badge:Texture2D
var font:Font

func _init():
	visible=false
	scale=Vector2.ONE*S
	mask_panel.clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
	add_child(mask_panel)
	mask_panel.add_child(art)
	add_child(rim)
	art.draw.connect(_portrait)
	rim.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rim.draw.connect(_caption)
	glow.width=96
	glow.height=96
	glow.fill=GradientTexture2D.FILL_RADIAL
	glow.fill_from=Vector2(.5,.5)
	glow.fill_to=Vector2(1.,.5)
	var colors:=Gradient.new()
	colors.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	glow.gradient=colors

func reserve(r:Rect2) -> void:
	if r.position.x<W*S+6. and r.end.y>125. and r.position.y<FLOOR_Y:
		reserved.append(Vector2(r.position.y-6.,r.end.y+6.))

func layout(top:float,warned:bool) -> float:
	var start:=top
	var room:=0.
	var bottom:=FLOOR_Y
	reserved.sort()
	for block in reserved+[Vector2(FLOOR_Y,FLOOR_Y)]:
		if block.x-start>room:
			room=block.x-start
			bottom=block.x
		start=maxf(start,block.y)
	room/=S
	if room<48.:return 0.
	compact=room<118. or warned
	var height:=minf(room,55. if compact else W*.57)
	thick=height if compact else clampf(height*.3,47.,61.)
	depth=height-thick
	return bottom-height*S

func present(ui,g) -> void:
	if g.incantation==0:return
	duo=g.incantation==2
	age=g.time-g.incantation_time
	var life:=1.55 if duo else 1.38
	if age<=0. or age>=life:return
	var top:=layout((151. if g.hit_time>0. else 125.)*S,_warning(g))
	if top<=0.:return
	pilot=ui.host.pilot
	plane=ui.host.plane
	badge=PATCH[pilot]
	font=ui.heavy
	motion=ui.host.hud_shake
	tint=GOLD if duo or pilot else Color("ff5569")
	var entering:=smoothstep(0.,.15,age)
	var leaving:=smoothstep(life-.18,life,age)
	phase=age/life if motion else .5
	eye_light=smoothstep(.09,.21,age)*(1.-smoothstep(.21,.42,age)) if motion else 0.
	position=Vector2(-W*S*(pow(1.-entering,2.)+leaving*.35) if motion else 0.,top)
	modulate.a=smoothstep(0.,.086,age)*(1.-leaving)
	mask_panel.visible=not compact
	if not compact:
		mask_panel.polygon=_points([-1.,minf(22.,depth*.14),W-6.,2.,W-6.-W*.104,depth+2.,-1.,depth+2.])
		mask_panel.vertex_colors=PackedColorArray([BASE[pilot],INK,INK,BASE[pilot]])
		art.queue_redraw()
	rim.queue_redraw()
	visible=true
	ui.tags.append(Rect2(0.,top,W*S,(depth+thick)*S))

func _points(xy:Array) -> PackedVector2Array:
	var points:=PackedVector2Array()
	for i in range(0,xy.size(),2):points.append(Vector2(xy[i],xy[i+1]))
	return points

func _shape(xy:Array,c:Color,outline:=Color.TRANSPARENT,width:=1.) -> void:
	var pts:=_points(xy)
	art.draw_colored_polygon(pts,c)
	if outline.a>0.:
		pts.append(pts[0])
		art.draw_polyline(pts,outline,width,true)

func _fade(xy:Array,left:Color,right:Color,bottom:=false) -> void:
	art.draw_polygon(_points(xy),[left,left if bottom else right,right,right if bottom else left])

func _spark(x:float,y:float,r:float,c:Color):
	_shape([x-r,y,x-r*.18,y-r*.18,x,y-r*1.27,x+r*.18,y-r*.18,x+r,y,
		x+r*.18,y+r*.18,x,y+r*1.27,x-r*.18,y+r*.18],c)

func _charm(x:float,y:float,k:float,angle:float):
	var red:=Color("c81945")
	art.draw_set_transform(Vector2(x,y),angle,Vector2.ONE*k)
	_shape([-9,-22,9,-22,9,16,3,22,-9,22],PAPER,Color("7b0f3599"),1.4)
	art.draw_polyline(_points([-6,18,-6,-19,6,-19,6,14,2,18,-6,18]),red,1.6,true)
	art.draw_arc(Vector2(0,-11),3.7,0.,TAU,16,red,1.7,true)
	art.draw_polyline(_points([0,-14,-1,-11,1,-10,0,-8]),red,1.9,true)
	art.draw_polyline(_points([0,-4,0,13,-3,11]),red,2.,true)
	for n in [-2,3,8]:art.draw_line(Vector2(-3,n+1),Vector2(3,n-1),red,1.6,true)
	_shape([3,22,3,16,9,16],Color("ffc8bc"))

func _star(x:float,y:float,r:float,turn:float):
	var pts:=[]
	art.draw_set_transform(Vector2(x,y),turn)
	art.draw_texture_rect(glow,Rect2(-2.1*r,-2.1*r,4.2*r,4.2*r),false,Color("fead545a"))
	for j in 10:
		var d:=r*(.47 if j%2 else 1.)
		pts.append_array([d*sin(PI*.2*j),-d*cos(PI*.2*j)])
	_shape(pts,GOLD,PAPER,1.3)
	for j in 5:
		art.draw_set_transform(Vector2(x,y),turn+j*PI*.4)
		_shape([0,0,0,-r,-r*.27,-r*.37],PAPER)

func _portrait():
	var v:=phase-.5
	var k:=minf(W/404.,depth/172.)*(1.07-phase*.1)
	var x:=W*(.347 if duo else .465)+v*W*.044
	var eye:=571. if pilot else 521.
	art.draw_set_transform(Vector2(x,depth*.505),-.058,Vector2(-k,k))
	# The two texture resources are the unchanged [0,320,720,460] regions
	# of the matching 1024 x 1536 illustrations in the flight art.
	art.draw_texture(FACE[pilot],Vector2(-295,320.-eye))
	if eye_light>0.:
		var q:=Vector2(35,-8) if pilot else Vector2(42,-4)
		art.draw_texture_rect(glow,Rect2(q-Vector2(21,16),Vector2(42,32)),false,Color("ffbc63",.43*eye_light))
		_spark(q.x,q.y,4.6,Color(PAPER,eye_light))
	art.draw_set_transform(Vector2.ZERO)
	var base:Color=BASE[pilot]
	_fade([0,0,W*.31,0,W*.31,depth,0,depth],Color(base,.85),Color(base,0.))
	_fade([W*.63,0,W,0,W,depth,W*.63,depth],Color(base,0.),Color(base,.75))
	_fade([0,depth*.72,W,depth*.72,W,depth,0,depth],Color(INK,0.),Color(INK,.56),true)
	k=minf(depth/146.,W/350.)
	if pilot:
		_star(W*.115-12.*v,depth*.66-11.*v,18.*k,.25+v*.72)
		if not duo:_star(W*.78+10.*v,depth*.3-16.*v,12.*k,-.36-v*.6)
	else:
		_charm(W*.108-16.*v,depth*.61-15.*v,1.21*k,-.51+v*.6)
		_charm(W*.185-9.*v,depth*.27+12.*v,.66*k,.42-v*.42)
		if not duo:_charm(W*.785+16.*v,depth*.38-18.*v,.97*k,.46+v*.54)
	art.draw_set_transform(Vector2.ZERO)
	for j in 13:
		x=W*(.021+.17*(j%7)/7. if j%2 else .71+.18*(j%9)/9.)-v*(7+j%5*4)
		if duo and x>W*.5:continue
		var y:=depth*(.18+.78*((j*7)%13)/13.)-v*(9+j%4*5)
		_spark(x,y,k*(2.8 if j%4 else 6.),PAPER if j%3 else GOLD)
	if duo:_formation()
	if motion and age<.39:
		x=W*(smoothstep(.025,.39,age)*1.5-.26)
		_fade([x,0,x+42,0,x-37,depth,x-98,depth],Color("fffbea3c"),Color("ffe2a500"),true)

func _formation() -> void:
	var plan:Array=PLANS[plane]
	var shape:Array=plan[0].duplicate()
	for i in range(shape.size()-4,0,-2):shape.append_array([-shape[i],shape[i+1]])
	var center:=Vector2(W*.75,depth*.435)
	var k:=minf(W*.246,(depth-25.)*.82)/64.
	var seam:=Vector2(W*.675,0)
	var foot:=Vector2(W*.521,depth)
	_fade([seam.x,0,W,0,W,depth,foot.x,depth],Color("062b4cec"),Color("030e26fb"))
	art.draw_line(seam,foot,GOLD,2.,true)
	art.draw_line(seam+Vector2(4,0),foot+Vector2(4,0),Color(ICE,.73),.9,true)
	art.draw_set_transform(center,0.,Vector2.ONE*k)
	art.draw_texture_rect(glow,Rect2(-59,-56,118,112),false,Color("217fbc91"))
	art.draw_arc(Vector2.ZERO,35.,0.,TAU,72,Color(ICE,.33),.9,true)
	art.draw_arc(Vector2.ZERO,37.,-PI*.93,-PI*.48,24,GOLD,1.35,true)
	art.draw_arc(Vector2.ZERO,37.,-PI*.25,PI*.23,24,ICE,1.35,true)
	_spark(-18,-30,3.1,PAPER)
	_spark(35,-9,2.4,ICE)
	var frame:=Transform2D(.51,Vector2.ONE*k,0.,center).translated_local(Vector2(0,-31.-(phase-.5)*5.))
	art.draw_set_transform_matrix(frame)
	for sign_ in [-1,1]:
		var tone:=GOLD if sign_<0 else ICE
		var dx:float=sign_*plan[3]
		art.draw_polygon(_points([dx-2,58,dx+2,58,dx+sign_*5,113]),[tone,tone,Color(tone,0.)])
		art.draw_polyline_colors([Vector2(dx,59),Vector2(dx+sign_*4,97)],[PAPER,Color(PAPER,0.)],.9,true)
	_shape(shape,INK,INK,3.5)
	var points:=_points(shape)
	var colors:=PackedColorArray()
	for v in points:colors.append(GOLD.lerp(ICE,clampf((v.x+14.)/27.,0.,1.)))
	art.draw_polygon(points,colors)
	points.append(points[0])
	art.draw_polyline(points,PAPER,1.1,true)
	for sign_ in [-1,1]:
		art.draw_set_transform_matrix(frame.scaled_local(Vector2(sign_,1.)))
		_shape(plan[1],Color("ad581e") if sign_<0 else Color("11659d"))
		_shape(plan[2],Color("112c4eab"))
		_shape([0,6,2,15,3,33,1,53,0,54],PAPER)
	_shape([0,10,2.2,15,1.6,22,0,25,-1.6,22,-2.2,15],INK)
	_shape([0,12,1.5,16,0,20],ICE)
	art.draw_set_transform(Vector2.ZERO)
	var size:=roundi(clampf(k*12.,11.5,15.))
	var p:=Vector2(center.x-3.,depth-size)
	art.draw_texture_rect(glow,Rect2(p-Vector2(44,size),Vector2(88,size*2)),false,Color("02102af0"))
	art.draw_string_outline(font,p+Vector2(-40,size*.35),"DUET 07",1,80,size,3,INK)
	art.draw_string(font,p+Vector2(-40,size*.35),"DUET 07",1,80,size,ICE)

func _caption() -> void:
	if not compact:
		var inset:=W*.104
		var pts:=_points([-1,minf(22.,depth*.14),W-6.,2.,W-6.-inset,depth+1.])
		rim.draw_polyline(pts,INK,4.4,true)
		rim.draw_polyline_colors(pts,[tint,PAPER,PAPER],2.1,true)
		rim.draw_line(Vector2(W-4,15),Vector2(W-4-inset*.425*(depth-14.)/depth,15.+(depth-14.)*.425),tint,3.2,true)
	rim.draw_set_transform(Vector2(0,depth))
	var trim:=W*.08
	var right:=W-trim
	var dark:=Color(INK,.98)
	rim.draw_polygon(_points([0,0,W-9,0,right,thick,0,thick]),[SHADE[pilot],dark,dark,SHADE[pilot]])
	rim.draw_line(Vector2(0,1),Vector2(W-10,1),LIGHT[pilot],1.,true)
	rim.draw_line(Vector2(0,thick-1),Vector2(right,thick-1),tint,2.,true)
	rim.draw_line(Vector2(0,thick-1),Vector2(right*(1.-phase),thick-1),PAPER,2.,true)
	var bw:=minf(W*.215,thick*1.35)
	rim.draw_texture_rect(badge,Rect2(8,thick*.496-bw*.31,bw,bw*.62),false)
	var line:String=str(PILOT[pilot])+(" × "+JET[plane] if duo else "   /   SPELL CARD")
	var size:=mini(14,roundi(thick*.247))
	var title:=roundi(thick*.445)
	rim.draw_set_transform_matrix(Transform2D(Vector2.RIGHT,Vector2(-.078,1),Vector2(bw+18.,depth)))
	rim.draw_string(font,Vector2(0.,thick*.235+size*.35),line,0,-1,size,GOLD if duo else LIGHT[pilot])
	rim.draw_string(font,Vector2(0.,thick*.656+title*.35),"双星共鸣" if duo else SPELL[pilot],0,-1,title,PAPER)
	rim.draw_set_transform(Vector2(0,depth))
	if compact and duo:rim.draw_string(font,Vector2(right-113.,thick*.656+4.),"DUET 07",2,100,12,ICE)
	for d in [0,6,12]:rim.draw_line(Vector2(W-10-d,thick*.42),Vector2(W-trim*.58-d,thick*.77),tint,1.8,true)

func _warning(g) -> bool:
	var lock=g.lock_warning
	return g.clearance.alert or g.threat>0. or g.incoming or g.inbound or (lock and lock.alive and not lock.retreat and not lock.friend)

func ready_hint(g) -> bool:
	if not g.human or g.duo.sync<100. or g.double>0. or g.health<=0. or g.phase_done:return false
	if g.map_open or g.detach>0. or g.return_t>0. or g.duo.recall or g.lock_cam or fmod(g.time,14.)>=3.:return false
	if not g.target or not g.target.alive or not g.terrain_seen or g.pos.distance_to(g.aim(g.target))>g.lock_range:return false
	if g.message_time>0. or g.duo.graze_time>0. or g.duo.window>0. or g.recovery>0. or g.sigil.active or _warning(g):return false
	if g.mission==1 and (g.ridge.pulse or g.time<6.5 or fmod(g.time,9.)<4.):return false
	return true

func prompt(ui,g) -> void:
	if not ready_hint(g):return
	var p:=Vector2(800.,900.-64.*S)
	var w:=214.*S
	var faint:=Color("01173200")
	var strong:=Color("011732c7")
	for direction in [-1.,1.]:
		var x:float=direction*w
		ui.draw_polygon(_points([800,p.y-17,800+x,p.y-17,800+x,p.y+17,800,p.y+17]),[strong,faint,faint,strong])
	ui.center(p.y+6.,("[方向键↓]" if ui.host.pad else "[X]")+"  释放双星共鸣",17,GOLD,true)
