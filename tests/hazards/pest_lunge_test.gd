extends GameTest
## A pest's lunge at a carrier on the greybox board (Wild), and the elf's
## whack: within lunge_range it winds up for windup_time, then lunges; a
## carrier facing away loses lunge_damage hearts and keeps its box; one facing it
## fares the same, and once empty-handed doesn't knock it over without a press,
## and with one does (DOWN for about down_time); a pest touching a carrier (within
## hit_range) does nothing; an empty-handed elf facing a pest
## within whack_range doesn't knock it over by walking into it, only by a
## press, and not with it behind; and a carrier facing it doesn't either.
##
## The day is held in its countdown (Day off) and the thief spawner is
## off, so no customers or thieves come. Wild's village safe zone is cleared and
## its beetles drop nothing, so they get up again. The board's elves are borrowed: Elf1
## as the carrier, Elf2 parked in the post office.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
## Open ground in front of the post office (Wild's own safe zones are cleared).
const ELF_AT := Vector3(-1.0, 0, 1.5)
## Where the pest starts: east of the elf, inside lunge_range.
const PEST_GAP := 1.5
## Inside the post office room.
const INSIDE := Vector3(0, 0, -3)

var level: Node
var elf: Elf
var other_elf: Elf
var pest: Pest


func run() -> void:
	RunState.reset()
	level = load_level(LEVEL)
	await wait_frames(3)
	for node in level.find_children("*", "Day", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for node in level.find_children("*", "ThiefSpawner", true, false):
		(node as ThiefSpawner).enabled = false
	# The beetles here work ground in Wild's safe zones, and get up
	# again after a knock-over.
	clear_village_safe_zone()
	no_pest_drop()
	var elves: Array[Elf] = []
	for node in get_nodes_in_group(&"players"):
		if node is Elf:
			elves.append(node)
	elves.sort_custom(func(a: Elf, b: Elf) -> bool: return a.player_index < b.player_index)
	check("the board has two elves", elves.size() == 2, "found %d" % elves.size())
	if elves.size() < 2:
		return
	elf = elves[0]
	other_elf = elves[1]
	other_elf.global_position = INSIDE + Vector3(2, 0, 0)

	await _wind_up_and_hurt()
	await _facing_lunge_hurts_not_over()
	await _touch_does_nothing()
	await _facing(true)
	await _facing(false)
	await _button_does_nothing()


## A carrier facing away: the pest winds up for windup_time and lunges, and the
## elf loses lunge_damage hearts and keeps its box.
func _wind_up_and_hurt() -> void:
	await _setup(Vector3.LEFT)
	check("the carrier faces away from the pest", not elf.faces(pest.global_position))
	var box := elf.carried_package()
	var eye := (pest.get_node("Visual/EyeLeft") as MeshInstance3D).material_override as StandardMaterial3D
	var calm := eye.albedo_color
	var reddest := calm
	var winding := 0
	var lunged := false
	for i in 2 * FPS:
		await wait_frames(1)
		if pest.state() == Pest.State.WINDING_UP:
			winding += 1
			if eye.albedo_color.g < reddest.g:
				reddest = eye.albedo_color
		elif pest.state() == Pest.State.LUNGING:
			lunged = true
			break
	var wanted := roundi(pest.windup_time * FPS)
	check("it winds up for windup_time", absi(winding - wanted) <= 2, "%d frames, wanted %d" % [winding, wanted])
	check("then lunges", lunged, "state %d" % pest.state())
	check("its eyes flash another colour as it winds up, and go back", reddest.is_equal_approx(pest.windup_eye_color)
			and not calm.is_equal_approx(reddest) and eye.albedo_color.is_equal_approx(calm),
			"%s, then %s, then %s" % [calm, reddest, eye.albedo_color])
	check("setup: the elf has all its hearts until then", _lost() == 0, "lost %d" % _lost())
	await until(func() -> bool: return pest.state() == Pest.State.RECOVERING, 1.0)
	check("the lunge takes lunge_damage hearts", _lost() == pest.lunge_damage, "lost %d" % _lost())
	await wait_seconds(pest.lunge_recover_time * 0.5)
	check("and the elf keeps its box", elf.carried_package() == box, "carrying %s" % elf.carried_package())


## A carrier facing the pest: the pest winds up and lunges, and it's hurt all
## the same and keeps its box; its hands emptied and kept just inside
## whack_range facing it, it doesn't knock it over without a press. A press does;
## it stays down for about down_time, then is up.
func _facing_lunge_hurts_not_over() -> void:
	await _setup(Vector3.RIGHT)
	check("the carrier faces the pest", elf.faces(pest.global_position))
	var lunged := await until(func() -> bool: return pest.state() == Pest.State.LUNGING, 3.0)
	await until(func() -> bool: return pest.state() == Pest.State.RECOVERING, 1.0)
	check("it lunges and hurts the carrier though it faces it", lunged and _lost() == pest.lunge_damage,
			"state %d, lost %d" % [pest.state(), _lost()])
	check("which keeps its box", elf.is_carrying())
	if elf.is_carrying():
		elf.carried_package().free()
	# Kept just inside whack_range, facing it, for a second with no press.
	var knocked := false
	var in_reach := 0
	for i in FPS:
		_keep_in_reach()
		await wait_frames(1)
		knocked = knocked or pest.state() == Pest.State.DOWN
		if elf.whack_target() == pest:
			in_reach += 1
	check("the elf, empty-handed and facing it in whack_range, doesn't knock it over without a press",
			not knocked and in_reach > FPS / 2, "%d frames in reach, state %d" % [in_reach, pest.state()])
	_keep_in_reach()
	Input.action_press("p1_use")
	await wait_frames(1)
	Input.action_release("p1_use")
	check("a press, facing it within whack_range, knocks it over", pest.state() == Pest.State.DOWN,
			"state %d" % pest.state())
	var down := 0
	for i in ceili((pest.down_time + 1.0) * FPS):
		if pest.state() != Pest.State.DOWN:
			break
		down += 1
		await wait_frames(1)
	var wanted := roundi(pest.down_time * FPS)
	check("it stays DOWN for about down_time", absi(down - wanted) <= 4,
			"%d frames, wanted %d" % [down, wanted])
	check("then it's up again", pest.is_active(), "state %d" % pest.state())


## A pest that just touches a carrier (within hit_range, before it lunges)
## takes no hearts and leaves the box in its arms.
func _touch_does_nothing() -> void:
	var gap := pest_hit_range() * 0.75
	await _setup(Vector3.LEFT, true, gap)
	var box := elf.carried_package()
	await wait_seconds(pest.alert_time + pest.windup_time - 0.1)
	check("setup: it's touching the carrier and hasn't lunged yet", pest.state() == Pest.State.WINDING_UP
			and _flat(elf.global_position - pest.global_position).length() <= pest.hit_range
			and elf.hearts().can_be_hit(), "state %d" % pest.state())
	check("a pest touching a carrier does nothing to it", elf.carried_package() == box and _lost() == 0,
			"carrying %s, lost %d" % [elf.carried_package(), _lost()])


## An elf, [param carrying] or not, with a pest just inside whack_range (and
## outside the pest's hit_range) behind it: nothing happens; turned to face it,
## still nothing without a press; then an empty-handed elf's press knocks it
## over.
func _facing(carrying: bool) -> void:
	var gap := (elf.whack_range + pest_hit_range()) * 0.5
	await _setup(Vector3.LEFT, carrying, gap)
	var what := "carrying" if carrying else "empty-handed"
	check("the gap is inside whack_range and outside hit_range", gap < elf.whack_range and gap > pest.hit_range,
			"gap %.2f, whack_range %.2f, hit_range %.2f" % [gap, elf.whack_range, pest.hit_range])
	# Shorter than the pest's alert and wind-up, so the elf isn't lunged at yet.
	await wait_seconds(minf(0.5, pest.alert_time + pest.windup_time - 0.1))
	check("%s, a pest behind isn't knocked over" % what, pest.is_active()
			and pest.state() != Pest.State.DOWN, "state %d" % pest.state())
	_face(Vector3.RIGHT)
	await wait_frames(10)
	check("%s, facing it without a press doesn't knock it over" % what, pest.state() != Pest.State.DOWN,
			"state %d" % pest.state())
	check("%s, and keeps what it had" % what, elf.is_carrying() == carrying)
	if carrying:
		return
	check("empty-handed, the press would whack it", elf.whack_target() == pest)
	Input.action_press("p1_use")
	await wait_frames(1)
	Input.action_release("p1_use")
	check("empty-handed, a press facing it knocks it over", pest.state() == Pest.State.DOWN,
			"state %d" % pest.state())


## The pest scene's hit_range (no pest needed).
func pest_hit_range() -> float:
	var probe := (load("res://entities/hazards/pest/pest.tscn") as PackedScene).instantiate() as Pest
	var reach := probe.hit_range
	probe.free()
	return reach


## An empty-handed elf pressing the button with a pest 0.8 m behind it: the
## press counts, and nothing is knocked over.
func _button_does_nothing() -> void:
	await _setup(Vector3.LEFT, false, 0.8)
	var presses := elf.use_presses
	Input.action_press("p1_use")
	await wait_frames(2)
	Input.action_release("p1_use")
	await wait_frames(2)
	check("pressing the button beside a pest behind knocks nothing over", elf.use_presses == presses + 1
			and pest.is_active(), "%d presses, state %d" % [elf.use_presses - presses, pest.state()])


## Hearts the elf has lost since _setup().
func _lost() -> int:
	return elf.hearts().max_hearts - elf.hearts().count()


## Puts Elf1 at ELF_AT facing [param facing], with all its hearts and a fresh box when
## [param carrying], and a new pest [param gap] m east of it, patrolling a
## route of just that point, facing the elf (so it's in the pest's cone).
func _setup(facing: Vector3, carrying := true, gap := PEST_GAP) -> void:
	if is_instance_valid(pest):
		pest.free()
	if elf.is_carrying():
		elf.carried_package().free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	elf.global_position = ELF_AT
	elf.velocity = Vector3.ZERO
	elf.hearts()._count = elf.hearts().max_hearts
	elf.hearts()._invulnerable_left = 0.0
	elf._knockback_left = 0.0
	_face(facing)
	if carrying:
		var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
		package.lifetime = 0.0
		level.add_child(package)
		elf._pick_up(package)
	var at := ELF_AT + Vector3.RIGHT * gap
	pest = (load(PEST_SCENE) as PackedScene).instantiate()
	# One hit beats it: how many it takes is pest_health_test.gd's.
	pest.max_health = 1
	level.add_child(pest)
	pest.start(PackedVector3Array([at]), PackedVector3Array())
	pest.global_rotation = Vector3(0, atan2(-Vector3.LEFT.x, -Vector3.LEFT.z), 0)
	await wait_frames(1)


## Puts the elf 0.9 of whack_range from the pest if it's further, facing it.
func _keep_in_reach() -> void:
	var toward := _flat(pest.global_position - elf.global_position)
	if toward.length() > elf.whack_range * 0.9:
		elf.global_position = pest.global_position - toward.normalized() * elf.whack_range * 0.9
	_face(toward.normalized() if toward.length() > 0.01 else Vector3.RIGHT)


func _face(direction: Vector3) -> void:
	elf.rotation.y = atan2(-direction.x, -direction.z)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
