# 锯木坊 4：三级提示系统 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 给锯木坊的五道谜接上三级提示：屏幕右下角一个“提示”按钮（也可按 H），打开后先告诉玩家去哪一层、让下一步要点的入口轻轻发光，再按“方向 → 关键线索 → 答案”逐级给提示；在一道谜上卡住太久时按钮轻轻闪一下。提示文字走中、英、日三语文本表。

**Architecture:** 文本表是一个 CSV（`i18n/text.csv`），游戏启动时由 `TextTable` 直接读成 `Translation` 装进 `TranslationServer`，界面里用 `tr()`。每道谜一个 `PuzzleDef` 资源（所在画面、解开标记、前置标记、提示文本键）。`HintService`（`main.tscn` 里的节点）按状态标记挑出“当前该提示的谜”，并用 `HintRoute`（纯静态的广度优先搜索）算出从当前画面去谜题画面的第一步：点哪个入口，或者往外走。`HintPanel`（界面层）负责按钮、面板、逐级揭开、引路发光和卡住提醒；入口发光由 `ZoomPortal` 自己画，往外走复用 `SolveCue` 的屏幕边缘提示。

**Tech Stack:** Godot 4.7.2（gl_compatibility），GDScript 全静态类型，GUT。

**Spec:** [锯木坊区域设计](../specs/2026-12-10-sawmill-region-design.md)（第 8 节各谜的“三级提示”、第 13 节）；上位：[游戏设计](../specs/2026-12-09-game-design-sketchbook-village-design.md) 第 7 节第 6 条、[技术方案](../../技术方案.md) 第 7.4、7.7、7.9 节。上一份计划：[锯木坊 3b](2026-12-13-sawmill-3b-knot-cross-dating.md)。

**这份计划相对规格的取舍**（作者审计划时请确认）：
- **面板的样子和用法**（规格只说“玩家主动打开提示面板”）：右下角“提示”按钮或 H 键开关面板。玩家不在谜题所在画面时，面板先显示一句“去哪儿”，同时让下一步要点的入口轻轻发光（要往外走就亮屏幕边缘），之后每到一个画面都接着亮下一步，一直引到谜题所在画面为止。在谜题所在画面打开时直接给第 1 级。“再提示一点”逐级给到第 3 级。看过几级会记住（存成状态标记，跟存档走）。
- **小闭环不给提示**：放大进原木端面中心回到外景不是谜题，也没有“完成”的状态标记（`loop_closed` 只在回到书房时发）。锯台解开后主线已经完成，提示转向节疤。Demo 结尾时刻留给锯木坊 6。
- **卡住提醒**：同一道谜没解开、面板没打开，累计 5 分钟，按钮开始轻轻闪；打开面板就停、重新计时。技术方案里“提示闪动”的设置开关等做设置菜单时再接，现在是 `HintPanel.pulse_when_stuck`，默认开。
- **`PuzzleDef` 只做提示要用的字段**：技术方案第 7.4 节的 `achievement_id`、`solution_steps` 现在没有使用者，先不加；不单独建 `HintDef`，提示直接存文本键；加一个 `optional` 标记深处难题。
- **文本表**：不用 Godot 自带的 CSV 翻译导入。那样会在仓库里生成三个二进制 `.translation` 文件，还要改 `project.godot`。改成 CSV 按原样导出（`importer="keep"`），启动时读。语言跟随系统，系统语言不是中、英、日时用英文。中文以本计划的文本表为准；英文、日文由实现时写初稿（规格第 14 节把措辞和翻译留给实现者）。字体先靠系统字体兜底显示中日文，正式字体（要商用授权）以后选。
- **第 3 级和个别第 2 级按灰盒写**：视点对齐写“水渠中间稍微偏右”（灰盒对齐点 x = 860，水渠 300–1300）；第 2 级把“篱笆、屋梁和树线”改成“岸上的几段线条”；齿轮写“水车右边紧挨着的那个孔”；锯台按木板外形描述（木板可能已经被拖乱，不能按托盘位置说）；节疤照 3b 的约定写“拨盘转 9 格，再按中心的节疤芯”。锯木坊 5 定了正式构图后再按画面改。

