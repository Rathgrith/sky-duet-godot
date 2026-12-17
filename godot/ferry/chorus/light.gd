extends RefCounted
## Render into the flight's existing depth-tested line and sprite batches.
## A beacon is made of the same points that drive the crossing test.
const SCARLET:=Color("ff174e")
const PEACH:=Color("ffa952")
const AQUA:=Color("1ef3e6")
const BLUE:=Color("2f6dfb")
const GOLD:=Color("ffb22c")
const SNOW:=Color("dbedff")

static func wings(g,s):
	var k:=smoothstep(.0,.98,s.age)
	var center:Vector3=s.actor.pos.lerp(s.aim,k)
	var up:Vector3=s.up
	var wing:Vector3=s.side
	var z:Vector3=s.axis
	var a:float=s.age
	for sign_ in [-1.,1.]:
		var x:Vector3=wing*sign_
		var base:Vector3=center+x*(s.GAP*k)+up*6.
		var flap:float=sin(2.6*a)*28.
		g.fx.orb(base,44.,Color(SCARLET,.45))
		for i in 7:
			var u:=i/6.
			var spread:float=(.29+.71*k)*(1.+sin(a*2.+u)*.04)
			var root:Vector3=base+up*lerpf(-136.,133.,u)*k
			var end:Vector3=root+x*(268.+309.*u)*spread+up*(lerpf(-117.,179.,u)+flap)*spread+z*(125.+93.*u)
			var arc:=up*(64.+19.*u)*spread
			var outer:=root
			var inner:=root
			var phase:=fposmod(a*.92+.43*u,1.)
			for j in range(1,10):
				var t:=j/9.
				var bend:=4.*t*(1.-t)
				var q:=root.lerp(end,t)+arc*(bend*(1.5-t))
				var edge:=q-up*(28.+7.*u)*bend*spread
				g.fx.streak(outer,q,7.2-4.8*t,SCARLET)
				g.fx.streak(inner,edge,4.2-2.3*t,Color(PEACH,.82))
				g.fx.streak(outer.lerp(inner,.5),q.lerp(edge,.5),22.*bend+2.,Color(SCARLET,.33))
				if j%2==0:g.fx.streak(q,inner,2.2,Color(PEACH,.54))
				if phase<=t and phase>t-1./9.:
					g.fx.orb(outer.lerp(q,phase*9.-j+1.),8.5,PEACH)
				outer=q
				inner=edge
			g.fx.orb(end,14.,Color(SCARLET,.73))
		var tip:Vector3=base+up*s.HALF_HEIGHT*k
		var heel:Vector3=base-up*s.HALF_HEIGHT*k
		g.fx.streak(tip,heel,3.4,PEACH)
		for n in [-1.,1.]:
			var p:Vector3=base+up*n*s.HALF_HEIGHT*k
			g.fx.streak(p,p-x*39.*k,2.8,AQUA)
			g.fx.streak(p,p-up*n*42.*k,2.8,AQUA)
		# Two luminous bars suggest the roll without filling the opening.
		var at:Vector3=center+(x*.84+up*sign_*.54)*73.*k
		g.fx.streak(at,at+(x*.84+up*sign_*.54)*44.,3.5,AQUA)
		g.fx.orb(at,14.,Color(AQUA,.63))

