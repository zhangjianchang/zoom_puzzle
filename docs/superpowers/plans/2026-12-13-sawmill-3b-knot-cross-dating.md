# 锯木坊 3b：节疤里的拨盘与交叉定年（灰盒）Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 把锯木坊的深处难题接进游戏：外景河边多一块刻着历年水位线的石头；原木截面上多一个节疤入口，放大进去是一个拨盘机关。玩家把石头上水位的高低和年轮的宽窄对上，找出带记号那一年是从树皮往里数第几圈，把拨盘转这么多格、按一下中心，节疤打开，外景屋檐下多出一串木勺。

**Architecture:** 新增通用组件 `Rotatable`：棘轮式拨盘，单击转一格，档位记在状态标记里。交叉定年的数值写成纯静态函数（`KnotRules`），直接从 3a 的年轮序列 `BenchRules.RING_WIDTHS` 截一段当水位石。`LogEndArt` 改成可以指定“画原木的哪一块、放大多少”，原木截面和节疤画面用同一份年轮数据，放大进节疤时年轮是接上的。节疤画面里一个脚本（`KnotLock`）管“按中心试一次”的判定。

**Tech Stack:** Godot 4.7.2（gl_compatibility），GDScript 全静态类型，GUT。

**Spec:** [锯木坊区域设计](../specs/2026-12-10-sawmill-region-design.md)（第 6、8.5、10、11、12 节）。上一份计划：[锯木坊 3a](2026-12-13-sawmill-3a-bench-and-log-loop.md)（锯台、原木截面、小闭环都已完成）。

**这份计划相对规格的取舍**（作者审计划时请确认）：
- **按一下拨盘中心才算试一次，不对就弹回起点**：规格写“拨盘停在第 N 格”就开、“转错只是没反应”。拨盘只有 16 格，停到就开的话，一格一格点过去最多 15 下必中，年轮和水位石都不用看，违反规格第 2 节的反目标“乱试很难碰对”。改成：转好以后按一下拨盘中心（节疤芯）试开；对了节疤打开，不对拨盘“咔”地弹回起点。乱试要从 1 格试到 9 格，共点 45 下、按 9 次，比去数年轮费劲。弹回起点也是“重来”，不算失败状态，也不会卡死。
- **拨盘是棘轮**：单击拨盘的边一下，顺时针转一格；不能拖，也不能倒转（右键在全局是缩小）。转过头了按中心让它弹回起点。技术方案第 7.2 节给 `Rotatable` 列的参数是 `step_degrees`、`target_angles`；这里用 `steps`（格数）代替，“哪一格算对”由谜题脚本判定，不放在组件里。
- **节疤不随整根原木转 180°**：原木截面上的入口矩形是固定的。节疤一直在截面下方靠近树皮的位置；年轮照常跟着 `sawmill.bench.flipped` 转。锯台的木板上不画节疤，所以玩家看不出节疤“应该”换了位置。
- **交叉定年的数值**（规格第 14 节留给实现者，已用脚本验证，见全局约束）：石头上刻 9 年；石头比砍树早 2 年停刻；锯子记号刻在左数第 3 道；答案是从树皮往里数第 **9** 圈。如果把石头最右一道当成树皮下那一圈直接数，得到 7，是错的。
- **解开节疤也亮“往外走”的屏幕边缘提示**：奖励（木勺）在外景，离节疤三层远。
- **灰盒里的位置**：外景下半部分被小船、水渠、锯台入口占满，水位石先放在外景上方正中的空处，木勺挂在水闸入口下方的左边。锯木坊 5（正式美术）时再按规格放回河岸和屋檐下。

## Global Constraints

