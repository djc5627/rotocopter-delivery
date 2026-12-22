extends GameTest
## The elf's hearts (ElfHearts): what a hit takes, its push, the blink, what the
## elf keeps and what it stops; and being knocked out, up to coming back at its
## spawn. Nothing in a bare world hits an elf, so each check calls hit().
##
## A bare world (no camera) with a fresh elf for each part, then the real board
## for where it comes back. Lying there and coming back are shortened (and read
## back from the node) to keep the test quick.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PATCH_SCENE := "res://world/props/spore_patch/spore_patch.tscn"
const SPORE_JAR := "res://data/items/spore_jar.tres"
## Where each bare-world elf starts, and so comes back.
const SPAWN := Vector3(3, 0, 2)
const LEFT_KEY := KEY_A

var world: Node3D
var elf: Elf
var hearts: ElfHearts


func run() -> void:
	await wait_frames(1)
	world = make_world()
	await _hit_and_push()
	await _invulnerable()
	await _keeps_its_box()
	await _stops_harvest()
	await _knocked_out()
	await _knocked_out_blinking()
	await _spot_taken()
	world.free()
	await _on_the_board()


## A hit takes its damage and pushes the elf along it, and the push doesn't stay.
func _hit_and_push() -> void:
	await _new_elf()
	check("it starts with all its hearts", hearts.count() == hearts.max_hearts, "%d" % hearts.count())
	var left := []
	hearts.hurt.connect(func(count: int) -> void: left.append(count))
	var from := elf.global_position
	check("a hit counts", hearts.hit(1, Vector3(1, 0.5, 0)))
	check("and takes its damage", hearts.count() == hearts.max_hearts - 1 and left == [hearts.max_hearts - 1],
			"%d left, hurt %s" % [hearts.count(), left])
	check("the hearts row is to show", is_equal_approx(hearts.shown_for(), hearts.show_time), "%.2f s" % hearts.shown_for())
	await wait_seconds(hearts.knockback_time + 0.1)
	var moved := elf.global_position - from
	check("it's pushed knockback_distance along the attack", absf(moved.x - hearts.knockback_distance) < 0.1
			and absf(moved.z) < 0.05, "%s" % moved)
	from = elf.global_position
	await wait_seconds(0.3)
	check("and then stands still", flat(elf.global_position - from).length() < 0.01,
			"moved %s" % (elf.global_position - from))


## Nothing hurts it for invulnerable_time after a hit, and it blinks meanwhile.
func _invulnerable() -> void:
	await _new_elf()
	hearts.hit(1, Vector3.RIGHT)
	var hidden := 0
	var frames := int((hearts.invulnerable_time - 0.1) * FPS)
	for i in frames:
		await physics_frame
		hidden += 0 if elf.visual().visible else 1
	check("it blinks, hidden about half the time", absf(float(hidden) / frames - 0.5) < 0.15,
			"%d of %d frames" % [hidden, frames])
	check("a second hit within invulnerable_time does nothing", not hearts.can_be_hit()
			and not hearts.hit(1, Vector3.RIGHT) and hearts.count() == hearts.max_hearts - 1, "%d left" % hearts.count())
	await wait_seconds(0.2)
	check("it's done blinking", elf.visual().visible)
	check("and one after it counts", hearts.hit(1, Vector3.RIGHT) and hearts.count() == hearts.max_hearts - 2,
			"%d left" % hearts.count())


## A hit leaves its box in its arms; the last one drops it, still full.
func _keeps_its_box() -> void:
	await _new_elf()
	hearts.invulnerable_time = 0.1
	var jar := load(SPORE_JAR) as DeliveryItem
	var box := make_open_box(jar, 2, SPAWN + Vector3(0, 0, -5), world)
	elf._pick_up(box)
	hearts.hit(1, Vector3.RIGHT)
	await wait_seconds(0.3)
	check("a carrier that's hit keeps its box", elf.carried_package() == box and box.count == 2,
			"holds %s" % elf.carried_package())
	var at := elf.global_position
	check("a hit for more than it has knocks it out", hearts.hit(hearts.count() + 1, Vector3.RIGHT)
			and hearts.count() == 0 and hearts.is_knocked_out(), "%d left" % hearts.count())
	check("and it lets go of the box", not elf.is_carrying())
	await until(func() -> bool: return box.loose_time() > 0.3, 3.0)
	# It starts from its arms, so a hit from the side lands it a little ahead too.
	var away := flat(box.global_position - at)
	check("which lands about drop_distance along the attack", absf(away.length() - hearts.drop_distance) < 0.4
			and away.normalized().dot(Vector3.RIGHT) > 0.9, "%s" % away)
	check("with everything still in it", box.is_open_box() and box.item == jar and box.count == 2,
			"%d in it" % box.count)
	box.free()


