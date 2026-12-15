class_name LandingMarker
extends Node3D
## Aim display shown while the Thrower is charging: an arrow and a ring.
##
## The arrow shows the throw itself. It starts at the throw point, at hand
## height, and points level toward where the throw would land on level ground
## at the cart's road height, drawn at length_scale of that distance so it
## reads as a pointer. It
## ignores houses, porches and slopes, so it only moves when the player changes
## the throw (charge, aim, speed). Seen from above a thrown package travels in a
## straight line (only gravity acts on it, and that pulls straight down), so
## the arrow is the true top-down path. It angles forward because the package
## keeps the cart's forward speed.
##
## The ring shows where the package will really land: it traces the same
## ThrowArc the package will fly, so it stops short of the arrow's tip on a
## porch, a wall, a mailbox or a character. Must come after the Thrower in the tree, so it
## reads this frame's charge.

@export var thrower: Thrower
## Physics layers to land on. Keep this the same as Package.landing_mask.
@export_flags_3d_physics var landing_mask := 1 | 8 | 16 | 256

@export_group("Arrow")
## Thickness of the arrow's round shaft, in metres.
@export_range(0.02, 2.0, 0.01) var shaft_width := 0.16:
	set(value):
		shaft_width = value
		_size_meshes()
## Length and width of the cone-shaped arrowhead.
@export_range(0.05, 3.0, 0.05) var head_length := 0.7:
	set(value):
		head_length = value
		_size_meshes()
@export_range(0.05, 3.0, 0.05) var head_width := 0.5:
	set(value):
		head_width = value
		_size_meshes()
## Width of the soft shadow strip on the ground under the arrow (0 = none).
@export_range(0.0, 2.0, 0.01) var shadow_width := 0.3
## Ground samples along the shadow strip; more follows bumps more closely.
@export_range(2, 32) var shadow_segments := 10
## Physics layers the shadow lies on.
@export_flags_3d_physics var shadow_mask := 1
## How much the arrow glows in its own colour, so its shaded side never goes
## dark (0 = lit only by the scene).
@export_range(0.0, 1.0, 0.05) var glow := 0.35
## Gap between the throw point and the start of the arrow.
@export_range(0.0, 3.0, 0.05) var start_gap := 0.15
## Share of the throw's level-ground length the arrow covers. Below 1 it's a
## shorter pointer; the ring still marks the real landing spot.
@export_range(0.1, 1.0, 0.05) var length_scale := 0.4
## Shortest the arrow gets, so a tap still shows a clear pointer.
@export_range(0.1, 5.0, 0.05) var min_length := 1.2
## How far above the ground the ring floats, to avoid z-fighting.
@export_range(0.0, 0.5, 0.005) var lift := 0.05
## Arrow colour normally.
@export var aim_color := Color(1.0, 0.84, 0.3, 0.9)
## Colour when the throw will hit a character, or land in the mailbox of a
## home that wants it.
@export var perfect_color := Color(0.4, 1.0, 0.45, 0.95)

@export_group("Landing ring")
## Size of the ring at the landing spot.
@export_range(0.1, 3.0, 0.05) var ring_size := 0.9
## Size change of the ring's gentle pulse (0 = none).
@export_range(0.0, 0.5, 0.01) var pulse_amount := 0.12
## Pulses per second.
@export_range(0.0, 10.0, 0.1) var pulse_rate := 4.0
## How quickly the drawn ring follows the true landing spot across the ground
## (higher is tighter). The throw itself always uses the exact spot.
@export_range(1.0, 100.0, 0.5) var ring_sharpness := 25.0
## How quickly the drawn ring follows changes in landing height.
@export_range(1.0, 100.0, 0.5) var height_sharpness := 10.0
## Jumps larger than this (like snapping onto a mailbox) move the ring at once.
@export_range(0.1, 20.0, 0.1) var snap_distance := 2.0

