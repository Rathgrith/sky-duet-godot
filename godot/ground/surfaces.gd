extends RefCounted
## Broad-phase cells cover each whole patrol orbit and each vehicle yard.
## The live transform of a hull, door apron or moving vehicle only needs
## inspection when a low-flying probe actually enters its cell.
const CELL:=440.
var patrol:Dictionary={}
var courts:Dictionary={}
var motor

func _index(table:Dictionary,item,at:Vector3,radius:float):
	for x in range(floori((at.x-radius)/CELL),floori((at.x+radius)/CELL)+1):
		for z in range(floori((at.z-radius)/CELL),floori((at.z+radius)/CELL)+1):
			var cell:=Vector2i(x,z)
			if not table.has(cell):table[cell]=[]
			table[cell].append(item)

func setup(g):
	for boat in g.ridge.river.vessels.values():
		_index(patrol,boat,boat.u.sail[0],219.)
	motor=g.ridge_fall.motor
	for garage in motor.depots:
		_index(courts,garage,garage.at.origin,400.)

func _deck(p:Vector3,boat,t:float)->float:
	var delta:Vector3=p-boat.origin
	if absf(delta.x)>76. or absf(delta.z)>76.:return -INF
	var c:=cos(float(boat.heading))
	var s:=sin(float(boat.heading))
	var u:=absf(delta.x*c-delta.z*s)
	var v:float=absf(delta.x*s+delta.z*c)/boat.size.y
	var beam:float=boat.size.x
	if v>=.5 or u>beam*minf(.5,1.65-v*3.2):return -INF
	var rise:float=boat.size.z if v<.16 and u<beam*.26 else boat.u.eye*.76
	if boat.lost>=0.:rise*=1.-smoothstep(.1,4.3,t-boat.lost)
	return boat.origin.y+rise

func _yard(p:Vector3,garage)->float:
	var u=garage.contact
	var local:Vector3=garage.at.affine_inverse()*p
	if absf(local.x)>184. or local.z>35. or local.z< -290.:return -INF
	var h:=-INF
	var grade:float=garage.at.origin.y
	if absf(local.x)<46. and absf(local.z)<35.:h=grade+(34. if u.alive else 6.)
	for index in 12:
		var slot=motor.cars.get(12*u.yard+index)
		if not slot:continue
		var delta:Vector3=p-slot.at.origin
		if delta.x*delta.x+delta.z*delta.z>275.:continue
		var basis:Basis=slot.at.basis
		if absf(delta.dot(basis.x))<9. and absf(delta.dot(basis.z))<13.5:
			h=maxf(h,grade+(14. if slot.contact.alive else 3.))
	return h

func height(p:Vector3,t:float)->float:
	var cell:=Vector2i(floori(p.x/CELL),floori(p.z/CELL))
	var top:=-INF
	if patrol.has(cell):
		for boat in patrol[cell]:top=maxf(top,_deck(p,boat,t))
	if courts.has(cell):
		for garage in courts[cell]:top=maxf(top,_yard(p,garage))
	return top
