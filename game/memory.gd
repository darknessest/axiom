extends Node3D
## The Last Shift. One paper bird for each vanished clerk.
## The host calls build(id) in a chamber or build_atrium(completed) at the hub.
const Art = preload("res://game/memory_art.gd")
const ROOTS := [
	Vector3(-6.40,2.50,0.30),Vector3(5.41,3.54,-4.40),Vector3(6.39,3.86,1.43),
	Vector3(-5.4,6.64,-2.36),Vector3(6.02,6.8,-1.7),Vector3(-6.35,6.51,-4.07),
	Vector3(6.25,4.2,0.9),Vector3(-6.2,3.25,-2.8),Vector3(5.8,4.3,1.83),
	Vector3(-6.53,3.55,-4.6),Vector3(-5.77,3.17,0.51),Vector3(6.18,4.25,-2.1),
	Vector3(6.2,3.53,-3.3),Vector3(-6.0,3.35,-3.13),Vector3(5.63,3.8,0.8),
	Vector3(-6.1,3.33,-2.1),Vector3(6.13,3.93,0.15),Vector3(-6.18,5.08,-1.74),
	Vector3(-6.45,3.2,-4.6),Vector3(6.44,4.2,-2.35),Vector3(6.2,4.65,0.61),
	Vector3(6.47,3.1,-3.25),Vector3(-6.4,4.0,1.49),Vector3(-6.02,3.2,-2.45),
	Vector3(6.13,3.0,0.83),Vector3(-6.13,4.14,-3.77),Vector3(-6.41,4.2,-5.7),
	Vector3(5.24,5.1,1.65),Vector3(-5.86,3.73,2.45),Vector3(5.39,3.35,-3.4)
]

var _id:=-1
var _chapter:=0
var _elapsed:=0.0
var _release:=-1.0
var _origin:=Vector3.ZERO
var _side:=1.0
var _offices:Array[Node3D]=[]
var _pages:MultiMesh
var _birds:MultiMesh
var _others:Array[Node3D]=[]
var _trace:Node3D
var _launch:=Vector3.ZERO
var _complete:=0
var _finale:Node3D
var _drift:=0.0
var _tempo:=1.0
var _clock:=0.0
var _settled:=false
var _landed:=false

func _piece(part:String,host:Node3D)->MeshInstance3D:
	var item:=MeshInstance3D.new()
	item.mesh=Art.mesh(part)
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(item)
	return item

func _flock(part:String,count:int)->MultiMesh:
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.use_colors=true
	batch.mesh=Art.mesh(part)
	batch.instance_count=count
	for i in count:
		batch.set_instance_color(i,Color.WHITE)
		batch.set_instance_custom_data(i,Color(fposmod(i*0.618,1.0),0,0))
	batch.custom_aabb=AABB(Vector3(-9,-1,-13),Vector3(18,14,26))
	var item:=MultiMeshInstance3D.new()
	item.multimesh=batch
	item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	return batch

func _station()->Node3D:
	var root:=Node3D.new()
	add_child(root)
	_piece("desk",root)
	_piece("seat",root)
	_piece("cup",root)
	_piece("lamp",root)
	_offices.append(root)
	return root

func _arrange(root:Node3D,t:float,float_weight:float)->void:
	var chair:Node3D=root.get_child(1)
	var cup:Node3D=root.get_child(2)
	var lamp:Node3D=root.get_child(3)
	chair.position=Vector3(-0.15,0,0.85)+Vector3(-0.41,0.25+0.21*sin(t),0.54)*float_weight
	chair.rotation=Vector3(0.52*sin(t*0.41)*float_weight,-0.23+float_weight*1.1,-0.68*float_weight)
	cup.position=Vector3(-0.62,0.80,0.065)+Vector3(0.097,0.48+0.11*cos(t*1.5),0.16)*float_weight
	cup.rotation=Vector3(0.21,sin(t),1.23)*float_weight
	lamp.position=Vector3(-0.68,0.8,-0.261)+Vector3(-0.094,0.16+0.13*sin(t+0.5),0.07)*float_weight
	lamp.rotation.z=-0.26*float_weight

