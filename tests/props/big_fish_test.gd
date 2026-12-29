extends GameTest
## The big fish (BigFish), a side job: on its own day its shadow circles the pond, nose
## first, once in round_time, and bites the net as it passes (bite_range) if an empty-handed
## elf is in reach of the spot, but not a net on the jetty, nor with nobody or only a
## carrying elf there. Then each "!" has to be pressed while it's up: big_presses of them
## land it, for catch_count fishbowls on the bank and the star. A press too soon, one missed,
## and the elf walking off or being knocked out all lose it, and it's back away_time later.
## The fish already in the net stay either way. Holding Use as it bites is no press at it, and
## hauling goes on by itself once it's gone. On any other day, and once it's landed,
## there's no shadow.
##
## A bare world with the real spot, an elf 1 m from it and a SideJobs, then the board, for
## how the circle fits its pond. Ordinary fish only come while the elf hauls, one every BITE
## seconds.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const SPOT_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"
const BITE := 0.5
const FRAME := 1.0 / FPS

var world: Node3D
var elf: Elf
var spot: FishingSpot
var fish: BigFish
var side_jobs: SideJobs
var stars: Array[StringName] = []


func run() -> void:
	world = make_world()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	spot = add_scene(SPOT_SCENE, Vector3(0, 0, -1), world) as FishingSpot
	side_jobs = SideJobs.new()
	world.add_child(side_jobs)
	side_jobs.star_won.connect(func(id: StringName, _at: Vector3) -> void: stars.append(id))
	await wait_frames(3)
	fish = spot.big_fish()

	await _test_other_day()
	side_jobs.set_jobs([SideJob.BIG_FISH])
	await _test_circles()
	await _test_only_with_hands()
	await _test_catch("before the big one")
	await _test_bites_as_it_passes()
	await _test_gets_away("a press too soon", _press_too_soon)
	# Once is enough at its full length: the test is quicker.
	fish.away_time = 2.0
	await _test_gets_away("a missed \"!\"", _miss)
	await _test_gets_away("walking off", _walk_off)
	await _test_gets_away("being knocked out", _knocked_out)
	await _test_held_through()
	await _test_lands()
	await _test_catch("after the big one")
	world.free()

	await _test_board()
	RunState.forced_jobs = []
	RunState.reset()


## A day without the job: nothing there, and a net out for a whole round gets no bite.
func _test_other_day() -> void:
	await _reset()
	side_jobs.set_jobs([SideJob.GUARD, SideJob.RAIDER])
	check("another day: no shadow, and it costs nothing", _is_nothing_there())
	await _throw_in()
	var bitten := await until(func() -> bool: return spot.state() != FishingSpot.State.OUT, fish.round_time)
	check("another day: no big bite in a whole round", not bitten, "state %d" % spot.state())


## With the net on the jetty: once round in round_time, nose first, past its place without a bite.
func _test_circles() -> void:
	await _reset()
	check("on its day the shadow is there", fish.is_visible_in_tree() and fish.shadow() != null
			and fish.shadow().is_visible_in_tree() and fish.state() == BigFish.State.CIRCLING)
	check("it's longer than an elf", fish.fish_length > 1.2, "%.2f m" % fish.fish_length)
	_send(0.0)
	var start := fish.swims_at()
	var worst_nose := 1.0
	var nearest := INF
	var half := Vector3.ZERO
	var bit := false
	var frames := roundi(fish.round_time * FPS)
	for i in frames:
		var before := fish.swims_at()
		await physics_frame
		var moved := flat(fish.swims_at() - before)
		if moved.length() > 0.0001:
			worst_nose = minf(worst_nose, moved.normalized().dot(-fish.shadow().global_basis.z))
		nearest = minf(nearest, _net_distance())
		bit = bit or fish.state() != BigFish.State.CIRCLING
		if i == frames / 2:
			half = fish.swims_at()
	check("it swims nose first", worst_nose > 0.99, "%.3f at worst" % worst_nose)
	check("once round takes round_time", flat(fish.swims_at() - start).length() < 0.05
			and flat(half - start).length() > fish.circle_radius * 1.9,
			"%.2f m off, half way %.2f m" % [flat(fish.swims_at() - start).length(), flat(half - start).length()])
	check("with the net on the jetty it passes its place and doesn't bite", nearest < fish.bite_range and not bit,
			"%.2f m at nearest" % nearest)


