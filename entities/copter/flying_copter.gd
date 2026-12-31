class_name FlyingCopter
extends Node3D
## The copter in the air: the board's own (copter.tscn) without its trestles, with a taller
## mast so the crew fit under the propeller, the parts the run won, and the crew on board.
## Nothing in it is solid.
##
## Call setup() first. Like the board's, its nose is at -X and its origin on the ground
## under it. Whoever flies it moves and turns this node.
##
## Parts come off with drop_part() and fall_apart(). The loose pieces are moved by script,
## not physics: each flies up and out in the plane of the copter's nose and up, bounces
## and comes to rest on [member ground_y]. They stay in the world when the copter moves on,
## and go when it's freed.

## What drop_part() and is_loose() call the wooden frame.
const FRAME := &"frame"
const COPTER := preload("res://entities/copter/copter.tscn")
## The hats' colours, player 1's first.
const HATS: Array[Color] = [Color(1.0, 0.55, 0.1), Color(0.2, 0.45, 1.0)]

## How the mast is stretched, and where that puts the propeller.
const MAST_STRETCH := Vector3(1.15, 2.15, 1.15)
const PROPELLER_AT := Vector3(-0.05, 2.5, 0.0)
## Where the crew sit, front seat first, how they're turned (degrees) and their size.
const SEATS: Array[Vector3] = [Vector3(-0.42, 0.62, 0.0), Vector3(1.02, 0.72, 0.0)]
const SEAT_TURN := 80.0
const CREW_SIZE := 0.85

## How each piece leaves at power 1 (m/s): forward, up, and to its side. Fixed, so every
## flight comes apart the same way.
const THROWS: Dictionary[StringName, Vector3] = {
	&"wheels": Vector3(-0.61, 5.97, 0.25),
	&"engine": Vector3(2.19, 4.61, -0.2),
	&"propeller": Vector3(-0.05, 4.55, 0.3),
	&"horn": Vector3(2.47, 5.06, -0.3),
	FRAME: Vector3(0.05, 4.3, 0.0),
}
## How far each turns on its way down (radians, nose down first).
const TURNS: Dictionary[StringName, float] = {
	&"wheels": TAU,
	&"engine": TAU,
	&"propeller": PI,
	&"horn": -TAU,
	FRAME: 0.12,
}
## How much further the umbrella turns, to lie on its tip and rim, not stand on its tip.
const UMBRELLA_LEAN := 0.42
## What the cowbell swings about (the top of its strap) and the fine horn rocks on (the bottom
## of its coil), in the model's own space.
const BELL_PIVOT := Vector3(-0.02, 0.42, -0.04)
const HORN_PIVOT := Vector3(0.06, -0.2, 0.0)

## Whole turns a second the propeller makes.
@export_range(0.0, 20.0, 0.1) var spin := 0.0
## The height the loose pieces come to rest on (m, in the world).
@export var ground_y := 0.0
## Whether it moves the loose pieces itself. Off, they only move with age_loose().
@export var moves_loose := true

@export_group("Horn")
## How hard sound_horn() swings the horn or bell (radians/s), how fast it swings to and fro
## (times a second), how quickly that dies away, and the furthest it goes (radians).
@export_range(0.0, 40.0, 0.5) var horn_kick := 13.0
@export_range(0.5, 10.0, 0.1) var horn_rate := 3.2
@export_range(0.0, 20.0, 0.1) var horn_fade := 4.0
@export_range(0.0, 1.5, 0.05) var horn_most := 0.6

@export_group("Loose pieces")
## How fast they fall (m/s²).
@export_range(1.0, 50.0, 0.1) var fall_gravity := 12.0
## How high the first bounce would go if it didn't fade (m), how fast it fades, and how
## long a bounce takes (s).
@export_range(0.0, 2.0, 0.01) var bounce_height := 0.35
@export_range(0.5, 20.0, 0.1) var bounce_fade := 4.0
@export_range(0.05, 2.0, 0.01) var bounce_time := 0.35
## How many bounces it makes before it's still.
@export_range(1, 8, 1) var bounces := 2
## How far it slides after it lands, in seconds of its speed.
@export_range(0.0, 1.0, 0.01) var slide := 0.12
## How much of fall_apart()'s power the heavy frame gets.
@export_range(0.0, 1.0, 0.01) var frame_share := 0.4
@export_group("")


