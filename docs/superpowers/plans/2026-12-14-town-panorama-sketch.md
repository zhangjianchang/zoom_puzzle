# 小城全景墨线草图 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 把全景 `f_town` 的占位棋盘格换成一幅能玩的墨线草图：从河对岸看山坡上的小城，锯木坊入口和周围连成一片、看不出矩形；水闸解开时外景和全景的河一起上色。

**Architecture:**
- 外景和全景的墨线都改成“笔画数据”：两个底图脚本各给出 `static func strokes() -> Array[SketchStroke]`，`_draw` 只负责画这些笔画。这样边缘对接可以由测试直接比数据，不靠截图。
- 外景（`MillSketchBack`）把碰边的线补到 0 和 1920；全景（新的 `TownSketchBack`）在锯木坊矩形外按 1/3 的位置、粗细、颜色接出去，全景所有线都用 1/3 的细线。
- 河的上色用现有的 `FlagVisible` 加 `Polygon2D` 平涂，外景、全景各一份，同一个标记 `sawmill.sluice.solved`。
- 牧场入口指向 `f_b`，用新标记 `town.pasture.open` 隐藏，`bare_when_hidden` 透出全景自己的墨线；删掉 `town_to_b`。

**Tech Stack:** Godot 4.7.2（gl_compatibility），GDScript 全静态类型，GUT。

**Spec:** [小城全景设计](../specs/2026-12-14-town-panorama-design.md)。重点是第 5.1–5.7 节和第 7 节。相关上位文档：[锯木坊区域设计](../specs/2026-12-10-sawmill-region-design.md) 第 8.2、10、11 节。上一份计划：[锯木坊 5a](2026-12-13-sawmill-5a-readability-sketch.md)（外景草图就是它做的）。

## Global Constraints

**环境、测试、提交**
- Godot 路径：本机 `/Users/zhangjianchang/项目/aistudio/_tools/Godot.app/Contents/MacOS/Godot`，下文记作 `$GODOT`。
- 完整测试：`GODOT=$GODOT bash tools/ci/run_tests.sh`，当前基线 **373** 个测试全过（已知的两处提示见交接文档第 1 节）。
- 单个文件：`"$GODOT" --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/<path>.gd -gexit`。
- 新增 `class_name` 以后先跑 `"$GODOT" --headless --path . --import`；新脚本的 `.uid` 文件一起提交。
- 写法：GDScript 全部静态类型；GUT 测试函数写 `-> void`；`before_each` 第一行 `GameState.reset()`；设 `sawmill.sluice.solved` 的测试同时预设 `sawmill.sluice.stone1=3`、`stone2=0`、`stone3=1`。
- 提交：`git add` 按路径逐个加，不提交 `project.godot`，提交信息末尾加 `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`。

**谜题规则不动**
- `MillViewpoint.ALIGNED_X = 860`、`ALIGNED_INDEX = 28`、`ALIGN_TOLERANCE = 40`；偏移系数默认 `(0.04, 0.12, 0.25, 0.04, 0.12)`，F7 加宽 `(0.02, 0.2, 0.32, 0.02, 0.2)`；船的吸附点 x 300–1300（步长 20，序号 0–50）、y 1040。
- `ViewSymbol`、`ViewSymbolPart` 的几何一律不改。

**画面**
- 画布 1920×1200；纸 `#efe6d2`，墨 `#2e2b27`（`MillSketchBack.PAPER` / `INK`）；淡墨不透明度 `MillSketchBack.FAINT = 0.45`。
- 外景三个入口矩形：`mill_to_sluice` (80,120,480,300)、`mill_to_gears` (1360,140,480,300)、`mill_to_bench` (1360,800,480,300)；灰盒外框宽 40（`GrayboxFrameRing.WIDTH`）。外景的线不进入“入口矩形向外扩 40”的范围。
- 全景入口：`town_to_mill` (100,600,640,400)；`town_to_pasture` (1380,190,480,300)；教堂广场只留位置 (900,500,480,300)，不建入口。
- 全景里锯木坊的换算：`TownSketchBack.MILL_RECT = Rect2(100, 600, 640, 400)`，`MILL_SCALE = 640.0 / 1920.0`，外景点 p 对应全景点 `MILL_RECT.position + p * MILL_SCALE`。
- 全景线宽三档：`4/3`（对应外景的墨线 4）、`1.0`（对应外景淡墨 3）、`2/3`（对应外景细线 2）。全景任何一笔都不超过 `4/3`、不小于 `2/3`。
- 线索红 `ArtPaths.CLUE_RED`；全景只有红旗这一处红。
- 河的上色色：沿用外景现在的 `Color(0.82, 0.9, 0.93, 1)`。

