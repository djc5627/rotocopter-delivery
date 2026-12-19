extends GameTest
## The elf's soft lock: which target it picks (waiting customer, their
## mailbox, or a standing bystander, inside lock_range and the lock_angle
## cone), the odds a throw lands (SoftLock.odds_for), and the ring coloured
## by those odds, shown only while the elf carries a package. Builds its own
## scene: a floor, a GreyboxHome facing +Z with a customer on its doorstep, a
## bystander, a counter with a box and two elves (no camera).

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const BYSTANDER_AT := Vector3(6, 0, 4)
const COUNTER_AT := Vector3(-8, 0, 10)

var elf: Elf
var other: Elf
var lock: SoftLock
var counter: PackageCounter
var home: GreyboxHome
var customer: Character
var bystander: Character


func run() -> void:
	# Written for aim assist on (it defaults to off).
	SoftLock.enabled = true
	_build_scene()
	await wait_frames(3)
	# A box on the counter, once its _ready has sized its slots.
	counter.add_package((load(PACKAGE_SCENE) as PackedScene).instantiate())
	lock = elf.get_node("SoftLock") as SoftLock
	check("the elf has a SoftLock child", lock != null)
	if lock == null:
		return

	_check_odds_formula()
	await _check_picking()
	await _check_ring()
	await _check_never_targets()


func _check_odds_formula() -> void:
	var ws := elf.walk_speed
	for kind: SoftLock.Kind in [SoftLock.Kind.DOORSTEP, SoftLock.Kind.MAILBOX, SoftLock.Kind.BYSTANDER]:
		var row := lock._row(kind)
		var near_odds: float = row[0]
		var near_d: float = row[1]
		var far_odds: float = row[2]
		var name: String = SoftLock.Kind.keys()[kind]
		var at_zero := SoftLock.odds_for(kind, 0.0, 0.0, ws, lock)
		var at_near := SoftLock.odds_for(kind, near_d, 0.0, ws, lock)
		var mid_d := (near_d + lock.lock_range) * 0.5
		var at_mid := SoftLock.odds_for(kind, mid_d, 0.0, ws, lock)
		var at_far := SoftLock.odds_for(kind, lock.lock_range, 0.0, ws, lock)
		check("%s odds at 0 m are near_odds" % name, is_equal_approx(at_zero, near_odds),
				"%.3f, want %.3f" % [at_zero, near_odds])
		check("%s odds at near_distance are near_odds" % name, is_equal_approx(at_near, near_odds),
				"%.3f, want %.3f" % [at_near, near_odds])
		check("%s odds halfway are halfway" % name, is_equal_approx(at_mid, (near_odds + far_odds) * 0.5),
				"%.3f at %.2f m, want %.3f" % [at_mid, mid_d, (near_odds + far_odds) * 0.5])
		check("%s odds at lock_range are far_odds" % name, is_equal_approx(at_far, far_odds),
				"%.3f, want %.3f" % [at_far, far_odds])
		var moving := SoftLock.odds_for(kind, mid_d, ws, ws, lock)
		check("%s odds at full walking speed lose moving_penalty" % name,
				is_equal_approx(moving, at_mid * (1.0 - lock.moving_penalty)),
				"%.3f moving, %.3f still, penalty %.2f" % [moving, at_mid, lock.moving_penalty])

	# A doorstep throw never reaches 1, even tuned to 1 up close.
	var near_odds := lock.doorstep_near_odds
	check("doorstep odds at 0 m are below 1",
			SoftLock.odds_for(SoftLock.Kind.DOORSTEP, 0.0, 0.0, ws, lock) < 1.0)
	lock.doorstep_near_odds = 1.0
	var capped := SoftLock.odds_for(SoftLock.Kind.DOORSTEP, 0.0, 0.0, ws, lock)
	check("doorstep odds stay below 1 even with near_odds tuned to 1", capped < 1.0, "%.3f" % capped)
	check("a mailbox throw can reach 1", is_equal_approx(
			SoftLock.odds_for(SoftLock.Kind.MAILBOX, 0.0, 0.0, ws, _tuned_mailbox()), 1.0))
	lock.doorstep_near_odds = near_odds


