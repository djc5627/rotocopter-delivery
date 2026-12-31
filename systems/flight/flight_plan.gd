class_name FlightPlan
extends RefCounted
## The rules of the flight that ends a won week, with nothing drawn: how far the copter gets,
## how it lands, and what happens when.
##
## Made from the run's parts and the lengths of the phases, and never changed after. The
## parts alone decide the miles: MILES_FINE for each fine one and MILES_SCRAP for any other.
## A missing one counts as scrap.
##
## The time t runs from the start of the takeoff to the end of the map, through each Phase
## in turn. Each part has one of its own, always in the order of the CopterBook, not the
## order the week offered them in (RunState.part_order).

## What's playing, in order. The four between the takeoff and the landing are the parts'.
enum Phase { TAKEOFF, WHEELS, ENGINE, PROPELLER, HORN, LANDING, MAP }
## How the copter comes down (landing()).
enum Landing { SOFT, BOUNCY, CRASH }

const MILES_FINE := 25
const MILES_SCRAP := 10

## What each part's moment says: the scrap one's, then the fine one's.
const CAPTIONS := {
	&"wheels": ["The barrel lids clatter over the treetops", "The wheels skip off the treetops"],
	&"engine": ["The kettle boils over and cuts out", "The engine hums along"],
	&"propeller": ["The umbrella flips inside out", "A loop, just because it can"],
	&"horn": ["The cowbell attracts pesky birds", "One honk and the birds scatter"],
}
## What the map says of the flight, by fine parts, from none.
const VERDICTS: Array[String] = [
	"A kettle, an umbrella and a lot of hope.",
	"More of a long fall.",
	"It flew! In places.",
	"Flew beautifully. Mostly.",
	"Flew like a dream!",
]

## How far the whole flight goes.
var miles := 0

## Whether each part is fine, in the order of their moments.
var _fine: Array[bool] = []
## How long each Phase is (s).
var _lengths: Array[float] = []


## [param parts] is as RunState.parts has them; the rest are the lengths in s,
## [param moment_time] for each part's moment.
func _init(parts: Dictionary[StringName, int], takeoff_time := 4.0, moment_time := 4.0,
		landing_time := 6.0, map_time := 3.0) -> void:
	_lengths = [takeoff_time]
	for part in CopterBook.book().parts:
		var fine: bool = parts.get(part.id, RunState.PART_NONE) == RunState.PART_FINE
		_fine.append(fine)
		miles += _miles_of(fine)
		_lengths.append(moment_time)
	_lengths.append(landing_time)
	_lengths.append(map_time)


## How many of the parts are fine.
func fine_count() -> int:
	return _fine.count(true)


## Whether the part [param id] is fine. A missing one isn't.
func is_fine(id: StringName) -> bool:
	return _fine[_index_of(id)]


## How the copter comes down: softly with every part fine, bouncing with two or three, and
## crashing with fewer.
func landing() -> Landing:
	var count := fine_count()
	if count == _fine.size():
		return Landing.SOFT
	return Landing.BOUNCY if count >= 2 else Landing.CRASH


## What's playing [param t] seconds in: the takeoff before the start, and the map from its
## start on, however late.
func phase_at(t: float) -> Phase:
	for phase: Phase in Phase.values():
		if t < start_of(phase) + _lengths[phase]:
			return phase
	return Phase.MAP


## How much of its phase has gone [param t] seconds in, 0 to 1.
func share_at(t: float) -> float:
	var phase := phase_at(t)
	var length_of := _lengths[phase]
	return clampf((t - start_of(phase)) / length_of, 0.0, 1.0) if length_of > 0.0 else 1.0


## When [param phase] starts (s).
func start_of(phase: Phase) -> float:
	var start := 0.0
	for before in phase:
		start += _lengths[before]
	return start


## How far the copter has got [param t] seconds in: none in the takeoff, then each part's
## miles evenly through its moment, and all of them from the landing on.
func miles_at(t: float) -> float:
	var phase := phase_at(t)
	if phase >= Phase.LANDING:
		return miles
	if phase == Phase.TAKEOFF:
		return 0.0
	var moment := phase - Phase.WHEELS
	var flown := 0.0
	for i in moment:
		flown += _miles_of(_fine[i])
	return flown + _miles_of(_fine[moment]) * share_at(t)


## What the moment of the part [param id] says.
func caption(id: StringName) -> String:
	return CAPTIONS[id][1 if is_fine(id) else 0]


## What the map says of the flight.
func verdict() -> String:
	return VERDICTS[fine_count()]


## The whole of it, from the takeoff to the end of the map (s).
func length() -> float:
	return start_of(Phase.MAP) + _lengths[Phase.MAP]


func _index_of(id: StringName) -> int:
	return CopterBook.book().parts.find_custom(func(part: CopterPart) -> bool: return part.id == id)


static func _miles_of(fine: bool) -> int:
	return MILES_FINE if fine else MILES_SCRAP
