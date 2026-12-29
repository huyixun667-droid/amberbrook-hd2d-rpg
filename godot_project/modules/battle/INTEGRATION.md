# Stage 5 — 原创 HD-2D 回合制 Boss 战模块接入说明 (`modules/battle/`)

## 1. 模块目录与隔离说明
本模块所有资产、场景、脚本、着色器、字体、音效与音乐均自包含于 `res://modules/battle/` 下，**零外部依赖、零根目录冲突**，且 100% 兼容 Godot 4 `gl_compatibility`（WebGL2 网页版渲染器）：

- **主入口场景**：`res://modules/battle/BossBattleScene.tscn`（根节点脚本：`BossBattleController`）
- **自动验收运行器**：`res://modules/battle/BattleVerificationRunner.tscn`
- **内嵌中文字体（无需系统字体，WebGL2 直接可用）**：
  - `res://modules/battle/assets/fonts/NotoSansSC-Battle.ttf`
  - `res://modules/battle/assets/fonts/NotoSerifSC-Battle.ttf`
- **核心脚本**：
  - `scripts/BossBattleController.gd` — 战斗总控与外部接入信号
  - `scripts/BattleEngine.gd` — 纯回合制战斗状态机、4 种技能、3 层破防护盾、多阶段 Boss AI
  - `scripts/BattleStage3D.gd` — 3D 古林月影祭坛舞台、动态运镜震屏、全套 `CPUParticles3D` 技能特效
  - `scripts/BattleActor3D.gd` — 原创像素角色/Boss `Sprite3D` 动画与受击闪白
  - `scripts/BattleHUD.gd` — HD-2D 中文战斗 HUD、飘字、战术指南与胜利/战败结算面板
  - `scripts/BattleAudioManager.gd` — Boss 战 BGM、胜利凯旋曲及 14 种原创战斗/UI 音效

---

## 2. 合并接入 API 与信号钩子

在主工程（第 1–4 段世界探索或第 6 段主流程调度器）中加载并切换至 Boss 战场景：

```gdscript
const BOSS_BATTLE_SCENE := preload("res://modules/battle/BossBattleScene.tscn")

func enter_boss_battle(player_data: Dictionary) -> void:
    var battle := BOSS_BATTLE_SCENE.instantiate() as BossBattleController
    add_child(battle)

    # 1. 监听战斗结算信号（胜利或战败时触发，包含经验、金币与战利品）
    battle.battle_completed.connect(_on_boss_battle_completed)

    # 2. 监听结算面板「返回小镇」按钮钩子（可切换回第1段小镇场景）
    battle.return_to_town_requested.connect(_on_return_to_town)

    # 3. 监听「再战一次 / 重新挑战」按钮钩子（模块内部已自动重置战斗状态，此信号用于外部统计或过场）
    battle.retry_requested.connect(_on_boss_battle_retry)

    # 可选：自定义主角属性（若不传则使用默认平衡数值 HP 320 / MP 100）
    # battle.start_battle({
    #     "name": player_data.get("name", "星风旅人"),
    #     "max_hp": player_data.get("max_hp", 320),
    #     "hp": player_data.get("hp", 320),
    #     "max_mp": player_data.get("max_mp", 100),
    #     "mp": player_data.get("mp", 100),
    # })

func _on_boss_battle_completed(victory: bool, rewards: Dictionary) -> void:
    if victory:
        # rewards 结构：
        # {
        #   "boss_name": "幽林古灵·荆棘守卫",
        #   "turns": 8,
        #   "max_hit": 215,
        #   "breaks": 2,
        #   "exp": 480,
        #   "gold": 350,
        #   "loot": [
        #     {"id": "ancient_spirit_core", "name": "幽光古灵核心", "qty": 1, "icon": "icon_loot_core", "rarity": "稀有"},
        #     {"id": "forest_emblem", "name": "森林徽章", "qty": 1, "icon": "icon_loot_badge", "rarity": "传说"}
        #   ]
        # }
        pass

func _on_return_to_town() -> void:
    # 切换回小镇主场景，例如：
    # get_tree().change_scene_to_file("res://modules/town/TownScene.tscn")
    pass

func _on_boss_battle_retry() -> void:
    pass
```

---

## 3. 操作方式与 WebGL2 兼容说明
- **全双端操作**：完整支持**鼠标点击**与**键盘操作**（方向键 / `1`–`4` 快捷键 / `Enter` 或 `Space` 确认 / `Esc` 或右键取消），无需依赖特定平台输入映射（`InputMap`），合入任何 `project.godot` 即可直接游玩。
- **渲染器兼容**：全场景严格适配 `gl_compatibility`（WebGL2），所有粒子均使用 `CPUParticles3D`，后处理使用轻量级 9-tap Tilt-Shift `CanvasLayer` 着色器（位于 HUD 图层之下，保证中文 UI 绝对锐利）。
- **资产再生成（可选）**：所有像素图、音频与子集化字体均附带可复现脚本在 `modules/battle/tools/` 中。
