class_name DrainCurve
extends RefCounted
## How a draining timer is drawn: evenly at first, then slower and slower towards the end, so
## it seems to hold on to its last bit. The time itself is untouched, only the picture: the
## last tenth of a bar or ring takes about 22% of the time. For the bar over a home's
## customers and a full net's ring. Colours and warnings go by the real share. Not for things that fill up,
## or a dial that's timed by eye. Static only: never instanced.

## It slows down from this share of the time left.
const SLOW_FROM := 0.4
## How sharply.
const BEND := 1.3


## How much of the timer to show with [param share] of its time left. Both 1 to 0.
static func shown(share: float) -> float:
	share = clampf(share, 0.0, 1.0)
	# A parabola up to SLOW_FROM, then straight on along its slope there, to 1 at 1.
	var least := 1.0 - BEND * SLOW_FROM * (2.0 - SLOW_FROM)
	if share < SLOW_FROM:
		return share * (BEND * share + least)
	return 1.0 - (1.0 - share) * (2.0 * BEND * SLOW_FROM + least)
