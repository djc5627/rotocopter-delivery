class_name MapBackdrop
extends Control
## What's behind the map's clock face: a night cut out of paper, as in a pop-up book. Hills
## of pines, stars on strings, and cogs turning in the sky, a gold one for the moon. It has
## to stay darker and calmer than the words over it.
##
## Chosen by the user from mocks (docs/project/specs/copter_flight/map_night.jpg). Sizes are
## in pixels at the 1152x648 base size. lay_out() makes it all for a screen, and show_at()
## turns the cogs and swings the stars.

const BASE := Vector2(1152.0, 648.0)
const SKY := Color("6a5a86")
## The sheet in front of the sky, with a cloudy hole in it.
const CURTAIN := Color("56487a")
const FAR_HILL := Color("463a63")
const FAR_PINE := Color("3b3057")
const NEAR_HILL := Color("332a4d")
const NEAR_PINE := Color("2a2241")
const DARK := Color("1c1526")
const COG_SHADOW := Color("342a49")
const STAR := Color("f7df9c")
const STAR_SHADOW := Color("2c2340")
const STRING := Color(0.804, 0.737, 0.878, 0.55)
const FACE_SHADOW := Color(0.11, 0.08, 0.16, 0.45)
const FACE_SHADOW_AT := Vector2(6.0, 24.0)

## The cogs. Where: from the left edge, or from the right one if it's under 0, and from the
## top or the bottom likewise. Those from the bottom stand behind the hills. The turn is in
## radians a second.
const COGS: Array[Dictionary] = [
	{at = Vector2(120.0, 106.0), radius = 82.0, teeth = 14, spokes = 6, turn = 0.12, color = Color("e9c77b")},
	{at = Vector2(-106.0, 92.0), radius = 60.0, teeth = 12, spokes = 5, turn = -0.16, color = Color("9684b8")},
	{at = Vector2(-194.0, 20.0), radius = 46.0, teeth = 9, spokes = 5, turn = 0.21, color = Color("83719f")},
	{at = Vector2(66.0, -136.0), radius = 74.0, teeth = 13, spokes = 5, turn = -0.14, color = Color("54466f")},
	{at = Vector2(-56.0, -168.0), radius = 88.0, teeth = 15, spokes = 6, turn = 0.12, color = Color("54466f")},
	{at = Vector2(196.0, -88.0), radius = 56.0, teeth = 10, spokes = 5, turn = 0.18, color = Color("63547f")},
]
## The stars: from the left or right edge as the cogs, how far down they hang, and how big.
const STARS: Array[Vector3] = [Vector3(224.0, 92.0, 15.0), Vector3(266.0, 40.0, 10.0), Vector3(22.0, 176.0, 11.0),
		Vector3(-294.0, 60.0, 11.0), Vector3(-30.0, 178.0, 13.0), Vector3(-216.0, 128.0, 9.0), Vector3(-172.0, 172.0, 10.0)]
## How far the stars swing (radians), and how fast.
const SWING := 0.05
const SWING_RATE := 0.9
## The rows of pines: how far apart they are, and the least and most they stand high.
const FAR_ROW := Vector3(82.0, 66.0, 110.0)
const NEAR_ROW := Vector3(72.0, 40.0, 70.0)
## No far pines this near the middle: they'd be behind the face.
const BEHIND_FACE := 245.0

var _cogs: Array[PaperCut] = []
var _stars: Array[Node2D] = []
var _made_for := Vector2.ZERO
var _face_shadow := Rect2()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The curtain and hills go on past the screen.
	clip_contents = true


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), SKY)


## Makes it for a screen of [param screen] px, with the clock's shadow under [param face].
func lay_out(screen: Vector2, face: Rect2) -> void:
	size = screen
	if screen != _made_for:
		_made_for = screen
		_make()
	if face != _face_shadow:
		_face_shadow = face
		get_node("FaceShadow").queue_redraw()


## Has the cogs and stars as they are at [param t] seconds.
func show_at(t: float) -> void:
	for i in _cogs.size():
		_cogs[i].turn = t * float(COGS[i].turn)
	for i in _stars.size():
		_stars[i].rotation = sin(t * SWING_RATE + i * 1.9) * SWING


## The cogs, in the order of COGS (for tests).
func cogs() -> Array[PaperCut]:
	return _cogs


