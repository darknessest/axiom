extends Node3D
const Data = preload("res://game/catalog.gd")
const Chamber = preload("res://game/chamber.gd")
var hud = preload("res://game/hud.gd").new()
var menu = preload("res://game/menu.gd").new()
const Hall = preload("res://game/atrium.gd")
const Memory = preload("res://game/memory.gd")
const Force = preload("res://game/force.gd")
const Passage = preload("res://game/passage.gd")
var room
var field
var back_gate:Node3D
var passage:=Passage.new()
var in_hall:=false
var travelling:=false
var transit_time:=0.
var destination:=-1
var fractures:Array=[]
var last_note:=0
var stride:=0.
var pulse:=0.
var screen_kick:=0.
var _gait:=0.
var _approach:=Vector3.ZERO
var _start_fov:=73.
var _swapped:=false
var actor := CharacterBody3D.new()
var camera := Camera3D.new()
var music := AudioStreamPlayer.new()
var effects := {}
var profile := "user://axiom.cfg"
var config := ConfigFile.new()
var index := 0
var completed:Array = []
var last_room:int=Data.ROOMS.size()-1
var running := false
var titles := []
var jump_buffer := 0.0
var remaining := 0.0
var tip_left := 0.0
var quiet := false
signal narration_cue(chamber:int, inscription:String)

func _ready() -> void:
	if OS.has_feature("editor") and OS.has_environment("AXIOM_TEST_PROFILE"):
		profile=OS.get_environment("AXIOM_TEST_PROFILE")
	config.load(profile)
	index = clampi(config.get_value("game","resume",0),0,last_room)
	fractures=config.get_value("game","fractures",[])
	last_note=config.get_value("game","note",0)
	completed = config.get_value("game","completed",[])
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
	camera.far=180
	actor.collision_layer=4
	actor.floor_snap_length=.32
	add_child(passage)
	add_child(hud)
	add_child(menu)
	hud.action.connect(_action)
	menu.action.connect(_menu_action)
	get_viewport().size_changed.connect(_resize)
	_resize()
	if DisplayServer.get_name()!="headless":
		for cue in ["actuate","impact","interlock","passage","launch","stride"]:
			var fx:=AudioStreamPlayer.new()
			fx.stream=load("res://game/"+cue+".wav")
			fx.volume_db={"stride":-19,"impact":-11,"actuate":-8,"passage":-2}.get(cue,-6)
			add_child(fx)
			effects[cue]=fx
	music.stream=preload("res://game/resonance.ogg")
	music.volume_db=-9
	add_child(music)
	if not quiet and DisplayServer.get_name()!="headless": music.play()
	var at_home:bool=config.get_value("game","atrium",not config.has_section_key("game","resume"))
	if at_home:
		_load_hall()
	else:
		_load(index)
	_pause("start")

func _play(cue:String,pitch:float=1.0)->void:
	if effects.has(cue):
		effects[cue].pitch_scale=pitch
		effects[cue].play()

func _save() -> void:
	config.set_value("game","resume",index)
	config.set_value("game","completed",completed)
	config.set_value("game","atrium",in_hall)
	config.set_value("game","fractures",fractures)
	config.set_value("game","note",last_note)
	config.set_value("game","quiet",quiet)
	config.set_value("game","sensitivity",hud.sensitivity)
	config.save(profile)

func _detach()->void:
	if note_timer>0: _end_note()
	back_gate=null
	if room:
		remove_child(room)
		room.queue_free()
	camera.position=Vector3(0,1.63,0)
	_gait=0.
	stride=0.
	pulse=0.
	screen_kick=0.

func _add_field()->void:
	field=Force.new()
	room.add_child(field)
	field.build(in_hall,fractures)
	field.sound.connect(_play)
	field.broken.connect(_fracture)

func _fracture(_id:int)->void:
	screen_kick=.08
	_play("interlock",1.24)
	_toast("ok")
	if fractures.size()==3: room.open_express()
	_save()

func _load_hall()->void:
	_detach()
	in_hall=true
	room=Hall.new()
	add_child(room)
	room.build(completed)
	_add_field()
	if fractures.size()>=3: room.open_express()
	_enter_stage()
	actor.position=Vector3(-3.4,.035,21.)
	actor.rotation.y=-.14
	camera.rotation.x=.066
	hud.selected=0
	_save()

