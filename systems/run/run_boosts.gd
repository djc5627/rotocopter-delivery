class_name RunBoosts
extends Node
## Gives the team what the run's copter parts do (RunState.parts, CopterPart.boost):
## every elf walks faster, carries faster or throws further, and customers stay
## longer (CustomerSpawner.stay_bonus, which counts for those already waiting).
##
## Set once the whole board is ready, again whenever a part is won
## (PartOffers.part_won), and on any elf that joins later. Each value is worked out
## from the elf's own, remembered on the elf before its first boost, so boosts never
## pile up. Between those times the values are left alone.

## The meta on an elf that holds its own values, as its scene has them.
const OWN_VALUES := &"own_values"

## Says when a part is won. Empty: the one in group "part_offers", whenever it joins.
@export var offers: PartOffers
## The customers the horn is for. Empty: the one in group "customer_spawners",
## whenever it joins.
@export var spawner: CustomerSpawner

## The group "players" when it was last looked at, to notice who's new.
var _in_play: Array[Node] = []


func _ready() -> void:
	# After the whole board is ready: Run may start a new run, which has no parts.
	apply.call_deferred()


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(offers) or not is_instance_valid(spawner):
		_find_nodes()
	var players := get_tree().get_nodes_in_group(&"players")
	for node in players:
		if node is Elf and not _in_play.has(node):
			_boost_elf(node as Elf)
	_in_play = players


## Sets every elf's values and the customers' stay_bonus from the parts the run has
## now. Doing it again changes nothing.
func apply() -> void:
	if not is_inside_tree():
		return
	_find_nodes()
	_in_play = get_tree().get_nodes_in_group(&"players")
	for node in _in_play:
		if node is Elf:
			_boost_elf(node as Elf)
	_boost_spawner()


## Finds the offers and the spawner if they aren't set or are gone, and listens to
## the offers.
func _find_nodes() -> void:
	if not is_instance_valid(offers):
		offers = get_tree().get_first_node_in_group(&"part_offers") as PartOffers
	if offers and not offers.part_won.is_connected(_on_part_won):
		offers.part_won.connect(_on_part_won)
	if not is_instance_valid(spawner):
		spawner = get_tree().get_first_node_in_group(&"customer_spawners") as CustomerSpawner
		_boost_spawner()


func _boost_elf(elf: Elf) -> void:
	if not elf.has_meta(OWN_VALUES):
		elf.set_meta(OWN_VALUES, {
			"walk": elf.walk_speed,
			"carry": elf.carry_speed_scale,
			"throw": elf.free_throw_distance,
		})
	var own: Dictionary = elf.get_meta(OWN_VALUES)
	var walk: float = own["walk"]
	var carry: float = own["carry"]
	var throw: float = own["throw"]
	for part in _parts_won():
		match part.boost:
			CopterPart.Boost.WALK:
				walk *= _amount(part)
			CopterPart.Boost.CARRY:
				carry = maxf(carry, _amount(part))
			CopterPart.Boost.THROW:
				throw += _amount(part)
	elf.walk_speed = walk
	elf.carry_speed_scale = carry
	elf.free_throw_distance = throw


func _boost_spawner() -> void:
	if not is_instance_valid(spawner):
		return
	var bonus := 0.0
	for part in _parts_won():
		if part.boost == CopterPart.Boost.STAY:
			bonus += _amount(part)
	spawner.stay_bonus = bonus


## The parts the run has, fine or scrap.
func _parts_won() -> Array[CopterPart]:
	var won: Array[CopterPart] = []
	for part in CopterBook.book().parts:
		if RunState.part_level(part.id) != RunState.PART_NONE:
			won.append(part)
	return won


## How much [param part] helps, as good as the run has it.
func _amount(part: CopterPart) -> float:
	return part.fine_amount if RunState.part_level(part.id) == RunState.PART_FINE else part.scrap_amount


func _on_part_won(_part: CopterPart, _from: Vector3) -> void:
	apply()
