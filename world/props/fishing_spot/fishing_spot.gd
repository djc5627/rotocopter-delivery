class_name FishingSpot
extends Node3D
## A fishing spot on the pond's bank: a small rough jetty (JettyModel) with the team's one
## net, and the Net marker out over the water where it floats. The net is hauled by hand,
## until the team has the upgrade that has it fill by itself (fills_itself).
##
## A press of Use by an empty-handed elf in reach throws it in (ElfGather, throw_in()).
## Then each elf holding Use there hauls (haul()): a fish every haul_time, up to net_size, and
## more elves add up. Letting go keeps the fish and the progress. With fills_itself one also
## swims in every fish_time, whether or not anybody is there. Full, it keeps for
## full_time, thrashing for the last thrash_time of it. Then the fish are gone ("Got away!")
## and the empty net is back on the jetty.
##
## Grab pulls it in with at least one fish in it (ElfGrab, pull_in()): into the elf's arms,
## empty or on top of the items in them. What doesn't fit
## stays in the net, which stays out. Empty, it's back on the jetty.
##
## On the day of the BIG_FISH side job (set_todays_jobs()) the BigFish circles the pond, and
## bites the net as it passes, but only with an empty-handed elf in reach. Then a "!" pops up
## BigFish.big_presses times, with the net pulled about. Any elf there presses Use while it's
## up (press()): a press between two is "Too soon!", and none, or nobody left there, is "Got
## away!". No fish swim in meanwhile, and those in the net stay. Landed, it leaps onto the
## bank and turns into BigFish.catch_count items. Nothing here is random.
##
## The copter's horn can have it ready (make_ready(), from Day): the net is out and full.

## Where the net is: on the jetty, out in the water, out and full, or out with the big fish on.
enum State { IDLE, OUT, FULL, BIG_BITE }

## How wide the burst is as the horn makes it ready, in m, and its colour beside the gold: foam.
const READY_RADIUS := 1.5
const READY_COLOR := Color(0.95, 1.0, 1.0)

## What each fish in the net is (the fishbowl).
@export var item: DeliveryItem
## How close (flat, from this node's origin) an elf has to be to use the net, in m.
@export_range(0.1, 5.0, 0.05) var reach := 1.4
## Whether fish also swim in with nobody hauling, one every fish_time (an upgrade).
@export var fills_itself := false
## Seconds for each fish one elf hauls in. More elves add up.
@export_range(0.1, 60.0, 0.1) var haul_time := 3.0
## Seconds for each fish that swims in by itself. Only counts while fills_itself.
@export_range(0.1, 60.0, 0.1) var fish_time := 6.0
## How many fish the net holds.
@export_range(1, 10) var net_size := 3
## Seconds a full net keeps, and how many of those, at the end, it thrashes.
@export_range(0.1, 120.0, 0.5) var full_time := 14.0
@export_range(0.0, 120.0, 0.5) var thrash_time := 6.0
## How far the net bobs up and down, in m, and how fast (radians per s).
@export_range(0.0, 0.5, 0.01) var bob_height := 0.03
@export_range(0.0, 20.0, 0.1) var bob_speed := 3.0
## How far it dips under at the big fish's "!", in m.
@export_range(0.0, 0.5, 0.01) var dip_depth := 0.08
## Height of the popups over the net, in m, and their font size.
@export_range(0.0, 5.0, 0.05) var popup_height := 0.9
@export_range(8, 512) var popup_font_size := 64
## Height of the tip of its bubble (StationBubbles) over the net, in m.
@export_range(0.0, 5.0, 0.05) var bubble_height := 0.5
## How high the net hops as the horn makes it ready, in m, and for how many seconds.
@export_range(0.0, 2.0, 0.05) var ready_hop := 0.55
@export_range(0.05, 2.0, 0.05) var ready_hop_time := 0.5
## Colour of "Too soon!" and "Got away!".
@export var miss_color := Color(0.7, 0.7, 0.72)

var _state := State.IDLE
## The fish in the net.
var _count := 0
## How near the next one is, 0 to 1.
var _progress := 0.0
## Seconds left before a full net's fish are gone.
var _full_left := 0.0
## Seconds since the net was thrown in, for the bob.
var _bob_time := 0.0
## Seconds left of its hop.
var _hop_left := 0.0
## The big fish's "!" is up, how many have been pressed, and seconds until it goes or the
## next comes.
var _big_alert_up := false
var _big_presses_done := 0
var _big_time_left := 0.0

@onready var _net: Node3D = $Net
@onready var _model: NetModel = $Net/Model
@onready var _alert: Label3D = $Net/Alert
@onready var _jetty: JettyModel = $Jetty
@onready var _big_fish: BigFish = $BigFish
## The "!" as the scene has it.
@onready var _alert_size: float = _alert.pixel_size


