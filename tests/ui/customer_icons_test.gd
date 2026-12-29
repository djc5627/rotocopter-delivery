extends GameTest
## The CustomerIcons overlay: one bubble per customer that shows what it
## wants (Character.shows_wanted_icon()), none for a bystander or a customer
## with show_wanted_icon off and no item. A bubble's drawn tail tip stands
## head_gap (at the bubble's scale) straight
## above it on screen, its round part straight above that. It holds
## ItemPicture's sticker of the wanted item (the same texture for two
## customers wanting the same item, the package's for one who takes anything)
## on a fill in the item's colour (white for anything), pulses smoothly within 1 +- pulse_amount and draws at the scale
## it reports, can't catch the mouse (a Node2D, not a Control), and goes once
## its customer is served or freed. It's world_size metres wide as the camera
## sees it, so it shrinks when the camera moves away. A customer
## who offers a copter part has no other edge than anyone else, and a
## smaller bubble with the part's sticker that overlaps theirs, pulses with it, and stays
## on the screen at either side of it. A customer whose patience can run out has a ring
## round the bubble: as much of it as they have left, ending at the
## top, green, then yellow under a half and red under a quarter. Under a quarter the bubble
## shakes about the tail's tip, which stays where it was.
##
## A Household shares one bubble, over the middle of those still waiting, with a part for
## each order in the order they stand, each over its person. The ring goes round all of it.
## When some are served it slides to its new middle over slide_time, also from halfway
## through a slide. A recipe of two or more ingredients has them on a tag, which don't
## overlap, and two bubbles for three at the yellow and green homes don't touch.

const CHARACTER := "res://entities/characters/character.tscn"
const LAMP := "res://data/items/lamp.tres"
const JAR := "res://data/items/spore_jar.tres"
const FISHBOWL := "res://data/items/fishbowl.tres"
const FIREWOOD := "res://data/items/firewood.tres"
const TANK := "res://data/items/glowing_tank.tres"
const POND := "res://data/items/mushroom_pond.tres"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"

var spawner: CustomerSpawner
var icons: CustomerIcons
var camera: Camera3D


