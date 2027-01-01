class_name Household
extends RefCounted
## The customers who came out of a home together, and the patience they share. The
## CustomerSpawner makes one each time a home's people come out (one person is a household
## too) and moves its time on. Each of them has it as Character.household.

## The home they came out of.
var home: Home
## Those of them still outside, in the order they stand. The spawner takes each one off on the
## frame after they're served or gone, so one may just have been freed: check, or use waiting().
var customers: Array[Character] = []
## Seconds they have waited since they landed, less any time given back.
var waited := 0.0
## Seconds they wait in all, set as they come out. INF: forever.
var patience := INF
## Whether they have begun to go home: nothing keeps those still out here any more, and one
## who was knocked down follows once they're up.
var is_leaving := false
## Whether their time stands still (CustomerSpawner.frozen).
var is_frozen := false


## How much of their patience is left, from 1 (just landed, or waiting forever) to 0.
func share() -> float:
	return clampf(1.0 - waited / patience, 0.0, 1.0)


## Those of them still wanting a package, in the order they stand.
func waiting() -> Array[Character]:
	var left: Array[Character] = []
	# Not typed: one may be freed.
	for customer: Variant in customers:
		if is_instance_valid(customer) and (customer as Character).wants_package():
			left.append(customer)
	return left


## Whether everyone still waiting has landed outside.
func is_landed() -> bool:
	return not waiting().any(func(customer: Character) -> bool: return customer.is_coming_out())


## Whether their time is up.
func is_over() -> bool:
	return waited >= patience


## Seconds since their time ran out: below 0 while there's some left.
func seconds_over() -> float:
	return waited - patience


## Gives them [param seconds] back, never past full. All of them even once their time is up.
func give_time(seconds: float) -> void:
	waited = maxf(minf(waited, patience) - seconds, 0.0)
