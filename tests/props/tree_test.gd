extends GameTest
## The choppable tree and its logs, by taps of Use (holding it: tests/elf/hold_chop_test.gd).
## hits_per_log presses drop one log,
## log_toss beyond the trunk; it's loose and unpacked, and Grab beside it, not
## walking over it, puts it in the hands. All a tree's logs, chopped from one
## place, lie clear of each other. (By a box: tests/elf/gather_box_test.gd.) After logs_per_tree logs the tree is a
## stump, which a press and Use's marker ignore, until regrow_time later.
## One past chop_range, though within whack_range, is neither outlined nor chopped.
## A second tap spoils the first one's dial (tests/elf/chop_beat_test.gd), a carrier's press leaves the tree alone, and a
## beetle in reach is whacked first. The day's start makes every tree full.
## A strong hit counts as several whacks, but never gives two logs. The
## pine it shows (PineModel) can be outlined and shares its meshes. Builds its own world: a floor
## and an elf (no camera, so up is -Z), with a fresh tree for each part. The
## presses are driven with touch_use, the walking with keys.

const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const LOG := "res://data/items/log.tres"
## Where the elf stands to chop a tree at the origin, facing it (-Z).
const STAND := Vector3(0, 0, 1.1)
## Shortened so the test doesn't wait out the real one.
const REGROW := 1.0
## Whacks a strong hit counts as.
const STRONG := 3

var world: Node3D
var elf: Elf
var tree: ChoppableTree


func run() -> void:
	world = make_world()
	elf = add_scene(ELF_SCENE, STAND, world) as Elf
	await wait_frames(3)
	await _pine()
	_default_pine()
	_slim_crown()
	await _every_side()
	await _reach_edge()
	await _first_log()
	await _stump_and_regrow()
	await _cooldown()
	await _beetle_first()
	await _carrier()
	await _day_start()
	await _work()
	await _strong_hits()


## The pine's trunk, crown and notch are parts an outline finds, share their meshes with
## other trees', follow the exports, and tip with the tree without turning.
func _pine() -> void:
	await _reset()
	var pine := tree.get_node("Full") as PineModel
	var parts := _pine_parts(pine)
	check("a pine is three visible meshes, not internal and with no owner", parts.size() == 3
			and pine.get_child_count() == 3 and parts.all(func(part: MeshInstance3D) -> bool:
				return part.is_visible_in_tree() and part.mesh != null and part.owner == null),
			"%d parts" % parts.size())
	check("setup: the elf's Use is for the tree", elf.use_target() == tree)
	check("an elf in reach outlines them all", elf.outline().shown_count() >= 3, "%d outlined" % elf.outline().shown_count())
	if parts.size() != 3:
		return
	var crown := pine.get_node("Crown") as MeshInstance3D
	var top := crown.position.y + crown.mesh.get_aabb().end.y
	check("it's as tall as height", absf(top - pine.height) < 0.01, "%.2f m" % top)

	var other := add_scene(TREE_SCENE, Vector3(8, 0, 1), world) as ChoppableTree
	var other_crown := other.get_node("Full/Crown") as MeshInstance3D
	check("two trees share one crown mesh", other_crown.mesh == crown.mesh)
	check("but are turned differently", absf(angle_difference(crown.rotation.y, other_crown.rotation.y)) > 0.1,
			"%.2f and %.2f" % [crown.rotation.y, other_crown.rotation.y])

	# Only the tree tips: the crown keeps its turn on it.
	var turned := other_crown.basis
	var upright := other_crown.global_basis.y
	other.chop(other.position + Vector3.BACK)
	await wait_seconds(other.shake_time * 0.15)
	var tipped := other_crown.global_basis.y.angle_to(upright)
	check("the crown tips with the shake and keeps its turn", tipped > 0.001 and other_crown.basis.is_equal_approx(turned),
			"tipped %.1f degrees" % rad_to_deg(tipped))

	var other_pine := other.get_node("Full") as PineModel
	other_pine.height = pine.height * 2.0
	other_pine.crown_color = Color.RED
	var new_top := other_crown.position.y + other_crown.mesh.get_aabb().end.y
	var material := other_crown.material_override as ShaderMaterial
	check("changing its exports changes the pine", absf(new_top - other_pine.height) < 0.01
			and material.get_shader_parameter(&"base_color") == Color.RED and other_pine.get_child_count() == 3,
			"%.2f m, %d parts" % [new_top, other_pine.get_child_count()])
	check("and not the others", crown.mesh != other_crown.mesh
			and absf(crown.position.y + crown.mesh.get_aabb().end.y - pine.height) < 0.01)
	other.free()


