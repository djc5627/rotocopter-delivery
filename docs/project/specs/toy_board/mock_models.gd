## Reference for docs/project/specs/toy_board.md: shapes, sizes and colours of the
## approved mock. Not code to copy as it stands; see the spec's traps.
extends RefCounted
const WOOD := Color(0.72, 0.52, 0.34)
const WOOD_LIGHT := Color(0.86, 0.68, 0.46)
const WOOD_DARK := Color(0.47, 0.32, 0.21)
const CREAM := Color(0.96, 0.91, 0.8)
const BARK := Color(0.44, 0.3, 0.2)
const CARD := Color(0.93, 0.78, 0.55)
const INK := Color(0.2, 0.12, 0.08)
const TEAL := Color(0.24, 0.58, 0.58)

static func part(to: Node3D, mesh: Mesh, color: Color, bottom: float, top: float, at := Vector3.ZERO, turn := Vector3.ZERO, size := Vector3.ONE, shade := 0.3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = ToyMaterial.make(color, bottom, top, shade, false)
	m.position = at
	m.rotation_degrees = turn
	m.scale = size
	to.add_child(m)
	return m

static func box(to: Node3D, s: Vector3, color: Color, at: Vector3, turn := Vector3.ZERO, r := 0.03, shade := 0.2) -> MeshInstance3D:
	return part(to, ToyMesh.rounded_box(s, r, 4), color, -s.y * 0.5, s.y * 0.5, at, turn, Vector3.ONE, shade)

static func turned(to: Node3D, pts: Array, color: Color, at := Vector3.ZERO, turn := Vector3.ZERO, size := Vector3.ONE, shade := 0.3, seg := 24, lump := 0.0, lobes := 5) -> MeshInstance3D:
	var p := PackedVector2Array(pts)
	var lo := INF
	var hi := -INF
	for q in p:
		lo = minf(lo, q.y); hi = maxf(hi, q.y)
	return part(to, ToyMesh.lathe(p, seg, lump, lobes), color, lo, hi, at, turn, size, shade)

static func ball(to: Node3D, r: float, color: Color, at: Vector3, size := Vector3.ONE, shade := 0.25) -> MeshInstance3D:
	var pts := []
	for i in 13:
		var a := -PI / 2 + PI * i / 12.0
		pts.append(Vector2(maxf(cos(a) * r, 0.0) if i > 0 and i < 12 else 0.0, sin(a) * r))
	return turned(to, pts, color, at, Vector3.ZERO, size, shade, 24)

static func ring(to: Node3D, r: float, thick: float, color: Color, at: Vector3, size := Vector3.ONE) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = r - thick; t.outer_radius = r + thick
	t.rings = 32; t.ring_segments = 10
	return part(to, t, color, -thick, thick, at, Vector3.ZERO, size, 0.15)

static func shelf() -> Node3D:
	var n := Node3D.new()
	for x in [-1.12, 1.1]:
		turned(n, [Vector2(0.3, 0), Vector2(0.27, 0.08), Vector2(0.225, 0.3), Vector2(0.24, 0.67)], WOOD_DARK, Vector3(x, 0, 0.02), Vector3(0, x * 60, 0), Vector3(1.15, 1, 1), 0.35, 28, 0.05, 7)
	var rows := [[-0.235, 3.2, 0.03, 0.7, BARK], [0.0, 3.36, -0.05, -0.5, BARK.lightened(0.07)], [0.235, 3.26, 0.04, 0.4, BARK.darkened(0.06)]]
	for r in rows:
		box(n, Vector3(r[1], 0.15, 0.225), r[4], Vector3(r[2], 0.722 + absf(r[2]) * 0.1, r[0]), Vector3(0, r[3], 0), 0.035, 0.25)
		for x in [-1.5, -0.5, 0.52, 1.48]:
			ball(n, 0.035, Color(0.62, 0.62, 0.64), Vector3(x + r[2], 0.803, r[0] + 0.03), Vector3(1, 0.5, 1), 0.1)
	for i in 3: # worn where boxes have stood
		for r in rows:
			box(n, Vector3(0.62 - absf(r[0]) * 0.5, 0.012, 0.17), BARK.lightened(0.16), Vector3((i - 1) * 1.05 + r[2] * 0.6, 0.799, r[0]), Vector3(0, r[3], 0), 0.005, 0.0)
	return n

static func table() -> Node3D:
	var n := Node3D.new()
	var s := Vector3(1.32, 1, 0.98)
	turned(n, [Vector2(0.56, 0), Vector2(0.52, 0.08), Vector2(0.475, 0.25), Vector2(0.465, 0.6), Vector2(0.49, 0.74), Vector2(0.485, 0.785), Vector2(0.45, 0.79)], WOOD_DARK, Vector3.ZERO, Vector3.ZERO, s, 0.35, 40, 0.035, 9)
	for i in 6:
		var r: float = [0.45, 0.375, 0.35, 0.245, 0.222, 0.1][i]
		var c: Color = [WOOD_LIGHT, WOOD, WOOD_LIGHT, WOOD, WOOD_LIGHT, WOOD][i]
		turned(n, [Vector2(r, 0.0), Vector2(r, 0.012)], c, Vector3(0, 0.785 + i * 0.002, 0), Vector3.ZERO, s, 0.0, 40, 0.02, 9)
	# hammer
	var h := Node3D.new(); n.add_child(h)
	h.position = Vector3(0.42, 0.85, 0.08); h.rotation_degrees = Vector3(0, 24, 0)
	box(h, Vector3(0.07, 0.06, 0.5), Color(0.9, 0.75, 0.5), Vector3(0, 0, 0.1), Vector3.ZERO, 0.028)
	box(h, Vector3(0.3, 0.13, 0.13), Color(0.4, 0.44, 0.5), Vector3(0, 0.02, -0.17), Vector3.ZERO, 0.035)
	# saw
	var w := Node3D.new(); n.add_child(w)
	w.position = Vector3(-0.42, 0.83, 0.02); w.rotation_degrees = Vector3(0, -14, 0)
	box(w, Vector3(0.15, 0.025, 0.42), Color(0.8, 0.84, 0.88), Vector3(0, 0, -0.1), Vector3.ZERO, 0.01, 0.05)
	box(w, Vector3(0.19, 0.07, 0.17), BARK, Vector3(0, 0.01, 0.18), Vector3.ZERO, 0.03)
	return n

static func bin(shape: String, color: Color) -> Node3D:
	var n := Node3D.new()
	match shape:
		"crate":
			for side in [-1, 1]:
				for row in 3:
					box(n, Vector3(0.86, 0.16, 0.07), WOOD, Vector3(0, 0.1 + row * 0.185, side * 0.33), Vector3.ZERO, 0.025)
					box(n, Vector3(0.07, 0.16, 0.66), WOOD, Vector3(side * 0.41, 0.1 + row * 0.185, 0), Vector3.ZERO, 0.025)
				for x in [-1, 1]:
					box(n, Vector3(0.13, 0.62, 0.13), WOOD_DARK, Vector3(x * 0.4, 0.31, side * 0.32), Vector3.ZERO, 0.03)
				box(n, Vector3(0.94, 0.07, 0.12), color, Vector3(0, 0.61, side * 0.34), Vector3.ZERO, 0.03, 0.1)
				box(n, Vector3(0.12, 0.07, 0.72), color, Vector3(side * 0.42, 0.61, 0), Vector3.ZERO, 0.03, 0.1)
			box(n, Vector3(0.78, 0.08, 0.6), WOOD_DARK, Vector3(0, 0.2, 0), Vector3.ZERO, 0.03)
		"basket":
			turned(n, [Vector2(0.3, 0), Vector2(0.38, 0.12), Vector2(0.43, 0.32), Vector2(0.42, 0.56), Vector2(0.37, 0.56), Vector2(0.35, 0.24), Vector2(0, 0.22)], Color(0.74, 0.55, 0.32), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 0.45, 32, 0.03, 16)
			for i in 3:
				ring(n, [0.385, 0.425, 0.435][i], 0.025, WOOD, Vector3(0, [0.13, 0.27, 0.41][i], 0))
			ring(n, 0.4, 0.05, color, Vector3(0, 0.57, 0))
		"barrel":
			turned(n, [Vector2(0.38, 0), Vector2(0.43, 0.2), Vector2(0.45, 0.56), Vector2(0.38, 0.57), Vector2(0.36, 0.24), Vector2(0, 0.22)], WOOD, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 0.45, 32, 0.012, 14)
			for y in [0.15, 0.4]:
				ring(n, 0.425 + (y - 0.15) * 0.08, 0.025, Color(0.42, 0.46, 0.52), Vector3(0, y, 0))
			ring(n, 0.415, 0.05, color, Vector3(0, 0.58, 0))
		"rack":
			for z in [-0.24, 0.24]:
				box(n, Vector3(0.98, 0.1, 0.12), WOOD_DARK, Vector3(0, 0.06, z), Vector3.ZERO, 0.03)
				for x in [-1, 1]:
					box(n, Vector3(0.1, 0.6, 0.12), WOOD_DARK, Vector3(x * 0.46, 0.3, z), Vector3.ZERO, 0.03)
					box(n, Vector3(0.13, 0.08, 0.15), color, Vector3(x * 0.46, 0.6, z), Vector3.ZERO, 0.03, 0.1)
	return n

# What's in a holder: any item's own model, sized to fit.
static func fill(n: Node3D, model: PackedScene, stock: int, shape: String) -> void:
	var spots := [Vector3(0.0, 0.24, 0.14), Vector3(-0.2, 0.24, -0.06), Vector3(0.2, 0.24, -0.06), Vector3(-0.21, 0.27, 0.17), Vector3(0.21, 0.27, 0.17), Vector3(0.0, 0.4, -0.08), Vector3(-0.13, 0.42, 0.1), Vector3(0.15, 0.42, 0.08)]
	if shape == "rack":
		spots = [Vector3(-0.27, 0.12, 0), Vector3(0.0, 0.12, 0), Vector3(0.27, 0.12, 0), Vector3(-0.135, 0.34, 0), Vector3(0.135, 0.34, 0), Vector3(0, 0.56, 0)]
	for i in mini(stock, spots.size()):
		var m: Node3D = model.instantiate()
		var b: AABB = ItemPicture._bounds(m, Transform3D.IDENTITY)
		if shape == "rack":
			m.scale = Vector3.ONE * (0.26 / b.size.y); m.rotation.y = PI / 2
		else:
			m.scale = Vector3.ONE * (0.34 / maxf(b.size.x, b.size.z))
			m.rotation_degrees = Vector3((i % 3 - 1) * 9, i * 50, ((i + 1) % 3 - 1) * 10)
		m.position = spots[i] + (Vector3.ZERO if shape == "rack" else Vector3(0, 0.12, 0))
		n.add_child(m)

static var stickers := {}

# The item's own picture, cut out with a thick cream edge.
static func sticker(model: PackedScene) -> Texture2D:
	if stickers.has(model): return stickers[model]
	var src: Image = ItemPicture.texture_for(model).get_image()
	src.convert(Image.FORMAT_RGBA8)
	src = src.get_region(src.get_used_rect())
	var pad := 15
	var big := maxi(src.get_width(), src.get_height())
	src.resize(int(src.get_width() * 220.0 / big), int(src.get_height() * 220.0 / big), Image.INTERPOLATE_LANCZOS)
	var side := 220 + pad * 2
	var off := Vector2i((side - src.get_width()) / 2, (side - src.get_height()) / 2)
	var edge := Image.create(side, side, false, Image.FORMAT_RGBA8)
	edge.fill(Color(CREAM, 0.0))
	for y in src.get_height():
		for x in src.get_width():
			if src.get_pixel(x, y).a < 0.5: continue
			var rim := x == 0 or y == 0 or x == src.get_width() - 1 or y == src.get_height() - 1
			if not rim: rim = src.get_pixel(x - 1, y).a < 0.5 or src.get_pixel(x + 1, y).a < 0.5 or src.get_pixel(x, y - 1).a < 0.5 or src.get_pixel(x, y + 1).a < 0.5
			if not rim: continue
			for j in range(-pad + 1, pad):
				for i in range(-pad + 1, pad):
					var r := sqrt(i * i + j * j)
					if r < pad - 1:
						var at := off + Vector2i(x + i, y + j)
						edge.set_pixel(at.x, at.y, Color(0.99, 0.96, 0.88, maxf(edge.get_pixel(at.x, at.y).a, clampf(pad - 1 - r, 0.0, 1.0))))
	edge.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), off)
	edge.generate_mipmaps()
	stickers[model] = ImageTexture.create_from_image(edge)
	return stickers[model]

