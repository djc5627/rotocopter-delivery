class_name FlightLanding
extends Node3D
## How the flight comes down, by its fine parts (FlightPlan.Landing): softly, and then to
## bits; bouncing, with a part lost at each bounce; or with a BOOM. And the place it comes
## down at: a sign with the miles, and the marsh's pools if they've got that far.
##
## land() is the copter's movement alone, worked out from the time, like
## FlightMoments.motion_at(). What can't be worked out, as a part coming off, is a Cue: the
## Flight puts the copter where it was at that very time and plays it, so a landing looks the
## same however long the frames are. Nothing here goes back: that takes begin() again, with a
## new copter. Movements were agreed in a mock (docs/project/specs/copter_flight/).

## All these times are shares of the landing. The ground has stopped going by at STOPS.
const STOPS := 0.5
## Soft: when it touches down, the crew hop off, and it falls to bits.
const SOFT_HIT := 0.42
const SOFT_OFF := 0.54
const SOFT_BITS := 0.72
## Bouncy: each time it hits the ground, and how high it goes after each but the last (m).
const BOUNCES: Array[float] = [0.3, 0.46, 0.58, 0.66]
const BOUNCE_HEIGHTS: Array[float] = [1.6, 0.8, 0.3]
const BOUNCY_OFF := 0.72
const BOUNCY_BITS := 0.75
const CRASH_HIT := 0.34
## Times worth drawing ahead: between them, everything a landing has to show.
const AHEAD: Dictionary[FlightPlan.Landing, Array] = {
	FlightPlan.Landing.SOFT: [0.5, 0.69, 0.76, 0.8],
	FlightPlan.Landing.BOUNCY: [0.31, 0.47, 0.6, 0.78],
	FlightPlan.Landing.CRASH: [0.1, 0.35, 0.42, 0.62, 0.8],
}

## How hard the parts are thrown as it falls to bits (FlyingCopter.fall_apart()), and by a
## bounce.
const SOFT_POWER := 0.62
const BOUNCY_POWER := 0.5
const CRASH_POWER := 1.35
const BOUNCE_POWER := 0.8
## How much lower the copter sits once its wheels are gone (m).
const BELLY := 0.42

## Where the crew end up, along from the copter (m), front seat first; how far in front of
## it, clear of the pieces; how high they hop there; and how far they're turned from facing
## us, towards each other (degrees).
const SPOTS: Dictionary[FlightPlan.Landing, Array] = {
	FlightPlan.Landing.SOFT: [2.87, -2.67],
	FlightPlan.Landing.BOUNCY: [3.07, -2.87],
	FlightPlan.Landing.CRASH: [1.05, -1.15],
}
const CREW_FRONT := 1.1
const HOP_HEIGHTS: Array[float] = [0.87, 0.87]
const FACES_IN := 14.0
## How long the hop off takes (s).
const HOP_TIME := 0.45
## After the BOOM: when the crew show again, and hop out of the smoke (s).
const CREW_BACK := 1.35
const CREW_HOP := 1.45
## When the first of them coughs, and for how long (s).
const COUGH := 2.2
const COUGH_TIME := 1.4

## The flash of the BOOM (s).
const FLASH_TIME := 0.16
## A word's age is a share of a moment of 4 s (FlightWords.pop_time).
const AGE_A_SECOND := 0.25
## How much sooner dust is gone than smoke.
const DUST_HASTE := 1.7
const DUST := Color("efe4d0")
const SMOKE := Color("5a525e")
const FIRE := Color("ff9d3c")
const SPARK := Color("ffe08a")
const SHADOW := Color("68a463")
## The sign: how far past where the copter stops, and behind it (m).
const SIGN_AT := Vector3(4.5, 0.0, -0.7)
const SIGN_FONT := preload("res://ui/flight/fonts/berkshire_swash.ttf")
const WATER := Color("57adb8")
const MUD := Color("6b7a45")
const LILY := Color("9fdc62")
const REED := Color("5f8f3e")
const CATTAIL := Color("7a4a2c")
## The pools: along from the sign, towards us (m), and how big.
const POOLS: Array[Vector3] = [Vector3(1.55, 1.7, 0.95), Vector3(3.3, 0.35, 1.1), Vector3(5.1, 2.1, 1.15),
		Vector3(7.0, 0.5, 1.2)]