## Global Constraints

- Godot 路径：本机 `/Users/zhangjianchang/PROJECT/_tools/Godot.app/Contents/MacOS/Godot`（下文记作 `$GODOT`）。测试命令：`GODOT=$GODOT bash tools/ci/run_tests.sh`；当前基线 **289** 个测试全过。单个文件：`"$GODOT" --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/<path>.gd -gexit`。
- 新增 `class_name` 后先跑 `"$GODOT" --headless --path . --import`；新脚本的 `.uid` 文件一起提交。
- GDScript 全部静态类型；GUT 测试函数写 `-> void`；`before_each` 第一行 `GameState.reset()`。用到 `tr()` 的测试在 `before_all` 里 `TextTable.install()`，`before_each` 里 `TranslationServer.set_locale("zh_CN")`，`after_all` 里把语言设回原来的。
- 屏幕 1920×1080（画布 1920×1200 的 y 60–1140）；界面层用 `CanvasLayer`，`SolveCue` 在第 5 层，`HintPanel` 在第 **6** 层。灰盒里不用线索红。
- 状态标记（本计划新增）：`hint.<谜题 id>.level`（int 0–3，已揭开的提示级数，不含“去哪儿”那句）。谜题 id：`sluice`、`view`、`gears`、`bench`、`knot`。提示标记永远不以 `.solved` 结尾。
- 五道谜（`data/puzzles/<id>.tres`，按这个顺序挂在 `HintService.puzzles` 上）：

  | id | frame | solved_flag | requires | optional |
  |---|---|---|---|---|
  | `sluice` | `f_sluice` | `sawmill.sluice.solved` | — | 否 |
  | `view` | `f_mill` | `sawmill.view.solved` | `sawmill.sluice.solved` | 否 |
  | `gears` | `f_gears` | `sawmill.gears.solved` | `sawmill.view.solved` | 否 |
  | `bench` | `f_bench` | `sawmill.bench.solved` | `sawmill.gears.solved` | 否 |
  | `knot` | `f_knot` | `sawmill.knot.solved` | `sawmill.bench.solved` | 是 |

- 文本键：`hint.<id>.where`、`hint.<id>.1`、`hint.<id>.2`、`hint.<id>.3`，加上 `ui.hint.button`、`ui.hint.more`、`ui.hint.none`，共 23 个。中文定稿：

  | 键 | 中文 |
  |---|---|
  | `ui.hint.button` | 提示 |
  | `ui.hint.more` | 再提示一点 |
  | `ui.hint.none` | 现在没有要解的谜了。到处看看吧。 |
  | `hint.sluice.where` | 锯木坊上游的水闸，好像能动一动。 |
  | `hint.sluice.1` | 看看闸门那一侧挂的石头：它有多重，挂得多远？ |
  | `hint.sluice.2` | 石头的刻痕是重量，槽的刻痕是距离。两边“重量 × 距离”相等，闸门就停在刚好的高度。 |
  | `hint.sluice.3` | 1 道的放最远的槽，2 道的放最近的槽，3 道的放第二个槽。 |
  | `hint.view.where` | 水流进水渠了。去锯木坊外面的河岸看看。 |
  | `hint.view.1` | 水渠里的倒影好像少了什么。拖动岸边的小船，看看景物怎么动。 |
  | `hint.view.2` | 远近不同的东西移动的幅度不一样。找一个位置，让岸上的几段线条在水里连成一个完整的图形。 |
  | `hint.view.3` | 把船拖到水渠中间稍微偏右的地方。 |
  | `hint.gears.where` | 锯木坊墙上的齿轮箱打开了。 |
  | `hint.gears.1` | 回到河岸，看看水渠里那个符号：水车和锯子各转几圈？往哪边转？ |
  | `hint.gears.2` | 锯子转多快，只看锯子上的齿轮和水车上的齿轮差几倍；中间的齿轮只决定方向，每多一个，方向就反一次。 |
  | `hint.gears.3` | 锯子上装 12 齿的齿轮，水车右边紧挨着的那个孔装 16 齿的。 |
  | `hint.bench.where` | 锯子把原木锯开了。去锯台看看。 |
  | `hint.bench.1` | 木板的端面上有年轮。拼回去的时候，年轮应该是一圈圈连着的。 |
  | `hint.bench.2` | 先找带树皮的两块，它们在最外面；中间那块的年轮最小、最圆。 |
  | `hint.bench.3` | 能看到年轮圆心的那块放正中间，另外两块平边的放在它两边，两块半月形的放最外面、弧边朝外。哪块的年轮接不上，就把它转半圈。 |
  | `hint.knot.where` | 原木端面下方有个节疤，好像能放大进去。 |
  | `hint.knot.1` | 原木上的年轮有宽有窄。河岸上有没有什么东西，也记着哪年水多、哪年水少？ |
  | `hint.knot.2` | 石头上水位线的高低，和年轮的宽窄是同一串。对上以后，带记号的那一年是原木的第几圈？ |
  | `hint.knot.3` | 拨盘转 9 格，再按中心的节疤芯。 |