## With its default exports a pine is the one it always was. The numbers are
## written out, so a changed default fails.
func _default_pine() -> void:
	var pine := PineModel.new()
	pine.position = Vector3(8, 0, 1)
	world.add_child(pine)
	var trunk := pine.get_node("Trunk") as MeshInstance3D
	var crown := pine.get_node("Crown") as MeshInstance3D
	check("a default pine has only a trunk and a crown", pine.get_child_count() == 2, "%d parts" % pine.get_child_count())
	check("a default pine's trunk is the same as ever", _same_mesh(trunk.mesh, ToyMesh.trunk(0.8, 0.98 * 0.37))
			and trunk.transform.is_equal_approx(Transform3D.IDENTITY), "%s" % trunk.mesh.get_aabb())
	check("and its crown", _same_mesh(crown.mesh, ToyMesh.pine(2.0, 0.98, 3))
			and crown.position.is_equal_approx(Vector3.UP * 0.5) and crown.basis.y.is_equal_approx(Vector3.UP),
			"%s at %s" % [crown.mesh.get_aabb(), crown.position])
	pine.notch = true
	var had := pine.get_child_count()
	pine.notch = false
	check("notch adds a part, and takes it away again", had == 3 and pine.get_child_count() == 2,
			"%d, then %d" % [had, pine.get_child_count()])
	pine.free()


## Whether two meshes have the same vertices.
func _same_mesh(a: Mesh, b: Mesh) -> bool:
	var ours: PackedVector3Array = a.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var theirs: PackedVector3Array = b.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if ours.size() != theirs.size():
		return false
	for i in ours.size():
		if not ours[i].is_equal_approx(theirs[i]):
			return false
	return true


## The tree's crown starts at crown_base, is no wider than radius and leans a
## little, and the notch shows on the trunk below it.
func _slim_crown() -> void:
	var pine := tree.get_node("Full") as PineModel
	var crown := pine.get_node("Crown") as MeshInstance3D
	var bounds := crown.mesh.get_aabb()
	check("the crown starts at crown_base", absf(crown.position.y + bounds.position.y - pine.crown_base) < 0.01,
			"%.2f m, for %.2f" % [crown.position.y + bounds.position.y, pine.crown_base])
	var widest := maxf(bounds.end.x, maxf(bounds.end.z, -minf(bounds.position.x, bounds.position.z)))
	check("and is no wider than radius", widest <= pine.radius * (1.0 + ToyMesh.PINE_LUMP) + 0.001
			and widest > pine.radius * 0.9, "%.2f m, for %.2f" % [widest, pine.radius])
	var leans := rad_to_deg(crown.basis.y.angle_to(Vector3.UP))
	check("it leans, by lean at most", pine.lean > 0.0 and leans > pine.lean * 0.6 and leans < pine.lean + 0.01,
			"%.1f degrees" % leans)
	var notch := (pine.get_node("Notch") as MeshInstance3D).mesh.get_aabb()
	check("the notch is under the crown", notch.position.y > 0.0 and notch.end.y < pine.crown_base,
			"%.2f to %.2f m" % [notch.position.y, notch.end.y])
	var shape := (tree.get_node("Body/TrunkShape") as CollisionShape3D).shape as CylinderShape3D
	var stump := (tree.get_node("Body/StumpShape") as CollisionShape3D).shape as CylinderShape3D
	check("the trunk is inside its collision, which the stump's matches", shape.radius == stump.radius
			and (pine.get_node("Trunk") as MeshInstance3D).mesh.get_aabb().end.x <= shape.radius,
			"%.2f and %.2f m" % [shape.radius, stump.radius])


