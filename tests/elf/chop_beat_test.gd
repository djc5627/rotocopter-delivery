extends GameTest
## Chopping to the beat (ElfChop). A press in the dial's slice, from its first frame to the very
## one the dial ends on, is a strong hit; one just before spoils the dial, and one just after is
## a first press again. A spoiled dial ends in a normal hit whatever is pressed, so mashing takes
## a tree in just the time holding does, and the beat in a third of it. Each thing that ends the
## chopping early does, dial and all. An enemy in reach gets the press, and a strong hit never
## waits for whack_cooldown. Presses count for the dial facing any way, and two elves' dials are
## their own. Only a first press sends the saw. A tap that's over between two physics frames
## counts. (Holding: hold_chop_test.gd.) Builds its own world, with a fresh elf and tree for each
## part. Use is pressed with touch_use.
##
## Frames are counted from the first press: a tap [code]_tap_at(n)[/code] is read n physics
## frames after it.

const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const SAW_SCENE := "res://world/props/saw/tree_saw.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LOG := "res://data/items/log.tres"
## Where the elf stands to chop a tree at the origin, facing it (-Z).
const STAND := Vector3(0, 0, 1.1)
## Out of everyone's reach.
const FAR := Vector3(30, 0, 0)
const JOYPAD := 7

var world: Node3D
var elf: Elf
var tree: ChoppableTree
var chop: ElfChop
## Strong hits signalled since _build().
var strong := 0
## Physics frames from the first press to the next one that would be read.
var frame := 0


func run() -> void:
	await _slice()
	await _dial()
	await _spoiled()
	await _speeds()
	await _let_go()
	await _ends_early()
	await _enemy()
	await _cooldown()
	await _turned_away()
	await _two_elves()
	await _saw()
	await _old_tree()
	await _short_taps()
	world.free()


## The first and last frames a press is strong, and those just outside.
func _slice() -> void:
	await _build()
	var opens := _opens()
	var ends := _ends()
	check("setup: the slice has some frames, and is the dial's end", opens > 2 and ends > opens + 2,
			"%d to %d" % [opens, ends])
	for case: Array in [[opens - 1, 1, 0, true], [opens, 1 + chop.strong_hits, 1, false],
			[ends, 1 + chop.strong_hits, 1, false], [ends + 1, 2, 0, false]]:
		await _build()
		await _tap()
		check("a first press hits at once", _work() == 1 and chop.tree() == tree, "%d" % _work())
		await _tap_at(case[0])
		check("a press %d frames on, with the slice from %d to %d: %d whacks in all" % [case[0], opens, ends, case[1]],
				_work() == case[1] and strong == case[2] and chop.is_spoiled() == case[3],
				"%d whacks, %d strong, spoiled %s" % [_work(), strong, chop.is_spoiled()])
		check("the dial is up, and new unless it's spoiled", chop.tree() == tree
				and (chop.dial_share() < 0.05) != bool(case[3]), "%.2f round" % chop.dial_share())


## What the dial shows agrees with what a press does.
func _dial() -> void:
	await _build()
	check("no dial before the first press", chop.tree() == null and chop.dial_share() == 0.0
			and not chop.is_in_slice() and not chop.is_spoiled())
	await _tap()
	var wrong := 0
	var last := 0.0
	while frame < _ends():
		if chop.is_in_slice() != (frame >= _opens()) or chop.is_in_slice() != (chop.dial_share() >= chop.slice_from()) \
				or chop.dial_share() <= last or absf(chop.dial_share() - frame / (chop.dial_time() * FPS)) > 0.001:
			wrong += 1
		last = chop.dial_share()
		await _wait(1)
	check("the hand goes evenly round, into the slice where a press turns strong", wrong == 0 and last > 0.95,
			"%d frames wrong, to %.2f" % [wrong, last])


## An early press, and then one in the slice: a normal hit as the dial ends, held or not.
func _spoiled() -> void:
	await _build()
	await _tap()
	await _tap_at(10)
	check("an early press spoils it", chop.is_spoiled() and _work() == 1)
	await _tap_at(_opens() + 2)
	check("then one in the slice does nothing", chop.is_spoiled() and not chop.is_in_slice() and _work() == 1 and strong == 0)
	await _wait(_ends() - frame)
	check("nor anything before the dial ends", _work() == 1, "%d" % _work())
	await _wait(1)
	check("which lands a normal hit, and a new dial", _work() == 2 and strong == 0 and chop.tree() == tree
			and not chop.is_spoiled() and chop.dial_share() < 0.05, "%d" % _work())


