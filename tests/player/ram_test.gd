extends GameTest
## Riding into a folk standing in the road: it counts once, sends the folk
## flying ahead of the cart, slows the cart, lurches it, pops "OOF!" and
## kicks the camera.

var frame := 0
var level: Node3D
var cart: CartController
var folk: Character
var ram_frame := -1
var speed_before := 0.0
var speed_after := 0.0
var max_lurch := 0.0
var max_kick := 0.0
var saw_oof := false
var ahead_of_cart := -99.0


func run() -> void:
	level = load("res://levels/test_ride.tscn").instantiate()
	root.add_child(level)
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	if frame == 5:
		remove_thieves()
		cart = level.get_node("Cart")
		folk = level.get_node("TestChunk/Characters/Folk2")  # stands still
		cart.progress = 18.0
		cart.lateral_offset = 0.0
		cart._place()
		# Stand the folk in the middle of the road 10 m ahead.
		var chunk: Chunk = level.get_node("TestChunk")
		var spot := chunk.global_transform * chunk.frame_at(28.0)
		folk.set_beat(Transform3D(spot.basis, spot.origin), Vector3.ZERO, -spot.basis.z)
		cart.rammed.connect(_on_rammed)
		return false
	if ram_frame < 0:
		speed_before = cart.speed
	var body := cart.get_node("Body") as Node3D
	max_lurch = maxf(max_lurch, absf(body.rotation.x))
	var rig: CameraRig = level.get_node("CameraRig")
	max_kick = maxf(max_kick, absf(rig.camera.h_offset))
	for c: Node in level.get_node("DeliveryFeedback").get_children():
		if c is Label3D and (c as Label3D).text == "OOF!":
			saw_oof = true
	if ram_frame > 0 and frame - ram_frame == 30 and folk._ragdoll and folk._ragdoll.torso:
		ahead_of_cart = (folk._ragdoll.torso.global_position - cart.global_position).dot(-cart.global_basis.z)
	if frame < 360:
		return false
	check("rammed once (rams %d)" % cart.rams, cart.rams == 1)
	check("folk went down", ram_frame > 0)
	check("folk flying ahead of the cart 0.5 s later (%.1f m ahead)" % ahead_of_cart, ahead_of_cart > 0.5)
	check("cart slowed %.2f -> %.2f m/s" % [speed_before, speed_after], speed_after < speed_before * 0.75)
	check("cart lurched (%.1f deg)" % rad_to_deg(max_lurch), rad_to_deg(max_lurch) > 2.0)
	check("camera kicked (%.3f)" % max_kick, max_kick > 0.03)
	check("OOF! popup", saw_oof)
	check("folk back up by the end (state %s)" % Character.State.keys()[folk.state], folk.state != Character.State.DOWN)
	complete()
	return false


func _on_rammed(c: Character, _p: Vector3) -> void:
	print("ram frame %d %s progress %.1f speed %.2f" % [frame, c.name, cart.progress, cart.speed])
	if ram_frame < 0:
		ram_frame = frame
		speed_after = cart.speed


