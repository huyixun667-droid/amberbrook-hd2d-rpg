class_name TownHUD
extends CanvasLayer
## Minimal tasteful HD-2D location placard (layer 20, above HD2DRenderRig post-process, WebGL2 font-safe).

const FONT_PATH := "res://modules/dialogue/fonts/NotoSansSC-Medium.ttf"

var _title_label: Label
var _sub_label: Label
var _hint_label: Label
var _font: Font


func _ready() -> void:
	layer = 20
	_load_font()

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_top", 16)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.065, 0.08, 0.82)
	sb.border_color = Color(0.84, 0.66, 0.36, 0.88)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 15
	sb.content_margin_right = 18
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	panel.add_theme_stylebox_override("panel", sb)
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 1)
	panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.add_theme_font_override("font", _font)
	_title_label.add_theme_font_size_override("font_size", 19)
	_title_label.add_theme_color_override("font_color", Color(0.99, 0.90, 0.68))
	vbox.add_child(_title_label)

	_sub_label = Label.new()
	_sub_label.add_theme_font_override("font", _font)
	_sub_label.add_theme_font_size_override("font_size", 12)
	_sub_label.add_theme_color_override("font_color", Color(0.82, 0.76, 0.66, 0.90))
	vbox.add_child(_sub_label)


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		var main_f := load(FONT_PATH) as FontFile
		if main_f != null:
			_font = main_f
			return
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "Segoe UI"])
	_font = sys


func set_location(title: String, subtitle: String, hint: String = "") -> void:
	if _title_label:
		_title_label.text = title
	if _sub_label:
		_sub_label.text = subtitle
	if not hint.is_empty() and QuickNavHUD != null:
		QuickNavHUD.set_custom_hint(hint)
