extends GameTest
## The copter's horn (CopterHorn, ElfPack, ElfReach.horn_in_reach) and "Freeze the town"
## (Day.freeze).
##
## The honk: only a good horn with a version the copter shows, and only while the day runs.
## From any side of the copter, held for honk_time, half that for two elves. Letting go loses
## it, holding on does nothing more, and then it's out for recharge_time, when an empty-handed
## press says how long. Full arms honk only when it's ready and in front, else they throw. The
## stump and the bell come first. "Everything's ready" honks too.
##
## The freeze, for freeze_time: the clock, patience (also of somebody called meanwhile, and of a
## household only a box on its way held back), nags, the next wave, a respawn, beetles in the
## middle of anything, the raider, and the spawners' waits and warning stand still, then go on.
## Elves walk, customers are served and the bell works. A frozen beetle hurts nobody and can be
## hit, shoved and beaten, and a frozen raider drops its box. The day ending lets it all go.
##
## Bare worlds, made anew for each case: the copter at the origin, the elf in front of it, and
## homes and beetles far off. Times are the nodes' own, shortened here.

const COPTER_SCENE := "res://entities/copter/copter.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const BELL_SCENE := "res://entities/post_office/day_bell.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const MOTH_SCENE := "res://entities/hazards/moth/small_moth.tscn"
const THIEF_SCENE := "res://entities/hazards/thief/thief.tscn"
const LAMP := preload("res://data/items/lamp.tres")
## Never comes (s).
const NEVER := 500.0
## In front of the copter, which is that way (-Z).
const ELF_AT := Vector3(0, 0, 1.2)
const FREEZE := 1.0
const RECHARGE := 2.0
## Where beetles and the raider are.
const FIELD := Vector3(0, 0, 20)

var world: Node3D
var copter: Copter
var horn: CopterHorn
var elf: Elf
var spawner: CustomerSpawner
var deliveries: Deliveries
var day: Day
var honks: Array[StringName] = []
var thrown := 0


func run() -> void:
	# The tree is up from here on, so a new node is ready at once.
	await wait_frames(1)
	await _honk()
	await _from_every_side()
	await _no_horn()
	await _full_arms()
	await _others_first()
	await _clock_and_customers()
	await _overdue()
	await _respawn()
	await _meanwhile()
	await _beetles()
	await _hit_beetles()
	await _raider()
	await _spawners()
	await _day_ends()
	world.free()
	RunState.reset()


## A day with waves at [param times], the copter's horn in [param version] ("": a cowbell).
func _build(version := &"freeze", times: Array = [0.0], sizes: Array = [1]) -> void:
	if is_instance_valid(world):
		world.free()
	RunState.reset()
	RunState.start_new_run(7)
	if version != &"":
		RunState.win_part(&"horn", version)
	honks.clear()
	thrown = 0
	Sfx.reset()
	world = make_world()
	for i in 4:
		add_scene(HOME_SCENE, Vector3(i * 8.0 - 12.0, 0, -20), world)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = 1357
	spawner.auto_start = false
	spawner.patience = 60.0
	spawner.respawn_delay = 0.5
	spawner.wave_times = PackedFloat32Array(times)
	spawner.wave_sizes = PackedInt32Array(sizes)
	world.add_child(spawner)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	day = Day.new()
	day.spawner = spawner
	day.deliveries = deliveries
	day.freeze_time = FREEZE
	world.add_child(day)
	copter = add_scene(COPTER_SCENE, Vector3.ZERO, world) as Copter
	horn = copter.horn()
	horn.recharge_time = RECHARGE
	horn.honked.connect(func(what: StringName) -> void: honks.append(what))
	elf = _add_elf(1, ELF_AT)
	elf.package_thrown.connect(func(_package: Package, _target: Dictionary) -> void: thrown += 1)
	await wait_frames(2)
	day.start_now()
	await wait_frames(3)


func _add_elf(player: int, at: Vector3) -> Elf:
	var made := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	made.player_index = player
	made.position = at
	world.add_child(made)
	return made


