extends Node3D
const Batch=preload("res://game/structure.gd")
const BRONZE=Color("957650")
const BLACK=Color("1a2026")
const STEEL=Color("585d61")
const RED=Color("ff4125")
const FIELD="""
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float opened=0.;
uniform vec3 accent;
varying vec2 plane;
varying vec3 eye;
void vertex(){
 plane=VERTEX.xy;
 eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
}
void fragment(){
 vec2 uv=plane/1.94;
 float radius=length(uv);
 if(radius>1.) discard;
 vec2 p=uv-.15*eye.xy/max(abs(eye.z),2.)*(1.-radius);
 float a=atan(p.y,p.x+.0001);
 float r=max(length(p),.015);
 float t=TIME*.54;
 float dark=0.075+0.076*cos(14.*a+2.7*r)*smoothstep(.14,.20,r);
 float shutter=fract(14.*a/6.283+r*.62);
 dark*=.42+.58*smoothstep(.0,.085,shutter);
 float z=-log(r)*3.1+t*1.33;
 float spiral=cos(9.*a+3.*z);
 float fringe=pow(1.-abs(sin(z*3.1)),4.);
 float facets=pow(.5+.5*cos(a*14.+z*.32),7.);
 vec3 ref=mix(vec3(.016,.054,.083),accent,.16+.13*spiral);
 vec3 tunnel=ref*(.58+fringe+facets*.55)+accent*(.25*fringe+.42*facets*fringe);
 tunnel+=pow(max(0.,1.-r),6.)*vec3(1.45,1.27,1.);
 vec3 c=mix(vec3(.88,.9,1.)*dark,tunnel,1.-smoothstep(opened*1.12-.08,opened*1.12+.02,r));
 vec3 trim=mix(vec3(.96,.078,.017),accent,opened);
 c+=trim*(.77*exp(-abs(radius-.935)*95.)+.55*exp(-abs(radius-.96)*10.));
 c+=trim*(1.-opened)*exp(-abs(radius-.143)*120.);
 ALBEDO=OUTPUT_IS_SRGB?c:pow(max(c,vec3(0.)),vec3(2.2));
}
"""
static var shader:Shader
static var cache:Dictionary={}
var field:ShaderMaterial
var rotor:Node3D
var outer:Node3D
var target:=0.0
var aperture:=0.0
var icon:MeshInstance3D
var active_color:Color
var low_detail:=false

func _assemble(host:Node3D,kind:int)->void:
	if cache.has(kind):
		var m:=MeshInstance3D.new()
		m.mesh=cache[kind][0]
		m.material_override=cache[kind][1]
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(m)
		return
	var b:=Batch.new()
	if kind==0:
		for s in [-1,1]:
			b.block(Vector3(2.12*s,-1.05,-.13),Vector3(.51,2.1,1.),STEEL,Batch.BRASS)
			b.block(Vector3(2.16*s,-1.85,.35),Vector3(.67,.47,.42),BLACK,Batch.BRASS)
			b.block(Vector3(2.26*s,-1.05,.394),Vector3(.034,1.41,.03),Color("ffe2aa"),Batch.LIT)
			b.block(Vector3(1.16*s,-2.085,1.49),Vector3(.047,.036,2.98),Color("ebcc91"),Batch.STRIP)
		for j in 52:
			var basis_z:=Basis(Vector3.BACK,j*TAU/52.)
			b.block(basis_z.y*2.092,Vector3(.265,.34,.49),BLACK,Batch.BRASS,basis_z)
			b.block(basis_z.y*2.182+Vector3.BACK*.25,Vector3(.26,.036,.055),BRONZE,Batch.BRASS,basis_z)
	else:
		var outer_ring:=kind==2
		for j in 60:
			var orient:=Basis(Vector3.BACK,j*TAU/60.)
			var r:=2.047 if outer_ring else 1.94
			var point:=orient.y*r+Vector3.BACK*(.38 if outer_ring else .29)
			b.block(point,Vector3(.194,.128,.16),STEEL if outer_ring else BRONZE,Batch.BRASS,orient)
			if j%5==0:
				b.block(point+Vector3.BACK*.102,Vector3(.058,.136,.07),Color("fff1cb"),Batch.LIT,orient)
			elif j%5!=1 and outer_ring:
				b.block(point+Vector3.BACK*.091,Vector3(.207,.022,.03),Color("b19c77"),Batch.LIT,orient)
	var obj:=b.finish(host)
	cache[kind]=[obj.mesh,obj.material_override]

func build(tint:Color,unlocked:=false,small:=false)->void:
	low_detail=small
	active_color=tint
	_assemble(self,0)
	rotor=Node3D.new()
	add_child(rotor)
	_assemble(rotor,1)
	if not small:
		outer=Node3D.new()
		add_child(outer)
		_assemble(outer,2)
	if not shader:
		shader=Shader.new()
		shader.code=FIELD
	field=ShaderMaterial.new()
	field.shader=shader
	field.set_shader_parameter("accent",Vector3(tint.r,tint.g,tint.b))
	var screen:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(3.9,3.9)
	screen.mesh=quad
	screen.position.z=.19
	screen.material_override=field
	screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(screen)
	if unlocked:
		aperture=1.0
		target=1.0
		field.set_shader_parameter("opened",1.)

func open()->void:
	target=1.
	if icon: icon.hide()

func advance(dt:float)->void:
	if target<=0: return
	if aperture<1:
		aperture=move_toward(aperture,1,dt*1.2)
		field.set_shader_parameter("opened",smoothstep(0.,1.,aperture))
	rotor.rotation.z+=dt*(.31+2.8*sin(PI*aperture))
	if outer: outer.rotation.z-=dt*(.18+1.94*sin(PI*aperture))
