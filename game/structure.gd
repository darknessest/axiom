extends RefCounted
# Build a whole static assembly into a single, textured mesh. UVs measure metres.
var st:=SurfaceTool.new()
const CAST=preload("res://game/cast.png")
const LIT:=0.0
const STONE:=1.0
const SLAB:=2.0
const BRASS:=3.0
const WINDOWS:=4.0
const STRIP:=5.0
const VELVET:=6.0
const SHADER = """
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
uniform sampler2D cast : repeat_enable, filter_linear_mipmap;
uniform float plaza;
varying vec3 pos;
varying vec3 col;
varying vec3 norm;
void vertex(){
 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 norm = normalize(MODEL_NORMAL_MATRIX*NORMAL);
 col=COLOR.rgb;
}
float line(float a,float b,float w){return 1.-smoothstep(b,b+w,abs(a));}
float hash(vec2 p){return fract(sin(dot(mod(p,89.),vec2(23.74,86.21)))*3128.3);}
void fragment(){
 vec3 c=col;
 float mat=UV2.x;
 vec3 v=CAMERA_POSITION_WORLD-pos;
 float dist=length(v);
 vec3 ray=normalize(v);
 float light=dot(norm,normalize(vec3(-0.45,0.87,0.3)));
 if (mat>0.5 && mat<3.5){
  vec3 detail=texture(cast,UV*0.215).rgb-0.5;
  float micro=texture(cast,UV*1.35).b-0.5;
  float rough = 1.+dot(detail,vec3(0.82,0.35,0.21))+micro*0.4;
  vec3 r=reflect(-ray,normalize(norm+vec3(detail.r,0.,detail.b)*0.115));
  float fres=pow(max(1.-abs(dot(ray,norm)),0.),3.);
  vec3 sky=vec3(0.76,0.92,1.0);
  vec3 red=vec3(1.,.112,.028);
  if(mat<2.5){
   vec2 tile=UV/(mat<1.5?vec2(2.48,1.22):vec2(2.5));
   vec2 a=abs(fract(tile)-0.5);
   vec2 f=max(fwidth(tile),vec2(.0001));
   vec2 edge=smoothstep(.494-f*.35,.5+f*.42,a);
   rough*=1.-0.45*max(edge.x,edge.y)*min(1.,0.015/max(f.x,f.y));
   rough+=.115*(hash(floor(tile))-.5);
   if(mat<1.5){
    float hole=length((a-vec2(.372,.29))*vec2(2.,1.));
    rough-=0.5*line(hole,.015,.013);
    rough+=texture(cast,UV*vec2(.49,.04)).g*.36-.18;
   }
   c*=clamp(rough,.24,1.66)*(.66+light*.37);
   c+=.07*fres*sky;
  }else{
   float spec=pow(max(0.,dot(r,normalize(vec3(-.25,.84,.5)))),24.);
   c*=.47+.44*light+.28*rough+.8*fres;
   c+=sky*(.27*line(r.y-.39,.02,.08)+.19*line(r.y+.33,.035,.15)+spec*.55);
  }
  if(plaza>0.5){
   float h=pos.y;
   float x=abs(pos.x);
   float z=pos.z;
   float well=1.-smoothstep(4.,15.,abs(pos.x+.36*h));
   float shade=smoothstep(0.,1.7,h);
   float bars=mod(pos.z-.36*pos.x+0.33*h,5.);
   float beam=smoothstep(.17,1.25,bars)*smoothstep(.0,.8,5.-bars);
   float spill=line(pos.x,6.,8.)*line(z+19.,4.,14.);
   c*=vec3(.69,.78,.88)*(.53+.33*shade+.65*well*(.5+.65*beam));
   c+=red*(spill*.19+.22*line(x-25.,.04,3.)*line(h-8.,0.,5.));
   if(mat>1.5 && mat<2.5 && norm.y>.95){
    float t=clamp((pos.z+25.)/max(v.z,.01),0.,10.);
    float rx=abs(pos.x-v.x*t+detail.g*.8);
    float r2=abs(pos.z-v.z*clamp((25.+pos.x*sign(v.x))/max(abs(v.x),.03),0.,9.)+detail.r);
    c+=red*.36*line(rx,3.,4.)*line(t,3.,6.)*smoothstep(.4,2.,t);
    c+=sky*(.10*well*(.2+.8*beam)+.19*line(mod(r2+9.,18.)-9.,.15,1.8)*fres);
    c*=.46+.54*smoothstep(0.,4.,length(pos.xz));
    c*=.56+.44*smoothstep(0.,1.4,26.-x);
   }
  }
 }else if(mat>3.5 && mat<4.5){
  vec2 pane=UV/vec2(1.38,3.8);
  vec2 frame=abs(fract(pane)-0.5);
  float seed=hash(floor(pane));
  float on=smoothstep(.51,.61,seed);
  c=mix(vec3(.026,.054,.072),c,.1+on*.85);
  c*=.39+.61*smoothstep(-.04,.69,fract(pane.y));
  c+=line(frame.y-.25,.005,.028)*on*.32;
  c*=1.-.83*smoothstep(.454,.477,max(frame.x,frame.y));
 }else if(mat>4.5 && mat<5.5){
  c*=.42+.58*pow(.5+.5*cos(UV.x*2.7+UV.y*2.7-TIME*5.5),4.);
 }else if(mat>5.5){
  c*=.72+.16*sin(UV.x*22.+sin(UV.y))+.09*sin(UV.x*51.);
 }
 float fog=clamp(1.-exp(-dist*.010*plaza),0.,.86);
 c=mix(c,vec3(.33,.405,.46)+vec3(.38,.39,.39)*smoothstep(.12,.83,-ray.y),fog*fog);
 ALBEDO=OUTPUT_IS_SRGB?c:pow(max(c,vec3(0.)),vec3(2.2));
}
"""
static var _shader:Shader
static var _mats:Dictionary={}
func _init()->void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func face(p:Vector3,u:Vector3,v:Vector3,c:Color,k:float)->void:
	var right:=u.normalized()
	var up:=v.normalized()
	st.set_normal(up.cross(right))
	st.set_color(c)
	st.set_uv2(Vector2(k,0))
	for q in [p-u-v,p+u-v,p+u+v,p+u+v,p-u+v,p-u-v]:
		st.set_uv(Vector2(q.dot(right),q.dot(up)))
		st.add_vertex(q)

func block(p:Vector3,d:Vector3,c:Color,k:=STONE,b:=Basis.IDENTITY)->void:
	var a:=b.x*d.x*.5
	var y:=b.y*d.y*.5
	var z:=b.z*d.z*.5
	for s in [-1,1]:
		face(p+a*s,z*s,y,c,k)
		face(p+z*s,-a*s,y,c,k)
		face(p+y*s,a*s,z,c,k)

func finish(host:Node3D,plaza:=false)->MeshInstance3D:
	if not _shader:
		_shader=Shader.new()
		_shader.code=SHADER
	if not _mats.has(plaza):
		var m:=ShaderMaterial.new()
		m.shader=_shader
		m.set_shader_parameter("cast",CAST)
		m.set_shader_parameter("plaza",1.0 if plaza else 0.0)
		_mats[plaza]=m
	var item:=MeshInstance3D.new()
	item.mesh=st.commit()
	item.material_override=_mats[plaza]
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(item)
	return item
