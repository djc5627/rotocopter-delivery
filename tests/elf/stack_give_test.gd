extends GameTest
## Giving, posting and throwing from a stack of packages (ElfHandOver, ElfThrow). Grab
## gives a customer in reach the topmost package that's for them, wherever it is in the
## stack, and the others stay in order: so one stack serves three customers in any order.
## Only a customer that none of the stack is for shakes their head. A customer comes before
## a nearer package to stack or free slot. A hold at the mailbox posts theirs the same way.
## Use throws the package for the nearest customer in front and near enough, or the top one.
## Each customer pays once.
##
## A bare world, made anew for each case: the elf at the origin facing -Z, driven with
## touch_grab and touch_use, customers with no home (but for the mailbox) and a Deliveries.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const FIREWOOD := preload("res://data/items/firewood.tres")
const FISHBOWL := preload("res://data/items/fishbowl.tres")
const SURPRISE := preload("res://data/items/surprise.tres")
## The stack of most cases, the bottom one first.
const THREE: Array[DeliveryItem] = [LAMP, JAR, FIREWOOD]
const PARKED := Vector3(20, 0, 20)

var world: Node3D
## Holds everything of one case.
var stage: Node3D
var elf: Elf
var deliveries: Deliveries
## The results Deliveries gave, and [package, customer] of each hand-over and post.
var results: Array[String] = []
var handed: Array = []
var mailed: Array = []
var thrown: Array[Package] = []


func run() -> void:
	world = make_world()
	await _bottom_one()
	for order: Array in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]:
		await _three_customers(order)
	await _topmost_match()
	await _wrong_customers()
	await _before_a_package()
	await _before_a_slot()
	await _post_bottom_one()
	await _thrown_as_the_hold_ends()
	await _throw_wanted()
	await _throw_top()
	await _throw_nearest_first()


func _bottom_one() -> void:
	await _reset()
	var stack := await _give(THREE)
	var customer := _customer(LAMP, _ahead(elf.hand_over_range * 0.8))
	await wait_seconds(0.2)
	check("standing at a customer leaves the stack in order", elf.carried_packages() == stack)
	check("one who wants only the bottom one isn't a wrong customer",
			elf.hand_over().wrong_customer_in_reach() == null and elf.hand_over().holds_at() == customer)
	await _press_grab()
	check("the bottom one is given", customer.carried_package() == stack[0] and not customer.is_shaking_head())
	check("the other two stay, in order", elf.carried_packages() == stack.slice(1), str(elf.carried_packages()))
	check("package_handed_over sends the one given", handed == [[stack[0], customer]], str(handed))
	await _press_grab()
	await wait_seconds(0.5)
	check("they pay once", results == ["handed_over"]
			and deliveries.score == _pay("handed_over", LAMP), "%s, $%d" % [results, deliveries.score])


## A customer for each of the stack all round the elf, served in [param order] (places in
## the stack).
func _three_customers(order: Array) -> void:
	await _reset()
	var stack := await _give(THREE)
	var left := stack.duplicate()
	var customers: Array[Character] = []
	for i in 3:
		customers.append(_customer(THREE[i], _ahead(elf.hand_over_range * 0.8).rotated(Vector3.UP, TAU * i / 3.0)))
	var money := 0
	for i: int in order:
		elf.rotation.y = TAU * i / 3.0
		await wait_frames(2)
		await _press_grab()
		left.erase(stack[i])
		money += _pay("handed_over", THREE[i])
		check("order %s: customer %d gets theirs, the rest stay" % [order, i],
				customers[i].carried_package() == stack[i] and elf.carried_packages() == left)
	await wait_seconds(0.5)
	check("order %s: each pays once" % [order], results == ["handed_over", "handed_over", "handed_over"]
			and deliveries.score == money, "%s, $%d of %d" % [results, deliveries.score, money])


