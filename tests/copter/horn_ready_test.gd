extends GameTest
## The copter's horn as "Everything's ready" (Day.READY_PLACES, make_ready()). The honk itself,
## and the other version, are in horn_test.gd.
##
## Trees: one drops exactly the logs it has left, clear of each other, and is a stump that grows
## back in regrow_time with nothing chopped. A stump is a full tree at once and drops nothing,
## and the saw stopped beside it stays stopped. The old tree is left alone, and so is the place
## where it fell. The net is out and full from wherever it was, for full_time, but not with the
## big fish on. Spore rocks are full, and no other bin changes. Caught fireflies are back at
## once, and all sit still beside an elf for still_time, also one that's caught and back before
## that's over. Then they're as shy as ever. Each place has one gold burst, which goes by itself.
##
## Only the running day hears it, "Freeze the town" does none of it, this freezes nothing, the
## global random numbers don't move, and the shop's upgrades count as before.
##
## Bare worlds, made anew for each case, with a horn of its own that no copter shows: the test
## has it say that it was honked.

const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const SAW_SCENE := "res://world/props/saw/tree_saw.tscn"
const SPOT_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"
const PATCH_SCENE := "res://world/props/spore_patch/spore_patch.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
## Where the glade is.
const GLADE_AT := Vector3(20, 0, -10)
## Out of everything's reach.
const FAR := Vector3(-30, 0, 20)
const STILL := 1.5
## How many logs the trees here have, and how many spores the rocks.
const FULL := 3

var world: Node3D
var horn: CopterHorn
var day: Day
var elf: Elf


func run() -> void:
	# The tree is up from here on, so a new node is ready at once.
	await wait_frames(1)
	await _trees()
	await _stump()
	await _half_log_then_regrow()
	await _old_tree()
	await _net()
	await _big_fish()
	await _rocks()
	await _other_bins()
	await _fireflies()
	await _fireflies_come_back()
	await _only_ready()
	await _upgrades()
	world.free()
	RunState.reset()


func _build() -> void:
	if is_instance_valid(world):
		world.free()
	RunState.reset()
	RunState.start_new_run(7)
	world = make_world()
	elf = add_scene(ELF_SCENE, FAR, world) as Elf
	day = Day.new()
	day.results_delay = 30.0
	world.add_child(day)
	horn = CopterHorn.new()
	world.add_child(horn)
	day.start_now()
	await wait_frames(2)


func _honk(version := &"ready") -> void:
	horn.honked.emit(version)


func _logs() -> Array[Package]:
	var found: Array[Package] = []
	found.assign(get_nodes_in_group(&"packages"))
	return found


func _bursts() -> int:
	return root.find_children("*", "ReadyBurst", true, false).filter(func(node: Node) -> bool:
			return not node.is_queued_for_deletion()).size()


func _tree(at: Vector3, chopped := 0.0) -> ChoppableTree:
	var tree := add_scene(TREE_SCENE, at, world) as ChoppableTree
	tree.logs_per_tree = FULL
	for i in roundi(chopped * tree.hits_per_log):
		tree.work(1.0, tree.global_position + Vector3.BACK)
	return tree


func _is_shown(tree: ChoppableTree, part: NodePath) -> bool:
	return (tree.get_node(part) as Node3D).visible


## Trees from full to nearly a stump, one at a time.
func _trees() -> void:
	for chopped: float in [0.0, 0.5, 1.0, 1.75, 2.75]:
		await _build()
		var tree := _tree(Vector3.ZERO, chopped)
		var given := tree.logs_out()
		await wait_frames(2)
		check("setup: %.2f logs chopped" % chopped, given == floori(chopped) and _logs().size() == given)
		_honk()
		var logs := _logs()
		check("%.2f chopped: all its logs are out, no more and no less" % chopped, logs.size() == tree.logs_per_tree,
				"%d of %d" % [logs.size(), tree.logs_per_tree])
		check("%.2f chopped: it's a stump" % chopped, not tree.is_choppable() and tree.hits() == 0)
		check("%.2f chopped: seen to shake first, with chips and a burst" % chopped, _is_shown(tree, ^"Full")
				and world.find_children("*", "WoodChips", true, false).size() == 1 and _bursts() == 1)
		await wait_seconds(tree.ready_shake_time + 0.05)
		check("%.2f chopped: then only the stump" % chopped, not _is_shown(tree, ^"Full") and _is_shown(tree, ^"Stump"))
		await wait_seconds(ReadyBurst.TIME)
		check("%.2f chopped: the burst is gone" % chopped, _bursts() == 0)
		var closest := INF
		var farthest := 0.0
		for i in logs.size():
			farthest = maxf(farthest, flat(logs[i].global_position).length())
			for k in i:
				closest = minf(closest, flat(logs[i].global_position - logs[k].global_position).length())
		check("%.2f chopped: they lie by the tree, clear of each other" % chopped, closest > Gathered.SPACING - 0.05
				and farthest < tree.log_toss * 1.8 and logs.all(func(each: Package) -> bool:
				return each.item == tree.item and not each.packed and each.lifetime == 0.0),
				"%.2f m apart, %.2f m off" % [closest, farthest])

	await _build()
	var big := add_scene(TREE_SCENE, Vector3.ZERO, world) as ChoppableTree
	big.logs_per_tree = 5
	_honk()
	check("a tree of 5 logs drops 5", _logs().size() == 5, "%d" % _logs().size())


