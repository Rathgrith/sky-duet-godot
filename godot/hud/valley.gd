extends "res://hud/ink.gd"
## All projected coordinates use the same radial magnification as the chart.
const Escort=preload("res://hud/escort.gd")
const LETTERS:="WEMS"
const TOWERS:=["TOWER W","TOWER E","TOWER M","SUMMIT"]
const DEPOT:=Color("d9b5ff")
const SHIP:=Color("ff7898")
const GUN:=Color("ff9770")
var _airborne:=false
var _fac:=Vector3.FORWARD
var _side:=Vector3.RIGHT
var _pos:=Vector3.ZERO
var _range:=0.
var _r:=0.
var _center:=Vector2.ZERO
var _campaign:=-1

static func live(u) -> bool:
	return u and u.alive and not u.offline and not u.retreat

static func name_of(u,small:=false) -> String:
	var s:String=u.name_
	if s=="SAM 追踪塔": return "SAM"
	if s=="重炮台": return "FLAK"
	if s=="AA 光弹塔": return "AA GUN"
	if not small: return s
	if u.kind=="CORE": return TOWERS[u.site]
	return s.replace("SCRAMBLE ","SCR ").replace("AA TRUCK ","AA ").replace("ARTILLERY ","ARTY ").replace("FRIGATE ","FF ").replace("CRUISER ","CG ")

static func tint(u) -> Color:
	if u.friend: return ICE
	if u.kind=="CORE": return AMBER
	if u.kind=="HANGAR": return DEPOT
	if u.kind=="RELAY": return ICE
	if u.kind=="CRUISER": return SHIP
	if u.depot or u.owner_ or u.air: return MINT
	return GUN

static func same(a,b) -> bool:
	return a and b and (a==b or a.owner_==b or b.owner_==a or a.owner_ and a.owner_==b.owner_)

static func radius(u,selected) -> float:
	if u.air or u.kind in ["CORE","RELAY"] or same(u,selected): return 16000.
	if u.kind=="HANGAR": return 4100.
	if u.kind=="CRUISER": return 3000.
	if u.depot: return 1350.
	if u.owner_: return 1750. if u.owner_.kind=="CORE" else 1100.
	return 1650.

const GREEN:=Color("8cffb1")
const CYAN_MAP:=Color("72f2ff")
const PALE:=Color("abdbcd")
const BLACK:=Color("031816")
const GOLD:=Color("ffd070")
const PEACH:=Color("ffae84")
const ALERT:=Color("ff5566")
const SPOTS:=[Vector2.UP,Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2(1,-1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1)]
var _tx_alpha:=1.
var _selected
var _assigned
var _s:=1.
var _wide:=false
var _open:=0.
var _zoom:=0.
var _held:=false
var _stamp:=-1.
var _page_stamp:=-1.
var _panel_transform:=Transform2D.IDENTITY
var _spin:=0.
var _route:=[]
var _trails:={}
var _last:=-INF
var _phase:=-1

class Mark:
	var unit
	var anchor:Vector2
	var p:Vector2
	var ink:Color
	var heading:=INF
	var angle:=0.
	var gap:=0.
	var title:=""
	var code:=""
	var kind:=""
	var tx:=false
	var selected:=false
	var linked:=false
	var far:=false
	var priority:=0
	var index:=0
var _marks:Array[Mark]=[]
var _index:={}

# Godot accounts for the antialiased fringe outside a stroke. On a
# 1600-unit canvas that fringe otherwise closes small diamonds and ticks.
func line(points:Array,color:Color,width:=1.,outline:=false) -> void:
	if outline:h.draw_polyline(points,Color("001429cb"),maxf(.2,width+1.),true)
	h.draw_polyline(points,color,maxf(.51,width-.74),true)

func _bar(a:Vector2,b:Vector2,col:Color,width:=1.) -> void:
	h.draw_line(a,b,col,maxf(.54,width-.67),true)

func _arc(p:Vector2,r:float,a:float,b:float,n:int,col:Color,w:float,aa:bool) -> void:
	h.draw_arc(p,r,a,b,n,col,maxf(.55,w-.73),aa)

func _project(world:Vector3) -> Vector2:
	var d:=world-_pos
	var xy:=Vector2(d.dot(_side),-d.dot(_fac))
	var q:=minf(1.,xy.length()/_range)
	return _center+xy.normalized()*(_r-9.)*(.6*sqrt(q)+.4*q)

func _add(u,p:Vector3,v:Vector3,kind:String,col:Color,title:String,gap:float,priority:int) -> Mark:
	var d:=p-_pos
	var far:=d.x*d.x+d.z*d.z>_range*_range
	if far and u!=_selected and u!=_assigned and kind not in ["partner","danger","escort"]:return null
	var a:=Mark.new()
	a.unit=u
	a.selected=u!=null and u==_selected
	a.anchor=_project(p)
	a.p=a.anchor
	a.angle=(a.p-_center).angle()
	a.far=far
	a.kind=kind
	a.ink=col
	a.gap=(10.5 if a.selected else gap)*_s
	a.title=title
	a.priority=6 if a.selected else priority
	if v.x*v.x+v.z*v.z>4.:a.heading=atan2(v.x,-v.z)-_spin
	a.index=_marks.size()
	_marks.append(a)
	if u!=null:_index[u]=a
	return a

