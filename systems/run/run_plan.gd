class_name RunPlan
extends Resource
## The days of a run, played in order (data/run/greybox_week.tres is Monday
## to Friday).

@export var days: Array[DayPlan] = []