## Something that happens once, at its own time.
class Cue:
	## When (s from the start of the landing).
	var at: float
	var what: Callable


	func _init(new_at: float, new_what: Callable) -> void:
		at = new_at
		what = new_what


var kind := FlightPlan.Landing.SOFT
## The parts a bouncy landing loses, one for each bounce.
var lost: Array[StringName] = []

var _copter: FlyingCopter
var _length := 6.0
var _cues: Array[Cue] = []
var _played := 0
## When each loose piece came off (s).
var _left_at: Dictionary[StringName, float] = {}
## Where each bounce was, and the wreck (m along X).
var _bounced: Array[float] = []
var _wreck := 0.0
## The crew once they're off, front seat first, and where each left from; when that was (s),
## and where the copter was (m along X).
var _crew: Array[ElfFigure] = []
var _seats: Array[Transform3D] = []
var _off_at := 0.0
var _off_from := 0.0

var _dust: Array[Node3D] = []
var _smoke: Array[Node3D] = []
var _fire: Array[Node3D] = []
var _sparks: Array[Node3D] = []
var _shadow: ToyPart
var _place := Node3D.new()
var _marsh: Node3D
var _sign_text := Label3D.new()


## Everything is made up front: nothing should be built in the middle of the flight.
func _ready() -> void:
	_dust = _add_puffs(18, DUST)
	_smoke = _add_puffs(16, SMOKE)
	_fire = _add_puffs(10, FIRE)
	_sparks = _add_puffs(7, SPARK)
	_shadow = ToyPart.ball(1.0, SHADOW, Vector3.ZERO, Vector3.ONE, 0.0)
	_shadow.hide()
	add_child(_shadow)
	add_child(_place)
	_place.add_child(_make_sign())
	_marsh = _make_marsh()
	_place.add_child(_marsh)


## Gets ready for the landing of [param plan] by a new [param copter], [param length] s long.
## It stops at [param stops_at] (m along X), and [param from] miles were flown in the weeks
## before.
func begin(plan: FlightPlan, copter: FlyingCopter, length: float, stops_at: float, from: int) -> void:
	kind = plan.landing()
	_copter = copter
	_length = length
	for figure in _crew:
		if is_instance_valid(figure):
			figure.free()
	_crew.clear()
	_seats.clear()
	_left_at.clear()
	_bounced.clear()
	_cues.clear()
	_played = 0
	lost = lost_parts(plan)
	match kind:
		FlightPlan.Landing.SOFT:
			_add_cue(SOFT_OFF, _crew_off)
			_add_cue(SOFT_BITS, _fall_apart.bind(SOFT_POWER))
		FlightPlan.Landing.BOUNCY:
			for i in lost.size():
				_add_cue(BOUNCES[i], _bounce.bind(lost[i]))
			_add_cue(BOUNCY_OFF, _crew_off)
			_add_cue(BOUNCY_BITS, _fall_apart.bind(BOUNCY_POWER))
		FlightPlan.Landing.CRASH:
			_add_cue(CRASH_HIT, _crew_off)
			_add_cue(CRASH_HIT, _fall_apart.bind(CRASH_POWER))
	var total := from + plan.miles
	_place.position = Vector3(stops_at, 0.0, 0.0) + SIGN_AT
	_sign_text.text = "The marsh!" if from < MilesFlown.MARSH and total >= MilesFlown.MARSH \
			else "%d miles" % plan.miles
	_marsh.visible = total >= MilesFlown.MARSH


## The parts [param plan]'s landing loses as it bounces, in order: scrap ones first.
static func lost_parts(plan: FlightPlan) -> Array[StringName]:
	var order: Array[StringName] = []
	if plan.landing() != FlightPlan.Landing.BOUNCY:
		return order
	for fine: bool in [false, true]:
		for part in CopterBook.book().parts:
			if plan.is_fine(part.id) == fine:
				order.append(part.id)
	return order.slice(0, BOUNCE_HEIGHTS.size())


## The next cue up to [param seconds] in, or null if there's none left. play() it before
## asking again.
func next_cue(seconds: float) -> Cue:
	return _cues[_played] if _played < _cues.size() and _cues[_played].at <= seconds else null


## Plays the next cue. The copter must be where it is at that time.
func play() -> void:
	var cue := _cues[_played]
	_played += 1
	cue.what.call(cue.at)