- 不提交、不暂存 `project.godot`；按路径逐个 `git add`，不要 `git add -A`。
- 提交信息结尾：`Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`。
- 分支 `game/sketchbook-framework`，就地工作；不推送。

## Review Focus

1. 点“提示”按钮或面板不会穿透到下面：外景里按钮正好压在锯台入口上（屏幕右下角），点按钮不能放大进锯台，也不能拖动下面的东西。
2. 看提示永远不改谜题状态：揭开提示只写 `hint.<id>.level`，不写任何 `.solved`，不触发 `SolveCue` 白闪；关掉重开、换画面后，已经看过的几级还在。
3. 引路发光只亮玩家此刻真能点进去的入口（隐藏的不亮）；往外走的方向按导航器实际的外层算（`nav.outer_id()`；例如从结局密道 `a_secret` 进来的 `f_c`，往外是书房 `f_a`，不是 `FrameDef` 里写的 `f_b`；从原木端面中心回到外景时栈会被截断，外层是 `f_town`）；离开画面时旧的发光要清掉，不会留在被快照或释放的入口上。
4. 面板开着时谜题被解开：面板立刻换成下一道谜（或“没有要解的谜”），不会还显示上一道的答案。
5. 全部解开以后：面板显示“现在没有要解的谜了”，“再提示一点”隐藏，按钮也不会因为卡住而闪。

---

### Task 1: 三语文本表

**Files:**
- Create: `i18n/text.csv`、`i18n/text.csv.import`、`core/text_table.gd`
- Test: `tests/unit/test_text_table.gd`

**Interfaces:**
- Produces（`class_name TextTable extends RefCounted`，全部 `static`）：
  - `const PATH := "res://i18n/text.csv"`、`const LOCALES: PackedStringArray = ["zh_CN", "en", "ja"]`
  - `func read(path: String = PATH) -> Dictionary` —— `{locale: {key: text}}`，表头第一列是 `keys`，后面三列依次是 `LOCALES`
  - `func install(path: String = PATH) -> void` —— 每种语言一个 `Translation`（`add_message`）装进 `TranslationServer`；同一路径装第二次什么都不做
- `i18n/text.csv`：表头 `keys,zh_CN,en,ja`，23 行，中文照全局约束的表；英文、日文写初稿（含 ASCII 逗号的字段加引号）。
- `i18n/text.csv.import` 只有 `[remap]` 和 `importer="keep"`（CSV 按原样导出，不生成 `.translation` 文件）。

