@tool
class_name RaiderModel
extends Node3D
## What the raider looks like: a customer gone wrong, in a floppy hood with a
## stubby beak, eyes that don't match and a jagged grin, with a sack of loot on its
## back. It faces -Z.
##
## One of these is one [member part] of it, because its arms are shown down or up
## (Thief). Every part is placed from between its feet. Its children are built when
## it loads (in the editor too) and have no owner, so they're never saved.

enum Part {
	## Everything but the arms.
	BODY,
	## An arm with nothing in it, reaching ahead.
	LEFT_ARM,
	RIGHT_ARM,
	## An arm holding a package up over its head.
	LEFT_ARM_UP,
	RIGHT_ARM_UP,
}

const CLOAK := Color(0.2, 0.2, 0.3)
const HOOD := Color(0.27, 0.27, 0.39)
const RED := Color(0.55, 0.16, 0.24)
const MASK := Color(0.9, 0.86, 0.7)
const OCHRE := Color(0.82, 0.55, 0.2)
const CLAW := Color(0.19, 0.18, 0.21)
const BURLAP := Color(0.68, 0.5, 0.31)
const PATCH := Color(0.5, 0.34, 0.24)
const STRING := Color(0.9, 0.79, 0.55)
const GOLD := Color(1.0, 0.76, 0.16)
const DARK_GOLD := Color(0.86, 0.52, 0.1)

const FACE := preload("res://common/shaders/toy_face.gdshader")
const HEAD_RADIUS := 0.4
const HEAD_HEIGHT := 1.18
const SACK_RADIUS := 0.4
## Shoulder, elbow and hand of the right arm. The left mirrors ARM_UP, and creeps
## lower than the right with nothing in it.
const RIGHT_ARM: Array[Vector3] = [Vector3(0.35, 0.84, -0.05), Vector3(0.78, 0.74, -0.2), Vector3(0.62, 1.02, -0.62)]
const LEFT_ARM: Array[Vector3] = [Vector3(-0.35, 0.84, -0.05), Vector3(-0.76, 0.6, -0.2), Vector3(-0.6, 0.66, -0.68)]
const ARM_UP: Array[Vector3] = [Vector3(0.35, 0.84, -0.05), Vector3(0.72, 1.25, -0.05), Vector3(0.4, 1.86, 0.0)]

static var _face: ShaderMaterial

@export var part := Part.BODY
## A gold sack instead of the burlap one: knocking the raider over is one of today's side
## jobs. Only for the BODY.
@export var gold_sack := false:
	set(value):
		if value == gold_sack:
			return
		gold_sack = value
		if _sack:
			_add_sack()

## The sack, which stays a node of its own as it can change.
var _sack: Node3D


func _ready() -> void:
	match part:
		Part.BODY:
			_add_body()
		Part.LEFT_ARM:
			_add_arm(LEFT_ARM, Vector3(0.3, 0.35, -1), Vector3(0, 0, -0.07))
		Part.RIGHT_ARM:
			_add_arm(RIGHT_ARM, Vector3(-0.3, 0.35, -1), Vector3(0, 0, -0.07))
		Part.LEFT_ARM_UP:
			var mirrored: Array[Vector3] = []
			for point in ARM_UP:
				mirrored.append(Vector3(-point.x, point.y, point.z))
			_add_arm(mirrored, Vector3(0.25, 1, 0), Vector3(0, 0.08, 0))
		Part.RIGHT_ARM_UP:
			_add_arm(ARM_UP, Vector3(-0.25, 1, 0), Vector3(0, 0.08, 0))
	if not Engine.is_editor_hint():
		var keep: Array[Node] = []
		if _sack:
			keep.append(_sack)
		ToyJoin.join(self, keep)


func _add_body() -> void:
	# Hunched, with a ragged hem.
	add_child(ToyPart.lathe([Vector2(0, 0.3), Vector2(0.44, 0.27), Vector2(0.5, 0.36), Vector2(0.46, 0.6),
			Vector2(0.38, 0.86), Vector2(0.25, 1.05), Vector2(0, 1.1)], CLOAK, Vector3(0, 0, 0.04), Vector3(-6, 0, 0),
			0.4, 54, 0.08, 9))
	add_child(ToyPart.ring(0.33, 0.085, RED, Vector3(0, 0.87, -0.03), Vector3(1.1, 1, 1.1)))
	for side: int in [-1, 1]:
		_add_foot(side)
	_add_sack()
	_add_hood()
	var head := MeshInstance3D.new()
	head.name = "Head"
	head.mesh = ToyMesh.ball(HEAD_RADIUS, 32)
	head.material_override = _face_material()
	head.position = Vector3(0, HEAD_HEIGHT, -0.1)
	head.scale = Vector3(1.06, 0.98, 0.95)
	add_child(head)
	# The beak: short, and high enough that the grin shows under it.
	ToyPart.add_curve(self, Vector3(0, HEAD_HEIGHT + 0.25, -0.38), Vector3(0, HEAD_HEIGHT + 0.36, -0.6),
			Vector3(0.02, HEAD_HEIGHT + 0.2, -0.68), 0.105, 0.035, OCHRE, 6)


