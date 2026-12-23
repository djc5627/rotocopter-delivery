extends GameTest
## Deliveries scores the pests (group "pests", watched like the thieves):
## a shove (knocked_down, by_throw false) is "pest", with no popup;
## a throw (by_throw true) is "pest_bonk", "Bonk!" in the thief's green; a box
## eaten (ate) is "eaten", "Eaten!" in the stolen red. All three are worth $0,
## so the popups have no money line.
## A package bouncing off a pest's BonkZone on a waiting customer's lawn is
## never graded as a landing (Deliveries._on_landed), while the same
## landing with no pest in the way is "lawn". Builds a small world: a floor,
## one home with a customer on its doorstep, a Deliveries and a pest.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"

var world: Node3D
var deliveries: Deliveries
var results: Array[String] = []


func run() -> void:
	await _build_world()
	await _scores()
	await _bounce_off()


func _scores() -> void:
	var pest: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	world.add_child(pest)
	pest.global_position = Vector3(0, 0, 20)
	await wait_frames(3)
	check("the pest is watched", pest.knocked_down.is_connected(deliveries._on_pest_knocked_down)
			and pest.ate.is_connected(deliveries._on_pest_ate))

	var shove: int = deliveries.points.pest
	pest.knocked_down.emit(pest.global_position, false)
	check("a shove scores \"pest\" once", results == ["pest"] and deliveries.score == shove,
			"%s, score %d" % [results, deliveries.score])
	check("shove is $0", shove == 0, "$%d" % shove)
	check("shove pops nothing", _popups() == 0 and deliveries.last_popup_text.is_empty(),
			"%d popups, \"%s\"" % [_popups(), deliveries.last_popup_text])

	results.clear()
	var bonk: int = deliveries.points.pest_bonk
	pest.knocked_down.emit(pest.global_position, true)
	check("a throw scores \"pest_bonk\" once", results == ["pest_bonk"] and deliveries.score == shove + bonk,
			"%s, score %d" % [results, deliveries.score])
	check("throw is $0", bonk == 0, "$%d" % bonk)
	check("setup: a throw does pop one", _popups() == 1, "%d popups" % _popups())
	check("throw pops just \"Bonk!\"", deliveries.last_popup_text == "Bonk!" and not _has_money_line(),
			deliveries.last_popup_text)

	results.clear()
	pest.ate.emit(pest.global_position, null)
	check("an eaten box is \"eaten\", worth nothing", results == ["eaten"] and deliveries.score == shove + bonk,
			"%s, score %d" % [results, deliveries.score])
	check("eaten pops \"Eaten!\" with no number", deliveries.last_popup_text == "Eaten!",
			deliveries.last_popup_text)

	check("Bonk! is the thief's green, Eaten! the stolen red",
			deliveries.popup_colors.pest_bonk == deliveries.popup_colors.thief
			and deliveries.popup_colors.eaten == deliveries.popup_colors.stolen,
			"%s, %s" % [deliveries.popup_colors.pest_bonk, deliveries.popup_colors.eaten])
	pest.queue_free()
	await wait_frames(2)


## A package for the home lands on its lawn: through a pest's BonkZone it's
## nothing; with no pest in the way it's "lawn" (so the first check can fail).
func _bounce_off() -> void:
	var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
	world.add_child(home)
	var customer: Character = (load(CHARACTER_SCENE) as PackedScene).instantiate()
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	home.customer = customer
	var lawn := home.get_lawn_zone().global_position
	var pest: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	world.add_child(pest)
	pest.global_position = Vector3(lawn.x, 0, lawn.z)
	await wait_frames(3)
	check("the customer waits", customer.wants_package())

	results.clear()
	var package := _package(home, lawn)
	var bonk_zone := pest.get_node("BonkZone")
	check("the BonkZone reads as the pest", Pest.from_collider(bonk_zone) == pest)
	deliveries._on_landed(lawn, bonk_zone, package, {})
	await wait_frames(2)
	check("bouncing off a pest on the lawn isn't graded", results.is_empty() and customer.wants_package(),
			"%s" % [results])

	# The control: the same landing with nothing in the way.
	pest.queue_free()
	await wait_frames(2)
	deliveries._on_landed(lawn, null, package, {})
	await wait_frames(2)
	check("the same landing with no pest is \"lawn\"", results == ["lawn"], "%s" % [results])


func _popups() -> int:
	return deliveries.get_children().filter(func(node: Node) -> bool: return node is Label3D).size()


## Whether the newest popup has a money line under its word.
func _has_money_line() -> bool:
	var newest: Label3D = null
	for child in deliveries.get_children():
		if child is Label3D:
			newest = child
	return newest == null or newest.get_node_or_null("Points") != null


func _package(home: Home, at: Vector3) -> Package:
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	package.address = home
	world.add_child(package)
	package.global_position = at + Vector3.UP * 0.3
	package.release()
	return package


func _build_world() -> void:
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	deliveries = Deliveries.new()
	deliveries.delivered.connect(func(result: String, _h: Home, _at: Vector3) -> void:
		results.append(result))
	world.add_child(deliveries)
	await wait_frames(3)
