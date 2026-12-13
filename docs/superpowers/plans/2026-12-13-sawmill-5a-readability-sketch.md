# 锯木坊 5a：视点对齐和齿轮箱的可读性草图 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在游戏里做一版能玩的草图，回答规格第 8.6 节留下的问题：
- 视点对齐里的几段弧变成山坡、晾木架、岸边枝条这些真实景物的一部分以后，玩家看不看得懂；
- 齿轮箱里水车和锯子的转向、快慢能不能一眼看出来。

作者试玩草图后，再定几个备选：
- 符号用箭头还是皮带轮；
- 水闸没解开时要不要给一点暗示；
- 要不要加假对齐位置。

之后再画正式美术。

**Architecture:** 草图仍然用代码 `_draw` 画，不出 SVG、PNG。
- **外景**：换一张纸色加墨线的底图（`MillSketchBack`）。`ViewSymbolPart` 从“悬空的几段弧”改成“一层景物”：每层先画自己的景物轮廓，符号的那几段弧就是轮廓里的一截。符号几何（两个圆、箭头、皮带切线）挪到纯静态的 `ViewSymbol`，外景和齿轮箱的盖子共用。
- **两个备选做成调试开关**：F5 切换箭头 / 皮带，F6 切换干水渠暗示。开关存成 `debug.sketch.*` 状态标记，截图工具也能用 `--set` 预设。
- **齿轮箱**：
  - 水车齿轮和锯子曲柄上加白漆标记，板上加一个不动的刻度；
  - 曲柄通过连杆带动板下面一条看得见的锯条上下走；
  - 左上角加一块打开的木盖，内侧刻着和外景相同的符号。
- **谜题规则一律不动**：对齐点、容差、各层偏移系数、齿轮规则都不变。

**Tech Stack:** Godot 4.7.2（gl_compatibility），GDScript 全静态类型，GUT。

**Spec:** [锯木坊区域设计](../specs/2026-12-10-sawmill-region-design.md)。相关的是：
- 第 8.2、8.3 节：两道谜的规则；
- 第 8.6 节：可读性结论，以及“锯木坊 5 必须做到”的几条；
- 第 10、11 节：上色、线索红，草图里不做。

上位文档：[美术规范 A2 淡彩](../../art/art-direction.md)，草图用它的纸色和墨色。上一份计划：[锯木坊 4](2026-12-13-sawmill-4-hints.md)。

**这份计划相对规格的取舍**（作者审计划时请确认）：
- **草图怎么做**（作者 2026-12-13 选定）：能玩的草图，用代码画，不出正式图。正式美术也继续用代码画 SVG，留给 5b 以后的计划。
- **两个“看了草图再定”的备选，做成可以随时切换的开关，默认是规格原文的做法。**
  - F5：符号用规格的“箭头”，还是“大轮、小轮加一条不交叉的皮带”。
  - F6：水闸没解开、船停在对齐点时，干水渠里要不要画一道淡淡的虚线，暗示“这里本该有倒影”。
  - 作者选定后，5b 删掉落选的那一种。
- **假对齐位置这次不做。** 它是调难度，不是可读性问题；要加还得另外设计第二处重合。先看草图读不读得懂，再决定加不加。
- **船上画眼睛**：在船头画一只朝画面里看的眼睛。规格给了两个选项，另一个是船头朝里。
- **皮带版的分层**：两条皮带切线里，水面以上那一条放在中层，正好是规格里的“屋梁的斜线”，倒影自然补出下面那一条。近层在皮带版里只是篱笆和枝条，不带符号。两条皮带不交叉，所以镜像以后转向不变。
- **近层的箭头怎么伪装**：箭头是岸边垂下来的枝条，弯成弧，末端一片尖叶就是箭头。规格写的是“篱笆的弧线”，这次照“最难伪装”的那条改。看不懂就在 5b 换。
- **齿轮上的齿数数字暂时保留**，作为灰盒辅助。画里不放文字的规则到正式美术时再落实。
- **第 2 级提示改成跟草图的景物对得上**：“让山坡和晾木架的轮廓接起来，再看看水里”。英文、日文跟着改。第 3 级不变，对齐点没动。

## Global Constraints

