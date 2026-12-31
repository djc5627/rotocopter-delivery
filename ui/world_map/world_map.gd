class_name WorldMap
extends CanvasLayer
## The map at the end of a won week: a wooden clock face looked down on (MapFace), with the
## run's copter moving round it from where the last week left it to where it is now, the
## miles, what the flight was like, and a "New run" button.
##
## Call setup() for the copter, then show_flight(). show_at() puts everything where it is at
## any time, and the clock only calls it. The copter stops at [member map_time], and the
## button comes [member arm_delay] later: New run with the mouse, a touch or ui_accept, or
## with press_new_run(). A press from before that does nothing, however long it's held.
##
## The words are a storybook's, as the flight's are (PaperStrip, CutOutWord). Built in code
## as it loads, sized in pixels at the 1152x648 base size. The face is real models in a
## SubViewport with a world to itself, which neither draws nor runs while this is hidden, over
## a paper night (MapBackdrop).

## New run was pressed (once for each show_flight()).
signal new_run

## The face's height as we see it, looking down at it: its rim, and the thickness and the
## trees that stick out (m).
const SEEN_ABOVE := 0.25
const SEEN_BELOW := 0.75
const CAMERA_BACK := 40.0
## How far the copter is off its track as it flies (m).
const RISES := 0.55
## Just under a whole mile is one.
const NEARLY := 0.001

## How long the copter's movement takes in all, and how much of that it waits first (s).
@export_range(0.5, 20.0, 0.1) var map_time := 3.0
@export_range(0.0, 5.0, 0.05) var start_wait := 0.4
## How long after the copter stops New run can be pressed (s).
@export_range(0.0, 5.0, 0.05) var arm_delay := 0.8

@export_group("Look")
## How far down the camera looks (degrees).
@export_range(20.0, 89.0, 0.5) var pitch := 52.0
@export_range(0.1, 2.0, 0.01) var copter_size := 1.12
## How the copter is turned at the woods, so its nose is along its way and a little towards
## us, and how much of the way's bend it follows after that: all of it, and we'd only see
## its front.
@export_range(90.0, 270.0, 1.0) var copter_turn := 164.0
@export_range(0.0, 1.0, 0.01) var copter_follows := 0.2
## Whole turns a second the propeller makes as it moves.
@export_range(0.0, 20.0, 0.1) var copter_spin := 5.0

@export_group("Words")
@export_range(8, 128, 1) var number_size := 62
@export_range(8, 128, 1) var reached_size := 42
@export_range(8, 128, 1) var line_size := 26
@export_range(8, 128, 1) var later_size := 22
@export_range(8, 128, 1) var place_size := 24
@export_range(8, 128, 1) var unknown_size := 46
@export_range(8, 128, 1) var verdict_size := 34
@export_range(8, 128, 1) var button_size := 38
## The "?" on the places still to come.
@export var unknown_color := Color("8d7a92")
@export var button_color := Color(1.0, 0.75, 0.25)
@export var button_text_color := Color(0.15, 0.12, 0.18)
@export var button_edge_color := Color(1.0, 0.97, 0.9)

@export_group("Room")
## From the screen's edge to anything on it, and between things (px).
@export_range(0.0, 100.0, 1.0) var margin := 14.0
@export_range(0.0, 100.0, 1.0) var gap := 6.0
## What's kept free of the face: each side, for the miles, and the bottom, for the verdict.
@export_range(0.0, 500.0, 1.0) var side_room := 232.0
@export_range(0.0, 300.0, 1.0) var bottom_room := 98.0
## How long the verdict takes to slide up, and the button to pop (s).
@export_range(0.01, 2.0, 0.01) var slide_time := 0.35
@export_range(0.01, 2.0, 0.01) var pop_time := 0.2

## What a phone's notch and home bar take of the screen: left, right and bottom (px). Read
## as the map shows and as the screen changes.
var insets := Vector3.ZERO:
	set(value):
		insets = value
		_lay_out()

## How far into it we are (s).
var time := 0.0

var _from := 0
var _miles := 0
var _verdict_text := ""
var _pressed := false
## Whether it's only being drawn ahead, and the layer it's on otherwise.
var _ahead := false
var _own_layer := 0

var _backdrop: MapBackdrop
var _view: SubViewport
var _picture: TextureRect
var _camera: Camera3D
var _face: MapFace
var _copter: FlyingCopter
var _flown: CutOutWord
var _flown_line: PaperStrip
var _left: CutOutWord
var _left_line: PaperStrip
var _later: PaperStrip
var _woods: PaperStrip
var _marsh: PaperStrip
var _unknown: Array[CutOutWord] = []
var _verdict: PaperStrip
var _button: Button
## Where the face is on the screen (px).
var _face_rect := Rect2()


