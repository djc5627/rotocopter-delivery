class_name MilesFlown
extends RefCounted
## Every mile the copter has flown, over all the weeks won, kept in a file.
## Static only: never instanced. Run adds a week's as it's won.

## How far away the marsh is, in miles.
const MARSH := 80

const SECTION := "flight"
const KEY := "miles"

## Where they're saved. Empty: they're only kept in memory (GameTest sets that, so no test
## touches the player's).
static var path := "user://progress.cfg"

## The total while path is empty.
static var _in_memory := 0


## The miles so far. Read from the file each time.
static func total() -> int:
	if path == "":
		return _in_memory
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return 0
	return int(config.get_value(SECTION, KEY, 0))


## Adds [param miles] and saves the total. Anything else in the file is kept.
static func add(miles: int) -> void:
	var new_total := total() + miles
	if path == "":
		_in_memory = new_total
		return
	var config := ConfigFile.new()
	config.load(path)
	config.set_value(SECTION, KEY, new_total)
	var err := config.save(path)
	if err != OK:
		push_warning("MilesFlown: couldn't save the miles to %s (%s)" % [path, error_string(err)])


## Forgets the total kept in memory (tests). A file is left alone.
static func reset_memory() -> void:
	_in_memory = 0
