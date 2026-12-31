class_name Flight
extends Node3D
## The flight that ends a won week: the run's copter crosses the woods, each part has its
## moment, and the miles count up. It's watched, not played: the parts decide it all
## (FlightPlan). Then the map shows how far they've got, and its New run starts one on the
## board.
##
## The crew can fool about meanwhile (FlightButtons), which changes nothing: Grab has an elf
## hop, and Use has it wave and sound the horn. Start or a tap on ">>" skips to the map
## (FlightEnding).
##
## The time t runs from the clouds opening: the Takeoff has been on the board, so the plan's
## first phase is some plain flying (opening_time) before the first moment.
## show_at() puts everything where it is at any t, and the clock only calls it. The sounds
## (FlightSounds) go by the clock alone, so there are none for a time that's only looked at.
##
## The one thing that can't be worked out from t is what has come off in the landing
## (FlightLanding): going back to before that starts again with a whole copter.
##
## The view goes along with the copter, over ground that stands still, so what's left on the
## ground goes by.

## The landing is over. A skipped flight has none.
signal landed
## The map is on show, after the landing or a skip.
signal map_shown
## New run was pressed on the map, just before the run and the scene change.
signal new_run
## [param player] sounded the horn, or the cowbell. One for each press, even while the last
## one's word still shows.
signal honked(player: int)

## Pixels to a metre, at the 1152x648 base size. A bigger screen shows more, not bigger.
const PIXELS_PER_METRE := 75.0
## How far the camera looks down (degrees), and how far back it is (m).
const LOOKS_DOWN := 10.0
const CAMERA_BACK := 40.0
## How high up the screen the ground under the copter is, and how far left of the middle the
## copter is (m).
const GROUND_UP := 0.56
const COPTER_LEFT := 1.95
## How the copter is turned, so its nose is to the right and a little towards us (degrees),
## and how high up it the middle is that it tips and loops about (m).
const COPTER_TURN := 162.0
const COPTER_MIDDLE := 1.6
## How far above the screen's middle it comes in from (m), and how long that and the clouds
## clearing take (s).
const ENTERS_FROM := 5.6
const ENTER_TIME := 1.2
const CLEAR_TIME := 0.5
## How many frames it waits behind the clouds before it starts, drawing the middle of each
## moment in turn, then the landing (FlightLanding.AHEAD) and the map (FlightEnding.AHEAD):
## whatever is drawn for the first time holds the web up.
const WAIT_FRAMES := 12
## How long the last moment's movement takes to die away in the landing (s).
const SETTLE_TIME := 0.6
## Where a new run starts.
const BOARD := "res://levels/greybox_board/greybox_board.tscn"

@export_group("Lengths")
## How long it only flies before the first part's moment. It takes ENTER_TIME of that to come
## into view (s).
@export_range(0.0, 10.0, 0.1) var opening_time := 2.5
## How long each part's moment is, the landing, and the copter moving on the map (s).
@export_range(0.5, 20.0, 0.1) var moment_time := 4.0
@export_range(0.5, 20.0, 0.1) var landing_time := 6.0
@export_range(0.5, 20.0, 0.1) var map_time := 3.0
@export_group("")
## How fast the ground goes by (m/s).
@export_range(0.0, 30.0, 0.1) var ground_speed := 4.6
## How long an elf waves for a press of Use, and the horn's word shows (s).
@export_range(0.05, 2.0, 0.05) var wave_time := 0.5
@export_range(0.05, 2.0, 0.05) var honk_time := 0.6
## Whether New run goes to the board (off in tests).
@export var changes_scene := true
## Set before it's in the tree, it goes straight to the map: somebody skipped the takeoff.
@export var starts_on_map := false

@export_group("Preview")
## For running this scene by itself (F6), with no run behind it: the parts that are fine,
## and how many are aboard.
@export_flags("Wheels", "Engine", "Propeller", "Horn") var preview_fine := 0
@export_range(1, 2) var preview_crew := 2
## The miles flown in the weeks before.
@export_range(0, 200) var preview_from := 0

## The flight's rules, and how far into it we are (s).
var plan: FlightPlan
var time := 0.0

