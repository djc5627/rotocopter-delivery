class_name CopterHorn
extends Node3D
## The horn on the board's copter, for honking: once the copter shows a good one in a version
## (show_horn()), and while the day runs (day_on). Otherwise it's out of use (is_in_use()) and
## no elf's button is for it. Elves, the Day and Copter all come to it. Must never refer to
## Elf, nor to anything that does (see DayBell), nor to Copter, which makes this node.
##
## Elves beside the copter's Body (distance_to(), horn_range) holding Use honk it (ElfPack,
## ElfReach.horn_in_reach): each calls work(delta) every physics frame it holds, so one takes
## honk_time and two half as long, with a ProgressRing over it. Once a frame passes with nobody
## at it, the progress is lost. A honk emits honked with the version, which the Day acts on.
## Then it recharges for recharge_time, whatever the honk did to the day's clock. Until that's
## over, an empty-handed press shakes it and pops up the seconds left (say_left()). Each day
## starts with it ready.
##
## To see: it sways a little while it's ready, and squashes and trembles as it's held. The honk
## kicks it up and blows it out, with rings and puffs from its mouth. Then it hangs, dull, and
## perks up with a bounce when it's ready again. Nothing about it is random.
##
## In group "copter_horns".

## It was honked, with the version it is.
signal honked(version: StringName)

const GROUP := &"copter_horns"
## The bottom of its coil, which it turns about, and the middle and the way of its mouth. All
## in the model's own space, where every version has them.
const PIVOT := Vector3(0.06, -0.2, 0.0)
const MOUTH := Vector3(-0.5, 0.01, 0.05)
const MOUTH_WAY := Vector3(-0.927, 0.352, 0.128)
## The sound each version's honk makes, and the colour of its rings.
const SOUNDS: Dictionary[StringName, StringName] = {&"freeze": &"horn_freeze", &"ready": &"horn_ready"}
const COLORS: Dictionary[StringName, Color] = {
	&"freeze": Color(0.74, 0.94, 1.0), &"ready": Color(1.0, 0.82, 0.3),
}

## Seconds one elf takes to honk it. Each extra elf holding adds the same rate again.
@export_range(0.05, 10.0, 0.05) var honk_time := 0.5
## Seconds from a honk until it can be honked again.
@export_range(0.0, 600.0, 1.0) var recharge_time := 60.0
## How far (flat, in m) from the copter's Body an elf can be to honk it.
@export_range(0.0, 5.0, 0.05) var horn_range := 1.3

@export_group("Look")
## How far it sways while it's ready (degrees), and how many times there and back a second.
@export_range(0.0, 45.0, 0.5) var idle_degrees := 5.0
@export_range(0.1, 10.0, 0.1) var idle_rate := 0.8
## As it's held: how far it trembles at the end (degrees), how many times a second, and how much
## it squashes (share of its height).
@export_range(0.0, 45.0, 0.5) var hold_degrees := 7.0
@export_range(0.1, 30.0, 0.5) var hold_rate := 11.0
@export_range(0.0, 0.8, 0.01) var hold_squash := 0.28
## The honk: how far it's kicked up (degrees), how much it stretches (share of its height), how
## many times it goes to and fro, and how long until it's still (s).
@export_range(0.0, 90.0, 1.0) var honk_degrees := 32.0
@export_range(0.0, 1.0, 0.01) var honk_stretch := 0.4
@export_range(0.5, 10.0, 0.5) var honk_swings := 2.5
@export_range(0.05, 3.0, 0.05) var honk_look_time := 0.8
## While it recharges: how far it hangs (degrees), how small it is (share of its size), what
## colour it's dulled with and how strongly, and how long it takes to droop (s).
@export_range(0.0, 90.0, 1.0) var droop_degrees := 38.0
@export_range(0.1, 1.0, 0.01) var droop_size := 0.84
@export var dull_color := Color(0.38, 0.36, 0.42)
@export_range(0.0, 1.0, 0.01) var dull_strength := 0.55
@export_range(0.05, 3.0, 0.05) var droop_time := 0.5
## How much it stretches as it perks up (share of its height), and for how long (s).
@export_range(0.0, 1.0, 0.01) var perk_stretch := 0.35
@export_range(0.05, 3.0, 0.05) var perk_time := 0.7
## How far a press that can't honk it shakes it (degrees), and for how long (s).
@export_range(0.0, 45.0, 0.5) var shake_degrees := 12.0
@export_range(0.05, 3.0, 0.05) var shake_time := 0.45
## Where the ring that shows the hold is, and the seconds left pop up, from the horn's place (m):
## past its mouth, clear of the propeller. And how big the ring is (m), and the seconds.
@export var over := Vector3(-0.75, 1.0, 0.3)
@export_range(0.1, 2.0, 0.05) var ring_radius := 0.55
@export_range(8, 256) var left_font_size := 64
## The rings out of its mouth: how many, how long each takes (s), how far it gets and how big it
## is there (m).
@export_range(0, 10) var waves := 3
@export_range(0.05, 3.0, 0.05) var wave_time := 0.6
@export_range(0.0, 10.0, 0.1) var wave_reach := 2.2
@export_range(0.1, 5.0, 0.05) var wave_radius := 0.95
## How big the puffs out of its mouth get (m).
@export_range(0.0, 1.0, 0.01) var puff_size := 0.2
@export_group("")

