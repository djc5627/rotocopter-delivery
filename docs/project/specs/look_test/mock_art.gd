extends Node
var toy: Shader = load("res://mock/toy.gdshader")
var house := OS.get_environment("MOCK_HOUSE")
var out := OS.get_environment("MOCK_OUT")
var web_sun := OS.get_environment("MOCK_SUN")
var rng := RandomNumberGenerator.new()
var paths: Array[Vector4] = []
var zones: Array[Vector4] = []
var zone_cols: Array[Color] = []
var creeks: Array[Vector4] = []
var blobs: Array[Vector4] = []
var pond := Vector3(0, 0, -100)

func _ready() -> void:
	rng.seed = 5
	for i in 12: await get_tree().process_frame
	if OS.get_environment("MOCK_OFF") == "": _apply()
	for i in 70: await get_tree().process_frame
	if web_sun != "":
		var sky := get_tree().root.find_children("*", "DaySky", true, false)[0]
		sky.set_process(false)
		sky.sun.shadow_enabled = true
		sky.sun.light_energy = float(web_sun)
	for i in 6: await get_tree().process_frame
	await _snap(out + "_board.png")
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam.look_at_from_position(Vector3(-4.6, 7.6, 7.2), Vector3(-6.2, 0.4, -1.6))
	cam.make_current()
	for i in 3: await get_tree().process_frame
	await _snap(out + "_close.png")
	get_tree().quit()

func _snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func rect(n: Node3D, w: float, l: float) -> Vector4:
	var turned := absf(n.global_basis.x.x) < 0.5
	return Vector4(n.global_position.x, n.global_position.z, (l if turned else w) * 0.5, (w if turned else l) * 0.5)

func mat(c: Color, y0 := 0.0, y1 := 1.0, shade := 0.34) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = toy
	m.set_shader_parameter("base", c)
	m.set_shader_parameter("y0", y0)
	m.set_shader_parameter("y1", y1)
	m.set_shader_parameter("shade", shade)
	return m

