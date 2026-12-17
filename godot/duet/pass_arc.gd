extends RefCounted
## Same-side contacts within 130 ms share a head. Split and train use
## real time like the pilot's gesture. Graze ribbons use combat time.
const LIFE:=.59
const SLIP:=.66
var ribbons:Array[Dictionary]=[]
var seen:=0
var active:Dictionary={}
var latch:Dictionary={}
var origin:=Vector3.ZERO
var right:=Vector3.RIGHT
var up:=Vector3.UP
var aft:=Vector3.BACK
var lag:=Vector3.ZERO
var attachment:=Vector3.ZERO
var scarlet:=Color("ff2149").srgb_to_linear()
var coral:=Color("ff8c54").srgb_to_linear()
var honey:=Color("ffbc39").srgb_to_linear()
var ice:=Color("59ceff").srgb_to_linear()
var pearl:=Color("ffe0a0").srgb_to_linear()

func clear(g):
	seen=g.duo.serial
	ribbons.clear()
	active.clear()
	latch=g.rider.slip

func _add(event:Dictionary):
	for arc in ribbons:
		if (arc.side<0.)==(event.side<0.) and arc.human==event.human and event.at>=arc.at and event.at-arc.at<.13:
			arc.passes+=1
			return
	if ribbons.size()>=4:ribbons.pop_front()
	var arc:=event.duplicate()
	arc.passes=1
	ribbons.append(arc)

func _sample(u:float,sign_:float,phase:float,spread:float)->Vector3:
	var t:=1.-u
	var a:=t*3.95+phase
	var wave:=sin(t*3.14)
	return origin+right*(t*1.94+wave*(.085+spread*sin(a)))+up*(sign_*(t*.42+.49*wave+spread*wave*cos(a)))+aft*(t*-.65+.48*wave+spread*wave*sin(a))

func _trace(f,e:Dictionary,age:float,scale:float):
	var u:=age/LIFE
	var human:bool=e.human
	var star:bool=human and e.pilot==1
	var tint:Color=f.dye((0xffae21 if star else 0xff1740) if human else 0x25e7ef)
	var silk:Color=f.dye((0x53bfff if star else 0xffab4e) if human else 0x80aeff)
	var edge:Color=f.dye(0xffde82 if human else 0xaffff0)
	var sign_:=1. if e.high else -1.
	var phase:float=e.side*3.
	var power:=(1.+minf(.26,(e.passes-1)*.085))*(1.-smoothstep(.53,1.,u))
	if f.quiet:
		f.lamp(origin,.37*scale,edge,.38*f.clearance(origin,false)*power,3.,0.,1.3,.21)
		return
	var head:=1.-pow(1.-clampf(.12+age/.366,0.,1.),1.62)
	var tail:=clampf((age-.055)/.438,0.,1.)
	for j in 2:
		if tail>=head:break
		var prev:=.0
		var width:=.0
		var last:=Vector3.ZERO
		for k in 19:
			var v:=k/18.
			var p:=_sample(lerpf(tail,head,v),sign_,phase+j*3.14,.24 if j else .125)
			var a:float=f.clearance(p,false)*power*v*(.74 if j else 1.)
			var w:=scale*(.013 if j else .024)*(.12+.88*v)
			if k and prev>.005 and a>.005:
				var fade:=minf(a,prev)
				f.line(last,p,width,silk if j else edge,fade,1.28,w)
				if not j:f.line(last,p,4.8*width,tint,fade*.36,1.32,w*4.8)
			last=p
			prev=a
			width=w
	for i in (5 if human else 6):
		var t:=clampf((age+.055-i*.037)/.445 if human else head*(1.-.113*i)-.097+.39*tail,0.,1.)
		if t<=0. or t>=1.:continue
		var a:=phase+i*2.4+2.8*t
		var p:=_sample(t,sign_,a,.33 if human else .16)
		var fade:float=power*sin(3.14*t)*f.clearance(p,false)
		if fade<.01:continue
		if human and not i%2:
			f.card(p,(.089 if star else .053)*scale,tint,fade,8. if star else 13.,0.,1. if star else 2.14,a)
		elif human:f.lamp(p,.082*scale,edge,fade*.65,3.,0.,1.7,a)
		else:
			var col:Color=edge if i%3 else f.dye(0xffd680)
			f.card(p,(.022 if i%3 else .037)*scale,col,fade*.85,6.,0.,1.63,.19)
			f.lamp(p,.077*scale,col,fade*.43,3.,0.,1.36,.19)
		f.lamp(p,scale*(.19 if human else .11),tint,fade*(.25 if human else .14))
	var tip:=_sample(head,sign_,phase,.125)
	var glow:float=power*f.clearance(tip,false)
	var size:=scale*(.268 if human else .176)*(1.+.12*smoothstep(.56,.84,u))
	f.lamp(tip,size*1.37,tint,(.36 if human else .24)*glow)
	f.lamp(tip,size,edge,(.72 if human else .52)*glow,3.,0.,1.35,phase+u*.84)
	if star:f.card(tip,.124*scale,tint,glow*.95,8.,0.,1.,phase+u*2.7)

