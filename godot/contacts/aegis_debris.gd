extends RefCounted
## Guard chips have a world-space origin and inherit the carrier velocity
## only at contact. Never carry a stale reference to the destroyed target.
const MAX_HITS:=16
const STEEL=[Color("292937"),Color("90817b"),Color("3a4355")]
const GOLD=Color("ffbf44")
var hits:Array[Dictionary]=[]
var pieces:=0
var last:=-1.

func clear():
	hits.clear()
	pieces=0
	last=-1.

func hit(g,u,t:float,magic:bool,guarded:bool,spell:bool,own:bool,broken:bool,where,heavy:bool):
	if t<last:clear()
	var same:=0
	var eldest:=-1
	var replace:=-1
	for i in hits.size():
		var old:=hits[i]
		if old.id==u.slot and old.own==own:
			if not broken and (old.at==t or not heavy and t-old.at<=.046):return
			if old.at==t:
				replace=i
				break
			same+=1
			if eldest<0 or old.at<hits[eldest].at:eldest=i
		if not own and old.own:continue
		if replace<0 or old.priority<hits[replace].priority:replace=i
	if same>=(3 if own else 1):replace=eldest
	elif hits.size()<MAX_HITS and (replace<0 or hits[replace].at!=t or hits[replace].id!=u.slot or hits[replace].own!=own):
		replace=hits.size()
		hits.append({})
	if replace<0:return
	var center:Vector3=g.aim(u)
	var normal:Vector3=where-center if where is Vector3 else Vector3.ZERO
	if normal.length_squared()<.01:normal=g.pos-center
	normal=normal.normalized() if normal.length_squared()>.00001 else Vector3.UP
	var radius:=clampf(u.radius,4.,64.)
	var reach:=radius*.72
	if u.air:
		var slope:=normal.dot(u.body.basis.y)
		reach=radius*.51/sqrt(1.+11.*slope*slope)
	var phase:float=u.slot*.741+t*71.91+(0. if own else 1.47)
	var x:=(Vector3.RIGHT if absf(normal.y)>.96 else Vector3.UP).cross(normal).normalized()
	var along:=x.rotated(normal,phase*.34)
	var weak:=magic!=spell
	var star:bool=magic and spell and g.host.pilot==1
	var tint:=GOLD if star else Color("fe6eb3") if magic and guarded else Color("ff4660") if magic else Color("45dfff") if guarded else Color("ff8c38")
	hits[replace]={"at":t,"own":own,"id":u.slot,"normal":normal,"along":along,"side":normal.cross(along),
		"magic":magic,"star":star,"broken":broken,"heavy":heavy,"tint":tint,"phase":phase,
		"priority":t+(.27 if own else 0.)+(.16 if broken else 0.),
		"count":2 if not own else 7 if broken else 4 if heavy else 3 if weak else 5,
		"gain":(.44 if not own else .56 if weak else .91)*(.82 if guarded and not broken else 1.),
		"life":.38 if broken else .21 if not own else .326 if magic else .279,
		"start":center+normal*reach,"velocity":u.vel,"drag":5.5 if magic else 3.86,
		"speed":clampf(radius*3.56,52.,116.)*(1.21 if broken else 1.),
		"size":clampf(radius*.057,.71,1.94)*(.84 if heavy else 1.)}

func _point(h:Dictionary,axis:Vector3,t:float,phase:float)->Vector3:
	var travel:float=(1.-exp(-h.drag*t))/h.drag
	var p:Vector3=h.start+(h.velocity+axis)*travel
	if h.magic:
		var lift:float=(1.-exp(-9.*t))*t*h.speed
		p+=h.side*lift*.23*sin(phase+13.*t)
		p.y+=lift*.16
	else:p.y-=t*t*21.
	return p

func draw(g,t:float,ray:Vector3,quiet:bool):
	pieces=0
	if hits.is_empty():return
	if t<last:clear()
	last=t
	for i in range(hits.size()-1,-1,-1):
		var h:=hits[i]
		var age:float=t-h.at
		if age<0. or age>=h.life:
			hits.remove_at(i)
			continue
		_emit(g.fx,h,age,g.cam.position,ray,quiet)

func _emit(f,h:Dictionary,t:float,eye:Vector3,ray:Vector3,quiet:bool):
	var depth:float=(h.start-eye).dot(ray)
	if depth< -120. or depth>4900.:return
	var drift:=.54 if quiet else 1.
	var count:int=ceili(h.count*.5) if quiet else h.count
	for i in count:
		var phase:float=h.phase+2.39996*i
		var k:=.81+.19*cos(phase*3.14)
		var u:float=t/(h.life*k)
		if u>=1.:continue
		var speed:float=h.speed*(.83+.22*sin(phase*2.3))*drift
		var axis:Vector3=speed*(h.normal*(.58+.19*cos(phase))+h.along*(-.58 if i%2 else .89)*k+h.side*.41*sin(phase))
		var point:=_point(h,axis,t,phase)
		depth=(point-eye).dot(ray)
		if depth<9. or depth>4630.:continue
		var fade:=smoothstep(9.,49.,depth)*(1.-smoothstep(2310.,4630.,depth))
		var a:float=h.gain*(.56 if quiet else 1.)*fade*(1.-smoothstep(.19,1.,u))*(.42+.58*smoothstep(0.,.025,t))
		if a<.012:continue
		var spin:=phase+t*(14. if i%2 else -19.)*drift
		var width:=minf(depth*.0042,h.size*(.66+.42*k)*(1.-.31*u))
		var tint:Color=GOLD if h.broken and i%2 else h.tint
		pieces+=1
		if h.magic:
			var edge:=.42+.58*absf(cos(spin))
			var strip:bool=i%3==0 and not h.star
			f._sprite(2,point,width*(.68*edge if strip else 1.),Color(tint,.87*a),20. if h.star else 21.,1.28,2.18/edge if strip else edge,spin)
		else:f._sprite(2,point,width,Color(STEEL[i%3],a),12.,1.03,.18+.62*absf(sin(spin)),spin)
		if h.heavy:continue
		if not quiet and i%2==0:f._sprite(1,point,width*2.38,Color(tint,a*.16*(1.-u)),0.,0.)
		if t<=0.:continue
		var tail:=_point(h,axis,maxf(0.,t-(.031 if h.magic else .022)*k),phase)
		if (tail-eye).dot(ray)>=9.:f._line(0,point,tail,width*.39,width*.052,Color(tint,a*(1.-u)*.83),1.84)