var _crew: Array[int] = []
var _parts: Dictionary[StringName, int] = {}
var _from := 0
## Frames still to wait.
var _waits := 0
## When each player last waved, and from when to when the horn's word shows (s in the flight).
var _waved_at: Dictionary[int, float] = {}
var _honk_from := 0.0
var _honk_until := 0.0
## The word on show, to tell when the horn sounds in its own moment.
var _word := ""

@onready var _camera := $Camera as Camera3D
@onready var _sky := $Camera/Sky as FlightSky
@onready var _forest := $Forest as PassingForest
@onready var _copter := $Copter as FlyingCopter
@onready var _moments := $Moments as FlightMoments
@onready var _landing := $Landing as FlightLanding
@onready var _words := $Words as FlightWords
@onready var _ending := $Ending as FlightEnding
@onready var _buttons := $Buttons as FlightButtons
@onready var _sounds := $Sounds as FlightSounds


func _ready() -> void:
	_camera.rotation_degrees.x = -LOOKS_DOWN
	get_viewport().size_changed.connect(_fit)
	_fit()
	_copter.moves_loose = false
	_ending.map_shown.connect(_on_map_shown)
	_ending.new_run.connect(_on_new_run)
	_buttons.grabbed.connect(_hop)
	_buttons.used.connect(_honk)
	_buttons.skipped.connect(skip)
	honked.connect(_sounds.sound_horn.unbind(1))
	_buttons.pressed.connect(press_new_run.unbind(1))
	# Not whether it has parts: a debug week can end without any.
	if RunState.records.is_empty():
		var parts: Dictionary[StringName, int] = {}
		var book := CopterBook.book().parts
		for i in book.size():
			parts[book[i].id] = RunState.PART_FINE if preview_fine & (1 << i) else RunState.PART_SCRAP
		var crew: Array[int] = []
		crew.assign(range(1, preview_crew + 1))
		start(parts, crew, preview_from)
	else:
		start(RunState.parts, RunState.who_played(), RunState.flight_from)
	if starts_on_map:
		_waits = 0
		_ending.show_map()


func _process(delta: float) -> void:
	if _ending.is_leaving():
		_ending.advance(delta)
		return
	if _waits > 0:
		_waits -= 1
		_draw_ahead()
		return
	var ends := plan.start_of(FlightPlan.Phase.MAP)
	var was_landing := time < ends
	var before := time
	show_at(time + delta)
	_sounds.step(before, time)
	if was_landing and time >= ends:
		landed.emit()
		_ending.show_map()


## Starts from the beginning, with a copter of [param parts] (as RunState.parts) and
## [param crew] aboard (player indexes). [param from] is the miles of the weeks before.
func start(parts: Dictionary[StringName, int], crew: Array[int], from := 0) -> void:
	plan = FlightPlan.new(parts, opening_time, moment_time, landing_time, map_time)
	_parts = parts
	_crew = crew
	_from = from
	_waits = WAIT_FRAMES
	_waved_at.clear()
	_honk_from = 0.0
	_honk_until = 0.0
	_ending.begin(plan, parts, crew, from, map_time)
	_sounds.begin_flight(plan)
	_buttons.setup(crew)
	_buttons.takes_taps = true
	_show_flight(true)
	_make_whole()
	show_at(0.0)


## Goes straight to the map, at any time. The miles are the plan's, however far it got.
func skip() -> void:
	if _ending.is_leaving():
		return
	_buttons.takes_taps = false
	_sounds.stop()
	_ending.skip()


## Whether the map is on show.
func is_on_map() -> bool:
	return _ending.is_on_map()


## Presses the map's New run, if it's there and can be yet.
func press_new_run() -> void:
	_ending.press_new_run()


## A new copter, with everyone aboard and the landing still to come.
func _make_whole() -> void:
	_copter.setup(_parts, _crew)
	_landing.begin(plan, _copter, landing_time,
			_along(plan.start_of(FlightPlan.Phase.MAP)), _from)


