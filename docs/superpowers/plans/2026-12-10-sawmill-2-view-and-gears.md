# 锯木坊 2：视点对齐与齿轮箱（灰盒）Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在灰盒里做完锯木坊的第二、三道谜：外景里拖动小船让三层景物和倒影合成一个符号（解开后齿轮箱的入口出现），齿轮箱里按符号给的倍数和转向装齿轮（解开后外景的水车和锯子转起来）。

**Architecture:** `Draggable` 加一个“只能水平拖”的开关；外景新增一个视点控制脚本，按船的位置平移三层景物和两层倒影，船停在对齐点且水渠有水时解开。齿轮箱的规则（咬合、卡死、转向、转速、解开判定）写成纯静态函数，单独测试；场景里五个齿轮是同组的 `Draggable`，一个脚本负责画齿轮、让它们转、判定解开。

**Tech Stack:** Godot 4.7.2（gl_compatibility），GDScript 全静态类型，GUT。

**Spec:** [锯木坊区域设计](../specs/2026-12-10-sawmill-region-design.md)（第 6.2、7、8.2、8.3 节）。上一份计划：[锯木坊 1](2026-12-10-sawmill-1-sluice-graybox.md)（`Draggable`、`FlagVisible`、`capture_art --set`、水闸都已完成）。

**这份计划相对规格的取舍**（作者审计划时请确认）：
- **齿轮一直在预览**：规格写“按住水车预览”。灰盒里改为只要齿轮链没卡死，咬上的齿轮就一直按各自的转速转，锯子曲柄接上了就看得到它往哪边、转多快。效果相同，少一种操作；因为齿轮箱要等视点对齐后才打开，不会因为预览方便就被逐个试出来。
- **视点对齐解开后船锁住**：规格说“之后再拖船也行”，又说“解开后在任何地方看都是对齐后的样子”。两者冲突时按后者：解开后船锁在对齐点，符号一直完整。
- **加了一个灰盒的解开反馈（Task 5）**：规格里靠上色晕开和提示系统引导玩家，灰盒里都还没有；试玩时解开水闸后不知道该往外走，所以先加一个闪光、一个“往外”提示和外景里新变化处的描边。
- **木盖弹开、水车吱吱响**：灰盒不做动画，齿轮箱入口出现前用框架默认的灰色遮盖块。

## Global Constraints

- 测试命令：`GODOT=/Users/zhangjianchang/项目/aistudio/_tools/Godot.app/Contents/MacOS/Godot bash tools/ci/run_tests.sh`；当前基线 186 个测试全过。单个文件：`"$GODOT" --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/<path>.gd -gexit`。
- 新增 `class_name` 后先跑 `"$GODOT" --headless --path . --import`；新脚本的 `.uid` 文件一起提交。
- GDScript 全部静态类型；GUT 测试函数写 `-> void`；`before_each` 第一行 `GameState.reset()`。
- 画布 1920×1200，16:9 安全区 y 60–1140；入口矩形 16:10、宽至少 480；每个画面最多 3 个入口。
- 灰盒里不用线索红（`#c8452f` 一带的颜色），卡死的齿轮用变暗表示。
- 状态标记（本计划新增）：`sawmill.view.solved`（bool）、`sawmill.view.boat`（int，船所在吸附点序号）、`sawmill.gears.solved`（bool）、`sawmill.gears.g8` / `g12` / `g16` / `g18` / `g36`（int，齿轮所在吸附点序号）。已有：`sawmill.sluice.solved`。
- 视点数值：船的吸附点 x = 300, 320, …, 1300（51 个，y = 1040），对齐点 x = **860**（序号 **28**），初始序号 0；三层偏移系数：近 **0.25**、中 **0.12**、远 **0.04**（层的 `position.x = (船 x − 860) × 系数`）；水面线 y = **760**。
- 齿轮箱数值（已用穷举脚本验证，见 Task 3）：齿轮半径 = **4 × 齿数**（像素），咬合容差 **3** 像素；水车齿轮 **24 齿**在 **(480, 560)**；锯子曲柄轴 **(700, 660)**；钉板孔 H1 **(640, 565)**、H2 **(699, 463)**、H3 **(629, 624)**、H4 **(598, 680)**；齿轮 **8、12、16、18、36** 各一个；目标：锯子转速是水车的 **2 倍**、**同向**。唯一解：H1 装 16，锯子装 12。
- 不提交、不暂存 `project.godot`；按路径逐个 `git add`。
- 提交信息结尾：`Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`。
- 分支 `game/sketchbook-framework`，就地工作。

