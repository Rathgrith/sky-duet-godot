extends RefCounted
## Frozen, world-level camera rigs from photo.js. Offsets are measured in
## fractions of the finished print, even when it is cropped to a square.
const Aircraft=preload("res://aircraft.gd")
const SHADOW:=2
const WATER:=7
const SUMMIT:=10
const SUN:=4

# Far ridges move with a bounded parallax around the basin. Reproduce
# the summit bearing from bay-summit.js, not a fixed screen-space angle.
static func peak(center:Vector3)->Vector3:
	var radius:=20950.
	var offset:=1670.+1360.*(1.-smoothstep(15500.,23400.,radius))
	var offset_factor:=offset/Vector3(center.x,5750.,center.z).length()
	return Vector3(radius*sin(-.24)-center.x*offset_factor,5760.-center.y,
		-radius*cos(-.24)-center.z*offset_factor)

func snowy(book)->bool:
	if book.mode!="photo" or book.focus!=0 or not book.game.sky.harbor:return false
	var p:Vector3=book.subjects[0][0].position
	return smoothstep(23500.,26000.,Vector2(p.x,p.z+4600.).length())<.1

func city(book)->bool:
	return book.bay_subject!=null and book.subjects[book.focus][0]==book.bay_subject

func handles(book)->bool:
	return book.lens in [1,SHADOW,SUN,5,WATER,8,9,SUMMIT] or (book.lens==0 and city(book))

static func _angles(yaw:float,pitch:float)->Basis:
	return Basis(Vector3.UP,-yaw)*Basis(Vector3.RIGHT,pitch)

func _ratio(book)->float:
	return float(book.RATIOS[book.aspect]) if book.aspect else book.get_viewport().get_visible_rect().size.aspect()

const SPAN:=[21.4,18.1,19.1,15.45]
var fit_side:=-69.
var fitted:=-1

func over_water(g)->bool:
	if g.human or g.duo.recall:return false
	var p:Vector3=g.hero.position
	var level:float=g.sky.water_level
	return p.y>level and p.y-level<=32. and g.sky.height_at(p.x,p.z)<=level+.01

# The cloud volume is stored as vertically stacked slices, with the same
# wind, world offset and height range as the live cloud march.
func sample_cloud(sky,p:Vector3)->Vector2:
	var field:Image=sky.FIELD
	var w:=field.get_width()
	var layers:=field.get_height()/w
	var y:float=p.y-sky._lift
	if y<720. or y>=6420.:return Vector2(0.,1.)
	var deck:Vector2=sky._cloud.get_shader_parameter("deck")
	var wind:float=sky._wind
	var q:=Vector2(p.x,p.z)+deck+Vector2(9.,2.)*wind
	q=(q/26000.+Vector2(.5,.5))*w-Vector2(.5,.5)
	var h:=clampf((y-720.)/5700.*layers-.5,0.,layers-1.)
	var fog:=Vector2.ZERO
	for j in 2:
		var layer:=mini(floori(h)+j,layers-1)
		for i in 4:
			var x:=i&1
			var z:=i>>1
			var c:=field.get_pixel(posmod(floori(q.x)+x,w),posmod(floori(q.y)+z,w)+layer*w)
			var weight:=absf(1.-x-fposmod(q.x,1.))*absf(1.-z-fposmod(q.y,1.))*absf(1.-j-fposmod(h,1.))
			fog+=Vector2(c.r,c.g)*weight
	var opening:=smoothstep(720.,1500.,-sky._lift)*(1.-smoothstep(460.,1580.,p.y))
	return Vector2(maxf(0.,fog.x-.86*opening),lerpf(fog.y,.82,opening))

func hint(g)->String:
	if not g or g.human or g.duo.recall or g.detach>0. or g.return_t>0. or g.clearance.alert:return ""
	if over_water(g):return "映水"
	if g.sky._weather.z>.35:return ""
	var point:Vector3=g.hero.position
	var light:=sample_cloud(g.sky,point)
	if light.x>.21 or light.y<.67:return ""
	var sun:Vector3=g.sky.SUN.normalized()
	for d in [80.,120.,180.,240.,300.,360.]:
		var cloud:=sample_cloud(g.sky,point-sun*d)
		if cloud.x>.27 and cloud.y>.2:return "追影"
	return ""

func span(book)->float:
	var entry=book.subjects[book.focus]
	if entry[0]==book.game.pilot:return 2.
	if entry[0] is Aircraft.Unit and entry[0].index<4:return SPAN[entry[0].index]
	return entry[2]

func set_lens(book):
	fitted=-1
	book.zoom=1.
	book.orbit=Vector2.ZERO
	book.pan=Vector2.ZERO
	book.tilt=deg_to_rad(16.) if book.lens==SHADOW else 0.
	var person:bool=book.subjects[book.focus][0]==book.game.pilot
	match book.lens:
		WATER,SUMMIT:book.fov=34.
		SHADOW:book.fov=44. if person else 42.
		0:book.fov=42.
		SUN:book.fov=clampf(rad_to_deg(2.*atan(.075/(.654*_ratio(book)))),23.,85.)
		_:book.fov=33. if person and book.lens==1 else 44. if person else 39.

