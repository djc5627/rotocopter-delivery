extends GameTest
## Where OrderTickets sits on the real board: with every slot filled, each
## ticket (a recipe's, with its tab and its NEXT label) is on screen, clear of the HUD's strip and
## of the phone controls' debug buttons, on a 16:9, a 4:3 and a phone-shaped
## screen. Nothing of the orders is left standing on the post office.

const SHAPES := [Vector2i(1152, 648), Vector2i(1152, 864), Vector2i(1404, 648)]


func run() -> void:
	var level := load_level()
	await wait_frames(3)
	var row := level.find_children("*", "OrderTickets", true, false).front() as OrderTickets
	var hud := level.find_children("*", "Hud", true, false).front() as Hud
	var touch := level.find_children("*", "TouchControls", true, false).front() as TouchControls
	check("the board has order tickets", row != null)
	if row == null:
		return
	# Fill every slot with orders ahead.
	var spawner := level.find_children("*", "CustomerSpawner", true, false).front() as CustomerSpawner
	spawner.wave_times = PackedFloat32Array([60.0])
	spawner.wave_sizes = PackedInt32Array([row.max_tickets])
	# The orders ahead are already drawn.
	spawner._upcoming.fill(load("res://data/items/glowing_tank.tres"))
	var filled := await until(func() -> bool: return row.next_tickets().size() == row.max_tickets, 3.0)
	check("every slot is filled", filled, "%d next" % row.next_tickets().size())
	spawner._upcoming.fill(load("res://data/items/glowing_tank.tres"))
	await wait_frames(3)
	check("with a recipe each", row.next_tickets().all(func(ticket: Control) -> bool:
			return row.ticket_ingredients(ticket).size() == 2))
	hud.deliveries.score = 9999
	hud.deliveries.score_changed.emit(9999)
	var camera := root.get_camera_3d()
	var signs := level.find_children("*", "BinSign", true, false)
	check("setup: the bins have signs", signs.size() >= 3, "%d" % signs.size())
	var buttons: Array[StringName] = [TouchControls.SKIP, TouchControls.NEXT_MAP, TouchControls.PREVIOUS_MAP]
	for shape: Vector2i in SHAPES:
		root.size = shape
		await wait_frames(3)
		var screen := root.get_visible_rect()
		var strip := hud.strip_rect().merge(hud.dial_rect())
		for sign: BinSign in signs:
			var place := _on_screen(camera, sign)
			check("%s: the HUD is clear of %s's sign" % [shape, sign.get_parent().name], not place.intersects(strip),
					"%s, HUD %s" % [place, strip])
		var last_end := -INF
		for ticket in row.next_tickets():
			var rect := row.ticket_rect(ticket)
			check("%s: ticket on screen" % shape, screen.encloses(rect), "%s in %s" % [rect, screen])
			check("%s: ticket clear of the HUD" % shape, not rect.intersects(strip), "%s, HUD %s" % [rect, strip])
			check("%s: tickets don't overlap" % shape, rect.position.x >= last_end, "%s after %.1f" % [rect, last_end])
			last_end = rect.end.x
			for id in buttons:
				var spot := touch.button_center(id)
				check("%s: ticket above the %s button" % [shape, id],
						rect.end.y <= spot.y - touch.skip_radius, "%s, button %s" % [rect, spot])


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
