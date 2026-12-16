class_name Package
extends RigidBody3D
## A thrown package.
##
## In flight it follows ThrowArc exactly (frozen, moved by script), so it
## lands where the landing marker said. When the arc hits something it
## switches to normal physics for a short tumble, then removes itself. A
## character it hits gets bonked, and the package bounces back off them. A
## customer waiting for a package catches it instead: the package is held
## (jointed to their ragdoll) and doesn't age while they hold it. A
## mushroom bird it hits gets knocked out of the air, and a thief it hits gets
## knocked over; the package bounces off either the same way. Bouncing off a
## BoardThief leaves it loose, not spent, to be picked up and delivered.
##
## A customer with catches_throws off doesn't catch it: it drops at their
## feet (no bonk) and lands loose there.
##
## Coming down into a parked Handcart's catch zone, it goes into the cart's
## nearest free slot (Handcart.catch); a full cart bounces it off.
##
## A package that lands loose can be picked back up by the cart (see
## Thrower) or an elf walking over it; one a customer or mailbox has taken
## is spent and never can. Every package is in group "packages".
##
## A package can be addressed to one GreyboxHome: its box takes that home's
## address colour, and only that home's customer takes it. Unaddressed
## (address null) packages keep the paper colour and go to anyone.
##
## A package can also carry a DeliveryItem. Unpacked (packed false), it's just
## the item's model, with no box. Packed, it's a paper box with a band in the
## item's colour and a small copy of the item on the lid; a big item's box is
## big_box_scale times as large (mesh and collision shape, never the node's
## scale). With no item it looks and acts as a plain package.

## Emitted once, where the package first hits something.
signal landed(position: Vector3, collider: Object)

## Physics layers the package hits: "world" (1), mailbox "targets" (4) and
## "characters" (5).
@export_flags_3d_physics var landing_mask := 1 | 8 | 16 | 256
## Seconds the package stays around after landing; 0 keeps it until picked up.
@export_range(0.0, 30.0, 0.1) var lifetime := 4.0
## Seconds spent shrinking away at the end of its lifetime.
@export_range(0.0, 2.0, 0.05) var shrink_time := 0.4
## Share of the flight speed kept for the tumble after landing.
@export_range(0.0, 1.0, 0.01) var bounce_keep := 0.35
## Speed the package bounces back off a character it hits, in m/s.
@export_range(0.0, 10.0, 0.1) var bonk_rebound := 2.0
## Upward speed of that bounce, in m/s.
@export_range(0.0, 10.0, 0.1) var bonk_pop := 3.0
## Visual spin while flying, in turns per second.
@export_range(0.0, 5.0, 0.1) var flight_spin := 1.2
## Removed if it never hits anything for this long.
@export_range(0.5, 20.0, 0.5) var max_flight_time := 6.0
## Seconds the package takes to fly back into the cart when picked up.
@export_range(0.05, 1.0, 0.05) var pickup_time := 0.2
## How many times larger a big item's box is than a small one.
@export_range(1.0, 3.0, 0.05) var big_box_scale := 1.6

## The home this package is for, or null for one any customer takes. Tints
## the box to the home's address colour (null restores the paper colour).
var address: GreyboxHome:
	set(value):
		address = value
		if is_node_ready():
			_apply_look()

## What's inside, or null for a plain package. Changes the look (see the
## class docs).
var item: DeliveryItem:
	set(value):
		item = value
		if is_node_ready():
			_apply_look()

## False while the item is still unpacked: just the item, no box. Only
## matters with an item.
var packed := true:
	set(value):
		packed = value
		if is_node_ready():
			_apply_look()

## How far behind the launch point the thrower stands, roughly, in m.
const THROWER_BACK := 0.5

