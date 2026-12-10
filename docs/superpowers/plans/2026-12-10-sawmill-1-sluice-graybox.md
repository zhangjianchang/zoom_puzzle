# 锯木坊 1：谜题基础与水闸（灰盒）Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 把锯木坊区域的第一段接进游戏：书房墙上的画通向小城全景，全景通向锯木坊外景，外景通向水闸；水闸的杠杆配重谜可以在灰盒里完整解开，解开后外景里的水渠出现水。

**Architecture:** 新增三个灰盒画面（`f_town`、`f_mill`、`f_sluice`），改世界图；先把现有集成测试改用一份固定的测试图，让游戏内容以后可以随便改。新增通用组件 `Draggable`（吸附、换位、状态记忆）和 `FlagVisible`（按标记显示），水闸用一个单写脚本 `SluiceLever` 算力矩、画灰盒、判定解开。

**Tech Stack:** Godot 4.7.2（gl_compatibility），GDScript 全静态类型，GUT。

**Spec:** [锯木坊区域设计](../specs/2026-12-10-sawmill-region-design.md)（第 6、7、8.1 节），上位：[游戏设计](../specs/2026-12-09-game-design-sketchbook-village-design.md)、[技术方案](../../技术方案.md)第 6.5、7.2、7.3 节。

**这份计划是锯木坊的第 1 份。** 后续各自出计划：
2. 视点对齐与齿轮箱（视点手柄分层、倒影、传动脚本、钉板求解、`f_gears`）
3. 锯台、原木截面、小闭环、节疤（碎片旋转、`Rotatable`、交叉定年）
4. 提示系统（`PuzzleDef`、`HintService`、三级提示界面）
5. 锯木坊美术（SVG 出图、淡彩层、区域遮罩、替换灰盒）
6. Demo 边界（全景的遮盖入口和愿望单、画家小屋的出现条件）

## Global Constraints

- 测试命令：`GODOT=/Users/zhangjianchang/项目/aistudio/_tools/Godot.app/Contents/MacOS/Godot bash tools/ci/run_tests.sh`；当前基线 153 个测试全过。单个文件：`"$GODOT" --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/<path>.gd -gexit`。
- 新增 `class_name` 后要先跑一次 `"$GODOT" --headless --path . --import`，测试才认得新类；新脚本的 `.uid` 文件一起提交。
- GDScript 全部静态类型；GUT 测试函数写 `-> void`；`before_each` 第一行 `GameState.reset()`。
- 画面逻辑画布 1920×1200；入口矩形 16:10、宽度至少 480（`WorldGraph.validate()` 会查）；每个画面最多 3 个入口。
- 状态标记命名 `<区域>.<对象>.<状态>`；本计划用到：`sawmill.sluice.solved`（bool）、`sawmill.sluice.stone1` / `stone2` / `stone3`（int，石头所在槽的序号 0–3）。
- 水闸数值（规格第 8.1 节）：槽距 1、2、3、4；石头重 1、2、3；闸门侧配重 4 挂在 3 格 → 目标力矩 **12**；唯一解：重 1 的放 4 格，重 2 的放 1 格，重 3 的放 2 格。
- 不提交、不暂存 `project.godot`（工作区里有一处无关的旧改动）；按路径逐个 `git add`。
- 提交信息结尾：`Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`。
- 分支：`game/sketchbook-framework`，就地工作。

## Review Focus

1. 拖到一半画面切走（右键缩小、转场开始）：石头回到上次的槽，状态标记不变，之后再进来不会卡在“拖动中”。
2. 一个画面作为外层入口里的实时内层显示时（不是当前画面），点它的石头不能拖，也不能吞掉这次点击。
3. 画面被释放后重建（离开实时窗口再回来）：石头回到状态标记记着的槽；已经解开的水闸，石头保持锁住。
4. 放到已经有石头的槽：两块交换，两块的状态标记都更新；放到离任何槽都远的地方：回到原来的槽。
5. 解开后再拖石头：拒绝（锁住），解开标记不会因为任何操作消失。

---

### Task 1: 集成测试改用固定的测试图

现有 7 个集成测试直接读 `data/world_graph.tres`，并假设 `a_to_b` 通向 `f_b`。Task 2 要把它改成通向 `f_town`。先把这些测试换到一份内容和现在完全一样的固定测试图上，行为不变。

