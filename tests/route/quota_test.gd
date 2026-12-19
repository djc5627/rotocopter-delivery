extends GameTest
## The shift's quota: deliveries to people and into mailboxes both count
## towards minimum_deliveries. Reaching it at the bell is "Shift over!";
## falling short is "Fired!" (see results_test).

func run() -> void:
	var level := load_level("res://levels/test_ride.tscn")
	await wait_frames(3)
	var route: RouteRun = level.get_node("RouteRun")
	var tracker: DeliveryTracker = level.get_node("DeliveryTracker")
	var results: ResultsScreen = level.get_node("ResultsScreen")

	var needed := route.minimum_deliveries
	check("the quota is at least 2", needed >= 2, "%d" % needed)
	tracker.deliveries = needed - 2
	tracker.close_deliveries = 1
	check("one short isn't enough", route.delivered() == needed - 1, "%d" % route.delivered())
	tracker.tally[Delivery.Tier.GOOD] += 1
	check("mailbox deliveries count", route.delivered() == needed, "%d" % route.delivered())
	check("not fired before the bell", not route.is_fired())

	route.finish()
	check("quota met: not fired", not route.is_fired())
	await wait_seconds(results.show_delay + 0.5)
	check("title says the shift's over", results.title_text() == "Shift over!", results.title_text())
