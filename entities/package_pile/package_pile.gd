class_name PackagePile
extends Node3D
## The post office's pile of packages (placeholder: a few stacked greybox
## boxes). It never runs out: take() makes a new package each time.
##
## In group "package_piles", so elves can find it. An empty-handed elf within
## its pickup_range of the pile picks up a package with its action button.

## The package scene take() makes.
@export var package_scene: PackedScene = preload("res://entities/package/package.tscn")

## How many packages have been taken (tests count them).
var taken := 0


func _ready() -> void:
	add_to_group("package_piles")


## A new package, not yet in the tree: the caller adds it where it wants it.
func take() -> Package:
	taken += 1
	return package_scene.instantiate() as Package
