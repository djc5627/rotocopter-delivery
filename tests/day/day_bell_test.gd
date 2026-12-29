extends GameTest
## The bell that calls the next customers and ends the day (DayBell, ElfPack,
## ElfReach.bell_in_reach, Day). With one waiting, or only the gold one still to come,
## a press only shakes it and pops up how many are left: "1 to go!". With a wave to come and
## room for it, holding Use for ring_time calls that wave and pays for it. Once everyone's
## served, or gone without their package, it ends the day, as passed. A hold for the one never
## does the other. It swings harder and harder, with a ring that fills. Letting go loses the
## progress, unless another elf is still at it, and two take half as long. It's the same with
## full hands, which throw only while it can't be rung. Not without a day or
## after it. Everything else Use does wins over it, and an elf at a table or a shelf never
## works it. Then the board: where it stands, no slot or table works it, a real press ends the
## day with its results, and the HUD's line about it is clear of everything else.
##
## Bare worlds: homes far off, a spawner, a Deliveries, a Day, and the elf in front of the
## bell.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const BELL_SCENE := "res://entities/post_office/day_bell.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const JAR := "res://data/items/spore_jar.tres"
const BEST_PATH := "user://day_bell_test_best.cfg"
const SEED := 1357
## When a wave or a gold customer that never comes would (s).
const NEVER := 500.0
## Where the elf stands, facing the bell (-Z).
const ELF_AT := Vector3(0, 0, 1.0)
const SHAPES := [Vector2i(1152, 648), Vector2i(1404, 648)]

var world: Node3D
var spawner: CustomerSpawner
var deliveries: Deliveries
var day: Day
var bell: DayBell
var elf: Elf
## What day_ended said, and how often results_due came.
var ended: Array[bool] = []
var results := 0


func run() -> void:
	RunState.reset()
	await _customers_left()
	await _gold_customer()
	await _rings()
	await _letting_go()
	await _two_elves()
	await _served_meanwhile()
	await _calls()
	await _call_with_room()
	await _call_overtaken()
	await _full_hands()
	await _full_hands_waiting()
	await _out_of_use()
	await _better_things()
	await _at_a_slot()
	world.free()
	await _board()
	RunState.reset()


## A day of waves at [param times], with a gold customer at [param gold_at] if it's not
## negative, started, with its first customers out.
func _build(times: Array, sizes: Array, gold_at := -1.0) -> void:
	if is_instance_valid(world):
		world.free()
	ended.clear()
	results = 0
	Sfx.reset()
	world = make_world()
	for i in 4:
		add_scene(HOME_SCENE, Vector3(i * 8.0 - 12.0, 0, -20), world)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = false
	spawner.wave_times = PackedFloat32Array(times)
	spawner.wave_sizes = PackedInt32Array(sizes)
	if gold_at >= 0.0:
		spawner.set_part(CopterBook.book().parts[0], null, gold_at)
	world.add_child(spawner)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	day = Day.new()
	day.spawner = spawner
	day.deliveries = deliveries
	day.results_delay = 0.2
	day.day_ended.connect(func(passed: bool) -> void: ended.append(passed))
	day.results_due.connect(func() -> void: results += 1)
	world.add_child(day)
	bell = add_scene(BELL_SCENE, Vector3.ZERO, world) as DayBell
	elf = add_scene(ELF_SCENE, ELF_AT, world) as Elf
	await wait_frames(2)
	day.start_now()
	await wait_frames(3)


## A day whose only customer has been served.
func _build_done() -> void:
	await _build([0.0], [1])
	_serve_all()
	await wait_frames(2)


func _serve(customer: Character) -> void:
	customer.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate())
	deliveries.delivered.emit("mailbox", customer_home(customer), customer.global_position)


func _serve_all() -> void:
	for customer in spawner.waiting_customers():
		_serve(customer)


func customer_home(customer: Character) -> Home:
	for home in spawner.get_homes():
		if home.customer == customer:
			return home
	return null


func _press() -> void:
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	await wait_frames(2)


## The numbers popped up over the bell now.
func _pops() -> Array[String]:
	var found: Array[String] = []
	for each in bell.find_children("*", "Label3D", true, false):
		found.append((each as Label3D).text)
	return found


