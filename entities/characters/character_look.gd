class_name CharacterLook
## Builds the hat meshes characters wear (see Character.HatStyle). Each is
## a few primitive shapes merged into one mesh, sitting on the cap's origin
## (the top of the head) with the face toward -Z. The Character colours it
## with a material override, so the meshes are shared.

static var _hats := {}


## The mesh for [param style] (not MUSHROOM, which is the scene's own cap).
static func hat_mesh(style: Character.HatStyle) -> Mesh:
	if not _hats.has(style):
		_hats[style] = _build(style)
	return _hats[style]


static func _build(style: Character.HatStyle) -> Mesh:
	var st := SurfaceTool.new()
	match style:
		Character.HatStyle.GNOME:
			# A tall cone tipped back, with a bobble on the tip.
			var tilt := Basis(Vector3.RIGHT, 0.22)
			var cone_at := Transform3D(tilt, Vector3(0.0, 0.48, 0.06))
			_add(st, _cylinder(0.0, 0.4, 1.0), cone_at)
			_add(st, _sphere(0.08), Transform3D(Basis.IDENTITY, cone_at * Vector3(0.0, 0.5, 0.0)))
		Character.HatStyle.BERET:
			# Flat and wide, slouched to one side, with a nub on top.
			var slouch := Basis(Vector3.BACK, 0.16)
			_add(st, _cylinder(0.54, 0.42, 0.16), Transform3D(slouch, Vector3(0.05, 0.08, 0.0)))
			_add(st, _sphere(0.07), Transform3D(Basis.IDENTITY, Vector3(0.02, 0.2, 0.0)))
		Character.HatStyle.TOP_HAT:
			var lean := Basis(Vector3.BACK, -0.08)
			_add(st, _cylinder(0.5, 0.5, 0.05), Transform3D(lean, Vector3(0.0, 0.03, 0.0)))
			_add(st, _cylinder(0.33, 0.33, 0.55), Transform3D(lean, lean * Vector3(0.0, 0.3, 0.0)))
		Character.HatStyle.ACORN:
			# A flat cup with a thick rim and a tall, leaning stem.
			var dome := SphereMesh.new()
			dome.radius = 0.42
			dome.height = 0.4
			dome.is_hemisphere = true
			dome.radial_segments = 16
			dome.rings = 4
			_add(st, dome, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, 0.0)))
			_add(st, _cylinder(0.47, 0.45, 0.1), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, 0.0)))
			var lean := Basis(Vector3.BACK, 0.35)
			_add(st, _cylinder(0.05, 0.08, 0.34), Transform3D(lean, Vector3(-0.05, 0.36, 0.0)))
		_:
			_add(st, _sphere(0.3), Transform3D.IDENTITY)
	return st.commit()


static func _add(st: SurfaceTool, mesh: PrimitiveMesh, at: Transform3D) -> void:
	st.append_from(mesh, 0, at)


static func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 1
	return mesh


static func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	return mesh
