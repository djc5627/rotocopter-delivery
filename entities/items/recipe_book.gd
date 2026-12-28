class_name RecipeBook
extends Resource
## Every recipe, and the one place that decides what a box's contents make
## (product_of()). A recipe is a DeliveryItem with ingredients.

const BOOK_PATH := "res://data/items/recipe_book.tres"

## Every recipe a box can make.
@export var recipes: Array[DeliveryItem] = []

## The game's book, loaded when first asked for (book()).
static var _book: RecipeBook


## The game's recipe book. Not preloaded: Package uses this script, and
## the book's items must not load in a circle with it.
static func book() -> RecipeBook:
	if _book == null:
		_book = load(BOOK_PATH) as RecipeBook
	return _book


## What a box holding [param contents] makes: one packable item makes itself,
## and exactly a recipe's ingredients, in any order, make that recipe (a lone log
## makes firewood). Null for anything else (nothing, two logs, one item too many).
static func product_of(contents: Array[DeliveryItem]) -> DeliveryItem:
	if contents.is_empty():
		return null
	if contents.size() == 1 and contents[0] and contents[0].packable:
		return contents[0]
	for recipe in book().recipes:
		if _matches(contents, recipe.ingredients):
			return recipe
	return null


## True if both lists hold the same items, the same number of each.
static func _matches(contents: Array[DeliveryItem], ingredients: Array[DeliveryItem]) -> bool:
	if contents.size() != ingredients.size():
		return false
	var left := ingredients.duplicate()
	for item in contents:
		var at := left.find_custom(func(each: DeliveryItem) -> bool: return DeliveryRules.same_item(each, item))
		if at < 0:
			return false
		left.remove_at(at)
	return true
