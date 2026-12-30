class_name MapFace
extends Node3D
## The map's clock face: a round of pale wood in a dark rim, lying flat with 12 at the back
## (-Z), a diorama for each place (MapPlaces), and the way flown so far as a dark line.
##
## The way goes clockwise round the track through the dioramas, from the woods at 12 (0
## miles) to the marsh at 3 (MilesFlown.MARSH), evenly between them.
##
## Built in code, all of it as it loads: show_line() only shows more or less of it.

## The face's radius, and the rim's outside (m).
const FACE := 10.1
const RADIUS := 11.0
## How far from the middle the track and the dioramas on it are (m).
const TRACK := 7.0
## How high the line runs over the bare face, and over an island (m), and how near an
## island's middle it starts to climb and is up.
const LOW := 0.05
const HIGH := 0.43
const CLIMBS := Vector2(3.3, 1.95)
## Two to a mile, so it ends where the copter does.
const LINE_PIECES := MilesFlown.MARSH * 2
const LINE_WIDTH := 0.36
const DOTS := 72
## How far towards us from the middle the Old Clock is (m): its top would be under the woods'
## name.
const CLOCK_FORWARD := 0.45

@export var wood_color := Color("f0dcae")
@export var rim_color := Color("80543a")
## The seams between the boards, and the dots along the track.
@export var seam_color := Color("d9bd89")
@export var line_color := Color("5a4334")

var _line: MultiMeshInstance3D


func _ready() -> void:
	add_child(_make_board())
	var places: Array[Node3D] = [MapPlaces.woods(), MapPlaces.marsh(), MapPlaces.root_caves(), MapPlaces.frost_wood()]
	for i in places.size():
		places[i].position = _around(i * PI * 0.5) * TRACK
		add_child(places[i])
	var clock := MapPlaces.old_clock()
	clock.name = "OldClock"
	clock.position.z = CLOCK_FORWARD
	add_child(clock)
	_add_dots()
	_add_line()
	show_line(0.0)


## Where the copter is with [param miles] flown in all (m, in this node's space).
static func place_at(miles: float) -> Vector3:
	var angle := angle_at(miles)
	return _around(angle) * TRACK + Vector3.UP * _line_height(angle)


## How far round the clock that is (radians, clockwise from 12).
static func angle_at(miles: float) -> float:
	return clampf(miles / MilesFlown.MARSH, 0.0, 1.0) * PI * 0.5


## Draws the way from the woods to [param miles].
func show_line(miles: float) -> void:
	_line.multimesh.visible_instance_count = floori(clampf(miles / MilesFlown.MARSH, 0.0, 1.0) * LINE_PIECES + 0.001)


## How many miles the line goes (for tests).
func line_miles() -> float:
	return _line.multimesh.visible_instance_count * MilesFlown.MARSH / float(LINE_PIECES)


## From the middle towards [param angle] on the clock.
static func _around(angle: float) -> Vector3:
	return Vector3(sin(angle), 0.0, -cos(angle))


## The line goes up over an island and down the other side.
static func _line_height(angle: float) -> float:
	return lerpf(LOW, HIGH, smoothstep(CLIMBS.x, CLIMBS.y, _from_island(angle)))


## How far the track at [param angle] is from the nearest island's middle (m).
static func _from_island(angle: float) -> float:
	return 2.0 * TRACK * absf(sin((angle - snappedf(angle, PI * 0.5)) * 0.5))


func _make_board() -> Node3D:
	var board := ToyModel.new()
	board.name = "Board"
	board.add_child(ToyPart.lathe(PackedVector2Array([Vector2(0.0, -0.9), Vector2(RADIUS - 0.35, -0.9),
			Vector2(RADIUS, -0.55), Vector2(RADIUS + 0.03, -0.05), Vector2(RADIUS - 0.2, 0.2), Vector2(FACE + 0.15, 0.22),
			Vector2(FACE - 0.05, 0.1), Vector2(FACE - 0.1, -0.1)]), rim_color, Vector3.ZERO, Vector3.ZERO, 0.35, 80, 0.001, 9))
	board.add_child(ToyPart.lathe(PackedVector2Array([Vector2(0.0, -0.3), Vector2(FACE, -0.3), Vector2(FACE, 0.0),
			Vector2.ZERO]), wood_color, Vector3.ZERO, Vector3.ZERO, 0.0, 80))
	# The boards it's made of don't quite line up.
	for i in 5:
		var z := (i - 2) * 3.7 + RoughWood.crooked(i, 1) * 0.25
		var half := sqrt(FACE * FACE - z * z) - 0.15
		board.add_child(ToyPart.box(Vector3(half * 2.0, 0.03, 0.1), seam_color, Vector3(0.0, 0.0, z),
				Vector3(0.0, RoughWood.crooked(i, 2) * 0.7, 0.0), 0.012, 0.0))
	for i in 12:
		var turn := i * TAU / 12.0
		# The four with a diorama have room for a short one, beyond it.
		var by_place := i % 3 == 0
		var size := Vector3(0.42 if by_place else 0.32, 0.18, 0.5 if by_place else 1.0)
		var out := FACE - 0.2 - size.z * 0.5
		board.add_child(ToyPart.box(size, rim_color, _around(turn) * out + Vector3.UP * 0.07,
				Vector3(0.0, -rad_to_deg(turn) + RoughWood.crooked(i, 3) * 3.0, 0.0), 0.06))
	return board


## The track all the way round, where there's no diorama on it.
func _add_dots() -> void:
	var places: Array[Transform3D] = []
	for i in DOTS:
		var angle := i * TAU / DOTS
		if _from_island(angle) > MapPlaces.ISLAND + 0.25:
			places.append(Transform3D(Basis.from_scale(Vector3(1.0, 0.3, 1.0)), _around(angle) * TRACK + Vector3.UP * 0.02))
	_add_many("Dots", ToyMesh.ball(0.09, 10), seam_color.darkened(0.25), places)


func _add_line() -> void:
	var places: Array[Transform3D] = []
	var piece_miles := MilesFlown.MARSH / float(LINE_PIECES)
	for i in LINE_PIECES:
		var from := place_at(i * piece_miles)
		var to := place_at((i + 1) * piece_miles)
		places.append(Transform3D(Basis.looking_at(to - from), (from + to) * 0.5))
	var bevel := 0.05
	# They overlap by more than their rounded ends, so it's one smooth line.
	var size := Vector3(LINE_WIDTH, 0.12, TRACK * PI * 0.5 / LINE_PIECES + bevel * 3.0)
	_line = _add_many("Line", ToyMesh.rounded_box(size, bevel, 2), line_color, places)


func _add_many(many_name: String, mesh: Mesh, color: Color, places: Array[Transform3D]) -> MultiMeshInstance3D:
	var many := MultiMeshInstance3D.new()
	many.name = many_name
	many.multimesh = MultiMesh.new()
	many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	many.multimesh.mesh = mesh
	many.multimesh.instance_count = places.size()
	for i in places.size():
		many.multimesh.set_instance_transform(i, places[i])
	many.material_override = ToyMaterial.make(color, -1.0, 1.0, 0.0, false)
	many.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(many)
	return many
