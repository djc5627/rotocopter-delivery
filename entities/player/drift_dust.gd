class_name DriftDust
extends Node3D
## Dust kicked up behind the back wheels while the cart drifts.
##
## Place it under the cart's Body so it swings with the drift. Each
## CPUParticles3D child is one puff source (one per back wheel); they emit in
## world space, so the dust stays behind as the cart moves on. The dust is
## thrown backward and out to the trailing side, away from the slide.

## Sideways slide speed (m/s) needed before dust appears, so a drift held
## against the wall (no slide) stays clean.
@export_range(0.0, 10.0, 0.05) var min_slide_speed := 0.5
## How much the dust is thrown out to the trailing side, relative to backward.
@export_range(0.0, 3.0, 0.05) var side_kick := 0.8
## How much the dust is thrown upward, relative to backward.
@export_range(0.0, 3.0, 0.05) var up_kick := 0.6

var _cart: CartController
var _emitters: Array[CPUParticles3D] = []


func _ready() -> void:
	var node := get_parent()
	while node and not node is CartController:
		node = node.get_parent()
	_cart = node as CartController
	for child in get_children():
		if child is CPUParticles3D:
			_emitters.append(child)
			child.emitting = false


func is_kicking() -> bool:
	return not _emitters.is_empty() and _emitters[0].emitting


func _process(_delta: float) -> void:
	if _cart == null:
		return
	var slide := _cart.lateral_velocity
	var active := _cart.is_drifting() and absf(slide) >= min_slide_speed
	# Backward is +Z on the cart; out to the side opposite the slide.
	var direction := Vector3(-signf(slide) * side_kick, up_kick, 1.0).normalized()
	for emitter in _emitters:
		emitter.direction = direction
		if emitter.emitting != active:
			emitter.emitting = active
