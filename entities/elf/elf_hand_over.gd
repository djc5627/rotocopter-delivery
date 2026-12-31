class_name ElfHandOver
extends Node
## Giving packages to customers: with the elf facing a waiting customer, a press of Grab
## hands everyone in their household (Character.household) what the elf has for them, at once
## (gifts, Character.catch). The one faced needn't get anything, and the others needn't be in
## reach. Anyone knocked down or getting up is passed over. In
## reach of such a customer's mailbox instead (and no customer in reach), Grab
## starts a hold: held for mailbox_hold_time it posts the package, with a
## ProgressRing filling over the mailbox. Letting go, walking out of range or
## turning away cancels it. Only customers and mailboxes the elf faces
## (Elf.faces) count.
##
## Any package in the elf's arms will do, wherever it is in the stack
## (Elf.carried_packages): a customer gets the topmost one that's for them, those who ordered
## an item before a surprise, and the others stay as they were. It's only picked, and brought
## to the top (Elf.bring_up), as it's given or posted. A customer is a wrong one only if none
## of the stack is for anyone in their household. A post is for one customer (package_for).
##
## With no such customer in reach, a press at a PartCrate that needs something in the arms puts
## in every box it needs, the top ones first, and the others stay in order. A crate comes before
## a mailbox. One that needs none of it is a wrong one (wrong_crate_in_reach).
##
## A child of the Elf (node "HandOver"). The tuning (hand_over_range,
## mailbox_range, mailbox_hold_time) stays on the Elf and is read from it, and so
## do the package_handed_over, package_mailed and boxes_put_in signals, which this emits
## through the elf. Each physics frame the elf calls
## find_target(), then (on a press) press(), then update().

## The waiting customer in hand-over range this frame whose household something in the arms is
## for, or whose mailbox is in reach, or null.
var _customer: Character
## True when the hold in reach is at _customer's mailbox, not them.
var _at_mailbox := false
## The crate in reach that needs something in the arms, or null. Never one with a _customer.
var _crate: PartCrate
## Seconds the current hold has lasted.
var _held := 0.0
## True while a hold that started with a press at a mailbox goes on.
var _armed := false
var _ring: ProgressRing


func _ready() -> void:
	_ring = ProgressRing.new()
	_ring.name = "HandOverRing"
	add_child(_ring)


## True when Grab now would hand over, fill a crate or start a hold (a customer, crate or
## mailbox that something in the elf's arms is for is in reach).
func has_target() -> bool:
	return _customer != null or is_instance_valid(_crate)


## What Grab is for now: the customer faced whose household something in the elf's arms is
## for, a crate that needs something, or a mailbox. Null with none in reach. receivers() is who
## gets something.
func holds_at() -> Node3D:
	if is_instance_valid(_crate):
		return _crate
	if _customer == null or not _at_mailbox:
		return _customer
	var home := Home.of_customer(_customer)
	return home.get_mailbox() if home else null


## Everyone a press of Grab would give something to now, or the crate it would fill, or the
## mailbox it would start a hold at: what's outlined.
func receivers() -> Array[Node3D]:
	var found: Array[Node3D] = []
	if is_instance_valid(_crate):
		# A press this frame may have filled it.
		if box_for(_crate):
			found.append(_crate)
	elif is_at_mailbox():
		found.append(holds_at())
	elif _customer:
		for gift in gifts(_customer):
			found.append(gift[1])
	return found


## Grab went down with a target in reach (see has_target): hands the household their
## packages, fills the crate, or starts the hold at their mailbox.
func press() -> void:
	if is_instance_valid(_crate):
		_fill(_crate)
		return
	if not is_at_mailbox():
		_hand_over_all(_customer)
		return
	_armed = true
	_held = 0.0


## Cancels any hold in progress: the ring empties.
func cancel() -> void:
	_armed = false
	_held = 0.0
	_ring.set_progress(0.0)


## How far through the current mailbox hold (0 to 1), 0 when not holding.
func progress() -> float:
	var needed := _elf().mailbox_hold_time
	return clampf(_held / needed, 0.0, 1.0) if needed > 0.0 else 0.0


