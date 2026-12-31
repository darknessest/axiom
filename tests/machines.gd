extends SceneTree
# Confirm actual node transforms against player actions. Campaign tests exercise
# puzzle locks, but a hidden or disconnected piston would still pass those.
const Chamber = preload("res://game/chamber.gd")
const STEP := 1.0/60
const SPAWN := Vector3(0,0,9)
var failures := 0
var checks := 0
var room

func check(condition:bool,what:String)->void:
	checks+=1
	if not condition:
		failures+=1
		push_error("%d: %s"%[room.index+1,what])

func _initialize():
	call_deferred("_test")

func _room(i:int):
	if room: room.free()
	room=Chamber.new()
	root.add_child(room)
	room.build(i)

func _test():
	_rail()
	for rate in [30,60,120]: _core(rate)
	_dial()
	_press()
	_echo()
	room.free()
	print("Mechanical checks: %d failures: %d"%[checks,failures])
	quit(failures)

func _rail():
	_room(0)
	room.apply(1)
	var stroke:=0.0
	var rest:float=room.sliders[0].position.z
	for t in 63:
		room.tick(STEP,SPAWN,Vector3.FORWARD)
		stroke=maxf(stroke,absf(room.sliders[0].position.z-rest))
	check(absf(room.turbine.rotation.z)>0.3,"Turbine motion")
	check(stroke>0.04,"Piston motion")
	check(room.wheels.size()==4,"Wheel count")
	for wheel in room.wheels: check(absf(wheel.rotation.x)>0.05,"Wheel rotation")
	for t in 260: room.tick(STEP,SPAWN,Vector3.FORWARD)
	check(room.solved and is_zero_approx(room.rotor_speed),"Turbine should coast to rest")

func _core(rate:int):
	_room(6)
	var dt:=1.0/rate
	room.use_at(Vector3(-3,0,7))
	var p:=Vector3(-5,0,4)
	room.tick(dt,p,Vector3.FORWARD)
	check(room.cube.position.x>-4.0 and room.cube.position.x<-3.0,"Core spring")
	for k in range(1,roundi(rate/6.0)): room.tick(dt,p,Vector3.FORWARD)
	var x:float=room.cube.position.x
	room.use_at(p)
	room.tick(dt,p,Vector3.FORWARD)
	check(room.cube.position.x<x,"Core should retain velocity after release")
	room.use_at(p)
	room.apply(1)
	for k in rate*2: room.tick(dt,room.home+Vector3.BACK*2.15,Vector3.FORWARD)
	check(room.solved and not room.carrying,"Socket latch")
	check(room.cube.position.distance_to(room.home+Vector3.UP*0.707)<0.02,"Socket settled")
	check(room.twin.position.distance_to(room.other+Vector3.UP*0.707)<0.02,"Twin settled")

func _dial():
	_room(10)
	room.use_at(room.dial.position)
	for t in 6: room.tick(STEP,SPAWN,Vector3.FORWARD)
	check(room.lever.rotation.x>0.82,"Console lever")
	check(room.lever.get_meta("face").rotation.z<-0.35,"Clockwork")
	for t in 24: room.tick(STEP,SPAWN,Vector3.FORWARD)
	check(room.lever.rotation.x<0.25,"Lever should spring back")

func _press():
	_room(21)
	var rig=room.experiment
	rig.use_at(rig.CONSOLE)
	var travel:=0.0
	for t in 45:
		room.tick(STEP,SPAWN,Vector3.FORWARD)
		travel=maxf(travel,-rig.press.position.y)
	check(travel>0.0,"Recoil")
	check(rig.field_rings[0].rotation.y>0.0 and rig.field_rings[1].rotation.y<0.0,"Counter-rotating rings")

func _echo():
	_room(25)
	var rig=room.experiment
	room.apply(1)
	for t in 120: room.tick(STEP,rig.A,Vector3.FORWARD)
	check(not rig.ghost.visible,"Echo should not obscure the camera")
	room.tick(STEP,SPAWN,Vector3.FORWARD)
	check(rig.ghost.visible and rig.ghost.position.is_equal_approx(rig.A),"Echo should replay the origin")
	room.apply(1)
	check(not rig.ghost.visible,"Clearing the law should clear the echo")
