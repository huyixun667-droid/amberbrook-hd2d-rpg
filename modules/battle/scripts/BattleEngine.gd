extends RefCounted
class_name BattleEngine
## Pure turn-based combat state machine for Boss: 「幽林古灵·荆棘守卫」.
## Balanced so skilled play defeats the Boss in 5-8 turns with Break & Barrier tactics.

enum Phase {
	INTRO,
	PLAYER_INPUT,
	ANIMATING,
	VICTORY,
	DEFEAT,
}

enum BossIntent {
	THORN_WHIP,
	CHARGE_SPORE_STORM,
	UNLEASH_SPORE_STORM,
	THORN_PIERCE_COMBO,
	REGEN_SHIELD,
	STUNNED,
}

const SKILLS := [
	{
		"id": "flame_slash",
		"name": "炽炎斩",
		"mp_cost": 12,
		"break_power": 1,
		"icon": "icon_flame_slash",
		"tag": "破盾×1 · 火属性",
		"desc": "以烈焰缠绕剑刃猛斩敌人，造成高额火焰伤害并破除 1 层护盾。",
		"type": "attack",
	},
	{
		"id": "dawn_combo",
		"name": "破晓连击",
		"mp_cost": 20,
		"break_power": 2,
		"icon": "icon_dawn_combo",
		"tag": "破盾×2 · 三段斩",
		"desc": "高速挥出三道金色剑气连斩，一次性破除 2 层护盾，破防期伤害惊人！",
		"type": "attack",
	},
	{
		"id": "starlight_heal",
		"name": "星辉治愈",
		"mp_cost": 15,
		"break_power": 0,
		"icon": "icon_starlight_heal",
		"tag": "回复 · 自我治愈",
		"desc": "召唤林间星辉光柱沐浴自身，瞬间恢复大量生命值（约 155 HP）。",
		"type": "heal",
	},
	{
		"id": "holy_barrier",
		"name": "圣光壁垒",
		"mp_cost": 10,
		"break_power": 0,
		"icon": "icon_holy_barrier",
		"tag": "护盾 · 2回合减伤",
		"desc": "展开金色圣光护罩，2 回合内受到的所有伤害降低 50%，可抵御蓄力大招！",
		"type": "buff",
	},
]

# Hero stats
var hero_name: String = "星风旅人"
var hero_max_hp: int = 320
var hero_hp: int = 320
var hero_max_mp: int = 100
var hero_mp: int = 100
var hero_defending: bool = false
var hero_barrier_turns: int = 0

# Boss stats
var boss_name: String = "幽林古灵·荆棘守卫"
var boss_subtitle: String = "ANCIENT THORN WARDEN"
var boss_max_hp: int = 760
var boss_hp: int = 760
var boss_max_shield: int = 3
var boss_shield: int = 3
var boss_broken: bool = false
var boss_charging: bool = false
var boss_enraged: bool = false
var boss_intent: int = BossIntent.THORN_WHIP

# Battle counters & telemetry
var phase: int = Phase.INTRO
var turn_number: int = 1
var boss_ai_step: int = 0
var max_single_hit: int = 0
var total_breaks: int = 0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 20261229


func reset(custom_hero_stats: Dictionary = {}) -> void:
	hero_name = str(custom_hero_stats.get("name", "星风旅人"))
	hero_max_hp = int(custom_hero_stats.get("max_hp", 320))
	hero_hp = int(custom_hero_stats.get("hp", hero_max_hp))
	hero_max_mp = int(custom_hero_stats.get("max_mp", 100))
	hero_mp = int(custom_hero_stats.get("mp", hero_max_mp))
	hero_defending = false
	hero_barrier_turns = 0

	boss_max_hp = 760
	boss_hp = boss_max_hp
	boss_max_shield = 3
	boss_shield = boss_max_shield
	boss_broken = false
	boss_charging = false
	boss_enraged = false
	boss_intent = BossIntent.THORN_WHIP

	phase = Phase.INTRO
	turn_number = 1
	boss_ai_step = 0
	max_single_hit = 0
	total_breaks = 0
	_rng.seed = 20261229


func get_skill(skill_id: String) -> Dictionary:
	for s in SKILLS:
		if s["id"] == skill_id:
			return s
	return {}


func can_afford_skill(skill_id: String) -> bool:
	var sk := get_skill(skill_id)
	if sk.is_empty():
		return false
	return hero_mp >= int(sk["mp_cost"])


func get_intent_label() -> String:
	match boss_intent:
		BossIntent.STUNNED:
			return "已破防眩晕！本回合无法行动，受到伤害 +50%"
		BossIntent.CHARGE_SPORE_STORM:
			return "下回合：正在蓄力「幽冥孢子风暴」！建议破防或开壁垒"
		BossIntent.UNLEASH_SPORE_STORM:
			return "警告！即将释放「幽冥孢子风暴」（高额伤害）！"
		BossIntent.THORN_PIERCE_COMBO:
			return "下回合意图：连环荆棘穿刺（强力攻击）"
		BossIntent.REGEN_SHIELD:
			return "下回合意图：古树再生与荆棘横扫"
		_:
			return "下回合意图：荆棘鞭笞（单体攻击）"


