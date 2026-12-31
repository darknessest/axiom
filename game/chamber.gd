extends "res://game/fixtures.gd"

signal feedback(code:String)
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
var threshold = preload("res://game/threshold.gd").new()
var carriage:Node3D
var thrust:MeshInstance3D
var dock_pad:MeshInstance3D
var turbine:Node3D
var sliders:Array[Node3D]=[]
var wheels:Array[Node3D]=[]
var rotor_speed:=0.0
var drift:=Vector3.ZERO
var cube_shadow:MeshInstance3D
var twin_shadow:MeshInstance3D
var receiver:Node3D
var hubs:Array[Node3D]=[]
var lever:Node3D
var key_down:=0.0
var knob_angle:=0.0
var ring_radius:=0.0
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
var readout:MeshInstance3D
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
				contact = pad(ceiling,1.7,RED,true)
				outline(Vector3(ceiling.x,0.03,ceiling.z),1.6,4,WHITE)
				mark("up",Vector3(ceiling.x,5,ceiling.z),1.3,CYAN)
			"ledge":
				var p := ledge-Vector3.UP*1.5
				machinery.attach(self,"pillar",p-Vector3.UP*1.5)
				contact_shadow(p-Vector3.UP*1.5,5.73,5.73)
				solid(p,Vector3(3.6,3,3.6))
				mark("up",p+Vector3(0,0,1.81),1.0,CYAN)
				contact = pad(ledge,1.55,RED)
			"wall":
				machinery.attach(self,"wall",Vector3(0,0,-4))
				solid(Vector3(0,1.6,-4),Vector3(18,3.2,1.1))
				mark("up",Vector3(0,2,-3.38),1.0,CYAN)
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
	if stage+1<parts.size():
		if experiment.orb: experiment.hint+=" Catch higher for a longer echo."
		if experiment.platform: experiment.hint+=" Wider loops extend your echo."
	experiment.message.connect(feedback.emit)
	laws=experiment.laws
	_sync()

func _exit_hall() -> void:
	add_child(threshold)
	threshold.position=Vector3(0,2.1,-12.05)
	threshold.build(Color("6ae9eb"))
	threshold.icon=mark("lock",Vector3(0,0,.25),.39,RED,threshold)

func _rail() -> void:
	rail_x = -4.9 if "light" in parts or "ring" in parts else 0
	if "brake" in parts: dock = -2.0 if index != 2 else -0.5
	machinery.attach(self,"track",Vector3(rail_x,0,0))
	dock_pad=pad(Vector3(rail_x,0,dock),1.52,RED)
	for s in [-1,1]:
		for j in 6:
			box(Vector3(rail_x+1.66*s,0.04,dock-1.22+j*0.48),Vector3(0.56,0.04,0.2),INK).rotation.y=-0.42
	carriage = group(Vector3(rail_x,0,5))
	machinery.attach(carriage,"runner")
	turbine=machinery.attach(carriage,"reaction",Vector3(0,0.95,0))
	for side in [-1,1]:
		var plunger:=machinery.attach(carriage,"plunger",Vector3(0,0.95,0.59*side))
		if side<0: plunger.rotation.y=PI
		sliders.append(plunger)
		for s in [-1,1]:
			wheels.append(machinery.attach(carriage,"wheel",Vector3(s*0.872,0.352,side*1.03)))
	contact_shadow(Vector3.ZERO,3.8,4.6,carriage)
	var body:=solid(Vector3(0,0.76,0),Vector3(2,1.52,2.67))
	body.reparent(carriage,false)
	thrust=mark("opposed",Vector3(0,0.95,1.352),0.60,GOLD,carriage)

func _running_gear(dt:float)->void:
	var working:bool=active[1] and not (locks.get("rail",false) or locks.get("brake",false))
	rotor_speed=move_toward(rotor_speed,0.55+speed*2.7 if working else 0.0,dt*17.0)
	turbine.rotation.z+=dt*rotor_speed
	# Both piston heads are mechanically coupled to the same rotor.
	var stroke:=cos(turbine.rotation.z)*0.103*minf(1,rotor_speed*0.5)
	sliders[0].position.z=-0.592+stroke
	sliders[1].position.z=0.592-stroke
	for wheel in wheels: wheel.rotation.x=(carriage.position.z-5.0)/0.212
	depress(dock_pad,dt,absf(carriage.position.z-dock)<1.32)

