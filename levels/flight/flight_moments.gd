class_name FlightMoments
extends Node3D
## The four parts' moments in the air, fine and scrap: how the copter moves in each, what
## flies about it, and the words that go with it.
##
## motion_at() is the movement alone, worked out from the time, so any moment can be looked
## at without playing the ones before. show_moment() puts the leaves, steam and birds where
## they are. Movements were agreed in a mock (docs/project/specs/copter_flight/).

## The copter in the air: this high (m), with a slow bob and rock.
const CRUISE := 3.07
const BOB := 0.09
const ROCK := 0.03
## A moment's own movement starts this far into it, and takes this much of it. The rest
## leaves time to read the caption.
const START := 0.18
const TAKES := 0.7
## When things happen in each moment, as shares of its movement (through()). FlightSounds goes
## by these too. How far down each of the fine wheels' two dips goes (m), and how many bounces
## the scrap ones make.
const DIPS: Array[float] = [1.6, 0.67]
const LID_BOUNCES := 5
## How much of each half of the movement the scrap engine falls for, before it catches again.
const DROPS := 2
const DROP_FALLS := 0.35
## The fine propeller's loop, and the scrap one flipping inside out and back.
const LOOP_FROM := 0.1
const LOOP_TAKES := 0.75
const FLIPS_AT := 0.05
const FLIPS_BACK := 0.72
## The fine horn's word, and the birds leaving at it.
const HONK_FROM := 0.4
const BIRDS_LEAVE := 0.42
## Half of how much higher the loop goes at its top (m). More would take it into the miles.
const LOOP_RISE := 0.08
## Whole turns a second the propeller makes, fine and scrap.
const SPIN_FINE := 5.0
const SPIN_SCRAP := 2.75
## The sounds' colours, letter by letter in turn.
const GOLD: Array[Color] = [Color("f2a413"), Color("e8622c")]
const BRIGHT: Array[Color] = [Color("e2492f"), Color("2f8f86")]
const BRASS: Array[Color] = [Color("a85a2a"), Color("d9822f")]
## The horn's word: where its middle is from the copter (m), fine and scrap, and how big (px).
const HONK_AT := Vector2(3.67, 2.6)
const CLONK_AT := Vector2(3.6, 2.6)
const HONK_SIZE := 70
const CLONK_SIZE := 56

const LEAVES := 7
const LEAF_COLOR := Color("a4cf5e")
## Leaves only fly while the copter is this low (m).
const LEAF_BELOW := 2.35
const PUFFS := 9
const PUFF_COLOR := Color(0.97, 0.96, 0.98)
const BIRDS := 5
## Where the birds land, along and up from under the copter (m): on the hat of whoever is on
## the tail, three on the umbrella, and on the bell.
const PERCHES: Array[Vector2] = [Vector2(-1.25, 2.1), Vector2(-0.58, 2.66), Vector2(0.1, 2.88),
		Vector2(0.62, 2.62), Vector2(1.24, 1.42)]
## Where the first lands with nobody on the tail, and the second and fourth over a fine
## propeller, which has no room: on the engine and the front hat.
const TAIL_PERCH := Vector2(-1.45, 0.95)
const ENGINE_PERCH := Vector2(-0.62, 1.62)
const HAT_PERCH := Vector2(0.24, 2.0)
const HUB_PERCH := Vector2(0.0, 2.58)
## How far to the right of the copter the birds come from (m): off the widest screen.
const BIRDS_FROM := 15.0
## How fast the birds come in, and how much later each is than the last (shares of the
## moment's movement).
const BIRD_SPEED := 2.1
const BIRD_LAG := 0.14
## A bird landing jolts the copter: this far down (m) and this much round (radians, for each
## metre from its middle).
const JOLT := 0.2
const JOLT_TIP := 0.16
## Then it pecks at it: this many radians of a peck a second, how far the bird tips to do it
## (radians), and how far each peck knocks the copter down and round.
const PECK_RATE := 17.0
const PECK_TIP := 0.95
const PECK_KNOCK := 0.05
const PECK_ROCK := 0.08
## The birds that turn round to sit facing right, and when all are out of sight as they leave
## (s).
const FACE_RIGHT: Array[int] = [1, 3]
const BIRDS_GONE := 2.0