## Holds Use for [param seconds], then lets go.
func _hold(seconds: float) -> void:
	elf.touch_use = true
	await wait_seconds(seconds)
	elf.touch_use = false
	await wait_frames(2)


func _pops() -> Array[String]:
	var found: Array[String] = []
	for each: Label3D in horn.find_children("*", "Label3D", true, false):
		found.append(each.text)
	return found


func _give(packed: bool) -> Package:
	var thing := ItemBin.make_item(LAMP, load(PACKAGE_SCENE) as PackedScene, 0.0)
	thing.packed = packed
	world.add_child(thing)
	elf._pick_up(thing)
	return thing


func _serve(customer: Character) -> void:
	customer.serve_by_mailbox((load(PACKAGE_SCENE) as PackedScene).instantiate())


## Whether any mesh under [param under] has [param look] drawn over it (null: anything).
func _has_over(under: Node, look: Material = null) -> bool:
	for mesh: MeshInstance3D in under.find_children("*", "MeshInstance3D", true, false):
		if mesh.material_overlay != null and (look == null or mesh.material_overlay == look):
			return true
	return false


func _honk() -> void:
	await _build()
	var rest := copter.part_model(&"horn").transform
	check("a good horn: Use is for it, and it's outlined", elf.use_target() == horn and horn.can_honk()
			and elf.outline().targets().has(copter.part_model(&"horn")) and elf.outline().shown_count() > 0)
	await wait_seconds(0.3)
	check("it sways while it's ready", not copter.part_model(&"horn").transform.is_equal_approx(rest))
	for i in 2:
		await _hold(horn.honk_time * 0.8)
		check("hold %d, let go early: no honk, and it's lost" % i, honks.is_empty() and horn.progress() == 0.0)
	elf.touch_use = true
	await wait_seconds(horn.honk_time * 0.5)
	check("half way: the ring shows it", horn.hold_ring().visible and absf(horn.progress() - 0.5) < 0.05,
			"%.2f" % horn.progress())
	await wait_seconds(horn.honk_time * 0.5 + 0.05)
	check("held for honk_time it honks, once", honks == ([&"freeze"] as Array[StringName])
			and Sfx.play_count(&"horn_freeze") == 1 and day.is_frozen(), str(honks))
	await wait_seconds(0.9)
	check("holding on does nothing more", honks.size() == 1 and _pops().is_empty() and elf.pack().target() == null)
	check("it hangs, dull, while it recharges", _has_over(copter.part_model(&"horn")))
	elf.touch_use = false
	await wait_frames(2)
	var left := ceili(horn.seconds_left())
	await _hold(0.1)
	check("a press then says the seconds left", left > 0 and _pops() == (["%d s" % left] as Array[String]), str(_pops()))
	check("and honks nothing", honks.size() == 1 and horn.progress() == 0.0)
	elf.touch_use = true
	await wait_seconds(RECHARGE)
	check("nor does holding on until it's ready", horn.can_honk() and honks.size() == 1)
	elf.touch_use = false
	check("the freeze's seconds count for the recharge", FREEZE > 0.5 and not day.is_frozen())
	await wait_seconds(1.0)
	check("it has no colour over it again", not _has_over(copter.part_model(&"horn")))
	var other := _add_elf(2, -ELF_AT)
	await wait_frames(2)
	other.touch_use = true
	await _hold(horn.honk_time * 0.5 + 0.05)
	check("two elves honk it twice as fast", honks.size() == 2)
	check("60 s by default", _default(&"recharge_time") == 60.0
			and _default(&"honk_time") == 0.5)


func _default(what: StringName) -> float:
	var fresh := CopterHorn.new()
	var value: float = fresh.get(what)
	fresh.free()
	return value


