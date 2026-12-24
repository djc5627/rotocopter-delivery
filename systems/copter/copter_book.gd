class_name CopterBook
extends Resource
## Every part a copter is built from.

const BOOK_PATH := "res://data/copter/copter_book.tres"

@export var parts: Array[CopterPart] = []

## The game's book, loaded when first asked for (book()).
static var _book: CopterBook


## The game's copter book.
static func book() -> CopterBook:
	if _book == null:
		_book = load(BOOK_PATH) as CopterBook
	return _book


## The part called [param id], or null if there's none.
func part(id: StringName) -> CopterPart:
	for each in parts:
		if each.id == id:
			return each
	return null
