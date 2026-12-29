extends GameTest
## A waiting customer nags (CustomerNag): it jumps, arms flung up, and calls out.
## The first nag comes first_wait after it has come out, later for each customer
## already waiting; then every interval, down to interval_min once it has waited
## full_after or the day is in its last frantic_time. Its bubble rises with it. It
## doesn't nag while shaking its head, knocked down or after the day's end, nor once it's
## served. With a patience it's the share of that that's gone that counts, however long it
## has waited and even in the day's last minute, and in the last quarter it nags every
## interval_cross. Small worlds with a spawner, and a Day where needed.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
## Slack when timing nags, in s: a few frames.
const SLACK := 0.06

var world: Node3D
var spawner: CustomerSpawner
var day: Day
var customers: Array[Character] = []
## For each customer that came out, the times it nagged (s).
var nags: Array[Array] = []


func run() -> void:
	await _test_first_nags()
	await _test_jump()
	await _test_intervals()
	await _test_head_shake()
	await _test_knocked_down()
	await _test_served()
	await _test_frantic_together()
	await _test_last_minute()
	await _test_day_end()
	await _test_patience()
	await _test_cross()
	await _test_patience_last_minute()


func _test_first_nags() -> void:
	await _start(3)
	var out := _now()
	await until(func() -> bool: return customers[0]._come_out_elapsed < 0.0, 3.0)
	var landed := _now()
	check("they take a while to come out", landed - out > 0.5, "%.2f s" % (landed - out))
	var nag := customers[0].nag
	await wait_seconds(nag.first_wait + nag.stagger * 2 + 0.2)
	for i in 3:
		var due := nag.first_wait + nag.stagger * i
		check("customer %d: first nag on time" % i, nags[i].size() == 1 and absf(nags[i][0] - landed - due) < SLACK,
				"%s after landing, due %.2f" % [nags[i].map(func(at: float) -> String: return "%.2f" % (at - landed)), due])
	await _end()
	var bystander := add_scene("res://entities/characters/character.tscn", Vector3.ZERO) as Character
	check("a bystander has no nag", bystander.nag == null and bystander.find_children("*", "CustomerNag", true, false).is_empty())
	bystander.free()


func _test_jump() -> void:
	await _start(1)
	var customer := customers[0]
	var visual := customer.get_node("Visual") as Node3D
	var fist := customer.get_node("Visual/Fist") as Node3D
	await until(func() -> bool: return not customer.is_coming_out() and customer._come_out_elapsed < 0.0, 3.0)
	await wait_frames(5)
	for urgent: bool in [false, true]:
		var label := "urgent jump" if urgent else "jump"
		customer.nag.waited = customer.nag.full_after if urgent else 0.0
		var high := customer.nag.jump_max if urgent else customer.nag.jump
		var rest := customer.head_top().y
		var hand := 0.0
		for i in 60:
			await physics_frame
			hand = maxf(hand, fist.position.y)
		Sfx.reset()
		customer.nag._left = 0.0
		var top := 0.0
		var rise := 0.0
		var flung := 0.0
		var lowest := 1.0
		var body := customer.global_position
		await physics_frame
		await physics_frame
		check("%s: it starts and calls out" % label, customer.nag.is_jumping() and Sfx.play_count(&"customer_nag") == 1)
		while customer.nag.is_jumping():
			top = maxf(top, visual.position.y)
			rise = maxf(rise, customer.head_top().y - rest)
			flung = maxf(flung, fist.position.y)
			lowest = minf(lowest, visual.scale.y)
			await physics_frame
		check("%s: as high as it should be" % label, absf(top - high) < 0.02, "%.2f m of %.2f" % [top, high])
		check("%s: head_top() rises with it" % label, absf(rise - high) < 0.02, "%.2f m of %.2f" % [rise, high])
		check("%s: the arms go up higher than a wave" % label, flung > hand + 0.15, "%.2f m, waving %.2f" % [flung, hand])
		check("%s: it squashes on the ground" % label, lowest < 1.0 - customer.nag.squash * 0.8, "to %.2f" % lowest)
		await wait_frames(2)
		check("%s: it lands on its body, which stayed put" % label, visual.transform.is_equal_approx(Transform3D.IDENTITY)
				and absf(customer.head_top().y - rest) < 0.001 and customer.global_position.distance_to(body) < 0.01)
	await _end()


