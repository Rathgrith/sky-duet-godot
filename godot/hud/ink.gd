extends RefCounted
# Common HUD drawing primitives. UI coordinates are in the 1600 x 900 canvas.
const INK:=Color("041827")
const ICE:=Color("86efff")
const CYAN:=Color("8dfbff")
const PAPER:=Color("f5fdff")
const MINT:=Color("94ffc0")
const FAINT:=Color("bdd8ed")
const DIM:=Color("b0cada")
const AMBER:=Color("ffda76")
const RED:=Color("ff716d")
const SCALE:=1.06
var h
var _wash:GradientTexture2D
var _digits:FontVariation

func _init(canvas):
	h=canvas
	_digits=FontVariation.new()
	_digits.base_font=h.BASE
	_digits.variation_opentype={0x77676874:770}
	_digits.variation_transform=Transform2D(Vector2(.91,0),Vector2(0,1),Vector2.ZERO)
	_digits.spacing_glyph=-1
	_wash=GradientTexture2D.new()
	_wash.width=256
	_wash.height=128
	_wash.fill=GradientTexture2D.FILL_RADIAL
	_wash.fill_from=Vector2(.5,.5)
	_wash.fill_to=Vector2(1.,.5)
	var ramp:=Gradient.new()
	ramp.offsets=PackedFloat32Array([0.,.32,.72,1.])
	ramp.colors=PackedColorArray([Color.WHITE,Color.WHITE,Color(1,1,1,.34),Color(1.,1.,1.,0.)])
	_wash.gradient=ramp

func place(point:=Vector2.ZERO,angle:=0.,size:=1.) -> void:
	h.draw_set_transform(point,angle,Vector2.ONE*size)

func wash(x:float,y:float,rx:float,ry:float,color:Color) -> void:
	h.draw_texture_rect(_wash,Rect2(x-rx,y-ry,rx*2.,ry*2.),false,color)

func line(points:Array,color:Color,width:=1.,outline:=false) -> void:
	if outline: h.draw_polyline(points,Color("001429cb"),width+2.1,true)
	h.draw_polyline(points,color,width,true)

func path(points:Array,fill:Color,edge:=Color.TRANSPARENT,width:=1.) -> void:
	h.draw_colored_polygon(points,fill)
	if edge.a>0.: line(points+[points[0]],edge,width)

func word(x:float,y:float,msg:String,size:int,color:=PAPER,align:=0,limit:=0.,outline:=true) -> void:
	var f:Font=_digits
	var width:=f.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	if limit>0. and width>limit:
		size=maxi(9,floori(size*limit/width))
		width=f.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var pos:=Vector2(x-align*.5*width,y+size*.353)
	if outline:
		h.draw_string_outline(f,pos,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size,3,Color("011226df")*Color(1,1,1,color.a))
	h.draw_string(f,pos,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

static func clock(t:float) -> String:
	return "%.1fs"%(ceilf(maxf(0.,t)*10.)*.1)

static func distance(m:float) -> String:
	return "%d m"%roundi(m) if m<1000. else "%.2f km"%(m*.001)

static func bearing(g,direction:Vector3) -> String:
	var basis:Basis=g.rider.attitude if g.human else g.hero.basis if not g.duo.recall else g.duo.recall.b
	var v:=basis.orthonormalized().transposed()*direction.normalized()
	var name_:=("右" if v.x>0. else "左") if absf(v.x)>=.24 else ""
	if absf(v.z)>=.24: name_+="后" if v.z>0. else "前"
	if absf(v.y)>=.16: name_+="上" if v.y>0. else "下"
	return ("正" if name_.length()==1 else "")+name_+"方" if name_ else "近身"
