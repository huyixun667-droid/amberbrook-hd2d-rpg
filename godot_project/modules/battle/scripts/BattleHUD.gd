extends CanvasLayer
class_name BattleHUD
## Ornate HD-2D Turn-Based Battle UI (Chinese, crisp bundled Noto SC fonts,
## mouse + keyboard navigation, WebGL2-ready).

signal command_attack_selected
signal command_skill_selected(skill_id: String)
signal command_defend_selected
signal command_restart_requested
signal victory_return_town_pressed
signal victory_retry_pressed

const FONT_SANS_PATH := "res://modules/battle/assets/fonts/NotoSansSC-Battle.ttf"
const FONT_SERIF_PATH := "res://modules/battle/assets/fonts/NotoSerifSC-Battle.ttf"
const ICON_DIR := "res://modules/battle/assets/icons/"
const SPRITE_DIR := "res://modules/battle/assets/sprites/"

var _font_sans: Font
var _font_serif: Font
var _icons: Dictionary = {}

# Top Announcement & Boss HUD
var _banner_panel: PanelContainer
var _banner_label: Label
var _boss_name_label: Label
var _boss_hp_trail: ProgressBar
var _boss_hp_bar: ProgressBar
var _boss_hp_text: Label
var _shield_icons: Array[TextureRect] = []
var _shield_count_label: Label
var _boss_status_box: HBoxContainer
var _intent_panel: PanelContainer
var _intent_label: Label
var _turn_badge: Label

# Hero Status Card (bottom-left)
var _hero_name_label: Label
var _hero_hp_bar: ProgressBar
var _hero_hp_text: Label
var _hero_mp_bar: ProgressBar
var _hero_mp_text: Label
var _hero_buff_box: HBoxContainer

# Command Menu & Skill Submenu (bottom-right)
var _cmd_panel: PanelContainer
var _cmd_buttons: Array[Button] = []
var _skill_panel: PanelContainer
var _skill_buttons: Array[Button] = []
var _skill_desc_label: Label
var _input_enabled: bool = false
var _showing_skills: bool = false

# Tactics / Reset Modal
var _tactics_overlay: ColorRect
var _tactics_close_btn: Button
var _tactics_restart_btn: Button

# Floating Damage Numbers Container
var _popup_layer: Control

# Victory & Defeat Settlement Modals
var _victory_overlay: ColorRect
var _victory_stats_label: Label
var _victory_exp_label: Label
var _victory_gold_label: Label
var _victory_loot_box: HBoxContainer
var _victory_town_btn: Button
var _victory_retry_btn: Button

var _defeat_overlay: ColorRect
var _defeat_retry_btn: Button
var _defeat_town_btn: Button

# Smoothed Boss HP trail value
var _boss_trail_target: float = 760.0
var _boss_trail_curr: float = 760.0


func _ready() -> void:
	layer = 20
	_load_resources()
	_build_ui()


func _load_resources() -> void:
	var full_cjk: Font = null
	if ResourceLoader.exists("res://modules/dialogue/fonts/NotoSansSC-Medium.ttf"):
		full_cjk = load("res://modules/dialogue/fonts/NotoSansSC-Medium.ttf") as Font
	if ResourceLoader.exists(FONT_SANS_PATH):
		var f_sans := load(FONT_SANS_PATH) as FontFile
		if f_sans != null and full_cjk != null:
			f_sans = f_sans.duplicate() as FontFile
			f_sans.fallbacks = [full_cjk]
		_font_sans = f_sans if f_sans != null else full_cjk
	else:
		_font_sans = full_cjk
	if ResourceLoader.exists(FONT_SERIF_PATH):
		var f_serif := load(FONT_SERIF_PATH) as FontFile
		if f_serif != null and full_cjk != null:
			f_serif = f_serif.duplicate() as FontFile
			f_serif.fallbacks = [full_cjk]
		_font_serif = f_serif if f_serif != null else _font_sans
	if _font_serif == null:
		_font_serif = _font_sans

	var icon_names: Array[String] = [
		"icon_attack", "icon_flame_slash", "icon_dawn_combo",
		"icon_starlight_heal", "icon_holy_barrier", "icon_defend",
		"icon_tactics", "icon_shield_on", "icon_shield_broken",
		"icon_loot_core", "icon_loot_badge", "icon_warning",
	]
	for nm: String in icon_names:
		var p: String = ICON_DIR + nm + ".png"
		if ResourceLoader.exists(p):
			_icons[nm] = load(p) as Texture2D


