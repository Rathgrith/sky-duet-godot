extends RefCounted
## A contact can be heard and spotted before it becomes a combat actor.
## Repeated mission ticks ask about the same approach, never spawning twice.
const ALERT={1:"stormTrace",3:"iceTrace",4:"sunTrace"}
const CALL={1:"stormHello",3:"iceHello",4:"sunHello"}
const TINT={0:Color("ffbb6d"),1:Color("b8a1ff"),3:Color("8bf6eb"),4:Color("ffd885")}
const LEAD=4.8
var sector:=-1
var hint:=Vector3.ZERO
var age:=0.
var length:=LEAD
var shown:={}
var ping:=0
var echoes:Array[Vector3]=[]

func begin(g,id:int,p:Vector3)->bool:
	if shown.has(id):return false
	if sector==id:return age+.00001<length
	sector=id
	age=0.
	length=LEAD
	ping=0
	hint=p
	echoes.clear()
	if id!=0:
		var key:String=ALERT[id]
		if g.sound.available(key):
			g.sound.spoken.clear()
			g.sound.say(key)
			g.calls.seen[key]=true
			length=maxf(LEAD,g.sound.airtime(key)+maxf(g.sound.duration,0.)+.25)
	return true

func reveal(g,id:int):
	if shown.has(id):return
	shown[id]=true
	sector=-1
	echoes.clear()
	if id==0:return
	var key:String=CALL[id]
	if g.sound.available(key):
		g.sound.spoken.push_front(key)
		g.calls.seen[key]=true

func advance(g,dt:float):
	if sector<0 or g.down or g.cut:return
	age+=dt
	if ping<3 and age>=[.12,1.9,3.61][ping]:
		g.sound.play("move",-14.+float(ping),.76+.21*ping)
		ping+=1
	if sector!=0:_trace(g)

# Skyfall has three real aircraft departing the deck. Keep the search
# marks on the visible flight until its combat actors take over.
func track_departure(g):
	var jets:Array=g.bastion.escape
	hint=jets[0].pos
	if not begin(g,0,hint):return
	echoes.clear()
	for j in jets:echoes.append(j.pos)

func _trace(g):
	echoes.clear()
	var col:Color=TINT[sector]
	var k:float=clampf(age/length,0.,1.)
	var horizontal:Vector3=g.planar(hint-g.pos)
	var side:Vector3=horizontal.cross(Vector3.UP)
	var strength:float=smoothstep(0.,.35,age)*(.5+.5*pow(cos(age*3.4),2.))
	for i in (3 if sector==3 else 1):
		var wing:=0 if i==0 else -1 if i==1 else 1
		var tail:=horizontal*530.-Vector3.UP*220.
		var origin:Vector3=hint
		match sector:
			1:
				origin+=side*sin(k*PI)*340.
				tail=horizontal*110.+Vector3.UP*620.
			3:origin+=side*wing*(156.+470.*cos(PI*k*.5))+Vector3.UP*sin(3.1*k+i)*125.
			4:tail=Vector3.UP*740.-side*310.
		origin+=tail*(1.-k)*1.72
		echoes.append(origin)
		var r:float=clampf(g.pos.distance_to(origin)*.007,12.,58.)
		g.fx.orb(origin,r*1.25,Color(col,strength*.75))
		g.fx.orb(origin,r*.42,Color(Color.WHITE,strength))
		var last:=origin
		for j in range(1,11):
			var f:=float(j)/10.
			var offset:float=sin(j*4.+floorf(age*9.))*44. if sector==1 else sin(f*PI)*58.*(1. if wing>=0 else -1.)
			var end:=origin+tail*f+side*offset
			g.fx.streak(last,end,r*.19*(1.-f*.8),Color(col,strength*(1.-f)))
			last=end

func draw(h,g):
	if sector<0 or not echoes or g.cut or g.map_open or g.down:return
	var col:Color=TINT[sector]
	var alpha:=smoothstep(.03,.38,age)*(1.-smoothstep(length-.38,length,age))
	var pos:Vector2
	var center:=Vector2(800,450)
	var frame:=Rect2(264,228,1072,466)
	var p:Vector3=g.cam.to_local(echoes[0])
	if p.z<-.01:pos=g.cam.unproject_position(echoes[0])
	else:pos=center+Vector2(p.x,-p.y).normalized()*2220.
	var off:=not frame.has_point(pos)
	if off:
		var v:Vector2=pos-center
		pos=center+v/maxf(1.,maxf(absf(v.x)/498.,absf(v.y)/180.))
		var n:=v.normalized()
		for sign_ in [-1,1]:h.bar(pos+n*14.,pos+n.orthogonal()*sign_*9.,Color(col,alpha),2.5)
	else:
		for echo in echoes:
			if g.cam.is_position_behind(echo):continue
			var mark:Vector2=g.cam.unproject_position(echo)
			var r:=14.+fposmod(age*17.,18.)
			for i in 4:
				var start:=i*PI*.5+age*.55
				h.draw_arc(mark,r,start,start+.92,12,Color(col,alpha*.78),1.8,true)
	var x:=clampf(pos.x,300.,1300.)
	var y:=pos.y+48. if pos.y<285. or pos.y>410. and pos.y<500. else pos.y-44.
	var heading:=posmod(roundi(rad_to_deg(atan2(hint.x-g.pos.x,g.pos.z-hint.z))),360)
	h.box(x-91.,y-17.,182.,25.,Color(Color("041324"),alpha*.82))
	h.txt(x,y+1.,"UNKNOWN    /    %03d°"%heading,15,Color(col,alpha),true,1)
