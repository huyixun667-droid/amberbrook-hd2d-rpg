extends Node3D
## Integrated Stage 4 Bioluminescent Forest Trail Wrapper.
## Mounts Stage 4's ForestTrailScene, swaps in Stage 1's unified PlayerController (with warm lantern),
## localizes zone banners & trail markers to Chinese, and routes South->Town & North->Boss Battle.

const FOREST_MODULE_SCENE := preload("res://modules/forest/ForestTrailScene.tscn")
const PLAYER_SCRIPT := preload("res://scripts/player/player_controller.gd")
const FONT_PATH := "res://modules/dialogue/fonts/NotoSansSC-Medium.ttf"

const ZONE_CN := {
	"Misty Forest Entrance": "幽光林道 · 迷雾林口",
	"Bioluminescent Stream": "幽光林道 · 荧光溪谷",
	"Ancient Forest Spirit Altar": "幽光林道 · 古林月影祭坛",
}

var forest: ForestTrailScene
var player: PlayerController
var _hud: TownHUD
var _spawn_grace: float = 0.85
var _transition_fired: bool = false
var _font: Font


func _ready() -> void:
	if ResourceLoader.exists(FONT_PATH):
		_font = load(FONT_PATH) as Font

	forest = FOREST_MODULE_SCENE.instantiate() as ForestTrailScene
	forest.name = "Stage4ForestTrail"
	forest.autoplay_bgm = true
	add_child(forest)

	# Hide English ZoneBanner and use unified Chinese TownHUD on layer 20
	forest.set_zone_banner_visible(false)

	_hud = TownHUD.new()
	_hud.name = "ForestHUD"
	add_child(_hud)

	# Create unified Stage 1 Pixel Traveler + warm handheld lantern light for the misty woods
	player = PlayerController.new()
	player.name = "Player"
	player.move_speed = 5.0
	player.surface_type = &"stone"
	player.lock_y_to_zero = false

	var lantern := OmniLight3D.new()
	lantern.name = "TravelerLantern"
	lantern.position = Vector3(0.22, 1.05, 0.25)
	lantern.light_color = Color(1.0, 0.76, 0.38)
	lantern.light_energy = 1.15
	lantern.omni_range = 5.8
	lantern.omni_attenuation = 1.65
	player.add_child(lantern)

	var spawn_at := "altar" if GameState.next_spawn_id == &"from_altar" else "town"
	forest.replace_player(player, spawn_at)
	player.set_facing(&"down" if spawn_at == "altar" else &"up")
	player.set_door_cooldown(0.85)

	_add_trail_signposts()

	forest.exit_to_town_requested.connect(_on_exit_to_town)
	forest.enter_boss_battle_requested.connect(_on_enter_boss_battle)
	forest.zone_changed.connect(_on_zone_changed)
	_on_zone_changed(forest.current_zone)

	GameState.current_scene_id = &"forest"


func _process(delta: float) -> void:
	if _spawn_grace > 0.0:
		_spawn_grace = maxf(0.0, _spawn_grace - delta)


func _add_trail_signposts() -> void:
	var south_lbl := Label3D.new()
	south_lbl.name = "SouthTownSign"
	south_lbl.text = "↓ 返回琥珀溪镇"
	south_lbl.position = Vector3(0.0, 2.55, 25.5)
	south_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	south_lbl.shaded = false
	south_lbl.no_depth_test = true
	south_lbl.font = _font
	south_lbl.font_size = 26
	south_lbl.pixel_size = 0.0062
	south_lbl.modulate = Color(1.0, 0.90, 0.62, 0.92)
	south_lbl.outline_modulate = Color(0.06, 0.05, 0.04, 0.95)
	south_lbl.outline_size = 9
	forest.add_child(south_lbl)

	var north_lbl := Label3D.new()
	north_lbl.name = "NorthBossSign"
	north_lbl.text = "↑ 古林祭坛 · 迎战荆棘守卫"
	north_lbl.position = Vector3(0.0, 2.95, -23.0)
	north_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	north_lbl.shaded = false
	north_lbl.no_depth_test = true
	north_lbl.font = _font
	north_lbl.font_size = 28
	north_lbl.pixel_size = 0.0064
	north_lbl.modulate = Color(0.70, 1.0, 0.94, 0.98)
	north_lbl.outline_modulate = Color(0.04, 0.08, 0.14, 0.98)
	north_lbl.outline_size = 10
	forest.add_child(north_lbl)


func _on_zone_changed(zone_name: String) -> void:
	var title: String = ZONE_CN.get(zone_name, "幽光林道 · 迷雾森林")
	var sub := "荧光植物与迷雾溪谷 · 北端通往月影祭坛"
	if zone_name == "Ancient Forest Spirit Altar":
		sub = "古老灵脉汇聚之地 · 前方步入 Boss 祭坛"
	_hud.set_location(title, sub)


func _on_exit_to_town() -> void:
	if _transition_fired or _spawn_grace > 0.0 or GameState.is_transitioning:
		return
	_transition_fired = true
	player.movement_enabled = false
	player.state = PlayerController.State.TRANSITION
	SceneRouter.transition_to(&"town", &"forest_return", &"down", 0.36)


func _on_enter_boss_battle() -> void:
	if _transition_fired or _spawn_grace > 0.0 or GameState.is_transitioning:
		return
	_transition_fired = true
	player.movement_enabled = false
	player.state = PlayerController.State.TRANSITION
	SceneRouter.transition_to(&"battle", &"default", &"right", 0.42)
