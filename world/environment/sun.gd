class_name Sun
extends DirectionalLight3D
## The level's sun.
##
## On the Compatibility renderer (the web build) a shadow-casting sun lights
## everything far too brightly, washing the ground and road out to white
## (seen in Godot 4.7.2; lowering the sun or ambient energy doesn't help).
## So there the sun drops its shadows unless shadows_on_compatibility is set.

## Keep shadows on the Compatibility renderer anyway.
@export var shadows_on_compatibility := false


func _ready() -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility" and not shadows_on_compatibility:
		shadow_enabled = false
