class_name Sun
extends DirectionalLight3D
## The level's sun.
##
## On the Compatibility renderer (the web build) a shadow-casting sun is drawn
## far too brightly, washing the ground out to white (seen in Godot 4.7.2).
## Dropping its energy a long way, to compatibility_energy, fixes that, so the
## web gets shadows too. Whatever sets the sun's energy (DaySky, every frame)
## must multiply it by energy_scale(). Other renderers aren't changed.
##
## Low graphics (GraphicsQuality) turns every sun's shadows off with
## set_shadows_wanted(). The Compatibility sun then takes flat_energy, so the
## board is as bright as it is with shadows.

## Keep shadows on the Compatibility renderer. Off: the sun drops them there and
## takes flat_energy.
@export var shadows_on_compatibility := true
## The sun's energy is multiplied by this on the Compatibility renderer while it
## casts shadows. By 0.1 the board is washed out at midday.
@export_range(0.0, 1.0, 0.01) var compatibility_energy := 0.04
## The same on Compatibility while it casts none. By 0.6 the board is washed out.
@export_range(0.0, 1.0, 0.01) var flat_energy := 0.3

## False while the graphics preset has shadows off, for every sun.
static var _shadows_wanted := true

## Whether this sun casts shadows when they're wanted: as its scene has it.
@onready var _casts := shadow_enabled


func _ready() -> void:
	add_to_group(&"suns")
	_update_shadows()
	# For a level with no DaySky; one that has it sets the energy itself.
	light_energy *= energy_scale()


## Turns shadows on (where a sun's scene has them) or off, for the suns in
## [param tree] and any that come later.
static func set_shadows_wanted(wanted: bool, tree: SceneTree) -> void:
	_shadows_wanted = wanted
	for sun: Sun in tree.get_nodes_in_group(&"suns"):
		var before := sun.energy_scale()
		sun._update_shadows()
		# DaySky does this every frame, but not while the game is paused.
		sun.light_energy *= sun.energy_scale() / before


func _update_shadows() -> void:
	shadow_enabled = _casts and _shadows_wanted and (shadows_on_compatibility
			or RenderingServer.get_current_rendering_method() != "gl_compatibility")


## What to multiply the sun's energy by on the current renderer.
func energy_scale() -> float:
	return scale_for(RenderingServer.get_current_rendering_method(), shadow_enabled,
			compatibility_energy, flat_energy)


## The energy scale for a rendering method (as RenderingServer names it): on
## Compatibility [param shadowed] with shadows on and [param flat] without,
## otherwise 1.
static func scale_for(method: String, shadows: bool, shadowed: float, flat: float) -> float:
	if method != "gl_compatibility":
		return 1.0
	return shadowed if shadows else flat
