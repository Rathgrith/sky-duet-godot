extends RefCounted
## One stationary spell at a time. The rim marks a sphere in world space.
## Before ignition, opening the caster’s guard or downing it breaks the cast.

const RULES := {
	"fan": ["绯扇","上拉或下潜",Color("ff3355"),Color("ffbf48"),3.0,0],
	"mirror": ["冰镜","向两侧让开",Color("bb78ff"),Color("69efff"),6.0,1],
	"wreath": ["星环","空心可穿过",Color("ffbd30"),Color("ffe480"),5.0,2]
}
const INTERVAL := [.82,1.,1.18]
var active: Dictionary = {}
var _cue := -1
var _delay := 0.
var _turn := 0
var _plane: MultiMeshInstance3D
var _ink: ShaderMaterial

func hud_text() -> String:
	if active.is_empty(): return ""
	if active.broken: return active.name+"    已打断"
	if active.age>active.life-.32: return ""
	var left:float=active.windup-active.age
	var beat: String="%.1f s"%left if left>0. else "!"
	return "%s    %s    %s"%[active.name,active.hint,beat]

func _kind(g,u) -> String:
	if u.body.has_meta("sigil_kind"):
		return str(u.body.get_meta("sigil_kind",""))
	var slot:int=maxi(0,u.site)
	var list:Array=[]
	if u.kind=="CROWN":
		list=["wreath","fan","mirror"]
	elif u.kind=="GUARD":
		match g.phase:
			2: list=["fan","","mirror"]
			3: list=["mirror","wreath",""]
			5: list=["fan","","mirror","wreath"]
			_: list=["fan"]
	return list[slot] if slot<list.size() else ""

func _eligible(u) -> bool:
	if not u or not u.alive or u.friend or not is_instance_valid(u.body): return false
	if u.body.is_queued_for_deletion() or u.launch>0.: return false
	if u.retreat: return false
	if u.body.has_meta("sigil_kind"): return true
	return u.kind in ["GUARD","CROWN"] and u.guard>0.

func _moving_between_modes(g) -> bool:
	return g.detach>0. or g.return_t>0. or not g.duo.recall.is_empty()

func _restart(g) -> void:
	_clear()
	_cue=g.phase*32+g.part
	_turn=0
	_delay=7. if g.mission==1 else (4.3 if g.phase==7 else (3.8 if g.phase in [1,4] else 2.28))

func _clear() -> void:
	if is_instance_valid(_plane): _plane.visible=false
	active={}

func _offer(g,dt:float) -> void:
	if g.mission in [3,4] or g.mission==0 and g.special_attack.live or g.fairies.active():return
	if g.mission==1 and (g.ridge.storm.guiding or g.foreshadow.sector==1 or g.ridge.phoenix.casting() and g.ridge.phoenix.near):return
	if _moving_between_modes(g) or g.beam_time>0.: return
	_delay-=dt
	if _delay>0.: return
	var choices: Array=[]
	for unit in g.enemies:
		if not _eligible(unit) or unit.drain: continue
		if g.mission==0 and g.squad.holding_ward(unit):continue
		if unit.pos.distance_squared_to(g.pos)>4600.*4600.: continue
		if RULES.has(_kind(g,unit)): choices.append(unit)
	if not choices.is_empty():
		cast(g,choices[_turn%choices.size()])

