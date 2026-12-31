extends Node3D
## Static chamber shell. A single opaque mesh combines stone, fixtures and glass.
## Lighting of the shell is analytic, so only interactive objects need real lights.

const WINGS := ["IMPULSE", "INVERSION", "RESONANCE", "MEASURE", "RADIANCE",
	"SYNTHESIS", "HOLONOMY", "RESONATORS", "CAUSALITY", "PARADOX"]
const DAYLIGHT := ["fff5dc", "85cdff", "91ebdd", "cfbeff", "ffca78",
	"ff6758", "d3ff9e", "ff8bc9", "8caeff", "f1fcff"]
const STONE := ["99968e", "61788d", "527971", "746e87", "ab906c",
	"705458", "708561", "775875", "424d6a", "adb1b7"]
const PENNANT := ["c41f29", "ad2738", "a71e25", "a42139", "b62212",
	"f52b28", "8c2c14", "f3554a", "f49e30", "1c1c24"]

const CONCRETE := 1
const FLOOR := 2
const FABRIC := 3
const GLASS := 4
const METAL := 0

# Surface UVs are in metres. Painted contact occlusion and a blurred, virtual
# reflection of the illuminated transom avoid a second camera or screen copy.
const SURFACE := """
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 sun;
uniform vec3 flag;
uniform float angle;
uniform int axiom;
varying vec3 world;
varying vec3 pigment;

void vertex() {
    world = VERTEX;
    pigment = COLOR.rgb;
}

float band(float x, float r, float fade) {
    return 1.0 - smoothstep(r, r + fade, abs(x));
}

void fragment() {
    vec3 out_color = pigment;
    float kind = UV2.x;
    vec3 d = CAMERA_POSITION_WORLD - world;
    float depth = length(d);
    vec2 side = abs(world.xz);
    float corner = min(9.0 - side.x, 13.0 - side.y);
    if (kind > 0.5 && kind < 2.5) {
        bool slab = kind > 1.5;
        vec2 tile = UV / (slab ? vec2(2.0) : vec2(2.15, 1.18));
        vec2 local = abs(fract(tile) - 0.5);
        vec2 fw = clamp(fwidth(tile), vec2(0.001), vec2(0.35));
        vec2 joint = smoothstep(vec2(0.495) - fw, vec2(0.50), local);
        float seam = max(joint.x, joint.y) * min(1.0, 0.009 / max(fw.x, fw.y));
        float n = texture(grain, UV * 0.18).r - 0.5;
        float g = texture(grain, UV * 0.91).r - 0.5;
        float flecks = texture(grain, UV * 3.8).r - 0.5;
        float aggregate = 1.0 + 0.37*n + 0.36*g + 0.68*flecks - 0.36*seam;
        if (slab) {
            // Grazing reflection of the back wall and its pair of vertical lights.
            float t = clamp((13.0 + world.z) / max(0.001, d.z), 0.0, 10.0);
            float rx = abs(world.x - d.x*t + 0.32*n + 0.18*g);
            float ry = d.y*t + g*0.35;
            float refl = smoothstep(0.3, 3.5, ry) * band(ry - 5.0, 5.0, 1.0);
            out_color += refl * (0.25 * sun * band(rx-6.8, 0.09, 0.52)
                         + 0.29 * flag * band(rx-4.1, 0.77, 0.5));
            // Raking daylight through the side bays, with soft penumbrae.
            float slit = mod(world.z - angle*(world.x + 9.0) + 13.0, 6.5);
            float beam = band(slit-3.25, 2.35, 0.53) * (1.0-0.8*band(slit-3.25,0.07,0.28));
            out_color += sun * (0.045 + 0.23 * beam) * band(world.x + 4.7, 1.1, 3.8);
            out_color += sun * 0.09 * band(side.x-8.3, 0.1, 0.85);
            out_color *= 0.26 + 0.74 * smoothstep(0.0, 1.3, corner);
            out_color *= vec3(0.73, 0.8, 0.9) + sun * 0.16;
        } else {
            // Paired form ties and streaks left in the concrete by the mould.
            float hole = length((local - vec2(0.372, 0.304)) * vec2(1.82,1.0));
            float aa = clamp(fwidth(hole), 0.003, 0.032);
            aggregate -= 0.61 * band(hole, 0.013, aa) * min(1.0, 0.02/aa);
            aggregate += 0.22 * (texture(grain, UV * vec2(1.1,0.056)).r - 0.5);
            float form = textureLod(grain, floor(tile) * 0.061, 2.0).r;
            aggregate += 0.23 * (form-0.5);
            float h = world.y;
            float top = smoothstep(6.6, 14.5, h);
            out_color *= (0.34 + 0.66*smoothstep(0.0,1.8,h)) * (1.0 - 0.56*top);
            out_color *= 1.0 - 0.53 * band(h-4.68,0.0,1.55);
            out_color *= 0.58 + 0.42*smoothstep(-0.2,1.7,max(9.0-side.x,13.0-side.y));
            if (side.x > 8.6) {
                float bay = abs(mod(world.z+13.0,6.5)-3.25);
                out_color *= 1.0 - 0.42*band(bay-2.78,0.0,0.84);
                out_color += sun*0.14*band(bay-3.25,0.08,0.72)*band(h-1.6,0.85,1.22);
            }
            if (world.z < -12.6) {
                out_color += 0.31*sun*band(side.x-6.8,0.12,1.65);
                out_color *= 1.0-0.65*band(side.x-4.1,0.90,0.46)*smoothstep(0.8,1.8,h);
            }
        }
        out_color *= clamp(aggregate, 0.14, 1.65);
    } else if (kind > 2.5 && kind < 3.5) {
        float fold = sin(27.0*UV.x + 0.3*UV.y) + 0.55*sin(11.0*UV.x - 0.5*UV.y);
        float shade = 0.69 + 0.14*fold + 0.28*band(UV.y-3.5,0.9,3.8);
        out_color *= shade;
    } else if (kind > 3.5) {
        out_color *= 1.27 - 0.56 * smoothstep(5.5, 10.1, world.y);
    }
    if (world.y > 4.65 && side.x > 6.7) {
        float haze = band(world.y - 6.7, 0.0, 3.46) * smoothstep(6.7,9.0,side.x);
        out_color += sun * haze * (world.x < 0.0 ? 0.23 : 0.076);
    }
    if (kind < 0.5) {
        out_color *= 0.69 + 0.31 * (1.0-band(world.y-0.1,0.0,1.8));
    }
    out_color = mix(out_color, sun * vec3(0.41,0.50,0.58), min(depth * 0.007, 0.32));
    // Change the visible laws of the room without sampling a second framebuffer.
    if (axiom == 1) {
        // A metric grid continues up the walls.
        vec2 cell = abs(fract(UV) - 0.5);
        vec2 fw = clamp(fwidth(UV), vec2(0.002), vec2(0.085));
        vec2 lines = smoothstep(vec2(0.50)-fw, vec2(0.502), cell);
        float mark = max(lines.x, lines.y);
        float fade = 1.0 - smoothstep(5.5, 18.0, depth);
        out_color = out_color*vec3(0.78,1.05,1.08) + mark*fade*vec3(0.02,0.18,0.19);
    } else if (axiom == 2) {
        // A family of Cassini ovals to signal the changed circumference rule.
        vec2 plane = world.xz + vec2(0.0, world.y);
        vec2 shift = vec2(4.0, 0.0);
        float lobe = length(plane - shift) * length(plane + shift);
        float curve = sqrt(lobe);
        float dr = clamp(fwidth(curve), 0.009, 0.23);
        float isoline = band(fract(curve * 0.5 + 0.5)-0.5,0.002,dr);
        out_color = out_color*vec3(1.09,0.97,0.84) + isoline*vec3(0.098,0.059,0.16);
    } else if (axiom == 3) {
        // Doppler tint progresses from red to blue through the hall.
        float shift = 0.5 + 0.5*sin(0.39*world.z + 1.32*TIME);
        vec3 tint = mix(vec3(1.48,0.69,0.55),vec3(0.52,0.92,1.76),shift);
        float strength = smoothstep(0.04,0.82,length(out_color));
        out_color *= mix(vec3(1.0), tint, strength);
    } else if (axiom == 4) {
        // A climbing contour wraps around the shaft. Tick marks are one metre apart.
        float wall = smoothstep(0.02, 0.6, world.y);
        float tick = band(fract(world.y + 0.5)-0.5, 0.008, 0.03);
        float lift = band(fract(0.125*world.y - 0.17*TIME)-0.5, 0.01, 0.10);
        out_color *= vec3(0.87,1.05,0.94);
        out_color += wall * (0.18*tick + 0.25*lift) * vec3(0.65,1.0,0.54);
    } else if (axiom == 5) {
        // Colour leaves the architecture while the puzzle apparatus stays vivid.
        float mono = dot(out_color,vec3(0.299,0.587,0.114));
        out_color = mix(out_color,vec3(0.68,0.91,1.09)*mono,0.91);
    } else if (axiom == 6) {
        // Two afterimages follow each passing band of light.
        float phase = fract(world.z * 0.047 + TIME * 0.19);
        float echo = band(phase-0.65,0.008,0.072) + 0.52*band(phase-0.47,0.006,0.058)
                   + 0.27*band(phase-0.29,0.004,0.048);
        out_color += echo * vec3(0.22,0.13,0.04);
    }
    ALBEDO = OUTPUT_IS_SRGB ? out_color : pow(max(out_color, vec3(0.0)), vec3(2.2));
}
"""