func _enlist(g,u,local_only:Dictionary) -> void:
	if not live(u):return
	var special:bool=u==_selected or u==_assigned
	var linked:bool=not _airborne and (u.owner_ or u.kind in ["CORE","RELAY"]) and same(u,_selected)
	var title:String=name_of(u,true).replace("BLACK CROWN","CROWN")
	var col:=GOLD if linked or u==_selected and g.lock>=1. else GREEN
	var a:Mark
	if u.air:
		if u.kind in ["CROWN","GUARD"]:
			a=_add(u,u.pos,u.vel,"ace",GOLD if u==_selected and g.lock>=1. else Color("ffcd77") if u.kind=="CROWN" else Color("edc3ff"),title,6.2,3)
		elif u.kind=="INTERCEPTOR" or u.aux:
			a=_add(u,u.pos,u.vel,"hostile",Color("ffa492") if u.kind=="INTERCEPTOR" else ALERT,title,4.8,2 if u.kind=="INTERCEPTOR" else 0)
		else:a=_add(u,u.pos,u.vel,"goal",col,title,4.8,2)
	elif _airborne:
		if u.deck_id>=0:
			a=_add(u,u.pos,u.vel,"ciws" if "CIWS" in title else "aa",Color("d7a3ff") if "CIWS" in title else CYAN_MAP,title,4.2,0)
		elif u==g.boss:a=_add(u,u.pos,u.vel,"boss",col,"CORE",6.2,3)
		else:a=_add(u,u.pos,u.vel,"goal",col,title,4.8,2)
	elif u.kind=="CORE":
		a=_add(u,u.pos,u.vel,"tower",col,title,7.5 if _wide else 6.2,4 if linked else 3)
		if a and _wide:a.code=LETTERS[u.site]
	elif u.kind=="RELAY":
		a=_add(u,u.pos,u.vel,"relay",GOLD if linked else PEACH,title if linked else "",5.6,2)
	elif u.kind=="HANGAR":
		if not special and not _wide and g.planar_length(u.pos-_pos)>=4100.:return
		a=_add(u,u.pos,u.vel,"depot",DEPOT,title if special else "",5.5,0)
	elif u.owner_:
		if not special and not linked and h.host.assault!=2:
			if _wide or g.planar_length(u.pos-_pos)>=radius(u,_selected):return
		a=_add(u,u.pos,u.vel,"post",GOLD if linked else Color("ff8c69"),title if special else "",3.1+((.6 if linked else .1) if _wide else 0.),2 if linked else 0)
	else:
		if not special and not local_only.has(u):return
		if u.depot:a=_add(u,u.pos,u.vel,"car",Color("ff8c69"),title if special else "",3.1,0)
		elif u.sail:a=_add(u,u.pos,u.vel,"ship",SHIP,title if special else "",6.3,0)
		else:a=_add(u,u.pos,u.vel,"gun",GUN,title if special else "",3.7,0)
	if a:a.linked=linked

# Near the aircraft, give each family its own quota; a dense depot must not
# push all the patrol boats and static emplacements out of the chart.
func _near(g) -> Dictionary:
	var result:={}
	var sets:=[[],[],[]]
	var budgets:=[6,4,5]
	for u in g.enemies:
		if not live(u) or u.air or u.owner_ or u==_selected or u==_assigned or u.kind in ["CORE","RELAY","HANGAR"]:continue
		var kind:=0 if u.depot else 1 if u.sail else 2
		var v:Vector3=u.pos-_pos
		if v.x*v.x+v.z*v.z>=radius(u,_selected)**2:continue
		var d:=v.length_squared()
		var list:Array=sets[kind]
		var n:=list.size()
		while n and list[n-1][0]>d:n-=1
		if n<budgets[kind]:
			list.insert(n,[d,u])
			if list.size()>budgets[kind]:list.pop_back()
	for list in sets:
		for t in list:result[t[1]]=true
	return result

func _collect(g) -> void:
	_marks.clear()
	_index.clear()
	var small:Dictionary=_near(g) if not _airborne and not _wide else {}
	for u in g.friends:
		if live(u) and u.kind=="FALCON":_add(u,u.pos,u.vel,"wing",CYAN_MAP,u.name_,4.5,1)
	for u in g.enemies:_enlist(g,u,small)
	if Escort.active(g):
		var lead=g.recon
		_add(lead,lead.pos,lead.vel,"escort",Escort.tint(g),lead.name_,7.,4)
	if g.human and g.detach<=0. and g.return_t<=0.:
		_add(g.hero,g.hero.position,g.jet_ai.vel,"partner",CYAN_MAP,"DUET 07",7.,4)
	for pos in g.incoming:
		_add(null,pos,Vector3.ZERO,"danger",ALERT if pos.distance_to(_pos)<1100. else Color("ff9761"),"",4.8,0)
	var call:String=Escort.sender(h.host.audio).get("call","")
	if call:
		for a in _marks:
			if a.kind not in ["wing","escort","ace"] or a.far or a.unit.name_!=call:continue
			a.tx=true
			a.priority=maxi(a.priority,5)
			a.gap=maxf(a.gap,(14. if a.selected else 8.6 if a.kind=="wing" else 11.)*_s)
			_tx_alpha=.66+.34*sin(Escort.age(h.host.audio)*12.)
			break

static func tx_color(a:Mark)->Color:
	return Color("ff9984") if a.kind=="ace" else CYAN_MAP

# Resolve close tracks in chart space only. The true anchor still drives
# bearing, the distance display and the end of each leader.
func _separate() -> void:
	for pass_no in 6:
		var moved:=false
		for i in _marks.size():
			var a:=_marks[i]
			for j in i:
				var b:=_marks[j]
				var gap:=a.gap+b.gap+.6
				var offset:=a.p-b.p
				if absf(offset.x)>=gap or absf(offset.y)>=gap:continue
				var d:=offset.length()
				if d>=gap:continue
				var k:=.5
				if a.selected:k=.48 if b.code else .08
				elif b.selected:k=.52 if a.code else .92
				elif a.code and not b.code:k=.16
				elif b.code and not a.code:k=.84
				var force:=(offset/d if d>.0001 else Vector2.from_angle(i*2.4))*(gap-d)*.9
				a.p+=force*k
				b.p-=force*(1.-k)
				moved=true
		for a in _marks:
			var v:=a.p-_center
			var length:=v.length()
			var allowed:=clampf(length,a.gap+8.*_s,_r-a.gap-1.)
			if is_equal_approx(length,allowed):continue
			a.p=_center+(v/length if length>.0001 else Vector2.DOWN)*allowed
			moved=true
		if not moved:break

func _coast(g):
	for group in [g.terrain_units,g.patrol]:
		for u in group:
			if not live(u) or u==_selected or u==_assigned:continue
			var p:=_project(u.pos)
			if p.distance_squared_to(_center)<100.:continue
			if u.sail:path([p+Vector2(-3.8,-1.5),p+Vector2(3.8,-1.5),p+Vector2(2,1.7),p+Vector2(-2,1.7)],Color(SHIP,.88),BLACK)
			else:
				h.draw_circle(p,1.8,BLACK,true,-1.,true)
				h.draw_circle(p,1.45,Color(GUN,.72),true,-1.,true)