**Files:**
- Create: `tests/fixtures/ring_graph.tres`（`WorldGraph`，`start = &"f_a"`，三个 `FrameDef` 用子资源写在同一个文件里，内容逐项照抄现在的 `data/frames/f_a.tres`、`f_b.tres`、`f_c.tres`：同样的 `scene`、`outer`、`outer_when`、`portals`（含 `a_secret` 的 `visible_when` 和 `cover`）、`name_key`）
- Modify: `tests/integration/test_zoom_navigator.gd`、`test_conditional_outer.gd`、`test_root_bounce.gd`、`test_scrub.gd`、`test_snapshot_cache.gd`、`test_zoom_stress.gd`：`GRAPH_PATH` 改为 `"res://tests/fixtures/ring_graph.tres"`
- Modify: `tests/integration/test_auto_tour.gd`：图改用固定测试图，并在 `before_each` 里显式设 `_tour.loop_portals = [&"a_to_b", &"b_to_c", &"c_to_a"]`
- Test: `tests/unit/test_world_graph.gd`

**Interfaces:**
- Produces: `res://tests/fixtures/ring_graph.tres` —— 以后所有测缩放框架本身的测试都用它，不受游戏内容影响。

- [ ] **Step 1: 写测试 `test_ring_fixture_valid_and_is_the_three_frame_ring`**（在 `test_world_graph.gd`）

```gdscript
func test_ring_fixture_valid_and_is_the_three_frame_ring() -> void:
	var g := load("res://tests/fixtures/ring_graph.tres") as WorldGraph
	assert_eq(g.validate(), PackedStringArray())
	assert_eq(g.start, &"f_a")
	assert_eq(g.get_portal(&"f_a", &"a_to_b").target, &"f_b")
	assert_eq(g.get_portal(&"f_b", &"b_to_c").target, &"f_c")
	assert_eq(g.get_portal(&"f_c", &"c_to_a").target, &"f_a")
	assert_eq(g.get_frame(&"f_a").outer_when, [GameFlags.ENDING_REACHED] as Array[StringName])
	assert_eq(g.get_portal(&"f_a", &"a_secret").visible_when, [GameFlags.ENDING_REACHED] as Array[StringName])
```

- [ ] **Step 2: 跑这个文件，确认失败**（文件不存在，`load` 返回 null）
- [ ] **Step 3: 写 `tests/fixtures/ring_graph.tres`，改 7 个集成测试的图路径和 `test_auto_tour` 的 `loop_portals`**
- [ ] **Step 4: 跑完整测试，确认 154 个全过**（153 + 1）
- [ ] **Step 5: 提交** `test: integration tests use a fixed ring graph`

### Task 2: 小城全景、锯木坊外景、水闸三个灰盒画面接进世界图

**Files:**
- Create: `frames/f_town/frame.tscn`、`frames/f_mill/frame.tscn`、`frames/f_sluice/frame.tscn`
- Create: `data/frames/f_town.tres`、`data/frames/f_mill.tres`、`data/frames/f_sluice.tres`
- Modify: `data/frames/f_a.tres`（`a_to_b.target = &"f_town"`）、`data/frames/f_b.tres`（`outer = &"f_town"`）、`data/world_graph.tres`（加三个画面）
- Modify: `debug/auto_tour.gd`（默认 `loop_portals = [&"a_to_b", &"town_to_b", &"b_to_c", &"c_to_a"]`；类注释里的“x3”改成“每个入口一次”）
- Modify: `tools/gen_graybox.gd`（文件头注释加一句：它只管 `f_a`/`f_b`/`f_c` 三个最初的灰盒，新画面手写场景）
- Test: `tests/unit/test_world_graph.gd`、`tests/integration/test_sawmill_route.gd`（新建）

**画面结构**：和 `gen_graybox.gd` 生成的一样——根节点 `Frame`（`frame_id` 设好），`Art/Back` 是 `GrayboxArt`（`label` = 画面 id 大写，颜色见下表），`Art/Front` 是 `GrayboxFrameRing`（`z_index = 1`，`rects` = 本画面所有入口矩形），空的 `Interactables`，`Portals` 下每个入口一个 `ZoomPortal`。

| 画面 | 外层 | 颜色 | 入口 |
|---|---|---|---|
| `f_town` | `f_a` | `#c9c3a3` | `town_to_mill` `Rect2(240, 640, 640, 400)` → `f_mill`；`town_to_b` `Rect2(1120, 200, 560, 350)` → `f_b`（山坡牧场还没做，先直接通向画家小屋，好让结局闭环继续能走） |
| `f_mill` | `f_town` | `#a3c4c9` | `mill_to_sluice` `Rect2(80, 120, 480, 300)` → `f_sluice` |
| `f_sluice` | `f_mill` | `#a3b5c9` | 无 |

