extends SceneTree
# Inspect actual frame buffers and check the same live scene through an unfold.
func _initialize():
	call_deferred("run")

func run():
	var game=load("res://game/main.tscn").instantiate()
	root.add_child(game)
	game.hud.touch=true
	game._load(0)
	game._pause("start")
	await capture("title")
	game._resume()
	await capture("impulse")
	game._load(16)
	game._action("apply")
	var current=game.room
	for size in [Vector2i(2034,1398),Vector2i(2670,1878),Vector2i(2034,1398)]:
		root.size=size
		await process_frame
		await process_frame
		assert(game.room==current and game.room.active[2])
		var hud=game.hud
		for i in 3:
			var slot:Rect2=hud._slot_rect(i)
			assert(not slot.has_point(Vector2(hud._bounds.x*0.5,slot.get_center().y)))
			assert(not slot.grow(46).has_point(hud._button("use")))
		await capture(str(size.x))
	game.music.stop()
	for i in 5: await process_frame
	quit()

func capture(label):
	await RenderingServer.frame_post_draw
	var filename=OS.get_environment("AXIOM_CAPTURE")+"/axiom-"+label+".png"
	var frame=root.get_texture().get_image()
	print(label," size ",frame.get_size()," calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	frame.save_png(filename)
