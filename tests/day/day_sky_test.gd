extends GameTest
## DaySky: in the countdown the sun is at sunrise elevation and yaw; once the
## countdown ends, at the day's first moments, the target is dawn_length and
## the sun eases out of the sunrise (no warmth, grade hidden); at half time
## (day progress 0.5) it eases to noon elevation, yaw 0 and the noon colour;
## once the day ends (here out of time, put in by hand at half time) progress
## is 1 and it eases to sunset (yaw near sunset_yaw, sunset colour, low
## energy) and the sky's horizon is tinted. The early bell's jump to 1 doesn't
## jump the sun in one frame. The
## scene's Environment, Sky and sky material are never changed (DaySky works
## on a copy). The day grade is the sunrise grade (visible) in the countdown,
## hidden (alpha 0) at noon, the sunset grade after the end, and hidden with
## grade_strength 0; its alpha is grade_alpha * warmth; it isn't a multiply,
## ignores the mouse, fills the screen and sits under every HUD CanvasLayer.
## The sun keeps full energy at the ends by default. Warmth is 1 at t = 0 and
## 1, 0 between dawn_length and 1 - dusk_length, and between the two halfway
## through the dawn; elevation is noon elevation in plain daylight (t 0.3,
## 0.5). Builds its own worlds: a floor, a row of Homes, a
## CustomerSpawner (auto_start off), a Deliveries and a Day, plus a
## sun, a WorldEnvironment with a ProceduralSkyMaterial sky and the DaySky.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const HOME_COUNT := 4
const SEED := 2468
const START_HORIZON := Color(0.98, 0.86, 0.82)
## Seconds to let the shown time settle on its target (several ease_times).
const SETTLE_EASES := 6.0
const ANGLE_TOLERANCE := 1.5

var world: Node3D
var day: Day
var spawner: CustomerSpawner
var deliveries: Deliveries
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
	await _test_grade_setup()
	await _test_warmth_shape()


