class_name FireflyGlade
extends Node3D
## Fireflies to catch for lamps: count of them, drifting about inside area.
##
## A caught one drops one item on the ground (Gathered.give, as harvesting does), and is
## back return_time later at a random spot, RETURN_CLEAR from every standing elf if it finds
## one. It's the same Firefly node all day.
##
## They come out at the end of the frame the board loads, once Run has started the run.
## Every roll, the fireflies' too, comes from a generator of its own, seeded by the run's
## day (RunState.day_seed()) or glade_seed, so none of the board's other rolls move.

## How far (flat, in m) from every standing elf one comes back, if it finds such a spot.
const RETURN_CLEAR := 4.0
## How far apart (m) they start, if there's room.
const START_APART := 2.0
## How many random spots it tries for that before it takes the best of them.
const TRIES := 12

@export var firefly_scene: PackedScene = preload("res://entities/firefly/firefly.tscn")
## How many fireflies it has.
@export_range(0, 50) var count := 6
## Where they fly (m, x by z, in this node's space). Keep it clear of a creek's banks and the
## board's edge, so an elf can reach all of it.
@export var area := Rect2(-3.0, -3.0, 6.0, 6.0)
## What a caught one drops.
@export var item: DeliveryItem = preload("res://data/items/lamp.tres")
## Seconds until a caught one is back.
@export_range(0.0, 120.0, 0.5) var return_time := 8.0
## Seeds its rolls. 0: the run's day does.
@export var glade_seed := 0

var _rng := RandomNumberGenerator.new()
var _fireflies: Array[Firefly] = []
## Seconds until each caught one is back.
var _due: Dictionary[Firefly, float] = {}


func _ready() -> void:
	for i in count:
		var firefly := firefly_scene.instantiate() as Firefly
		firefly.caught.connect(_on_caught.bind(firefly))
		_fireflies.append(firefly)
		add_child(firefly)
	# The layout, and this with it, is ready before Run starts a new run.
	_start.call_deferred()


func _physics_process(delta: float) -> void:
	for firefly: Firefly in _due.keys():
		_due[firefly] -= delta
		if _due[firefly] <= 0.0:
			_due.erase(firefly)
			var elves := PackedVector3Array()
			for elf in Firefly.standing_elves(get_tree()):
				elves.append(to_local(elf.global_position))
			firefly.come_back(_spot_clear_of(elves, RETURN_CLEAR))


## Its fireflies, caught ones too.
func fireflies() -> Array[Firefly]:
	return _fireflies


func _start() -> void:
	_rng.seed = glade_seed if glade_seed != 0 else hash([RunState.day_seed(), "fireflies"])
	var taken := PackedVector3Array()
	for firefly in _fireflies:
		var spot := _spot_clear_of(taken, START_APART)
		taken.append(spot)
		firefly.start(spot, area, _rng)


## A random spot in the area at least [param clear] (m, flat) from all of [param points], or
## the farthest from them of those it tried.
func _spot_clear_of(points: PackedVector3Array, clear: float) -> Vector3:
	var best := Vector3.ZERO
	var best_distance := -1.0
	for i in TRIES:
		var spot := Vector3(_rng.randf_range(area.position.x, area.end.x), 0.0,
				_rng.randf_range(area.position.y, area.end.y))
		var nearest := INF
		for point in points:
			nearest = minf(nearest, Vector2(point.x - spot.x, point.z - spot.z).length())
		if nearest >= clear:
			return spot
		if nearest > best_distance:
			best = spot
			best_distance = nearest
	return best


func _on_caught(elf: Elf, firefly: Firefly) -> void:
	_due[firefly] = return_time
	Gathered.give(elf, item, firefly.middle())
