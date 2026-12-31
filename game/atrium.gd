extends "res://game/fixtures.gd"
## The concourse is a continuous 52 x 58 m space. Floor, ramps, upper galleries
## and bridges share collision with the player and loose bodies.
const Batch=preload("res://game/structure.gd")
const Door=preload("res://game/threshold.gd")
const STONE=Color("858481")
const IRON=Color("24282c")
const BRASS=Color("aa865e")
const LAMP=Color("ffdda3")
const SCARLET=Color("d82f18")
const DECK:=7.0
const POINTS=[
	Vector3(0,0,-26),Vector3(-24,0,-14),Vector3(-24,0,13),
	Vector3(0,0,27),Vector3(24,0,13),Vector3(24,0,-14),
	Vector3(-24,7,-11),Vector3(-24,7,11),Vector3(24,7,11),Vector3(24,7,-11)]
const PALETTE=["ffca78","79dfea","8af2bf","e6b1ff","ffc986","ff7663","a7e1a4","ffad91","9cbfff","fff4d8"]
var b:=Batch.new()
var gates:Array[Node3D]=[]
var trains:Array[Node3D]=[]
var next_ids:Array[int]=[]
var procession:Node3D
var time:=0.0
var active:=[false,false,false]
var laws:=["Lift","Impulse","Drift"]
var solved:=false
var carrying:=false
var experiment=null
var stage:=0
var budget:=3
var chosen:=-1
var next_wing:=0
var cloud:MultiMeshInstance3D
var floor_beacons:Array[Node3D]=[]
var locks:={}
signal impact

func build(completed:Array)->void:
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("cedce4")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("cfdfec")
	env.ambient_light_energy=.55
	var world:=WorldEnvironment.new()
	world.environment=env
	add_child(world)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-48,-34,0)
	sun.light_energy=1.6
	sun.light_color=Color("fff0d6")
	add_child(sun)
	_hall()
	_tower()
	_bridges()
	_cars()
	for j in 30:
		if not j in completed:
			next_wing=floori(j/3.0)
			break
	for i in POINTS.size():
		var entry:=i*3
		var done:=true
		for j in 3:
			if not (entry+j) in completed:
				entry+=j
				done=false
				break
		next_ids.append(entry)
		var p:Vector3=POINTS[i]
		var door:=Door.new()
		add_child(door)
		door.position=p+Vector3.UP*2.1
		door.rotation.y=angle(i)
		door.build(CYAN if done else Color(PALETTE[i]),true,true)
		gates.append(door)
		var forward:=door.basis.z
		var across:=door.basis.x
		var dye:=Color(PALETTE[i])
		b.block(p+Vector3.UP*2.7-forward*.95,Vector3(6.6,6.1,1.3),IRON,Batch.BRASS,door.basis)
		for s in [-1,1]:
			b.block(p+across*2.94*s+Vector3.UP*2.7,Vector3(.34,5.4,.74),STONE,Batch.STONE,door.basis)
			b.block(p+across*2.94*s+Vector3.UP*2.7+forward*.375,Vector3(.034,4.7,.012),dye,Batch.LIT,door.basis)
		for j in 3:
			b.block(p+Vector3.UP*4.83+across*((j-1)*.52)-forward*.215,Vector3(.36,.34,.26),CYAN if i*3+j in completed else Color("4a5056"),Batch.LIT,door.basis)
		var cue:=mark("check" if done else "up",p+forward*4+Vector3.UP*.036,1.2,CYAN if done else (GOLD if i==next_wing else Color("a6a9a8")))
		cue.basis=door.basis*Basis(Vector3.RIGHT,-PI/2)*1.2
	b.finish(self,true)
	# An actual occupied volume, rather than a solid centre that the camera can clip inside.
	var cylinder:=CylinderShape3D.new()
	cylinder.height=2.6
	cylinder.radius=3.45
	var shape:=CollisionShape3D.new()
	shape.shape=cylinder
	var body:=StaticBody3D.new()
	add_child(body)
	body.add_child(shape)
	body.position.y=1.3
	procession=preload("res://game/memory.gd").new()
	add_child(procession)
	procession.build_atrium(completed)
	_motes()
	guide(next_wing)

func angle(i:int)->float:
	var p:Vector3=POINTS[i]
	if p.x<0: return PI/2
	if p.x>0: return -PI/2
	return PI if p.z>0 else 0.

func _walkable(p:Vector3,d:Vector3,color:Color,k:=Batch.SLAB,axis:=Basis.IDENTITY)->void:
	b.block(p,d,color,k,axis)
	var collider:=solid(p,d)
	collider.basis=axis

