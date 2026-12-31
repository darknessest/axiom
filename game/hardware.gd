extends RefCounted

## Each independently moving piece is one cached, indexed surface. Steel, enamel,
## copper and luminous cuts share a material, including the bevel highlights.
const BLACK:=Color("11151b")
const GRAPHITE:=Color("303639")
const ALLOY:=Color("687276")
const SILVER:=Color("c4c6bc")
const COPPER:=Color("c68353")
const BRASS:=Color("f9ce84")
const BONE:=Color("ddd7c3")
const OXIDE:=Color("b73220")
const FIRE:=Color("ff492c")
const ICE:=Color("5af4fc")
const DECK:=Basis(Vector3.RIGHT,-PI/2)
const AXLE:=Basis(Vector3.UP,PI/2)
const GRAIN:=preload("res://game/grain.png")
const FINISH:="""
shader_type spatial;
render_mode unshaded;
uniform sampler2D finish_map : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec3 world;
varying vec3 axis;
varying vec4 tint;
void vertex(){
	local=VERTEX;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	tint=COLOR;
}
void fragment(){
	vec3 n=normalize(axis);
	vec3 view=normalize(CAMERA_POSITION_WORLD-world);
	vec3 ray=reflect(-view,n);
	vec2 uv=(local.xy+local.z*vec2(0.61,0.82));
	float grain=texture(finish_map,uv*0.52).r-0.5;
	float cut=texture(finish_map,uv*vec2(0.23,3.8)).r-0.5;
	float satin=0.5+0.5*n.y;
	float steel=smoothstep(0.2,0.78,tint.a);
	float fresnel=pow(1.0-clamp(dot(n,view),0.,1.),3.);
	float window=smoothstep(0.08,0.16,ray.y+0.10*grain);
	float strip=1.-smoothstep(0.,0.19,abs(ray.y+0.24+cut*0.08));
	float side=smoothstep(0.6,0.92,abs(ray.x));
	vec3 diffuse=tint.rgb*(0.30+0.48*satin+0.40*max(0.,dot(n,normalize(vec3(-0.65,0.7,0.8))))+0.26*grain+0.10*cut);
	vec3 specular=vec3(0.58,0.81,1.0)*(window*(0.21+side*0.45)+0.23*side+fresnel*0.47)
			+vec3(1.,0.82,0.61)*(strip*0.46+0.28*smoothstep(0.75,1.,ray.y));
	vec3 shade=diffuse+specular*(mix(0.085,0.42,steel)+0.17*fresnel)*(0.97+cut*0.35);
	shade*=mix(0.49,1.,smoothstep(0.,0.38,world.y));
	vec3 col=mix(shade,tint.rgb,1.-smoothstep(0.,0.15,tint.a));
	ALBEDO=OUTPUT_IS_SRGB? col:pow(max(vec3(0.),col),vec3(2.2));
}
"""
static var _shared_meshes:={}
static var _coat:ShaderMaterial
var _vertices:=PackedVector3Array()
var _normals:=PackedVector3Array()
var _colors:=PackedColorArray()
var _indices:=PackedInt32Array()

func attach(parent:Node3D,key:String,at:Vector3=Vector3.ZERO,orient:=Basis.IDENTITY)->MeshInstance3D:
	if not _shared_meshes.has(key):
		call("_build_"+key)
		var data:=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=_vertices
		data[Mesh.ARRAY_NORMAL]=_normals
		data[Mesh.ARRAY_COLOR]=_colors
		data[Mesh.ARRAY_INDEX]=_indices
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		if not _coat:
			var program:=Shader.new()
			program.code=FINISH
			_coat=ShaderMaterial.new()
			_coat.shader=program
			_coat.set_shader_parameter("finish_map",GRAIN)
		mesh.surface_set_material(0,_coat)
		_shared_meshes[key]=mesh
		_vertices.clear()
		_normals.clear()
		_colors.clear()
		_indices.clear()
	var piece:=MeshInstance3D.new()
	piece.mesh=_shared_meshes[key]
	piece.transform=Transform3D(orient,at)
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece

