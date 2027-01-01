class_name PartCrate
extends Node3D
## A crate by the copter with one PartVersion set out in it, that wants some boxes of one item.
##
## setup() it before it's in the tree. It then comes down under a balloon by itself and lands
## with a bump. From then on it's solid, and open (is_open()) until it's full or leaving. Its
## origin is on the ground at its middle, and its front is +Z.
##
## A box goes in by take(), from an elf's hand, or by itself: each physics frame it takes
## every loose sealed one it needs lying within take_range, the nearest first. A fragile one
## thrown there goes in instead of breaking (catch_thrown(), which Package asks). A box that's
## in is only counted: its Package is gone, and all that's remembered is what spill() needs to
## make it again. Each makes the crate hop and rattle, harder the fuller it is.
##
## It never takes itself away. When it's full it says so (filled), and whoever runs the
## crates calls burst(). The one nobody filled is told to spill() and then float_off().
##
## While it comes down, players and loose packages under it are slid out, the shortest way
## that's open and leads anywhere (_way_out()). The nearer the ground it is the less far in
## they can be, so all are out just as it lands.
##
## In group "part_crates". Must never refer to Elf (see DayBell).

## A box went in (count_in() has gone up).
signal box_in(crate: PartCrate)
## The last box it wanted went in. Comes once, after that box's box_in.
signal filled(crate: PartCrate)
## Somebody tried to put in only boxes it doesn't need.
signal refused(crate: PartCrate)

const GROUP := &"part_crates"
## How wide and deep it is, in m. Its Body has the same size.
const TRAY := Vector2(1.65, 1.25)
const TRAY_TOP := 0.55
const WORLD_LAYER := 1
## What nothing can be pushed or dropped into: the world and the fences (a pond too).
const SOLID_LAYERS := WORLD_LAYER | 1 << 7
## Height over the ground and thickness (m) of the slab checked for solid things.
const CHECK_HEIGHT := 0.27
const CHECK_THICKNESS := 0.3
## Someone pushed out ends up this far clear of it (m).
const CLEARANCE := 0.02
## Looking for a way out, someone may be this much closer to a wall than their room (m): they
## can lean on it.
const LEANING := 0.06
## Something whose middle is higher than this over the ground isn't under it (m).
const UNDER_HEIGHT := 1.2
## Once it's down, someone this far inside it (m) is put outside. Less is only leaning on it.
const STUCK_DEPTH := 0.1
## The search for a way out of somewhere: steps this long (m), and this far from the crate
## (m) is out.
const WAY_STEP := 0.25
const WAY_FAR := 4.0
## The search for open ground to spill on: rings this far apart (m), and spots on each.
const RING_STEP := 0.15
const SPOTS_PER_RING := 24
const PACKAGE_SCENE := "res://entities/package/package.tscn"

## How near (flat, in m, from its middle) a loose box must be to go in by itself.
@export_range(0.0, 5.0, 0.05) var take_range := 1.4

@export_group("Coming down")
## How high it starts (m), and how long it takes to land (s).
@export_range(0.0, 30.0, 0.5) var drop_height := 9.0
@export_range(0.05, 10.0, 0.05) var drop_time := 2.4
## How far it swings under its balloon, in degrees, and swings there and back in a second.
@export_range(0.0, 30.0, 0.5) var swing := 4.0
@export_range(0.0, 5.0, 0.05) var swings_per_second := 0.6
## How much it squashes as it lands (share of its height), and for how long (s).
@export_range(0.0, 0.8, 0.01) var land_squash := 0.3
@export_range(0.05, 2.0, 0.01) var land_time := 0.45
## The dust it knocks up: how big the puffs are (m), how long they stay (s), and their colour.
@export_range(0.0, 2.0, 0.01) var dust_size := 0.4
@export_range(0.05, 3.0, 0.05) var dust_time := 0.55
@export var dust_color := Color(0.93, 0.89, 0.76)
## How fast it slides anyone out from under it, in m/s.
@export_range(0.1, 10.0, 0.1) var push_speed := 2.0
## The room a player needs round their middle (m): a little more than an elf's own radius.
@export_range(0.05, 1.0, 0.01) var player_room := 0.34

