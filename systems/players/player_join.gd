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

## Emitted when [param elf] is given controller [param joypad_id].
signal joined(elf: Elf, joypad_id: int)
## Emitted when [param elf]'s controller disconnects.
signal left(elf: Elf)


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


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
	joined.emit(elf, button.device)
	return elf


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
	var elf := _elf_with(device)
	if elf == null:
		return
	elf.joypad_id = -1
	left.emit(elf)