func cast(g,source) -> bool:
	if not active.is_empty() or not _eligible(source) or source.drain: return false
	if g.mission==0 and g.squad.holding_ward(source):return false
	var kind:=_kind(g,source)
	if not RULES.has(kind): return false
	if _cue!=g.phase*32+g.part: _restart(g)
	var rule:Array=RULES[kind]
	var windup:float=(3.24 if kind=="wreath" else 2.87)+(.57 if g.host.difficulty==0 else .0)
	var speed:float=g.velocity.length()
	var forward:Vector3=g.velocity.normalized() if speed*speed>20. else g.front.normalized()
	if forward.length_squared()<.5: forward=Vector3.FORWARD
	var right:=forward.cross(Vector3.UP)
	if right.length_squared()<.004: right=forward.cross(Vector3.FORWARD)
	right=right.normalized()
	var vertical:=right.cross(forward).normalized()
	var ratio:=clampf(speed*.0057,.58,1.27)
	var center:Vector3=g.pos+forward*maxf(175.,speed*(windup+.21))
	var nodes:Array=[]
	var count:int=7 if kind=="fan" else (5 if kind=="mirror" else 8)
	for i in count:
		var offset:=Vector2.ZERO
		var radius:=58.
		if kind=="fan":
			var n:int=i-3
			offset=Vector2(n*106,n*n*8)
			radius=54.
		elif kind=="mirror":
			var n:int=i-2
			offset=Vector2(n*n*4,n*118)
			radius=62.
		else:
			offset=Vector2.from_angle(float(i)*TAU/8.)*158.
		nodes.append({"pos":center+(right*offset.x+vertical*offset.y)*ratio,"r":radius*ratio})
	active={
		"kind":kind,"source":source,"name":rule[0],"hint":rule[1],"color":rule[2],
		"center":center,"forward":forward,"right":right,"up":vertical,"nodes":nodes,
		"windup":windup,"age":0.,"life":windup+1.13,"fade":1.,"broken":false,
		"contact":false,"near":INF,"prev":g.pos
	}
	_turn+=1
	_delay=(16. if g.mission==1 else (7.3 if source.kind=="CROWN" else 8.6))/INTERVAL[g.host.difficulty]
	_prepare(g,rule)
	g.sound.play("magic",-8.,.74 if kind=="wreath" else 1.08)
	return true

func update(g,dt:float) -> void:
	if g.mission==2 or g.down or g.phase_done:
		_clear()
		return
	if _cue!=g.phase*32+g.part: _restart(g)
	if g.cut:
		if is_instance_valid(_plane): _plane.visible=false
		return
	if active.is_empty():
		if dt>0.: _offer(g,dt)
		return
	var s:=active
	var old:float=s.age
	s.age+=maxf(dt,0.)
	if not s.broken and old<s.windup and not _eligible(s.source):
		s.broken=true
		s.life=s.age+.43
		g.sound.play("ok",-7.,1.38)
	s.fade=1.-smoothstep(s.life-(.43 if s.broken else .32),s.life,s.age)
	if not s.broken and s.age>=s.windup and dt>0.:
		if old<s.windup: g.sound.play("pulse",-8.,1.2)
		if not s.contact and old<s.life-.32:
			# Clip the player's swept segment to the live window. The locked
			# pattern never moves with the aircraft, including during a roll.
			var start:Vector3=s.prev.lerp(g.pos,clampf((s.windup-old)/dt,0.,1.))
			var finish:Vector3=s.prev.lerp(g.pos,clampf((s.life-.32-old)/dt,0.,1.))
			var travel:=finish-start
			var length_sq:=maxf(.000001,travel.length_squared())
			for node in s.nodes:
				var t:=clampf(travel.dot(node.pos-start)/length_sq,0.,1.)
				var gap:float=(start+t*travel).distance_to(node.pos)-node.r
				s.near=minf(s.near,gap)
				if gap<=0.:
					s.contact=true
					if not _moving_between_modes(g): g.damaged(8.)
					break
	s.prev=g.pos
	if s.age>=s.life:
		if not s.broken and not s.contact and s.near<=(136. if s.kind=="wreath" else 69.):
			g.duo.charge(g,7.)
			g.duo.grazes+=1
			g.score+=210
			g.announced(s.name+"    擦过    +210",1.15)
			g.sound.play("move",-9.,1.3)
		_clear()
		return
	_draw(g,s)