func _symbol(a:Mark,p:Vector2,s:float,sidebar:=false):
	var selected:=a.selected and not sidebar
	var col:=a.ink
	var angle:=a.heading if is_finite(a.heading) and not sidebar else 0.
	var at:=Vector2.ZERO
	if a.kind=="danger":
		_arc(_center,_r+5.,a.angle-.13,a.angle+.13,14,BLACK,6.,true)
		_arc(_center,_r+5.,a.angle-.13,a.angle+.13,14,col,3.8,true)
		_arc(_center,_r+5.,a.angle-.04,a.angle+.04,5,PAPER,1.,true)
	place(p,0.,s)
	if selected:
		h.draw_circle(at,10.6,Color(BLACK,.94),true,-1.,true)
		_arc(at,9.5,0.,TAU,32,PAPER,1.8,true)
		for side in [-1.,1.]:line([Vector2(side*9.8,0),Vector2(side*13.,0)],PAPER,1.8,true)
	if a.tx and not sidebar:
		var base:=11.7 if selected else 6. if a.kind=="wing" else 8.6
		for side in [0.,PI]:
			_arc(at,base,side-.48,side+.48,10,BLACK,3.3,true)
			_arc(at,base,side-.44,side+.44,10,tx_color(a),1.7,true)
			_arc(at,base+2.5,side-.35,side+.35,10,Color(tx_color(a),_tx_alpha),1.34,true)
	if a.far and not sidebar:
		place(p,a.angle,s)
		path([Vector2(14,0),Vector2(8,-4.8),Vector2(8,4.8)],col,BLACK,1.1)
		place(p,0.,s)
	match a.kind:
		"wing":
			place(p,angle,s)
			line([Vector2(-3.8,2.7),Vector2(0,-2.8),Vector2(3.8,2.7)],col,2.,true)
		"tower":
			if a.code:
				h.box(-7.5,-7.5,15,15,BLACK)
				h.box(-6.5,-6.5,13,13,col)
				word(0.,.6,a.code,12,BLACK,1,11.,false)
			else:
				h.draw_rect(Rect2(-5,-5,10,10),BLACK)
				h.draw_rect(Rect2(-5,-5,10,10),col,false,1.6)
				h.box(-2,-2,4,4,col)
		"depot":
			path([Vector2(-5,4),Vector2(-5,-1.5),Vector2(0,-5),Vector2(5,-1.5),Vector2(5,4)],col,BLACK,1.4)
			h.box(-2,0,4,4,BLACK)
		"ship":
			path([Vector2(-6,-1),Vector2(-2.7,-1),Vector2(-2.7,-3.4),Vector2(1,-3.4),Vector2(2.3,-1),Vector2(6,-1),Vector2(3.5,3),Vector2(-3.5,3)],col,BLACK,1.15)
			if selected and is_finite(a.heading):
				place(p,angle,s)
				path([Vector2(0,-9.5),Vector2(-2.7,-5.5),Vector2(2.7,-5.5)],col,BLACK,.88)
		"gun":
			var size:=4.4 if selected else 2.75
			var xy:=Vector2(0,-1. if selected else -.5)
			h.draw_circle(xy,size+.6,BLACK,true,-1.,true)
			h.draw_circle(xy,size,col,true,-1.,true)
			if selected:h.draw_circle(xy,1.82,BLACK)
			line([Vector2(-size,size),Vector2(size,size)],col,1.38,true)
		"car":
			var m:=4. if selected else 2.25
			h.box(-m-1.,-m*.65-1.,m*2.+2.,m*1.3+2.,BLACK)
			h.box(-m,-m*.65,m*2.,m*1.3,col)
		"relay":
			path([Vector2.UP*5.3,Vector2.RIGHT*5.3,Vector2.DOWN*5.3,Vector2.LEFT*5.3],BLACK,col,1.5)
			h.box(-1.4,-1.4,2.8,2.8,col)
		"post":
			var m:=2.5 if _wide and a.linked else 2.1 if _wide else 1.85
			h.box(-m-1.,-m-1.,m*2.+2.,m*2.+2.,BLACK)
			h.box(-m,-m,m*2.,m*2.,col)
		"escort","partner":
			h.draw_circle(at,6.7,BLACK)
			_arc(at,6.7,0.,TAU,22,col,1.7,true)
			place(p,angle,s)
			path([Vector2(0,-4.4),Vector2(4,3),Vector2(0,1),Vector2(-4,3)],col)
		"danger":
			place(p,a.angle,s)
			path([Vector2(-7,0),Vector2(5,-4),Vector2(2,0),Vector2(5,4)],col,BLACK,1.3)
			if a.index==0 or _marks[a.index-1].kind!="danger":_arc(at,7.7,0.,TAU,24,col,1.25,true)
		"boss":
			path([Vector2(0,-6),Vector2(7,1),Vector2(6,4),Vector2(0,2),Vector2(-6,4),Vector2(-7,1)],col,BLACK,1.3)
			h.draw_circle(Vector2(0,1),2.,BLACK)
		"aa","ciws":
			var k:=4.8 if selected else 3.35
			if a.kind=="ciws":h.box(-k,-k,k*2.,k*2.,col)
			else:h.draw_circle(at,k,col,true,-1.,true)
			h.draw_circle(at,k*.45,PAPER if a.unit.stream else BLACK)
		_:
			var elite:=a.kind=="ace"
			if is_finite(a.heading) and not sidebar:
				place(p,angle,s)
				line([Vector2(0,-3),Vector2(0,-8.5 if elite else -7.)],col,1.5,true)
			if a.kind=="hostile":
				path([Vector2(0,-4.5),Vector2(4,3.2),Vector2(0,2),Vector2(-4,3.2)],col,BLACK,1.2)
			else:
				place(p,0.,s)
				var z:=5.9 if elite else 4.7
				path([Vector2.UP*z,Vector2.RIGHT*z,Vector2.DOWN*z,Vector2.LEFT*z],col,BLACK,1.5)
				if elite:path([Vector2.UP*3.,Vector2.RIGHT*3.,Vector2.DOWN*3.,Vector2.LEFT*3.],BLACK)
	place()

