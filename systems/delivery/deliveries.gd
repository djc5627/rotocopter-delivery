class_name Deliveries
extends Node
## Grades every package an elf on the greybox board throws or hands
## over, does what the result means, and pops a big floating word over it.
##
## Watches every Elf in group "players" (checked each frame, so ones that
## join later too) for package_thrown and package_handed_over, and each
## thrown package for its landed signal (only sealed ones: a thrown item or open
## box is never graded). Results (emitted once each through delivered):
## - "handed_over": a hold completed; the customer has caught it already.
## - "doorstep": a thrown package was caught by a waiting customer. Only
##   customers with catches_throws catch.
## - "lawn" too: it hit a waiting customer who doesn't catch throws and
##   dropped at their feet: they pick it up.
## - "mailbox": an elf held at a waiting customer's mailbox and posted it.
##   The posted package is gone, so the customer is given a fresh one of the
##   same item (serve_by_mailbox).
##   A throw that lands in a mailbox's zone without being caught is lawn,
##   and so is a big box (Package.is_big) landing in one: it doesn't fit.
## - "lawn": it landed loose on a waiting customer's lawn or porch: they walk
##   out, grumble and pick it up (claim).
## - "bonk": it hit anyone else (their own knock-down does the rest).
## - "wrong_house": a package addressed to another home (Package.address)
##   landed on a waiting customer's lawn or porch, or dropped at their feet.
##   It stays loose where it fell; the customer shouts one of wrong_shouts
##   ("Not mine!", see DeliveryRules.shout_not_mine) and keeps waiting. $0.
## - "wrong_item": an unaddressed package that isn't what a waiting customer
##   ordered (another item's box, or a plain one; see
##   DeliveryRules.goes_to) landed on their lawn or porch, or dropped at their feet.
##   As wrong_house, but the popup says "Wrong item!" in red. $0.
## - "thief": a board thief (group "thieves", watched like the elves)
##   was knocked over by an elf's whack (its knocked_down signal).
## - "thief_bonk": a board thief was knocked over by a thrown package (its
##   knocked_down signal, by_throw true): popup "Nice shot!". A package
##   bouncing off one is never graded as a landing.
## - "stolen": a board thief got away with a package (its escaped signal). $0,
##   in red: the price is the customer it loses.
## - "pest": a pest (group "pests", watched like the thieves) was knocked over
##   by an elf's whack (its knocked_down signal). No popup: the pest's
##   burst of smoke says it.
## - "pest_bonk": a pest was knocked over by a thrown package (knocked_down,
##   by_throw true): popup "Bonk!". A package bouncing off one is never graded
##   as a landing.
## - "eaten": a pest finished eating a box (its ate signal). $0, in red.
##   (Neither pest result counts as a thief stopped: Day only counts
##   "thief" and "thief_bonk".)
## Only deliveries earn money: thieves and pests are worth $0.
## A landing on a home with no waiting customer isn't a delivery: no signal.
## A served customer's home gets its windows repaired.
## Each result adds its money (the points table, in dollars) to the team's
## money (score, never below 0), and the popup shows it in gold under the word
## ("Handed over! +$12"). A delivered recipe adds its DeliveryItem.pay_bonus to
## both ("Handed over! +$20"). A result worth $0 pops only its word ("Gotcha!"),
## and nothing at all if that's empty.

## A package was delivered (or bonked someone): [param result] is one of the
## names above, [param home] the Home (null for a bonk), [param position]
## where it happened.
signal delivered(result: String, home: Home, position: Vector3)
## The team's money changed to [param score].
signal score_changed(score: int)

const PACKAGE_SCENE := preload("res://entities/package/package.tscn")

