@tool
class_name GuardModel
extends Node3D
## What the guard looks like: a beetle half as big again, facing -Z, with one high
## round shell, a ridge of blunt spikes down its back, a thick horn curving up
## between short pincers, and heavy brows. Its eyes aren't here: they're the pest's
## own (EyeLeft, EyeRight in guard.tscn), so they can flash.
##
## Built when it loads, like BeetleModel, in the beetle's colours, with the same
## pincer pivots. All guards share their meshes.

const HEAD_RADIUS := 0.4
## The right eye's middle and radius: as guard.tscn's. The left mirrors it.
const EYE_AT := Vector3(0.24, 0.84, -0.8)
const EYE_RADIUS := 0.16
## The spikes down its back: how far along the body, how high they start, how long
## they are and how far they lean back (m, degrees).
const SPIKES: Array[Vector4] = [
	Vector4(-0.3, 0.92, 0.3, 4.0),
	Vector4(0.06, 1.05, 0.38, 14.0),
	Vector4(0.45, 0.98, 0.34, 32.0),
	Vector4(0.77, 0.75, 0.26, 55.0),
]
## How far along the body each pair of legs is (m).
const LEGS: Array[float] = [-0.32, 0.16, 0.62]
## A foot's height (m), and how far along its leg's place is multiplied by.
const FOOT_HEIGHT := 0.1
const FOOT_SPREAD := 1.45
## The right pincer's hinge. The left mirrors it.
const JAW_AT := Vector3(0.4, 0.4, -0.95)

# Not named as BeetleModel's: this script replaces that one on guard.tscn's Model, and
# an export of the same name would keep the beetle's value instead of its own.
## How far its front lifts as it rears up to lunge, in degrees.
@export_range(0.0, 80.0, 1.0) var guard_rear_degrees := 20.0
## Seconds it takes to rear up.
@export_range(0.01, 2.0, 0.01) var guard_rear_time := 0.4
## How far each pincer swings out when wide open, in degrees.
@export_range(0.0, 90.0, 1.0) var guard_jaw_open_degrees := 50.0

static var _face: ShaderMaterial

## The pincers' pivots, at their hinges: left (-X), then right.
var _jaws: Array[Node3D] = []


func _ready() -> void:
	_add_shell()
	_add_legs()
	for side: int in [-1, 1]:
		_add_eye(side)
		_add_pincer(side)
	# The horn, up and forward from between the eyes.
	ToyPart.add_curve(self, Vector3(0, 0.62, -1.0), Vector3(0, 0.66, -1.72), Vector3(0, 1.22, -1.72),
			0.17, 0.05, BeetleModel.HORN)
	var head := MeshInstance3D.new()
	head.name = "Head"
	head.mesh = ToyMesh.ball(HEAD_RADIUS, 32)
	head.material_override = _face_material()
	head.position = Vector3(0, 0.56, -0.78)
	head.scale = Vector3(1.2, 0.88, 0.85)
	add_child(head)
	if not Engine.is_editor_hint():
		_join()


## Swings the pincers out: [param share] 0 is as built, 1 wide open.
func open_jaws(share: float) -> void:
	for i in _jaws.size():
		_jaws[i].rotation.y = deg_to_rad(guard_jaw_open_degrees) * share * (1.0 if i == 0 else -1.0)


## How it stands reared up on its back feet, which stay where they are: [param share] 0
## is flat, 1 all the way up.
func rear_pose(share: float) -> Transform3D:
	var turn := Basis(Vector3.RIGHT, deg_to_rad(guard_rear_degrees) * share)
	var feet := Vector3(0, FOOT_HEIGHT, LEGS[-1] * FOOT_SPREAD)
	return Transform3D(turn, feet - turn * feet)


## Seconds it takes to rear up.
func rear_seconds() -> float:
	return guard_rear_time


## Joins the body into one mesh and each pincer into its own.
func _join() -> void:
	var keep: Array[Node] = []
	keep.assign(_jaws)
	ToyJoin.join(self, keep)
	for jaw in _jaws:
		ToyJoin.join(jaw)