func run() -> void:
	var world := make_world()
	camera = Camera3D.new()
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0, 14, 10), Vector3.ZERO)
	camera.current = true
	icons = CustomerIcons.new()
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
		var tip := bubble.tail_tip()
		var centre := bubble.centre()
		check("%s: tail tip straight above the head" % c.name, absf(tip.x - head.x) < 2.0,
				"tip x %.1f, head x %.1f" % [tip.x, head.x])
		check("%s: tail tip just above the head" % c.name, head.y - tip.y > 0.0
				and head.y - tip.y <= icons.head_gap * bubble.scale.y + 1.0,
				"%.1f px above, head_gap %.1f" % [head.y - tip.y, icons.head_gap * bubble.scale.y])
		check("%s: round part straight above the tip" % c.name, absf(centre.x - tip.x) < 0.5
				and centre.y < tip.y - icons.bubble_size * bubble.scale.y * 0.5,
				"centre %s, tip %s" % [centre, tip])

	var bubble_a := icons.bubble_for(lamp_a)
	var bubble_b := icons.bubble_for(lamp_b)
	var bubble_any := icons.bubble_for(anything)
	if bubble_a and bubble_b and bubble_any:
		var lamp_picture := ItemPicture.sticker_for(lamp.model)
		check("the lamp customers' bubbles show the lamp's picture, the same texture",
				bubble_a.texture == lamp_picture and bubble_b.texture == lamp_picture,
				"%s, %s, %s" % [bubble_a.texture, bubble_b.texture, lamp_picture])
		check("the anything customer's bubble shows the package picture",
				bubble_any.texture == ItemPicture.sticker_for(null)
				and bubble_any.texture != lamp_picture, str(bubble_any.texture))
		check("the lamp customers' bubbles are the lamp's colour", bubble_a.fill == lamp.color
				and bubble_b.fill == lamp.color, "%s, %s, lamp %s" % [bubble_a.fill, bubble_b.fill, lamp.color])
		check("the anything customer's bubble is white", bubble_any.fill == Color.WHITE, str(bubble_any.fill))
		var jar := load(JAR) as DeliveryItem
		lamp_b.wanted_item = jar
		await wait_frames(2)
		check("one who now wants a spore jar has its sticker and colour", bubble_b.fill == jar.color
				and bubble_b.texture == ItemPicture.sticker_for(jar.model),
				"%s, jar %s" % [bubble_b.fill, jar.color])
		check("two customers wanting different things have different bubbles",
				bubble_a.fill != bubble_b.fill and bubble_a.texture != bubble_b.texture,
				"%s, %s" % [bubble_a.fill, bubble_b.fill])
		check("bubbles can't catch the mouse (not Controls)",
				icons.bubbles().all(func(b: Node) -> bool:
					return not b is Control and b.find_children("*", "Control", true, false).is_empty()))

		var low := INF
		var high := -INF
		var biggest_step := 0.0
		var last := bubble_a.pulse
		var draw_mismatch := 0.0
		var dt := 1.0 / FPS
		for i in ceili(icons.pulse_period * FPS) + 2:
			await wait_frames(1)
			low = minf(low, bubble_a.pulse)
			high = maxf(high, bubble_a.pulse)
			biggest_step = maxf(biggest_step, absf(bubble_a.pulse - last))
			last = bubble_a.pulse
			draw_mismatch = maxf(draw_mismatch, absf(bubble_a.drawn_scale - bubble_a.pulse))
		check("the bubble pulses within 1 +- pulse_amount",
				high - low > icons.pulse_amount and low >= 1.0 - icons.pulse_amount - 0.001
				and high <= 1.0 + icons.pulse_amount + 0.001, "%.3f to %.3f" % [low, high])
		var smooth := icons.pulse_amount * TAU / icons.pulse_period * dt * 1.5
		check("the pulse changes smoothly frame to frame", biggest_step <= smooth,
				"biggest step %.4f, allowed %.4f" % [biggest_step, smooth])
		check("the bubble is drawn at the scale it reports", draw_mismatch < 0.0001,
				"off by up to %.4f" % draw_mismatch)

	if bubble_any:
		check("the bubble stands straight", is_zero_approx(bubble_any.rotation))
		var tip := bubble_any.tail_tip()
		anything.shake_head()
		var left := 0.0
		var right := 0.0
		for i in ceili(anything.head_shake_time * FPS) + 3:
			await wait_frames(1)
			left = minf(left, bubble_any.rotation)
			right = maxf(right, bubble_any.rotation)
		check("it swings both ways with a head shake", left < -0.2 and right > 0.2, "%.2f to %.2f" % [left, right])
		check("then stands straight again", is_zero_approx(bubble_any.rotation)
				and bubble_any.tail_tip().distance_to(tip) < 2.0, "%.2f" % bubble_any.rotation)

	await _part_customer(anything)
	await _patience(anything)

	var near := _metres_wide(anything)
	var near_px := icons.bubble_for(anything).scale.x
	camera.global_position += camera.global_basis.z * 15.0
	await wait_frames(2)
	var far := _metres_wide(anything)
	var far_px := icons.bubble_for(anything).scale.x
	check("a bubble is world_size wide, near and far", absf(near - icons.world_size) < 0.02
			and absf(far - icons.world_size) < 0.02, "%.2f and %.2f m of %.2f" % [near, far, icons.world_size])
	check("so it's smaller on screen from further away", far_px < near_px * 0.7, "%.2f, then %.2f" % [near_px, far_px])

	lamp_a.has_package = true
	lamp_b.queue_free()
	await wait_frames(3)
	check("a served customer's bubble goes", icons.bubble_for(lamp_a) == null
			and (not is_instance_valid(bubble_a) or bubble_a.is_queued_for_deletion()))
	check("a freed customer's bubble goes", not is_instance_valid(bubble_b)
			or bubble_b.is_queued_for_deletion())
	check("the others keep theirs", icons.bubbles().size() == 1 and icons.bubble_for(anything) != null,
			"%d bubbles" % icons.bubbles().size())
	world.free()
	await _households()