## How the copter is at one point of the flight.
class Motion:
	## How high its origin is (m), and how far it's tipped, nose up (radians).
	var height := CRUISE
	var tilt := 0.0
	## The umbrella is inside out.
	var flipped := false
	## The crew have both hands up.
	var hands_up := false
	## How much the camera shakes (m).
	var shake := 0.0
	## Whole turns a second.
	var spin := SPIN_SCRAP
	## A sound as a big word, if there is one: where its middle is from the copter (m), how
	## big (px), its colours, and how long ago it came as a share of the moment.
	var word := ""
	var word_at := Vector2.ZERO
	var word_size := 0
	var word_colors := BRIGHT
	var word_age := 0.0
	## A share of its size to show it at, and whether word_at is up from the ground, not from
	## the copter.
	var word_scale := 1.0
	var word_stays := false
	## How much of a white flash there is, 0 to 1.
	var flash := 0.0


var _leaves: Array[Node3D] = []
var _puffs: Array[Node3D] = []
var _birds: Array[FlightBird] = []


## Everything is made up front: nothing should be built in the middle of the flight.
func _ready() -> void:
	for i in LEAVES:
		_leaves.append(ToyPart.ball(0.1, LEAF_COLOR, Vector3.ZERO, Vector3(1.0, 0.3, 0.6)))
	for i in PUFFS:
		_puffs.append(ToyPart.ball(1.0, PUFF_COLOR, Vector3.ZERO, Vector3.ONE, 0.12))
	for i in BIRDS:
		_birds.append(FlightBird.new())
	for thing: Node3D in _leaves + _puffs + _birds:
		add_child(thing)
	hide_all()


## How far through its own movement a moment is, with [param share] of it gone: under 0
## before, and over 1 after.
static func through(share: float) -> float:
	return (share - START) / TAKES


## The other way round from through(): the share of a moment gone [param a] of the way through
## its movement.
static func share_when(a: float) -> float:
	return START + TAKES * a


## How far through the movement each of the fine wheels' dips gets to the treetops, where the
## leaves start to fly. One that only just reaches them does so at its lowest.
static func dips_at() -> Array[float]:
	var at: Array[float] = []
	for i in DIPS.size():
		at.append((i + asin(minf((CRUISE - LEAF_BELOW) / DIPS[i], 1.0)) / PI) / DIPS.size())
	return at


## How far through the movement each hard hit of the scrap wheels is: the lowest point between
## one bounce and the next.
static func lid_hits_at() -> Array[float]:
	var at: Array[float] = []
	for i in range(1, LID_BOUNCES):
		at.append(float(i) / LID_BOUNCES)
	return at


## How high the fine engine has climbed [param a] of the way through its movement, 0 to 1.
static func climbed(a: float) -> float:
	return _bump(a)


## The copter [param t] seconds into the flight, with [param share] of the moment of the
## part [param id] gone. With no part it just flies. [param good_propeller] is whether the
## propeller is a fine one.
static func motion_at(id: StringName, fine: bool, share: float, t: float, good_propeller: bool) -> Motion:
	var motion := Motion.new()
	motion.height += sin(t * 2.1) * BOB
	motion.tilt = -sin(t * 1.7) * ROCK
	motion.spin = SPIN_FINE if good_propeller else SPIN_SCRAP
	var a := clampf(through(share), 0.0, 1.0)
	match id:
		&"wheels":
			_wheels(motion, fine, a)
		&"engine":
			_engine(motion, fine, a)
		&"propeller":
			_propeller(motion, fine, a, t)
		&"horn":
			_horn(motion, fine, through(share), t)
	return motion


## Two easy dips, or five hard bounces.
static func _wheels(motion: Motion, fine: bool, a: float) -> void:
	if fine:
		motion.height -= _bump(a * 2.0) * DIPS[0] + _bump(a * 2.0 - 1.0) * DIPS[1]
		motion.tilt -= sin(TAU * a) * 0.16
		return
	var much := _bump(a)
	var bounce := a * LID_BOUNCES
	motion.height -= much * (2.0 - absf(sin(PI * bounce)) * 0.61)
	motion.tilt -= sin(TAU * bounce) * 0.13 * much
	motion.shake = much * 0.067


## A gentle climb, or two drops, the second the deeper.
static func _engine(motion: Motion, fine: bool, a: float) -> void:
	if fine:
		motion.height += climbed(a) * 0.8
		motion.tilt += sin(TAU * a) * 0.1
		return
	if a <= 0.0 or a >= 1.0:
		return
	var drop := fposmod(a * DROPS, 1.0)
	var fallen := pow(drop / DROP_FALLS, 2.0) if drop < DROP_FALLS \
			else 1.0 - _ease((drop - DROP_FALLS) / (1.0 - DROP_FALLS))
	motion.height -= fallen * (1.27 if a < 0.5 else 1.87)
	# Nose down as it falls, and up as the kettle catches again.
	var nose_down := 0.3 * drop / DROP_FALLS if drop < DROP_FALLS \
			else 0.3 - 0.55 * _ease((drop - DROP_FALLS) / 0.3) + 0.25 * _ease((drop - 0.65) / 0.35)
	motion.tilt -= nose_down
	motion.shake = 0.053
	motion.spin *= 0.5