func build(room_id:int)->void:
	_id=room_id
	_chapter=floori(_id/3.0)
	_origin=ROOTS[_id]
	_side=signf(_origin.x)
	_station()
	if _chapter==2 or _chapter==5 or _chapter==9:
		_station()
	_trace=_piece("clerk",self)
	# At first we see one person. In the later wings earlier evacuees wait
	# beside the exit, faces turned back towards the last desk.
	if _chapter>=5: _others.append(_piece("clerk",self))
	if _chapter>=8: _others.append(_piece("clerk",self))
	if _id==29: _others.append(_piece("clerk",self))
	_pages=_flock("memo",10+2*_chapter)
	_birds=_flock("bird",1)
	_chamber()

func resolve()->void:
	if _id<0 or _release>=0: return
	_launch=_flight()
	_release=0.0

func build_atrium(completed:Array)->void:
	# Count discoveries rather than the current level. Replaying a room cannot
	# duplicate a bird and the finale can be reached in any order.
	var seen:={}
	for entry in completed:
		if typeof(entry)==TYPE_INT and entry>=0 and entry<ROOTS.size(): seen[entry]=true
	_complete=seen.size()
	_floor_light()
	for i in 5: _station()
	_pages=_flock("memo",58)
	_birds=_flock("bird",maxi(_complete,1))
	_birds.visible_instance_count=_complete
	if _complete==ROOTS.size():
		_finale=_piece("bird",self)
		_trace=_piece("clerk",self)
	_atrium()

func _process(delta:float)->void:
	_elapsed+=delta
	if _id<0:
		if _pages: _atrium()
		return
	if _release>=0: _release+=delta
	# The displaced office feels laws used by the player. A stilled rebound
	# also holds the furniture, while the crumpled bird remains alive.
	var host:=get_parent()
	var intensity:=0.0
	var pace:=1.0
	if "active" in host and "laws" in host:
		for i in 3:
			if not host.active[i]: continue
			match host.laws[i]:
				"Reverse g","Buoyant": intensity=1.0
				"Low g","Area lift","Gain": intensity=0.52
				"Stasis": pace=0.0
				"Time slip","Slow light": pace=0.25
				_: intensity=0.35
	_drift=move_toward(_drift,intensity,delta*1.7)
	_tempo=move_toward(_tempo,pace,delta*6)
	_clock+=delta*_tempo
	_chamber()

func _flight()->Vector3:
	# A tangential loop near the stranded desk. The first bird starts on
	# the near side of the player's sightline so its flight reads at phone size.
	var a:=_elapsed*0.92+_id*0.65
	var target:=_origin+Vector3(-_side*(1.71+0.99*sin(a)),1.0+0.43*cos(a*1.93),0.3+1.6*cos(a))
	if _chapter==1: target.y-=2.49
	if _id==0:
		var u:=smoothstep(0.2,3.2,_elapsed)
		target=Vector3(-4.18,1.56,6.96).lerp(target,u)+Vector3(-0.76,0.62,0)*sin(PI*u)
	return target

