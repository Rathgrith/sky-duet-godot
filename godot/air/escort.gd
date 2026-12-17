extends RefCounted
const Diversion=preload("res://air/diversion.gd")
const Relief=preload("res://air/escort_fx.gd")
const M=preload("res://air/motion.gd")
const PASSES=[
	[[-980,-712,1320],[1340,-810,1930]],
	[[760,896,2160],[-515,707,2090]],
	[[-1960,342,-85],[1210,-330,-1680]]
]
var duration:=0.
var axis:=0.
var pressure:=0
var spawn:=0.
var alarm:=false
var flyouts:=[]
var relief=Relief.new()
var diversion=Diversion.new()

func start(g):
	diversion=Diversion.new()
	relief=Relief.new()
	axis=M.route(g.pos,M.bearing(g.front),"recon")
	duration=58. if g.phase==1 else 65.
	g.escort_left=duration
	g.wave_count=0
	pressure=0
	spawn=.65
	alarm=false
	var p:=M.local(g.pos,axis,-77,520*clampf(g.velocity.y/maxf(1,g.speed),-.32,.32)+7,610)
	p.y=clampf(p.y,1610,6990)
	var lead=g.new_unit("RECON",p,2,true,0)
	g.recon=lead
	lead.body.basis=M.attitude(axis)
	lead.vel=M.direction(axis)*88.
	if g.phase==4:
		lead.name_="TRANSPORT"
		for side in [-1,1]:
			var wing=g.new_unit("RECON",p,1,true,side)
			wing.name_="CRANE 02" if side<0 else "CRANE 03"
			g.convoy.append(wing)
		formation(lead,g.convoy,0.,0.)
	g.movie("entry",4.8,p,"RECON    /    侦察机抵达" if g.phase==1 else "CRANE    /    白鹤运输队")

func formation(lead,wings,t:float,away:float):
	var yaw:=M.bearing(-lead.body.basis.z)
	for u in wings:
		var s:float=u.site
		var phase:=t*.59+s*1.31
		var x:=s*(126+sin(phase)*7)*(1.+.19*smoothstep(0.,7.,away))
		var y:=-69.+5*s+5*cos(phase*.73)
		var z:=103.-21*s+8*sin(phase*.82)
		u.pos=M.local(lead.pos,yaw,x,y,-z)
		u.pos.y=maxf(46.,u.pos.y)
		u.body.basis=lead.body.basis*M.attitude(s*.039*cos(phase),-.029*sin(phase*.73),s*.055*cos(phase))
		u.vel=lead.vel
		u.hp=lead.hp

func arrive(g,count):
	var wave:int=g.wave_count
	g.wave_count+=1
	spawn=duration*.305
	for i in mini(2,3-count):
		var s:=1 if (wave+i)%2 else -1
		var p:Vector3
		if g.phase==1:
			p=M.local(g.recon.pos,axis+[0.,.97,2.63][wave],s*(1310+i*390),s*184,1250+i*370)
		else:
			var row=PASSES[wave][i]
			p=M.local(g.recon.pos,axis,row[0],row[1],row[2])
			p.y=clampf(p.y,1090,7080)
		var u=g.new_unit("BANDIT",p,0,false,i)
		u.raider=true
		var n:=1
		while g.enemies.any(func(other):return other.name_=="RAIDER %02d"%n): n+=1
		u.name_="RAIDER %02d"%n
		u.hp=156.
		u.health=u.hp
		u.radius=30.
		u.vel=p.direction_to(g.recon.pos)*139.
		u.body.basis=Basis.looking_at(u.vel.normalized(),Vector3.UP)
		if g.phase==4 and i==0: u.body.set_meta("sigil_kind",["mirror","wreath","fan"][wave])
		if g.phase==4 and wave==1 and i==0:diversion.begin(g,u,axis)
	if not g.target or not g.target.alive or (g.target.aux and g.selection.pinned!=g.target):g.selection.assist(g)

