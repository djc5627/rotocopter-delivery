extends GameTest
## After a lunge a pest still has its elf: if the elf is within spot_range when the
## rest ends, it goes straight for it again with no alert, whether the lunge hit or
## missed, and its next lunge can hurt. An elf out of spot_range by then is lost, and
## has to be spotted again, alert and all. The same goes for the guard, but it keeps after
## one as far as lose_range (keeps_after).
##
## A bare world with a fresh elf and pest for each part: the pest at the origin
## facing east, the elf that far east of it.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const SCENES := {"beetle": "res://entities/hazards/pest/pest.tscn", "guard": "res://entities/hazards/pest/guard.tscn"}

var world: Node3D
var elf: Elf
var pest: Pest


func run() -> void:
	await wait_frames(1)
	world = make_world()
	for kind: String in SCENES:
		await _still_in_sight(kind, true)
		await _still_in_sight(kind, false)
		await _out_of_sight(kind)


## The elf is hit, or put behind the pest before the lunge reaches it (so it has to
## turn round); either way it's in sight all along.
func _still_in_sight(kind: String, hit: bool) -> void:
	await _setup(kind)
	var what := "%s, after a %s" % [kind, "hit" if hit else "miss"]
	check("setup (%s): it lunges" % what, await _reaches(Pest.State.LUNGING), "state %d" % pest.state())
	if not hit:
		elf.global_position = Vector3(-1.5, 0, 0)
	await _reaches(Pest.State.RECOVERING)
	check("setup (%s): it %s" % [what, "hit" if hit else "missed"], (elf.hearts().count()
			< elf.hearts().max_hearts) == hit, "%d hearts" % elf.hearts().count())
	if not hit:
		elf.global_position = pest.global_position + Vector3(-pest.lunge_range + 0.2, 0, 0)
	var left := elf.hearts().count()
	var seen: Array[Pest.State] = []
	var frames := 0
	while pest.state() != Pest.State.WINDING_UP and frames < 3 * FPS:
		await physics_frame
		frames += 1
		if not seen.has(pest.state()):
			seen.append(pest.state())
	check("%s, it rears up again as soon as it has rested" % what, pest.target() == elf
			and frames <= ceili(pest.lunge_recover_time * FPS) + 3, "%d frames, states %s" % [frames, seen])
	check("%s, with no alert" % what, not seen.has(Pest.State.ALERTED) and not seen.has(Pest.State.PATROLLING),
			"states %s" % [seen])
	await _reaches(Pest.State.LUNGING)
	await _reaches(Pest.State.RECOVERING)
	check("%s, and that lunge hurts" % what, elf.hearts().count() < left, "%d hearts, had %d" % [elf.hearts().count(), left])


## Past spot_range (but not lose_range) when the rest ends, the elf is lost, but not by the
## guard, which loses it past lose_range. Back in sight, it's alerted on first.
func _out_of_sight(kind: String) -> void:
	if kind == "guard":
		await _setup(kind)
		await _reaches(Pest.State.LUNGING)
		elf.global_position = Vector3(0, 0, 20)
		await _reaches(Pest.State.RECOVERING)
		elf.global_position = pest.global_position + Vector3(0, 0, pest.lose_range - 0.3)
		await wait_seconds(pest.lunge_recover_time + 0.1)
		check("the guard goes on after one out of its sight, inside lose_range", pest.lose_range - 0.3 > pest.spot_range
				and pest.target() == elf and pest.state() == Pest.State.CHASING, "state %d" % pest.state())
	await _setup(kind)
	var keeps := pest.lose_range if pest.keeps_after else pest.spot_range
	await _reaches(Pest.State.LUNGING)
	elf.global_position = Vector3(0, 0, 20)
	await _reaches(Pest.State.RECOVERING)
	elf.global_position = pest.global_position + Vector3(0, 0, keeps + 0.3)
	await wait_seconds(pest.lunge_recover_time + 0.1)
	check("%s, an elf too far off after a lunge is lost" % kind, pest.target() == null
			and pest.state() == Pest.State.PATROLLING, "state %d" % pest.state())
	elf.global_position = pest.global_position + Vector3(0, 0, pest.spot_range - 0.3)
	await wait_frames(2)
	check("%s, and has to be spotted again" % kind, pest.target() == elf and pest.state() == Pest.State.ALERTED,
			"state %d" % pest.state())


func _setup(kind: String) -> void:
	if is_instance_valid(elf):
		elf.free()
	if is_instance_valid(pest):
		pest.free()
	pest = add_scene(SCENES[kind], Vector3.ZERO, world) as Pest
	# So how far it may go isn't what's tested, and the elf outlasts two lunges.
	pest.leash_range = 0.0
	pest.lunge_damage = 1
	elf = add_scene(ELF_SCENE, Vector3(pest.lunge_range - 0.1, 0, 0), world) as Elf
	pest.start(PackedVector3Array([Vector3.ZERO]), PackedVector3Array(), true)
	pest.global_rotation.y = atan2(-1.0, 0.0)
	await wait_frames(2)


func _reaches(state: Pest.State) -> bool:
	return await until(func() -> bool: return pest.state() == state, 4.0)
