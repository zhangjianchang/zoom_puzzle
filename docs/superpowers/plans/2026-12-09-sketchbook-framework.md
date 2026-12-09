# 画册上色与书房闭环（框架部分）Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 做出游戏设计文档里新引入、又不依赖具体谜题和新美术的框架能力：书房在结局前缩不出去（有条件的外层 + 回弹），以及按区域“墨线 → 淡彩”的上色系统，外加上色美术的交付规则和一个能肉眼验收的演示场景。

**Architecture:** `FrameDef` 加 `outer_when` 条件，`ZoomNavigator` 在算默认外层时检查它，导航栈为空时随状态标记变化同步外层；根画面缩小时只播一段相机回弹。上色由每个画面里的 `Wash` 节点（`WashController`）驱动：它给 `Art` 下指定的淡彩 `Sprite2D` 各挂一份 `wash.gdshader` 材质，按区域遮罩和状态标记设置每个区域的进度，标记变真时从区域原点向外“晕开”。

**Tech Stack:** Godot 4.7.2（gl_compatibility）、GDScript（全部静态类型）、GUT。

**Spec:** `docs/superpowers/specs/2026-12-09-game-design-sketchbook-village-design.md`（第 5、8、9、11 节）。上位：`docs/技术方案.md`、`docs/art/art-direction.md`。

**不在本计划内（后续各自出计划）：** 通用谜题组件（技术方案 7.2，含 `Draggable` 碎片旋转）；风车区域的逐区谜题设计；村庄全景和风车区域的美术；`a_to_b` 改指向村庄全景（要等全景画面存在）；提示、存档、背包；“减少动态效果”选项；上色时的动画和音效（风车转、水流动）；按真实淡彩层重新核算显存和网页 Demo 的 120 MB 预算（要等全景、风车区域的美术出来）。

## Global Constraints

- 从 `art/a2-ink-wash` 当前 HEAD 新建分支 `game/sketchbook-framework`，所有提交都在这个分支上，不 push、不合并。提交信息末尾加 `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`。工作区里已有的 `project.godot` 改动不是本计划的，不要提交它。
- GDScript 全部写静态类型；GUT 测试函数写 `-> void`；碰到 GameState 的测试在 `before_each` 里先 `GameState.reset()`。
- 测试命令：`GODOT=/Users/zhangjianchang/项目/aistudio/_tools/Godot.app/Contents/MacOS/Godot bash tools/ci/run_tests.sh`。基线是 **128 个测试全部通过**。
- 逻辑画布 1920×1200（`ZoomConst.FRAME_SIZE`）；美术图按 2 倍交付，即 3840×2400（`ArtPaths.SIZE`）。
- 状态标记命名 `<范围>.<对象>.<状态>`；值只用 bool、int、String。
- 结局标记：`game.ending.reached`（常量 `GameFlags.ENDING_REACHED`）。
- 禁止 `CanvasModulate`；画面内禁止 `clip_children`。
- 不改现有节点路径：`Art/Back`、`Art/Front`（z_index 1）、`Interactables/*`、`Portals/*`。

## Review Focus

1. **画面被放回池里时标记变了**（LiveWindow 复用实例：先摘下，之后再挂回树上）：挂回来时应直接显示最终上色状态，而不是停在旧状态或重新晕一遍。→ Task 3 的 `test_reenter_after_detached_change_is_final`。
2. **快照里的画面**是一份刚实例化的新画面：标记已经为真时，必须一出生就是满色，不能有晕开过程。→ Task 3 的 `test_initial_state_follows_flags`。
3. **标记被改回 false**（调试面板、F3 开关）：颜色应立刻退回墨线，并停掉正在进行的晕开。→ Task 3 的 `test_flag_off_snaps_to_zero_and_stops_spread`。
4. **在书房连续滚轮或连点右键**：回弹不能叠加、不能让相机漂移，最后必须精确回到 zoom 1；回弹中点入口要能正常放大。→ Task 2 的 `test_repeated_bounce_settles_at_identity`、`test_zoom_in_during_bounce`。
5. **停在书房、导航栈为空时结局标记被切换**：外层要随之出现或消失，当前画面不能被留在已释放的外层下面，也不能留下孤儿节点。→ Task 1 的 `test_outer_follows_flag_at_empty_stack`。

