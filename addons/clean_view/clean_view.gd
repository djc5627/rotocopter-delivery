@tool
extends EditorPlugin
## Adds a Clean View button to the 3D editor's toolbar.
## - Left-click or the shortcut: hide the gizmos, grid and origin so only the models show.
##   Click again to bring back exactly what was hidden.
## - Right-click: a menu with Clean View, "Keep visible" checkboxes (Collision, Grid, Origin)
##   that Clean View then leaves showing, and Edit Settings (opens this script at the
##   settings below). The checkboxes are remembered per project.
## Godot has no script API for these toggles, so this presses the 3D editor's own menu
## items: View Gizmos, View Grid and View Origin by their English labels, and the
## View > Gizmos submenu's per-type entries. If a Godot update renames them, it prints a
## warning instead.

# --- Settings ---
## Clean View shortcut. Set SHORTCUT_KEY to KEY_NONE to turn the shortcut off.
const SHORTCUT_KEY := KEY_SPACE
const SHORTCUT_CTRL := true
const SHORTCUT_SHIFT := true
const SHORTCUT_ALT := false
## Gizmo types the Collision checkbox keeps visible: any entry in the 3D View > Gizmos
## submenu whose name starts with one of these.
const COLLISION_GIZMO_PREFIXES: PackedStringArray = ["Collision"]
# --- End of settings ---

enum MenuId { CLEAN, KEEP_COLLISION, KEEP_GRID, KEEP_ORIGIN, SETTINGS }

const VIEW_GIZMOS := "View Gizmos"
const VIEW_GRID := "View Grid"
const VIEW_ORIGIN := "View Origin"
## States of a View > Gizmos submenu entry, in the order a click cycles them.
const GIZMO_STATE_COUNT := 3
const GIZMO_HIDDEN := 2
## Where the checkboxes are remembered (the editor's per-project metadata, not committed).
const METADATA_SECTION := "clean_view"
const KEEP_KEYS := {
	MenuId.KEEP_COLLISION: "keep_collision",
	MenuId.KEEP_GRID: "keep_grid",
	MenuId.KEEP_ORIGIN: "keep_origin",
}

var _active := false
var _button: Button
var _menu: PopupMenu
## On/off editor menu items this plugin pressed, as {popup, id, was_checked}.
var _pressed_items: Array[Dictionary] = []
## Gizmo-type entries this plugin changed, as {popup, id, was_state}.
var _changed_gizmos: Array[Dictionary] = []


func _enter_tree() -> void:
	_button = Button.new()
	_button.flat = true
	_button.toggle_mode = true
	_button.focus_mode = Control.FOCUS_NONE
	_button.toggled.connect(_set_active)
	_button.gui_input.connect(_on_button_gui_input)

	_menu = PopupMenu.new()
	_menu.hide_on_checkable_item_selection = false
	_menu.add_check_item("Clean View", MenuId.CLEAN)
	_menu.add_separator("Keep visible")
	_menu.add_check_item("Collision", MenuId.KEEP_COLLISION)
	_menu.add_check_item("Grid", MenuId.KEEP_GRID)
	_menu.add_check_item("Origin", MenuId.KEEP_ORIGIN)
	_menu.add_separator()
	_menu.add_item("Edit Settings...", MenuId.SETTINGS)
	_menu.id_pressed.connect(_on_menu_id_pressed)
	_button.add_child(_menu)

	add_control_to_container(CONTAINER_SPATIAL_EDITOR_MENU, _button)
	_update_button()


func _exit_tree() -> void:
	_set_active(false)
	remove_control_from_container(CONTAINER_SPATIAL_EDITOR_MENU, _button)
	_button.queue_free()


func _shortcut_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or SHORTCUT_KEY == KEY_NONE or not key.pressed or key.echo:
		return
	if key.keycode == SHORTCUT_KEY and key.ctrl_pressed == SHORTCUT_CTRL \
			and key.shift_pressed == SHORTCUT_SHIFT and key.alt_pressed == SHORTCUT_ALT:
		_set_active(not _active)
		get_viewport().set_input_as_handled()


func _on_button_gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.button_index == MOUSE_BUTTON_RIGHT and click.pressed:
		_button.accept_event()
		_update_menu_checks()
		_menu.reset_size()
		_menu.position = Vector2i(_button.get_screen_position() + Vector2(0, _button.size.y))
		_menu.popup()


func _on_menu_id_pressed(id: int) -> void:
	match id:
		MenuId.CLEAN:
			_set_active(not _active)
		MenuId.KEEP_COLLISION, MenuId.KEEP_GRID, MenuId.KEEP_ORIGIN:
			_set_keep(id as MenuId, not _keeps(id as MenuId))
			if _active:
				_apply()
		MenuId.SETTINGS:
			_open_settings()
	_update_menu_checks()


func _set_active(active: bool) -> void:
	if active == _active:
		return
	_active = active
	_apply()
	_update_button()


## Undoes the plugin's previous changes, then hides what Clean View should hide right now.
func _apply() -> void:
	_restore()
	if not _active:
		return
	if _keeps(MenuId.KEEP_COLLISION):
		_set_items([VIEW_GIZMOS], true)
		_hide_non_collision_gizmos()
	else:
		_set_items([VIEW_GIZMOS], false)
	if not _keeps(MenuId.KEEP_GRID):
		_set_items([VIEW_GRID], false)
	if not _keeps(MenuId.KEEP_ORIGIN):
		_set_items([VIEW_ORIGIN], false)


