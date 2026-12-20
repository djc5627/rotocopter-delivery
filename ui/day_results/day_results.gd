class_name DayResults
extends CanvasLayer
## The results screen at the end of a Day, shown on results_due: the
## title ("Day done!" warm, or "Three strikes!" red), then big rows: Score,
## Served ("11 / 14"), Strikes ("2 / 3"), Thieves stopped and Best (the best
## score on this device), with "New best!" when this day's score beats it,
## and a big "Play again" button. Built in code, big and outlined so it reads
## from the couch.
##
## Play again with the button (mouse or touch), ui_accept, or any elf's action
## button (an Elf in group "players" whose act_pressed() is true), but only
## arm_delay after the screen appears, so a press in flight at the bell
## doesn't skip it. It emits play_again once, then (with
## reload_on_play_again) reloads the scene.
##
## The best score is kept in a ConfigFile at best_path (section "board", key
## "best"), saved when the screen shows if this day's score beats it. A score
## of 0 is never a new best.
##
## The panel is scaled down (never up) to fit within fit_margin of the
## visible width and height, after it's laid out and whenever the viewport
## resizes; the pop-in grows to that fit scale. It's centred on the visible
## rect by hand (no CenterContainer), so the whole scaled panel stays on
## screen at any size.
##
## With a Run (run) the screen follows the run instead: the title is
## "Monday done!" (the bell, not the last day), "Week done!" (the bell on the
## last day) or "Three strikes!" (run over); the rows are Money today ("$70"),
## Served, Strikes, Thieves stopped and Run money ("$270"), plus Days
## ("3 / 5", days finished with the bell) and Best (the best run money) when
## the run ends. The best
## run total is saved (key "best_run", or "best_run_<id>" on a layout other
## than Open) only when the run ends. The button
## reads "Start Tuesday" between days and "Play again" when the run is over;
## its press calls RunState.advance() or RunState.start_new_run() before the
## reload.

## Play again (or Start <day>) was pressed (once), just before the reload.
signal play_again

const BEST_SECTION := "board"
const BEST_KEY := "best"
## The best run total's key (with a Run).
const BEST_RUN_KEY := "best_run"

@export var day: Day
## The board's run; with none the screen is the single day's.
@export var run: Run
## The board's team score.
@export var deliveries: Deliveries
## Seconds after the screen appears before Play again can be pressed.
@export_range(0.0, 5.0, 0.05) var arm_delay := 0.8
## Where the best score is kept.
@export var best_path := "user://board_best.cfg"
## Off in tests: Play again only emits play_again.
@export var reload_on_play_again := true
## The share of the visible width and height the panel may fill at most; a
## bigger panel is scaled down to fit (never up).
@export_range(0.1, 1.0, 0.01) var fit_margin := 0.92

@export_group("Look")
@export var panel_color := Color(0.16, 0.13, 0.2, 0.92)
@export var panel_border_color := Color(1.0, 0.85, 0.3)
@export var text_color := Color(1.0, 0.97, 0.9)
@export var label_color := Color(0.85, 0.8, 0.75)
@export var done_color := Color(1.0, 0.85, 0.3)
@export var strikes_color := Color(1.0, 0.35, 0.3)
@export var new_best_color := Color(0.55, 1.0, 0.5)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export var button_color := Color(1.0, 0.75, 0.25)
@export var button_text_color := Color(0.15, 0.12, 0.18)
@export_range(8, 256, 1) var title_font_size := 96
@export_range(8, 128, 1) var stat_font_size := 52
@export_range(8, 128, 1) var new_best_font_size := 56
@export_range(8, 128, 1) var button_font_size := 64
@export_range(0, 64, 1) var outline_size := 16
## Pixels between a row's label and its value.
@export_range(0, 400, 1) var column_gap := 80
## Seconds the panel takes to pop in.
@export_range(0.01, 1.0, 0.01) var pop_time := 0.4

var _panel: PanelContainer
var _title: Label
var _stats: GridContainer
var _new_best_label: Label
var _button: Button
## Seconds the screen has shown (negative: hidden).
var _shown_for := -1.0
var _restarting := false
var _new_best := false
## The score when the day ended (nothing after counts).
var _final_score := -1
## The scale that makes the panel fit the screen (at most 1).
var _fit_scale := 1.0
## The pop-in's share of the fit scale (0.6 to 1).
var _pop := 1.0
## With a run: whether this day ended it (week done or three strikes).
var _run_ending := false