func _labels():
	var used:Array[Rect2]=[Rect2(_center-Vector2(12,12),Vector2(24,24))]
	var list:Array[Mark]=[]
	for a in _marks:
		used.append(Rect2(a.p,Vector2.ZERO).grow(a.gap+1.))
		if a.title and not a.far:list.append(a)
	list.sort_custom(func(a,b):return a.priority>b.priority if a.priority!=b.priority else a.index<b.index)
	var labels:={}
	var wings:=0
	for a in list:
		if labels.size()>=7:break
		if labels.has(a.title) or a.kind=="wing" and wings>=2:continue
		var half:=Vector2(4.+minf(67.,_digits.get_string_size(a.title,0,-1,13).x*1.056)*.5,8.6)
		for i in (16 if a.code else 8):
			var dir:Vector2=SPOTS[i%8]
			if a.p.x<_center.x:dir.x*=-1.
			var p:=a.p+dir*(half+Vector2(5,4)+Vector2.ONE*(a.gap+(13. if i>=8 else 0.)))
			if ((p-_center).abs()+half).length()>_r-6.:continue
			var rect:=Rect2(p-half,half*2.)
			if used.any(func(b):return b.intersects(rect.grow(1.35))):continue
			used.append(rect)
			var color:=PAPER if a.selected else a.ink
			if i>=4:_bar(a.p+dir.normalized()*a.gap,p-dir*half,color,1.1)
			h.draw_rect(rect,tx_color(a) if a.tx else PAPER if a.selected else Color("001411cf"))
			word(p.x,p.y+.6,a.title,14,BLACK if a.selected or a.tx else color,1,half.x*2.-6.5,false)
			labels[a.title]=true
			if a.kind=="wing":wings+=1
			break

func _dial(g):
	h.relief(g,_center,_r,_range,_fac)
	_arc(_center,_r,0.,TAU,128,Color(BLACK,.63),3.3,true)
	_arc(_center,_r,0.,TAU,128,Color(GREEN,.82),1.4,true)
	var segments:=PackedVector2Array()
	for q in [.25,.5,.75]:
		var radius_:float=(_r-9.)*(.6*sqrt(q)+.4*q)
		if q==.5:_arc(_center,radius_,0.,TAU,112,Color(GREEN,.52),1.,true)
		else:
			var n:=roundi(TAU*radius_/6.)
			for i in n:
				var a:=TAU*i/n
				segments.append(_center+Vector2.from_angle(a)*radius_)
				segments.append(_center+Vector2.from_angle(a+2./radius_)*radius_)
	h.draw_multiline(segments,Color(GREEN,.395),.55,true)
	for dir in [Vector2.RIGHT,Vector2.UP]:_bar(_center-dir*_r,_center+dir*_r,Color(GREEN,.34),.95)
	line([_center+Vector2(-.53,-.846)*_r,_center,_center+Vector2(.53,-.846)*_r],Color(GREEN,.68),1.1)
	if h.host.hud_shake:_bar(_center,_center+Vector2.from_angle(g.time*1.92)*_r,Color(GREEN,.53),1.1)
	segments.clear()
	for i in 72:
		var v:=Vector2.UP.rotated(i*TAU/72.-_spin)
		var axis:=i%18==0
		segments.append(_center+v*(_r-(2. if i%3 else 4. if i%6 else 7.)))
		segments.append(_center+v*_r)
		if _zoom>.48 and i%6==0:
			var p:=_center+v*(_r+13.)
			word(p.x,p.y,["N","E","S","W"][i/18] if axis else "%02d"%(i/2),13 if axis else 11,GOLD if i==0 else GREEN if axis else PALE,1)
	h.draw_multiline(segments,Color(GREEN,.69),.67,true)
	var north:=Vector2.UP.rotated(-_spin)
	var tip:=_center+north*_r
	path([tip+north*7.,tip-north*2.+north.orthogonal()*4.5,tip-north*2.-north.orthogonal()*4.5],GOLD,BLACK,1.2)
	for i in 4:_arc(_center,_r+3.,i*PI*.5-.081,i*PI*.5+.081,9,GREEN,2.2,true)
	if g.pulse>0.:_arc(_center,clampf(1.-g.pulse,0.,1.)*_r,0.,TAU,64,CYAN_MAP,1.7,true)

func _sector(g,i:int):
	var site=g.ridge.sites[i]
	var root=_selected.owner_ if _selected and _selected.owner_ else _selected
	var source=_selected.depot if _selected and _selected.depot else _selected
	var on:bool=_selected and not _selected.air and _selected.site==i
	var y:=745.+i*19.
	var nodes=[site]
	var depots=[]
	var survivor
	for u in g.ridge.camps:
		if u.site==i:nodes.append(u)
	for u in g.ridge.pool.garages:
		if u.site==i:depots.append(u)
	for u in nodes+depots:
		if live(u):
			survivor=u
			break
	if not survivor:
		for u in g.enemies:
			if not u.air and u.site==i and live(u):
				survivor=u
				break
	var accent:=GOLD
	if on:
		if _selected.sail:accent=SHIP
		elif _selected.kind=="HANGAR":accent=DEPOT
		elif _selected in g.terrain_units:accent=GUN
		h.box(368,y-8.5,126,17,Color(accent,.15))
		h.box(368,y-8.5,2.4,17,accent)
	var step:=_route.find(site)+1
	if step:
		h.box(373,y-7,14,14,GOLD if step==1 else Color(CYAN_MAP,.21))
		word(380,y,str(step),13,BLACK if step==1 else CYAN_MAP,1,0.,false)
	var label=survivor if survivor else site
	if on:label=root
	var left:=391. if _route else 375.
	var x:=441. if depots else 452.
	word(left,y,name_of(label,true),13,accent if on else PAPER if survivor else Color("7a9690"),0,x-left-5.,false)
	if nodes.size()==1:
		var remaining:int=g.ridge.children_of(g,site).size()
		for j in 4:h.box(x+j*10.,y-3.,7.,6.,PEACH if j<remaining else Color("415853"))
		return
	for u in nodes+depots:
		var live_col:=DEPOT if u.kind=="HANGAR" else GOLD if root==u else PEACH
		var color:=live_col if live(u) else Color("415853")
		if u.kind=="CORE":h.box(x-3,y-3.5,6,7,color)
		elif u.kind=="RELAY":line([Vector2(x,y-3.6),Vector2(x+3.6,y),Vector2(x,y+3.6),Vector2(x-3.6,y),Vector2(x,y-3.6)],color,1.6)
		else:line([Vector2(x-3,y+3),Vector2(x-3,y-1),Vector2(x,y-3),Vector2(x+3,y-1),Vector2(x+3,y+3),Vector2(x-3,y+3)],color,1.45)
		if root==u or source==u:h.box(x-3,y+5,6,1.7,PAPER)
		x+=9.4

