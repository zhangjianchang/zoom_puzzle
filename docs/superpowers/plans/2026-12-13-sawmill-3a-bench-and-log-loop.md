# 锯木坊 3a：锯台拼木板、原木截面与小闭环（灰盒）Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 把锯木坊主线的最后一道谜和 Demo 的结尾接进游戏：齿轮箱解开后外景出现锯台入口；锯台上五块木板按年轮拼回原木（可单击翻转 180°），拼好后原木端面成为入口；原木截面的年轮中心是入口，放大进去回到锯木坊外景（小闭环）。

**Architecture:** `Draggable` 加两项通用能力：按档位转动（单击转一档，档位记在状态标记里）和矩形抓取区。入口定义加一个“隐藏时什么都不画”的开关，让锯台上的入口在出现前不遮住木板。锯台的几何和判定写成纯静态函数（`BenchRules`），场景里五块木板是同组的 `Draggable`，一个脚本画原木轮廓、判定解开。原木截面画面按同一套年轮数据放大 2.4 倍来画。小闭环直接用现有的导航栈截断，不改导航器。

**Tech Stack:** Godot 4.7.2（gl_compatibility），GDScript 全静态类型，GUT。

**Spec:** [锯木坊区域设计](../specs/2026-12-10-sawmill-region-design.md)（第 6、7、8.4、8.6、9、12 节）。上一份计划：[锯木坊 2](2026-12-10-sawmill-2-view-and-gears.md)（视点对齐、齿轮箱、`SolveCue`、`NewMark` 都已完成）。

**这份计划相对规格的取舍**（作者审计划时请确认）：
- **拆成 3a / 3b**：规格里的锯木坊 3 包括节疤深处难题。本计划只做主线和小闭环，节疤（`f_knot`、`Rotatable`、交叉定年）放到 3b。本计划先定下年轮的宽窄序列，3b 用它设计水位石。3b 要注意：节疤画在原木截面上，会随 `flipped` 转 180°，而入口矩形是固定的。
- **木板放到任何槽都吸附**：规格写“位置对、方向错时不吸附”。那样每块板最多试 10 次就能试出来，年轮也不用看了。改为任何木板都能放进任何槽、互相换位，五块全对时才解开；年轮在接缝处连不连得上就是反馈。
- **单击木板翻转**：规格写“点击或右键旋转”。右键在全局是缩小，所以只用单击（按下到松开移动不超过 8 像素）。
- **整根原木转 180° 拼好也算解开**：这时年轮同样处处连续，不算会让玩家觉得“明明拼好了”。记一个标记 `sawmill.bench.flipped`，原木截面画面跟着转 180°。
- **锯开原木不做动画**：锯台入口出现前用框架默认的灰色遮盖块（和齿轮箱入口一样）。
- **外景的水车和锯子上移**，给第三个入口腾位置（见 Task 4）。船拖到最右边时，船尾会被锯台入口的外框压住一点，灰盒可以接受。

## Global Constraints

