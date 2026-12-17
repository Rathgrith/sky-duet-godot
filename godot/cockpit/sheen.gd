extends SubViewport
## A front view alone cannot see the console under the shoulder. Share the
## actual cabin world with a throttled top view, excluding mirrors and charm.
var eye:=Camera3D.new()
var gain:=0.
var renders:=0
var time:=-1.
var plane:=-1
var pilot:=-1
var night:=false
var level:=-1
var flash:=0.
var power:=0.

func setup(c):
	gui_disable_input=true
	render_target_update_mode=UPDATE_DISABLED
	transparent_bg=true
	handle_input_locally=false
	world_3d=c.view.get_world_3d()
	c.stage.add_child(self)
	eye.set_orthogonal(3.28,.4,8.)
	eye.cull_mask=1
	eye.environment=c.view.environment
	add_child(eye)
	eye.current=true
	eye.position=Vector3(0,2.81,1.75)
	eye.look_at(Vector3(0,-.89,-.47))
	c.charm.layers=2
	if "panes" in c.mirrors:c.mirrors.panes.layers=2

func project(c,mat:ShaderMaterial):
	var g=c.g
	var q:int=g.host.quality
	var frame:Basis=c.view.basis
	var span:=.5*16./9.
	var x:=absf(frame.z.x)
	var side:=(x+span*absf(frame.x.x))/sqrt(1.+span*span)
	gain=smoothstep(.33,.53,maxf(x,side))*(1.-smoothstep(.47,.86,frame.z.y)) if q>0 else 0.
	mat.set_shader_parameter("sheenGain",gain)
	if gain<.001:
		time=-1.
		return
	var width:int=[0,192,320][q]
	var now:float=g.time
	if size.x==width and plane==c.plane and pilot==g.host.pilot and night==g.host.night and level==c.crew.brightness and time>=0. and now>=time and now-time<1./[1.,9.,14.][q] and absf(flash-c.lighting.illumination.w)<=.22 and absf(power-c.crew.power)<=.19:
		return
	plane=c.plane
	pilot=g.host.pilot
	night=g.host.night
	level=c.crew.brightness
	flash=c.lighting.illumination.w
	power=c.crew.power
	time=now
	size=Vector2i(width,width)
	mat.set_shader_parameter("sheenImage",get_texture())
	mat.set_shader_parameter("sheenRotate",eye.basis.transposed())
	mat.set_shader_parameter("sheenOrigin",eye.position)
	render_target_update_mode=UPDATE_ONCE
	renders+=1