- [ ] **Step 1: 写测试**
  - `test_header_and_locales`：`read()` 的键正好是三种语言。
  - `test_every_key_in_every_language`：键正好是全局约束列出的 23 个、没有重复；每种语言每个键都是非空文字，且不等于键本身。
  - `test_chinese_matches_plan`：抽查 `ui.hint.button == "提示"`、`hint.knot.3 == "拨盘转 9 格，再按中心的节疤芯。"`、`hint.view.3 == "把船拖到水渠中间稍微偏右的地方。"`。
  - `test_install_translates_and_is_idempotent`：`install()` 两次；`set_locale("zh_CN")` 时 `tr("ui.hint.more") == "再提示一点"`；`en`、`ja` 时 `tr("ui.hint.more")` 非空且不等于键；`TranslationServer.get_loaded_locales()` 里每种语言只出现一次。
  - `test_csv_exported_as_is`：`i18n/text.csv.import` 的内容含 `importer="keep"`，仓库里没有 `i18n/*.translation`。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现（`FileAccess.get_csv_line` 逐行读），跑 `--import`**
- [ ] **Step 4: 跑这个文件和完整测试，全过**
- [ ] **Step 5: 提交** `feat(i18n): three-language text table read straight from CSV`

### Task 2: 谜题定义、引路和 `HintService`

**Files:**
- Create: `core/puzzle_def.gd`、`core/hint_route.gd`、`core/hint_service.gd`、`data/puzzles/sluice.tres`、`view.tres`、`gears.tres`、`bench.tres`、`knot.tres`
- Test: `tests/unit/test_puzzle_defs.gd`、`tests/unit/test_hint_route.gd`、`tests/integration/test_hint_service.gd`

**Interfaces:**
- Consumes: Task 1 的 `TextTable.read()`；`WorldGraph`、`FrameDef`（`outer`、`outer_when`、`portals`）、`PortalDef`（`visible_when`、`enabled_when`）、`ZoomNavigator.current_id()` / `outer_id()`。
- Produces:
  - `class_name PuzzleDef extends Resource`：`@export var id: StringName`、`frame: StringName`、`solved_flag: StringName`、`requires: Array[StringName]`、`optional: bool`、`where_key: String`、`hint_keys: PackedStringArray`（3 个）；`func is_active() -> bool`（前置都满足且没解开）、`func level_flag() -> StringName`（`hint.<id>.level`）、`func revealed() -> int`（标记值夹到 0–3）、`func reveal_next() -> int`（加一，最多 3，返回新值）。
  - `class_name HintRoute extends RefCounted`：`const OUT := &"<out>"`；`static func first_step(graph: WorldGraph, from: StringName, to: StringName, from_outer: StringName) -> StringName`。广度优先：每个画面的边先按 `portals` 顺序走“能进的入口”（`visible_when` 和 `enabled_when` 都满足，同 `ZoomNavigator._is_available`），再走往外的边。起点往外的边用 `from_outer`（空串表示不能往外），其他画面用 `FrameDef.outer`（非空且 `outer_when` 都满足）。返回第一步：入口 id，或 `OUT`；`from == to` 或到不了时返回 `&""`。
  - `class_name HintService extends Node`：`@export var graph: WorldGraph`、`@export var nav: ZoomNavigator`、`@export var puzzles: Array[PuzzleDef]`；`func active() -> Array[PuzzleDef]`（按列表顺序）；`func current() -> PuzzleDef`（没有时为 null：先找所在画面就是当前画面的，再找第一个非 optional 的，再找第一个）；`func step_toward(p: PuzzleDef) -> StringName`（= `HintRoute.first_step(graph, nav.current_id(), p.frame, nav.outer_id())`）。

