extends GameTest
## The team's saw (TreeSaw). Off, as it starts, it isn't there: a press at a tree only
## chops. The rest is with it switched on. A press of Use at a tree puts it there, and it cuts all the
## logs by itself, in the time its rate says, sooner with an elf chopping too. The logs land
## on the side facing the post office. While it cuts, a press at another tree only
## chops, and once its tree is a stump a new press moves it (a hold that goes on doesn't).
## It stays stopped when its stump grows back, but one put on in the countdown is cutting
## after "Go!", on the full tree. It's never on the old tree. With no saw, chopping works
## as before. Builds its own world for each part, with its own saw. The presses are
## driven with touch_use.

const SAW_SCENE := "res://world/props/saw/tree_saw.tscn"
const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LOG := "res://data/items/log.tres"
## Where the elf stands to chop a tree, from the tree, facing it (-Z).
const STAND := Vector3(0, 0, 1.1)
## Where the saw rests, and the second tree.
const REST := Vector3(-4, 0, 3)
const OTHER := Vector3(10, 0, 0)
## Leeway for a time that adds up frame by frame, in s.
const LEEWAY := 0.2

var world: Node3D
var elf: Elf
var saw: TreeSaw
var tree: ChoppableTree
var other: ChoppableTree


func run() -> void:
	await _off()
	await _on_from_the_start()
	await _off_while_cutting()
	await _off_by_a_stump()
	await _by_itself()
	await _with_an_elf()
	await _where_logs_land()
	await _second_tree()
	await _press_that_fells()
	await _holding_on()
	await _within_the_cooldown()
	await _carrier()
	await _stump_grows_back()
	await _countdown()
	await _countdown_stump()
	await _moved_before_go()
	await _old_tree()
	await _tree_gone()
	await _no_saw()
	await _no_body()
	await _look()
	world.free()


## As the scene has it: nothing to see and nothing by itself, until it's switched on.
func _off() -> void:
	await _build(false)
	check("off: that's how it starts", not saw.active)
	check("off: neither saw nor block can be seen", not _shows_any())
	await _press()
	check("off: a press at a tree whacks, and that's all", tree.hits() == 1 and saw.tree() == null
			and not saw.is_cutting() and not saw.is_free(), "%d hits" % tree.hits())
	check("off: it can't be put on a tree", not saw.put_on(tree) and saw.tree() == null)
	await wait_seconds(2.0)
	check("off: nothing is cut", is_equal_approx(tree.log_progress(), 1.0 / tree.hits_per_log),
			"%.2f of a log" % tree.log_progress())
	check("off: it has no bubble", saw.station_mood() == StationBubbles.Mood.HIDDEN)
	saw.active = true
	await wait_frames(2)
	var model := saw.get_node(^"Model") as SawModel
	var block := model.get_node(^"Block") as Node3D
	check("on: saw and block are there to see", _shows_all())
	check("on: at rest, on its block, free", saw.is_free() and saw.tree() == null
			and saw.global_position.is_equal_approx(REST) and block.global_position.is_equal_approx(REST)
			and flat(model.saw_place() - REST).length() < 0.8, "at %s" % saw.global_position)
	await _press()
	check("on: a press puts it on the tree", saw.is_cutting() and saw.tree() == tree)
	saw.active = true
	check("on: switched on again, it cuts on", saw.is_cutting() and saw.tree() == tree)


## Switched on before it's in the tree, as a scene can have it.
func _on_from_the_start() -> void:
	await _build(false)
	var early := (load(SAW_SCENE) as PackedScene).instantiate() as TreeSaw
	early.active = true
	early.position = -REST
	world.add_child(early)
	await wait_frames(3)
	check("on in the scene: it shows, where that puts it", early.is_visible_in_tree()
			and early.global_position.is_equal_approx(-REST), "at %s" % early.global_position)
	early.put_on(tree)
	early.active = false
	check("on in the scene: and rests there", early.global_position.is_equal_approx(-REST), "at %s" % early.global_position)


