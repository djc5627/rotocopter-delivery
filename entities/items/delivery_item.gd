class_name DeliveryItem
extends Resource
## Something a customer can order: a lamp, a spore jar, a fishbowl. An elf
## fetches it unpacked from its bin, packs it at the table, and delivers the
## box. A Package with this item shows the model (unpacked) or a paper box
## banded in [member color] with a small copy of the model on the lid
## (packed). A big item packs into a bigger box (Package.big_box_scale). An
## item that isn't packable (a log) is only ever carried as it is.

## Short unique name, e.g. &"lamp".
@export var id: StringName = &""
## Shown to players, e.g. "Lamp".
@export var display_name := ""
## The item's colour: its box band, and how it reads at a glance.
@export var color := Color.WHITE
## Packs into a big box: slow to carry, short to throw, too big for a mailbox.
@export var big := false
## Whether a PackingTable takes it. Off for a log.
@export var packable := true
## A small greybox scene of the item, its origin at the bottom middle.
@export var model: PackedScene
