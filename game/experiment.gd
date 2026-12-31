extends "res://game/fixtures.gd"
## One live experiment. Linked chambers replace this child between stages while
## the room, campaign record and architecture persist.
const Data = preload("res://game/catalog.gd")
const EXAMPLE := {"orbit":18,"counter":19,"double":20,"bounce":21,"freeze":22,
	"pendulum":23,"echo":24,"slip":25,"loft":26,"return":25}
const ORIGIN := Vector3(0,0,6)
const HUB := Vector3(0,0,1.5)
const CONSOLE := Vector3(0,0,5.75)
const HIGH := Vector3(4,0,-6.8)
const A := Vector3(-4,0,5.5)
const B := Vector3(4,0,-6.8)
const FLOOR_Y = 0.64
const LOW_EDGE = 4.5
const HIGH_EDGE = 5.7
const MAX_SAMPLES = 260

signal message(code:String)
signal impact
var reserve:=0.0
var triple_lock:=false
var kind:String
var active:Array
var laws:Array
var hint:String
var complete:=false
var fraction:=0.0
var barrier:StaticBody3D
var pane:Node3D
var lamp:MeshInstance3D
var receiving:MeshInstance3D

# Signed area is integrated in the plane relative to the starting pad.
var drawing:=false
var departed:=false
var previous:=Vector2.ZERO
var area:=0.0
var direction:=0
var circuits:=0
var powered:=false
var height:=0.0
var platform:Node3D
var winding:MeshInstance3D
var meter:MeshInstance3D
var trail:MultiMeshInstance3D
var trace_pos:=Vector3.ZERO
var traced:=0

# Energy gain is applied only at impacts. Stasis holds position AND velocity.
var orb:Node3D
var released:=false
var bounce_speed:=0.0
var hits:=0
var captured:=false

# The echo samples the actual player path in local time (30 Hz, fixed memory).
var delay:=4.0
var samples:=PackedVector3Array()
var cursor:=0
var recorded:=0
var accumulator:=0.0
var ghost:Node3D
var plate_a:MeshInstance3D
var plate_b:MeshInstance3D
var point_b:=B
var returning:=false
var recorder:MeshInstance3D
var destination:MeshInstance3D

func build(part:String,states:Array,charge:=0.0) -> void:
	kind=part
	reserve=charge
	active=states
	var sample:Array=Data.ROOMS[EXAMPLE[part]]
	laws=sample[3]
	hint=sample[2]
	match part:
		"orbit","counter","double": _loop_setup()
		"bounce","freeze","pendulum": _bounce_setup()
		_: _echo_setup()
	sync()

func _distance(p:Vector3,q:Vector3)->float:
	return Vector2(p.x-q.x,p.z-q.z).length()

func _glass(z:float)->void:
	barrier=solid(Vector3(0,4,z),Vector3(18,8,0.12))
	pane=group(barrier.position)
	box(Vector3.ZERO,Vector3(18,8,0.08),Color("67e8fc35"),true,pane)
	for x in range(-8,9,2):
		box(Vector3(x,0,0),Vector3(0.026,8,0.12),CYAN,true,pane)
	for y in [-3,0,3]:
		box(Vector3(0,y,0),Vector3(18,0.04,0.12),CYAN,true,pane)
	mark("phase",Vector3(1,-1.25,0.09),1.15,CYAN,pane)

func sync() -> void:
	if pane:
		barrier.collision_layer=0 if active[0] else 1
		pane.visible=not active[0]
	if platform and not active[2] and not complete:
		lamp.material_override=mat(GOLD,true)
		_reset_trace()
		powered=false
		height=0
		platform.position.y=0
	if ghost and not active[1]:
		ghost.hide()
		cursor=0
		recorded=0
		accumulator=0

func can_use(p:Vector3)->bool:
	return orb!=null and not (active[2] or complete) and _distance(p,CONSOLE)<2.65

func use_at(p:Vector3)->void:
	if orb and _distance(p,CONSOLE)<2.65 and not complete:
		if active[2]:
			message.emit("blocked")
			return
		orb.position.y=1.48
		bounce_speed=0
		released=true
		hits=0

