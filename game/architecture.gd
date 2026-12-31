extends Node3D
## The traversable deck never changes size. The complete building around it is
## different in each district. All structural graphics use the same material.
const SURFACE := preload("res://game/bastion.gdshader")
const CAST = preload("res://game/cast.png")
const DAYLIGHT := ["ffedc8","bde9ff","f9dfb4","ffefdc","ffbf67","ff533e","ddfff3","ffc59a","b1d6fa","f7f6f1"]
const MIST := ["8e9ba8","426987","638082","ac9882","995437","592537","5d8681","5b515c","495574","d3d9d7"]
const STONE := ["c1b6a3","9aaeb4","b7a99a","c5b5ac","ba9a6f","938285","bdb9ac","a39894","9199a6","aca99e"]
const PENNANT := ["c6221b","c84622","c12b1c","ad322d","ec661a","ff281a","a3262c","fd5d23","dd4426","a42128"]
const POWER := [1.12,.91,1.10,1.04,1.65,1.14,1.02,1.17,.85,.96]
const CONCRETE := 1
const FLOOR := 2
const FABRIC := 3
const LIGHT := 4
const OFFICE := 5
const SKY := 6
const FLOAT := 7
const DUST := 8
const METAL := 0
const STEEL := Color("454a4a")
const INK := Color("161b21")
const COPPER := Color("9f6340")

var _mesh := SurfaceTool.new()
var _material := ShaderMaterial.new()
var _stone: Color
var _flag: Color
var _light: Color
var _mist: Color
var _variant: int
var _district: int
var _random := RandomNumberGenerator.new()
var _kind := METAL
var _motion := 0.0

func build(chapter: int, room: int) -> void:
	_district=chapter
	_variant=room
	_random.seed=37471+chapter*101+room
	_stone=Color(STONE[chapter])
	_flag=Color(PENNANT[chapter])
	_light=Color(DAYLIGHT[chapter])
	if room==1: _light=_light.lerp(Color("b2d8e5"),.21)
	if room==2: _light=_light.lerp(Color("f4b77a"),.24)
	_mist=Color(MIST[chapter])
	_illumination()
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Geometry behind the deck remains visible through shafts on all four sides.
	_deck()
	_gate()
	_district_mass()
	_dust()
	_sky()
	_finish()

func _finish() -> void:
	_material.shader=SURFACE
	_material.set_shader_parameter("cast", CAST)
	_material.set_shader_parameter("sun", Vector3(_light.r,_light.g,_light.b))
	_material.set_shader_parameter("mist", Vector3(_mist.r,_mist.g,_mist.b))
	_material.set_shader_parameter("flag", Vector3(_flag.r,_flag.g,_flag.b))
	_material.set_shader_parameter("angle", [0.46,-0.41,0.87][_variant])
	_material.set_shader_parameter("exposure", POWER[_district])
	_material.set_shader_parameter("seed", float(_district*3+_variant))
	_material.set_shader_parameter("finish", float([0,1,2,2,0,1,0,1,2,2][_district]))
	var shell:=MeshInstance3D.new()
	shell.mesh=_mesh.commit()
	_mesh.clear()
	shell.material_override=_material
	shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shell)

func set_law(law: String) -> void:
	var mode:=maxi(0, ["", "Max norm", "π → 2", "Slow light", "Area lift", "Stasis", "Time slip"].find(law))
	_material.set_shader_parameter("axiom",mode)

func _illumination() -> void:
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=_mist
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=_mist.lerp(Color.WHITE,.55)
	env.ambient_light_energy=.61
	world.environment=env
	add_child(world)
	var key:=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-52,-65 if _variant!=1 else -113,0)
	key.light_color=_light.lerp(Color.WHITE,.41)
	key.light_energy=1.28
	add_child(key)

func _sky() -> void:
	# Facing inward, the four corners are 130 m from the stage.
	_kind=SKY
	for s in [-1,1]:
		_quad(Vector3(89*s,0,0),Vector3.FORWARD*s*89,Vector3.UP*89,_mist)
		_quad(Vector3(0,0,89*s),Vector3.RIGHT*s*89,Vector3.UP*89,_mist)
		_quad(Vector3(0,89*s,0),Vector3.LEFT*s*89,Vector3.BACK*89,_mist)

