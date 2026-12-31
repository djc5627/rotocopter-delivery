class_name PartShow
extends Node3D
## The moment a won part goes on the copter, told what time it is by play() each frame.
##
## take() gives it the part out of the bursting crate: glowing gold it rises, hangs over the
## copter turning, and drops, to be exactly in its place at the slam. Just before that the
## junk one is knocked off (Copter.knock_off()) and tumbles away. At the slam the camera is
## nudged, and a gold ring sweeps from the copter over the board. Every player it passes
## cheers with the version's title over them, and every waiting customer hops: whoever is in
## groups "players" and "characters" and has a cheer(). What the copter itself does at the
## slam is Copter.slam_on(), which isn't called from here.
##
## Nothing is solid, random or stopped for it. It frees itself once the ring is off the
## board, or when the copter goes. It's in world space, so put it under the origin or a plain
## Node. Must never refer to Elf (see DayBell), and Copter must never refer to it.

## Fraction of the hang over which the glow comes up.
const GLOW_IN := 0.25
## Each elf's title is at least this far from another's (m, across), or it goes above it.
const TITLE_ROOM := 2.6
const TITLE_STEP := 0.7
## A tumbling part bouncing slower than this lies still (m/s).
const STILL_SPEED := 0.6

## A round glow that always faces the camera, a bit behind where it is.
const HALO_CODE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled;

uniform vec4 color : source_color = vec4(1.0);
uniform float strength = 1.0;
// How far behind its middle it is, seen from the camera (m).
uniform float behind = 0.8;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	VERTEX = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz + vec3(VERTEX.xy * size, -behind);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float near = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = color.rgb;
	ALPHA = strength * near * near * (3.0 - 2.0 * near);
}
"
## A flat square 2 m across, scaled to the ring's reach.
const RING_CODE := "
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;

uniform vec4 color : source_color = vec4(1.0);
uniform vec4 core_color : source_color = vec4(1.0);
uniform float strength = 1.0;
// How far the square reaches, the middle of the ring's band, half its width and how long
// the glow behind it is (m).
uniform float reach = 1.0;
uniform float radius = 0.5;
uniform float half_width = 0.4;
uniform float trail = 2.0;

void fragment() {
	float past = length(UV - 0.5) * 2.0 * reach - radius;
	float blur = max(fwidth(past), 0.02);
	float band = 1.0 - smoothstep(half_width - blur, half_width + blur, abs(past));
	float core = 1.0 - smoothstep(half_width * 0.25 - blur, half_width * 0.25 + blur, abs(past));
	float glow = past < 0.0 ? clamp(1.0 + past / trail, 0.0, 1.0) : 0.0;
	ALBEDO = mix(color.rgb, core_color.rgb, core);
	ALPHA = strength * max(band * 0.9, glow * glow * 0.45);
}
"

@export_group("The part")
## Seconds after the crate was filled that it hangs still over the copter.
@export_range(0.0, 5.0, 0.01) var hang_time := 0.55
## How high over the ground it hangs, above its place (over the propeller, whichever part it
## is), and how much higher than that it swoops on the way (m).
@export_range(0.0, 10.0, 0.05) var hang_height := 5.0
@export_range(0.0, 5.0, 0.05) var rise_arc := 0.7
## How much bigger it is while it hangs, as a share.
@export_range(0.0, 2.0, 0.05) var hang_grow := 0.35
## Whole turns it makes from the crate to its place.
@export_range(0, 5, 1) var turns := 1
## How far (m) it bobs up and down as it hangs, and how fast (radians a second).
@export_range(0.0, 1.0, 0.01) var bob := 0.12
@export_range(0.0, 30.0, 0.5) var bob_speed := 9.0
## Seconds it takes to drop from there into its place.
@export_range(0.01, 2.0, 0.01) var drop_time := 0.23

@export_group("The glow")
## How gold it's tinted (0 to 1), how big the halo round it is (m) and how strong.
@export_range(0.0, 1.0, 0.05) var glow_tint := 0.65
@export_range(0.0, 6.0, 0.05) var halo_radius := 2.3
@export_range(0.0, 1.0, 0.05) var halo_strength := 0.85

