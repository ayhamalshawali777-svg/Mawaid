extends RefCounted
## Rounded-rectangle loops used by the menu backdrop traffic.

const RINGS := [Rect2(60, 50, 1160, 620), Rect2(150, 120, 980, 480), Rect2(300, 210, 680, 300)]
const CORNER := 46.0


static func length(rc: Rect2) -> float:
	return 2.0 * (rc.size.x - 2.0 * CORNER) + 2.0 * (rc.size.y - 2.0 * CORNER) + TAU * CORNER


## Position and heading on a rounded-rectangle loop after travelling distance d (clockwise).
static func at(rc: Rect2, d: float) -> Array:
	var per := length(rc)
	d = fposmod(d, per)
	var sx := rc.size.x - 2.0 * CORNER
	var sy := rc.size.y - 2.0 * CORNER
	var arc := PI * 0.5 * CORNER
	var x0 := rc.position.x
	var y0 := rc.position.y
	var x1 := rc.end.x
	var y1 := rc.end.y
	if d < sx:
		return [Vector2(x0 + CORNER + d, y0), 0.0]
	d -= sx
	if d < arc:
		var a := -PI / 2.0 + d / CORNER
		return [Vector2(x1 - CORNER, y0 + CORNER) + Vector2(cos(a), sin(a)) * CORNER, a + PI / 2.0]
	d -= arc
	if d < sy:
		return [Vector2(x1, y0 + CORNER + d), PI / 2.0]
	d -= sy
	if d < arc:
		var a := d / CORNER
		return [Vector2(x1 - CORNER, y1 - CORNER) + Vector2(cos(a), sin(a)) * CORNER, a + PI / 2.0]
	d -= arc
	if d < sx:
		return [Vector2(x1 - CORNER - d, y1), PI]
	d -= sx
	if d < arc:
		var a := PI / 2.0 + d / CORNER
		return [Vector2(x0 + CORNER, y1 - CORNER) + Vector2(cos(a), sin(a)) * CORNER, a + PI / 2.0]
	d -= arc
	if d < sy:
		return [Vector2(x0, y1 - CORNER - d), -PI / 2.0]
	d -= sy
	var a := PI + d / CORNER
	return [Vector2(x0 + CORNER, y0 + CORNER) + Vector2(cos(a), sin(a)) * CORNER, a + PI / 2.0]