# The same, on a disc of the item's colour, for the speech bubbles.
static func badge(item) -> Texture2D:
	var im := Image.create(300, 300, false, Image.FORMAT_RGBA8)
	for y in 300:
		for x in 300:
			var a := clampf(149.0 - Vector2(x - 149.5, y - 149.5).length(), 0.0, 1.0)
			im.set_pixel(x, y, Color(item.color, a))
	var s: Image = sticker(item.model).get_image(); s.clear_mipmaps(); s.resize(236, 236, Image.INTERPOLATE_LANCZOS)
	im.blend_rect(s, Rect2i(0, 0, 236, 236), Vector2i(32, 32))
	return ImageTexture.create_from_image(im)

static func picture(to: Node3D, model: PackedScene, wide: float) -> MeshInstance3D:
	var q := MeshInstance3D.new()
	var mesh := QuadMesh.new(); mesh.size = Vector2.ONE * wide
	q.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = sticker(model)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material_override = mat
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(q)
	return q

static func sign_post(model: PackedScene, stock: int, crooked: float, icon := true) -> Node3D:
	var n := Node3D.new()
	box(n, Vector3(0.1, 0.9, 0.1), WOOD_DARK, Vector3(0, 0.45, -0.5), Vector3.ZERO, 0.03)
	var b := Node3D.new(); n.add_child(b)
	b.position = Vector3(0, 0.92, -0.5); b.rotation_degrees = Vector3(-52, 0, crooked)
	var w := 1.08 if icon else 0.72
	box(b, Vector3(w, 0.25, 0.07), BARK, Vector3(0.01, 0.12, 0), Vector3(0, 0, 0.8), 0.03, 0.1)
	box(b, Vector3(w - 0.04, 0.25, 0.07), BARK.darkened(0.08), Vector3(-0.015, -0.125, 0), Vector3(0, 0, -0.8), 0.03, 0.1)
	if icon: # a cut-out, bigger than the board it's nailed to
		picture(b, model, 0.7).position = Vector3(-0.27, 0.03, 0.06)
	var l := Label3D.new()
	l.text = str(stock); l.font_size = 128; l.pixel_size = 0.0039; l.outline_size = 14
	l.modulate = CREAM if stock > 0 else Color(CREAM, 0.4)
	l.outline_modulate = Color(CREAM, 0.0) if stock == 0 else CREAM
	l.position = Vector3(0.3 if icon else 0.0, 0.0, 0.05); l.shaded = false
	b.add_child(l)
	return n