func _deck() -> void:
	_box(Vector3(0,-.6,0),Vector3(18,1.18,26),_stone.darkened(.32),CONCRETE)
	_kind=FLOOR
	_quad(Vector3.ZERO,Vector3.RIGHT*9,Vector3.BACK*13,Color("85807b") if _district<5 else Color("736d6c"))
	for s in [-1,1]:
		_rail(Vector3(8.86*s,0,0),25.96,PI/2,-1 if s==1 else 1)
		_rail(Vector3(5.83*s,0,-12.84),5.99,0,1)
		_rail(Vector3(5.83*s,0,12.84),6.0,0,-1)
		# Raised joints match adjacent bays on the service walkways.
		for i in range(-2,3):
			var z:=i*4.86
			_box(Vector3(8.47*s,.006,z),Vector3(.34,.012,.075),_light,LIGHT)
	# Mechanical blind over the arrival shaft, lit from below.
	_box(Vector3(0,2.38,13.43),Vector3(5.5,5.32,.94),INK)
	for i in range(13):
		_box(Vector3(0,.17+.36*i,12.93),Vector3(4.29,.336,.12),STEEL)
	_box(Vector3(0,4.87,12.88),Vector3(4.33,.061,.14),_light,LIGHT)
	for side in [-1,1]:
		_box(Vector3(2.42*side,2.47,12.9),Vector3(.53,5,.25),_stone,CONCRETE)
		_box(Vector3(2.13*side,1.37,12.7),Vector3(.044,2.57,.14),_flag,LIGHT)
		_box(Vector3(1.34*side,2.5,16.3),Vector3(.22,24,.23),INK)

func _rail(p:Vector3, length:float, yaw:float, inward:int) -> void:
	var side:=Vector3.BACK.rotated(Vector3.UP,yaw)*inward
	var right:=Vector3.RIGHT.rotated(Vector3.UP,yaw)
	_box(p+Vector3.UP*.079,Vector3(length,.158,.205),STEEL,METAL,yaw)
	_box(p+Vector3.UP*.94,Vector3(length,.073,.105),STEEL,METAL,yaw)
	_box(p+Vector3.UP*.988,Vector3(length,.013,.105),COPPER,METAL,yaw)
	_box(p+Vector3.UP*.49,Vector3(length,.027,.049),INK,METAL,yaw)
	var n:=ceili(length/2.1)
	for j in range(n+1):
		var origin:=p+right*((float(j)/n-.5)*(length-.12))
		_box(origin+Vector3.UP*.51,Vector3(.07,.87,.092),STEEL,METAL,yaw)
		if j%2==0:
			_box(origin+Vector3.UP*.076+side*.108,Vector3(.19,.035,.012),_light,LIGHT,yaw)

func _gate() -> void:
	# A broken buttress carried down into the shaft. Space is left for the
	# moving gateway, three laminated fins on either side pick up its glow.
	var ht:float=[15.,10.,12.,16.,12.,16.,10.,11.,14.,8.][_district]+_variant*1.1
	var bare:=_district in [5,6,9]
	var fluted:=_district in [1,3,7]
	if bare:
		# The threshold remains standing after the gatehouse has broken away.
		_box(Vector3(0,-.8,-13.91),Vector3(6.7,1.58,4.),_stone,CONCRETE)
		for s in [-1,1]:
			for j in 3:
				_box(Vector3((2.72+j*.25)*s,14,-13.93),Vector3(.074,31.,.074),INK)
			for i in 12:
				_motion=float(i)*.78
				var x:=4.37*sin(i*.86)+8.
				var a:=Vector3(s*x,i*1.74-3.61,-18.-i*.44)
				_box(a,Vector3(2.4,1.42,3.8),_stone,FLOAT,s*.1*i,.11*i)
		_motion=0.
		return
	if fluted:
		# Bronze diaphragms on the collar echo the wider opening beyond.
		_crown(Vector3(0,2.09,-13.63),3.29,.87,1.84,40,INK,METAL,PI/2)
		_crown(Vector3(0,2.09,-13.12),3.94,.08,.063,40,_light,LIGHT,PI/2)
		for s in [-1,1]:
			for j in 5:
				var pos:=Vector3((4.64+j*.8)*s,1.7,-13.76-j*.22)
				_box(pos,Vector3(.61,ht+j*2.,1.61),_stone,CONCRETE)
				_box(pos+Vector3.BACK*.9,Vector3(.16,ht+j*2.,.18),COPPER)
				_box(pos+Vector3.BACK*1.024,Vector3(.044,ht+j*2.-3.,.043),_light,LIGHT)
		return
	if _district in [2,4,8]:
		# Wide glass operations room across the loading platform.
		_bridge(0.,6.01,-16.,28.4,.0,true)
		for s in [-1,1]:
			_box(Vector3(4.51*s,0.,-15.),Vector3(1.81,11.38,4.),_stone,CONCRETE)
			_box(Vector3(4.51*s,2.67,-12.99),Vector3(1.39,5.34,.09),STEEL)
			for j in 13:
				var y:=.51+float(j)*.34
				_box(Vector3(4.51*s,y,-12.88),Vector3(1.33,.047,.07),_light if j==_variant+8 else COPPER,LIGHT if j==_variant+8 else METAL)
		return
	_box(Vector3(0,1,-14.4),Vector3(5.64,12,2.71),INK)
	for s in [-1,1]:
		var h:=ht+2.5 if s==1 and _variant==1 else ht
		_box(Vector3(3.76*s,h*.5-5,-14.85),Vector3(2.41,h+10,3.8),_stone,CONCRETE)
		_box(Vector3(2.71*s,3.0,-12.83),Vector3(.23,6,.24),STEEL)
		_box(Vector3(2.69*s,2.96,-12.69),Vector3(.043,5.84,.045),_light,LIGHT)
		for f in 3:
			_box(Vector3((5.15+f*.39)*s,h*.5-6,-14.3-f*.55),Vector3(.22,h+12,1.89),_stone.darkened(.13),CONCRETE)
		_box(Vector3(5.84*s,h*.5-6,-15.86),Vector3(.052,h+12,.047),_light,LIGHT)
		var upper:=h-.82
		_box(Vector3(3.87*s,upper,-12.68),Vector3(1.41,.11,.73),INK)
		_banner(Vector3(3.87*s,upper,-12.53),1.31,upper-1.6)
		_box(Vector3(4.9*s,.76,-12.87),Vector3(.071,1.52,.053),_light,LIGHT)
	if _district == 0:
		_box(Vector3(0,6.6,-14.31),Vector3(5.43,1.31,2.43),_stone,CONCRETE)
		_box(Vector3(0,6.,-13.),Vector3(4.85,.073,.36),_light,LIGHT)