- Godot 路径：本机 `/Users/zhangjianchang/PROJECT/_tools/Godot.app/Contents/MacOS/Godot`（下文记作 `$GODOT`）。测试命令：`GODOT=$GODOT bash tools/ci/run_tests.sh`；当前基线 **263** 个测试全过。单个文件：`"$GODOT" --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/<path>.gd -gexit`。
- 新增 `class_name` 后先跑 `"$GODOT" --headless --path . --import`；新脚本的 `.uid` 文件一起提交。
- GDScript 全部静态类型；GUT 测试函数写 `-> void`；`before_each` 第一行 `GameState.reset()`。
- 画布 1920×1200，16:9 安全区 y 60–1140；入口矩形 16:10、宽至少 480、缩放倍数不超过 4；每个画面最多 3 个入口；入口外框（`GrayboxFrameRing`，宽 40）不能画出画布。
- 灰盒里不用线索红。
- 状态标记（本计划新增）：`sawmill.knot.dial`（int，拨盘档位 0–15）、`sawmill.knot.solved`（bool）、`sawmill.spoons.seen`（bool）。已有：`sawmill.bench.solved`、`sawmill.bench.flipped`。
- 交叉定年数值（已用脚本验证）：年轮序列 `BenchRules.RING_WIDTHS`（k = 0 是髓心，k = 23 紧贴树皮；2 = 宽年，1 = 窄年）。水位石 = 第 k = 13…21 圈，从左（最早）到右（最晚）是 **[2, 1, 1, 2, 2, 1, 2, 1, 2]**（2 = 高水位 = 宽年轮）。这一串在年轮里只在 k = 13 处出现；倒过来读、高低反过来读、两样都反过来读，在年轮里都找不到；其他任何一段 9 圈都至少有 2 年对不上。最右一道是 k = 21，也就是从树皮往里数第 3 圈（石头比砍树早 2 年停刻）。锯子记号在左数第 3 道（k = 15），从树皮往里数是第 **9** 圈（紧贴树皮那一圈算第 1 圈）。拨盘 **16** 格，第 0 格在正上方。
- 节疤入口：`f_logend` 里的 `logend_to_knot`，rect **(720, 840, 480, 300)**，一直可见。它的外框（y 800–1180）和年轮中心入口的外框（y 410–790）不重叠。`f_knot` 是这个矩形放大 4 倍：节疤画面里的年轮 = 锯台坐标从 **(860, 700)** 起、放大 **9.6** 倍（9.6 = 2.4 × 4；(860, 700) = (560, 350) + (720, 840) / 2.4）。
- 不提交、不暂存 `project.godot`；按路径逐个 `git add`，不要 `git add -A`。
- 提交信息结尾：`Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`。
- 分支 `game/sketchbook-framework`，就地工作；不推送。

## Review Focus

1. 点拨盘中心和点拨盘边缘是两件事：点中心只“试一次”，不会顺带转一格；点边缘只转一格，不会顺带试开。
2. 解开以后：拨盘停在第 9 格不能再转，再按中心也不会弹回；画面被释放重建后还是这样。
3. 整根转 180° 拼好的原木：节疤入口照样能进，节疤画面里的年轮跟着转，并且和原木截面上的年轮接得上；从树皮数到第 9 圈、以及水位石对应的那 9 圈，在原木截面上都看得见，不被两个入口和它们的外框挡住。
4. 数到一半离开（缩出去再回来）：拨盘还停在离开时那一格。原木截面里作为实时内层显示的节疤不能被点动。
5. 解开节疤不触发结局、不发 `loop_closed`；之后一路缩小是 `f_logend` → `f_bench` → `f_mill`，外景里木勺出现、带着“新变化”描边。

---

### Task 1: `Rotatable` 棘轮拨盘组件

**Files:**
- Create: `components/rotatable.gd`
- Test: `tests/unit/test_rotatable.gd`

