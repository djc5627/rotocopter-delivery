class_name DeliveryRules
extends RefCounted
## Who a package may go to. Used by the elf (handing over) and Deliveries
## (grading where it landed).


## True if [param package] may be delivered to [param home]'s customer. Only a
## sealed package (Package.is_sealed) ever goes, not an item or an open box. An
## addressed one (Package.address) goes only to that home. Otherwise it
## goes to a customer who ordered its item
## (Character.wanted_item), and any packed package to one who ordered nothing or a
## surprise (DeliveryItem.takes_any).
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
	return wanted == null or wanted.takes_any or same_item(package.item, wanted)


## True if [param customer] ordered a surprise: they take any package, but one near
## somebody who ordered exactly that goes to them first.
static func wants_surprise(customer: Character) -> bool:
	return is_instance_valid(customer) and customer.wanted_item != null and customer.wanted_item.takes_any


## True if [param a] and [param b] are the same item (the same resource, or
## the same id).
static func same_item(a: DeliveryItem, b: DeliveryItem) -> bool:
	if a == null or b == null:
		return a == b
	return a == b or (a.id != &"" and a.id == b.id)
