extends GameTest
## The fight and raider sounds (Sfx), each on its own event: a beetle or the guard
## spotting an elf and rearing up, hits that count and presses that come too soon,
## a beaten beetle, lost hearts, and the raider's warning and grab.
##
## Each part resets Sfx just before what it checks, so its gaps never hide a sound
## that shouldn't have played, and _heard() lists everything since.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const GUARD_SCENE := "res://entities/hazards/pest/guard.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
## Where the beetle to whack stands from the elf: inside whack_range.
const AHEAD := Vector3(0, 0, -1.2)

var world: Node3D
var elf: Elf
var pest: Pest


func run() -> void:
	await wait_frames(1)
	world = make_world()
	await _spots_and_lunges(PEST_SCENE)
	await _spots_and_lunges(GUARD_SCENE)
	await _whacks()
	await _throws()
	await _other_hits()
	await _hearts()
	await _raider()


## One screech on spotting the elf, then one wind-up for each lunge. The lunges take
## no hearts, so the elf stays a target.
func _spots_and_lunges(path: String) -> void:
	var what := path.get_file().get_basename()
	await _setup(path, Vector3.ZERO)
	pest.lunge_damage = 0
	elf.global_position = Vector3.BACK * (pest.lunge_range + pest.spot_range) * 0.5
	Sfx.reset()
	var chasing := await until(func() -> bool: return pest.state() == Pest.State.CHASING, pest.alert_time + 1.0)
	check("%s: spotting an elf screeches once" % what, chasing and _heard() == {&"beetle_alert": 1}, "%s" % _heard())
	for lunge: int in [1, 2]:
		var lunged := await until(func() -> bool: return pest.state() == Pest.State.LUNGING, 8.0)
		check("%s: %d wind-up sounds by lunge %d" % [what, lunge, lunge], lunged
				and Sfx.play_count(&"beetle_windup") == lunge, "lunged %s, %s" % [lunged, _heard()])
		await until(func() -> bool: return pest.state() != Pest.State.LUNGING, 2.0)


## Real presses of Use on a beetle that doesn't move and takes two hits.
func _whacks() -> void:
	await _setup(PEST_SCENE, AHEAD)
	pest.max_health = 2
	pest.start(PackedVector3Array(), PackedVector3Array(), true)
	pest.set_physics_process(false)
	pest.global_position = AHEAD
	await wait_frames(2)
	Sfx.reset()
	await _press()
	check("a whack that counts", pest.health() == 1 and _heard() == {&"whack": 1}, "%s" % _heard())
	_stand()
	Sfx.reset()
	await _press()
	check("a press within whack_cooldown is silent", elf.use_presses == 2 and _heard().is_empty(), "%s" % _heard())
	await wait_seconds(elf.whack_cooldown)
	_stand()
	Sfx.reset()
	await _press()
	check("one while the ring fills is only too early", pest.health() == 1 and not elf.whack().is_ready()
			and _heard() == {&"whack_early": 1}, "%s" % _heard())
	await until(elf.whack().is_ready, elf.whack().recharge_time * 2.0)
	_stand()
	Sfx.reset()
	await _press()
	check("the last hit is a whack, and it dies", pest.state() == Pest.State.DOWN
			and _heard() == {&"whack": 1, &"beetle_dies": 1}, "%s" % _heard())
	Sfx.reset()
	pest.take_hit(Vector3.FORWARD, true)
	check("hitting one that's down is silent", _heard().is_empty(), "%s" % _heard())
	pest.global_position = Vector3(20, 0, 0)
	await until(elf.whack().is_ready, elf.whack().recharge_time * 2.0)
	_stand()
	Sfx.reset()
	await _press()
	check("swinging at nothing is only a miss", elf.use_presses == 5 and _heard() == {&"whack_miss": 1}, "%s" % _heard())


## A thrown package that hurts a beetle.
func _throws() -> void:
	await _setup(PEST_SCENE, Vector3.ZERO)
	elf.global_position = Vector3(30, 0, 0)
	Sfx.reset()
	await _throw_at(pest)
	check("a throw that counts is one whack", pest.health() == pest.max_health - 1 and _heard() == {&"whack": 1},
			"health %d, %s" % [pest.health(), _heard()])


## The same sound for anything else hit: a tree, but not its stump, and someone a
## box knocks over.
func _other_hits() -> void:
	await _setup(PEST_SCENE, Vector3(30, 0, 0))
	var tree := add_scene(TREE_SCENE, Vector3(0, 0, -1.1), world) as ChoppableTree
	tree.logs_per_tree = 1
	tree.hits_per_log = 1
	await wait_frames(2)
	_stand()
	Sfx.reset()
	await _press()
	check("chopping a tree is a whack, not a miss", not tree.is_choppable() and Sfx.play_count(&"whack") == 1
			and Sfx.play_count(&"whack_miss") == 0, "%s" % _heard())
	Sfx.reset()
	tree.chop(Vector3.ZERO)
	check("a stump is silent", _heard().is_empty(), "%s" % _heard())
	tree.free()
	var someone := add_scene(CHARACTER_SCENE, Vector3(10, 0, 0), world) as Character
	await wait_frames(2)
	Sfx.reset()
	var box := add_scene(PACKAGE_SCENE, Vector3.ZERO, world) as Package
	box.launch(someone.global_position + Vector3(0, 0.8, 1.0), Vector3(0, 0.5, -10.0))
	var hit := await until(func() -> bool: return someone.state == Character.State.DOWN, 0.5)
	check("a box knocking someone over is a whack", hit and _heard() == {&"whack": 1}, "hit %s, %s" % [hit, _heard()])
	someone.free()


