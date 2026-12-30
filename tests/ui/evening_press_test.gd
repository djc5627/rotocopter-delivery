extends GameTest
## One press on an evening screen counts once, whatever the other player does in the same
## moment, and a button pressed in the pause menu and still held doesn't press the screen
## under it.
##
## And from when the results appear, elves stand still (Elf.controls_off): they don't walk,
## lift or seal, outline nothing, and what they were doing stops, while their presses still
## close the results, pick a card and start the next day, which is reloaded for real and
## frees them. So does an elf that joins later. What stops is tried in a small world.

const BEST_PATH := "user://evening_press_test_best.cfg"
const SEED := 2468
const PAD := 3
const ELF_SCENE := "res://entities/elf/elf.tscn"
const LAMP := "res://data/items/lamp.tres"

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
	check("for one price", RunState.run_total == 200 - Shop.price(), "$%d" % RunState.run_total)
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

	await _stand_still()
	await _lost_day()
	level.free()
	await _all_stops()
	PlayerJoin.forget_all()
	RunState.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))


## A whole evening with elf 2 at a box and elf 1 walking as the results come.
func _stand_still() -> void:
	await _load()
	var day := level.get_node(^"Day") as Day
	var results := level.get_node(^"DayResults") as DayResults
	var walker := level.get_node(^"Elf1") as Elf
	var elf := level.get_node(^"Elf2") as Elf
	day.results_delay = 0.5
	results.arm_delay = 100.0
	var box := _box_before(elf)
	(box.get_parent() as ItemSlots).seal_time = 20.0
	day.end_day(true)
	var from := walker.global_position
	_key(KEY_S, true)
	elf.touch_use = true
	await wait_seconds(0.4)
	check("before the results an elf still walks", not results.is_showing()
			and flat(walker.global_position - from).length() > 0.5, "%.2f m" % flat(walker.global_position - from).length())
	check("and seals, with an outline", box.seal_progress() > 0.0 and elf.outline().targets().has(box))
	await until(results.is_showing, 1.0)
	from = walker.global_position
	var sealed := box.seal_progress()
	await wait_seconds(0.5)
	var coasted := flat(walker.global_position - from).length()
	check("the results stop it walking, but not dead", walker.velocity.length() < 0.01 and coasted > 0.01
			and coasted < 0.3 and walker.move_input().length() > 0.9, "%.2f m" % coasted)
	check("and stop the sealing", elf.use_held() and is_equal_approx(box.seal_progress(), sealed),
			"%.3f then %.3f" % [sealed, box.seal_progress()])
	_key(KEY_S, false)
	elf.touch_use = false
	await wait_frames(3)
	elf.touch_use = true
	await wait_seconds(0.2)
	elf.touch_use = false
	await wait_frames(3)
	check("a new press doesn't seal either", elf.use_target() == box and is_equal_approx(box.seal_progress(), sealed))
	check("nothing in reach is outlined", elf.grab_target() == box and elf.outline().targets().is_empty()
			and elf.shown_grab_target() == null and elf.shown_use_target() == null)

	# Its presses still work the screens.
	results.arm_delay = 0.0
	await _grab(elf)
	var cards := evening.card_pick()
	check("its Grab still closes the results", cards.is_showing() and not elf.is_carrying())
	from = elf.global_position
	elf.touch_move = Vector2.DOWN
	# Not armed yet, so the press of the elf that joins picks nothing.
	cards.arm_delay = 100.0
	await wait_seconds(0.4)
	check("behind the cards it doesn't walk", flat(elf.global_position - from).length() < 0.05,
			"%.2f m" % flat(elf.global_position - from).length())
	elf.touch_move = Vector2.ZERO
	await _joins(walker)
	cards.arm_delay = 0.0
	var had := RunState.cards.size()
	var presses := elf.grab_presses
	await _grab(elf)
	check("its Grab picks a card, and doesn't lift the box beside it", RunState.cards.size() == had + 1
			and elf.grab_presses == presses + 1 and elf.grab_target() == box and not elf.is_carrying())

	# Start, with no money for anything, reloads the board.
	RunState.run_total = 0
	await until(shop.is_showing, cards.picked_time + 0.5)
	await wait_seconds(shop.arm_delay + 0.1)
	evening.reload_on_next_day = true
	current_scene = level
	var old := level.get_instance_id()
	await _grab(elf)
	await wait_frames(5)
	level = current_scene
	check("its Grab starts the next day", level != null and level.get_instance_id() != old and RunState.day_index == 1)
	if level == null:
		return
	elf = level.get_node(^"Elf2") as Elf
	from = elf.global_position
	elf.touch_move = Vector2.DOWN
	await wait_seconds(0.4)
	elf.touch_move = Vector2.ZERO
	check("the next morning it walks", flat(elf.global_position - from).length() > 0.5,
			"%.2f m" % flat(elf.global_position - from).length())
	box = _box_before(elf)
	await wait_frames(2)
	await _grab(elf)
	check("and lifts a pile", elf.is_carrying() and elf.carried_package().is_item() and not is_instance_valid(box))


