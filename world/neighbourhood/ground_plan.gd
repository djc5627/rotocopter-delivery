class_name GroundPlan
extends RefCounted
## Where a board layout's paths, coloured zones, water, homes and trees are,
## seen from above, and how far a point is from them. BoardGround draws from it
## and decoration is placed by it.
##
## A flat rectangle is a Vector4: its middle's x and z, then half its size along
## x and z, all in world space. Only pieces turned by a quarter turn (or not at
## all) are in it: PathStrips, GroundPatches and Creeks at any other angle are
## left out. A Home at an angle counts as the straight rectangle round it.
##
## It's a snapshot holding only numbers, so it outlives the layout it was read
## from. Read it once the layout is in the tree.

## How far from a quarter turn still counts as one, in degrees.
const TURN_TOLERANCE := 1.0
## Half the width of a tree at the ground, in m (a ChoppableTree's body).
const TREE_RADIUS := 0.35

## The PathStrips, in tree order.
var paths: Array[Vector4] = []
## The GroundPatches, in tree order, and the colour of each.
var zones: Array[Vector4] = []
var zone_colors := PackedColorArray()
## The Creek pieces, in tree order.
var creeks: Array[Vector4] = []
## Which way each of those flows (x and z, 1 long) and its push_speed in m/s.
var creek_flows: Array[Vector3] = []
## The Ponds: the middle's x and z, and the radius.
var ponds: Array[Vector3] = []
## The Homes' walls and the ChoppableTrees, in tree order.
var solids: Array[Vector4] = []
## The Homes' doorsteps: flat, but nothing should grow through them.
var doorsteps: Array[Vector4] = []


## The plan of everything under [param root] (an empty one for null).
static func of(root: Node) -> GroundPlan:
	var plan := GroundPlan.new()
	for piece in pieces(root):
		plan._add(piece)
	return plan


## Every node under [param root] that a plan reads, in tree order. Skips
## anything queued for deletion, with all that's under it.
static func pieces(root: Node) -> Array[Node3D]:
	var found: Array[Node3D] = []
	if root:
		_collect(root, found)
	return found


## True if [param node] is turned by a quarter turn or not at all, and lies
## flat, so it can be a rectangle of the plan.
static func is_square_on(node: Node3D) -> bool:
	var basis := node.global_basis.orthonormalized()
	var least := cos(deg_to_rad(TURN_TOLERANCE))
	return basis.y.y >= least and maxf(absf(basis.x.x), absf(basis.x.z)) >= least


## How far [param point] (world, height ignored) is from the nearest path's
## edge, in m: negative on a path, INF with no paths. The straight edges, without
## the wobble they're drawn with.
func path_distance(point: Vector3) -> float:
	return _nearest(paths, point)


## The same for the water's edge: creeks and ponds (bridges are ignored).
func water_distance(point: Vector3) -> float:
	var nearest := _nearest(creeks, point)
	for pond in ponds:
		nearest = minf(nearest, Vector2(point.x - pond.x, point.z - pond.y).length() - pond.z)
	return nearest


## The same for homes (walls and doorstep) and trees.
func solid_distance(point: Vector3) -> float:
	return minf(_nearest(solids, point), _nearest(doorsteps, point))


static func _collect(node: Node, found: Array[Node3D]) -> void:
	# queue_free() marks only the node it's called on, not its children.
	if node.is_queued_for_deletion():
		return
	if node is PathStrip or node is GroundPatch or node is Creek or node is Pond \
			or node is Home or node is ChoppableTree:
		found.append(node as Node3D)
		return
	for child in node.get_children():
		_collect(child, found)


func _add(piece: Node3D) -> void:
	if piece is Home:
		var home := piece as Home
		solids.append(_rect(home, Vector2(home.width, home.depth), -home.depth * 0.5))
		doorsteps.append(_rect(home, Vector2(home.door_width, home.doorstep_depth), home.doorstep_depth * 0.5))
	elif piece is ChoppableTree:
		var at := piece.global_position
		solids.append(Vector4(at.x, at.z, TREE_RADIUS, TREE_RADIUS))
	elif piece is Pond:
		var centre := piece.global_position
		ponds.append(Vector3(centre.x, centre.z, (piece as Pond).radius))
	elif not is_square_on(piece):
		return
	elif piece is PathStrip:
		var strip := piece as PathStrip
		paths.append(_rect(strip, Vector2(strip.width, strip.length)))
	elif piece is GroundPatch:
		var patch := piece as GroundPatch
		zones.append(_rect(patch, patch.size))
		zone_colors.append(patch.color)
	elif piece is Creek:
		var creek := piece as Creek
		creeks.append(_rect(creek, Vector2(creek.width, creek.length)))
		var flow := -creek.global_basis.z.normalized()
		creek_flows.append(Vector3(flow.x, flow.z, creek.push_speed))


## The rectangle [param size] across (local x by z), [param forward] m along
## [param node]'s local Z from its origin, as it lies in the world.
static func _rect(node: Node3D, size: Vector2, forward := 0.0) -> Vector4:
	var middle := node.global_transform * Vector3(0, 0, forward)
	var along_x := node.global_basis.x * size.x * 0.5
	var along_z := node.global_basis.z * size.y * 0.5
	return Vector4(middle.x, middle.z, absf(along_x.x) + absf(along_z.x), absf(along_x.z) + absf(along_z.z))


static func _nearest(rects: Array[Vector4], point: Vector3) -> float:
	var nearest := INF
	for rect in rects:
		var out := Vector2(absf(point.x - rect.x) - rect.z, absf(point.z - rect.y) - rect.w)
		nearest = minf(nearest, out.max(Vector2.ZERO).length() + minf(maxf(out.x, out.y), 0.0))
	return nearest
