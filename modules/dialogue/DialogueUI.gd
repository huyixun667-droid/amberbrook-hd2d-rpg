class_name DialogueUI
extends CanvasLayer
## Universal HD-2D retro pixel-style Dialogue UI.
## Features:
## - Warm walnut & gilded gold-bordered bottom dialogue frame
## - Crisp CJK font (NotoSansSC-Medium.ttf + SystemFont fallback)
## - Framed 64x64 pixel-art portrait (nearest filter) + floating nameplate
## - Typewriter text reveal + blinking golden continue indicator
## - Branching choice menu with keyboard (Up/Down/W/S/Enter/Space/E/1-4) AND mouse click

signal dialogue_started(npc_id: String)
signal dialogue_ended(npc_id: String)
signal choice_selected(npc_id: String, choice_index: int, choice_data: Dictionary)
signal action_triggered(action_name: String, npc_id: String)

const FONT_PATH := "res://modules/dialogue/fonts/NotoSansSC-Medium.ttf"
const SFX_TYPE_PATH := "res://modules/dialogue/audio/sfx_type.wav"
const SFX_CONFIRM_PATH := "res://modules/dialogue/audio/sfx_confirm.wav"
const SFX_SELECT_PATH := "res://modules/dialogue/audio/sfx_select.wav"

@export var chars_per_second: float = 38.0
@export var enable_sfx: bool = true

var _active: bool = false
var _current_npc_id: String = ""
var _nodes: Dictionary = {}
var _current_node_id: String = ""
var _full_text: String = ""
var _visible_chars_f: float = 0.0
var _typing: bool = false
var _current_choices: Array = []
var _selected_choice: int = 0
var _blink_timer: float = 0.0
var _last_tick_char: int = 0

var _font: Font = null
var _root_control: Control
var _dialog_panel: PanelContainer
var _name_panel: PanelContainer
var _name_label: Label
var _portrait_rect: TextureRect
var _body_label: Label
var _continue_hint: Label
var _choices_panel: PanelContainer
var _choices_vbox: VBoxContainer
var _choice_buttons: Array[Button] = []

var _sfx_type: AudioStreamPlayer
var _sfx_confirm: AudioStreamPlayer
var _sfx_select: AudioStreamPlayer


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_font()
	_setup_audio()
	_build_ui()
	_set_visible_state(false)


func _load_font() -> void:
	var main_font := load(FONT_PATH) as FontFile
	if main_font != null:
		var fallback := SystemFont.new()
		fallback.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Sans-Serif"])
		main_font.fallbacks = [fallback]
		_font = main_font
	else:
		var sys := SystemFont.new()
		sys.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "SimHei", "Sans-Serif"])
		_font = sys


func _setup_audio() -> void:
	_sfx_type = AudioStreamPlayer.new()
	_sfx_type.volume_db = -14.0
	if ResourceLoader.exists(SFX_TYPE_PATH):
		_sfx_type.stream = load(SFX_TYPE_PATH)
	add_child(_sfx_type)

	_sfx_confirm = AudioStreamPlayer.new()
	_sfx_confirm.volume_db = -8.0
	if ResourceLoader.exists(SFX_CONFIRM_PATH):
		_sfx_confirm.stream = load(SFX_CONFIRM_PATH)
	add_child(_sfx_confirm)

	_sfx_select = AudioStreamPlayer.new()
	_sfx_select.volume_db = -10.0
	if ResourceLoader.exists(SFX_SELECT_PATH):
		_sfx_select.stream = load(SFX_SELECT_PATH)
	add_child(_sfx_select)


