extends GameTest
## The versions a good copter part comes in (data/copter/versions/): their ids, texts and
## models, which one RunState remembers winning, and the part the crates offer each day.
## Each model stays clear of the copter's other parts, its frame and its crew, the blades of
## the crew's hats, and crate_pose rests it in its crate. The wheels reach the ground.

## Each part's versions, in order.
const VERSIONS := {
	&"engine": [&"six", &"light"],
	&"propeller": [&"lob", &"wind"],
	&"wheels": [&"pack", &"roll"],
	&"horn": [&"freeze", &"ready"],
}
## Where the propeller goes on the tall mast.
const PROPELLER_AT := Vector3(-0.05, 2.5, 0.0)
## What holds a part on may touch the frame: the wheels' Axle, and a horn on its NosePost.
const AXLE := &"Axle"
const NOSE_POST := "NosePost"
## The wheels' lowest point is this near the ground at most (m).
const OFF_GROUND := 0.06
## How far a horn swings as it's sounded, out and then back (radians): FlyingCopter's spring
## has lost about half of it by then. Out, its bulb goes into the elf in front, as every
## horn's does.
const HORN_SWING := Vector2(-0.6, 0.35)
## How many ways round a propeller is tried.
const TURNS := 8
## The propeller's hub and socket are within this of its middle (m): blades start outside.
const HUB := 0.22
## The crate: how wide and deep it is, its walls' top and thickness, its floor, and the
## straw's surface (m).
const TRAY := Vector2(1.65, 1.25)
const RIM := 0.55
const WALL := 0.07
const FLOOR := 0.15
const STRAW := 0.35
## How far a part may stick out past the crate's sides, and past its front and back (m).
const OVERHANG := Vector2(0.45, 0.15)
## What the parts being measured against are on.
const LAYER := 1 << 10


## One ToyPart of a model: its solid shape, its corners and its place in the model.
class Lump:
	var title := ""
	var shape: ConvexPolygonShape3D
	var corners: PackedVector3Array
	var place: Transform3D


var world: Node3D


func run() -> void:
	RunState.reset()
	_test_versions()
	_test_model_at()
	_test_winning()
	_test_forgetting()
	_test_todays_offer()
	RunState.reset()
	world = make_world()
	await _test_clear_of_others()
	await _test_clear_of_copter()
	_test_wheels_on_ground()
	await _test_clear_of_hats()
	await _test_fits_crate()
	world.free()


func _test_versions() -> void:
	for part in CopterBook.book().parts:
		var ids := part.versions.map(func(version: PartVersion) -> StringName: return version.id)
		var wanted: Array = VERSIONS.get(part.id, [])
		check("%s has its versions" % part.id, ids == wanted, str(ids))
		for version in part.versions:
			check("%s is found by its id" % version.id, part.version(version.id) == version)
			check("%s has a title and a line" % version.id, version.title != "" and version.line != "",
					"\"%s\" / \"%s\"" % [version.title, version.line])
			var model := version.model.instantiate() if version.model else null
			check("%s has a toy model" % version.id, model is ToyModel)
			if model:
				model.free()
			check("%s has a model of its own" % version.id, part.versions.all(func(other: PartVersion) -> bool:
					return other == version or other.model != version.model)
					and version.model != part.model and version.model != part.scrap_model)
		check("%s: an unknown id finds no version" % part.id, part.version(&"teapot") == null
				and part.version(&"") == null)


## With made-up scenes, so it's about nothing but model_at().
func _test_model_at() -> void:
	var part := CopterPart.new()
	part.model = PackedScene.new()
	part.scrap_model = PackedScene.new()
	for id: StringName in [&"a", &"b"]:
		var version := PartVersion.new()
		version.id = id
		version.model = PackedScene.new()
		part.versions.append(version)
	for version in part.versions:
		check("a good part looks like version %s" % version.id,
				part.model_at(RunState.PART_FINE, version.id) == version.model)
	check("junk looks like junk, whatever the version",
			part.model_at(RunState.PART_SCRAP, &"a") == part.scrap_model)
	check("with no version it's the good part's model", part.model_at(RunState.PART_FINE) == part.model)
	check("and with an unknown one", part.model_at(RunState.PART_FINE, &"teapot") == part.model)


