class_name PaperCard
extends Button
## A paper card like the order tickets, for the evening's screens (CardPick, EveningShop):
## one big sticker, a name, a few words and a line of money under them. It has a coloured
## edge, and can have a second one inside it and a tick at its corner.
##
## It never takes the focus: the screens have a cursor of their own. Built in code, so the
## screens size and place it. Set what's exported before it's filled (fill()).

@export var paper_color := Color(1.0, 0.97, 0.9)
@export var ink_color := Color(0.22, 0.17, 0.24)
@export var shadow_color := Color(0.15, 0.12, 0.18, 0.45)
@export_range(0, 64, 1) var edge_width := 10
@export_range(0, 64, 1) var corner_radius := 22
@export_range(16.0, 512.0, 1.0) var picture_size := 270.0
@export_range(8, 128, 1) var name_font_size := 44
@export_range(8, 128, 1) var text_font_size := 32
@export_range(8, 128, 1) var money_font_size := 46

@export_group("Tick")
@export_range(4.0, 128.0, 1.0) var tick_radius := 44.0
@export var badge_color := Color(0.3, 0.68, 0.3)
@export var tick_color := Color(1.0, 1.0, 1.0)

var _paper := StyleBoxFlat.new()
var _inner: Panel
var _money: Label
## Drawn over the card's top right corner.
var _tick: Control


## Builds the card at [param card_size], with [param picture] (a model) as its sticker.
func fill(card_size: Vector2, picture: PackedScene, title: String, words: String) -> void:
	focus_mode = Control.FOCUS_NONE
	size = card_size
	pivot_offset = card_size * 0.5
	_paper.bg_color = paper_color
	_paper.set_border_width_all(edge_width)
	_paper.set_corner_radius_all(corner_radius)
	_paper.shadow_color = shadow_color
	_paper.shadow_size = 10
	_paper.shadow_offset = Vector2(0, 6)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, _paper)
	_inner = Panel.new()
	_inner.name = "InnerEdge"
	_inner.visible = false
	_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inner.position = Vector2.ONE * edge_width
	_inner.size = card_size - Vector2.ONE * edge_width * 2.0
	add_child(_inner)
	var box := VBoxContainer.new()
	box.name = "Box"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.position = Vector2(28.0, 22.0)
	box.size = card_size - box.position * 2.0
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	box.add_child(sticker_rect(picture, picture_size))
	var title_label := _line("Name", name_font_size, ink_color)
	title_label.text = title
	box.add_child(title_label)
	var words_label := _line("Text", text_font_size, ink_color)
	words_label.text = words
	words_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(words_label)
	_money = _line("Money", money_font_size, ink_color)
	_money.visible = false
	box.add_child(_money)
	_tick = Control.new()
	_tick.name = "Tick"
	_tick.visible = false
	_tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tick.position = Vector2(card_size.x - tick_radius * 0.8, tick_radius * 0.8)
	_tick.draw.connect(_draw_tick)
	add_child(_tick)


## The colour of its edge.
func set_edge(color: Color) -> void:
	_paper.border_color = color


## Shows an edge in [param color] inside the other one, or with [param shown] off none.
func set_inner_edge(shown: bool, color := Color.BLACK) -> void:
	_inner.visible = shown
	if not shown or _inner.has_theme_stylebox_override("panel"):
		return
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = color
	line.set_border_width_all(roundi(edge_width * 0.7))
	line.set_corner_radius_all(maxi(corner_radius - edge_width, 0))
	_inner.add_theme_stylebox_override("panel", line)


## The line of money under its words.
func set_money(text: String, color: Color) -> void:
	_money.visible = text != ""
	_money.text = text
	_money.add_theme_color_override("font_color", color)


## A tick at its corner: it's yours.
func set_ticked(ticked: bool) -> void:
	_tick.visible = ticked


func is_ticked() -> bool:
	return _tick.visible


## A picture [param side] wide with the sticker of [param model], or none with null.
static func sticker_rect(model: PackedScene, side: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.custom_minimum_size = Vector2.ONE * side
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if model:
		picture.texture = ItemPicture.sticker_for(model)
	return picture


func _draw_tick() -> void:
	BoxBubbles.draw_tick(_tick, Vector2.ZERO, tick_radius, badge_color, tick_color, tick_radius * 0.22,
			tick_radius * 0.12, paper_color)


func _line(label_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
