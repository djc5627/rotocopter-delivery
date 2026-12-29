extends GameTest
## What a box makes (RecipeBook.product_of) and sealing it (Package.seal): one
## packable item makes itself, exactly a recipe's ingredients in any order make
## the recipe (one log is firewood), and anything else makes nothing, so the box
## won't seal and keeps what's in it. Builds its own boxes; no level.

const BOOK_PATH := "res://data/items/recipe_book.tres"

var lamp := load("res://data/items/lamp.tres") as DeliveryItem
var jar := load("res://data/items/spore_jar.tres") as DeliveryItem
var bowl := load("res://data/items/fishbowl.tres") as DeliveryItem
var wood := load("res://data/items/log.tres") as DeliveryItem
var tank := load("res://data/items/glowing_tank.tres") as DeliveryItem
var firewood := load("res://data/items/firewood.tres") as DeliveryItem
var fish_stump := load("res://data/items/fish_stump.tres") as DeliveryItem
var mushroom_log := load("res://data/items/mushroom_log.tres") as DeliveryItem
var mushroom_pond := load("res://data/items/mushroom_pond.tres") as DeliveryItem
var moonlit_pond := load("res://data/items/moonlit_pond.tres") as DeliveryItem


func run() -> void:
	# Nodes added before the first frame are not ready until it starts.
	await wait_frames(1)
	_book()
	_seals("a fishbowl and a lamp", [bowl, lamp], tank)
	_seals("a lamp and a fishbowl", [lamp, bowl], tank)
	_seals("a spore jar and a log", [jar, wood], mushroom_log)
	_seals("a log and a spore jar", [wood, jar], mushroom_log)
	_seals("a lone log", [wood], firewood)
	_seals("a fishbowl and a log", [bowl, wood], fish_stump)
	_seals("a log and a fishbowl", [wood, bowl], fish_stump)
	for single: DeliveryItem in [lamp, jar, bowl]:
		_seals("one %s" % single.display_name, [single], single)
	check("nothing makes nothing", RecipeBook.product_of([]) == null)
	_refuses("two logs", [wood, wood])
	_refuses("three logs", [wood, wood, wood])
	_refuses("a fish and two logs", [bowl, wood, wood])
	_refuses("two fish", [bowl, bowl])
	_refuses("a tank's items and one lamp more", [bowl, lamp, lamp])
	_refuses("one item from each recipe", [bowl, jar])
	await wait_frames(1)


func _book() -> void:
	var recipes := (load(BOOK_PATH) as RecipeBook).recipes
	check("the book has every recipe", recipes == ([firewood, fish_stump, tank, mushroom_log, mushroom_pond,
			moonlit_pond] as Array[DeliveryItem]), str(recipes))
	for recipe in recipes:
		var parts := 1 if recipe == firewood else 3 if recipe in [mushroom_pond, moonlit_pond] else 2
		check("%s has %d ingredients and a model" % [recipe.display_name, parts],
				recipe.ingredients.size() == parts and recipe.model != null, "%d ingredients" % recipe.ingredients.size())
	for recipe: DeliveryItem in [firewood, fish_stump, mushroom_log]:
		check("%s takes one log" % recipe.display_name, recipe.ingredients.count(wood) == 1,
				"%d logs" % recipe.ingredients.count(wood))
	for single: DeliveryItem in [lamp, jar, bowl, wood]:
		check("%s is no recipe" % single.display_name, single.ingredients.is_empty(),
				"%d ingredients" % single.ingredients.size())
	check("fishbowls and spore jars pay the least", bowl.pay_bonus == 0 and jar.pay_bonus == 0)
	check("firewood pays what a fishbowl does", firewood.pay_bonus == bowl.pay_bonus,
			"$%d, $%d" % [firewood.pay_bonus, bowl.pay_bonus])
	check("a lamp pays more", lamp.pay_bonus > bowl.pay_bonus, "$%d" % lamp.pay_bonus)
	check("a two-part recipe pays more still", [fish_stump, tank, mushroom_log].all(func(recipe: DeliveryItem) -> bool:
			return recipe.pay_bonus > lamp.pay_bonus and recipe.pay_bonus == tank.pay_bonus))
	check("a three-part order pays the most", mushroom_pond.pay_bonus > tank.pay_bonus
			and moonlit_pond.pay_bonus == mushroom_pond.pay_bonus,
			"$%d, $%d" % [mushroom_pond.pay_bonus, moonlit_pond.pay_bonus])


## A box of [param items] makes [param product] and seals into a package of it.
func _seals(label: String, items: Array, product: DeliveryItem) -> void:
	var box := _box_of(items)
	var made := RecipeBook.product_of(box.contents())
	check("%s: makes %s" % [label, product.display_name], made == product, _name(made))
	check("%s: seals into a package" % label, box.seal() and box.is_sealed() and not box.is_pile()
			and box.count == 0 and box.contents().is_empty(), "sealed %s, count %d" % [box.is_sealed(), box.count])
	check("%s: the package's item is %s" % [label, product.display_name], box.item == product, _name(box.item))
	check("%s: it looks like one" % label, not box.get_node("Mesh/Pile").get_child_count() > 0
			and (box.get_node("Mesh/Look") as PackageLook).flap_color == product.color)
	box.free()


## A box of [param items] makes nothing: it won't seal, and keeps them all.
func _refuses(label: String, items: Array) -> void:
	var box := _box_of(items)
	var before := box.contents()
	check("setup: the box holds %s" % label, before.size() == items.size(), "%d items" % before.size())
	var made := RecipeBook.product_of(before)
	check("%s: makes nothing" % label, made == null, _name(made))
	check("%s: won't seal" % label, not box.seal() and box.is_pile() and not box.is_sealed())
	check("%s: keeps what's in it" % label, box.contents() == before,
			"%d items, was %d" % [box.contents().size(), before.size()])
	box.free()


func _box_of(items: Array) -> Package:
	var box := (load("res://entities/package/package.tscn") as PackedScene).instantiate() as Package
	box.pile_up(Array(items, TYPE_OBJECT, &"Resource", DeliveryItem))
	root.add_child(box)
	return box


func _name(item: DeliveryItem) -> String:
	return item.display_name if item else "nothing"
