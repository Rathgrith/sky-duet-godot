extends RefCounted
## The shared 1600×900 canvas scales through the viewport, including mouse
## coordinates. Keep card centres and comparison rows on that same grid.
const GOLD:=Color("ffdc93")
const SUN:=Color("fff0bf")
const MUTE:=Color("adc2d6")
const HAIR:=Color("c3e6ff38")
const WHITE:=Color("f5f8ff")
const EN:=["CLOUD INTERCEPT","SUMMIT SIEGE　/　SPRINT","SUMMIT SIEGE　/　STANDARD","SUMMIT SIEGE　/　FULL ASSAULT","SHORT SORTIE","RIDGE ASSAULT","SKY FORTRESS","BLACK CROWN","SUMMIT SIEGE","NIGHT FERRY","ECLIPSE RUN"]
const SKY:=["airspace/gold","drills/ridge","recon/mid","recon/summit","airspace/cloud","recon/east","drills/ship","drills/crown","recon/summit","airspace/bay","airspace/gold"]
const RIBBONS:=["SCORE","TIME","RANK","COMBO"]
var shades:Dictionary={}
var medals:Dictionary={}
const CRESTS=[preload("res://logbook/reimu.res"),preload("res://logbook/marisa.res")]
var backdrop_key:=""
var backdrop:Texture2D
var h
var a
var b

func _gradient(key:String,x:float,y:float,w:float,height:float,colors:Array,stops:Array,axis:=Vector2.RIGHT,origin:=Vector2.ZERO,radial:=false):
	if not shades.has(key):
		var paint:=GradientTexture2D.new()
		var ramp:=Gradient.new()
		ramp.colors=PackedColorArray(colors)
		ramp.offsets=PackedFloat32Array(stops)
		paint.gradient=ramp
		paint.width=512 if axis.x or radial else 1
		paint.height=512 if axis.y or radial else 1
		paint.fill=GradientTexture2D.FILL_RADIAL if radial else GradientTexture2D.FILL_LINEAR
		paint.fill_from=origin
		paint.fill_to=axis
		shades[key]=paint
	h.draw_texture_rect(shades[key],Rect2(x,y,w,height),false)

