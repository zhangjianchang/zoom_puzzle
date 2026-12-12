# 交接文档（给接手的 agent）

最后更新：2026-12-13。分支 `game/sketchbook-framework`（包含 `art/a2-ink-wash` 的全部提交，领先 `main` 约 50 个提交，未合并）。

## 1. 先做这些

1. 拉代码：`git fetch && git checkout game/sketchbook-framework && git lfs pull`（截图和美术资源走 Git LFS）。
2. Godot **4.7.2**（gl_compatibility 渲染器）。原机器上的路径是 `../_tools/Godot.app/Contents/MacOS/Godot`（仓库外，不随仓库走）；新机器需自己装 4.7.2，下面命令里的 `$GODOT` 换成本机路径。Linux 可参考 `tools/ci/install_godot.sh`。
3. 第一次打开先导入：`"$GODOT" --headless --path . --import`。
4. 跑完整测试，基线是 **257 个全过**：
   `GODOT=<godot 路径> bash tools/ci/run_tests.sh`
   单个文件：`"$GODOT" --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/<path>.gd -gexit`
5. 运行游戏：`"$GODOT" --path .`（左键点入口放大进入，右键缩回；F1 性能面板，F2 切换滚轮模式，F3 切换结局标记，F4 自动巡游）。
6. 截图工具（需要真窗口，不能 headless）：`"$GODOT" --path . -s tools/capture_art.gd -- <frame_id> [--set=<key>=<true|int>]...`，输出到 `docs/art/captures/<frame_id>.png`，会顺带生成 `*_mid.png`，不需要的删掉。设 `sawmill.sluice.solved=true` 时同时设 `stone1=3 stone2=0 stone3=1`，否则会打印无害的力矩警告。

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
  - `Draggable` 加了转动（单击转 180°，按住期间移动超过 8 像素不算单击）和矩形抓取。
  - `ZoomPortal.bare_when_hidden`：隐藏的入口什么都不画。“隐藏时画不画”的判断集中在 `ZoomPortal.show_hidden(p)`，实时内层、内外层填充（LiveWindow 两条填充路径）和快照（SnapshotCache）都用它，所以实时、内层/外层、快照三种视图里 `bare_when_hidden` 的入口都不画东西。
  - `frames/f_bench/bench_rules.gd`（`BenchRules`）：原木圆心 (960,600)、半径 240，切 5 块、每块宽 96，髓心偏移 (30,-20)，年轮宽窄序列 `RING_WIDTHS`（24 圈），吸附点（0–4 木料堆，5–9 锯台槽），`solved_turn`（正着拼 = 0，整根转 180° = 1）。
  - `f_bench`：木板拼合，入口 `bench_to_logend`（(560,350,800,500)，`sawmill.bench.solved` 后出现，隐藏时 `bare_when_hidden`）。标记 `sawmill.bench.b0`–`b4`、`t0`–`t4`、`solved`、`flipped`。外景里的灰盒锯子缩小过，卡在齿轮箱和锯台入口框之间：`SAW_BASE` (1400,620)，框 90×250，锯片 24×130，行程 ±50。
  - `f_logend`：`frames/f_logend/log_end_art.gd`（`LogEndArt`）把锯台入口矩形放大 2.4 倍画原木截面，年轮按 `flipped` 镜像；髓心 (1032,552)，转 180° 时 (888,648)。髓心处入口 `logend_to_mill`（(720,450,480,300)）回外景。
  - 小闭环：f_mill → f_bench → f_logend → f_mill 不是结局（`loop_closed` 只在回到图起点时发）。进入导航栈上已有的画面会截断栈，此时外层改为栈顶（外景的外层是 f_town），不再是刚离开的 f_logend（`ZoomNavigator._finish_in`）。

## 5. 作者的决定（2026-12-13）

作者在新机器上试玩了视点对齐和齿轮箱：自己玩没看懂，听了解释后看懂了设计意图，**决定玩法不改，先往下做锯木坊 3**。看不懂的原因、美术阶段必须做到的几条、还没定的备选（箭头换成皮带轮、假对齐位置、船上的眼睛）都写在锯木坊规格第 8.6 节，到锯木坊 5（美术）时先出草图再定。

下一步：锯木坊 3b。

## 6. 后续计划（规格已定，还没写计划）

| 编号 | 内容 |
|---|---|
| 锯木坊 3b | 节疤（深层谜：年轮对水位石刻线，年份有偏移，拨盘），`Rotatable`。年轮宽窄序列沿用 3a 的 `BenchRules.RING_WIDTHS` |
| 锯木坊 4 | 三级提示系统 |
| 锯木坊 5 | 锯木坊正式美术（SVG、上色、遮罩），替换灰盒 |
| 锯木坊 6 | Demo 边界 |

教堂广场、山坡牧场两个区域还没开始设计。

## 7. 已知小问题（审阅时决定先不修）

- 船已停在对齐点、之后才解开水闸时，视点会在玩家身处水闸画面时就判定解开，回到外景直接看到已解开的符号（少了一次对齐闪光）。
- `SolveCue` 的“往外”提示在任何画面切换时都会清除，包括往里放大。
- 部分测试只检查标记，不检查画面（例如 `is_running()`、`is_showing()`）。
- `GearRules.evaluate` 没有对序号 > 9 做保护（目前调用方只会传 0–9）。
