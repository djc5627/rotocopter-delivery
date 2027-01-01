class_name ElfLob
extends Node
## Aiming a throw by holding Use, with the copter's part "Hold to lob" (Elf.can_lob).
##
## Without the part a press of Use throws as it goes down (ElfThrow.press()). With it, a press
## with something in the arms and nothing better to do (Elf._handle_use) starts a wait instead:
## let go within aim_after and that same throw goes then, as the button comes up. Held for
## longer, the elf aims: it stands still, facing a marker on the ground, and what would walk it
## moves the marker. Letting go lobs the load there (ElfThrow.lob_to), over homes and trees.
## A tap that's up again by the frame it's seen throws at once.
##
## The part "Pack anywhere" shares that wait: with loose items in the arms, holding for
## aim_after boxes them up (ElfPack.start_load()) instead of aiming, with this part or without.
##
## The marker starts where the plain throw would land. What moves is a free cursor() that goes
## anywhere on the board (inside BoardEdge). The marker itself, point(), is the open spot
## nearest it: not in a home nor on anything solid the box would end up on or hit on its way
## down, nor in a corner of the board that's overgrown (BramblePatch), where nobody could get
## it back. So it slides along things, and jumps over one as the cursor passes the middle.
## A creek counts as open.
##
## With the cursor within aim_stick of a waiting customer something in the arms is for
## (themselves, not only their household), or an open PartCrate that needs something, the
## marker sits on the nearest of them, follows them and is green. The cursor stays free, so it
## comes off again by itself. It throws the package for whoever it's on, else the top one. Loose
## items never stick.
##
## Only a press starts it, so holding on after anything else never does. stop() calls it off
## with nothing thrown: Grab (which does nothing else then), a hit, a knock-out, the elf's
## controls going off (Elf.stop_work() for these), the day ending, empty arms, its controller
## changing, the part going, and letting go while the game is paused.
##
## A child of the Elf (node "Lob"), which calls update() each physics frame after its buttons
## have acted. The marker is only made on the first aim, and isn't in elf.tscn: the copter's
## crew (ElfFigure) is made from that.

enum State {
	## Nothing going on.
	NONE,
	## Use is down, and may still be a quick press.
	WAITING,
	AIMING,
}

## Half a frame's slack on aim_after (s), which is a whole number of frames.
const SLACK := 0.001
## The ground, as Package and LostPackages have it.
const GROUND := 0.0
## What's solid is looked for from this high (m), over anything flat, up to where a lob starts
## to hit things (Package.lob_hits_below).
const CLEAR_FROM := 0.12
## The search for open ground: rings this far apart (m), out to this far (m), with this many
## ways round. Then each edge is found by halving that distance this often, and the way by
## halving the angle between two of them this often.
const RING_STEP := 0.15
const SEARCH_RADIUS := 6.0
const WAYS := 24
const EDGE_HALVINGS := 7
const WAY_HALVINGS := 5
## Nearer the marker than this (m, flat) the elf doesn't turn to it.
const TOO_NEAR_TO_FACE := 0.3

## Seconds Use must be held to start aiming.
@export_range(0.0, 2.0, 0.01) var aim_after := 0.15
## How fast the marker moves at full tilt, in m/s.
@export_range(0.5, 50.0, 0.5) var aim_speed := 11.0
## How near the cursor (flat, in m) a customer or a crate must be for the marker to sit on it.
@export_range(0.0, 5.0, 0.05) var aim_stick := 1.4
## Where there's no BoardEdge, how far from the elf the marker can go to each side (m).
@export_range(1.0, 100.0, 1.0) var reach_without_edge := 14.0

@export_group("Marker")
@export var free_color := Color(1.0, 0.5, 0.05)
@export var stuck_color := Color(0.16, 0.78, 0.32)
## The pale edge round the ring and the dots, so they show on anything.
@export var edge_color := Color(1.0, 0.98, 0.9)
## The ring's middle radius, how wide it is and how wide its edge is on each side (m).
@export_range(0.1, 3.0, 0.01) var ring_radius := 0.8
@export_range(0.01, 1.0, 0.01) var ring_width := 0.17
@export_range(0.0, 0.5, 0.01) var ring_edge := 0.05
## How much bigger it is round a crate.
@export_range(1.0, 3.0, 0.05) var crate_size := 1.5
## How solid the middle of the ring is, and the whole ring where something hides it.
@export_range(0.0, 1.0, 0.01) var fill_strength := 0.28
@export_range(0.0, 1.0, 0.01) var hidden_strength := 0.45
## How much it swells and shrinks (share of its size), and how many times a second.
@export_range(0.0, 0.5, 0.01) var pulse := 0.05
@export_range(0.0, 10.0, 0.1) var pulse_rate := 1.3
## The dots on the way there: how many, their radius (m), and how many places a second they
## move along by.
@export_range(1, 60) var dots := 14
@export_range(0.01, 0.5, 0.005) var dot_radius := 0.11
@export_range(0.0, 10.0, 0.1) var dot_rate := 1.2