## From all round it, an elf right up against the trunk outlines the tree and
## its press chops it.
func _every_side() -> void:
	for side in 8:
		await _reset()
		var angle := TAU * side / 8.0
		elf.global_position = Vector3(sin(angle), 0.0, cos(angle)) * STAND.z
		elf.rotation.y = angle
		# Straight at the trunk until it stops the elf.
		for frame in 30:
			elf.move_and_collide(elf.global_basis * Vector3.FORWARD * 0.03)
		await wait_frames(2)
		var gap := flat(elf.global_position).length()
		var outlined := elf.outline().shown_count()
		await _press()
		check("from %d degrees an elf at the trunk outlines and chops it" % (side * 45), outlined >= 3
				and tree.hits() == 1 and gap < STAND.z - 0.05,
				"%d outlined, %d hits, from %.2f m" % [outlined, tree.hits(), gap])


## A tree just inside chop_range is outlined and chopped; one past it isn't,
## even where a beetle would be whacked.
func _reach_edge() -> void:
	await _reset()
	elf.global_position = Vector3(0, 0, elf.chop_range - 0.1)
	await wait_frames(2)
	check("a tree inside chop_range is outlined", elf.outline().targets().has(tree), "%s" % [elf.outline().targets()])
	await _press()
	check("and a press chops it", tree.hits() == 1, "%d hits" % tree.hits())
	await _reset()
	var far := elf.chop_range + 0.3
	elf.global_position = Vector3(0, 0, far)
	await wait_frames(2)
	check("setup: %.1f m is past chop_range but in whack_range" % far, far < elf.whack_range,
			"whack_range %.2f" % elf.whack_range)
	check("a tree there isn't outlined", elf.outline().targets().is_empty(), "%s" % [elf.outline().targets()])
	await _press()
	check("and a press doesn't chop it", tree.hits() == 0, "%d hits" % tree.hits())


## The meshes among [param pine]'s ordinary (not internal) children.
func _pine_parts(pine: PineModel) -> Array[MeshInstance3D]:
	var parts: Array[MeshInstance3D] = []
	for child in pine.get_children():
		if child is MeshInstance3D:
			parts.append(child)
	return parts


## The presses before hits_per_log drop nothing, that one a log, beyond the trunk; walking over
## it does nothing and Grab carries it.
func _first_log() -> void:
	await _reset()
	check("the marker shows over a tree in reach", elf.shown_use_target() == tree,
			"over %s" % elf.shown_use_target())
	var full := tree.get_node("Full") as Node3D
	for i in tree.hits_per_log - 1:
		_stand()
		await _press()
		var tipped := 0.0
		for frame in ceili(tree.shake_time * FPS):
			tipped = maxf(tipped, full.basis.y.angle_to(Vector3.UP))
			await wait_frames(1)
		check("press %d shakes the tree, which ends upright" % (i + 1), tipped > deg_to_rad(tree.shake_degrees * 0.2)
				and full.basis.y.angle_to(Vector3.UP) < 0.001, "%.1f degrees" % rad_to_deg(tipped))
		# Until its dial is over: each press is a first one.
		await wait_seconds(elf.chop().dial_time())
	check("the presses before the last drop nothing", _logs().is_empty() and tree.hits() == tree.hits_per_log - 1,
			"%d logs, %d hits" % [_logs().size(), tree.hits()])
	_stand()
	await _press()
	var logs := _logs()
	check("press %d drops one log" % tree.hits_per_log, logs.size() == 1, "%d logs" % logs.size())
	if logs.size() != 1:
		return
	var dropped := logs[0]
	var mesh := dropped.get_node("Mesh") as Node3D
	check("it hops out of the trunk", mesh.global_position.y > dropped.global_position.y + 0.1,
			"at %s" % mesh.global_position)
	await wait_seconds(1.0)
	var rest := flat(dropped.global_position)
	check("it comes to rest log_toss from the trunk, on the far side from the elf",
			(rest - Vector3.FORWARD * tree.log_toss).length() < 0.15 and mesh.position.length() < 0.001,
			"at %s" % rest)
	check("it's a loose unpacked log that never ages", dropped.item == load(LOG)
			and not dropped.packed and dropped.lifetime == 0.0
			and dropped.loose_time() > 0.0)
	elf.global_position = rest + Vector3.FORWARD * 1.3
	await wait_frames(2)
	check("setup: out of reach, the hands are empty", not elf.is_carrying())
	_key(KEY_S, true)
	var over := await until(func() -> bool:
		return flat(dropped.global_position - elf.global_position).length() < 0.2, 1.5)
	_key(KEY_S, false)
	await wait_frames(5)
	check("walking over it picks nothing up", over and not elf.is_carrying(),
			"over it %s, carrying %s" % [over, elf.carried_package()])
	await _grab()
	check("Grab puts it in the hands", elf.carried_package() == dropped, "carrying %s" % elf.carried_package())


