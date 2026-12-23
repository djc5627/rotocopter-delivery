@tool
class_name MushroomHouse
extends RefCounted
## Builds the visible parts of a Home whose style is MUSHROOM: a fat stem for
## walls, a round spotted cap for a roof, a chimney, a framed door that can
## swing open on a dark doorway, window frames and a round
## stone doorstep. Looks only: Home makes the collision, zones and window panes itself, the same for every style.
##
## Everything is sized from the home's exports. The stem and cap are round,
## measured from the middle of the footprint to its corners. The cap is small and
## leans back so the door and windows show, which leaves the corners of the
## invisible walls sticking out from under it a little (up to 0.1 m).

const TRIM_COLOR := Color(1.0, 0.97, 0.9)
const SPOT_COLOR := Color(1.0, 0.97, 0.88)
const CHIMNEY_COLOR := Color(0.6, 0.52, 0.48)
const STONE_COLOR := Color(0.7, 0.67, 0.62)
const DOORWAY_COLOR := Color(0.2, 0.11, 0.07)

## The stem's widest radius and the cap's rim, as shares of the distance from
## the footprint's middle to its corners.
const STEM_RADIUS := 0.8
const CAP_RADIUS := 0.952
## Where the middle of the cap's underside hangs, as a share of wall_height.
const CAP_BASE := 0.92
## The cap's height, as a share of roof_height.
const CAP_HEIGHT := 0.774
## How far the cap leans back, lifting its rim over the door (degrees). The
## spots and chimney lean with it.
const CAP_LEAN := 11.0
## The stem's outline, bottom to top: (share of its radius, share of
## wall_height). build() carries it on up into the cap.
const STEM_PROFILE: Array[Vector2] = [
	Vector2(0.955, 0.0), Vector2(1.0, 0.117), Vector2(0.932, 0.417), Vector2(0.773, 0.833), Vector2(0.74, 0.92),
]
## How far the stem goes up inside the cap, as a share of the cap's height, on
## top of what the lean lifts the cap off its front. The cap is hollow
## underneath, so it has to be past that.
const STEM_IN_CAP := 0.2
## The cap's outline, from the middle of its underside, out round the rim and
## over the top: (share of its radius, share of its height).
const CAP_PROFILE: Array[Vector2] = [
	Vector2(0.24, 0.1), Vector2(0.77, 0.0), Vector2(0.93, 0.025), Vector2(1.0, 0.115), Vector2(0.976, 0.265),
	Vector2(0.862, 0.512), Vector2(0.65, 0.76), Vector2(0.39, 0.926), Vector2(0.163, 0.992), Vector2(0.0, 1.0),
]
## The first point of CAP_PROFILE that's on the rim: from here on it's the top.
const CAP_RIM := 3
## The cap's spots: (angle round it from the front, how far out as a share of
## its radius, radius as a share of the cap's). Seen from above they cover
## about an eighth of the cap, so its colour stays bold.
const SPOTS: Array[Vector3] = [
	Vector3(0.0, 0.41, 0.17), Vector3(0.9, 0.77, 0.138), Vector3(2.0, 0.69, 0.163),
	Vector3(3.1, 0.81, 0.13), Vector3(4.1, 0.65, 0.154), Vector3(5.2, 0.81, 0.122),
]
## Where the chimney stands on the cap: shares of the home's width, the cap's
## height and the home's depth. Its foot is sunk into the cap.
const CHIMNEY_SPOT := Vector3(0.26, 0.7, -0.2)
## How far a spot stands out of the cap (m).
const SPOT_BULGE := 0.03
## The door frame's width as a share of door_width, and its height as a share
## of the wall's or the door's (the lower), so it shows under the cap.
const FRAME_WIDTH := 0.89
const FRAME_HEIGHT := 0.83
## How wide the door frame's sides and top are (m).
const FRAME_BORDER := 0.08
## How far the door stands out of the stem's widest point (m).
const DOOR_OUT := 0.03
## How thick the door is (m). Its back is sunk into the frame while it's shut.
const DOOR_THICKNESS := 0.07
## The dark doorway behind the door: how far it stands out of the frame, and how
## much smaller than the door it is on each side, so it's hidden until the door
## opens (m).
const DOORWAY_OUT := 0.012
const DOORWAY_INSET := 0.015
## A window's middle, as a share of the flat wall's window height.
const WINDOW_DROP := 0.86
## How far to the side of the door a window is, as a share of the flat wall's.
const WINDOW_INWARD := 0.92
## How wide the border round a window pane is (m).
const WINDOW_BORDER := 0.05
## How far a pane's middle stands out of the stem, and how far behind the
## pane's front its frame stays (m).
const PANE_OUT := 0.01
const PANE_PROUD := 0.012