func _ready() -> void:
	layer = 10
	visible = false
	_build()
	get_viewport().size_changed.connect(_update_fit)
	if day:
		day.day_ended.connect(_on_day_ended)
		day.results_due.connect(_show)


func _physics_process(delta: float) -> void:
	if not visible:
		return
	_shown_for += delta
	if _shown_for < arm_delay:
		return
	if Input.is_action_just_pressed(&"ui_accept"):
		_play_again_now()
		return
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and elf.act_pressed():
			_play_again_now()
			return


func is_showing() -> bool:
	return visible


## The title while showing, else "" (for tests).
func title_text() -> String:
	return _title.text if visible else ""


## The value shown in the row named [param label], or "" (for tests).
func stat_text(label: String) -> String:
	for i in range(0, _stats.get_child_count() - 1, 2):
		if (_stats.get_child(i) as Label).text == label:
			return (_stats.get_child(i + 1) as Label).text
	return ""


## The scale that fits the panel within fit_margin of the screen (for tests).
func fit_scale() -> float:
	return _fit_scale


## The results panel (for tests).
func panel() -> Control:
	return _panel


## Whether this day's score beat the best on this device ("New best!").
func is_new_best() -> bool:
	return _new_best


## The best saved at best_path (0 with none): the best run total with a
## run, else the best day score.
func saved_best() -> int:
	var config := ConfigFile.new()
	if config.load(best_path) != OK:
		return 0
	return int(config.get_value(BEST_SECTION, _best_key(), 0))


## The button's text while showing, else "" (for tests).
func button_text() -> String:
	return _button.text if visible else ""


## With a run on a layout other than Open (a LayoutLoader in group
## "layout_loaders"), each layout keeps its own best: "best_run_<id>".
func _best_key() -> String:
	if run == null:
		return BEST_KEY
	var loader := get_tree().get_first_node_in_group(&"layout_loaders") as LayoutLoader
	var layout := loader.current() if loader else null
	if layout and layout.id != "" and layout.id != "open":
		return BEST_RUN_KEY + "_" + layout.id
	return BEST_RUN_KEY


func _on_day_ended(_out_of_strikes: bool) -> void:
	_final_score = deliveries.score if deliveries else 0


func _show() -> void:
	var score := _final_score
	if score < 0:
		score = deliveries.score if deliveries else 0
	var out := day != null and day.out_of_strikes
	# With a run, score is the run total; the best is the run's, kept only
	# when the run ends.
	_run_ending = run != null and (out or run.is_last_day())
	var keeps_best := run == null or _run_ending
	var old_best := saved_best()
	_new_best = keeps_best and score > 0 and score > old_best
	if _new_best:
		_save_best(score)
	var title := "Day done!"
	if out:
		title = "Three strikes!"
	elif run and run.is_last_day():
		title = "Week done!"
	elif run:
		title = "%s done!" % run.day_name()
	_title.text = title
	_title.add_theme_color_override("font_color", strikes_color if out else done_color)
	for child in _stats.get_children():
		_stats.remove_child(child)
		child.queue_free()
	var rows: Array = []
	if run:
		rows.append(["Money today", "$%d" % (score - run.day_start_score())])
	else:
		rows.append(["Score", str(score)])
	if day:
		rows.append(["Served", "%d / %d" % [day.served, day.day_customers()]])
		rows.append(["Strikes", "%d / %d" % [day.strikes, day.max_strikes]])
		rows.append(["Thieves stopped", str(day.thieves_stopped)])
	if run:
		rows.append(["Run money", "$%d" % score])
		if _run_ending:
			# Days before today all ended by the bell; today counts if it did.
			var days_done := RunState.day_index + (0 if out else 1)
			rows.append(["Days", "%d / %d" % [days_done, run.day_count()]])
	if keeps_best:
		rows.append(["Best", str(maxi(old_best, score))])
	for row: Array in rows:
		_add_stat(row[0], row[1])
	_new_best_label.visible = _new_best
	_button.text = "Play again"
	if run and not _run_ending:
		_button.text = "Start %s" % run.next_day_name()
	visible = true
	_shown_for = 0.0
	_pop_in()
	_button.grab_focus.call_deferred()


