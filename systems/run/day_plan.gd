class_name DayPlan
extends Resource
## One day of a run: its name, how long it lasts and how busy it is. Run
## copies these onto the board's Day, CustomerSpawner and ThiefSpawner before the
## day starts.

## Shown on the countdown, the HUD and the results ("Monday").
@export var day_name := ""
## Seconds of countdown before "Go!" (Day.countdown_time). More than Day.COUNT_FROM
## leaves time to say what the run is about first (DayBanner).
@export_range(0.0, 30.0, 0.1) var countdown_time := 3.0
## Seconds the day lasts, from "Go!" to the clock running out.
@export_range(1.0, 1800.0, 1.0) var day_length := 300.0
## How many customers must be served to pass the day, the part customer included
## (Day.min_served). 0: any number passes. Passing any day but the last also earns the
## day's copter part as scrap, if its customer wasn't served (Run).
@export_range(0, 50) var min_served := 0
## When each wave of customers comes out, in seconds after "Go!", ascending
## (CustomerSpawner.wave_times). Paired with wave_sizes by index.
@export var wave_times := PackedFloat32Array()
## How many customers come out in each wave (CustomerSpawner.wave_sizes).
@export var wave_sizes := PackedInt32Array()
## How many of each wave's customers want a recipe (CustomerSpawner.recipe_counts).
## Paired with wave_sizes by index; a missing one is 0.
@export var recipe_counts := PackedInt32Array()
## The most people who come out of one home together (CustomerSpawner.household_max).
@export_range(1, 3) var household_max := 1
## Seconds a customer waits, from when they land outside, before they go home
## (CustomerSpawner.patience, which adds more for a recipe). 0: until they're served.
@export_range(0.0, 600.0, 1.0) var patience := 0.0
## The part customer comes out at a random time between these two, in seconds after
## "Go!" (CustomerSpawner.roll_part). A little before the middle of the day, between two
## waves.
@export_range(0.0, 1800.0, 1.0) var part_from := 120.0
@export_range(0.0, 1800.0, 1.0) var part_to := 145.0
## How many boxes each of the two crates by the copter wants (PartCrates.boxes).
@export_range(1, 10) var crate_boxes := 3
## Seconds after the day starts before the first thief is due (ThiefSpawner.first_delay).
@export_range(0.0, 600.0, 0.1) var thief_first_delay := 20.0
## Seconds after a thief is gone before the next is due (ThiefSpawner.interval).
@export_range(0.0, 600.0, 0.1) var thief_interval := 20.0


## Every customer in the day's waves (the sum of wave_sizes), so not the part customer.
func customer_count() -> int:
	var total := 0
	for count in wave_sizes:
		total += count
	return total


## How many of each wave's customers want a single item, not a recipe (index as
## wave_sizes).
func single_counts() -> PackedInt32Array:
	var counts := PackedInt32Array()
	for i in wave_sizes.size():
		var size := maxi(wave_sizes[i], 0)
		counts.append(size - (clampi(recipe_counts[i], 0, size) if i < recipe_counts.size() else 0))
	return counts
