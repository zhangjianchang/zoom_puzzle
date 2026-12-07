# M0：缩放原型 + 发布流水线 · 实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**目标（Goal）：** 做出一个可运行的无限缩放原型：3 个灰盒画面互相嵌套，含 1 处闭环，可以对比点击缩放和滚轮手动缩放两种操作，带快照和性能面板。同时打通"CI → Steam beta 分支 → itch 网页版"这条发布流水线，验证技术方案里风险最大的部分。

**架构（Architecture）：** 逻辑层由纯 GDScript 类组成，headless 模式下可以测试：WorldGraph、ZoomMath、NavStack、LivePlanner、GameState。表现层只有一个 `ZoomNavigator`：它持有唯一的 Camera2D，管理"外层、当前、直接内层"这几个实时画面，转场结束后提升根节点；更深的层级交给 `SnapshotCache`，用两个 SubViewport 轮流渲染快照。平台层通过 `PlatformService` 隔离 GodotSteam。

**技术栈（Tech Stack）：** Godot 4.7.2 stable · GDScript（静态类型）· Compatibility 渲染器 · GUT 9.x（单元测试）· GodotSteam GDExtension（4.4+ 版）· GitHub Actions · game-ci/steam-deploy · itch butler

**设计文档（Spec）：** `docs/技术方案.md`（v0.4）。执行时请同时阅读第 6 节（无限缩放系统）和第 10–12 节。

## 全局约束

- 引擎锁定 **Godot 4.7.2 stable**；渲染器 `gl_compatibility`（PC 和 Web 都用这个）。
- 只用 GDScript，所有变量、参数、返回值都写**静态类型**。
- 画面逻辑画布 `FRAME_SIZE = Vector2(1920, 1200)`（16:10）。
- 项目视口设为 1920×1080，`stretch/mode = canvas_items`，`stretch/aspect = keep_width`。这样 16:9 屏幕显示画布中间的 1920×1080；16:10 屏幕显示完整的 1920×1200；更宽的屏幕左右加黑边。
- 入口矩形必须是 **16:10**（宽高比误差 ≤ 1%），单次缩放倍率 **≤ 4**（入口宽度 ≥ 480），每个画面 **≤ 3 个入口**。
- 实时画面 ≤ 5 个，构成为：外层 1 个 + 当前 1 个 + 当前画面的直接内层。同一个 frame_id 同时只能有 1 个实时实例，冲突时的优先级是：当前 > 外层 > 内层，冲突的那一处改用快照。
- 导航栈上限 32 层；如果放大进入的画面已经在栈里出现过，就把栈截断到那个位置。
- **画面内禁止使用 `clip_children` 和 `CanvasModulate`**；整个画面需要调色时，只调 `Art` 节点的 `modulate`。
- 灯光槽位：OUTER=0、CURRENT=1、INNER_0..2=2..4，对应的遮罩位是 `1 << (slot + 1)`。
- 转场过程中不加载、不实例化任何资源；新的直接内层等转场结束后，再逐帧实例化，每帧最多 1 个。
- Web 导出用单线程（Thread Support 关闭），并且不能包含 `addons/godotsteam/*`。
- 开发用的 `steam_appid.txt` 不能出现在任何导出包里。
- 项目代号先用 `ProjectZoom`，正式名定下来以后统一替换。

## 需要人工完成的前置事项（不能由 agent 代办）

| 编号 | 事项 | 在哪个任务之前完成 |
|---|---|---|
| H1 | 创建 GitHub 仓库并开启 Git LFS | Task 1 |
| H2 | 注册 Steamworks（支付 100 美元），拿到 App ID 和 Windows、Linux 两个 Depot ID；在后台创建 `beta` 分支和测试成就 `ACH_M0_LOOP`；准备一个开了 Steam Guard 的构建账号，导出它的 `config.vdf` | Task 15 |
| H3 | 在 itch.io 创建项目页（类型选 HTML），生成 butler API Key | Task 15 |
| H4 | 在 GitHub Secrets 里配置 `STEAM_USERNAME`、`STEAM_CONFIG_VDF`、`STEAM_APP_ID`、`STEAM_DEPOT_WIN`、`STEAM_DEPOT_LINUX`、`BUTLER_API_KEY`、`ITCH_TARGET`（格式为 `user/game`） | Task 15 |
| H5 | 准备一台 Steam Deck 用于真机测试 | Task 16 |

## Review Focus（测试之外最可能出问题的 5 处）

1. **转场进行中又收到输入**（再次点击入口、点右键、滚动滚轮）：应该忽略这次输入，状态不能变。→ Task 8 测试 `test_input_ignored_while_transitioning`
2. **在没有外层的根画面上缩小**（导航栈为空，并且 `outer` 为空或无效）：`zoom_out()` 返回 false，不报错。→ Task 8 测试 `test_zoom_out_without_outer_returns_false`
3. **停在当前画面时，内层入口的显示条件被状态标记改变**：不需要重新进入画面，内层就应该在实时画面、遮盖图和快照之间切换到正确的状态。→ Task 8 测试 `test_portal_visibility_reacts_to_flag`
4. **滚轮来回反向滚动，或者滚过了两端**：进度要限制在 [0, 1] 之间，不能翻转或跳变。→ Task 11 测试 `test_scrub_clamps_and_reverses`
5. **同一个画面既是外层，又是当前画面某个入口的目标**（闭环加隐藏入口的情况）：那个入口必须显示快照，不能实例化第二份。→ Task 6 测试 `test_conflict_outer_vs_inner_uses_snapshot`

---

## 文件结构