static func item_model(id: String, color: Color) -> PackedScene:
	var n := Node3D.new(); n.name = "Item"
	match id:
		"lamp":
			turned(n, [Vector2(0.13, 0), Vector2(0.13, 0.04), Vector2(0.05, 0.08), Vector2(0.032, 0.12), Vector2(0.03, 0.36)], BARK)
			turned(n, [Vector2(0.02, 0.25), Vector2(0.2, 0.24), Vector2(0.205, 0.27), Vector2(0.1, 0.48), Vector2(0, 0.49)], color, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 0.2)
			ball(n, 0.035, BARK, Vector3(0, 0.5, 0))
		"spore_jar":
			turned(n, [Vector2(0.14, 0), Vector2(0.17, 0.05), Vector2(0.17, 0.22), Vector2(0.11, 0.3), Vector2(0.11, 0.33)], color)
			turned(n, [Vector2(0.12, 0.31), Vector2(0.13, 0.33), Vector2(0.125, 0.4), Vector2(0, 0.41)], WOOD)
			turned(n, [Vector2(0.176, 0.09), Vector2(0.176, 0.19)], CREAM, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 0.0)
		"fishbowl":
			turned(n, [Vector2(0.14, 0), Vector2(0.22, 0.07), Vector2(0.25, 0.18), Vector2(0.22, 0.3), Vector2(0.17, 0.36), Vector2(0.15, 0.34), Vector2(0, 0.33)], color, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 0.2)
			ring(n, 0.17, 0.025, CREAM, Vector3(0, 0.36, 0))
			ball(n, 0.075, Color(0.95, 0.45, 0.15), Vector3(0, 0.17, 0.225), Vector3(1.3, 0.9, 0.5), 0.1)
			ball(n, 0.05, Color(0.95, 0.45, 0.15), Vector3(-0.115, 0.17, 0.2), Vector3(0.7, 1.2, 0.5), 0.1)
			ball(n, 0.022, INK, Vector3(0.05, 0.185, 0.26))
		_:
			turned(n, [Vector2(0.1, -0.24), Vector2(0.115, -0.22), Vector2(0.115, 0.22), Vector2(0.1, 0.24)], BARK.lightened(0.05), Vector3(0, 0.115, 0), Vector3(0, 0, 90), Vector3.ONE, 0.0, 16, 0.04, 5)
			for s in [-1, 1]:
				for r in [[0.095, WOOD_LIGHT, 0.0], [0.055, WOOD, 0.004]]:
					turned(n, [Vector2(r[0], 0), Vector2(r[0], 0.005)], r[1], Vector3(s * (0.24 + r[2]), 0.115, 0), Vector3(0, 0, -s * 90), Vector3.ONE, 0.0, 16)
	for c in n.get_children(): c.owner = n
	var p := PackedScene.new(); p.pack(n)
	return p