## Review Focus

1. 船先停在对齐点、后来才解开水闸（水渠这时才有水）：回到外景时应立刻判定解开；水渠没水时，船停在对齐点也绝不算解开。
2. 齿轮放到一个会和别的齿轮压在一起的孔上：整条链卡死，什么都不转，不会判定解开；放到被占的孔上两个齿轮互换。
3. 画面被释放重建，或作为快照、作为外层入口里的实时内层显示时：船和齿轮回到标记记着的位置，三层景物在**第一次绘制前**就已经平移到位（不是等到下一帧 `_process`），已解开的船和齿轮保持锁住。
4. 拖船拖到一半转场开始：船回到上次的吸附点，三层景物也跟着回去，不停在半路。
6. 解开反馈：解开水闸时出现“往外”提示，缩回去就消失；视点对齐解开时只闪一下、不提示往外；`NewMark` 只在它所在画面是当前画面时计时，所以在外层入口里被看到不算“看过”。
5. 齿轮箱解开后，外景的水车和锯子在外景是当前画面时、以及外景作为全景入口里的实时内层时都在转（它们不能挂在 `Interactables` 下）。

---

### Task 1: `Draggable` 只能水平拖

**Files:**
- Modify: `components/draggable.gd`
- Test: `tests/unit/test_draggable.gd`

**Interfaces:**
- Produces: `@export var horizontal_only: bool = false`。为 `true` 时 `drag_to` 只改 `position.x`，`position.y` 保持拖动开始时的值。其余行为不变。

- [ ] **Step 1: 写测试 `test_horizontal_only_keeps_y`**：一块 `horizontal_only = true` 的 `Draggable`，吸附点 `[(100, 500), (300, 500)]`；`begin_drag((100, 500))`，`drag_to((290, 700))`，断言 `position == Vector2(290, 500)`；`end_drag()` 后序号为 1。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现**
- [ ] **Step 4: 跑这个文件和完整测试，全过**
- [ ] **Step 5: 提交** `feat(components): Draggable can be limited to horizontal drags`

### Task 2: 外景的视点对齐（视差 + 倒影）

**Files:**
- Create: `frames/f_mill/mill_viewpoint.gd`（视点控制）
- Create: `frames/f_mill/view_symbol_part.gd`（灰盒画符号的各个部分）
- Modify: `frames/f_mill/frame.tscn`
- Modify: `core/game_flags.gd`（加 `SAWMILL_VIEW_SOLVED := &"sawmill.view.solved"`）
- Test: `tests/unit/test_mill_viewpoint.gd`、`tests/integration/test_sawmill_route.gd`

**外景灰盒布局**（`f_mill` 坐标）：
- 水渠：原来斜着的 `Interactables/ChannelWater` 多边形改成水平的一块，矩形 (300, 760)–(1300, 900)，顶边就是水面线 y = 760；仍然是 `FlagVisible`，`visible_when = [sawmill.sluice.solved]`。注意它要挪到 `Art` 下面（见下面“节点位置”）。
- 河：一条一直在的浅色带 y 990–1110，x 200–1400。
- 小船：`Interactables/Boat`，`Draggable`，`horizontal_only = true`，吸附点见全局约束，`snap_radius = 20`，`grab_radius = 70`，`state_flag = sawmill.view.boat`，`initial_index = 0`；子节点一个船形 `Polygon2D`（约 140×50）。
- 符号（三层都在对齐时，也就是偏移为 0 时拼成完整的上半部分）：
  - 远层：大圆（水车）上半弧，圆心 (700, 760)，半径 120；另画几笔远山或树线作陪衬。
  - 中层：小圆（锯子曲柄轮）上半弧，圆心 (930, 760)，半径 60；另画一根屋梁作陪衬。
  - 近层：两组转向箭头，都画在水面线以上：大圆外上方 1 个顺时针箭头，小圆外上方 2 个顺时针箭头；另画几根篱笆桩作陪衬。
  - 倒影：远层、中层各一份**上下镜像**（以 y = 760 为轴）的副本，只补出两个圆的下半弧，不含近层（箭头不进倒影）。