func is_intent_danger() -> bool:
	return boss_intent == BossIntent.UNLEASH_SPORE_STORM or boss_intent == BossIntent.CHARGE_SPORE_STORM


func resolve_player_attack() -> Dictionary:
	hero_defending = false
	var base := _rng.randi_range(50, 58)
	var is_crit := _rng.randf() < 0.18
	var mult := (1.5 if boss_broken else 1.0) * (1.35 if is_crit else 1.0)
	var dmg := int(round(float(base) * mult))
	var mp_gain := mini(14, hero_max_mp - hero_mp)
	hero_mp += mp_gain

	boss_hp = maxi(0, boss_hp - dmg)
	max_single_hit = maxi(max_single_hit, dmg)
	_check_enrage()

	return {
		"action": "attack",
		"hits": [dmg],
		"total_damage": dmg,
		"is_crit": is_crit,
		"mp_gain": mp_gain,
		"shield_broken_amount": 0,
		"triggered_break": false,
		"boss_defeated": boss_hp <= 0,
		"banner": "「%s」发动普通攻击！造成 %d 点伤害%s，回复 %d MP。" % [
			hero_name, dmg, "（暴击！）" if is_crit else "", mp_gain
		],
	}


func resolve_player_defend() -> Dictionary:
	hero_defending = true
	var mp_gain := mini(24, hero_max_mp - hero_mp)
	hero_mp += mp_gain
	return {
		"action": "defend",
		"mp_gain": mp_gain,
		"banner": "「%s」架起防御姿态！本回合减伤 50%%，并回复 %d MP。" % [hero_name, mp_gain],
	}


func resolve_player_skill(skill_id: String) -> Dictionary:
	hero_defending = false
	var sk := get_skill(skill_id)
	if sk.is_empty() or hero_mp < int(sk["mp_cost"]):
		return {"error": "MP 不足"}

	hero_mp -= int(sk["mp_cost"])

	if skill_id == "starlight_heal":
		var heal_amt := _rng.randi_range(148, 165)
		var actual := mini(heal_amt, hero_max_hp - hero_hp)
		hero_hp += actual
		return {
			"action": "skill",
			"skill_id": skill_id,
			"heal": actual,
			"banner": "「%s」咏唱「星辉治愈」！恢复了 %d 点生命值！" % [hero_name, actual],
		}

	if skill_id == "holy_barrier":
		hero_barrier_turns = 2
		return {
			"action": "skill",
			"skill_id": skill_id,
			"barrier_turns": hero_barrier_turns,
			"banner": "「%s」展开「圣光壁垒」！获得 2 回合 50%% 减伤护盾！" % hero_name,
		}

	# Offensive skills: flame_slash & dawn_combo
	var hits: Array[int] = []
	var break_power: int = int(sk["break_power"])
	var is_crit := false

	if skill_id == "flame_slash":
		var base := _rng.randi_range(96, 108)
		is_crit = _rng.randf() < 0.22
		var mult := (1.5 if boss_broken else 1.0) * (1.28 if is_crit else 1.0)
		hits.append(int(round(float(base) * mult)))
	elif skill_id == "dawn_combo":
		is_crit = _rng.randf() < 0.20
		for i in range(3):
			var b := _rng.randi_range(44, 52)
			var m := (1.5 if boss_broken else 1.0) * (1.2 if (is_crit and i == 2) else 1.0)
			hits.append(int(round(float(b) * m)))

	var total_dmg := 0
	for h in hits:
		total_dmg += h

	# Apply shield break
	var shield_removed := 0
	var triggered_break := false
	if not boss_broken and boss_shield > 0 and break_power > 0:
		shield_removed = mini(boss_shield, break_power)
		boss_shield -= shield_removed
		if boss_shield == 0:
			triggered_break = true
			boss_broken = true
			boss_charging = false
			boss_intent = BossIntent.STUNNED
			total_breaks += 1
			# Bonus break shatter damage!
			var bonus := 36
			total_dmg += bonus
			hits[hits.size() - 1] += bonus

	boss_hp = maxi(0, boss_hp - total_dmg)
	max_single_hit = maxi(max_single_hit, total_dmg)
	_check_enrage()

	var banner := ""
	if triggered_break:
		banner = "「%s」施放「%s」！造成 %d 伤害 —— BREAK！击碎护盾，守卫陷入破防眩晕！" % [
			hero_name, sk["name"], total_dmg
		]
	elif shield_removed > 0:
		banner = "「%s」施放「%s」！造成 %d 点伤害，破除 %d 层护盾！" % [
			hero_name, sk["name"], total_dmg, shield_removed
		]
	else:
		banner = "「%s」施放「%s」！趁破防弱点造成 %d 点巨额伤害！" % [
			hero_name, sk["name"], total_dmg
		]

	return {
		"action": "skill",
		"skill_id": skill_id,
		"skill_name": sk["name"],
		"hits": hits,
		"total_damage": total_dmg,
		"is_crit": is_crit,
		"shield_broken_amount": shield_removed,
		"triggered_break": triggered_break,
		"boss_defeated": boss_hp <= 0,
		"banner": banner,
	}


