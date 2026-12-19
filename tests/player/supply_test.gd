extends GameTest
## Limited packages: each throw uses one, the HUD shows the count, a throw
## with none left still drifts but throws nothing, and riding over a loose
## package takes it back.

var level: Node
var cart: CartController
var thrower: Thrower
var hud: Hud
var marker: Node3D
var empty_throws := 0
var picked := 0
var thrown := 0


func run() -> void:
	level = load_level("res://levels/test_ride.tscn")
	cart = level.get_node("Cart")
	thrower = cart.get_node("Thrower")
	hud = level.get_node("Hud")
	marker = cart.get_node("LandingMarker")
	thrower.empty_throw.connect(func(_side: int) -> void: empty_throws += 1)
	thrower.picked_up.connect(func(_p: Package) -> void: picked += 1)
	thrower.thrown.connect(func(_p: Package) -> void: thrown += 1)
	await wait_frames(2)

	var start := thrower.starting_packages
	check("starts with starting_packages", thrower.packages == start, "%d" % thrower.packages)
	check("HUD shows the count", hud.count_text() == "x%d" % start, hud.count_text())

	# A throw uses one.
	Input.action_press("throw_right")
	await wait_seconds(0.3)
	Input.action_release("throw_right")
	await wait_frames(2)
	check("a throw uses one package", thrower.packages == start - 1, "%d" % thrower.packages)
	check("HUD follows", hud.count_text() == "x%d" % (start - 1), hud.count_text())

	# Let the drift settle and the cart get back up to speed.
	await wait_seconds(2.5)

	# A package dropped just ahead in the cart's path gets picked back up.
	var before := thrower.packages
	var dropped := _drop_ahead(cart.speed * 0.9)
	var waited := 0
	while picked == 0 and waited < 3 * FPS:
		await wait_frames(1)
		waited += 1
	check("riding over a loose package picks it up", picked == 1, "after %.2f s" % (float(waited) / FPS))
	check("pickup adds a package", thrower.packages == before + 1, "%d" % thrower.packages)
	await wait_seconds(0.5)
	check("picked-up package is removed", not is_instance_valid(dropped))

	# One a customer has taken is spent and can't be picked up.
	var taken: Package = thrower.package_scene.instantiate()
	level.add_child(taken)
	taken.hold()
	check("a held package is spent", taken.is_spent() and taken.loose_time() < 0.0)
	taken.queue_free()

	# With none left: still drifts, but throws nothing.
	thrower.add_packages(-99)
	check("count can't go below zero", thrower.packages == 0)
	check("HUD shows zero", hud.count_text() == "x0", hud.count_text())
	await wait_seconds(0.5)
	var thrown_before := thrown
	Input.action_press("throw_left")
	await wait_seconds(0.6)
	check("can still charge when empty", thrower.is_charging())
	check("and the cart drifts", cart.is_drifting())
	check("no aim arrow when empty", not marker.visible)
	Input.action_release("throw_left")
	await wait_frames(2)
	check("empty throw signalled", empty_throws == 1, "%d" % empty_throws)
	check("no package thrown when empty", thrown == thrown_before)
	check("still zero", thrower.packages == 0)


## Drops a package from just above the road, [param distance] ahead of the cart.
func _drop_ahead(distance: float) -> Package:
	var package: Package = thrower.package_scene.instantiate()
	level.add_child(package)
	var at := cart.global_position - cart.global_basis.z * distance + Vector3.UP * 0.5
	package.launch(at, Vector3.ZERO)
	# Only packages the thrower knows about can be picked up.
	thrower._loose.append(package)
	return package