func _chamber()->void:
	var t:=_clock+_id
	var ease_out:=smoothstep(0.0,2.1,_release)
	var lift:=0.56*_drift*(1.0-ease_out)
	for i in _offices.size():
		var root:=_offices[i]
		var base:=_origin
		if i: base=Vector3(-base.x,base.y+(0.0 if _chapter==2 else 1.16),base.z)
		var a:=t*0.45
		var spin:=0.28+0.16*sin(a)
		var rot:=0.36 if i else -0.46
		var height:=0.11*cos(a+0.66)
		match _chapter:
			1: spin=PI+0.07*sin(a)
			2: spin=0.32*signf(base.x)
			3: spin=(_id%3+1)*PI/6
			4: height=0.30*cos(t); rot=t*0.24
			5: rot=t*0.37*(1 if i else -1)
			6: spin=0.63*cos(a); rot=a
			7: height=0.66*absf(sin(t*0.77)); spin*=1.33
			8: height=0.02; rot=0.03
			9: spin+=0.7*cos(t*0.61+i*PI)
		# A perspective impossibility rights itself when this chamber is healed.
		root.position=base+Vector3(0,height+lift,0)
		root.position.y=lerpf(root.position.y,3.48,ease_out)
		root.rotation=Vector3(-0.12+0.18*cos(a*0.9),rot,spin)*(1-ease_out)
		_arrange(root,t,(1-ease_out)*0.84)

	var burst:=smoothstep(0.0,1.4,_release)
	var vertical:=-1.0 if _chapter==1 else 1.0
	if _release>1.8: _pages.visible_instance_count=0
	for i in (_pages.instance_count if _release<=1.8 else 0):
		var h:=fposmod(_clock*0.124+0.618*i,1.0)
		var angle:=h*3.1+i*2.39
		var amount:=0.21+1.34*h
		var p:=_origin+Vector3(cos(angle)*amount,vertical*(h*3.6+0.39)+lift,sin(angle)*amount)
		# Each wing leaves a different fault in the archive. Keep the stream
		# outside the player's eye line except during the release.
		match _chapter:
			2:
				if i%2: p.x=-p.x
			3:
				# A square orbit with sharp corners in the maximum metric.
				var c:=Vector2.from_angle(h*TAU)
				c/=maxf(absf(c.x),absf(c.y))
				p=_origin+Vector3(c.x*1.25,1.0+1.23*c.y+lift,0.86*sin(t*0.46))
			4:
				p=_origin+Vector3(-_side*(2.1*h+cos(angle)),0.55+h*2.46+lift,(h-0.5)*9)
			5,9:
				# The two displaced desks exchange files in a high, parabolic arc.
				p=_origin+Vector3(-_origin.x*2*h,0.69+sin(h*PI)*1.78+0.18*sin(angle)+lift,cos(angle)*0.46)
			6:
				p=_origin+Vector3(cos(h*TAU+t*0.42)*1.62,0.47+h*2.79+lift,sin(h*TAU+t*0.42)*1.81)
			7:
				p.y=_origin.y+2.04+1.62*absf(sin(angle+t))*h+lift
				p.z+=h*3.2
			8:
				p=_origin+Vector3(-_side*(1.74+0.93*sin(t*0.93-h*3.14)),1.0+0.58*cos(t*1.26+h*PI),h*5.63-2.8)
		p.y=minf(p.y,7.77)
		var j:=fposmod(i*0.382,1.0)
		var line_side:=_side if _others.is_empty() or i%2==0 else -_side
		var drift:=Vector3(line_side*(3.28+0.52*j),j*1.7+0.23,-8.8)
		p=p.lerp(drift,burst)
		p.y+=sin(PI*burst)*(0.5+sin(angle))
		var size:=(0.7+0.67*j)*smoothstep(0,0.1,h)*(1-smoothstep(0.9,1,h))*(1-smoothstep(1.05,1.7,_release))
		var b:=Basis.from_euler(Vector3(cos(angle*2.0),angle*1.75,h*1.6))
		_pages.set_instance_transform(i,Transform3D(b.scaled(Vector3.ONE*maxf(0.001,size)),p))
	var appear:=smoothstep(0.41,1.28,_release)*(1.0-smoothstep(2.0,2.62,_release))
	_trace.visible=appear>0.015
	if _trace.visible:
		_trace.position=Vector3(_side*(3.46-0.42*appear),0.05,-8.28-0.93*burst)
		_trace.rotation.y=_side*0.88
		_trace.scale=Vector3(1,appear,1)
	for i in _others.size():
		var echo:=_others[i]
		var phase:=_release-i*0.13
		var emerge:=smoothstep(0.38,1.10,phase)*(1.0-smoothstep(1.77,2.34,phase))
		echo.visible=emerge>0.02 and _release>=0
		if echo.visible:
			var side:=-_side if i%2==0 else _side
			var size:=0.92+0.071*sin(i*1.81)
			echo.position=Vector3(side*(3.2+1.18*ceili(i*0.5)),0.05,-8.18-1.10*burst+i*0.16)
			echo.rotation.y=side*1.04
			echo.scale=Vector3(size,size*emerge,size)
	var bird_pos:=_flight()
	var heading:=-_side+sin(_elapsed*0.92)
	var bank:=0.19*sin(t*1.3)
	if _release>=0:
		var u:=smoothstep(0,2.10,_release)
		var end:=Vector3(_side*1.19,2.28,-11.16)
		bird_pos=_launch.lerp(end,u)
		bird_pos+=Vector3(-_side*1.73,0.87,0.0)*sin(PI*u)
		bird_pos.y+=0.18*sin(_release*2.1)*u
		heading=_side*0.37*cos(u*PI)
		bank=0.46*sin(u*TAU)
	var basis_flight:=Basis.from_euler(Vector3(0.08,heading,bank))
	_birds.set_instance_transform(0,Transform3D(basis_flight.scaled(Vector3.ONE*0.86),bird_pos))

