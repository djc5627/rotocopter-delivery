class_name CustomerSpawner
extends Node
## Keeps waiting_count customers waiting on the greybox board.
##
## The homes are the GreyboxHomes in its scene (under its owner, or its parent
## when it has none), except any in
## group "post_office". On start it puts a customer (character_scene, a
## customer standing still) on the doorstep of waiting_count random free
## homes, facing out, and fills the home's customer slot. A free home has no
## customer waiting, and no earlier customer still floating off from it.
##
## When a customer is served (has_package) or gone (freed, or gave up), its
## home's slot is cleared, the home's windows are repaired, and after
## respawn_delay a new customer comes out at a random free home. With no free
## home it waits until one is. Homes are picked with the spawner's own
## RandomNumberGenerator, seeded from spawn_seed (0 = random).

## Emitted when a customer comes out on a doorstep.
signal customer_spawned(customer: Character, home: GreyboxHome)

## The character made for each customer.
@export var character_scene: PackedScene = preload("res://entities/characters/character.tscn")
## How many customers wait at once (fewer if there aren't enough homes).
@export_range(0, 50) var waiting_count := 3
## Seconds after a customer is served or gone before a new one comes out.
@export_range(0.0, 60.0, 0.1) var respawn_delay := 4.0
## Seed for picking homes; 0 picks a random one.
@export var spawn_seed := 0
## Whether spawned customers catch packages thrown at them (Character.catches_throws).
## Off: a throw at them drops at their feet and counts as lawn; only a
## hand-over is caught. Spawned customers always keep their cap on the balloon.
@export var catches_throws := false

var _rng := RandomNumberGenerator.new()
var _homes: Array[GreyboxHome] = []
## Home → the customer waiting there.
var _waiting := {}
## Home → its last customer, still floating off (until freed).
var _leaving := {}
## Seconds left on each pending respawn.
var _pending: Array[float] = []
var _started := false


func _ready() -> void:
	if spawn_seed != 0:
		_rng.seed = spawn_seed
	else:
		_rng.randomize()
	# The homes build their doorsteps in their own _ready.
	_start.call_deferred()


## The homes customers come out at (post office excluded).
func get_homes() -> Array[GreyboxHome]:
	return _homes


## The customers waiting now.
func waiting_customers() -> Array[Character]:
	var customers: Array[Character] = []
	for home: GreyboxHome in _waiting:
		var customer: Variant = _waiting[home]
		if is_instance_valid(customer):
			customers.append(customer as Character)
	return customers


## How many respawns are counting down.
func pending_count() -> int:
	return _pending.size()


func _start() -> void:
	_find_homes()
	_started = true
	for i in waiting_count:
		if _spawn() == null:
			break


func _find_homes() -> void:
	_homes.clear()
	var scope := owner if owner else get_parent()
	if scope == null:
		return
	for node in scope.find_children("*", "GreyboxHome", true, false):
		var home := node as GreyboxHome
		if home and not _is_post_office(home):
			_homes.append(home)


static func _is_post_office(node: Node) -> bool:
	while node:
		if node.is_in_group(&"post_office"):
			return true
		node = node.get_parent()
	return false


func _physics_process(delta: float) -> void:
	if not _started:
		return
	_check_customers()
	for i in range(_pending.size() - 1, -1, -1):
		_pending[i] -= delta
		if _pending[i] <= 0.0 and _spawn() != null:
			_pending.remove_at(i)
	for home: GreyboxHome in _leaving.keys():
		if not is_instance_valid(_leaving[home]):
			_leaving.erase(home)


## Clears the slot of each customer served or gone, and queues a respawn.
func _check_customers() -> void:
	for home: GreyboxHome in _waiting.keys():
		var entry: Variant = _waiting[home]
		var gone := not is_instance_valid(entry)
		var customer: Character = null if gone else entry as Character
		if not gone and not customer.has_package and not customer.gave_up:
			continue
		_waiting.erase(home)
		if is_instance_valid(home):
			if gone or home.customer == customer or not is_instance_valid(home.customer):
				home.customer = null
			if not gone and customer.has_package:
				home.repair_windows()
		if not gone:
			_leaving[home] = customer
		_pending.append(respawn_delay)


## Puts a new customer on a random free home's doorstep. Returns it, or null
## if no home is free.
func _spawn() -> Character:
	var free := _free_homes()
	if free.is_empty() or character_scene == null:
		return null
	var home := free[_rng.randi_range(0, free.size() - 1)]
	var customer := character_scene.instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.catches_throws = catches_throws
	customer.balloon_keeps_hat = true
	var parent := get_parent()
	parent.add_child(customer)
	var doorstep := home.get_doorstep()
	customer.set_beat(doorstep.global_transform if doorstep else home.global_transform, Vector3.ZERO)
	home.customer = customer
	_waiting[home] = customer
	customer_spawned.emit(customer, home)
	return customer


func _free_homes() -> Array[GreyboxHome]:
	var free: Array[GreyboxHome] = []
	for home in _homes:
		if not is_instance_valid(home) or _waiting.has(home) or _leaving.has(home):
			continue
		if is_instance_valid(home.customer) and home.customer.wants_package():
			continue
		free.append(home)
	return free