func _check_picking() -> void:
	# Diagonally in front of the home: the customer straight ahead beats the
	# mailbox about 30° off to the side, even though the mailbox is closer.
	var at := Vector3(2, 0, 4)
	_place(elf, at, customer.global_position - at)
	await wait_frames(2)
	var t := lock.target()
	var to_mailbox := _flat(home.get_mailbox().global_position - at).length()
	var to_customer := _flat(customer.global_position - at).length()
	check("the mailbox is closer than the customer", to_mailbox < to_customer,
			"mailbox %.2f m, customer %.2f m" % [to_mailbox, to_customer])
	check("a customer straight ahead wins over a mailbox off to the side",
			t.get("kind") == SoftLock.Kind.DOORSTEP and t.get("node") == customer, _describe(t))
	# Walking straight up the path through the gate, the mailbox beside the
	# gate is nearer and only slightly off, but mailbox_weight keeps the lock
	# on the customer.
	var out := _flat(customer.global_position - home.global_position).normalized()
	for steps: float in [6.0, 4.5, 3.0]:
		var on_path := customer.global_position + out * steps
		on_path.y = at.y
		_place(elf, on_path, customer.global_position - on_path)
		await wait_frames(2)
		var up_path := lock.target()
		check("walking up the path %.1f m out locks the customer, not the mailbox" % steps,
				up_path.get("node") == customer, _describe(up_path))
	_place(elf, at, customer.global_position - at)
	await wait_frames(2)
	if t.get("node") == customer:
		var chest: Vector3 = t.point
		check("a doorstep target's point is the customer's chest",
				chest.is_equal_approx(customer.global_position + Vector3.UP * SoftLock.CHEST_HEIGHT), "%s" % chest)
		var expected := SoftLock.odds_for(SoftLock.Kind.DOORSTEP, to_customer, 0.0, elf.walk_speed, lock)
		check("standing still, the target's odds are odds_for at its distance",
				is_equal_approx(t.odds, expected), "%.3f, want %.3f" % [t.odds, expected])
		elf.velocity = _flat(customer.global_position - at).normalized() * elf.walk_speed
		var moving: float = lock.target().get("odds", -1.0)
		elf.velocity = Vector3.ZERO
		check("moving at walk_speed lowers the target's odds by moving_penalty",
				is_equal_approx(moving, expected * (1.0 - lock.moving_penalty)), "%.3f, still %.3f" % [moving, expected])

	# Turning to face the mailbox switches the target to it.
	_place(elf, at, home.get_mailbox().global_position - at)
	await wait_frames(2)
	t = lock.target()
	check("turning to face the mailbox switches the target", t.get("kind") == SoftLock.Kind.MAILBOX
			and t.get("node") == home, _describe(t))
	if t.get("kind") == SoftLock.Kind.MAILBOX:
		var point: Vector3 = t.point
		check("a mailbox target's point is the mailbox zone",
				point.is_equal_approx(home.get_mailbox_zone().global_position), "%s" % point)
	check("the customer's home is found by its doorstep", SoftLock.home_of(customer) == home)
	check("a bystander has no home", SoftLock.home_of(bystander) == null)
	home.customer = customer
	check("the home's customer slot finds it too", SoftLock.home_of(customer) == home)

	# A bystander ahead is a target.
	_place(elf, BYSTANDER_AT + Vector3(3, 0, 0), Vector3.LEFT)
	await wait_frames(2)
	t = lock.target()
	check("a standing bystander ahead is a target", t.get("kind") == SoftLock.Kind.BYSTANDER
			and t.get("node") == bystander, _describe(t))

	# Facing away: the home and the bystander are behind, so nothing.
	_place(elf, at, Vector3.BACK)
	await wait_frames(2)
	check("facing away, the customer is behind: no target", lock.target().is_empty(), _describe(lock.target()))
	# Beyond lock_range, facing the home: nothing. Just inside: the customer or mailbox.
	var reach := home.get_mailbox().global_position.z
	_place(elf, Vector3(0, 0, reach + lock.lock_range - 0.5), Vector3.FORWARD)
	await wait_frames(2)
	check("just inside lock_range, there's a target", not lock.target().is_empty())
	_place(elf, Vector3(0, 0, reach + lock.lock_range + 1.0), Vector3.FORWARD)
	await wait_frames(2)
	check("beyond lock_range, no target", lock.target().is_empty(), _describe(lock.target()))


