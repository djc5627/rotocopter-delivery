class_name DayResults
extends CanvasLayer
## The results screen at the end of a Day, shown on results_due: the
## title ("Day done!"), then big rows: Money
## today ("$120"), Served ("11 / 14"), Thieves stopped and Best (the best
## day's money on this device), with "New best!" when this day's money beats
## it, and a big "Play again" button. Built in code, big and outlined so it
## reads from the couch.
##
## Play again with the button (mouse or touch), ui_accept, or any elf's action
## button (an Elf in group "players" whose grab_pressed() or use_pressed() is true), but only
## arm_delay after the screen appears, so a press in flight as the day ends
## doesn't skip it. It emits play_again once, then (with
## reload_on_play_again) reloads the scene.
##
## The best is kept in a ConfigFile at best_path (section "board"). With no
## run: key "best", the day's money, saved when the screen shows if it beats
## it. $0 is never a new best, and neither is a lost day.
##
## The panel is scaled down (never up) to fit within fit_margin of the
## visible width and height, after it's laid out and whenever the viewport
## resizes; the pop-in grows to that fit scale. It's centred on the visible
## rect by hand (no CenterContainer), so the whole scaled panel stays on
## screen at any size.
##
## With a Run (run) the screen follows the run instead: the title is "Monday done!", or
## "Week won!" once the last day is passed, with the day's side jobs under it
## (JobRow, SideJobs), in colour if they were won; the rows are Served, Money today ("$70",
## from deliveries), Star bonus ("$20", if there is one) and Run money ("$290", RunState.run_total, which has the bonus too).
## The copter itself stands beside them every evening (CopterCard), with the part won
## today, if there was one (PartCrates.won_version()), named under it. When the week is won
## there are three more rows: Stars, the whole week's ("6 / 9", of RunState.week_jobs()),
## Copter, its good parts ("2 / 4"),
## and Best, the best copter on this device: the most points
## (RunState.copter_points(), shown as good parts too), then the most stars in the
## week, then the most money. It's kept under best_copter_key(), best_copter_stars_key() and
## best_copter_money_key() ("best_copter" / "best_copter_stars" / "best_copter_money", plus
## "_<id>" when a LayoutLoader has a layout on). The button
## reads "Next" between days: its press only hides the screen and emits next_pressed, and
## the Evening goes on from there. When the week is won it reads "Take off!": its press hides
## the screen too and emits takeoff_pressed. The Takeoff plays then, and the flight after it,
## whose map starts the new run.
##
## After a lost day (Day.passed() is false), any day of the week, the title is "So
## close!" (one customer short) or "Day lost", Served is against the minimum
## ("4 / 5"), and no best is saved. With a Run that's the only row, beside the
## copter as on any evening. The button reads "New run" and starts one on its first day; nothing is
## kept, boxes included.
##
## From when it appears until the board reloads, whatever screen is up, every elf stands
## still (Elf.controls_off), one that joins later too. Their presses still work the screens.

## Play again (or New run) was pressed (once), just before the reload.
signal play_again
## Next was pressed (once), after a passed day that isn't the last.
signal next_pressed
## Take off! was pressed (once), after a won week.
signal takeoff_pressed

const BEST_SECTION := "board"
## The best day's money (no Run).
const BEST_KEY := "best"
## With a Run: the best copter's points, and that run's stars and money (the tiebreaks, in
## that order). A layout's id is added ("best_copter_wild").
const BEST_COPTER_KEY := "best_copter"
const BEST_COPTER_STARS_KEY := "best_copter_stars"
const BEST_COPTER_MONEY_KEY := "best_copter_money"
## Seconds after a pause in which nothing closes it.
const UNPAUSE_DELAY := 0.05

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
## The title of a lost day.
@export var lost_color := Color(0.62, 0.7, 0.82)
@export var new_best_color := Color(0.55, 1.0, 0.5)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export var button_color := Color(1.0, 0.75, 0.25)
@export var button_text_color := Color(0.15, 0.12, 0.18)
@export_range(8, 256, 1) var title_font_size := 96
@export_range(8, 128, 1) var stat_font_size := 52
@export_range(8, 128, 1) var new_best_font_size := 56
@export_range(8, 128, 1) var button_font_size := 64
## Width of each side job's picture under the title, in pixels.
@export_range(16.0, 512.0, 1.0) var job_size := 150.0
@export_range(0, 64, 1) var outline_size := 16
## Pixels between a row's label and its value.
@export_range(0, 400, 1) var column_gap := 80
## Pixels between the rows and the copter.
@export_range(0, 200, 1) var copter_gap := 32
## Seconds the panel takes to pop in.
@export_range(0.01, 1.0, 0.01) var pop_time := 0.4