---

### Task 1: 有条件的外层（书房结局前缩不出去）

**Files:**
- Create: `core/game_flags.gd`
- Modify: `zoom/frame_def.gd`、`zoom/zoom_navigator.gd`（`_default_outer`、`_on_flag_changed`）、`data/frames/f_a.tres`、`main.gd`、`tools/capture_art.gd`
- Modify: `docs/art/art-direction.md`（第 6、8 节里 `debug.secret_open` 的说法）
- Test: `tests/integration/test_conditional_outer.gd`；按需修改现有集成测试的 `before_each`

**Interfaces:**
- Produces: `class_name GameFlags`，`const ENDING_REACHED := &"game.ending.reached"`；`FrameDef.outer_when: Array[StringName]`（默认空 = 无条件）。

- [ ] **Step 1: 建分支**

```bash
git switch -c game/sketchbook-framework
```

- [ ] **Step 2: 写失败的测试** `tests/integration/test_conditional_outer.gd`（用真实的 `res://data/world_graph.tres`，`before_each` 里 `GameState.reset()`，导航器建法照 `test_zoom_navigator.gd` 的 `_make_nav`）：

```gdscript
func test_start_without_ending_has_no_outer() -> void:
	_nav.start(&"f_a")
	assert_eq(_nav.outer_id(), &"")
	assert_eq(_nav.live_frame_count(), 2)  # f_a + live inner f_b
	assert_false(_nav.zoom_out(true))

func test_start_after_ending_has_outer() -> void:
	GameState.set_flag(GameFlags.ENDING_REACHED)
	_nav.start(&"f_a")
	assert_eq(_nav.outer_id(), &"f_c")
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_c")

func test_zoom_back_to_f_a_without_ending_keeps_no_outer() -> void:
	_nav.start(&"f_a")
	assert_true(_nav.zoom_in(&"a_to_b", true))
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_a")
	assert_eq(_nav.outer_id(), &"")

func test_loop_entry_keeps_outer_once_ending_set() -> void:
	_nav.start(&"f_a")
	_nav.loop_closed.connect(func() -> void: GameState.set_flag(GameFlags.ENDING_REACHED))
	assert_true(_nav.zoom_in(&"a_to_b", true))
	assert_true(_nav.zoom_in(&"b_to_c", true))
	assert_true(_nav.zoom_in(&"c_to_a", true))
	assert_eq(_nav.nav_depth(), 0)
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_c")

func test_outer_follows_flag_at_empty_stack() -> void:
	_nav.start(&"f_a")
	GameState.set_flag(GameFlags.ENDING_REACHED)
	(_nav.get(&"_win") as LiveWindow).flush_all()  # instantiates the new outer
	assert_eq(_nav.outer_id(), &"f_c")
	assert_eq(_nav.live_frame_count(), 3)
	GameState.set_flag(GameFlags.ENDING_REACHED, false)
	assert_eq(_nav.outer_id(), &"")
	assert_eq(_nav.live_frame_count(), 2)
	assert_eq(_nav.current_frame().get_parent().name, &"World")
	assert_lt(_transform_error(_nav.current_frame().global_transform), EPS)
	await wait_process_frames(1)
	assert_no_new_orphans()
```

- [ ] **Step 3: 跑测试，确认失败**

Run: 测试命令（见 Global Constraints）
Expected: `test_conditional_outer.gd` 编译失败或断言失败（`GameFlags` 不存在、`outer_id` 仍是 `f_c`）。

