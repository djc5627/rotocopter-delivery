extends GameTest
## A bonk freezes the game briefly, kicks the camera, bursts particles and
## squashes the package; all of it wears off.

var frame := 0
var level: Node3D
var folk: Character
var tracker: DeliveryTracker
var feedback: HitFeedback
var rig: CameraRig
var package: Package
var hit_frame := -1
var min_scale := 1.0
var max_kick := 0.0
var max_particles := 0
var squash_seen := false
var freeze_frames := 0


func run() -> void:
	level = load("res://levels/test_ride.tscn").instantiate()
	root.add_child(level)
	await completed


func _process(_delta: float) -> bool:
	if hit_frame < 0:
		return false
	min_scale = minf(min_scale, Engine.time_scale)
	if Engine.time_scale < 1.0:
		freeze_frames += 1
	max_kick = maxf(max_kick, absf(rig.camera.h_offset) + absf(rig.camera.v_offset))
	var count := 0
	for c: Node in feedback.get_children():
		if c is CPUParticles3D:
			count += 1
	max_particles = maxi(max_particles, count)
	if is_instance_valid(package) and package.get_node("Mesh").scale.y < 0.9:
		squash_seen = true
	return false


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	if frame == 5:
		var thrower: Thrower = level.get_node("Cart/Thrower")
		tracker = level.get_node("DeliveryTracker")
		feedback = level.get_node("HitFeedback")
		rig = level.get_node("CameraRig")
		folk = level.get_node("TestChunk/Characters/Folk5")
		tracker.character_bonked.connect(func(_c: Character, _p: Vector3) -> void: hit_frame = frame)
		package = thrower.package_scene.instantiate()
		level.add_child(package)
		thrower.thrown.emit(package)
		var target := folk.global_position + Vector3.UP
		var origin := target + Vector3(-6, 0, 0)
		var flight := 0.4
		package.launch(origin, (target - origin) / flight + Vector3.UP * 0.5 * ThrowArc.default_gravity() * flight)
		return false
	if hit_frame < 0 or frame - hit_frame < 150:
		if frame > 400:
			check("bonk happened", false)
			complete()
			return false
		return false
	check("game froze on the hit (time scale %.2f for %d frames)" % [min_scale, freeze_frames], min_scale <= 0.1 and freeze_frames >= 2 and freeze_frames < 30)
	check("time scale back to normal (%.2f)" % Engine.time_scale, is_equal_approx(Engine.time_scale, 1.0))
	check("camera kicked (max offset %.3f)" % max_kick, max_kick > 0.03)
	check("camera settled (offset %.3f)" % (absf(rig.camera.h_offset) + absf(rig.camera.v_offset)), absf(rig.camera.h_offset) + absf(rig.camera.v_offset) < 0.005)
	check("particles burst (%d emitters)" % max_particles, max_particles == 2)
	var left := 0
	for c: Node in feedback.get_children():
		if c is CPUParticles3D:
			left += 1
	check("particles cleaned up (%d left)" % left, left == 0)
	check("package squashed", squash_seen)
	complete()
	return false


