extends "res://hud/ink.gd"
## External combat instruments. All scales and tick offsets are in the
## reference HUD's 850-high space. Camera projection stays in canvas pixels.
const K:=900./850.
const MID:=Vector2(800,450)
const X:=148.8
const Y:=436.5
const GOLD:=Color("ffd571")
const BRIGHT:=Color("caffe1")
const RISK:=Color("ff9689")
const MINT_LINE:=Color("91ffbc")
const BANK_DEGREES:=[-165,-150,-135,-120,-105,-90,-75,-60,-45,-30,-20,-10,0,10,20,30,45,60,75,90,105,120,135,150,165,180]
var _last_id:=-1
var _phase:=-1
var _speed:=0.
var _at:=0.
var acceleration:=0.
var _simple:=false
var _small:=false
var _narrow:=false
var _unit:=17.
var _edge:=85.

func _init(canvas):
	super(canvas)
	_digits.variation_transform=Transform2D(Vector2(.86,0),Vector2(0,1),Vector2.ZERO)
	_wash.gradient.offsets=PackedFloat32Array([0.,.51,1.])
	_wash.gradient.colors=PackedColorArray([Color.WHITE,Color.WHITE,Color(1,1,1,0)])

func _stroke(p:Array,tint:Color,width:float):
	if tint.a<.01:return
	# The canvas adds a one-pixel antialiasing fringe to each stroke.
	h.draw_polyline(p,Color(.01,.068,.123,.85*tint.a),width+1.17,true)
	h.draw_polyline(p,tint,maxf(.82,width-.96),true)

func _number(n:String,x:float,y:float,size:int,tint:=MINT,align:=1):
	if tint.a>.01:word(x,y,n,size,tint,align)

# The reduced display leaves the side scales and bank dial out altogether.
# Preserve the zero line, add a single nearby pitch reference and make
# terrain, sonic and load readouts conditional on their underlying data.
static func simple_mode(a)->bool:
	return "simple_ui" in a and a.simple_ui

static func power_note(g)->String:
	var cue:=state(g)
	if cue in ["LOW SPD","HIGH G"]:return cue
	var mach:float=g.speed/g.airload.sonic(g.pos.y)
	if mach>=.98:return "M  "+mach_digits(mach)
	return cue

static func vertical_note(g,agl:float)->String:
	if g.clearance.alert or agl<175.:return "AGL  %d m"%maxi(0,roundi(agl))
	if absf(g.velocity.y)<30.:return ""
	return "%+d m/s"%roundi(g.velocity.y)

static func orientation_note(g)->String:
	var a:=angles(g)
	if a.y>=55:
		var side:="" if a.y==180 else "R" if g.bank>0. else "L"
		return "ROL  "+side+str(a.y)+"°"
	if absi(a.x)>=25:return "PIT  %+d°"%a.x
	return ""

func _heading(degrees:float,boss:bool):
	# The boss health display owns the top centre, so keep the heading
	# just outside it. The same narrow index works under a live radio call.
	place(Vector2(1145. if boss else MID.x,25.*K),0.,K)
	wash(0,1,48,20,Color("011a2886"))
	var ink:=Color(MINT,.72)
	if not boss:
		for s in [-1.,1.]:
			_stroke([Vector2(s*22.,-4.),Vector2(s*26.,0.),Vector2(s*22.,4.)],ink,1.3)
			_stroke([Vector2(s*35.,0.),Vector2(s*52.,0.)],Color(MINT,.46),1.2)
	else:_number("HDG",-24.,0.,12,ink,2)
	_number("%03d"%posmod(roundi(degrees),360),0,0,18,Color(BRIGHT,.94))
	place()

