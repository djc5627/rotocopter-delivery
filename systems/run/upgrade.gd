class_name Upgrade
extends Resource
## Something the evening's shop sells for the rest of the week (Shop has what's offered
## when, RunState.upgrades what the run owns, and RunBoosts what each one changes).

## Short unique name, and its file name in data/upgrades/: &"sharp_axe".
@export var id: StringName = &""
## Shown to players: "Sharp axe".
@export var title := ""
## A few words under the title: "Trees fall faster."
@export var text := ""
## In dollars.
@export_range(0, 500) var price := 60
## How much it changes: what the numbers it works on are multiplied by, or for the extra
## heart how many more (RunBoosts).
@export_range(0.0, 10.0, 0.001) var amount := 1.0
## The model on its sticker (ItemPicture.sticker_for()).
@export var picture: PackedScene
## The only place it does anything in (CardDeck.PLACES), or "" for any.
@export var place: StringName = &""
