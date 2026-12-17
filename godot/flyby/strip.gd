extends "res://hud/ink.gd"
const NAMES:=["SU-35  FLANKER-E","F/A-18F  SUPER HORNET","F-14  TOMCAT","RAFALE"]
var band:GradientTexture2D

func show(g):
	var view=g.pass_cam
	var a:=smoothstep(0.,.17,view.age)*smoothstep(0.,.24,view.DURATION-view.age)
	if a<.001:return
	if not band:
		band=GradientTexture2D.new()
		band.width=1
		band.height=180
		band.fill_to=Vector2.DOWN
		var ramp:=Gradient.new()
		ramp.offsets=PackedFloat32Array([0.,.56,1.])
		ramp.colors=PackedColorArray([Color("06162400"),Color("0616247c"),Color("061624c9")])
		band.gradient=ramp
	var paper:=Color("f6fbff",a)
	var silver:=Color("d6e6ed",a)
	var ice:=Color("99efe8",a)
	var tint:=Color("ffdc91" if g.host.pilot else "ffb1ca",a)
	var pad:bool=g.host.pad
	var ink:=Color("061624",.79*a)
	h.draw_texture_rect(band,Rect2(0,715,1600,185),false,Color(1,1,1,a))
	place(Vector2(40,837),0.,1.2)
	path([Vector2(0,-8),Vector2(9,-17),Vector2(18,-8),Vector2(11,-10),Vector2(9,-6),Vector2(7,-10)],ice,ink,1.2)
	word(26,-11,"DUET 07",14,ice)
	line([Vector2(98,-6),Vector2(102,-16)],silver)
	word(112,-11,"MARISA" if g.host.pilot else "REIMU",14,tint)
	word(0,14,NAMES[g.host.plane],21,paper)
	place(Vector2(800,837),0.,1.2)
	word(0,-11,"FLYBY",13,silver,1)
	var x:float=-77.+154.*view.age/view.DURATION
	var at:float=-77.+154.*view.CROSS/view.DURATION
	line([Vector2(-77,13),Vector2(77,13)],Color(silver,.6*a))
	line([Vector2(-77,13),Vector2(x,13)],ice,1.7)
	line([Vector2(at,8),Vector2(at,18)],paper,1.2)
	path([Vector2(x-4,13),Vector2(x,9),Vector2(x+4,13),Vector2(x,17)],ice,ink,1.1)
	place(Vector2(1560,837),0.,1.2)
	var wet:bool=view.water!=null and g.pos.y-view.water<175. and g.pos.y>=view.water
	var alt:float=g.pos.y-view.water if wet else g.pos.y
	word(-177,-11,str(roundi(g.speed*3.6)),22,paper,2)
	word(-135,-9,"km/h",14,silver,2)
	line([Vector2(-122,-18),Vector2(-122,-3)],silver)
	if wet:h.txt(-80,-4,"离水",14,ice,true,2)
	else:word(-80,-9,"ALT",14,silver,2)
	word(-17,-11,"%.1f"%alt if wet and alt<36. else str(roundi(alt)),22,paper,2)
	word(0,-9,"m",14,silver,2)
	var gap:=130 if pad and g.mission!=2 else 86 if pad else 78
	word(-gap-36,15,"LS" if pad else "K",14,ice,2)
	h.txt(-gap,20,"摄影",14,paper,true,2)
	word(-36,15,"View + RS" if pad and g.mission!=2 else "RS" if pad else "8",14,ice,2)
	h.txt(0,20,"退出",14,paper,true,2)
	place()