**Interfaces:**
- Produces（`class_name Rotatable extends Node2D`）：
  - `signal turned(step: int)`
  - `@export var steps: int = 16` —— 每格 `TAU / steps`，顺时针
  - `@export var state_flag: StringName` —— int 标记，记当前档位
  - `@export var initial_step: int = 0` —— 标记不存在或越界时的档位
  - `@export var grab_radius: float = 180.0`、`@export var dead_radius: float = 0.0` —— 按在离 `position` 的距离大于 `dead_radius`、不超过 `grab_radius` 的环里才算点到拨盘（中心留给别的东西，例如节疤芯）
  - `var locked: bool = false`
  - `func step_index() -> int`
  - `func turn() -> void` —— 没锁且 `steps > 1` 时转到下一格（循环），设 `rotation = TAU * 档位 / steps`，写 `state_flag`（为空时不写），发 `turned`
  - `func set_step(step: int) -> void` —— `0 <= step < steps` 时直接设到这一格，写标记、设 `rotation`、发 `turned`；越界什么都不做。锁住时也生效（由使用它的谜题决定什么时候调用）
  - `func hits(parent_pos: Vector2) -> bool`
- 行为：`_ready` 从 `state_flag` 读档位并设 `rotation`。`_unhandled_input` 只处理左键按下：没锁且 `hits` 时 `turn()` 并 `set_input_as_handled()`；松开、其他按键、锁住时都不处理，也不吞掉事件。

- [ ] **Step 1: 写测试**（父节点是原点处的 `Node2D`；拨盘在 (500, 300)，`steps = 4`、`state_flag = &"t.dial"`、`grab_radius = 100`、`dead_radius = 30`；按键事件用 `test_draggable.gd` 里 `_press` 的办法推，是否被吞掉用同一个文件里的 `Spy` 检查）
  - `test_turn_advances_wraps_and_persists`：转 3 次后 `step_index() == 3`、标记为 3、`rotation` 约等于 `3 * TAU / 4`；再转一次回到 0、标记为 0。
  - `test_restored_from_flag`：先设 `t.dial = 2`，加进树后档位 2、`rotation` 约等于 `PI`。
  - `test_bad_flag_uses_initial`：`initial_step = 1`，标记设 9；档位为 1。
  - `test_set_step`：`set_step(3)` 后档位 3、标记 3、发出 `turned(3)`；`set_step(4)` 什么都不变。
  - `test_locked_does_not_turn`：`locked = true`；`turn()` 后档位仍为 0，没发 `turned`；`set_step(2)` 仍然生效。
  - `test_press_on_ring_turns_and_is_consumed`：在 (500, 240) 按下；档位变 1，`Spy` 没收到这次按下。
  - `test_press_in_centre_or_outside_is_ignored`：分别在 (500, 300) 和 (500, 150) 按下；档位仍为 0，两次都传到了 `Spy`。
  - `test_release_does_not_turn`：在 (500, 240) 推一次松开事件；档位仍为 0。
- [ ] **Step 2: 跑这个文件，确认失败**
- [ ] **Step 3: 实现，跑 `--import`**
- [ ] **Step 4: 跑这个文件和完整测试，全过**
- [ ] **Step 5: 提交** `feat(components): Rotatable ratchet dial that turns one step per click`

### Task 2: 交叉定年规则（纯函数）

**Files:**
- Create: `frames/f_knot/knot_rules.gd`
- Test: `tests/unit/test_knot_rules.gd`

**Interfaces:**
- Consumes: `BenchRules.RING_WIDTHS`、`BenchRules.ring_count()`。
- Produces（`class_name KnotRules extends RefCounted`，全部 `static`）：
  - 常量：`STONE_FIRST := 13`（水位石最左一道对应的年轮 k）、`STONE_LENGTH := 9`、`MARKED := 2`（带锯子记号的是石头上左数第几道，0 起）、`DIAL_STEPS := 16`
  - `func stone_marks() -> PackedInt32Array` —— `RING_WIDTHS` 从 `STONE_FIRST` 起的 `STONE_LENGTH` 个数（左 = 最早，2 = 高水位）
  - `func ring_from_bark(k: int) -> int` —— `ring_count() - k`（紧贴树皮的 k = 23 是第 1 圈）
  - `func answer() -> int` —— `ring_from_bark(STONE_FIRST + MARKED)`
  - `func runs_matching(seq: PackedInt32Array) -> PackedInt32Array` —— `RING_WIDTHS` 里和 `seq` 逐个相等的每一段的起点 k