- [ ] **Step 4: 实现**
  - `core/game_flags.gd`：`class_name GameFlags extends RefCounted`，只放常量 `ENDING_REACHED`。
  - `FrameDef`：加 `@export var outer_when: Array[StringName] = []`，文档注释写明“条件不满足时等同于根画面”。
  - `ZoomNavigator._default_outer(frame_id)`：`def.outer` 为空**或** `not GameState.has_all(def.outer_when)` 时返回 `[]`。
  - `ZoomNavigator._on_flag_changed`：在现有 `apply([])` 之前，若 `_stack.size() == 0`，调用新的 `_sync_default_outer() -> void`：算出 `_default_outer(_win.current_id)`；和 `[_win.outer_id, _win.outer_portal]` 相同就什么都不做；不同时，若已有外层实例，按 `_ensure_outer` 里已有的写法把当前画面挂回 `World`、变换归一、释放旧外层；然后 `_win.set_outer(新条目)`。新外层由随后的 `apply` / `flush_one` 实例化。
  - `data/frames/f_a.tres`：`outer_when = Array[StringName]([&"game.ending.reached"])`；`a_secret` 的 `visible_when` 从 `debug.secret_open` 改为 `game.ending.reached`（设计文档第 9 节：通关后揭开）。
  - `main.gd`：`_on_loop_closed` 里先 `GameState.set_flag(GameFlags.ENDING_REACHED)` 再解成就；`SECRET_FLAG` 改为 `GameFlags.ENDING_REACHED`（F3 变成“切换结局标记”的调试键，注释写清楚）。
  - `tools/capture_art.gd`：`--secret` 设置的标记改为 `game.ending.reached`（它是 `-s` 脚本，按文件里的约定写字符串字面量，不引用类名）。
  - `docs/art/art-direction.md`：把说 `a_secret` 由 `debug.secret_open` 控制的地方改成 `game.ending.reached`。

- [ ] **Step 5: 跑全部测试，修现有测试**

Run: 测试命令
Expected: 新测试通过。现有集成测试里凡是依赖“从 f_a 缩小到 f_c”的（`test_zoom_navigator.gd` 的 `test_start_identity` 等、`test_scrub.gd`、`test_zoom_stress.gd`、`test_auto_tour.gd`、`test_snapshot_cache.gd` 里用真实世界图的）会失败。修法只有一种：在它们 `before_each` 的 `GameState.reset()` 之后加 `GameState.set_flag(GameFlags.ENDING_REACHED)`，不改断言。`GrayboxGraph` 不加 `outer_when`，用它的测试不受影响。之后全部通过（128 + 5）。

- [ ] **Step 6: 提交**

```bash
git add core/game_flags.gd zoom/frame_def.gd zoom/zoom_navigator.gd data/frames/f_a.tres main.gd tools/capture_art.gd docs/art/art-direction.md tests/integration
git commit -m "feat(zoom): conditional outer; the study is a root until the ending"
```

---

### Task 2: 根画面缩小时的回弹

**Files:**
- Modify: `zoom/zoom_navigator.gd`、`zoom/zoom_const.gd`
- Test: `tests/integration/test_root_bounce.gd`

**Interfaces:**
- Consumes: Task 1 的条件外层（没有结局标记时 f_a 没有外层）。
- Produces: `signal zoom_out_blocked()`；`ZoomNavigator.is_bouncing() -> bool`；`ZoomConst.BOUNCE_ZOOM := 1.015`、`ZoomConst.BOUNCE_SEC := 0.25`。

回弹是“往里轻推一下再松开”：相机 zoom 从 1 缓动到 `BOUNCE_ZOOM` 再回到 1，位置保持画布中心。往里推而不是往外拉，是因为根画面外面什么都没有，往外拉会露出画布外的黑边。

- [ ] **Step 1: 写失败的测试** `tests/integration/test_root_bounce.gd`（真实世界图，`GameState.reset()`，不设结局标记）：