@export_group("The junk part")
## Seconds before the slam that it's knocked off, how long it tumbles, and for how much of
## that it shrinks away at the end.
@export_range(0.0, 2.0, 0.01) var knock_before := 0.18
@export_range(0.05, 5.0, 0.05) var knock_time := 1.5
@export_range(0.01, 2.0, 0.05) var knock_shrink := 0.35
## How far it gets (m), mostly to the front and this much to the burst crate's side for each
## metre to the front: between the crates.
@export_range(0.0, 10.0, 0.1) var knock_reach := 4.5
@export_range(0.0, 3.0, 0.05) var knock_side := 0.45
## How fast it's knocked up (m/s), how fast it falls (m/s2), and how much of its speed a
## bounce keeps.
@export_range(0.0, 10.0, 0.1) var knock_up := 2.5
@export_range(1.0, 50.0, 0.5) var knock_fall := 18.0
@export_range(0.0, 0.9, 0.05) var knock_bounce := 0.5
## Whole turns it tumbles a second, and how high its middle is lying on the ground (m).
@export_range(0.0, 5.0, 0.1) var knock_spin := 1.3
@export_range(0.0, 2.0, 0.05) var knock_rest := 0.35

@export_group("The ring")
## How fast it goes (m/s), where it starts to fade and where it's gone, from the copter (m).
@export_range(0.1, 50.0, 0.5) var ring_speed := 11.0
@export_range(0.0, 100.0, 0.5) var ring_fade_from := 27.0
@export_range(0.1, 100.0, 0.5) var ring_reach := 34.0
## Half how wide its band is, and how long the glow behind it is (m).
@export_range(0.01, 3.0, 0.01) var ring_half_width := 0.32
@export_range(0.01, 10.0, 0.1) var ring_trail := 2.4
## How high over the ground it lies (m): over the paths, water, bridges and the beetles'
## circles.
@export_range(0.0, 1.0, 0.01) var ring_height := 0.12
@export var ring_core_color := Color(1.0, 0.96, 0.78)
## The title over each elf: its font size, how high it starts (m) and how many seconds longer
## than other popups it stays.
@export_range(8, 512, 1) var title_font_size := 56
@export_range(0.0, 6.0, 0.05) var title_height := 2.2
@export_range(0.0, 10.0, 0.1) var title_hold := 0.5
## How much higher it starts over one with something in its arms, which has a bubble (m).
@export_range(0.0, 6.0, 0.05) var title_over_load := 3.0

@export_group("The camera")
## How far the slam nudges the picture, in pixels of the base window.
@export_range(0.0, 50.0, 0.5) var nudge := 10.0

## The squares and shaders, the same for every show.
static var _halo_square: QuadMesh
static var _halo_shader: Shader
static var _ring_square: PlaneMesh
static var _ring_shader: Shader

var _copter: Copter
var _part_id: StringName
var _title := ""
## Seconds after the crate was filled that the part is in its place.
var _slam_time := 0.0
## The part in the air, where it set off from, and when.
var _part: Node3D
var _part_from := Transform3D.IDENTITY
var _part_since := 0.0
var _tint: StandardMaterial3D
var _halo: MeshInstance3D
## 1 to the right of the copter, -1 to the left: which crate the part came from.
var _side := 1.0
var _junk: Node3D
var _junk_from := Transform3D.IDENTITY
var _has_knocked := false
var _has_slammed := false
## Where the ring comes from (on the ground).
var _middle := Vector3.ZERO
var _ring: MeshInstance3D
## Whoever the ring has passed, by instance id, and the titles over the elves among them.
var _passed: Dictionary[int, bool] = {}
var _titles: Array[Label3D] = []


## Call it first: [param version] of the part [param part_id] is going on [param copter],
## [param slam_time] s after its crate was filled.
func setup(copter: Copter, part_id: StringName, version: PartVersion, slam_time: float) -> void:
	_copter = copter
	_part_id = part_id
	_title = version.title + "!"
	_slam_time = slam_time


## Takes [param model] over from its crate, [param elapsed] s after that was filled. Freed at
## the slam.
func take(model: Node3D, elapsed: float) -> void:
	if model == null or not is_instance_valid(_copter):
		return
	model.reparent(self)
	_part = model
	_part_from = model.global_transform
	_part_since = elapsed
	_side = signf(_part_from.origin.x - _copter.global_position.x)
	_tint = StandardMaterial3D.new()
	_tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		# The parts of a joined model are left with no mesh.
		if node.mesh:
			node.material_overlay = _tint
	_halo = _make_halo()
	add_child(_halo)
	_fly(elapsed)


