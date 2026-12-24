extends GameTest
## The HeartRows overlay: an elf has a row of hearts outside the safe zones, and
## inside one only for a while after a hit or coming back; never while it's knocked
## out. Its full and lost hearts follow ElfHearts.count(). The row clears the hat
## and what the elf holds, bubble or not. A beetle has a row only while it's hurt
## and still up. Rows go with their elf or beetle.
##
## A bare world with a camera and one safe zone, where the elf starts. The
## BoxBubbles overlay is only added for the part about carrying.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
## The middle of the safe zone, 6 m across.
const SAFE := Vector3(-6, 0, 0)
const OUTSIDE := Vector3(2, 0, 0)
## Out of the elf's reach and a beetle's sight.
const PEST_AT := Vector3(6, 0, -6)

var world: Node3D
var camera: Camera3D
var overlay: HeartRows
var elf: Elf
var hearts: ElfHearts


func run() -> void:
	await wait_frames(1)
	world = make_world()
	camera = Camera3D.new()
	world.add_child(camera)
	# About the board camera's pitch and scale.
	camera.fov = 40.0
	camera.look_at_from_position(Vector3(0, 20, 9.3), Vector3.ZERO)
	camera.current = true
	var zone := SafeZone.new()
	zone.size = Vector2(6, 6)
	zone.center = Vector2.ZERO
	zone.position = SAFE
	world.add_child(zone)
	elf = add_scene(ELF_SCENE, SAFE, world) as Elf
	hearts = elf.hearts()
	overlay = HeartRows.new()
	world.add_child(overlay)
	await wait_frames(3)
	_shape()
	await _where()
	await _after_a_hit()
	await _knocked_out()
	await _carrying()
	await _beetle()
	await _freed()


## draw_colored_polygon only logs an error for a shape it can't fill.
func _shape() -> void:
	for size: float in [overlay.elf_heart_size, overlay.pest_heart_size]:
		var inner := size - overlay.edge_width * 2.0
		for grow: float in [0.0, overlay.edge_width]:
			var points := HeartRows.Row.heart(inner, grow)
			var width := 0.0
			for point in points:
				width = maxf(width, absf(point.x) * 2.0)
			check("a %.0f px heart grown %.1f can be filled, and is that wide" % [size, grow],
					not Geometry2D.triangulate_polygon(points).is_empty()
					and absf(width - inner - grow * 2.0) < 0.3, "%.2f px" % width)


func _where() -> void:
	check("no row inside a safe zone", overlay.rows().is_empty())
	elf.global_position = OUTSIDE
	await wait_frames(3)
	var row := overlay.row_for(elf)
	check("one outside it, full", row != null and overlay.rows().size() == 1
			and row.full == hearts.max_hearts and row.total == hearts.max_hearts)
	if row:
		check("over the elf, clear of its hat", _is_over(row, elf.global_position + Vector3.UP * overlay.hat_height) and row.rect().end.y < _hat_top(),
				"row %s, hat top %.1f" % [row.rect(), _hat_top()])
	elf.global_position = SAFE
	await wait_frames(3)
	check("walking back in hides it", overlay.row_for(elf) == null)


## Hit inside the zone, it shows for show_time, with that many hearts lost.
func _after_a_hit() -> void:
	hearts.show_time = 0.5
	hearts.knockback_distance = 0.0
	hearts.invulnerable_time = 0.0
	hearts.hit(1, Vector3.RIGHT)
	await wait_frames(3)
	var row := overlay.row_for(elf)
	check("a hit inside a safe zone shows it, with one heart lost", row != null
			and row.full == hearts.max_hearts - 1 and row.total == hearts.max_hearts)
	await wait_seconds(hearts.show_time - 0.15)
	check("it's still there just before show_time", overlay.row_for(elf) != null, "%.2f s left" % hearts.shown_for())
	await wait_seconds(0.2)
	check("and gone after it", overlay.row_for(elf) == null and SafeZones.contains(self, elf.global_position),
			"%.2f s left" % hearts.shown_for())


## Knocked out outside the zone, its spawn inside it: no row where it fell, nor at
## its spawn while shown_for() still runs; one once it's back.
func _knocked_out() -> void:
	hearts.show_time = 2.0
	hearts.lie_time = 0.2
	hearts.respawn_time = 0.6
	elf.global_position = OUTSIDE
	await wait_frames(3)
	check("setup: it has a row", overlay.row_for(elf) != null)
	hearts.hit(hearts.count(), Vector3.RIGHT)
	await wait_frames(3)
	check("lying knocked out, it has none", hearts.is_knocked_out() and flat(elf.global_position - OUTSIDE).length() < 1.0
			and overlay.row_for(elf) == null, "at %s" % elf.global_position)
	await wait_seconds(hearts.lie_time + 0.1)
	check("setup: it has moved to its spawn, with time left to show", hearts.is_knocked_out()
			and hearts.shown_for() > 0.0 and flat(elf.global_position - SAFE).length() < 0.1,
			"at %s, %.2f s left" % [elf.global_position, hearts.shown_for()])
	check("no row over its ring there", overlay.row_for(elf) == null)
	await until(func() -> bool: return not hearts.is_knocked_out(), 1.0)
	await wait_frames(2)
	var row := overlay.row_for(elf)
	check("back, it shows respawn_hearts inside the safe zone", row != null and row.full == hearts.respawn_hearts
			and row.total == hearts.max_hearts and SafeZones.contains(self, elf.global_position))


