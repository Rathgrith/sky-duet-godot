extends RefCounted
## The hostile link takes energy FROM the escort. Its three pulses travel
## outwards even if a raider circles behind the player or the lens rolls.
## All geometry feeds the sortie's existing line, light and card batches.
const RED=Color("ff1337")
const TAIL=Color("ff8166")
const FUME_PERIOD=4./60.
var clock:=0.

func draw(g,lead,dt:float,pressure:int):
	if lead.body.coverage<=.001:return
	var t:float=g.duo.simulation_time
	var fx=g.fx
	if lead.hp<45.:
		# A single damaged engine on the lead airframe, also during egress.
		var p:Vector3=lead.body.transform*Vector3(-8.6,-.43,-3.3)
		clock-=dt
		if clock<=0. and dt>0.:
			clock=maxf(0.,clock+FUME_PERIOD)
			fx._emit(p,Vector3.UP*4.,4.1,Color("55495a",.66).srgb_to_linear(),1.89,fx.SMOKE,.31)
		fx._sprite(1,p,5.7,Color(Color("ff651b").srgb_to_linear(),.53+.15*sin(t*14.)),0.,0.)
	if pressure<=0:return
	var width:=clampf(lead.pos.distance_to(g.pos)*.0016,1.28,4.3)
	for bird in g.enemies:
		if not bird.alive or not bird.raider or not bird.drain:continue
		_link(fx,lead.pos,bird.pos,width,t,bird.phase)
	fx._sprite(1,lead.pos,54.,Color(RED.srgb_to_linear(),.23+.11*cos(t*11.3)),0.,0.)

func _link(fx,source:Vector3,dest:Vector3,w:float,t:float,phase:float):
	var red:=RED.srgb_to_linear()
	var pulse:=.74+.25*sin(t*9.+phase)
	fx._line(0,source,dest,w*3.42,w*3.42,Color(red,.29*pulse),1.71)
	fx._line(0,source,dest,w,w,Color(red,.95),3.74)
	var advance:=t*176./maxf(155.,source.distance_to(dest))
	for i in 3:
		var u:=fposmod(advance+i/3.,1.)
		var point:=source.lerp(dest,u)
		fx._sprite(2,point,w*2.9,Color(red,.94),22.,2.6,1.29,t*.83)
		fx._sprite(1,point,w*11.,Color(red,.66*pulse),0.,7.)
		fx._line(0,point,source.lerp(dest,maxf(0.,u-.11)),1.5*w,.0,Color(TAIL.srgb_to_linear(),.91),2.64)
