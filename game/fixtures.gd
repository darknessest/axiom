extends Node3D
## Metric construction helpers. All playable fixtures use metre units.
const RED = Color("fb4326")
const WHITE = Color("fff3db")
const INK = Color("1e2225")
const STEEL = Color("525457")
const CYAN = Color("5ce4f1")
const GOLD = Color("ffbf65")
var materials := {}

func mat(c:Color, lit:bool=false) -> StandardMaterial3D:
	var key := c.to_html()+str(lit)
	if not materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.63
		if lit: m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if c.a < 1:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		materials[key] = m
	return materials[key]

func group(p:Vector3) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = p
	return n

func box(p:Vector3, size:Vector3, c:Color, lit:=false, root:Node3D=self) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat(c,lit)
	root.add_child(n)
	n.position = p
	return n

func solid(p:Vector3, size:Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	shape.shape = bounds
	body.position = p
	body.add_child(shape)
	add_child(body)
	return body

# Flat stencil marks face local +Z. One shared mesh per design, one draw per
# mark, including multi-stroke emblems. Coordinates use a 20-unit icon grid.
const Glyph = preload("res://game/glyphs.gd")
var _stencils := {}

func _stroke(vertices:PackedVector3Array, path:PackedVector2Array, width:=2.2) -> void:
	for i in range(1,path.size()):
		var axis := (path[i]-path[i-1]).normalized()
		var edge := axis.orthogonal()*width*0.5
		var extension := axis*width*0.18
		var a := path[i-1]-extension
		var b := path[i]+extension
		for point in [a+edge,b-edge,a-edge,b-edge,a+edge,b+edge]:
			vertices.append(Vector3(point.x,-point.y,0)*0.05)

func _arc(vertices:PackedVector3Array, origin:Vector2, radius:float, from:float, to:float, width:=2.2) -> void:
	var path := PackedVector2Array()
	for i in 33:
		path.append(origin+Vector2.from_angle(lerpf(from,to,i/32.0))*radius)
	_stroke(vertices,path,width)

func stencil(shape:String) -> ArrayMesh:
	if _stencils.has(shape):
		return _stencils[shape]
	var verts := PackedVector3Array()
	match shape:
		"up":
			for y in [-7,1]:
				_stroke(verts,[Vector2(-8,y+6),Vector2(0,y),Vector2(8,y+6)],3.0)
		"lock":
			_arc(verts,Vector2(0,-2),5,PI,TAU,2.7)
			_stroke(verts,[Vector2(-6,3),Vector2(6,3)],9)
		"hand":
			var hand:=PackedVector2Array()
			for i in range(0,Glyph.HAND.size(),2):
				hand.append(Vector2(Glyph.HAND[i],Glyph.HAND[i+1])*0.625)
			_stroke(verts,hand,1.5)
		"phase":
			_stroke(verts,[Vector2(-9,0),Vector2(9,0)])
			_stroke(verts,[Vector2(4,-5),Vector2(9,0),Vector2(4,5)])
			for side in [-1,1]:
				_stroke(verts,[Vector2(0,side*3),Vector2(0,side*9)])
		"opposed":
			for side in [-1,1]:
				_stroke(verts,[Vector2(2*side,0),Vector2(9*side,0)])
				_stroke(verts,[Vector2(5*side,-4),Vector2(9*side,0),Vector2(5*side,4)])
		"ring":
			_arc(verts,Vector2.ZERO,8,0,TAU,2.7)
		"diamond":
			_stroke(verts,[Vector2(0,-9),Vector2(9,0),Vector2(0,9),Vector2(-9,0),Vector2(0,-9)],2.8)
		"clockwise":
			_arc(verts,Vector2.ZERO,7.4,0.68,TAU-0.18)
			_stroke(verts,[Vector2(2,-3),Vector2(7,-0.5),Vector2(10,-6)])
		"check":
			_stroke(verts,[Vector2(-8,0),Vector2(-2,6),Vector2(8,-6)],2.8)
		_:
			# The dial and its target use the same four-position light pattern.
			assert(shape.begins_with("dots"))
			for i in int(shape.right(1)):
				_arc(verts,Vector2(i*5-7.5,0),0.84,0,TAU,1.8)
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_stencils[shape]=mesh
	return mesh

func mark(shape:String,p:Vector3,size:float,c:Color,root:Node3D=self) -> MeshInstance3D:
	var n:=MeshInstance3D.new()
	n.mesh=stencil(shape)
	n.material_override=mat(c,true)
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n)
	n.position=p
	n.scale=Vector3.ONE*size
	return n

const Machinery:=preload("res://game/hardware.gd")
var machinery:=Machinery.new()
static var _shadow_material:ShaderMaterial
static var _membrane_shader:Shader

# Projected contact shading only costs a single transparent quad per device.
func contact_shadow(p:Vector3,w:float,d:float,host:Node3D=self)->MeshInstance3D:
	if not _shadow_material:
		_shadow_material=ShaderMaterial.new()
		_shadow_material.shader=Shader.new()
		_shadow_material.shader.code="""
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
varying float strength;
void vertex(){
	// Lifting a core enlarges its shadow. Let the same transform soften it.
	strength=clamp(1.0-2.0*(length(MODEL_MATRIX[0].xyz)-1.0),0.2,1.0);
}
void fragment() {
	vec2 q=abs(UV*2.-1.);
	q*=q;
	float shade=1.-smoothstep(0.04,0.84,dot(q,q));
	ALBEDO=vec3(0.005,0.010,0.013);
	ALPHA=0.56*shade*shade*strength;
}"""
	var quad:=QuadMesh.new()
	quad.size=Vector2(w,d)
	var n:=MeshInstance3D.new()
	n.mesh=quad
	n.material_override=_shadow_material
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.rotation.x=-PI*0.5
	n.position=p+Vector3.UP*0.008
	host.add_child(n)
	return n