```
ProjectZoom/
├─ project.godot
├─ .gitattributes  .gitignore
├─ addons/gut/                    # Task 1 引入（vendored）
├─ addons/godotsteam/             # Task 13 引入（vendored，二进制文件走 LFS）
├─ core/
│  ├─ game_state.gd               # Autoload "GameState"
│  └─ platform/
│     ├─ platform_service.gd      # Autoload "PlatformService"
│     ├─ null_platform.gd
│     └─ steam_platform.gd
├─ zoom/
│  ├─ zoom_const.gd               # 常量
│  ├─ portal_def.gd  frame_def.gd  world_graph.gd
│  ├─ zoom_math.gd  camera_pose.gd
│  ├─ nav_stack.gd
│  ├─ live_planner.gd  live_plan.gd
│  ├─ light_slots.gd
│  ├─ frame.gd  zoom_portal.gd  graybox_art.gd
│  ├─ zoom_navigator.gd
│  └─ snapshot_cache.gd
├─ frames/
│  ├─ f_a/frame.tscn  f_b/frame.tscn  f_c/frame.tscn
├─ data/
│  ├─ frames/f_a.tres  f_b.tres  f_c.tres
│  └─ world_graph.tres
├─ debug/
│  ├─ perf_hud.gd  perf_hud.tscn
│  └─ auto_tour.gd
├─ main.gd  main.tscn
├─ tests/
│  ├─ unit/       test_game_state.gd test_world_graph.gd test_zoom_math.gd
│  │              test_nav_stack.gd test_live_planner.gd test_light_slots.gd
│  │              test_platform.gd test_project_settings.gd
│  └─ integration/ test_zoom_navigator.gd test_snapshot_cache.gd test_scrub.gd
├─ tools/ci/run_tests.sh  tools/ci/install_godot.sh
├─ .github/workflows/ci.yml  release.yml
├─ export_presets.cfg
└─ docs/m0-report.md              # Task 16 输出
```

**灰盒画面数据**（Task 7 使用，下面的数值都是确定值）：

| 画面 | outer | 入口 | rect | target | 说明 |
|---|---|---|---|---|---|
| f_a（start） | f_c | `a_to_b` | `Rect2(640, 400, 640, 400)` | f_b | 倍率 3 |
| f_a | | `a_secret` | `Rect2(120, 120, 480, 300)` | f_c | `visible_when = [&"debug.secret_open"]`，带 cover；用来测试和外层冲突的情况 |
| f_b | f_a | `b_to_c` | `Rect2(1100, 300, 480, 300)` | f_c | 倍率 4 |
| f_c | f_b | `c_to_a` | `Rect2(200, 700, 800, 500)` | f_a | 倍率 2.4，**闭环** |

---

### Task 1：项目骨架、测试框架、仓库规范

**Files:**
- Create: `project.godot`、`.gitattributes`、`.gitignore`、`tools/ci/run_tests.sh`、`addons/gut/`（GUT 9.x，从 Asset Library 或官方仓库获取支持 Godot 4.7 的版本）
- Test: `tests/unit/test_project_settings.gd`

**Interfaces:**
- Produces: `tools/ci/run_tests.sh` 运行全部测试，失败时退出码非 0；后续所有任务都用它验证。

- [ ] **Step 1：写失败测试**

```gdscript
extends GutTest
func test_renderer_is_compatibility():
    assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "gl_compatibility")
func test_stretch_settings():
    assert_eq(ProjectSettings.get_setting("display/window/size/viewport_width"), 1920)
    assert_eq(ProjectSettings.get_setting("display/window/size/viewport_height"), 1080)
    assert_eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items")
    assert_eq(ProjectSettings.get_setting("display/window/stretch/aspect"), "keep_width")
```

- [ ] **Step 2：运行测试，确认失败**
  运行：`tools/ci/run_tests.sh`
  预期：FAIL。renderer 默认值不是 gl_compatibility，aspect 默认值不是 keep_width。

- [ ] **Step 3：配置项目**
  - 在 `project.godot` 里设置以上 4 组值。
  - `run_tests.sh` 的内容是 `"${GODOT:-godot}" --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`。
  - `.gitignore` 忽略 `.godot/`、`build/`。
  - `.gitattributes` 让 `*.png *.psd *.kra *.wav *.ogg *.so *.dll *.dylib *.framework/**` 走 LFS。

- [ ] **Step 4：运行测试，确认通过**
  运行：`tools/ci/run_tests.sh`，预期：全部 PASS，退出码 0。

- [ ] **Step 5：提交**
  `git add -A && git commit -m "chore: project skeleton, GUT, LFS rules"`

---

### Task 2：GameState（M0 最小版）

**Files:** Create `core/game_state.gd`（在 project.godot 里注册为 Autoload `GameState`）· Test `tests/unit/test_game_state.gd`

**Interfaces:**
- Produces：`signal flag_changed(key: StringName, value: Variant)`；`set_flag(key: StringName, value: Variant = true) -> void`；`get_flag(key: StringName, default: Variant = false) -> Variant`；`has_all(keys: Array[StringName]) -> bool`；`reset() -> void`

- [ ] **Step 1：写失败测试**：
  - `test_default_false`：`get_flag(&"x")` 返回 false。
  - `test_set_emits_once`：`set_flag(&"x")` 触发一次 `flag_changed(&"x", true)`。
  - `test_same_value_no_emit`：用相同的值再设一次，不触发信号。
  - `test_has_all`：`has_all([&"x", &"y"])` 只有在两个标记都为真时才返回 true。
  - `test_reset_clears`：`reset()` 之后所有标记恢复默认。
- [ ] **Step 2：运行测试，确认失败**（`tools/ci/run_tests.sh`，预期 FAIL：GameState 未定义）
- [ ] **Step 3：实现。** 用 `Dictionary[StringName, Variant]` 存储；值和旧值相同时不发信号。
- [ ] **Step 4：运行测试，确认通过**
- [ ] **Step 5：提交** `feat(core): minimal GameState`

---

### Task 3：WorldGraph 数据结构与校验

**Files:** Create `zoom/zoom_const.gd`、`zoom/portal_def.gd`、`zoom/frame_def.gd`、`zoom/world_graph.gd` · Test `tests/unit/test_world_graph.gd`

