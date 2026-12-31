class_name Takeoff
extends Node3D
## The start of a won week's flight, on the board itself: the camera drops down beside the
## copter, the week's crew jump on, it shakes, lifts off and is gone, and clouds close over
## the picture. The Flight, a scene of its own, opens from the same clouds.
##
## It plays on DayResults.takeoff_pressed, and does nothing until then. As it starts, the
## board's copter gives way to a FlyingCopter with the run's parts, and everything that isn't
## part of the show goes: the elves and their boxes, beetles, the raider, whoever stands in
## the view, homes and crates near the copter, and every layer of the screen. The board is done for by then: the next one is
## loaded anew.
##
## Grab and Use work as in the flight, from when an elf is in its seat. Start, Escape or a
## tap on ">>" fades straight to the map (skip()).
##
## show_at() puts everything where it is at any time, and the clock only calls it.

## The board is about to give way to the flight, or to its map if [param to_map].
signal left(to_map: bool)
## [param player] sounded the horn, or the cowbell. One for each press, as Flight.honked.
signal honked(player: int)

const FLIGHT := "res://levels/flight/flight.tscn"
## The layer all this is drawn on: over anything of the board's.
const LAYER := 30
## How many frames it holds still before the clock starts: making the copter takes a moment.
const HOLD_FRAMES := 2

## Shares of the takeoff. The camera is down by the first; each of the crew jumps at theirs,
## the front seat's first, and is in the air for BOARD_TAKES; the propeller speeds up from
## REVS_FROM to REVS_TO; it leaves the ground, and the clouds close.
const CAMERA_DOWN := 0.17
const BOARDS_AT: Array[float] = [0.09, 0.17]
const BOARD_TAKES := 0.12
const REVS_FROM := 0.3
const REVS_TO := 0.6
const LIFTS_AT := 0.62
const CLOUDS_FROM := 0.9
## Where the crew stand before they jump, front seat's first (m from the copter, in the
## camera's directions), and how high the jump goes.
const STANDS: Array[Vector3] = [Vector3(2.9, 0.0, 0.5), Vector3(-2.9, 0.0, 0.5)]
const JUMP_HEIGHT := 1.0
## How high the copter has gone by the end (m): out of the picture.
const RISES := 7.1
## The dust the propeller blows out to both sides: how many little clouds, how near and far
## they go (m), and the balls each is made of (where, and how big).
const PUFFS := 16
const PUFF_NEAR := 0.7
const PUFF_FAR := 3.4
const PUFF_COLOR := Color("f7ecd6")
const PUFF_BALLS: Array[Vector4] = [Vector4(0.0, 0.3, 0.0, 0.62), Vector4(-0.62, 0.12, 0.1, 0.42),
		Vector4(0.6, 0.16, -0.05, 0.48)]
## Where the horn's word is: this high up from the copter (m), and this far to the right of it
## (px). It rises with the copter, but its middle stays this far from the top of the screen (px).
const HONK_UP := 2.9
const HONK_RIGHT := 250.0
const HONK_TOP := 60.0
## Homes, crates, people and boxes this near the copter are in the way (m).
const CLEAR_ROUND := 7.0

## The results screen whose "Take off!" starts it.
@export var results: DayResults
@export var camera_rig: CameraRig
@export var day_sky: DaySky
## How long it is (s).
@export_range(0.5, 20.0, 0.1) var takeoff_time := 4.0
## Whether it goes on to the flight's scene (off in tests).
@export var change_scene := true

@export_group("Camera")
## How far it looks down (degrees), how wide it sees up and down (degrees), how far back from
## the copter it is, and how high over the ground it looks (m).
@export_range(0.0, 60.0, 0.5) var pitch := 10.0
@export_range(10.0, 90.0, 0.5) var fov := 50.0
@export_range(1.0, 30.0, 0.1) var distance := 6.2
@export_range(0.0, 5.0, 0.05) var look_height := 1.7

@export_group("Crew")
## As Flight.wave_time and Flight.honk_time (s).
@export_range(0.05, 2.0, 0.05) var wave_time := 0.5
@export_range(0.05, 2.0, 0.05) var honk_time := 0.6
@export_group("")

## How long a skip takes to fade out (s).
@export_range(0.01, 2.0, 0.01) var skip_fade_time := 0.15

## How far into it we are (s).
var time := 0.0

