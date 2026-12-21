class_name WalkDistances
extends RefCounted
## Walking distances around obstacles, measured on a grid over the board.
##
## The grid's nodes sit every cell metres from bounds.position (x by z, on
## the ground), corners included. A node is blocked if a sphere of the
## walker's radius, centred height metres up, touches a body on mask (the
## world and fences layers by default; areas such as creeks don't count, so
## they're walkable). With a radius below height the sphere stays clear of a
## ground whose top is at y 0.
##
## The search runs once from the start over all 8 neighbours, a straight step
## costing cell and a diagonal one cell * sqrt(2) (Dijkstra: plain breadth-
## first would count a diagonal as short as a straight step). A diagonal step
## needs both straight neighbours free, so paths don't squeeze through the
## corner where two walls meet. Distances are along the grid, so a line at an
## odd angle reads up to about 8% long (exact along the axes and at 45°).
##
## Start and target points snap to the nearest node; a blocked one moves to
## the nearest free node within SNAP_CELLS cells (a gate's middle sits on
## its fence line). Each end adds its distance to its node.
##
## routes() returns the walks themselves, as points on the ground.
##
## Must be called when physics queries are safe (in _physics_process, or
## after a physics frame has run for newly added bodies).

## Physics layers 1 (world) and 8 (fences).
const DEFAULT_MASK := 1 | (1 << 7)
## How far (in cells) a blocked start or target looks for a free node.
const SNAP_CELLS := 2
const NO_PATH := -1.0


## Distance (m) walked from [param from] to each of [param targets] around
## whatever is on [param mask], over the grid covering [param bounds]
## (board x by z). -1 for a target that can't be reached (or is outside the
## bounds).
static func measure(space: PhysicsDirectSpaceState3D, from: Vector3, targets: PackedVector3Array,
		bounds: Rect2, radius: float, cell: float = 0.25, height: float = 0.5,
		mask: int = DEFAULT_MASK) -> Array[float]:
	var result: Array[float] = []
	for route in routes(space, from, targets, bounds, radius, cell, height, mask):
		result.append(route.distance)
	return result


## Like measure(), but each target gets {distance: float (-1 for no path),
## points: PackedVector3Array (empty for no path)}: the walk on the ground
## (y 0) from [param from] through the grid nodes to the target, with the
## nodes along each straight run left out.
static func routes(space: PhysicsDirectSpaceState3D, from: Vector3, targets: PackedVector3Array,
		bounds: Rect2, radius: float, cell: float = 0.25, height: float = 0.5,
		mask: int = DEFAULT_MASK) -> Array[Dictionary]:
	var cols := int(floor(bounds.size.x / cell + 0.001)) + 1
	var rows := int(floor(bounds.size.y / cell + 0.001)) + 1
	var blocked := blocked_grid(space, bounds, radius, cell, height, mask)
	var result: Array[Dictionary] = []
	for i in targets.size():
		result.append({distance = NO_PATH, points = PackedVector3Array()})
	var start := _snap(from, bounds, cell, cols, rows, blocked)
	if start < 0:
		return result
	var parent := PackedInt32Array()
	var dist := _search(start, cols, rows, blocked, cell, parent)
	var start_offset := _flat_distance(from, _node_position(start, bounds, cell, cols))
	for i in targets.size():
		var goal := _snap(targets[i], bounds, cell, cols, rows, blocked)
		if goal < 0 or dist[goal] == INF:
			continue
		result[i].distance = dist[goal] + start_offset \
				+ _flat_distance(targets[i], _node_position(goal, bounds, cell, cols))
		result[i].points = _trace(from, targets[i], goal, parent, bounds, cell, cols)
	return result


## Where a delivery walk starts: 1 m in front of the middle of [param counter]
## (a PackageCounter; its front faces its local +Z, out of the post office),
## on the ground.
static func counter_point(counter: Node3D) -> Vector3:
	var front := counter.global_basis.z
	front.y = 0.0
	var point := counter.global_position + front.normalized()
	point.y = 0.0
	return point


## Where a delivery walk ends: the middle of the yard's front edge (its
## gate), or 1 m in front of the doorstep for a home without a yard.
static func gate_point(home: Home) -> Vector3:
	var local := Vector3(0, 0, home.yard_depth) if home.has_yard \
			else Vector3(0, 0, home.doorstep_depth + 1.0)
	var point := home.to_global(local)
	point.y = 0.0
	return point


## "14.5 m · 9.7 s" for [param distance] metres at [param speed] m/s, or
## "no path" for a negative distance.
static func label_text(distance: float, speed: float) -> String:
	if distance < 0.0:
		return "no path"
	return "%.1f m · %.1f s" % [distance, distance / speed]


## The walk from [param from] to [param to] through node [param goal]'s
## parents, with points in the middle of straight runs dropped.
static func _trace(from: Vector3, to: Vector3, goal: int, parent: PackedInt32Array,
		bounds: Rect2, cell: float, cols: int) -> PackedVector3Array:
	var nodes := PackedInt32Array()
	var node := goal
	while node >= 0:
		nodes.append(node)
		node = parent[node]
	nodes.reverse()
	var raw := PackedVector3Array([Vector3(from.x, 0.0, from.z)])
	for n in nodes:
		raw.append(_node_position(n, bounds, cell, cols))
	raw.append(Vector3(to.x, 0.0, to.z))
	var points := PackedVector3Array([raw[0]])
	for i in range(1, raw.size() - 1):
		var a := raw[i] - points[points.size() - 1]
		var b := raw[i + 1] - raw[i]
		if a.length_squared() < 0.000001:
			continue
		if b.length_squared() > 0.000001 and absf(a.normalized().dot(b.normalized()) - 1.0) < 0.0001:
			continue
		points.append(raw[i])
	if raw[raw.size() - 1].distance_squared_to(points[points.size() - 1]) > 0.000001:
		points.append(raw[raw.size() - 1])
	return points