**Interfaces:**
- Produces：
  - `class_name ZoomConst`：`const FRAME_SIZE := Vector2(1920, 1200)`、`MAX_RATIO := 4.0`、`MAX_PORTALS := 3`、`ASPECT_TOL := 0.01`、`NAV_STACK_MAX := 32`、`SNAPSHOT_SIZE := Vector2i(480, 300)`
  - `class_name PortalDef extends Resource`：`@export var id: StringName`、`rect: Rect2`、`target: StringName`、`visible_when: Array[StringName]`、`enabled_when: Array[StringName]`、`cover: Texture2D`
  - `class_name FrameDef extends Resource`：`@export var id: StringName`、`scene: PackedScene`、`outer: StringName`、`portals: Array[PortalDef]`、`name_key: String`
  - `class_name WorldGraph extends Resource`：`@export var start: StringName`、`frames: Array[FrameDef]`；`get_frame(id: StringName) -> FrameDef`（找不到时返回 null）；`get_portal(frame_id: StringName, portal_id: StringName) -> PortalDef`；`validate() -> PackedStringArray`（返回错误列表，为空表示合法）

- [ ] **Step 1：写失败测试**：先在测试里用代码构造上文"灰盒画面数据"表格对应的合法图，然后逐条验证：
  - `test_valid_graph_has_no_errors`：`validate()` 返回的列表为空。
  - `test_bad_aspect`：把 `a_to_b` 的 rect 改成 `Rect2(640,400,640,360)`，错误信息里应包含 `"aspect"`。
  - `test_ratio_over_4`：rect 改成 `Rect2(0,0,400,250)`（倍率 4.8），错误信息包含 `"ratio"`。
  - `test_too_many_portals`：f_a 有 4 个入口时，错误信息包含 `"portals"`。
  - `test_missing_target`：target 指向 `&"nope"` 时，错误信息包含 `"target"`。
  - `test_missing_outer`：outer 指向不存在的画面时，错误信息包含 `"outer"`。
  - `test_unreachable`：额外加一个 f_d，但没有任何入口指向它，错误信息包含 `"unreachable"`。
  - 补充规则：outer 为空是允许的，表示这个画面是根、不能再缩小。
- [ ] **Step 2：运行测试，确认失败**
- [ ] **Step 3：实现 `validate()`。** 倍率的算法是 `FRAME_SIZE.x / rect.size.x`。可达性检查从 `start` 出发做 BFS，沿入口的 target 和 outer 两种边走。
- [ ] **Step 4：运行测试，确认通过**
- [ ] **Step 5：提交** `feat(zoom): WorldGraph defs and validation`

---

### Task 4：ZoomMath（相机路径与坐标重置）

**Files:** Create `zoom/camera_pose.gd`、`zoom/zoom_math.gd` · Test `tests/unit/test_zoom_math.gd`

**Interfaces:**
- Produces：
  - `class_name CameraPose extends RefCounted`：`var position: Vector2`、`var zoom: float`
  - `class_name ZoomMath`，全部是静态方法：
    - `portal_scale(rect: Rect2) -> float`
    - `child_local_transform(rect: Rect2) -> Transform2D`
    - `outer_transform_for(rect: Rect2) -> Transform2D`
    - `fixed_point(rect: Rect2) -> Vector2`
    - `camera_at(t: float, rect: Rect2) -> CameraPose`

**算法**（实现者无法从函数签名推出来，所以这里给出）：t=0 时相机看到整个当前画面（位置在画面中心，zoom 为 1）；t=1 时入口矩形正好填满屏幕。zoom 在对数空间里插值，同时保持缩放不动点 p 在屏幕上的位置不变，这样画面不会漂移。

```gdscript
static func fixed_point(rect: Rect2) -> Vector2:
    var s := portal_scale(rect)            # rect.size.x / FRAME_SIZE.x
    return rect.position / (1.0 - s)
static func camera_at(t: float, rect: Rect2) -> CameraPose:
    var s := portal_scale(rect)
    var z := exp(lerpf(0.0, log(1.0 / s), clampf(t, 0.0, 1.0)))
    var c0 := ZoomConst.FRAME_SIZE * 0.5
    var p := fixed_point(rect)
    var pose := CameraPose.new()
    pose.zoom = z
    pose.position = p - (p - c0) / z
    return pose
```

- [ ] **Step 1：写失败测试**（`assert_almost_eq` 的误差统一用 0.01）：
  - `test_scale`：`portal_scale(Rect2(640,400,640,400))` ≈ 1/3。
  - `test_fixed_point_centered`：`fixed_point(Rect2(640,400,640,400))` ≈ `Vector2(960,600)`。
  - `test_camera_end_centered`：`camera_at(1, Rect2(640,400,640,400))` 的 zoom ≈ 3，position ≈ `(960,600)`。
  - `test_camera_end_offset`：`camera_at(1, Rect2(1100,300,480,300))` 的 zoom ≈ 4，position ≈ `(1340,450)`。
  - `test_camera_mid`：`camera_at(0.5, Rect2(1100,300,480,300))` 的 zoom ≈ 2，position ≈ `(1213.33,500)`。
  - `test_camera_start`：任意 rect 下，`camera_at(0, …)` 的 zoom = 1，position = `(960,600)`。
  - `test_clamp`：`camera_at(1.5, r)` 和 `camera_at(1, r)` 的结果相同。
  - `test_outer_transform`：`outer_transform_for(Rect2(1100,300,480,300))` 的 scale ≈ `(4,4)`，origin ≈ `(-4400,-1200)`。
  - `test_roundtrip`：`outer_transform_for(r) * child_local_transform(r)` ≈ `Transform2D.IDENTITY`。
- [ ] **Step 2：运行测试，确认失败**
- [ ] **Step 3：实现。** `child_local_transform` 返回 `Transform2D(0, Vector2(s, s), 0, rect.position)`；`outer_transform_for` 是它的 `affine_inverse()`。
- [ ] **Step 4：运行测试，确认通过**
- [ ] **Step 5：提交** `feat(zoom): camera path math and re-root transforms`

---

### Task 5：NavStack

**Files:** Create `zoom/nav_stack.gd` · Test `tests/unit/test_nav_stack.gd`

**Interfaces:**
- Produces：`class_name NavStack extends RefCounted`
  - `push(outer_frame: StringName, portal_id: StringName, entered_frame: StringName) -> void`：如果 `entered_frame` 已经在栈里以 outer_frame 的身份出现过（位置为 i），就把栈截断到长度 i，**这一次不再压入新条目**；否则压入 `[outer_frame, portal_id]`。超出 `NAV_STACK_MAX` 时丢弃最早的条目。
  - `pop() -> Array`：返回 `[outer_frame: StringName, portal_id: StringName]`，栈为空时返回 `[]`。
  - `size() -> int`、`clear() -> void`