func _banner(p:Vector3, w:float, h:float) -> void:
	_kind=FABRIC
	for i in 12:
		var x:float=p.x+w*(float(i)/12.-.5)
		var vx:=Vector3(w/12.,0,0)
		var top:=Vector3(x,p.y,p.z)
		var low:=top-Vector3.UP*h
		_mesh.set_color(_flag)
		_mesh.set_normal(Vector3.BACK)
		_mesh.set_uv2(Vector2(FABRIC,0))
		_vertex(top,Vector2(x,h))
		_vertex(top+vx,Vector2(x+w/12.,h))
		_mesh.set_uv2(Vector2(FABRIC,1))
		_vertex(low+vx,Vector2(x+w/12.,0))
		_vertex(low,Vector2(x,0))
		_mesh.set_uv2(Vector2(FABRIC,0))
		_vertex(top,Vector2(x,h))
		_mesh.set_uv2(Vector2(FABRIC,1))
		_vertex(low+vx,Vector2(x+w/12.,0))

func _dust() -> void:
	_kind=DUST
	for i in 240:
		var p:=Vector3(_random.randf_range(-18,18),_random.randf_range(.27,12.),_random.randf_range(-18.,13.))
		_motion=_random.randf()*36.
		var r:=_random.randf_range(.005,.021)
		_quad(p,Vector3.LEFT*r,Vector3.UP*r*.73,_light)
	_motion=0

func _box(p:Vector3, size:Vector3, c:Color, kind:int=METAL, yaw:float=0., roll:float=0.) -> void:
	_kind=kind
	var x:=Vector3.RIGHT*size.x*.5
	var y:=Vector3.UP*size.y*.5
	var z:=Vector3.BACK*size.z*.5
	if roll!=0:
		x=x.rotated(Vector3.BACK,roll)
		y=y.rotated(Vector3.BACK,roll)
	if yaw!=0:
		x=x.rotated(Vector3.UP,yaw)
		y=y.rotated(Vector3.UP,yaw)
		z=z.rotated(Vector3.UP,yaw)
	for s in [-1,1]:
		_quad(p+x*s,z*s,y,c)
		_quad(p+z*s,x*(-s),y,c)
		_quad(p+y*s,x*s,z,c)

func _quad(p:Vector3,h:Vector3,v:Vector3,c:Color) -> void:
	_mesh.set_uv2(Vector2(_kind,_motion))
	_mesh.set_normal(v.cross(h).normalized())
	_mesh.set_color(c)
	var a:=p-h-v
	var b:=p+h-v
	var f:=p+h+v
	var g:=p-h+v
	var uv:=Vector2(a.dot(h.normalized()),a.dot(v.normalized()))
	var offs:=Vector2(h.length(),v.length())*2.
	_vertex(a,uv)
	_vertex(b,uv+Vector2(offs.x,0.))
	_vertex(f,uv+offs)
	_vertex(a,uv)
	_vertex(f,uv+offs)
	_vertex(g,uv+Vector2(0.,offs.y))

func _vertex(p:Vector3,uv:Vector2) -> void:
	_mesh.set_uv(uv)
	_mesh.add_vertex(p)

func _district_mass() -> void:
	# Two neighbouring bays are visible from the edge of every deck.
	# Each variant uses a different cut through its host structure.
	_box(Vector3(0,-28.,0),Vector3(146.,1.,134.),INK)
	if _district not in [5,9]:
		_neighbour(1,11.+_variant*3.5,.57)
		_neighbour(-1,-10.-_variant*4.4,-.54)
		_box(Vector3(0,0,47),Vector3(90,74,8),STEEL,OFFICE)
		_box(Vector3(0,-4,36),Vector3(87,2.1,4.2),_stone,CONCRETE)
		_box(Vector3(0,-5.22,35.),Vector3(84,.09,.19),_light,LIGHT)
		if _district in [0,2,7,8]:
			_cage(Vector3(-10.74,2.,-7.+_variant*4.25),PI/2,-1.)
			_cage(Vector3(10.74,2.,7.4-_variant*5.25),-PI/2,1.)
	match _district:
		0: _ministry()
		1: _reservoir()
		2: _mirror_house()
		3: _survey()
		4: _heliostat()
		5: _rubble()
		6: _cyclotron()
		7: _organ()
		8: _archive()
		9: _breach()

