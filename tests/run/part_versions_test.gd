extends GameTest
## The versions a good copter part comes in (data/copter/versions/): their ids, texts and
## models, which one RunState remembers winning, and the part the crates offer each day.

## Each part's versions, in order.
const VERSIONS := {
	&"engine": [&"six", &"light"],
	&"propeller": [&"lob", &"wind"],
}


func run() -> void:
	RunState.reset()
	_test_versions()
	_test_model_at()
	_test_winning()
	_test_forgetting()
	_test_crate_offer()
	RunState.reset()


func _test_versions() -> void:
	for part in CopterBook.book().parts:
		var ids := part.versions.map(func(version: PartVersion) -> StringName: return version.id)
		var wanted: Array = VERSIONS.get(part.id, [])
		check("%s has its versions" % part.id, ids == wanted, str(ids))
		for version in part.versions:
			check("%s is found by its id" % version.id, part.version(version.id) == version)
			check("%s has a title and a line" % version.id, version.title != "" and version.line != "",
					"\"%s\" / \"%s\"" % [version.title, version.line])
			var model := version.model.instantiate() if version.model else null
			check("%s has a toy model" % version.id, model is ToyModel)
			if model:
				model.free()
		check("%s: an unknown id finds no version" % part.id, part.version(&"teapot") == null
				and part.version(&"") == null)


## With made-up scenes, as the real versions may share the good part's model.
func _test_model_at() -> void:
	var part := CopterPart.new()
	part.model = PackedScene.new()
	part.scrap_model = PackedScene.new()
	for id: StringName in [&"a", &"b"]:
		var version := PartVersion.new()
		version.id = id
		version.model = PackedScene.new()
		part.versions.append(version)
	for version in part.versions:
		check("a good part looks like version %s" % version.id,
				part.model_at(RunState.PART_FINE, version.id) == version.model)
	check("junk looks like junk, whatever the version",
			part.model_at(RunState.PART_SCRAP, &"a") == part.scrap_model)
	check("with no version it's the good part's model", part.model_at(RunState.PART_FINE) == part.model)
	check("and with an unknown one", part.model_at(RunState.PART_FINE, &"teapot") == part.model)


func _test_winning() -> void:
	RunState.start_new_run(77)
	RunState.parts[&"engine"] = RunState.PART_SCRAP
	check("a new run has no version", not RunState.has_version(&"light"), str(RunState.versions))
	RunState.win_part(&"engine", &"light")
	check("winning makes the part fine", RunState.part_level(&"engine") == RunState.PART_FINE,
			"%d" % RunState.part_level(&"engine"))
	check("and remembers the version", RunState.versions.get(&"engine", &"") == &"light"
			and RunState.has_version(&"light"), str(RunState.versions))
	check("not the other one", not RunState.has_version(&"six"), str(RunState.versions))
	RunState.win_part(&"propeller", &"lob")
	check("two parts keep a version each", RunState.has_version(&"light") and RunState.has_version(&"lob"),
			str(RunState.versions))
	check("a version makes no difference to the points", RunState.copter_points() == 4,
			"%d" % RunState.copter_points())
	RunState.win_part(&"wheels")
	check("a part won without a version has none", RunState.part_level(&"wheels") == RunState.PART_FINE
			and not RunState.versions.has(&"wheels") and not RunState.has_version(&""), str(RunState.versions))


func _test_forgetting() -> void:
	RunState.start_new_run(77)
	RunState.win_part(&"engine", &"six")
	check("setup: a version is won", RunState.has_version(&"six"))
	RunState.start_new_run(78)
	check("a new run forgets it", RunState.versions.is_empty(), str(RunState.versions))
	RunState.win_part(&"engine", &"six")
	check("setup: it's won again", RunState.has_version(&"six"))
	RunState.reset()
	check("reset() forgets it", RunState.versions.is_empty(), str(RunState.versions))


func _test_crate_offer() -> void:
	var firsts := {}
	var wrong: Array[String] = []
	for i in 20:
		RunState.start_new_run(100 + i)
		var order := RunState.part_order.filter(func(id: StringName) -> bool: return VERSIONS.has(id))
		firsts[order[0]] = true
		var offered := [_offer_on(0), _offer_on(1)]
		if offered != order:
			wrong.append("seed %d: %s, not %s" % [100 + i, offered, order])
	check("Monday and Tuesday offer the seed's order", wrong.is_empty(), str(wrong))
	check("either part can come first", firsts.size() == 2, str(firsts.keys()))

	# Parts without versions at the front, so leaving them in would show.
	RunState.start_new_run(77)
	RunState.part_order.assign([&"wheels", &"propeller", &"horn", &"engine"])
	check("Monday offers the first with versions", _offer_on(0) == &"propeller", _offer_on(0))
	check("Tuesday offers the second", _offer_on(1) == &"engine", _offer_on(1))
	check("Wednesday offers the first missed", _offer_on(2) == &"propeller", _offer_on(2))
	RunState.win_part(&"propeller", &"lob")
	check("Tuesday's stays its own with Monday's won", _offer_on(1) == &"engine", _offer_on(1))
	for day in [2, 3, 4]:
		check("day %d offers the one missed" % (day + 1), _offer_on(day) == &"engine", _offer_on(day))
	RunState.parts[&"engine"] = RunState.PART_SCRAP
	check("a junk part is still offered", _offer_on(4) == &"engine", _offer_on(4))
	RunState.win_part(&"engine", &"six")
	check("with both won there's none", _offer_on(2) == &"none" and _offer_on(4) == &"none", _offer_on(4))
	RunState.reset()
	check("with no run going there's none", RunState.crate_offer() == null)


## The id of the part the crates offer on day [param index] (from 0), or "none".
func _offer_on(index: int) -> StringName:
	RunState.day_index = index
	var part := RunState.crate_offer()
	return part.id if part else &"none"