func _profile(a:Mark,dy:float):
	h.box(368,673,124,48,Color(GREEN,.05))
	var v:Vector3=a.unit.vel
	var speed:=Vector2(v.x,v.z).length()
	if a.kind=="ship" and speed>2.:
		var course:=atan2(v.x,-v.z)
		var point:=Vector2(392,697)
		_arc(point,17,0.,TAU,44,Color(GREEN,.53),1.,true)
		for i in 4:
			var dir:=Vector2.UP.rotated(i*PI*.5)
			_bar(point+dir*13.,point+dir*17.,GREEN,1.4)
		place(point,course)
		path([Vector2(0,-13),Vector2(5,-4),Vector2(4,9),Vector2(-4,9),Vector2(-5,-4)],a.ink,BLACK,1.1)
		h.box(-2,3,4,1.6,BLACK)
		place()
		word(419,688,"CRS",13,PALE)
		word(490,688,"%03d°"%posmod(roundi(rad_to_deg(course)),360),17,PAPER,2)
		word(490,708,"%d KM/H"%roundi(speed*3.6),15,PAPER,2)
		return
	for side in [-1.,1.]:
		var x:float=430.+61.*side
		h.box(x,673,1,48,Color(GREEN,.5))
		for i in range(-2,3):_bar(Vector2(x,695+i*10.5),Vector2(x-side*(3. if i else 7.),695+i*10.5),Color(GREEN,.6),1.)
	h.box(376,695,108,1,Color(GREEN,.35))
	var point:=Vector2(473,695-17.*clampf(dy/1250.,-1.,1.))
	_bar(Vector2(391,695),point,GREEN,1.25)
	path([Vector2(376,690),Vector2(379,690),Vector2(383,693),Vector2(391,693),Vector2(396,696),Vector2(378,697)],PAPER,BLACK,1.1)
	if a.kind in ["gun","ship"]:_symbol(a,point,1.,true)
	else:path([point+Vector2.UP*5.,point+Vector2.RIGHT*5.,point+Vector2.DOWN*5.,point+Vector2.LEFT*5.],a.ink,BLACK,1.1)

func place(point:=Vector2.ZERO,angle:=0.,size:=1.) -> void:
	h.draw_set_transform_matrix(_panel_transform*Transform2D(angle,Vector2.ONE*size,0.,point))

func _backing(g,focus:Mark) -> void:
	var edge:=_r+26.
	var x:=_center.x-edge
	var right:=_center.x+edge+147.*_zoom
	var ink:=Color(GREEN,smoothstep(.06,.71,_zoom))
	for sy in [-1.,1.]:
		var y:float=_center.y-.5+sy*(edge-.5)
		line([Vector2(x,y-sy*19),Vector2(x,y),Vector2(x+34,y)],ink,1.8)
		line([Vector2(right-34,y),Vector2(right,y),Vector2(right,y-sy*19)],ink,1.8)
		h.box(x+35,y,right-x-70.,.9,Color(GREEN,.41*ink.a))
	if _zoom<=.6:return
	var scale_y:float=edge/166.
	var anchor:=_center+Vector2(edge-1.,0.)
	var ratio:=Vector2(_zoom,scale_y)
	_panel_transform=Transform2D(0.,ratio,0.,anchor-Vector2(357.,684.)*ratio)
	place()
	_sidebar(g,focus)
	_panel_transform=Transform2D.IDENTITY
	place()
	if g.map_open:h.wing_display.show(g)

func _sidebar(g,focus:Mark):
	word(357.-321./_zoom,533,"HDG %03d"%posmod(roundi(rad_to_deg(_spin)),360),13,GREEN)
	h.box(357,526,1,315,Color(GREEN,.41))
	word(369,541,"TAC MAP",15,GREEN)
	word(492,541,"%.1f KM"%(_range*.001),14,PAPER,2)
	for y in [558,732,814]:h.box(369,y,123,1,Color(GREEN,.42))
	if focus:
		var u=focus.unit
		var d:Vector3=g.aim(u)-_pos
		word(347,533,"BRG %03d"%posmod(roundi(rad_to_deg(atan2(d.x,-d.z))),360),13,GREEN,2)
		h.box(369,569,38,15,focus.ink)
		word(388,576,"SEA" if focus.kind=="ship" else "GND" if focus.kind=="gun" else "TGT",13,BLACK,1,0.,false)
		if not _airborne:word(430,576,"+%d"%g.points(u),14,GOLD,1,39.)
		_symbol(focus,Vector2(473,577),1.8,true)
		word(368,602,name_of(u),18,focus.ink,0,125.,false)
		word(369,631,"RNG",13,PALE)
		word(369,654,"Δ ALT",13,PALE)
		var rng:float=g.aim(u).distance_to(g.pos)
		word(491,631,"%.2f KM"%(rng*.001) if rng>=1000. else "%d M"%roundi(rng),17,PAPER,2)
		word(491,654,("−" if d.y<0. else "+" if d.y>0. else "")+"%d M"%roundi(absf(d.y)),17,GOLD if d.y<0. else CYAN_MAP if d.y>0. else PAPER,2)
		_profile(focus,d.y)
	else:
		word(369,594,"NO TARGET",16,PALE)
		word(369,619,"机头朝上",13,PAPER)
	if not _airborne:
		for i in 4:_sector(g,i)
	elif g.phase==6 and g.boss and g.boss.alive:
		_inset(g,focus)
	else:
		var escort:bool=_marks.any(func(o):return o.kind=="escort")
		var elite:bool=_marks.any(func(o):return o.kind=="ace")
		for i in 3:
			var y:=752+22*i
			var a:=Mark.new()
			a.kind=["wing","goal","escort" if escort else "ace" if elite else "hostile"][i]
			a.ink=[CYAN_MAP,GOLD,GREEN if escort else Color("e6a6ff") if elite else ALERT][i]
			_symbol(a,Vector2(379,y),1.12,true)
			word(400,y,["友机","任务目标","护航目标" if escort else "王牌" if elite else "敌机"][i],13,PAPER)
	word(369,830,("松开视图键收起" if h.host.pad else "松开 1 收起") if _airborne else ("Y  航线规划" if h.host.pad else "3  航线规划"),13,GREEN)