func _clear_pops() -> void:
	for each in bell.find_children("*", "Label3D", true, false):
		each.free()


## Holds Use at a bell that isn't to ring for much longer than it would take.
func _check_wont_ring(label: String, text: String) -> void:
	_clear_pops()
	check("%s: Use is for the bell" % label, elf.use_target() == bell, str(elf.use_target()))
	elf.touch_use = true
	await wait_frames(3)
	check("%s: it says \"%s\", once" % [label, text], _pops() == ([text] as Array[String]), str(_pops()))
	check("%s: it shakes" % label, bell.swing() > 0.0)
	await wait_seconds(bell.ring_time + 0.3)
	check("%s: holding on doesn't ring it" % label, day.state == Day.State.RUNNING and ended.is_empty()
			and bell.progress() == 0.0, "%.2f" % bell.progress())
	check("%s: and it hangs still again" % label, bell.swing() == 0.0, "%.1f" % bell.swing())
	elf.touch_use = false
	await wait_frames(2)


func _check_rings(label: String) -> void:
	elf.touch_use = true
	await wait_seconds(bell.ring_time + 0.1)
	elf.touch_use = false
	check("%s: holding Use ends the day, once, passed" % label,
			day.state == Day.State.OVER and ended == ([true] as Array[bool]), str(ended))


func _customers_left() -> void:
	await _build([0.0], [2])
	await _check_wont_ring("two waiting", "2 to go!")
	_serve(spawner.waiting_customers()[0])
	await wait_frames(2)
	await _check_wont_ring("one waiting", "1 to go!")
	_serve_all()
	await wait_frames(2)
	await _check_rings("nobody left")

	await _build([0.0, NEVER], [2, 4])
	_serve(spawner.waiting_customers()[0])
	await wait_frames(2)
	await _check_wont_ring("one waiting, and more in a wave to come than there are free homes", "5 to go!")


func _gold_customer() -> void:
	await _build([0.0], [1], NEVER)
	_serve_all()
	await wait_frames(2)
	await _check_wont_ring("the gold one still to come", "1 to go!")
	spawner._part_time = 0.0
	await wait_frames(3)
	var gold := spawner.part_customer()
	check("setup: the gold one is out", gold != null)
	await _check_wont_ring("the gold one waiting", "1 to go!")
	_serve(gold)
	await wait_frames(2)
	await _check_rings("the gold one served")

	# Gone without their package: nobody would ever serve them.
	await _build([0.0], [2], 0.0)
	_serve(spawner.waiting_customers().filter(func(each: Character) -> bool:
			return each != spawner.part_customer())[0])
	check("setup: the gold one gives up", spawner.lose_customer(customer_home(spawner.part_customer())))
	await wait_frames(2)
	await _check_wont_ring("the gold one gone, one waiting", "1 to go!")
	check("setup: another gives up", spawner.lose_customer(
			customer_home(spawner.waiting_customers().filter(func(each: Character) -> bool:
			return each.wants_package())[0])))
	await wait_frames(2)
	await _check_rings("everyone else gone")