## [param customer] offers a part, in the middle and at both sides of the screen, then
## none again.
func _part_customer(customer: Character) -> void:
	var bubble := icons.bubble_for(customer)
	check("no part: no second bubble", bubble.offer == null and not bubble.offer_rect().has_area()
			and bubble.edge_width() == icons.border_width)
	var part := CopterBook.book().parts[0]
	customer.offer = part
	await wait_frames(2)
	check("a part: its sticker, in the same bubble node", bubble.offer == ItemPicture.sticker_for(part.model)
			and icons.bubble_for(customer) == bubble and bubble.texture == ItemPicture.sticker_for(null))
	check("a part: no gold ring, only the usual edge", bubble.edge_width() == icons.border_width,
			"%.1f" % bubble.edge_width())
	var head := camera.unproject_position(customer.head_top())
	var tip := bubble.tail_tip()
	check("a part: the tail still ends just above the head", absf(tip.x - head.x) < 2.0 and tip.y < head.y
			and head.y - tip.y <= icons.head_gap * bubble.scale.y + 1.0, "tip %s, head %s" % [tip, head])
	var radius := (icons.bubble_size * 0.5 + bubble.edge_width()) * bubble.drawn_scale * bubble.scale.x
	var rect := bubble.offer_rect()
	var apart := rect.get_center().distance_to(bubble.centre())
	check("a part: the second bubble is smaller, and overlaps the big one's edge a bit",
			rect.size.x < radius * 2.0 and apart < radius + rect.size.x * 0.5 and apart > radius,
			"%.1f apart, %.1f and %.1f" % [apart, radius, rect.size.x * 0.5])
	var widths: Array[float] = []
	for i in ceili(icons.pulse_period * FPS):
		await wait_frames(1)
		widths.append(bubble.offer_rect().size.x / bubble.drawn_scale)
	check("a part: both pulse together", widths.max() - widths.min() < 0.01,
			"%.2f to %.2f" % [widths.min(), widths.max()])

	var was := customer.position
	var screen := root.get_visible_rect()
	var level := camera.global_position.distance_to(customer.head_top())
	for side: int in [-1, 1]:
		# Near enough to the side that the second bubble can't be there.
		var x := radius + 2.0 if side < 0 else screen.size.x - radius - 2.0
		customer.set_physics_process(false)
		for i in 6:
			var now := camera.unproject_position(customer.head_top())
			customer.global_position += camera.project_position(Vector2(x, now.y), level) \
					- camera.project_position(now, level)
		await wait_frames(3)
		rect = bubble.offer_rect()
		check("a part, by the %s side: its bubble is on the screen" % ("left" if side < 0 else "right"),
				absf(bubble.position.x - x) < 10.0 and bubble.offer_side == -side
				and rect.position.x >= 0.0 and rect.end.x <= screen.size.x,
				"%s, bubble at %.0f" % [rect, bubble.position.x])
	customer.position = was
	customer.set_physics_process(true)
	customer.offer = null
	await wait_frames(2)
	check("no part again: back to one bubble", not bubble.offer_rect().has_area()
			and bubble.edge_width() == icons.border_width)


