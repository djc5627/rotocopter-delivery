class_name SideJobs
extends Node
## Today's side jobs: hidden things to do, each worth a star. Run gives them once as the
## day is set up (set_jobs(), from RunState.todays_jobs()), and pays for those won.
##
## Whatever does a job says so with win(), or, knowing nothing of this node, with
## [codeblock]get_tree().call_group(SideJob.GROUP, &"win", SideJob.BIG_FISH, global_position)[/codeblock]
## It counts once, only if it's one of today's, and only while the day runs. A gold star
## pops up there (star_won).
##
## A place that looks different on its own day (a pond, a tree) joins the group SideJob.PLACES and
## has [code]set_todays_jobs(jobs: Array[StringName])[/code]. It's called on every board, before the
## countdown, with whatever today's jobs are, so it can also turn itself off. One added
## later has to ask jobs() itself.
##
## Two jobs are seen to here:
## - GUARD: the pest spawner's guard is beaten, not merely gone as the day ends. (The
##   spawner sends the small ones off itself.)
## - RAIDER: he's knocked over, by a whack or a throw, whatever he's holding. Until that's
##   won, every raider of the day has a gold sack. It turns ordinary as the star pops up.

## A job was won at [param position], and its star has just popped up.
signal star_won(id: StringName, position: Vector3)

## Jobs are only won while it runs. With none, at any time.
@export var day: Day
## Its guard is the GUARD job's.
@export var pest_spawner: PestSpawner
## Its raiders are the RAIDER job's.
@export var thief_spawner: ThiefSpawner

@export_group("The star that pops up")
## Its width, in m, and its outline's thickness, as a share of that.
@export_range(0.1, 5.0, 0.05) var star_width := 1.8
@export_range(0.0, 0.3, 0.01) var star_outline := 0.1
## How high over where it was won it starts, and how much further it rises, in m.
@export_range(0.0, 5.0, 0.1) var star_height := 2.2
@export_range(0.0, 5.0, 0.1) var star_rise := 0.9
## Seconds it's up for.
@export_range(0.5, 5.0, 0.1) var star_time := 1.8
@export_group("")

## How close to the screen's edges a star may be, as a share of its size: at the sides and
## the bottom, and at the top, under the HUD.
const SCREEN_EDGE := 0.08
const SCREEN_TOP := 0.2

## Each job's model, for its picture. The guard's is his place's.
const PICTURES: Dictionary[StringName, String] = {
	SideJob.GUARD: "res://data/cards/models/big_beetle.tscn",
	SideJob.BIG_FISH: "res://world/props/fishing_spot/big_fish.tscn",
	SideJob.OLD_TREE: "res://systems/side_jobs/models/old_tree.tscn",
	SideJob.RAIDER: "res://systems/side_jobs/models/gold_raider.tscn",
}
const MOTH_PICTURE := "res://data/cards/models/big_moth.tscn"

var _jobs: Array[StringName] = []
var _won: Array[StringName] = []


## The board's, or null.
static func find(tree: SceneTree) -> SideJobs:
	return tree.get_first_node_in_group(SideJob.GROUP) as SideJobs


func _enter_tree() -> void:
	# Before any _ready, so Run's finds it.
	add_to_group(SideJob.GROUP)


func _ready() -> void:
	if pest_spawner:
		pest_spawner.pest_came.connect(_on_pest_came)
	if thief_spawner:
		thief_spawner.thief_came.connect(_on_thief_came)


## Sets today's jobs, none of them won, and tells the places.
func set_jobs(jobs_today: Array[StringName]) -> void:
	_jobs = jobs_today.duplicate()
	_won.clear()
	get_tree().call_group(SideJob.PLACES, &"set_todays_jobs", jobs())


## Today's jobs. Empty with no run.
func jobs() -> Array[StringName]:
	return _jobs.duplicate()


func has_job(id: StringName) -> bool:
	return id in _jobs


