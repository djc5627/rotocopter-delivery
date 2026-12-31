class_name ElfWound
extends Node
## Being wound up by a hand-over, with the copter's part "Wind up" (Elf.winds_up).
##
## The elf that gives a package to a customer (Elf.package_handed_over), posts one in a mailbox
## (package_mailed) or puts boxes in a crate (boxes_put_in) by hand is wound up for wound_time.
## Another hand-over starts that again and never adds to it, so it doesn't matter how many one
## press gives. A throw, or a box that hops into a crate off the ground, winds nobody up.
##
## Meanwhile it walks speed_scale() times as fast whatever it carries (Elf.top_speed(), which
## also has the limit), and hauls the net, harvests (ElfGather), boxes up piles (ElfPack) and
## chops (ElfChop, a hit counts for more but the dial keeps its beat) work_scale() times as fast.
## Not the bell.
##
## It ends when the time is up, when the elf is knocked out (Elf.go_down) and when winds_up
## goes off. A hit that leaves it standing doesn't end it.
##
## A gold key turns in its back, slower and slower, and wobbles for the last warn_time. It's
## under the Visual, so it leans, hops, glows, blinks and hides with the elf. It's only made
## the first time, and isn't in elf.tscn: the copter's crew (ElfFigure) is made from that.
##
## A child of the Elf (node "Wound"), whose _physics_process calls update() each frame before
## its buttons act.

const KEY_SCENE := "res://entities/elf/wind_up_key.tscn"
## The key is never quite flat: a model with no size at all can't be drawn.
const SMALLEST := 0.01

## Seconds a hand-over winds it up for.
@export_range(0.1, 60.0, 0.1) var wound_time := 8.0
## How many times as fast it walks meanwhile, up to Elf.fastest_speed.
@export_range(1.0, 5.0, 0.05) var wound_speed_scale := 1.6
## How many times as fast it hauls, harvests and boxes up, and as much a hit on a tree counts.
@export_range(1.0, 5.0, 0.05) var wound_work_scale := 2.0

@export_group("Key")
## Where the key goes into its back (m, in the Visual's space), and how far its shaft points up
## from straight back (degrees).
@export var key_at := Vector3(0.0, 0.62, 0.24)
@export_range(-90.0, 90.0, 1.0) var key_tilt := 20.0
## How fast it turns, in turns a second: just wound up, and as the time runs out.
@export_range(0.0, 10.0, 0.05) var key_turns := 1.6
@export_range(0.0, 10.0, 0.05) var key_turns_end := 0.25
## Seconds before the end from which it wobbles, how far (degrees) and how many times a second.
@export_range(0.0, 10.0, 0.1) var warn_time := 1.5
@export_range(0.0, 45.0, 0.5) var wobble_degrees := 9.0
@export_range(0.0, 20.0, 0.1) var wobble_rate := 4.0
## Seconds it takes to pop out, and how much too big it gets on the way (1 is not at all).
@export_range(0.01, 2.0, 0.01) var pop_time := 0.22
@export_range(1.0, 3.0, 0.05) var pop_size := 1.35
## Seconds it takes to go.
@export_range(0.01, 2.0, 0.01) var gone_time := 0.12

## Seconds left wound up.
var _left := 0.0
## Stands in the back, tilted. The key turns in it.
var _mount: Node3D
var _key: Node3D
## Seconds into popping out.
var _popping := 0.0
var _wobble_age := 0.0
## The physics frame of the last hand-over that counted.
var _wound_on := -1


func _ready() -> void:
	var elf := _elf()
	elf.package_handed_over.connect(wind.unbind(2))
	elf.package_mailed.connect(wind.unbind(2))
	elf.boxes_put_in.connect(wind.unbind(1))


## Winds it up for wound_time from now. Nothing without the part, or while it's knocked out.
func wind() -> void:
	if not _elf().winds_up or _elf().hearts().is_knocked_out():
		return
	_left = wound_time
	# One press can give several.
	var now := Engine.get_physics_frames()
	if now == _wound_on:
		return
	_wound_on = now
	_pop_key()
	# A stand-in, until one is picked.
	Sfx.play(&"umbrella_flip")


## Not wound up any more.
func stop() -> void:
	_left = 0.0


## One frame of it running down (called by the elf).
func update(delta: float) -> void:
	_left = maxf(_left - delta, 0.0) if _elf().winds_up else 0.0


func is_wound() -> bool:
	return time_left() > 0.0


## Seconds it stays wound up for, 0 if it isn't.
func time_left() -> float:
	return _left if _elf().winds_up else 0.0


## How much of wound_time is left, 1 to 0.
func share() -> float:
	return clampf(time_left() / maxf(wound_time, 0.001), 0.0, 1.0)


## How many times as fast as usual it walks now.
func speed_scale() -> float:
	return wound_speed_scale if is_wound() else 1.0


## How many times as fast as usual it works now.
func work_scale() -> float:
	return wound_work_scale if is_wound() else 1.0


## The key in its back, or null if there's none to see.
func key() -> Node3D:
	return _key if _mount and _mount.visible else null


func _process(delta: float) -> void:
	if _mount == null or not _mount.visible:
		return
	if not is_wound():
		var size := _mount.scale.x - delta / gone_time
		_mount.visible = size > SMALLEST
		_mount.scale = Vector3.ONE * maxf(size, SMALLEST)
		return
	_popping = minf(_popping + delta, pop_time)
	_mount.scale = Vector3.ONE * maxf(_popped(_popping / pop_time), SMALLEST)
	_key.rotate_y(TAU * lerpf(key_turns_end, key_turns, share()) * delta)
	var wobble := 0.0
	if time_left() < warn_time:
		_wobble_age += delta
		wobble = sin(_wobble_age * wobble_rate * TAU) * wobble_degrees
	else:
		_wobble_age = 0.0
	_mount.rotation_degrees = Vector3(90.0 - key_tilt, 0.0, wobble)


## How big the key is [param share_done] (0 to 1) of the way through popping out: from nothing past
## its size and back.
func _popped(share_done: float) -> float:
	if share_done < 0.6:
		return share_done / 0.6 * pop_size
	return lerpf(pop_size, 1.0, (share_done - 0.6) / 0.4)


## Out it comes. One that's out already only swells and settles again.
func _pop_key() -> void:
	if _mount == null:
		_mount = Node3D.new()
		_mount.name = "WindUpKeyMount"
		_mount.position = key_at
		_mount.rotation_degrees.x = 90.0 - key_tilt
		_key = (load(KEY_SCENE) as PackedScene).instantiate() as Node3D
		_mount.add_child(_key)
		_elf().visual().add_child(_mount)
		_mount.visible = false
	_popping = pop_time * 0.4 if _mount.visible else 0.0
	if not _mount.visible:
		_mount.scale = Vector3.ONE * SMALLEST
	_mount.visible = true


func _elf() -> Elf:
	return get_parent() as Elf
