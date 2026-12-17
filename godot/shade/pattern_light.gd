extends RefCounted
## The paper is a single batch of folded, two-sided charms. All luminous
## geometry is rebuilt in the normal frame pool, with no deferred bursts.
const INK=preload("res://shade/pattern_ink.gdshader")
const STREAM=preload("res://shade/pattern_stream.gdshader")
const RED:=Color("ff1548")
const CORAL:=Color("ff8961")
const CREAM:=Color("fff4d0")
const MINT:=Color("88fbe6")
const LILAC:=Color("a467ff")
const PURPLE:=Color("7325f5")
const GOLD:=Color("ffbf32")
var cards:MultiMeshInstance3D
var count:=0
var ribbon:MeshInstance3D

func hide_cast():
	if is_instance_valid(cards):cards.hide()
	if is_instance_valid(ribbon):ribbon.hide()

func clear():
	if is_instance_valid(ribbon):
		ribbon.hide()
		ribbon.queue_free()
	ribbon=null
	if is_instance_valid(cards):
		cards.hide()
		cards.queue_free()
	cards=null
	count=0

func _setup(g):
	var mat:=ShaderMaterial.new()
	mat.shader=INK
	mat.render_priority=3
	var page:=QuadMesh.new()
	page.size=Vector2.ONE
	page.subdivide_depth=7
	page.subdivide_width=1
	page.material=mat
	var m:=MultiMesh.new()
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.use_custom_data=true
	m.instance_count=96
	m.visible_instance_count=0
	m.mesh=page
	m.custom_aabb=AABB(Vector3.ONE*(-44000.),Vector3.ONE*88000.)
	cards=MultiMeshInstance3D.new()
	cards.name="FlutteringCharms"
	cards.multimesh=m
	cards.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.fx.add_child(cards)

func _page(p:Vector3,b:Basis,width:float,a:float,alpha:float):
	var shape:=b.scaled_local(Vector3(width,width*2.45,width))
	cards.multimesh.set_instance_transform(count,Transform3D(shape,p))
	cards.multimesh.set_instance_custom_data(count,Color(a,.5+.5*sin(a),alpha,1.))
	count+=1

static func _disc(g,center:Vector3,x:Vector3,y:Vector3,r:float,ink:Color,t:float,weight:=2.8):
	var last:=center+x*cos(t)*r+y*sin(t)*r
	for j in 36:
		var a:=t+TAU*(j+1)/36.
		var p:=center+x*cos(a)*r+y*sin(a)*r
		if j%6!=5:g.fx.streak(last,p,weight,ink)
		last=p

static func _flare(g,point:Vector3,x:Vector3,y:Vector3,r:float,a:float,ink:Color):
	var last:=point+x*cos(a)*r+y*sin(a)*r
	for i in range(1,11):
		var ray:=a+TAU*i*.1
		var p:=point+(x*cos(ray)+y*sin(ray))*r*(.45 if i%2 else 1.)
		g.fx.streak(last,p,r*.09,ink)
		last=p
	g.fx.orb(point,r*.66,Color(ink,.72))