func _test_winning() -> void:
	RunState.start_new_run(77)
	RunState.parts[&"engine"] = RunState.PART_SCRAP
	check("a new run has no version", not RunState.has_version(&"light"), str(RunState.versions))
	RunState.win_part(&"engine", &"light")
	check("winning makes the part fine", RunState.part_level(&"engine") == RunState.PART_FINE,
			"%d" % RunState.part_level(&"engine"))
	check("and remembers the version", RunState.versions.get(&"engine", &"") == &"light"
			and RunState.has_version(&"light"), str(RunState.versions))
	check("not the other one", not RunState.has_version(&"six"), str(RunState.versions))
	RunState.win_part(&"propeller", &"lob")
	check("two parts keep a version each", RunState.has_version(&"light") and RunState.has_version(&"lob"),
			str(RunState.versions))
	check("a version makes no difference to the points", RunState.copter_points() == 6,
			"%d" % RunState.copter_points())
	RunState.win_part(&"wheels")
	check("a part won without a version has none", RunState.part_level(&"wheels") == RunState.PART_FINE
			and not RunState.versions.has(&"wheels") and not RunState.has_version(&""), str(RunState.versions))


func _test_forgetting() -> void:
	RunState.start_new_run(77)
	RunState.win_part(&"engine", &"six")
	check("setup: a version is won", RunState.has_version(&"six"))
	RunState.start_new_run(78)
	check("a new run forgets it", RunState.versions.is_empty(), str(RunState.versions))
	RunState.win_part(&"engine", &"six")
	check("setup: it's won again", RunState.has_version(&"six"))
	RunState.reset()
	check("reset() forgets it", RunState.versions.is_empty(), str(RunState.versions))


func _test_todays_offer() -> void:
	var firsts := {}
	var wrong: Array[String] = []
	for i in 40:
		RunState.start_new_run(100 + i)
		var order := RunState.part_order.duplicate()
		firsts[order[0]] = true
		var offered: Array[StringName] = []
		for day in order.size():
			offered.append(_offer_on(day))
		if offered != order or order.size() != VERSIONS.size() or not VERSIONS.keys().all(order.has):
			wrong.append("seed %d: %s, not %s" % [100 + i, offered, order])
	check("Monday to Thursday offer all four, in the seed's order", wrong.is_empty(), str(wrong))
	check("any part can come first", firsts.size() == VERSIONS.size(), str(firsts.keys()))

	# Every part has versions, so one is without them for a moment.
	var horn := CopterBook.book().part(&"horn")
	var had := horn.versions
	horn.versions = []
	RunState.start_new_run(77)
	check("parts without versions are left out", RunState.part_order.size() == VERSIONS.size() - 1
			and not RunState.part_order.has(&"horn"), str(RunState.part_order))
	horn.versions = had

	RunState.start_new_run(77)
	var week: Array[StringName] = [&"propeller", &"horn", &"engine", &"wheels"]
	RunState.part_order.assign(week)
	for day in week.size():
		check("day %d offers its own" % (day + 1), _offer_on(day) == week[day], _offer_on(day))
	check("Friday offers the first missed", _offer_on(4) == &"propeller", _offer_on(4))
	RunState.win_part(&"propeller", &"lob")
	check("Tuesday's stays its own with Monday's won", _offer_on(1) == &"horn", _offer_on(1))
	check("Friday offers the next one missed", _offer_on(4) == &"horn", _offer_on(4))
	RunState.win_part(&"horn", &"freeze")
	RunState.win_part(&"wheels", &"roll")
	check("Friday offers the only one missed", _offer_on(4) == &"engine", _offer_on(4))
	RunState.parts[&"engine"] = RunState.PART_SCRAP
	check("a junk part is still offered", _offer_on(4) == &"engine", _offer_on(4))
	RunState.win_part(&"engine", &"six")
	check("with all four won there's none", _offer_on(4) == &"none", _offer_on(4))
	RunState.reset()
	check("with no run going there's none", RunState.todays_offer() == null)


## In its place on the copter, however far a propeller has turned, against every model the
## other parts can have.
func _test_clear_of_others() -> void:
	var copter := (load("res://entities/copter/copter.tscn") as PackedScene).instantiate() as Copter
	copter.follows_run = false
	world.add_child(copter)
	var places: Dictionary[StringName, Transform3D] = {}
	for part in CopterBook.book().parts:
		var spot := copter.spot(part.id)
		places[part.id] = Transform3D((spot.get_node("CutOut") as Node3D).basis,
				PROPELLER_AT if part.id == &"propeller" else spot.position)
	copter.free()
	for part in CopterBook.book().parts:
		if part.versions.is_empty():
			continue
		var others: Array[Node] = []
		for other in CopterBook.book().parts:
			if other == part:
				continue
			var models: Array[PackedScene] = [other.scrap_model, other.model]
			for version in other.versions:
				models.append(version.model)
			for model in models:
				others.append(_solid(_lumps(model), places[other.id], model.resource_path.get_file()))
		await wait_frames(2)
		var next_to: StringName = &"engine" if part.id == &"horn" else &"horn"
		for version in part.versions:
			var lumps := _lumps(version.model)
			# With its own middle on the other's, as the wheels' is far from where they fit.
			var onto := places[next_to].translated(places[next_to] * _middle(_lumps(CopterBook.book().part(next_to).model))
					- places[next_to] * _middle(lumps))
			check("setup: %s in the %s's place would touch it" % [version.id, next_to],
					_touched(lumps, onto).has("%s.tscn" % next_to), str(_touched(lumps, onto)))
			var touched: Array[String] = []
			for i in TURNS if part.id == &"propeller" else 1:
				touched.append_array(_touched(lumps, places[part.id].rotated_local(Vector3.UP, i * TAU / TURNS)))
			check("%s is clear of the other parts" % version.id, touched.is_empty(), str(touched))
		for body in others:
			body.free()