func _prepare(g,rule:Array) -> void:
	# A single retained batch contains all eight contours and their hearts.
	# g.fx owns the visual, so it is removed automatically with the sortie.
	if not is_instance_valid(_plane):
		_plane=MultiMeshInstance3D.new()
		_plane.name="SkySigil"
		_plane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shader:=Shader.new()
		shader.code=INK
		_ink=ShaderMaterial.new()
		_ink.shader=shader
		_ink.render_priority=8
		var quad:=QuadMesh.new()
		quad.size=Vector2(2.4,2.4)
		quad.material=_ink
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=quad
		batch.instance_count=8
		_plane.multimesh=batch
		_plane.extra_cull_margin=250.
		g.fx.add_child(_plane)
	_plane.visible=false
	var nodes:Array=active.nodes
	_plane.multimesh.visible_instance_count=nodes.size()
	for i in nodes.size():
		var node:Dictionary=nodes[i]
		var basis:=Basis.from_scale(Vector3.ONE*node.r)
		_plane.multimesh.set_instance_transform(i,Transform3D(basis,node.pos))
	var pigment:Color=rule[2].srgb_to_linear()
	var gilding:Color=rule[3].srgb_to_linear()
	_ink.set_shader_parameter("hue",Vector3(pigment.r,pigment.g,pigment.b))
	_ink.set_shader_parameter("metal",Vector3(gilding.r,gilding.g,gilding.b)*1.78)
	_ink.set_shader_parameter("petals",rule[4])
	_ink.set_shader_parameter("pattern",rule[5])
	_ink.set_shader_parameter("cast_up",active.up)
	_ink.set_shader_parameter("cast_right",active.right)

func _draw(g,s:Dictionary) -> void:
	_plane.visible=s.fade>.001
	var quiet:bool=not g.host.hud_shake
	var charge:float=0. if s.broken else smoothstep(s.windup-.41,s.windup,s.age)
	var flash:float=0. if quiet else charge*(1.-smoothstep(.0,.36,s.age-s.windup))
	_ink.set_shader_parameter("age",s.age)
	_ink.set_shader_parameter("motion",.0 if quiet else s.age)
	_ink.set_shader_parameter("charge",charge)
	_ink.set_shader_parameter("flash",flash)
	_ink.set_shader_parameter("progress",minf(1.,s.age/s.windup))
	_ink.set_shader_parameter("fade",s.fade)
	_ink.set_shader_parameter("broken",s.broken)
	if s.broken: return
	for i in s.nodes.size():
		var node:Dictionary=s.nodes[i]
		var d:float=g.pos.distance_to(node.pos)
		var radius:float=node.r
		var gain:float=s.fade*smoothstep(1.65*radius,3.79*radius,d)*(1.-smoothstep(3000.,4700.,d))
		if gain<.005: continue
		var opacity:float=gain*smoothstep(.0,.29,s.age-.017*i)*(.096+.084*charge+.091*flash)
		if opacity>.005: g.fx.orb(node.pos,radius*.53,Color(s.color,opacity))
		if quiet or s.age>.78: continue
		# Only the tip travels from the caster. Never connect two hazards
		# with a bar through the escape lane.
		var u:float=(s.age-.024*i)/.48
		if u<=0. or u>1.18: continue
		var origin:Vector3=s.source.pos
		var span:=origin.distance_to(node.pos)
		if span<1.: continue
		var bend:Vector3=(node.pos-s.center)*.14+s.up*minf(67.,span*.13)
		var head:=minf(u,1.)
		var width:=minf(.21,118./span)
		var alpha:float=gain*smoothstep(.0,.13,u)*(1.-smoothstep(.88,1.18,u))
		var last:=origin
		for k in 6:
			var t:=maxf(.0,head-width*(1.-k/5.))
			var point:=origin.lerp(node.pos,t)+bend*(4.*t*(1.-t))
			var strength:float=alpha*smoothstep(94.,235.,point.distance_to(g.pos))
			if k>0 and strength>.01:
				g.fx.streak(last,point,radius*.023,Color(s.color,strength*k*.14))
			last=point
		g.fx.orb(last,radius*.30,Color(s.color,alpha*.53))