@export_group("Boxes")
## Seconds a box takes to hop in, and how high it hops (m).
@export_range(0.01, 2.0, 0.01) var box_hop_time := 0.28
@export_range(0.0, 3.0, 0.05) var box_hop_height := 0.9
## How high the crate hops (m) and how far it shakes (degrees) with its first box, and with
## the last one. For how long (s).
@export var rattle_hop := Vector2(0.08, 0.26)
@export var rattle_shake := Vector2(3.0, 9.0)
@export_range(0.05, 2.0, 0.01) var rattle_time := 0.45

@export_group("Leaving")
## Bursting: how long the bits fly (s), how far they get and how high (m).
@export_range(0.05, 5.0, 0.05) var burst_time := 0.9
@export_range(0.0, 10.0, 0.1) var burst_reach := 2.2
@export_range(0.0, 10.0, 0.1) var burst_height := 1.6
## Spilling: how far from anything else lying there a box lands, how far from its front it
## looks for room (m), and how long and high each box hops out (s and m).
@export_range(0.0, 3.0, 0.05) var spill_spacing := 1.0
@export_range(0.5, 10.0, 0.1) var spill_reach := 4.0
@export_range(0.0, 2.0, 0.01) var spill_time := 0.35
@export_range(0.0, 3.0, 0.05) var spill_height := 0.9
## Seconds a new balloon takes to swell, then to carry it up out of sight, and how high that
## is (m).
@export_range(0.01, 3.0, 0.05) var swell_time := 0.35
@export_range(0.05, 10.0, 0.05) var rise_time := 1.5
@export_range(1.0, 30.0, 0.5) var rise_height := 12.0

## What it holds, the item it wants and how many boxes of it. Set by setup().
var version: PartVersion
var item: DeliveryItem
var count := 0

## GONE is off the ground or in bits: nothing's in its way, and it only has to be freed.
enum State {COMING, STANDING, GONE}

## What's remembered of a box that's in.
class Box:
	var fragile := false
	var lifetime := 0.0

var _state := State.COMING
var _landed := false
## Told to spill or float off: it takes nothing more.
var _leaving := false
var _boxes: Array[Box] = []
## Seconds since it set off down.
var _age := 0.0
var _part: Node3D
## Whether being put out on each side of it leads anywhere, once worked out.
var _leads_out: Dictionary[Vector3, bool] = {}
var _shaking: Tween
## Plays a box's sound as it lands in it.
var _landing: Tween
var _balloon_going: Tween

@onready var _body: StaticBody3D = $Body
## Comes down, swings and rises. The Shaker in it hops, shakes and squashes.
@onready var _model: Node3D = $Model
@onready var _shaker: Node3D = $Model/Shaker
@onready var _tray: Node3D = $Model/Shaker/Tray
@onready var _balloon: Node3D = $Model/Balloon
@onready var _ropes: Node3D = $Model/Balloon/Ropes
@onready var _balloon_at := _balloon.position


## What it holds and what it wants. Call it before it's in the tree.
func setup(new_version: PartVersion, new_item: DeliveryItem, new_count: int) -> void:
	version = new_version
	item = new_item
	count = new_count


func _ready() -> void:
	add_to_group(GROUP)
	# After the elves have moved, and set down or let go of what they carry.
	process_physics_priority = 60
	if version and version.model:
		_part = version.model.instantiate() as Node3D
		_part.transform = version.crate_pose
		_shaker.add_child(_part)
	_come_down()


## Whether it takes boxes: it has landed, isn't full and isn't leaving.
func is_open() -> bool:
	return _state == State.STANDING and not _leaving and count_in() < count


func has_landed() -> bool:
	return _landed


## How many boxes are in it.
func count_in() -> int:
	return _boxes.size()


## The part set out in it, or null once it's gone. Reparent it to keep it.
func part_model() -> Node3D:
	return _part if is_instance_valid(_part) else null


## Whether [param package] can go in now. It may still be in somebody's arms.
func needs(package: Package) -> bool:
	return is_open() and item != null and is_instance_valid(package) and not package.is_queued_for_deletion() \
			and package.is_sealed() and not package.is_spent() and not package.is_broken() \
			and DeliveryRules.same_item(package.item, item)