- Godot 路径：本机 `/Users/zhangjianchang/PROJECT/_tools/Godot.app/Contents/MacOS/Godot`（下文记作 `$GODOT`）。测试命令：`GODOT=$GODOT bash tools/ci/run_tests.sh`；当前基线 **226** 个测试全过。单个文件：`"$GODOT" --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/<path>.gd -gexit`。
- 新增 `class_name` 后先跑 `"$GODOT" --headless --path . --import`；新脚本的 `.uid` 文件一起提交。
- GDScript 全部静态类型；GUT 测试函数写 `-> void`；`before_each` 第一行 `GameState.reset()`。
- 画布 1920×1200，16:9 安全区 y 60–1140；入口矩形 16:10、宽至少 480、缩放倍数不超过 4；每个画面最多 3 个入口；入口外框（`GrayboxFrameRing`，宽 40）不能画出画布。
- 灰盒里不用线索红。
- 状态标记（本计划新增）：`sawmill.bench.solved`（bool）、`sawmill.bench.flipped`（bool）、`sawmill.bench.b0`–`b4`（int，木板所在吸附点序号）、`sawmill.bench.t0`–`t4`（int，木板转动档位 0/1）、`sawmill.bench_door.seen`（bool）。已有：`sawmill.gears.solved`。
- 锯台数值（已用穷举脚本验证：外形对得上的 8 种摆法里，年轮连续的只有正着拼和整根转 180° 两种）：原木圆心 **(960, 600)**、半径 **240**；切成 **5** 块、每块宽 **96**（第 k 块占 x ∈ [720 + 96k, 816 + 96k]）；髓心偏离圆心 **(30, −20)**；年轮宽窄序列（从髓心往外，2 = 宽年、1 = 窄年）**[2,2,2,1,2,2,1,1,2,1,2,2,1,2,1,1,2,2,1,2,1,2,1,2]**（24 圈，总和 38）。
- 原木截面画面 = 锯台入口矩形 **(560, 350, 800, 500)** 放大 **2.4** 倍：截面圆心 (960, 600)、半径 **576**。
- 不提交、不暂存 `project.godot`；按路径逐个 `git add`，不要 `git add -A`。
- 提交信息结尾：`Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`。
- 分支 `game/sketchbook-framework`，就地工作；不推送。

## Review Focus

1. 拖着木板走了一段又拖回原处松开：不能算单击、不能翻转（判断“移动超过 8 像素”看的是整个按住期间，不只是松开点）。
2. 木板拖到被占的槽：两块换位，各自的翻转档位不变（档位属于木板，不属于槽）。
3. 锯台还没拼好时，原木截面的入口是隐藏的：它所在的矩形里什么都不画，木板和原木轮廓都看得见；锯台作为外景入口里的快照或实时内层时也一样，缩出去再进来以后也一样。
4. 从年轮中心放大回到外景：不设结局标记、不发 `loop_closed`；外景的外层是全景；之后缩小去的是全景，不是原木截面。
5. 解开（包括整根转 180° 那种）后画面被释放重建：木板回到标记记着的位置和档位、保持锁住，单击也不能再翻；原木截面按 `flipped` 画。

---

### Task 1: `Draggable` 按档位转动、矩形抓取区

**Files:**
- Modify: `components/draggable.gd`
- Test: `tests/unit/test_draggable.gd`

**Interfaces:**
- Produces（全部加在 `Draggable` 上，默认值保持现有行为不变）：
  - `signal turned(step: int)`
  - `const CLICK_SLOP := 8.0`
  - `@export var turn_steps: int = 1` —— 大于 1 时可以转动，每档 `TAU / turn_steps`
  - `@export var turn_flag: StringName` —— int 标记，记当前档位
  - `@export var initial_turn: int = 0` —— 标记不存在时的档位
  - `@export var grab_size: Vector2 = Vector2.ZERO` —— 非零时，按在以 `position` 为中心、这个大小的矩形里就能抓起（代替 `grab_radius`）
  - `func turn_index() -> int`
  - `func turn() -> void` —— `turn_steps > 1` 且没锁时转到下一档（循环），写 `turn_flag`，设 `rotation`，发 `turned`
  - `func release(parent_pos: Vector2) -> void` —— 指针在 `parent_pos` 松开：如果这次按住期间从按下点移动从没超过 `CLICK_SLOP`，并且 `turn_steps > 1`，就 `cancel_drag()` 再 `turn()`；否则 `end_drag()`
- 行为：`_ready` 从 `turn_flag` 读档位（越界用 `initial_turn`），设 `rotation = TAU * 档位 / turn_steps`。`begin_drag` 记下按下点，并清掉“移动过”的记号；`drag_to` 距按下点超过 `CLICK_SLOP` 时记上。`_unhandled_input` 里松开时改调 `release(pos)`。

