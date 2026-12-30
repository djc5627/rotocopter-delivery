class_name MapPlaces
extends RefCounted
## The little dioramas on the map's clock face (MapFace), each on an island of its own, and
## the Old Clock in the middle. Static only: never instanced.
##
## A place nobody can go to yet is all in one dark colour: only its shape shows.

## An island's radius, and how high its top is over the face (m).
const ISLAND := 2.15
const ISLAND_TOP := 0.32
## What the places still to come are drawn in, and the tree the Old Clock is in.
const DARK := Color("705c61")
const DARK_TREE := Color("54454f")

const GRASS := Color("80c77a")
const MARSH_GRASS := Color("93b568")
const CROWN := Color(0.25, 0.54, 0.35)
const CLOCK_FACE := Color("f8ebc7")
const CLOCK_HAND := Color("33262e")
const OLD_TREE := preload("res://world/props/tree/old_tree_model.tscn")
const OLD_TREE_SIZE := 1.15

## Where the woods' pines stand (m from the island's middle), and how big they are. The way
## to the marsh leaves from the middle to the right, so there are none there.
const WOODS_PINES: Array[Vector3] = [Vector3(-1.4, 0.52, -0.25), Vector3(-0.8, 0.56, -1.1),
		Vector3(0.15, 0.6, -1.45), Vector3(1.1, 0.52, -1.05), Vector3(-1.0, 0.45, 0.95), Vector3(0.75, 0.42, 1.4)]
const FROST_PINES: Array[Vector3] = [Vector3(-1.15, 0.55, -0.4), Vector3(0.15, 0.6, -1.0),
		Vector3(1.2, 0.52, -0.3), Vector3(-0.55, 0.5, 0.95), Vector3(0.75, 0.45, 0.9)]
## The marsh's pools: where each one's middle is, and its radius (m).
const POOLS: Array[Vector3] = [Vector3(0.05, 1.12, 0.3), Vector3(-1.2, 0.48, -0.9), Vector3(1.15, 0.52, -0.95)]
## The lily pads: along, their radius, and towards us (m). The way in is from the back.
const PADS: Array[Vector3] = [Vector3(-0.72, 0.25, 0.55), Vector3(0.75, 0.28, 0.7), Vector3(0.1, 0.2, 1.1),
		Vector3(1.2, 0.2, -0.9), Vector3(-1.2, 0.18, -0.95)]
const REEDS: Array[Vector2] = [Vector2(-1.55, -0.2), Vector2(-1.4, 0.75), Vector2(1.5, -0.1), Vector2(1.35, 1.05),
		Vector2(-0.75, -1.45), Vector2(0.75, -1.5)]


static func woods() -> Node3D:
	var place := _island(GRASS)
	_add_pines(place, WOODS_PINES, CROWN, Color(0.55, 0.28, 0.22))
	return place


static func marsh() -> Node3D:
	var place := _island(MARSH_GRASS)
	for pool in POOLS:
		var at := Vector3(pool.x, ISLAND_TOP, pool.z)
		place.add_child(ToyPart.ball(pool.y * 1.12, FlightLanding.MUD, at, Vector3(1.0, 0.06, 1.0), 0.0))
		place.add_child(ToyPart.ball(pool.y, FlightLanding.WATER, at + Vector3.UP * 0.03, Vector3(1.0, 0.06, 1.0), 0.0))
	for pad in PADS:
		place.add_child(ToyPart.ball(pad.y, FlightLanding.LILY, Vector3(pad.x, ISLAND_TOP + 0.09, pad.z),
				Vector3(1.0, 0.18, 1.0), 0.0))
	for i in REEDS.size():
		for side: int in [-1, 1]:
			var foot := Vector3(REEDS[i].x + side * 0.09, ISLAND_TOP - 0.05, REEDS[i].y)
			var tall := 0.75 + RoughWood.crooked(i, side) * 0.18
			var top := foot + Vector3(side * 0.08, tall, 0.0)
			place.add_child(ToyPart.tube(foot, top, 0.06, 0.045, FlightLanding.REED))
			place.add_child(ToyPart.tube(top, top + Vector3(side * 0.03, 0.3, 0.0), 0.11, 0.095, FlightLanding.CATTAIL))
	return place