- [ ] **Step 1: 写测试**
  - `test_stone_is_one_ring_run`：`stone_marks() == [2, 1, 1, 2, 2, 1, 2, 1, 2]`；`runs_matching(stone_marks()) == [13]`。
  - `test_no_match_read_backwards_or_inverted`：把石头倒过来、把 1 和 2 对调、两样都做，三种 `runs_matching` 都为空。
  - `test_other_runs_differ_in_two_years`：其他每一段 9 圈（起点 k ≠ 13）和石头至少有 2 处不同。
  - `test_answer_and_shortcut`：`answer() == 9`；`ring_from_bark(STONE_FIRST + STONE_LENGTH - 1) == 3`（石头比砍树早 2 年停刻）；把石头最右一道当成第 1 圈数出来的 `STONE_LENGTH - MARKED` 等于 7，不等于 `answer()`；`0 < answer() < DIAL_STEPS`。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现，跑 `--import`**
- [ ] **Step 4: 跑这个文件和完整测试，全过**
- [ ] **Step 5: 提交** `feat(sawmill): cross-dating rules for the water-level stone and the knot dial`

### Task 3: 节疤画面与拨盘机关

**Files:**
- Create: `frames/f_knot/knot_lock.gd`、`frames/f_knot/dial_face.gd`、`frames/f_knot/frame.tscn`、`data/frames/f_knot.tres`
- Modify: `frames/f_logend/log_end_art.gd`、`frames/f_logend/frame.tscn`、`data/frames/f_logend.tres`、`data/world_graph.tres`、`core/game_flags.gd`
- Test: `tests/integration/test_sawmill_route.gd`、`tests/unit/test_knot_rules.gd`、`tests/unit/test_world_graph.gd`（画面数 9 → 10）

**画面与数据：**
- `f_logend.tres` 加入口 `logend_to_knot`：rect **(720, 840, 480, 300)**，target `f_knot`，一直可见。`f_logend/frame.tscn` 的 `Art/Front.rects` 加这个矩形，`Portals` 加对应 `ZoomPortal`。
- `f_knot.tres`：outer `f_logend`，没有入口，`name_key = "frame.f_knot"`。`world_graph.tres` 加这个画面。
- `GameFlags` 加 `SAWMILL_KNOT_SOLVED := &"sawmill.knot.solved"`。
- `f_knot/frame.tscn`：
  - `Art/Back`：`GrayboxArt`，底色和 `f_logend` 相同（`Color(0.85098, 0.756863, 0.6, 1)`），label `F_KNOT`。
  - `Art/Rings`：`LogEndArt`，`view_origin = (860, 700)`、`view_scale = 9.6`。
  - `Art/Front`：`GrayboxFrameRing`，`rects` 为空。
  - `Interactables/Lock`（`KnotLock`）在 **(960, 600)**，`dial = "Dial"`；下面 `Dial`（`Rotatable`，`steps = 16`、`state_flag = &"sawmill.knot.dial"`、`grab_radius = 180`、`dead_radius = 60`），`Dial` 下面 `Face`（`DialFace`）。
  - `Portals` 为空。