**环境、测试、提交**
- Godot 路径：本机 `/Users/zhangjianchang/PROJECT/_tools/Godot.app/Contents/MacOS/Godot`，下文记作 `$GODOT`。
- 完整测试：`GODOT=$GODOT bash tools/ci/run_tests.sh`，当前基线 **335** 个测试全过。
- 单个文件：`"$GODOT" --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/<path>.gd -gexit`。
- 新增 `class_name` 以后先跑 `"$GODOT" --headless --path . --import`；新脚本的 `.uid` 文件一起提交。
- 写法：
  - GDScript 全部静态类型；
  - GUT 测试函数写 `-> void`；
  - `before_each` 第一行 `GameState.reset()`；
  - 设 `sawmill.sluice.solved` 的测试同时预设 `sawmill.sluice.stone1=3`、`stone2=0`、`stone3=1`，否则会打印力矩警告。
- 提交：`git add` 按路径逐个加，不提交 `project.godot`，提交信息末尾加 `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`。

**谜题规则不动**
- `MillViewpoint.ALIGNED_X = 860`、`ALIGNED_INDEX = 28`、`ALIGN_TOLERANCE = 40`。
- 五层偏移系数 `(0.04, 0.12, 0.25, 0.04, 0.12)`，对应远、中、近、远的倒影、中的倒影。
- 船的吸附点 x 300–1300、y 1040。
- `GearRules` 全部常量和规则。
- 已有测试除本计划点名的以外不改。

**符号几何**（从 `ViewSymbolPart` 原样搬到 `ViewSymbol`，数值不变）
- 水面 `WATER_Y = 760`。
- 大圆圆心 (700, 760)，半径 120；小圆圆心 (930, 760)，半径 60。
- 箭头都是顺时针：
  - 大圆外 1 道，半径 170，从 −150° 到 −30°；
  - 小圆外 2 道，半径 100，−150°→−95° 和 −85°→−30°。
- 皮带：两圆的上外公切线（`belt_upper()`）。
- 分层：
  - 远层：大圆左上四分之一、小圆右上四分之一；
  - 中层：大圆右上四分之一、小圆左上四分之一，皮带版再加上外公切线；
  - 近层：箭头版是 3 道箭头，皮带版没有符号。
  - 倒影只镜像远、中两层。

**画法**
- 草图配色：纸 `#efe6d2`，墨 `#2e2b27`。景物线宽 3–6，解开时的高亮不变：`HIGHLIGHT_COLOR = Color(1.0, 0.86, 0.3)`，线宽 10，只描符号那几段，景物保持墨色。
- 不画进入口矩形：`mill_to_sluice` (80,120,480,300)、`mill_to_gears` (1360,140,480,300)、`mill_to_bench` (1360,800,480,300)。
- 要被看见的东西放在 y 60–1140 以内。
- 不用线索红。

**状态标记**（本计划新增，`GameFlags` 加常量）
- `SKETCH_BELT := &"debug.sketch.belt"`：bool，默认假，假就是箭头。
- `SKETCH_DRY_HINT := &"debug.sketch.dry_hint"`：bool，默认假。
- 调试键：`main.gd` 里 F5 翻转 `SKETCH_BELT`，F6 翻转 `SKETCH_DRY_HINT`。

## Review Focus

1. 在外景里按 F5，五个 `ViewSymbolPart`（含两层倒影）都要立刻换成另一种符号。已经解开的话，新符号照样高亮。开关不改变 `sawmill.view.solved`，也不引起白闪。
2. 皮带版里近层没有符号，解开时高亮要落在远、中两层（含倒影），玩家仍然能看到“符号亮了”。
3. 干水渠暗示同时满足三个条件才出现：开关开着、水闸没解开、船在对齐容差以内。水闸一解开就再也不出现，它也不会解开任何东西。
4. 锯条和连杆只是画出来的，不拦截点击；锯条整个行程都在钉板下方、y 1140 以内，不碰托盘；连杆和锯条画在齿轮下面，大齿轮转到它们上面时仍然整个看得见。
5. 每段符号弧都是它那层某条景物轮廓的一截：离开对齐点，弧跟着景物走，不会单独悬在空中。

---

### Task 1: 外景草图：景物层、共用符号几何、船上的眼睛

**Files:**
- 新建：
  - `frames/f_mill/view_symbol.gd`（`class_name ViewSymbol`）
  - `frames/f_mill/mill_sketch_back.gd`（`class_name MillSketchBack`）
  - `tests/unit/test_view_symbol.gd`
- 修改：
  - `frames/f_mill/view_symbol_part.gd`
  - `frames/f_mill/frame.tscn`：`Art/Back` 换成 `MillSketchBack`；`Interactables/Boat` 下加一个 `Eye` 节点
  - `core/game_flags.gd`

