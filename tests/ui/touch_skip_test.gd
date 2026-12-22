extends GameTest
## TouchControls' debug skip button: shown in the top-right corner only
## with an enabled RunDebugSkip; holding it for skip_hold_time calls skip()
## once, lifting early cancels, and a finger on it never acts the elf.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const CONTROLS_SCENE := "res://ui/touch_controls/touch_controls.tscn"

var elf: Elf
var touch: TouchControls
var world: Node3D


func run() -> void:
	_build_scene()
	await wait_frames(3)
	var screen := root.get_visible_rect().size
	check("no button without a RunDebugSkip", not touch.is_skip_button_shown())

	var skip := _fake_skip()
	world.add_child(skip)
	await wait_frames(2)
	check("the button shows with a RunDebugSkip", touch.is_skip_button_shown())
	var at := touch.skip_button_center()
	check("the button sits at the top right, under the tickets",
			at.x > screen.x * 0.85 and at.y < screen.y * 0.25, str(at))

	# Lifting early cancels.
	var presses := elf.grab_presses
	await _touch(0, at, true)
	await wait_seconds(touch.skip_hold_time * 0.5)
	var progress := touch.skip_progress()
	check("half a hold fills about half the ring", progress > 0.3 and progress < 0.8, "%.2f" % progress)
	check("half a hold doesn't skip", skip.get("calls") == 0, str(skip.get("calls")))
	check("the button doesn't act the elf", elf.grab_presses == presses and not elf.grab_held(),
			"%d presses" % (elf.grab_presses - presses))
	await _touch(0, at, false)
	check("lifting resets the ring", touch.skip_progress() == 0.0)
	await wait_seconds(touch.skip_hold_time)
	check("lifting early never skips", skip.get("calls") == 0, str(skip.get("calls")))

	# A full hold skips once, however long it's held.
	await _touch(0, at, true)
	await wait_seconds(touch.skip_hold_time + 0.2)
	check("a full hold skips", skip.get("calls") == 1, str(skip.get("calls")))
	await wait_seconds(touch.skip_hold_time * 2.0)
	check("holding on skips only once", skip.get("calls") == 1, str(skip.get("calls")))
	await _touch(0, at, false)
	check("still no action from the button", elf.grab_presses == presses,
			"%d presses" % (elf.grab_presses - presses))

	# A disabled skip hides the button; a touch there is the action half again.
	skip.enabled = false
	await wait_frames(2)
	check("no button with the skip disabled", not touch.is_skip_button_shown())
	await _touch(1, at, true)
	check("the corner acts the elf without the button", elf.grab_held() and elf.grab_presses == presses + 1,
			"held %s" % elf.grab_held())
	await _touch(1, at, false)


## A RunDebugSkip whose skip() only counts calls.
func _fake_skip() -> RunDebugSkip:
	var script := GDScript.new()
	script.source_code = "extends RunDebugSkip\nvar calls := 0\nfunc skip() -> void:\n\tcalls += 1\n"
	script.reload()
	var node := Node.new()
	node.set_script(script)
	return node as RunDebugSkip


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
