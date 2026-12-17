class_name SafeZones
extends RefCounted
## Where pests never go: every SafeZone (group "safe_zones", the post office
## room) and every fenced yard (group "yards", GreyboxHome.yard_contains).


## True when [param point] (world space) is inside any safe zone or yard,
## each grown by [param margin] (m).
static func contains(tree: SceneTree, point: Vector3, margin := 0.0) -> bool:
	for zone in tree.get_nodes_in_group("safe_zones"):
		if zone is SafeZone and (zone as SafeZone).contains(point, margin):
			return true
	for home in tree.get_nodes_in_group("yards"):
		if home is GreyboxHome and (home as GreyboxHome).yard_contains(point, margin):
			return true
	return false
