class_name Flight
extends Node3D
## The flight that ends a won week: the run's copter crosses the woods, each part has its
## moment, and the miles count up. It's watched, not played: the parts decide it all
## (FlightPlan).
##
## The time t runs from the start of the first moment: the takeoff has been on the board.
## show_at() puts everything where it is at any t, and the clock only calls it.
##
## The view goes along with the copter, over ground that stands still, so what's left on the
## ground goes by.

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
## moment in turn: whatever is drawn for the first time holds the web up.
const WAIT_FRAMES := 12

@export_group("Lengths")
## How long each part's moment is, the landing, and the copter moving on the map (s).
@export_range(0.5, 20.0, 0.1) var moment_time := 4.0
@export_range(0.5, 20.0, 0.1) var landing_time := 6.0
@export_range(0.5, 20.0, 0.1) var map_time := 3.0
@export_group("")
## How fast the ground goes by (m/s).
@export_range(0.0, 30.0, 0.1) var ground_speed := 4.6

@export_group("Preview")
## For running this scene by itself (F6), with no run behind it: the parts that are fine,
## and how many are aboard.
@export_flags("Wheels", "Engine", "Propeller", "Horn") var preview_fine := 0
@export_range(1, 2) var preview_crew := 2

## The flight's rules, and how far into it we are (s).
var plan: FlightPlan
var time := 0.0

var _crew: Array[int] = []
## Frames still to wait.
var _waits := 0

@onready var _camera := $Camera as Camera3D
@onready var _sky := $Camera/Sky as FlightSky
@onready var _forest := $Forest as PassingForest
@onready var _copter := $Copter as FlyingCopter
@onready var _moments := $Moments as FlightMoments
@onready var _words := $Words as FlightWords


func _ready() -> void:
	_camera.rotation_degrees.x = -LOOKS_DOWN
	get_viewport().size_changed.connect(_fit)
	_fit()
	# Not whether it has parts: a debug week can end without any.
	if RunState.records.is_empty():
		var parts: Dictionary[StringName, int] = {}
		var book := CopterBook.book().parts
		for i in book.size():
			parts[book[i].id] = RunState.PART_FINE if preview_fine & (1 << i) else RunState.PART_SCRAP
		var crew: Array[int] = []
		crew.assign(range(1, preview_crew + 1))
		start(parts, crew)
	else:
		start(RunState.parts, RunState.who_played())


func _process(delta: float) -> void:
	if _waits > 0:
		_waits -= 1
		_draw_ahead()
		return
	show_at(time + delta)


## Starts from the beginning, with a copter of [param parts] (as RunState.parts) and
## [param crew] aboard (player indexes).
func start(parts: Dictionary[StringName, int], crew: Array[int]) -> void:
	plan = FlightPlan.new(parts, 0.0, moment_time, landing_time, map_time)
	_crew = crew
	_waits = WAIT_FRAMES
	_copter.setup(parts, crew)
	show_at(0.0)


## Shows the middle of a moment with the clouds over all of it, and the start on the last
## frame of the wait.
func _draw_ahead() -> void:
	var moment := _waits % CopterBook.book().parts.size()
	show_at((moment + 0.5) * moment_time if _waits > 0 else 0.0)
	_words.cover(1.0)


## Puts everything where it is [param t] seconds in.
func show_at(t: float) -> void:
	time = t
	var id := part_at(t)
	var share := plan.share_at(t)
	var fine := id != &"" and plan.is_fine(id)
	var good_propeller := plan.is_fine(&"propeller")
	var motion := FlightMoments.motion_at(id, fine, share, t, good_propeller)
	motion.height += (1.0 - smoothstep(0.0, ENTER_TIME, t)) * ENTERS_FROM

	var along := t * ground_speed
	var frame := _tipped(Vector3(along, motion.height, 0.0), motion.tilt)
	_copter.transform = frame * Transform3D(Basis(Vector3.UP, deg_to_rad(COPTER_TURN)), Vector3.ZERO)
	_copter.spin = motion.spin
	_copter.flip_umbrella(motion.flipped)
	for player in _crew:
		_pose(player, ElfFigure.Pose.UP if motion.hands_up else ElfFigure.Pose.SIT)
	_moments.show_moment(id, fine, share, t, frame, _crew.size() > 1, good_propeller)

	_look_at_x(along + COPTER_LEFT, motion.shake)
	_words.show_miles(plan.miles_at(t))
	_words.show_caption(plan.caption(id) if id else "", share)
	_words.show_word(motion.word, _on_screen(Vector3(along + motion.word_at.x,
			motion.height + motion.word_at.y, 0.0)), motion.word_size, motion.word_colors, motion.word_age)
	_words.cover(1.0 - t / CLEAR_TIME)


## The part whose moment it is [param t] seconds in, or none.
func part_at(t: float) -> StringName:
	var index := plan.phase_at(t) - FlightPlan.Phase.WHEELS
	var parts := CopterBook.book().parts
	return parts[index].id if index >= 0 and index < parts.size() else &""


## The place of a copter over [param at], tipped by [param tilt] (nose up) about its middle.
func _tipped(at: Vector3, tilt: float) -> Transform3D:
	var middle := Vector3.UP * COPTER_MIDDLE
	return Transform3D(Basis(Vector3.BACK, tilt), at + middle).translated_local(-middle)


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
