extends GameTest
## The phone's pause and skip buttons are drawn over the evening's cards and shop, and work
## there. A tap anywhere else on those screens still never reaches an elf.

const BEST_PATH := "user://evening_touch_test_best.cfg"
const SEED := 2468
const PAD := 3

var level: Node
var evening: Evening
var shop: EveningShop
var next_days := 0


func run() -> void:
	await _to_cards()
	await _test_pause("the cards")
	await _to_shop(130)
	await _test_pause("the shop")
	level.free()
	RunState.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))


func _test_pause(where: String) -> void:
	var touch := level.find_children("*", "TouchControls", true, false).front() as TouchControls
	touch._phone = true
	touch.set_process_input(true)
	touch._refresh()
	await wait_frames(2)
	var elf := touch.player_elf()
	var presses := elf.grab_presses
	await _tap(Vector2(root.get_visible_rect().size.x - 40.0, root.get_visible_rect().size.y - 40.0))
	check("a tap beside %s doesn't act an elf" % where, elf.grab_presses == presses)
	var at := touch.button_center(TouchControls.PAUSE)
	await _tap(at)
	check("a tap on pause over %s pauses" % where, paused)
	await _tap(at)
	check("and another goes on, with %s still there" % where, not paused
			and (evening.card_pick().is_showing() or shop.is_showing()))


func _tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = down
		root.push_input(event, true)
		await wait_frames(2)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _pad(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = PAD
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)


func _load() -> void:
	if is_instance_valid(level):
		level.free()
	RunState.reset()
	RunState.forced_place = &""
	RunState.start_new_run(SEED)
	next_days = 0
	level = load_level()
	(level.get_node(^"DayResults") as DayResults).best_path = BEST_PATH
	evening = level.get_node(^"Evening")
	evening.reload_on_next_day = false
	evening.next_day.connect(func() -> void: next_days += 1)
	await wait_frames(3)
	shop = evening.shop()


func _to_results() -> DayResults:
	await _load()
	(level.get_node(^"Day") as Day).end_day(true)
	var results := level.get_node(^"DayResults") as DayResults
	await until(results.is_showing, 5.0)
	await wait_seconds(results.arm_delay + 0.1)
	return results


func _to_cards() -> CardPick:
	(await _to_results())._play_again_now()
	var cards := evening.card_pick()
	await wait_seconds(cards.arm_delay + 0.1)
	return cards


func _to_shop(money: int) -> void:
	var cards := await _to_cards()
	RunState.run_total = money
	cards.press()
	await until(shop.is_showing, cards.picked_time + 0.5)
	await wait_seconds(shop.arm_delay + 0.1)