func _ready() -> void:
	add_to_group(&"fishing_spots")
	add_to_group(&"stations")
	add_to_group(SideJob.PLACES)
	_show_net()


func _physics_process(delta: float) -> void:
	if _state != State.IDLE:
		_bob_time += delta
	_hop_left = maxf(_hop_left - delta, 0.0)
	if (_state == State.OUT or _state == State.FULL) and _big_fish.can_bite(_net.global_position) and _has_hands():
		_state = State.BIG_BITE
		_big_presses_done = 0
		_big_fish.hook()
		_show_big_alert()
	match _state:
		State.OUT:
			if fills_itself:
				_swim_in(delta / fish_time)
		State.FULL:
			var was_thrashing := is_thrashing()
			_full_left -= delta
			if _full_left <= 0.0:
				_popup("Got away!", miss_color)
				_put_back()
			elif is_thrashing() and not was_thrashing:
				Sfx.play(&"fish_bite")
		State.BIG_BITE:
			_big_time_left -= delta
			if not _has_hands() or (_big_time_left <= 0.0 and _big_alert_up):
				_popup("Got away!", miss_color)
				_lose_big_fish()
			elif _big_time_left <= 0.0:
				_show_big_alert()
	_show_net()


## The day's side jobs (see SideJob.PLACES): the big fish is only here if it's one.
func set_todays_jobs(jobs: Array[StringName]) -> void:
	if SideJob.BIG_FISH in jobs:
		_big_fish.wake()
	else:
		_big_fish.sleep()


## The big fish, asleep on any day but its own.
func big_fish() -> BigFish:
	return _big_fish


func state() -> State:
	return _state


## How many fish are in the net.
func count() -> int:
	return _count


## How near the next fish is, 0 to 1. 0 with the net full or on the jetty.
func progress() -> float:
	return _progress


## How much of a full net's time is left, 1 to 0. 0 while it isn't full.
func keeps_share() -> float:
	return _full_left / full_time if is_full() else 0.0


func is_full() -> bool:
	return _state != State.IDLE and _count >= net_size


## True while the net is full and its fish are about to be gone.
func is_thrashing() -> bool:
	return _state == State.FULL and _full_left <= thrash_time


## For its bubble (StationBubbles): what the net gets, how much it has and can hold, how near
## the next one is or how much of a full net's time is left, and where. None on the jetty,
## nor with the big fish on, whose "!" is there.
func station_item() -> DeliveryItem:
	return item


func station_count() -> int:
	return _count


func station_size() -> int:
	return net_size


func station_progress() -> float:
	return keeps_share() if is_full() else _progress


func station_mood() -> StationBubbles.Mood:
	if _state == State.OUT:
		return StationBubbles.Mood.WORKING
	if _state == State.FULL:
		return StationBubbles.Mood.ALARM if is_thrashing() else StationBubbles.Mood.FULL
	return StationBubbles.Mood.HIDDEN


func station_at() -> Vector3:
	return _net.global_position + Vector3.UP * bubble_height


## The marker where the net floats.
func net() -> Node3D:
	return _net


## True if [param elf] is within reach (flat).
func in_reach(elf: Node3D) -> bool:
	var offset := elf.global_position - global_position
	return Vector2(offset.x, offset.z).length() <= reach


## True if Use does something here for [param elf], empty-handed and in reach: there's a net
## to throw in, to haul or with the big fish on.
func can_use(elf: Elf) -> bool:
	return item != null and _state != State.FULL and not elf.is_carrying() and in_reach(elf)


## True while the big fish is on and [param elf]'s presses are for it.
func can_fight(elf: Elf) -> bool:
	return _state == State.BIG_BITE and can_use(elf)


## A press of Use by [param elf] (see can_use): throws the net in, or is one for the big
## fish. With the net out it does nothing by itself: holding on hauls (haul()).
func press(elf: Elf) -> void:
	if not can_use(elf):
		return
	if _state == State.IDLE:
		throw_in()
	elif _state == State.BIG_BITE:
		_press_big_fish(elf)


## Throws the net in, if it's on the jetty.
func throw_in() -> void:
	if _state != State.IDLE:
		return
	_state = State.OUT
	_bob_time = 0.0
	Sfx.play(&"fish_cast")
	_show_net()


## One frame of an elf hauling, on top of any others and of what swims in by itself.
func haul(delta: float) -> void:
	if _state == State.OUT:
		_swim_in(delta / haul_time)


## True if [param elf]'s Grab would pull the net in: there's a fish in it, and it's in reach,
## empty-handed, or with items and room for one more.
func can_pull_in(elf: Elf) -> bool:
	if _count == 0 or (_state != State.OUT and _state != State.FULL) or not in_reach(elf):
		return false
	return not elf.is_carrying() or elf.can_stack_item()