## Shows how it all is [param elapsed] s after the crate was filled.
func play(elapsed: float) -> void:
	if not is_instance_valid(_copter):
		queue_free()
		return
	if elapsed < _slam_time:
		_fly(elapsed)
	if not _has_knocked and elapsed >= _slam_time - knock_before:
		_knock()
	_tumble(elapsed - (_slam_time - knock_before))
	if elapsed < _slam_time:
		return
	if not _has_slammed:
		_slam()
	var radius := (elapsed - _slam_time) * ring_speed
	_sweep(radius)
	if radius >= ring_reach and not is_instance_valid(_junk):
		queue_free()


## Where the part is (world) [param elapsed] s after the crate was filled, once it's taken.
func part_at(elapsed: float) -> Transform3D:
	var home := _copter.fit_at(_part_id)
	var risen := 1.0 - pow(1.0 - _share(elapsed, _part_since, hang_time), 3.0)
	var dropped := pow(_share(elapsed, _slam_time - drop_time, _slam_time), 2.0)
	var over := Vector3(home.origin.x, _copter.global_position.y + hang_height, home.origin.z)
	var at := _part_from.origin.lerp(over, risen) + Vector3.UP * rise_arc * sin(risen * PI)
	at.y += bob * sin(maxf(elapsed - hang_time, 0.0) * bob_speed)
	at = at.lerp(home.origin, dropped)
	var size := _part_from.basis.get_scale().lerp(home.basis.get_scale(), risen)
	size *= 1.0 + hang_grow * risen * (1.0 - dropped)
	var facing := _part_from.basis.get_rotation_quaternion().slerp(home.basis.get_rotation_quaternion(), risen)
	var spin := TAU * turns * _share(elapsed, _part_since, _slam_time)
	return Transform3D(Basis(Vector3.UP, spin) * Basis(facing) * Basis.from_scale(size), at)


## The part in the air, or null before the crate bursts and from the slam on.
func flying_part() -> Node3D:
	return _part if is_instance_valid(_part) else null


## The junk part tumbling away, or null.
func junk() -> Node3D:
	return _junk if is_instance_valid(_junk) else null


func _fly(elapsed: float) -> void:
	if not is_instance_valid(_part):
		return
	_part.global_transform = part_at(elapsed)
	var glow := _share(elapsed, _part_since, lerpf(_part_since, hang_time, GLOW_IN))
	var dropped := pow(_share(elapsed, _slam_time - drop_time, _slam_time), 2.0)
	glow *= 1.0 - dropped
	_tint.albedo_color = Color(CopterBook.GOLD, glow_tint * glow)
	_halo.global_position = _part.global_position
	(_halo.material_override as ShaderMaterial).set_shader_parameter(&"strength", halo_strength * glow)


func _knock() -> void:
	_has_knocked = true
	_junk = _copter.knock_off(_part_id, self)
	if _junk:
		_junk_from = _junk.global_transform
		Sfx.play(&"lid_clatter")


## Has the junk part where it is [param time] s after it was knocked off.
func _tumble(time: float) -> void:
	if not is_instance_valid(_junk):
		return
	if time >= knock_time:
		_junk.queue_free()
		_junk = null
		return
	var way := Vector3(_side * knock_side, 0.0, 1.0).normalized()
	# Knocked away hard, then slower.
	var left := 1.0 - time / knock_time
	var at := _junk_from.origin + way * knock_reach * (1.0 - left * left)
	at.y = knock_rest + _bounce(time, _junk_from.origin.y - knock_rest)
	var small := 1.0 - smoothstep(knock_time - knock_shrink, knock_time, time)
	var tumbled := Basis(Vector3.UP.cross(way), TAU * knock_spin * time)
	_junk.global_transform = Transform3D(tumbled * _junk_from.basis * Basis.from_scale(Vector3.ONE * maxf(small, 0.01)), at)


## How high something is [param time] s after it was knocked up from [param high] (m) over
## where it lies.
func _bounce(time: float, high: float) -> float:
	var speed := knock_up
	high = maxf(high, 0.0)
	while true:
		var in_air := (speed + sqrt(speed * speed + 2.0 * knock_fall * high)) / knock_fall
		if time < in_air:
			return maxf(high + speed * time - 0.5 * knock_fall * time * time, 0.0)
		time -= in_air
		speed = (knock_fall * in_air - speed) * knock_bounce
		high = 0.0
		if speed < STILL_SPEED:
			break
	return 0.0