## With two that would do, it's the upper one.
func _topmost_match() -> void:
	for by_throw: bool in [false, true]:
		var how := "thrown" if by_throw else "given"
		await _reset()
		var stack := await _give([LAMP, LAMP, JAR])
		_customer(LAMP, _ahead(elf.hand_over_range * 0.8))
		await _press(by_throw)
		check("of two lamps the upper one is %s" % how, _gone(by_throw) == [stack[1]]
				and elf.carried_packages() == [stack[0], stack[2]], str(elf.carried_packages()))
		await _reset()
		stack = await _give(THREE)
		_customer(SURPRISE, _ahead(elf.hand_over_range * 0.8))
		await _press(by_throw)
		check("for a surprise the top one is %s" % how, _gone(by_throw) == [stack[2]]
				and elf.carried_packages() == stack.slice(0, 2), str(elf.carried_packages()))


func _wrong_customers() -> void:
	await _reset()
	var stack := await _give(THREE)
	var wrong := _customer(FISHBOWL, _ahead(elf.hand_over_range * 0.5))
	await wait_frames(2)
	check("one who wants none of them is a wrong customer", elf.hand_over().wrong_customer_in_reach() == wrong
			and not elf.hand_over().has_target())
	await _press_grab()
	check("they take none, and shake their head", wrong.is_shaking_head() and wrong.wants_package()
			and elf.carried_packages() == stack)
	await wait_seconds(wrong.head_shake_time + 0.2)
	var right := _customer(LAMP, _ahead(elf.hand_over_range * 0.9).rotated(Vector3.UP, 0.4))
	await wait_frames(2)
	await _press_grab()
	check("one further off who wants the bottom one gets it", right.carried_package() == stack[0]
			and elf.carried_packages() == stack.slice(1))
	check("and the nearer, wrong one doesn't shake their head", not wrong.is_shaking_head())


## Two in the arms, and a third on the ground nearer than the customer.
func _before_a_package() -> void:
	for with_customer: bool in [false, true]:
		await _reset()
		var stack := await _give([LAMP, JAR])
		var other := _package(FIREWOOD, _ahead(0.9))
		var customer := _customer(LAMP if with_customer else FISHBOWL,
				_ahead(elf.hand_over_range * 0.9) if with_customer else PARKED)
		await wait_frames(2)
		await _press_grab()
		if with_customer:
			check("a customer in front beats a nearer package to stack", customer.carried_package() == stack[0]
					and elf.carried_packages() == [stack[1]] and not other.in_arms, str(elf.carried_packages()))
		else:
			check("setup: with no customer it's stacked", elf.carried_packages() == [stack[0], stack[1], other])


## The same with a free slot of the shelf.
func _before_a_slot() -> void:
	for with_customer: bool in [false, true]:
		await _reset()
		var shelf := add_scene(COUNTER_SCENE, _ahead(0.9), stage) as PackageCounter
		var stack := await _give([LAMP, JAR])
		var customer := _customer(LAMP if with_customer else FISHBOWL,
				_ahead(elf.hand_over_range * 0.9) if with_customer else PARKED)
		await wait_frames(2)
		await _press_grab()
		if with_customer:
			check("a customer in front beats a nearer free slot", customer.carried_package() == stack[0]
					and elf.carried_packages() == [stack[1]] and shelf.slot_of(stack[1]) < 0, str(elf.carried_packages()))
		else:
			check("setup: with no customer the top one goes on it", shelf.slot_of(stack[1]) >= 0
					and elf.carried_packages() == [stack[0]])