func _make_box_style(bg: Color, border: Color, border_w: int = 3, radius: int = 6, shadow_sz: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.shadow_color = Color(0.03, 0.02, 0.01, 0.65)
	sb.shadow_size = shadow_sz
	sb.shadow_offset = Vector2(0, 3)
	return sb


func _build_ui() -> void:
	_root_control = Control.new()
	_root_control.name = "DialogueRoot"
	_root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_control)

	# Bottom container anchored cleanly with generous margins
	var bottom_anchor := Control.new()
	bottom_anchor.name = "BottomAnchor"
	bottom_anchor.anchor_left = 0.08
	bottom_anchor.anchor_right = 0.92
	bottom_anchor.anchor_top = 1.0
	bottom_anchor.anchor_bottom = 1.0
	bottom_anchor.offset_top = -226.0
	bottom_anchor.offset_bottom = -24.0
	bottom_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_control.add_child(bottom_anchor)

	# Main warm walnut & gold-bordered dialogue panel
	_dialog_panel = PanelContainer.new()
	_dialog_panel.name = "DialogPanel"
	_dialog_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialog_panel.offset_top = 28.0
	_dialog_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialog_panel.gui_input.connect(_on_panel_gui_input)

	var outer_style := _make_box_style(
		Color(0.115, 0.075, 0.052, 0.94),
		Color(0.84, 0.66, 0.34, 0.96),
		3, 6, 12
	)
	outer_style.content_margin_left = 18
	outer_style.content_margin_right = 20
	outer_style.content_margin_top = 18
	outer_style.content_margin_bottom = 14
	_dialog_panel.add_theme_stylebox_override("panel", outer_style)
	bottom_anchor.add_child(_dialog_panel)

	# Subtle inner decorative gold line border
	var inner_frame := Panel.new()
	inner_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner_frame.offset_left = -12
	inner_frame.offset_top = -12
	inner_frame.offset_right = 14
	inner_frame.offset_bottom = 8
	inner_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inner_sb := _make_box_style(Color(0, 0, 0, 0), Color(0.56, 0.40, 0.20, 0.45), 1, 4, 0)
	inner_frame.add_theme_stylebox_override("panel", inner_sb)
	_dialog_panel.add_child(inner_frame)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 20)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialog_panel.add_child(hbox)

	# Left Portrait Frame (HD crisp pixel art portrait)
	var portrait_frame := PanelContainer.new()
	portrait_frame.custom_minimum_size = Vector2(132, 132)
	portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p_style := _make_box_style(
		Color(0.07, 0.05, 0.04, 1.0),
		Color(0.80, 0.62, 0.32, 0.95),
		3, 4, 4
	)
	p_style.content_margin_left = 4
	p_style.content_margin_right = 4
	p_style.content_margin_top = 4
	p_style.content_margin_bottom = 4
	portrait_frame.add_theme_stylebox_override("panel", p_style)
	hbox.add_child(portrait_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.custom_minimum_size = Vector2(120, 120)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_child(_portrait_rect)

	# Right Text Column
	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 8)
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(text_col)

	_body_label = Label.new()
	_body_label.name = "BodyLabel"
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_label.add_theme_font_override("font", _font)
	_body_label.add_theme_font_size_override("font_size", 22)
	_body_label.add_theme_color_override("font_color", Color(0.97, 0.93, 0.85, 1.0))
	_body_label.add_theme_color_override("font_shadow_color", Color(0.05, 0.03, 0.02, 0.90))
	_body_label.add_theme_constant_override("shadow_offset_x", 1)
	_body_label.add_theme_constant_override("shadow_offset_y", 2)
	_body_label.add_theme_constant_override("line_spacing", 6)
	_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_child(_body_label)

	_continue_hint = Label.new()
	_continue_hint.name = "ContinueHint"
	_continue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_continue_hint.text = "[E / 点击继续] ▼"
	_continue_hint.add_theme_font_override("font", _font)
	_continue_hint.add_theme_font_size_override("font_size", 15)
	_continue_hint.add_theme_color_override("font_color", Color(0.94, 0.77, 0.42, 1.0))
	_continue_hint.add_theme_color_override("font_shadow_color", Color(0.06, 0.03, 0.02, 0.9))
	_continue_hint.add_theme_constant_override("shadow_offset_x", 1)
	_continue_hint.add_theme_constant_override("shadow_offset_y", 1)
	_continue_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_child(_continue_hint)

	# Floating Speaker Nameplate perched on top-left of dialogue frame
	_name_panel = PanelContainer.new()
	_name_panel.name = "Nameplate"
	_name_panel.position = Vector2(22, 2)
	_name_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var np_style := _make_box_style(
		Color(0.20, 0.125, 0.075, 0.98),
		Color(0.90, 0.72, 0.38, 1.0),
		2, 5, 6
	)
	np_style.content_margin_left = 18
	np_style.content_margin_right = 18
	np_style.content_margin_top = 6
	np_style.content_margin_bottom = 6
	_name_panel.add_theme_stylebox_override("panel", np_style)
	bottom_anchor.add_child(_name_panel)

	_name_label = Label.new()
	_name_label.name = "NameLabel"
	_name_label.text = "老板娘 · 梅拉"
	_name_label.add_theme_font_override("font", _font)
	_name_label.add_theme_font_size_override("font_size", 19)
	_name_label.add_theme_color_override("font_color", Color(0.99, 0.88, 0.62, 1.0))
	_name_label.add_theme_color_override("font_shadow_color", Color(0.08, 0.04, 0.02, 0.95))
	_name_label.add_theme_constant_override("shadow_offset_x", 1)
	_name_label.add_theme_constant_override("shadow_offset_y", 1)
	_name_panel.add_child(_name_label)

	# Branching Choices Panel anchored cleanly above right half of dialogue box
	_choices_panel = PanelContainer.new()
	_choices_panel.name = "ChoicesPanel"
	_choices_panel.anchor_left = 1.0
	_choices_panel.anchor_right = 1.0
	_choices_panel.anchor_top = 0.0
	_choices_panel.anchor_bottom = 0.0
	_choices_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_choices_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_choices_panel.offset_right = -4.0
	_choices_panel.offset_bottom = 14.0
	_choices_panel.custom_minimum_size = Vector2(390, 0)
	var cp_style := _make_box_style(
		Color(0.13, 0.085, 0.058, 0.96),
		Color(0.86, 0.68, 0.36, 0.98),
		2, 6, 10
	)
	cp_style.content_margin_left = 12
	cp_style.content_margin_right = 12
	cp_style.content_margin_top = 10
	cp_style.content_margin_bottom = 10
	_choices_panel.add_theme_stylebox_override("panel", cp_style)
	bottom_anchor.add_child(_choices_panel)

	_choices_vbox = VBoxContainer.new()
	_choices_vbox.add_theme_constant_override("separation", 6)
	_choices_panel.add_child(_choices_vbox)