## [param customer]'s patience runs out, without and with a part to offer.
func _patience(customer: Character) -> void:
	var bubble := icons.bubble_for(customer)
	customer.patience_share = 0.1
	await wait_frames(2)
	check("waits forever: no ring", not bubble.has_ring and bubble.edge_width() == icons.border_width)
	check("waits forever: never shakes", await _swing(bubble) == 0.0)
	customer.has_patience = true
	for part: CopterPart in [null, CopterBook.book().parts[0]]:
		customer.offer = part
		var label := "ring, a part" if part else "ring"
		for share: float in [1.0, 0.75, 0.5, 0.49, 0.25, 0.24, 0.1, 0.0]:
			customer.patience_share = share
			await wait_frames(2)
			var ring := bubble.ring_points()
			var middle := bubble.ring_radius()
			var length := _length(ring)
			check("%s at %.2f: as much as DrainCurve shows" % [label, share], bubble.has_ring
					and absf(length / (TAU * middle) - DrainCurve.shown(share)) < 0.002, "%.3f" % (length / (TAU * middle)))
			if share > 0.0:
				var centre := (bubble.centre() - bubble.position) / bubble.drawn_scale / bubble.scale
				check("%s at %.2f: gone clockwise from the top" % [label, share],
						ring[-1].distance_to(centre + Vector2.UP * middle) < 0.05 and ring[0].distance_to(
						centre + Vector2.UP.rotated((1.0 - DrainCurve.shown(share)) * TAU) * middle) < 0.05,
						"%s to %s round %s" % [ring[0], ring[-1], centre])
			var color := PatienceColors.GREEN
			if share < 0.25:
				color = PatienceColors.RED
			elif share < 0.5:
				color = PatienceColors.YELLOW
			check("%s at %.2f: its colour" % [label, share], bubble.ring_color() == color, str(bubble.ring_color()))
		check("%s: outside the edge it has without" % label,
				is_equal_approx(bubble.ring_radius() - icons.ring_width * 0.5, icons.bubble_size * 0.5 + icons.border_width)
				and is_equal_approx(bubble.edge_width(), icons.border_width + icons.ring_width + icons.ring_line_width),
				"from %.1f, edge %.1f" % [bubble.ring_radius() - icons.ring_width * 0.5, bubble.edge_width()])

		customer.patience_share = 0.25
		await wait_frames(2)
		check("%s: a quarter left, it's still" % label, await _swing(bubble) == 0.0)
		var head := camera.unproject_position(customer.head_top())
		var tip := bubble.tail_tip()
		check("%s: the tail still ends just above the head" % label, absf(tip.x - head.x) < 2.0 and tip.y < head.y
				and head.y - tip.y <= icons.head_gap * bubble.scale.y + 1.0, "tip %s, head %s" % [tip, head])
		var size := bubble.drawn_scale * bubble.scale.x
		var radius := (icons.bubble_size * 0.5 + bubble.edge_width()) * size
		var below := tip.y - bubble.centre().y - radius
		check("%s: the tail shows below it" % label, below >= icons.tail_length * size - 0.5
				and below < icons.tail_length * size * 2.5, "%.1f px" % below)
		if part:
			var rect := bubble.offer_rect()
			var apart := rect.get_center().distance_to(bubble.centre())
			check("%s: the second bubble overlaps the edge a bit" % label, apart < radius + rect.size.x * 0.5
					and apart > radius, "%.1f apart, %.1f and %.1f" % [apart, radius, rect.size.x * 0.5])

		customer.patience_share = 0.24
		await wait_frames(2)
		var swing := await _swing(bubble)
		check("%s: less than a quarter, it shakes a little" % label, swing > deg_to_rad(icons.cross_shake_degrees) * 0.7
				and swing <= deg_to_rad(icons.cross_shake_degrees) + 0.001, "%.1f degrees" % rad_to_deg(swing))
		check("%s: about the tail's tip" % label, bubble.tail_tip().distance_to(tip) < 0.5,
				"%s, was %s" % [bubble.tail_tip(), tip])
	customer.shake_head()
	var most := 0.0
	for i in ceili(customer.head_shake_time * FPS):
		await wait_frames(1)
		most = maxf(most, absf(bubble.rotation))
	check("it still swings with a head shake", most > 0.2, "%.2f" % most)
	customer.offer = null
	customer.has_patience = false
	customer.patience_share = 1.0
	await wait_frames(2)
	check("no patience again: no ring, and it stands straight", not bubble.has_ring
			and bubble.edge_width() == icons.border_width and is_zero_approx(bubble.rotation))


## Households at two homes as far apart as the board's yellow and green ones, seen from about
## where its camera is.
func _households() -> void:
	var world := make_world()
	camera = Camera3D.new()
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0, 16, 11), Vector3.ZERO)
	camera.current = true
	icons = CustomerIcons.new()
	world.add_child(icons)
	var homes: Array[Home] = []
	for x: float in [-2.1, 2.1]:
		var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
		home.style = Home.Style.MUSHROOM
		home.has_mailbox = false
		home.has_yard = false
		# Clear of the house, which would push them off their places.
		home.customer_distance = 1.0
		home.position = Vector3(x, 0, -1.7)
		world.add_child(home)
		homes.append(home)
	spawner = CustomerSpawner.new()
	spawner.auto_start = false
	spawner.waiting_count = 0
	spawner.patience = 60.0
	world.add_child(spawner)
	await wait_frames(2)
	spawner.start()
	await _one_bubble(homes[0])
	await _served(homes[0])
	await _side_by_side(homes)
	await _gold(homes[0])
	world.free()


