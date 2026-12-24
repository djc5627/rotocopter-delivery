class_name RunBoosts
extends Node
## Gives the team what the run's copter parts do (RunState.parts, CopterPart.boost):
## every elf walks faster, carries faster or throws further, and the day is longer
## (Day.day_length, from the moment the horn is won).
##
## Set once the whole board is ready, again whenever a part is won
## (PartOffers.part_won), and on any elf or Day that joins later. Each value is worked
## out from the elf's or the day's own, remembered on it before its first boost, so
## boosts never pile up. Between those times the values are left alone. A day that's
## over stays as long as it was.

## The meta that holds an elf's own values, as its scene has them, or a Day's own
## length, as Run set it.
const OWN_VALUES := &"own_values"

## Says when a part is won. Empty: the one in group "part_offers", whenever it joins.
@export var offers: PartOffers
## The day the horn makes longer. Empty: the one in group "days", whenever it joins.
@export var day: Day

## The group "players" when it was last looked at, to notice who's new.
var _in_play: Array[Node] = []


func _ready() -> void:
	# After the whole board is ready: Run may start a new run, which has no parts, and
	# sets the day's own length.
	apply.call_deferred()


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(offers) or not is_instance_valid(day):
		_find_nodes()
	var players := get_tree().get_nodes_in_group(&"players")
	for node in players:
		if node is Elf and not _in_play.has(node):
			_boost_elf(node as Elf)
	_in_play = players


## Sets every elf's values and the day's length from the parts the run has now. Doing
## it again changes nothing.
func apply() -> void:
	if not is_inside_tree():
		return
	_find_nodes()
	_in_play = get_tree().get_nodes_in_group(&"players")
	for node in _in_play:
		if node is Elf:
			_boost_elf(node as Elf)
	_boost_day()


## Finds the offers and the day if they aren't set or are gone, and listens to
## the offers.
func _find_nodes() -> void:
	if not is_instance_valid(offers):
		offers = get_tree().get_first_node_in_group(&"part_offers") as PartOffers
	if offers and not offers.part_won.is_connected(_on_part_won):
		offers.part_won.connect(_on_part_won)
	if not is_instance_valid(day):
		day = get_tree().get_first_node_in_group(&"days") as Day
		_boost_day()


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


func _boost_day() -> void:
	# Over: a horn won in its very last frame counts from tomorrow.
	if not is_instance_valid(day) or day.state == Day.State.OVER:
		return
	if not day.has_meta(OWN_VALUES):
		day.set_meta(OWN_VALUES, day.day_length)
	var length: float = day.get_meta(OWN_VALUES)
	for part in _parts_won():
		if part.boost == CopterPart.Boost.TIME:
			length += _amount(part)
	day.day_length = length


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