static func spore_rock(stock: int) -> Node3D:
	var n := Node3D.new()
	var rock := Color(0.55, 0.52, 0.62)
	var stone := [Vector2(0.5, 0), Vector2(0.56, 0.1), Vector2(0.5, 0.27), Vector2(0.34, 0.38), Vector2(0, 0.42)]
	turned(n, stone, rock, Vector3.ZERO, Vector3.ZERO, Vector3(1.22, 1, 1.05), 0.4, 28, 0.07, 5)
	turned(n, stone, rock.lightened(0.08), Vector3(0.52, 0, 0.22), Vector3(0, 40, 0), Vector3(0.55, 0.6, 0.5), 0.4, 20, 0.08, 4)
	turned(n, stone, rock.darkened(0.06), Vector3(-0.55, 0, -0.16), Vector3(0, 80, 0), Vector3(0.45, 0.75, 0.5), 0.4, 20, 0.08, 4)
	# moss draped over the top
	turned(n, [Vector2(0.44, 0.27), Vector2(0.45, 0.32), Vector2(0.32, 0.42), Vector2(0, 0.46)], Color(0.45, 0.62, 0.3), Vector3(0, 0, -0.02), Vector3(0, 30, 0), Vector3(1.15, 1, 1), 0.25, 32, 0.12, 6)
	var spots := [[Vector3(-0.24, 0.38, 0.14), 1.0], [Vector3(0.27, 0.4, 0.1), 0.85], [Vector3(0.04, 0.42, -0.2), 1.2]]
	for i in 3:
		var c := Node3D.new(); n.add_child(c)
		c.position = spots[i][0]; c.scale = Vector3.ONE * spots[i][1]
		if i >= stock: # picked: a cut stem is left
			turned(c, [Vector2(0.075, 0), Vector2(0.06, 0.06), Vector2(0.055, 0.07)], CREAM, Vector3.ZERO)
			continue
		turned(c, [Vector2(0.085, 0), Vector2(0.06, 0.08), Vector2(0.055, 0.2)], CREAM)
		var cap := turned(c, [Vector2(0.05, 0.15), Vector2(0.2, 0.14), Vector2(0.235, 0.18), Vector2(0.21, 0.27), Vector2(0.12, 0.345), Vector2(0, 0.365)], Color(0.45, 0.95, 0.3), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 0.2)
		cap.set_meta(&"glow", true)
		for k in 5:
			var a := TAU * k / 5.0 + i
			ball(c, 0.036, Color(0.93, 1, 0.75), Vector3(cos(a) * 0.15, 0.315, sin(a) * 0.15), Vector3(1, 0.5, 1), 0.0)
		ball(c, 0.045, Color(0.93, 1, 0.75), Vector3(0, 0.362, 0), Vector3(1, 0.4, 1), 0.0)
	if stock > 0:
		for k in 5:
			var a := TAU * k / 5.0 + 0.6
			ball(n, 0.03, Color(0.8, 1, 0.5), Vector3(cos(a) * (0.35 + 0.05 * k), 0.85 + 0.09 * (k % 3), sin(a) * 0.36), Vector3.ONE, 0.0)
	return n