func _check_ring() -> void:
	var ring := lock.get_ring()
	check("the ring is top_level", ring.top_level)
	# Empty-handed, facing the customer up close: a target, but no ring.
	var near := customer.global_position + Vector3(0, 0, 1.0)
	_place(elf, near, Vector3.FORWARD)
	await wait_frames(3)
	check("empty-handed, there's still a target", lock.target().get("node") == customer, _describe(lock.target()))
	check("no ring while empty-handed", not ring.visible)

	# Pick up a box at the counter.
	var slot := counter.slot_position(0)
	_place(elf, Vector3(slot.x + 1.0, 0, slot.z), Vector3.FORWARD)
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	check("the elf picked up a package", elf.is_carrying())
	_place(elf, near, Vector3.FORWARD)
	await wait_frames(3)
	check("carrying, the ring shows under the target", ring.visible)
	check("the ring sits under the customer, not the elf",
			_flat(ring.global_position - customer.global_position).length() < 0.05,
			"ring %s, customer %s" % [ring.global_position, customer.global_position])

	# A mailbox target: the ring goes round its post.
	var at := Vector3(2, 0, 4)
	_place(elf, at, home.get_mailbox().global_position - at)
	await wait_frames(3)
	check("the ring goes round the mailbox post",
			_flat(ring.global_position - home.get_mailbox().global_position).length() < 0.05,
			"ring %s, post %s" % [ring.global_position, home.get_mailbox().global_position])

	# Colours: at the bystander, from distances in each odds band.
	var bands := {lock.green_color: [], lock.yellow_color: [], lock.red_color: []}
	var d := 0.5
	while d < lock.lock_range - 0.05:
		var odds := SoftLock.odds_for(SoftLock.Kind.BYSTANDER, d, 0.0, elf.walk_speed, lock)
		(bands[lock.color_for(odds)] as Array).append(d)
		d += 0.05
	for color: Color in [lock.green_color, lock.yellow_color, lock.red_color]:
		var distances: Array = bands[color]
		check("some distance gives a %s ring" % _color_name(color), not distances.is_empty())
		if distances.is_empty():
			continue
		var pick: float = distances[distances.size() / 2]
		_place(elf, BYSTANDER_AT + Vector3(pick, 0, 0), Vector3.LEFT)
		await wait_frames(2)
		var t := lock.target()
		var odds: float = t.get("odds", -1.0)
		var band_ok := odds >= lock.odds_green if color == lock.green_color \
				else (odds >= lock.odds_yellow and odds < lock.odds_green if color == lock.yellow_color \
				else odds < lock.odds_yellow)
		check("at %.2f m the bystander is the target" % pick, t.get("node") == bystander, _describe(t))
		check("odds %.2f are in the %s band" % [odds, _color_name(color)], band_ok)
		var shown := (ring.material_override as StandardMaterial3D).albedo_color
		check("the ring is %s at odds %.2f" % [_color_name(color), odds], ring.visible and shown == color,
				"visible %s, colour %s" % [ring.visible, shown])

	# No target: the ring hides.
	_place(elf, Vector3(2, 0, 4), Vector3.BACK)
	await wait_frames(2)
	check("with no target, the ring hides", not ring.visible)