# ---------------------------------------------------------------------------
# Styled UI Helper Factories (HD-2D Dark Obsidian + Antique Gold Aesthetic)
# ---------------------------------------------------------------------------
func _make_panel_style(
	bg: Color = Color(0.055, 0.075, 0.125, 0.88),
	border: Color = Color(0.83, 0.69, 0.40, 0.92),
	radius: int = 8,
	border_w: int = 2,
	pad_x: int = 14,
	pad_y: int = 10
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	return sb


func _make_button_style(bg: Color, border: Color, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _style_button(btn: Button, font_size: int = 18, accent: Color = Color(0.86, 0.72, 0.42)) -> void:
	if _font_sans != null:
		btn.add_theme_font_override("font", _font_sans)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.78))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.96, 0.78))
	btn.add_theme_color_override("font_disabled_color", Color(0.50, 0.52, 0.58))
	btn.add_theme_stylebox_override("normal", _make_button_style(Color(0.09, 0.12, 0.19, 0.92), Color(0.45, 0.40, 0.30, 0.85), 1))
	btn.add_theme_stylebox_override("hover", _make_button_style(Color(0.18, 0.22, 0.32, 0.96), accent, 2))
	btn.add_theme_stylebox_override("focus", _make_button_style(Color(0.20, 0.24, 0.35, 0.98), Color(1.0, 0.86, 0.46), 2))
	btn.add_theme_stylebox_override("pressed", _make_button_style(Color(0.26, 0.20, 0.12, 0.96), Color(1.0, 0.88, 0.52), 2))
	btn.add_theme_stylebox_override("disabled", _make_button_style(Color(0.07, 0.08, 0.11, 0.75), Color(0.25, 0.26, 0.30, 0.6), 1))
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT


func _make_label(text: String, size: int = 16, col: Color = Color(0.95, 0.94, 0.90), serif: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	var f := _font_serif if serif else _font_sans
	if f != null:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.09, 0.9))
	l.add_theme_constant_override("outline_size", 3)
	return l


func _make_bar(fill_col: Color, bg_col: Color, height: int = 18) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, height)
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.set_corner_radius_all(4)
	bg.border_color = Color(0.28, 0.30, 0.38, 0.8)
	bg.set_border_width_all(1)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar


func _make_badge(text: String, bg: Color, text_col: Color = Color(1.0, 0.97, 0.90)) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(text_col.r, text_col.g, text_col.b, 0.65)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	var l := _make_label(text, 13, text_col, false)
	p.add_child(l)
	return p


# ---------------------------------------------------------------------------
# Main HUD Layout Assembly
# ---------------------------------------------------------------------------
func _build_ui() -> void:
	var root := Control.new()
	root.name = "BattleHUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)

	_build_top_boss_hud(root)
	_build_bottom_hud(root)

	# Layer for world-projected floating damage/heal/BREAK popups (above battle bars, below modals!)
	_popup_layer = Control.new()
	_popup_layer.name = "PopupLayer"
	_popup_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popup_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_popup_layer)

	_build_tactics_modal(root)
	_build_victory_modal(root)
	_build_defeat_modal(root)


