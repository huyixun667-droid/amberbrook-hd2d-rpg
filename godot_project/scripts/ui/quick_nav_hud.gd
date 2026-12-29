extends CanvasLayer
## Persistent minimal WebGL2-friendly HUD overlay:
## - Top-right collapsible "快速传送" bar (Town / Tavern / Forest / Boss)
## - Subtle bottom-right scene-aware controls hint
## - Boss victory honor badge once 「幽林古灵·荆棘守卫」 is defeated

const FONT_PATH := "res://modules/dialogue/fonts/NotoSansSC-Medium.ttf"

const SCENE_HINTS := {
	&"town": "WASD/方向键 移动 · E/空格/点击 与镇民对话 · 推开酒馆门进入 · 北侧拱门前往幽光林道",
	&"tavern": "WASD/方向键 移动 · E/空格/点击 与梅拉/洛恩/巴顿对话 · 走回南门或按 E 返回小镇",
	&"forest": "WASD/方向键 探索幽光林道 · 南口返回小镇 · 北端古林祭坛迎战 Boss",
	&"battle": "鼠标点击按钮 或 方向键/1-4/空格 操作回合制战斗 · Esc 取消",
}

const DESTINATIONS := [
	{"id": &"town", "label": "琥珀溪镇", "spawn": &"town_entrance", "facing": &"right"},
	{"id": &"tavern", "label": "暖炉旅馆", "spawn": &"tavern_entry", "facing": &"up"},
	{"id": &"forest", "label": "幽光林道", "spawn": &"from_town", "facing": &"up"},
	{"id": &"battle", "label": "Boss 战", "spawn": &"default", "facing": &"right"},
]

var _font: Font
var _expanded: bool = false
var _toggle_btn: Button
var _dest_box: HBoxContainer
var _dest_buttons: Dictionary = {}
var _honor_badge: PanelContainer
var _hint_label: Label
var _custom_hint: String = ""


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_font()
	_build_ui()

	GameState.scene_changed.connect(_on_scene_changed)
	GameState.boss_defeated_changed.connect(_on_boss_defeated_changed)
	_refresh_state()


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var f := load(FONT_PATH) as FontFile
		if f != null:
			_font = f
			return
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "Segoe UI"])
	_font = sys


func _make_btn_style(bg: Color, border: Color, radius: int = 5) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb


func _style_button(btn: Button, active: bool = false) -> void:
	var bg := Color(0.28, 0.20, 0.10, 0.94) if active else Color(0.08, 0.07, 0.10, 0.84)
	var border := Color(0.98, 0.80, 0.42, 0.98) if active else Color(0.76, 0.62, 0.36, 0.78)
	var hover := Color(0.22, 0.16, 0.10, 0.94)
	btn.add_theme_stylebox_override("normal", _make_btn_style(bg, border))
	btn.add_theme_stylebox_override("hover", _make_btn_style(hover, Color(0.98, 0.82, 0.46, 0.95)))
	btn.add_theme_stylebox_override("pressed", _make_btn_style(Color(0.32, 0.22, 0.12, 0.96), Color(1.0, 0.86, 0.50, 1.0)))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color(1.0, 0.93, 0.72) if active else Color(0.94, 0.89, 0.78))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.82))
	btn.focus_mode = Control.FOCUS_NONE