## A hit stops a harvest, and Use still being held doesn't start it again.
func _stops_harvest() -> void:
	await _new_elf()
	# Or the push could take it out of reach, which stops a harvest too.
	hearts.knockback_distance = 0.0
	var patch := add_scene(PATCH_SCENE, SPAWN + Vector3(0, 0, -1), world) as ItemBin
	patch.harvest_time = 0.4
	patch.regrow_time = 100.0
	await wait_frames(3)
	var stock := patch.stock()
	Input.action_press("p1_use")
	await wait_seconds(patch.harvest_time * 0.5)
	check("setup: it's harvesting", elf.gather().harvest_bin() == patch and elf.gather().progress() > 0.2,
			"%.2f done" % elf.gather().progress())
	hearts.hit(1, Vector3.RIGHT)
	await wait_seconds(patch.harvest_time * 1.5)
	check("a hit stops the harvest with Use still held", elf.use_held() and elf.gather().harvest_bin() == null
			and patch.stock() == stock and get_nodes_in_group(&"packages").is_empty(),
			"stock %d of %d" % [patch.stock(), stock])
	Input.action_release("p1_use")
	await wait_frames(2)
	Input.action_press("p1_use")
	await wait_seconds(patch.harvest_time * 0.5)
	check("a new press starts it again", elf.gather().harvest_bin() == patch)
	Input.action_release("p1_use")
	await wait_frames(2)
	patch.free()


## Knocked out while walking, away from its spawn: it lies there, vanishes, and
## comes back at its spawn on its feet.
func _knocked_out() -> void:
	await _new_elf()
	hearts.lie_time = 0.6
	hearts.respawn_time = 1.4
	var came := [0]
	hearts.came_back.connect(func() -> void: came[0] += 1)
	elf.global_position = SPAWN + Vector3(8, 0, 0)
	var start := elf.global_position
	_key(LEFT_KEY, true)
	await wait_seconds(0.3)
	check("setup: its key walks it", start.x - elf.global_position.x > 0.3, "%.2f m" % (start.x - elf.global_position.x))
	var layer := elf.collision_layer
	var mask := elf.collision_mask
	var upright := elf.visual().transform
	var fell_at := elf.global_position
	hearts.hit(hearts.max_hearts, Vector3.FORWARD)
	# As a Creek does all the while.
	for i in int(0.4 * FPS):
		elf.add_push(Vector3(0, 0, 4))
		await physics_frame
	check("knocked out, it doesn't move with its key held", elf.global_position.distance_to(fell_at) < 0.001,
			"moved %s" % (elf.global_position - fell_at))
	check("it lies there with stars", elf.visual().visible and elf.stars().visible
			and elf.visual().basis.y.angle_to(Vector3.UP) > deg_to_rad(60.0),
			"tipped %.0f degrees" % rad_to_deg(elf.visual().basis.y.angle_to(Vector3.UP)))
	check("nothing can hit it", not hearts.can_be_hit() and not hearts.hit(1, Vector3.RIGHT))
	check("it touches nothing", elf.collision_layer == 0 and elf.collision_mask == 0)
	Input.action_press("p1_grab")
	check("its buttons still count presses", await until(elf.grab_pressed, 0.1))
	Input.action_release("p1_grab")
	await wait_seconds(hearts.lie_time - 0.4 + 0.1)
	check("then it vanishes, stars and all", not elf.visual().visible and not elf.stars().visible
			and elf.is_visible_in_tree() and hearts.is_knocked_out())
	var ring := hearts.ring()
	var early := ring.get_progress()
	check("a ring in its colour fills over its spawn", ring.visible and early > 0.0 and ring.get_color() == elf.color
			and flat(ring.global_position - SPAWN).length() < 0.01, "%.2f at %s" % [early, ring.global_position])
	_key(LEFT_KEY, false)
	await wait_seconds(0.3)
	check("more and more", ring.get_progress() > early and came[0] == 0, "%.2f, was %.2f" % [ring.get_progress(), early])
	check("it comes back", await until(func() -> bool: return came[0] == 1, hearts.respawn_time))
	await wait_frames(3)
	check("at its spawn, standing still", elf.global_position.distance_to(SPAWN) < 0.05, "%s" % elf.global_position)
	check("with respawn_hearts", hearts.count() == hearts.respawn_hearts and hearts.can_be_hit(), "%d" % hearts.count())
	check("in sight and upright", elf.visual().visible and elf.visual().transform.is_equal_approx(upright)
			and (elf.visual().get_node(^"Ring") as Node3D).visible, "%s" % elf.visual().transform)
	check("its ring and stars are gone", not ring.visible and not elf.stars().visible)
	check("it touches things again", elf.collision_layer == layer and elf.collision_mask == mask,
			"layer %d, mask %d" % [elf.collision_layer, elf.collision_mask])
	_key(LEFT_KEY, true)
	await wait_seconds(0.3)
	_key(LEFT_KEY, false)
	check("and walks again", SPAWN.x - elf.global_position.x > 0.3, "%s" % elf.global_position)


