extends "res://game/fixtures.gd"

signal feedback(text:String)
signal latched
signal stage_changed
signal impact
const Experiment = preload("res://game/experiment.gd")
var experiment
var stage:=0
var budget:=1
var transfer:=0.0
const Catalog = preload("res://game/catalog.gd")
var index:int
var parts:Array
var laws:Array
var active := [false,false,false]
var locks := {}
var solved := false
var doors:Array[Node3D] = []
var status:Label3D
var light:MeshInstance3D
var carriage:Node3D
var rail_x := 0.0
var speed := 0.0
var dock := -6.0
var ledge := Vector3(-4.8,3,-4.5)
var ceiling := Vector3(3.2,7.8,-3)
var contact:MeshInstance3D
var cube:Node3D
var twin:Node3D
var carrying := false
var home:Vector3
var other:Vector3
var sockets:Array = []
var field_shapes:Array = []
var field_origins := [Vector3(-2.2,0,2.2),Vector3(2.2,0,-2.2)]
const RADIUS = 2.85
var center := Vector3(2.8,0,0)
var probe := 4.0
var dial:Node3D
var ring:Node3D
var lengths := [10,12,16,20]
var setting := 0
var readout:Label3D
var veil:StaticBody3D
var glass:Node3D
var emitter:Node3D
var wave:Node3D
var finish:MeshInstance3D
var launched := false
var start_z := 5.0
var end_z := -7.0

func build(id:int) -> void:
	index = id
	budget=1 if id<15 else (3 if id>=28 else 2)
	if id==17: ledge=Vector3(-1,3,-7.8)
	parts = Catalog.ROOMS[id][4]
	laws = Catalog.ROOMS[id][3]
	var shell = preload("res://game/architecture.gd").new()
	add_child(shell)
	shell.build(floori(id/3.0),id%3)
	for x in [-9,9]: solid(Vector3(x,4,0),Vector3(0.45,10,26))
	for z in [-13,13]: solid(Vector3(0,4,z),Vector3(18,10,0.5))
	solid(Vector3(0,-0.5,0),Vector3(18,1,26))
	solid(Vector3(0,8.5,0),Vector3(18,1,26))
	_exit_hall()
	if id>=18:
		for part in parts: locks[part]=false
		_load_experiment()
		return
	for part in parts:
		locks[part] = false
		match part:
			"rail","brake": _rail()
			"mirror","offset","lift": _cargo()
			"metric","skyfield": _metric()
			"ring": _ring()
			"light": _light()
			"roof":
				contact = pad(ceiling,1.7,RED)
				box(ceiling-Vector3.UP*0.04,Vector3(2.9,0.03,2.9),RED,true)
				outline(Vector3(ceiling.x,0.03,ceiling.z),1.6,4,WHITE)
				sign3("↑",Vector3(ceiling.x,5,ceiling.z),0.03,RED)
			"ledge":
				var p := ledge-Vector3.UP*1.5
				box(p,Vector3(3.6,3,3.6),STEEL)
				solid(p,Vector3(3.6,3,3.6))
				box(p+Vector3(0,1.34,0),Vector3(3.64,0.15,3.64),RED,true)
				sign3("↑   03 M",p+Vector3(0,0,1.81))
				contact = pad(ledge,1.55,RED)
			"wall":
				box(Vector3(0,1.6,-4),Vector3(18,3.2,1.1),STEEL)
				box(Vector3(0,3.1,-4),Vector3(18,0.12,1.15),WHITE,true)
				solid(Vector3(0,1.6,-4),Vector3(18,3.2,1.1))
				sign3("↑   CLEARANCE     03.2",Vector3(0,2,-3.43))
			"veil","nearveil": _veil()
	_sync()