## A loop, or the umbrella inside out and a long wobble down.
static func _propeller(motion: Motion, fine: bool, a: float, t: float) -> void:
	if fine:
		var round_it := _ease((a - LOOP_FROM) / LOOP_TAKES)
		motion.height += (1.0 - cos(TAU * round_it)) * LOOP_RISE
		motion.tilt += TAU * round_it
		motion.hands_up = round_it > 0.08 and round_it < 0.92
		return
	motion.flipped = a > FLIPS_AT and a < FLIPS_BACK
	motion.hands_up = motion.flipped
	motion.height -= 2.33 * (_ease(a / FLIPS_BACK) if a < FLIPS_BACK \
			else 1.0 - _ease((a - FLIPS_BACK) / (1.0 - FLIPS_BACK)))
	var wobble := smoothstep(0.05, 0.12, a) * (1.0 - smoothstep(0.68, 0.76, a))
	motion.tilt -= (sin(t * 9.0) * 0.16 + 0.1) * wobble
	if motion.flipped and a < 0.4:
		_say(motion, "FWUMP", Vector2(3.4, 2.75), 62, BRIGHT, a - FLIPS_AT)


## One honk, or five birds landing with a jolt each and pecking away. [param a] goes on past 1
## here: so do they.
static func _horn(motion: Motion, fine: bool, a: float, t: float) -> void:
	if fine:
		if a > HONK_FROM and a < 0.62:
			_say(motion, "HONK!", HONK_AT, HONK_SIZE, GOLD, a - HONK_FROM)
		return
	motion.height -= _ease(a * 1.4) * 1.13
	for i in BIRDS:
		var since := a - lands_at(i)
		if since <= 0.0:
			continue
		# Down on its side of the copter: the tail's birds tip the nose up.
		var side := -PERCHES[i].x
		var jolt := sin(since * 38.0) * exp(-since * 14.0)
		var peck := _peck(i, a, t)
		motion.height -= jolt * JOLT + peck * PECK_KNOCK
		motion.tilt += side * (jolt * JOLT_TIP + peck * PECK_ROCK)
	if a > 0.0 and a < 0.25:
		_say(motion, "clonk clonk", CLONK_AT, 42, BRASS, a)


## The crew sounding the horn, [param age] (a share of a moment) ago: its word where its own
## moment has it, unless [param motion] has a word already. It goes no higher than beside a
## copter cruising, or it would be over the miles as the engine climbs.
static func sound_horn(motion: Motion, fine: bool, age: float) -> void:
	if not motion.word.is_empty():
		return
	if fine:
		_say(motion, "HONK!", HONK_AT, HONK_SIZE, GOLD, age)
	else:
		_say(motion, "CLONK", CLONK_AT, CLONK_SIZE, BRASS, age)
	motion.word_at.y += minf(motion.height, CRUISE)
	motion.word_stays = true


static func _say(motion: Motion, word: String, at: Vector2, size: int, colors: Array[Color],
		age: float) -> void:
	motion.word = word
	motion.word_at = at
	motion.word_size = size
	motion.word_colors = colors
	motion.word_age = age


## Puts the leaves, steam and birds of the moment of the part [param id] where they are,
## round a copter whose upright, tipped place is [param frame]. [param tail_taken] is
## whether somebody sits on its tail, and [param good_propeller] whether its propeller is a
## fine one.
func show_moment(id: StringName, fine: bool, share: float, t: float, frame: Transform3D,
		tail_taken: bool, good_propeller: bool) -> void:
	hide_all()
	var a := through(share)
	var under := frame * Vector3.ZERO
	if id == &"wheels" and a > 0.0 and a < 1.0 and under.y < LEAF_BELOW:
		_show_leaves(t, under)
	elif id == &"engine" and not fine:
		_show_steam(a, t, frame)
	elif id == &"horn" and fine:
		_scatter_birds(a, t, under)
	elif id == &"horn":
		_land_birds(a, t, frame, _perches(tail_taken, good_propeller))


## The cowbell's birds leave, [param seconds] after the landing starts, one after another: up
## and away, each the way it faces. The rest is as show_moment().
func show_birds_leaving(seconds: float, t: float, frame: Transform3D, tail_taken: bool,
		good_propeller: bool) -> void:
	hide_all()
	if seconds > BIRDS_GONE:
		return
	var perches := _perches(tail_taken, good_propeller)
	for i in BIRDS:
		var away := maxf(seconds - i * 0.07, 0.0)
		var right := i in FACE_RIGHT
		_birds[i].show()
		_birds[i].position = frame * Vector3(perches[i].x, perches[i].y, 0.15) \
				+ Vector3((7.0 if right else -7.0) * away * away, 1.2 * away + 5.0 * away * away, 0.0)
		_birds[i].rotation = Vector3(0.0, 0.0 if right else PI, 0.0)
		_birds[i].flap(t * 24.0 + i, away <= 0.0)