func resolve_boss_turn() -> Dictionary:
	# If Boss was broken, it skips this turn stunned, then recovers shields for next turn!
	if boss_broken:
		boss_broken = false
		boss_charging = false
		boss_shield = boss_max_shield
		_advance_next_intent(true)
		_tick_hero_end_of_turn()
		return {
			"action": "stunned_recover",
			"damage": 0,
			"banner": "「%s」处于破防眩晕无法行动！回合结束后重新凝聚了 3 层护盾。" % boss_name,
		}

	var current_intent := boss_intent
	var result := {}

	match current_intent:
		BossIntent.CHARGE_SPORE_STORM:
			boss_charging = true
			boss_intent = BossIntent.UNLEASH_SPORE_STORM
			result = {
				"action": "charge",
				"damage": 0,
				"banner": "「%s」高举古石双臂，正在蓄力「幽冥孢子风暴」！快破防或开启圣光壁垒！" % boss_name,
			}
		BossIntent.UNLEASH_SPORE_STORM:
			boss_charging = false
			var raw := _rng.randi_range(118, 134) if not boss_enraged else _rng.randi_range(132, 148)
			var final_dmg := _apply_hero_mitigation(raw)
			hero_hp = maxi(0, hero_hp - final_dmg)
			_advance_next_intent(false)
			result = {
				"action": "ultimate",
				"damage": final_dmg,
				"mitigated": final_dmg < raw,
				"hero_defeated": hero_hp <= 0,
				"banner": "「%s」释放「幽冥孢子风暴」！对「%s」造成 %d 点伤害%s！" % [
					boss_name, hero_name, final_dmg, "（已被护盾/防御大幅减伤）" if final_dmg < raw else ""
				],
			}
		BossIntent.THORN_PIERCE_COMBO:
			var raw := _rng.randi_range(60, 70)
			var final_dmg := _apply_hero_mitigation(raw)
			hero_hp = maxi(0, hero_hp - final_dmg)
			_advance_next_intent(false)
			result = {
				"action": "attack",
				"damage": final_dmg,
				"mitigated": final_dmg < raw,
				"hero_defeated": hero_hp <= 0,
				"banner": "「%s」发动「连环荆棘穿刺」！造成 %d 点伤害！" % [boss_name, final_dmg],
			}
		_:
			var raw := _rng.randi_range(46, 56)
			var final_dmg := _apply_hero_mitigation(raw)
			hero_hp = maxi(0, hero_hp - final_dmg)
			_advance_next_intent(false)
			result = {
				"action": "attack",
				"damage": final_dmg,
				"mitigated": final_dmg < raw,
				"hero_defeated": hero_hp <= 0,
				"banner": "「%s」挥舞荆棘巨爪发动「荆棘鞭笞」！造成 %d 点伤害！" % [boss_name, final_dmg],
			}

	_tick_hero_end_of_turn()
	return result


func _apply_hero_mitigation(raw_dmg: int) -> int:
	var dmg := float(raw_dmg)
	if hero_barrier_turns > 0:
		dmg *= 0.5
	if hero_defending:
		dmg *= 0.5
	return maxi(1, int(round(dmg)))


func _tick_hero_end_of_turn() -> void:
	hero_defending = false
	if hero_barrier_turns > 0:
		hero_barrier_turns -= 1
	turn_number += 1


func _check_enrage() -> void:
	if not boss_enraged and boss_hp > 0 and boss_hp <= int(boss_max_hp * 0.5):
		boss_enraged = true


func _advance_next_intent(from_break: bool) -> void:
	boss_ai_step += 1
	if from_break:
		boss_intent = BossIntent.CHARGE_SPORE_STORM if boss_enraged else BossIntent.THORN_WHIP
		return
	if boss_enraged:
		var cycle := boss_ai_step % 2
		boss_intent = BossIntent.CHARGE_SPORE_STORM if cycle == 1 else BossIntent.THORN_PIERCE_COMBO
	else:
		var cycle := boss_ai_step % 3
		if cycle == 1:
			boss_intent = BossIntent.CHARGE_SPORE_STORM
		elif cycle == 2:
			boss_intent = BossIntent.THORN_PIERCE_COMBO
		else:
			boss_intent = BossIntent.THORN_WHIP


func build_victory_rewards() -> Dictionary:
	return {
		"boss_name": boss_name,
		"turns": turn_number,
		"max_hit": max_single_hit,
		"breaks": total_breaks,
		"exp": 480,
		"gold": 350,
		"loot": [
			{"id": "ancient_spirit_core", "name": "幽光古灵核心", "qty": 1, "icon": "icon_loot_core", "rarity": "稀有"},
			{"id": "forest_emblem", "name": "森林徽章", "qty": 1, "icon": "icon_loot_badge", "rarity": "传说"},
		],
	}
