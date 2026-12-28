class_name WeekCard
extends Resource
## A card picked in the evening, which changes the rest of the week (CardDeck has
## which are offered when, RunState which the run has).

## What a card changes.
enum Kind {
	## Opens a place behind the creek, with its own item and recipe.
	PLACE,
	## Customers get a new kind of order.
	ORDER,
	## Every sealed package breaks if it's thrown and lands on the ground.
	FRAGILE,
	## Makes Friday harder, for cash straight away.
	TROUBLE,
}

## Short unique name, and the card's file name in data/cards/: &"beetle_rocks".
@export var id: StringName = &""
@export var kind := Kind.PLACE
## Shown to players: "Beetle rocks".
@export var title := ""
## One short line under the title.
@export var text := ""
## The model on the card's sticker (ItemPicture.sticker_for()).
@export var picture: PackedScene
## The one it has instead in a week at one of these places (CardDeck.PLACES).
@export var place_pictures: Dictionary[StringName, PackedScene] = {}
## Money ($) the run gets when it's picked.
@export_range(0, 500) var cash := 0

@export_group("Place")
## The single item a place brings.
@export var item: DeliveryItem
## The two-part recipe a place brings.
@export var recipe: DeliveryItem
## What stands behind the creek with this place.
@export var corner: PackedScene


## The model on its sticker this week.
func picture_now() -> PackedScene:
	return place_pictures.get(RunState.place(), picture)
