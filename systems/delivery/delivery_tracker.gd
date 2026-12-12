class_name DeliveryTracker
extends Node
## Grades every package the Thrower throws and keeps the combo.
##
## A package caught by a waiting customer (a direct hit) is a delivery and
## raises the combo. One landing within close_enough_radius of a waiting
## customer is a "close enough" delivery: they pick it up, and the combo
## breaks. A package that hits anyone else is a bonk: knocking them down
## scores mischief (mischief_per_bonk), hitting someone already down doesn't.
## Knocking someone over with the cart scores mischief_per_ram. Knocking a
## mushroom bird out of the air scores mischief_per_bird. Knocking a thief
## over scores mischief_per_thief and refunds the package that hit it.
## Packages that land on a home are graded as before (the mailbox
## fallback): Perfects raise the combo, Goods keep it, Sloppies and Misses
## break it. A package counts as a Miss if the home isn't a customer or
## already has its package.

## Emitted after each graded landing. result has:
## tier (Delivery.Tier), home (Home or null), position (Vector3),
## reason (String, why a landing on a lot became a Miss, else empty) and
## combo (int, after this delivery).
signal delivery_made(result: Dictionary)
## Emitted when a package hits a character who isn't waiting for one.
signal character_bonked(character: Character, position: Vector3)
## Emitted when mischief is scored. points is how many this time, total the
## running total, position where it happened.
signal mischief_scored(points: int, total: int, position: Vector3)
## Emitted when a customer gets its package: a direct hit, or close_enough
## when it landed near them and they picked it up. combo is after this one.
signal customer_delivered(character: Character, position: Vector3, close_enough: bool, combo: int)

## The thrower whose packages are graded.
@export var thrower: Thrower
## A package landing this close to a waiting customer (metres, along the
## ground) is close enough: they go and pick it up.
@export_range(0.0, 10.0, 0.1) var close_enough_radius := 2.0
## Mischief for knocking down someone who wasn't waiting for a package.
@export_range(0, 1000) var mischief_per_bonk := 10
## Mischief for knocking someone over with the cart. Less than a bonk: it's
## easier, and costs the cart speed instead of a package.
@export_range(0, 1000) var mischief_per_ram := 5
## Mischief for knocking a mushroom bird out of the air with a package.
@export_range(0, 1000) var mischief_per_bird := 5
## Mischief for knocking a thief over with a package (which also refunds
## that package).
@export_range(0, 1000) var mischief_per_thief := 5

## Current chain of Perfects (Goods keep it going).
var combo := 0
var best_combo := 0
## How many deliveries of each tier, indexed by Delivery.Tier.
var tally: Array[int] = [0, 0, 0, 0]
## The most recent result, or empty before the first throw lands.
var last_result := {}
## How many characters who weren't waiting for a package have been bonked.
var bonks := 0
## Customers who got their package from a direct hit ...
var deliveries := 0
## ... and from a package landing close enough.
var close_deliveries := 0
## Mischief points scored so far.
var mischief := 0
## How many times a package has hit a mushroom bird.
var birds_bonked := 0
## How many times a package has hit a thief.
var thieves_bonked := 0


func _ready() -> void:
	if thrower:
		thrower.thrown.connect(_on_thrown)
		if thrower.cart:
			thrower.cart.rammed.connect(_on_rammed)


func _on_rammed(_character: Character, at: Vector3) -> void:
	add_mischief(mischief_per_ram, at)


func _on_thrown(package: Package) -> void:
	package.landed.connect(_on_landed.bind(package), CONNECT_ONE_SHOT)


func _on_landed(point: Vector3, collider: Object, package: Package) -> void:
	# The thief drops any package it stole itself, in Thief.bonk().
	if Thief.from_collider(collider):
		thieves_bonked += 1
		if package.knocked_someone_down():
			add_mischief(mischief_per_thief, point)
			if thrower:
				thrower.collect(1, point)
		return
	if MushroomBird.from_collider(collider):
		birds_bonked += 1
		if package.knocked_someone_down():
			add_mischief(mischief_per_bird, point)
		return
	var character := Character.from_collider(collider)
	if character and package.is_held():
		_deliver(character, point, false)
		return
	if character:
		bonks += 1
		if package.knocked_someone_down():
			add_mischief(mischief_per_bonk, point)
		character_bonked.emit(character, point)
		return
	# A mailbox catch stays a mailbox delivery, whoever is standing nearby.
	var customer := _customer_near(point) if not collider is DeliveryZone else null
	if customer:
		customer.claim(package)
		_deliver(customer, point, true)
		return
	var space := package.get_world_3d().direct_space_state
	var result := Delivery.grade(space, point, collider)
	result.position = point
	result.reason = ""
	var home := result.home as Home
	if home and not home.wants_package():
		result.reason = "already delivered" if home.is_customer else "not a customer"
		result.tier = Delivery.Tier.MISS
	elif home:
		home.receive_package()

	match result.tier:
		Delivery.Tier.PERFECT:
			combo += 1
		Delivery.Tier.GOOD:
			pass
		_:
			combo = 0
	best_combo = maxi(best_combo, combo)
	tally[result.tier] += 1
	result.combo = combo
	last_result = result
	delivery_made.emit(result)


## Adds [param points] of mischief, scored at [param at].
func add_mischief(points: int, at: Vector3) -> void:
	if points <= 0:
		return
	mischief += points
	mischief_scored.emit(points, mischief, at)


## Counts a customer's delivery and updates the combo: a direct hit raises
## it, close enough breaks it.
func _deliver(character: Character, point: Vector3, close_enough: bool) -> void:
	if close_enough:
		close_deliveries += 1
		combo = 0
	else:
		deliveries += 1
		combo += 1
	best_combo = maxi(best_combo, combo)
	customer_delivered.emit(character, point, close_enough, combo)


## The nearest customer waiting for a package within close_enough_radius
## of [param point], or null.
func _customer_near(point: Vector3) -> Character:
	var best: Character = null
	var best_distance := close_enough_radius
	for node: Node in get_tree().get_nodes_in_group(&"characters"):
		var character := node as Character
		if character == null or not character.wants_package():
			continue
		var gap := character.global_position - point
		if absf(gap.y) > 2.0:
			continue
		var distance := Vector2(gap.x, gap.z).length()
		if distance <= best_distance:
			best = character
			best_distance = distance
	return best
