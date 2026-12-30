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
## who offers a copter part has a smaller bubble with the part's sticker that overlaps theirs,
## pulses with it, and stays on the screen at either side of it. A customer whose patience can
## run out has a bar over the bubble: as much of it as DrainCurve shows of what they have left,
## from the left, green, then yellow under a half and red under a quarter. Under a quarter the
## bubble shakes about the tail's tip, which stays where it was.
##
## In a Household everyone has a round part and a tail of their own over their head, apart from
## the next, under one bar for all of them. When some are served theirs go, the others stay
## where they are, and the bar closes up over slide_time, also from halfway through that. A
## recipe of two or more ingredients has them on a tag, which don't overlap, and the bubbles
## of three at the yellow and green homes don't touch.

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
	check("no part: no second bubble", bubble.offer == null and not bubble.offer_rect().has_area())
	var part := CopterBook.book().parts[0]
	customer.offer = part
	await wait_frames(2)
	check("a part: its sticker, in the same bubble node", bubble.offer == ItemPicture.sticker_for(part.model)
			and icons.bubble_for(customer) == bubble and bubble.texture == ItemPicture.sticker_for(null))
	var head := camera.unproject_position(customer.head_top())
	var tip := bubble.tail_tip()
	check("a part: the tail still ends just above the head", absf(tip.x - head.x) < 2.0 and tip.y < head.y
			and head.y - tip.y <= icons.head_gap * bubble.scale.y + 1.0, "tip %s, head %s" % [tip, head])
	var radius := (icons.bubble_size * 0.5 + icons.border_width) * bubble.drawn_scale * bubble.scale.x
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
	check("no part again: back to one bubble", not bubble.offer_rect().has_area())


## [param customer]'s patience runs out, without and with a part to offer.
func _patience(customer: Character) -> void:
	var bubble := icons.bubble_for(customer)
	customer.patience_share = 0.1
	await wait_frames(2)
	check("waits forever: no bar", not bubble.has_bar and not bubble.bar_rect().has_area())
	check("waits forever: never shakes", await _swing(bubble) == 0.0)
	customer.has_patience = true
	for part: CopterPart in [null, CopterBook.book().parts[0]]:
		customer.offer = part
		var label := "bar, a part" if part else "bar"
		for share: float in [1.0, 0.75, 0.5, 0.49, 0.25, 0.24, 0.1, 0.0]:
			customer.patience_share = share
			await wait_frames(2)
			var bar := bubble.bar_rect().grow(-icons.bar_border_width * bubble.drawn_scale * bubble.scale.x)
			var left := bubble.time_rect()
			check("%s at %.2f: as much as DrainCurve shows" % [label, share], bubble.has_bar
					and absf(left.size.x / bar.size.x - DrainCurve.shown(share)) < 0.002, "%.3f" % (left.size.x / bar.size.x))
			check("%s at %.2f: from the left" % [label, share], left.position.distance_to(bar.position) < 0.05
					and absf(left.end.y - bar.end.y) < 0.05, "%s in %s" % [left, bar])
			var color := PatienceColors.GREEN
			if share < 0.25:
				color = PatienceColors.RED
			elif share < 0.5:
				color = PatienceColors.YELLOW
			check("%s at %.2f: its colour" % [label, share], bubble.bar_color() == color, str(bubble.bar_color()))
		check("%s: over the bubble, as wide, and joined to it" % label, bubble.bar_rect().end.y <= bubble.body_rect().position.y
				+ icons.border_width * bubble.scale.y and absf(bubble.bar_rect().get_center().x - bubble.centre().x) < 0.5
				and absf(bubble.bar_rect().size.x - bubble.body_rect().size.x) < 2.0,
				"%s over %s" % [bubble.bar_rect(), bubble.body_rect()])

		customer.patience_share = 0.25
		await wait_frames(2)
		check("%s: a quarter left, it's still" % label, await _swing(bubble) == 0.0)
		var head := camera.unproject_position(customer.head_top())
		var tip := bubble.tail_tip()
		check("%s: the tail still ends just above the head" % label, absf(tip.x - head.x) < 2.0 and tip.y < head.y
				and head.y - tip.y <= icons.head_gap * bubble.scale.y + 1.0, "tip %s, head %s" % [tip, head])
		var size := bubble.drawn_scale * bubble.scale.x
		var radius := (icons.bubble_size * 0.5 + icons.border_width) * size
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
	check("no patience again: no bar, and it stands straight", not bubble.has_bar
			and is_zero_approx(bubble.rotation))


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
	await _a_bubble_each(homes[0])
	await _served(homes[0])
	await _side_by_side(homes)
	await _gold(homes[0])
	world.free()