```gdscript
func test_zoom_out_at_root_bounces() -> void:
	_nav.start(&"f_a")
	watch_signals(_nav)
	assert_false(_nav.zoom_out())
	assert_signal_emitted(_nav, "zoom_out_blocked")
	assert_signal_not_emitted(_nav, "transition_started")
	assert_true(_nav.is_bouncing())
	assert_false(_nav.is_transitioning())
	await wait_seconds(ZoomConst.BOUNCE_SEC * 0.5)
	assert_gt(_cam().zoom.x, 1.0)
	await wait_seconds(ZoomConst.BOUNCE_SEC)
	assert_false(_nav.is_bouncing())
	assert_eq(_cam().zoom, Vector2.ONE)
	assert_eq(_cam().position, ZoomConst.FRAME_SIZE * 0.5)

func test_scrub_out_at_root_bounces() -> void:
	_nav.start(&"f_a")
	watch_signals(_nav)
	assert_false(_nav.begin_scrub_out())
	assert_signal_emitted(_nav, "zoom_out_blocked")

func test_repeated_bounce_settles_at_identity() -> void:
	_nav.start(&"f_a")
	for i: int in range(5):
		_nav.zoom_out()
		await wait_process_frames(2)
	await wait_seconds(ZoomConst.BOUNCE_SEC * 2.0)
	assert_false(_nav.is_bouncing())
	assert_eq(_cam().zoom, Vector2.ONE)

func test_zoom_in_during_bounce() -> void:
	_nav.start(&"f_a")
	_nav.zoom_out()
	assert_true(_nav.zoom_in(&"a_to_b"))
	assert_false(_nav.is_bouncing())
	await wait_for_signal(_nav.transition_finished, 3.0)
	assert_eq(_nav.current_id(), &"f_b")
	assert_eq(_cam().zoom, Vector2.ONE)

func test_no_bounce_while_transitioning() -> void:
	_nav.start(&"f_a")
	assert_true(_nav.zoom_in(&"a_to_b"))
	watch_signals(_nav)
	assert_false(_nav.zoom_out())
	assert_signal_not_emitted(_nav, "zoom_out_blocked")
```

（`_cam()` 返回 `_nav.get_node(^"Camera2D") as Camera2D`。）

- [ ] **Step 2: 跑测试，确认失败**

Run: 测试命令
Expected: `zoom_out_blocked` / `is_bouncing` 不存在，编译失败。

- [ ] **Step 3: 实现**
  - `ZoomConst` 加上面两个常量。
  - `ZoomNavigator`：加 `signal zoom_out_blocked()`、`var _bounce: Tween = null`、`func is_bouncing() -> bool`。
  - `zoom_out()` 和 `begin_scrub_out()`：在已有的 `_transitioning` / `_win.current == null` 检查通过之后，`_reroot_out()` 返回 null 时调用 `_play_bounce() -> void` 再返回 false。
  - `_play_bounce()`：总是先发 `zoom_out_blocked`；已经在回弹（`_bounce` 有效且在跑）时不重开；否则用 `create_tween()` 把相机 zoom 从 1 缓动到 `BOUNCE_ZOOM`（前半，`TRANS_SINE`、`EASE_OUT`）再回到 1（后半，`EASE_IN`），结束时 `_reset_camera()` 并清空 `_bounce`。不碰 `_transitioning`，不发 `transition_started/finished`，不暂停快照缓存。
  - `_begin()` 开头：若在回弹，`kill()` 它并 `_reset_camera()`；`_clear_all()` 同样处理。

- [ ] **Step 4: 跑全部测试**

Run: 测试命令
Expected: 全部通过（Task 1 之后的数量 + 5）。

- [ ] **Step 5: 手动看一眼**

Run: `"$GODOT" --path .`（真实窗口），在书房点右键、向下滚轮几次。
Expected: 画面轻轻往里一推再弹回，没有黑边、没有残留缩放；之后点墙上的画能正常放大。

- [ ] **Step 6: 提交**

```bash
git add zoom/zoom_navigator.gd zoom/zoom_const.gd tests/integration/test_root_bounce.gd
git commit -m "feat(zoom): bounce instead of zooming out of a root frame"
```

