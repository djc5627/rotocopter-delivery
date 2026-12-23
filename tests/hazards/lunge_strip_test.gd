extends GameTest
## The red strip that shows where a pest's lunge will hit, for a beetle and for the
## guard: it turns with the pest until the aim locks, then lies still while the pest
## lunges along it, as far as it really goes and hits. It's cut short at a safe zone,
## and gone after the lunge and when there won't be one.
##
## A bare world with a fresh elf and pest for each part. What's drawn is read from the
## strip's own transform, and compared with where the pest then goes.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const GUARD_SCENE := "res://entities/hazards/pest/guard.tscn"
## Not along an axis, so a strip that ignores the way it faces is wrong.
const WAY := Vector3(0.6, 0, -0.8)

var world: Node3D
var elf: Elf
var pest: Pest
var strip: LungeStrip


func run() -> void:
	await wait_frames(1)
	world = make_world()
	for path: String in [PEST_SCENE, GUARD_SCENE]:
		var kind := path.get_file().get_basename()
		await _points_where_it_goes(kind, path)
		await _safe_zone(kind, path)
		await _gone_when_beaten(kind, path)
		await _gone_when_it_loses_track(kind, path)


## The elf steps aside before the aim locks, and again after.
func _points_where_it_goes(kind: String, path: String) -> void:
	await _setup(path)
	check("%s: no strip while it's only spotted the elf" % kind, pest.state() == Pest.State.ALERTED
			and not strip.is_visible_in_tree(), "state %d" % pest.state())
	await _wind_up(kind)
	var turning := pest.windup_time - pest.aim_lock_time
	await wait_seconds(turning * 0.25)
	var before := _way()
	var early := strip.filled()
	elf.global_position = WAY.rotated(Vector3.UP, 0.6) * 1.8
	await wait_seconds(turning * 0.5)
	var after := _way()
	check("%s: it turns with the pest" % kind, before.angle_to(after) > 0.3 and after.angle_to(_facing()) < 0.01,
			"%.2f rad, %.3f off the way it faces" % [before.angle_to(after), after.angle_to(_facing())])
	check("%s: it fills up" % kind, early > 0.1 and strip.filled() > early + 0.3 and strip.filled() < 1.0,
			"%.2f, then %.2f" % [early, strip.filled()])
	var part := strip.fill_alpha()
	await wait_seconds(turning * 0.25 + 0.05)
	check("%s: it's full and solid once the aim locks" % kind, pest.state() == Pest.State.WINDING_UP
			and strip.filled() >= 1.0 and strip.fill_alpha() > part + 0.1,
			"%.2f full, %.2f opaque, %.2f before" % [strip.filled(), strip.fill_alpha(), part])
	var up := strip.global_basis.y
	check("%s: it lies flat just off the ground, though the pest is reared up" % kind,
			up.angle_to(Vector3.UP) < 0.001 and is_equal_approx(strip.global_position.y, pest.strip_height)
			and (pest.get_node("Visual") as Node3D).basis.y.angle_to(Vector3.UP) > 0.1, "up %s" % up)
	# Out of the way, so nothing ends the lunge early.
	elf.global_position = -WAY * 3.0
	var laid := strip.global_transform
	var from := pest.global_position
	await until(func() -> bool: return pest.state() == Pest.State.LUNGING, 2.0)
	await wait_seconds(pest.lunge_distance / pest.lunge_speed * 0.5)
	check("%s: it stays where it was while the pest lunges along it" % kind, pest.state() == Pest.State.LUNGING
			and strip.is_visible_in_tree() and strip.global_transform.is_equal_approx(laid)
			and pest.global_position.distance_to(from) > 0.5, "the pest went %.2f m" % pest.global_position.distance_to(from))
	await until(func() -> bool: return pest.state() == Pest.State.RECOVERING, 2.0)
	var went := flat(pest.global_position - from)
	check("%s: it pointed the way the lunge went" % kind, went.angle_to(_way(laid)) < 0.01,
			"%.3f rad off" % went.angle_to(_way(laid)))
	check("%s: it was as long as the lunge reached, and as wide" % kind, went.length() > 1.0
			and absf(_length(laid) - went.length() - pest.hit_range) < 0.02
			and absf(laid.basis.x.length() - pest.hit_range * 2.0) < 0.001,
			"%.2f by %.2f m, and it went %.2f m" % [_length(laid), laid.basis.x.length(), went.length()])
	check("%s: it's gone after the lunge" % kind, not strip.is_visible_in_tree())