# A working freight hoist moves along tall fixed runners. Keeping the pivot
# per vertex allows all moving pieces to share the one static mesh and draw.
func _cage(p:Vector3,yaw:float,phase:float) -> void:
	var ahead:=Vector3.BACK.rotated(Vector3.UP,yaw)
	var right:=Vector3.RIGHT.rotated(Vector3.UP,yaw)
	for s in [-1,1]:
		var edge:Vector3=p+right*1.48*s
		_box(edge,Vector3(.16,33.,.29),STEEL,METAL,yaw)
		_box(edge+ahead*.164,Vector3(.066,33.,.057),COPPER,METAL,yaw)
		_box(edge-right*.45*s-ahead*.55,Vector3(.03,33.,.03),INK,METAL,yaw)
	_motion=300.+phase*1.57
	_box(p,Vector3(2.82,3.54,1.42),INK,METAL,yaw)
	_box(p+ahead*.75,Vector3(2.46,3.02,.08),STEEL,METAL,yaw)
	_box(p+ahead*.81,Vector3(.06,3.01,.04),INK,METAL,yaw)
	_box(p+ahead*.84+Vector3.UP*1.34,Vector3(1.95,.067,.12),_light,LIGHT,yaw)
	for s in [-1,1]:
		var stanchion:Vector3=p+ahead*.81+right*1.29*s
		_box(stanchion,Vector3(.17,3.4,.15),_flag,METAL,yaw)
		_box(stanchion+ahead*.11,Vector3(.031,2.77,.061),_flag,LIGHT,yaw)
	_motion=0.

func _neighbour(side:int, z:float, yaw:float) -> void:
	var p:=Vector3(side*39,-5,z)
	_box(p,Vector3(19,1.9,19),_stone,CONCRETE,yaw)
	_box(p+Vector3.UP*2.35,Vector3(13.2,3.8,13.2),INK,OFFICE,yaw)
	_box(p+Vector3.UP*5,Vector3(17,1.6,17),_stone,CONCRETE,yaw)
	for s in [-1,1]:
		var f:=Vector3(7*s,-4,7).rotated(Vector3.UP,yaw)
		_box(p+f,Vector3(1.3,25,1.3),_stone,CONCRETE,yaw)
		_box(p+f+Vector3.UP*7.,Vector3(.34,2.,1.4),_light,LIGHT,yaw)
	_box(p+Vector3.UP*9,Vector3(13,7,13),_stone.darkened(.2),CONCRETE,yaw)

func _bridge(x:float,y:float,z:float,length:float,yaw:=0.,gallery:=false) -> void:
	var origin:=Vector3(x,y,z)
	var normal:=Vector3.BACK.rotated(Vector3.UP,yaw)
	_box(origin,Vector3(length,1.08,3.77),_stone.darkened(.14),CONCRETE,yaw)
	_box(origin-Vector3.UP*.77,Vector3(length,.42,3.41),INK,METAL,yaw)
	_box(origin-Vector3.UP*1.04+normal*1.5,Vector3(length-.2,.09,.196),_light,LIGHT,yaw)
	if gallery:
		_box(origin+Vector3.UP*2.35,Vector3(length,3.64,3.4),STEEL,OFFICE,yaw)
		_box(origin+Vector3.UP*4.36,Vector3(length,.38,3.74),STEEL,METAL,yaw)
		_box(origin+Vector3.UP*4.06+normal*1.72,Vector3(length,.06,.05),_light,LIGHT,yaw)

func _tower(p:Vector3,w:float,h:float,depth:float,yaw:=0.) -> void:
	# Inhabited glazed levels recessed between rough structural fins.
	_box(p,Vector3(w,h,depth),STEEL,OFFICE,yaw)
	var n:=ceili(w/4.7)
	for i in range(n+1):
		var a:=p+Vector3((float(i)/n-.5)*w,0,0).rotated(Vector3.UP,yaw)
		_box(a,Vector3(.52,h+1.4,depth+1.55),_stone.darkened(.13),CONCRETE,yaw)
	for i in range(-floori(h/10.),floori(h/10.)+1):
		var a:=p+Vector3.UP*i*5.7
		_box(a,Vector3(w+.46,.41,depth+.64),_stone,CONCRETE,yaw)
	_box(p+Vector3.UP*h*.5,Vector3(w+.5,1.4,depth+.91),_stone,CONCRETE,yaw)
	_box(p-Vector3.UP*h*.5,Vector3(w+.64,.91,depth+.87),_stone,CONCRETE,yaw)

