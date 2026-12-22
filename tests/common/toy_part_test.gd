extends GameTest
## Checks ToyPart: built only when needed, inside the tree or out of it, sharing
## its mesh and material, coloured by tint() and never saved in a scene.

const PAINT := Color(0.8, 0.3, 0.2)


func run() -> void:
	_check_outside_tree()
	_check_nothing_to_build()
	_check_tube()
	await _check_in_tree()
	_check_sharing()
	_check_look()
	_check_tint()
	_check_saves_nothing()


## Parts that have never been in the tree.
func _check_outside_tree() -> void:
	var lathe := ToyPart.new()
	lathe.shape = ToyPart.Shape.LATHE
	lathe.profile = PackedVector2Array([Vector2(0.2, 0.1), Vector2(0.3, 0.4), Vector2(0.0, 0.7)])
	check("setting exports builds nothing", lathe.mesh == null and lathe.material_override == null)
	_check_bounds("LATHE", lathe, AABB(Vector3(-0.3, 0.1, -0.3), Vector3(0.6, 0.6, 0.6)))

	var box := ToyPart.new()
	box.shape = ToyPart.Shape.BOX
	box.size = Vector3(0.6, 0.2, 0.4)
	_check_bounds("BOX", box, AABB(Vector3(-0.3, -0.1, -0.2), Vector3(0.6, 0.2, 0.4)))
	box.size = Vector3(0.6, 0.8, 0.4)
	_check_bounds("a BOX changed after it was built", box, AABB(Vector3(-0.3, -0.4, -0.2), Vector3(0.6, 0.8, 0.4)))

	var ball := ToyPart.new()
	ball.shape = ToyPart.Shape.BALL
	ball.radius = 0.25
	_check_bounds("BALL", ball, AABB(Vector3.ONE * -0.25, Vector3.ONE * 0.5))

	var ring := ToyPart.new()
	ring.shape = ToyPart.Shape.RING
	ring.radius = 0.4
	ring.tube_radius = 0.05
	_check_bounds("RING", ring, AABB(Vector3(-0.45, -0.05, -0.45), Vector3(0.9, 0.1, 0.9)))

	# The same from code.
	var profile := PackedVector2Array([Vector2(0.1, 0.0), Vector2(0.1, 0.3)])
	var made := ToyPart.lathe(profile, PAINT, Vector3(1, 2, 3))
	profile[1] = Vector2(0.1, 9.0)
	check("lathe() puts the part where it's told", made.position == Vector3(1, 2, 3), "%s" % made.position)
	_check_bounds("lathe(), whatever happens to the array later,", made, AABB(Vector3(-0.1, 0.0, -0.1), Vector3(0.2, 0.3, 0.2)))
	var made_box := ToyPart.box(Vector3(0.3, 0.2, 0.1), PAINT)
	_check_bounds("box()", made_box, AABB(Vector3(-0.15, -0.1, -0.05), Vector3(0.3, 0.2, 0.1)))
	var made_ball := ToyPart.ball(0.1, PAINT, Vector3.ZERO, Vector3(1, 0.5, 1))
	check("ball() stretches the node", made_ball.scale.is_equal_approx(Vector3(1, 0.5, 1)), "%s" % made_ball.scale)
	_check_bounds("ball()", made_ball, AABB(Vector3.ONE * -0.1, Vector3.ONE * 0.2))
	var made_ring := ToyPart.ring(0.2, 0.02, PAINT)
	_check_bounds("ring()", made_ring, AABB(Vector3(-0.22, -0.02, -0.22), Vector3(0.44, 0.04, 0.44)))
	for part: ToyPart in [lathe, box, ball, ring, made, made_box, made_ball, made_ring]:
		part.free()


## Exports that don't make a shape, as while one is being typed in.
func _check_nothing_to_build() -> void:
	var part := ToyPart.new()
	part.ensure_built()
	check("a new part has something to show", part.mesh != null)
	var profiles: Array[PackedVector2Array] = [
		PackedVector2Array(), PackedVector2Array([Vector2(0.2, 0.0)]),
		PackedVector2Array([Vector2.ZERO, Vector2(0.0, 0.5)]),
	]
	for profile in profiles:
		part.profile = profile
		part.ensure_built()
		check("a profile of %s has no mesh" % profile, part.mesh == null)
	part.profile = PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.2, 0.5)])
	part.ensure_built()
	check("a finished profile has one again", part.mesh != null)
	part.free()


