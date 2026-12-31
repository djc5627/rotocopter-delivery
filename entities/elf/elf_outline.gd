class_name ElfOutline
extends Node
## Draws an outline, in the elf's colour with a thin dark edge, round what
## its buttons are for now. ElfReach says what that is (show_on()).
##
## Copies of the things' visible meshes (OutlineMesh), kept by this node and
## moved along with them, so nothing is added to the things themselves. Each is
## drawn as a mask of the thing (outline_mask.gdshader) and then, everywhere but
## there, the dark edge and the colour (outline.gdshader). It shows through
## whatever stands in front. Top-level parts (progress rings, health bars) aren't
## outlined, nor is a PartCrate's balloon, which is still floating off as the crate opens.
##
## With two elves at one thing, the higher player_index's outline goes round the
## other's.
##
## A child of the Elf (node "Outline").

const OUTLINE := preload("res://entities/elf/outline.gdshader")
const MASK := preload("res://entities/elf/outline_mask.gdshader")
## Draw order: every mask before any outline, then from the outside in.
const MASK_PRIORITY := 100
## What's outlined of a PartCrate: the tray and the part in it.
const CRATE_PART := ^"Model/Shaker"

## Thickness of the coloured part, in pixels of a 1080-high screen.
@export_range(1.0, 30.0, 0.5) var width := 3.0
## Thickness of the dark edge outside it, in the same pixels.
@export_range(0.0, 10.0, 0.5) var edge_width := 1.0
@export var edge_color := Color(0.1, 0.08, 0.14)
## How much lighter than the elf's own colour it is.
@export_range(0.0, 1.0, 0.05) var lighten := 0.05

var _targets: Array[Node3D] = []
var _copies: Array[MeshInstance3D] = []
var _shown := 0
var _mask := ShaderMaterial.new()
var _edge := ShaderMaterial.new()
var _fill := ShaderMaterial.new()


func _init() -> void:
	# After everything has moved this frame.
	process_priority = 20
	_mask.shader = MASK
	_edge.shader = OUTLINE
	_fill.shader = OUTLINE
	_mask.next_pass = _edge
	_edge.next_pass = _fill
	_mask.render_priority = MASK_PRIORITY


## Outlines [param targets] (nulls and repeats skipped) from now on.
func show_on(targets: Array[Node3D]) -> void:
	_targets.clear()
	for target in targets:
		if target and not _targets.has(target):
			_targets.append(target)


## What's outlined now.
func targets() -> Array[Node3D]:
	var found: Array[Node3D] = []
	for target: Variant in _targets:
		if is_instance_valid(target) and (target as Node3D).is_inside_tree():
			found.append(target)
	return found


## How many meshes are outlined now.
func shown_count() -> int:
	return _shown


## 0, or 1 if a lower player_index's elf outlines one of the same things, so
## this outline goes round that one.
func ring() -> int:
	var mine := targets()
	for node in get_tree().get_nodes_in_group(&"players"):
		var other := node as Elf
		if other == null or other.player_index >= _elf().player_index:
			continue
		for theirs in other.outline().targets():
			for target in mine:
				if theirs == target or theirs.is_ancestor_of(target) or target.is_ancestor_of(theirs):
					return 1
	return 0


## How far out the coloured part reaches, in pixels of a 1080-high screen.
func reach_out() -> float:
	return width + ring() * (width + edge_width)


func _process(_delta: float) -> void:
	_shown = 0
	var meshes: Array[MeshInstance3D] = []
	for target in targets():
		if target.is_visible_in_tree():
			_collect(target.get_node(CRATE_PART) if target is PartCrate else target, meshes)
	for mesh in meshes:
		var outline := OutlineMesh.of(mesh.mesh)
		if outline == null:
			continue
		if _shown == _copies.size():
			_add_copy()
		var copy := _copies[_shown]
		copy.mesh = outline
		copy.global_transform = mesh.global_transform
		copy.visible = true
		_shown += 1
	for i in range(_shown, _copies.size()):
		_copies[i].visible = false
	if _shown > 0:
		_update_look()


## Adds [param node] and everything under it that's a visible mesh and not
## top_level to [param into], each once.
func _collect(node: Node, into: Array[MeshInstance3D]) -> void:
	var mesh := node as MeshInstance3D
	if mesh and mesh.mesh and not into.has(mesh):
		into.append(mesh)
	for child in node.get_children():
		var part := child as Node3D
		if part and (part.top_level or not part.visible):
			continue
		_collect(child, into)


func _add_copy() -> void:
	var copy := MeshInstance3D.new()
	copy.name = "Copy%d" % _copies.size()
	copy.top_level = true
	copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	copy.material_override = _mask
	copy.extra_cull_margin = 0.5
	add_child(copy)
	_copies.append(copy)


func _update_look() -> void:
	var out := reach_out()
	# The outer elf's two first, then the inner's.
	var first := MASK_PRIORITY + (1 if ring() == 1 else 3)
	_edge.render_priority = first
	_edge.set_shader_parameter(&"width", out + edge_width)
	_edge.set_shader_parameter(&"color", edge_color)
	_fill.render_priority = first + 1
	_fill.set_shader_parameter(&"width", out)
	_fill.set_shader_parameter(&"color", _elf().color.lightened(lighten))


func _elf() -> Elf:
	return get_parent() as Elf