var _state := State.NONE
## Seconds Use has been held.
var _held := 0.0
## The press was this very frame.
var _just_pressed := false
## The game was paused since the last frame.
var _was_paused := false
var _cursor := Vector3.ZERO
var _point := Vector3.ZERO
## The cursor _point was found for, INF if it isn't the nearest open spot to one.
var _found_for := Vector3.INF
## The Character or PartCrate the marker is on. It may have been freed since.
var _stuck_to: Node3D
## Where the cursor may go (x, z).
var _bounds := Rect2()
## Where nobody can go (x, z).
var _overgrown: Array[Rect2] = []
## Where the last search for open ground started, and how far from there it was. A search a
## little further on starts looking that much nearer or further.
var _searched_from := Vector3.INF
var _search_reach := 0.0
var _solid := PhysicsShapeQueryParameters3D.new()
var _drop := PhysicsRayQueryParameters3D.new()
var _marker: Marker


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_was_paused = true


func is_aiming() -> bool:
	return _state == State.AIMING


## Whether Use is down and may still turn out a quick press.
func is_waiting() -> bool:
	return _state == State.WAITING


## Where letting go would throw (world, on the ground), while it aims.
func point() -> Vector3:
	return _point


## Where the player has moved it, whatever the marker sits on or keeps out of.
func cursor() -> Vector3:
	return _cursor


## The customer or crate the marker is on, or null.
func stuck_to() -> Node3D:
	return _stuck_to if is_aiming() and is_instance_valid(_stuck_to) else null


## What letting go would throw: what's for whoever the marker is on, else the top one.
func load_to_throw() -> Package:
	var target := stuck_to()
	var package := _load_for(target) if target else null
	return package if package else _elf().carried_package()


## The way to the marker (flat, unit), or zero right beside it or while it doesn't aim.
func facing() -> Vector3:
	var way := _flat(_point - _elf().global_position)
	return way.normalized() if is_aiming() and way.length() > TOO_NEAR_TO_FACE else Vector3.ZERO


## The marker, or null while there's none to see.
func marker() -> Node3D:
	return _marker if _marker and _marker.visible else null


## Use went down with something in the arms, to throw it.
func press() -> void:
	if not _elf().use_held():
		_elf()._throw.press()
		return
	_state = State.WAITING
	_held = 0.0
	_just_pressed = true
	_was_paused = false
	# By name: Day leads back to Elf, and a circle can crash Godot as it quits (see DayBell).
	for node in get_tree().get_nodes_in_group(&"days"):
		if node.has_signal(&"day_ended") and not node.is_connected(&"day_ended", _on_day_ended):
			node.connect(&"day_ended", _on_day_ended)


## Use came up: throws, or lobs if it was aiming.
func let_go() -> void:
	var was := _state
	if was == State.NONE or not _elf().is_carrying():
		stop()
		return
	if was == State.AIMING:
		_find_point()
	var package := load_to_throw()
	stop()
	if was == State.AIMING:
		_elf()._throw.lob_to(_point, package)
	elif was == State.WAITING:
		_elf()._throw.press()


## Calls it off, with everything still in the arms. It takes a new press to start again.
func stop() -> void:
	_state = State.NONE
	_stuck_to = null
	if _marker:
		_marker.visible = false


## One frame of it (called by the elf).
func update(delta: float) -> void:
	if _state == State.NONE:
		return
	var elf := _elf()
	var paused := _was_paused
	_was_paused = false
	var has_part := elf.can_lob if is_aiming() else elf.can_hold_use()
	if not has_part or not elf.is_carrying() or (paused and not elf.use_held()):
		stop()
		return
	if not elf.use_held():
		let_go()
		return
	if is_aiming():
		_move_cursor(_cursor + elf.move_direction() * aim_speed * delta)
	else:
		if not _just_pressed:
			_held += delta
		_just_pressed = false
		if _held < aim_after - SLACK:
			return
		if elf.can_pack_load():
			stop()
			elf.pack().start_load()
			return
		_start_aiming()
	_find_point()


