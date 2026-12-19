extends GameTest
## A hit sends the folk flying along the throw, and it is back on its feet
## quickly.

const CHARACTER := "res://entities/characters/character.tscn"

var frame := 0
var world: Node3D
var folks: Array[Character] = []
var throw_dir := {}
var hit_frame := {}
var start_pos := {}
var land_pos := {}
var up_frame := {}


func run() -> void:
	world = make_world()
	# Two standing bystanders, thrown at from opposite sides.
	for spec: Array in [["Folk2", Vector3(-5, 0, 0), 0.0], ["Folk5", Vector3(5, 0, 0), PI]]:
		var folk: Character = (load(CHARACTER) as PackedScene).instantiate()
		folk.name = spec[0]
		folk.routine = Character.Routine.STAND
		folk.position = spec[1]
		folk.rotation.y = spec[2]
		world.add_child(folk)
		folks.append(folk)
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	if frame == 5:
		for folk: Character in folks:
			var n := String(folk.name)
			start_pos[n] = folk.global_position
			# Throw at them from in front.
			var target := folk.global_position + Vector3.UP
			var origin := target - folk.global_basis.z * 6.0
			throw_dir[n] = flat(target - origin).normalized()
			launch_package_at(target, origin, 45.0, world)
		return false
	for folk: Character in folks:
		var n := String(folk.name)
		if folk.state == Character.State.DOWN and not hit_frame.has(n):
			hit_frame[n] = frame
		if folk.state == Character.State.GETTING_UP and not land_pos.has(n):
			land_pos[n] = folk.global_position
		if folk.state == Character.State.ANGRY and not up_frame.has(n):
			up_frame[n] = frame
	if up_frame.size() < folks.size() and frame < 600:
		return false
	for folk: Character in folks:
		var n := String(folk.name)
		if not land_pos.has(n):
			check("%s got up" % n, false)
			continue
		var moved: Vector3 = land_pos[n] - start_pos[n]
		var along: float = moved.dot(throw_dir[n])
		var side := absf(moved.dot((throw_dir[n] as Vector3).cross(Vector3.UP)))
		var secs: float = (up_frame[n] - hit_frame[n]) / 60.0
		check("%s flew %.1f m along the throw, %.1f m sideways" % [n, along, side], along > side and along > 1.5)
		check("%s up and shouting %.2f s after the hit" % [n, secs], secs < 2.2)
	complete()
	return false
