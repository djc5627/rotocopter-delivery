class_name RouteRun
extends Node
## One ride down a route: running until the cart reaches the finish line,
## then over. When it ends, the cart rolls to a stop, throwing stops, and
## the results screen (which listens to finished) shows how it went.
##
## The finish line is finish_margin metres before the end of the cart's
## chunk path, so the cart has road left to roll to a stop on.

## Why a route ended.
enum EndReason {
	COMPLETED,  ## Reached the finish line.
	LATE,       ## The morning bell rang first.
}

## Emitted once, when the route ends.
signal finished(reason: EndReason)
## Emitted by restart() when there's no current scene to reload (as in a
## headless test).
signal restart_requested

@export var cart: CartController
@export var tracker: DeliveryTracker
## Metres before the end of the chunk's path where the route ends.
@export_range(0.0, 50.0, 0.5) var finish_margin := 8.0

## Seconds since the route started (stops when it ends).
var elapsed := 0.0
var reason := EndReason.COMPLETED

var _over := false


func is_over() -> bool:
	return _over


## Where along the chunk's path the route ends, in metres.
func finish_distance() -> float:
	if cart == null or cart.chunk == null:
		return INF
	return maxf(0.0, cart.chunk.get_length() - finish_margin)


## Ends the route now (once): stops the cart and throwing.
func finish(why: EndReason = EndReason.COMPLETED) -> void:
	if _over:
		return
	_over = true
	reason = why
	if cart:
		cart.halt()
		var thrower := cart.get_node_or_null("Thrower") as Thrower
		if thrower:
			thrower.enabled = false
	finished.emit(why)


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
	elapsed += delta
	if cart and cart.progress >= finish_distance():
		finish(EndReason.COMPLETED)
