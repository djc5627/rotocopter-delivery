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
## The two versions a good one comes in, or none for a part without them.
@export var versions: Array[PartVersion] = []
@export var boost := Boost.WALK
## How much the fine version, won from a customer, helps (see Boost).
@export var fine_amount := 1.0
## How much the scrap version, earned by passing a day, helps (see Boost).
@export var scrap_amount := 1.0


## What the part looks like at [param level] (RunState.part_level()). The fine model for
## one the run doesn't have. A good part looks like its [param version_id], if it has
## that one.
func model_at(level: int, version_id: StringName = &"") -> PackedScene:
	if level == RunState.PART_SCRAP and scrap_model:
		return scrap_model
	var won := version(version_id) if level == RunState.PART_FINE else null
	return won.model if won and won.model else model


## The version called [param version_id], or null if the part has none by that name.
func version(version_id: StringName) -> PartVersion:
	for each in versions:
		if each.id == version_id:
			return each
	return null
