class_name ItemHolder
extends Node3D
## What an ItemBin keeps its items in (ItemBin.holder): the root of a scene of
## ToyParts, such as a crate or a basket. Any holder can hold any item.
##
## The rim parts have takes_color, and take the item's colour. Each Marker3D
## under the child "Places" is where one of the item's models stands, bottom
## middle, turned as the marker is. They fill up in order, one per item, and
## then it stays full.
##
## Call hold() once, before it's in the tree: the parts are then drawn as one
## mesh (ToyJoin) and can't be recoloured. For another item, make a new one.

## How big a model is shown: as big as fits in this (m), along the model's own
## axes and before its place turns it. 0 is no limit that way.
@export var model_space := Vector3(0.34, 0.0, 0.34)

var _models: Array[Node3D] = []
## How high each model reaches over the holder's origin.
var _tops: Array[float] = []
var _bounds := AABB()


## Takes on [param item]'s colour and stands its model in every place, none of
## them shown until show_stock().
func hold(item: DeliveryItem) -> void:
	if item:
		ToyPart.tint(self, item.color)
	# Before the models are in, so they aren't joined to it.
	var joined := ToyJoin.join(self)
	_bounds = joined.mesh.get_aabb() if joined else AABB()
	if item == null or item.model == null:
		return
	for place in find_children("*", "Marker3D", true, false):
		_stand(item.model.instantiate() as Node3D, place as Marker3D)


## Shows [param stock] models, or as many as there are places for. Negative
## (bottomless) is full.
func show_stock(stock: int) -> void:
	for i in _models.size():
		_models[i].visible = stock < 0 or i < stock


## The models, in the order they're shown.
func models() -> Array[Node3D]:
	return _models


## The box round the holder itself, without what's in it.
func bounds() -> AABB:
	return _bounds


## How high the holder and the models shown in it reach (m over its origin).
func top() -> float:
	var highest := _bounds.end.y
	for i in _models.size():
		if _models[i].visible:
			highest = maxf(highest, _tops[i])
	return highest


## How high it reaches when it's full.
func full_top() -> float:
	return _tops.reduce(func(highest: float, each: float) -> float: return maxf(highest, each), _bounds.end.y)


## Puts [param model] in [param place], sized to model_space.
func _stand(model: Node3D, place: Marker3D) -> void:
	var size := ItemPicture._bounds(model, Transform3D.IDENTITY).size
	var fit := INF
	for axis in 3:
		if model_space[axis] > 0.0 and size[axis] > 0.0:
			fit = minf(fit, model_space[axis] / size[axis])
	if is_finite(fit):
		model.scale *= fit
	model.visible = false
	place.add_child(model)
	_models.append(model)
	var at := place.transform
	var parent := place.get_parent() as Node3D
	while parent and parent != self:
		at = parent.transform * at
		parent = parent.get_parent() as Node3D
	_tops.append(ItemPicture._bounds(model, at).end.y)
