@tool
class_name JettyModel
extends Node3D
## What the fishing spot looks like: a short jetty of crooked planks (RoughWood),
## a fishing rod propped on a forked stick, and a bucket of water. The water is
## towards -Z, and the origin is on the bank.
##
## show_line() moves the line and the bobber on the rod. Its children are built
## when it loads (in the editor too) and have no owner, so they're never saved.

const BOBBER := preload("res://world/props/fishing_spot/bobber.tscn")
const PLANKS := 7
## Each plank: across the jetty, how thick, and along it, and the distance from one
## to the next (m).
const PLANK_SIZE := Vector3(0.98, 0.08, 0.24)
const PLANK_PITCH := 0.275
## The middle of the first plank, on the bank.
const FIRST_PLANK := Vector3(0, 0.07, 0.3)
## Where the posts stand (x, z) and how tall they are (y), in m.
const POSTS: Array[Vector3] = [Vector3(-0.52, 0.38, 0.12), Vector3(0.52, 0.34, 0.12), Vector3(-0.5, 0.42, -1.34),
	Vector3(0.5, 0.36, -1.34)]
const POST_RADIUS := 0.115

## The rod, from its grip to its tip.
const ROD_FOOT := Vector3(-0.36, 0.14, -0.35)
const ROD_TIP := Vector3(-0.1, 1.12, -1.72)
const ROD_COLOR := Color(0.47, 0.36, 0.28)
const GRIP_COLOR := Color(0.55, 0.16, 0.24)
const LINE_COLOR := Color(0.97, 0.95, 0.88)
const LINE_RADIUS := 0.014
## The top of the bobber above its middle, and how far it hangs under the rod's
## tip when there's no line out (m).
const BOBBER_TOP := 0.14
const HANG := 0.36
const BUCKET_AT := Vector3(0.26, 0.11, -0.12)
const WATER_COLOR := Color(0.3, 0.72, 0.95)

## 1 m of line, up from this node: show_line() stretches it to the bobber.
var _line: ToyPart
## The bobber hanging from the rod.
var _hanging: Node3D


func _ready() -> void:
	var still := Node3D.new()
	still.name = "Still"
	add_child(still)
	_add_deck(still)
	_add_rod(still)
	_add_bucket(still)

	_line = ToyPart.tube(Vector3.ZERO, Vector3.UP, LINE_RADIUS, LINE_RADIUS, LINE_COLOR, 0.0, 6)
	_line.name = "Line"
	add_child(_line)
	_hanging = BOBBER.instantiate() as Node3D
	_hanging.name = "Hanging"
	_hanging.position = ROD_TIP - Vector3(0, HANG, 0)
	add_child(_hanging)
	if not Engine.is_editor_hint():
		ToyJoin.join(still)
	show_line(false)


## With the line [param out], runs it from the rod to the bobber at
## [param bobber] (world). Otherwise the bobber hangs from the rod.
func show_line(out: bool, bobber := Vector3.ZERO) -> void:
	_hanging.visible = not out
	var end := (to_local(bobber) if out else _hanging.position) + Vector3(0, BOBBER_TOP, 0)
	var along := ROD_TIP - end
	var length := maxf(along.length(), 0.01)
	var axis := Vector3.UP.cross(along)
	# Straight up, any level axis will do.
	axis = Vector3.RIGHT if axis.length_squared() < 0.000001 else axis.normalized()
	_line.transform = Transform3D(Basis(axis, Vector3.UP.angle_to(along)).scaled_local(Vector3(1, length, 1)), end)


func _add_deck(to: Node3D) -> void:
	for side: int in [-1, 1]:
		to.add_child(ToyPart.tube(Vector3(side * 0.33, 0.02, 0.4), Vector3(side * 0.33, 0.02, -1.4), 0.07, 0.07,
				RoughWood.BARK))
	for i in PLANKS:
		RoughWood.add_plank(to, i, PLANK_SIZE, FIRST_PLANK - Vector3(0, 0, i * PLANK_PITCH), 0.15)
	for post in POSTS:
		# Only the nearest post at the end has a rope: a boat might tie up there.
		RoughWood.add_post(to, Vector3(post.x, 0, post.z), post.y, POST_RADIUS,
				Vector3(post.z * 3.0, 0, post.x * -2.0), post == POSTS[3])


func _add_rod(to: Node3D) -> void:
	ToyPart.add_curve(to, ROD_FOOT, ROD_FOOT.lerp(ROD_TIP, 0.6) + Vector3(0, 0.12, 0), ROD_TIP, 0.05, 0.024, ROD_COLOR)
	ToyPart.add_limb(to, [ROD_FOOT + Vector3(0, -0.02, 0.05), ROD_FOOT.lerp(ROD_TIP, 0.2) + Vector3(0, 0.02, 0)],
			[0.068, 0.062], GRIP_COLOR)
	var fork := ROD_FOOT.lerp(ROD_TIP, 0.4) + Vector3(0, 0.03, 0)
	ToyPart.add_limb(to, [Vector3(fork.x, 0.1, fork.z), fork], [0.045, 0.04], RoughWood.BARK)
	for side: int in [-1, 1]:
		ToyPart.add_limb(to, [fork - Vector3(0, 0.05, 0), fork + Vector3(side * 0.11, 0.12, 0)], [0.036, 0.03],
				RoughWood.BARK)


func _add_bucket(to: Node3D) -> void:
	to.add_child(ToyPart.lathe([Vector2(0, 0), Vector2(0.14, 0), Vector2(0.2, 0.27), Vector2(0.165, 0.27),
			Vector2(0.155, 0.2), Vector2(0, 0.2)], RoughWood.PALE, BUCKET_AT, Vector3.ZERO, 0.3, 28))
	to.add_child(ToyPart.ring(0.185, 0.026, RoughWood.NAIL.lightened(0.1), BUCKET_AT + Vector3(0, 0.18, 0)))
	to.add_child(ToyPart.lathe([Vector2(0, 0), Vector2(0.165, 0), Vector2(0, 0.012)], WATER_COLOR,
			BUCKET_AT + Vector3(0, 0.215, 0), Vector3.ZERO, 0.0))