# A moving band of oblique interference makes the surface legible from either side.
func membrane(host:Node3D,width:float,height:float)->MeshInstance3D:
	if not _membrane_shader:
		_membrane_shader=Shader.new()
		_membrane_shader.code="""
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
varying vec2 st;
void vertex(){ st=VERTEX.xy; }
void fragment(){
	vec2 l=abs(fract(st*vec2(0.54,0.42)-0.5)-0.5);
	vec2 seam=1.0-smoothstep(vec2(0.),fwidth(l)*1.25+vec2(0.003),l);
	float frame=max(seam.x,seam.y);
	float fresnel=pow(max(0.,1.-abs(dot(NORMAL,VIEW))),2.);
	float scan=fract(0.24*st.y+0.083*st.x-0.18*TIME+0.045*sin(st.x*3.+TIME));
	float flare=exp(-19.*scan);
	float ripple=0.5+0.5*cos(104.*scan);
	float falloff=1.-smoothstep(0.,0.055,min(UV.y,1.-UV.y));
	float glow=fresnel*0.28+flare*(0.2+0.18*ripple)+falloff*0.43+0.4*frame;
	vec3 tint=vec3(0.23,0.70,0.84)+glow*vec3(0.24,0.45,0.36);
	ALBEDO=OUTPUT_IS_SRGB? tint:pow(tint,vec3(2.2));
	ALPHA=clamp(0.17+glow,0.,0.88);
}"""
	var sheet:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(width,height)
	sheet.mesh=quad
	var material:=ShaderMaterial.new()
	material.shader=_membrane_shader
	sheet.material_override=material
	host.add_child(sheet)
	return sheet

func pad(p:Vector3,r:float,c:Color,inverted:=false)->MeshInstance3D:
	var base:=machinery.attach(self,"switch",p)
	base.scale=Vector3(r,1,r)
	if p.y<0.2: contact_shadow(p,r*3.1,r*3.1)
	var lens:=MeshInstance3D.new()
	var surface:=CylinderMesh.new()
	surface.top_radius=r*0.79
	surface.bottom_radius=r*0.79
	surface.radial_segments=48
	surface.rings=1
	surface.height=0.034
	lens.mesh=surface
	lens.material_override=mat(c,true)
	add_child(lens)
	if inverted:
		base.rotation.x=PI
		lens.rotation.x=PI
	lens.position=p+lens.basis.y*0.046
	var disc:=machinery.attach(lens,"switch_disc",Vector3.UP*0.021)
	disc.scale=Vector3(r,1,r)
	# Thin cutouts channel each pad's feedback across the full width of the deck.
	for side in [-1,1]:
		box(Vector3(0,0.005,0.961*side*r),Vector3(r*1.35,0.013,0.041),c,true,lens)

	return lens

func depress(lens:MeshInstance3D,dt:float,down:bool)->void:
	var disc:=lens.get_child(0) as Node3D
	disc.position.y=move_toward(disc.position.y,-0.002 if down else 0.021,dt*0.26)
	for i in [1,2]:
		var strip:MeshInstance3D=lens.get_child(i)
		if strip.material_override!=lens.material_override:
			strip.material_override=lens.material_override

func core(p:Vector3,c:Color,movable:=false)->Node3D:
	var root:=group(p)
	machinery.attach(root,"porcelain" if c==WHITE else "cinnabar")
	var rotor:=machinery.attach(root,"core_rotor")
	root.set_meta("rotor",rotor)
	for i in [-1,1]:
		mark("hand" if movable else "diamond",Vector3(0,0,i*0.606),0.444,GOLD,root).rotation.y=PI if i<0 else 0.0
	return root

func terminal(host:Node3D)->Node3D:
	machinery.attach(host,"podium")
	var face:=machinery.attach(host,"crown",Vector3(0,0.87,0.49))
	mark("hand",Vector3(0,0.87,0.559),0.31,GOLD,host)
	var lever:=machinery.attach(host,"lever",Vector3(0,1.352,-0.035))
	lever.set_meta("face",face)
	contact_shadow(Vector3.ZERO,2.4,1.61,host)
	return lever

func flick(lever:Node3D,dt:float,dial_angle:float,pressed:bool)->void:
	var face:Node3D=lever.get_meta("face")
	face.rotation.z=lerpf(face.rotation.z,dial_angle,1.0-exp(-dt*13))
	lever.rotation.x=lerpf(lever.rotation.x,1.28 if pressed else 0.16,1.0-exp(-dt*23))

func outline(center:Vector3,r:float,count:int,color:Color) -> MeshInstance3D:
	var points := PackedVector3Array()
	var offset := PI/4 if count==4 else 0.0
	for i in range(count+1):
		var a := Vector2.from_angle(offset+TAU*i/count)
		for edge in [-0.05,0.05]:
			var v:Vector2 = a*(r+edge)*(sqrt(2) if count==4 else 1.0)
			points.append(Vector3(v.x,0,v.y))
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP,arrays)
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.position = center
	var m := mat(color,true).duplicate()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	n.material_override = m
	add_child(n)
	return n

func shade_core(body:Node3D,shade:MeshInstance3D)->void:
	shade.position=Vector3(body.position.x,0.081,body.position.z)
	var h:=maxf(body.position.y-0.66,0)
	shade.scale=Vector3.ONE*(1.0+0.086*h)
