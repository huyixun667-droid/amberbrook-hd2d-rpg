class_name InteractableNPC
extends StaticBody3D
## Reusable HD-2D pixel NPC component with:
## - 4-frame idle pixel sprite sheet (nearest filter, FIXED_Y billboard, shaded)
## - Ground shadow & solid collision cylinder (prevents player clipping)
## - Floating overhead [E] 对话 prompt + unvisited golden quest badge
## - Automatic DialogueUI binding + keyboard (E/Space/Enter) & mouse click support

signal interacted(npc: InteractableNPC, npc_id: String)
signal player_entered_range(npc: InteractableNPC)
signal player_exited_range(npc: InteractableNPC)

const FONT_PATH := "res://modules/dialogue/fonts/NotoSansSC-Medium.ttf"
const SHADOW_TEX_PATH := "res://modules/npcs/assets/npc_shadow.png"
const BUBBLE_TEX_PATH := "res://modules/npcs/assets/icon_speech_bubble.png"
const QUEST_TEX_PATH := "res://modules/npcs/assets/icon_quest_mark.png"

@export var npc_id: String = "mera":
	set(value):
		npc_id = value
		if is_inside_tree():
			_apply_profile()

@export var display_name: String = ""
@export var role_title: String = ""
@export var interaction_radius: float = 2.0
@export var interaction_offset: Vector3 = Vector3.ZERO
@export var sprite_pixel_size: float = 0.036
@export var show_unvisited_marker: bool = true
@export var show_nameplate_3d: bool = true
@export var face_left: bool = false

var _dialogue_ui: DialogueUI = null
var _player_in_range: bool = false
var _anim_time: float = 0.0
var _bob_phase: float = 0.0

var _sprite: Sprite3D
var _shadow: Sprite3D
var _body_collider: CollisionShape3D
var _interact_area: Area3D
var _interact_shape: CollisionShape3D
var _prompt_root: Node3D
var _bubble_sprite: Sprite3D
var _prompt_label: Label3D
var _name_label: Label3D
var _quest_sprite: Sprite3D
var _font: Font = null


func _ready() -> void:
	add_to_group("interactable_npc")
	_bob_phase = randf() * TAU
	_load_font()
	_build_nodes()
	_apply_profile()
	StoryProgress.get_bus().story_updated.connect(_refresh_indicators)
	_refresh_indicators()


func _load_font() -> void:
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH) as Font


