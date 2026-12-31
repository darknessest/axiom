extends RefCounted
## Office from before the accident. Each movable assembly is one mesh.
## The animation channels share the same vertex format across all instances.

const IRON := Color("24282c")
const LIBRARY := Color("314b48")
const WALNUT := Color("75452b")
const BRASS := Color("be8645")
const TRIM := Color("b3a68e")
const PAPER := Color("ded3b7")
const INK := Color("151923")
const CLAY := Color("b03924")
const GLOW := Color("ffce70")
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 tint;
varying vec3 wp;
varying vec3 norm;
varying float self_light;
varying vec3 local;
void vertex() {
    tint = COLOR.rgb;
    self_light = UV.x;
    local = VERTEX;
    float phase = TIME*4.8 + INSTANCE_CUSTOM.x*6.283;
    if (UV.y > 0.5 && UV.y < 1.5) {
        // Paper flexes at a separate fold on each wing.
        float a = (0.32 + (1.0-INSTANCE_CUSTOM.y)*(sin(phase)*0.63 + 0.10*sin(phase*2.0))) * sign(VERTEX.x);
        mat2 r = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
        VERTEX.xy = r * VERTEX.xy;
        NORMAL.xy = r * NORMAL.xy;
        tint *= 0.9 + 0.1*sin(phase);
    } else if (UV.y > 1.5 && UV.y < 2.5) {
        VERTEX.y += 0.023*sin(phase*0.52+VERTEX.z*14.0);
    } else if (UV.y > 2.5) {
        // Each person is a stack of records that is always coming apart.
        float k = floor(VERTEX.y*24.0+0.5);
        // The clerk lifts a hand to send the bird on. The shoulder stays fixed.
        if (UV.y > 3.5) {
            float a = -1.05 - 0.57 * cos(TIME*3.1);
            vec2 elbow = vec2(0.221,1.421);
            VERTEX.xy = mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a))) * (VERTEX.xy-elbow) + elbow;
        }
        VERTEX.x += (0.016+0.12*pow(max(0.0,cos(TIME*3.0+k*0.05)),16.0))*sin(k*360.0+TIME);
        tint *= (0.89+0.11*cos(TIME*3.1+k));
    }
    norm = normalize(mat3(MODEL_MATRIX)*NORMAL);
    wp = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
    vec3 eye = normalize(CAMERA_POSITION_WORLD - wp);
    vec3 n = normalize(norm);
    if (dot(n,eye)<0.0) n = -n;
    float facing = max(0.0,dot(n,eye));
    float l = dot(n,vec3(-0.49,0.79,0.36));
    float edge = pow(1.0-facing,4.0);
    float dust = texture(grain,vec2(local.x + local.y*0.38,local.z + local.y)*0.86).r - 0.5;
    float glint = pow(max(dot(reflect(-eye,n),vec3(-0.49,0.79,0.36)),0.0),24.0);
    vec3 color = tint*(vec3(0.48,0.53,0.59) + vec3(0.64,0.58,0.46)*max(l,0.0) + dust*0.23);
    color += vec3(0.93,0.91,0.82)*(edge*0.14+glint*0.37);
    color = mix(color,tint*(1.0+0.12*l),self_light);
    // Warm brass pool and grain on the desk. The broad pool is centered
    // below the usual resting position of the adjustable shade.
    if (UV.y < 0.5 && local.y>0.735 && local.y<0.92) {
        float spot = 1.0 - smoothstep(0.0,0.66,length(local.xz-vec2(-0.385,0.015)));
        color += 0.23 * spot * vec3(1.,0.64,0.18);
        color += texture(grain, local.xz * vec2(0.31,7.11)).rrr*0.053;
    }
    float haze = min(0.24,length(CAMERA_POSITION_WORLD-wp)*0.007);
    color = mix(color,vec3(0.33,0.38,0.42),haze*(1.0-self_light));
    ALBEDO = OUTPUT_IS_SRGB ? color : pow(max(vec3(0.0),color),vec3(2.2));
}
"""

static var _cache: Dictionary = {}
static var _surface: ShaderMaterial
var _tool:SurfaceTool
var _mode:=0.0

static func mesh(part:String) -> ArrayMesh:
	if not _cache.has(part):
		if not _surface:
			_surface=ShaderMaterial.new()
			var shader:=Shader.new()
			shader.code=SHADER
			_surface.shader=shader
			_surface.set_shader_parameter("grain",preload("res://game/grain.png"))
		_cache[part]=new()._make(part)
	return _cache[part]

func _make(part:String)->ArrayMesh:
	_tool=SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_material(_surface)
	match part:
		"desk": _desk()
		"seat": _seat()
		"memo": _memo()
		"bird": _swallow()
		"clerk": _clerk()
		"lamp": _lamp()
		"cup": _cup()
	var shape:=_tool.commit()
	shape.custom_aabb=shape.get_aabb().grow(0.5)
	return shape

func _tri(a:Vector3,b:Vector3,c:Vector3,color:Color,glow:=0.0)->void:
	_tool.set_normal((b-a).cross(c-a).normalized())
	_tool.set_color(color)
	_tool.set_uv(Vector2(glow,_mode))
	_tool.add_vertex(a)
	_tool.add_vertex(b)
	_tool.add_vertex(c)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color,glow:=0.0)->void:
	_tri(a,b,c,color,glow)
	_tri(a,c,d,color,glow)

# A narrow miter on the exposed edges catches the window light.
func _slab(p:Vector3,extent:Vector3,color:Color,bevel:=0.0,yaw:=0.0,glow:=0.0)->void:
	var x:=Vector3.RIGHT.rotated(Vector3.UP,yaw)
	var z:=Vector3.BACK.rotated(Vector3.UP,yaw)
	var y:=Vector3.UP*extent.y*0.5
	var xx:=x*extent.x*0.5
	var zz:=z*extent.z*0.5
	var lower:=p-y
	var top:=p+y
	var points:Array[Vector3]
	if bevel>0:
		points=[-xx-zz+x*bevel,xx-zz-x*bevel,xx-zz+z*bevel,xx+zz-z*bevel,
			xx+zz-x*bevel,-xx+zz+x*bevel,-xx+zz-z*bevel,-xx-zz+z*bevel]
	else:
		points=[-xx-zz,xx-zz,xx+zz,-xx+zz]
	for i in points.size():
		var a:=points[i]
		var b:=points[(i+1)%points.size()]
		_quad(lower+a,lower+b,top+b,top+a,color,glow)
		_tri(lower,lower+b,lower+a,color.darkened(0.32),glow)
		_tri(top,top+a,top+b,color.lightened(0.05),glow)

func _tube(a:Vector3,b:Vector3,r0:float,r1:float,c:Color,sides:=10,glow:=0.0)->void:
	var axis:=(b-a).normalized()
	var radial:=axis.cross(Vector3.RIGHT if absf(axis.x)<0.75 else Vector3.UP).normalized()
	for i in sides:
		var u:=radial.rotated(axis,TAU*i/sides)
		var v:=radial.rotated(axis,TAU*(i+1)/sides)
		_quad(a+u*r0,b+u*r1,b+v*r1,a+v*r0,c,glow)
		_tri(a,a+u*r0,a+v*r0,c.darkened(0.17),glow)
		_tri(b,b+v*r1,b+u*r1,c,glow)

func _desk()->void:
	# Birch veneer, folded enamel pedestals, inset writing mat, brass edge clips.
	_slab(Vector3(0,0.76,0),Vector3(1.96,0.08,0.94),WALNUT,0.04)
	_slab(Vector3(0,0.73,0),Vector3(1.97,0.017,0.95),BRASS,0.04)
	_slab(Vector3(0,0.804,0.1),Vector3(0.91,0.009,0.63),LIBRARY,0.028)
	_slab(Vector3(0,0.654,0),Vector3(1.6,0.13,0.82),IRON)
	_slab(Vector3(0,0.43,-0.36),Vector3(1.64,0.36,0.05),WALNUT)
	for side in [-1,1]:
		var x:=float(side)*0.664
		_slab(Vector3(x,0.39,-0.02),Vector3(0.415,0.65,0.78),LIBRARY,0.012)
		_slab(Vector3(x,0.04,-0.02),Vector3(0.37,0.08,0.75),IRON)
		for j in 3:
			var y:=0.18+j*0.212
			_slab(Vector3(x,y,0.382),Vector3(0.397,0.201,0.025),LIBRARY.lightened(0.05))
			_slab(Vector3(x,y+0.02,0.398),Vector3(0.126,0.061,0.011),BRASS)
			_slab(Vector3(x,y+0.021,0.405),Vector3(0.11,0.043,0.007),PAPER)
			_slab(Vector3(x,y-0.019,0.419),Vector3(0.149,0.012,0.042),BRASS)
	# File folders and a dog-eared work notice.
	for i in 4:
		var p:=Vector3(0.648,0.82+0.032*i,0.192)
		var a:=0.16*sin(i*9.15)
		_slab(p,Vector3(0.30,0.026,0.385),PAPER,0,a)
		_slab(p+Vector3.UP*0.014,Vector3(0.303,0.005,0.393),CLAY if i%2 else TRIM,0,a)
	_slab(Vector3(0.091,0.811,0.24),Vector3(0.30,0.003,0.20),PAPER,0,-0.14)
	_slab(Vector3(-0.103,0.814,0.30),Vector3(0.195,0.011,0.011),BRASS,0,-0.31)
	# CRT cabinet, inset smoked glass, tuning wheels, dark cooling vents.
	var m:=Vector3(0.12,0.803,-0.218)
	_slab(m+Vector3.UP*0.032,Vector3(0.48,0.064,0.344),IRON,0.04)
	_slab(m+Vector3.UP*0.267,Vector3(0.531,0.407,0.41),TRIM,0.029)
	_slab(m+Vector3(0,0.29,0.206),Vector3(0.475,0.316,0.024),INK)
	_slab(m+Vector3(0,0.29,0.219),Vector3(0.419,0.27,0.01),Color("354e4a"))
	_slab(m+Vector3(0,0.29,0.226),Vector3(0.394,0.003,0.003),Color("a7ffcc"),0,0,1.0)
	for i in 5:
		_slab(m+Vector3(-0.12+i*0.06,0.472,0),Vector3(0.022,0.003,0.224),INK)
	for i in 2:
		var dial:=m+Vector3(0.205-0.065*i,0.093,0.203)
		_tube(dial,dial+Vector3.BACK*0.024,0.02,0.016,IRON)
	_slab(m+Vector3(-0.192,0.09,0.209),Vector3(0.035,0.011,0.009),GLOW,0,0,1)

func _lamp()->void:
	# Two pivot arms support the spun shade.
	_tube(Vector3.ZERO,Vector3.UP*0.038,0.129,0.106,LIBRARY,16)
	var path:=[Vector3.UP*0.035,Vector3(-0.14,0.35,0),Vector3(0.12,0.66,-0.013)]
	for i in 2:
		for side in [-1,1]:
			var v:=Vector3.BACK*float(side)*0.016
			_tube(path[i]+v,path[i+1]+v,0.011,0.011,TRIM,6)
		_tube(path[i]+Vector3.FORWARD*0.034,path[i]+Vector3.BACK*0.034,0.024,0.024,BRASS)
	var e:=Vector3(0.235,0.53,0.049)
	_tube(path[2],e,0.043,0.151,LIBRARY,16)
	_tube(e,e+(e-path[2])*0.047,0.14,0.13,GLOW,16,1.0)

func _cup()->void:
	_tube(Vector3.ZERO,Vector3.UP*0.129,0.046,0.061,CLAY,16)
	_tube(Vector3.UP*0.129,Vector3.UP*0.131,0.055,0.055,INK,16)
	var last:=Vector3(0.044,0.096,0)
	for i in 7:
		var v:=Vector3(0.055+sin(PI*(i+1)/7)*0.041,0.056+cos(PI*(i+1)/7)*0.038,0)
		_tube(last,v,0.008,0.008,CLAY,5)
		last=v

func _seat()->void:
	# The wheeled chair hangs separately from the work surface.
	for i in 5:
		var arm:=Vector3.BACK.rotated(Vector3.UP,i*TAU/5.0)
		var p:=arm*0.33
		_tube(Vector3.UP*0.157,p+Vector3.UP*0.088,0.031,0.019,IRON,6)
		_tube(p+Vector3.UP*0.043-arm*0.02,p+Vector3.UP*0.043+arm*0.02,0.043,0.043,INK)
	_tube(Vector3.UP*0.1,Vector3.UP*0.448,0.056,0.047,TRIM)
	_slab(Vector3.UP*0.436,Vector3(0.44,0.053,0.41),WALNUT,0.05)
	_slab(Vector3.UP*0.506,Vector3(0.526,0.095,0.493),Color("853723"),0.064)
	for s in [-1,1]:
		var p:=Vector3(s*0.178,0.44,0.165)
		_tube(p,p+Vector3(0,0.59,0.16),0.018,0.018,BRASS,7)
		_tube(p+Vector3(s*0.09,0.02,-0.12),p+Vector3(s*0.09,0.26,-0.12),0.016,0.016,TRIM,7)
		_slab(Vector3(s*0.268,0.707,0.038),Vector3(0.059,0.053,0.456),WALNUT,0.022)
	for k in 6:
		_slab(Vector3(0,0.727+k*0.065,0.192+k*0.016),Vector3(0.478,0.062,0.1),Color("853723"),0.047)

func _memo()->void:
	_mode=2
	# Each sheet curls in the shader. Amber punched edge unites them with the birds.
	for j in 4:
		var a:=Vector3(-0.128,0,-0.17+j*0.085)
		_quad(a,a+Vector3.RIGHT*0.256,a+Vector3(0.256,0,0.085),a+Vector3.BACK*0.085,PAPER,0.32)
	var f:=Vector3(-0.088,0.002,-0.13)
	_quad(f,f+Vector3.RIGHT*0.16,f+Vector3(0.16,0,0.017),f+Vector3.BACK*0.017,Color("d57622"),0.86)
	for i in 5:
		var a:=Vector3(-0.084,0.002,-0.073+i*0.031)
		var w:=0.085+sin(i*1.09)*0.038
		_quad(a,a+Vector3.RIGHT*w,a+Vector3(w,0,0.006),a+Vector3.BACK*0.006,LIBRARY)

func _swallow()->void:
	# Local forward is -Z. Fold vertices on the keel stay fixed through a beat.
	var beak:=Vector3(0,0.077,-0.488)
	var breast:=Vector3(0,-0.09,-0.098)
	var brow:=Vector3(0,0.076,-0.231)
	var rump:=Vector3(0,0.031,0.248)
	var top:=Vector3(0,0.028,0.02)
	for s in [-1.0,1.0]:
		var cheek:=Vector3(s*0.068,0.026,-0.188)
		var hip:=Vector3(s*0.043,0.01,0.17)
		_tri(beak,brow,cheek,Color("fff2a1"),1)
		_tri(beak,cheek,breast,Color("fb9d28"),1)
		_tri(breast,cheek,hip,Color("d85317"),1)
		_tri(brow,hip,cheek,Color("ff9423"),1)
		_tri(hip,breast,rump,Color("ffb02c"),1)
		var fork:=Vector3(s*0.206,0.17,0.535)
		_tri(top,hip,fork,Color("ffd456"),1)
		_tri(hip,rump,fork,Color("ec681e"),1)
		_mode=1
		var point:=Vector3(s*0.747,0.15,0.30)
		var joint:=Vector3(s*0.437,0.025,-0.19)
		var aft:=Vector3(s*0.18,0.03,0.217)
		_tri(brow,joint,top,Color("fff5bf"),1)
		_tri(top,joint,point,Color("ffba2b"),1)
		_tri(top,point,aft,Color("ffe07d"),1)
		_tri(aft,rump,top,Color("ef6910"),1)
		_tri(joint,point,point+Vector3(0,-0.016,0.025),Color("e35413"),1)
		_mode=0

func _clerk()->void:
	# A human figure reconstructed one sheet at a time.
	_mode=3
	for i in 44:
		var y:=float(i)/24.0
		var w:=0.12
		var z:=0.0
		if i<23:
			var t:=float(i)/23
			w=0.07+0.038*t-0.013*sin(4.0*PI*t)
			for s in [-1,1]:
				z=s*0.215*(1-t)
				_slab(Vector3(s*0.104,y,z),Vector3(w*1.58,0.019,0.17),GLOW,0,0,0.92)
			continue
		if i<37:
			w=0.162+0.052*smoothstep(27,35,i)
			for s in [-1,1]:
				var f:=float(37-i)/14
				_mode=4 if s==1 else 3
				_slab(Vector3(s*(0.240+f*0.066),y,s*0.134*f),Vector3(0.098,0.019,0.133),GLOW,0,0,0.93)
			_mode=3
		elif i<39: w=0.07
		else: w=0.107*sqrt(1.0-pow((i-41)/2.65,2.0))
		_slab(Vector3(0,y,-0.028),Vector3(w*2.0,0.022,w*1.35+0.032),GLOW,0,0,0.96)