func _make() -> void:
	for child in get_children():
		child.free()
	_cogs.clear()
	_stars.clear()
	add_child(PaperCut.new(_curtain(), CURTAIN, DARK, CURTAIN.lightened(0.16), Vector2(3.0, 11.0), Vector2(0.0, 3.0)))
	for about in COGS:
		var cog := PaperCut.new(PaperCut.cog(about.radius, about.teeth, about.spokes), about.color, COG_SHADOW)
		cog.position = _from_edges(about.at)
		add_child(cog)
		_cogs.append(cog)
	for i in STARS.size():
		_hang_star(STARS[i])
	_add_hill(size.y - 112.0, 16.0, 1.0, FAR_HILL, FAR_PINE, FAR_ROW, BEHIND_FACE)
	_add_hill(size.y - 60.0, 12.0, 3.2, NEAR_HILL, NEAR_PINE, NEAR_ROW, 0.0)
	var shadow := Node2D.new()
	shadow.name = "FaceShadow"
	shadow.draw.connect(func() -> void:
			shadow.draw_set_transform(_face_shadow.get_center() + FACE_SHADOW_AT, 0.0, _face_shadow.size * 0.5)
			shadow.draw_circle(Vector2.ZERO, 1.0, FACE_SHADOW))
	add_child(shadow)


func _from_edges(at: Vector2) -> Vector2:
	return Vector2(at.x if at.x >= 0.0 else size.x + at.x, at.y if at.y >= 0.0 else size.y + at.y)


## All of the screen but a big hole with a cloudy edge, in pieces round it.
func _curtain() -> Array[PackedVector2Array]:
	var middle := size * Vector2(0.5, 0.45)
	var radii := size / BASE * Vector2(500.0, 330.0)
	var pieces := 208
	var puffs := 26
	var edge := PackedVector2Array()
	for i in pieces:
		var angle := i * TAU / pieces
		var uneven := 1.0 + 0.035 * absf(sin(angle * puffs * 0.5)) + 0.03 * sin(angle * 3.0 + 2.0)
		edge.append(Vector2.from_angle(angle) * radii * uneven)
	var shapes: Array[PackedVector2Array] = []
	for i in pieces:
		var a := edge[i]
		var b := edge[(i + 1) % pieces]
		var out := size.length()
		shapes.append(PackedVector2Array([middle + a, middle + b, middle + b.normalized() * out,
				middle + a.normalized() * out]))
	return shapes


func _hang_star(about: Vector3) -> void:
	# It swings from above the screen's top.
	var hung := Node2D.new()
	hung.position = _from_edges(Vector2(about.x, 0.0)) + Vector2(0.0, -10.0)
	var string := Line2D.new()
	string.points = PackedVector2Array([Vector2.ZERO, Vector2(0.0, about.y + 10.0)])
	string.width = 1.5
	string.default_color = STRING
	string.antialiased = true
	hung.add_child(string)
	var star := PaperCut.new([PaperCut.star(about.z)], STAR, STAR_SHADOW, STAR.darkened(0.25), Vector2(2.0, 4.0),
			Vector2(0.0, 1.5))
	star.position.y = about.y + 10.0
	hung.add_child(star)
	add_child(hung)
	_stars.append(hung)


## A hill right across about [param y] px down, [param waves] px up and down from
## [param start], and a [param row] of pines on it, but none [param clear] px from the middle.
func _add_hill(y: float, waves: float, start: float, hill: Color, pine: Color, row: Vector3, clear: float) -> void:
	var top := func(x: float) -> float: return y + sin(x * 0.006 + start) * waves + sin(x * 0.017 + start * 2.0) * waves * 0.35
	var land := PackedVector2Array()
	var x := -20.0
	while x < size.x + 40.0:
		land.append(Vector2(x, top.call(x)))
		x += 20.0
	land.append(Vector2(x, size.y + 40.0))
	land.append(Vector2(-20.0, size.y + 40.0))
	add_child(PaperCut.new([land], hill, Color(DARK, 0.5), hill.lightened(0.18), Vector2(0.0, -7.0), Vector2(0.0, -2.5)))
	var pines: Array[PackedVector2Array] = []
	for i in ceili(size.x / row.x) + 1:
		var at := i * row.x + _noise(i + roundi(y - size.y)) * 28.0 - 12.0
		if absf(at - size.x * 0.5) >= clear:
			pines.append(PaperCut.pine(Vector2(at, float(top.call(at)) + 13.0),
					lerpf(row.y, row.z, _noise(i * 3 + roundi(row.x)))))
	add_child(PaperCut.new(pines, pine, DARK, pine.lightened(0.12), Vector2(3.0, 5.0), Vector2(1.0, 1.0)))


## Always the same for the same [param i], from 0 to 1.
static func _noise(i: int) -> float:
	return fposmod(sin(i * 127.1) * 43758.5, 1.0)
