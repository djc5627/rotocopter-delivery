@tool
class_name JettyModel
extends Node3D
## What the fishing spot looks like: a short jetty of crooked planks (RoughWood),
## a crooked frame at its end with the team's net bundled over it, and a bucket of water.
## The water is towards -Z, and the origin is on the bank.
##
## show_net() takes the net off the frame and runs its rope out to it. Its children are built
## when it loads (in the editor too) and have no owner, so they're never saved.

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

## The frame the net hangs over: the feet and tops of its two posts, and the beam's radius.
const FRAME_FEET: Array[Vector3] = [Vector3(-0.4, 0.08, -1.12), Vector3(0.4, 0.08, -1.16)]
const FRAME_TOPS: Array[Vector3] = [Vector3(-0.44, 1.0, -1.18), Vector3(0.42, 0.9, -1.1)]
const FRAME_RADIUS := 0.065
## Where on the frame the net's rope is tied.
const ROPE_AT := Vector3(0.41, 0.42, -1.13)
const ROPE_RADIUS := 0.032
const NET_COLOR := Color(0.93, 0.83, 0.6)
const BUCKET_AT := Vector3(0.26, 0.11, -0.12)
const WATER_COLOR := Color(0.3, 0.72, 0.95)

## 1 m of rope, up from this node: show_net() stretches it to the net.
var _rope: ToyPart
## The net over the beam.
var _bundle: Node3D


func _ready() -> void:
	var still := Node3D.new()
	still.name = "Still"
	add_child(still)
	_add_deck(still)
	_add_frame(still)
	_add_bucket(still)

	_rope = ToyPart.tube(Vector3.ZERO, Vector3.UP, ROPE_RADIUS, ROPE_RADIUS, RoughWood.ROPE, 0.0, 8)
	_rope.name = "Rope"
	add_child(_rope)
	_bundle = Node3D.new()
	_bundle.name = "Bundle"
	add_child(_bundle)
	_add_bundle(_bundle)
	if not Engine.is_editor_hint():
		ToyJoin.join(still)
		ToyJoin.join(_bundle)
	show_net(false)


## With the net [param out], its rope runs from the frame to [param tied_at] (world), on the
## net. Otherwise the net is bundled over the frame.
func show_net(out: bool, tied_at := Vector3.ZERO) -> void:
	_bundle.visible = not out
	_rope.visible = out
	if not out:
		return
	var end := to_local(tied_at)
	var along := ROPE_AT - end
	var length := maxf(along.length(), 0.01)
	var axis := Vector3.UP.cross(along)
	# Straight up, any level axis will do.
	axis = Vector3.RIGHT if axis.length_squared() < 0.000001 else axis.normalized()
	_rope.transform = Transform3D(Basis(axis, Vector3.UP.angle_to(along)).scaled_local(Vector3(1, length, 1)), end)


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


func _add_frame(to: Node3D) -> void:
	for i in 2:
		to.add_child(ToyPart.tube(FRAME_FEET[i], FRAME_TOPS[i], FRAME_RADIUS * 1.15, FRAME_RADIUS, RoughWood.BARK, 0.3))
	var over := (FRAME_TOPS[1] - FRAME_TOPS[0]).normalized() * 0.16
	to.add_child(ToyPart.tube(FRAME_TOPS[0] - over, FRAME_TOPS[1] + over, FRAME_RADIUS * 1.1, FRAME_RADIUS * 0.95,
			RoughWood.PLANK, 0.15))
	for top in FRAME_TOPS:
		to.add_child(ToyPart.ring(FRAME_RADIUS * 1.15, ROPE_RADIUS, RoughWood.ROPE, top - Vector3(0, 0.1, 0)))


## The net slung over the beam in lumps, with its floats dangling in front and behind.
func _add_bundle(to: Node3D) -> void:
	for i in 5:
		var along := (i + 0.5) / 5.0
		var at := FRAME_TOPS[0].lerp(FRAME_TOPS[1], along)
		var crooked := RoughWood.crooked(i, 5)
		to.add_child(ToyPart.ball(0.13, NET_COLOR.darkened(0.06 * (i % 2)), at + Vector3(0, -0.06 + crooked * 0.02, 0),
				Vector3(0.95, 1.5 + crooked * 0.2, 1.15)))
	for i in 8:
		var row := i % 4
		var side := -1.0 if i < 4 else 1.0
		var at := FRAME_TOPS[0].lerp(FRAME_TOPS[1], (row + 0.5) / 4.0)
		to.add_child(ToyPart.ball(0.11, NetModel.FLOAT_COLORS[(row + int(i / 4.0)) % 2],
				at + Vector3(0, -0.24 + RoughWood.crooked(i, 6) * 0.06, side * 0.17), Vector3(1.0, 0.95, 0.9)))


func _add_bucket(to: Node3D) -> void:
	to.add_child(ToyPart.lathe([Vector2(0, 0), Vector2(0.14, 0), Vector2(0.2, 0.27), Vector2(0.165, 0.27),
			Vector2(0.155, 0.2), Vector2(0, 0.2)], RoughWood.PALE, BUCKET_AT, Vector3.ZERO, 0.3, 28))
	to.add_child(ToyPart.ring(0.185, 0.026, RoughWood.NAIL.lightened(0.1), BUCKET_AT + Vector3(0, 0.18, 0)))
	to.add_child(ToyPart.lathe([Vector2(0, 0), Vector2(0.165, 0), Vector2(0, 0.012)], WATER_COLOR,
			BUCKET_AT + Vector3(0, 0.215, 0), Vector3.ZERO, 0.0))
