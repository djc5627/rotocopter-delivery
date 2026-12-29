extends GameTest
## The evening's shop on the real board (Evening, EveningShop), after Monday's card. The
## cursor starts on the first card if there's money for one, or on Start; a press in the first
## 0.8 s does nothing; buying one ticks it, takes the money once and doesn't start the day;
## one too dear shakes and stays; "Sold out!" with none left. "Tomorrow: lots of ...!" is
## the favourite that then comes, and only Start starts the day. Thursday's trouble pays in
## time to spend, and it fits a phone held sideways. Real input events, never reloading.

const BEST_PATH := "user://evening_shop_test_best.cfg"
const SEED := 2468
const PAD := 3
const SHAPES := [Vector2i(1152, 648), Vector2i(1404, 648), Vector2i(648, 648)]
const THURSDAY := 3

var level: Node
var run_node: Run
var evening: Evening
var shop: EveningShop
var next_days := 0


func run() -> void:
	_delete_best()
	RunState.forced_place = &""
	RunState.start_new_run(SEED)
	await _load()
	await _to_shop(Shop.PRICES[0] + 10)
	await _test_opening()
	await _test_buying()
	await _test_start()
	await _test_broke()
	await _test_sold_out()
	await _test_thursday()
	level.free()
	RunState.reset()
	_delete_best()


func _test_opening() -> void:
	check("two upgrades, with the money over them", shop.offers().size() == 2 and "$90" in shop.title_text(),
			shop.title_text())
	check("the cursor starts on the first", shop.cursor() == 0 and not shop.is_on_start())
	_pad(JOY_BUTTON_A)
	_key(KEY_S)
	await wait_frames(3)
	check("in the first 0.8 s nothing is heard", RunState.upgrades.is_empty() and shop.cursor() == 0)
	for shape: Vector2i in SHAPES:
		root.size = shape
		await wait_frames(3)
		var screen := root.get_visible_rect()
		check("%s: all of it is on screen" % shape, screen.encloses(shop.sheet_rect())
				and screen.encloses(shop.card_rect(0)) and screen.encloses(shop.card_rect(1))
				and screen.encloses(shop.start_rect()), "%s in %s" % [shop.sheet_rect(), screen])
		check("%s: Start is clear of the cards" % shape, not shop.start_rect().intersects(shop.card_rect(0))
				and not shop.card_rect(0).intersects(shop.card_rect(1)))
	root.size = SHAPES[0]
	await wait_seconds(shop.arm_delay)


func _test_buying() -> void:
	var first := shop.offers()[0].id
	_pad(JOY_BUTTON_A)
	await wait_frames(3)
	check("a press buys the card, and the day doesn't start", RunState.upgrades == ([first] as Array[StringName])
			and shop.has_tick(0) and next_days == 0 and shop.is_showing(), str(RunState.upgrades))
	check("for its price", RunState.run_total == 10 and "$10" in shop.title_text(), shop.title_text())
	_key(KEY_ENTER)
	await wait_frames(3)
	check("not twice", RunState.upgrades.size() == 1 and RunState.run_total == 10)
	_key(KEY_D)
	await wait_frames(2)
	check("a push moves to the other card", shop.cursor() == 1, "%d" % shop.cursor())
	_key(KEY_ENTER)
	await wait_frames(2)
	check("one too dear shakes and stays", shop.is_shaking(1) and not shop.has_tick(1)
			and RunState.upgrades.size() == 1 and RunState.run_total == 10)


func _test_start() -> void:
	var said := shop.tomorrow_text()
	check("tomorrow's words and day", said.begins_with("Tomorrow: lots of ") and shop.start_text() == "Start Tuesday",
			"\"%s\", \"%s\"" % [said, shop.start_text()])
	_key(KEY_S)
	await wait_frames(2)
	check("down is Start", shop.is_on_start())
	_key(KEY_W)
	await wait_frames(2)
	check("and up the card it came from", shop.cursor() == 1, "%d" % shop.cursor())
	_pad(JOY_BUTTON_DPAD_DOWN)
	_pad(JOY_BUTTON_A)
	_key(KEY_ENTER)
	await wait_frames(3)
	check("the card not bought is remembered for the next shop", RunState.passed_over.size() == 1
			and not Shop.owns(RunState.passed_over[0]), str(RunState.passed_over))
	check("Start starts the day, once", next_days == 1 and RunState.day_index == 1 and not shop.is_showing(),
			"%d, day %d" % [next_days, RunState.day_index])
	await _load()
	check("tomorrow's favourite is the one that comes", said == "Tomorrow: lots of %s!"
			% run_node.todays_favourite().plural(), run_node.todays_favourite().plural())
	check("and the upgrade is still the run's", RunState.upgrades.size() == 1)


func _test_broke() -> void:
	await _to_shop(0)
	check("with no money the cursor starts on Start", shop.is_on_start() and shop.offers().size() == 2)
	await wait_seconds(shop.arm_delay)
	_tap(shop.card_rect(1).get_center())
	await wait_frames(3)
	check("a tap on a card is a press on it", shop.is_shaking(1) and next_days == 0)
	_tap(shop.start_rect().get_center())
	await wait_frames(3)
	check("a tap on Start starts the day", next_days == 1)


func _test_sold_out() -> void:
	await _load()
	RunState.upgrades.assign(Shop.UPGRADES)
	await _to_shop(1000)
	check("everything owned: sold out", shop.is_sold_out() and shop.offers().is_empty() and shop.is_on_start())
	await wait_seconds(shop.arm_delay)
	_key(KEY_W)
	Input.action_press("p1_grab")
	await wait_frames(3)
	Input.action_release("p1_grab")
	check("and an elf's Grab starts the day", next_days == 1)
	RunState.upgrades.clear()


func _test_thursday() -> void:
	while RunState.day_index < THURSDAY:
		CardDeck.auto_pick()
		RunState.advance()
	await _load()
	# Short of it until the card has paid.
	var before := Shop.PRICES[THURSDAY] - 20
	await _to_shop(before)
	var card := CardDeck.card(RunState.cards[-1])
	check("Thursday's trouble pays in time to spend", card.cash >= 40 and RunState.run_total == before + card.cash
			and shop.cursor() == 0 and shop.start_text() == "Start Friday", "$%d" % RunState.run_total)


## Ends the day, passed, with [param money] in all, and picks the evening's first card.
func _to_shop(money: int) -> void:
	(level.get_node(^"Day") as Day).end_day(true)
	var results := level.get_node(^"DayResults") as DayResults
	await until(results.is_showing, 5.0)
	RunState.run_total = money
	await wait_seconds(results.arm_delay + 0.1)
	results._play_again_now()
	var cards := evening.card_pick()
	await wait_seconds(cards.arm_delay + 0.1)
	cards.press()
	await until(shop.is_showing, cards.picked_time + 0.5)
	check("setup: the shop is up", shop.is_showing() and not cards.is_showing())
	await wait_frames(3)


func _load() -> void:
	if is_instance_valid(level):
		level.free()
	next_days = 0
	level = load_level()
	run_node = level.get_node(^"Run")
	(level.get_node(^"DayResults") as DayResults).best_path = BEST_PATH
	evening = level.get_node(^"Evening")
	evening.reload_on_next_day = false
	evening.next_day.connect(func() -> void: next_days += 1)
	await wait_frames(3)
	shop = evening.shop()


func _tap(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		root.push_input(click)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = PAD
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)


func _delete_best() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))
