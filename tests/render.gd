extends SceneTree
# Run with a graphical Godot build using --script res://tests/render.gd.
func _initialize():
	call_deferred("run")

func run():
	var game=load("res://game/main.tscn").instantiate()
	root.add_child(game)
	game.hud.touch=true
	game._load(0)
	game._pause("start")
	await capture("menu")
	for index in [0,16,18,19,20,21,22,23,24,25,26,27,28,29]:
		game._load(index)
		game._resume()
		if index>8: game.room.apply(2)
		if index>=24 and index<=26: game.room.apply(1)
		for f in 3: await physics_frame
		await capture(str(index))
	game.music.stop()
	for i in 4: await process_frame
	quit()

func capture(label):
	await RenderingServer.frame_post_draw
	var filename=OS.get_environment("AXIOM_CAPTURE")+"/axiom-"+label+".png"
	root.get_texture().get_image().save_png(filename)
	print(label," draw calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