## logs_per_tree logs make it a stump: no target, no marker, presses swing at
## nothing. regrow_time later it's a tree.
func _stump_and_regrow() -> void:
	await _reset()
	tree.regrow_time = 1000.0
	check("setup: a ray at 0.7 m hits the trunk", _blocked_at(0.7))
	for i in tree.hits_per_log * tree.logs_per_tree:
		check("still a tree before press %d" % (i + 1), tree.is_choppable())
		await _chop()
	check("after logs_per_tree logs it's a stump", not tree.is_choppable() and _logs().size() == tree.logs_per_tree,
			"%d logs" % _logs().size())
	await wait_seconds(1.0)
	var closest := INF
	var logs := _logs()
	for i in logs.size():
		for k in i:
			closest = minf(closest, flat(logs[i].global_position - logs[k].global_position).length())
	check("its logs lie clear of each other", logs.size() > 1 and closest >= elf.set_down_spacing - 0.05,
			"%.2f m apart" % closest)
	check("the stump shows, not the tree", (tree.get_node("Stump") as Node3D).visible
			and not (tree.get_node("Full") as Node3D).visible)
	_stand()
	await wait_frames(2)
	check("no target or marker over a stump", elf.use_target() == null and elf.shown_use_target() == null,
			"target %s" % elf.use_target())
	await _press()
	check("a press at a stump doesn't count", tree.hits() == 0 and _logs().size() == tree.logs_per_tree
			and not tree.is_choppable(), "%d hits, %d logs" % [tree.hits(), _logs().size()])
	check("nothing solid is left above the stump", not _blocked_at(0.7) and _blocked_at(0.15))
	_stand()
	_key(KEY_W, true)
	await wait_seconds(1.0)
	_key(KEY_W, false)
	check("the stump still stops an elf walking at it", elf.global_position.z > 0.3, "at %s" % elf.global_position)
	# Fell it again with a short regrow_time, to time the growing back.
	await _reset()
	tree.regrow_time = REGROW
	for i in tree.hits_per_log * tree.logs_per_tree:
		tree.chop(STAND)
	await wait_seconds(REGROW * 0.8)
	check("still a stump just before regrow_time", not tree.is_choppable())
	var grown := await until(tree.is_choppable, REGROW * 0.2 + 0.1)
	check("regrow_time later it's a tree again", grown and (tree.get_node("Full") as Node3D).visible)
	await wait_frames(2)
	check("and its trunk is solid again", _blocked_at(0.7))
	await _chop()
	check("and a press chops it again", tree.hits() == 1, "%d hits" % tree.hits())


## A second tap too soon does nothing at once, and nor does one past whack_cooldown: the hit
## comes as the dial ends.
func _cooldown() -> void:
	await _reset()
	await _press()
	_stand()
	await _press()
	check("a second tap too soon leaves the tree alone", tree.hits() == 1, "%d hits" % tree.hits())
	await wait_seconds(elf.whack_cooldown)
	_stand()
	await _press()
	check("and so does one past whack_cooldown", tree.hits() == 1 and elf._whack_cooldown_left == 0.0,
			"%d hits" % tree.hits())
	await wait_seconds(elf.chop().dial_time() - elf.whack_cooldown)
	check("the hit comes as the dial ends", tree.hits() == 2, "%d hits" % tree.hits())