func _off_while_cutting() -> void:
	await _build()
	saw.put_on(tree)
	await wait_seconds(1.0)
	var before := tree.log_progress()
	check("setup: cutting", saw.is_cutting() and before > 0.0)
	saw.active = false
	check("switched off while it cuts, it's back at rest, unseen", saw.tree() == null and not saw.is_cutting()
			and saw.global_position.is_equal_approx(REST) and not _shows_any(), "at %s" % saw.global_position)
	await wait_seconds(1.0)
	check("and cuts no more", tree.log_progress() == before, "%.2f, then %.2f" % [before, tree.log_progress()])
	tree.reset()
	await wait_seconds(0.5)
	check("nor after \"Go!\"", tree.log_progress() == 0.0 and saw.tree() == null)
	saw.active = true
	await wait_frames(2)
	check("on again, it waits on its block", saw.is_free() and saw.tree() == null and _shows_all()
			and tree.log_progress() == 0.0)
	await _press()
	check("for the next press", saw.is_cutting() and saw.tree() == tree)


func _off_by_a_stump() -> void:
	await _build()
	saw.put_on(tree)
	while tree.is_choppable():
		tree.work(1.0, STAND)
	await wait_frames(2)
	check("setup: stopped by its stump", saw.is_free() and saw.tree() == tree)
	saw.active = false
	check("switched off by a stump, it's back at rest", saw.tree() == null
			and saw.global_position.is_equal_approx(REST), "at %s" % saw.global_position)


## A press and walking off: every log, at the saw's rate.
func _by_itself() -> void:
	await _build()
	check("it rests where the scene puts it, free", saw.is_free() and not saw.is_cutting() and saw.tree() == null
			and saw.global_position.is_equal_approx(REST))
	await wait_seconds(1.0)
	check("and cuts nothing there", tree.log_progress() == 0.0 and other.log_progress() == 0.0)
	Sfx.reset()
	await _press()
	check("the press whacks", tree.hits() == 1 and Sfx.play_count(&"whack") == 1, "%d hits" % tree.hits())
	check("and puts the saw on the tree", saw.is_cutting() and not saw.is_free() and saw.tree() == tree
			and flat(saw.global_position - tree.global_position).length() < 1.0, "at %s" % saw.global_position)
	elf.global_position = Vector3(0, 0, 12)
	# The whole tree's time, from full: no whack to help.
	tree.reset()
	var each := tree.hits_per_log / saw.rate
	var started := Engine.get_physics_frames()
	for i in tree.logs_per_tree:
		await wait_seconds(each - LEEWAY)
		check("log %d isn't out early" % (i + 1), tree.logs_out() == i, "%d logs" % tree.logs_out())
		var out := await until(func() -> bool: return tree.logs_out() == i + 1, LEEWAY * 2.0)
		check("log %d comes after %.1f s more" % [i + 1, each], out and _logs().size() == i + 1,
				"%d loose" % _logs().size())
	var took := float(Engine.get_physics_frames() - started) / FPS
	check("a log every 5 s", absf(each - 5.0) < LEEWAY, "%.2f s" % each)
	check("the whole tree in %.0f s" % (each * tree.logs_per_tree), absf(took - each * tree.logs_per_tree) < LEEWAY,
			"%.2f s" % took)
	check("then it's a stump, and the saw is stopped by it, free", not tree.is_choppable() and saw.is_free()
			and not saw.is_cutting() and saw.tree() == tree
			and flat(saw.global_position - tree.global_position).length() < 1.0)
	check("it sounds once a log, and never as a whack", Sfx.play_count(&"saw_log") == tree.logs_per_tree
			and Sfx.play_count(&"whack") == 1, "%d and %d" % [Sfx.play_count(&"saw_log"), Sfx.play_count(&"whack")])
	check("quieter than a whack", Sfx.SOUNDS[&"saw_log"].db < Sfx.SOUNDS[&"whack"].db)