func _load_experiment()->void:
	var reserve:=0.0
	if experiment:
		reserve=experiment.reserve
		remove_child(experiment)
		experiment.queue_free()
	active.fill(false)
	experiment=Experiment.new()
	add_child(experiment)
	experiment.build(parts[stage],active,reserve)
	experiment.impact.connect(impact.emit)
	experiment.has_relay=stage+1<parts.size()
	if experiment.has_relay:
		if experiment.orb: experiment.hint+=" A higher capture gives your echo longer."
		if experiment.platform: experiment.hint+=" A wider loop gives your echo longer."
	if stage>0 and experiment.ghost:
		experiment.hint+=" Your last trial banked %.1f extra seconds." % (experiment.reserve*0.75)
	experiment.message.connect(feedback.emit)
	laws=experiment.laws
	_sync()

func _exit_hall() -> void:
	box(Vector3(0,2.25,-12.58),Vector3(4.5,4.5,0.62),INK)
	box(Vector3(0,1.85,-12.23),Vector3(3.32,3.7,0.05),WHITE,true)
	for side in [-1,1]:
		var d := group(Vector3(side*0.83,1.86,-12.1))
		doors.append(d)
		box(Vector3.ZERO,Vector3(1.65,3.72,0.18),STEEL,false,d)
		box(Vector3(-side*0.78,0,0.1),Vector3(0.05,3.72,0.02),INK,false,d)
		box(Vector3(side*1.10,0,-1),Vector3(0.055,0.025,20),WHITE)
	light = box(Vector3(0,3.84,-12.16),Vector3(3.3,0.08,0.04),RED,true)
	status = sign3("LOCKED",Vector3(0,4.15,-12.15),0.004)
	sign3(Catalog.ROOMS[index][5],Vector3(0,5.55,-12.3),0.005,WHITE)
	sign3("EXIT",Vector3(0,0.04,-9.6),0.009,INK).rotation.x=-PI/2

func _rail() -> void:
	rail_x = -4.9 if "light" in parts or "ring" in parts else 0
	if "brake" in parts: dock = -2.0 if index != 2 else -0.5
	for s in [-1,1]:
		box(Vector3(rail_x+s*0.78,0.06,0),Vector3(0.16,0.12,18),INK)
		box(Vector3(rail_x+s*0.78,0.125,0),Vector3(0.07,0.015,18),STEEL)
	pad(Vector3(rail_x,0.1,dock),1.52,RED)
	for s in [-1,1]:
		for j in 6:
			box(Vector3(rail_x+1.66*s,0.04,dock-1.22+j*0.48),Vector3(0.56,0.04,0.2),INK).rotation.y=-0.42
	carriage = group(Vector3(rail_x,0,5))
	box(Vector3(0,0.25,0),Vector3(2,0.32,2.9),INK,false,carriage)
	for s in [-1,1]:
		box(Vector3(0,0.95,s*1.04),Vector3(1.85,1.1,0.45),STEEL,false,carriage)
		box(Vector3(0,1.48,s*1.04),Vector3(1.88,0.1,0.48),RED,true,carriage)
		box(Vector3(s*0.65,0.84,0),Vector3(0.1,0.11,2.1),WHITE,false,carriage)
	for s in [-1,1]:
		for z in [-1,1]:
			box(Vector3(s*0.89,0.28,z*0.95),Vector3(0.44,0.35,0.52),STEEL,false,carriage)
			box(Vector3(s*0.89,0.31,z*0.95),Vector3(0.46,0.055,0.54),RED,true,carriage)
		box(Vector3(0.88*s,0.95,0),Vector3(0.05,0.13,1.8),INK,false,carriage)
	box(Vector3(0,0.135,0),Vector3(2.33,0.008,3.37),Color("0a08085a"),true,carriage)
	var body:=solid(Vector3(0,0.76,0),Vector3(2,1.52,2.67))
	body.reparent(carriage,false)
	for j in 8:
		box(Vector3(0,0.94,-0.7+j*0.2),Vector3(0.69,0.7,0.08),GOLD,false,carriage).rotation.z=j*0.3
	sign3("F    ⇄    −kF",Vector3(0,0.96,1.28),0.0038,WHITE,carriage)
	box(Vector3(rail_x,0.45,-8.9),Vector3(2,0.9,0.25),INK)
	sign3("DOCK",Vector3(rail_x,0.5,-8.74))