func _graze(f,g):
	if seen!=g.duo.serial:
		for e in g.duo.pass_events:
			if e.serial>seen:_add(e)
		seen=g.duo.serial
	if not ribbons:return
	if not g.duo.graze_run or g.detach>0. or g.return_t>0. or g.duo.recall or g.human and not g.magic.pivot.visible:
		ribbons.clear()
		return
	var q:Basis=g.rider.basis if g.human else g.hero.global_basis
	var scale:=1. if g.human else 5.4
	up=q.y*scale
	aft=q.z*scale
	for i in range(ribbons.size()-1,-1,-1):
		var e:=ribbons[i]
		var age:float=f.clock-e.at
		if age<0. or age>=LIFE or e.phase!=g.phase or e.human!=g.human or e.pilot!=g.host.pilot:
			ribbons.remove_at(i)
			continue
		var side:=-1 if e.side<0 else 1
		origin=g.magic.arms[0 if side<0 else 1][0].global_position if g.human else g.hero.to_global(g.Aircraft.wingtip(g.hero,side))
		right=q.x*side*scale
		_trace(f,e,age,scale)

func _split(f,s:Dictionary,age:float):
	if age>.32:return
	var u:=age/.32
	var opening:=1.-pow(1.-u,3.)
	var r:=.64+1.45*opening
	var color:=ice if s.star else scarlet
	var fade:=1.-smoothstep(.12,1.,u)
	for sign_ in [-1.,1.]:
		var prev:=.0
		var last:=Vector3.ZERO
		for i in range(-8,15):
			var v:=maxf(0.,i/14.)
			var tail:=maxf(0.,-i/8.)
			var a:float=s.angle+sign_*(.11+.52*opening+v*2.14)
			var radius:=r*(.79+.22*v)
			var p:Vector3=s.origin+s.x*cos(a)*radius+s.y*sin(a)*radius+s.dir*opening*(.93-1.62*v)+s.vacated*tail
			var alpha:float=f.clearance(p,true)*fade*(1.-v)*pow(1.-tail,2.)
			var glow:=minf(prev,alpha)
			if glow>.006:
				f.line(last,p,.086*(1.-v)+.009,color,glow*.45,1.46)
				f.line(last,p,.015,pearl,glow*.73,1.56)
			if not i and alpha>.01:
				f.card(p,.092,honey if s.star else coral,alpha*.78,8. if s.star else 13.,0.,1. if s.star else 2.25,a)
				f.lamp(p,.35,color,alpha*.17)
			last=p
			prev=alpha

func _sweep(s:Dictionary,u:float,band:float,release:float)->Vector3:
	var phase:=4.8*u-3.1*release
	var spread:=u*(.32+.32*release)
	var lift:=sin(phase)*(.29+.11*u)+(.23+release*.29)*u
	return attachment+lag*u*(.6+.4*u)-right*s.side*(u*(.87+.66*release)+.22*sin(3.7*u)+band*spread*.22)+up*(lift+band*spread*(.54 if s.star else .83))+aft*u*(.47+.24*cos(phase+band))