## One byte per node (row-major, x fastest): 1 if blocked. See the class
## notes for the grid's layout.
static func blocked_grid(space: PhysicsDirectSpaceState3D, bounds: Rect2, radius: float,
		cell: float = 0.25, height: float = 0.5, mask: int = DEFAULT_MASK) -> PackedByteArray:
	var cols := int(floor(bounds.size.x / cell + 0.001)) + 1
	var rows := int(floor(bounds.size.y / cell + 0.001)) + 1
	var blocked := PackedByteArray()
	blocked.resize(cols * rows)
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.collision_mask = mask
	query.collide_with_areas = false
	query.collide_with_bodies = true
	for row in rows:
		for col in cols:
			query.transform = Transform3D(Basis.IDENTITY, Vector3(
					bounds.position.x + col * cell, height, bounds.position.y + row * cell))
			if not space.intersect_shape(query, 1).is_empty():
				blocked[row * cols + col] = 1
	return blocked


## Dijkstra from node [param start]: the grid distance to every node (INF
## where unreachable). Fills [param parent] with each node's previous node on
## its shortest walk (-1 for the start and unreached nodes).
static func _search(start: int, cols: int, rows: int, blocked: PackedByteArray,
		cell: float, parent: PackedInt32Array) -> PackedFloat64Array:
	var dist := PackedFloat64Array()
	dist.resize(cols * rows)
	dist.fill(INF)
	dist[start] = 0.0
	parent.resize(cols * rows)
	parent.fill(-1)
	var diagonal := cell * sqrt(2.0)
	# Binary min-heap of [distance, node].
	var heap_d := PackedFloat64Array([0.0])
	var heap_n := PackedInt32Array([start])
	while not heap_n.is_empty():
		var d := heap_d[0]
		var node := heap_n[0]
		_heap_pop(heap_d, heap_n)
		if d > dist[node]:
			continue
		var col := node % cols
		var row := node / cols
		for dz: int in [-1, 0, 1]:
			for dx: int in [-1, 0, 1]:
				if dx == 0 and dz == 0:
					continue
				var c := col + dx
				var r := row + dz
				if c < 0 or r < 0 or c >= cols or r >= rows:
					continue
				var next := r * cols + c
				if blocked[next]:
					continue
				var step := cell
				if dx != 0 and dz != 0:
					# No cutting the corner between two blocked nodes.
					if blocked[row * cols + c] or blocked[r * cols + col]:
						continue
					step = diagonal
				var nd := d + step
				if nd < dist[next]:
					dist[next] = nd
					parent[next] = node
					_heap_push(heap_d, heap_n, nd, next)
	return dist


## The node nearest [param point], or the nearest free one within
## SNAP_CELLS if that's blocked; -1 if none (or the point is off the grid).
static func _snap(point: Vector3, bounds: Rect2, cell: float, cols: int, rows: int,
		blocked: PackedByteArray) -> int:
	var fc := (point.x - bounds.position.x) / cell
	var fr := (point.z - bounds.position.y) / cell
	var col := roundi(fc)
	var row := roundi(fr)
	if col < 0 or row < 0 or col >= cols or row >= rows:
		return -1
	if not blocked[row * cols + col]:
		return row * cols + col
	var best := -1
	var best_d := INF
	for r in range(row - SNAP_CELLS, row + SNAP_CELLS + 1):
		for c in range(col - SNAP_CELLS, col + SNAP_CELLS + 1):
			if c < 0 or r < 0 or c >= cols or r >= rows or blocked[r * cols + c]:
				continue
			var d := Vector2(c - fc, r - fr).length_squared()
			if d < best_d:
				best_d = d
				best = r * cols + c
	return best


static func _node_position(node: int, bounds: Rect2, cell: float, cols: int) -> Vector3:
	return Vector3(bounds.position.x + (node % cols) * cell, 0.0,
			bounds.position.y + (node / cols) * cell)


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _heap_push(heap_d: PackedFloat64Array, heap_n: PackedInt32Array, d: float, node: int) -> void:
	heap_d.append(d)
	heap_n.append(node)
	var i := heap_d.size() - 1
	while i > 0:
		var parent := (i - 1) / 2
		if heap_d[parent] <= heap_d[i]:
			break
		_heap_swap(heap_d, heap_n, i, parent)
		i = parent


static func _heap_pop(heap_d: PackedFloat64Array, heap_n: PackedInt32Array) -> void:
	var last := heap_d.size() - 1
	heap_d[0] = heap_d[last]
	heap_n[0] = heap_n[last]
	heap_d.resize(last)
	heap_n.resize(last)
	var i := 0
	while true:
		var left := i * 2 + 1
		var right := left + 1
		var smallest := i
		if left < last and heap_d[left] < heap_d[smallest]:
			smallest = left
		if right < last and heap_d[right] < heap_d[smallest]:
			smallest = right
		if smallest == i:
			break
		_heap_swap(heap_d, heap_n, i, smallest)
		i = smallest


static func _heap_swap(heap_d: PackedFloat64Array, heap_n: PackedInt32Array, a: int, b: int) -> void:
	var td := heap_d[a]
	heap_d[a] = heap_d[b]
	heap_d[b] = td
	var tn := heap_n[a]
	heap_n[a] = heap_n[b]
	heap_n[b] = tn
