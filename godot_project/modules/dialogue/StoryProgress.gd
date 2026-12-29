class_name StoryProgress
extends RefCounted
## Lightweight static story & NPC visit progress tracker.
## Designed for zero-conflict parallel integration: works without requiring
## an Autoload entry in project.godot, while providing a signal bus for HUDs/scenes.

class ProgressBus:
	extends RefCounted
	signal npc_visited(npc_id: String, town_visited: int, town_total: int)
	signal flag_changed(flag_name: String, value: Variant)
	signal story_updated()

const TOWN_NPC_IDS: Array[String] = ["alan", "grey", "fiona", "otto"]
const TAVERN_NPC_IDS: Array[String] = ["mera", "lorn", "barton"]

static var _bus: ProgressBus = null
static var _visit_counts: Dictionary = {}
static var _flags: Dictionary = {
	"tavern_clue_heard": false,
	"heard_bard_song": false,
	"hunter_tips_received": false,
	"otto_commission_accepted": false,
	"forest_path_unlocked": false,
	"boss_defeated": false,
}


static func get_bus() -> ProgressBus:
	if _bus == null:
		_bus = ProgressBus.new()
	return _bus


static func reset() -> void:
	_visit_counts.clear()
	_flags = {
		"tavern_clue_heard": false,
		"heard_bard_song": false,
		"hunter_tips_received": false,
		"otto_commission_accepted": false,
		"forest_path_unlocked": false,
		"boss_defeated": false,
	}
	get_bus().story_updated.emit()


static func mark_visited(npc_id: String) -> void:
	var prev: int = int(_visit_counts.get(npc_id, 0))
	_visit_counts[npc_id] = prev + 1
	var bus := get_bus()
	bus.npc_visited.emit(npc_id, get_town_visited_count(), get_town_total_count())
	bus.story_updated.emit()


static func get_talk_count(npc_id: String) -> int:
	return int(_visit_counts.get(npc_id, 0))


static func has_visited(npc_id: String) -> bool:
	return get_talk_count(npc_id) > 0


static func set_flag(flag_name: String, value: Variant = true) -> void:
	var old_val: Variant = _flags.get(flag_name, null)
	if old_val == value:
		return
	_flags[flag_name] = value
	var bus := get_bus()
	bus.flag_changed.emit(flag_name, value)
	bus.story_updated.emit()


static func get_flag(flag_name: String, default_value: Variant = false) -> Variant:
	return _flags.get(flag_name, default_value)


static func get_town_visited_count() -> int:
	var count := 0
	for id in TOWN_NPC_IDS:
		if has_visited(id):
			count += 1
	return count


static func get_town_total_count() -> int:
	return TOWN_NPC_IDS.size()


static func is_town_npc(npc_id: String) -> bool:
	return TOWN_NPC_IDS.has(npc_id)


static func get_current_objective() -> String:
	if get_flag("boss_defeated", false):
		return "★ 已击败「荆棘守卫」！可向镇民分享捷报或再次挑战祭坛"
	if get_flag("otto_commission_accepted", false):
		return "目标：前往镇北「幽光林道」调查林灵异象"
	if get_flag("tavern_clue_heard", false):
		return "目标：向广场上的镇长老奥托汇报林道线索"
	return "目标：拜访小镇居民，推门进入酒馆打听异象线索"