func _rings() -> void:
	await _build_done()
	check("everyone served: the day goes on", day.state == Day.State.RUNNING and bell.can_ring())
	check("the bell is outlined for Use", elf.shown_use_target() == bell and elf.outline().targets().has(bell)
			and elf.outline().shown_count() > 0, "%d meshes" % elf.outline().shown_count())
	var pivot := bell.get_node(^"Swing") as Node3D
	var frames := 0
	var widest: Array[float] = [0.0, 0.0, 0.0]
	await wait_seconds(1.0)
	check("it sways a little by itself", is_equal_approx(bell.swing(), bell.idle_swing), "%.1f" % bell.swing())
	check("with no ring", not bell.hold_ring().visible)
	elf.touch_use = true
	while day.state == Day.State.RUNNING and frames < 10 * FPS:
		await physics_frame
		if day.state != Day.State.RUNNING:
			break
		var third := mini(int(bell.progress() * 3.0), 2)
		widest[third] = maxf(widest[third], absf(rad_to_deg(pivot.rotation.z)))
		frames += 1
	check("one elf rings it in ring_time", absf(frames / float(FPS) - bell.ring_time) < 0.06,
			"%.2f s" % (frames / float(FPS)))
	check("it swings harder and harder", widest[0] > 2.0 and widest[1] > widest[0] + 5.0
			and widest[2] > widest[1] + 5.0, str(widest))
	check("the day is passed, with time left, and nothing pops up", ended == ([true] as Array[bool])
			and day.passed() and day.time_left() > 1.0 and spawner.is_stopped() and _pops().is_empty())
	check("the bell sounds, once", Sfx.play_count(&"bell_rung") == 1)
	check("it sounds as won", Sfx.play_count(&"day_won") == 1 and Sfx.play_count(&"day_lost") == 0)
	await wait_seconds(bell.ring_time + 0.5)
	check("holding on ends nothing twice, and the results follow", ended.size() == 1 and results == 1,
			"%d ends, %d results" % [ended.size(), results])


func _letting_go() -> void:
	await _build_done()
	for i in 2:
		elf.touch_use = true
		await wait_seconds(bell.ring_time * 0.9)
		check("hold %d: nearly rung" % i, bell.progress() > 0.8 and day.state == Day.State.RUNNING,
				"%.2f" % bell.progress())
		check("hold %d: the ring shows it" % i, bell.hold_ring().visible
				and absf(bell.hold_ring().get_progress() - bell.progress()) < 0.05,
				"%.2f" % bell.hold_ring().get_progress())
		elf.touch_use = false
		await wait_frames(3)
		check("hold %d: the ring goes" % i, not bell.hold_ring().visible)
		check("hold %d: letting go loses it" % i, bell.progress() == 0.0, "%.2f" % bell.progress())
	elf.touch_use = true
	await wait_seconds(bell.ring_time * 0.5)
	elf.global_position = ELF_AT + Vector3.BACK * 5.0
	await wait_frames(3)
	check("so does walking off", bell.progress() == 0.0 and ended.is_empty())
	elf.touch_use = false


func _two_elves() -> void:
	await _build_done()
	var other := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	other.player_index = 2
	other.position = Vector3(0, 0, -1.0)
	other.rotation.y = PI
	world.add_child(other)
	await wait_frames(2)
	elf.touch_use = true
	other.touch_use = true
	await wait_seconds(bell.ring_time * 0.25)
	var before := bell.progress()
	check("two ring it twice as fast", absf(before - 0.5) < 0.05, "%.2f" % before)
	other.touch_use = false
	await wait_seconds(bell.ring_time * 0.25)
	check("with one still at it nothing is lost", bell.progress() > before + 0.2, "%.2f" % bell.progress())
	await wait_seconds(bell.ring_time * 0.3)
	check("and that one ends the day", day.state == Day.State.OVER)
	elf.touch_use = false


## The last customer is served while an elf holds Use at the bell.
func _served_meanwhile() -> void:
	await _build([0.0], [1])
	elf.touch_use = true
	await wait_frames(5)
	_serve_all()
	await wait_seconds(bell.ring_time + 0.3)
	check("a hold from before the last was served doesn't ring it", day.state == Day.State.RUNNING
			and bell.can_ring())
	elf.touch_use = false
	await wait_frames(2)
	await _check_rings("a new press")


## Two in a wave that's far off. With one waiting, and homes for them, a hold brings them out.
func _call_with_room() -> void:
	await _build([0.0, NEVER], [1, 2])
	check("one waiting, and room for two more: it can be rung", bell.job() == DayBell.Job.CALL
			and elf.use_target() == bell)
	elf.touch_use = true
	await wait_seconds(bell.ring_time + 0.2)
	elf.touch_use = false
	check("a hold calls them, and pays for each", spawner.spawned_count == 3
			and deliveries.score == 2 * deliveries.call_bonus and day.state == Day.State.RUNNING,
			"%d out, $%d" % [spawner.spawned_count, deliveries.score])


