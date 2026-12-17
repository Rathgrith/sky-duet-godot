extends "res://hud/ink.gd"
## Ordinary airborne contacts. The gauge can be ready while an elite's
## mechanical guard is still up. Reserve the reticle prompt for a good link.
const GOLD:=Color("ffdf82")
const WHITE:=Color("f6fcff")
const DARK:=Color("03172a")
var _target_id:=-1
var _locked_at:=-10.
var _side:=1.
var _side_slot:=false

static func can_relay(g,u,d:float) -> bool:
	if g.human or g.detach>0. or g.return_t>0. or g.duo.recall or g.phase_done or g.recovery>0. or g.lock<=0.:return false
	if g.duo.scan<1. or d>g.duo.RANGE[g.host.pilot] or not u.alive:return false
	var shield:bool=u.kind=="GATE" or u.kind=="SEAL" and u.site>0
	return u.armor<=0. or (shield if u.guard>0. else not shield)

func _clear(g,rect:Rect2) -> bool:
	if not Rect2(10,64,1580,778).encloses(rect):return false
	if rect.intersects(Rect2(12,12,370,154)) or rect.intersects(Rect2(1280,640,320,250)):return false
	if h.radio_bounds.has_area() and rect.intersects(h.radio_bounds.grow(8.)):return false
	if rect.intersects(Rect2(0,310,226,218)) or rect.intersects(Rect2(1374,310,226,218)):return false
	if rect.intersects(Rect2(0,510,512,390) if g.map_open else Rect2(0,598,290,302)):return false
	if rect.intersects(Rect2(527,728,546,170)) or rect.intersects(Rect2(573,33,454,139 if g.message_time>0. or g.boss else 42)):return false
	if g.sigil.active and rect.intersects(Rect2(490,246,620,60)):return false
	for area:Rect2 in h.tags:
		if area.grow(6.).intersects(rect):return false
	return true

func _slot(g,p:Vector2,r:float,w:float,height:float,side:bool) -> Rect2:
	var dims:=Vector2(w,height)*SCALE
	var result:=Rect2()
	if side:
		for offset in [0.,-24.,24.,-51.,51.,-84.,84.,-120.,120.]:
			for sign_ in [_side,-_side]:
				var center:=p+Vector2(sign_*(r+dims.x*.5+32.*SCALE),offset-24.*SCALE)
				var area:=Rect2(center-dims*.5,dims)
				if _clear(g,area):
					_side=sign_
					return area
	return result

func _crest(x:float,tone:Color):
	for s in [-1.,1.]:
		path([Vector2(x+s*10,-8),Vector2(x+s*3,-5),Vector2(x+s*2,1),Vector2(x+s*8,-3)],tone)
		path([Vector2(x+s*8,0),Vector2(x+s*2,3),Vector2(x+s,7),Vector2(x+s*5,4)],tone)
	path([Vector2(x-2,1),Vector2(x,-6),Vector2(x+2,1),Vector2(x,6)],WHITE)

func _plate(x:float,w:float,floor_:float,col:Color):
	var z:=w-x
	var mid:=lerpf(x,z,.71)
	var a:=Color("031324ee")
	var b:=Color("05192acc")
	var c:=Color("06182b5e")
	h.draw_polygon([Vector2(x,-14),Vector2(mid,-14),Vector2(mid,floor_),Vector2(x,floor_)],[a,b,b,a])
	h.draw_polygon([Vector2(mid,-14),Vector2(z,-14),Vector2(z,floor_-7),Vector2(z-_side*7,floor_),Vector2(mid,floor_)],[b,c,c,c,b])
	h.box(x-(2 if _side<0 else 0),-14,2,26,col)

func _meter(y:float,w:float,amount:float,tint:Color):
	h.box(9,y-1,w+2,4.5,Color("011226e6"))
	h.box(10,y,w,2.5,Color("dfedf54d"))
	h.box(10,y,w*clampf(amount,0.,1.),2.5,tint)

