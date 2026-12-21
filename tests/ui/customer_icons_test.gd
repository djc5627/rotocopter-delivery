extends GameTest
## The CustomerIcons overlay: one bubble per customer that shows what it
## wants (Character.shows_wanted_icon()), none for a bystander or a customer
## with show_wanted_icon off and no item. A bubble's centre stands lift
## pixels straight above the customer's head on screen, holds ItemPicture's
## picture of the wanted item (the same texture for two customers wanting the
## same item, the package picture for one who takes anything), pulses within
## 1 +- pulse_amount, ignores the mouse, and goes once its customer is served
## or freed.

const CHARACTER := "res://entities/characters/character.tscn"
const LAMP := "res://data/items/lamp.tres"


func run() -> void:
	var world := make_world()
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0, 14, 10), Vector3.ZERO)
	camera.current = true
	var icons := CustomerIcons.new()
	world.add_child(icons)
	var lamp := load(LAMP) as DeliveryItem

	var lamp_a := _add(world, "LampA", Vector3(-4, 0, 0), true, lamp)
	var lamp_b := _add(world, "LampB", Vector3(-1, 0, 0), true, lamp)
	var anything := _add(world, "Anything", Vector3(2, 0, 0), true, null)
	var bystander := _add(world, "Bystander", Vector3(5, 0, 0), false, null)
	var hidden := _add(world, "Hidden", Vector3(0, 0, -3), true, null)
	hidden.show_wanted_icon = false
	await wait_frames(5)

	check("one bubble per customer showing an icon", icons.bubbles().size() == 3,
			"%d bubbles" % icons.bubbles().size())
	for c: Character in [lamp_a, lamp_b, anything]:
		check("%s has a bubble" % c.name, icons.bubble_for(c) != null)
	check("no bubble for the bystander", icons.bubble_for(bystander) == null
			and not bystander.shows_wanted_icon())
	check("no bubble for a customer with show_wanted_icon off and no item",
			icons.bubble_for(hidden) == null and hidden.wants_package())

	for c: Character in [lamp_a, anything]:
		var bubble := icons.bubble_for(c)
		if bubble == null:
			continue
		var head := camera.unproject_position(c.head_top())
		var centre := bubble.position + bubble.size * 0.5
		check("%s: bubble centred over the head" % c.name, absf(centre.x - head.x) < 2.0,
				"centre x %.1f, head x %.1f" % [centre.x, head.x])
		check("%s: bubble lift px above the head" % c.name, absf((head.y - centre.y) - icons.lift) < 3.0,
				"%.1f px above, lift %.1f" % [head.y - centre.y, icons.lift])

	var bubble_a := icons.bubble_for(lamp_a)
	var bubble_b := icons.bubble_for(lamp_b)
	var bubble_any := icons.bubble_for(anything)
	if bubble_a and bubble_b and bubble_any:
		var lamp_picture := ItemPicture.texture_for(lamp.model)
		check("the lamp customers' bubbles show the lamp's picture, the same texture",
				bubble_a.picture.texture == lamp_picture and bubble_b.picture.texture == lamp_picture,
				"%s, %s, %s" % [bubble_a.picture.texture, bubble_b.picture.texture, lamp_picture])
		check("the anything customer's bubble shows the package picture",
				bubble_any.picture.texture == ItemPicture.package_texture()
				and bubble_any.picture.texture != lamp_picture, str(bubble_any.picture.texture))
		check("bubbles and pictures ignore the mouse",
				[bubble_a, bubble_a.picture, bubble_any, bubble_any.picture].all(
				func(c: Control) -> bool: return c.mouse_filter == Control.MOUSE_FILTER_IGNORE))

		var low := INF
		var high := -INF
		for i in ceili(icons.pulse_period * FPS) + 2:
			await wait_frames(1)
			low = minf(low, bubble_a.scale.x)
			high = maxf(high, bubble_a.scale.x)
		check("the bubble pulses within 1 +- pulse_amount",
				high - low > icons.pulse_amount and low >= 1.0 - icons.pulse_amount - 0.001
				and high <= 1.0 + icons.pulse_amount + 0.001, "%.3f to %.3f" % [low, high])

	lamp_a.has_package = true
	lamp_b.queue_free()
	await wait_frames(3)
	check("a served customer's bubble goes", icons.bubble_for(lamp_a) == null
			and (not is_instance_valid(bubble_a) or bubble_a.is_queued_for_deletion()))
	check("a freed customer's bubble goes", not is_instance_valid(bubble_b)
			or bubble_b.is_queued_for_deletion())
	check("the others keep theirs", icons.bubbles().size() == 1 and icons.bubble_for(anything) != null,
			"%d bubbles" % icons.bubbles().size())


func _add(world: Node3D, folk_name: String, at: Vector3, customer: bool, item: DeliveryItem) -> Character:
	var c: Character = (load(CHARACTER) as PackedScene).instantiate()
	c.name = folk_name
	c.is_customer = customer
	c.routine = Character.Routine.STAND
	c.position = at
	c.wanted_item = item
	world.add_child(c)
	return c