## True when the hold in reach is at a mailbox (see Elf.mailbox_hold_time).
func is_at_mailbox() -> bool:
	return _at_mailbox and _customer != null


## The customer of the mailbox hold in progress, or null when not holding.
func target() -> Character:
	var elf := _elf()
	if _armed and elf.grab_held() and elf.is_carrying() and is_instance_valid(_customer):
		return _customer
	return null


## The mailbox hold's progress ring (top_level, hidden when not holding).
func ring() -> ProgressRing:
	return _ring


## Picks what a press would be for: a waiting customer in reach, else a crate that needs
## something, else a waiting customer's mailbox in reach, else nothing.
func find_target() -> void:
	var elf := _elf()
	_customer = null
	_crate = null
	_at_mailbox = false
	if not elf.is_carrying() or not elf.carried_package().is_sealed():
		return
	_customer = customer_in_reach()
	if _customer:
		return
	_crate = _crate_in_reach()
	if _crate:
		return
	_customer = mailbox_customer_in_reach()
	_at_mailbox = _customer != null


## Times a hold at the mailbox in reach, and posts their package when it lasts
## mailbox_hold_time. Letting go, or leaving range, cancels it.
func update(delta: float) -> void:
	var elf := _elf()
	if not (_armed and elf.grab_held() and is_at_mailbox() and elf.is_carrying()):
		cancel()
		return
	_held += delta
	if _held >= elf.mailbox_hold_time:
		var customer := _customer
		cancel()
		_post(customer)
		return
	var home := Home.of_customer(_customer)
	var mailbox := home.get_mailbox() if home else null
	if mailbox == null:
		# The mailbox is gone (no home, or a home without one): no post.
		cancel()
		return
	_ring.set_progress(progress(), mailbox)


## The topmost package in the elf's arms that goes to [param customer] at
## [param home] (DeliveryRules.goes_to), or null if none does.
func package_for(customer: Character, home: Home) -> Package:
	var stack := _elf().carried_packages()
	for i in range(stack.size() - 1, -1, -1):
		if DeliveryRules.goes_to(stack[i], home, customer):
			return stack[i]
	return null


## What a press at [param customer] gives, each a [Package, Character]: everyone on their feet
## in the household gets the topmost package that's for them, in the order of
## DeliveryRules.waiting_with. Nobody else's reach counts.
func gifts(customer: Character) -> Array[Array]:
	var given: Array[Array] = []
	var left := _elf().carried_packages()
	left.reverse()
	var home := DeliveryRules.home_of(customer)
	for person in DeliveryRules.waiting_with(customer):
		if not _is_standing(person):
			continue
		for package in left:
			if DeliveryRules.goes_to(package, home, person):
				given.append([package, person])
				left.erase(package)
				break
	return given


## The nearest waiting customer within hand_over_range (flat), in front, with somebody in
## their household that something in the elf's arms is for (gifts), or null. With
## [param wrong], the nearest with nobody instead.
func customer_in_reach(wrong: bool = false) -> Character:
	return _nearest_in_front(_elf().hand_over_range,
			func(customer: Character) -> bool: return gifts(customer).is_empty() == wrong)


## The nearest waiting customer within [param reach] (flat, in m), in front, that something in
## the elf's arms is for themselves, whatever their household wants, or null.
func customer_within(reach: float) -> Character:
	return _nearest_in_front(reach, func(customer: Character) -> bool:
			return package_for(customer, Home.of_customer(customer)) != null)


## The nearest customer waiting on their feet within [param reach] (flat, in m) and in front
## that [param fits] (a Character) is true for, or null.
func _nearest_in_front(reach: float, fits: Callable) -> Character:
	var elf := _elf()
	var best: Character = null
	var best_distance := reach
	for node in get_tree().get_nodes_in_group(&"characters"):
		var character := node as Character
		if character == null or not character.wants_package() or not _is_standing(character):
			continue
		var distance := _flat(character.global_position - elf.global_position).length()
		if distance > best_distance or not elf.faces(character.global_position):
			continue
		if not fits.call(character):
			continue
		best = character
		best_distance = distance
	return best


