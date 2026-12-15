class_name DayPlan
extends Resource
## One day of a run: its name and how busy it is. BoardRun copies these onto
## the board's CustomerSpawner and ThiefSpawner before the day starts.

## Shown on the countdown, the HUD and the results ("Monday").
@export var day_name := ""
## Customers in each phase of the day (CustomerSpawner.phase_customers).
@export var phase_customers := PackedInt32Array()
## How many customers wait at once in each phase (CustomerSpawner.phase_waiting).
@export var phase_waiting := PackedInt32Array()
## Seconds a customer waits before giving up (CustomerSpawner.patience_time).
@export_range(0.1, 300.0, 0.1) var patience_time := 40.0
## Seconds after the day starts before the first thief is due (ThiefSpawner.first_delay).
@export_range(0.0, 600.0, 0.1) var thief_first_delay := 20.0
## Seconds after a thief is gone before the next is due (ThiefSpawner.interval).
@export_range(0.0, 600.0, 0.1) var thief_interval := 20.0


## Every customer in the day (the sum of phase_customers).
func customer_count() -> int:
	var total := 0
	for count in phase_customers:
		total += count
	return total
