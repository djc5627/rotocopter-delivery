extends GameTest
## The map (ui/world_map/world_map.tscn). The copter starts at the old total and stops at the
## new one, with the line behind it, and never past the marsh; 0 miles is the woods and 80
## the marsh. The words for short of it, reaching it and past it. New run can't be pressed
## before the copter has stopped and arm_delay has passed, by a held key or click either, and
## comes once. It's all on the screen with nothing over anything else on a wide, a 4:3 and a
## notched phone's screen. The night behind it fills them all, with its cogs turning clear of
## the words. And it neither draws nor runs while it's hidden.

const MAP := "res://ui/world_map/world_map.tscn"
const PARTS: Array[StringName] = [&"wheels", &"engine", &"propeller", &"horn"]
## A phone's notch and home bar: left, right and bottom (px). Not the same on both sides, so
## a mix-up shows.
const NOTCH := Vector3(60.0, 44.0, 21.0)

var map: WorldMap
var copter: FlyingCopter
var face: MapFace
var pressed := 0
## The corners of the Old Clock, on the map.
var clock_points := PackedVector3Array()


func run() -> void:
	map = _add_map()
	await wait_frames(2)
	# Not before: the first frame puts the window back.
	root.size = Vector2i(1152, 648)
	await wait_frames(2)
	var clock := map.find_child("OldClock", true, false) as Node3D
	for mesh: MeshInstance3D in clock.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh:
			clock_points.append_array(mesh.global_transform * mesh.mesh.create_convex_shape(true, false).points)
	copter = map.find_children("*", "FlyingCopter", true, false)[0] as FlyingCopter
	face = map.find_children("*", "MapFace", true, false)[0] as MapFace
	map.new_run.connect(func() -> void: pressed += 1)
	await _check_rests()
	map.setup(_parts(0), [1, 2] as Array[int])
	_check_places()
	_check_movement()
	_check_words()
	await _check_clock()
	await _check_button()
	_check_backdrop_turns()
	await _check_room()


func _add_map() -> WorldMap:
	var made := (load(MAP) as PackedScene).instantiate() as WorldMap
	root.add_child(made)
	return made


func _parts(set_of: int) -> Dictionary[StringName, int]:
	var parts: Dictionary[StringName, int] = {}
	for i in PARTS.size():
		parts[PARTS[i]] = RunState.PART_FINE if set_of & (1 << i) else RunState.PART_SCRAP
	return parts


## Hidden at first, and whenever it's hidden after.
func _check_rests() -> void:
	var view := map.find_children("*", "SubViewport", true, false)[0] as SubViewport
	var rests := func() -> bool: return not map.visible \
			and view.render_target_update_mode == SubViewport.UPDATE_DISABLED \
			and not copter.can_process() and not map.is_processing()
	check("hidden at first, and at rest", rests.call(), "drawing: %d" % view.render_target_update_mode)
	map.show_flight(0, 40, "")
	await wait_frames(1)
	check("on show it draws and runs", map.visible and view.render_target_update_mode == SubViewport.UPDATE_ALWAYS
			and copter.can_process() and map.is_processing())
	check("as sharp as the screen", view.size == root.size and view.msaa_3d == root.msaa_3d,
			"%s, msaa %d" % [view.size, view.msaa_3d])
	map.hide()
	check("hidden again, at rest again", rests.call(), "drawing: %d" % view.render_target_update_mode)


## The woods are at 12 on the clock, the marsh at 3, and the miles even between.
func _check_places() -> void:
	var woods := MapFace.place_at(0.0)
	var marsh := MapFace.place_at(MilesFlown.MARSH)
	check("0 miles is the woods, at 12", flat(woods).distance_to(Vector3(0.0, 0.0, -MapFace.TRACK)) < 0.01, str(woods))
	check("the marsh is at 3", flat(marsh).distance_to(Vector3(MapFace.TRACK, 0.0, 0.0)) < 0.01, str(marsh))
	var angle := Vector3.FORWARD.angle_to(flat(MapFace.place_at(MilesFlown.MARSH * 0.25)))
	check("a quarter of the way is a quarter round", absf(angle - PI / 8.0) < 0.001, "%.3f" % angle)


## Off the copter's place for [param miles], along the ground (m).
func _off(miles: float) -> float:
	return flat(copter.position).distance_to(flat(MapFace.place_at(miles)))


