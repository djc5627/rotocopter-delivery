class_name DeliveryRules
extends RefCounted
## Who a package may go to, and the "Not mine!" shout when it can't. Used by
## the elf (holds and throws) and Deliveries (grading where it landed).

## Metadata on a customer: when (game seconds) it last shouted "Not mine!".
const NOT_MINE_META := &"not_mine_at"


## True if [param package] may be delivered to [param home]'s customer. Only a
## sealed package (Package.is_sealed) ever goes, not an item or an open box. An
## addressed one (Package.address) goes only to that home. Otherwise it
## goes to a customer who ordered its item
## (Character.wanted_item), and any packed package to one who ordered nothing.
## A gone package counts as going anywhere. [param customer] is who it's
## for, when known; else the home's customer.
static func goes_to(package: Package, home: Home, customer: Character = null) -> bool:
	if not is_instance_valid(package):
		return true
	if not package.is_sealed():
		return false
	if package.address != null:
		return package.address == home
	if not is_instance_valid(customer) and is_instance_valid(home) and is_instance_valid(home.customer):
		customer = home.customer
	var wanted := customer.wanted_item if is_instance_valid(customer) else null
	return wanted == null or same_item(package.item, wanted)


## True if [param a] and [param b] are the same item (the same resource, or
## the same id).
static func same_item(a: DeliveryItem, b: DeliveryItem) -> bool:
	if a == null or b == null:
		return a == b
	return a == b or (a.id != &"" and a.id == b.id)


## Makes [param customer] shout one of [param shouts] ("Not mine!"), unless it
## already did within [param cooldown] seconds (game time, physics frames).
## Returns true if it shouted.
static func shout_not_mine(customer: Character, shouts: Array[String], cooldown: float) -> bool:
	if not is_instance_valid(customer):
		return false
	var now := float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second
	if customer.has_meta(NOT_MINE_META) and now - float(customer.get_meta(NOT_MINE_META)) < cooldown:
		return false
	customer.set_meta(NOT_MINE_META, now)
	customer.shout_angrily(shouts.pick_random() if not shouts.is_empty() else "Not mine!")
	return true
