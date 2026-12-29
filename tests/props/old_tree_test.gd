extends GameTest
## The old tree, a side job (OldTree). On the board: on its day one of the three trees is it,
## by the day's seed and with no other roll moved, and on another day none is; it's still
## there, with no whacks, after "Go!". Then in a bare world with an elf or two: it gives
## nothing until its last whack, leans further with each, and then topples; its logs lie
## round the stump, clear of each other, and the star is won once, with the last whack. The tree's
## regrow_time after it's down it's an ordinary tree. A strong hit counts as several whacks.
## One hold of Use fells it, a whack each time the dial goes round, and two elves need half the time
## one does. Use is held with touch_use.

const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const LOG := "res://data/items/log.tres"
## How far from the trunk an elf stands to whack it, in m.
const STAND := 1.15
const SEED := 97
const SEEDS := 40
## Whacks a strong hit counts as.
const STRONG := 3

var world: Node3D
var tree: ChoppableTree
var old: OldTree
var side_jobs: SideJobs
var stars: Array[Vector3] = []


func run() -> void:
	RunState.reset()
	await _test_board()
	await _test_other_day()
	await _test_felling()
	await _test_strong_hits()
	await _test_felled_before_go()
	await _test_blocked()
	await _test_turned_off()
	var alone := await _time_to_fell(1)
	var together := await _time_to_fell(2)
	check("two elves need half the time", alone > 0.0 and absf(together / alone - 0.5) < 0.05,
			"%.1f s alone, %.1f s together" % [alone, together])
	world.free()
	RunState.forced_jobs = []
	RunState.reset()


func _test_board() -> void:
	RunState.start_new_run(SEED)
	RunState.forced_jobs = [SideJob.OLD_TREE]
	var level := load_level()
	await wait_frames(3)
	var trees := get_nodes_in_group(&"choppable_trees")
	var is_old := trees.filter(func(each: ChoppableTree) -> bool: return each.old_tree() != null)
	check("on its day one of the three is the old tree", trees.size() == 3 and is_old.size() == 1
			and get_nodes_in_group(&"old_trees").size() == 1, "%d of %d" % [is_old.size(), trees.size()])
	check("the others are ordinary", trees.all(func(each: ChoppableTree) -> bool:
			return each in is_old or _looks_ordinary(each)))
	var it := is_old[0] as ChoppableTree
	check("it shows its own model only", not (it.get_node(^"Full") as Node3D).visible
			and not (it.get_node(^"Stump") as Node3D).visible
			and (it.old_tree().get_node(^"Model") as Node3D).is_visible_in_tree())
	var picked := {}
	seed(7)
	var roll := randi()
	seed(7)
	for each in SEEDS:
		RunState.run_seed = each + 1
		var one := OldTree.pick(self)
		if OldTree.pick(self) != one or one not in trees:
			picked.clear()
			break
		picked[one] = true
	check("each of the three can be it, by the seed", picked.size() == 3, "%d" % picked.size())
	check("picking moves no other roll", randi() == roll)
	RunState.run_seed = SEED
	check("the same day picks the same one", OldTree.pick(self) == it)
	it.chop(it.global_position + Vector3.BACK)
	var day := level.get_node(^"Day") as Day
	check("setup: whacked in the countdown", it.hits() == 1 and day.state != Day.State.RUNNING)
	day.start_now()
	await wait_frames(2)
	check("after Go! it's still the old tree, with no whacks", it.old_tree() != null and it.hits() == 0
			and it.is_choppable() and not (it.get_node(^"Full") as Node3D).visible)
	level.free()


func _test_other_day() -> void:
	RunState.start_new_run(SEED)
	RunState.forced_jobs = [SideJob.GUARD, SideJob.RAIDER]
	var level := load_level()
	await wait_frames(3)
	var trees := get_nodes_in_group(&"choppable_trees")
	check("on another day all three are ordinary", trees.size() == 3 and get_nodes_in_group(&"old_trees").is_empty()
			and trees.all(_looks_ordinary))
	level.free()