## Beside the copter, wherever, facing it or not. Not further off.
func _from_every_side() -> void:
	await _build()
	var half := ((copter.get_node(^"Body/Shape") as CollisionShape3D).shape as BoxShape3D).size * 0.5
	for turn in 2:
		copter.rotation.y = turn * 0.6
		await physics_frame
		for spot: Vector3 in [Vector3(half.x, 0, 0), Vector3(-half.x, 0, 0), Vector3(half.x, 0, half.z),
				Vector3(-half.x, 0, -half.z), Vector3(0, 0, -half.z)]:
			var out := flat(spot).normalized()
			elf.global_position = copter.global_transform * (spot + out * horn.horn_range * 0.95)
			check("turned %d, just beside %s" % [turn, spot], elf.use_target() == horn)
			elf.global_position = copter.global_transform * (spot + out * (horn.horn_range * 1.6))
			check("turned %d, off from %s" % [turn, spot], elf.use_target() == null)


func _no_horn() -> void:
	await _build(&"")
	check("a cowbell: Use isn't for it", copter.has_part(&"horn") and elf.use_target() == null)
	await _hold(horn.honk_time + 0.2)
	check("and holding honks nothing", honks.is_empty() and _pops().is_empty())
	# Won, but still in the air.
	RunState.win_part(&"horn", &"freeze")
	await wait_frames(2)
	check("won but not on yet: nothing", elf.use_target() == null)
	var part := CopterBook.book().part(&"horn")
	copter.slam_on(part, part.version(&"freeze"))
	await wait_frames(2)
	check("from the slam it's ready", horn.can_honk() and elf.use_target() == horn)
	await _hold(horn.honk_time + 0.05)
	check("and honks", honks.size() == 1)
	day.end_day()
	await wait_frames(1)
	check("once the day is over: nothing", elf.use_target() == null and not horn.is_in_use())

	await _build(&"ready")
	await _hold(horn.honk_time + 0.05)
	check("the other horn honks and recharges", honks == ([&"ready"] as Array[StringName])
			and Sfx.play_count(&"horn_ready") == 1 and horn.seconds_left() > 0.0)
	check("and freezes nothing", not day.is_frozen())


func _full_arms() -> void:
	for packed: bool in [true, false]:
		var label := "a box" if packed else "an item"
		await _build()
		elf.can_lob = true
		elf.packs_anywhere = true
		var thing := _give(packed)
		await wait_frames(2)
		check("%s in the arms, ready and in front: Use is for it" % label, elf.use_target() == horn)
		await _hold(horn.honk_time + 1.5)
		check("%s: it honks, and nothing else" % label, honks.size() == 1 and thrown == 0
				and elf.carried_packages() == ([thing] as Array[Package]) and thing.is_sealed() == packed)
		check("%s: recharging, Use isn't for it" % label, not horn.can_honk() and elf.use_target() == null)
		await _hold(0.05)
		check("%s: so a press throws" % label, thrown == 1 and _pops().is_empty())
	await _build()
	_give(true)
	elf.rotation.y = PI
	await wait_frames(2)
	check("with its back to it, full arms: not for it", horn.can_honk() and elf.use_target() == null)
	await _hold(0.05)
	check("and a press throws", thrown == 1 and honks.is_empty())
	check("empty-handed it still is", elf.use_target() == horn)


func _others_first() -> void:
	await _build(&"freeze", [0.0, NEVER], [1, 1])
	var bell := add_scene(BELL_SCENE, ELF_AT + Vector3(0.6, 0, -0.8), world) as DayBell
	await wait_frames(3)
	check("the bell comes first", bell.can_ring() and elf.use_target() == bell, str(elf.use_target()))
	_give(true)
	check("with full arms too", elf.use_target() == bell)
	elf._let_go().free()
	var table := add_scene(TABLE_SCENE, ELF_AT + Vector3(-0.7, 0, -0.9), world) as ItemSlots
	put_on(table, 0, [LAMP])
	check("the stump before both", elf.use_target() == table.thing_at(0))
	_give(true)
	check("and with full arms", elf.use_target() == table.thing_at(0))
	table.free()
	bell.free()
	check("without them it's the horn", elf.use_target() == horn)


