extends Node3D
## Metric construction helpers. All playable fixtures use metre units.
const RED = Color("fb4326")
const WHITE = Color("fff3db")
const INK = Color("1e2225")
const STEEL = Color("525457")
const CYAN = Color("80f6ec")
const GOLD = Color("ffc071")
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

func sign3(txt:String,p:Vector3,scale_px:float=0.005,color:Color=WHITE,root:Node3D=self) -> Label3D:
	var n := Label3D.new()
	root.add_child(n)
	n.position = p
	n.text = txt
	n.modulate = color
	n.pixel_size = scale_px
	n.font_size = 64
	n.outline_size = 0
	n.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return n

func pad(p:Vector3, r:float, c:Color) -> MeshInstance3D:
	box(p,Vector3(r*2,0.06,r*2),INK)
	for i in [-1,1]:
		box(p+Vector3(i*(r-0.09),0.04,0),Vector3(0.1,0.02,2*r-0.08),WHITE,true)
		box(p+Vector3(0,0.04,i*(r-0.09)),Vector3(2*r-0.08,0.02,0.1),WHITE,true)
	return box(p+Vector3.UP*0.04,Vector3(2*r-0.38,0.02,2*r-0.38),c,true)

func core(p:Vector3, c:Color) -> Node3D:
	var root := group(p)
	box(Vector3.ZERO,Vector3.ONE*1.12,c,false,root)
	for i in [-1,1]:
		for j in [-1,1]:
			box(Vector3(0,i*0.5,j*0.5),Vector3(1.2,0.19,0.19),INK,false,root)
			box(Vector3(i*0.5,0,j*0.5),Vector3(0.19,1.2,0.19),INK,false,root)
			box(Vector3(i*0.5,j*0.5,0),Vector3(0.19,0.19,1.2),INK,false,root)
		box(Vector3(0,0,i*0.57),Vector3(0.42,0.42,0.04),INK,false,root).rotation.z=PI/4
		box(Vector3(0,0,i*0.6),Vector3(0.22,0.22,0.04),GOLD,true,root).rotation.z=PI/4
	return root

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
