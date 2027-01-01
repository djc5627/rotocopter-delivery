extends GameTest
## The moment a won part goes on (PartShow, Copter.rattle() / knock_off() / slam_on(),
## CameraRig.nudge()), run by the real PartCrates. Each box rattles the old part, harder the
## fuller the crate. The part flies out of the bursting crate and ends exactly where the copter
## then has it, the junk one is knocked off just before, and part_won comes at the slam with
## the part already on. The camera is nudged and then exactly back. The ring reaches players
## and waiting customers when it's as far as they are: they hop, and go on with what they were
## doing. Whatever is freed halfway, nothing leaks. Builds its own worlds.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const COPTER := "res://entities/copter/copter.tscn"
const CAMERA := "res://camera/camera_rig.tscn"
const ELF := "res://entities/elf/elf.tscn"
const PACKAGE := "res://entities/package/package.tscn"
const COPTER_AT := Vector3(-11.45, 0, -4)
const COPTER_TURN := 4.0
const COPTER_SIZE := 1.35

var world: Node3D
var spawner: CustomerSpawner
var copter: Copter
var part_crates: PartCrates
var rig: CameraRig
## One the ring reaches soon and one far off, with a box in its arms.
var near: Elf
var far: Elf
## Each part_won: [show_elapsed(), what the copter shows then].
var won: Array[Array] = []


func run() -> void:
	Package.seal_fragile = false
	# Nothing is in the tree yet before the first frame.
	await wait_frames(1)
	await _rattling()
	await _the_show()
	await _sounds()
	await _ring()
	await _nudges()
	await _knocked_out()
	await _part_missing()
	await _freed_halfway()
	await _nothing_random()
	RunState.reset()


func _rattling() -> void:
	await _start()
	var id := part_crates.offer().id
	var crate := part_crates.crates()[0]
	var junk := copter.part_model(id)
	var rest := junk.transform
	var moved: Array[float] = []
	for i in crate.count - 1:
		crate.take(_box(crate.item))
		await wait_frames(2)
		check("box %d: the junk part waits for it to land" % (i + 1), junk.transform == rest)
		var most := 0.0
		for frame in ceili((crate.box_hop_time + copter.rattle_time) * FPS) + 3:
			await process_frame
			most = maxf(most, (junk.transform.basis.y - rest.basis.y).length())
		moved.append(most)
		check("box %d: still again, exactly as it was" % (i + 1), junk.transform == rest and copter.part_model(id) == junk)
	var at := junk.global_transform
	copter.rattle(id, 1.0)
	await wait_seconds(copter.rattle_time * 0.2)
	check("setup: it's rattling", not junk.global_transform.is_equal_approx(at))
	copter.knock_off(id, world)
	await wait_seconds(0.1)
	check("knocked off in a rattle: it's left as it sat", junk.global_transform.is_equal_approx(at))
	check("each box rattles it, harder and harder", moved[0] > 0.02 and moved[1] > moved[0] * 1.2, str(moved))


