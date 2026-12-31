extends Node3D
## A delayed walking figure. Stride and limb phase come from recorded displacement,
## so a time change slows the gait together with the recorded translation.
static var _hologram:ShaderMaterial
static var _parts:={}
var hips:=Node3D.new()
var arms:Array[Node3D]=[]
var thighs:Array[Node3D]=[]
var knees:Array[Node3D]=[]
var stride:=0.0
var gait:=0.0
var breath:=0.0

func _part(parent:Node3D,at:Vector3,dims:Vector3)->void:
	if not _parts.has(dims):
		var sphere:=SphereMesh.new()
		sphere.radial_segments=12
		sphere.rings=7
		sphere.radius=0.5
		sphere.height=1.0
		_parts[dims]=sphere
	var mesh:=MeshInstance3D.new()
	mesh.mesh=_parts[dims]
	mesh.material_override=_hologram
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position=at
	mesh.scale=dims
	parent.add_child(mesh)

func _joint(parent:Node3D,at:Vector3)->Node3D:
	var pivot:=Node3D.new()
	parent.add_child(pivot)
	pivot.position=at
	return pivot

func build()->void:
	if not _hologram:
		_hologram=ShaderMaterial.new()
		_hologram.shader=Shader.new()
		_hologram.shader.code="""
shader_type spatial;
render_mode unshaded, depth_prepass_alpha;
varying float h;
void vertex(){ h=(MODEL_MATRIX*vec4(VERTEX,1.)).y; }
void fragment(){
	float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),1.8);
	float wave=0.5+0.5*cos(31.*h-3.*TIME);
	float scan=0.5+0.5*sin(124.*h+TIME*2.7);
	vec3 tint=mix(vec3(0.08,0.64,0.77),vec3(0.72,0.98,1.),edge+0.24*wave*scan);
	ALBEDO=OUTPUT_IS_SRGB? tint:pow(tint,vec3(2.2));
	ALPHA=0.33+0.44*edge+0.22*scan;
}"""
	add_child(hips)
	hips.position.y=0.927
	_part(hips,Vector3(0,0.064,0),Vector3(0.35,0.34,0.26))
	_part(hips,Vector3(0,0.32,0),Vector3(0.42,0.61,0.288))
	_part(hips,Vector3(0,0.59,0),Vector3(0.139,0.18,0.14))
	_part(hips,Vector3(0,0.724,-0.025),Vector3(0.197,0.275,0.227))
	for side in [-1,1]:
		var shoulder:=_joint(hips,Vector3(0.211*side,0.48,0))
		arms.append(shoulder)
		_part(shoulder,Vector3(0,-0.135,0),Vector3(0.125,0.365,0.134))
		var elbow:=_joint(shoulder,Vector3(0,-0.281,0))
		elbow.rotation.x=0.39
		_part(elbow,Vector3(0,-0.116,0),Vector3(0.096,0.318,0.097))
		_part(elbow,Vector3(0,-0.296,0),Vector3(0.071,0.141,0.107))
		var leg:=_joint(hips,Vector3(0.098*side,0,0))
		thighs.append(leg)
		_part(leg,Vector3(0,-0.195,0),Vector3(0.181,0.52,0.196))
		var knee:=_joint(leg,Vector3(0,-0.427,0))
		knees.append(knee)
		_part(knee,Vector3(0,-0.183,0),Vector3(0.135,0.47,0.152))
		_part(knee,Vector3(0,-0.418,-0.068),Vector3(0.134,0.123,0.253))

func follow(next:Vector3,dt:float)->void:
	var delta:=next-position
	position=next
	delta.y=0
	var distance:=minf(0.2,delta.length())
	if distance>0.001:
		rotation.y=lerp_angle(rotation.y,atan2(-delta.x,-delta.z),1.0-exp(-dt*17))
	gait=move_toward(gait,minf(distance/maxf(dt,0.001)*0.43,1),dt*8)
	stride=fmod(stride+distance*2.55,TAU)
	breath=fmod(breath+dt*2.47,TAU)
	hips.position.y=0.927-0.032*absf(sin(stride))*gait+sin(breath)*0.007
	hips.rotation.z=cos(stride)*0.038*gait
	for i in 2:
		var a:=stride+PI*i
		arms[i].rotation.x=-0.16-0.54*sin(a)*gait
		thighs[i].rotation.x=0.06+(0.19+0.59*sin(a))*gait
		knees[i].rotation.x=-0.12-0.79*maxf(0,cos(a))*gait
