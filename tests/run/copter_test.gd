extends GameTest
## The copter (entities/copter/copter.tscn) shows each part the run has in its place,
## and its cut-out while it's missing, and changes back when told to. Every part in
## the book has a place, and elves can't walk through it.

const COPTER := "res://entities/copter/copter.tscn"

var copter: Copter


func run() -> void:
	make_world()
	copter = add_scene(COPTER, Vector3.ZERO) as Copter
	await wait_frames(2)
	var book := CopterBook.book().parts
	for part in book:
		check("%s has a place with a cut-out" % part.id, copter.spot(part.id) != null
				and _cut_out(part.id) != null)

	var none: Dictionary[StringName, int] = {}
	copter.show_parts(none)
	for part in book:
		check("no parts: %s is a cut-out" % part.id, _is_missing(part.id))

	var two: Dictionary[StringName, int] = {&"wheels": RunState.PART_FINE, &"horn": RunState.PART_SCRAP,
			&"engine": RunState.PART_NONE}
	copter.show_parts(two)
	copter.show_parts(two)
	await wait_frames(1)
	check("two parts: they're there, once each", _is_there(&"wheels") and _is_there(&"horn"))
	check("two parts: the others are cut-outs", _is_missing(&"engine") and _is_missing(&"propeller"))

	var all: Dictionary[StringName, int] = {}
	for part in book:
		all[part.id] = RunState.PART_FINE
	copter.show_parts(all)
	await wait_frames(1)
	check("four parts: all there", book.all(func(part: CopterPart) -> bool: return _is_there(part.id)))

	copter.show_parts(none)
	await wait_frames(1)
	check("told to show none again: all cut-outs", book.all(
			func(part: CopterPart) -> bool: return _is_missing(part.id)))

	var query := PhysicsRayQueryParameters3D.create(Vector3(0, 0.4, 3), Vector3(0, 0.4, -3), 1)
	var hit := copter.get_world_3d().direct_space_state.intersect_ray(query)
	check("its body is a wall", not hit.is_empty() and copter.is_ancestor_of(hit.collider), str(hit))


func _cut_out(id: StringName) -> Node3D:
	return copter.spot(id).get_node_or_null("CutOut") as Node3D


## The part's model is in its place, once, and its cut-out hidden.
func _is_there(id: StringName) -> bool:
	return copter.has_part(id) and copter.spot(id).get_child_count() == 2 and not _cut_out(id).visible


func _is_missing(id: StringName) -> bool:
	return not copter.has_part(id) and copter.spot(id).get_child_count() == 1 and _cut_out(id).visible
