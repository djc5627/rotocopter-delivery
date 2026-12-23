extends GameTest
## The board camera (CameraRig): the whole-board framing fits the board
## rectangle tightly at the viewport's aspect. Zoom to fit, the default, looks
## at the same spot and only zooms: out while an elf is near the edge of the
## zoomed-in picture, and back in once they're all clear of it, with a gap
## between the two. camera_mode switches to the whole board, which never moves.
## Builds its own scene with two stand-in Node3Ds in group "players".
##
## The headless window starts at 64 x 64, so the test sets root.size itself
## (after the first frame; a size set before it doesn't stick).
## The aspect checks compare 16:9 with 4:3: at the default angle the board's
## depth limits the fit down to an aspect of about 1.59, so 16:9 and 16:10
## frame it the same. The tight-fit check runs at 4:3, where the width
## limits: at 16:9 the near corners land exactly on the frustum's edge at
## 0.9x with the default margin, so that check would pass or fail by rounding.

const CAMERA_SCENE := "res://camera/camera_rig.tscn"
const SIZE_16_9 := Vector2i(1920, 1080)
const SIZE_4_3 := Vector2i(1600, 1200)

var rig: CameraRig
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
	check("starts in zoom to fit", rig.mode == CameraRig.Mode.ZOOM_TO_FIT, "mode %d" % rig.mode)
	await _check_edge_zoom()
	await _press(KEY_C)
	check("camera_mode switches to the whole board", rig.mode == CameraRig.Mode.WHOLE_BOARD, "mode %d" % rig.mode)
	# The framing checks use the plain whole-board framing; the game's own zoom
	# and focus are checked on their own (_check_zoom_and_focus).
	rig.zoom = 1.0
	rig.focus = Vector2.ZERO
	await wait_frames(2)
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

	# camera_mode (key C) switches back, and the elf at the edge counts again.
	p2.global_position = Vector3(20, 0, 0)
	await _press(KEY_C)
	await wait_seconds(0.5)
	check("camera_mode switches back to zoom to fit", rig.mode == CameraRig.Mode.ZOOM_TO_FIT and rig.is_zoomed_out(),
			"mode %d" % rig.mode)


func _build_scene() -> void:
	var world := Node3D.new()
	root.add_child(world)
	rig = (load(CAMERA_SCENE) as PackedScene).instantiate()
	default_zoom = rig.zoom
	default_focus = rig.focus
	world.add_child(rig)
	p1 = Node3D.new()
	p1.position = Vector3(-1, 0, 0)
	p1.add_to_group("players")
	world.add_child(p1)
	p2 = Node3D.new()
	p2.position = Vector3(1, 0, 0)
	p2.add_to_group("players")
	world.add_child(p2)


## Zoom to fit, with the scene's own framing: an elf near the edge zooms it out
## to zoom_out, and it comes back in only once the elf is edge_in from the edge.
func _check_edge_zoom() -> void:
	var close := rig.whole_board_distance() / rig.zoom
	var far := rig.whole_board_distance() / rig.zoom_out
	var look := rig.look_point()
	p1.global_position = Vector3(-2, 0, -1)
	p2.global_position = Vector3(4, 0, 2)
	await wait_seconds(1.0)
	check("elves in the middle: zoomed in", absf(rig.view_distance() - close) < 0.01 and not rig.is_zoomed_out(),
			"%.2f m, want %.2f m" % [rig.view_distance(), close])
	check("zoomed out is further away", far > close + 5.0, "%.1f m, %.1f m" % [far, close])

	# Each side of the picture in turn: just inside the line it stays in, just
	# past it, it goes out.
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		p2.global_position = look + side * _reach(side, rig.edge_out + 0.01)
		await wait_seconds(0.5)
		check("%s: not yet near the edge, zoomed in" % side, absf(rig.view_distance() - close) < 0.01,
				"%.2f m at %s" % [rig.view_distance(), p2.global_position])
		p2.global_position = look + side * _reach(side, rig.edge_out - 0.01)
		await wait_frames(3)
		check("%s: it eases out, no jump" % side, rig.view_distance() > close and rig.view_distance() < far - 1.0,
				"%.2f m" % rig.view_distance())
		await wait_seconds(3.0)
		check("%s: near the edge, zoomed out" % side, absf(rig.view_distance() - far) < 0.05,
				"%.2f m, want %.2f m" % [rig.view_distance(), far])
		# Between the two lines it stays out; past the inner one it comes in.
		p2.global_position = look + side * _reach(side, (rig.edge_out + rig.edge_in) * 0.5)
		await wait_seconds(1.0)
		check("%s: between the lines, still out" % side, absf(rig.view_distance() - far) < 0.05,
				"%.2f m" % rig.view_distance())
		p2.global_position = look + side * _reach(side, rig.edge_in + 0.01)
		await wait_seconds(3.0)
		check("%s: clear of the edge, back in" % side, absf(rig.view_distance() - close) < 0.05,
				"%.2f m, want %.2f m" % [rig.view_distance(), close])
	check("it looked at the same spot all along", rig.look_point().is_equal_approx(look), "%s" % rig.look_point())
	p2.global_position = Vector3(1, 0, 0)
	await wait_seconds(3.0)


## How far from the look-at point an elf going [param side] is when its feet or
## head are [param room] (a share of the screen's height) from the edge of the
## zoomed-in picture, by the camera's own projection. Call it zoomed in.
func _reach(side: Vector3, room: float) -> float:
	var saved := rig.camera.global_transform
	rig.camera.global_position = rig.look_point() + saved.basis.z * (rig.whole_board_distance() / rig.zoom)
	var size := root.get_visible_rect().size
	var low := 0.0
	var high := 40.0
	for i in 30:
		var middle := (low + high) * 0.5
		var least := INF
		for height: float in [0.0, CameraRig.ELF_HEIGHT]:
			var at := rig.camera.unproject_position(rig.look_point() + side * middle + Vector3.UP * height)
			least = minf(least, minf(minf(at.x, size.x - at.x), minf(at.y, size.y - at.y)) / size.y)
		if least > room:
			low = middle
		else:
			high = middle
	rig.camera.global_transform = saved
	return low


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
