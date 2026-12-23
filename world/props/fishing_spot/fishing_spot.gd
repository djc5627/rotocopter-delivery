class_name FishingSpot
extends Node3D
## A fishing spot on the pond's bank: a small rough jetty (JettyModel) with a rod
## propped up on it, and a Bobber marker out over the water. One elf at a time fishes here with a
## one-button timing game, and a catch goes into a box nearby or onto the bank
## (Gathered.give).
##
## The elf's side (ElfGather) starts a round and feeds it: an empty-handed
## elf within reach (flat, from this node's origin)
## holds the button for cast_time (a ProgressRing over the spot fills), then
## the bobber lands at Bobber. After a random wait between bite_min and
## bite_max it dips and a "!" pops over it: the elf has bite_window to press.
## A press in the window catches one item ("Caught!"); a press before it reels
## in empty ("Too soon!"); no press lets it go ("Got away!"). Letting go
## mid-cast, walking out of reach or picking something up
## cancels it with no popup (ElfGather calls cancel()).
##
## The spot is busy (fisher() not null) from the start of the cast until the
## round ends. With no line out, the bobber hangs from the tip of the rod. The wait comes from the spot's own RandomNumberGenerator, so
## fishing never shifts the level's other random rolls.

## Where a round is.
enum Phase { IDLE, CASTING, WAITING, BITE }

## The item a catch gives (the fishbowl).
@export var item: DeliveryItem
## How close (flat, from this node's origin) an elf has to be to fish, in m.
@export_range(0.1, 5.0, 0.05) var reach := 1.4
## Seconds of holding the button to cast.
@export_range(0.05, 5.0, 0.05) var cast_time := 0.5
## Shortest and longest wait for a bite after the bobber lands, in s.
@export_range(0.0, 30.0, 0.1) var bite_min := 2.0
@export_range(0.0, 30.0, 0.1) var bite_max := 5.0
## Seconds the elf has to press once the bobber dips.
@export_range(0.05, 5.0, 0.05) var bite_window := 0.6
## Height of the cast ring over the spot's origin, in m.
@export_range(0.0, 5.0, 0.05) var cast_ring_height := 1.2
## How far the bobber bobs up and down while waiting, in m, and how fast
## (radians per s).
@export_range(0.0, 0.5, 0.01) var bob_height := 0.03
@export_range(0.0, 20.0, 0.1) var bob_speed := 3.0
## How far the bobber dips under at a bite, in m.
@export_range(0.0, 0.5, 0.01) var dip_depth := 0.08
## Height of the popups over the bobber, in m, and their font size.
@export_range(0.0, 5.0, 0.05) var popup_height := 0.9
@export_range(8, 512) var popup_font_size := 64
## Colour of "Too soon!" and "Got away!".
@export var miss_color := Color(0.7, 0.7, 0.72)

var _phase := Phase.IDLE
var _fisher: Elf
## Cast progress, 0 to 1.
var _progress := 0.0
## Seconds left of the wait (WAITING) or of the bite window (BITE).
var _time_left := 0.0
## Seconds since the bobber landed, for the bob.
var _bob_time := 0.0
var _rng := RandomNumberGenerator.new()
var _ring: ProgressRing

@onready var _bobber: Node3D = $Bobber
@onready var _ball: Node3D = $Bobber/Ball
@onready var _alert: Label3D = $Bobber/Alert
@onready var _jetty: JettyModel = $Jetty


func _ready() -> void:
	add_to_group(&"fishing_spots")
	# Its own generator, seeded from the OS: the global one is never touched.
	_rng.randomize()
	_ring = ProgressRing.new()
	_ring.name = "CastRing"
	_ring.height = cast_ring_height
	add_child(_ring)
	_show_bobber()