## The clock, its last minute, patience, nags and the next wave.
func _clock_and_customers() -> void:
	await _build(&"freeze", [0.0, 2.0], [1, 1])
	var hud := Hud.new()
	hud.day = day
	world.add_child(hud)
	# Bubbles only show in front of a camera.
	var camera := Camera3D.new()
	camera.position = Vector3(0, 8, 20)
	world.add_child(camera)
	camera.make_current()
	var icons := CustomerIcons.new()
	world.add_child(icons)
	await wait_seconds(1.3)
	var customer := spawner.waiting_customers()[0]
	# So it has a bubble.
	customer.wanted_item = LAMP
	day.day_length = day.frantic_time + 100.0
	await wait_frames(2)
	day.day_length = day.frantic_time + day._elapsed + 0.2
	day.freeze(FREEZE)
	var clock := day.time_left()
	var share := spawner.patience_share(customer)
	var nag := customer.nag.time_left()
	check("setup: patience and nags were running", share < 1.0 and share > 0.5 and nag < customer.nag.first_wait)
	await wait_seconds(FREEZE - 0.1)
	check("frozen: the clock stands still", day.is_frozen() and day.time_left() == clock, "%.2f of %.2f" % [day.time_left(), clock])
	check("so it isn't the last minute yet", not spawner.frantic)
	check("so does patience", spawner.patience_share(customer) == share and customer.patience_share == share)
	check("and the nags", customer.nag.time_left() == nag)
	check("and the next wave", spawner.spawned_count == 1)
	check("their bar is ice blue", icons.bubble_for(customer).bar_color() == PatienceColors.ICE)
	check("the HUD's clock says the seconds left", hud.dial_text() == str(ceili(day.freeze_left())), hud.dial_text())
	await wait_seconds(0.5)
	check("then it all goes on", not day.is_frozen() and day.time_left() < clock - 0.2 and spawner.frantic
			and spawner.patience_share(customer) < share and not customer.household.is_frozen
			and customer.nag.time_left() < nag)
	check("the bar and the clock are as they were", hud.dial_text() == ""
			and icons.bubble_for(customer).bar_color() != PatienceColors.ICE)
	check("but no jump ahead", spawner.spawned_count == 1 and day.time_left() > clock - 0.6)
	await wait_seconds(0.5)
	check("and the wave comes that much later", spawner.spawned_count == 2)


## Time up, held back only by a box an elf has for them.
func _overdue() -> void:
	await _build()
	var customer := spawner.waiting_customers()[0]
	customer.wanted_item = LAMP
	await until(func() -> bool: return customer.household.is_landed(), 3.0)
	elf.global_position = customer.global_position + Vector3(0, 0, 1.5)
	_give(true)
	customer.household.waited = customer.household.patience
	await wait_seconds(0.2)
	check("setup: only the box keeps them", customer.wants_package() and customer.household.is_over())
	day.freeze(FREEZE)
	elf.global_position = ELF_AT
	await wait_seconds(FREEZE - 0.1)
	check("frozen: they don't go home", is_instance_valid(customer) and customer.wants_package() and not customer.is_going_home() and spawner.missed == 0)
	await wait_seconds(0.3)
	check("they do after", spawner.missed == 1)


func _respawn() -> void:
	await _build(&"freeze", [], [])
	spawner.waiting_count = 1
	await wait_frames(3)
	for customer in spawner.waiting_customers():
		_serve(customer)
	await until(func() -> bool: return spawner.waiting_customers().is_empty() and spawner.pending_count() == 1, 1.0)
	var out := spawner.spawned_count
	day.freeze(FREEZE)
	await wait_seconds(FREEZE - 0.05)
	check("frozen: nobody new comes", spawner.respawn_delay < FREEZE - 0.1 and spawner.spawned_count == out)
	await wait_seconds(spawner.respawn_delay + 0.2)
	check("they do after", spawner.spawned_count == out + 1)