# The silhouette is the sphere's tangent from the current eye. The rim
# stays on the measured radius while the smaller inlaid dial fills in.
const INK := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform vec3 cast_up;
uniform vec3 cast_right;
uniform vec3 hue;
uniform vec3 metal;
uniform int pattern;
uniform float petals;
uniform float age;
uniform float motion;
uniform float progress;
uniform float charge;
uniform float flash;
uniform float fade;
uniform bool broken;
varying vec2 st;
varying float gain;
varying float order_id;

void vertex(){
	vec3 center=MODEL_MATRIX[3].xyz;
	float radius=length(MODEL_MATRIX[0].xyz);
	vec3 v=CAMERA_POSITION_WORLD-center;
	float d=max(.01,length(v));
	vec3 eye=v/d;
	vec3 side=cross(cast_up,eye);
	if(dot(side,side)<.001)side=cross(cast_right,eye);
	if(dot(side,side)<.001)side=cast_right;
	side=normalize(side);
	vec3 high=cross(eye,side);
	float cut=min(.99,radius/d);
	float edge=sqrt(max(.0,1.-cut*cut));
	st=VERTEX.xy;
	vec3 world=center+radius*(cut*eye+edge*(side*st.x+high*st.y));
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
	order_id=float(INSTANCE_ID);
	gain=fade*smoothstep(.0,.29,age-.017*order_id);
	gain*=smoothstep(1.65*radius,3.79*radius,d)*(1.-smoothstep(3000.,4700.,d));
}

float stroke(float d,float width,float aa){
	return 1.-smoothstep(max(.0,width-aa),width+aa,abs(d));
}

// A bent red paper charm, a bevelled ice crystal and a cut five-point star.
vec4 heart(vec2 point,float aa,float phase){
	float a=pattern==0?(order_id-3.)*.134+.046*sin(motion*3.+order_id):phase*.73;
	vec2 p=vec2(cos(a)*point.x+sin(a)*point.y,-sin(a)*point.x+cos(a)*point.y);
	p/=.94+.10*charge;
	vec3 color;
	float edge;
	if(pattern==0){
		p.x+=.008*sin(12.*p.y+motion*2.);
		edge=max(abs(p.x)-.078,abs(p.y)-.23);
		float border=stroke(edge+.015,.005,aa);
		vec3 vermilion=vec3(.79,.009,.024);
		vec3 paper=vec3(1.21,1.08,.79);
		color=mix(paper,vermilion,smoothstep(-.025,-.016,edge));
		color=mix(color,metal,border);
		vec2 q=p-vec2(.0,.079);
		float disk=length(q);
		float top=length(q-vec2(.0,.021));
		float base=length(q+vec2(.0,.021));
		float swirl=max(smoothstep(-aa,aa,q.x),1.-smoothstep(.019-aa,.019+aa,top));
		swirl=min(swirl,smoothstep(.019-aa,.019+aa,base));
		swirl=mix(1.-swirl,swirl,smoothstep(.007-aa,.007+aa,min(top,base)));
		float knot=stroke(abs(p.x)+abs(p.y+.025)-.027,.005,aa);
		float shaft=1.-smoothstep(-aa,aa,max(abs(p.x)-.006,abs(p.y+.092)-.064));
		float crossbar=1.-smoothstep(-aa,aa,max(abs(p.x)-.029,abs(p.y+.086)-.007));
		color=mix(color,vermilion,max(knot,max(shaft,crossbar)));
		color=mix(color,vermilion,1.-smoothstep(.05-aa,.05+aa,disk));
		color=mix(color,mix(paper,vermilion,swirl),1.-smoothstep(.041-aa,.041+aa,disk));
	}else if(pattern==1){
		edge=max(.90*abs(p.x)+.45*abs(p.y)-.113,abs(p.x)-.112);
		float facet=step(.0,p.x*p.y);
		float ice=smoothstep(.008,.091,abs(p.x));
		color=mix(vec3(.29,.11,.68),vec3(.37,1.1,1.57),.31*facet+.64*ice);
		color+=metal*(.66*stroke(edge+.021,.004,aa)+.41*stroke(p.x,.004,aa));
		color=mix(color,vec3(.061,.028,.21),smoothstep(-.012,-.004,edge));
	}else{
		float theta=atan(p.x,p.y+.000001);
		float side=mod(theta+.628319,1.256637)-.628319;
		float radial=length(p);
		vec2 sector=radial*vec2(sin(abs(side)),cos(side));
		edge=dot(sector,vec2(.925,.385))-.084;
		float facet=step(.0,side);
		color=mix(vec3(.67,.134,.013),vec3(1.62,.94,.24),.53*facet+.43*(1.-radial*4.));
		color+=metal*(.47*stroke(edge+.017,.004,aa)+.38*stroke(sector.x,.004,aa));
		color=mix(color,vec3(.146,.029,.007),smoothstep(-.012,-.004,edge));
	}
	return vec4(color*(1.+.13*charge),1.-smoothstep(-aa,aa,edge));
}