**Interfaces:**
- Produces: 画面 id `&"f_town"`、`&"f_mill"`、`&"f_sluice"`；入口 id `&"town_to_mill"`、`&"town_to_b"`、`&"mill_to_sluice"`。Task 5 往 `f_sluice` 和 `f_mill` 的 `Interactables` 里加东西。

- [ ] **Step 1: 写测试**

`test_world_graph.gd`：

```gdscript
func test_shipped_graph_routes_study_through_town() -> void:
	var g := load("res://data/world_graph.tres") as WorldGraph
	assert_eq(g.get_portal(&"f_a", &"a_to_b").target, &"f_town")
	assert_eq(g.get_frame(&"f_town").outer, &"f_a")
	assert_eq(g.get_portal(&"f_town", &"town_to_mill").target, &"f_mill")
	assert_eq(g.get_portal(&"f_town", &"town_to_b").target, &"f_b")
	assert_eq(g.get_frame(&"f_b").outer, &"f_town")
	assert_eq(g.get_portal(&"f_mill", &"mill_to_sluice").target, &"f_sluice")
	assert_eq(g.get_frame(&"f_sluice").outer, &"f_mill")
```

`tests/integration/test_sawmill_route.gd`（用真实的 `data/world_graph.tres`，导航器的建法照 `test_conditional_outer.gd` 的 `_make_nav`，`after_each` 等 1 帧）：
- `test_study_to_sluice_and_back`：`start(&"f_a")`；依次 `zoom_in(&"a_to_b", true)`、`zoom_in(&"town_to_mill", true)`、`zoom_in(&"mill_to_sluice", true)`，每步后 `current_id()` 分别是 `f_town`、`f_mill`、`f_sluice`；再 `zoom_out(true)` 三次回到 `f_a`。
- `test_ending_loop_still_closes_through_town`：`watch_signals(_nav)`；`a_to_b` → `town_to_b` → `b_to_c` → `c_to_a`（都 instant）；`assert_signal_emitted(_nav, "loop_closed")`，`current_id() == &"f_a"`。

（`zoom_in`/`zoom_out` 的第二个参数 `instant` 的用法照现有集成测试。）

- [ ] **Step 2: 跑这两个文件，确认失败**
- [ ] **Step 3: 写三个场景和三个 `.tres`，改 `f_a.tres`、`f_b.tres`、`world_graph.tres`、`auto_tour.gd`、`gen_graybox.gd` 注释**
- [ ] **Step 4: 跑完整测试，确认全过**（`test_shipped_graph_valid` 也要过；`test_frame_art` 只查 `f_a`/`f_b`/`f_c`，不受影响）
- [ ] **Step 5: 真窗口跑一次自动巡游**：`"$GODOT" --path . -- --auto-tour`，退出码 0
- [ ] **Step 6: 提交** `feat(sawmill): town, mill and sluice graybox frames on the study route`

### Task 3: `Draggable`：拖动、吸附、换位、状态记忆

技术方案第 7.2、7.3 节的 `Draggable`，本计划只做水闸需要的部分（不做 `axis_lock`、`bounds`，留给计划 2）。

**Files:**
- Create: `components/draggable.gd`
- Test: `tests/unit/test_draggable.gd`

**Interfaces:**
- Produces（`class_name Draggable extends Node2D`）：
  - `signal snapped(index: int)` —— 每次放下（包括回到原槽、被换位）后发出
  - `@export var snap_points: PackedVector2Array` —— 父节点本地坐标
  - `@export var snap_radius: float = 80.0` —— 放下时离某个吸附点这么近才吸过去
  - `@export var grab_radius: float = 50.0` —— 按下时离自己这么近才算抓住
  - `@export var state_flag: StringName` —— int 标记，存当前吸附点序号
  - `@export var initial_index: int = 0` —— 标记不存在时用
  - `@export var group: StringName = &""` —— 同一个父节点下、`group` 相同的 `Draggable` 共享吸附点：放到被占的点上就互换
  - `var locked: bool = false` —— 锁住后拒绝拖动
  - `func index() -> int`
  - `func is_dragging() -> bool`
  - `func begin_drag(parent_pos: Vector2) -> bool` —— 在抓取半径内且没锁住才开始，返回是否开始
  - `func drag_to(parent_pos: Vector2) -> void`
  - `func end_drag() -> void`
  - `func cancel_drag() -> void` —— 回到拖动前的吸附点，不写标记