func _atrium()->void:
	if _finale and not _settled: _footprint.set_shader_parameter("finale_time",_elapsed)
	# The revolving office travels from high in the shaft to the floor below.
	# Each six recovered names bring one desk down, independent of route.
	var t:=_elapsed
	for i in _offices.size():
		if _settled: break
		var root:=_offices[i]
		var remaining:=1.0-clampf((_complete-i*6.0)/6.0,0.0,1.0)
		var disturbance:=remaining
		if _finale:
			remaining=1.0-smoothstep(i*0.33,1.96+i*0.33,t)
			disturbance=remaining
		var a:=(i+0.06)*TAU/5.0
		var d:=Vector3(sin(a),0,cos(a))
		var height:=(2.72+i*1.36+0.16*sin(t*0.84+i))*remaining
		root.position=d*(1.94-0.32*disturbance)+Vector3.UP*height
		root.rotation=Vector3(0.19*cos(t*0.5+i)*disturbance,a+disturbance*0.37*cos(i+t*0.29),sin(i*1.76+t*0.5)*disturbance*0.42)
		_arrange(root,t+i*0.41,disturbance*0.74)

	if _finale and t>3.43: _settled=true
	for i in (_pages.instance_count if not _finale or t<5.0 else 0):
		var h:=fposmod(i*0.61803+t*0.067,1.0)
		var a:=h*TAU*1.5+i*0.74
		var r:=0.48+sin(PI*h)*0.4+0.23*cos(i*3.7)
		var v:=Vector3(r*sin(a),h*10.65+0.22,r*cos(a))
		var weight:=1.0
		if _finale:
			v.x*=1+smoothstep(1,3,t)
			v.z*=1+smoothstep(1,3,t)
			v.y*=1-smoothstep(2.0,4.8,t)
			weight=1-smoothstep(3.75,4.8,t)
		var size:=smoothstep(0,0.1,h)*(1-smoothstep(0.83,1,h))*weight
		var b:=Basis.from_euler(Vector3(0.7+sin(a),i+a,0.65*sin(a+h)))
		_pages.set_instance_transform(i,Transform3D(b.scaled(Vector3.ONE*maxf(0.001,size)),v))
	if _finale:
		# The displaced workers are freed together. Their pages briefly carry
		# the outline of one last person before taking a single shape in flight.
		var arrive:=smoothstep(1.0,2.1,t)*(1-smoothstep(4.0,4.78,t))
		_trace.visible=arrive>0.01
		_trace.position=Vector3(0,2.3+0.44*arrive,0)
		_trace.scale=Vector3(1.73,1.73*maxf(0.001,arrive),1.73)
		var grow:=smoothstep(4.1,5.75,t)
		_finale.visible=grow>0.01
		_finale.position=Vector3(0,4.61+2.35*smoothstep(5.2,8.0,t)+0.29*sin(1.91*t),0)
		_finale.scale=Vector3.ONE*maxf(0.001,3.82*grow)
		_finale.rotation=Vector3(-0.15,PI+0.23*(t-5.0),0.16*cos(t*1.3))
		if t>5: _pages.visible_instance_count=0
		# Keep the hero in flight, leave all the little ones settled.
		if _landed: return
		if t>10.1: _landed=true
	for i in _complete:
		var a:=i*2.4+t*0.43
		var h:=2.04+fposmod(i*0.33,6.55)+0.49*sin(a*1.3)
		var v:=Vector3(2.9*sin(a),h,2.9*cos(a))
		var size:=0.48+0.10*cos(i)
		if _finale:
			var u:=smoothstep(2.2+i*0.03,4.9+i*0.03,t)
			v=v.lerp(Vector3(0,4.62,0),u)
			size*=1-u
			if t>5.85:
				# After the reveal each bird returns to an individual desk.
				var seat:=_offices[i%5]
				var spot:=Vector3(-0.47+floori(i/5.0)*0.187,0.951,0.36)
				var arrive:=smoothstep(5.85+i*0.04,8.58+i*0.04,t)
				v=_finale.position.lerp(seat.transform*spot,arrive)
				v.x+=sin(PI*arrive)*sin(i)*0.7
				size=0.125*smoothstep(0.0,0.1,arrive)
				a=lerp_angle(a,seat.rotation.y+PI*0.5,arrive)
				_birds.set_instance_custom_data(i,Color(fposmod(i*0.618,1.0),arrive,0))
		var b:=Basis.from_euler(Vector3(0,a-PI*0.5,0.13*sin(a)))
		_birds.set_instance_transform(i,Transform3D(b.scaled(Vector3.ONE*maxf(0.001,size)),v))

