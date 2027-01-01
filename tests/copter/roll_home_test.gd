extends GameTest
## The copter part "Finds roll home" (RollHome, Package.roll), on the real board, the long trips
## at FASTER times its speed and the rest at its own. From every tree, spore rock, the jetty's big catch and a firefly, what's gathered
## ends up in its bin, once each, and so does what starts behind a home, off the board, or on a
## roof, and a beetle's drop that would have aged away. On the way each keeps to its straight
## line and its speed, over the creek too, and is never inside anything solid, nor are two in
## the same place. LostPackages leaves them alone. It's slower than an elf carrying one.
##
## Nothing rolls without the part, before roll_after, or once the day is over: one that's hopping
## then lands first. Boxes and what has no open bin stay put. Picked up, on the ground or in
## mid-hop, or eaten, the roll is over and leaves no trace, and it starts over after.

const PACKAGE_SCENE := "res://entities/package/package.tscn"
const BOWL := preload("res://data/items/fishbowl.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const LAMP := preload("res://data/items/lamp.tres")
const LOG := preload("res://data/items/log.tres")
## Open lawn, with nothing between it and the bins, and a spot across the creek from them.
const LAWN := Vector3(-3.5, 0, 4.0)
const ACROSS := Vector3(5.2, 0, -5.2)
const FASTER := 2.5
const SOLID := 1 | 16 | 64 | 128

var level: Node
var elves: Array[Elf] = []
var boosts: RunBoosts
var zone: SafeZone
var homes: Array[Home] = []
## Each one followed: {package, name, item, from, last, off, slowest, fastest, inside,
## high, creek, near}.
var tracks: Array[Dictionary] = []


func run() -> void:
	await _board(&"beetle_rocks")
	await _without_the_part()
	await _from_everywhere()
	await _taken_on_the_way()
	await _eaten()
	await _someone_lands_first()
	await _part_gone()
	await _day_over()
	await _board(&"firefly_glade")
	await _from_the_glade()
	RunState.reset()


func _board(place: StringName) -> void:
	if level:
		level.free()
		await wait_frames(2)
	tracks.clear()
	RunState.reset()
	RunState.forced_place = place
	level = load_level()
	await wait_frames(3)
	disable_pests()
	open_every_bin()
	# It would set player 1's touch_move.
	level.find_children("*", "TouchControls", true, false)[0].free()
	elves.assign(get_nodes_in_group(&"players"))
	boosts = level.find_children("*", "RunBoosts", true, false)[0] as RunBoosts
	zone = (get_first_node_in_group(&"depositors") as DepositZone).zone
	var spawner := level.find_children("*", "CustomerSpawner", true, false)[0] as CustomerSpawner
	spawner.set_physics_process(false)
	homes.assign(spawner.get_homes())
	# Out of everything's way.
	elves[0].global_position = Vector3(-14, 0, 6)
	elves[1].global_position = Vector3(-13, 0, 6)


func _win() -> RollHome:
	RunState.win_part(&"wheels", &"roll")
	boosts.apply()
	return boosts._roll_home


func _without_the_part() -> void:
	var fish := _lay(BOWL, LAWN)
	await wait_seconds(0.2)
	var lies := fish.global_position
	RunState.win_part(&"wheels", &"pack")
	boosts.apply()
	await wait_seconds(1.5)
	check("without the part: nothing rolls", boosts._roll_home == null and not fish.is_rolling()
			and fish.global_position.distance_to(lies) < 0.01)
	fish.free()
	var rolls := _win()
	boosts.apply()
	check("with it there's one RollHome", rolls != null and boosts._roll_home == rolls
			and boosts.find_children("*", "RollHome", true, false).size() == 1)


func _from_everywhere() -> void:
	var rolls := boosts._roll_home
	var lost := level.find_children("*", "LostPackages", true, false)[0] as LostPackages
	rolls.roll_speed *= FASTER
	# Less than the way in from off the board takes. They set off one a frame.
	lost.return_delay = rolls.roll_after + 0.3
	var wanted: Dictionary[DeliveryItem, int] = {BOWL: 0, JAR: 0, LAMP: 0, LOG: 0}
	var stock: Dictionary[DeliveryItem, int] = {}
	for item in wanted:
		stock[item] = _bin(item).stock()

	# First in line, as LostPackages counts from now.
	_follow(_lay(BOWL, Vector3(21.5, 0, 0.5)), "a fish off the board")
	var high := _follow(_lay(LOG, homes[2].to_global(Vector3(0, 0, -homes[2].depth * 0.5))), "a log on a roof")
	high.global_position.y = 3.0
	wanted[BOWL] += 1
	wanted[LOG] += 1
	var elf := elves[1]
	for tree: ChoppableTree in get_nodes_in_group(&"choppable_trees"):
		elf.global_position = tree.global_position + Vector3(0, 0, -0.9)
		for i in tree.logs_per_tree:
			_follow(tree.chop(elf.global_position, elf, tree.hits_per_log), "a log of %s" % tree.name)
			wanted[LOG] += 1
	for patch: ItemBin in get_nodes_in_group(&"item_bins").filter(func(bin: ItemBin) -> bool: return bin.harvest):
		elf.global_position = patch.global_position + Vector3(0.9, 0, 0.3)
		var jar := patch.take()
		_follow(Gathered.give(elf, jar.item, patch.global_position + Vector3.UP * 0.5), "a jar of %s" % patch.name)
		jar.free()
		wanted[JAR] += 1
	check("setup: four trees and two rocks", wanted[LOG] >= 12 and wanted[JAR] == 2, str(wanted))
	var jetty := get_first_node_in_group(&"fishing_spots") as FishingSpot
	elf.global_position = jetty.global_position + Vector3(-0.6, 0, 0)
	var before := get_nodes_in_group(&"packages")
	jetty._drop_big_catch(level, Gathered.beside(elf, jetty.global_position))
	for node in get_nodes_in_group(&"packages"):
		if not before.has(node):
			_follow(node as Package, "a fish of the big catch")
			wanted[BOWL] += 1
	check("setup: the big catch", wanted[BOWL] == 4, str(wanted[BOWL]))
	elf.global_position = Vector3(-13, 0, 6)

	# Behind each home, seen from the bin.
	for home in homes:
		var middle := home.to_global(Vector3(0, 0, -home.depth * 0.5))
		var from := middle + flat(middle - _bin(LAMP).global_position).normalized() * 1.7
		var lamp := _follow(_lay(LAMP, from), "a lamp behind %s" % home.name)
		tracks.back().over = home
		wanted[LAMP] += 1
	# Over the pond, and a beetle's drop.
	_follow(_lay(BOWL, Vector3(13.6, 0, 4.6)), "a fish behind the pond")
	wanted[BOWL] += 1
	var drop := _follow(_lay(JAR, Vector3(13, 0, -3.2)), "a drop that ages")
	drop.lifetime = 1.5
	wanted[JAR] += 1
	# These stay.
	var box := _lay(BOWL, Vector3(-1, 0, 2.6))
	box.packed = true
	var odd := (load("res://data/items/glowing_tank.tres") as DeliveryItem)
	var nowhere := _lay(odd, Vector3(0.5, 0, 2.6))
	await wait_frames(2)
	var stays := [flat(box.global_position), flat(nowhere.global_position)]

	var late := 0.0
	var starts := 1e9
	for i in 60 * 16:
		await physics_frame
		_watch()
		if starts > 1e6 and boosts._roll_home.rolling() > 0:
			starts = i / 60.0
		if _all_gone():
			late = i / 60.0
			break
	check("they set off after roll_after", absf(starts - rolls.roll_after) < 0.15, "%.2f s" % starts)
	check("they're all gone in time", late > 0.0, str(_left()))
	for item in wanted:
		check("%s: each counted once" % item.display_name, _bin(item).stock() - stock[item] == wanted[item],
				"%d of %d" % [_bin(item).stock() - stock[item], wanted[item]])
	_check_ways(rolls.roll_speed)
	rolls.roll_speed /= FASTER
	check("the jars, fish and a log went over the creek", tracks.filter(
			func(track: Dictionary) -> bool: return track.creek).size() >= 9)
	for track: Dictionary in tracks:
		if track.has("over"):
			check("%s: it went over the roof" % track.name, track.high > 1.9, "%.2f" % track.high)
	check("a box stays", not box.is_rolling() and flat(box.global_position).distance_to(stays[0]) < 0.05)
	check("so does what has no bin", not nowhere.is_rolling()
			and flat(nowhere.global_position).distance_to(stays[1]) < 0.05)
	box.free()
	nowhere.free()
	tracks.clear()
	await _high_up(lost)
	await _shut_bin()
	await _against_an_elf()


## Over a home, and in one long low hop over a row of boxes, at its own speed. Each takes far
## longer than LostPackages waits, and over the boxes an elf could reach it all the while.
func _high_up(lost: LostPackages) -> void:
	var rolls := boosts._roll_home
	lost.return_delay = 0.3
	var middle := homes[2].to_global(Vector3(0, 0, -homes[2].depth * 0.5))
	var bin := _bin(LAMP)
	var before := bin.stock()
	_follow(_lay(LAMP, middle + flat(middle - bin.global_position).normalized() * 1.7), "over a home at its own speed")
	var fish := _follow(_lay(BOWL, LAWN), "over the boxes")
	var boxes: Array[Package] = []
	for i in 4:
		boxes.append(_lay(BOWL, LAWN.move_toward(flat(_bin(BOWL).global_position), 1.0 + i * 0.85)))
		boxes[i].packed = true
	var bowls := _bin(BOWL).stock()
	await until(func() -> bool:
			_watch()
			return _all_gone(), 8.0)
	var high: float = tracks[1].high + Package.ITEM_SIZE.y * 0.5
	check("over the boxes: counted, and no higher than an elf reaches", _bin(BOWL).stock() == bowls + 1
			and high > lost.max_height and high < ElfReach.MAX_HEIGHT_APART, "%.2f" % high)
	for box in boxes:
		box.free()
	check("over a home at its own speed: counted", bin.stock() == before + 1)
	_check_ways(rolls.roll_speed)
	tracks.clear()
	lost.return_delay = 3.0


func _shut_bin() -> void:
	var bin := _bin(JAR)
	bin.shut = true
	var jar := _lay(JAR, LAWN)
	await wait_seconds(1.5)
	check("its bin is shut: it stays", not jar.is_rolling() and flat(jar.global_position - LAWN).length() < 0.05)
	bin.shut = false
	check("open again: it goes", await until(func() -> bool: return jar.is_rolling(), 1.0))
	bin.shut = true
	await wait_frames(2)
	check("shut on the way: it stops, loose", not jar.is_rolling() and not jar.freeze)
	bin.shut = false
	jar.free()


## The same way at the same time, from when the one that rolls sets off.
func _against_an_elf() -> void:
	var bin := _bin(BOWL)
	var fish := _lay(BOWL, LAWN)
	await until(func() -> bool: return fish.is_rolling(), 2.0)
	var elf := elves[0]
	elf.global_position = LAWN + Vector3(-0.8, 0, 0)
	elf._pick_up(ItemBin.make_item(BOWL, load(PACKAGE_SCENE), 0.0))
	var before := bin.stock()
	var way := flat(bin.global_position - LAWN).normalized()
	elf.touch_move = Vector2(way.x, way.z)
	var carried := 0
	var rolled := 0
	for i in 60 * 8:
		await physics_frame
		if carried == 0 and not elf.is_carrying():
			carried = i
			elf.touch_move = Vector2.ZERO
		if not is_instance_valid(fish):
			rolled = i
			break
	check("it's slower than an elf carrying one", carried > 0 and rolled > carried * 1.2 and bin.stock() == before + 2,
			"%d and %d frames" % [rolled, carried])
	elf.global_position = Vector3(-14, 0, 6)


func _taken_on_the_way() -> void:
	var rolls := boosts._roll_home
	var elf := elves[0]
	# How high its middle is, at least: the last is higher than LostPackages lets things lie.
	for height: float in [0.0, 0.5, 1.15]:
		var hopping := height > 0.0
		var label := "taken %.2f m up" % height if hopping else "taken as it rolls"
		var from := ACROSS
		if height > 1.0:
			# Over an elf standing in its way.
			from = LAWN + Vector3(0, 0, 1.0)
			elves[1].global_position = from.lerp(flat(_bin(BOWL).global_position), 0.2)
		var fish := _lay(BOWL, from if hopping else LAWN)
		await until(func() -> bool: return fish.is_rolling() and fish.global_position.y > height, 4.0)
		await wait_frames(0 if hopping else 20)
		check("%s: setup" % label, fish.is_rolling() and fish.loose_time() >= 0.0
				and (fish.lying_height() > 0.25) == hopping and fish.global_position.y < 1.5, str(fish.global_position))
		elves[1].global_position = Vector3(-13, 0, 6)
		# On its left, facing it.
		elf.global_position = flat(fish.global_position) + Vector3(-0.8, 0, 0)
		elf.rotation.y = -PI / 2.0
		await physics_frame
		elf.grab().press()
		var mesh := fish.get_node(^"Mesh") as Node3D
		check("%s: it's in the arms, and the roll is over" % label, elf.carried_packages() == [fish]
				and not fish.is_rolling() and fish.came_from == Package.From.GROUND)
		await wait_seconds(rolls.roll_after + 0.3)
		check("%s: and stays there, like any other" % label, elf.carried_packages() == [fish] and rolls.rolling() == 0
				and fish.freeze and mesh.transform.is_equal_approx(Transform3D.IDENTITY)
				and fish.transform.basis.is_equal_approx(Basis.IDENTITY))
		elf.global_position = LAWN
		elf.rotation.y = 0.0
		await after_grab()
		elf.grab().press()
		check("%s: set down it's loose" % label, not elf.is_carrying() and not fish.freeze and not fish.is_rolling()
				and fish.collision_layer == 2 and fish.collision_mask == 17 and fish.loose_time() < 0.1)
		await wait_seconds(rolls.roll_after - 0.2)
		check("%s: the time starts over" % label, not fish.is_rolling())
		await wait_seconds(0.4)
		check("%s: then it's off again" % label, fish.is_rolling())
		# Thrown.
		fish.launch(LAWN + Vector3.UP, Vector3(0, 2, 1))
		check("%s: thrown, it only flies" % label, fish.is_flying() and not fish.is_rolling()
				and fish.loose_time() < 0.0)
		fish.free()


## By hand: no pest goes for loose items today.
func _eaten() -> void:
	var rolls := boosts._roll_home
	var fish := _lay(BOWL, LAWN)
	await until(func() -> bool: return fish.is_rolling(), 2.0)
	await wait_frames(20)
	var eater := Node.new()
	level.add_child(eater)
	check("eaten: it stops", fish.start_eating(eater) and not fish.is_rolling())
	await wait_seconds(rolls.roll_after + 0.3)
	check("eaten: and stays", not fish.is_rolling() and fish.is_being_eaten())
	fish.stop_eating()
	await wait_seconds(rolls.roll_after - 0.1)
	check("let go: the time starts over", not fish.is_rolling())
	await wait_seconds(0.3)
	check("let go: then it's off", fish.is_rolling())
	fish.free()
	eater.free()


## An elf steps to where it's about to land.
func _someone_lands_first() -> void:
	var fish := _follow(_lay(BOWL, ACROSS), "over someone at its landing")
	await until(func() -> bool: return fish.is_rolling() and fish.lying_height() > 0.5, 4.0)
	var roll := boosts._roll_home._rolls[0]
	var land := roll.length - roll.gone
	elves[0].global_position = flat(fish.global_position) + flat(_bin(BOWL).global_position - fish.global_position).normalized() * land
	check("setup: that's outside the office", not zone.contains(elves[0].global_position), str(elves[0].global_position))
	await until(func() -> bool:
			_watch()
			return _all_gone(), 8.0)
	_check_ways(boosts._roll_home.roll_speed)
	tracks.clear()
	elves[0].global_position = Vector3(-14, 0, 6)


func _part_gone() -> void:
	var fish := _lay(BOWL, LAWN)
	await until(func() -> bool: return fish.is_rolling(), 2.0)
	RunState.win_part(&"wheels", &"pack")
	boosts.apply()
	await wait_frames(2)
	check("the part gone: so is the RollHome, and it lies loose", boosts._roll_home == null
			and boosts.find_children("*", "RollHome", true, false).is_empty() and not fish.is_rolling() and not fish.freeze)
	fish.free()
	_win()


func _day_over() -> void:
	var day := get_first_node_in_group(&"days") as Day
	day.start_now()
	disable_pests()
	var home := homes[1]
	var middle := home.to_global(Vector3(0, 0, -home.depth * 0.5))
	var lamp := _lay(LAMP, middle + flat(middle - _bin(LAMP).global_position).normalized() * 1.7)
	await until(func() -> bool: return lamp.lying_height() > 1.5, 4.0)
	var fish := _lay(BOWL, LAWN)
	await until(func() -> bool: return fish.is_rolling(), 2.0)
	if lamp.lying_height() < 1.0:
		lamp.free()
		lamp = _lay(LAMP, middle + flat(middle - _bin(LAMP).global_position).normalized() * 1.7)
		await until(func() -> bool: return lamp.lying_height() > 1.5, 4.0)
	check("setup: one rolls and one is over a home", fish.is_rolling() and lamp.is_rolling())
	day.end_day()
	await wait_frames(3)
	check("the day over: the one on the ground stops", not fish.is_rolling() and not fish.freeze)
	check("the one in the air goes on", lamp.is_rolling())
	var jar := _lay(JAR, LAWN + Vector3(3, 0, 0))
	await until(func() -> bool: return not lamp.is_rolling(), 3.0)
	await wait_seconds(1.3)
	check("and lands outside on the ground", not lamp.is_rolling() and lamp.global_position.y < 0.6
			and _solid_at(lamp.global_position) == null and not zone.contains(lamp.global_position), str(lamp.global_position))
	check("and nothing sets off any more", not fish.is_rolling() and not jar.is_rolling() and jar.loose_time() > 1.2)
	RunState.win_part(&"wheels", &"pack")
	boosts.apply()
	var rolls := _win()
	await wait_seconds(0.3)
	check("nor with the part won as it ended", rolls != null and rolls.rolling() == 0)


func _from_the_glade() -> void:
	var rolls := _win()
	rolls.roll_speed *= FASTER
	var glade := level.find_children("*", "FireflyGlade", true, false)[0] as FireflyGlade
	var bin := _bin(LAMP)
	var before := bin.stock()
	await wait_frames(2)
	for firefly in glade.fireflies():
		elves[1].global_position = flat(firefly.global_position) + Vector3(0, 0, 0.8)
		var had := get_nodes_in_group(&"packages")
		firefly.catch_by(elves[1])
		for node in get_nodes_in_group(&"packages"):
			if not had.has(node):
				_follow(node as Package, "a lamp of the glade")
	elves[1].global_position = Vector3(-13, 0, 6)
	check("setup: a lamp from each firefly", tracks.size() == glade.count and glade.count > 0, str(tracks.size()))
	await until(func() -> bool:
			_watch()
			return _all_gone(), 16.0)
	check("the glade's lamps: each counted once", bin.stock() - before == glade.count,
			"%d of %d" % [bin.stock() - before, glade.count])
	_check_ways(rolls.roll_speed)
	# The next board comes with some on their way: no errors.
	_lay(BOWL, LAWN)
	await until(func() -> bool: return rolls.rolling() > 0, 2.0)
	level.free()


func _bin(item: DeliveryItem) -> ItemBin:
	return (get_first_node_in_group(&"depositors") as DepositZone).bin_for(item)


## Something lying loose at [param at] (flat).
func _lay(item: DeliveryItem, at: Vector3) -> Package:
	var package := ItemBin.make_item(item, load(PACKAGE_SCENE) as PackedScene, 0.0)
	package.position = Vector3(at.x, Package.ITEM_SIZE.y * 0.5 + 0.02, at.z)
	level.add_child(package)
	var layer := package.collision_layer
	var mask := package.collision_mask
	package.release()
	package.collision_layer = layer
	package.collision_mask = mask
	return package


func _follow(package: Package, called: String) -> Package:
	tracks.append({package = package, name = called, item = package.item, from = Vector3.INF, last = Vector3.INF, off = 0.0, slowest = INF,
			fastest = 0.0, inside = "", high = 0.0, creek = false, near = INF})
	return package


## Notes how each one followed gets on, this frame.
func _watch() -> void:
	var rolling := tracks.filter(func(track: Dictionary) -> bool:
			return is_instance_valid(track.package) and (track.package as Package).is_rolling())
	for track: Dictionary in rolling:
		var package := track.package as Package
		var at := flat(package.global_position)
		if not track.from.is_finite():
			track.from = at
		else:
			var speed: float = at.distance_to(track.last) * FPS
			track.slowest = minf(track.slowest, speed)
			track.fastest = maxf(track.fastest, speed)
			var way: Vector3 = flat(_bin(track.item).global_position - track.from).normalized()
			track.off = maxf(track.off, absf((at - track.from).cross(way).y))
		track.last = at
		track.high = maxf(track.high, package.lying_height())
		var solid := _solid_at(package.global_position) if Engine.get_physics_frames() % 3 == 0 else null
		if solid:
			track.inside = str(solid)
		for creek: Creek in get_nodes_in_group(&"creeks"):
			track.creek = track.creek or creek.contains(at)
		for other: Dictionary in rolling:
			if other != track and other.item == track.item:
				track.near = minf(track.near, (other.package as Package).global_position.distance_to(package.global_position))


func _check_ways(speed: float) -> void:
	for track: Dictionary in tracks:
		check("%s: straight, at its speed, through nothing" % track.name, track.from.is_finite() and track.off < 0.02
				and absf(track.slowest - speed) < 0.02 and absf(track.fastest - speed) < 0.02 and track.inside == ""
				and track.near > 0.3, str(track))


func _all_gone() -> bool:
	return tracks.all(func(track: Dictionary) -> bool: return not is_instance_valid(track.package))


## Those still about.
func _left() -> Array:
	return tracks.filter(func(track: Dictionary) -> bool: return is_instance_valid(track.package))


func _solid_at(at: Vector3) -> Object:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = at
	query.collision_mask = SOLID
	var space := root.find_world_3d().direct_space_state
	for hit in space.intersect_point(query):
		# The unseen walls round the board are for walkers.
		if not (hit.collider as Node).get_parent().get_parent() is BoardEdge:
			return hit.collider
	return null