func _build_nodes() -> void:
	# Solid physical body collider so player never clips through NPC
	collision_layer = 1
	collision_mask = 1
	_body_collider = CollisionShape3D.new()
	_body_collider.name = "BodyCollision"
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.36
	cyl.height = 1.4
	_body_collider.shape = cyl
	_body_collider.position = Vector3(0, 0.7, 0)
	add_child(_body_collider)

	# Soft elliptical ground shadow
	_shadow = Sprite3D.new()
	_shadow.name = "GroundShadow"
	if ResourceLoader.exists(SHADOW_TEX_PATH):
		_shadow.texture = load(SHADOW_TEX_PATH)
	_shadow.pixel_size = 0.032
	_shadow.axis = Vector3.AXIS_Y
	_shadow.position = Vector3(0, 0.018, 0)
	_shadow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_shadow.shaded = false
	_shadow.transparent = true
	_shadow.render_priority = -1
	add_child(_shadow)

	# Main HD-2D upright billboard pixel sprite
	_sprite = Sprite3D.new()
	_sprite.name = "CharacterSprite"
	_sprite.hframes = 4
	_sprite.vframes = 1
	_sprite.frame = 0
	_sprite.pixel_size = sprite_pixel_size
	_sprite.position = Vector3(0, 20.0 * sprite_pixel_size, 0)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.shaded = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sprite.flip_h = face_left
	add_child(_sprite)

	# Interaction range Area3D (supports optional forward offset e.g. behind bar counter)
	_interact_area = Area3D.new()
	_interact_area.name = "InteractionArea"
	_interact_area.position = interaction_offset
	_interact_area.collision_layer = 2
	_interact_area.collision_mask = 1
	_interact_area.monitoring = true
	_interact_area.monitorable = true
	_interact_area.input_ray_pickable = true
	_interact_area.body_entered.connect(_on_body_entered)
	_interact_area.body_exited.connect(_on_body_exited)
	_interact_area.input_event.connect(_on_area_input_event)
	add_child(_interact_area)

	_interact_shape = CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = interaction_radius
	_interact_shape.shape = sphere
	_interact_shape.position = Vector3(0, 0.85, 0)
	_interact_area.add_child(_interact_shape)

	# Subtle 3D character name label floating gently above head
	_name_label = Label3D.new()
	_name_label.name = "NameLabel3D"
	_name_label.position = Vector3(0, 1.88, 0)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.no_depth_test = false
	_name_label.shaded = false
	_name_label.font = _font
	_name_label.font_size = 28
	_name_label.pixel_size = 0.0062
	_name_label.modulate = Color(1.0, 0.95, 0.82, 0.98)
	_name_label.outline_modulate = Color(0.08, 0.05, 0.03, 0.98)
	_name_label.outline_size = 11
	_name_label.visible = show_nameplate_3d
	add_child(_name_label)

	# Floating Overhead Prompt Anchor (speech bubble + [E] 对话)
	_prompt_root = Node3D.new()
	_prompt_root.name = "PromptAnchor"
	_prompt_root.position = Vector3(0, 2.15, 0)
	add_child(_prompt_root)

	_bubble_sprite = Sprite3D.new()
	_bubble_sprite.name = "SpeechBubble"
	if ResourceLoader.exists(BUBBLE_TEX_PATH):
		_bubble_sprite.texture = load(BUBBLE_TEX_PATH)
	_bubble_sprite.pixel_size = 0.022
	_bubble_sprite.position = Vector3(-0.36, 0.04, 0)
	_bubble_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_bubble_sprite.shaded = false
	_bubble_sprite.no_depth_test = true
	_bubble_sprite.render_priority = 5
	_prompt_root.add_child(_bubble_sprite)

	_prompt_label = Label3D.new()
	_prompt_label.name = "PromptLabel"
	_prompt_label.text = "[E] 对话"
	_prompt_label.position = Vector3(0.16, 0.04, 0)
	_prompt_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt_label.shaded = false
	_prompt_label.no_depth_test = true
	_prompt_label.render_priority = 5
	_prompt_label.font = _font
	_prompt_label.font_size = 28
	_prompt_label.pixel_size = 0.0062
	_prompt_label.modulate = Color(1.0, 0.90, 0.50, 1.0)
	_prompt_label.outline_modulate = Color(0.14, 0.08, 0.04, 0.98)
	_prompt_label.outline_size = 9
	_prompt_root.add_child(_prompt_label)

	# Unvisited / Quest golden exclamation badge
	_quest_sprite = Sprite3D.new()
	_quest_sprite.name = "QuestMarker"
	if ResourceLoader.exists(QUEST_TEX_PATH):
		_quest_sprite.texture = load(QUEST_TEX_PATH)
	_quest_sprite.pixel_size = 0.025
	_quest_sprite.position = Vector3(0, 2.18, 0)
	_quest_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_quest_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_quest_sprite.shaded = false
	_quest_sprite.no_depth_test = true
	_quest_sprite.render_priority = 4
	add_child(_quest_sprite)