const GRAIN = preload("res://game/grain.png")
var _mesh := SurfaceTool.new()
var _material := ShaderMaterial.new()
var _stone: Color
var _flag: Color
var _light: Color
var _steel := Color("242729")
var _ink := Color("111315")

func build(chapter: int, room: int) -> void:
	_stone = Color(STONE[chapter])
	_flag = Color(PENNANT[chapter])
	_light = Color(DAYLIGHT[chapter])
	_illumination()
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(Vector3(0,-0.1,0), Vector3(18,0.2,26), Color("393a3b"), FLOOR)
	_entrances(chapter, room)
	_galleries(chapter, room)
	_roof(chapter, room)
	_finish(room)

func _finish(room: int) -> void:
	var shader := Shader.new()
	shader.code = SURFACE
	var material := _material
	material.shader = shader
	material.set_shader_parameter("grain", GRAIN)
	material.set_shader_parameter("sun", Vector3(_light.r, _light.g, _light.b))
	material.set_shader_parameter("flag", Vector3(_flag.r, _flag.g, _flag.b))
	material.set_shader_parameter("angle", [0.42, -0.65, 0.85][room])
	var shell := MeshInstance3D.new()
	shell.mesh = _mesh.commit()
	_mesh.clear()
	shell.material_override = material
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shell)

