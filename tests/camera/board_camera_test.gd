extends GameTest
## The board camera (BoardCamera): whole-board mode frames the board
## rectangle tightly at the viewport's aspect and stays still; camera_mode
## switches to zoom-to-fit, which follows the middle of the players, stays
## between min_distance and whole_board_distance(), and keeps its look-at
## point on the board. Builds its own scene with two stand-in Node3Ds in
## group "players".
##
## The headless window starts at 64 x 64, so the test sets root.size itself
## (after the first frame; a size set before it doesn't stick).
## The aspect checks compare 16:9 with 4:3: at the default angle the board's
## depth limits the fit down to an aspect of about 1.59, so 16:9 and 16:10
## frame it the same. The tight-fit check runs at 4:3, where the width
## limits: at 16:9 the near corners land exactly on the frustum's edge at
## 0.9x with the default margin, so that check would pass or fail by rounding.

const CAMERA_SCENE := "res://camera/board_camera.tscn"
const SIZE_16_9 := Vector2i(1920, 1080)
const SIZE_4_3 := Vector2i(1600, 1200)

var rig: BoardCamera
var p1: Node3D
var p2: Node3D
var default_zoom := 1.0
var default_focus := Vector2.ZERO


func run() -> void:
	# Set after the first frame: a size set before it is overwritten.
	await wait_frames(1)
	root.size = SIZE_16_9
	_build_scene()
	await wait_frames(3)
	var visible := root.get_visible_rect().size
	check("viewport is 16:9", absf(visible.x / visible.y - 16.0 / 9.0) < 0.01, "%s" % visible)
	var camera := rig.camera

	# Whole board: every corner on screen.
	check("starts in whole-board mode", rig.mode == BoardCamera.Mode.WHOLE_BOARD, "mode %d" % rig.mode)
	_check_corners_in("whole board at 16:9")

	# Tight fit (at 4:3, see above): 0.9x as far along the view line loses a corner.
	root.size = SIZE_4_3
	await wait_frames(2)
	_check_corners_in("whole board at 4:3")
	var saved := camera.global_transform
	var look := rig.look_point()
	camera.global_position = look + (saved.origin - look) * 0.9
	var outside := _corners_outside()
	check("tight fit: at 0.9x distance a corner leaves the frustum", outside > 0,
			"%d corners outside at %.2f m" % [outside, rig.whole_board_distance() * 0.9])
	camera.global_transform = saved
	await wait_frames(1)

	# A different aspect ratio changes the distance and still fits.
	var distance_4_3 := rig.whole_board_distance()
	root.size = SIZE_16_9
	await wait_frames(2)
	var distance_16_9 := rig.whole_board_distance()
	check("aspect change changes whole_board_distance()", absf(distance_4_3 - distance_16_9) > 0.5,
			"4:3 %.2f m, 16:9 %.2f m" % [distance_4_3, distance_16_9])
	check("camera sits at whole_board_distance() at 16:9",
			absf(camera.global_position.distance_to(rig.look_point()) - distance_16_9) < 0.01,
			"%.2f m" % camera.global_position.distance_to(rig.look_point()))
	_check_corners_in("whole board back at 16:9")
	await _check_zoom_and_focus()

	# Whole board doesn't move when the players do.
	var before := camera.global_transform
	p1.global_position = Vector3(-8, 0, 5)
	p2.global_position = Vector3(10, 0, -7)
	await wait_seconds(0.5)
	check("whole-board camera stays put when players move", camera.global_transform.is_equal_approx(before),
			"moved %.4f m" % camera.global_position.distance_to(before.origin))

	# camera_mode (key C) switches to zoom-to-fit and back.
	await _press(KEY_C)
	check("camera_mode switches to zoom-to-fit", rig.mode == BoardCamera.Mode.ZOOM_TO_FIT, "mode %d" % rig.mode)
	await _press(KEY_C)
	check("camera_mode switches back to whole board", rig.mode == BoardCamera.Mode.WHOLE_BOARD, "mode %d" % rig.mode)
	await _press(KEY_C)

	# Zoom to fit, players 2 m apart near the centre: settles at min_distance.
	p1.global_position = Vector3(-1, 0, 1)
	p2.global_position = Vector3(1, 0, 1)
	await wait_seconds(3.0)
	var distance := camera.global_position.distance_to(rig.look_point())
	check("zoom to fit settles at min_distance", absf(distance - rig.min_distance) < 0.05,
			"%.2f m (min %.1f)" % [distance, rig.min_distance])
	var middle := (p1.global_position + p2.global_position) * 0.5
	check("zoom to fit looks at the players' middle", rig.look_point().distance_to(Vector3(middle.x, 0, middle.z)) < 0.05,
			"look %s, middle %s" % [rig.look_point(), middle])

	# Players at opposite corners: pulls back, never past whole_board_distance().
	var half := rig.board_size * 0.5
	p1.global_position = Vector3(-half.x, 0, -half.y)
	p2.global_position = Vector3(half.x, 0, half.y)
	var whole := rig.whole_board_distance()
	var furthest := 0.0
	for i in 180:
		await wait_frames(1)
		furthest = maxf(furthest, camera.global_position.distance_to(rig.look_point()))
	distance = camera.global_position.distance_to(rig.look_point())
	check("zoom to fit pulls back for players far apart", distance > rig.min_distance + 5.0,
			"%.2f m" % distance)
	check("zoom to fit never goes past whole_board_distance()", furthest <= whole + 0.01,
			"furthest %.2f m, whole board %.2f m" % [furthest, whole])
	check("both players in the frustum", camera.is_position_in_frustum(p1.global_position)
			and camera.is_position_in_frustum(p2.global_position),
			"p1 %s, p2 %s" % [camera.is_position_in_frustum(p1.global_position),
			camera.is_position_in_frustum(p2.global_position)])

	# Players at and past the edge: the look-at point stays on the board.
	p1.global_position = Vector3(half.x, 0, 0)
	p2.global_position = Vector3(half.x + 6.0, 0, half.y + 6.0)
	await wait_seconds(3.0)
	var point := rig.look_point()
	check("look-at point stays inside the board", absf(point.x) <= half.x + 0.01 and absf(point.z) <= half.y + 0.01,
			"look %s, board half %s" % [point, half])


