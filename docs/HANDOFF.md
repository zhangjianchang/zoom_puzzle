# 交接文档（给接手的 agent）

最后更新：2026-12-13。分支 `game/sketchbook-framework`（包含 `art/a2-ink-wash` 的全部提交，领先 `main` 约 71 个提交，未合并）。

## 1. 先做这些

1. 拉代码：`git fetch && git checkout game/sketchbook-framework && git lfs pull`（截图和美术资源走 Git LFS）。
2. Godot **4.7.2**（gl_compatibility 渲染器）。原机器上的路径是 `../_tools/Godot.app/Contents/MacOS/Godot`（仓库外，不随仓库走）；新机器需自己装 4.7.2，下面命令里的 `$GODOT` 换成本机路径。Linux 可参考 `tools/ci/install_godot.sh`。
3. 第一次打开先导入：`"$GODOT" --headless --path . --import`。
4. 跑完整测试，基线是 **289 个全过**：
   `GODOT=<godot 路径> bash tools/ci/run_tests.sh`
   单个文件：`"$GODOT" --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/<path>.gd -gexit`
5. 运行游戏：`"$GODOT" --path .`（左键点入口放大进入，右键缩回；F1 性能面板，F2 切换滚轮模式，F3 切换结局标记，F4 自动巡游）。
6. 截图工具（需要真窗口，不能 headless）：`"$GODOT" --path . -s tools/capture_art.gd -- <frame_id> [--set=<key>=<true|int>]...`，输出到 `docs/art/captures/<frame_id>.png`，会顺带生成 `*_mid.png`，不需要的删掉。设 `sawmill.sluice.solved=true` 时同时设 `stone1=3 stone2=0 stone3=1`，否则会打印无害的力矩警告。截解开的锯台（`sawmill.bench.solved=true`）时，除了 `sawmill.bench.b0`–`b4`（正着拼是 5–9），还要设 `sawmill.bench.t0`–`t4=0`：有几块木板的初始档位是 1，不设的话截出来年轮接不上、木板也不会锁住（不打印警告）。截解开的节疤（`sawmill.knot.solved=true`）时要同时设 `sawmill.knot.dial=9`，否则节疤芯画成打开的，拨盘却停在第 0 格（不打印警告）。

## 2. 和作者协作的约定（必须遵守）

- 用**中文**交流；代码标识符保持英文。
- **不要主动推送或合并**，除非作者明确要求。作者两次选择“先保留分支”。
- `git add` 按路径逐个加，**不要** `git add -A`。
- **不要提交 `project.godot`**：它有一处编辑器自动生成的无关改动（注释头和 `config/features`），一直保持未提交。
- 提交信息末尾加：`Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`（或当前模型对应的署名）。
- GDScript 全部静态类型；GUT 测试函数写 `-> void`；`before_each` 第一行 `GameState.reset()`；新增 `class_name` 后先 `--import`；新脚本的 `.uid` 文件一起提交。
- 状态标记命名 `<区域>.<物件>.<状态>`；`GameState.set_flag` 值不变时什么都不做，也不发信号。
- 工作流用 superpowers 技能：brainstorming → 写规格 → writing-plans → subagent-driven-development（作者说过“子代理逐个做”）。每份计划的工作区在 `.superpowers/sdd/<plan>/`，被 git 忽略，**不会**随仓库到新机器；已完成的计划工作区可以不管。
- 作者会自己运行游戏试玩并截图反馈；灰盒阶段的画面是示意，不是最终效果。

## 3. 文档地图