func _build_ui() -> void:
	# Top-right compact collapsible Quick-Travel bar
	var top_right := MarginContainer.new()
	top_right.name = "TopRightNav"
	top_right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	top_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_right.add_theme_constant_override("margin_top", 16)
	top_right.add_theme_constant_override("margin_right", 20)
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_right)

	var vstack := VBoxContainer.new()
	vstack.alignment = BoxContainer.ALIGNMENT_END
	vstack.add_theme_constant_override("separation", 6)
	vstack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right.add_child(vstack)

	var bar_row := HBoxContainer.new()
	bar_row.alignment = BoxContainer.ALIGNMENT_END
	bar_row.add_theme_constant_override("separation", 6)
	bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vstack.add_child(bar_row)

	_dest_box = HBoxContainer.new()
	_dest_box.name = "DestinationButtons"
	_dest_box.add_theme_constant_override("separation", 5)
	_dest_box.visible = _expanded
	bar_row.add_child(_dest_box)

	for dest in DESTINATIONS:
		var btn := Button.new()
		btn.name = "Warp_" + String(dest["id"])
		btn.text = str(dest["label"])
		_style_button(btn, false)
		btn.pressed.connect(_on_warp_pressed.bind(dest))
		_dest_box.add_child(btn)
		_dest_buttons[dest["id"]] = btn

	_toggle_btn = Button.new()
	_toggle_btn.name = "QuickTravelToggle"
	_toggle_btn.text = "快速传送 ▸"
	_style_button(_toggle_btn, false)
	_toggle_btn.pressed.connect(_on_toggle_pressed)
	bar_row.add_child(_toggle_btn)

	# Honor badge (shown after defeating Boss)
	_honor_badge = PanelContainer.new()
	_honor_badge.name = "BossHonorBadge"
	_honor_badge.size_flags_horizontal = Control.SIZE_SHRINK_END
	var badge_sb := _make_btn_style(Color(0.16, 0.12, 0.05, 0.88), Color(1.0, 0.82, 0.36, 0.92), 5)
	_honor_badge.add_theme_stylebox_override("panel", badge_sb)
	var badge_lbl := Label.new()
	badge_lbl.text = "★ 古林守护者 · 已击败荆棘守卫"
	badge_lbl.add_theme_font_override("font", _font)
	badge_lbl.add_theme_font_size_override("font_size", 12)
	badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.54))
	_honor_badge.add_child(badge_lbl)
	_honor_badge.visible = false
	vstack.add_child(_honor_badge)

	# Subtle bottom-right control hint (non-intrusive, hides in Boss Battle where BattleHUD occupies bottom)
	var bottom := MarginContainer.new()
	bottom.name = "BottomHintMargin"
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.add_theme_constant_override("margin_right", 20)
	bottom.add_theme_constant_override("margin_bottom", 12)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom)

	var hint_bg := PanelContainer.new()
	hint_bg.name = "HintPill"
	hint_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0.05, 0.05, 0.07, 0.62)
	hsb.border_color = Color(0.75, 0.62, 0.38, 0.35)
	hsb.set_border_width_all(1)
	hsb.set_corner_radius_all(5)
	hsb.content_margin_left = 12
	hsb.content_margin_right = 12
	hsb.content_margin_top = 4
	hsb.content_margin_bottom = 4
	hint_bg.add_theme_stylebox_override("panel", hsb)
	bottom.add_child(hint_bg)

	_hint_label = Label.new()
	_hint_label.add_theme_font_override("font", _font)
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", Color(0.96, 0.91, 0.80, 0.90))
	_hint_label.text = SCENE_HINTS[&"town"]
	hint_bg.add_child(_hint_label)


func set_expanded(val: bool) -> void:
	_expanded = val
	if _dest_box:
		_dest_box.visible = _expanded
	if _toggle_btn:
		_toggle_btn.text = "快速传送 ▾" if _expanded else "快速传送 ▸"


func set_custom_hint(text: String) -> void:
	_custom_hint = text
	_refresh_hint()


func _on_toggle_pressed() -> void:
	set_expanded(not _expanded)


func _on_warp_pressed(dest: Dictionary) -> void:
	if GameState.is_transitioning:
		return
	var target_id: StringName = dest["id"]
	set_expanded(false)
	SceneRouter.transition_to(target_id, dest["spawn"], dest["facing"], 0.28)


func _on_scene_changed(_scene_id: StringName) -> void:
	_custom_hint = ""
	_refresh_state()


func _on_boss_defeated_changed(_defeated: bool) -> void:
	_refresh_state()


func _refresh_state() -> void:
	var cur := GameState.current_scene_id
	for id: StringName in _dest_buttons:
		var btn: Button = _dest_buttons[id]
		_style_button(btn, id == cur)
	if _honor_badge:
		_honor_badge.visible = GameState.boss_defeated and cur != &"battle"
	_refresh_hint()


func _process(_delta: float) -> void:
	if _hint_label != null:
		var pill := _hint_label.get_parent() as Control
		if pill != null:
			pill.visible = (GameState.current_scene_id != &"battle") and (not GameState.is_dialogue_active)


func _refresh_hint() -> void:
	if _hint_label == null:
		return
	var cur := GameState.current_scene_id
	var pill := _hint_label.get_parent() as Control
	if pill != null:
		# Keep Battle screen completely clean at the bottom (BattleHUD renders full controls there)
		pill.visible = (cur != &"battle")
	if not _custom_hint.is_empty():
		_hint_label.text = _custom_hint
	elif SCENE_HINTS.has(cur):
		_hint_label.text = SCENE_HINTS[cur]
