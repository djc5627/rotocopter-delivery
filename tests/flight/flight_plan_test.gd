extends GameTest
## FlightPlan, over all 16 sets of fine and scrap parts: 10 miles for a scrap part and 25 for
## a fine one, the landing and verdict each number of fine parts gets, and each part's
## caption. The miles never go down, stay 0 through the takeoff, go up evenly in each moment,
## and are exactly the total from the landing on. A missing part is the same as a scrap one.
## The phases follow each other in order, whatever RunState.part_order says, and their
## lengths add up. A plan keeps its parts when the run's change.

const ORDER: Array[StringName] = [&"wheels", &"engine", &"propeller", &"horn"]
const LANDINGS := [FlightPlan.Landing.CRASH, FlightPlan.Landing.CRASH, FlightPlan.Landing.BOUNCY,
		FlightPlan.Landing.BOUNCY, FlightPlan.Landing.SOFT]
const VERDICTS := ["A kettle, an umbrella and a lot of hope.", "More of a long fall.",
		"It flew! In places.", "Flew beautifully. Mostly.", "Flew like a dream!"]
const FINE_CAPTIONS := ["The wheels skip off the treetops", "The engine hums along",
		"A loop, just because it can", "One honk and the birds scatter"]
const SCRAP_CAPTIONS := ["The barrel lids clatter over the treetops", "The kettle boils over and cuts out",
		"The umbrella flips inside out", "The cowbell attracts pesky birds"]


func run() -> void:
	RunState.reset()
	for mask in 16:
		_test_parts(mask)
	_test_missing()
	_test_lengths()
	_test_own_parts()
	RunState.reset()


## The parts whose bit is set in [param mask] fine, the rest scrap.
func _parts(mask: int) -> Dictionary[StringName, int]:
	var parts: Dictionary[StringName, int] = {}
	for i in ORDER.size():
		parts[ORDER[i]] = RunState.PART_FINE if mask >> i & 1 else RunState.PART_SCRAP
	return parts


func _test_parts(mask: int) -> void:
	var plan := FlightPlan.new(_parts(mask))
	var worth: Array[int] = []
	var captions: Array[String] = []
	var said: Array[String] = []
	var miles := 0
	var count := 0
	for i in ORDER.size():
		var fine := mask >> i & 1 == 1
		worth.append(25 if fine else 10)
		miles += worth[i]
		count += 1 if fine else 0
		captions.append(FINE_CAPTIONS[i] if fine else SCRAP_CAPTIONS[i])
		said.append(plan.caption(ORDER[i]))
	var label := "%d fine (set %d)" % [count, mask]
	check("%s: the miles" % label, plan.miles == miles, "%d, wanted %d" % [plan.miles, miles])
	check("%s: the landing and the verdict" % label, plan.fine_count() == count
			and plan.landing() == LANDINGS[count] and plan.verdict() == VERDICTS[count],
			"%d fine, landing %d, %s" % [plan.fine_count(), plan.landing(), plan.verdict()])
	check("%s: the captions" % label, said == captions, str(said))

	var wrong := ""
	var before := 0.0
	for frame in ceili(plan.length() * FPS) + 10:
		var t := float(frame) / FPS
		var now := plan.miles_at(t)
		if now < before or now > miles:
			wrong += " %.2f at %.2f s after %.2f" % [now, t, before]
		before = now
	check("%s: the miles never go down or past the total" % label, wrong == "", wrong)
	var flown := 0
	for i in ORDER.size():
		var phase := (FlightPlan.Phase.WHEELS + i) as FlightPlan.Phase
		var start := plan.start_of(phase)
		var end := plan.start_of((phase + 1) as FlightPlan.Phase)
		check("%s: %s's miles go up evenly" % [label, ORDER[i]],
				is_equal_approx(plan.miles_at(start), flown)
				and is_equal_approx(plan.miles_at(lerpf(start, end, 0.25)), flown + worth[i] * 0.25)
				and is_equal_approx(plan.miles_at(lerpf(start, end, 0.75)), flown + worth[i] * 0.75),
				"%.2f, %.2f, %.2f" % [plan.miles_at(start), plan.miles_at(lerpf(start, end, 0.25)),
				plan.miles_at(lerpf(start, end, 0.75))])
		flown += worth[i]
	var landing := plan.start_of(FlightPlan.Phase.LANDING)
	check("%s: none in the takeoff, and exactly all from the landing on" % label,
			plan.miles_at(plan.start_of(FlightPlan.Phase.WHEELS) - 0.01) == 0.0
			and plan.miles_at(landing) == miles and plan.miles_at(plan.length() + 100.0) == miles,
			"%f at the landing" % plan.miles_at(landing))


func _test_missing() -> void:
	var none := FlightPlan.new({})
	check("no parts fly as four scrap ones", none.miles == 40 and none.fine_count() == 0
			and none.landing() == FlightPlan.Landing.CRASH and none.caption(&"engine") == SCRAP_CAPTIONS[1],
			"%d miles, %s" % [none.miles, none.caption(&"engine")])
	var one := FlightPlan.new({&"horn": RunState.PART_FINE})
	check("one fine part and three missing", one.miles == 55 and one.fine_count() == 1
			and one.is_fine(&"horn") and not one.is_fine(&"wheels"), "%d miles" % one.miles)


func _test_lengths() -> void:
	var ids: Array[StringName] = []
	for part in CopterBook.book().parts:
		ids.append(part.id)
	check("the copter book's order is the moments'", ids == ORDER, str(ids))
	check("the usual lengths are 29 s in all", is_equal_approx(FlightPlan.new({}).length(), 29.0),
			"%.2f" % FlightPlan.new({}).length())

	# Another order of offers, which mustn't matter.
	RunState.part_order = [&"horn", &"propeller", &"engine", &"wheels"]
	var plan := FlightPlan.new(_parts(1), 1.0, 2.0, 5.0, 7.0)
	var lengths := [1.0, 2.0, 2.0, 2.0, 2.0, 5.0, 7.0]
	var start := 0.0
	for phase: FlightPlan.Phase in FlightPlan.Phase.values():
		var length: float = lengths[phase]
		check("phase %d starts when the one before ends" % phase, is_equal_approx(plan.start_of(phase), start)
				and plan.phase_at(start) == phase and plan.phase_at(start + length - 0.01) == phase,
				"%.2f, wanted %.2f" % [plan.start_of(phase), start])
		check("phase %d: its share" % phase, plan.share_at(start) == 0.0
				and is_equal_approx(plan.share_at(start + length * 0.5), 0.5),
				"%.2f at half" % plan.share_at(start + length * 0.5))
		start += length
	check("the lengths add up", is_equal_approx(plan.length(), start), "%.2f, wanted %.2f" % [plan.length(), start])
	check("the first moment is the wheels'", is_equal_approx(plan.miles_at(3.0), 25.0), "%.2f" % plan.miles_at(3.0))
	check("before the start it's the takeoff, after the end the map",
			plan.phase_at(-1.0) == FlightPlan.Phase.TAKEOFF and plan.share_at(-1.0) == 0.0
			and plan.phase_at(start + 5.0) == FlightPlan.Phase.MAP and plan.share_at(start + 5.0) == 1.0)


## A new run makes RunState.parts all scrap.
func _test_own_parts() -> void:
	RunState.start_new_run(5)
	RunState.win_part(&"wheels")
	var plan := FlightPlan.new(RunState.parts)
	RunState.start_new_run(6)
	check("a new run doesn't change a plan", RunState.copter_points() == 4 and plan.miles == 55
			and plan.is_fine(&"wheels"), "%d miles" % plan.miles)