## Money ($) each result adds to the team's money (negative ones take away);
## a result not listed is worth 0.
@export var points := {
	"handed_over": 12,
	"doorstep": 10,
	"mailbox": 10,
	"lawn": 10,
	"bonk": 0,
	"wrong_house": 0,
	"wrong_item": 0,
	"thief": 0,
	"thief_bonk": 0,
	"stolen": 0,
	"pest": 0,
	"pest_bonk": 0,
	"eaten": 0,
}
## The popup's word for each result.
@export var popup_texts := {
	"handed_over": "Handed over!",
	"doorstep": "Doorstep!",
	"mailbox": "Mailbox!",
	"lawn": "Lawn…",
	"bonk": "Bonk!",
	"wrong_house": "Not mine!",
	"wrong_item": "Wrong item!",
	"thief": "Gotcha!",
	"thief_bonk": "Nice shot!",
	"stolen": "Stolen!",
	"pest": "",
	"pest_bonk": "Bonk!",
	"eaten": "Eaten!",
}
## The popup's colour for each result.
@export var popup_colors := {
	"handed_over": Color(0.55, 1.0, 0.5),
	"doorstep": Color(0.55, 1.0, 0.5),
	"mailbox": Color(1.0, 0.9, 0.3),
	"lawn": Color(0.75, 0.88, 1.0),
	"bonk": Color(1.0, 0.65, 0.25),
	"wrong_house": Color(0.7, 0.7, 0.72),
	"wrong_item": Color(1.0, 0.3, 0.25),
	"thief": Color(0.55, 1.0, 0.5),
	"thief_bonk": Color(0.55, 1.0, 0.5),
	"stolen": Color(1.0, 0.3, 0.25),
	"pest_bonk": Color(0.55, 1.0, 0.5),
	"eaten": Color(1.0, 0.3, 0.25),
}
## What a customer shouts when a package for another home (or the wrong
## item) lands at theirs.
@export var wrong_shouts: Array[String] = ["Not mine!"]
## Seconds before the same customer shouts "Not mine!" again.
@export_range(0.0, 10.0, 0.05) var wrong_shout_cooldown := 1.0

@export_group("Popup")
## Font size of the popup word (Label3D pixels).
@export_range(16, 1024) var popup_font_size := 72
## Outline thickness of the popup word.
@export_range(0, 128) var popup_outline := 16
## Font size of the money under the word: bigger, it says how you did.
@export_range(16, 1024) var points_font_size := 120
## Outline thickness of the money.
@export_range(0, 128) var points_outline := 24
## Colour of money gained, and of money lost.
@export var points_gain_color := Color(1.0, 0.86, 0.25)
@export var points_loss_color := Color(1.0, 0.35, 0.3)
## Height above where it happened that the popup starts, in m.
@export_range(0.0, 10.0, 0.1) var popup_height := 3.6
## How far the popup rises, in m.
@export_range(0.0, 5.0, 0.1) var popup_rise := 1.0
## Seconds the popup lasts.
@export_range(0.2, 5.0, 0.1) var popup_time := 1.6
@export_group("")

## The team's money in dollars (the shared score): starts at 0, never below 0.
var score := 0
## The most recent popup's text (empty before the first), for tests.
var last_popup_text := ""


func _ready() -> void:
	# Elves join "players" in their own _ready, which may come after this one.
	_refresh.call_deferred()


# Checked every frame so elves that join later (PlayerJoin) are watched too.
# SceneTree.node_added didn't fire for an instanced elf scene in the tests,
# and the group is only filled in the elf's _ready anyway.
func _physics_process(_delta: float) -> void:
	_refresh()


## Connects to every elf in group "players", every thief in group
## "thieves" and every pest in group "pests" not yet watched.
func _refresh() -> void:
	for node in get_tree().get_nodes_in_group(&"players"):
		_watch(node)
	for node in get_tree().get_nodes_in_group(&"thieves"):
		_watch_thief(node)
	for node in get_tree().get_nodes_in_group(&"pests"):
		_watch_pest(node)


func _watch(node: Node) -> void:
	var elf := node as Elf
	if elf == null:
		return
	if not elf.package_thrown.is_connected(_on_package_thrown):
		elf.package_thrown.connect(_on_package_thrown)
	if not elf.package_handed_over.is_connected(_on_package_handed_over):
		elf.package_handed_over.connect(_on_package_handed_over)
	if not elf.package_mailed.is_connected(_on_package_mailed):
		elf.package_mailed.connect(_on_package_mailed)


func _watch_thief(node: Node) -> void:
	var thief := node as Thief
	if thief == null:
		return
	_watch_hazard(thief, _on_thief_knocked_down)
	if not thief.escaped.is_connected(_on_thief_escaped):
		thief.escaped.connect(_on_thief_escaped)


func _watch_pest(node: Node) -> void:
	var pest := node as Pest
	if pest == null:
		return
	_watch_hazard(pest, _on_pest_knocked_down)
	if not pest.ate.is_connected(_on_pest_ate):
		pest.ate.connect(_on_pest_ate)