func _face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,paint:Color)->void:
	var i:=_vertices.size()
	var forward:=(b-a).cross(c-a).dot(n)<0
	for v in [a,b,c,d]:
		_vertices.append(v)
		_normals.append(n)
		_colors.append(paint)
	_indices.append(i)
	_indices.append(i+1 if forward else i+2)
	_indices.append(i+2 if forward else i+1)
	if c!=d:
		_indices.append(i)
		_indices.append(i+2 if forward else i+3)
		_indices.append(i+3 if forward else i+2)

func _finish(c:Color)->Color:
	if c==FIRE or c==BRASS or c==ICE: return Color(c,0)
	if c==BONE or c==OXIDE: return Color(c,0.18)
	if c==BLACK: return Color(c,0.34)
	if c==GRAPHITE: return Color(c,0.49)
	return c

func _plate(p:Vector3,sz:Vector3,c:Color,r:=0.0,rot:=Basis.IDENTITY)->void:
	var paint:=_finish(c)
	var inner:=sz*0.5-Vector3.ONE*r
	for axis in 3:
		var j:=(axis+1)%3
		var k:=(axis+2)%3
		var u:=rot[j]*inner[j]
		var v:=rot[k]*inner[k]
		for s in [-1,1]:
			var n:Vector3=rot[axis]*s
			var q:Vector3=p+n*sz[axis]*0.5
			_face(q-u-v,q-u+v,q+u+v,q+u-v,n,paint)
			if not r: continue
			for t in [-1,1]:
				var m:Vector3=rot[j]*t
				var e:Vector3=q+u*t
				var f:Vector3=e+(m-n)*r
				_face(e+v,f+v,f-v,e-v,(n+m).normalized(),paint)
				if axis!=0: continue
				for z in [-1,1]:
					var w:Vector3=rot[k]*z
					var g:Vector3=e+v*z
					var h:Vector3=g+(w-n)*r
					_face(g,f+v*z,h,h,(n+m+w).normalized(),paint)

# Turn a section around its centre. Local +Z points toward the machined face.
func _lathe(p:Vector3,ro:float,ri:float,depth:float,c:Color,rot:=Basis.IDENTITY,steps:=24)->void:
	var paint:=_finish(c)
	var h:Vector3=rot.z*(depth*0.5)
	var u:=rot.x
	for i in steps:
		var a:=TAU*(i+1)/steps
		var v:=rot.x*cos(a)+rot.y*sin(a)
		var normal:=(u+v).normalized()
		_face(p+u*ro-h,p+v*ro-h,p+v*ro+h,p+u*ro+h,normal,paint)
		if ri>0:
			_face(p+u*ri-h,p+v*ri-h,p+v*ri+h,p+u*ri+h,-normal,paint)
		for s in [-1,1]:
			var q:Vector3=p+h*s
			_face(q+u*ro,q+v*ro,q+v*ri,q+u*ri,rot.z*s,paint)
		u=v

func _marks(p:Vector3,rad:float,width:float,length:float,count:int,col:Color,rot:=Basis.IDENTITY)->void:
	for i in count:
		var basis:=rot*Basis(Vector3.BACK,TAU*i/count)
		_plate(p+basis.y*rad,Vector3(width,length,0.012),col,0,basis)