## Adds the house's parts to [param parent], in [param home]'s space. Its
## window panes must already be there: each gets a frame. Returns the door, for
## door_transform() to swing.
static func build(home: Home, parent: Node3D) -> MeshInstance3D:
	var middle := Vector3(0, 0, -home.depth * 0.5)
	var cap_height := home.roof_height * CAP_HEIGHT
	var stem := _scaled(STEM_PROFILE, _stem_radius(home), home.wall_height)
	var lift := stem[-1].x * tan(deg_to_rad(CAP_LEAN))
	stem.append(Vector2(stem[-1].x, home.wall_height * CAP_BASE + lift + cap_height * STEM_IN_CAP))
	_add(parent, "Walls", ToyMesh.lathe(stem, 28),
			ToyMaterial.make(home.wall_color, -0.1, home.wall_height, 0.3), middle)

	var cap_radius := _corner_distance(home) * CAP_RADIUS
	var cap := _scaled(CAP_PROFILE, cap_radius, cap_height)
	# Everything on the cap is placed in its space, so it leans too.
	var cap_place := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-CAP_LEAN)),
			middle + Vector3.UP * home.wall_height * CAP_BASE)
	# No variation: the cap's colour is the delivery address.
	var roof := _add(parent, "Roof", ToyMesh.lathe(cap, 32),
			ToyMaterial.make(home.roof_color, -0.1, cap_height * 0.85, 0.3, false), Vector3.ZERO)
	roof.transform = cap_place
	var spots := _add(parent, "Spots", _spots_mesh(cap, cap_radius),
			ToyMaterial.make(SPOT_COLOR, 0.0, cap_height, 0.12, false), Vector3.ZERO)
	spots.transform = cap_place

	_add_chimney(home, parent, cap_place, cap_height)
	var door := _add_door(home, parent)
	for pane in home.get_windows():
		var pane_size := (pane.mesh as BoxMesh).size
		var size := pane_size + Vector3(WINDOW_BORDER * 2.0, WINDOW_BORDER * 2.0, 0.0)
		var frame := _add(parent, "%sFrame" % pane.name, ToyMesh.rounded_box(size, 0.04, 4),
				ToyMaterial.make(TRIM_COLOR, -size.y * 0.5, size.y * 0.5, 0.15), Vector3.ZERO)
		frame.transform = pane.transform.translated_local(Vector3(0, 0, -PANE_PROUD))
	_add_step(home, parent)
	return door


## Where the door goes, in the home's space, swung out by [param degrees] on the
## edge to the home's -X.
static func door_transform(home: Home, degrees: float) -> Transform3D:
	var size := _door_size(home)
	var hinge := Vector3(-size.x * 0.5, 0, _stem_front(home))
	var shut := Vector3(0, size.y * 0.5, door_front(home) - size.z * 0.5)
	var swing := Basis(Vector3.UP, deg_to_rad(-degrees))
	return Transform3D(swing, hinge + swing * (shut - hinge))


## How far in front of the home's origin the shut door's front is.
static func door_front(home: Home) -> float:
	return _stem_front(home) + DOOR_OUT


## Where a window pane goes on the stem, in the home's space, for the one a flat
## wall has at [param spot]: turned and leant back to lie on the stem.
static func window_transform(home: Home, spot: Vector3) -> Transform3D:
	var y := spot.y * WINDOW_DROP
	var radius := stem_radius_at(home, y)
	# Nearer the front than the flat wall's, so it can be seen from there.
	var angle := asin(clampf(spot.x * WINDOW_INWARD / radius, -0.8, 0.8))
	var out := Vector3(sin(angle), 0, cos(angle))
	var step := 0.05
	var lean := (stem_radius_at(home, y - step) - stem_radius_at(home, y + step)) / (step * 2.0)
	var normal := (out + Vector3.UP * lean).normalized()
	var at := Vector3(0, y, -home.depth * 0.5) + out * radius + normal * PANE_OUT
	return Transform3D(Basis.looking_at(normal, Vector3.UP, true), at)


## The stem's radius [param y] above the ground.
static func stem_radius_at(home: Home, y: float) -> float:
	var share := y / home.wall_height
	var radius := STEM_PROFILE[-1].x
	for i in range(1, STEM_PROFILE.size()):
		if share <= STEM_PROFILE[i].y:
			radius = _along(share, STEM_PROFILE[i - 1].y, STEM_PROFILE[i].y, STEM_PROFILE[i - 1].x, STEM_PROFILE[i].x)
			break
	return radius * _stem_radius(home)


static func _add_chimney(home: Home, parent: Node3D, cap_place: Transform3D, cap_height: float) -> void:
	var radius := home.width * 0.12
	var height := home.roof_height * 0.4
	var profile := PackedVector2Array([
		Vector2(radius * 0.8, 0.0), Vector2(radius * 0.74, height * 0.74), Vector2(radius, height * 0.79),
		Vector2(radius, height * 0.95), Vector2(radius * 0.8, height), Vector2(radius * 0.5, height),
		Vector2(0.0, height * 0.88),
	])
	var chimney := _add(parent, "Chimney", ToyMesh.lathe(profile, 14),
			ToyMaterial.make(CHIMNEY_COLOR, 0.0, height), Vector3.ZERO)
	chimney.transform = cap_place.translated_local(CHIMNEY_SPOT * Vector3(home.width, cap_height, home.depth))