func _test_intervals() -> void:
	await _start(1)
	var nag := customers[0].nag
	nag._left = 0.0
	await wait_seconds(nag.interval + 1.5)
	var gap := _gap(0)
	check("new: about every interval", gap < nag.interval and gap > lerpf(nag.interval, nag.interval_min, 0.1),
			"%.2f s of %.1f" % [gap, nag.interval])
	# Not frantic: only by having waited.
	nag.waited = nag.full_after
	nag._left = 0.0
	await wait_seconds(nag.interval_min * 2.0 + 0.5)
	gap = _gap(0)
	check("waited full_after: every interval_min", absf(gap - nag.interval_min) < SLACK and not nag.frantic,
			"%.2f s of %.1f" % [gap, nag.interval_min])
	await _end()


func _test_head_shake() -> void:
	await _start(1)
	var customer := customers[0]
	var nag := customer.nag
	await until(func() -> bool: return customer._come_out_elapsed < 0.0, 3.0)
	nag._left = 0.5
	check("head shake: a nag is nearly due", nags[0].is_empty() and nag.time_left() < 1.0, "%.2f s" % nag.time_left())
	var held := nag.time_left() + 1.0
	for i in ceili(held * FPS):
		customer.shake_head()
		await physics_frame
	check("head shake: no nag", nags[0].is_empty(), "%d in %.1f s" % [nags[0].size(), held])
	check("head shake: it nags again after", await until(func() -> bool: return nags[0].size() == 1,
			held + customer.head_shake_time))
	await _end()


func _test_knocked_down() -> void:
	await _start(1)
	var customer := customers[0]
	var nag := customer.nag
	var visual := customer.get_node("Visual") as Node3D
	await until(func() -> bool: return customer._come_out_elapsed < 0.0, 3.0)
	nag._left = 0.0
	await until(func() -> bool: return visual.position.y > nag.jump * 0.8, 1.0)
	check("knocked down: in mid-jump", nag.is_jumping() and visual.position.y > nag.jump * 0.8, "%.2f m" % visual.position.y)
	nag._left = 0.5
	customer.min_down_time = 2.0
	customer.max_down_time = 2.0
	customer.bonk(null, customer.global_position + Vector3.UP, Vector3(8, 0, 0))
	check("knocked down: the jump is over", not nag.is_jumping() and visual.position.is_zero_approx())
	var before := nags[0].size()
	await wait_seconds(1.8)
	check("knocked down: no nag", customer.state == Character.State.DOWN and nags[0].size() == before)
	check("knocked down: it's back to waiting", await until(func() -> bool:
			return customer.state == Character.State.WALKING, 20.0) and nags[0].size() == before)
	check("knocked down: it nags again after", await until(func() -> bool: return nags[0].size() > before, 1.0))
	await _end()


func _test_served() -> void:
	await _start(1)
	var customer := customers[0]
	var nag := customer.nag
	var visual := customer.get_node("Visual") as Node3D
	await until(func() -> bool: return customer._come_out_elapsed < 0.0, 3.0)
	nag._left = 0.0
	await until(func() -> bool: return visual.position.y > nag.jump * 0.8, 1.0)
	nag._left = 0.5
	# With no balloon to take it away it goes back to standing there.
	customer.balloon_scene = null
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	customer.serve_by_mailbox(package)
	var held := customer.carried_package()
	check("served in mid-jump: the package is in its arms, on the body", held != null and not nag.is_jumping()
			and customer.to_local(held.global_position).distance_to(Character.carry_offset(held)) < 0.01)
	var before := nags[0].size()
	await wait_seconds(1.0)
	check("served: no more nags", customer.state == Character.State.WALKING and before == 1 and nags[0].size() == before,
			"%d, state %d" % [nags[0].size(), customer.state])
	await _end()