func _build_top_boss_hud(root: Control) -> void:
	var top_vbox := VBoxContainer.new()
	top_vbox.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_vbox.offset_left = 24
	top_vbox.offset_right = -24
	top_vbox.offset_top = 10
	top_vbox.add_theme_constant_override("separation", 6)
	top_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_vbox)

	# Row 1: Top Combat Announcement Banner + Turn Counter
	var banner_row := HBoxContainer.new()
	banner_row.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_row.add_theme_constant_override("separation", 12)
	top_vbox.add_child(banner_row)

	var turn_panel := PanelContainer.new()
	turn_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.11, 0.18, 0.90), Color(0.75, 0.62, 0.36, 0.9), 6, 1, 12, 6))
	_turn_badge = _make_label("第 1 回合", 15, Color(0.98, 0.87, 0.54), true)
	turn_panel.add_child(_turn_badge)
	banner_row.add_child(turn_panel)

	_banner_panel = PanelContainer.new()
	_banner_panel.custom_minimum_size = Vector2(760, 0)
	_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.12, 0.86), Color(0.78, 0.65, 0.38, 0.85), 6, 1, 18, 6))
	_banner_label = _make_label("古林月影祭坛——「幽林古灵·荆棘守卫」苏醒了！", 16, Color(0.98, 0.96, 0.90))
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_panel.add_child(_banner_label)
	banner_row.add_child(_banner_panel)

	# Row 2: Ornate Boss HP Bar & Break Shield Frame
	var boss_center := HBoxContainer.new()
	boss_center.alignment = BoxContainer.ALIGNMENT_CENTER
	top_vbox.add_child(boss_center)

	var boss_panel := PanelContainer.new()
	boss_panel.custom_minimum_size = Vector2(780, 0)
	boss_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.055, 0.07, 0.115, 0.88), Color(0.84, 0.68, 0.38, 0.95), 8, 2, 18, 10))
	boss_center.add_child(boss_panel)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	boss_panel.add_child(bv)

	# Boss title + Break Shield crystals + Status tags
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	bv.add_child(header_row)

	_boss_name_label = _make_label("幽林古灵·荆棘守卫", 22, Color(1.0, 0.94, 0.78), true)
	header_row.add_child(_boss_name_label)

	var sub_lbl := _make_label("ANCIENT THORN WARDEN", 11, Color(0.66, 0.76, 0.84))
	sub_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	header_row.add_child(sub_lbl)

	_boss_status_box = HBoxContainer.new()
	_boss_status_box.add_theme_constant_override("separation", 6)
	header_row.add_child(_boss_status_box)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(spacer)

	# Break Shield Crystals (3 layers)
	var shield_lbl := _make_label("破防护盾", 14, Color(0.62, 0.92, 0.96))
	header_row.add_child(shield_lbl)
	for i in range(3):
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(24, 24)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if _icons.has("icon_shield_on"):
			tr.texture = _icons["icon_shield_on"]
		header_row.add_child(tr)
		_shield_icons.append(tr)
	_shield_count_label = _make_label("3/3", 15, Color(0.75, 0.96, 1.0))
	header_row.add_child(_shield_count_label)

	# Layered Boss HP Bar (Delayed white/gold trail behind rich crimson fill)
	var hp_stack := Control.new()
	hp_stack.custom_minimum_size = Vector2(0, 22)
	bv.add_child(hp_stack)

	_boss_hp_trail = _make_bar(Color(0.98, 0.82, 0.36, 0.92), Color(0.10, 0.08, 0.12, 0.92), 22)
	_boss_hp_trail.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_stack.add_child(_boss_hp_trail)

	_boss_hp_bar = _make_bar(Color(0.84, 0.16, 0.22, 1.0), Color(0.0, 0.0, 0.0, 0.0), 22)
	_boss_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_stack.add_child(_boss_hp_bar)

	_boss_hp_text = _make_label("HP  760 / 760", 14, Color(1.0, 0.98, 0.94))
	_boss_hp_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_stack.add_child(_boss_hp_text)

	# Intent Telegraph Pill
	_intent_panel = PanelContainer.new()
	_intent_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.14, 0.22, 0.82), Color(0.45, 0.68, 0.80, 0.72), 5, 1, 10, 4))
	var ir := HBoxContainer.new()
	ir.add_theme_constant_override("separation", 8)
	_intent_panel.add_child(ir)

	var warn_ic := TextureRect.new()
	warn_ic.custom_minimum_size = Vector2(18, 18)
	warn_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	warn_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _icons.has("icon_warning"):
		warn_ic.texture = _icons["icon_warning"]
	ir.add_child(warn_ic)

	_intent_label = _make_label("下回合意图：荆棘鞭笞（单体攻击）", 14, Color(0.92, 0.94, 0.98))
	ir.add_child(_intent_label)
	bv.add_child(_intent_panel)