## An elf added during the evening with Grab already down, and [param free] being given a
## controller.
func _joins(free: Elf) -> void:
	var late := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	late.player_index = 2
	late.position = (level.get_node(^"Elf2") as Elf).global_position + Vector3(0, 0, 1.5)
	var box := make_pile([load(LAMP) as DeliveryItem], late.position + Vector3(0, 0, -0.6), level)
	late.touch_grab = true
	late.touch_move = Vector2.DOWN
	level.add_child(late)
	var from := late.global_position
	await wait_seconds(0.3)
	check("an elf that joins stands still too", flat(late.global_position - from).length() < 0.05
			and late.grab_presses == 1 and late.grab_target() != null and not late.is_carrying())
	late.free()
	# Freed with the elf if it did lift it.
	if is_instance_valid(box):
		box.free()
	from = free.global_position
	_pad(JOY_BUTTON_Y, true)
	await wait_frames(2)
	_pad(JOY_BUTTON_Y, false)
	_stick(1.0)
	await wait_seconds(0.3)
	check("so does one given a controller", free.joypad_id == PAD and free.move_input().length() > 0.9
			and flat(free.global_position - from).length() < 0.05)
	_stick(0.0)
	await wait_frames(2)


func _lost_day() -> void:
	if is_instance_valid(level):
		level.free()
	await _load()
	var day := level.get_node(^"Day") as Day
	day.results_delay = 0.1
	day.end_day()
	var results := level.get_node(^"DayResults") as DayResults
	await until(results.is_showing, 1.0)
	var elf := level.get_node(^"Elf2") as Elf
	var from := elf.global_position
	elf.touch_move = Vector2.DOWN
	await wait_seconds(0.3)
	check("on a lost day they stand still too", not day.passed() and flat(elf.global_position - from).length() < 0.05)


## Each hold there is, and a hop, ends as the controls go off.
func _all_stops() -> void:
	var world := make_world()
	var elf := add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	await wait_frames(3)

	var tree := add_scene("res://world/props/tree/choppable_tree.tscn", Vector3(0, 0, -1.1), world) as ChoppableTree
	await wait_frames(2)
	elf.touch_use = true
	await wait_frames(3)
	elf.controls_off = true
	var hits := tree.hits()
	var at := elf.global_position
	await wait_seconds(elf.chop().dial_time() * 1.5)
	check("a hold at a tree stops", hits == 1 and tree.hits() == hits, "%d then %d hits" % [hits, tree.hits()])
	check("and so does its hop", flat(elf.global_position - at).length() < 0.01,
			"%.2f m" % flat(elf.global_position - at).length())
	tree.free()
	await _free_again(elf)

	var spot := add_scene("res://world/props/fishing_spot/fishing_spot.tscn", Vector3(0, 0, -1), world) as FishingSpot
	await wait_frames(2)
	elf.touch_use = true
	await wait_seconds(0.5)
	var hauled := elf.gather().hauling_spot() == spot
	elf.controls_off = true
	await wait_frames(2)
	check("hauling the net stops", hauled and elf.gather().hauling_spot() == null)
	spot.free()
	await _free_again(elf)

	var home := (load("res://world/neighbourhood/home.tscn") as PackedScene).instantiate() as Home
	home.has_yard = true
	home.yard_depth = 4.0
	home.position = Vector3(0, 0, -12)
	world.add_child(home)
	var customer := (load("res://entities/characters/character.tscn") as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	home.customer = customer
	var package := (load("res://entities/package/package.tscn") as PackedScene).instantiate() as Package
	elf._pick_up(package)
	elf.global_position = flat(home.get_mailbox().global_position) + Vector3(0, 0, 0.9)
	elf.rotation.y = 0.0
	await wait_frames(3)
	elf.touch_grab = true
	await wait_seconds(elf.mailbox_hold_time * 0.5)
	var posting := elf.hand_over_progress()
	elf.controls_off = true
	await wait_seconds(elf.mailbox_hold_time)
	check("a hold at a mailbox stops, and it keeps the package", posting > 0.3 and elf.hand_over_progress() == 0.0
			and elf.is_carrying(), "%.2f" % posting)

	# Knocked out behind the screens, it still gets up.
	elf.touch_grab = false
	elf.hearts().lie_time = 0.1
	elf.hearts().respawn_time = 0.3
	elf.hearts().hit(elf.hearts().max_hearts, Vector3.BACK)
	var out := elf.hearts().is_knocked_out()
	await wait_seconds(0.5)
	check("a knocked-out elf still gets up", out and not elf.hearts().is_knocked_out())
	world.free()


func _free_again(elf: Elf) -> void:
	elf.touch_use = false
	elf.controls_off = false
	elf.global_position = Vector3.ZERO
	elf.rotation.y = 0.0
	await wait_seconds(elf.whack_cooldown)


## A pile of one lamp, in front of [param elf].
func _box_before(elf: Elf) -> Package:
	return make_pile([load(LAMP) as DeliveryItem],
			elf.global_position - flat(elf.global_basis.z) * 0.6, level)


## A short press of [param elf]'s Grab.
func _grab(elf: Elf) -> void:
	elf.touch_grab = true
	await wait_frames(3)
	# Its press may have reloaded the board.
	if is_instance_valid(elf):
		elf.touch_grab = false
	await wait_frames(3)


func _stick(down: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = PAD
	event.axis = JOY_AXIS_LEFT_Y
	event.axis_value = down
	Input.parse_input_event(event)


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
