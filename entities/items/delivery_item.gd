class_name DeliveryItem
extends Resource
## Something a customer can order: a lamp, a spore jar, a fishbowl. An elf
## gathers it, brings it to its bin at the post office, seals one into a package
## at the packing table and delivers that. A Package with this item shows the model (loose, or standing in
## an open box) or a paper box banded in [member color] with a small copy of the
## model on the lid (sealed). A big item seals into a bigger box
## (Package.big_box_scale). An item that isn't packable (a log) never seals into a
## package of itself, but it can be an ingredient: alone it makes firewood.
##
## An item with ingredients is a recipe: nobody gathers it, a box holding exactly
## those items seals into it (RecipeBook.product_of()). Firewood is one too, from a
## single log, though customers order it like a single item (DayDemand.open_items()).

## Short unique name, e.g. &"lamp".
@export var id: StringName = &""
## Shown to players, e.g. "Lamp".
@export var display_name := ""
## Several of them, as in the middle of a sentence: "firewood". Empty: display_name with
## an "s" (plural()).
@export var plural_name := ""
## The item's colour: its box band, and how it reads at a glance.
@export var color := Color.WHITE
## Packs into a big box: slow to carry, short to throw, too big for a mailbox.
## No item is one for now.
@export var big := false
## Whether one alone seals into a package of itself. Off for a log, which seals into
## firewood instead (RecipeBook.product_of()).
@export var packable := true
## A small greybox scene of the item, its origin at the bottom middle.
@export var model: PackedScene
## What goes in a box to make it, in any order. Empty for a single item.
@export var ingredients: Array[DeliveryItem] = []
## Extra dollars it pays on top of a delivery's own money, however it's delivered
## (Deliveries).
@export var pay_bonus := 0
## A customer who orders it takes any sealed package ("Surprise me!") and pays for each
## thing in it (Deliveries.surprise_bonus). It's only ever an order: nothing makes one.
@export var takes_any := false


## Several of them, as in the middle of a sentence: "spore jars".
func plural() -> String:
	return plural_name if plural_name != "" else display_name.to_lower() + "s"
