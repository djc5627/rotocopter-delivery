class_name CopterPart
extends Resource
## One of the parts a copter is built from. Having it helps every elf until the
## end of the week. A run remembers which it has, and how good (RunState).

## What a part improves. Each says what its amounts mean.
enum Boost {
	## Elf.walk_speed is multiplied by the amount.
	WALK,
	## The amount replaces Elf.carry_speed_scale: 1 means boxes don't slow you.
	CARRY,
	## The amount is added to Elf.free_throw_distance (m).
	THROW,
	## The amount is added to Day.day_length (s).
	TIME,
}

## Short unique name, e.g. &"wheels".
@export var id: StringName = &""
## Shown to players, e.g. "Wheels".
@export var display_name := ""
## What it does, as shown to players: "You walk faster."
@export var effect_text := ""
@export var color := Color.WHITE
## The part itself, its origin where it fits on the Copter (its Marker3D there).
@export var model: PackedScene
## The scrap version's model, with the same origin.
@export var scrap_model: PackedScene
@export var boost := Boost.WALK
## How much the fine version, won from a customer, helps (see Boost).
@export var fine_amount := 1.0
## How much the scrap version, earned by passing a day, helps (see Boost).
@export var scrap_amount := 1.0


## What the part looks like at [param level] (RunState.part_level()). The fine model for
## one the run doesn't have.
func model_at(level: int) -> PackedScene:
	return scrap_model if level == RunState.PART_SCRAP and scrap_model else model