func _cargo() -> void:
	cube = core(Vector3(-3,0.66,5),WHITE,true)
	cube_shadow=contact_shadow(Vector3(-3,0,5),2.27,2.27)
	if "lift" in parts:
		home = Vector3(3.4,5.2,0.5)
		outline(Vector3(home.x,0.035,home.z),1.36,4,RED)
		machinery.attach(self,"switch",home+Vector3.UP*0.83,Basis(Vector3.RIGHT,PI)).scale=Vector3(1.34,1,1.34)
		receiver=machinery.attach(self,"flywheel",home+Vector3.UP*0.723)
		for side in [-1,1]:
			box(home+Vector3(side*1.2,1.78,0),Vector3(0.104,2,0.104),STEEL)
			box(home+Vector3(side*1.18,0.713,0),Vector3(0.24,0.16,1.88),RED,true)
		mark("up",home+Vector3(0,-1,0),1.0,GOLD)
	else:
		twin = core(Vector3(3,0.66,5),RED)
		twin_shadow=contact_shadow(Vector3(3,0,5),2.27,2.27)
		home = Vector3(-5,0,-2.2 if "veil" in parts else -1)
		other = Vector3(5,0,-1 if "mirror" in parts else (-9.2 if "veil" in parts else -7))
		sockets = [pad(home,1.35,WHITE),pad(other,1.35,RED)]
		box(Vector3(0,0.03,0),Vector3(0.04,0.04,24),INK)
		if "veil" not in parts:
			membrane(self,18,3.6).transform=Transform3D(Machinery.AXLE,Vector3(0,1.8,-1))
			solid(Vector3(0,1.8,-1),Vector3(0.06,3.6,18))

func _metric() -> void:
	for p in field_origins:
		field_shapes.append([outline(p+Vector3.UP*0.066,RADIUS,64,GOLD),outline(p+Vector3.UP*0.065,RADIUS,4,CYAN)])
		hubs.append(machinery.attach(self,"bearing",p))
		contact_shadow(p,1.94,1.94)
	if "skyfield" in parts: mark("up",Vector3(0,5,-1),1.3,CYAN)

func _ring() -> void:
	probe = [4.0,3.0,5.0][[10,11,17].find(index)]
	dial = group(center+Vector3(0,0,6.3))
	lever=terminal(dial)
	machinery.attach(dial,"readout")
	mark("dots4",Vector3(0,0.435,0.403),0.93,STEEL,dial)
	readout=mark("dots1",Vector3(0,0.435,0.409),0.93,GOLD,dial)
	var point := center+Vector3.FORWARD*probe
	machinery.attach(self,"probe",point)
	contact_shadow(point,1.37,1.37)
	hubs.append(machinery.attach(self,"bearing",center))
	var target:=lengths.find(int(4*probe))+1
	mark("dots4",point+Vector3(0,2.28,0.16),1.58,STEEL)
	mark("dots%d"%target,point+Vector3(0,2.28,0.17),1.58,RED)
	_update_ring()

func _update_ring() -> void:
	var radius:float = lengths[setting] / (4.0 if active[2] else TAU)
	if not ring:
		ring=outline(center+Vector3.UP*0.075,2.6,96,GOLD)
		ring.scale=Vector3.ONE*radius/2.6
	ring_radius=radius
	readout.mesh=stencil("dots%d"%(setting+1))
	locks.ring = absf(radius-probe)<0.05 or (locks.ring and index!=17)
	ring.material_override=mat(CYAN if locks.ring else GOLD,true).duplicate()
	ring.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED

func _light() -> void:
	if "nearveil" in parts: start_z = 2.0
	emitter = group(Vector3(0,0,start_z))
	lever=terminal(emitter)
	wave = group(emitter.position)
	box(Vector3(0,0.18,0),Vector3(17.5,0.059,0.11),RED,true,wave)
	box(Vector3(0,1.6,0),Vector3(17.5,3.2,0.04),Color("ff2f181b"),true,wave)
	for i in 4:
		box(Vector3(0,0.032,0.25*i),Vector3(17.5,0.023,0.20),Color(1.0,0.23,0.095,0.48-i*0.12),true,wave)
	wave.hide()
	finish = pad(Vector3(0,0,end_z),1.5,GOLD)