## Shows the next thing worth drawing ahead with the clouds over all of it, and the start on
## the last frame of the wait.
func _draw_ahead() -> void:
	var moments := CopterBook.book().parts.size()
	var frame := WAIT_FRAMES - 1 - _waits
	if _waits == 0:
		_ending.stop_ahead()
		show_at(0.0)
	elif _waits <= FlightEnding.AHEAD:
		_ending.draw_ahead(FlightEnding.AHEAD - _waits)
	elif frame < moments:
		show_at(plan.start_of(FlightPlan.Phase.WHEELS) + (frame + 0.5) * moment_time)
	else:
		var ahead: Array = FlightLanding.AHEAD[plan.landing()]
		show_at(plan.start_of(FlightPlan.Phase.LANDING)
				+ float(ahead[mini(frame - moments, ahead.size() - 1)]) * landing_time)
	_words.cover(1.0)


## Puts everything where it is [param t] seconds in.
func show_at(t: float) -> void:
	time = t
	var landing_for := t - plan.start_of(FlightPlan.Phase.LANDING)
	if _landing.is_past(landing_for):
		_make_whole()
	# What comes off does so from where the copter was then, not where it is by now.
	var cue := _landing.next_cue(landing_for)
	while cue:
		_place_copter(plan.start_of(FlightPlan.Phase.LANDING) + cue.at)
		_landing.play()
		cue = _landing.next_cue(landing_for)

	var motion := _motion_at(t)
	var frame := _place_copter(t)
	_copter.spin = motion.spin
	if not _landing.is_crew_off():
		for player in _crew:
			_pose(player, ElfFigure.Pose.WAVE if _is_waving(player, t)
					else ElfFigure.Pose.UP if motion.hands_up else ElfFigure.Pose.SIT)
	var id := part_at(t)
	if id == &"horn" and motion.word and motion.word != _word and _waits == 0:
		_copter.sound_horn()
	_word = motion.word
	var share := plan.share_at(t)
	var good_propeller := plan.is_fine(&"propeller")
	if landing_for >= 0.0 and not plan.is_fine(&"horn"):
		_moments.show_birds_leaving(landing_for, t, frame, _crew.size() > 1, good_propeller)
	else:
		_moments.show_moment(id, id != &"" and plan.is_fine(id), share, t, frame, _crew.size() > 1,
				good_propeller)
	_landing.show_landing(landing_for, t, frame)

	_look_at_x(_along(t) + COPTER_LEFT, motion.shake)
	_words.show_miles(plan.miles_at(t))
	_words.show_caption(plan.caption(id) if id else "", share)
	_words.show_word(motion.word, _on_screen(Vector3(_copter_along(t) + motion.word_at.x,
			motion.word_at.y + (0.0 if motion.word_stays else motion.height), 0.0)),
			motion.word_size, motion.word_colors, motion.word_age, motion.word_scale)
	_words.flash(motion.flash)
	_words.cover(1.0 - t / CLEAR_TIME)
	_ending.fade_out(plan.start_of(FlightPlan.Phase.MAP) - t)


## How the copter is [param t] seconds in.
func _motion_at(t: float) -> FlightMoments.Motion:
	var good_propeller := plan.is_fine(&"propeller")
	var seconds := t - plan.start_of(FlightPlan.Phase.LANDING)
	if seconds < 0.0:
		var id := part_at(t)
		var motion := FlightMoments.motion_at(id, plan.is_fine(id), plan.share_at(t), t, good_propeller)
		motion.height += (1.0 - smoothstep(0.0, ENTER_TIME, t)) * ENTERS_FROM
		if t >= _honk_from and t < _honk_until:
			FlightMoments.sound_horn(motion, plan.is_fine(&"horn"),
					(t - _honk_from) * FlightLanding.AGE_A_SECOND)
		return motion
	# The last moment goes on for a bit, so there's no jolt between them.
	var last := CopterBook.book().parts[-1].id
	var before := FlightMoments.motion_at(last, plan.is_fine(last), 1.0 + seconds / moment_time, t, good_propeller)
	var landing := FlightMoments.motion_at(&"", false, 0.0, t, good_propeller)
	var settled := smoothstep(0.0, SETTLE_TIME, seconds)
	landing.height = lerpf(before.height, landing.height, settled)
	landing.tilt = lerpf(before.tilt, landing.tilt, settled)
	seconds = minf(seconds, landing_time)
	FlightLanding.land(landing, plan.landing(), seconds / landing_time, seconds, t, _landing.lost)
	return landing