## Counts [param package] and takes it away: it hops in, out of group "packages" already.
## Whoever held it has let go. Nothing happens if it doesn't need it.
func take(package: Package) -> void:
	if not needs(package):
		return
	var box := Box.new()
	box.fragile = package.fragile
	box.lifetime = package.lifetime
	_boxes.append(box)
	var full := count_in() >= count
	_hop_in(package)
	_rattle(float(count_in()) / count, box_hop_time * 0.8)
	if not full:
		# As it lands. The last one's sound is the burst.
		if _landing:
			_landing.kill()
		_landing = create_tween()
		_landing.tween_callback(Sfx.play.bind(&"crate_box_in")).set_delay(box_hop_time * 0.8)
	box_in.emit(self)
	if full:
		filled.emit(self)


## [param package] was thrown and has just come down at [param point] (world). Takes it if
## that's within take_range and it needs it. Returns whether it did.
func catch_thrown(package: Package, point: Vector3) -> bool:
	if _flat(point - global_position).length() > take_range or not needs(package):
		return false
	take(package)
	return true


## Somebody tried to put in only boxes it doesn't need.
func refuse() -> void:
	refused.emit(self)


## Flies apart into planks and straw, and is gone. So is the part, unless somebody has
## reparented it.
func burst() -> void:
	if _state == State.GONE:
		return
	_state = State.GONE
	_stop_moving()
	_body.collision_layer = 0
	_tray.visible = false
	_balloon.visible = false
	Sfx.play(&"crate_burst")
	_fly_apart()
	create_tween().tween_callback(queue_free).set_delay(burst_time)


## Puts every box that went in back on open ground beside it, as it was, and takes nothing
## more. Returns them.
func spill() -> Array[Package]:
	var spilled: Array[Package] = []
	if _state == State.GONE:
		return spilled
	_leaving = true
	var boxes := _boxes
	_boxes = []
	for box in boxes:
		var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
		package.lifetime = box.lifetime
		package.item = item
		package.packed = true
		# Last: sealing one tapes it if the week is a fragile one.
		package.fragile = box.fragile
		package.hop_time = spill_time
		package.hop_height = spill_height
		var size := package.body_size()
		# Looked for before it's in the tree, or it would be in its own way.
		var spot := _spill_spot(size)
		get_parent().add_child(package)
		package.global_transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * (size.y * 0.5 + 0.02))
		# Loose, with its own collisions.
		var layer := package.collision_layer
		var mask := package.collision_mask
		package.release()
		package.collision_layer = layer
		package.collision_mask = mask
		package.hop_from(global_position + Vector3.UP * 0.5)
		spilled.append(package)
	if not spilled.is_empty():
		_rattle(1.0)
		Sfx.play(&"item_moved")
	return spilled