## Whether the day is running (the Day says). It's ready as one starts.
var day_on := false:
	set(value):
		if value and not day_on:
			_left = 0.0
			_progress = 0.0
		day_on = value

## The copter's solid box.
var _body: CollisionShape3D
## The horn in the copter's place for it, how it sits when it's still, and which version it is.
## No model and no version while it's junk or missing.
var _model: Node3D
var _rest := Transform3D.IDENTITY
var _version: StringName = &""
## How far the honk has got, 0 to 1, and whether an elf has worked at it since the last frame.
var _progress := 0.0
var _worked := false
## Seconds left to recharge.
var _left := 0.0
var _ring: ProgressRing

## Seconds its look runs for, and those left of the copter moving the model itself.
var _time := 0.0
var _still_left := 0.0
## How far it hangs, 0 to 1, and seconds left of the honk, the perking up and the shake.
var _droop := 0.0
var _honk_left := 0.0
var _perk_left := 0.0
var _shake_left := 0.0
var _dull := StandardMaterial3D.new()
var _waves: Array[MeshInstance3D] = []


func _ready() -> void:
	# After the elves, whose holds it counts, and before the Day.
	process_physics_priority = 50
	add_to_group(GROUP)
	_ring = ProgressRing.new()
	_ring.name = "HoldRing"
	_ring.height = 0.0
	_ring.radius = ring_radius
	add_child(_ring)
	_dull.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dull.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


## Call it first: [param body] is what's solid of the copter.
func setup(body: CollisionShape3D) -> void:
	_body = body


## The copter shows [param model], sitting at [param rest] in its place, as [param version]. No
## version: it can't be honked, and isn't moved.
func show_horn(model: Node3D, rest: Transform3D, version: StringName) -> void:
	_model = model if version != &"" else null
	_rest = rest
	_version = version
	_progress = 0.0
	_left = 0.0
	_droop = 0.0
	_honk_left = 0.0
	_perk_left = 0.0
	_shake_left = 0.0


## Leaves the model to the copter for [param seconds].
func hold_still(seconds: float) -> void:
	_still_left = seconds


## The model that's honked, or null.
func model() -> Node3D:
	return _model if is_instance_valid(_model) else null


func version() -> StringName:
	return _version


## Whether it's one that can be honked, now or once it has recharged.
func is_in_use() -> bool:
	return day_on and _version != &"" and model() != null


func can_honk() -> bool:
	return is_in_use() and _left <= 0.0


## Seconds until it can be honked again.
func seconds_left() -> float:
	return _left


## How far the honk has got (0 to 1).
func progress() -> float:
	return _progress


## The ring over it that shows that.
func hold_ring() -> ProgressRing:
	return _ring


## The nearest place on the copter's Body to [param from] (world), at its height.
func nearest_point(from: Vector3) -> Vector3:
	if _body == null:
		return Vector3(global_position.x, from.y, global_position.z)
	var half := (_body.shape as BoxShape3D).size * 0.5
	var at := _body.global_transform.affine_inverse() * from
	at.x = clampf(at.x, -half.x, half.x)
	at.z = clampf(at.z, -half.z, half.z)
	return _body.global_transform * at


## How far (flat, in m) [param from] is from the copter's Body.
func distance_to(from: Vector3) -> float:
	return from.distance_to(nearest_point(from))


## One elf's honking for [param delta] seconds. True on the call that honks it. Nothing happens
## while it can't be honked.
func work(delta: float) -> bool:
	if not can_honk():
		return false
	_worked = true
	_progress += delta / honk_time
	# Seconds of whole frames don't add up to quite 1.
	if _progress < 0.999:
		return false
	_progress = 0.0
	_left = recharge_time
	_honk_left = honk_look_time
	Sfx.play(SOUNDS.get(_version, &"flight_honk"))
	_blow()
	honked.emit(_version)
	return true


## Shakes it and pops up how long it needs: "42 s".
func say_left() -> void:
	_shake_left = shake_time
	FloatingText.spawn(self, "%d s" % ceili(_left), to_global(over),
			Color.WHITE, left_font_size)


