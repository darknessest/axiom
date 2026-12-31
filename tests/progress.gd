extends SceneTree
# Load a pre-expansion save and exercise restart, pause, help, then reload.
var failures:=0

func _initialize():
	call_deferred("_test")

func check(ok:bool,why:String):
	if not ok:
		failures+=1
		push_error(why)

func _test():
	var profile=OS.get_environment("AXIOM_TEST_PROFILE")
	if profile.is_empty() or FileAccess.file_exists(profile):
		push_error("A new AXIOM_TEST_PROFILE path is required")
		quit(1)
		return
	var cfg=ConfigFile.new()
	cfg.set_value("game","completed",[0,3,6,17])
	cfg.set_value("game","resume",17)
	cfg.set_value("game","quiet",true)
	cfg.set_value("game","mastered",[0])
	cfg.set_value("game","best_times",{0:8.75})
	check(cfg.save(profile)==OK,"Save fixture")
	var scene=preload("res://game/main.tscn")
	var game=scene.instantiate()
	root.add_child(game)
	await physics_frame
	check(game.index==17 and game.completed==[0,3,6,17] and game.quiet,"Lost existing progress")
	game._menu_action("level22")
	game._action("apply")
	game._action("hint")
	game._action("pause")
	var paused:Vector3=game.actor.position
	for i in 30: await physics_frame
	check(game.actor.position==paused and not game.hud.hint.is_empty(),"Pause must preserve the open tip")
	game.menu._adjust(1)
	game._menu_action("play")
	game._action("restart")
	check(game.hud.hint.is_empty() and not game.room.active.has(true),"Restart kept a law or hint")
	game._menu_action("level29")
	game._action("hint")
	game._action("hint")
	check(game.hud.hint=="","Help failed to close")
	game._action("hint")
	for i in 430: await physics_frame
	check(game.hud.hint.is_empty(),"Hint should fade from play")
	game.free()
	game=scene.instantiate()
	root.add_child(game)
	check(game.index==29 and game.menu._current==29,"Save did not restore the last chamber")
	check(is_equal_approx(game.hud.sensitivity,1.1),"Look sensitivity was lost")
	check(game.completed==[0,3,6,17],"Unsolved attempt was credited")
	check(game.config.get_value("game","mastered")==[0] and game.config.get_value("game","best_times")=={0:8.75},"Legacy data should remain untouched")
	game.free()
	print("Save checks failed: ",failures)
	quit(1 if failures else 0)
