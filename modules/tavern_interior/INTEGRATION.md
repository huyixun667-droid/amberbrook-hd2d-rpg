# Stage 2 + Stage 3 合并接入指南 (`INTEGRATION.md`)

本分支 (`stage2-3-npcs`) 交付了 100% 原创的 **通用 HD-2D 对话系统**、**7 名原创像素 NPC 资产与组件**、**第2段精装酒馆内部 (`TavernInterior.tscn`)** 及 **第3段小镇室外 NPC 拜访组件 (`TownNPCGroup.tscn`)**。

所有文件均严格隔离于以下目录，未修改仓库根目录 `project.godot`：
- `modules/dialogue/` — 通用 HD-2D 对话窗 (`DialogueUI.tscn/.gd`)、剧情对话库 (`DialogueData.gd`)、无 Autoload 依赖的剧情进度追踪器 (`StoryProgress.gd`)、内置精简中文字体与对话音效
- `modules/npcs/` — 7 名原创像素 NPC（4 帧待机精灵表 + 64x64 像素立绘）及通用可交互组件 (`InteractableNPC.tscn/.gd`)
- `modules/tavern_interior/` — 第2段暖炉旅馆 3D 场景 (`TavernInterior.tscn/.gd`)、原创像素材质、原创鲁特琴 BGM (`tavern_bgm.wav`) 与独立验收场景 (`test_tavern_interior.tscn`)
- `modules/town_npcs/` — 第3段小镇 4 名室外 NPC 挂载组件 + 左上角拜访进度 HUD (`TownNPCGroup.tscn/.gd`) 与独立验收广场 (`test_town_npcs.tscn`)
- `screenshots/stage2_3/` — Godot 4 `gl_compatibility` 实机渲染验收截图（1280x720）

---

## 1. 中文字体与渲染兼容说明
- **字体路径**：`res://modules/dialogue/fonts/NotoSansSC-Medium.ttf`（由开源 Google Noto Sans SC 提取的静态 Medium 字重，包含完整 ASCII + GB2312 共 8,205 字形，仅 2.32 MB，支持原生端与第 6 段 WebGL2 网页版清晰渲染无方框乱码；代码内自动挂接 `SystemFont` 作为生僻字回退）。
- **渲染器兼容**：全部材质、灯光、粒子（使用 `CPUParticles3D`）、`WorldEnvironment` 与 3D Sprite 均在 Godot 4 `gl_compatibility`（OpenGL 3.3 / WebGL2）下实机验证通过，无 Vulkan 专属依赖。

---

## 2. Input Action 与键鼠交互约定
本模块 **不强制依赖** `project.godot` 中的自定义 InputMap（开箱即用），同时也兼容标准动作名：
- **交互触发**：若主工程定义了 Input Action `"interact"`，自动优先响应；否则自动响应键盘 `E` / `Space` / `Enter` 以及 **鼠标直接点击 NPC / 出口门**。
- **对话窗操作**：
  - 推进/瞬间补全打字：`E`、`Space`、`Enter`、或 **鼠标左键点击对话面板**
  - 分支选择：`↑/↓`、`W/S`、数字键 `1~4`、或 **鼠标悬停并直接点击选项按钮**
  - 退出对话：`Esc`
- **主角识别**：`InteractableNPC` 与酒馆出口触发区自动识别位于 `"player"` Group 的节点，或任意 `CharacterBody3D` 玩家节点。建议主工程将玩家节点加入 `"player"` 组，并在 `DialogueUI.is_active()` 为 `true` 时暂停玩家移动。

---

## 3. 接入第 2 段：暖炉旅馆 (`TavernInterior.tscn`)

场景路径：`res://modules/tavern_interior/TavernInterior.tscn`

```gdscript
const TAVERN_SCENE := preload("res://modules/tavern_interior/TavernInterior.tscn")

var tavern := TAVERN_SCENE.instantiate() as TavernInterior
# 若主工程已有全局 DialogueUI，可关闭自动创建并注入：
# tavern.auto_create_dialogue_ui = false
add_child(tavern)
# tavern.bind_dialogue_ui(global_dialogue_ui)

# 将玩家放置于南部木门内出生点：
player.global_position = tavern.get_spawn_point()  # Vector3(0, 0, 3.2)

# 监听出口木门信号，平滑切回小镇酒馆门口：
tavern.exit_to_town_requested.connect(_on_return_to_town_from_tavern)
```