func step(dt:float,p:Vector3)->void:
	if complete: return
	if platform: _loop_step(dt,p)
	elif orb: _bounce_step(dt,p)
	else: _echo_step(dt,p)

func _loop_setup()->void:
	if kind=="counter": _glass(1.5)
	direction=-1 if kind=="counter" else (1 if kind=="double" else 0)
	outline(HUB+Vector3.UP*0.035,4.5,112,GOLD)
	for i in 12:
		var az:=TAU*i/12.0
		var point:=HUB+Vector3(sin(az)*4.5,0.06,cos(az)*4.5)
		box(point,Vector3(0.07,0.03,0.54),WHITE,true).rotation.y=az
	outline(HUB+Vector3.UP*0.04,0.92,48,RED)
	box(HUB+Vector3.UP*1.54,Vector3(0.68,3.08,0.68),INK)
	for y in [0.2,1.4,2.95]:
		box(HUB+Vector3.UP*y,Vector3(0.73,0.08,0.73),GOLD,true)
	winding=mark("ring" if direction==0 else "clockwise",HUB+Vector3(0,2.2,0.36),0.56,Color("c29bff"))
	if direction<0: winding.scale.x*=-1
	meter=box(HUB+Vector3(0,0.34,0.36),Vector3(0.18,0.87,0.02),CYAN,true)
	meter.hide()
	platform=group(ORIGIN)
	box(Vector3.ZERO,Vector3(2.5,0.07,2.5),INK,false,platform)
	lamp=box(Vector3.UP*0.052,Vector3(2.2,0.04,2.2),GOLD,true,platform)
	for side in [-1,1]:
		box(ORIGIN+Vector3(side*1.47,3,0),Vector3(0.09,6,0.1),STEEL)
		box(ORIGIN+Vector3(side*1.47,3.7,0),Vector3(0.14,0.34,0.18),RED,true)
	outline(ORIGIN+Vector3.UP*3.7,1.35,4,RED)
	if kind=="double": outline(ORIGIN+Vector3.UP*7.7,1.35,4,GOLD)
	trail=MultiMeshInstance3D.new()
	var strip:=BoxMesh.new()
	strip.size=Vector3(0.13,0.018,0.24)
	strip.material=mat(CYAN,true)
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=strip
	mm.instance_count=192
	mm.visible_instance_count=0
	trail.multimesh=mm
	add_child(trail)

func _reset_trace()->void:
	drawing=false
	departed=false
	traced=0
	area=0
	previous=Vector2.ZERO
	trail.multimesh.visible_instance_count=0
	meter.hide()

func _loop_step(dt:float,p:Vector3)->void:
	var v:=Vector2(p.x-ORIGIN.x,p.z-ORIGIN.z)
	var within:=v.length()<=1.24
	if powered:
		if not within:
			powered=false
			_reset_trace()
			height=0
			platform.position.y=0
			message.emit("blocked")
			return
		height=minf(3.7,height+dt*2.7)
		platform.position.y=height
		fraction=height/3.7
		if p.y>=3.55 and height>=3.55:
			if kind=="double":
				complete=active[0] and p.y>=6
			else: complete=true
		return
	fraction=clampf(absf(area)/32,0,1)
	meter.visible=fraction>0.01
	if meter.visible:
		meter.scale.y=fraction
		meter.position.y=0.34+0.435*fraction
		var valid:=direction==0 or signf(area)==direction
		meter.material_override=mat(CYAN if valid else RED,true)
	if not active[2]: return
	if within and not drawing and p.y<0.3:
		drawing=true
		trace_pos=p
	if not drawing: return
	area+=0.5*previous.cross(v)
	previous=v
	if v.length()>3: departed=true
	if _distance(trace_pos,p)>0.26:
		var t:=Transform3D(Basis(Vector3.UP,atan2(p.x-trace_pos.x,p.z-trace_pos.z)),Vector3(p.x,0.115,p.z))
		trail.multimesh.set_instance_transform(traced%192,t)
		traced+=1
		trail.multimesh.visible_instance_count=mini(traced,192)
		trace_pos=p
	if not (within and departed and p.y<0.3): return
	if absf(area)<32 or (direction!=0 and signf(area)!=direction):
		message.emit("blocked")
	elif kind=="double" and circuits==0:
		reserve=clampf((absf(area)-32)/52,0,1)
		circuits=1
		direction=-1
		winding.scale.x*=-1
		message.emit("return")
	else:
		var work:=clampf((absf(area)-32)/52,0,1)
		reserve=(reserve+work)*0.5 if circuits else work
		powered=true
		lamp.material_override=mat(CYAN,true)
	_reset_trace()

