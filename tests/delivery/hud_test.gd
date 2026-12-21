extends GameTest
## Deliveries keeps the team's money (score): each result adds its pay (read
## from points), the money never goes below 0, score_changed fires with the
## new value, and the popup shows the money after the word ("+$N" / "−$N",
## nothing for a result worth 0). A Hud wired to it reads "$" + the money.
## Drives the private _result() on a Deliveries alone, with no home. No
## result in the table loses money, so the test adds its own ("test_loss")
## to check the floor at 0 and the minus popup.

const MINUS := "−"

var deliveries: Deliveries
var hud: Hud
var changes: Array[int] = []


func run() -> void:
	deliveries = Deliveries.new()
	root.add_child(deliveries)
	hud = Hud.new()
	hud.deliveries = deliveries
	root.add_child(hud)
	await wait_frames(2)
	deliveries.score_changed.connect(func(value: int) -> void: changes.append(value))
	var handed: int = deliveries.points.handed_over
	var loss := 1 - handed
	deliveries.points["test_loss"] = loss
	deliveries.popup_texts["test_loss"] = "Loss!"
	check("starting values: a hand-over scores", handed > 1, "%d" % handed)

	check("the score starts at 0", deliveries.score == 0, "%d" % deliveries.score)
	check("the HUD starts at $0", hud.score_text() == "$0", "\"%s\"" % hud.score_text())

	# A loss from 0 stays at 0.
	deliveries._result("test_loss", null, Vector3.ZERO)
	check("a loss from 0 stays 0", deliveries.score == 0, "%d" % deliveries.score)
	check("no score_changed when it stays 0", changes.is_empty(), str(changes))
	var loss_text := "%s %s$%d" % [deliveries.popup_texts.test_loss, MINUS, -loss]
	check("the loss popup shows its points", deliveries.last_popup_text == loss_text,
			"\"%s\", wanted \"%s\"" % [deliveries.last_popup_text, loss_text])

	# Handed over adds its points.
	deliveries._result("handed_over", null, Vector3.ZERO)
	check("handed over scores its points", deliveries.score == handed, "%d" % deliveries.score)
	check("score_changed fired with the new score", changes == [handed], str(changes))
	check("the HUD reads $ and the money", hud.score_text() == "$%d" % deliveries.score,
			"\"%s\", money %d" % [hud.score_text(), deliveries.score])
	var handed_text := "%s +$%d" % [deliveries.popup_texts.handed_over, handed]
	check("the handed-over popup shows its points", deliveries.last_popup_text == handed_text
			and deliveries.last_popup_text.contains(deliveries.popup_texts.handed_over),
			"\"%s\", wanted \"%s\"" % [deliveries.last_popup_text, handed_text])
	check("the popup label shows the same text", _has_label(handed_text))
	var popup := _last_popup()
	var points_label := popup.get_node_or_null("Points") as Label3D if popup else null
	check("the points are their own line, bigger than the word", points_label != null
			and points_label.text == "+$%d" % handed and points_label.font_size > popup.font_size,
			"%s" % [points_label.text if points_label else "no Points label"])

	# Then a loss takes its points away.
	deliveries._result("test_loss", null, Vector3.ZERO)
	check("handed over then a loss", deliveries.score == handed + loss,
			"%d, wanted %d" % [deliveries.score, handed + loss])
	check("score_changed fired again with the new score", changes == [handed, handed + loss],
			str(changes))
	check("the HUD follows the money down", hud.score_text() == "$%d" % (handed + loss),
			"\"%s\"" % hud.score_text())

	# A bonk is worth 0: no number, no change.
	deliveries._result("bonk", null, Vector3.ZERO)
	check("a bonk popup has no money", deliveries.last_popup_text == deliveries.popup_texts.bonk
			and not deliveries.last_popup_text.contains("+") and not deliveries.last_popup_text.contains("$")
			and not deliveries.last_popup_text.contains(MINUS), deliveries.last_popup_text)
	check("a bonk doesn't change the score", deliveries.score == handed + loss
			and changes.size() == 2, "%d, %s" % [deliveries.score, changes])

	# Every other result adds its own points.
	for result: String in ["doorstep", "mailbox", "lawn"]:
		var before := deliveries.score
		var amount: int = deliveries.points[result]
		deliveries._result(result, null, Vector3.ZERO)
		check("%s scores its points" % result, deliveries.score == before + amount,
				"%d, wanted %d" % [deliveries.score, before + amount])
		check("%s popup shows +$%d" % [result, amount], deliveries.last_popup_text
				== "%s +$%d" % [deliveries.popup_texts[result], amount], deliveries.last_popup_text)


func _last_popup() -> Label3D:
	var found: Label3D = null
	for child in deliveries.get_children():
		if child is Label3D:
			found = child
	return found


func _has_label(text: String) -> bool:
	for child in deliveries.get_children():
		if child is Label3D and Deliveries.shown_popup_text(child as Label3D) == text:
			return true
	return false