---

### Task 3: 上色系统（WashController + 着色器）

**Files:**
- Create: `zoom/wash/wash.gdshader`、`zoom/wash/wash_region.gd`、`zoom/wash/wash_controller.gd`
- Test: `tests/unit/test_wash_controller.gd`

**Interfaces:**
- Produces:
  - `class_name WashRegion extends Resource`：`@export var index: int`（1–7，对应遮罩值 `index * 32`）、`@export var flag: StringName`、`@export var origin: Vector2`（画面逻辑坐标，晕开的起点）。
  - `class_name WashController extends Node`，在画面场景里固定放在 `Frame/Wash`：
    - `const MAX_REGIONS := 8`（下标 0 不用，可用 1–7）；`const MASK_STEP := 32`
    - `@export var mask: Texture2D`、`@export var regions: Array[WashRegion]`、`@export var layers: Array[NodePath]`（指向 `Art` 下的淡彩 `Sprite2D`，相对 `Wash` 节点）、`@export var spread_sec: float = 1.5`
    - `func progress_of(index: int) -> float`
    - `func layer_material(i: int) -> ShaderMaterial`
    - `func validate() -> PackedStringArray`
  - 着色器参数名：`region_mask`、`progress`（float[8]）、`origins`（vec2[8]，画面 UV 0–1）、`feather`、`jitter`。

**遮罩约定**：遮罩是一张 16:10 的小图，R 通道 = `区域下标 × 32`（0、32 … 224）。R = 0 的像素不属于任何区域，那里的淡彩**一直显示**（给谜题部件这类“墨线世界里本来就有颜色”的东西用，对应设计文档第 5 节）。属于某区域的像素按该区域进度显示。遮罩没有对应 `WashRegion` 的下标，进度恒为 0（不显示）。

- [ ] **Step 1: 写失败的测试** `tests/unit/test_wash_controller.gd`。辅助函数 `_make_frame(spread := 0.2) -> Node2D`：建 `Node2D` → `Art/Back`、`Art/BackWash`、`Art/FrontWash`（都是 `Sprite2D`，贴一张 16×10 的 `ImageTexture`）→ `Wash`（`WashController`，`mask` 为 16×10 `ImageTexture`，`layers = [^"../Art/BackWash", ^"../Art/FrontWash"]`，两个区域：下标 1 标记 `t.r1` 原点 `Vector2(960, 600)`；下标 2 标记 `t.r2` 原点 `Vector2(0, 0)`）。`before_each` 里 `GameState.reset()`。

```gdscript
func test_initial_state_follows_flags() -> void:
	GameState.set_flag(&"t.r1")
	var f := _make_frame()
	add_child_autofree(f)
	var w := f.get_node(^"Wash") as WashController
	assert_eq(w.progress_of(1), 1.0)
	assert_eq(w.progress_of(2), 0.0)
	assert_eq((w.layer_material(0).get_shader_parameter(&"progress") as PackedFloat32Array)[1], 1.0)

func test_flag_on_spreads_over_time() -> void:
	var f := _make_frame(0.2)
	add_child_autofree(f)
	var w := f.get_node(^"Wash") as WashController
	GameState.set_flag(&"t.r1")
	assert_lt(w.progress_of(1), 1.0)
	await wait_seconds(0.35)
	assert_eq(w.progress_of(1), 1.0)

func test_flag_off_snaps_to_zero_and_stops_spread() -> void:
	var f := _make_frame(0.5)
	add_child_autofree(f)
	var w := f.get_node(^"Wash") as WashController
	GameState.set_flag(&"t.r1")
	await wait_seconds(0.1)
	GameState.set_flag(&"t.r1", false)
	assert_eq(w.progress_of(1), 0.0)
	await wait_seconds(0.6)
	assert_eq(w.progress_of(1), 0.0)

func test_reenter_after_detached_change_is_final() -> void:
	var f := _make_frame()
	add_child_autofree(f)
	var w := f.get_node(^"Wash") as WashController
	remove_child(f)
	GameState.set_flag(&"t.r1")
	add_child(f)
	assert_eq(w.progress_of(1), 1.0)

func test_each_layer_gets_own_material() -> void:
	var f := _make_frame()
	add_child_autofree(f)
	var w := f.get_node(^"Wash") as WashController
	var a := w.layer_material(0)
	var b := w.layer_material(1)
	assert_ne(a, b)
	assert_eq(a.shader, preload("res://zoom/wash/wash.gdshader"))
	assert_eq((f.get_node(^"Art/BackWash") as Sprite2D).material, a)
	assert_eq(a.get_shader_parameter(&"region_mask"), w.mask)

func test_origins_are_frame_uv() -> void:
	var f := _make_frame()
	add_child_autofree(f)
	var o := (f.get_node(^"Wash") as WashController).layer_material(0).get_shader_parameter(&"origins") as PackedVector2Array
	assert_eq(o.size(), WashController.MAX_REGIONS)
	assert_eq(o[1], Vector2(0.5, 0.5))

func test_validate() -> void:
	var f := _make_frame()
	var w := f.get_node(^"Wash") as WashController
	assert_eq(w.validate(), PackedStringArray())
	# then, one at a time on fresh frames, each gives exactly one error:
	# index 0; index 8; two regions with index 1; empty flag; a layer path that is not a Sprite2D; mask null
	f.free()
```

