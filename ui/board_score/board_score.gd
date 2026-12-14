class_name BoardScore
extends CanvasLayer
## The greybox board's score display, top centre, big and outlined so it reads
## from the couch: "Score N" from BoardDeliveries, with "Missed N" smaller under
## it once a customer has given up (CustomerSpawner). Built in code.
##
## The score pops when it goes up and dips when it goes down.

@export var deliveries: BoardDeliveries
@export var spawner: CustomerSpawner

@export_group("Look")
@export var text_color := Color(1.0, 0.97, 0.9)
@export var missed_color := Color(1.0, 0.55, 0.45)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export_range(8, 128, 1) var score_font_size := 52
@export_range(8, 128, 1) var missed_font_size := 30
@export_range(0, 32, 1) var outline_size := 12
## Pixels from the top of the screen.
@export_range(0.0, 200.0, 1.0) var top_margin := 14.0

@export_group("Juice")
## Scale the score pops to when it goes up.
@export_range(1.0, 2.0, 0.05) var gain_pop := 1.3
## Scale it dips to when it goes down.
@export_range(0.5, 1.0, 0.05) var loss_dip := 0.85

var _score_label: Label
var _missed_label: Label
var _tween: Tween
var _shown_missed := -1


func _ready() -> void:
	var box := VBoxContainer.new()
	box.name = "Box"
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.offset_top = top_margin
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	box.add_theme_constant_override("separation", -4)
	add_child(box)
	_score_label = _make_label("Score", score_font_size, text_color)
	box.add_child(_score_label)
	_missed_label = _make_label("Missed", missed_font_size, missed_color)
	box.add_child(_missed_label)
	_score_label.resized.connect(func() -> void: _score_label.pivot_offset = _score_label.size * 0.5)
	if deliveries:
		deliveries.score_changed.connect(_on_score_changed)
	_show_score(deliveries.score if deliveries else 0)
	_show_missed()


func _process(_delta: float) -> void:
	if spawner and spawner.missed != _shown_missed:
		_show_missed()


## The text the score label shows, for tests.
func score_text() -> String:
	return _score_label.text if _score_label else ""


## The text the missed label shows (empty while hidden), for tests.
func missed_text() -> String:
	return _missed_label.text if _missed_label and _missed_label.visible else ""


func _make_label(label_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", outline_color)
	label.add_theme_constant_override("outline_size", outline_size)
	return label


func _show_score(score: int) -> void:
	_score_label.text = "Score %d" % score


func _show_missed() -> void:
	var missed := spawner.missed if spawner else 0
	_shown_missed = missed
	_missed_label.text = "Missed %d" % missed
	_missed_label.visible = missed > 0


func _on_score_changed(score: int) -> void:
	var went_up := score > int(_score_label.text.get_slice(" ", 1))
	_show_score(score)
	if _tween:
		_tween.kill()
	_score_label.scale = Vector2.ONE
	_tween = create_tween()
	_tween.tween_property(_score_label, "scale", Vector2.ONE * (gain_pop if went_up else loss_dip), 0.08)
	_tween.tween_property(_score_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)