func _hall()->void:
	_walkable(Vector3(0,-.55,0),Vector3(54,1.1,60),Color("565a5b"))
	for side in [-1,1]:
		_walkable(Vector3(26.65*side,4.7,0),Vector3(1.3,10.4,60),STONE,Batch.STONE)
		_walkable(Vector3(0,4.7,29.9*side),Vector3(54,10.4,1.8),STONE,Batch.STONE)
		solid(Vector3(26.65*side,16,0),Vector3(1.3,12.2,60))
		solid(Vector3(0,16,29.9*side),Vector3(54,12.2,1.8))
		for i in 8:
			var y:=12.+4.4*i
			var x:float=side*(28.+(3 if i%4==0 else .7))
			b.block(Vector3(x,y,0),Vector3(2.6,4.2,62),Color("ffdfaa") if i%3==0 else Color("accfe2"),Batch.WINDOWS)
			b.block(Vector3(side*25.8,y-2.1,0),Vector3(6.4,.46,60),IRON)
			b.block(Vector3(side*22.55,y-2.19,0),Vector3(.1,.12,60),Color("aeac97"),Batch.LIT)
			b.block(Vector3(0,y,-30.7*side),Vector3(58,4.3,3.8),Color("edc6a4"),Batch.WINDOWS)
			b.block(Vector3(0,y-2.1,-28.3*side),Vector3(58,.5,2.1),IRON)
		for j in range(-3,4):
			var z:=j*8.6
			b.block(Vector3(26*side,19,z),Vector3(2.1,45,.84),STONE)
			b.block(Vector3(25*side,14,z),Vector3(.18,27,.95),IRON,Batch.BRASS)
			b.block(Vector3(24.86*side,7,z),Vector3(.094,13.8,.069),LAMP,Batch.LIT)
			var x:=float(j)*7.6
			b.block(Vector3(x,21,28.72*side),Vector3(.84,42,1.35),STONE)
			b.block(Vector3(x,13,27.87*side),Vector3(.95,29,.28),IRON,Batch.BRASS)
			if abs(j)==2:
				b.block(Vector3(x,17,27*side),Vector3(3.2,29,.17),SCARLET,Batch.VELVET)
				b.block(Vector3(x,3,26.88*side),Vector3(3.2,.063,.12),GOLD,Batch.LIT)
		# Three tiers of glass-enclosed skywalks cut through the atrium.
		for level in 3:
			var h:=17.+level*8.3
			var depth:float=side*(16.5+level*3.)
			b.block(Vector3(0,h,depth),Vector3(53,1.7,3.1),IRON,Batch.BRASS)
			b.block(Vector3(0,h+1.6,depth),Vector3(52,1.65,2.9),Color("b8e3f2"),Batch.WINDOWS)
			b.block(Vector3(0,h-.84,depth),Vector3(52,.09,1.12),Color("aed0d4"),Batch.LIT)
			for i in range(-3,4):
				b.block(Vector3(i*6.8,h+2.6,depth),Vector3(.24,4,3.2),IRON)
		# Natural light and a band of overhead travelling cranes.
		b.block(Vector3(side*18,41,0),Vector3(16,2,64),STONE)
		for z in range(-25,26,5):
			b.block(Vector3(side*12.6,39,z),Vector3(20,1.75,.65),IRON)
		b.block(Vector3(side*8.1,38,0),Vector3(.12,.18,60),LAMP,Batch.LIT)
	for j in range(-4,5):
		b.block(Vector3(j*1.6,42,0),Vector3(.25,1.3,57),IRON)
	for i in 4:
		var angle_z:=PI/4+i*PI*.5
		var basis_y:=Basis(Vector3.UP,angle_z)
		b.block(basis_y.z*4.49+Vector3.UP*.02,Vector3(3.46,.036,.059),BRASS,Batch.BRASS,basis_y)
	# Directional inlays curve around the centre and line up with the front spindle.
	for side in [-1,1]:
		for z in [-15,15]:
			b.block(Vector3(side*1.42,.012,z),Vector3(.057,.025,19.5),BRASS,Batch.BRASS)
			b.block(Vector3(side*1.52,.012,z),Vector3(.034,.024,19.5),IRON,Batch.LIT)
		for j in range(-4,5):
			var theta:=j*PI*.080
			var basis_y:=Basis(Vector3.UP,theta)
			b.block(basis_y.x*float(side)*5.+Vector3.UP*.023,Vector3(.078,.024,1.18),BRASS,Batch.BRASS,basis_y)