func _test_felling() -> void:
	await _build()
	tree.regrow_time = 3.0
	var model := old.get_node(^"Model") as Node3D
	var elf := _add_elf(0)
	await wait_frames(3)
	check("an elf in reach outlines it", elf.use_target() == tree and elf.outline().shown_count() > 0,
			"%d outlined" % elf.outline().shown_count())
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	check("a press whacks it", tree.hits() == 1, "%d" % tree.hits())
	elf.free()
	var leans: Array[float] = []
	for share: float in [0.25, 0.5, 0.75]:
		while old.progress() < share:
			tree.chop(Vector3.BACK)
		await wait_seconds(1.0)
		leans.append(model.basis.y.angle_to(Vector3.UP))
	check("it leans further as the whacks add up", leans[0] > deg_to_rad(1.0) and leans[1] > leans[0] + 0.01
			and leans[2] > leans[1] + 0.01, str(leans.map(rad_to_deg)))
	check("away from who whacks it", model.basis.y.z < -0.05, str(model.basis.y))
	while tree.hits() < old.hits - 1:
		tree.chop(Vector3.BACK)
	await wait_seconds(1.0)
	check("one whack short: standing, with no logs or star", tree.is_choppable() and _logs().is_empty()
			and stars.is_empty() and _blocked_at(0.7))
	tree.chop(Vector3.BACK)
	check("the last one fells it", not tree.is_choppable() and not old.is_felled() and _logs().is_empty())
	check("and wins the star at once, so the day can end as it falls", side_jobs.is_won(SideJob.OLD_TREE)
			and stars == ([tree.global_position] as Array[Vector3]), "%d stars" % stars.size())
	await wait_seconds(old.fall_time * 0.9)
	check("it topples away first", model.basis.y.z < -0.6 and model.visible and _logs().is_empty(), str(model.basis.y))
	tree.chop(Vector3.BACK)
	await until(old.is_felled, 1.0)
	var felled_at := Engine.get_physics_frames()
	check("then all its logs come, and no second star", old.logs == 6 and _logs().size() == old.logs
			and stars.size() == 1, "%d logs, %d stars" % [_logs().size(), stars.size()])
	await wait_seconds(1.0)
	var spots := _logs().map(func(each: Package) -> Vector3: return flat(each.global_position))
	check("they lie round the stump, clear of each other", _closest(spots) > Gathered.SPACING - 0.05
			and spots.all(func(at: Vector3) -> bool: return absf(at.length() - old.log_toss) < 0.2), str(spots))
	check("loose, never ageing", _logs().all(func(each: Package) -> bool:
			return not each.packed and each.lifetime == 0.0 and each.loose_time() > 0.0))
	tree.chop(Vector3.BACK)
	check("it's a stump, which gives no more", not tree.is_choppable() and old.is_felled()
			and (old.get_node(^"Stump") as Node3D).is_visible_in_tree() and not model.visible
			and not (tree.get_node(^"Full") as Node3D).visible and _logs().size() == old.logs and stars.size() == 1)
	check("solid only as high as the stump", _blocked_at(0.2) and not _blocked_at(0.7))
	var gone := float(Engine.get_physics_frames() - felled_at) / FPS
	await wait_seconds(tree.regrow_time - gone - 0.2)
	check("still one just before regrow_time", not tree.is_choppable() and tree.old_tree() == old)
	var before := _logs().size()
	var back := await until(tree.is_choppable, 0.5)
	await wait_frames(2)
	check("regrow_time after it's down it's an ordinary tree", back and _looks_ordinary(tree) and _blocked_at(0.7)
			and get_nodes_in_group(&"old_trees").is_empty())
	for i in tree.hits_per_log:
		tree.chop(Vector3.BACK)
	check("which gives a log as they do, and no second star", tree.logs_out() == 1 and _logs().size() == before + 1
			and stars.size() == 1, "%d logs, %d stars" % [tree.logs_out(), stars.size()])


## Strong hits only: each counts as STRONG whacks, and none past the last.
func _test_strong_hits() -> void:
	await _build()
	# So that the last one is worth more than is left.
	old.hits = old.hits / STRONG * STRONG + 1
	tree.chop(Vector3.BACK, null, STRONG)
	check("a strong hit counts as %d" % STRONG, tree.hits() == STRONG, "%d" % tree.hits())
	var strong := 1
	while tree.is_choppable() and strong < 100:
		tree.chop(Vector3.BACK, null, STRONG)
		strong += 1
	check("strong hits fell it in a third as many", strong == ceili(float(old.hits) / STRONG)
			and tree.hits() == old.hits and stars.size() == 1, "%d hits, for %d" % [strong, tree.hits()])


## Felled in the countdown, it's the old tree again after "Go!" (reset()), and stays it.
func _test_felled_before_go() -> void:
	await _build()
	tree.regrow_time = 0.5
	for i in old.hits:
		tree.chop(Vector3.BACK)
	await until(old.is_felled, old.fall_time + 1.0)
	await wait_seconds(0.2)
	check("setup: down, and not grown back yet", old.is_felled())
	tree.reset()
	await wait_seconds(tree.regrow_time * 2.0)
	check("felled before Go!, it's the old tree again and stays it", tree.old_tree() == old and tree.is_choppable()
			and tree.hits() == 0 and _blocked_at(0.7))


