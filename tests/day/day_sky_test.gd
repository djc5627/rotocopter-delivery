extends GameTest
## DaySky: in the countdown the sun is at sunrise elevation and yaw; at day
## progress 0.5 it eases to noon elevation, yaw 0 and the noon colour; once
## the day ends (here by strikes, at progress 0.5) it eases to sunset (yaw
## near sunset_yaw, sunset colour, low energy) and the sky's horizon is
## tinted. Serving one customer doesn't jump the sun in one frame. The
## scene's Environment, Sky and sky material are never changed (DaySky works
## on a copy). Builds its own worlds: a floor, a row of GreyboxHomes, a
## CustomerSpawner (auto_start off), a BoardDeliveries and a BoardDay, plus a
## sun, a WorldEnvironment with a ProceduralSkyMaterial sky and the DaySky.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const HOME_COUNT := 4
const SEED := 2468
const START_HORIZON := Color(0.98, 0.86, 0.82)
## Seconds to let the shown time settle on its target (several ease_times).
const SETTLE_EASES := 6.0
const ANGLE_TOLERANCE := 1.5

var world: Node3D
var day: BoardDay
var spawner: CustomerSpawner
var deliveries: BoardDeliveries
var sun: DirectionalLight3D
var world_env: WorldEnvironment
var sky: DaySky
## The environment the "scene" gave the WorldEnvironment, and its sky parts.
var original_env: Environment
var original_sky: Sky
var original_material: ProceduralSkyMaterial


func run() -> void:
	await _test_through_the_day()
	await _test_no_jump()


## Countdown at sunrise, noon at progress 0.5, sunset after the end, and the
## scene's environment untouched.
func _test_through_the_day() -> void:
	await _build_world([4], [4])
	await wait_frames(3)
	check("countdown: state COUNTDOWN", day.state == BoardDay.State.COUNTDOWN, "state %d" % day.state)
	check("countdown: sun at sunrise elevation", _near(_elevation(), sky.sunrise_elevation),
			"%.2f, want %.2f" % [_elevation(), sky.sunrise_elevation])
	check("countdown: sun at sunrise yaw", _near(_yaw(), sky.sunrise_yaw),
			"%.2f, want %.2f" % [_yaw(), sky.sunrise_yaw])
	check("countdown: warm sunrise colour", _color_near(sun.light_color, sky.sunrise_color),
			"%s, want %s" % [sun.light_color, sky.sunrise_color])
	check("the WorldEnvironment has its own copy of the environment",
			world_env.environment != original_env and world_env.environment.sky != original_sky
			and world_env.environment.sky.sky_material != original_material)

	# Half the day's customers served: progress 0.5.
	day.start_now()
	for i in spawner.day_customers() / 2:
		deliveries.delivered.emit("mailbox", null, Vector3.ZERO)
	check("half served: progress 0.5", is_equal_approx(day.day_progress(), 0.5), "%.2f" % day.day_progress())
	await wait_seconds(sky.ease_time * SETTLE_EASES)
	check("midday: sun near noon elevation", _near(_elevation(), sky.noon_elevation),
			"%.2f, want %.2f" % [_elevation(), sky.noon_elevation])
	check("midday: sun yaw near 0", _near(_yaw(), 0.0), "%.2f" % _yaw())
	check("midday: noon colour", _color_near(sun.light_color, sky.noon_color),
			"%s, want %s" % [sun.light_color, sky.noon_color])
	check("midday: full energy", absf(sun.light_energy - 1.0) < 0.02, "%.3f" % sun.light_energy)
	check("midday: horizon near its start", _color_near(_horizon(), START_HORIZON),
			"%s, start %s" % [_horizon(), START_HORIZON])

	# Out of strikes with the day half done: the sun still goes to sunset.
	day.end_day(true)
	await wait_seconds(sky.ease_time * SETTLE_EASES)
	check("after the end: progress still 0.5", is_equal_approx(day.day_progress(), 0.5),
			"%.2f" % day.day_progress())
	check("after the end: sun near sunset yaw", _near(_yaw(), sky.sunset_yaw),
			"%.2f, want %.2f" % [_yaw(), sky.sunset_yaw])
	check("after the end: sun low again", _near(_elevation(), sky.sunrise_elevation),
			"%.2f, want %.2f" % [_elevation(), sky.sunrise_elevation])
	check("after the end: warm sunset colour", _color_near(sun.light_color, sky.sunset_color),
			"%s, want %s" % [sun.light_color, sky.sunset_color])
	check("after the end: low sun energy", absf(sun.light_energy - sky.low_sun_energy) < 0.02,
			"%.3f, want %.3f" % [sun.light_energy, sky.low_sun_energy])
	var tinted := START_HORIZON.lerp(sky.sunset_color, sky.sky_tint)
	check("after the end: the shown horizon is tinted toward the sun", _color_near(_horizon(), tinted)
			and not _color_near(_horizon(), START_HORIZON), "%s, want %s" % [_horizon(), tinted])
	check("the scene's sky material is unchanged",
			original_material.sky_horizon_color.is_equal_approx(START_HORIZON),
			"%s" % original_material.sky_horizon_color)
	check("the scene's environment still has its own sky",
			original_env.sky == original_sky and original_sky.sky_material == original_material)
	check("the sun never goes dark", sun.light_energy > 0.5 and _elevation() > 0.0,
			"energy %.2f, elevation %.2f" % [sun.light_energy, _elevation()])