- `ViewSymbolPart`（`class_name ViewSymbolPart extends Node2D`）：`enum Part { FAR, MID, NEAR }`，`@export var part: Part`，`@export var mirrored: bool = false`；`_draw` 按上面画；`mirrored` 时以 y = 760 为轴翻转（`draw_set_transform` 配 `scale.y = -1`，或者直接算镜像坐标）。解开后由视点控制设 `highlight = true`，线条加粗变亮（对齐反馈）。
- 节点位置：三层、倒影、水渠都是画面的一部分，放在 `Art` 下：`Art/ViewFar`、`Art/ViewMid`、`Art/ViewNear`（`ViewSymbolPart`），`Art/ChannelWater`（`FlagVisible`），`Art/Reflection`（`FlagVisible`，`visible_when = [sawmill.sluice.solved]`）下面放 `ReflectFar`、`ReflectMid`（`mirrored = true` 的 `ViewSymbolPart`）。都不能压到 `mill_to_sluice` 入口矩形 (80, 120, 480, 300) 和 Task 4 要加的 `mill_to_gears` 入口矩形 (1360, 140, 480, 300) 里。

**Interfaces:**
- Consumes: Task 1 的 `horizontal_only`；计划 1 的 `Draggable`、`FlagVisible`。
- Produces（`class_name MillViewpoint extends Node2D`，放在 `Interactables/Viewpoint`）：
  - `const ALIGNED_X := 860.0`、`const ALIGNED_INDEX := 28`
  - `@export var boat: NodePath`
  - `@export var layers: Array[NodePath]` 和 `@export var factors: PackedFloat32Array`（一一对应：ViewFar 0.04、ViewMid 0.12、ViewNear 0.25、ReflectFar 0.04、ReflectMid 0.12）
  - `static func layer_offset(boat_x: float, factor: float) -> float` —— `(boat_x - ALIGNED_X) * factor`
  - `func apply_offsets() -> void` —— 按船当前 `position.x` 设各层 `position.x`
  - `func is_solved_now() -> bool` —— 船序号 == `ALIGNED_INDEX` 且 `sawmill.sluice.solved`
- 行为：
  - `_ready()`：先 `apply_offsets()`（所以快照和第一次绘制就是对的）；连上船的 `snapped` 和 `GameState.flag_changed`；然后 `_evaluate()`。
  - `_process()`：每帧 `apply_offsets()`（拖动时景物跟着船走；只有 5 个节点，开销可以忽略）。
  - `_notification(NOTIFICATION_DISABLED)`：`apply_offsets.call_deferred()`。转场开始时画面变成不可交互，船的 `cancel_drag` 把船放回吸附点，但这时 `_process` 已经停了，延迟调用保证三层也回到船的位置（Review Focus 4）。
  - 船 `snapped` 后：`apply_offsets()`，`_evaluate()`。
  - `_evaluate()`：`is_solved_now()` 时设 `SAWMILL_VIEW_SOLVED`、锁船、各 `ViewSymbolPart.highlight = true`。已解开时（`_ready` 里读到标记）同样锁船、高亮。
  - `flag_changed` 收到 `sawmill.sluice.solved` 时 `_evaluate()`（Review Focus 1）。