- [ ] **Step 1: 写测试**（加在 `test_draggable.gd`；新建一块 `turn_steps = 2`、`turn_flag = &"t.turn"` 的 `Draggable`，吸附点用文件里的 `POINTS`）
  - `test_turn_cycles_and_persists`：`turn()` 后 `turn_index() == 1`、`rotation` 约等于 `PI`、标记为 1；再 `turn()` 回到 0。
  - `test_turn_restored_from_flag`：先设 `t.turn = 1`，加进树后 `turn_index() == 1`、`rotation` 约等于 `PI`。
  - `test_click_turns_in_place`：`begin_drag(p)`，`drag_to(p + Vector2(5, 0))`，`release(p + Vector2(5, 0))`；档位变 1，`index()` 不变，`position == POINTS[index]`。
  - `test_drag_away_and_back_does_not_turn`：`begin_drag(p)`，`drag_to(p + Vector2(40, 0))`，`drag_to(p)`，`release(p)`；档位仍为 0。
  - `test_release_after_real_drag_snaps`：拖到 `POINTS[3]` 再 `release`，序号 3、档位 0。
  - `test_locked_piece_does_not_turn`：`locked = true`，`turn()` 后档位仍为 0，没发 `turned`。
  - `test_swap_keeps_each_turn`：两块同组、都能转，A 档位 1；把 A 拖到 B 的点上；两块换位后 A 仍为 1、B 仍为 0。
  - `test_grab_size_rect`：`grab_size = Vector2(96, 400)`，`grab_radius = 10`；`begin_drag(position + Vector2(0, 180))` 成功；另一块上 `begin_drag(position + Vector2(60, 0))` 失败。
  - `test_non_turnable_click_behaves_as_before`：`turn_steps = 1` 的块按下就松开，`snapped` 发出、档位标记不存在。
- [ ] **Step 2: 跑这个文件，确认新测试失败**
- [ ] **Step 3: 实现**
- [ ] **Step 4: 跑这个文件和完整测试，全过**
- [ ] **Step 5: 提交** `feat(components): Draggable can turn in steps on click and grab by a rect`

### Task 2: 隐藏时什么都不画的入口

**Files:**
- Modify: `zoom/portal_def.gd`、`zoom/zoom_portal.gd`、`zoom/live_window.gd`
- Test: `tests/integration/test_zoom_navigator.gd`

**Interfaces:**
- Produces:
  - `PortalDef`：`@export var bare_when_hidden: bool = false` —— 隐藏时入口里什么都不显示（不画遮盖图，也不画灰色占位块），透出父画面自己画的东西和它的交互物。
  - `ZoomPortal`：`func clear() -> void` —— 去掉当前内容（不是实时画面时释放它），`content_kind()` 变为 `&"empty"`。
  - `LiveWindow`：`_fill_current` 和 `_fill_frame` 里所有 `node.show_cover(p.cover)` 改为：`bare_when_hidden` 时 `node.clear()`，否则照旧。

- [ ] **Step 1: 写测试** `test_bare_hidden_portal_shows_nothing`：`var g := (load("res://tests/fixtures/ring_graph.tres") as WorldGraph).duplicate(true)`；`g.get_portal(&"f_a", &"a_secret").bare_when_hidden = true`；用它起导航器，`start(&"f_a")`；`current_frame().get_portal(&"a_secret").content_kind() == &"empty"`，且这个入口节点没有子节点；`zoom_in(&"a_to_b", true)` 再 `zoom_out(true)` 后仍是 `&"empty"`。同一文件里对照一条：不设这个开关时是 `&"cover"`（如果已有测试覆盖了就不加）。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现**
- [ ] **Step 4: 跑这个文件和完整测试，全过**
- [ ] **Step 5: 提交** `feat(zoom): portals can show nothing while hidden`

### Task 3: 锯台规则（纯函数）

**Files:**
- Create: `frames/f_bench/bench_rules.gd`
- Test: `tests/unit/test_bench_rules.gd`