func _ministry() -> void:
	# A records building astride a freight trench. Long timber fins interrupt
	# the west daylight, and archives overhang a service train on the east.
	var step:=3.6+_variant*2.5
	_tower(Vector3(-13.,7.,-34.),32.,58.,12.,.11*_variant)
	_tower(Vector3(32.,6.,-46.),20.,78.,15.,-.45+_variant*.12)
	_tower(Vector3(19.+step,7,0),31.,37.,11.,-PI/2)
	_tower(Vector3(-34-step,2,4),42.,34.,12.,PI/2)
	_bridge(0.,-5.,-23.,68.)
	if _variant!=1: _bridge(3.,9.+step*.37,-22.,55.,.09*_variant,true)
	_bridge(15.+step,5.25,-3.,51.,-PI/2,true)
	for j in 6:
		var z:=7.8*j-20.
		_box(Vector3(-14.55,5,z),Vector3(4.62,48,1.78),_stone,CONCRETE)
		_box(Vector3(-12.15,3,z),Vector3(.19,35,.49),INK)
		_box(Vector3(-12.04,2,z),Vector3(.11,22,.083),_light,LIGHT)
		for k in 3:
			_box(Vector3(-13.,9.,z+1.23+k*2.08),Vector3(.92,34,.13),COPPER,METAL,.19)
		if _variant!=2:
			_box(Vector3(14.55,3.,z),Vector3(3.77,42,1.73),_stone.darkened(.13),CONCRETE)
			_box(Vector3(12.59,2,z),Vector3(.19,18,.64),INK)
	_box(Vector3(0,25.3,1),Vector3(36.,2.71,49.),STEEL,CONCRETE)
	for i in range(-2,3):
		_box(Vector3(0.,18.,i*7.8-4.4),Vector3(27.,4.32,1.47),_stone,CONCRETE)
		_box(Vector3(0.,15.79,i*7.8-4.4),Vector3(23.,.061,.12),_light,LIGHT)
	# Low observation suite over the edge with a line of manuscript files.
	var cabin:=Vector3(12.08,1.71,-4.+_variant*4.1)
	_box(cabin,Vector3(4.68,3.49,11),STEEL,OFFICE)
	for s in [-1,1]:
		_box(cabin+Vector3.UP*1.99*s,Vector3(5.3,.55,11.44),_stone,CONCRETE)
	_box(cabin+Vector3(-2.67,1.84,0),Vector3(.051,.07,10.),_light,LIGHT)
	for i in range(-3,4):
		_box(cabin+Vector3(-2.4,0,i*1.47),Vector3(.25,3.96,.14),STEEL)
	# Mounted poles, tinted louvers, semaphore lamps and parallel downpipes.
	for s in [-1,1]:
		for i in 2:
			var p:=Vector3(10.27*s,1.9,-8.+16.*i)
			_box(p,Vector3(.18,8.77,.17),STEEL)
			for j in 5:
				_box(p+Vector3(0.,2.74+j*.17,0.),Vector3(.58,.064,.42),_light if j==1 else STEEL,LIGHT if j==1 else METAL)
	if _variant==1:
		_bridge(0.,7.41,-18.,34.,0.,true)
		for k in range(-2,3):
			_box(Vector3(0.,8.91,k*4.),Vector3(31.,.45,.55),_stone,CONCRETE)
			_box(Vector3(0.,8.67,k*4.),Vector3(28.,.071,.2),_light,LIGHT)
	elif _variant==2:
		# Three isolated fragments of the indexing conveyor in the shaft.
		for i in 8:
			_motion=.16*i
			_box(Vector3(16.,1.88*i-2.,-7.+2*i),Vector3(7.5,1.31,7.5),_stone,FLOAT,i*.15)
		_motion=0.
	# Structural rails of the service train.
	for s in [-1,1]:
		_box(Vector3(11.9*s,-2.61,0),Vector3(2.44,1.2,60),_stone,CONCRETE)
		_box(Vector3(11.9*s,-1.96,0),Vector3(.27,.12,60),_flag)

func _crown(p:Vector3,r:float,h:float,thick:float,n:int,face:Color,kind:=METAL,tilt:=0.,arc:=TAU) -> void:
	var span:=arc/n
	var w:=tan(span*.5)*r
	var turn:=Basis(Vector3.RIGHT,tilt)
	for i in n:
		var f:=Basis(Vector3.UP,span*(i+.5))
		var a:=turn*(f*Vector3.BACK)
		var b:=turn*(f*Vector3.RIGHT)
		var c:=turn*Vector3.UP
		_kind=kind
		for s in [-1,1]:
			var q:float=r+s*thick*.5
			_quad(p+a*q,b*(-s)*w*(q/r),c*h*.5,face)
			_quad(p+a*r+c*s*h*.5,b*s*(w+thick*.11),a*thick*.5,face)

