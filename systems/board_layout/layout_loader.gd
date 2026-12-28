class_name LayoutLoader
extends Node
## Puts one of the board's layouts (BoardLayout scenes) on the board, and
## switches to the next or previous one on a long press of next_layout or
## previous_layout.
##
## Being the board's first child, its _ready runs before the systems': it
## picks the layout (the saved choice at save_path when use_saved_choice is
## on and it names one of layouts, else the first), instances it under
## layout_parent, and applies it: run.plan, the board's CustomerSpawners'
## items (what customers order), the thief spawner's steal_area,
## edges and gates, the pest spawner's edges, the elves moved to its spawn
## markers (player n to ElfSpawn<n>), and the layout's display_name after the
## BuildStamp autoload's version (set_detail).
##
## A layout with has_corner gets the place the run has today behind its creek first
## (WeekCard.corner; the overgrown one with no place). The pest spawner's routes,
## guard_route, max_by_day and scenes come from that corner. Without one it has no routes, so
## no pests.
##
## Holding next_layout (or previous_layout) for switch_hold seconds calls
## next_layout() (or previous_layout()) once (let go to arm it again): it
## saves the next (or previous) layout in the list, wrapping, as the choice,
## starts a new run (RunState.start_new_run with run.new_run_seed) and
## reloads the scene, which then loads the saved layout. With
## reload_on_switch off (tests), it swaps the layout in place instead; systems
## that already found the old layout's nodes (the spawner's homes) aren't
## refreshed. An action missing from the input map does nothing, and a hold doesn't count
## while an evening screen shows, whose cursor the same buttons move. Touch
## buttons call next_layout() and previous_layout() directly.
##
## In group "layout_loaders", so the results screen can find it.

## Tests turn this off (tests/test_base.gd) so they never read the player's
## saved choice: they always get the first layout.
static var use_saved_choice := true
## When set, the layout with this id loads first, ahead of the saved choice
## and the list's first. Tests set it to check one layout's own geometry.
static var start_id := ""

const SAVE_SECTION := "board"
const SAVE_ID_KEY := "layout"
const SAVE_PATH_KEY := "layout_scene"
## Behind the creek while the run has no place.
const OVERGROWN := preload("res://levels/greybox_board/layouts/corners/overgrown.tscn")
const ACTION := &"next_layout"
const PREVIOUS_ACTION := &"previous_layout"

## The layouts in switching order; the first is the default.
@export var layouts: Array[PackedScene] = []
## Where the layout is instanced.
@export var layout_parent: Node3D
## Gets the layout's plan.
@export var run: Run
## Gets the layout's steal area and ways in.
@export var thief_spawner: ThiefSpawner
## Gets the layout's pest edges and its corner's enemies (and its pests are sent off on a
## switch).
@export var pest_spawner: PestSpawner
## Moved to the layout's spawn markers. Empty: every Elf under the owner
## (or the parent).
@export var elves: Array[Node3D] = []
## Seconds next_layout or previous_layout must be held to switch.
@export_range(0.1, 5.0, 0.05) var switch_hold := 1.0
## Where the chosen layout is saved.
@export var save_path := "user://board_layout.cfg"
## Off in tests: switching swaps the layout in place instead of reloading.
@export var reload_on_switch := true

var _index := -1
var _layout: BoardLayout
## Seconds each switch action has been held, by action.
var _held := {}
## Actions whose hold already switched (let go to switch again).
var _fired := {}


func _ready() -> void:
	add_to_group(&"layout_loaders")
	if layouts.is_empty():
		return
	# One held since the last board has to be let go first.
	for action in [ACTION, PREVIOUS_ACTION]:
		_fired[action] = InputMap.has_action(action) and Input.is_action_pressed(action)
	_load(_chosen_index())


func _physics_process(delta: float) -> void:
	if _hold(ACTION, delta):
		next_layout()
	elif _hold(PREVIOUS_ACTION, delta):
		previous_layout()


## Counts [param action]'s hold; true on the frame it reaches switch_hold.
func _hold(action: StringName, delta: float) -> bool:
	if not InputMap.has_action(action) or not Input.is_action_pressed(action):
		_held[action] = 0.0
		_fired[action] = false
		return false
	if _menu_is_up():
		# The same buttons move its cursor.
		_fired[action] = true
	_held[action] = float(_held.get(action, 0.0)) + delta
	if _held[action] >= switch_hold and not _fired.get(action, false):
		_fired[action] = true
		return true
	return false


## Whether an evening screen shows (CardPick, EveningShop).
func _menu_is_up() -> bool:
	return get_tree().get_nodes_in_group(&"evening_screens").any(
			func(screen: Node) -> bool: return (screen as CanvasLayer).visible)


## The layout on the board, or null.
func current() -> BoardLayout:
	return _layout if is_instance_valid(_layout) else null


## Index of the current layout in layouts (-1 with none).
func current_index() -> int:
	return _index


## Switches to the next layout in the list (wrapping). See switch_to().
func next_layout() -> void:
	if not layouts.is_empty():
		switch_to(posmod(_index + 1, layouts.size()))


## Switches to the previous layout in the list (wrapping). See switch_to().
func previous_layout() -> void:
	if not layouts.is_empty():
		switch_to(posmod(_index - 1, layouts.size()))


## Saves layout [param index] as the choice, starts a new run and reloads the
## board (or, with reload_on_switch off, swaps the layout in place).
func switch_to(index: int) -> void:
	if index < 0 or index >= layouts.size():
		return
	_save_choice(index)
	RunState.start_new_run(run.new_run_seed if run else 0)
	if reload_on_switch and is_inside_tree():
		get_tree().reload_current_scene()
		return
	_load(index)