**Interfaces:**
- Produces（`class_name BenchRules extends RefCounted`，全部 `static`；坐标是 `f_bench` 画面坐标，除非另说）：
  - 常量：`LOG_CENTER := Vector2(960, 600)`、`LOG_RADIUS := 240.0`、`PITH_OFFSET := Vector2(30, -20)`、`BOARD_COUNT := 5`、`BOARD_WIDTH := 96.0`、`RING_WIDTHS: PackedInt32Array`（全局约束里的 24 个数）、`TRAY: PackedVector2Array = [(180, 600), (320, 600), (460, 600), (1480, 600), (1620, 600)]`、`FIRST_SLOT := 5`
  - `func slot_point(slot: int) -> Vector2` —— 第 `slot` 个槽的中心：`LOG_CENTER + Vector2(-LOG_RADIUS + BOARD_WIDTH * (slot + 0.5), 0)`
  - `func snap_points() -> PackedVector2Array` —— `TRAY` 接着 5 个槽（序号 0–4 是木堆，5–9 是槽）
  - `func ring_count() -> int`
  - `func ring_radius(k: int) -> float` —— 第 k 圈（0 起）的外边界半径：`LOG_RADIUS * 累计宽度(k) / 宽度总和`，最后一圈等于 `LOG_RADIUS`
  - `func ring_center(k: int) -> Vector2` —— 相对 `LOG_CENTER` 的偏移：`PITH_OFFSET * (1 - ring_radius(k) / LOG_RADIUS)`（越往外越靠近原木圆心，圈圈互相嵌套、不相交）
  - `func board_outline(board: int) -> PackedVector2Array` —— 第 `board` 块的外形（原木圆盘和它那一竖条的交集），以 `slot_point(board)` 为原点；圆弧每段不超过 4°
  - `func arcs_in_strip(center: Vector2, radius: float, x0: float, x1: float) -> PackedVector2Array` —— 圆落在竖条 x ∈ [x0, x1] 里的弧段，每项是 (起始角, 结束角)（弧度，`draw_arc` 用的方向）；圆和竖条不相交时为空
  - `func solved_turn(slots: PackedInt32Array, turns: PackedInt32Array) -> int` —— `slots[k]`、`turns[k]` 是第 k 块的吸附点序号和档位。全部 `slots[k] == FIRST_SLOT + k` 且 `turns[k] == 0` 返回 **0**（正着拼好）；全部 `slots[k] == FIRST_SLOT + 4 - k` 且 `turns[k] == 1` 返回 **1**（整根转 180°）；否则 **-1**

- [ ] **Step 1: 写测试**
  - `test_slot_points`：`slot_point(0) == Vector2(768, 600)`、`slot_point(4) == Vector2(1152, 600)`；`snap_points().size() == 10`，序号 5 是 `slot_point(0)`。
  - `test_rings_nest_and_reach_bark`：`ring_count() == 24`；`ring_radius(23) == 240`；每相邻两圈，内圈圆心到外圈圆心的距离 + 内圈半径 < 外圈半径。
  - `test_arcs_in_strip`：圆心 (0, 0)、半径 100、竖条 [−200, 200] → 一段覆盖整圆（总角度约 `TAU`）；竖条 [150, 200] → 空；竖条 [0, 50] → 两段，总角度约 `2 * (acos(0) - acos(0.5))`。
  - `test_outer_board_turned_matches_other_outer`：`board_outline(0)` 每个点取反（转 180°）后，包围盒和 `board_outline(4)` 的包围盒在 0.01 内相同，面积在 0.5 内相同；第 1、3 块同样。
  - `test_solved_turn`：正解返回 0；整根转 180° 返回 1；只把中间那块翻过来返回 -1；第 1、3 块互换并都翻过来、其余不动返回 -1；有一块还在木堆里返回 -1。
  - `test_only_two_solutions`：五块放进五个槽的全部排列 × 全部 32 种档位里，`solved_turn != -1` 的恰好 2 种。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现，跑 `--import`**
- [ ] **Step 4: 跑这个文件和完整测试，全过**
- [ ] **Step 5: 提交** `feat(sawmill): bench rules for the log boards, rings and the two solutions`

### Task 4: 锯台画面、外景的锯台入口

