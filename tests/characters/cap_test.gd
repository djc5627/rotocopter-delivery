extends GameTest
## Cap colours: customers wear the red customer cap, bystanders a colour from
## bystander_cap_colors (picked by name, so it's the same every run), and
## the cap keeps its colour when it flies off in a tumble.

func run() -> void:
	var level := load_level()
	await wait_frames(5)
	var folks: Array[Character] = []
	for node: Node in level.get_node("TestChunk/Characters").get_children():
		if node is Character:
			folks.append(node)

	var bystander_colors := {}
	for folk in folks:
		var shown := _cap_color(folk)
		if folk.is_customer:
			check("%s (customer) wears the customer cap" % folk.name, shown.is_equal_approx(folk.customer_cap_color))
		else:
			check("%s (bystander) wears a bystander colour" % folk.name, shown in folk.bystander_cap_colors
					and not shown.is_equal_approx(folk.customer_cap_color))
			bystander_colors[shown] = true
	check("bystanders don't all match", bystander_colors.size() > 1, "%d colours" % bystander_colors.size())

	# Knock one over: the cap keeps its colour in the air.
	var folk: Character = level.get_node("TestChunk/Characters/Folk5")
	var before := _cap_color(folk)
	folk.ram(Vector3(0, 3, -4))
	await wait_frames(10)
	check("knocked down", folk.state == Character.State.DOWN)
	check("flying cap keeps its colour", folk._ragdoll.hat != null and _cap_color(folk).is_equal_approx(before))


func _cap_color(folk: Character) -> Color:
	var cap := folk.find_child("Cap", true, false) as MeshInstance3D
	if cap == null and folk._ragdoll and folk._ragdoll.hat:
		cap = folk._ragdoll.hat.find_child("Cap", true, false) as MeshInstance3D
	if cap == null:
		return Color.BLACK
	return (cap.get_active_material(0) as StandardMaterial3D).albedo_color
