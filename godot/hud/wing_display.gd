extends "res://hud/ink.gd"
const MODES:=["AUTO","FORM","ATTACK"]
const NAMES:=["自主","伴飞","齐攻"]
const REPLIES:=["各队自主接战","收拢队形，跟随长机","全队集中攻击"]
const ARROWS:=["←","↓","↑"]
const GOLD:=Color("ffdc79")

func _marks(g,x:float,y:float,tint:Color):
	var now:float=g.duo.simulation_time
	for a in g.friends:
		if not a.alive or a.kind!="FALCON":continue
		var state=g.orders.wing.get(a.site)
		var hot:bool=g.rescue.wing==a or state and state.under_fire>now
		var firing:bool=state and (now-state.gun_at<.155 or now-state.last<.19)
		var col:=Color("ff7958") if a.hp<=50. else Color("ff9461") if hot else PAPER if firing else tint
		var p:=Vector2(x+(a.site>>1)*10.,y+4.6*(2*(a.site%2)-1))
		line([p+Vector2(-3.2,1.8),p+Vector2(0,-1.8),p+Vector2(3.2,1.8)],col,2.8 if hot or firing else 1.65,true)

func show(g):
	if not g.friends.any(func(a):return a.kind=="FALCON" and a.alive):return
	var order:int=g.order
	var tint:=GOLD if order==2 else ICE
	var age:float=g.time-g.order_at
	var ack:=age<2.14
	var focus:String=h.short_call(g.orders.target) if g.orders.target and g.orders.target.alive else ""
	if g.map_open:
		h.box(26,853,479,29,Color("021b18ee"))
		word(35,867,"WING",15,ICE)
		for i in 3:
			var x:=82.+91.*i
			var col:=GOLD if i==2 else ICE
			if order==i:h.box(x,854,89,27,col)
			else:h.box(x-1,859,1,17,Color(ICE,.34))
			word(x+24,867,ARROWS[i] if h.host.pad else str(i+4),16,INK if order==i else col,1,0.,order!=i)
			word(x+52,867,NAMES[i],15,INK if order==i else PAPER,1,0.,order!=i)
		h.box(355,856,1,23,Color(ICE,.42))
		if g.rescue.active:word(430,867,"→  锁定追兵" if h.host.pad else "7  锁定追兵",15,GOLD,1)
		elif focus:
			word(364,867,"TGT",13,GOLD)
			word(496,867,focus,14,PAPER,2,99.)
		elif ack:word(430,867,REPLIES[order],14,PAPER,1,139.)
		else:
			word(369,867,MODES[order],15,tint)
			_marks(g,454,867,tint)
		return
	var hint:="视图键 + 方向键" if h.host.pad else "4  自主    5  伴飞    6  齐攻"
	var text:String="TGT   "+focus if focus else REPLIES[order] if ack else hint
	for i in 12:h.box(277.+15.25*i,819,15.5,49,Color(.008,.089,.118,.91-i*.021))
	h.box(277,819,2,24,tint)
	word(286,831,"WING",15,PAPER)
	word(332,831,MODES[order],15,tint)
	_marks(g,420,831,tint)
	word(286,856,text,15 if focus else 14,GOLD if focus else PAPER,0,171.)
	if age<.43:h.box(277,842,182.*(1.-smoothstep(0.,.43,age)),2,tint)

func notice(g):
	if g.time>=g.wing_until:return false
	var color:=Color("ffae92") if g.wing_red else Color("ffbb80")
	var width:float=clampf(h.heavy.get_string_size(g.wing_alert,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+44.,226.,535.)
	wash(800,841,width*.78,40.,Color("06172bb8"))
	h.box(800-width*.5,824,width,34,Color("06192bd4"))
	h.box(800-width*.5,824,2,34,color)
	word(800,841,g.wing_alert,18,color,1,width-22.)
	return true