**Interfaces:**
- Produces:
  - **`ViewSymbol`**（全静态，`extends RefCounted`）：
    - 常量 `WATER_Y`、`BIG_CENTER`、`BIG_RADIUS`、`SMALL_CENTER`、`SMALL_RADIUS`；
    - `static func belt_upper() -> PackedVector2Array`：两个切点，先大圆后小圆；
    - `static func strokes(part: int, belt: bool) -> Array[PackedVector2Array]`：这一层的符号段，弧按不超过 4° 采样，`part` 用 `ViewSymbolPart.Part` 的值；
    - `static func full(belt: bool) -> Array[PackedVector2Array]`：完整符号，即三层加上远、中两层的镜像，给齿轮箱的盖子用；
    - `static func mirror(p: PackedVector2Array) -> PackedVector2Array`：关于水面镜像。
  - **`ViewSymbolPart`**：
    - `static func scenery(part: int, belt: bool) -> Array[PackedVector2Array]`：这一层的景物轮廓；
    - `func is_belt() -> bool`：读 `GameFlags.SKETCH_BELT`；
    - 保留 `part`、`mirrored`、`highlight` 三个属性和现有含义；
    - `SKETCH_BELT` 变化时 `queue_redraw()`。
  - **`MillSketchBack`**：`Node2D`，画纸色底和不动的底层景物。
  - **`GameFlags.SKETCH_BELT`、`GameFlags.SKETCH_DRY_HINT`**。

- [ ] **Step 1: 写测试 `tests/unit/test_view_symbol.gd`**
  - `test_geometry_unchanged`：五个常量等于 Global Constraints 里的值。
  - `test_quarters_cover_both_circles`：远、中两层的弧合起来，在大圆、小圆上各自覆盖 180°–360°（上半圆，屏幕坐标 y 向下）；镜像以后覆盖 0°–180°。按角度采样检查，每 2° 一个点，到对应圆的距离都 ≤ 1 像素。
  - `test_belt_is_upper_outer_tangent`：
    - 两个切点到各自圆心的距离等于半径（±0.5）；
    - 半径和切线垂直，点积的绝对值 < 1e-3 × 长度乘积；
    - 两点都在水面以上；
    - 两圆圆心在切线的同一侧，说明是外公切线，不交叉。
  - `test_layers_per_variant`：
    - `strokes(NEAR, false).size() == 3`，`strokes(NEAR, true).size() == 0`；
    - `strokes(MID, true).size() == strokes(MID, false).size() + 1`；
    - 远层两个变体相同。
  - `test_full_symbol_counts`：`full(false)` 是 4 段四分之一弧、4 段镜像、3 道箭头；`full(true)` 是 4 段弧、4 段镜像、2 条切线。
  - `test_symbol_pieces_lie_on_scenery`：对每一层、每个变体，每段符号的每个采样点都落在同一条景物轮廓上，离那条折线的距离 ≤ 1.5 像素。这条锁住 Review Focus 第 5 条。
  - `test_scenery_avoids_portals`：每一层、每个变体的景物轮廓，在偏移 ±120 以内（近层的最大偏移，最保守），都不进入三个入口矩形。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现**
  - **`ViewSymbol` 的数学**：上外公切线用标准的外公切线公式，取 y 较小的那一条。
  - **景物构图留给实现者**，要求是：
    - 远层：山坡和树线，大圆左上那段是一座圆山的山肩，小圆右上那段是一棵圆冠树或小山包；
    - 中层：木房子前面的一排晾木架，加一根屋梁，符号的两段是晾木架的拱，皮带版的切线是屋梁；
    - 近层：岸边的矮篱笆，加上垂下来弯成弧的枝条，箭头版里三根枝条的弧加尖叶就是三道箭头；
    - 每段符号必须是某条景物折线中的一截，景物折线在符号两端继续延伸成景物，不能在符号端点断开。
  - **`_draw`**：
    - 墨色画景物轮廓，再画只作装饰、不含符号的细线，比如树干、篱笆桩；
    - `highlight` 为真时，用高亮色和线宽重描本层的符号段；
    - `mirrored` 照旧用 `draw_set_transform` 翻转。
  - **`MillSketchBack`**：
    - 纸色铺满 1920×1200；
    - 墨线画河岸、水渠两岸（水渠 300–1300 × 760–900）、木房子（不动，位置自定，不进入口矩形）、远处地平线；
    - 不再显示 “F_MILL” 字样。
  - **`Eye`**：一个 `Node2D` 子节点，用 `_draw` 在船头画眼睛，眼角朝画面里。可以写成一个小脚本，也可以给船体另加 `Polygon2D`。
  - **`GameFlags`**：加两个常量。
