class_name DistanceDebug
extends Node3D
## F3 debug labels: over each home, the walking distance from the counter to
## its gate and the time to carry a package there, e.g. "14.5 m · 9.7 s"
## ("no path" in red when it can't be reached). Works in every build.
##
## F3 (a raw key check, not an input action) toggles the labels. They're
## measured once each time they're shown (WalkDistances, on the next physics
## frame so the queries run on the physics step), so a layout switch is
## picked up the next time.
##
## Finds what it measures when shown: the layout through the first node in
## group "layout_loaders" (current()), the counter from the first node in
## group "package_shelves" (counter_point), the layout's GreyboxHomes not in
## group "post_office" (gate_point), and the carrying speed and radius from
## the first Elf in group "players" (walk_speed * carry_speed_scale; the
## exports below when there's no elf).

## Grid spacing (m).
@export_range(0.05, 1.0, 0.05) var cell := 0.25
## The area searched (board x by z).
@export var bounds := Rect2(-12, -9, 24, 18)
## Height (m) of the blocking sphere's centre.
@export_range(0.1, 2.0, 0.05) var probe_height := 0.5
## Used when there's no elf to read the radius and speed from.
@export_range(0.05, 1.0, 0.01) var fallback_radius := 0.32
@export_range(0.1, 10.0, 0.1) var fallback_carry_speed := 1.5
## Label height (m) above the top of each home's roof.
@export_range(0.0, 5.0, 0.1) var label_rise := 0.8
@export_range(8, 128) var font_size := 64
@export var text_color := Color(1, 1, 1)
@export var no_path_color := Color(1, 0.25, 0.2)

## One per home after a measure: {home: GreyboxHome, distance: float (-1 for
## no path), time: float (-1 for no path), text: String}.
var results: Array[Dictionary] = []

var _shown := false
var _measure_queued := false
var _labels: Array[Label3D] = []


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY_F3:
		toggle()
		get_viewport().set_input_as_handled()


## Shows the labels (measuring on the next physics frame) or hides them.
func toggle() -> void:
	set_shown(not _shown)


func is_shown() -> bool:
	return _shown


func set_shown(value: bool) -> void:
	_shown = value
	_measure_queued = value
	if not value:
		_clear_labels()


## The labels on show (empty while hidden or not yet measured).
func get_labels() -> Array[Label3D]:
	return _labels


func _physics_process(_delta: float) -> void:
	if _measure_queued:
		_measure_queued = false
		measure()


## Measures every home of the current layout and puts up their labels.
func measure() -> void:
	_clear_labels()
	results.clear()
	var shelf := _first_in_group(&"package_shelves") as Node3D
	var homes := find_homes()
	if shelf == null or homes.is_empty():
		push_warning("DistanceDebug: no package shelf or homes to measure")
		return
	var elf := _first_in_group(&"players")
	var speed := carry_speed(elf)
	var radius := elf_radius(elf)
	var gates := PackedVector3Array()
	for home in homes:
		gates.append(gate_point(home))
	var distances := WalkDistances.measure(get_world_3d().direct_space_state,
			counter_point(shelf), gates, bounds, radius, cell, probe_height)
	for i in homes.size():
		var d := distances[i]
		var time := d / speed if d >= 0.0 else -1.0
		var text := label_text(d, speed)
		results.append({home = homes[i], distance = d, time = time, text = text})
		_add_label(homes[i], text, d >= 0.0)


## The current layout's homes, without the post office. Falls back to every
## GreyboxHome in the scene when there's no layout loader.
func find_homes() -> Array[GreyboxHome]:
	var scope: Node = null
	var loader := _first_in_group(&"layout_loaders") as LayoutLoader
	if loader:
		scope = loader.current()
	if scope == null:
		scope = owner if owner else get_tree().current_scene
	var homes: Array[GreyboxHome] = []
	if scope == null:
		return homes
	for node in scope.find_children("*", "GreyboxHome", true, false):
		if not node.is_in_group(&"post_office"):
			homes.append(node as GreyboxHome)
	return homes


## Where a delivery walk starts: 1 m in front of the shelf's middle (its
## front faces its local +Z, away from the post office), on the ground.
static func counter_point(shelf: Node3D) -> Vector3:
	var front := shelf.global_basis.z
	front.y = 0.0
	var point := shelf.global_position + front.normalized()
	point.y = 0.0
	return point


## Where a delivery walk ends: the middle of the yard's front edge (its
## gate), or 1 m in front of the doorstep for a home without a yard.
static func gate_point(home: GreyboxHome) -> Vector3:
	var local := Vector3(0, 0, home.yard_depth) if home.has_yard \
			else Vector3(0, 0, home.doorstep_depth + 1.0)
	var point := home.to_global(local)
	point.y = 0.0
	return point


## "14.5 m · 9.7 s" for [param distance] metres at [param speed] m/s, or
## "no path" for a negative distance.
static func label_text(distance: float, speed: float) -> String:
	if distance < 0.0:
		return "no path"
	return "%.1f m · %.1f s" % [distance, distance / speed]


## An elf's carrying speed (walk_speed * carry_speed_scale), or
## fallback_carry_speed without one.
func carry_speed(elf: Node) -> float:
	if elf and "walk_speed" in elf and "carry_speed_scale" in elf:
		var speed := float(elf.get("walk_speed")) * float(elf.get("carry_speed_scale"))
		if speed > 0.0:
			return speed
	return fallback_carry_speed


## The radius of an elf's body shape (its capsule), or fallback_radius.
func elf_radius(elf: Node) -> float:
	if elf:
		for node in elf.get_children():
			var shape := node as CollisionShape3D
			if shape and shape.shape is CapsuleShape3D:
				return (shape.shape as CapsuleShape3D).radius
			if shape and shape.shape is SphereShape3D:
				return (shape.shape as SphereShape3D).radius
	return fallback_radius


func _add_label(home: GreyboxHome, text: String, reachable: bool) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.modulate = text_color if reachable else no_path_color
	label.outline_size = int(font_size / 6.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = false
	label.pixel_size = 0.005
	add_child(label)
	label.global_position = home.global_position \
			+ Vector3.UP * (home.wall_height + home.roof_height + label_rise)
	_labels.append(label)


func _clear_labels() -> void:
	for label in _labels:
		if is_instance_valid(label):
			label.queue_free()
	_labels.clear()


func _first_in_group(group: StringName) -> Node:
	if not is_inside_tree():
		return null
	for node in get_tree().get_nodes_in_group(group):
		if not node.is_queued_for_deletion():
			return node
	return null
