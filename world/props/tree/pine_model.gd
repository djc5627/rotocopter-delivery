@tool
class_name PineModel
extends Node3D
## A pine standing on this node's origin: a flared trunk and a rounded, lumpy
## crown (ToyMesh), in the toy material.
##
## Builds two children, Trunk and Crown, when it loads (in the editor too) and
## updates them when an export changes. They have no owner, so they're never
## saved, but they aren't internal nodes: ElfOutline skips those. Pines of one
## size share their meshes.
##
## Each crown is turned about Y by an angle worked out from where the pine
## stands, not a random roll, so a row of them isn't uniform and nothing else's
## rolls shift. The turn is the crown's own, so this node can be tipped freely.

## How far up the crown starts, as a share of the height.
const CROWN_START := 0.2
## The trunk's height as a share of the pine's: it ends inside the crown.
const TRUNK_SHARE := 0.32
## The trunk's radius at the ground, as a share of the crown's.
const TRUNK_RADIUS := 0.37
## How much darker the crown is at the bottom (ToyMaterial).
const CROWN_SHADE := 0.45

## Height of the whole pine, in m.
@export_range(0.5, 10.0, 0.05) var height := 2.5:
	set(value):
		height = value
		_update()
## Radius of the crown at its widest, in m.
@export_range(0.1, 5.0, 0.01) var radius := 0.98:
	set(value):
		radius = value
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


func _ready() -> void:
	_trunk = _add_part("Trunk")
	_crown = _add_part("Crown")
	_crown.rotation.y = _turn_at(global_position)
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
	var trunk_height := height * TRUNK_SHARE
	_trunk.mesh = ToyMesh.trunk(trunk_height, radius * TRUNK_RADIUS)
	_trunk.material_override = ToyMaterial.make(trunk_color, 0.0, trunk_height)
	var crown_height := height * (1.0 - CROWN_START)
	_crown.position.y = height * CROWN_START
	_crown.mesh = ToyMesh.pine(crown_height, radius)
	_crown.material_override = ToyMaterial.make(crown_color, 0.0, crown_height, CROWN_SHADE)


## The angle (radians) a crown standing at [param at] is turned by.
static func _turn_at(at: Vector3) -> float:
	return fposmod(at.x * 2.4 + at.z * 3.7, TAU)