## Hearts lost one at a time, down to none.
func _hearts() -> void:
	await _setup(PEST_SCENE, Vector3(30, 0, 0))
	var hearts := elf.hearts()
	while hearts.count() > 1:
		Sfx.reset()
		hearts.hit(1, Vector3.BACK)
		check("losing a heart, with %d left" % hearts.count(), _heard() == {&"elf_hurt": 1}, "%s" % _heard())
		Sfx.reset()
		check("a hit while it can't be hurt is silent", not hearts.hit(1, Vector3.BACK) and _heard().is_empty(),
				"%s" % _heard())
		await until(hearts.can_be_hit, hearts.invulnerable_time + 1.0)
	Sfx.reset()
	hearts.hit(1, Vector3.BACK)
	check("losing the last one is only the knock-out", hearts.is_knocked_out() and _heard() == {&"knocked_out": 1},
			"%s" % _heard())


## The raider is warned of, takes a box off a counter, and is stopped by a throw.
func _raider() -> void:
	await _setup(PEST_SCENE, Vector3(30, 0, 0))
	pest.free()
	elf.global_position = Vector3(30, 0, 0)
	var counter := (load(COUNTER_SCENE) as PackedScene).instantiate() as PackageCounter
	counter.slot_count = 1
	world.add_child(counter)
	counter.add_package((load(PACKAGE_SCENE) as PackedScene).instantiate() as Package)
	await wait_frames(2)
	var spawner := ThiefSpawner.new()
	spawner.first_delay = 0.2
	spawner.interval = 100.0
	spawner.edges = PackedVector3Array([Vector3(4, 0, 2)])
	spawner.gates = PackedVector3Array([Vector3(2, 0, 2)])
	spawner.steal_area = Rect2(-3, -3, 6, 6)
	Sfx.reset()
	world.add_child(spawner)
	var came := await until(func() -> bool: return spawner.current_thief() != null,
			spawner.first_delay + spawner.warn_time + 1.0)
	check("the raider's \"!\" sounds once", came and _heard() == {&"thief_warning": 1}, "%s" % _heard())
	var thief := spawner.current_thief()
	if thief == null:
		return
	Sfx.reset()
	var took := await until(func() -> bool: return thief.carried_package() != null, 10.0)
	check("and so does its grab", took and _heard() == {&"thief_grab": 1}, "%s" % _heard())
	thief.set_physics_process(false)
	Sfx.reset()
	await _throw_at(thief)
	check("a throw that stops it is one whack", thief.state() == Thief.State.DOWN and _heard() == {&"whack": 1},
			"state %d, %s" % [thief.state(), _heard()])
	Sfx.reset()
	thief.take_hit(Vector3.FORWARD)
	check("hitting it again is silent", _heard().is_empty(), "%s" % _heard())


## A new elf at the origin facing -Z, and a new beetle from [param path] at
## [param at], out on patrol with no route.
func _setup(path: String, at: Vector3) -> void:
	for node: Variant in [elf, pest]:
		if is_instance_valid(node):
			node.free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	pest = add_scene(path, at, world) as Pest
	pest.start(PackedVector3Array(), PackedVector3Array(), true)
	pest.global_position = at


## Throws a box at [param hazard] from just south of it, until it has hit.
func _throw_at(hazard: Hazard) -> void:
	var box := add_scene(PACKAGE_SCENE, Vector3.ZERO, world) as Package
	box.launch(hazard.global_position + Vector3(0, 0.8, 1.0), Vector3(0, 0.5, -10.0))
	await until(func() -> bool: return not box.is_flying(), 0.5)
	await wait_frames(1)


## Puts the elf back at the origin, facing -Z, out of any hop.
func _stand() -> void:
	elf._stop_moving()
	elf.global_position = Vector3.ZERO
	elf.rotation.y = 0.0


func _press() -> void:
	Input.action_press("p1_use")
	await wait_frames(2)
	Input.action_release("p1_use")
	await wait_frames(1)


## How many times each sound has played since Sfx.reset(), without those that haven't.
func _heard() -> Dictionary:
	var heard := {}
	for id: StringName in Sfx.SOUNDS:
		if Sfx.play_count(id) > 0:
			heard[id] = Sfx.play_count(id)
	return heard