**Files:**
- Create: `frames/f_bench/bench_puzzle.gd`、`frames/f_bench/board_face.gd`、`frames/f_bench/frame.tscn`、`data/frames/f_bench.tres`
- Create: `frames/f_logend/frame.tscn`、`data/frames/f_logend.tres`（这一步只有灰盒背景，没有入口；Task 5 补全）
- Modify: `data/frames/f_mill.tres`、`frames/f_mill/frame.tscn`、`frames/f_mill/mill_machinery.gd`、`data/world_graph.tres`、`core/game_flags.gd`
- Test: `tests/integration/test_sawmill_route.gd`

**画面与数据：**
- `f_mill.tres` 加第三个入口 `mill_to_bench`：rect **(1360, 800, 480, 300)**，target `f_bench`，`visible_when = [sawmill.gears.solved]`。`f_mill/frame.tscn` 里 `Portals` 加对应 `ZoomPortal`，`Art/Front.rects` 加这个矩形。
- `MillMachinery`：`WHEEL_CENTER` 改为 **(1600, 620)**，`SAW_BASE` 改为 **(1400, 610)**；`Interactables/MachineryMark.rect` 改为 **(1340, 490, 400, 260)**。
- `Art/River` 多边形右端从 x 1400 改到 **1300**，不伸进锯台入口。
- `f_mill` 加 `Interactables/BenchDoorMark`（`NewMark`）：rect **(1320, 760, 560, 380)**（锯台入口外框的外沿），`appears_when = [sawmill.gears.solved]`，`seen_flag = sawmill.bench_door.seen`。
- `f_bench.tres`：outer `f_mill`；入口 `bench_to_logend`：rect **(560, 350, 800, 500)**，target `f_logend`，`visible_when = [sawmill.bench.solved]`，`bare_when_hidden = true`。
- `f_logend.tres`：outer `f_bench`，暂时没有入口。`frames/f_logend/frame.tscn` 只有 `GrayboxArt`（label `F_LOGEND`）和空的 `Front`、`Interactables`、`Portals`。
- `world_graph.tres` 加这两个画面。
- `GameFlags` 加 `SAWMILL_BENCH_SOLVED := &"sawmill.bench.solved"`、`SAWMILL_BENCH_FLIPPED := &"sawmill.bench.flipped"`。
- `f_bench/frame.tscn`：`GrayboxArt`（label `F_BENCH`，木色底）；`Art/Front` 的 `rects` 为空（锯台入口不画外框）；`Interactables/Bench`（`BenchPuzzle`）下五个 `Draggable`：`Board0`–`Board4`，`group = &"bench.boards"`，`snap_points` 直接写进场景（`Draggable._ready` 比父节点先跑，不能等 `BenchPuzzle` 来设）：(180, 600), (320, 600), (460, 600), (1480, 600), (1620, 600), (768, 600), (864, 600), (960, 600), (1056, 600), (1152, 600)，`turn_steps = 2`，`state_flag = sawmill.bench.b<k>`，`turn_flag = sawmill.bench.t<k>`，`grab_size`：第 0、4 块 (96, 384)，第 1、3 块 (96, 470)，第 2 块 (96, 480)；初始吸附点 / 档位：Board0 2 / 1、Board1 4 / 0、Board2 0 / 1、Board3 3 / 1、Board4 1 / 0。每块下面一个 `BoardFace` 子节点画木板。

**Interfaces:**
- Consumes: Task 1 的转动和 `grab_size`、Task 2 的 `bare_when_hidden`、Task 3 的 `BenchRules`。
- Produces:
  - `BoardFace`（`class_name BoardFace extends Node2D`）：`@export var board: int`。`_draw` 画 `BenchRules.board_outline(board)`（木色填充 + 墨线），再用 `arcs_in_strip` 画每一圈年轮在这块里的弧（圈心和半径换算到以 `slot_point(board)` 为原点的坐标，竖条为这块的左右边）。只画一次，转动靠父节点的 `rotation`。
  - `BenchPuzzle`（`class_name BenchPuzzle extends Node2D`）：
    - `@export var boards: Array[NodePath]`（第 0–4 块按顺序）
    - `func slots() -> PackedInt32Array`、`func turns() -> PackedInt32Array`
    - `_draw`：浅色的原木轮廓圆（`LOG_CENTER`、`LOG_RADIUS`），画在木板下面。
    - 任一块 `snapped` 或 `turned` 后判定：`solved_turn` 不为 -1 时先设 `SAWMILL_BENCH_FLIPPED`（结果为 1 时为真），再设 `SAWMILL_BENCH_SOLVED`，然后锁住五块。
    - `_ready`：标记已解开且 `solved_turn` 不为 -1 时直接锁住。

