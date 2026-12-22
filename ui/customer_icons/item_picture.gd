class_name ItemPicture
extends RefCounted
## Pictures of item models as stickers: the item on a die-cut cream edge. The
## same sticker is used everywhere an item is shown flat (bubbles, tickets).
##
## sticker_for() draws a model scene once: a SubViewport with its own 3D world,
## an orthographic camera looking down at it from the front at pitch_degrees (a
## three-quarter view, like the board's), a sun and some ambient light, framed
## so the item fills the sticker. A second SubViewport round that one adds the
## edge (sticker.gdshader). Then it's copied into an ImageTexture with mipmaps,
## so it reads small and works on 3D surfaces too, and the viewports are freed.
##
## The texture is returned at once, always the same one for a model, and is
## empty until its picture has been drawn, two frames later. preload_stickers()
## when a board loads has them ready before they're needed. Running headless
## nothing is drawn: they stay empty.

## Width and height of each sticker, in pixels.
static var size := 256
## How far the camera looks down at the model, in degrees from level.
static var pitch_degrees := 30.0
## How far the model is turned for its picture, in degrees, so a long one shows
## an end too.
static var turn_degrees := -25.0
## The die-cut edge's colour, and its width as a share of the sticker's.
static var edge_color := Color(0.99, 0.96, 0.88)
static var edge_width := 0.06
## Colour and strength of the ambient light, so the shaded sides aren't dark.
static var ambient_color := Color(1.0, 1.0, 1.0)
static var ambient_energy := 0.6

const STICKER_SHADER := preload("res://ui/customer_icons/sticker.gdshader")
## The package box's look (as in package.tscn).
const PAPER_COLOR := Color(0.85, 0.68, 0.45)
const STRING_COLOR := Color(0.72, 0.25, 0.25)
const PACKAGE_KEY := "<package>"

## Stickers by model resource path (PACKAGE_KEY for the package box).
static var _cache: Dictionary[String, ImageTexture] = {}
## Where the SubViewports live while they draw: a Node under the SceneTree root,
## so changing level doesn't matter.
static var _holder: Node


## The sticker of [param model] (shared, drawn once). A null model gives the
## plain package's.
static func sticker_for(model: PackedScene) -> Texture2D:
	var key := PACKAGE_KEY
	if model:
		key = model.resource_path if not model.resource_path.is_empty() else str(model.get_instance_id())
	if not _cache.has(key):
		var blank := Image.create_empty(size, size, true, Image.FORMAT_RGBA8)
		blank.fill(Color(edge_color, 0.0))
		_cache[key] = ImageTexture.create_from_image(blank)
		if DisplayServer.get_name() != "headless":
			_draw_into(_cache[key], model.instantiate() as Node3D if model else _package_box())
	return _cache[key]


## Draws the stickers of [param items] and the plain package's now, so none has
## to be drawn when it's first shown.
static func preload_stickers(items: Array[DeliveryItem]) -> void:
	sticker_for(null)
	for item in items:
		if item:
			sticker_for(item.model)


## The same as sticker_for(), for the open box's stamps until they move to it.
static func texture_for(model: PackedScene) -> Texture2D:
	return sticker_for(model)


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


## Draws [param subject]'s sticker and copies it into [param texture] once it's
## done. Everything it waits on is under _holder, so no level's nodes are touched.
static func _draw_into(texture: ImageTexture, subject: Node3D) -> void:
	var viewport := _sticker_viewport(_picture_viewport(subject))
	# Deferred, as callers may be inside a _ready.
	_holder_node().add_child.call_deferred(viewport)
	await viewport.ready
	# The second frame, when the edge has certainly seen a drawn picture.
	for i in 2:
		await RenderingServer.frame_post_draw
	if not is_instance_valid(viewport):
		return
	var image := viewport.get_texture().get_image()
	viewport.queue_free()
	if image == null or image.is_empty():
		return
	image.convert(Image.FORMAT_RGBA8)
	image.generate_mipmaps()
	texture.update(image)


## A SubViewport drawing [param picture]'s texture with the sticker edge round it.
static func _sticker_viewport(picture: SubViewport) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.name = "Sticker"
	viewport.size = Vector2i(size, size)
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.add_child(picture)
	var material := ShaderMaterial.new()
	material.shader = STICKER_SHADER
	material.set_shader_parameter(&"edge_color", edge_color)
	material.set_shader_parameter(&"edge_width", edge_width)
	var sheet := Sprite2D.new()
	sheet.centered = false
	sheet.texture = picture.get_texture()
	sheet.material = material
	viewport.add_child(sheet)
	return viewport


## A SubViewport showing [param subject] on nothing, with room for the edge.
static func _picture_viewport(subject: Node3D) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.name = "Picture"
	viewport.size = Vector2i(size, size)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var stand := Node3D.new()
	stand.rotation_degrees.y = turn_degrees
	stand.add_child(subject)
	viewport.add_child(stand)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.basis = Basis.from_euler(Vector3(-deg_to_rad(pitch_degrees), 0.0, 0.0))
	_frame(camera, stand)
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
	return viewport


## Points the orthographic [param camera] (its basis already set) at
## [param subject], sized so it fills the picture up to the sticker's edge.
static func _frame(camera: Camera3D, subject: Node3D) -> void:
	var seen := _seen_bounds(subject, Transform3D(camera.basis.inverse(), Vector3.ZERO))
	if seen.size == Vector3.ZERO:
		seen = AABB(Vector3.ONE * -0.25, Vector3.ONE * 0.5)
	# The edge, and a pixel for its soft outline.
	var room := 1.0 - 2.0 * (edge_width + 1.0 / size)
	camera.size = maxf(maxf(seen.size.x, seen.size.y), 0.01) / room
	# In front of the nearest point, looking straight at the middle.
	var middle := seen.get_center()
	camera.position = camera.basis * Vector3(middle.x, middle.y, seen.end.z + 1.0)
	camera.near = 0.05
	camera.far = seen.size.z + 2.0


## The bounds of every mesh under [param node] as seen in [param parent_xform]'s
## space, from the meshes' own points: turned bounding boxes would leave a gap
## round anything that isn't a box.
static func _seen_bounds(node: Node, parent_xform: Transform3D) -> AABB:
	var xform := parent_xform
	if node is Node3D:
		xform = parent_xform * (node as Node3D).transform
	if node is ToyPart:
		(node as ToyPart).ensure_built()
	var total := AABB()
	var shape := node as MeshInstance3D
	if shape and shape.mesh:
		for surface in shape.mesh.get_surface_count():
			var points: PackedVector3Array = shape.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			if points.is_empty():
				continue
			points = xform * points
			var bounds := AABB(points[0], Vector3.ZERO)
			for point in points:
				bounds = bounds.expand(point)
			total = total.merge(bounds) if total.size != Vector3.ZERO else bounds
	for child in node.get_children():
		var bounds := _seen_bounds(child, xform)
		if bounds.size != Vector3.ZERO:
			total = total.merge(bounds) if total.size != Vector3.ZERO else bounds
	return total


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
