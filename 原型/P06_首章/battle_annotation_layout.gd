extends RefCounted

# Nameplates and gauges are hard obstacles. Never choose a least-overlapping
# fallback: callers can omit a transient impact, but cannot cover a unit's name.
static func place(extent: Vector2, anchor: Vector2, bounds: Rect2,
		obstacles: Array[Rect2], preferred: Array[Vector2] = []) -> Rect2:
	if extent.x > bounds.size.x or extent.y > bounds.size.y:
		return Rect2()
	var candidates: Array[Vector2] = preferred.duplicate()
	var stride := maxf(14.0, extent.y + 6.0)
	for ring in range(1, 9):
		for direction: Vector2 in [Vector2(0, -1), Vector2(1, -1), Vector2(-1, -1),
				Vector2(1, 0), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1), Vector2(0, 1)]:
			candidates.append(direction * stride * ring - extent * 0.5)
	var best := Rect2()
	var best_distance := INF
	for offset: Vector2 in candidates:
		var box := Rect2((anchor + offset).clamp(bounds.position, bounds.end - extent), extent)
		if obstacles.any(func(rect: Rect2) -> bool: return rect.intersects(box)):
			continue
		var distance := box.get_center().distance_squared_to(anchor)
		if distance < best_distance:
			best = box
			best_distance = distance
	if best.has_area():
		return best
	# A long weak-point card can need a lane beyond the local neighbourhood.
	var point := bounds.position
	while point.y + extent.y <= bounds.end.y:
		point.x = bounds.position.x
		while point.x + extent.x <= bounds.end.x:
			var box := Rect2(point, extent)
			if not obstacles.any(func(rect: Rect2) -> bool: return rect.intersects(box)):
				var distance := box.get_center().distance_squared_to(anchor)
				if distance < best_distance:
					best = box
					best_distance = distance
			point.x += stride
		point.y += stride
	return best