func set_law(law: String) -> void:
	var mode := maxi(0, ["", "Max norm", "π → 2", "Slow light", "Area lift", "Stasis", "Time slip"].find(law))
	_material.set_shader_parameter("axiom", mode)

func _illumination() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("373a40")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dbe3eb")
	env.ambient_light_energy = 0.65
	world.environment = env
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-46,-55,0)
	key.light_color = _light.lerp(Color.WHITE, 0.63)
	key.light_energy = 1.06
	add_child(key)

func _entrances(chapter: int, room: int) -> void:
	for end in [-1, 1]:
		var z := float(end) * 13.0
		_box(Vector3(0,7,z+end*0.16),Vector3(18,14,0.32),_stone.darkened(0.28),CONCRETE)
		_box(Vector3(0,0.14,z-end*0.06),Vector3(18,0.28,0.12),_ink)
		_box(Vector3(0,10.05,z-end*0.85), Vector3(18,1.0,1.7),_steel)
		_box(Vector3(0,10.7,z-end*0.9), Vector3(18,0.3,1.8),_stone.darkened(0.3),CONCRETE)
		_box(Vector3(0,9.52,z-end*0.85), Vector3(13,0.045,0.16),_light)
		for s in [-1,1]:
			var x := 4.1*float(s)
			var pieces := 1 + chapter%3
			var width := 1.95/pieces
			for i in range(pieces):
				var bottom := 1.6 + (room+1)*0.45*i + (0.65 if room == 1 and s>0 else 0.0)
				var px: float = x + s*(width*(i+0.5)-0.975)
				_box(Vector3(px,(9.6+bottom)/2,z-end*0.15),Vector3(width-0.08,9.6-bottom,0.07),_flag,FABRIC)
				_box(Vector3(px,bottom,z-end*0.2),Vector3(width-0.045,0.046,0.04),_ink)
				_box(Vector3(px,bottom+0.19,z-end*0.19),Vector3(width-0.26,0.066,0.006),_light)
			_box(Vector3(6.8*s,4.84,z-end*0.08),Vector3(0.82,9.6,0.16),_ink)
			_box(Vector3(6.8*s,4.85,z-end*0.18),Vector3(0.31,9.42,0.045),_light)
			for y in range(1,10):
				_box(Vector3(6.8*s,y,z-end*0.22),Vector3(0.4,0.045,0.02),_steel)
			_box(Vector3(8.27*s,5.25,z-end*0.12),Vector3(1.31,10.5,0.24),_stone,CONCRETE)
			_box(Vector3(2.52*s,5.25,z-end*0.09),Vector3(0.72,10.5,0.18),_stone,CONCRETE)
		if end == 1:
			_box(Vector3(0,2.46,12.92),Vector3(4.12,4.92,0.15),_steel)
			for j in range(16):
				_box(Vector3(0,j*0.28+0.21,12.83),Vector3(3.88,0.257,0.032),Color("37393a"))
			_box(Vector3(0,4.69,12.8),Vector3(3.75,0.068,0.06),_light)

