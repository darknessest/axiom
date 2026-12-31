extends "res://game/fixtures.gd"
# Real rigid bodies share the scenery and bounce off one another. Layer 2 keeps
# a stray thrown chair from pinning the player or fouling a puzzle mechanism.
const Batch=preload("res://game/structure.gd")
const Art=preload("res://game/memory_art.gd")
const SOURCES=[Vector3(-6,2.2,9),Vector3(7,3.8,-10),Vector3(-18,10,2)]
var bodies:Array[RigidBody3D]=[]
var shadows:Array[Node3D]=[]
var homes:Array[Vector3]=[]
var seals:Array[Node3D]=[]
var fractured:Array=[]
var held:RigidBody3D
var focused:RigidBody3D
var clock:=0.
var plaza:=false
var cooldown:=0.
var hit_at:=0.
var floating:=false
var _held_shape:MeshInstance3D
signal broken(i:int)
signal sound(id:String,pitch:float)

func build(hall:bool,record:Array)->void:
	plaza=hall
	fractured=record
	if plaza:
		for i in SOURCES.size():
			var base:Vector3=SOURCES[i]
			_make_seal(base,i)
			var ground:=7. if i==2 else 0.
			for j in 4:
				var p:=base+Vector3((1.7+j*.55)*(-1 if i==1 else 1),0,1.8+1.23*j)
				if i==2: p.x=-20+j*1.1
				p.y=ground+.58
				_piece(p,j%3)
		for p in [Vector3(-2,.57,16),Vector3(2.4,.57,12),Vector3(8,.57,5),Vector3(-9,.57,-13),Vector3(19,7.6,-4),Vector3(5,.57,-19)]:
			_piece(p,bodies.size()%3)
	else:
		for p in [Vector3(-6.9,.65,6.6),Vector3(6.7,.58,5.9),Vector3(6.5,.4,-6.8),Vector3(-7.3,.52,-8.4)]:
			_piece(p,bodies.size()%3)
	_held_shape=mark("hand",Vector3.ZERO,.21,GOLD)
	_held_shape.material_override=_held_shape.material_override.duplicate()
	_held_shape.material_override.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	_held_shape.material_override.billboard_keep_scale=true
	_held_shape.hide()

func _piece(p:Vector3,design:int)->void:
	var body:=RigidBody3D.new()
	body.position=p
	body.rotation.y=bodies.size()*1.41
	body.collision_layer=2
	body.collision_mask=3
	body.mass=1.6 if design==1 else 1.
	body.continuous_cd=true
	body.physics_material_override=PhysicsMaterial.new()
	body.physics_material_override.bounce=.38
	body.physics_material_override.friction=.74
	body.contact_monitor=true
	body.max_contacts_reported=3
	body.body_entered.connect(_collision.bind(body))
	var shape:=CollisionShape3D.new()
	var bounds:=BoxShape3D.new()
	match design:
		0:
			var item:=MeshInstance3D.new()
			item.mesh=Art.mesh("seat")
			item.position.y=-.525
			bounds.size=Vector3(.65,1.05,.64)
			body.add_child(item)
		1:
			var b:=Batch.new()
			b.block(Vector3.ZERO,Vector3(.83,.58,.58),Color("434a4e"),Batch.BRASS)
			for s in [-1,1]:
				b.block(Vector3(0,0,s*.3),Vector3(.77,.49,.032),Color("7e7770"),Batch.BRASS)
				for k in [-1,1]:
					b.block(Vector3(s*.304,k*.295,0),Vector3(.046,.025,.59),Color("bd8858"),Batch.BRASS)
				b.block(Vector3(0,.1,s*.33),Vector3(.25,.045,.04),GOLD,Batch.LIT)
			b.finish(body)
			bounds.size=Vector3(.84,.62,.68)
		2:
			var part:=machinery.attach(body,"flywheel")
			part.scale=Vector3.ONE*.66
			bounds.size=Vector3(.76,.76,.36)
	shape.shape=bounds
	body.add_child(shape)
	add_child(body)
	bodies.append(body)
	homes.append(p)
	shadows.append(contact_shadow(Vector3(p.x,p.y-.5,p.z),1.9,1.52))
func _collision(_other:Node,body:RigidBody3D)->void:
	if clock-hit_at>.18 and body.linear_velocity.length_squared()>31:
		sound.emit("impact",.71+fmod(clock,.47))
		hit_at=clock

func _make_seal(p:Vector3,i:int)->void:
	var core:=group(p)
	seals.append(core)
	var b:=Batch.new()
	for j in 3:
		var frame:=Basis(Vector3.BACK,PI/4+j*PI/6)*Basis(Vector3.UP,j*.32)
		for s in [-1,1]:
			b.block(frame.x*.87*s,Vector3(.12,1.81,.12),Color("5f1516"),Batch.BRASS,frame)
			b.block(frame.y*.87*s,Vector3(1.81,.08,.08),RED,Batch.LIT,frame)
	b.block(Vector3.ZERO,Vector3(.95,.95,.95),RED,Batch.LIT,Basis(Vector3.BACK,PI/4))
	b.finish(core)
	if i in fractured: core.hide()
	var post:=Batch.new()
	var y:=7. if i==2 else 0.
	for j in 18:
		var basis_y:=Basis(Vector3.UP,j*TAU/18)
		post.block(Vector3(p.x,y+.032,p.z)+basis_y.x*1.22,Vector3(.12,.046,.33),GOLD,Batch.LIT,basis_y)
	post.finish(self)