func _slam() -> void:
	_has_slammed = true
	for node: Variant in [_part, _halo]:
		if is_instance_valid(node):
			(node as Node).queue_free()
	_part = null
	_halo = null
	_middle = Vector3(_copter.global_position.x, 0.0, _copter.global_position.z)
	_ring = _make_ring()
	add_child(_ring)
	_ring.global_transform = Transform3D(Basis.from_scale(Vector3(ring_reach, 1.0, ring_reach)),
			_middle + Vector3.UP * ring_height)
	var rig := get_tree().get_first_node_in_group(&"camera_rigs")
	if rig and rig.has_method(&"nudge"):
		rig.call(&"nudge", nudge)


## Has the ring [param radius] m out, and cheers whoever it has just got to.
func _sweep(radius: float) -> void:
	var look := _ring.material_override as ShaderMaterial
	look.set_shader_parameter(&"radius", radius)
	look.set_shader_parameter(&"strength", 1.0 - smoothstep(ring_fade_from, ring_reach, radius))
	for group: StringName in [&"players", &"characters"]:
		for node in get_tree().get_nodes_in_group(group):
			var who := node as Node3D
			if who == null or _passed.has(who.get_instance_id()):
				continue
			var away := who.global_position - _middle
			away.y = 0.0
			if away.length() > radius:
				continue
			_passed[who.get_instance_id()] = true
			# Somebody who comes out behind it has missed it.
			if radius - away.length() > 1.0:
				continue
			if who.has_method(&"cheer"):
				who.call(&"cheer")
			if group == &"players":
				_say_title(who)


## Pops the title up over [param who], over the title of anyone close by.
func _say_title(who: Node3D) -> void:
	var at := who.global_position + Vector3.UP * title_height
	if who.has_method(&"is_carrying") and who.call(&"is_carrying"):
		at.y += title_over_load
	# A freed one is no Label3D any more.
	_titles = _titles.filter(func(label: Variant) -> bool: return is_instance_valid(label))
	for label in _titles:
		var apart := label.global_position - at
		if absf(apart.x) < TITLE_ROOM and absf(apart.y) < TITLE_STEP and absf(apart.z) < TITLE_STEP:
			at.y = label.global_position.y + TITLE_STEP
	var title := FloatingText.spawn(who, _title, at, CopterBook.GOLD, title_font_size,
			FloatingText.OUTLINE_COLOR, -1, title_hold)
	title.render_priority = Copter.TITLE_PRIORITY
	title.outline_render_priority = Copter.TITLE_PRIORITY - 1
	_titles.append(title)


func _make_halo() -> MeshInstance3D:
	if _halo_square == null:
		_halo_square = QuadMesh.new()
		_halo_square.size = Vector2.ONE * 2.0
		_halo_shader = Shader.new()
		_halo_shader.code = HALO_CODE
	var halo := _make_flat(_halo_square, _halo_shader)
	halo.name = "Halo"
	halo.scale = Vector3.ONE * halo_radius
	# It turns to the camera in its shader.
	halo.extra_cull_margin = 2.0
	return halo


func _make_ring() -> MeshInstance3D:
	if _ring_square == null:
		_ring_square = PlaneMesh.new()
		_ring_square.size = Vector2.ONE * 2.0
		_ring_shader = Shader.new()
		_ring_shader.code = RING_CODE
	var ring := _make_flat(_ring_square, _ring_shader)
	ring.name = "Ring"
	var look := ring.material_override as ShaderMaterial
	look.set_shader_parameter(&"core_color", ring_core_color)
	look.set_shader_parameter(&"reach", ring_reach)
	look.set_shader_parameter(&"half_width", ring_half_width)
	look.set_shader_parameter(&"trail", ring_trail)
	# Over a beetle's circle and strip, which are see-through too.
	look.render_priority = 2
	return ring


func _make_flat(square: Mesh, shader: Shader) -> MeshInstance3D:
	var flat := MeshInstance3D.new()
	flat.mesh = square
	flat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := ShaderMaterial.new()
	look.shader = shader
	look.set_shader_parameter(&"color", CopterBook.GOLD)
	flat.material_override = look
	return flat


## How far [param time] is from [param from] to [param to], 0 to 1.
static func _share(time: float, from: float, to: float) -> float:
	return clampf((time - from) / maxf(to - from, 0.001), 0.0, 1.0)