func _galleries(chapter: int, room: int) -> void:
	for side in [-1, 1]:
		var x := float(side)*9.0
		_box(Vector3(x+0.15*side,2.5,0), Vector3(0.3,5,26),_stone,CONCRETE)
		_box(Vector3(x-side*0.07,0.16,0), Vector3(0.14,0.32,26),_steel)
		_box(Vector3(x-side*0.095,4.74,0), Vector3(0.19,0.45,26),_ink)
		_box(Vector3(x+side*1.65,8.5,0), Vector3(0.2,7.2,26),_light if side < 0 else _light.darkened(0.42),GLASS)
		_box(Vector3(x+side*0.81,5.05,0), Vector3(1.8,0.25,26),_steel)
		_box(Vector3(x,12.7,0), Vector3(3.6,4.7,26),_steel,CONCRETE)
		for i in range(5):
			var z := -13.0+6.5*i
			_box(Vector3(x-side*0.13,5.4,z),Vector3(0.26,10.8,1.04),_stone.darkened(0.22),CONCRETE)
			_box(Vector3(x+side*0.8,8.05,z),Vector3(1.6,6.0,1.04),_steel)
			_box(Vector3(x-side*0.27,1.53,z),Vector3(0.03,3.06,0.32),_ink)
			_box(Vector3(x-side*0.29,1.68,z),Vector3(0.012,2.32,0.056),_light)
		for i in range(4):
			var z := -9.75+6.5*i
			_box(Vector3(x-side*0.12,4.59,z),Vector3(0.05,0.048,4.1),_light)
			if chapter < 6:
				for pane in range(-2,3):
					_box(Vector3(x+side*0.24,7.9,z+pane),Vector3(0.31,5.66,0.088),_steel)
				for j in range(2 + chapter%3):
					_box(Vector3(x+side*0.046,6.13+1.13*j,z),Vector3(0.18,0.089,5.83),_steel)
			else:
				_shutters(x, z, side, chapter, room)
			if i == 1 or i == 3:
				_legend("%02d" % (chapter*3+room+1), Vector3(x-side*0.01,2.65,z),side,0.019)
				_legend(WINGS[chapter], Vector3(x-side*0.01,1.43,z),side,0.0034)
			else:
				_panel(x, z, side, chapter, room)

