extends RefCounted
## 1600 × 900 canvas. The strip slides at the two ends of the edit, while
## its three progress rails and the ace card follow the actual lens changes.
const CREST:=preload("res://cinema/crest.res")
const BRUSH:=preload("res://assets/ui/brush.ttf")
const PAPER:=Color("fffcf1")
const GOLD:=Color("efc270")
const MUTED:=Color("b6c9de")
const CUES:={
	"relay":[0,"AWACS SKYLINE","苍穹","四つの結界が進路を塞いでいる。突破せよ！",Color("89f5ff"),Color("08384e")],
	"shadow":[1,"FALCON 01","隼一","雲の上に……空中要塞だ！",Color("89f8cf"),Color("055242")],
	"shrine":[2,"FALCON 02","隼二","さっきの連中、みんなあの腹から出てきたのか！",Color("aeffca"),Color("144451")],
	"fortress":[0,"AWACS","苍穹","目標変更。要塞の防御装置を四つ、破壊せよ。",Color("89f5ff"),Color("08384e")],
	"coreOrder":[0,"AWACS","苍穹","目標は要塞中央のコアだ。直接攻撃できるぞ！",Color("89f5ff"),Color("08384e")],
	"two":[3,"BLACK CROWN 01","黑冠一号","ブラッククラウン、ワン。誰の空を飛んでる？",Color("ff8b7e"),Color("640e21")]
}

# Radio envelope sampled from the local Japanese takes at 40 Hz.
# Adjacent 25 ms windows travel through the caption at playback speed.
const WAVES:={
	"shadow":[0,4,6,11,11,13,15,15,12,12,13,13,11,12,12,13,13,11,9,9,10,10,10,8,5,1,0,0,0,0,0,0,0,0,0,3,6,15,15,13,4,2,8,8,15,15,13,14,13,15,15,15,11,5,2,2,6,10,8,9,4,2,6,3,1,1,0,0,0],
	"shrine":[0,1,3,5,13,15,13,1,0,0,2,3,12,13,14,15,15,15,9,9,15,13,13,10,7,1,7,15,11,12,15,13,11,10,8,2,0,0,0,0,0,0,0,0,0,0,6,12,14,13,15,15,14,14,14,15,15,13,12,11,10,10,13,10,4,7,7,8,11,8,15,10,3,4,9,13,6,13,13,9,2,7,13,10,2,7,12,4,1,3,3,0,8,12,8,10,8,4,1,4,3,4,1,0,0,0],
	"fortress":[0,0,5,7,8,7,6,3,5,4,5,6,5,7,8,7,7,7,5,5,7,7,7,6,6,5,2,4,4,8,7,6,6,6,5,3,1,1,1,0,0,0,0,0,0,1,6,8,8,7,7,7,5,4,4,8,7,7,7,7,6,7,7,7,7,3,6,8,8,8,7,7,7,5,7,7,7,5,3,4,7,7,7,7,6,2,6,7,7,7,7,7,7,6,6,7,6,6,2,1,0,1,3,3,5,6,6,5,2,1,0,0,0,0,0,0,0,1,2,7,8,8,5,7,8,8,7,7,6,3,3,3,4,7,6,6,6,4,3,1,1,0,0,0],
	"coreOrder":[0,1,6,12,10,5,1,3,3,5,6,5,10,15,15,15,15,15,13,14,12,12,12,11,12,13,13,14,13,6,3,3,9,12,13,13,7,2,0,5,10,8,13,13,12,13,15,12,12,9,9,6,7,7,7,4,1,2,2,5,11,10,9,7,1,5,3,2,1,0,0,0,0,0,0,0,0,0,6,8,12,7,1,4,6,4,4,12,14,7,1,1,3,3,0,1,3,11,15,15,15,13,6,13,13,8,3,2,4,10,3,13,15,9,1,2,9,11,8,13,9,5,2,6,5,2,1,0,0,0,0],
	"two":[0,1,3,4,14,15,11,14,15,15,11,1,0,0,0,7,5,2,0,0,8,10,14,11,15,13,12,12,11,9,7,4,3,1,0,0,0,0,0,0,0,0,0,0,8,13,12,9,4,3,2,1,0,0,0,0,0,0,0,0,0,2,5,15,15,15,11,15,15,11,11,12,10,6,6,6,6,6,13,10,13,15,15,15,12,12,10,2,1,4,7,9,9,9,9,5,6,12,10,5,6,4,2,0,0,0,0],
}

