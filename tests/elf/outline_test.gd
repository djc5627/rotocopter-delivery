extends GameTest
## The outline round what an elf's buttons are for: it's on what Grab and Use
## are for and nothing else, goes when they do, survives its target being freed,
## and two elves at one thing show at two widths. A beetle or the raider Use
## would whack is never outlined, nor is what's behind it for Use.

const ELF := "res://entities/elf/elf.tscn"
const TABLE := "res://entities/post_office/packing_table.tscn"
const TREE := "res://world/props/tree/choppable_tree.tscn"
const PEST := "res://entities/hazards/pest/pest.tscn"
const THIEF := "res://entities/hazards/thief/thief.tscn"
const LOG := "res://data/items/log.tres"


func run() -> void:
	var world := make_world()
	var elf := _elf(1, Vector3.ZERO, world)
	await wait_frames(3)
	var outline := elf.outline()
	check("nothing in reach: no outline", outline.targets().is_empty() and outline.shown_count() == 0)

	var box := make_open_box(load(LOG) as DeliveryItem, 2, Vector3(0, 0, -0.9), world)
	await wait_frames(3)
	check("a box in front is outlined", outline.targets() == ([box] as Array[Node3D]))
	check("with all its showing parts", outline.shown_count() == _parts(box) and _parts(box) > 3,
			"%d of %d" % [outline.shown_count(), _parts(box)])
	check("nothing is added to the box", box.find_children("Copy*", "", true, false).is_empty())
	var one := outline.get_child(0) as MeshInstance3D
	# Still, so where it is now is where it was drawn.
	box.freeze = true
	await wait_frames(2)
	box.global_position.x += 0.2
	await wait_frames(3)
	check("it moves with the box", _covers(outline, box), str(one.global_position))

	var tree := add_scene(TREE, Vector3(-0.5, 0, -1.1), world) as Node3D
	await wait_frames(3)
	check("what Use is for is outlined too",
			elf.use_target() == tree and outline.targets().has(tree) and outline.targets().has(box))
	await _enemy(PEST, elf, tree, box, world)
	await _enemy(THIEF, elf, tree, box, world)
	tree.free()
	await wait_frames(2)
	check("two logs with no tree by them are firewood to seal", elf.use_target() == box)

	box.free()
	await wait_frames(2)
	check("a freed target takes its outline along", outline.targets().is_empty() and outline.shown_count() == 0)

	# Two elves at one box.
	box = make_open_box(null, 0, Vector3(0, 0, -0.9), world)
	var other := _elf(2, Vector3(0, 0, -1.8), world)
	other.rotation.y = PI
	await wait_frames(3)
	check("setup: both are at the box",
			outline.targets().has(box) and other.outline().targets().has(box))
	check("the second goes round the first", outline.ring() == 0 and other.outline().ring() == 1
			and other.outline().reach_out() >= outline.reach_out() + outline.width)
	other.global_position = Vector3(20, 0, 0)
	await wait_frames(3)
	check("alone again it's back in", other.outline().ring() == 0)
	other.free()

	# The welded copy: a cube has 8 corners, each pushed out from its middle.
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	var welded := OutlineMesh.of(cube)
	var arrays := welded.surface_get_arrays(0)
	var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var outward := true
	for i in corners.size():
		outward = outward and normals[i].dot(corners[i].normalized()) > 0.99
	check("a cube's outline mesh has 8 corners pointing outwards", corners.size() == 8 and outward,
			"%d" % corners.size())
	check("it's made once", OutlineMesh.of(cube) == welded)


## With an enemy in reach beside [param tree] and [param box], Use is for the
## enemy and only the box, Grab's, is outlined. Once it's gone the tree is again.
func _enemy(scene: String, elf: Elf, tree: Node3D, box: Node3D, world: Node3D) -> void:
	var hazard := add_scene(scene, Vector3(0.6, 0, -1.2), world) as Hazard
	if hazard is Pest:
		(hazard as Pest).start(PackedVector3Array([hazard.position]), PackedVector3Array())
	else:
		(hazard as Thief).start(hazard.position, hazard.position + Vector3.FORWARD, Rect2(-1, -4, 2, 2))
	hazard.set_physics_process(false)
	await wait_frames(3)
	var label := "a beetle" if hazard is Pest else "the raider"
	check("Use is for %s in reach" % label, hazard.is_active() and elf.use_target() == hazard
			and elf.shown_use_target() == hazard, "for %s" % elf.use_target())
	check("%s isn't outlined, nor the tree beside it, but Grab's box is" % label,
			elf.outline().targets() == ([box] as Array[Node3D]), "%s" % [elf.outline().targets()])
	hazard.free()
	await wait_frames(3)
	check("with %s gone the tree is outlined again" % label, elf.outline().targets().has(tree))


func _elf(index: int, at: Vector3, world: Node3D) -> Elf:
	var elf := (load(ELF) as PackedScene).instantiate() as Elf
	elf.player_index = index
	elf.position = at
	world.add_child(elf)
	return elf


## The showing meshes of [param node].
func _parts(node: Node3D) -> int:
	var count := 0
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree() and mesh.mesh:
			count += 1
	return count


## True if each showing mesh of [param node] has a copy where it is.
func _covers(outline: ElfOutline, node: Node3D) -> bool:
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or not mesh.mesh:
			continue
		var found := false
		for copy in outline.get_children():
			if (copy as Node3D).visible and (copy as Node3D).global_transform.is_equal_approx(mesh.global_transform):
				found = true
		if not found:
			return false
	return true