func _post_bottom_one() -> void:
	await _reset()
	var customer := await _at_mailbox(LAMP)
	var stack := await _give(THREE)
	check("at the mailbox of one who wants the bottom one, it's a hold", elf.is_at_mailbox()
			and elf.hand_over().wrong_customer_in_reach() == null)
	elf.touch_grab = true
	await wait_seconds(elf.mailbox_hold_time * 0.5)
	check("half-way the stack is still in order", elf.hand_over_progress() > 0.0 and elf.carried_packages() == stack)
	elf.touch_grab = false
	await wait_seconds(elf.mailbox_hold_time)
	check("letting go leaves it so", elf.carried_packages() == stack and mailed.is_empty())
	elf.touch_grab = true
	await wait_seconds(elf.mailbox_hold_time + 0.2)
	check("a full hold posts the bottom one", mailed == [[stack[0], customer]], str(mailed))
	check("the other two stay, in order, after a post", elf.carried_packages() == stack.slice(1),
			str(elf.carried_packages()))
	await wait_seconds(elf.mailbox_hold_time + 0.2)
	elf.touch_grab = false
	check("they pay once for a post", results == ["mailbox"] and deliveries.score == _pay("mailbox", LAMP),
			"%s, $%d" % [results, deliveries.score])
	await _reset()
	customer = await _at_mailbox(FISHBOWL)
	stack = await _give(THREE)
	await _press_grab()
	check("at the mailbox of one who wants none, they shake their head", customer.is_shaking_head()
			and not elf.is_at_mailbox() and elf.carried_packages() == stack)


## Use on the very frame the hold is done throws their package: none of the others is
## posted instead.
func _thrown_as_the_hold_ends() -> void:
	await _reset()
	await _at_mailbox(LAMP)
	var stack := await _give(THREE)
	elf.touch_grab = true
	# One frame short of done, give or take rounding.
	var last := 1.0 - 1.5 / (FPS * elf.mailbox_hold_time)
	var nearly := await until(func() -> bool: return elf.hand_over_progress() > last, elf.mailbox_hold_time + 1.0)
	check("setup: a frame from the end of the hold", nearly and mailed.is_empty() and elf.is_at_mailbox())
	elf.touch_use = true
	await wait_frames(3)
	elf.touch_use = false
	elf.touch_grab = false
	check("their package thrown as the hold ends, no other is posted", thrown == [stack[0]] and mailed.is_empty()
			and elf.carried_packages() == stack.slice(1), "%s thrown, %s mailed" % [thrown, mailed])


## The ordered one, from the bottom, with its customer in front: at the throw's own
## distance, and just within reach.
func _throw_wanted() -> void:
	for further: bool in [false, true]:
		await _reset()
		var stack := await _give(THREE)
		var customer := _customer(LAMP, _ahead(_throw_reach() - 0.1 if further else elf.free_throw_distance))
		var how := "just within reach" if further else "at throwing distance"
		await wait_frames(2)
		await _press_use()
		check("%s: theirs is thrown" % how, thrown == [stack[0]], str(thrown))
		check("%s: the other two stay, in order" % how, elf.carried_packages() == stack.slice(1))
		await wait_seconds(2.0)
		check("%s: they get it and pay once" % how, customer.has_package and results.size() == 1
				and deliveries.score == _pay(results[0], LAMP), "%s, $%d" % [results, deliveries.score])


## The top one with nobody to throw to.
func _throw_top() -> void:
	for how: String in ["behind", "out of range", "lying down", "wanting none", "nobody"]:
		await _reset()
		var stack := await _give(THREE)
		if how == "behind":
			_customer(LAMP, -_ahead(elf.free_throw_distance))
		elif how == "out of range":
			_customer(LAMP, _ahead(_throw_reach() + 0.1))
		elif how == "lying down":
			var customer := _customer(LAMP, _ahead(elf.free_throw_distance))
			customer.set_physics_process(false)
			customer.state = Character.State.DOWN
		elif how == "wanting none":
			_customer(FISHBOWL, _ahead(elf.free_throw_distance))
		await wait_frames(2)
		await _press_use()
		check("%s: the top one is thrown" % how, thrown == [stack[2]] and elf.carried_packages() == stack.slice(0, 2),
				str(thrown))


