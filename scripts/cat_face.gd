extends Control
## Rosto de gatinho desenhado em 2D (splash, menu e HUD).

var fur := Color(0.96, 0.94, 0.90)
var iris := Color(0.23, 0.53, 1.0)
var stripes := false
var chubby := false

func setup(p_fur: Color, p_iris: Color, p_stripes := false, p_chubby := false) -> void:
	fur = p_fur
	iris = p_iris
	stripes = p_stripes
	chubby = p_chubby
	queue_redraw()

func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var r := s * (0.40 if chubby else 0.36)
	var dark := fur.darkened(0.25)
	# Orelhas
	for side in [-1.0, 1.0]:
		var base := c + Vector2(side * r * 0.72, -r * 0.55)
		var tip := c + Vector2(side * r * 0.95, -r * 1.18)
		var inner := c + Vector2(side * r * 0.15, -r * 0.85)
		draw_colored_polygon(PackedVector2Array([base, tip, inner]), fur)
		var pink_base := c + Vector2(side * r * 0.62, -r * 0.62)
		var pink_tip := c + Vector2(side * r * 0.82, -r * 1.00)
		var pink_inner := c + Vector2(side * r * 0.30, -r * 0.80)
		draw_colored_polygon(PackedVector2Array([pink_base, pink_tip, pink_inner]),
				Color(0.98, 0.62, 0.72))
	# Cabeca
	draw_circle(c, r, fur)
	if stripes:
		for i in range(-1, 2):
			var x := c.x + i * r * 0.38
			draw_line(Vector2(x, c.y - r * 0.98), Vector2(x, c.y - r * 0.62), dark, s * 0.045)
		for side in [-1.0, 1.0]:
			for j in range(2):
				var y := c.y - r * 0.1 + j * r * 0.35
				draw_line(c + Vector2(side * r * 0.98, y - c.y),
						c + Vector2(side * r * 0.68, y - c.y), dark, s * 0.04)
	# Olhos
	for side in [-1.0, 1.0]:
		var eye := c + Vector2(side * r * 0.38, -r * 0.12)
		draw_circle(eye, r * 0.20, Color.WHITE)
		draw_circle(eye, r * 0.15, iris)
		draw_circle(eye, r * 0.07, Color(0.08, 0.08, 0.10))
		draw_circle(eye + Vector2(r * 0.05, -r * 0.05), r * 0.035, Color.WHITE)
	# Focinho, nariz e boca
	draw_circle(c + Vector2(0, r * 0.42), r * 0.30, fur.lightened(0.12))
	var nose := PackedVector2Array([
		c + Vector2(-r * 0.11, r * 0.28), c + Vector2(r * 0.11, r * 0.28),
		c + Vector2(0, r * 0.42)])
	draw_colored_polygon(nose, Color(0.94, 0.44, 0.61))
	draw_arc(c + Vector2(-r * 0.13, r * 0.42), r * 0.13, 0.15 * PI, 0.95 * PI, 16,
			Color(0.25, 0.18, 0.16), s * 0.022)
	draw_arc(c + Vector2(r * 0.13, r * 0.42), r * 0.13, 0.05 * PI, 0.85 * PI, 16,
			Color(0.25, 0.18, 0.16), s * 0.022)
	# Bigodes
	var whisker := Color(0.45, 0.40, 0.38, 0.8)
	for side in [-1.0, 1.0]:
		for j in range(3):
			var y := r * (0.22 + j * 0.14)
			draw_line(c + Vector2(side * r * 0.45, y),
					c + Vector2(side * r * 1.25, y + (j - 1) * r * 0.10), whisker, s * 0.016)
