class_name TownHUD
extends CanvasLayer
## Minimal tasteful HD-2D location placard & subtle control hint.

var _title_label: Label
var _sub_label: Label
var _hint_label: Label


func _ready() -> void:
	layer = 10

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 18)
	add_child(margin)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.065, 0.08, 0.78)
	sb.border_color = Color(0.84, 0.66, 0.36, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 16
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)

	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "Segoe UI"])

	_title_label = Label.new()
	_title_label.add_theme_font_override("font", font)
	_title_label.add_theme_font_size_override("font_size", 20)
	_title_label.add_theme_color_override("font_color", Color(0.99, 0.90, 0.68))
	vbox.add_child(_title_label)

	_sub_label = Label.new()
	_sub_label.add_theme_font_override("font", font)
	_sub_label.add_theme_font_size_override("font_size", 12)
	_sub_label.add_theme_color_override("font_color", Color(0.82, 0.76, 0.66, 0.88))
	vbox.add_child(_sub_label)

	var bottom := MarginContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.add_theme_constant_override("margin_right", 22)
	bottom.add_theme_constant_override("margin_bottom", 14)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom)

	_hint_label = Label.new()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_label.add_theme_font_override("font", font)
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.add_theme_color_override("font_color", Color(0.98, 0.91, 0.76, 0.88))
	_hint_label.add_theme_color_override("font_shadow_color", Color(0.04, 0.03, 0.05, 0.9))
	_hint_label.add_theme_constant_override("shadow_offset_x", 1)
	_hint_label.add_theme_constant_override("shadow_offset_y", 1)
	_hint_label.text = "WASD / 方向键 移动 · 面向酒馆木门推进进入"
	bottom.add_child(_hint_label)


func set_location(title: String, subtitle: String, hint: String = "") -> void:
	if _title_label:
		_title_label.text = title
	if _sub_label:
		_sub_label.text = subtitle
	if _hint_label and not hint.is_empty():
		_hint_label.text = hint