## The door, its frame and the doorway behind it. The frame is a box reaching
## back into the stem all the way up, though it narrows; the doorway is a flat
## dark panel on it.
static func _add_door(home: Home, parent: Node3D) -> MeshInstance3D:
	var height := _frame_size(home).y
	var width := _frame_size(home).x
	var bulge := _stem_front(home)
	var top_radius := stem_radius_at(home, height)
	var back := sqrt(maxf(top_radius * top_radius - width * width * 0.25, 0.0)) - home.depth * 0.5 - 0.05
	var frame := Vector3(width, height, bulge - back)
	_add(parent, "DoorFrame", ToyMesh.rounded_box(frame, 0.06, 6),
			ToyMaterial.make(home.door_color.lightened(0.18), -height * 0.5, height * 0.5),
			Vector3(0, height * 0.5, (bulge + back) * 0.5))
	var size := _door_size(home)
	var doorway := Vector3(size.x - DOORWAY_INSET * 2.0, size.y - DOORWAY_INSET, DOOR_THICKNESS * 0.5)
	_add(parent, "Doorway", ToyMesh.rounded_box(doorway, 0.01, 2),
			ToyMaterial.make(DOORWAY_COLOR, -doorway.y * 0.5, doorway.y * 0.5, 0.15, false),
			Vector3(0, doorway.y * 0.5, bulge + DOORWAY_OUT - doorway.z * 0.5))
	var door := _add(parent, "Door", ToyMesh.rounded_box(size, DOOR_THICKNESS * 0.45, 6),
			ToyMaterial.make(home.door_color, -size.y * 0.5, size.y * 0.5), Vector3.ZERO)
	door.transform = door_transform(home, 0.0)
	return door


## The door frame's width and height.
static func _frame_size(home: Home) -> Vector2:
	return Vector2(home.door_width * FRAME_WIDTH, minf(home.door_height, home.wall_height) * FRAME_HEIGHT)


static func _door_size(home: Home) -> Vector3:
	var frame := _frame_size(home)
	return Vector3(maxf(frame.x - FRAME_BORDER * 2.0, frame.x * 0.5),
			maxf(frame.y - FRAME_BORDER, frame.y * 0.5), DOOR_THICKNESS)


## How far in front of the home's origin the stem bulges, and the frame with it.
static func _stem_front(home: Home) -> float:
	return _stem_radius(home) - home.depth * 0.5


## A round, slightly lumpy stone reaching from under the door to past the
## doorstep's front edge.
static func _add_step(home: Home, parent: Node3D) -> void:
	var radius := home.doorstep_depth * 0.65
	var height := Home.STEP_HEIGHT
	var profile := PackedVector2Array([
		Vector2(radius * 0.96, 0.0), Vector2(radius, height * 0.5), Vector2(radius * 0.9, height * 0.95),
		Vector2(0.0, height),
	])
	_add(parent, "Step", ToyMesh.lathe(profile, 24, 0.04, 3), ToyMaterial.make(STONE_COLOR, -0.1, height),
			Vector3(0, 0, home.doorstep_depth * 0.5))


## All the spots in one mesh, lying on the cap whose outline is [param cap].
static func _spots_mesh(cap: PackedVector2Array, cap_radius: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spot in SPOTS:
		var radius := spot.z * cap_radius
		var disc := ToyMesh.lathe(PackedVector2Array([
			Vector2(radius * 0.9, -0.05), Vector2(radius, -0.01), Vector2(radius * 0.92, SPOT_BULGE * 0.45),
			Vector2(radius * 0.6, SPOT_BULGE * 0.85), Vector2(0.0, SPOT_BULGE),
		]), 18)
		var away := spot.y * cap_radius
		# Lying along the cap between the spot's inner and outer edges.
		var reach := radius * 0.6
		var lean := (_cap_height_at(cap, away - reach) - _cap_height_at(cap, away + reach)) / (reach * 2.0)
		var out := Vector3(sin(spot.x), 0, cos(spot.x))
		var up := (Vector3.UP + out * lean).normalized()
		var at := out * away + Vector3.UP * _cap_height_at(cap, away)
		tool.append_from(disc, 0, Transform3D(Basis(Quaternion(Vector3.UP, up)), at))
	return tool.commit()


## How high the top of the cap is, [param away] from its middle.
static func _cap_height_at(cap: PackedVector2Array, away: float) -> float:
	for i in range(CAP_RIM + 1, cap.size()):
		if away >= cap[i].x:
			return _along(minf(away, cap[i - 1].x), cap[i - 1].x, cap[i].x, cap[i - 1].y, cap[i].y)
	return cap[-1].y


static func _along(value: float, from: float, to: float, out_from: float, out_to: float) -> float:
	return lerpf(out_from, out_to, inverse_lerp(from, to, value))


static func _corner_distance(home: Home) -> float:
	return Vector2(home.width, home.depth).length() * 0.5


static func _stem_radius(home: Home) -> float:
	return _corner_distance(home) * STEM_RADIUS


static func _scaled(profile: Array[Vector2], radius: float, height: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for point in profile:
		points.append(Vector2(point.x * radius, point.y * height))
	return points


static func _add(parent: Node3D, part_name: String, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part