## The waiting customer whose mailbox is nearest, within mailbox_range
## (flat, elf to post) and in front, that something in the elf's arms is for, or null.
## With [param wrong], the nearest that none of it is for instead.
func mailbox_customer_in_reach(wrong: bool = false) -> Character:
	var elf := _elf()
	var best: Character = null
	var best_distance := elf.mailbox_range
	if elf.is_carrying_big():
		# A big box doesn't fit any mailbox: no hold, and no "Not mine!" there. It's
		# never in a stack.
		return null
	for node in get_tree().get_nodes_in_group(&"characters"):
		var character := node as Character
		if character == null or not character.wants_package():
			continue
		var home := Home.of_customer(character)
		var mailbox := home.get_mailbox() if home else null
		if mailbox == null or (package_for(character, home) == null) != wrong:
			continue
		var distance := _flat(mailbox.global_position - elf.global_position).length()
		if distance <= best_distance and elf.faces(mailbox.global_position):
			best = character
			best_distance = distance
	return best


## The waiting customer in reach with nobody in their household that something in the elf's
## arms is for (or customer whose mailbox is, and nothing is for them), or null. Null
## too while carrying anything but a sealed package.
func wrong_customer_in_reach() -> Character:
	var package := _elf().carried_package()
	if package == null or not package.is_sealed():
		return null
	var wrong := customer_in_reach(true)
	return wrong if wrong else mailbox_customer_in_reach(true)


## The open crate in reach that needs none of the packages in the elf's arms, or null. Null too
## with one there that needs some, and while carrying anything but sealed packages.
func wrong_crate_in_reach() -> PartCrate:
	var package := _elf().carried_package()
	if package == null or not package.is_sealed() or _crate_in_reach():
		return null
	return _crate_in_reach(true)


## The topmost package in the elf's arms that [param crate] needs, or null.
func box_for(crate: PartCrate) -> Package:
	var stack := _elf().carried_packages()
	for i in range(stack.size() - 1, -1, -1):
		if crate.needs(stack[i]):
			return stack[i]
	return null


## The nearest open crate within hand_over_range (flat, from its middle), in front, that needs
## something in the elf's arms, or null. With [param wrong], the nearest that needs none instead.
func _crate_in_reach(wrong: bool = false) -> PartCrate:
	var elf := _elf()
	var best: PartCrate = null
	var best_distance := elf.hand_over_range
	for node in get_tree().get_nodes_in_group(PartCrate.GROUP):
		var crate := node as PartCrate
		if crate == null or not crate.is_open() or (box_for(crate) == null) != wrong:
			continue
		var distance := _flat(crate.global_position - elf.global_position).length()
		if distance <= best_distance and elf.faces(crate.global_position):
			best = crate
			best_distance = distance
	return best


## Puts every package [param crate] needs in it, the top ones first.
func _fill(crate: PartCrate) -> void:
	var elf := _elf()
	var any := false
	# Whoever hears of one box could change what's in the arms, or the crate: look again each time.
	while is_instance_valid(crate):
		var package := box_for(crate)
		if package == null:
			break
		elf.bring_up(package)
		elf._let_go()
		crate.take(package)
		any = true
	if any and is_instance_valid(crate):
		elf.boxes_put_in.emit(crate)


## Posts [param customer]'s package (package_for) in their mailbox: it shrinks into
## the box and is gone. Nothing if it has just left the elf's arms.
func _post(customer: Character) -> void:
	var elf := _elf()
	var home := Home.of_customer(customer)
	var package := package_for(customer, home)
	if package == null:
		return
	elf.bring_up(package)
	elf._let_go()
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


## Gives everyone in [param customer]'s household what's for them (gifts).
func _hand_over_all(customer: Character) -> void:
	for gift in gifts(customer):
		# Whoever hears of one hand-over could change who's there or what's in the arms.
		if is_instance_valid(gift[1]) and (gift[1] as Character).wants_package() \
				and _elf().carried_packages().has(gift[0]):
			_hand_over(gift[0], gift[1])


## Gives [param customer] [param package] straight: they catch it where it is, facing the
## elf, with no flight.
func _hand_over(package: Package, customer: Character) -> void:
	var elf := _elf()
	elf.bring_up(package)
	elf._let_go()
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