# The field supplies upward velocity via the normal character collision solver.
func guide_vertical(y:float,vy:float)->float:
	if not complete and powered and active[2] and y<height:
		return maxf(vy,minf(3.1,(height-y)*24))
	return vy

func _bounce_setup()->void:
	if kind=="freeze": _glass(-2.2)
	box(CONSOLE+Vector3.UP*0.61,Vector3(1.5,1.22,0.78),INK)
	box(CONSOLE+Vector3.UP*1.25,Vector3(1.51,0.1,0.79),GOLD,true)
	mark("hand",CONSOLE+Vector3(0,0.68,0.4),0.74,GOLD)
	orb=core(Vector3(-2,1.48,0.3),WHITE)
	var base:=Vector3(-2,0,0.3)
	outline(base+Vector3.UP*0.055,1.65,56,GOLD)
	for i in 4:
		var angle:=i*PI/2+PI/4
		var off:=Vector3(cos(angle)*1.61,0,sin(angle)*1.61)
		box(base+off+Vector3.UP*3.7,Vector3(0.09,7.4,0.09),STEEL)
		box(base+off+Vector3.UP*5.1,Vector3(0.14,1.2,0.14),RED,true)
	for y in [LOW_EDGE,HIGH_EDGE]: outline(base+Vector3.UP*y,1.68,56,RED)
	box(base+Vector3.UP*7.48,Vector3(3.2,0.19,3.2),INK)
	if kind!="bounce":
		receiving=pad(HIGH,1.5,GOLD)
		var upper:=kind=="pendulum"
		mark("diamond",HIGH+Vector3.UP*2.35,0.98,GOLD)
		if upper:
			mark("up",HIGH+Vector3.UP*3.35,0.78,CYAN)
			outline(HIGH+Vector3.UP*7.78,1.62,4,GOLD)

func _bounce_step(dt:float,p:Vector3)->void:
	if released and not active[2]:
		# Ballistic segment followed by a collision with the resonator floor.
		orb.position.y+=bounce_speed*dt-4.9*dt*dt
		bounce_speed-=9.8*dt
		if orb.position.y<=FLOOR_Y:
			var impact_speed:=sqrt(maxf(0,bounce_speed*bounce_speed+19.6*(orb.position.y-FLOOR_Y)))
			var residual:=clampf((-bounce_speed-impact_speed)/9.8,0,dt)
			bounce_speed=impact_speed*(1.34 if active[1] else 0.74)
			orb.position.y=FLOOR_Y+bounce_speed*residual-4.9*residual*residual
			bounce_speed-=9.8*residual
			hits+=1
			if bounce_speed>1.3: impact.emit()
			if bounce_speed<0.42: released=false
		if orb.position.y>6.98:
			released=false
			orb.position.y=1.48
			message.emit("blocked")
	var y:=orb.position.y
	var band:=y>=LOW_EDGE and y<=HIGH_EDGE
	captured=released and band and (active[2] or kind=="bounce")
	fraction=clampf(y/7,0,1)
	if captured:
		var gain:=clampf((y-LOW_EDGE)/(HIGH_EDGE-LOW_EDGE),0,1)
		if kind=="bounce":
			complete=true
			return
		var upper:=kind=="pendulum"
		complete=_distance(p,HIGH)<1.45 and (p.y>6 if upper else p.y<0.25)
		if complete:
			reserve+=gain
			receiving.material_override=mat(CYAN,true)

