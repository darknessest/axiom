extends Node3D
const Data = preload("res://game/catalog.gd")
const Chamber = preload("res://game/chamber.gd")
var hud = preload("res://game/hud.gd").new()
var menu = preload("res://game/menu.gd").new()
var room
var actor := CharacterBody3D.new()
var camera := Camera3D.new()
var music := AudioStreamPlayer.new()
var effects := {}
var profile := "user://axiom.cfg"
var config := ConfigFile.new()
var index := 0
var completed:Array = []
var mastered:Array = []
var best_times:Dictionary = {}
var used_hint:=false
var last_room:int=Data.ROOMS.size()-1
var running := false
var titles := []
var jump_buffer := 0.0
var notice := ""
var remaining := 0.0
var elapsed := 0.0
var quiet := false
signal narration_cue(chamber:int, inscription:String)

func _ready() -> void:
	if OS.has_feature("editor") and OS.has_environment("AXIOM_TEST_PROFILE"):
		profile=OS.get_environment("AXIOM_TEST_PROFILE")
	config.load(profile)
	index = clampi(config.get_value("game","resume",0),0,last_room)
	completed = config.get_value("game","completed",[])
	mastered = config.get_value("game","mastered",[])
	best_times = config.get_value("game","best_times",{})
	hud.sensitivity = clampf(config.get_value("game","sensitivity",1.0),0.4,2.0)
	quiet = config.get_value("game","quiet",false)
	for data in Data.ROOMS: titles.append(data[0])
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius=0.34
	shape.height=1.8
	collision.shape=shape
	collision.position.y=0.9
	actor.add_child(collision)
	add_child(actor)
	actor.add_child(camera)
	camera.position.y=1.63
	camera.fov=73
	camera.near=0.05
	camera.far=70
	add_child(hud)
	add_child(menu)
	hud.action.connect(_action)
	menu.action.connect(_menu_action)
	get_viewport().size_changed.connect(_resize)
	_resize()
	if DisplayServer.get_name()!="headless":
		for cue in ["actuate","impact","interlock"]:
			var fx:=AudioStreamPlayer.new()
			fx.stream=load("res://game/"+cue+".wav")
			fx.volume_db=-6
			add_child(fx)
			effects[cue]=fx
	music.stream=preload("res://game/resonance.ogg")
	music.volume_db=-9
	add_child(music)
	if not quiet and DisplayServer.get_name()!="headless": music.play()
	_load(index)
	_pause("start")

func _play(cue:String,pitch:float=1.0)->void:
	if effects.has(cue):
		effects[cue].pitch_scale=pitch
		effects[cue].play()

func _save() -> void:
	config.set_value("game","resume",index)
	config.set_value("game","completed",completed)
	config.set_value("game","quiet",quiet)
	config.set_value("game","sensitivity",hud.sensitivity)
	config.set_value("game","mastered",mastered)
	config.set_value("game","best_times",best_times)
	config.save(profile)

func _load(id:int) -> void:
	if room:
		remove_child(room)
		room.queue_free()
	index=id
	room=Chamber.new()
	add_child(room)
	room.build(id)
	room.feedback.connect(_toast)
	room.latched.connect(_unlock)
	room.stage_changed.connect(_enter_stage)
	room.impact.connect(_play.bind("impact"))
	elapsed=0
	used_hint=false
	_enter_stage()
	_save()

func _enter_stage() -> void:
	var id:=index
	remaining=0
	actor.position=Vector3(0,0.02,10)
	actor.velocity=Vector3.ZERO
	actor.rotation=Vector3.ZERO
	camera.rotation=Vector3(-0.13,0,0)
	if id<3:
		actor.position.x=-4.5
		actor.rotation.y=-0.37
		camera.rotation.x=-0.15
	camera.fov=73
	hud.title="%02d     /     %s     •     %s" % [id+1,Data.CHAPTERS[floori(id/3.0)],titles[id]]
	hud.goal=Data.ROOMS[id][1]
	hud.gauge=""
	hud.fraction=0.0
	hud.budget=mini(room.budget,3-room.laws.count(""))
	if room.experiment:
		hud.goal=room.experiment.objective
		if room.stage>0:
			_play("interlock",1.24)
			if room.experiment.ghost:
				_toast("Echo reserve   +%.1f s" % (room.experiment.reserve*0.75))
		if room.parts.size()>1:
			hud.title+="    /    %d OF %d" % [room.stage+1,room.parts.size()]
	hud.laws=room.laws
	hud.active=room.active
	hud.hint=""
	hud.prompt=""
	hud.selected=1 if room.laws[1]!="" else (2 if room.laws[2]!="" else 0)
	jump_buffer=0