- [ ] **Step 1: 写单元测试**（`tests/unit/test_mill_viewpoint.gd`，直接实例化 `res://frames/f_mill/frame.tscn` 加进树里，取 `Interactables/Viewpoint`、`Interactables/Boat`、`Art/ViewNear` 等）
  - `test_layer_offset_math`：`layer_offset(860, 0.25) == 0`；`layer_offset(300, 0.25) == -140`；`layer_offset(1300, 0.04) == 17.6`（`assert_almost_eq`）。
  - `test_layers_offset_before_first_frame`：先设 `sawmill.view.boat = 0`，实例化并 `add_child` 后**不等帧**，`Art/ViewNear.position.x == -140`、`Art/ViewFar.position.x == -22.4`。
  - `test_aligned_without_water_is_not_solved`：`sawmill.view.boat = 28`，不设水闸标记；实例化后 `SAWMILL_VIEW_SOLVED` 为假，船没锁。
  - `test_aligned_then_water_arrives_solves`：同上，再 `GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)`；断言解开、船锁住、`Art/ViewNear.highlight` 为真。
  - `test_drag_to_aligned_point_with_water_solves`：设水闸标记；船 `begin_drag(船当前位置)` → `drag_to(Vector2(858, 1040))` → `end_drag()`；断言序号 28、解开、各层偏移为 0。
  - `test_layers_follow_boat_while_dragging_and_return_on_cancel`：设水闸标记；拖到 (500, 1040) 后等一帧，`Art/ViewNear.position.x == -90`；`cancel_drag()` 后等一帧，回到 -140。
  - `test_layers_return_when_frame_disabled_mid_drag`：同上拖到 (500, 1040) 等一帧；把 `Interactables.process_mode` 设成 `PROCESS_MODE_DISABLED`；等一帧；船不在拖动、`Art/ViewNear.position.x == -140`。
  - `test_rebuilt_frame_keeps_alignment_and_lock`：设 `boat = 28`、水闸和视点标记；实例化；船锁住、各层偏移 0、`Art/Reflection.visible`。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现两个脚本，改 `f_mill/frame.tscn`、`game_flags.gd`，跑 `--import`**
- [ ] **Step 4: 跑这个文件、`test_sawmill_route.gd`（计划 1 里 `test_mill_channel_water_follows_sluice_flag` 用的节点路径如果变了，跟着改成 `Art/ChannelWater`）和完整测试，全过**
- [ ] **Step 5: 真窗口截图**（`capture_art` 要真窗口）
  - 没对齐：`"$GODOT" --path . -s tools/capture_art.gd -- f_mill --set=sawmill.sluice.solved=true --set=sawmill.view.boat=10` → 改名 `docs/art/captures/mill_view_off.png`
  - 对齐：`... -- f_mill --set=sawmill.sluice.solved=true --set=sawmill.view.boat=28 --set=sawmill.view.solved=true` → 改名 `mill_view_aligned.png`
  - 删掉工具顺带生成的 `*_mid.png`。用 Read 看：没对齐时三层错开、看不出符号；对齐时两个完整的圆（上半来自三层、下半来自倒影），大圆外 1 个箭头、小圆外 2 个箭头、同方向，倒影里没有箭头。
- [ ] **Step 6: 提交** `feat(sawmill): viewpoint alignment with parallax layers and reflection in the mill`

### Task 3: 齿轮传动规则（纯函数）

**Files:**
- Create: `frames/f_gears/gear_rules.gd`
- Test: `tests/unit/test_gear_rules.gd`