## One serve of a two-customer day moves the target from 0 to 0.5; in one
## frame the sun turns only a little, then it gets there.
func _test_no_jump() -> void:
	await _build_world([2], [2])
	day.start_now()
	await wait_frames(3)
	var before := _sun_direction()
	deliveries.delivered.emit("mailbox", null, Vector3.ZERO)
	check("one serve: target jumps to 0.5", is_equal_approx(sky.target_time(), 0.5), "%.2f" % sky.target_time())
	await wait_frames(1)
	var turned := rad_to_deg(before.angle_to(_sun_direction()))
	check("one serve: the sun turns only a little in one frame", turned < 3.0,
			"%.2f degrees" % turned)
	check("one serve: the sun starts moving", turned > 0.0, "%.4f degrees" % turned)
	await wait_seconds(sky.ease_time * SETTLE_EASES)
	check("one serve: the sun gets to noon", _near(_elevation(), sky.noon_elevation)
			and _near(_yaw(), 0.0), "elevation %.2f, yaw %.2f" % [_elevation(), _yaw()])


func _elevation() -> float:
	return -sun.rotation_degrees.x


func _yaw() -> float:
	return sun.rotation_degrees.y


func _sun_direction() -> Vector3:
	return -sun.global_transform.basis.z


func _horizon() -> Color:
	return (world_env.environment.sky.sky_material as ProceduralSkyMaterial).sky_horizon_color


func _near(a: float, b: float) -> bool:
	return absf(a - b) <= ANGLE_TOLERANCE


func _color_near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.02 and absf(a.g - b.g) < 0.02 and absf(a.b - b.b) < 0.02


## Clears the last world and builds a new one: a floor, HOME_COUNT homes, a
## spawner with the given phases, deliveries, the day, a sun, a
## WorldEnvironment and the DaySky.
func _build_world(customers: Array, waiting: Array) -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 40)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	for i in HOME_COUNT:
		var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 10.0 - 15.0, 0, 0)
		world.add_child(home)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = false
	spawner.patience_time = 300.0
	spawner.phase_customers = PackedInt32Array(customers)
	spawner.phase_waiting = PackedInt32Array(waiting)
	world.add_child(spawner)
	deliveries = BoardDeliveries.new()
	world.add_child(deliveries)
	day = BoardDay.new()
	day.spawner = spawner
	day.deliveries = deliveries
	world.add_child(day)

	sun = DirectionalLight3D.new()
	world.add_child(sun)
	original_material = ProceduralSkyMaterial.new()
	original_material.sky_horizon_color = START_HORIZON
	original_sky = Sky.new()
	original_sky.sky_material = original_material
	original_env = Environment.new()
	original_env.background_mode = Environment.BG_SKY
	original_env.sky = original_sky
	world_env = WorldEnvironment.new()
	world_env.environment = original_env
	world.add_child(world_env)

	sky = DaySky.new()
	sky.day = day
	sky.sun = sun
	sky.world_environment = world_env
	world.add_child(sky)