## Nobody waiting, and two in a wave that's far off: a hold brings them out.
func _calls() -> void:
	await _build([0.0, NEVER, NEVER * 2.0], [1, 2, 1])
	_serve_all()
	await wait_frames(2)
	check("nobody waiting, more to come: it can be rung", bell.job() == DayBell.Job.CALL
			and elf.use_target() == bell, "job %d" % bell.job())
	var money := deliveries.score
	var frames := 0
	elf.touch_use = true
	while spawner.waiting_customers().filter(func(each: Character) -> bool: return each.wants_package()).is_empty() \
			and frames < 10 * FPS:
		await physics_frame
		frames += 1
	check("a call takes ring_time", absf(frames / float(FPS) - bell.ring_time) < 0.06, "%.2f s" % (frames / float(FPS)))
	check("the whole wave is out, and the day goes on", spawner.spawned_count == 3
			and day.state == Day.State.RUNNING and ended.is_empty(), "%d out" % spawner.spawned_count)
	check("it pays for each of them", deliveries.score - money == 2 * deliveries.call_bonus,
			"$%d" % (deliveries.score - money))
	check("nobody counts as served for it", day.served == 1, "%d" % day.served)
	check("the bell sounds, not the counter bell", Sfx.play_count(&"bell_rung") == 1
			and Sfx.play_count(&"new_customers") == 1, "%d and %d" % [Sfx.play_count(&"bell_rung"), Sfx.play_count(&"new_customers")])
	_serve_all()
	await wait_seconds(bell.ring_time + 0.3)
	check("holding on calls nobody else", spawner.spawned_count == 3 and bell.job() == DayBell.Job.CALL)
	elf.touch_use = false
	await wait_frames(2)
	elf.touch_use = true
	await wait_seconds(bell.ring_time + 0.1)
	elf.touch_use = false
	check("a new hold does", spawner.spawned_count == 4 and bell.job() == DayBell.Job.NONE, "%d out" % spawner.spawned_count)
	_serve_all()
	await wait_frames(2)
	await _check_rings("then everyone served")


## The wave comes by itself during a hold to call it.
func _call_overtaken() -> void:
	await _build([0.0, 1.5], [1, 1])
	_serve_all()
	await wait_frames(2)
	var money := deliveries.score
	elf.touch_use = true
	await wait_frames(5)
	check("setup: a hold to call", bell.progress() > 0.0 and bell.job() == DayBell.Job.CALL)
	await until(func() -> bool: return spawner.spawned_count == 2, 3.0)
	await wait_frames(3)
	check("the wave came by itself: the hold is over", bell.progress() == 0.0)
	_serve_all()
	await wait_seconds(bell.ring_time + 0.3)
	check("it pays nothing, and never ends the day instead", deliveries.score == money
			and day.state == Day.State.RUNNING and bell.job() == DayBell.Job.END)
	elf.touch_use = false


func _load_up(packed: bool, count: int) -> void:
	for i in count:
		var thing := ItemBin.make_item(load(LAMP) as DeliveryItem, load(PACKAGE_SCENE) as PackedScene, 0.0)
		thing.packed = packed
		world.add_child(thing)
		elf._pick_up(thing)
	await wait_frames(2)


func _full_hands() -> void:
	for packed: bool in [true, false]:
		var label := "packages" if packed else "items"
		await _build([0.0, NEVER], [1, 1])
		_serve_all()
		await _load_up(packed, 3)
		check("%s: with full hands Use is for the bell, and it's outlined" % label,
				elf.use_target() == bell and elf.outline().targets().has(bell))
		# Bubbles only show in front of a camera.
		var camera := Camera3D.new()
		camera.position = Vector3(0, 8, 8)
		camera.rotation_degrees.x = -45.0
		world.add_child(camera)
		camera.make_current()
		var bubbles := BoxBubbles.new()
		world.add_child(bubbles)
		await wait_frames(2)
		var before := bubbles.bubbles().size()
		elf.touch_use = true
		await wait_seconds(bell.ring_time * 0.5)
		check("%s: no bubble covers the ring" % label, bubbles.bubbles().is_empty() and before == int(packed)
				and bell.hold_ring().visible, "%d before, %d now" % [before, bubbles.bubbles().size()])
		await wait_seconds(bell.ring_time * 0.5 + 0.1)
		elf.touch_use = false
		bubbles.free()
		check("%s: it calls, and nothing is thrown" % label, spawner.spawned_count == 2
				and elf.carried_packages().size() == 3, "%d out, %d held" % [spawner.spawned_count, elf.carried_packages().size()])
		_serve_all()
		await wait_frames(2)
		await _check_rings("%s in the arms" % label)
		check("%s: still held" % label, elf.carried_packages().size() == 3)