func _check_movement() -> void:
	# Before, this week, where it starts and where it stops.
	for case: Array in [[0, 40, 0, 40], [40, 40, 40, 80], [40, 55, 40, 80], [55, 10, 55, 65], [95, 100, 80, 80]]:
		var what := "%d + %d" % [case[0], case[1]]
		map.show_flight(case[0], case[1], "")
		check("%s: starts at the old total" % what, _off(case[2]) < 0.01, "%.2f m off" % _off(case[2]))
		var before := map.miles_at(0.0)
		var wrong := []
		var turning := 0
		var frames := ceili(map.map_time * FPS)
		for i in frames + 1:
			map.show_at(i / float(FPS))
			var now := map.miles_at(map.time)
			if now < before or now > MilesFlown.MARSH or _off(now) > 0.01 or absf(face.line_miles() - now) > 1.0:
				wrong.append([map.time, now, face.line_miles()])
			before = now
			turning += 1 if copter.spin > 0.0 else 0
		check("%s: forwards only, the line behind it, never past the marsh" % what, wrong.is_empty(),
				str(wrong.slice(0, 2)))
		check("%s: its propeller turns if it moves" % what, (turning > frames / 2) == (case[2] != case[3])
				and (turning == 0) == (case[2] == case[3]), "%d frames" % turning)
		map.show_at(map.map_time + 5.0)
		check("%s: stops at the new one, propeller and all" % what, _off(case[3]) < 0.01 and copter.spin == 0.0
				and is_equal_approx(face.line_miles(), case[3]), "%.2f m off, line %.1f" % [_off(case[3]), face.line_miles()])


## What the words say that show: a line for each of [param names].
func _says(names: Array[String]) -> Array[String]:
	var says: Array[String] = []
	for word_name in names:
		var word := map.get_node(word_name) as Control
		if word.visible:
			says.append((word as PaperStrip).text if word is PaperStrip else (word as CutOutWord).text())
	return says


func _check_words() -> void:
	var right: Array[String] = ["Left", "LeftLine", "Later"]
	var later := "Opens in a later update"
	# Before, this week, the right's words at the start and once it has stopped.
	var cases := [
		[0, 40, ["80", "miles to the marsh"], ["40", "miles to the marsh"]],
		[0, 79, ["80", "miles to the marsh"], ["1", "miles to the marsh"]],
		[40, 40, ["40", "miles to the marsh"], ["Reached!", "The marsh is found", later]],
		[40, 55, ["40", "miles to the marsh"], ["Reached!", "The marsh is found", later]],
		[80, 40, ["Reached!", "the marsh"], ["Reached!", "the marsh", later]],
		[95, 100, ["Reached!", "the marsh"], ["Reached!", "the marsh", later]],
	]
	for case: Array in cases:
		var what := "%d + %d" % [case[0], case[1]]
		map.show_flight(case[0], case[1], "It flew!")
		var said := _says(right)
		check("%s: the words at the start" % what, said == Array(case[2], TYPE_STRING, &"", null), str(said))
		var flown := _says(["Flown", "FlownLine"])
		check("%s: this week's miles" % what, flown == (["+%d" % case[1], "miles this week"] as Array[String]), str(flown))
		map.show_at(map.map_time - 0.02)
		check("%s: no verdict or news while it moves" % what, _says(["Verdict", "Later"]).is_empty()
				and not "The marsh is found" in _says(right), str(_says(right)))
		map.show_at(map.map_time + 1.0)
		said = _says(right)
		check("%s: the words once it's there" % what, said == Array(case[3], TYPE_STRING, &"", null), str(said))
		check("%s: the verdict then" % what, _says(["Verdict"]) == (["It flew!"] as Array[String]), str(_says(["Verdict"])))


func _check_clock() -> void:
	map.show_flight(0, 40, "")
	await wait_seconds(1.0)
	check("the clock moves it on", absf(map.time - 1.0) < 0.05, "%.2f s" % map.time)