var _panel: PanelContainer
var _title: Label
var _jobs: JobRow
var _stats: GridContainer
## Holds the copter, and the rows beside it.
var _middle: HBoxContainer
var _copter: CopterCard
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
## With a run: whether this day won it (the last day, passed).
var _run_ending := false
## Whether the day was lost, and with it the run.
var _lost := false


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
		if elf and (elf.grab_pressed() or elf.use_pressed()):
			_play_again_now()
			return


func _notification(what: int) -> void:
	# A button still held from the pause menu would count as a new press.
	if what == NOTIFICATION_UNPAUSED:
		_shown_for = minf(_shown_for, arm_delay - UNPAUSE_DELAY)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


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


## Whether this beat the best on this device ("New best!"): the day's money with no
## run, else the run's copter (only at the end of the week).
func is_new_best() -> bool:
	return _new_best


## The best day's money saved at best_path, with no run (0 with none).
func saved_best() -> int:
	return _saved(BEST_KEY)


## With a run: the best copter's points saved at best_path (0 with none).
func saved_best_copter() -> int:
	return _saved(best_copter_key())


## With a run: the stars of the run with the best copter (0 with none, or for a best saved
## before stars counted).
func saved_best_copter_stars() -> int:
	return _saved(best_copter_stars_key())


## With a run: the money of the run with the best copter (0 with none).
func saved_best_copter_money() -> int:
	return _saved(best_copter_money_key())


## The copter on the screen (for tests).
func copter_card() -> CopterCard:
	return _copter


## The side jobs shown as won under the title, or -1 with none to win (for tests).
func stars_shown() -> int:
	return _jobs.won_count() if visible and _jobs.visible else -1


## How many side jobs there are under the title, won or not (for tests).
func stars_in_all() -> int:
	return _jobs.count() if visible and _jobs.visible else 0


## The button's text while showing, else "" (for tests).
func button_text() -> String:
	return _button.text if visible else ""


## The best copter's key: "best_copter", or "best_copter_<id>" with a layout on (a
## LayoutLoader in group "layout_loaders"), so each layout keeps its own.
func best_copter_key() -> String:
	return BEST_COPTER_KEY + _layout_suffix()


## The key of that run's stars: "best_copter_stars", or "best_copter_stars_<id>" with
## a layout on.
func best_copter_stars_key() -> String:
	return BEST_COPTER_STARS_KEY + _layout_suffix()


## The key of that run's money: "best_copter_money", or "best_copter_money_<id>" with
## a layout on.
func best_copter_money_key() -> String:
	return BEST_COPTER_MONEY_KEY + _layout_suffix()


func _layout_suffix() -> String:
	var loader := get_tree().get_first_node_in_group(&"layout_loaders") as LayoutLoader
	var layout := loader.current() if loader else null
	if layout and layout.id != "":
		return "_" + layout.id
	return ""


func _saved(key: String) -> int:
	var config := ConfigFile.new()
	if config.load(best_path) != OK:
		return 0
	return int(config.get_value(BEST_SECTION, key, 0))


func _on_day_ended(_passed: bool) -> void:
	_final_score = deliveries.score if deliveries else 0


## Has every elf stand still from now on, also behind the evening's other screens.
func _hold_elves() -> void:
	for node in get_tree().get_nodes_in_group(&"players"):
		if node is Elf:
			(node as Elf).controls_off = true
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)


## An elf that joins during the evening, before its first frame.
func _on_node_added(node: Node) -> void:
	if node is Elf:
		(node as Elf).controls_off = true