**Interfaces:**
- Produces（`class_name GearRules extends RefCounted`，全是静态）：
  - `const MODULE := 4.0`、`const MESH_TOL := 3.0`
  - `const WHEEL_TEETH := 24`、`const WHEEL_POS := Vector2(480, 560)`、`const SAW_POS := Vector2(700, 660)`
  - `const HOLES: PackedVector2Array = [Vector2(640, 565), Vector2(699, 463), Vector2(629, 624), Vector2(598, 680)]`
  - `const TRAY: PackedVector2Array = [Vector2(1300, 250), Vector2(1640, 250), Vector2(1300, 560), Vector2(1640, 560), Vector2(1300, 870)]`
  - `const GEAR_TEETH: PackedInt32Array = [8, 12, 16, 18, 36]`
  - `const TARGET_RATIO := 2.0`
  - 吸附点序号约定：0–4 是 `TRAY`，5–8 是 `HOLES`（H1–H4），9 是锯子轴。`const FIRST_HOLE := 5`、`const SAW_INDEX := 9`
  - `static func snap_points() -> PackedVector2Array` —— `TRAY` + `HOLES` + `[SAW_POS]`，共 10 个
  - `static func radius(teeth: int) -> float` —— `MODULE * teeth`
  - `static func evaluate(placed: Dictionary[int, int]) -> Dictionary` —— `placed` 是“吸附点序号 → 齿数”，只看序号 ≥ 5 的（托盘里的不参与）。把水车当成序号 −1 的固定齿轮。两两比较中心距 d 和半径和 r：`|d − r| ≤ MESH_TOL` 算咬合；`d < r − MESH_TOL` 算压在一起（卡死）。从水车出发沿咬合关系走，相邻的转向相反；出现转向矛盾（奇数环）也算卡死。返回：
    - `"jammed": bool`
    - `"spin": Dictionary[int, float]` —— 每个和水车连上的吸附点的转速倍数（带符号：水车为 +1，咬一次反号，大小 = 24 ÷ 该齿轮齿数）；卡死时为空
    - `"saw_ratio": float` —— 锯子轴连上时为 `abs(spin[9])`，否则 0
    - `"saw_same_direction": bool` —— 锯子轴连上且 `spin[9] > 0`
  - `static func is_solution(placed: Dictionary[int, int]) -> bool` —— 不卡死、`saw_ratio == 2`、同向

- [ ] **Step 1: 写测试**

```gdscript
func test_solution() -> void:
	assert_true(GearRules.is_solution({5: 16, 9: 12}))

func test_direction_decoy_has_right_ratio_wrong_direction() -> void:
	var r := GearRules.evaluate({6: 36, 7: 8, 9: 12})
	assert_false(r["jammed"])
	assert_almost_eq(r["saw_ratio"], 2.0, 1e-6)
	assert_false(r["saw_same_direction"])

func test_ratio_decoy_has_right_direction_wrong_ratio() -> void:
	var r := GearRules.evaluate({8: 18, 9: 8})
	assert_false(r["jammed"])
	assert_almost_eq(r["saw_ratio"], 3.0, 1e-6)
	assert_true(r["saw_same_direction"])

func test_overlapping_gears_jam() -> void:
	var r := GearRules.evaluate({5: 16, 7: 18, 9: 12})  # H1 与 H3 相距约 60，16 齿和 18 齿压在一起
	assert_true(r["jammed"])
	assert_false(GearRules.is_solution({5: 16, 7: 18, 9: 12}))

func test_tray_gears_do_not_count() -> void:
	assert_true(GearRules.is_solution({0: 36, 1: 18, 5: 16, 9: 12}))

func test_saw_alone_is_not_connected() -> void:
	var r := GearRules.evaluate({9: 12})
	assert_eq(r["saw_ratio"], 0.0)

func test_every_solution_is_h1_16_and_saw_12() -> void:
	# 穷举：五个齿轮各自放在托盘（不参与）或 5–9 号点之一，点不能重复
	var count := 0
	for assignment: Dictionary[int, int] in _all_placements():
		if GearRules.is_solution(assignment):
			count += 1
			assert_eq(assignment.get(5, 0), 16)
			assert_eq(assignment.get(9, 0), 12)
	assert_gt(count, 0)
```

（`_all_placements()` 是测试里的辅助函数：枚举每个齿轮放在“不放”或 5–9 号点之一、点不重复的所有组合，返回 `Array[Dictionary]`。）

- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现 `gear_rules.gd`，跑 `--import`**
- [ ] **Step 4: 跑这个文件和完整测试，全过**
- [ ] **Step 5: 提交** `feat(sawmill): gear train rules with a unique solution and two decoys`

### Task 4: 齿轮箱画面、入口条件、外景里的水车和锯子