func _load(id:int) -> void:
	_detach()
	in_hall=false
	index=id
	room=Chamber.new()
	add_child(room)
	room.build(id)
	var trace:=Memory.new()
	room.add_child(trace)
	trace.build(id)
	room.latched.connect(trace.resolve)
	_add_field()
	# The amber return gate is always behind the arrival point.
	var back:=preload("res://game/threshold.gd").new()
	room.add_child(back)
	back.position=Vector3(0,2.1,12.12)
	back.rotation.y=PI
	back.build(Color("ffb456"),true,true)
	back_gate=back
	room.feedback.connect(_toast)
	room.latched.connect(_unlock)
	room.stage_changed.connect(_enter_stage)
	room.impact.connect(_play.bind("impact"))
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
	hud.cue=""
	hud.gauge_slot=-1
	hud.rebound=false
	hud.can_use=false
	hud.carrying=false
	hud.fraction=0.0
	hud.budget=mini(room.budget,3-room.laws.count(""))
	if room.experiment and room.stage>0:
		_play("interlock",1.24)
	hud.laws=room.laws
	hud.active=room.active
	hud.hint=""
	tip_left=0
	hud.selected=1 if room.laws[1]!="" else (2 if room.laws[2]!="" else 0)
	jump_buffer=0

func _unlock() -> void:
	_play("interlock")
	hud.hint=""
	hud.gauge_slot=-1
	hud.rebound=false
	narration_cue.emit(index,Data.ROOMS[index][5])
	_toast("ok")

func _pause(mode:String) -> void:
	running=false
	room.process_mode=Node.PROCESS_MODE_DISABLED
	if effects.has("passage"): effects.passage.stream_paused=true
	hud.enabled=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	menu.in_hall=in_hall
	menu.completed=completed
	menu.sensitivity=hud.sensitivity
	menu.show_menu(mode,index,completed.size(),titles,not quiet)

func _resume() -> void:
	menu.visible=false
	room.process_mode=Node.PROCESS_MODE_INHERIT
	if effects.has("passage"): effects.passage.stream_paused=false
	hud.enabled=not travelling
	running=true
	if not hud.touch: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if not quiet and not music.playing and DisplayServer.get_name()!="headless": music.play()

func _menu_action(id:String) -> void:
	# A focus interruption can expose the pause menu halfway down a shaft.
	if travelling and (id in ["restart","next","atrium"] or id.begins_with("level")):
		travelling=false
		passage.finish()
		camera.current=true
		camera.position=Vector3(0,1.63,0)
		camera.fov=73.
		if effects.has("passage"): effects.passage.stop()
	match id:
		"play":
			_resume()
			if in_hall and not config.get_value("game","arrived",false) and not travelling:
				config.set_value("game","arrived",true)
				_save()
				_start_note(Passage.NOTES[0])
		"atrium":
			_resume()
			if not in_hall: _travel(-1)
		"next":
			_load((index+1)%Data.ROOMS.size())
			_resume()
		"restart":
			if in_hall: _load_hall()
			else: _load(index)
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
	if not running or travelling: return
	match id:
		"pause": _pause("pause")
		"restart":
			if in_hall: _load_hall()
			else: _load(index)
		"hint":
			if not room.solved:
				var help_text:String=room.experiment.hint if room.experiment else Data.ROOMS[index][2]
				if in_hall:
					help_text="Follow gold to a gate. Fly with cyan. Tap the hand to pull, then throw at red knots."
					if fractures.size()==3: help_text="The gold shortcut beside the flock leads to your next missing desk."
				if note_timer>0: _end_note()
				hud.hint=help_text if hud.hint=="" else ""
				tip_left=7.0
		"jump": jump_buffer=0.17
		"use":
			if field.held:
				field.use(camera)
				screen_kick=.06
			elif not in_hall and room.can_use(actor.position):
				room.use_at(actor.position)
			else:
				field.use(camera)
		"apply":
			if in_hall and hud.selected==1:
				field.impulse(camera)
				pulse=.32
				room.active[1]=true
				screen_kick=.09
				return
			var before:bool=room.active[hud.selected]
			room.apply(hud.selected)
			if before!=room.active[hud.selected]:
				_play("actuate",0.79 if before else 1.06)
		_:
			if id.begins_with("slot"):
				var slot:=int(id.right(1))
				if room.laws[slot]!="": hud.selected=slot

func _toast(symbol:String) -> void:
	hud.cue=symbol
	remaining=0.8

func _update_hud(dt:float) -> void:
	if remaining>0:
		remaining-=dt
		if remaining<=0: hud.cue=""
	if tip_left>0:
		tip_left-=dt
		if tip_left<=0: hud.hint=""
	hud.can_use=room.can_use(actor.position) or field.held!=null or field.focused!=null
	hud.carrying=room.carrying or field.held!=null
	hud.throw_ready=field.held!=null
	if room.experiment and not room.solved:
		var rig=room.experiment
		hud.fraction=clampf(rig.fraction,0.0,1.0)
		hud.rebound=rig.orb!=null and rig.released and not rig.captured
		hud.gauge_slot=-1
		if rig.ghost and rig.active[1]: hud.gauge_slot=1
		if rig.platform and rig.active[2]: hud.gauge_slot=2

