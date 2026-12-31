extends GameTest
## The CrateSigns overlay. A crate has no sign while it comes down, then a bubble with one
## sticker for each box it wants and a tick for each it has, and none once it's full or
## leaving. With a player near either crate both signs are cards, until the player is a
## little farther off than that. Only the crate that refused a box shakes, for a moment.
##
## On the board, with the crates where they'll stand: the cards of every pair of versions,
## the longest words included, are on screen, off each other and off the lamp bin and its
## sticker, with the words inside them, in four shapes of window and with the camera zoomed
## out. With too little room they shrink.
##
## The first part is a bare world with a camera and a plain Node3D for a player.

const CRATE := "res://entities/copter/part_crate.tscn"
const PACKAGE := "res://entities/package/package.tscn"
const LOB := preload("res://data/copter/versions/lob.tres")
const WIND := preload("res://data/copter/versions/wind.tres")
const BOWL := preload("res://data/items/fishbowl.tres")
const WOOD := preload("res://data/items/firewood.tres")
const PARKED := Vector3(0, 0, 12)
## 16:9, 16:10, 4:3 and 21:9, as big as the base window is in each.
const SHAPES: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1152, 720), Vector2i(1152, 864), Vector2i(1512, 648)]
const LEFT := Vector3(-14.0, 0, -7.25)
const RIGHT := Vector3(-8.85, 0, -7.25)
## The titles and lines of each part's two versions, from the spec. Not all are in the game yet.
const PAIRS := [
	[["Carry six", "Twice as many at once"], ["Travel light", "Run with one or none"]],
	[["Hold to lob", "Throw a box anywhere"], ["Wind up", "Hand over, go very fast"]],
	[["Pack anywhere", "Hold Use with your arms full"], ["Finds roll home", "What you gather comes to you"]],
	[["Freeze the town", "Honk: all stops for 10 s"], ["Everything's ready", "Honk: it's all there to gather"]],
]

var world: Node
var overlay: CrateSigns
var player: Node3D
var left: PartCrate
var right: PartCrate


func run() -> void:
	RunState.reset()
	await wait_frames(1)
	root.size = SHAPES[0]
	world = make_world()
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0, 14, 6.5), Vector3.ZERO)
	camera.current = true
	player = Node3D.new()
	player.position = PARKED
	player.add_to_group(&"players")
	world.add_child(player)
	overlay = CrateSigns.new()
	world.add_child(overlay)
	await _bubbles()
	await _cards()
	await _shaking()
	await _gone()
	_too_little_room()
	world.free()
	await _on_the_board()


func _bubbles() -> void:
	left = _crate(LOB, BOWL, Vector3(-3, 0, 0), 0.5)
	right = _crate(WIND, WOOD, Vector3(3, 0, 0), 0.5)
	player.global_position = left.global_position + Vector3(0, 0, 1.5)
	await wait_seconds(0.3)
	check("coming down: no signs, with a player beside it", not left.has_landed() and overlay.signs().is_empty())
	player.global_position = PARKED
	await wait_seconds(0.4)
	check("landed: a bubble for each", overlay.signs().size() == 2 and _all(false), "%d signs" % overlay.signs().size())
	var its := overlay.sign_for(left)
	var other := overlay.sign_for(right)
	if its == null or other == null:
		return
	check("each shows its own item, 3 times", its.sticker() == ItemPicture.sticker_for(BOWL.model)
			and other.sticker() == ItemPicture.sticker_for(WOOD.model) and its.stickers() == 3 and its.ticks() == 0)
	check("they're left and right, off each other", its.body.end.x < other.body.position.x, "%s, %s" % [its.body, other.body])
	left.take(_box(BOWL))
	await wait_frames(2)
	check("a box in: 1 tick and 2 stickers, on that one only", its.ticks() == 1 and its.stickers() == 2
			and other.ticks() == 0 and other.stickers() == 3, "%d and %d" % [its.ticks(), its.stickers()])


func _cards() -> void:
	var edge := overlay.card_range
	for crate: PartCrate in [left, right]:
		var side := -1.0 if crate == left else 1.0
		await _stand(crate, side * (edge + 0.1))
		check("just out of range: bubbles", _all(false))
		await _stand(crate, side * (edge - 0.1))
		check("near one: both are cards", _all(true) and overlay.signs().size() == 2)
		var its := overlay.sign_for(crate)
		check("it pops", its.scale.x < 1.0, str(its.scale.x))
		await _stand(crate, side * (edge + overlay.card_range_slack * 0.5))
		check("a step back: still cards", _all(true))
		await _stand(crate, side * (edge + overlay.card_range_slack + 0.1))
		check("away: bubbles again", _all(false))
		await wait_seconds(overlay.pop_time)
		check("then it's full size", its.scale.is_equal_approx(Vector2.ONE), str(its.scale))


func _shaking() -> void:
	var its := overlay.sign_for(left)
	for card: bool in [false, true]:
		player.global_position = left.global_position + Vector3(0, 0, 1.5) if card else PARKED
		await wait_frames(3)
		left.refuse()
		var far := 0.0
		for i in 10:
			await wait_frames(1)
			far = maxf(far, absf(its.position.x - its.tip.x))
		check("refused: it shakes, card %s" % card, its.is_card == card and far > 1.0, "%.1f px" % far)
		check("refused: the other doesn't", not overlay.sign_for(right).is_shaking())
		await wait_seconds(overlay.shake_time)
		check("refused: then it's still", its.position.is_equal_approx(its.tip))


