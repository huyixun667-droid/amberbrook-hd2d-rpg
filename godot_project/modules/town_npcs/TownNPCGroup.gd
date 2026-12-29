class_name TownNPCGroup
extends Node3D
## Stage 3: Mountable Town Outdoor NPC Group (4 original NPCs + Visit Progress HUD).
## Designed for 1-line integration into the Stage 1 Town scene:
##   add_child(preload("res://modules/town_npcs/TownNPCGroup.tscn").instantiate())
##   town_npcs.connect_to_dialogue_ui(dialogue_ui)
##   town_npcs.configure_positions({"alan": ..., "grey": ..., "fiona": ..., "otto": ...})

signal town_progress_changed(visited: int, total: int)
signal all_town_npcs_visited
signal commission_accepted
signal npc_dialogue_started(npc_id: String)
signal npc_dialogue_ended(npc_id: String)

const NPC_SCENE := preload("res://modules/npcs/InteractableNPC.tscn")
const DIALOGUE_UI_SCENE := preload("res://modules/dialogue/DialogueUI.tscn")
const FONT_PATH := "res://modules/dialogue/fonts/NotoSansSC-Medium.ttf"

@export var auto_create_dialogue_ui: bool = true
@export var show_visit_hud: bool = true
@export var hud_offset: Vector2 = Vector2(22, 18)

@export_group("Default Relative Positions")
@export var alan_position: Vector3 = Vector3(-4.2, 0.0, 3.5)
@export var grey_position: Vector3 = Vector3(4.6, 0.0, -0.3)
@export var fiona_position: Vector3 = Vector3(-4.4, 0.0, -1.2)
@export var otto_position: Vector3 = Vector3(0.4, 0.0, -2.2)

var _dialogue_ui: DialogueUI = null
var _npcs: Dictionary = {}
var _hud_layer: CanvasLayer = null
var _count_label: Label = null
var _roster_label: Label = null
var _objective_label: Label = null
var _all_emitted: bool = false
var _commission_emitted: bool = false
var _font: Font = null


func _ready() -> void:
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH) as Font
	_spawn_town_npcs()
	if show_visit_hud:
		_build_visit_hud()
	if auto_create_dialogue_ui and _dialogue_ui == null:
		var ui := _find_existing_dialogue_ui()
		if ui == null:
			ui = DIALOGUE_UI_SCENE.instantiate() as DialogueUI
			add_child(ui)
		connect_to_dialogue_ui(ui)

	var bus := StoryProgress.get_bus()
	if not bus.story_updated.is_connected(_refresh_hud):
		bus.story_updated.connect(_refresh_hud)
	if not bus.flag_changed.is_connected(_on_flag_changed):
		bus.flag_changed.connect(_on_flag_changed)
	_refresh_hud()


func _spawn_town_npcs() -> void:
	var configs := [
		{"id": "alan", "pos": alan_position, "face_left": false},
		{"id": "grey", "pos": grey_position, "face_left": true},
		{"id": "fiona", "pos": fiona_position, "face_left": false},
		{"id": "otto", "pos": otto_position, "face_left": false},
	]
	for cfg in configs:
		var npc := NPC_SCENE.instantiate() as InteractableNPC
		npc.name = "TownNPC_" + str(cfg["id"]).capitalize()
		npc.npc_id = str(cfg["id"])
		npc.position = cfg["pos"]
		npc.face_left = bool(cfg["face_left"])
		npc.interaction_radius = 2.15
		add_child(npc)
		_npcs[npc.npc_id] = npc


func configure_positions(anchors: Dictionary) -> void:
	for npc_id in anchors.keys():
		if _npcs.has(npc_id) and anchors[npc_id] is Vector3:
			(_npcs[npc_id] as Node3D).position = anchors[npc_id]


func get_npc(npc_id: String) -> InteractableNPC:
	return _npcs.get(npc_id, null) as InteractableNPC


func get_all_npcs() -> Array[InteractableNPC]:
	var arr: Array[InteractableNPC] = []
	for v in _npcs.values():
		if v is InteractableNPC:
			arr.append(v)
	return arr


func get_dialogue_ui() -> DialogueUI:
	return _dialogue_ui


func connect_to_dialogue_ui(ui: DialogueUI) -> void:
	_dialogue_ui = ui
	if _dialogue_ui == null:
		return
	for npc in _npcs.values():
		if npc is InteractableNPC:
			npc.bind_dialogue_ui(_dialogue_ui)
	if not _dialogue_ui.dialogue_started.is_connected(_on_dialogue_started):
		_dialogue_ui.dialogue_started.connect(_on_dialogue_started)
	if not _dialogue_ui.dialogue_ended.is_connected(_on_dialogue_ended):
		_dialogue_ui.dialogue_ended.connect(_on_dialogue_ended)