func _the_show() -> void:
	await _start()
	var part := part_crates.offer()
	var crate := part_crates.crates()[0]
	var version := crate.version
	var model := crate.part_model()
	var junk := copter.part_model(part.id)
	var look := rig.look_point()
	var distance := rig.view_distance()
	var camera_at := rig.camera.global_transform
	var seen := rig.camera.unproject_position(look)
	_fill(crate)
	var show := part_crates.get_node("PartShow") as PartShow
	await _until_show(crate.box_hop_time * 0.5)
	check("the part stays in the crate while the box hops in", model.get_parent() != show and show.flying_part() == null)
	await _until_show(crate.box_hop_time)
	check("then it's out of the burst crate", show.flying_part() == model and world.has_node("CrateBits"))
	await _until_show(show.hang_time)
	check("it hangs over its place, glowing", model.global_position.y > copter.fit_at(part.id).origin.y + 1.0
			and flat(model.global_position - copter.fit_at(part.id).origin).length() < 0.1 and _glows(model),
			str(model.global_position))
	var knocked := part_crates.slam_time - show.knock_before
	await _until_show(knocked - 0.05)
	check("the junk part is still on", copter.part_model(part.id) == junk and copter.shown_level(part.id) == RunState.PART_SCRAP)
	await _until_show(knocked)
	check("then it's knocked off, with no cut-out in its place", show.junk() == junk and not copter.has_part(part.id)
			and not (copter.spot(part.id).get_node("CutOut") as Node3D).visible)
	check("the picture hasn't moved yet", _is_still() and rig.camera.unproject_position(look) == seen)
	var last := show.part_at(part_crates.slam_time)
	await until(func() -> bool: return part_crates.show_elapsed() >= part_crates.slam_time, 2.0)
	check("part_won at the slam, the part already on", won.size() == 1
			and absf(won[0][0] - part_crates.slam_time) < 0.03 and won[0][1] == version.id, str(won))
	var most := 0.0
	for frame in roundi(rig.nudge_time * FPS) - 2:
		await process_frame
		most = maxf(most, rig.camera.unproject_position(look).distance_to(seen))
	check("the picture is nudged, no farther than told", most > show.nudge * 0.5 and most <= show.nudge + 0.01, "%.2f px" % most)
	check("the nudge isn't the rig's own doing", rig.look_point() == look and rig.view_distance() == distance)
	await wait_frames(5)
	check("the picture is exactly back", _is_still() and rig.camera.global_transform == camera_at
			and rig.camera.unproject_position(look) == seen)
	await wait_seconds(copter.slam_spin_time)
	var on := copter.part_model(part.id)
	check("the version is on, for good", copter.shown_version(part.id) == version.id and on != null
			and on.global_transform.is_equal_approx(copter.fit_at(part.id)))
	check("the flight ended exactly there", last.origin.distance_to(on.global_position) < 0.001
			and last.basis.is_equal_approx(on.global_basis), "%s, %s" % [last, on.global_transform])
	check("the copter is back on the ground", (copter.get_node("Frame") as Node3D).transform
			== Transform3D(Basis.from_scale(Vector3.ONE * COPTER_SIZE), Vector3.ZERO))
	check("the junk part and the flown one are gone", not is_instance_valid(junk) and not is_instance_valid(model))
	await wait_seconds(3.0)
	check("the show takes itself away, and part_won came once", not part_crates.has_node("PartShow") and won.size() == 1)


## One for each box as it lands, but the last one's is the burst; then the slam.
func _sounds() -> void:
	await _start()
	var crate := part_crates.crates()[0]
	Sfx.reset()
	for i in crate.count - 1:
		crate.take(_box(crate.item))
		await wait_seconds(crate.box_hop_time * 0.5)
		check("box %d: silent until it lands" % (i + 1), Sfx.play_count(&"crate_box_in") == i,
				"%d plays" % Sfx.play_count(&"crate_box_in"))
		await wait_seconds(crate.box_hop_time)
		check("box %d: one sound as it does" % (i + 1), Sfx.play_count(&"crate_box_in") == i + 1,
				"%d plays" % Sfx.play_count(&"crate_box_in"))
	crate.take(_box(crate.item))
	await _until_show(crate.box_hop_time)
	check("the last box: the burst instead", crate.count > 1 and Sfx.play_count(&"crate_burst") == 1
			and Sfx.play_count(&"crate_box_in") == crate.count - 1, "%d box sounds" % Sfx.play_count(&"crate_box_in"))
	await _until_show(part_crates.slam_time - 0.05)
	check("no slam before it's on", Sfx.play_count(&"copter_part_slam") == 0)
	await _until_show(part_crates.slam_time)
	check("the slam as it goes on", Sfx.play_count(&"copter_part_slam") == 1)


