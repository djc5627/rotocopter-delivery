class_name ItemPicture
extends RefCounted
## Flat pictures of item models, for 2D UI (the CustomerIcons bubbles).
##
## texture_for() renders a model scene once into a small transparent texture:
## a SubViewport with its own 3D world, an orthographic camera looking down
## at it from the front at pitch_degrees (a three-quarter view, like the
## board's), a sun and some ambient light, framed to the model's bounds with
## a little margin. Textures are cached by the model's resource path, so each
## model renders once and every caller shares the same texture.
## package_texture() is the same for a plain package box (what a customer who
## takes any package wants).
##
## The texture is the SubViewport's own (a ViewportTexture), returned at once;
## the viewport renders a single frame (UPDATE_ONCE) and stays alive, parked
## under a holder node on the SceneTree root so it outlives any level. Running
## headless nothing is drawn: the picture is just blank.

## Width and height of each picture, in pixels.
static var size := 128
## How far the camera looks down at the model, in degrees from level.
static var pitch_degrees := 30.0
## Room left round the model, as a share of its size on screen.
static var margin := 0.12
## Colour and strength of the ambient light, so the shaded sides aren't dark.
static var ambient_color := Color(1.0, 1.0, 1.0)
static var ambient_energy := 0.6

## The package box's look (as in package.tscn).
const PAPER_COLOR := Color(0.85, 0.68, 0.45)
const STRING_COLOR := Color(0.72, 0.25, 0.25)
const PACKAGE_KEY := "<package>"

## Textures by model resource path (PACKAGE_KEY for the package box).
static var _cache := {}
## Where the SubViewports live: a Node under the SceneTree root.
static var _holder: Node


## The picture of [param model] (shared, rendered once). A null model gives
## package_texture().
static func texture_for(model: PackedScene) -> Texture2D:
	if model == null:
		return package_texture()
	var key := model.resource_path if not model.resource_path.is_empty() else str(model.get_instance_id())
	if not _cache.has(key):
		_cache[key] = _render(model.instantiate() as Node3D)
	return _cache[key]


## The picture of a plain package box (paper with red strings).
static func package_texture() -> Texture2D:
	if not _cache.has(PACKAGE_KEY):
		_cache[PACKAGE_KEY] = _render(_package_box())
	return _cache[PACKAGE_KEY]


## A greybox package: the paper box with its two strings, sitting on its
## origin like the item models.
static func _package_box() -> Node3D:
	var box := Node3D.new()
	box.name = "Package"
	var parts := [
		[Vector3(0.6, 0.42, 0.48), PAPER_COLOR],
		[Vector3(0.63, 0.45, 0.075), STRING_COLOR],
		[Vector3(0.075, 0.45, 0.51), STRING_COLOR],
	]
	for part: Array in parts:
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		var material := StandardMaterial3D.new()
		material.albedo_color = part[1]
		material.roughness = 1.0
		mesh.material = material
		var instance := MeshInstance3D.new()
		instance.mesh = mesh
		instance.position = Vector3.UP * 0.225
		box.add_child(instance)
	return box


## Sets up a SubViewport showing [param subject] and returns its texture.
## The viewport joins the tree at the end of the frame (deferred, as callers
## may be inside a _ready) and renders once.
static func _render(subject: Node3D) -> Texture2D:
	var viewport := SubViewport.new()
	viewport.name = "ItemPicture"
	viewport.size = Vector2i(size, size)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	viewport.add_child(subject)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.basis = Basis.from_euler(Vector3(-deg_to_rad(pitch_degrees), 0.0, 0.0))
	_frame(camera, subject)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = ambient_color
	environment.ambient_light_energy = ambient_energy
	camera.environment = environment
	camera.current = true
	viewport.add_child(camera)

	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = false
	sun.basis = Basis.from_euler(Vector3(deg_to_rad(-55.0), deg_to_rad(-35.0), 0.0))
	viewport.add_child(sun)

	_holder_node().add_child.call_deferred(viewport)
	return viewport.get_texture()


## Points the orthographic [param camera] (its basis already set) at
## [param subject]'s bounds, sized to fit them with margin.
static func _frame(camera: Camera3D, subject: Node3D) -> void:
	var bounds := _bounds(subject, Transform3D.IDENTITY)
	if bounds.size == Vector3.ZERO:
		bounds = AABB(Vector3(-0.25, 0.0, -0.25), Vector3(0.5, 0.5, 0.5))
	var to_view := camera.basis.inverse()
	var low := Vector3.INF
	var high := -Vector3.INF
	for i in 8:
		var corner := to_view * bounds.get_endpoint(i)
		low = low.min(corner)
		high = high.max(corner)
	var middle := (low + high) * 0.5
	var extent := maxf(high.x - low.x, high.y - low.y)
	camera.size = maxf(extent, 0.01) * (1.0 + margin * 2.0)
	# In front of the nearest corner, looking straight at the middle.
	camera.position = camera.basis * Vector3(middle.x, middle.y, high.z + 1.0)
	camera.near = 0.05
	camera.far = (high.z - low.z) + 2.0


## The bounds of every visual under [param node] (in [param parent_xform]'s
## space), walking the transforms by hand so it works outside the tree. A ToyPart
## has no mesh there until it's asked for one.
static func _bounds(node: Node, parent_xform: Transform3D) -> AABB:
	var xform := parent_xform
	if node is Node3D:
		xform = parent_xform * (node as Node3D).transform
	var total := AABB()
	var has := false
	if node is ToyPart:
		(node as ToyPart).ensure_built()
	if node is VisualInstance3D:
		total = xform * (node as VisualInstance3D).get_aabb()
		has = true
	for child in node.get_children():
		var child_bounds := _bounds(child, xform)
		if child_bounds.size == Vector3.ZERO:
			continue
		total = total.merge(child_bounds) if has else child_bounds
		has = true
	return total


static func _holder_node() -> Node:
	if is_instance_valid(_holder):
		return _holder
	_holder = Node.new()
	_holder.name = "ItemPictures"
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child.call_deferred(_holder)
	return _holder
