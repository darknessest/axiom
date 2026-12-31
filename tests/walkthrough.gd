extends SceneTree
# Run with a separate user data directory, as playing the game writes progress.
# XDG_DATA_HOME=/tmp/oldwalk godot --headless --fixed-fps 60 --script tests/walkthrough.gd
# Inputs always go through the first-person controls. The normal scene tree
# owns movement, collision, interlock evaluation and chamber transitions.
var game

func _initialize():
	call_deferred("_run")

func _fail(reason: String):
	push_error("Chamber %02d at %s: %s. Locks %s" % [
		game.index + 1, game.actor.position, reason, game.room.locks])
	quit(1)

func _wait_until(condition: Callable, reason: String, frames := 300):
	for frame in frames:
		if condition.call():
			return
		await physics_frame
	_fail(reason)

func _toggle(slot: int):
	game._action("slot%d" % slot)
	game._action("apply")
	await physics_frame

func _walk(x: float, z: float):
	# A proportional stick lets the avatar brake near the goal instead of
	# oscillating around it. Facing down the hall keeps carried cores aligned.
	var target := Vector2(x, z)
	for frame in 720:
		var p: Vector3 = game.actor.position
		var delta := target - Vector2(p.x, p.z)
		if delta.length() < 0.08 or not game.running or game.travelling:
			game.hud._stick = Vector2.ZERO
			return
		game.hud._stick = delta.limit_length()
		await physics_frame
	_fail("could not walk to %s" % target)

func _dock():
	await _toggle(1)
	if game.index == 0:
		await _wait_until(func(): return game.room.locks.rail, "carriage stalled")
		return
	# Cut thrust before the stripes, leaving space for the brake to stop it.
	await _wait_until(func(): return game.room.carriage.position.z <= game.room.dock + 1.65,
		"carriage did not approach dock")
	await _toggle(1)
	await _wait_until(func(): return game.room.locks.brake, "missed dock", 60)

func _jump_to_ledge():
	var ledge: Vector3 = game.room.ledge
	await _walk(ledge.x, ledge.z + 5.5)
	await _toggle(0)
	game._action("jump")
	await _walk(ledge.x, ledge.z)
	await _wait_until(func(): return game.room.locks.ledge, "missed upper contact")
	await _toggle(0)

func _lift_core():
	await _walk(-3, 7.15)
	game._action("use")
	await _walk(3.4, 2.65)
	game._action("use")
	await _toggle(1)
	await _wait_until(func(): return game.room.locks.lift, "missed collector")
	if game.index == 5:
		await _toggle(0)
		game._action("jump")
		await _walk(3.4, -7)
		await _toggle(0)

func _guide_twin():
	await _walk(-3, 7.15)
	game._action("use")
	await _toggle(1)
	# Behind the veil the copy reflects depth as well as lateral position.
	# First place the copy, then unlink it and move the original independently.
	var copy_z: float = 2.4 if game.index == 8 else game.room.other.z
	await _walk(-5, copy_z + 2.15)
	if game.index != 6:
		await _toggle(1)
		await _walk(-5, game.room.home.z + 2.15)
	game._action("use")
	if game.index == 8:
		await _toggle(0)
		await _walk(-5, -5)

func _calibrate():
	await _walk(2.8, 7.5)
	for press in 4:
		if game.room.lengths[game.room.setting] == 4 * game.room.probe:
			break
		game._action("use")
		await physics_frame
	await _toggle(2)

func _race():
	if game.index in [13, 16]:
		await _toggle(0)
	await _walk(0, game.room.start_z + 1.2)
	await _toggle(2)
	game._action("use")
	await _walk(0, -7)

func _solve(id: int):
	if id in [0, 1, 2, 14, 17]:
		await _dock()
	if id in [10, 11, 17]:
		await _calibrate()
	if id in [2, 11, 17]:
		await _jump_to_ledge()
	if id in [9, 15]:
		await _walk(0, 0)
		await _toggle(2)
	if id in [3, 15]:
		if id == 3:
			await _walk(3.2, -3)
		await _toggle(0)
		await _wait_until(func(): return game.room.solved, "missed ceiling contact")
		await _toggle(0)
	if id in [4, 5]:
		await _lift_core()
	if id in [6, 7, 8]:
		await _guide_twin()
	if id in [12, 13, 14, 16]:
		await _race()
	await _wait_until(func(): return game.room.solved, "interlock stayed closed", 90)

func _circuit(kind: String):
	await _walk(0,6)
	await _toggle(2)
	if kind=="counter": await _toggle(0)
	for winding in ([-1,1] if kind=="double" else ([1] if kind=="counter" else [-1])):
		await _walk(4.5*winding,6)
		await _walk(4.5*winding,-3)
		await _walk(-4.5*winding,-3)
		await _walk(-4.5*winding,6)
		await _walk(0,6)
	await _wait_until(func():return game.actor.position.y>3.55,"lift stayed down")
	if kind=="double": await _toggle(0)

