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

func pad(p:Vector3, r:float, c:Color) -> MeshInstance3D:
	box(p,Vector3(r*2,0.06,r*2),INK)
	for i in [-1,1]:
		box(p+Vector3(i*(r-0.09),0.04,0),Vector3(0.1,0.02,2*r-0.08),WHITE,true)
		box(p+Vector3(0,0.04,i*(r-0.09)),Vector3(2*r-0.08,0.02,0.1),WHITE,true)
	return box(p+Vector3.UP*0.04,Vector3(2*r-0.38,0.02,2*r-0.38),c,true)

func core(p:Vector3, c:Color, movable:=false) -> Node3D:
	var root := group(p)
	box(Vector3.ZERO,Vector3.ONE*1.12,c,false,root)
	for i in [-1,1]:
		for j in [-1,1]:
			box(Vector3(0,i*0.5,j*0.5),Vector3(1.2,0.19,0.19),INK,false,root)
			box(Vector3(i*0.5,0,j*0.5),Vector3(0.19,1.2,0.19),INK,false,root)
			box(Vector3(i*0.5,j*0.5,0),Vector3(0.19,0.19,1.2),INK,false,root)
		if movable:
			box(Vector3(0,0,i*0.57),Vector3(0.64,0.64,0.04),INK,false,root)
			mark("hand",Vector3(0,0,i*0.60),0.54,GOLD,root).rotation.y=PI if i<0 else 0.0
			continue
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
