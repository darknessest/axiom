extends SceneTree
# Test force targeting, collision response, the optional shortcut and a
# physical retreat. Relocate the test observer between shooting stations.
var game
var failures:=0
func _initialize(): call_deferred("_test")
func check(ok:bool,reason:String):
	if not ok:
		push_error(reason)
		failures+=1
func wait_ticks(n:int):
	for tick in n: await physics_frame
func aim(at:Vector3):
	var to:Vector3=at-game.camera.global_position
	var yaw:=atan2(-to.x,-to.z)
	var pitch:=asin(to.normalized().y)
	game.hud._accum=Vector2(game.actor.rotation.y-yaw,game.camera.rotation.x-pitch)/game.hud.sensitivity
	await wait_ticks(4)
func _test():
	var scene:=preload("res://game/main.tscn")
	game=scene.instantiate()
	root.add_child(game)
	game._menu_action("play")
	check(game.in_hall and game.room.gates.size()==10,"missing initial atrium")
	game._action("apply")
	await wait_ticks(120)
	check(game.actor.position.y>7.5,"ascent did not clear gallery height")
	game._action("apply")
	await wait_ticks(90)
	check(game.actor.position.y<.1,"did not land")
	game._action("slot2")
	game._action("apply")
	await wait_ticks(90)
	check(game.field.bodies[0].position.y>1.0,"file did not float")
	game._action("apply")
	await wait_ticks(90)
	for i in 3:
		var base:Vector3=game.field.SOURCES[i]
		var y:=7. if i==2 else 0.
		var observer:=Vector3(base.x,y+.01,base.z+8.)
		game.actor.position=observer
		game.actor.velocity=Vector3.ZERO
		await wait_ticks(4)
		await aim(game.field.bodies[4*i+1].position)
		check(game.hud.can_use,"untargetable body in zone %d"%i)
		game._action("use")
		var body:RigidBody3D=game.field.held
		check(body!=null,"grip failed in zone %d"%i)
		if not body: continue
		await aim(game.field.seals[i].position)
		await wait_ticks(52)
		check(body.position.distance_to(game.camera.global_position)<3.15,"failed pull")
		game._action("use")
		await wait_ticks(32)
		check(game.field.held==null and i in game.fractures,"missing impact in zone %d"%i)
	check(game.room.shortcut!=null,"express passage not restored")
	game._action("slot1")
	game._action("apply")
	check(game.room.active[1],"missing force pulse")
	await wait_ticks(30)
	check(not game.room.active[1],"force pulse remained on")
	game._menu_action("level4")
	await wait_ticks(5)
	game.hud._stick=Vector2.DOWN
	await wait_ticks(26)
	check(game.travelling and game.destination==-1,"rear gate failed")
	await wait_ticks(165)
	check(game.in_hall and game.room.shortcut!=null and game.completed.is_empty(),"return lost shortcut or bypassed puzzle")
	game.free()
	game=scene.instantiate()
	root.add_child(game)
	check(game.in_hall and game.fractures.size()==3 and game.room.shortcut!=null,"failed to restore shortcuts")
	game._menu_action("play")
	game._travel(4)
	await wait_ticks(57)
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game._menu_action("level6")
	await wait_ticks(150)
	check(game.index==6 and not game.travelling and game.camera.current and game.hud.enabled,"selection failed during an interrupted transfer")
	print("Atrium failures: ",failures)
	quit(1 if failures else 0)