## The wheels and horns, in their places on a flying copter, don't go through its planks, mast
## and seat, nor its crew, hands up or down. Nor does a horn swinging back.
func _test_clear_of_copter() -> void:
	var copter := (load("res://entities/copter/copter.tscn") as PackedScene).instantiate() as Copter
	copter.follows_run = false
	var bodies: Array[Node] = []
	var frame := copter.get_node("Frame") as Node3D
	for lump in _lumps_of(frame):
		bodies.append(_solid([lump] as Array[Lump], Transform3D.IDENTITY, lump.title))
	var crew := ElfFigure.new()
	for seat in FlyingCopter.SEATS:
		var place := Transform3D(Basis(Vector3.UP, deg_to_rad(FlyingCopter.SEAT_TURN))
				.scaled(Vector3.ONE * FlyingCopter.CREW_SIZE), seat)
		for pose: ElfFigure.Pose in [ElfFigure.Pose.SIT, ElfFigure.Pose.UP]:
			crew.pose(pose)
			bodies.append(_solid(_lumps_of(crew), place, "crew"))
	crew.free()
	world.add_child(copter)
	await wait_frames(2)
	var mast := _touched(_lumps(CopterBook.book().part(&"wheels").version(&"pack").model), Transform3D(Basis.IDENTITY, Vector3(-0.3, 0.9, -0.6)))
	check("setup: a box among them would touch the mast and the crew", mast.has("Mast") and mast.has("crew"), str(mast))
	for id: StringName in [&"wheels", &"horn"]:
		var place := Transform3D((copter.spot(id).get_node("CutOut") as Node3D).basis, copter.spot(id).position)
		for version in CopterBook.book().part(id).versions:
			var lumps := _lumps(version.model).filter(func(lump: Lump) -> bool: return lump.title != AXLE)
			for swung: float in [0.0, HORN_SWING.x, HORN_SWING.y] if id == &"horn" else [0.0]:
				var swing := Transform3D(Basis(Vector3.BACK, swung), FlyingCopter.HORN_PIVOT).translated_local(-FlyingCopter.HORN_PIVOT)
				var touched := _touched(lumps, place * swing)
				if id == &"horn":
					touched.erase(NOSE_POST)
				if swung == HORN_SWING.x:
					touched.erase("crew")
				check("%s, swung %.2f, is clear of the %s" % [version.id, swung,
						"frame" if swung == HORN_SWING.x else "frame and the crew"], touched.is_empty(), str(touched))
	copter.free()
	for body in bodies:
		body.free()


## So a copter on them stands as high as on the junk ones.
func _test_wheels_on_ground() -> void:
	var copter := (load("res://entities/copter/copter.tscn") as PackedScene).instantiate() as Copter
	var up := copter.spot(&"wheels").position.y
	copter.free()
	var part := CopterBook.book().part(&"wheels")
	for version in part.versions:
		var low := INF
		for point in _corners(_lumps(version.model), Transform3D.IDENTITY):
			low = minf(low, up + point.y)
		check("%s reaches the ground" % version.id, low >= 0.0 and low < OFF_GROUND, "%.3f m" % low)


## The highest a hat gets in a hop is under the lowest a blade is, however it's turned.
func _test_clear_of_hats() -> void:
	var copter := add_scene("res://entities/copter/flying_copter.tscn", Vector3.ZERO, world) as FlyingCopter
	copter.setup({} as Dictionary[StringName, int], [1, 2])
	await wait_frames(2)
	copter.hop(1)
	copter.hop(2)
	var top := -INF
	for i in ceili(copter.crew_figure(1).hop_time * FPS):
		await wait_frames(1)
		for player: int in [1, 2]:
			var hat := copter.crew_figure(player).find_child("Hat", true, false) as ToyPart
			for point in hat.global_transform * hat.mesh.get_faces():
				top = maxf(top, point.y)
	copter.free()
	for version in CopterBook.book().part(&"propeller").versions:
		var low := INF
		for point in _corners(_lumps(version.model), Transform3D(Basis.IDENTITY, PROPELLER_AT)):
			if Vector2(point.x - PROPELLER_AT.x, point.z - PROPELLER_AT.z).length() > HUB:
				low = minf(low, point.y)
		check("%s: a hop stays under the blades" % version.id, low > top and low < top + 1.0,
				"blades from %.2f, hats to %.2f" % [low, top])