## Whether anything has happened after [param seconds] in: too late to show that time.
func is_past(seconds: float) -> bool:
	return _played > 0 and _cues[_played - 1].at > seconds


## Whether the crew are off the copter.
func is_crew_off() -> bool:
	return not _crew.is_empty()


## What the sign says (for tests).
func sign_text() -> String:
	return _sign_text.text


## Whether the pools are there (for tests).
func has_marsh() -> bool:
	return _marsh.visible


## The crew once they're off, front seat first (for tests).
func crew() -> Array[ElfFigure]:
	return _crew


## Turns [param motion], the copter flying on, into the landing [param share] of it in, at
## [param t] s of the flight. [param seconds] is the share in s. [param losing] is
## lost_parts().
static func land(motion: FlightMoments.Motion, landing: FlightPlan.Landing, share: float, seconds: float,
		t: float, losing: Array[StringName]) -> void:
	var to_seconds := seconds / share if share > 0.0 else 0.0
	match landing:
		FlightPlan.Landing.SOFT:
			_land_softly(motion, share, to_seconds)
		FlightPlan.Landing.BOUNCY:
			_land_bouncing(motion, share, to_seconds, losing.find(&"wheels"))
		FlightPlan.Landing.CRASH:
			_crash(motion, share, to_seconds, t)


## When the copter stops going along, if it's before the ground does (a share of the landing).
static func stops_dead_at(landing: FlightPlan.Landing) -> float:
	return CRASH_HIT if landing == FlightPlan.Landing.CRASH else STOPS


## When the copter first hits the ground (a share of the landing).
static func hits_at(landing: FlightPlan.Landing) -> float:
	match landing:
		FlightPlan.Landing.SOFT:
			return SOFT_HIT
		FlightPlan.Landing.BOUNCY:
			return BOUNCES[0]
	return CRASH_HIT


static func _land_softly(motion: FlightMoments.Motion, share: float, to_seconds: float) -> void:
	var down := minf(share / SOFT_HIT, 1.0)
	motion.height *= 1.0 - _ease(down)
	motion.tilt = motion.tilt * (1.0 - down) + _bump(down) * 0.06
	motion.spin = lerpf(motion.spin, 0.6, _ease((share - SOFT_HIT) / (SOFT_BITS - SOFT_HIT)))
	if share > SOFT_HIT and share < 0.62:
		_say(motion, "Perfect landing!", Vector2(1.95, 5.55), 60, FlightMoments.GOLD, (share - SOFT_HIT) * to_seconds)
	elif share > 0.66 and share < SOFT_BITS:
		_say(motion, "creak...", Vector2(0.4, 3.75), 38, FlightMoments.BRASS, (share - 0.66) * to_seconds)
	var after := (share - SOFT_BITS) * to_seconds
	if after > 0.15 and after < 1.6:
		_say(motion, "...clunk", Vector2(0.0, 3.4), 46, FlightMoments.BRASS, after - 0.15)
	# It strains, just before it goes.
	motion.tilt += sin(share * to_seconds * 40.0) * 0.025 * _ease((share - 0.66) / 0.02)


## [param wheels] is which bounce loses the wheels, or -1.
static func _land_bouncing(motion: FlightMoments.Motion, share: float, to_seconds: float, wheels: int) -> void:
	var first := BOUNCES[0]
	if share < first:
		var down := share / first
		motion.height *= 1.0 - pow(down, 1.6)
		motion.tilt = motion.tilt * (1.0 - down) - 0.08 * down
		return
	motion.height = 0.0
	motion.hands_up = true
	motion.spin *= 1.0 - 0.8 * _ease((share - first) / (BOUNCY_BITS - first))
	var fades := 1.0 - 0.85 * _ease((share - first) / (BOUNCY_OFF - first))
	motion.tilt = -0.08 * exp(-(share - first) * 40.0) + sin((share - first) * 70.0) * 0.1 * fades
	for i in BOUNCE_HEIGHTS.size():
		var gone := (share - BOUNCES[i]) / (BOUNCES[i + 1] - BOUNCES[i])
		if gone < 0.0 or gone >= 1.0:
			continue
		motion.height = _bump(gone) * BOUNCE_HEIGHTS[i]
		motion.shake = 0.06 * exp(-gone * 6.0)
		_say(motion, ["BOING", "Boing", "boing"][i], Vector2(2.75, 3.3 - i * 0.3), [70, 54, 40][i],
				FlightMoments.BRIGHT, gone * (BOUNCES[i + 1] - BOUNCES[i]) * to_seconds)
	if wheels >= 0:
		motion.height -= BELLY * _ease((share - BOUNCES[wheels]) / 0.06)


