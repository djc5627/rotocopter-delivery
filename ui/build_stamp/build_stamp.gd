extends CanvasLayer
## Small text in the bottom-right corner naming the build, so a screenshot or
## bug report says exactly which build it came from.
##
## Reads application/config/version, which CI fills in at export time (for
## example "main · ceb8ea9"). When it's empty, as in the editor, it shows
## "dev". Autoloaded, so every scene has it.

## Shown when no version is set (running from the editor).
const DEV_VERSION := "dev"


static func version() -> String:
	var v := str(ProjectSettings.get_setting("application/config/version", ""))
	return v if v != "" else DEV_VERSION


func _ready() -> void:
	($Label as Label).text = version()
	print("Rotocopter Delivery build: ", version())
