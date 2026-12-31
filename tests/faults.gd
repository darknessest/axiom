extends SceneTree
# Adversarial apparatus tests supplement the independent first-person playthrough.
const Room = preload("res://game/chamber.gd")
const Rig = preload("res://game/experiment.gd")
const Catalog = preload("res://game/catalog.gd")
var failures:=0
var checks:=0

func _initialize():
	call_deferred("_test")

func check(ok:bool,reason:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(reason)

func fixture(kind:String,mask:Array):
	var rig=Rig.new()
	root.add_child(rig)
	rig.build(kind,mask)
	return rig

func walk_path(rig,points:Array):
	for p in points: rig.step(1.0/60,p)

func _test():
	check(Catalog.ROOMS.size()==30,"Missing chambers")
	check(Catalog.CHAPTERS.size()*3==Catalog.ROOMS.size(),"Picker layout matches campaign")
	var registry:={}
	for id in Catalog.ROOMS.size():
		var room=Room.new()
		root.add_child(room)
		room.build(id)
		check(room.find_children("*","Label3D",true,false).is_empty(),"Unexpected in-world text in room %d" % (id+1))
		var title:String=Catalog.ROOMS[id][0]
		check(not registry.has(title), "Repeated chamber title")
		registry[title]=true
		for i in 3:
			room.apply(i)
			check(room.active.count(true)<=room.budget,"Budget bypass in "+title)
			check(not(room.active[i] and room.laws[i]==""),"Disabled law turned on")
		check(not room.solved,"Law selection alone solved "+title)
		room.free()

	var loop=fixture("counter",[true,false,true])
	var origin=Rig.ORIGIN
	var corners=[origin,Vector3(-5,0,6), Vector3(-5,0,-3),Vector3(5,0,-3),Vector3(5,0,6),origin]
	walk_path(loop,[origin,Vector3(-5,0,6),origin])
	check(not loop.powered,"Retracing a line generated area")
	walk_path(loop,corners)
	check(not loop.powered,"Opposite direction energized the field")
	corners.reverse()
	walk_path(loop,corners)
	check(loop.powered,"A valid reversed winding should work after rejection")
	loop.step(0.1,Vector3.ZERO)
	check(not loop.powered and loop.height==0,"Walking off the lift must stop it")
	loop.free()

	for hz in [30,60,120]:
		var orb=fixture("freeze",[false,true,false])
		orb.use_at(Rig.CONSOLE)
		for frame in 6*hz:
			orb.step(1.0/hz,Rig.CONSOLE)
			if orb.orb.position.y>4.65: break
		check(orb.hits==3 and orb.orb.position.y>4.65,"Unexpected gain at %d Hz"%hz)
		orb.active[2]=true
		orb.sync()
		var before:Vector3=orb.orb.position
		var velocity:float=orb.bounce_speed
		for frame in hz: orb.step(1.0/hz,Rig.CONSOLE)
		check(orb.orb.position==before and orb.bounce_speed==velocity,"Stasis lost position or velocity")
		check(not orb.complete and orb.captured,"Missing or premature freeze latch")
		orb.active[2]=false
		for frame in 5*hz: orb.step(1.0/hz,Rig.CONSOLE)
		check(not orb.released and not orb.complete,"Overload was not recoverable")
		orb.use_at(Rig.CONSOLE)
		check(orb.released and orb.hits==0,"Cannot relaunch after overload")
		orb.free()

	var echo=fixture("return",[false,true,false])
	for frame in 240: echo.step(1.0/60,Rig.A)
	for frame in 240: echo.step(1.0/60,Rig.B)
	check(not echo.complete and not echo.returning,"Incomplete law chain opened the relay")
	check(echo.recorded<=Rig.MAX_SAMPLES and echo.samples.size()==Rig.MAX_SAMPLES,"Unbounded history")
	echo.active[1]=false
	echo.sync()
	check(echo.recorded==0 and not echo.ghost.visible,"A stale echo survived deactivation")
	echo.free()

	var relay=fixture("echo",[false,true,false])
	for frame in 60: relay.step(1.0/60,Rig.A)
	for frame in 320: relay.step(1.0/60,Vector3.ZERO)
	relay.step(1.0/60,Rig.B)
	check(not relay.complete,"An expired recording opened the exit")
	relay.free()
	print("Apparatus checks: ",checks," failures: ",failures)
	quit(1 if failures else 0)