func _with_an_elf() -> void:
	await _build()
	var alone := tree.hits_per_log * tree.logs_per_tree / saw.rate
	var together := tree.hits_per_log * tree.logs_per_tree / (saw.rate + 1.0 / elf.chop().dial_time())
	elf.touch_use = true
	var frames := 0
	while tree.is_choppable() and frames < alone * FPS:
		await physics_frame
		frames += 1
	elf.touch_use = false
	var took := float(frames) / FPS
	check("with an elf chopping too it's sooner, by both their rates", not tree.is_choppable()
			and absf(took - together) < 0.7 and together < alone * 0.7,
			"%.1f s, for %.1f together and %.1f alone" % [took, together, alone])
	check("and gives no more logs", _logs().size() == tree.logs_per_tree, "%d logs" % _logs().size())


func _where_logs_land() -> void:
	for way: Vector3 in [Vector3.RIGHT, Vector3.FORWARD, Vector3.ZERO]:
		await _build()
		if way != Vector3.ZERO:
			var office := Node3D.new()
			office.position = way * 20.0
			office.add_to_group(&"post_office")
			world.add_child(office)
		saw.put_on(tree)
		await until(func() -> bool: return tree.logs_out() > 0, 10.0)
		var side := way if way != Vector3.ZERO else Vector3.BACK
		var at := flat(_logs()[0].global_position) if _logs().size() == 1 else Vector3.INF
		# The nearest free spot to there: never on the other side.
		check("with the post office %s a sawn log lands %s" % ["to %s" % way if way else "nowhere", side],
				(at - side * tree.log_toss).length() < 0.15, "at %s" % at)
	# An elf's own whack: beyond the trunk from it, whatever the saw does.
	await _build()
	saw.put_on(tree)
	saw.rate = 0.0
	tree.work(tree.hits_per_log - 1.0, STAND)
	await _press()
	check("a log from an elf's whack lands away from the elf", _logs().size() == 1
			and (flat(_logs()[0].global_position) - Vector3.FORWARD * tree.log_toss).length() < 0.15,
			"%d logs" % _logs().size())


func _second_tree() -> void:
	await _build()
	await _press()
	await _go_to(other)
	await _press()
	check("while it cuts, a press at another tree only chops", other.hits() == 1 and saw.tree() == tree
			and saw.is_cutting(), "%d hits" % other.hits())
	var before := other.hits()
	await until(func() -> bool: return not tree.is_choppable(), 30.0)
	await wait_seconds(1.0)
	check("done, it stays by its stump", saw.is_free() and saw.tree() == tree and other.hits() == before)
	await _press()
	check("and the next press moves it", saw.is_cutting() and saw.tree() == other
			and flat(saw.global_position - other.global_position).length() < 1.0, "at %s" % saw.global_position)
	# Not as far as a log, which would start the count again.
	await wait_seconds(1.5 / saw.rate)
	check("where it cuts", other.hits() == before + 2, "%d hits, from %d" % [other.hits(), before])


## The press that makes a stump doesn't put the saw on it.
func _press_that_fells() -> void:
	await _build()
	while tree.logs_out() < tree.logs_per_tree - 1:
		tree.work(1.0, STAND)
	tree.work(tree.hits_per_log - 1.0, STAND)
	await _press()
	check("a press that fells the tree leaves the saw at rest", not tree.is_choppable() and saw.tree() == null
			and saw.is_free())


## Only a press moves it, not the whacks of a hold that began while it was busy.
func _holding_on() -> void:
	await _build()
	saw.put_on(tree)
	await _go_to(other)
	elf.touch_use = true
	await wait_frames(4)
	while tree.is_choppable():
		tree.work(1.0, STAND)
	var before := other.hits()
	await wait_seconds(elf.chop().dial_time() * 1.5)
	check("a hold at another tree doesn't fetch it once it's free", saw.is_free() and saw.tree() == tree
			and other.hits() > before, "%d hits, then %d" % [before, other.hits()])
	elf.touch_use = false


func _within_the_cooldown() -> void:
	await _build()
	elf._whack_cooldown_left = elf.whack_cooldown
	await _press()
	check("a press too soon to whack still puts it on", saw.tree() == tree and saw.is_cutting()
			and tree.hits() == 0, "%d hits" % tree.hits())