- [ ] **Step 4: `--import`；跑新测试和 `tests/unit/test_mill_viewpoint.gd`，全过**
- [ ] **Step 5: 提交** `feat(sawmill): sketch the mill exterior with the symbol hidden in real scenery`

### Task 2: 外景草图：切换开关、干水渠暗示、提示措辞、截图

**Files:**
- 新建：
  - `frames/f_mill/dry_hint.gd`（`class_name DryHint`）
  - `tests/integration/test_mill_sketch.gd`
- 修改：
  - `frames/f_mill/frame.tscn`：在 `Art` 下、`Reflection` 之后加 `DryHint`
  - `main.gd`：F5、F6
  - `i18n/text.csv`：`hint.view.2` 一行
  - `docs/art/captures/`：新截图

**Interfaces:**
- Consumes：Task 1 的 `ViewSymbol`、`ViewSymbolPart.is_belt()`、`GameFlags.SKETCH_*`；`MillViewpoint.ALIGN_TOLERANCE`、`ALIGNED_X`。
- Produces：
  - `DryHint`：`@export var boat: NodePath`，`func is_showing() -> bool`。
  - 画法：远、中两层符号段的镜像，跟各自那层一起偏移，即乘 0.04 和 0.12 的系数，跟真倒影一样。用墨色、透明度约 0.35 的虚线画，表示“这里本该有倒影”。皮带版带上镜像的切线。

- [ ] **Step 1: 写测试 `tests/integration/test_mill_sketch.gd`**。按 `test_mill_viewpoint.gd` 的方式实例化 `f_mill`。
  - `test_belt_toggle_redraws_every_layer`：
    - 船在第 28 格，预设水闸解开（带三块石头）、视点解开；
    - 设 `SKETCH_BELT` 为真以后，`ViewFar`、`ViewMid`、`ViewNear`、`ReflectFar`、`ReflectMid` 的 `is_belt()` 都为真；
    - `ViewMid.highlight` 为真；
    - `sawmill.view.solved` 仍为真。
  - `test_toggle_does_not_touch_solved_flags`：`watch_signals(GameState)` 以后翻转两个开关各两次，`flag_changed` 只出现 `debug.sketch.*` 这两个键。
  - `test_dry_hint_needs_all_three`：
    - 开关开、水没来、船在第 28 格：显示；
    - 船在第 10 格：不显示；
    - 开关关：不显示；
    - 设水闸解开（带石头）以后，船回到第 28 格也不显示。
  - `test_dry_hint_never_solves`：开关开、船在第 28 格、水没来，`sawmill.view.solved` 为假。
  - `test_f5_f6_toggle_sketch_flags`（同一个文件，这个测试实例化 `main.tscn`）：用 `push_input` 按 F5，`SKETCH_BELT` 为真；再按为假。F6 同理。如果 GUT 自己的面板吞了按键，照 `test_hint_panel.gd` 的做法在测试期间藏起它。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现**
  - `DryHint` 在 `_process` 里读船位和标记，状态变了才 `queue_redraw()`。
  - `main.gd` 的 `_unhandled_input` 加 F5、F6 两个分支，写法同 F3。
  - `hint.view.2` 改成：
    - 中文：`远近不同的东西移动的幅度不一样。找一个位置，让山坡和晾木架的轮廓接起来，再看看水里。`
    - 英文、日文照着改。