## An elf walks, serves and calls a wave.
func _meanwhile() -> void:
	await _build(&"freeze", [0.0, NEVER], [1, 2])
	var bell := add_scene(BELL_SCENE, Vector3(6, 0, 0), world) as DayBell
	await wait_seconds(1.2)
	day.freeze(NEVER)
	elf.rotation.y = PI
	elf.touch_move = Vector2.DOWN
	await wait_seconds(0.5)
	elf.touch_move = Vector2.ZERO
	check("an elf walks on", elf.global_position.z > ELF_AT.z + 0.8, "%.2f" % elf.global_position.z)
	var customer := spawner.waiting_customers()[0]
	customer.wanted_item = LAMP
	elf.global_position = customer.global_position + Vector3(0, 0, 1.3)
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0
	_give(true)
	await wait_frames(2)
	elf.touch_grab = true
	await wait_frames(3)
	elf.touch_grab = false
	await wait_seconds(0.5)
	check("a customer is served", customer.has_package and not elf.is_carrying() and day.served == 1, "%d" % day.served)
	elf.global_position = bell.global_position + Vector3(0, 0, 1)
	await _hold(bell.ring_time + 0.1)
	check("the bell calls the next", spawner.spawned_count == 3)
	await wait_seconds(1.5)
	check("whose patience stands still too", spawner.waiting_customers().size() == 2
			and spawner.waiting_customers().all(func(each: Character) -> bool:
			return not each.is_coming_out() and spawner.patience_share(each) == 1.0))
	for each in spawner.waiting_customers():
		_serve(each)
	await wait_frames(3)
	check("setup: still frozen", day.is_frozen() and bell.job() == DayBell.Job.END)
	await _hold(bell.ring_time + 0.1)
	check("and the bell ends the day, and with it the freeze", day.state == Day.State.OVER and not day.is_frozen())


func _add_pest(at: Vector3, route: Array = [], scene := PEST_SCENE) -> Pest:
	var pest := (load(scene) as PackedScene).instantiate() as Pest
	pest.position = at
	world.add_child(pest)
	pest.start(PackedVector3Array(route if route else [at]), PackedVector3Array(), true)
	return pest


## One walking, one going for an elf, winding up and lunging at it, and one in the middle of a
## hop. And one that comes meanwhile.
func _beetles() -> void:
	await _build()
	var walker := _add_pest(FIELD + Vector3(15, 0, 0), [FIELD + Vector3(15, 0, 0), FIELD + Vector3(25, 0, 0)])
	var moth := _add_pest(FIELD + Vector3(0, 0, 20), [], MOTH_SCENE)
	var wing := moth.find_child("WingLeft", true, false) as Node3D
	await wait_seconds(0.4)
	day.freeze(FREEZE)
	await wait_frames(2)
	var at := walker.global_position
	var flap := wing.rotation.z
	var late := _add_pest(FIELD + Vector3(-15, 0, 0), [FIELD + Vector3(-15, 0, 0), FIELD + Vector3(-25, 0, 0)])
	await wait_frames(2)
	var late_at := late.global_position
	walker.add_push(Vector3(5, 0, 0))
	await wait_seconds(FREEZE * 0.7)
	check("a walking beetle stands still", walker.is_frozen() and walker.global_position == at)
	check("so does one that came meanwhile", late.is_frozen() and late.global_position == late_at)
	check("nor does a moth's wing move", wing.rotation.z == flap)
	check("they shake, as it's nearly over", day.freeze_left() < walker.thaw_time
			and walker._visual.position.x != 0.0 and absf(walker._visual.position.x) <= walker.thaw_shake)
	check("it's ice blue", walker._body_meshes[0].material_overlay != null
			and Color(walker._tint.albedo_color, 1.0).is_equal_approx(Color(walker.ice_color, 1.0)))
	await wait_seconds(0.8)
	check("the wings go on after", wing.rotation.z != flap)
	check("and nothing shakes", walker._visual.position.x == 0.0)
	check("they walk on after, in their own colours", not walker.is_frozen() and walker.global_position.distance_to(at) > 0.3
			and late.global_position.distance_to(late_at) > 0.3 and walker._body_meshes[0].material_overlay == null)

	for state: Pest.State in [Pest.State.ALERTED, Pest.State.CHASING, Pest.State.WINDING_UP, Pest.State.LUNGING]:
		var name: String = Pest.State.find_key(state)
		await _build()
		elf.global_position = FIELD
		var away := 3.0 if state < Pest.State.WINDING_UP else 1.9
		var pest := _add_pest(FIELD + Vector3(0, 0, -away))
		check("setup: %s" % name, await until(func() -> bool: return pest.state() == state, 4.0))
		await wait_frames(3)
		if state == Pest.State.LUNGING:
			# Where it would be hit on the very next frame.
			elf.global_position = pest.global_position + Vector3(0, 0, pest.hit_range * 0.5)
			elf.velocity = Vector3.ZERO
		day.freeze(FREEZE)
		var before := [pest.state(), pest._state_time, pest._dash_left, pest.global_position]
		await wait_seconds(FREEZE - 0.1)
		check("%s: stands still in the middle of it" % name, [pest.state(), pest._state_time, pest._dash_left,
				pest.global_position] == before, str(before))
		check("%s: and hurts nobody" % name, elf.hearts().count() == elf.hearts().max_hearts)
		check("%s: then goes on, and hurts the elf" % name, await until(func() -> bool:
				return elf.hearts().count() < elf.hearts().max_hearts, 4.0))