- [ ] **Step 1: 写集成测试**（`test_sawmill_route.gd`；`_bench()` = 设 `GameFlags.SAWMILL_GEARS_SOLVED`，走 `a_to_b`、`town_to_mill`、`mill_to_bench`，取 `Interactables/Bench`；`_place(board, slot, turn)` = 木板不在那个槽时用 `begin_drag(木板位置)` / `drag_to(BenchRules.slot_point(slot))` / `release(同一点)` 拖进去（已经在槽里就不拖，否则会被当成单击而翻转），档位不对时再 `turn()`；按第 0–4 块的顺序放，五个目标槽各不相同，不会互换）
  - `test_world_graph_is_valid`：`(load(GRAPH_PATH) as WorldGraph).validate()` 为空。
  - `test_board_snap_points_match_rules`：五块木板的 `snap_points` 都等于 `BenchRules.snap_points()`。
  - `test_bench_portal_hidden_until_gears_solved`：没设齿轮标记时 `zoom_in(&"mill_to_bench", true)` 返回假；设了以后返回真。
  - `test_logend_portal_is_bare_before_solved`：在 `f_bench` 时，`bench_to_logend` 入口的 `content_kind() == &"empty"`；缩回 `f_mill`，从 `mill_to_bench` 入口的子节点里找到实时的锯台 `Frame`（同 `test_mill_machinery_runs_when_mill_is_live_inner` 的找法），它的 `bench_to_logend` 入口同样是 `&"empty"`。
  - `test_solving_bench_upright`：五块按正解放好；`SAWMILL_BENCH_SOLVED` 为真、`FLIPPED` 为假、五块 `locked`、`zoom_in(&"bench_to_logend", true)` 成功。
  - `test_solving_bench_flipped`：五块按整根转 180° 放好；`SOLVED`、`FLIPPED` 都为真。
  - `test_wrong_board_order_does_not_solve`：第 1、3 块互换并都翻过来、其余正解；不解开、木板没锁。
  - `test_click_turns_board_via_input`：用 `_push_left` 同样的办法（坐标取木板中心）推一次按下、一次松开；那块的档位变了、位置没变。
  - `test_rebuilt_bench_restores_and_stays_locked`：按整根转 180° 解开后，一路 `zoom_out(true)` 回 `f_a` 再走回 `f_bench`；五块的序号和档位和解开时一样、都 `locked`；对其中一块 `turn()`，档位不变。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现，改场景和数据，跑 `--import`**
- [ ] **Step 4: 跑这个文件和完整测试，全过**
- [ ] **Step 5: 真窗口截图**：用 `tools/capture_art.gd`（要真窗口）
  - `... -- f_bench --set=sawmill.gears.solved=true` → 改名 `docs/art/captures/bench_graybox_start.png`
  - 解开：`... -- f_bench --set=sawmill.gears.solved=true --set=sawmill.bench.b0=5 --set=sawmill.bench.b1=6 --set=sawmill.bench.b2=7 --set=sawmill.bench.b3=8 --set=sawmill.bench.b4=9 --set=sawmill.bench.solved=true` → 改名 `bench_graybox_solved.png`
  - 外景：`... -- f_mill --set=sawmill.sluice.solved=true --set=sawmill.view.boat=28 --set=sawmill.view.solved=true --set=sawmill.gears.solved=true` → 改名 `mill_graybox_bench_door.png`
  - 删掉 `*_mid.png`。用 Read 看：初始时木板散在两边、有的翻着，原木轮廓看得见、没有灰色块挡着；解开时年轮在接缝处连成一圈圈；外景里锯台入口在右下，水车和锯子没被入口外框盖住。