func _train(f,s:Dictionary,age:float,gain:float):
	var release:=age/SLIP
	var length:=.2+.8*smoothstep(0.,.13,age)
	var shed:=smoothstep(.29,SLIP,age)
	var tint:=honey if s.star else scarlet
	var trim:=ice if s.star else coral
	var fade:=gain*(1.-smoothstep(.22,SLIP,age))
	for j in (4 if s.star else 2):
		var band:=j-1.5 if s.star else -.73 if j else .44
		var prev:=.0
		var width:=.0
		var last:=Vector3.ZERO
		for i in 22:
			var t:=i/21.
			var p:=_sweep(s,lerpf(shed*.62,length,t),band,release)
			var alpha:float=fade*f.clearance(p,true)*smoothstep(0.,.14,t)*(1.-smoothstep(.52,1.,t))
			var w:=(.024 if s.star else .033 if j else .075)*(.4+sin(t*3.14))
			var a:=minf(prev,alpha)
			if a>.006:
				f.line(last,p,width,trim if j%2 else tint,a*(.56 if s.star else .62),1.47,w)
				if not j:f.line(last,p,width*.23,pearl,a*.67,1.6,w*.23)
			last=p
			prev=alpha
			width=w
	var n:=14 if s.star else 7
	for i in n:
		var seed_:=i*2.39996
		var t:=(i+.18)/n
		var u:=t*.76+.05+.36*release
		if u>length+.12:continue
		var p:=_sweep(s,u,sin(seed_)*(1.73 if s.star else .94),release)
		p+=(up*cos(seed_)+right*sin(seed_))*(.064+.44*release*release)
		var a:float=gain*f.clearance(p,true)*(1.-smoothstep(length-.1,length+.12,u))*(1.-smoothstep(.32+t*.38,1.,release))
		if a<.008:continue
		var phase:=seed_+release*(4.1 if i%2 else -3.23)
		if s.star:
			var color:=honey if i%3 else ice
			var r:=.074 if i%4 else .127
			f.card(p,r,color,a*.81,8.,0.,1.,phase)
			f.lamp(p,r*2.27,color,a*.14)
			f.line(p,p+right*s.side*(.07+u*.21)-lag*.074,.014,color,a*.57,1.65,.002)
		else:
			var w:=.49+.51*absf(cos(phase))
			var r:=.077+.027*(i%2)
			f.card(p,r*w,scarlet,a*.82,13.,0.,2.35/w,s.side*(.48+.58*sin(phase)+u*.71))
			f.lamp(p,r*2.55,scarlet,a*.14)

func draw(f,g):
	_graze(f,g)
	var slip:Dictionary=g.rider.slip
	if not is_same(latch,slip):
		latch=slip
		if slip and g.human:
			var b:Basis=g.rider.basis
			var start:Vector3=slip.get("pos",g.pos)
			var ray:Vector3=slip.get("point",start)-start
			active={"origin":start,"x":b.x,"y":b.y,"dir":slip.get("dir",g.duo.dash_dir),"star":f.pilot==1,"side":slip.side,
				"vacated":ray.limit_length(6.),"angle":atan2(ray.dot(b.y),ray.dot(b.x)),"at":g.time,"phase":g.phase}
	if not active:return
	var age:float=g.time-active.at
	if age<0. or age>=SLIP or not g.human or active.phase!=g.phase:
		active.clear()
		return
	if not f.quiet:_split(f,active,age)
	var q:Basis=g.rider.basis
	right=q.x
	up=q.y
	aft=q.z
	var body:Vector3=g.pilot.global_position
	if active.star and g.pilot.broom and g.pilot.broom.visible:
		attachment=g.pilot.broom.to_global(Vector3(0,.145,1.29))
	else:attachment=body-right*active.side*.38-up*.08
	lag=active.origin-body
	var d:=lag.length()
	if d>.001:lag*=1.75*tanh(d/1.75)/d
	var depth:=lag.dot(f.sight)
	lag+=f.sight*(clampf(depth,-.88,1.58)-depth)
	_train(f,active,age,.52 if f.quiet else 1.)