- [ ] **Step 1: 写测试**
  - `test_puzzle_defs.gd`：
    - `test_five_puzzles_match_table`：五个文件逐项等于全局约束的表；`where_key`、`hint_keys` 是 `hint.<id>.where` / `.1` / `.2` / `.3`；每个 `frame` 在 `world_graph.tres` 里；每个 `solved_flag` 和 `requires` 都等于 `GameFlags` 里的常量。
    - `test_hint_keys_in_text_table`：每个键在 `TextTable.read()` 的三种语言里都有。
    - `test_reveal_counts_up_to_three`：`reveal_next()` 五次依次返回 1、2、3、3、3；`revealed()` 为 3；`level_flag()` 不以 `.solved` 结尾；揭开前后 `solved_flag` 都是假。
  - `test_hint_route.gd`（真的 `world_graph.tres`；需要的标记先设好）：
    - `f_a` → `f_sluice`（`from_outer` 空）：`a_to_b`；`f_town` → `f_sluice`（`f_a`）：`town_to_mill`；`f_mill` → `f_sluice`（`f_town`）：`mill_to_sluice`。
    - `f_sluice` → `f_mill`（`f_mill`）：`OUT`；`f_mill` → `f_mill`：`&""`。
    - `f_mill` → `f_gears`：`view.solved` 没设时 `&""`（隐藏的入口不走）；设了以后 `mill_to_gears`。
    - 设好 `gears.solved`、`bench.solved`：`f_mill` → `f_knot` 在 `from_outer = f_logend` 时是 `OUT`（往外回原木截面再进节疤，2 步），在 `from_outer = f_town` 时是 `mill_to_bench`。
    - `f_logend` → `f_sluice`（`f_bench`）：`logend_to_mill`（走闭环入口比一路缩出去近）。
  - `test_hint_service.gd`（同 `test_sawmill_route.gd` 的写法，自己建 `ZoomNavigator` 和 `HintService`，挂五个资源）：
    - `test_current_follows_flags`：什么都没解开时是 `sluice`；依次设各道谜的 `solved_flag`，依次是 `view`、`gears`、`bench`、`knot`；全解开后是 null，`active()` 为空。
    - `test_current_prefers_puzzle_here`：五道谜里不会有两道同时 active，所以用测试里现造的两个 `PuzzleDef`：A（`frame = f_mill`）、B（`frame = f_sluice`，`optional = true`），都没有前置；`puzzles = [A, B]`。在 `f_sluice` 时 `current()` 是 B，在 `f_town` 时是 A（第一个非 optional）；把 A 的 `solved_flag` 设上后，在 `f_town` 时是 B。
    - `test_step_toward_after_the_small_loop`：四道主线谜的 `solved_flag` 都设好，从 `f_a` 走到 `f_mill` 再到 `f_bench`、`f_logend`，再走 `logend_to_mill` 回到外景。进入导航栈上已有的画面会截断栈，所以这时 `outer_id() == &"f_town"`，`step_toward(knot)` 是 `mill_to_bench`；`zoom_out` 到 `f_town` 后是 `town_to_mill`。
    - `test_step_toward_uses_nav_outer`：设 `ENDING_REACHED`，从 `f_a` 走 `a_secret` 进 `f_c`；`outer_id() == &"f_a"`（`f_c.tres` 里的 `outer` 是 `f_b`）。用一个现造的 `PuzzleDef`（`frame = f_b`）：`step_toward` 是 `c_to_a`（按实际外层 `f_a` 算，往外和走 `c_to_a` 都先到 `f_a`，再经 `a_to_b`、`town_to_b` 共 3 步，入口优先；如果错用了 `FrameDef.outer`，一步就到 `f_b`，会得到 `OUT`）。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现，建五个资源，跑 `--import`**
- [ ] **Step 4: 跑这几个文件和完整测试，全过**
- [ ] **Step 5: 提交** `feat(hints): puzzle definitions, route finding and the hint service`

### Task 3: 提示按钮和面板

**Files:**
- Create: `ui/hint_panel.gd`
- Modify: `main.tscn`（加 `HintService`、`HintPanel`）、`main.gd`（`_ready` 第一行 `TextTable.install()`）
- Test: `tests/integration/test_hint_panel.gd`、`tests/integration/test_sawmill_route.gd`（加主场景接线测试）

