class_name ItemBin
extends Node3D
## A bin of one DeliveryItem along the post office's back wall (placeholder: a
## greybox crate with a copy of its item's model on top). It never runs out:
## take() makes a new unpacked item each time.
##
## In group "item_bins", so elves can find it. An empty-handed elf within its
## pickup_range of the bin takes an unpacked item with its action button
## (Elf._handle_act), nearest wins against counters, shelves, carts and piles.

## The item this bin hands out (and shows on top).
@export var item: DeliveryItem:
	set(value):
		item = value
		if is_node_ready():
			_show_model()
## The package scene take() makes.
@export var package_scene: PackedScene = preload("res://entities/package/package.tscn")
## Lifetime (Package.lifetime) of the items it makes: 0 keeps one lying loose
## until someone picks it up.
@export_range(0.0, 60.0, 0.5) var package_lifetime := 0.0

## How many items have been taken (tests count them).
var taken := 0

@onready var _model_holder: Node3D = $Model


func _ready() -> void:
	add_to_group(&"item_bins")
	_show_model()


## A new unpacked Package of the bin's item, not yet in the tree: the caller
## adds it where it wants it. Null if the bin has no item.
func take() -> Package:
	if item == null or package_scene == null:
		return null
	taken += 1
	var package := package_scene.instantiate() as Package
	package.lifetime = package_lifetime
	package.item = item
	package.packed = false
	return package


## Puts one copy of the item's model on top of the bin (none with no item).
func _show_model() -> void:
	for child in _model_holder.get_children():
		_model_holder.remove_child(child)
		child.queue_free()
	if item and item.model:
		_model_holder.add_child(item.model.instantiate())
