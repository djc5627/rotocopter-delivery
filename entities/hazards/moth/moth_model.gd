@tool
class_name MothModel
extends Node3D
## What a moth looks like: a fat furry body with a ruff, wide patterned wings held
## flat, feathery feelers and a jagged grin, facing -Z. The big one guards the firefly
## glade; the small ones are the same at a beetle's size (moth_size). Its eyes aren't
## here: they're the pest's own (EyeLeft, EyeRight), so they can flash. Their dark
## lids and slit pupils are.
##
## A pest works it like a BeetleModel: rearing up to lunge it throws its wings up
## (open_jaws). Its wings flutter a little otherwise. Built when it loads, as
## BeetleModel is, with the same number of meshes. All moths share theirs.

const FUR := Color(0.93, 0.86, 0.76)
const FUR_DARK := Color(0.66, 0.5, 0.56)
const WING := Color(0.7, 0.55, 0.74)
const WING_EDGE := Color(0.34, 0.22, 0.42)
const WING_PALE := Color(0.95, 0.84, 0.72)
const SPOT := Color(0.98, 0.7, 0.3)
const DARK := Color(0.24, 0.16, 0.28)
const HEAD := Color(0.8, 0.68, 0.68)
const INK := BeetleModel.INK

const HEAD_RADIUS := 0.4
## The right eye's middle and radius, for a moth_size of 1: as big_moth.tscn's. The left
## mirrors it.
const EYE_AT := Vector3(0.27, 0.84, -0.76)
const EYE_RADIUS := 0.2
## How far along the body each pair of legs is (m).
const LEGS: Array[float] = [-0.36, 0.02, 0.4]
const FOOT_HEIGHT := 0.08
const FOOT_SPREAD := 1.4
## The right wing's hinge. The left mirrors it.
const WING_AT := Vector3(0.24, 0.82, -0.08)

# Not named as the other models': see GuardModel.
## How big it is: 1 is as big as the guard.
@export_range(0.1, 3.0, 0.01) var moth_size := 1.0
## How far its front lifts as it rears up to lunge, in degrees.
@export_range(0.0, 80.0, 1.0) var moth_rear_degrees := 26.0
## Seconds it takes to rear up.
@export_range(0.01, 2.0, 0.01) var moth_rear_time := 0.4
## How far each wing is thrown up when it has reared up, in degrees.
@export_range(0.0, 90.0, 1.0) var moth_wing_degrees := 58.0
## How far its wings go up and down otherwise, in degrees, and how often (times/s).
@export_range(0.0, 45.0, 0.5) var moth_flutter_degrees := 7.0
@export_range(0.0, 20.0, 0.1) var moth_flutter_rate := 1.6

static var _face: ShaderMaterial

## The wings' pivots, at their hinges: left (-X), then right.
var _wings: Array[Node3D] = []
## How far they're thrown up, from 0 to 1.
var _raised := 0.0
var _time := 0.0


func _ready() -> void:
	scale = Vector3.ONE * moth_size
	_add_body()
	_add_legs()
	for side: int in [-1, 1]:
		_add_eye(side)
		_add_feeler(side)
		_add_wing(side)
	var head := MeshInstance3D.new()
	head.name = "Head"
	head.mesh = ToyMesh.ball(HEAD_RADIUS, 32)
	head.material_override = _face_material()
	head.position = Vector3(0, 0.56, -0.72)
	head.scale = Vector3(1.1, 0.9, 0.85)
	add_child(head)
	if Engine.is_editor_hint():
		set_process(false)
		return
	var keep: Array[Node] = []
	keep.assign(_wings)
	ToyJoin.join(self, keep)
	for wing in _wings:
		ToyJoin.join(wing)


func _process(delta: float) -> void:
	_time += delta
	_pose_wings()


## Throws the wings up: [param share] 0 is held flat, 1 all the way up.
func open_jaws(share: float) -> void:
	_raised = share
	_pose_wings()


## How it stands reared up on its back feet, which stay where they are: [param share] 0
## is flat, 1 all the way up.
func rear_pose(share: float) -> Transform3D:
	var turn := Basis(Vector3.RIGHT, deg_to_rad(moth_rear_degrees) * share)
	var feet := Vector3(0, FOOT_HEIGHT, LEGS[-1] * FOOT_SPREAD) * moth_size
	return Transform3D(turn, feet - turn * feet)


## Seconds it takes to rear up.
func rear_seconds() -> float:
	return moth_rear_time


func _pose_wings() -> void:
	var flutter := moth_flutter_degrees * (0.5 - 0.5 * cos(TAU * moth_flutter_rate * _time)) * (1.0 - _raised)
	for i in _wings.size():
		_wings[i].rotation.z = deg_to_rad(flutter + moth_wing_degrees * _raised) * (-1.0 if i == 0 else 1.0)


