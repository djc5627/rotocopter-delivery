class_name DeliveryTracker
extends Node
## Grades every package the Thrower throws and keeps the combo.
##
## A package caught by a waiting customer (a direct hit) is a delivery and
## raises the combo. A package that hits anyone else is a bonk (mischief).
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
## Emitted when a customer gets its package: a direct hit, or close_enough
## when it landed near them and they picked it up. combo is after this one.
signal customer_delivered(character: Character, position: Vector3, close_enough: bool, combo: int)

## The thrower whose packages are graded.
@export var thrower: Thrower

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


func _ready() -> void:
	if thrower:
		thrower.thrown.connect(_on_thrown)


func _on_thrown(package: Package) -> void:
	package.landed.connect(_on_landed.bind(package), CONNECT_ONE_SHOT)


func _on_landed(point: Vector3, collider: Object, package: Package) -> void:
	var character := Character.from_collider(collider)
	if character and package.is_held():
		_deliver(character, point, false)
		return
	if character:
		bonks += 1
		character_bonked.emit(character, point)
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