## Right by the net: not with nobody there, nor with only an elf who has its arms full.
func _test_only_with_hands() -> void:
	for who: String in ["nobody", "only a carrying elf"]:
		await _reset()
		_send(0.0)
		await _throw_in()
		if who == "nobody":
			elf.global_position = spot.global_position + Vector3(0, 0, spot.reach + 0.2)
		else:
			elf.take_new_item(load("res://data/items/log.tres") as DeliveryItem, Vector3(9, 0, 9))
		await wait_frames(2)
		_send(PI)
		await wait_seconds(0.5)
		check("with %s there it doesn't bite" % who, spot.state() == FishingSpot.State.OUT
				and _net_distance() < fish.bite_range and fish.state() == BigFish.State.CIRCLING,
				"state %d, %.2f m" % [spot.state(), _net_distance()])
		if elf.is_carrying():
			elf.carried_package().free()
		elf.global_position = Vector3.ZERO
		await wait_frames(3)
		check("%s, then one with free hands: it does" % who, spot.state() == FishingSpot.State.BIG_BITE,
				"state %d" % spot.state())


## An ordinary catch, with the big one far away or gone.
func _test_catch(label: String) -> void:
	await _reset()
	if fish.state() != BigFish.State.ASLEEP:
		_send(0.0)
	await _throw_in(1)
	var model := spot.net().get_node(^"Model") as Node3D
	check("%s: an ordinary fish, the net in its place" % label, spot.count() == 1 and flat(model.position).is_zero_approx())
	Input.action_press(&"p1_grab")
	await wait_frames(2)
	Input.action_release(&"p1_grab")
	await wait_frames(1)
	check("%s: one fishbowl" % label, _bowls() == 1 and spot.state() == FishingSpot.State.IDLE, "%d" % _bowls())


## The net is out: no bite until it's within bite_range.
func _test_bites_as_it_passes() -> void:
	await _reset()
	_send(0.0)
	await _throw_in()
	check("setup: the net is out, the fish far off", spot.state() == FishingSpot.State.OUT
			and _net_distance() > fish.bite_range, "%.2f m" % _net_distance())
	var last := INF
	var frames := 0
	while spot.state() == FishingSpot.State.OUT and frames < fish.round_time * FPS:
		last = _net_distance()
		frames += 1
		await physics_frame
	check("it bites as it comes within bite_range", spot.state() == FishingSpot.State.BIG_BITE
			and fish.state() == BigFish.State.HOOKED and absf(last - fish.bite_range) < 0.05,
			"at %.2f m, after %.1f s" % [last, frames * FRAME])


## Hooked with two in the net and one "!" pressed, then [param lose] loses it: nothing caught, and it's back
## away_time later.
func _test_gets_away(label: String, lose: Callable) -> void:
	await _reset()
	await _hook(2)
	await _press()
	check("%s: setup: still on after one" % label, spot.state() == FishingSpot.State.BIG_BITE)
	await lose.call()
	check("%s: it gets away" % label, fish.state() == BigFish.State.AWAY and spot.state() == FishingSpot.State.OUT,
			"fish %d, spot %d" % [fish.state(), spot.state()])
	check("%s: the two in the net stay" % label, spot.count() == 2, "%d" % spot.count())
	var gone := 0
	while fish.state() == BigFish.State.AWAY and gone < (fish.away_time + 1.0) * FPS:
		await physics_frame
		gone += 1
		if gone == roundi(fish.away_time * 0.5 * FPS):
			check("%s: no shadow meanwhile" % label, not fish.shadow().visible)
	check("%s: it's back away_time later" % label, fish.state() == BigFish.State.CIRCLING
			and absf(gone * FRAME - fish.away_time) < 0.2, "%.2f s" % (gone * FRAME))
	await wait_seconds(fish.fade_time)
	check("%s: nothing caught, no star, and its shadow shows" % label, _bowls() == 0 and stars.is_empty()
			and fish.shadow().visible, "%d fishbowls" % _bowls())
	Input.action_release(&"p1_use")