func _a_bubble_each(home: Home) -> void:
	var people := (await _put_out(home, [FISHBOWL, POND, FIREWOOD])).customers.duplicate()
	var bubble := icons.bubble_for(people[0])
	check("a household has one Bubble node", icons.bubbles().size() == 1 and bubble != null
			and people.all(func(c: Character) -> bool: return icons.bubble_for(c) == bubble),
			"%d bubbles" % icons.bubbles().size())
	check("with everyone's order, in the order they stand", _shows(bubble, [FISHBOWL, POND, FIREWOOD]))
	for i in people.size():
		var head := camera.unproject_position(people[i].head_top())
		check("%d has a tail and a round part over their own head" % i, absf(bubble.tail_tip(i).x - head.x) < 3.0
				and absf(bubble.centre(i).x - bubble.tail_tip(i).x) < 0.5,
				"%s and %s, head at %s" % [bubble.tail_tip(i), bubble.centre(i), head])
		check("%d: clear of the head" % i, bubble.tail_tip(i).y < head.y, "%.0f, head at %.0f" % [bubble.tail_tip(i).y, head.y])
	var round := (icons.bubble_size + icons.border_width * 2.0) * bubble.scale.x * bubble.drawn_scale
	for i in 2:
		check("%d and %d don't touch" % [i, i + 1], bubble.centre(i + 1).x - bubble.centre(i).x > round,
				"%.1f apart, %.1f wide" % [bubble.centre(i + 1).x - bubble.centre(i).x, round])

	check("firewood and a fishbowl have no tag", not bubble.tag_rect(0).has_area() and not bubble.tag_rect(2).has_area())
	var pictures: Array[Texture2D] = []
	for ingredient in _item(POND).ingredients:
		pictures.append(ItemPicture.sticker_for(ingredient.model))
	var tag := bubble.tag_rect(1)
	check("a recipe of three has three pictures on its tag", pictures.size() == 3
			and bubble.parts[1].ingredients == pictures, str(bubble.parts[1].ingredients.size()))
	check("on the bar, over its own person", tag.has_area() and absf(tag.get_center().x - bubble.centre(1).x) < 0.5
			and tag.end.y > bubble.bar_rect().position.y and tag.end.y < bubble.bar_rect().get_center().y,
			"%s on %s" % [tag, bubble.bar_rect()])

	var household := (people[0] as Character).household
	for share: float in [0.75, 0.5, 0.3]:
		household.waited = household.patience * (1.0 - share)
		await wait_frames(2)
		var bar := bubble.bar_rect()
		var inside := bar.size.x - icons.bar_border_width * 2.0 * bubble.drawn_scale * bubble.scale.x
		check("one bar for three at %.2f: the household's share" % share, bubble.has_bar
				and absf(bubble.time_rect().size.x / inside - DrainCurve.shown(share)) < 0.005,
				"%.3f" % (bubble.time_rect().size.x / inside))
		check("from the first to the last", _spans(bubble), "%s over %s" % [bar, bubble.body_rect()])
	(people[2] as Character).shake_head()
	var most := 0.0
	for i in ceili(people[2].head_shake_time * FPS):
		await wait_frames(1)
		most = maxf(most, absf(bubble.rotation))
	check("it swings when any of them shakes their head", most > 0.2, "%.2f" % most)
	await _clear(household)
	check("it goes with them", icons.bubbles().is_empty())


