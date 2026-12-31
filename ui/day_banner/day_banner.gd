class_name DayBanner
extends CanvasLayer
## The big words in the middle of the screen for a Day: the countdown ("3", "2", "1",
## one a second), "Go!" for the day's go_time as it starts, then nothing until the day
## ends: "Day done!" (warm) if it was passed or, cool and dull, "Not enough!" if it was
## lost, or "Too many went home!" if that's what lost it (Day.too_many_missed()), shown
## until results_due. Built in code, big and outlined so it reads from the
## couch.
##
## Each new word pops in.
##
## With a Run wired (run), the day's name ("Monday") shows on a smaller
## line above the count while counting down and during "Go!", and hides after. Under the
## count the day's favourite item (Run.todays_favourite()) shows as a big sticker, with
## "Lots of lamps today!". With no run neither shows.
##
## A countdown longer than Day.COUNT_FROM (Monday's) opens with what the run is about
## instead of a count and the favourite: "Fix up the copter by Friday!" (the run's last day)
## over the copter's four parts. At COUNT_FROM the count and the favourite take over.

@export var day: Day
## The run whose day name shows above the count; without one, no name.
@export var run: Run

@export_group("Look")
@export var count_color := Color(1.0, 0.97, 0.9)
@export var go_color := Color(0.55, 1.0, 0.5)
@export var done_color := Color(1.0, 0.85, 0.3)
## "Not enough!" and "Too many went home!", on a lost day.
@export var lost_color := Color(0.62, 0.7, 0.82)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export_range(8, 256, 1) var font_size := 120
## Size of "Too many went home!", which is too long for font_size.
@export_range(8, 256, 1) var too_many_font_size := 92
## Size of the day's name above the count.
@export_range(8, 256, 1) var day_name_font_size := 64
## Size of "Lots of lamps today!", and width of the sticker beside it, in pixels.
@export_range(8, 128, 1) var favourite_font_size := 44
@export_range(16, 512, 1) var favourite_size := 132
## Size of "Fix up the copter by Friday!", and width of the parts under it, in pixels.
@export_range(8, 256, 1) var goal_font_size := 68
@export_range(16, 256, 1) var goal_part_size := 124
@export_range(0, 64, 1) var outline_size := 24
## Scale a new word pops in from.
@export_range(1.0, 3.0, 0.05) var pop_scale := 1.4
## Seconds the pop takes to settle.
@export_range(0.01, 1.0, 0.01) var pop_time := 0.25

var _label: Label
## The day's name above the count.
var _name_label: Label
## The favourite's sticker and words, under the count.
var _favourite_row: HBoxContainer
var _favourite_picture: TextureRect
var _favourite_label: Label
## The copter's four parts, under "Fix up the copter by Friday!".
var _goal_row: HBoxContainer
var _tween: Tween
## Seconds "Go!" still shows (negative: not showing).
var _go_left := -1.0
## The end words while they show ("" before the end and after results_due).
var _end_text := ""
var _end_color := Color.WHITE
var _end_font_size := 0


func _ready() -> void:
	_label = Label.new()
	_label.name = "Banner"
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_outline_color", outline_color)
	_label.add_theme_constant_override("outline_size", outline_size)
	_label.visible = false
	_label.resized.connect(func() -> void: _label.pivot_offset = _label.size * 0.5)
	add_child(_label)
	# Not a child of _label, so the count's pop doesn't scale it. Its bottom
	# sits just above the count's top.
	_name_label = Label.new()
	_name_label.name = "DayName"
	_name_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name_label.anchor_bottom = 0.5
	_name_label.offset_bottom = -font_size * 0.6
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.add_theme_font_size_override("font_size", day_name_font_size)
	_name_label.add_theme_color_override("font_color", count_color)
	_name_label.add_theme_color_override("font_outline_color", outline_color)
	_name_label.add_theme_constant_override("outline_size", outline_size)
	_name_label.visible = false
	add_child(_name_label)
	_build_favourite()
	_build_goal()
	if day:
		day.day_started.connect(_on_day_started)
		day.day_ended.connect(_on_day_ended)
		day.results_due.connect(_on_results_due)
	_refresh()


func _process(delta: float) -> void:
	if _go_left >= 0.0:
		_go_left -= delta
	_refresh()


## The banner's text while it shows, else "" (for tests).
func banner_text() -> String:
	return _label.text if _label and _label.visible else ""


