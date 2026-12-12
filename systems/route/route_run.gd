class_name RouteRun
extends Node
## One shift on a route: the cart rides the route lap after lap until the
## bell rings at the end of the shift, then the shift is over. Customers
## left waiting on one lap are still there on the next, so a lap is another
## chance to reach them. Package bundles, mushroom birds and thieves come back each lap.
##
## When the shift ends, the cart rolls to a stop, throwing stops, every
## customer still waiting (people and mailboxes) counts as missed, and the
## results screen (which listens to finished) shows how it went. Deliver
## fewer than minimum_deliveries and you're fired.
##
## The cart wraps from the end of its chunk's path back to the start. The
## jump is hidden by a fade (see RouteBanner): lap_ending is emitted
## fade_time seconds before the cart reaches the end, lap_started just after
## it wraps.

## Emitted once, when the bell rings and the shift ends.
signal finished
## Emitted about fade_time seconds before the cart reaches the end of a lap.
signal lap_ending
## Emitted when the cart wraps back to the start; [param lap] counts from 1.
signal lap_started(lap: int)
## Emitted by restart() when there's no current scene to reload (as in a
## headless test).
signal restart_requested

@export var cart: CartController
@export var tracker: DeliveryTracker
## Seconds until the bell rings.
@export_range(5.0, 600.0, 1.0) var shift_length := 60.0
## Seconds left when the clock starts warning (red and pulsing).
@export_range(0.0, 60.0, 0.5) var warning_time := 10.0
## Seconds the screen takes to fade out before a lap wraps (and back in).
@export_range(0.0, 2.0, 0.05) var fade_time := 0.35
## Deliveries needed in a shift (to people or mailboxes) to keep the job.
@export_range(0, 100) var minimum_deliveries := 4

## Seconds until the bell (0 once it has rung).
var time_left := 0.0
## The lap being ridden, from 1.
var lap := 1
## Customers (people and mailboxes) still waiting when the bell rang.
var missed := 0

var _over := false
var _lap_ending := false


func _ready() -> void:
	time_left = shift_length
	if cart:
		cart.loop_at_end = true
		cart.reached_end.connect(_on_cart_reached_end)


func is_over() -> bool:
	return _over


## True in the last warning_time seconds before the bell.
func is_warning() -> bool:
	return not _over and time_left <= warning_time


## Rings the bell now (once): ends the shift, stops the cart and throwing.
func finish() -> void:
	if _over:
		return
	_over = true
	time_left = 0.0
	missed = 0
	for node: Node in get_tree().get_nodes_in_group(&"characters"):
		var character := node as Character
		if character and character.wants_package():
			character.give_up()
			missed += 1
	for node: Node in get_tree().get_nodes_in_group(&"homes"):
		var home := node as Home
		if home and home.wants_package():
			missed += 1
	if cart:
		cart.halt()
		var thrower := cart.get_node_or_null("Thrower") as Thrower
		if thrower:
			thrower.enabled = false
	finished.emit()


## Packages delivered this shift: to people (caught or close by) and into
## customers' mailboxes.
func delivered() -> int:
	if tracker == null:
		return 0
	var t := tracker.tally
	var mailboxes := t[Delivery.Tier.PERFECT] + t[Delivery.Tier.GOOD] + t[Delivery.Tier.SLOPPY]
	return tracker.deliveries + tracker.close_deliveries + mailboxes


## True once the shift is over with too few deliveries.
func is_fired() -> bool:
	return _over and delivered() < minimum_deliveries


## Rides the route again from the start (reloads the level).
func restart() -> void:
	var tree := get_tree()
	if tree.current_scene:
		tree.reload_current_scene()
	else:
		restart_requested.emit()


func _physics_process(delta: float) -> void:
	if _over:
		return
	time_left = maxf(0.0, time_left - delta)
	if time_left <= 0.0:
		finish()
		return
	if cart and cart.chunk and not _lap_ending and cart.speed > 0.0:
		var to_end := cart.chunk.get_length() - cart.progress
		if to_end <= cart.speed * fade_time:
			_lap_ending = true
			lap_ending.emit()


func _on_cart_reached_end() -> void:
	if _over:
		return
	lap += 1
	_lap_ending = false
	if cart.chunk:
		var pickups := cart.chunk.get_node_or_null("Pickups")
		if pickups:
			for bundle in pickups.get_children():
				if bundle is PackageBundle:
					bundle.respawn()
		var troublemakers := cart.chunk.get_node_or_null("Troublemakers")
		if troublemakers:
			for troublemaker in troublemakers.get_children():
				if troublemaker is MushroomBird or troublemaker is Thief:
					troublemaker.respawn()
	lap_started.emit(lap)
