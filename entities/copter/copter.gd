class_name Copter
extends Node3D
## The half-built copter: a rough wooden frame on trestles, with a place for each
## CopterPart. A part the run has stands in its place; a missing one is a flat, pale
## cut-out of its shape (show_parts()).
##
## Each place is a Marker3D under Spots with the part's id for a name ("Wheels" for
## &"wheels"), and its cut-out under it (CutOut). The part's model is put in at the
## cut-out's own turn, its origin on the marker.
##
## Elves walk round it (its Body is a wall to them). In group "copters".

const GROUP := &"copters"

## The parts it shows, each part's id to the model in its place.
var _shown: Dictionary[StringName, Node3D] = {}


func _ready() -> void:
	add_to_group(GROUP)


## Shows each part in [param levels] (RunState.parts: an id to how good it is) in its
## place, and the cut-out of every other.
func show_parts(levels: Dictionary[StringName, int]) -> void:
	for part in CopterBook.book().parts:
		_show_part(part, levels.get(part.id, RunState.PART_NONE) != RunState.PART_NONE)


## Whether the part [param id] is in its place, not its cut-out.
func has_part(id: StringName) -> bool:
	return _shown.has(id)


## Where the part [param id] goes, or null if there's no place for it.
func spot(id: StringName) -> Marker3D:
	return get_node_or_null("Spots/" + String(id).capitalize()) as Marker3D


## The model in the place of the part [param id], or null while it's missing.
func part_model(id: StringName) -> Node3D:
	return _shown.get(id)


func _show_part(part: CopterPart, there: bool) -> void:
	var place := spot(part.id)
	if place == null:
		return
	var cut_out := place.get_node("CutOut") as Node3D
	cut_out.visible = not there
	if there == _shown.has(part.id):
		return
	if not there:
		_shown[part.id].queue_free()
		_shown.erase(part.id)
		return
	var model := part.model.instantiate() as Node3D
	model.rotation = cut_out.rotation
	place.add_child(model)
	_shown[part.id] = model