**Files:**
- Create: `frames/f_gears/frame.tscn`、`data/frames/f_gears.tres`
- Create: `frames/f_gears/gear_train.gd`
- Create: `frames/f_mill/mill_machinery.gd`
- Modify: `data/frames/f_mill.tres`（加入口 `mill_to_gears` `Rect2(1360, 140, 480, 300)` → `f_gears`，`visible_when = [&"sawmill.view.solved"]`）、`frames/f_mill/frame.tscn`（`Portals/mill_to_gears` 的 `ZoomPortal`；`Art/Front` 的 `rects` 加这个矩形；`Art/Machinery`）、`data/world_graph.tres`（加 `f_gears`）
- Modify: `core/game_flags.gd`（加 `SAWMILL_GEARS_SOLVED := &"sawmill.gears.solved"`）
- Test: `tests/unit/test_world_graph.gd`、`tests/integration/test_sawmill_route.gd`

**`f_gears` 场景**：和计划 1 的灰盒画面一样的结构（`Art/Back` 是 `GrayboxArt`，颜色 `#c9b9a3`，`label` `F_GEARS`；`Art/Front` 是空 `rects` 的 `GrayboxFrameRing`；`Portals` 空）。`Interactables/Train`（`GearTrain`，`position = (0, 0)`），下面五个 `Draggable`：`Gear8`、`Gear12`、`Gear16`、`Gear18`、`Gear36`，`group = &"gears"`，`snap_points = GearRules.snap_points()` 的值（10 个，按 Task 3 的顺序写进场景），`state_flag = sawmill.gears.g<齿数>`，`initial_index` 依次 4、3、2、1、0（36 齿在托盘第 0 格），`grab_radius = max(40, 0.9 × 半径)`，`snap_radius = 60`。`f_gears.tres`：`outer = &"f_mill"`，没有入口。

**Interfaces:**
- Consumes: Task 3 的 `GearRules`；`Draggable`。
- Produces（`class_name GearTrain extends Node2D`）：
  - `@export var gears: Array[NodePath]` —— 顺序对应 `GearRules.GEAR_TEETH`
  - `func placed() -> Dictionary[int, int]` —— 每个齿轮的 `index()` → 齿数
  - `func current_state() -> Dictionary` —— `GearRules.evaluate(placed())`
  - 行为：`_ready()` 连上每个齿轮的 `snapped` → `_on_changed()`；已解开（标记为真）且 `is_solution(placed())` 时锁住全部齿轮。`_on_changed()`：`is_solution` 时设 `SAWMILL_GEARS_SOLVED` 并锁住全部齿轮。`_process(delta)`：按 `current_state()["spin"]` 推进每个齿轮的转角（水车一圈 4 秒），`queue_redraw()`。`_draw()`：钉板（四个孔画成小圆点）、水车齿轮（固定在 `WHEEL_POS`）、锯子轴和一根曲柄臂（接上时跟着锯子轴的齿轮转）、五个齿轮画在各自 `Draggable` 的位置（齿用短线画出，数得清，转角用一根辐条表示），卡死时所有放在钉板上的齿轮变暗。
- Produces（`class_name MillMachinery extends Node2D`，放在 `f_mill` 的 `Art/Machinery`，**不在 `Interactables` 下**）：水车（圆 + 辐条，圆心 (1600, 720)，半径 130）和锯子（一片上下移动的锯条，在 (1240, 560) 附近）；`func is_running() -> bool` 返回 `SAWMILL_GEARS_SOLVED`；`_process` 里运转时水车转、锯条上下动。不得压到两个入口矩形。