func _stump() -> void:
	await _build()
	var tree := _tree(Vector3.ZERO)
	var saw := add_scene(SAW_SCENE, Vector3(5, 0, 5), world) as TreeSaw
	saw.active = true
	saw.put_on(tree)
	tree.work(tree.hits_per_log, FAR)
	tree.work(tree.hits_per_log, FAR)
	tree.work(tree.hits_per_log, FAR)
	await wait_seconds(0.5)
	check("setup: a stump, its saw stopped", not tree.is_choppable() and saw.is_free())
	var before := _logs().size()
	_honk()
	check("a stump is a tree again at once, full", tree.is_choppable() and tree.logs_out() == 0 and tree.hits() == 0
			and _is_shown(tree, ^"Full") and not _is_shown(tree, ^"Stump"))
	check("and drops nothing", _logs().size() == before and _bursts() == 1)
	await wait_seconds(tree.ready_shake_time + 0.5)
	check("it ends upright and its own size", (tree.get_node(^"Full") as Node3D).basis.is_equal_approx(Basis.IDENTITY))
	check("the saw beside it doesn't start", saw.is_free() and tree.log_progress() == 0.0)
	saw.put_on(tree)
	await wait_seconds(0.3)
	check("setup: it's sawn", saw.is_cutting() and tree.log_progress() > 0.0)
	_honk()
	await wait_frames(3)
	check("a tree that's sawn: its logs, and the saw stops", _logs().size() == before + tree.logs_per_tree
			and saw.is_free() and not tree.is_choppable(), "%d" % _logs().size())


func _half_log_then_regrow() -> void:
	await _build()
	var tree := _tree(Vector3.ZERO, 0.75)
	tree.regrow_time = 1.0
	_honk()
	await wait_seconds(0.9)
	check("it's still a stump just before regrow_time", not tree.is_choppable())
	check("then a tree", await until(tree.is_choppable, 0.2))
	check("with nothing of it chopped", tree.log_progress() == 0.0 and tree.logs_out() == 0)


func _old_tree() -> void:
	await _build()
	var tree := _tree(Vector3.ZERO)
	var jobs: Array[StringName] = [SideJob.OLD_TREE]
	tree.set_todays_jobs(jobs)
	tree.chop(Vector3.BACK)
	var old := tree.old_tree()
	check("setup: it's the old tree, whacked once", old != null and tree.hits() == 1)
	_honk()
	check("the old tree is left alone", tree.old_tree() == old and tree.hits() == 1 and old.is_standing()
			and _logs().is_empty() and _bursts() == 0)
	tree.regrow_time = 4.0
	tree.chop(Vector3.BACK, null, old.hits)
	_honk()
	check("so it is as it falls", tree.old_tree() == old and not tree.is_choppable() and _logs().is_empty())
	check("setup: it's down", await until(old.is_felled, 3.0) and _logs().size() == old.logs)
	await wait_seconds(0.5)
	_honk()
	check("so is where it fell", tree.old_tree() == old and not tree.is_choppable() and _logs().size() == old.logs
			and _bursts() == 0)
	await until(tree.is_choppable, tree.regrow_time)
	check("until there's an ordinary tree", tree.old_tree() == null)
	_honk()
	check("which drops its logs", _logs().size() == _old_logs_and(tree), "%d" % _logs().size())


## The old tree's, as its scene has them, and [param tree]'s own.
func _old_logs_and(tree: ChoppableTree) -> int:
	var fresh := (load(OldTree.SCENE_PATH) as PackedScene).instantiate() as OldTree
	var count := fresh.logs + tree.logs_per_tree
	fresh.free()
	return count


