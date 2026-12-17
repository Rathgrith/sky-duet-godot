extends RefCounted
## Braided cable with a moving twist of light. The bright arc around the
## hook is visible in cockpit view even when the hunter is off screen.
const GOLD=Color("ffad30")
const SEA=Color("50fff0")
const ICE=Color("dcfffc")

static func glint(g,p:Vector3,t:float):
	var side:Vector3=g.planar(p-g.pos).cross(Vector3.UP)
	var start:=p+side*(830.-minf(1.,t/3.75)*830.)+Vector3.UP*sin(t*.84)*435.
	for s in [-1.,1.]:
		var q:Vector3=start+s*side*36.
		g.fx.streak(q,q+side*310.+Vector3.UP*43.,4.,GOLD)
		g.fx.orb(q,15.+6.*cos(t*5.),ICE)

static func _wire(g,p:Vector3,z:Vector3,c:Color,k:float,slack:float):
	var v:=p
	var width:=clampf(g.pos.distance_to(p)*.00125,.55,5.)
	for i in range(1,19):
		var f:=i/18.
		var bend:=sin(f*PI)
		var q:=p.lerp(z,f)+Vector3.UP*bend*(slack+12.*sin(k*4.-f*13.))
		var pulse:=fposmod(f-k*.73,1.)
		g.fx.streak(v,q,width*(1.6 if pulse<.14 else .65),c.lerp(ICE,.77 if pulse<.14 else .0))
		v=q

static func rush(g,p:Vector3,z:Vector3,t:float):
	var at:=p.lerp(z,smoothstep(.0,1.34,t))
	_wire(g,p,at,SEA,t,105.)
	g.fx.orb(at,32.,ICE)
	for s in [-1.,1.]:
		var wing:Vector3=at+g.cam.global_basis.x*154.*s
		g.fx.streak(wing,at,5.,SEA)

static func draw(g,a):
	var actor=a.actor
	var end:Vector3=actor.body.global_transform*(a.Fisher.SOCKET*Vector3(-a.side,1.,1.))
	var active:bool=a.phase in [a.Phase.CAST,a.Phase.CATCH]
	_wire(g,end,a.target,GOLD,a.elapsed,245.)
	if not active:return
	var live:bool=a.phase==a.Phase.CATCH
	var col:=SEA if live else GOLD
	var at:Vector3=a.hook
	var range_:float=g.pos.distance_to(at)
	var r:=clampf(range_*.026,3.,57.)
	end=actor.body.global_transform*(a.Fisher.SOCKET*Vector3(a.side,1.,1.))
	_wire(g,end,at,col,a.elapsed,70.)
	if range_<30.:return
	var axis:Basis=g.cam.global_basis
	var up:=axis.y
	var right:=axis.x
	var spin:float=a.elapsed*2.3
	g.fx.orb(at,r*.24,ICE)
	for arm in 3:
		var angle:=spin+TAU*arm/3.
		var v:=at+(right*cos(angle)+up*sin(angle))*r*.25
		for j in range(1,11):
			var u:=j*.1
			var az:=angle+2.45*u
			var foot:=at+(right*cos(az)+up*sin(az))*r*(.25+.62*sin(2.41*u))
			g.fx.streak(v,foot,r*(.118-.065*u),ICE if j==10 else col)
			v=foot
		g.fx.streak(v,at+(v-at)*.70,.071*r,ICE)