## Everything it can hold, facing away from the camera and towards it.
func _carrying() -> void:
	elf.global_position = OUTSIDE
	var bubbles := BoxBubbles.new()
	world.add_child(bubbles)
	await wait_frames(2)
	for label: String in ["a box of lamps", "an empty box", "a lamp", "a plain package"]:
		var held: Package
		match label:
			"a box of lamps":
				held = make_open_box(LAMP, 3, PEST_AT, world)
			"an empty box":
				held = make_open_box(null, 0, PEST_AT, world)
			_:
				held = _package(LAMP if label == "a lamp" else null)
		elf._pick_up(held)
		for way: Vector2 in [Vector2.UP, Vector2.DOWN]:
			var facing := "%s, facing %s" % [label, "away" if way == Vector2.UP else "the camera"]
			# Walked, not turned: a frozen box in its arms doesn't follow a jump.
			elf.touch_move = way
			await wait_seconds(0.35)
			elf.touch_move = Vector2.ZERO
			await wait_seconds(0.15)
			var ahead := held.global_position.z - elf.global_position.z
			check("setup: it holds %s" % facing, elf.carried_package() == held and ahead * way.y > 0.3, "%.2f" % ahead)
			var row := overlay.row_for(elf)
			var bubble := bubbles.bubble_for(held)
			check("setup: a bubble only over the lamps", (bubble != null) == (label == "a box of lamps"))
			if row == null:
				check("a row over %s" % facing, false)
				continue
			var bottom := row.rect().end.y
			if bubble:
				check("the row is above the bubble: %s" % facing, bottom <= bubble.rect().position.y,
						"row %s, bubble %s" % [row.rect(), bubble.rect()])
			var top := minf(_hat_top(), _top_of(held))
			check("it clears the hat and what's held: %s" % facing, bottom < top and top - bottom < 60.0,
					"bottom %.1f, top %.1f" % [bottom, top])
		held.free()
	bubbles.free()


func _beetle() -> void:
	var pest := _new_pest()
	await wait_frames(3)
	check("no row over an unhurt beetle", pest.is_active() and overlay.row_for(pest) == null)
	pest.take_hit(Vector3.RIGHT)
	await wait_frames(3)
	var row := overlay.row_for(pest)
	check("a hurt one has a row with one lost", row != null and row.full == pest.max_health - 1
			and row.total == pest.max_health)
	if row:
		var top := _top_of(pest.get_node(^"Visual"))
		check("over it, clear of its model", _is_over(row, pest.global_position) and row.rect().end.y < top,
				"row %s, top %.1f" % [row.rect(), top])
	pest.max_health += 1
	await wait_frames(2)
	check("setting max_health refills it, so it isn't hurt", overlay.row_for(pest) == null)
	pest.take_hit(Vector3.RIGHT)
	await wait_frames(2)
	row = overlay.row_for(pest)
	check("setup: hurt again, with one lost of one more", row != null and row.full == pest.max_health - 1
			and row.total == pest.max_health)
	pest.down_time = 0.3
	for i in pest.max_health - 1:
		pest.take_hit(Vector3.RIGHT)
	await wait_frames(2)
	check("beaten, it has none", pest.state() == Pest.State.DOWN and overlay.row_for(pest) == null)
	await until(func() -> bool: return pest.is_active(), 1.0)
	await wait_frames(2)
	check("nor once it's up again with full health", pest.is_active() and overlay.row_for(pest) == null)
	pest.free()


func _freed() -> void:
	var pest := _new_pest()
	pest.take_hit(Vector3.RIGHT)
	await wait_frames(3)
	check("setup: the elf and the beetle each have a row", overlay.rows().size() == 2, "%d" % overlay.rows().size())
	pest.free()
	elf.free()
	await wait_frames(2)
	check("freeing them takes their rows", overlay.rows().is_empty() and overlay.get_child_count() == 0,
			"%d left" % overlay.get_child_count())


func _new_pest() -> Pest:
	var pest := add_scene(PEST_SCENE, PEST_AT, world) as Pest
	pest.stagger_distance = 0.0
	pest.gets_up = true
	pest.start(PackedVector3Array([PEST_AT]), PackedVector3Array([PEST_AT + Vector3.FORWARD * 10.0]), true)
	return pest


## A sealed package, plain for no item, or a loose item.
func _package(item: DeliveryItem) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = item
	package.packed = item == null
	package.position = PEST_AT
	world.add_child(package)
	return package


## True if [param row]'s middle is straight above [param point] on screen.
func _is_over(row: HeartRows.Row, point: Vector3) -> bool:
	var at := camera.unproject_position(point)
	return absf(row.rect().get_center().x - at.x) < 2.0 and row.rect().end.y < at.y


func _hat_top() -> float:
	return _top_of(elf.get_node(^"Visual/Hat"))


## The screen y of the highest point drawn of [param node] and what's under it.
func _top_of(node: Node) -> float:
	var top := INF
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	meshes.append(node)
	for each: Node in meshes:
		var part := each as MeshInstance3D
		if part and part.mesh and part.is_visible_in_tree():
			for point in part.mesh.get_faces():
				top = minf(top, camera.unproject_position(part.global_transform * point).y)
	return top
