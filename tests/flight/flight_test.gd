extends GameTest
## The flight's scene (levels/flight/flight.tscn), up to the landing. Over every set of parts
## the copter and its crew stay on the screen and off the miles, the loop too, on a wide and
## a tall screen as well; it never jumps from one place to another; each caption shows in its
## own moment; the miles count up to the plan's; and the woods and clouds reach past both
## edges of the screen all the way.

const FLIGHT := "res://levels/flight/flight.tscn"
const SCREENS: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1152, 864), Vector2i(1512, 648)]
## How finely the flight is looked at (s).
const STEP := 0.125
## The furthest the copter may move or tip in one frame at 60 fps (m, radians): more is a jump.
const MOST_MOVED := 0.22
const MOST_TIPPED := 0.25
const PARTS: Array[StringName] = [&"wheels", &"engine", &"propeller", &"horn"]

var flight: Flight
var words: FlightWords
## The flight up to the landing (s).
var length := 0.0


func run() -> void:
	flight = add_scene(FLIGHT, Vector3.ZERO) as Flight
	flight.set_process(false)
	await wait_frames(2)
	# Not before: the first frame puts the window back.
	root.size = SCREENS[0]
	await wait_frames(2)
	words = flight.get_node("Words") as FlightWords
	length = flight.plan.start_of(FlightPlan.Phase.LANDING)
	_check_opening()
	_check_words()
	_check_clock()
	_check_birds()
	_check_no_gaps("at 1152x648")
	# Between them, every moment there is.
	for set_of: int in [0, 15]:
		_begin_set(set_of)
		_check_smooth(set_of)
	var screen := root.get_visible_rect().size
	for set_of in 16:
		_begin_set(set_of)
		await _check_room(set_of, "at %.0fx%.0f" % [screen.x, screen.y])
	for size in SCREENS.slice(1):
		root.size = size
		await wait_frames(2)
		var shape := "at %dx%d" % [size.x, size.y]
		_begin_set(15)
		await _check_room(15, shape)
		_check_no_gaps(shape)


func _begin_set(set_of: int) -> void:
	flight.start(_parts(set_of), [1, 2] as Array[int])


## The parts of the set [param set_of]: a bit for each fine one.
func _parts(set_of: int) -> Dictionary[StringName, int]:
	var parts: Dictionary[StringName, int] = {}
	for i in PARTS.size():
		parts[PARTS[i]] = RunState.PART_FINE if set_of & (1 << i) else RunState.PART_SCRAP
	return parts


## Once the copter has come into view it just flies for a bit: level, with nothing said.
func _check_opening() -> void:
	var copter := flight.get_node("Copter") as FlyingCopter
	for set_of: int in [0, 15]:
		_begin_set(set_of)
		# The wheels' own movement only starts some way into their moment.
		var bump := flight.plan.start_of(FlightPlan.Phase.WHEELS) + FlightMoments.START * flight.moment_time
		var strays := []
		for i in range(ceili(Flight.ENTER_TIME * FPS), floori(bump * FPS)):
			var t := float(i) / FPS
			flight.show_at(t)
			if absf(copter.position.y - FlightMoments.CRUISE) > 0.35 or words.word() \
					or (words.caption() and flight.part_at(t) == &""):
				strays.append([t, copter.position.y, words.caption()])
		check("set %d: about two seconds of plain flying before the treetops" % set_of,
				bump - Flight.ENTER_TIME >= 1.8 and strays.is_empty(),
				"%.2f s, %s" % [bump - Flight.ENTER_TIME, strays.slice(0, 2)])


