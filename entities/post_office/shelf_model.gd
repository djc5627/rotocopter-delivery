class_name ShelfModel
extends Node3D
## What the post office's counter looks like: three rough planks nailed to
## stumps, in dark, cool wood that the boxes stand out on. Its top is flat enough to stand boxes on.
##
## The planks and stumps are ToyParts. The nail heads are joined into one mesh, an
## internal child: too small to be outlined with the shelf (ElfOutline skips internal
## ones). So is each slot's place, a flat box-sized shape that isn't drawn, only
## outlined when the free slot is what's asked for (slot_place()).

const PLANK := Color(0.25, 0.17, 0.17)
const STUMP := Color(0.47, 0.32, 0.21)
const NAIL := Color(0.62, 0.62, 0.64)
## The depth (m) the planks' and stumps' sizes below are for: they scale with it.
const DEPTH := 0.6
const PLANK_WIDTH := 0.225
const PLANK_THICKNESS := 0.15
## Each plank, from the back to the front: how far it's from the middle, how much
## longer than the row of slots, how far off to the side, how far its top is
## below the shelf's (m, so crossing planks don't flicker), how far each end is
## turned to the front or back (m), and how much lighter it is than PLANK.
const PLANKS: Array[Dictionary] = [
	{z = -0.235, longer = 0.05, aside = 0.03, drop = 0.004, skew = -0.02, lighter = 0.0},
	{z = 0.0, longer = 0.21, aside = -0.05, drop = 0.0, skew = 0.015, lighter = 0.07},
	{z = 0.235, longer = 0.11, aside = 0.04, drop = 0.002, skew = -0.011, lighter = -0.06},
]
## How far the stumps' tops are below the shelf's: inside the planks (m).
const STUMP_DROP := 0.13
## From the end of the row of slots to the middle of the outer stump (m).
const STUMP_INSET := 0.465
## The furthest apart two stumps stand (m).
const STUMP_GAP := 3.6
const NAIL_RADIUS := 0.035
## How far nail heads and a slot's place stick out of the plank (m).
const NAIL_HEIGHT := 0.015
const PLACE_HEIGHT := 0.004
## How much of a slot its place covers.
const PLACE_SHARE := 0.85
## From the end of the row of slots to the outer nails (m).
const NAIL_INSET := 0.08

## Slot index → its place.
var _places: Array[MeshInstance3D] = []


## Builds the shelf, standing on y = 0 and centred on the origin, for
## [param slots] boxes [param spacing] apart along X. Boxes rest at
## [param height], and it's about [param depth] deep (m). Call it once.
func build(slots: int, spacing: float, height: float, depth: float) -> void:
	var length := slots * spacing
	var deep := depth / DEPTH
	_add_stumps(length, height, deep)

	var thick := minf(PLANK_THICKNESS, height * 0.5)
	var nails := SurfaceTool.new()
	for row in PLANKS.size():
		var look := PLANKS[row]
		var lighter: float = look.lighter
		var plank := ToyPart.box(Vector3(length + look.longer, thick, PLANK_WIDTH * deep),
				PLANK.lightened(lighter) if lighter > 0.0 else PLANK.darkened(-lighter),
				Vector3(look.aside, height - look.drop - thick * 0.5, look.z * deep),
				Vector3(0.0, -rad_to_deg(atan2(look.skew * deep, length * 0.5)), 0.0), 0.035, 0.25)
		plank.name = "Plank%d" % (row + 1)
		add_child(plank)
		# On the plank, which is turned and off to the side.
		var top := plank.transform * Transform3D(Basis.IDENTITY, Vector3(-look.aside, thick * 0.5, 0.0))
		_add_nails(nails, top, slots, spacing)
	_add_details("Nails", nails, NAIL, 0.1)
	for slot in slots:
		var shape := SurfaceTool.new()
		shape.append_from(ToyMesh.rounded_box(Vector3(spacing * PLACE_SHARE, PLACE_HEIGHT * 2.0, depth * PLACE_SHARE),
				PLACE_HEIGHT, 2), 0, Transform3D.IDENTITY)
		var place := _add_details("Place%d" % (slot + 1), shape, PLANK, 0.0)
		# No camera draws it, but it counts as visible for the outline (ElfOutline).
		place.layers = 0
		place.position = _slot_place(slot, slots, spacing, height)
		_places.append(place)


## Where slot [param i] is, as a flat mesh standing at the middle of the slot, or null if
## there's no such slot.
func slot_place(i: int) -> MeshInstance3D:
	return _places[i] if i >= 0 and i < _places.size() else null


## The middle of slot [param slot], on top of the shelf.
func _slot_place(slot: int, slots: int, spacing: float, height: float) -> Vector3:
	return Vector3((slot - (slots - 1) * 0.5) * spacing, height, 0.0)


func _add_stumps(length: float, height: float, deep: float) -> void:
	var tall := maxf(height - STUMP_DROP, height * 0.6)
	var outer := maxf(length * 0.5 - STUMP_INSET, 0.0)
	# One in the middle where two would run into each other.
	var count := 1 if outer < 0.35 else ceili(outer * 2.0 / STUMP_GAP) + 1
	for i in count:
		var x := 0.0 if count == 1 else lerpf(-outer, outer, i / (count - 1.0))
		var stump := ToyPart.lathe(PackedVector2Array([Vector2(0.3, 0.0), Vector2(0.27, tall * 0.12),
				Vector2(0.225, tall * 0.45), Vector2(0.24, tall)]), STUMP, Vector3(x, 0.0, 0.02 * deep),
				Vector3(0.0, 67.0 * (i * 2 - 1), 0.0), 0.35, 28, 0.05, 7)
		stump.scale = Vector3(1.15 * deep, 1.0, deep)
		stump.name = "Stump%d" % (i + 1)
		add_child(stump)


## Adds a plank's nail heads to [param into]: one between every two slots and one
## at each end. [param top] is the middle of the row on the plank's top.
func _add_nails(into: SurfaceTool, top: Transform3D, slots: int, spacing: float) -> void:
	var end := slots * spacing * 0.5
	var head := Basis.from_scale(Vector3(1.0, NAIL_HEIGHT / NAIL_RADIUS, 1.0))
	for i in slots + 1:
		var x := clampf(i * spacing - end, NAIL_INSET - end, end - NAIL_INSET)
		into.append_from(ToyMesh.ball(NAIL_RADIUS, 12), 0, top * Transform3D(head, Vector3(x, 0.0, 0.03)))


func _add_details(called: String, shapes: SurfaceTool, color: Color, shade: float) -> MeshInstance3D:
	var details := MeshInstance3D.new()
	details.name = called
	details.mesh = shapes.commit()
	var bounds := details.mesh.get_aabb()
	details.material_override = ToyMaterial.make(color, bounds.position.y, bounds.end.y, shade, false)
	# Too flat to cast one that shows.
	details.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(details, false, Node.INTERNAL_MODE_BACK)
	return details