func _process(delta: float) -> void:
	if not is_aiming():
		return
	if _marker == null:
		_marker = Marker.new(self)
		add_child(_marker)
	_marker.show_at(delta)


func _start_aiming() -> void:
	var elf := _elf()
	_state = State.AIMING
	# A hold at a mailbox that was going on.
	elf.hand_over().cancel()
	_bounds = _board()
	_overgrown = _brambles()
	_found_for = Vector3.INF
	_searched_from = Vector3.INF
	_move_cursor(elf._throw.plain_landing())


func _move_cursor(to: Vector3) -> void:
	_cursor = Vector3(clampf(to.x, _bounds.position.x, _bounds.end.x), GROUND,
			clampf(to.z, _bounds.position.y, _bounds.end.y))


## Where a box of what's in the arms has room inside the board's walls, or round the elf
## with no board.
func _board() -> Rect2:
	var room := _room()
	for node in get_tree().root.find_children("*", "BoardEdge", true, false):
		var edge := node as BoardEdge
		var middle := Vector2(edge.global_position.x, edge.global_position.z)
		return Rect2(middle - edge.size * 0.5, edge.size).grow(-room)
	var at := Vector2(_elf().global_position.x, _elf().global_position.z)
	return Rect2(at, Vector2.ZERO).grow(reach_without_edge)


## The board's bramble patches, and as much round each as a box needs: they're walled in close by.
func _brambles() -> Array[Rect2]:
	var found: Array[Rect2] = []
	for node in get_tree().root.find_children("*", "BramblePatch", true, false):
		var patch := node as BramblePatch
		var middle := Vector2(patch.global_position.x, patch.global_position.z)
		found.append(Rect2(middle - patch.size * 0.5, patch.size).grow(_room()))
	return found


## [param from], or if it's in the brambles the nearest place on the board that's just outside.
func _out_of_brambles(from: Vector3) -> Vector3:
	for patch in _overgrown:
		if not patch.has_point(Vector2(from.x, from.z)):
			continue
		var best := Vector3.INF
		for side: Vector3 in [Vector3(patch.position.x - SLACK, GROUND, from.z), Vector3(patch.end.x + SLACK, GROUND, from.z),
				Vector3(from.x, GROUND, patch.position.y - SLACK), Vector3(from.x, GROUND, patch.end.y + SLACK)]:
			if _bounds.has_point(Vector2(side.x, side.z)) and from.distance_to(side) < from.distance_to(best):
				best = side
		return best if best.is_finite() else from
	return from


## How far from its middle what's in the arms reaches, whichever way it's turned (m, flat).
func _room() -> float:
	var size := _elf().carried_package().body_size()
	return Vector2(size.x, size.z).length() * 0.5


## Puts the marker where the cursor has it: on whoever it sticks to, else on open ground.
func _find_point() -> void:
	_stuck_to = _nearest_to_stick_to()
	if _stuck_to:
		_point = Vector3(_stuck_to.global_position.x, GROUND, _stuck_to.global_position.z)
		_found_for = Vector3.INF
		return
	_set_up_checks()
	# Something may have come down there, or the elf been pushed.
	if _cursor == _found_for and _is_open(_point):
		return
	_point = _open_spot(_out_of_brambles(_cursor))
	_found_for = _cursor


## The nearest to the cursor, within aim_stick, of the waiting customers on their feet and the
## open crates that something in the arms is for, or null.
func _nearest_to_stick_to() -> Node3D:
	if not _elf().carried_package().is_sealed():
		return null
	var best: Node3D = null
	var best_distance := aim_stick
	for group: StringName in [&"characters", PartCrate.GROUP]:
		for node in get_tree().get_nodes_in_group(group):
			var each := node as Node3D
			if each == null or each.is_queued_for_deletion():
				continue
			var distance := _flat(each.global_position - _cursor).length()
			if distance <= best_distance and _load_for(each) != null:
				best = each
				best_distance = distance
	return best


## The topmost package in the arms that's for [param target], a customer or a crate, or null.
func _load_for(target: Node3D) -> Package:
	var hand_over := _elf().hand_over()
	if target is PartCrate:
		return hand_over.box_for(target as PartCrate) if (target as PartCrate).is_open() else null
	var customer := target as Character
	if customer == null or not customer.wants_package() or not ElfHandOver._is_standing(customer):
		return null
	return hand_over.package_for(customer, Home.of_customer(customer))


