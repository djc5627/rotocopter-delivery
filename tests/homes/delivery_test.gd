extends GameTest
## End-to-end delivery test on test_ride: an autopilot charges and releases
## real throw inputs to hit chosen targets, and checks tiers, combo, flags,
## popups and the overlay.

var frame := 0
var level: Node3D
var cart: CartController
var thrower: Thrower
var tracker: DeliveryTracker
var feedback: DeliveryFeedback
var homes: Dictionary = {}
var results: Array[Dictionary] = []
var popup_texts: Array[String] = []

# Each target: home name ("" for none), zone ("mailbox"/"porch"/"lawn"/"road"),
# expected tier, expected combo after, expected reason, lap (0 or 1).
var targets: Array[Dictionary] = [
	{"home": "Home1", "zone": "mailbox", "tier": Delivery.Tier.PERFECT, "combo": 1, "reason": "", "lap": 0},
	{"home": "Home2", "zone": "porch", "tier": Delivery.Tier.GOOD, "combo": 1, "reason": "", "lap": 0},
	{"home": "Home3", "zone": "mailbox", "tier": Delivery.Tier.PERFECT, "combo": 2, "reason": "", "lap": 0},
	{"home": "Home4", "zone": "mailbox", "tier": Delivery.Tier.MISS, "combo": 0, "reason": "not a customer", "lap": 0},
	{"home": "Home5", "zone": "lawn", "tier": Delivery.Tier.SLOPPY, "combo": 0, "reason": "", "lap": 0},
	{"home": "", "zone": "road", "tier": Delivery.Tier.MISS, "combo": 0, "reason": "", "lap": 0},
	{"home": "Home1", "zone": "mailbox", "tier": Delivery.Tier.MISS, "combo": 0, "reason": "already delivered", "lap": 1},
]
var current := 0
var plans: Array[Dictionary] = []
var pressed := false
var lap := 0
var last_progress := 0.0
var side_action := ""


func run() -> void:
	level = load("res://levels/test_ride.tscn").instantiate()
	# Mailbox grading only: take the characters out so they don't block throws.
	level.get_node("TestChunk/Characters").free()
	root.add_child(level)
	remove_thieves()
	cart = level.get_node("Cart")
	thrower = cart.get_node("Thrower")
	# The plan rides the route twice, timed by hand: no bell or lap fades.
	level.get_node("RouteRun").process_mode = Node.PROCESS_MODE_DISABLED
	# This tests mailbox grading, not throwing: the plan below assumes the
	# cart rides straight at cruise speed and throws go straight out to the
	# side, so turn off the drift (slowdown, slide, swing) and aim sideways.
	thrower.aim_mode = Thrower.AimMode.STICK
	thrower.base_forward_angle = 0.0
	cart.drift_speed = cart.max_speed
	cart.drift_steer_scale = 0.0
	tracker = level.get_node("DeliveryTracker")
	feedback = level.get_node("DeliveryFeedback")
	for h: Node in level.get_node("TestChunk/Homes").get_children():
		homes[h.name] = h
	tracker.delivery_made.connect(func(r: Dictionary) -> void: results.append(r))
	feedback.child_entered_tree.connect(func(n: Node) -> void:
		if n is Label3D: popup_texts.append((n as Label3D).text))
	await completed


## Target point and expected grading for a target.
func _target_point(t: Dictionary) -> Vector3:
	if t.zone == "road":
		var f := cart.chunk.global_transform * cart.chunk.frame_at(88.0)
		return f.origin + f.basis.x * 3.0
	var home: Home = homes[t.home]
	match t.zone:
		"mailbox":
			return home.get_node("MailboxZone").global_position
		"porch":
			return home.get_node("Porch").global_position + Vector3.UP * 0.25
		_:
			return home.to_global(Vector3(-2.5, 0.0, -3.0))  # open lawn, off the porch


func _matches(t: Dictionary, grade: Dictionary) -> bool:
	var home_ok: bool = (grade.home == null) if t.home == "" else (grade.home == homes[t.home])
	var tier_by_zone := {"mailbox": Delivery.Tier.PERFECT, "porch": Delivery.Tier.GOOD,
		"lawn": Delivery.Tier.SLOPPY, "road": Delivery.Tier.MISS}
	return home_ok and grade.tier == tier_by_zone[t.zone]