func _veil() -> void:
	var z := 5.5 if "nearveil" in parts else -3.4
	veil = solid(Vector3(0,4,z),Vector3(18,8,0.14))
	glass = group(veil.position)
	membrane(glass,17.92,8)
	mark("phase",Vector3(1,-1.25,0.07),1.15,CYAN,glass)

func _animate_hardware(dt:float,p:Vector3)->void:
	if carriage: _running_gear(dt)
	if contact:
		if "roof" in parts: depress(contact,dt,_flat(p,ceiling)<1.65 and p.y>5.9)
		else: depress(contact,dt,_flat(p,ledge)<1.6 and p.y>=ledge.y-0.1)
	if twin and (locks.get("mirror",false) or locks.get("offset",false)):
		var capture:=1.-exp(-dt*12.0)
		cube.position=cube.position.lerp(home+Vector3.UP*0.707,capture)
		twin.position=twin.position.lerp(other+Vector3.UP*0.707,capture)
		for body in [cube,twin]: body.rotation=body.rotation.lerp(Vector3.ZERO,capture)
		shade_core(cube,cube_shadow)
		shade_core(twin,twin_shadow)
		for lens in sockets: depress(lens,dt,true)
	if receiver: receiver.rotation.y+=dt*(2.5 if active[1] else 0.35)
	for hub in hubs: hub.rotation.y+=dt*(1.9 if active[2] else 0.33)
	if lever:
		key_down=maxf(key_down-dt,0)
		flick(lever,dt,knob_angle,key_down>0)
	if ring:
		var radius:=lerpf(ring.scale.x,ring_radius/2.6,1.0-exp(-dt*17.0))
		ring.scale=Vector3.ONE*radius
	if finish: depress(finish,dt,_flat(p,finish.position)<1.46)

func apply(slot:int) -> void:
	if laws[slot].is_empty() or transfer>0: return
	var enable := not bool(active[slot])
	if enable:
		if budget==1: active.fill(false)
		elif active.count(true)>=budget:
			feedback.emit("blocked")
			return
	active[slot] = enable
	if cube and active[1] and "lift" in parts: carrying = false
	_sync()

func _sync() -> void:
	if experiment: experiment.sync()
	if thrust and not (locks.get("brake",false) or locks.get("rail",false)):
		thrust.mesh=stencil("up" if active[1] else "opposed")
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
		if _cargo_docked(): return
		if carrying: carrying=false
		elif p.distance_to(cube.position)<3.6:
			if "lift" in parts and active[1]: apply(1)
			carrying=true
	elif dial and _flat(p,dial.position)<3:
		setting = (setting+1)%lengths.size()
		key_down=0.17
		knob_angle-=PI*0.5
		_update_ring()
	elif emitter and _flat(p,emitter.position)<2.6 and not locks.light:
		if carriage and not locks.brake:
			feedback.emit("blocked")
			return
		key_down=0.30
		knob_angle-=PI*0.5
		wave.position = emitter.position
		launched = true
		wave.show()

func can_use(p:Vector3) -> bool:
	if solved or transfer>0: return false
	if experiment: return experiment.can_use(p)
	if cube and not _cargo_docked():
		return carrying or p.distance_to(cube.position)<3.6
	if dial: return _flat(p,dial.position)<3
	if emitter and not locks.light:
		return _flat(p,emitter.position)<2.6 and (not carriage or locks.brake)
	return false

func tick(dt:float,p:Vector3,forward:Vector3) -> void:
	_animate_hardware(dt,p)
	if solved:
		if experiment and experiment.platform:
			experiment.platform.position.y=move_toward(experiment.platform.position.y,0.0,dt*4.5)
		threshold.advance(dt)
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
			feedback.emit("ok")
			return
	if carriage: _drive(dt)
	if cube: _carry(dt,p,forward)
	if "ledge" in parts and absf(p.y-ledge.y)<0.2 and _flat(p,ledge)<1.6:
		if index!=17 or locks.ring:
			locks.ledge=true
			contact.material_override=mat(CYAN,true)
		else: feedback.emit("blocked")
	if "roof" in parts and p.y>5.9 and _flat(p,ceiling)<1.65:
		locks.roof=true
		contact.material_override=mat(CYAN,true)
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
			feedback.emit("blocked")
			launched=false
			wave.hide()
		elif _flat(p,finish.position)<1.46:
			locks.light=true
			launched=false
			wave.hide()
			finish.material_override=mat(CYAN,true)
	solved = not locks.values().has(false)
	if solved:
		threshold.open()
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
		dock_pad.material_override=mat(CYAN,true)
		thrust.mesh=stencil("check")
		thrust.material_override=mat(CYAN,true)
		speed=0
		impact.emit()
		feedback.emit("ok")
	elif carriage.position.z < -7.65:
		speed=0
		carriage.position.z=5
		active[1]=false
		thrust.mesh=stencil("opposed")
		feedback.emit("blocked")

