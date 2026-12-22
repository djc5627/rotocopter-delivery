class_name CustomerLook
extends Node3D
## What a customer looks like: a pale mask with staring eyes and too many teeth, a
## frilled collar, long arms and big bird feet. Each Character.Look has its own
## body shape and something small on its head.
##
## dress() puts it on a Character's own nodes: this node under Body, the feet under
## LegL and LegR, a hand under each fist. Those are what the Character and its
## ragdoll move about. The arms are redrawn every frame from the shoulders to
## wherever the fists are.
##
## To change a look, change its row in SHAPES or its _add_ function. Heights are
## above the feet, in m.

const NODE_NAME := &"Look"

const PALE := Color(0.7, 0.81, 0.93)
const DEEP := Color(0.36, 0.45, 0.68)
const FRILL := Color(0.93, 0.9, 0.84)
const GOLD := Color(0.93, 0.66, 0.16)
const PLUM := Color(0.36, 0.2, 0.32)
const CREAM := Color(0.96, 0.91, 0.8)
const CAP_RED := Color(0.62, 0.3, 0.36)
const FELT := Color(0.3, 0.24, 0.26)

const FACE := preload("res://common/shaders/toy_face.gdshader")
const HEAD_RADIUS := 0.42
## The middle of the head, for a body that's raised by 0.
const HEAD_HEIGHT := 1.17
const SHOULDER := Vector3(0.33, 0.78, 0.0)
const HAND_RADIUS := 0.115
## Where the pupils point (see toy_face.gdshader).
const STARE := Vector2(-0.7, 0.4)
## The ragdoll's torso, from the robe's hem to the top of the head.
const TORSO_RADIUS := 0.36
const TORSO_BOTTOM := 0.46

## Each look's body: how wide, tall and deep the head is (the robe is as wide and
## deep), how much higher or lower the body stands, how wide the grin is, and how
## high the top of what it wears is.
const SHAPES := {
	Character.Look.SPROUTS: {"size": Vector3(1.0, 1.0, 1.0), "up": 0.0, "grin": 1.0, "top": 1.95},
	Character.Look.HAIR: {"size": Vector3(0.9, 1.1, 0.94), "up": 0.1, "grin": 0.88, "top": 1.95},
	Character.Look.BOWLER: {"size": Vector3(1.14, 0.9, 1.04), "up": -0.1, "grin": 1.08, "top": 1.75},
}

## The joined meshes and the faces made so far, by name and look.
static var _meshes: Dictionary[String, Mesh] = {}
static var _faces: Dictionary[int, ShaderMaterial] = {}

## Which of SHAPES this is.
var look := Character.Look.SPROUTS

var _headgear: MeshInstance3D
var _arms: Array[MeshInstance3D] = []
var _fists: Array[Node3D] = []


## Dresses the character whose Visual node is [param visual], in place of its
## plain meshes.
static func dress(visual: Node3D, new_look: Character.Look) -> CustomerLook:
	var body := visual.get_node("Body") as MeshInstance3D
	for part: String in ["Body", "LegL", "LegR", "Fist", "FistL"]:
		(visual.get_node(part) as MeshInstance3D).mesh = null
	for part: String in ["EyeL", "EyeR", "Grin"]:
		(visual.get_node(part) as Node3D).visible = false

	var worn := CustomerLook.new()
	worn.name = NODE_NAME
	worn.look = new_look
	worn.position = -body.position
	worn._fists = [visual.get_node("Fist") as Node3D, visual.get_node("FistL") as Node3D]
	worn._build()
	body.add_child(worn)
	for side: int in [-1, 1]:
		var leg := visual.get_node("LegL" if side < 0 else "LegR") as Node3D
		_add_mesh(leg, "Foot", _joined("Foot%d" % side, new_look, _add_foot.bind(side, worn.up()))).position = -leg.position
	for fist in worn._fists:
		_add_mesh(fist, "Hand", _joined("Hand", new_look, _add_hand))
	return worn


## How much higher the body stands than the plainest one, in m.
func up() -> float:
	return SHAPES[look]["up"]


## How high the top of the head is, with what's on it, in m.
func top() -> float:
	return SHAPES[look]["top"]


## Where the right hand is with nothing to do.
func hand_at_rest() -> Vector3:
	return Vector3(0.52, 0.62 + up(), -0.16)


## Where the right hand is held up to wave or shake: beside the head.
func hand_up() -> Vector3:
	return Vector3(HEAD_RADIUS * (SHAPES[look]["size"] as Vector3).x + 0.28, 1.36 + up(), -0.06)


## How high the top of the bare head is, in m.
func crown() -> float:
	return HEAD_HEIGHT + up() + HEAD_RADIUS * (SHAPES[look]["size"] as Vector3).y