## Countdown at sunrise, noon at progress 0.5, sunset after the end, and the
## scene's environment untouched.
func _test_through_the_day() -> void:
	await _build_world([4])
	await wait_frames(3)
	check("countdown: state COUNTDOWN", day.state == Day.State.COUNTDOWN, "state %d" % day.state)
	check("countdown: sun at sunrise elevation", _near(_elevation(), sky.sunrise_elevation),
			"%.2f, want %.2f" % [_elevation(), sky.sunrise_elevation])
	check("countdown: sun at sunrise yaw", _near(_yaw(), sky.sunrise_yaw),
			"%.2f, want %.2f" % [_yaw(), sky.sunrise_yaw])
	check("countdown: warm sunrise colour", _color_near(sun.light_color, sky.sunrise_color),
			"%s, want %s" % [sun.light_color, sky.sunrise_color])
	check("countdown: grade is the sunrise grade", _color_near(_grade(), sky.sunrise_grade),
			"%s, want %s" % [_grade(), sky.sunrise_grade])
	check("countdown: grade is visible", sky.grade_rect.is_visible_in_tree())
	check("countdown: grade alpha is grade_alpha x warmth",
			is_equal_approx(_grade().a, sky.grade_alpha * sky.warmth()) and _grade().a > 0.0,
			"%.3f, want %.3f" % [_grade().a, sky.grade_alpha * sky.warmth()])
	check("countdown: sun at full energy (default)", absf(sun.light_energy - 1.0) < 0.02,
			"%.3f" % sun.light_energy)
	check("the WorldEnvironment has its own copy of the environment",
			world_env.environment != original_env and world_env.environment.sky != original_sky
			and world_env.environment.sky.sky_material != original_material)

	# The countdown ends: the sunrise is over.
	day.start_now()
	await wait_frames(1)
	check("day started: progress still 0", is_zero_approx(day.day_progress()), "%.2f" % day.day_progress())
	check("day started: target is the end of the dawn", is_equal_approx(sky.target_time(), sky.dawn_length),
			"%.3f, want %.3f" % [sky.target_time(), sky.dawn_length])
	await wait_seconds(sky.ease_time * SETTLE_EASES)
	check("day started: no sunrise warmth left", sky.warmth() < 0.01, "%.3f" % sky.warmth())
	check("day started: grade clear and hidden", _grade().a < 0.01
			and not sky.grade_rect.is_visible_in_tree(),
			"%s, visible %s" % [_grade(), sky.grade_rect.is_visible_in_tree()])
	check("day started: noon colour", _color_near(sun.light_color, sky.noon_color),
			"%s, want %s" % [sun.light_color, sky.noon_color])

	# Half time: progress 0.5. The day is very long so the clock barely
	# moves while the sun settles; its elapsed time is put at half by hand.
	day._elapsed = day.day_length * 0.5
	await wait_frames(1)
	check("half time: progress 0.5", absf(day.day_progress() - 0.5) < 0.001, "%.4f" % day.day_progress())
	await wait_seconds(sky.ease_time * SETTLE_EASES)
	check("midday: sun near noon elevation", _near(_elevation(), sky.noon_elevation),
			"%.2f, want %.2f" % [_elevation(), sky.noon_elevation])
	check("midday: sun yaw near 0", _near(_yaw(), 0.0), "%.2f" % _yaw())
	check("midday: noon colour", _color_near(sun.light_color, sky.noon_color),
			"%s, want %s" % [sun.light_color, sky.noon_color])
	check("midday: full energy", absf(sun.light_energy - 1.0) < 0.02, "%.3f" % sun.light_energy)
	check("midday: horizon near its start", _color_near(_horizon(), START_HORIZON),
			"%s, start %s" % [_horizon(), START_HORIZON])
	check("midday: grade clear and hidden", _grade().a < 0.01
			and not sky.grade_rect.is_visible_in_tree(),
			"%s, visible %s" % [_grade(), sky.grade_rect.is_visible_in_tree()])

	# Out of time (ended by hand at half time): the sun goes to sunset.
	day.end_day(true)
	await wait_seconds(sky.ease_time * SETTLE_EASES)
	check("after the end: progress 1", day.day_progress() == 1.0, "%.2f" % day.day_progress())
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
	check("after the end: grade is the sunset grade", _color_near(_grade(), sky.sunset_grade),
			"%s, want %s" % [_grade(), sky.sunset_grade])
	check("after the end: grade is visible", sky.grade_rect.is_visible_in_tree())
	check("after the end: grade alpha is grade_alpha x warmth",
			is_equal_approx(_grade().a, sky.grade_alpha * sky.warmth()) and _grade().a > 0.0,
			"%.3f, want %.3f" % [_grade().a, sky.grade_alpha * sky.warmth()])
	check("after the end: sun at full energy (default)", absf(sun.light_energy - 1.0) < 0.02,
			"%.3f" % sun.light_energy)

	# No strength: the grade is clear (here at full warmth, where it'd tint).
	sky.grade_strength = 0.0
	await wait_frames(1)
	check("grade_strength 0: grade clear", _grade().a < 0.001, "%s" % _grade())
	check("grade_strength 0: grade hidden", not sky.grade_rect.is_visible_in_tree())


## The grade multiplies over the 3D, ignores the mouse, fills the screen and
## sits under every HUD layer (layer >= 0).
func _test_grade_setup() -> void:
	await _build_world([2])
	var hud_layers: Array[CanvasLayer] = []
	for layer_index in [0, 1, 5]:
		var hud := CanvasLayer.new()
		hud.layer = layer_index
		world.add_child(hud)
		hud_layers.append(hud)
	await wait_frames(3)
	check("grade: has a CanvasLayer and a ColorRect", sky.grade_canvas != null and sky.grade_rect != null)
	for hud in hud_layers:
		check("grade: under the HUD layer %d" % hud.layer, sky.grade_canvas.layer < hud.layer,
				"grade layer %d" % sky.grade_canvas.layer)
	check("grade: layer from grade_layer", sky.grade_canvas.layer == sky.grade_layer,
			"%d, want %d" % [sky.grade_canvas.layer, sky.grade_layer])
	var material := sky.grade_rect.material as CanvasItemMaterial
	check("grade: not a multiply", material == null
			or material.blend_mode != CanvasItemMaterial.BLEND_MODE_MUL,
			"blend mode %s" % (material.blend_mode if material else "none"))
	check("grade: mouse filter ignore", sky.grade_rect.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"%d" % sky.grade_rect.mouse_filter)
	var screen := root.get_visible_rect().size
	check("grade: fills the screen", sky.grade_rect.size.is_equal_approx(screen)
			and sky.grade_rect.position.is_zero_approx(),
			"rect %s at %s, screen %s" % [sky.grade_rect.size, sky.grade_rect.position, screen])