func _show() -> void:
	_hold_elves()
	var score := _final_score
	if score < 0:
		score = deliveries.score if deliveries else 0
	# What the deliveries made today, without the stars' bonus.
	var today := score - (run.day_start_score() if run else 0)
	if run:
		score = RunState.run_total
	_lost = day != null and not day.passed()
	_run_ending = run != null and run.is_last_day() and not _lost
	var best_text := ""
	_new_best = false
	if run == null:
		var old_best := saved_best()
		_new_best = not _lost and score > 0 and score > old_best
		if _new_best:
			_save_best({BEST_KEY: score})
		best_text = "$%d" % (score if _new_best else old_best)
	elif _run_ending:
		var points := RunState.copter_points()
		var stars := RunState.star_count()
		var old_points := saved_best_copter()
		# Arrays compare by their first difference.
		_new_best = not RunState.debug_money \
				and [points, stars, score] > [old_points, saved_best_copter_stars(), saved_best_copter_money()]
		if _new_best:
			_save_best({best_copter_key(): points, best_copter_stars_key(): stars, best_copter_money_key(): score})
		best_text = _good_parts_text(points if _new_best else old_points)
	var title := "Day done!"
	if _lost:
		title = "So close!" if day.served == day.minimum() - 1 else "Day lost"
	elif _run_ending:
		title = "Week won!"
	elif run:
		title = "%s done!" % run.day_name()
	_title.text = title
	_title.add_theme_color_override("font_color", lost_color if _lost else done_color)
	var side_jobs := SideJobs.find(get_tree()) if run else null
	_jobs.visible = side_jobs != null and not side_jobs.jobs().is_empty() and not _lost
	if _jobs.visible:
		_jobs.show_jobs(side_jobs.jobs(), side_jobs.won())
	for child in _stats.get_children():
		_stats.remove_child(child)
		child.queue_free()
	var served := ["Served", "%d / %d" % [day.served, day.minimum() if _lost else day.day_customers()]] \
			if day else []
	var rows: Array = []
	if run == null:
		rows.append(["Money today", "$%d" % today])
		if day:
			rows.append(served)
			rows.append(["Thieves stopped", str(day.thieves_stopped)])
	else:
		if day:
			rows.append(served)
		if not _lost:
			rows.append(["Money today", "$%d" % today])
			var bonus: int = RunState.records[-1]["star_bonus"]
			if bonus > 0:
				rows.append(["Star bonus", "$%d" % bonus])
			rows.append(["Run money", "$%d" % score])
	if _run_ending:
		rows.append(["Stars", "%d / %d" % [RunState.star_count(), RunState.week_jobs(run.plan)]])
		rows.append(["Copter", _good_parts_text(RunState.copter_points())])
	if best_text != "":
		rows.append(["Best", best_text])
	for row: Array in rows:
		_add_stat(row[0], row[1])
	_show_copter()
	_new_best_label.visible = _new_best
	_button.text = "Play again"
	if run and _lost:
		_button.text = "New run"
	elif run:
		_button.text = "Take off!" if _run_ending else "Next"
	visible = true
	_shown_for = 0.0
	_pop_in()
	_button.grab_focus.call_deferred()


## The run's copter, naming the part won today. None with no run.
func _show_copter() -> void:
	_copter.visible = run != null
	if run == null:
		return
	var crates := get_tree().get_first_node_in_group(PartCrates.GROUP) as PartCrates
	_copter.show_copter(RunState.parts, crates.won_version() if crates else null)


## "2 / 4": the good parts of a copter worth [param points] (RunState.copter_points()). It
## starts as all scrap, 1 point a part, and each good part is 1 more.
func _good_parts_text(points: int) -> String:
	var count := CopterBook.book().parts.size()
	return "%d / %d" % [clampi(points - count * RunState.PART_SCRAP, 0, count), count]


func _play_again_now() -> void:
	if _restarting or not visible or _shown_for < arm_delay:
		return
	_restarting = true
	if run and not _lost:
		visible = false
		(takeoff_pressed if _run_ending else next_pressed).emit()
		return
	if run:
		RunState.start_new_run(run.new_run_seed)
	play_again.emit()
	if reload_on_play_again:
		get_tree().reload_current_scene()


## Saves each key -> value of [param values] in best_path's "board" section.
func _save_best(values: Dictionary) -> void:
	var config := ConfigFile.new()
	config.load(best_path)
	for key: String in values:
		config.set_value(BEST_SECTION, key, values[key])
	var err := config.save(best_path)
	if err != OK:
		push_warning("DayResults: couldn't save the best to %s (%s)" % [best_path, error_string(err)])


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
	_jobs = JobRow.new()
	_jobs.name = "Jobs"
	_jobs.picture_size = job_size
	_jobs.outline_color = outline_color
	_jobs.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_jobs)
	_stats = GridContainer.new()
	_stats.name = "Stats"
	_stats.columns = 2
	_stats.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stats.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stats.add_theme_constant_override("h_separation", column_gap)
	_stats.add_theme_constant_override("v_separation", 4)
	_middle = HBoxContainer.new()
	_middle.name = "Middle"
	_middle.alignment = BoxContainer.ALIGNMENT_CENTER
	_middle.add_theme_constant_override("separation", copter_gap)
	_copter = CopterCard.new()
	_copter.name = "CopterCard"
	_copter.outline_color = outline_color
	_copter.visible = false
	_middle.add_child(_copter)
	_middle.add_child(_stats)
	box.add_child(_middle)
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