func _compact_value(side:float,value:float,active:bool,tint:Color):
	var x:=side*45.
	wash(x,-2.,61.,42.,Color("011825b0") if active else Color("01182580"))
	var mark:=Color(tint,1. if active else .75)
	_stroke([Vector2(side*78.,16.),Vector2(side*12.,16.),Vector2(side*6.,10.)],mark,2.1 if active else 1.35)
	_number("SPD" if side<0. else "ALT",x-19.,-21.,13,Color(tint,.87))
	_number("km/h" if side<0. else "m",x+17.,-21.,12,Color(tint,.78))
	_number(str(roundi(value)),x,0.,24,Color(tint,1. if active else .95))

func _note(x:float,y:float,label:String,tint:Color):
	if not label:return
	wash(x,y,51,15,Color("0117268f"))
	_number(label,x,y,15,tint)

func _compact(g,boss:bool):
	var heading:=fposmod(rad_to_deg(atan2(g.front.x,-g.front.z)),360.)
	_heading(heading,boss)
	var alert_:=power_note(g)
	var warning:=alert_ in ["LOW SPD","HIGH G"]
	var height:=wave_delta(g)
	var wave:=absf(height)<112.
	var agl:float=g.pos.y-g.sky.height_at(g.pos.x,g.pos.z)
	var low:bool=g.clearance.alert or agl<175.
	var rate:=vertical_note(g,agl)
	var attitude_:=orientation_note(g)
	place(Vector2(125.,Y),0.,K)
	_compact_value(-1.,g.speed*3.6,warning,GOLD if warning else MINT)
	_note(-45.,31.,alert_,GOLD if warning else ICE)
	place(Vector2(1475.,Y),0.,K)
	if is_finite(height):_wave(height)
	var tint:=RISK if g.clearance.alert or wave else GOLD if low else MINT
	_compact_value(1.,g.pos.y,low or wave,tint)
	if rate:_note(45.,31.,rate,tint if low else GOLD if g.velocity.y<0. else ICE)
	if attitude_:
		var inverted:bool=absf(g.bank)>PI*.5
		_note(45.,50. if rate else 31.,attitude_,GOLD if inverted or absf(g.front.y)>.906 else MINT)
	place()

func _compass(g):
	var heading:=fposmod(rad_to_deg(atan2(g.front.x,-g.front.z)),360.)
	var base:=floori(heading/5.)
	var reach:=244.
	place(Vector2(800.,(22. if _small else 28.)*K),0.,K)
	wash(0,4,reach+22,31,Color("021c2840"))
	for n in range(base-11,base+12):
		var x:float=(5*n-heading)*(reach/48.)
		var d:=absf(x)
		if d<=28. or d>=reach:continue
		var major:=n%3==0
		var a:=1.-smoothstep(reach-28.,reach,d)
		_stroke([Vector2(x,-6),Vector2(x,4 if major else -1)],Color(MINT,.94*a*smoothstep(28.,37.,d)),1.64 if major else 1.12)
		if major:
			var deg:=posmod(n*5,360)
			var t:String=["N","E","S","W"][deg/90] if deg%90==0 else "%03d"%deg
			_number(t,x,15,13,Color(MINT,.95*a*smoothstep(35.,48.,d)))
	wash(0,0,37,19,Color("021a25ac"))
	for s in [-1.,1.]:
		_stroke([Vector2(s*17,-11),Vector2(s*24,-11),Vector2(s*24,10),Vector2(s*17,10)],MINT,1.45)
	_number("%03d"%posmod(roundi(heading),360),0,0,19,BRIGHT)
	path([Vector2(-5,13),Vector2(5,13),Vector2(0,19)],MINT,INK)
	place()

func sample(g):
	var dt:float=g.time-_at
	if g.get_instance_id()!=_last_id or _phase!=g.phase or dt<0. or dt>.26 or g.return_t>0. or g.detach>0.:
		acceleration=0.
	elif dt>.001:
		var observed:=clampf((g.speed-_speed)*3.6/dt,-540.,540.)
		acceleration=lerpf(acceleration,observed,1.-exp(-dt*7.))
	_last_id=g.get_instance_id()
	_phase=g.phase
	_speed=g.speed
	_at=g.time