func _add_foot(side: int) -> void:
	var ankle := Vector3(side * 0.24, 0.05, -0.2)
	ToyPart.add_limb(self, [Vector3(side * 0.16, 0.5, 0), ankle], [0.06, 0.055], OCHRE)
	for degrees: float in [-40.0, 0.0, 40.0, 180.0]:
		var angle := deg_to_rad(degrees + side * 14.0)
		var length := 0.15 if degrees == 180.0 else 0.3
		var tip := ankle + Vector3(sin(angle), 0, -cos(angle)) * length - Vector3(0, 0.01, 0)
		ToyPart.add_limb(self, [ankle, tip], [0.062, 0.05], OCHRE)
		var claw := ToyPart.ball(0.056, CLAW, tip, Vector3.ONE, 0.0)
		claw.segments = 12
		add_child(claw)


func _add_hood() -> void:
	add_child(ToyPart.ball(0.44, HOOD, Vector3(0, HEAD_HEIGHT + 0.02, 0.1), Vector3(1.05, 1.0, 0.95), 0.35))
	ToyPart.add_curve(self, Vector3(0, HEAD_HEIGHT + 0.24, 0.24), Vector3(0.05, HEAD_HEIGHT + 0.52, 0.6),
			Vector3(0.42, HEAD_HEIGHT + 0.06, 0.7), 0.27, 0.06, HOOD, 10)
	add_child(ToyPart.ball(0.1, RED, Vector3(0.45, HEAD_HEIGHT + 0.02, 0.72)))


## Puts the sack on its back, in place of the one it had.
func _add_sack() -> void:
	if _sack:
		_sack.free()
	var cloth := GOLD if gold_sack else BURLAP
	_sack = Node3D.new()
	_sack.name = "Sack"
	_sack.position = Vector3(0.12, 0.8, 0.58)
	_sack.rotation_degrees = Vector3(24, 0, 12)
	_sack.scale = Vector3.ONE * SACK_RADIUS
	_sack.add_child(ToyPart.lathe([Vector2(0, -0.95), Vector2(0.7, -0.85), Vector2(1, -0.2), Vector2(0.8, 0.5),
			Vector2(0.28, 0.95), Vector2(0.24, 1.05), Vector2(0.5, 1.35), Vector2(0, 1.25)], cloth, Vector3.ZERO,
			Vector3.ZERO, 0.35, 36, 0.025, 6))
	_sack.add_child(ToyPart.ring(0.28, 0.1, STRING, Vector3(0, 1, 0)))
	_sack.add_child(ToyPart.box(Vector3(0.62, 0.6, 0.125), DARK_GOLD if gold_sack else PATCH,
			Vector3(0.05, 0.16, 0.9), Vector3(-22, 0, 9), 0.05, 0.0))
	add_child(_sack)
	if not Engine.is_editor_hint():
		ToyJoin.join(_sack)


## An arm through [param points], whose fingers point along [param reach] from
## [param palm] past its end.
func _add_arm(points: Array[Vector3], reach: Vector3, palm: Vector3) -> void:
	ToyPart.add_limb(self, points, [0.1, 0.085, 0.085], HOOD)
	var hand := points[2] + palm
	var ahead := reach.normalized()
	var across := Vector3.RIGHT if absf(ahead.y) > 0.9 else ahead.cross(Vector3.UP).normalized()
	add_child(ToyPart.ball(0.12, MASK, hand, Vector3.ONE, 0.1))
	for spread: float in [-0.7, 0.0, 0.7]:
		var finger := ahead * cos(spread) + across * sin(spread)
		ToyPart.add_limb(self, [hand + finger * 0.06, hand + finger * 0.23], [0.045, 0.035], MASK)


static func _face_material() -> ShaderMaterial:
	if _face == null:
		_face = ShaderMaterial.new()
		_face.shader = FACE
		_face.set_shader_parameter(&"kind", 2)
		_face.set_shader_parameter(&"base_color", MASK)
		_face.set_shader_parameter(&"radius", HEAD_RADIUS)
		_face.set_shader_parameter(&"crown", HOOD)
	return _face