func set_hud_visible(vis: bool) -> void:
	show_visit_hud = vis
	if _hud_layer != null:
		_hud_layer.visible = vis


func _find_existing_dialogue_ui() -> DialogueUI:
	var root := get_tree().current_scene
	if root == null:
		return null
	return _search_ui(root)


func _search_ui(node: Node) -> DialogueUI:
	if node is DialogueUI:
		return node as DialogueUI
	for ch in node.get_children():
		var found := _search_ui(ch)
		if found != null:
			return found
	return null


func _build_visit_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "TownVisitHUD"
	_hud_layer.layer = 21
	add_child(_hud_layer)

	var panel := PanelContainer.new()
	panel.name = "VisitCard"
	panel.position = hud_offset
	panel.custom_minimum_size = Vector2(310, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.115, 0.075, 0.052, 0.90)
	sb.border_color = Color(0.84, 0.66, 0.34, 0.94)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0.03, 0.02, 0.01, 0.55)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = 15
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	_hud_layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	var place := Label.new()
	place.text = "琥珀溪镇拜访"
	if _font:
		place.add_theme_font_override("font", _font)
	place.add_theme_font_size_override("font_size", 18)
	place.add_theme_color_override("font_color", Color(0.99, 0.88, 0.58))
	place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(place)

	_count_label = Label.new()
	_count_label.text = "已拜访镇民: 0/4"
	if _font:
		_count_label.add_theme_font_override("font", _font)
	_count_label.add_theme_font_size_override("font_size", 16)
	_count_label.add_theme_color_override("font_color", Color(0.62, 0.95, 0.74))
	header.add_child(_count_label)

	_roster_label = Label.new()
	_roster_label.text = "◇艾伦  ◇格雷  ◇菲奥娜  ◇老奥托"
	if _font:
		_roster_label.add_theme_font_override("font", _font)
	_roster_label.add_theme_font_size_override("font_size", 13)
	_roster_label.add_theme_color_override("font_color", Color(0.86, 0.80, 0.70))
	vbox.add_child(_roster_label)

	var sep := HSeparator.new()
	var sep_sb := StyleBoxFlat.new()
	sep_sb.bg_color = Color(0.75, 0.58, 0.30, 0.35)
	sep_sb.content_margin_top = 1
	sep_sb.content_margin_bottom = 1
	sep.add_theme_stylebox_override("separator", sep_sb)
	vbox.add_child(sep)

	_objective_label = Label.new()
	_objective_label.text = StoryProgress.get_current_objective()
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _font:
		_objective_label.add_theme_font_override("font", _font)
	_objective_label.add_theme_font_size_override("font_size", 14)
	_objective_label.add_theme_color_override("font_color", Color(0.98, 0.92, 0.80))
	vbox.add_child(_objective_label)


func _refresh_hud() -> void:
	var visited := StoryProgress.get_town_visited_count()
	var total := StoryProgress.get_town_total_count()
	town_progress_changed.emit(visited, total)

	if visited >= total and not _all_emitted:
		_all_emitted = true
		all_town_npcs_visited.emit()

	if _count_label != null:
		_count_label.text = "已拜访镇民: %d/%d" % [visited, total]
		if visited >= total:
			_count_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
		else:
			_count_label.add_theme_color_override("font_color", Color(0.62, 0.95, 0.74))

	if _roster_label != null:
		var labels := [
			["alan", "艾伦"],
			["grey", "格雷"],
			["fiona", "菲奥娜"],
			["otto", "老奥托"],
		]
		var parts: PackedStringArray = []
		for item in labels:
			var mark := "★" if StoryProgress.has_visited(item[0]) else "◇"
			parts.append("%s%s" % [mark, item[1]])
		_roster_label.text = "  ".join(parts)

	if _objective_label != null:
		_objective_label.text = StoryProgress.get_current_objective()


func _on_flag_changed(flag_name: String, value: Variant) -> void:
	if flag_name == "otto_commission_accepted" and bool(value) and not _commission_emitted:
		_commission_emitted = true
		commission_accepted.emit()


func _on_dialogue_started(npc_id: String) -> void:
	npc_dialogue_started.emit(npc_id)


func _on_dialogue_ended(npc_id: String) -> void:
	npc_dialogue_ended.emit(npc_id)