var _origin := Vector3.ZERO
var _velocity := Vector3.ZERO
var _gravity := 9.8
var _flight_time := 0.0
var _flying := false
var _age_after_landing := 0.0
var _spin_axis := Vector3.RIGHT
## True while a customer is holding the package.
var _held := false
## True once a customer, a mailbox or the cart has taken it, or it knocked a
## thief over (and was refunded).
var _spent := false
## True if it knocked a character down (not one already down), a mushroom
## bird out of the air or a thief over.
var _knocked_down := false

@onready var _mesh: Node3D = $Mesh
@onready var _shape: CollisionShape3D = $Shape
@onready var _band: MeshInstance3D = $Mesh/Band
@onready var _lid: Node3D = $Mesh/Lid
@onready var _item_holder: Node3D = $Mesh/Item
## The scene's (shared) small box mesh and shape, and per-package big copies.
@onready var _box_mesh: Mesh = (_mesh as MeshInstance3D).mesh
@onready var _box_shape: Shape3D = _shape.shape
var _big_box_mesh: BoxMesh
var _big_box_shape: BoxShape3D
## The box dressing's transforms at the small size, scaled up for a big box.
var _dressing_transforms := {}


func _ready() -> void:
	add_to_group(&"packages")
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	for node: Node3D in [$Mesh/StringA, $Mesh/StringB, _band, _lid]:
		_dressing_transforms[node] = node.transform
	_apply_look()


## True for a packed box of a big item.
func is_big() -> bool:
	return item != null and item.big and packed


## True while it shows the box (not for an unpacked item).
func shows_box() -> bool:
	return (_mesh as MeshInstance3D).mesh != null


## The box's size (zero while unpacked).
func box_size() -> Vector3:
	var box := (_mesh as MeshInstance3D).mesh
	return box.get_aabb().size if box else Vector3.ZERO


## Starts the flight. Call right after adding the package to the tree.
func launch(origin: Vector3, velocity: Vector3) -> void:
	_origin = origin
	_velocity = velocity
	_gravity = ThrowArc.default_gravity()
	_flight_time = 0.0
	_flying = true
	_age_after_landing = 0.0
	_mesh.scale = Vector3.ONE
	global_position = origin
	_spin_axis = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()


func is_flying() -> bool:
	return _flying


func is_held() -> bool:
	return _held


## True once a customer, a mailbox or the cart has taken the package, or it
## knocked a thief over (and was refunded): it can no longer be picked up.
func is_spent() -> bool:
	return _spent


## True if the package knocked a standing character down (hitting one who
## was already down doesn't count), a mushroom bird out of the air or a
## thief over.
func knocked_someone_down() -> bool:
	return _knocked_down


## Seconds since the package landed loose, or -1 while it's flying or held.
func loose_time() -> float:
	if _flying or _held or _spent:
		return -1.0
	return _age_after_landing


## Taken back by the cart: flies into it, shrinking, and disappears.
func pick_up(cart: Node3D) -> void:
	_spent = true
	_flying = false
	# Held by the cart now: stops ageing away mid-flight.
	_held = true
	freeze = true
	collision_layer = 0
	collision_mask = 0
	var start := global_position
	var tween := create_tween().set_parallel()
	tween.tween_method(func(t: float) -> void:
		if is_instance_valid(cart):
			global_position = start.lerp(cart.global_position + Vector3.UP * 0.8, t),
		0.0, 1.0, pickup_time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_mesh, "scale", Vector3.ONE * 0.3, pickup_time)
	tween.chain().tween_callback(queue_free)


## Taken by a customer: becomes a free body (the customer joints it to
## themselves) that only collides with the world, and stops ageing.
func hold() -> void:
	_flying = false
	_held = true
	_spent = true
	_mesh.basis = Basis.IDENTITY
	freeze = false
	collision_layer = 0
	collision_mask = 1


## Carried by a customer on their feet: frozen and touching nothing (the
## customer moves it as part of their visual).
func carry() -> void:
	_flying = false
	_held = true
	_spent = true
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


