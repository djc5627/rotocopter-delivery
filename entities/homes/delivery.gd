class_name Delivery
extends RefCounted
## Grades where a package landed.
##
## Perfect: caught by a mailbox. Good: landed on a porch. Sloppy: landed on a
## lawn. Miss: anywhere else. Whether the home wanted a package is decided by
## the DeliveryTracker, not here.

enum Tier { PERFECT, GOOD, SLOPPY, MISS }


## Short name for a tier, for popups and the debug overlay.
static func tier_name(tier: Tier) -> String:
	return ["PERFECT", "GOOD", "SLOPPY", "MISS"][tier]


## Grades a landing at [param point] on [param collider] (what the package
## hit). Returns a Dictionary with [code]tier[/code] (a Tier) and
## [code]home[/code] (the Home or GreyboxHome it landed on, or null).
static func grade(space: PhysicsDirectSpaceState3D, point: Vector3, collider: Object) -> Dictionary:
	var mailbox := collider as DeliveryZone
	if mailbox and mailbox.kind == DeliveryZone.Kind.MAILBOX:
		return {"tier": Tier.PERFECT, "home": mailbox.get_lot()}

	var query := PhysicsPointQueryParameters3D.new()
	query.position = point + Vector3.UP * 0.05
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = DeliveryZone.DELIVERY_LAYER
	var best: DeliveryZone = null
	for result: Dictionary in space.intersect_point(query):
		var zone := result.collider as DeliveryZone
		# Porch beats lawn where they overlap (the porch zone sits on the lawn).
		if zone and (best == null or zone.kind < best.kind):
			best = zone
	if best == null:
		return {"tier": Tier.MISS, "home": null}
	var tier := Tier.GOOD if best.kind == DeliveryZone.Kind.PORCH else Tier.SLOPPY
	return {"tier": tier, "home": best.get_lot()}
