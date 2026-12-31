extends SceneTree
# Optional geometry audit. Keep the arena free of visible solid intersections.
# godot --headless --script tests/architecture.gd
const Architecture = preload("res://game/architecture.gd")
const Catalog = preload("res://game/catalog.gd")
const PLAY_SPACE := AABB(Vector3(-8.57,.05,-12.52),Vector3(17.14,7.99,25.04))
const BUDGET := 12000
var errors := 0
var peak := 0

func _initialize() -> void:
	call_deferred("_test")

func _fail(id:int, description:String) -> void:
	errors+=1
	push_error("Chamber %d — %s" % [id+1,description])

func _audit(id:int) -> void:
	var stage:=Architecture.new()
	root.add_child(stage)
	stage.build(floori(id/3.0),id%3)
	var meshes:=stage.find_children("*","MeshInstance3D",true,false)
	if meshes.size()!=1 or meshes[0].mesh.get_surface_count()!=1:
		_fail(id,"shell must remain a single mesh with one material")
		stage.free()
		return
	var shell:=meshes[0] as MeshInstance3D
	var arrays:=shell.mesh.surface_get_arrays(0)
	var positions:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var tags:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
	var count:=floori(positions.size()/3.)
	if count<1 or count>BUDGET: _fail(id,"unexpected triangle count %d" % count)
	peak=maxi(peak,count)
	for i in range(0,positions.size(),3):
		# The floor and floating motes belong inside the play space. Other
		# geometry must clear it even under a conservative per-face AABB.
		var kind:=roundi(tags[i].x)
		if kind==Architecture.DUST or kind==Architecture.FLOOR: continue
		var face:=AABB(positions[i],Vector3.ZERO).expand(positions[i+1]).expand(positions[i+2])
		if face.intersects(PLAY_SPACE):
			_fail(id,"structural triangle overhang at %s" % face.get_center())
			break
	stage.free()

func _test() -> void:
	for id in Catalog.ROOMS.size(): _audit(id)
	print("Shells checked %d, peak triangles %d, errors %d" % [Catalog.ROOMS.size(),peak,errors])
	quit(1 if errors else 0)