| 文件 | 内容 |
|---|---|
| `docs/技术方案.md` | 技术方案（缩放框架、实时内层、快照、上色等） |
| `docs/superpowers/specs/2026-12-09-game-design-sketchbook-village-design.md` | 游戏总设计《画家的画册》：法国东部山里的虚构小镇，区域：锯木坊、教堂广场、山坡牧场；Demo = 书房 + 小镇全景 + 锯木坊 |
| `docs/superpowers/specs/2026-12-10-sawmill-region-design.md` | 锯木坊区域设计（画面、入口、五道谜、上色、线索红、提示） |
| `docs/superpowers/plans/2026-12-09-sketchbook-framework.md` | 画册框架计划（已完成） |
| `docs/superpowers/plans/2026-12-10-sawmill-1-sluice-graybox.md` | 锯木坊 1：水闸（已完成）；文件末尾列了 2–6 号计划的范围 |
| `docs/superpowers/plans/2026-12-10-sawmill-2-view-and-gears.md` | 锯木坊 2：视点对齐 + 齿轮箱 + 解开反馈（已完成） |
| `docs/superpowers/plans/2026-12-13-sawmill-3a-bench-and-log-loop.md` | 锯木坊 3a：锯台拼木板 + 原木截面 + 小闭环（已完成） |
| `docs/superpowers/plans/2026-12-13-sawmill-3b-knot-cross-dating.md` | 锯木坊 3b：节疤拨盘 + 水位石交叉定年 + `Rotatable`（已完成） |
| `docs/art/captures/` | 各画面截图，用来检查画面 |

## 4. 已完成

- **M0 缩放原型、A2 水墨美术管线、画册框架**：都已完成并经过最终审阅。
- **锯木坊设计**：主线 4 道谜（水闸杠杆、视点对齐、齿轮箱、木板拼合）+ 1 道深层谜（年轮对水位线，开密码锁）。
- **锯木坊 1（灰盒）**：`frames/f_town`、`f_mill`、`f_sluice`；组件 `components/draggable.gd`、`components/flag_visible.gd`；`frames/f_sluice/sluice_lever.gd`。作者试玩后反馈读不懂，已改：横梁画成两边各 4 格的尺子、槽下刻痕去掉、进水口画成会进水的小槽。
- **锯木坊 2（灰盒）**：
  - `Draggable.horizontal_only`、`Draggable.snap_to(index)`。
  - 视点对齐：`frames/f_mill/mill_viewpoint.gd`、`view_symbol_part.gd`。船的吸附点 x = 300…1300 每 20 一个，对齐点 x = 860（序号 28），容差 ±40；三层偏移系数 近 0.25 / 中 0.12 / 远 0.04；每个圆的上半弧拆在远层和中层，倒影镜像远、中两层；箭头只在近层（不进倒影）。解开需要水渠有水（`sawmill.sluice.solved`），解开后船吸到 28 并锁住。
  - 齿轮：`frames/f_gears/gear_rules.gd`（纯函数，模数 4，容差 3；水车 24 齿 (480,560)，锯子轴 (700,660)，孔 H1–H4；齿轮 8/12/16/18/36）、`gear_train.gd`、`frame.tscn`。唯一解：H1 装 16、锯子装 12。诱饵：36+8 两个过渡齿轮（倍数对、方向反），锯子装 8（方向对、3 倍）。齿轮箱入口 `mill_to_gears` 在 `sawmill.view.solved` 后出现。
  - 外景的水车和锯子：`frames/f_mill/mill_machinery.gd`（挂在 `Art` 下，作为实时内层时也会转）。
  - 解开反馈：`ui/solve_cue.gd`（任一 `.solved` 闪一下；水闸、齿轮箱解开后屏幕边缘提示“往外走”，直到真正换了画面）、`components/new_mark.gd`（外景里新变化处的暖黄描边，画面是当前画面时累计 2.5 秒后算“看过”）。
