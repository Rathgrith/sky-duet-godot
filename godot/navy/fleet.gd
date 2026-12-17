extends RefCounted
## One unit per metre. The bow faces -Z and the waterline is at Y=0.
const CARRIER = preload("res://navy/carrier.res")
const CRUISER = preload("res://navy/cruiser.res")
const DECK = preload("res://navy/deck.res")
const ART = preload("res://navy/landing.res")

static var paint: ShaderMaterial
static var runway: StandardMaterial3D

static func make(kind: String) -> Node3D:
	if not paint:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
void fragment(){
	vec3 base = COLOR.rgb*COLOR.rgb;
	ALBEDO = base;
	ROUGHNESS = .62;
	METALLIC = .24;
	EMISSION = base * COLOR.a * 2.5;
}
"""
		paint = ShaderMaterial.new()
		paint.shader = shader
		runway = StandardMaterial3D.new()
		runway.cull_mode = BaseMaterial3D.CULL_DISABLED
		runway.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		runway.albedo_texture = ART
		runway.roughness = .86
		runway.metallic = .08
	var hull := MeshInstance3D.new()
	hull.name = kind
	hull.mesh = CARRIER if kind == "CARRIER" else CRUISER
	hull.material_override = paint
	if kind == "CARRIER":
		var deck := MeshInstance3D.new()
		deck.name = "FlightDeck"
		deck.mesh = DECK
		deck.material_override = runway
		hull.add_child(deck)
	return hull

## Scaled patrol hulls from the original valley stage. Pennants are integrated
## in the same draw, with a nonzero UV.x reserved for the animated cloth.
const PATROL := {
	"cutter":preload("res://navy/patrol_cutter.res"),
	"frigate":preload("res://navy/patrol_frigate.res"),
	"cruiser":preload("res://navy/patrol_cruiser.res")
}
const SCALE := {"cutter":.58,"frigate":1.02,"cruiser":1.45}
static var patrol_paint := {}
static var patrol_shader: Shader
static var serial := 0

static func make_patrol(model: String) -> Node3D:
	var key := model.to_lower()
	if not PATROL.has(key):
		key = "cruiser"
	if not patrol_shader:
		patrol_shader = Shader.new()
		patrol_shader.code = """
shader_type spatial;
render_mode cull_disabled;