## With a wall right beside it, the logs still land in the open, clear of each other.
func _test_blocked() -> void:
	await _build()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 2.0, 8.0)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(1.3, 1.0, 0.0)
	world.add_child(wall)
	await wait_frames(3)
	for i in old.hits:
		tree.chop(Vector3.BACK)
	await until(old.is_felled, old.fall_time + 1.0)
	var spots := _logs().map(func(each: Package) -> Vector3: return flat(each.global_position))
	check("by a wall every log is on its open side", spots.size() == old.logs and _closest(spots) > Gathered.SPACING - 0.05
			and spots.all(func(at: Vector3) -> bool: return at.x < wall.position.x - box.size.x * 0.5), str(spots))


func _test_turned_off() -> void:
	await _build()
	for i in old.hits:
		tree.chop(Vector3.BACK)
	await until(old.is_felled, old.fall_time + 1.0)
	side_jobs.set_jobs([SideJob.OLD_TREE])
	await wait_frames(2)
	check("the next day it stands again", tree.is_choppable() and tree.hits() == 0
			and get_nodes_in_group(&"old_trees").size() == 1)
	side_jobs.set_jobs([SideJob.RAIDER])
	await wait_frames(2)
	check("and on another job's day it's an ordinary tree", _looks_ordinary(tree) and _blocked_at(0.7)
			and get_nodes_in_group(&"old_trees").is_empty())
	var before := _logs().size()
	for i in tree.hits_per_log:
		tree.chop(Vector3.BACK)
	check("which gives a log as they do", tree.is_choppable() and tree.hits() == 0
			and _logs().size() == before + 1, "%d" % _logs().size())


## Seconds [param count] elves, each holding Use once, take to fell it. Negative if they
## don't.
func _time_to_fell(count: int) -> float:
	await _build()
	var elves: Array[Elf] = []
	for i in count:
		elves.append(_add_elf(i))
	await wait_frames(3)
	for elf in elves:
		elf.touch_use = true
	var frames := 0
	while tree.is_choppable() and frames < 60 * FPS:
		await physics_frame
		frames += 1
	var took := float(frames) / FPS
	check("%d of them fell it, with one press each" % count, not tree.is_choppable() and tree.hits() == old.hits
			and elves.all(func(elf: Elf) -> bool: return elf.use_presses == 1), "%d" % tree.hits())
	# The first comes at once.
	var expected := (ceilf(float(old.hits) / count) - 1.0) * elves[0].chop().dial_time()
	check("a whack every dial from each of %d" % count, absf(took / expected - 1.0) < 0.1,
			"%.1f s, for about %.1f" % [took, expected])
	return took if not tree.is_choppable() else -1.0


func _add_elf(index: int) -> Elf:
	var elf := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	elf.player_index = index + 1
	world.add_child(elf)
	_stand(elf, index)
	return elf


## On one side of the tree or, the second one, the other, facing it. (Each swing hops an
## elf ahead.)
func _stand(elf: Elf, index: int) -> void:
	elf.global_position = Vector3(0, 0, STAND if index == 0 else -STAND)
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0 if index == 0 else PI


## Shows its own pine and none of the old tree, with its own body solid.
func _looks_ordinary(each: ChoppableTree) -> bool:
	return each.old_tree() == null and each.is_choppable() and (each.get_node(^"Full") as Node3D).visible \
			and not (each.get_node(^"Stump") as Node3D).visible \
			and not (each.get_node(^"Body/TrunkShape") as CollisionShape3D).disabled \
			and not (each.get_node(^"Body/StumpShape") as CollisionShape3D).disabled


## The closest two of [param spots] are, in m.
func _closest(spots: Array) -> float:
	var closest := INF
	for i in spots.size():
		for k in i:
			closest = minf(closest, (spots[i] as Vector3).distance_to(spots[k]))
	return closest


## Whether a level ray through the tree's middle, [param height] up, hits the world.
func _blocked_at(height: float) -> bool:
	var query := PhysicsRayQueryParameters3D.create(Vector3(-1, height, 0), Vector3(1, height, 0), 1)
	return not world.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _logs() -> Array[Package]:
	var found: Array[Package] = []
	for node in get_nodes_in_group(&"packages"):
		var package := node as Package
		if package and package.item == load(LOG):
			found.append(package)
	return found


## A bare world with one tree, at the origin, which is today's old tree.
func _build() -> void:
	if is_instance_valid(world):
		world.free()
	stars.clear()
	world = make_world()
	tree = add_scene(TREE_SCENE, Vector3.ZERO, world) as ChoppableTree
	side_jobs = SideJobs.new()
	world.add_child(side_jobs)
	side_jobs.star_won.connect(func(_id: StringName, at: Vector3) -> void: stars.append(at))
	side_jobs.set_jobs([SideJob.OLD_TREE])
	old = tree.old_tree()
	await wait_frames(3)
