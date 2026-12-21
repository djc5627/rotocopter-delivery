class_name OrderBoard
extends Node3D
## The post office's order board (placeholder: a greybox pin board), on the
## back wall: one ticket per waiting customer, oldest on the left.
##
## Each ticket is a small panel in its customer's roof colour
## (Home.address_color()) with the flat picture of their wanted_item on it
## (ItemPicture, the same picture as the customer's speech bubble; a
## package's picture for a customer who takes any package), unshaded and
## casting no shadow. The board faces its local +Z, so its left (for someone
## standing in front) is local -X: ticket 0 sits at the left end and each
## later one ticket_spacing to its right. It shows the oldest max_tickets; the
## rest wait their turn off the board. A ticket goes when its customer is
## served or gives up (no longer wants_package(), or freed), and the row
## closes up.
##
## To read well from the board camera looking down, the board's face (the
## Face node, holding the backing and tickets) tilts back about its bottom
## edge, which sits at the board's origin minus half the backing's height:
## with face_camera on it turns each frame to face the current Camera3D's
## view direction (pitch only, staying level left to right), else (or with
## no camera) it leans back face_tilt_degrees. The board's own origin and
## transform don't move.
##
## It finds its customers itself, so it works dropped into a layout scene: the
## spawner export if set, else every CustomerSpawner in group
## "customer_spawners". Each physics frame it adds the spawners' waiting
## customers it hasn't seen (in the order they came out) and drops the ones no
## longer waiting. The backing board is sized from max_tickets in _ready.
##
## After the waiting customers' tickets, in the slots left, come "next"
## tickets: the spawners' upcoming_orders() (orders picked for customers yet
## to come out), each a grey panel marked NEXT with the item's picture, so an elf
## can pack ahead. When that customer comes out, theirs becomes a normal
## ticket in their roof colour.

## The spawner whose customers it shows. Empty: every spawner in group
## "customer_spawners".
@export var spawner: CustomerSpawner
## How many tickets fit on the board; the oldest waiting customers are shown.
@export_range(1, 20) var max_tickets := 5
## Width and height of a ticket panel, in m.
@export var ticket_size := Vector2(1.2, 1.4)
## Distance between neighbouring tickets' middles, in m.
@export_range(0.1, 3.0, 0.05) var ticket_spacing := 1.3
## Width of the item's picture on a ticket, as a share of the ticket's width.
@export_range(0.1, 1.5, 0.01) var picture_share := 0.9
## Margin of backing board around the row of tickets, in m.
@export_range(0.0, 1.0, 0.01) var board_margin := 0.1
## Panel colour of a "next" ticket (an order whose customer hasn't come out).
@export var next_color := Color(0.62, 0.62, 0.66)
## Turns the face each frame to face the current camera's view direction
## (pitch only). Off, or with no camera, it leans back face_tilt_degrees.
@export var face_camera := true
## How far the face leans back from upright, in degrees, when not following
## the camera (65 faces the board camera's usual 65 degree pitch).
@export_range(0.0, 89.0, 0.5) var face_tilt_degrees := 65.0
## Most the face leans back when following the camera, in degrees.
@export_range(0.0, 89.0, 0.5) var max_face_tilt := 80.0

## The customers it knows are waiting, oldest first: each [customer, home].
var _entries: Array[Array] = []
## Customer → their ticket (only for the shown ones).
var _tickets := {}
## The "next" tickets shown after the waiting ones, first next.
var _next_tickets: Array[Node3D] = []

@onready var _face: Node3D = $Face
@onready var _ticket_holder: Node3D = $Face/Tickets
@onready var _backing: MeshInstance3D = $Face/Backing


func _ready() -> void:
	_size_backing()
	# Pivot about the bottom edge of the backing's front.
	var half := ticket_size.y * 0.5 + board_margin
	_face.position = Vector3(0.0, -half, 0.0)
	_backing.position = Vector3(0.0, half, -0.025)
	_ticket_holder.position = Vector3(0.0, half, 0.0)
	_update_face()


func _process(_delta: float) -> void:
	_update_face()


## How far the face leans back from upright now, in degrees.
func face_tilt() -> float:
	return -rad_to_deg(_face.rotation.x)


## The way the face points, in world space.
func face_normal() -> Vector3:
	return _face.global_basis.z.normalized()


## Leans the face back to face the camera (or by face_tilt_degrees).
func _update_face() -> void:
	var tilt := face_tilt_degrees
	var camera := get_viewport().get_camera_3d() if face_camera and is_inside_tree() else null
	if camera:
		# Towards the camera, against its view direction, in the board's space.
		var back := global_basis.orthonormalized().inverse() * camera.global_basis.z.normalized()
		tilt = clampf(rad_to_deg(atan2(back.y, back.z)), 0.0, max_face_tilt)
	_face.rotation = Vector3(-deg_to_rad(tilt), 0.0, 0.0)


## The tickets on the board now, left (oldest) to right.
func tickets() -> Array[Node3D]:
	var shown: Array[Node3D] = []
	for customer in ticket_customers():
		shown.append(_tickets[customer] as Node3D)
	return shown


## The customers whose tickets are on the board now, left (oldest) to right.
func ticket_customers() -> Array[Character]:
	var shown: Array[Character] = []
	for i in mini(_entries.size(), max_tickets):
		shown.append(_entries[i][0] as Character)
	return shown


## The "next" tickets on the board now (upcoming orders), left to right.
func next_tickets() -> Array[Node3D]:
	return _next_tickets.duplicate()


