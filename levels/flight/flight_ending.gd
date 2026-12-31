class_name FlightEnding
extends CanvasLayer
## From the flight to the map: a fade to the map's sky and out again, over both, and the
## WorldMap under it (the child "Map"). The Flight tells it when, and gives it the time:
## it has no clock of its own.
##
## The first time the map is drawn holds the web up, so the Flight has it draw_ahead() while
## the clouds cover the screen.

## The map is on show, with the fade still over it.
signal map_shown
## The map's New run was pressed.
signal new_run

enum State {
	## The flight is on.
	FLYING,
	## Somebody skipped: the fade is closing over a picture that stands still.
	SKIPPING,
	MAP,
}

## How many frames draw_ahead() has things for: the map at the start and at the end.
const AHEAD := 2
## How many frames the map stands still under the fade before both start. If it wasn't drawn
## ahead (an early skip), the time its first frame takes is lost here, not from what's seen.
const HOLD_FRAMES := 2

## How long the landing takes to fade out, a skip, and the map to fade in (s). The last has to
## be done before the map's copter leaves (WorldMap.start_wait).
@export_range(0.01, 2.0, 0.01) var fade_out_time := 0.25
@export_range(0.01, 2.0, 0.01) var skip_fade_time := 0.15
@export_range(0.01, 2.0, 0.01) var fade_in_time := 0.25

var state := State.FLYING

var _plan: FlightPlan
var _parts: Dictionary[StringName, int] = {}
var _crew: Array[int] = []
var _from := 0
## Whether the map has this flight's copter.
var _map_is_set_up := false
## How long this state has gone on (s), and the frames still to hold.
var _since := 0.0
var _holds := 0
## How much the fade covers, 0 to 1, and how much it did when somebody skipped.
var _covered := 0.0
var _covered_before := 0.0

var _fade: ColorRect
@onready var _map := $Map as WorldMap


func _ready() -> void:
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = MapBackdrop.SKY
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)
	_cover(0.0)
	_map.new_run.connect(new_run.emit)


## Starts over with the flight of [param plan]. The rest is as Flight.start() has it.
func begin(plan: FlightPlan, parts: Dictionary[StringName, int], crew: Array[int], from: int,
		map_time: float) -> void:
	_plan = plan
	_parts = parts
	_crew = crew
	_from = from
	_map_is_set_up = false
	state = State.FLYING
	_holds = 0
	_map.stop_ahead()
	_map.hide()
	_map.map_time = map_time
	_cover(0.0)


## Draws the map under the clouds: [param frame] 0 is its start and 1 its end, with every word.
func draw_ahead(frame: int) -> void:
	_set_up_map()
	_map.draw_ahead(_from, _plan.miles, _plan.verdict(), frame > 0)


## Leaves the map as if it had never been drawn.
func stop_ahead() -> void:
	_map.stop_ahead()


## Fades the landing out, with [param left] seconds of it to go.
func fade_out(left: float) -> void:
	_cover(1.0 - left / fade_out_time)


## Goes to the map by a quick fade.
func skip() -> void:
	if is_leaving():
		return
	state = State.SKIPPING
	_since = 0.0
	_covered_before = _covered


## Shows the map and starts it, under the fade.
func show_map() -> void:
	if is_on_map():
		return
	state = State.MAP
	_since = 0.0
	_holds = HOLD_FRAMES
	_cover(1.0)
	_map.stop_ahead()
	_set_up_map()
	_map.show_flight(_from, _plan.miles, _plan.verdict())
	_map.set_process(false)
	map_shown.emit()


## Moves the skip's fade, or the map's, on by [param delta] s.
func advance(delta: float) -> void:
	if _holds > 0:
		_holds -= 1
		if _holds == 0:
			_map.set_process(true)
		return
	_since += delta
	if state == State.SKIPPING:
		_cover(maxf(_covered_before, _since / skip_fade_time))
		if _since >= skip_fade_time:
			show_map()
	elif state == State.MAP:
		_cover(1.0 - _since / fade_in_time)


## Whether the flight is over: the map is on show, or somebody skipped to it.
func is_leaving() -> bool:
	return state != State.FLYING


func is_on_map() -> bool:
	return state == State.MAP


## Presses the map's New run, if it can be yet.
func press_new_run() -> void:
	if is_on_map():
		_map.press_new_run()


func _set_up_map() -> void:
	if not _map_is_set_up:
		_map_is_set_up = true
		_map.setup(_parts, _crew)


func _cover(amount: float) -> void:
	_covered = clampf(amount, 0.0, 1.0)
	_fade.visible = _covered > 0.0
	_fade.modulate.a = _covered
