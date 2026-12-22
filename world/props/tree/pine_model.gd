@tool
class_name PineModel
extends Node3D
## A pine standing on this node's origin: a flared trunk and a rounded, lumpy
## crown (ToyMesh), in the toy material.
##
## Builds its children, Trunk, Crown and (with [member notch]) Notch, when it
## loads (in the editor too) and updates them when an export changes. They have
## no owner, so they're never saved, but they aren't internal nodes: ElfOutline
## skips those. Pines of one size share their meshes.
##
## Each crown is turned about Y, and leans if [member lean] says so, by angles
## worked out from where the pine stands, not a random roll, so a row of them
## isn't uniform and nothing else's rolls shift. Both are the crown's own, so
## this node can be tipped freely.

## How far the trunk reaches up into the crown, as a share of the pine's height.
const TRUNK_INSIDE := 0.12
## The notch: (share of the trunk's foot radius, share of its height) points.
const NOTCH_PROFILE: PackedVector2Array = [
	Vector2(0.37, 0.27), Vector2(0.67, 0.32), Vector2(0.67, 0.37), Vector2(0.37, 0.44)]
const NOTCH_COLOR := Color(0.86, 0.68, 0.46)
## How much darker the crown is at the bottom (ToyMaterial).
const CROWN_SHADE := 0.45

## Height of the whole pine, in m.
@export_range(0.5, 10.0, 0.01) var height := 2.5:
	set(value):
		height = value
		_update()
## Radius of the crown at its widest, in m.
@export_range(0.1, 5.0, 0.01) var radius := 0.98:
	set(value):
		radius = value
		_update()
## How far up the crown starts, in m. The trunk ends a little way inside it.
@export_range(0.0, 5.0, 0.01) var crown_base := 0.5:
	set(value):
		crown_base = value
		_update()
## How many skirts the crown has.
@export_range(1, 8) var tiers := 3:
	set(value):
		tiers = value
		_update()
## The most the crown leans, in degrees: each pine's leans by two thirds of this
## or more, depending on where it stands.
@export_range(0.0, 20.0, 0.1) var lean := 0.0:
	set(value):
		lean = value
		_update()
## The trunk's radius at the ground, as a share of the crown's.
@export_range(0.05, 1.0, 0.001) var trunk_width := 0.37:
	set(value):
		trunk_width = value
		_update()
## A pale axe cut round the trunk.
@export var notch := false:
	set(value):
		notch = value
		_update()
@export var crown_color := Color(0.16, 0.47, 0.31):
	set(value):
		crown_color = value
		_update()
@export var trunk_color := Color(0.55, 0.28, 0.2):
	set(value):
		trunk_color = value
		_update()

var _trunk: MeshInstance3D
var _crown: MeshInstance3D
## Only while there's a notch.
var _notch: MeshInstance3D
## Where it stood (world) when it loaded, which the crown's turn and lean follow.
var _stands_at := Vector3.ZERO


func _ready() -> void:
	_stands_at = global_position
	_trunk = _add_part("Trunk")
	_crown = _add_part("Crown")
	_update()


func _add_part(part_name: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	add_child(part)
	return part


## Gives both parts the meshes and materials the exports ask for.
func _update() -> void:
	if _crown == null:
		return
	var trunk_height := crown_base + height * TRUNK_INSIDE
	var trunk_radius := radius * trunk_width
	_trunk.mesh = ToyMesh.trunk(trunk_height, trunk_radius)
	_trunk.material_override = ToyMaterial.make(trunk_color, 0.0, trunk_height)
	var crown_height := maxf(height - crown_base, 0.1)
	_crown.position.y = crown_base
	_crown.rotation = Vector3(0.0, _turn_at(_stands_at), deg_to_rad(lean * _lean_share_at(_stands_at)))
	_crown.mesh = ToyMesh.pine(crown_height, radius, tiers)
	_crown.material_override = ToyMaterial.make(crown_color, 0.0, crown_height, CROWN_SHADE)
	_update_notch(trunk_height, trunk_radius)


## Adds, updates or removes the notch.
func _update_notch(trunk_height: float, trunk_radius: float) -> void:
	if not notch:
		if _notch:
			_notch.free()
			_notch = null
		return
	if _notch == null:
		_notch = _add_part("Notch")
	var profile := PackedVector2Array()
	for point in NOTCH_PROFILE:
		profile.append(point * Vector2(trunk_radius, trunk_height))
	_notch.mesh = ToyMesh.lathe(profile, 12)
	_notch.material_override = ToyMaterial.make(NOTCH_COLOR, 0.0, trunk_height, 0.0)


## The angle (radians) a crown standing at [param at] is turned by.
static func _turn_at(at: Vector3) -> float:
	return fposmod(at.x * 2.4 + at.z * 3.7, TAU)


## How much of lean (2/3 to 1) a crown standing at [param at] has.
static func _lean_share_at(at: Vector3) -> float:
	return lerpf(2.0 / 3.0, 1.0, 0.5 + 0.5 * sin(at.x * 1.7 - at.z * 2.9))