var flank:=_fade(Color("030914e0"),Color("06162600"),false)
var shade:=_fade(Color("03070c8a"),Color("03070c00"),true)
var shade_up:=_fade(Color("03070c00"),Color("03070c8a"),true)
var leftline:=_fade(Color("ffffff00"),Color("ffffffff"),false)
var goldline:=_fade(Color("ffffffff"),Color("ffffff00"),false)
var talk:=_fade(Color("ffffff99"),Color("ffffff00"),false)
var title:=FontVariation.new()
var code:=FontVariation.new()

func _init():
	title.base_font=BRUSH
	title.spacing_glyph=3
	code.base_font=preload("res://assets/ui/CJK.ttf")
	code.spacing_glyph=2
	code.variation_opentype={0x77676874:820}

func _fade(a:Color,b:Color,vertical:bool)->GradientTexture2D:
	var tex:=GradientTexture2D.new()
	tex.gradient=Gradient.new()
	tex.gradient.colors=PackedColorArray([a,b])
	tex.width=1 if vertical else 512
	tex.height=64 if vertical else 1
	tex.fill_to=Vector2.DOWN if vertical else Vector2.RIGHT
	return tex

func _badge(ui,center:Vector2,tint:Color,crown:bool,u:float,barrier:bool):
	ui.draw_circle(center,29.,Color("1a1220"))
	ui.draw_arc(center,29.,0.,TAU,64,Color(tint,.55),1.,true)
	for i in 4:
		var a:=u*(-.54 if barrier else .54)+i*PI*.5
		ui.draw_arc(center,32.,a+.05,a+1.23,22,tint,1.65,true)
		ui.draw_arc(center,32.,a-.18,a-.08,5,PAPER,1.5,true)
	if barrier:
		for i in 4:
			var n:=Vector2.from_angle(u*.17+i*PI*.5)
			var d:=n.orthogonal()
			var c:=center+n*19.
			ui.bar(center+n*16.,center+d*16.,tint,1.3)
			ui.draw_colored_polygon([c+n*8.,c+d*6.,c-n*8.,c-d*6.],tint)
			ui.bar(c+d*8.,center+n*8.+d*19.,tint,1.3)
		ui.draw_colored_polygon([center+Vector2.UP*7.,center+Vector2.RIGHT*7.,center+Vector2.DOWN*7.,center+Vector2.LEFT*7.],PAPER)
	elif crown:
		ui.draw_colored_polygon([center+Vector2(-22,-12),center+Vector2(-8,-4),center+Vector2(0,-20),center+Vector2(8,-4),center+Vector2(22,-12),center+Vector2(14,10),center+Vector2(-14,10)],tint)
		ui.draw_colored_polygon([center+Vector2(0,-9),center+Vector2(5,0),center+Vector2(0,7),center+Vector2(-5,0)],Color("a11d25"))
		ui.bar(center+Vector2(-14,15),center+Vector2(14,15),tint,3.)
	else:
		for k in [-1,1]:
			var span=k*(23.+3.4*u)
			ui.draw_colored_polygon([center+Vector2(k*4,-3),center+Vector2(span,-12),center+Vector2(k*17,-2),center+Vector2(k*6,3)],tint)
			ui.draw_colored_polygon([center+Vector2(k*6,7),center+Vector2(k*17,2),center+Vector2(k*9,12),center+Vector2(k*4,15)],tint)
			ui.bar(center+Vector2(k*7,-8),center+Vector2(k*16,-18),tint,1.6)
		ui.draw_colored_polygon([center+Vector2(0,-19),center+Vector2(4,-7),center+Vector2(0,21),center+Vector2(-4,-7)],PAPER)
		for i in 3:
			var p:=center+Vector2(0,-18+i*5)
			ui.draw_polyline([p+Vector2(-4-i*2,4),p,p+Vector2(4+i*2,4)],PAPER,1.6,true)