func step(g,dt:float):
	var lead=g.recon
	g.escort_left=maxf(0.,g.escort_left-dt)
	spawn-=dt
	var t:float=duration-g.escort_left
	var yaw:=axis+sin(t*.128)*.46
	var pitch:=.048*sin(t*.241)
	lead.vel=M.direction(yaw,pitch)*88
	lead.body.basis=M.attitude(yaw,pitch,-.17*cos(t*.128))
	lead.pos+=lead.vel*dt
	g.animate_traffic(lead,dt,0.,false)
	formation(lead,g.convoy,t,0.)
	diversion.advance(g,dt)
	for u in g.convoy: g.animate_traffic(u,dt,0.,false)
	var count:=0
	for u in g.enemies:
		if u.raider and u.alive: count+=1
	pressure=0
	if g.wave_count and not count:
		if g.wave_count==3:
			g.escort_left=0.
			return
		spawn=minf(spawn,.65)
	if spawn<=0. and g.wave_count<3 and g.escort_left>8.: arrive(g,count)
	for u in g.enemies:
		if not u.raider or not u.alive: continue
		u.drain=u.pos.distance_to(lead.pos)<635.
		var a:float=t*.41+u.site*2.1+u.phase
		var goal:=M.local(lead.pos,yaw,cos(a)*346,sin(a*2)*117,sin(a)*265)
		if diversion.live and u==diversion.source:
			u.drain=false
			goal=diversion.goal(lead,axis)
		var v:Vector3=((goal-u.pos)*1.43+lead.vel).limit_length(194.)
		var bank:=.53*sin(a)
		M.fly(u,v.normalized(),dt,bank,150.,v.length(),.45,3.9,4.5)
		var b:=M.attitude(M.bearing(u.vel),asin(clampf(u.vel.normalized().y,-1,1)),bank)
		u.body.basis=u.body.basis.slerp(b,1.-exp(-4.2*dt))
		g.animate_traffic(u,dt,bank,false)
		if u.drain:pressure+=1
	if pressure:
		lead.hp=maxf(0.,lead.hp-dt*mini(3,pressure)*1.48*[.60,1.,1.28][g.host.difficulty])
		if lead.hp<45 and not alarm:
			g.announced("护航目标告急    /    优先拦截红线敌机",3.)
			alarm=true

	relief.draw(g,lead,dt,pressure if g.escort_left>0. else 0)

# Start the visual climbing turn on the last clear, while the radio
# acknowledgement is still playing. Scoring stays on the section boundary.
func clear_lane(g):
	diversion.cancel(g)
	var lead=g.recon
	pressure=0
	flyouts.append({"lead":lead,"wings":g.convoy.duplicate(),"origin":lead.pos,"basis":lead.body.basis,
		"relief":relief,"diversion":diversion,"age":lead.body.time,"away":0.,"bend":.093 if g.phase==1 else -.093})

func leave(g):
	var lead=g.recon
	if not flyouts.any(func(f):return f.lead==lead):clear_lane(g)
	for u in g.convoy+[lead]:
		u.alive=false
		g.friends.erase(u)
	g.convoy.clear()
	var reward:=roundi(15.*lead.hp)
	g.score+=reward
	g.escorted+=1
	g.announced("ESCORT COMPLETE    +%d"%reward,2.8)

func fly_out(g,dt:float):
	for flight in flyouts.duplicate():
		flight.away+=dt
		var away:float=flight.away
		var lead=flight.lead
		if not lead.alive and (away>=26. or lead.pos.distance_to(g.pos)>5800):
			for u in flight.wings+[lead]: u.body.queue_free()
			flyouts.erase(flight)
			continue
		var turn:=minf(12.,away)
		var heading:=M.bearing(lead.vel)
		var pitch:=asin(clampf(lead.vel.normalized().y,-1.,1.))
		var yaw:float=heading+flight.bend*turn
		var radius:float=88.*cos(pitch)/flight.bend
		lead.pos=flight.origin+Vector3(radius*(cos(heading)-cos(yaw)),lead.vel.y*turn,radius*(sin(heading)-sin(yaw)))
		lead.pos+=M.direction(yaw,pitch)*88.*(away-turn)
		lead.pos+=Vector3.UP*88.*.19*(away*away/4.8 if away<2.4 else away-1.2)
		var bank:= -signf(flight.bend)*.31*(1.-smoothstep(11.4,13.2,away))
		lead.body.basis=flight.basis.slerp(M.attitude(yaw,pitch+.19,bank),smoothstep(0,2.4,away))
		formation(lead,flight.wings,flight.age+away,away)
		flight.diversion.shift(dt)
		for u in flight.wings+[lead]: g.animate_traffic(u,dt,bank,false)
		flight.relief.draw(g,lead,dt,0)
