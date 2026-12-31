class_name PassingForest
extends Node3D
## The woods the copter flies over, without end: three strips of pines, each further back,
## paler and slower to pass, on one stretch of grass. The nearest stands still in the world,
## like the ground, so whatever is left on the ground goes by with it. The others follow the
## view part of the way.
##
## Built in code. pass_by() moves it.

## Each strip, nearest first: how long it is before it repeats and how fast it passes
## (PassingStrip), how many rows of how many pines, how big they are, how far back its first
## row stands and how far apart they are (m), and the crowns' colour.
const STRIPS: Array[Dictionary] = [
	{period = 20.2, speed = 1.0, rows = 2, trees = 12, size = 0.84, back = 2.5, apart = 1.25,
			crown = Color(0.25, 0.54, 0.35)},
	{period = 19.2, speed = 0.57, rows = 3, trees = 14, size = 0.72, back = 7.8, apart = 1.2,
			crown = Color(0.36, 0.62, 0.45)},
	{period = 17.3, speed = 0.3, rows = 3, trees = 18, size = 0.45, back = 12.6, apart = 1.1,
			crown = Color(0.52, 0.72, 0.6)},
]
## A pine of size 1 (m), as the board's edge has them.
const TREE_HEIGHT := 2.8
const TREE_RADIUS := 1.02
const CROWN_BASE := 0.7
const TRUNK_HEIGHT := 1.04
const TRUNK_RADIUS := 0.38
const CROWN_SHADE := 0.45
## The most a pine's size differs, and the most it stands off its place along the row (a
## share of the gap) and across it (m).
const SIZE_SPREAD := 0.25
const ALONG_JITTER := 0.24
const ACROSS_JITTER := 0.3
## The grass: how far it goes behind the copter, in front of it, and to each side (m).
const GRASS_BACK := 16.5
const GRASS_FRONT := 12.0
const GRASS_WIDE := 60.0
## The darker patches on it.
const PATCHES := 16

@export var trunk_color := Color(0.55, 0.28, 0.22)
@export var grass_color := Color(0.525, 0.77, 0.486)
@export var patch_color := Color(0.455, 0.7, 0.424)
## Fixed, so it looks the same every time.
@export var tree_seed := 7

## The pines' strips, nearest first.
var strips: Array[PassingStrip] = []

var _patches: PassingStrip
var _grass: MeshInstance3D


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = tree_seed
	for about in STRIPS:
		strips.append(_plant(about, rng))
	_lay_grass(rng)
	pass_by(0.0)


## Puts it all where it is with the view's middle at [param middle] (m along X).
func pass_by(middle: float) -> void:
	for strip in strips:
		strip.slide(middle * (1.0 - strip.speed), middle)
	_patches.slide(0.0, middle)
	_grass.position.x = middle


func _plant(about: Dictionary, rng: RandomNumberGenerator) -> PassingStrip:
	var strip := PassingStrip.new(about.period, about.speed)
	add_child(strip)
	var gap: float = about.period / about.trees
	var trunks: Array[Transform3D] = []
	var crowns: Array[Transform3D] = []
	for row: int in about.rows:
		for i: int in about.trees:
			# Every other row stands in the gaps of the last.
			var x := (i + 0.5 * (row % 2) + rng.randf_range(-ALONG_JITTER, ALONG_JITTER)) * gap
			var z: float = -about.back - row * about.apart + rng.randf_range(-ACROSS_JITTER, ACROSS_JITTER)
			var size: float = about.size * rng.randf_range(1.0 - SIZE_SPREAD, 1.0 + SIZE_SPREAD)
			var place := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size),
					Vector3(fposmod(x, about.period), 0.0, z))
			trunks.append(place)
			crowns.append(place.translated_local(Vector3.UP * CROWN_BASE))
	# None varies in brightness for where it stands: the strips that move would flicker.
	strip.add(ToyMesh.trunk(TRUNK_HEIGHT, TRUNK_RADIUS),
			ToyMaterial.make(trunk_color, 0.0, TRUNK_HEIGHT, 0.34, false), trunks)
	strip.add(ToyMesh.pine(TREE_HEIGHT - CROWN_BASE, TREE_RADIUS),
			ToyMaterial.make(about.crown, 0.0, TREE_HEIGHT - CROWN_BASE, CROWN_SHADE, false), crowns)
	return strip


func _lay_grass(rng: RandomNumberGenerator) -> void:
	_grass = MeshInstance3D.new()
	_grass.name = "Grass"
	var plane := PlaneMesh.new()
	plane.size = Vector2(GRASS_WIDE * 2.0, GRASS_BACK + GRASS_FRONT)
	plane.center_offset.z = (GRASS_FRONT - GRASS_BACK) * 0.5
	_grass.mesh = plane
	_grass.material_override = ToyMaterial.make(grass_color, -1.0, 1.0, 0.0, false)
	add_child(_grass)
	_patches = PassingStrip.new(STRIPS[0].period, 1.0)
	add_child(_patches)
	var places: Array[Transform3D] = []
	for i in PATCHES:
		var size := Vector3(rng.randf_range(0.2, 0.4), 0.01, rng.randf_range(0.3, 0.45))
		places.append(Transform3D(Basis.from_scale(size), Vector3(
				(i + rng.randf_range(-0.3, 0.3) + 0.5) * _patches.period / PATCHES, 0.0,
				rng.randf_range(-1.6, 2.2))))
	_patches.add(ToyMesh.ball(1.0, 16), ToyMaterial.make(patch_color, -1.0, 1.0, 0.0, false), places)