static func face_mat(color: Color, radius: float, opts := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://.mock_face.gdshader") if false else _face_shader()
	m.set_shader_parameter(&"base_color", color)
	m.set_shader_parameter(&"radius", radius)
	for k in opts: m.set_shader_parameter(k, opts[k])
	return m

static var _fs: Shader
static func _face_shader() -> Shader:
	if _fs == null:
		_fs = Shader.new()
		_fs.code = FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0] + "/face.gdshader")
	return _fs

static func elf(color: Color, carrying := false) -> Node3D:
	var n := Node3D.new()
	var skin := Color(0.93, 0.78, 0.68)
	var white := Color(0.95, 0.94, 0.9)
	for x in [-1, 1]:
		ball(n, 0.13, WOOD_DARK, Vector3(x * 0.15, 0.09, -0.06), Vector3(1, 0.7, 1.35))
	turned(n, [Vector2(0.24, 0.1), Vector2(0.35, 0.14), Vector2(0.33, 0.35), Vector2(0.25, 0.65), Vector2(0.17, 0.85), Vector2(0, 0.88)], Color(0.34, 0.5, 0.33))
	ring(n, 0.295, 0.035, WOOD_DARK, Vector3(0, 0.47, 0))
	for x in [-1, 1]:
		ball(n, 0.095, WOOD, Vector3(x * 0.3, 0.72, -0.42) if carrying else Vector3(x * 0.4, 0.5, -0.06))
	var head := Node3D.new(); n.add_child(head)
	head.position = Vector3(0, 1.12, 0)
	ball(head, 0.36, skin, Vector3.ZERO, Vector3(1.06, 0.95, 1)).material_override = face_mat(skin, 0.36)
	for x in [-1, 1]:
		turned(head, [Vector2(0.09, 0), Vector2(0.1, 0.05), Vector2(0.06, 0.2), Vector2(0, 0.34)], skin, Vector3(x * 0.32, 0.0, 0.0), Vector3(-10, 0, -x * 82), Vector3(1, 1, 0.6), 0.0)
	# beard, moustache, nose
	turned(head, [Vector2(0, -0.4), Vector2(0.09, -0.34), Vector2(0.2, -0.18), Vector2(0.27, -0.02), Vector2(0.22, 0.08), Vector2(0, 0.12)], white, Vector3(0, -0.03, -0.2), Vector3(14, 0, 0), Vector3(1.1, 1, 0.75), 0.25, 24, 0.05, 7)
	for x in [-1, 1]:
		ball(head, 0.09, white, Vector3(x * 0.095, 0.135, -0.34), Vector3(1.45, 0.6, 0.75), 0.1).rotation_degrees = Vector3(0, x * 18, -x * 16)
	ball(head, 0.068, Color(0.88, 0.6, 0.54), Vector3(0, 0.2, -0.315), Vector3.ONE, 0.0)
	var hat := Node3D.new(); head.add_child(hat)
	hat.position = Vector3(0, 0.1, 0.1); hat.rotation_degrees = Vector3(44, 0, 0)
	turned(hat, [Vector2(0.36, 0), Vector2(0.365, 0.08), Vector2(0.3, 0.25), Vector2(0.2, 0.42), Vector2(0.12, 0.54), Vector2(0, 0.6)], color, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 0.2)
	ring(hat, 0.355, 0.045, color.darkened(0.25), Vector3(0, 0.03, 0))
	var r := ring(n, 0.485, 0.065, color, Vector3(0, 0.02, 0), Vector3(1, 0.15, 1))
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func tube(to: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, color: Color) -> void:
	var l := (b - a).length()
	var m := turned(to, [Vector2(r0, 0), Vector2(r1, l)], color, a, Vector3.ZERO, Vector3.ONE, 0.1, 12)
	m.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))