func _unlock() -> void:
	_play("interlock")
	hud.goal="Exit through the illuminated doors."
	hud.hint=""
	hud.gauge=""
	narration_cue.emit(index,Data.ROOMS[index][5])
	_toast("Interlock released")

func _pause(mode:String) -> void:
	running=false
	hud.enabled=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	menu.completed=completed
	menu.mastered=mastered
	menu.best_times=best_times
	menu.last_time=elapsed
	menu.sensitivity=hud.sensitivity
	menu.show_menu(mode,index,completed.size(),titles,not quiet)

func _resume() -> void:
	menu.visible=false
	hud.enabled=true
	running=true
	if not hud.touch: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if not quiet and not music.playing and DisplayServer.get_name()!="headless": music.play()

func _menu_action(id:String) -> void:
	match id:
		"play": _resume()
		"next":
			_load((index+1)%Data.ROOMS.size())
			_resume()
		"restart":
			_load(index)
			_resume()
		"sensitivity":
			hud.sensitivity=menu.sensitivity
			_save()
		"music":
			quiet=not quiet
			if quiet: music.stop()
			else: music.play()
			_save()
		_:
			if id.begins_with("level"):
				_load(int(id.trim_prefix("level")))
				_resume()

func _action(id:String) -> void:
	if not running: return
	match id:
		"pause": _pause("pause")
		"restart": _load(index)
		"hint":
			if not room.solved:
				used_hint=true
				var help_text:String=room.experiment.hint if room.experiment else Data.ROOMS[index][2]
				hud.hint=help_text if hud.hint=="" else ""
		"jump": jump_buffer=0.17
		"use": room.use_at(actor.position)
		"apply":
			var before:bool=room.active[hud.selected]
			room.apply(hud.selected)
			if before!=room.active[hud.selected]:
				_play("actuate",0.79 if before else 1.06)
		_:
			if id.begins_with("slot"):
				var slot:=int(id.right(1))
				if room.laws[slot]!="": hud.selected=slot

func _toast(message:String) -> void:
	notice=message
	remaining=1.45

func _physics_process(dt:float) -> void:
	if not running: return
	elapsed+=dt
	var look:Vector2=hud.look_delta(dt)
	actor.rotate_y(-look.x)
	camera.rotation.x=clampf(camera.rotation.x-look.y,-1.47,1.47)
	var axis:Vector2=hud.movement()
	var wish:Vector3=actor.basis*Vector3(axis.x,0,axis.y)*5.85
	actor.velocity.x=move_toward(actor.velocity.x,wish.x,32*dt)
	actor.velocity.z=move_toward(actor.velocity.z,wish.z,32*dt)
	var personal:String=room.laws[0] if room.active[0] else ""
	var g:= 19.0
	if personal=="Reverse g": g=-15.0
	if personal=="Low g": g=5.5
	if jump_buffer>0 and actor.is_on_floor():
		actor.velocity.y=7.1
		jump_buffer=0
	jump_buffer-=dt
	actor.velocity.y=clampf(actor.velocity.y-g*dt,-17,17)
	if room.experiment:
		actor.velocity.y=room.experiment.guide_vertical(actor.position.y,actor.velocity.y)
	actor.move_and_slide()
	var fast:bool=room.active[2] and room.laws[2]=="Slow light"
	camera.fov=lerpf(camera.fov,73.0+(10*axis.length() if fast else 0.0),dt*5)
	room.tick(dt,actor.position,-actor.basis.z)
	if room.experiment and not room.solved:
		hud.gauge=room.experiment.gauge
		hud.fraction=room.experiment.fraction
		if room.experiment.returning:
			hud.goal="Leave your echo on B and return through glass to A."
	remaining-=dt
	hud.prompt=notice if remaining>0 else room.prompt(actor.position)
	if room.solved and actor.position.z < -11.35 and absf(actor.position.x)<1.6 and actor.position.y<1:
		if index not in completed: completed.append(index)
		best_times[index]=minf(elapsed,best_times.get(index,INF))
		if not used_hint and elapsed<Data.PAR[index] and index not in mastered:
			mastered.append(index)
		_save()
		_pause("end" if index==last_room else "clear")

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and running:
		_pause("pause")

# Preserve gameplay on a change of display. Limit fragment work independently
# of the HUD so glyphs and hit areas stay native-resolution after an unfold.
func _resize() -> void:
	var size := get_window().size
	if size.x < 1 or size.y < 1: return
	var pixel_budget := 2750000.0 if OS.has_feature("mobile") else 1820000.0
	get_viewport().scaling_3d_scale=clampf(sqrt(pixel_budget / (size.x*size.y)),0.5,1.0)
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