（`test_validate` 的六种坏情况各写成一个 `assert_eq(w.validate().size(), 1)`。）

- [ ] **Step 2: 跑测试，确认失败**

Run: 测试命令
Expected: `WashController` 不存在，编译失败。

- [ ] **Step 3: 写着色器** `zoom/wash/wash.gdshader`（这是测试定不下来的算法，按这个写）：

```glsl
shader_type canvas_item;

uniform sampler2D region_mask : filter_nearest, hint_default_black;
uniform float progress[8];
uniform vec2 origins[8];
uniform float feather = 0.08;
uniform float jitter = 0.06;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	int idx = int(round(texture(region_mask, UV).r * 255.0 / 32.0));
	float reveal = 1.0;
	if (idx > 0 && idx < 8) {
		float p = progress[idx];
		vec2 aspect = vec2(1.6, 1.0);
		float d = distance(UV * aspect, origins[idx] * aspect) / length(aspect);
		float n = (vnoise(UV * aspect * 12.0) + 0.5 * vnoise(UV * aspect * 31.0)) / 1.5;
		float front = p * (1.0 + feather + jitter);
		reveal = 1.0 - smoothstep(front - feather, front, d + n * jitter);
		reveal = p >= 1.0 ? 1.0 : (p <= 0.0 ? 0.0 : reveal);
	}
	COLOR = vec4(c.rgb, c.a * reveal);
}
```

- [ ] **Step 4: 实现 `WashRegion` 和 `WashController`**
  - `_ready()`：给 `layers` 里每个 `Sprite2D` 新建一份 `ShaderMaterial`（`shader = preload(wash.gdshader)`，`region_mask = mask`），赋给 `material`；然后按当前标记**直接**设好进度（不晕开）。`validate()` 有错时 `push_error` 每一条。
  - `_enter_tree()`：连接 `GameState.flag_changed`；材质已建好时，按当前标记直接设好进度（覆盖 Review Focus 1）。
  - `_exit_tree()`：断开信号；停掉所有进行中的晕开，并把这些区域直接设成它们的目标值。
  - 标记变真：从当前进度用 `create_tween().tween_method(...)` 走到 1，时长 `spread_sec * (1 - 当前进度)`，`TRANS_SINE`、`EASE_OUT`；变假：停掉该区域的 tween，进度直接设 0。
  - 每次进度变化都把整组 `progress`（`PackedFloat32Array`，长度 8）写进每个层的材质；`origins`（`PackedVector2Array`，长度 8，`origin / ZoomConst.FRAME_SIZE`）在 `_ready` 写一次。
  - 淡彩层必须铺满画布（和 `Art/Back` 一样 `centered = false`、`scale = (0.5, 0.5)`），这样精灵 UV 就是画面 UV。