func _cargo() -> void:
	cube = core(Vector3(-3,0.66,5),WHITE)
	if "lift" in parts:
		home = Vector3(3.4,5.2,0.5)
		outline(Vector3(home.x,0.035,home.z),1.36,4,RED)
		box(home+Vector3.UP*0.72,Vector3(3,0.18,3),INK)
		box(home+Vector3.UP*0.6,Vector3(2.8,0.1,2.8),RED,true)
		for side in [-1,1]:
			box(home+Vector3(side*1.2,1.7,0),Vector3(0.08,2,0.08),INK)
		sign3("↑",home+Vector3(0,-1,0),0.016)
	else:
		twin = core(Vector3(3,0.66,5),RED)
		home = Vector3(-5,0,-2.2 if "veil" in parts else -1)
		other = Vector3(5,0,-1 if "mirror" in parts else (-9.2 if "veil" in parts else -7))
		sockets = [pad(home,1.35,WHITE),pad(other,1.35,RED)]
		box(Vector3(0,0.03,0),Vector3(0.04,0.04,24),INK)
		if "veil" not in parts:
			box(Vector3(0,1.8,-1),Vector3(0.06,3.6,18),Color("abfaff33"),true)
			solid(Vector3(0,1.8,-1),Vector3(0.06,3.6,18))

func _metric() -> void:
	for p in field_origins:
		field_shapes.append([outline(p+Vector3.UP*0.066,RADIUS,64,GOLD),outline(p+Vector3.UP*0.065,RADIUS,4,CYAN)])
		box(p+Vector3.UP*0.14,Vector3(0.4,0.28,0.4),INK)
		box(p+Vector3.UP*0.3,Vector3(0.35,0.06,0.35),GOLD,true)
	if "skyfield" in parts: sign3("↑",Vector3(0,5,-1),0.02,RED)

func _ring() -> void:
	probe = [4.0,3.0,5.0][[10,11,17].find(index)]
	dial = group(center+Vector3(0,0,6.3))
	box(Vector3(0,0.74,0),Vector3(1.9,1.48,0.56),INK,false,dial)
	box(Vector3(0,1.52,0),Vector3(1.88,0.08,0.54),GOLD,true,dial)
	readout = sign3("",Vector3(0,1.0,0.3),0.0036,WHITE,dial)
	var point := center+Vector3.FORWARD*probe
	box(point+Vector3.UP*0.5,Vector3(0.22,1,0.22),RED,true)
	sign3("R = %d m" % int(probe),point+Vector3.UP*1.5,0.005)
	_update_ring()

func _update_ring() -> void:
	if ring: ring.queue_free()
	var radius:float = lengths[setting] / (4.0 if active[2] else TAU)
	ring = outline(center+Vector3.UP*0.075,radius,64,GOLD)
	readout.text = "C = %d m\nr = %.2f" % [lengths[setting],radius]
	locks.ring = absf(radius-probe)<0.05 or (locks.ring and index!=17)
	if locks.ring: ring.material_override = mat(CYAN,true).duplicate()
	ring.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED

func _light() -> void:
	if "nearveil" in parts: start_z = 2.0
	emitter = group(Vector3(0,0,start_z))
	box(Vector3(0,0.7,0),Vector3(0.88,1.4,0.72),INK,false,emitter)
	box(Vector3(0,1.45,0),Vector3(0.87,0.12,0.7),RED,true,emitter)
	sign3("PULSE",Vector3(0,1.1,0.38),0.0035,WHITE,emitter)
	wave = group(emitter.position)
	box(Vector3(0,0.3,0),Vector3(17.5,0.055,0.11),RED,true,wave)
	box(Vector3(0,1.6,0),Vector3(17.5,3.2,0.04),Color("ff2f181b"),true,wave)
	wave.hide()
	finish = pad(Vector3(0,0,end_z),1.5,GOLD)