## The nearest open spot to [param from], or [param from] itself with none anywhere near.
func _open_spot(from: Vector3) -> Vector3:
	if _is_open(from):
		return from
	var best := INF
	var best_way := 0.0
	var first := RING_STEP
	if _searched_from.is_finite():
		first = maxf(_search_reach - from.distance_to(_searched_from) - RING_STEP, RING_STEP)
	_searched_from = Vector3.INF
	var ring := first
	while best == INF and ring <= SEARCH_RADIUS:
		for i in WAYS:
			var way := TAU * i / WAYS
			var edge := _edge(from, way, ring)
			if edge < best:
				best = edge
				best_way = way
		if best < INF and ring == first and first > RING_STEP:
			# Something in the way has gone, so it may be open nearer too.
			return _open_spot(from)
		ring += RING_STEP
	if best == INF:
		return from
	var turn := TAU / WAYS
	for i in WAY_HALVINGS:
		turn *= 0.5
		for way: float in [best_way - turn, best_way + turn]:
			var edge := _edge(from, way, best)
			if edge < best:
				best = edge
				best_way = way
	_searched_from = from
	_search_reach = best
	return from + _along(best_way) * best


## How far from [param from] along [param way] (an angle) it's open, looked for in the last
## RING_STEP before [param reach]. INF if it isn't there.
func _edge(from: Vector3, way: float, reach: float) -> float:
	var along := _along(way)
	if not _is_open(from + along * reach):
		return INF
	var shut := maxf(reach - RING_STEP, 0.0)
	for i in EDGE_HALVINGS:
		var middle := (shut + reach) * 0.5
		if _is_open(from + along * middle):
			reach = middle
		else:
			shut = middle
	return reach


static func _along(way: float) -> Vector3:
	return Vector3(cos(way), 0.0, sin(way))


## Gets what _is_open() asks ready for what's in the arms now.
func _set_up_checks() -> void:
	var package := _elf().carried_package()
	var column := _solid.shape as CylinderShape3D
	if column == null:
		column = CylinderShape3D.new()
		_solid.shape = column
	column.radius = _room()
	column.height = package.lob_hits_below - CLEAR_FROM
	_solid.collision_mask = Gathered.SOLID_LAYERS
	_drop.collision_mask = Elf.WORLD_LAYER


## Whether a lob to [param spot] lands right there: on the board, with nothing solid there nor
## in the way once it's low enough to hit things.
func _is_open(spot: Vector3) -> bool:
	if not _bounds.grow(SLACK).has_point(Vector2(spot.x, spot.z)):
		return false
	for patch in _overgrown:
		if patch.has_point(Vector2(spot.x, spot.z)):
			return false
	var space := _elf().get_world_3d().direct_space_state
	var height := (_solid.shape as CylinderShape3D).height
	_solid.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * (CLEAR_FROM + height * 0.5))
	if not space.intersect_shape(_solid, 1).is_empty():
		return false
	var throw := _elf()._throw
	var origin := throw.lob_origin()
	var velocity := throw.lob_velocity(spot)
	var gravity := ThrowArc.default_gravity()
	var low := ThrowArc.time_down_to(origin, velocity, gravity, CLEAR_FROM + height)
	# From inside something it goes on until it's out, and so does this.
	_drop.from = ThrowArc.position_at(origin, velocity, low, gravity)
	_drop.to = spot + Vector3.UP * CLEAR_FROM
	return space.intersect_ray(_drop).is_empty()


func _on_day_ended(_passed: Variant = null) -> void:
	stop()
	# What the wait may have led to.
	_elf().pack().stop_load()