func _set_visible_state(vis: bool) -> void:
	if _root_control:
		_root_control.visible = vis
	if not vis and _choices_panel:
		_choices_panel.visible = false


func is_active() -> bool:
	return _active


func start_dialogue(npc_id: String, start_node: String = "start") -> void:
	var tree := DialogueData.get_dialogue_for_npc(npc_id)
	_current_npc_id = npc_id
	StoryProgress.mark_visited(npc_id)
	start_custom_dialogue(tree, start_node, npc_id)


func start_custom_dialogue(entries: Dictionary, start_node: String = "start", npc_id: String = "") -> void:
	if entries.is_empty():
		return
	_nodes = entries
	_current_npc_id = npc_id
	_active = true
	_set_visible_state(true)
	dialogue_started.emit(_current_npc_id)
	_show_node(start_node)


func close_dialogue() -> void:
	if not _active:
		return
	var ended_id := _current_npc_id
	_active = false
	_typing = false
	_current_choices.clear()
	_set_visible_state(false)
	dialogue_ended.emit(ended_id)


func finish_typing_immediately() -> void:
	if not _active:
		return
	_typing = false
	_visible_chars_f = float(_full_text.length())
	_body_label.visible_characters = -1
	_on_line_reveal_finished()


func _show_node(node_id: String) -> void:
	if node_id.is_empty() or not _nodes.has(node_id):
		close_dialogue()
		return
	_current_node_id = node_id
	var node: Dictionary = _nodes[node_id]

	# Apply any story flags attached to this node
	if node.has("set_flags") and node["set_flags"] is Dictionary:
		for k in node["set_flags"].keys():
			StoryProgress.set_flag(str(k), node["set_flags"][k])

	if node.has("action") and not str(node["action"]).is_empty():
		action_triggered.emit(str(node["action"]), _current_npc_id)

	var speaker_id := str(node.get("speaker", _current_npc_id))
	var profile := DialogueData.get_profile(speaker_id)
	_name_label.text = str(node.get("speaker_name", profile.get("full_name", speaker_id)))
	var accent_col: Color = profile.get("accent", Color(0.98, 0.85, 0.56))
	_name_label.add_theme_color_override("font_color", accent_col.lightened(0.25))

	var portrait_path := str(node.get("portrait", profile.get("portrait", "")))
	if not portrait_path.is_empty() and ResourceLoader.exists(portrait_path):
		_portrait_rect.texture = load(portrait_path)
	else:
		_portrait_rect.texture = null

	_full_text = str(node.get("text", ""))
	_body_label.text = _full_text
	_body_label.visible_characters = 0
	_visible_chars_f = 0.0
	_last_tick_char = 0
	_typing = true
	_current_choices = node.get("choices", [])
	_selected_choice = 0
	_choices_panel.visible = false
	_continue_hint.visible = false


