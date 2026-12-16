class_name GameHUD
extends CanvasLayer
## Every interface surface in Midnight Fishing: main menu, HUD, journal, tackle shop,
## travel map, settings, pause, toasts and the catch showcase.

signal overlay_state_changed(open: bool)

var game
var _time := 0.0

# Layers
var root: Control
var hud_layer: Control
var menu_layer: Control
var overlay_root: Control
var overlay_panel: PanelContainer
var catch_root: Control
var catch_panel: PanelContainer
var fade_rect: ColorRect
var toast_box: VBoxContainer

# HUD widgets
var info_icon: TextureRect
var info_loc_label: Label
var info_sub_label: Label
var coins_label: Label
var level_num_label: Label
var level_title_label: Label
var level_xp_label: Label
var xp_fill: Panel
var quests_box: VBoxContainer
var quest_header_count: Label
var bait_slots: Array = []
var rod_name_label: Label
var rod_stats_label: Label
var rod_stats_label2: Label
var bait_now_glyph: UIGlyph
var bait_now_label: Label
var bait_now_count: Label
var inventory_btn: Button
var bottom_left_box: VBoxContainer
var shop_tab := "rods"
var inventory_tab := "rods"
var prompt_row: HBoxContainer
var idle_panel: PanelContainer
var idle_main_label: Label
var power_row: Control
var power_bar: Dictionary = {}
var power_label: Label
var wait_panel: PanelContainer
var wait_title: Label
var wait_bait_glyph: UIGlyph
var wait_bait_label: Label
var cast_panel: PanelContainer
var cast_label: Label
var bite_panel: PanelContainer
var bite_title: Label
var fight_panel: PanelContainer
var tension_bar: Dictionary = {}
var stamina_bar: Dictionary = {}
var fight_warn_label: Label
var fight_distance_label: Label
var fight_hint_label: Label
var fight_name_label: Label
var prompt_mode := ""

# Menu widgets
var menu_start_btn: Button
var menu_hint_label: Label

# LAN chat / event feed widgets (bottom-left corner of the HUD)
var chat_panel: PanelContainer
var chat_feed_box: VBoxContainer
var chat_input: LineEdit
var chat_input_row: HBoxContainer
var chat_status_label: Label
var chat_placeholder: Label

# LAN network overlay widgets
var net_name_edit: LineEdit
var net_ip_edit: LineEdit
var net_port_edit: LineEdit
var net_status_label: Label
var net_error_label: Label
var net_host_btn: Button
var net_join_btn: Button
var net_leave_btn: Button

# Overlay state
var current_overlay := ""
var overlay_anim: Tween

# Catch state
var catch_preview: FishPreview
var catch_layer_visible := false

# Journal state
var journal_selected := "perch"
var journal_cards: Dictionary = {}
var journal_detail_box: VBoxContainer
var journal_preview: FishPreview
var journal_preview_holder: Control
var journal_mystery: VBoxContainer

# Erase confirm
var _erase_armed := false
signal _erase_disarm_requested


func setup(p_game) -> void:
	game = p_game
	layer = 5
	_build_ui()
	NetManager.players_changed.connect(_on_net_status_changed)
	NetManager.status_changed.connect(_on_net_status_changed)
	NetManager.session_ended.connect(_on_net_session_ended_ui)
	NetManager.feed_added.connect(_on_net_feed_added)
	set_process(true)


func _build_ui() -> void:
	root = Control.new()
	root.name = "UIRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIKit.build_theme()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_hud()
	_build_menu()
	_build_overlay_framework()
	_build_catch_framework()
	_build_fade_and_toasts()


func rebuild_for_language() -> void:
	# Rebuild every widget so translated labels and language-specific fonts take effect.
	var menu_vis: bool = menu_layer != null and menu_layer.visible
	var hud_vis: bool = hud_layer != null and hud_layer.visible
	var overlay: String = current_overlay
	var had_catch: bool = catch_layer_visible
	if overlay_anim != null and overlay_anim.is_valid():
		overlay_anim.kill()
	overlay_anim = null
	if root != null and is_instance_valid(root):
		remove_child(root)
		root.queue_free()
	bait_slots.clear()
	journal_cards.clear()
	catch_preview = null
	journal_preview = null
	journal_preview_holder = null
	journal_mystery = null
	journal_detail_box = null
	fs_btn = null
	erase_btn = null
	_erase_armed = false
	inventory_btn = null
	bottom_left_box = null
	chat_panel = null
	chat_feed_box = null
	chat_input = null
	chat_input_row = null
	chat_status_label = null
	chat_placeholder = null
	net_name_edit = null
	net_ip_edit = null
	net_port_edit = null
	net_status_label = null
	net_error_label = null
	net_host_btn = null
	net_join_btn = null
	net_leave_btn = null
	current_overlay = ""
	catch_layer_visible = false
	_build_ui()
	overlay_root.visible = false
	catch_root.visible = false
	if menu_vis:
		show_menu(SaveManager.has_save())
	else:
		menu_layer.visible = false
		hud_layer.visible = hud_vis
	refresh_all(game.save)
	if overlay != "":
		open_overlay(overlay)
	if had_catch and game != null and not game.pending_catch_info.is_empty():
		show_catch(game.pending_catch_info, game.pending_catch_meta)
	if prompt_mode != "" and hud_vis:
		set_prompt(prompt_mode)


func _on_language_pressed(code: String) -> void:
	_click()
	if game != null:
		game.set_language(code)


# =============================================================================
# Small helpers
# =============================================================================

func _click() -> void:
	if game != null and game.audio != null:
		game.audio.play("ui", -3.0, 1.0, 0.04)