## Scores [param hazard]'s knock-overs with [param on_knocked_down] (each kind
## has its own results), once.
func _watch_hazard(hazard: Hazard, on_knocked_down: Callable) -> void:
	if not hazard.knocked_down.is_connected(on_knocked_down):
		hazard.knocked_down.connect(on_knocked_down)


func _on_pest_knocked_down(position: Vector3, by_throw: bool) -> void:
	_result("pest_bonk" if by_throw else "pest", null, position)


func _on_pest_ate(position: Vector3, _package: Package) -> void:
	_result("eaten", null, position)


func _on_thief_knocked_down(position: Vector3, by_throw: bool) -> void:
	_result("thief_bonk" if by_throw else "thief", null, position)


func _on_thief_escaped(position: Vector3) -> void:
	_result("stolen", null, position)


func _on_package_thrown(package: Package, target: Dictionary) -> void:
	if not is_instance_valid(package) or not package.is_sealed():
		return
	package.landed.connect(_on_landed.bind(package, target.duplicate()), CONNECT_ONE_SHOT)


func _on_package_handed_over(package: Package, customer: Character) -> void:
	var home := Home.of_customer(customer)
	_serve(home)
	_result("handed_over", home, customer.global_position, _bonus(package))


func _on_package_mailed(package: Package, customer: Character) -> void:
	var home := Home.of_customer(customer)
	if not is_instance_valid(customer) or not customer.wants_package():
		return
	customer.serve_by_mailbox(_fresh_package(package))
	_serve(home)
	var mailbox := home.get_mailbox() if home else null
	_result("mailbox", home, mailbox.global_position if mailbox else customer.global_position,
			_bonus(package))


func _on_landed(position: Vector3, collider: Object, package: Package, _target: Dictionary) -> void:
	# Bounced off a hazard (a thief or a pest): its knocked_down signal scores
	# it, not the landing.
	if Hazard.from_collider(collider):
		return
	var character := Character.from_collider(collider)
	if character:
		if is_instance_valid(package) and character.carried_package() == package:
			var home := Home.of_customer(character)
			_serve(home)
			_result("doorstep", home, position, _bonus(package))
		elif is_instance_valid(package) and character.wants_package() and not character.catches_throws:
			var home := Home.of_customer(character)
			if not DeliveryRules.goes_to(package, home, character):
				_wrong(package, character, home, position)
				return
			character.claim(package)
			_serve(home)
			_result("lawn", home, position, _bonus(package))
		else:
			_result("bonk", null, position)
		return
	var grade := Delivery.grade(get_viewport().get_world_3d().direct_space_state, position, collider)
	var home := grade.home as Home
	if home == null:
		return
	var customer := home.customer
	if not is_instance_valid(customer) or not customer.wants_package():
		return
	if not DeliveryRules.goes_to(package, home, customer):
		# Throws pass through mailboxes, so it lies loose where it fell.
		_wrong(package, customer, home, position)
		return
	var tier: Delivery.Tier = grade.tier
	if tier == Delivery.Tier.PERFECT and is_instance_valid(package) and package.is_big():
		# A big box doesn't fit the mailbox: landing in its zone is a lawn landing.
		tier = Delivery.Tier.SLOPPY
	match tier:
		Delivery.Tier.PERFECT when collider is DeliveryZone:
			customer.serve_by_mailbox(_fresh_package(package))
			_serve(home)
			_result("mailbox", home, position, _bonus(package))
		Delivery.Tier.PERFECT, Delivery.Tier.GOOD, Delivery.Tier.SLOPPY:
			if not is_instance_valid(package):
				return
			customer.claim(package)
			_serve(home)
			_result("lawn", home, position, _bonus(package))


## A package not for [param customer] landed at theirs: they shout and keep
## waiting, and the package stays where it fell. "wrong_house" for one
## addressed to another home, else "wrong_item".
func _wrong(package: Package, customer: Character, home: Home, position: Vector3) -> void:
	if is_instance_valid(package) and package.address != null:
		_wrong_house(customer, home, position)
		return
	DeliveryRules.shout_not_mine(customer, wrong_shouts, wrong_shout_cooldown)
	_result("wrong_item", home, position)


## A package for another home landed at [param customer]'s: they shout and
## keep waiting, and the package stays where it fell.
func _wrong_house(customer: Character, home: Home, position: Vector3) -> void:
	DeliveryRules.shout_not_mine(customer, wrong_shouts, wrong_shout_cooldown)
	_result("wrong_house", home, position)


