extends GameTest
## Safe zones, where pests never step: the post office room (a SafeZone under
## the post office) and each fenced yard (a Home in group "yards").
## The post office room is checked on every layout of the board. Wild's
## cottages are open (no yard), so the yard checks run on a turned home the
## test builds: points inside the room and the yard are safe, the street isn't, and a point
## 0.2 m past a yard's front fence is safe only with a 0.3 m margin. A home
## without a yard isn't in "yards" and has no safe yard.
##
## Layouts are swapped in place (reload_on_switch off), saving the choice to a
## temporary file that's deleted afterwards.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const SAVE_PATH := "user://safe_zones_test_choice.cfg"
## How far past a yard's front fence the "just outside" point is (m).
const OUTSIDE := 0.2
## The margin pests use (Pest.safe_margin's default), which covers OUTSIDE.
const MARGIN := 0.3


func run() -> void:
	RunState.reset()
	var level := load_level(LEVEL)
	await wait_frames(3)
	var loader := level.get_node_or_null("LayoutLoader") as LayoutLoader
	check("the board has a LayoutLoader", loader != null)
	if loader == null:
		return
	loader.reload_on_switch = false
	loader.save_path = SAVE_PATH

	for i in loader.layouts.size():
		if i > 0:
			loader.next_layout()
			await wait_frames(2)
		var layout := loader.current()
		check("layout %d loads" % i, layout != null)
		if layout:
			_check_post_office(layout, i)
			_check_yards(layout, i)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	await _check_no_yard()


func _check_post_office(layout: Node, index: int) -> void:
	var office := layout.find_children("*", "", true, false).filter(
			func(n: Node) -> bool: return n.is_in_group("post_office")).front() as Node3D
	check("layout %d has a post office" % index, office != null)
	if office == null:
		return
	var zone := office.get_node_or_null("SafeZone") as SafeZone
	check("layout %d: the post office has a SafeZone in safe_zones" % index,
			zone != null and zone.is_in_group("safe_zones"))
	if zone == null:
		return
	var half := zone.size * 0.5
	var back := zone.center.y - half.y
	var front := zone.center.y + half.y
	# Inside: the middle, a back corner, and just behind the counter's front.
	for local: Vector3 in [Vector3(0, 0.5, 0), Vector3(-half.x + 0.1, 0, back + 0.1),
			Vector3(half.x - 0.1, 0, back + 0.1), Vector3(0, 0, 2.55)]:
		var p := office.to_global(local)
		check("layout %d: post office %s is safe" % [index, local],
				SafeZones.contains(self, p), "world %s" % p)
	# The street just in front of the counter, and just past a side wall.
	for local: Vector3 in [Vector3(0, 0, front + 0.5), Vector3(half.x + 0.5, 0, 0)]:
		var p := office.to_global(local)
		check("layout %d: post office %s, outside, isn't safe" % [index, local],
				_unsafe_or_village(layout, p), "world %s" % p)


func _check_yards(layout: Node, index: int) -> void:
	var homes := layout.find_children("*", "Home", true, false)
	check("layout %d has homes" % index, not homes.is_empty())
	for node in homes:
		var home := node as Home
		var tag := "layout %d %s" % [index, home.name]
		check("%s is in yards" % tag, home.is_in_group("yards") == home.has_yard,
				"has_yard %s" % home.has_yard)
		if home.has_yard:
			_check_yard(home, layout, tag)


## A fenced yard is safe, the street in front of it and past its side fence
## aren't. [param layout] may be null (a home built by the test).
func _check_yard(home: Home, layout: Node, tag: String) -> void:
	# Built from the home's facing, so a rect that ignores the turn fails.
	var facing := home.global_basis.z.normalized()
	var side := home.global_basis.x.normalized()
	var base := home.global_position
	var in_yard := base + facing * home.yard_depth * 0.5 + side * (home.width * 0.5 - 0.1)
	check("%s: a point in the yard is safe" % tag, SafeZones.contains(self, in_yard),
			"world %s" % in_yard)
	var past_fence := base + facing * (home.yard_depth + OUTSIDE)
	check("%s: %.1f m past the front fence isn't safe" % [tag, OUTSIDE],
			_unsafe_or_village(layout, past_fence), "world %s" % past_fence)
	check("%s: %.1f m past the front fence is safe with a %.1f m margin" % [tag, OUTSIDE, MARGIN],
			SafeZones.contains(self, past_fence, MARGIN), "world %s" % past_fence)
	var street := base + facing * (home.yard_depth + 0.6)
	check("%s: the street in front isn't safe" % tag,
			_unsafe_or_village(layout, street), "world %s" % street)
	var beside := base + facing * home.yard_depth * 0.5 + side * (home.width * 0.5 + OUTSIDE)
	check("%s: %.1f m past the side fence isn't safe" % [tag, OUTSIDE],
			not home.yard_contains(beside), "world %s" % beside)


## True when [param point] isn't safe, or lies in the layout's own
## VillageSafeZone (Wild's whole village side is safe, so "outside the room or
## yard" can't be told apart there).
func _unsafe_or_village(layout: Node, point: Vector3) -> bool:
	var village := layout.get_node_or_null(^"VillageSafeZone") as SafeZone if layout else null
	if village and village.contains(point):
		return true
	return not SafeZones.contains(self, point)


## A home built without a yard never joins "yards" and is never safe; one
## that gets a yard at runtime joins.
func _check_no_yard() -> void:
	var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
	home.has_yard = false
	home.position = Vector3(40, 0, 40)
	home.rotation.y = PI * 0.5  # turned, like the board's homes
	root.add_child(home)
	await wait_frames(2)
	check("a home with no yard isn't in yards", not home.is_in_group("yards"))
	var front := home.to_global(Vector3(0, 0, home.yard_depth * 0.5))
	check("a home with no yard has no safe yard", not SafeZones.contains(self, front),
			"world %s" % front)
	home.has_yard = true
	await wait_frames(2)
	check("giving it a yard puts it in yards", home.is_in_group("yards"))
	check("and its yard is safe then", SafeZones.contains(self, front), "world %s" % front)
	_check_yard(home, null, "a built home")
	home.queue_free()