- 行为：
  - `_ready()`：`index = int(GameState.get_flag(state_flag, initial_index))`（越界时用 `initial_index`），`position = snap_points[index]`。
  - `end_drag()`：找离当前位置最近、且在 `snap_radius` 内的吸附点；没有就回原点。目标点被同组另一块占着时，那一块移到本块拖动前的点。两块的 `position`、`state_flag` 都更新，各自发 `snapped`。
  - 输入：`_unhandled_input` 收鼠标左键按下 / 拖动 / 松开；坐标用 `get_parent().make_input_local(event)` 换成父节点本地坐标；按下抓住后、拖动中、松开时都 `get_viewport().set_input_as_handled()`，这样 `main.gd` 不会把这次点击当成点入口。
  - 父画面变得不可交互时（`Frame.set_interactive(false)` 把 `Interactables` 设成 `PROCESS_MODE_DISABLED`），在 `NOTIFICATION_DISABLED` 里 `cancel_drag()`。

- [ ] **Step 1: 写测试**（`tests/unit/test_draggable.gd`；用一个 `Node2D` 当父节点，三块 `Draggable` 同组，吸附点 `[(100,100), (300,100), (500,100), (700,100)]`，`initial_index` 分别 0、1、2，标记 `t.d0/t.d1/t.d2`）

```gdscript
func test_ready_places_piece_at_flagged_point() -> void:
	GameState.set_flag(&"t.d0", 3)
	var p := _make()  # 建好并 add_child_autofree
	assert_eq(p[0].index(), 3)
	assert_eq(p[0].position, Vector2(700, 100))

func test_drop_near_free_point_snaps_and_writes_flag() -> void:
	var p := _make()
	assert_true(p[0].begin_drag(Vector2(105, 100)))
	p[0].drag_to(Vector2(690, 120))
	p[0].end_drag()
	assert_eq(p[0].index(), 3)
	assert_eq(GameState.get_flag(&"t.d0"), 3)

func test_drop_on_occupied_point_swaps() -> void:
	var p := _make()
	p[0].begin_drag(Vector2(100, 100))
	p[0].drag_to(Vector2(300, 100))
	p[0].end_drag()
	assert_eq(p[0].index(), 1)
	assert_eq(p[1].index(), 0)
	assert_eq(p[1].position, Vector2(100, 100))
	assert_eq(GameState.get_flag(&"t.d1"), 0)

func test_drop_far_from_points_returns_home() -> void:
	var p := _make()
	p[0].begin_drag(Vector2(100, 100))
	p[0].drag_to(Vector2(400, 600))
	p[0].end_drag()
	assert_eq(p[0].index(), 0)
	assert_eq(p[0].position, Vector2(100, 100))

func test_grab_outside_radius_or_locked_is_refused() -> void:
	var p := _make()
	assert_false(p[0].begin_drag(Vector2(200, 100)))
	p[0].locked = true
	assert_false(p[0].begin_drag(Vector2(100, 100)))

func test_disabling_parent_mid_drag_cancels() -> void:
	var p := _make()
	p[0].begin_drag(Vector2(100, 100))
	p[0].drag_to(Vector2(690, 100))
	p[0].get_parent().process_mode = Node.PROCESS_MODE_DISABLED
	assert_false(p[0].is_dragging())
	assert_eq(p[0].position, Vector2(100, 100))
	assert_eq(GameState.get_flag(&"t.d0", -1), -1)

func test_mouse_press_is_consumed_and_starts_drag() -> void:
	var p := _make()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(100, 100)  # 测试里没有相机，视口坐标 = 本地坐标
	get_viewport().push_input(ev)
	assert_true(p[0].is_dragging())
	assert_true(get_viewport().is_input_handled())

func test_press_ignored_when_parent_not_interactive() -> void:
	var p := _make()
	p[0].get_parent().process_mode = Node.PROCESS_MODE_DISABLED
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = Vector2(100, 100)
	get_viewport().push_input(ev)
	assert_false(p[0].is_dragging())
```

（`is_input_handled()` 在 `push_input` 返回后可能已经被重置；如果是这样，改为在测试里放一个排在后面的节点，用它的 `_unhandled_input` 记录有没有收到这次事件。）

