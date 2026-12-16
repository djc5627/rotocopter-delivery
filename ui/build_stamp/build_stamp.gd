extends CanvasLayer
## Small text in the bottom-right corner naming the build, so a screenshot or
## bug report says exactly which build it came from.
##
## Reads application/config/version, which CI fills in at export time (for
## example "main · ceb8ea9"). When it's empty, as in the editor, it shows
## "dev". Autoloaded, so every scene has it. set_detail() adds a note after
## the version (the board's layout: "v0.12.0 · abc1234 · Winding").

## Shown when no version is set (running from the editor).
const DEV_VERSION := "dev"

## Shown after the version, after " · " ("" for none).
var _detail := ""


static func version() -> String:
	var v := str(ProjectSettings.get_setting("application/config/version", ""))
	return v if v != "" else DEV_VERSION


func _ready() -> void:
	_update()
	print("Rotocopter Delivery build: ", version())


## Shows [param text] after the version (replacing any earlier detail; ""
## shows the version alone).
func set_detail(text: String) -> void:
	_detail = text
	if is_node_ready():
		_update()


func _update() -> void:
	(get_node(^"Label") as Label).text = version() + (" · " + _detail if _detail != "" else "")
