extends GameTest
## BoardTouchControls' debug button row: skip, next map, previous map and
## distances, from the top-right corner leftwards, each shown only when what
## it drives is on the board. Holding next or previous for layout_hold_time
## switches once (lifting early cancels); a tap on distances toggles the
## DistanceDebug; no button acts the elf.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const CONTROLS_SCENE := "res://ui/touch_controls/board_touch_controls.tscn"

var elf: Elf
var touch: BoardTouchControls
var world: Node3D


func run() -> void:
	_build_scene()
	await wait_frames(3)
	check("no buttons with nothing to drive", touch.debug_buttons().is_empty(), str(touch.debug_buttons()))

	var loader := _fake(LayoutLoader, "var nexts := 0\nvar previouses := 0\n"
			+ "func next_layout() -> void:\n\tnexts += 1\n"
			+ "func previous_layout() -> void:\n\tpreviouses += 1\n") as LayoutLoader
	world.add_child(loader)
	loader.layouts = [PackedScene.new()] as Array[PackedScene]
	var debug := _fake(DistanceDebug, "func measure() -> void:\n\tpass\n") as DistanceDebug
	world.add_child(debug)
	await wait_frames(2)
	check("one layout: no map buttons", not touch.is_button_shown(BoardTouchControls.NEXT_MAP)
			and not touch.is_button_shown(BoardTouchControls.PREVIOUS_MAP), str(touch.debug_buttons()))
	loader.layouts = [PackedScene.new(), PackedScene.new()] as Array[PackedScene]
	var skip := _fake(RunDebugSkip, "func skip() -> void:\n\tpass\n")
	world.add_child(skip)
	await wait_frames(2)

	var ids := touch.debug_buttons()
	var expected: Array[StringName] = [BoardTouchControls.SKIP, BoardTouchControls.NEXT_MAP,
			BoardTouchControls.PREVIOUS_MAP, BoardTouchControls.DISTANCES]
	check("all four buttons show, skip first", ids == expected, str(ids))
	var screen := root.get_visible_rect().size
	var ok := true
	for i in ids.size():
		var at := touch.button_center(ids[i])
		ok = ok and at.y < screen.y * 0.15
		if i > 0:
			var prev := touch.button_center(ids[i - 1])
			ok = ok and at.x < prev.x and prev.x - at.x >= touch.skip_radius * 2.0
	check("they run leftwards along the top without overlapping", ok,
			str(ids.map(func(id: StringName) -> Vector2: return touch.button_center(id))))
	check("skip stays in the corner", touch.skip_button_center().x > screen.x * 0.85)

	var presses := elf.act_presses
	# Distances: a tap toggles.
	var at_distances := touch.button_center(BoardTouchControls.DISTANCES)
	await _touch(0, at_distances, true)
	await _touch(0, at_distances, false)
	check("a tap on distances shows them", debug.is_shown())
	await _touch(0, at_distances, true)
	await _touch(0, at_distances, false)
	check("another tap hides them", not debug.is_shown())

	# Previous: half a hold does nothing, a full hold switches back once.
	var at_previous := touch.button_center(BoardTouchControls.PREVIOUS_MAP)
	await _touch(0, at_previous, true)
	await wait_seconds(touch.layout_hold_time * 0.5)
	check("half a hold fills about half the ring",
			touch.button_progress(BoardTouchControls.PREVIOUS_MAP) > 0.3, "%.2f" % touch.button_progress(BoardTouchControls.PREVIOUS_MAP))
	await _touch(0, at_previous, false)
	await wait_seconds(touch.layout_hold_time)
	check("lifting early never switches", loader.get("previouses") == 0 and loader.get("nexts") == 0)
	await _touch(0, at_previous, true)
	await wait_seconds(touch.layout_hold_time * 2.5)
	await _touch(0, at_previous, false)
	check("a full previous hold goes back once", loader.get("previouses") == 1 and loader.get("nexts") == 0,
			"%d previous, %d next" % [loader.get("previouses"), loader.get("nexts")])

	# Next: a full hold goes forward once.
	var at_next := touch.button_center(BoardTouchControls.NEXT_MAP)
	await _touch(0, at_next, true)
	await wait_seconds(touch.layout_hold_time + 0.2)
	await _touch(0, at_next, false)
	check("a full next hold goes forward once", loader.get("nexts") == 1 and loader.get("previouses") == 1,
			"%d next, %d previous" % [loader.get("nexts"), loader.get("previouses")])
	check("no button acts the elf", elf.act_presses == presses, "%d presses" % (elf.act_presses - presses))

	# Without the skip, next map takes the corner.
	skip.queue_free()
	await wait_frames(2)
	check("without a skip, next map is in the corner",
			touch.debug_buttons().front() == BoardTouchControls.NEXT_MAP
			and touch.button_center(BoardTouchControls.NEXT_MAP).x > screen.x * 0.85,
			str(touch.debug_buttons()))


## A node of [param base]'s class whose script adds [param body].
func _fake(base: GDScript, body: String) -> Node:
	var script := GDScript.new()
	script.source_code = "extends \"%s\"\n%s" % [base.resource_path, body]
	script.reload()
	var node := Node3D.new() if base == DistanceDebug else Node.new()
	node.set_script(script)
	return node


func _build_scene() -> void:
	world = Node3D.new()
	root.add_child(world)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	world.add_child(floor)
	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	world.add_child(elf)
	touch = (load(CONTROLS_SCENE) as PackedScene).instantiate()
	touch.always_show = true
	world.add_child(touch)


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	# Events arrive in window pixels; the stretch maps them to the viewport.
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