**状态标记**（本计划新增）
- `GameFlags.TOWN_PASTURE_OPEN := &"town.pasture.open"`：bool，Demo 里永远不设。

## Review Focus

1. 从书房（`f_a`）看墙上的画时，全景里的锯木坊是快照。水闸刚解开后缩回书房，快照要刷新成有水、河是浅蓝的样子（`SnapshotCache` 监听标记变化）。由 Task 4 的书房截图检查。
2. 船停在两端（序号 0 和 50）、F7 加宽、F5 皮带版，任何组合下外景会动的三层都不碰边。由 Task 1 的 `test_moving_layers_stay_off_edges` 覆盖全部组合。
3. 全景里点牧场那一块，不能放大、不报错，也不会被提示当成路线。由 Task 2 的 `test_pasture_door_stays_shut_in_demo` 检查 `zoom_in` 返回假，入口里什么都不显示；再由 `test_hint_route.gd` 现有的断言（全景里去锯木坊各谜题都走 `town_to_mill`）兜住。
4. 入口挪了位置以后，提示引路的光框、`SolveCue` 的“往外走”提示照常落在新矩形上。由现有的 `test_hint_panel.gd`、`test_hint_service.gd` 全过来保证，它们按入口 id 找门，不写死坐标。
5. F4 巡游开局会 `GameState.reset()`，重置后还要能走大闭环。由 Task 2 的 `test_start_sets_open_flags` 检查。

---

### Task 1: 外景：笔画数据、线补到边缘、河随水闸上色

**Files:**
- 新建：`frames/sketch_stroke.gd`（`class_name SketchStroke`）、`tests/unit/test_mill_edges.gd`
- 修改：`frames/f_mill/mill_sketch_back.gd`、`frames/f_mill/frame.tscn`（`Art/River` 换成 `Art/RiverWash`）

**Interfaces:**
- Produces:
  - **`SketchStroke`**（`extends RefCounted`）：
    - `var points: PackedVector2Array`、`var width: float`、`var color: Color`；
    - `func _init(p_points: PackedVector2Array, p_width: float, p_color: Color)`；
    - `static func draw_all(canvas: CanvasItem, strokes: Array[SketchStroke]) -> void`：逐笔 `draw_polyline(points, color, width, true)`；
    - `static func bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, steps: int = 16) -> PackedVector2Array`：`steps + 1` 个点，替代 `MillSketchBack._curve` 里的采样。
  - **`MillSketchBack.strokes() -> Array[SketchStroke]`**（static）：外景不动底层的全部墨线。`_draw` 先铺纸，再 `SketchStroke.draw_all(self, strokes())`。
  - 场景节点 **`Art/RiverWash`**（`FlagVisible`，`visible_when = [sawmill.sluice.solved]`），下面两个 `Polygon2D`：`Left` (0,990)–(1320,1110)、`Right` (1880,990)–(1920,1110)，颜色是河的上色色。