var note_timer:=0.
func _start_note(note:String)->void:
	passage.line=note
	passage.fill=0.
	passage.opacity=0.
	passage.veil.show()
	note_timer=3.65

func _end_note()->void:
	note_timer=0.
	passage.finish()

func _travel(to:int,note:="")->void:
	if travelling: return
	if note_timer>0: _end_note()
	travelling=true
	transit_time=0.
	destination=to
	_swapped=false
	_start_fov=camera.fov
	_approach=camera.global_position
	actor.velocity=Vector3.ZERO
	hud.enabled=false
	room.process_mode=Node.PROCESS_MODE_DISABLED
	passage.begin(note)
	_play("passage")

func _cross(dt:float)->void:
	transit_time+=dt
	var length:=2.56 if passage.line.is_empty() else 3.2
	var f:=clampf(transit_time/length,0.,1.)
	passage.sample(f)
	if f<.108:
		var step:=pow(f/.108,2.)
		camera.global_position=_approach-camera.global_basis.z*(step*.56)
		camera.fov=lerpf(_start_fov,90.,step)
	elif f<.89:
		passage.cam.current=true
		if f>=.42 and not _swapped:
			_swapped=true
			if destination<0: _load_hall()
			else: _load(destination)
			room.process_mode=Node.PROCESS_MODE_DISABLED
	else:
		camera.current=true
		camera.fov=73.+10.*(1.-smoothstep(.89,1.,f))
	if f>=1.:
		passage.finish()
		travelling=false
		room.process_mode=Node.PROCESS_MODE_INHERIT
		hud.enabled=true
		camera.fov=73.

func _depart()->void:
	var fresh:=index not in completed
	if fresh: completed.append(index)
	var note:=""
	var milestone:=floori(completed.size()/3.)
	if fresh and milestone>last_note and completed.size()%3==0:
		last_note=milestone
		note=Passage.NOTES[mini(10,milestone)]
	var to:=-1 if index%3==2 or completed.size()==30 and fresh else index+1
	_save()
	_travel(to,note)

func _physics_process(dt:float) -> void:
	if not running: return
	if travelling:
		_cross(dt)
		return
	if note_timer>0:
		note_timer-=dt
		passage.opacity=smoothstep(0.,.42,note_timer)*smoothstep(0.,.35,3.65-note_timer)
		passage.ink.queue_redraw()
		if note_timer<=0: _end_note()
	if pulse>0:
		pulse-=dt
		if pulse<=0 and in_hall: room.active[1]=false
	var look:Vector2=hud.look_delta(dt)
	actor.rotate_y(-look.x)
	camera.rotation.x=clampf(camera.rotation.x-look.y,-1.47,1.47)
	var axis:Vector2=hud.movement()
	var wish:Vector3=actor.basis*Vector3(axis.x,0,axis.y)*(8.5 if in_hall else 5.85)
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
	if personal=="Lift":
		var rise:=clampf((8.3-actor.position.y)*3.,-4.9,6.1)
		actor.velocity.y=move_toward(actor.velocity.y,rise,dt*40)
	if room.experiment:
		actor.velocity.y=room.experiment.guide_vertical(actor.position.y,actor.velocity.y)
	actor.move_and_slide()
	var pace:=Vector2(actor.velocity.x,actor.velocity.z).length() if actor.is_on_floor() else 0.
	stride+=dt*pace
	if stride>2.42:
		stride-=2.42
		_play("stride",.91+fmod(_gait,.2))
	_gait+=dt*pace*1.3
	screen_kick=move_toward(screen_kick,0,dt*.41)
	camera.position=Vector3(.013*sin(_gait)*pace/6.,1.63+.0029*pace*sin(2.*_gait),screen_kick)
	field.tick(dt,camera,in_hall and room.active[2],room.active[1] and room.laws[1]=="Buoyant")
	var fast:bool=room.active[2] and room.laws[2]=="Slow light"
	camera.fov=lerpf(camera.fov,73.0+(10*axis.length() if fast else 0.0),dt*5)
	room.tick(dt,actor.position,-actor.basis.z)
	_update_hud(dt)
	if in_hall:
		if room.chosen>=0: _travel(room.chosen)
	elif absf(actor.position.x)<1.56 and actor.position.y<1.:
		if room.solved and room.threshold.aperture>=.7 and actor.position.z < -11.35: _depart()
		elif actor.position.z>11.55: _travel(-1)
	if not in_hall: back_gate.advance(dt)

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