static func customer(waving := true, look := Vector2.ZERO, variant := 0) -> Node3D:
	var n := Node3D.new()
	var pale := Color(0.7, 0.81, 0.93)
	var deep := Color(0.36, 0.45, 0.68)
	var gold := Color(0.93, 0.66, 0.16)
	var plum := Color(0.36, 0.2, 0.32)
	var shape: Vector3 = [Vector3(1.0, 1.0, 1.0), Vector3(0.9, 1.1, 0.94), Vector3(1.14, 0.9, 1.04)][variant]
	var up: float = [0.0, 0.1, -0.1][variant]
	# big splayed bird feet with dark claws
	for x in [-1, 1]:
		var foot := Vector3(x * 0.31, 0.05, -0.14)
		tube(n, foot, Vector3(x * 0.18, 0.62 + up, 0.02), 0.055, 0.065, gold)
		ball(n, 0.09, gold, foot, Vector3(1, 0.7, 1), 0.0)
		for toe in [-38, 0, 38, 180]:
			var a := deg_to_rad(toe + x * 12)
			var long := 0.27 if toe != 180 else 0.15
			var way := Vector3(sin(a), 0, -cos(a))
			tube(n, foot, foot + way * long - Vector3(0, 0.02, 0), 0.062, 0.05, gold)
			ball(n, 0.055, plum, foot + way * long - Vector3(0, 0.02, 0), Vector3(0.9, 0.8, 0.9), 0.0)
	turned(n, [Vector2(0, 0.46), Vector2(0.24, 0.5), Vector2(0.37, 0.64), Vector2(0.36, 0.8), Vector2(0.27, 1.0), Vector2(0, 1.05)], deep, Vector3(0, up, 0), Vector3.ZERO, Vector3(shape.x, 1, shape.z))
	# frilled ring, like the one round a mushroom's stem
	turned(n, [Vector2(0.28, 0.9), Vector2(0.5, 0.74), Vector2(0.54, 0.77), Vector2(0.5, 0.84), Vector2(0.3, 1.0)], Color(0.93, 0.9, 0.84), Vector3(0, up, 0), Vector3.ZERO, Vector3(shape.x, 1, shape.z), 0.35, 66, 0.07, 11)
	ball(n, 0.42, pale, Vector3(0, 1.17 + up, 0), shape).material_override = face_mat(pale, 0.42, {"kind": 1.0, "look": look, "crown": deep, "wide": [1.0, 0.88, 1.08][variant]})
	for x in [-1, 1]:
		var shoulder := Vector3(x * 0.33 * shape.x, 0.78 + up, 0)
		var hand := Vector3(x * 0.68, 1.36 + up, -0.06) if waving else Vector3(x * 0.52, 0.62 + up, -0.16)
		tube(n, shoulder, hand, 0.06, 0.05, deep)
		ball(n, 0.115, deep, hand, Vector3(1, 1, 0.8), 0.15)
		for f in [-0.6, 0.0, 0.6]:
			ball(n, 0.05, deep, hand + Vector3(sin(f) * 0.12, 0.11 * cos(f) if waving else -0.1 * cos(f), 0), Vector3(1, 1.4, 1), 0.0)
	var top := Node3D.new(); n.add_child(top)
	top.position = Vector3(0, 1.17 + up + 0.39 * shape.y, 0.1); top.rotation_degrees = Vector3(16, 0, 0)
	match variant:
		0: # little mushrooms growing out of its head
			for m in [[Vector3(-0.04, -0.03, 0.02), 1.25, 8.0], [Vector3(0.19, -0.06, 0.05), 0.85, -22.0], [Vector3(-0.2, -0.08, 0.1), 0.75, 28.0]]:
				var s := Node3D.new(); top.add_child(s)
				s.position = m[0]; s.scale = Vector3.ONE * m[1]; s.rotation_degrees = Vector3(6, 0, m[2])
				turned(s, [Vector2(0.045, 0), Vector2(0.035, 0.18)], CREAM)
				turned(s, [Vector2(0.04, 0.15), Vector2(0.14, 0.13), Vector2(0.15, 0.17), Vector2(0.09, 0.27), Vector2(0, 0.3)], Color(0.62, 0.3, 0.36), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 0.3)
		1: # lank dark hair
			for k in 9:
				var a := deg_to_rad(-120 + k * 30)
				var way := Vector3(sin(a), 0, cos(a))
				var long: float = [0.3, 0.38, 0.33, 0.42, 0.36, 0.43, 0.32, 0.39, 0.29][k]
				var mid := way * long * 0.6 + Vector3(0, 0.07, 0)
				tube(top, Vector3(0, 0.0, 0), mid, 0.075, 0.075, plum)
				ball(top, 0.075, plum, mid, Vector3.ONE, 0.0)
				tube(top, mid, way * long * 1.05 + Vector3(0, -0.12, 0), 0.075, 0.02, plum)
			tube(top, Vector3(0, 0.03, 0), Vector3(0.09, 0.22, -0.02), 0.045, 0.012, plum)
			tube(top, Vector3(0, 0.03, 0), Vector3(-0.07, 0.2, 0.04), 0.045, 0.012, plum)
		2: # a bowler that's too small
			var h := Node3D.new(); top.add_child(h); h.rotation_degrees = Vector3(0, 0, -14); h.position = Vector3(0.05, -0.03, 0)
			turned(h, [Vector2(0, 0), Vector2(0.27, 0.0), Vector2(0.29, 0.035), Vector2(0.27, 0.055), Vector2(0.18, 0.05), Vector2(0.19, 0.16), Vector2(0.15, 0.25), Vector2(0.07, 0.29), Vector2(0, 0.295)], Color(0.3, 0.24, 0.26), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 0.2, 28)
			ring(h, 0.185, 0.022, CREAM, Vector3(0, 0.085, 0))
	return n