- [ ] **Step 1: 写测试 `tests/unit/test_mill_edges.gd`**
  - 测试里的小工具 `_edge_ends(strokes) -> Array[Dictionary]`：收集每笔落在画布边上的端点（`x` 等于 0 或 1920、`y` 等于 0 或 1200，误差 0.01），记下点、宽度、颜色。
  - `test_left_edge_points`：左边缘恰好 5 个端点，按 y 排序：
    - 地平线，淡墨、宽 3，y 在 520–540；
    - 棚子屋檐，墨、宽 4，y = 509.78 ± 0.1（把 (22,508)–(318,484) 延到 x 0）；
    - 地面线，墨、宽 4，y = 760；
    - 河的两条岸线，墨、宽 4，y = 988 和 1112。
  - `test_right_edge_points`：右边缘恰好 7 个端点：屋脊（墨、宽 4，y = 70）；四条墙板（淡墨、宽 2，y = 520 / 580 / 640 / 700）；两条岸线（y = 988 / 1112）。
  - `test_no_edge_points_top_or_bottom`：上下边缘没有端点（外景的天空和河下面都是空纸）。
  - `test_strokes_stay_clear_of_portal_frames`：每笔每个点都不在三个入口矩形各向外扩 40 的范围内（岸线在锯台外框处断开：左段到 x 1320，右段从 x 1880 起）。
  - `test_moving_layers_stay_off_edges`：对 `part` 0、1、2，`belt` 真、假，两组系数（默认、加宽）里这一层的系数，船在 x 300 和 x 1300：`ViewSymbolPart.scenery / decor / leaves / fills` 的所有点加上 `MillViewpoint.layer_offset(boat_x, factor)` 以后，x 在 [10, 1910]、y 在 [10, 1190]。
  - `test_river_wash_follows_sluice`：实例化 `frames/f_mill/frame.tscn`；`Art/RiverWash` 一开始不可见；按 Global Constraints 设好三块石头和 `sawmill.sluice.solved` 后可见；`Left` 多边形的最小 x 是 0，`Right` 的最大 x 是 1920，两块的 y 范围都是 990–1110；旧的 `Art/River` 节点不存在。
- [ ] **Step 2: 跑这个文件，确认失败**（`SketchStroke` 不存在）
- [ ] **Step 3: 实现**
  - 新建 `SketchStroke`。
  - `MillSketchBack`：把现有每条线改成 `strokes()` 里的一笔，数值不变，只做下面这些延长：
    - 地平线：在 (330,526) 左边加一段延到左边缘，y 自定在 520–540，淡墨宽 3，从棚子后面穿过；
    - 地面线 (20,760) → 从 x 0 起；棚子屋檐 (22,508)–(318,484) 延到 x 0；
    - 屋脊和四条墙板画到 x 1920；
    - 河岸：`RIVER` 的两条线改成从 x 0 到 1320、从 1880 到 1920 两段（y 988 和 1112 不变）。
  - `frame.tscn`：删 `Art/River`，在原位置（`Art/ChannelWater` 后面）加 `Art/RiverWash`。注释里提到 `Art/River` 的地方一起改。
- [ ] **Step 4: `--import`；跑 `test_mill_edges.gd`、`tests/integration/test_mill_sketch.gd`、`tests/unit/test_view_symbol.gd`，全过；再跑完整测试**
- [ ] **Step 5: 提交** `feat(sawmill): mill sketch lines reach the frame edges; river colours with the sluice`

---

### Task 2: 全景的入口和导航图

**Files:**
- 修改：`core/game_flags.gd`、`data/frames/f_town.tres`、`frames/f_town/frame.tscn`（只改入口节点，删 `Art/Front` 的灰盒外框和 `Art/Back` 的 “F_TOWN” 字样，底色先保留纯纸色）、`debug/auto_tour.gd`
- 修改测试：`tests/unit/test_world_graph.gd`、`tests/integration/test_hint_panel.gd`、`tests/integration/test_sawmill_route.gd`、`tests/integration/test_auto_tour.gd`

**Interfaces:**
- Produces:
  - `GameFlags.TOWN_PASTURE_OPEN`。
  - `f_town` 的入口：`town_to_mill` rect (100,600,640,400) → `f_mill`；`town_to_pasture` rect (1380,190,480,300) → `f_b`，`visible_when = [TOWN_PASTURE_OPEN]`，`bare_when_hidden = true`，`cover` 不设。没有 `town_to_b`。
  - **`AutoTour.open_flags: Array[StringName]`**（`@export`，默认 `[GameFlags.TOWN_PASTURE_OPEN]`）：`start()` 里 `GameState.reset()` 之后逐个设为真；`loop_portals` 默认改成 `[a_to_b, town_to_pasture, b_to_c, c_to_a]`。

