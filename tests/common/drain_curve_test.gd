extends GameTest
## How a draining timer is drawn (DrainCurve): full and empty when the time is, evenly at
## first, and slower towards the end.


func run() -> void:
	check("full at the start, empty at the end", is_equal_approx(DrainCurve.shown(1.0), 1.0)
			and is_zero_approx(DrainCurve.shown(0.0)))
	check("no further than that", DrainCurve.shown(1.5) == DrainCurve.shown(1.0) and DrainCurve.shown(-1.0) == 0.0)
	var steps: Array[float] = []
	for i in 100:
		steps.append(DrainCurve.shown((i + 1) / 100.0) - DrainCurve.shown(i / 100.0))
	check("it always goes down", steps.min() > 0.0, str(steps.min()))
	check("evenly for the first half", absf(steps[99] - steps[50]) < 0.0001, "%.4f, %.4f" % [steps[99], steps[50]])
	check("then slower all the way", range(38).all(func(i: int) -> bool: return steps[i] < steps[i + 1]))
	var last := 0.0
	while DrainCurve.shown(last) < 0.1:
		last += 0.001
	check("the last tenth takes 20 to 25% of the time", last >= 0.2 and last <= 0.25, "%.3f" % last)