## With somebody waiting and no room for the next wave it can't be rung, so full hands throw.
func _full_hands_waiting() -> void:
	await _build([0.0, NEVER], [1, 4])
	await _load_up(false, 1)
	check("somebody waiting: with full hands Use isn't for the bell", elf.is_carrying() and elf.use_target() == null)
	_clear_pops()
	await _press()
	check("and a press throws, and the bell says nothing", not elf.is_carrying() and _pops().is_empty()
			and bell.progress() == 0.0)


func _out_of_use() -> void:
	await _build([0.0], [1])
	check("setup: in use with a day on", elf.use_target() == bell)
	day.end_day(true)
	await wait_frames(2)
	check("end_day(true) still passes a day with customers left", ended == ([true] as Array[bool]))
	check("once it's over, Use isn't for the bell", elf.use_target() == null, str(elf.use_target()))
	_clear_pops()
	await _press()
	check("and a press says nothing", _pops().is_empty())
	bell.free()
	day.free()
	bell = add_scene(BELL_SCENE, Vector3.ZERO, world) as DayBell
	await wait_frames(2)
	check("nor without a day", elf.use_target() == null)


## Each other thing Use does, with the bell nearer and in front of the elf.
func _better_things() -> void:
	await _build_done()
	var behind := ELF_AT + Vector3.BACK * 1.2
	var ahead := ELF_AT + Vector3(0.6, 0, -1.2)
	var tree := func() -> Node3D: return add_scene("res://world/props/tree/choppable_tree.tscn", ahead, world)
	var pest := func() -> Node3D:
		var each := add_scene("res://entities/hazards/pest/pest.tscn", ahead, world) as Pest
		each.start(PackedVector3Array([each.position]), PackedVector3Array())
		each.set_physics_process(false)
		return each
	var firefly := func() -> Node3D:
		var glade := FireflyGlade.new()
		glade.position = Vector3(30, 0, 0)
		world.add_child(glade)
		for each in glade.fireflies():
			each.set_physics_process(false)
			# Farther off than the bell, but in reach.
			each.catch_range = 1.4
		# After it has put them out, at the end of this frame.
		(func() -> void: glade.fireflies()[0].global_position = ELF_AT + Vector3(0.5, 0, -1.15)).call_deferred()
		return glade
	var patch := func() -> Node3D:
		var bin := (load("res://entities/post_office/item_bin.tscn") as PackedScene).instantiate() as ItemBin
		bin.item = load(JAR)
		bin.harvest = true
		bin.position = behind
		world.add_child(bin)
		return bin
	var box := func() -> Node3D: return make_pile([load(LAMP) as DeliveryItem], behind, world)
	var things := {"a beetle": pest, "a tree": tree, "a firefly": firefly, "a spore patch": patch,
			"a pile to box up": box}
	for what: String in things:
		var thing: Node3D = (things[what] as Callable).call()
		elf.global_position = ELF_AT
		await wait_frames(2)
		var target := elf.use_target()
		var wanted: Node3D = (thing as FireflyGlade).fireflies()[0] if thing is FireflyGlade else thing
		check("%s wins over the bell" % what, target == wanted, str(target))
		check("%s is farther than the bell" % what, flat(wanted.global_position - ELF_AT).length() > ELF_AT.z)
		thing.free()
		await wait_frames(2)
		check("%s gone, it's for the bell again" % what, elf.use_target() == bell, str(elf.use_target()))
	var useless := make_pile([load(LAMP) as DeliveryItem, load(JAR) as DeliveryItem], behind, world)
	await wait_frames(2)
	check("setup: a pile that makes nothing", not useless.can_seal() and useless.count == 2)
	check("a pile that makes nothing behind it doesn't stop it", elf.use_target() == bell)
	elf.rotation.y = PI
	await wait_frames(2)
	check("a bell behind the elf isn't rung", elf.use_target() == null, str(elf.use_target()))