func _carrier() -> void:
	await _build()
	var item := ItemBin.make_item(load(LOG) as DeliveryItem, load(PACKAGE_SCENE) as PackedScene, 0.0)
	world.add_child(item)
	elf._pick_up(item)
	await wait_frames(2)
	await _press()
	check("a carrier's Use leaves it at rest", saw.tree() == null and saw.is_free() and not elf.is_carrying())


func _stump_grows_back() -> void:
	await _build()
	tree.regrow_time = 1.0
	saw.put_on(tree)
	while tree.is_choppable():
		tree.work(1.0, STAND)
	check("free the moment an elf fells its tree", saw.is_free())
	var back := await until(tree.is_choppable, tree.regrow_time + 0.5)
	await wait_seconds(2.0)
	check("it stays stopped when its stump grows back", back and saw.is_free() and saw.tree() == tree
			and tree.log_progress() == 0.0, "%.2f of a log" % tree.log_progress())
	await _press()
	check("and a press at that tree starts it again", saw.is_cutting() and saw.tree() == tree)


func _countdown() -> void:
	await _build()
	var day := await _add_day()
	await _press()
	await wait_seconds(0.5)
	check("setup: put on in the countdown, and cutting", day.state == Day.State.COUNTDOWN and tree.log_progress() > 0.0,
			"state %d" % day.state)
	day.start_now()
	check("\"Go!\" fills its tree up", tree.log_progress() == 0.0 and tree.logs_out() == 0)
	await wait_seconds(1.0)
	check("and it's still on it, cutting", saw.is_cutting() and saw.tree() == tree
			and absf(tree.log_progress() - saw.rate / tree.hits_per_log) < 0.03, "%.2f of a log" % tree.log_progress())


func _countdown_stump() -> void:
	await _build()
	var day := await _add_day()
	saw.put_on(tree)
	while tree.is_choppable():
		tree.work(1.0, STAND)
	await wait_seconds(0.2)
	check("setup: a stump in the countdown, with the saw stopped", day.state == Day.State.COUNTDOWN and saw.is_free())
	day.start_now()
	await wait_seconds(1.0)
	check("\"Go!\" has it cut that tree again", saw.is_cutting() and saw.tree() == tree and tree.log_progress() > 0.0)


## What happens to a tree it has left is nothing to it.
func _moved_before_go() -> void:
	await _build()
	saw.put_on(tree)
	while tree.is_choppable():
		tree.work(1.0, STAND)
	saw.put_on(other)
	other.regrow_time = 0.3
	while other.is_choppable():
		other.work(1.0, STAND)
	await wait_seconds(0.5)
	check("setup: stopped by a tree that has grown back", other.is_choppable() and saw.is_free())
	tree.reset()
	await wait_seconds(0.5)
	check("a tree it has left being filled up doesn't start it", saw.is_free() and saw.tree() == other
			and tree.log_progress() == 0.0 and other.log_progress() == 0.0)


func _old_tree() -> void:
	await _build()
	other.free()
	tree.set_todays_jobs([SideJob.OLD_TREE])
	await wait_frames(2)
	check("setup: it's the old tree", tree.old_tree() != null and elf.use_target() == tree)
	await _press()
	check("a press at the old tree only whacks", tree.hits() == 1 and saw.tree() == null and saw.is_free()
			and not saw.put_on(tree), "%d hits" % tree.hits())
	tree.set_todays_jobs([])
	await wait_frames(2)
	saw.put_on(tree)
	check("setup: on an ordinary tree", saw.is_cutting())
	tree.set_todays_jobs([SideJob.OLD_TREE])
	check("a tree that becomes the old one frees it at once", saw.is_free())
	await wait_seconds(1.0)
	check("and it's back at rest, with the old tree unharmed", saw.tree() == null and tree.hits() == 0
			and saw.global_position.is_equal_approx(REST), "at %s, %d hits" % [saw.global_position, tree.hits()])


func _tree_gone() -> void:
	await _build()
	saw.put_on(tree)
	await wait_frames(2)
	tree.free()
	check("with its tree gone it's free", saw.is_free() and saw.tree() == null)
	await wait_frames(3)
	check("and back at rest", saw.global_position.is_equal_approx(REST))
	check("ready for another", saw.put_on(other) and saw.is_cutting())