static func wave(g,s):
	var flat:=Vector3(s.axis.x,0.,s.axis.z).normalized()
	var beam:Vector3=s.side
	var center:=Vector3(g.pos.x,s.level,g.pos.z)
	var range_left:=clampf(s.left/3.6,.0,1.)
	var front:=center+flat*range_left*1710.
	var pressure:float=1.-smoothstep(.0,3.6,s.left)
	var tint:=AQUA if s.locked else BLUE
	for layer in 3:
		var point:Vector3=front+flat*layer*345.
		var last:Vector3=point
		for j in 33:
			var x:float=(j-16)*.0625
			var rise:=sin(x*13.+s.age*4.+layer)*41.+absf(x)*86.
			var p:=point+beam*x*2080.+Vector3.UP*rise-flat*x*x*910.
			if j:
				g.fx.streak(last,p,13.-layer*2.,Color(tint,.72-layer*.14))
				g.fx.streak(last-Vector3.UP*67.,p-Vector3.UP*67.,36.,Color(BLUE,.26))
			if j%2==0:
				var crest:=p
				var bend:float=.5+.5*cos(x*37.+s.age*4.)
				for n in range(1,6):
					var a:=n*.55
					var q:=p+beam*(1.-cos(a))*49.*bend+Vector3.UP*sin(a)*86.*bend
					g.fx.streak(crest,q,6.-n*.6,Color(AQUA,.61))
					crest=q
				g.fx.orb(crest,12.,Color(AQUA,.62))
			last=p
	# Fixed upper and lower edges of the threatened band.
	for dir in [-1.,1.]:
		var anchor:Vector3=center+flat*maxf(710.,1710.*range_left)+Vector3.UP*dir*s.rise
		for i in range(-8,8):
			var start:Vector3=anchor+beam*(135.*i)
			g.fx.streak(start,start+beam*83.,4.,Color(AQUA,.35+pressure*.5))
		if not s.locked:continue
		for i in 2:
			var arrow:Vector3=anchor+Vector3.UP*dir*(57.+fposmod(s.age*210.+i*81.,162.))
			for n in [-1.,1.]:
				g.fx.streak(arrow,arrow+beam*45.*n-Vector3.UP*dir*29.,5.2,Color(GOLD,.87 if s.escape==dir else .28))

static func _crystal(g,p:Vector3,axis:Vector3,right:Vector3,r:float,a:float,tint:Color):
	g.fx.orb(p,r*1.72,Color(tint,.3))
	g.fx.orb(p,r*.55,tint)
	for i in 6:
		var u:=right.rotated(axis,a+TAU*i/6.)*r
		var end:Vector3=p+u
		g.fx.streak(p,end,r*.073,tint)
		g.fx.orb(end,r*.125,tint)
		for n in [-1.,1.]:
			var crossbar:=u.rotated(axis,1.01*n)*.31
			g.fx.streak(p+u*.54,p+u*.54+crossbar,r*.048,tint)
			g.fx.streak(p+u*.38,p+u*.38+crossbar*.72,r*.036,tint)

static func flurry(g,s):
	var p:Vector3=s.aim
	var axis:Vector3=s.axis
	var side:Vector3=s.side
	var spin:float=s.age*.86
	var fade:=smoothstep(66.,515.,g.pos.distance_to(p))
	_crystal(g,p,axis,side,lerpf(33.,99.,fade),spin,GOLD)
	for i in 6:
		var last:Vector3=p+side.rotated(axis,i*TAU/6.+spin)*s.CATCH
		for j in 5:
			var q:Vector3=p+side.rotated(axis,i*TAU/6.+spin+(j+1)*.135)*s.CATCH
			g.fx.streak(last,q,5.5,Color(GOLD,.57))
			last=q
		var radial:=side.rotated(axis,i*TAU/6.-spin*.8)
		var tail:=p+radial*218.
		for j in 12:
			var k:float=(j+1)/12.
			var q:Vector3=p+axis*k*940.+radial.rotated(axis,k*1.03)*(218.+k*410.)
			g.fx.streak(tail,q,4.,Color(AQUA,.57*(1.-k)))
			if j==3 or j==9:
				_crystal(g,q,axis,side,22.+15.*k,-spin,SNOW)
			tail=q

static func returning(g,s,a:Vector3,b:Vector3,left:float):
	var t:=1.-left/.84
	var delta:=b-a
	var start:Vector3=a+delta*maxf(.0,t-.33)
	var end:Vector3=a+delta*t
	g.fx.streak(start,end,12.,AQUA)
	if s.last_id==2:_crystal(g,end,s.axis,s.side,85.,t*5.,AQUA)
	else:g.fx.orb(end,76.,AQUA)
	for i in 6:
		var lateral:Vector3=s.side.rotated(s.axis,i*TAU/6.+t*6.)
		g.fx.streak(start+lateral*96.,end,7.,Color(AQUA,.55))
