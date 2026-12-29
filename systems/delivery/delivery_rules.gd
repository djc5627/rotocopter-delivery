class_name DeliveryRules
extends RefCounted
## Who a package may go to. Used by the elf (handing over) and Deliveries
## (grading where it landed).


## True if [param package] may be delivered to [param home]'s customer. Only a
## sealed package (Package.is_sealed) ever goes, not an item or a pile. An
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


## Which of [param character]'s household (Household; alone without one) [param package] is
## for: [param character] themselves, else one who ordered exactly that, else one who takes
## anything. Only those still waiting, and one who's knocked down is too. Null for nobody.
static func recipient(package: Package, character: Character) -> Character:
	var home := home_of(character)
	var people := waiting_with(character)
	if people.has(character) and goes_to(package, home, character):
		return character
	for customer in people:
		if goes_to(package, home, customer):
			return customer
	return null


## Those of [param character]'s household still waiting, in the order packages are shared out:
## those who ordered an item before those who take anything. Of each sort [param character]
## comes first, then the others as they stand.
static func waiting_with(character: Character) -> Array[Character]:
	var people: Array[Character] = []
	if not is_instance_valid(character):
		return people
	if character.wants_package():
		people.append(character)
	if character.household:
		for customer in character.household.waiting():
			if customer != character:
				people.append(customer)
	var takes_any := func(customer: Character) -> bool:
		return customer.wanted_item == null or customer.wanted_item.takes_any
	var in_turn := people.filter(func(customer: Character) -> bool: return not takes_any.call(customer))
	in_turn.append_array(people.filter(takes_any))
	return in_turn


## The home [param character] came out of with their household, else the one they wait at
## (Home.of_customer), or null.
static func home_of(character: Character) -> Home:
	if is_instance_valid(character) and character.household and is_instance_valid(character.household.home):
		return character.household.home
	return Home.of_customer(character)


## True if [param a] and [param b] are the same item (the same resource, or
## the same id).
static func same_item(a: DeliveryItem, b: DeliveryItem) -> bool:
	if a == null or b == null:
		return a == b
	return a == b or (a.id != &"" and a.id == b.id)