- [ ] **Step 1：写失败测试**：
  - `test_push_pop`：push(a,a_to_b,b) 之后 pop，得到 `[&"f_a", &"a_to_b"]`。
  - `test_loop_truncates`：依次压入 a→b、b→c，再 push(f_c, c_to_a, f_a)。因为 f_a 是栈里第 0 条的 outer，栈应该被截断成空，`size() == 0`。
  - `test_cap`：压入 40 个互不相同的画面，`size() == 32`，pop 出来的是最后压入的那一条。
  - `test_pop_empty`：空栈 pop 返回 `[]`。
- [ ] **Step 2：运行测试，确认失败** → **Step 3：实现** → **Step 4：运行测试，确认通过** → **Step 5：提交** `feat(zoom): NavStack with loop truncation`

---

### Task 6：LivePlanner（实时画面和快照的分配）

**Files:** Create `zoom/live_plan.gd`、`zoom/live_planner.gd` · Test `tests/unit/test_live_planner.gd`

**Interfaces:**
- Consumes：`WorldGraph`、`PortalDef`（Task 3）
- Produces：
  - `class_name LivePlan extends RefCounted`：
    - `var live_inner: Dictionary[StringName, StringName]`（当前画面的入口 id → 画面 id，实时渲染）
    - `var snapshot_inner: Dictionary[StringName, StringName]`（当前画面中因冲突改用快照的入口）
    - `var hidden: Array[StringName]`（当前画面中隐藏的入口，显示 cover）
    - `var outer_snapshots: Dictionary[StringName, StringName]`（外层画面里，除了容纳当前画面的那个入口之外，其余入口都用快照）
    - `var snapshot_frames: Array[StringName]`（所有需要快照的画面 id，去重；包括每个实时内层画面的入口目标）
  - `class_name LivePlanner`：`static func plan(graph: WorldGraph, current: StringName, outer: StringName, outer_portal: StringName, is_visible: Callable) -> LivePlan`。其中 `is_visible` 的签名是 `func(p: PortalDef) -> bool`。

- [ ] **Step 1：写失败测试**（使用灰盒图，`is_visible` 用 `GameState.has_all(p.visible_when)`）：
  - `test_basic_window`：当前画面是 f_a，外层是 f_c，outer_portal 是 c_to_a，secret 隐藏。预期：`live_inner == {a_to_b: f_b}`，`hidden == [a_secret]`，`outer_snapshots` 为空（f_c 只有 c_to_a 一个入口）。`snapshot_frames` 包含 f_c（f_b 的入口目标）。
  - `test_conflict_outer_vs_inner_uses_snapshot`：先设置 `debug.secret_open = true`，此时 `a_secret` 指向的 f_c 正好是外层。预期：`snapshot_inner == {a_secret: f_c}`，并且 `live_inner` 里没有它。
  - `test_live_count_le_5`：在灰盒图里任选当前画面和外层，`2 + live_inner.size()` 都不超过 5。
  - `test_root_without_outer`：outer 为空字符串时，`outer_snapshots` 为空，不报错。
- [ ] **Step 2：运行测试，确认失败** → **Step 3：实现。** 优先级是"当前 > 外层 > 内层"，同一个画面 id 在实时集合里只能出现一次。→ **Step 4：运行测试，确认通过** → **Step 5：提交** `feat(zoom): LivePlanner`

---

### Task 7：画面场景、入口节点、灰盒美术、世界图数据

**Files:** Create `zoom/frame.gd`、`zoom/zoom_portal.gd`、`zoom/graybox_art.gd`、`frames/f_a|f_b|f_c/frame.tscn`、`data/frames/*.tres`、`data/world_graph.tres` · Test：在 `tests/unit/test_world_graph.gd` 里追加用例

**Interfaces:**
- Produces：
  - `class_name Frame extends Node2D`：`@export var frame_id: StringName`；`get_portal(id: StringName) -> ZoomPortal`；`portals() -> Array[ZoomPortal]`；`set_interactive(on: bool) -> void`。固定的子节点有：`Art/Back`、`Art/Front`、`Interactables`、`Portals`。
  - `class_name ZoomPortal extends Node2D`：`@export var portal_id: StringName`、`@export var rect: Rect2`；`contains_point(frame_local: Vector2) -> bool`；`attach_live(frame: Frame) -> void`（加为子节点，并设置 `transform = ZoomMath.child_local_transform(rect)`）；`attach_snapshot(tex: Texture2D) -> void`（用一个 Sprite2D 填满 rect；tex 为 null 时画纯色占位，`content_kind()` 仍然返回 `&"snapshot"`）；`show_cover(tex: Texture2D) -> void`（tex 为 null 时画纯色块）；`detach_content() -> Node`（取下当前内容，不释放，返回给调用方）；`content_kind() -> StringName`（返回 `&"live"`、`&"snapshot"`、`&"cover"` 或 `&"empty"`）。
  - `class_name GrayboxArt extends Node2D`：`@export var base_color: Color`、`@export var label: String`。在 `_draw()` 里画出以下内容：铺满 1920×1200 的棋盘格（每格 120）、画面名大字、画布边框，以及 16:9 安全区虚线（y=60 和 y=1140 两条线）。

- [ ] **Step 1：写失败测试**
  - `test_shipped_graph_valid`：`load("res://data/world_graph.tres").validate()` 返回空列表。
  - `test_scene_portals_match_defs`：遍历 `world_graph.tres` 里的每个画面，实例化它的 scene，检查每个 PortalDef 都能在场景里找到同 id 的 ZoomPortal，并且两边的 `rect` 完全相同。
- [ ] **Step 2：运行测试，确认失败**
- [ ] **Step 3：搭建场景和数据**
  - 按"灰盒画面数据"表格搭建 3 个画面和对应的 .tres 数据。
  - 底色分别是：f_a 用 `#d9c7a3`，f_b 用 `#9fb8c9`，f_c 用 `#b9a3c9`。
  - 每个入口外圈 40px 的范围内，在 `Art/Front` 里画一圈深色"窗框"，用来验证前景层规则：前景只画在 rect 外面。
  - f_b 的 `Interactables` 下放一个 `PointLight2D`（暖色，半径 300）和一个 `LightOccluder2D` 方块，供 Task 10 验证灯光隔离。