func _full_rect(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _top_left(c: Control, x: float, y: float, width: float = 0.0) -> void:
	c.anchor_left = 0.0
	c.anchor_right = 0.0
	c.anchor_top = 0.0
	c.anchor_bottom = 0.0
	c.offset_left = x
	c.offset_right = x + width
	c.offset_top = y
	c.offset_bottom = y


func _top_right(c: Control, right_margin: float, y: float, width: float, height: float = 0.0) -> void:
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.anchor_top = 0.0
	c.anchor_bottom = 0.0
	c.offset_left = -right_margin - width
	c.offset_right = -right_margin
	c.offset_top = y
	c.offset_bottom = y + height


func _clear_container(c: Node) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


func _make_bar(height: float, color: Color) -> Dictionary:
	var track := Panel.new()
	track.custom_minimum_size = Vector2(80, height)
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.add_theme_stylebox_override("panel", UIKit.flat_style(Color(1, 1, 1, 0.11), int(height * 0.5)))
	track.clip_contents = true
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := Panel.new()
	fill.add_theme_stylebox_override("panel", UIKit.flat_style(Color.WHITE, int(height * 0.5)))
	fill.modulate = color
	fill.anchor_left = 0.0
	fill.anchor_top = 0.0
	fill.anchor_bottom = 1.0
	fill.anchor_right = 0.0
	fill.offset_left = 0.0
	fill.offset_top = 0.0
	fill.offset_right = 0.0
	fill.offset_bottom = 0.0
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(fill)
	return {"track": track, "fill": fill}


func _set_bar(bar: Dictionary, value: float) -> void:
	if bar.is_empty():
		return
	var fill: Panel = bar["fill"]
	fill.anchor_right = clampf(value, 0.0, 1.0)


func _set_bar_color(bar: Dictionary, color: Color) -> void:
	if bar.is_empty():
		return
	(bar["fill"] as Panel).modulate = color


func _coin_pill() -> PanelContainer:
	var st := UIKit.panel_style(Color(0.09, 0.075, 0.04, 0.82), Color(0.96, 0.77, 0.42, 0.28), 1, 16)
	st.content_margin_left = 14
	st.content_margin_right = 16
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UIKit.hbox(8)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(UIKit.icon("coin", 22, UIKit.GOLD))
	var lbl := UIKit.label(str(int(game.save["coins"])), 21, UIKit.GOLD_BRIGHT, UIKit.font_bold)
	h.add_child(lbl)
	h.add_child(UIKit.label(Loc.t("COINS"), 11, UIKit.GOLD, UIKit.spaced_font(UIKit.font_bold, 1)))
	p.add_child(h)
	return p


func _slider_row(title: String, value: float, key: String) -> HBoxContainer:
	var row := UIKit.hbox(16)
	var lbl := UIKit.label(title, 15, UIKit.TEXT, UIKit.font_bold)
	lbl.custom_minimum_size.x = 170
	row.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.value = round(value * 100.0)
	UIKit.style_slider(slider)
	row.add_child(slider)
	var val_lbl := UIKit.label("%d%%" % int(round(value * 100.0)), 15, UIKit.GOLD_BRIGHT, UIKit.font_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	val_lbl.custom_minimum_size.x = 54
	row.add_child(val_lbl)
	slider.value_changed.connect(_on_slider_changed.bind(key, val_lbl))
	return row


func _on_slider_changed(value: float, key: String, val_lbl: Label) -> void:
	val_lbl.text = "%d%%" % int(round(value))
	if game != null:
		game.set_setting(key, value / 100.0)


# =============================================================================
# In-game HUD
# =============================================================================

func _build_hud() -> void:
	hud_layer = Control.new()
	hud_layer.name = "HUD"
	hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.visible = false
	root.add_child(hud_layer)
	_full_rect(hud_layer)

	# --- Top-left: location & time --------------------------------------
	var info_panel := PanelContainer.new()
	var info_st := UIKit.panel_style(Color(0.03, 0.055, 0.1, 0.66), Color(1, 1, 1, 0.075), 1, 14)
	info_st.content_margin_left = 13
	info_st.content_margin_right = 16
	info_st.content_margin_top = 7
	info_st.content_margin_bottom = 7
	info_panel.add_theme_stylebox_override("panel", info_st)
	info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(info_panel)
	_top_left(info_panel, 24, 18)
	var info_h := UIKit.hbox(10)
	info_icon = UIKit.icon("moon", 22, UIKit.GOLD)
	info_h.add_child(info_icon)
	var info_v := UIKit.vbox(0)
	info_loc_label = UIKit.label(Loc.t("Pinewood Dock"), 19, UIKit.TEXT, UIKit.font_heading)
	info_sub_label = UIKit.label(Loc.t("21:36  ·  Clear Night  ·  12°C"), 11.5, UIKit.MUTED)
	info_v.add_child(info_loc_label)
	info_v.add_child(info_sub_label)
	info_h.add_child(info_v)
	info_panel.add_child(info_h)

	# --- Top-right: angler level and coins (compact) ----------------------
	var top_right := UIKit.hbox(8)
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(top_right)
	_top_right(top_right, 24, 18, 520, 50)

	var lvl_st := UIKit.panel_style(Color(0.03, 0.055, 0.1, 0.66), Color(1, 1, 1, 0.075), 1, 14)
	lvl_st.content_margin_left = 8
	lvl_st.content_margin_right = 14
	lvl_st.content_margin_top = 5
	lvl_st.content_margin_bottom = 5
	var lvl_panel := PanelContainer.new()
	lvl_panel.add_theme_stylebox_override("panel", lvl_st)
	lvl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lvl_h := UIKit.hbox(9)
	var badge_st := UIKit.flat_style(Color(0.96, 0.77, 0.42, 0.13), 18, Color(0.96, 0.77, 0.42, 0.55), 1)
	badge_st.content_margin_left = 0
	badge_st.content_margin_right = 0
	badge_st.content_margin_top = 0
	badge_st.content_margin_bottom = 0
	var lvl_badge := PanelContainer.new()
	lvl_badge.add_theme_stylebox_override("panel", badge_st)
	lvl_badge.custom_minimum_size = Vector2(34, 34)
	lvl_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_num_label = UIKit.label("1", 19, UIKit.GOLD_BRIGHT, UIKit.font_heading, HORIZONTAL_ALIGNMENT_CENTER)
	level_num_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lvl_badge.add_child(level_num_label)
	lvl_h.add_child(lvl_badge)
	var lvl_v := UIKit.vbox(1)
	level_title_label = UIKit.spaced(Loc.t("NIGHT WANDERER"), 10.5, UIKit.GOLD, 1.6)
	lvl_v.add_child(level_title_label)
	var xp_row := UIKit.hbox(6)
	xp_row.add_child(UIKit.label(Loc.t("XP"), 10, UIKit.DIM, UIKit.font_bold))
	var xp_bar_d := _make_bar(5.0, UIKit.CYAN)
	var xp_bar: Panel = xp_bar_d["track"]
	xp_bar.custom_minimum_size.x = 110
	xp_fill = xp_bar_d["fill"]
	xp_row.add_child(xp_bar)
	level_xp_label = UIKit.label("0 / 150", 10.5, UIKit.MUTED, UIKit.font_bold)
	xp_row.add_child(level_xp_label)
	lvl_v.add_child(xp_row)
	lvl_h.add_child(lvl_v)
	lvl_panel.add_child(lvl_h)
	top_right.add_child(lvl_panel)

	var coins_panel := PanelContainer.new()
	var coins_st := UIKit.panel_style(Color(0.09, 0.075, 0.04, 0.72), Color(0.96, 0.77, 0.42, 0.28), 1, 14)
	coins_st.content_margin_left = 11
	coins_st.content_margin_right = 14
	coins_st.content_margin_top = 6
	coins_st.content_margin_bottom = 6
	coins_panel.add_theme_stylebox_override("panel", coins_st)
	coins_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var coins_h := UIKit.hbox(7)
	coins_h.add_child(UIKit.icon("coin", 20, UIKit.GOLD))
	coins_label = UIKit.label("45", 20, UIKit.GOLD_BRIGHT, UIKit.font_bold)
	coins_h.add_child(coins_label)
	var coins_cap := UIKit.label(Loc.t("COINS"), 10, UIKit.GOLD, UIKit.spaced_font(UIKit.font_bold, 1))
	coins_cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coins_h.add_child(coins_cap)
	coins_panel.add_child(coins_h)
	top_right.add_child(coins_panel)

	# --- Night orders tracker (slim: header + current order only) ---------
	var quest_holder := UIKit.vbox(0)
	quest_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(quest_holder)
	_top_left(quest_holder, 24, 88, 286)
	var q_panel := PanelContainer.new()
	var q_st := UIKit.panel_style(Color(0.03, 0.055, 0.1, 0.56), Color(1, 1, 1, 0.065), 1, 14)
	q_st.content_margin_left = 12
	q_st.content_margin_right = 12
	q_st.content_margin_top = 8
	q_st.content_margin_bottom = 9
	q_panel.add_theme_stylebox_override("panel", q_st)
	q_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest_holder.add_child(q_panel)
	var q_v := UIKit.vbox(5)
	var q_head := UIKit.hbox(6)
	q_head.add_child(UIKit.icon("book", 14, UIKit.GOLD))
	q_head.add_child(UIKit.spaced(Loc.t("NIGHT ORDERS"), 10.5, UIKit.GOLD, 1.8))
	q_head.add_child(UIKit.spacer(true, false))
	quest_header_count = UIKit.label("0 / 3", 10.5, UIKit.MUTED, UIKit.font_bold)
	q_head.add_child(quest_header_count)
	q_v.add_child(q_head)
	quests_box = UIKit.vbox(5)
	q_v.add_child(quests_box)
	q_panel.add_child(q_v)

	# --- Tackle / current bait panel (compact) ----------------------------
	var bait_panel := PanelContainer.new()
	var b_st := UIKit.panel_style(Color(0.03, 0.055, 0.1, 0.58), Color(1, 1, 1, 0.065), 1, 14)
	b_st.content_margin_left = 11
	b_st.content_margin_right = 11
	b_st.content_margin_top = 9
	b_st.content_margin_bottom = 9
	bait_panel.add_theme_stylebox_override("panel", b_st)
	bait_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(bait_panel)
	_top_right(bait_panel, 24, 88, 246)
	var b_v := UIKit.vbox(5)
	var rod_h := UIKit.hbox(6)
	rod_h.add_child(UIKit.spaced(Loc.t("ROD"), 10.5, UIKit.MUTED, 1.6))
	rod_h.add_child(UIKit.spacer(true, false))
	rod_name_label = UIKit.label(Loc.t("Old Willow Rod"), 13.5, UIKit.GOLD_BRIGHT, UIKit.font_heading, HORIZONTAL_ALIGNMENT_RIGHT)
	rod_name_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	rod_h.add_child(rod_name_label)
	b_v.add_child(rod_h)
	rod_stats_label = UIKit.label(Loc.t("PWR %.2f  ·  REEL %.2f  ·  CAST %.2f") % [1.0, 1.0, 1.0], 10.5, UIKit.DIM, UIKit.font_bold)
	b_v.add_child(rod_stats_label)
	rod_stats_label2 = UIKit.label(Loc.t("LINE %.2f  ·  LUCK %.2f") % [1.0, 1.0], 10.5, UIKit.DIM, UIKit.font_bold)
	b_v.add_child(rod_stats_label2)
	b_v.add_child(UIKit.divider(Color(1, 1, 1, 0.065)))
	var bait_head := UIKit.hbox(6)
	bait_head.add_child(UIKit.spaced(Loc.t("BAIT"), 10.5, UIKit.GOLD, 1.6))
	bait_head.add_child(UIKit.spacer(true, false))
	bait_head.add_child(UIKit.label(Loc.t("[Q] cycle"), 10.5, UIKit.DIM))
	b_v.add_child(bait_head)
	# Currently selected bait, always visible with its remaining stock.
	var now_row := UIKit.hbox(6)
	bait_now_glyph = UIGlyph.new("worm", UIKit.GOLD_BRIGHT, 18.0)
	now_row.add_child(bait_now_glyph)
	bait_now_label = UIKit.label(Loc.t("Nightcrawlers"), 12.5, UIKit.GOLD_BRIGHT, UIKit.font_bold)
	bait_now_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bait_now_label.clip_text = true
	now_row.add_child(bait_now_label)
	bait_now_count = UIKit.label("∞", 12.5, UIKit.GOLD_BRIGHT, UIKit.font_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	now_row.add_child(bait_now_count)
	b_v.add_child(now_row)
	inventory_btn = UIKit.button(Loc.t("Inventory [I]"), "primary", 12.5, 0, 34)
	inventory_btn.name = "InventoryButton"
	inventory_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_btn.add_theme_font_override("font", UIKit.font_bold)
	inventory_btn.pressed.connect(_on_inventory_pressed)
	b_v.add_child(inventory_btn)
	bait_panel.add_child(b_v)

	# --- Bottom-center action console ------------------------------------------
	var prompt_wrap := VBoxContainer.new()
	prompt_wrap.alignment = BoxContainer.ALIGNMENT_END
	prompt_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_wrap.anchor_left = 0.0
	prompt_wrap.anchor_right = 1.0
	prompt_wrap.anchor_top = 1.0
	prompt_wrap.anchor_bottom = 1.0
	prompt_wrap.offset_left = 0.0
	prompt_wrap.offset_right = 0.0
	prompt_wrap.offset_top = -170.0
	prompt_wrap.offset_bottom = -18.0
	hud_layer.add_child(prompt_wrap)
	prompt_row = UIKit.hbox(0)
	prompt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	prompt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_wrap.add_child(prompt_row)

	# Idle / charging panel
	idle_panel = PanelContainer.new()
	var idle_st := UIKit.panel_style(Color(0.03, 0.055, 0.1, 0.68), Color(1, 1, 1, 0.085), 1, 16)
	idle_st.content_margin_left = 18
	idle_st.content_margin_right = 18
	idle_st.content_margin_top = 8
	idle_st.content_margin_bottom = 8
	idle_panel.add_theme_stylebox_override("panel", idle_st)
	idle_panel.custom_minimum_size.x = 380
	idle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var idle_v := UIKit.vbox(7)
	var idle_h := UIKit.hbox(9)
	idle_h.alignment = BoxContainer.ALIGNMENT_CENTER
	var mouse_icon := UIKit.icon("mouse", 18, UIKit.GOLD)
	idle_h.add_child(mouse_icon)
	idle_main_label = UIKit.label(Loc.t("HOLD LMB TO CAST"), 15.5, UIKit.TEXT, UIKit.spaced_font(UIKit.font_bold, 1.2))
	idle_h.add_child(idle_main_label)
	var sep_dot := UIKit.label("·", 16, UIKit.DIM, UIKit.font_bold)
	idle_h.add_child(sep_dot)
	idle_h.add_child(UIKit.label(Loc.t("AIM WITH MOUSE  ·  WASD TO WALK"), 11, UIKit.MUTED, UIKit.spaced_font(UIKit.font_bold, 0.6)))
	idle_v.add_child(idle_h)
	power_row = UIKit.hbox(10)
	power_row.alignment = BoxContainer.ALIGNMENT_CENTER
	power_row.visible = false
	power_row.add_child(UIKit.label(Loc.t("CAST POWER"), 10.5, UIKit.MUTED, UIKit.spaced_font(UIKit.font_bold, 1.2)))
	power_bar = _make_bar(8.0, UIKit.CYAN)
	(power_bar["track"] as Panel).custom_minimum_size.x = 250
	power_row.add_child(power_bar["track"])
	power_label = UIKit.label("0%", 14, UIKit.GOLD_BRIGHT, UIKit.font_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	power_label.custom_minimum_size.x = 48
	power_row.add_child(power_label)
	idle_v.add_child(power_row)
	idle_panel.add_child(idle_v)
	prompt_row.add_child(idle_panel)

	# Waiting panel
	wait_panel = PanelContainer.new()
	var wait_st := UIKit.panel_style(Color(0.03, 0.055, 0.1, 0.62), Color(1, 1, 1, 0.075), 1, 16)
	wait_st.content_margin_left = 16
	wait_st.content_margin_right = 20
	wait_st.content_margin_top = 8
	wait_st.content_margin_bottom = 8
	wait_panel.add_theme_stylebox_override("panel", wait_st)
	wait_panel.custom_minimum_size.x = 340
	wait_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wait_h := UIKit.hbox(10)
	wait_bait_glyph = UIGlyph.new("worm", UIKit.GOLD, 26.0)
	wait_h.add_child(wait_bait_glyph)
	var wait_v := UIKit.vbox(0)
	wait_title = UIKit.label(Loc.t("Waiting for a bite"), 17.5, UIKit.TEXT, UIKit.font_heading)
	wait_bait_label = UIKit.label(Loc.t("%s on the hook  ·  watch the glowing float") % Loc.t("Nightcrawler"), 11.5, UIKit.MUTED)
	wait_v.add_child(wait_title)
	wait_v.add_child(wait_bait_label)
	wait_h.add_child(wait_v)
	wait_panel.add_child(wait_h)
	prompt_row.add_child(wait_panel)

	# Casting / landing panel
	cast_panel = PanelContainer.new()
	var cast_st := UIKit.panel_style(Color(0.03, 0.055, 0.1, 0.62), Color(1, 1, 1, 0.075), 1, 16)
	cast_st.content_margin_left = 20
	cast_st.content_margin_right = 20
	cast_st.content_margin_top = 8
	cast_st.content_margin_bottom = 8
	cast_panel.add_theme_stylebox_override("panel", cast_st)
	cast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cast_label = UIKit.label(Loc.t("CASTING…"), 16, UIKit.TEXT, UIKit.spaced_font(UIKit.font_bold, 1.2))
	cast_panel.add_child(cast_label)
	prompt_row.add_child(cast_panel)

	# Bite panel
	bite_panel = PanelContainer.new()
	var bite_st := UIKit.panel_style(Color(0.15, 0.1, 0.025, 0.86), Color(0.98, 0.8, 0.42, 0.9), 2, 18)
	bite_st.shadow_color = Color(0.96, 0.72, 0.3, 0.22)
	bite_st.shadow_size = 16
	bite_st.content_margin_left = 22
	bite_st.content_margin_right = 26
	bite_st.content_margin_top = 9
	bite_st.content_margin_bottom = 9
	bite_panel.add_theme_stylebox_override("panel", bite_st)
	bite_panel.custom_minimum_size.x = 380
	bite_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bite_h := UIKit.hbox(12)
	bite_h.add_child(UIKit.icon("fish", 28, UIKit.GOLD_BRIGHT))
	var bite_v := UIKit.vbox(0)
	bite_title = UIKit.label(Loc.t("STRIKE!"), 34, UIKit.GOLD_BRIGHT, UIKit.font_heading)
	bite_title.add_theme_constant_override("outline_size", 0)
	bite_v.add_child(bite_title)
	bite_v.add_child(UIKit.label(Loc.t("Click LMB now — set the hook!"), 12.5, UIKit.TEXT))
	bite_h.add_child(bite_v)
	bite_panel.add_child(bite_h)
	prompt_row.add_child(bite_panel)

	# Fight panel
	fight_panel = PanelContainer.new()
	var fight_st := UIKit.panel_style(Color(0.03, 0.055, 0.1, 0.7), Color(1, 1, 1, 0.085), 1, 16)
	fight_st.content_margin_left = 18
	fight_st.content_margin_right = 18
	fight_st.content_margin_top = 9
	fight_st.content_margin_bottom = 9
	fight_panel.add_theme_stylebox_override("panel", fight_st)
	fight_panel.custom_minimum_size.x = 520
	fight_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f_v := UIKit.vbox(5)
	var f_top := UIKit.hbox(8)
	f_top.add_child(UIKit.icon("anchor", 14, UIKit.GOLD))
	f_top.add_child(UIKit.spaced(Loc.t("HOOKED FISH"), 11, UIKit.GOLD, 1.8))
	f_top.add_child(UIKit.spacer(true, false))
	fight_warn_label = UIKit.label(Loc.t("STEADY"), 12.5, UIKit.CYAN, UIKit.spaced_font(UIKit.font_bold, 1.0), HORIZONTAL_ALIGNMENT_RIGHT)
	f_top.add_child(fight_warn_label)
	f_v.add_child(f_top)
	var tens_row := UIKit.hbox(10)
	var tens_lbl := UIKit.label(Loc.t("LINE TENSION"), 10.5, UIKit.MUTED, UIKit.spaced_font(UIKit.font_bold, 1.0))
	tens_lbl.custom_minimum_size.x = 104
	tens_row.add_child(tens_lbl)
	tension_bar = _make_bar(12.0, UIKit.CYAN)
	tens_row.add_child(tension_bar["track"])
	f_v.add_child(tens_row)
	var stam_row := UIKit.hbox(10)
	var stam_lbl := UIKit.label(Loc.t("FISH STAMINA"), 10.5, UIKit.MUTED, UIKit.spaced_font(UIKit.font_bold, 1.0))
	stam_lbl.custom_minimum_size.x = 104
	stam_row.add_child(stam_lbl)
	stamina_bar = _make_bar(7.0, UIKit.GREEN)
	stam_row.add_child(stamina_bar["track"])
	fight_distance_label = UIKit.label("12.0 m", 13, UIKit.GOLD_BRIGHT, UIKit.font_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	fight_distance_label.custom_minimum_size.x = 52
	stam_row.add_child(fight_distance_label)
	f_v.add_child(stam_row)
	fight_hint_label = UIKit.label(Loc.t("Hold LMB to reel  ·  release when the fish surges"), 11.5, UIKit.MUTED)
	fight_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	f_v.add_child(fight_hint_label)
	fight_panel.add_child(f_v)
	prompt_row.add_child(fight_panel)

	# Bottom-left stack: LAN chat panel sits directly above the controls legend.
	# Using one VBox guarantees the two blocks can never overlap at any resolution.
	bottom_left_box = UIKit.vbox(8)
	bottom_left_box.name = "BottomLeftStack"
	bottom_left_box.alignment = BoxContainer.ALIGNMENT_END
	bottom_left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(bottom_left_box)
	bottom_left_box.anchor_left = 0.0
	bottom_left_box.anchor_right = 0.0
	bottom_left_box.anchor_top = 1.0
	bottom_left_box.anchor_bottom = 1.0
	bottom_left_box.offset_left = 24.0
	bottom_left_box.offset_right = 392.0
	bottom_left_box.offset_top = -330.0
	bottom_left_box.offset_bottom = -14.0
	_build_chat_panel()
	var legend := UIKit.vbox(0)
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_left_box.add_child(legend)
	for line in [
		Loc.t("[WASD] Walk · [SHIFT] Run · [Q] Bait · [R] Rod · [I] Inventory"),
		Loc.t("[TAB] Journal · [B] Shop · [M] Travel · [ESC] Pause"),
	]:
		legend.add_child(UIKit.label(line, 10.5, Color(0.72, 0.79, 0.86, 0.52)))


func refresh_all(save: Dictionary) -> void:
	set_quickbar(save)
	set_quests(GameData.get_active_quests(save), save)
	refresh_player_info(save)


func refresh_player_info(save: Dictionary) -> void:
	var loc: Dictionary = GameData.LOCATIONS[save["location"]]
	var wkey: String = loc["weather_key"]
	info_loc_label.text = Loc.t(loc["name"])
	info_icon.texture = UIKit.icon_texture("weather_" + wkey)
	info_sub_label.text = "%s  ·  %s  ·  %s" % [game.get_time_string() if game else "00:00", Loc.t(loc["weather"]), loc["temp"]]
	var li: Dictionary = GameData.level_info(int(save["xp"]))
	level_num_label.text = str(li["level"])
	level_title_label.text = Loc.t(li["title"]).to_upper()
	level_xp_label.text = "%d / %d" % [int(li["cur"]), int(li["need"])]
	xp_fill.anchor_right = clampf(float(li["cur"]) / maxf(1.0, float(li["need"])), 0.0, 1.0)
	coins_label.text = str(int(save["coins"]))


func set_prompt(mode: String, data: Dictionary = {}) -> void:
	prompt_mode = mode
	idle_panel.visible = mode == "idle" or mode == "charging"
	wait_panel.visible = mode == "waiting"
	cast_panel.visible = mode == "casting" or mode == "landing"
	bite_panel.visible = mode == "bite"
	fight_panel.visible = mode == "fighting"
	match mode:
		"idle":
			idle_main_label.text = Loc.t("HOLD LMB TO CAST")
			idle_main_label.add_theme_color_override("font_color", UIKit.TEXT)
			power_row.visible = false
		"charging":
			idle_main_label.text = Loc.t("RELEASE TO CAST")
			idle_main_label.add_theme_color_override("font_color", UIKit.GOLD_BRIGHT)
			power_row.visible = true
			update_charge(float(data.get("power", 0.0)))
		"waiting":
			var bid: String = str(game.current_bait) if game != null else "worm"
			var bd: Dictionary = GameData.BAITS.get(bid, GameData.BAITS["worm"])
			wait_bait_glyph.set_glyph(bd["glyph"], bd["color"])
			wait_bait_label.text = Loc.t("%s on the hook  ·  watch the glowing float") % Loc.t(bd["name"])
		"casting":
			cast_label.text = Loc.t("CASTING…")
		"landing":
			cast_label.text = Loc.t("LANDING THE CATCH…")
		"bite":
			bite_panel.scale = Vector2.ONE
		"fighting":
			pass


func update_charge(power: float) -> void:
	_set_bar(power_bar, power)
	_set_bar_color(power_bar, UIKit.CYAN.lerp(UIKit.GOLD, clampf(power, 0.0, 1.0)))
	power_label.text = "%d%%" % int(round(clampf(power, 0.0, 1.0) * 100.0))


func update_fight(d: Dictionary) -> void:
	var tension: float = float(d.get("tension", 0.0))
	var stamina: float = float(d.get("stamina", 1.0))
	var surge: bool = bool(d.get("surge", false))
	var exhausted: bool = bool(d.get("exhausted", false))
	_set_bar(tension_bar, tension)
	if tension > 0.86:
		_set_bar_color(tension_bar, UIKit.RED)
	elif tension < 0.12:
		_set_bar_color(tension_bar, UIKit.WARN)
	else:
		_set_bar_color(tension_bar, UIKit.CYAN.lerp(UIKit.GREEN, 0.25 * (1.0 - tension)))
	_set_bar(stamina_bar, stamina)
	_set_bar_color(stamina_bar, UIKit.GREEN.lerp(UIKit.WARN, clampf(1.0 - stamina, 0.0, 1.0)))
	fight_distance_label.text = "%.1f m" % float(d.get("distance", 0.0))
	var warn := Loc.t("STEADY")
	var wcol := UIKit.CYAN
	var hint := Loc.t("Hold LMB to reel  ·  release when the fish surges")
	if bool(d.get("snap_warning", false)):
		warn = Loc.t("LINE ABOUT TO SNAP!")
		wcol = UIKit.RED
	elif tension > 0.9:
		warn = Loc.t("TOO TIGHT — EASE OFF!")
		wcol = UIKit.RED
	elif bool(d.get("slack_warning", false)):
		warn = Loc.t("SLACK LINE — REEL!")
		wcol = UIKit.WARN
		hint = Loc.t("Hold LMB to take up the slack")
	elif surge:
		warn = Loc.t("FISH SURGING — RELEASE!")
		wcol = UIKit.WARN
		hint = Loc.t("Let go of LMB and let the drag tire it out")
	elif exhausted:
		warn = Loc.t("EXHAUSTED — REEL IT IN!")
		wcol = UIKit.GREEN
		hint = Loc.t("The fish is spent. Hold LMB and bring it home!")
	fight_warn_label.text = warn
	fight_warn_label.add_theme_color_override("font_color", wcol)
	fight_hint_label.text = hint


func set_quickbar(save: Dictionary) -> void:
	var selected: String = str(save["bait"])
	for slot in bait_slots:
		var bid: String = slot["bait"]
		var bd: Dictionary = GameData.BAITS[bid]
		var infinite: bool = bool(bd["infinite"])
		var stock: int = 999 if infinite else int(save["baits"].get(bid, 0))
		var empty := (not infinite) and stock <= 0
		var count_lbl: Label = slot["count"]
		count_lbl.text = "∞" if infinite else str(stock)
		count_lbl.add_theme_color_override("font_color", UIKit.RED if empty else (UIKit.GOLD_BRIGHT if bid == selected else UIKit.MUTED))
		var is_sel := bid == selected
		var bg := Color(0.96, 0.77, 0.42, 0.14) if is_sel else Color(1, 1, 1, 0.035)
		var border := UIKit.GOLD if is_sel else Color(1, 1, 1, 0.065)
		var st := UIKit.flat_style(bg, 10, border, 2 if is_sel else 1)
		st.content_margin_left = 0
		st.content_margin_right = 0
		st.content_margin_top = 0
		st.content_margin_bottom = 0
		var panel: PanelContainer = slot["panel"]
		panel.add_theme_stylebox_override("panel", st)
		panel.modulate = Color(1, 1, 1, 0.42) if empty else Color.WHITE
		var glyph: UIGlyph = slot["glyph"]
		glyph.tint = bd["color"] if not empty else UIKit.DIM
		glyph.queue_redraw()
		var nm: Label = slot["name"]
		nm.add_theme_color_override("font_color", UIKit.GOLD_BRIGHT if is_sel else UIKit.MUTED)
	var rod_id: String = str(save["rod"])
	var rod: Dictionary = GameData.RODS[rod_id]
	rod_name_label.text = Loc.t(rod["name"])
	rod_stats_label.text = Loc.t("PWR %.2f  ·  REEL %.2f  ·  CAST %.2f") % [float(rod["power"]), float(rod["reel"]), float(rod["cast"])]
	if rod_stats_label2 != null:
		rod_stats_label2.text = Loc.t("LINE %.2f  ·  LUCK %.2f") % [float(rod.get("line", 1.0)), float(rod.get("luck", 1.0))]
	if bait_now_label != null and bait_now_count != null:
		var sel_bd: Dictionary = GameData.BAITS.get(selected, {})
		if not sel_bd.is_empty():
			var sel_inf: bool = bool(sel_bd["infinite"])
			bait_now_label.text = Loc.t(sel_bd["short"])
			bait_now_count.text = "∞" if sel_inf else "x%d" % int(save["baits"].get(selected, 0))
			bait_now_count.add_theme_color_override("font_color", UIKit.GOLD_BRIGHT if (sel_inf or int(save["baits"].get(selected, 0)) > 0) else UIKit.RED)
			if bait_now_glyph != null:
				bait_now_glyph.tint = sel_bd["color"]
				bait_now_glyph.queue_redraw()


func set_quests(active: Array, save: Dictionary) -> void:
	_clear_container(quests_box)
	var done_count := int(save["quests_done"].size())
	quest_header_count.text = Loc.t("%d done") % done_count
	if active.is_empty():
		quests_box.add_child(UIKit.wrapped(Loc.t("Every night order is complete. The lake salutes you, angler."), 11.5, UIKit.MUTED))
		return
	# Only the current night order is shown, as one slim row, so the lake stays open.
	var q: Dictionary = active[0]
	var qid: String = q["id"]
	var goal: int = int(q["goal"])
	var prog: int = clampi(int(save["quests"].get(qid, 0)), 0, goal)
	var row := UIKit.vbox(3)
	var h := UIKit.hbox(6)
	var title := UIKit.label(Loc.t(q["title"]), 12.5, UIKit.TEXT, UIKit.font_bold)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	h.add_child(title)
	var pl := UIKit.label("%d / %d" % [prog, goal], 11.5, UIKit.GOLD_BRIGHT, UIKit.font_bold)
	h.add_child(pl)
	row.add_child(h)
	var bar := _make_bar(4.0, UIKit.GOLD)
	_set_bar(bar, float(prog) / float(maxi(goal, 1)))
	row.add_child(bar["track"])
	quests_box.add_child(row)


func _process(delta: float) -> void:
	_time += delta
	if prompt_mode == "waiting" and wait_title != null:
		var dots := int(_time * 2.2) % 4
		wait_title.text = Loc.t("Waiting for a bite") + ".".repeat(dots)
	elif prompt_mode == "bite" and bite_panel != null and bite_panel.visible:
		var s := 1.0 + 0.022 * sin(_time * 17.0)
		bite_panel.scale = Vector2(s, s)
		bite_panel.pivot_offset = bite_panel.size * 0.5


# =============================================================================
# Menu
# =============================================================================

func _build_menu() -> void:
	menu_layer = Control.new()
	menu_layer.name = "MainMenu"
	menu_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(menu_layer)
	_full_rect(menu_layer)

	var grad := TextureRect.new()
	grad.texture = UIKit.linear_gradient(
		[Color(0.008, 0.018, 0.04, 0.96), Color(0.008, 0.018, 0.04, 0.86), Color(0.008, 0.018, 0.04, 0.35), Color(0.008, 0.018, 0.04, 0.0)],
		[0.0, 0.3, 0.56, 0.82], Vector2(0, 0.5), Vector2(1, 0.5), 256, 8)
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(grad)
	_full_rect(grad)

	var top_v := TextureRect.new()
	top_v.texture = UIKit.linear_gradient([Color(0.0, 0.01, 0.03, 0.65), Color(0.0, 0.01, 0.03, 0.0)], [0.0, 1.0], Vector2(0, 0), Vector2(0, 1), 8, 128)
	top_v.stretch_mode = TextureRect.STRETCH_SCALE
	top_v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	top_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(top_v)
	top_v.anchor_left = 0.0
	top_v.anchor_right = 1.0
	top_v.anchor_top = 0.0
	top_v.anchor_bottom = 0.0
	top_v.offset_left = 0.0
	top_v.offset_right = 0.0
	top_v.offset_top = 0.0
	top_v.offset_bottom = 190.0

	var bot_v := TextureRect.new()
	bot_v.texture = UIKit.linear_gradient([Color(0.0, 0.01, 0.03, 0.0), Color(0.0, 0.01, 0.03, 0.86)], [0.0, 1.0], Vector2(0, 0), Vector2(0, 1), 8, 128)
	bot_v.stretch_mode = TextureRect.STRETCH_SCALE
	bot_v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bot_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(bot_v)
	bot_v.anchor_left = 0.0
	bot_v.anchor_right = 1.0
	bot_v.anchor_top = 1.0
	bot_v.anchor_bottom = 1.0
	bot_v.offset_left = 0.0
	bot_v.offset_right = 0.0
	bot_v.offset_top = -200.0
	bot_v.offset_bottom = 0.0

	# Left column
	var col := UIKit.vbox(0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(col)
	_top_left(col, 92, 78, 620)

	var eyebrow := UIKit.hbox(10)
	eyebrow.add_child(UIKit.icon("moon", 17, UIKit.GOLD))
	eyebrow.add_child(UIKit.spaced(Loc.t("LAKE NOCTURNE  ·  NIGHT FISHING"), 13, UIKit.GOLD, 3))
	col.add_child(eyebrow)
	col.add_child(UIKit.spacer(false, false, Vector2(0, 16)))

	var title := UIKit.label(Loc.t("MIDNIGHT"), 88, Color("F6EFE3"), UIKit.font_title)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 5)
	title.add_theme_constant_override("shadow_outline_size", 2)
	col.add_child(title)
	var sub_row := UIKit.hbox(14)
	var line_l := UIKit.color_rect(UIKit.GOLD, Vector2(52, 2))
	line_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub_row.add_child(line_l)
	var subtitle := UIKit.label(Loc.t("FISHING"), 42, UIKit.GOLD, UIKit.spaced_font(UIKit.font_title, 10))
	sub_row.add_child(subtitle)
	var line_r := UIKit.color_rect(UIKit.GOLD, Vector2(52, 2))
	line_r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub_row.add_child(line_r)
	col.add_child(sub_row)
	col.add_child(UIKit.spacer(false, false, Vector2(0, 16)))
	var tag := UIKit.wrapped(Loc.t("A quiet night. A restless lake. Something is biting."), 18, Color(0.82, 0.88, 0.94, 0.9), UIKit.font_italic, 480, 4)
	col.add_child(tag)
	col.add_child(UIKit.spacer(false, false, Vector2(0, 34)))

	menu_start_btn = UIKit.button(Loc.t("START THE NIGHT"), "primary", 18, 420, 60)
	menu_start_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	menu_start_btn.pressed.connect(_on_start_pressed)
	col.add_child(menu_start_btn)
	col.add_child(UIKit.spacer(false, false, Vector2(0, 10)))
	menu_hint_label = UIKit.label("", 13.5, UIKit.MUTED)
	col.add_child(menu_hint_label)
	col.add_child(UIKit.spacer(false, false, Vector2(0, 22)))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var b_journal := UIKit.button(Loc.t("JOURNAL"), "secondary", 14.5, 205, 46)
	var b_shop := UIKit.button(Loc.t("TACKLE SHOP"), "secondary", 14.5, 205, 46)
	var b_travel := UIKit.button(Loc.t("TRAVEL MAP"), "secondary", 14.5, 205, 46)
	var b_settings := UIKit.button(Loc.t("SETTINGS"), "secondary", 14.5, 205, 46)
	b_journal.pressed.connect(_on_journal_pressed)
	b_shop.pressed.connect(_on_shop_pressed)
	b_travel.pressed.connect(_on_travel_pressed)
	b_settings.pressed.connect(_on_settings_pressed)
	grid.add_child(b_journal)
	grid.add_child(b_shop)
	grid.add_child(b_travel)
	grid.add_child(b_settings)
	col.add_child(grid)
	col.add_child(UIKit.spacer(false, false, Vector2(0, 10)))
	var b_net := UIKit.button(Loc.t("NETWORK GAME (LAN)"), "gold-outline", 14.5, 420, 46)
	b_net.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b_net.pressed.connect(_on_network_pressed)
	col.add_child(b_net)
	col.add_child(UIKit.spacer(false, false, Vector2(0, 8)))
	var b_quit := UIKit.button(Loc.t("QUIT TO DESKTOP"), "ghost", 13.5, 205, 40)
	b_quit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b_quit.pressed.connect(_on_quit_pressed)
	col.add_child(b_quit)

	# Language switch, always within reach on the main menu.
	var lang_row := UIKit.hbox(8)
	lang_row.alignment = BoxContainer.ALIGNMENT_END
	menu_layer.add_child(lang_row)
	lang_row.anchor_left = 1.0
	lang_row.anchor_right = 1.0
	lang_row.anchor_top = 0.0
	lang_row.anchor_bottom = 0.0
	lang_row.offset_left = -330.0
	lang_row.offset_right = -40.0
	lang_row.offset_top = 32.0
	lang_row.offset_bottom = 72.0
	for code in Loc.LANGS:
		var active: bool = code == Loc.lang
		var lang_btn := UIKit.button(str(Loc.LANG_NAMES[code]), "primary" if active else "secondary", 12.5, 126, 40)
		if not active:
			lang_btn.pressed.connect(_on_language_pressed.bind(code))
		lang_row.add_child(lang_btn)

	# Footer chips
	var foot_l := UIKit.label(Loc.t("v%s   ·   A cozy low-spec 3D fishing game") % GameData.VERSION, 12.5, Color(0.65, 0.72, 0.8, 0.75))
	menu_layer.add_child(foot_l)
	foot_l.anchor_left = 0.0
	foot_l.anchor_top = 1.0
	foot_l.anchor_right = 0.0
	foot_l.anchor_bottom = 1.0
	foot_l.offset_left = 94.0
	foot_l.offset_top = -36.0
	foot_l.offset_right = 600.0
	foot_l.offset_bottom = -18.0

	var chips := UIKit.hbox(10)
	chips.alignment = BoxContainer.ALIGNMENT_END
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(chips)
	chips.anchor_left = 1.0
	chips.anchor_right = 1.0
	chips.anchor_top = 1.0
	chips.anchor_bottom = 1.0
	chips.offset_left = -720.0
	chips.offset_right = -36.0
	chips.offset_top = -54.0
	chips.offset_bottom = -22.0
	for item in [["3", "NIGHT SPOTS"], ["12", "SPECIES"], ["4", "RODS"], ["6", "BAITS"]]:
		var chip := PanelContainer.new()
		var cst := UIKit.flat_style(Color(0.02, 0.04, 0.08, 0.62), 20, Color(1, 1, 1, 0.1), 1)
		cst.content_margin_left = 14
		cst.content_margin_right = 16
		cst.content_margin_top = 7
		cst.content_margin_bottom = 7
		chip.add_theme_stylebox_override("panel", cst)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ch := UIKit.hbox(6)
		ch.add_child(UIKit.label(item[0], 16, UIKit.GOLD_BRIGHT, UIKit.font_bold))
		ch.add_child(UIKit.label(Loc.t(item[1]), 11.5, UIKit.MUTED, UIKit.spaced_font(UIKit.font_bold, 1)))
		chip.add_child(ch)
		chips.add_child(chip)
	menu_layer.visible = true


func _on_start_pressed() -> void:
	_click()
	if game != null:
		game.start_from_menu()


func _on_journal_pressed() -> void:
	_click()
	open_overlay("journal")


func _on_shop_pressed() -> void:
	_click()
	open_overlay("shop")


func _on_travel_pressed() -> void:
	_click()
	open_overlay("travel")


func _on_settings_pressed() -> void:
	_click()
	open_overlay("settings")


func _on_network_pressed() -> void:
	_click()
	open_overlay("network")


func _on_quit_pressed() -> void:
	if game != null:
		game.quit_game()


func show_menu(has_save: bool) -> void:
	menu_layer.visible = true
	hud_layer.visible = false
	if has_save and game != null:
		menu_start_btn.text = Loc.t("CONTINUE THE NIGHT")
		var save: Dictionary = game.save
		var li: Dictionary = GameData.level_info(int(save["xp"]))
		menu_hint_label.text = Loc.t("Level %d %s  ·  %d coins  ·  %s") % [int(li["level"]), Loc.t(li["title"]), int(save["coins"]), Loc.t(GameData.LOCATIONS[save["location"]]["name"])]
	else:
		menu_start_btn.text = Loc.t("START THE NIGHT")
		menu_hint_label.text = Loc.t("45 coins in your pocket  ·  one old rod  ·  a whole lake ahead")


func hide_menu() -> void:
	menu_layer.visible = false
	hud_layer.visible = true


func show_hud_only() -> void:
	hud_layer.visible = true
	menu_layer.visible = false


# =============================================================================
# Overlay framework
# =============================================================================

func _build_overlay_framework() -> void:
	overlay_root = Control.new()
	overlay_root.name = "Overlay"
	overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_root.visible = false
	root.add_child(overlay_root)
	_full_rect(overlay_root)
	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.025, 0.055, 0.76)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay_root.add_child(dim)
	_full_rect(dim)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_root.add_child(center)
	_full_rect(center)
	overlay_panel = PanelContainer.new()
	overlay_panel.add_theme_stylebox_override("panel", UIKit.panel_style(UIKit.PANEL_SOLID, Color(1, 1, 1, 0.1), 1, 22, true, 30))
	center.add_child(overlay_panel)


func open_overlay(which: String) -> void:
	if catch_layer_visible:
		return
	current_overlay = which
	_erase_armed = false
	_clear_container(overlay_panel)
	overlay_panel.custom_minimum_size = Vector2.ZERO
	var content: Control
	match which:
		"journal":
			content = _build_journal()
		"shop":
			content = _build_shop()
		"travel":
			content = _build_travel()
		"settings":
			content = _build_settings()
		"pause":
			content = _build_pause()
		"inventory":
			content = _build_inventory()
		"network":
			content = _build_network()
		_:
			content = UIKit.vbox(0)
			current_overlay = ""
			return
	overlay_panel.add_child(content)
	overlay_root.visible = true
	overlay_root.modulate = Color(1, 1, 1, 0)
	if overlay_anim and overlay_anim.is_valid():
		overlay_anim.kill()
	overlay_anim = create_tween()
	overlay_anim.tween_property(overlay_root, "modulate", Color(1, 1, 1, 1), 0.16)
	# Defer the state change so it does not re-enter input handlers mid-build.
	emit_signal.call_deferred("overlay_state_changed", true)
	# Journal needs its preview rebuilt after the container has a real size.
	if which == "journal":
		call_deferred("_refresh_journal_detail")


func close_overlay() -> void:
	if current_overlay == "":
		return
	if journal_preview != null and is_instance_valid(journal_preview):
		journal_preview.clear_fish()
	current_overlay = ""
	overlay_root.visible = false
	_clear_container(overlay_panel)
	overlay_panel.custom_minimum_size = Vector2.ZERO
	journal_cards.clear()
	journal_preview = null
	overlay_state_changed.emit(false)


func _overlay_header(title: String, subtitle: String, show_coins: bool = true) -> HBoxContainer:
	var h := UIKit.hbox(18)
	var v := UIKit.vbox(2)
	v.add_child(UIKit.label(title, 40, UIKit.TEXT, UIKit.font_heading))
	v.add_child(UIKit.label(subtitle, 14.5, UIKit.MUTED))
	h.add_child(v)
	h.add_child(UIKit.spacer(true, false))
	if show_coins:
		var cp := _coin_pill()
		cp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(cp)
	var close_btn := UIKit.button(Loc.t("CLOSE"), "secondary", 13, 106, 42)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(_on_close_overlay_pressed)
	h.add_child(close_btn)
	return h


func _on_close_overlay_pressed() -> void:
	_click()
	close_overlay()


# =============================================================================
# Journal
# =============================================================================

func _build_journal() -> Control:
	overlay_panel.custom_minimum_size = Vector2(1340, 846)
	var v := UIKit.vbox(14)
	v.custom_minimum_size = Vector2(1280, 786)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_overlay_header(Loc.t("FISHING JOURNAL"), Loc.t("%d legends swim in Lake Nocturne. How many have you met?") % GameData.SPECIES.size(), false))
	var save: Dictionary = game.save
	var journal: Dictionary = save["journal"]
	var discovered := journal.size()
	# Stats strip
	var stats_row := UIKit.hbox(12)
	var biggest_txt := "—"
	if str(save["stats"]["biggest_fish"]) != "":
		biggest_txt = "%s  ·  %s" % [GameData.fish_size_label(float(save["stats"]["biggest_kg"])), Loc.t(GameData.SPECIES[save["stats"]["biggest_fish"]]["name"])]
	stats_row.add_child(_stat_card(Loc.t("SPECIES DISCOVERED"), "%d / %d" % [discovered, GameData.SPECIES.size()], Loc.t("The lake keeps its secrets"), "fish"))
	stats_row.add_child(_stat_card(Loc.t("TOTAL CATCHES"), str(int(save["stats"]["catches"])), Loc.t("%d kept  ·  %d released") % [int(save["stats"]["kept"]), int(save["stats"]["released"])], "rod"))
	stats_row.add_child(_stat_card(Loc.t("HEAVIEST CATCH"), GameData.fish_size_label(float(save["stats"]["biggest_kg"])), biggest_txt, "trophy"))
	stats_row.add_child(_stat_card(Loc.t("COINS EARNED"), str(int(save["coins"])), Loc.t("Coins in your pocket"), "coin"))
	v.add_child(stats_row)

	var body := UIKit.hbox(18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	# Left: species cards (scrollable for the expanded bestiary)
	var grid_scroll := ScrollContainer.new()
	grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_scroll.custom_minimum_size = Vector2(760, 0)
	grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(grid_scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.custom_minimum_size = Vector2(740, 0)
	grid_scroll.add_child(grid)
	journal_cards.clear()
	var ids: Array = GameData.SPECIES.keys()
	# Choose a sensible initial selection.
	if not (journal_selected in ids):
		journal_selected = ids[0]
	if not journal.has(journal_selected):
		for sid in ids:
			if journal.has(sid):
				journal_selected = sid
				break
	for i in range(ids.size()):
		var sid: String = ids[i]
		grid.add_child(_make_journal_card(sid, i))
	# Right: detail panel
	var detail_panel := PanelContainer.new()
	var dp_st := UIKit.panel_style(Color(0.015, 0.03, 0.06, 0.55), Color(1, 1, 1, 0.065), 1, 16)
	dp_st.content_margin_left = 18
	dp_st.content_margin_right = 18
	dp_st.content_margin_top = 14
	dp_st.content_margin_bottom = 16
	detail_panel.add_theme_stylebox_override("panel", dp_st)
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.custom_minimum_size.x = 470
	body.add_child(detail_panel)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_panel.add_child(detail_scroll)
	journal_detail_box = UIKit.vbox(10)
	journal_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(journal_detail_box)
	# Preview stage
	journal_preview_holder = Control.new()
	journal_preview_holder.custom_minimum_size = Vector2(0, 194)
	journal_preview_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var glow := TextureRect.new()
	var glow_tex := UIKit.linear_gradient([Color(0.45, 0.7, 1.0, 0.10), Color(0.3, 0.5, 0.9, 0.02), Color(0, 0, 0, 0)], [0.0, 0.55, 1.0], Vector2(0.5, 0.5), Vector2(1.0, 0.5), 128, 128, true)
	glow.texture = glow_tex
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	journal_preview_holder.add_child(glow)
	_full_rect(glow)
	journal_preview = FishPreview.new()
	journal_preview_holder.add_child(journal_preview)
	_full_rect(journal_preview)
	journal_mystery = UIKit.vbox(2)
	journal_mystery.alignment = BoxContainer.ALIGNMENT_CENTER
	journal_mystery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	journal_preview_holder.add_child(journal_mystery)
	_full_rect(journal_mystery)
	var qmark := UIKit.label("?", 84, Color(0.45, 0.58, 0.72, 0.55), UIKit.font_heading, HORIZONTAL_ALIGNMENT_CENTER)
	journal_mystery.add_child(qmark)
	var qsub := UIKit.label(Loc.t("Still a mystery"), 13, UIKit.DIM, UIKit.font_italic, HORIZONTAL_ALIGNMENT_CENTER)
	journal_mystery.add_child(qsub)
	journal_detail_box.add_child(journal_preview_holder)
	journal_detail_box.add_child(UIKit.divider(Color(1, 1, 1, 0.07)))
	# Extra dynamic area below preview
	var dyn := UIKit.vbox(7)
	dyn.name = "JournalDynamic"
	journal_detail_box.add_child(dyn)
	# Build initial detail; preview is refreshed deferred after layout as well.
	_refresh_journal_detail()
	return v


func _stat_card(cap: String, value: String, sub: String, icon_name: String) -> PanelContainer:
	var p := PanelContainer.new()
	var st := UIKit.panel_style(Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.065), 1, 14, false)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", st)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UIKit.hbox(12)
	var ic := UIKit.icon(icon_name, 24, UIKit.GOLD)
	h.add_child(ic)
	var v := UIKit.vbox(0)
	v.add_child(UIKit.spaced(cap, 10.5, UIKit.MUTED, 1.4))
	v.add_child(UIKit.label(value, 22, UIKit.TEXT, UIKit.font_bold))
	v.add_child(UIKit.label(sub, 12, UIKit.DIM))
	h.add_child(v)
	p.add_child(h)
	return p


func _make_journal_card(sid: String, index: int) -> PanelContainer:
	var sp: Dictionary = GameData.SPECIES[sid]
	var rarity: Dictionary = GameData.RARITIES[sp["rarity"]]
	var rcol: Color = rarity["color"]
	var save: Dictionary = game.save
	var discovered: bool = save["journal"].has(sid)
	var entry: Dictionary = save["journal"].get(sid, {})
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(150, 142)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(_on_journal_card_input.bind(sid))
	var selected := sid == journal_selected
	_style_journal_card(card, discovered, selected, rcol)
	var v := UIKit.vbox(3)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := UIKit.hbox(4)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	var num := UIKit.label("%02d" % (index + 1), 10.5, UIKit.DIM, UIKit.font_bold)
	top.add_child(num)
	top.add_child(UIKit.spacer(true, false))
	if discovered:
		top.add_child(UIKit.icon("check", 13, rcol))
	else:
		top.add_child(UIKit.label("—", 11, UIKit.DIM))
	v.add_child(top)
	var glyph := UIGlyph.new("fish", rcol if discovered else Color(0.42, 0.5, 0.6, 0.4), 56.0)
	glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	glyph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	glyph.custom_minimum_size = Vector2(56, 56)
	v.add_child(glyph)
	var nm := UIKit.label(Loc.t(sp["name"]) if discovered else "? ? ?", 14.5, UIKit.TEXT if discovered else UIKit.DIM, UIKit.font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	nm.clip_text = true
	v.add_child(nm)
	var rarity_lbl := UIKit.label(Loc.t(rarity["name"]).to_upper(), 10, rcol if discovered else UIKit.DIM, UIKit.spaced_font(UIKit.font_bold, 1.2), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(rarity_lbl)
	var sub_txt := Loc.t("Not yet caught")
	if discovered:
		sub_txt = Loc.t("%d caught  ·  %s") % [int(entry.get("count", 0)), GameData.fish_size_label(float(entry.get("best_kg", 0.0)))]
	var sub := UIKit.label(sub_txt, 11, UIKit.MUTED if discovered else UIKit.DIM, UIKit.font_body, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(sub)
	var m := UIKit.margin(8, 6, 8, 8)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(v)
	card.add_child(m)
	journal_cards[sid] = card
	return card


func _style_journal_card(card: PanelContainer, discovered: bool, selected: bool, rcol: Color) -> void:
	var bg := Color(1, 1, 1, 0.045) if discovered else Color(1, 1, 1, 0.018)
	if selected:
		bg = Color(rcol.r, rcol.g, rcol.b, 0.11)
	else:
		bg = Color(rcol.r * 0.3, rcol.g * 0.3, rcol.b * 0.3, 0.06) + Color(bg.r, bg.g, bg.b, 0.0)
	var border := UIKit.GOLD if selected else (Color(rcol.r, rcol.g, rcol.b, 0.22) if discovered else Color(1, 1, 1, 0.05))
	var st := UIKit.flat_style(bg, 13, border, 2 if selected else 1)
	st.content_margin_left = 0
	st.content_margin_right = 0
	st.content_margin_top = 0
	st.content_margin_bottom = 0
	card.add_theme_stylebox_override("panel", st)


func _on_journal_card_input(event: InputEvent, sid: String) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_click()
			journal_selected = sid
			for k in journal_cards.keys():
				var card: PanelContainer = journal_cards[k]
				var sp: Dictionary = GameData.SPECIES[k]
				var rcol: Color = GameData.RARITIES[sp["rarity"]]["color"]
				_style_journal_card(card, game.save["journal"].has(k), k == journal_selected, rcol)
			_refresh_journal_detail()


func _refresh_journal_detail() -> void:
	if journal_detail_box == null or not is_instance_valid(journal_detail_box):
		return
	var dyn_node := journal_detail_box.get_node_or_null("JournalDynamic")
	if dyn_node == null:
		return
	var dyn: VBoxContainer = dyn_node
	_clear_container(dyn)
	var sid := journal_selected
	if sid == "" or not GameData.SPECIES.has(sid):
		return
	var sp: Dictionary = GameData.SPECIES[sid]
	var rarity: Dictionary = GameData.RARITIES[sp["rarity"]]
	var rcol: Color = rarity["color"]
	var save: Dictionary = game.save
	var discovered: bool = save["journal"].has(sid)
	var entry: Dictionary = save["journal"].get(sid, {})
	if journal_preview != null and is_instance_valid(journal_preview):
		if discovered:
			journal_preview.show_fish(sid)
			journal_preview.visible = true
			journal_mystery.visible = false
		else:
			journal_preview.clear_fish()
			journal_preview.visible = false
			journal_mystery.visible = true
	# Name & badges
	var name_row := UIKit.hbox(10)
	name_row.add_child(UIKit.badge(Loc.t(rarity["name"]).to_upper(), rcol, Color(rcol.r, rcol.g, rcol.b, 0.13), 11.5))
	if discovered:
		name_row.add_child(UIKit.badge(Loc.t("DISCOVERED"), UIKit.GREEN, Color(0.5, 0.88, 0.7, 0.1), 11.5))
	dyn.add_child(name_row)
	dyn.add_child(UIKit.label(Loc.t(sp["name"]) if discovered else Loc.t("Unknown Species"), 31, rcol.lightened(0.25) if discovered else UIKit.MUTED, UIKit.font_heading))
	dyn.add_child(UIKit.label(str(sp["latin"]) if discovered else Loc.t("The lake has not introduced itself yet."), 13.5, UIKit.MUTED, UIKit.font_italic))
	# Info grid
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	for item in _journal_info_items(sp, entry, discovered):
		var cell := PanelContainer.new()
		var cst := UIKit.flat_style(Color(1, 1, 1, 0.035), 10, Color(1, 1, 1, 0.055), 1)
		cst.content_margin_left = 10
		cst.content_margin_right = 10
		cst.content_margin_top = 5
		cst.content_margin_bottom = 5
		cell.add_theme_stylebox_override("panel", cst)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cv := UIKit.vbox(0)
		cv.add_child(UIKit.spaced(Loc.t(item[0]), 9.0, UIKit.DIM, 1.1))
		cv.add_child(UIKit.label(item[1] if discovered else "—", 13.5, UIKit.TEXT if discovered else UIKit.DIM, UIKit.font_bold))
		cell.add_child(cv)
		grid.add_child(cell)
	dyn.add_child(grid)
	if discovered:
		dyn.add_child(UIKit.wrapped(Loc.t(sp["desc"]), 13.8, Color(0.86, 0.9, 0.94, 0.94), null, 0.0, 3.0))
	else:
		dyn.add_child(UIKit.wrapped(Loc.t("This species is still hidden in the deep. Every cast is a small step toward meeting it."), 13.8, UIKit.MUTED, UIKit.font_italic, 0.0, 3.0))
	# Hint box
	var hint_p := PanelContainer.new()
	var hst := UIKit.flat_style(Color(0.96, 0.77, 0.42, 0.06), 12, Color(0.96, 0.77, 0.42, 0.18), 1)
	hst.content_margin_left = 12
	hst.content_margin_right = 12
	hst.content_margin_top = 7
	hst.content_margin_bottom = 7
	hint_p.add_theme_stylebox_override("panel", hst)
	hint_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hh := UIKit.hbox(10)
	hh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(UIKit.icon("sparkle", 17, UIKit.GOLD))
	var hv := UIKit.vbox(1)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(UIKit.spaced(Loc.t("ANGLER'S NOTE"), 10.5, UIKit.GOLD, 1.5))
	hv.add_child(UIKit.wrapped(Loc.t(sp["hint"]), 13.2, Color(0.9, 0.92, 0.95, 0.92), null, 0.0, 2.0))
	hh.add_child(hv)
	hint_p.add_child(hh)
	dyn.add_child(hint_p)


func _journal_info_items(sp: Dictionary, entry: Dictionary, discovered: bool) -> Array:
	var items: Array = []
	if discovered:
		items.append(["TIMES CAUGHT", str(int(entry.get("count", 0)))])
		items.append(["BEST WEIGHT", GameData.fish_size_label(float(entry.get("best_kg", 0.0)))])
		items.append(["BEST LENGTH", "%.0f cm" % float(entry.get("best_cm", 0.0))])
		items.append(["TYPICAL WEIGHT", "%s – %s" % [GameData.fish_size_label(float(sp["min_kg"])), GameData.fish_size_label(float(sp["max_kg"]))]])
		items.append(["MARKET VALUE", Loc.t("%d / kg") % int(sp["value"])])
		items.append(["FIGHTING SPIRIT", "%d / 5" % clampi(int(round(float(sp["fight"]) * 2.4)), 1, 5)])
	else:
		items.append(["TIMES CAUGHT", "0"])
		items.append(["BEST WEIGHT", "—"])
		items.append(["RARITY", Loc.t(GameData.RARITIES[sp["rarity"]]["name"])])
		items.append(["TYPICAL WEIGHT", "%s – %s" % [GameData.fish_size_label(float(sp["min_kg"])), GameData.fish_size_label(float(sp["max_kg"]))]])
		items.append(["MARKET VALUE", Loc.t("%d / kg") % int(sp["value"])])
		items.append(["FIGHTING SPIRIT", "%d / 5" % clampi(int(round(float(sp["fight"]) * 2.4)), 1, 5)])
	return items


# =============================================================================
# Tackle shop
# =============================================================================

const SHOP_TABS := [["rods", "RODS", "rod"], ["baits", "BAITS", "fish"], ["upgrades", "BOATS & UPGRADES", "anchor"], ["gear", "GEAR", "sparkle"]]


func _build_shop() -> Control:
	overlay_panel.custom_minimum_size = Vector2(1360, 840)
	var save: Dictionary = game.save
	var v := UIKit.vbox(14)
	v.custom_minimum_size = Vector2(1300, 780)
	v.add_child(_overlay_header(Loc.t("TACKLE SHOP"), Loc.t("Better gear, shinier lures, bigger fish. Every coin counts after dark."), true))
	# --- Tab strip ---------------------------------------------------------
	var tabs := UIKit.hbox(8)
	for td in SHOP_TABS:
		var tid: String = td[0]
		var active: bool = tid == shop_tab
		var b := UIKit.button(Loc.t(td[1]), "primary" if active else "secondary", 13.5, 0, 42)
		b.custom_minimum_size.x = 220
		b.disabled = active
		if not active:
			b.pressed.connect(_on_shop_tab_pressed.bind(tid))
		tabs.add_child(b)
	tabs.add_child(UIKit.spacer(true, false))
	v.add_child(tabs)
	var content: Control
	match shop_tab:
		"baits":
			content = _build_shop_baits(save)
		"upgrades":
			content = _build_shop_upgrades(save)
		"gear":
			content = _build_shop_gear(save)
		_:
			shop_tab = "rods"
			content = _build_shop_rods(save)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(content)
	return v


func _on_shop_tab_pressed(tab: String) -> void:
	_click()
	shop_tab = tab
	open_overlay("shop")


func _shop_scroll(child: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(child)
	return sc


func _build_shop_rods(save: Dictionary) -> Control:
	var col := UIKit.vbox(9)
	var head := UIKit.hbox(10)
	head.add_child(UIKit.spaced(Loc.t("RODS"), 15, UIKit.GOLD, 2.6))
	head.add_child(UIKit.spacer(true, false))
	head.add_child(UIKit.label(Loc.t("%d / %d owned") % [save["rods"].size(), GameData.ROD_ORDER.size()], 12.5, UIKit.MUTED))
	col.add_child(head)
	for rid in GameData.ROD_ORDER:
		col.add_child(_make_rod_card(rid, save))
	return _shop_scroll(col)


func _build_shop_baits(save: Dictionary) -> Control:
	var col := UIKit.vbox(9)
	var head := UIKit.hbox(10)
	head.add_child(UIKit.spaced(Loc.t("BAITS"), 15, UIKit.GOLD, 2.6))
	head.add_child(UIKit.spacer(true, false))
	head.add_child(UIKit.label(Loc.t("Bait is used up each time you cast"), 12.5, UIKit.MUTED))
	col.add_child(head)
	var bgrid := GridContainer.new()
	bgrid.columns = 2
	bgrid.add_theme_constant_override("h_separation", 12)
	bgrid.add_theme_constant_override("v_separation", 12)
	bgrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for bid in GameData.BAIT_ORDER:
		bgrid.add_child(_make_bait_card(bid, save))
	col.add_child(bgrid)
	return _shop_scroll(col)


func _build_shop_upgrades(save: Dictionary) -> Control:
	var col := UIKit.vbox(9)
	var head := UIKit.hbox(10)
	head.add_child(UIKit.spaced(Loc.t("BOATS & UPGRADES"), 15, UIKit.GOLD, 2.6))
	head.add_child(UIKit.spacer(true, false))
	col.add_child(head)
	col.add_child(UIKit.wrapped(Loc.t("Boats, packs, lanterns and everything else that makes a long night easier. Upgrades are permanent."), 13, UIKit.MUTED))
	for uid in GameData.UPGRADE_ORDER:
		col.add_child(_make_upgrade_card(uid, save))
	# --- Toggleable gear for sale -------------------------------------------
	col.add_child(UIKit.spacer(false, false, Vector2(0, 6)))
	col.add_child(UIKit.divider(Color(1, 1, 1, 0.07)))
	var gear_head := UIKit.hbox(10)
	gear_head.add_child(UIKit.spaced(Loc.t("GEAR FOR SALE"), 15, UIKit.GOLD, 2.6))
	gear_head.add_child(UIKit.spacer(true, false))
	gear_head.add_child(UIKit.label(Loc.t("Gear for sale"), 12.5, UIKit.MUTED))
	col.add_child(gear_head)
	var owned_gear: Array = InventoryModel.owned_gear(save)
	var sale_count := 0
	for uid in ContentGear.GEAR.keys():
		if not (uid in owned_gear):
			col.add_child(_make_gear_sale_card(uid, save))
			sale_count += 1
	if sale_count == 0:
		col.add_child(UIKit.label(Loc.t("All gear is already owned."), 13, UIKit.MUTED))
	return _shop_scroll(col)


func _make_gear_sale_card(uid: String, save: Dictionary) -> PanelContainer:
	var def: Dictionary = ContentGear.GEAR[uid]
	var price: int = int(def["price"])
	var col: Color = def["color"]
	var card := PanelContainer.new()
	var st := UIKit.panel_style(Color(1, 1, 1, 0.038), Color(col.r, col.g, col.b, 0.24), 1, 14, false)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 11
	st.content_margin_bottom = 11
	card.add_theme_stylebox_override("panel", st)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UIKit.hbox(12)
	var icon_box := PanelContainer.new()
	var ist := UIKit.flat_style(Color(col).darkened(0.72), 12, Color(col).darkened(0.25), 1)
	ist.content_margin_left = 8
	ist.content_margin_right = 8
	ist.content_margin_top = 8
	ist.content_margin_bottom = 8
	icon_box.add_theme_stylebox_override("panel", ist)
	icon_box.custom_minimum_size = Vector2(50, 50)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_child(UIKit.icon(str(def["icon"]), 30, col))
	h.add_child(icon_box)
	var v := UIKit.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nh := UIKit.hbox(8)
	nh.add_child(UIKit.label(Loc.t(def["name"]), 19, UIKit.TEXT, UIKit.font_heading))
	nh.add_child(UIKit.badge(Loc.t(ContentGear.SLOTS[str(def["slot"])]["name"]).to_upper(), col, Color(col.r, col.g, col.b, 0.13), 10, 7, 2))
	nh.add_child(UIKit.badge(Loc.t(def["tag"]).to_upper(), col, Color(col.r, col.g, col.b, 0.13), 10, 7, 2))
	v.add_child(nh)
	v.add_child(UIKit.wrapped(Loc.t(def["desc"]), 12.5, UIKit.MUTED, null, 0.0, 2.0))
	v.add_child(UIKit.label(Loc.t(def["effect"]), 12.5, UIKit.GOLD_BRIGHT, UIKit.font_bold))
	h.add_child(v)
	var btn := UIKit.button(Loc.t("BUY  %d") % price, "secondary", 13, 132, 42)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if price <= int(save["coins"]):
		btn.pressed.connect(_on_buy_gear_pressed.bind(uid))
		_style_gold_outline(btn)
	else:
		btn.disabled = true
	h.add_child(btn)
	card.add_child(h)
	return card


func _style_gold_outline(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", _outline_btn_style(Color(0.96, 0.77, 0.42, 0.07), Color(0.96, 0.77, 0.42, 0.5)))
	btn.add_theme_stylebox_override("hover", _outline_btn_style(Color(0.96, 0.77, 0.42, 0.18), Color(1, 0.86, 0.56, 0.9)))
	btn.add_theme_stylebox_override("pressed", _outline_btn_style(Color(0.96, 0.77, 0.42, 0.05), Color(0.96, 0.77, 0.42, 0.5)))
	btn.add_theme_color_override("font_color", UIKit.GOLD_BRIGHT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", UIKit.GOLD_BRIGHT)


func _make_upgrade_card(uid: String, save: Dictionary) -> PanelContainer:
	var def: Dictionary = GameData.UPGRADES[uid]
	var lvl: int = GameData.upgrade_level(save, uid)
	var maxl: int = int(def["max_level"])
	var cost: int = GameData.upgrade_cost(uid, lvl)
	var maxed: bool = cost < 0
	var col: Color = def["color"]
	var card := PanelContainer.new()
	var st := UIKit.panel_style(Color(1, 1, 1, 0.038), Color(col.r, col.g, col.b, 0.28), 1, 14, false)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 13
	st.content_margin_bottom = 13
	card.add_theme_stylebox_override("panel", st)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UIKit.hbox(14)
	var icon_box := PanelContainer.new()
	var ist := UIKit.flat_style(Color(col).darkened(0.72), 12, Color(col).darkened(0.25), 1)
	ist.content_margin_left = 10
	ist.content_margin_right = 10
	ist.content_margin_top = 10
	ist.content_margin_bottom = 10
	icon_box.add_theme_stylebox_override("panel", ist)
	icon_box.custom_minimum_size = Vector2(64, 64)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_child(UIKit.icon(str(def["icon"]), 40, col))
	h.add_child(icon_box)
	var v := UIKit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nh := UIKit.hbox(8)
	nh.add_child(UIKit.label(Loc.t(def["name"]), 21, UIKit.TEXT, UIKit.font_heading))
	nh.add_child(UIKit.badge(Loc.t(def["tag"]).to_upper(), col, Color(col.r, col.g, col.b, 0.13), 10, 7, 2))
	nh.add_child(UIKit.spacer(true, false))
	var pips := UIKit.hbox(4)
	for i in range(maxl):
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(20, 8)
		var pst := UIKit.flat_style(col if i < lvl else Color(1, 1, 1, 0.09), 4, Color(1, 1, 1, 0.08), 1)
		pip.add_theme_stylebox_override("panel", pst)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pips.add_child(pip)
	nh.add_child(pips)
	nh.add_child(UIKit.label(Loc.t("LEVEL %d / %d") % [lvl, maxl], 12, UIKit.GOLD_BRIGHT, UIKit.font_bold))
	v.add_child(nh)
	v.add_child(UIKit.wrapped(Loc.t(def["desc"]), 13, UIKit.MUTED, null, 0.0, 2.0))
	v.add_child(UIKit.label(Loc.t(def["effect"]), 12.5, UIKit.GOLD_BRIGHT, UIKit.font_bold))
	h.add_child(v)
	var btn := UIKit.button(Loc.t("MAX LEVEL"), "secondary", 13, 190, 46)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if maxed:
		btn.disabled = true
	else:
		btn.text = Loc.t("UPGRADE  ·  %d") % cost
		if int(save["coins"]) >= cost:
			btn.pressed.connect(_on_buy_upgrade_pressed.bind(uid))
			btn.add_theme_stylebox_override("normal", _outline_btn_style(Color(0.96, 0.77, 0.42, 0.07), Color(0.96, 0.77, 0.42, 0.5)))
			btn.add_theme_stylebox_override("hover", _outline_btn_style(Color(0.96, 0.77, 0.42, 0.18), Color(1, 0.86, 0.56, 0.9)))
			btn.add_theme_stylebox_override("pressed", _outline_btn_style(Color(0.96, 0.77, 0.42, 0.05), Color(0.96, 0.77, 0.42, 0.5)))
			btn.add_theme_color_override("font_color", UIKit.GOLD_BRIGHT)
			btn.add_theme_color_override("font_hover_color", Color.WHITE)
			btn.add_theme_color_override("font_pressed_color", UIKit.GOLD_BRIGHT)
		else:
			btn.disabled = true
	h.add_child(btn)
	card.add_child(h)
	return card


func _gear_stat_bar(label_txt: String, value: float, max_value: float, tint: Color) -> HBoxContainer:
	var h := UIKit.hbox(10)
	var l := UIKit.label(label_txt, 11, UIKit.DIM, UIKit.spaced_font(UIKit.font_bold, 1.2))
	l.custom_minimum_size.x = 58
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	var bar := _make_bar(8.0, tint)
	var track: Panel = bar["track"]
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(track)
	_set_bar(bar, clampf(value / maxf(max_value, 0.01), 0.0, 1.0))
	var val := UIKit.label("%.2f" % value, 13, UIKit.GOLD_BRIGHT if value > 1.0 else UIKit.TEXT, UIKit.font_bold)
	val.custom_minimum_size.x = 46
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(val)
	return h


func _build_shop_gear(save: Dictionary) -> Control:
	var col := UIKit.vbox(12)
	# --- Equipped rod showcase --------------------------------------------
	var rid: String = str(save["rod"])
	var rd: Dictionary = GameData.RODS[rid]
	var rarity: Dictionary = _rod_rarity(rd)
	var rcol: Color = rarity["color"]
	var card := PanelContainer.new()
	var st := UIKit.panel_style(Color(rcol.r, rcol.g, rcol.b, 0.05), Color(rcol.r, rcol.g, rcol.b, 0.3), 1, 16, false)
	st.content_margin_left = 18
	st.content_margin_right = 18
	st.content_margin_top = 14
	st.content_margin_bottom = 14
	card.add_theme_stylebox_override("panel", st)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UIKit.hbox(18)
	var icon_box := PanelContainer.new()
	var ist := UIKit.flat_style(Color(rd["accent"]).darkened(0.72), 14, Color(rd["accent"]).darkened(0.25), 1)
	ist.content_margin_left = 14
	ist.content_margin_right = 14
	ist.content_margin_top = 14
	ist.content_margin_bottom = 14
	icon_box.add_theme_stylebox_override("panel", ist)
	icon_box.custom_minimum_size = Vector2(86, 86)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_child(UIKit.icon("rod", 54, rd["accent"]))
	h.add_child(icon_box)
	var rv := UIKit.vbox(4)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nh := UIKit.hbox(8)
	nh.add_child(UIKit.spaced(Loc.t("EQUIPPED"), 10.5, UIKit.DIM, 1.6))
	nh.add_child(UIKit.label(Loc.t(rd["name"]), 25, UIKit.TEXT, UIKit.font_heading))
	nh.add_child(UIKit.badge(Loc.t(rarity["name"]).to_upper(), rcol, Color(rcol.r, rcol.g, rcol.b, 0.13), 10.5, 7, 2))
	nh.add_child(UIKit.badge(Loc.t(rd["tag"]).to_upper(), rd["accent"], Color(rd["accent"]).darkened(0.75), 10.5, 7, 2))
	rv.add_child(nh)
	rv.add_child(UIKit.wrapped(Loc.t(rd["desc"]), 13, UIKit.MUTED, null, 0.0, 2.0))
	var bars_a := UIKit.vbox(5)
	var bars_b := UIKit.vbox(5)
	bars_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_a.add_child(_gear_stat_bar(Loc.t("POWER"), float(rd["power"]), 2.0, UIKit.GOLD))
	bars_a.add_child(_gear_stat_bar(Loc.t("REEL"), float(rd["reel"]), 2.0, UIKit.CYAN))
	bars_a.add_child(_gear_stat_bar(Loc.t("CAST"), float(rd["cast"]), 2.0, UIKit.GREEN))
	bars_b.add_child(_gear_stat_bar(Loc.t("LINE"), float(rd.get("line", 1.0)), 2.0, UIKit.WARN))
	bars_b.add_child(_gear_stat_bar(Loc.t("LUCK"), float(rd.get("luck", 1.0)), 2.0, Color("FF9CF2")))
	rv.add_child(bars_a)
	rv.add_child(bars_b)
	h.add_child(rv)
	card.add_child(h)
	col.add_child(card)

	# --- Active upgrade bonuses -------------------------------------------
	var row := UIKit.hbox(12)
	var boat_lv: int = GameData.upgrade_level(save, "boat")
	var pack_lv: int = GameData.upgrade_level(save, "backpack")
	var lamp_lv: int = GameData.upgrade_level(save, "lantern")
	row.add_child(_stat_card(Loc.t("BOATS"), Loc.t("LEVEL %d / %d") % [boat_lv, 4], "+%d%% cast range  ·  -%d%% surge tension" % [int(round((GameData.upgrade_cast_mult(save) - 1.0) * 100.0)), int(round((1.0 - GameData.upgrade_surge_mult(save)) * 100.0))], "anchor"))
	row.add_child(_stat_card(Loc.t("BACKPACK"), Loc.t("LEVEL %d / %d") % [pack_lv, 4], "+%d%% coins when keeping fish" % int(round((GameData.upgrade_keep_mult(save) - 1.0) * 100.0)), "weight"))
	row.add_child(_stat_card(Loc.t("LANTERN"), Loc.t("LEVEL %d / %d") % [lamp_lv, 4], "+%d%% glow  ·  +%d%% rare luck" % [int(round((GameData.upgrade_lantern_mult(save) - 1.0) * 100.0)), lamp_lv * 5], "sparkle"))
	col.add_child(row)

	# --- Collection summary -----------------------------------------------
	var sum_row := UIKit.hbox(12)
	sum_row.add_child(_stat_card(Loc.t("RODS"), "%d / %d" % [save["rods"].size(), GameData.ROD_ORDER.size()], Loc.t("%d / %d owned") % [save["rods"].size(), GameData.ROD_ORDER.size()], "rod"))
	sum_row.add_child(_stat_card(Loc.t("BAITS"), "%d / %d" % [_bait_kinds_owned(save), GameData.BAIT_ORDER.size()], Loc.t("Bait is used up each time you cast"), "fish"))
	sum_row.add_child(_stat_card(Loc.t("SPECIES"), "%d / %d" % [save["journal"].size(), GameData.SPECIES.size()], Loc.t("SPECIES DISCOVERED"), "book"))
	sum_row.add_child(_stat_card(Loc.t("NIGHT SPOTS"), "%d / %d" % [GameData.LOCATION_ORDER.size(), GameData.LOCATION_ORDER.size()], Loc.t("TRAVEL MAP"), "map"))
	col.add_child(sum_row)
	return _shop_scroll(col)


func _bait_kinds_owned(save: Dictionary) -> int:
	var n := 0
	for bid in GameData.BAIT_ORDER:
		var bd: Dictionary = GameData.BAITS[bid]
		if bool(bd["infinite"]) or int(save["baits"].get(bid, 0)) > 0:
			n += 1
	return n


## Rod rarity is derived from its price tier so every card has a clear progression colour.
func _rod_rarity(rod: Dictionary) -> Dictionary:
	var price: int = int(rod.get("price", 0))
	var rk := "common"
	if price >= 25000:
		rk = "mythic"
	elif price >= 9000:
		rk = "legendary"
	elif price >= 4000:
		rk = "epic"
	elif price >= 1500:
		rk = "rare"
	elif price >= 300:
		rk = "uncommon"
	return GameData.RARITIES[rk]


func _on_buy_upgrade_pressed(uid: String) -> void:
	_click()
	if game != null:
		game.buy_upgrade(uid)


# =============================================================================
# Inventory (owned items only)
# =============================================================================

const INVENTORY_TABS := [
	["rods", "RODS", "rod"],
	["baits", "BAITS", "fish"],
	["gear", "GEAR & UPGRADES", "anchor"],
	["keepnet", "KEEPNET (CAUGHT FISH)", "weight"],
]


func _build_inventory() -> Control:
	overlay_panel.custom_minimum_size = Vector2(1360, 840)
	var save: Dictionary = game.save
	var v := UIKit.vbox(14)
	v.custom_minimum_size = Vector2(1300, 780)
	v.add_child(_overlay_header(Loc.t("INVENTORY"), Loc.t("Your tackle box, your rules. Only items you own are shown here."), true))
	var tabs := UIKit.hbox(8)
	for td in INVENTORY_TABS:
		var tid: String = td[0]
		var active: bool = tid == inventory_tab
		var b := UIKit.button(Loc.t(td[1]), "primary" if active else "secondary", 13.5, 0, 42)
		b.custom_minimum_size.x = 290
		b.disabled = active
		if not active:
			b.pressed.connect(_on_inventory_tab_pressed.bind(tid))
		tabs.add_child(b)
	tabs.add_child(UIKit.spacer(true, false))
	v.add_child(tabs)
	var content: Control
	match inventory_tab:
		"baits":
			content = _build_inv_baits(save)
		"gear":
			content = _build_inv_gear(save)
		"keepnet":
			content = _build_inv_keepnet(save)
		_:
			inventory_tab = "rods"
			content = _build_inv_rods(save)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(content)
	return v


func _on_inventory_tab_pressed(tab: String) -> void:
	_click()
	inventory_tab = tab
	open_overlay("inventory")


func _build_inv_rods(save: Dictionary) -> Control:
	var col := UIKit.vbox(9)
	var owned: Array = InventoryModel.owned_rods(save)
	var head := UIKit.hbox(10)
	head.add_child(UIKit.spaced(Loc.t("RODS"), 15, UIKit.GOLD, 2.6))
	head.add_child(UIKit.spacer(true, false))
	head.add_child(UIKit.label(Loc.t("%d / %d owned") % [owned.size(), GameData.ROD_ORDER.size()], 12.5, UIKit.MUTED))
	col.add_child(head)
	col.add_child(UIKit.wrapped(Loc.t("Only items you own or have in stock are listed here."), 12.5, UIKit.DIM))
	for rid in owned:
		col.add_child(_make_inv_rod_card(str(rid), save))
	return _shop_scroll(col)


func _make_inv_rod_card(rid: String, save: Dictionary) -> PanelContainer:
	var rod: Dictionary = GameData.RODS[rid]
	var equipped: bool = str(save["rod"]) == rid
	var rar: Dictionary = _rod_rarity(rod)
	var card := PanelContainer.new()
	var border := UIKit.GOLD if equipped else Color(1, 1, 1, 0.07)
	var st := UIKit.panel_style(Color(0.96, 0.77, 0.42, 0.07) if equipped else Color(1, 1, 1, 0.038), border, 1, 14, false)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 11
	st.content_margin_bottom = 11
	card.add_theme_stylebox_override("panel", st)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UIKit.hbox(12)
	var icon_box := PanelContainer.new()
	var ist := UIKit.flat_style(Color(rod["accent"]).darkened(0.72), 12, Color(rod["accent"]).darkened(0.25), 1)
	ist.content_margin_left = 8
	ist.content_margin_right = 8
	ist.content_margin_top = 8
	ist.content_margin_bottom = 8
	icon_box.add_theme_stylebox_override("panel", ist)
	icon_box.custom_minimum_size = Vector2(50, 50)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_child(UIKit.icon("rod", 30, rod["accent"]))
	h.add_child(icon_box)
	var v := UIKit.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nh := UIKit.hbox(8)
	nh.add_child(UIKit.label(Loc.t(rod["name"]), 19, UIKit.TEXT, UIKit.font_heading))
	nh.add_child(UIKit.badge(Loc.t(rar["name"]).to_upper(), rar["color"], Color(rar["color"].r, rar["color"].g, rar["color"].b, 0.13), 10, 7, 2))
	nh.add_child(UIKit.badge(Loc.t(rod["tag"]).to_upper(), rod["accent"], Color(rod["accent"]).darkened(0.75), 10, 7, 2))
	v.add_child(nh)
	v.add_child(UIKit.wrapped(Loc.t(rod["desc"]), 12.5, UIKit.MUTED, null, 0.0, 2.0))
	var stats := UIKit.hbox(14)
	for item in [["POWER", float(rod["power"])], ["REEL", float(rod["reel"])], ["CAST", float(rod["cast"])], ["LINE", float(rod.get("line", 1.0))], ["LUCK", float(rod.get("luck", 1.0))]]:
		var sh := UIKit.hbox(4)
		sh.add_child(UIKit.label(Loc.t(item[0]), 10.5, UIKit.DIM, UIKit.spaced_font(UIKit.font_bold, 1.2)))
		sh.add_child(UIKit.label("%.2f" % float(item[1]), 12.5, UIKit.GOLD_BRIGHT if float(item[1]) > 1.0 else UIKit.TEXT, UIKit.font_bold))
		stats.add_child(sh)
	v.add_child(stats)
	v.add_child(UIKit.label(Loc.t("Cast range %.2f  ·  Line durability %.2f  ·  Rarity luck x%.2f") % [float(rod["cast"]), float(rod.get("line", 1.0)), float(rod.get("luck", 1.0))], 12, UIKit.DIM))
	h.add_child(v)
	var btn := UIKit.button(Loc.t("EQUIPPED") if equipped else Loc.t("EQUIP"), "secondary", 12.5, 150, 42)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if equipped:
		btn.disabled = true
	else:
		btn.pressed.connect(_on_inv_equip_rod_pressed.bind(rid))
		_style_gold_outline(btn)
	h.add_child(btn)
	card.add_child(h)
	return card


func _on_inv_equip_rod_pressed(rod_id: String) -> void:
	_click()
	if game != null:
		game.equip_rod(rod_id, "inventory")


func _build_inv_baits(save: Dictionary) -> Control:
	var col := UIKit.vbox(9)
	var owned: Array = InventoryModel.owned_baits(save)
	var head := UIKit.hbox(10)
	head.add_child(UIKit.spaced(Loc.t("BAITS"), 15, UIKit.GOLD, 2.6))
	head.add_child(UIKit.spacer(true, false))
	head.add_child(UIKit.label(Loc.t("Only items you own or have in stock are listed here."), 12.5, UIKit.MUTED))
	col.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for bid in owned:
		grid.add_child(_make_inv_bait_card(str(bid), save))
	col.add_child(grid)
	if owned.is_empty():
		col.add_child(UIKit.wrapped(Loc.t("No other bait in stock. Restock in the Tackle Shop ([B])."), 14, UIKit.MUTED))
	return _shop_scroll(col)


func _make_inv_bait_card(bid: String, save: Dictionary) -> PanelContainer:
	var bd: Dictionary = GameData.BAITS[bid]
	var infinite: bool = bool(bd["infinite"])
	var stock: int = InventoryModel.stock_of(save, bid)
	var selected: bool = str(save["bait"]) == bid
	var card := PanelContainer.new()
	var st := UIKit.panel_style(Color(0.96, 0.77, 0.42, 0.055) if selected else Color(1, 1, 1, 0.038), Color(0.96, 0.77, 0.42, 0.4) if selected else Color(1, 1, 1, 0.07), 1, 14, false)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 11
	st.content_margin_bottom = 11
	card.add_theme_stylebox_override("panel", st)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UIKit.vbox(6)
	var top := UIKit.hbox(11)
	var icon_box := PanelContainer.new()
	var ist := UIKit.flat_style(Color(bd["color"]).darkened(0.72), 12, Color(bd["color"]).darkened(0.3), 1)
	ist.content_margin_left = 7
	ist.content_margin_right = 7
	ist.content_margin_top = 7
	ist.content_margin_bottom = 7
	icon_box.add_theme_stylebox_override("panel", ist)
	icon_box.custom_minimum_size = Vector2(46, 46)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var g := UIGlyph.new(bd["glyph"], bd["color"], 30.0)
	icon_box.add_child(g)
	top.add_child(icon_box)
	var tv := UIKit.vbox(1)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UIKit.label(Loc.t(bd["name"]), 17, UIKit.TEXT, UIKit.font_bold))
	var stock_txt: String = Loc.t("UNLIMITED  ·  FREE") if infinite else Loc.t("Stock: x%d") % maxi(0, stock)
	tv.add_child(UIKit.label(stock_txt, 12, UIKit.GOLD_BRIGHT if (infinite or stock > 0) else UIKit.RED, UIKit.font_bold))
	top.add_child(tv)
	if selected:
		top.add_child(UIKit.badge(Loc.t("SELECTED"), UIKit.GOLD, Color(0.96, 0.77, 0.42, 0.12), 9.5, 7, 2))
	v.add_child(top)
	v.add_child(UIKit.wrapped(Loc.t(bd["desc"]), 12, UIKit.MUTED, null, 0.0, 2.0))
	var targets := InventoryModel.bait_target_names(bid, 8)
	if targets != "":
		v.add_child(UIKit.wrapped(Loc.t("Works for:") + " " + targets, 12, UIKit.GOLD_BRIGHT, null, 0.0, 2.0))
	v.add_child(UIKit.wrapped(Loc.t(bd["tip"]), 11.5, UIKit.DIM, UIKit.font_italic, 0.0, 2.0))
	var btn := UIKit.button(Loc.t("SELECTED") if selected else Loc.t("SELECT"), "secondary", 12.5, 150, 38)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	if selected:
		btn.disabled = true
	else:
		btn.pressed.connect(_on_inv_select_bait_pressed.bind(bid))
		_style_gold_outline(btn)
	v.add_child(btn)
	card.add_child(v)
	return card


func _on_inv_select_bait_pressed(bait_id: String) -> void:
	_click()
	if game != null and game._select_bait(bait_id):
		open_overlay("inventory")


func _make_bonus_card(cap: String, value: String, sub: String, icon_name: String) -> PanelContainer:
	var p := PanelContainer.new()
	var st := UIKit.panel_style(Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.065), 1, 14, false)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", st)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UIKit.hbox(10)
	var ic := UIKit.icon(icon_name, 22, UIKit.GOLD)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIKit.spaced(cap, 10, UIKit.MUTED, 1.2))
	v.add_child(UIKit.label(value, 17, UIKit.TEXT, UIKit.font_heading))
	v.add_child(UIKit.wrapped(sub, 11.5, UIKit.DIM, null, 0.0, 2.0))
	h.add_child(v)
	p.add_child(h)
	return p


func _build_inv_gear(save: Dictionary) -> Control:
	var col := UIKit.vbox(11)
	# --- Active loadout summary --------------------------------------------
	var head := UIKit.hbox(10)
	head.add_child(UIKit.spaced(Loc.t("Current bonuses"), 15, UIKit.GOLD, 2.6))
	head.add_child(UIKit.spacer(true, false))
	col.add_child(head)
	col.add_child(UIKit.wrapped(Loc.t("The lantern, boat, pack and groundbait you toggle here change your real bonuses immediately."), 12.5, UIKit.MUTED))
	var slot_row := UIKit.hbox(10)
	for slot in ContentGear.SLOT_ORDER:
		var slot_def: Dictionary = ContentGear.SLOTS[slot]
		var active_uid: String = GameData.gear_active_id(save, str(slot))
		var val := "—"
		var sub: String = Loc.t("Slot cleared. Its bonuses are no longer active.")
		if active_uid != "":
			var gdef: Dictionary = ContentGear.GEAR[active_uid]
			val = Loc.t(gdef["name"])
			sub = Loc.t(gdef["effect"])
		slot_row.add_child(_make_bonus_card(Loc.t(slot_def["name"]), val, sub, str(slot_def["icon"])))
	col.add_child(slot_row)
	var cast_b: int = int(round((GameData.upgrade_cast_mult(save) - 1.0) * 100.0))
	var surge_b: int = int(round((1.0 - GameData.upgrade_surge_mult(save)) * 100.0))
	var glow_b: int = int(round((GameData.upgrade_lantern_mult(save) - 1.0) * 100.0))
	var luck_b: int = int(round((GameData.total_rarity_luck(save) - 1.0) * 100.0))
	var keep_b: int = int(round((GameData.upgrade_keep_mult(save) - 1.0) * 100.0))
	var wait_b: int = int(round((1.0 - GameData.upgrade_wait_mult(save)) * 100.0))
	col.add_child(UIKit.wrapped(Loc.t("Total bonuses: +%d%% cast range  ·  -%d%% surge tension  ·  +%d%% glow  ·  +%d%% rare luck  ·  +%d%% coins from keepnet  ·  -%d%% bite wait") % [cast_b, surge_b, glow_b, luck_b, keep_b, wait_b], 12.5, UIKit.GOLD_BRIGHT, null, 0.0, 2.0))
	var lvl_txt := "%s:  %s %d / 4   ·   %s %d / 4   ·   %s %d / 4" % [
		Loc.t("Upgrade levels"),
		Loc.t("BOATS"), GameData.upgrade_level(save, "boat"),
		Loc.t("BACKPACK"), GameData.upgrade_level(save, "backpack"),
		Loc.t("LANTERN"), GameData.upgrade_level(save, "lantern"),
	]
	col.add_child(UIKit.label(lvl_txt, 12.5, UIKit.MUTED, UIKit.font_bold))
	col.add_child(UIKit.divider(Color(1, 1, 1, 0.07)))
	# --- Owned gear per slot ------------------------------------------------
	for slot in ContentGear.SLOT_ORDER:
		var slot_def2: Dictionary = ContentGear.SLOTS[slot]
		var owned_ids: Array = InventoryModel.owned_gear_for_slot(save, str(slot))
		var sh := UIKit.hbox(10)
		sh.add_child(UIKit.spaced(Loc.t(slot_def2["name"]).to_upper(), 13.5, UIKit.GOLD, 2.2))
		sh.add_child(UIKit.spacer(true, false))
		sh.add_child(UIKit.label(Loc.t("%d / %d owned") % [owned_ids.size(), _gear_count_for_slot(str(slot))], 12, UIKit.MUTED))
		col.add_child(sh)
		for uid in owned_ids:
			col.add_child(_make_gear_card(str(uid), save, str(slot)))
	return _shop_scroll(col)


func _gear_count_for_slot(slot: String) -> int:
	var n := 0
	for uid in ContentGear.GEAR.keys():
		if str(ContentGear.GEAR[uid]["slot"]) == slot:
			n += 1
	return n


func _make_gear_card(uid: String, save: Dictionary, slot: String) -> PanelContainer:
	var def: Dictionary = ContentGear.GEAR[uid]
	var active: bool = GameData.gear_active_id(save, slot) == uid
	var col: Color = def["color"]
	var card := PanelContainer.new()
	var border := UIKit.GOLD if active else Color(1, 1, 1, 0.07)
	var st := UIKit.panel_style(Color(0.96, 0.77, 0.42, 0.06) if active else Color(1, 1, 1, 0.038), border, 1, 14, false)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", st)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UIKit.hbox(12)
	var icon_box := PanelContainer.new()
	var ist := UIKit.flat_style(Color(col).darkened(0.72), 12, Color(col).darkened(0.25), 1)
	ist.content_margin_left = 8
	ist.content_margin_right = 8
	ist.content_margin_top = 8
	ist.content_margin_bottom = 8
	icon_box.add_theme_stylebox_override("panel", ist)
	icon_box.custom_minimum_size = Vector2(50, 50)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_child(UIKit.icon(str(def["icon"]), 30, col))
	h.add_child(icon_box)
	var v := UIKit.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nh := UIKit.hbox(8)
	nh.add_child(UIKit.label(Loc.t(def["name"]), 19, UIKit.TEXT, UIKit.font_heading))
	nh.add_child(UIKit.badge(Loc.t(def["tag"]).to_upper(), col, Color(col.r, col.g, col.b, 0.13), 10, 7, 2))
	if active:
		nh.add_child(UIKit.badge(Loc.t("ACTIVE"), UIKit.GOLD, Color(0.96, 0.77, 0.42, 0.14), 10, 7, 2))
	v.add_child(nh)
	v.add_child(UIKit.wrapped(Loc.t(def["desc"]), 12.5, UIKit.MUTED, null, 0.0, 2.0))
	v.add_child(UIKit.label(Loc.t(def["effect"]), 12.5, UIKit.GOLD_BRIGHT, UIKit.font_bold))
	h.add_child(v)
	var btn := UIKit.button(Loc.t("DEACTIVATE") if active else Loc.t("ACTIVATE"), "secondary", 12.5, 150, 42)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(_on_toggle_gear_pressed.bind(uid))
	if not active:
		_style_gold_outline(btn)
	h.add_child(btn)
	card.add_child(h)
	return card


func _on_toggle_gear_pressed(uid: String) -> void:
	_click()
	if game != null:
		game.toggle_gear(uid)


func _on_buy_gear_pressed(uid: String) -> void:
	_click()
	if game != null:
		game.buy_gear(uid)


func _build_inv_keepnet(save: Dictionary) -> Control:
	var col := UIKit.vbox(10)
	var net: Array = InventoryModel.keepnet(save)
	var total: int = InventoryModel.keepnet_total(save)
	var head := UIKit.hbox(10)
	head.add_child(UIKit.spaced(Loc.t("KEEPNET (CAUGHT FISH)"), 15, UIKit.GOLD, 2.4))
	head.add_child(UIKit.spacer(true, false))
	head.add_child(UIKit.label(Loc.t("Keepnet value: %d coins") % total, 13, UIKit.GOLD_BRIGHT, UIKit.font_bold))
	col.add_child(head)
	var sell_all := UIKit.button(Loc.t("SELL ALL  ·  +%d") % total, "secondary", 13, 230, 42)
	sell_all.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if net.is_empty():
		sell_all.disabled = true
	else:
		sell_all.pressed.connect(_on_sell_all_pressed)
		_style_gold_outline(sell_all)
	col.add_child(sell_all)
	if net.is_empty():
		var empty_p := PanelContainer.new()
		var est := UIKit.panel_style(Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.06), 1, 16, false)
		est.content_margin_left = 22
		est.content_margin_right = 22
		est.content_margin_top = 26
		est.content_margin_bottom = 26
		empty_p.add_theme_stylebox_override("panel", est)
		empty_p.add_child(UIKit.wrapped(Loc.t("No fish in the keepnet yet. Keep a catch to store it here until you sell it."), 14, UIKit.MUTED, null, 0.0, 3.0))
		col.add_child(empty_p)
		return _shop_scroll(col)
	for i in range(net.size()):
		col.add_child(_make_keepnet_card(i, net[i], save))
	return _shop_scroll(col)


func _make_keepnet_card(index: int, entry: Dictionary, save: Dictionary) -> PanelContainer:
	var sid: String = str(entry.get("species", "perch"))
	var sp: Dictionary = GameData.SPECIES.get(sid, {})
	var rar: Dictionary = GameData.RARITIES.get(str(sp.get("rarity", "common")), GameData.RARITIES["common"])
	var rcol: Color = rar["color"]
	var price: int = InventoryModel.sale_price(save, entry)
	var card := PanelContainer.new()
	var st := UIKit.panel_style(Color(rcol.r, rcol.g, rcol.b, 0.045), Color(rcol.r, rcol.g, rcol.b, 0.28), 1, 14, false)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 9
	st.content_margin_bottom = 9
	card.add_theme_stylebox_override("panel", st)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UIKit.hbox(12)
	var icon_box := PanelContainer.new()
	var ist := UIKit.flat_style(Color(rcol).darkened(0.72), 12, Color(rcol).darkened(0.25), 1)
	ist.content_margin_left = 8
	ist.content_margin_right = 8
	ist.content_margin_top = 8
	ist.content_margin_bottom = 8
	icon_box.add_theme_stylebox_override("panel", ist)
	icon_box.custom_minimum_size = Vector2(48, 48)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_child(UIGlyph.new("fish", rcol, 28.0))
	h.add_child(icon_box)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nh := UIKit.hbox(8)
	nh.add_child(UIKit.label(Loc.t(sp.get("name", sid)), 18, UIKit.TEXT, UIKit.font_heading))
	nh.add_child(UIKit.badge(Loc.t(rar["name"]).to_upper(), rcol, Color(rcol.r, rcol.g, rcol.b, 0.13), 9.5, 7, 2))
	v.add_child(nh)
	v.add_child(UIKit.label("%s  ·  %.0f cm" % [GameData.fish_size_label(float(entry.get("kg", 0.0))), float(entry.get("cm", 0.0))], 12.5, UIKit.MUTED))
	h.add_child(v)
	var price_lbl := UIKit.label(Loc.t("%d coins") % price, 16, UIKit.GOLD_BRIGHT, UIKit.font_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	price_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(price_lbl)
	var btn := UIKit.button(Loc.t("SELL  ·  +%d") % price, "secondary", 12.5, 150, 38)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(_on_sell_keepnet_pressed.bind(index))
	_style_gold_outline(btn)
	h.add_child(btn)
	card.add_child(h)
	return card


func _on_sell_keepnet_pressed(index: int) -> void:
	_click()
	if game != null:
		game.sell_keepnet(index)


func _on_sell_all_pressed() -> void:
	_click()
	if game != null:
		game.sell_keepnet(-1)


func _make_rod_card(rid: String, save: Dictionary) -> PanelContainer:
	var rod: Dictionary = GameData.RODS[rid]
	var owned: bool = rid in save["rods"]
	var equipped: bool = str(save["rod"]) == rid
	var price: int = int(rod["price"])
	var card := PanelContainer.new()
	var border := UIKit.GOLD if equipped else Color(1, 1, 1, 0.07)
	var st := UIKit.panel_style(Color(1, 1, 1, 0.038) if not equipped else Color(0.96, 0.77, 0.42, 0.07), border, 1, 14, false)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 11
	st.content_margin_bottom = 11
	card.add_theme_stylebox_override("panel", st)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UIKit.hbox(12)
	# Icon square
	var icon_box := PanelContainer.new()
	var ist := UIKit.flat_style(Color(rod["accent"]).darkened(0.72), 12, Color(rod["accent"]).darkened(0.25), 1)
	ist.content_margin_left = 8
	ist.content_margin_right = 8
	ist.content_margin_top = 8
	ist.content_margin_bottom = 8
	icon_box.add_theme_stylebox_override("panel", ist)
	icon_box.custom_minimum_size = Vector2(50, 50)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_child(UIKit.icon("rod", 30, rod["accent"]))
	h.add_child(icon_box)
	var v := UIKit.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nh := UIKit.hbox(8)
	nh.add_child(UIKit.label(Loc.t(rod["name"]), 19, UIKit.TEXT, UIKit.font_heading))
	var rar: Dictionary = _rod_rarity(rod)
	var rbadge := UIKit.badge(Loc.t(rar["name"]).to_upper(), rar["color"], Color(rar["color"].r, rar["color"].g, rar["color"].b, 0.13), 10, 7, 2)
	nh.add_child(rbadge)
	var tag := UIKit.badge(Loc.t(rod["tag"]).to_upper(), rod["accent"], Color(rod["accent"]).darkened(0.75), 10, 7, 2)
	nh.add_child(tag)
	v.add_child(nh)
	v.add_child(UIKit.wrapped(Loc.t(rod["desc"]), 12.5, UIKit.MUTED, null, 0.0, 2.0))
	var stats := UIKit.hbox(14)
	for item in [["POWER", float(rod["power"])], ["REEL", float(rod["reel"])], ["CAST", float(rod["cast"])], ["LINE", float(rod.get("line", 1.0))], ["LUCK", float(rod.get("luck", 1.0))]]:
		var sh := UIKit.hbox(4)
		sh.add_child(UIKit.label(Loc.t(item[0]), 10.5, UIKit.DIM, UIKit.spaced_font(UIKit.font_bold, 1.2)))
		sh.add_child(UIKit.label("%.2f" % float(item[1]), 12.5, UIKit.GOLD_BRIGHT if float(item[1]) > 1.0 else UIKit.TEXT, UIKit.font_bold))
		stats.add_child(sh)
	v.add_child(stats)
	h.add_child(v)
	var btn := UIKit.button(Loc.t("EQUIPPED"), "secondary", 12.5, 118, 42)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if equipped:
		btn.disabled = true
	elif owned:
		btn.text = Loc.t("EQUIP")
		btn.pressed.connect(_on_equip_rod_pressed.bind(rid))
	else:
		btn.text = Loc.t("BUY  %d") % price
		btn.add_theme_font_size_override("font_size", 13)
		if price <= int(save["coins"]):
			btn.pressed.connect(_on_buy_rod_pressed.bind(rid))
			btn.add_theme_stylebox_override("normal", _outline_btn_style(Color(0.96, 0.77, 0.42, 0.07), Color(0.96, 0.77, 0.42, 0.5)))
			btn.add_theme_stylebox_override("hover", _outline_btn_style(Color(0.96, 0.77, 0.42, 0.18), Color(1, 0.86, 0.56, 0.9)))
			btn.add_theme_stylebox_override("pressed", _outline_btn_style(Color(0.96, 0.77, 0.42, 0.05), Color(0.96, 0.77, 0.42, 0.5)))
			btn.add_theme_color_override("font_color", UIKit.GOLD_BRIGHT)
			btn.add_theme_color_override("font_hover_color", Color.WHITE)
			btn.add_theme_color_override("font_pressed_color", UIKit.GOLD_BRIGHT)
		else:
			btn.disabled = true
	h.add_child(btn)
	card.add_child(h)
	return card


func _outline_btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := UIKit.flat_style(bg, 11, border, 1)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


func _make_bait_card(bid: String, save: Dictionary) -> PanelContainer:
	var bd: Dictionary = GameData.BAITS[bid]
	var infinite: bool = bool(bd["infinite"])
	var stock: int = 999 if infinite else int(save["baits"].get(bid, 0))
	var price: int = int(bd["price"])
	var coins := int(save["coins"])
	var selected: bool = str(save["bait"]) == bid
	var card := PanelContainer.new()
	var st := UIKit.panel_style(Color(1, 1, 1, 0.038) if not selected else Color(0.96, 0.77, 0.42, 0.055), Color(0.96, 0.77, 0.42, 0.4) if selected else Color(1, 1, 1, 0.07), 1, 14, false)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 11
	st.content_margin_bottom = 11
	card.add_theme_stylebox_override("panel", st)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(280, 174)
	var v := UIKit.vbox(6)
	var top := UIKit.hbox(11)
	var icon_box := PanelContainer.new()
	var ist := UIKit.flat_style(Color(bd["color"]).darkened(0.72), 12, Color(bd["color"]).darkened(0.3), 1)
	ist.content_margin_left = 7
	ist.content_margin_right = 7
	ist.content_margin_top = 7
	ist.content_margin_bottom = 7
	icon_box.add_theme_stylebox_override("panel", ist)
	icon_box.custom_minimum_size = Vector2(46, 46)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var g := UIGlyph.new(bd["glyph"], bd["color"], 30.0)
	icon_box.add_child(g)
	top.add_child(icon_box)
	var tv := UIKit.vbox(1)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UIKit.label(Loc.t(bd["name"]), 17, UIKit.TEXT, UIKit.font_bold))
	var stock_txt := Loc.t("Always in your box") if infinite else Loc.t("In tackle box: %d") % stock
	tv.add_child(UIKit.label(stock_txt, 12, UIKit.GREEN if (infinite or stock > 0) else UIKit.RED, UIKit.font_bold))
	top.add_child(tv)
	if selected:
		top.add_child(UIKit.badge(Loc.t("SELECTED"), UIKit.GOLD, Color(0.96, 0.77, 0.42, 0.12), 9.5, 7, 2))
	v.add_child(top)
	var desc := UIKit.wrapped(Loc.t(bd["desc"]), 12, UIKit.MUTED, null, 0.0, 2.0)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(desc)
	var btns := UIKit.hbox(8)
	if infinite:
		var inf_lbl := UIKit.label(Loc.t("UNLIMITED  ·  FREE"), 12, UIKit.GREEN, UIKit.spaced_font(UIKit.font_bold, 1.1))
		inf_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btns.add_child(inf_lbl)
	else:
		for qty_v in [1, 5]:
			var qty: int = qty_v
			var cost: int = price * qty
			var b := UIKit.button(Loc.t("BUY %d  ·  %d") % [qty, cost], "secondary", 11.5, 0, 36)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if coins >= cost:
				b.pressed.connect(_on_buy_bait_pressed.bind(bid, qty))
			else:
				b.disabled = true
			btns.add_child(b)
	v.add_child(btns)
	card.add_child(v)
	return card


func _on_buy_rod_pressed(rod_id: String) -> void:
	_click()
	if game != null:
		game.buy_rod(rod_id)


func _on_equip_rod_pressed(rod_id: String) -> void:
	_click()
	if game != null:
		game.equip_rod(rod_id)


func _on_buy_bait_pressed(bait_id: String, qty: int) -> void:
	_click()
	if game != null:
		game.buy_bait(bait_id, qty)


# =============================================================================
# Travel map
# =============================================================================

func _build_travel() -> Control:
	overlay_panel.custom_minimum_size = Vector2(1360, 840)
	var v := UIKit.vbox(16)
	v.custom_minimum_size = Vector2(1300, 780)
	v.add_child(_overlay_header(Loc.t("TRAVEL MAP"), Loc.t("Ten shores, ten moods of night. Choose where to cast your line."), false))
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var cards := GridContainer.new()
	cards.columns = 2
	cards.add_theme_constant_override("h_separation", 16)
	cards.add_theme_constant_override("v_separation", 16)
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.custom_minimum_size = Vector2(1240, 0)
	sc.add_child(cards)
	var current: String = str(game.save["location"])
	for lid in GameData.LOCATION_ORDER:
		cards.add_child(_make_location_card(lid, current))
	return v


func _make_location_card(lid: String, current: String) -> PanelContainer:
	var loc: Dictionary = GameData.LOCATIONS[lid]
	var accent: Color = loc["accent"]
	var here := lid == current
	var card := PanelContainer.new()
	var st := UIKit.panel_style(Color(1, 1, 1, 0.035) if not here else Color(accent.r, accent.g, accent.b, 0.055), Color(accent.r, accent.g, accent.b, 0.6) if here else Color(1, 1, 1, 0.075), 1, 18, false)
	st.content_margin_left = 16
	st.content_margin_right = 16
	st.content_margin_top = 16
	st.content_margin_bottom = 16
	card.add_theme_stylebox_override("panel", st)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(560, 0)
	var v := UIKit.vbox(9)
	# Illustration in a rounded frame
	var art_frame := PanelContainer.new()
	var af_st := UIKit.flat_style(Color(0, 0, 0, 0.3), 12, Color(1, 1, 1, 0.08), 1)
	af_st.content_margin_left = 0
	af_st.content_margin_right = 0
	af_st.content_margin_top = 0
	af_st.content_margin_bottom = 0
	art_frame.add_theme_stylebox_override("panel", af_st)
	art_frame.clip_contents = true
	var art := UILocationArt.new(lid)
	art.custom_minimum_size = Vector2(360, 200)
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art_frame.add_child(art)
	v.add_child(art_frame)
	var name_row := UIKit.hbox(8)
	name_row.add_child(UIKit.label(Loc.t(loc["name"]), 30, UIKit.TEXT, UIKit.font_heading))
	name_row.add_child(UIKit.spacer(true, false))
	if here:
		var b := UIKit.badge(Loc.t("YOU ARE HERE"), UIKit.BG, accent, 10.5)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name_row.add_child(b)
	v.add_child(name_row)
	var w_row := UIKit.hbox(7)
	w_row.add_child(UIKit.icon("weather_" + str(loc["weather_key"]), 16, accent))
	w_row.add_child(UIKit.label("%s  ·  %s" % [Loc.t(loc["weather"]), loc["temp"]], 12.5, accent, UIKit.spaced_font(UIKit.font_bold, 1.0)))
	v.add_child(w_row)
	v.add_child(UIKit.label(Loc.t(loc["tagline"]), 15, Color(0.88, 0.92, 0.96, 0.92), UIKit.font_italic))
	v.add_child(UIKit.divider(Color(1, 1, 1, 0.07)))
	v.add_child(UIKit.wrapped(Loc.t(loc["desc"]), 14, UIKit.MUTED, null, 0.0, 4.0))
	var hint_p := PanelContainer.new()
	var hst := UIKit.flat_style(Color(accent.r, accent.g, accent.b, 0.06), 11, Color(accent.r, accent.g, accent.b, 0.18), 1)
	hst.content_margin_left = 12
	hst.content_margin_right = 12
	hst.content_margin_top = 8
	hst.content_margin_bottom = 8
	hint_p.add_theme_stylebox_override("panel", hst)
	var hv := UIKit.vbox(2)
	hv.add_child(UIKit.spaced(Loc.t("FISH OF NOTE"), 10.5, accent, 1.5))
	hv.add_child(UIKit.wrapped(Loc.t(loc["fish_hint"]), 13, Color(0.88, 0.92, 0.95, 0.92)))
	hint_p.add_child(hv)
	v.add_child(hint_p)
	v.add_child(UIKit.spacer(false, true))
	var btn_text := Loc.t("YOU ARE HERE") if here else Loc.t("TRAVEL HERE")
	var btn := UIKit.button(btn_text, "primary" if not here else "secondary", 14.5, 0, 48)
	btn.disabled = here
	if not here:
		btn.pressed.connect(_on_travel_to_pressed.bind(lid))
	v.add_child(btn)
	card.add_child(v)
	return card


func _on_travel_to_pressed(loc_id: String) -> void:
	_click()
	if game != null:
		game.travel_to(loc_id)


# =============================================================================
# Settings
# =============================================================================

func _build_settings() -> Control:
	overlay_panel.custom_minimum_size = Vector2(900, 0)
	var save: Dictionary = game.save
	var s: Dictionary = save["settings"]
	var v := UIKit.vbox(11)
	v.custom_minimum_size = Vector2(820, 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_overlay_header(Loc.t("SETTINGS"), Loc.t("Tune the night to your liking."), false))

	# Graphics card
	var qid_now: String = str(s.get("quality", "high"))
	if not (qid_now in GameData.GRAPHIC_QUALITY_ORDER):
		qid_now = "high"
	var gfx_sec := _settings_section(Loc.t("GRAPHICS"))
	v.add_child(gfx_sec["panel"])
	var gfx_card: VBoxContainer = gfx_sec["body"]
	var gfx_row := UIKit.hbox(12)
	var gfx_lbl := UIKit.label(Loc.t("GRAPHICS QUALITY"), 15, UIKit.TEXT, UIKit.font_bold)
	gfx_lbl.custom_minimum_size.x = 170
	gfx_row.add_child(gfx_lbl)
	for qid in GameData.GRAPHIC_QUALITY_ORDER:
		var q_active: bool = qid == qid_now
		var q_btn := UIKit.button(Loc.t(str(GameData.GRAPHIC_QUALITY_LABELS[qid])).to_upper(), "primary" if q_active else "secondary", 13, 150, 40)
		if not q_active:
			q_btn.pressed.connect(_on_graphics_quality_pressed.bind(qid))
		gfx_row.add_child(q_btn)
	gfx_card.add_child(gfx_row)
	var gfx_desc := {
		"low": "Low quality: maximum FPS for weak PCs. Shadows, glow and fog are disabled, water and particles are simplified.",
		"medium": "Medium quality: balanced for mid-range PCs. Softer glow, shorter shadows and lighter water and particles.",
		"high": "High quality: full lighting, shadows, glow and water effects.",
	}
	gfx_card.add_child(UIKit.label(Loc.t(gfx_desc[qid_now]), 12.5, UIKit.DIM))

	# Audio card
	var audio_sec := _settings_section(Loc.t("AUDIO"))
	v.add_child(audio_sec["panel"])
	var audio_card: VBoxContainer = audio_sec["body"]
	audio_card.add_child(_slider_row(Loc.t("MUSIC"), float(s["music"]), "music"))
	audio_card.add_child(_slider_row(Loc.t("AMBIENCE"), float(s["ambience"]), "ambience"))
	audio_card.add_child(_slider_row(Loc.t("SOUND EFFECTS"), float(s["sfx"]), "sfx"))
	audio_card.add_child(UIKit.label(Loc.t("Ambience blends lapping water, wind, crickets and rain for each location."), 12.5, UIKit.DIM))

	# Controls card
	var controls_sec := _settings_section(Loc.t("CONTROLS"))
	var controls_card: VBoxContainer = controls_sec["body"]
	controls_card.add_child(_slider_row(Loc.t("MOUSE SENSITIVITY"), float(s["sensitivity"]), "sensitivity"))
	# Language picker
	var lang_row := UIKit.hbox(12)
	var lang_lbl := UIKit.label(Loc.t("LANGUAGE"), 15, UIKit.TEXT, UIKit.font_bold)
	lang_lbl.custom_minimum_size.x = 170
	lang_row.add_child(lang_lbl)
	for code in Loc.LANGS:
		var active: bool = code == Loc.lang
		var lang_btn := UIKit.button(str(Loc.LANG_NAMES[code]), "primary" if active else "secondary", 13, 130, 40)
		if not active:
			lang_btn.pressed.connect(_on_language_pressed.bind(code))
		lang_row.add_child(lang_btn)
	controls_card.add_child(lang_row)
	var fs_row := UIKit.hbox(12)
	var fs_lbl := UIKit.label(Loc.t("DISPLAY MODE"), 15, UIKit.TEXT, UIKit.font_bold)
	fs_lbl.custom_minimum_size.x = 170
	fs_row.add_child(fs_lbl)
	var is_fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs_btn = UIKit.button(Loc.t("FULLSCREEN: %s") % Loc.t("ON" if is_fs else "OFF"), "secondary", 13, 200, 40)
	fs_btn.pressed.connect(_on_fullscreen_pressed)
	fs_row.add_child(fs_btn)
	controls_card.add_child(fs_row)
	for line in [
		"WASD / ARROWS  —  walk around the dock     SHIFT  —  run",
		"LMB (hold)  —  charge cast, reel in, set the hook on a bite",
		"MOUSE  —  look around and aim your cast",
		"Q / 1–0  —  cycle or pick bait",
		"R  —  switch to the next owned rod     MOUSE WHEEL  —  cycle owned baits     SHIFT + WHEEL  —  cycle owned rods",
		"I  —  inventory: owned rods, baits, gear and keepnet",
		"ENTER  —  open LAN chat (in a network session)     I  —  inventory",
		"TAB  —  journal     B  —  tackle shop     M  —  travel map     I  —  inventory     ESC  —  pause",
	]:
		controls_card.add_child(UIKit.label(Loc.t(line), 12.5, UIKit.MUTED))
	v.add_child(controls_sec["panel"])

	# Progress card
	var prog_sec := _settings_section(Loc.t("PROGRESS"))
	v.add_child(prog_sec["panel"])
	var prog_card: VBoxContainer = prog_sec["body"]
	prog_card.add_child(UIKit.label(Loc.t("Erasing your save removes every fish, coin, rod and night order. This cannot be undone."), 13, UIKit.MUTED))
	erase_btn = UIKit.button(Loc.t("ERASE SAVE & START FRESH"), "danger", 13, 0, 42)
	erase_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	erase_btn.pressed.connect(_on_erase_pressed)
	prog_card.add_child(erase_btn)
	v.add_child(UIKit.spacer(false, true))
	var close_btn := UIKit.button(Loc.t("DONE"), "primary", 15, 180, 48)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(_on_close_overlay_pressed)
	v.add_child(close_btn)
	# The settings list is taller than a 900p screen — let it scroll instead of clipping.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(840, 760)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(v)
	return scroll


func _on_graphics_quality_pressed(qid: String) -> void:
	_click()
	if game != null:
		game.set_graphics_quality(qid)
	if current_overlay == "settings":
		open_overlay("settings")


var fs_btn: Button
var erase_btn: Button


func _settings_section(title: String) -> Dictionary:
	var p := PanelContainer.new()
	var st := UIKit.panel_style(Color(1, 1, 1, 0.034), Color(1, 1, 1, 0.065), 1, 14, false)
	st.content_margin_left = 18
	st.content_margin_right = 18
	st.content_margin_top = 10
	st.content_margin_bottom = 11
	p.add_theme_stylebox_override("panel", st)
	var inner := UIKit.vbox(7)
	inner.add_child(UIKit.spaced(title, 12, UIKit.GOLD, 2.4))
	p.add_child(inner)
	return {"panel": p, "body": inner}


func _on_fullscreen_pressed() -> void:
	_click()
	if game != null:
		game.toggle_fullscreen()
	if fs_btn != null and is_instance_valid(fs_btn):
		var is_fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		fs_btn.text = Loc.t("FULLSCREEN: %s") % Loc.t("ON" if is_fs else "OFF")


func _on_erase_pressed() -> void:
	_click()
	if erase_btn == null or not is_instance_valid(erase_btn):
		return
	if not _erase_armed:
		_erase_armed = true
		erase_btn.text = Loc.t("CLICK AGAIN TO ERASE EVERYTHING")
		get_tree().create_timer(3.2).timeout.connect(_disarm_erase)
	else:
		_erase_armed = false
		if game != null:
			game.reset_progress()


func _disarm_erase() -> void:
	if _erase_armed and current_overlay == "settings" and erase_btn != null and is_instance_valid(erase_btn):
		_erase_armed = false
		erase_btn.text = Loc.t("ERASE SAVE & START FRESH")


# =============================================================================
# Pause
# =============================================================================

func _build_pause() -> Control:
	overlay_panel.custom_minimum_size = Vector2(560, 0)
	var v := UIKit.vbox(12)
	v.custom_minimum_size = Vector2(500, 0)
	var head := UIKit.vbox(2)
	head.add_child(UIKit.label(Loc.t("PAUSED"), 40, UIKit.TEXT, UIKit.font_heading))
	var sl: Dictionary = game.save
	head.add_child(UIKit.label("%s  ·  %s  ·  %s" % [Loc.t(GameData.LOCATIONS[sl["location"]]["name"]), game.get_time_string(), Loc.t(GameData.LOCATIONS[sl["location"]]["weather"])], 14, UIKit.MUTED))
	v.add_child(head)
	v.add_child(UIKit.divider(Color(1, 1, 1, 0.08)))
	var resume := UIKit.button(Loc.t("RESUME FISHING"), "primary", 16, 0, 52)
	resume.pressed.connect(_on_resume_pressed)
	v.add_child(resume)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for item in [["JOURNAL", "journal", "book"], ["TACKLE SHOP", "shop", "shop"], ["TRAVEL MAP", "travel", "map"], ["SETTINGS", "settings", "settings"]]:
		var b := UIKit.button(Loc.t(item[0]), "secondary", 14, 245, 48)
		b.pressed.connect(_on_pause_sub_pressed.bind(str(item[1])))
		grid.add_child(b)
	v.add_child(grid)
	var b_net := UIKit.button(Loc.t("NETWORK GAME (LAN)"), "gold-outline", 14, 0, 46)
	b_net.pressed.connect(_on_pause_sub_pressed.bind("network"))
	v.add_child(b_net)
	v.add_child(UIKit.divider(Color(1, 1, 1, 0.07)))
	var b_menu := UIKit.button(Loc.t("SAVE & RETURN TO MAIN MENU"), "ghost", 13.5, 0, 44)
	b_menu.pressed.connect(_on_main_menu_pressed)
	v.add_child(b_menu)
	var b_quit := UIKit.button(Loc.t("QUIT TO DESKTOP"), "ghost", 13.5, 0, 40)
	b_quit.pressed.connect(_on_quit_pressed)
	v.add_child(b_quit)
	return v


func _on_resume_pressed() -> void:
	_click()
	close_overlay()


func _on_pause_sub_pressed(which: String) -> void:
	_click()
	open_overlay(which)


func _on_main_menu_pressed() -> void:
	_click()
	if game != null:
		game.return_to_menu()


# =============================================================================
# Catch showcase
# =============================================================================

func _build_catch_framework() -> void:
	catch_root = Control.new()
	catch_root.name = "CatchShowcase"
	catch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	catch_root.visible = false
	root.add_child(catch_root)
	_full_rect(catch_root)
	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.022, 0.05, 0.8)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	catch_root.add_child(dim)
	_full_rect(dim)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	catch_root.add_child(center)
	_full_rect(center)
	catch_panel = PanelContainer.new()
	center.add_child(catch_panel)


func clear_toasts() -> void:
	if toast_box == null:
		return
	for child in toast_box.get_children():
		toast_box.remove_child(child)
		child.queue_free()


func show_catch(info: Dictionary, meta: Dictionary) -> void:
	# info: catch info; meta: {is_new, is_record, prev_best}
	clear_toasts()
	var sid: String = info["species"]
	var sp: Dictionary = GameData.SPECIES[sid]
	var rarity: Dictionary = GameData.RARITIES[sp["rarity"]]
	var rcol: Color = rarity["color"]
	var rank := GameData.rarity_rank(sp["rarity"])

	# Light fade from black if landing faded us in.
	_clear_container(catch_panel)
	var st := UIKit.panel_style(Color(0.038, 0.062, 0.105, 0.99), Color(rcol.r, rcol.g, rcol.b, 0.55), 2, 24, true, 0)
	catch_panel.add_theme_stylebox_override("panel", st)
	catch_panel.custom_minimum_size = Vector2(1240, 690)

	var row := UIKit.hbox(0)
	row.custom_minimum_size = Vector2(1240, 690)

	# ----- Left: living fish portrait -------------------------------------
	var left := Control.new()
	left.custom_minimum_size = Vector2(510, 690)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var glow := TextureRect.new()
	glow.texture = UIKit.linear_gradient(
		[Color(rcol.r, rcol.g, rcol.b, 0.35), Color(rcol.r, rcol.g, rcol.b, 0.12), Color(0, 0, 0, 0)],
		[0.0, 0.5, 1.0], Vector2(0.5, 0.48), Vector2(1.0, 0.5), 160, 160, true)
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(glow)
	_full_rect(glow)
	var left_margin := UIKit.margin(24, 22, 14, 22)
	left.add_child(left_margin)
	_full_rect(left_margin)
	var left_v := UIKit.vbox(6)
	left_margin.add_child(left_v)
	# Badges row
	var badges := UIKit.hbox(8)
	badges.add_child(UIKit.badge(Loc.t(rarity["name"]).to_upper(), Color("07101C"), rcol, 11.5, 11, 4))
	if bool(meta.get("is_new", false)):
		badges.add_child(UIKit.badge(Loc.t("NEW SPECIES"), UIKit.BG, UIKit.GOLD_BRIGHT, 11.5, 11, 4))
	if bool(meta.get("is_record", false)):
		badges.add_child(UIKit.badge(Loc.t("NEW RECORD"), UIKit.BG, UIKit.CYAN, 11.5, 11, 4))
	left_v.add_child(badges)
	# Preview
	catch_preview = FishPreview.new()
	catch_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	catch_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	catch_preview.custom_minimum_size = Vector2(460, 380)
	left_v.add_child(catch_preview)
	catch_preview.call_deferred("show_fish", sid)
	# Stars & caption
	var star_row := UIKit.hbox(5)
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var stars := int(info["stars"])
	for i in range(5):
		star_row.add_child(UIKit.icon("star", 22, UIKit.GOLD if i < stars else Color(1, 1, 1, 0.13)))
	left_v.add_child(star_row)
	var size_cap := Loc.t("LEGENDARY CATCH") if rank >= 5 else (Loc.t("TROPHY SIZE") if stars >= 5 else (Loc.t("HEALTHY SPECIMEN") if stars >= 3 else Loc.t("A NICE CATCH")))
	var cap_lbl := UIKit.spaced(size_cap, 11.5, rcol, 2.2, UIKit.font_caps)
	cap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_v.add_child(cap_lbl)

	# Divider
	var vdiv := UIKit.color_rect(Color(1, 1, 1, 0.08), Vector2(1, 1))
	vdiv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(vdiv)

	# ----- Right: details ---------------------------------------------------
	var right_m := UIKit.margin(38, 34, 40, 30)
	right_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(right_m)
	var rv := UIKit.vbox(8)
	right_m.add_child(rv)
	var eyebrow_txt := Loc.t("CATCH OF THE NIGHT")
	if rank >= 5:
		eyebrow_txt = Loc.t("A LEGEND RISES FROM THE DEEP")
	elif bool(meta.get("is_new", false)):
		eyebrow_txt = Loc.t("NEW SPECIES DISCOVERED")
	elif rank >= 4:
		eyebrow_txt = Loc.t("AN EPIC ENCOUNTER")
	rv.add_child(UIKit.spaced(eyebrow_txt, 13, rcol, 3.0))
	rv.add_child(UIKit.label(Loc.t(sp["name"]), 52, Color("F7F1E4"), UIKit.font_heading))
	rv.add_child(UIKit.label(str(sp["latin"]), 16.5, UIKit.MUTED, UIKit.font_italic))
	var loc_name: String = Loc.t(GameData.LOCATIONS[info["location"]]["name"]) if GameData.LOCATIONS.has(info["location"]) else ""
	var bait_name: String = Loc.t(GameData.BAITS[info["bait"]]["name"]) if GameData.BAITS.has(info["bait"]) else ""
	var meta_row := UIKit.hbox(16)
	if loc_name != "":
		var lh := UIKit.hbox(5)
		lh.add_child(UIKit.icon("map", 14, UIKit.GOLD))
		lh.add_child(UIKit.label(loc_name, 12.5, UIKit.MUTED))
		meta_row.add_child(lh)
	if bait_name != "":
		var bh := UIKit.hbox(5)
		bh.add_child(UIKit.icon("anchor", 14, UIKit.GOLD))
		bh.add_child(UIKit.label(Loc.t("Caught on %s") % bait_name, 12.5, UIKit.MUTED))
		meta_row.add_child(bh)
	if game != null:
		var th := UIKit.hbox(5)
		th.add_child(UIKit.icon("clock", 14, UIKit.GOLD))
		th.add_child(UIKit.label(game.get_time_string(), 12.5, UIKit.MUTED))
		meta_row.add_child(th)
	rv.add_child(meta_row)
	rv.add_child(UIKit.spacer(false, false, Vector2(0, 2)))
	rv.add_child(UIKit.divider(Color(1, 1, 1, 0.08)))
	# Metrics row
	var metrics := UIKit.hbox(30)
	var w_block := UIKit.vbox(0)
	w_block.add_child(UIKit.spaced(Loc.t("WEIGHT"), 11, UIKit.DIM, 2))
	var w_val := UIKit.label(GameData.fish_size_label(float(info["kg"])), 42, UIKit.GOLD_BRIGHT, UIKit.font_heading)
	w_block.add_child(w_val)
	if bool(meta.get("is_record", false)) and float(meta.get("prev_best", 0.0)) > 0.0:
		var pb := Loc.t("Previous best: %s") % GameData.fish_size_label(float(meta["prev_best"]))
		w_block.add_child(UIKit.label(pb, 12.5, UIKit.CYAN, UIKit.font_italic))
	metrics.add_child(w_block)
	var l_block := UIKit.vbox(0)
	l_block.add_child(UIKit.spaced(Loc.t("LENGTH"), 11, UIKit.DIM, 2))
	l_block.add_child(UIKit.label("%.0f cm" % float(info["cm"]), 32, UIKit.TEXT, UIKit.font_heading))
	metrics.add_child(l_block)
	var s_block := UIKit.vbox(0)
	s_block.add_child(UIKit.spaced(Loc.t("FIGHT"), 11, UIKit.DIM, 2))
	s_block.add_child(UIKit.label("%d / 5" % clampi(int(round(float(sp["fight"]) * 2.4)), 1, 5), 26, rcol.lightened(0.2), UIKit.font_heading))
	metrics.add_child(s_block)
	rv.add_child(metrics)
	rv.add_child(UIKit.wrapped(Loc.t(sp["desc"]), 15.5, Color(0.87, 0.91, 0.95, 0.95), null, 0.0, 5.0))
	# Reward row
	var reward := PanelContainer.new()
	var rst := UIKit.flat_style(Color(1, 1, 1, 0.04), 14, Color(1, 1, 1, 0.065), 1)
	rst.content_margin_left = 18
	rst.content_margin_right = 18
	rst.content_margin_top = 11
	rst.content_margin_bottom = 11
	reward.add_theme_stylebox_override("panel", rst)
	var rh := UIKit.hbox(18)
	var keep_coins := int(info["coins"])
	var rel_coins := int(round(keep_coins * 1.25))
	var keep_xp := int(info["xp"])
	var rel_xp := int(round(keep_xp * 1.25))
	rh.add_child(UIKit.icon("coin", 22, UIKit.GOLD))
	var cv := UIKit.vbox(0)
	cv.add_child(UIKit.spaced(Loc.t("MARKET PRICE"), 10, UIKit.DIM, 1.6))
	cv.add_child(UIKit.label(Loc.t("%d coins") % keep_coins, 20, UIKit.GOLD_BRIGHT, UIKit.font_bold))
	rh.add_child(cv)
	var sep1 := UIKit.color_rect(Color(1, 1, 1, 0.09), Vector2(1, 36))
	sep1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rh.add_child(sep1)
	var xv := UIKit.vbox(0)
	xv.add_child(UIKit.spaced(Loc.t("EXPERIENCE"), 10, UIKit.DIM, 1.6))
	xv.add_child(UIKit.label(Loc.t("+%d XP") % keep_xp, 20, UIKit.CYAN, UIKit.font_bold))
	rh.add_child(xv)
	rh.add_child(UIKit.spacer(true, false))
	var note := UIKit.label(Loc.t("Keep it in the keepnet, or release it for +25% coins and XP."), 12.5, UIKit.MUTED)
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rh.add_child(note)
	reward.add_child(rh)
	rv.add_child(reward)
	# Angler's note
	var tip_p := PanelContainer.new()
	var tip_st := UIKit.flat_style(Color(0.96, 0.77, 0.42, 0.05), 12, Color(0.96, 0.77, 0.42, 0.16), 1)
	tip_st.content_margin_left = 14
	tip_st.content_margin_right = 14
	tip_st.content_margin_top = 9
	tip_st.content_margin_bottom = 9
	tip_p.add_theme_stylebox_override("panel", tip_st)
	tip_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tip_h := UIKit.hbox(10)
	tip_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip_h.add_child(UIKit.icon("sparkle", 17, UIKit.GOLD))
	var tip_v := UIKit.vbox(1)
	tip_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip_v.add_child(UIKit.spaced(Loc.t("ANGLER'S NOTE"), 10.5, UIKit.GOLD, 1.5))
	tip_v.add_child(UIKit.wrapped(Loc.t(sp["hint"]), 13.2, Color(0.88, 0.92, 0.95, 0.92), null, 0.0, 2.0))
	tip_h.add_child(tip_v)
	tip_p.add_child(tip_h)
	rv.add_child(tip_p)
	rv.add_child(UIKit.spacer(false, true))
	# Action buttons
	var actions := UIKit.hbox(12)
	var keep_btn := UIKit.button(Loc.t("KEEP FISH"), "primary", 16, 0, 56)
	keep_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keep_btn.pressed.connect(_on_keep_pressed)
	actions.add_child(keep_btn)
	var release_btn := UIKit.button(Loc.t("RELEASE  ·  +%d COINS  ·  +%d XP") % [rel_coins, rel_xp], "gold-outline", 13.5, 0, 56)
	release_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	release_btn.pressed.connect(_on_release_pressed)
	actions.add_child(release_btn)
	rv.add_child(actions)
	var key_hint := UIKit.label(Loc.t("ENTER — keep fish      ·      BACKSPACE — release"), 12, UIKit.DIM, UIKit.font_body, HORIZONTAL_ALIGNMENT_CENTER)
	rv.add_child(key_hint)

	catch_panel.add_child(row)
	catch_root.visible = true
	catch_layer_visible = true
	catch_root.modulate = Color(1, 1, 1, 0)
	overlay_anim = create_tween()
	overlay_anim.tween_property(catch_root, "modulate", Color(1, 1, 1, 1), 0.3)


func hide_catch() -> void:
	if catch_preview != null and is_instance_valid(catch_preview):
		catch_preview.clear_fish()
	catch_preview = null
	catch_root.visible = false
	catch_layer_visible = false
	_clear_container(catch_panel)


func _on_keep_pressed() -> void:
	_click()
	if game != null:
		game.resolve_catch(true)


func _on_release_pressed() -> void:
	_click()
	if game != null:
		game.resolve_catch(false)


# =============================================================================
# Fade & toasts
# =============================================================================

func _build_fade_and_toasts() -> void:
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0.008, 0.014, 0.03, 1.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.modulate = Color(1, 1, 1, 0)
	fade_rect.visible = false
	root.add_child(fade_rect)
	_full_rect(fade_rect)

	toast_box = UIKit.vbox(8)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_box)
	toast_box.anchor_left = 0.5
	toast_box.anchor_right = 0.5
	toast_box.anchor_top = 0.0
	toast_box.anchor_bottom = 0.0
	toast_box.offset_left = -230.0
	toast_box.offset_right = 230.0
	toast_box.offset_top = 22.0
	toast_box.offset_bottom = 22.0


func fade_to(alpha: float, duration: float) -> void:
	fade_rect.visible = alpha > 0.001
	var tw := create_tween()
	tw.tween_property(fade_rect, "modulate", Color(1, 1, 1, alpha), maxf(0.01, duration))
	await tw.finished
	if alpha <= 0.001:
		fade_rect.visible = false


const TOAST_MAX_VISIBLE := 2
const TOAST_MAX_DURATION := 3.0


func show_toast(title: String, subtitle: String = "", kind: String = "info", icon_name: String = "sparkle", duration: float = TOAST_MAX_DURATION) -> void:
	if toast_box == null:
		return
	# Never stack more than two popups so the top-center stays clear of the play area.
	while toast_box.get_child_count() >= TOAST_MAX_VISIBLE:
		var old := toast_box.get_child(0)
		toast_box.remove_child(old)
		old.queue_free()
	var accent := UIKit.CYAN
	match kind:
		"reward":
			accent = UIKit.GOLD
		"success":
			accent = UIKit.GREEN
		"record":
			accent = Color("C48BFF")
		"error":
			accent = UIKit.RED
		"legend":
			accent = UIKit.GOLD_BRIGHT
	var p := PanelContainer.new()
	var st := UIKit.panel_style(Color(0.03, 0.055, 0.1, 0.94), Color(accent.r, accent.g, accent.b, 0.45), 1, 14)
	st.content_margin_left = 14
	st.content_margin_right = 16
	st.content_margin_top = 9
	st.content_margin_bottom = 9
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UIKit.hbox(11)
	var ic_box := PanelContainer.new()
	var ib_st := UIKit.flat_style(Color(accent.r, accent.g, accent.b, 0.14), 16, Color(accent.r, accent.g, accent.b, 0.35), 1)
	ib_st.content_margin_left = 7
	ib_st.content_margin_right = 7
	ib_st.content_margin_top = 7
	ib_st.content_margin_bottom = 7
	ic_box.add_theme_stylebox_override("panel", ib_st)
	ic_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic_box.add_child(UIKit.icon(icon_name, 17, accent))
	h.add_child(ic_box)
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIKit.label(title, 14.5, UIKit.TEXT, UIKit.font_bold))
	if subtitle != "":
		v.add_child(UIKit.wrapped(subtitle, 12.5, UIKit.MUTED, null, 0.0, 1.5))
	h.add_child(v)
	p.add_child(h)
	toast_box.add_child(p)
	p.modulate = Color(1, 1, 1, 0)
	var total: float = clampf(duration, 0.8, TOAST_MAX_DURATION)
	var fade_in := 0.2
	var fade_out := 0.35
	var hold: float = maxf(0.2, total - fade_in - fade_out)
	var tw := create_tween()
	tw.tween_property(p, "modulate", Color(1, 1, 1, 1), fade_in)
	tw.tween_interval(hold)
	tw.tween_property(p, "modulate", Color(1, 1, 1, 0), fade_out)
	tw.tween_callback(_remove_toast.bind(p))


func _remove_toast(p) -> void:
	if p != null and is_instance_valid(p):
		if p.get_parent() != null:
			p.get_parent().remove_child(p)
		p.queue_free()


# =============================================================================
# LAN chat & event feed (HUD bottom-left corner)
# =============================================================================

func _on_inventory_pressed() -> void:
	_click()
	if catch_layer_visible or current_overlay != "":
		return
	open_overlay("inventory")


func _build_chat_panel() -> void:
	chat_panel = PanelContainer.new()
	chat_panel.name = "LanChatPanel"
	chat_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Compact and semi-transparent; hidden completely while playing offline.
	var st := UIKit.panel_style(Color(0.03, 0.055, 0.1, 0.38), Color(1, 1, 1, 0.055), 1, 12)
	st.content_margin_left = 9
	st.content_margin_right = 9
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	chat_panel.add_theme_stylebox_override("panel", st)
	chat_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	if bottom_left_box != null:
		bottom_left_box.add_child(chat_panel)
	else:
		hud_layer.add_child(chat_panel)
	var v := UIKit.vbox(4)
	chat_panel.add_child(v)
	var head := UIKit.hbox(5)
	head.add_child(UIKit.icon("anchor", 11, UIKit.GOLD))
	head.add_child(UIKit.spaced(Loc.t("LAN CHAT & EVENTS"), 9.5, UIKit.GOLD, 1.4))
	head.add_child(UIKit.spacer(true, false))
	chat_status_label = UIKit.label("", 9.5, UIKit.MUTED, UIKit.font_bold)
	chat_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(chat_status_label)
	v.add_child(head)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 40)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(holder)
	chat_feed_box = UIKit.vbox(1)
	chat_feed_box.alignment = BoxContainer.ALIGNMENT_END
	chat_feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(chat_feed_box)
	chat_feed_box.anchor_left = 0.0
	chat_feed_box.anchor_right = 1.0
	chat_feed_box.anchor_top = 0.0
	chat_feed_box.anchor_bottom = 1.0
	chat_feed_box.offset_left = 0.0
	chat_feed_box.offset_right = 0.0
	chat_feed_box.offset_top = 0.0
	chat_feed_box.offset_bottom = 0.0
	chat_input_row = UIKit.hbox(6)
	chat_input = _make_line_edit("", Loc.t("Message the lake…"), NetManager.CHAT_MAX_LEN)
	chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_input.custom_minimum_size = Vector2(0, 26)
	chat_input.add_theme_font_size_override("font_size", 12)
	chat_input.text_submitted.connect(_on_chat_submitted)
	chat_input.focus_entered.connect(_on_chat_focus_entered)
	chat_input.focus_exited.connect(_on_chat_focus_exited)
	chat_input_row.add_child(chat_input)
	var send_btn := UIKit.button(Loc.t("SEND"), "secondary", 10.5, 58, 26)
	send_btn.pressed.connect(_on_chat_send_pressed)
	chat_input_row.add_child(send_btn)
	v.add_child(chat_input_row)
	chat_placeholder = UIKit.wrapped(Loc.t("Join a LAN room to chat with friends. Your catches are reported here."), 10.5, UIKit.DIM, null, 0.0, 1.0)
	v.add_child(chat_placeholder)
	_render_chat_feed()


func _make_line_edit(text: String, placeholder: String, max_len: int) -> LineEdit:
	var le := LineEdit.new()
	le.text = text
	le.placeholder_text = placeholder
	le.max_length = max_len
	le.custom_minimum_size = Vector2(0, 42)
	le.add_theme_font_size_override("font_size", 15)
	le.add_theme_color_override("font_color", UIKit.TEXT)
	le.add_theme_color_override("font_placeholder_color", Color(0.58, 0.67, 0.76, 0.55))
	le.add_theme_color_override("caret_color", UIKit.GOLD_BRIGHT)
	le.add_theme_color_override("selection_color", Color(0.96, 0.77, 0.42, 0.3))
	var normal := UIKit.panel_style(Color(0.02, 0.035, 0.07, 0.92), Color(1, 1, 1, 0.13), 1, 10, false, 0)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 7
	normal.content_margin_bottom = 7
	var focus := normal.duplicate() as StyleBoxFlat
	if focus != null:
		focus.border_color = Color(0.96, 0.77, 0.42, 0.8)
	var ro := normal.duplicate() as StyleBoxFlat
	if ro != null:
		ro.bg_color = Color(1, 1, 1, 0.03)
	le.add_theme_stylebox_override("normal", normal)
	le.add_theme_stylebox_override("focus", focus if focus != null else normal)
	le.add_theme_stylebox_override("read_only", ro if ro != null else normal)
	return le


func _feed_color(kind: String) -> Color:
	match kind:
		"chat":
			return UIKit.TEXT
		"event":
			return UIKit.GOLD_BRIGHT
		"system":
			return UIKit.MUTED
		"error":
			return UIKit.RED
	return UIKit.TEXT


func _make_feed_label(entry: Dictionary) -> Label:
	var l := UIKit.wrapped(str(entry.get("text", "")), 12, _feed_color(str(entry.get("kind", "system"))), null, 0.0, 1.0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _render_chat_feed() -> void:
	if chat_feed_box == null or not is_instance_valid(chat_feed_box):
		return
	for ch in chat_feed_box.get_children():
		chat_feed_box.remove_child(ch)
		ch.queue_free()
	var recent: Array = NetManager.feed
	var start: int = maxi(0, recent.size() - 5)
	for i in range(start, recent.size()):
		chat_feed_box.add_child(_make_feed_label(recent[i]))
	_refresh_chat_ui()


func _on_net_feed_added(entry: Dictionary) -> void:
	if chat_feed_box == null or not is_instance_valid(chat_feed_box):
		return
	chat_feed_box.add_child(_make_feed_label(entry))
	while chat_feed_box.get_child_count() > 5:
		var old := chat_feed_box.get_child(0)
		chat_feed_box.remove_child(old)
		old.queue_free()


func _refresh_chat_ui() -> void:
	if chat_panel != null and is_instance_valid(chat_panel):
		# Keep the lower-left corner completely clear in singleplayer.
		chat_panel.visible = NetManager.is_online()
	if chat_status_label != null and is_instance_valid(chat_status_label):
		match NetManager.mode:
			"host":
				chat_status_label.text = Loc.t("HOST  ·  PORT %d") % NetManager.last_port
			"client":
				chat_status_label.text = Loc.t("ONLINE  ·  %d / %d ANGLERS") % [NetManager.players.size(), NetManager.MAX_PLAYERS]
			"connecting":
				chat_status_label.text = Loc.t("CONNECTING…")
			_:
				chat_status_label.text = Loc.t("OFFLINE")
	if chat_input_row != null and is_instance_valid(chat_input_row):
		chat_input_row.visible = NetManager.is_online()
	if chat_placeholder != null and is_instance_valid(chat_placeholder):
		chat_placeholder.visible = not NetManager.is_online()


func _on_net_status_changed() -> void:
	if chat_feed_box != null and is_instance_valid(chat_feed_box):
		_render_chat_feed()
	if current_overlay == "network" and net_status_label != null and is_instance_valid(net_status_label):
		_refresh_network_panel()


func _on_net_session_ended_ui(_reason: String) -> void:
	_on_net_status_changed()


func chat_has_focus() -> bool:
	return chat_input != null and is_instance_valid(chat_input) and chat_input.has_focus()


func focus_chat() -> void:
	if chat_input == null or not is_instance_valid(chat_input) or not chat_input_row.visible:
		return
	chat_input.grab_focus()
	chat_input.caret_column = chat_input.text.length()


func release_chat_focus() -> void:
	if chat_has_focus():
		chat_input.release_focus()


func _on_chat_focus_entered() -> void:
	if game != null:
		game.enter_chat_mode()


func _on_chat_focus_exited() -> void:
	if game != null:
		game.leave_chat_mode()


func _on_chat_send_pressed() -> void:
	_click()
	if chat_input != null and is_instance_valid(chat_input):
		_on_chat_submitted(chat_input.text)


func _on_chat_submitted(text: String) -> void:
	var clean := NetManager.sanitize_chat(text)
	if clean != "":
		NetManager.send_chat(clean)
	if chat_input != null and is_instance_valid(chat_input):
		chat_input.text = ""
		chat_input.release_focus()


# =============================================================================
# Network game (LAN) overlay
# =============================================================================

func _build_network() -> Control:
	overlay_panel.custom_minimum_size = Vector2(880, 0)
	var v := UIKit.vbox(12)
	v.custom_minimum_size = Vector2(820, 0)
	v.add_child(_overlay_header(Loc.t("NETWORK GAME (LAN)"), Loc.t("Host a room or join a friend over LAN or Radmin VPN. Up to %d anglers can fish the same lake.") % NetManager.MAX_PLAYERS, false))

	# --- Connection card ----------------------------------------------------
	var conn_sec := _settings_section(Loc.t("CONNECTION"))
	v.add_child(conn_sec["panel"])
	var card: VBoxContainer = conn_sec["body"]
	var name_row := UIKit.hbox(12)
	var name_lbl := UIKit.label(Loc.t("PLAYER NAME"), 13, UIKit.MUTED, UIKit.font_bold)
	name_lbl.custom_minimum_size.x = 150
	name_row.add_child(name_lbl)
	net_name_edit = _make_line_edit(NetManager.player_name, Loc.t("Angler"), NetManager.NAME_MAX_LEN)
	net_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	net_name_edit.text_changed.connect(_on_net_name_changed)
	name_row.add_child(net_name_edit)
	card.add_child(name_row)
	var addr_row := UIKit.hbox(12)
	var ip_lbl := UIKit.label(Loc.t("IP ADDRESS"), 13, UIKit.MUTED, UIKit.font_bold)
	ip_lbl.custom_minimum_size.x = 150
	addr_row.add_child(ip_lbl)
	net_ip_edit = _make_line_edit(NetManager.last_ip, "127.0.0.1", 64)
	net_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	net_ip_edit.text_changed.connect(_on_net_ip_changed)
	addr_row.add_child(net_ip_edit)
	var port_lbl := UIKit.label(Loc.t("PORT"), 13, UIKit.MUTED, UIKit.font_bold)
	addr_row.add_child(port_lbl)
	net_port_edit = _make_line_edit(str(NetManager.clamp_port(NetManager.last_port)), "7777", 5)
	net_port_edit.custom_minimum_size.x = 96
	net_port_edit.text_changed.connect(_on_net_port_changed)
	addr_row.add_child(net_port_edit)
	card.add_child(addr_row)
	card.add_child(UIKit.wrapped(Loc.t("Your local IP: %s  ·  default port 7777  ·  For Radmin VPN use the host's Radmin IP.") % NetManager.local_ip_hint(), 12, UIKit.DIM, null, 0.0, 2.0))
	var btn_row := UIKit.hbox(10)
	net_host_btn = UIKit.button(Loc.t("CREATE ROOM (HOST)"), "primary", 14, 260, 46)
	net_host_btn.pressed.connect(_on_net_host_pressed)
	btn_row.add_child(net_host_btn)
	net_join_btn = UIKit.button(Loc.t("JOIN"), "gold-outline", 14, 200, 46)
	net_join_btn.pressed.connect(_on_net_join_pressed)
	btn_row.add_child(net_join_btn)
	net_leave_btn = UIKit.button(Loc.t("DISCONNECT"), "danger", 14, 190, 46)
	net_leave_btn.pressed.connect(_on_net_disconnect_pressed)
	btn_row.add_child(net_leave_btn)
	btn_row.add_child(UIKit.spacer(true, false))
	card.add_child(btn_row)

	# --- Status card --------------------------------------------------------
	var st_sec := _settings_section(Loc.t("STATUS"))
	v.add_child(st_sec["panel"])
	var st_body: VBoxContainer = st_sec["body"]
	net_status_label = UIKit.label("", 15, UIKit.GOLD_BRIGHT, UIKit.font_bold)
	st_body.add_child(net_status_label)
	net_error_label = UIKit.wrapped("", 12.5, UIKit.RED, null, 0.0, 2.0)
	st_body.add_child(net_error_label)
	st_body.add_child(UIKit.wrapped(Loc.t("While connected, anglers in the room see each other's floats, rods and catches, and share the chat feed in the corner of the HUD. Disconnecting returns you to singleplayer."), 12.5, UIKit.MUTED, null, 0.0, 2.0))

	var done_btn := UIKit.button(Loc.t("CLOSE"), "ghost", 14, 180, 42)
	done_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done_btn.pressed.connect(_on_net_close_pressed)
	v.add_child(done_btn)
	_refresh_network_panel()
	return v


func _on_net_close_pressed() -> void:
	NetManager.last_port = NetManager.clamp_port(NetManager.last_port)
	_on_close_overlay_pressed()


func _refresh_network_panel() -> void:
	if net_status_label == null or not is_instance_valid(net_status_label):
		return
	var mode: String = NetManager.mode
	match mode:
		"host":
			net_status_label.text = Loc.t("HOSTING  ·  PORT %d  ·  %d / %d ANGLERS") % [NetManager.last_port, NetManager.players.size(), NetManager.MAX_PLAYERS]
		"client":
			net_status_label.text = Loc.t("CONNECTED  ·  %d / %d ANGLERS") % [NetManager.players.size(), NetManager.MAX_PLAYERS]
		"connecting":
			net_status_label.text = Loc.t("CONNECTING TO %s:%d…") % [NetManager.last_ip, NetManager.last_port]
		_:
			net_status_label.text = Loc.t("NOT CONNECTED")
	var err := ""
	match NetManager.last_error:
		"host_failed":
			err = Loc.t("Could not open port %d. It may already be in use.") % NetManager.last_port
		"connect_failed":
			err = Loc.t("Could not connect to the host. Check the IP address and port.")
		"host_closed":
			err = Loc.t("The host closed the session. You are back in singleplayer.")
		"room_full":
			err = Loc.t("The room is full.")
	if net_error_label != null and is_instance_valid(net_error_label):
		net_error_label.text = err
		net_error_label.visible = err != ""
	var offline: bool = mode == "offline"
	if net_host_btn != null and is_instance_valid(net_host_btn):
		net_host_btn.disabled = not offline
	if net_join_btn != null and is_instance_valid(net_join_btn):
		net_join_btn.disabled = not offline
	if net_leave_btn != null and is_instance_valid(net_leave_btn):
		net_leave_btn.disabled = offline
	for le in [net_name_edit, net_ip_edit, net_port_edit]:
		if le != null and is_instance_valid(le):
			le.editable = offline


func _on_net_name_changed(t: String) -> void:
	var clean := t.strip_edges().left(NetManager.NAME_MAX_LEN)
	if clean != "":
		NetManager.player_name = clean


func _on_net_ip_changed(t: String) -> void:
	NetManager.last_ip = t.strip_edges().left(64)


func _on_net_port_changed(t: String) -> void:
	var digits := ""
	for ch in t:
		if ch >= "0" and ch <= "9":
			digits += ch
	digits = digits.left(5)
	if digits != t and net_port_edit != null and is_instance_valid(net_port_edit):
		net_port_edit.set_text(digits)
		net_port_edit.caret_column = digits.length()
	NetManager.last_port = int(digits) if digits != "" else NetManager.DEFAULT_PORT


func _parse_port(edit: LineEdit) -> int:
	var digits := ""
	if edit != null and is_instance_valid(edit):
		for ch in edit.text:
			if ch >= "0" and ch <= "9":
				digits += ch
	if digits == "":
		return NetManager.DEFAULT_PORT
	return NetManager.clamp_port(int(digits))


func _on_net_host_pressed() -> void:
	_click()
	var pname := ""
	if net_name_edit != null and is_instance_valid(net_name_edit):
		pname = net_name_edit.text
	var port := _parse_port(net_port_edit)
	NetManager.host(port, pname)
	_refresh_network_panel()


func _on_net_join_pressed() -> void:
	_click()
	var pname := ""
	if net_name_edit != null and is_instance_valid(net_name_edit):
		pname = net_name_edit.text
	var ip := ""
	if net_ip_edit != null and is_instance_valid(net_ip_edit):
		ip = net_ip_edit.text
	var port := _parse_port(net_port_edit)
	NetManager.join(ip, port, pname)
	_refresh_network_panel()


func _on_net_disconnect_pressed() -> void:
	_click()
	NetManager.disconnect_peer()
	_refresh_network_panel()