func _cargo_docked()->bool:
	return locks.get("lift",false) or locks.get("mirror",false) or locks.get("offset",false)

func _carry(dt:float,p:Vector3,forward:Vector3) -> void:
	var lifting := "lift" in parts
	if _cargo_docked(): return
	if carrying:
		# Analytic critically damped tracking yields the same settling rate
		# regardless of physics step. Limit reach before solving the spring.
		var aim := p+forward*2.15
		aim.x=clampf(aim.x,-7.8,7.8 if lifting else -0.75)
		aim.z=clampf(aim.z,(-2.6 if veil or "wall" in parts else -10.0),10.0)
		aim.y=1.02
		var decay:=exp(-21.0*dt)
		var offset:=cube.position-aim
		var rate:=drift+offset*21.0
		var next:=aim+(offset+rate*dt)*decay
		drift=((drift-rate*21.0*dt)*decay).limit_length(11)
		cube.position=cube.position.move_toward(next,dt*11)
	else:
		# Keep some of the hand's horizontal velocity on release. The damped
		# suspension brings it to rest without pushing cores through the veil.
		drift.x*=exp(-dt*8.5)
		drift.z*=exp(-dt*8.5)
		cube.position.x+=drift.x*dt
		cube.position.z+=drift.z*dt
		drift.y=move_toward(drift.y,3.6 if lifting and active[1] else -5.0,dt*18.0)
		cube.position.y+=drift.y*dt
		if cube.position.y<0.66:
			cube.position.y=0.66
			if drift.y<-2.1: impact.emit()
			drift.y=-drift.y*0.18 if drift.y<-0.91 else 0.0
		if lifting and cube.position.y>home.y:
			cube.position.y=home.y
			drift.y=0
	cube.position.x=clampf(cube.position.x,-7.8,7.8 if lifting else -0.75)
	cube.position.z=clampf(cube.position.z,(-2.6 if veil or "wall" in parts else -10.0),10.0)
	cube.rotation=Vector3(drift.z,0,-drift.x)*0.024
	var rotor:Node3D=cube.get_meta("rotor")
	rotor.rotation.z+=dt*(2.2 if carrying or active[1] else 0.26)
	shade_core(cube,cube_shadow)
	if lifting:
		if _flat(cube.position,home)<1.3 and cube.position.y>home.y-0.1:
			locks.lift=true
			cube.position=home
			cube.rotation=Vector3.ZERO
			shade_core(cube,cube_shadow)
			impact.emit()
			feedback.emit("ok")
		return
	if active[1]:
		twin.position.x=-cube.position.x
		twin.position.y=cube.position.y
		twin.rotation=Vector3(cube.rotation.x,0,-cube.rotation.z)
		# In Exclusion, reflection folds across the glass rather than the seam.
		twin.position.z= maxf(-11.8,-6.8-cube.position.z) if veil else cube.position.z
	else:
		twin.position.y=move_toward(twin.position.y,0.66,dt*2.3)
		twin.rotation=twin.rotation.move_toward(Vector3.ZERO,dt*2.0)
	var twin_rotor:Node3D=twin.get_meta("rotor")
	twin_rotor.rotation.z=-rotor.rotation.z if active[1] else 0.0
	shade_core(twin,twin_shadow)
	var a := _flat(cube.position,home)<1.22
	var b := _flat(twin.position,other)<1.22
	sockets[0].material_override=mat(CYAN if a else WHITE,true)
	sockets[1].material_override=mat(CYAN if b else RED,true)
	depress(sockets[0],dt,a)
	depress(sockets[1],dt,b)
	if a and b:
		locks["mirror" if "mirror" in parts else "offset"]=true
		carrying=false
		drift=Vector3.ZERO
		impact.emit()