## Beside a shelf's slot or a table with nothing to do there, holding Use.
func _at_a_slot() -> void:
	for path: String in [COUNTER_SCENE, TABLE_SCENE]:
		var label := "at the shelf" if path == COUNTER_SCENE else "at the table"
		await _build_done()
		var slots := (load(path) as PackedScene).instantiate() as ItemSlots
		if slots is PackageCounter:
			(slots as PackageCounter).slot_count = 1
		slots.position = Vector3(-0.8, 0, 0)
		world.add_child(slots)
		# A finished package: nothing for Use.
		var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
		package.item = load(LAMP)
		package.packed = true
		slots.place(package, 0)
		elf.global_position = Vector3(-0.5, 0, 0.9)
		await wait_frames(2)
		check("%s: the bell is in reach and in front" % label, elf.faces(bell.global_position)
				and flat(bell.global_position - elf.global_position).length() < elf.pickup_range)
		check("%s: Use isn't for it" % label, elf.use_target() == null, str(elf.use_target()))
		elf.touch_use = true
		await wait_seconds(bell.ring_time + 0.3)
		check("%s: holding Use doesn't ring it" % label, day.state == Day.State.RUNNING and bell.progress() == 0.0)
		elf.touch_use = false
		elf.global_position = ELF_AT
		await wait_frames(2)
		check("%s: a step over to the bell, it is" % label, elf.use_target() == bell, str(elf.use_target()))


func _board() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))
	RunState.reset()
	var level := load_level()
	await wait_frames(3)
	disable_pests()
	(level.get_node(^"ThiefSpawner") as ThiefSpawner).set_physics_process(false)
	day = level.get_node(^"Day") as Day
	spawner = day.spawner
	var days_results := level.find_children("*", "DayResults", true, false).front() as DayResults
	days_results.best_path = BEST_PATH
	var bells := get_nodes_in_group(&"day_bells")
	check("the board has one bell", bells.size() == 1, "%d" % bells.size())
	if bells.size() != 1:
		return
	bell = bells[0]
	elf = get_first_node_in_group(&"players") as Elf
	day.start_now()
	await wait_frames(2)
	check("it knows the day's customers, the gold one too", bell.left == day.day_customers()
			and spawner.part_offer() != null, "%d of %d" % [bell.left, day.day_customers()])
	# Everyone has been out and served.
	for customer in spawner.waiting_customers():
		customer.free()
	spawner.spawned_count = day.day_customers() - 1
	spawner._waves_out = spawner.wave_times.size()
	spawner._held = 0
	spawner._part_out = true
	spawner._part_state = CustomerSpawner.PartState.WON
	day.served = day.day_customers()
	await wait_frames(2)
	check("setup: nobody is left", bell.can_ring() and day.state == Day.State.RUNNING, "%d left" % bell.left)

	_board_place(level)
	await _board_hud(level)

	elf.global_position = bell.global_position + Vector3(0.3, 0, 1.0)
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0
	await wait_frames(2)
	# The board's TouchControls set touch_use every frame.
	Input.action_press(&"p1_use")
	await wait_seconds(bell.ring_time + 0.2)
	Input.action_release(&"p1_use")
	check("a real press rings it: the day is over and passed", day.state == Day.State.OVER and day.passed()
			and day.time_left() > 1.0)
	check("the run has the day", RunState.records.size() == 1, "%d" % RunState.records.size())
	await wait_seconds(day.results_delay + 0.3)
	check("and the results come up", days_results.visible)
	level.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BEST_PATH))


