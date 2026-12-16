class_name UIKit
extends RefCounted
## Shared look & feel helpers for Midnight Fishing's interface.

const BG := Color("060D1A")
const BG_DEEP := Color("03070F")
const PANEL_BG := Color(0.035, 0.06, 0.105, 0.88)
const PANEL_SOLID := Color(0.04, 0.068, 0.115, 0.985)
const GOLD := Color("F4C56A")
const GOLD_BRIGHT := Color("FFE0A0")
const GOLD_DEEP := Color("C79749")
const TEXT := Color("EEF4FA")
const MUTED := Color("94A8BC")
const DIM := Color("62758A")
const CYAN := Color("78D7F2")
const RED := Color("FF6B5C")
const GREEN := Color("7FE0B4")
const WARN := Color("FFB454")

static var _fonts_ready := false
static var font_title: FontFile
static var font_heading: FontFile
static var font_caps: FontFile
static var font_body: FontFile
static var font_bold: FontFile
static var font_light: FontFile
static var font_italic: FontFile
static var font_button: FontVariation
static var _spaced_cache: Dictionary = {}
static var _icon_cache: Dictionary = {}
static var _display_title: FontFile
static var _display_heading: FontFile
static var _display_caps: FontFile


static func ensure_fonts() -> void:
	if not _fonts_ready:
		_fonts_ready = true
		_display_title = load("res://assets/fonts/CinzelDecorative-Bold.ttf")
		_display_heading = load("res://assets/fonts/Marcellus-Regular.ttf")
		_display_caps = load("res://assets/fonts/MarcellusSC-Regular.ttf")
		font_body = load("res://assets/fonts/Lato-Regular.ttf")
		font_bold = load("res://assets/fonts/Lato-Bold.ttf")
		font_light = load("res://assets/fonts/Lato-Light.ttf")
		font_italic = load("res://assets/fonts/Lato-Italic.ttf")
		font_button = FontVariation.new()
	# The decorative display fonts have no Cyrillic glyphs, so Russian falls back to Lato Bold.
	if Loc.lang == "ru":
		font_title = font_bold
		font_heading = font_bold
		font_caps = font_bold
	else:
		font_title = _display_title
		font_heading = _display_heading
		font_caps = _display_caps
	font_button.base_font = font_bold
	font_button.spacing_glyph = 1


static func spaced_font(base: Font, spacing: int) -> FontVariation:
	ensure_fonts()
	var key := "%d_%d" % [base.get_instance_id(), spacing]
	if _spaced_cache.has(key):
		return _spaced_cache[key]
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = spacing
	_spaced_cache[key] = fv
	return fv


static func build_theme() -> Theme:
	ensure_fonts()
	var theme := Theme.new()
	theme.default_font = font_body
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", TEXT)
	theme.set_font("font", "Button", font_button)
	theme.set_font_size("font_size", "Button", 16)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(c, "Button", TEXT)
	theme.set_color("font_disabled_color", "Button", Color(0.6, 0.66, 0.72, 0.45))
	theme.set_stylebox("panel", "PanelContainer", panel_style())
	return theme