var _playing := false
var _leaving := false
var _holds := 0
## Seconds since somebody skipped, or -1.
var _skipping := -1.0
var _crew: Array[int] = []
var _is_fine := {}
## Where the copter stands.
var _ground := Vector3.ZERO
## How big the board has it (Copter.size). It eases to 1 as the camera comes down.
var _board_size := 1.0
var _copter: FlyingCopter
var _camera: Camera3D
var _words: FlightWords
var _fade: ColorRect
var _buttons: FlightButtons
var _sounds: FlightSounds
var _puffs: Array[Node3D] = []
## The board's view as it starts: how far down it looks (degrees), what at, how many metres
## it's tall there, and how wide it sees (degrees).
var _from_pitch := 0.0
var _from_look := Vector3.ZERO
var _from_height := 1.0
var _from_fov := 1.0
var _waved_at: Dictionary[int, float] = {}
var _honk_from := 0.0
var _honk_until := 0.0


func _ready() -> void:
	set_process(false)
	if results:
		results.takeoff_pressed.connect(play)


func _process(delta: float) -> void:
	if _skipping >= 0.0:
		# Once it's dark that frame has to be on the screen before the scene goes.
		if _skipping >= skip_fade_time:
			_leave(true)
			return
		_skipping += delta
		_fade.modulate.a = minf(_skipping / skip_fade_time, 1.0)
	elif _holds > 0:
		_holds -= 1
	elif time >= takeoff_time:
		_leave(false)
	else:
		var before := time
		show_at(minf(time + delta, takeoff_time))
		_sounds.step(before, time)


## Clears the board and starts. Only once.
func play() -> void:
	if _playing:
		return
	_playing = true
	_crew = RunState.who_played()
	var plan := FlightPlan.new(RunState.parts)
	for id: StringName in [&"propeller", &"horn"]:
		_is_fine[id] = plan.is_fine(id)
	_clear_board()
	_build()
	_sounds.begin_takeoff(plan, takeoff_time)
	Music.play_interlude()
	_holds = HOLD_FRAMES
	show_at(0.0)
	set_process(true)


## Whether it's on, until the board goes.
func is_playing() -> bool:
	return _playing and not _leaving


## Fades to the flight's map, at any time.
func skip() -> void:
	if not is_playing() or _skipping >= 0.0:
		return
	_skipping = 0.0
	_sounds.stop()
	_buttons.takes_taps = false
	_fade.modulate.a = 0.0
	_fade.show()


## The copter it shows, or null before it plays (for tests).
func copter() -> FlyingCopter:
	return _copter


## Puts everything where it is [param t] seconds in.
func show_at(t: float) -> void:
	time = t
	var share := t / takeoff_time
	var rise := pow(clampf((share - LIFTS_AT) / (1.0 - LIFTS_AT), 0.0, 1.0), 2.2)
	var revs := revs_at(share)
	# It shakes most just before it lets go of the ground.
	var shake := revs * (0.028 if share < LIFTS_AT else 0.011)
	var tilt := sin(t * 17.0) * 0.4 * shake
	if share > LIFTS_AT:
		tilt += 0.05 * smoothstep(LIFTS_AT, LIFTS_AT + 0.1, share)
	_copter.spin = pow(revs, 1.5) \
			* (FlightMoments.SPIN_FINE if _is_fine[&"propeller"] else FlightMoments.SPIN_SCRAP)
	var at := _ground + Vector3(sin(t * 61.0) * shake, rise * RISES + absf(sin(t * 47.0)) * shake * 0.6, 0.0)
	var down := smoothstep(0.0, 1.0, share / CAMERA_DOWN)
	_copter.transform = Transform3D(Basis(Vector3.BACK, tilt)
			* Basis(Vector3.UP, deg_to_rad(Flight.COPTER_TURN))
			* Basis.from_scale(Vector3.ONE * lerpf(_board_size, 1.0, down)), at)
	for i in _crew.size():
		_place_crew(i, share, t)
	_blow_dust(t, revs, rise)
	_place_camera(down)
	_show_honk(t, rise * RISES)
	_words.cover((share - CLOUDS_FROM) / (1.0 - CLOUDS_FROM))


## How far the propeller has got up to speed with [param share] of the takeoff gone, 0 to 1.
static func revs_at(share: float) -> float:
	return clampf((share - REVS_FROM) / (REVS_TO - REVS_FROM), 0.0, 1.0)


## Whether the crew's [param index]th is in their seat [param t] seconds in.
func _is_seated(index: int, t: float) -> bool:
	return t / takeoff_time >= BOARDS_AT[index] + BOARD_TAKES


