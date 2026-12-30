class_name PlayerJoin
extends Node
## Gives controllers to elves by who presses a button, not by the order the
## system numbers controllers (which can change on a Steam Deck when docking
## or reconnecting).
##
## Pressing a face button (A, B, X or Y) on a controller no elf has gives it
## to the elf in group "players" with the lowest player_index that has no
## controller (joypad_id -1). A controller that disconnects frees its elf, so
## the next free controller to press a button claims it. Keyboard play needs
## nothing from here.
##
## Who had which controller is remembered across a scene reload (Play again)
## in a static var, player_index -> joypad id: set when a controller joins,
## erased when it disconnects. On _ready (deferred, since elves join "players"
## in their own _ready) each elf gets its remembered controller back if it's
## still connected and no other elf has it. The elf ignores a held A or X
## until it's released, so the Play again press doesn't act.

## Emitted when [param elf] is given controller [param joypad_id].
signal joined(elf: Elf, joypad_id: int)
## Emitted when [param elf]'s controller disconnects.
signal left(elf: Elf)

## player_index -> joypad id, kept across scene reloads.
static var _remembered := {}


## Forgets every remembered controller (tests).
static func forget_all() -> void:
	_remembered.clear()


## The controller remembered for the player with [param index] (a player_index), or -1 if
## there's none. For scenes without elves (FlightButtons).
static func joypad_of(index: int) -> int:
	return _remembered.get(index, -1)


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_restore.call_deferred()


## Not _unhandled_input: a focused button (or anything else) handling A
## mustn't stop a controller joining. The event isn't marked handled.
func _input(event: InputEvent) -> void:
	handle_event(event)


## Claims an elf if [param event] is a face-button press from a controller no
## elf has. Returns the elf that got it, or null.
func handle_event(event: InputEvent) -> Elf:
	var button := event as InputEventJoypadButton
	if button == null or not button.pressed:
		return null
	if button.button_index < JOY_BUTTON_A or button.button_index > JOY_BUTTON_Y:
		return null
	if _elf_with(button.device) != null:
		return null
	var elf := _free_elf()
	if elf == null:
		return null
	elf.joypad_id = button.device
	_remembered[elf.player_index] = button.device
	joined.emit(elf, button.device)
	return elf


## The joypad ids connected now. Tests override this: headless has none.
func _connected_joypads() -> Array[int]:
	return Input.get_connected_joypads()


## Gives each elf its remembered controller if it's still connected and no
## other elf has it; forgets the ones that aren't connected any more.
func _restore() -> void:
	var connected := _connected_joypads()
	for index: int in _remembered.keys():
		if not connected.has(_remembered[index]):
			_remembered.erase(index)
	for elf in elves():
		if elf.joypad_id != -1 or not _remembered.has(elf.player_index):
			continue
		var device: int = _remembered[elf.player_index]
		if _elf_with(device) != null:
			continue
		elf.joypad_id = device
		joined.emit(elf, device)


## The elves in group "players", by player_index.
func elves() -> Array[Elf]:
	var list: Array[Elf] = []
	for node in get_tree().get_nodes_in_group("players"):
		if node is Elf:
			list.append(node)
	list.sort_custom(func(a: Elf, b: Elf) -> bool: return a.player_index < b.player_index)
	return list


func _free_elf() -> Elf:
	for elf in elves():
		if elf.joypad_id == -1:
			return elf
	return null


func _elf_with(device: int) -> Elf:
	for elf in elves():
		if elf.joypad_id == device:
			return elf
	return null


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		return
	for index: int in _remembered.keys():
		if _remembered[index] == device:
			_remembered.erase(index)
	var elf := _elf_with(device)
	if elf == null:
		return
	elf.joypad_id = -1
	left.emit(elf)