func _check_never_targets() -> void:
	# Another elf straight ahead is never a target.
	_place(elf, Vector3(2, 0, 4), Vector3.BACK)
	_place(other, Vector3(2, 0, 6), Vector3.FORWARD)
	await wait_frames(2)
	check("another elf ahead is never a target", lock.target().is_empty(), _describe(lock.target()))
	other.global_position = Vector3(-20, 0, -20)

	# A bystander knocked down isn't a target.
	_place(elf, BYSTANDER_AT + Vector3(3, 0, 0), Vector3.LEFT)
	await wait_frames(2)
	check("before the knock, the bystander is the target", lock.target().get("node") == bystander,
			_describe(lock.target()))
	# A package from the far side (away from the elf) knocks them down.
	launch_package_at(BYSTANDER_AT + Vector3(0, 0.8, 0), BYSTANDER_AT + Vector3(-3, 1, 0), 20.0,
			bystander.get_parent())
	await until(func() -> bool: return bystander.state == Character.State.DOWN, 2.0)
	await wait_frames(2)
	check("the bystander is down", bystander.state == Character.State.DOWN, "state %d" % bystander.state)
	check("a downed bystander isn't a target", lock.target().get("node") != bystander, _describe(lock.target()))

	# A served customer (and so their mailbox) isn't a target.
	var at := Vector3(2, 0, 4)
	_place(elf, at, customer.global_position - at)
	await wait_frames(2)
	check("before serving, the customer is the target", lock.target().get("node") == customer,
			_describe(lock.target()))
	customer.has_package = true
	check("a served customer isn't a target", lock.target().get("node") != customer, _describe(lock.target()))
	_place(elf, at, home.get_mailbox().global_position - at)
	await wait_frames(2)
	check("a served customer's mailbox isn't a target", lock.target().get("kind") != SoftLock.Kind.MAILBOX,
			_describe(lock.target()))


## A spare SoftLock with mailbox near_odds tuned to 1 (not in the tree).
func _tuned_mailbox() -> SoftLock:
	var tuned := SoftLock.new()
	tuned.mailbox_near_odds = 1.0
	tuned.free.call_deferred()
	return tuned


func _build_scene() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	world.add_child(floor)

	home = (load(HOME_SCENE) as PackedScene).instantiate()
	world.add_child(home)
	customer = (load(CHARACTER_SCENE) as PackedScene).instantiate()
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.name = "Customer"
	# Not global_transform: the tree isn't running yet while the test builds.
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	bystander = (load(CHARACTER_SCENE) as PackedScene).instantiate()
	bystander.name = "Bystander"
	bystander.routine = Character.Routine.STAND
	bystander.position = BYSTANDER_AT
	world.add_child(bystander)

	counter = (load(COUNTER_SCENE) as PackedScene).instantiate()
	counter.position = COUNTER_AT
	# Its front (+Z) faces +X.
	counter.rotation.y = PI / 2
	world.add_child(counter)

	elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(2, 0, 4)
	world.add_child(elf)
	other = (load(ELF_SCENE) as PackedScene).instantiate()
	other.player_index = 2
	other.position = Vector3(-20, 0, -20)
	world.add_child(other)


## Puts [param who] at [param at], facing [param facing] (flat), standing still.
func _place(who: Elf, at: Vector3, facing: Vector3) -> void:
	who.global_position = at
	who.velocity = Vector3.ZERO
	var dir := _flat(facing).normalized()
	who.rotation.y = atan2(-dir.x, -dir.z)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _describe(t: Dictionary) -> String:
	if t.is_empty():
		return "no target"
	return "%s %s, odds %.2f" % [SoftLock.Kind.keys()[t.kind], (t.node as Node).name, t.odds]


func _color_name(color: Color) -> String:
	if color == lock.green_color:
		return "green"
	if color == lock.yellow_color:
		return "yellow"
	return "red"


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)