- **锯木坊 3a（灰盒）**：
  - `Draggable` 加了转动（单击转 180°，按住期间移动超过 8 像素不算单击，松开点也算在内）和矩形抓取。拖着的那块 `z_index` 临时加 1，画在同级的上面，松开或取消后恢复；不改节点顺序，因为节点顺序就是同级之间的输入优先级（齿轮箱靠它让小齿轮先被抓到）。不能转的块保留场景里设的 `rotation`。
  - `PortalDef.bare_when_hidden`：隐藏的入口什么都不画。“隐藏时画不画”的判断集中在 `ZoomPortal.show_hidden(p)`，实时内层、内外层填充（LiveWindow 两条填充路径）和快照（SnapshotCache）都用它，所以实时、内层/外层、快照三种视图里 `bare_when_hidden` 的入口都不画东西。
  - `frames/f_bench/bench_rules.gd`（`BenchRules`）：原木圆心 (960,600)、半径 240，切 5 块、每块宽 96，髓心偏移 (30,-20)，年轮宽窄序列 `RING_WIDTHS`（24 圈），吸附点（0–4 木料堆，5–9 锯台槽），`solved_turn`（正着拼 = 0，整根转 180° = 1）。
  - `f_bench`：木板拼合，入口 `bench_to_logend`（(560,350,800,500)，`sawmill.bench.solved` 后出现，隐藏时 `bare_when_hidden`）。标记 `sawmill.bench.b0`–`b4`、`t0`–`t4`、`solved`、`flipped`。外景里的灰盒锯子缩小过，卡在齿轮箱和锯台入口框之间：`SAW_BASE` (1400,620)，框 90×250，锯片 24×130，行程 ±50。
  - `f_logend`：`frames/f_logend/log_end_art.gd`（`LogEndArt`）把锯台入口矩形放大 2.4 倍画原木截面，`flipped` 时整幅年轮绕截面圆心转 180°（点对称，不是镜像）；髓心 (1032,552)，转 180° 时 (888,648)。髓心处入口 `logend_to_mill`（(720,450,480,300)）回外景。
  - 小闭环：f_mill → f_bench → f_logend → f_mill 不是结局（`loop_closed` 只在回到图起点时发）。进入导航栈上已有的画面会截断栈。改之前，截断后的实时外层还是刚离开的 f_logend（已经过时），缩小时才临时建出 f_town，所以缩小照样到 f_town，但缩小之前外层一直是错的；现在 `ZoomNavigator._finish_in` 截断后直接用栈顶当外层，回到外景时外层马上就是 f_town（规格第 9 节：“外层仍然是 `f_town`”），栈截空时用默认外层。这条规则由 `tests/integration/test_zoom_navigator.gd` 里的环形测试图固定（`test_entering_frame_on_path_*`）。