- [ ] **Step 2: 跑这个文件，确认失败**（`Draggable` 不存在）
- [ ] **Step 3: 实现 `components/draggable.gd`，跑 `--import`**
- [ ] **Step 4: 跑这个文件，确认全过；再跑完整测试**
- [ ] **Step 5: 提交** `feat(components): Draggable with snap points, swap groups and flag state`

### Task 4: `FlagVisible`：按状态标记显示

技术方案里的 `FlagBinding` 的最小版本：标记全满足时显示，否则隐藏。外景的水渠水面（本计划）、齿轮箱木盖弹开、倒影（计划 2）都用它。

**Files:**
- Create: `components/flag_visible.gd`
- Test: `tests/unit/test_flag_visible.gd`

**Interfaces:**
- Produces（`class_name FlagVisible extends Node2D`）：`@export var visible_when: Array[StringName] = []`。`_enter_tree` 时按 `GameState.has_all(visible_when)` 设 `visible`，并连上 `GameState.flag_changed`；`_exit_tree` 断开。空数组 = 一直显示。

- [ ] **Step 1: 写测试**：`test_hidden_until_all_flags_set`（两个标记，只设一个仍隐藏，两个都设后显示）、`test_shown_at_once_when_flags_already_set`（先设标记再加进树，立刻可见）、`test_reattach_after_flag_change_while_detached`（移出树 → 设标记 → 加回树，可见）
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现，跑 `--import`**
- [ ] **Step 4: 跑这个文件和完整测试，全过**
- [ ] **Step 5: 提交** `feat(components): FlagVisible shows a node once its flags are set`

### Task 5: 水闸杠杆配重谜（灰盒）

**Files:**
- Create: `frames/f_sluice/sluice_lever.gd`
- Modify: `frames/f_sluice/frame.tscn`（`Interactables` 下加 `Lever`）
- Modify: `frames/f_mill/frame.tscn`（`Interactables` 下加 `ChannelWater`：`FlagVisible`，`visible_when = [&"sawmill.sluice.solved"]`，子节点一个蓝色 `Polygon2D` 画出水渠的水面，位置在 `mill_to_sluice` 入口右下方、不压在入口矩形里）
- Modify: `core/game_flags.gd`（加 `SAWMILL_SLUICE_SOLVED := &"sawmill.sluice.solved"`）
- Modify: `tools/capture_art.gd`（加参数 `--set=<key>=<value>`，可重复；`value` 是 `true` 或整数；在 `nav.start` 之前写进 `GameState`；文件头的用法注释同步）
- Test: `tests/unit/test_sluice_lever.gd`、`tests/integration/test_sawmill_route.gd`

**Interfaces:**
- Consumes: Task 3 的 `Draggable`（`snapped`、`index()`、`locked`）；Task 4 的 `FlagVisible`。
- Produces（`class_name SluiceLever extends Node2D`）：
  - `const SLOT_DISTANCES: PackedInt32Array = [1, 2, 3, 4]`
  - `const STONE_WEIGHTS: PackedInt32Array = [1, 2, 3]`
  - `const GATE_WEIGHT := 4`、`const GATE_DISTANCE := 3`、`const TARGET := 12`
  - `static func torque(slots: PackedInt32Array) -> int` —— `slots[i]` 是第 i 块石头（重 `STONE_WEIGHTS[i]`）所在槽的序号
  - `static func gate_open(torque: int) -> float` —— `float(torque) / TARGET`；1.0 = 水面正好齐进水口
  - `@export var stones: Array[NodePath]` —— 三块 `Draggable`，顺序对应重 1、2、3
  - `func current_torque() -> int`
- 场景里的 `Lever`：子节点 `Stone1`/`Stone2`/`Stone3` 是同组（`group = &"sluice"`）的 `Draggable`，`snap_points` 是四个槽在 `Lever` 本地坐标里的位置，`state_flag` 分别是 `sawmill.sluice.stone1/2/3`，`initial_index` 分别是 0、1、2（初始力矩 1×1 + 2×2 + 3×3 = 14，闸门开过头，一眼看得出“过了”）。每块石头下挂一个 `Polygon2D`（大小随重量变）和刻痕数对应重量的灰盒标记。
- `SluiceLever` 行为：
  - `_ready()`：连上每块石头的 `snapped` → `_on_changed()`；如果 `GameFlags.SAWMILL_SLUICE_SOLVED` 已经设了，三块石头 `locked = true`。
  - `_on_changed()`：`queue_redraw()`；`current_torque() == TARGET` 时设解开标记，并锁住三块石头。
  - `_draw()`（灰盒）：支点、杠杆横梁（向石头一侧的倾斜角随力矩差变化，力矩差为 0 时水平）、四个槽和它们的刻痕（1–4 道）、闸门侧的配重块（4 道刻痕，挂在 3 格）、闸门（升起高度 ∝ `gate_open`）、一条水平的进水口高度线、闸门后的水面（`gate_open` 越接近 1 越齐进水口，大于 1 时画漫过岸的水）。

