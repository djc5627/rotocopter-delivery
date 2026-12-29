class_name ChopDials
extends CanvasLayer
## The dial over a tree that an elf is chopping (ElfChop), to time the next press by.
##
## Each frame it shows one for every elf in group "players" whose chop().tree() isn't null.
## It's a clock face: the hand goes round once, clockwise from the top, and the slice, in the
## elf's own colour, is where a press is a strong hit. The slice lights up and the dial
## swells a little while the hand is in it. Spoiled by an early press, the slice and the hand are grey. A strong hit sends a
## pale ring out from the dial, which goes on even if that felled the tree.
##
## It stands on the tree's top (ChoppableTree.top()), or beside the saw's bubble if the
## TreeSaw is on that tree. Two elves at one tree have theirs side by side, in the order they
## joined. Drawn like the StationBubbles: flat Node2Ds, under the HUD, after the camera has
## moved, as big as if they stood in the world. Near the edge of the screen it moves in, so
## all of it shows. Sizes are in pixels for a face dial_size wide.

## Diameter of the face in the world, in metres.
@export_range(0.1, 5.0, 0.01) var world_size := 1.0
@export_range(8.0, 256.0, 1.0) var dial_size := 90.0
@export_range(0.0, 40.0, 0.5) var border_width := 7.0
@export_range(1.0, 40.0, 0.5) var hand_width := 10.0
@export_range(1.0, 40.0, 0.5) var middle_radius := 8.0
## From the middle of one to the next at the same tree, in metres.
@export_range(0.1, 5.0, 0.01) var spacing := 1.35
## How many times bigger it is while the slice is lit.
@export_range(1.0, 2.0, 0.01) var lit_scale := 1.15
## The least room it keeps to the screen's edge, in pixels on screen.
@export_range(0.0, 100.0, 1.0) var screen_margin := 6.0

@export_group("Colours")
@export var face_color := Color(0.965, 0.925, 0.847)
@export var border_color := Color(0.1, 0.07, 0.12, 0.92)
@export var hand_color := Color(0.165, 0.125, 0.19)
## The slice while the hand is in it.
@export var lit_color := Color(1.0, 0.83, 0.3)
## The slice and the hand once it's spoiled.
@export var spoiled_color := Color(0.6, 0.58, 0.61)

@export_group("Strong hit")
## Seconds the ring takes to spread and fade, how far out it goes and how thick it is.
@export_range(0.0, 2.0, 0.01) var burst_time := 0.28
@export_range(0.0, 200.0, 1.0) var burst_reach := 60.0
@export_range(0.0, 40.0, 0.5) var burst_width := 14.0
@export var burst_color := Color(1.0, 0.95, 0.69)
@export_group("")

## Dials by their elf's instance id.
var _dials: Dictionary[int, Dial] = {}


func _init() -> void:
	# Over the 3D view, under the HUD (layer 1) and every menu.
	layer = 0
	# After the CameraRig (10) has moved the camera this frame.
	process_priority = 20


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	# Tree → the elves chopping it.
	var chopping: Dictionary[ChoppableTree, Array] = {}
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf == null or elf.is_queued_for_deletion():
			continue
		if not elf.chop().strong_hit.is_connected(_burst):
			elf.chop().strong_hit.connect(_burst.bind(elf))
		var tree := elf.chop().tree()
		if camera == null or tree == null or camera.is_position_behind(tree.top()):
			continue
		chopping.get_or_add(tree, []).append(elf)
	var shown := {}
	for tree in chopping:
		var elves: Array = chopping[tree]
		for i in elves.size():
			var elf := elves[i] as Elf
			var id := elf.get_instance_id()
			shown[id] = true
			if not _dials.has(id):
				var made := Dial.new()
				made.name = "Dial"
				made.overlay = self
				add_child(made)
				_dials[id] = made
			_place(_dials[id], elf, tree, _across(i, elves.size(), _has_saw(tree)), camera)
	for id: int in _dials.keys():
		if not shown.has(id):
			_dials[id].queue_free()
			_dials.erase(id)
	for child in get_children():
		if child is Burst:
			(child as Burst).move_on(delta)


## The dial [param elf] times its presses by, or null if it isn't chopping.
func dial_for(elf: Elf) -> Dial:
	return _dials.get(elf.get_instance_id())