func _one_bubble(home: Home) -> void:
	var people := (await _put_out(home, [FISHBOWL, POND, FIREWOOD])).customers.duplicate()
	var bubble := icons.bubble_for(people[0])
	check("a household shares one bubble", icons.bubbles().size() == 1 and bubble != null
			and people.all(func(c: Character) -> bool: return icons.bubble_for(c) == bubble),
			"%d bubbles" % icons.bubbles().size())
	check("with everyone's order, in the order they stand", _shows(bubble, [FISHBOWL, POND, FIREWOOD]))
	var metre := icons.bubble_size / icons.world_size * bubble.drawn_scale * bubble.scale.x
	for i in people.size():
		var head := camera.unproject_position(people[i].head_top())
		check("order %d is over its person" % i, absf(bubble.picture_centre(i).x - head.x) < 0.15 * metre,
				"%.0f, head at %.0f" % [bubble.picture_centre(i).x, head.x])
	check("one tail, over the middle of them", _is_over(bubble, people), str(bubble.tail_tip()))
	var highest := INF
	for person in people:
		highest = minf(highest, camera.unproject_position(person.head_top()).y)
	check("clear of the highest head", bubble.tail_tip().y < highest, "%.0f, head at %.0f" % [bubble.tail_tip().y, highest])
	check("wider for each past the first", absf(_wide(bubble) - icons.world_size - 2.0 * icons.part_spacing) < 0.02,
			"%.2f m" % _wide(bubble))

	check("firewood and a fishbowl have no tag", not bubble.tag_rect(0).has_area() and not bubble.tag_rect(2).has_area())
	var pictures: Array[Texture2D] = []
	for ingredient in _item(POND).ingredients:
		pictures.append(ItemPicture.sticker_for(ingredient.model))
	var tag := bubble.tag_rect(1)
	check("a recipe of three has three pictures on its tag", pictures.size() == 3
			and bubble.parts[1].ingredients == pictures, str(bubble.parts[1].ingredients.size()))
	check("on top of its own part", tag.has_area() and absf(tag.get_center().x - bubble.picture_centre(1).x) < 0.5
			and tag.end.y > bubble.body_rect().position.y
			and tag.end.y < bubble.body_rect().position.y + bubble.edge_width() * bubble.scale.y,
			"%s on %s" % [tag, bubble.body_rect()])

	var household := (people[0] as Character).household
	var straight := 2.0 * icons.part_spacing / icons.world_size * icons.bubble_size
	var whole := 2.0 * straight + TAU * bubble.ring_radius()
	for share: float in [0.75, 0.5, 0.3]:
		household.waited = household.patience * (1.0 - share)
		await wait_frames(2)
		var ring := bubble.ring_points()
		var length := _length(ring)
		check("a ring for three at %.2f: the household's share" % share, bubble.has_ring
				and absf(length / whole - DrainCurve.shown(share)) < 0.005, "%.3f" % (length / whole))
		check("ending at the top middle", absf(ring[-1].x) < 0.05 and ring[-1].y < ring[ring.size() / 2].y,
				str(ring[-1]))
		if share == 0.5:
			check("half the time gone: only up the left side", ring[0].x < 0.0 and ring[0].y > ring[-1].y
					and Array(ring).all(func(at: Vector2) -> bool: return at.x < 1.0), str(ring[0]))
	(people[2] as Character).shake_head()
	var most := 0.0
	for i in ceili(people[2].head_shake_time * FPS):
		await wait_frames(1)
		most = maxf(most, absf(bubble.rotation))
	check("it swings when any of them shakes their head", most > 0.2, "%.2f" % most)
	await _clear(household)
	check("it goes with them", icons.bubbles().is_empty())