- [ ] **Step 4：运行测试，确认通过**
- [ ] **Step 5：提交** `feat(zoom): frame/portal nodes and graybox frames`

---

### Task 8：ZoomNavigator（点击缩放、坐标重置、实时窗口）

**Files:** Create `zoom/zoom_navigator.gd`、`main.gd`、`main.tscn` · Test `tests/integration/test_zoom_navigator.gd`

**Interfaces:**
- Consumes：Task 3–7 的全部接口；`GameState.flag_changed`
- Produces：`class_name ZoomNavigator extends Node2D`
  - `@export var graph: WorldGraph`、`@export var transition_duration: float = 0.75`
  - `signal transition_started(kind: StringName)`（kind 取值为 `&"in"` 或 `&"out"`）、`signal transition_finished(current: StringName)`、`signal loop_closed()`（放大进入 `graph.start` 时发出）
  - `start(frame_id: StringName) -> void`
  - `zoom_in(portal_id: StringName, instant: bool = false) -> bool`
  - `zoom_out(instant: bool = false) -> bool`
  - `is_transitioning() -> bool`、`current_id() -> StringName`、`outer_id() -> StringName`、`live_frame_count() -> int`、`current_frame() -> Frame`
  - `portal_at_screen(screen_pos: Vector2) -> StringName`（返回当前画面里可用的入口 id，没有时返回 `&""`）
  - `var snapshots: SnapshotCache`（由 Task 9 注入；为 null 时，需要快照的入口一律用纯色块代替）

**行为（实现者必须遵守）：**
- **不变量**：当前画面的全局变换始终是 IDENTITY；外层画面是当前画面的父级，变换为 `outer_transform_for(容纳当前画面的那个入口的 rect)`；转场之外的时间，相机保持 `position = FRAME_SIZE/2`、`zoom = 1`。
- **放大**：用 Tween 把 t 从 0 推到 1，每帧把相机设为 `camera_at(t, rect)`，曲线用 `TRANS_SINE` + `EASE_IN_OUT`。到达 t=1 后提升根节点：
  1. 释放旧的外层。
  2. 把当前画面挂到世界根下，设置 `transform = outer_transform_for(rect)`。
  3. 子画面成为新的当前画面，相机复位。
  4. `NavStack.push(...)`。
  5. 根据 LivePlanner 重新分配内容：已有的实时实例能复用就复用；新的内层画面放进队列，转场结束后每帧实例化 1 个，等待期间先显示快照或纯色块。
- **缩小**：
  1. 先确定外层和入口：取 `NavStack.pop()` 的结果 `[外层, 入口]`；栈为空时用 `FrameDef.outer`，入口取外层画面里**第一个 target 等于当前画面的入口**；外层或入口任何一个找不到时，返回 false。
  2. **瞬间完成坐标重置**：外层变成 IDENTITY，相机设为 `camera_at(1, rect)`，这一步画面上看不出任何变化。
  3. 用 Tween 把 t 从 1 推到 0。
  4. 转场结束后，实例化新的外层：取导航栈栈顶的 outer_frame，栈为空时用 FrameDef.outer。
- 转场期间，`zoom_in` 和 `zoom_out` 一律直接返回 false。
- 画面不再处于实时窗口时，用 `queue_free()` 释放。
- `main.gd`：
  - 鼠标左键点击时调用 `portal_at_screen()`，再调 `zoom_in()`；右键调 `zoom_out()`。
  - 鼠标悬停在可用入口上时，光标换成 `CURSOR_CROSS`（M0 用这个代替放大镜光标）。
  - 按 F3 切换 `debug.secret_open` 标记。
  - 收到 `loop_closed` 时调用 `PlatformService.unlock_achievement(&"ACH_M0_LOOP")`（Task 13 接入之前，先留一个空调用）。

- [ ] **Step 1：写失败测试**（所有缩放都用 `instant = true`）：
  - `test_start_identity`：`start(&"f_a")` 之后，`current_frame().global_transform` ≈ IDENTITY，并且 `live_frame_count() == 3`（外层 f_c、当前 f_a、内层 f_b）。
  - `test_zoom_in_reroots`：调用 `zoom_in(&"a_to_b", true)`，返回 true；之后 `current_id() == &"f_b"`、`outer_id() == &"f_a"`，当前画面的 global_transform ≈ IDENTITY。
  - `test_full_loop_emits_loop_closed`：依次放大 a_to_b、b_to_c、c_to_a。`loop_closed` 恰好触发 1 次，`current_id() == &"f_a"`，导航栈的 size 为 0。
  - `test_zoom_out_follows_stack`：先放大 a_to_b，再缩小。`current_id() == &"f_a"`，`outer_id() == &"f_c"`。
  - `test_zoom_out_without_outer_returns_false`：用一个只有根画面、且 outer 为空的测试图，调用 `zoom_out()` 返回 false，状态不变。
  - `test_input_ignored_while_transitioning`：调用非 instant 的 `zoom_in(&"a_to_b")` 后，立刻再调用 `zoom_in(&"a_to_b")` 和 `zoom_out()`，两者都返回 false。等待 `transition_finished` 后，`current_id() == &"f_b"`。
  - `test_portal_visibility_reacts_to_flag`：当前画面是 f_a 时，执行 `GameState.set_flag(&"debug.secret_open")`，`get_portal(&"a_secret").content_kind()` 从 `&"cover"` 变成 `&"snapshot"`（因为它和外层 f_c 冲突）。
  - `test_stress_200_cycles`：循环 200 次（放大 3 次绕完闭环，再缩小 3 次）。每一轮结束后都检查：`live_frame_count() <= 5`；场景树中 Frame 节点的总数等于 `live_frame_count()`；当前画面的 global_transform 和 IDENTITY 的误差小于 1e-4。
- [ ] **Step 2：运行测试，确认失败**
- [ ] **Step 3：实现 ZoomNavigator 和 main 场景**
- [ ] **Step 4：运行测试，确认通过**；再用编辑器运行 `main.tscn`，人工检查点击放大、右键缩小、绕闭环都正常。
- [ ] **Step 5：提交** `feat(zoom): ZoomNavigator with re-rooting and live window`