- [ ] **Step 1: 写测试**
  - `test_world_graph.gd` → `test_shipped_graph_has_gears_behind_view`：`f_mill` 的 `mill_to_gears` 指向 `f_gears`、`visible_when == [&"sawmill.view.solved"]`；`f_gears.outer == &"f_mill"`；`test_scene_portals_match_defs` 里的画面数从 6 改成 7。
  - `test_sawmill_route.gd`：
    - `test_gears_portal_hidden_until_view_solved`：走到 `f_mill`，`zoom_in(&"mill_to_gears", true)` 返回假；设 `sawmill.view.solved` 后返回真，`current_id() == &"f_gears"`。
    - `test_solving_gears_sets_flag_locks_and_runs_mill`：进 `f_gears`，把 16 齿拖到序号 5 的点、12 齿拖到序号 9 的点；断言 `SAWMILL_GEARS_SOLVED`、五个齿轮都 `locked`；`zoom_out(true)` 回 `f_mill` 后 `Art/Machinery.is_running()`。
    - `test_wrong_direction_does_not_solve`：36 → 6、8 → 7、12 → 9；标记为假，`current_state()["saw_ratio"] == 2` 且 `saw_same_direction` 为假。
    - `test_rebuilt_gears_restore_and_stay_locked`：解开后一路缩回 `f_a`（`f_gears` 被释放），再进来，16 齿序号 5、12 齿序号 9，全部锁住。
    - `test_mill_machinery_runs_when_mill_is_live_inner`：设 `sawmill.gears.solved` 后在 `f_town`，全景入口里的实时 `f_mill` 的 `Art/Machinery` 的 `can_process()` 为真且 `is_running()`。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现，跑 `--import`**
- [ ] **Step 4: 跑两个测试文件和完整测试，全过**
- [ ] **Step 5: 真窗口截图**
  - 初始：`... -- f_gears --set=sawmill.view.solved=true` → `gears_graybox_start.png`
  - 诱饵（方向错）：`... -- f_gears --set=sawmill.view.solved=true --set=sawmill.gears.g36=6 --set=sawmill.gears.g8=7 --set=sawmill.gears.g12=9` → `gears_graybox_wrong_direction.png`
  - 解开：`... -- f_gears --set=sawmill.view.solved=true --set=sawmill.gears.g16=5 --set=sawmill.gears.g12=9 --set=sawmill.gears.solved=true` → `gears_graybox_solved.png`
  - 外景：`... -- f_mill --set=sawmill.sluice.solved=true --set=sawmill.view.boat=28 --set=sawmill.view.solved=true --set=sawmill.gears.g16=5 --set=sawmill.gears.g12=9 --set=sawmill.gears.solved=true` → 覆盖 `mill_graybox_water.png`（现在它也显示齿轮箱入口和转动的水车）
  - 这几组 `--set` 和其余齿轮的初始托盘位（36→0、18→1、16→2、12→3、8→4）不冲突。
  - 删掉 `*_mid.png`。用 Read 看：齿数数得清；诱饵截图里锯子曲柄转向和水车相反；解开截图里两者同向。
- [ ] **Step 6: 提交** `feat(sawmill): gearbox puzzle behind the viewpoint; mill wheel and saw run once solved`

### Task 5: 解开反馈（灰盒）

试玩里发现：水闸解开后画面上没有任何信号，玩家不知道该缩回外景看。正式的上色晕开在第 5 份计划、提示系统在第 4 份计划；这里只做两样很轻的东西，美术阶段可以换皮但保留逻辑。

**Files:**
- Create: `ui/solve_cue.gd`（`class_name SolveCue extends CanvasLayer`）
- Create: `components/new_mark.gd`（`class_name NewMark extends Node2D`）
- Modify: `main.tscn`（加 `SolveCue` 节点，`layer = 5`，`nav` 指向 `ZoomNavigator`）
- Modify: `frames/f_mill/frame.tscn`（加三个 `NewMark`）
- Test: `tests/unit/test_solve_cue.gd`、`tests/unit/test_new_mark.gd`、`tests/integration/test_sawmill_route.gd`