**Interfaces:**
- Consumes: Task 1 的 `Rotatable`、Task 2 的 `KnotRules`、3a 的 `BenchRules` 和 `LogEndArt`。
- Produces:
  - `LogEndArt` 改动：去掉 `SCALE`、`CENTER`、`RADIUS` 常量，换成 `@export var view_origin: Vector2 = Vector2(560, 350)`（这个锯台坐标点画在本节点的原点）和 `@export var view_scale: float = 2.4`。新增 `func to_view(bench_point: Vector2) -> Vector2`（= `(bench_point - view_origin) * view_scale`）、`func ring_center_view(k: int) -> Vector2`（第 k 圈的圈心，正负号跟 `flipped` 走，规则同现在的 `_draw`）、`func ring_radius_view(k: int) -> float`。`pith()` 和 `_draw` 改用这几个函数。默认值下 `f_logend` 画出来和现在一模一样，`pith()` 仍是 (1032, 552) / (888, 648)。
  - `KnotLock`（`class_name KnotLock extends Node2D`）：
    - `const HUB_RADIUS := 60.0`
    - `@export var dial: NodePath`
    - `func is_solved() -> bool`
    - `func press() -> void` —— 已解开时什么都不做；拨盘在 `KnotRules.answer()` 格时设 `SAWMILL_KNOT_SOLVED`、锁住拨盘；否则 `set_step(0)`（弹回起点）
    - `_ready`：已解开时锁住拨盘。`_unhandled_input`：左键按在离 `position` 不超过 `HUB_RADIUS` 处时 `press()` 并吞掉事件。
    - `_draw`：深色的节疤椭圆（半径 (320, 240)，里面几圈更深的环），拨盘正上方、拨盘外面一个固定的指针，指向拨盘。
  - `DialFace`（`class_name DialFace extends Node2D`）：`_draw` 画浅木色圆盘（半径 170）、16 道刻痕（第 i 道在 −90° + 360° × i / 16，第 0 道更长更粗，是起点）、中心的节疤芯（半径 `HUB_RADIUS`）；`sawmill.knot.solved` 为真时节疤芯画成打开的深洞。收到这个标记变化时重画。刻痕随父节点 `Dial` 的 `rotation` 一起转。

- [ ] **Step 1: 写测试**
  - 路线测试（`test_sawmill_route.gd`；`_knot(flipped := false) -> KnotLock` = `_solve_bench(_bench(), flipped)` 后走 `bench_to_logend`、`logend_to_knot`，取 `Interactables/Lock`；`_dial(lock)` 取 `Lock/Dial`；`_click(node, offset)` = 在 `node.get_global_transform_with_canvas() * offset` 推一次左键按下和一次松开，同 `_push_left`）：
    - `test_knot_portal_always_open`：`_knot()` 后当前画面是 `f_knot`。
    - `test_shortcut_count_springs_back`：拨盘 `turn()` 7 次，`press()`；没解开，档位和 `sawmill.knot.dial` 都是 0，拨盘没锁。
    - `test_counting_from_bark_solves`：`turn()` 9 次，`press()`；`SAWMILL_KNOT_SOLVED` 为真，拨盘锁住；再 `turn()` 和 `press()`，档位仍是 9。
    - `test_dial_and_hub_via_input`：`_click(dial, Vector2(0, -120))` 后档位 1；`_click(lock, Vector2.ZERO)` 后档位 0（试错了，弹回），没解开。
    - `test_dial_count_survives_leaving`：转 4 次；`zoom_out(true)` 5 次回到 `f_a`，再走 `a_to_b`、`town_to_mill`、`mill_to_bench`、`bench_to_logend`、`logend_to_knot`；档位是 4。
    - `test_rebuilt_knot_stays_solved`：解开后同样回到 `f_a` 再走回来；档位 9、拨盘锁住、`press()` 不改变档位。
    - `test_live_knot_in_logend_is_not_interactive`：在 `f_logend` 时，从 `logend_to_knot` 入口的子节点里找到实时的 `f_knot`（同 `test_sluice_shown_live_inside_mill_is_not_interactive` 的找法）；它的 `Lock` 和 `Dial` 都 `can_process()` 为假。
    - `test_flipped_log_still_opens_the_knot`：`_knot(true)` 后当前画面是 `f_knot`，转 9 次、`press()` 能解开。
    - `test_knot_rings_continue_the_log_end`：直接实例化 `f_logend/frame.tscn` 和 `f_knot/frame.tscn`，取 `Art/LogEnd` 和 `Art/Rings`；不翻转和设了 `SAWMILL_BENCH_FLIPPED` 两种情况下，对 k = 10、20：节疤的 `ring_center_view(k)` 约等于 `(截面的 ring_center_view(k) - Vector2(720, 840)) * 4`，`ring_radius_view(k)` 约等于截面的 4 倍（误差 0.01）。
  - `test_knot_rules.gd` 加 `test_stone_rings_countable_in_logend`：`LogEndArt.new()`（默认值就是原木截面）加进树；挡住视线的区域 = `f_logend.tres` 每个入口的 rect 各向外扩 40；不翻转、翻转各算一次。从 `pith()` 出发，每 1° 一条射线，对 j = `STONE_FIRST - 1` … 23 的每一圈求射线和圆（圈心 `ring_center_view(j)`、半径 `ring_radius_view(j)`）的交点（髓心在所有圈里面，取正的那个根），再加上相邻两个交点的中点；这些点都在画布里、y 在 60–1140 之间、不落在任何挡住的区域里，这条射线就算“数得清”。两种情况下数得清的射线都至少 90 条（脚本算出来分别是 180 和 159 条）。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现，改场景和数据，跑 `--import`**