func _reservoir() -> void:
	_tower(Vector3(0,5,-58),68,61,12,.14)
	for side in [-1,1]:
		for i in 3:
			var p:=Vector3((18.+i*1.37)*side,3.,-17.+17.*i)
			_crown(p,6.32,42.,.93,16,_stone,CONCRETE)
			for k in [-8.,0.,11.]:
				_crown(p+Vector3.UP*k,6.75,.95,.56,14,STEEL)
				_crown(p+Vector3.UP*(k+.6),6.87,.17,.22,14,_light,LIGHT)
			for j in 3:
				_box(p+Vector3(-7.*side,0.,.76*j),Vector3(.62,42.,.63),COPPER if j==1 else STEEL)
	_bridge(0,-4,-27,62,0,true)
	_bridge(0,11,-27,62)
	if _variant==1:
		for s in [-1,1]:
			_bridge(12.2*s,4.35,0.,49.,PI/2)
			for k in 6:
				_box(Vector3(10.7*s,1.12,-13.+5.*k),Vector3(1.66,6.17,.54),_stone,CONCRETE)
	# Diaphragm of the overflow gate. Daylight shines up through it.
	var iris:=Vector3(0,12.41,-5.+_variant*5.)
	_crown(iris,10.,3.17,1.82,32,_stone,CONCRETE)
	_crown(iris-Vector3.UP*1.43,8.85,.17,.59,32,_light,LIGHT)
	_crown(iris+Vector3.UP*.44,3.1,2.9,.61,20,STEEL)
	_motion=200.+iris.z
	for j in 18:
		var yaw:=TAU*j/18.
		_box(iris+Vector3.BACK.rotated(Vector3.UP,yaw)*6.32,Vector3(1.06,2.17,6.41),STEEL,METAL,yaw+.25)
	_motion=0.

func _mirror_house() -> void:
	# Two half-buildings interpenetrate. The intersection moves into another
	# plane in the final chamber, cutting the upper walkways diagonally.
	for s in [-1,1]:
		var a:=.34+_variant*.15
		_tower(Vector3(s*26,3,-13),19,56,17,-s*a)
		_tower(Vector3(s*20,12,-48),30,68,16,s*.24)
		for j in 3:
			var rise:float=11.*j-3.8
			var x:=float(s)*(14.+j*2.35)
			_bridge(x,rise,-9.+j*9.,31.,PI*.5,j==0)
			_box(Vector3(29.*s,rise+4.4,8.),Vector3(14.,8.8,28.),_stone,CONCRETE)
		# Walls of edge-lit stacked black glass cantilever over the lower bridge.
		for i in 12:
			var z:float=-10.+i*1.95
			var height:=7.37+3.68*cos(z*.31+_variant)
			_box(Vector3(s*11.11,height*.5+3,z),Vector3(1.11,height,.18),INK,METAL,a*s)
			_box(Vector3(s*10.48,height*.5+3,z+s*.4),Vector3(.046,height,.068),_light,LIGHT)
		# Two wedges hanging in unstable equilibrium, a band of brass at the seam.
		for i in 6:
			var h:=12.5+i*2.97
			var turn:=i*.48+_variant*1.62
			var p:=Vector3(s*(6.6-absf(i-3)*1.13),h,-5.24+i*2.27)
			_motion=s*turn
			_box(p,Vector3(5.58,2.38,4.42),_stone,FLOAT,turn*s,s*.35)
			_box(p+Vector3.UP*1.37,Vector3(5.71,.075,4.78),COPPER,FLOAT,turn*s,s*.35)
	_motion=0.
	_bridge(0.,-.5,-27.,61.,0.,true)
	_bridge(0.,19.,-29.,66.)

func _survey() -> void:
	# Calibration races surrounding a suspended reference mass.
	_tower(Vector3(-25,7,-53),42,66,8,.27)
	_tower(Vector3(28,4,-47),31,56,9,-.73)
	var gnomon:=Vector3(-6.+6.*_variant,16.+_variant*1.5,-31.)
	var tilt:=PI*.26+_variant*.31
	_crown(gnomon,15.2,.87,.96,64,_stone,CONCRETE,tilt)
	_crown(gnomon,14.4,.28,.19,64,_light,LIGHT,tilt)
	_crown(gnomon,10.32,.68,.78,48,COPPER,METAL,tilt+.45)
	_crown(gnomon,9.81,.17,.13,48,_light,LIGHT,tilt+.45)
	_motion=1.5
	_box(gnomon,Vector3(7,7,7),INK,FLOAT,.41,PI*.25)
	for i in 6:
		_box(gnomon+Vector3.UP*3.23-Vector3.UP*i*1.34,Vector3(.05,3.,.05),COPPER)
	for s in [-1,1]:
		for j in range(-2,3):
			var z:=j*9.
			var u:=float(s)
			# Antipodal stairs above an inclined bridge.
			_box(Vector3(18.*u,5.,z),Vector3(3.,68.,4.8),_stone,CONCRETE)
			_box(Vector3(16.42*u,.7,z),Vector3(.032,42.,1.4),INK)
			_box(Vector3(16.39*u,1.,z),Vector3(.041,42.,.072),_light,LIGHT)
			for k in 6:
				_box(Vector3(14.*u,1.21*s*k-3.1,z+.8*k),Vector3(3.21,1.2,.8),_stone,CONCRETE)
		_bridge(20.*s,8.,-3.,57.,PI/2,true)
	_bridge(0.,-3.2,-26.,48.)
	_motion=0.