func _tower()->void:
	# Monumental ruby counterweight behind the departure platform.
	for s in [-1,1]:
		for i in 6:
			var p:=Vector3(s*(3.52+i*.66),17.+i*.55,-26.8+i*.51)
			b.block(p,Vector3(.76,34+i,1.2),Color("592924") if i%2 else IRON,Batch.BRASS)
			b.block(p+Vector3.BACK*.622,Vector3(.38,34+i,.05),Color("f73419") if i%2 else Color("8b190e"),Batch.VELVET)
			b.block(p+Vector3.BACK*.67,Vector3(.054,32+i,.05),SCARLET,Batch.LIT)
		for j in range(5):
			var h:=6.4+j*4
			b.block(Vector3(s*8.4,h,-24),Vector3(1,2.3,2),IRON)
			b.block(Vector3(s*8.4,h,-22.95),Vector3(.19,1.7,.1),LAMP,Batch.LIT)
	b.block(Vector3(0,21,-27),Vector3(6.4,31,1.6),Color("931807"),Batch.VELVET)
	for j in range(-8,9):
		b.block(Vector3(j*.36,21,-26.07),Vector3(.08,30,.19),Color("af2818"),Batch.LIT)
	for j in 5:
		var frame:=Basis(Vector3.BACK,PI/4)
		var r:=float(4-j*.49)
		for s in [-1,1]:
			for offset in [frame.x,frame.y]:
				b.block(Vector3(0,12.5,-25+j*.38)+offset*(s*r),Vector3(.15,r*2,.37) if offset==frame.x else Vector3(r*2,.15,.37),GOLD if j==3 else IRON,Batch.LIT if j==3 else Batch.BRASS,frame)

func _bridges()->void:
	for side in [-1,1]:
		_walkable(Vector3(20.6*side,6.6,0),Vector3(10.8,.8,45),Color("72787b"))
		_walkable(Vector3(12.7*side,6.6,-1.5),Vector3(5.,.8,3.),Color("777b7e"))
		for j in [-1,1]:
			# Thin balustrades, open at both bridges and the flight of steps.
			var z:float=j*10.+(-2 if j==-1 else 2)
			b.block(Vector3(15.39*side,7.88,z),Vector3(.1,.08,17),BRASS,Batch.BRASS)
			for k in range(-8,9,2):
				b.block(Vector3(15.39*side,7.43,z+k),Vector3(.07,.86,.07),IRON)
		b.block(Vector3(side*15.25,6.6,0),Vector3(.16,.42,45),IRON,Batch.BRASS)
		b.block(Vector3(side*15.19,6.47,0),Vector3(.03,.065,45),GOLD,Batch.LIT)
		for z in [-20,-7,7,20]:
			_walkable(Vector3(side*20,3.1,z),Vector3(2,6.2,1.1),STONE,Batch.STONE)
			for q in [-1,1]:
				b.block(Vector3(side*20+q*1.024,2.75,z),Vector3(.05,5.5,.85),IRON,Batch.BRASS)
				b.block(Vector3(side*20+q*1.06,2.75,z),Vector3(.05,4.8,.085),LAMP,Batch.LIT)
		var angle_x:=atan(7./20.)
		var ramp:=Basis(Vector3.RIGHT,angle_x)
		var p:=Vector3(12.7*side,3.5,10.)
		_walkable(p-ramp.y*.25,Vector3(5.,.5,sqrt(449.)),Color("939394"),Batch.SLAB,ramp)
		for i in 40:
			b.block(p+ramp.z*(i-19.5)*.53+ramp.y*.014,Vector3(4.8,.018,.052),IRON,Batch.BRASS,ramp)
		for sign_x in [-1,1]:
			b.block(p+Vector3.RIGHT*2.45*sign_x+ramp.y*.05,Vector3(.056,.05,21.),LAMP,Batch.LIT,ramp)
			b.block(p+Vector3.RIGHT*2.5*sign_x-ramp.y*.19,Vector3(.15,.55,21.14),IRON,Batch.BRASS,ramp)
	_walkable(Vector3(0,6.66,-19.8),Vector3(30.4,.68,4.4),Color("7d7871"))
	for z in [-21.92,-17.68]:
		b.block(Vector3(0,7.9,z),Vector3(30.,.08,.12),BRASS,Batch.BRASS)
		b.block(Vector3(0,6.65,z),Vector3(30.,.22,.21),IRON,Batch.BRASS)
		for j in range(-7,8):
			b.block(Vector3(j*2.,7.45,z),Vector3(.075,.9,.075),IRON)
	for j in [-1,1]:
		b.block(Vector3(12*j,19,-19.8),Vector3(.22,24,.4),IRON)
		b.block(Vector3(12*j,7.8,-19.8),Vector3(.36,1.65,.53),SCARLET,Batch.LIT)