func _build_bottom_hud(root: Control) -> void:
	var bottom_margin := MarginContainer.new()
	bottom_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_margin.offset_left = 24
	bottom_margin.offset_right = -24
	bottom_margin.offset_top = -196
	bottom_margin.offset_bottom = -16
	bottom_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_margin)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 18)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_margin.add_child(hbox)

	# LEFT: Hero Status Card
	var hero_card := PanelContainer.new()
	hero_card.custom_minimum_size = Vector2(360, 152)
	hero_card.size_flags_vertical = Control.SIZE_SHRINK_END
	hero_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.055, 0.08, 0.135, 0.90), Color(0.84, 0.69, 0.40, 0.95), 8, 2, 14, 12))
	hbox.add_child(hero_card)

	var hc_row := HBoxContainer.new()
	hc_row.add_theme_constant_override("separation", 14)
	hero_card.add_child(hc_row)

	# Pixel portrait frame
	var port_frame := PanelContainer.new()
	port_frame.custom_minimum_size = Vector2(84, 84)
	port_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	port_frame.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.12, 0.20, 1.0), Color(0.85, 0.70, 0.38, 0.95), 6, 2, 3, 3))
	var port := TextureRect.new()
	port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	port.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var port_path := SPRITE_DIR + "hero_portrait.png"
	if ResourceLoader.exists(port_path):
		port.texture = load(port_path) as Texture2D
	port_frame.add_child(port)
	hc_row.add_child(port_frame)

	var stats_v := VBoxContainer.new()
	stats_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_v.add_theme_constant_override("separation", 6)
	hc_row.add_child(stats_v)

	var title_r := HBoxContainer.new()
	_hero_name_label = _make_label("星风旅人", 20, Color(1.0, 0.95, 0.82), true)
	title_r.add_child(_hero_name_label)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_r.add_child(sp)
	var lv_lbl := _make_label("LV.12 旅人剑士", 13, Color(0.72, 0.82, 0.92))
	title_r.add_child(lv_lbl)
	stats_v.add_child(title_r)

	# Hero HP Bar
	var hp_r := Control.new()
	hp_r.custom_minimum_size = Vector2(0, 20)
	_hero_hp_bar = _make_bar(Color(0.22, 0.78, 0.44), Color(0.10, 0.13, 0.18, 0.95), 20)
	_hero_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_r.add_child(_hero_hp_bar)
	_hero_hp_text = _make_label("HP  320 / 320", 13, Color(0.98, 1.0, 0.96))
	_hero_hp_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_r.add_child(_hero_hp_text)
	stats_v.add_child(hp_r)

	# Hero MP Bar
	var mp_r := Control.new()
	mp_r.custom_minimum_size = Vector2(0, 18)
	_hero_mp_bar = _make_bar(Color(0.22, 0.56, 0.94), Color(0.09, 0.12, 0.20, 0.95), 18)
	_hero_mp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	mp_r.add_child(_hero_mp_bar)
	_hero_mp_text = _make_label("MP  100 / 100", 12, Color(0.92, 0.96, 1.0))
	_hero_mp_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_mp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_mp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mp_r.add_child(_hero_mp_text)
	stats_v.add_child(mp_r)

	# Active Buff Badges
	_hero_buff_box = HBoxContainer.new()
	_hero_buff_box.custom_minimum_size = Vector2(0, 22)
	_hero_buff_box.add_theme_constant_override("separation", 6)
	stats_v.add_child(_hero_buff_box)

	# RIGHT: Command Panel + Expandable Skill Submenu
	var right_stack := VBoxContainer.new()
	right_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_stack.size_flags_vertical = Control.SIZE_SHRINK_END
	right_stack.add_theme_constant_override("separation", 8)
	hbox.add_child(right_stack)

	# Skill Submenu Panel (hidden until "技能" is selected)
	_skill_panel = PanelContainer.new()
	_skill_panel.visible = false
	_skill_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.055, 0.08, 0.145, 0.94), Color(0.90, 0.75, 0.42, 0.96), 8, 2, 14, 10))
	right_stack.add_child(_skill_panel)

	var sk_v := VBoxContainer.new()
	sk_v.add_theme_constant_override("separation", 8)
	_skill_panel.add_child(sk_v)

	var sk_top := HBoxContainer.new()
	var sk_title := _make_label("选择战技（Esc / 右键返回）", 15, Color(0.98, 0.88, 0.56), true)
	sk_top.add_child(sk_title)
	var sk_sp := Control.new()
	sk_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sk_top.add_child(sk_sp)
	var back_btn := Button.new()
	back_btn.text = "返回"
	_style_button(back_btn, 14)
	back_btn.pressed.connect(close_skill_menu)
	sk_top.add_child(back_btn)
	sk_v.add_child(sk_top)

	var sk_grid := GridContainer.new()
	sk_grid.columns = 2
	sk_grid.add_theme_constant_override("h_separation", 10)
	sk_grid.add_theme_constant_override("v_separation", 8)
	sk_v.add_child(sk_grid)

	_skill_buttons.clear()
	for i in range(BattleEngine.SKILLS.size()):
		var sk: Dictionary = BattleEngine.SKILLS[i]
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(310, 44)
		b.text = "  %s   (%d MP)  [%s]" % [sk["name"], int(sk["mp_cost"]), sk["tag"]]
		if _icons.has(sk["icon"]):
			b.icon = _icons[sk["icon"]]
		b.expand_icon = false
		_style_button(b, 15, Color(1.0, 0.82, 0.36))
		var sid: String = sk["id"]
		var desc_str: String = sk["desc"]
		b.pressed.connect(func():
			if _input_enabled:
				close_skill_menu()
				command_skill_selected.emit(sid)
		)
		b.mouse_entered.connect(func(): _skill_desc_label.text = desc_str)
		b.focus_entered.connect(func(): _skill_desc_label.text = desc_str)
		sk_grid.add_child(b)
		_skill_buttons.append(b)

	_skill_desc_label = _make_label(BattleEngine.SKILLS[0]["desc"], 14, Color(0.84, 0.90, 0.96))
	sk_v.add_child(_skill_desc_label)

	# Main Command Bar (4 crisp commands)
	_cmd_panel = PanelContainer.new()
	_cmd_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.055, 0.08, 0.135, 0.92), Color(0.84, 0.69, 0.40, 0.95), 8, 2, 14, 10))
	right_stack.add_child(_cmd_panel)

	var cmd_v := VBoxContainer.new()
	cmd_v.add_theme_constant_override("separation", 6)
	_cmd_panel.add_child(cmd_v)

	var cmd_row := HBoxContainer.new()
	cmd_row.add_theme_constant_override("separation", 10)
	cmd_v.add_child(cmd_row)

	var cmds := [
		{"text": " [1] 普通攻击", "sub": "0 MP · 回蓝", "icon": "icon_attack", "cb": func(): command_attack_selected.emit()},
		{"text": " [2] 技能战技", "sub": "4 种专属技能", "icon": "icon_flame_slash", "cb": func(): open_skill_menu()},
		{"text": " [3] 防御姿态", "sub": "减伤50% · 回蓝", "icon": "icon_defend", "cb": func(): command_defend_selected.emit()},
		{"text": " [4] 战术 / 重置", "sub": "破防说明与重开", "icon": "icon_tactics", "cb": func(): open_tactics_modal()},
	]
	_cmd_buttons.clear()
	for c in cmds:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(165, 52)
		btn.text = "%s\n   %s" % [c["text"], c["sub"]]
		if _icons.has(c["icon"]):
			btn.icon = _icons[c["icon"]]
		_style_button(btn, 15)
		var cb: Callable = c["cb"]
		btn.pressed.connect(func():
			if _input_enabled:
				cb.call()
		)
		cmd_row.add_child(btn)
		_cmd_buttons.append(btn)

	var hint := _make_label("操作提示：支持 鼠标点击 或 键盘方向键 / 1~4 快捷键 / Enter 确认 / Esc 返回", 12, Color(0.68, 0.76, 0.86))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cmd_v.add_child(hint)