func _ready() -> void:
	hide()
	_backdrop = MapBackdrop.new()
	_backdrop.name = "Backdrop"
	add_child(_backdrop)
	_build_view()
	_build_words()
	_build_button()
	visibility_changed.connect(_run_or_rest)
	get_viewport().size_changed.connect(_fit)
	_run_or_rest()
	_lay_out()


func _process(delta: float) -> void:
	var was_moving := not has_stopped()
	show_at(time + delta)
	# Not in show_at(), which any time can be looked at with.
	if was_moving and has_stopped() and _finds_marsh():
		Sfx.play(&"place_reached")
	# Only a press that starts now: not one held since before.
	if Input.is_action_just_pressed(&"ui_accept"):
		press_new_run()


## Gets the copter ready, with [param parts] (as RunState.parts) and [param crew] aboard
## (each one's player_index).
func setup(parts: Dictionary[StringName, int], crew: Array[int]) -> void:
	_copter.setup(parts, crew)


## Shows the map and starts it: [param miles] were flown this week, on top of [param from] in
## the weeks before, and [param verdict] is what to say of it.
func show_flight(from: int, miles: int, verdict: String) -> void:
	_from = from
	_miles = miles
	_verdict_text = verdict
	_pressed = false
	show()
	_fit()
	show_at(0.0)


## Draws it as show_flight() would, but under everything on a layer over 0, so nothing in it is
## new when it's really shown. It stands still, at its start or [param finished] with every
## word and the button, and can't be pressed. stop_ahead() ends it.
func draw_ahead(from: int, miles: int, verdict: String, finished: bool) -> void:
	if not _ahead:
		_ahead = true
		_own_layer = layer
		layer = 0
	show_flight(from, miles, verdict)
	set_process(false)
	if finished:
		show_at(map_time + arm_delay + maxf(pop_time, slide_time))


## Hides it again after draw_ahead(). Nothing if it isn't being drawn ahead.
func stop_ahead() -> void:
	if not _ahead:
		return
	hide()
	show_at(0.0)
	layer = _own_layer
	_ahead = false


## Puts everything where it is [param t] seconds in.
func show_at(t: float) -> void:
	time = t
	var now := miles_at(t)
	_place_copter(now)
	_face.show_line(now)
	_backdrop.show_at(t)
	_show_miles(now)
	_show_verdict()
	_show_button()


## Where the copter is on its way to the marsh [param t] seconds in, in miles: the marsh at
## most, however many were flown.
func miles_at(t: float) -> float:
	var start := minf(_from, MilesFlown.MARSH)
	var stop := minf(_from + _miles, MilesFlown.MARSH)
	return lerpf(start, stop, _moved(t))


## Whether the copter has got to where it's going.
func has_stopped() -> bool:
	return time >= map_time


## Whether this week's miles are the ones that first get to the marsh.
func _finds_marsh() -> bool:
	return _from < MilesFlown.MARSH and _from + _miles >= MilesFlown.MARSH


## Whether New run can be pressed.
func is_armed() -> bool:
	return visible and not _ahead and not _pressed and time >= map_time + arm_delay


## Presses New run. Nothing before it's armed, or a second time.
func press_new_run() -> void:
	if not is_armed():
		return
	_pressed = true
	new_run.emit()


## The share of the movement that's done [param t] seconds in.
func _moved(t: float) -> float:
	var waits := minf(start_wait, map_time * 0.5)
	return smoothstep(0.0, 1.0, (t - waits) / (map_time - waits))


func _place_copter(now: float) -> void:
	var moved := _moved(time)
	var moving := moved > 0.0 and moved < 1.0 and _from < MilesFlown.MARSH
	_copter.spin = copter_spin if moving else 0.0
	_copter.position = MapFace.place_at(now)
	if moving:
		_copter.position.y += sin(PI * moved) * RISES
	_copter.rotation_degrees.y = copter_turn - rad_to_deg(MapFace.angle_at(now)) * copter_follows