## Everyone turning frantic at once, with their next nags due on the same frame.
func _test_frantic_together() -> void:
	await _start(4)
	await until(func() -> bool: return customers[0]._come_out_elapsed < 0.0, 3.0)
	var nag := customers[0].nag
	for customer in customers:
		customer.nag._left = nag.interval
	var at := _now()
	spawner.frantic = true
	await wait_seconds(nag.interval_min * 2.0 + 0.1)
	var times: Array[float] = []
	var late := false
	for i in 4:
		late = late or nags[i].is_empty() or nags[i][0] - at > nag.interval_min + SLACK
		check("frantic: customer %d nags every interval_min" % i, nags[i].size() == 2 and absf(_gap(i) - nag.interval_min) < SLACK,
				"%s" % [nags[i]])
		for time: float in nags[i]:
			times.append(time)
	check("frantic: nobody waits out the old time", not late)
	times.sort()
	var closest := INF
	for i in range(1, times.size()):
		closest = minf(closest, times[i] - times[i - 1])
	check("frantic: never two together", closest > nag.stagger - SLACK, "%.2f s apart" % closest)
	await _end()


func _test_last_minute() -> void:
	await _start(2, 12.0, [0.0, 2.0])
	day.frantic_time = 11.0
	var nag := customers[0].nag
	await wait_seconds(0.5)
	check("the last minute hasn't come yet", not spawner.frantic and nag.urgency() < 0.1, "%.1f s left" % day.time_left())
	check("then they're frantic", await until(func() -> bool: return spawner.frantic, 1.0) and nag.urgency() == 1.0
			and absf(day.time_left() - day.frantic_time) < SLACK, "%.2f s left" % day.time_left())
	await until(func() -> bool: return customers.size() == 2, 2.0)
	var late := customers[1].nag
	check("one who comes out now is too", late.urgency() == 1.0 and late.waited < 0.1, "waited %.2f s" % late.waited)
	late._left = 0.0
	await until(func() -> bool: return nags[1].size() == 2, late.interval_min + 1.0)
	check("and nags every interval_min", nags[1].size() == 2 and absf(_gap(1) - late.interval_min) < SLACK,
			"%.2f s of %.1f" % [_gap(1), late.interval_min])
	await _end()

	# The day's clock frozen, as when testing: it never gets there.
	await _start(1, 12.0, [0.0])
	day.frantic_time = 11.0
	day.process_mode = Node.PROCESS_MODE_DISABLED
	customers[0].nag._left = 0.0
	await wait_seconds(2.0)
	check("frozen clock: they nag, but not frantic", nags[0].size() == 1 and not spawner.frantic, "%d nags" % nags[0].size())
	await _end()


func _test_day_end() -> void:
	await _start(1, 2.0, [0.0])
	var nag := customers[0].nag
	nag._left = 0.0
	# So another is due soon after the end.
	nag.waited = nag.full_after
	await until(func() -> bool: return day.state == Day.State.OVER, 3.0)
	var before := nags[0].size()
	check("day's end: it nagged till then and still waits", before > 0 and customers[0].wants_package(), "%d nags" % before)
	await wait_seconds(nag.interval_min + 0.5)
	check("day's end: no more nags", nags[0].size() == before, "%d more" % (nags[0].size() - before))
	await _end()


func _test_patience() -> void:
	await _start(1, 0.0, [], 1000.0)
	var nag := customers[0].nag
	await _land()
	for share: float in [1.0, 0.5, 0.3]:
		_set_share(0, share)
		await wait_frames(2)
		check("patience: %.1f left, so that much less is its urgency" % share,
				absf(nag.urgency() - (1.0 - share)) < 0.01, "%.3f" % nag.urgency())
	_set_share(0, 1.0)
	nag.waited = nag.full_after
	await wait_frames(2)
	check("patience: how long it has waited doesn't count", nag.urgency() < 0.01, "%.3f" % nag.urgency())
	_set_share(0, 0.5)
	await wait_frames(2)
	nag._left = 0.0
	await wait_frames(2)
	var due := lerpf(nag.interval, nag.interval_min, 0.5)
	check("patience: half gone, the next nag is half way between the two intervals",
			nags[0].size() == 1 and absf(nag.time_left() - due) < 0.1, "%.2f s of %.1f" % [nag.time_left(), due])
	await _end()