## The crew's [param index]th, [param share] of the way through: waiting, in the air or seated.
func _place_crew(index: int, share: float, t: float) -> void:
	var player := _crew[index]
	var figure := _copter.crew_figure(player)
	if figure == null:
		return
	var seat := Transform3D(Basis(Vector3.UP, deg_to_rad(FlyingCopter.SEAT_TURN)), FlyingCopter.SEATS[index])
	var q := clampf((share - BOARDS_AT[index]) / BOARD_TAKES, 0.0, 1.0)
	var pose := ElfFigure.Pose.UP if q > 0.0 and q < 1.0 else ElfFigure.Pose.SIT
	if q < 1.0:
		# Facing us, then as they sit.
		var stand := _copter.transform.affine_inverse() \
				* Transform3D(Basis(Vector3.UP, PI), _ground + STANDS[index])
		seat = stand.interpolate_with(seat, smoothstep(0.0, 1.0, q))
		seat.origin.y += sin(PI * q) * JUMP_HEIGHT
	elif t - float(_waved_at.get(player, -INF)) < wave_time:
		pose = ElfFigure.Pose.WAVE
	figure.transform = seat.scaled_local(Vector3.ONE * FlyingCopter.CREW_SIZE)
	if figure.current_pose() != pose:
		figure.pose(pose)


## Dust along the ground, gone once it's up.
func _blow_dust(t: float, revs: float, rise: float) -> void:
	for i in PUFFS:
		var q := fposmod(t * 1.1 + float(i) / PUFFS, 1.0)
		var size := (0.16 + 0.2 * q) * smoothstep(0.0, 0.15, q) * (1.0 - smoothstep(0.5, 1.0, q)) \
				* revs * (1.0 - smoothstep(0.0, 0.5, rise))
		_puffs[i].visible = size > 0.01
		_puffs[i].position = _ground + Vector3((1.0 if i % 2 else -1.0) * lerpf(PUFF_NEAR, PUFF_FAR, q),
				q * 0.25, sin(i * 2.4) * 0.45)
		_puffs[i].scale = Vector3.ONE * maxf(size, 0.01)


## The camera [param down] of the way (0 to 1) from the board's view to the low one. Its lens
## widens as it nears, so the picture closes in evenly.
func _place_camera(down: float) -> void:
	var angle := lerpf(_from_pitch, pitch, down)
	var lens := lerpf(_from_fov, fov, down)
	var look := _from_look.lerp(_ground + Vector3.UP * look_height, down)
	var low_height := distance * 2.0 * tan(deg_to_rad(fov) * 0.5)
	var height := _from_height * pow(low_height / _from_height, down)
	var back := height * 0.5 / tan(deg_to_rad(lens) * 0.5)
	_camera.fov = lens
	_camera.basis = Basis(Vector3.RIGHT, -deg_to_rad(angle))
	_camera.position = look + _camera.basis.z * back
	_camera.near = maxf(back * 0.1, 0.05)
	# What the rig measures from its own far-off camera.
	if camera_rig:
		var environment := get_world_3d().environment
		if environment:
			environment.fog_depth_begin = back + camera_rig.fog_start_past_look
			environment.fog_depth_end = back + camera_rig.fog_end_past_look
		get_tree().set_group(&"suns", &"directional_shadow_max_distance", back + camera_rig.shadow_past_look)


## The horn's word, if it shows, beside a copter [param up] m off the ground: it goes with it,
## but doesn't shake.
func _show_honk(t: float, up: float) -> void:
	var shows := t >= _honk_from and t < _honk_until
	var fine: bool = _is_fine[&"horn"]
	var at := _camera.unproject_position(_ground + Vector3.UP * (HONK_UP + up)) + Vector2.RIGHT * HONK_RIGHT
	at.y = maxf(at.y, HONK_TOP)
	_words.show_word(("HONK!" if fine else "CLONK") if shows else "", at,
			FlightMoments.HONK_SIZE if fine else FlightMoments.CLONK_SIZE,
			FlightMoments.GOLD if fine else FlightMoments.BRASS, (t - _honk_from) * FlightLanding.AGE_A_SECOND)


func _can_play(player: int) -> bool:
	return is_playing() and _skipping < 0.0 and player in _crew and _is_seated(_crew.find(player), time)


func _hop(player: int) -> void:
	if _can_play(player):
		_copter.hop(player)