func _heliostat() -> void:
	# A solar furnace sunk below the city. Deliberately break the gate
	# silhouette here to see the receiver beyond the maintenance walk.
	var sun:=Vector3(float(_variant-1)*11.5,10.,-38.)
	_crown(sun,16.9,1.06,5.51,64,INK,METAL,PI/2)
	_crown(sun+Vector3.BACK,14.23,.27,.54,64,Color("ffeaad"),LIGHT,PI/2)
	_crown(sun,19.5,6.21,.68,64,_stone,CONCRETE,PI/2)
	for j in 32:
		var theta:=TAU*j/32.
		var p:=sun+Vector3(cos(theta),sin(theta),0.)*23.
		_box(p,Vector3(8.7,1.65,4.61),_stone,CONCRETE,0.,theta)
	for side in [-1,1]:
		# West-facing screens with split light and an angular overhang.
		_bridge(17.*side,6.1,-3.,58.,PI/2,true)
		_bridge(19.*side,-3.1,-5.,51.,PI/2)
		for i in 20:
			var z:=float(i)*2.28-24.
			var ang:float=.87*side+_variant*.18
			_box(Vector3(13.5*side,2.,z),Vector3(4.6,39.,.26),_stone,CONCRETE,ang)
			_box(Vector3(13.5*side,2.,z)+Vector3.BACK.rotated(Vector3.UP,ang)*.19,Vector3(4.52,28.,.09),COPPER,METAL,ang)
			if i%2==0:
				_box(Vector3(13.5*side,3.,z)+Vector3.LEFT.rotated(Vector3.UP,ang)*(side*2.38),Vector3(.08,21.,.12),Color("ffda81"),LIGHT,ang)
	for i in range(-4,5):
		_box(Vector3(i*2.61,12.,1.),Vector3(2.4,1.2,36.),_stone,CONCRETE,0.,.61)

func _rubble() -> void:
	# A chimney of torn masonry. The player stands below a large fissure.
	for j in 26:
		var yaw:=TAU*j/26.
		var r:=_random.randf_range(24.,41.)
		var d:=Vector3.BACK.rotated(Vector3.UP,yaw)
		var ht:=_random.randf_range(23.,76.)
		_box(d*r,Vector3(_random.randf_range(4.,12.),ht,11.),_stone.darkened(.24),CONCRETE,yaw,.08)
		if j%3!=0:
			_box(d*(r-5.7),Vector3(.19,ht*.87,.14),_light,LIGHT,yaw)
	for i in 240:
		var yaw:=_random.randf()*TAU
		var r:=_random.randf_range(12.9,25.)
		var p:=Vector3.BACK.rotated(Vector3.UP,yaw)*r
		p.y=_random.randf_range(-6.,30.)
		if absf(p.x)<11. and absf(p.z)<17.: continue
		_motion=_random.randf_range(0.,22.)
		var m:=.11+pow(_random.randf(),4.)*2.91
		_box(p,Vector3(.5*m,m*2.,m),_stone,FLOAT,yaw,_motion)
	_motion=0.
	# Spilled office paperwork drifts in the wake.
	for i in 115:
		var x:=_random.randf_range(-14.,14.)
		var p:=Vector3(x,10.16-absf(x)*.71,_random.randf_range(-9.,9.))
		_motion=_random.randf_range(0.,32.)
		_box(p,Vector3(.23,.015,.32),Color("eedccb"),DUST,_motion,_motion*.5)
	_motion=0.
	_bridge(0.,4.2,-29.,64.,.09*_variant)
	for s in [-1,1]:
		_box(Vector3(s*12.7,-.6,0),Vector3(2.,2.,24.),INK,METAL,.04,s*.48)
		_box(Vector3(s*12.7,.62,0),Vector3(1.21,.12,24.),_flag,LIGHT,.04,s*.48)

func _cyclotron() -> void:
	# Offset circular promenades and a single helical staircase.
	var steps:=34
	for k in range(-2,5):
		var p:=Vector3(0.,k*6.67-1.42,-.8)
		var r:=24.7-absf(float(k))*2.35
		_crown(p,r,1.56,6.7,steps,_stone,CONCRETE)
		_crown(p-Vector3.UP*.6,r-3.4,.18,.39,steps,_light,LIGHT)
		if k%2==0:
			_crown(p+Vector3.UP*3,r+2.56,4.8,1.31,steps,INK,OFFICE)
	for i in 24:
		var ang:=TAU*i/24.
		_box(Vector3.BACK.rotated(Vector3.UP,ang)*26.,Vector3(2.,77.,3.2),_stone,CONCRETE,ang)
	for i in 102:
		var theta:=TAU*i/102.+_variant*PI/2
		var p:=Vector3.BACK.rotated(Vector3.UP,theta)*16.88
		p.y=19.*i/102.-5.
		_box(p,Vector3(1.14,.49,2.1),_stone,CONCRETE,theta)
		if i%5==1:
			_box(p+Vector3.UP*.26,Vector3(1.,.04,2.),_light,LIGHT,theta)
	_box(Vector3(0.,36.,0.),Vector3(54.,.22,54.),_light,LIGHT)
	_crown(Vector3(0.,11.,0.),10.1,.16,.17,54,COPPER,METAL)
	_crown(Vector3(0.,11.,0.),9.79,.075,.09,54,_light,LIGHT)

