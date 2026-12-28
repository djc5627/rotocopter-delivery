extends GameTest
## Use with an item in the arms (ElfThrow). A log is thrown, free_throw_distance, and lands
## loose past its lifetime. It knocks over a beetle or the raider in the way. Holding the
## button after a throw does nothing more. (Of a stack: item_stack_test.)
##
## A bare world: the elf stands at the origin facing -Z, driven by touch_use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const THIEF_SCENE := "res://entities/hazards/thief/thief.tscn"
const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LOG := preload("res://data/items/log.tres")

var world: Node3D
var elf: Elf
var thrown: Array[Package] = []


func run() -> void:
	world = make_world()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	elf.package_thrown.connect(func(package: Package, _t: Dictionary) -> void: thrown.append(package))
	await wait_frames(3)
	await _throw()
	await _hit(PEST_SCENE)
	await _hit(THIEF_SCENE)
	await _held()


func _throw() -> void:
	await _reset()
	var package := _carry()
	var label := "a log"
	var landed_at: Array[Vector3] = []
	package.landed.connect(func(at: Vector3, _collider: Object) -> void: landed_at.append(at))
	await _tap()
	check("Use throws %s" % label, thrown == [package] and package.is_flying() and not elf.is_carrying())
	await until(func() -> bool: return not landed_at.is_empty(), 3.0)
	check("%s lands free_throw_distance ahead" % label, landed_at.size() == 1
			and landed_at[0].distance_to(Vector3.FORWARD * elf.free_throw_distance) < 0.15, "%s" % [landed_at])
	await wait_seconds(1.5)
	check("%s lies loose past its lifetime" % label, is_instance_valid(package) and package.loose_time() > 1.0)


## A hazard standing 2.5 m ahead, out of whack reach, is knocked over by the throw.
func _hit(scene: String) -> void:
	await _reset()
	var hazard := add_scene(scene, Vector3(0, 0, -2.5), world) as Hazard
	if hazard is Pest:
		# One hit beats it: how many it takes is pest_health_test.gd's.
		(hazard as Pest).max_health = 1
		(hazard as Pest).start(PackedVector3Array([hazard.position]), PackedVector3Array())
	else:
		(hazard as Thief).start(hazard.position, hazard.position + Vector3.FORWARD, Rect2(-1, -4, 2, 2))
	hazard.set_physics_process(false)
	var by_throw: Array[bool] = []
	hazard.knocked_down.connect(func(_at: Vector3, throw: bool) -> void: by_throw.append(throw))
	var package := _carry()
	await wait_frames(2)
	check("setup: it's up, and out of whack reach", hazard.is_active() and elf.whack_target() == null)
	await _tap()
	await until(func() -> bool: return not package.is_flying(), 3.0)
	var label := "%s thrown at %s" % ["a log", "a beetle" if hazard is Pest else "the raider"]
	check("%s knocks it over" % label, by_throw == [true] and not hazard.is_active(), "%s" % [by_throw])
	await wait_seconds(1.0)
	check("%s ends up loose" % label, is_instance_valid(package) and package.loose_time() > 0.5
			and package.is_item())
	hazard.free()


## Throwing with a tree in reach, the button kept down past the cooldown.
func _held() -> void:
	await _reset()
	var tree := add_scene(TREE_SCENE, Vector3(0, 0, -1.1), world) as ChoppableTree
	_carry()
	await wait_frames(2)
	elf.touch_use = true
	await wait_seconds(elf.whack_cooldown + 0.3)
	check("holding on after throwing %s does nothing more" % "a log", thrown.size() == 1
			and tree.hits() == 0 and elf.use_target() == tree, "%d thrown, %d hits" % [thrown.size(), tree.hits()])
	elf.touch_use = false
	await wait_frames(2)
	tree.free()


## Puts the load in the elf's arms, with a short lifetime that a
## throw has to clear.
func _carry() -> Package:
	var package := ItemBin.make_item(LOG, load(PACKAGE_SCENE) as PackedScene, 0.0)
	package.lifetime = 0.5
	elf._pick_up(package)
	return package


## A tap of Use.
func _tap() -> void:
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	await wait_frames(2)


## Empty-handed at the origin facing -Z, out of any cooldown, nothing lying about.
func _reset() -> void:
	if elf.is_carrying():
		elf.carried_package().free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	await wait_seconds(elf.whack_cooldown + 0.1)
	elf.global_position = Vector3.ZERO
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0
	thrown.clear()
	await wait_frames(2)