func _build_tactics_modal(root: Control) -> void:
	_tactics_overlay = ColorRect.new()
	_tactics_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tactics_overlay.color = Color(0.02, 0.03, 0.06, 0.70)
	_tactics_overlay.visible = false
	root.add_child(_tactics_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tactics_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.085, 0.14, 0.97), Color(0.88, 0.74, 0.42, 1.0), 10, 2, 24, 20))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var ttl := _make_label("战术指南 · 破防机制", 24, Color(1.0, 0.92, 0.65), true)
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ttl)

	var tips := [
		"• 护盾破防（Break）：守卫拥有 3 层古灵护盾。使用「炽炎斩」（破盾×1）与「破晓连击」（破盾×2）击碎护盾后，守卫将陷入 1 回合破防眩晕，且承受伤害提升 50%！",
		"• 应对蓄力大招：当顶部意图预告守卫正在蓄力「幽冥孢子风暴」时，立即击破护盾可打断蓄力，或使用「圣光壁垒」减伤 50% 稳健扛伤！",
		"• 续航与控蓝：普通攻击与防御姿态均可回复 MP，生命偏低时及时施放「星辉治愈」。",
	]
	for t in tips:
		var l := _make_label(t, 15, Color(0.92, 0.94, 0.96))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)

	_tactics_close_btn = Button.new()
	_tactics_close_btn.text = "继续战斗"
	_tactics_close_btn.custom_minimum_size = Vector2(160, 44)
	_style_button(_tactics_close_btn, 16)
	_tactics_close_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tactics_close_btn.pressed.connect(close_tactics_modal)
	row.add_child(_tactics_close_btn)

	_tactics_restart_btn = Button.new()
	_tactics_restart_btn.text = "重新开战"
	_tactics_restart_btn.custom_minimum_size = Vector2(160, 44)
	_style_button(_tactics_restart_btn, 16, Color(0.96, 0.45, 0.36))
	_tactics_restart_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tactics_restart_btn.pressed.connect(func():
		close_tactics_modal()
		command_restart_requested.emit()
	)
	row.add_child(_tactics_restart_btn)