# One floor influence for the entire archive. The displaced chairs cast broad,
# weak shadows, sharpening into a footprint as the five desks come home.
const FOOTPRINT:="""
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float seats;
uniform float finale_time;
varying vec2 p;
void vertex(){p=VERTEX.xz;}
void fragment(){
    float shadow=0.0;
    for(int i=0;i<5;i++){
        float f = float(i);
        float phase = (f+0.06)*1.256637;
        vec2 face = vec2(sin(phase),cos(phase));
        float landed = seats==5.0?smoothstep(1.0+f*0.33,1.96+f*0.33,finale_time):clamp(seats-f,0.,1.);
        vec2 q = vec2(dot(p,vec2(face.y,-face.x)),dot(p,face));
        float softness = mix(0.75,0.12,landed);
        float depth = mix(0.10,0.78,landed);
        vec2 side = max(abs(vec2(abs(q.x)-0.66,q.y-1.94))-vec2(0.205,0.35), vec2(0.0));
        float desk = 1.0-smoothstep(0.0,softness,length(side));
        float chair = 1.0-smoothstep(0.0,softness+0.56,length(q-vec2(-0.15,2.79)));
        float base = 1.0-smoothstep(0.025,0.73,length(max(abs(q-vec2(0.,2.05))-vec2(0.96,0.51),vec2(0.))));
        shadow = max(shadow,depth*max(0.54*base,max(chair,desk)));
    }
    float r=length(p);
    float warmth = (0.32+seats*0.05)*(1.0-smoothstep(0.1,1.47,r));
    float orbit = 0.21*(1.0-smoothstep(0.0,0.05,abs(r-0.64-0.035*cos(TIME*1.6))));
    vec3 light = vec3(1.,0.53,0.14);
    float a = warmth+orbit;
    vec3 rgb = mix(vec3(0.02,0.017,0.012),light,a/(a+shadow+0.001));
    ALBEDO=OUTPUT_IS_SRGB?rgb:pow(rgb,vec3(2.2));
    ALPHA=clamp(a+shadow,0.,0.83)*(1.0-smoothstep(3.43,3.56,r));
}
"""

var _footprint:ShaderMaterial
func _floor_light()->void:
	var plane:=PlaneMesh.new()
	plane.size=Vector2(7.14,7.14)
	_footprint=ShaderMaterial.new()
	var shader:=Shader.new()
	shader.code=FOOTPRINT
	_footprint.shader=shader
	_footprint.set_shader_parameter("seats",_complete/6.0)
	var pool:=MeshInstance3D.new()
	pool.mesh=plane
	pool.material_override=_footprint
	pool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)
	pool.position.y=0.014