## A piece that has come off.
class Piece:
	var node: Node3D
	## Its corners and its middle, in its own space.
	var hull: PackedVector3Array
	var middle: Vector3
	## Where its middle left from, how it was turned then, and how it lies when it's down,
	## before its turn.
	var from: Vector3
	var from_turn: Quaternion
	var rest_turn: Quaternion
	var size: Vector3
	## What it turns about, and how far.
	var axis: Vector3
	var turn: float
	var velocity: Vector3
	## When it lands (s after it left), and how high its middle is then.
	var land_time: float
	var rest_y: float
	var age := 0.0
	var still := false


	## Its lowest point when it's turned by [param basis], from its middle.
	func lowest(basis: Basis) -> float:
		var low := INF
		for point in hull:
			low = minf(low, (basis * (point - middle)).y)
		return low


var _copter: Copter
var _levels: Dictionary[StringName, int] = {}
## The crew by player_index. They stay here after take_crew_off().
var _crew: Dictionary[int, ElfFigure] = {}
## Each piece's corners by its id, measured as it's made: too slow for the moment it falls.
var _hulls: Dictionary[StringName, PackedVector3Array] = {}
var _pieces: Dictionary[StringName, Piece] = {}
var _loose: Node3D
## How far round the propeller is, and how it's turned to start with (radians).
var _angle := 0.0
var _propeller_turn := 0.0
var _flipped := false
## How far the horn has swung (radians), how fast it's swinging, and its place when it isn't.
var _swung := 0.0
var _swing_speed := 0.0
var _horn_rest := Transform3D.IDENTITY


func _ready() -> void:
	_measure()


func _process(delta: float) -> void:
	_angle = fposmod(_angle + spin * TAU * delta, TAU)
	_turn_propeller()
	_swing_horn(delta)
	if not moves_loose:
		return
	for id in _pieces:
		if not _pieces[id].still:
			_move_piece(_pieces[id], delta)


## Builds the copter with the parts in [param levels] (as RunState.parts; a missing one
## counts as scrap) and [param crew] (each one's player_index, from 1, in any order, as
## RunState.who_played()) on board: the lowest in the seat, the next on the tail.
## [param colors] are the hats', player 1's first. Calling it again starts over with a whole
## copter.
func setup(levels: Dictionary[StringName, int], crew: Array[int], colors: Array[Color] = HATS) -> void:
	_clear()
	_copter = COPTER.instantiate() as Copter
	_copter.follows_run = false
	_copter.get_node("Body").free()
	# Before it's in the tree: the frame becomes one mesh as it enters.
	var frame := _copter.get_node("Frame")
	for part in frame.get_children():
		if part.name.begins_with("Trestle") or part.name.begins_with("Leg"):
			part.free()
	var mast := frame.get_node("Mast") as Node3D
	mast.basis = mast.basis.scaled_local(MAST_STRETCH)
	_copter.spot(&"propeller").position = PROPELLER_AT
	for part in CopterBook.book().parts:
		_levels[part.id] = maxi(levels.get(part.id, RunState.PART_NONE), RunState.PART_SCRAP)
	_copter.show_parts(_levels)
	_propeller_turn = _copter.part_model(&"propeller").rotation.y
	_horn_rest = _copter.part_model(&"horn").transform
	add_child(_copter)
	_loose = Node3D.new()
	_loose.name = "Loose"
	# Its pieces stay put in the world.
	_loose.top_level = true
	add_child(_loose)
	var aboard := crew.duplicate()
	aboard.sort()
	for i in mini(aboard.size(), SEATS.size()):
		var figure := ElfFigure.new()
		figure.name = "Crew%d" % aboard[i]
		figure.position = SEATS[i]
		figure.rotation_degrees.y = SEAT_TURN
		figure.scale = Vector3.ONE * CREW_SIZE
		figure.set_color(colors[(aboard[i] - 1) % colors.size()])
		add_child(figure)
		_crew[aboard[i]] = figure
	if is_node_ready():
		_measure()


