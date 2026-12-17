extends GameTest
## A pest's lunge at a carrier on the greybox board (its first layout, Split),
## and the elf's auto-bump: within lunge_range it winds up for windup_time,
## then lunges; a carrier facing away loses the box, which lands loose
## knock_loose_distance along the lunge; a carrier facing it with its bump
## ready bumps it back and the bump cools down, so a second lunge within
## bump_cooldown knocks the box loose; and an empty-handed elf facing a pest up
## close bumps it back, but not facing it does nothing.
##
## The day is held in its countdown (BoardDay off) and the thief spawner is
## off, so no customers or thieves come. The board's elves are borrowed: Elf1
## as the carrier, Elf2 parked in the post office.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
## Open street on Split, between the post office's front and the creeks.
const ELF_AT := Vector3(-1.0, 0, -1.5)
## Where the pest starts: east of the elf, inside lunge_range.
const PEST_GAP := 1.5
## Inside the post office room.
const INSIDE := Vector3(0, 0, -6)

var level: Node
var elf: Elf
var other_elf: Elf
var pest: Pest


func run() -> void:
	RunState.reset()
	level = load_level(LEVEL)
	remove_thieves()
	await wait_frames(3)
	for node in level.find_children("*", "BoardDay", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for node in level.find_children("*", "ThiefSpawner", true, false):
		(node as ThiefSpawner).enabled = false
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

	await _wind_up_and_knock_loose()
	await _facing_wins_then_cooldown()
	await _empty_handed_bump()


## A carrier facing away: the pest winds up for windup_time, lunges, and the
## box lands loose knock_loose_distance from the elf along the lunge; the pest
## then goes for it.
func _wind_up_and_knock_loose() -> void:
	await _setup(Vector3.LEFT)
	check("the carrier faces away from the pest", not elf.faces(pest.global_position))
	var box := elf.carried_package()
	var expected := ELF_AT + Vector3.LEFT * pest.knock_loose_distance
	var winding := 0
	var lunged := false
	for i in 2 * FPS:
		await wait_frames(1)
		if pest.state() == Pest.State.WINDING_UP:
			winding += 1
		elif pest.state() == Pest.State.LUNGING:
			lunged = true
			break
	var wanted := roundi(pest.windup_time * FPS)
	check("it winds up for windup_time", absi(winding - wanted) <= 2, "%d frames, wanted %d" % [winding, wanted])
	check("then lunges", lunged, "state %d" % pest.state())
	for i in FPS:
		await wait_frames(1)
		if not elf.is_carrying():
			break
	check("the lunge knocks the box loose", not elf.is_carrying() and is_instance_valid(box),
			"carrying %s" % elf.is_carrying())
	await wait_seconds(1.0)
	var landed := is_instance_valid(box) and box.loose_time() >= 0.0
	var off := _flat(box.global_position - expected).length() if is_instance_valid(box) else INF
	check("it lands loose about knock_loose_distance along the lunge", landed and off < 0.5,
			"%.2f m from %s, loose %s" % [off, expected, landed])
	check("the elf stays empty-handed", not elf.is_carrying())
	await wait_seconds(pest.lunge_recover_time)
	check("after its rest the pest goes for the box", pest.target() == box, "target %s" % pest.target())


## A carrier facing the pest with its bump ready bumps the lunge back and keeps
## the box; the bump then cools down, so the next lunge, within bump_cooldown,
## knocks the box loose.
func _facing_wins_then_cooldown() -> void:
	await _setup(Vector3.RIGHT)
	check("the carrier faces the pest, bump ready", elf.faces(pest.global_position) and elf.bump_ready())
	var bumped := false
	for i in 2 * FPS:
		await wait_frames(1)
		if pest.state() == Pest.State.BUMPED:
			bumped = true
			break
	check("the lunge is bumped back", bumped, "state %d" % pest.state())
	await wait_seconds(pest.bump_back_time + 0.05)
	var gap := _flat(pest.global_position - elf.global_position).length()
	check("the carrier keeps the box", elf.is_carrying())
	check("the pest ends more than 2 m away", gap > 2.0, "%.2f m" % gap)
	check("and the bump is cooling down", not elf.bump_ready())
	# Straight back in for a second lunge, well within bump_cooldown.
	pest.global_position = elf.global_position + Vector3.RIGHT * PEST_GAP
	var lunging_ready := true
	var lunged := false
	for i in 2 * FPS:
		await wait_frames(1)
		if pest.state() == Pest.State.LUNGING and not lunged:
			lunged = true
			lunging_ready = elf.bump_ready()
		if not elf.is_carrying():
			break
	check("it lunges again while the bump is cooling down", lunged and not lunging_ready,
			"lunged %s, bump ready %s" % [lunged, lunging_ready])
	check("still facing it, the elf loses the box", elf.faces(pest.global_position) and not elf.is_carrying(),
			"carrying %s" % elf.is_carrying())


## An empty-handed elf 0.8 m from a pest: facing away, nothing happens; facing
## it (bump ready), it bumps the pest back.
func _empty_handed_bump() -> void:
	await _setup(Vector3.LEFT, false, 0.8)
	check("the bump is ready", elf.bump_ready())
	await wait_seconds(0.5)
	var gap := _flat(pest.global_position - elf.global_position).length()
	check("facing away, the pest isn't bumped", gap < 1.0 and pest.state() == Pest.State.PATROLLING,
			"%.2f m, state %d" % [gap, pest.state()])
	_face(Vector3.RIGHT)
	await wait_seconds(pest.bump_back_time + 0.1)
	gap = _flat(pest.global_position - elf.global_position).length()
	check("facing it, the elf bumps it back", gap > 2.0 and not elf.bump_ready(), "%.2f m" % gap)


## Puts Elf1 at ELF_AT facing [param facing], with a fresh box when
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
	_face(facing)
	# A pest walking past it earlier may have used its bump: let it cool down.
	for i in ceili((elf.bump_cooldown + 0.1) * FPS):
		if elf.bump_ready():
			break
		await wait_frames(1)
	if carrying:
		var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
		package.lifetime = 0.0
		level.add_child(package)
		elf._pick_up(package)
	var at := ELF_AT + Vector3.RIGHT * gap
	pest = (load(PEST_SCENE) as PackedScene).instantiate()
	level.add_child(pest)
	pest.start(PackedVector3Array([at]), PackedVector3Array())
	pest.global_rotation = Vector3(0, atan2(-Vector3.LEFT.x, -Vector3.LEFT.z), 0)
	await wait_frames(1)


func _face(direction: Vector3) -> void:
	elf.rotation.y = atan2(-direction.x, -direction.z)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
