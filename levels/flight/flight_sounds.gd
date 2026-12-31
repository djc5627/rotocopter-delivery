class_name FlightSounds
extends Node
## What's heard of the takeoff and the flight: the engine's loop (a kettle's for a scrap one),
## and each moment's and landing's own sounds, through Sfx. It also ends the flight's tune
## (Music.play_interlude()) as the copter hits the ground.
##
## The Takeoff and the Flight each have one of their own. begin_takeoff() or begin_flight()
## works out when everything sounds, from the same constants the movement uses, and the clock
## calls step() for each frame. A time that's only looked at (show_at()) is never heard.
##
## stop() is for a skip: the loop and the tune fade, and nothing more is played.

const ENGINE := preload("res://common/audio/loops/engine_loop.wav")
const KETTLE := preload("res://common/audio/loops/kettle_loop.wav")
## A sound this late, after a frame that took long, is left out (s).
const LATEST := 0.5
## A loop quieter than this share isn't played.
const SILENT := 0.001


## A sound that plays once, at its own time.
class Cue:
	## When (s).
	var at: float
	## One of Sfx.SOUNDS.
	var id: StringName


	func _init(new_at: float, new_id: StringName) -> void:
		at = new_at
		id = new_id


## How loud the engine's loop is at its loudest (dB). It's under everything for the whole flight.
@export_range(-60.0, 6.0, 0.5) var loop_db := -10.0
## How high it plays as it starts up and as it has wound down, 1 as recorded.
@export_range(0.1, 2.0, 0.01) var start_pitch := 0.6
@export_range(0.1, 2.0, 0.01) var end_pitch := 0.5
## How much higher the fine engine hums at the top of its climb, as a share.
@export_range(0.0, 1.0, 0.01) var hum_rise := 0.12
## How long the loop takes to cut out, and the kettle to catch again (s).
@export_range(0.01, 1.0, 0.01) var cut_time := 0.06
@export_range(0.01, 1.0, 0.01) var catch_time := 0.25
## How long it takes to fade at a skip (s): less than Takeoff.skip_fade_time, or the scene goes
## before it's done.
@export_range(0.01, 1.0, 0.01) var stop_time := 0.1
## How long the tune takes to fade out (s).
@export_range(0.01, 3.0, 0.01) var tune_fade_time := 0.15
## Between the cowbell's two clonks in its own moment (s). More than the sound's gap in Sfx.
@export_range(0.05, 2.0, 0.01) var clonk_gap := 0.35

var _plan: FlightPlan
var _cues: Array[Cue] = []
## How long the takeoff is, or 0 for the flight (s).
var _takeoff_time := 0.0
## When the tune ends, the engine stops, and how long it takes to (s).
var _tune_ends := INF
var _engine_ends := INF
var _engine_ending := 0.0
## How loud the loop is now, 0 to 1 of loop_db.
var _level := 0.0
var _stopped := false
var _loop := AudioStreamPlayer.new()


func _init() -> void:
	_loop.name = "Loop"
	add_child(_loop)


## Only for the fade: the rest goes by step().
func _process(delta: float) -> void:
	if _stopped and _level > 0.0:
		_set_loop(move_toward(_level, 0.0, delta / stop_time), _loop.pitch_scale)


## Gets ready for a takeoff [param length] s long, by the copter of [param plan].
func begin_takeoff(plan: FlightPlan, length: float) -> void:
	_reset(plan)
	_takeoff_time = length
	_add(Takeoff.REVS_FROM * length, &"flight_start")


## Gets ready for the flight of [param plan].
func begin_flight(plan: FlightPlan) -> void:
	_reset(plan)
	_add_wheels()
	_add_engine()
	_add_propeller()
	_add_horn()
	_add_landing()


## Plays what comes after [param from] and up to [param to] (s), and has the loop as it is then.
func step(from: float, to: float) -> void:
	if _stopped:
		return
	for cue in _cues:
		if cue.at > from and cue.at <= to and to - cue.at < LATEST:
			Sfx.play(cue.id)
	if _tune_ends > from and _tune_ends <= to:
		Music.fade_interlude(tune_fade_time)
	_set_loop(_level_at(to), _pitch_at(to))


## Fades the loop and the tune, and plays nothing more.
func stop() -> void:
	_stopped = true
	Music.fade_interlude(tune_fade_time)


## Sounds the copter's horn, or its cowbell, for one of the crew.
func sound_horn() -> void:
	Sfx.play(_horn())


## The sounds still to come and gone, in no order (for tests).
func cues() -> Array[Cue]:
	return _cues


## The engine's player (for tests).
func loop() -> AudioStreamPlayer:
	return _loop


func _reset(plan: FlightPlan) -> void:
	_plan = plan
	_cues.clear()
	_takeoff_time = 0.0
	_tune_ends = INF
	_engine_ends = INF
	_stopped = false
	_loop.stop()
	_loop.stream = ENGINE if plan.is_fine(&"engine") else KETTLE
	_level = 0.0


func _add(at: float, id: StringName) -> void:
	_cues.append(Cue.new(at, id))


func _horn() -> StringName:
	return &"flight_honk" if _plan.is_fine(&"horn") else &"flight_clonk"


