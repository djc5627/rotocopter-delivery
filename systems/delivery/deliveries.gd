class_name Deliveries
extends Node
## Grades every package an elf on the greybox board throws, sets down or hands
## over, does what the result means, and floats the money it paid over it.
##
## Watches every Elf in group "players" (checked each frame, so ones that
## join later too) for package_thrown, package_set_down and package_handed_over,
## and each thrown package for its landed signal (only sealed ones: an item
## is never graded). Results (emitted once each through delivered):
## - "handed_over": an elf gave it to a customer, who has caught it already.
## - "doorstep": a thrown package was caught by a waiting customer it's for. Only
##   customers with catches_throws catch.
## - "lawn": it landed, or was set down, within drop_range of a waiting customer
##   it's for, or hit one who doesn't catch throws: they walk over and pick it up
##   (claim). The range is the same circle round every customer. One who ordered a
##   surprise only gets it if nobody in range ordered exactly that, even if it hit them.
##   One that hits somebody it isn't for goes to the one of their household it's for, however
##   far along they stand (DeliveryRules.recipient).
## - "mailbox": an elf held at a waiting customer's mailbox and posted it.
##   The posted package is gone, so the customer is given a fresh one of the
##   same item (serve_by_mailbox). A big box (Package.is_big) landing in one's
##   zone is lawn: it doesn't fit.
## - "bonk": it hit anyone else (their own knock-down does the rest).
## - "wrong_house": a thrown package addressed to another home (Package.address)
##   landed within drop_range of a waiting customer, with nobody it's for in
##   range. It stays loose where it fell; the customer shakes their head
##   (Character.shake_head) and keeps waiting. $0.
## - "wrong_item": the same with an unaddressed package that isn't what they
##   ordered (another item's box, or a plain one; see DeliveryRules.goes_to). $0.
## - "thief": a board thief (group "thieves", watched like the elves)
##   was knocked over by an elf's whack (its knocked_down signal).
## - "thief_bonk": a board thief was knocked over by a thrown package (its
##   knocked_down signal, by_throw true). A package bouncing off one is never
##   graded as a landing.
## - "stolen": a board thief got away with a package (its escaped signal). $0:
##   the price is the box.
## - "pest": a pest (group "pests", watched like the thieves) was knocked over
##   by an elf's whack (its knocked_down signal).
## - "pest_bonk": a pest was knocked over by a thrown package (knocked_down,
##   by_throw true). A package bouncing off one is never graded as a landing.
## - "eaten": a pest finished eating a box (its ate signal). $0.
##   (Neither pest result counts as a thief stopped: Day only counts
##   "thief" and "thief_bonk".)
## Only deliveries earn money: thieves and pests are worth $0.
## A fragile package that broke as it landed (Package.is_broken) is never a delivery, however
## near its customer. Anyone it hit or landed by that it isn't for does as above.
## A landing with no waiting customer in range isn't a delivery: no signal.
## A served customer's home gets its windows repaired.
## Each result adds its money (the points table, in dollars) to the team's
## money (score, never below 0), and pops just that up in gold ("+$12"). What's in a
## delivered package adds its DeliveryItem.pay_bonus to both: a recipe the most, and some
## single items a little. A customer who ordered a surprise (DeliveryItem.takes_any) pays
## surprise_bonus more for each thing in it, and a fragile package fragile_bonus more. There are no words: a result worth $0 pops
## nothing, as what happened shows it.
## pay_call() pays for customers called early (CustomerSpawner.call_wave()). That isn't a
## result: delivered isn't emitted, and it makes no sound.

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
## How close to a waiting customer (flat, in m) a thrown or set-down package
## counts as theirs. The same all round every customer, whichever way their home
## faces.
@export_range(0.1, 5.0, 0.05) var drop_range := 2.0
## Extra money ($) a customer who ordered a surprise pays for each thing in the package:
## 1 for a single item, else each of the recipe's ingredients.
@export_range(0, 50) var surprise_bonus := 4
## Extra money ($) for delivering a fragile package (Package.fragile), however it's made.
@export_range(0, 50) var fragile_bonus := 4
## Money ($) for each customer called early (pay_call()).
@export_range(0, 50) var call_bonus := 5