func add(parent: Node3D, mesh: Mesh, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	parent.add_child(mi)
	mi.position = pos
	mi.rotation = rot
	mi.scale = sc
	return mi

## Spins (radius, height) points, bottom to top, round Y.
func lathe(pts: Array, seg := 20, lumps := 0.0, lobes := 5) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector2 in pts:
		for s in seg:
			var a := TAU * s / seg
			var r := p.x * (1.0 + lumps * sin(a * lobes))
			st.add_vertex(Vector3(cos(a) * r, p.y, sin(a) * r))
	for i in pts.size() - 1:
		for s in seg:
			var a := i * seg + s
			var b := i * seg + (s + 1) % seg
			for k in [a, b, a + seg, b, b + seg, a + seg]: st.add_index(k)
	st.generate_normals()
	return st.commit()

## A box with rounded edges; bend lifts its middle into a soft gable.
func rbox(size: Vector3, r: float, bend := 0.0, top_only := false, sub := 9) -> ArrayMesh:
	var b := BoxMesh.new()
	b.size = size
	b.subdivide_width = sub; b.subdivide_height = sub; b.subdivide_depth = sub
	var arr := b.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var half := size * 0.5
	var inner := half - Vector3.ONE * r
	var map := {}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var remap := PackedInt32Array()
	for p in v:
		# Pull the grid towards the edges so the bevel gets its own rows.
		var q := p
		for ax in 3:
			var t := absf(p[ax]) / half[ax]
			q[ax] = signf(p[ax]) * half[ax] * (1.0 - pow(1.0 - t, 1.6))
		var c := q.clamp(-inner, inner)
		var d := (q - c)
		var o := c + d.normalized() * r if d.length() > 0.0001 else q
		if bend != 0.0 and (not top_only or o.y > 0.0):
			o.y += bend * (1.0 - pow(absf(o.z) / half.z, 1.25))
		var key := Vector3i((o * 5000.0).round())
		if not map.has(key):
			map[key] = map.size()
			st.add_vertex(o)
		remap.append(map[key])
	for i in idx: st.add_index(remap[i])
	st.generate_normals()
	return st.commit()

func pine(h: float, r: float, tiers: int) -> ArrayMesh:
	var pts: Array = [Vector2(0.02, 0.05 * h)]
	for t in tiers:
		var f := float(t) / tiers
		var y := h * f * 0.92
		var rr := r * (1.0 - f * 0.72)
		var top := h * (f + 1.35 / tiers) * 0.92 if t < tiers - 1 else h
		pts.append(Vector2(rr * 0.92, y + 0.01 * h))
		pts.append(Vector2(rr, y + 0.055 * h))
		pts.append(Vector2(rr * 0.9, y + 0.11 * h))
		if t < tiers - 1:
			var ny := h * (f + 1.0 / tiers) * 0.92
			pts.append(Vector2(r * (1.0 - (f + 1.0 / tiers) * 0.72) * 0.74, ny + 0.01 * h))
		else:
			pts.append(Vector2(rr * 0.42, lerpf(y, h, 0.68)))
			pts.append(Vector2(rr * 0.16, h * 0.975))
			pts.append(Vector2(0.0, h))
	return lathe(pts, 20, 0.045, 7)

func _apply() -> void:
	var root := get_tree().root
	for n in root.find_children("*", "PathStrip", true, false):
		paths.append(rect(n, n.width, n.length)); n.visible = false
	for n in root.find_children("*", "GroundPatch", true, false):
		zones.append(rect(n, n.size.x, n.size.y)); zone_cols.append(n.color); n.visible = false
	for n in root.find_children("*", "Creek", true, false):
		creeks.append(rect(n, n.width, n.length))
	for n in root.find_children("*", "Pond", true, false):
		pond = Vector3(n.global_position.x, n.global_position.z, n.radius)
	for n in root.find_children("*", "ChoppableTree", true, false): _tree(n)
	for n in root.find_children("*", "Home", true, false): _home(n)
	for n in root.find_children("*", "BoardEdge", true, false): _edge(n)
	_ground(root)
	_scatter(root)

func _tree(n: Node3D) -> void:
	var full := n.get_node("Full")
	for c in full.get_children(): c.visible = false
	var turn := Vector3(0, rng.randf() * TAU, 0)
	add(full, lathe([Vector2(0.36, 0), Vector2(0.24, 0.12), Vector2(0.19, 0.4), Vector2(0.18, 0.8)], 12), mat(Color(0.55, 0.3, 0.2), 0, 0.8))
	add(full, pine(2.15, 0.98, 3), mat(Color(0.16, 0.47, 0.31), 0, 2.15, 0.45), Vector3(0, 0.5, 0), turn)
	blobs.append(Vector4(n.global_position.x, n.global_position.z, 0.95, 0.95))

func _edge(n: Node3D) -> void:
	n.canopies.multimesh.mesh = _shift(pine(2.8, 1.02, 3), -1.4)
	n.canopies.material_override = mat(Color(0.25, 0.54, 0.35), -1.4, 1.4, 0.45)
	n.trunks.material_override = mat(Color(0.55, 0.28, 0.22), -0.4, 0.4)

func _shift(m: ArrayMesh, dy: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.append_from(m, 0, Transform3D(Basis.IDENTITY, Vector3(0, dy, 0)))
	return st.commit()

func _home(n: Node3D) -> void:
	for c in n._generated.get_children():
		if c is MeshInstance3D: c.visible = false
	var g := Node3D.new()
	n.add_child(g)
	var w: float = n.width; var d: float = n.depth; var wh: float = n.wall_height; var rh: float = n.roof_height
	var roof: Color = n.roof_color
	var wood := Color(0.47, 0.31, 0.21)
	var cream := Color(0.95, 0.89, 0.76)
	var z := 0.0
	if house == "mushroom":
		add(g, lathe([Vector2(0.0, 0.0), Vector2(0.84, 0.0), Vector2(0.88, 0.14), Vector2(0.82, 0.5), Vector2(0.68, 1.0), Vector2(0.62, 1.4)], 24), mat(cream, -0.1, 1.3, 0.3), Vector3(0, 0, -d * 0.5))
		var cap := lathe([Vector2(0.3, 0.12), Vector2(0.95, 0.0), Vector2(1.14, 0.03), Vector2(1.23, 0.14), Vector2(1.2, 0.32), Vector2(1.06, 0.62), Vector2(0.8, 0.92), Vector2(0.48, 1.12), Vector2(0.2, 1.2), Vector2(0.0, 1.21)], 28)
		add(g, cap, mat(roof, -0.1, 1.0, 0.3), Vector3(0, wh - 0.1, -d * 0.5))
		var sp := SphereMesh.new(); sp.radius = 1.0; sp.height = 2.0; sp.radial_segments = 14; sp.rings = 7
		for s in [[0.0, 0.5, 0.21], [0.9, 0.95, 0.17], [2.0, 0.85, 0.2], [3.1, 1.0, 0.16], [4.1, 0.8, 0.19], [5.2, 1.0, 0.15]]:
			var rr: float = s[1]
			var prof := [[0.0, 1.21], [0.2, 1.2], [0.48, 1.12], [0.8, 0.92], [1.06, 0.62]]
			var y := 1.21
			for k in 4:
				if rr >= prof[k][0]: y = lerpf(prof[k][1], prof[k + 1][1], clampf((rr - prof[k][0]) / (prof[k + 1][0] - prof[k][0]), 0, 1))
			var dir := Vector3(sin(s[0]) * rr, 0, cos(s[0]) * rr)
			var up := Vector3(sin(s[0]) * rr * 0.95, 1.0, cos(s[0]) * rr * 0.95).normalized()
			var m := add(g, sp, mat(Color(1, 0.97, 0.88), -1, 1, 0.12), Vector3(0, wh - 0.1 + y - 0.02, -d * 0.5) + dir)
			m.basis = Basis(Quaternion(Vector3.UP, up)).scaled_local(Vector3(s[2], 0.05, s[2]))
		add(g, lathe([Vector2(0.15, 0), Vector2(0.14, 0.42), Vector2(0.19, 0.44), Vector2(0.19, 0.54), Vector2(0.1, 0.55), Vector2(0.0, 0.5)], 12), mat(Color(0.6, 0.52, 0.48), 0, 0.5), Vector3(0.5, wh + 0.75, -d * 0.5 - 0.35))
		z = 0.03
		blobs.append(_blob(n, 1.15, 1.15))
	else:
		add(g, rbox(Vector3(w, wh + 0.2, d), 0.09, rh * 0.62, true), mat(n.wall_color, -wh * 0.6, wh * 0.6, 0.26), Vector3(0, wh * 0.5, -d * 0.5))
		add(g, rbox(Vector3(w + 0.44, 0.27, d + 0.62), 0.13, rh * 0.72, false, 13), mat(roof, -0.1, rh * 0.75, 0.3), Vector3(0, wh + 0.02, -d * 0.5))
		add(g, rbox(Vector3(w + 0.5, 0.16, 0.26), 0.07), mat(roof.darkened(0.22), -0.1, 0.1, 0.15), Vector3(0, wh + rh * 0.72 + 0.13, -d * 0.5))
		add(g, rbox(Vector3(0.3, 0.75, 0.3), 0.05), mat(Color(0.6, 0.5, 0.46), -0.4, 0.4), Vector3(w * 0.3, wh + rh * 0.72 - 0.02, -d * 0.5 - 0.36))
		add(g, rbox(Vector3(0.38, 0.12, 0.38), 0.05), mat(Color(0.72, 0.62, 0.56), -0.1, 0.1), Vector3(w * 0.3, wh + rh * 0.72 + 0.38, -d * 0.5 - 0.36))
		blobs.append(_blob(n, 1.15, 1.1))
	add(g, rbox(Vector3(0.62, 1.0, 0.16), 0.07), mat(wood.lightened(0.18), -0.5, 0.5), Vector3(0, 0.5, z))
	add(g, rbox(Vector3(0.46, 0.88, 0.2), 0.07), mat(wood, -0.5, 0.5), Vector3(0, 0.44, z + 0.03))
	for sx: float in [-1.0, 1.0]:
		add(g, rbox(Vector3(0.34, 0.36, 0.14), 0.05), mat(Color(1, 0.97, 0.9), -0.3, 0.2, 0.15), Vector3(sx * 0.54, 0.68, z - (0.1 if house == "mushroom" else 0.0)), Vector3(0, sx * (0.55 if house == "mushroom" else 0.0), 0))
		add(g, rbox(Vector3(0.24, 0.26, 0.17), 0.04), mat(Color(0.5, 0.76, 0.9), -0.2, 0.2, 0.2), Vector3(sx * 0.54, 0.68, z - (0.09 if house == "mushroom" else 0.0)), Vector3(0, sx * (0.55 if house == "mushroom" else 0.0), 0))
	add(g, lathe([Vector2(0.5, 0), Vector2(0.52, 0.05), Vector2(0.46, 0.09), Vector2(0.0, 0.095)], 14, 0.05, 3), mat(Color(0.7, 0.67, 0.62), -0.1, 0.1), Vector3(0, 0, 0.42))

func _blob(n: Node3D, hx: float, hz: float) -> Vector4:
	var c := n.to_global(Vector3(0, 0, -n.depth * 0.5))
	return Vector4(c.x, c.z, hx, hz)

func pad(a: Array, n: int, fill: Variant) -> Array:
	var b := a.duplicate()
	while b.size() < n: b.append(fill)
	return b

func _ground(root: Node) -> void:
	var board := root.find_child("Board", true, false) as MeshInstance3D
	board.visible = false
	(root.find_child("Outskirts", true, false) as Node3D).visible = false
	for s in [[-0.0, -4.6, 0.5, 0.5]]: pass
	var m := ShaderMaterial.new()
	m.shader = load("res://mock/ground.gdshader")
	m.set_shader_parameter("paths", PackedVector4Array(pad(paths, 16, Vector4.ZERO)))
	m.set_shader_parameter("path_count", paths.size())
	m.set_shader_parameter("zones", PackedVector4Array(pad(zones, 8, Vector4.ZERO)))
	m.set_shader_parameter("zone_colors", PackedColorArray(pad(zone_cols, 8, Color.BLACK)))
	m.set_shader_parameter("zone_count", zones.size())
	m.set_shader_parameter("creeks", PackedVector4Array(pad(creeks, 16, Vector4.ZERO)))
	m.set_shader_parameter("creek_count", creeks.size())
	m.set_shader_parameter("pond", pond)
	m.set_shader_parameter("blobs", PackedVector4Array(pad(blobs, 64, Vector4.ZERO)))
	m.set_shader_parameter("blob_count", blobs.size())
	m.set_shader_parameter("board_c", Vector2(0, -1.4))
	m.set_shader_parameter("board_h", Vector2(12, 7.6))
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 70)
	add(board.get_parent(), plane, m)

func sd(p: Vector2, r: Vector4) -> float:
	var q := (p - Vector2(r.x, r.y)).abs() - Vector2(r.z, r.w)
	return Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() + minf(maxf(q.x, q.y), 0.0)

func _scatter(root: Node) -> void:
	var level := root.find_child("GreyboxBoard", true, false) as Node3D
	var tuft := SurfaceTool.new()
	var blade := lathe([Vector2(0.045, 0), Vector2(0.035, 0.12), Vector2(0.0, 0.26)], 5)
	for i in 5:
		var a := TAU * i / 5.0
		tuft.append_from(blade, 0, Transform3D(Basis(Vector3(-sin(a), 0, cos(a)).normalized(), -0.42), Vector3(cos(a), 0, sin(a)) * 0.05))
	var flower := SurfaceTool.new()
	var petal := SphereMesh.new(); petal.radius = 0.05; petal.height = 0.05; petal.radial_segments = 8; petal.rings = 4
	for i in 5:
		var a := TAU * i / 5.0
		flower.append_from(petal, 0, Transform3D(Basis.IDENTITY, Vector3(cos(a) * 0.06, 0.13, sin(a) * 0.06)))
	var stone := SphereMesh.new(); stone.radius = 0.12; stone.height = 0.13; stone.radial_segments = 9; stone.rings = 5
	_many(level, tuft.commit(), mat(Color(0.4, 0.65, 0.31), 0, 0.26, 0.2), 170, 0.35)
	for c in [Color(1, 0.97, 0.9), Color(0.98, 0.78, 0.4), Color(0.9, 0.68, 0.85)]:
		_many(level, flower.commit(), mat(c, 0.05, 0.16, 0.1), 16, 0.4)
	_many(level, stone, mat(Color(0.7, 0.69, 0.66), -0.05, 0.07, 0.3), 34, 0.12)

func _many(level: Node3D, mesh: Mesh, m: Material, count: int, gap: float) -> void:
	var at: Array[Transform3D] = []
	var tries := 0
	while at.size() < count and tries < 4000:
		tries += 1
		var p := Vector2(rng.randf_range(-12.5, 12.5), rng.randf_range(-9.5, 6.8))
		var ok := p.distance_to(Vector2(pond.x, pond.y)) > pond.z + 0.4
		for r in paths: ok = ok and sd(p, r) > gap
		for r in creeks: ok = ok and sd(p, r) > 0.4
		for r in zones: ok = ok and (sd(p, r) > 0.1 or rng.randf() < 0.25)
		for b in blobs: ok = ok and p.distance_to(Vector2(b.x, b.y)) > b.z + 0.1
		ok = ok and sd(p, Vector4(0, -3.4, 2.4, 2.2)) > 0
		if ok: at.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.25)), Vector3(p.x, 0, p.y)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(mi)
