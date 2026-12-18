class_name DistanceDebug
extends Node3D
## F3 debug view: over each home, the walking distance from the counter to
## its gate and the time to carry a package there, e.g. "14.5 m · 9.7 s"
## ("no path" in red when it can't be reached), and the walk itself as a
## line along the ground in the home's roof colour. Works in every build.
##
## The distance_view action (F3, D-pad down) toggles it, as does F3 as a raw
## key when the action isn't in the input map; touch controls call toggle()
## (group "distance_debugs"). It's measured once each time it's shown
## (WalkDistances.routes, on the next physics frame so the queries run on the
## physics step), so a layout switch is picked up the next time.
##
## Finds what it measures when shown: the layout through the first node in
## group "layout_loaders" (current()), the counter from the first node in
## group "package_counters", or "package_shelves" on a board with no counter
## (start_node(), counter_point), the layout's GreyboxHomes not in
## group "post_office" (gate_point), and the carrying speed and radius from
## the first Elf in group "players" (walk_speed * carry_speed_scale; the
## exports below when there's no elf).

## Grid spacing (m).
@export_range(0.05, 1.0, 0.05) var cell := 0.25
## The area searched (board x by z).
@export var bounds := Rect2(-12, -9, 24, 15.2)
## Height (m) of the blocking sphere's centre.
@export_range(0.1, 2.0, 0.05) var probe_height := 0.5
## Used when there's no elf to read the radius and speed from.
@export_range(0.05, 1.0, 0.01) var fallback_radius := 0.32
@export_range(0.1, 10.0, 0.1) var fallback_carry_speed := 1.5
## Label height (m) above the top of each home's roof.
@export_range(0.0, 5.0, 0.1) var label_rise := 0.8
@export_range(8, 512) var font_size := 160
@export var text_color := Color(1, 1, 1)
@export var no_path_color := Color(1, 0.25, 0.2)
## Width (m) of each walk's line.
@export_range(0.02, 1.0, 0.01) var path_width := 0.18
## Height (m) of the lines above the ground (clear of path strips).
@export_range(0.0, 0.5, 0.01) var path_rise := 0.06

const ACTION := &"distance_view"

## One per home after a measure: {home: GreyboxHome, distance: float (-1 for
## no path), time: float (-1 for no path), text: String, points:
## PackedVector3Array (the walk on the ground; empty for no path)}.
var results: Array[Dictionary] = []

var _shown := false
var _measure_queued := false
var _labels: Array[Label3D] = []
var _paths: Array[MeshInstance3D] = []


func _ready() -> void:
	add_to_group(&"distance_debugs")


func _unhandled_input(event: InputEvent) -> void:
	var pressed := false
	if InputMap.has_action(ACTION):
		pressed = event.is_action_pressed(ACTION, false, true)
	else:
		var key := event as InputEventKey
		pressed = key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F3
	if pressed:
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


## The walk lines on show, one per reachable home in results order (empty
## while hidden or not yet measured).
func get_paths() -> Array[MeshInstance3D]:
	return _paths


func _physics_process(_delta: float) -> void:
	if _measure_queued:
		_measure_queued = false
		measure()


## Measures every home of the current layout and puts up their labels.
func measure() -> void:
	_clear_labels()
	results.clear()
	var start := start_node()
	var homes := find_homes()
	if start == null or homes.is_empty():
		push_warning("DistanceDebug: no package counter or homes to measure")
		return
	var elf := _first_in_group(&"players")
	var speed := carry_speed(elf)
	var radius := elf_radius(elf)
	var gates := PackedVector3Array()
	for home in homes:
		gates.append(gate_point(home))
	var routes := WalkDistances.routes(get_world_3d().direct_space_state,
			counter_point(start), gates, bounds, radius, cell, probe_height)
	for i in homes.size():
		var d: float = routes[i].distance
		var points: PackedVector3Array = routes[i].points
		var time := d / speed if d >= 0.0 else -1.0
		var text := label_text(d, speed)
		results.append({home = homes[i], distance = d, time = time, text = text, points = points})
		_add_label(homes[i], text, d >= 0.0)
		if points.size() >= 2:
			_add_path(points, homes[i].roof_color)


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


## What delivery walks start from: the first PackageCounter (group
## "package_counters"), or the first PackageShelf (group "package_shelves") on
## a board with no counter, or null.
func start_node() -> Node3D:
	var counter := _first_in_group(&"package_counters") as Node3D
	return counter if counter else _first_in_group(&"package_shelves") as Node3D


## Where a delivery walk starts: 1 m in front of the middle of [param counter]
## (a PackageCounter, or a PackageShelf; its front faces its local +Z, out of
## the post office), on the ground.
static func counter_point(counter: Node3D) -> Vector3:
	var front := counter.global_basis.z
	front.y = 0.0
	var point := counter.global_position + front.normalized()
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


## A flat unshaded ribbon path_width wide along [param points], path_rise
## above the ground. Each segment runs half a width past its ends so corners
## close up.
func _add_path(points: PackedVector3Array, color: Color) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := path_width * 0.5
	var up := Vector3.UP * path_rise
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var along := Vector3(b.x - a.x, 0.0, b.z - a.z)
		if along.length_squared() < 0.000001:
			continue
		along = along.normalized() * half
		var side := Vector3(-along.z, 0.0, along.x)
		var p0 := a - along - side + up
		var p1 := a - along + side + up
		var p2 := b + along + side + up
		var p3 := b + along - side + up
		for p in [p0, p1, p2, p0, p2, p3]:
			mesh.surface_add_vertex(p)
	mesh.surface_end()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	var line := MeshInstance3D.new()
	line.mesh = mesh
	line.material_override = material
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)
	line.global_transform = Transform3D.IDENTITY
	_paths.append(line)


func _clear_labels() -> void:
	for label in _labels:
		if is_instance_valid(label):
			label.queue_free()
	_labels.clear()
	for line in _paths:
		if is_instance_valid(line):
			line.queue_free()
	_paths.clear()


func _first_in_group(group: StringName) -> Node:
	if not is_inside_tree():
		return null
	for node in get_tree().get_nodes_in_group(group):
		if not node.is_queued_for_deletion():
			return node
	return null