func _panel(g,u,box:Rect2,p:Vector2,r:float,tint:Color,range_text:String,status:String,relay:bool,marked:bool,far:bool,snap:float,opening:Dictionary):
	var guard:bool=u.armor>0.
	var w:=box.size.x/SCALE
	var origin:=box.position+Vector2(0.,14.*SCALE)
	var x:=0. if _side>0. else w
	var end:=origin+Vector2(x*SCALE,0.)
	var start:=p+Vector2(_side*(r+2.),clampf(end.y-p.y,-r*.69,r*.69))
	var knee:=end-Vector2(_side*minf(14.,absf(start.x-end.x)*.45),0.)
	line([start,knee,end],tint,1.45,true)
	h.draw_circle(start,2.6,DARK)
	h.draw_circle(start,1.7,tint)
	place(origin,0.,SCALE)
	var row:=32. if guard else 27.
	_plate(x,w,row+13.+(20. if relay or marked and far else 0.),tint)
	_crest(19.,tint)
	word(35.,0,h.short_call(u),18,WHITE,0,w-45.-(opening.span+8. if opening else 39. if status else 0.),false)
	if opening:h.verdict_hud.opening_badge(opening,w-7.,0.)
	elif status:word(w-25,0,status,14,tint,1,36.)
	if guard:_meter(12.,w-20.,u.guard/u.armor,ICE)
	_meter(17. if guard else 12.,w-20.,u.hp/u.health,Color("ff9178") if u.hp<u.health*.3 else Color("ff9baa") if guard else tint)
	if not guard:h.verdict_hud.trail(g,u,10.,12.,w-20.)
	var progress:float=g.lock if not g.human and not g.duo.recall else 0.
	var badge:="LOCK" if progress>=1. else "ACQ" if progress>0. else "破界 "+clock(g.duo.window) if marked else "射程外" if far else "RNG"
	var tone:=GOLD if far or marked else tint
	var span:=74. if marked else 65. if far else 46.
	var fill:=progress>0. or marked or far
	if fill:h.box(10,row-9,span,18,WHITE if snap>.56 else tone)
	word(10+span*.5,row+.3,badge,12 if marked or far else 14,DARK if fill else tone,1,span-3.,not fill)
	word(w-10,row,range_text,16 if far else 17,tone if far or progress>=1. else WHITE,2,w-span-22.)
	if progress>0. and progress<1.:h.box(10,row+9,span*progress,2,WHITE)
	if relay:word(10,row+20,("[X]" if h.host.pad else "[V]")+"   破界接力",14,GOLD)
	elif marked and far:word(10,row+20,"射程外",14,GOLD)
	place()

