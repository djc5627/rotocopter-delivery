@tool
class_name BeetleModel
extends Node3D
## What a pest looks like: a stag beetle with a split, spotted shell, big pincers
## and a jagged grin, facing -Z. Its eyes aren't here: they're the pest's own
## (EyeLeft, EyeRight), so they can flash. Their dark lids and slit pupils are.
##
## Its children are built when it loads (in the editor too) and have no owner, so
## they're never saved. All beetles share their meshes.
##
## Each pincer hangs from its own pivot (JawLeft, JawRight), for open_jaws().

const SHELL := Color(0.165, 0.14, 0.27)
const COLLAR := Color(0.25, 0.21, 0.38)
const DARK := Color(0.13, 0.1, 0.19)
const HEAD := Color(0.2, 0.17, 0.26)
const SPOT := Color(0.36, 0.32, 0.47)
const BELLY := Color(0.42, 0.38, 0.52)
const HORN := Color(0.93, 0.84, 0.63)
const INK := Color(0.05, 0.04, 0.07)

const FACE := preload("res://common/shaders/toy_face.gdshader")
const HEAD_RADIUS := 0.27
## The right eye's middle and radius: as pest.tscn's. The left mirrors it.
const EYE_AT := Vector3(0.165, 0.6, -0.52)
const EYE_RADIUS := 0.115
## How far along the body each pair of legs is (m).
const LEGS: Array[float] = [-0.2, 0.1, 0.4]
## A foot's height (m), and how far along its leg's place is multiplied by.
const FOOT_HEIGHT := 0.06
const FOOT_SPREAD := 1.55
## The right pincer's hinge. The left mirrors it.
const JAW_AT := Vector3(0.2, 0.34, -0.66)

## How far its front lifts as it rears up to lunge, in degrees.
@export_range(0.0, 80.0, 1.0) var rear_degrees := 30.0
## Seconds it takes to rear up.
@export_range(0.01, 2.0, 0.01) var rear_time := 0.25
## How far each pincer swings out when wide open, in degrees.
@export_range(0.0, 90.0, 1.0) var jaw_open_degrees := 50.0

static var _face: ShaderMaterial

## The pincers' pivots, at their hinges: left (-X), then right.
var _jaws: Array[Node3D] = []


func _ready() -> void:
	_add_shell()
	_add_legs()
	for side: int in [-1, 1]:
		_add_eye(side)
		_add_pincer(side)
	var head := MeshInstance3D.new()
	head.name = "Head"
	head.mesh = ToyMesh.ball(HEAD_RADIUS, 32)
	head.material_override = _face_material()
	head.position = Vector3(0, 0.4, -0.5)
	head.scale = Vector3(1.1, 0.88, 0.85)
	add_child(head)
	if not Engine.is_editor_hint():
		_join()


## Swings the pincers out: [param share] 0 is as built, 1 wide open.
func open_jaws(share: float) -> void:
	for i in _jaws.size():
		_jaws[i].rotation.y = deg_to_rad(jaw_open_degrees) * share * (1.0 if i == 0 else -1.0)


## How it stands reared up on its back feet, which stay where they are: [param share] 0
## is flat, 1 all the way up.
func rear_pose(share: float) -> Transform3D:
	var turn := Basis(Vector3.RIGHT, deg_to_rad(rear_degrees) * share)
	var feet := Vector3(0, FOOT_HEIGHT, LEGS[-1] * FOOT_SPREAD)
	return Transform3D(turn, feet - turn * feet)


## Seconds it takes to rear up.
func rear_seconds() -> float:
	return rear_time


## Joins the body into one mesh and each pincer into its own.
func _join() -> void:
	var keep: Array[Node] = []
	keep.assign(_jaws)
	ToyJoin.join(self, keep)
	for jaw in _jaws:
		ToyJoin.join(jaw)


func _add_shell() -> void:
	for side: int in [-1, 1]:
		var wing := ToyPart.ball(0.33, SHELL, Vector3(side * 0.15, 0.4, 0.22), Vector3(0.86, 0.92, 1.38), 0.35)
		wing.rotation_degrees.y = side * 7.0
		add_child(wing)
		add_child(_bead(0.085, SPOT, Vector3(side * 0.2, 0.67, 0.08), Vector3(1, 0.5, 1.25)))
		add_child(_bead(0.07, SPOT, Vector3(side * 0.22, 0.67, 0.4), Vector3(1, 0.5, 1.25)))
	add_child(ToyPart.ball(0.3, COLLAR, Vector3(0, 0.42, -0.26), Vector3(1.15, 0.85, 0.72)))
	# Seen when it's on its back.
	for i in 3:
		add_child(_bead(0.2, BELLY, Vector3(0, 0.19 - 0.012 * i, 0.02 + i * 0.17), Vector3(1.25 - i * 0.16, 0.5, 0.5)))


func _add_legs() -> void:
	for along in LEGS:
		for side: int in [-1, 1]:
			ToyPart.add_limb(self, [Vector3(side * 0.26, 0.3, along), Vector3(side * 0.48, 0.36, along * 1.33),
					Vector3(side * 0.62, FOOT_HEIGHT, along * FOOT_SPREAD)], [0.06, 0.063, 0.057], DARK)


func _add_pincer(side: int) -> void:
	var hinge := Vector3(JAW_AT.x * side, JAW_AT.y, JAW_AT.z)
	var jaw := Node3D.new()
	jaw.name = "JawLeft" if side < 0 else "JawRight"
	jaw.position = hinge
	ToyPart.add_curve(jaw, Vector3.ZERO, Vector3(side * 0.52, 0.36, -0.95) - hinge,
			Vector3(side * 0.09, 0.4, -1.12) - hinge, 0.085, 0.03, HORN)
	# One tooth on the inside.
	ToyPart.add_limb(jaw, [Vector3(side * 0.33, 0.36, -0.9) - hinge, Vector3(side * 0.17, 0.38, -0.9) - hinge],
			[0.055, 0.02], HORN)
	add_child(jaw)
	_jaws.append(jaw)


func _add_eye(side: int) -> void:
	var eye := Node3D.new()
	eye.position = Vector3(EYE_AT.x * side, EYE_AT.y, EYE_AT.z)
	eye.rotation_degrees = Vector3(40, side * -14, 0)
	eye.add_child(_bead(EYE_RADIUS * 1.16, DARK, Vector3(0, 0, EYE_RADIUS * 0.25), Vector3.ONE))
	eye.add_child(_bead(EYE_RADIUS * 0.6, INK, Vector3(0, 0, EYE_RADIUS * -0.6), Vector3(0.5, 1.15, 0.8)))
	add_child(eye)


static func _bead(radius: float, color: Color, at: Vector3, stretch: Vector3) -> ToyPart:
	var bead := ToyPart.ball(radius, color, at, stretch, 0.0)
	bead.segments = 16
	return bead


static func _face_material() -> ShaderMaterial:
	if _face == null:
		_face = ShaderMaterial.new()
		_face.shader = FACE
		_face.set_shader_parameter(&"kind", 3)
		_face.set_shader_parameter(&"base_color", HEAD)
		_face.set_shader_parameter(&"radius", HEAD_RADIUS)
		_face.set_shader_parameter(&"tilt", 38.0)
	return _face