func _build_victory_modal(root: Control) -> void:
	_victory_overlay = ColorRect.new()
	_victory_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.color = Color(0.02, 0.04, 0.07, 0.62)
	_victory_overlay.visible = false
	root.add_child(_victory_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.085, 0.145, 0.96), Color(0.95, 0.80, 0.42, 1.0), 12, 3, 28, 24))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	# Glowing Crest Header
	var crown := _make_label("★  VICTORY  ★", 14, Color(0.96, 0.82, 0.42))
	crown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(crown)

	var title := _make_label("战斗胜利！", 38, Color(1.0, 0.94, 0.68), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var boss_sub := _make_label("成功击败「幽林古灵·荆棘守卫」——古林月影重归宁静", 16, Color(0.76, 0.92, 0.88))
	boss_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(boss_sub)

	var sep1 := HSeparator.new()
	v.add_child(sep1)

	# Battle Stats Line
	_victory_stats_label = _make_label("通关回合：6 回合   |   最高单次伤害：210   |   破防次数：2 次", 16, Color(0.94, 0.95, 0.98))
	_victory_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_victory_stats_label)

	# EXP & Gold Reward Cards
	var rew_row := HBoxContainer.new()
	rew_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rew_row.add_theme_constant_override("separation", 20)
	v.add_child(rew_row)

	var exp_box := PanelContainer.new()
	exp_box.custom_minimum_size = Vector2(240, 56)
	exp_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.14, 0.22, 0.92), Color(0.42, 0.82, 0.98, 0.85), 8, 1, 14, 8))
	_victory_exp_label = _make_label("获得经验值   +480 EXP", 18, Color(0.68, 0.94, 1.0), true)
	_victory_exp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_exp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	exp_box.add_child(_victory_exp_label)
	rew_row.add_child(exp_box)

	var gold_box := PanelContainer.new()
	gold_box.custom_minimum_size = Vector2(240, 56)
	gold_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.16, 0.13, 0.07, 0.92), Color(0.96, 0.80, 0.36, 0.90), 8, 1, 14, 8))
	_victory_gold_label = _make_label("获得金币   +350 G", 18, Color(1.0, 0.88, 0.48), true)
	_victory_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gold_box.add_child(_victory_gold_label)
	rew_row.add_child(gold_box)

	# Loot Header & Loot Item Cards
	var loot_hdr := _make_label("获得战利品", 16, Color(0.96, 0.86, 0.56), true)
	loot_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(loot_hdr)

	_victory_loot_box = HBoxContainer.new()
	_victory_loot_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_victory_loot_box.add_theme_constant_override("separation", 18)
	v.add_child(_victory_loot_box)

	var sep2 := HSeparator.new()
	v.add_child(sep2)

	# Action Buttons: 返回小镇 & 再战一次
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 24)
	v.add_child(btn_row)

	_victory_town_btn = Button.new()
	_victory_town_btn.text = "返回小镇"
	_victory_town_btn.custom_minimum_size = Vector2(210, 48)
	_style_button(_victory_town_btn, 18, Color(0.98, 0.84, 0.42))
	_victory_town_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_town_btn.pressed.connect(func(): victory_return_town_pressed.emit())
	btn_row.add_child(_victory_town_btn)

	_victory_retry_btn = Button.new()
	_victory_retry_btn.text = "再战一次"
	_victory_retry_btn.custom_minimum_size = Vector2(210, 48)
	_style_button(_victory_retry_btn, 18, Color(0.54, 0.86, 1.0))
	_victory_retry_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_retry_btn.pressed.connect(func(): victory_retry_pressed.emit())
	btn_row.add_child(_victory_retry_btn)


func _build_defeat_modal(root: Control) -> void:
	_defeat_overlay = ColorRect.new()
	_defeat_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_defeat_overlay.color = Color(0.06, 0.02, 0.03, 0.72)
	_defeat_overlay.visible = false
	root.add_child(_defeat_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_defeat_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.05, 0.07, 0.96), Color(0.85, 0.32, 0.34, 0.96), 10, 2, 26, 22))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)

	var title := _make_label("战斗失败", 34, Color(1.0, 0.56, 0.54), true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var tip := _make_label("荆棘守卫的力量过于强大……善用破防与「圣光壁垒」再次挑战吧！", 15, Color(0.92, 0.86, 0.86))
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(tip)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)

	_defeat_retry_btn = Button.new()
	_defeat_retry_btn.text = "重新挑战"
	_defeat_retry_btn.custom_minimum_size = Vector2(180, 46)
	_style_button(_defeat_retry_btn, 18, Color(1.0, 0.78, 0.36))
	_defeat_retry_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_defeat_retry_btn.pressed.connect(func(): victory_retry_pressed.emit())
	row.add_child(_defeat_retry_btn)

	_defeat_town_btn = Button.new()
	_defeat_town_btn.text = "返回小镇"
	_defeat_town_btn.custom_minimum_size = Vector2(180, 46)
	_style_button(_defeat_town_btn, 18)
	_defeat_town_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_defeat_town_btn.pressed.connect(func(): victory_return_town_pressed.emit())
	row.add_child(_defeat_town_btn)