## Vanishes wherever it is (its customer gave up): out of group "packages"
## at once, frozen and touching nothing, shrinks away over shrink_time and is
## freed. Whoever carries it should let go first.
func vanish() -> void:
	if is_in_group(&"packages"):
		remove_from_group(&"packages")
	_flying = false
	_held = true
	_spent = true
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	var tween := create_tween()
	tween.tween_property(_mesh, "scale", Vector3.ONE * 0.01, shrink_time)
	tween.tween_callback(queue_free)


## Shows the box or the item, sized and dressed for the item, then tints.
func _apply_look() -> void:
	var box := _mesh as MeshInstance3D
	var unpacked := item != null and not packed
	var big := is_big()
	if unpacked:
		box.mesh = null
	elif big:
		box.mesh = _big_mesh()
	else:
		box.mesh = _box_mesh
	_shape.shape = _big_shape() if big else _box_shape
	var scale_by := big_box_scale if big else 1.0
	for node: Node3D in _dressing_transforms:
		node.transform = (_dressing_transforms[node] as Transform3D).scaled(Vector3.ONE * scale_by)
	var plain := item == null
	$Mesh/StringA.visible = plain
	$Mesh/StringB.visible = plain
	_band.visible = not plain and not unpacked
	if _band.visible:
		var band_material := _band.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		band_material.albedo_color = item.color
		_band.material_override = band_material
	_set_model(_lid, item.model if not plain and not unpacked else null)
	_set_model(_item_holder, item.model if unpacked else null)
	_apply_address_tint()


## Puts one copy of [param model] under [param holder], or none for null.
## Keeps the copy that's there if it's already that model.
func _set_model(holder: Node3D, model: PackedScene) -> void:
	for child in holder.get_children():
		if model and child.scene_file_path == model.resource_path:
			return
		holder.remove_child(child)
		child.queue_free()
	if model:
		holder.add_child(model.instantiate())


func _big_mesh() -> BoxMesh:
	if _big_box_mesh == null:
		_big_box_mesh = _box_mesh.duplicate() as BoxMesh
		_big_box_mesh.size *= big_box_scale
	return _big_box_mesh


func _big_shape() -> BoxShape3D:
	if _big_box_shape == null:
		_big_box_shape = _box_shape.duplicate() as BoxShape3D
		_big_box_shape.size *= big_box_scale
	return _big_box_shape


## Box tint: a per-package copy of the box material in the address's colour,
## or none (the scene's shared paper material) when unaddressed.
func _apply_address_tint() -> void:
	var box := _mesh as MeshInstance3D
	if box == null:
		return
	if address == null or box.mesh == null:
		box.material_override = null
		return
	var tinted := box.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	tinted.albedo_color = address.address_color()
	box.material_override = tinted


## Let go by whoever held it: tumbles and ages away as if it had landed.
func release() -> void:
	_held = false
	_age_after_landing = 0.0
	freeze = false
	collision_layer = 2
	collision_mask = 1


func _physics_process(delta: float) -> void:
	if _flying:
		_fly(delta)
	elif not _held:
		_age(delta)


