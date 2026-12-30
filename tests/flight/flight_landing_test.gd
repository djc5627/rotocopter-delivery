extends GameTest
## The landings of the flight (levels/flight/flight_landing.gd). Over every set of parts:
## the landing its fine parts earn, bouncing off three parts with scrap first, and at the end
## nothing in the air and everyone aboard standing on the screen. It joins on to the last
## moment with no jump, looks the same however long the frames are, and going back gives a
## whole copter again. The sign says the miles, or the marsh only on the flight that gets
## there.

const FLIGHT := "res://levels/flight/flight.tscn"
const SCREENS: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1152, 864), Vector2i(1512, 648)]
const PARTS: Array[StringName] = [&"wheels", &"engine", &"propeller", &"horn"]
const PIECES: Array[StringName] = [&"wheels", &"engine", &"propeller", &"horn", FlyingCopter.FRAME]
## The words of each landing, in order.
const WORDS: Dictionary[FlightPlan.Landing, Array] = {
	FlightPlan.Landing.SOFT: ["Perfect landing!", "creak...", "...clunk"],
	FlightPlan.Landing.BOUNCY: ["BOING", "Boing", "boing"],
	FlightPlan.Landing.CRASH: ["AAAAAA!", "BOOM", "cough"],
}
## The furthest the copter may move or tip in one frame as the landing takes over (m, radians).
const MOST_MOVED := 0.15
const MOST_TIPPED := 0.15

var flight: Flight
var copter: FlyingCopter
var landing: FlightLanding
var words: FlightWords
var start := 0.0
var end := 0.0


func run() -> void:
	flight = add_scene(FLIGHT, Vector3.ZERO) as Flight
	flight.set_process(false)
	await wait_frames(2)
	# Not before: the first frame puts the window back.
	root.size = SCREENS[0]
	await wait_frames(2)
	copter = flight.get_node("Copter") as FlyingCopter
	landing = flight.get_node("Landing") as FlightLanding
	words = flight.get_node("Words") as FlightWords
	start = flight.plan.start_of(FlightPlan.Phase.LANDING)
	end = flight.plan.start_of(FlightPlan.Phase.MAP)
	for set_of in 16:
		_check_landing(set_of)
	for size in SCREENS:
		root.size = size
		await wait_frames(2)
		for set_of: int in [0, 3, 15]:
			_check_words(set_of, "at %dx%d" % [size.x, size.y])
	_check_alone()
	_check_any_frames()
	await _check_back()
	_check_sign()
	_check_landed()


func _start_with(set_of: int, crew: Array[int] = [1, 2], from := 0) -> void:
	var parts: Dictionary[StringName, int] = {}
	for i in PARTS.size():
		parts[PARTS[i]] = RunState.PART_FINE if set_of & (1 << i) else RunState.PART_SCRAP
	flight.start(parts, crew, from)


## One whole landing, frame by frame, from just before it.
func _check_landing(set_of: int) -> void:
	_start_with(set_of)
	var fine: Array[StringName] = []
	for i in PARTS.size():
		if set_of & (1 << i):
			fine.append(PARTS[i])
	var kind := FlightPlan.Landing.CRASH if fine.size() < 2 \
			else FlightPlan.Landing.SOFT if fine.size() == 4 else FlightPlan.Landing.BOUNCY
	var off: Array[StringName] = []
	var one_by_one := 0
	var lowest := INF
	var moved := 0.0
	var tipped := 0.0
	var before := Transform3D.IDENTITY
	var up := Vector3.UP * Flight.COPTER_MIDDLE
	for i in range(-5, ceili((end - start) * FPS) + 1):
		flight.show_at(start + i / float(FPS))
		var now := copter.transform
		if i > -5 and i < FPS:
			moved = maxf(moved, absf((now * up - before * up).y))
			tipped = maxf(tipped, now.basis.y.angle_to(before.basis.y))
		before = now
		var newly := PIECES.filter(func(id: StringName) -> bool: return copter.is_loose(id) and not id in off)
		off.append_array(newly)
		one_by_one += 1 if newly.size() == 1 else 0
		if off.is_empty():
			lowest = minf(lowest, _lowest())
	check("set %d: joins on with no jump" % set_of, moved < MOST_MOVED and tipped < MOST_TIPPED,
			"%.2f m, %.2f rad" % [moved, tipped])
	check("set %d: it comes down, and not into the ground" % set_of, lowest < 0.25 and lowest > -0.1,
			"%.2f m" % lowest)
	check("set %d: its landing" % set_of, landing.kind == kind, str(landing.kind))
	if kind == FlightPlan.Landing.BOUNCY:
		var scrap := PARTS.filter(func(id: StringName) -> bool: return not id in fine)
		check("set %d: loses three as it bounces, scrap first" % set_of, one_by_one == 3
				and off.slice(0, scrap.size()) == scrap, str(off))
	else:
		check("set %d: it all goes at once" % set_of, one_by_one == 0, str(off))
	check("set %d: nothing is left in the air" % set_of, off.size() == PIECES.size() and copter.is_settled(),
			"%s, still: %s" % [off, copter.is_settled()])
	_check_standing("set %d" % set_of, 2)


## The lowest point of the copter while it's whole (m).
func _lowest() -> float:
	var low := INF
	for id in PIECES:
		var place := copter.piece(id).global_transform
		for point in copter._hulls[id]:
			low = minf(low, (place * point).y)
	return low


