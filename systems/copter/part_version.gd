class_name PartVersion
extends Resource
## One of the two versions a good CopterPart comes in. Each changes how the whole team
## plays. A run remembers which it won (RunState.versions).

## Short name, unique among every part's versions, e.g. &"lob".
@export var id: StringName = &""
## Shown to players, e.g. "Hold to lob".
@export var title := ""
## What it does, as shown to players: "Throw a box anywhere".
@export var line := ""
## The part itself, its origin where it fits on the Copter, as CopterPart.model's is.
@export var model: PackedScene
## How the model sits in its crate.
@export var crate_pose := Transform3D.IDENTITY