func _build_scene() -> void:
	var world := Node3D.new()
	root.add_child(world)
	rig = (load(CAMERA_SCENE) as PackedScene).instantiate()
	# The framing checks use the plain whole-board framing; the game's own zoom
	# and focus are checked on their own (_check_zoom_and_focus).
	default_zoom = rig.zoom
	default_focus = rig.focus
	rig.zoom = 1.0
	rig.focus = Vector2.ZERO
	world.add_child(rig)
	p1 = Node3D.new()
	p1.position = Vector3(-1, 0, 0)
	p1.add_to_group("players")
	world.add_child(p1)
	p2 = Node3D.new()
	p2.position = Vector3(1, 0, 0)
	p2.add_to_group("players")
	world.add_child(p2)


## The board rectangle's corners in world space.
func _corners() -> Array[Vector3]:
	var half := rig.board_size * 0.5
	var corners: Array[Vector3] = []
	for c: Vector3 in [Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, -half.y),
			Vector3(-half.x, 0, half.y), Vector3(half.x, 0, half.y)]:
		corners.append(rig.global_transform * c)
	return corners


func _corners_outside() -> int:
	var count := 0
	for c in _corners():
		if not rig.camera.is_position_in_frustum(c):
			count += 1
	return count


## With the scene's own zoom and focus, the whole-board camera looks at focus
## from whole_board_distance() / zoom; then they go back to 1 and the centre.
func _check_zoom_and_focus() -> void:
	rig.zoom = default_zoom
	rig.focus = default_focus
	await wait_frames(2)
	var want := rig.whole_board_distance() / default_zoom
	var distance := rig.camera.global_position.distance_to(rig.look_point())
	check("the scene zooms in past the whole board", default_zoom > 1.0, "zoom %.2f" % default_zoom)
	check("zoomed, it sits at whole_board_distance() / zoom", absf(distance - want) < 0.01,
			"%.2f m, want %.2f m" % [distance, want])
	check("zoomed, it looks at focus", rig.look_point().distance_to(Vector3(default_focus.x, 0, default_focus.y)) < 0.01,
			"%s" % rig.look_point())
	rig.zoom = 1.0
	rig.focus = Vector2.ZERO
	await wait_frames(2)


func _check_corners_in(label: String) -> void:
	var outside := _corners_outside()
	var size := root.get_visible_rect().size
	check(label + ": all four corners in the frustum", outside == 0,
			"%d outside, aspect %.3f" % [outside, size.x / size.y])


## Presses and releases a key (a real key event, not an injected action).
func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await wait_frames(2)