## Everyone aboard is on their feet on the ground, facing us, apart, and on the screen.
func _check_standing(what: String, aboard: int) -> void:
	var camera := flight.get_node("Camera") as Camera3D
	var wrong := []
	for figure in landing.crew():
		var feet := figure.global_position
		var screen := root.get_visible_rect()
		if absf(feet.y) > 0.01 or figure.global_basis.y.normalized().y < 0.999 \
				or (-figure.global_basis.z.normalized()).z < 0.9 or not figure.is_visible_in_tree() \
				or not screen.has_point(camera.unproject_position(feet)) \
				or not screen.has_point(camera.unproject_position(feet + Vector3.UP * 1.6)):
			wrong.append([figure.name, feet])
	check("%s: everyone stands on the screen" % what, landing.crew().size() == aboard and wrong.is_empty(),
			"%d off, wrong: %s" % [landing.crew().size(), wrong])


func _check_words(set_of: int, shape: String) -> void:
	_start_with(set_of)
	var said := []
	var crowded := []
	var most_flash := 0.0
	var flash := words.get_node("Flash") as ColorRect
	for i in ceili((end - start) * FPS):
		flight.show_at(start + i / float(FPS))
		most_flash = maxf(most_flash, flash.modulate.a if flash.visible else 0.0)
		if words.word().is_empty():
			continue
		if not words.word() in said:
			said.append(words.word())
		var place := words.word_rect()
		if not root.get_visible_rect().encloses(place) or place.intersects(words.miles_rect()):
			crowded.append([words.word(), place])
	check("set %d %s: its big words" % [set_of, shape], said == WORDS[landing.kind], str(said))
	check("set %d %s: they're on the screen and off the miles" % [set_of, shape], crowded.is_empty(),
			str(crowded.slice(0, 2)))
	check("set %d %s: only a crash flashes, and it ends" % [set_of, shape],
			(most_flash > 0.5) == (landing.kind == FlightPlan.Landing.CRASH) and not flash.visible,
			"%.2f" % most_flash)


## One aboard, whoever it is, leaves from the front seat to the right.
func _check_alone() -> void:
	for set_of: int in [0, 3, 15]:
		for player: int in [1, 2]:
			_start_with(set_of, [player])
			flight.show_at(end)
			var what := "set %d, player %d alone" % [set_of, player]
			_check_standing(what, 1)
			check("%s: at the front" % what, not landing.crew().is_empty()
					and landing.crew()[0].position.x > copter.position.x)


## Straight to the end is the same as frame by frame.
func _check_any_frames() -> void:
	for set_of: int in [0, 3, 15]:
		_start_with(set_of)
		flight.show_at(end)
		var at_once := _places()
		_start_with(set_of)
		for i in ceili((end - start) * 24.0):
			flight.show_at(start + i / 24.0)
		flight.show_at(end)
		var by_steps := _places()
		var off := 0.0
		for i in at_once.size():
			off = maxf(off, at_once[i].distance_to(by_steps[i]))
		check("set %d: the same however long the frames" % set_of, off < 0.001, "%.4f m" % off)


func _places() -> PackedVector3Array:
	var places := PackedVector3Array()
	for id in PIECES:
		places.append(copter.piece(id).global_position)
	for figure in landing.crew():
		places.append(figure.global_position)
	return places


## Back to before anything came off, and round again: a whole copter with one crew.
func _check_back() -> void:
	_start_with(0)
	flight.show_at(end)
	flight.show_at(1.0)
	await wait_frames(1)
	check("back again: a whole copter", PIECES.all(func(id: StringName) -> bool: return not copter.is_loose(id)))
	check("back again: the crew aboard", landing.crew().is_empty()
			and copter.crew_figure(1).get_parent() == copter and copter.crew_figure(2).get_parent() == copter)
	flight.show_at(end)
	_start_with(15)
	await wait_frames(1)
	var figures := flight.find_children("*", "Node3D", true, false).filter(
			func(node: Node) -> bool: return node is ElfFigure)
	check("started again: none of the last crew left", figures.size() == 2, "%d" % figures.size())


func _check_sign() -> void:
	# Fine parts, miles before, the sign, whether there are pools.
	var cases := [
		[0, 0, "40 miles", false],
		[0, 39, "40 miles", false],
		[0, 40, "The marsh!", true],
		[0, 80, "40 miles", true],
		[1, 0, "55 miles", false],
		[7, 0, "The marsh!", true],
		[15, 200, "100 miles", true],
	]
	var wrong := []
	for case: Array in cases:
		_start_with(case[0], [1, 2], case[1])
		if landing.sign_text() != case[2] or landing.has_marsh() != case[3]:
			wrong.append([case, landing.sign_text(), landing.has_marsh()])
	check("the sign says the miles, or the marsh once", wrong.is_empty(), str(wrong))


func _check_landed() -> void:
	_start_with(0)
	var count := [0]
	flight.landed.connect(func() -> void: count[0] += 1)
	for i in Flight.WAIT_FRAMES:
		flight._process(0.1)
	check("drawing ahead leaves it at the start, whole", count[0] == 0 and flight.time == 0.0
			and not copter.is_loose(FlyingCopter.FRAME) and landing.crew().is_empty())
	flight.show_at(end - 0.05)
	var middle := (flight.get_node("Camera") as Camera3D).position.x
	for i in 5:
		flight._process(0.1)
	check("it says once that it has landed", count[0] == 1, "%d" % count[0])
	check("and stays there", is_equal_approx((flight.get_node("Camera") as Camera3D).position.x, middle))