func _check_words() -> void:
	for set_of: int in [0, 15]:
		_begin_set(set_of)
		var wrong := []
		for i in PARTS.size():
			var share := flight.plan.start_of(FlightPlan.Phase.WHEELS) + i * flight.moment_time
			flight.show_at(share + flight.moment_time * 0.5)
			var says: String = FlightPlan.CAPTIONS[PARTS[i]][1 if set_of else 0]
			if words.caption() != says or flight.part_at(flight.time) != PARTS[i]:
				wrong.append([PARTS[i], words.caption()])
			flight.show_at(share)
			if words.caption():
				wrong.append([PARTS[i], "faded in at once"])
		check("set %d: each caption in its own moment" % set_of, wrong.is_empty(), str(wrong))
		flight.show_at(length + 0.1)
		check("set %d: none in the landing" % set_of, words.caption() == "", words.caption())
		check("set %d: all its miles by the landing" % set_of,
				words.miles_text() == "%d miles" % flight.plan.miles, words.miles_text())
		var said := {}
		var crowded := []
		for i in floori(length / STEP):
			flight.show_at(i * STEP)
			if words.word():
				said[words.word()] = flight.part_at(flight.time)
				# While it pops up it's bigger for a moment, but its middle is the same.
				var place := words.word_rect()
				if not root.get_visible_rect().encloses(place) or place.intersects(words.miles_rect()):
					crowded.append([words.word(), place])
		var meant := {"HONK!": &"horn"} if set_of else {"FWUMP": &"propeller", "clonk clonk": &"horn"}
		check("set %d: its big words, in their moments" % set_of, said == meant, str(said))
		check("set %d: they're on the screen and off the miles" % set_of, crowded.is_empty(), str(crowded.slice(0, 2)))


func _check_clock() -> void:
	_begin_set(0)
	flight.set_process(true)
	for i in Flight.WAIT_FRAMES:
		flight._process(0.5)
	var wipe := words.get_node("Wipe") as CloudWipe
	check("it waits behind the clouds", flight.time == 0.0 and wipe.amount == 1.0,
			"%.2f s, %.2f covered" % [flight.time, wipe.amount])
	flight._process(0.5)
	flight.set_process(false)
	check("then the clock moves it on", is_equal_approx(flight.time, 0.5) and wipe.amount == 0.0,
			"%.2f s, %.2f covered" % [flight.time, wipe.amount])


## The cowbell's birds shake the copter as they land and peck: it's steady before.
func _check_birds() -> void:
	_begin_set(0)
	var start := flight.plan.start_of(FlightPlan.Phase.HORN)
	var before := _shaking(start, start + 0.5)
	var after := _shaking(start + flight.moment_time * 0.75, length - 0.1)
	check("the birds shake the copter", after > before * 5.0, "%.2f from %.2f rad/s" % [after, before])
	_begin_set(15)
	after = _shaking(start + flight.moment_time * 0.75, length - 0.1)
	check("a fine horn's don't", after < before * 5.0, "%.2f rad/s" % after)


## How fast the copter rocks between [param from] and [param to], on average (radians/s).
func _shaking(from: float, to: float) -> float:
	var copter := flight.get_node("Copter") as FlyingCopter
	var rocked := 0.0
	flight.show_at(from)
	var before := copter.transform.basis.y
	for i in range(1, floori((to - from) * FPS)):
		flight.show_at(from + i / float(FPS))
		rocked += copter.transform.basis.y.angle_to(before)
		before = copter.transform.basis.y
	return rocked / (to - from)


## The copter goes smoothly from frame to frame, moments' ends and all.
func _check_smooth(set_of: int) -> void:
	var copter := flight.get_node("Copter") as FlyingCopter
	var moved := 0.0
	var tipped := 0.0
	var before := Transform3D.IDENTITY
	for i in floori(length * FPS):
		flight.show_at(i / float(FPS))
		var now := copter.transform
		if i > 0:
			moved = maxf(moved, absf((now * (Vector3.UP * Flight.COPTER_MIDDLE)
					- before * (Vector3.UP * Flight.COPTER_MIDDLE)).y))
			tipped = maxf(tipped, now.basis.y.angle_to(before.basis.y))
		before = now
	check("set %d: no jumps" % set_of, moved < MOST_MOVED and tipped < MOST_TIPPED,
			"%.2f m, %.2f rad" % [moved, tipped])


