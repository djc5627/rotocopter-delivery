class_name CopterStrip
extends CanvasLayer
## The copter's four parts in the pause menu, two by two left of its rows: faded until the
## run has them (RunState.parts), and each good one with its title under it ("Hold to
## lob"). On dark wood with an edge in the copter's gold. Hidden in play
## (PauseMenu.paused_changed).
##
## A part is shown as good as it is on the board's Copter (Copter.shown_level()): one won
## lights up as it lands there, not while it's still flying, and a scrap one keeps
## its scrap picture until then. With no copter on the board it does as it's won.
##
## Built in code. Sizes are in pixels at the 1152x648 base size. It never catches mouse
## or touch input.

@export_group("Place")
## Pixels from its bottom down to the middle of the screen.
@export_range(0.0, 200.0, 1.0) var middle_gap := 7.0

@export_group("Look")
## Width and height of a part, and pixels between two.
@export_range(8.0, 128.0, 1.0) var part_size := 60.0
@export_range(0.0, 32.0, 1.0) var gap := 6.0
## Room across for a part's title, which goes on two lines if it's longer.
@export_range(8.0, 256.0, 1.0) var title_width := 112.0
@export_range(8, 64, 1) var title_font_size := 18
@export var title_color := Color(1.0, 0.97, 0.9)
@export_range(0, 64, 1) var title_outline_size := 6
## Space between the edge and the parts, in pixels.
@export_range(0.0, 32.0, 1.0) var padding := 5.0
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
var _card: PanelContainer
## Each part's id to its picture.
var _pictures: Dictionary[StringName, TextureRect] = {}
## Each part's id to its title's label, hidden while it has none.
var _titles: Dictionary[StringName, Label] = {}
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
		var part := CopterBook.book().part(id)
		_pictures[id].texture = _texture(part, level)
		_pictures[id].modulate = Color.WHITE if level != RunState.PART_NONE else missing_color
		_titles[id].text = _title(part) if level == RunState.PART_FINE else ""
		_titles[id].visible = _titles[id].text != ""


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


## What it says under the part [param id], or "" (for tests).
func part_title(id: StringName) -> String:
	return _titles[id].text


## Its screen rect (for tests).
func strip_rect() -> Rect2:
	return Rect2(_card.position, _card.size)


func _texture(part: CopterPart, level: int) -> Texture2D:
	return ItemPicture.sticker_for(part.model_at(level, RunState.versions.get(part.id, &"")))


## What a good [param part] is called: as the version won, if it has one.
func _title(part: CopterPart) -> String:
	var version := part.version(RunState.versions.get(part.id, &""))
	return version.title if version else part.display_name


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


## Sizes the card to what's in it and puts it in its place.
func _place() -> void:
	var middle := PauseMenu.beside_rows(_menu, get_viewport())
	_card.size = _card.get_combined_minimum_size()
	_card.position = middle - Vector2(_card.size.x * 0.5, _card.size.y + middle_gap)


func _build() -> void:
	_card = PanelContainer.new()
	_card.name = "Card"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override(&"panel", _panel_style())
	# A title that takes a second line makes it taller.
	_card.minimum_size_changed.connect(_place)
	add_child(_card)
	var grid := GridContainer.new()
	grid.name = "Parts"
	grid.columns = 2
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override(&"h_separation", roundi(gap))
	grid.add_theme_constant_override(&"v_separation", roundi(gap))
	_card.add_child(grid)
	for part in CopterBook.book().parts:
		grid.add_child(_make_part(part))


## One part's picture, with its title under it.
func _make_part(part: CopterPart) -> Control:
	var cell := VBoxContainer.new()
	cell.name = String(part.id).to_pascal_case()
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_theme_constant_override(&"separation", 0)
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture = _texture(part, RunState.PART_NONE)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(title_width, part_size)
	picture.modulate = missing_color
	cell.add_child(picture)
	var title := Label.new()
	title.name = "Title"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.custom_minimum_size.x = title_width
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD
	title.add_theme_font_size_override(&"font_size", title_font_size)
	title.add_theme_color_override(&"font_color", title_color)
	title.add_theme_color_override(&"font_outline_color", outline_color)
	title.add_theme_constant_override(&"outline_size", title_outline_size)
	title.add_theme_constant_override(&"line_spacing", -4)
	title.visible = false
	cell.add_child(title)
	_pictures[part.id] = picture
	_titles[part.id] = title
	_levels[part.id] = RunState.PART_NONE
	return cell


## Dark wood with a gold edge, and a dark line round that.
func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = back_color
	style.border_color = edge_color
	style.set_border_width_all(edge_width)
	style.set_corner_radius_all(corner_radius)
	style.set_content_margin_all(edge_width + padding)
	style.shadow_color = outline_color
	style.shadow_size = outline_width
	return style
