extends GameTest
## The evening on the real board (Evening, CardPick). After Monday's results come its two
## cards: a press in the first 0.8 s does nothing, the shared cursor moves by any stick, by
## the d-pad and by key, and stops at the ends; a press or a tap takes a card, once, and
## it's the run's. Then "Tomorrow: lots of ...!", which is the favourite that then comes,
## and the next day. A trouble pays its cash. No cards after Friday or a lost day, and they
## fit a phone held sideways. Real input events, never reloading.

const BEST_PATH := "user://card_pick_test_best.cfg"
const SEED := 2468
## Any controller works, so not the first one's.
const PAD := 3
const SHAPES := [Vector2i(1152, 648), Vector2i(1404, 648), Vector2i(648, 648)]
const THURSDAY := 3
const FRIDAY := 4

var level: Node
var run_node: Run
var day: Day
var results: DayResults
var evening: Evening
var cards: CardPick
var next_days := 0


func run() -> void:
	_delete_best()
	# The place picked, not the tests' own.
	RunState.forced_place = &""
	RunState.start_new_run(SEED)
	await _load()
	await _to_cards()
	await _test_cursor()
	await _test_pick()
	await _test_tap()
	await _test_trouble()
	await _test_none(FRIDAY, true)
	await _test_none(1, false)
	level.free()
	RunState.reset()
	_delete_best()


func _test_cursor() -> void:
	check("Monday: the two places", cards.offers().map(func(card: WeekCard) -> StringName: return card.id)
			== [&"beetle_rocks", &"firefly_glade"], str(cards.offers()))
	check("the cursor starts on the first", cards.cursor() == 0)
	_pad(JOY_BUTTON_A)
	_key(KEY_D)
	await wait_frames(3)
	check("in the first 0.8 s nothing is heard", RunState.cards.is_empty() and cards.cursor() == 0,
			"%s, cursor %d" % [RunState.cards, cards.cursor()])
	await wait_seconds(cards.arm_delay)
	_stick(1.0)
	await wait_frames(2)
	check("a stick moves it", cards.cursor() == 1, "%d" % cards.cursor())
	_stick(0.9)
	_stick(1.0)
	await wait_frames(2)
	check("and not past the end", cards.cursor() == 1, "%d" % cards.cursor())
	_stick(0.0)
	_key(KEY_LEFT)
	await wait_frames(2)
	check("a key moves it back", cards.cursor() == 0, "%d" % cards.cursor())
	_pad(JOY_BUTTON_DPAD_RIGHT)
	await wait_frames(2)
	check("the d-pad too", cards.cursor() == 1, "%d" % cards.cursor())
	for shape: Vector2i in SHAPES:
		root.size = shape
		await wait_frames(3)
		var screen := root.get_visible_rect()
		var out: Array[Rect2] = []
		for i in 2:
			if not screen.encloses(cards.card_rect(i)):
				out.append(cards.card_rect(i))
		check("%s: both cards are on screen" % shape, screen.encloses(cards.sheet_rect()) and out.is_empty(),
				"%s in %s, out %s" % [cards.sheet_rect(), screen, out])
		check("%s: clear of each other" % shape, not cards.card_rect(0).intersects(cards.card_rect(1)))
	root.size = SHAPES[0]
	await wait_frames(2)


func _test_pick() -> void:
	_pad(JOY_BUTTON_A)
	_key(KEY_ENTER)
	await wait_frames(3)
	check("a press takes the cursor's card, once", RunState.cards == ([&"firefly_glade"] as Array[StringName]),
			str(RunState.cards))
	check("not tomorrow yet", RunState.day_index == 0 and cards.tomorrow_text() == "")
	_key(KEY_A)
	await wait_seconds(cards.picked_time)
	check("the cursor has stopped", cards.cursor() == 1)
	var said := cards.tomorrow_text()
	check("tomorrow's words", said == "Tomorrow: lots of lamps!", "\"%s\"" % said)
	await until(func() -> bool: return next_days > 0, cards.tomorrow_time + 0.5)
	check("then it's the next day", next_days == 1 and RunState.day_index == 1, "%d, day %d" % [
			next_days, RunState.day_index])
	await _load()
	check("tomorrow's favourite is the one that comes", said == "Tomorrow: lots of %s!"
			% run_node.todays_favourite().plural(), run_node.todays_favourite().plural())


## Tuesday's cards, taken with a click on the second one.
func _test_tap() -> void:
	await _to_cards()
	await wait_seconds(cards.arm_delay + 0.1)
	var second := cards.offers()[1].id
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = cards.card_rect(1).get_center()
		click.global_position = click.position
		root.push_input(click)
		await wait_frames(2)
	check("a tap takes the card it lands on", RunState.cards.size() == 2 and RunState.cards[1] == second,
			"%s, wanted %s" % [RunState.cards, second])
	await wait_seconds(cards.picked_time + cards.arm_delay + 0.1)
	check("setup: tomorrow's words are up", next_days == 0 and cards.tomorrow_text() != "")
	Input.action_press("p1_grab")
	await wait_frames(3)
	Input.action_release("p1_grab")
	check("a press goes on from tomorrow's words", next_days == 1 and RunState.day_index == 2,
			"%d, day %d" % [next_days, RunState.day_index])


func _test_trouble() -> void:
	CardDeck.auto_pick()
	RunState.advance()
	await _load()
	check("setup: it's Thursday", RunState.day_index == THURSDAY)
	await _to_cards()
	var money := RunState.run_total
	var card := cards.offers()[0]
	await wait_seconds(cards.arm_delay + 0.1)
	# An elf's own Grab, as any player has.
	Input.action_press("p1_grab")
	await wait_frames(6)
	Input.action_release("p1_grab")
	check("a trouble pays its cash, once", card.kind == WeekCard.Kind.TROUBLE and card.cash > 0
			and RunState.run_total == money + card.cash, "$%d, was $%d" % [RunState.run_total, money])


## Day [param index] passed or lost: no cards come after its results.
func _test_none(index: int, passed: bool) -> void:
	RunState.start_new_run(SEED)
	for i in index:
		CardDeck.auto_pick()
		RunState.advance()
	await _load()
	results.reload_on_play_again = false
	day.end_day(passed)
	await until(results.is_showing, day.results_delay + 1.0)
	await wait_seconds(results.arm_delay + 0.1)
	_pad(JOY_BUTTON_A)
	results._play_again_now()
	await wait_frames(3)
	check("day %d %s: no cards" % [index, "passed" if passed else "lost"], not evening.is_showing()
			and next_days == 0 and RunState.day_index == 0, "day %d" % RunState.day_index)


## Ends the day, passed, and presses Next on its results.
func _to_cards() -> void:
	day.end_day(true)
	await until(results.is_showing, day.results_delay + 1.0)
	check("setup: the results come first", results.is_showing() and not evening.is_showing())
	await wait_seconds(results.arm_delay + 0.1)
	results._play_again_now()
	await wait_frames(2)
	check("then the cards", evening.is_showing() and not results.is_showing())


func _load() -> void:
	if is_instance_valid(level):
		level.free()
	next_days = 0
	level = load_level()
	run_node = level.get_node(^"Run")
	day = level.get_node(^"Day")
	results = level.get_node(^"DayResults")
	results.best_path = BEST_PATH
	evening = level.get_node(^"Evening")
	evening.reload_on_next_day = false
	evening.next_day.connect(func() -> void: next_days += 1)
	await wait_frames(3)
	cards = evening.card_pick()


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


func _stick(x: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = PAD
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = x
	Input.parse_input_event(event)


func _delete_best() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))