## Prediction if the cart were at progress p with charge c, thrown to side.
func _predict(space: PhysicsDirectSpaceState3D, p: float, c: float, side: int) -> Dictionary:
	cart.progress = p
	cart.lateral_offset = 0.0
	cart.lateral_velocity = 0.0
	cart.speed = cart.cruise_speed
	cart._place()
	thrower.charging_side = side
	thrower.charge = c
	var st := thrower.launch_state()
	thrower.charging_side = 0
	thrower.charge = 0.0
	return ThrowArc.trace(space, st.origin, st.velocity, ThrowArc.default_gravity(), 1 | 8)


func _plan_all(space: PhysicsDirectSpaceState3D) -> void:
	var saved := cart.progress
	var per_frame := cart.cruise_speed / 60.0
	for t: Dictionary in targets:
		var aim := _target_point(t)
		var road_d: float = 88.0 if t.home == "" else (homes[t.home] as Home).road_distance
		var side: int = 1 if t.home == "" else int((homes[t.home] as Home).side)
		var best := {}
		var best_err := INF
		var k := 0
		while k <= 54:
			var c := k / 54.0
			var p := road_d - 20.0
			while p < road_d + 4.0:
				var hit := _predict(space, p, c, side)
				if not hit.is_empty():
					var grade := Delivery.grade(space, hit.position, hit.collider)
					var err := Vector2(hit.position.x - aim.x, hit.position.z - aim.z).length()
					if _matches(t, grade) and err < best_err:
						best_err = err
						best = {"release_p": p, "k": k, "side": side}
				p += per_frame
			k += 1
		if best.is_empty():
			print("PLAN FAILED for %s %s" % [t.home, t.zone])
			best = {"release_p": road_d, "k": 0, "side": side}
		best.start_p = best.release_p - (best.k + 1) * per_frame
		plans.append(best)
	cart.progress = saved
	cart._place()


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		_plan_all(root.get_world_3d().direct_space_state)
		# Make Home3 a customer and Home4 not, to test combo x2 and "not a customer".
		(homes["Home3"] as Home).is_customer = true
		(homes["Home4"] as Home).is_customer = false
		cart.progress = 0.0
	return false


func _process(_delta: float) -> bool:
	if frame < 4:
		return false
	if cart.progress < last_progress - 50.0:
		lap += 1
	last_progress = cart.progress

	if current < targets.size():
		var t := targets[current]
		var plan := plans[current]
		if lap == t.lap and not pressed and cart.progress >= plan.start_p and cart.progress < plan.start_p + 1.0:
			side_action = "throw_right" if plan.side > 0 else "throw_left"
			Input.action_press(side_action)
			pressed = true
		elif pressed and thrower.is_charging() and thrower.charge >= plan.k / 54.0 - 0.0001:
			Input.action_release(side_action)
			pressed = false
			current += 1

	if frame == 2000 or (current >= targets.size() and results.size() >= targets.size() and frame % 60 == 0):
		_report()
		complete()
		return false
	return false


func _report() -> void:
	for i: int in targets.size():
		var t := targets[i]
		if i >= results.size():
			check("target %d (%s %s) graded" % [i + 1, t.home, t.zone], false, "no result")
			continue
		var r := results[i]
		var home_name: String = (r.home as Home).name if r.home else "-"
		var ok: bool = r.tier == t.tier and r.combo == t.combo and r.reason == t.reason
		check("%d. %s %s -> %s on %s, combo %d%s" % [i + 1, t.home if t.home != "" else "road", t.zone,
			Delivery.tier_name(r.tier), home_name, r.combo, " (%s)" % r.reason if r.reason != "" else ""], ok,
			"want %s combo %d %s" % [Delivery.tier_name(t.tier), t.combo, t.reason])
	check("tally P2 G1 S1 M3", tracker.tally == [2, 1, 1, 3], "%s" % [tracker.tally])
	check("best combo 2", tracker.best_combo == 2, "%d" % tracker.best_combo)
	var flags := []
	for n: String in ["Home1", "Home2", "Home3", "Home5"]:
		flags.append((homes[n].get_node("Mailbox/Flag") as Node3D).visible)
	check("delivered homes lowered their flags", not flags.has(true), "%s" % [flags])
	print("popups: %s" % [popup_texts])
	check("one popup per delivery", popup_texts.size() == results.size(), "")
	var overlay := (level.get_node("DebugOverlay/Label") as Label).text.split("\n")[5]
	print("overlay: " + overlay)