func _build_runner()->void:
	for s in [-1,1]:
		var z:float=1.02*s
		_plate(Vector3(0,0.39,z),Vector3(1.98,0.22,0.56),GRAPHITE,0.05)
		_plate(Vector3(0,0.93,z),Vector3(1.83,1.14,0.47),ALLOY,0.096)
		_plate(Vector3(0,0.95,z+0.17*s),Vector3(1.78,1.00,0.21),BONE,0.077)
		_plate(Vector3(0,0.95,z+0.27*s),Vector3(0.98,0.82,0.06),BLACK,0.022)
		_lathe(Vector3(0,0.95,z+0.305*s),0.38,0.347,0.035,COPPER)
		_plate(Vector3(0,1.44,z+0.202*s),Vector3(1.53,0.076,0.08),FIRE)
		for x in [-1,1]:
			_plate(Vector3(0.81*x,0.44,z),Vector3(0.44,0.21,0.75),BLACK,0.06)
			for i in 5:
				_plate(Vector3(0.625*x,0.79+0.074*i,z+0.275*s),Vector3(0.18,0.038,0.018),GRAPHITE)
			for y in [0.61,1.30]:
				_lathe(Vector3(0.733*x,y,z+0.28*s),0.042,0.018,0.023,BLACK,Basis.IDENTITY,8)
		# Instrument rails and twin sliding guides.
		_lathe(Vector3(0.708*s,0.92,0),0.084,0,1.95,SILVER,Basis.IDENTITY,12)
		_lathe(Vector3(0.738*s,0.60,0),0.041,0,1.98,COPPER,Basis.IDENTITY,10)
		_plate(Vector3(0.78*s,0.33,0),Vector3(0.28,0.15,2.52),GRAPHITE,0.05)
		_plate(Vector3(0.92*s,0.33,0),Vector3(0.025,0.055,1.27),FIRE)
	_lathe(Vector3(0,0.95,0),0.20,0,1.91,COPPER)
	_plate(Vector3(0,0.37,0),Vector3(1.54,0.25,2.54),BLACK,0.05)

func _build_reaction()->void:
	for i in range(-4,5):
		_lathe(Vector3(0,0,0.09*i),0.35,0.19,0.054,BRASS if i%2==0 else COPPER,Basis.IDENTITY,16)
	for i in 6:
		var basis:=Basis(Vector3.BACK,TAU*i/6.0)
		_plate(basis.y*0.402,Vector3(0.104,0.067,0.84),GRAPHITE,0.0,basis)
		_plate(basis.y*0.437,Vector3(0.052,0.008,0.56),BRASS,0.0,basis)

func _build_plunger()->void:
	_lathe(Vector3.ZERO,0.47,0.25,0.12,BLACK)
	_lathe(Vector3(0,0,0.09),0.40,0.20,0.09,SILVER)
	_lathe(Vector3(0,0,-0.05),0.465,0.21,0.04,COPPER)
	for s in [-1,1]:
		_plate(Vector3(0.55*s,0,0),Vector3(0.38,0.27,0.105),OXIDE,0.03)
		_lathe(Vector3(0.707*s,-0.03,0),0.141,0.082,0.23,GRAPHITE,Basis.IDENTITY,12)
		_lathe(Vector3(0.707*s,-0.03,0.079),0.15,0.088,0.024,BRASS,Basis.IDENTITY,12)

func _build_wheel()->void:
	_lathe(Vector3.ZERO,0.212,0,0.42,BLACK,AXLE,16)
	for s in [-1,1]:
		_lathe(Vector3(0.221*s,0,0),0.183,0.11,0.022,SILVER,AXLE,16)
		_lathe(Vector3(0.226*s,0,0),0.078,0,0.062,COPPER,AXLE,8)
		_marks(Vector3(0.24*s,0,0),0.128,0.034,0.077,5,GRAPHITE,AXLE)

func _build_track()->void:
	for side in [-1,1]:
		var x:float=0.78*side
		_plate(Vector3(x,0.055,0),Vector3(0.27,0.084,18),BLACK,0.026)
		_plate(Vector3(x,0.109,0),Vector3(0.143,0.066,18),SILVER,0.023)
		_plate(Vector3(x+0.14*side,0.051,0),Vector3(0.025,0.045,18),COPPER)
		for j in 35:
			_plate(Vector3(x+0.167*side,0.045,j*0.51-8.67),Vector3(0.064,0.061,0.07),ALLOY)
		for j in 11:
			_plate(Vector3(x+0.21*side,0.026,j*1.68-8.4),Vector3(0.085,0.042,0.38),BONE)
		_plate(Vector3(x,0.43,-8.97),Vector3(0.46,0.86,0.33),GRAPHITE,0.08)
		_lathe(Vector3(x,0.54,-8.68),0.20,0,0.30,COPPER,Basis.IDENTITY,12)
		_lathe(Vector3(x,0.54,-8.50),0.22,0,0.088,OXIDE,Basis.IDENTITY,12)

