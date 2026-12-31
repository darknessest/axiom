extends SceneTree
# Drive the actual CharacterBody3D, HUD and menus with simulated input.
var game
var failures := 0

func _initialize():
	call_deferred("run")

func check(ok:bool,what:String):
	if not ok:
		push_error(what)
		failures+=1

func frames(n:int):
	for f in n: await physics_frame

func tap(p:Vector2):
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = p
		event.pressed = down
		root.push_input(event,true)

func run():
	game=preload("res://game/main.tscn").instantiate()
	root.add_child(game)
	game._load(0)
	game._pause("start")
	await frames(2)
	var menu=game.menu
	tap(menu.offset+menu._targets[0].get_center()*menu.scale)
	check(game.running,"menu start")
	var hud=game.hud
	tap(hud.offset+hud._button("apply")*hud.scale)
	await frames(260)
	check(game.room.solved,"touch propulsion")
	var button:=InputEventJoypadButton.new()
	button.button_index=JOY_BUTTON_START
	button.pressed=true
	root.push_input(button,true)
	check(not game.running,"controller pause")
	root.push_input(button,true)
	check(game.running,"controller resume")
	game._load(3)
	var trigger:=InputEventJoypadMotion.new()
	trigger.axis=JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value=0.8
	root.push_input(trigger,true)
	root.push_input(trigger,true)
	await frames(80)
	check(game.actor.position.y>6,"held controller trigger toggled multiple times")
	game._load(5)
	await frames(5)
	game._action("slot0")
	game._action("apply")
	button.button_index=JOY_BUTTON_A
	root.push_input(button,true)
	await frames(73)
	check(game.actor.position.y>4.0,"low gravity jump")
	game._load(16)
	await frames(3)
	game._action("slot0")
	game._action("apply")
	game._action("slot2")
	game._action("apply")
	hud._stick=Vector2.UP
	await frames(55)
	game._action("use")
	await frames(180)
	check(game.room.solved,"transmission race with collision and game speed")
	check(not game.running and menu._mode=="clear","walk through the released exit")
	print("First-person control failures: ",failures)
	quit(1 if failures else 0)
