class_name FloatingText
extends RefCounted
## A line of text that pops up, rises and fades, then frees itself: the
## shouts of characters, a recipe's name, a catch at the fishing spot.


## Outline colour of a floating line unless the caller picks another.
const OUTLINE_COLOR := Color(0.15, 0.12, 0.18)
## How far the text rises, in m, and over how many seconds.
const RISE := 0.6
const RISE_TIME := 1.0
## Seconds the fade-out takes, at the end of the rise.
const FADE_TIME := 0.4


## Adds a billboard label saying [param text] to [param parent] at
## [param at] (global), rising [constant RISE] m over [constant RISE_TIME] s
## and fading out over the last [constant FADE_TIME] s. It's top-level, so it
## doesn't follow [param parent] as it moves. [param outline_size] below 0
## means a fifth of [param font_size] (at least 4). It stays up [param hold] seconds
## longer before it fades.
static func spawn(parent: Node, text: String, at: Vector3, color: Color, font_size: int,
		outline_color := OUTLINE_COLOR, outline_size := -1, hold := 0.0) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.outline_size = outline_size if outline_size >= 0 else maxi(font_size / 5, 4)
	label.modulate = color
	label.outline_modulate = outline_color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.01
	label.top_level = true
	parent.add_child(label)
	label.global_position = at
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "global_position", at + Vector3.UP * RISE, RISE_TIME) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var fade_delay := RISE_TIME - FADE_TIME + hold
	tween.tween_property(label, "modulate:a", 0.0, FADE_TIME).set_delay(fade_delay)
	tween.tween_property(label, "outline_modulate:a", 0.0, FADE_TIME).set_delay(fade_delay)
	tween.chain().tween_callback(label.queue_free)
	return label