## Where the package would land if released now (valid while the ring shows).
var landing_point := Vector3.ZERO
## Where the throw would land on level ground, ignoring obstacles. The arrow
## points here (it's drawn shorter, at length_scale).
var arrow_tip := Vector3.ZERO
## True while the throw would land in the mailbox of a home that wants it.
var on_wanted_mailbox := false
## True while the throw would hit a character.
var on_character := false

var _pulse_phase := 0.0
## Where the ring is drawn: the landing spot, smoothed.
var _ring_point := Vector3.ZERO
var _ring_shown := false
## The shadow strip's mesh, rebuilt each frame to follow the ground.
var _shadow_mesh: ImmediateMesh

@onready var _shaft: MeshInstance3D = $Shaft
@onready var _head: MeshInstance3D = $Head
@onready var _ring: Node3D = $Ring
@onready var _shadow: MeshInstance3D = $Shadow
# Shared by every part of the display, so one colour change tints them all.
@onready var _material: StandardMaterial3D = (_shaft.mesh as PrimitiveMesh).material


func _ready() -> void:
	# Placed in world space, so it doesn't ride along with the cart.
	top_level = true
	global_transform = Transform3D.IDENTITY
	visible = false
	_size_meshes()
	# The shadow is rebuilt each frame as a strip draped over the ground, in
	# world space; keep the scene's shadow material for it.
	var shadow_material := (_shadow.mesh as PrimitiveMesh).material.duplicate() as BaseMaterial3D
	shadow_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shadow_mesh = ImmediateMesh.new()
	_shadow.mesh = _shadow_mesh
	_shadow.material_override = shadow_material
	_shadow.top_level = true
	_shadow.global_transform = Transform3D.IDENTITY


## Builds the shaft and head at their real width, so only the shaft is
## stretched (lengthwise) when placed. The outline pass grows the mesh before
## any scaling, so this keeps the outline an even thickness.
func _size_meshes() -> void:
	if not is_node_ready():
		return
	var shaft := _shaft.mesh as CylinderMesh
	shaft.top_radius = shaft_width * 0.5
	shaft.bottom_radius = shaft_width * 0.5
	shaft.height = 1.0
	# No end caps: stretched caps would push the outline out past the ends.
	shaft.cap_top = false
	shaft.cap_bottom = false
	var head := _head.mesh as CylinderMesh
	head.top_radius = 0.0
	head.bottom_radius = head_width * 0.5
	head.height = head_length


func _process(delta: float) -> void:
	# Nothing to throw: no arrow (the cart still drifts).
	var state := thrower.launch_state() if thrower and thrower.has_packages() else {}
	if state.is_empty():
		visible = false
		_ring_shown = false
		_pulse_phase = 0.0
		return
	visible = true
	var gravity := ThrowArc.default_gravity()
	var origin: Vector3 = state.origin
	var velocity: Vector3 = state.velocity

	# Arrow: level at the throw point, pointing where the throw would land on
	# level ground at the cart's road height.
	var ground_y := thrower.cart.global_position.y
	arrow_tip = ThrowArc.flat_landing(origin, velocity, gravity, ground_y)
	var flat_path := Vector3(arrow_tip.x - origin.x, 0.0, arrow_tip.z - origin.z)
	var direction := flat_path.normalized()
	var start := origin + direction * start_gap
	var full_length := maxf(0.0, flat_path.length() - start_gap)
	var drawn := minf(full_length, maxf(min_length, full_length * length_scale))
	var end := start + direction * drawn
	_place_arrow(start, end)
	_place_shadow(start, end, ground_y)

	# Ring: where it really lands.
	var hit := ThrowArc.trace(get_world_3d().direct_space_state, origin, velocity, gravity, landing_mask)
	_ring.visible = not hit.is_empty()
	on_wanted_mailbox = false
	on_character = false
	if hit.is_empty():
		_ring_shown = false
	else:
		landing_point = hit.position
		var zone := hit.collider as DeliveryZone
		var home: Home = zone.get_home() if zone else null
		on_wanted_mailbox = home != null and home.wants_package()
		on_character = Character.from_collider(hit.collider) != null
		_update_ring_point(delta)
		_pulse_phase = fmod(_pulse_phase + TAU * pulse_rate * delta, TAU)
		# Always flat: tilting to match walls, porch edges and the faceted hill
		# made the ring flip around from frame to frame.
		var size := ring_size * (1.0 + sin(_pulse_phase) * pulse_amount)
		_ring.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size),
				_ring_point + Vector3.UP * lift)
	var color := perfect_color if on_wanted_mailbox or on_character else aim_color
	_material.albedo_color = color
	_material.emission = color * glow