func _add_shell() -> void:
	# A rim round the bottom of the hump.
	add_child(ToyPart.ball(0.6, BeetleModel.COLLAR, Vector3(0, 0.42, 0.24), Vector3(1.18, 0.4, 1.32), 0.3))
	add_child(ToyPart.ball(0.6, BeetleModel.SHELL, Vector3(0, 0.56, 0.24), Vector3(1.05, 0.87, 1.2), 0.35))
	add_child(ToyPart.ball(0.45, BeetleModel.COLLAR, Vector3(0, 0.58, -0.42), Vector3(1.2, 0.9, 0.7)))
	for spike in SPIKES:
		var part := ToyPart.lathe(PackedVector2Array([Vector2(0.15, -0.08), Vector2(0.13, 0.04),
				Vector2(0.07, spike.z * 0.8), Vector2(0.045, spike.z * 0.95), Vector2(0, spike.z)]),
				BeetleModel.HORN, Vector3(0, spike.y, spike.x), Vector3(spike.w, 0, 0), 0.15, 16)
		add_child(part)
	# Seen when it's on its back.
	for i in 3:
		add_child(_bead(0.32, BeetleModel.BELLY, Vector3(0, 0.27 - 0.015 * i, -0.02 + i * 0.27),
				Vector3(1.25 - i * 0.16, 0.5, 0.5)))


func _add_legs() -> void:
	for along in LEGS:
		for side: int in [-1, 1]:
			ToyPart.add_limb(self, [Vector3(side * 0.5, 0.4, along), Vector3(side * 0.82, 0.46, along * 1.3),
					Vector3(side * 0.95, FOOT_HEIGHT, along * FOOT_SPREAD)], [0.1, 0.105, 0.095], BeetleModel.DARK)


func _add_pincer(side: int) -> void:
	var hinge := Vector3(JAW_AT.x * side, JAW_AT.y, JAW_AT.z)
	var jaw := Node3D.new()
	jaw.name = "JawLeft" if side < 0 else "JawRight"
	jaw.position = hinge
	ToyPart.add_curve(jaw, Vector3.ZERO, Vector3(side * 0.8, 0.42, -1.12) - hinge,
			Vector3(side * 0.47, 0.44, -1.36) - hinge, 0.11, 0.045, BeetleModel.HORN)
	add_child(jaw)
	_jaws.append(jaw)


func _add_eye(side: int) -> void:
	var eye := Node3D.new()
	eye.position = Vector3(EYE_AT.x * side, EYE_AT.y, EYE_AT.z)
	eye.rotation_degrees = Vector3(40, side * -14, 0)
	eye.add_child(_bead(EYE_RADIUS * 1.16, BeetleModel.DARK, Vector3(0, 0, EYE_RADIUS * 0.25), Vector3.ONE))
	eye.add_child(_bead(EYE_RADIUS * 0.55, BeetleModel.INK, Vector3(0, 0, EYE_RADIUS * -0.6), Vector3(0.5, 1.15, 0.8)))
	add_child(eye)
	# A heavy brow, low in the middle: it scowls.
	ToyPart.add_limb(self, [Vector3(side * 0.08, 0.96, -0.86), Vector3(side * 0.42, 1.08, -0.68)],
			[0.075, 0.095], BeetleModel.COLLAR)


static func _bead(radius: float, color: Color, at: Vector3, stretch: Vector3) -> ToyPart:
	var bead := ToyPart.ball(radius, color, at, stretch, 0.0)
	bead.segments = 16
	return bead


static func _face_material() -> ShaderMaterial:
	if _face == null:
		_face = ShaderMaterial.new()
		_face.shader = BeetleModel.FACE
		_face.set_shader_parameter(&"kind", 3)
		_face.set_shader_parameter(&"base_color", BeetleModel.HEAD)
		_face.set_shader_parameter(&"radius", HEAD_RADIUS)
		_face.set_shader_parameter(&"tilt", 38.0)
	return _face
