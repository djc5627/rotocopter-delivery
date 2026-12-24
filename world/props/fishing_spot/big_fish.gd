class_name BigFish
extends Node3D
## The big fish of the BIG_FISH side job (SideJob): a dark shadow, longer than an elf, that
## swims round and round under the pond's surface on its own day. FishingSpot, its parent,
## wakes it, has it bite and counts the presses. This is the shadow, where it is and what
## state it's in, and every number of the fight.
##
## This node's origin is the middle of its circle. The bank is towards +Z, so it starts,
## and comes back, on the far side from the fishing spot, where it's seen before it's near.
## Asleep (any other day, and once it's landed) there's nothing: it's hidden, has no shadow
## or model and doesn't process. Nothing about it is random.

enum State { ASLEEP, CIRCLING, HOOKED, AWAY, LANDED }

const MODEL := "res://world/props/fishing_spot/big_fish.tscn"
const SHADER := preload("res://world/props/fishing_spot/fish_shadow.gdshader")

@export_group("Swimming")
## Seconds for once round.
@export_range(1.0, 60.0, 0.5) var round_time := 12.0
## The circle's radius, in m: inside the lily pads and the jetty's end, and past the bobber.
@export_range(0.1, 10.0, 0.05) var circle_radius := 1.0
## How near (flat, in m) its middle passes a waiting bobber to bite it.
@export_range(0.0, 5.0, 0.05) var bite_range := 0.8
## Seconds until it's back after it got away.
@export_range(0.0, 60.0, 0.5) var away_time := 10.0

@export_group("The fight")
## How many "!" have to be pressed to land it.
@export_range(1, 20) var big_presses := 4
## Seconds each is open, and between one pressed and the next.
@export_range(0.05, 5.0, 0.05) var press_window := 0.7
@export_range(0.0, 5.0, 0.05) var press_gap := 0.5
## How many of the spot's item it turns into.
@export_range(1, 10) var catch_count := 3
## How big its "!" is, times an ordinary bite's.
@export_range(0.5, 5.0, 0.05) var alert_scale := 1.5
## How far it pulls the bobber about, in m.
@export_range(0.0, 1.0, 0.01) var pull_distance := 0.2

@export_group("The shadow")
## Nose to tail, in m.
@export_range(0.2, 5.0, 0.05) var fish_length := 1.4
@export var shadow_color := Color(0.04, 0.12, 0.27)
## How strong it is over the water.
@export_range(0.0, 1.0, 0.05) var shadow_strength := 0.8
## Height over the ground, in m: just over the water, under the lily pads' tops.
@export_range(0.0, 0.5, 0.005) var shadow_height := 0.03
## Wags of the tail per second, swimming and fighting.
@export_range(0.0, 10.0, 0.1) var wag_speed := 0.8
@export_range(0.0, 10.0, 0.1) var fight_wag_speed := 3.5
## Seconds it takes to fade in and out.
@export_range(0.01, 5.0, 0.05) var fade_time := 0.6

@export_group("The leap")
## Seconds from the water to the bank, and how high, in m.
@export_range(0.05, 5.0, 0.05) var leap_time := 0.75
@export_range(0.0, 5.0, 0.1) var leap_height := 1.8
## Seconds it lies there before it turns into the catch.
@export_range(0.0, 5.0, 0.05) var flop_time := 0.4
@export_group("")

var _state := State.ASLEEP
## How far round it is, in radians: 0 is the far side, PI the bank's.
var _angle := 0.0
## Seconds left of being away.
var _away_left := 0.0
## Seconds since it bit.
var _fight_time := 0.0
var _wag := 0.0
## How visible it is, 0 to 1.
var _shown := 0.0
var _shadow: MeshInstance3D
var _material: ShaderMaterial
var _model: Node3D
var _leap: Tween


func _ready() -> void:
	# Stays where the scene puts it, but isn't part of the spot an elf's outline goes round.
	top_level = true
	sleep()


## Starts it circling, for a day it's one of the jobs of.
func wake() -> void:
	sleep()
	_make_shadow()
	_model = (load(MODEL) as PackedScene).instantiate() as Node3D
	_model.visible = false
	add_child(_model)
	visible = true
	set_physics_process(true)
	_shown = 1.0
	_circle_from_far_side()


## Gone, with nothing left of it.
func sleep() -> void:
	_state = State.ASLEEP
	visible = false
	set_physics_process(false)
	if _leap:
		_leap.kill()
	_leap = null
	for node: Node in [_shadow, _model]:
		if is_instance_valid(node):
			node.queue_free()
	_shadow = null
	_model = null
	_material = null


func state() -> State:
	return _state


## The shadow, or null while there's none.
func shadow() -> MeshInstance3D:
	return _shadow


## Where its middle is (world), on the water.
func swims_at() -> Vector3:
	return _shadow.global_position if _shadow else global_position


