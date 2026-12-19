extends GameTest
## Characters stay on the ground where they're placed, standers stand, and
## pacers walk their beat.

const CHARACTER := "res://entities/characters/character.tscn"

var frame := 0
var folks: Array[Character] = []
var starts := {}
var max_moved := {}


func run() -> void:
	var world := make_world()
	# [name, customer, routine, position]
	for spec: Array in [
			["Folk1", true, Character.Routine.PACE_ALONG, Vector3(-9, 0, 0)],
			["Folk2", false, Character.Routine.STAND, Vector3(-3, 0, 0)],
			["Folk3", false, Character.Routine.PACE_ALONG, Vector3(3, 0, 4)],
			["Folk5", false, Character.Routine.STAND, Vector3(9, 0, 0)]]:
		var c: Character = (load(CHARACTER) as PackedScene).instantiate()
		c.name = spec[0]
		c.is_customer = spec[1]
		c.routine = spec[2]
		c.position = spec[3]
		world.add_child(c)
		# Walk along x; set_beat drops the direction for standers.
		c.set_beat(c.global_transform, Vector3.RIGHT)
		folks.append(c)
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame == 5:
		for c: Character in folks:
			starts[c.name] = c.global_position
	if frame > 5:
		for c: Character in folks:
			max_moved[c.name] = maxf(max_moved.get(c.name, 0.0), c.global_position.distance_to(starts[c.name]))
	if frame < 600:
		return false
	for c: Character in folks:
		var moved: float = max_moved[c.name]
		# Ground height under the character.
		var q := PhysicsRayQueryParameters3D.create(c.global_position + Vector3.UP * 3, c.global_position + Vector3.DOWN * 3, 1)
		var hit := c.get_world_3d().direct_space_state.intersect_ray(q)
		var ground_y: float = hit.position.y if hit else -99.0
		var ground_gap := c.global_position.y - ground_y
		var walks := c.routine != Character.Routine.STAND
		var seg := c.beat_end - c.beat_start
		var t := clampf((c.global_position - c.beat_start).dot(seg) / maxf(seg.length_squared(), 0.0001), 0, 1)
		var on_beat := c.beat_start + seg * t
		var off_beat := Vector2(on_beat.x - c.global_position.x, on_beat.z - c.global_position.z).length() if walks else 0.0
		check("%s: on ground (gap %.2f), moved %.2f m, off beat %.2f, layer %d" % [
				c.name, ground_gap, moved, off_beat, c.collision_layer],
				absf(ground_gap) < 0.1 and (moved > 0.3) == walks and off_beat < 0.3 and c.collision_layer == 16)
	complete()
	return false