- [ ] **Step 1: 改测试**
  - `test_world_graph.gd` 的 `test_shipped_graph_routes_study_through_town`：去掉 `town_to_b` 那行，改成断言 `town_to_mill` 的 rect 是 (100,600,640,400)；`town_to_pasture` 的 target 是 `f_b`、`visible_when == [GameFlags.TOWN_PASTURE_OPEN]`、`bare_when_hidden` 为真；`g.get_portal(&"f_town", &"town_to_b")` 为 null；`g.validate()` 为空。
  - `test_sawmill_route.gd`：
    - `test_ending_loop_still_closes_through_town` 开头设 `TOWN_PASTURE_OPEN`，入口序列里 `town_to_b` 换成 `town_to_pasture`；
    - 新增 `test_pasture_door_stays_shut_in_demo`：从 `f_a` 走到 `f_town`；`_nav.zoom_in(&"town_to_pasture", true)` 返回假，仍在 `f_town`；全景当前画面里 `town_to_pasture` 这个 `ZoomPortal` 的 `content_kind()` 是 `&""`（什么都不显示）。
  - `test_hint_panel.gd` 的 `test_leaving_another_way_clears_the_glow`：`_start()` 之后设 `TOWN_PASTURE_OPEN`，`town_to_b` 换成 `town_to_pasture`，其余断言不变（离开后在 `f_b`）。
  - `test_auto_tour.gd` 新增 `test_start_sets_open_flags`：`_tour.open_flags = [&"test.open"]`，开始巡游后（`start()` 内部已经 reset）`GameState.get_flag(&"test.open")` 为真。
- [ ] **Step 2: 跑这四个文件，确认新断言失败**
- [ ] **Step 3: 实现**：加标记常量；改 `f_town.tres`；`frame.tscn` 的 `Portals` 下删 `town_to_b`、加 `town_to_pasture`、挪 `town_to_mill`；`Art/Back` 先用 `GrayboxArt`、`base_color` 设成纸色、`label` 置空，`Art/Front` 删掉；`AutoTour` 加 `open_flags`。`main.tscn` 里的 `AutoTour` 节点用默认值即可。
- [ ] **Step 4: 跑完整测试，全过**（`test_world_graph.gd` 里检查场景入口和数据一致的那条测试也要过）
- [ ] **Step 5: 提交** `feat(town): pasture door to the hut, hidden in the demo; drop the town_to_b shortcut`

---

### Task 3: 全景墨线草图

**Files:**
- 新建：`frames/f_town/town_sketch_back.gd`（`class_name TownSketchBack`）、`tests/unit/test_town_sketch.gd`
- 修改：`frames/f_town/frame.tscn`（`Art/Back` 换成 `TownSketchBack`；加 `Art/RiverWash`）

**Interfaces:**
- Consumes：`SketchStroke`、`MillSketchBack.strokes()`（Task 1）；入口矩形（Task 2）。
- Produces：
  - **`TownSketchBack`**（`Node2D`）：
    - 常量 `MILL_RECT := Rect2(100, 600, 640, 400)`、`MILL_SCALE := 640.0 / 1920.0`、`SQUARE_RECT := Rect2(900, 500, 480, 300)`；
    - 常量 `FLAG: PackedVector2Array`（红旗旗面多边形）、`FLAG_FOOT: Vector2`（旗杆脚）；
    - 常量 `BRIDGE_X: float`：河的延续区在下游停在这座桥，取值在 1000–1300；
    - `static func strokes() -> Array[SketchStroke]`：全景全部墨线（含旗杆，不含旗面）；
    - `_draw`：铺纸色，画 `strokes()`，最后用 `ArtPaths.CLUE_RED` 填 `FLAG`。
  - 场景节点 **`Art/RiverWash`**（`FlagVisible`，`visible_when = [sawmill.sluice.solved]`）下两个 `Polygon2D`：`Left` 从 x 0 到 x 100，`Right` 从 x 740 到 `BRIDGE_X`；颜色是河的上色色。