## A new packed box like [param like] (its item; plain if gone or itemless),
## for a customer whose mailbox swallowed [param like].
func _fresh_package(like: Package) -> Package:
	var fresh := PACKAGE_SCENE.instantiate() as Package
	if is_instance_valid(like) and like.item != null:
		fresh.item = like.item
		fresh.packed = true
	return fresh


## A home's customer was served: its windows are mended.
func _serve(home: Home) -> void:
	if is_instance_valid(home):
		home.repair_windows()


## What delivering [param package] pays on top of points (DeliveryItem.pay_bonus).
func _bonus(package: Package) -> int:
	return package.item.pay_bonus if is_instance_valid(package) and package.item else 0


## The money [param result] adds, with [param bonus] on top.
func _pay(result: String, bonus: int) -> int:
	return int(points.get(result, 0)) + bonus


func _result(result: String, home: Home, position: Vector3, bonus := 0) -> void:
	_add_points(_pay(result, bonus))
	if _pay(result, bonus) > 0:
		Sfx.play(&"delivery_paid")
		Sfx.play(&"day_won")
	delivered.emit(result, home, position)
	_popup(result, position, bonus)


## Adds [param amount] to the score (kept at 0 or above); signals a change.
func _add_points(amount: int) -> void:
	var new_score := maxi(score + amount, 0)
	if new_score == score:
		return
	score = new_score
	score_changed.emit(score)


## The popup's text for [param result]: its word, then its money ("+$12",
## "−$5"), or just the word for a result worth 0. [param bonus] is on top of its
## points.
func popup_text(result: String, bonus := 0) -> String:
	var text: String = popup_texts.get(result, result)
	var shown := points_text(result, bonus)
	return text + " " + shown if not shown.is_empty() else text


## The money part of the popup ("+$12", "−$5"), empty for a result worth 0.
func points_text(result: String, bonus := 0) -> String:
	var amount := _pay(result, bonus)
	if amount > 0:
		return "+$%d" % amount
	if amount < 0:
		return "−$%d" % -amount
	return ""


## What a popup label shows in all: its word, then its Points child's text.
static func shown_popup_text(popup: Label3D) -> String:
	var shown := popup.get_node_or_null("Points") as Label3D
	return popup.text + " " + shown.text if shown else popup.text


## Pops the result's word up over [param position], with its money under it,
## bigger and gold (red when lost): outlined, facing the camera, rising and
## fading. Nothing pops for a result with no word and no money.
func _popup(result: String, position: Vector3, bonus: int) -> void:
	if popup_text(result, bonus).is_empty():
		return
	var label := _popup_label(popup_texts.get(result, result), popup_font_size, popup_outline,
			popup_colors.get(result, Color.WHITE))
	label.name = "Popup"
	label.top_level = true
	last_popup_text = popup_text(result, bonus)
	var shown := points_text(result, bonus)
	var points_label: Label3D = null
	if not shown.is_empty():
		var lost := _pay(result, bonus) < 0
		points_label = _popup_label(shown, points_font_size, points_outline,
				points_loss_color if lost else points_gain_color)
		points_label.name = "Points"
		points_label.position = Vector3.DOWN * (points_font_size + popup_font_size) * 0.5 * label.pixel_size
		label.add_child(points_label)
	add_child(label)
	label.global_position = position + Vector3.UP * popup_height
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "global_position", label.global_position + Vector3.UP * popup_rise,
			popup_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	label.scale = Vector3.ONE * 0.6
	tween.tween_property(label, "scale", Vector3.ONE, 0.25).set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_BACK)
	var fade := popup_time * 0.35
	tween.tween_property(label, "modulate:a", 0.0, fade).set_delay(popup_time - fade)
	tween.tween_property(label, "outline_modulate:a", 0.0, fade).set_delay(popup_time - fade)
	if points_label:
		tween.tween_property(points_label, "modulate:a", 0.0, fade).set_delay(popup_time - fade)
		tween.tween_property(points_label, "outline_modulate:a", 0.0, fade).set_delay(popup_time - fade)
	tween.chain().tween_callback(label.queue_free)


func _popup_label(text: String, font_size: int, outline: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.outline_size = outline
	label.modulate = color
	label.outline_modulate = Color(0.12, 0.1, 0.15)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.01
	return label
