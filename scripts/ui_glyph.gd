class_name UIGlyph
extends Control
## Vector-drawn bait & fish glyphs used across the HUD, shop and journal.

var kind: String = "worm"
var tint: Color = Color.WHITE
var glow: bool = false


func _init(p_kind: String = "worm", p_tint: Color = Color.WHITE, p_size: float = 28.0) -> void:
	kind = p_kind
	tint = p_tint
	custom_minimum_size = Vector2(p_size, p_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func set_glyph(p_kind: String, p_tint: Color) -> void:
	kind = p_kind
	tint = p_tint
	queue_redraw()


func _draw() -> void:
	var s: float = minf(size.x, size.y)
	if s <= 1.0:
		return
	var off := (size - Vector2(s, s)) * 0.5
	match kind:
		"worm":
			_draw_worm(off, s)
		"dough":
			_draw_dough(off, s)
		"minnow":
			_draw_minnow(off, s)
		"spinner":
			_draw_spinner(off, s)
		"frog":
			_draw_frog(off, s)
		"glowbug":
			_draw_glowbug(off, s)
		_:
			_draw_fish(off, s)


func _p(off: Vector2, s: float, x: float, y: float) -> Vector2:
	return off + Vector2(x * s, y * s)


func _draw_worm(off: Vector2, s: float) -> void:
	var pts: Array = []
	for i in range(14):
		var u := float(i) / 13.0
		pts.append(_p(off, s, 0.15 + u * 0.7, 0.52 + sin(u * 9.2 + 0.4) * 0.17))
	draw_polyline(pts, tint.darkened(0.5), s * 0.21, true)
	draw_polyline(pts, tint, s * 0.13, true)
	draw_circle(_p(off, s, 0.17, 0.44), s * 0.055, tint.lightened(0.35))


func _draw_dough(off: Vector2, s: float) -> void:
	draw_circle(_p(off, s, 0.5, 0.56), s * 0.31, tint.darkened(0.3))
	draw_circle(_p(off, s, 0.5, 0.54), s * 0.285, tint)
	draw_circle(_p(off, s, 0.42, 0.44), s * 0.09, tint.lightened(0.4))
	draw_arc(_p(off, s, 0.5, 0.54), s * 0.2, 0.3, 2.1, 10, tint.darkened(0.15), s * 0.035, true)
	draw_circle(_p(off, s, 0.68, 0.31), s * 0.035, tint.lightened(0.5))


func _draw_minnow(off: Vector2, s: float) -> void:
	var body := PackedVector2Array([
		_p(off, s, 0.12, 0.5), _p(off, s, 0.3, 0.32), _p(off, s, 0.55, 0.31), _p(off, s, 0.7, 0.44),
		_p(off, s, 0.86, 0.3), _p(off, s, 0.83, 0.5), _p(off, s, 0.86, 0.7), _p(off, s, 0.7, 0.56),
		_p(off, s, 0.55, 0.69), _p(off, s, 0.3, 0.68),
	])
	draw_colored_polygon(body, tint)
	draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3], body[4], body[5], body[6], body[7], body[8], body[9], body[0]]), tint.darkened(0.45), s * 0.035, true)
	draw_circle(_p(off, s, 0.23, 0.48), s * 0.035, Color(0.04, 0.06, 0.1))
	draw_arc(_p(off, s, 0.38, 0.5), s * 0.17, -1.2, 0.2, 8, tint.lightened(0.4), s * 0.035, true)


func _draw_spinner(off: Vector2, s: float) -> void:
	# Clevelis + flashing blade + firetail tassel.
	draw_circle(_p(off, s, 0.22, 0.34), s * 0.055, Color(0.8, 0.85, 0.92))
	draw_line(_p(off, s, 0.22, 0.34), _p(off, s, 0.36, 0.46), Color(0.75, 0.8, 0.88), s * 0.05, true)
	var blade := PackedVector2Array([
		_p(off, s, 0.34, 0.42), _p(off, s, 0.62, 0.2), _p(off, s, 0.7, 0.26),
		_p(off, s, 0.6, 0.52), _p(off, s, 0.42, 0.58),
	])
	draw_colored_polygon(blade, tint)
	draw_polyline(PackedVector2Array([blade[0], blade[1], blade[2], blade[3], blade[4], blade[0]]), tint.darkened(0.4), s * 0.035, true)
	draw_line(_p(off, s, 0.5, 0.36), _p(off, s, 0.63, 0.28), tint.lightened(0.5), s * 0.045, true)
	# tassel
	for k in range(3):
		draw_line(_p(off, s, 0.3, 0.52), _p(off, s, 0.16 + float(k) * 0.05, 0.78 + float(k) * 0.02), Color("FF6A2B") if k != 1 else Color("FFD05A"), s * 0.06, true)
	draw_circle(_p(off, s, 0.3, 0.52), s * 0.06, Color("FFE0A0"))