**Interfaces:**
- Consumes: Task 1 的 `TextTable`；Task 2 的 `PuzzleDef`、`HintService`。
- Produces（`class_name HintPanel extends CanvasLayer`，`layer = 6`）：
  - `@export var service: HintService`、`@export var nav: ZoomNavigator`
  - `func is_open() -> bool`、`func open() -> void`、`func close() -> void`、`func toggle() -> void`、`func more() -> void`
  - `func shown_lines() -> PackedStringArray` —— 面板里当前显示的文字（已经 `tr` 过），从上到下
  - `func hint_button() -> Button`、`func more_button() -> Button`
- 布局（灰盒）：`hint_button` 锚在右下角，离右边、下边各 24，最小尺寸 160×64，文字 `tr("ui.hint.button")`。面板是一个 `PanelContainer`，右对齐在按钮正上方（间隔 16），宽 760，深色半透明底、暖白字；里面一列自动换行的 `Label`，最下面是 `more_button`（`tr("ui.hint.more")`）。按钮和面板 `mouse_filter = STOP`，`Label` 为 `IGNORE`。
- 行为：
  - `open()`：`p = service.current()`。没有时只显示 `ui.hint.none`，`more_button` 隐藏。有时：当前画面不是 `p.frame` 就先显示 `p.where_key`；当前画面就是 `p.frame` 且 `p.revealed() == 0` 时先 `p.reveal_next()`；然后显示前 `p.revealed()` 级提示；`revealed() < 3` 时 `more_button` 可见。
  - `more()`：`p.reveal_next()`，重排内容。`more_button.pressed` 接 `more()`，`hint_button.pressed` 接 `toggle()`。
  - 面板开着时，`GameState.flag_changed`（`hint.` 开头的除外，那是自己写的）和 `nav.transition_finished` 都让它按上面的规则重排（谜题解开就换下一道）。
  - `_unhandled_input`：H 键按下（不算连发）时 `toggle()` 并吞掉事件。

- [ ] **Step 1: 写测试**（`test_hint_panel.gd` 实例化 `main.tscn` 加进树，取 `ZoomNavigator`、`HintService`、`HintPanel`；用 `zoom_in(id, true)` / `zoom_out(true)` 走路。测试要的 `solved` 标记一律在实例化主场景**之前**设好，否则 `SolveCue` 会因为设标记而白闪、亮边缘，把测试要看的东西盖掉）
  - `test_open_elsewhere_shows_where_only`：在 `f_a` 打开：`shown_lines() == [tr("hint.sluice.where")]`，`sluice` 的 `revealed() == 0`，`more_button` 可见。
  - `test_open_in_puzzle_frame_gives_first_level`：走到 `f_sluice` 打开：`shown_lines() == [tr("hint.sluice.1")]`，`revealed() == 1`。
  - `test_more_reveals_up_to_three`：在 `f_sluice` 打开后 `more()` 四次：三级提示依次都在，`more_button` 隐藏，`revealed() == 3`。
  - `test_levels_survive_close_and_leaving`：在 `f_sluice` 揭开到 2 级，关掉，`zoom_out` 再 `zoom_in(mill_to_sluice)`，打开：显示 1、2 两级。
  - `test_revealing_never_solves_or_flashes`：在 `f_sluice` 揭开到 3 级；`sawmill.sluice.solved` 仍为假；主场景的 `SolveCue.is_flashing()` 和 `is_cueing_out()` 都为假。
  - `test_solving_while_open_switches_puzzle`：在 `f_sluice` 打开到 3 级；设 `SAWMILL_SLUICE_SOLVED`；`shown_lines() == [tr("hint.view.where")]`，里面没有任何 `hint.sluice.*` 的文字。
  - `test_all_done_shows_none`：五个 `solved_flag` 全设；打开：`shown_lines() == [tr("ui.hint.none")]`，`more_button` 隐藏。
  - `test_h_key_toggles`：推 H 键按下：打开；再推一次：关上。
  - `test_button_click_does_not_reach_the_portal`：设好 `view.solved`、`gears.solved`，走到 `f_mill`；`c = hint_button().get_global_rect().get_center()`；先确认 `nav.portal_at_screen(c) == &"mill_to_bench"`；在 `c` 推一次左键按下和松开；面板打开，当前画面仍是 `f_mill`，没有开始过渡（`is_transitioning()` 为假）。
  - `test_sawmill_route.gd` 加 `test_main_scene_wires_hints`：`main.tscn` 里 `HintService.puzzles` 的 id 依次是 `[sluice, view, gears, bench, knot]`，`graph` 是 `world_graph.tres`；`HintPanel.service`、`HintPanel.nav` 接的是主场景里那两个节点。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现，改主场景，跑 `--import`**