## A whole tree by holding, by mashing and on the beat.
func _speeds() -> void:
	var whacks := tree.hits_per_log * tree.logs_per_tree
	var holding := await _fell(func() -> void: elf.touch_use = true)
	check("holding takes a normal hit a dial, and none is strong", strong == 0
			and holding == (whacks - 1) * _ends(), "%.1f s" % (float(holding) / FPS))
	var mashing := await _fell(func() -> void: elf.touch_use = frame % 6 < 3)
	check("mashing takes just as long", strong == 0 and mashing == holding, "%d and %d frames" % [mashing, holding])
	var beat := await _fell(func() -> void: elf.touch_use = frame == 0 or chop.is_in_slice())
	var needs := ceili(float(whacks - 1) / chop.strong_hits)
	check("on the beat it takes one normal and %d strong hits" % needs, strong == needs and elf.use_presses == needs + 1,
			"%d strong, %d presses" % [strong, elf.use_presses])
	check("over three times as fast", beat * 3 < holding, "%.1f s and %.1f" % [float(beat) / FPS, float(holding) / FPS])


## Letting go early doesn't stop the dial. Not held as it ends, it's over, with no hit.
func _let_go() -> void:
	await _build()
	await _tap()
	await _wait(_ends() - frame)
	check("let go at once, the dial goes on to its end", chop.tree() == tree and _work() == 1)
	await _wait(1)
	check("and then the chopping is over", chop.tree() == null and chop.dial_share() == 0.0 and _work() == 1)
	var at := elf.global_position
	await _tap()
	await wait_frames(8)
	check("the next press is a first one, with its hop", _work() == 2 and elf.global_position.distance_to(at) > 0.05,
			"%d, %.2f m" % [_work(), elf.global_position.distance_to(at)])


func _ends_early() -> void:
	var ways: Dictionary[String, Callable] = {
		"the tree felled": func() -> void:
			while tree.is_choppable():
				tree.work(1.0, STAND),
		"the tree gone": func() -> void: tree.free(),
		"walking out of reach": func() -> void: elf.global_position = Vector3(0, 0, elf.chop_range + 0.1),
		"something in its arms": func() -> void:
			elf._pick_up(ItemBin.make_item(load(LOG) as DeliveryItem, load(PACKAGE_SCENE) as PackedScene, 0.0)),
		"a hit": func() -> void: elf.hearts().hit(1, Vector3.FORWARD),
		"a knock-out": func() -> void: elf.hearts().hit(elf.hearts().max_hearts, Vector3.FORWARD),
		"its controls going off": func() -> void: elf.controls_off = true,
		"an enemy in reach": func() -> void: _add_pest(STAND + Vector3(-0.6, 0, -1.0)),
	}
	for way in ways:
		await _build()
		elf.touch_use = true
		await _wait(20)
		check("setup: %s: a dial is up" % way, chop.tree() == tree and _work() == 1)
		ways[way].call()
		await _wait(1)
		check("%s ends it" % way, chop.tree() == null and chop.dial_share() == 0.0 and not chop.is_in_slice())
		if way == "walking out of reach":
			elf.global_position = STAND
		var before := _work() if is_instance_valid(tree) else 0
		await _wait(ceili(_ends() * 1.2))
		check("%s: and holding on hits no more" % way, not is_instance_valid(tree) or _work() == before)


## A press in the slice with an enemy in reach, there since this very frame, is for the enemy.
func _enemy() -> void:
	await _build()
	var pest := _add_pest(FAR)
	var health := pest.health()
	await _tap()
	await _wait(_opens() + 1 - frame)
	check("setup: in the slice", chop.is_in_slice())
	pest.global_position = STAND + Vector3(-0.6, 0, -1.0)
	await _tap()
	check("an enemy in reach is whacked, not the tree", pest.health() == health - 1 and _work() == 1 and strong == 0,
			"health %d, %d whacks" % [pest.health(), _work()])
	check("and the dial is gone", chop.tree() == null)
	# One hit from gone, and gone by the end of the frame: still the end of the chopping.
	await _build()
	pest = _add_pest(FAR, 1)
	await _tap()
	await _wait(ceili(elf.whack_cooldown * FPS) + 1)
	pest.global_position = STAND + Vector3(-0.6, 0, -1.0)
	await _tap()
	check("even one the whack beats ends it", not pest.is_active() and chop.tree() == null,
			"health %d, dial at %.2f" % [pest.health(), chop.dial_share()])


## However long whack_cooldown is, the dial's hits come. It still keeps a whack from an enemy.
func _cooldown() -> void:
	await _build()
	elf.whack_cooldown = chop.dial_time() * 3.0
	var pest := _add_pest(FAR)
	var health := pest.health()
	await _tap()
	await _tap_at(_opens() + 1)
	check("a strong hit doesn't wait for whack_cooldown", strong == 1 and _work() == 1 + chop.strong_hits)
	pest.global_position = STAND + Vector3(-0.6, 0, -1.0)
	await _wait(3)
	await _tap()
	check("but a whack at an enemy does", elf.whack_target() == pest and pest.health() == health
			and elf.whack().is_ready())


func _turned_away() -> void:
	await _build()
	await _tap()
	await _wait(_opens() + 1 - frame)
	elf.rotation.y = PI
	check("setup: turned away, the tree isn't Use's target", elf.use_target() == null)
	await _tap()
	check("a press in the slice still counts", strong == 1 and _work() == 1 + chop.strong_hits)


