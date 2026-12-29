class_name WoodChips
extends Node3D
## The chips a strong whack knocks out of a tree: a dozen flat bits of fresh wood that fly
## up and out from the cut, spinning, fall, and shrink away as they land. Frees itself.
##
## Like SmokeBurst, it isn't a ToyModel, since each chip moves by itself, and nothing about
## it is random.

const COUNT := 12
const COLOR := Color(0.98, 0.82, 0.56)
## A chip, in m, and how much smaller the smallest is.
const SIZE := Vector3(0.24, 0.07, 0.15)
const SMALLEST := 0.55
## Seconds until they're gone, and the share of it they shrink for.
const TIME := 0.7
const SHRINK := 0.3
## How fast they go out and up (m/s, the slowest and the fastest), and fall (m/s²).
const OUT := Vector2(1.8, 3.8)
const UP := Vector2(2.4, 5.0)
const FALL := 11.0
## How far to each side of the way to the elf they fan out, in radians.
const FAN := 2.6
## Turns a second.
const SPIN := 2.5

var _chips: Array[ToyPart] = []
var _speeds: Array[Vector3] = []
var _sizes: Array[float] = []
var _age := 0.0


## Adds a burst of them to [param parent] at [param at] (world), most of them going
## [param toward] (world, flat, 1 long).
static func spawn(parent: Node, at: Vector3, toward: Vector3) -> WoodChips:
	var burst := WoodChips.new()
	for i in COUNT:
		var chip := ToyPart.box(SIZE, COLOR, Vector3.ZERO, Vector3.ZERO, 0.02, 0.1)
		chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		burst.add_child(chip)
		burst._chips.append(chip)
		# Evenly round the fan, and unevenly fast, in steps that don't line up.
		var way := toward.rotated(Vector3.UP, lerpf(-FAN, FAN, (i + 0.5) / COUNT))
		burst._speeds.append(way * lerpf(OUT.x, OUT.y, fposmod(i * 0.618, 1.0))
				+ Vector3.UP * lerpf(UP.x, UP.y, fposmod(i * 0.382 + 0.3, 1.0)))
		burst._sizes.append(lerpf(SMALLEST, 1.0, fposmod(i * 0.271 + 0.5, 1.0)))
	parent.add_child(burst)
	burst.global_position = at + toward * 0.25
	burst._pose()
	return burst


func _process(delta: float) -> void:
	_age += delta
	if _age >= TIME:
		queue_free()
		return
	_pose()


func _pose() -> void:
	var size := clampf((1.0 - _age / TIME) / SHRINK, 0.01, 1.0)
	for i in _chips.size():
		var at := _speeds[i] * _age + Vector3.DOWN * FALL * 0.5 * _age * _age
		var axis := Vector3(sin(i * 2.4), 0.4, cos(i * 2.4)).normalized()
		_chips[i].transform = Transform3D(Basis(axis, i + TAU * SPIN * _age).scaled(Vector3.ONE * _sizes[i] * size), at)