---

### Task 9：SnapshotCache（含递归画面的轮流渲染）

**Files:** Create `zoom/snapshot_cache.gd` · Modify `zoom/zoom_navigator.gd`（接入 `snapshots`）· Test `tests/integration/test_snapshot_cache.gd`

**Interfaces:**
- Consumes：`WorldGraph`、`Frame`、`ZoomPortal.attach_snapshot`
- Produces：`class_name SnapshotCache extends Node`
  - `@export var graph: WorldGraph`
  - `request(frame_id: StringName) -> Texture2D`：立即返回该画面的"前缓冲"纹理。条目不存在时先创建，并安排一次渲染。
  - `invalidate_all() -> void`：所有条目标记为需要重新渲染，并安排 `REFRESH_PASSES := 3` 轮。
  - `pending_jobs() -> int`、`entry_count() -> int`
  - 每个条目包含 2 个 `SubViewport`（尺寸为 `ZoomConst.SNAPSHOT_SIZE`，`transparent_bg = false`）和一个前缓冲索引。

**算法：**
- 每帧最多处理 1 个渲染任务，处理流程是：
  1. 在"后缓冲"视口里实例化目标画面，缩放到 SNAPSHOT_SIZE。
  2. 把它所有入口的内容都填成对应目标的**前缓冲**纹理（调用 `request()`，**目标可以是它自己**）。隐藏的入口显示 cover。
  3. 设置 `render_target_update_mode = UPDATE_ONCE`，等待 `RenderingServer.frame_post_draw`。
  4. 交换前后缓冲，释放这个临时实例。
- **M0 必须验证一件事**：释放实例之后，后缓冲的纹理内容还能不能保留。如果不能，就在 `frame_post_draw` 之后调用 `get_texture().get_image()`，转成 `ImageTexture` 存为前缓冲，并在 `docs/m0-report.md` 里记录读回耗时。
- 连接 `GameState.flag_changed` → `invalidate_all()`。

- [ ] **Step 1：写失败测试**（headless 环境用的是空渲染器，所以只测结构和调度）：
  - `test_request_returns_texture`：`request(&"f_c")` 返回非 null，`entry_count() == 1`。
  - `test_self_recursive_ok`：`request(&"f_a")` 能完成调度，处理完所有任务后 `pending_jobs() == 0`，不会死循环。f_a 经过 c_to_a 间接引用了自己。
  - `test_one_job_per_frame`：调用 `invalidate_all()` 之后，等 1 帧，`pending_jobs()` 只减少 1。
  - `test_flag_invalidates`：执行 `GameState.set_flag(&"debug.secret_open")` 之后，`pending_jobs() > 0`。
- [ ] **Step 2：运行测试，确认失败** → **Step 3：实现，并接入 ZoomNavigator** → **Step 4：运行测试，确认通过**
- [ ] **Step 5：GPU 人工验证。** 在本机编辑器里运行，放大到 f_b，检查 b_to_c 入口里显示的 f_c 快照，以及快照中 c_to_a 位置递归出现的 f_a 缩略图，确认两者都正确；截图保存到 `docs/m0/snapshot.png`。
- [ ] **Step 6：提交** `feat(zoom): SnapshotCache with ping-pong recursion`

---

### Task 10：灯光槽位隔离

**Files:** Create `zoom/light_slots.gd` · Modify `zoom/zoom_navigator.gd`（每次重新分配内容之后调用）· Test `tests/unit/test_light_slots.gd`

**Interfaces:**
- Produces：`class_name LightSlots`：`const OUTER := 0, CURRENT := 1, INNER_0 := 2`；`static func mask_for(slot: int) -> int`（返回 `1 << (slot + 1)`）；`static func apply(frame: Frame, slot: int) -> void`。`apply` 会递归遍历画面的 `Art` 和 `Interactables` 两个子树，**不进入 `Portals`**：给 CanvasItem 设置 `light_mask`，给 Light2D 设置 `range_item_cull_mask` 和 `shadow_item_cull_mask`，给 LightOccluder2D 设置 `occluder_light_mask`。

- [ ] **Step 1：写失败测试**：
  - `test_mask_values`：`mask_for(0) == 2`，`mask_for(4) == 32`。
  - `test_apply_sets_masks`：实例化 f_b 并调用 `apply(f_b, 1)`。检查：f_b 里那盏 PointLight2D 的 `range_item_cull_mask == 4`；f_b 的 GrayboxArt 的 `light_mask == 4`。另外，在调用 `apply` 之前，先往 f_b 的 `b_to_c` 入口下挂一个 Sprite2D，调用之后它的 `light_mask` 应该仍然是默认值 1。
- [ ] **Step 2–4：先确认测试失败，再实现，最后确认测试通过。** 在 ZoomNavigator 里，每次重新分配内容后按槽位调用 `apply`：外层用 OUTER，当前用 CURRENT，实时内层按入口顺序依次用 `INNER_0 + i`（i = 0, 1, 2）。
- [ ] **Step 5：GPU 人工验证。** 当前画面是 f_a 时，f_b 里的暖光只照亮 f_b 自己，不照到 f_a；放大进入 f_b 后，效果依然正确。截图保存到 `docs/m0/lights.png`。
- [ ] **Step 6：提交** `feat(zoom): light slot isolation`

---

### Task 11：滚轮手动缩放（scrub）和输入模式切换

**Files:** Modify `zoom/zoom_navigator.gd`、`main.gd` · Test `tests/integration/test_scrub.gd`

**Interfaces:**
- Produces（添加到 ZoomNavigator）：
  - `begin_scrub_in(portal_id: StringName) -> bool`
  - `begin_scrub_out() -> bool`：内部的处理和 `zoom_out` 一样，先瞬间完成坐标重置，此时 t=1。
  - `scrub_by(delta: float) -> void`：改变进度 t，结果限制在 [0, 1]。
  - `end_scrub() -> void`：放大时 t ≥ 0.5 就完成放大，否则弹回 t=0；缩小时 t ≤ 0.5 就完成缩小，否则弹回 t=1。
  - `is_scrubbing() -> bool`
  - `enum InputMode { CLICK, SCRUB }` 和 `var input_mode`
