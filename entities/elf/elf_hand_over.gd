class_name ElfHandOver
extends Node
## The elf's holds: carrying a package, Grab in reach of a waiting
## customer the package is for arms a hold; held for hand_over_time it hands
## the package over (Character.catch), with a ProgressRing filling over the
## customer, who greets the elf meanwhile. In reach of such a customer's
## mailbox instead (and no customer in reach), the hold is shorter
## (mailbox_hold_time) and posts the package. Letting go, walking out of
## range or switching between customer and mailbox cancels it. Only customers
## and mailboxes the elf faces (Elf.faces) count, so turning away cancels it too.
##
## A child of the Elf (node "HandOver"). The tuning (hand_over_range,
## hand_over_time, mailbox_range, mailbox_hold_time) stays on the Elf and is
## read from it, and so do the package_handed_over and package_mailed signals,
## which this emits through the elf. Each physics frame the elf calls
## find_target(), then (on a press) arm(), then update().

## The waiting customer in hand-over range this frame, or null.
var _customer: Character
## True when the hold in reach is at _customer's mailbox, not them.
var _at_mailbox := false
## Whether the hold in progress started at a mailbox; switching cancels it.
var _armed_at_mailbox := false
## Seconds the current hold has lasted.
var _held := 0.0
## True while a hold that started with a press in hand-over range goes on.
var _armed := false
var _ring: ProgressRing
## The customer greeting this elf during its hold, or null.
var _greeted: Character


func _ready() -> void:
	_ring = ProgressRing.new()
	_ring.name = "HandOverRing"
	add_child(_ring)


func _exit_tree() -> void:
	_stop_greeting()


## True when Grab now would arm a hold (a customer or mailbox the carried
## package is for is in reach).
func has_target() -> bool:
	return _customer != null


## Where Grab would start a hold now: the customer the carried package is for,
## or their mailbox. Null with neither in reach.
func holds_at() -> Node3D:
	if _customer == null or not _at_mailbox:
		return _customer
	var home := Home.of_customer(_customer)
	return home.get_mailbox() if home else null


## Arms a hold at this frame's target (a press in reach; see has_target).
func arm() -> void:
	_armed = true
	_armed_at_mailbox = is_at_mailbox()
	_held = 0.0


## Cancels any hold in progress: the ring empties and the customer stops greeting.
func cancel() -> void:
	_armed = false
	_held = 0.0
	_ring.set_progress(0.0)
	_stop_greeting()


## How far through the current hand-over or mailbox hold (0 to 1), 0 when
## not holding.
func progress() -> float:
	var needed := _hold_time()
	return clampf(_held / needed, 0.0, 1.0) if needed > 0.0 else 0.0


## True when the hold in reach is at a mailbox (see Elf.mailbox_hold_time).
func is_at_mailbox() -> bool:
	return _at_mailbox and _customer != null


## The customer of the hand-over (or mailbox) hold in progress, or null when
## not holding.
func target() -> Character:
	var elf := _elf()
	if _armed and elf.grab_held() and elf.is_carrying() and is_instance_valid(_customer):
		return _customer
	return null


## The hand-over progress ring (top_level, hidden when not holding).
func ring() -> ProgressRing:
	return _ring


## Picks what a hold would be for: a waiting customer in reach, else a
## waiting customer's mailbox in reach, else nothing.
func find_target() -> void:
	var elf := _elf()
	_customer = null
	_at_mailbox = false
	if not elf.is_carrying() or not elf.carried_package().is_sealed():
		return
	_customer = customer_in_reach()
	if _customer:
		return
	_customer = mailbox_customer_in_reach()
	_at_mailbox = _customer != null


## Times a hold at the customer (or their mailbox) in reach; hands over when
## it lasts hand_over_time (posts it after mailbox_hold_time). Letting go, or
## leaving range, cancels it.
func update(delta: float) -> void:
	var elf := _elf()
	if not (_armed and elf.grab_held() and _customer and elf.is_carrying()
			and is_at_mailbox() == _armed_at_mailbox):
		cancel()
		return
	_held += delta
	if _held >= _hold_time():
		var customer := _customer
		var mailbox := is_at_mailbox()
		cancel()
		if mailbox:
			_post(customer)
		else:
			_hand_over(customer)
		return
	if is_at_mailbox():
		var home := Home.of_customer(_customer)
		var mailbox := home.get_mailbox() if home else null
		if mailbox == null:
			# The mailbox is gone (no home, or a home without one): no post.
			cancel()
			return
		_ring.set_progress(progress(), mailbox)
		_stop_greeting()
		return
	_ring.set_progress(progress(), _customer)
	if _greeted != _customer:
		_stop_greeting()
		_greeted = _customer
	_greeted.greet(elf.global_position)