## A hole in a hump, with roots reaching over it.
static func root_caves() -> Node3D:
	var place := _island(DARK)
	place.add_child(ToyPart.ring(0.95, 0.36, DARK, Vector3(0.0, ISLAND_TOP, 0.0)))
	place.add_child(ToyPart.ball(0.75, DARK.darkened(0.45), Vector3(0.0, ISLAND_TOP, 0.0), Vector3(1.0, 0.15, 1.0), 0.0))
	for i in 5:
		var out := Vector3(sin(i * 1.26 + 0.3), 0.0, cos(i * 1.26 + 0.3))
		ToyPart.add_curve(place, out * 1.95 + Vector3.UP * 0.3, out * 1.35 + Vector3.UP * 1.25,
				out * 0.55 + Vector3.UP * 0.55, 0.12, 0.21, DARK)
	return place


static func frost_wood() -> Node3D:
	var place := _island(DARK)
	_add_pines(place, FROST_PINES, DARK, DARK)
	return place


## The gnarled old tree with a small clock in its front.
static func old_clock() -> Node3D:
	var place := ToyModel.new()
	var tree := OLD_TREE.instantiate() as Node3D
	var pine := tree.get_node("Pine") as PineModel
	pine.notch = false
	pine.lean = 7.0
	# Before it's in the tree, where its parts become one mesh.
	_paint(tree, DARK_TREE)
	tree.scale = Vector3.ONE * OLD_TREE_SIZE
	place.add_child(tree)
	for i in 5:
		var out := Vector3(sin(i * 1.26 + 0.6), 0.0, cos(i * 1.26 + 0.6))
		ToyPart.add_curve(place, out * 0.4 + Vector3.UP * 0.7, out * 0.9 + Vector3.UP * 0.35, out * 1.65,
				0.24, 0.09, DARK_TREE)
	var clock := Node3D.new()
	clock.position = Vector3(0.0, 1.95, 1.45)
	clock.rotation_degrees = Vector3(62.0, 0.0, 5.0)
	clock.add_child(ToyPart.lathe(PackedVector2Array([Vector2.ZERO, Vector2(1.05, 0.0), Vector2(1.05, 0.14),
			Vector2(0.0, 0.18)]), CLOCK_FACE, Vector3.ZERO, Vector3.ZERO, 0.0, 40))
	clock.add_child(ToyPart.ring(1.05, 0.15, RoughWood.PLANK, Vector3(0.0, 0.1, 0.0)))
	clock.add_child(ToyPart.box(Vector3(0.15, 0.08, 0.75), CLOCK_HAND, Vector3(0.0, 0.24, -0.32)))
	clock.add_child(ToyPart.box(Vector3(0.15, 0.08, 0.55), CLOCK_HAND, Vector3(-0.2, 0.24, -0.12),
			Vector3(0.0, 60.0, 0.0)))
	place.add_child(clock)
	return place


static func _island(color: Color) -> Node3D:
	var place := ToyModel.new()
	place.add_child(ToyPart.lathe(PackedVector2Array([Vector2.ZERO, Vector2(ISLAND * 0.93, 0.0),
			Vector2(ISLAND, 0.14), Vector2(ISLAND * 0.93, 0.29), Vector2(0.0, ISLAND_TOP)]),
			color, Vector3.ZERO, Vector3.ZERO, 0.2, 40, 0.012, 7))
	return place


## [param pines] are along, their size, and towards us, as WOODS_PINES.
static func _add_pines(to: Node3D, pines: Array[Vector3], crown: Color, trunk: Color) -> void:
	for about in pines:
		var pine := PineModel.new()
		pine.height = 3.2 * about.y
		pine.radius = 1.02 * about.y
		pine.crown_base = 0.6 * about.y
		pine.crown_color = crown
		pine.trunk_color = trunk
		pine.position = Vector3(about.x, ISLAND_TOP - 0.03, about.z)
		to.add_child(pine)


## Colours every part under [param node], and the pine, all the same.
static func _paint(node: Node, color: Color) -> void:
	if node is ToyPart:
		(node as ToyPart).color = color
	elif node is PineModel:
		(node as PineModel).crown_color = color
		(node as PineModel).trunk_color = color
	for child in node.get_children():
		_paint(child, color)