func _physics_process(delta: float) -> void:
	if not _worked:
		_progress = 0.0
	_worked = false
	if day_on and _left > 0.0:
		_left = maxf(_left - delta, 0.0)
		if _left < 0.001:
			_left = 0.0
			_perk_left = perk_time


func _process(delta: float) -> void:
	_ring.set_progress(_progress, self)
	_ring.global_position = to_global(over)
	_move_waves(delta)
	if _still_left > 0.0:
		_still_left -= delta
		return
	if model() == null:
		return
	_time += delta
	_honk_left = maxf(_honk_left - delta, 0.0)
	_perk_left = maxf(_perk_left - delta, 0.0)
	_shake_left = maxf(_shake_left - delta, 0.0)
	# It droops once the honk is over, and is up again at once.
	var hangs := is_in_use() and _left > 0.0 and _honk_left <= 0.0
	_droop = move_toward(_droop, 1.0 if hangs else 0.0, delta / (droop_time if hangs else perk_time * 0.25))
	_pose()


## Turns and squashes it about the bottom of its coil.
func _pose() -> void:
	var degrees := droop_degrees * smoothstep(0.0, 1.0, _droop)
	var tall := 1.0
	if _progress > 0.0:
		degrees += hold_degrees * _progress * sin(TAU * hold_rate * _time)
		tall -= hold_squash * _progress
	elif can_honk():
		degrees += idle_degrees * sin(TAU * idle_rate * _time)
	if _honk_left > 0.0:
		var gone := 1.0 - _honk_left / honk_look_time
		var wave := cos(gone * TAU * honk_swings) * (1.0 - gone) * (1.0 - gone)
		degrees -= honk_degrees * wave
		tall += honk_stretch * wave
	if _perk_left > 0.0:
		var gone := 1.0 - _perk_left / perk_time
		tall += perk_stretch * sin(gone * TAU * 1.5) * (1.0 - gone)
	if _shake_left > 0.0:
		degrees += shake_degrees * sin(TAU * 7.0 * _shake_left) * _shake_left / shake_time
	var wide := 1.0 / sqrt(tall)
	var size := Vector3(wide, tall, wide) * lerpf(1.0, droop_size, _droop)
	var pivot := _rest * PIVOT
	_model.transform = Transform3D(Basis(Vector3.BACK, deg_to_rad(degrees)) * Basis.from_scale(size), pivot) \
			* Transform3D(Basis.IDENTITY, -pivot) * _rest
	_dull.albedo_color = Color(dull_color, dull_strength * _droop)
	var overlay: Material = _dull if _droop > 0.0 else null
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if mesh.material_overlay != overlay:
			mesh.material_overlay = overlay


## Rings and puffs out of its mouth.
func _blow() -> void:
	var color: Color = COLORS.get(_version, Color.WHITE)
	var at := _model.global_transform * MOUTH
	HitPuff.spawn(self, at, Vector3.LEFT, 0.35, puff_size, 0.55, color.lerp(Color.WHITE, 0.5))
	for old in _waves:
		old.queue_free()
	_waves.clear()
	for i in waves:
		var wave := MeshInstance3D.new()
		wave.name = "Wave%d" % i
		var torus := TorusMesh.new()
		torus.inner_radius = 0.86
		torus.outer_radius = 1.0
		torus.ring_segments = 8
		torus.rings = 36
		wave.mesh = torus
		wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var look := StandardMaterial3D.new()
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.albedo_color = color
		wave.material_override = look
		wave.top_level = true
		# How long it has been on its way: the first now, the others after it.
		wave.set_meta(&"age", -i * wave_time * 0.25)
		wave.visible = false
		add_child(wave)
		_waves.append(wave)


func _move_waves(delta: float) -> void:
	if _waves.is_empty():
		return
	var parent := (_model.get_parent() as Node3D).global_transform if model() else global_transform
	var from := parent * _rest * MOUTH
	var way := (parent.basis * _rest.basis * MOUTH_WAY).normalized()
	for wave: MeshInstance3D in _waves.duplicate():
		var age: float = wave.get_meta(&"age") + delta
		wave.set_meta(&"age", age)
		var share := age / wave_time
		if share >= 1.0:
			_waves.erase(wave)
			wave.queue_free()
			continue
		wave.visible = share >= 0.0
		if not wave.visible:
			continue
		var out := 1.0 - (1.0 - share) * (1.0 - share)
		var across := way.cross(Vector3.BACK).normalized()
		wave.global_transform = Transform3D(Basis(across, way, across.cross(way))
				* Basis.from_scale(Vector3.ONE * lerpf(0.3, wave_radius, out)), from + way * wave_reach * out)
		(wave.material_override as StandardMaterial3D).albedo_color.a = 1.0 - share * share