## A tree and, further off, a beetle, both in reach: the press whacks the
## beetle.
func _beetle_first() -> void:
	await _reset()
	var pest := add_scene(PEST_SCENE, STAND + Vector3(-0.6, 0, -1.2), world) as Pest
	# One hit beats it: how many it takes is pest_health_test.gd's.
	pest.max_health = 1
	pest.start(PackedVector3Array([pest.position]), PackedVector3Array())
	pest.set_physics_process(false)
	await wait_frames(2)
	check("setup: the tree is in reach, and nearer", elf._reach.chop_target() == tree
			and flat(tree.global_position - elf.global_position).length()
			< flat(pest.global_position - elf.global_position).length())
	check("the target is the beetle", elf.use_target() == pest, "target %s" % elf.use_target())
	await _press()
	check("the press whacks the beetle, not the tree", pest.state() == Pest.State.DOWN and tree.hits() == 0,
			"state %d, %d hits" % [pest.state(), tree.hits()])
	pest.free()


## A carrier at a tree in reach: Use throws its item and doesn't chop, and Grab
## sets the item down.
func _carrier() -> void:
	await _reset()
	check("setup: empty-handed, the tree is the target", elf.use_target() == tree)
	_give(LAMP)
	await wait_frames(2)
	check("no target for a carrier", elf.shown_use_target() == null, "target %s" % elf.shown_use_target())
	await _press()
	check("a carrier's Use throws the item, with no chop", tree.hits() == 0 and not elf.is_carrying(),
			"%d hits, carrying %s" % [tree.hits(), elf.is_carrying()])
	await _reset()
	_give(LAMP)
	await wait_frames(2)
	await _grab()
	check("a carrier's Grab sets the item down, with no chop", tree.hits() == 0 and not elf.is_carrying(),
			"%d hits, carrying %s" % [tree.hits(), elf.is_carrying()])


## A half-chopped tree and a stump are both full at the day's start, and the
## stump's old regrow doesn't come later.
func _day_start() -> void:
	await _reset()
	var stump := add_scene(TREE_SCENE, Vector3(8, 0, 0), world) as ChoppableTree
	stump.regrow_time = REGROW
	for i in stump.hits_per_log * stump.logs_per_tree:
		stump.chop(STAND)
	for i in tree.hits_per_log + 1:
		tree.chop(STAND)
	check("setup: a stump, and a tree one log and one whack in", not stump.is_choppable() and tree.hits() == 1)
	var day := Day.new()
	world.add_child(day)
	day.start_now()
	check("the day's start grows the stump back", stump.is_choppable())
	check("and clears the other's whacks", tree.hits() == 0, "%d hits" % tree.hits())
	stump.chop(STAND)
	await wait_seconds(REGROW + 0.2)
	check("the stump's old regrow is cancelled", stump.hits() == 1, "%d hits" % stump.hits())
	var given := 0
	while tree.is_choppable() and given < 100:
		tree.chop(STAND)
		given += 1
	check("the half-chopped tree has all its logs again", given == tree.hits_per_log * tree.logs_per_tree,
			"%d whacks to a stump" % given)
	day.free()
	stump.free()


## Work in small bits adds up with whacks to the same log, what's over counts towards the
## next one, and only a whack shakes the tree or sounds. Only reset() emits refilled.
func _work() -> void:
	await _reset()
	Sfx.reset()
	var refills := [0]
	tree.refilled.connect(func() -> void: refills[0] += 1)
	for i in 10:
		tree.work(0.1, STAND)
	check("ten tenths are one whack's worth", tree.hits() == 1 and tree.logs_out() == 0, "%d hits" % tree.hits())
	check("work doesn't shake the tree or sound", tree._shake_left == 0.0 and Sfx.play_count(&"whack") == 0)
	tree.work(0.5, STAND)
	check("log_progress is the share of a log", is_equal_approx(tree.log_progress(), 1.5 / tree.hits_per_log),
			"%.3f" % tree.log_progress())
	for i in tree.hits_per_log - 2:
		check("no log before whack %d on top" % (i + 1), tree.chop(STAND) == null)
	check("the last whack on top of it gives the log", tree.chop(STAND) != null and tree.logs_out() == 1)
	check("and what's over stays for the next", is_equal_approx(tree.log_progress(), 0.5 / tree.hits_per_log),
			"%.3f" % tree.log_progress())
	tree.regrow_time = 0.2
	while tree.is_choppable():
		tree.work(1.0, STAND)
	check("a stump has given all its logs and takes no work", tree.logs_out() == tree.logs_per_tree
			and tree.work(100.0, STAND) == null and tree.log_progress() == 0.0)
	await wait_seconds(0.4)
	check("growing back isn't a refill", tree.is_choppable() and refills[0] == 0, "%d" % refills[0])
	tree.reset()
	check("reset() is", refills[0] == 1, "%d" % refills[0])