## Use held from before the bite until after it's got away, or pressed at a "!" and held on.
func _test_held_through() -> void:
	for pressed: bool in [false, true]:
		var label := "a press held on" if pressed else "held from before"
		await _reset()
		_send(0.0)
		await _throw_in()
		if not pressed:
			Input.action_press(&"p1_use")
			await wait_frames(3)
			check("%s: setup: it's hauling" % label, elf.gather().hauling_spot() == spot)
		_send(PI)
		await wait_frames(3)
		check("%s: setup: it's on" % label, spot.state() == FishingSpot.State.BIG_BITE)
		if pressed:
			Input.action_press(&"p1_use")
			await wait_frames(2)
		var progress := spot.progress()
		await wait_seconds(fish.press_window * 0.5)
		check("%s: holding is no press" % label, spot._big_presses_done == int(pressed)
				and spot.state() == FishingSpot.State.BIG_BITE, "%d" % spot._big_presses_done)
		check("%s: nor does it haul meanwhile" % label, spot.progress() == progress and spot.count() == 0)
		await until(func() -> bool: return spot.state() == FishingSpot.State.OUT, 4.0)
		check("%s: missed, it's away" % label, fish.state() == BigFish.State.AWAY)
		await wait_seconds(BITE + 0.1)
		check("%s: and hauling goes on with no new press" % label, spot.count() == 1, "%d" % spot.count())
		Input.action_release(&"p1_use")
		await wait_frames(2)
		await wait_seconds(BITE)
		check("%s: until it's let go" % label, spot.count() == 1, "%d" % spot.count())


## In the gap after a press.
func _press_too_soon() -> void:
	await wait_seconds(fish.press_gap * 0.4)
	check("setup: between two", not _alert().visible)
	await _press()


func _miss() -> void:
	await until(func() -> bool: return _alert().visible, fish.press_gap + 0.2)
	await wait_seconds(fish.press_window * 0.8)
	check("setup: the \"!\" stays up press_window", _alert().visible)
	await wait_seconds(fish.press_window * 0.2 + 0.05)


func _walk_off() -> void:
	elf.global_position = spot.global_position + Vector3(0, 0, spot.reach * 2.0)
	await wait_frames(3)


func _knocked_out() -> void:
	elf.hearts().hit(elf.hearts().max_hearts, Vector3.BACK)
	await wait_frames(2)


## Every "!" pressed: the star at once, then the fishbowls on the bank.
func _test_lands() -> void:
	await _reset()
	var ordinary := _alert().pixel_size
	await _hook(1)
	var model := spot.net().get_node(^"Model") as Node3D
	var pulled := 0.0
	for i in fish.big_presses:
		var waited := 0
		while not _alert().visible and waited < FPS * 2:
			pulled = maxf(pulled, flat(model.position).length())
			await physics_frame
			waited += 1
		if i > 0:
			check("the next \"!\" comes press_gap later", absf(waited * FRAME - fish.press_gap) < 0.1,
					"%.2f s" % (waited * FRAME))
		else:
			check("its \"!\" is bigger than the scene's", _alert().pixel_size > ordinary * 1.2)
		check("setup: not landed before press %d" % (i + 1), stars.is_empty()
				and fish.state() == BigFish.State.HOOKED)
		await _press()
	check("the net was pulled about", pulled > fish.pull_distance * 0.5, "%.2f m" % pulled)
	check("the last press wins the star", stars == ([SideJob.BIG_FISH] as Array[StringName]), str(stars))
	check("and it's off the net, with the one in it still there", spot.state() == FishingSpot.State.OUT
			and spot.count() == 1 and fish.state() == BigFish.State.LANDED)
	await wait_seconds(fish.leap_time + fish.flop_time + 0.3)
	check("it turns into catch_count fishbowls", fish.catch_count == 3 and _bowls() == fish.catch_count,
			"%d" % _bowls())
	var on_bank := true
	for package: Package in get_nodes_in_group(&"packages"):
		on_bank = on_bank and package.global_position.z > spot.global_position.z
	check("on the bank", on_bank)
	check("and it's gone for the day", _is_nothing_there())
	await until(func() -> bool: return spot.state() != FishingSpot.State.OUT, fish.round_time + fish.away_time)
	check("with no more big bites", spot.state() == FishingSpot.State.OUT and stars.size() == 1)


