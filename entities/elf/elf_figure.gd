class_name ElfFigure
extends Node3D
## An elf to look at and nothing more: the Visual of elf.tscn, in its hat colour and in one
## of three poses, with none of the elf's scripts, body or buttons. For the crew of the
## FlyingCopter.
##
## Its origin is on the ground between its feet and it faces -Z, like the elf. A hop moves
## the model inside, so whoever owns the figure can move the figure itself meanwhile.

enum Pose {
	## Hands down.
	SIT,
	## One hand up.
	WAVE,
	## Both hands up.
	UP,
}

const ELF := preload("res://entities/elf/elf.tscn")

## Where the hands go when they're up (m, from the figure's origin).
const WAVE_RIGHT := Vector3(0.42, 1.72, -0.62)
const UP_RIGHT := Vector3(0.46, 1.4, -0.05)
const UP_LEFT := Vector3(-0.46, 1.4, -0.05)

## Laid over the figure to darken it. Compatibility blends in sRGB and Forward+ in linear,
## so the share is changed to look the same on both.
const SOOT_CODE := "shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color;
uniform float strength;
void fragment() {
	ALBEDO = color.rgb;
	ALPHA = OUTPUT_IS_SRGB ? strength : 1.0 - pow(1.0 - strength, 2.2);
}
"

## How long a hop takes (s), and how high it goes (m, before the figure's own scale).
@export_range(0.05, 2.0, 0.01) var hop_time := 0.45
@export_range(0.0, 2.0, 0.01) var hop_height := 0.36
## How far the hand swings forwards and back as it waves (m), and how many times a second.
@export_range(0.0, 1.0, 0.01) var wave_swing := 0.2
@export_range(0.0, 20.0, 0.1) var wave_rate := 5.0
## How much of the elf the soot covers (0.5 is half as bright), and its colour.
@export_range(0.0, 1.0, 0.01) var soot_strength := 0.5
@export var soot_color := Color(0.05, 0.045, 0.05)

## One for all of them: each new one would be compiled again.
static var _soot_shader: Shader

var _visual: Node3D
var _hand_left: Node3D
var _hand_right: Node3D
var _left_down: Vector3
var _right_down: Vector3
var _pose := Pose.SIT
## Seconds into the hop, or -1 when there's none.
var _hop := -1.0
## Seconds into the wave.
var _waving := 0.0


func _init() -> void:
	var elf := ELF.instantiate()
	_visual = elf.get_node("Visual") as Node3D
	elf.remove_child(_visual)
	_visual.owner = null
	for node in _visual.find_children("*", "", true, false):
		node.owner = null
	elf.free()
	add_child(_visual)
	(_visual.get_node("Ring") as Node3D).hide()
	_hand_left = _visual.get_node("HandL") as Node3D
	_hand_right = _visual.get_node("HandR") as Node3D
	_left_down = _hand_left.position
	_right_down = _hand_right.position


func _process(delta: float) -> void:
	if _pose == Pose.WAVE and not is_hopping():
		_waving += delta
		_place_hands()
	if _hop < 0.0:
		return
	_hop += delta
	if _hop >= hop_time:
		_hop = -1.0
		_visual.position.y = 0.0
		_place_hands()
	else:
		_visual.position.y = sin(PI * _hop / hop_time) * hop_height


## Colours its hat.
func set_color(color: Color) -> void:
	ToyPart.tint(_visual, color)


## Holds [param new_pose] from now on (after the hop, if it's in one).
func pose(new_pose: Pose) -> void:
	if new_pose != _pose:
		_waving = 0.0
	_pose = new_pose
	_place_hands()


func current_pose() -> Pose:
	return _pose


## Jumps on the spot with both hands up, then goes back to its pose. Nothing if it's in the
## air already.
func hop() -> void:
	if is_hopping():
		return
	_hop = 0.0
	_place_hands()


func is_hopping() -> bool:
	return _hop >= 0.0


## Covers it in soot, for good.
func soot() -> void:
	if _soot_shader == null:
		_soot_shader = Shader.new()
		_soot_shader.code = SOOT_CODE
	var dark := ShaderMaterial.new()
	dark.shader = _soot_shader
	dark.set_shader_parameter(&"color", soot_color)
	dark.set_shader_parameter(&"strength", soot_strength)
	# An overlay: the elf's own materials are shared with every other elf.
	for node in _visual.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = dark


func _place_hands() -> void:
	var shown := Pose.UP if is_hopping() else _pose
	_hand_left.position = UP_LEFT if shown == Pose.UP else _left_down
	match shown:
		Pose.UP:
			_hand_right.position = UP_RIGHT
		Pose.WAVE:
			_hand_right.position = WAVE_RIGHT + Vector3.FORWARD * sin(_waving * wave_rate * TAU) * wave_swing
		_:
			_hand_right.position = _right_down