func _veil() -> void:
	var z := 5.5 if "nearveil" in parts else -3.4
	veil = solid(Vector3(0,4,z),Vector3(18,8,0.14))
	glass = group(veil.position)
	box(Vector3.ZERO,Vector3(17.9,8,0.08),Color("6fe6ff44"),true,glass)
	for i in [-1,0,1]:
		box(Vector3(0,i*3,0),Vector3(18,0.035,0.09),CYAN,true,glass)
	for i in range(-8,9,2):
		box(Vector3(i,0,0),Vector3(0.03,8,0.1),CYAN,true,glass)
	sign3("PHASE  /  0",Vector3(0,-1,0.06),0.006,WHITE,glass)

func apply(slot:int) -> void:
	if laws[slot].is_empty() or transfer>0: return
	var enable := not bool(active[slot])
	if enable:
		if budget==1: active.fill(false)
		elif active.count(true)>=budget:
			feedback.emit("Two laws active  /  release one first")
			return
	active[slot] = enable
	if cube and active[1] and "lift" in parts: carrying = false
	_sync()

func _sync() -> void:
	if experiment: experiment.sync()
	var shell := get_child(0)
	if shell.has_method("set_law"): shell.set_law(laws[2] if active[2] else "")
	if veil:
		veil.collision_layer = 0 if active[0] else 1
		glass.visible = not active[0]
	if dial: _update_ring()
	for shapes in field_shapes:
		shapes[0].visible = not active[2]
		shapes[1].visible = active[2]

func _flat(a:Vector3,b:Vector3) -> float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func use_at(p:Vector3) -> void:
	if solved: return
	if experiment:
		experiment.use_at(p)
		return
	if cube:
		if locks.get("lift",false): return
		if carrying: carrying=false
		elif p.distance_to(cube.position)<3.6:
			if "lift" in parts and active[1]: apply(1)
			carrying=true
	elif dial and _flat(p,dial.position)<3:
		setting = (setting+1)%lengths.size()
		_update_ring()
	elif emitter and _flat(p,emitter.position)<2.6 and not locks.light:
		if carriage and not locks.brake:
			feedback.emit("Dock the engine first")
			return
		wave.position = emitter.position
		launched = true
		wave.show()

func prompt(p:Vector3) -> String:
	if solved:
		if active[0] and laws[0]=="Reverse g": return "Release Reverse g to descend"
		return "Proceed to the illuminated exit"
	if experiment: return experiment.prompt
	if cube and not locks.get("lift",false):
		if carrying: return "Use  /  release core"
		if p.distance_to(cube.position)<3.6: return "Use  /  take core"
	if dial and _flat(p,dial.position)<3: return "Use  /  cable %d m    •    probe %d m" % [lengths[setting],int(probe)]
	if emitter and not locks.light:
		if launched: return "Run to the gold pad"
		if _flat(p,emitter.position)<2.6: return "Use  /  send pulse"
	if carriage and not (locks.get("brake",false) or locks.get("rail",false)):
		if active[1] and "brake" in parts: return "Apply again to brake"
		if not active[1] and speed==0: return "Object   /   Apply to start"
	if index>=15 and active.count(true)==0: return "Two simultaneous laws available"
	return ""