func _compose(book,angle:float)->Transform3D:
	var g=book.game
	var subject:Node3D=book.subjects[book.focus][0]
	var person:bool=subject==g.pilot
	var center:=subject.position
	var scale:=span(book)
	var height:float=center.y-g.sky.water_level
	var ratio:=_ratio(book)
	var axis:Basis
	var offset:Vector2
	var distance:float
	if book.lens==SUMMIT:
		var delta:=peak(center)
		var tall:=1.-clampf((ratio-.51)/.94,0.,1.)
		var aperture:=2.*tan(deg_to_rad(book.fov)*.5)
		var heading:=atan2(delta.x,-delta.z)+atan(aperture*minf(1.92,ratio)*(.195-.166*tall))
		var lift:=atan2(delta.y,Vector2(delta.x,delta.z).length())-atan(aperture*(.306-.042*tall))
		axis=_angles(heading,lift)
		distance=scale*(2.67 if person else 1.91)*maxf(1.,(.76 if person else 1.19)/ratio)
		offset=Vector2((.161 if person else .158)*(1.-.86*tall),-.046+.035*tall if person else .044+.057*tall)
	elif book.lens==0 and city(book):
		axis=_angles(-.275,.0073)
		distance=4516.*maxf(1.,.76/ratio)
		offset=Vector2.ZERO
	elif book.lens in [1,8,9,5]:
		var portrait:bool=person and book.lens==1
		var heading:float={1:-160. if portrait else -139.,8:-90.,9:41.,5:0.}[book.lens]
		var lift:float={1:-.081 if portrait else -.18,8:-.04,9:-.29,5:-1.52}[book.lens]
		axis=subject.basis.orthonormalized()*_angles(deg_to_rad(heading),lift)
		distance=scale*(2.79 if portrait else 2.03 if person else 2.05 if book.lens==5 else 1.51)
		distance*=maxf(1.,(.64 if person else .78 if book.lens==5 else 1.28)/ratio)
		offset=Vector2(0.,-.049 if person and book.lens!=5 else 0.)
	elif book.lens==SUN:
		var sun:Vector3=g.sky.SUN.normalized()
		var tall:=1.-clampf((ratio-.46)/.59,0.,1.)
		axis=_angles(atan2(sun.x,-sun.z)+(.067-.048*tall)*minf(1.95,ratio),asin(sun.y)-.068-.017*tall)
		distance=scale*(3.68 if person else 2.87)*maxf(1.,(.64 if person else 1.28)/ratio)
		offset=Vector2(.123,.112)
	elif book.lens==WATER:
		distance=maxf(scale*1.83,height*6.27)
		var heading:=atan2(-subject.basis.z.x,subject.basis.z.z)
		axis=Basis(Vector3.UP,-heading-deg_to_rad(angle))*Basis(Vector3.RIGHT,-.155)
		offset=Vector2(-signf(angle)*.028,-1.03*height/(2.*distance*tan(deg_to_rad(17.))))
		distance*=maxf(1.,1.36/ratio)
	else:
		var sun:Vector3=g.sky.SUN.normalized()
		var breadth:=minf(1.,ratio*.81)
		var back:=sun+Vector3.UP.cross(sun).normalized()*.31*breadth+Vector3.UP*.136*breadth
		axis=Basis.looking_at(-back.normalized(),Vector3.UP)
		distance=scale*(1.9 if person else 1.61)*maxf(1.,(.64 if person else 1.28)/ratio)
		offset=Vector2(-.107,.039)
	distance*=book.zoom
	var turn:Basis=axis*Basis(Vector3.UP,-book.orbit.x)*Basis(Vector3.RIGHT,book.orbit.y)
	var frame:Basis=turn*Basis(Vector3.BACK,book.tilt)
	var extent:=2.*distance*tan(deg_to_rad(book.fov)*.5)
	offset=(offset+book.pan).clamp(Vector2(-.46,-.46),Vector2(.46,.46))
	var eye:=center+turn.z*distance+frame*Vector3(-offset.x*ratio,offset.y,0.)*extent
	eye.y=maxf(eye.y,g.sky.height_at(eye.x,eye.z)+.55)
	return Transform3D(frame,eye)

func _clear(g,eye:Vector3,scale:float)->bool:
	for edge in [Vector3.ZERO,Vector3(0.,0.,-.49),Vector3(0.,0.,.45),Vector3(-.34,0.,.23),Vector3(.34,0.,.23)]:
		var tip:Vector3=g.hero.transform*(edge*scale)
		if not g.clear_path(tip,eye):return false
	return true

func frame(book):
	if book.lens==WATER and fitted!=book.aspect:
		fitted=book.aspect
		fit_side=-69.
		# Check both sides of the flight path. Avoid a pier between the
		# lens and the subject, not just collisions at the camera.
		if book.game.host.airspace==7:
			for angle in [-69.,69.,52.,-52.,87.,-87.,35.,-35.,109.,-109.,18.,-18.,135.,-135.,4.,-4.,166.,-166.]:
				if _clear(book.game,_compose(book,angle).origin,span(book)):
					fit_side=angle
					break
	book.camera.transform=_compose(book,fit_side)
	# The display viewport stays 16:9 and is cropped by Album._request_photo.
	var ratio:=_ratio(book)
	book.camera.fov=rad_to_deg(2.*atan(tan(deg_to_rad(book.fov)*.5)*maxf(1.,ratio/book.get_viewport().get_visible_rect().size.aspect())))