static func lily(flower: bool, r := 0.3) -> Node3D:
	var n := Node3D.new()
	var m := CylinderMesh.new()
	turned(n, [Vector2(r, 0), Vector2(r * 1.04, 0.02), Vector2(r * 0.95, 0.035)], Color(0.36, 0.66, 0.38), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 0.1, 24, 0.04, 5)
	turned(n, [Vector2(r * 0.62, 0), Vector2(r * 0.62, 0.005)], Color(0.46, 0.75, 0.44), Vector3(0, 0.034, 0), Vector3.ZERO, Vector3.ONE, 0.0, 24, 0.04, 5)
	if flower:
		for i in 6:
			var a := TAU * i / 6.0
			ball(n, 0.075, Color(1, 0.86, 0.9), Vector3(cos(a) * 0.09, 0.08, sin(a) * 0.09), Vector3(1, 0.7, 1), 0.1)
		ball(n, 0.055, Color(1, 0.82, 0.35), Vector3(0, 0.12, 0), Vector3.ONE, 0.0)
	return n

static func parcel(item, style: String, big := 1.0) -> Node3D:
	var n := Node3D.new()
	var s := Vector3(0.6, 0.46, 0.48) * big
	var card := Color(0.82, 0.62, 0.4)
	var c: Color = item.color
	var top := s.y * 0.5
	match style:
		"C": # a cardboard box whose closed flaps are painted
			box(n, s, card, Vector3.ZERO, Vector3.ZERO, 0.025, 0.42)
			box(n, Vector3(s.x - 0.02, 0.02, s.z - 0.02), INK.lightened(0.12), Vector3(0, top, 0), Vector3.ZERO, 0.008, 0.0)
			for z in [-1, 1]: # two flaps that don't quite meet, one a bit lifted
				var f := box(n, Vector3(s.x + 0.015, 0.03, s.z * 0.485), c, Vector3(0, top + 0.022 + (0.012 if z > 0 else 0.0), z * s.z * 0.258), Vector3(3.5 * z, 0, 0), 0.012, 0.0)
				f.name = "Flap"
			for x in [-1, 1]: # coloured corners low on the box
				box(n, Vector3(0.1, 0.1, 0.02) * big, c.darkened(0.2), Vector3(x * (s.x * 0.5 - 0.05 * big), -top + 0.06 * big, s.z * 0.5), Vector3.ZERO, 0.008, 0.0)
	var p := picture(n, item.model, 0.5 * big)
	p.position = Vector3(0, top + 0.055 * big + 0.015, 0.02); p.rotation_degrees.x = -90
	p.name = "Picture"
	return n

