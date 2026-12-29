extends GameTest
## Spore rocks as cover (HazardCover) from beetles and the guard. A lunge at an elf across a
## rock stops at it, hurts nobody, and leaves the beetle dazed for cover_daze_time on top of its
## rest; with no rock the same lunge hurts. The red strip ends at the rock, and an elf on the
## beetle's own side is still hit. Walking, a beetle goes round a rock and never into it.
##
## A bare world: the real spore patch at the origin, and an elf across it from the beetle.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PATCH_SCENE := "res://world/props/spore_patch/spore_patch.tscn"
const KINDS: Dictionary[String, String] = {
	"beetle": "res://entities/hazards/pest/pest.tscn",
	"guard": "res://entities/hazards/pest/guard.tscn",
}

var world: Node3D
var elf: Elf
var pest: Pest
var patch: Node3D


func run() -> void:
	world = make_world()
	for kind in KINDS:
		await _lunge(kind, false)
		await _lunge(kind, true)
		await _same_side(kind)
		for aside: float in [0.0, 0.3, -0.5]:
			await _walk_round(kind, aside)
	await _chased_round()


## The elf right against the rock, the beetle across it within lunge reach of the elf.
func _lunge(kind: String, with_rock: bool) -> void:
	await _reset(kind, with_rock, Vector3(0.95, 0, 0))
	var gap := pest.cover_margin + 0.65
	_send(Vector3(-gap, 0, 0))
	var label := "%s, %s" % [kind, "a rock between" if with_rock else "no rock"]
	var lunged := await until(func() -> bool: return pest.state() == Pest.State.LUNGING, 5.0)
	check("%s: it lunges" % label, lunged, "state %d" % pest.state())
	var strip_end := pest._safe_edge(Vector3.RIGHT, pest._lunge_travel(Vector3.RIGHT) + pest.hit_range)
	var rested := 0
	await until(func() -> bool: return pest.state() == Pest.State.RECOVERING, 1.0)
	while pest.state() == Pest.State.RECOVERING and rested < 5 * FPS:
		await wait_frames(1)
		rested += 1
	var lost := elf.hearts().max_hearts - elf.hearts().count()
	if not with_rock:
		check("%s: it hurts" % label, lost == pest.lunge_damage, "lost %d" % lost)
		return
	check("%s: it hurts nobody" % label, lost == 0, "lost %d" % lost)
	check("%s: it's stopped short of the rock" % label, pest.global_position.x < -0.6, "at %s" % pest.global_position)
	check("%s: the strip ends at the rock" % label, strip_end < gap - 0.5, "%.2f m, the rock's middle %.2f m off" % [strip_end, gap])
	var wanted := pest.cover_daze_time + pest.lunge_recover_time
	check("%s: it's dazed on top of its rest" % label, absf(rested / float(FPS) - wanted) < 0.1,
			"%.2f s, wanted %.2f" % [rested / float(FPS), wanted])


## An elf beside the rock, with the beetle on the same side: no cover.
func _same_side(kind: String) -> void:
	await _reset(kind, true, Vector3(0, 0, 0.95))
	_send(Vector3(0, 0, 2.6))
	await until(func() -> bool: return elf.hearts().count() < elf.hearts().max_hearts, 5.0)
	check("%s: on its side of the rock the elf is hit" % kind, elf.hearts().count() < elf.hearts().max_hearts)


## Straight across the rock on its beat, or [param aside] of its middle.
func _walk_round(kind: String, aside: float) -> void:
	await _reset(kind, true, Vector3(0, 0, 20))
	var from := Vector3(-2.5, 0, aside)
	var to := Vector3(2.5, 0, aside)
	pest.patrol_pause = 0.0
	pest.start(PackedVector3Array([from, to]), PackedVector3Array(), true)
	var nearest := [INF]
	var across := await until(func() -> bool:
			nearest[0] = minf(nearest[0], flat(pest.global_position).length())
			return flat(pest.global_position - to).length() < 0.2, 10.0)
	check("%s, %.1f m aside: it gets past the rock" % [kind, aside], across, "at %s" % pest.global_position)
	check("%s, %.1f m aside: without going into it" % [kind, aside], nearest[0] > 0.6 + pest.cover_margin - 0.05,
			"%.2f m from its middle" % nearest[0])


## An elf that keeps the rock between them from further off: the beetle keeps after it, and
## lunges, rather than losing it.
func _chased_round() -> void:
	await _reset("beetle", true, Vector3(1.9, 0, 0))
	_send(Vector3(-1.5, 0, 0))
	var lost_it := [false]
	var chased := [false]
	var lunged := await until(func() -> bool:
			chased[0] = chased[0] or pest.state() == Pest.State.CHASING
			lost_it[0] = lost_it[0] or (chased[0] and pest.state() == Pest.State.PATROLLING)
			return pest.state() == Pest.State.LUNGING, 6.0)
	check("across the rock and out of lunge reach, it comes on until it can lunge", lunged and not lost_it[0],
			"state %d at %s" % [pest.state(), pest.global_position])


## Puts the pest at [param at], facing the elf, on a beat of only that point.
func _send(at: Vector3) -> void:
	pest.start(PackedVector3Array([at]), PackedVector3Array())
	pest.global_position = at


func _reset(kind: String, with_rock: bool, elf_at: Vector3) -> void:
	for each: Node in [elf, pest, patch]:
		if is_instance_valid(each):
			each.free()
	patch = add_scene(PATCH_SCENE, Vector3.ZERO, world) as Node3D if with_rock else null
	elf = add_scene(ELF_SCENE, elf_at, world) as Elf
	pest = (load(KINDS[kind]) as PackedScene).instantiate() as Pest
	world.add_child(pest)
	await wait_frames(2)