func _plate(ui,u:float,quiet:bool):
	var enter:=smoothstep(.41,.48,u)
	var exit:=smoothstep(.73,.813,u)
	var alpha:=enter*(1.-exit)
	if alpha<=0.: return
	var shift:=0. if quiet else 251.*(.154*(1.-enter)+.147*exit)
	var point:=Vector2(296.-shift,381.6)
	var motion:=0. if quiet else .72*(u-.59)
	var ink:=Color("fff1c3")
	ui.draw_texture_rect(flank,Rect2(0,0,696,900),false,Color(Color.WHITE,alpha))
	for i in 4:
		var a:=motion+i*PI*.5
		ui.draw_arc(point,141.,a+.076,a+1.49,48,Color(GOLD,.71*alpha),1.38,true)
		ui.draw_arc(point,148.,a+.39,a+1.17,32,Color(ink,.46*alpha),1.6,true)
		var d:=Vector2.from_angle(a)
		var n:=d.orthogonal()
		ui.draw_colored_polygon([point+d*151,point+d*141+n*4,point+d*131,point+d*141-n*4],Color(GOLD,alpha))
		for j in 13:
			d=Vector2.from_angle(a+(j+1)*PI/28.)
			ui.bar(point+d*138,point+d*(128 if j==6 else 134),Color(ink,alpha if j==6 else alpha*.56),1.7)
	ui.draw_circle(point,91.,Color(Color("0b1022"),alpha))
	ui.draw_texture_rect(CREST,Rect2(point-Vector2.ONE*125.5,Vector2.ONE*251.),false,Color(Color.WHITE,alpha))
	var text:=smoothstep(.439,.507,u)
	if not text: return
	var p:=point+Vector2(0,190.+(0. if quiet else 13.*(1.-text)))
	var k:=alpha*text
	ui.draw_string_outline(code,p-Vector2(190,0),"BLACK CROWN 01",1,380,30,5,Color(Color("050811"),k*.86))
	ui.draw_string(code,p-Vector2(190,0),"BLACK CROWN 01",1,380,30,Color(ink,k))
	ui.draw_string(code,p+Vector2(-80,33),"Su-57",1,160,18,Color(GOLD,k))
	for side in [-1,1]:
		var q:=p+Vector2(48*side,26)
		ui.draw_colored_polygon([q+Vector2(-5,0),q+Vector2(0,-5),q+Vector2(5,0),q+Vector2(0,5)],Color(Color("ff4638"),k))
		var start:float=7. if side>0 else -7.-112.*text
		ui.draw_texture_rect(goldline if side>0 else leftline,Rect2(q+Vector2(start,-1),Vector2(112*text,1.5)),false,Color(GOLD,k))

func _caption(ui,g,key:String,y:float,t:float):
	if not key in CUES or not key in g.sound.lines: return
	var cue=CUES[key]
	var line=g.sound.lines[key]
	var tint:Color=cue[4]
	var room=maxf(515.,maxf(ui.heavy.get_string_size(line[1],0,-1,30).x,ui.normal.get_string_size(cue[3],0,-1,20).x))
	var x:float=800.-(room+395.)*.5
	ui.draw_texture_rect(talk,Rect2(x, y-49,425,98),false,cue[5])
	var poly:=PackedVector2Array([Vector2(x-10,y+49),Vector2(x+10,y-49),Vector2(x+120,y-49),Vector2(x+100,y+49)])
	var tile:=Vector2(cue[0]%2,int(cue[0]/2))*.5
	var uv:=PackedVector2Array([tile+Vector2(0,.45),tile+Vector2(.08,.04),tile+Vector2(.5,.04),tile+Vector2(.42,.45)])
	ui.draw_polygon(poly,PackedColorArray([Color.WHITE]),uv,ui.FACES)
	ui.bar(poly[0],poly[1],tint,2.)
	ui.bar(poly[2],poly[3],tint,1.)
	for j in 24:
		var dx=x+10.-j*.82
		ui.box(dx,y-49+j*4,110,.8,Color("05102544"))
	ui.txt(x+136,y-4,cue[1],23,tint,true)
	ui.txt(x+136,y+29,cue[2],19,Color("ffc3a8") if key=="two" else MUTED,true)
	var wave_x=x+149+ui.heavy.get_string_size(cue[2],0,-1,19).x
	var playhead:float=line[3]-g.sound.talk_time if g.sound.current==key else t
	var bins=WAVES.get(key,[])
	for i in 12:
		var sample_index:=floori(playhead*40.)+i-11
		var h=2.+(bins[sample_index] if sample_index>=0 and sample_index<bins.size() else 0.)
		if key=="relay" and g.sound.current==key:h+=15.*g.sound.signal_bin(i)
		ui.box(wave_x+i*4,y+22-h*.5,2,h,tint)
	ui.box(x+358,y-26,1,52,Color(tint,.4))
	ui.txt(x+384,y-4,line[1],30,PAPER,true)
	ui.txt(x+384,y+33,cue[3],20,MUTED)