- [ ] **Step 4: 跑这几个文件和完整测试，全过**
- [ ] **Step 5: 真窗口截图**：用 `tools/capture_art.gd`（要真窗口）
  - `... -- f_knot` → 改名 `docs/art/captures/knot_graybox_start.png`
  - `... -- f_knot --set=sawmill.knot.dial=9 --set=sawmill.knot.solved=true` → 改名 `knot_graybox_solved.png`
  - `... -- f_knot --set=sawmill.bench.flipped=true` → 改名 `knot_graybox_flipped.png`
  - `... -- f_logend` → 覆盖 `logend_graybox.png`；`... -- f_logend --set=sawmill.bench.flipped=true` → 覆盖 `logend_graybox_flipped.png`
  - 删掉 `*_mid.png`。用 Read 看：原木截面下方多了节疤入口，两个入口的外框不重叠，上半部分的年轮清楚；节疤画面里年轮横贯全图、中间是深色节疤、拨盘刻痕和上方的指针看得清；解开那张起点刻痕顺时针转到了正下方偏左（9 格 = 202.5°），节疤芯是打开的；翻转那张年轮的弯曲方向反过来了。
- [ ] **Step 6: 提交** `feat(sawmill): knot frame with the dial lock under the log end`

### Task 4: 水位石、木勺奖励、文档

**Files:**
- Create: `frames/f_mill/water_stone.gd`
- Modify: `frames/f_mill/frame.tscn`、`main.tscn`
- Modify: `docs/HANDOFF.md`、`docs/superpowers/specs/2026-12-10-sawmill-region-design.md`
- Test: `tests/integration/test_sawmill_route.gd`

**画面与数据：**
- `f_mill/frame.tscn` 的 `Art` 下加 `WaterStone`（`WaterStone`），位置 **(960, 280)**，放在 `ViewFar` 前面（不动的底层，不受船位影响）。
- `Art` 下加 `Spoons`（`FlagVisible`，`visible_when = [sawmill.knot.solved]`）：一根横杆 (60, 520)–(270, 520)，下面挂 4 只木勺，最低不超过 y 660。
- `Interactables` 加 `SpoonsMark`（`NewMark`）：rect **(40, 490, 250, 190)**，`appears_when = [sawmill.knot.solved]`，`seen_flag = sawmill.spoons.seen`。
- `main.tscn` 的 `SolveCue.out_cue_flags` 加 `sawmill.knot.solved`。

**Interfaces:**
- Consumes: Task 2 的 `KnotRules`、Task 3 的 `SAWMILL_KNOT_SOLVED`。
- Produces（`class_name WaterStone extends Node2D`，坐标相对本节点）：
  - 常量：`BODY := Rect2(-260, -130, 520, 260)`、`BAR_SPACING := 48.0`、`BASELINE := 100.0`、`HIGH := 150.0`、`LOW := 75.0`
  - `func bar_count() -> int` —— `KnotRules.STONE_LENGTH`
  - `func bar_top(i: int) -> Vector2` —— 第 i 道（0 = 最左、最早）刻痕的顶端：x = `(i - (bar_count() - 1) / 2.0) * BAR_SPACING`，y = `BASELINE - HIGH`（`stone_marks()[i] == 2`）或 `BASELINE - LOW`
  - `func bar_alpha(i: int) -> float` —— 从最左 0.3 线性增到最右 1.0（越早越模糊）
  - `func saw_bar() -> int` —— `KnotRules.MARKED`
  - `_draw`：灰色石块（`BODY`），每道刻痕是从底线到 `bar_top(i)` 的竖槽（线宽 10，透明度 `bar_alpha(i)`），最左两道旁边几团青苔，`saw_bar()` 那道上方一个小锯齿记号。