- [ ] **Step 4: 跑这几个文件和完整测试，全过**
- [ ] **Step 5: 截图**（真窗口，命令前缀 `"$GODOT" --path . -s tools/capture_art.gd -- f_mill`；“水闸解开”指 `--set=sawmill.sluice.solved=true --set=sawmill.sluice.stone1=3 --set=sawmill.sluice.stone2=0 --set=sawmill.sluice.stone3=1`）：
  - 水闸解开，`--set=sawmill.view.boat=10` → 改名 `docs/art/captures/mill_sketch_off.png`
  - 水闸解开，`--set=sawmill.view.boat=24` → `mill_sketch_near.png`，差 4 格，看“快对上了”
  - 水闸解开，`--set=sawmill.view.boat=28 --set=sawmill.view.solved=true` → `mill_sketch_aligned.png`
  - 同上，加 `--set=debug.sketch.belt=true` → `mill_sketch_belt_aligned.png`
  - 同上，船在第 10 格 → `mill_sketch_belt_off.png`
  - 水没来，`--set=sawmill.view.boat=28` → `mill_sketch_dry.png`，即“对好了却没反应”的样子
  - 同上，加 `--set=debug.sketch.dry_hint=true` → `mill_sketch_dry_hint.png`
  - 删掉新生成的 `*_mid.png`，保留四张旧的 `f_a_to_b_mid`、`f_b_to_c_mid`、`f_c_to_a_mid`、`wash_demo_mid`。
  - 截 `f_mill` 不会覆盖已提交的文件，但仍要确认 `git status docs/art/captures` 只多了这 7 张。
  - 用 Read 逐张看，检查：
    - 离开对齐点时，看得出是山、晾木架、枝条，不是几何碎片；
    - 对齐时，符号完整、读得出来；
    - 船上的眼睛看得见；
    - 景物没有进入口框。
- [ ] **Step 6: 提交** `feat(sawmill): sketch toggles for belt symbol and dry-channel hint, view hint wording`

### Task 3: 齿轮箱草图：白漆标记、锯条、刻着符号的木盖；外景的水车同样加标记；文档

**Files:**
- 新建：
  - `frames/f_gears/gears_lid.gd`（`class_name GearsLid`）
  - `frames/f_gears/saw_blade.gd`（`class_name SawBlade`）
  - `tests/unit/test_gears_sketch.gd`
- 修改：
  - `frames/f_gears/gear_train.gd`
  - `frames/f_gears/frame.tscn`：`Art` 下加 `Lid` 和 `SawBlade`（`Art` 在 `Interactables` 前面，所以锯条、连杆画在齿轮下面）
  - `frames/f_mill/mill_machinery.gd`
- 文档：
  - `docs/HANDOFF.md`
  - `docs/superpowers/specs/2026-12-10-sawmill-region-design.md`

**Interfaces:**
- Consumes：Task 1 的 `ViewSymbol.full(belt)`、`GameFlags.SKETCH_BELT`。
- Produces：
  - **`GearTrain`**：`func saw_angle() -> float`：锯子轴上那个齿轮当前的转角，轴上没有齿轮时为 0（和现在 `_draw_crank` 用的是同一个角）。
  - **`SawBlade`**（`Node2D`，`@export var train: NodePath`，每帧读 `saw_angle()` 重画）：
    - `const BLADE_TOP := 800.0`：锯条在最高处时的上端；
    - `const BLADE_SIZE := Vector2(28, 110)`；
    - `static func blade_offset(crank_angle: float) -> float`：返回 `GearTrain.CRANK_LEN * (1 + sin(crank_angle))`，范围 0 到 `2 * CRANK_LEN`，跟着曲柄销的高度走。锯条上端 y 等于 `BLADE_TOP + blade_offset`。
    - `static func blade_travel() -> Rect2`：锯条整个行程覆盖的矩形，x 以 `GearRules.SAW_POS.x` 为中心。
  - **`GearsLid`**：`Node2D`，有 `@export var rect: Rect2`；`func symbol_strokes() -> Array[PackedVector2Array]` 返回 `ViewSymbol.full(is_belt)` 缩放进盖子的结果，保持左边大、右边小；`SKETCH_BELT` 变化时重画。