- **锯木坊 3b（灰盒）**：
  - `components/rotatable.gd`（`Rotatable`）：棘轮拨盘。左键单击拨盘的环（离中心大于 `dead_radius`、不超过 `grab_radius`）顺时针转一格；不能拖，也不能倒转（右键在全局是缩小）。档位记在 int 标记 `state_flag` 里，`_ready` 时从标记恢复。`locked` 时单击不转、也不吞掉事件；`set_step` 锁住时也生效。“哪一格算对”不放在组件里，由谜题脚本判定。
  - `frames/f_knot/knot_rules.gd`（`KnotRules`，纯函数）：水位石 = 年轮 k = 13…21（`STONE_FIRST` 13、`STONE_LENGTH` 9），从左（最早）到右是 [2, 1, 1, 2, 2, 1, 2, 1, 2]（2 = 高水位 = 宽年轮）。这一串在 `RING_WIDTHS` 里只在 k = 13 出现；倒过来读、高低反过来读、两样都反过来读都对不上；其他任何一段 9 圈至少有 2 年对不上。石头比砍树早 2 年停刻（最右一道是从树皮往里第 3 圈）。锯子记号在左数第 3 道（`MARKED` = 2，k = 15），`answer()` = 从树皮往里数第 9 圈（紧贴树皮那一圈算第 1 圈）；把石头最右一道当第 1 圈数，得到 7，是错的。拨盘 16 格（`DIAL_STEPS`），第 0 格在正上方。
  - `LogEndArt` 去掉了 `SCALE`、`CENTER`、`RADIUS` 常量，换成 `@export view_origin`（画在节点原点的锯台坐标点，默认 (560,350)）和 `view_scale`（默认 2.4），新增 `to_view`、`ring_center_view(k)`、`ring_radius_view(k)`。默认值就是 `f_logend`，画面没变；`f_knot` 的 `Art/Rings` 用 (860,700)、9.6，正好是节疤入口矩形放大 4 倍，年轮和原木截面接得上。3b 计划之外多做了三处：
    - `LogEndArt` 把自己的绘制裁在 1920×1200 画布里（`RenderingServer` 的 custom rect + clip，假定节点在画面原点）。入口不裁实时内层，不裁的话 `f_knot` 放大 9.6 倍的圆盘会盖满 `f_logend`，年轮中心入口里的外景就看不见了。
    - 年轮和树皮的线宽按 `view_scale` 缩放（锯台单位 4/2.4、12/2.4）：`f_logend` 里还是 4、12 像素，`f_knot` 里是 16、48 像素，缩在入口里正好和外面一样粗。
    - `tools/capture_art.gd` 截图前先等 `SolveCue` 的白闪结束：`--set` 了 `*.solved` 时会闪一下，不等的话截出来发白。
  - `f_knot`：`f_logend` 加了入口 `logend_to_knot`（(720,840,480,300)，一直可见；外框 y 800–1180，和年轮中心入口的外框不重叠）。`frames/f_knot/knot_lock.gd`（`KnotLock`）在 (960,600)，下面是 `Dial`（`Rotatable`，16 格，标记 `sawmill.knot.dial`，`grab_radius` 180、`dead_radius` 60）和 `Face`（`frames/f_knot/dial_face.gd`，`DialFace`）。点拨盘的环只转一格；按中心的节疤芯（`HUB_RADIUS` 60 以内）才算“试一次”：档位是 9 就设 `sawmill.knot.solved`、锁住拨盘，不是就弹回第 0 格（不算失败状态）。解开后拨盘停在第 9 格，不能再转，再按中心也不弹回，画面释放重建后还是这样。原木截面里作为实时内层显示的节疤点不动。
  - 节疤不随 `sawmill.bench.flipped` 换位置：入口矩形固定在截面下方靠近树皮的地方，年轮照常跟着转 180°。两种情况下髓心都在节疤入口上方，所以节疤画面里的年轮都是往下兜的弧，弯的方向不变，变的只是倾斜：不翻转时弧的最低点偏右，翻转时偏左，弯得也更紧一点（髓心离得更近）。见 `knot_graybox_start.png`、`knot_graybox_flipped.png`。
  - 外景：`frames/f_mill/water_stone.gd`（`WaterStone`）挂在 `Art` 下 (960,280)，放在 `ViewFar` 前面（不跟船位动），石块占 x 700–1220、y 150–410，在两个上方入口的外框之间、视点符号上面。9 道刻痕从底线往上，高水位 150、低水位 75；越左越淡（透明度 0.3 → 1.0），最左两道旁边有青苔；左数第 3 道上方有锯齿记号（灰盒里不用线索红，记号是深色）。解开节疤后 `Art/Spoons`（`FlagVisible`）出现：水闸入口下方左边一根横杆 (60,520)–(270,520)，挂 4 只木勺，最低到 y 658；`Interactables/SpoonsMark`（`NewMark`，rect (40,490,250,190)，看过记 `sawmill.spoons.seen`）描暖黄边。灰盒先这样放，锯木坊 5 再按规格放回河岸和屋檐下。
  - 解开节疤也亮“往外走”的屏幕边缘提示（`main.tscn` 的 `SolveCue.out_cue_flags` 加了 `sawmill.knot.solved`），因为奖励在三层外的外景。这个提示只在刚解开时亮，第一次缩出去就消失；之后玩家在原木截面中间入口里实时显示的外景里，能看到木勺的新标记描边。解开节疤不触发结局、不发 `loop_closed`，一路缩小是 `f_logend` → `f_bench` → `f_mill`。
  - 截图：`knot_graybox_start.png`、`knot_graybox_solved.png`、`knot_graybox_flipped.png`、`mill_graybox_knot.png`（新），`logend_graybox.png`、`logend_graybox_flipped.png`（更新，多了节疤入口）。

## 5. 作者的决定（2026-12-13）

作者在新机器上试玩了视点对齐和齿轮箱：自己玩没看懂，听了解释后看懂了设计意图，**决定玩法不改，先往下做锯木坊 3**。看不懂的原因、美术阶段必须做到的几条、还没定的备选（箭头换成皮带轮、假对齐位置、船上的眼睛）都写在锯木坊规格第 8.6 节，到锯木坊 5（美术）时先出草图再定。

下一步：锯木坊 4（三级提示系统）。