- [ ] **Step 1: 写测试**（`test_sawmill_route.gd`；`_mill()` = 走 `a_to_b`、`town_to_mill`）
  - `test_water_stone_reads_as_the_ring_run`：取外景的 `Art/WaterStone`；`bar_count() == 9`；每道 `bar_top(i).y` 是高是低和 `KnotRules.stone_marks()` 一致；`bar_alpha` 从左到右严格增大；`saw_bar() == 2`；石块加上位置后整个落在 x 640–1280、y 60–480 里（不碰入口外框和视点对齐的图层）。
  - `test_spoons_follow_knot_flag`：在 `f_mill` 时 `Art/Spoons` 不可见、`SpoonsMark.is_showing()` 为假；设 `SAWMILL_KNOT_SOLVED` 后两者都为真。
  - `test_solving_knot_cues_out_and_spoons_wait_in_mill`：`watch_signals(_nav)`；挂一个 `SolveCue`（同 `test_sluice_solve_cues_out_and_marks_channel`，`out_cue_flags` 含 `sawmill.knot.solved`）；`_knot()` 后转 9 次、`press()`；`is_cueing_out()` 为真；没发 `loop_closed`、`ENDING_REACHED` 为假；`zoom_out(true)` 三次，依次是 `f_logend`、`f_bench`、`f_mill`；`SpoonsMark.is_showing()` 为真。
  - 修改 `test_main_scene_wires_solve_cue`：期望的列表是 `[sawmill.sluice.solved, sawmill.gears.solved, sawmill.knot.solved]`。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现，改场景，跑 `--import`**
- [ ] **Step 4: 跑这个文件和完整测试，全过**
- [ ] **Step 5: 真窗口截图**：`... -- f_mill --set=sawmill.sluice.stone1=3 --set=sawmill.sluice.stone2=0 --set=sawmill.sluice.stone3=1 --set=sawmill.sluice.solved=true --set=sawmill.view.boat=28 --set=sawmill.view.solved=true --set=sawmill.gears.solved=true --set=sawmill.knot.solved=true` → 改名 `docs/art/captures/mill_graybox_knot.png`。删掉 `*_mid.png`。用 Read 看：上方正中的石头有 9 道刻痕，左边的淡、带青苔，左数第 3 道上方有锯齿记号；左边水闸入口下方挂着木勺，外面有暖黄描边；都不压在入口外框和视点符号上。
- [ ] **Step 6: 更新文档**
  - `docs/HANDOFF.md`：第 1 节截图说明加一句（截解开的节疤要同时设 `sawmill.knot.dial=9`）；第 4 节加“锯木坊 3b（灰盒）”一段（`Rotatable`、`KnotRules` 的数值、`LogEndArt.view_origin` / `view_scale`、`f_knot` 和 `KnotLock` 的“按中心试一次、错了弹回”、节疤不随 `flipped` 换位置、水位石和木勺在灰盒里的位置）；第 5 节下一步改成锯木坊 4；第 6 节删掉 3b 那一行；更新测试基线数。
  - 规格第 8.5 节末尾加一段“锯木坊 3b 实际做法（2026-12-13 补记）”，格式同第 8.4 节的 3a 补记：作者审 3b 计划时已同意的偏差（按中心试一次、错了弹回；棘轮单击；节疤不随整根转 180° 换位置；具体数值；灰盒里水位石和木勺的位置），原文保留不改。
- [ ] **Step 7: 提交** `feat(sawmill): water-level stone, spoon reward and 3b notes`