## No slot, table or bin works it from anywhere beside them, and it's in nobody's way.
func _board_place(level: Node) -> void:
	var space := (level as Node3D).get_world_3d().direct_space_state
	var places := PackedVector3Array()
	for slots: ItemSlots in get_nodes_in_group(&"item_slots"):
		for i in slots.things().size():
			places.append(slots.slot_position(i))
	check("setup: the shelves' four slots and the table", places.size() == 5, "%d" % places.size())
	var wrong := ""
	for place in places:
		for side: float in [-0.7, 0.7]:
			for turn in 8:
				elf.global_position = Vector3(place.x, 0.0, place.z + side)
				elf.rotation.y = turn * TAU / 8.0
				if elf.use_target() == bell:
					wrong = "%s, turned %d" % [elf.global_position, turn * 45]
	check("from the front or back of a slot or the table it's never the bell", wrong == "", wrong)
	var wood := bell.get_parent().get_node(^"WoodBin") as Node3D
	elf.global_position = wood.global_position + Vector3(0, 0, 1.0)
	for turn in 8:
		elf.rotation.y = turn * TAU / 8.0
		check("nor at the wood bin, turned %d" % (turn * 45), elf.use_target() != bell)

	# From the back of the post office round the shelf's end, between the bell and the creek.
	var shape := elf.get_node(^"Shape") as CollisionShape3D
	var radius := (shape.shape as CapsuleShape3D).radius
	var post := bell.get_node(^"Body/Shape") as CollisionShape3D
	var x := bell.global_position.x + (post.shape as BoxShape3D).size.x * 0.5 + radius + 0.02
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.collision_mask = 1 | (1 << 7)
	var blocked := ""
	for i in 31:
		var at := Vector3(x, 0.05, bell.global_position.z - 1.2 + i * 0.08)
		query.transform = Transform3D(Basis.IDENTITY, at + shape.position)
		for hit in space.intersect_shape(query, 4):
			blocked = "%s at %s" % [hit.collider, at]
		for creek in get_nodes_in_group(&"creeks"):
			if (creek as Creek).contains(at):
				blocked = "the creek at %s" % at
	check("an elf fits between it and the creek", blocked == "", blocked)

	# Even with a pile to box up on every slot.
	for slots: ItemSlots in get_nodes_in_group(&"item_slots"):
		for i in slots.things().size():
			put_on(slots, i, [load(LAMP) as DeliveryItem])
	elf.global_position = bell.global_position + Vector3(0.4, 0, 1.1)
	elf.rotation.y = 0.0
	check("with a pile to box up on every slot it can still be rung", elf.use_target() == bell, str(elf.use_target()))
	for slots: ItemSlots in get_nodes_in_group(&"item_slots"):
		for box in slots.things():
			box.free()


## The line about the bell with the two stars of a day's side jobs and the longest texts.
func _board_hud(level: Node) -> void:
	var hud := level.find_children("*", "Hud", true, false).front() as Hud
	var touch := level.find_children("*", "TouchControls", true, false).front() as TouchControls
	RunState.day_index = 2
	SideJobs.find(self).set_jobs([SideJob.GUARD, SideJob.RAIDER])
	hud.deliveries.score = 9999
	hud.deliveries.score_changed.emit(9999)
	# Past the pop.
	await wait_seconds(0.5)
	check("the count says to ring the bell", hud.customers_text() == "Ring the bell!"
			and hud.stars_in_all() == 2, "\"%s\", %d stars" % [hud.customers_text(), hud.stars_in_all()])
	var normal := root.size
	for shape: Vector2i in SHAPES:
		root.size = shape
		await wait_frames(3)
		var screen := root.get_visible_rect()
		var rect := hud.customers_rect()
		check("%s: it's on screen" % shape, screen.size.is_equal_approx(Vector2(shape)) and screen.encloses(rect),
				"%s in %s" % [rect, screen])
		var others := {"the money": hud.score_label_rect(), "the clock": hud.dial_rect()}
		for id: StringName in [TouchControls.SKIP, TouchControls.PAUSE]:
			others["the %s button" % id] = Rect2(touch.button_center(id), Vector2.ZERO).grow(touch.skip_radius)
		for label: String in others:
			var other: Rect2 = others[label]
			check("%s: clear of %s" % [shape, label], other.has_area() and not rect.intersects(other),
					"%s, it's at %s" % [rect, other])
	root.size = normal
	RunState.day_index = 0
