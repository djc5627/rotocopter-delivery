extends GameTest
## The web's sun: Sun.scale_for() dims it to compatibility_energy on
## Compatibility with shadows on and to flat_energy with them off, and DaySky multiplies its own energy by the
## Sun's scale every frame, at midday and at sunset. A headless run isn't on
## Compatibility, so the scale DaySky sees is forced. How it looks can only be
## judged in a rendered frame.


## A sun on "Compatibility", whatever the renderer.
class WebSun extends Sun:
	func energy_scale() -> float:
		return compatibility_energy


## A DaySky held at one time of day, with no Day.
class HeldSky extends DaySky:
	var held := 0.5

	func target_time() -> float:
		return held


func run() -> void:
	_test_scale()
	await _test_day_sky()


func _test_scale() -> void:
	var sun := Sun.new()
	var dimmed := sun.compatibility_energy
	var flat := sun.flat_energy
	check("shadows on Compatibility are on by default", sun.shadows_on_compatibility)
	check("compatibility_energy dims the sun", dimmed > 0.0 and dimmed < 1.0, "%.3f" % dimmed)
	check("with no shadows it's dimmed less", flat > dimmed and flat < 1.0, "%.3f" % flat)
	for row: Array in [
		["gl_compatibility", true, dimmed],
		["gl_compatibility", false, flat],
		["forward_plus", true, 1.0],
		["mobile", true, 1.0],
		["forward_plus", false, 1.0],
	]:
		var got := Sun.scale_for(row[0], row[1], dimmed, flat)
		check("scale on %s, shadows %s" % [row[0], row[1]], is_equal_approx(got, row[2]),
				"%.3f, want %.3f" % [got, row[2]])
	sun.free()


func _test_day_sky() -> void:
	var sun := WebSun.new()
	sun.compatibility_energy = 0.15
	sun.shadow_enabled = true
	root.add_child(sun)
	var sky := HeldSky.new()
	sky.sun = sun
	sky.low_sun_energy = 0.6
	root.add_child(sky)
	# _ready only runs once the tree is going.
	await wait_frames(2)
	check("midday: no warmth", is_zero_approx(sky.warmth()), "%.3f" % sky.warmth())
	check("midday: dimmed", is_equal_approx(sun.light_energy, 0.15), "%.3f" % sun.light_energy)
	# DaySky has to be what keeps it there.
	sun.light_energy = 1.0
	await wait_frames(5)
	check("midday: still dimmed after several frames", is_equal_approx(sun.light_energy, 0.15),
			"%.3f" % sun.light_energy)

	sky.held = 1.0
	sky.time_of_day = 1.0
	await wait_frames(5)
	var want := sky.low_sun_energy * 0.15
	check("sunset: low_sun_energy is dimmed too", is_equal_approx(sun.light_energy, want),
			"%.3f, want %.3f" % [sun.light_energy, want])
