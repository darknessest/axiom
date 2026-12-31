extends CanvasLayer

## Landscape HUD. Controls are drawn in logical units inside the device safe area.
## The reticle stays on the camera axis even with an asymmetric safe area.
signal action(id: String)

const Glyphs = preload("res://game/glyphs.gd")
var can_use := false
var carrying := false
var throw_ready:=false
var cue := ""
var gauge_slot := -1
var rebound := false
var fraction := 0.0
var budget := 1
var hint := ""
var laws: Array = ["", "", ""]
var active: Array = [false, false, false]
var selected := 0
var touch := OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
var sensitivity := 1.0
var enabled := true:
	set(value):
		if enabled != value:
			enabled = value
			visible = value
			_clear_input()
			_ink.queue_redraw()

const WHITE := Color("fbfaf5")
const SIGNAL := Color("ff5137")
const PANEL := Color("101316b8")
const LINE := Color("ffffff68")
const KEYS := {
	KEY_E: "use", KEY_SPACE: "jump", KEY_F: "apply", KEY_H: "hint",
	KEY_R: "restart", KEY_ESCAPE: "pause", KEY_1: "slot0",
	KEY_2: "slot1", KEY_3: "slot2",
}
const PAD := {
	JOY_BUTTON_A: "jump", JOY_BUTTON_X: "use", JOY_BUTTON_Y: "hint",
	JOY_BUTTON_DPAD_DOWN: "restart", JOY_BUTTON_START: "pause",
}
const STICK_RANGE := 49.0
const DEADZONE := 0.18
const SLOT := 76.0

var _ink := Control.new()
var _font: Font
var _bounds := Vector2(960, 438)
var _center := Vector2.ZERO
var _move_id := -1
var _look_id := -1
var _drag := Vector2.ZERO
var _stick := Vector2.ZERO
var _accum := Vector2.ZERO
var _held := {}
var _pad := -1
var _using_pad := false
var _trigger := false
var _cached_state: Array
var _cached_laws: Array
var _cached_active: Array

func _ready() -> void:
	layer = 5
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ink)
	_font = ThemeDB.fallback_font.duplicate()
	if _font is FontFile:
		_font.oversampling = 2.5
	_ink.draw.connect(_draw_hud)
	get_viewport().size_changed.connect(_layout)
	Input.joy_connection_changed.connect(_controller_changed)
	_controller_changed(0, false)
	_layout()

func _layout() -> void:
	var area := get_viewport().get_visible_rect()
	var safe := area
	if OS.has_feature("mobile"):
		var pixels := Rect2(DisplayServer.get_display_safe_area())
		if pixels.has_area():
			var inner := area.intersection(get_viewport().get_screen_transform().affine_inverse() * pixels)
			if inner.has_area():
				safe = inner
	var unit := minf(safe.size.x / 960.0, safe.size.y / 438.0)
	if unit <= 0.0:
		return
	offset = safe.position
	scale = Vector2.ONE * unit
	_bounds = safe.size / unit
	_center = (area.get_center() - offset) / unit
	_clear_input()
	_ink.queue_redraw()

func _controller_changed(_device: int, _connected: bool) -> void:
	var ids := Input.get_connected_joypads()
	_pad = -1 if ids.is_empty() else ids[0]
	_trigger = false
	if _pad == -1 and _using_pad:
		_using_pad = false
		touch = OS.has_feature("mobile")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_input()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready():
		_layout()

func _clear_input() -> void:
	_move_id = -1
	_look_id = -1
	_held.clear()
	_stick = Vector2.ZERO
	_accum = Vector2.ZERO
	_trigger = false
	_ink.queue_redraw()

func _process(_delta: float) -> void:
	if not enabled:
		return
	# Compare the three-element arrays by value, so in-place mutations work too.
	var meter := roundi(fraction*80) if rebound or gauge_slot!=-1 else 0
	var state := [can_use, carrying, throw_ready, cue, hint, selected, touch, gauge_slot, rebound, meter, budget]
	if state != _cached_state or laws != _cached_laws or active != _cached_active:
		_cached_state = state
		_cached_laws = laws.duplicate()
		_cached_active = active.duplicate()
		_ink.queue_redraw()

func _axis(x: JoyAxis, y: JoyAxis) -> Vector2:
	if _pad < 0:
		return Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(_pad, x), Input.get_joy_axis(_pad, y))
	var length := v.length()
	if length <= DEADZONE:
		return Vector2.ZERO
	return v.normalized() * minf((length - DEADZONE) / (1.0 - DEADZONE), 1.0)

func movement() -> Vector2:
	if not enabled:
		return Vector2.ZERO
	var keys := Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	)
	return (_stick + keys + _axis(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)).limit_length()