- [ ] **Step 1: 写测试 `tests/unit/test_gears_sketch.gd`**
  - `test_blade_offset_range`：`blade_offset(-PI/2) == 0`，`blade_offset(PI/2) == 2 * CRANK_LEN`，`blade_offset(0) == CRANK_LEN`，误差 1e-4。
  - `test_blade_travel_stays_below_the_board`：`blade_travel()` 的上沿 > 780（钉板下沿以下），下沿 ≤ 1140，不和托盘 (1120,80,680,960) 相交。不满足就改 `BLADE_TOP` 或尺寸，不改规则。
  - `test_blade_is_drawn_under_the_gears`：实例化 `f_gears`；`SawBlade` 是 `Art` 的子节点，`Art.get_index() < Interactables.get_index()`，`SawBlade.z_index <= Train.z_index`。
  - `test_blade_follows_the_saw_gear`：实例化 `f_gears`，预设 `sawmill.view.solved`、`g16=5`、`g12=9`（解法），跑几帧；`SawBlade` 记下的锯条上端等于 `BLADE_TOP + blade_offset(Train.saw_angle())`。
  - `test_lid_symbol_follows_variant`：实例化 `f_gears`。
    - 箭头版 `Lid.symbol_strokes().size() == 11`，皮带版是 10；
    - 所有点都在 `Lid.rect` 里面；
    - 大圆那组点的平均 x 小于小圆那组。
  - `test_lid_inside_free_area`：
    - `Lid.rect` 不和钉板 (400,380)–(820,780) 相交；
    - 不和托盘 (1120,80,680,960) 相交；
    - 在 y 60–1140 以内。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现**
  - **`gear_train.gd`**：
    - 水车齿轮的指针换成一道从轴心到齿根的宽白漆，宽约 14，白色带墨边；
    - 锯子轴上那个曲柄臂也刷同样的白漆；
    - 钉板上、水车齿轮正上方画一个不动的小三角刻度，白漆转过它就是一圈；
    - 加 `saw_angle()`；中间齿轮的细指针保持原样。
  - **`saw_blade.gd`**：曲柄销到锯条上端画一根连杆；锯条是两根不动的木导轨中间夹一条带齿的铁条，跟着 `blade_offset` 上下走。
  - **`gears_lid.gd`**：
    - 一块打开的木盖，木色加墨边；
    - 内侧用较深的木色刻线，画 `symbol_strokes()`；
    - 位置放在钉板左上方的空处，具体由实现者定，要满足上面的测试。
  - **`mill_machinery.gd`**：外景的水车和锯子曲柄也加同样的白漆标记，让外面的水车和箱子里的水车认得出是同一个。
  - **文档**：
    - `HANDOFF.md`：
      - 第 1 节加 F5、F6、`debug.sketch.*` 和截图命令；
      - 第 4 节加一段“锯木坊 5a（可读性草图）”；
      - 第 5 节的下一步改成“作者试玩草图后定：箭头还是皮带、干水渠暗示要不要、假对齐要不要，然后写 5b”；
      - 第 6 节把“锯木坊 5”一行换成下面“后续拆分”那几行；
      - 更新测试基线，文档地图里加这份计划。
    - 规格第 8.6 节末尾加一段“锯木坊 5a 草图（日期补记）”：草图做了什么，两个开关怎么按，哪几条等作者试玩后定。
- [ ] **Step 4: 跑这几个文件和完整测试，全过**
- [ ] **Step 5: 截图**（真窗口；“装好”指 `--set=sawmill.view.solved=true --set=sawmill.gears.g16=5 --set=sawmill.gears.g12=9 --set=sawmill.gears.solved=true`）：
  - 装好 → 改名 `docs/art/captures/gears_sketch_solved.png`
  - 装好，加 `--set=debug.sketch.belt=true` → `gears_sketch_belt.png`
  - 方向错的诱饵：`--set=sawmill.view.solved=true --set=sawmill.gears.g36=6 --set=sawmill.gears.g8=7 --set=sawmill.gears.g12=9` → `gears_sketch_reverse.png`（和解开的那张对比，白漆转向相反）
  - 外景水车在转：`... -- f_mill`，带上水闸解开、`sawmill.view.boat=28`、`sawmill.gears.solved=true` → `mill_sketch_running.png`
  - 用 Read 看：
    - 两道白漆清楚；
    - 锯条和连杆读得出是锯子；
    - 盖子上的符号和外景的符号一致，大圆在左。
- [ ] **Step 6: 提交** `feat(sawmill): gearbox sketch with paint marks, a visible saw blade and the symbol on the lid`

---

## 锯木坊 5 的后续拆分（我的建议，作者试玩 5a 后再细化）

| 编号 | 内容 |
|---|---|
| 5b | 外景正式美术：远、中、近三层加倒影，加不动的底层；淡彩和两个 `WashController`（底层一个，近层一个）；按 5a 选定的符号版本画；入口遮盖图（齿轮箱木盖）；水位石、木勺放回河岸和屋檐下。 |
| 5c | 水闸、齿轮箱、锯台三个画面的正式美术，包括交互部件（石头、齿轮、木板）的画法和上色。 |
| 5d | 原木截面、节疤、小城全景的正式美术：年轮接上河湾，全景里锯木坊一带上色。 |
| 5e | 收尾：提示的引路描边和 `NewMark` 分开画，提示面板换位置，按正式构图改第 3 级提示，处理 HANDOFF 第 7 节里标了“锯木坊 5”的几条。 |
