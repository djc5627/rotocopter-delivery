class_name DayPlan
extends Resource
## One day of a run: its name, how long it lasts and how busy it is. Run
## copies these onto the board's CustomerSpawner and ThiefSpawner before the
## day starts.

## Shown on the countdown, the HUD and the results ("Monday").
@export var day_name := ""
## Seconds the day lasts, from "Go!" to the clock running out.
@export_range(1.0, 1800.0, 1.0) var day_length := 300.0
## When each wave of customers comes out, in seconds after "Go!", ascending
## (CustomerSpawner.wave_times). Paired with wave_sizes by index.
@export var wave_times := PackedFloat32Array()
## How many customers come out in each wave (CustomerSpawner.wave_sizes).
@export var wave_sizes := PackedInt32Array()
## How many of each wave's customers want a recipe (CustomerSpawner.recipe_counts).
## Paired with wave_sizes by index; a missing one is 0.
@export var recipe_counts := PackedInt32Array()
## Seconds a customer waits outside before going back in (CustomerSpawner.stay_time).
## 0: until they're served.
@export_range(0.0, 600.0, 1.0) var stay_time := 80.0
## The part customer comes out at a random time between these two, in seconds after
## "Go!" (CustomerSpawner.roll_part).
@export_range(0.0, 1800.0, 1.0) var part_from := 80.0
@export_range(0.0, 1800.0, 1.0) var part_to := 140.0
## Seconds the part customer waits outside. 0: until they're served.
@export_range(0.0, 600.0, 1.0) var part_stay_time := 120.0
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