**Interfaces:**
- `SolveCue`：
  - `@export var nav: ZoomNavigator`（可为空，测试里不接）
  - `@export var out_cue_flags: Array[StringName]` —— 场景里设为 `[&"sawmill.sluice.solved", &"sawmill.gears.solved"]`（解开后下一步在外层的谜；视点对齐解开后下一步就在本画面，不提示往外）
  - `static func is_solve_flag(key: StringName, value: Variant) -> bool` —— `key` 以 `.solved` 结尾且 `value == true`
  - `func is_flashing() -> bool`、`func is_cueing_out() -> bool`
  - 行为：收到 `GameState.flag_changed` 且 `is_solve_flag` → 全屏白色 `ColorRect`（`mouse_filter = IGNORE`）透明度 0 → 0.22 → 0，共 0.7 秒；键在 `out_cue_flags` 里时再开始“往外”提示：屏幕四边各一条约 80 像素宽、往里渐隐的亮带，透明度在 0.05–0.2 之间以 1.6 秒为周期起伏，直到 `nav.transition_started` 发出 `&"out"`（或调用 `clear_out_cue()`）。都不拦鼠标。
- `NewMark`（放在画面的 `Interactables` 下，所以只有画面是当前画面时才计时；作为快照或实时内层时仍然画出来，这正是玩家缩回外层时看到的提示）：
  - `@export var rect: Rect2`、`@export var appears_when: Array[StringName]`、`@export var seen_flag: StringName`
  - `const SEEN_SEC := 2.5`
  - `func is_showing() -> bool` —— `appears_when` 全部为真且 `seen_flag` 为假
  - 行为：显示时在 `rect` 外围画一圈约 12 像素宽的暖黄色（`Color(1.0, 0.93, 0.6)`，不用线索红）描边，透明度起伏；`_process` 里累计显示时长，到 `SEEN_SEC` 设 `seen_flag`、隐藏。监听 `flag_changed` 刷新显示。
- `f_mill` 里三个 `NewMark`（新状态标记 `sawmill.channel.seen`、`sawmill.gears_door.seen`、`sawmill.machinery.seen`）：
  - `Interactables/ChannelMark`：`rect = Rect2(300, 760, 1000, 140)`，`appears_when = [sawmill.sluice.solved]`
  - `Interactables/GearsDoorMark`：`rect = Rect2(1360, 140, 480, 300)` 再往外扩 40（套在入口框外面），`appears_when = [sawmill.view.solved]`
  - `Interactables/MachineryMark`：套住水车和锯子，`appears_when = [sawmill.gears.solved]`
  - 三者都不能盖到入口矩形里面（描边画在入口框外圈之外）。

- [ ] **Step 1: 写测试**
  - `test_solve_cue.gd`：`is_solve_flag(&"sawmill.sluice.solved", true)` 为真，`(&"sawmill.sluice.stone1", 2)`、`(&"sawmill.sluice.solved", false)`、`(&"game.ending.reached", true)` 为假；设 `sawmill.view.solved` 后 `is_flashing()` 为真、`is_cueing_out()` 为假；设 `sawmill.sluice.solved` 后 `is_cueing_out()` 为真，`clear_out_cue()` 后为假；等 1 秒后 `is_flashing()` 为假。
  - `test_new_mark.gd`：条件没满足时不显示；满足后显示；在树里处理 `SEEN_SEC + 0.5` 秒（用 `await wait_seconds`）后 `seen_flag` 为真、不再显示；父节点 `PROCESS_MODE_DISABLED` 时等同样久，`seen_flag` 仍为假、仍显示。
  - `test_sawmill_route.gd` → `test_sluice_solve_cues_out_and_marks_channel`：用 `main.tscn` 走到 `f_sluice`，把三块石头拖到解（同计划 1 的测试做法）；`SolveCue.is_cueing_out()` 为真；`zoom_out(true)` 后为假；`f_mill` 的 `Interactables/ChannelMark.is_showing()` 为真。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现，跑 `--import`**
- [ ] **Step 4: 跑三个测试文件和完整测试，全过**
- [ ] **Step 5: 真窗口截图**：`... -- f_mill --set=sawmill.sluice.solved=true` → `mill_new_channel.png`；用 Read 看：水渠外围有一圈暖黄描边，没有压进入口框。删掉 `*_mid.png`。
- [ ] **Step 6: 提交** `feat(ui): solve flash, zoom-out cue and new-change marks in graybox`
