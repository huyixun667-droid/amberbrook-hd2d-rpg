extends Node3D
class_name BattleActor3D
## Crisp HD-2D Sprite3D combatant with pixel-nearest filtering, shadow casting,
## row-based sprite sheet animation, lunge/recoil motion, and hit-flash feedback.

@export var pixel_size: float = 0.042
@export var hframes: int = 6
@export var vframes: int = 6

var sprite: Sprite3D
var base_position: Vector3 = Vector3.ZERO
var _animations: Dictionary = {} # state -> {row, frames, fps, loop}
var _current_state: String = "idle"
var _anim_timer: float = 0.0
var _frame_idx: int = 0
var _flash_timer: float = 0.0
var _flash_color: Color = Color(3.6, 3.6, 3.6, 1.0)
var _base_modulate: Color = Color(1.0, 1.0, 1.0, 1.0)
var _aura_mesh: MeshInstance3D
var _aura_mat: StandardMaterial3D
var _barrier_active: bool = false
var _charge_aura_active: bool = false
var _charge_light: OmniLight3D


func setup(
	sheet_path: String,
	p_hframes: int,
	p_vframes: int,
	p_pixel_size: float,
	anim_defs: Dictionary,
	home_pos: Vector3,
	is_boss: bool = false
) -> void:
	hframes = p_hframes
	vframes = p_vframes
	pixel_size = p_pixel_size
	_animations = anim_defs
	base_position = home_pos
	position = home_pos

	sprite = Sprite3D.new()
	sprite.name = "PixelSprite"
	var tex := load(sheet_path) as Texture2D
	sprite.texture = tex
	sprite.hframes = hframes
	sprite.vframes = vframes
	sprite.pixel_size = pixel_size
	sprite.centered = false
	# Anchor bottom-center of sprite cleanly on the altar floor
	if tex != null:
		var fw := float(tex.get_width()) / float(hframes)
		var fh := float(tex.get_height()) / float(vframes)
		sprite.offset = Vector2(-fw * 0.5, 0.0)
		# Slight lift for crisp shadow contact
		sprite.position = Vector3(0.0, 0.02, 0.0)
		var _unused := fh
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.shaded = true
	sprite.double_sided = true
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.alpha_scissor_threshold = 0.45
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Slight billboard Y so sprite faces the tilted HD-2D camera cleanly
	sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sprite.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	add_child(sprite)

	# Translucent golden barrier / crimson charge aura ring around actor
	_aura_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 2.15 if is_boss else 1.25
	sphere.height = 4.0 if is_boss else 2.4
	sphere.radial_segments = 24
	sphere.rings = 14
	_aura_mesh.mesh = sphere
	_aura_mesh.position = Vector3(0.0, 2.1 if is_boss else 1.15, 0.0)
	_aura_mat = StandardMaterial3D.new()
	_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_aura_mat.albedo_color = Color(0.95, 0.85, 0.35, 0.16)
	_aura_mat.emission_enabled = true
	_aura_mat.emission = Color(1.0, 0.88, 0.42)
	_aura_mat.emission_energy_multiplier = 1.6
	_aura_mesh.material_override = _aura_mat
	_aura_mesh.visible = false
	add_child(_aura_mesh)

	if is_boss:
		_charge_light = OmniLight3D.new()
		_charge_light.position = Vector3(0.0, 2.3, 0.8)
		_charge_light.light_color = Color(0.28, 0.95, 0.82)
		_charge_light.light_energy = 1.8
		_charge_light.omni_range = 6.5
		add_child(_charge_light)

	play_animation("idle", true)


func play_animation(state_name: String, force: bool = false) -> void:
	if not _animations.has(state_name):
		return
	if _current_state == state_name and not force:
		return
	_current_state = state_name
	_anim_timer = 0.0
	_frame_idx = 0
	_apply_frame()


func trigger_hit_flash(color: Color = Color(3.8, 3.8, 3.8, 1.0), duration: float = 0.14) -> void:
	_flash_color = color
	_flash_timer = duration
	if sprite != null:
		sprite.shaded = false
		sprite.modulate = _flash_color


func set_base_tint(tint: Color) -> void:
	_base_modulate = tint
	if _flash_timer <= 0.0 and sprite != null:
		sprite.modulate = _base_modulate