func _build_porcelain()->void:
	_core(BONE)

func _build_cinnabar()->void:
	_core(OXIDE)

func _core(paint:Color)->void:
	_plate(Vector3.ZERO,Vector3.ONE*0.99,GRAPHITE,0.12)
	# Six replaceable ceramic face tiles on a rubber-mounted chassis.
	for pose in [Basis.IDENTITY,Basis(Vector3.UP,PI),AXLE,AXLE.transposed(),DECK,DECK.transposed()]:
		var pin:Vector3=pose.z
		_plate(pin*0.498,Vector3(0.94,0.94,0.12),paint,0.054,pose)
		_lathe(pin*0.56,0.365,0.28,0.036,ALLOY,pose,20)
		_lathe(pin*0.567,0.30,0,0.048,BLACK,pose,20)
		for s in [-1,1]:
			for t in [-1,1]:
				_lathe(pose*Vector3(0.354*s,0.354*t,0.56),0.032,0,0.017,GRAPHITE,pose,6)
	for s in [-1,1]:
		for t in [-1,1]:
			for u in [-1,1]:
				var pos:=Vector3(s,t,u)
				_plate(pos*0.462,Vector3.ONE*0.26,BLACK,0.05)
				_plate(pos*0.474,Vector3.ONE*0.246,ALLOY,0.066)
				_plate(pos*0.49,Vector3(0.194,0.042,0.234),COPPER)
			_plate(Vector3(0,0.495*s,0.495*t),Vector3(0.49,0.026,0.026),BRASS)

func _build_core_rotor()->void:
	for s in [-1,1]:
		var origin:=Vector3(0,0,0.588*s)
		_lathe(origin,0.343,0.309,0.016,COPPER)
		_marks(origin+Vector3.BACK*s*0.015,0.32,0.032,0.061,12,BRASS)
		_marks(origin+Vector3.BACK*s*0.016,0.36,0.11,0.044,3,BLACK)

func _build_switch()->void:
	# Sunk grating and concentric pressure disk, unit radius.
	_plate(Vector3(0,0.008,0),Vector3(2,0.052,2),GRAPHITE,0.023)
	_plate(Vector3(0,0.028,0),Vector3(1.86,0.022,1.86),BLACK,0.01)
	_lathe(Vector3(0,0.043,0),0.882,0.779,0.025,ALLOY,DECK,48)
	_lathe(Vector3(0,0.055,0),0.817,0.787,0.012,COPPER,DECK,48)
	_marks(Vector3(0,0.056,0),0.857,0.021,0.051,48,BLACK,DECK)
	for side in [-1,1]:
		for j in [-1,1]:
			var p:=Vector3(0.82*side,0.044,0.82*j)
			_plate(p,Vector3(0.29,0.038,0.29),ALLOY,0.015)
			_lathe(p+Vector3.UP*0.017,0.076,0.038,0.024,BLACK,DECK,8)
		_plate(Vector3(0.958*side,0.036,0),Vector3(0.03,0.016,1.53),SILVER)

func _build_switch_disc()->void:
	_lathe(Vector3.ZERO,0.726,0,0.048,GRAPHITE,DECK,48)
	_lathe(Vector3(0,0.026,0),0.57,0.52,0.012,BLACK,DECK,40)
	_lathe(Vector3(0,0.028,0),0.5,0,0.015,ALLOY,DECK)
	_marks(Vector3(0,0.026,0),0.607,0.025,0.13,24,SILVER,DECK)

func _build_readout()->void:
	_plate(Vector3(0,0.435,0.303),Vector3(1.09,0.246,0.136),BLACK,0.04)
	_plate(Vector3(0,0.435,0.379),Vector3(0.963,0.184,0.029),GRAPHITE,0.014)
	for x in [-1,1]:
		_lathe(Vector3(x*0.49,0.435,0.376),0.019,0,0.021,SILVER,Basis.IDENTITY,8)

