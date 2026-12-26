extends GameTest
## Holding the d-pad on the evening's cards or shop only moves the cursor. The same buttons
## held for a second restart the run on the board (LayoutLoader), which must not happen here.

const BEST_PATH := "user://evening_dpad_test_best.cfg"
const SEED := 2468
const PAD := 3

var level: Node
var evening: Evening
var shop: EveningShop
var next_days := 0


func run() -> void:
	await _to_cards()
	await _hold("the cards")
	await _to_shop(130)
	await _hold("the shop")
	# Held on as the shop closes: it has to be let go first.
	_pad(JOY_BUTTON_DPAD_RIGHT, true)
	await wait_frames(3)
	shop.visible = false
	await wait_seconds(1.5)
	check("held on after the shop closes: nothing either", RunState.run_total == 130)
	_pad(JOY_BUTTON_DPAD_RIGHT, false)
	level.free()
	RunState.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))


func _hold(where: String) -> void:
	var loader := level.get_node(^"LayoutLoader") as LayoutLoader
	loader.reload_on_switch = false
	var run_seed := RunState.run_seed
	var records := RunState.records.size()
	for button: JoyButton in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT]:
		_pad(button, true)
		await wait_seconds(loader.switch_hold + 0.3)
		_pad(button, false)
		await wait_frames(3)
	check("a long push on %s doesn't restart the run" % where, RunState.run_seed == run_seed
			and RunState.records.size() == records, "%d records" % RunState.records.size())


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
