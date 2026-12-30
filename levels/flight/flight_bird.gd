class_name FlightBird
extends Node3D
## One of the birds the horn meets: a plump blue-grey toy, facing +X. It isn't a ToyModel,
## since its wings move by themselves.

const BODY := Color("5a6b8c")
const WING := Color("8496bd")
const BELLY := Color("c9d0de")
const BEAK := Color("ffc24a")
const EYE := Color(0.12, 0.1, 0.15)
## How far a wing swings either way as it flaps (radians), and how it's folded.
const FLAP := 0.9
const FOLDED := -1.25

var _wings: Array[Node3D] = []


func _init() -> void:
	add_child(ToyPart.ball(0.17, BODY, Vector3(0.0, 0.16, 0.0), Vector3(1.2, 0.95, 0.95)))
	add_child(ToyPart.ball(0.13, BELLY, Vector3(0.05, 0.11, 0.0), Vector3(1.05, 0.8, 0.95)))
	add_child(ToyPart.ball(0.12, BODY, Vector3(0.17, 0.32, 0.0)))
	add_child(ToyPart.lathe(PackedVector2Array([Vector2(0.045, 0.0), Vector2(0.035, 0.05),
			Vector2(0.0, 0.13)]), BEAK, Vector3(0.27, 0.31, 0.0), Vector3(0.0, 0.0, -95.0)))
	add_child(ToyPart.box(Vector3(0.2, 0.04, 0.13), WING, Vector3(-0.25, 0.2, 0.0),
			Vector3(0.0, 0.0, -20.0)))
	for side: float in [-1.0, 1.0]:
		add_child(ToyPart.ball(0.024, EYE, Vector3(0.23, 0.36, side * 0.085)))
		var wing := Node3D.new()
		wing.position = Vector3(-0.01, 0.23, side * 0.13)
		wing.add_child(ToyPart.ball(0.16, WING, Vector3(-0.03, 0.0, side * 0.13),
				Vector3(0.75, 0.2, 1.0)))
		add_child(wing)
		_wings.append(wing)


## Has its wings [param beat] radians through a flap, or folded with [param folded].
func flap(beat: float, folded := false) -> void:
	var up := FOLDED if folded else sin(beat) * FLAP
	_wings[0].rotation.x = up
	_wings[1].rotation.x = -up
