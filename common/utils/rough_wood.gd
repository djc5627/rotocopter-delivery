class_name RoughWood
extends RefCounted
## ToyParts for things the elves knocked together from rough wood, such as the
## bridges and the jetty: crooked planks with nails, and stumpy posts.
##
## How crooked a piece is comes from its number in the row, not a random roll, so
## it's the same every time and nothing else's rolls shift.

const PLANK := Color(0.64, 0.45, 0.29)
const BARK := Color(0.4, 0.27, 0.18)
## Fresh wood: a sawn end, or a new board.
const PALE := Color(0.84, 0.66, 0.44)
const NAIL := Color(0.34, 0.33, 0.37)
const ROPE := Color(0.9, 0.79, 0.55)

const NAIL_RADIUS := 0.034
const ROPE_RADIUS := 0.034


## From -1 to 1, always the same for piece [param i] and [param what] about it.
static func crooked(i: int, what: int) -> float:
	return sin(i * 12.9898 + what * 78.233)


## Adds plank [param i] of a row to [param to]: [param size] with its middle about
## at [param at], and a nail near each end of its longer side (X or Z),
## [param nail_inset] in from there (m).
static func add_plank(to: Node3D, i: int, size: Vector3, at: Vector3, nail_inset: float) -> void:
	var along := Vector3.RIGHT if size.x > size.z else Vector3.BACK
	var half := (size * along).length() * 0.5
	var tone := crooked(i, 2)
	var color := PLANK.lightened(0.09) if tone > 0.35 else (PLANK.darkened(0.1) if tone < -0.35 else PLANK)
	var middle := at + along * crooked(i, 3) * 0.045
	to.add_child(ToyPart.box(size + along * (0.08 + crooked(i, 1) * 0.09), color, middle,
			Vector3(0, crooked(i, 4) * 2.4, 0), 0.028, 0.15))
	for side: int in [-1, 1]:
		var nail := ToyPart.ball(NAIL_RADIUS, NAIL, middle + along * side * (half - nail_inset)
				+ Vector3(0, size.y * 0.5, 0), Vector3(1, 0.5, 1), 0.0)
		nail.segments = 10
		to.add_child(nail)


## Adds a log post standing at [param at] to [param to], [param tall] high, that
## leans by [param lean] (degrees), with rope round it if [param roped].
static func add_post(to: Node3D, at: Vector3, tall: float, thick: float, lean: Vector3, roped: bool) -> void:
	var post := Node3D.new()
	post.position = at
	post.rotation_degrees = lean
	post.add_child(ToyPart.lathe([Vector2(0, -0.12), Vector2(thick * 1.12, -0.12), Vector2(thick, tall - 0.03),
			Vector2(thick * 0.86, tall), Vector2(0, tall)], BARK, Vector3.ZERO, Vector3(0, at.x * 70, 0), 0.35, 20, 0.06, 5))
	post.add_child(ToyPart.lathe([Vector2(0, 0), Vector2(thick * 0.8, 0), Vector2(thick * 0.72, 0.018), Vector2(0, 0.02)],
			PALE, Vector3(0, tall, 0), Vector3.ZERO, 0.0, 16))
	post.add_child(_ring(thick * 0.4, 0.012, PLANK, tall + 0.018))
	if roped:
		for turn in 2:
			post.add_child(_ring(thick, ROPE_RADIUS, ROPE, 0.17 + turn * 0.06))
	to.add_child(post)


static func _ring(radius: float, thickness: float, color: Color, height: float) -> ToyPart:
	var ring := ToyPart.ring(radius, thickness, color, Vector3(0, height, 0))
	ring.segments = 20
	return ring
