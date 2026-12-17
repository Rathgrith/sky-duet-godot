extends RefCounted
## Distances are measured along the two rounded corners of the apron.
## A wave is dispatched from its own bay, never from the camera position.
var garages:=[]
var paths:=[]
var waves:=0
# Only siege garages register bays. Counts advance when the replacement
# actually rolls out, so cancelling a queued job preserves that bay's credit.
const BAY_CREDIT:=140
var _issued:Dictionary={}

func _init():
	for i in 12:
		var x:float=[-159.,-64.,64.,159.][i%4]
		var z:float=-90.-90.*floorf(i/4.)
		var side:=signf(x)
		var u:=absf(x)
		var bend:=z+40.
		var pts:=[Vector4(0,-27,0,0)]
		_point(pts,0.,bend+15.,0.)
		for j in range(1,10):
			var a:=j*PI/18.
			_point(pts,side*15.*(1.-cos(a)),bend+15.-15.*sin(a),-side*a)
		_point(pts,side*(u-15.),bend,-side*PI*.5)
		for j in range(1,10):
			var a:=j*PI/18.
			_point(pts,side*(u-15.+15.*sin(a)),bend-15.+15.*cos(a),side*(a-PI*.5))
		_point(pts,x,z,0.)
		paths.append(pts)

func _point(points,x:float,z:float,heading:float):
	var prev:Vector4=points.back()
	points.append(Vector4(x,z,heading,prev.w+Vector2(x-prev.x,z-prev.y).length()))

func siege_value(garage,parking:int,base:int,depart:bool)->int:
	if not _issued.has(garage):
		var bays:=PackedByteArray()
		bays.resize(paths.size())
		_issued[garage]=bays
	if not depart:return base
	var counts:PackedByteArray=_issued[garage]
	counts[parking]=mini(3,counts[parking]+1)
	match counts[parking]:
		1:return base
		2:return maxi(10,roundi(base/40.)*10)
	return 0

func reserve(garage)->int:
	if not _issued.has(garage):return 0
	return _issued[garage].count(0)*BAY_CREDIT

func loss(g,u,age:float):
	if u.kind=="HANGAR":
		# The ordinary destruction award has already paid the forecast.
		var credit:=reserve(u)
		_issued.erase(u)
		if credit>0 and g.ridge.points<g.quota and not g.cut and g.message_time<=0.:
			g.announced("截获车库补给    /    含储备 +%d"%credit,1.7)
		u.spawns=0
		u.depart=INF
		g.resupply=g.resupply.filter(func(job):return job[0]!=u)
		return
	var garage=u.depot
	if not garage or not garage.alive or garage.spawns<=0 or garage.offline: return
	var due:=age+(14. if g.host.assault==0 else 23.)+float(u.parking%3)
	g.resupply.append([garage,u.parking,due])
	if garage.depart==INF: garage.depart=due

func _drive(u,elapsed:float):
	var path=paths[u.parking]
	var length:float=path.back().w
	var phase:float=clampf(elapsed/(length/34.+1.),0.,1.)
	var heading:float=u.depot.heading
	if phase>=1.:
		u.drive=-1.
		u.pos=u.station
		u.body.rotation.y=heading
		u.vel=Vector3.ZERO
		return
	var s:float=(phase*phase/.2 if phase<.1 else .9-pow(1.-phase,2.)/.2 if phase>.9 else phase-.05)*length/.9
	var index:=1
	while index<path.size()-1 and path[index].w<s: index+=1
	var a:Vector4=path[index-1]
	var b:Vector4=path[index]
	var k:=a.lerp(b,(s-a.w)/(b.w-a.w))
	u.pos=u.depot.pos+Basis(Vector3.UP,heading)*Vector3(k.x,0,k.y)
	u.body.rotation.y=heading+k.z
	var speed:=clampf(minf(phase,1.-phase)*10.,0.,1.)*length/(length/34.+1.)/.9
	u.vel=-u.body.basis.z*speed

func advance(g,age:float):
	for garage in garages:
		if not garage.alive or garage.offline: continue
		if garage.depart<=age and garage.spawns>0:
			var pending=[]
			for job in g.resupply:
				if job[0]==garage: pending.append(job)
			garage.depart=INF
			if pending:
				var order=pending.pop_front()
				g.resupply.erase(order)
				var car=g.add_car(garage,order[1],true)
				car.drive=age
				waves+=1
				garage.opened=age
				if g.host.assault!=0: garage.spawns-=1
				if not garage.spawns:
					for job in pending: g.resupply.erase(job)
				elif pending:
					garage.depart=maxf(pending[0][2],age+(4.7 if g.host.assault==0 else 7.1))
		garage.dispatch=maxf(1.-smoothstep(.1,1.2,garage.depart-age),1.-smoothstep(1.4,2.35,age-garage.opened))
	for u in g.enemies:
		if u.depot and u.drive>=0.: _drive(u,age-u.drive)