func paper(g,u,s):
	if not cards:_setup(g)
	count=0
	var t:float=s.age
	var exit:=smoothstep(5.8,6.58,t)
	var fade:=smoothstep(.0,.43,t)*(1.-exit)
	if fade<.001:
		cards.hide()
		return
	cards.show()
	var panel:Vector3=s.center+s.facing*s.PANEL
	var b:=Basis(s.side,s.up,-s.facing)
	var travel:=smoothstep(1.54,4.1,t)
	var clamp_in:=smoothstep(4.12,5.8,t)
	var open:float=s.gap+375.*(1.-clamp_in)
	var org:Vector3=u.pos
	var right:Vector3=s.side
	var up:Vector3=s.up
	if t<4.1:
		var r:=128.-59.*travel
		for i in 12:
			var angle:=TAU*i/12.+t*1.38
			var ray:=right*cos(angle)+up*sin(angle)
			var p:=org+ray*(r+13.*sin(t*4.+i*PI))
			_page(p,b.rotated(s.facing,PI*.5-angle),21.,t*6.+i,fade*(1.-travel))
			g.fx.orb(p,17.,Color(RED,.6*(1.-travel)))
		_disc(g,org,right,up,r*.69,Color(CORAL,.8*(1.-travel)),t*.8)
	if s.visible:
		for n in [-1.,1.]:
			var x:Vector3=right*n
			# White rails bound the safe lane even during the final squeeze.
			var rim:Vector3=panel+x*s.gap
			for z in [-1.,1.]:
				var corners:Vector3=rim+up*s.TALL*z
				g.fx.streak(rim,corners,3.7,Color(CREAM,fade*.87))
				g.fx.streak(corners,corners-x*54.,4.4,Color(MINT,fade))
				for j in 5:
					var q:Vector3=corners-s.facing*j*145.
					g.fx.streak(q,q+s.facing*90.,2.5,Color(CREAM,.61*fade))
			for row in 4:
				for col in 8:
					var k:=row*8+col
					var angle:float=t*1.25+n*(k*.32+1.7)
					var ray:=right*cos(angle)+up*sin(angle)
					var raw:Vector3=org+ray*167.
					var row_y:=float(row-1.5)*113.+11.*sin(t*4.+col*.6)
					var d:=col*70.+46.
					var p:Vector3=panel+x*(open+d)+up*row_y+s.facing*(19.*sin(t*3.1+col)+d*.14)
					var delay:=smoothstep(1.6+col*.065,3.95+row*.17,t)
					p=raw.lerp(p,delay)+x*(305.*sin(delay*PI)+exit*290.)
					p+=up*(sin(delay*PI)*175.*cos(k)+exit*172.*sin(k))
					var roll:float=.18*sin(t*4.+col)+n*(.24*(1.-clamp_in)+exit*.9)
					var pose:=b.rotated(s.facing,lerp_angle(angle,roll,delay)).rotated(up,.37*sin(angle))
					var alpha:=fade*smoothstep(1.46,2.44,t)
					_page(p,pose,lerpf(8.,35.,delay),t*6.+k,alpha)
					g.fx.streak(p,p+x*82.+s.facing*24.,7.,Color(RED,alpha*.72))
					g.fx.orb(p,39.,Color(RED,alpha*.25))
			if t>4.4:
				var q:Vector3=panel+x*open
				g.fx.streak(q-up*s.TALL,q+up*s.TALL,8.,Color(RED,.93*fade))
				for j in 7:
					var p:Vector3=q+up*(j-3)*72.
					g.fx.orb(p,18.,Color(CORAL,fade*.85))
				# Project streams back from the paper towards the encounter
				# plane, leaving the white interval completely open.
				var reach:=smoothstep(4.4,5.8,t)
				for j in 7:
					var p:Vector3=q+x*(42.+j*78.)
					var end:Vector3=p-s.facing*reach*(s.PANEL+s.DEPTH)
					if g.clear_path(p,end):
						g.fx.streak(p,end,5.,Color(RED,.37*reach*fade))
						var spark:=p.lerp(end,fposmod(j*.37+t*1.48,1.))
						g.fx.orb(spark,11.,Color(CORAL,fade*.76))
	cards.multimesh.visible_instance_count=count

func _ribbon(g,point:Vector3,delta:Vector3,radius:float,burn:float):
	if not ribbon:
		var sheet:=QuadMesh.new()
		sheet.size=Vector2.ONE*2.
		ribbon=MeshInstance3D.new()
		ribbon.name="StarColumn"
		ribbon.mesh=sheet
		var shader:=ShaderMaterial.new()
		shader.shader=STREAM
		shader.render_priority=5
		ribbon.material_override=shader
		ribbon.custom_aabb=AABB(Vector3.ONE*-3520.,Vector3.ONE*7040.)
		ribbon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.fx.add_child(ribbon)
	var mat:=ribbon.material_override as ShaderMaterial
	ribbon.position=point
	mat.set_shader_parameter("span",delta)
	mat.set_shader_parameter("half_width",radius*1.43)
	mat.set_shader_parameter("strength",burn)
	ribbon.show()