func _panel(x: float, z: float, side: int, chapter: int, room: int) -> void:
	_box(Vector3(x-side*0.02,2.25,z),Vector3(0.04,3.39,4.88),_ink)
	match chapter:
		0:
			# Sound baffles.
			for j in range(-8,9):
				_box(Vector3(x-side*0.086,2.25,z+j*0.28),Vector3(0.099,3.39,0.132),_stone.darkened(0.63))
		1:
			# Inverted stairs.
			for j in range(-5,6):
				var h := 3.0 - absf(j)*0.44
				var y := 3.94-h*0.5 if side > 0 else 0.56+h*0.5
				_box(Vector3(x-side*0.11,y,z+j*0.42),Vector3(0.13,h,0.36),_stone,CONCRETE)
		2:
			# Standing waves.
			for j in range(-12,13):
				var h := 1.6 + 1.34*cos(j*PI*(room+1)/6.0)
				_box(Vector3(x-side*0.11,2.25,z+j*0.19), Vector3(0.14,h,0.068),_light.darkened(0.19))
		3:
			for j in range(-3,4):
				for row in range(-2,3):
					_box(Vector3(x-side*0.093,2.25+row*0.64,z+j*0.68),Vector3(0.1,0.55,0.55),_stone.darkened(0.18 if (row+j)%2 else 0.48))
		4:
			_box(Vector3(x-side*0.06,2.25,z),Vector3(0.04,2.85,4.4),_light)
			for j in range(-7,8):
				_box(Vector3(x-side*0.13,2.25+j*0.193,z),Vector3(0.14,0.16,4.6),_steel)
		5:
			for j in range(7):
				var w := 2.26+0.75*cos(j*PI/3.0)
				_box(Vector3(x-side*0.12,1.0+j*0.41,z),Vector3(0.12,0.33,w),_flag)
		6:
			# Nested rectangles rise in steps, as if a flight of stairs were folded flat.
			for j in range(4):
				var w := 4.28 - 0.79*j
				var h := 2.92 - 0.62*j
				var c := _light if j == room else _stone
				for s in [-1,1]:
					_box(Vector3(x-side*0.089,2.25+s*h/2,z),Vector3(0.08,0.07,w),c)
					_box(Vector3(x-side*0.089,2.25,z+s*w/2),Vector3(0.08,h+0.07,0.07),c)
		7:
			# A broken parabola between two bronze stops.
			for j in range(-10,11):
				var t := j/10.0
				var y := 0.97 + (2.12+0.24*room)*(1.0-t*t)
				_box(Vector3(x-side*0.11,y,z+j*0.20),Vector3(0.12,0.12,0.12),_light)
			for s in [-1,1]:
				_box(Vector3(x-side*0.11,0.78,z+s*1.98),Vector3(0.13,0.14,0.65),_flag)
		8:
			for j in range(7):
				var t := j/6.0
				var y := 2.25+0.62*sin(t*PI*(room+1))
				_box(Vector3(x-side*0.11,y,z+side*(1.9-t*3.8)),Vector3(0.12,1.79,0.30),_flag.darkened(0.87*t))
		9:
			# Offset positive and negative halves of a staircase.
			for j in range(10):
				var t := j/9.0
				var h := 0.21+2.32*t
				var y := 0.58+h/2 if j%2 else 3.92-h/2
				_box(Vector3(x-side*0.11,y,z+side*(t-0.5)*4.24),Vector3(0.13,h,0.36),_light)

func _shutters(x: float, z: float, side: int, chapter: int, room: int) -> void:
	# Match the form of each new roof with a different cut through the daylight.
	match chapter:
		6:
			for j in range(-2,3):
				var h := 2.2+0.69*j*side
				_box(Vector3(x+side*0.24,5.15+h/2,z+j*1.02),Vector3(0.42,h,1.04),_steel)
		7:
			for j in range(-3,4):
				_box(Vector3(x+side*0.31,7.86,z+j*0.79),Vector3(0.57,5.73,0.58),_steel)
		8:
			for j in range(5):
				_box(Vector3(x+side*0.31,5.65+0.94*j,z),Vector3(0.61,0.76,5.65),_steel)
		9:
			var y := 7.12+room*0.65
			_box(Vector3(x+side*0.33,y,z),Vector3(0.58,2.34,5.6),_ink)

func _legend(s: String, p: Vector3, side: int, scale_px: float) -> void:
	var label := Label3D.new()
	label.text = s
	label.position = p
	label.rotation.y = -side * PI / 2.0
	label.font_size = 128
	label.outline_size = 0
	label.pixel_size = scale_px
	label.modulate = _ink
	label.double_sided = false
	add_child(label)

func _roof(chapter: int, room: int) -> void:
	_box(Vector3(0,14.18,0),Vector3(22,0.36,27),_light,GLASS)
	for s in [-1, 1]:
		_box(Vector3(10*s,12.0,0),Vector3(0.45,6,26),_ink)
		_box(Vector3(6.29*s,10.36,0),Vector3(1.85,1.86,26),_stone.darkened(0.52),CONCRETE)
		_box(Vector3(6.29*s,9.39,0),Vector3(0.21,0.1,26),_light)
	for i in range(-3,4):
		_box(Vector3(0,13,i*3.67),Vector3(18,2,0.44),_steel)
	if chapter >= 6:
		_upper_hall(chapter, room)
		return
	var count := 5 + room * 2
	for i in range(count):
		var z := -9.2 + i * 18.4 / (count-1)
		var t := float(i)/(count-1)
		var w := 8.6
		var x := 0.0
		var bottom := 8.15
		match chapter:
			0: w = 3.7 + 4.5*t
			1: x = 1.32 if i%2 else -1.32
			2: bottom += 1.85*sin(t*PI)
			3: w = 7.2 if i%2 else 3.2
			4: bottom += 2.6*t
			5:
				x = cos(2.0*t*PI)*2.1
				w = 5.62
		_box(Vector3(x,(12.6+bottom)/2.0,z),Vector3(w,12.6-bottom,1.47),_stone.darkened(0.49),CONCRETE)
		_box(Vector3(x,bottom-0.04,z),Vector3(w*0.9,0.08,0.16),_light)