## Two who came out together turn cross on the same frame.
func _test_cross() -> void:
	await _start(2, 0.0, [], 1000.0)
	await _land()
	var nag := customers[0].nag
	for i in 2:
		_set_share(i, 0.26)
		customers[i].nag._left = 10.0 + nag.stagger * i
	await wait_seconds(nag.interval_cross + 0.2)
	check("cross: not yet with more than a quarter left", nags[0].is_empty() and nags[1].is_empty()
			and not nag.is_cross() and nag.time_left() > nag.interval_cross, "%.1f s to go" % nag.time_left())
	var at := _now()
	for i in 2:
		_set_share(i, 0.24)
	await wait_seconds(nag.interval_cross * 3.0 + 0.2)
	for i in 2:
		check("cross: customer %d's next nag comes soon" % i, not nags[i].is_empty()
				and nags[i][0] - at <= nag.interval_cross + SLACK, "%s from %.2f" % [nags[i], at])
		check("cross: customer %d nags every interval_cross" % i, nags[i].size() >= 3
				and absf(_gap(i) - nag.interval_cross) < SLACK, "%.2f s of %.1f" % [_gap(i), nag.interval_cross])
	var closest := INF
	for one: float in nags[0]:
		for other: float in nags[1]:
			closest = minf(closest, absf(one - other))
	check("cross: not both together", closest > nag.stagger - SLACK, "%.2f s apart" % closest)
	await _end()


func _test_patience_last_minute() -> void:
	await _start(2, 12.0, [0.0, 2.0], 1000.0)
	day.frantic_time = 11.0
	var nag := customers[0].nag
	await wait_seconds(0.5)
	nag._left = 15.0
	check("patience, the last minute: setup: it comes", not spawner.frantic
			and await until(func() -> bool: return spawner.frantic, 1.0))
	await wait_frames(2)
	check("patience, the last minute: a fresh customer isn't frantic", spawner.frantic and nag.urgency() < 0.05,
			"%.3f" % nag.urgency())
	check("patience, the last minute: nor is their next nag any sooner", nag.time_left() > 13.0,
			"%.1f s" % nag.time_left())
	await until(func() -> bool: return customers.size() == 2, 2.0)
	check("patience, the last minute: nor one who comes out in it", customers.size() == 2
			and customers[1].nag.urgency() < 0.05, "%d out" % customers.size())
	_set_share(0, 0.4)
	await wait_frames(2)
	check("patience, the last minute: only their own time counts", absf(nag.urgency() - 0.6) < 0.01,
			"%.3f" % nag.urgency())
	await _end()


## Waits until the first customer has landed and can nag.
func _land() -> void:
	await until(func() -> bool: return customers[0]._come_out_elapsed < 0.0, 3.0)


## Leaves customer [param i] with [param share] of their patience.
func _set_share(i: int, share: float) -> void:
	for home in spawner.get_homes():
		if home.customer == customers[i]:
			spawner._waited[home] = spawner.patience * (1.0 - share)


## A fresh world whose spawner puts out [param count] customers at once, or with
## [param length], a Day that long with one at each of [param times]. They wait
## [param patience] seconds (0: forever).
func _start(count: int, length := 0.0, times := [], patience := 0.0) -> void:
	world = make_world()
	customers.clear()
	nags.clear()
	for i in count:
		var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
		home.has_mailbox = false
		home.has_yard = false
		# Clear of the house, which would push them off their spot.
		home.customer_distance = 1.0
		home.position.x = i * 8.0 - 12.0
		world.add_child(home)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = 7
	spawner.auto_start = false
	spawner.waiting_count = count
	spawner.patience = patience
	spawner.customer_spawned.connect(_on_spawned)
	if length > 0.0:
		spawner.wave_times = PackedFloat32Array(times)
		var sizes := PackedInt32Array()
		sizes.resize(times.size())
		sizes.fill(1)
		spawner.wave_sizes = sizes
	world.add_child(spawner)
	day = null
	if length > 0.0:
		day = Day.new()
		day.spawner = spawner
		day.day_length = length
		day.frantic_time = 0.0
		world.add_child(day)
	await wait_frames(3)
	if day:
		day.start_now()
	else:
		spawner.start()


func _on_spawned(customer: Character, _home: Home) -> void:
	var times := []
	customers.append(customer)
	nags.append(times)
	customer.nag.nagged.connect(func() -> void: times.append(_now()))


func _end() -> void:
	world.queue_free()
	await wait_frames(2)


## Seconds between customer [param i]'s last two nags (-1 with fewer).
func _gap(i: int) -> float:
	return nags[i][-1] - nags[i][-2] if nags[i].size() > 1 else -1.0


func _now() -> float:
	return Engine.get_physics_frames() / float(FPS)