func _cars()->void:
	for j in 4:
		var x:=(-1 if j<2 else 1)*(20.5 if j%2==0 else 18.5)
		var z:=(-1 if j%2 else 1)*21.
		b.block(Vector3(x,23,z),Vector3(.23,36,.26),IRON,Batch.BRASS)
		var car:=group(Vector3(x,17,z))
		trains.append(car)
		var m:=Batch.new()
		m.block(Vector3.ZERO,Vector3(2.45,3.7,2.4),IRON,Batch.BRASS)
		m.block(Vector3.ZERO,Vector3(2.48,1.5,2.5),Color("f4d2a7"),Batch.WINDOWS)
		m.block(Vector3(0,-1.7,0),Vector3(2.55,.14,2.6),SCARLET,Batch.LIT)
		m.finish(car,true)
func _motes()->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=451
	cloud=MultiMeshInstance3D.new()
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	var speck:=BoxMesh.new()
	speck.size=Vector3(.028,.014,.036)
	speck.material=mat(Color("c1bbad"),true)
	mm.mesh=speck
	mm.instance_count=430
	for i in mm.instance_count:
		mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,rng.randf()*TAU),Vector3(rng.randf_range(-15,15),rng.randf_range(.8,17),rng.randf_range(-24,24))))
	cloud.multimesh=mm
	cloud.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cloud)

func guide(i:int)->void:
	# A broken gold path bends around the centre, then leads to a ramp or landing.
	for n in floor_beacons: n.queue_free()
	floor_beacons.clear()
	var route:=PackedVector3Array([Vector3(0,0,21)])
	var goal:Vector3=POINTS[i]
	var side:=signf(goal.x)
	if goal.y>1:
		route.append_array([Vector3(side*12.7,0,20.),Vector3(side*12.7,7,0),Vector3(side*12.7,7,-1),Vector3(side*16.5,7,-1)])
	elif goal.z<0:
		route.append_array([Vector3(5,0,6),Vector3(5,0,-6)])
		if side!=0: route.append(Vector3(side*8,0,goal.z))
	elif side!=0:
		route.append(Vector3(side*16,0,22.5))
	route.append(goal+Basis(Vector3.UP,angle(i)).z*2.9)
	var dotted:=Batch.new()
	for j in range(1,route.size()):
		var d:=route[j]-route[j-1]
		var n:=ceili(d.length()/1.48)
		for k in n:
			var f:=(k+0.0)/n
			var orientation:=Basis.looking_at(d.normalized(),Vector3.UP)
			dotted.block(route[j-1].lerp(route[j],f)+Vector3.UP*.045,Vector3(.094,.021,.56),Color("ffbc50"),Batch.STRIP,orientation)
	floor_beacons.append(dotted.finish(self))
func tick(dt:float,p:Vector3,_forward:Vector3)->void:
	time+=dt
	cloud.position=Vector3(sin(time*.25),.72*sin(time*.45),.5*cos(time*.18))
	if shortcut: shortcut.advance(dt)
	for i in gates.size():
		gates[i].advance(dt)
	for j in trains.size():
		trains[j].position.y=22+10.*sin(time*.24+j*1.72)
	chosen=-1
	if shortcut and p.y<1.6 and Vector2(p.x,p.z+8).length()<1.29:
		chosen=next_ids[next_wing]
		return
	for j in gates.size():
		var delta:Vector3=p-POINTS[j]
		if absf(delta.y)<1.5 and Vector2(delta.x,delta.z).length()<1.29:
			chosen=next_ids[j]
			break
func apply(i:int)->void:
	active[i]=not active[i]
func can_use(_p:Vector3)->bool: return false
var shortcut:Node3D
func open_express()->void:
	if shortcut: return
	shortcut=Door.new()
	add_child(shortcut)
	shortcut.position=Vector3(0,2.1,-8)
	shortcut.rotation.y=PI
	shortcut.build(Color("ffd18a"),true)
	# Both sides are traversable.
	for side in [-1,1]:
		mark("up",Vector3(0,.034,-8+side*2),1.1,GOLD).rotation.x=-side*PI/2