- [ ] **Step 1: 写单元测试**（`tests/unit/test_sluice_lever.gd`）

```gdscript
func test_target_is_gate_side_torque() -> void:
	assert_eq(SluiceLever.TARGET, SluiceLever.GATE_WEIGHT * SluiceLever.GATE_DISTANCE)
	assert_eq(SluiceLever.TARGET, 12)

func test_torque_of_initial_and_solution() -> void:
	assert_eq(SluiceLever.torque(PackedInt32Array([0, 1, 2])), 14)
	assert_eq(SluiceLever.torque(PackedInt32Array([3, 0, 1])), 12)

func test_solution_is_unique() -> void:
	var hits := 0
	for a in 4:
		for b in 4:
			for c in 4:
				if a == b or b == c or a == c:
					continue
				if SluiceLever.torque(PackedInt32Array([a, b, c])) == SluiceLever.TARGET:
					hits += 1
	assert_eq(hits, 1)

func test_gate_open_scales_with_torque() -> void:
	assert_almost_eq(SluiceLever.gate_open(12), 1.0, 1e-6)
	assert_almost_eq(SluiceLever.gate_open(6), 0.5, 1e-6)
```

- [ ] **Step 2: 写集成测试**（加在 `tests/integration/test_sawmill_route.gd`；`_sluice()` = 走到 `f_sluice` 后取 `_nav.current_frame()`，再找 `Interactables/Lever`）
  - `test_solving_the_sluice_sets_flag_and_locks_stones`：把重 1 的石头拖到槽 3（`begin_drag` 它当前位置 → `drag_to` 槽 3 的点 → `end_drag`），重 2 的到槽 0，重 3 的到槽 1（换位时按需要的顺序拖）；断言 `GameState.get_flag(GameFlags.SAWMILL_SLUICE_SOLVED)` 为真、三块 `locked`、`current_torque() == 12`。
  - `test_wrong_arrangement_does_not_solve`：只把重 3 的和重 1 的互换（力矩 3×1 + 2×2 + 1×3 = 10）；标记为假，石头没锁。
  - `test_rebuilt_sluice_restores_stones_and_lock`：解开后连续 `zoom_out(true)` 回到 `f_a`（这时 `f_sluice` 已经不在实时窗口里，实例被释放），再一路 `zoom_in` 回 `f_sluice`；新的 `Lever` 里三块石头的 `index()` 分别是 3、0、1，且 `locked`。
  - `test_mill_channel_water_follows_sluice_flag`：在 `f_mill` 时 `Interactables/ChannelWater` 不可见；设 `GameFlags.SAWMILL_SLUICE_SOLVED` 后可见。
- [ ] **Step 3: 跑这两个文件，确认失败**
- [ ] **Step 4: 实现 `sluice_lever.gd`，改两个场景和 `game_flags.gd`，跑 `--import`**
- [ ] **Step 5: 跑这两个文件和完整测试，全过**
- [ ] **Step 6: 真窗口截图检查**（截图工具要真窗口，不能 `--headless`）
  - 初始：`"$GODOT" --path . -s tools/capture_art.gd -- f_sluice` → `docs/art/captures/f_sluice.png`，改名为 `sluice_graybox_start.png`
  - 解开：`"$GODOT" --path . -s tools/capture_art.gd -- f_sluice --set=sawmill.sluice.stone1=3 --set=sawmill.sluice.stone2=0 --set=sawmill.sluice.stone3=1 --set=sawmill.sluice.solved=true` → 改名为 `sluice_graybox_solved.png`
  - 外景：`"$GODOT" --path . -s tools/capture_art.gd -- f_mill --set=sawmill.sluice.solved=true` → 改名为 `mill_graybox_water.png`
  - 工具顺带生成的 `*_mid.png` 不提交，删掉。
  - 用 Read 看三张图：初始时杠杆倾斜、闸门开过头、水漫过岸；解开后杠杆水平、水面齐进水口；外景里水渠有蓝色水面，且不压在水闸入口里。
- [ ] **Step 7: 提交** `feat(sawmill): sluice lever puzzle in graybox`（含三张截图）
