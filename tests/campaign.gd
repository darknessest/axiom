extends SceneTree
# Deterministic apparatus tests. Supply movement samples separately from the
# first-person controller to make puzzle timing independent of render speed.
var room
var errors := 0
const STEP = 1.0/60
const SPAWN = Vector3(0,0,10)

func _initialize():
	call_deferred("run")

func check(condition:bool,what:String):
	if not condition:
		push_error("%d: %s"%[room.index+1,what])
		errors+=1

func stand(p:Vector3,count:int=1):
	for i in count:
		room.tick(STEP,p,Vector3.FORWARD)

func run():
	for id in 18:
		room=preload("res://game/chamber.gd").new()
		root.add_child(room)
		room.build(id)
		stand(SPAWN,3)
		check(not room.solved,"unearned solution")
		if room.carriage:
			room.apply(1)
			if id==0:
				stand(SPAWN,300)
			else:
				stand(SPAWN,220)
				check(not room.active[1] and not room.locks.brake,"overshoot must reset")
				room.apply(1)
				for i in 200:
					stand(SPAWN)
					if room.carriage.position.z<=room.dock+1.8: break
				room.apply(1)
				stand(SPAWN,50)
				check(room.locks.brake,"coasting stop")
		if room.cube:
			room.use_at(Vector3(-3,0,7))
			if room.twin:
				room.apply(1)
				stand(Vector3(-5,0,2.15+(2.4 if id==8 else room.other.z)),100)
				if id!=6:
					room.apply(1)
					stand(Vector3(-5,0,room.home.z+2.15),80)
			else:
				stand(Vector3(3.4,0,2.65),70)
				room.use_at(Vector3(3.4,0,2.65))
				room.apply(1)
				stand(Vector3(3.4,0,2.65),100)
		if room.dial:
			var p=room.dial.position
			while room.lengths[room.setting]<4*room.probe: room.use_at(p)
			stand(p)
			check(not room.locks.ring,"standard circumference")
			room.apply(2)
			stand(p)
		if "ledge" in room.parts:
			room.apply(0)
			check(room.active.count(true)==(2 if id==17 else 1),"law budget")
			stand(room.ledge)
		if "roof" in room.parts:
			room.apply(0)
			stand(Vector3(3.2,6.1,-3))
		if "wall" in room.parts:
			room.apply(0)
			stand(Vector3(0,3,-5.5))
		if room.field_shapes:
			stand(Vector3.ZERO)
			check(not room.solved,"Euclidean fields cannot overlap")
			room.apply(2)
			if id==15: room.apply(0)
			stand(Vector3(0,6.1 if id==15 else 0,0))
		if room.veil:
			room.apply(0)
			check(room.veil.collision_layer==0,"phase collision")
			if id!=16: stand(Vector3(0,0,room.veil.position.z-1))
		if room.emitter:
			var p=room.emitter.position
			room.use_at(p)
			stand(p,40)
			check(not room.launched and not room.locks.light,"fast pulse")
			room.apply(2)
			if id==16: check(room.active.count(true)==2,"phase and slow light")
			room.use_at(p)
			for i in 150: stand(p+Vector3.FORWARD*i*5.8*STEP)
		stand(SPAWN)
		check(room.solved,"unresolved locks "+str(room.locks))
		stand(SPAWN,50)
		check(room.doors[1].position.x>2.5,"door did not open")
		print("%02d "%[id+1],room.locks)
		room.free()
	print("Campaign failures: ",errors)
	quit(1 if errors else 0)