- [ ] **Step 6: 提交** `feat(sawmill): log-board bench puzzle behind the gearbox`

### Task 5: 原木截面与小闭环

**Files:**
- Create: `frames/f_logend/log_end_art.gd`
- Modify: `frames/f_logend/frame.tscn`、`data/frames/f_logend.tres`
- Modify: `docs/HANDOFF.md`
- Test: `tests/integration/test_sawmill_route.gd`

**画面与数据：**
- `f_logend.tres` 加入口 `logend_to_mill`：rect **(720, 450, 480, 300)**，target `f_mill`，一直可见。正着拼时髓心在 (1032, 552)，转 180° 时在 (888, 648)，都在这个矩形里。
- `frame.tscn`：`Art/LogEnd`（`LogEndArt`）画在 `GrayboxArt` 上面；`Art/Front.rects = [(720, 450, 480, 300)]`；`Portals` 加对应 `ZoomPortal`。

**Interfaces:**
- Consumes: Task 3 的 `BenchRules`、Task 4 的 `SAWMILL_BENCH_FLIPPED`。
- Produces（`class_name LogEndArt extends Node2D`，放在 `Art` 下）：
  - `const SCALE := 2.4`、`const CENTER := Vector2(960, 600)`
  - `func is_flipped() -> bool` —— 读 `sawmill.bench.flipped`
  - `func pith() -> Vector2` —— 画面里髓心的位置：`CENTER + BenchRules.PITH_OFFSET * SCALE`，`is_flipped()` 时为 `CENTER - BenchRules.PITH_OFFSET * SCALE`
  - `_draw`：木色圆盘（半径 576）、树皮（半径 576 的粗墨线）、每一圈年轮（圈心 `CENTER ± ring_center(k) * SCALE`，半径 `ring_radius(k) * SCALE`，正负号同 `pith()`）。收到 `flag_changed` 时重画。

- [ ] **Step 1: 写测试**
  - `test_pith_follows_flip`：实例化 `f_logend/frame.tscn`；不设标记时 `pith() == Vector2(1032, 552)`；设 `SAWMILL_BENCH_FLIPPED` 后为 `(888, 648)`；两者都在 `logend_to_mill` 的矩形里。
  - `test_small_loop_returns_to_mill`：`watch_signals(_nav)`；正解解开锯台后走 `bench_to_logend`、`logend_to_mill`；当前画面 `f_mill`、`nav_depth() == 2`、`outer_id() == &"f_town"`；没发 `loop_closed`、`ENDING_REACHED` 为假；再 `zoom_out(true)` 到 `f_town`。
  - `test_loop_then_back_into_bench`：小闭环回到 `f_mill` 后再走 `mill_to_bench`、`bench_to_logend`，都成功，导航栈不超过 4 层。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现，跑 `--import`**
- [ ] **Step 4: 跑这个文件和完整测试，全过**
- [ ] **Step 5: 真窗口截图**：`... -- f_logend` → `logend_graybox.png`；`... -- f_logend --set=sawmill.bench.flipped=true` → `logend_graybox_flipped.png`。删掉 `*_mid.png`。用 Read 看：年轮围着中间的入口，转 180° 那张的髓心偏到另一边；入口里是外景。
- [ ] **Step 6: 更新 `docs/HANDOFF.md`**：第 4 节加“锯木坊 3a（灰盒）”一段（`Draggable` 转动和矩形抓取、`bare_when_hidden`、`BenchRules`、`f_bench`、`f_logend`、小闭环）；第 6 节把锯木坊 3 改成只剩 3b（节疤、`Rotatable`、交叉定年，年轮序列已在 `BenchRules.RING_WIDTHS`）；更新测试基线数。
- [ ] **Step 7: 提交** `feat(sawmill): log end-grain frame and the small loop back to the mill`
