class_name DaySky
extends Node
## Moves the sun (and tints the sky) through the board's day: a short, low and
## warm sunrise, plain bright daylight for most of the day, then a short, low
## and warm sunset. Never night.
##
## The time of day (0 sunrise, 1 sunset) is 0 in the countdown, then follows
## day.day_progress() but never below dawn_length, so the sunrise is over as the
## day starts; it is 1 once the day has ended. The shown time eases toward it
## over ease_time, so the sunrise fades out over a few seconds after the
## countdown and an early bell never jumps the sun to sunset.
##
## Warmth (1 at sunrise and sunset, 0 in daylight) falls from 1 to 0 over the
## first dawn_length of the day and rises from 0 to 1 over the last
## dusk_length (smoothstep both), and is 0 in between. The sun's elevation
## follows the same shape (sunrise_elevation at warmth 1, noon_elevation at
## 0); its yaw goes linearly from sunrise_yaw to sunset_yaw across the day.
## Its colour leans from noon_color toward sunrise_color / sunset_color, and
## its energy toward low_sun_energy (1.0 by default: full light all day), by
## warmth. A Sun's energy_scale() multiplies that energy (it dims a shadowed
## sun on the web).
##
## With a WorldEnvironment whose sky is a ProceduralSkyMaterial, the
## environment is duplicated in _ready (the scene's resource is never
## changed) and its horizon colour leans toward the sun's colour by
## warmth * sky_tint.
##
## It also grades the whole 3D picture, so the time of day shows even where
## there are few shadows: a CanvasLayer at grade_layer (under the HUD, over the 3D)
## holds a full-screen ColorRect of sunrise_grade or sunset_grade, alpha-blended
## over the picture at grade_alpha * warmth * grade_strength (hidden at 0). It
## lifts dark areas a little instead of darkening the picture.

## The day whose progress sets the time of day.
@export var day: Day
## The sun it turns and colours.
@export var sun: DirectionalLight3D
## Optional: its sky's horizon is tinted toward the sun's colour.
@export var world_environment: WorldEnvironment
## Seconds the shown time takes to ease toward its target. The target follows
## the clock smoothly, but jumps from sunrise to the end of the dawn when the
## countdown ends and to sunset at an early bell, so this is slow enough that
## neither snaps the light.
@export_range(0.01, 10.0, 0.01) var ease_time := 3.0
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
## Sun energy at sunrise and sunset (1.0 in daylight), before a Sun's
## energy_scale().
@export_range(0.0, 2.0, 0.01) var low_sun_energy := 1.0
## How far the sky's horizon leans toward the sun's colour at full warmth.
@export_range(0.0, 1.0, 0.01) var sky_tint := 0.35
## Fraction of the day (from 0) the sunrise lasts: warmth falls from 1 to 0.
@export_range(0.0, 0.5, 0.01) var dawn_length := 0.16
## Fraction of the day (up to 1) the sunset lasts: warmth rises from 0 to 1.
@export_range(0.0, 0.5, 0.01) var dusk_length := 0.16

@export_group("Day grade")
## CanvasLayer of the full-screen grade: under every HUD layer, over the 3D.
@export var grade_layer := -1
## Overlay colour blended over the 3D picture at sunrise (morning half).
@export var sunrise_grade := Color(1.0, 0.62, 0.42)
## Overlay colour at sunset (afternoon half of the day).
@export var sunset_grade := Color(1.0, 0.5, 0.3)
## The overlay's opacity at full warmth.
@export_range(0.0, 1.0, 0.01) var grade_alpha := 0.22
## Multiplies the overlay's opacity (0 turns the grade off).
@export_range(0.0, 1.0, 0.01) var grade_strength := 1.0

## The shown time of day: 0 sunrise, 1 sunset.
var time_of_day := 0.0
## The CanvasLayer holding the grade, built in _ready.
var grade_canvas: CanvasLayer
## The full-screen alpha-blended rect that tints the 3D picture.
var grade_rect: ColorRect

var _sky_material: ProceduralSkyMaterial
var _base_horizon := Color.WHITE


func _ready() -> void:
	_own_sky()
	_build_grade()
	time_of_day = target_time()
	_apply()


func _process(delta: float) -> void:
	var target := target_time()
	time_of_day += (target - time_of_day) * (1.0 - exp(-delta / maxf(ease_time, 0.001)))
	_apply()


## The time of day the sun eases toward: 0 (sunrise) in the countdown, then the
## day's progress but at least dawn_length (sunrise over), 1 once it ended.
func target_time() -> float:
	if not day:
		return 0.0
	match day.state:
		Day.State.COUNTDOWN:
			return 0.0
		Day.State.OVER:
			return 1.0
	return clampf(maxf(day.day_progress(), dawn_length), 0.0, 1.0)


## 1 at sunrise and sunset, 0 in daylight, at the shown time.
func warmth() -> float:
	return warmth_at(time_of_day)


## Warmth at time of day t: 1 at t = 0, smoothly 0 by dawn_length, 0 until
## 1 - dusk_length, then smoothly back to 1 at t = 1.
func warmth_at(t: float) -> float:
	var dawn := 1.0 - smoothstep(0.0, maxf(dawn_length, 0.001), t)
	var dusk := smoothstep(1.0 - maxf(dusk_length, 0.001), 1.0, t)
	return clampf(maxf(dawn, dusk), 0.0, 1.0)


## The sun's colour at the shown time.
func sun_color() -> Color:
	var warm := sunrise_color if time_of_day < 0.5 else sunset_color
	return noon_color.lerp(warm, warmth())


## The sun's elevation (degrees) at the shown time.
func elevation() -> float:
	return elevation_at(time_of_day)


## The sun's elevation (degrees) at time of day t: low while warm, noon
## elevation in daylight.
func elevation_at(t: float) -> float:
	return lerpf(noon_elevation, sunrise_elevation, warmth_at(t))


## The sun's yaw (degrees) at the shown time.
func yaw() -> float:
	return lerpf(sunrise_yaw, sunset_yaw, time_of_day)


## The grade overlay at the shown time: sunrise_grade or sunset_grade, with
## alpha grade_alpha * warmth * grade_strength (0 in daylight).
func grade_color() -> Color:
	var warm := sunrise_grade if time_of_day < 0.5 else sunset_grade
	warm.a = clampf(grade_alpha * warmth() * grade_strength, 0.0, 1.0)
	return warm


func _apply() -> void:
	var warm := warmth()
	var color := sun_color()
	if grade_rect:
		var grade := grade_color()
		grade_rect.color = grade
		grade_rect.visible = grade.a > 0.001
	if sun:
		sun.rotation = Vector3(-deg_to_rad(elevation()), deg_to_rad(yaw()), 0.0)
		sun.light_color = color
		var energy_scale := (sun as Sun).energy_scale() if sun is Sun else 1.0
		sun.light_energy = lerpf(1.0, low_sun_energy, warm) * energy_scale
	if _sky_material:
		_sky_material.sky_horizon_color = _base_horizon.lerp(color, warm * sky_tint)


## Builds the grade: a CanvasLayer at grade_layer holding a full-screen
## ColorRect whose colour is alpha-blended (mix) over everything drawn under it.
func _build_grade() -> void:
	grade_canvas = CanvasLayer.new()
	grade_canvas.name = "DayGrade"
	grade_canvas.layer = grade_layer
	add_child(grade_canvas)
	grade_rect = ColorRect.new()
	grade_rect.name = "Grade"
	grade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
	grade_rect.material = material
	grade_canvas.add_child(grade_rect)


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
