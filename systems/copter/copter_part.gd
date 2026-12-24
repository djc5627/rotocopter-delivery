class_name CopterPart
extends Resource
## One of the parts a copter is built from. Winning it helps every elf until the
## end of the week. A run remembers which it has, and how good (RunState).

## What a part improves. Each says what its amounts mean.
enum Boost {
	## Elf.walk_speed is multiplied by the amount.
	WALK,
	## The amount replaces Elf.carry_speed_scale: 1 means boxes don't slow you.
	CARRY,
	## The amount is added to Elf.free_throw_distance (m).
	THROW,
	## The amount is added to how long customers wait outside (s).
	STAY,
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
@export var boost := Boost.WALK
## How much the fine version, won from a customer, helps (see Boost).
@export var fine_amount := 1.0
## How much the scrap version helps (see Boost).
@export var scrap_amount := 1.0