func _fly(delta: float) -> void:
	var from := global_position
	if _flight_time == 0.0:
		var thief := _thief_thrown_into(from)
		if thief:
			_bonk_board_thief(from, thief)
			return
	_flight_time += delta
	var to := ThrowArc.position_at(_origin, _velocity, _flight_time, _gravity)
	var query := ThrowArc.ray_query(landing_mask, [get_rid()])
	query.from = from
	query.to = to
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var hit_velocity := ThrowArc.velocity_at(_velocity, _flight_time, _gravity)
	# Only a package coming down goes into a handcart; on the way up it passes
	# through the catch zone.
	while not hit.is_empty() and hit.collider is Area3D and Handcart.from_collider(hit.collider) \
			and hit_velocity.y >= 0.0:
		var exclude := query.exclude
		exclude.append(hit.rid)
		query.exclude = exclude
		hit = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		if hit.collider is DeliveryZone:
			_catch(hit.position, hit.collider)
		elif hit.collider is Area3D and Handcart.from_collider(hit.collider):
			_into_handcart(hit.position, hit.collider, hit_velocity)
		elif MushroomBird.from_collider(hit.collider):
			_bonk_bird(hit.position, hit.collider)
		elif BoardThief.from_collider(hit.collider):
			_bonk_board_thief(hit.position, hit.collider)
		elif Thief.from_collider(hit.collider):
			_bonk_thief(hit.position, hit.collider)
		elif Character.from_collider(hit.collider):
			var character := Character.from_collider(hit.collider)
			if character.wants_package() and character.catches_throws:
				_get_caught(hit.position, hit.collider, character)
			elif character.wants_package():
				_drop_at(hit.position, hit.collider)
			else:
				_bonk(hit.position, hit.collider)
		else:
			_land(hit.position, hit.collider)
		return
	global_position = to
	_mesh.rotate(_spin_axis, TAU * flight_spin * delta)
	if _flight_time >= max_flight_time:
		queue_free()


func _land(point: Vector3, collider: Object) -> void:
	_flying = false
	# Hand the visual spin over to the body, so the collider matches what you see.
	var spun := _mesh.global_basis.orthonormalized()
	_mesh.basis = Basis.IDENTITY
	# Sit just above the hit point so the tumble doesn't start inside the ground.
	global_transform = Transform3D(spun, point + Vector3.UP * 0.25)
	freeze = false
	linear_velocity = ThrowArc.velocity_at(_velocity, _flight_time, _gravity) * bounce_keep
	linear_velocity.y = absf(linear_velocity.y) * 0.5
	angular_velocity = _spin_axis * TAU * flight_spin
	landed.emit(point, collider)


## Hit a character: bonk them and bounce back off.
func _bonk(point: Vector3, collider: Object) -> void:
	var character := Character.from_collider(collider)
	var hit_velocity := ThrowArc.velocity_at(_velocity, _flight_time, _gravity)
	_knocked_down = character.bonk(self, point, hit_velocity, collider)
	_bounce_off(point, collider, hit_velocity)


## Hit a waiting customer who doesn't catch throws: drops at their feet,
## no bonk, and reports the landing (on them).
func _drop_at(point: Vector3, collider: Object) -> void:
	var hit_velocity := ThrowArc.velocity_at(_velocity, _flight_time, _gravity)
	var flat := Vector3(hit_velocity.x, 0.0, hit_velocity.z).normalized()
	_flying = false
	var spun := _mesh.global_basis.orthonormalized()
	_mesh.basis = Basis.IDENTITY
	global_transform = Transform3D(spun, point - flat * 0.3)
	freeze = false
	linear_velocity = -flat * 0.5
	angular_velocity = _spin_axis * TAU * flight_spin
	_squash()
	landed.emit(point, collider)


## Hit a mushroom bird: knock it out of the air and bounce back off.
func _bonk_bird(point: Vector3, collider: Object) -> void:
	var bird := MushroomBird.from_collider(collider)
	var hit_velocity := ThrowArc.velocity_at(_velocity, _flight_time, _gravity)
	_knocked_down = bird.bonk(self, point, hit_velocity)
	_bounce_off(point, collider, hit_velocity)


## Hit a thief: knock it over and bounce back off.
func _bonk_thief(point: Vector3, collider: Object) -> void:
	var thief := Thief.from_collider(collider)
	var hit_velocity := ThrowArc.velocity_at(_velocity, _flight_time, _gravity)
	_knocked_down = thief.bonk(self, point, hit_velocity)
	# Knocking a thief over refunds this package (DeliveryTracker), so it
	# can't be picked up again as well.
	if _knocked_down:
		_spent = true
	_bounce_off(point, collider, hit_velocity)


