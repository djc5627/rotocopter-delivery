class_name RecipeBoard
extends Node3D
## The crooked plank board on two posts that says what goes in each of the week's
## recipes: a row per recipe in the RecipeBook that's open today (RunState.is_open(), so
## all of them with no run going), its sticker, then "=" and its ingredients' stickers.
## Each recipe adds a row, and the board grows to fit up to most_rows. With more than
## that, or one of three ingredients, everything on it is drawn smaller.
##
## It leans back to face the board's camera. The wood is ToyParts, drawn as one
## mesh in the game (ToyJoin). The stickers and signs are internal children of
## "Board", so nothing outlines them. Its body (a StaticBody3D on the world layer)
## is as wide as the planks, so nothing gets lost behind it.

## Width and height of each sticker, in m.
@export_range(0.1, 2.0, 0.01) var sticker_size := 0.68
## Height of a recipe's row, which is one plank, in m.
@export_range(0.1, 2.0, 0.01) var row_height := 0.68
## The board is never taller than this many rows of row_height.
@export_range(1.0, 10.0, 0.1) var most_rows := 2.5
## How much a sticker may stick out of a row that's been made lower.
@export_range(1.0, 2.0, 0.01) var sticker_overlap := 1.18
## Width of the planks, in m.
@export_range(0.5, 5.0, 0.01) var board_width := 2.1
## Middle of the recipe's sticker and of its first ingredient's, across the board,
## and how far apart the ingredients are, in m.
@export var recipe_at := -0.7
@export var first_ingredient_at := 0.12
@export var ingredient_spacing := 0.6
## Middle of the "=", across the board, in m, and how tall it is.
@export var equals_at := -0.29
@export_range(0.05, 1.0, 0.01) var equals_size := 0.5
@export var equals_color := Color(0.96, 0.91, 0.8)
## How far the board leans back from upright, in degrees.
@export_range(0.0, 80.0, 1.0) var lean_back := 40.0
## How far it hangs crooked, in degrees.
@export_range(-15.0, 15.0, 0.1) var crooked := -2.0
## How high its bottom edge is, in m.
@export_range(0.0, 2.0, 0.01) var bottom_height := 0.42
## Depth and height of what blocks the way, in m.
@export var body_depth := 0.45
@export var body_height := 1.0

const PLANK := Color(0.44, 0.3, 0.2)
const POST := Color(0.47, 0.32, 0.21)
const NAIL := Color(0.62, 0.62, 0.64)
const THICKNESS := 0.08
const POST_RADIUS := 0.09
## How far each post is in from the end of the planks, in m.
const POST_INSET := 0.3
const FONT_SIZE := 128

var _rows: Array[Array] = []
## A row's height as built (m), and how big what's on it is, as a share.
var _row_height := 0.0
var _share := 1.0

@onready var _board: Node3D = $Board
@onready var _shape: CollisionShape3D = $Body/Shape


func _ready() -> void:
	# Once the board's Run is ready too: it starts a new run after this.
	_build.call_deferred()


func _build() -> void:
	var recipes := RecipeBook.book().recipes.filter(RunState.is_open)
	_row_height = minf(row_height, row_height * most_rows / maxi(recipes.size(), 1))
	_share = minf(_row_height * sticker_overlap / sticker_size, 1.0)
	var most := 0
	for recipe: DeliveryItem in recipes:
		most = maxi(most, recipe.ingredients.size())
	# As far past the last ingredient as the recipe's sticker is from the left.
	var across := board_width * 0.5 + first_ingredient_at + (most - 1) * ingredient_spacing + board_width * 0.5 + recipe_at
	_share = minf(_share, board_width / across)
	var tall := recipes.size() * _row_height
	var lean := deg_to_rad(lean_back)
	_board.position = Vector3(0.0, bottom_height, 0.0)
	_board.rotation = Vector3(-lean, 0.0, deg_to_rad(crooked))
	var box := BoxShape3D.new()
	box.size = Vector3(board_width, body_height, body_depth)
	_shape.shape = box
	_shape.position = Vector3(0.0, body_height * 0.5, -sin(lean) * tall * 0.4)
	for side: int in [-1, 1]:
		_add_post(side, tall, lean)
	for i in recipes.size():
		_add_row(recipes[i], i, (recipes.size() - i - 0.5) * _row_height)
	ToyJoin.join(self)


## The stickers on each row, top to bottom: the recipe's, then its ingredients'.
func rows() -> Array[Array]:
	return _rows


## One plank with [param recipe] on it, its middle [param up] the board (m).
func _add_row(recipe: DeliveryItem, i: int, up: float) -> void:
	var tilt := RoughWood.crooked(i, 1) * 1.2
	var shift := RoughWood.crooked(i, 3) * 0.04
	_board.add_child(ToyPart.box(Vector3(board_width + RoughWood.crooked(i, 2) * 0.06, _row_height - 0.02, THICKNESS),
			PLANK.lightened(0.06) if i % 2 == 0 else PLANK.darkened(0.06), Vector3(shift, up, 0.0),
			Vector3(0.0, 0.0, tilt), 0.035, 0.1))
	for side: int in [-1, 1]:
		var nail := ToyPart.ball(0.035, NAIL, Vector3(side * (board_width * 0.5 - 0.07), up + _row_height * 0.32,
				THICKNESS * 0.5), Vector3(1.0, 1.0, 0.5), 0.0)
		nail.segments = 10
		_board.add_child(nail)
	var stickers: Array[MeshInstance3D] = [_add_sticker(recipe, Vector2(_across(recipe_at), up))]
	_add_equals(Vector2(_across(equals_at), up))
	for j in recipe.ingredients.size():
		stickers.append(_add_sticker(recipe.ingredients[j],
				Vector2(_across(first_ingredient_at + j * ingredient_spacing), up)))
	_rows.append(stickers)


## Where [param at] across the board (m) is with everything on it drawn smaller: as much
## nearer its left edge.
func _across(at: float) -> float:
	return (at + board_width * 0.5) * _share - board_width * 0.5


func _add_sticker(item: DeliveryItem, at: Vector2) -> MeshInstance3D:
	var sticker := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * sticker_size * _share
	sticker.mesh = quad
	sticker.material_override = PackageLook.sticker_material(ItemPicture.sticker_for(item.model))
	sticker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sticker.position = Vector3(at.x, at.y, THICKNESS * 0.5 + 0.02)
	_board.add_child(sticker, false, Node.INTERNAL_MODE_BACK)
	return sticker


func _add_equals(at: Vector2) -> void:
	var label := Label3D.new()
	label.text = "="
	label.font_size = FONT_SIZE
	label.outline_size = 14
	label.pixel_size = equals_size * _share / FONT_SIZE
	label.modulate = equals_color
	label.outline_modulate = equals_color
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.position = Vector3(at.x, at.y, THICKNESS * 0.5 + 0.02)
	_board.add_child(label, false, Node.INTERNAL_MODE_BACK)


## A post behind the board, up to near its top edge.
func _add_post(side: int, tall: float, lean: float) -> void:
	var up := tall * 0.85
	var top := bottom_height + cos(lean) * up
	var post := ToyPart.lathe(PackedVector2Array([Vector2(POST_RADIUS * 1.25, 0.0), Vector2(POST_RADIUS, 0.2),
			Vector2(POST_RADIUS * 0.9, top)]), POST,
			Vector3(side * (board_width * 0.5 - POST_INSET), 0.0, -sin(lean) * up - POST_RADIUS),
			Vector3(0.0, 40.0 * side, 2.0 * side), 0.3, 16, 0.05, 5)
	add_child(post)
