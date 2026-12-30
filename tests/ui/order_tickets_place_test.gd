extends GameTest
## Where OrderTickets sits on the real board, with rush hour's seven orders at their widest
## (homes of three, three and one, a recipe of three each) beside the widest strip there is
## (two stars, and "Ring the bell!") and the ordinary one, with nine heads under it: on a
## 16:9, a 4:3 and a phone-shaped screen, and with a phone's notch, every card with its tabs
## and NEXT are on screen, clear of the Hud and of the phone controls' debug buttons, and
## the ingredients are big enough to read. An ordinary wave of four is full size.
## The HUD is clear of the bins' signs.

const SHAPES := [Vector2i(1152, 648), Vector2i(1152, 864), Vector2i(1404, 648)]
const FRIDAY := 4
## The least an ingredient's sticker may be, in pixels.
const READABLE := 10.5


func run() -> void:
	RunState.start_new_run(1234)
	RunState.cards.assign([&"beetle_rocks", &"three_part", &"surprise", &"rush_hour"])
	RunState.day_index = FRIDAY
	var level := load_level()
	disable_pests()
	await wait_frames(3)
	var row := level.get_node(^"OrderTickets") as OrderTickets
	var hud := level.get_node(^"Hud") as Hud
	var touch := level.find_children("*", "TouchControls", true, false).front() as TouchControls
	(level.get_node(^"Day") as Day).countdown_time = 600.0
	SideJobs.find(self).set_jobs([SideJob.GUARD, SideJob.RAIDER])
	hud.deliveries.score = 9999
	hud.deliveries.score_changed.emit(9999)
	var stub := Stub.new()
	stub.auto_start = false
	level.add_child(stub)
	row.spawner = stub
	var pond := load("res://data/items/mushroom_pond.tres") as DeliveryItem
	stub.households = [[pond, pond, pond], [pond, pond, pond], [pond]] as Array[Array]
	await wait_seconds(0.5)
	check("setup: seven orders, a recipe of three each, and nine heads", row.orders().size() == 7
			and row.orders().all(func(order: Control) -> bool: return row.order_ingredients(order).size() == 3)
			and hud.lose_heads() == 9, "%d orders, %d heads" % [row.orders().size(), hud.lose_heads()])
	var normal := root.size
	var usual := hud.strip_rect().size.x
	for text: String in ["", Hud.RING_TEXT]:
		if text:
			# As the Hud would, with nobody left out.
			hud.set_process(false)
			hud._customers_label.text = text
			hud._lay_out()
			check("setup: the strip is wider", hud.strip_rect().size.x > usual + 20.0, "%.0f, was %.0f" % [
					hud.strip_rect().size.x, usual])
		for shape: Vector2i in SHAPES:
			root.size = shape
			await wait_frames(3)
			for notch: float in [0.0, 44.0]:
				row.notch = notch
				await wait_frames(2)
				_check_place("%s, %s, notch %.0f" % [text if text else "count", shape, notch], row, hud, touch)
	root.size = normal
	row.notch = 0.0
	hud.set_process(true)
	await wait_frames(3)
	var camera := root.get_camera_3d()
	var signs := level.find_children("*", "BinSign", true, false)
	check("setup: the bins have signs", signs.size() >= 3, "%d" % signs.size())
	for sign: BinSign in signs:
		var place := _on_screen(camera, sign)
		check("the HUD is clear of %s's sign" % sign.get_parent().name, not place.intersects(hud.strip_rect())
				and not place.intersects(hud.dial_rect()), "%s, HUD %s" % [place, hud.strip_rect()])
	stub.households = [[pond, pond, pond], [pond]] as Array[Array]
	await wait_frames(2)
	check("an ordinary wave of four is full size", row.row_scale() == 1.0, "%.2f" % row.row_scale())


func _check_place(label: String, row: OrderTickets, hud: Hud, touch: TouchControls) -> void:
	var screen := root.get_visible_rect()
	var hud_parts: Array[Rect2] = [hud.strip_rect(), hud.dial_rect(), hud.lose_row_rect()]
	var rects: Array[Rect2] = [row.next_rect()]
	for card in row.cards():
		rects.append(row.card_rect(card))
	var last_end := -INF
	for rect in rects:
		check("%s: on screen, clear of the notch" % label, screen.encloses(rect)
				and rect.end.x <= screen.end.x - row.notch, "%s in %s" % [rect, screen])
		for part in hud_parts:
			check("%s: clear of the HUD" % label, part.has_area() and not rect.intersects(part), "%s, HUD %s" % [rect, part])
		check("%s: clear of the one before" % label, rect.position.x >= last_end, "%s after %.1f" % [rect, last_end])
		last_end = rect.end.x
		for id: StringName in [TouchControls.SKIP, TouchControls.NEXT_MAP, TouchControls.PREVIOUS_MAP]:
			var spot := touch.button_center(id)
			check("%s: above the %s button" % [label, id], rect.end.y <= spot.y - touch.skip_radius,
					"%s, button %s" % [rect, spot])
	var from := row.cards()[0].get_global_rect().position.x
	check("%s: the cards are hud_gap from the heads" % label, from >= hud.lose_row_rect().end.x + row.hud_gap - 0.1,
			"%.1f, heads to %.1f" % [from, hud.lose_row_rect().end.x])
	var ingredient := row.ingredient_size * row.row_scale()
	check("%s: the ingredients can be read" % label, ingredient >= READABLE, "%.1f px" % ingredient)


## What [param sign] covers of the screen, as a rectangle.
func _on_screen(camera: Camera3D, sign: BinSign) -> Rect2:
	var place := Rect2()
	for mesh: MeshInstance3D in sign.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		var box := mesh.get_aabb()
		for i in 8:
			var point := camera.unproject_position(mesh.global_transform * box.get_endpoint(i))
			place = place.expand(point) if place.has_area() or place.position != Vector2.ZERO else Rect2(point, Vector2.ZERO)
	return place


class Stub:
	extends CustomerSpawner
	var households: Array[Array] = []

	func upcoming_households() -> Array[Array]:
		return households