func _net() -> void:
	for from: String in ["on the jetty", "out and empty", "with one and a half", "full for a while"]:
		await _build()
		var spot := add_scene(SPOT_SCENE, Vector3.ZERO, world) as FishingSpot
		spot.full_time = 2.0
		spot.thrash_time = 0.5
		if from != "on the jetty":
			spot.throw_in()
		if from == "with one and a half":
			spot.haul(spot.haul_time)
			spot.haul(spot.haul_time * 0.5)
		elif from == "full for a while":
			for i in spot.net_size:
				spot.haul(spot.haul_time)
			await wait_seconds(1.0)
			check("setup: half its time is gone", absf(spot.keeps_share() - 0.5) < 0.1, "%.2f" % spot.keeps_share())
		_honk()
		check("the net, %s: it's out, full, for all of full_time" % from, spot.state() == FishingSpot.State.FULL
				and spot.count() == spot.net_size and spot.keeps_share() == 1.0 and spot.progress() == 0.0)
		var model := spot.get_node(^"Net/Model") as NetModel
		check("%s: seen so, with a burst" % from, model.visible and model.fish_shown() == spot.net_size and _bursts() == 1)
		await wait_seconds(spot.ready_hop_time * 0.5)
		check("%s: it hops" % from, model.position.y > spot.ready_hop * 0.8, "%.2f m" % model.position.y)
		await wait_seconds(spot.ready_hop_time)
		check("%s: and floats" % from, absf(model.position.y) <= spot.bob_height + 0.001)
		await wait_seconds(spot.full_time - spot.ready_hop_time * 1.5 - 0.1)
		check("%s: it keeps until then" % from, spot.count() == spot.net_size and spot.is_thrashing())
		await wait_seconds(0.25)
		check("%s: and then it's empty, on the jetty" % from, spot.state() == FishingSpot.State.IDLE and spot.count() == 0)

	await _build()
	var spot := add_scene(SPOT_SCENE, Vector3.ZERO, world) as FishingSpot
	spot.net_size = 2
	_honk()
	elf.global_position = Vector3(0, 0, 0.5)
	spot.pull_in(elf)
	check("an elf pulls them all in", elf.carried_packages().size() == 2 and spot.state() == FishingSpot.State.IDLE,
			"%d" % elf.carried_packages().size())


func _big_fish() -> void:
	await _build()
	var spot := add_scene(SPOT_SCENE, Vector3.ZERO, world) as FishingSpot
	var jobs: Array[StringName] = [SideJob.BIG_FISH]
	spot.set_todays_jobs(jobs)
	spot.big_fish().round_time = 1.0
	spot.big_fish().press_window = 1.0
	elf.global_position = Vector3(0, 0, 0.5)
	spot.throw_in()
	spot.haul(spot.haul_time)
	check("setup: the big fish is on", await until(func() -> bool: return spot.state() == FishingSpot.State.BIG_BITE, 2.0))
	var left := spot._big_time_left
	_honk()
	check("with the big fish on the net is left alone", spot.state() == FishingSpot.State.BIG_BITE and spot.count() == 1
			and spot._big_time_left == left and spot.big_fish().state() == BigFish.State.HOOKED and _bursts() == 0)
	elf.global_position = FAR
	await wait_frames(3)
	check("and has what it had once that's off", spot.state() == FishingSpot.State.OUT and spot.count() == 1)


func _rocks() -> void:
	for taken: int in [0, 1, 3]:
		await _build()
		var rock := add_scene(PATCH_SCENE, Vector3.ZERO, world) as ItemBin
		rock.max_stock = FULL
		rock.regrow_time = 1.0
		for i in taken:
			rock.take().free()
		await wait_seconds(0.5)
		var heard: Array[int] = []
		rock.stock_changed.connect(func(stock: int) -> void: heard.append(stock))
		check("setup: a rock with %d gone" % taken, rock.stock() == rock.max_stock - taken)
		_honk()
		check("%d gone: it's full" % taken, rock.stock() == rock.max_stock and heard == ([rock.max_stock] as Array[int]))
		var caps := rock.get_node(^"Stock") as Node3D
		check("%d gone: they're seen, popping up, with a burst" % taken, _bursts() == 1 and caps.scale.y < 0.9
				and caps.get_children().all(func(cap: Node3D) -> bool: return cap.visible))
		await wait_seconds(ItemBin.POP_TIME + 0.1)
		check("%d gone: and then as big as ever" % taken, caps.scale.is_equal_approx(Vector3.ONE))
		rock.take().free()
		await wait_seconds(0.8)
		check("%d gone: the next takes all of regrow_time" % taken, rock.stock() == rock.max_stock - 1)
		await wait_seconds(0.3)
		check("%d gone: and comes" % taken, rock.stock() == rock.max_stock)


