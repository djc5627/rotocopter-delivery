extends GameTest
## The StationBubbles overlay, over the net and the saw. The net: no bubble on the jetty, a
## white one once it's out, with a pip for each fish it holds, filled as they come, and the
## ring as far as the next one. Full, the ring drains, and it's red and shakes only while the
## fish thrash. Pulled in, or with the big fish on, it's gone. The saw: none while it's off or at rest, white
## over its tree while it cuts, grey with no ring once that's a stump, even when it has grown
## back, and white again on the next. Its tail's tip is over the station on screen, and it's
## as big as if it stood there. One that's freed takes its bubble along.

const SPOT := "res://world/props/fishing_spot/fishing_spot.tscn"
const TREE := "res://world/props/tree/choppable_tree.tscn"
const SAW := "res://world/props/saw/tree_saw.tscn"

var world: Node3D
var overlay: StationBubbles
var camera: Camera3D


func run() -> void:
	world = make_world()
	camera = Camera3D.new()
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0, 14, 10), Vector3.ZERO)
	camera.current = true
	overlay = StationBubbles.new()
	world.add_child(overlay)
	await _net()
	await _saw()
	world.free()


func _net() -> void:
	var spot := add_scene(SPOT, Vector3(5, 0, 2), world) as FishingSpot
	spot.fills_itself = true
	spot.fish_time = 0.3
	spot.full_time = 1.0
	spot.thrash_time = 0.5
	await wait_frames(3)
	check("net: no bubble on the jetty", overlay.bubble_for(spot) == null)
	spot.throw_in()
	await wait_seconds(0.15)
	var bubble := overlay.bubble_for(spot)
	check("net: one once it's out", bubble != null and overlay.get_child_count() == 1)
	if bubble == null:
		return
	check("net: white, with the fishbowl's sticker, three empty pips and a ring", bubble.fill() == overlay.fill_color
			and bubble.texture == ItemPicture.sticker_for(spot.item.model) and bubble.count == 0
			and bubble.most == spot.net_size and bubble.has_ring())
	check("net: the ring is half way to the first fish, evenly", absf(bubble.progress - 0.5) < 0.12
			and bubble.ring_share() == bubble.progress, "%.2f" % bubble.progress)
	_check_place("net", bubble, spot.station_at())
	for i in spot.net_size:
		check("net: fish %d fills a pip" % (i + 1), await until(func() -> bool: return spot.count() == i + 1, 0.5)
				and await _shows(func() -> bool: return bubble.count == i + 1), "%d" % bubble.count)
	check("net: full, it isn't red, and the ring starts to drain", bubble.fill() == overlay.fill_color
			and bubble.mood == StationBubbles.Mood.FULL and bubble.progress > 0.8, "%.2f" % bubble.progress)
	var still := bubble.position.x
	await wait_seconds(0.3)
	check("net: draining along DrainCurve, and still", bubble.progress < 0.8
			and bubble.ring_share() == DrainCurve.shown(bubble.progress) and is_equal_approx(bubble.position.x, still),
			"%.2f" % bubble.progress)
	check("net: it thrashes", await until(spot.is_thrashing, 0.5))
	await wait_frames(2)
	check("net: red, with the ring still draining", bubble.fill() == overlay.alarm_color and bubble.has_ring()
			and bubble.progress < 0.55, "%.2f" % bubble.progress)
	var least := INF
	var most := -INF
	for i in 12:
		await process_frame
		least = minf(least, bubble.position.x)
		most = maxf(most, bubble.position.x)
	check("net: and shaking", most - least > 1.0, "%.1f px" % (most - least))
	check("net: got away: no bubble", await until(func() -> bool: return spot.state() == FishingSpot.State.IDLE, 1.0)
			and await _shows(func() -> bool: return overlay.bubble_for(spot) == null))

	spot.throw_in()
	await wait_frames(3)
	check("net: thrown in again: white again", overlay.bubble_for(spot) != null
			and overlay.bubble_for(spot).fill() == overlay.fill_color)
	spot._state = FishingSpot.State.BIG_BITE
	check("net: none with the big fish on", spot.station_mood() == StationBubbles.Mood.HIDDEN)
	spot._state = FishingSpot.State.OUT
	spot.free()
	await wait_frames(3)
	check("net: freed, its bubble goes too", overlay.get_child_count() == 0, "%d" % overlay.get_child_count())


func _saw() -> void:
	var tree := add_scene(TREE, Vector3(-3, 0, 0), world) as ChoppableTree
	var other := add_scene(TREE, Vector3(2, 0, 0), world) as ChoppableTree
	var saw := add_scene(SAW, Vector3(0, 0, 4), world) as TreeSaw
	tree.regrow_time = 0.3
	await wait_frames(3)
	saw.put_on(tree)
	await wait_frames(3)
	check("saw: no bubble while it's off, even sent to a tree", overlay.bubble_for(saw) == null)
	saw.active = true
	await wait_frames(3)
	check("saw: no bubble at rest", overlay.bubble_for(saw) == null)
	saw.put_on(tree)
	tree.work(tree.hits_per_log * 1.5, tree.global_position + Vector3.BACK)
	await wait_frames(3)
	var bubble := overlay.bubble_for(saw)
	check("saw: one over its tree", bubble != null)
	if bubble == null:
		return
	check("saw: white, with the log's sticker, a pip for each log and one filled", bubble.fill() == overlay.fill_color
			and bubble.texture == ItemPicture.sticker_for(tree.item.model) and bubble.most == tree.logs_per_tree
			and bubble.count == 1, "%d of %d" % [bubble.count, bubble.most])
	check("saw: the ring is half way to the next", absf(bubble.progress - 0.5) < 0.05, "%.2f" % bubble.progress)
	_check_place("saw", bubble, saw.station_at())
	while tree.is_choppable():
		tree.work(1.0, tree.global_position + Vector3.BACK)
	await wait_frames(3)
	check("saw: grey by its stump, every pip filled, no ring", bubble.fill() == overlay.stopped_color
			and bubble.count == tree.logs_per_tree and not bubble.has_ring())
	var back := await until(tree.is_choppable, 1.0)
	await wait_frames(3)
	check("saw: still grey when it has grown back", back and bubble.fill() == overlay.stopped_color
			and bubble.count == tree.logs_per_tree)
	saw.put_on(other)
	await wait_frames(3)
	check("saw: white again on the next, no pips filled", bubble.fill() == overlay.fill_color and bubble.count == 0
			and bubble.has_ring())
	_check_place("saw on the next", bubble, saw.station_at())
	saw.active = false
	check("saw: off, its bubble goes", await _shows(func() -> bool: return overlay.bubble_for(saw) == null))


func _check_place(label: String, bubble: StationBubbles.Bubble, at: Vector3) -> void:
	check("%s: its tip is there on screen" % label, bubble.position.distance_to(camera.unproject_position(at)) < 1.0,
			"%s, %s" % [bubble.position, camera.unproject_position(at)])
	var across := camera.unproject_position(at + Vector3.RIGHT * overlay.world_size).x - camera.unproject_position(at).x
	check("%s: world_size across" % label, absf(bubble.scale.x * overlay.bubble_size - across) < 1.0,
			"%.1f px, %.1f" % [bubble.scale.x * overlay.bubble_size, across])


## Whether [param showing] is true two frames on: the overlay draws after the game has moved.
func _shows(showing: Callable) -> bool:
	await wait_frames(2)
	return showing.call()