func _ring() -> void:
	await _start()
	var customer := spawner.waiting_customers()[0]
	var visual := customer.get_node("Visual") as Node3D
	var box := _box(load("res://data/items/firewood.tres"), far.global_position + Vector3(0, 0, -0.6))
	far._pick_up(box)
	await wait_frames(20)
	var rests := {near: near.visual().position, far: far.visual().position}
	var nag_left := customer.nag.time_left()
	var highest := visual.position.y
	for frame in 30:
		await physics_frame
		highest = maxf(highest, visual.position.y)
	check("setup: the customer stands and doesn't nag", highest < 0.1 and customer.wants_package() and nag_left > 6.0,
			"%.2f m, nag in %.2f s" % [highest, nag_left])
	nag_left = customer.nag.time_left()
	_fill(part_crates.crates()[0])
	var began := Engine.get_physics_frames()
	var show := part_crates.get_node("PartShow") as PartShow
	var speed := show.ring_speed
	var title := part_crates.won_version().title
	var hopped := {}
	var went := far.global_position
	while is_instance_valid(show) and part_crates.show_elapsed() < 10.0:
		await physics_frame
		await process_frame
		var out := (part_crates.show_elapsed() - part_crates.slam_time) * speed
		for elf: Elf in rests:
			if not hopped.has(elf) and elf.visual().position.y > rests[elf].y + 0.02:
				hopped[elf] = out
				check("it glows, with the title over it", _glows(elf.visual()) and _has_title(elf, title))
		if not hopped.has(customer) and visual.position.y > 0.12:
			hopped[customer] = out
	for who: Node3D in [near, far, customer]:
		var away := flat(who.global_position - copter.global_position).length()
		check("the ring reaches %s when it's that far" % who.name, hopped.has(who) and hopped[who] > away - 0.2
				and hopped[who] < away + 1.5, "%s m, ring at %s" % [away, hopped.get(who)])
	check("setup: they're far apart", hopped.get(far, 0.0) > hopped.get(near, 0.0) + 5.0)
	check("they're as they were", rests.keys().all(func(elf: Elf) -> bool:
			return elf.visual().position == rests[elf] and not _glows(elf.visual())))
	check("its box is still in its arms, and it hasn't moved", far.carried_package() == box and far.global_position.is_equal_approx(went))
	var gone := float(Engine.get_physics_frames() - began) / FPS
	check("the next nag comes when it would have", absf(nag_left - gone - customer.nag.time_left()) < 0.1,
			"%.2f s left, %.2f s ago %.2f" % [customer.nag.time_left(), gone, nag_left])


## Many at once are no stronger than one.
func _nudges() -> void:
	var look := rig.look_point()
	var seen := rig.camera.unproject_position(look)
	var most := 0.0
	for i in 60:
		rig.nudge(8.0)
		await process_frame
		most = maxf(most, rig.camera.unproject_position(look).distance_to(seen))
	check("nudges don't add up", most > 4.0 and most <= 8.01, "%.2f px" % most)
	rig.nudge(1.0)
	await wait_seconds(rig.nudge_time + 0.1)
	check("and it's exactly back", _is_still() and rig.camera.unproject_position(look) == seen)


func _knocked_out() -> void:
	near.cheer()
	await wait_frames(6)
	check("setup: it cheers", _glows(near.visual()))
	near.hearts().hit(near.hearts().max_hearts, Vector3.FORWARD)
	await wait_frames(2)
	check("knocked out in a cheer: it's over", near.hearts().is_knocked_out() and not _glows(near.visual()))
	near.cheer()
	await wait_frames(3)
	check("knocked out: no cheer", not _glows(near.visual()))


## As with no run going.
func _part_missing() -> void:
	await _start(RunState.PART_NONE)
	var part := part_crates.offer()
	var crate := part_crates.crates()[1]
	var version := crate.version.id
	check("setup: no part there", not copter.has_part(part.id))
	_fill(crate)
	await _until_show(part_crates.slam_time - 0.05)
	check("nothing to knock off", (part_crates.get_node("PartShow") as PartShow).junk() == null)
	await _until_show(part_crates.slam_time)
	check("the version goes on all the same", copter.shown_version(part.id) == version and won.size() == 1)


func _freed_halfway() -> void:
	world.free()
	await wait_frames(2)
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	# With the part in the air, as the junk one goes, and as the near elf cheers.
	var times := {"copter": [0.45, 1.25, 1.8], "crate": [0.45], "elf": [1.8], "world": [0.45, 1.25, 1.8]}
	for gone: String in times:
		for time: float in times[gone]:
			await _start()
			var crate := part_crates.crates()[0]
			_fill(crate)
			await _until_show(time)
			match gone:
				"copter": copter.free()
				"crate":
					if is_instance_valid(crate):
						crate.free()
				"elf": near.free()
				"world": world.free()
			await wait_seconds(0.4)
			if gone == "copter":
				check("copter freed at %.2f s: the show goes with it, part_won still comes" % time,
						not part_crates.has_node("PartShow"))
				await _until_show(part_crates.slam_time)
				check("copter freed at %.2f s: part_won comes once" % time, won.size() == 1)
			if is_instance_valid(world):
				world.free()
			await wait_frames(2)
			var left := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
			check("%s freed at %.2f s: nothing left behind" % [gone, time], left == orphans, "%d, was %d" % [left, orphans])