## It rests in the straw, off the floor and the walls, and sticks out no further than looks right.
func _test_fits_crate() -> void:
	var tray: Array[Lump] = [_block(Vector3(TRAY.x, FLOOR, TRAY.y), Vector3(0, FLOOR / 2.0, 0))]
	for side: int in [-1, 1]:
		tray.append(_block(Vector3(WALL, RIM, TRAY.y), Vector3(side * (TRAY.x - WALL) / 2.0, RIM / 2.0, 0)))
		tray.append(_block(Vector3(TRAY.x, RIM, WALL), Vector3(0, RIM / 2.0, side * (TRAY.y - WALL) / 2.0)))
	var body := _solid(tray, Transform3D.IDENTITY, "tray")
	await wait_frames(2)
	for part in CopterBook.book().parts:
		for version in part.versions:
			var lumps := _lumps(version.model)
			check("setup: %s on the ground would touch the crate" % version.id,
					not _touched(lumps, Transform3D.IDENTITY).is_empty())
			check("%s is off the crate's floor and walls" % version.id,
					_touched(lumps, version.crate_pose).is_empty())
			var points := _corners(lumps, version.crate_pose)
			var box := AABB(points[0], Vector3.ZERO)
			for point in points:
				box = box.expand(point)
			check("%s rests in the straw" % version.id, box.position.y > FLOOR and box.position.y < STRAW,
					"lowest %.2f" % box.position.y)
			var out := Vector2(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z)) - TRAY / 2.0
			check("%s doesn't stick out too far" % version.id, out.x < OVERHANG.x and out.y < OVERHANG.y,
					"%.2f m at the sides, %.2f in front or behind" % [out.x, out.y])
	body.free()


## The ToyParts of [param scene], measured before they're joined into one mesh.
func _lumps(scene: PackedScene) -> Array[Lump]:
	var model := scene.instantiate() as Node3D
	var lumps := _lumps_of(model)
	model.free()
	return lumps


## The same of [param model], which mustn't have been in the tree yet, without hidden ones.
func _lumps_of(model: Node3D) -> Array[Lump]:
	var lumps: Array[Lump] = []
	for part: ToyPart in model.find_children("*", "ToyPart", true, false):
		if not part.visible:
			continue
		part.ensure_built()
		var lump := Lump.new()
		lump.title = part.name
		lump.shape = part.mesh.create_convex_shape(true, false)
		lump.corners = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var node: Node3D = part
		while node != model:
			lump.place = node.transform * lump.place
			node = node.get_parent() as Node3D
		lumps.append(lump)
	return lumps


func _block(size: Vector3, at: Vector3) -> Lump:
	var lump := Lump.new()
	var box := BoxMesh.new()
	box.size = size
	lump.shape = box.create_convex_shape(true, false)
	lump.place.origin = at
	return lump


## A body of [param lumps] at [param place] for _touched() to find by its name.
func _solid(lumps: Array[Lump], place: Transform3D, title: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = LAYER
	body.set_meta(&"title", title)
	for lump in lumps:
		var shape := CollisionShape3D.new()
		shape.shape = _placed(lump, Transform3D.IDENTITY)
		body.add_child(shape)
	body.transform = place
	world.add_child(body)
	return body


## The names of the bodies [param lumps] at [param place] touch.
func _touched(lumps: Array[Lump], place: Transform3D) -> Array[String]:
	var titles: Array[String] = []
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = LAYER
	for lump in lumps:
		query.shape = _placed(lump, place)
		for hit in world.get_world_3d().direct_space_state.intersect_shape(query):
			var title: String = (hit.collider as Node).get_meta(&"title")
			if not titles.has(title):
				titles.append(title)
	return titles


## The shape of [param lump] in the model at [param place]. Its corners are moved, not the
## shape: physics doesn't measure a squashed one right.
func _placed(lump: Lump, place: Transform3D) -> ConvexPolygonShape3D:
	var shape := ConvexPolygonShape3D.new()
	shape.points = place * lump.place * lump.shape.points
	return shape


func _corners(lumps: Array[Lump], place: Transform3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	for lump in lumps:
		points.append_array(place * lump.place * lump.corners)
	return points


## The middle of the box round [param lumps].
func _middle(lumps: Array[Lump]) -> Vector3:
	var points := _corners(lumps, Transform3D.IDENTITY)
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	return box.get_center()


## The id of the part the crates offer on day [param index] (from 0), or "none".
func _offer_on(index: int) -> StringName:
	RunState.day_index = index
	var part := RunState.todays_offer()
	return part.id if part else &"none"