func _upper_hall(chapter: int, room: int) -> void:
	match chapter:
		6:
			# A stack of rotating square openings over two light wells.
			for well in [-5.6,5.6]:
				for j in range(5):
					var yaw := (j-2)*(0.12+0.05*room)
					var y := 8.44+j*0.75
					var extent := 3.83-j*0.44
					var centre := Vector3(0,y,well)
					for i in range(4):
						var turn := yaw+i*PI/2
						var p := centre + Vector3(0.41,0,extent).rotated(Vector3.UP,turn)
						_box(p,Vector3(extent*2,0.61,0.82),_stone.darkened(0.34),CONCRETE,turn)
						_box(p-Vector3.UP*0.34,Vector3(extent*1.92,0.045,0.085),_light,METAL,turn)
		7:
			# Paired pistons, with a bright gap between each pair of heavy plates.
			for j in range(5):
				for s in [-1,1]:
					var x := 2.83*float(s)
					var z := -8.7+j*4.35
					var y: float = 9.16+0.72*cos(j*PI*(room+1)*0.5)*s
					_box(Vector3(x,(12.6+y)/2,z), Vector3(1.33,12.6-y,1.33),_ink)
					for i in range(3):
						_box(Vector3(x,y+i*0.56,z), Vector3(3.64,0.38,3.54),_stone.darkened(0.24),CONCRETE)
						_box(Vector3(x,y+i*0.56+0.28,z), Vector3(3.52,0.18,3.43),_light)
					_box(Vector3(x,y-0.21,z),Vector3(1.43,0.04,1.43),_flag)
		8:
			# One stepped profile is repeated in decreasing brightness behind itself.
			for j in range(-3,4):
				var y := 9.02+0.71*sin(j*PI/(2+room))
				for i in range(3):
					var z := j*3.14+i*0.59
					_box(Vector3(0,(12.8+y)/2,z), Vector3(10.47,12.8-y,0.41),_steel,CONCRETE)
					_box(Vector3(0,y-0.046,z), Vector3(9.92,0.086,0.34),_flag.darkened(i*0.38))
		9:
			# Fractured lintels hung at competing angles over the same axial hall.
			for j in range(-4,5):
				var turn := (0.30+0.09*room)*(1 if j%2 else -1)
				var h := 8.22+(j%2+1)*0.79
				var p := Vector3(1.16*sin(j*2.0),h,j*2.33)
				_box(p+Vector3.UP*1.54,Vector3(10.5,3.08,1.04),_ink,METAL,turn)
				_box(p-Vector3.UP*0.061,Vector3(10.35,0.11,0.79),_light,METAL,turn)

func _box(p: Vector3, size: Vector3, color: Color, type: int = METAL, yaw: float = 0.0) -> void:
	var x := Vector3.RIGHT * size.x * 0.5
	var y := Vector3.UP * size.y * 0.5
	var z := Vector3.BACK * size.z * 0.5
	if yaw != 0.0:
		x = x.rotated(Vector3.UP, yaw)
		z = z.rotated(Vector3.UP, yaw)
	var contrast := 0.36 if type == CONCRETE else 0.08
	_mesh.set_uv2(Vector2(type,0))
	for s in [-1,1]:
		_quad(p+x*s,z*s,y,color.darkened(contrast*0.52))
		_quad(p+z*s,x*(-s),y,color)
		_quad(p+y*s,x*s,z,color.darkened(contrast if s<0 else 0.0))

func _quad(p: Vector3, h: Vector3, v: Vector3, color: Color) -> void:
	_mesh.set_color(color)
	var a := p-h-v
	var b := p+h-v
	var c := p+h+v
	var d := p-h+v
	var u := a.x if h.x else a.z
	var w := a.y if v.y else a.z
	var size := Vector2(h.x+h.z,v.y+v.z)*2.0
	var uv := Vector2(u,w)
	if h.x and h.z:
		size = Vector2(h.length(),v.length())*2.0
		uv = Vector2(a.dot(h.normalized()),a.dot(v.normalized()))
	_vertex(a,uv)
	_vertex(b,uv+Vector2(size.x,0))
	_vertex(c,uv+size)
	_vertex(a,uv)
	_vertex(c,uv+size)
	_vertex(d,uv+Vector2(0,size.y))

func _vertex(p: Vector3, uv: Vector2) -> void:
	_mesh.set_uv(uv)
	_mesh.add_vertex(p)