func _shatter(i:int)->void:
	fractured.append(i)
	seals[i].hide()
	for j in 12:
		var n:=box(SOURCES[i],Vector3(.07,.08,.29),GOLD if j%3 else RED,true)
		n.rotation=Vector3(j*1.2,j*3.1,j*2.7)
		var d:=Vector3(sin(1.4*j),cos(3.*j)+.2,cos(j*.73))
		var tween:=n.create_tween().set_parallel(true)
		tween.tween_property(n,"position",n.position+d*2.5,.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(n,"scale",Vector3.ZERO,.72)
		tween.chain().tween_callback(n.queue_free)
	broken.emit(i)

func _gravity(v:bool)->void:
	floating=v
	for body in bodies:
		if body!=held:
			body.gravity_scale=0 if floating else 1
			body.sleeping=false
func _aim_target(origin:Vector3,d:Vector3)->int:
	var best:=.946
	var target:=-1
	for j in seals.size():
		if not seals[j].visible: continue
		var r:Vector3=seals[j].position-origin
		var a:=r.normalized().dot(d)
		if a>best and r.length()<25:
			best=a
			target=j
	return target
func use(camera:Camera3D)->bool:
	if held:
		var forward:Vector3=-camera.global_basis.z
		var target:=_aim_target(camera.global_position,forward)
		var v:Vector3=forward*27.+Vector3.UP*.9
		if target>=0:
			var offset:Vector3=seals[target].position-held.position
			v=offset.normalized()*32.+Vector3.UP*offset.length()*.15
		held.gravity_scale=0 if floating else 1
		held.linear_velocity=v
		held.angular_velocity=Vector3(3.1,5.6,-4.)
		sound.emit("launch",1.)
		held=null
		focused=null
		cooldown=.24
		return true
	if focused:
		held=focused
		held.sleeping=false
		held.gravity_scale=0
		held.linear_velocity=Vector3.ZERO
		sound.emit("actuate",.67)
		return true
	return false
func impulse(camera:Camera3D)->void:
	var p:=camera.global_position
	for body in bodies:
		if body==held: continue
		var offset:=body.position-p
		if offset.length()>14: continue
		body.sleeping=false
		var normal:=offset.normalized()
		body.linear_velocity=normal*clampf(22.-offset.length(),8,20)+Vector3.UP*6.
		body.angular_velocity=Vector3(3,5,4)
	sound.emit("launch",.73)
func tick(dt:float,camera:Camera3D,drift:bool,reverse:bool)->void:
	clock+=dt
	cooldown-=dt
	if drift!=floating: _gravity(drift)
	var origin:=camera.global_position
	var ray:Vector3=-camera.global_basis.z
	focused=null
	var best:=.96
	for i in seals.size():
		seals[i].rotation=Vector3(.44*sin(clock+i),clock*.9+i,.44*clock)
		seals[i].position.y=SOURCES[i].y+sin(1.7*clock+i)*.37
	for i in bodies.size():
		var body:=bodies[i]
		var floor_y:=0.
		var pos:=body.position
		if plaza and pos.y>=7 and (absf(pos.x)>15.2 or absf(pos.z+19.8)<2.2): floor_y=7.
		var foot:=Vector3(pos.x,floor_y+.019,pos.z)
		shadows[i].position=foot
		shadows[i].visible=pos.y-floor_y<4.
		if pos.y< -4. or pos.y>21.:
			body.position=homes[i]
			body.linear_velocity=Vector3.ZERO
		if plaza and body.linear_velocity.length_squared()>16.0:
			for j in seals.size():
				if seals[j].visible and pos.distance_squared_to(seals[j].position)<1.9:
					_shatter(j)
		if body==held:
			var target:=origin+ray*2.35+camera.global_basis.x*.83-camera.global_basis.y*.28
			var desired:Vector3=(target-pos)*11.5
			body.linear_velocity=body.linear_velocity.lerp(desired.limit_length(21.),1.-exp(-dt*17.))
			body.angular_velocity=Vector3(.38,1.28,-.43)
		else:
			if floating:
				var goal_y:float=homes[i].y+1.32+.54*sin(clock*1.65+i)
				body.linear_velocity+=Vector3.UP*clampf((goal_y-pos.y)*6.-body.linear_velocity.y*3.,-17.,17.)*dt
				body.angular_velocity=body.angular_velocity.lerp(Vector3(.19,.62,.33),dt)
			elif not plaza:
				var gravity:float=-1. if reverse else 1.
				if body.gravity_scale!=gravity:
					body.gravity_scale=gravity
					body.sleeping=false
			var offset:=pos-origin
			var distance:=offset.length()
			if held or distance>15. or cooldown>0: continue
			var score:=ray.dot(offset.normalized())+.012/maxf(distance,.65)
			if distance<2.1: score+=.19
			if score<=best: continue
			var query:=PhysicsRayQueryParameters3D.create(origin,pos,1)
			if not get_world_3d().direct_space_state.intersect_ray(query).is_empty(): continue
			best=score
			focused=body
	_held_shape.visible=focused!=null and held==null
	if _held_shape.visible:
		_held_shape.position=focused.position+Vector3.UP*.78