static func state(g)->String:
	if g.speed<119. and g.expert:return "LOW SPD"
	if g.control.high>.2:return "HIGH G"
	if g.airload.brake>.16:return "BRAKE"
	if g.airload.afterburner:return "A/B"
	return ""

static func mach_digits(value:float)->String:
	return "0.99" if value<1. and value>.99 else "%.2f"%value

# The operational altitude band is clipped to the same scrolling scale as
# the major marks. Its edge stays tied to the actual wave, even at 1 m.
static func wave_delta(g)->float:
	if g.mission!=1 or not g.ridge.pulse:return INF
	var wave:Dictionary=g.ridge.pulse
	if not wave.site.alive or wave.site.offline or g.planar_length(g.pos-wave.site.pos)>=1660.:return INF
	return g.pos.y-wave.y

func _wave(delta:float):
	var a:=(delta-112.)*_unit/50.
	var b:=(delta+112.)*_unit/50.
	var low:=maxf(-_edge,a)
	var high:=minf(_edge,b)
	if low>=high:return
	h.box(-10,low,10,high-low,Color("350d20cb"))
	h.box(-2,low,2,high-low,Color("ff6759"))
	var y:=a
	while y<high:
		var start:=maxf(y,low)
		var end:=minf(y+5.,high)
		if end>start:h.bar(Vector2(-9.+start-y,start),Vector2(-9.+end-y,end),RISK,1.75)
		y+=7.
	for cut in [a,b]:
		if absf(cut)<=_edge:_stroke([Vector2(-12,cut),Vector2(1,cut)],RISK,1.85)

func _sonic(g,bottom:float):
	if g.return_t>0. or g.detach>0.:return
	var y:float=(g.speed-g.airload.sonic(g.pos.y))*3.6*_unit/50.
	if y<=-_edge+6. or y>=bottom-6.:return
	var col:=ICE if y>=0. else GOLD
	var x:=1.+5.*(1.-smoothstep(0.,14.,absf(y)))
	var a:=smoothstep(-_edge+6.,-_edge+19.,y)*(1.-smoothstep(bottom-19.,bottom-6.,y))
	path([Vector2(x-2.,y),Vector2(x+5.,y-5.),Vector2(x+5.,y+5.)],Color(col,a),Color(INK,a),1.25)
	if h.host.hud_shake and g.airload.pulse>.01:
		_stroke([Vector2(-6,8),Vector2(-1,0),Vector2(-6,-8)],Color(col,a*g.airload.pulse),2.6)