## Pulls the net in for [param elf] (see can_pull_in): as many fish as fit go in its arms.
## Any left stay in the net, which stays out.
func pull_in(elf: Elf) -> void:
	if not can_pull_in(elf):
		return
	while _count > 0 and elf.take_new_item(item, _net.global_position):
		_count -= 1
	if _count == 0:
		_put_back()
	else:
		_state = State.OUT
		_full_left = 0.0
	_show_net()


## The horn's "Everything's ready": the net is out and full, wherever it was, and keeps for
## full_time from now. Nothing with the big fish on.
func make_ready() -> void:
	if _state == State.BIG_BITE or item == null:
		return
	if _state == State.IDLE:
		_bob_time = 0.0
	_state = State.FULL
	_count = net_size
	_progress = 0.0
	_full_left = full_time
	_hop_left = ready_hop_time
	_show_net()
	ReadyBurst.spawn(get_parent(), _net.global_position, READY_RADIUS, READY_COLOR, 14)


## [param share] of a fish more towards the next one, and maybe that one in.
func _swim_in(share: float) -> void:
	_progress += share
	if _progress < 1.0:
		return
	_progress = 0.0
	_count += 1
	Sfx.play(&"fish_bite")
	if _count >= net_size:
		_state = State.FULL
		_full_left = full_time


## The net, empty, is back on the jetty.
func _put_back() -> void:
	_state = State.IDLE
	_count = 0
	_progress = 0.0
	_full_left = 0.0


## True if there's an empty-handed elf in reach, on its feet.
func _has_hands() -> bool:
	return get_tree().get_nodes_in_group(&"players").any(func(node: Node) -> bool:
			var elf := node as Elf
			return elf != null and not elf.is_carrying() and not elf.hearts().is_knocked_out() and in_reach(elf))


func _press_big_fish(elf: Elf) -> void:
	if not _big_alert_up:
		_popup("Too soon!", miss_color)
		_lose_big_fish()
		return
	_big_presses_done += 1
	_big_alert_up = false
	_big_time_left = _big_fish.press_gap
	if _big_presses_done >= _big_fish.big_presses:
		_land_big_fish(elf)


func _show_big_alert() -> void:
	_big_alert_up = true
	_big_time_left = _big_fish.press_window
	Sfx.play(&"fish_bite")


## The big fish leaps to where an ordinary catch lands, and its items drop there. The star
## is won now, as the day may end while it's in the air.
func _land_big_fish(elf: Elf) -> void:
	var land := Gathered.beside(elf, global_position)
	land.y = elf.global_position.y
	_big_fish.land(_net.global_position, land, _drop_big_catch.bind(elf.get_parent(), land))
	get_tree().call_group(SideJob.GROUP, &"win", SideJob.BIG_FISH, _net.global_position)
	_lose_big_fish()


func _drop_big_catch(parent: Node, land: Vector3) -> void:
	_popup("Caught!", item.color, land)
	for i in _big_fish.catch_count:
		# Each finds a free spot beside the ones before it.
		Gathered.drop(parent, item, land + Vector3.UP * 0.4, land)


## The fight is over: the net goes on as it was before it.
func _lose_big_fish() -> void:
	# Still on the line: it's off.
	_big_fish.get_away()
	_big_alert_up = false
	_state = State.FULL if _count >= net_size else State.OUT


## Shows the net out in the water (bobbing gently, and pulled about by the big fish) or on
## the jetty, and the big fish's "!".
func _show_net() -> void:
	if _model == null:
		return
	var out := _state != State.IDLE
	_model.visible = out
	_alert.visible = _big_alert_up
	_alert.pixel_size = _alert_size * (_big_alert_size() if _big_alert_up else 1.0)
	_model.position = _big_fish.pull()
	if _big_alert_up:
		_model.position.y = -dip_depth
	elif out:
		_model.position.y = sin(_bob_time * bob_speed) * bob_height \
				+ ready_hop * sin(PI * _hop_left / ready_hop_time)
	_model.show_fish(_count, is_thrashing())
	_jetty.show_net(out, _model.tied_at())


## How big the big fish's "!" is, times the scene's: each pops out past its size and back.
func _big_alert_size() -> float:
	var age := _big_fish.press_window - _big_time_left
	return _big_fish.alert_scale * (1.0 + 0.4 * sin(PI * clampf(age / 0.18, 0.0, 1.0)))


## Over the net, or over [param at] (world) if it's given.
func _popup(text: String, color: Color, at := Vector3.INF) -> void:
	var over := at if at.is_finite() else _net.global_position
	FloatingText.spawn(self, text, over + Vector3.UP * popup_height, color, popup_font_size)