static func slim_tree(i: int) -> Node3D:
	var n := Node3D.new()
	turned(n, [Vector2(0.27, 0), Vector2(0.17, 0.12), Vector2(0.12, 0.5), Vector2(0.1, 1.15)], Color(0.5, 0.34, 0.22), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 0.3, 18, 0.12, 5)
	turned(n, [Vector2(0.1, 0.3), Vector2(0.175, 0.36), Vector2(0.175, 0.42), Vector2(0.1, 0.5)], WOOD_LIGHT, Vector3(0, 0, 0.012), Vector3.ZERO, Vector3.ONE, 0.0, 18)
	var crown := part(n, ToyMesh.pine(1.75, 0.56, 4), Color(0.56, 0.68, 0.27), 0.0, 1.75, Vector3(0, 0.82, 0), Vector3(0, i * 47, [2.5, -3, 1.5, -2, 3][i % 5]), Vector3.ONE, 0.42)
	return n

static func spore_cap(to: Node3D, at: Vector3, size: float, lean: Vector3) -> void:
	var c := Node3D.new(); to.add_child(c)
	c.position = at; c.scale = Vector3.ONE * size; c.rotation_degrees = lean
	turned(c, [Vector2(0.085, 0), Vector2(0.06, 0.08), Vector2(0.055, 0.2)], CREAM)
	turned(c, [Vector2(0.05, 0.15), Vector2(0.2, 0.14), Vector2(0.235, 0.18), Vector2(0.21, 0.27), Vector2(0.12, 0.345), Vector2(0, 0.365)], Color(0.45, 0.95, 0.3), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, 0.2)
	for k in 5:
		var a := TAU * k / 5.0
		ball(c, 0.036, Color(0.93, 1, 0.75), Vector3(cos(a) * 0.15, 0.315, sin(a) * 0.15), Vector3(1, 0.5, 1), 0.0)
	ball(c, 0.045, Color(0.93, 1, 0.75), Vector3(0, 0.362, 0), Vector3(1, 0.4, 1), 0.0)


static func spore_rock_b() -> Node3D:
	# The first rock again, turned.
	var n := spore_rock(3)
	n.rotation_degrees.y = -48.0
	return n