## Who's left, and the bar, as one, another, and two at once are served.
func _served(home: Home) -> void:
	for gone: Array in [[0], [1], [2], [0, 2], [0, 1]]:
		var orders := [FISHBOWL, TANK, FIREWOOD]
		var household := await _put_out(home, orders)
		var people := household.customers.duplicate()
		var bubble := icons.bubble_for(people[1])
		var from := bubble.bar_rect()
		var left := people.duplicate()
		for i: int in gone:
			_serve(people[i])
			left.erase(people[i])
			orders[i] = ""
		orders = orders.filter(func(path: String) -> bool: return path != "")
		await wait_frames(1)
		var label := "%s served" % str(gone)
		check("%s: theirs goes, in the same Bubble" % label, _shows(bubble, orders)
				and icons.bubble_for(people[gone[0]]) == null and icons.bubble_for(left[0]) == bubble)
		check("%s: the others stay over their people" % label, _is_over(bubble, left), str(bubble.tail_tip()))
		check("%s: the bar doesn't jump" % label, absf(bubble.bar_rect().position.x - from.position.x) < 4.0
				and absf(bubble.bar_rect().end.x - from.end.x) < 4.0, "%s, was %s" % [bubble.bar_rect(), from])
		await wait_seconds(icons.slide_time * 0.5)
		if gone != [1]:
			check("%s: halfway, it's still closing up" % label, bubble.bar_rect().size.x < from.size.x - 6.0
					and bubble.bar_rect().size.x > bubble.body_rect().size.x + 6.0,
					"%.0f of %.0f to %.0f" % [bubble.bar_rect().size.x, from.size.x, bubble.body_rect().size.x])
		await wait_seconds(icons.slide_time * 0.5 + 0.05)
		check("%s: then it's over the rest" % label, _spans(bubble) and _is_over(bubble, left),
				"%s over %s" % [bubble.bar_rect(), bubble.body_rect()])
		await _clear(household)

	# Another one while it's still closing up.
	var household := await _put_out(home, [FISHBOWL, TANK, FIREWOOD])
	var people := household.customers.duplicate()
	var bubble := icons.bubble_for(people[2])
	_serve(people[0])
	await wait_seconds(icons.slide_time * 0.5)
	var was := bubble.bar_rect()
	_serve(people[1])
	await wait_frames(1)
	check("another served meanwhile: it goes on from there", _shows(bubble, [FIREWOOD])
			and absf(bubble.bar_rect().position.x - was.position.x) < 6.0 and absf(bubble.bar_rect().end.x - was.end.x) < 4.0,
			"%s, was %s" % [bubble.bar_rect(), was])
	await wait_seconds(icons.slide_time + 0.05)
	check("and ends over the last", _is_over(bubble, [people[2]]) and _spans(bubble))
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
	check("the middle one stands higher, over its own person", bubble.tag_rect(1).position.y < bubble.tag_rect(0).position.y
			and absf(bubble.tag_rect(1).get_center().x - bubble.centre(1).x) < 0.5)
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
		for rect: Rect2 in [one.body_rect(), one.bar_rect(), one.tag_rect(0), one.tag_rect(2)]:
			out = maxf(out, maxf(side * (rect.position.x - one.position.x), side * (rect.end.x - one.position.x)))
		ends.append(one.position.x + side * out / one.drawn_scale * (1.0 + icons.pulse_amount))
	check("two for three, side by side, don't touch", ends[0] < ends[1], "%.1f and %.1f" % [ends[0], ends[1]])
	for household in households:
		await _clear(household)


func _gold(home: Home) -> void:
	var household := await _put_out(home, [TANK])
	var customer := household.customers[0]
	var bubble := icons.bubble_for(customer)
	customer.offer = CopterBook.book().parts[0]
	await wait_frames(2)
	check("the gold customer: the same bar as anyone, and their part beside it", bubble.has_bar and bubble.offer == ItemPicture.sticker_for(customer.offer.model)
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
				or (i > 0 and bubble.centre(i).x <= bubble.centre(i - 1).x):
			return false
	return true


## Whether each of [param people] has the tail of their own part of [param bubble] over them.
func _is_over(bubble: CustomerIcons.Bubble, people: Array) -> bool:
	for i in people.size():
		if absf(bubble.tail_tip(i).x - camera.unproject_position((people[i] as Character).head_top()).x) >= 3.0:
			return false
	return bubble.parts.size() == people.size()


## Whether the bar goes from [param bubble]'s first to its last, and no further.
func _spans(bubble: CustomerIcons.Bubble) -> bool:
	var bar := bubble.bar_rect()
	var body := bubble.body_rect()
	return absf(bar.position.x - body.position.x) < 1.0 and absf(bar.end.x - body.end.x) < 1.0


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