func look_delta(delta: float) -> Vector2:
	if not enabled:
		return Vector2.ZERO
	var right := _axis(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	var change := _accum + right * right.length() * Vector2(3.35, 2.45) * delta
	_accum = Vector2.ZERO
	return change * sensitivity

func jump_held() -> bool:
	return enabled and (Input.is_physical_key_pressed(KEY_SPACE) or _held.values().has("jump")
		or (_pad >= 0 and Input.is_joy_button_pressed(_pad, JOY_BUTTON_A)))

func _cycle(step: int) -> void:
	for i in range(1, 4):
		var slot := posmod(selected + i * step, 3)
		if laws[slot] != "":
			action.emit("slot%d" % slot)
			return

func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		_using_pad = false
		touch = true
		_finger(event)
	elif event is InputEventScreenDrag:
		if event.index == _move_id:
			_stick = ((_local(event.position) - _drag) / STICK_RANGE).limit_length()
			_ink.queue_redraw()
		elif event.index == _look_id:
			_accum += event.relative * (0.005 / scale.x)
	elif event is InputEventJoypadMotion or event is InputEventJoypadButton:
		if event is InputEventJoypadMotion and absf(event.axis_value) < DEADZONE and not _trigger:
			return
		_using_pad = true
		touch = false
		_pad = event.device
		if event is InputEventJoypadMotion and event.axis == JOY_AXIS_TRIGGER_RIGHT:
			if event.axis_value >= 0.55 and not _trigger:
				_trigger = true
				action.emit("apply")
			elif event.axis_value < 0.35:
				_trigger = false
		elif event is InputEventJoypadButton and event.pressed:
			if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
				_cycle(-1)
			elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
				_cycle(1)
			elif PAD.has(event.button_index):
				action.emit(PAD[event.button_index])
	elif event is InputEventKey and event.pressed and not event.echo:
		_using_pad = false
		var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if KEYS.has(code):
			action.emit(KEYS[code])
	elif event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_accum += event.screen_relative * 0.0024
		elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_using_pad = false
			match event.button_index:
				MOUSE_BUTTON_LEFT: action.emit("use")
				MOUSE_BUTTON_RIGHT: action.emit("apply")
				MOUSE_BUTTON_WHEEL_UP: _cycle(-1)
				MOUSE_BUTTON_WHEEL_DOWN: _cycle(1)

func _local(point: Vector2) -> Vector2:
	return (point - offset) / scale

func _joystick() -> Vector2:
	return Vector2(105, _bounds.y - 100)

func _button(id: String) -> Vector2:
	match id:
		"pause": return Vector2(_bounds.x - 39, 39)
		"restart": return Vector2(_bounds.x - 97, 39)
		"hint": return Vector2(_bounds.x - 155, 39)
		"apply": return _bounds - Vector2(85, 88)
		"jump": return _bounds - Vector2(62, 187)
		"use": return _bounds - Vector2(181, 65)
	return Vector2.ZERO

func _slot_rect(i: int) -> Rect2:
	# Leave the hinge clear on wide foldable screens. Hidden laws take no space.
	var count := 3 - laws.count("")
	var column := 0
	for j in i:
		if not laws[j].is_empty(): column += 1
	var x := _bounds.x*0.5 + SLOT*(column - (count-1)*0.5)
	if _bounds.x/_bounds.y < 1.65 and count%2 == 1: x -= SLOT*0.5
	return Rect2(x-32, _bounds.y-85, 64, 64)

func _finger(event: InputEventScreenTouch) -> void:
	var p := _local(event.position)
	if not event.pressed or event.canceled:
		if event.index == _move_id:
			_move_id = -1
			_stick = Vector2.ZERO
		if event.index == _look_id:
			_look_id = -1
		_held.erase(event.index)
		_ink.queue_redraw()
		return
	for id in ["apply", "jump", "use", "pause", "hint", "restart"]:
		if id == "use" and not can_use: continue
		var radius := 30 if id in ["pause", "hint", "restart"] else (53 if id == "apply" else 44)
		if p.distance_to(_button(id)) <= radius:
			_held[event.index] = id
			_ink.queue_redraw()
			action.emit(id)
			return
	for i in 3:
		if _slot_rect(i).grow(4).has_point(p) and laws[i] != "":
			action.emit("slot%d" % i)
			return
	if p.x < _bounds.x * 0.4 and p.y > _bounds.y * 0.3 and _move_id == -1:
		_move_id = event.index
		_drag = p.clamp(Vector2(58, 95), Vector2(_bounds.x * 0.4, _bounds.y - 58))
		_stick = ((p - _drag) / STICK_RANGE).limit_length()
		_ink.queue_redraw()
	elif _look_id == -1:
		_look_id = event.index

func _ring(p: Vector2, radius: float, color: Color, width := 1.3, a := 0.0, b := TAU) -> void:
	_ink.draw_arc(p, radius, a, b, 48, color, width, true)

func _line(a: Vector2, b: Vector2, color: Color, width := 1.6) -> void:
	_ink.draw_line(a, b, color, width, true)

func _disc(p:Vector2, radius:float, color:Color) -> void:
	_ink.draw_circle(p,radius,color,true,-1,true)

func _draw_slots() -> void:
	var count := 3 - laws.count("")
	var first := _slot_rect(0).get_center()
	var middle := first + Vector2.RIGHT * (count-1)*SLOT*0.5
	for i in 3:
		if laws[i].is_empty(): continue
		var p := _slot_rect(i).get_center()
		var tint:Color = Glyphs.COLORS[i]
		var focus := i == selected
		var fg := Color("11161e") if active[i] else tint
		var radius := 27.0 if focus else 24.0
		_disc(p,radius+1,Color("080e17ab"))
		_disc(p,radius,tint if active[i] else PANEL)
		_ring(p,radius,tint if focus else Color(tint,0.57),1.6)
		Glyphs.draw(_ink,laws[i],p,fg,15.0)
		if focus:
			_ring(p,31,WHITE,2,-PI*0.83,-PI*0.17)
			_ring(p,31,WHITE,2,PI*0.17,PI*0.83)
		var pin := p + Vector2(-0.77,-0.77)*radius
		_disc(pin,10,Color("0e131bf2"))
		Glyphs.draw(_ink,Glyphs.SCOPES[i],pin,tint,8.5)
		if gauge_slot==i and fraction>0.0:
			_ring(p,35,Color("091117b0"),4)
			_ring(p,35,WHITE if fraction>=0.98 else tint,3,-PI*0.5,-PI*0.5+TAU*fraction)
	if count>1:
		# Each socket represents one simultaneous law.
		for i in budget:
			var p := middle + Vector2(13*(i-(budget-1)*0.5),-45)
			_disc(p,5,Color("090d15b3"))
			_ring(p,3.3,SIGNAL if cue=="blocked" else WHITE,1.3)
			if i<active.count(true): _disc(p,3,WHITE)
	if cue!="":
		var p:=middle+Vector2.UP*74
		_disc(p,17,PANEL)
		Glyphs.draw(_ink,cue,p,SIGNAL if cue=="blocked" else WHITE,12)

func _draw_touch() -> void:
	var stick := _joystick() if _move_id == -1 else _drag
	_disc(stick,62,Color("0a0c0f35"))
	for i in 4:
		var a := i*PI/2
		_ring(stick,62,LINE,1.3,a+0.07,a+PI/2-0.07)
	var knob := stick + _stick*STICK_RANGE
	_disc(knob,22,Color("ffffff3d"))
	_ring(knob,22,WHITE)
	for id in ["apply","use","jump","pause","hint","restart"]:
		if id=="use" and not can_use: continue
		var p := _button(id)
		var small:bool = id in ["pause","hint","restart"]
		var radius := 20.0 if small else (43.0 if id=="apply" else 33.0)
		var tint:Color = WHITE
		if id=="apply": tint=Glyphs.COLORS[selected]
		if id=="use": tint=Glyphs.COLORS[1]
		var filled:bool = id in _held.values() or (id=="apply" and active[selected]) or (id=="use" and carrying)
		_disc(p,radius,tint if filled else (Color("10131699") if small else PANEL))
		if not small: _ring(p,radius,tint,2.4 if id=="apply" else 1.3)
		Glyphs.draw(_ink,"Impulse" if id=="use" and throw_ready else id,p,Color("101316") if filled else tint,12 if small else (19 if id=="apply" else 16))

func _draw_hud() -> void:
	# No automatic text layer. Only explicit help temporarily opens a written tip.
	if not hint.is_empty():
		var length:=minf(_font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+4,470)
		var lines:=_font.get_multiline_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,length,17)
		_ink.draw_rect(Rect2(24,22,length+32,lines.y+26),Color("0e1219ed"))
		_ink.draw_multiline_string(_font,Vector2(40,52),hint,HORIZONTAL_ALIGNMENT_LEFT,length,17,-1,WHITE)
	_disc(_center,3.0,Color("080c1280"))
	_disc(_center,1.8,WHITE)
	if can_use:
		_ring(_center,7.0,Glyphs.COLORS[1],1.7)
		if not touch: Glyphs.draw(_ink,"use",_center+Vector2.DOWN*28,Glyphs.COLORS[1],11)
	if rebound:
		# Project the physical capture band onto a tiny rail beside the reticle.
		var top:=_center+Vector2(32,-37)
		_line(top,top+Vector2(0,74),PANEL,5)
		_line(top+Vector2(0,74*(1-5.7/7)),top+Vector2(0,74*(1-4.5/7)),SIGNAL,5)
		_disc(top+Vector2(0,74*(1-fraction)),4,WHITE)
	_draw_slots()
	if touch: _draw_touch()