func _echo_setup()->void:
	if kind in ["slip","return"]: _glass(-0.65)
	if kind=="loft":
		point_b.y=3
		var base:=point_b-Vector3.UP*1.5
		solid(base,Vector3(3.6,3,3.6))
		box(base,Vector3(3.6,3,3.6),STEEL)
		box(base+Vector3.UP*1.32,Vector3(3.62,0.12,3.62),RED,true)
		mark("up",base+Vector3.BACK*1.81,1.0,CYAN)
	delay={"echo":4.0,"slip":1.7,"loft":2.1,"return":1.35}[kind]
	if kind in ["loft","return"]:
		delay=snappedf(delay+reserve*0.75,0.1)
	samples.resize(MAX_SAMPLES)
	plate_a=pad(A,1.52,CYAN)
	plate_b=pad(point_b,1.52,GOLD)
	recorder=mark("ring",A+Vector3.UP*2.35,0.92,CYAN)
	destination=mark("diamond",point_b+Vector3.UP*2.35,1.0,GOLD)
	for icon in [recorder,destination]:
		icon.material_override=icon.material_override.duplicate()
		icon.material_override.billboard_mode=BaseMaterial3D.BILLBOARD_FIXED_Y
		icon.material_override.billboard_keep_scale=true
	if kind=="return":
		triple_lock=true
		hint="Record on cyan. Cross with all powers. Restore time to record again, then slow it to return."
	ghost=group(A)
	var glass_body:=Color("69fafb77")
	box(Vector3(0,1.56,0),Vector3(0.39,0.39,0.39),glass_body,true,ghost)
	box(Vector3(0,1.57,0),Vector3(0.41,0.038,0.41),CYAN,true,ghost)
	for i in 6:
		box(Vector3(0,1.18-i*0.16,0),Vector3(0.64-i*0.067,0.128,0.33),glass_body,true,ghost)
	ghost.hide()

func _on_plate(p:Vector3,q:Vector3)->bool:
	return absf(p.y-q.y)<0.3 and _distance(p,q)<1.42

func _echo_step(dt:float,p:Vector3)->void:
	var origin:=point_b if returning else A
	var dest:=A if returning else point_b
	# Use a ring buffer so a long attempt never allocates a longer replay.
	var period:=roundi(delay*30)
	var slowing:bool=active[2]
	var pace:=0.25 if slowing else 1.0
	if active[1]:
		accumulator+=dt*pace
		while accumulator>=1.0/30:
			accumulator-=1.0/30
			samples[cursor]=p
			cursor=(cursor+1)%MAX_SAMPLES
			recorded=mini(recorded+1,MAX_SAMPLES)
		if recorded>period:
			var start:=posmod(cursor-1-period,MAX_SAMPLES)
			ghost.position=samples[start].lerp(samples[(start+1)%MAX_SAMPLES],accumulator*30)
			ghost.visible=_distance(ghost.position,p)>0.58
	var on_origin:bool=active[1] and recorded>period and _on_plate(ghost.position,origin)
	var arrived:=_on_plate(p,dest)
	# Count the contiguous stationary history at the recording end. This is
	# the available head start, even when the local clock changes speed.
	var held:=0
	if active[1]:
		for i in mini(period,recorded):
			if _on_plate(samples[posmod(cursor-1-i,MAX_SAMPLES)],origin): held+=1
			else: break
	fraction=float(held)/period
	var source:=plate_b if returning else plate_a
	var target:=plate_a if returning else plate_b
	source.material_override=mat(WHITE if on_origin else CYAN,true)
	target.material_override=mat(WHITE if arrived else GOLD,true)
	if on_origin and arrived and triple_lock and active.count(true)!=3: return
	if on_origin and arrived:
		if kind=="return" and not returning:
			returning=true
			recorder.position=point_b+Vector3.UP*2.35
			destination.position=A+Vector3.UP*2.35
			message.emit("return")
		else: complete=true