func _hit_beetles() -> void:
	await _build()
	elf.global_position = FIELD
	elf.rotation.y = 0.0
	var pest := _add_pest(FIELD + Vector3(0, 0, -1.6))
	pest.max_health = 2
	await wait_frames(2)
	day.freeze(NEVER)
	var at := pest.global_position
	await _hold(0.05)
	check("frozen: a whack counts", pest.health() == 1, "%d" % pest.health())
	await wait_seconds(pest.stagger_time + 0.5)
	var shoved := pest.global_position.distance_to(at)
	check("it's shoved", absf(shoved - pest.stagger_distance) < 0.01, "%.3f m" % shoved)
	at = pest.global_position
	await wait_seconds(1.0)
	check("and stays there", pest.global_position == at and pest.state() == Pest.State.STAGGERED)
	check("flashed, and ice blue again", pest._flash_left == 0.0 and pest._squash_left == 0.0
			and Color(pest._tint.albedo_color, 1.0).is_equal_approx(Color(pest.ice_color, 1.0)))
	day._set_freeze(0.05)
	check("then it comes round and goes for the elf", await until(func() -> bool: return pest.target() == elf,
			pest.stagger_time + 0.3))
	day.freeze(NEVER)
	var beaten: Array[bool] = []
	pest.knocked_down.connect(func(_at: Vector3, by_throw: bool) -> void: beaten.append(by_throw))
	pest.take_hit(Vector3.FORWARD, true)
	check("a throw beats it, and it's reported", beaten == ([true] as Array[bool]) and pest.state() == Pest.State.DOWN)
	await wait_seconds(pest.fall_time + Pest.BURST_DELAY + 0.1)
	check("it falls and bursts as ever", not is_instance_valid(pest) and day.is_frozen())


func _raider() -> void:
	await _build()
	var counter := add_scene(COUNTER_SCENE, FIELD + Vector3(-2, 0, 0), world) as PackageCounter
	var box := ItemBin.make_item(LAMP, load(PACKAGE_SCENE) as PackedScene, 0.0)
	box.packed = true
	counter.add_package(box)
	var thief := (load(THIEF_SCENE) as PackedScene).instantiate() as Thief
	world.add_child(thief)
	thief.start(FIELD + Vector3(9, 0, 3), FIELD + Vector3(1, 0, 3), Rect2(-20, 10, 40, 20))
	for state: Thief.State in [Thief.State.ENTERING, Thief.State.TAKING, Thief.State.FLEEING]:
		var name: String = Thief.State.find_key(state)
		check("setup: the raider is %s" % name, await until(func() -> bool: return thief.state() == state, 8.0))
		await wait_frames(6)
		day.freeze(FREEZE)
		var before := [thief.global_position, thief._rummaged, thief.state()]
		await wait_seconds(maxf(FREEZE, thief.grab_time) - 0.1)
		check("%s: it stands still" % name, [thief.global_position, thief._rummaged, thief.state()] == before)
		check("%s: shaking, as it's nearly over" % name, thief._visual.position.x != 0.0)
		await wait_seconds(0.3)
		check("%s: then no more" % name, thief._visual.position.x == 0.0)
		check("%s: and goes on" % name, [thief.global_position, thief._rummaged, thief.state()] != before)
	check("setup: it has the box", thief.carried_package() == box)
	day.freeze(NEVER)
	await wait_frames(1)
	check("it's ice blue, the box isn't", _has_over(thief.get_node(^"Visual/Body"), thief._ice) and not _has_over(box, thief._ice))
	check("it can be knocked over", thief.take_hit(Vector3.FORWARD))
	await wait_seconds(1.0)
	check("it falls and drops the box", thief.state() == Thief.State.DOWN and box.loose_time() > 0.0
			and absf(thief._visual.basis.y.y) < 0.05)
	var at := thief.global_position
	await wait_seconds(thief.down_time)
	check("and lies there as long as the freeze", thief.state() == Thief.State.DOWN and thief.global_position == at)
	day._set_freeze(0.0)
	await wait_seconds(thief.down_time + 0.2)
	check("then runs off, no longer blue", thief.global_position != at and not _has_over(thief, thief._ice))