# ---------------------------------------------------------------------------
# Public State Synchronization API
# ---------------------------------------------------------------------------
func sync_from_engine(engine: BattleEngine) -> void:
	_turn_badge.text = "第 %d 回合" % engine.turn_number
	_boss_name_label.text = engine.boss_name
	_boss_hp_bar.max_value = engine.boss_max_hp
	_boss_hp_bar.value = engine.boss_hp
	_boss_hp_trail.max_value = engine.boss_max_hp
	_boss_trail_target = float(engine.boss_hp)
	if _boss_trail_curr < _boss_trail_target:
		_boss_trail_curr = _boss_trail_target
		_boss_hp_trail.value = _boss_trail_curr
	_boss_hp_text.text = "HP  %d / %d" % [engine.boss_hp, engine.boss_max_hp]

	# Break Shield Crystals
	for i in range(_shield_icons.size()):
		var intact := i < engine.boss_shield
		var key := "icon_shield_on" if intact else "icon_shield_broken"
		if _icons.has(key):
			_shield_icons[i].texture = _icons[key]
		_shield_icons[i].modulate = Color(1.0, 1.0, 1.0, 1.0) if intact else Color(0.6, 0.65, 0.72, 0.75)
	_shield_count_label.text = "%d/%d" % [engine.boss_shield, engine.boss_max_shield]
	_shield_count_label.add_theme_color_override("font_color", Color(1.0, 0.76, 0.28) if engine.boss_broken else Color(0.75, 0.96, 1.0))

	# Boss Status Tags
	for ch in _boss_status_box.get_children():
		ch.queue_free()
	if engine.boss_broken and engine.boss_hp > 0:
		_boss_status_box.add_child(_make_badge("破防眩晕！受伤+50%", Color(0.72, 0.44, 0.08, 0.92), Color(1.0, 0.96, 0.62)))
	if engine.boss_charging and engine.boss_hp > 0:
		_boss_status_box.add_child(_make_badge("蓄力大招中", Color(0.72, 0.14, 0.20, 0.92), Color(1.0, 0.88, 0.78)))
	if engine.boss_enraged and engine.boss_hp > 0:
		_boss_status_box.add_child(_make_badge("古灵狂暴", Color(0.45, 0.12, 0.42, 0.90), Color(1.0, 0.75, 0.96)))

	# Boss Intent Telegraph
	_intent_label.text = engine.get_intent_label()
	if engine.boss_broken:
		_intent_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.24, 0.18, 0.06, 0.88), Color(1.0, 0.82, 0.30, 0.92), 5, 1, 10, 4))
		_intent_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.68))
	elif engine.is_intent_danger():
		_intent_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.28, 0.07, 0.10, 0.90), Color(1.0, 0.36, 0.32, 0.95), 5, 1, 10, 4))
		_intent_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.72))
	else:
		_intent_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.13, 0.21, 0.85), Color(0.46, 0.68, 0.82, 0.75), 5, 1, 10, 4))
		_intent_label.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98))

	# Hero Card
	_hero_name_label.text = engine.hero_name
	_hero_hp_bar.max_value = engine.hero_max_hp
	_hero_hp_bar.value = engine.hero_hp
	_hero_hp_text.text = "HP  %d / %d" % [engine.hero_hp, engine.hero_max_hp]
	_hero_mp_bar.max_value = engine.hero_max_mp
	_hero_mp_bar.value = engine.hero_mp
	_hero_mp_text.text = "MP  %d / %d" % [engine.hero_mp, engine.hero_max_mp]

	for ch in _hero_buff_box.get_children():
		ch.queue_free()
	if engine.hero_barrier_turns > 0:
		_hero_buff_box.add_child(_make_badge("圣光壁垒 %d回合 (-50%%伤)" % engine.hero_barrier_turns, Color(0.16, 0.36, 0.56, 0.92), Color(1.0, 0.94, 0.62)))
	if engine.hero_defending:
		_hero_buff_box.add_child(_make_badge("防御姿态 (-50%%伤)", Color(0.18, 0.30, 0.42, 0.92), Color(0.78, 0.94, 1.0)))
	if engine.hero_barrier_turns == 0 and not engine.hero_defending:
		_hero_buff_box.add_child(_make_badge("状态正常 · 战意充沛", Color(0.10, 0.18, 0.24, 0.75), Color(0.72, 0.86, 0.82)))

	# Refresh skill button affordability
	for i in range(mini(_skill_buttons.size(), BattleEngine.SKILLS.size())):
		var sk: Dictionary = BattleEngine.SKILLS[i]
		_skill_buttons[i].disabled = (not _input_enabled) or (not engine.can_afford_skill(sk["id"]))


func set_banner(text: String) -> void:
	_banner_label.text = text


func set_input_enabled(enabled: bool, engine: BattleEngine = null) -> void:
	_input_enabled = enabled
	for b in _cmd_buttons:
		b.disabled = not enabled
	if not enabled:
		_skill_panel.visible = false
		_showing_skills = false
	if engine != null:
		sync_from_engine(engine)
	if enabled and not _cmd_buttons.is_empty():
		_cmd_buttons[0].grab_focus()


func open_skill_menu() -> void:
	_showing_skills = true
	_skill_panel.visible = true
	for b in _skill_buttons:
		if not b.disabled:
			b.grab_focus()
			break


func close_skill_menu() -> void:
	_showing_skills = false
	_skill_panel.visible = false
	if _input_enabled and _cmd_buttons.size() > 1:
		_cmd_buttons[1].grab_focus()


func open_tactics_modal() -> void:
	_tactics_overlay.visible = true
	_tactics_close_btn.grab_focus()


func close_tactics_modal() -> void:
	_tactics_overlay.visible = false
	if _input_enabled and not _cmd_buttons.is_empty():
		_cmd_buttons[0].grab_focus()


func hide_settlement_modals() -> void:
	_victory_overlay.visible = false
	_defeat_overlay.visible = false
	_tactics_overlay.visible = false