## Shows or hides what's on its head (for when it wears a cap instead).
func show_headgear(shown: bool) -> void:
	_headgear.visible = shown


func _process(_delta: float) -> void:
	_reach()


## Stretches each arm from its shoulder to its fist.
func _reach() -> void:
	for i in 2:
		var shoulder := _shoulder(i)
		var to_fist := to_local(_fists[i].global_position) - shoulder
		var length := to_fist.length()
		if length < 0.01:
			continue
		var turn := _turn_from_up(to_fist / length)
		_arms[i].transform = Transform3D(turn.scaled_local(Vector3(1.0, length, 1.0)), shoulder)
		# The fingers carry on the way the arm points.
		var hand := _fists[i].get_node(^"Hand") as Node3D
		hand.global_basis = (global_basis * turn).orthonormalized()


func _shoulder(i: int) -> Vector3:
	var wide := (SHAPES[look]["size"] as Vector3).x
	return Vector3(SHOULDER.x * wide * (1.0 if i == 0 else -1.0), SHOULDER.y + up(), SHOULDER.z)


static func _turn_from_up(way: Vector3) -> Basis:
	var axis := Vector3.UP.cross(way)
	# Straight up or down, any level axis will do.
	axis = Vector3.RIGHT if axis.length_squared() < 0.000001 else axis.normalized()
	return Basis(axis, Vector3.UP.angle_to(way))


func _build() -> void:
	var size: Vector3 = SHAPES[look]["size"]
	_add_mesh(self, "Robe", _joined("Robe", look, _add_robe.bind(size)), Vector3(0, up(), 0))

	var head := MeshInstance3D.new()
	head.name = "Head"
	head.mesh = ToyMesh.ball(HEAD_RADIUS, 32)
	head.material_override = _face(look)
	head.position = Vector3(0, HEAD_HEIGHT + up(), 0)
	head.scale = size
	add_child(head)

	var builder: Callable = {
		Character.Look.SPROUTS: _add_sprouts, Character.Look.HAIR: _add_hair, Character.Look.BOWLER: _add_bowler,
	}[look]
	_headgear = _add_mesh(self, "Headgear", _joined("Headgear", look, builder),
			Vector3(0, crown() - 0.03 * size.y, 0.1))
	_headgear.rotation_degrees.x = 16.0

	for i in 2:
		_arms.append(_add_mesh(self, "Arm%d" % i, _joined("Arm", look, _add_arm), _shoulder(i)))


static func _add_robe(to: Node3D, size: Vector3) -> void:
	var wide := Vector3(size.x, 1.0, size.z)
	var robe := ToyPart.lathe([Vector2(0, 0.46), Vector2(0.24, 0.5), Vector2(0.37, 0.64), Vector2(0.36, 0.8),
			Vector2(0.27, 1.0), Vector2(0, 1.05)], DEEP)
	robe.scale = wide
	to.add_child(robe)
	# Frilled, like the ring round a mushroom's stem.
	var frill := ToyPart.lathe([Vector2(0.28, 0.9), Vector2(0.5, 0.74), Vector2(0.54, 0.77), Vector2(0.5, 0.84),
			Vector2(0.3, 1.0)], FRILL, Vector3.ZERO, Vector3.ZERO, 0.35, 66, 0.07, 11)
	frill.scale = wide
	to.add_child(frill)


## A leg and its foot, with three toes in front and one behind.
static func _add_foot(to: Node3D, side: int, raised: float) -> void:
	var ankle := Vector3(side * 0.31, 0.05, -0.14)
	to.add_child(ToyPart.tube(ankle, Vector3(side * 0.18, 0.62 + raised, 0.02), 0.055, 0.065, GOLD))
	to.add_child(_bead(0.09, GOLD, ankle, Vector3(1, 0.7, 1)))
	for degrees: float in [-38.0, 0.0, 38.0, 180.0]:
		var angle := deg_to_rad(degrees + side * 12)
		var length := 0.15 if degrees == 180.0 else 0.27
		var tip := ankle + Vector3(sin(angle), 0, -cos(angle)) * length - Vector3(0, 0.02, 0)
		to.add_child(ToyPart.tube(ankle, tip, 0.062, 0.05, GOLD))
		to.add_child(_bead(0.055, PLUM, tip, Vector3(0.9, 0.8, 0.9)))


## 1 m long, up from the shoulder: _reach() stretches it.
static func _add_arm(to: Node3D) -> void:
	to.add_child(ToyPart.tube(Vector3.ZERO, Vector3.UP, 0.06, 0.05, DEEP, 0.0))