func _check_tube() -> void:
	var from := Vector3(0.1, 0.5, -0.2)
	for way: Vector3 in [Vector3(0.3, 0.4, 0.2), Vector3.RIGHT, Vector3.UP, Vector3.DOWN]:
		var tube := ToyPart.tube(from, from + way * 0.7, 0.06, 0.05, PAINT)
		tube.ensure_built()
		var far_end := tube.transform * Vector3(0.0, tube.get_aabb().end.y, 0.0)
		check("a tube going %s starts and ends where asked" % way,
				tube.position == from and far_end.distance_to(from + way * 0.7) < 0.001, "ends %s" % far_end)
		check("and isn't turned inside out", tube.basis.determinant() > 0.99, "%.3f" % tube.basis.determinant())
		tube.free()


func _check_in_tree() -> void:
	# The root itself isn't in the tree until the first frame.
	await wait_frames(1)
	var part := ToyPart.box(Vector3(0.5, 0.5, 0.5), PAINT)
	root.add_child(part)
	check("a part is built as it enters the tree", part.mesh != null and part.material_override != null)
	var first := part.mesh
	var made_before := ToyMesh._made.size()
	part.size = Vector3(0.7, 0.5, 0.5)
	part.size = Vector3(0.8, 0.5, 0.5)
	part.radius = 0.05
	check("a change waits for the end of the frame", part.mesh == first)
	await wait_frames(2)
	check("then shows", absf(part.get_aabb().size.x - 0.8) < 0.001, "%s" % part.get_aabb())
	check("and three changes make one mesh", ToyMesh._made.size() == made_before + 1,
			"%d made" % (ToyMesh._made.size() - made_before))

	root.remove_child(part)
	part.size = Vector3(0.9, 0.5, 0.5)
	root.add_child(part)
	check("a change made while out of the tree shows on coming back", absf(part.get_aabb().size.x - 0.9) < 0.001,
			"%s" % part.get_aabb())
	part.free()


func _check_sharing() -> void:
	var a := ToyPart.box(Vector3(0.31, 0.2, 0.2), PAINT)
	var b := ToyPart.box(Vector3(0.31, 0.2, 0.2), PAINT)
	a.ensure_built()
	b.ensure_built()
	check("parts alike share a mesh", a.mesh != null and a.mesh == b.mesh)
	check("and a material", a.material_override != null and a.material_override == b.material_override)
	a.size.x = 0.5
	a.color = Color.BLUE
	a.ensure_built()
	b.ensure_built()
	check("changing one's size changes it", absf(a.get_aabb().size.x - 0.5) < 0.001, "%s" % a.get_aabb())
	check("and not the other's", absf(b.get_aabb().size.x - 0.31) < 0.001, "%s" % b.get_aabb())
	check("changing one's colour changes it", _drawn_color(a) == Color.BLUE, "%s" % _drawn_color(a))
	check("and not the other's", _drawn_color(b) == PAINT, "%s" % _drawn_color(b))
	a.free()
	b.free()


func _check_look() -> void:
	var part := ToyPart.lathe(PackedVector2Array([Vector2(0.2, -0.3), Vector2(0.1, 0.9)]), PAINT)
	part.shade = 0.42
	part.ensure_built()
	var material := part.material_override as ShaderMaterial
	var bottom: float = material.get_shader_parameter(&"gradient_bottom")
	var top: float = material.get_shader_parameter(&"gradient_top")
	check("the gradient runs from the shape's bottom to its top", absf(bottom + 0.3) < 0.001 and absf(top - 0.9) < 0.001,
			"%.3f to %.3f" % [bottom, top])
	var shade: float = material.get_shader_parameter(&"shade")
	check("the material has the part's shade", is_equal_approx(shade, 0.42), "%.3f" % shade)
	check("it doesn't vary by default", material.get_shader_parameter(&"variation") == 0.0)
	part.vary = true
	part.ensure_built()
	var varied: float = (part.material_override as ShaderMaterial).get_shader_parameter(&"variation")
	check("it varies when asked", varied > 0.0, "%.3f" % varied)
	part.free()