func _organ() -> void:
	# Cantilevered resonator stacks under a bridge crane.
	for side in [-1,1]:
		_tower(Vector3(33.*side,11.,0.),32,65,21,-PI/2)
		for i in 9:
			var ht:=14.+6.*cos(.66*i+_variant*2.35)
			var p:=Vector3(13.*side,ht*.5-5.,i*3.61-14.44)
			_crown(p,1.39,ht+10.,.21,10,COPPER)
			_crown(p+Vector3.UP*(ht*.5+4.4),1.49,.73,.38,10,STEEL)
			_crown(p+Vector3.UP*(ht*.5+4.9),1.54,.18,.24,10,_light,LIGHT)
			for j in range(-2,5):
				_box(Vector3(p.x-1.51*side,float(j)*1.16,p.z),Vector3(.12,.06,1.92),STEEL)
		_box(Vector3(side*11,14,0),Vector3(1.4,1.6,50),STEEL)
		_box(Vector3(side*11,13.,0),Vector3(.16,.27,50),_light,LIGHT)
	for side in [-1,1]:
		var z:float=side*1.05+(_variant-1)*7.5
		_box(Vector3(0,14.4,z),Vector3(26.,1.36,.51),COPPER)
		for i in range(-9,10):
			_box(Vector3(i*1.2,13.07,z),Vector3(.22,2.32,.23),INK,METAL,0.,.47 if i%2==0 else -.47)
		_box(Vector3(0,11.86,z),Vector3(26.,.36,.63),COPPER)
	_tower(Vector3(0,5,-36.),59.,64.,14.)
	_bridge(0.,7.1,-18.,59.,0.,true)

func _archive() -> void:
	# Repeating vertical slabs, each pair offset further into the dusk.
	for side in [-1,1]:
		for i in 4:
			var t:=float(i)*3.6
			var p:=Vector3((14.2+t)*side,3.+i*2.6,-7.41+t)
			_box(p,Vector3(1.31,17.,16.8),_stone.darkened(.23),CONCRETE)
			for j in range(-2,3):
				_box(p+Vector3(-.69*side,3.33*j,0),Vector3(.08,2.54,16.8),INK,OFFICE)
				_box(p+Vector3(-.72*side,3.33*j+1.37,0),Vector3(.17,.032,16.9),_flag,LIGHT)
			for k in 6:
				_box(p+Vector3(-.81*side,0.,k*3.18-7.94),Vector3(.29,17.,.12),INK)
		_bridge(side*16.,-1.85,7.,49.,PI/2)
		_tower(Vector3(side*14.,1.,-32.),25.,55.,5.,side*.27)
		_tower(Vector3(side*30.,7.,6.),32.,63.,8.,PI/2)
	for j in range(-3,4):
		var p:=Vector3(sin(float(j))*1.76,13.24+_variant*2.6,j*4.3)
		_box(p,Vector3(31.,3.,1.63),_stone,CONCRETE,.0,.065*j)
		_box(p-Vector3.UP*1.59,Vector3(30.,.072,.42),_light,LIGHT,.0,.065*j)

func _breach() -> void:
	# Plinths and fragmented staircases have lost their supports entirely.
	for s in [-1,1]:
		for j in 5:
			var pos:=Vector3(s*(_random.randf_range(17.,31.)),6.-j*4.,-29.+12.*j)
			_box(pos,Vector3(7.,45.,6.),_stone,CONCRETE,j*.27,j*.022)
			for k in 5:
				_box(pos+Vector3(-s*4.,k*3.7,0.),Vector3(6.,1.38,3.3),_stone.darkened(.35),CONCRETE,.3)
		for i in 42:
			var p:=Vector3((13.-.025*i)*s,.42*i-3.,(15.-.71*i)*s)
			_motion=.16*i
			_box(p,Vector3(4.,.53,.81),_stone,FLOAT,i*.02,0.)
	_motion=0.
	for i in 270:
		var p:=Vector3(_random.randf_range(-38.,38.),_random.randf_range(-16.,56.),_random.randf_range(-34.,34.))
		if absf(p.x)<13. and absf(p.z)<18. and p.y<13.2: continue
		var d:=.12+pow(_random.randf(),5.)*3.3
		_motion=_random.randf_range(0.,32.)
		_box(p,Vector3(d,d,d),_stone.darkened(.24),FLOAT,_motion,_motion*.25)
	_motion=0.
	var o:=Vector3(0,15.,-32.)
	for i in 4:
		var r:=13.+2.81*i
		_crown(o,r,1.8+i,1.22,48,INK,METAL,PI/2+_variant*.12)
		_crown(o,r-.71,.21,.17,48,_light,LIGHT,PI/2+_variant*.12)
	_box(o,Vector3(11.,11.,11.),INK,FLOAT,PI*.25,.75)