锯木坊 4 写提示、锯木坊 5 定美术之前，有一件事待作者决定：绕过匹配的玩家从“石头最右一道当第 1 圈”数出 7，错了以后往上试 8、9，约 24 下点击、3 次按中心就能撞对（比完全乱试的 45 下、9 次少一半）。原因是在现在的 `RING_WIDTHS` 里，满足“只对得上一处、倒读/反读/都反都对不上、别处至少差 2 年”的段，靠近树皮的都只比砍树早 0–2 年停刻。两个办法：(a) 接受，在规格 3b 补记里写明；(b) 改 `RING_WIDTHS` 外圈（k ≥ 18 左右），让合格的一段比砍树早 4 年以上停刻，但要重跑锯台 3a 的测试和截图。

## 6. 后续计划（规格已定，还没写计划）

| 编号 | 内容 |
|---|---|
| 锯木坊 4 | 三级提示系统 |
| 锯木坊 5 | 锯木坊正式美术（SVG、上色、遮罩），替换灰盒 |
| 锯木坊 6 | Demo 边界 |

教堂广场、山坡牧场两个区域还没开始设计。

## 7. 已知小问题（审阅时决定先不修）

- 船已停在对齐点、之后才解开水闸时，视点会在玩家身处水闸画面时就判定解开，回到外景直接看到已解开的符号（少了一次对齐闪光）。
- `SolveCue` 的“往外”提示在任何画面切换时都会清除，包括往里放大。
- 部分测试只检查标记，不检查画面（例如 `is_running()`、`is_showing()`）。
- `GearRules.evaluate` 没有对序号 > 9 做保护（目前调用方只会传 0–9）。
- 外景的水车上沿离齿轮箱入口外框只有约 3 像素，并且比 `MachineryMark` 的框多出约 7 像素。只是灰盒画面问题，锯木坊 5 会重画。
- 结局闭环第一次在 f_a 合上时，默认外层 f_c 会被释放、下一帧再重新实例化：栈截空后 `_finish_in` 用 `_default_outer` 算外层，这发生在发 `loop_closed` 之前，`main.gd` 还没设 `ENDING_REACHED`，而 f_a 的默认外层要这个标记，所以算出来为空，刚离开的 f_c 被释放；标记设好后 `_sync_default_outer` 才把 f_c 设回外层，下一帧重新实例化。标记设好之前 `outer_id()` 为空；没有人监听 `loop_closed`（例如不带 `main.gd` 的测试）时就一直为空。代价是每局多实例化一次，F4 巡游第一圈的数字可能因此偏高一点。
- `BenchRules.arcs_in_strip` 的单边分支（竖条左边或右边超出圆、结束角大于 TAU）没有直接的单元测试。3b 的节疤没有用它（`LogEndArt` 画的是整圈）；以后谁要复用它，先补上。
- `BoardFace._ARC_STEP`（3°）和 `BenchRules._MAX_ARC_STEP`（4°）是两个各自独立的常量。
- 锯木坊路线测试里，`assert_false(ENDING_REACHED)` 在不带 `main.gd` 时不可能失败，真正起保护作用的是“没发 `loop_closed`”；`test_loop_then_back_into_bench` 只检查了当前画面和栈深度，没检查外层。
- `Rotatable` 把父节点直接当 CanvasItem 用，没做判空（现在的父节点都是 Node2D）。
- `Rotatable` 没测到的边界：锁住时按下要放行、环的边界、`steps <= 1`、`state_flag` 为空。
- `LogEndArt` 的裁剪矩形默认节点在画面原点（现在两处都在原点，只靠注释约束）。
- `capture_art` 等白闪超时后不报警，会静默截一张发白的图。
- `test_sawmill_route` 里“缩回 f_a 再走回来”还有三处旧的内联写法，没改用 `_leave_and_return`。
- 全量测试的断言总数偶尔差 2（1635/1633），来自 `test_snapshot_cache`（用的是 ring_graph 测试图，和 3b 无关），是已知的不稳定。
- 外景四只木勺的多边形是复制粘贴的（锯木坊 5 换正式美术时一起替换）。
- 木勺范围测试没算 `Spoons` 节点自身的变换（现在 `Spoons` 在原点）。
- `WaterStone` 每次画都重新切一次 `stone_marks()`（开销可忽略）。
- 解开节疤时“往外走”的屏幕边缘提示，第一次缩出去就消失了（和水闸、齿轮的提示一样）；之后在原木截面、锯台里没有提示，但原木截面中间入口里实时显示的外景能看到木勺的描边。