func _check_tint() -> void:
	# All alike, so they start out sharing one material.
	var model := Node3D.new()
	var holder := Node3D.new()
	model.add_child(holder)
	var parts: Array[ToyPart] = []
	for i in 4:
		parts.append(ToyPart.ball(0.2, PAINT))
		holder.add_child(parts[i])
	parts[0].takes_color = true
	parts[2].takes_color = true
	parts[2].tint_shift = -0.25
	parts[3].takes_color = true
	parts[3].tint_shift = 0.2
	for part in parts:
		part.ensure_built()
	var to := Color(0.2, 0.6, 0.4)
	# Twice: a shift isn't added to the last one.
	for i in 2:
		ToyPart.tint(model, to)
		for part in parts:
			part.ensure_built()
	check("tint() colours a part that takes it", _drawn_color(parts[0]) == to, "%s" % _drawn_color(parts[0]))
	check("and not its neighbour", _drawn_color(parts[1]) == PAINT, "%s" % _drawn_color(parts[1]))
	check("a shift below 0 darkens it", _drawn_color(parts[2]).is_equal_approx(to.darkened(0.25)), "%s" % _drawn_color(parts[2]))
	check("a shift above 0 lightens it", _drawn_color(parts[3]).is_equal_approx(to.lightened(0.2)), "%s" % _drawn_color(parts[3]))
	ToyPart.tint(parts[0], Color.RED)
	check("tint() colours the root itself", parts[0].color == Color.RED, "%s" % parts[0].color)
	model.free()


func _check_saves_nothing() -> void:
	var model := Node3D.new()
	root.add_child(model)
	model.add_child(ToyPart.box(Vector3(0.4, 0.3, 0.2), PAINT))
	model.add_child(ToyPart.ring(0.3, 0.04, PAINT))
	for child in model.get_children():
		child.owner = model
	var part := model.get_child(0) as ToyPart
	check("the parts are built before packing", part.mesh != null and part.material_override != null)
	var packed := PackedScene.new()
	packed.pack(model)
	check("all the parts are packed", packed.get_state().get_node_count() == 3, "%d nodes" % packed.get_state().get_node_count())
	var saved := _saved_resources(packed)
	check("no mesh or material is saved", saved.is_empty(), "%s" % [saved])

	var copy := packed.instantiate()
	var copied := copy.get_child(0) as ToyPart
	check("a copy isn't built yet", copied.mesh == null)
	copied.ensure_built()
	check("a copy builds the same mesh", copied.mesh == part.mesh and copied.material_override == part.material_override)
	copy.free()

	var plain := MeshInstance3D.new()
	plain.mesh = part.mesh
	plain.material_override = part.material_override
	model.add_child(plain)
	plain.owner = model
	packed.pack(model)
	saved = _saved_resources(packed)
	check("control: a plain MeshInstance3D's are", saved.size() == 2, "%s" % [saved])
	model.free()


## The meshes and materials saved in [param scene].
func _saved_resources(scene: PackedScene) -> Array[Resource]:
	var found: Array[Resource] = []
	var state := scene.get_state()
	for node in state.get_node_count():
		for i in state.get_node_property_count(node):
			var value: Variant = state.get_node_property_value(node, i)
			if value is Mesh or value is Material:
				found.append(value)
	return found


func _drawn_color(part: ToyPart) -> Color:
	return (part.material_override as ShaderMaterial).get_shader_parameter(&"base_color")


func _check_bounds(label: String, part: ToyPart, expected: AABB) -> void:
	part.ensure_built()
	var bounds := part.get_aabb()
	check("%s has the bounds its exports say" % label,
			bounds.position.distance_to(expected.position) < 0.002 and bounds.size.distance_to(expected.size) < 0.002,
			"%s, expected %s" % [bounds, expected])