func _load(index: int) -> void:
	if is_instance_valid(_layout):
		_layout.get_parent().remove_child(_layout)
		_layout.queue_free()
	_layout = null
	_index = index
	var scene := layouts[index]
	if scene == null:
		push_warning("LayoutLoader: layout %d is empty" % index)
		return
	var node := scene.instantiate()
	_layout = node as BoardLayout
	if _layout == null:
		push_warning("LayoutLoader: %s isn't a BoardLayout" % scene.resource_path)
		node.free()
		return
	if _layout.has_corner:
		# First, so the ground is drawn with it.
		_layout.add_child(_todays_corner())
	var parent: Node = layout_parent if layout_parent else get_parent()
	parent.add_child(_layout)
	_apply(_layout)


## What stands behind the creek today. This runs before Run starts a new run, which has
## no place yet.
func _todays_corner() -> Node:
	var card := CardDeck.card(RunState.place_on(RunState.day_index))
	return (card.corner if card and card.corner else OVERGROWN).instantiate()


func _apply(layout: BoardLayout) -> void:
	if run and layout.plan:
		run.plan = layout.plan
	# Searched for, not by group: this runs before the spawners' _ready.
	var board: Node = get_parent() if get_parent() else self
	for node in board.find_children("*", "CustomerSpawner", true, false):
		(node as CustomerSpawner).items = layout.items.duplicate()
	if thief_spawner:
		thief_spawner.steal_area = layout.steal_area
		thief_spawner.edges = layout.thief_edges.duplicate()
		thief_spawner.gates = layout.thief_gates.duplicate()
	if pest_spawner:
		pest_spawner.clear()
		pest_spawner.edges = layout.pest_edges.duplicate()
		var corner := layout.corner()
		pest_spawner.routes = corner.pest_routes() if corner else ([] as Array[PackedVector3Array])
		pest_spawner.guard_route = corner.guard_route() if corner else PackedVector3Array()
		if corner:
			pest_spawner.max_by_day = corner.pest_counts.duplicate()
			pest_spawner.pest_scene = corner.pest_scene
			pest_spawner.guard_scene = corner.guard_scene
	_place_elves(layout)
	var stamp := get_node_or_null(^"/root/BuildStamp")
	if stamp and stamp.has_method(&"set_detail"):
		stamp.call(&"set_detail", layout.display_name)


## Player n goes to ElfSpawn<n> (elves without a player_index in list order).
func _place_elves(layout: BoardLayout) -> void:
	var spawns := layout.elf_spawns()
	var team := _elves()
	for i in team.size():
		var elf := team[i]
		var number := i + 1
		if "player_index" in elf:
			number = int(elf.get("player_index"))
		if number < 1 or number > spawns.size():
			continue
		var marker := spawns[number - 1]
		var at := marker.global_position if marker.is_inside_tree() \
				else (layout.transform * marker.transform).origin
		if elf.is_inside_tree():
			elf.global_position = at
		else:
			elf.position = at
		if elf is CharacterBody3D:
			(elf as CharacterBody3D).velocity = Vector3.ZERO


func _elves() -> Array[Node3D]:
	var team: Array[Node3D] = []
	for elf in elves:
		if is_instance_valid(elf):
			team.append(elf)
	if not team.is_empty():
		return team
	var scope: Node = owner if owner else get_parent()
	if scope == null:
		return team
	for node in scope.find_children("*", "Elf", true, false):
		team.append(node as Node3D)
	return team


## start_id's layout when it's set and in the list; else the saved layout's
## index when use_saved_choice is on and it's in the list; else 0.
func _chosen_index() -> int:
	if start_id != "":
		var forced := index_of_id(start_id)
		if forced >= 0:
			return forced
		push_warning("LayoutLoader: no layout with id '%s'" % start_id)
	if not use_saved_choice:
		return 0
	var config := ConfigFile.new()
	if config.load(save_path) != OK:
		return 0
	var path := str(config.get_value(SAVE_SECTION, SAVE_PATH_KEY, ""))
	var id := str(config.get_value(SAVE_SECTION, SAVE_ID_KEY, ""))
	for i in layouts.size():
		if layouts[i] and path != "" and layouts[i].resource_path == path:
			return i
	# The scene moved: look for its id.
	if id != "":
		return maxi(index_of_id(id), 0)
	return 0


## Index in layouts of the layout whose id is [param id], or -1.
func index_of_id(id: String) -> int:
	for i in layouts.size():
		if layouts[i] == null:
			continue
		var node := layouts[i].instantiate()
		var match_id := node is BoardLayout and (node as BoardLayout).id == id
		node.free()
		if match_id:
			return i
	return -1


func _save_choice(index: int) -> void:
	var scene := layouts[index]
	var config := ConfigFile.new()
	config.load(save_path)
	config.set_value(SAVE_SECTION, SAVE_PATH_KEY, scene.resource_path if scene else "")
	var id := ""
	if scene:
		var node := scene.instantiate()
		if node is BoardLayout:
			id = (node as BoardLayout).id
		node.free()
	config.set_value(SAVE_SECTION, SAVE_ID_KEY, id)
	var err := config.save(save_path)
	if err != OK:
		push_warning("LayoutLoader: couldn't save the layout choice to %s (%s)" % [save_path, error_string(err)])