func _resonate(kind: String):
	await _walk(0,7)
	await _toggle(1)
	game._action("use")
	await _wait_until(func():return game.room.solved or game.room.experiment.orb.position.y>4.65,"rebound did not amplify")
	if kind=="bounce": return
	await _toggle(2)
	await _toggle(1)
	await _toggle(0)
	await _walk(4,-6.8)

func _relay(kind: String):
	await _walk(-4,5.5)
	await _toggle(1)
	for leg in (2 if kind=="return" else 1):
		var sign_x:=1 if leg==0 else -1
		var goal_z:=-6.8 if leg==0 else 5.5
		await _wait_until(func():return game.room.experiment.fraction>0.999,"could not record A")
		if kind!="echo": await _toggle(2)
		if kind=="return":
			if leg==0: await _toggle(0)
		if kind=="slip":
			await _walk(-0.45,0.12)
			await _toggle(2)
			await _toggle(0)
			await _walk(0.5,-1.5)
			await _toggle(0)
			await _toggle(2)
		if kind=="loft":
			await _walk(4,-2.1)
			await _toggle(2)
			await _toggle(0)
			game._action("jump")
		await _walk(4*sign_x,goal_z)
		if kind=="loft":
			await _toggle(0)
		if kind=="return" and leg==0:
			await _wait_until(func():return game.room.experiment.returning,"handoff failed")
			await _toggle(2)

func _advanced():
	var n:int=game.room.parts.size()
	for stage in n:
		var kind:String=game.room.parts[stage]
		match kind:
			"orbit","counter","double": await _circuit(kind)
			"bounce","freeze","pendulum": await _resonate(kind)
			_: await _relay(kind)
		if stage<n-1:
			await _wait_until(func():return game.room.stage>stage,"did not transfer "+kind)
		else:
			await _wait_until(func():return game.room.solved,"could not finish "+kind)
	if game.room.laws[0]=="Reverse g" and game.room.active[0]: await _toggle(0)
	if game.room.experiment.kind=="loft":
		await _walk(1,-8)

func _wing(n:int):
	game.hud._accum=Vector2(game.actor.rotation.y,game.camera.rotation.x+.13)/game.hud.sensitivity
	await physics_frame
	var goal:Vector3=game.room.POINTS[n]
	var side:=signf(goal.x)
	if goal.y>1:
		# Take the entire ramp and both landings without using levitation.
		await _walk(side*12.7,21.5)
		await _walk(side*12.7,-1.5)
		await _walk(side*16.5,-1.5)
		if game.actor.position.y<6.9: _fail("gallery not connected")
		await _walk(side*18.,goal.z)
	elif goal.z<0:
		await _walk(5,6)
		await _walk(5,-6)
		if side!=0: await _walk(side*8.,goal.z)
	elif side!=0:
		await _walk(side*16.,22.5)
	await _walk(goal.x,goal.z)
	if not game.travelling or game.destination!=n*3: _fail("incorrect wing gate")
	await _wait_until(func():return not game.travelling,"arrival timeout")

func _run():
	game = preload("res://game/main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game._menu_action("play")
	var first:=18 if "advanced" in OS.get_cmdline_user_args() else 0
	if first: game._menu_action("level18")
	for id in range(first,game.titles.size()):
		if game.in_hall:
			await _wing(floori(id/3.))
		if game.in_hall or game.travelling: _fail("wing entry did not complete")
		if game.index != id or not game.running or game.room.solved or game.room.locks.is_empty():
			_fail("unexpected initial state for chamber %d" % (id + 1))
			return
		var started:=Engine.get_physics_frames()
		# Undo the introductory camera yaw with a look gesture.
		game.hud._accum = Vector2(game.actor.rotation.y, game.camera.rotation.x + 0.13) / game.hud.sensitivity
		await physics_frame
		if id>=18: await _advanced()
		else: await _solve(id)
		if id in [0, 1]:
			await _walk(-2.4, -9.25) # skirt the parked engine
		await _walk(-0.75, -11.85) # stay on the white side of the glass seam
		var exit: Vector3 = game.actor.position
		if exit.z >= -11.35 or absf(exit.x) >= 1.6 or exit.y >= 1:
			_fail("did not physically reach the doorway")
			return
		if not game.room.solved or game.room.locks.values().has(false):
			_fail("exit reached with an unresolved objective")
			return
		if not game.running or not game.travelling or game.menu.visible or id not in game.completed:
			_fail("exit failed to start the through ride")
			return
		var solved_frame:=Engine.get_physics_frames()
		await _wait_until(func():return not game.travelling,"ride did not end")
		if game.in_hall!=(id%3==2) or not game.camera.current or not game.hud.enabled:
			_fail("wrong destination or disabled controls")
			return
		print("Walked %02d  %s  %.2f s" % [id + 1, game.titles[id], (solved_frame-started)/float(Engine.physics_ticks_per_second)])
	print("Passed %d consecutive chamber exits." % (game.titles.size()-first))
	quit()