# Keep an unrotated second view for port and starboard. The local shape
# comes from the ordered vertices of the same hull mesh as the main chart.
var _outline:=PackedVector2Array()
func _inset(g,focus:Mark):
	if not _outline:
		var points:PackedVector3Array=preload("res://hud/scope_citadel.res").surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for j in 34:_outline.append(Vector2(points[j].x*.087,4.+points[j].y*.078))
	var base:=Vector2(430,773)
	word(369,745,"FORTRESS",14,CYAN_MAP)
	var subtitle:="俯视"
	if focus and focus.unit.deck_id>=0:subtitle=focus.unit.kind+(" L" if focus.unit.site<0 else " R")
	elif focus and focus.unit.kind=="SEAL":subtitle=focus.title.get_slice(" ",0)
	word(491,745,subtitle,12,GOLD if subtitle!="俯视" else DIM,2)
	place(base)
	for i in range(-4,5):h.box(i*13,-18,1,38,Color(GREEN,.10))
	for i in [-14.,0.,14.]:h.box(-56,i,112,1,Color(GREEN,.10))
	path(Array(_outline),Color("318a8985"),CYAN_MAP,1.25)
	for side in [-1.,1.]:
		line([Vector2(side*6,-10),Vector2(side*11,11),Vector2(side*17,9),Vector2(side*18,0)],Color(ICE,.62),1.)
		line([Vector2(side*33,8),Vector2(side*42,13),Vector2(side*49,20)],Color(ICE,.74),1.4)
	_bar(Vector2(0,-11),Vector2(0,17),GOLD)
	place()
	var counts:=[0,0]
	for u in g.bastion.watch:
		var p:=base+Vector2(u.station.x*.087,4.+u.station.z*.078)
		var i:=int(u.kind=="CIWS")
		if live(u):
			counts[i]+=1
			var node=g.bastion.seals[u.socket]
			if live(node) and (_selected==u or _selected==node):
				line([p,base+Vector2(node.station.x*.087,1. if node.socket<2 else -5.)],GOLD,1.45,true)
				_arc(p,6.6 if _selected==u else 5.2,0.,TAU,20,PAPER if _selected==u else GOLD,1.5,true)
			var a:=Mark.new()
			a.unit=u
			a.kind=u.kind.to_lower()
			a.ink=CYAN_MAP if i==0 else Color("d7a3ff")
			_symbol(a,p,1.,true)
		else:_cross(p,DIM)
	for u in g.bastion.seals+[g.boss]:
		var col:=GOLD if u==g.boss else CYAN_MAP
		var point:=base+(Vector2(0,18) if u==g.boss else Vector2(u.station.x*.087,1. if u.socket<2 else -5.))
		if not u.alive:_cross(point,DIM)
		else:
			path([point+Vector2.UP*5.,point+Vector2.RIGHT*5.,point+Vector2.DOWN*5.,point+Vector2.LEFT*5.],col,BLACK,1.35)
			if u==_selected:_arc(point,7.5,0.,TAU,20,PAPER,1.6,true)
	for i in 2:
		var x:=377.+i*50.
		var col:=DIM if not counts[i] else CYAN_MAP if not i else Color("d7a3ff")
		if not counts[i]:_cross(Vector2(x,804),DIM)
		elif i:h.box(x-3,801,6,6,col)
		else:h.draw_circle(Vector2(x,804),3.5,col)
		word(x+8,804,("AA" if not i else "CIWS")+" ×%d"%counts[i],12,col)

func _cross(p:Vector2,col:Color):
	for sign_ in [-1.,1.]:
		var delta:=Vector2(3.,3.*sign_)
		_bar(p-delta,p+delta,col,1.6)

func _ruin(p:Vector2,age:float,tower:bool):
	if age<1.5 or p.distance_to(_center)<15. or p.distance_to(_center)>=_r-9.01:return
	var room:=5.
	for a in _marks:
		room=minf(room,minf(p.distance_to(a.p)-a.gap,p.distance_to(a.anchor)-2.))
		if room<1.5:return
	var alpha:=smoothstep(1.5,2.1,age)*smoothstep(1.5,3.,room)
	if tower:
		var d:=minf(4.,(room-.6)*.7)
		h.draw_circle(p,d*1.25,Color(BLACK,alpha))
		var color:=Color(PALE,.83*alpha)
		for side in [-1.,1.]:
			line([p+Vector2(-d,d*.25)*side,p-Vector2(d,d)*side,p+Vector2(d*.25,-d)*side],color,1.25)
		_bar(p+Vector2(-d,d),p+Vector2(d,-d),color,1.4)
	var heat:=1.-smoothstep(7. if tower else 4.,32. if tower else 12.,age)
	if heat>0.:h.draw_circle(p,2. if tower else 1.65,Color(PEACH,alpha*heat*.81),true,-1.,true)

