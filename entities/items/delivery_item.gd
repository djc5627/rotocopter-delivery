class_name DeliveryItem
extends Resource
## Something a customer can order: a lamp, a spore jar, a fishbowl. An elf
## gathers it, puts it in a box, seals the box at the packing table and delivers
## the package. A Package with this item shows the model (loose, or standing in
## an open box) or a paper box banded in [member color] with a small copy of the
## model on the lid (sealed). A big item seals into a bigger box
## (Package.big_box_scale). An item that isn't packable (a log) is what boxes
## are made of: the table turns it into one, and never seals one inside.

## Short unique name, e.g. &"lamp".
@export var id: StringName = &""
## Shown to players, e.g. "Lamp".
@export var display_name := ""
## The item's colour: its box band, and how it reads at a glance.
@export var color := Color.WHITE
## Packs into a big box: slow to carry, short to throw, too big for a mailbox.
@export var big := false
## Whether it can be sealed into a package. Off for a log, which a
## PackingTable makes into a box instead.
@export var packable := true
## A small greybox scene of the item, its origin at the bottom middle.
@export var model: PackedScene