static func panel_style(bg: Color = PANEL_BG, border: Color = Color(1, 1, 1, 0.085), border_width: int = 1, radius: int = 16, shadow: bool = true, pad: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = border_width
	s.border_width_top = border_width
	s.border_width_right = border_width
	s.border_width_bottom = border_width
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.anti_aliasing = true
	if shadow:
		s.shadow_color = Color(0, 0, 0, 0.35)
		s.shadow_size = 10
		s.shadow_offset = Vector2(0, 4)
	if pad > 0:
		s.content_margin_left = pad
		s.content_margin_right = pad
		s.content_margin_top = pad
		s.content_margin_bottom = pad
	return s


static func flat_style(bg: Color, radius: int = 8, border: Color = Color.TRANSPARENT, border_width: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = border_width
	s.border_width_top = border_width
	s.border_width_right = border_width
	s.border_width_bottom = border_width
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.anti_aliasing = true
	return s


static func panel(style: StyleBox = null, pad: int = 0) -> PanelContainer:
	var p := PanelContainer.new()
	if style != null:
		p.add_theme_stylebox_override("panel", style)
	if pad > 0:
		p.add_theme_stylebox_override("panel", panel_style(PANEL_BG, Color(1, 1, 1, 0.085), 1, 16, true, pad))
	return p


static func label(text: String, size: int = 18, color: Color = TEXT, font: Font = null, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	ensure_fonts()
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font if font != null else font_body)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func spaced(text: String, size: int = 14, color: Color = GOLD, spacing: int = 3, base: Font = null) -> Label:
	ensure_fonts()
	var l := label(text, size, color, base if base != null else font_caps)
	l.add_theme_font_override("font", spaced_font(base if base != null else font_caps, spacing))
	return l


static func wrapped(text: String, size: int = 16, color: Color = TEXT, font: Font = null, width: float = 0.0, line_spacing: float = 4.0) -> Label:
	var l := label(text, size, color, font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if width > 0.0:
		l.custom_minimum_size.x = width
	l.add_theme_constant_override("line_spacing", int(line_spacing))
	return l


static func button(text: String, kind: String = "secondary", font_size: int = 16, min_width: float = 0.0, min_height: float = 46.0) -> Button:
	ensure_fonts()
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", font_button)
	b.add_theme_font_size_override("font_size", font_size)
	b.custom_minimum_size = Vector2(min_width, min_height)
	var pad_h := 22 if min_height >= 36.0 else 14
	var pad_v := 11 if min_height >= 36.0 else 6
	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	var pressed: StyleBoxFlat
	var disabled: StyleBoxFlat
	var text_col := TEXT
	var hover_col := TEXT
	var disabled_col := Color(0.6, 0.66, 0.72, 0.45)
	match kind:
		"primary":
			normal = flat_style(GOLD, 12)
			hover = flat_style(GOLD_BRIGHT, 12)
			pressed = flat_style(GOLD_DEEP, 12)
			disabled = flat_style(Color(0.35, 0.32, 0.26, 0.6), 12)
			text_col = Color("0A1422")
			hover_col = Color("0A1422")
			disabled_col = Color(0.72, 0.7, 0.65, 0.55)
		"ghost":
			normal = flat_style(Color(0, 0, 0, 0), 10)
			hover = flat_style(Color(1, 1, 1, 0.07), 10)
			pressed = flat_style(Color(1, 1, 1, 0.03), 10)
			disabled = flat_style(Color(0, 0, 0, 0), 10)
			text_col = MUTED
			hover_col = TEXT
		"danger":
			normal = flat_style(Color(1.0, 0.38, 0.32, 0.1), 11, Color(1.0, 0.42, 0.36, 0.35), 1)
			hover = flat_style(Color(1.0, 0.38, 0.32, 0.2), 11, Color(1.0, 0.42, 0.36, 0.65), 1)
			pressed = flat_style(Color(1.0, 0.38, 0.32, 0.08), 11, Color(1.0, 0.42, 0.36, 0.45), 1)
			disabled = flat_style(Color(1, 1, 1, 0.03), 11)
			text_col = Color("FF9C90")
			hover_col = Color("FFC1B8")
		"gold-outline":
			normal = flat_style(Color(0.96, 0.77, 0.42, 0.07), 11, Color(0.96, 0.77, 0.42, 0.5), 1)
			hover = flat_style(Color(0.96, 0.77, 0.42, 0.16), 11, Color(1.0, 0.85, 0.55, 0.85), 1)
			pressed = flat_style(Color(0.96, 0.77, 0.42, 0.05), 11, Color(0.96, 0.77, 0.42, 0.5), 1)
			disabled = flat_style(Color(1, 1, 1, 0.025), 11, Color(1, 1, 1, 0.06), 1)
			text_col = GOLD_BRIGHT
			hover_col = Color.WHITE
		_:
			normal = flat_style(Color(1, 1, 1, 0.055), 11, Color(1, 1, 1, 0.11), 1)
			hover = flat_style(Color(1, 1, 1, 0.1), 11, Color(0.96, 0.77, 0.42, 0.45), 1)
			pressed = flat_style(Color(1, 1, 1, 0.035), 11, Color(1, 1, 1, 0.1), 1)
			disabled = flat_style(Color(1, 1, 1, 0.028), 11, Color(1, 1, 1, 0.05), 1)
	for st in [normal, hover, pressed, disabled]:
		st.content_margin_left = pad_h
		st.content_margin_right = pad_h
		st.content_margin_top = pad_v
		st.content_margin_bottom = pad_v
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", flat_style(Color(0, 0, 0, 0), 11))
	b.add_theme_color_override("font_color", text_col)
	b.add_theme_color_override("font_hover_color", hover_col)
	b.add_theme_color_override("font_pressed_color", text_col)
	b.add_theme_color_override("font_hover_pressed_color", hover_col)
	b.add_theme_color_override("font_disabled_color", disabled_col)
	return b


static func icon_texture(icon_name: String) -> Texture2D:
	if not _icon_cache.has(icon_name):
		var p := "res://assets/icons/%s.svg" % icon_name
		_icon_cache[icon_name] = load(p) if ResourceLoader.exists(p) else null
	return _icon_cache[icon_name]


static func icon(icon_name: String, size: float = 20.0, color: Color = TEXT) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = icon_texture(icon_name)
	tr.custom_minimum_size = Vector2(size, size)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.modulate = color
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tr


static func badge(text: String, fg: Color, bg: Color, font_size: int = 12, pad_h: int = 10, pad_v: int = 3) -> PanelContainer:
	var st := flat_style(bg, 20, Color(fg.r, fg.g, fg.b, 0.35), 1)
	st.content_margin_left = pad_h
	st.content_margin_right = pad_h
	st.content_margin_top = pad_v
	st.content_margin_bottom = pad_v
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(label(text, font_size, fg, spaced_font(font_bold, 1), HORIZONTAL_ALIGNMENT_CENTER))
	return p


static func hbox(sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func vbox(sep: int = 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func margin(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_bottom", bottom)
	return m


static func divider(color: Color = Color(1, 1, 1, 0.08), thickness: int = 1) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.custom_minimum_size = Vector2(0, thickness)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func spacer(expand_h: bool = true, expand_v: bool = false, min_size: Vector2 = Vector2.ZERO) -> Control:
	var c := Control.new()
	c.custom_minimum_size = min_size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand_h:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if expand_v:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func linear_gradient(colors: Array, offsets: Array, from: Vector2, to: Vector2, width: int = 256, height: int = 16, radial: bool = false) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colors)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = width
	gt.height = height
	gt.fill = GradientTexture2D.FILL_RADIAL if radial else GradientTexture2D.FILL_LINEAR
	gt.fill_from = from
	gt.fill_to = to
	return gt


static func color_rect(color: Color, min_size: Vector2 = Vector2.ZERO) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = min_size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func _circle_texture(diameter: int, color: Color, ring_color: Color = Color.TRANSPARENT) -> ImageTexture:
	var img := Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	var c := float(diameter - 1) * 0.5
	var rad := c - 1.0
	for y in range(diameter):
		for x in range(diameter):
			var d := Vector2(float(x) - c, float(y) - c).length()
			var a := clampf(rad - d + 0.5, 0.0, 1.0)
			var col := color
			if ring_color.a > 0.0 and d > rad - 3.0:
				col = ring_color
			img.set_pixel(x, y, Color(col.r, col.g, col.b, col.a * a))
	return ImageTexture.create_from_image(img)


static func style_slider(slider: HSlider) -> void:
	slider.custom_minimum_size = Vector2(0, 28)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.focus_mode = Control.FOCUS_NONE
	var track_bg := flat_style(Color(1, 1, 1, 0.11), 4)
	track_bg.content_margin_top = 4
	track_bg.content_margin_bottom = 4
	var fill := flat_style(GOLD, 4)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	var fill_hi := flat_style(GOLD_BRIGHT, 4)
	fill_hi.content_margin_top = 4
	fill_hi.content_margin_bottom = 4
	slider.add_theme_stylebox_override("slider", track_bg)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hi)
	slider.add_theme_icon_override("grabber", _circle_texture(20, GOLD, Color("FFF2D2")))
	slider.add_theme_icon_override("grabber_highlight", _circle_texture(22, GOLD_BRIGHT, Color.WHITE))
	slider.add_theme_icon_override("grabber_disabled", _circle_texture(20, Color(0.4, 0.42, 0.45)))