func tick(dt:float,p:Vector3,forward:Vector3) -> void:
	if solved:
		if experiment and experiment.platform:
			experiment.platform.position.y=move_toward(experiment.platform.position.y,0.0,dt*4.5)
		for door in doors:
			door.position.x=move_toward(door.position.x,signf(door.position.x)*2.56,dt*3)
		return
	if experiment:
		if transfer>0:
			transfer=maxf(0,transfer-dt)
			if transfer==0:
				stage+=1
				_load_experiment()
				stage_changed.emit()
			return
		experiment.step(dt,p)
		if not experiment.complete: return
		locks[parts[stage]]=true
		if stage+1<parts.size():
			transfer=1.0
			feedback.emit("Stage secured  /  changing laws")
			return
	if carriage: _drive(dt)
	if cube: _carry(dt,p,forward)
	if "ledge" in parts and absf(p.y-ledge.y)<0.2 and _flat(p,ledge)<1.6:
		if index!=17 or locks.ring:
			locks.ledge=true
			contact.material_override=mat(CYAN,true)
		else: feedback.emit("Maintain contact with the brass ring")
	if "roof" in parts and p.y>5.9 and _flat(p,ceiling)<1.65: locks.roof=true
	if "wall" in parts and p.z < -4.7: locks.wall=true
	if veil and p.z < veil.position.z-0.42: locks["veil" if "veil" in parts else "nearveil"]=true
	if field_shapes:
		var inside := true
		for origin in field_origins:
			var v:Vector3 = (p-origin).abs()
			var distance := maxf(v.x,v.z) if active[2] else _flat(origin,p)
			if distance>RADIUS: inside=false
		if inside:
			if "skyfield" in parts:
				if p.y>5.9: locks.skyfield=true
			else: locks.metric=true
	if launched:
		wave.position.z -= (2.65 if active[2] else 24.0)*dt
		if wave.position.z<=end_z:
			feedback.emit("Signal arrived first  /  try again")
			launched=false
			wave.hide()
		elif _flat(p,finish.position)<1.46:
			locks.light=true
			launched=false
			wave.hide()
			finish.material_override=mat(CYAN,true)
	solved = not locks.values().has(false)
	if solved:
		light.material_override=mat(CYAN,true)
		status.text="OPEN"
		latched.emit()

func _drive(dt:float) -> void:
	var auto := "rail" in parts
	var key := "rail" if auto else "brake"
	if locks[key]: return
	# Two actuators constrained to one rail frame. Net thrust = F + (-k F).
	var k := 1.0
	if active[1]: k=0.0 if auto else -1.0
	if k!=1:
		speed = minf(6,speed+(1-k)*1.6*dt)
	else: speed = move_toward(speed,0,10*dt)
	carriage.position.z -= speed*dt
	if (auto and carriage.position.z<=dock) or (not auto and speed==0 and absf(carriage.position.z-dock)<=1.32):
		locks[key]=true
		carriage.position.z=dock
		speed=0
		impact.emit()
		feedback.emit("Carriage docked")
	elif carriage.position.z < -7.65:
		speed=0
		carriage.position.z=5
		active[1]=false
		feedback.emit("Overshoot  /  brake before the stripes")

func _carry(dt:float,p:Vector3,forward:Vector3) -> void:
	var lifting := "lift" in parts
	if lifting and locks.lift: return
	if carrying:
		var aim := p+forward*2.15
		aim.x=clampf(aim.x,-7.8,7.8 if lifting else -0.75)
		aim.z=clampf(aim.z,(-2.6 if veil or "wall" in parts else -10.0),10.0)
		aim.y=0.66
		cube.position=cube.position.move_toward(aim,dt*11)
	if lifting:
		cube.position.y=move_toward(cube.position.y,home.y if active[1] else 0.66,dt*3.6)
		if _flat(cube.position,home)<1.3 and cube.position.y>home.y-0.1:
			locks.lift=true
			cube.position=home
			impact.emit()
			feedback.emit("Core seated")
		return
	if active[1]:
		twin.position.x=-cube.position.x
		# In Exclusion, reflection folds across the glass rather than the seam.
		twin.position.z= maxf(-11.8,-6.8-cube.position.z) if veil else cube.position.z
	var a := _flat(cube.position,home)<1.22
	var b := _flat(twin.position,other)<1.22
	sockets[0].material_override=mat(CYAN if a else WHITE,true)
	sockets[1].material_override=mat(CYAN if b else RED,true)
	if a and b: locks["mirror" if "mirror" in parts else "offset"]=true