## Two customers in front: the nearer one's is thrown, whichever is higher in the stack or
## came first.
func _throw_nearest_first() -> void:
	for near: int in [0, 1]:
		for near_came_first: bool in [false, true]:
			await _reset()
			var stack := await _give(THREE)
			var spots := {
				near: _ahead(elf.free_throw_distance - 0.5).rotated(Vector3.UP, -0.3),
				1 - near: _ahead(elf.free_throw_distance + 0.5).rotated(Vector3.UP, 0.3),
			}
			for i: int in [near, 1 - near] if near_came_first else [1 - near, near]:
				_customer(THREE[i], spots[i])
			await wait_frames(2)
			await _press_use()
			check("the nearer customer's is thrown (%s, %s)" % [THREE[near].id, "first" if near_came_first else "last"],
					thrown == [stack[near]], str(thrown))


## How far off a customer can be for theirs to be the one thrown.
func _throw_reach() -> float:
	return elf.free_throw_distance + (elf.get_node(^"Throw") as ElfThrow).customer_extra_distance


## What [param result] pays for a package of [param item].
func _pay(result: String, item: DeliveryItem) -> int:
	return int(deliveries.points[result]) + item.pay_bonus


func _ahead(distance: float) -> Vector3:
	return Vector3.FORWARD * distance


## The packages given to customers, or thrown.
func _gone(by_throw: bool) -> Array:
	return thrown if by_throw else handed.map(func(each: Array) -> Package: return each[0])


func _press(use: bool) -> void:
	await wait_frames(2)
	if use:
		await _press_use()
	else:
		await _press_grab()


func _press_grab() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)


func _press_use() -> void:
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	await wait_frames(2)


## Puts packages of [param items] in the elf's arms, the first at the bottom, and returns
## them in that order.
func _give(items: Array[DeliveryItem]) -> Array[Package]:
	var stack: Array[Package] = []
	for item in items:
		stack.append(_package(item))
		elf._pick_up(stack[-1])
	await wait_frames(2)
	return stack


## A sealed package of [param item], lying loose at [param at].
func _package(item: DeliveryItem, at := PARKED) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = item
	package.lifetime = 0.0
	package.position = at + Vector3.UP * 0.23
	stage.add_child(package)
	package.release()
	return package


## A customer waiting at [param at] for [param item].
func _customer(item: DeliveryItem, at: Vector3) -> Character:
	var customer := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.wanted_item = item
	customer.position = at
	stage.add_child(customer)
	return customer


## A home whose customer wants [param item], with the elf in front of its mailbox and out
## of reach of the customer.
func _at_mailbox(item: DeliveryItem) -> Character:
	var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
	home.yard_depth = 4.0
	stage.add_child(home)
	await wait_frames(2)
	var customer := _customer(item, home.customer_spot().origin)
	home.customer = customer
	elf.global_position = flat(home.get_mailbox().global_position) + Vector3(0, 0, 0.8)
	await wait_frames(2)
	check("setup: the customer is out of reach", flat(customer.global_position - elf.global_position).length()
			> elf.hand_over_range)
	return customer


## A new elf at the origin facing -Z and a new Deliveries, and nothing else.
func _reset() -> void:
	if stage:
		stage.free()
	results.clear()
	handed.clear()
	mailed.clear()
	thrown.clear()
	stage = Node3D.new()
	world.add_child(stage)
	deliveries = Deliveries.new()
	stage.add_child(deliveries)
	deliveries.delivered.connect(func(result: String, _home: Home, _at: Vector3) -> void: results.append(result))
	elf = add_scene(ELF_SCENE, Vector3.ZERO, stage) as Elf
	elf.package_handed_over.connect(func(package: Package, to: Character) -> void: handed.append([package, to]))
	elf.package_mailed.connect(func(package: Package, to: Character) -> void: mailed.append([package, to]))
	elf.package_thrown.connect(func(package: Package, _target: Dictionary) -> void: thrown.append(package))
	await wait_frames(3)
