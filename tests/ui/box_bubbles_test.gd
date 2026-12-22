extends GameTest
## The BoxBubbles overlay: one bubble with a picture per item over the box an
## elf's Grab is for and over the one it holds, clear of the target marker and
## of a carrying elf's hat. None with no elf near, nor over an empty box, a
## plain package or a loose item; a sealed package shows its one item. Two
## elves at a box share a bubble, it follows a carried box, and it goes when
## the elf walks away or the box is freed.
##
## A bare world with a camera: the elf stands at the origin facing -Z, a second
## one is parked far off, and each part puts its own things ahead.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const AHEAD := Vector3(0, 0, -1.0)
const PARKED := Vector3(8, 0, 0)

var world: Node3D
var camera: Camera3D
var elf: Elf
var elf2: Elf
var overlay: BoxBubbles


func run() -> void:
	world = make_world()
	camera = Camera3D.new()
	world.add_child(camera)
	# About the board camera's pitch.
	camera.look_at_from_position(Vector3(0, 14, 6.5), Vector3.ZERO)
	camera.current = true
	elf = add_scene(ELF_SCENE, PARKED, world) as Elf
	elf2 = (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	elf2.player_index = 2
	elf2.position = -PARKED
	world.add_child(elf2)
	overlay = BoxBubbles.new()
	world.add_child(overlay)
	await wait_frames(3)
	await _in_reach()
	await _nothing_to_show()
	await _put_into()
	await _on_table()
	await _carried()
	await _freed()


func _in_reach() -> void:
	var box := make_open_box(LAMP, 3, AHEAD, world)
	await wait_frames(3)
	check("no bubble with no elf near", overlay.bubbles().is_empty())
	elf.global_position = Vector3.ZERO
	await wait_frames(3)
	var bubble := overlay.bubble_for(box)
	check("a box of 3 in Grab reach has a bubble", bubble != null and overlay.bubbles().size() == 1)
	if bubble:
		var lamp := ItemPicture.texture_for(LAMP.model)
		check("it shows 3 lamps", bubble.pictures.size() == 3
				and bubble.pictures.all(func(t: Texture2D) -> bool: return t == lamp), str(bubble.pictures))
		var marker := elf.get_node(^"Reach/TargetMarker") as MeshInstance3D
		var top := camera.unproject_position(marker.global_position
				+ Vector3.UP * (marker.mesh as CylinderMesh).height * 0.5)
		check("it's straight above the cone, clear of it", marker.visible and bubble.position.y < top.y
				and bubble.rect().end.y < top.y and absf(bubble.position.x - top.x) < 2.0,
				"tip %s, cone top %s" % [bubble.position, top])
		box.count = 2
		await wait_frames(2)
		check("taking one out leaves 2 pictures", bubble.pictures.size() == 2, str(bubble.pictures.size()))
	elf2.global_position = AHEAD * 2.0
	elf2.rotation.y = PI
	await wait_frames(3)
	check("setup: both elves' Grab is for the box", elf.grab_target() == box and elf2.grab_target() == box)
	check("two elves at one box give one bubble", overlay.bubbles().size() == 1
			and overlay.bubble_for(box) != null, str(overlay.bubbles().size()))
	elf2.global_position = -PARKED
	elf.global_position = PARKED
	await wait_frames(3)
	check("walking away hides it", overlay.bubbles().is_empty())
	box.free()


func _nothing_to_show() -> void:
	elf.global_position = Vector3.ZERO
	var things := {
		"an empty box": make_open_box(null, 0, AHEAD, world),
		"a plain package": _package(null, true),
		"a loose item": _package(LAMP, false),
		"a sealed lamp": _package(LAMP, true),
	}
	for each: Package in things.values():
		each.global_position = Vector3(0, 0.23, 8)
	for label: String in things:
		var thing := things[label] as Package
		thing.global_position = AHEAD + Vector3.UP * 0.23
		await wait_frames(3)
		check("setup: Grab is for %s" % label, elf.grab_target() == thing, str(elf.grab_target()))
		var bubble := overlay.bubble_for(thing)
		if label == "a sealed lamp":
			check("a sealed lamp shows one picture", bubble != null and bubble.pictures.size() == 1)
		else:
			check("no bubble over %s" % label, overlay.bubbles().is_empty())
		thing.free()


## Holding a lamp, the box it would go in has the bubble (the lamp has none).
func _put_into() -> void:
	var box := make_open_box(LAMP, 1, AHEAD, world)
	elf._pick_up(_package(LAMP, false))
	await wait_frames(3)
	check("setup: Grab would put the lamp in the box", elf.put_target() == box, str(elf.put_target()))
	check("the box a carried item would go in has the only bubble", overlay.bubble_for(box) != null
			and overlay.bubbles().size() == 1, str(overlay.bubbles().size()))
	elf.carried_package().free()
	box.free()


## A box of one on a packing table: both markers are over the table, and the
## bubble is clear of them.
func _on_table() -> void:
	var table := add_scene("res://entities/post_office/packing_table.tscn", AHEAD, world) as PackingTable
	var box := make_open_box(LAMP, 1, AHEAD * 3.0, world)
	check("setup: the box goes on the table", table.place(box))
	elf.global_position = Vector3.ZERO
	await wait_frames(3)
	check("setup: Grab is for the box and Use for the table", elf.grab_target() == box and elf.use_target() == table)
	var bubble := overlay.bubble_for(box)
	check("a box on the table has a bubble with its one lamp", bubble != null and bubble.pictures.size() == 1)
	if bubble:
		for marker_name: String in ["TargetMarker", "UseMarker"]:
			var marker := elf.get_node(NodePath("Reach/" + marker_name)) as MeshInstance3D
			var top := camera.unproject_position(marker.global_position + Vector3.UP * 0.15)
			check("it's clear of the %s" % marker_name, marker.visible and bubble.rect().end.y < top.y,
					"bottom %.0f, marker top %.0f" % [bubble.rect().end.y, top.y])
	table.free()
	await wait_frames(2)


func _carried() -> void:
	var box := make_open_box(LAMP, 2, AHEAD, world)
	await wait_frames(2)
	elf._pick_up(box)
	await wait_frames(3)
	var bubble := overlay.bubble_for(box)
	check("a carried box has a bubble", bubble != null and bubble.pictures.size() == 2)
	if bubble == null:
		return
	var before := bubble.position
	# Walked, not placed: a frozen box in its arms doesn't follow a jump.
	elf.touch_move = Vector2.RIGHT
	await wait_seconds(1.0)
	elf.touch_move = Vector2.ZERO
	await wait_seconds(0.5)
	check("setup: the box is still in its arms", elf.carried_package() == box
			and flat(box.global_position - elf.global_position).length() < 0.7)
	var on_screen := camera.unproject_position(box.global_position)
	check("it follows the box", bubble.position.distance_to(before) > 50.0
			and absf(bubble.position.x - on_screen.x) < 10.0 and bubble.position.y < on_screen.y,
			"from %s to %s, box at %s" % [before, bubble.position, on_screen])
	var hat := elf.get_node(^"Visual/Hat") as MeshInstance3D
	var hat_top := camera.unproject_position(hat.global_position
			+ Vector3.UP * (hat.mesh as CylinderMesh).height * 0.5)
	check("it clears the elf's hat", bubble.rect().end.y < hat_top.y,
			"bottom %.1f, hat top %.1f" % [bubble.rect().end.y, hat_top.y])
	elf.touch_move = Vector2.DOWN
	await wait_seconds(0.5)
	elf.touch_move = Vector2.ZERO
	await wait_seconds(0.5)
	check("setup: it faces the camera", box.global_position.z > elf.global_position.z)
	hat_top = camera.unproject_position(hat.global_position
			+ Vector3.UP * (hat.mesh as CylinderMesh).height * 0.5)
	check("also facing the camera", bubble.rect().end.y < hat_top.y,
			"bottom %.1f, hat top %.1f" % [bubble.rect().end.y, hat_top.y])
	elf.rotation.y = 0.0
	box.free()
	await wait_frames(2)
	check("freeing the carried box takes its bubble", overlay.bubbles().is_empty())


func _freed() -> void:
	elf.global_position = Vector3.ZERO
	var box := make_open_box(LAMP, 1, AHEAD, world)
	await wait_frames(3)
	check("setup: the box has a bubble", overlay.bubble_for(box) != null)
	box.free()
	await wait_frames(2)
	check("freeing the box takes its bubble", overlay.bubbles().is_empty())


## A package (or a loose item) lying ahead.
func _package(item: DeliveryItem, packed: bool) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = item
	package.packed = packed
	package.position = AHEAD + Vector3.UP * 0.23
	world.add_child(package)
	package.release()
	return package
