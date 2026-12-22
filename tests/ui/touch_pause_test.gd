extends GameTest
## The phone's pause button on the board: just left of the skip button, a tap
## pauses the game and another resumes it, without acting the elf, and the
## pause screen says how to resume by touch. Start / Esc still say their own.


func run() -> void:
	var level := load_level()
	disable_pests()
	var touch := level.find_children("*", "TouchControls", true, false).front() as TouchControls
	var menu := level.get_node(^"PauseMenu") as PauseMenu
	await wait_frames(3)
	check("no pause button off a phone", not touch.is_button_shown(TouchControls.PAUSE))
	# As on a phone: off the web it ignores touches unless forced on.
	touch._phone = true
	touch.set_process_input(true)
	touch._refresh()
	await wait_frames(2)
	var at := touch.button_center(TouchControls.PAUSE)
	var gap := touch.skip_button_center() - at
	check("it's just left of the skip button", touch.is_button_shown(TouchControls.PAUSE)
			and touch.is_skip_button_shown() and is_zero_approx(gap.y)
			and gap.x > touch.skip_radius * 2.0 and gap.x < touch.skip_radius * 4.0, str(gap))

	var elf := touch.player_elf()
	var presses := elf.grab_presses
	await _tap(at)
	check("a tap pauses", paused and menu.is_paused())
	var hint := menu.find_child("Hint", true, false) as Label
	check("the hint is for touch", hint.text.begins_with("Tap"), hint.text)
	await _tap(at)
	check("another resumes", not paused and not menu.is_paused())
	await wait_frames(3)
	check("neither acts the elf", elf.grab_presses == presses, "%d presses" % (elf.grab_presses - presses))
	menu.toggle()
	check("a pause from the keyboard has its own hint", hint.text == PauseMenu.HINT, hint.text)
	menu.toggle()


func _tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = down
		root.push_input(event, true)
		await wait_frames(2)