static func _crash(motion: FlightMoments.Motion, share: float, to_seconds: float, t: float) -> void:
	if share < CRASH_HIT:
		var down := share / CRASH_HIT
		motion.height = motion.height * (1.0 - down * down) + sin(down * 9.0) * 0.27 * (1.0 - pow(down, 4.0))
		motion.tilt = motion.tilt * (1.0 - down) - 0.5 * down - sin(t * 13.0) * 0.14 * minf(down * 4.0, 1.0)
		motion.spin *= 0.5
		motion.flipped = down > 0.5
		motion.hands_up = fposmod(t * 4.5, 1.0) < 0.7
		_say(motion, "AAAAAA!", Vector2(4.0, 2.4), 68, FlightMoments.BRIGHT, share * to_seconds)
		motion.word_scale = 0.65 + 0.35 * down
		return
	var after := (share - CRASH_HIT) * to_seconds
	motion.height = 0.0
	motion.tilt = -0.5
	motion.flash = 1.0 - after / FLASH_TIME
	motion.shake = 0.16 * exp(-after * 5.0)
	if after < 1.3:
		_say(motion, "BOOM", Vector2(0.27, 3.0), 118, FlightMoments.GOLD, after)
	elif after > COUGH and after < COUGH + COUGH_TIME:
		_say(motion, "cough", Vector2(2.3, 2.1), 38, FlightMoments.BRASS, after - COUGH)


static func _say(motion: FlightMoments.Motion, word: String, above_ground: Vector2, size: int,
		colors: Array[Color], age: float) -> void:
	motion.word = word
	motion.word_at = above_ground
	motion.word_size = size
	motion.word_colors = colors
	motion.word_age = age * AGE_A_SECOND
	# "AAAAAA!" goes down with them; the rest stay put.
	motion.word_stays = word != "AAAAAA!"


## Puts the pieces, the crew, the smoke and the shadow where they are [param seconds] into
## the landing. [param t] is the flight's time, and [param frame] the copter's upright,
## tipped place.
func show_landing(seconds: float, t: float, frame: Transform3D) -> void:
	hide_all()
	if seconds < 0.0:
		return
	for id in _left_at:
		_copter.age_loose(id, seconds - _left_at[id])
	_show_shadow(seconds, frame)
	_place_crew(seconds)
	for i in _bounced.size():
		_puff(_dust, i * 6, 6, _bounced[i], 0.08, (seconds - BOUNCES[i] * _length) * DUST_HASTE, 0.5)
	if kind == FlightPlan.Landing.CRASH:
		if _left_at.is_empty():
			_trail_smoke(seconds, t, frame)
		else:
			var after := seconds - CRASH_HIT * _length
			_puff(_smoke, 0, 16, _wreck, 0.67, after, 1.4)
			_puff(_fire, 0, 10, _wreck + 0.13, 0.6, after * 1.5, 1.0)
			_puff(_sparks, 0, 7, _wreck, 0.6, after * 2.0, 0.75)
	elif kind == FlightPlan.Landing.SOFT and not _left_at.is_empty():
		_puff(_dust, 0, 9, _wreck, 0.27, (seconds - SOFT_BITS * _length) * DUST_HASTE, 0.65)


func hide_all() -> void:
	_shadow.hide()
	for thing: Node3D in _dust + _smoke + _fire + _sparks:
		thing.hide()


func _add_cue(share: float, what: Callable) -> void:
	_cues.append(Cue.new(share * _length, what))


func _bounce(at: float, id: StringName) -> void:
	_bounced.append(_copter_x())
	_drop([id], at, _copter.drop_part.bind(id, BOUNCE_POWER))


func _fall_apart(at: float, power: float) -> void:
	_wreck = _copter_x()
	var all: Array[StringName] = [FlyingCopter.FRAME]
	for part in CopterBook.book().parts:
		all.append(part.id)
	_drop(all.filter(func(id: StringName) -> bool: return not _copter.is_loose(id)), at,
			_copter.fall_apart.bind(power))


func _drop(ids: Array, at: float, how: Callable) -> void:
	how.call()
	for id: StringName in ids:
		_left_at[id] = at