func _traces(g) -> Dictionary:
	var last:Dictionary={}
	var groups:={}
	var fallen:={}
	for f in g.ridge.fuses:
		var root=f.unit.owner_
		if not groups.has(root):groups[root]={"site":root,"tail":0.,"count":0,"posts":[]}
		groups[root].posts.append([f.unit,clampf(1.-f.unit.fuse_left/f.span,0.,1.),-1.])
	for item in g.ridge.chain_log:
		var u=item.unit
		var age:float=g.time-item.at
		if u.kind in ["CORE","RELAY","HANGAR"]:fallen[u]=age
		if not item.chain or age>3.3 or not u.owner_:continue
		var root=u.owner_
		if not groups.has(root):groups[root]={"site":root,"tail":age,"count":0,"posts":[]}
		groups[root].count+=1
		groups[root].posts.append([u,1.,age])
	for root in groups:
		var group:Dictionary=groups[root]
		if group.tail>=1.45:continue
		if not last or group.tail<last.tail:last=group
		var origin:=_project(root.pos)
		if origin.distance_to(_center)>=_r-9.01:continue
		var alpha:=1.-smoothstep(.7,1.45,group.tail)
		var color:=GREEN if group.count==group.posts.size() else GOLD
		path([origin+Vector2.UP*4.,origin+Vector2.RIGHT*4.,origin+Vector2.DOWN*4.,origin+Vector2.LEFT*4.],Color(BLACK,alpha),Color(color,alpha),1.5)
		for item in group.posts:
			var p:=_project(item[0].pos)
			if p.distance_to(_center)>=_r-9.01:continue
			var done:bool=item[2]>=0.
			var moving:bool=not done and item[1]>0.
			_bar(origin,p,Color(GREEN if done else GOLD,alpha*(.92 if moving else .41 if done else .27)),1.85 if moving else 1.)
			if moving and h.host.hud_shake:h.draw_circle(origin.lerp(p,item[1]),2.5,Color("fff4ab"))
			if done:
				if h.host.hud_shake and item[2]<.42:_arc(p,3.+18.*item[2],0.,TAU,18,Color(GOLD,1.-smoothstep(.09,.42,item[2])),1.55,true)
				_cross(p,Color(GREEN,alpha))
			else:_arc(p,2.5,0.,TAU,16,Color(GOLD,alpha),1.3,true)
	if _wide:
		for u in g.ridge.sites+g.ridge.camps+g.ridge.pool.garages:
			if u.alive or groups.has(u) and groups[u].tail<.7:continue
			_ruin(_project(u.pos),fallen.get(u,INF),u.kind=="CORE")
	return last

func _sample(g):
	if g.get_instance_id()!=_campaign or g.phase!=_phase or g.time<_last or g.time>_last+.65:
		_campaign=g.get_instance_id()
		_phase=g.phase
		_last=-INF
		_trails.clear()
	if g.time<_last+.125:return
	var active:={0:g.pos}
	for a in _marks:
		if a.kind in ["wing","goal","hostile","ace","escort","partner"]:
			active[a.unit.get_instance_id()]=a.unit.position if a.kind=="partner" else a.unit.pos
	for key in _trails.keys():
		if not active.has(key):_trails.erase(key)
	for key in active:
		var xy:Vector3=active[key]
		xy.y=0.
		var line_:Array=_trails.get(key,[])
		if line_ and (g.time-_last>.4 or line_[-1].distance_to(xy)>340.):line_.clear()
		line_.append(xy)
		if line_.size()>26:line_.pop_front()
		_trails[key]=line_
	_last=g.time

func _trail(key:int,col:Color,strength:float):
	var history:Array=_trails.get(key,[])
	if history.size()<2:return
	var points:=PackedVector2Array()
	var colors:=PackedColorArray()
	for i in history.size():
		var p:=_project(history[i])
		if p.distance_to(_center)>_r-9.01:continue
		points.append(p)
		colors.append(Color(col,strength*i/(history.size()-1.)))
	if points.size()>1 and points[0].distance_to(points[-1])>3.:h.draw_polyline_colors(points,colors,1.04 if _wide else .50,true)

func _links(g,focus:Mark):
	var next=_route.front() if _route else null
	if focus:
		if not _wide or focus.unit!=next:h.draw_dashed_line(_center+Vector2.from_angle(focus.angle)*9.,focus.anchor,Color(PAPER,.6),1.25,3.6)
		_arc(_center,_r-2.2,focus.angle-.074,focus.angle+.074,12,focus.ink,2.6,true)
	if _wide:_trail(0,PAPER,.72)
	for a in _marks:
		if a.kind not in ["wing","goal","hostile","ace","escort","partner"]:continue
		var high:bool=a.selected or a.kind in ["ace","escort","partner"]
		if not a.far and (high or _wide):_trail(a.unit.get_instance_id(),a.ink,.93 if high and _wide else .51 if high else .44 if a.kind=="wing" else .59)
	if _wide:
		var prev:=_center
		for u in _route:
			var a:Mark=_index.get(u)
			if not a or a.far:break
			h.draw_dashed_line(prev,a.p,GOLD if u==next else CYAN_MAP,1.65 if u==next else 1.25,4.)
			prev=a.p
	elif next:
		var v:=_project(next.pos)-_center
		if g.planar_length(next.pos-_pos)>180. and not _marks.any(func(m):return (m.kind=="danger" or m.far) and cos(m.angle-v.angle())>.978):
			var p:=_center+v.normalized()*(_r+6.)
			path([p+Vector2.UP*3.8,p+Vector2.RIGHT*3.8,p+Vector2.DOWN*3.8,p+Vector2.LEFT*3.8],GOLD,BLACK,1.5)
	if focus and focus.linked:
		var root:Mark=_index.get(_selected.owner_ if _selected.owner_ else _selected)
		if root and not root.far:
			for a in _marks:
				if a!=root and a.linked and not a.far and (root==focus or a.selected):
					h.draw_dashed_line(root.p,a.p,Color(GOLD,.76 if _wide else .58),1.4,2.25)
	var mark:Mark=_index.get(_assigned)
	if mark and not mark.far:
		_arc(mark.p,12.*_s,0.,TAU,38,CYAN_MAP,1.9,true)
		if _wide:
			for a in _marks:
				if a.kind=="wing" and not a.far and a.unit.site%2==0:h.draw_dashed_line(a.p,mark.p,Color(CYAN_MAP,.5),1.2,4.)
	for a in _marks:
		if a.anchor.distance_to(a.p)>4.:
			_bar(a.anchor,a.p,Color(a.ink,.67),1.)
			h.draw_circle(a.anchor,1.35,a.ink)