func _on_line_reveal_finished() -> void:
	if _current_choices.size() > 0:
		_populate_choices()
		_choices_panel.visible = true
		_continue_hint.text = "[↑/↓ 选择 · E/点击确认]"
		_continue_hint.visible = true
	else:
		_choices_panel.visible = false
		_continue_hint.text = "[E / 点击继续] ▼"
		_continue_hint.visible = true


func _populate_choices() -> void:
	for child in _choices_vbox.get_children():
		child.queue_free()
	_choice_buttons.clear()

	for i in range(_current_choices.size()):
		var ch: Dictionary = _current_choices[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_override("font", _font)
		btn.add_theme_font_size_override("font_size", 18)
		btn.text = "  %d. %s" % [i + 1, str(ch.get("text", "..."))]
		var idx := i
		btn.mouse_entered.connect(func(): _highlight_choice(idx))
		btn.pressed.connect(func(): _confirm_choice(idx))
		_choices_vbox.add_child(btn)
		_choice_buttons.append(btn)

	_refresh_choice_styles()


func _highlight_choice(idx: int) -> void:
	if idx < 0 or idx >= _choice_buttons.size():
		return
	if _selected_choice != idx:
		_selected_choice = idx
		_play_sfx(_sfx_select)
		_refresh_choice_styles()


func _refresh_choice_styles() -> void:
	for i in range(_choice_buttons.size()):
		var btn := _choice_buttons[i]
		var ch: Dictionary = _current_choices[i]
		var is_sel := (i == _selected_choice)
		if is_sel:
			btn.text = "▶ %d. %s" % [i + 1, str(ch.get("text", "..."))]
			var sb := _make_box_style(
				Color(0.36, 0.23, 0.11, 0.96),
				Color(0.96, 0.79, 0.42, 1.0),
				2, 4, 2
			)
			sb.content_margin_left = 10
			sb.content_margin_right = 12
			sb.content_margin_top = 6
			sb.content_margin_bottom = 6
			btn.add_theme_stylebox_override("normal", sb)
			btn.add_theme_stylebox_override("hover", sb)
			btn.add_theme_stylebox_override("pressed", sb)
			btn.add_theme_color_override("font_color", Color(1.0, 0.95, 0.78, 1.0))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.78, 1.0))
		else:
			btn.text = "   %d. %s" % [i + 1, str(ch.get("text", "..."))]
			var sb := _make_box_style(
				Color(0.18, 0.12, 0.08, 0.78),
				Color(0.48, 0.36, 0.22, 0.60),
				1, 4, 0
			)
			sb.content_margin_left = 10
			sb.content_margin_right = 12
			sb.content_margin_top = 6
			sb.content_margin_bottom = 6
			btn.add_theme_stylebox_override("normal", sb)
			btn.add_theme_stylebox_override("hover", sb)
			btn.add_theme_stylebox_override("pressed", sb)
			btn.add_theme_color_override("font_color", Color(0.88, 0.82, 0.72, 0.95))
			btn.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.78, 1.0))


