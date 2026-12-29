# Stage 4 Integration Guide — Forest Trail & HD-2D Advanced Rendering Pack

This module delivers two cleanly isolated, zero-conflict packages under `res://modules/`:

1. **`res://modules/rendering/`** — Reusable **HD-2D Advanced Rendering Upgrade Pack** (compatible with both Desktop `Forward+` and WebGL2 `gl_compatibility`).
2. **`res://modules/forest/`** — Complete **Stage 4 Bioluminescent Forest Trail Exploration Scene** (`ForestTrailScene.tscn`), original pixel-art assets, original mystic forest BGM (`forest_mystic_bgm.wav`), and standalone verification harness.

---

## 1. Applying `HD2DRenderRig` to Town (Stage 1), Forest (Stage 4), and Boss Altar (Stage 5)

`res://modules/rendering/HD2DRenderRig.tscn` (`class_name HD2DRenderRig`) bundles:
- `WorldEnvironment` with ACES tonemapping, HDR Glow/Bloom, Procedural Twilight Sky, and Exponential Depth Fog
- `CameraAttributesPractical` (automatically enables physical DOF on `Forward+` / `Mobile` and disables cleanly with zero warnings on `gl_compatibility` / WebGL2)
- `PostProcessLayer/TiltShiftPostRect` (`CanvasLayer` layer `10`) running `hd2d_tilt_shift_post.gdshader` for WebGL2-safe miniature tilt-shift bokeh, soft highlight bloom lift, warm/cool split-tone color grading, and cinematic vignette.

### Quick Setup in Any 3D Scene (e.g., Stage 1 Town or Stage 5 Boss Arena)

1. Remove or disable any duplicate `WorldEnvironment` node in the target scene.
2. Instance `res://modules/rendering/HD2DRenderRig.tscn` as a child of the scene root.
3. Choose the scene mood via the Inspector (`active_preset`) or in `_ready()`:

```gdscript
@onready var render_rig: HD2DRenderRig = $HD2DRenderRig
@onready var main_camera: Camera3D = $MainCamera

func _ready() -> void:
    render_rig.bind_camera(main_camera)
    # Stage 1 Town: warm golden twilight glow & cozy tilt-shift
    render_rig.apply_preset(HD2DRenderRig.Preset.TOWN_WARM)

    # Stage 4 Forest Trail (default in ForestTrailScene.tscn):
    # render_rig.apply_preset(HD2DRenderRig.Preset.FOREST_MYSTIC)

    # Stage 5 Boss Altar: dramatic deep indigo vs warm firelight contrast
    # render_rig.apply_preset(HD2DRenderRig.Preset.ALTAR_DRAMATIC)
```

For smooth runtime zone mood transitions (already active inside `ForestTrailScene.gd`):

```gdscript
render_rig.transition_to_preset(HD2DRenderRig.Preset.ALTAR_DRAMATIC, 1.4)
```

> **Note on UI CanvasLayers**: `HD2DRenderRig`'s post-process `CanvasLayer` runs on `layer = 10`. Keep gameplay HUD, dialogue boxes, and battle UI on `layer >= 20` so text stays razor-sharp outside tilt-shift blur.

### Reusable Shaders in `res://modules/rendering/`

| Shader | Purpose | WebGL2 (`gl_compatibility`) Ready |
| --- | --- | --- |
| `res://modules/rendering/hd2d_water.gdshader` | Dual-layer scrolling ripple normals, Fresnel rim, simulated warm lantern & bioluminescent water reflections, animated shoreline foam | Yes (no `hint_depth_texture` dependency) |
| `res://modules/rendering/hd2d_mist.gdshader` | Layered drifting ground/canopy FBM mist ribbons with smooth elliptical & grazing-angle fade (zero hard quad edges) | Yes |
| `res://modules/rendering/bioluminescent_flora.gdshader` | Nearest-filtered pixel-art flora shader with gentle wind sway and multi-harmonic asynchronous breathing emission | Yes |
| `res://modules/rendering/hd2d_tilt_shift_post.gdshader` | Miniature tilt-shift DOF blur, highlight bloom lift, split-tone grading, and vignette | Yes |

> **WebGL2 Lighting Tip**: Under `gl_compatibility`, Godot limits each mesh to 8 simultaneous `OmniLight3D`s. Keep large floor slabs split by zone (as done in `ForestTrailScene.tscn`) and budget 4–6 local OmniLights per zone.

---

## 2. Integrating `ForestTrailScene.tscn` into Main Game Flow

Main scene path: **`res://modules/forest/ForestTrailScene.tscn`** (`class_name ForestTrailScene`)

### Signals

Connect these two signals from your central SceneManager / WorldController:

```gdscript
var forest: ForestTrailScene = preload("res://modules/forest/ForestTrailScene.tscn").instantiate()
forest.exit_to_town_requested.connect(_on_return_to_town)
forest.enter_boss_battle_requested.connect(_on_start_boss_battle)
forest.zone_changed.connect(_on_forest_zone_changed) # Optional: "Misty Forest Entrance" / "Bioluminescent Stream" / "Ancient Forest Spirit Altar"
```

- **`exit_to_town_requested()`**: Emitted when the player enters `Triggers/ExitToTownArea` at the South Woodland Archway (`Z = +26.8`).
- **`enter_boss_battle_requested()`**: Emitted when the player approaches `Triggers/EnterBossAltarArea` at the North Ancient Forest Spirit Altar Gate (`Z = -23.8`).

### Replacing `TempTraveler` with Stage 1's Main Player

`ForestTrailScene.tscn` ships with an independent `TempTraveler` (`CharacterBody3D` in group `"player"`) for standalone playtesting. When integrating Stage 1's player scene:

```gdscript
# Call after adding ForestTrailScene to the SceneTree:
# spawn_at accepts "town" (Spawns/SpawnFromTown at Z=+22.8) or "altar" (Spawns/SpawnFromAltar at Z=-20.5)
forest.replace_player(main_player_instance, "town")
```

Requirements for `main_player_instance`:
- Must be a `CharacterBody3D` (or `Node3D` with physics body) added to group `"player"` (so `Area3D` triggers recognize it).
- `ForestTrailScene` automatically binds its `MainCamera` follow target to `active_player`, removes `TempTraveler`, and positions the player at the requested spawn marker.

### Audio & Asset Paths

- Original Mystic Forest BGM: `res://modules/forest/assets/audio/forest_mystic_bgm.wav` (44.1 kHz stereo, 32s seamless loop, auto-played via `ForestBGMPlayer` when `autoplay_bgm = true`).
- All textures reside in `res://modules/forest/assets/textures/` and are 100% original (regenerable via `modules/forest/tools/generate_assets.py`).
- `ForestTrailScene.tscn` can be regenerated cleanly at any time via `modules/forest/tools/build_forest_scene.gd`.

---

## 3. Standalone Verification Harness

- Scene: `res://modules/forest/ForestTrailVerify.tscn`
- Script: `res://modules/forest/scripts/ForestTrailVerify.gd`
- Verified live in Godot 4.8 (`gl_compatibility`, `1280x720`): 0 errors, 0 warnings, solid wall/bridge-railing/altar collision assertions passing, zone & preset transitions verified, and `enter_boss_battle_requested` firing reliably.
- Acceptance screenshots saved to `screenshots/stage4/`:
  - `01_forest_entrance_mist.png`
  - `02_glowing_flora_stream.png`
  - `03_ancient_altar_gate.png`
