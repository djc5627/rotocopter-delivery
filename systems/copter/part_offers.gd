class_name PartOffers
extends Node
## Wins the copter part a customer offers (Character.offer) when their order reaches
## them, by hand or by throw: the run gets the fine one (RunState.win_part()), and part_won is
## emitted. Each part customer gives theirs once, and never once the day has stopped
## (CustomerSpawner.customer_served).
##
## It finds its customers itself: the spawner export if set, else every
## CustomerSpawner in group "customer_spawners".

## The team just won [param part], at [param from] (where its customer stands).
## RunState has it already.
signal part_won(part: CopterPart, from: Vector3)

## The spawner whose customers it watches. Empty: every spawner in group
## "customer_spawners".
@export var spawner: CustomerSpawner


func _enter_tree() -> void:
	add_to_group(&"part_offers")


# Every frame, as spawners join their group in their own _ready.
func _physics_process(_delta: float) -> void:
	if is_instance_valid(spawner):
		_watch(spawner)
		return
	for node in get_tree().get_nodes_in_group(&"customer_spawners"):
		_watch(node as CustomerSpawner)


func _watch(found: CustomerSpawner) -> void:
	if found and not found.customer_served.is_connected(_on_customer_served):
		found.customer_served.connect(_on_customer_served)


func _on_customer_served(customer: Character, _home: Home) -> void:
	if customer.offer == null:
		return
	RunState.win_part(customer.offer.id)
	part_won.emit(customer.offer, customer.global_position)
