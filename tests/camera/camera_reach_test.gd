extends GameTest
## What CameraRig measures from the camera moves with it: with a shorter lens it
## sits much nearer, and the fog and shadows come along. The near plane cuts off
## nothing on the board with either lens.

const CAMERA_SCENE := "res://camera/camera_rig.tscn"
## A short lens, in degrees.
const SHORT_LENS := 40.0


func run() -> void:
	await wait_frames(1)
	root.size = Vector2i(1920, 1080)
	var world := Node3D.new()
	root.add_child(world)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.add_to_group(&"suns")
	world.add_child(sun)
	var rig := (load(CAMERA_SCENE) as PackedScene).instantiate() as CameraRig
	world.add_child(rig)
	await wait_frames(2)
	_check_near("the game's lens", rig)
	var distance := rig.view_distance()
	var fog := environment.environment.fog_depth_begin
	var shadow := sun.directional_shadow_max_distance

	rig.fov = SHORT_LENS
	# No easing: it jumps to the new framing.
	rig.mode = CameraRig.Mode.WHOLE_BOARD
	await wait_frames(2)
	var further := rig.view_distance() - distance
	check("a shorter lens sits much nearer", further < -20.0, "%.1f m" % further)
	check("the fog moves with it", is_equal_approx(environment.environment.fog_depth_begin - fog, further),
			"%.1f m" % (environment.environment.fog_depth_begin - fog))
	check("and the shadows", is_equal_approx(sun.directional_shadow_max_distance - shadow, further),
			"%.1f m" % (sun.directional_shadow_max_distance - shadow))
	_check_near("a short lens", rig)


## The near plane is in front of everything on the board.
func _check_near(label: String, rig: CameraRig) -> void:
	var nearest := INF
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			# As high as a balloon goes while it's on the screen.
			var top := Vector3(rig.board_size.x * 0.5 * x, 8.0, rig.board_size.y * 0.5 * z)
			nearest = minf(nearest, -(rig.camera.global_transform.affine_inverse() * top).z)
	check("%s: the near plane is in front of the board" % label, rig.camera.near < nearest,
			"near %.1f, nearest %.1f" % [rig.camera.near, nearest])