- [ ] **Step 4: 跑这几个文件和完整测试，全过**
- [ ] **Step 5: 提交** `feat(hints): hint button and panel that reveal three levels`

### Task 4: 引路发光、卡住提醒、截图、文档

**Files:**
- Modify: `zoom/zoom_portal.gd`、`ui/solve_cue.gd`、`ui/hint_panel.gd`、`main.tscn`（`HintPanel.cue` 接 `SolveCue`）、`tools/capture_art.gd`
- Modify: `docs/HANDOFF.md`、`docs/superpowers/specs/2026-12-10-sawmill-region-design.md`
- Test: `tests/integration/test_hint_panel.gd`、`tests/unit/test_zoom_portal.gd`（没有就新建）

**Interfaces:**
- Consumes: Task 2 的 `HintService.step_toward`、`HintRoute.OUT`；Task 3 的 `HintPanel`。
- Produces:
  - `ZoomPortal`：`func set_hint_glow(on: bool) -> void`、`func has_hint_glow() -> bool`。亮着时在 `rect.grow(46)` 外画一圈 12 宽的暖黄描边（颜色、明暗脉动同 `NewMark`），只在亮着时 `_process`。
  - `SolveCue`：`func cue_out() -> void` —— 和解开时一样亮“往外走”的屏幕边缘，但不白闪；`_cue_frame` 记成当前画面，离开就自动消失（现有规则）。
  - `HintPanel`：`@export var cue: SolveCue`；`const STUCK_SEC := 300.0`；`@export var pulse_when_stuck: bool = true`；`func guiding() -> StringName`（正在引路去的谜题 id，没有时 `&""`）；`func is_pulsing() -> bool`。
- 引路：`open()` 显示了“去哪儿”那句时开始引路去 `p`。引路时：`step = service.step_toward(p)`；是入口 id 就让当前画面的这个 `ZoomPortal` 发光（记住这个节点）；是 `OUT` 就 `cue.cue_out()`；`&""` 就不亮。`nav.transition_started` 时清掉记住的入口发光；`nav.transition_finished` 时：到了 `p.frame`，或 `p` 已经不是 `service.current()`，就停止引路；否则重新算一步、重新亮。引路和面板开关无关。
- 卡住提醒：`_process` 里，`service.current()` 的 id 变了或面板开着时计时归零；否则累加。`pulse_when_stuck` 为真且计时到 `STUCK_SEC` 时按钮开始脉动（`modulate` 明暗，周期约 1.6 秒），打开面板就停。没有当前谜题时不计时。