func _tape(g,s:float,value:float,rate:float,room:float,tint:Color):
	var bottom:=minf(_edge,room-6.)
	var cursor:=value/50.
	var top:=-_edge-19.
	var end:=minf(_edge+19.,room-2.)
	if end>-_edge:wash(-s*(10 if _small else 24),(top+end)*.5,33 if _small else 60,(end-top)*.5,Color("02142721") if h.host.night else Color("02142739"))
	var storm:Dictionary=g.storm_pattern.pattern
	if storm.get("kind","")=="arc":wash(s*24,0,103,86,Color(.012,.086,.153,.44*smoothstep(0.,.35,storm.age)))
	if s>0.:
		var dy:=wave_delta(g)
		if is_finite(dy):_wave(dy)
		if absf(dy)<112.:tint=RISK
	for i in range(floori(cursor)-5,floori(cursor)+6):
		var y:float=(cursor-i)*_unit
		if i<0 or absf(y)<8. or absf(y)>=_edge or y>bottom:continue
		var major:=i%2==0
		var a:=smoothstep(0.,_unit,minf(_edge+y,bottom-y))*smoothstep(8.,16.,absf(y))
		var ink:=Color(MINT,a if major else a*.85)
		_stroke([Vector2(0,y),Vector2(-s*(10 if major else 5),y)],ink,1.8 if major else 1.2)
		if major and not _small:_number(str(i*50),-s*23,y,14,ink,0 if s<0. else 2)
	var trend:=clampf(-rate*2.*_unit/50.,-_edge+4.,maxf(0.,bottom-4.))
	if absf(trend)>6.:
		var x:=-s*15.
		var dir:=signf(trend)
		var a:=smoothstep(6.,15.,absf(trend))
		var col:=Color(ICE if trend<0. else GOLD,a)
		_stroke([Vector2(x,0),Vector2(x,trend-dir*3.)],col,1.9)
		path([Vector2(x,trend+dir*2.),Vector2(x-4.,trend-dir*6.),Vector2(x+4.,trend-dir*6.)],col,Color(INK,a))
	var x:=s*44.
	wash(x,0,69,57,Color("011d2a72"))
	var frame:=[Vector2.ZERO,Vector2(s*12,-16),Vector2(s*82,-16),Vector2(s*82,16),Vector2(s*12,16)]
	path(frame,Color("00162455"))
	_stroke(frame+[Vector2.ZERO],tint,1.68)
	_number(str(roundi(value)),s*46.,0,25,tint)
	_number("SPD" if s<0. else "ALT",x-21.,-29,15,tint)
	_number("km/h" if s<0. else "m",x+17.,-29,13)
	if s<0.:_sonic(g,bottom)

func _engine(g,room:float):
	var cue:=state(g)
	_tape(g,-1.,g.speed*3.6,acceleration,room,GOLD if cue=="LOW SPD" else MINT)
	var mach:float=g.speed/g.airload.sonic(g.pos.y)
	var compact:=room<69. and cue!=""
	if room>=43. and not compact:
		wash(-44,32,51,16,Color("0316229e"))
		_number("M  "+mach_digits(mach),-44,32,15,ICE if mach>=1. else MINT)
	if not cue:return
	var y:=-49. if room<43. else 32. if compact else 54.
	wash(-44,y,55,15,Color("01192692"))
	_number(cue,-44,y,15,GOLD if cue in ["LOW SPD","HIGH G"] else ICE)
	for s in [-1.,1.]:
		if cue=="A/B":
			var x:float=-44.+24.*s
			_stroke([Vector2(x-4*s,y-4),Vector2(x,y),Vector2(x-4*s,y+4)],ICE,1.65)
		elif cue=="HIGH G" and g.airload.bend>.05:
			var bend:float=clampf(g.airload.bend,0.,1.)
			var x:float=-44.+34.*s
			_stroke([Vector2(x,y-6*bend),Vector2(x-3*s,y),Vector2(x,y+6*bend)],Color(GOLD,smoothstep(.05,.48,bend)),1.35+1.1*bend)

static func angles(g)->Vector2i:
	var p:=roundi(rad_to_deg(asin(clampf(g.front.y,-1.,1.))))
	# Positive Godot roll is a right bank, opposite the original flight basis.
	var r:=roundi(absf(rad_to_deg(g.bank)))
	if not g.expert or g.tracker.look>.15 or r<55 and absi(p)<25:return Vector2i.ZERO
	return Vector2i(p,r)

func _altitude(g):
	var v:float=g.velocity.y
	_tape(g,1.,g.pos.y,v,INF,MINT)
	var level:=absf(v)<.3
	var rate:="0" if level else "%.1f"%absf(v) if absf(v)<9.95 else str(roundi(absf(v)))
	var col:=MINT if level else GOLD if v<0. else ICE
	var dy:=0 if level else 3 if v<0. else -3
	_stroke([Vector2(10,32-dy),Vector2(15,32+dy),Vector2(20,32-dy)],col,1.9)
	wash(51,32,50,16,Color("0316229e"))
	_number(rate+" m/s",52,32,14,col)
	var a:=angles(g)
	if a==Vector2i.ZERO:return
	var side:="" if a.y==180 or a.y==0 else "R" if g.bank>0. else "L"
	_number("PIT  "+("+" if a.x>0 else "")+str(a.x)+"°",44,51,14,GOLD if absi(a.x)>65 else MINT)
	_number("ROL  "+side+str(a.y)+"°",44,69,14,GOLD if a.y>90 else MINT)

