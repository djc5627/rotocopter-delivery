extends GameTest
## The big fish (BigFish), a side job: on its own day its shadow circles the pond, nose
## first, once in round_time, and bites a bobber that's out and waiting as it passes
## (bite_range), but not before, nor with no line out, during a cast or an ordinary bite.
## Then each "!" has to be pressed while it's up: big_presses of them land it, for
## catch_count fishbowls on the bank and the star. A press too soon, one missed, walking off
## and being knocked out all lose it, and it's back away_time later. On any other day, and
## once it's landed, there's no shadow and fishing is as it always is.
##
## A bare world with the real spot, an elf 1 m from it and a SideJobs, then the board, for
## how the circle fits its pond. Ordinary bites come after BITE seconds or, when they'd be in
## the way, never.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const SPOT_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"
const BITE := 0.5
const NEVER := 1000.0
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
	await _test_only_a_waiting_bobber()
	await _test_catch("before the big one")
	await _test_bites_as_it_passes()
	await _test_gets_away("a press too soon", _press_too_soon)
	# Once is enough at its full length: the test is quicker.
	fish.away_time = 2.0
	await _test_gets_away("a missed \"!\"", _miss)
	await _test_gets_away("walking off", _walk_off)
	await _test_gets_away("being knocked out", _knocked_out)
	await _test_lands()
	await _test_catch("after the big one")
	world.free()

	await _test_board()
	RunState.forced_jobs = []
	RunState.reset()


## A day without the job: nothing there, and a bobber waiting a whole round gets no bite.
func _test_other_day() -> void:
	side_jobs.set_jobs([SideJob.GUARD, SideJob.RAIDER])
	check("another day: no shadow, and it costs nothing", _is_nothing_there())
	await _cast(NEVER)
	var bitten := await until(func() -> bool: return spot.phase() != FishingSpot.Phase.WAITING, fish.round_time)
	check("another day: no big bite in a whole round", not bitten, "phase %d" % spot.phase())
	await _test_catch("on another day")


## With no line out: once round in round_time, nose first, past the bobber without a bite.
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
		nearest = minf(nearest, _bobber_distance())
		bit = bit or fish.state() != BigFish.State.CIRCLING
		if i == frames / 2:
			half = fish.swims_at()
	check("it swims nose first", worst_nose > 0.99, "%.3f at worst" % worst_nose)
	check("once round takes round_time", flat(fish.swims_at() - start).length() < 0.05
			and flat(half - start).length() > fish.circle_radius * 1.9,
			"%.2f m off, half way %.2f m" % [flat(fish.swims_at() - start).length(), flat(half - start).length()])
	check("with no line out it passes the bobber's place and doesn't bite", nearest < fish.bite_range and not bit,
			"%.2f m at nearest" % nearest)


## Right by the bobber: not during the cast, nor during an ordinary bite.
func _test_only_a_waiting_bobber() -> void:
	await _reset()
	spot.bite_min = NEVER
	spot.bite_max = NEVER
	_send(PI)
	Input.action_press(&"p1_use")
	await wait_seconds(spot.cast_time * 0.7)
	check("it doesn't bite during the cast", spot.phase() == FishingSpot.Phase.CASTING
			and _bobber_distance() < fish.bite_range and fish.state() == BigFish.State.CIRCLING,
			"phase %d, %.2f m" % [spot.phase(), _bobber_distance()])
	Input.action_release(&"p1_use")
	await wait_frames(2)

	_send(0.0)
	await _cast(BITE)
	await until(func() -> bool: return spot.phase() == FishingSpot.Phase.BITE, BITE + 0.5)
	_send(PI)
	await wait_seconds(spot.bite_window * 0.5)
	check("nor during an ordinary bite", spot.phase() == FishingSpot.Phase.BITE
			and _bobber_distance() < fish.bite_range and fish.state() == BigFish.State.CIRCLING,
			"phase %d" % spot.phase())
	await _press()
	check("which is caught as usual", _bowls() == 1 and stars.is_empty(), "%d fishbowls" % _bowls())


## An ordinary round, with the big one far away or gone.
func _test_catch(label: String) -> void:
	await _reset()
	if fish.state() != BigFish.State.ASLEEP:
		_send(0.0)
	await _cast(BITE)
	var ball := spot.bobber().get_node(^"Ball") as Node3D
	await until(func() -> bool: return spot.phase() == FishingSpot.Phase.BITE, BITE + 0.5)
	check("%s: an ordinary bite, the bobber in its place" % label, spot.phase() == FishingSpot.Phase.BITE
			and flat(ball.position).is_zero_approx())
	await _press()
	check("%s: one fishbowl" % label, _bowls() == 1 and not spot.is_busy(), "%d" % _bowls())


## The bobber waits: no bite until it's within bite_range.
func _test_bites_as_it_passes() -> void:
	await _reset()
	_send(0.0)
	await _cast(NEVER)
	check("setup: the bobber is out, the fish far off", spot.phase() == FishingSpot.Phase.WAITING
			and _bobber_distance() > fish.bite_range, "%.2f m" % _bobber_distance())
	var last := INF
	var frames := 0
	while spot.phase() == FishingSpot.Phase.WAITING and frames < fish.round_time * FPS:
		last = _bobber_distance()
		frames += 1
		await physics_frame
	check("it bites as it comes within bite_range", spot.phase() == FishingSpot.Phase.BIG_BITE
			and fish.state() == BigFish.State.HOOKED and absf(last - fish.bite_range) < 0.05,
			"at %.2f m, after %.1f s" % [last, frames * FRAME])
	spot.cancel()
	# Back at once.
	fish.wake()