## The real pond: the whole fish stays in the water, clear of the lily pads and the jetty,
## and comes near enough to the net.
func _test_board() -> void:
	var level := await _load_board([SideJob.BIG_FISH])
	check("the board: the shadow is there on its day", fish.shadow() != null and fish.shadow().is_visible_in_tree())
	var pond := get_first_node_in_group(&"ponds") as Pond
	var water := level.find_children("*", "BoardWater", true, false).front() as BoardWater
	var pads := water.lily_pads()
	var dry := 0
	var covered := 0
	var nearest := INF
	var past_jetty := INF
	for i in 48:
		_send(TAU * i / 48.0)
		nearest = minf(nearest, _net_distance())
		for along: float in [-0.5, 0.0, 0.5]:
			var at := fish.shadow().global_transform * Vector3(0, 0, along * fish.fish_length)
			dry += int(not pond.contains(at, -0.3))
			past_jetty = minf(past_jetty, -(spot.to_local(at).z - JettyModel.POSTS[3].z))
			for pad in pads:
				covered += int(flat(pad.origin - at).length() < pad.basis.get_scale().x)
	check("the board: its circle is inside the pond", dry == 0, "%d places" % dry)
	check("the board: and off the lily pads", pads.size() > 0 and covered == 0, "%d of %d pads" % [covered, pads.size()])
	check("the board: and past the end of the jetty", past_jetty > 0.0, "%.2f m" % past_jetty)
	check("the board: and passes well within bite_range of the net", nearest < fish.bite_range * 0.5,
			"%.2f m" % nearest)
	check("the board: the shadow is over the water", fish.swims_at().y > water.global_position.y + BoardWater.LIFT,
			"%.3f m" % fish.swims_at().y)
	level.free()

	level = await _load_board([SideJob.RAIDER])
	check("the board: nothing there on another day", _is_nothing_there())
	level.free()


func _load_board(jobs: Array[StringName]) -> Node:
	RunState.start_new_run(TEST_SEED)
	RunState.forced_jobs = jobs
	var level := load_level()
	await wait_frames(3)
	spot = get_first_node_in_group(&"fishing_spots") as FishingSpot
	fish = spot.big_fish()
	return level


func _is_nothing_there() -> bool:
	return not fish.visible and fish.shadow() == null and fish.get_child_count() == 0 \
			and not fish.is_physics_processing()


## Puts the fish [param angle] radians round its circle: 0 is the far side, PI by the net.
func _send(angle: float) -> void:
	fish._angle = angle
	fish._swim()
	fish._show_shadow()


func _net_distance() -> float:
	return flat(fish.swims_at() - spot.net().global_position).length()


func _alert() -> Label3D:
	return spot.net().get_node(^"Alert") as Label3D


## The net out, [param caught] in it, with the big fish beside it: it's bitten, and the first
## "!" is up.
func _hook(caught := 0) -> void:
	_send(0.0)
	await _throw_in(caught)
	_send(PI)
	await wait_frames(3)
	check("setup: it's on, with a \"!\"", spot.state() == FishingSpot.State.BIG_BITE and _alert().visible,
			"state %d" % spot.state())


## Throws the net in and hauls until [param caught] fish are in it. No more come after those.
func _throw_in(caught := 0) -> void:
	spot.haul_time = BITE
	Input.action_press(&"p1_use")
	await wait_frames(2)
	await until(func() -> bool: return spot.count() >= caught, BITE * (caught + 1))
	Input.action_release(&"p1_use")
	await wait_frames(1)
	check("setup: the net is out, with %d in it" % caught, spot.state() == FishingSpot.State.OUT
			and spot.count() == caught, "state %d, %d" % [spot.state(), spot.count()])


func _press() -> void:
	Input.action_press(&"p1_use")
	await wait_frames(2)
	Input.action_release(&"p1_use")
	await wait_frames(1)


## Nothing lying about, the net on the jetty, the big fish circling (or asleep, as it was),
## and the elf on its feet, facing the water, with the button up.
func _reset() -> void:
	Input.action_release(&"p1_use")
	await wait_frames(2)
	for package in get_nodes_in_group(&"packages"):
		package.free()
	spot._big_fish.get_away()
	spot._big_alert_up = false
	spot._put_back()
	if fish.state() == BigFish.State.AWAY:
		# Back at once.
		fish.wake()
	if elf.hearts().is_knocked_out():
		elf.free()
		elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	elf.global_position = Vector3.ZERO
	elf.rotation.y = 0.0
	elf.velocity = Vector3.ZERO
	await wait_frames(3)


## How many fishbowls lie loose.
func _bowls() -> int:
	return get_nodes_in_group(&"packages").filter(func(package: Package) -> bool:
			return package.is_item() and package.item == spot.item and package.loose_time() >= 0.0).size()