## The raider's wait and warning, and the next beetle.
func _spawners() -> void:
	await _build()
	var counter := add_scene(COUNTER_SCENE, FIELD, world) as PackageCounter
	var box := ItemBin.make_item(LAMP, load(PACKAGE_SCENE) as PackedScene, 0.0)
	box.packed = true
	counter.add_package(box)
	var raiders := ThiefSpawner.new()
	raiders.first_delay = 0.5
	raiders.warn_time = 0.5
	raiders.steal_area = Rect2(-20, 10, 40, 20)
	day.thief_spawner = raiders
	world.add_child(raiders)
	var beetles := PestSpawner.new()
	beetles.spawn_interval = 0.5
	beetles.max_by_day = PackedInt32Array([1])
	beetles.routes = [PackedVector3Array([FIELD + Vector3(20, 0, 0)])]
	day.pest_spawner = beetles
	world.add_child(beetles)
	beetles.start_day()
	beetles.pests()[0].free()
	await wait_seconds(0.2)
	day.freeze(FREEZE)
	await wait_seconds(FREEZE - 0.1)
	check("frozen: the raider isn't due", raiders.current_warning() == null and raiders.time_until_due() > 0.2)
	check("nor the next beetle", beetles.pests().is_empty() and beetles.time_until_due() > 0.2)
	check("after, he's warned of", await until(func() -> bool: return raiders.current_warning() != null, 0.6))
	check("and a beetle comes", await until(func() -> bool: return beetles.pests().size() == 1, 0.3))
	await wait_seconds(0.1)
	day.freeze(FREEZE)
	await wait_seconds(FREEZE - 0.1)
	check("frozen in the warning: he waits", raiders.current_warning() != null and raiders.current_thief() == null)
	check("and comes after", await until(func() -> bool: return raiders.current_thief() != null, 0.7))


func _day_ends() -> void:
	await _build()
	var beetles := PestSpawner.new()
	beetles.max_by_day = PackedInt32Array([1])
	beetles.routes = [PackedVector3Array([FIELD])]
	beetles.edges = PackedVector3Array([FIELD + Vector3(10, 0, 0)])
	day.pest_spawner = beetles
	world.add_child(beetles)
	beetles.start_day()
	await _hold(horn.honk_time + 0.05)
	var pest := beetles.pests()[0]
	check("setup: a honk froze it all", day.is_frozen() and pest.is_frozen() and spawner.frozen and beetles.frozen)
	day.end_day()
	check("the day ends: all of it is let go", not day.is_frozen() and not pest.is_frozen() and not spawner.frozen
			and not beetles.frozen and not spawner.waiting_customers()[0].household.is_frozen)
	await wait_seconds(0.5)
	check("and the beetle walks off", pest.state() == Pest.State.LEAVING
			and pest.global_position.distance_to(FIELD) > 0.5)
	day.freeze(FREEZE)
	check("nothing freezes after the day", not day.is_frozen())
	await _build()
	check("the next day starts with no freeze, and the horn ready", not day.is_frozen() and horn.can_honk())
	day.end_day()
	await wait_frames(2)
	horn._left = 30.0
	horn.day_on = true
	check("it's ready whenever a day starts", horn.can_honk())