func _add_body() -> void:
	# The tail, in fat furry rings.
	for i in 4:
		add_child(ToyPart.ball(0.37 - 0.065 * i, FUR if i % 2 == 0 else FUR_DARK,
				Vector3(0, 0.5 - 0.045 * i, 0.22 + 0.27 * i), Vector3(1.05, 0.95, 0.8), 0.25))
	add_child(ToyPart.ball(0.42, FUR, Vector3(0, 0.58, -0.2), Vector3(1.08, 0.95, 0.95), 0.25))
	# The ruff: fat tufts all round its neck.
	for i in 11:
		var turn := deg_to_rad(-150.0 + 30.0 * i)
		var out := Vector3(sin(turn), cos(turn), 0)
		var from := Vector3(0, 0.58, -0.4) + out * 0.24
		add_child(ToyPart.tube(from, from + out * 0.24 + Vector3(0, 0, 0.13), 0.12, 0.035, FUR, 0.1, 10))


func _add_legs() -> void:
	for along in LEGS:
		for side: int in [-1, 1]:
			ToyPart.add_limb(self, [Vector3(side * 0.28, 0.4, along), Vector3(side * 0.55, 0.42, along * 1.25),
					Vector3(side * 0.66, FOOT_HEIGHT, along * FOOT_SPREAD)], [0.075, 0.08, 0.075], DARK)


func _add_eye(side: int) -> void:
	var eye := Node3D.new()
	eye.position = Vector3(EYE_AT.x * side, EYE_AT.y, EYE_AT.z)
	eye.rotation_degrees = Vector3(40, side * -14, 0)
	eye.add_child(_bead(EYE_RADIUS * 1.15, DARK, Vector3(0, 0, EYE_RADIUS * 0.25), Vector3.ONE))
	eye.add_child(_bead(EYE_RADIUS * 0.5, INK, Vector3(0, 0, EYE_RADIUS * -0.65), Vector3(0.6, 1.0, 0.8)))
	add_child(eye)


## A feeler like a fern leaf, up and out over the eyes.
func _add_feeler(side: int) -> void:
	var from := Vector3(side * 0.12, 0.94, -0.52)
	var bend := Vector3(side * 0.3, 1.55, -0.5)
	var to := Vector3(side * 0.84, 1.5, -0.78)
	ToyPart.add_curve(self, from, bend, to, 0.05, 0.03, WING_EDGE, 8)
	for i in 5:
		var t := 0.3 + 0.155 * i
		var at := from.lerp(bend, t).lerp(bend.lerp(to, t), t)
		var along := (bend.lerp(to, t) - from.lerp(bend, t)).normalized()
		var across := along.cross(Vector3.UP).normalized()
		var length := 0.2 - 0.022 * i
		for way: int in [-1, 1]:
			add_child(ToyPart.tube(at, at + (across * way + along * 0.6) * length, 0.034, 0.02, WING_EDGE, 0.0, 6))


## A big front wing over a smaller back one, each with a dark edge, a pale band and a
## big round spot.
func _add_wing(side: int) -> void:
	var wing := Node3D.new()
	wing.name = "WingLeft" if side < 0 else "WingRight"
	wing.position = Vector3(WING_AT.x * side, WING_AT.y, WING_AT.z)
	_add_leaf(wing, side, Vector3(0.5, -0.05, 0.5), 38.0, Vector2(0.52, 0.37), 0.15)
	_add_leaf(wing, side, Vector3(0.6, 0.02, -0.06), -14.0, Vector2(0.68, 0.42), 0.19)
	add_child(wing)
	_wings.append(wing)


## One flat, rounded wing: its middle from the hinge, how far it's turned back
## (degrees), half its length and width, and how big its spot is (m).
func _add_leaf(wing: Node3D, side: int, middle: Vector3, back: float, half: Vector2, spot: float) -> void:
	var leaf := Node3D.new()
	leaf.position = Vector3(middle.x * side, middle.y, middle.z)
	leaf.rotation_degrees.y = -back * side
	var layers := [
		[WING_EDGE, 0.0, 1.0, 0.0], [WING, 0.02, 0.86, -0.02], [WING_PALE, 0.04, 0.5, 0.16],
	]
	for layer: Array in layers:
		var ball := ToyPart.ball(1.0, layer[0], Vector3(side * half.x * float(layer[3]), layer[1], 0),
				Vector3(half.x * float(layer[2]), 0.035, half.y * float(layer[2])), 0.0)
		ball.segments = 24
		leaf.add_child(ball)
	var at := Vector3(side * half.x * 0.24, 0.06, 0)
	leaf.add_child(_bead(spot, WING_EDGE, at, Vector3(1, 0.14, 1)))
	leaf.add_child(_bead(spot * 0.7, SPOT, at + Vector3.UP * 0.018, Vector3(1, 0.14, 1)))
	leaf.add_child(_bead(spot * 0.32, INK, at + Vector3.UP * 0.034, Vector3(1, 0.2, 1)))
	wing.add_child(leaf)


static func _bead(radius: float, color: Color, at: Vector3, stretch: Vector3) -> ToyPart:
	var bead := ToyPart.ball(radius, color, at, stretch, 0.0)
	bead.segments = 16
	return bead


static func _face_material() -> ShaderMaterial:
	if _face == null:
		_face = ShaderMaterial.new()
		_face.shader = BeetleModel.FACE
		_face.set_shader_parameter(&"kind", 3)
		_face.set_shader_parameter(&"base_color", HEAD)
		_face.set_shader_parameter(&"radius", HEAD_RADIUS)
		_face.set_shader_parameter(&"tilt", 38.0)
	return _face