func _honk(player: int) -> void:
	if not _can_play(player):
		return
	_waved_at[player] = time
	# As in Flight: pressed again while the word shows, it stays.
	if time >= _honk_until:
		_honk_from = time
	_honk_until = time + honk_time
	_copter.sound_horn()
	honked.emit(player)


## Takes away all that isn't part of the show.
func _clear_board() -> void:
	var board := get_parent()
	# Not only hidden: they show themselves again when the window changes, and pause the game if
	# the phone is held upright.
	for controls in board.find_children("*", "TouchControls", true, false):
		controls.free()
	var sky_layer := day_sky.grade_canvas if day_sky else null
	for layer: CanvasLayer in board.find_children("*", "CanvasLayer", true, false):
		if layer != sky_layer:
			layer.hide()
			# The pause menu too, or Start would pause the game as well as skip.
			layer.process_mode = Node.PROCESS_MODE_DISABLED
	# The day may have ended early: it's sunset by now all the same.
	if day_sky:
		day_sky.time_of_day = 1.0
	for spawner: Node3D in board.find_children("*", "PestSpawner", true, false) \
			+ board.find_children("*", "ThiefSpawner", true, false):
		spawner.hide()
	for node in get_tree().get_nodes_in_group(&"players"):
		# What they carry goes with them.
		(node as Node3D).hide()
	for node in get_tree().get_nodes_in_group(Copter.GROUP):
		_ground = (node as Node3D).global_position
		_board_size = (node as Copter).size
		(node as Node3D).hide()
	for group: StringName in [&"characters", &"packages", PartCrate.GROUP]:
		for node in get_tree().get_nodes_in_group(group):
			var thing := node as Node3D
			if thing and thing.global_position.distance_to(_ground) < CLEAR_ROUND:
				thing.hide()
	# The low camera stands where the nearest one is.
	for home: Node3D in board.find_children("*", "Home", true, false):
		if home.global_position.distance_to(_ground) < CLEAR_ROUND:
			home.hide()


func _build() -> void:
	# In the board's own directions, whatever this node is under.
	top_level = true
	transform = Transform3D.IDENTITY
	_copter = FlyingCopter.new()
	_copter.name = "FlyingCopter"
	add_child(_copter)
	_copter.setup(RunState.parts, _crew)
	for i in PUFFS:
		var puff := Node3D.new()
		for ball in PUFF_BALLS:
			var part := ToyPart.ball(ball.w, PUFF_COLOR, Vector3(ball.x, ball.y, ball.z), Vector3.ONE, 0.12)
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			puff.add_child(part)
		add_child(puff)
		_puffs.append(puff)
	_from_pitch = pitch
	_from_look = _ground + Vector3.UP * look_height
	_from_fov = fov
	_from_height = distance * 2.0 * tan(deg_to_rad(fov) * 0.5)
	if camera_rig:
		camera_rig.process_mode = Node.PROCESS_MODE_DISABLED
		_from_pitch = camera_rig.pitch
		_from_look = camera_rig.look_point()
		_from_fov = camera_rig.fov
		_from_height = camera_rig.view_distance() * 2.0 * tan(deg_to_rad(camera_rig.fov) * 0.5)
	_camera = Camera3D.new()
	_camera.name = "LowCamera"
	add_child(_camera)
	_camera.make_current()
	_words = FlightWords.new()
	_words.name = "Words"
	_words.layer = LAYER
	_words.shows_miles = false
	add_child(_words)
	var top := CanvasLayer.new()
	top.name = "Top"
	# Over the buttons' ">>" too.
	top.layer = LAYER + 2
	add_child(top)
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = MapBackdrop.SKY
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.hide()
	top.add_child(_fade)
	# Only now, so its presses are the takeoff's, and the ">>" isn't there all week.
	_buttons = FlightButtons.new()
	_buttons.name = "Buttons"
	_buttons.skip_layer = LAYER + 1
	add_child(_buttons)
	_buttons.setup(_crew)
	_buttons.grabbed.connect(_hop)
	_buttons.used.connect(_honk)
	_buttons.skipped.connect(skip)
	_sounds = FlightSounds.new()
	_sounds.name = "Sounds"
	add_child(_sounds)
	honked.connect(_sounds.sound_horn.unbind(1))


func _leave(to_map: bool) -> void:
	set_process(false)
	_leaving = true
	left.emit(to_map)
	if not change_scene:
		return
	var flight := (load(FLIGHT) as PackedScene).instantiate() as Flight
	flight.starts_on_map = to_map
	get_tree().change_scene_to_node(flight)
