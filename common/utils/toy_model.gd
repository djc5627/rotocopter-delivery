class_name ToyModel
extends Node3D
## The root of a scene of ToyParts that's finished: in the game its parts are
## drawn as one mesh (ToyJoin), and in the editor they stay parts, to change.

## Parts to leave out, for what moves, hides or changes colour by itself.
@export var keep: Array[Node] = []


func _ready() -> void:
	ToyJoin.join(self, keep)
