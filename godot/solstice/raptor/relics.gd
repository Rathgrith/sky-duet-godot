extends SceneTree
## Original mechanical ornaments for the three Solstice models. Bake
## once with --headless --script res://solstice/raptor/relics.gd
const Forge=preload("res://magic/ordnance/forge.gd")
var k
var error:=OK

func new_shape(color:String,paint:String):
	k=Forge.new()
	k.setup(Color(color))
	k.colors.paint=Color(paint)

func save(id:String):
	var shape:Mesh=k.bake()
	var err:=ResourceSaver.save(shape,"res://solstice/raptor/"+id+".res",ResourceSaver.FLAG_COMPRESS)
	if err!=OK:error=err
	print(id,"  ",shape.get_faces().size()/3," tri  ",shape.get_aabb())

func panel(coords:Array,level:float,depth:float,material:String):
	var points:Array=[]
	for p in coords:points.append(Vector3(p[0],level,p[1]))
	k.plate(points,depth,material)

func _sunbird():
	# A pale swan's collar bears a small captive sun, large enough to read
	# between both shoulders from a chase camera.
	new_shape("ffcf51","e58922")
	k.rod(Vector3.ZERO,Vector3.UP*3.7,3.6,"dark",2.64,12)
	k.rod(Vector3.UP*1.5,Vector3.UP*2.67,4.03,"hull",3.57,12)
	k.ring(Vector3.UP*2.77,3.41,.165,"gold",Vector3(PI*.5,0,0))
	k.ring(Vector3.UP*3.46,2.86,.21,"glow",Vector3(PI*.5,0,0))
	for side in [-1.,1.]:
		for i in 3:
			var p:=Vector3(side*(2.+i*.65),1.34+i*.17,-2.+i*2.)
			var tip:=Vector3(side*(10.8+i*1.5),3.8+i*.82,4.+i*3.4)
			var spine:Vector3=tip.lerp(p,.27)+Vector3.BACK*1.74
			k.plate([p,tip,spine],.76,"hull")
			k.rod(p,tip,.33,"gold",.12,6)
			k.rod(spine,p,.22,"paint",.26,6)
			k.rod(spine,tip,.31,"glow",.13,6)
	save("collar")
	new_shape("ffd152","ca7327")
	for tilt in [0.,PI*.5]:
		k.ring(Vector3.ZERO,4.72,.284,"gold",Vector3(0.,tilt,0.))
		k.ring(Vector3.ZERO,4.3,.108,"glow",Vector3(0.,tilt,0.))
	for j in 12:
		var a:=float(j)*TAU/12.
		var v:=Vector3(cos(a),sin(a),0.)
		var side:=Vector3(-v.y,v.x,0.)
		var p:=v*4.72
		var tip:=p+v*(2.48 if j%3==0 else 1.16)
		k.plate([p-side*.76,tip,p+side*.76,p-v*.58],.53,"gold")
		k.rod(p,tip,.26,"glow",.095,6)
		k.egg(p,Vector3.ONE*.51,"paint")
		k.egg(p+Vector3.BACK*.32,Vector3.ONE*.29,"light")
	save("armillary")

func _mantis():
	# The paired jade blades pitch independently, with a swept empty space
	# between spine and edge visible against both clear and overcast sky.
	new_shape("55ffe0","138b88")
	panel([[-1.8,-1.1],[4.,-11.],[10.1,-20.],[9.2,-8.],[4.7,3.],[.8,4.]],0.,.83,"black")
	panel([[.8,-1.6],[4.4,-10.9],[9.74,-19.],[8.6,-8.1],[4.,2.7]],.395,.21,"paint")
	panel([[3.,-2.41],[4.8,-10.67],[8.95,-16.88],[6.77,-7.23]],.5,.12,"dark")
	panel([[.3,3.2],[4.,2.94],[9.44,-7.4],[11.,-7.],[10.1,-1.],[6.1,7.6]],.1,.61,"metal")
	panel([[3.67,4.6],[9.6,-5.],[9.,-.3],[6.1,6.8]],.414,.21,"paint")
	k.rod(Vector3(-1.,0.,.5),Vector3(10.,0.,-20.),.28,"hull",.17,6)
	k.rod(Vector3(2.8,.62,-8.8),Vector3(9.75,.48,-19.3),.194,"glow",.13,6)
	k.rod(Vector3(11.,0.,-7.),Vector3(6.1,0.,7.66),.23,"glow",.36,6)
	k.rod(Vector3(6.,.15,7.5),Vector3(2.6,.15,5.),.37,"light",.18,5)
	for i in 4:
		var p:=Vector3(3.03+i*.45,.65,-1.35-i*1.7)
		k.rod(p,p+Vector3(1.61,.04,-1.),.159,"metal",.16,6)
	k.rod(Vector3.DOWN*1.1,Vector3.UP*1.6,2.16,"metal",1.7,10)
	k.rod(Vector3.UP*1.58,Vector3.UP*1.95,1.49,"black",.93,10)
	k.ring(Vector3.UP*1.84,1.2,.19,"glow",Vector3(PI*.5,0,0))
	save("scythe")

func _corona():
	new_shape("ff5a16","b7111a")
	panel([[-1.,-.3],[-.55,-1.84],[1.54,-1.],[4.65,2.64],[6.8,7.95],[1.85,5.75]],.0,.45,"black")
	panel([[-.75,-.41],[-.44,-1.63],[1.36,-.86],[4.33,2.47],[6.56,7.58],[1.98,5.44]],.21,.089,"gold")
	panel([[-.56,-.38],[-.32,-1.37],[1.26,-.76],[4.14,2.58],[6.25,7.24],[2.07,5.32]],.26,.11,"paint")
	panel([[.39,.25],[1.83,1.1],[5.68,6.61],[2.37,4.96]],.33,.062,"dark")
	for i in 3:
		var p:=Vector3(1.88+i*.52,.35,1.89+i*.94)
		k.rod(p,p+Vector3(.86,0,-.32),.114,"gold",.057,6)
	k.rod(Vector3(-.72,.0,.0),Vector3(2.,.0,5.66),.172,"gold",.17,6)
	k.rod(Vector3(2.,.0,5.66),Vector3(6.78,0.,7.93),.226,"glow",.123,6)
	k.rod(Vector3(1.52,.0,-.98),Vector3(4.64,.0,2.68),.184,"glow",.13,6)
	k.rod(Vector3(4.64,.0,2.68),Vector3(6.8,.0,7.95),.166,"gold",.092,6)
	k.rod(Vector3(3.56,.352,4.85),Vector3(6.32,.24,7.49),.128,"light",.067,6)
	k.rod(Vector3.DOWN*.53,Vector3.UP*.59,.83,"metal",.77,10)
	k.rod(Vector3.UP*.55,Vector3.UP*.66,.68,"black",.47,10)
	k.ring(Vector3.UP*.61,.63,.096,"glow",Vector3(PI*.5,0,0))
	save("ember")

func _initialize():
	_sunbird()
	_mantis()
	_corona()
	quit(int(error!=OK))