## Eases the drawn ring toward the true landing spot; snaps on big jumps.
func _update_ring_point(delta: float) -> void:
	var gap := Vector2(landing_point.x - _ring_point.x, landing_point.z - _ring_point.z).length()
	if not _ring_shown or gap > snap_distance:
		_ring_point = landing_point
		_ring_shown = true
		return
	var across := 1.0 - exp(-ring_sharpness * delta)
	var up := 1.0 - exp(-height_sharpness * delta)
	_ring_point = Vector3(lerpf(_ring_point.x, landing_point.x, across),
			lerpf(_ring_point.y, landing_point.y, up),
			lerpf(_ring_point.z, landing_point.z, across))


## Drapes the shadow strip over the ground under the arrow, from below
## [param start] to below [param end]: samples the ground height along it, so
## it follows slopes, bumps and porches instead of sinking under rising
## ground. Where no ground is found it lies at [param fallback_y].
func _place_shadow(start: Vector3, end: Vector3, fallback_y: float) -> void:
	var flat := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var length := flat.length()
	_shadow_mesh.clear_surfaces()
	_shadow.visible = shadow_width > 0.0 and length > 0.01
	if not _shadow.visible:
		return
	var across := Vector3.UP.cross(flat / length).normalized() * (shadow_width * 0.5)
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = shadow_mask
	var top := maxf(start.y, end.y) + 2.0
	# Both edges, sampled separately so a sideways tilt doesn't bury one.
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for i in shadow_segments + 1:
		var at := start.lerp(end, float(i) / shadow_segments)
		for edge in [-1.0, 1.0]:
			var point: Vector3 = at + across * edge
			query.from = Vector3(point.x, top, point.z)
			query.to = Vector3(point.x, top - 40.0, point.z)
			var hit := space.intersect_ray(query)
			var y: float = hit.position.y if not hit.is_empty() else fallback_y
			(left if edge < 0.0 else right).append(Vector3(point.x, y + lift, point.z))
	_shadow_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in shadow_segments:
		_shadow_mesh.surface_set_normal(Vector3.UP)
		_shadow_mesh.surface_add_vertex(left[i])
		_shadow_mesh.surface_add_vertex(left[i + 1])
		_shadow_mesh.surface_add_vertex(right[i + 1])
		_shadow_mesh.surface_add_vertex(left[i])
		_shadow_mesh.surface_add_vertex(right[i + 1])
		_shadow_mesh.surface_add_vertex(right[i])
	_shadow_mesh.surface_end()


## Places the round shaft and cone head from start to the tip at end.
func _place_arrow(start: Vector3, end: Vector3) -> void:
	var span := end - start
	var length := span.length()
	if length < 0.01:
		_shaft.visible = false
		_head.visible = false
		return
	var forward := span / length
	var across := Vector3.UP.cross(forward)
	across = Vector3.RIGHT if across.length_squared() < 0.0001 else across.normalized()
	var up := forward.cross(across)

	# The head keeps its size; a very short arrow is all head.
	var head := minf(head_length, length)
	_head.visible = true
	# Cone (CylinderMesh with no top) along its Y axis, point at +Y.
	_head.global_transform = Transform3D(
			Basis(across, forward * (head / head_length), -up),
			end - forward * head * 0.5)

	var shaft_length := length - head
	_shaft.visible = shaft_length > 0.01
	if _shaft.visible:
		_shaft.global_transform = Transform3D(
				Basis(across, forward * shaft_length, -up),
				start + forward * shaft_length * 0.5)