func stars(g,u,s):
	if ribbon:ribbon.hide()
	var t:float=s.age
	var fade:=smoothstep(.0,.66,t)*(1.-smoothstep(7.1,7.64,t))
	if fade<.001:return
	var right:Vector3=s.side
	var up:=Vector3.UP
	var axis:Vector3=s.facing
	var shift:=smoothstep(1.65,4.45,t)
	var org:Vector3=u.pos
	var size:float=83.+s.power*112.
	var point:Vector3=org.lerp(s.beam,shift) if s.visible else org
	if s.visible:
		g.fx.streak(org,point,4.,Color(PURPLE,.48*fade))
		# The dotted plane remains fixed at the captured altitude. The
		# gold and violet marks indicate which side begins the sweep.
		for j in 24:
			var p:Vector3=s.center+right*(j/12.-1.)*s.WIDTH
			var q:Vector3=p+axis*s.SPAN
			g.fx.streak(q,q+right*53.,6.,Color(LILAC,.75*fade))
			if j%4==0:
				g.fx.streak(p-axis*510.,q,3.,Color(PURPLE,.42*fade))
				for dir in [-1.,1.]:
					var a:Vector3=p+axis*645.+up*dir*s.radius
					g.fx.streak(a,a+right*113.,4.,Color(GOLD,.68*fade))
			if j%3==0:
				_flare(g,q,right,up,41.,t,GOLD)
		for n in [-1.,1.]:
			var q:Vector3=s.center+axis*850.+up*n*(s.radius+95.)
			for dir in [-1.,1.]:
				g.fx.streak(q,q+right*dir*54.-up*n*34.,7.,Color(MINT,fade))
	_disc(g,point,right,up,size*1.12,Color(PURPLE,fade),t*1.5,5.9)
	_disc(g,point,right,up,size*.91,Color(GOLD,fade),-t*1.1,3.8)
	_flare(g,point,right,up,size*.85,t*1.5,Color(GOLD,fade))
	for i in 7:
		var a:=t*1.34+i*TAU/7.
		var p:=point+(right*cos(a)+up*sin(a))*size*1.17
		_flare(g,p,right,up,19.+11.*shift,t*1.82,Color(LILAC,fade))
	if not s.visible or not s.fired:return
	var burn:=fade*(1.-smoothstep(7.1,7.48,t))
	if burn<.001:return
	# All ribbons and sparkles stop at the same clipped endpoint.
	var tip:Vector3=s.tip
	# Stop the additive trails short of the eye when crossing the camera.
	var delta:Vector3=tip-point
	var look:Vector3=-g.cam.global_basis.z
	var behind:=look.dot(delta)
	if behind<-.01:
		var t_near:=clampf((look.dot(g.cam.global_position-point)+58.)/behind,.0,1.)
		tip=point+delta*t_near
	var length:float=s.beam.distance_to(tip)
	if length<1.:return
	_ribbon(g,point,tip-point,s.radius,burn)
	for j in 4:
		var edge:Vector3=right.rotated(axis,TAU*j*.25+t*3.18)*s.radius
		var last:=point+edge
		for i in range(1,49):
			var k:=1.-pow(1.-i/48.,2.)
			var p:=point.lerp(tip,k)+edge.rotated(axis,k*length*.0027)
			var pulse:float=burn*smoothstep(110.,350.,look.dot(p-g.cam.global_position))*(1.-smoothstep(.82,1.,k))
			g.fx.streak(last,p,4.8,Color(LILAC if j%2 else GOLD,pulse*.77))
			if i%12==0:g.fx.orb(p,13.,Color(CREAM,pulse*.59))
			last=p