func _label(x:float,y:float,msg,size:int,color:=WHITE,align:=0,gap:=0.,limit:=0.,heavy:=true):
	var text:=str(msg)
	var f:Font=h.heavy if heavy else h.normal
	var width:=f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	width+=maxi(0,text.length()-1)*gap
	var scale:=minf(1.,limit/maxf(.1,width)) if limit>0. else 1.
	h.draw_set_transform(Vector2(roundf(x-width*align*.5*scale),roundf(y)),0.,Vector2(scale,1.))
	if gap==.0:h.draw_string(f,Vector2.ZERO,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)
	else:
		var dx:=0.
		for c in text:
			h.draw_string(f,Vector2(dx,0.),c,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)
			dx+=f.get_string_size(c,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x+gap
	h.draw_set_transform(Vector2.ZERO)

func _key(x:int,y:int,w:int,label:String):
	var box:=Rect2(x,y,w,27)
	h.draw_rect(box,Color("d1deff13"))
	h.draw_rect(box,Color("9fb8cfb3"),false,1.)
	_label(x+w*.5,y+19,label,15,WHITE,1,.0,w-8.)

func _header():
	var parts=SKY[b.index].split("/")
	var path="res://assets/ui/airspace/moon-bay.webp" if b.index==9 else "res://assets/ui/"+parts[0]+"/"+(("night-" if parts[0]=="recon" else "moon-") if a.night else "")+parts[1]+".webp"
	if path!=backdrop_key:
		backdrop_key=path
		# The log uses the original 16:9 sector stills. The reconnaissance
		# map has a different crop. Keep these compact WebP bytes in the pack.
		if parts[0]=="recon":
			var img:=Image.new()
			var sector:String=path.get_file().get_basename()
			if img.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://logbook/"+sector+".bin"))==OK:
				backdrop=ImageTexture.create_from_image(img)
			else:backdrop=load(path)
		else:backdrop=load(path)
	h.box(0,0,1600,900,Color("051224"))
	h.draw_texture_rect(backdrop,Rect2(352,-36 if b.index==6 else -81,1248,1248./backdrop.get_size().aspect()),false)
	_gradient("sky",0,0,1600,900,[Color("0613249f"),Color("0a19283b"),Color("0b223bfd"),Color("0c2139"),Color("020b17")],[.0,.21,.54,.68,1.],Vector2.DOWN)
	_gradient("left",0,0,1600,900,[Color("061426"),Color("061527"),Color("061427b5"),Color("06142700")],[.0,.22,.35,.86])
	_label(88,47,"FLIGHT RECORDS",15,Color("9ee6ef"),0,3.,161.)
	_label(88,100,"飞行档案",45,WHITE,0,5.)
	var width:=456 if a.pad else 415
	h.box(1341-width,47,width,50,Color("061329d4"))
	h.draw_rect(Rect2(1341-width,47,width,50),Color("e1edff59"),false,1.)
	_key(1357-width,59,45 if a.pad else 27,"LB" if a.pad else "Q")
	_key(1282 if a.pad else 1299,59,45 if a.pad else 27,"RB" if a.pad else "E")
	for i in 3:
		var x:int=b.level_x()+103*i
		if i==b.level:_gradient("level",x,52,103,40,[Color("ffda91"),Color("fff1c3")],[.0,1.],Vector2(1.,.46))
		elif Rect2(x,52,103,40).has_point(b.cursor):h.box(x,52,103,40,Color("9cddff30"))
		_label(x+51.5,77,a.RANKS[i],17,Color("0b1e36") if b.level==i else WHITE,1,2.)
	_label(1510,78,"←　返回",18,GOLD if Rect2(1390,42,137,58).has_point(b.cursor) else WHITE,2,2.)
	_label(514,210,EN[b.index],16,SUN,0,3.,700.)
	_label(514,259,b.NAMES[b.index],40,WHITE,0,3.6)

func mission_rect(i:int)->Rect2:
	var n:int=b.DISPLAY.find(i)
	return Rect2(88,195.+47.*n+(56. if n>=6 else .0),342,45.)

func _list():
	_label(94,176,"作战任务",16,MUTE,0,3.)
	_label(94,511,"演练",16,MUTE,0,3.)
	h.box(189,171,241,1,HAIR)
	h.box(150,505,280,1,HAIR)
	for i in b.IDS.size():
		var rec=b.row(b.IDS[i],b.level)
		var rect:=mission_rect(i)
		var mid:=rect.get_center().y
		var lit:bool=b.index==i
		if lit:
			_gradient("list",88,rect.position.y,342,rect.size.y,[Color("2d5875"),Color("2346675c")],[.0,1.])
			h.box(88,rect.position.y,4,rect.size.y,GOLD)
			h.draw_colored_polygon([Vector2(65,mid-5),Vector2(71,mid),Vector2(65,mid+5)],GOLD)
		elif rect.has_point(b.cursor):h.draw_rect(rect,Color("afd6fe17"))
		_label(108,mid+6,"%02d"%(1 if i==0 else 2 if i<4 else 3 if i==9 else 4 if i==10 else i-3),17,SUN if lit else Color("779ab9"),0,1.)
		_label(152,mid+7,b.NAMES[i],19,WHITE if lit else Color("d3e1f1"),0,1.,221.,true)
		_label(410,mid+8,b.value("grade",rec.grade),22,GOLD if rec.grade else Color("5a7087"),2)

func _shelf(rec):
	var x:=1499.
	for stat in [["通关",rec.wins],["出击",rec.sorties]]:
		var width:=clampf(15.*str(stat[1]).length(),30.,110.)
		_label(x,264,"%02d"%stat[1],28,WHITE,2,.0,width)
		x-=width+12.
		_label(x,259,stat[0],17,Color("d9eafa"),2,1.)
		x-=69.
	var width:=313. if b.expanded else 1011.
	var tall:=496. if b.expanded else 361.
	_gradient("rack",501,305,width,tall,[Color("08142aba"),Color("10233c5e"),Color("0b2138aa")],[.0,.7,1.],Vector2.DOWN)
	h.box(501,305,width,1,Color("b8d7f65c"))
	h.box(501,304+tall,width,1,Color("b8d7f65c"))
	for i in 4:
		if b.expanded and b.slot!=i:continue
		var rect:Rect2=b._medal(i)
		var mid:=rect.get_center()
		var start:=rect.position
		var selected:bool=b.slot==i
		var key:String=b.KEYS[i]
		var fresh:bool=b.from_result and not b.report.is_empty() and b.report.id==b.IDS[b.index] and b.report.difficulty==b.level and key in b.report.improved
		if selected:
			_gradient("gold",start.x,start.y,rect.size.x,tall,[Color("ffcb7206"),Color("facc7c18")],[.0,1.],Vector2.DOWN)
			_gradient("warm",start.x,start.y,rect.size.x,tall,[Color("ffd08629"),Color("ffd08600")],[.0,1.],Vector2(.5,.81),Vector2(.5,.08),true)
			for y in [306.,301.5+tall]:h.box(start.x,y,rect.size.x,2.5,GOLD)
			if not b.expanded:h.draw_colored_polygon([Vector2(mid.x,657),Vector2(mid.x-8,665),Vector2(mid.x+8,665)],GOLD)
		else:
			_gradient("silver",start.x,start.y,rect.size.x,tall,[Color("ccecff10"),Color("ccecff00")],[.0,1.],Vector2(.5,.82),Vector2(.5,.20),true)
			if rect.has_point(b.cursor):h.draw_rect(rect,Color("89c9ed0f"))
		h.box(rect.end.x-1,306,1,tall-2,Color("c8e4ff17"))
		var t:=clampf((a.page_time-b.changed-.08*i)/.72,.0,1.) if fresh else 1.
		var focus:float=maxf(1.,b.focus[i]) if b.expanded else b.focus[i]
		var bright:=1.+.45*sin(PI*t)
		var tint:=Color(bright,bright,bright,(.3+.7*smoothstep(.0,.92,t))*(1. if rec.wins else .5))
		var path:=key+("" if rec.wins else "_locked")
		if not medals.has(path):medals[path]=load("res://logbook/"+path+".res")
		var size:=Vector2(544.,632.)*((tall-2.)*.60/568.)*(1.+.05*focus)
		var center:=Vector2(mid.x,mid.y-(49. if b.expanded else 44.)-.018*tall*focus-16.*(1.-t))
		h.draw_texture_rect(medals[path],Rect2(center-size*.5,size),false,tint)
		var y:=692 if b.expanded else 584
		_label(mid.x,y,b.AWARDS[i],18,SUN if selected else Color("c1d4e3"),1,1.7)
		_label(mid.x,y+45,b.value(key,rec[key]),34,GOLD if selected else WHITE,1,.0,minf(rect.size.x-24.,(15.9 if key=="time" else 18.)*b.value(key,rec[key]).length()))
		if fresh:
			h.box(rect.end.x-55,316,44,23,Color("152234d1"))
			h.draw_rect(Rect2(rect.end.x-55,316,44,23),Color("ffdc937a"),false)
			_label(rect.end.x-33,332,"NEW",13,SUN,1,1.)

func _cell(i:int,run)->String:
	if not run:return "—"
	match i:
		0:return a.PLANES[run.plane]
		1:return a.PARTNERS[run.pilot]
		6:return str(run.kills)
		7:return "%d%%"%run.hp
		8:return "%d / %d"%[run.wings,run.totalWings] if run.totalWings else "—"
	return b.value(b.KEYS[i-2],run)

func _details(rec):
	var best=rec[b.KEYS[b.slot]]
	var latest=rec.last
	if b.expanded:
		_gradient("compare",814,305,698,496,[Color("12345696"),Color("0b1b30bd")],[.0,1.])
		_label(845,343,b.AWARDS[b.slot]+" · 出击对比",17,GOLD,0,.5)
		_label(1265,343,"创纪录时",17,WHITE,2,.5)
		_label(1481,343,"最近出击"+(" · 失败" if latest and not latest.win else ""),17,WHITE,2,.5)
		for i in 9:
			var y:=370.+46.9*i
			var on:bool=i==b.slot+2
			if on:h.box(845,y,636,46.9,Color("ffc97714"))
			h.box(845,y,636,1,Color("cae4ff26"))
			_label(845,y+29,["战机","搭档","最高得分","最快通关","最高评级","最大连击","个人击破","剩余耐久","僚机生还"][i],17,SUN if on else Color("c1d4e3"),0,.5)
			for j in 2:_label(1265+216*j,y+30,_cell(i,latest if j else best),19 if i<2 else 21,SUN if on else WHITE,2,.0,199.)
	elif best or latest:
		var run=best if best else latest
		h.draw_texture_rect(CRESTS[run.pilot],Rect2(520,696,134,83),false)
		_label(696,724,b.AWARDS[b.slot]+"　/　"+RIBBONS[b.slot] if best else "最近出击 · 未通关",16,GOLD,0,1.4)
		_label(696,763,_cell(0,run)+"　×　"+_cell(1,run),22,WHITE,0,.7,448.)
		for i in 3:
			_label(1269+111*i,726,["个人击破","剩余耐久","僚机生还"][i],16,Color("c1d4e3"),2,1.)
			_label(1269+111*i,761,_cell(6+i,run),25,WHITE,2,.0,97.)
	else:
		h.draw_texture_rect(preload("res://logbook/badge.res"),Rect2(520,712,58,50),false)
		_label(598,730,"尚未出击",20,Color("d5e7fb"))
		_label(598,761,"在"+a.RANKS[b.level]+"难度通关，获得本项的四枚勋章。",18,MUTE,0,.0,.0,false)

func _footer():
	h.box(88,819,1424,1,HAIR)
	for i in 4:
		var x:int=[88,206,340,505][i]
		var w:int=40 if a.pad else [40,57,58,44][i]
		var msg:String=["任务","勋章","收起" if b.expanded else "查看详情","返回"][i]
		var hover:=i>1 and Rect2(x,835,130,50).has_point(b.cursor)
		_key(x,846,w,["↕","↔","A","B"][i] if a.pad else ["↑ ↓","← →","Enter","Esc"][i])
		_label(x+w+9,866,msg,16,GOLD if hover else Color("c9ddef"),0,.5)
	_label(1511,865,"保存在本机" if b.saved else "存储不可用 · 仅本次游戏保留",16,MUTE,2,3.)

func render(hud,app,book):
	h=hud
	a=app
	b=book
	var rec=b.row(b.IDS[b.index],b.level)
	_header()
	_list()
	_shelf(rec)
	_details(rec)
	_footer()
	h=null
	a=null
	b=null