## Rises out of sight under a balloon, with the part, and is gone. Boxes still in it go too:
## spill() them first.
func float_off() -> void:
	if _state == State.GONE:
		return
	var has_balloon := _state == State.COMING
	_state = State.GONE
	_leaving = true
	_body.collision_layer = 0
	if _balloon_going:
		_balloon_going.kill()
	_balloon.visible = true
	_balloon.position = _balloon_at
	_ropes.scale = Vector3.ONE
	_balloon_going = create_tween()
	if not has_balloon:
		_balloon.scale = Vector3.ONE * 0.01
		_balloon_going.tween_property(_balloon, "scale", Vector3.ONE, swell_time) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_balloon_going.tween_property(_model, "position:y", _model.position.y + rise_height, rise_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_balloon_going.parallel().tween_property(_model, "rotation:z", deg_to_rad(swing), rise_time)
	_balloon_going.tween_callback(queue_free)


## Whether [param point] (world) is over its footprint grown by [param room] (m), while it
## stands there or is about to.
func covers(point: Vector3, room := 0.0) -> bool:
	if _state == State.GONE:
		return false
	var local := to_local(point)
	return absf(local.x) < TRAY.x * 0.5 + room and absf(local.z) < TRAY.y * 0.5 + room


func _process(delta: float) -> void:
	if _state == State.COMING:
		_age += delta
		_come_down()


func _physics_process(_delta: float) -> void:
	match _state:
		State.COMING:
			var left := drop_time - _age
			_push_out(maxf(left, 0.0) * push_speed)
			if left <= 0.0:
				_land()
		State.STANDING:
			_free_stuck()
			if is_open():
				_take_near()


func _come_down() -> void:
	var left := maxf(1.0 - _age / drop_time, 0.0)
	_model.position.y = drop_height * left
	# Straight again by the time it's down.
	_model.rotation.z = deg_to_rad(swing) * sin(_age * TAU * swings_per_second) * sqrt(left)


func _land() -> void:
	_state = State.STANDING
	_landed = true
	_model.position = Vector3.ZERO
	_model.rotation = Vector3.ZERO
	_body.collision_layer = WORLD_LAYER
	Sfx.play(&"copter_bounce")
	HitPuff.spawn(get_parent(), global_position, Vector3.FORWARD, TRAY.x * 0.55, dust_size, dust_time, dust_color)
	_shake_by(func(share: float) -> void:
		var tall := 1.0 - land_squash * cos(share * PI * 2.5) * (1.0 - share)
		var wide := 1.0 / sqrt(tall)
		_shaker.scale = Vector3(wide, tall, wide), land_time)
	# Its balloon goes on up without it, the ropes hanging together.
	_balloon_going = create_tween()
	_balloon_going.tween_property(_balloon, "position:y", _balloon_at.y + rise_height, rise_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_balloon_going.parallel().tween_property(_ropes, "scale", Vector3(0.12, 1.0, 0.12), 0.25)
	_balloon_going.tween_callback(_balloon.hide)


## Takes the loose boxes it needs lying near it, the nearest first.
func _take_near() -> void:
	var near: Array[Package] = []
	for package in _loose_packages():
		if needs(package) and _away(package) <= take_range:
			near.append(package)
	near.sort_custom(func(a: Package, b: Package) -> bool: return _away(a) < _away(b))
	for package in near:
		# Once it's full none is needed. Whoever hears of a box may also have changed things.
		take(package)


## Every package lying loose: not in anybody's arms, flying, claimed or being eaten.
func _loose_packages() -> Array[Package]:
	var loose: Array[Package] = []
	for node in get_tree().get_nodes_in_group(&"packages"):
		var package := node as Package
		if package and not package.is_queued_for_deletion() and package.loose_time() >= 0.0 \
				and not package.in_arms and not package.is_being_eaten():
			loose.append(package)
	return loose


func _away(package: Package) -> float:
	return _flat(package.global_position - global_position).length()


## [param package] arcs into the tray, shrinking away, and is freed.
func _hop_in(package: Package) -> void:
	package.shrink_time = box_hop_time
	package.vanish()
	var from := package.global_position
	var to := global_position + Vector3.UP * 0.4
	var hop := func(share: float) -> void:
		package.global_position = from.lerp(to, share) + Vector3.UP * box_hop_height * sin(share * PI)
	package.create_tween().tween_method(hop, 0.0, 1.0, box_hop_time)


## Hops and shakes after [param delay] s, [param hard] being 0 to 1.
func _rattle(hard: float, delay := 0.0) -> void:
	var high := lerpf(rattle_hop.x, rattle_hop.y, hard)
	var far := deg_to_rad(lerpf(rattle_shake.x, rattle_shake.y, hard))
	_shake_by(func(share: float) -> void:
		var calm := 1.0 - share
		_shaker.position.y = high * absf(sin(share * TAU)) * calm
		_shaker.rotation.z = far * sin(share * TAU * 3.0) * calm
		_shaker.rotation.x = far * 0.5 * sin(share * TAU * 2.0) * calm, rattle_time, delay)


## Moves the Shaker by [param move] (0 to 1) over [param time] s, after [param delay] s, instead
## of what it was doing.
func _shake_by(move: Callable, time: float, delay := 0.0) -> void:
	if _shaking:
		_shaking.kill()
	_shaker.transform = Transform3D.IDENTITY
	_shaking = create_tween()
	if delay > 0.0:
		_shaking.tween_interval(delay)
	_shaking.tween_method(move, 0.0, 1.0, time)


func _stop_moving() -> void:
	for tween: Tween in [_shaking, _landing, _balloon_going]:
		if tween:
			tween.kill()


## A copy of each of the tray's planks, posts and lumps of straw flies out from where it was,
## bounces and shrinks away. Not its nails, too small to see, nor its floor, which would hide
## the part. Nothing about it is random, so no other roll moves.
func _fly_apart() -> void:
	# Not a ToyModel, which would join the bits into one mesh: each moves by itself.
	var bits := Node3D.new()
	bits.name = "CrateBits"
	get_parent().add_child(bits)
	bits.global_transform = _tray.global_transform.orthonormalized()
	var from: Array[Transform3D] = []
	var ways: Array[Vector3] = []
	for part in _tray.get_children():
		if part is not ToyPart or part.name.begins_with("Nail") or part.name == &"Floor":
			continue
		var bit := part.duplicate() as ToyPart
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bits.add_child(bit)
		var i := from.size()
		from.append(bit.transform)
		# Outwards from the middle, each a bit off to one side, some farther and higher.
		var out := _flat(bit.position)
		if out.length() < 0.05:
			out = Vector3.BACK
		out = out.normalized().rotated(Vector3.UP, RoughWood.crooked(i, 1) * 0.5)
		ways.append(out * burst_reach * (0.8 + 0.35 * RoughWood.crooked(i, 2))
				+ Vector3.UP * burst_height * (0.85 + 0.35 * RoughWood.crooked(i, 3)))
	var fly := func(share: float) -> void:
		for i in ways.size():
			var bit := bits.get_child(i) as Node3D
			var out := _flat(ways[i])
			# Up and down in the first 0.7 of it, then one small bounce.
			var high := ways[i].y * sin(share / 0.7 * PI) if share < 0.7 \
					else ways[i].y * 0.18 * sin((share - 0.7) / 0.3 * PI)
			var spot := from[i].origin * Vector3(1, 1.0 - minf(share / 0.7, 1.0) * 0.8, 1)
			bit.position = spot + out * (1.0 - (1.0 - share) * (1.0 - share)) + Vector3.UP * high
			var small := 1.0 - smoothstep(0.65, 1.0, share)
			bit.basis = Basis(out.cross(Vector3.UP).normalized(), -TAU * share * 1.2) * from[i].basis \
					* Basis.from_scale(Vector3.ONE * maxf(small, 0.01))
	fly.call(0.0)
	var tween := bits.create_tween()
	tween.tween_method(fly, 0.0, 1.0, burst_time)
	tween.tween_callback(bits.queue_free)


## Slides every player and loose package under it out so that none is deeper in than
## [param deepest] (m).
func _push_out(deepest: float) -> void:
	for node in get_tree().get_nodes_in_group(&"players"):
		if node is Node3D:
			_slide_out(node as Node3D, player_room, deepest)
	for package in _loose_packages():
		var size := package.body_size()
		if _slide_out(package, Vector2(size.x, size.z).length() * 0.5, deepest):
			package.sleeping = false


## Puts a player who is well inside it, now that it's solid, outside.
func _free_stuck() -> void:
	for node in get_tree().get_nodes_in_group(&"players"):
		var player := node as Node3D
		if player and covers(player.global_position, player_room - STUCK_DEPTH):
			_slide_out(player, player_room, 0.0)


## Slides [param who], who needs [param room] round them (m), towards the nearest way out until
## there's no more than [param deepest] left to go. Returns whether it moved them.
func _slide_out(who: Node3D, room: float, deepest: float) -> bool:
	if not covers(who.global_position, room) or who.global_position.y - global_position.y > UNDER_HEIGHT:
		return false
	var way := _way_out(who.global_position, room)
	var move := _depth(who.global_position, room, way) - deepest
	if move <= 0.0:
		return false
	who.global_position += global_basis.orthonormalized() * way * move
	return true


## How far [param at] is from being clear of it with [param room] round it, going
## [param way] (one of its own sides).
func _depth(at: Vector3, room: float, way: Vector3) -> float:
	return absf(way.x) * TRAY.x * 0.5 + absf(way.z) * TRAY.y * 0.5 + room + CLEARANCE - to_local(at).dot(way)


## The side (its own axes) to leave it by from [param at]: the nearest with room there and a
## way on from it, or the front.
func _way_out(at: Vector3, room: float) -> Vector3:
	var ways: Array[Vector3] = [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD]
	ways.sort_custom(func(a: Vector3, b: Vector3) -> bool: return _depth(at, room, a) < _depth(at, room, b))
	for way in ways:
		var spot := at + global_basis.orthonormalized() * way * _depth(at, room, way)
		if _is_open(spot, room - LEANING) and _sees(at, spot) and _goes_on(way, spot):
			return way
	return Vector3.BACK


## Whether a player put at [param spot], on its side [param way], can walk on from there: to
## its front, or far away.
func _goes_on(way: Vector3, spot: Vector3) -> bool:
	if not _leads_out.has(way):
		_leads_out[way] = _can_leave(spot)
	return _leads_out[way]


func _can_leave(from: Vector3) -> bool:
	var seen: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	var next: Array[Vector2i] = [Vector2i.ZERO]
	while not next.is_empty():
		var cell: Vector2i = next.pop_front()
		var spot := from + Vector3(cell.x, 0, cell.y) * WAY_STEP
		if to_local(spot).z >= TRAY.y * 0.5 + player_room or _flat(spot - global_position).length() >= WAY_FAR:
			return true
		for step: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]:
			var beside := cell + step
			if seen.has(beside):
				continue
			seen[beside] = true
			var there := from + Vector3(beside.x, 0, beside.y) * WAY_STEP
			if not covers(there, player_room - LEANING) and _is_open(there, player_room - LEANING):
				next.append(beside)
	return false


## Whether there's nothing solid within [param room] of [param spot] (on the ground), nor
## another crate standing or coming down there. This crate doesn't count.
func _is_open(spot: Vector3, room: float) -> bool:
	for node in get_tree().get_nodes_in_group(GROUP):
		var other := node as PartCrate
		if other and other != self and other.covers(spot, room):
			return false
	var slab := CylinderShape3D.new()
	slab.radius = room
	slab.height = CHECK_THICKNESS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = slab
	query.transform.origin = _at_check_height(spot)
	query.collision_mask = SOLID_LAYERS
	query.exclude = [_body.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Whether nothing solid but this crate is between [param from] and [param to].
func _sees(from: Vector3, to: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			_at_check_height(from), _at_check_height(to), SOLID_LAYERS, [_body.get_rid()])).is_empty()


func _at_check_height(spot: Vector3) -> Vector3:
	return Vector3(spot.x, global_position.y + CHECK_HEIGHT, spot.z)


## Open ground for a box of [param size] (m), as near its front as there is, closer to the
## others if it has to be. With none at all it stays in the tray, and drops once that's off.
func _spill_spot(size: Vector3) -> Vector3:
	var room := Vector2(size.x, size.z).length() * 0.5
	var front := to_global(Vector3.BACK * (TRAY.y * 0.5 + room + CLEARANCE))
	for apart: float in [spill_spacing, spill_spacing * 0.5, 0.0]:
		for ring in roundi(spill_reach / RING_STEP) + 1:
			for i in SPOTS_PER_RING if ring > 0 else 1:
				var spot := front + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / SPOTS_PER_RING) * ring * RING_STEP
				if _can_spill_at(spot, room, apart):
					return spot
	return global_position + Vector3.UP * TRAY_TOP


func _can_spill_at(spot: Vector3, room: float, apart: float) -> bool:
	if covers(spot, room) or not _is_open(spot, room) or not _sees(global_position, spot):
		return false
	for package in _loose_packages():
		if _flat(package.global_position - spot).length() < apart:
			return false
	for creek in get_tree().get_nodes_in_group(&"creeks"):
		if creek.call(&"contains", spot):
			return false
	return true


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
