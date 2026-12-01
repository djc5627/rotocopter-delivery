class_name DeliveryFeedback
extends Node3D
## Pops up rising text ("CLOSE ENOUGH", "PERFECT!", "MISS", "BONK!") where
## each package lands. A direct delivery to a customer gets no popup: the
## customer's own "reassigned" shout says it. Also "EMPTY!" beside the cart
## when a throw is let go with no packages left, "+1" where one is picked
## back up (or "+3" for a bundle), and the mischief points ("+10") under a "BONK!" that knocks
## someone down.

@export var tracker: DeliveryTracker
## Optional: the cart, for a popup when it runs into a character.
@export var cart: CartController
## Seconds a popup stays on screen.
@export_range(0.1, 5.0, 0.05) var duration := 1.1
## Metres a popup rises over its duration.
@export_range(0.0, 5.0, 0.1) var rise := 1.6
## Height above the landing point where a popup starts.
@export_range(0.0, 5.0, 0.1) var start_height := 1.2
@export_range(8, 256) var font_size := 72
@export var bonk_color := Color(1.0, 0.45, 0.7)
@export var ram_color := Color(1.0, 0.62, 0.3)
@export var close_enough_color := Color(0.6, 0.85, 0.95)
@export var empty_color := Color(0.95, 0.35, 0.3)
@export var pickup_color := Color(0.98, 0.9, 0.6)
@export var mischief_color := Color(1.0, 0.8, 0.95)
## Size of the "+10" mischief popup under a "BONK!", as a share of font_size.
@export_range(0.2, 1.5, 0.05) var mischief_scale := 0.7
## How far below the "BONK!" the "+10" starts, in metres.
@export_range(0.0, 2.0, 0.05) var mischief_drop := 0.55
## How far out to the throw side of the cart the "EMPTY!" popup appears.
@export_range(0.0, 5.0, 0.1) var empty_side_offset := 1.2

const TIER_COLORS: Array[Color] = [
	Color(1.0, 0.82, 0.25),  # PERFECT
	Color(0.55, 0.9, 0.45),  # GOOD
	Color(1.0, 0.6, 0.3),    # SLOPPY
	Color(0.85, 0.85, 0.85), # MISS
]


func _ready() -> void:
	top_level = true
	if tracker:
		tracker.delivery_made.connect(_on_delivery_made)
		tracker.character_bonked.connect(_on_character_bonked)
		tracker.customer_delivered.connect(_on_customer_delivered)
		tracker.mischief_scored.connect(_on_mischief_scored)
		if tracker.thrower:
			tracker.thrower.empty_throw.connect(_on_empty_throw)
			tracker.thrower.packages_gained.connect(_on_packages_gained)
	if cart:
		cart.rammed.connect(_on_cart_rammed)


func _on_delivery_made(result: Dictionary) -> void:
	var tier: Delivery.Tier = result.tier
	var text := Delivery.tier_name(tier) + "!"
	if tier == Delivery.Tier.PERFECT and result.combo > 1:
		text += "  x%d" % result.combo
	elif result.reason != "":
		text = "MISS\n(%s)" % result.reason
	_spawn(text, TIER_COLORS[tier], result.position)


func _on_character_bonked(_character: Character, at: Vector3) -> void:
	_spawn("BONK!", bonk_color, at)


func _on_mischief_scored(points: int, _total: int, at: Vector3) -> void:
	_spawn("+%d" % points, mischief_color, at + Vector3.DOWN * mischief_drop, mischief_scale)


func _on_customer_delivered(_character: Character, at: Vector3, close_enough: bool, _combo: int) -> void:
	if close_enough:
		_spawn("CLOSE ENOUGH", close_enough_color, at)


func _on_cart_rammed(_character: Character, at: Vector3) -> void:
	_spawn("OOF!", ram_color, at)


func _on_empty_throw(side: int) -> void:
	var thrower := tracker.thrower
	var at := thrower.global_position
	if thrower.cart:
		at = thrower.cart.global_position + thrower.cart.global_basis.x * side * empty_side_offset
	_spawn("EMPTY!", empty_color, at)


func _on_packages_gained(count: int, at: Vector3) -> void:
	_spawn("+%d" % count, pickup_color, at)


func _spawn(text: String, color: Color, at: Vector3, size_scale: float = 1.0) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = roundi(font_size * size_scale)
	label.outline_size = 18
	label.modulate = color
	label.outline_modulate = Color(0.15, 0.12, 0.18)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = false
	label.pixel_size = 0.01
	add_child(label)
	label.global_position = at + Vector3.UP * start_height
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "global_position", label.global_position + Vector3.UP * rise, duration) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(label, "modulate:a", 0.0, duration * 0.4).set_delay(duration * 0.6)
	tween.tween_property(label, "outline_modulate:a", 0.0, duration * 0.4).set_delay(duration * 0.6)
	tween.chain().tween_callback(label.queue_free)