## Puts every editor change back the way it was before Clean View.
func _restore() -> void:
	for entry in _changed_gizmos:
		var popup: PopupMenu = entry.popup
		if not is_instance_valid(popup):
			continue
		var index := popup.get_item_index(entry.id)
		for _press in GIZMO_STATE_COUNT:
			if index < 0 or popup.get_item_multistate(index) == entry.was_state:
				break
			popup.id_pressed.emit(entry.id)
	_changed_gizmos.clear()
	for entry in _pressed_items:
		var popup: PopupMenu = entry.popup
		if not is_instance_valid(popup):
			continue
		var index := popup.get_item_index(entry.id)
		if index >= 0 and popup.is_item_checked(index) != entry.was_checked:
			popup.id_pressed.emit(entry.id)
	_pressed_items.clear()


## Presses each 3D editor menu item named in `labels` that isn't already `checked`.
func _set_items(labels: PackedStringArray, checked: bool) -> void:
	var found := 0
	for popup in _editor_popups():
		for i in popup.item_count:
			if not popup.get_item_text(i) in labels:
				continue
			found += 1
			if popup.is_item_checked(i) != checked:
				var id := popup.get_item_id(i)
				popup.id_pressed.emit(id)
				_pressed_items.append({"popup": popup, "id": id, "was_checked": not checked})
	if found == 0:
		push_warning("Clean View: couldn't find the 3D editor's %s menu items." % " / ".join(labels))


## Hides every gizmo type in the View > Gizmos submenu except the collision ones.
## Each click on an entry cycles Visible > On Top > Hidden, so this clicks until Hidden.
func _hide_non_collision_gizmos() -> void:
	var found := 0
	for popup in _editor_popups():
		for i in popup.item_count:
			if popup.get_item_multistate_max(i) != GIZMO_STATE_COUNT:
				continue
			found += 1
			if _is_collision_gizmo(popup.get_item_text(i)):
				continue
			var was_state := popup.get_item_multistate(i)
			if was_state == GIZMO_HIDDEN:
				continue
			var id := popup.get_item_id(i)
			_changed_gizmos.append({"popup": popup, "id": id, "was_state": was_state})
			for _press in GIZMO_STATE_COUNT:
				if popup.get_item_multistate(popup.get_item_index(id)) == GIZMO_HIDDEN:
					break
				popup.id_pressed.emit(id)
	if found == 0:
		push_warning("Clean View: couldn't find the 3D editor's View > Gizmos submenu.")


func _is_collision_gizmo(gizmo_name: String) -> bool:
	for prefix in COLLISION_GIZMO_PREFIXES:
		if gizmo_name.begins_with(prefix):
			return true
	return false


func _keeps(id: MenuId) -> bool:
	return EditorInterface.get_editor_settings().get_project_metadata(METADATA_SECTION, KEEP_KEYS[id], false)


func _set_keep(id: MenuId, keep: bool) -> void:
	EditorInterface.get_editor_settings().set_project_metadata(METADATA_SECTION, KEEP_KEYS[id], keep)


## Every popup menu in the 3D editor: its toolbar View menu and Gizmos submenu, and each viewport's menu.
func _editor_popups() -> Array[PopupMenu]:
	var popups: Array[PopupMenu] = []
	for screen in EditorInterface.get_editor_main_screen().get_children():
		if screen.get_class() == "Node3DEditor":
			_collect_popups(screen, popups)
	return popups


func _collect_popups(node: Node, popups: Array[PopupMenu]) -> void:
	if node is PopupMenu:
		popups.append(node)
	for child in node.get_children(true):
		_collect_popups(child, popups)


func _update_menu_checks() -> void:
	_menu.set_item_checked(_menu.get_item_index(MenuId.CLEAN), _active)
	for id: MenuId in KEEP_KEYS:
		_menu.set_item_checked(_menu.get_item_index(id), _keeps(id))


func _update_button() -> void:
	var icon_name := "GuiVisibilityHidden" if _active else "GuiVisibilityVisible"
	_button.icon = EditorInterface.get_editor_theme().get_icon(icon_name, "EditorIcons")
	_button.set_pressed_no_signal(_active)
	var shortcut := ""
	if SHORTCUT_KEY != KEY_NONE:
		var key := InputEventKey.new()
		key.keycode = SHORTCUT_KEY
		key.ctrl_pressed = SHORTCUT_CTRL
		key.shift_pressed = SHORTCUT_SHIFT
		key.alt_pressed = SHORTCUT_ALT
		shortcut = " (%s)" % key.as_text_keycode()
	_button.tooltip_text = "Clean View%s: hide the gizmos, grid and origin.\nRight-click to keep some of them visible." % shortcut


## Opens this script in the script editor at the settings block.
func _open_settings() -> void:
	var script: Script = get_script()
	var lines := script.source_code.split("\n")
	var line := 0
	for i in lines.size():
		if lines[i].begins_with("# --- Settings"):
			line = i + 1
			break
	EditorInterface.edit_script(script, line)