func hide_all() -> void:
	for thing: Node3D in _leaves + _puffs + _birds:
		thing.hide()


func _show_leaves(t: float, under: Vector3) -> void:
	for i in LEAVES:
		var q := fposmod(t * 2.0 + float(i) / LEAVES, 1.0)
		_leaves[i].show()
		_leaves[i].position = Vector3(under.x - q * 2.0 + _noise(i) * 0.7,
				2.0 + _bump(q) * 0.67 + _noise(i + 3) * 0.4, 0.8)
		_leaves[i].rotation = Vector3(t * 9.0 + i, i * 1.3, t * 7.0 + i * 2.0)


func _show_steam(a: float, t: float, frame: Transform3D) -> void:
	# It comes up as the kettle boils over, and dies away.
	var much := smoothstep(-0.05, 0.08, a) * (1.0 - smoothstep(0.95, 1.1, a))
	var spout := frame * Vector3(-0.75, 1.75, 0.0)
	for i in PUFFS:
		var q := fposmod(t * 1.3 + float(i) / PUFFS, 1.0)
		var size := (0.13 + q * 0.33) * (1.0 - smoothstep(0.6, 1.0, q)) * much
		_puffs[i].visible = size > 0.01
		_puffs[i].position = spout + Vector3(-q * 3.0, q * 0.8 + sin(i * 9.0) * 0.14, -0.3)
		_puffs[i].scale = Vector3.ONE * maxf(size, 0.01)


## In from the right, then up and away at the honk.
func _scatter_birds(a: float, t: float, under: Vector3) -> void:
	var away := maxf((a - BIRDS_LEAVE) / 0.4, 0.0)
	for i in BIRDS:
		var bird := _birds[i]
		bird.show()
		bird.position = under + Vector3(
				lerpf(BIRDS_FROM, 2.8 + i * 0.62, _ease(a / 0.4)) + away * away * 9.3,
				2.0 - i * 0.37 + away * away * (2.0 + i * 0.93), 0.4)
		# They come to meet the copter, and turn tail.
		bird.rotation = Vector3(0.0, PI if away <= 0.0 else 0.0, 0.0)
		bird.flap(t * 20.0 + i)


## In from the right, one after another, to sit on the copter.
func _land_birds(a: float, t: float, frame: Transform3D, perches: Array[Vector2]) -> void:
	for i in BIRDS:
		var bird := _birds[i]
		var q := _ease(a * BIRD_SPEED - i * BIRD_LAG)
		var seat := frame * Vector3(perches[i].x, perches[i].y, 0.15)
		var from := frame.origin + Vector3(BIRDS_FROM + i * 0.8, 5.2 - i * 0.4, 0.0)
		bird.show()
		bird.position = from.lerp(seat, q)
		var sits := q >= 1.0
		bird.rotation = Vector3(0.0, 0.0 if sits and i in FACE_RIGHT else PI, -_peck(i, a, t) * PECK_TIP)
		bird.flap(t * 20.0 + i, sits)


## How far through the movement bird [param i] lands.
static func lands_at(i: int) -> float:
	return (1.0 + i * BIRD_LAG) / BIRD_SPEED


## How far down bird [param i] is in a peck, 0 to 1: quick jabs with a pause between, once
## it has settled.
static func _peck(i: int, a: float, t: float) -> float:
	var settled := smoothstep(0.04, 0.1, a - lands_at(i))
	return pow(maxf(sin(t * PECK_RATE + i * 1.9), 0.0), 2.0) * settled


func _perches(tail_taken: bool, good_propeller: bool) -> Array[Vector2]:
	var perches := PERCHES.duplicate()
	if not tail_taken:
		perches[0] = TAIL_PERCH
	if good_propeller:
		perches[1] = ENGINE_PERCH
		perches[2] = HUB_PERCH
		perches[3] = HAT_PERCH
	return perches


static func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, x)


## Up from 0 to 1 and back as [param x] goes from 0 to 1, and 0 outside it.
static func _bump(x: float) -> float:
	return sin(PI * clampf(x, 0.0, 1.0))


## Always the same for the same [param i], from 0 to 1.
static func _noise(i: int) -> float:
	return fposmod(sin(i * 127.1) * 43758.5, 1.0)