## How far to the right of the tree number [param index] of [param count] stands, in metres:
## side by side over the middle, or on both sides of a saw's bubble.
func _across(index: int, count: int, saw: bool) -> float:
	if saw:
		return spacing * (floorf(index * 0.5) + 1.0) * (1.0 if index % 2 == 0 else -1.0)
	return spacing * (index - (count - 1) * 0.5)


func _has_saw(tree: ChoppableTree) -> bool:
	return get_tree().get_nodes_in_group(&"tree_saws").any(func(node: Node) -> bool:
			return (node as TreeSaw).tree() == tree and (node as TreeSaw).station_mood() != StationBubbles.Mood.HIDDEN)


func _place(dial: Dial, elf: Elf, tree: ChoppableTree, across: float, camera: Camera3D) -> void:
	var chop := elf.chop()
	dial.share = chop.dial_share()
	dial.slice_from = chop.slice_from()
	dial.lit = chop.is_in_slice()
	dial.spoiled = chop.is_spoiled()
	dial.color = elf.color
	var at := tree.top()
	var right := camera.unproject_position(at + camera.global_basis.x.normalized()) - camera.unproject_position(at)
	var size := right.length() * world_size / dial_size * (lit_scale if dial.lit else 1.0)
	var radius := (dial_size * 0.5 + border_width) * size
	var middle := camera.unproject_position(at) + right * across + Vector2.UP * radius
	var room := Vector2.ONE * (radius + screen_margin)
	dial.scale = Vector2.ONE * size
	dial.position = middle.clamp(room, get_viewport().get_visible_rect().size - room)
	# Picks up its numbers, and colours and sizes tuned in the inspector.
	dial.queue_redraw()


## A strong hit by [param elf]: a ring from where its dial is.
func _burst(_tree: ChoppableTree, elf: Elf) -> void:
	var dial := dial_for(elf)
	if dial == null:
		return
	var burst := Burst.new()
	burst.name = "Burst"
	burst.overlay = self
	burst.position = dial.position
	burst.scale = dial.scale
	add_child(burst)


## One dial. Its origin (position) is the middle of its face.
class Dial:
	extends Node2D

	var overlay: ChopDials
	var color := Color.WHITE
	## How far round the hand is and where the slice starts, 0 to 1.
	var share := 0.0
	var slice_from := 1.0
	var lit := false
	var spoiled := false

	func slice_color() -> Color:
		if spoiled:
			return overlay.spoiled_color
		return overlay.lit_color if lit else color

	func _draw() -> void:
		var radius := overlay.dial_size * 0.5
		draw_circle(Vector2.ZERO, radius + overlay.border_width, overlay.border_color, true, -1.0, true)
		draw_circle(Vector2.ZERO, radius, overlay.face_color, true, -1.0, true)
		var slice := PackedVector2Array([Vector2.ZERO])
		for i in 17:
			slice.append(_way(lerpf(slice_from, 1.0, i / 16.0)) * radius)
		draw_colored_polygon(slice, slice_color())
		# A line on each side, so it stands out from the face in any colour.
		draw_line(Vector2.ZERO, slice[1], overlay.border_color, 2.0, true)
		draw_line(Vector2.ZERO, slice[17], overlay.border_color, 2.0, true)
		var hand := overlay.spoiled_color.darkened(0.25) if spoiled else overlay.hand_color
		var tip := _way(share) * radius * 0.86
		draw_line(Vector2.ZERO, tip, hand, overlay.hand_width, true)
		draw_circle(tip, overlay.hand_width * 0.5, hand, true, -1.0, true)
		draw_circle(Vector2.ZERO, overlay.middle_radius, overlay.hand_color, true, -1.0, true)

	## Which way [param round_share] of the dial (0 to 1) is, clockwise from the top.
	func _way(round_share: float) -> Vector2:
		return Vector2.UP.rotated(TAU * round_share)


## The ring a strong hit sends out. Frees itself.
class Burst:
	extends Node2D

	var overlay: ChopDials
	var _age := 0.0

	func move_on(delta: float) -> void:
		_age += delta
		if _age >= overlay.burst_time:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var share := clampf(_age / maxf(overlay.burst_time, 0.001), 0.0, 1.0)
		var out := 1.0 - (1.0 - share) * (1.0 - share)
		var color := overlay.burst_color
		color.a *= 1.0 - share
		draw_arc(Vector2.ZERO, overlay.dial_size * 0.5 + overlay.border_width + overlay.burst_reach * out, 0.0, TAU, 48,
				color, overlay.burst_width * (1.0 - share * 0.5), true)