@export_group("Popup")
## Font size of the money (Label3D pixels), and its outline's thickness.
@export_range(16, 1024) var popup_font_size := 120
@export_range(0, 128) var popup_outline := 24
## Colour of money gained, and of money lost.
@export var points_gain_color := Color(1.0, 0.86, 0.25)
@export var points_loss_color := Color(1.0, 0.35, 0.3)
## Height above where it happened that the popup starts, in m.
@export_range(0.0, 10.0, 0.1) var popup_height := 3.6
## How far the popup rises, in m.
@export_range(0.0, 5.0, 0.1) var popup_rise := 1.0
## Seconds the popup lasts.
@export_range(0.2, 5.0, 0.1) var popup_time := 1.6
## Popups closer together than this (flat, in m) while they last don't print over each other:
## each starts this much higher (m) than the one before.
@export_range(0.0, 10.0, 0.1) var popup_width := 2.6
@export_range(0.0, 5.0, 0.1) var popup_step := 1.8
@export_group("")

## The team's money in dollars (the shared score): starts at 0, never below 0.
var score := 0
## Set by the Run as the day ends, once its money is in the run: what lands after that
## neither pays nor costs, and shows no popup.
var closed := false
## The popups showing: each [its Label3D, where it's for, how many steps up it is].
var _popups: Array[Array] = []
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
	if not elf.package_set_down.is_connected(_on_package_set_down):
		elf.package_set_down.connect(_on_package_set_down)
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


## Set down beside the customer it's for, a package is theirs. Beside anyone else
## it's just set down: nobody shakes their head at a box being put aside.
func _on_package_set_down(package: Package) -> void:
	var customer := _customer_near(package.global_position, package)
	if customer:
		_leave_with(package, customer, package.global_position)


func _on_package_handed_over(package: Package, customer: Character) -> void:
	var home := Home.of_customer(customer)
	_serve(home)
	_result("handed_over", home, customer.global_position, _bonus(package, customer))


func _on_package_mailed(package: Package, customer: Character) -> void:
	var home := Home.of_customer(customer)
	if not is_instance_valid(customer) or not customer.wants_package():
		return
	customer.serve_by_mailbox(_fresh_package(package))
	_serve(home)
	var mailbox := home.get_mailbox() if home else null
	_result("mailbox", home, mailbox.global_position if mailbox else customer.global_position,
			_bonus(package, customer))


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
			_result("doorstep", home, position, _bonus(package, character))
		elif is_instance_valid(package) and character.wants_package():
			var recipient := DeliveryRules.recipient(package, character)
			if recipient:
				if DeliveryRules.wants_surprise(recipient):
					var exact := _customer_near(position, package)
					if exact and not DeliveryRules.wants_surprise(exact):
						recipient = exact
				_leave_with(package, recipient, position)
			else:
				_wrong(package, character, position)
		else:
			_result("bonk", null, position)
		return
	if not is_instance_valid(package):
		return
	var zone := collider as DeliveryZone
	if zone and not package.is_big():
		var home := zone.get_lot() as Home
		var owner_customer := home.customer if home else null
		if is_instance_valid(owner_customer) and owner_customer.wants_package() \
				and DeliveryRules.goes_to(package, home, owner_customer):
			owner_customer.serve_by_mailbox(_fresh_package(package))
			_serve(home)
			_result("mailbox", home, position, _bonus(package, owner_customer))
			return
	var customer := _customer_near(position, package)
	if customer:
		if not package.is_broken():
			_leave_with(package, customer, position)
		return
	customer = _customer_near(position, package, true)
	if customer:
		_wrong(package, customer, position)


## The nearest waiting customer within drop_range of [param position] (flat) that
## [param package] is for, or null: one who ordered a surprise only if it's for nobody else
## there. With [param wrong], the nearest it isn't for instead.
func _customer_near(position: Vector3, package: Package, wrong := false) -> Character:
	var best: Character = null
	var best_distance := drop_range
	var best_surprise := false
	for node in get_tree().get_nodes_in_group(&"characters"):
		var customer := node as Character
		if customer == null or not customer.wants_package():
			continue
		var away := customer.global_position - position
		var distance := Vector2(away.x, away.z).length()
		if distance > drop_range \
				or DeliveryRules.goes_to(package, Home.of_customer(customer), customer) == wrong:
			continue
		var surprise := DeliveryRules.wants_surprise(customer)
		if best == null or (best_surprise and not surprise) \
				or (best_surprise == surprise and distance <= best_distance):
			best = customer
			best_distance = distance
			best_surprise = surprise
	return best


## [param package] lies by [param customer], who it's for: they come and get it.
func _leave_with(package: Package, customer: Character, position: Vector3) -> void:
	var home := Home.of_customer(customer)
	customer.claim(package)
	_serve(home)
	_result("lawn", home, position, _bonus(package, customer))


## A package not for [param customer] landed by them: they shake their head and
## keep waiting, and it stays where it fell. "wrong_house" for one addressed to
## another home, else "wrong_item".
func _wrong(package: Package, customer: Character, position: Vector3) -> void:
	customer.shake_head()
	_result("wrong_house" if package.address != null else "wrong_item", Home.of_customer(customer), position)