func _confirm_choice(idx: int) -> void:
	if not _active or _typing or idx < 0 or idx >= _current_choices.size():
		return
	var ch: Dictionary = _current_choices[idx]
	_play_sfx(_sfx_confirm)
	if ch.has("set_flags") and ch["set_flags"] is Dictionary:
		for k in ch["set_flags"].keys():
			StoryProgress.set_flag(str(k), ch["set_flags"][k])
	if ch.has("action") and not str(ch["action"]).is_empty():
		action_triggered.emit(str(ch["action"]), _current_npc_id)
	choice_selected.emit(_current_npc_id, idx, ch)
	var next_id := str(ch.get("next", ""))
	_show_node(next_id)


func _advance_or_complete() -> void:
	if not _active:
		return
	if _typing:
		finish_typing_immediately()
		return
	if _current_choices.size() > 0:
		_confirm_choice(_selected_choice)
		return
	_play_sfx(_sfx_confirm)
	var node: Dictionary = _nodes.get(_current_node_id, {})
	var next_id := str(node.get("next", ""))
	_show_node(next_id)


func _on_panel_gui_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _typing or _current_choices.is_empty():
			_advance_or_complete()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _active:
		return
	if _typing:
		_visible_chars_f += chars_per_second * delta
		var vis_int := int(_visible_chars_f)
		if vis_int >= _full_text.length():
			finish_typing_immediately()
		else:
			_body_label.visible_characters = vis_int
			if vis_int - _last_tick_char >= 2:
				_last_tick_char = vis_int
				_play_sfx(_sfx_type)
	else:
		_blink_timer += delta * 3.8
		var alpha := 0.55 + 0.45 * sin(_blink_timer)
		_continue_hint.modulate = Color(1.0, 1.0, 1.0, alpha)


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev := event as InputEventKey
		var kc: Key = key_ev.keycode
		if not _typing and _current_choices.size() > 0:
			if kc == KEY_UP or kc == KEY_W:
				_highlight_choice((_selected_choice - 1 + _current_choices.size()) % _current_choices.size())
				get_viewport().set_input_as_handled()
				return
			elif kc == KEY_DOWN or kc == KEY_S:
				_highlight_choice((_selected_choice + 1) % _current_choices.size())
				get_viewport().set_input_as_handled()
				return
			elif kc >= KEY_1 and kc <= KEY_4:
				var num_idx: int = int(kc) - int(KEY_1)
				if num_idx < _current_choices.size():
					_confirm_choice(num_idx)
					get_viewport().set_input_as_handled()
					return
		if kc == KEY_E or kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_KP_ENTER:
			_advance_or_complete()
			get_viewport().set_input_as_handled()
			return
		elif kc == KEY_ESCAPE:
			close_dialogue()
			get_viewport().set_input_as_handled()
			return


func _play_sfx(player: AudioStreamPlayer) -> void:
	if not enable_sfx or player == null or player.stream == null:
		return
	player.pitch_scale = randf_range(0.95, 1.06)
	player.play()