func _elf() -> Elf:
	return get_parent() as Elf


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## What's seen of it: a flat ring on the ground, and dots running along the way there.
class Marker extends Node3D:
	## How high over the ground it lies (m): over paths, water and an elf's own rings.
	const LIFT := 0.06
	const SEGMENTS := 48
	## The share of the way over which the dots grow at the start and shrink at the end.
	const TAPER := 0.12
	## How far towards the camera something can stand and still hide the ring (m).
	const HIDDEN_BY := 12.0

	var _lob: ElfLob
	var _ring := MeshInstance3D.new()
	## The ring again, drawn faintly over what hides it.
	var _ghost := MeshInstance3D.new()
	var _dots := MultiMeshInstance3D.new()
	## Those that change colour, each with how solid it is.
	var _tinted: Dictionary[StandardMaterial3D, float] = {}
	var _age := 0.0

	func _init(lob: ElfLob) -> void:
		_lob = lob
		name = "LobMarker"
		top_level = true
		var inner := lob.ring_radius - lob.ring_width * 0.5
		var outer := lob.ring_radius + lob.ring_width * 0.5
		var edge := lob.ring_edge
		_ring.mesh = _flat_rings([
			[0.0, inner - edge, _look(lob.free_color, lob.fill_strength, 1)],
			[inner - edge, inner, _look(lob.edge_color, 1.0, 2, false)],
			[outer, outer + edge, _look(lob.edge_color, 1.0, 2, false)],
			[inner, outer, _look(lob.free_color, 1.0, 2)],
		])
		var faint := _look(lob.free_color, lob.hidden_strength, 3)
		faint.no_depth_test = true
		_ghost.mesh = _flat_rings([[inner, outer, faint]])
		var dot := SphereMesh.new()
		dot.radius = lob.dot_radius
		dot.height = lob.dot_radius * 2.0
		dot.radial_segments = 12
		dot.rings = 6
		var core := _look(lob.free_color, 1.0, 0)
		var rim := _look(lob.edge_color, 1.0, 0, false)
		rim.cull_mode = BaseMaterial3D.CULL_FRONT
		rim.grow = true
		rim.grow_amount = lob.ring_edge * 0.7
		core.next_pass = rim
		dot.material = core
		_dots.multimesh = MultiMesh.new()
		_dots.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_dots.multimesh.mesh = dot
		_dots.multimesh.instance_count = lob.dots
		# World positions, wherever the ring is.
		_dots.top_level = true
		_dots.custom_aabb = AABB(Vector3.ONE * -100.0, Vector3.ONE * 200.0)
		for part: GeometryInstance3D in [_ring, _ghost, _dots]:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(part)

	## One frame of it, [param delta] seconds after the last.
	func show_at(delta: float) -> void:
		if not visible:
			_age = 0.0
		visible = true
		_age += delta
		var target := _lob.stuck_to()
		var color := _lob.stuck_color if target else _lob.free_color
		for look in _tinted:
			look.albedo_color = Color(color, _tinted[look])
		var size := (_lob.crate_size if target is PartCrate else 1.0) * (1.0 + _lob.pulse * sin(_age * TAU * _lob.pulse_rate))
		global_transform = Transform3D(Basis.from_scale(Vector3(size, 1.0, size)), _lob.point() + Vector3.UP * LIFT)
		_ghost.visible = target == null and _is_hidden()
		var throw := _lob._elf()._throw
		var origin := throw.lob_origin()
		var velocity := throw.lob_velocity(_lob.point())
		for i in _lob.dots:
			var share := (i + fmod(_age * _lob.dot_rate, 1.0)) / _lob.dots
			var grown := smoothstep(0.0, TAPER, share) * smoothstep(1.0, 1.0 - TAPER, share)
			_dots.multimesh.set_instance_transform(i, Transform3D(
					Basis.from_scale(Vector3.ONE * maxf(grown, 0.01)),
					ThrowArc.position_at(origin, velocity, share * throw.air_time, ThrowArc.default_gravity())))

	## Whether something solid stands between the camera and any side of the ring.
	func _is_hidden() -> bool:
		var camera := get_viewport().get_camera_3d()
		if camera == null:
			return false
		var space := get_world_3d().direct_space_state
		for side: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var from := global_position + side * _lob.ring_radius
			var query := PhysicsRayQueryParameters3D.create(from, from.move_toward(camera.global_position, HIDDEN_BY),
					Elf.WORLD_LAYER)
			if not space.intersect_ray(query).is_empty():
				return true
		return false

	func _look(color: Color, strength: float, priority: int, tinted := true) -> StandardMaterial3D:
		var look := StandardMaterial3D.new()
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.disable_fog = true
		look.albedo_color = Color(color, strength)
		if priority > 0:
			look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			look.render_priority = priority
		if tinted:
			_tinted[look] = strength
		return look

	## A mesh of flat rings on the ground, each [inner radius, outer radius, material].
	static func _flat_rings(rings: Array[Array]) -> ArrayMesh:
		var mesh := ArrayMesh.new()
		for ring in rings:
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in SEGMENTS:
				var a := ElfLob._along(TAU * i / SEGMENTS)
				var b := ElfLob._along(TAU * (i + 1) / SEGMENTS)
				for vertex: Vector3 in [a * ring[0], a * ring[1], b * ring[1], a * ring[0], b * ring[1], b * ring[0]]:
					tool.set_normal(Vector3.UP)
					tool.add_vertex(vertex)
			tool.set_material(ring[2])
			tool.commit(mesh)
		return mesh