## The show by itself, with nothing about that rolls: the next roll is the one it would have been.
func _nothing_random() -> void:
	world = make_world()
	copter = _make_copter(RunState.PART_SCRAP)
	await wait_frames(3)
	var part := CopterBook.book().part(&"propeller")
	seed(77)
	var next := randi()
	seed(77)
	var show := PartShow.new()
	show.setup(copter, part.id, part.versions[0], 0.5)
	world.add_child(show)
	var model := part.versions[0].model.instantiate() as Node3D
	world.add_child(model)
	copter.rattle(part.id, 1.0)
	show.take(model, 0.1)
	for i in 60:
		show.play(0.1 + i / 60.0)
		if i == 24:
			copter.slam_on(part, part.versions[0])
		await physics_frame
	check("setup: it was played", copter.shown_version(part.id) == part.versions[0].id)
	check("nothing about it is random", randi() == next)
	world.free()


## A fresh world with the copter as the board will have it, two waiting customers, two elves,
## the camera, and both crates just landed.
func _start(level := RunState.PART_SCRAP) -> void:
	if is_instance_valid(world):
		world.free()
	won.clear()
	RunState.start_new_run(4321)
	if level == RunState.PART_NONE:
		RunState.parts.clear()
	world = make_world()
	for i in 3:
		add_scene(HOME_SCENE, Vector3(i * 6.0 - 4.0, 0, 0), world)
	copter = _make_copter(level)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = 4321
	spawner.auto_start = false
	spawner.wave_times = PackedFloat32Array([0.0, 60.0])
	spawner.wave_sizes = PackedInt32Array([1, 1])
	world.add_child(spawner)
	part_crates = PartCrates.new()
	part_crates.part_won.connect(func(part: CopterPart, _version: PartVersion) -> void:
		won.append([part_crates.show_elapsed(), copter.shown_version(part.id) if is_instance_valid(copter) else &""]))
	world.add_child(part_crates)
	near = add_scene(ELF, COPTER_AT + Vector3(0.5, 0, 4), world) as Elf
	far = add_scene(ELF, COPTER_AT + Vector3(18, 0, 7), world) as Elf
	far.player_index = 2
	rig = add_scene(CAMERA, Vector3.ZERO, world) as CameraRig
	rig.mode = CameraRig.Mode.WHOLE_BOARD
	spawner.start()
	await wait_frames(4)
	spawner.call_wave()
	await until(func() -> bool: return part_crates.crates().size() == 2, 2.0)
	for crate in part_crates.crates():
		crate.drop_time = 0.1
	await until(func() -> bool: return part_crates.crates().all(func(crate: PartCrate) -> bool: return crate.is_open()), 3.0)
	# Everyone is out of their door.
	await wait_seconds(1.0)


func _make_copter(level: int) -> Copter:
	for part in CopterBook.book().parts:
		if level != RunState.PART_NONE:
			RunState.parts[part.id] = level
	var made := (load(COPTER) as PackedScene).instantiate() as Copter
	made.size = COPTER_SIZE
	made.position = COPTER_AT
	made.rotation_degrees.y = COPTER_TURN
	world.add_child(made)
	return made


func _fill(crate: PartCrate) -> void:
	while crate.is_open():
		crate.take(_box(crate.item))


## A sealed box that never ages, far from the crates unless told.
func _box(item: DeliveryItem, at := Vector3(20, 0, 20)) -> Package:
	var box := (load(PACKAGE) as PackedScene).instantiate() as Package
	box.lifetime = 0.0
	box.item = item
	box.packed = true
	box.position = at + Vector3.UP * (box.body_size().y * 0.5 + 0.02)
	world.add_child(box)
	box.release()
	return box


func _until_show(time: float) -> void:
	await until(func() -> bool: return part_crates.show_elapsed() >= time, 10.0)
	await wait_frames(1)


func _is_still() -> bool:
	return rig.camera.h_offset == 0.0 and rig.camera.v_offset == 0.0


## Whether something see-through is drawn over any of [param model]'s meshes.
func _glows(model: Node3D) -> bool:
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var over := node.material_overlay as StandardMaterial3D
		if node.mesh and over and over.albedo_color.a > 0.05:
			return true
	return false


func _has_title(elf: Elf, title: String) -> bool:
	return elf.find_children("*", "Label3D", false, false).any(func(label: Label3D) -> bool: return label.text.contains(title))