# Project world-up through the actual view. Pitch is measured in camera
# coordinates, independent of the aircraft nose or chase camera spring.
static func attitude(camera:Camera3D)->Vector3:
	var up:Vector3=camera.global_basis.inverse()*Vector3.UP
	var horiz:=Vector2(up.x,up.y).length()
	return Vector3(atan2(-up.z,horiz),atan2(up.x,up.y),smoothstep(.03,.23,horiz))

static func rung_height(pitch:float,fov:float,index:int)->float:
	return 450.*tan(pitch-deg_to_rad(5.*index))/tan(deg_to_rad(fov*.5))

static func clearance(box:Rect2,p:Vector2,pad:Vector2)->float:
	var d:Vector2=(box.get_center()-p).abs()-box.size*.5-pad
	return maxf(d.x,d.y)

func _clear(p:Vector2,pad:Vector2,gap:float)->float:
	var d:=gap
	for box:Rect2 in h.tags:
		if h.ground_ui.active and box==h.ground_ui._silhouette:continue
		d=minf(d,clearance(box,p,pad))
		if d<=0.:return 0.
	return smoothstep(0.,gap,d)

func _bank(g):
	if h.radio_bounds.has_area() or g.message_time>0. or g.health<=25. or g.verdict.cue or _small or g.mission==1 and g.ridge.pulse:return
	var bank:float=wrapf(-g.bank,-PI,PI)
	var angle:=roundi(absf(rad_to_deg(bank)))
	var lower:=smoothstep(65.,99.,angle)
	var center:=Vector2(800,159.*K)
	place(center,0.,K)
	for a:int in BANK_DEGREES:
		var strength:=.81*(lower if absi(a)>90 else 1.)
		if strength<=0.:continue
		var axis:=Vector2.UP.rotated(deg_to_rad(a))
		strength*=_clear(center+axis*80.*K,Vector2.ONE*9.*K,16.*K)
		var wide:bool=a!=0 and a%90==0
		var span:=89. if wide else 86. if a%30==0 else 81.
		var tint:=GOLD if a==180 else ICE if wide else PAPER
		_stroke([axis*76.,axis*span],Color(tint,strength),2.5 if wide else 1.35)
	var alpha:=_clear(center+Vector2.UP.rotated(bank)*80.*K,Vector2.ONE*9.*K,16.*K)
	if alpha>.01:
		place(center,bank,K)
		var tint:=Color(GOLD if angle>90 else ICE,alpha)
		h.draw_arc(Vector2.ZERO,74.,-PI*.5-.17,-PI*.5+.17,10,Color(INK,.74*alpha),3.6,true)
		h.draw_arc(Vector2.ZERO,74.,-PI*.5-.17,-PI*.5+.17,10,tint,1.6,true)
		path([Vector2(0,-74),Vector2(6,-64),Vector2(-6,-64)],tint,Color(INK,alpha),1.2)
	place()

static func ladder_enabled(g)->bool:
	return g.expert and not g.human and not g.duo.recall and g.detach<=0. and g.return_t<=0. and g.tracker.look<=.15