## The roof colour on [param ticket]'s panel.
func ticket_color(ticket: Node3D) -> Color:
	var panel := ticket.get_node("Panel") as MeshInstance3D
	return (panel.material_override as StandardMaterial3D).albedo_color


## The item picture shown on [param ticket] (ItemPicture's texture), or null.
func ticket_picture(ticket: Node3D) -> Texture2D:
	var picture := ticket.get_node_or_null("Picture") as Sprite3D
	return picture.texture if picture else null


func _physics_process(_delta: float) -> void:
	_update_entries()
	_update_tickets()


## Drops the customers no longer waiting and adds new ones, oldest first.
func _update_entries() -> void:
	for i in range(_entries.size() - 1, -1, -1):
		var customer: Variant = _entries[i][0]
		if not is_instance_valid(customer) or not (customer as Character).wants_package():
			_entries.remove_at(i)
	for found in _spawners():
		var homes := found.get_homes()
		for customer in found.waiting_customers():
			if not customer.wants_package() or _knows(customer):
				continue
			_entries.append([customer, _home_of(customer, homes)])


func _spawners() -> Array[CustomerSpawner]:
	var found: Array[CustomerSpawner] = []
	if is_instance_valid(spawner):
		found.append(spawner)
		return found
	for node in get_tree().get_nodes_in_group(&"customer_spawners"):
		var each := node as CustomerSpawner
		if each:
			found.append(each)
	return found


func _knows(customer: Character) -> bool:
	for entry in _entries:
		if entry[0] == customer:
			return true
	return false


static func _home_of(customer: Character, homes: Array[Home]) -> Home:
	for home in homes:
		if is_instance_valid(home) and home.customer == customer:
			return home
	return null


## Frees the tickets of customers no longer shown, makes the missing ones, and
## lays the row out left to right.
func _update_tickets() -> void:
	var shown := ticket_customers()
	for customer: Variant in _tickets.keys():
		if not shown.has(customer):
			var old := _tickets[customer] as Node3D
			_tickets.erase(customer)
			if is_instance_valid(old):
				_ticket_holder.remove_child(old)
				old.queue_free()
	for i in shown.size():
		var customer := shown[i]
		var ticket: Node3D = _tickets.get(customer)
		if ticket == null:
			ticket = _make_ticket(_entries[i][1] as Home)
			_tickets[customer] = ticket
			_ticket_holder.add_child(ticket)
		_show_item(ticket, customer.wanted_item)
		ticket.position = Vector3(_slot_x(i), 0.0, 0.0)
	_update_next_tickets(shown.size())


## Shows the spawners' upcoming orders as "next" tickets in the slots after
## the [param used] waiting ones.
func _update_next_tickets(used: int) -> void:
	var upcoming: Array[DeliveryItem] = []
	for found in _spawners():
		upcoming.append_array(found.upcoming_orders())
	var count := clampi(max_tickets - used, 0, upcoming.size())
	while _next_tickets.size() > count:
		var old: Node3D = _next_tickets.pop_back()
		_ticket_holder.remove_child(old)
		old.queue_free()
	while _next_tickets.size() < count:
		var ticket := _make_ticket(null)
		ticket.name = "NextTicket"
		((ticket.get_node("Panel") as MeshInstance3D).material_override as StandardMaterial3D) \
				.albedo_color = next_color
		var label := Label3D.new()
		label.name = "Next"
		label.text = "NEXT"
		label.font_size = 64
		label.outline_size = 16
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Just above the panel.
		label.position = Vector3(0.0, ticket_size.y * 0.5 + 0.12, 0.04)
		ticket.add_child(label)
		_ticket_holder.add_child(ticket)
		_next_tickets.append(ticket)
	for i in count:
		_show_item(_next_tickets[i], upcoming[i])
		_next_tickets[i].position = Vector3(_slot_x(used + i), 0.0, 0.0)


## Local x of ticket slot [param i] (slot 0 at the left end).
func _slot_x(i: int) -> float:
	return (i - (max_tickets - 1) * 0.5) * ticket_spacing


## A ticket: a thin panel in the home's roof colour (white with no home),
## with an empty picture in front of it (filled by _show_item).
func _make_ticket(home: Home) -> Node3D:
	var ticket := Node3D.new()
	ticket.name = "Ticket"
	var panel := MeshInstance3D.new()
	panel.name = "Panel"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(ticket_size.x, ticket_size.y, 0.02)
	panel.mesh = mesh
	panel.position = Vector3(0.0, 0.0, 0.01)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = home.address_color() if is_instance_valid(home) else Color.WHITE
	mat.roughness = 1.0
	panel.material_override = mat
	ticket.add_child(panel)
	var picture := Sprite3D.new()
	picture.name = "Picture"
	picture.shaded = false
	picture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	picture.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	picture.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	picture.pixel_size = ticket_size.x * picture_share / float(ItemPicture.size)
	# Just in front of the panel's face.
	picture.position = Vector3(0.0, 0.0, 0.03)
	ticket.add_child(picture)
	return ticket


## Shows [param item]'s picture on [param ticket] (a package's for no item).
func _show_item(ticket: Node3D, item: DeliveryItem) -> void:
	var picture := ticket.get_node("Picture") as Sprite3D
	var texture := ItemPicture.texture_for(item.model if item else null)
	if picture.texture != texture:
		picture.texture = texture


func _size_backing() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(
			(max_tickets - 1) * ticket_spacing + ticket_size.x + board_margin * 2.0,
			ticket_size.y + board_margin * 2.0, 0.05)
	mesh.material = (_backing.mesh as BoxMesh).material if _backing.mesh is BoxMesh else null
	_backing.mesh = mesh