### 酒馆内置信号与方法
- `signal exit_to_town_requested` — 玩家靠近南部木门按 `E`/点击出口时触发。
- `signal npc_dialogue_started(npc_id: String)` / `signal npc_dialogue_ended(npc_id: String)` — 便于主工程冻结/恢复主角移动。
- `get_spawn_point() -> Vector3` — 返回酒馆入口内侧安全出生点。
- `get_npc(npc_id: String) -> InteractableNPC` — 可获取 `"mera"`（老板娘梅拉）、`"lorn"`（吟游诗人洛恩）、`"barton"`（老猎人巴顿）。
- `get_dialogue_ui() -> DialogueUI` / `bind_dialogue_ui(ui: DialogueUI)`。

---

## 4. 接入第 3 段：小镇 NPC 拜访组件 (`TownNPCGroup.tscn`)

场景路径：`res://modules/town_npcs/TownNPCGroup.tscn`

一行即可挂载进第 1 段小镇主场景，并支持按小镇实际布局重定向 4 名 NPC 坐标：

```gdscript
const TOWN_NPCS_SCENE := preload("res://modules/town_npcs/TownNPCGroup.tscn")

var town_npcs := TOWN_NPCS_SCENE.instantiate() as TownNPCGroup
add_child(town_npcs)

# 可选：按第1段小镇实际地标坐标重定位 4 名室外 NPC
town_npcs.configure_positions({
    "alan": town_gate_marker.global_position,     # 镇口守卫 艾伦
    "grey": smithy_marker.global_position,        # 铁匠 格雷
    "fiona": riverside_marker.global_position,    # 草药师 菲奥娜
    "otto": plaza_center_marker.global_position,  # 镇长 老奥托
})

# 可选：绑定主工程共用 DialogueUI（默认会自动查找或创建）
# town_npcs.connect_to_dialogue_ui(global_dialogue_ui)

# 监听主线委托信号（可用于解锁北侧「幽光林道」入口！）
town_npcs.commission_accepted.connect(_on_forest_quest_unlocked)
town_npcs.all_town_npcs_visited.connect(_on_all_villagers_greeted)
```

---

## 5. 剧情状态互通 (`StoryProgress`) — 衔接第 4/5 段

`StoryProgress`（`res://modules/dialogue/StoryProgress.gd`）使用 Godot 4 静态状态 + 信号总线设计，**无需在 `project.godot` 注册 Autoload**，全工程任意脚本均可直接读写：

- `StoryProgress.get_flag("tavern_clue_heard")` — 是否在酒馆打听到「幽光林道与古老林灵」线索
- `StoryProgress.get_flag("heard_bard_song")` — 是否在吟游诗人洛恩处点歌
- `StoryProgress.get_flag("hunter_tips_received")` — 是否从老猎人巴顿处获得林道战斗建议
- `StoryProgress.get_flag("otto_commission_accepted")` — 是否已接受镇长老奥托的北侧林道调查委托
- `StoryProgress.get_flag("forest_path_unlocked")` — 是否已解锁前往第 4 段「幽光林道」的主线许可
- `StoryProgress.get_town_visited_count()` / `StoryProgress.get_town_total_count()` — 小镇室外拜访进度（0~4）
- `StoryProgress.get_bus().story_updated` / `flag_changed` / `npc_visited` — 实时状态变化信号

---

## 6. 独立验收场景
- 酒馆内部验收：`res://modules/tavern_interior/test_tavern_interior.tscn`（附加 `-- --capture-tavern` 自动运行碰撞、对话、分支、信号验收并截屏）
- 小镇 NPC 验收：`res://modules/town_npcs/test_town_npcs.tscn`（附加 `-- --capture-town` 自动运行拜访 HUD、镇长委托对话与信号验收并截屏）