- [ ] **Step 5: 跑全部测试**

Run: 测试命令
Expected: 全部通过（Task 2 之后的数量 + 7）。

- [ ] **Step 6: 提交**

```bash
git add zoom/wash tests/unit/test_wash_controller.gd
git commit -m "feat(wash): region-based ink-to-wash colouring driven by flags"
```

---

### Task 4: 上色美术的交付规则（ArtCheck + 美术规范）

**Files:**
- Modify: `zoom/art_paths.gd`、`zoom/art_check.gd`、`tests/unit/test_art_check.gd`、`tests/unit/test_frame_art.gd`、`docs/art/art-direction.md`

**Interfaces:**
- Consumes: Task 3 的遮罩约定（R = 下标 × 32，下标 0–7）。
- Produces:
  - `ArtPaths.back_wash_path(id) -> String` = `res://frames/<id>/art/<id>_back_wash.png`；`front_wash_path(id)` = `…_front_wash.png`；`wash_mask_path(id)` = `…_wash_mask.png`。
  - `ArtCheck.check_wash_mask(img: Image) -> PackedStringArray`：宽高比和 16:10 相差不超过 `ZoomConst.ASPECT_TOL`；每个像素的 R（0–255 整数）是 32 的倍数且 ≤ 224。
  - `ArtCheck.check_mask_import(png_path: String) -> PackedStringArray`：`.import` 里 `compress/mode` 必须是 0（Lossless），`mipmaps/generate` 必须是 false（有损压缩和 mipmap 都会把区域值弄乱）。
  - 淡彩层本身复用 `check_layers(back_wash, front_wash, rects)`（尺寸、front_wash 在入口内全透明）和 `check_import`。

- [ ] **Step 1: 写失败的测试**（`test_art_check.gd`）：
  - `test_wash_paths`：三个路径函数对 `&"v_x"` 返回上面的字符串。
  - `test_wash_mask_ok`：480×300 的图，像素 R 取 0、32、224 → 无错误。
  - `test_wash_mask_bad_value`：有一个像素 R = 40 → 恰好 1 条错误。
  - `test_wash_mask_bad_aspect`：480×480 → 有错误。
  - `test_mask_import`：用现有 `_write_import` 的写法造 `.import`：mode 0 + 无 mipmap → 无错误；mode 4 → 有错误；mipmap true → 有错误。

  `test_frame_art.gd` 加 `test_wash_art`：遍历世界图的每个画面，`back_wash` 文件存在时，要求 `front_wash` 和 `wash_mask` 也存在，并跑 `check_layers`、两层的 `check_import`、`check_file_size`、`check_wash_mask`、`check_mask_import`。现在没有任何画面有淡彩层：一个都没检查时调用 `pass_test("no wash layers yet")`，免得 GUT 把它记成没有断言的测试。

- [ ] **Step 2: 跑测试，确认失败**

Run: 测试命令
Expected: 新函数不存在，编译失败。

- [ ] **Step 3: 实现** 上面 Interfaces 里的四个函数。

- [ ] **Step 4: 跑全部测试**

Run: 测试命令
Expected: 全部通过（Task 3 之后的数量 + 6）。