func _crew_off(at: float) -> void:
	_off_at = at
	_off_from = _copter_x()
	var off := _copter.take_crew_off()
	var players := off.keys()
	players.sort()
	for player: int in players:
		_crew.append(off[player])
		_seats.append(off[player].transform)
	if kind == FlightPlan.Landing.CRASH:
		_copter.soot()


## From their seats to their spots in one hop, facing us. After a crash they come out of the
## smoke instead.
func _place_crew(seconds: float) -> void:
	var crash := kind == FlightPlan.Landing.CRASH
	var after := seconds - _off_at
	for i in _crew.size():
		var inwards := deg_to_rad(FACES_IN) * (-1.0 if i == 0 else 1.0)
		var basis := Basis(Vector3.UP, PI + inwards).scaled(Vector3.ONE * FlyingCopter.CREW_SIZE)
		var spot := Vector3(_off_from + float(SPOTS[kind][i]), 0.0, CREW_FRONT)
		var gone := (after - CREW_HOP - i * 0.12) / HOP_TIME if crash else after / HOP_TIME
		var q := _ease(gone)
		var from := _seats[i]
		if crash:
			from = Transform3D(basis, Vector3(_off_from + float(SPOTS[kind][i]) * 0.4, 0.0, 0.3))
		var place := from.interpolate_with(Transform3D(basis, spot), q)
		place.origin.y += _bump(gone) * HOP_HEIGHTS[i]
		_crew[i].transform = place
		_crew[i].visible = not crash or after > CREW_BACK
		_hold(_crew[i], _crew_pose(i, after, gone))


## Where the copter is along X, however it's tipped.
func _copter_x() -> float:
	return (_copter.transform * (Vector3.UP * Flight.COPTER_MIDDLE)).x


func _crew_pose(i: int, after: float, hopped: float) -> ElfFigure.Pose:
	var up := false
	match kind:
		FlightPlan.Landing.SOFT:
			# Hands up at a perfect landing, till it has all come down.
			up = hopped > 0.3 and after < (SOFT_BITS - SOFT_OFF) * _length + 0.5
		FlightPlan.Landing.BOUNCY:
			up = hopped < 1.0 or (i == 0 and after < 0.18 * _length)
		FlightPlan.Landing.CRASH:
			up = hopped > 0.0 and hopped < 1.0 or (i == 0 and after > COUGH + COUGH_TIME)
	return ElfFigure.Pose.UP if up else ElfFigure.Pose.SIT


func _hold(figure: ElfFigure, pose: ElfFigure.Pose) -> void:
	if figure.current_pose() != pose:
		figure.pose(pose)


## Under the copter from when it starts down till it's in bits.
func _show_shadow(seconds: float, frame: Transform3D) -> void:
	var size := smoothstep(0.0, 0.3, seconds) * clampf(1.0 - frame.origin.y / 4.5, 0.0, 1.0) * 1.45
	if _left_at.has(FlyingCopter.FRAME):
		size *= 1.0 - _ease((seconds - _left_at[FlyingCopter.FRAME]) / 0.3)
	_shadow.visible = size > 0.05
	_shadow.position = Vector3(frame.origin.x, 0.015, 0.0)
	_shadow.scale = Vector3(size, 0.012, size * 0.75)


func _trail_smoke(seconds: float, t: float, frame: Transform3D) -> void:
	var much := smoothstep(0.0, 0.4, seconds)
	var kettle := frame * Vector3(-0.7, 1.4, -0.4)
	for i in 9:
		var q := fposmod(t * 1.1 + i / 9.0, 1.0)
		var size := (0.14 + q * 0.34) * (1.0 - smoothstep(0.65, 1.0, q)) * much
		_smoke[i].visible = size > 0.01
		_smoke[i].position = kettle + Vector3(-q * 3.2, q * 1.7 + sin(i * 9.0) * 0.12, 0.0)
		_smoke[i].scale = Vector3.ONE * maxf(size, 0.01)