func target(g,u,p:Vector2,d:float):
	var id:int=u.get_instance_id()
	var changed:=id!=_target_id
	var now:float=g.time
	var progress:float=g.lock if not g.human and not g.duo.recall else 0.
	var locked:=progress>=1.
	var marked:bool=g.human and g.duo.mark==u and g.duo.window>0.
	if changed:
		_side=-1. if p.x>1104. else 1.
		_side_slot=false
		_target_id=id
	if not locked:_locked_at=-10.
	elif changed or _locked_at<0.:_locked_at=now
	var snap:=1.-smoothstep(0.,.34,now-_locked_at) if locked and h.host.hud_shake else 0.
	var fp:=450./tan(deg_to_rad(g.cam.fov*.5))
	var r:=clampf(fp*u.radius*1.22/maxf(10.,-g.cam.to_local(g.aim(u)).z),24.4,91.8)
	if "edge_guide" in h and h.edge_guide.radius>0.:r=h.edge_guide.radius
	elif progress>0.:r+=17.*(1.-smoothstep(0.,1.,progress))
	var far:bool=d>g.lock_range
	var tone:=GOLD if locked else Color("edc3ff") if u.important else GOLD if g.human and far else ICE if g.human else MINT
	var relay:=can_relay(g,u,d)
	var range_text:="%d m"%roundi(d)
	var status:="遮挡" if not g.terrain_seen else "规避" if u.alert>0. else "追击" if u.motion.get("opening",0.)>0. else ""
	var wants_side:bool=g.human or g.duo.recall or r>(39. if _side_slot else 50.) or absf(p.y-450.)<r+39. and absf(p.x-800.)<103.
	var opening:Dictionary=h.verdict_hud.opening(g,u,d)
	var width:=maxf(169. if marked else 146.,_digits.get_string_size(h.short_call(u),0,-1,18).x+47.+(opening.span+8. if opening else 40. if status else 0.))
	var height:float=55.+(5. if u.armor>0. else 0.)+(21. if relay or marked and far else 0.)
	var box:=_slot(g,p,r,minf(width,285.),height,wants_side)
	_side_slot=box.has_area()
	h.finale._frame(p,r,tone,u.important,progress,snap,u in g.ready_sp)
	h.verdict_hud.ticks(g,u,p,r)
	var frame:=Rect2(p-Vector2.ONE*(r+6.),Vector2.ONE*(2.*r+12.))
	if _side_slot:
		h.tags.append(frame)
		h.tags.append(box)
		h.chant.reserve(box)
		_panel(g,u,box,p,r,tone,range_text,status,relay,marked,far,snap,opening)
		return
	var title:String=("ACE  " if u.important else "TGT  " if g.objective(u) else "OPT  ")+h.short_call(u)
	var y:=maxf(83.,p.y-r-(34. if u.armor>0. else 24.))
	var x:=clampf(p.x,98.,1502.)
	var badge_w:float=opening.span+12. if opening else 0.
	var label:=Rect2(x-90,y-14,180.+badge_w,36.)
	if _clear(g,label):
		h.tags.append(label)
		wash(x,y,104.,24.,Color("04142999"))
		word(x,y,title,18,tone,1,166.)
		if opening:h.verdict_hud.opening_badge(opening,x+84.+badge_w,y)
		h.box(x-37,y+11,74,4.5,DARK)
		h.box(x-36,y+12,72.*clampf(u.hp/u.health,0.,1.),2.5,tone)
		h.verdict_hud.trail(g,u,x-36.,y+12.,72.)
		if u.armor>0.:h.box(x-36,y+17,72.*clampf(u.guard/u.armor,0.,1.),2.5,ICE)
	var dims:=Vector2(148.,51. if relay else 26.)
	var point:=Vector2(x,p.y+r+(30. if relay else 19.))
	for test in [point,point+Vector2(0,31),p+Vector2(r+86,0),p-Vector2(r+86,0),p-Vector2(0,r+73)]:
		var field:=Rect2(test-dims*.5,dims)
		if _clear(g,field):
			point=test
			break
	point=point.clamp(Vector2(81,95),Vector2(1519,800))
	h.tags.append(frame)
	h.tags.append(Rect2(point-dims*.5,dims))
	place(point-Vector2(0,12. if relay else 0.),0.,SCALE)
	wash(0.,0.,72.,18.,Color("00152570"))
	if progress>0.:
		h.box(-54,-10,48,20,DARK)
		h.box(-53,-9,46,18,WHITE if snap>.56 else tone)
		word(-30,.5,"LOCK" if locked else "ACQ",14,DARK,1,44.,false)
		word(27,0,range_text,17,tone,1,54.)
		if not locked:h.box(-54,12,108.*progress,2.5,tone)
		if relay:word(0,24,("[X]" if h.host.pad else "[V]")+"  破界接力",14,GOLD,1)
	else:word(0,0,("破界 "+clock(g.duo.window)+"   " if marked else "射程外   " if far else "")+range_text,16,GOLD if far or marked else tone,1,142.)
	place()
