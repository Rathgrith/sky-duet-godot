extends "res://hud/ink.gd"
## Short readouts for the normal chase camera. The large tactical map
## retains the complete panels, as does the player's full UI preference.

static func active(g)->bool:
	return g.host.simple_ui and not g.map_open

func report(g):
	var count:="%d / %d"%[g.air.total-g.air.remaining(g),g.air.total]
	if g.recon and g.recon.alive:count="%d / 3"%g.wave_count
	place(Vector2(40,42),0.,SCALE)
	wash(112,0,194,40,Color("0014298c"))
	h.box(0,-9,3,18,MINT)
	word(14,0,g.air.task(g),18,PAPER,0,185.)
	word(218,0,count,18,AMBER,2,53.)
	place()

func _gauge(x:float,y:float,length_:float,f:float,c:Color):
	h.box(x-1,y-1,length_+2,6,Color("012131db"))
	h.box(x,y,length_,4,Color("b6ecff3d"))
	h.box(x,y,length_*clampf(f,0.,1.),4,c)

func status(g):
	var tone:=RED if g.health<28. else ICE if g.invulnerable>.04 else MINT
	var partner:="MARISA" if h.host.pilot else "REIMU"
	var units:=clampi(floori(g.spirit),0,3)
	var incoming:bool=g.incoming or g.inbound or g.lock_warning or g.threat>0.
	place(Vector2(1342,810),0.,SCALE)
	wash(120,21,185,72,Color("001325ae"))
	if g.human:
		word(0,0,partner,18,PAPER)
		word(207,0,("护身 "+clock(g.invulnerable)) if g.invulnerable>0. else "一击归机",16,ICE if g.invulnerable>0. else AMBER,2)
		var burst:bool=g.double>0.
		var full:bool=g.duo.sync>=100.
		word(0,25,"BURST" if burst else "SYNC",15,AMBER if full or burst else ICE)
		_gauge(54,23,87.,g.duo.sync*.01,AMBER if full else ICE)
		word(207,25,clock(g.double) if burst else str(floori(g.duo.sync))+"%",17,AMBER if full or burst else PAPER,2)
		word(0,50,"灵力",15,ICE)
		for i in 3:_gauge(43.+i*14.,48.,10.,g.spirit-i,AMBER)
		word(100,50,"符卡",15,ICE)
		word(207,50,clock(g.spell) if g.spell>0. else "RDY",16,FAINT if g.spell>0. else MINT,2)
	else:
		word(0,0,"HP",16,tone)
		_gauge(34,-2,111.,g.health*.01,tone)
		word(207,0,"%d%%"%ceili(g.health),18,tone,2)
		if g.duo.recall:
			word(0,25,"接应中",17,AMBER)
			word(207,25,clock(g.return_t),17,PAPER,2)
			_gauge(0,48,90.,g.duo.recall.age/maxf(.01,g.duo.recall.duration),ICE)
			word(207,50,distance(g.hero.position.distance_to(g.pilot.position)),16,ICE,2)
			place()
			return
		var total:int=g.rack.count(0.)
		word(0,25,"MSL",16,MINT if total else DIM)
		for i in 2:_gauge(43.+23.*i,23.,19.,1.-g.rack[i]/(g.RELOAD[h.host.plane]*.38),MINT)
		var ready:int=g.ready_sp.size()
		word(105,25,h.host.Rack.code(h.host.sp_mode),16,ICE)
		word(207,25,g.sp_readout() if g.sp_readout() else clock(g.special) if g.special>0. else "×%d"%ready if ready else "RDY",17,DIM if g.special>0. else AMBER if ready else MINT,2)
		if h.host.sp_mode==1:
			for j in 6:_gauge(106.+17.*j,36.,14.,g.familiar_sp.energy-j,ICE)
		var wait:float=maxf(g.return_t,g.recovery)
		var linked:bool=g.duo.ready and g.duo.scan>=1. and wait<=0.
		var valid:bool=g.target and g.target.alive and not g.phase_done
		var state:=clock(wait) if wait>0. else "LINK" if linked else "≤ "+distance(g.duo.RANGE[h.host.pilot]) if valid and g.duo.scan>=1. else "SCAN" if valid else ""
		if g.overdrive>0.:state="RUSH "+clock(g.overdrive)
		word(0,50,partner,16,AMBER if linked else ICE)
		if valid and wait<=0. and not linked and g.duo.scan<1.:_gauge(78.,48.,57.,g.duo.scan,ICE)
		word(207,50,state,16,AMBER if linked else ICE,2,105.)
	if incoming or g.recharge>0.:
		var c:=DIM if g.recharge>0. else AMBER
		word(207,-25,("COVER   " if g.human else "ECM   ")+(clock(g.recharge) if g.recharge>0. else "RDY"),16,c,2)
	place()

func contact(p:Vector2,ready:bool):
	if h.tags.any(func(area):return area.has_point(p)):return
	var c:=AMBER if ready else MINT
	for d in [-1.,1.]:
		var x:=p+Vector2(d*9.,0)
		line([x-Vector2(0,6),x+Vector2(0,6)],Color(c,.89),1.65,true)
		if ready:line([x-Vector2(d*4.,6),x-Vector2(0,6)],c,1.65,true)


# Reserve a clear row for the secondary warning as well as the main
# incoming alert. Keep the previous row as long as it still fits.
var warning_row:=0.
func warn(g):
	var terrain:bool=g.clearance.alert and g.threat<=0.
	if not terrain and g.threat<=0.:
		warning_row=0.
		return
	var preferred:=254. if terrain else 236.
	var lane:=preferred
	for y in [warning_row,preferred,190.,300.,136.,346.,657.]:
		if y<=0.:continue
		var rect:=Rect2(666.,y-28.,268.,42.)
		if h.tags.any(func(area):return area.intersects(rect)):continue
		if g.target and not h.edge_guide.active:
			if rect.grow(h.edge_guide.radius+9.).has_point(h.edge_guide.projected):continue
		if g.sigil.active and absf(y-282.)<39.:continue
		lane=y
		break
	warning_row=lane
	h.center(lane,"PULL   UP" if terrain else "LOCK   WARNING",26 if terrain else 21,RED if terrain else AMBER,true)
