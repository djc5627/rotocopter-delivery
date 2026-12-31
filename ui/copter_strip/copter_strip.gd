class_name CopterStrip
extends CanvasLayer
## The copter's four parts in the pause menu, left of its rows and just above the gold
## PartTicket: faded until the run has them (RunState.parts). On dark wood with an edge in
## the copter's gold. Hidden in play (PauseMenu.paused_changed).
##
## A part is shown as good as it is on the board's Copter (Copter.shown_level()): one won
## lights up as it lands there, not while it's still flying, and a scrap one keeps
## its scrap picture until then. With no copter on the board it does as it's won.
##
## Built in code. Sizes are in pixels at the 1152x648 base size. It never catches mouse
## or touch input.

@export_group("Place")
## Pixels from its bottom down to the middle of the screen. The PartTicket starts as far below.
@export_range(0.0, 200.0, 1.0) var middle_gap := 7.0

@export_group("Look")
## Width and height of a part, and pixels between two.
@export_range(8.0, 128.0, 1.0) var part_size := 42.0
@export_range(0.0, 32.0, 1.0) var gap := 1.0
## Space between the edge and the parts, in pixels.
@export_range(0.0, 32.0, 1.0) var padding := 2.0
## Width of the gold edge, and of the dark line round it, in pixels.
@export_range(0, 20, 1) var edge_width := 2
@export_range(0, 20, 1) var outline_width := 2
@export_range(0, 32, 1) var corner_radius := 9
@export var edge_color := CopterBook.GOLD
@export var outline_color := Color(0.15, 0.12, 0.18)
@export var back_color := Color(0.33, 0.22, 0.17)
## What a part the run doesn't have is drawn in.
@export var missing_color := Color(0.85, 0.83, 0.95, 0.6)

var _menu: PauseMenu
var _card: Control
## Each part's id to its picture.
var _pictures: Dictionary[StringName, TextureRect] = {}
## How good each part's picture shows it (RunState.part_level()): over PART_NONE it's lit.
var _levels: Dictionary[StringName, int] = {}


func _ready() -> void:
	# Over the menu.
	layer = 21
	visible = false
	_follow_menu.call_deferred()
	_build()
	get_viewport().size_changed.connect(_place)
	_place()


func _process(_delta: float) -> void:
	var copter := get_tree().get_first_node_in_group(Copter.GROUP) as Copter
	for id in _pictures:
		var level := copter.shown_level(id) if copter else RunState.part_level(id)
		if level == _levels[id]:
			continue
		_levels[id] = level
		_pictures[id].texture = _texture(CopterBook.book().part(id), level)
		_pictures[id].modulate = Color.WHITE if level != RunState.PART_NONE else missing_color


## The parts lit, in the book's order (for tests).
func lit_parts() -> Array[StringName]:
	var lit: Array[StringName] = []
	for id in _pictures:
		if _levels[id] != RunState.PART_NONE:
			lit.append(id)
	return lit


## The picture of the part [param id] (for tests).
func part_picture(id: StringName) -> Texture2D:
	return _pictures[id].texture


## Its screen rect (for tests).
func strip_rect() -> Rect2:
	return Rect2(_card.position, _card.size)


func _texture(part: CopterPart, level: int) -> Texture2D:
	return ItemPicture.sticker_for(part.model_at(level, RunState.versions.get(part.id, &"")))


## Deferred: the menu may be ready after this.
func _follow_menu() -> void:
	_menu = PauseMenu.find(get_tree()) if is_inside_tree() else null
	if _menu:
		_menu.paused_changed.connect(_show_paused)
		_show_paused(_menu.is_paused())


func _show_paused(paused: bool) -> void:
	visible = paused
	if paused:
		_place()


func _place() -> void:
	var middle := PauseMenu.beside_rows(_menu, get_viewport())
	_card.position = middle - Vector2(_card.size.x * 0.5, _card.size.y + middle_gap)


func _build() -> void:
	var parts := CopterBook.book().parts
	var inside := outline_width + edge_width + padding
	_card = Control.new()
	_card.name = "Card"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.size = Vector2(parts.size() * part_size + (parts.size() - 1) * gap, part_size) \
			+ Vector2.ONE * inside * 2.0
	add_child(_card)
	_add_panel("Outline", 0, outline_color, 0, outline_color)
	_add_panel("Back", outline_width, back_color, edge_width, edge_color)
	for i in parts.size():
		var picture := TextureRect.new()
		picture.name = String(parts[i].id).to_pascal_case()
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.texture = _texture(parts[i], RunState.PART_NONE)
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.position = Vector2(inside + i * (part_size + gap), inside)
		picture.size = Vector2.ONE * part_size
		picture.modulate = missing_color
		_card.add_child(picture)
		_pictures[parts[i].id] = picture
		_levels[parts[i].id] = RunState.PART_NONE
		# Drawn now, so it's ready when the day's results show it.
		_texture(parts[i], RunState.PART_SCRAP)


## A rounded panel [param inset] pixels in from the card's edge.
func _add_panel(panel_name: String, inset: int, color: Color, border: int, border_color: Color) -> void:
	var panel := Panel.new()
	panel.name = panel_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = Vector2.ONE * inset
	panel.size = _card.size - Vector2.ONE * inset * 2.0
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border_color
	style.set_border_width_all(border)
	style.set_corner_radius_all(maxi(corner_radius - inset, 0))
	panel.add_theme_stylebox_override(&"panel", style)
	_card.add_child(panel)
