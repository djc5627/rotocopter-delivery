extends GameTest
## A pest on the greybox board (Wild): it walks a two-point
## beat back and forth, standing patrol_pause at each point facing the way it
## walked in; sees all round it out to spot_range (a carrier behind it or
## beside it, or a loose box with eats_boxes) and no further; spots an empty-handed elf within spot_range as it does
## a carrier, and is ALERTED for alert_time (standing still) before it chases; with eats_boxes, prefers a loose box over a carrier at the same distance
## (bait_bonus); loses track when its carrier walks into the post office and
## walks back to its route; and never steps into a safe zone grown by
## safe_margin, even chasing a carrier whose straight line crosses a yard.
## Its cues: the "!" shows only while ALERTED; the sight circle (SightWedge)
## shows while it patrols (not chasing or down), stays flat, goes all the way
## round, and is spot_range in radius, following it when it changes.
##
## The day is held in its countdown (Day off) and the thief spawner is
## off, so no customers or thieves come. Wild's own safe zones are cleared and
## its beetles drop nothing, so they get up again. The board's elves are borrowed: Elf1
## as the one it goes for, Elf2 left in the post office.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
## A two-point beat on open ground in front of the post office (Wild's own
## safe zones are cleared).
const BEAT: Array[Vector3] = [Vector3(-2.5, 0, 0.7), Vector3(1.5, 0, 0.7)]
## Inside the post office room.
const INSIDE := Vector3(-1, 0, -5.2)
## Where a fenced home goes, facing the front, with room either side.
const YARD_HOME_AT := Vector3(3, 0, 1.2)
## The distance, in m, the parts that aren't about spot_range put targets at,
## and the spot_range they give the pest to see that far.
const NEAR := 4.0
const FAR_SIGHT := 5.0
## How far, in m, inside or outside spot_range a target stands.
const HAIR := 0.2

var level: Node
var elf: Elf
var other_elf: Elf
var pest: Pest