## Turns the umbrella inside out, or back. A fine propeller stays as it is.
func flip_umbrella(on: bool) -> void:
	_flipped = on and _levels.get(&"propeller", RunState.PART_NONE) == RunState.PART_SCRAP
	_turn_propeller()


## Swings the horn or the cowbell, as it's sounded. Again while it swings gives it another push.
func sound_horn() -> void:
	# Out and up first, away from the planks.
	_swing_speed = -horn_kick


## Has [param player] (a player_index) hold [param new_pose]. Nothing if they aren't in the crew.
func pose(player: int, new_pose: ElfFigure.Pose) -> void:
	var figure := crew_figure(player)
	if figure:
		figure.pose(new_pose)


## Has [param player] (a player_index) hop with both hands up. Nothing if they aren't in the crew.
func hop(player: int) -> void:
	var figure := crew_figure(player)
	if figure:
		figure.hop()


## The figure of [param player] (a player_index), on board or off, or null if there's none.
func crew_figure(player: int) -> ElfFigure:
	var figure: Variant = _crew.get(player)
	return figure as ElfFigure if is_instance_valid(figure) else null


## Hands the crew over, by player_index: they become children of this node's parent, right
## where they are, for the caller to move and free.
func take_crew_off() -> Dictionary[int, ElfFigure]:
	var off: Dictionary[int, ElfFigure] = {}
	for player in _crew:
		var figure := crew_figure(player)
		if figure == null:
			continue
		if figure.get_parent() == self:
			figure.reparent(get_parent())
		off[player] = figure
	return off


## Covers the crew in soot, on board or off.
func soot() -> void:
	for player in _crew:
		var figure := crew_figure(player)
		if figure:
			figure.soot()


## The model of the part [param id], or the frame (FRAME), in its place or loose.
func piece(id: StringName) -> Node3D:
	if _copter == null:
		return null
	if _pieces.has(id):
		return _pieces[id].node
	return _copter.get_node("Frame") as Node3D if id == FRAME else _copter.part_model(id)


## Whether the part [param id] (or FRAME) has come off.
func is_loose(id: StringName) -> bool:
	return _pieces.has(id)


## Whether nothing that came off is still moving.
func is_settled() -> bool:
	return _pieces.values().all(func(loose: Piece) -> bool: return loose.still)


## The part [param id] (or FRAME) comes off, thrown with [param power]. Nothing if it has
## already.
func drop_part(id: StringName, power := 0.8) -> void:
	var node := piece(id)
	if node == null or is_loose(id) or not THROWS.has(id):
		return
	var loose := Piece.new()
	loose.node = node
	loose.hull = _hulls[id]
	loose.middle = _middle(loose.hull)
	var place := node.global_transform
	loose.from = place * loose.middle
	loose.from_turn = place.basis.get_rotation_quaternion()
	loose.size = place.basis.get_scale()

	# The copter's own directions, but level: it may be tipped, or halfway round a loop.
	var side := global_basis.z.slide(Vector3.UP).normalized()
	if side.is_zero_approx():
		side = Vector3.BACK
	var back := Vector3.UP.cross(side)
	var model_turn := _propeller_turn if id == &"propeller" else node.rotation.y
	loose.rest_turn = (Basis(back, Vector3.UP, side) * Basis(Vector3.UP, model_turn)) \
			.get_rotation_quaternion()
	loose.axis = side
	loose.turn = TURNS[id]
	if id == &"propeller" and _levels[id] == RunState.PART_SCRAP:
		loose.turn += UMBRELLA_LEAN

	var thrown := THROWS[id] * power
	loose.rest_y = ground_y - loose.lowest(_piece_basis(loose, 1.0))
	# At least enough to get up to where it lies.
	var up := maxf(thrown.y, sqrt(2.0 * fall_gravity * maxf(loose.rest_y - loose.from.y, 0.0)))
	loose.velocity = -back * thrown.x + Vector3.UP * up + side * thrown.z
	loose.land_time = (up + sqrt(maxf(up * up + 2.0 * fall_gravity * (loose.from.y - loose.rest_y), 0.0))) \
			/ fall_gravity
	_pieces[id] = loose
	node.reparent(_loose)
	_move_piece(loose, 0.0)


