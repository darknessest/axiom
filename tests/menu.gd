extends SceneTree
# Drive the actual viewport input path, including compact-phone layout and touch release.
const Menu := preload("res://game/menu.gd")
const Catalog := preload("res://game/catalog.gd")

var menu := Menu.new()
var view := SubViewport.new()
var emitted: Array[String] = []
var titles := []
var failures := 0

func _initialize() -> void:
	call_deferred("_test")

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _actions(expected: Array) -> void:
	_check(emitted == expected, "Expected %s, got %s" % [expected, emitted])
	emitted.clear()

func _target(id: String) -> Vector2:
	var index := menu._buttons.find(id)
	_check(index >= 0, "Missing control " + id)
	if index < 0:
		return Vector2.ZERO
	return menu.offset + menu._targets[index].get_center() * menu.scale

func _layout() -> void:
	var screen := view.get_visible_rect()
	for i in menu._targets.size():
		var rect := Rect2(menu.offset + menu._targets[i].position * menu.scale, menu._targets[i].size * menu.scale)
		_check(screen.encloses(rect), menu._buttons[i] + " outside viewport " + str(view.size))
		for j in i:
			_check(not menu._targets[i].intersects(menu._targets[j]), "Overlapping controls")

func _finger(p: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = p
	event.pressed = down
	view.push_input(event, true)

func _tap(id: String) -> void:
	var center := _target(id)
	_finger(center, true)
	_finger(center, false)

func _mouse(button: MouseButton, point := Vector2.ZERO) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = point
		event.pressed = down
		view.push_input(event, true)

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	view.push_input(event, true)

func _pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	view.push_input(event, true)

func _test() -> void:
	for row in Catalog.ROOMS:
		titles.append(row[0])
	var last := titles.size() - 1
	_check(titles.size() == 2 * Menu.PAGE_SIZE, "Missing chamber rows")
	view.size = Vector2i(667, 375)
	root.add_child(view)
	view.add_child(menu)
	menu.completed = [1, last]
	menu.action.connect(func(id: String): emitted.append(id))
	for size in [Vector2i(667, 375), Vector2i(1280, 720), Vector2i(844, 390), Vector2i(2670, 1878)]:
		view.size = size
		await process_frame
		menu.show_menu("start", 0, 0, titles, true)
		_layout()
		_tap("levels")
		_layout()
		_check(menu._buttons.has("level14") and not menu._buttons.has("level15"), "Page one")
		_tap("next_page")
		_layout()
		_tap("level%d" % last)
		_actions(["level%d" % last])
		_tap("prev_page")
		var p := _target("level2")
		_finger(p, true)
		_finger(p - Vector2(150, 3) * menu.scale, false)
		_check(menu._buttons.has("level15"), "Swipe did not advance")
		_actions([])
		await process_frame
		_tap("back")
		_tap("controls")
		_check(menu._device == Menu.Device.TOUCH, "Touch guide")
		await process_frame
		_layout()
		_tap("faster")
		_check(is_equal_approx(menu.sensitivity, 1.1), "Touch sensitivity increase")
		_tap("slower")
		_actions(["sensitivity", "sensitivity"])
		_tap("back")
		_tap("music")
		_tap("play")
		_actions(["music", "play"])

	menu.show_menu("pause", last, 0, titles, true)
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_A)
	_check(menu._buttons[menu._focus] == "level%d" % last, "Focus current chamber on second page")
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	_pad(JOY_BUTTON_DPAD_LEFT)
	_pad(JOY_BUTTON_A)
	_actions(["level%d" % (last - 16)])
	_pad(JOY_BUTTON_RIGHT_SHOULDER)
	_pad(JOY_BUTTON_DPAD_RIGHT)
	_pad(JOY_BUTTON_A)
	_actions(["level%d" % last])
	_pad(JOY_BUTTON_B)
	_pad(JOY_BUTTON_B)
	_actions(["play"])

	menu.show_menu("start", 0, 0, titles, true)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_key(KEY_PAGEDOWN)
	_key(KEY_DOWN)
	_key(KEY_UP)
	_key(KEY_ENTER)
	_actions(["level15"])
	_key(KEY_PAGEUP)
	_mouse(MOUSE_BUTTON_WHEEL_DOWN)
	_mouse(MOUSE_BUTTON_LEFT, _target("level16"))
	_actions(["level16"])
	_mouse(MOUSE_BUTTON_WHEEL_UP)
	_mouse(MOUSE_BUTTON_LEFT, _target("level2"))
	_actions(["level2"])
	_key(KEY_ESCAPE)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_key(KEY_MINUS)
	_check(menu._device == Menu.Device.KEYS, "Keyboard guide")
	_check(is_equal_approx(menu.sensitivity, 0.9), "Keyboard sensitivity change")
	_pad(JOY_BUTTON_RIGHT_SHOULDER)
	_check(menu._device == Menu.Device.PAD, "Controller guide")
	_actions(["sensitivity", "sensitivity"])
	menu.sensitivity = Menu.SENSITIVITY_MAX
	_key(KEY_PLUS)
	menu.sensitivity = Menu.SENSITIVITY_MIN
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	_actions([])

	menu.show_menu("clear", 1, 0, titles, true)
	await process_frame
	_key(KEY_ENTER)
	menu.show_menu("end", last, 0, titles, true)
	await process_frame
	_pad(JOY_BUTTON_A)
	_tap("restart")
	_actions(["next", "level0", "restart"])
	print("Menu input failures: ", failures)
	quit(1 if failures else 0)
