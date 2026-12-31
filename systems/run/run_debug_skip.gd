class_name RunDebugSkip
extends Node
## Debug skip for playtests: jumps ahead in the run without playing the day.
##
## Inputs: F2 on the keyboard, or both sticks pressed in together (L3 + R3)
## on any controller, firing when the second stick goes down while the first
## is still held on the same controller. (CameraRig ignores the second
## stick's press and undoes the first's toggle, so the chord leaves
## tilt-shift as it was.) Read in _input, as CameraRig marks stick presses
## handled.
##
## What it does (a skipped day is always passed, whatever was served, with the stars of the
## side jobs won so far, and its part as scrap if its customer wasn't served):
## - during a day (countdown or running): the day ends early (Day.end_day(true), so Run
##   records it with the numbers so far) and skipped is emitted. Its results screen comes up
##   as after a played day, then the evening's cards and shop;
## - on the results screen, after a lost day too: what its button does (DayResults'
##   own press, after its arm_delay);
## - on one of the evening's screens: on to the next, taking the card under the cursor
##   (Evening.skip());
## - in the takeoff of a won week, and the flight: straight to the map, as Start does;
## - on the map: its New run, once it can be pressed;
## - between the day's end and the results screen: nothing.
##
## A run it ended a day of saves no miles (RunState.debug_skipped). Only pressing through
## the screens after a played day doesn't count.
##
## The board has one, and so has the flight's scene (flight).
##
## Group "run_debug_skips", so on-screen controls (TouchControls' hold
## button) can find it and call skip().
##
## On web, `?day=N` in the page's address starts a new run on day N
## (1-based, clamped to the plan) when the board loads with no run going. Each evening it
## passes has its card picked (CardDeck.auto_pick()), and each day gives its part as scrap,
## as a passed one does (RunState.earn_scrap()). A run started past day 1 saves no miles
## either. `?place=firefly_glade`, with or
## without a day, picks the week's place, as debug_place does.

## A day was ended by the skip. (Not on the screens after it.)
signal skipped

## The board's run (its day and plan).
@export var run: Run
## The board's results screen.
@export var results: DayResults
## The board's evening screens.
@export var evening: Evening
## The board's takeoff.
@export var takeoff: Takeoff
## The flight, when it's in the flight's scene. The rest are null there.
@export var flight: Flight
## Whether the skip works at all, and the pause menu has its debug money row. On in every
## build while playtesting.
@export var enabled := true
## The place (CardDeck.PLACES) that's Monday's first card, so the one picked by itself:
## firefly_glade, say. Empty: the usual one.
@export var debug_place: StringName = &""

## Sticks held per controller: device -> {button index: true}.
var _sticks_held := {}


func _enter_tree() -> void:
	add_to_group(&"run_debug_skips")
	# Left alone when empty: the page's address may have set it before a reload.
	if enabled and debug_place != &"":
		CardDeck.debug_place = debug_place
	# Before Run's _ready starts a run on day 0.
	if enabled and OS.has_feature("web") and not RunState.running:
		var query = JavaScriptBridge.eval("window.location.search", true)
		if query is String:
			apply_day_query(query)


func _notification(what: int) -> void:
	# It doesn't hear a stick let go during a pause.
	if what == NOTIFICATION_UNPAUSED:
		_sticks_held.clear()


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY_F2:
		skip()
		return
	var joy := event as InputEventJoypadButton
	if joy == null or (joy.button_index != JOY_BUTTON_LEFT_STICK and joy.button_index != JOY_BUTTON_RIGHT_STICK):
		return
	var held: Dictionary = _sticks_held.get_or_add(joy.device, {})
	if not joy.pressed:
		held.erase(joy.button_index)
		return
	var other := JOY_BUTTON_RIGHT_STICK if joy.button_index == JOY_BUTTON_LEFT_STICK else JOY_BUTTON_LEFT_STICK
	held[joy.button_index] = true
	if held.has(other):
		skip()


## Whether [param tree]'s board has a skip that's on.
static func is_on(tree: SceneTree) -> bool:
	return tree.get_nodes_in_group(&"run_debug_skips").any(func(node: Node) -> bool:
			return node is RunDebugSkip and (node as RunDebugSkip).enabled)


## Skips ahead as the rules in the class doc say. Does nothing with
## enabled off or no run.
func skip() -> void:
	if not enabled:
		return
	if flight:
		if flight.is_on_map():
			flight.press_new_run()
		else:
			flight.skip()
		return
	if run == null:
		return
	if takeoff and takeoff.is_playing():
		takeoff.skip()
		return
	var day := run.day
	if results and results.is_showing():
		# DayResults goes on, or reloads, by itself.
		results._play_again_now()
		return
	if evening and evening.is_showing():
		evening.skip()
		return
	if day == null or day.state == Day.State.OVER:
		return
	# First: Run saves a won week's miles as the day ends.
	RunState.debug_skipped = true
	day.end_day(true)
	skipped.emit()


## Starts a new run on the day [param query] (a page address's search
## string, like "?day=3") asks for, if it asks for one. Returns whether it
## did. A place it asks for ("?place=firefly_glade") is kept either way.
func apply_day_query(query: String) -> bool:
	var place := _query_value(query, "place")
	if place != "":
		CardDeck.debug_place = place
	if run == null or run.plan == null:
		return false
	var index := day_from_query(query, run.plan.days.size())
	if index < 0:
		return false
	RunState.start_new_run(run.new_run_seed)
	for i in index:
		RunState.earn_scrap(RunState.todays_offer(run.plan))
		CardDeck.auto_pick()
		RunState.advance()
	RunState.debug_skipped = index > 0
	return true


## The 0-based day index that [param query] ("?day=3", or "day=3&x=1") asks
## for, clamped to [param day_count] days, or -1 for no change (no day
## parameter, not a number, below 1, or no days).
static func day_from_query(query: String, day_count: int) -> int:
	if day_count <= 0:
		return -1
	var value := _query_value(query, "day")
	if not value.is_valid_int() or value.to_int() < 1:
		return -1
	return mini(value.to_int(), day_count) - 1


## What [param query] gives [param key] ("3" for "day" in "?day=3&x=1"), or "".
static func _query_value(query: String, key: String) -> String:
	for part in query.trim_prefix("?").split("&", false):
		var pair := part.split("=", true, 1)
		if pair.size() == 2 and pair[0] == key:
			return pair[1]
	return ""
