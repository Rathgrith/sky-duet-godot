extends RefCounted
## Short relative courses, never teleports. The normal steering controller
## still owns speed, roll and clearance, including the post-rescue wing rock.
static func _salute(g,u,a:Dictionary,horizon:Basis,t:float):
	var age:float=t-a.thanks_at
	if age<0. or age>=5.2:return null
	var run:Dictionary=a.salute
	var local:Vector3=horizon.transposed()*(u.pos-g.pos)
	if not run:
		run.side=signf(local.x) if absf(local.x)>10. else a.side
	elif a.phase!="flyby":return null
	var side:float=run.side
	if not run.has("near") and absf(local.x-side*37.)<30. and absf(local.y-21.)<39. and absf(local.z)<73. and u.vel.dot(g.velocity)>0.:
		run.near=t
	var elapsed:float=t-run.get("near",t)
	if elapsed>=2.14:return null
	var rock:=sin(TAU*smoothstep(.12,1.58,elapsed))
	var peel:=smoothstep(1.28,2.14,elapsed)
	var x:=side*(37.+14.*rock+86.*peel)
	var z:=-32.-59.*smoothstep(.5,1.96,elapsed)
	a.phase="flyby"
	var delta:=Vector3(clampf((x-local.x)*1.82,-148.,148.),clampf((22.+41.*peel-local.y)*1.4,-96.,96.),clampf((z-local.z)*1.58,-162.,78.))
	return horizon*delta+g.velocity

static func course(g,u,a:Dictionary,horizon:Basis,clock:float):
	if g.cut or g.order!=0 or g.human or g.return_t>0. or g.detach>0. or g.duo.recall or a.break_until>clock:return null
	if g.clearance.alert or g.control.high>.45 or absf(g.front.y)>sin(.65) or absf(g.bank)>1.22:return null
	var t:float=g.ridge.age if g.mission==1 else g.air.age
	if t>=2.35 or g.training_active():
		if a.thanks_at>-INF:return _salute(g,u,a,horizon,clock)
		return null
	if a.focus and (a.focus.drain or a.focus.stream or g.aim(a.focus).distance_squared_to(u.pos)<1350.*1350.):return null
	if not t>0. or a.phase!="flyby" and (t>.12 or u.pos.distance_squared_to(g.pos)>680.*680. or u.vel.dot(g.velocity)<=0.):return null
	var side:float=a.side
	var correction:Vector3
	match "ridge" if g.mission==1 else g.air.scene:
		"sweep":
			if a.pair!=1 or g.phase or g.part or t>=1.74:return null
			var exit:=smoothstep(.78,1.72,t)
			correction=Vector3(-side*152.*(1.-exit),92.-72.*exit if side<0. else 21.,-112.-39.*exit)
		"ridge":
			if a.pair!=2 or g.host.assault==2 or g.ridge.complete:return null
			var exit:=smoothstep(1.49,2.35,t)
			correction=Vector3(-side*216.*(1.-exit),-side*89.*(1.-exit),-51.-47.*exit)
		"recon","convoy":
			if a.pair or not g.recon or g.air.escort.pressure or t>=2.15:return null
			var fan:=smoothstep(.53,1.93,t)
			var high:=side<0. if g.phase==1 else side>0.
			correction=Vector3(side*(16.+116.*fan),53. if high else 13.,-133.+86.*fan)
		"duel":
			if a.pair or t>=1.66:return null
			var fan:=smoothstep(.12,1.49,t)
			correction=Vector3(side*(31.+132.*fan),-52.*fan,-128.+64.*fan)
		_:return null
	a.phase="flyby"
	return horizon*correction+g.velocity