## The nearest waiting customer within hand_over_range (flat), in front, that
## the carried package is for, or null. With [param wrong], the nearest it isn't
## for instead.
func customer_in_reach(wrong: bool = false) -> Character:
	var elf := _elf()
	var best: Character = null
	var best_distance := elf.hand_over_range
	var package := elf.carried_package()
	for node in get_tree().get_nodes_in_group(&"characters"):
		var character := node as Character
		if character == null or not character.wants_package() or not _is_standing(character):
			continue
		var distance := _flat(character.global_position - elf.global_position).length()
		if distance > best_distance or not elf.faces(character.global_position):
			continue
		if DeliveryRules.goes_to(package, Home.of_customer(character), character) == wrong:
			continue
		best = character
		best_distance = distance
	return best


## The waiting customer whose mailbox is nearest, within mailbox_range
## (flat, elf to post) and in front, that the carried package is for, or null. With
## [param wrong], the nearest it isn't for instead.
func mailbox_customer_in_reach(wrong: bool = false) -> Character:
	var elf := _elf()
	var best: Character = null
	var best_distance := elf.mailbox_range
	var package := elf.carried_package()
	if package and package.is_big():
		# A big box doesn't fit any mailbox: no hold, and no "Not mine!" there.
		return null
	for node in get_tree().get_nodes_in_group(&"characters"):
		var character := node as Character
		if character == null or not character.wants_package():
			continue
		var home := Home.of_customer(character)
		var mailbox := home.get_mailbox() if home else null
		if mailbox == null or DeliveryRules.goes_to(package, home, character) == wrong:
			continue
		var distance := _flat(mailbox.global_position - elf.global_position).length()
		if distance <= best_distance and elf.faces(mailbox.global_position):
			best = character
			best_distance = distance
	return best


## The waiting customer (or customer whose mailbox is) in hold reach that the
## carried package is not for (another home's, or another item), or null. Null
## too while carrying anything but a sealed package.
func wrong_customer_in_reach() -> Character:
	var package := _elf().carried_package()
	if package == null or not package.is_sealed():
		return null
	var wrong := customer_in_reach(true)
	return wrong if wrong else mailbox_customer_in_reach(true)


func _hold_time() -> float:
	var elf := _elf()
	return elf.mailbox_hold_time if is_at_mailbox() else elf.hand_over_time


## Tells the customer greeting this elf's hold, if any, to stop.
func _stop_greeting() -> void:
	if is_instance_valid(_greeted):
		_greeted.stop_greeting()
	_greeted = null


## Posts the carried package in [param customer]'s mailbox: it shrinks into
## the box and is gone.
func _post(customer: Character) -> void:
	var elf := _elf()
	var package := elf._let_go()
	var home := Home.of_customer(customer)
	var mailbox := home.get_mailbox() if home else null
	package.freeze = true
	package.set_physics_process(false)
	package.collision_layer = 0
	package.collision_mask = 0
	package.remove_from_group(&"packages")
	var into := mailbox.global_position + Vector3.UP * 1.1 if mailbox else package.global_position
	var tween := package.create_tween().set_parallel()
	tween.tween_property(package, "global_position", into, 0.15)
	var mesh := package.get_node_or_null("Mesh") as Node3D
	if mesh:
		tween.tween_property(mesh, "scale", Vector3.ONE * 0.01, 0.15)
	tween.chain().tween_callback(package.queue_free)
	elf.package_mailed.emit(package, customer)


## Gives the carried package straight to [param customer]: they catch it
## where it is, facing the elf, with no flight.
func _hand_over(customer: Character) -> void:
	var elf := _elf()
	var package := elf._let_go()
	var toward := _flat(customer.global_position - elf.global_position)
	if toward.length_squared() < 0.0001:
		toward = -elf.global_basis.z
	customer.catch(package, package.global_position, toward.normalized())
	elf.package_handed_over.emit(package, customer)


func _elf() -> Elf:
	return get_parent() as Elf


## True for a character on its feet: not lying down, getting up, or being
## carried off by its balloon.
static func _is_standing(character: Character) -> bool:
	return character.state != Character.State.DOWN and character.state != Character.State.GETTING_UP \
			and character.state != Character.State.INFLATING and character.state != Character.State.LIFTING


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
