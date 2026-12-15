class_name DaySky
extends Node
## Moves the sun (and tints the sky) through the board's day: low and warm at
## sunrise, high at midday, low and warm again at sunset. Never night.
##
## The time of day (0 sunrise, 1 sunset) follows day.day_progress() (0 in the
## countdown) and is 1 once the day has ended. The shown time eases toward it
## over ease_time, so serving a customer never jumps the sun.
##
## With a WorldEnvironment whose sky is a ProceduralSkyMaterial, the
## environment is duplicated in _ready (the scene's resource is never
## changed) and its horizon colour leans toward the sun's colour by
## warmth * sky_tint.

## The day whose progress sets the time of day.
@export var day: BoardDay
## The sun it turns and colours.
@export var sun: DirectionalLight3D
## Optional: its sky's horizon is tinted toward the sun's colour.
@export var world_environment: WorldEnvironment
## Seconds the shown time takes to ease toward the day's progress.
@export_range(0.01, 10.0, 0.01) var ease_time := 0.8
## Sun elevation (degrees) at sunrise and sunset.
@export_range(0.0, 90.0, 0.5) var sunrise_elevation := 25.0
## Sun elevation (degrees) at midday.
@export_range(0.0, 90.0, 0.5) var noon_elevation := 60.0
## Sun yaw (degrees) at sunrise.
@export_range(-180.0, 180.0, 0.5) var sunrise_yaw := -75.0
## Sun yaw (degrees) at sunset.
@export_range(-180.0, 180.0, 0.5) var sunset_yaw := 75.0
## Sun colour at midday.
@export var noon_color := Color(1, 0.95, 0.88)
## Sun colour at sunrise (morning half of the day).
@export var sunrise_color := Color(1, 0.75, 0.55)
## Sun colour at sunset (afternoon half of the day).
@export var sunset_color := Color(1, 0.62, 0.42)
## Sun energy at sunrise and sunset (1.0 at midday).
@export_range(0.0, 2.0, 0.01) var low_sun_energy := 0.85
## How far the sky's horizon leans toward the sun's colour at full warmth.
@export_range(0.0, 1.0, 0.01) var sky_tint := 0.35

## The shown time of day: 0 sunrise, 1 sunset.
var time_of_day := 0.0

var _sky_material: ProceduralSkyMaterial
var _base_horizon := Color.WHITE


func _ready() -> void:
	_own_sky()
	time_of_day = target_time()
	_apply()


func _process(delta: float) -> void:
	var target := target_time()
	time_of_day += (target - time_of_day) * (1.0 - exp(-delta / maxf(ease_time, 0.001)))
	_apply()


## The time of day the sun eases toward: the day's progress, 1 once it ended.
func target_time() -> float:
	if not day:
		return 0.0
	if day.state == BoardDay.State.OVER:
		return 1.0
	return clampf(day.day_progress(), 0.0, 1.0)


## 1 at sunrise and sunset, 0 at midday.
func warmth() -> float:
	return 1.0 - sin(PI * time_of_day)


## The sun's colour at the shown time.
func sun_color() -> Color:
	var warm := sunrise_color if time_of_day < 0.5 else sunset_color
	return noon_color.lerp(warm, warmth())


## The sun's elevation (degrees) at the shown time.
func elevation() -> float:
	return sunrise_elevation + (noon_elevation - sunrise_elevation) * sin(PI * time_of_day)


## The sun's yaw (degrees) at the shown time.
func yaw() -> float:
	return lerpf(sunrise_yaw, sunset_yaw, time_of_day)


func _apply() -> void:
	var warm := warmth()
	var color := sun_color()
	if sun:
		sun.rotation = Vector3(-deg_to_rad(elevation()), deg_to_rad(yaw()), 0.0)
		sun.light_color = color
		sun.light_energy = lerpf(1.0, low_sun_energy, warm)
	if _sky_material:
		_sky_material.sky_horizon_color = _base_horizon.lerp(color, warm * sky_tint)


## Gives the WorldEnvironment its own copy of the environment, sky and sky
## material, so tinting never changes the scene's resources.
func _own_sky() -> void:
	if not world_environment or not world_environment.environment:
		return
	var original := world_environment.environment
	if not original.sky or not original.sky.sky_material is ProceduralSkyMaterial:
		return
	var env := original.duplicate(true) as Environment
	# Make sure the sky and its material are copies too, whatever deep
	# duplication treats as internal.
	if env.sky == original.sky:
		env.sky = original.sky.duplicate(true)
	if env.sky.sky_material == original.sky.sky_material:
		env.sky.sky_material = original.sky.sky_material.duplicate(true)
	world_environment.environment = env
	_sky_material = env.sky.sky_material as ProceduralSkyMaterial
	_base_horizon = _sky_material.sky_horizon_color