## A new packed box like [param like] (its item; plain if gone or itemless),
## for a customer whose mailbox swallowed [param like].
func _fresh_package(like: Package) -> Package:
	var fresh := PACKAGE_SCENE.instantiate() as Package
	if is_instance_valid(like) and like.item != null:
		fresh.item = like.item
		fresh.packed = true
		fresh.fragile = like.fragile
	return fresh


## A home's customer was served: its windows are mended.
func _serve(home: Home) -> void:
	if is_instance_valid(home):
		home.repair_windows()


## What delivering [param package] to [param customer] pays on top of points: its item's
## DeliveryItem.pay_bonus, surprise_bonus for each thing in it if they ordered a surprise, and
## fragile_bonus if it's fragile.
func _bonus(package: Package, customer: Character) -> int:
	if not is_instance_valid(package) or package.item == null:
		return 0
	var bonus := package.item.pay_bonus
	if DeliveryRules.wants_surprise(customer):
		bonus += surprise_bonus * maxi(package.item.ingredients.size(), 1)
	if package.fragile:
		bonus += fragile_bonus
	return bonus


## The money [param result] adds, with [param bonus] on top.
func _pay(result: String, bonus: int) -> int:
	return int(points.get(result, 0)) + bonus


func _result(result: String, home: Home, position: Vector3, bonus := 0) -> void:
	if closed:
		delivered.emit(result, home, position)
		return
	_add_points(_pay(result, bonus))
	if _pay(result, bonus) > 0:
		Sfx.play(&"delivery_paid")
		Sfx.play(&"day_won")
	delivered.emit(result, home, position)
	_popup(result, position, bonus)


## Pays call_bonus for each of [param count] customers called early, and pops it up over
## [param at] (on the ground). Nothing once closed.
func pay_call(count: int, at: Vector3) -> void:
	if closed:
		return
	var amount := count * call_bonus
	_add_points(amount)
	_pop_money(amount, at)


## Adds [param amount] to the score (kept at 0 or above); signals a change.
func _add_points(amount: int) -> void:
	var new_score := maxi(score + amount, 0)
	if new_score == score:
		return
	score = new_score
	score_changed.emit(score)


## The popup's text for [param result] ("+$12", "−$5"), empty for one worth 0.
## [param bonus] is on top of its points.
func popup_text(result: String, bonus := 0) -> String:
	return _money_text(_pay(result, bonus))


## [param amount] as a popup shows it, empty for 0.
func _money_text(amount: int) -> String:
	if amount > 0:
		return "+$%d" % amount
	if amount < 0:
		return "−$%d" % -amount
	return ""


## Pops the money [param result] paid up over [param position].
func _popup(result: String, position: Vector3, bonus: int) -> void:
	_pop_money(_pay(result, bonus), position)


## The lowest step no popup near [param position] is on. [param label] is on it from now.
func _free_step(label: Label3D, position: Vector3) -> int:
	_popups = _popups.filter(func(popup: Array) -> bool: return is_instance_valid(popup[0]))
	var taken := {}
	for popup in _popups:
		var apart: Vector3 = popup[1] - position
		apart.y = 0.0
		if apart.length() < popup_width:
			taken[popup[2]] = true
	var step := 0
	while taken.has(step):
		step += 1
	_popups.append([label, position, step])
	return step


## Pops [param amount] up over [param position]: gold (red when lost), outlined, facing
## the camera, rising and fading. Nothing pops for 0.
func _pop_money(amount: int, position: Vector3) -> void:
	var text := _money_text(amount)
	if text.is_empty():
		return
	last_popup_text = text
	var label := Label3D.new()
	label.name = "Popup"
	label.top_level = true
	label.text = text
	label.font_size = popup_font_size
	label.outline_size = popup_outline
	label.modulate = points_loss_color if amount < 0 else points_gain_color
	label.outline_modulate = Color(0.12, 0.1, 0.15)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.01
	add_child(label)
	label.global_position = position + Vector3.UP * (popup_height + _free_step(label, position) * popup_step)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "global_position", label.global_position + Vector3.UP * popup_rise,
			popup_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	label.scale = Vector3.ONE * 0.6
	tween.tween_property(label, "scale", Vector3.ONE, 0.25).set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_BACK)
	var fade := popup_time * 0.35
	tween.tween_property(label, "modulate:a", 0.0, fade).set_delay(popup_time - fade)
	tween.tween_property(label, "outline_modulate:a", 0.0, fade).set_delay(popup_time - fade)
	tween.chain().tween_callback(label.queue_free)
