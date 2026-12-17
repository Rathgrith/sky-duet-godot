extends RefCounted
## Weighted light from the same stationary seals used by magic/sigil.gd.
## Average world-space directions here so a photo or an orbit can rotate
## them in the shader, even with the simulation frozen.
const COLORS={
	"fan":Vector3(1.,.193,.056),
	"mirror":Vector3(.38,.61,1.),
	"wreath":Vector3(1.,.65,.155)
}
var direction:=Vector3.ZERO
var light:=Vector3.ZERO

func sample(p:Vector3,s:Dictionary,effects:bool):
	direction=Vector3.ZERO
	light=Vector3.ZERO
	if s.is_empty() or s.broken or s.fade<=0. or s.age<=0.:return
	var flux:=0.
	for i in s.nodes.size():
		var node:Dictionary=s.nodes[i]
		var offset:Vector3=node.pos-p
		var distance:=offset.length()
		var u:float=distance/node.r
		if u>10.:continue
		var power:float=(1.-smoothstep(2.,10.,u))*smoothstep(0.,.29,s.age-.017*i)/(1.+.087*u*u)
		direction+=offset*(power/maxf(1.,distance))
		flux+=power
	if flux<=0.:return
	direction/=flux
	var flare:=smoothstep(-.65,0.,s.age-s.windup)
	var gain:float=(.44+.31*flare if effects else .27)*s.fade*flux/(.45+flux)
	light=COLORS[s.kind]*gain

func write(mat:ShaderMaterial):
	mat.set_shader_parameter("seal_ray",direction)
	mat.set_shader_parameter("seal_light",light)