- [ ] **Step 1: 写测试**
  - `test_zoom_portal.gd` 加 `test_hint_glow_toggles`：新建 `ZoomPortal` 加进树，`set_hint_glow(true)` 后 `has_hint_glow()` 为真、在处理；`false` 后为假、不处理。
  - `test_hint_panel.gd`：
    - `test_guidance_lights_each_step_to_the_sluice`：在 `f_a` 打开：`a_to_b` 发光，`guiding() == &"sluice"`。`zoom_in(a_to_b)`：`f_town` 的 `town_to_mill` 发光。再进 `f_mill`：`mill_to_sluice` 发光，`town_to_mill` 那个节点（如果还有效）不再发光。进 `f_sluice`：`guiding() == &""`，当前画面没有发光的入口。
    - `test_guidance_out_uses_the_edge_cue`：`sluice.solved` 预先设好，走到 `f_sluice`，打开之前 `cue.is_cueing_out()` 为假；打开后为真，`SolveCue.is_flashing()` 为假；`zoom_out` 到 `f_mill` 后 `guiding() == &""`。
    - `test_leaving_another_way_clears_the_glow`：在 `f_town` 打开（`town_to_mill` 发光）；改走 `town_to_b`：离开后那个入口节点不再发光；在 `f_b` 里下一步是往外，`cue.is_cueing_out()` 为真。
    - `test_guidance_follows_the_real_outer`：四道主线谜的 `solved_flag` 预先设好，从 `f_a` 走到 `f_logend` 再 `logend_to_mill` 回到外景（栈被截断，外层是 `f_town`）；打开（当前谜是 `knot`）：`mill_to_bench` 发光，`cue.is_cueing_out()` 为假；`zoom_out` 到 `f_town` 后 `town_to_mill` 发光。
    - `test_stuck_pulse`：在 `f_sluice`，面板关着：`_process(299.0)` 后不脉动，再 `_process(2.0)` 后脉动；`open()` 后不脉动，关上再 `_process(299.0)` 仍不脉动；`pulse_when_stuck = false` 时 `_process(400.0)` 也不脉动；设 `sluice.solved` 后计时重新开始。
    - `test_no_pulse_when_all_done`：五个 `solved_flag` 全设，`_process(1000.0)` 后不脉动。
- [ ] **Step 2: 跑，确认失败**
- [ ] **Step 3: 实现，跑 `--import`**
- [ ] **Step 4: 跑这几个文件和完整测试，全过**
- [ ] **Step 5: 截图工具加 `--open-hint`**：画面稳定后、截图前调用主场景 `HintPanel.open()`。真窗口截图（揭开的级数用 `--set=hint.<id>.level=N` 预设）：
  - `... -- f_a --open-hint` → 改名 `docs/art/captures/hint_study_where.png`
  - `... -- f_sluice --open-hint --set=hint.sluice.level=3` → 改名 `hint_sluice_three_levels.png`
  - `... -- f_mill --open-hint --set=sawmill.sluice.solved=true --set=sawmill.view.solved=true --set=sawmill.view.boat=28 --set=sawmill.gears.solved=true` → 改名 `hint_mill_to_bench.png`
  - 删掉 `*_mid.png`。用 Read 看：中文正常显示（没有方块）；书房那张 `a_to_b` 外面有暖黄描边、面板只有一句“去哪儿”；水闸那张三级提示都在、没有“再提示一点”；外景那张 `mill_to_bench` 在发光、面板和按钮不挡住发光的入口外框的大部分。
- [ ] **Step 6: 更新文档**
  - `docs/HANDOFF.md`：第 1 节截图说明加 `--open-hint` 和 `hint.<id>.level`；第 4 节加“锯木坊 4（提示，灰盒）”一段（`TextTable` 和 CSV 按原样导出、`PuzzleDef` 的字段、`HintRoute` 的走法、`HintPanel` 的打开规则、引路发光、卡住 5 分钟、英日文是初稿、第 3 级按灰盒写的几条、字体靠系统兜底）；第 5 节下一步改成锯木坊 5；第 6 节删掉锯木坊 4 那一行；更新测试基线数和文档地图里这份计划的状态。
  - 规格第 8 节开头那段（“三级提示的文字走本地化文本表……”）后面加一段“锯木坊 4 实际做法（日期补记）”：作者审计划时同意的取舍（本计划开头那几条），最终文字以 `i18n/text.csv` 为准；各谜里的提示初稿原文保留不改。
- [ ] **Step 7: 提交** `feat(hints): guide the way with portal glow, nudge when stuck, and docs`