func _show_miles(now: float) -> void:
	_flown.show_text("+%d" % _miles, number_size, FlightMoments.GOLD)
	var left := MilesFlown.MARSH - floori(now + NEARLY)
	if left > 0:
		_left.show_text(str(left), number_size, FlightMoments.BRIGHT)
		_left_line.text = "miles to the marsh"
	else:
		_left.show_text("Reached!", reached_size, FlightMoments.GOLD)
		_left_line.text = "The marsh is found" if _from < MilesFlown.MARSH and has_stopped() else "the marsh"
	_later.visible = has_stopped() and _from + _miles >= MilesFlown.MARSH
	_stack(_left_middle(), [_flown, _flown_line])
	_stack(_right_middle(), [_left, _left_line, _later])


## Slides up from under the screen once the copter has stopped.
func _show_verdict() -> void:
	var up := smoothstep(0.0, slide_time, time - map_time)
	_verdict.visible = up > 0.0 and not _verdict_text.is_empty()
	_verdict.text = _verdict_text
	var screen := _screen()
	var clear := Rect2(insets.x, 0.0, screen.x - insets.x - insets.y, screen.y - insets.z)
	# In the middle, or as near it as the button lets it be.
	var x := minf(clear.get_center().x - _verdict.size.x * 0.5,
			_button_at().x - gap * 2.0 - _verdict.size.x)
	_verdict.position = Vector2(maxf(x, insets.x + margin),
			lerpf(screen.y + margin, clear.end.y - margin - _verdict.size.y, up))


func _show_button() -> void:
	var since := time - (map_time + arm_delay)
	_button.visible = since >= 0.0
	_button.disabled = since < 0.0
	_button.size = _button.get_combined_minimum_size()
	_button.pivot_offset = _button.size * 0.5
	_button.position = _button_at()
	var popped := clampf(since / pop_time, 0.0, 1.0)
	_button.scale = Vector2.ONE * (lerpf(0.6, 1.0, popped) + sin(PI * popped) * 0.12)


## The button's place, in the bottom right corner.
func _button_at() -> Vector2:
	return _screen() - Vector2(insets.y + margin, insets.z + margin) - _button.get_combined_minimum_size()


## Puts [param words] under each other round [param middle], as near to it as the screen's
## edges allow. The first is always a number, and just as high on both sides.
func _stack(middle: Vector2, words: Array[Control]) -> void:
	var y := middle.y - CutOutWord.FONT.get_height(number_size)
	for word in words:
		word.position = Vector2(clampf(middle.x - word.size.x * 0.5, insets.x + margin,
				_screen().x - insets.y - margin - word.size.x), y)
		y += word.size.y + gap


## Halfway between the screen's edge and the face.
func _left_middle() -> Vector2:
	return Vector2((insets.x + _face_rect.position.x) * 0.5, _face_rect.get_center().y)


func _right_middle() -> Vector2:
	return Vector2((_screen().x - insets.y + _face_rect.end.x) * 0.5, _face_rect.get_center().y)


## The face draws and runs only while it's on show.
func _run_or_rest() -> void:
	set_process(visible)
	_view.process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED


## The screen's size has changed, or it's just being shown.
func _fit() -> void:
	if not visible:
		return
	var window := get_viewport()
	# As sharp as the screen, not as the base size.
	_view.size = Vector2i((_screen() * window.get_final_transform().get_scale()).ceil())
	_view.msaa_3d = window.msaa_3d
	_view.scaling_3d_scale = window.scaling_3d_scale
	insets = TouchControls.safe_insets(_screen())


## Puts the face as big as it fits between the words, and its labels where the places are.
func _lay_out() -> void:
	if _camera == null:
		return
	var screen := _screen()
	var room := Rect2(insets.x + side_room, margin, screen.x - insets.x - insets.y - side_room * 2.0,
			screen.y - insets.z - margin - bottom_room)
	var across := MapFace.RADIUS * 2.0
	var up := across * sin(deg_to_rad(pitch)) + SEEN_ABOVE + SEEN_BELOW
	var pixels := minf(room.size.x / across, room.size.y / up)
	var middle := room.get_center() + Vector2(0.0, (SEEN_ABOVE - SEEN_BELOW) * 0.5 * pixels)
	_face_rect = Rect2(room.get_center() - Vector2(across, up) * pixels * 0.5, Vector2(across, up) * pixels)
	_camera.size = screen.y / pixels
	var off := (middle - screen * 0.5) / pixels
	_camera.position = _camera.basis.z * CAMERA_BACK - _camera.basis.x * off.x + _camera.basis.y * off.y

	# The rim alone, without the trees that stick out.
	var rim := Vector2(across, across * sin(deg_to_rad(pitch))) * pixels
	_backdrop.lay_out(screen, Rect2(middle - rim * 0.5, rim))

	_label_under(_woods, Vector3(0.0, 0.0, -MapFace.TRACK))
	_label_under(_marsh, Vector3(MapFace.TRACK, 0.0, 0.0))
	_unknown[0].position = on_screen(Vector3(0.0, 0.6, MapFace.TRACK)) - _unknown[0].size * 0.5
	_unknown[1].position = on_screen(Vector3(-MapFace.TRACK, 0.6, 0.0)) - _unknown[1].size * 0.5
	show_at(time)


