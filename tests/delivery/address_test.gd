extends GameTest
## Addressed packages: setting a package's address to a GreyboxHome tints its
## box to the home's address_color() (its roof colour) on a copy of the
## material, so other packages keep their colour; address null restores the
## paper colour. vanish() takes the package out of group "packages" at once,
## shrinks it away over shrink_time and frees it. Builds its own world: two
## GreyboxHomes with different roofs and two loose packages.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"


func run() -> void:
	var home_a := _add_home(Vector3(0, 0, -20), Color(0.85, 0.15, 0.15))
	var home_b := _add_home(Vector3(10, 0, -20), Color(0.15, 0.6, 0.6))
	var first := _add_package(Vector3(0, 1, 0))
	var second := _add_package(Vector3(2, 1, 0))
	await wait_frames(3)

	var paper := _box_color(first)
	check("an unaddressed package starts in the paper colour", _box_color(second) == paper,
			"%s vs %s" % [_box_color(second), paper])
	check("the home's address colour is its roof colour", home_a.address_color() == home_a.roof_color,
			str(home_a.address_color()))

	first.address = home_a
	check("an addressed package takes its home's address colour",
			_box_color(first).is_equal_approx(home_a.address_color()),
			"%s vs %s" % [_box_color(first), home_a.address_color()])
	check("another package keeps its own colour", _box_color(second) == paper,
			"%s vs paper %s" % [_box_color(second), paper])

	second.address = home_b
	check("each package takes its own home's colour",
			_box_color(first).is_equal_approx(home_a.address_color())
			and _box_color(second).is_equal_approx(home_b.address_color()),
			"%s / %s" % [_box_color(first), _box_color(second)])

	first.address = null
	check("address null restores the paper colour", _box_color(first) == paper,
			"%s vs %s" % [_box_color(first), paper])
	check("and leaves the other package's address colour",
			_box_color(second).is_equal_approx(home_b.address_color()), str(_box_color(second)))

	# A package addressed before it enters the tree is tinted once it's ready.
	var early := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	early.address = home_b
	early.position = Vector3(4, 1, 0)
	root.add_child(early)
	await wait_frames(1)
	check("a package addressed before _ready is tinted too",
			_box_color(early).is_equal_approx(home_b.address_color()), str(_box_color(early)))

	# Vanishing.
	check("before vanishing, the package is in group packages", second.is_in_group(&"packages"))
	second.vanish()
	check("vanish takes it out of group packages at once", not second.is_in_group(&"packages"))
	check("and it stops colliding", second.collision_layer == 0 and second.collision_mask == 0,
			"layer %d, mask %d" % [second.collision_layer, second.collision_mask])
	await wait_seconds(second.shrink_time * 0.5)
	var mesh := second.get_node("Mesh") as Node3D if is_instance_valid(second) else null
	check("it shrinks away", mesh != null and mesh.scale.x < 0.9 and mesh.scale.x > 0.0,
			str(mesh.scale) if mesh else "already freed")
	var shrink := second.shrink_time if is_instance_valid(second) else 0.0
	await wait_seconds(shrink * 0.5 + 0.15)
	check("and is freed after shrink_time", not is_instance_valid(second))
	check("the other packages are untouched", is_instance_valid(first) and first.is_in_group(&"packages"))


func _add_home(pos: Vector3, roof: Color) -> GreyboxHome:
	var home := (load(HOME_SCENE) as PackedScene).instantiate() as GreyboxHome
	home.position = pos
	home.roof_color = roof
	root.add_child(home)
	return home


func _add_package(pos: Vector3) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.position = pos
	root.add_child(package)
	return package


func _box_color(package: Package) -> Color:
	var box := package.get_node("Mesh") as MeshInstance3D
	return (box.get_active_material(0) as StandardMaterial3D).albedo_color