func _build_podium()->void:
	_plate(Vector3(0,0.065,0),Vector3(1.45,0.13,0.81),BLACK,0.052)
	_plate(Vector3(0,0.52,0),Vector3(0.89,0.93,0.46),GRAPHITE,0.048)
	_plate(Vector3(0,0.86,0),Vector3(1.36,0.88,0.64),BLACK,0.078)
	_plate(Vector3(0,0.88,0.31),Vector3(1.10,0.73,0.105),ALLOY,0.048)
	_plate(Vector3(0,0.88,0.37),Vector3(1.028,0.66,0.037),GRAPHITE,0.016)
	for s in [-1,1]:
		_plate(Vector3(0.49*s,0.53,0),Vector3(0.17,0.97,0.51),ALLOY,0.057)
		_plate(Vector3(0.61*s,0.823,0),Vector3(0.217,0.85,0.68),BONE,0.074)
		_plate(Vector3(0.626*s,0.84,0.34),Vector3(0.031,0.438,0.016),BRASS)
		_plate(Vector3(0.698*s,0.978,0),Vector3(0.06,0.053,0.49),OXIDE)
		_lathe(Vector3(0.602*s,0.588,0.346),0.036,0.016,0.014,BLACK,Basis.IDENTITY,8)
		for j in 7: _plate(Vector3(0.45*s,0.72+j*0.052,0.398),Vector3(0.066,0.023,0.026),BLACK)
	for j in 6:
		_plate(Vector3(0,0.17+j*0.038,0.231),Vector3(0.68,0.021,0.041),BLACK)
	_lathe(Vector3(0,0.87,0.40),0.309,0.213,0.053,SILVER,Basis.IDENTITY,32)
	_lathe(Vector3(0,0.87,0.42),0.29,0.211,0.064,BLACK,Basis.IDENTITY,32)
	_plate(Vector3(0,1.30,0),Vector3(1.15,0.078,0.48),GRAPHITE,0.032)
	_plate(Vector3(0,1.347,0),Vector3(0.89,0.025,0.28),BLACK)
	_plate(Vector3(0,1.362,0),Vector3(0.786,0.014,0.058),BRASS)

func _build_crown()->void:
	_lathe(Vector3.ZERO,0.259,0.17,0.088,COPPER,Basis.IDENTITY,32)
	_lathe(Vector3(0,0,0.044),0.23,0,0.033,BLACK,Basis.IDENTITY,32)
	_lathe(Vector3(0,0,0.056),0.208,0.192,0.023,BRASS)
	_marks(Vector3(0,0,0.05),0.249,0.016,0.029,20,BLACK)
	_marks(Vector3(0,0,0.055),0.243,0.037,0.045,4,BONE)

func _build_lever()->void:
	_lathe(Vector3.ZERO,0.104,0,0.59,ALLOY,AXLE,16)
	for s in [-1,1]:
		_plate(Vector3(0.231*s,0.117,0.027),Vector3(0.066,0.284,0.068),SILVER,0.02)
	_lathe(Vector3(0,0.24,0.027),0.073,0,0.69,OXIDE,AXLE,16)
	for s in [-1,1]: _lathe(Vector3(0.29*s,0.24,0.027),0.079,0,0.025,BRASS,AXLE,16)

func _build_probe()->void:
	_lathe(Vector3(0,0.069,0),0.38,0,0.135,BLACK,DECK,16)
	_lathe(Vector3(0,1.082,0),0.081,0,2.117,SILVER,DECK,12)
	_lathe(Vector3(0,1.10,0),0.084,0.06,1.23,FIRE,DECK,12)
	_plate(Vector3(0,2.28,0),Vector3(1.68,0.56,0.26),ALLOY,0.086)
	_plate(Vector3(0,2.28,0.125),Vector3(1.52,0.42,0.05),BLACK,0.02)

func _build_bearing()->void:
	_lathe(Vector3(0,0.051,0),0.64,0,0.091,BLACK,DECK,36)
	_lathe(Vector3(0,0.10,0),0.564,0.403,0.056,ALLOY,DECK,36)
	_lathe(Vector3(0,0.127,0),0.504,0.465,0.024,BRASS,DECK,36)
	_lathe(Vector3(0,0.166,0),0.332,0,0.162,COPPER,DECK,36)
	_lathe(Vector3(0,0.21,0),0.276,0,0.13,GRAPHITE,DECK,24)
	_marks(Vector3(0,0.279,0),0.221,0.051,0.122,12,SILVER,DECK)