func _draw_frog(off: Vector2, s: float) -> void:
	var body := PackedVector2Array([
		_p(off, s, 0.22, 0.58), _p(off, s, 0.27, 0.38), _p(off, s, 0.42, 0.32), _p(off, s, 0.58, 0.32),
		_p(off, s, 0.73, 0.38), _p(off, s, 0.78, 0.58), _p(off, s, 0.67, 0.76), _p(off, s, 0.5, 0.8), _p(off, s, 0.33, 0.76),
	])
	draw_colored_polygon(body, tint)
	draw_polyline(PackedVector2Array([body[0], body[1], body[2], body[3], body[4], body[5], body[6], body[7], body[8], body[0]]), tint.darkened(0.45), s * 0.04, true)
	draw_circle(_p(off, s, 0.38, 0.33), s * 0.085, tint.lightened(0.12))
	draw_circle(_p(off, s, 0.62, 0.33), s * 0.085, tint.lightened(0.12))
	draw_circle(_p(off, s, 0.38, 0.31), s * 0.038, Color(0.04, 0.06, 0.08))
	draw_circle(_p(off, s, 0.62, 0.31), s * 0.038, Color(0.04, 0.06, 0.08))
	draw_arc(_p(off, s, 0.5, 0.56), s * 0.16, 0.25, PI - 0.25, 10, tint.darkened(0.5), s * 0.045, true)
	draw_line(_p(off, s, 0.25, 0.64), _p(off, s, 0.12, 0.82), tint.darkened(0.2), s * 0.07, true)
	draw_line(_p(off, s, 0.75, 0.64), _p(off, s, 0.88, 0.82), tint.darkened(0.2), s * 0.07, true)


func _draw_glowbug(off: Vector2, s: float) -> void:
	draw_circle(_p(off, s, 0.5, 0.56), s * 0.44, Color(tint.r, tint.g, tint.b, 0.14))
	draw_circle(_p(off, s, 0.5, 0.58), s * 0.3, Color(tint.r, tint.g, tint.b, 0.24))
	# wings
	draw_arc(_p(off, s, 0.5, 0.36), s * 0.28, PI * 1.08, PI * 1.92, 12, tint.lightened(0.35), s * 0.045, true)
	draw_line(_p(off, s, 0.5, 0.36), _p(off, s, 0.22, 0.42), tint.lightened(0.35), s * 0.035, true)
	draw_line(_p(off, s, 0.5, 0.36), _p(off, s, 0.78, 0.42), tint.lightened(0.35), s * 0.035, true)
	# body
	draw_circle(_p(off, s, 0.5, 0.5), s * 0.11, tint.darkened(0.35))
	draw_circle(_p(off, s, 0.5, 0.65), s * 0.16, tint)
	draw_circle(_p(off, s, 0.5, 0.65), s * 0.085, tint.lightened(0.65))
	# antennae
	draw_arc(_p(off, s, 0.42, 0.39), s * 0.13, PI * 0.6, PI * 1.3, 6, tint.darkened(0.1), s * 0.035, true)
	draw_arc(_p(off, s, 0.58, 0.39), s * 0.13, PI * 1.7, PI * 2.4, 6, tint.darkened(0.1), s * 0.035, true)
	draw_circle(_p(off, s, 0.78, 0.24), s * 0.035, tint.lightened(0.5))
	draw_circle(_p(off, s, 0.2, 0.78), s * 0.028, tint.lightened(0.4))


func _draw_fish(off: Vector2, s: float) -> void:
	# Generic fish silhouette used on journal & menu cards.
	var body := PackedVector2Array([
		_p(off, s, 0.08, 0.52), _p(off, s, 0.24, 0.3), _p(off, s, 0.5, 0.26), _p(off, s, 0.72, 0.4),
		_p(off, s, 0.92, 0.24), _p(off, s, 0.86, 0.52), _p(off, s, 0.92, 0.8), _p(off, s, 0.72, 0.64),
		_p(off, s, 0.5, 0.78), _p(off, s, 0.24, 0.74),
	])
	draw_colored_polygon(body, tint)
	var fin := PackedVector2Array([_p(off, s, 0.38, 0.32), _p(off, s, 0.55, 0.1), _p(off, s, 0.62, 0.35)])
	draw_colored_polygon(fin, Color(tint.r, tint.g, tint.b, 0.8))
	draw_circle(_p(off, s, 0.22, 0.49), s * 0.045, Color(0.02, 0.04, 0.08, 0.9))
	draw_arc(_p(off, s, 0.42, 0.52), s * 0.2, -0.9, 0.5, 8, Color(1, 1, 1, 0.25), s * 0.035, true)
