class_name FishingSpot
extends Node3D
## A fishing spot on the pond's bank: a small rough jetty (JettyModel) with a rod
## propped up on it, and a Bobber marker out over the water. One elf at a time fishes here with a
## one-button timing game, and a catch lands on the bank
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
##
## On the day of the BIG_FISH side job (set_todays_jobs()) the BigFish circles the pond, and
## bites a waiting bobber it passes. Then the "!" pops up BigFish.big_presses times, bigger,
## with the bobber pulled about. Each has to be pressed while it's up: a press between two is
## "Too soon!", and none is "Got away!". The round ending in any other way loses it too, until
## it comes back. Landed, it leaps onto the bank and turns into BigFish.catch_count items.

## Where a round is. BIG_BITE: the big fish is on, with its "!" up or about to be.
enum Phase { IDLE, CASTING, WAITING, BITE, BIG_BITE }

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
## Seconds left of the wait (WAITING), of the bite window (BITE), or until the big fish's
## "!" goes or the next comes (BIG_BITE).
var _time_left := 0.0
## Seconds since the bobber landed, for the bob.
var _bob_time := 0.0
var _rng := RandomNumberGenerator.new()
var _ring: ProgressRing
## The big fish's "!" is up, and how many have been pressed.
var _big_alert_up := false
var _big_presses_done := 0

@onready var _bobber: Node3D = $Bobber
@onready var _ball: Node3D = $Bobber/Ball
@onready var _alert: Label3D = $Bobber/Alert
@onready var _jetty: JettyModel = $Jetty
@onready var _big_fish: BigFish = $BigFish
## The "!" as the scene has it, for an ordinary bite.
@onready var _alert_size: float = _alert.pixel_size


func _ready() -> void:
	add_to_group(&"fishing_spots")
	add_to_group(SideJob.PLACES)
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
			if _big_fish.can_bite(_bobber.global_position):
				_phase = Phase.BIG_BITE
				_big_presses_done = 0
				_big_fish.hook()
				_show_big_alert()
			elif _time_left <= 0.0:
				_phase = Phase.BITE
				Sfx.play(&"fish_bite")
				_time_left = bite_window
		Phase.BITE:
			_time_left -= delta
			if _time_left <= 0.0:
				_popup("Got away!", miss_color)
				_end()
		Phase.BIG_BITE:
			_time_left -= delta
			if _time_left <= 0.0:
				if _big_alert_up:
					_popup("Got away!", miss_color)
					_end()
				else:
					_show_big_alert()
	_show_bobber()


## The day's side jobs (see SideJob.PLACES): the big fish is only here if it's one.
func set_todays_jobs(jobs: Array[StringName]) -> void:
	if SideJob.BIG_FISH in jobs:
		_big_fish.wake()
	else:
		_big_fish.sleep()


## The big fish, asleep on any day but its own.
func big_fish() -> BigFish:
	return _big_fish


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
## the spot is free again. With the big fish on, a press on its "!" goes on to the next, and
## the last lands it; a press between two loses it.
func reel_in() -> void:
	if _phase == Phase.BITE:
		if is_instance_valid(_fisher):
			# Out of the water at the bobber, but onto the bank beside the spot.
			Gathered.give(_fisher, item, _bobber.global_position, 0.0,
					Gathered.beside(_fisher, global_position))
			_popup("Caught!", item.color)
		_end()
	elif _phase == Phase.BIG_BITE and _big_alert_up:
		_big_presses_done += 1
		_big_alert_up = false
		_time_left = _big_fish.press_gap
		if _big_presses_done >= _big_fish.big_presses:
			_land_big_fish()
	elif _phase == Phase.WAITING or _phase == Phase.BIG_BITE:
		_popup("Too soon!", miss_color)
		_end()


## Ends the round with no popup.
func cancel() -> void:
	_end()


func _show_big_alert() -> void:
	_big_alert_up = true
	_time_left = _big_fish.press_window
	Sfx.play(&"fish_bite")


## The big fish leaps to where an ordinary catch lands, and its items drop there. The star
## is won now, as the day may end while it's in the air.
func _land_big_fish() -> void:
	if is_instance_valid(_fisher):
		var land := Gathered.beside(_fisher, global_position)
		land.y = _fisher.global_position.y
		_big_fish.land(_ball.global_position, land, _drop_big_catch.bind(_fisher.get_parent(), land))
		get_tree().call_group(SideJob.GROUP, &"win", SideJob.BIG_FISH, _bobber.global_position)
	_end()


func _drop_big_catch(parent: Node, land: Vector3) -> void:
	_popup("Caught!", item.color, land)
	for i in _big_fish.catch_count:
		# Each finds a free spot beside the ones before it.
		Gathered.drop(parent, item, land + Vector3.UP * 0.4, land)


func _end() -> void:
	# Still on the line: it's off.
	_big_fish.get_away()
	_phase = Phase.IDLE
	_fisher = null
	_progress = 0.0
	_time_left = 0.0
	_big_alert_up = false
	if _ring:
		_ring.set_progress(0.0)
	_show_bobber()


## Shows the ball while the bobber is out (bobbing gently, dipped during a
## bite, and pulled about by the big fish) and the "!" during a bite, with the rod's line to wherever it is.
func _show_bobber() -> void:
	if _ball == null:
		return
	var out := _phase == Phase.WAITING or _phase == Phase.BITE or _phase == Phase.BIG_BITE
	_ball.visible = out
	_alert.visible = _phase == Phase.BITE or _big_alert_up
	_alert.pixel_size = _alert_size * (_big_alert_size() if _big_alert_up else 1.0)
	_ball.position = _big_fish.pull()
	if _phase == Phase.BITE or _big_alert_up:
		_ball.position.y = -dip_depth
	elif out:
		_ball.position.y = sin(_bob_time * bob_speed) * bob_height
	_jetty.show_line(out, _ball.global_position)


## How big the big fish's "!" is, times an ordinary one: each pops out past its size and back.
func _big_alert_size() -> float:
	var age := _big_fish.press_window - _time_left
	return _big_fish.alert_scale * (1.0 + 0.4 * sin(PI * clampf(age / 0.18, 0.0, 1.0)))


## Over the bobber, or over [param at] (world) if it's given.
func _popup(text: String, color: Color, at := Vector3.INF) -> void:
	var over := at if at.is_finite() else _bobber.global_position
	FloatingText.spawn(self, text, over + Vector3.UP * popup_height, color, popup_font_size)