func _other_bins() -> void:
	await _build()
	var stored := add_scene(BIN_SCENE, Vector3.ZERO, world) as ItemBin
	stored.item = load("res://data/items/lamp.tres")
	stored.stored = true
	stored.start_stock = 5
	stored.take().free()
	var ordinary := add_scene(BIN_SCENE, Vector3(3, 0, 0), world) as ItemBin
	ordinary.item = stored.item
	ordinary.max_stock = 4
	ordinary.take().free()
	var bottomless := add_scene(PATCH_SCENE, Vector3(6, 0, 0), world) as ItemBin
	bottomless.max_stock = -1
	var off := add_scene(PATCH_SCENE, Vector3(9, 0, 0), world) as ItemBin
	off.take().free()
	off.active = false
	_honk()
	# One that's off is in no group.
	off.make_ready()
	check("the post office's bins are left alone", stored.stock() == 4, "%d" % stored.stock())
	check("so are others nobody harvests", ordinary.stock() == 3, "%d" % ordinary.stock())
	check("a bottomless one stays so", bottomless.stock() == -1)
	check("one that's off stays off", off.stock() == off.max_stock - 1 and not off.visible and not off.active)
	check("none of them has a burst", _bursts() == 0)


func _glade() -> FireflyGlade:
	var glade := FireflyGlade.new()
	glade.area = Rect2(-4, -2.85, 8, 5.7)
	glade.glade_seed = 7
	glade.still_time = STILL
	glade.position = GLADE_AT
	world.add_child(glade)
	await wait_frames(2)
	return glade


func _lie_still(glade: FireflyGlade) -> bool:
	return glade.fireflies().all(func(each: Firefly) -> bool: return each.state() == Firefly.State.RESTING)


func _fireflies() -> void:
	await _build()
	check("10 s by default", _default_still() == 10.0)
	var glade := await _glade()
	var flies := glade.fireflies()
	# One in the middle of a dart, one caught, the rest drifting.
	elf.global_position = flies[0].global_position + Vector3.RIGHT * 0.8
	await wait_frames(3)
	check("setup: one darts", flies[0].state() == Firefly.State.DARTING)
	flies[1].catch_by(elf)
	await wait_frames(2)
	check("setup: one is caught", not flies[1].is_catchable() and glade.return_time > 1.0)
	_honk()
	check("the caught one is back at once, clear of the elf", flies[1].is_catchable() and flies[1].visible
			and flies[1].flat_distance(elf) > flies[1].shy_range, "%.1f m" % flies[1].flat_distance(elf))
	check("all sit still, each with a burst", _lie_still(glade) and _bursts() == flies.size(), "%d" % _bursts())
	var at := flies.map(func(each: Firefly) -> Vector3: return each.position)
	var still := flies[2]
	elf.global_position = still.global_position + Vector3(0, 0, still.catch_range * 0.8)
	elf.rotation.y = 0.0
	# Longer than a rest after a dart.
	await wait_seconds(maxf(still.rest_time + 0.2, STILL - 0.3))
	check("with an elf beside it none of them moves", still.flat_distance(elf) < still.shy_range and _lie_still(glade)
			and flies.map(func(each: Firefly) -> Vector3: return each.position) == at)
	check("as bright as when resting", is_equal_approx(still._light.albedo_color.a, still.rest_glow))
	check("and the elf can catch it", elf.use_target() == still, str(elf.use_target()))
	await wait_seconds(0.35)
	check("after still_time it's shy again", still.state() == Firefly.State.DARTING, "%d" % still.state())
	elf.global_position = FAR
	check("and they all fly", await until(func() -> bool: return flies.all(func(each: Firefly) -> bool:
			return each.state() == Firefly.State.DRIFTING), still.dart_time + still.rest_time + 0.3))
	await wait_seconds(0.5)
	check("somewhere else", flies.all(func(each: Firefly) -> bool: return each.position != at[flies.find(each)]))


func _default_still() -> float:
	var fresh := FireflyGlade.new()
	var value := fresh.still_time
	fresh.free()
	return value