func _press_key(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.physical_keycode = KEY_ENTER
	event.pressed = down
	Input.parse_input_event(event)


func _click(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = _button().get_global_rect().get_center()
	event.global_position = event.position
	root.push_input(event)


func _button() -> Button:
	return map.get_node("NewRun") as Button


func _check_button() -> void:
	var armed_at := map.map_time + map.arm_delay
	pressed = 0
	map.show_flight(0, 40, "")
	map.set_process(false)
	for t: float in [0.0, map.map_time * 0.5, map.map_time, armed_at - 0.02]:
		map.show_at(t)
		map.press_new_run()
		_click(true)
		_click(false)
		check("at %.2f s it can't be pressed" % t, pressed == 0 and not map.is_armed() and not _button().visible)
	map.show_at(armed_at)
	check("then it can", map.is_armed() and _button().visible and not _button().disabled)
	map.press_new_run()
	map.press_new_run()
	check("and comes once", pressed == 1 and not map.is_armed(), "%d" % pressed)

	# The key, held from while it moves till long after, and let go; then a new press.
	pressed = 0
	map.show_flight(0, 40, "")
	map.set_process(true)
	await wait_seconds(1.0)
	_press_key(true)
	await wait_seconds(armed_at)
	check("a held key doesn't press it", map.is_armed() and pressed == 0, "%d" % pressed)
	_press_key(false)
	await wait_frames(3)
	check("nor letting go of it", pressed == 0, "%d" % pressed)
	_press_key(true)
	await wait_frames(3)
	_press_key(false)
	await wait_frames(3)
	check("a new press does, once", pressed == 1, "%d" % pressed)

	pressed = 0
	map.show_flight(0, 40, "")
	map.set_process(false)
	map.show_at(0.5)
	_click(true)
	map.show_at(armed_at + 1.0)
	await wait_frames(1)
	_click(false)
	check("nor does a click from before", pressed == 0, "%d" % pressed)
	_click(true)
	_click(false)
	check("a new click does", pressed == 1, "%d" % pressed)
	map.hide()
	check("hidden, it can't be pressed", not map.is_armed())


func _check_room() -> void:
	var shapes := {
		"1152x648": [Vector2i(1152, 648), Vector3.ZERO],
		"4:3": [Vector2i(1152, 864), Vector3.ZERO],
		"wide": [Vector2i(1512, 648), Vector3.ZERO],
		"a phone with a notch": [Vector2i(1404, 648), NOTCH],
	}
	var longest := ""
	for verdict in FlightPlan.VERDICTS:
		longest = verdict if verdict.length() > longest.length() else longest
	var copters: Dictionary[int, PackedVector3Array] = {}
	for set_of: int in [0, 15]:
		map.setup(_parts(set_of), [1, 2] as Array[int])
		copters[set_of] = _copter_points()
	for shape: String in shapes:
		map.hide()
		root.size = shapes[shape][0]
		await wait_frames(2)
		var wrong := []
		# The whole way there, with the longest words, and a copter of each kind of part.
		for case: Array in [[0, 100, 15], [0, 40, 0], [40, 40, 0], [95, 100, 15]]:
			map.show_flight(case[0], case[1], longest)
			map.set_process(false)
			map.insets = shapes[shape][1]
			var points := copters[case[2]]
			var t := 0.0
			while t < map.map_time + map.arm_delay + 1.0:
				map.show_at(t)
				wrong.append_array(_crowded(points, shapes[shape][1]))
				t += 0.2
		check("%s: all on the screen, and nothing over anything else" % shape, wrong.is_empty(),
				"%d wrong, %s" % [wrong.size(), wrong.slice(0, 3)])
		_check_backdrop(shape)
	map.hide()


func _backdrop() -> MapBackdrop:
	return map.get_node("Backdrop") as MapBackdrop


func _check_backdrop_turns() -> void:
	map.show_flight(0, 40, "")
	map.set_process(false)
	map.show_at(1.0)
	var before := _backdrop().cogs().map(func(cog: PaperCut) -> float: return cog.turn)
	map.show_at(2.0)
	var still := 0
	for i in before.size():
		still += 1 if is_equal_approx(before[i], _backdrop().cogs()[i].turn) else 0
	check("the night's cogs all turn", before.size() == MapBackdrop.COGS.size() and still == 0, "%d still" % still)


## The night fills the screen, its hills reach right across the bottom, and the cogs are at
## its sides, clear of the words.
func _check_backdrop(shape: String) -> void:
	var screen := root.get_visible_rect()
	var night := _backdrop()
	check("%s: the night fills it" % shape, night.get_rect().encloses(screen), str(night.get_rect()))
	var wide := 0
	for child in night.get_children():
		var cut := child as PaperCut
		if cut and not cut in night.cogs() and cut.bounds().position.x <= 0.0 \
				and cut.bounds().end.x >= screen.size.x and cut.bounds().end.y >= screen.size.y:
			wide += 1
	check("%s: the curtain and both hills reach right across" % shape, wide == 3, "%d" % wide)
	var over := []
	for cog in night.cogs():
		var place := Transform2D(0.0, cog.position) * cog.bounds()
		for word_name: String in ["Flown", "FlownLine", "Left", "LeftLine"]:
			var word := map.get_node(word_name) as Control
			# Cut-out letters have air over and under them.
			var air := 12.0 if word is CutOutWord else 0.0
			var box := Rect2(word.position, word.size).grow_individual(0.0, -air, 0.0, -air)
			# It's round: the corners of its own box don't count.
			if cog.position.distance_to(cog.position.clamp(box.position, box.end)) < place.size.y * 0.5:
				over.append([word_name, place])
		if not place.intersects(screen):
			over.append(["off the screen", place])
	check("%s: no cog behind the miles" % shape, over.is_empty(), str(over))


## The words, the button, the copter and the places that are off the screen or over each other.
func _crowded(points: PackedVector3Array, insets: Vector3) -> Array:
	var screen := root.get_visible_rect().size
	var free := Rect2(insets.x, 0.0, screen.x - insets.x - insets.y, screen.y - insets.z)
	var words: Dictionary[String, Rect2] = {}
	for word_name: String in ["Flown", "FlownLine", "Left", "LeftLine", "Later", "Woods", "Marsh", "Verdict", "NewRun"]:
		var word := map.get_node(word_name) as Control
		# The verdict is on its way up from under the screen for a moment.
		if word.visible and not (word_name == "Verdict" and map.time < map.map_time + map.slide_time):
			var place := Rect2(word.position, word.size)
			# Cut-out letters stick out a bit at the sides, but have air over and under them.
			words[word_name] = place.grow_individual(8.0, -4.0, 8.0, -4.0) if word is CutOutWord else place
	var things: Dictionary[String, Rect2] = {"the copter": _seen(copter.transform * points)}
	things["the Old Clock"] = _seen(clock_points)
	var spots: Array[Vector3] = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
	for i in spots.size():
		var island := PackedVector3Array()
		for side: Vector3 in spots:
			island.append(spots[i] * MapFace.TRACK + side * MapPlaces.ISLAND)
		things["place %d" % i] = _seen(island)
	var rim := PackedVector3Array()
	for side: Vector3 in spots:
		rim.append(side * MapFace.RADIUS)
	var wrong := []
	if not free.encloses(_seen(rim)):
		wrong.append(["the face", _seen(rim)])
	# The miles may lie over the bare rim, but not what's under the face.
	for under: String in ["Verdict", "NewRun"]:
		if words.has(under) and words[under].intersects(_seen(rim)):
			wrong.append([under, words[under], "the face", _seen(rim)])
	var names := words.keys()
	for i in names.size():
		var place := words[names[i]]
		if not free.encloses(place):
			wrong.append([names[i], place, "off the screen"])
		for other: String in names.slice(i + 1):
			if place.intersects(words[other]):
				wrong.append([names[i], place, other, words[other]])
		for other in things:
			if place.intersects(things[other]):
				wrong.append([names[i], place, other, things[other]])
	if not free.encloses(things["the copter"]):
		wrong.append(["the copter", things["the copter"], "off the screen"])
	return wrong


## The rectangle on the screen round [param points] on the map (px).
func _seen(points: PackedVector3Array) -> Rect2:
	var seen := Rect2(map.on_screen(points[0]), Vector2.ZERO)
	for point in points:
		seen = seen.expand(map.on_screen(point))
	return seen


## The corners of everything of the copter, in its own space, wherever the propeller is.
func _copter_points() -> PackedVector3Array:
	var found := PackedVector3Array()
	var propeller := copter.piece(&"propeller")
	for mesh: MeshInstance3D in copter.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var place := copter.global_transform.affine_inverse() * mesh.global_transform
		var turns := propeller == mesh or propeller.is_ancestor_of(mesh)
		for corner in mesh.mesh.create_convex_shape(true, false).points:
			for turn in 8 if turns else 1:
				var middle := FlyingCopter.PROPELLER_AT
				found.append((place * corner - middle).rotated(Vector3.UP, turn * TAU / 8.0) + middle)
	# Only the corners of a skin round it all: the rest are inside.
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = found
	var cloud := ArrayMesh.new()
	cloud.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	return cloud.create_convex_shape(true, false).points