#include "res://scenery/valley_color.gdshaderinc"
uniform float hullScale;
uniform float number_id;
uniform float cloth_time;
uniform float heave;
uniform vec4 charge=vec4(1.,0.,1.,0.);

 varying vec4 boatPoint;
 varying vec3 weave;
 float insignia(vec2 p,int digit,float aa){
   const int bits[10]=int[10](63,6,91,79,102,109,125,7,127,111);
   int n=bits[clamp(digit,0,9)];
   int vertical=p.y>0.?(p.x>0.?2:32):(p.x>0.?4:16);
   int horizontal=p.y>.72?1:p.y<-.72?8:64;
   vec2 edge=abs(abs(p)-vec2(.92,.72));
   float sides=max(edge.x-.235,edge.y-.72);
   float bars=max(abs(p.x)-.98,abs(edge.y-.72)-.235);
   float dist=min((n&horizontal)>0?bars:5.,(n&vertical)>0?sides:5.);
   dist=max(dist,abs(p.x)+abs(p.y)-2.57);
   return 1.-smoothstep(-aa,aa,dist);
 }
 vec3 livery(vec3 paint){
   vec3 p=boatPoint.xyz;
   float id=boatPoint.w;
   float aa=clamp(fwidth(p.z)+fwidth(p.y),.04,2.)*.45;
   float nearView=1.-smoothstep(.23,.77,aa);
   vec3 ivory=vec3(.97,.89,.72);
   vec3 ochre=vec3(.91,.48,.086);
   if(weave.z>0.){
     vec2 uv=weave.xy;
     vec2 q=abs((uv-vec2(.224,.5))*vec2(4.,1.));
     float border=min(min(uv.x,1.-uv.x)*4.,min(uv.y,1.-uv.y));
     float lozenge=q.x+q.y;
     float badge=1.-smoothstep(.042,.065,min(abs(lozenge-.232),lozenge-.037));
     vec3 dye=mix(vec3(.64,.009,.021),ochre,1.-smoothstep(.022,.039,abs(border-.081)));
     return mix(dye,ivory,badge)*weave.z;
   }
   if(p.y>6.87||p.y<.24||nearView<.01)return paint;
   vec2 st=vec2(p.z+.31*p.x+id,p.y+.67*abs(p.x));
   vec3 salt=vec3(.5+.4*sin(st.x*2.+st.y*3.),.5,.5+.5*cos(st.x*.64-st.y*3.));
   paint*=.93+.21*salt.r;
   if(p.y>6.38){
     vec2 seam=abs(fract(vec2(p.z/6.5,p.x*.48))-.5);
     float line=smoothstep(.46,.5,max(seam.x,seam.y));
     return paint*(1.-nearView*.35*line);
   }
   float falloff=1.-smoothstep(1.,4.2,p.y);
   paint=mix(paint,vec3(.043,.122,.133),falloff*(.48+.24*salt.b));
   float panel=abs(fract(p.z*.14+floor(p.y/2.3)*.5)-.5);
   paint*=1.-.37*smoothstep(.481,.5,panel)*nearView;
   float line=1.-smoothstep(.035,.098+aa,abs(p.y-1.04));
   paint=mix(paint,ochre,line*.47*nearView);
   if(abs(p.x)>4.8&&abs(p.z+21.)<3.7){
     float x=-sign(p.x)*(p.z+21.);
     int number=int(id+.5);
     int digit=x<0.?number/10:number%10;
     float ink=insignia(vec2(x-sign(x)*1.49,p.y-2.98),digit,aa);
     paint=mix(paint,ivory,ink*nearView*.96);
   }
   return paint;
 }

void vertex(){
	boatPoint=vec4(VERTEX/hullScale,number_id);
	VERTEX+=vec3(MODEL_MATRIX[0].y,MODEL_MATRIX[1].y,MODEL_MATRIX[2].y)*heave;
	weave=vec3(0.);
	if(UV.x>.05){
		float u=UV.x-.125;
		float wind=7.1*u-cloth_time*4.3+number_id*1.24+sign(VERTEX.x)*.9+.55*UV.y;
		VERTEX.x+=hullScale*u*(1.15*sin(wind)+.37*sin(2.3*wind));
		VERTEX.y+=hullScale*u*(.42*cos(wind)+.18*sin(1.7*wind));
		weave=vec3(u,UV.y,sin(wind)*.22+.81);
	}
}
void fragment(){
	vec3 base=COLOR.rgb*COLOR.rgb;
	ALBEDO=livery(base*charge.z);
	ALBEDO=valley_paint(ALBEDO);
	ROUGHNESS=.49;
	METALLIC=.36;
	EMISSION=base*COLOR.a*2.5*charge.x+vec3(1.13,.73,.56)*charge.y;
    EMISSION+=vec3(1.,.091,.014)*charge.w*smoothstep(.4,9.,boatPoint.y*hullScale);
    EMISSION=valley_paint(EMISSION);
}
"""
	if not patrol_paint.has(key):
		var paintwork := ShaderMaterial.new()
		paintwork.shader = patrol_shader
		paintwork.set_shader_parameter("hullScale",SCALE[key])
		patrol_paint[key] = paintwork
	var hull := MeshInstance3D.new()
	hull.name = key.capitalize()
	hull.mesh = PATROL[key]
	hull.material_override = patrol_paint[key].duplicate()
	hull.extra_cull_margin = 2.4
	serial = posmod(serial,99)+1
	hull.material_override.set_shader_parameter("number_id",float(serial))
	return hull
