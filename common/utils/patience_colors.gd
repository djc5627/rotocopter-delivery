class_name PatienceColors
extends RefCounted
## What colour a draining time is shown in, by the share of it that's left: green, yellow
## under a half, red under a quarter. The bar over a home's customers uses
## it. Static only: never instanced.

const GREEN := Color(0.42, 0.78, 0.38)
const YELLOW := Color(1.0, 0.8, 0.3)
const RED := Color(0.92, 0.3, 0.26)
## While time stands still, whatever is left.
const ICE := Color(0.55, 0.87, 1.0)
## Under these shares it's yellow, and red.
const HALF := 0.5
const QUARTER := 0.25


## The colour for [param share] of the time left (1 to 0).
static func color_for(share: float) -> Color:
	if is_cross(share):
		return RED
	return YELLOW if share < HALF else GREEN


## Whether so little is left that it's urgent: the last quarter.
static func is_cross(share: float) -> bool:
	return share < QUARTER