## Warmth is 1 at the ends, 0 through plain daylight and partway in the
## middle of the dawn; elevation is noon elevation in daylight.
func _test_warmth_shape() -> void:
	await _build_world([2])
	await wait_frames(1)
	check("shape: warmth 1 at t = 0", is_equal_approx(sky.warmth_at(0.0), 1.0), "%.3f" % sky.warmth_at(0.0))
	check("shape: warmth 1 at t = 1", is_equal_approx(sky.warmth_at(1.0), 1.0), "%.3f" % sky.warmth_at(1.0))
	var start := sky.dawn_length
	var end := 1.0 - sky.dusk_length
	for i in 6:
		var t := lerpf(start, end, i / 5.0)
		check("shape: warmth 0 at t = %.2f" % t, sky.warmth_at(t) < 0.0001, "%.4f" % sky.warmth_at(t))
	var mid := sky.warmth_at(start / 2.0)
	check("shape: warmth between halfway through the dawn", mid > 0.05 and mid < 0.95, "%.3f" % mid)
	var mid_dusk := sky.warmth_at(1.0 - sky.dusk_length / 2.0)
	check("shape: warmth between halfway through the dusk", mid_dusk > 0.05 and mid_dusk < 0.95,
			"%.3f" % mid_dusk)
	for t in [0.3, 0.5]:
		check("shape: noon elevation at t = %.1f" % t, _near(sky.elevation_at(t), sky.noon_elevation),
				"%.2f, want %.2f" % [sky.elevation_at(t), sky.noon_elevation])
	check("shape: sunrise elevation at t = 0", _near(sky.elevation_at(0.0), sky.sunrise_elevation),
			"%.2f" % sky.elevation_at(0.0))
	# The shown time drives it too: at t = 0.3 the grade is clear.
	sky.time_of_day = 0.3
	check("shape: grade clear at t = 0.3", is_zero_approx(sky.grade_color().a), "%s" % sky.grade_color())


## Early in the day the bell rings (end_day(false)): the target jumps to 1;
## in one frame the sun turns only a little, then it gets to sunset.
func _test_no_jump() -> void:
	await _build_world([2])
	day.start_now()
	await wait_seconds(sky.ease_time * SETTLE_EASES)
	var before := _sun_direction()
	day.end_day(false)
	check("the early bell: target jumps to 1", is_equal_approx(sky.target_time(), 1.0),
			"%.2f" % sky.target_time())
	await wait_frames(1)
	var turned := rad_to_deg(before.angle_to(_sun_direction()))
	check("the early bell: the sun turns only a little in one frame", turned < 3.0,
			"%.2f degrees" % turned)
	check("the early bell: the sun starts moving", turned > 0.0, "%.4f degrees" % turned)
	await wait_seconds(sky.ease_time * SETTLE_EASES)
	check("the early bell: the sun gets to sunset", _near(_yaw(), sky.sunset_yaw),
			"yaw %.2f, want %.2f" % [_yaw(), sky.sunset_yaw])


func _elevation() -> float:
	return -sun.rotation_degrees.x


func _yaw() -> float:
	return sun.rotation_degrees.y


func _sun_direction() -> Vector3:
	return -sun.global_transform.basis.z


func _horizon() -> Color:
	return (world_env.environment.sky.sky_material as ProceduralSkyMaterial).sky_horizon_color


func _grade() -> Color:
	return sky.grade_rect.color


func _near(a: float, b: float) -> bool:
	return absf(a - b) <= ANGLE_TOLERANCE


func _color_near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.02 and absf(a.g - b.g) < 0.02 and absf(a.b - b.b) < 0.02


## Clears the last world and builds a new one: a floor, HOME_COUNT homes, a
## spawner with one wave of the given size at the start, deliveries, a very
## long day (so its clock barely moves the sun), a sun, a WorldEnvironment
## and the DaySky.
func _build_world(sizes: Array) -> void:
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
		var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 10.0 - 15.0, 0, 0)
		world.add_child(home)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.auto_start = false
	spawner.wave_times = PackedFloat32Array([0.0])
	spawner.wave_sizes = PackedInt32Array(sizes)
	world.add_child(spawner)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	day = Day.new()
	day.spawner = spawner
	day.deliveries = deliveries
	day.day_length = 100000.0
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