func set_barrier_visual(active: bool) -> void:
	_barrier_active = active
	_update_aura_visual()


func set_charge_visual(active: bool) -> void:
	_charge_aura_active = active
	_update_aura_visual()
	if _charge_light != null:
		if active:
			_charge_light.light_color = Color(1.0, 0.25, 0.28)
			_charge_light.light_energy = 3.8
		else:
			_charge_light.light_color = Color(0.28, 0.95, 0.82)
			_charge_light.light_energy = 1.8


func set_break_light(is_broken: bool) -> void:
	if _charge_light == null:
		return
	if is_broken:
		_charge_light.light_color = Color(0.45, 0.55, 0.65)
		_charge_light.light_energy = 0.5
	elif not _charge_aura_active:
		_charge_light.light_color = Color(0.28, 0.95, 0.82)
		_charge_light.light_energy = 1.8


func _update_aura_visual() -> void:
	if _aura_mesh == null:
		return
	if _charge_aura_active:
		_aura_mesh.visible = true
		_aura_mat.albedo_color = Color(1.0, 0.24, 0.28, 0.15)
		_aura_mat.emission = Color(1.0, 0.22, 0.3)
		_aura_mat.emission_energy_multiplier = 2.0
	elif _barrier_active:
		_aura_mesh.visible = true
		_aura_mat.albedo_color = Color(0.58, 0.86, 1.0, 0.18)
		_aura_mat.emission = Color(1.0, 0.88, 0.42)
		_aura_mat.emission_energy_multiplier = 1.5
	else:
		_aura_mesh.visible = false


func get_center_world_pos() -> Vector3:
	if sprite == null or sprite.texture == null:
		return global_position + Vector3(0.0, 1.4, 0.0)
	var fh := float(sprite.texture.get_height()) / float(vframes)
	return global_position + Vector3(0.0, fh * pixel_size * 0.55, 0.0)


func get_top_world_pos() -> Vector3:
	if sprite == null or sprite.texture == null:
		return global_position + Vector3(0.0, 2.4, 0.0)
	var fh := float(sprite.texture.get_height()) / float(vframes)
	return global_position + Vector3(0.0, fh * pixel_size * 0.92, 0.0)


func lunge_to(target_pos: Vector3, dur: float = 0.22) -> Tween:
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(self, "position", target_pos, dur)
	return tw


func return_home(dur: float = 0.24) -> Tween:
	var tw := create_tween()
	tw.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "position", base_position, dur)
	return tw


func shake_recoil(offset_x: float = 0.45, dur: float = 0.24) -> void:
	var tw := create_tween()
	var p0 := position
	tw.tween_property(self, "position", p0 + Vector3(offset_x, 0.08, 0.0), dur * 0.28)
	tw.tween_property(self, "position", p0 + Vector3(-offset_x * 0.35, 0.0, 0.0), dur * 0.28)
	tw.tween_property(self, "position", p0, dur * 0.44)


func _process(delta: float) -> void:
	if sprite == null:
		return
	# Advance frame animation
	if _animations.has(_current_state):
		var cfg: Dictionary = _animations[_current_state]
		var fps: float = cfg.get("fps", 8.0)
		var count: int = cfg.get("frames", hframes)
		var do_loop: bool = cfg.get("loop", true)
		_anim_timer += delta
		var step := 1.0 / maxf(fps, 0.1)
		if _anim_timer >= step:
			_anim_timer -= step
			if _frame_idx + 1 < count:
				_frame_idx += 1
			elif do_loop:
				_frame_idx = 0
			_apply_frame()

	# Hit flash decay
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			sprite.shaded = true
			sprite.modulate = _base_modulate
		else:
			var t := clampf(_flash_timer / 0.14, 0.0, 1.0)
			sprite.modulate = _base_modulate.lerp(_flash_color, t)

	# Pulse active barrier / charge aura
	if _aura_mesh != null and _aura_mesh.visible:
		var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.045
		_aura_mesh.scale = Vector3(pulse, pulse, pulse)
		_aura_mesh.rotate_y(delta * 0.9)


func _apply_frame() -> void:
	if sprite == null or not _animations.has(_current_state):
		return
	var cfg: Dictionary = _animations[_current_state]
	var row: int = cfg.get("row", 0)
	sprite.frame = row * hframes + clampi(_frame_idx, 0, hframes - 1)