## Puts [param word] just under the island at [param place].
func _label_under(word: Control, place: Vector3) -> void:
	word.position = on_screen(place + Vector3.BACK * MapPlaces.ISLAND) + Vector2(-word.size.x * 0.5, gap)


## Where [param at], in the face's world, is on the screen (px).
func on_screen(at: Vector3) -> Vector2:
	var seen := _camera.basis.inverse() * (at - _camera.position)
	return _screen() * 0.5 + Vector2(seen.x, -seen.y) * _screen().y / _camera.size


func _screen() -> Vector2:
	return get_viewport().get_visible_rect().size


func _build_view() -> void:
	_view = SubViewport.new()
	_view.name = "View"
	_view.own_world_3d = true
	_view.transparent_bg = true
	add_child(_view)
	var surroundings := WorldEnvironment.new()
	surroundings.environment = Environment.new()
	surroundings.environment.background_mode = Environment.BG_CLEAR_COLOR
	surroundings.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	surroundings.environment.ambient_light_color = ItemPicture.ambient_color
	surroundings.environment.ambient_light_energy = ItemPicture.ambient_energy
	_view.add_child(surroundings)
	var sun := Sun.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.88, 0.74)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = CAMERA_BACK * 1.6
	_view.add_child(sun)
	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.rotation_degrees.x = -pitch
	_camera.far = CAMERA_BACK * 2.0
	_view.add_child(_camera)
	_camera.make_current()
	_face = MapFace.new()
	_face.name = "Face"
	_view.add_child(_face)
	_copter = (load("res://entities/copter/flying_copter.tscn") as PackedScene).instantiate() as FlyingCopter
	_copter.scale = Vector3.ONE * copter_size
	_view.add_child(_copter)
	_picture = TextureRect.new()
	_picture.name = "Picture"
	_picture.texture = _view.get_texture()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# Whatever is behind the map isn't for clicking.
	_picture.mouse_filter = Control.MOUSE_FILTER_STOP
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_picture)


func _build_words() -> void:
	_woods = _add_strip("Woods", "Woods", place_size)
	_marsh = _add_strip("Marsh", "Marsh", place_size)
	for i in 2:
		var mark := _add_word("Unknown%d" % (i + 1))
		mark.show_text("?", unknown_size, [unknown_color])
		_unknown.append(mark)
	_flown = _add_word("Flown")
	_flown_line = _add_strip("FlownLine", "miles this week", line_size)
	_left = _add_word("Left")
	_left_line = _add_strip("LeftLine", "miles to the marsh", line_size)
	_later = _add_strip("Later", "Opens in a later update", later_size)
	_verdict = _add_strip("Verdict", "", verdict_size)
	_verdict.big_first = true
	_verdict.padding = Vector2(30.0, 11.0)


func _add_strip(strip_name: String, text: String, letters: int) -> PaperStrip:
	var strip := PaperStrip.new()
	strip.name = strip_name
	strip.font_size = letters
	strip.padding = Vector2(14.0, 4.0)
	strip.text = text
	add_child(strip)
	return strip


func _add_word(word_name: String) -> CutOutWord:
	var word := CutOutWord.new()
	word.name = word_name
	add_child(word)
	return word


## The look of the results screen's button (DayResults), in the storybook's letters. It never
## takes the focus: ui_accept has its own way in (_process()), or a press let go as the button
## appears would count.
func _build_button() -> void:
	_button = Button.new()
	_button.name = "NewRun"
	_button.text = "New run"
	_button.focus_mode = Control.FOCUS_NONE
	_button.add_theme_font_override("font", PaperStrip.FONT)
	_button.add_theme_font_size_override("font_size", button_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_button.add_theme_color_override(state, button_text_color)
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = button_color.lightened(0.15) if state == "hover" else button_color
		style.border_color = button_edge_color
		style.set_border_width_all(5)
		style.set_corner_radius_all(18)
		style.content_margin_left = 30
		style.content_margin_right = 30
		style.content_margin_top = 10
		style.content_margin_bottom = 10
		_button.add_theme_stylebox_override(state, style)
	_button.pressed.connect(press_new_run)
	add_child(_button)