func _apply_profile() -> void:
	var profile := DialogueData.get_profile(npc_id)
	if display_name.is_empty():
		display_name = str(profile.get("display_name", npc_id))
	if role_title.is_empty():
		role_title = str(profile.get("role_title", ""))
	var sprite_path := str(profile.get("sprite", ""))
	if _sprite != null and not sprite_path.is_empty() and ResourceLoader.exists(sprite_path):
		_sprite.texture = load(sprite_path)
		_sprite.flip_h = face_left
	if _name_label != null:
		if not role_title.is_empty():
			_name_label.text = "%s %s" % [role_title, display_name]
		else:
			_name_label.text = display_name
		_name_label.visible = show_nameplate_3d
	if _interact_area != null:
		_interact_area.position = interaction_offset
	if _interact_shape != null and _interact_shape.shape is SphereShape3D:
		(_interact_shape.shape as SphereShape3D).radius = interaction_radius


func bind_dialogue_ui(ui: DialogueUI) -> void:
	_dialogue_ui = ui


func is_player_in_range() -> bool:
	return _player_in_range


func set_prompt_forced(visible_flag: bool) -> void:
	_player_in_range = visible_flag
	_refresh_indicators()


func trigger_interact() -> void:
	if _dialogue_ui != null and _dialogue_ui.is_active():
		return
	interacted.emit(self, npc_id)
	var ui := _find_dialogue_ui()
	if ui != null:
		ui.start_dialogue(npc_id)
	_refresh_indicators()


func _find_dialogue_ui() -> DialogueUI:
	if _dialogue_ui != null and is_instance_valid(_dialogue_ui):
		return _dialogue_ui
	var root := get_tree().current_scene
	if root != null:
		var found := _search_dialogue_ui(root)
		if found != null:
			_dialogue_ui = found
			return found
	return null


func _search_dialogue_ui(node: Node) -> DialogueUI:
	if node is DialogueUI:
		return node as DialogueUI
	for child in node.get_children():
		var res := _search_dialogue_ui(child)
		if res != null:
			return res
	return null


func _is_player_body(body: Node) -> bool:
	if body == self:
		return false
	return body.is_in_group("player") or body is CharacterBody3D


func _on_body_entered(body: Node3D) -> void:
	if _is_player_body(body):
		_player_in_range = true
		player_entered_range.emit(self)
		_refresh_indicators()


func _on_body_exited(body: Node3D) -> void:
	if _is_player_body(body):
		_player_in_range = false
		player_exited_range.emit(self)
		_refresh_indicators()


func _on_area_input_event(_camera: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var ui := _find_dialogue_ui()
		if ui != null and ui.is_active():
			return
		trigger_interact()


func _refresh_indicators() -> void:
	if _prompt_root == null or _quest_sprite == null:
		return
	var ui := _find_dialogue_ui()
	var dialog_open := (ui != null and ui.is_active())
	_prompt_root.visible = _player_in_range and not dialog_open
	var unvisited := show_unvisited_marker and not StoryProgress.has_visited(npc_id)
	_quest_sprite.visible = unvisited and not _player_in_range and not dialog_open


func _process(delta: float) -> void:
	_anim_time += delta
	_bob_phase += delta * 3.0

	# 4-frame idle breathing + blink animation
	if _sprite != null:
		var cycle := fmod(_anim_time, 3.2)
		if cycle < 0.85:
			_sprite.frame = 0
		elif cycle < 1.65:
			_sprite.frame = 1
		elif cycle < 2.55:
			_sprite.frame = 2
		elif cycle < 2.75:
			_sprite.frame = 3  # gentle eye blink
		else:
			_sprite.frame = 0

	var bob := sin(_bob_phase) * 0.06
	if _prompt_root != null and _prompt_root.visible:
		_prompt_root.position.y = 2.18 + bob
	if _quest_sprite != null and _quest_sprite.visible:
		_quest_sprite.position.y = 2.20 + bob


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range:
		return
	var ui := _find_dialogue_ui()
	if ui != null and ui.is_active():
		return
	var pressed := false
	if event.is_action_pressed("interact") if InputMap.has_action("interact") else false:
		pressed = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E or event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			pressed = true
	if pressed:
		trigger_interact()
		get_viewport().set_input_as_handled()