func _ladder(g):
	var tilt:=attitude(g.cam)
	if tilt.z<=.001:return
	var n:=roundi(rad_to_deg(tilt.x)*.2)
	var c:=cos(tilt.y)
	var s:=sin(tilt.y)
	var cloud:=smoothstep(.14,.52,g.vortices.density)
	# Keep the sky-facing chevron on an inverted pass even in clear air.
	if _simple:cloud=maxf(cloud,1.-smoothstep(-.38,0.,c))
	var detail:=smoothstep(.17,.31,absf(g.front.y)) if _simple else 1.
	var fade:=1.-smoothstep(.055,.22,g.seat.glance.length()) if g.seat.active else 1.
	place(MID,tilt.y,K)
	for i in range(n-3,n+4):
		var canvas_y:=rung_height(tilt.x,g.cam.fov,i)
		var limit:=.245 if i==0 else .174
		if absi(i)>17 or absf(canvas_y)>900.*limit:continue
		var y:=canvas_y/K
		var major:=i%2==0
		if _simple and i!=0 and (not major or absf(canvas_y)>82.8):continue
		var length:=74. if i==0 else 43. if major else 21.
		if _simple:length=39. if i==0 else 15.
		var opacity:=fade*tilt.z*(1.-smoothstep(limit-.069,limit,absf(canvas_y)/900.))*(.95 if i==0 else .74 if major else .54)
		if _simple:opacity*=.93 if i==0 else .72*detail
		for side in [-1.,1.]:
			var x:float=side*(148.4 if _simple and i==0 else 130.9)
			var mid:=Vector2(x+side*length*.5,y).rotated(tilt.y)*K
			if mid.y>70.2 and absf(mid.x)<169.6:continue
			var extent:=(length+(36. if major and (not _simple or i!=0) else 0.))*.5
			var point:=MID+Vector2(x+side*extent,y).rotated(tilt.y)*K
			var pad:=(Vector2(absf(c),absf(s))*extent+Vector2(8,8))*K
			var a:=opacity*_clear(point,pad,18.*K)
			if a<.01:continue
			var col:=Color(MINT_LINE if i==0 else Color("b5ffd6"),a)
			var end:float=x+side*length
			if i<0:
				for j in range(0,int(length),10):
					_stroke([Vector2(x+j*side,y),Vector2(x+side*minf(j+6.,length),y)],col,1.18)
			elif i==0 and cloud>0.:
				var peak:=[Vector2(x,y),Vector2(x+8.*side,y),Vector2(x+16.*side,y-cloud*7.),Vector2(x+24.*side,y),Vector2(end,y)]
				col=Color(MINT_LINE.lerp(GOLD,cloud*(1.-smoothstep(-.13,.13,c))),a)
				h.draw_polyline(peak,Color(INK,a*(.66+.24*cloud)),4.25+1.54*cloud,true)
				h.draw_polyline(peak,col,1.85+.64*cloud,true)
			else:_stroke([Vector2(x,y),Vector2(end,y)],col,1.85 if i==0 else 1.18)
			if not major or _simple and i==0:continue
			if i:_stroke([Vector2(x,y),Vector2(x,y+signi(i)*6.)],col,1.3)
			place(MID+Vector2(end+side*19.,y).rotated(tilt.y)*K,tilt.y+PI if c<0. else tilt.y,K)
			_number(str(i*5),0,0,13,col)
			place(MID,tilt.y,K)
	place()
	if not _simple:_bank(g)

func show(g):
	sample(g)
	_simple=simple_mode(h.host) and not g.map_open
	var window:=Vector2(h.get_window().size)
	var factor:=clampf(minf(window.x/1410.,window.y/850.),.58,1.74)
	_small=window.x/factor<1060. or window.y/factor<690.
	_narrow=window.x/factor<760.
	_unit=13. if _small else 17.
	_edge=_unit*5.
	if not _narrow and ladder_enabled(g):_ladder(g)
	var boss:bool=g.boss!=null and g.boss.alive and not g.boss.offline
	if _simple:
		_compact(g,boss)
		return
	if not boss:_compass(g)
	var chart=h.ground_ui._scope if g.mission==1 else h.air_chart
	var room:float=(510.-Y)/K if g.map_open or chart._zoom>0. else INF
	place(Vector2(X,Y),0.,K)
	_engine(g,room)
	place(Vector2(1600.-X,Y),0.,K)
	_altitude(g)
	place()