## Knocked out just after blinking, mid-lean, and again as soon as it's back: it
## still ends up in sight and upright.
func _knocked_out_blinking() -> void:
	await _new_elf()
	hearts.lie_time = 0.2
	hearts.respawn_time = 0.4
	# Still going when it's back, if nothing stops it.
	elf.knock_lean_time = 2.0
	var upright := elf.visual().transform
	for i in 2:
		hearts.invulnerable_time = 0.05
		if hearts.count() > 1:
			hearts.hit(1, Vector3.RIGHT)
			await wait_frames(3)
		Input.action_press("p1_use")
		await wait_frames(3)
		Input.action_release("p1_use")
		check("setup: it's leaning into a swing", not elf.visual().transform.is_equal_approx(upright))
		check("it's knocked out (%d)" % (i + 1), hearts.hit(hearts.count(), Vector3.BACK))
		check("it comes back (%d)" % (i + 1), await until(hearts.can_be_hit, 1.0))
	await wait_seconds(0.4)
	check("knocked out twice, it ends in sight and upright", elf.visual().visible
			and elf.visual().transform.is_equal_approx(upright), "%s" % elf.visual().transform)
	check("with respawn_hearts again", hearts.count() == hearts.respawn_hearts, "%d" % hearts.count())


## With another elf on its spawn it comes back beside it.
func _spot_taken() -> void:
	await _new_elf()
	hearts.lie_time = 0.1
	hearts.respawn_time = 0.3
	hearts.hit(hearts.max_hearts, Vector3.RIGHT)
	await wait_frames(2)
	var mate := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	mate.player_index = 2
	mate.position = SPAWN
	world.add_child(mate)
	check("it comes back with a teammate on its spot", await until(hearts.can_be_hit, 1.0))
	await wait_frames(5)
	var apart := flat(elf.global_position - SPAWN).length()
	check("beside_distance to one side", absf(apart - hearts.beside_distance) < 0.05, "%.2f m" % apart)
	check("and the teammate isn't moved", flat(mate.global_position - SPAWN).length() < 0.05, "%s" % mate.global_position)

	# And with that side taken too, on the other.
	var other_side := SPAWN * 2.0 - elf.global_position
	hearts.hit(hearts.count(), Vector3.RIGHT)
	await wait_frames(2)
	var third := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	third.player_index = 2
	third.position = SPAWN * 2.0 - other_side
	world.add_child(third)
	check("it comes back with one side taken too", await until(hearts.can_be_hit, 1.0))
	await wait_frames(5)
	check("on the other side", flat(elf.global_position - other_side).length() < 0.05, "%s" % elf.global_position)
	mate.free()
	third.free()


## On the board, with the real times: back at its own ElfSpawn after
## respawn_time, and not before.
func _on_the_board() -> void:
	var level := load_level()
	await wait_frames(3)
	disable_pests()
	for node in get_nodes_in_group(&"players"):
		if (node as Elf).player_index == 1:
			elf = node as Elf
	hearts = elf.hearts()
	var marker := level.find_child("ElfSpawn1", true, false) as Marker3D
	check("setup: the layout has the elf's marker", marker != null)
	if marker == null:
		return
	elf.global_position = marker.global_position + Vector3(0, 0, 4)
	await wait_frames(2)
	hearts.hit(hearts.max_hearts, Vector3.BACK)
	await wait_seconds(hearts.respawn_time - 0.1)
	check("it's still out just before respawn_time", hearts.is_knocked_out() and not elf.visual().visible)
	await wait_seconds(0.2)
	check("and back just after, with respawn_hearts", not hearts.is_knocked_out() and elf.visual().visible
			and hearts.count() == hearts.respawn_hearts, "%d hearts" % hearts.count())
	check("at its ElfSpawn marker", flat(elf.global_position - marker.global_position).length() < 0.05,
			"%s, marker %s" % [elf.global_position, marker.global_position])


## A new elf on SPAWN in place of the last one.
func _new_elf() -> void:
	if is_instance_valid(elf):
		elf.free()
	elf = add_scene(ELF_SCENE, SPAWN, world) as Elf
	hearts = elf.hearts()
	await wait_frames(3)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