## Caught while they sit still: back in return_time, and still if there's time left.
func _fireflies_come_back() -> void:
	await _build()
	var glade := await _glade()
	glade.return_time = 0.5
	var flies := glade.fireflies()
	_honk()
	flies[0].catch_by(elf)
	check("caught, it's one item and gone", not flies[0].is_catchable() and _logs().size() == 1)
	await wait_seconds(0.4)
	check("not back before return_time", not flies[0].is_catchable())
	check("then it is", await until(flies[0].is_catchable, 0.2))
	check("and sits still like the others", _lie_still(glade))
	await wait_seconds(STILL - 0.5 - 0.25)
	check("until they all may fly", _lie_still(glade))
	flies[1].catch_by(elf)
	await wait_seconds(0.3)
	check("it flies when they do", flies[0].state() == Firefly.State.DRIFTING and flies[2].state() == Firefly.State.DRIFTING)
	check("one that's back after that flies too", await until(flies[1].is_catchable, 0.5)
			and flies[1].state() == Firefly.State.DRIFTING)
	# A second honk starts the time over.
	_honk()
	await wait_seconds(STILL * 0.6)
	_honk()
	await wait_seconds(STILL * 0.6)
	check("another honk starts still_time over", _lie_still(glade))


## One of everything, half used.
func _everything() -> Array:
	var tree := _tree(Vector3.ZERO, 1.5)
	var spot := add_scene(SPOT_SCENE, Vector3(10, 0, 10), world) as FishingSpot
	var rock := add_scene(PATCH_SCENE, Vector3(-10, 0, 0), world) as ItemBin
	rock.max_stock = FULL
	rock.take().free()
	var glade := await _glade()
	glade.fireflies()[0].catch_by(elf)
	return [tree, spot, rock, glade]


func _how_it_is(things: Array) -> Array:
	return [(things[0] as ChoppableTree).logs_out(), (things[1] as FishingSpot).state(), (things[2] as ItemBin).stock(),
			(things[3] as FireflyGlade).fireflies()[0].is_catchable(),
			(things[3] as FireflyGlade).fireflies()[1].state() == Firefly.State.RESTING, _logs().size()]


func _only_ready() -> void:
	await _build()
	var things := await _everything()
	var before := _how_it_is(things)
	_honk(&"freeze")
	check("Freeze the town does none of it", _how_it_is(things) == before and day.is_frozen() and _bursts() == 0,
			str(_how_it_is(things)))
	day._set_freeze(0.0)
	var logs := _logs().size()
	seed(7)
	var roll := randi()
	seed(7)
	_honk()
	check("no other random number moves", randi() == roll)
	check("this does all of it, and freezes nothing", _how_it_is(things) == [3, FishingSpot.State.FULL, 3, true, true,
			logs + 2] and not day.is_frozen(), str(_how_it_is(things)))
	check("with a burst at each place", _bursts() == 3 + (things[3] as FireflyGlade).fireflies().size())

	# The day ends in the middle of it.
	day.end_day()
	await wait_seconds(ReadyBurst.TIME + 0.1)
	check("the bursts go all the same", _bursts() == 0)
	(things[2] as ItemBin).take().free()
	(things[1] as FishingSpot)._put_back()
	before = _how_it_is(things)
	_honk()
	check("after the day it does nothing", _how_it_is(things) == before and _bursts() == 0)

	await _build()
	things = await _everything()
	check("the next day starts as ever", _how_it_is(things) == [1, FishingSpot.State.IDLE, 2, false, false, 2],
			str(_how_it_is(things)))


func _upgrades() -> void:
	await _build()
	var things := await _everything()
	RunState.upgrades.assign([&"sharp_axe", &"rich_soil", &"patient_net", &"good_bait", &"soft_slippers"])
	var tree := things[0] as ChoppableTree
	var rock := things[2] as ItemBin
	var spot := things[1] as FishingSpot
	var fly := (things[3] as FireflyGlade).fireflies()[1]
	var own := [tree.hits_per_log, rock.regrow_time, spot.haul_time, fly.dart_time]
	world.add_child(RunBoosts.new())
	await wait_frames(2)
	var now := [tree.hits_per_log, rock.regrow_time, spot.haul_time, fly.dart_time]
	check("setup: the upgrades change them", range(4).all(func(i: int) -> bool: return now[i] != own[i])
			and spot.fills_itself, "%s, %s" % [own, now])
	_honk()
	check("they still count after a honk", [tree.hits_per_log, rock.regrow_time, spot.haul_time, fly.dart_time] == now
			and spot.fills_itself)
	# Felled by the honk, back by the next.
	_honk()
	var whacks := 0
	while tree.logs_out() == 0 and whacks < 50:
		tree.work(1.0, FAR)
		whacks += 1
	check("the tree takes the sharp axe's whacks", whacks == now[0], "%d" % whacks)
	rock.take().free()
	await wait_seconds(rock.regrow_time - 0.2)
	check("the rock the soil's time", rock.stock() == rock.max_stock - 1)
	await wait_seconds(0.3)
	check("and no longer", rock.stock() == rock.max_stock)