## Puts the copter where it is [param t] seconds in, and gives its place before it's turned.
func _place_copter(t: float) -> Transform3D:
	var motion := _motion_at(t)
	var frame := _tipped(Vector3(_copter_along(t), motion.height, 0.0), motion.tilt)
	_copter.transform = frame * Transform3D(Basis(Vector3.UP, deg_to_rad(COPTER_TURN)), Vector3.ZERO)
	_copter.flip_umbrella(motion.flipped)
	return frame


## How far along the view has gone [param t] seconds in (m): the ground slows to a stop by the
## middle of the landing.
func _along(t: float) -> float:
	var landing_at := plan.start_of(FlightPlan.Phase.LANDING)
	var stopping := landing_time * FlightLanding.STOPS
	var q := clampf((t - landing_at) / stopping, 0.0, 1.0)
	return (minf(t, landing_at) + stopping * (q - q * q * 0.5)) * ground_speed


## How far along the copter is: with the view, but a crash stops it dead.
func _copter_along(t: float) -> float:
	return _along(minf(t, plan.start_of(FlightPlan.Phase.LANDING)
			+ FlightLanding.stops_dead_at(plan.landing()) * landing_time))


## The part whose moment it is [param t] seconds in, or none.
func part_at(t: float) -> StringName:
	var index := plan.phase_at(t) - FlightPlan.Phase.WHEELS
	var parts := CopterBook.book().parts
	return parts[index].id if index >= 0 and index < parts.size() else &""


## The place of a copter over [param at], tipped by [param tilt] (nose up) about its middle.
func _tipped(at: Vector3, tilt: float) -> Transform3D:
	var middle := Vector3.UP * COPTER_MIDDLE
	return Transform3D(Basis(Vector3.BACK, tilt), at + middle).translated_local(-middle)


## Whether the crew's buttons do anything: from the start (t = 0) to the landing.
func _can_play() -> bool:
	return _waits == 0 and not _ending.is_leaving() and time < plan.start_of(FlightPlan.Phase.LANDING)


func _hop(player: int) -> void:
	if _can_play():
		_copter.hop(player)


func _honk(player: int) -> void:
	if not _can_play():
		return
	_waved_at[player] = time
	# Pressed again while the word shows, it stays: popping up anew each time would flicker.
	if time >= _honk_until:
		_honk_from = time
	_honk_until = time + honk_time
	_copter.sound_horn()
	honked.emit(player)


func _is_waving(player: int, t: float) -> bool:
	var waved_at: float = _waved_at.get(player, INF)
	var since := t - waved_at
	return since >= 0.0 and since < wave_time and t < plan.start_of(FlightPlan.Phase.LANDING)


## Shows the flight, or nothing of it, so only the map is drawn. The crew and all are under
## this node; the words are on a layer of their own.
func _show_flight(on: bool) -> void:
	visible = on
	_words.visible = on
	_camera.current = on


func _on_map_shown() -> void:
	_sounds.stop()
	Music.play_interlude(Music.map_folder)
	_buttons.takes_taps = false
	_show_flight(false)
	map_shown.emit()


func _on_new_run() -> void:
	new_run.emit()
	RunState.start_new_run()
	if changes_scene:
		get_tree().change_scene_to_file(BOARD)


func _pose(player: int, pose: ElfFigure.Pose) -> void:
	var figure := _copter.crew_figure(player)
	if figure and figure.current_pose() != pose:
		figure.pose(pose)


## Has the view's middle at [param x], [param shake] m of shaking and all.
func _look_at_x(x: float, shake: float) -> void:
	var up := _camera.basis.y * (_camera.size * 0.5 - GROUND_UP)
	_camera.position = Vector3(x, 0.0, 0.0) + up + _camera.basis.z * CAMERA_BACK
	_camera.h_offset = sin(time * 70.0) * shake
	_camera.v_offset = cos(time * 57.0) * shake
	_forest.pass_by(x)
	_sky.pass_by(x)


func _on_screen(at: Vector3) -> Vector2:
	return _camera.unproject_position(at)


## As many metres as the screen has room for: the ground stays where it is from the bottom.
func _fit() -> void:
	_camera.size = get_viewport().get_visible_rect().size.y / PIXELS_PER_METRE
	_sky.position.y = -_camera.size * 0.5