func draw(ui,g,key:String):
	var crown:bool=g.phase==7
	var barrier:bool=g.phase==3
	var tint:=GOLD if crown else Color("ff6f7f") if barrier else Color("ffd080")
	var t:=maxf(g.cut_duration-g.cut_left,0.)
	var u:=clampf(t/g.cut_duration,0.,1.)
	var enter:=smoothstep(0.,.26,t)
	var open:=enter*smoothstep(0.,.28,g.cut_left)
	var edge:=98.*open
	var top:=edge-49.
	var x:=72.-(0. if not g.host.hud_shake else 22.*(1.-enter))
	if crown: _plate(ui,u,not g.host.hud_shake)
	if open<1.: ui.box(0,0,1600,900,Color(Color.BLACK,.57*(1.-open)))
	if open<.001: return
	ui.box(0,0,1600,edge,Color("060b14"))
	ui.box(0,900-edge,1600,edge,Color("060b14"))
	ui.draw_texture_rect(shade,Rect2(0,edge,1600,36.*open),false)
	ui.draw_texture_rect(shade_up,Rect2(0,900-edge-36.*open,1600,36.*open),false)
	ui.draw_texture_rect(goldline,Rect2(0,edge-1.25,704,1.25),false,Color(tint,.71*open))
	ui.box(0,900-edge,1600,1,Color("ced5eb34"))
	_badge(ui,Vector2(x+33.,top),tint,crown,u,barrier)
	ui.box(x+85,top-25,1,52,Color(tint,.33))
	var label:="ACE SQUADRON" if crown else "SKY BARRIER" if barrier else "AIRBORNE FORTRESS"
	ui.draw_string(code,Vector2(x+107,top-13),label,0,-1,14,tint)
	ui.draw_texture_rect(goldline,Rect2(x+121+code.get_string_size(label,0,-1,14).x,top-18,64,1),false,tint)
	ui.draw_string(title,Vector2(x+104,top+32),"黑冠中队" if crown else "突破封锁" if barrier else "空中堡垒",0,-1,42,PAPER)
	var cuts:=[0.,.275,.41,1.] if crown else [0.,1./3.,1.] if barrier else [0.,.25,.50,1.]
	for i in cuts.size()-1:
		var a=1155+cuts[i]*191
		var span=(cuts[i+1]-cuts[i])*191.-3.
		ui.box(a,top-1,span,2,Color("cddaf434"))
		ui.box(a,top-1,span*clampf((u-cuts[i])/(cuts[i+1]-cuts[i]),0.,1.),2,tint)
	if g.host.pad:
		ui.draw_circle(Vector2(1422,top),14,Color("99fac6"))
		ui.txt(1422,top+6,"A",16,Color("081325"),true,1)
	else:
		ui.draw_rect(Rect2(1373,top-14,65,29),Color("d9efff98"),false,1.1,true)
		ui.txt(1405,top+6,"Enter",16,PAPER,true,1)
	ui.txt(1453,top+6,"跳过",17,Color("d9e5f1"),true)
	_caption(ui,g,key,900.-top,t)