- [ ] **Step 1: 写测试 `tests/unit/test_town_sketch.gd`**
  - 小工具 `_map(p: Vector2) -> Vector2`：`TownSketchBack.MILL_RECT.position + p * TownSketchBack.MILL_SCALE`。
  - `test_joins_every_mill_edge_point`：对 `MillSketchBack.strokes()` 每个落在画布边上的端点 p（同 Task 1 的判定），全景里有一笔的某个端点离 `_map(p)` ≤ 1.0；这一笔的宽度等于外景那笔宽度 × `MILL_SCALE`（±0.01），颜色每个通道相等（±0.01）；这一笔紧挨那个端点的下一个点不在 `MILL_RECT` 里面。
  - `test_nothing_dead_ends_at_mill_rect`：
    - 全景每笔每个点都不在 `MILL_RECT` 内部（边上可以）；
    - 每个落在 `MILL_RECT` 边上（±0.5）的点，都离某个 `_map(p)` ≤ 1.0；
    - 每段线段的中点都不在 `MILL_RECT` 内部（防止一笔斜着切过矩形的角）。
  - `test_lines_are_thin`：每笔宽度在 [2/3 − 0.01, 4/3 + 0.01]。
  - `test_flag_is_the_only_red_and_outside_portals`：
    - `FLAG` 每个点都不在 `MILL_RECT`、`town_to_pasture` 的 rect、`SQUARE_RECT` 里；
    - `FLAG_FOOT` 离全景屋脊那一笔（从 `_map((1920, 70))` 接出去的那笔）≤ 2.0，且 `FLAG_FOOT.x` 在 (740, 800)；
    - 没有一笔的颜色离 `ArtPaths.CLUE_RED` 的 RGB 距离 ≤ 0.26。
  - `test_square_left_open`：`SQUARE_RECT` 中间那块地（取 `SQUARE_RECT` 的下半部，宽 200 以上的一条）里没有房子：没有一笔的点落在 `Rect2(SQUARE_RECT.position.x + 140, SQUARE_RECT.position.y + 170, 200, 100)` 里。具体空地位置可以改，但要改常量而不是删测试。
  - `test_river_wash_continues_the_mill_river`：实例化 `frames/f_town/frame.tscn`；`Art/RiverWash` 一开始不可见，设好水闸后可见；`Left` 有顶点 (100,930) 和 (100,970)（±0.5），最小 x 是 0；`Right` 有顶点 (740,930) 和 (740,970)，最大 x 是 `BRIDGE_X`；全景里有一笔的所有点 x 都在 `BRIDGE_X ± 30` 以内、y 跨过 930–970（那座桥）。
  - `test_whole_town_in_view`：全景每笔的点 y 都在 [0, 1200]，且房子、教堂、牧场这些都会画（`strokes().size()` ≥ 40，作为“不是空图”的下限）。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现**
  - 构图照规格第 5.1 节和下面的位置：
    - 远山：只在 `MILL_RECT` 右边（x > 760）的上方画，山脚落到城后的坡上；锯木坊上方（x 100–740、y < 600）只有天空。外景左边缘接出的地平线（全景 y ≈ 776）在 x 0–100 之间向左延伸成一道低矮的山脊。
    - 锯木坊：矩形外接出屋脊、四条墙板、木房子右墙和屋顶的右坡，房子右端在 x 800 左右；红旗插在这段屋脊上，离矩形近一点。
    - 河：从左边缘到右边缘横穿，经过矩形的那一段在 y 930–970，往右可以慢慢变宽；`BRIDGE_X` 处画一座小桥。
    - 小城：从 x 800 起沿坡往右上爬，房子若干；教堂和广场空地在 `SQUARE_RECT` 里，广场地面是一块朝观者倾斜的平地；牧场在 `town_to_pasture` 的矩形里，画围栏和草坡（隐藏时透出来的就是它）。
    - 我们这一岸：最下面一窄条草岸，几笔草。
  - 线宽只用三档，见 Global Constraints；淡墨用 `Color(INK, FAINT)`。
  - 形状和房子数量留给实现者，测试守住的是接缝、细线、红旗和空地。