- `main.gd`：
  - SCRUB 模式下，滚轮每格 `scrub_by(±0.08)`；向上滚时以光标下的入口为目标，向下滚表示缩小。
  - 滚轮静止 **150 ms** 后自动调用 `end_scrub()`。
  - 按 F2 在 CLICK 和 SCRUB 两种模式之间切换，HUD 上显示当前模式。
  - CLICK 模式下，点击操作在两种模式里都有效。

- [ ] **Step 1：写失败测试**：
  - `test_scrub_commit`：`begin_scrub_in(&"a_to_b")`，`scrub_by(0.6)`，`end_scrub()`，等待转场结束后 `current_id() == &"f_b"`。
  - `test_scrub_spring_back`：`scrub_by(0.3)` 后 `end_scrub()`，转场结束后 `current_id() == &"f_a"`，并且当前画面的变换仍然是 IDENTITY。
  - `test_scrub_clamps_and_reverses`：`scrub_by(0.9)`、`scrub_by(0.9)`、`scrub_by(-2.5)` 依次执行，每一步之后相机 zoom 都在 [1, 3] 范围内，最终 t 等于 0。
  - `test_scrub_out_commit`：先放大 a_to_b，然后 `begin_scrub_out()`、`scrub_by(-0.7)`、`end_scrub()`，最终 `current_id() == &"f_a"`。
- [ ] **Step 2–4：先确认测试失败，再实现，最后确认测试通过。**
- [ ] **Step 5：提交** `feat(zoom): scroll scrub mode and input toggle`

---

### Task 12：性能面板与自动巡游

**Files:** Create `debug/perf_hud.gd`、`debug/perf_hud.tscn`、`debug/auto_tour.gd` · Modify `main.tscn`

**Interfaces:**
- Consumes：ZoomNavigator 的信号和查询接口、`SnapshotCache.entry_count()`、`pending_jobs()`
- Produces：
  - `PerfHUD`（F1 开关）：实时显示 FPS、**最近一次转场期间的最大帧时间和 P99 帧时间**（ms）、实时画面数、快照条目数、待处理任务数、当前画面、外层画面、输入模式、视口尺寸。
  - `AutoTour`（F4 启动）：按"放大 3 次绕完闭环 → 缩小 3 次"循环 20 轮，转场时长使用正常值。全部完成后，把每次转场的帧时间统计写入 `user://m0_perf_<平台>_<时间戳>.csv`，表头为 `cycle,kind,from,to,frames,max_ms,p99_ms,avg_ms`。

- [ ] **Step 1：写失败测试** `tests/unit/test_perf_stats.gd`：把帧时间统计逻辑抽成纯函数 `PerfHUD.stats(samples: PackedFloat32Array) -> Dictionary`，返回 `max`、`p99`、`avg` 三个键。p99 采用最近秩定义：`sorted[ceili(0.99 * n) - 1]`。输入 98 个 10 加 2 个 50 时，预期 max=50、p99=50、avg≈10.8。
- [ ] **Step 2–4：先确认测试失败，再实现，最后确认测试通过。**
- [ ] **Step 5：人工验证。** 在本机运行，F4 跑完一轮巡游，确认 CSV 已生成，并且数据合理。
- [ ] **Step 6：提交** `feat(debug): perf HUD and auto tour`

---

### Task 13：PlatformService 与 GodotSteam

**Files:** Create `core/platform/platform_service.gd`（Autoload `PlatformService`）、`null_platform.gd`、`steam_platform.gd`；引入 `addons/godotsteam/`（从官方 GodotSteam 获取支持 Godot 4.4+ 的 GDExtension，并把版本号写进 `addons/godotsteam/VERSION.txt`）；在本地创建 `steam_appid.txt`，**不提交**，把它加进 `.gitignore` · Test `tests/unit/test_platform.gd`

**Interfaces:**
- Produces：
  - `PlatformService.unlock_achievement(id: StringName) -> void`
  - `PlatformService.is_steam() -> bool`
  - `PlatformService.backend_name() -> String`（返回 `"steam"` 或 `"null"`）
  - `NullPlatform.unlocked: Array[StringName]`

**启动逻辑：**
1. 只有在 `OS.has_feature("steam")` 为真，并且 `ClassDB.class_exists("Steam")` 也为真时，才尝试 Steam；其他情况一律使用 NullPlatform。
2. `SteamPlatform` 通过 `Engine.get_singleton("Steam")` 调用所有 Steam 接口，**不能直接写 `Steam` 类名**。
3. 先调用 `restartAppIfNecessary(app_id)`，返回 true 就 `get_tree().quit()`；然后调用 `steamInitEx()`。初始化失败时：如果是 debug 构建（`OS.is_debug_build()`），就退回 NullPlatform；否则弹窗提示"请通过 Steam 启动"，然后退出。
4. app_id 从项目设置的 `application/steam/app_id`（int 类型）读取。
5. 解锁成就的调用是 `setAchievement(id)` 加 `storeStats()`。

- [ ] **Step 1：写失败测试**：
  - `test_null_backend_in_editor`：编辑器和 headless 环境下没有 `steam` 特性，`backend_name() == "null"`。
  - `test_null_records_unlock`：`unlock_achievement(&"ACH_M0_LOOP")` 之后，NullPlatform 的 `unlocked` 里包含这个 id。
  - `test_steam_script_has_no_direct_class_ref`：读取 `steam_platform.gd` 的源码文本，确认其中没有 `Steam.`（大写 S 加点）这种直接引用。
- [ ] **Step 2–4：先确认测试失败，再实现，最后确认测试通过。** 把 main.gd 里收到 `loop_closed` 时的那个空调用，替换成真正的 `PlatformService.unlock_achievement(&"ACH_M0_LOOP")`。
- [ ] **Step 5：提交** `feat(platform): PlatformService with Null/Steam backends`

---

### Task 14：导出预设与 CI（测试 + 三平台导出）

**Files:** Create `export_presets.cfg`（在编辑器里创建后提交）、`tools/ci/install_godot.sh`、`.github/workflows/ci.yml`