void fragment(){
	vec2 p=st;
	float r=length(p);
	float aa=clamp(fwidth(r)*.69,.002,.047);
	if(gain<.004 || r>1.17)discard;
	float spin=motion*mix(1.,-1.,mod(order_id,2.));
	float phase=spin*.49+order_id*.83;
	float u=fract(atan(p.x,p.y+.000001)*.159154943+1.);
	float theta=6.28318531*u;
	float sector=(theta+phase)*petals*.159154943;
	float ray=1.-smoothstep(.0,.19,abs(fract(sector)-.5));
	float flare=pow(clamp(.5+.5*sin(theta*petals+phase),.0,1.),9.);
	float lit=smoothstep(u-.007,u+.007,progress);
	float d=r-1.;
	float line=stroke(d,.012+.009*flare+.004*charge,aa);
	float key=stroke(d,.025+.013*flare+.006*charge,aa);
	float halo=exp(-23.8*abs(d))*(1.-smoothstep(.115,.158,abs(d)));
	float scallop=1.-smoothstep(.30,.45,abs(fract(sector)-.5));
	float metal_arc=stroke(d+.067-.044*ray,.005+.005*ray,aa)*scallop*(.23+.77*lit);
	float ticks=(1.-smoothstep(.032,.101,abs(fract(12.*sector)-.5)))*stroke(d+.105,.008,aa);
	ticks*=scallop*(1.-smoothstep(.015,.043,aa));
	float bead=exp(-66.*abs(u-progress)-19.*abs(d+.055));
	vec3 ink=hue*.038;
	vec3 color=mix(hue*(1.04+.58*charge),ink,key);
	color=mix(color,mix(hue*1.59,metal,.25*flare+.14*charge),line);
	color=mix(color,metal,min(1.,metal_arc+.72*ticks));
	color+=metal*(bead+.15*flash+.17*flare*line);
	float alpha=max(max(key*.67,line*.95),max(metal_arc,ticks*.54));
	alpha=max(alpha,halo*(.39+.22*charge)+.58*bead);
	if(r<.875){
		float wave=cos((theta-phase)*petals);
		float tip=pow(clamp(.5+.5*wave,.0,1.),1.7);
		float flower=mix(.40,.62,progress)+tip*.167+.012*charge;
		float trace=stroke(r-flower,.008+.009*tip,aa);
		float under=stroke(r-flower,.022+.012*tip,aa);
		color=mix(ink,mix(hue*1.41,metal,.42+.57*tip),trace);
		alpha=max(.42*under,.83*trace)*(.56+.39*progress);
		if(r<.32){
			vec4 emblem=heart(p,aa,phase);
			color=emblem.rgb;
			alpha=emblem.a;
		}
	}
	if(broken){
		color=mix(color,metal,.61);
		alpha*=smoothstep(.0,.27,fract(sector*1.6)-.73*(1.-fade));
	}
	if(alpha<.005)discard;
	ALBEDO=color;
	ALPHA=clamp(alpha*gain,.0,1.);
}
"""