## The day's name above the count while it shows, else "" (for tests).
func day_name_text() -> String:
	return _name_label.text if _name_label and _name_label.visible else ""


## "Lots of lamps today!" while it shows, else "" (for tests).
func favourite_text() -> String:
	return _favourite_label.text if _favourite_row.visible else ""


## The favourite's sticker while it shows, else null (for tests).
func favourite_picture() -> Texture2D:
	return _favourite_picture.texture if _favourite_row.visible else null


## Whether the copter's parts show, under what the run is about (for tests).
func is_goal_showing() -> bool:
	return _goal_row.visible


func _refresh() -> void:
	var text := ""
	var color := count_color
	var text_size := font_size
	var show_name := false
	var show_goal := false
	if not day:
		pass
	elif _end_text != "":
		text = _end_text
		color = _end_color
		text_size = _end_font_size
	elif day.state == Day.State.COUNTDOWN:
		show_name = true
		var left := ceili(day.countdown_left())
		if left > Day.COUNT_FROM and run and run.last_day_name() != "":
			show_goal = true
			text_size = goal_font_size
			text = "Fix up the copter by %s!" % run.last_day_name()
		elif left > 0:
			text = str(left)
	elif day.state == Day.State.RUNNING and _go_left > 0.0:
		show_name = true
		text = "Go!"
		color = go_color
	_label.add_theme_font_size_override("font_size", text_size)
	_show(text, color)
	_goal_row.visible = show_goal
	# Read every frame: the Run's _ready may come after this one's.
	var day_name := run.day_name() if run and show_name else ""
	_name_label.text = day_name
	_name_label.visible = day_name != ""
	_show_favourite(run.todays_favourite() if run and show_name and not show_goal else null)


## Shows [param item] as the day's favourite, or nothing for null.
func _show_favourite(item: DeliveryItem) -> void:
	_favourite_row.visible = item != null
	if item == null:
		return
	_favourite_picture.texture = ItemPicture.sticker_for(item.model)
	_favourite_label.text = "Lots of %s today!" % item.plural()


func _build_favourite() -> void:
	_favourite_row = _add_row("Favourite", favourite_size, 4)
	_favourite_picture = _add_picture(_favourite_row, favourite_size)
	_favourite_label = Label.new()
	_favourite_label.name = "Words"
	_favourite_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_favourite_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_favourite_label.add_theme_font_size_override("font_size", favourite_font_size)
	_favourite_label.add_theme_color_override("font_color", count_color)
	_favourite_label.add_theme_color_override("font_outline_color", outline_color)
	_favourite_label.add_theme_constant_override("outline_size", roundi(outline_size * 0.7))
	_favourite_row.add_child(_favourite_label)


func _build_goal() -> void:
	_goal_row = _add_row("Goal", goal_part_size, 20)
	for part in CopterBook.book().parts:
		_add_picture(_goal_row, goal_part_size).texture = ItemPicture.sticker_for(part.model)


## A hidden row across the screen, [param height] tall, its top just under the count.
func _add_row(row_name: String, height: int, separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = row_name
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", separation)
	row.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	row.offset_top = font_size * 0.55
	row.offset_bottom = row.offset_top + height
	row.visible = false
	add_child(row)
	return row


## A square picture, [param width] wide, at the end of [param row].
func _add_picture(row: HBoxContainer, width: int) -> TextureRect:
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2.ONE * width
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	return picture


func _show(text: String, color: Color) -> void:
	if text == "":
		_label.visible = false
		_label.text = ""
		return
	var is_new := not _label.visible or _label.text != text
	_label.text = text
	_label.add_theme_color_override("font_color", color)
	_label.visible = true
	if is_new:
		_pop()


func _pop() -> void:
	if _tween:
		_tween.kill()
	_label.scale = Vector2.ONE * pop_scale
	_tween = create_tween()
	_tween.tween_property(_label, "scale", Vector2.ONE, pop_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_day_started() -> void:
	_go_left = day.go_time


func _on_day_ended(passed: bool) -> void:
	_go_left = -1.0
	var too_many := not passed and day.too_many_missed()
	_end_text = "Day done!" if passed else ("Too many went home!" if too_many else "Not enough!")
	_end_font_size = too_many_font_size if too_many else font_size
	_end_color = done_color if passed else lost_color
	_refresh()


func _on_results_due() -> void:
	_end_text = ""
	_refresh()