func _two_elves() -> void:
	await _build()
	var other := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	other.player_index = 2
	other.position = -STAND
	other.rotation.y = PI
	world.add_child(other)
	await wait_frames(3)
	frame = 0
	await _tap()
	await _wait(20 - frame)
	other.touch_use = true
	await _wait(1)
	other.touch_use = false
	check("two elves: each has its own dial", chop.tree() == tree and other.chop().tree() == tree
			and chop.dial_share() > other.chop().dial_share() + 0.2 and _work() == 2, "%d whacks" % _work())
	await _tap_at(30)
	check("one's early press leaves the other's alone", chop.is_spoiled() and not other.chop().is_spoiled())
	await _wait(20 + _opens() + 1 - frame)
	other.touch_use = true
	await _wait(1)
	other.touch_use = false
	# The first one's spoiled dial has ended by now: its own normal hit.
	check("and the other's strong hit adds to its hits", _work() == 3 + chop.strong_hits and strong == 0,
			"%d whacks" % _work())


func _saw() -> void:
	await _build()
	var saw := add_scene(SAW_SCENE, Vector3(-4, 0, 3), world) as TreeSaw
	await _tap()
	saw.active = true
	await _tap_at(_opens() + 1)
	check("a strong hit doesn't send the saw there", strong == 1 and saw.is_free())
	await _wait(_ends() + 3)
	check("setup: the dial is over", chop.tree() == null)
	await _tap()
	check("a first press does", saw.is_cutting() and saw.tree() == tree)


func _old_tree() -> void:
	await _build()
	tree.set_todays_jobs([SideJob.OLD_TREE])
	await wait_frames(3)
	frame = 0
	await _tap()
	await _tap_at(_opens() + 1)
	check("a strong hit counts as much on the old tree", tree.old_tree().taken() == 1 + chop.strong_hits,
			"%d" % tree.old_tree().taken())


## Down and up again before a physics frame has looked: on the keyboard and on a controller.
func _short_taps() -> void:
	for pad: bool in [false, true]:
		await _build()
		if pad:
			elf.joypad_id = JOYPAD
			await wait_frames(2)
		_short_tap(pad)
		await wait_frames(3)
		check("a tap over between two frames counts once, by %s" % ("controller" if pad else "key"),
				elf.use_presses == 1 and not elf.use_held() and _work() == 1,
				"%d presses, %d whacks" % [elf.use_presses, _work()])
		_short_tap(pad)
		await wait_frames(3)
		check("and so does an early one", chop.is_spoiled() and elf.use_presses == 2, "%d presses" % elf.use_presses)


func _short_tap(pad: bool) -> void:
	for down: bool in [true, false]:
		if pad:
			var button := InputEventJoypadButton.new()
			button.device = JOYPAD
			button.button_index = JOY_BUTTON_X
			button.pressed = down
			Input.parse_input_event(button)
		else:
			var action := InputEventAction.new()
			action.action = &"p1_use"
			action.pressed = down
			Input.parse_input_event(action)
	Input.flush_buffered_events()


## Physics frames from the first press until its tree is a stump, with [param play] setting
## touch_use before each.
func _fell(play: Callable) -> int:
	await _build()
	var limit := tree.hits_per_log * tree.logs_per_tree * (_ends() + 1)
	while tree.is_choppable() and frame < limit:
		play.call()
		await _wait(1)
	elf.touch_use = false
	check("setup: the tree is felled", not tree.is_choppable())
	# The one that felled it was read a frame ago.
	return frame - 1


## The first frame after a hit that a press is strong on, and the one the dial ends on.
func _opens() -> int:
	return ceili((chop.beat_time - chop.beat_window * 0.5) * FPS)


func _ends() -> int:
	return ceili(chop.dial_time() * FPS)


## Whacks' worth the tree has taken.
func _work() -> int:
	return tree.logs_out() * tree.hits_per_log + tree.hits()


## A tap of Use that's down for one physics frame.
func _tap() -> void:
	elf.touch_use = true
	await _wait(1)
	elf.touch_use = false


## A tap read [param at] frames after the first press.
func _tap_at(at: int) -> void:
	await _wait(at - frame)
	await _tap()


func _wait(frames: int) -> void:
	frame += frames
	if frames > 0:
		await wait_frames(frames)


## A beetle that stands still, with [param health] or, by default, its own.
func _add_pest(at: Vector3, health := 0) -> Pest:
	var pest := add_scene(PEST_SCENE, at, world) as Pest
	if health > 0:
		pest.max_health = health
	pest.set_physics_process(false)
	pest.start(PackedVector3Array([at]), PackedVector3Array())
	return pest


## A fresh world: a tree at the origin and an elf at STAND facing it.
func _build() -> void:
	if world:
		world.free()
	world = make_world()
	tree = add_scene(TREE_SCENE, Vector3.ZERO, world) as ChoppableTree
	elf = add_scene(ELF_SCENE, STAND, world) as Elf
	await wait_frames(3)
	chop = elf.chop()
	strong = 0
	chop.strong_hit.connect(func(at: ChoppableTree) -> void: strong += int(at == tree))
	frame = 0
