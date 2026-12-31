class_name FlightSky
extends Node3D
## The sunset behind the flight: a sky from blue to peach, a low sun, and clouds that hardly
## pass. It's a child of the camera with its origin at the bottom middle of the screen, so
## it's the same on every screen, with more blue on top of a tall one.
##
## Built in code. pass_by() moves the clouds.

## How far behind everything it is (m from the camera's origin): the sky, the sun, the clouds.
const SKY_BACK := 140.0
const SUN_BACK := 138.0
const CLOUDS_BACK := 130.0
## How wide and tall the sky is (m). Past its top is the scene's background, in the same blue.
const SKY_SIZE := Vector2(80.0, 24.0)
## Each colour of the sky from the bottom up, and how high it is (m).
const COLORS: Array[Color] = [Color("ffdcb4"), Color("f3c9c4"), Color("8fb2e6")]
const HEIGHTS: Array[float] = [2.4, 4.9, 8.6]
const SUN_AT := Vector2(4.7, 4.25)
const SUN_RADIUS := 0.83
const SUN_COLOR := Color("fff0c2")
const CLOUD_COLOR := Color(0.98, 0.95, 0.96)
## How long the row of clouds is before it repeats (m), how fast it passes, and where each
## cloud's middle is.
const CLOUDS_PERIOD := 24.3
const CLOUDS_SPEED := 0.115
const CLOUDS: Array[Vector2] = [Vector2(1.0, 7.75), Vector2(4.4, 6.75), Vector2(8.0, 7.95),
		Vector2(11.3, 6.95), Vector2(14.9, 7.6), Vector2(18.2, 6.55), Vector2(21.6, 7.3)]
## A cloud's puffs: where each one's middle is, and its radii across and up (m).
const PUFFS: Array[Rect2] = [Rect2(0.0, 0.0, 0.93, 0.27), Rect2(0.4, 0.19, 0.56, 0.29),
		Rect2(-0.37, 0.11, 0.43, 0.22)]

var clouds: PassingStrip


func _ready() -> void:
	_add_sky()
	var disc := SphereMesh.new()
	disc.radius = SUN_RADIUS
	disc.height = 0.1
	disc.radial_segments = 48
	var sun := _add_flat("LowSun", disc, SUN_BACK)
	# Its flat way is Y: stand it up.
	sun.rotation.x = PI * 0.5
	sun.position += Vector3(SUN_AT.x, SUN_AT.y, 0.0)
	var plain := StandardMaterial3D.new()
	plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plain.albedo_color = SUN_COLOR
	sun.material_override = plain
	clouds = PassingStrip.new(CLOUDS_PERIOD, CLOUDS_SPEED)
	clouds.name = "Clouds"
	clouds.position.z = -CLOUDS_BACK
	add_child(clouds)
	var places: Array[Transform3D] = []
	for i in CLOUDS.size():
		for puff in PUFFS:
			var at := CLOUDS[i] + puff.position
			places.append(Transform3D(Basis.from_scale(Vector3(puff.size.x, puff.size.y, 0.3)),
					Vector3(at.x, at.y, 0.0)))
	clouds.add(ToyMesh.ball(1.0), ToyMaterial.make(CLOUD_COLOR, -1.0, 1.0, 0.1, false), places)
	pass_by(0.0)


## Puts the clouds where they are once the view has gone [param distance] m.
func pass_by(distance: float) -> void:
	clouds.slide(-distance * clouds.speed, 0.0)


func _add_sky() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(HEIGHTS.map(func(high: float) -> float:
			return high / SKY_SIZE.y))
	gradient.colors = PackedColorArray(COLORS)
	var picture := GradientTexture2D.new()
	picture.gradient = gradient
	picture.width = 4
	picture.height = 512
	picture.fill_from = Vector2(0.0, 1.0)
	picture.fill_to = Vector2.ZERO
	var quad := QuadMesh.new()
	quad.size = SKY_SIZE
	quad.center_offset.y = SKY_SIZE.y * 0.5
	var sky := _add_flat("Sky", quad, SKY_BACK)
	var plain := StandardMaterial3D.new()
	plain.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	plain.albedo_texture = picture
	# Or the bottom's colour comes round again along the top edge.
	plain.texture_repeat = false
	sky.material_override = plain


func _add_flat(flat_name: String, mesh: Mesh, back: float) -> MeshInstance3D:
	var flat := MeshInstance3D.new()
	flat.name = flat_name
	flat.mesh = mesh
	flat.position.z = -back
	flat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flat)
	return flat
