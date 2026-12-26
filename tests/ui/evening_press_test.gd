extends GameTest
## One press on an evening screen counts once, whatever the other player does in the same
## moment, and a button pressed in the pause menu and still held doesn't press the screen
## under it.

const BEST_PATH := "user://evening_press_test_best.cfg"
const SEED := 2468
const PAD := 3

var level: Node
var evening: Evening
var shop: EveningShop
var next_days := 0


func run() -> void:
	# One player buys as the other moves the cursor.
	await _to_shop(200)
	_key(KEY_SPACE, true)
	_pad(JOY_BUTTON_DPAD_RIGHT, true)
	await wait_frames(4)
	_key(KEY_SPACE, false)
	_pad(JOY_BUTTON_DPAD_RIGHT, false)
	await wait_frames(3)
	check("one press buys one upgrade", RunState.upgrades.size() == 1, str(RunState.upgrades))
	check("for one price", RunState.run_total == 140, "$%d" % RunState.run_total)
	await _to_shop(200)
	_key(KEY_SPACE, true)
	_pad(JOY_BUTTON_DPAD_DOWN, true)
	await wait_frames(4)
	_key(KEY_SPACE, false)
	_pad(JOY_BUTTON_DPAD_DOWN, false)
	await wait_frames(3)
	check("a press that buys doesn't start the day too", next_days == 0 and RunState.upgrades.size() == 1)
	_key(KEY_SPACE, true)
	await wait_frames(3)
	_key(KEY_SPACE, false)
	await wait_frames(3)
	check("the next press does", next_days == 1)

	# Held on from the pause menu.
	var results := await _to_results()
	await _hold_through_pause()
	check("a press held since the pause doesn't close the results", results.is_showing())
	_key(KEY_SPACE, false)
	var cards := await _to_cards()
	var had := RunState.cards.size()
	await _hold_through_pause()
	check("nor pick a card", RunState.cards.size() == had and cards.is_showing())
	_key(KEY_SPACE, false)
	await _to_shop(200)
	await _hold_through_pause()
	check("nor buy anything", RunState.upgrades.is_empty() and shop.is_showing(), str(RunState.upgrades))
	_key(KEY_SPACE, false)
	level.free()
	RunState.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))


func _hold_through_pause() -> void:
	var menu := level.get_node(^"PauseMenu") as PauseMenu
	menu.set_paused(true)
	await wait_frames(3)
	_key(KEY_SPACE, true)
	await wait_frames(3)
	menu.set_paused(false)
	await wait_frames(6)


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