func show_victory_settlement(rewards: Dictionary) -> void:
	_skill_panel.visible = false
	_victory_stats_label.text = "通关回合：%d 回合   |   最高单次伤害：%d   |   破防次数：%d 次" % [
		int(rewards.get("turns", 1)),
		int(rewards.get("max_hit", 0)),
		int(rewards.get("breaks", 0)),
	]
	_victory_exp_label.text = "获得经验值   +%d EXP" % int(rewards.get("exp", 0))
	_victory_gold_label.text = "获得金币   +%d G" % int(rewards.get("gold", 0))

	for ch in _victory_loot_box.get_children():
		ch.queue_free()
	var loot_list: Array = rewards.get("loot", [])
	for item in loot_list:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(246, 62)
		var is_legend: bool = str(item.get("rarity", "")) == "传说"
		var border_col := Color(0.96, 0.78, 0.32, 0.96) if is_legend else Color(0.36, 0.92, 0.80, 0.92)
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.11, 0.18, 0.94), border_col, 8, 2, 12, 8))
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 10)
		card.add_child(r)

		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(36, 36)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var ikey: String = str(item.get("icon", ""))
		if _icons.has(ikey):
			ic.texture = _icons[ikey]
		r.add_child(ic)

		var tv := VBoxContainer.new()
		var nm := _make_label("「%s」 ×%d" % [str(item.get("name", "")), int(item.get("qty", 1))], 15, Color(1.0, 0.96, 0.86), true)
		var rar := _make_label("品质：%s战利品" % str(item.get("rarity", "稀有")), 12, border_col)
		tv.add_child(nm)
		tv.add_child(rar)
		r.add_child(tv)
		_victory_loot_box.add_child(card)

	_victory_overlay.visible = true
	_victory_overlay.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_victory_overlay, "modulate:a", 1.0, 0.42)
	_victory_town_btn.grab_focus()


func show_defeat_modal() -> void:
	_skill_panel.visible = false
	_defeat_overlay.visible = true
	_defeat_overlay.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_defeat_overlay, "modulate:a", 1.0, 0.38)
	_defeat_retry_btn.grab_focus()


# ---------------------------------------------------------------------------
# Floating World-to-Screen Damage / Crit / Heal / BREAK Popups
# ---------------------------------------------------------------------------
func spawn_floating_text(screen_pos: Vector2, text: String, color: Color, font_size: int = 34, rise: float = 68.0) -> void:
	var lbl := Label.new()
	lbl.text = text
	if _font_serif != null:
		lbl.add_theme_font_override("font", _font_serif)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 0.98))
	lbl.add_theme_constant_override("outline_size", 7)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var clamped_pos := Vector2(clampf(screen_pos.x, 150.0, 1130.0), clampf(screen_pos.y, 235.0, 500.0))
	lbl.position = clamped_pos - Vector2(150, 26)
	lbl.custom_minimum_size = Vector2(300, 48)
	lbl.pivot_offset = Vector2(150, 24)
	lbl.scale = Vector2(0.35, 0.35)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_layer.add_child(lbl)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2(1.25, 1.25), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", lbl.position.y - rise, 0.95).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().set_parallel(false)
	tw.tween_property(lbl, "scale", Vector2(1.0, 1.0), 0.12)
	tw.tween_interval(0.35)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.32)
	tw.tween_callback(lbl.queue_free)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: Key = event.keycode
		if _tactics_overlay.visible:
			if kc == KEY_ESCAPE or kc == KEY_X:
				close_tactics_modal()
				get_viewport().set_input_as_handled()
			return
		if not _input_enabled:
			return
		if _showing_skills:
			if kc == KEY_ESCAPE or kc == KEY_X:
				close_skill_menu()
				get_viewport().set_input_as_handled()
			elif kc == KEY_1 and not _skill_buttons[0].disabled:
				_skill_buttons[0].pressed.emit()
				get_viewport().set_input_as_handled()
			elif kc == KEY_2 and not _skill_buttons[1].disabled:
				_skill_buttons[1].pressed.emit()
				get_viewport().set_input_as_handled()
			elif kc == KEY_3 and not _skill_buttons[2].disabled:
				_skill_buttons[2].pressed.emit()
				get_viewport().set_input_as_handled()
			elif kc == KEY_4 and not _skill_buttons[3].disabled:
				_skill_buttons[3].pressed.emit()
				get_viewport().set_input_as_handled()
		else:
			if kc == KEY_1:
				command_attack_selected.emit()
				get_viewport().set_input_as_handled()
			elif kc == KEY_2:
				open_skill_menu()
				get_viewport().set_input_as_handled()
			elif kc == KEY_3:
				command_defend_selected.emit()
				get_viewport().set_input_as_handled()
			elif kc == KEY_4:
				open_tactics_modal()
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if _showing_skills and _input_enabled:
			close_skill_menu()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	# Smooth delayed Boss HP drain trail (classic JRPG feel)
	if _boss_trail_curr > _boss_trail_target:
		_boss_trail_curr = maxf(_boss_trail_target, _boss_trail_curr - delta * 210.0)
		_boss_hp_trail.value = _boss_trail_curr