func _build_spindle()->void:
	_plate(Vector3(0,1.45,0),Vector3(0.69,2.91,0.69),GRAPHITE,0.089)
	for s in [-1,1]:
		_plate(Vector3(0.30*s,1.45,0),Vector3(0.16,2.61,0.59),BONE,0.062)
		_lathe(Vector3(0.431*s,1.56,0),0.062,0,2.91,COPPER,DECK,12)
	_plate(Vector3(0,0.89,0.344),Vector3(0.41,1.09,0.027),BLACK)
	_lathe(Vector3(0,2.2,0.336),0.36,0.30,0.061,ALLOY)
	_lathe(Vector3(0,2.2,0.342),0.309,0,0.073,BLACK)

func _build_flywheel()->void:
	_lathe(Vector3.ZERO,0.597,0.39,0.202,BLACK,DECK,32)
	_lathe(Vector3.ZERO,0.613,0.58,0.056,COPPER,DECK,32)
	_marks(Vector3.UP*0.096,0.518,0.04,0.101,24,BRASS,DECK)
	for i in 12:
		var rot:=Basis(Vector3.UP,TAU*i/12.0)
		_plate(rot.z*0.599,Vector3(0.162,0.15,0.046),ALLOY,0.016,rot)

func _build_capture()->void:
	_lathe(Vector3.ZERO,1.704,1.541,0.125,GRAPHITE,DECK,48)
	_lathe(Vector3.ZERO,1.723,1.699,0.055,FIRE,DECK,48)
	_lathe(Vector3.ZERO,1.542,1.525,0.055,FIRE,DECK,48)
	for i in 16:
		var rot:=Basis(Vector3.UP,TAU*i/16)
		_plate(rot.z*1.651,Vector3(0.177,0.212,0.214),ALLOY,0.033,rot)
		_plate(rot.z*1.756,Vector3(0.069,0.124,0.025),FIRE,0,rot)

func _build_pillar()->void:
	# Symmetric ribbed plinth with a raised safety rail below the top.
	_plate(Vector3(0,1.49,0),Vector3(3.55,2.98,3.55),GRAPHITE,0.106)
	_plate(Vector3(0,2.91,0),Vector3(3.6,0.18,3.6),ALLOY,0.082)
	_plate(Vector3(0,0.214,0),Vector3(3.6,0.428,3.6),BLACK,0.103)
	for s in [-1,1]:
		_plate(Vector3(0,2.744,1.77*s),Vector3(3.31,0.071,0.026),FIRE)
		_plate(Vector3(1.77*s,2.744,0),Vector3(0.026,0.071,3.31),FIRE)
		for i in 7:
			_plate(Vector3(0.967*s,0.55+i*0.324,1.77),Vector3(0.221,0.066,0.062),ALLOY)
		for j in [-1,1]:
			_plate(Vector3(1.562*s,1.55,1.562*j),Vector3(0.488,2.3,0.488),ALLOY,0.097)

func _build_wall()->void:
	for i in 9:
		var p:=Vector3(i*2-8,1.6,0)
		_plate(p,Vector3(1.993,3.2,1.11),GRAPHITE,0.067)
		_plate(p+Vector3(0,1.439,0),Vector3(1.946,0.085,1.128),SILVER)
		_plate(p+Vector3(0,0,0.52),Vector3(1.714,2.56,0.17),ALLOY,0.07)
		_plate(p+Vector3(0,1.249,0.566),Vector3(1.56,0.036,0.092),BRASS)
		for s in [-1,1]:
			for t in [-1,1]:
				_lathe(p+Vector3(0.72*s,0.99*t,0.608),0.045,0,0.027,BLACK,Basis.IDENTITY,6)