## Puts the loose piece [param id] where it is [param age] s after it came off. Nothing if it
## hasn't.
func age_loose(id: StringName, age: float) -> void:
	if is_loose(id):
		_pieces[id].age = age
		_move_piece(_pieces[id], 0.0)


## Everything still in its place comes off at once, the frame too, thrown with
## [param power]: about 0.6 is a sigh and 1.35 an explosion. Take the crew off as well, or
## they're left sitting on nothing.
func fall_apart(power := 0.6) -> void:
	for part in CopterBook.book().parts:
		drop_part(part.id, power)
	drop_part(FRAME, power * frame_share)


func _clear() -> void:
	for player in _crew:
		var figure := crew_figure(player)
		if figure and figure.get_parent() == self:
			figure.free()
	_crew.clear()
	_pieces.clear()
	_hulls.clear()
	_levels.clear()
	_flipped = false
	_swung = 0.0
	_swing_speed = 0.0
	_angle = 0.0
	if _copter:
		_copter.free()
		_loose.free()


func _turn_propeller() -> void:
	if _copter == null or is_loose(&"propeller"):
		return
	_copter.part_model(&"propeller").basis = Basis(Vector3.UP, _propeller_turn + _angle) \
			* Basis(Vector3.RIGHT, PI if _flipped else 0.0)


func _swing_horn(delta: float) -> void:
	if _copter == null or is_loose(&"horn") or (_swung == 0.0 and _swing_speed == 0.0):
		return
	# A spring, in steps small enough for a slow frame.
	var steps := ceili(delta * 60.0)
	for i in steps:
		var step := delta / steps
		_swing_speed -= (pow(horn_rate * TAU, 2.0) * _swung + 2.0 * horn_fade * _swing_speed) * step
		_swung = clampf(_swung + _swing_speed * step, -horn_most, horn_most)
	if absf(_swung) < 0.002 and absf(_swing_speed) < 0.05:
		_swung = 0.0
		_swing_speed = 0.0
	var pivot := _horn_rest * (BELL_PIVOT if _levels[&"horn"] == RunState.PART_SCRAP else HORN_PIVOT)
	_copter.part_model(&"horn").transform = Transform3D(Basis(Vector3.BACK, _swung), pivot) \
			.translated_local(-pivot) * _horn_rest


func _move_piece(loose: Piece, delta: float) -> void:
	loose.age += delta
	loose.still = false
	var after := loose.age - loose.land_time
	var basis := _piece_basis(loose, clampf(loose.age / loose.land_time, 0.0, 1.0))
	var at := loose.from + loose.velocity * minf(loose.age, loose.land_time)
	if after < 0.0:
		at.y -= 0.5 * fall_gravity * loose.age * loose.age
		# A long piece still turning doesn't dip into the ground.
		at.y = maxf(at.y, ground_y - loose.lowest(basis))
	else:
		after = minf(after, bounce_time * bounces)
		loose.still = after >= bounce_time * bounces
		var faded := exp(-after * bounce_fade)
		at += loose.velocity.slide(Vector3.UP) * slide * (1.0 - faded)
		at.y = loose.rest_y
		if not loose.still:
			at.y += absf(sin(PI * after / bounce_time)) * bounce_height * faded
	loose.node.global_transform = Transform3D(basis, at - basis * loose.middle)


## How [param loose] is turned [param share] of the way down (0 to 1).
func _piece_basis(loose: Piece, share: float) -> Basis:
	var level := loose.from_turn.slerp(loose.rest_turn, share)
	return (Basis(loose.axis, loose.turn * share) * Basis(level)).scaled_local(loose.size)


func _measure() -> void:
	if _copter == null:
		return
	for id in THROWS:
		var node := piece(id)
		var points := PackedVector3Array()
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh and mesh.visible:
				var place := node.global_transform.affine_inverse() * mesh.global_transform
				points.append_array(place * mesh.mesh.create_convex_shape(true, false).points)
		_hulls[id] = points


## The middle of the box round [param points].
func _middle(points: PackedVector3Array) -> Vector3:
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	return box.get_center()