func _no_saw() -> void:
	await _build()
	saw.free()
	await _press()
	check("with no saw a press whacks", tree.hits() == 1, "%d hits" % tree.hits())
	await wait_seconds(2.0)
	check("and nothing goes on by itself", is_equal_approx(tree.log_progress(), 1.0 / tree.hits_per_log),
			"%.2f of a log" % tree.log_progress())


func _no_body() -> void:
	await _build()
	check("nothing can bump into it", saw.find_children("*", "CollisionObject3D", true, false).is_empty()
			and saw.find_children("*", "CSGShape3D", true, false).is_empty())
	check("it can be seen", saw.get_node("Model").find_children("*", "MeshInstance3D", true, false).size() > 0)


## The SawModel leans on its block, hops to a tree and slides there, and lies still by the
## stump. The block stays behind.
func _look() -> void:
	await _build()
	var model := saw.get_node(^"Model") as SawModel
	var block := model.get_node(^"Block") as Node3D
	var leaning := model.saw_place()
	check("look: at rest it leans on the block", flat(leaning - REST).length() < 0.8 and not model.is_sliding())
	saw.put_on(tree)
	await wait_seconds(model.hop_time * 0.5)
	var there := tree.global_position + saw.cut_offset
	check("look: half way it's in the air between", model.saw_place().y > 0.8
			and flat(model.saw_place() - there).length() > 0.1 and not model.is_sliding(), "at %s" % model.saw_place())
	await wait_seconds(model.hop_time * 0.5 + 0.1)
	check("look: then on the tree, sliding", model.is_sliding() and flat(model.saw_place() - there).length() < 0.5,
			"at %s" % model.saw_place())
	var before := model.saw_place()
	await wait_frames(5)
	check("look: to and fro", absf(model.saw_place().x - before.x) > 0.01)
	check("look: the block stays", block.global_position.is_equal_approx(REST), "at %s" % block.global_position)
	while tree.is_choppable():
		tree.chop(STAND)
	await wait_frames(3)
	before = model.saw_place()
	await wait_frames(5)
	check("look: by the stump it's still", not model.is_sliding() and model.saw_place() == before)


## Whether any of its models, the block's too, can be seen.
func _shows_any() -> bool:
	return _parts().any(func(part: MeshInstance3D) -> bool: return part.is_visible_in_tree())


## Whether the saw and the block can both be seen.
func _shows_all() -> bool:
	for part_name: String in ["Saw", "Block"]:
		if not (saw.get_node("Model/" + part_name) as Node3D).is_visible_in_tree():
			return false
	return _shows_any()


func _parts() -> Array[Node]:
	return saw.find_children("*", "MeshInstance3D", true, false)


## A fresh world: a saw at REST, switched on or as its scene has it, two trees, and an elf
## at the first one, facing it.
func _build(switched_on := true) -> void:
	if world:
		world.free()
	world = make_world()
	tree = add_scene(TREE_SCENE, Vector3.ZERO, world) as ChoppableTree
	other = add_scene(TREE_SCENE, OTHER, world) as ChoppableTree
	saw = add_scene(SAW_SCENE, REST, world) as TreeSaw
	if switched_on:
		saw.active = true
	elf = add_scene(ELF_SCENE, STAND, world) as Elf
	await wait_frames(3)


## A Day in its countdown, which fills the trees up at "Go!".
func _add_day() -> Day:
	var day := Day.new()
	world.add_child(day)
	await wait_frames(2)
	return day


func _go_to(target: ChoppableTree) -> void:
	elf.global_position = target.global_position + STAND
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0
	await wait_seconds(elf.whack_cooldown)


## A tap of Use.
func _press() -> void:
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	await wait_frames(2)


## The loose logs lying about.
func _logs() -> Array[Package]:
	var found: Array[Package] = []
	for node in get_nodes_in_group(&"packages"):
		var package := node as Package
		if package and not package.in_arms and package.item == load(LOG):
			found.append(package)
	return found