- [ ] **Step 4: `--import`；跑 `test_town_sketch.gd`、`test_mill_edges.gd`、`test_world_graph.gd`，全过；再跑完整测试**
- [ ] **Step 5: 提交** `feat(town): ink sketch panorama seen from across the river, joined to the mill exterior`

---

### Task 4: 截图、文档

**Files:**
- 新增截图：`docs/art/captures/town_sketch.png`、`town_sketch_water.png`、`town_sketch_boat_left.png`、`town_sketch_boat_right.png`、`town_sketch_aligned.png`、`study_town_sketch.png`、`mill_sketch_edges.png`
- 修改：`docs/HANDOFF.md`、`docs/superpowers/specs/2026-12-10-sawmill-region-design.md`、`docs/superpowers/specs/2026-12-09-game-design-sketchbook-village-design.md`、`docs/superpowers/specs/2026-12-14-town-panorama-design.md`

- [ ] **Step 1: 截图**（需要真窗口；每条输出 `docs/art/captures/<frame_id>.png`，按下面改名，删掉 `*_mid.png`）。水闸解开时都带上 `--set=sawmill.sluice.stone1=3 --set=sawmill.sluice.stone2=0 --set=sawmill.sluice.stone3=1`，下面记作 `$STONES`。
  - `-- f_town` → `town_sketch.png`
  - `-- f_town --set=sawmill.sluice.solved=true $STONES` → `town_sketch_water.png`
  - `-- f_town --set=sawmill.view.boat=0` → `town_sketch_boat_left.png`
  - `-- f_town --set=sawmill.view.boat=50 --set=debug.sketch.wide=true` → `town_sketch_boat_right.png`
  - `-- f_town --set=sawmill.sluice.solved=true $STONES --set=sawmill.view.boat=28 --set=sawmill.view.solved=true` → `town_sketch_aligned.png`
  - `-- f_a --set=sawmill.sluice.solved=true $STONES` → `study_town_sketch.png`，然后 `git checkout -- docs/art/captures/f_a.png` 恢复原图
  - `-- f_mill --set=sawmill.sluice.solved=true $STONES` → `mill_sketch_edges.png`
- [ ] **Step 2: 看截图**：每张里锯木坊矩形的四条边都看不出断线、错位或色块的直边；`study_town_sketch.png` 里墙上画中的锯木坊那块，河也是浅蓝（Review Focus 第 1 条）。有问题回到 Task 1 或 3 修。
- [ ] **Step 3: 改文档**
  - 全景规格：状态改成“墨线草图版已完成”，第 7 节末尾记下完成日期和截图名。
  - 锯木坊规格：第 10 节 `f_town` 一行改成三块延续区（链到全景规格第 5.4 节）；第 11 节注明红旗插在矩形外的那段屋顶上；第 8.2 节补一句“会动的三层不碰外景边缘，由 `test_mill_edges.gd` 守住”。
  - 游戏设计第 6.2 节：加一句“全景构图见小城全景设计”。
  - 交接文档：
    - 第 0.1 节改成已定，链到全景规格和本计划；
    - 第 1 节第 6 条加上新截图的命令；
    - 第 4 节加一条“小城全景墨线草图（2026-12-14）”，写清改了哪些文件、新标记、测试数；
    - 第 6 节 5d 一行注明全景正式美术按全景规格第 8 节做；5e 一行加“全景里的提示换成不描矩形的做法（例如让红旗闪）”；
    - 第 7 节加两条：从书房放大进全景时锯木坊那块是 480×300 的快照，到达时会跳一下（全景规格第 5.8 节，等作者试玩后定）；外景里三个入口在草图阶段仍是深色灰盒框，全景里看得到缩小的深色方块。
- [ ] **Step 4: 跑完整测试，全过；记下新的测试总数写进交接文档**
- [ ] **Step 5: 提交** `docs: town panorama sketch captures and handoff`
