@tool
class_name GuardModel
extends Node3D
## What the guard looks like: a beetle half as big again, facing -Z, with one high
## round shell, a ridge of blunt spikes down its back, a thick horn curving up
## between short pincers, and heavy brows. Its eyes aren't here: they're the pest's
## own (EyeLeft, EyeRight in guard.tscn), so they can flash.
##
## Built when it loads, like BeetleModel, in the beetle's colours. All guards share
## their meshes.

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

static var _face: ShaderMaterial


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
		ToyJoin.join(self)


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
					Vector3(side * 0.95, 0.1, along * 1.45)], [0.1, 0.105, 0.095], BeetleModel.DARK)


func _add_pincer(side: int) -> void:
	ToyPart.add_curve(self, Vector3(side * 0.4, 0.4, -0.95), Vector3(side * 0.8, 0.42, -1.12),
			Vector3(side * 0.47, 0.44, -1.36), 0.11, 0.045, BeetleModel.HORN)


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