func _play_again_now() -> void:
	if _restarting or not visible or _shown_for < arm_delay:
		return
	_restarting = true
	if run:
		if _run_ending:
			RunState.start_new_run(run.new_run_seed)
		else:
			RunState.advance()
	play_again.emit()
	if reload_on_play_again:
		get_tree().reload_current_scene()


func _save_best(score: int) -> void:
	var config := ConfigFile.new()
	config.load(best_path)
	config.set_value(BEST_SECTION, _best_key(), score)
	var err := config.save(best_path)
	if err != OK:
		push_warning("DayResults: couldn't save the best score to %s (%s)" % [best_path, error_string(err)])


func _build() -> void:
	# No CenterContainer: one grows to the panel's unscaled minimum size and
	# pushes it off a short screen. The panel is placed by hand (_place).
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	var style := StyleBoxFlat.new()
	style.bg_color = panel_color
	style.border_color = panel_border_color
	style.set_border_width_all(6)
	style.set_corner_radius_all(24)
	style.set_content_margin_all(48)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.resized.connect(_on_panel_resized)
	_panel.minimum_size_changed.connect(_place)
	add_child(_panel)
	var box := VBoxContainer.new()
	box.name = "Box"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 20)
	_panel.add_child(box)
	_title = _make_label("Title", title_font_size, done_color)
	box.add_child(_title)
	_stats = GridContainer.new()
	_stats.name = "Stats"
	_stats.columns = 2
	_stats.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stats.add_theme_constant_override("h_separation", column_gap)
	_stats.add_theme_constant_override("v_separation", 4)
	box.add_child(_stats)
	_new_best_label = _make_label("NewBest", new_best_font_size, new_best_color)
	_new_best_label.text = "New best!"
	_new_best_label.visible = false
	box.add_child(_new_best_label)
	_button = Button.new()
	_button.name = "PlayAgain"
	_button.text = "Play again"
	_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_button.add_theme_font_size_override("font_size", button_font_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_button.add_theme_color_override(state, button_text_color)
	for state in ["normal", "hover", "pressed", "focus"]:
		var button_style := StyleBoxFlat.new()
		button_style.bg_color = button_color.lightened(0.15) if state == "hover" else button_color
		button_style.draw_center = state != "focus"
		button_style.border_color = outline_color if state != "focus" else text_color
		button_style.set_border_width_all(6)
		button_style.set_corner_radius_all(20)
		button_style.content_margin_left = 56
		button_style.content_margin_right = 56
		button_style.content_margin_top = 16
		button_style.content_margin_bottom = 16
		_button.add_theme_stylebox_override(state, button_style)
	_button.pressed.connect(_play_again_now)
	box.add_child(_button)


func _add_stat(label: String, value: String) -> void:
	var name_label := _make_label(label, stat_font_size, label_color)
	name_label.text = label
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_stats.add_child(name_label)
	var value_label := _make_label(label + "Value", stat_font_size, text_color)
	value_label.text = value
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats.add_child(value_label)


func _make_label(label_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name.replace(" ", "")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", outline_color)
	label.add_theme_constant_override("outline_size", outline_size)
	return label


func _on_panel_resized() -> void:
	_update_fit()


## Sizes the panel to its minimum size and centres it on the visible rect,
## pivoting on its centre so the fit scale shrinks it in place.
func _place() -> void:
	var screen := get_viewport().get_visible_rect()
	_panel.size = _panel.get_combined_minimum_size()
	_panel.position = screen.position + (screen.size - _panel.size) * 0.5
	_panel.pivot_offset = _panel.size * 0.5


## Centres the panel, works out the fit scale from its size and the visible
## rect, and applies it (times the pop-in's share).
func _update_fit() -> void:
	_place()
	var visible_size := get_viewport().get_visible_rect().size
	var panel_size := _panel.size
	_fit_scale = 1.0
	if panel_size.x > 0.0:
		_fit_scale = minf(_fit_scale, visible_size.x * fit_margin / panel_size.x)
	if panel_size.y > 0.0:
		_fit_scale = minf(_fit_scale, visible_size.y * fit_margin / panel_size.y)
	_apply_scale()


func _set_pop(value: float) -> void:
	_pop = value
	_apply_scale()


func _apply_scale() -> void:
	_panel.scale = Vector2.ONE * _fit_scale * _pop


func _pop_in() -> void:
	_set_pop(0.6)
	_panel.modulate.a = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_method(_set_pop, 0.6, 1.0, pop_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, "modulate:a", 1.0, pop_time * 0.5)