## Everything of the copter, wherever its propeller has turned to and with both hopping, is
## on the screen and clear of the miles, from when it has come in from above.
func _check_room(set_of: int, shape: String) -> void:
	var copter := flight.get_node("Copter") as FlyingCopter
	var camera := flight.get_node("Camera") as Camera3D
	flight.show_at(0.0)
	await wait_frames(1)
	var points := _points(copter)
	var screen := root.get_visible_rect()
	var least_edge := INF
	var least_miles := INF
	var at := 0.0
	var t := Flight.ENTER_TIME
	while t < length:
		flight.show_at(t)
		var miles := words.miles_rect()
		for point in points:
			var seen := camera.unproject_position(copter.transform * point)
			least_edge = minf(least_edge, minf(minf(seen.x, seen.y),
					minf(screen.size.x - seen.x, screen.size.y - seen.y)))
			var off := seen.clamp(miles.position, miles.end).distance_to(seen)
			if off < least_miles:
				least_miles = off
				at = t
		t += STEP
	check("set %d %s: on the screen" % [set_of, shape], least_edge > 0.0, "%.0f px" % least_edge)
	check("set %d %s: clear of the miles" % [set_of, shape], least_miles > 0.0,
			"%.0f px at %.1f s" % [least_miles, at])


## The outside of [param copter], in its own space, to about 0.1 m.
func _points(copter: FlyingCopter) -> PackedVector3Array:
	var found := {}
	var propeller := copter.piece(&"propeller")
	for mesh: MeshInstance3D in copter.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var place := copter.global_transform.affine_inverse() * mesh.global_transform
		var turns := propeller == mesh or propeller.is_ancestor_of(mesh)
		var hops := false
		for player: int in [1, 2]:
			hops = hops or copter.crew_figure(player).is_ancestor_of(mesh)
		for corner in mesh.mesh.create_convex_shape(true, false).points:
			var point := place * corner
			for turn in 8 if turns else 1:
				var middle := FlyingCopter.PROPELLER_AT
				var turned := (point - middle).rotated(Vector3.UP, turn * TAU / 8.0) + middle
				found[turned.snappedf(0.1)] = true
			if hops:
				found[(point + Vector3.UP * 0.31).snappedf(0.1)] = true
	# Only the corners of a skin round it all: the rest are inside.
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(found.keys())
	var cloud := ArrayMesh.new()
	cloud.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	return cloud.create_convex_shape(true, false).points


## Every strip reaches past both edges at every point of the flight, with no wider a gap
## between two pines, or where two copies meet, than its rows leave.
func _check_no_gaps(shape: String) -> void:
	var forest := flight.get_node("Forest") as PassingForest
	var sky := flight.get_node("Camera/Sky") as FlightSky
	var camera := flight.get_node("Camera") as Camera3D
	var half := root.get_visible_rect().size.x * 0.5 / Flight.PIXELS_PER_METRE
	var short := []
	var t := 0.0
	while t < length + flight.landing_time:
		flight.show_at(t)
		for strip in forest.strips:
			var reach := strip.reach()
			if reach.x > camera.position.x - half - 2.0 or reach.y < camera.position.x + half + 2.0:
				short.append([t, reach])
		var reach := sky.clouds.reach()
		if reach.x > -half - 2.0 or reach.y < half + 2.0:
			short.append([t, reach])
		t += STEP
	check("%s: the woods and clouds pass both edges" % shape, short.is_empty(), str(short.slice(0, 3)))
	var widest := 0.0
	for strip in forest.strips:
		var along: Array[float] = []
		for place: Transform3D in strip.placed[0]:
			along.append(place.origin.x)
		along.sort()
		along.append(along[0] + strip.period)
		for i in along.size() - 1:
			widest = maxf(widest, along[i + 1] - along[i])
	check("%s: no gap in a strip" % shape, widest < PassingForest.TREE_RADIUS * 2.0, "%.2f m" % widest)