## When the movement of [param phase]'s moment is [param a] of the way through (s).
func _in_moment(phase: FlightPlan.Phase, a: float) -> float:
	return _in_phase(phase, FlightMoments.share_when(a))


## When [param share] of [param phase] has gone (s).
func _in_phase(phase: FlightPlan.Phase, share: float) -> float:
	return lerpf(_plan.start_of(phase), _plan.start_of(phase + 1 as FlightPlan.Phase), share)


func _add_wheels() -> void:
	var fine := _plan.is_fine(&"wheels")
	for a in FlightMoments.dips_at() if fine else FlightMoments.lid_hits_at():
		_add(_in_moment(FlightPlan.Phase.WHEELS, a), &"tree_skip" if fine else &"lid_clatter")


func _add_engine() -> void:
	if _plan.is_fine(&"engine"):
		return
	for i in FlightMoments.DROPS:
		_add(_drop_at(i), &"kettle_cut")


func _add_propeller() -> void:
	if _plan.is_fine(&"propeller"):
		_add(_in_moment(FlightPlan.Phase.PROPELLER, FlightMoments.LOOP_FROM), &"loop_the_loop")
		return
	for a: float in [FlightMoments.FLIPS_AT, FlightMoments.FLIPS_BACK]:
		_add(_in_moment(FlightPlan.Phase.PROPELLER, a), &"umbrella_flip")


func _add_horn() -> void:
	if _plan.is_fine(&"horn"):
		_add(_in_moment(FlightPlan.Phase.HORN, FlightMoments.HONK_FROM), _horn())
		_add(_in_moment(FlightPlan.Phase.HORN, FlightMoments.BIRDS_LEAVE), &"birds_scatter")
		return
	var clonks := _in_moment(FlightPlan.Phase.HORN, 0.0)
	_add(clonks, _horn())
	_add(clonks + clonk_gap, _horn())
	for i in FlightMoments.BIRDS:
		_add(_in_moment(FlightPlan.Phase.HORN, FlightMoments.lands_at(i)), &"birds_land")


func _add_landing() -> void:
	const LANDING := FlightPlan.Phase.LANDING
	var hit := _in_phase(LANDING, FlightLanding.hits_at(_plan.landing()))
	_tune_ends = hit
	_engine_ends = hit
	_engine_ending = cut_time
	match _plan.landing():
		FlightPlan.Landing.SOFT:
			var bits := _in_phase(LANDING, FlightLanding.SOFT_BITS)
			_add(hit, &"soft_landing")
			_add(bits, &"copter_falls_apart")
			# It winds down as the propeller does.
			_engine_ending = bits - hit
		FlightPlan.Landing.BOUNCY:
			var sounds: Array[StringName] = [&"copter_bounce", &"copter_bounce_2", &"copter_bounce_3"]
			for i in sounds.size():
				_add(_in_phase(LANDING, FlightLanding.BOUNCES[i]), sounds[i])
			_add(_in_phase(LANDING, FlightLanding.BOUNCY_BITS), &"copter_falls_apart")
			var comes_off := FlightLanding.lost_parts(_plan).find(&"engine")
			_engine_ends = _in_phase(LANDING, FlightLanding.BOUNCES[comes_off] if comes_off >= 0
					else FlightLanding.BOUNCY_BITS)
		FlightPlan.Landing.CRASH:
			# Its debris is in it.
			_add(hit, &"copter_crash")


## When the scrap engine's [param i]th drop starts (s).
func _drop_at(i: int) -> float:
	return _in_moment(FlightPlan.Phase.ENGINE, float(i) / FlightMoments.DROPS)


## How loud the loop is [param t] seconds in, 0 to 1.
func _level_at(t: float) -> float:
	if _takeoff_time > 0.0:
		return Takeoff.revs_at(t / _takeoff_time)
	var level := 1.0 - clampf((t - _engine_ends) / _engine_ending, 0.0, 1.0)
	if _plan.is_fine(&"engine"):
		return level
	for i in FlightMoments.DROPS:
		var cuts := _drop_at(i)
		var catches := _in_moment(FlightPlan.Phase.ENGINE, (i + FlightMoments.DROP_FALLS) / FlightMoments.DROPS)
		if t >= catches:
			level *= minf((t - catches) / catch_time, 1.0)
		elif t >= cuts:
			level *= 1.0 - minf((t - cuts) / cut_time, 1.0)
	return level


## How high the loop plays [param t] seconds in, 1 as recorded.
func _pitch_at(t: float) -> float:
	if _takeoff_time > 0.0:
		return lerpf(start_pitch, 1.0, Takeoff.revs_at(t / _takeoff_time))
	if _plan.landing() == FlightPlan.Landing.SOFT and t > _engine_ends:
		return lerpf(1.0, end_pitch, clampf((t - _engine_ends) / _engine_ending, 0.0, 1.0))
	if _plan.is_fine(&"engine") and _plan.phase_at(t) == FlightPlan.Phase.ENGINE:
		return 1.0 + hum_rise * FlightMoments.climbed(FlightMoments.through(_plan.share_at(t)))
	return 1.0


func _set_loop(level: float, pitch: float) -> void:
	_level = level
	if level <= SILENT:
		_loop.stop()
		return
	_loop.volume_db = loop_db + linear_to_db(level)
	_loop.pitch_scale = pitch
	if not _loop.playing:
		_loop.play()