func _physics_process(delta: float) -> void:
	match _phase:
		Phase.WAITING:
			_bob_time += delta
			_time_left -= delta
			if _time_left <= 0.0:
				_phase = Phase.BITE
				Sfx.play(&"fish_bite")
				_time_left = bite_window
		Phase.BITE:
			_time_left -= delta
			if _time_left <= 0.0:
				_popup("Got away!", miss_color)
				_end()
	_show_bobber()


## Where the round is now.
func phase() -> Phase:
	return _phase


## The elf fishing here now, or null when the spot is free.
func fisher() -> Elf:
	return _fisher if is_instance_valid(_fisher) else null


## True while an elf is fishing here (from the start of the cast to the end).
func is_busy() -> bool:
	return fisher() != null


## Cast progress, 0 to 1 (0 when not casting).
func cast_progress() -> float:
	return _progress if _phase == Phase.CASTING else 0.0


## The cast ring over the spot.
func cast_ring() -> ProgressRing:
	return _ring


## The Bobber marker the bobber lands at.
func bobber() -> Node3D:
	return _bobber


## True if [param elf] is within reach (flat).
func in_reach(elf: Node3D) -> bool:
	var offset := elf.global_position - global_position
	return Vector2(offset.x, offset.z).length() <= reach


## True if [param elf] could start a cast here: the spot has an item and is
## free, and the elf is empty-handed and in reach.
func can_cast(elf: Elf) -> bool:
	return item != null and not is_busy() and not elf.is_carrying() \
			and in_reach(elf)


## Starts [param elf]'s cast (see can_cast). Returns whether it started.
func begin(elf: Elf) -> bool:
	if not can_cast(elf):
		return false
	_fisher = elf
	_phase = Phase.CASTING
	_progress = 0.0
	return true


## One frame of the cast hold: fills the ring over cast_time, then lands the
## bobber and starts the wait.
func cast_tick(delta: float) -> void:
	if _phase != Phase.CASTING:
		return
	_progress += delta / cast_time
	if _progress < 1.0:
		_ring.set_progress(_progress, self)
		return
	_progress = 0.0
	_ring.set_progress(0.0)
	_phase = Phase.WAITING
	# Rolled even when bite_min == bite_max, always from the spot's own RNG.
	_time_left = _rng.randf_range(bite_min, maxf(bite_min, bite_max))
	_bob_time = 0.0
	_show_bobber()
	Sfx.play(&"fish_cast")


## The fisher's press after the cast: in the bite window it catches one item
## ("Caught!"); during the wait it reels in empty ("Too soon!"). Either way
## the spot is free again.
func reel_in() -> void:
	if _phase == Phase.BITE:
		if is_instance_valid(_fisher):
			# Out of the water at the bobber, but onto the bank beside the spot.
			Gathered.give(_fisher, item, _bobber.global_position, 0.0,
					Gathered.beside(_fisher, global_position))
			_popup("Caught!", item.color)
		_end()
	elif _phase == Phase.WAITING:
		_popup("Too soon!", miss_color)
		_end()


## Ends the round with no popup.
func cancel() -> void:
	_end()


func _end() -> void:
	_phase = Phase.IDLE
	_fisher = null
	_progress = 0.0
	_time_left = 0.0
	if _ring:
		_ring.set_progress(0.0)
	_show_bobber()


## Shows the ball while the bobber is out (bobbing gently, dipped during a
## bite) and the "!" during a bite, with the rod's line to wherever it is.
func _show_bobber() -> void:
	if _ball == null:
		return
	var out := _phase == Phase.WAITING or _phase == Phase.BITE
	_ball.visible = out
	_alert.visible = _phase == Phase.BITE
	if _phase == Phase.BITE:
		_ball.position.y = -dip_depth
	elif out:
		_ball.position.y = sin(_bob_time * bob_speed) * bob_height
	else:
		_ball.position.y = 0.0
	_jetty.show_line(out, _ball.global_position)


func _popup(text: String, color: Color) -> void:
	FloatingText.spawn(self, text, _bobber.global_position + Vector3.UP * popup_height,
			color, popup_font_size)