## Its fingers point up.
static func _add_hand(to: Node3D) -> void:
	to.add_child(ToyPart.ball(HAND_RADIUS, DEEP, Vector3.ZERO, Vector3(1, 1, 0.8), 0.15))
	for spread: float in [-0.6, 0.0, 0.6]:
		to.add_child(_bead(0.05, DEEP, Vector3(sin(spread) * 0.12, cos(spread) * 0.11, 0), Vector3(1, 1.4, 1)))


## Little mushrooms growing out of its head.
static func _add_sprouts(to: Node3D) -> void:
	for spot: Array in [[Vector3(-0.04, -0.03, 0.02), 1.25, 8.0], [Vector3(0.19, -0.06, 0.05), 0.85, -22.0],
			[Vector3(-0.2, -0.08, 0.1), 0.75, 28.0]]:
		var sprout := Node3D.new()
		sprout.position = spot[0]
		sprout.rotation_degrees = Vector3(6, 0, spot[2])
		sprout.scale = Vector3.ONE * (spot[1] as float)
		sprout.add_child(ToyPart.lathe([Vector2(0.045, 0), Vector2(0.035, 0.18)], CREAM, Vector3.ZERO, Vector3.ZERO, 0.3, 12))
		sprout.add_child(ToyPart.lathe([Vector2(0.04, 0.15), Vector2(0.14, 0.13), Vector2(0.15, 0.17), Vector2(0.09, 0.27),
				Vector2(0, 0.3)], CAP_RED, Vector3.ZERO, Vector3.ZERO, 0.3, 18))
		to.add_child(sprout)


## Lank, dark and parted, with two bits that stick up.
static func _add_hair(to: Node3D) -> void:
	const LENGTHS := [0.3, 0.38, 0.33, 0.42, 0.36, 0.43, 0.32, 0.39, 0.29]
	for i in LENGTHS.size():
		var angle := deg_to_rad(-120 + i * 30)
		var way := Vector3(sin(angle), 0, cos(angle)) * (LENGTHS[i] as float)
		var bend := way * 0.6 + Vector3(0, 0.07, 0)
		to.add_child(ToyPart.tube(Vector3.ZERO, bend, 0.075, 0.075, PLUM))
		to.add_child(_bead(0.075, PLUM, bend, Vector3.ONE))
		to.add_child(ToyPart.tube(bend, way * 1.05 + Vector3(0, -0.12, 0), 0.075, 0.02, PLUM))
	to.add_child(ToyPart.tube(Vector3(0, 0.03, 0), Vector3(0.09, 0.22, -0.02), 0.045, 0.012, PLUM))
	to.add_child(ToyPart.tube(Vector3(0, 0.03, 0), Vector3(-0.07, 0.2, 0.04), 0.045, 0.012, PLUM))


## A bowler that's too small for it.
static func _add_bowler(to: Node3D) -> void:
	var hat := Node3D.new()
	hat.position = Vector3(0.05, -0.03, 0)
	hat.rotation_degrees.z = -14.0
	hat.add_child(ToyPart.lathe([Vector2(0, 0), Vector2(0.27, 0.0), Vector2(0.29, 0.035), Vector2(0.27, 0.055),
			Vector2(0.18, 0.05), Vector2(0.19, 0.16), Vector2(0.15, 0.25), Vector2(0.07, 0.29), Vector2(0, 0.295)],
			FELT, Vector3.ZERO, Vector3.ZERO, 0.2))
	hat.add_child(ToyPart.ring(0.185, 0.022, CREAM, Vector3(0, 0.085, 0)))
	to.add_child(hat)


static func _bead(radius: float, color: Color, at: Vector3, stretch: Vector3) -> ToyPart:
	var bead := ToyPart.ball(radius, color, at, stretch, 0.0)
	bead.segments = 10
	return bead


## The mesh of the parts [param builder] adds to the node it's given, made once
## for each look.
static func _joined(part_name: String, for_look: Character.Look, builder: Callable) -> Mesh:
	var key := "%s %d" % [part_name, for_look]
	if not _meshes.has(key):
		var model := Node3D.new()
		builder.call(model)
		_meshes[key] = ToyJoin.join(model).mesh
		model.free()
	return _meshes[key]


static func _add_mesh(to: Node3D, node_name: String, mesh: Mesh, at := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = ToyJoin.material()
	instance.position = at
	to.add_child(instance)
	return instance


static func _face(for_look: Character.Look) -> ShaderMaterial:
	if not _faces.has(for_look):
		var face := ShaderMaterial.new()
		face.shader = FACE
		face.set_shader_parameter(&"kind", 1)
		face.set_shader_parameter(&"base_color", PALE)
		face.set_shader_parameter(&"radius", HEAD_RADIUS)
		face.set_shader_parameter(&"look", STARE)
		face.set_shader_parameter(&"crown", DEEP)
		face.set_shader_parameter(&"wide", SHAPES[for_look]["grin"])
		_faces[for_look] = face
	return _faces[for_look]
