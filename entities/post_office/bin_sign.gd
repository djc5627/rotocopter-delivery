class_name BinSign
extends Node3D
## The wooden sign on a post behind an ItemBin with a holder: its item's sticker,
## and how many there are. The scene's origin is the bin's, so the sign's place
## behind it is set in the scene.
##
## The post and boards are ToyParts, drawn as one mesh in the game (ToyJoin). The
## sticker and the number are added in code to "Board" as internal children, so
## they get no outline (ElfOutline skips those).

## How far the boards hang crooked, in degrees. Set before it's in the tree.
@export_range(-15.0, 15.0, 0.1) var crooked := 2.0
@export_group("Sticker")
## Width and height of the sticker, in m.
@export_range(0.1, 2.0, 0.01) var sticker_size := 0.7
## Its middle, on the boards.
@export var sticker_at := Vector3(-0.27, 0.03, 0.06)
@export_group("Number")
## The number's middle, on the boards.
@export var number_at := Vector3(0.3, 0.0, 0.05)
## The size of its font, in m.
@export_range(0.05, 2.0, 0.01) var number_size := 0.5
## The most room it has across, in m: a longer number is drawn smaller.
@export_range(0.05, 2.0, 0.01) var number_room := 0.42
@export var number_color := Color(0.96, 0.91, 0.8)
## How solid the number is at 0.
@export_range(0.0, 1.0, 0.05) var faded := 0.4

const FONT_SIZE := 128
const OUTLINE_SIZE := 14
## The sticker draws over the outline of the boards it hangs over the edge of
## (ElfOutline's highest priority is 104).
const STICKER_PRIORITY := 110

var _sticker := MeshInstance3D.new()
var _paper := StandardMaterial3D.new()
var _number := Label3D.new()

@onready var _board: Node3D = $Board


func _init() -> void:
	_sticker.name = "Sticker"
	_sticker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sticker.material_override = _paper
	_sticker.visible = false
	_paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paper.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_paper.render_priority = STICKER_PRIORITY
	_number.name = "Count"
	_number.font_size = FONT_SIZE
	_number.outline_size = OUTLINE_SIZE
	_number.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_number.visible = false


func _ready() -> void:
	_board.rotation_degrees.z = crooked
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * sticker_size
	_sticker.mesh = quad
	_sticker.position = sticker_at
	_number.position = number_at
	_board.add_child(_sticker, false, Node.INTERNAL_MODE_BACK)
	_board.add_child(_number, false, Node.INTERNAL_MODE_BACK)
	ToyJoin.join(self)


func _notification(what: int) -> void:
	# A sign that never got into the tree still owns these.
	if what == NOTIFICATION_PREDELETE:
		for part: Node in [_sticker, _number]:
			if is_instance_valid(part) and part.get_parent() == null:
				part.free()


## Shows [param item]'s sticker, or none for null.
func show_item(item: DeliveryItem) -> void:
	_sticker.visible = item != null
	_paper.albedo_texture = ItemPicture.sticker_for(item.model) if item else null


## Shows [param stock], faded at 0. Negative (bottomless) shows no number.
func show_stock(stock: int) -> void:
	_number.visible = stock >= 0
	_number.text = str(stock)
	_number.modulate = Color(number_color, faded if stock == 0 else 1.0)
	# The outline would show through a faded number.
	_number.outline_modulate = Color(number_color, 0.0 if stock == 0 else 1.0)
	var width := ThemeDB.fallback_font.get_string_size(_number.text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	_number.pixel_size = minf(number_size / FONT_SIZE, number_room / maxf(width, 1.0))


## The number on the sign.
func number() -> Label3D:
	return _number


## The picture on the sign.
func sticker() -> MeshInstance3D:
	return _sticker
