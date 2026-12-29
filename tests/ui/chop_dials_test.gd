extends GameTest
## The ChopDials overlay, over a tree being chopped (ElfChop). One dial for each elf that's
## chopping and none otherwise, gone the frame it ends. Its hand and slice are ElfChop's, the
## slice is in the elf's colour, lit while a press would be strong and grey once spoiled. It
## stands on the tree's top. Two at one tree don't overlap, and nor does the saw's bubble, and
## near the edge of the screen all of it shows. A strong hit sends out a ring, even one that
## fells the tree, shakes the tree further than a normal one and sends chips flying.

const TREE := "res://world/props/tree/choppable_tree.tscn"
const SAW := "res://world/props/saw/tree_saw.tscn"
const ELF := "res://entities/elf/elf.tscn"

var world: Node3D
var overlay: ChopDials
var stations: StationBubbles
var camera: Camera3D
var tree: ChoppableTree
var elf: Elf


func run() -> void:
	world = make_world()
	camera = Camera3D.new()
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0, 14, 10), Vector3.ZERO)
	camera.current = true
	overlay = ChopDials.new()
	world.add_child(overlay)
	stations = StationBubbles.new()
	world.add_child(stations)
	tree = add_scene(TREE, Vector3.ZERO, world) as ChoppableTree
	elf = add_scene(ELF, Vector3(0, 0, 1.1), world) as Elf
	await _one()
	await _strong()
	await _two()
	await _saw()
	await _edge()
	world.free()


func _one() -> void:
	await wait_frames(3)
	check("no dial before anyone chops", overlay.dial_for(elf) == null and overlay.get_child_count() == 0)
	await _tap()
	var dial := overlay.dial_for(elf)
	check("one once an elf does", dial != null and overlay.get_child_count() == 1)
	if dial == null:
		return
	check("its slice is in the elf's colour", dial.slice_color() == elf.color and not dial.lit)
	var foot := dial.position + Vector2.DOWN * (overlay.dial_size * 0.5 + overlay.border_width) * dial.scale.x
	check("it stands on the tree's top", foot.distance_to(camera.unproject_position(tree.top())) < 1.0,
			"%s, %s" % [foot, camera.unproject_position(tree.top())])
	var small := dial.scale.x
	var agrees := true
	while not elf.chop().is_in_slice() and dial.share < 0.99:
		await process_frame
		agrees = agrees and absf(dial.share - elf.chop().dial_share()) < 0.03 \
				and is_equal_approx(dial.slice_from, elf.chop().slice_from())
	check("its hand and slice are the chopping's", agrees and dial.share > 0.7, "%.2f" % dial.share)
	await wait_frames(2)
	check("lit in the slice, and bigger", dial.lit and dial.slice_color() == overlay.lit_color and dial.scale.x > small * 1.05)
	check("gone once it's over", await until(func() -> bool: return elf.chop().tree() == null, 1.0)
			and await _shows(func() -> bool: return overlay.dial_for(elf) == null))
	await _tap()
	await _tap()
	dial = overlay.dial_for(elf)
	check("spoiled: grey", dial != null and dial.spoiled and dial.slice_color() == overlay.spoiled_color)
	elf.stop_work()
	check("stopped: gone", await _shows(func() -> bool: return overlay.dial_for(elf) == null))


func _strong() -> void:
	await _rest()
	var weak := await _tap_and_measure()
	check("a normal hit: no ring and no chips", _count("Burst") == 0 and _chips() == 0)
	await until(elf.chop().is_in_slice, 2.0)
	var strong := await _tap_and_measure()
	check("a strong hit shakes the tree further", strong > weak * 1.5 and weak > 0.0, "%.1f and %.1f degrees" % [strong, weak])
	await wait_seconds(0.8)
	check("its ring and chips are gone soon", _count("Burst") == 0 and _chips() == 0)
	tree.reset()
	tree.logs_per_tree = 1
	tree.work(tree.hits_per_log - 1.0, Vector3.BACK)
	await _rest(false)
	# The first one fells it if it's worth that, so only the second may.
	tree.hits_per_log += 1
	await _tap()
	await until(elf.chop().is_in_slice, 2.0)
	await _tap()
	check("the one that fells it leaves no dial, but its ring", not tree.is_choppable()
			and overlay.dial_for(elf) == null and _count("Burst") == 1 and _chips() == 1)
	tree.hits_per_log -= 1
	tree.logs_per_tree = 3
	tree.reset()
	await wait_seconds(0.8)