## The board's thief this was thrown at from so close that it starts inside
## them (a ray from in there wouldn't hit), or null. Not one behind the
## thrower.
func _thief_thrown_into(from: Vector3) -> BoardThief:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = from
	query.collision_mask = landing_mask
	query.collide_with_areas = true
	for hit in get_world_3d().direct_space_state.intersect_point(query):
		var thief := BoardThief.from_collider(hit.collider)
		if thief == null:
			continue
		# From about where the thrower stands, half a metre back along the throw.
		var flat := Vector3(_velocity.x, 0.0, _velocity.z).normalized()
		var towards := thief.global_position - (from - flat * THROWER_BACK)
		if towards.dot(flat) >= 0.0:
			return thief
	return null


## Hit the board's thief: knock it over and bounce back off, still loose. The
## landing is reported on its BonkZone (see BoardThief.from_collider()).
func _bonk_board_thief(point: Vector3, collider: Object) -> void:
	var thief := BoardThief.from_collider(collider)
	var hit_velocity := ThrowArc.velocity_at(_velocity, _flight_time, _gravity)
	_knocked_down = thief.knock_down(hit_velocity, true)
	_bounce_off(point, collider, hit_velocity)


## Bounces back off whatever it hit at [param point] (flying at
## [param hit_velocity]) and reports the landing.
func _bounce_off(point: Vector3, collider: Object, hit_velocity: Vector3) -> void:
	var flat := Vector3(hit_velocity.x, 0.0, hit_velocity.z).normalized()
	_flying = false
	var spun := _mesh.global_basis.orthonormalized()
	_mesh.basis = Basis.IDENTITY
	# Start just outside the character so the bounce doesn't begin inside them.
	global_transform = Transform3D(spun, point - flat * 0.3)
	freeze = false
	linear_velocity = -flat * bonk_rebound + Vector3.UP * bonk_pop
	angular_velocity = _spin_axis * TAU * flight_spin * 2.0
	_squash()
	landed.emit(point, collider)


## Hit a customer waiting for a package: they catch it and fly off holding it.
func _get_caught(point: Vector3, collider: Object, character: Character) -> void:
	var hit_velocity := ThrowArc.velocity_at(_velocity, _flight_time, _gravity)
	hold()
	character.catch(self, point, hit_velocity)
	_squash()
	landed.emit(point, collider)


## A quick squash and stretch, like the box crumpling on impact.
func _squash() -> void:
	_mesh.scale = Vector3(1.5, 0.55, 1.5)
	var tween := create_tween()
	tween.tween_property(_mesh, "scale", Vector3.ONE, 0.2) 			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Came down into a handcart's catch zone: goes into its free slot nearest
## [param point] and stops flying, or bounces off as off a wall if it's full.
## A package that goes in reports no landing (it didn't land anywhere a
## delivery is graded), and its pending landing listeners are dropped so they
## don't fire on a later throw with this one's target.
func _into_handcart(point: Vector3, zone: Object, hit_velocity: Vector3) -> void:
	var cart := Handcart.from_collider(zone)
	if not cart.catch(self, point):
		_bounce_off(point, zone, hit_velocity)
		return
	_flying = false
	_mesh.basis = Basis.IDENTITY
	_mesh.scale = Vector3.ONE
	for connection: Dictionary in landed.get_connections():
		landed.disconnect(connection.callable)


## Caught by a mailbox: shrink into it and disappear.
func _catch(point: Vector3, zone: DeliveryZone) -> void:
	_flying = false
	_spent = true
	global_position = point
	landed.emit(point, zone)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "global_position", zone.global_position, 0.15)
	tween.tween_property(_mesh, "scale", Vector3.ONE * 0.01, 0.15)
	tween.chain().tween_callback(queue_free)


func _age(delta: float) -> void:
	_age_after_landing += delta
	if lifetime <= 0.0:
		return
	var left := lifetime - _age_after_landing
	if left <= 0.0:
		queue_free()
	elif left < shrink_time:
		_mesh.scale = Vector3.ONE * (left / shrink_time)
