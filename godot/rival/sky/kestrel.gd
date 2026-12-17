extends "res://rival/sky/swoop.gd"
## Kestrel commits its burning echo to a single point in front of the
## player. Brake, change course, or move sideways before the ring closes.
const DIVE:=3.35
var radius:=120.
var jammed:=false
var cleared:=false
var attack_side:=1.

func setup(g,u):
	mount(g,u,false)

func _begin(g):
	launch(g,DIVE)
	attack_side=side
	jammed=false
	cleared=false
	radius=82. if g.human else 122.
	center=g.pos+g.velocity.limit_length(340.)*cast_time
	center.y=clampf(center.y,maxf(135.,g.sky.height_at(center.x,center.z)+90.),7100.)
	art.echo.show()
	g.sound.play("switch",-13.,.76)

func jam(g,u):
	if not live or not casting or jammed or g.down or g.cut or not u.alive:return
	if g.pos.distance_squared_to(center)>1180.*1180.:return
	jammed=true
	radius*=.54
	g.fx.orb(center,66.,Art.MINT)
	g.sound.play("pulse",-8.,1.16)

func hint(g,u)->String:
	if not live or not u.alive:return ""
	if recovery>0.:return "苍隼失衡　切换搭档"
	if not casting:return "苍隼　击破架势" if u.guard>0. else "苍隼　攻击本体"
	var prompt:="侧移" if g.human else "刹车或转向"
	if jammed:prompt="范围缩小"
	if _outside(g):prompt="保持航向"
	return "朱翼　%s %.1f"%[prompt,time_left]

func _outside(g)->bool:
	return (g.pos+g.velocity*time_left).distance_squared_to(center)>radius*radius*1.3

func _land(g,u,dt:float):
	var point:=impact_point(g,dt)
	cleared=point.distance_squared_to(center)>radius*radius
	end_cast(6.3)
	if cleared:
		escapes+=1
		expose(g,u,4.7,13.)
		g.announced("朱翼扑空    /    苍隼失衡",1.42)
	elif g.invulnerable<=0. and not g.duo.recall and g.clear_path(center,point):
		strikes+=1
		g.damaged(7.,"DIVE",center)
	g.sound.play("impact",-9.,.73)
	side=-side

func _render(g,u):
	var k:=1.-time_left/cast_time
	var flash:=1.-faded*2. if not casting else .0
	var strength:=smoothstep(.0,.27,k)*(.98 if casting else .96*(1.-flash))
	var safe:=cleared or (casting and _outside(g))
	var tint:=Art.MINT if safe else Art.EMBER
	art.ring(g,0,center,aim,radius*(1.+.52*flash),age,k,strength,safe)
	art.echo.visible=casting
	if casting:
		var d:=1.-smoothstep(.37,1.,k)
		var rise:=sin(PI*k)
		var wing:=33.*(1.-.42*k)
		var at:=center+aim*Vector3(attack_side*63.*d,142.*d+54.*rise,-187.*d)
		var b:=aim*Basis.from_euler(Vector3(-.16-.74*k,PI,attack_side*.44*d))
		art.echo.transform=Transform3D(b.scaled(Vector3.ONE*wing),at)
		art.ghost.albedo_color=Color(1.,1.,1.,strength*.84*smoothstep(47.,166.,at.distance_to(g.cam.position)))
		for i in 2:
			var s:=i*2.-1.
			var vane:Node3D=art.wings[i]
			vane.rotation.z=s*(.17+.19*sin(k*TAU)+.36*k*k)
			vane.rotation.y=-s*.48*k*k
			var tip:Vector3=art.echo.transform*(vane.transform*Vector3(4.48*s,1.12,1.74))
			var dir:Vector3=aim*Vector3(s*13.,63.,-136.)
			g.fx.orb(tip,18.,Color(Art.BRASS,.9*strength))
			g.fx._line(0,tip,tip+dir,4.,.1,Color(Art.EMBER,.74*strength),1.9)
		if k<.62 and g.visible_contact(at,u):
			var root:Vector3=u.pos+u.pos.direction_to(at)*32.
			g.fx._line(0,root,at,.13,1.52,Color(Art.BRASS,.29*strength),1.45)
	else:
		for i in 18:
			var a:=TAU*i/18.
			var direction:Vector3=aim.x*cos(a)+aim.y*sin(a)
			var at:Vector3=center+direction*radius*(.34+1.39*flash)
			g.fx._line(0,at,at-direction*radius*.47,4.1,.1,Color(tint,strength),1.56)

func advance(g,u,dt:float):
	if not prepare(g,u,dt):return
	if can_cast(g,u):_begin(g)
	if casting:
		var old:=time_left
		time_left-=dt
		if old>.84 and time_left<=.84:g.sound.play("lock",-12.,1.37)
		if time_left<=.0:_land(g,u,dt)
	if not live or g.down:return
	var arc:=M.bearing(g.pos-u.pos)
	var goal:=M.local(g.pos,arc,side*772.,347.+311.*sin(age*1.17),208.)
	if casting:
		var t:=smoothstep(.0,1.,1.-time_left/cast_time)
		goal=center+aim*Vector3(attack_side*(118.+272.*(1.-t)),613.*(1.-t)-84.,22.)
	steer(g,u,dt,goal,271. if casting else 232.,1.93)
	if casting or faded>0.:_render(g,u)
	else:art.hide()
	before=g.pos
	was_pilot=g.human
