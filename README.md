# Amberbrook Chronicles HD-2D (琥珀溪镇 · 原创 HD-2D 像素 RPG)

基于 **Godot 4.8 (Forward+ / Web GL Compatibility 预留)** 制作的 100% 原创 HD-2D 像素 RPG。

## 当前进度：第 1 段（小镇场景与酒馆进出）
- **100% 原创美术与音频**：
  - 原创四方向（下/上/左/右）待机与行走像素旅人精灵表（`48x48` 像素、`nearest` 过滤、投影与足底接触阴影）。
  - 原创像素环境贴图与切线空间法线贴图（石板路、砖石墙、半木结构灰泥墙、陶瓦/石板屋顶、橡木地板、酒馆木门与麦穗酒杯招牌、层叠像素树叶、编织地毯等）。
  - 原创合成背景音乐（`bgm_amberbrook_town.wav`、`bgm_tavern_hearth.wav`）与推门/石板/木地板脚步音效（均由 `tools/generate_assets.py` 程序化生成）。
- **HD-2D 三要素**：
  - **暖色灯光**：薄暮斜阳、暖琥珀色街灯/桥灯/门廊灯、发光木格窗、柔和 ACES 色调映射与 Bloom 泛光、飘浮薄暮萤火粒子。
  - **水面反光**：自定义 `water_surface.gdshader`（像素化双层波纹、微光岸沫、桥灯/街灯拉长暖色倒影）叠加 `ReflectionProbe` 真实场景反射。
  - **景深模糊（DOF）**：`HD2DCameraRig` 使用 `CameraAttributesPractical` 动态锁定主角焦平面，实现微缩移轴景深虚化。
- **核心物理与防误触门机制**：
  - 建筑、水岸、桥栏、路灯与边界均配备完整静态碰撞体，角色流畅移动且不穿墙。
  - 金穗酒馆采用 **内凹门廊 + 窄触发区 + 面向门内持续推入判定**（`DoorPortal`），贴前墙横向滑行蹭过门口绝不误进；离开酒馆回到小镇后落在门廊外安全位置并带冷却防回吸。

## 启动与自动化验收
- **Godot 版本**：`Godot 4.8-stable` (`C:\Users\Hu\tools\godot\Godot_v4.8-stable_win64_console.exe`)
- **手动游玩**：
  ```powershell
  & "C:\Users\Hu\tools\godot\Godot_v4.8-stable_win64.exe" --path godot_project
  ```
  操作：`WASD` / 方向键移动，走到金穗酒馆门前居中向内推进开门，进入后走向南侧出口返回小镇。
- **自动化图形验收与截图**：
  ```powershell
  & "C:\Users\Hu\tools\godot\Godot_v4.8-stable_win64_console.exe" --path godot_project -- --verify-stage1
  ```
  截图输出目录：`screenshots/stage1/`（5 张 1280x720 验收截图）。
