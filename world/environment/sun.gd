class_name Sun
extends DirectionalLight3D
## The level's sun.
##
## On the Compatibility renderer (the web build) a shadow-casting sun is drawn
## far too brightly, washing the ground out to white (seen in Godot 4.7.2).
## Dropping its energy a long way, to compatibility_energy, fixes that, so the
## web gets shadows too. Whatever sets the sun's energy (DaySky, every frame)
## must multiply it by energy_scale(). Other renderers aren't changed.

## Keep shadows on the Compatibility renderer. Off: the sun drops them there and
## keeps its full energy.
@export var shadows_on_compatibility := true
## The sun's energy is multiplied by this on the Compatibility renderer while it
## casts shadows. By 0.1 the board is washed out at midday.
@export_range(0.0, 1.0, 0.01) var compatibility_energy := 0.04


func _ready() -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility" and not shadows_on_compatibility:
		shadow_enabled = false
	# For a level with no DaySky; one that has it sets the energy itself.
	light_energy *= energy_scale()


## What to multiply the sun's energy by on the current renderer.
func energy_scale() -> float:
	return scale_for(RenderingServer.get_current_rendering_method(),
			shadow_enabled and shadows_on_compatibility, compatibility_energy)


## The energy scale for a rendering method (as RenderingServer names it):
## [param energy] on Compatibility with shadows on, otherwise 1.
static func scale_for(method: String, shadows: bool, energy: float) -> float:
	return energy if method == "gl_compatibility" and shadows else 1.0
