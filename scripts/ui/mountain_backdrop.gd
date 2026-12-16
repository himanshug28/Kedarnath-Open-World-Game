extends Control
## Procedural Himalayan mountain backdrop for the main menu.
## Pure drawing code - no texture assets required.

const RIDGE_SEGMENTS := 32


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	var w := size.x
	var h := size.y

	# Sun / moon glow low on the horizon.
	draw_circle(Vector2(w * 0.72, h * 0.30), h * 0.085, Color(0.95, 0.82, 0.6, 0.10))
	draw_circle(Vector2(w * 0.72, h * 0.30), h * 0.045, Color(0.98, 0.88, 0.68, 0.35))
	draw_circle(Vector2(w * 0.72, h * 0.30), h * 0.022, Color(1.0, 0.92, 0.78, 0.8))

	# Far snowy range.
	_draw_range(w, h, 0.62, 0.20, 0.0, Color(0.42, 0.50, 0.64, 0.9), Color(0.82, 0.87, 0.94, 0.9))
	# Mid range.
	_draw_range(w, h, 0.72, 0.16, 1.7, Color(0.25, 0.33, 0.45, 0.95), Color(0.68, 0.74, 0.84, 0.85))
	# Near dark ridge.
	_draw_range(w, h, 0.86, 0.12, 3.4, Color(0.10, 0.15, 0.22, 1.0), Color(0.4, 0.46, 0.55, 0.7))

	# Valley mist.
	draw_rect(Rect2(0, h * 0.78, w, h * 0.22), Color(0.55, 0.62, 0.72, 0.06))


func _draw_range(w: float, h: float, base: float, amplitude: float, seed_offset: float, color: Color, snow_color: Color) -> void:
	var points := PackedVector2Array()
	points.append(Vector2(0, h))
	var peak_points: Array[Vector2] = []
	for i in RIDGE_SEGMENTS + 1:
		var t := float(i) / float(RIDGE_SEGMENTS)
		var wave := sin(t * 9.0 + seed_offset) * 0.5 + 0.5
		var wave2 := sin(t * 23.0 + seed_offset * 2.3) * 0.5 + 0.5
		var y := h * base - (wave * 0.75 + wave2 * 0.25) * amplitude * h
		var p := Vector2(t * w, y)
		points.append(p)
		peak_points.append(p)
	points.append(Vector2(w, h))
	draw_colored_polygon(points, color)

	# Snow caps on local peaks.
	for i in range(1, peak_points.size() - 1):
		var prev := peak_points[i - 1]
		var cur := peak_points[i]
		var nxt := peak_points[i + 1]
		if cur.y < prev.y and cur.y < nxt.y:
			var cap_h := amplitude * h * 0.28
			var cap_w := w * 0.02
			var tri := PackedVector2Array([
				cur + Vector2(0, -cap_h * 0.15),
				cur + Vector2(-cap_w, cap_h),
				cur + Vector2(cap_w, cap_h),
			])
			draw_colored_polygon(tri, snow_color)