func _build_lift()->void:
	_plate(Vector3(0,-0.115,0),Vector3(2.62,0.27,2.62),GRAPHITE,0.082)
	_plate(Vector3(0,-0.172,0),Vector3(2.64,0.045,2.64),BRASS,0.016)
	_lathe(Vector3(0,-0.224,0),1.10,0,0.21,BLACK,DECK,32)
	_lathe(Vector3(0,-0.31,0),0.94,0.72,0.115,COPPER,DECK,32)
	_plate(Vector3(0,0.031,0),Vector3(2.18,0.063,2.18),COPPER,0.03)
	_lathe(Vector3(0,0.055,0),0.92,0.85,0.027,BLACK,DECK,36)
	_lathe(Vector3(0,0.060,0),0.78,0.756,0.02,BRASS,DECK,36)
	_marks(Vector3(0,0.066,0),0.89,0.028,0.05,36,SILVER,DECK)
	for side in [-1,1]:
		var pin:=Vector3(1.472*side,0,0)
		_plate(pin+Vector3(-0.174*side,-0.11,0),Vector3(0.27,0.194,0.42),ALLOY,0.032)
		_lathe(pin,0.224,0.14,0.54,ALLOY,DECK,16)
		_lathe(pin+Vector3.UP*0.185,0.229,0.14,0.071,BONE,DECK,16)
		_lathe(pin+Vector3.DOWN*0.185,0.229,0.14,0.056,BRASS,DECK,16)
		for edge in [-1,1]:
			var corner:=Vector3(1.17*side,0.025,1.17*edge)
			_lathe(corner,0.101,0.057,0.038,SILVER,DECK,10)
			_lathe(corner,0.06,0,0.024,BLACK,DECK,8)

func _build_guide()->void:
	_lathe(Vector3(0,3.98,0),0.109,0,7.96,SILVER,DECK,12)
	_lathe(Vector3(0,3.7,0),0.114,0.08,0.32,FIRE,DECK,12)
	_plate(Vector3(0,0.195,0),Vector3(0.45,0.39,0.45),GRAPHITE,0.056)
	_plate(Vector3(0,7.697,0),Vector3(0.45,0.52,0.45),GRAPHITE,0.056)
	for i in 12:
		var y:=0.55+i*0.56
		_lathe(Vector3(0,y,0),0.113,0.089,0.043,GRAPHITE,DECK,12)

func _build_resonator()->void:
	_lathe(Vector3(0,0.011,0),1.56,0,0.055,BLACK,DECK,48)
	_lathe(Vector3(0,0.047,0),1.521,1.176,0.081,GRAPHITE,DECK,48)
	_marks(Vector3(0,0.089,0),1.34,0.061,0.243,64,SILVER,DECK)
	_lathe(Vector3(0,0.075,0),1.171,1.107,0.058,BRASS,DECK,48)
	for i in 4:
		var angle:=i*PI/2+PI/4
		var off:=Vector3(cos(angle)*1.78,0,sin(angle)*1.78)
		_lathe(off+Vector3.UP*3.7,0.062,0,7.4,SILVER,DECK,10)
		_lathe(off+Vector3.UP*5.1,0.075,0,1.2,FIRE,DECK,10)
		for y in [0.20,7.33]:
			_lathe(off+Vector3.UP*y,0.121,0.057,0.4,GRAPHITE,DECK,12)
			_lathe(off+Vector3.UP*y,0.128,0.079,0.059,COPPER,DECK,12)
	_lathe(Vector3(0,7.607,0),1.953,0.9,0.312,GRAPHITE,DECK,48)
	_lathe(Vector3(0,7.497,0),1.967,1.831,0.058,ALLOY,DECK,48)
	_marks(Vector3(0,7.447,0),1.4,0.17,0.46,24,SILVER,DECK)

func _build_anvil()->void:
	_lathe(Vector3(0,0.005,0),1.044,0,0.078,ALLOY,DECK,32)
	_lathe(Vector3(0,0.04,0),0.922,0,0.012,GRAPHITE,DECK,32)
	_marks(Vector3(0,0.045,0),0.872,0.033,0.08,24,BRASS,DECK)