func _gone() -> void:
	left.take(_box(BOWL))
	await wait_frames(2)
	check("one box to go: still there", overlay.sign_for(left) != null)
	left.take(_box(BOWL))
	await wait_frames(2)
	check("full: no sign, and the other's is still there", overlay.sign_for(left) == null and overlay.signs().size() == 1)
	check("full: a player at it opens no card", _all(false))
	right.spill()
	await wait_frames(2)
	check("leaving: no sign", overlay.signs().is_empty())


func _too_little_room() -> void:
	var tips: PackedVector2Array = [Vector2(40, 200), Vector2(60, 200)]
	var area := Rect2(6, 6, 200, 600)
	var rects := CrateSigns.lay_out(tips, Vector2(138, 88), 11, area, 6, 0.5)
	check("too little room: they shrink to fit", area.grow(0.01).encloses(rects[0]) and area.grow(0.01).encloses(rects[1])
			and not rects[0].intersects(rects[1]) and rects[0].size.x < 138.0, str(rects))


func _on_the_board() -> void:
	world = load_level()
	await wait_frames(3)
	disable_pests()
	overlay = CrateSigns.new()
	world.add_child(overlay)
	player = get_nodes_in_group(&"players")[0] as Node3D
	var rig := get_first_node_in_group(&"camera_rigs") as CameraRig
	var lamp := root.find_children("LampBin", "ItemBin", true, false)[0] as ItemBin
	for pair: Array in PAIRS:
		left = _crate(_version(pair[0]), BOWL, LEFT)
		right = _crate(_version(pair[1]), WOOD, RIGHT)
		await wait_frames(6)
		for shape in SHAPES:
			root.size = shape
			for zoomed: bool in [false, true]:
				rig.edge_out = 0.5 if zoomed else 0.0
				rig.edge_in = rig.edge_out
				# Jumps to its distance instead of easing there.
				rig._has_snapped = false
				player.global_position = RIGHT + Vector3(0, 0, 1.2)
				await wait_frames(3)
				check("setup: the window and the zoom are as asked", rig.is_zoomed_out() == zoomed
						and root.get_visible_rect().size.is_equal_approx(Vector2(shape)), str(root.get_visible_rect()))
				_check_cards("%s, %s%s" % [pair[1][0], shape, ", zoomed out" if zoomed else ""], lamp, rig.camera)
		left.free()
		right.free()


func _check_cards(label: String, lamp: ItemBin, camera: Camera3D) -> void:
	var a := overlay.sign_for(left)
	var b := overlay.sign_for(right)
	if a == null or b == null or not a.is_card or not b.is_card:
		check(label + ": two cards", false)
		return
	var screen := root.get_visible_rect()
	check(label + ": on screen and off each other", screen.encloses(a.body) and screen.encloses(b.body)
			and a.body.end.x <= b.body.position.x, "%s, %s" % [a.body, b.body])
	var sticker := (lamp._sign as BinSign).sticker()
	var edge := camera.unproject_position(lamp.to_global(Vector3(-0.5, 0, 0) * lamp.size_scale)).x
	for corner: Vector3 in [Vector3(-0.5, 0.5, 0), Vector3(-0.5, -0.5, 0)]:
		edge = minf(edge, camera.unproject_position(sticker.global_transform * (corner * lamp._sign.sticker_size)).x)
	check(label + ": left of the lamp bin and its sticker", b.body.end.x <= edge, "%.1f, it starts at %.1f" % [b.body.end.x, edge])
	var inside := true
	for its: CrateSigns.Sign in [a, b]:
		for rect in its.text_rects():
			var room := its.body.grow_individual(-overlay.border_width, 0, -overlay.border_width, 0)
			inside = inside and room.encloses(rect)
	check(label + ": the words are inside", inside, "%s, %s, title size %d" % [a.text_rects(), b.text_rects(), a.title_size])
	check(label + ": the cards match, at full size", is_equal_approx(a.body.size.y, b.body.size.y)
			and a.title_size == b.title_size and a.body_scale == 1.0, "%s, %.2f" % [a.body.size, a.body_scale])


## Whether every sign is a card, or none is.
func _all(card: bool) -> bool:
	return overlay.signs().all(func(its: CrateSigns.Sign) -> bool: return its.is_card == card)


## Puts the player [param aside] m to the right of [param crate].
func _stand(crate: PartCrate, aside: float) -> void:
	player.global_position = crate.global_position + Vector3.RIGHT * aside
	await wait_frames(2)


func _version(words: Array) -> PartVersion:
	var version := PartVersion.new()
	version.title = words[0]
	version.line = words[1]
	return version


func _crate(version: PartVersion, item: DeliveryItem, at: Vector3, drop := 0.02) -> PartCrate:
	var crate := (load(CRATE) as PackedScene).instantiate() as PartCrate
	crate.setup(version, item, 3)
	crate.drop_time = drop
	crate.position = at
	world.add_child(crate)
	return crate


## A sealed box of [param item], to put in by hand.
func _box(item: DeliveryItem) -> Package:
	var package := (load(PACKAGE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = item
	package.packed = true
	package.position = Vector3(0, 0.3, 8)
	world.add_child(package)
	return package