## True if it's circling and near enough to bite a bobber at [param at] (world).
func can_bite(at: Vector3) -> bool:
	if _state != State.CIRCLING:
		return false
	var offset := at - swims_at()
	return Vector2(offset.x, offset.z).length() <= bite_range


## It bites, and fights until get_away() or land().
func hook() -> void:
	_state = State.HOOKED
	_fight_time = 0.0


## How far off its place the bobber is pulled now (m).
func pull() -> Vector3:
	if _state != State.HOOKED:
		return Vector3.ZERO
	return Vector3(sin(_fight_time * 9.0), 0.0, sin(_fight_time * 6.3 + 0.6) * 0.8) * pull_distance


## If it's hooked, it lets go and is off, back in away_time. Otherwise nothing.
func get_away() -> void:
	if _state != State.HOOKED:
		return
	_state = State.AWAY
	_away_left = away_time


## Landed: it leaps out of the water at [param from] onto the bank at [param to] (world),
## flops there, then calls [param on_bank] and is gone for the day.
func land(from: Vector3, to: Vector3, on_bank: Callable) -> void:
	_state = State.LANDED
	_shadow.visible = false
	set_physics_process(false)
	var way := to - from
	# The model's nose is towards -X.
	var yaw := atan2(way.z, -way.x)
	var pose := func(t: float) -> void:
		var pitch := lerpf(-1.0, 0.7, t) * (1.0 - smoothstep(0.85, 1.0, t))
		_model.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch),
				from.lerp(to, t) + Vector3.UP * leap_height * 4.0 * t * (1.0 - t))
	pose.call(0.0)
	_model.visible = true
	_leap = create_tween()
	_leap.tween_method(pose, 0.0, 1.0, leap_time)
	_leap.tween_property(_model, ^"scale", Vector3(1.15, 0.7, 1.15), flop_time * 0.25)
	_leap.tween_property(_model, ^"scale", Vector3(0.95, 1.15, 0.95), flop_time * 0.4)
	_leap.tween_property(_model, ^"scale", Vector3.ONE, flop_time * 0.35)
	_leap.tween_callback(on_bank)
	_leap.tween_property(_model, ^"scale", Vector3.ONE * 0.01, 0.15)
	_leap.tween_callback(sleep)


func _physics_process(delta: float) -> void:
	_wag += TAU * delta * (wag_speed if _state == State.CIRCLING else fight_wag_speed)
	match _state:
		State.CIRCLING:
			_shown = move_toward(_shown, 1.0, delta / fade_time)
			_angle = fposmod(_angle + TAU * delta / round_time, TAU)
			_swim()
		State.HOOKED:
			_shown = move_toward(_shown, 1.0, delta / fade_time)
			_fight_time += delta
			_fight(delta)
		State.AWAY:
			_shown = move_toward(_shown, 0.0, delta / fade_time)
			# Turns tail and makes for the far side.
			if _shown > 0.0:
				_turn_to(0.0, delta * 8.0)
				_shadow.position.z -= delta * 2.0
			_away_left -= delta
			if _away_left <= 0.0:
				_circle_from_far_side()
	_show_shadow()


func _circle_from_far_side() -> void:
	_state = State.CIRCLING
	_angle = 0.0
	_swim()
	_show_shadow()


## Puts it where it is on its circle, nose first.
func _swim() -> void:
	_shadow.position = Vector3(sin(_angle), 0.0, -cos(_angle)) * circle_radius
	_shadow.rotation.y = -_angle - PI * 0.5
	_material.set_shader_parameter(&"curve", 1.0 / circle_radius)


## Its nose at the bobber, tail out over the pond, thrashing from side to side.
func _fight(delta: float) -> void:
	_material.set_shader_parameter(&"curve", 0.0)
	_turn_to(PI + sin(_fight_time * 5.0) * 0.45, delta * 10.0)
	var spot := get_parent() as FishingSpot
	if spot == null:
		return
	var nose := to_local(spot.bobber().to_global(pull()))
	var middle := nose + _shadow.basis.z * fish_length * 0.45
	middle.y = 0.0
	_shadow.position = _shadow.position.lerp(middle, minf(delta * 10.0, 1.0))


func _turn_to(angle: float, share: float) -> void:
	_shadow.rotation.y = lerp_angle(_shadow.rotation.y, angle, minf(share, 1.0))


func _show_shadow() -> void:
	_shadow.position.y = shadow_height
	_shadow.visible = _shown > 0.0
	_material.set_shader_parameter(&"strength", shadow_strength * _shown)
	_material.set_shader_parameter(&"wag", fposmod(_wag, TAU))


func _make_shadow() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"color", shadow_color)
	_material.set_shader_parameter(&"fish_length", fish_length)
	var sheet := PlaneMesh.new()
	# Room for the bend and the wag.
	sheet.size = Vector2(fish_length, fish_length * 1.2)
	_shadow = MeshInstance3D.new()
	_shadow.name = "Shadow"
	_shadow.mesh = sheet
	_shadow.material_override = _material
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)