## Hooked and one "!" pressed, then [param lose] loses it: nothing caught, and it's back
## away_time later.
func _test_gets_away(label: String, lose: Callable) -> void:
	await _reset()
	await _hook()
	await _press()
	check("%s: setup: still on after one" % label, spot.phase() == FishingSpot.Phase.BIG_BITE)
	await lose.call()
	check("%s: it gets away" % label, fish.state() == BigFish.State.AWAY and not spot.is_busy(),
			"state %d, phase %d" % [fish.state(), spot.phase()])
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
	elf.go_down(Vector3.BACK, 0.5)
	await wait_frames(2)
	elf.stand_up()


## Every "!" pressed: the star at once, then the fishbowls on the bank.
func _test_lands() -> void:
	await _reset()
	var ordinary := _alert().pixel_size
	await _hook()
	var ball := spot.bobber().get_node(^"Ball") as Node3D
	var pulled := 0.0
	for i in fish.big_presses:
		var waited := 0
		while not _alert().visible and waited < FPS * 2:
			pulled = maxf(pulled, flat(ball.position).length())
			await physics_frame
			waited += 1
		if i > 0:
			check("the next \"!\" comes press_gap later", absf(waited * FRAME - fish.press_gap) < 0.1,
					"%.2f s" % (waited * FRAME))
		else:
			check("its \"!\" is bigger than an ordinary one", _alert().pixel_size > ordinary * 1.2)
		check("setup: not landed before press %d" % (i + 1), stars.is_empty()
				and fish.state() == BigFish.State.HOOKED)
		await _press()
	check("the bobber was pulled about", pulled > fish.pull_distance * 0.5, "%.2f m" % pulled)
	check("the last press wins the star", stars == ([SideJob.BIG_FISH] as Array[StringName]), str(stars))
	check("and frees the spot", not spot.is_busy() and fish.state() == BigFish.State.LANDED)
	await wait_seconds(fish.leap_time + fish.flop_time + 0.3)
	check("it turns into catch_count fishbowls", fish.catch_count == 3 and _bowls() == fish.catch_count,
			"%d" % _bowls())
	var on_bank := true
	for package: Package in get_nodes_in_group(&"packages"):
		on_bank = on_bank and package.global_position.z > spot.global_position.z
	check("on the bank", on_bank)
	check("and it's gone for the day", _is_nothing_there())
	await _cast(NEVER)
	await until(func() -> bool: return spot.phase() != FishingSpot.Phase.WAITING, fish.round_time + fish.away_time)
	check("with no more big bites", spot.phase() == FishingSpot.Phase.WAITING and stars.size() == 1)


## The real pond: the whole fish stays in the water, clear of the lily pads and the jetty,
## and comes near enough to the bobber.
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
		nearest = minf(nearest, _bobber_distance())
		for along: float in [-0.5, 0.0, 0.5]:
			var at := fish.shadow().global_transform * Vector3(0, 0, along * fish.fish_length)
			dry += int(not pond.contains(at, -0.3))
			past_jetty = minf(past_jetty, -(spot.to_local(at).z - JettyModel.POSTS[3].z))
			for pad in pads:
				covered += int(flat(pad.origin - at).length() < pad.basis.get_scale().x)
	check("the board: its circle is inside the pond", dry == 0, "%d places" % dry)
	check("the board: and off the lily pads", pads.size() > 0 and covered == 0, "%d of %d pads" % [covered, pads.size()])
	check("the board: and past the end of the jetty", past_jetty > 0.0, "%.2f m" % past_jetty)
	check("the board: and passes well within bite_range of the bobber", nearest < fish.bite_range * 0.5,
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


## Puts the fish [param angle] radians round its circle: 0 is the far side, PI by the bobber.
func _send(angle: float) -> void:
	fish._angle = angle
	fish._swim()
	fish._show_shadow()


func _bobber_distance() -> float:
	return flat(fish.swims_at() - spot.bobber().global_position).length()


func _alert() -> Label3D:
	return spot.bobber().get_node(^"Alert") as Label3D


## The bobber out with the fish beside it: it's bitten, and the first "!" is up.
func _hook() -> void:
	_send(0.0)
	await _cast(NEVER)
	_send(PI)
	await wait_frames(3)
	check("setup: it's on, with a \"!\"", spot.phase() == FishingSpot.Phase.BIG_BITE and _alert().visible,
			"phase %d" % spot.phase())


## Holds for cast_time (and a few frames), then lets go. The ordinary bite comes [param bite]
## seconds later.
func _cast(bite: float) -> void:
	spot.bite_min = bite
	spot.bite_max = bite
	Input.action_press(&"p1_use")
	await wait_seconds(spot.cast_time)
	await wait_frames(3)
	Input.action_release(&"p1_use")
	await wait_frames(1)
	check("setup: the cast landed", spot.phase() == FishingSpot.Phase.WAITING and spot.fisher() == elf,
			"phase %d" % spot.phase())


func _press() -> void:
	Input.action_press(&"p1_use")
	await wait_frames(2)
	Input.action_release(&"p1_use")
	await wait_frames(1)


## Nothing lying about, the spot free, the elf facing it and the button up.
func _reset() -> void:
	Input.action_release(&"p1_use")
	await wait_frames(2)
	for package in get_nodes_in_group(&"packages"):
		package.free()
	spot.cancel()
	elf.global_position = Vector3.ZERO
	elf.rotation.y = 0.0
	elf.velocity = Vector3.ZERO
	await wait_frames(3)


## How many fishbowls lie loose.
func _bowls() -> int:
	return get_nodes_in_group(&"packages").filter(func(package: Package) -> bool:
			return package.is_item() and package.item == spot.item and package.loose_time() >= 0.0).size()