## Shows [param count] of [param puffs] from the one at [param first], [param age] s after
## they burst out at [param x] m along and [param up] m up, [param size] m or so apart.
func _puff(puffs: Array[Node3D], first: int, count: int, x: float, up: float, age: float, size: float) -> void:
	if age < 0.0 or age > 2.0:
		return
	var out := 1.0 - exp(-age * 5.0)
	for i in count:
		var round_it := i / float(count) * TAU + _noise(i) * 2.0
		var reach := size * out * (0.4 + _noise(i + 9))
		# They swell and then shrink away, some sooner: a toy's smoke can't fade.
		var gone := smoothstep(0.7 + _noise(i + 4) * 0.5, 2.0, age)
		var radius := size * 0.34 * (0.5 + 0.5 * out) * (1.0 + age * 0.4) * (1.0 - gone)
		var puff := puffs[first + i]
		puff.visible = radius > 0.01
		puff.scale = Vector3.ONE * maxf(radius, 0.01)
		puff.position = Vector3(x + cos(round_it) * reach * 1.5,
				maxf(up + sin(round_it) * reach * 0.8 + age * 0.24, radius * 0.4),
				0.35 + (_noise(i + 6) - 0.5) * size * 0.6)


func _add_puffs(count: int, color: Color) -> Array[Node3D]:
	var puffs: Array[Node3D] = []
	for i in count:
		var puff := ToyPart.ball(1.0, color, Vector3.ZERO, Vector3.ONE, 0.12)
		puff.hide()
		add_child(puff)
		puffs.append(puff)
	return puffs


## Two rough boards on a post, with the words painted on.
func _make_sign() -> Node3D:
	var board := ToyModel.new()
	board.name = "Sign"
	RoughWood.add_post(board, Vector3.ZERO, 2.15, 0.1, Vector3(0.0, 0.0, 2.0), false)
	var planks := Node3D.new()
	planks.position = Vector3(0.0, 1.62, 0.13)
	# Laid flat they face up: this stands them up, facing us.
	planks.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	RoughWood.add_plank(planks, 1, Vector3(2.35, 0.09, 0.42), Vector3(0.03, 0.0, -0.215), 0.14)
	RoughWood.add_plank(planks, 4, Vector3(2.3, 0.09, 0.42), Vector3(-0.03, 0.0, 0.215), 0.14)
	board.add_child(planks)
	_sign_text.font = SIGN_FONT
	_sign_text.font_size = 96
	_sign_text.pixel_size = 0.0051
	_sign_text.modulate = Color("fff3d6")
	_sign_text.outline_size = 22
	_sign_text.outline_modulate = Color("4a2f22")
	_sign_text.position = Vector3(0.0, 1.63, 0.24)
	board.add_child(_sign_text)
	board.rotation_degrees.z = 2.5
	return board


## Round pools with lily pads, and reeds round them.
func _make_marsh() -> Node3D:
	var marsh := ToyModel.new()
	marsh.name = "Marsh"
	for i in POOLS.size():
		var big := POOLS[i].z
		var pool := Node3D.new()
		pool.position = Vector3(POOLS[i].x, 0.0, POOLS[i].y)
		pool.add_child(ToyPart.ball(big * 1.12, MUD, Vector3.ZERO, Vector3(1.0, 0.03, 1.0), 0.0))
		pool.add_child(ToyPart.ball(big, WATER, Vector3(0.0, 0.02, 0.0), Vector3(1.0, 0.03, 1.0), 0.0))
		for pad in 2:
			var turn := i * 1.7 + pad * 2.6
			pool.add_child(ToyPart.ball(0.2 - pad * 0.04, LILY, Vector3(cos(turn) * big * 0.5, 0.045,
					sin(turn) * big * 0.5), Vector3(1.0, 0.12, 1.0), 0.0))
		for reed in 3:
			var at := Vector3((reed - 1) * 0.17 - big * 0.6, 0.0, -big * 0.8 + absf(reed - 1.0) * 0.1)
			var tall := 0.75 + _noise(i * 3 + reed) * 0.4
			var top := at + Vector3((reed - 1) * 0.12, tall, 0.0)
			pool.add_child(ToyPart.tube(at, top, 0.035, 0.025, REED))
			pool.add_child(ToyPart.tube(top, top + Vector3((reed - 1) * 0.04, 0.26, 0.0), 0.062, 0.055, CATTAIL))
		marsh.add_child(pool)
	return marsh


static func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, x)


## Up from 0 to 1 and back as [param x] goes from 0 to 1, and 0 outside it.
static func _bump(x: float) -> float:
	return sin(PI * clampf(x, 0.0, 1.0))


## Always the same for the same [param i], from 0 to 1.
static func _noise(i: int) -> float:
	return fposmod(sin(i * 127.1) * 43758.5, 1.0)