func run() -> void:
	RunState.reset()
	level = load_level(LEVEL)
	await wait_frames(3)
	for node in level.find_children("*", "Day", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for node in level.find_children("*", "ThiefSpawner", true, false):
		(node as ThiefSpawner).enabled = false
	# The beetles here work ground in Wild's safe zones, and get up
	# again after a knock-over.
	clear_village_safe_zone()
	pests_get_up()
	var elves: Array[Elf] = []
	for node in get_nodes_in_group(&"players"):
		if node is Elf:
			elves.append(node)
	elves.sort_custom(func(a: Elf, b: Elf) -> bool: return a.player_index < b.player_index)
	check("the board has two elves", elves.size() == 2, "found %d" % elves.size())
	if elves.size() < 2:
		return
	elf = elves[0]
	other_elf = elves[1]
	other_elf.global_position = INSIDE + Vector3(2, 0, 0)

	_scene_parts()
	await _patrol()
	await _all_round()
	await _empty_hands()
	await _bait()
	await _lose_track()
	await _safe_edge()
	await _leave()


func _scene_parts() -> void:
	var fresh: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	var zone := fresh.get_node_or_null("BonkZone") as Area3D
	check("its BonkZone is on layer 16 and hits nothing itself", zone != null
			and zone.collision_layer == Character.CHARACTER_LAYER and zone.collision_mask == 0)
	check("from_collider finds it from its BonkZone or itself", Pest.from_collider(zone) == fresh
			and Pest.from_collider(fresh) == fresh and Pest.from_collider(elf) == null)
	check("it has the parts the later steps use", fresh.get_node_or_null("Visual/HeldPackage") != null
			and fresh.get_node_or_null("Shout") is Label3D and fresh.get_node_or_null("Visual/EyeLeft") != null)
	var circle := fresh.get_node_or_null("SightWedge") as MeshInstance3D
	check("it has an Alert label and a SightWedge on its root", fresh.get_node_or_null("Alert") is Label3D
			and circle != null and circle.get_parent() == fresh)
	check("the circle casts no shadow", circle != null
			and circle.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	fresh.free()


## Walks the beat from its first point: it reaches the second point, stands
## there about patrol_pause without turning from the way it walked in, then
## heads back to the first, never stopping between the points.
func _patrol() -> void:
	var route := PackedVector3Array(BEAT)
	for point in route:
		check("route point %s is clear of safe zones" % point, not SafeZones.contains(self, point, 0.5))
	_start_pest(route, PackedVector3Array([route[0]]))
	await wait_frames(2)
	check("it starts at its edge and patrols", pest.global_position.distance_to(route[0]) < 0.3
			and pest.is_active() and pest.state() == Pest.State.PATROLLING, "state %d at %s"
			% [pest.state(), pest.global_position])
	var leg := route[0].distance_to(route[1])
	var walk_in := route[1] - route[0]
	var walk_in_yaw := atan2(-walk_in.x, -walk_in.z)
	var visits: Array[int] = []
	# Frames it stood still at the second point, and the most its yaw strayed
	# from the way it walked in meanwhile.
	var paused := 0
	var strayed := 0.0
	# The longest it stood still anywhere but a point.
	var still := 0
	var longest_between := 0
	var last := pest.global_position
	# Its pause at the first point, there and back, and a little over.
	var frames := ceili((2.0 * pest.patrol_pause + 2.0 * leg / pest.patrol_speed + 1.0) * FPS)
	for i in frames:
		await wait_frames(1)
		var at_point := -1
		for p in route.size():
			if _flat(pest.global_position - route[p]).length() < 0.05:
				at_point = p
		if at_point >= 0 and (visits.is_empty() or visits[-1] != at_point):
			visits.append(at_point)
		var stood := pest.global_position.is_equal_approx(last)
		last = pest.global_position
		if stood and at_point == 1:
			paused += 1
			strayed = maxf(strayed, absf(angle_difference(pest.global_rotation.y, walk_in_yaw)))
		still = still + 1 if stood and at_point < 0 else 0
		longest_between = maxi(longest_between, still)
		if visits.size() >= 3:
			break
	check("visits the second point, then the first again", visits == [0, 1, 0], "visited %s" % [visits])
	var wanted := roundi(pest.patrol_pause * FPS)
	check("stands at the second point for about patrol_pause", absi(paused - wanted) <= roundi(0.2 * FPS),
			"%d frames, wanted %d" % [paused, wanted])
	check("facing the way it walked in all the while", paused > 0 and strayed < 0.05,
			"strayed %.3f rad over %d frames" % [strayed, paused])
	check("never stops between the points", longest_between <= 2, "still for %d frames" % longest_between)
	check("never had a target", pest.target() == null)
	await _circle_shape()


## While patrolling: the circle shows (only with show_sight_circle, for debugging) and the "!" doesn't; its mesh is flat, goes
## all the way round at spot_range, has an edge stronger than its fill, and
## follows a change of spot_range.
func _circle_shape() -> void:
	var circle := pest.get_node("SightWedge") as MeshInstance3D
	var alert := pest.get_node("Alert") as Label3D
	check("patrolling, players don't see the circle", not pest.show_sight_circle and not circle.visible)
	pest.show_sight_circle = true
	check("with show_sight_circle, patrolling, the circle shows and the \"!\" doesn't", pest.state() == Pest.State.PATROLLING
			and circle.visible and not alert.visible, "state %d, circle %s, alert %s"
			% [pest.state(), circle.visible, alert.visible])
	var shape := _circle_reach(circle)
	check("the circle's radius is spot_range", absf(shape.x - pest.spot_range) < 0.01,
			"%.3f m, spot_range %.2f" % [shape.x, pest.spot_range])
	check("it goes all the way round", shape.y < 10.0, "widest gap %.1f degrees" % shape.y)
	check("it lies flat a few cm up", shape.z >= 0.0 and shape.z < 0.002
			and circle.global_position.y - pest.global_position.y > 0.005
			and circle.global_position.y - pest.global_position.y < 0.1,
			"y spread %.4f, %.3f m up" % [shape.z, circle.global_position.y - pest.global_position.y])
	var alphas := _circle_alphas(circle)
	check("faint, with an edge a little stronger", alphas.x > 0.0 and alphas.x < alphas.y and alphas.y < 1.0,
			"fill %.2f, edge %.2f" % [alphas.x, alphas.y])
	var old_range := pest.spot_range
	pest.spot_range = old_range * 0.6
	shape = _circle_reach(circle)
	check("it follows a new spot_range", absf(shape.x - old_range * 0.6) < 0.01 and shape.y < 10.0,
			"%.3f m, wanted %.3f" % [shape.x, old_range * 0.6])
	pest.spot_range = old_range


## The circle's farthest vertex from the pest (flat, m), the widest gap between
## the bearings of the vertices that far out (degrees), and the spread of its
## vertices' heights (m), all in world space.
func _circle_reach(circle: MeshInstance3D) -> Vector3:
	if circle.mesh == null or circle.mesh.get_surface_count() != 1:
		return Vector3(-1, 360, -1)
	var offsets: Array[Vector3] = []
	var farthest := 0.0
	var low := INF
	var high := -INF
	for vertex: Vector3 in circle.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var world := circle.global_transform * vertex
		offsets.append(_flat(world - pest.global_position))
		farthest = maxf(farthest, offsets[-1].length())
		low = minf(low, world.y)
		high = maxf(high, world.y)
	var bearings: Array[float] = []
	for offset in offsets:
		if offset.length() > farthest - 0.01:
			bearings.append(rad_to_deg(atan2(offset.x, offset.z)))
	bearings.sort()
	var widest := bearings[0] + 360.0 - bearings[-1]
	for i in range(1, bearings.size()):
		widest = maxf(widest, bearings[i] - bearings[i - 1])
	return Vector3(farthest, widest, high - low)


## How opaque the circle is at its middle (x) and at its rim (y).
func _circle_alphas(circle: MeshInstance3D) -> Vector2:
	var arrays := circle.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var alphas := Vector2.ZERO
	for i in vertices.size():
		if vertices[i].length() < 0.01:
			alphas.x = colors[i].a
		elif vertices[i].length() > pest.spot_range - 0.01:
			alphas.y = colors[i].a
	return alphas


## Standing on a one-point route facing east: a carrier just past spot_range
## behind it is never its target over half a second; just inside it is, behind it or
## beside it. With eats_boxes, a loose box behind it is too.
func _all_round() -> void:
	var at := Vector3(-0.5, 0, 1.5)
	for way: Vector3 in [Vector3.LEFT, Vector3.BACK]:
		_start_pest(PackedVector3Array([at]), PackedVector3Array())
		await wait_frames(2)
		_look(Vector3.RIGHT)
		_carry()
		elf.global_position = at + way * (pest.spot_range + HAIR)
		var targeted := 0
		for i in FPS / 2:
			await wait_frames(1)
			targeted += int(pest.target() != null)
		check("a carrier just past spot_range is never its target", targeted == 0
				and not SafeZones.contains(self, elf.global_position) and pest.state() == Pest.State.PATROLLING,
				"to %s, targeted %d frames, state %d" % [way, targeted, pest.state()])
		check("setup: it still faces away from it", (-pest.global_basis.z).dot(way) < 0.1)
		elf.global_position = at + way * (pest.spot_range - HAIR)
		await wait_frames(3)
		check("just inside it, it is, though the pest faces away", pest.target() == elf,
				"to %s, target %s" % [way, pest.target()])

	_start_pest(PackedVector3Array([at]), PackedVector3Array())
	await wait_frames(2)
	pest.eats_boxes = true
	_look(Vector3.RIGHT)
	var loose := _add_loose(at + Vector3.LEFT * (pest.spot_range - HAIR) + Vector3.UP * 0.3)
	await wait_frames(3)
	check("with eats_boxes, a loose box behind it is too", pest.target() == loose, "target %s" % pest.target())
	loose.free()


## An empty-handed elf at NEAR m in front of it is a target: it's ALERTED,
## standing still, for about alert_time, then chases.
func _empty_hands() -> void:
	_start_pest(PackedVector3Array([Vector3(1.5, 0, 1.5), Vector3(2.5, 0, 1.5)]), PackedVector3Array())
	pest.spot_range = FAR_SIGHT
	await wait_frames(2)
	pest.global_position = Vector3(1.5, 0, 1.5)
	_look(Vector3.LEFT)
	await wait_frames(5)
	var alert := pest.get_node("Alert") as Label3D
	var circle := pest.get_node("SightWedge") as MeshInstance3D
	check("no \"!\" while it patrols", pest.state() == Pest.State.PATROLLING and not alert.visible,
			"state %d, alert %s" % [pest.state(), alert.visible])
	pest.global_position = Vector3(1.5, 0, 1.5)
	_look(Vector3.LEFT)
	elf.global_position = Vector3(1.5 - NEAR, 0, 1.5)
	var gap := _flat(elf.global_position - pest.global_position).length()
	check("setup: the elf is within spot_range and past lunge_range", gap < pest.spot_range and gap > pest.lunge_range,
			"%.2f m away" % gap)
	await wait_frames(1)
	check("an empty-handed elf in spot_range is a target: it's alerted", not elf.is_carrying() and pest.target() == elf
			and pest.state() == Pest.State.ALERTED, "target %s, state %d" % [pest.target(), pest.state()])
	check("alerted, the \"!\" shows and the circle doesn't", alert.visible and not circle.visible,
			"alert %s, circle %s" % [alert.visible, circle.visible])
	var alert_at := pest.global_position
	var alerted := 0
	var drift := 0.0
	for i in ceili((pest.alert_time + 0.5) * FPS):
		if pest.state() != Pest.State.ALERTED:
			break
		alerted += 1
		drift = maxf(drift, _flat(pest.global_position - alert_at).length())
		await wait_frames(1)
	var wanted := roundi(pest.alert_time * FPS)
	check("alerted for about alert_time", absi(alerted - wanted) <= 2, "%d frames, wanted %d" % [alerted, wanted])
	check("standing still meanwhile", drift < 0.001, "moved %.3f m" % drift)
	check("then it chases", pest.state() == Pest.State.CHASING and pest.target() == elf,
			"state %d" % pest.state())
	var before := _flat(elf.global_position - pest.global_position).length()
	await wait_seconds(0.5)
	var after := _flat(elf.global_position - pest.global_position).length()
	check("and it goes after it at chase_speed", absf(before - after - pest.chase_speed * 0.5) < 0.15,
			"%.2f m closer in 0.5 s" % (before - after))
	check("chasing, neither the \"!\" nor the circle shows", pest.state() == Pest.State.CHASING
			and not alert.visible and not circle.visible, "state %d, alert %s, circle %s"
			% [pest.state(), alert.visible, circle.visible])
	pest.knock_down(Vector3.RIGHT)
	await wait_seconds(pest.fall_time + 0.1)
	check("down, the circle is hidden", pest.state() == Pest.State.DOWN and not circle.visible
			and not alert.visible, "state %d, circle %s" % [pest.state(), circle.visible])
	check("and stays flat while it lies tipped over", circle.global_basis.y.dot(Vector3.UP) > 0.999
			and (pest.get_node("Visual") as Node3D).global_basis.y.dot(Vector3.UP) < 0.5,
			"circle up %s" % circle.global_basis.y)


## A carrier 0.5 m nearer than NEAR and a loose box 0.5 m farther, either side of
## the way it faces: within bait_bonus of each other, so with eats_boxes the box wins.
func _bait() -> void:
	_start_pest(PackedVector3Array([Vector3(-0.5, 0, 1.5)]), PackedVector3Array())
	pest.spot_range = FAR_SIGHT
	await wait_frames(2)
	pest.eats_boxes = true
	pest.global_position = Vector3(-0.5, 0, 1.5)
	var ahead := Vector3.LEFT
	_look(ahead)
	var off := deg_to_rad(17.0)
	_carry()
	elf.global_position = pest.global_position + ahead.rotated(Vector3.UP, off) * (NEAR - 0.5)
	var box_at := pest.global_position + ahead.rotated(Vector3.UP, -off) * (NEAR + 0.5)
	check("the carrier and the box stand clear of safe zones", not SafeZones.contains(self, elf.global_position)
			and not SafeZones.contains(self, box_at), "%s, %s" % [elf.global_position, box_at])
	var loose := _add_loose(box_at + Vector3.UP * 0.3)
	await wait_frames(3)
	check("the carrier would be a target", elf.is_carrying() and elf.carried_package() != loose)
	check("with a loose box as near, it goes for the box", pest.target() == loose,
			"target %s" % pest.target())
	loose.free()
	await wait_frames(3)
	check("with the box gone, it goes for the carrier", pest.target() == elf, "target %s" % pest.target())


## Chasing a carrier, which is then put inside the post office: it loses track
## and heads back to its route.
func _lose_track() -> void:
	var route := PackedVector3Array([Vector3(3.0, 0, 2.2), Vector3(5.0, 0, 2.2)])
	_start_pest(route, PackedVector3Array())
	pest.spot_range = FAR_SIGHT
	await wait_frames(2)
	_look(Vector3.LEFT)
	_carry()
	elf.global_position = route[0] + Vector3(-NEAR, 0, 0)
	await wait_seconds(pest.alert_time + 0.1)
	check("it chases the carrier", pest.target() == elf and pest.state() == Pest.State.CHASING,
			"state %d" % pest.state())
	await wait_seconds(0.8)
	var off_route := _to_route(route)
	check("and has left its route", off_route > 0.5, "%.2f m from it" % off_route)
	elf.global_position = INSIDE
	await wait_frames(3)
	check("its carrier in the post office, it loses track", pest.target() == null
			and pest.state() == Pest.State.PATROLLING, "target %s, state %d" % [pest.target(), pest.state()])
	await wait_seconds(0.5)
	var back := _to_route(route)
	check("and walks back toward its route", off_route - back > pest.patrol_speed * 0.4,
			"%.2f m from it, was %.2f m" % [back, off_route])


## A carrier beside a yard, the pest on the other side of it: the straight line
## crosses the yard, so it presses up against the yard's edge and never in.
func _safe_edge() -> void:
	# Wild's cottages are open and stand close together, so add a fenced home
	# of their size on the open ground in front of the post office.
	var open_home := level.find_child("Home1", true, false) as Home
	check("Home1 is on the board", open_home != null)
	if open_home == null:
		return
	var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
	home.has_yard = true
	home.has_mailbox = false
	home.width = open_home.width
	home.depth = open_home.depth
	home.yard_depth = open_home.yard_depth
	home.position = YARD_HOME_AT
	open_home.get_parent().add_child(home)
	await wait_frames(2)
	check("the stand-in home has a yard", home.has_yard and home.is_in_group("yards"))
	var side := home.global_basis.x.normalized()
	var facing := home.global_basis.z.normalized()
	var mid := home.global_position + facing * home.yard_depth * 0.5
	var half := home.width * 0.5
	var fresh: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	var lunge_range := fresh.lunge_range
	fresh.free()
	# Far enough past the yard that the pest's stopping point (lunge_range short
	# of the carrier) is past it too, so its straight line runs through it.
	var carrier_out := half + lunge_range + 0.4
	var carrier_at := mid - side * carrier_out
	var pest_out := half + 0.7
	var pest_at := mid + side * pest_out
	check("the carrier stands outside the yard", not SafeZones.contains(self, carrier_at), "at %s" % carrier_at)
	check("the pest starts clear of it", not SafeZones.contains(self, pest_at, 0.5), "at %s" % pest_at)
	_start_pest(PackedVector3Array([pest_at]), PackedVector3Array())
	# It sees the carrier from there.
	pest.spot_range = carrier_out + pest_out + 0.3
	await wait_frames(2)
	_look(-side)
	_carry()
	elf.global_position = carrier_at
	await wait_frames(2)
	check("it goes after the carrier", pest.target() == elf, "target %s" % pest.target())
	var entered := 0
	var nearest := INF
	for i in 3 * FPS:
		await wait_frames(1)
		if SafeZones.contains(self, pest.global_position):
			entered += 1
		nearest = minf(nearest, _flat(pest.global_position - mid).length() - half)
	check("it never ends a frame in the yard", entered == 0, "%d frames in it" % entered)
	check("it gets right up to the yard's edge", nearest < pest.safe_margin + 0.15,
			"%.2f m from the fence" % nearest)
	check("and stays out of its safe margin", nearest > pest.safe_margin - 0.05, "%.2f m" % nearest)
	# It slides along the yard's edge and round it rather than stalling there.
	var reached := false
	for i in 6 * FPS:
		await wait_frames(1)
		if not is_instance_valid(pest) or SafeZones.contains(self, pest.global_position):
			break
		if _flat(pest.global_position - elf.global_position).length() <= lunge_range + 0.3:
			reached = true
			break
	check("it slides round the yard to the carrier", reached,
			"%.2f m off" % _flat(pest.global_position - elf.global_position).length())


## Told to leave, it walks to its nearest edge, not the one it came from, and
## is freed there.
func _leave() -> void:
	var edges := PackedVector3Array([Vector3(-1.5, 0, 2.2), Vector3(3.0, 0, 2.2)])
	_start_pest(PackedVector3Array([Vector3(-0.5, 0, 2.2), Vector3(1.8, 0, 2.2)]), edges)
	var gones := [0]
	pest.gone.connect(func() -> void: gones[0] += 1)
	# Past its pause at its first point and over halfway to its second, so the
	# far edge is the nearer one.
	var midway := (edges[0].x + edges[1].x) * 0.5
	var waited := 0
	for i in ceili((pest.patrol_pause + 4.0) * FPS):
		if pest.global_position.x > midway + 0.3:
			break
		waited += 1
		await wait_frames(1)
	check("patrolling past halfway before it's told to leave", pest.state() == Pest.State.PATROLLING
			and pest.is_active() and pest.global_position.x > midway + 0.3,
			"state %d at %s after %d frames" % [pest.state(), pest.global_position, waited])
	pest.leave()
	check("leaving, it isn't active", pest.state() == Pest.State.LEAVING and not pest.is_active())
	var last := pest.global_position
	for i in 5 * FPS:
		if gones[0] > 0:
			break
		last = pest.global_position
		await wait_frames(1)
	await wait_frames(2)
	check("gone once, at its nearest edge", gones[0] == 1 and _flat(last - edges[1]).length() < 0.1,
			"%d gone, last at %s" % [gones[0], last])
	check("and freed", not is_instance_valid(pest))


## Frees the last pest and starts a new one on [param route].
func _start_pest(route: PackedVector3Array, edges: PackedVector3Array) -> void:
	if is_instance_valid(pest):
		pest.free()
	_empty_elf()
	pest = (load(PEST_SCENE) as PackedScene).instantiate()
	level.add_child(pest)
	pest.start(route, edges)


## Turns the pest to face [param direction] (world, flat).
func _look(direction: Vector3) -> void:
	pest.global_rotation = Vector3(0, atan2(-direction.x, -direction.z), 0)


## Gives Elf1 a fresh box (freeing any it had).
func _carry() -> void:
	_empty_elf()
	elf._pick_up(_add_package())


## Frees whatever Elf1 carries and parks it in the post office.
func _empty_elf() -> void:
	if elf.is_carrying():
		elf.carried_package().free()
	elf.global_position = INSIDE + Vector3(-2, 0, 0)


func _add_package() -> Package:
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	level.add_child(package)
	return package


## A package let go at [param at], as if it had just landed there.
func _add_loose(at: Vector3) -> Package:
	var package := _add_package()
	package.global_position = at
	package.release()
	return package


## The pest's flat distance to the nearest point of [param route].
func _to_route(route: PackedVector3Array) -> float:
	var best := INF
	for point in route:
		best = minf(best, _flat(point - pest.global_position).length())
	return best


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