## A hit of STRONG counts as that many whacks, with what's over counting for the next log,
## and one far too strong still gives only one. With the sharp axe every one gives a log,
## whatever's left over from before.
func _strong_hits() -> void:
	await _reset()
	check("setup: a log takes more than a strong hit", tree.hits_per_log > STRONG)
	check("a strong hit counts as %d whacks" % STRONG, tree.chop(STAND, null, STRONG) == null
			and tree.hits() == STRONG, "%d hits" % tree.hits())
	var whole := tree.chop(STAND, null, STRONG)
	check("a second gives one log, and what's over counts for the next", whole != null and tree.logs_out() == 1
			and tree.hits() == STRONG * 2 - tree.hits_per_log, "%d logs, %d hits" % [tree.logs_out(), tree.hits()])
	tree.reset()
	var huge := tree.chop(STAND, null, tree.hits_per_log * 2)
	check("no hit gives two logs", huge != null and tree.logs_out() == 1, "%d logs" % tree.logs_out())
	tree.reset()
	var presses := 1
	tree.chop(STAND)
	while tree.is_choppable() and presses < 100:
		tree.chop(STAND, null, STRONG)
		presses += 1
	var needs := 1 + ceili(float(tree.hits_per_log * tree.logs_per_tree - 1) / STRONG)
	check("a whack and then strong hits take %d for the tree" % needs, presses == needs, "%d" % presses)
	# As RunBoosts has it.
	tree.hits_per_log = roundi(tree.hits_per_log * Shop.upgrade(&"sharp_axe").amount)
	for before: float in [0.0, 0.4, 1.0, tree.hits_per_log - 0.1]:
		tree.reset()
		tree.work(before, STAND)
		var logs: Array[int] = []
		while tree.is_choppable() and logs.size() < 100:
			tree.chop(STAND, null, STRONG)
			logs.append(tree.logs_out())
		check("with the sharp axe every strong hit gives one log, after %.1f whacks" % before,
				logs == Array(range(1, tree.logs_per_tree + 1), TYPE_INT, &"", null), str(logs))


## A fresh tree at the origin, no packages, and the elf empty-handed at STAND
## facing it, out of any cooldown.
func _reset() -> void:
	if elf.is_carrying():
		elf.carried_package().free()
	for package in get_nodes_in_group(&"packages"):
		package.free()
	if tree:
		tree.free()
	tree = add_scene(TREE_SCENE, Vector3.ZERO, world) as ChoppableTree
	await wait_seconds(elf.whack_cooldown + 0.1)
	_stand()
	await wait_frames(2)


func _stand() -> void:
	elf.global_position = STAND
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0


## A press from STAND (each swing hops the elf ahead), and its dial until that's over.
func _chop() -> void:
	_stand()
	await _press()
	await wait_seconds(elf.chop().dial_time())


## A tap of Grab.
func _grab() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)


## A tap of Use.
func _press() -> void:
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	await wait_frames(2)


## Puts a new unpacked item in the elf's arms.
func _give(path: String) -> Package:
	var package := ItemBin.make_item(load(path) as DeliveryItem, load(PACKAGE_SCENE) as PackedScene, 0.0)
	world.add_child(package)
	elf._pick_up(package)
	return package


## Whether a level ray through the tree's middle, [param height] up, hits the world.
func _blocked_at(height: float) -> bool:
	var query := PhysicsRayQueryParameters3D.create(Vector3(-1, height, 0), Vector3(1, height, 0), 1)
	return not world.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## The logs lying about or flying.
func _logs() -> Array[Package]:
	var found: Array[Package] = []
	for node in get_nodes_in_group(&"packages"):
		var package := node as Package
		if package and package.item == load(LOG):
			found.append(package)
	return found


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
