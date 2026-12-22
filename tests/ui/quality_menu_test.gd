extends GameTest
## QualityMenu: off the web it stays out of the way; where it's used it starts
## on its default preset, a click on a preset changes the picture's settings
## and the sun's shadows (now and for a sun that comes later) and is remembered,
## and a touch on it doesn't steer the elf.

const MENU_SCENE := "res://ui/quality/quality_menu.tscn"
const CONTROLS_SCENE := "res://ui/touch_controls/touch_controls.tscn"
const SAVE := "user://quality_menu_test.cfg"


func run() -> void:
	DirAccess.remove_absolute(SAVE)
	await wait_frames(2)
	var game_menu := root.get_node_or_null(^"GraphicsMenu") as QualityMenu
	check("the game has the menu", game_menu != null)
	check("off the web it's hidden and changes nothing", game_menu != null and not game_menu.visible
			and game_menu.preset == &"" and root.scaling_3d_scale == 1.0)

	var sun := _add_sun(true)
	var plain := _add_sun(false)
	var menu := _add_menu()
	await wait_frames(3)
	check("starts on the default preset", menu.preset == menu.default_preset, menu.preset)
	_check_applied(menu.default_preset, sun)
	check("starts closed", not menu.is_open())

	await _click(_button(menu, "Graphics"))
	check("the button opens it", menu.is_open())
	await wait_frames(3)
	check("the FPS shows", (menu.find_child("Fps", true, false) as Label).text.ends_with(" FPS"))
	var screen := root.get_visible_rect()
	var panel := menu.find_child("Panel", true, false) as Control
	check("the open menu is on the screen", screen.encloses(panel.get_global_rect()), str(panel.get_global_rect()))

	for id: StringName in [&"low", &"high", &"medium", &"low"]:
		await _click(_button(menu, GraphicsQuality.PRESETS[id].name))
		check("clicking %s picks it" % id, menu.preset == id, menu.preset)
		_check_applied(id, sun)
		check("a sun without shadows never gets them", not plain.shadow_enabled)
	var late := _add_sun(true)
	await wait_frames(2)
	check("a sun that comes later follows the preset", not late.shadow_enabled)

	await _test_touch(menu)

	menu.free()
	menu = _add_menu()
	await wait_frames(2)
	check("the choice is remembered", menu.preset == &"low", menu.preset)
	GraphicsQuality.save_choice(SAVE, &"gone")
	check("an unknown saved preset falls back",
			GraphicsQuality.load_choice(SAVE, &"medium") == &"medium")
	DirAccess.remove_absolute(SAVE)


func _test_touch(menu: QualityMenu) -> void:
	var touch := (load(CONTROLS_SCENE) as PackedScene).instantiate() as TouchControls
	touch.always_show = true
	var hint := Label.new()
	hint.add_to_group(&"key_hints")
	root.add_child(hint)
	var screen := root.get_visible_rect()
	var toggle := _button(menu, "Graphics")
	var panel := menu.find_child("Panel", true, false) as Control
	check("without touch the button is at the bottom", toggle.get_global_rect().position.y > screen.size.y * 0.8
			and panel.get_global_rect().end.y <= toggle.get_global_rect().position.y, str(toggle.get_global_rect()))
	root.add_child(touch)
	await wait_frames(2)
	check("on a phone it's at the top left, opening downwards",
			toggle.get_global_rect().end.y < screen.size.y * 0.15 and toggle.get_global_rect().position.x < 40.0
			and panel.get_global_rect().position.y >= toggle.get_global_rect().end.y
			and screen.encloses(panel.get_global_rect()), "%s, panel %s" % [toggle.get_global_rect(), panel.get_global_rect()])
	check("a phone doesn't show key hints", not hint.visible)
	var on_button := _button(menu, "Low").get_global_rect().get_center()
	check("a touch on the menu doesn't steer", not await _steers(touch, on_button))
	menu.set_open(false)
	await wait_frames(2)
	check("with it closed, a touch there steers", await _steers(touch, on_button))
	touch.free()


## Whether a finger put down at [param at] and dragged moves the joystick.
func _steers(touch: TouchControls, at: Vector2) -> bool:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = down
		root.push_input(event, true)
		if down:
			var drag := InputEventScreenDrag.new()
			drag.position = at + Vector2(touch.joystick_radius, 0.0)
			root.push_input(drag, true)
			await wait_frames(1)
			if touch.joystick_vector() == Vector2.ZERO:
				return false
	return true


func _check_applied(id: StringName, sun: Sun) -> void:
	var want: Dictionary = GraphicsQuality.PRESETS[id]
	check("%s is applied" % id, root.msaa_3d == want.msaa
			and is_equal_approx(root.scaling_3d_scale, want.scale) and sun.shadow_enabled == want.shadows,
			"msaa %d, scale %.2f, shadows %s" % [root.msaa_3d, root.scaling_3d_scale, sun.shadow_enabled])


func _add_menu() -> QualityMenu:
	var menu := (load(MENU_SCENE) as PackedScene).instantiate() as QualityMenu
	menu.show_everywhere = true
	menu.save_path = SAVE
	root.add_child(menu)
	return menu


func _add_sun(shadows: bool) -> Sun:
	var sun := Sun.new()
	sun.shadow_enabled = shadows
	root.add_child(sun)
	return sun


func _button(menu: QualityMenu, text: String) -> Button:
	return menu.find_child(text, true, false) as Button


func _click(button: Button) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = down
		root.push_input(event, true)
		await wait_frames(1)