**导出预设：**

| 预设名 | 输出路径 | 自定义特性 | exclude_filter | 其他 |
|---|---|---|---|---|
| `Windows Desktop` | `build/windows/ProjectZoom.exe` | `steam` | `steam_appid.txt` | 64 位 |
| `Linux` | `build/linux/ProjectZoom.x86_64` | `steam` | `steam_appid.txt` | x86_64 |
| `Web` | `build/web/index.html` | （无） | `addons/godotsteam/*, steam_appid.txt` | **Thread Support 关闭** |

**CI 配置：**
- `install_godot.sh`：从 `https://github.com/godotengine/godot/releases/download/4.7.2-stable/` 下载两个文件：`Godot_v4.7.2-stable_linux.x86_64.zip` 和 `Godot_v4.7.2-stable_export_templates.tpz`。导出模板解压到 `~/.local/share/godot/export_templates/4.7.2.stable/`，最后输出 `GODOT` 的路径。
- `ci.yml`：push 和 PR 时触发，运行在 ubuntu-latest，步骤依次是：
  1. checkout，并设置 `lfs: true`。
  2. 运行 install_godot。
  3. 运行 `godot --headless --import`。
  4. 运行 `run_tests.sh`。
  5. 依次执行 `--headless --export-release "<预设名>" <输出路径>`，导出三个平台。
  6. **检查产物**：Web 产物里不能出现 `godotsteam` 字样，所有产物里都不能有 `steam_appid.txt`，任何一项不满足都让构建失败。
  7. 上传三个平台的 artifact。

- [ ] **Step 1：先让检查失败一次。** 创建 Web 预设时，故意先不填 exclude_filter，push 之后确认 CI 在"检查产物"这一步失败。
- [ ] **Step 2：补上 exclude_filter，再次 push**，预期 CI 全部通过，Actions 页面能下载到三个平台的产物。
- [ ] **Step 3：本地验证。** 在桌面浏览器里用一个支持正确 MIME 的静态服务器打开 Web 产物（比如 `python3 -m http.server -d build/web`），确认能运行，HUD 显示的 backend 是 `null`。
- [ ] **Step 4：提交** `ci: export presets and test/export workflow`

---

### Task 15：发布流水线（Steam beta 分支 + itch 网页版）

**前置：** H2、H3、H4 都已完成。

**Files:** Create `.github/workflows/release.yml`

**工作流配置：**
- 触发条件：推送 `v*` 格式的 tag。
- 复用 ci.yml 里的导出步骤，可以抽成 reusable workflow，也可以直接复制步骤。
- **Steam**：使用 `game-ci/steam-deploy`（具体输入参数以该 action 的文档为准）。
  - 参数：`username: ${{ secrets.STEAM_USERNAME }}`、`configVdf: ${{ secrets.STEAM_CONFIG_VDF }}`、`appId: ${{ secrets.STEAM_APP_ID }}`、`rootPath: build`、depot1 对应 `windows`、depot2 对应 `linux`、`releaseBranch: beta`、`buildDescription: ${{ github.ref_name }}`。
- **itch**：安装 butler（下载地址 `https://broth.itch.zone/butler/linux-amd64/LATEST/archive/default`），然后执行 `butler push build/web ${{ secrets.ITCH_TARGET }}:html5 --userversion ${{ github.ref_name }}`，环境变量设置 `BUTLER_API_KEY`。

- [ ] **Step 1：推送 tag `v0.0.1-m0`**，预期 release 工作流全部变绿。
- [ ] **Step 2：Steam 验证。** 在 Steam 客户端里切换到 beta 分支并安装，启动后 HUD 显示 backend 为 `steam`；绕闭环一圈后，Steam 弹出 `ACH_M0_LOOP` 成就。
- [ ] **Step 3：itch 验证。** 打开 itch 项目页，用 Chrome 和 Safari 分别运行网页版，都能正常运行，并且可以绕闭环。
- [ ] **Step 4：提交** `ci: release to Steam beta and itch html5`

---

### Task 16：M0 验收与报告

**Files:** Create `docs/m0-report.md`

- [ ] **Step 1：在 Windows PC 上验收。** 跑一遍 AutoTour（F4），转场期间的 P99 帧时间要 ≤ 16.7 ms；人工检查 16:9 和 16:10 窗口下都没有接缝、闪烁或跳变；把超宽屏窗口拖出来，确认左右有黑边。
- [ ] **Step 2：在 Steam Deck 上验收**（使用 Steam beta 版本）。AutoTour 的 P99 ≤ 16.7 ms；在 1280×800 分辨率下显示完整画布。
- [ ] **Step 3：在网页版上验收**（Chrome 和 Safari，桌面版）。转场期间没有可感知的卡顿：最大帧时间 ≤ 33 ms；转场结束后的分帧实例化可以有轻微掉帧，具体数据记入报告。
- [ ] **Step 4：快照验收。** 记录 Task 9 中"释放实例后纹理能否保留"的结论，如果采用了读回方案，记录读回耗时；附上递归快照的截图。
- [ ] **Step 5：操作方式对比。** 团队成员和 3 名以上外部试玩者分别体验 CLICK 和 SCRUB 两种模式，记录各自的偏好和理由。由团队选定方式，写进报告，并同步更新 `docs/技术方案.md` 第 16 节第 4 条。
- [ ] **Step 6：整理结论。** 根据以上结果判断：继续采用"实时嵌套渲染"，还是退回到交叉淡化方案（技术方案 4.2 节的方案 1）。报告里给出这个结论和依据，以及进入 M1 前需要调整的地方。
- [ ] **Step 7：提交** `docs: M0 report`

---

## 任务依赖与可以并行的部分

- 所有任务都依赖 Task 1。
- **缩放线**：Task 2 → 3 → 4、5、6（三者可以并行）→ 7 → 8 → 9、10、11、12（四者可以并行，但都要修改 `zoom_navigator.gd`，建议按顺序做）。
- **流水线线**：Task 13 → 14 → 15。只要 Task 1 完成就可以开始，和缩放线互不依赖；Task 15 需要人工前置事项 H2–H4 已完成。
- Task 16 要等所有任务完成后才能做。