## A safe zone across its way, first one that stops the lunge, then one only the tip
## of the strip gets to.
func _safe_zone(kind: String, path: String) -> void:
	for part: String in ["stops the lunge", "only its reach gets to"]:
		await _setup(path, Vector3.FORWARD, 1.0)
		var edge := 1.6 if part == "stops the lunge" else pest.lunge_distance + pest.safe_margin + 0.2
		var zone := SafeZone.new()
		zone.size = Vector2(20, 6)
		zone.center = Vector2(0, -edge - 3.0)
		world.add_child(zone)
		await _wind_up(kind)
		await until(func() -> bool: return strip.filled() >= 1.0, 2.0)
		var laid := strip.global_transform
		var travel: float = strip.get("_material").get_shader_parameter(&"travel")
		elf.global_position = Vector3.BACK * 3.0
		await until(func() -> bool: return pest.state() == Pest.State.RECOVERING, 2.0)
		var went := flat(pest.global_position).length()
		check("%s: with a safe zone that %s, the strip ends at its edge" % [kind, part],
				absf(_length(laid) - edge) < 0.01 and _length(laid) < pest.lunge_distance + pest.hit_range - 0.1,
				"%.2f m long, the zone is %.2f m away" % [_length(laid), edge])
		var stopped := went < edge - pest.safe_margin + 0.001 and went < pest.lunge_distance - 0.5 \
				if part == "stops the lunge" else is_equal_approx(went, pest.lunge_distance)
		check("%s: and its round end is where the lunge stopped" % kind, pest.state() == Pest.State.RECOVERING
				and stopped and absf(travel - went) < 0.005, "drawn at %.3f m, stopped at %.3f m" % [travel, went])
		zone.free()


## A hit that doesn't beat it leaves the strip, as the lunge still comes.
func _gone_when_beaten(kind: String, path: String) -> void:
	await _setup(path)
	pest.max_health = 2
	await _wind_up(kind)
	pest.take_hit(Vector3.RIGHT)
	await wait_frames(2)
	check("%s: hit but not beaten, it still shows" % kind, pest.state() == Pest.State.WINDING_UP
			and strip.is_visible_in_tree(), "state %d" % pest.state())
	pest.take_hit(Vector3.RIGHT)
	await wait_frames(1)
	check("%s: beaten as it winds up, it's gone" % kind, pest.state() == Pest.State.DOWN
			and not strip.is_visible_in_tree(), "state %d" % pest.state())


func _gone_when_it_loses_track(kind: String, path: String) -> void:
	await _setup(path)
	await _wind_up(kind)
	elf.hearts().hit(elf.hearts().max_hearts, Vector3.BACK)
	await wait_frames(2)
	check("%s: losing track as it winds up, it's gone" % kind, pest.state() == Pest.State.PATROLLING
			and not strip.is_visible_in_tree(), "state %d" % pest.state())


## A new pest at the origin, from [param path], with an elf [param gap] m away along
## [param way], two frames after it's sent out.
func _setup(path: String, way := WAY, gap := 1.8) -> void:
	for node: Node in [elf, pest]:
		if is_instance_valid(node):
			node.free()
	elf = add_scene(ELF_SCENE, way * gap, world) as Elf
	pest = add_scene(path, Vector3.ZERO, world) as Pest
	pest.start(PackedVector3Array([Vector3.ZERO]), PackedVector3Array(), true)
	strip = pest.get_node("LungeStrip") as LungeStrip
	await wait_frames(2)


## Waits until it's winding up, with its strip showing.
func _wind_up(kind: String) -> void:
	await until(func() -> bool: return pest.state() == Pest.State.WINDING_UP, 2.0)
	await wait_frames(2)
	check("setup (%s): it's winding up, and the strip shows" % kind, pest.state() == Pest.State.WINDING_UP
			and strip.is_visible_in_tree() and _length(strip.global_transform) > 1.0, "state %d" % pest.state())


## The way (flat, unit) the strip points, as it is or as it was ([param laid]).
func _way(laid := strip.global_transform) -> Vector3:
	return flat(-laid.basis.z).normalized()


func _facing() -> Vector3:
	return flat(-pest.global_basis.z).normalized()


## How far (m) from where it starts the strip [param laid] goes.
func _length(laid: Transform3D) -> float:
	return laid.basis.z.length()