- [ ] **Step 5: 写美术规范** `docs/art/art-direction.md` 加一节“上色分层（村子里的画面）”，内容：
  - 村子里的画面按五个文件交付：`<id>_back.png`（纸 + 墨线，不透明）、`<id>_back_wash.png`（淡彩，透明底）、`<id>_front.png`（前景墨线）、`<id>_front_wash.png`（前景淡彩，入口内全透明）、`<id>_wash_mask.png`（区域遮罩）。
  - 遮罩规则（R = 区域下标 × 32；0 = 一直显示；建议 480×300；导入设为 Lossless、不生成 mipmap）。
  - 场景节点：`Art/BackWash` 紧跟在 `Art/Back` 之后，`Art/FrontWash` 紧跟在 `Art/Front` 之后（z_index 1）；`Frame/Wash` 是 `WashController`，`layers` 指向这两个节点。
  - 墨线状态下画面要能看懂、入口要找得到；只靠颜色区分的线索不能放在墨线状态里（设计文档第 8 节）。
  - 用代码出图时，淡彩组单独写进 `back_wash.svg` / `front_wash.svg`；以后换 AI 或手绘，也必须按这五个文件交付（设计文档第 8 节【已定】）。
  - 书房、画家小屋、桌面一直是彩色的，不需要这些文件。

- [ ] **Step 6: 提交**

```bash
git add zoom/art_paths.gd zoom/art_check.gd tests/unit/test_art_check.gd tests/unit/test_frame_art.gd docs/art/art-direction.md
git commit -m "feat(art): delivery rules and checks for wash layers and region masks"
```

---

### Task 5: 上色演示场景（肉眼验收）

着色器在无头测试里不会编译，所以需要一个真实窗口里的演示，确认它在 Compatibility 渲染器下能编译、晕开好看。

**Files:**
- Create: `debug/wash_demo/wash_demo.tscn`、`debug/wash_demo/wash_demo.gd`
- Modify: `export_presets.cfg`（三个预设的 `exclude_filter` 都加上 `debug/wash_demo/*`）
- Output: `docs/art/captures/wash_demo_0.png`、`wash_demo_mid.png`、`wash_demo_end.png`

**Interfaces:**
- Consumes: Task 3 的 `WashController`、`WashRegion`。

- [ ] **Step 1: 写演示场景**（可以不写测试，它是调试工具）：
  - 结构和真实画面一样：`Frame`（`frame.gd`）→ `Art`（`texture_filter = 4`）→ `Back`（运行时生成的纯纸色 `#efe6d2` 图，铺满画布）、`BackWash`（`res://frames/f_b/art/f_b_back.png`，铺满画布）；`Wash`（`WashController`，`spread_sec = 1.5`）。加一个 `Camera2D` 放在 (960, 600)。
  - 遮罩在运行时生成（480×300 的 `ImageTexture`）：左半边 R = 32（区域 1，标记 `demo.wash.r1`，原点 (500, 700)），右半边 R = 64（区域 2，标记 `demo.wash.r2`，原点 (1340, 450)），右下角 120×60 留 0（“一直显示”）。
  - 按键：`1` / `2` 切换两个区域的标记，`R` 两个都设回 false。
  - 命令行参数 `--capture`：设 `demo.wash.r1`，在 0 秒、0.75 秒、2 秒各存一张截图到 `docs/art/captures/wash_demo_{0,mid,end}.png`，然后退出。

- [ ] **Step 2: 跑演示，截图**

Run: `"$GODOT" --path . res://debug/wash_demo/wash_demo.tscn -- --capture`（真实窗口，不能 `--headless`）
Expected: 进程退出码 0，没有着色器编译错误；三张截图依次是：只有纸色加右下角一小块彩色；左半边从 (500,700) 附近开始的一片不规则、边缘带毛刺的彩色；左半边全彩、右半边仍是纸色。

- [ ] **Step 3: 人工看截图**，确认晕开的边缘是不规则的水彩边，不是一条机器圆弧；不合适就调 `feather` / `jitter` 的默认值并重拍，把最终取值写进 `docs/art/art-direction.md` 的上色分层一节。

- [ ] **Step 4: 跑全部测试**

Run: 测试命令
Expected: 全部通过（数量不变）。

- [ ] **Step 5: 提交**

```bash
git add debug/wash_demo export_presets.cfg docs/art/captures/wash_demo_0.png docs/art/captures/wash_demo_mid.png docs/art/captures/wash_demo_end.png docs/art/art-direction.md
git commit -m "feat(debug): wash demo scene and captures"
```