## The model on the sticker of the job [param id] (ItemPicture).
static func picture(id: StringName) -> PackedScene:
	if id == SideJob.GUARD and RunState.place_on(RunState.day_index) == &"firefly_glade":
		return load(MOTH_PICTURE) as PackedScene
	return load(PICTURES[id]) as PackedScene


## The jobs won today, in the order they were.
func won() -> Array[StringName]:
	return _won.duplicate()


func is_won(id: StringName) -> bool:
	return id in _won


## The job [param id] was done at [param position] (world): its star pops up. False, and
## nothing happens, if it isn't one of today's, was won already or the day isn't running.
func win(id: StringName, position: Vector3) -> bool:
	if not has_job(id) or is_won(id) or (day and day.state != Day.State.RUNNING):
		return false
	_won.append(id)
	Sfx.play(&"delivery_paid")
	_pop_star(position)
	star_won.emit(id, position)
	return true


func _on_pest_came(pest: Pest) -> void:
	if pest == pest_spawner.guard():
		pest.knocked_down.connect(func(at: Vector3, _by_throw: bool) -> void: win(SideJob.GUARD, at))


func _on_thief_came(thief: Thief) -> void:
	if not has_job(SideJob.RAIDER) or is_won(SideJob.RAIDER):
		return
	thief.show_gold_sack()
	thief.knocked_down.connect(func(at: Vector3, _by_throw: bool) -> void:
		if win(SideJob.RAIDER, at):
			thief.show_gold_sack(false))


## A gold star over [param position], or as near as the screen has room for it: it pops
## out, rises with a wobble, and shrinks away. Like the HUD's (StarRow), and drawn over
## everything, so no tree hides it.
func _pop_star(position: Vector3) -> void:
	var star := Node3D.new()
	star.name = "Star"
	star.add_child(_star_layer(true, FloatingText.OUTLINE_COLOR, 20))
	star.add_child(_star_layer(false, CopterBook.GOLD, 21))
	add_child(star)
	var at := position + Vector3.UP * star_height
	var facing := Basis.IDENTITY
	var camera := get_viewport().get_camera_3d()
	if camera:
		at = _on_screen(camera, at)
		facing = camera.global_basis
	var show := func(t: float) -> void:
		# Past its size and back, then away at the end.
		var size := minf(t / 0.12, 1.0) * (1.0 + 0.5 * sin(PI * clampf((t - 0.06) / 0.2, 0.0, 1.0)))
		size *= 1.0 - smoothstep(0.85, 1.0, t)
		var turn := Basis(Vector3.BACK, sin(t * TAU * 1.5) * 0.25 * (1.0 - t))
		star.global_transform = Transform3D(facing * turn * Basis.from_scale(Vector3.ONE * maxf(size, 0.01)),
				at + Vector3.UP * star_rise * ease(t, 0.4))
	show.call(0.0)
	var tween := star.create_tween()
	tween.tween_method(show, 0.0, 1.0, star_time)
	tween.tween_callback(star.queue_free)


## The star's outline or its inside, flat and facing +Z.
func _star_layer(with_outline: bool, color: Color, priority: int) -> MeshInstance3D:
	# Made 100 wide, as its corners are only round at a size in pixels.
	var corners := StarRow.star_shape(100.0, star_outline, with_outline)
	var vertices := PackedVector3Array()
	for corner in corners:
		vertices.append(Vector3(corner.x, -corner.y, 0.0) * star_width / 100.0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(corners)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	material.disable_fog = true
	material.albedo_color = color
	material.render_priority = priority
	var layer := MeshInstance3D.new()
	layer.mesh = mesh
	layer.material_override = material
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return layer


## [param at] moved inside the edges of [param camera]'s screen.
func _on_screen(camera: Camera3D, at: Vector3) -> Vector3:
	var depth := -(camera.global_transform.affine_inverse() * at).z
	if depth <= camera.near:
		return at
	var screen := get_viewport().get_visible_rect().size
	var spot := camera.unproject_position(at).clamp(screen * Vector2(SCREEN_EDGE, SCREEN_TOP),
			screen * (1.0 - SCREEN_EDGE))
	return camera.project_position(spot, depth)