func _two() -> void:
	var other := add_scene(ELF, Vector3(0.9, 0, 0.9), world) as Elf
	other.player_index = 2
	other.look_at(Vector3(0, other.global_position.y, 0))
	await _rest()
	other.touch_use = true
	await _tap()
	other.touch_use = false
	await wait_frames(2)
	var a := overlay.dial_for(elf)
	var b := overlay.dial_for(other)
	check("two elves: two dials", a != null and b != null)
	if a and b:
		# Both as big as they get.
		var wide := (overlay.dial_size + overlay.border_width * 2.0) * a.scale.x * overlay.lit_scale
		check("side by side, clear of each other", absf(a.position.x - b.position.x) > wide,
				"%.0f apart, %.0f wide" % [absf(a.position.x - b.position.x), wide])
	other.free()
	check("one leaves: its dial goes too", await _shows(func() -> bool: return _count("Dial") <= 1))
	elf.stop_work()


func _saw() -> void:
	await _rest()
	var saw := add_scene(SAW, Vector3(0, 0, 4), world) as TreeSaw
	saw.active = true
	await wait_frames(3)
	await _tap()
	await wait_frames(2)
	var dial := overlay.dial_for(elf)
	var bubble := stations.bubble_for(saw)
	check("setup: the saw's bubble is over the same tree", dial != null and bubble != null and saw.tree() == tree)
	if dial and bubble:
		var middle := bubble.position + Vector2.UP * (stations.bubble_size * 0.5 + stations.tail_length) * bubble.scale.x
		var room := (overlay.dial_size * 0.5 + overlay.border_width) * dial.scale.x \
				+ (stations.bubble_size * 0.5 + stations.border_width) * bubble.scale.x
		check("the dial is clear of it", dial.position.distance_to(middle) > room,
				"%.0f, needs %.0f" % [dial.position.distance_to(middle), room])
	saw.free()
	elf.stop_work()


func _edge() -> void:
	# The tree's top is above the top of the screen.
	camera.fov = 30.0
	camera.look_at_from_position(Vector3(0, 14, 10 + 3.7), Vector3(0, 0, 3.7))
	await _rest()
	await wait_frames(3)
	check("setup: the tree's top is by the screen's edge", camera.unproject_position(tree.top()).y
			< overlay.dial_size * 0.5, "%s" % camera.unproject_position(tree.top()))
	await _tap()
	var dial := overlay.dial_for(elf)
	var radius := (overlay.dial_size * 0.5 + overlay.border_width) * (dial.scale.x if dial else 1.0)
	check("all of the dial still shows", dial != null and dial.position.y >= radius, str(dial.position if dial else null))


## Out of any cooldown and chopping nothing, with the tree full unless [param full] is off.
func _rest(full := true) -> void:
	elf.stop_work()
	if full:
		tree.reset()
	await wait_seconds(elf.whack_cooldown + 0.1)


func _tap() -> void:
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	await wait_frames(2)


## Taps, and returns the furthest the tree tips in the next 0.4 s, in degrees.
func _tap_and_measure() -> float:
	var most := 0.0
	await _tap()
	var full := tree.get_node(^"Full") as Node3D
	if elf.chop().tree() and _count("Burst") > 0:
		check("a strong hit: a ring, and chips", _count("Burst") == 1 and _chips() == 1)
	for i in 24:
		most = maxf(most, rad_to_deg(full.basis.y.angle_to(Vector3.UP)))
		await physics_frame
	return most


func _count(what: String) -> int:
	return overlay.get_children().filter(func(node: Node) -> bool:
			return node.name.begins_with(what) and not node.is_queued_for_deletion()).size()


func _chips() -> int:
	return world.get_children().filter(func(node: Node) -> bool:
			return node is WoodChips and not node.is_queued_for_deletion()).size()


## Whether [param showing] is true two frames on: the overlay draws after the game has moved.
func _shows(showing: Callable) -> bool:
	await wait_frames(2)
	return showing.call()