func _footer(g,focus:Mark,chain:Dictionary):
	if h.host.simple_ui and not g.map_open and not chain:
		word(153,868,"%.1f KM"%(_range*.001),14,GREEN,1)
		return
	var pad:bool=h.host.pad
	h.box(39,614,108,20,Color(BLACK,.81))
	h.box(39,614,28,20,focus.ink if focus else GREEN)
	word(53,624,"TGT" if focus else "HDG",12,BLACK,1,0.,false)
	word(73,624,focus.title if focus else "%03d"%posmod(roundi(rad_to_deg(_spin)),360),14,PAPER,0,70.)
	var parent=null if _airborne else g.ridge.source(_selected)
	if parent:
		h.box(168,614,99,20,Color(BLACK,.81))
		word(179,624,"◀" if pad else "B",14,tint(parent),1)
		word(262,624,"› "+name_of(parent,true),14,PAPER,2,74.)
	else:
		var mode:=("自动追踪" if g.pilot_auto else "手动飞行") if g.human else ("专家模式" if g.expert else "标准模式")
		word(267,624,("视图键  " if pad else "C  ")+mode,13,GREEN,2)
	var q:=99. if chain else 84. if pad else 75.
	h.box(153-q,861,2.*q,20,Color(BLACK,.79))
	for side in [-1.,1.]:
		var x:float=153+q*side
		line([Vector2(x,871-10*side),Vector2(x,871+10*side),Vector2(x-side*6,871+10*side)],GREEN,1.6)
	word(186-q,871,"%.1f KM"%(_range*.001),14,GREEN,1)
	h.box(217-q,865,1,12,Color(GREEN,.43))
	if not chain:
		word(227-q,871,"长按视图键" if pad else "按住 1 展开",13,PAPER)
	else:
		var n:int=chain.posts.size()
		var color:=GREEN if chain.count>=n else GOLD
		word(125,871,"连爆",13,color)
		word(155,871,name_of(chain.site,true),13,PALE,0,60.)
		word(246,871,"%d/%d"%[chain.count,n],14,PAPER,2)
		for i in n:h.box(125+121.*i/n,880,121./n-2,2,color if i<chain.count else Color("476567"))

# The live controls ease over 1/5.6 and 1/7 seconds. A scene or playback
# that explicitly sets map_open owns the entire frame, including its extent.
func _advance(g) -> void:
	var live_input:bool=Input.is_action_pressed("scope") or g.view_held>=.26 and not g.view_flyby
	var dt:float=maxf(g.time-_stamp,h.host.page_time-_page_stamp)
	if _campaign!=g.get_instance_id() or g.time<_stamp or dt>.65:
		_open=0.
		_held=false
		dt=0.
	_stamp=g.time
	_page_stamp=h.host.page_time
	if g.map_open and not live_input:
		_open=1.
		_held=false
	elif g.map_open or _held:
		_open=clampf(_open+(5.6 if g.map_open else -7.)*maxf(dt,0.),0.,1.)
		_held=g.map_open or _open>0.
	else:_open=0.
	_zoom=smoothstep(0.,1.,_open)
	_wide=_zoom>.5

func show(g) -> void:
	_advance(g)
	_airborne=g.mission!=1
	_fac=g.planar(g.front)
	_side=_fac.cross(Vector3.UP)
	_pos=g.pos
	_spin=atan2(_fac.x,-_fac.z)
	_center=Vector2(153.,748.).lerp(Vector2(192.,714.),_zoom)-Vector2(0,30.*smoothstep(0.,.55,_zoom))
	_r=lerpf(102.,140.,_zoom)
	_s=clampf(_r/96.,.82,1.12)+.09*_zoom
	_range=roundf(g.duo.RANGE[h.host.pilot]*1.13) if g.human else g.LOCK_DISTANCE[h.host.plane]
	_selected=g.target if live(g.target) else null
	_assigned=g.orders.target if live(g.orders.target) else null
	_route.clear()
	if not _airborne:
		for slot in h.host.route:
			var u=g.ridge.sites[slot]
			if live(u):_route.append(u)
		if _zoom>0.:
			var far:=0.
			for u in g.enemies:
				if not u or u.air or u.depot:continue
				var v:Vector3=u.pos-_pos
				far=maxf(far,v.x*v.x+v.z*v.z)
			_range=lerpf(_range,maxf(_range,maxf(10500.,sqrt(far)*1.21)),_zoom)
	if g.mission in [3,4]:_range=lerpf(_range,16000.,_zoom)
	_collect(g)
	_sample(g)
	_separate()
	var focus:Mark=_index.get(_selected)
	if _zoom>0.:_backing(g,focus)
	_dial(g)
	if g.mission==1:preload("res://express/ribbon.gd").radar(self,g)
	if g.mission==3 and g.ferry:g.ferry.radar(self)
	if g.mission==4 and g.solstice:g.solstice.radar(self)
	if _wide and not _airborne:_coast(g)
	var chain:Dictionary={} if _airborne else _traces(g)
	_links(g,focus)
	for a in _marks:
		if not a.selected and not a.code:_symbol(a,a.p,_s)
	for a in _marks:
		if not a.selected and a.code:_symbol(a,a.p,_s)
	if focus:_symbol(focus,focus.p,_s)
	if _zoom>.55:_labels()
	place(_center)
	if g.human:
		path([Vector2(0,-10),Vector2(2,-3),Vector2(8,3),Vector2(2,2),Vector2(0,8),Vector2(-2,2),Vector2(-8,3),Vector2(-2,-3)],PAPER,BLACK,1.6)
		h.draw_circle(Vector2.ZERO,4.,BLACK)
		_arc(Vector2.ZERO,4.,0.,TAU,18,Color("ff6265") if h.host.pilot==0 else GOLD,1.55,true)
	else:path([Vector2(0,-9),Vector2(3,0),Vector2(8,4),Vector2(8,6),Vector2(2,4),Vector2(1,8),Vector2(-1,8),Vector2(-2,4),Vector2(-8,6),Vector2(-8,4),Vector2(-3,0)],PAPER,BLACK,1.2)
	place()
	if _zoom<.28:
		h.draw_set_transform(_center-Vector2(153.,748.),0.,Vector2.ONE)
		_footer(g,focus,chain)
		place()
	# Do not hold dead units or a scene across level changes.
	_marks.clear()
	_index.clear()
	_route.clear()
	_selected=null
	_assigned=null