## The bubble's place and width as one, another, and two at once are served.
func _served(home: Home) -> void:
	for gone: Array in [[0], [1], [2], [0, 2], [0, 1]]:
		var orders := [FISHBOWL, TANK, FIREWOOD]
		var household := await _put_out(home, orders)
		var people := household.customers.duplicate()
		var bubble := icons.bubble_for(people[1])
		var from := bubble.tail_tip().x
		var from_wide := _wide(bubble)
		var left := people.duplicate()
		for i: int in gone:
			_serve(people[i])
			left.erase(people[i])
			orders[i] = ""
		orders = orders.filter(func(path: String) -> bool: return path != "")
		await wait_frames(1)
		var label := "%s served" % str(gone)
		check("%s: their part goes, in the same bubble" % label, _shows(bubble, orders)
				and icons.bubble_for(people[gone[0]]) == null and icons.bubble_for(left[0]) == bubble)
		check("%s: it doesn't jump" % label, absf(bubble.tail_tip().x - from) < 2.0
				and absf(_wide(bubble) - from_wide) < 0.05, "%.2f m, was %.2f" % [_wide(bubble), from_wide])
		await wait_seconds(icons.slide_time * 0.5)
		var wide := icons.world_size + (left.size() - 1) * icons.part_spacing
		check("%s: halfway, it's still closing up" % label, _wide(bubble) < from_wide - 0.2
				and _wide(bubble) > wide + 0.2, "%.2f m of %.2f to %.2f" % [_wide(bubble), from_wide, wide])
		var to := _middle_x(left)
		if absf(to - from) > 2.0:
			var part := (bubble.tail_tip().x - from) / (to - from)
			check("%s: and on its way" % label, part > 0.2 and part < 0.8, "%.2f of the way" % part)
		await wait_seconds(icons.slide_time * 0.5 + 0.05)
		check("%s: then it's over the middle of the rest" % label, _is_over(bubble, left)
				and absf(_wide(bubble) - wide) < 0.02, "%s, %.2f m" % [bubble.tail_tip(), _wide(bubble)])
		await _clear(household)

	# Another one while it's still sliding.
	var household := await _put_out(home, [FISHBOWL, TANK, FIREWOOD])
	var people := household.customers.duplicate()
	var bubble := icons.bubble_for(people[2])
	_serve(people[0])
	await wait_seconds(icons.slide_time * 0.5)
	var tip := bubble.tail_tip().x
	var wide := _wide(bubble)
	_serve(people[1])
	await wait_frames(1)
	check("another served as it slides: it goes on from there", _shows(bubble, [FIREWOOD])
			and absf(bubble.tail_tip().x - tip) < 4.0 and absf(_wide(bubble) - wide) < 0.15,
			"%.0f, was %.0f" % [bubble.tail_tip().x, tip])
	await wait_seconds(icons.slide_time + 0.05)
	check("and ends over the last", _is_over(bubble, [people[2]]) and absf(_wide(bubble) - icons.world_size) < 0.02)
	await _clear(household)


## The widest there are, at the pulse's biggest.
func _side_by_side(homes: Array[Home]) -> void:
	var households: Array[Household] = []
	for home in homes:
		households.append(await _put_out(home, [POND, POND, POND]))
	var bubble := icons.bubble_for(households[0].customers[0])
	for i in 2:
		check("tags side by side don't overlap", bubble.tag_rect(i).has_area()
				and not bubble.tag_rect(i).intersects(bubble.tag_rect(i + 1)),
				"%s, %s" % [bubble.tag_rect(i), bubble.tag_rect(i + 1)])
	var tight := bubble.tag_rect(0).size.x / bubble.drawn_scale
	check("the middle one stands higher, over its own part", bubble.tag_rect(1).position.y < bubble.tag_rect(0).position.y
			and absf(bubble.tag_rect(1).get_center().x - bubble.picture_centre(1).x) < 0.5)
	# Only the outer two: their tags are full size, and as far out as they get.
	for household in households:
		household.customers[1].wanted_item = _item(FISHBOWL)
	await wait_frames(2)
	var full := bubble.tag_rect(0).size.x / bubble.drawn_scale
	check("they're no smaller for it than with room", absf(full - tight) < 0.5, "%.1f and %.1f" % [tight, full])
	var ends: Array[float] = []
	for i in 2:
		var one := icons.bubble_for(households[i].customers[0])
		var side := 1.0 if i == 0 else -1.0
		var out := 0.0
		for rect: Rect2 in [one.body_rect(), one.tag_rect(0), one.tag_rect(2)]:
			out = maxf(out, maxf(side * (rect.position.x - one.position.x), side * (rect.end.x - one.position.x)))
		ends.append(one.position.x + side * out / one.drawn_scale * (1.0 + icons.pulse_amount))
	check("two for three, side by side, don't touch", ends[0] < ends[1], "%.1f and %.1f" % [ends[0], ends[1]])
	for household in households:
		await _clear(household)


