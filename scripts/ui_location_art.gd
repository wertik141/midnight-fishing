class_name UILocationArt
extends Control
## Stylised 2D postcard illustration of a fishing location, drawn in code.

var loc_id: String = "pinewood"
var pal: Dictionary = {}


func _init(p_loc: String = "pinewood") -> void:
	loc_id = p_loc
	pal = GameData.LOCATIONS[p_loc]
	custom_minimum_size = Vector2(360, 180)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 4.0 or h < 4.0 or pal.is_empty():
		return
	var horizon := h * 0.7
	# Sky gradient
	var top: Color = pal["sky_top"]
	var mid: Color = pal["sky_horizon"]
	var glow: Color = pal["sky_glow"]
	var bands := 28
	for i in range(bands):
		var u := float(i) / float(bands - 1)
		var c := top.lerp(mid, pow(u, 1.25)).lerp(glow, pow(u, 4.5) * 0.6)
		draw_rect(Rect2(0, horizon * float(i) / bands, w, horizon / bands + 1.0), c)
	# Stars
	for i in range(22):
		var sx := fposmod(sin(float(i) * 12.9898 + 4.1) * 43758.5, 1.0) * w
		var sy := fposmod(sin(float(i) * 78.233 + 1.7) * 12543.7, 1.0) * horizon * 0.62
		var a := 0.35 + 0.5 * absf(sin(float(i) * 3.1))
		if pal["star_intensity"] < 0.4 and i % 3 != 0:
			continue
		draw_circle(Vector2(sx, sy), 1.1 + 0.8 * absf(sin(float(i))), Color(0.85, 0.92, 1.0, a))
	# Aurora
	var aurora_amt: float = pal["aurora"]
	if aurora_amt > 0.05:
		for k in range(4):
			var pts_top := PackedVector2Array()
			var pts_bot := PackedVector2Array()
			var steps := 24
			for i in range(steps + 1):
				var u := float(i) / float(steps)
				var x := u * w
				var base_y := horizon * (0.22 + 0.05 * float(k)) + sin(u * 7.0 + float(k) * 1.7) * horizon * 0.07
				var height := horizon * (0.12 + 0.04 * float(k))
				pts_top.append(Vector2(x, base_y))
				pts_bot.append(Vector2(x, base_y + height))
			for i in range(steps):
				var col_top := (pal["aurora_a"] as Color).lerp(pal["aurora_b"], float(k) / 3.0)
				col_top.a = 0.08 + 0.04 * float(3 - k)
				var poly := PackedVector2Array([pts_top[i], pts_top[i + 1], pts_bot[i + 1], pts_bot[i]])
				draw_colored_polygon(poly, col_top)
	# Moon
	var mc: Color = pal["moon_color"]
	var ms: float = float(pal["moon_size"]) * w * 1.35
	var mpos := Vector2(w * (0.68 if loc_id != "mistcove" else 0.72), horizon * (0.28 if loc_id != "emberpier" else 0.2))
	draw_circle(mpos, ms * 3.2, Color(mc.r, mc.g, mc.b, 0.07))
	draw_circle(mpos, ms * 1.9, Color(mc.r, mc.g, mc.b, 0.12))
	draw_circle(mpos, ms, mc)
	draw_circle(mpos + Vector2(ms * 0.38, ms * 0.12), ms * 1.02, Color(mid.r, mid.g, mid.b, 0.55) if loc_id != "emberpier" else Color(0.1, 0.09, 0.13, 0.6))
	# Mountains
	var mcol := mid.darkened(0.55)
	draw_colored_polygon(PackedVector2Array([Vector2(0, horizon), Vector2(w * 0.12, horizon * 0.52), Vector2(w * 0.25, horizon * 0.78), Vector2(w * 0.42, horizon * 0.4), Vector2(w * 0.6, horizon * 0.72), Vector2(w * 0.8, horizon * 0.46), Vector2(w, horizon * 0.7), Vector2(w, horizon), Vector2(0, horizon)]), mcol)
	# Forest silhouettes
	var tcol := mid.darkened(0.72)
	for layer in range(2):
		var ybase := horizon - 4.0 + float(layer) * 6.0
		var seed_off := float(layer) * 13.0
		var x := -10.0
		while x < w + 10.0:
			var r := 8.0 + fposmod(sin(x * 0.17 + seed_off) * 913.7, 1.0) * 13.0
			var th := r * (2.2 + fposmod(cos(x * 0.11 + seed_off) * 317.3, 1.0) * 1.1)
			var base_x := x
			var c := tcol.lerp(pal["tree_tint"], 0.12) if layer == 0 else tcol
			c.a = 1.0
			draw_colored_polygon(PackedVector2Array([Vector2(base_x, ybase), Vector2(base_x + r * 0.55, ybase - th * 0.5), Vector2(base_x + r * 0.32, ybase - th * 0.5), Vector2(base_x + r * 0.85, ybase - th * 0.82), Vector2(base_x + r * 0.45, ybase - th * 0.82), Vector2(base_x + r * 1.1, ybase - th), Vector2(base_x + r * 1.75, ybase - th * 0.82), Vector2(base_x + r * 1.35, ybase - th * 0.82), Vector2(base_x + r * 1.88, ybase - th * 0.5), Vector2(base_x + r * 1.65, ybase - th * 0.5), Vector2(base_x + r * 2.2, ybase)]), c)
			x += r * (1.7 + fposmod(sin(x * 0.31 + seed_off) * 517.3, 1.0) * 1.4)
	# Water
	var water_top := horizon
	var wbands := 16
	for i in range(wbands):
		var u := float(i) / float(wbands - 1)
		var c2 := (pal["water_sky"] as Color).lerp(pal["water_deep"], 0.25 + u * 0.75)
		c2 = c2.darkened(0.15)
		draw_rect(Rect2(0, water_top + (h - water_top) * float(i) / wbands, w, (h - water_top) / wbands + 1.0), c2)
	# Moon glitter path
	var lane_x := mpos.x
	for i in range(14):
		var u := float(i) / 13.0
		var ly := water_top + 5.0 + u * (h - water_top - 8.0)
		var half := (4.0 + u * 26.0) * (0.5 + 0.5 * absf(sin(float(i) * 2.3 + 0.7)))
		var la := 0.34 * (1.0 - u * 0.55)
		draw_line(Vector2(lane_x - half, ly), Vector2(lane_x + half, ly), Color(mc.r, mc.g, mc.b, la), 1.6 + u * 0.8, true)
	# Lantern post & warm reflection
	var lamp := Vector2(w * 0.24, horizon - 14.0)
	var lc: Color = pal["lantern_color"]
	draw_rect(Rect2(lamp.x - 2.0, horizon - 20.0, 4.0, 24.0), Color(0.12, 0.09, 0.07, 0.95))
	draw_rect(Rect2(lamp.x - 9.0, lamp.y - 7.0, 18.0, 5.0), Color(0.12, 0.09, 0.07, 0.95))
	draw_circle(lamp, 16.0, Color(lc.r, lc.g, lc.b, 0.16))
	draw_circle(lamp + Vector2(0, 6), 6.5, Color(lc.r, lc.g, lc.b, 0.35))
	draw_rect(Rect2(lamp.x - 4.0, lamp.y + 1.0, 8.0, 10.0), lc.lightened(0.25))
	for i in range(8):
		var u2 := float(i) / 7.0
		var ly2 := horizon + 2.0 + u2 * (h - horizon - 6.0)
		var hw := (3.0 + u2 * 11.0) * (0.65 + 0.35 * sin(float(i) * 2.1 + 1.4))
		draw_line(Vector2(lamp.x - hw, ly2), Vector2(lamp.x + hw, ly2), Color(lc.r, lc.g, lc.b, 0.42 * (1.0 - u2 * 0.6)), 1.8, true)
	# Foreground ripples
	for i in range(5):
		var ry := water_top + 12.0 + float(i) * (h - water_top) * 0.17
		var rx := fposmod(sin(float(i) * 5.1 + 0.3) * 811.3, 1.0) * w * 0.7 + 10.0
		draw_arc(Vector2(rx, ry), 14.0 + float(i) * 4.0, 0.2, 2.6, 12, Color(0.65, 0.82, 0.95, 0.16), 1.4, true)
	# Rain overlay for Emberfall Pier
	if float(pal["rain"]) > 0.2:
		for i in range(34):
			var rx2 := fposmod(sin(float(i) * 9.17 + 3.0) * 1731.3, 1.0) * w
			var ry2 := fposmod(cos(float(i) * 4.71 + 1.0) * 931.7, 1.0) * h * 0.85
			draw_line(Vector2(rx2, ry2), Vector2(rx2 - 3.0, ry2 + 12.0), Color(0.75, 0.84, 1.0, 0.25), 1.3, true)