func _gold(home: Home) -> void:
	var household := await _put_out(home, [TANK])
	var customer := household.customers[0]
	var bubble := icons.bubble_for(customer)
	var edge := bubble.edge_width()
	customer.offer = CopterBook.book().parts[0]
	await wait_frames(2)
	check("the gold customer: the same edge as anyone, and their part beside it", bubble.has_ring
			and bubble.edge_width() == edge and bubble.offer == ItemPicture.sticker_for(customer.offer.model)
			and bubble.offer_rect().has_area())
	check("and clear of the tag", not bubble.offer_rect().intersects(bubble.tag_rect(0)),
			"%s, %s" % [bubble.offer_rect(), bubble.tag_rect(0)])
	await _clear(household)


## Puts out a household wanting the items at [param orders], and waits till they've landed
## and have their bubble.
func _put_out(home: Home, orders: Array) -> Household:
	var items: Array[DeliveryItem] = []
	for path: String in orders:
		items.append(_item(path))
	var household := spawner.put_out_household(home, items, true)
	for customer in household.customers:
		# They'd hop, and take the bubble with them.
		for nag in customer.find_children("*", "CustomerNag", true, false):
			nag.free()
	await until(household.is_landed, 3.0)
	await wait_frames(3)
	return household


func _serve(customer: Character) -> void:
	customer.has_package = true


## Has everyone of [param household] gone, and their home free.
func _clear(household: Household) -> void:
	for customer: Variant in household.customers.duplicate() + household.home.get_tree().get_nodes_in_group(&"characters"):
		if is_instance_valid(customer) and (customer as Character).household == household:
			(customer as Character).queue_free()
	await wait_frames(3)


func _item(path: String) -> DeliveryItem:
	return load(path) as DeliveryItem


## Whether [param bubble] has the items at [param orders] in it, from left to right.
func _shows(bubble: CustomerIcons.Bubble, orders: Array) -> bool:
	if bubble.parts.size() != orders.size():
		return false
	for i in orders.size():
		var item := _item(orders[i])
		if bubble.parts[i].texture != ItemPicture.sticker_for(item.model) or bubble.parts[i].fill != item.color \
				or (i > 0 and bubble.picture_centre(i).x <= bubble.picture_centre(i - 1).x):
			return false
	return true


## The middle of [param people]'s heads on the screen, from left to right.
func _middle_x(people: Array) -> float:
	var x := 0.0
	for person: Character in people:
		x += camera.unproject_position(person.head_top()).x / people.size()
	return x


func _is_over(bubble: CustomerIcons.Bubble, people: Array) -> bool:
	return absf(bubble.tail_tip().x - _middle_x(people)) < 2.0


## How wide [param bubble] is without its edge, in metres, unpulsed.
func _wide(bubble: CustomerIcons.Bubble) -> float:
	var pixels := bubble.body_rect().size.x / bubble.drawn_scale / bubble.scale.x - bubble.edge_width() * 2.0
	return pixels / icons.bubble_size * icons.world_size


func _length(line: PackedVector2Array) -> float:
	var length := 0.0
	for i in range(1, line.size()):
		length += line[i - 1].distance_to(line[i])
	return length


## The furthest [param bubble] turns to the side it turns to least, over two shakes: 0 if
## it doesn't go both ways.
func _swing(bubble: CustomerIcons.Bubble) -> float:
	var left := 0.0
	var right := 0.0
	for i in ceili(2.0 * FPS / icons.cross_shake_rate):
		await wait_frames(1)
		left = maxf(left, -bubble.rotation)
		right = maxf(right, bubble.rotation)
	return minf(left, right)


## How wide [param customer]'s bubble looks in the world, in metres, unpulsed: its
## width in pixels against two points a metre apart at the head.
func _metres_wide(customer: Character) -> float:
	var side := camera.global_basis.x * 0.5
	var head := customer.head_top()
	var metre := camera.unproject_position(head + side).distance_to(camera.unproject_position(head - side))
	return icons.bubble_size * icons.bubble_for(customer).scale.x / metre


func _add(world: Node3D, folk_name: String, at: Vector3, customer: bool, item: DeliveryItem) -> Character:
	var c: Character = (load(CHARACTER) as PackedScene).instantiate()
	c.name = folk_name
	c.is_customer = customer
	c.routine = Character.Routine.STAND
	c.position = at
	c.wanted_item = item
	world.add_child(c)
	return c
