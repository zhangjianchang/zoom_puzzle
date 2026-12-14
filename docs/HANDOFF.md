# 交接文档（给接手的 agent）

最后更新：2026-12-14。分支 `main`：2026-12-14 作者要求把代码合进 `main` 并推送（作者在家里和公司两台电脑上做，换电脑接着看），`game/sketchbook-framework`（包含 `art/a2-ink-wash` 的全部提交）已快进合并进 `main`，两者指向同一个提交。小城全景墨线草图（第 4 节最后一条）在分支 `game/town-panorama` 上，还没合进 `main`、没推送。

## 0. 先和作者讨论这几件事（2026-12-14）

装好环境（第 1 节）后，先和作者把下面几件事谈完，再动手。

### 0.1 小城全景 `f_town`（已定，墨线草图版已完成）

2026-12-14 和作者谈定，规格是[小城全景设计](superpowers/specs/2026-12-14-town-panorama-design.md)，计划是[墨线草图计划](superpowers/plans/2026-12-14-town-panorama-sketch.md)。要点：全景是一整片连贯的风景，看不出入口的矩形（作者原话见规格第 1 节）；视点在河对岸；城从左下的锯木坊沿山坡往右上爬；外景里画到边缘的上色区域，全景里配同一个标记的延续区；先做墨线草图版，正式美术排在锯木坊外景（5b）定稿之后。草图版做了什么见第 4 节最后一条；等作者试玩判断接缝（规格第 7.2 节）。

### 0.2 放大到 3840×2400 用哪种方法（等作者选）

2026-12-14 验证过。Gemini 出图是 2560×1600，交付要 3840×2400（技术方案第 6.5 节的 2 倍规格）。试验文件在作者家里那台电脑的 `art_ai/f_mill_trial/upscale/`，没有入库。

| 方法 | 缩回 2560 和原图比 | 1:1 看起来 | PNG 墨线 / 淡彩 | Basis 压缩后 墨线 / 淡彩 |
|---|---|---|---|---|
| Lanczos | 平均差 0.24/255，没有差 24 以上的点 | 略软 | 10.4 / 12.5 MiB | 8.0 / 10.5 MiB |
| Lanczos + 锐化（UnsharpMask 半径 1.5、70%、阈值 2） | 1.88/255，0.07% | 清楚一点，线边有淡淡的白边 | 11.4 / 13.6 MiB | 8.1 / 10.6 MiB |
| MetalFX（macOS 自带的放大器，`metalfx.swift` 编成命令行工具） | 1.78/255，0% | 线最清楚，没有白边 | 14.5 / 15.9 MiB | 8.3 / 10.8 MiB |
| Gemini 网页版“放大” | 5.20/255，2.43% | 返回的还是 2560×1600，而且重画了山和树林 | — | — |

- Gemini 排除。转场末尾放大 2 倍时三种都一样软，信息只有 2560 那么多。
- Claude 倾向 MetalFX：谜题笔画由代码在 3840 下画，MetalFX 的线和它最搭。Lanczos 最简单、文件最小。MetalFX 只在 Mac 上有，换到非 Mac 的电脑上做不了。
- 不管选哪种：**先放大彩色图和墨线版，再在 3840 下拆**。拆的时候多一步 `neutral(B)`：墨线层每个像素按纸色 (247,232,203) 的比例去掉颜色，只会变亮、不会变暗，所以淡彩仍然不超过 1；墨线层里残留的颜色（主要是藤叶的绿）从 2.54% 的像素降到 0.29%。三种方法拆完再乘回去，平均误差 0.87–0.91/255。这两条还没写进锯木坊规格第 16 节和美术规范第 11 节，作者选定放大方法后一起写。
- 所有方法的淡彩 PNG 都超过 12 MiB（美术规范第 4 节的上限），仍是第 6 节 5b 里的待办。

### 0.3 5a 草图试玩后的四个选择

还没答，见第 5 节：箭头还是皮带（F5）、干水渠暗示要不要（F6）、偏移系数用哪套（F7）、要不要假对齐。

## 1. 先做这些

1. 拉代码：`git fetch && git checkout main && git pull && git lfs pull`（截图和美术资源走 Git LFS）。
2. Godot **4.7.2**（gl_compatibility 渲染器）。原机器上的路径是 `../_tools/Godot.app/Contents/MacOS/Godot`（仓库外，不随仓库走）；新机器需自己装 4.7.2，下面命令里的 `$GODOT` 换成本机路径。Linux 可参考 `tools/ci/install_godot.sh`。
3. 第一次打开先导入：`"$GODOT" --headless --path . --import`。
4. 跑完整测试，基线是 **388 个全过**（输出里只有两处已知的提示：`SluiceLever` 故意设的力矩警告，以及 `AutoTour` 测试自己断言的几行警告和报错）：
   `GODOT=<godot 路径> bash tools/ci/run_tests.sh`
   单个文件：`"$GODOT" --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests/<path>.gd -gexit`
5. 运行游戏：`"$GODOT" --path .`（左键点入口放大进入，右键缩回；F1 性能面板，F2 切换滚轮模式，F3 切换结局标记，F4 自动巡游）。
   锯木坊 5a 草图另有三个对照开关，只给作者试玩比较用，按一下翻转一次，存成状态标记 `debug.sketch.*`（`GameFlags.SKETCH_*`），不碰任何谜题标记：
   - **F5** `debug.sketch.belt`：外景符号和齿轮箱木盖上的符号在“箭头”（默认，规格原文）和“大轮、小轮加一条不交叉的皮带”之间切换。
   - **F6** `debug.sketch.dry_hint`：水闸没解开、船停在对齐容差内时，干水渠里画一道淡淡的虚线倒影（默认关）。
   - **F7** `debug.sketch.wide`：外景三层的偏移系数在默认的远 0.04 / 中 0.12 / 近 0.25 和加宽的远 0.02 / 中 0.20 / 近 0.32 之间切换（倒影跟远、中两层走）。对齐点、容差、解开条件两种都一样；加宽版离开对齐点时两个圆拆得更开。
   这三个开关作者试玩后各定一种，5b 删掉落选的那一种（连同开关）。F1 性能面板最后一行会显示三个开关现在开还是关（`sketch: belt off · dry_hint off · wide off`）。
   试玩时注意各开关什么时候看得出效果：F5 任何时候都有效；F6 只在水闸没解开（水渠是干的）、船又在对齐容差内（大约 26–30 格）时才画，所以要在解水闸之前比；F7 只在视点谜题没解开、船离对齐点时才看得出，解开后船锁在 28 格，两套系数下所有偏移都是 0，所以要在对齐之前比。目前没有存档服务（`GameState` 不落盘），重开游戏一切从头开始，开关也一并归零；想直接看某个状态，用截图工具的 `--set=` 预设。
6. 截图工具（需要真窗口，不能 headless）：`"$GODOT" --path . -s tools/capture_art.gd -- <frame_id> [--open-hint] [--set=<key>=<true|int>]...`，输出到 `docs/art/captures/<frame_id>.png`，会顺带生成 `*_mid.png`，不需要的删掉。`--open-hint`：画面稳定、`--set` 解开标记带来的白闪结束后，先清掉这些解开亮起的“往外走”屏幕边缘（不然看起来像引路），再打开提示面板（下一步是往外时引路会重新亮边缘）；看过几级提示用 `--set=hint.<谜题 id>.level=N`（0–3）预设。输出名不变，要自己改名（截 `f_a` 会覆盖已提交的 `f_a.png`，改名后 `git checkout -- docs/art/captures/f_a.png` 恢复）。设 `sawmill.sluice.solved=true` 时同时设 `stone1=3 stone2=0 stone3=1`，否则会打印无害的力矩警告。截解开的锯台（`sawmill.bench.solved=true`）时，除了 `sawmill.bench.b0`–`b4`（正着拼是 5–9），还要设 `sawmill.bench.t0`–`t4=0`：有几块木板的初始档位是 1，不设的话截出来年轮接不上、木板也不会锁住（不打印警告）。截解开的节疤（`sawmill.knot.solved=true`）时要同时设 `sawmill.knot.dial=9`，否则节疤芯画成打开的，拨盘却停在第 0 格（不打印警告）。草图开关也能预设：`--set=debug.sketch.belt=true`、`--set=debug.sketch.dry_hint=true`、`--set=debug.sketch.wide=true`。5a 的截图命令，例如：
   - 齿轮箱装好：`-- f_gears --set=sawmill.view.solved=true --set=sawmill.gears.g16=5 --set=sawmill.gears.g12=9 --set=sawmill.gears.solved=true`（加 `--set=debug.sketch.belt=true` 是皮带版）；方向错的诱饵：`-- f_gears --set=sawmill.view.solved=true --set=sawmill.gears.g36=6 --set=sawmill.gears.g8=7 --set=sawmill.gears.g12=9`。
   - 外景对齐、有水：`-- f_mill --set=sawmill.sluice.solved=true --set=sawmill.sluice.stone1=3 --set=sawmill.sluice.stone2=0 --set=sawmill.sluice.stone3=1 --set=sawmill.view.boat=28`（再加 `--set=sawmill.gears.solved=true --set=sawmill.gears.g16=5 --set=sawmill.gears.g12=9` 水车和锯子就转起来；只设 `solved` 不设齿轮位置，齿轮还在托盘上）；`sawmill.view.boat` 换成别的格子号看没对齐的样子。
   - 小城全景（下面 `$STONES` 指 `--set=sawmill.sluice.stone1=3 --set=sawmill.sluice.stone2=0 --set=sawmill.sluice.stone3=1`）：开局 `-- f_town`；河上色 `-- f_town --set=sawmill.sluice.solved=true $STONES`；船在两端 `-- f_town --set=sawmill.view.boat=0`、`-- f_town --set=sawmill.view.boat=50 --set=debug.sketch.wide=true`；对齐 `-- f_town --set=sawmill.sluice.solved=true $STONES --set=sawmill.view.boat=28 --set=sawmill.view.solved=true`；书房墙上的画 `-- f_a --set=sawmill.sluice.solved=true $STONES`（会覆盖 `f_a.png`，改名后恢复）。删 `*_mid.png` 时只删这次新生成的，`f_a_to_b_mid.png` 等几张是入库的。

## 2. 和作者协作的约定（必须遵守）

- 用**中文**交流；代码标识符保持英文。
- **不要主动推送或合并**，除非作者明确要求。作者两次选择“先保留分支”；2026-12-14 作者要求合进 `main` 并推送（要换电脑），已做。以后照旧不主动推送或合并；下一份工作在 `main` 上做还是另开分支，先问作者。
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
| `docs/superpowers/plans/2026-12-13-sawmill-4-hints.md` | 锯木坊 4：三级提示系统（文本表、`PuzzleDef`、`HintService`、提示面板、引路发光）（已完成） |
| `docs/superpowers/plans/2026-12-13-sawmill-5a-readability-sketch.md` | 锯木坊 5a：视点对齐和齿轮箱的可读性草图（能玩，F5/F6/F7 切换备选）；末尾有锯木坊 5 的拆分建议（已完成，等作者试玩） |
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
  - `f_bench`：木板拼合，入口 `bench_to_logend`（(560,350,800,500)，`sawmill.bench.solved` 后出现，隐藏时 `bare_when_hidden`）。标记 `sawmill.bench.b0`–`b4`、`t0`–`t4`、`solved`、`flipped`。外景里的灰盒锯子缩小过，卡在齿轮箱和锯台入口框之间：`SAW_BASE` (1400,620)，框 90×250，锯片 24×130，行程 ±50（5a 又改过：框里顶上加了曲柄，锯片 24×110，行程 ±26，见下面锯木坊 5a）。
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
- **锯木坊 4（提示，灰盒）**：作者审计划时同意的取舍写在锯木坊规格第 8 节开头的补记里。
  - 文本表：`core/text_table.gd`（`TextTable`）启动时读 `i18n/text.csv`（表头 `keys,zh_CN,en,ja`，23 个键），每种语言建一个 `Translation` 加进 `TranslationServer`；`install()` 重复调用不做事。CSV 按原样导出（`text.csv.import` 里只有 `importer="keep"`），不用 Godot 自带的 CSV 翻译导入，所以仓库里没有 `.translation` 文件，也不用改 `project.godot`。语言跟随系统，不是中、英、日时按 Godot 默认的后备语言显示英文。中文是计划里的定稿；英文、日文是实现时写的初稿，等作者看。提示的最终文字以 `i18n/text.csv` 为准。
  - `core/puzzle_def.gd`（`PuzzleDef`，资源在 `data/puzzles/<id>.tres`）：`id`、`frame`、`solved_flag`、`requires`、`optional`、`where_key`、`hint_keys`。看过几级存在 int 标记 `hint.<id>.level`（0–3，不含“去哪儿”那句，跟存档走）；提示标记永远不以 `.solved` 结尾，看提示不会触发 `SolveCue` 白闪。五道谜按 sluice、view、gears、bench、knot 的顺序挂在 `main.tscn` 的 `HintService.puzzles` 上，只有节疤是 `optional`。
  - `core/hint_service.gd`（`HintService`）：`current()` 在可解的谜（前置标记都有、自己没解）里先选在当前画面的，没有就选第一道非可选的，最后才选可选的节疤；全部解开时为空。`step_toward(p)` 用 `core/hint_route.gd`（`HintRoute.first_step`）：广度优先，每个画面先按 `portals` 顺序走玩家此刻能点进去的入口（可见且可用），再走往外；当前画面的往外按导航器实际的外层（`nav.outer_id()`），其他画面按 `FrameDef.outer`（`outer_when` 满足时）。返回入口 id、`HintRoute.OUT` 或 `&""`（已经在那儿 / 走不到）。小闭环回到外景后外层是 `f_town`，所以从外景去节疤的下一步是 `mill_to_bench`，不是往外。
  - `ui/hint_panel.gd`（`HintPanel`，CanvasLayer 第 6 层）：右下角“提示”按钮（160×64，离屏幕边 24）或 H 键开关面板（760 宽，在按钮上方 16，往上长）。打开时：没有可解的谜显示“现在没有要解的谜了”，隐藏“再提示一点”；不在谜题所在画面时只显示“去哪儿”那句；在谜题画面、一级都没看过时直接揭开第 1 级。“再提示一点”逐级揭开到第 3 级，之后隐藏。面板开着时谜被解开或换了画面，内容立刻刷新。按钮和面板吞掉点击和滚轮（外景里按钮正好压在锯台入口上；`mouse_force_pass_scroll_events = false`，否则滚轮模式下滚轮会穿透去拖下面的入口；“再提示一点”的滚轮冒泡到面板被吞，已测）；两个按钮都不拿焦点，空格、回车不会再触发它们。
  - 引路：面板显示“去哪儿”时就引路：`open()` 时、以及面板开着时换了谜（例如刚解开一道，面板换成下一道的“去哪儿”）都会重新开始引路，换成“没有要解的谜”或在谜题画面里则停止。下一步是入口就让当前画面的那个 `ZoomPortal` 发光：`set_hint_glow(true)` 在 `rect.grow(46)` 外画一圈 12 宽的暖黄描边，颜色和明暗脉动用 `NewMark.pulse_color()`（和新标记描边同一个公式），只在亮着时处理。下一步是往外就调 `SolveCue.cue_out()`：和解开时一样亮屏幕边缘，但不白闪，真正换了画面就消失。`transition_started` 时熄掉记住的那个入口（离开的画面会变成外层、内层或被释放，熄之前先 `is_instance_valid`）；`transition_finished` 时到了谜题画面、或这道谜已经不是 `current()`，就停止引路，否则重新算一步再亮（面板开着时随后刷新，会转去引新的那道谜）。关面板不停止引路；再打开会重新亮当前这一步。
  - 卡住提醒：当前谜题没变、面板关着，累计 `STUCK_SEC`（300 秒）后按钮开始明暗脉动（`modulate` 在 1 和 1.8 之间，周期 1.6 秒）；打开面板就停、计时归零，按钮恢复白色；换了谜题也归零；全部解开后不计时、不闪；当前谜是可选的（解完锯台后的节疤）也不计时、不闪；游戏窗口失去焦点（`NOTIFICATION_APPLICATION_FOCUS_OUT`，回来时 `FOCUS_IN`）期间计时暂停。开关是 `HintPanel.pulse_when_stuck`（默认开），等做设置菜单时接上。
  - 第 3 级和个别第 2 级按灰盒写：视点“水渠中间稍微偏右”（对齐点 x = 860，水渠 300–1300），第 2 级的“篱笆、屋梁和树线”写成“岸上的几段线条”；齿轮“水车右边紧挨着的那个孔”；锯台按木板外形说（木板可能已经被拖乱，不能按托盘位置说）；节疤“拨盘转 9 格，再按中心的节疤芯”。锯木坊 5 定了正式构图后再按画面改。
  - 字体用系统字体，仓库里没有中日文字体（正式字体要商用授权，以后再选）。不靠 Godot 的自动兜底：自动兜底在 macOS 上用的是 PingFang HK，没有“远”这类简体字形，曾经让水闸第 1、3 级的“远”、`hint.view.2` 从“远”到句末都显示成方块。现在 `TextTable.font_for(locale)` 按 `TextTable.CJK_FAMILIES` 里的字体名单（中文：PingFang SC、Hiragino Sans GB、Heiti SC、Microsoft YaHei、Noto Sans CJK SC、Source Han Sans SC、WenQuanYi Micro Hei；日文：Hiragino Sans、Hiragino Kaku Gothic ProN、Yu Gothic、Meiryo、Noto Sans CJK JP、Source Han Sans JP）挑第一个“装了而且解析出来就是它本身”的，返回 `SystemFont`，按语言列缓存；英文和其他语言返回空，用主题默认字体。要核对解析结果，因为 `SystemFont` 遇到字体集合只取第一个字面：PingFang SC 和 PingFang HK 在同一个 `PingFang.ttc` 里，取到的是 HK，所以本机实际用的是 Hiragino Sans GB（日文是 Hiragino Sans W3）。语言按翻译的匹配方式对到表里的列（作者机器的语言是 `zh_Hans_JP`，对到 `zh_CN`）。`HintPanel` 在 `_ready` 时按当时的语言给按钮和面板设主题字体。`tests/unit/test_text_table.gd` 检查中、日两列每个字都在选中的字体里；机器上一个都没装（例如没有中日文字体的 Linux CI）时记为 pending。
  - 截图：`hint_study_where.png`（书房，`a_to_b` 发光，面板只有“去哪儿”一句）、`hint_sluice_three_levels.png`（水闸，三级都在，没有“再提示一点”）、`hint_mill_to_bench.png`（外景，前三道已解，锯台入口外一圈引路描边；加了 `--set=sawmill.bench_door.seen=true`，锯台入口自己的新标记不画，免得和引路描边叠在一起；描边下沿在画布 y 1146–1158，屏幕外看不到，灰盒先接受）。外景那张的命令：`-- f_mill --open-hint --set=sawmill.sluice.solved=true --set=sawmill.sluice.stone1=3 --set=sawmill.sluice.stone2=0 --set=sawmill.sluice.stone3=1 --set=sawmill.view.solved=true --set=sawmill.view.boat=28 --set=sawmill.gears.solved=true --set=sawmill.bench_door.seen=true`。

- **锯木坊 5a（可读性草图）**：作者 2026-12-13 选定“能玩的草图，用代码画”，用来回答规格第 8.6 节留下的可读性问题（视点对齐的弧藏进真实景物以后看不看得懂，齿轮箱里转向和快慢能不能一眼看出）。计划开头的取舍作者已确认，规格第 8.6 节末尾有补记。谜题规则一律没动：对齐点 x 860（序号 28）、容差 ±40、默认偏移系数 远 0.04 / 中 0.12 / 近 0.25（倒影同远、中）、船的吸附点、`GearRules` 全部常量。
  - 符号几何：`frames/f_mill/view_symbol.gd`（`ViewSymbol`，纯静态），外景各层和齿轮箱木盖共用。大圆 (700,760) 半径 120、小圆 (930,760) 半径 60，圆心都在水面 y 760；三道顺时针箭头（大圆外 1 道、小圆外 2 道），每道是一段弧加一片尖叶做箭头头（18×5.5，和景物里的装饰叶子一样大）；皮带是两圆的上外公切线。`strokes(part, belt)` 是每层的那几段，`full(belt)` 是整个符号（三层加远、中两层的倒影，箭头版 11 笔，皮带版 10 笔）。
  - 外景：`Art/Back` 换成 `MillSketchBack`（纸色 `#efe6d2`、墨色 `#2e2b27` 的底图，河岸、水渠、磨坊房子、左边的棚子）。`ViewSymbolPart` 每层先画自己的景物，符号弧就是景物轮廓的一截，离开对齐点时跟着景物走：远层是有树的山坡和圆山的山肩（大圆）、一座小丘的右坡（小圆，丘顶一棵小树）；中层是晾木棚、挂着的木板和两个拱形木架（皮带版里棚的斜梁就是皮带）；近层是篱笆、从岸边弯过来的两根枝条和树上垂下的一根小枝，箭头版里三根枝条的末端尖叶就是箭头头。倒影只镜像远、中两层。解开时只描符号那几段（`HIGHLIGHT_COLOR`，宽 10），箭头画成更宽的箭头头 30×14（`ViewSymbolPart.lit_arrow`；小叶子描宽线会糊成一团），景物保持墨色。船头画了一只往画里看的眼睛（`frames/f_mill/boat_eye.gd`）。第 2 级提示改成“让山坡和晾木架的轮廓接起来，再看看水里”（英、日跟着改）。
  - 开关（第 1 节 F5/F6/F7）：`ViewSymbolPart.is_belt()` 读 `debug.sketch.belt`，五层（含两层倒影）收到 `flag_changed` 立刻重画，已解开的照样高亮。`frames/f_mill/dry_hint.gd`（`DryHint`）只画不解：开关开着、水闸没解开、船在对齐容差内三条都满足才出现，虚线跟远、中两层倒影的偏移走（读 `active_factors()` 的下标 3、4，即远、中两层倒影）。`MillViewpoint.wide_factors`（场景里设成 0.02/0.2/0.32/0.02/0.2）和 `active_factors()`；切换时即使外景不是当前画面（`Interactables` 停着）各层也马上挪到位。
  - 齿轮箱（`frames/f_gears/`）：
    - `GearTrain`：水车齿轮的细指针换成一道从轴心到齿根的白漆（`PAINT_WIDTH` 14，墨边），锯子轴上的曲柄臂刷同样的白漆；钉板上、水车齿轮正上方一个不动的小三角刻度，白漆每转过它一次就是一圈，解开的那组齿轮里，水车转一圈曲柄转两圈（锯条上下两次）。中间的齿轮保持细指针。新增 `saw_angle()`（锯子轴上那个齿轮的转角，轴上没齿轮时为 0）、`crank_pin(angle)`、`draw_paint(canvas, from, to, width)`（外景也用它）。
    - 钉板、托盘、孔和锯子轴的底色从 `GearTrain._draw` 挪到 `Art/Board`（`gears_board.gd`，`GearsBoard`，计划外多的一个文件）：连杆要画在钉板上面、齿轮下面，而钉板原来和齿轮画在同一个 `_draw` 里，留在那儿会把连杆在钉板上的那一段全盖住。画面没变。
    - `Art/SawBlade`（`saw_blade.gd`，`SawBlade`）：钉板下面两根不动的木导轨夹着一条左边带齿的铁条（`BLADE_SIZE` 28×110），曲柄销到锯条上端一根连杆。锯条上端 y = `BLADE_TOP` 800 + `blade_offset(曲柄角)`，`blade_offset` = 110 × (1 + sin 曲柄角)，跟着曲柄销的高度走；整个行程 x 686–714、y 800–1130（`blade_travel()`），在钉板下沿 780 以下、不碰托盘。每帧读 `saw_angle()`（`process_priority` 1，在齿轮转完之后读），角度变了才重画。只画，不拦点击；在 `Art` 下，所以连杆和锯条都画在齿轮下面。
    - `Art/Lid`（`gears_lid.gd`，`GearsLid`）：钉板左上方一块打开的木盖，`rect` (40,76,540,286)，下边两片铰链接到钉板上沿。内侧用深木色刻着 `ViewSymbol.full` 缩放进盖子的整个符号（`symbol_strokes()`，箭头版 11 笔、皮带版 10 笔，大圆在左），箭头用外景解开时那种宽箭头头；箭头版和皮带版用同一个缩放，F5 时跟着重画。右边界留在 580 以内，诱饵里 36 齿装在 H2 时也盖不到它。
  - 外景 `MillMachinery`：水车的一根辐条刷同样的白漆（轴心到轮缘内沿），锯子框里顶上加了一个曲柄（白漆臂，轴 (1400,536)，臂长 26），曲柄销用一根连杆带动锯条，让外面的水车、锯子和箱子里的认得出是同一套。为了放下曲柄，锯条从 24×130、行程 ±50 改成 24×110、行程 ±26（y 572–734），框和位置不变，仍然在两个入口外框之间。
  - 齿轮上的齿数数字暂时保留，作为灰盒辅助。
  - 测试：`tests/unit/test_view_symbol.gd`、`tests/integration/test_mill_sketch.gd`、`tests/unit/test_gears_sketch.gd`。
  - 截图：`mill_sketch_off`、`mill_sketch_near`、`mill_sketch_aligned`、`mill_sketch_belt_off`、`mill_sketch_belt_aligned`、`mill_sketch_dry`、`mill_sketch_dry_hint`、`mill_sketch_wide_off`、`mill_sketch_wide_near`、`mill_sketch_wide_right`（加宽系数、有水、船在 46 格，圆拆开的那一侧）、`mill_sketch_running`（解开后水车和锯子在转，白漆标记），`gears_sketch_solved`、`gears_sketch_belt`、`gears_sketch_reverse`（方向错的诱饵：和解开那张是同一时刻，水车白漆在同一个角，曲柄白漆转到了相反的一边）。

- **淡彩着色器修正（2026-12-14）**：`zoom/wash/wash.gdshader` 原来写 `texture(TEXTURE, UV) * COLOR`，而 Godot 4 片段函数里的 `COLOR` 已经是贴图采样乘调制色，等于把淡彩乘了两遍，画面暗了约两成。改成 `vec4 c = COLOR;`。`debug/wash_demo` 加了 `-- --check`：在真实窗口里把一块纯色淡彩叠在纯色纸上，量到的不是“纸色 × 淡彩”就以退出码 1 结束（旧着色器量到 (147,79,32)，应为 (187,135,82)）。它要真窗口，不在 headless 测试套件里，改着色器后手动跑：`"$GODOT" --path . res://debug/wash_demo/wash_demo.tscn -- --check`。示例截图 `wash_demo_{0,mid,end}.png` 已重拍。当时还没有哪个画面有淡彩图，所以没有别的美术受影响。

- **小城全景墨线草图（2026-12-14，分支 `game/town-panorama`）**：按[小城全景设计](superpowers/specs/2026-12-14-town-panorama-design.md)和[计划](superpowers/plans/2026-12-14-town-panorama-sketch.md)做。
  - `frames/sketch_stroke.gd`（`SketchStroke`）：一笔墨线的数据（点、宽度、颜色）。外景和全景的底图都用 `static func strokes()` 给出全部墨线，`_draw` 只负责画，测试直接比两边的线。
  - 外景 `MillSketchBack`：碰边的线补到正好 0 和 1920——左边地平线（从棚子后面穿过，y 530）、棚子屋檐、地面线、两条河岸；右边屋脊、四条墙板、两条河岸（河岸在锯台外框处断开：0–1320、1880–1920）。`Art/River`（一直是浅蓝）换成 `Art/RiverWash`：水闸解开前是纸色，解开后从左边缘到右边缘填浅蓝。
  - 全景 `frames/f_town/town_sketch_back.gd`（`TownSketchBack`）：从河对岸看山坡上的小城，全部用 1/3 的细线（4/3、1、2/3 像素）。在锯木坊入口外按 1/3 的位置、粗细、颜色接出外景每一条碰边的线；木房子的右半段和屋顶在矩形外，红旗插在这段屋脊上（`FLAG`、`FLAG_FOOT`，全景唯一的红）；锯木坊上方只有天空，远山在城的后面；教堂和广场空地在 `SQUARE_RECT` (900,500,480,300)；牧场有两道围栏、一棵树和画家小屋；河往下游慢慢变宽，`BRIDGE_X` = 1130 处一座小桥。`Art/RiverWash` 是河的延续区：同一个水闸标记，左边 x 0–100、右边 x 740 到桥。
  - 入口：`town_to_mill` 挪到 (100,600,640,400)；新加 `town_to_pasture` (1380,190,480,300) → `f_b`，`visible_when = [town.pasture.open]`（`GameFlags.TOWN_PASTURE_OPEN`，Demo 里永远不设）、`bare_when_hidden`，隐藏时透出全景自己的牧场墨线；删掉 `town_to_b`。Demo 里走不到大闭环，和游戏设计一致。
  - F4 巡游：`AutoTour.open_flags`（默认 `[TOWN_PASTURE_OPEN]`），开局 `GameState.reset()` 之后设上，所以照样走大闭环（`a_to_b → town_to_pasture → b_to_c → c_to_a`）。
  - 测试：`tests/unit/test_mill_edges.gd`（外景碰边的 12 个端点、线不进入口外框、会动的三层在船两端和两组系数下离边缘至少 10 像素、河随水闸上色）、`tests/unit/test_town_sketch.gd`（全景接上外景每个碰边端点、没有线停在或穿过锯木坊矩形、线宽、红旗、广场空地、河的延续区和桥）；改了 `test_world_graph`、`test_sawmill_route`（新加 `test_pasture_door_stays_shut_in_demo`）、`test_hint_panel`、`test_hint_service`、`test_auto_tour`（新加 `test_start_sets_open_flags`）。全量 388 个全过。
  - 截图：`town_sketch`、`town_sketch_water`、`town_sketch_boat_left`、`town_sketch_boat_right`（加宽系数）、`town_sketch_aligned`、`study_town_sketch`（书房墙上的画，锯木坊那块的快照也是有水的样子）、`mill_sketch_edges`。

## 5. 作者的决定（2026-12-13）

作者在新机器上试玩了视点对齐和齿轮箱：自己玩没看懂，听了解释后看懂了设计意图，**决定玩法不改，先往下做锯木坊 3**。看不懂的原因、美术阶段必须做到的几条、还没定的备选（箭头换成皮带轮、假对齐位置、船上的眼睛）都写在锯木坊规格第 8.6 节，到锯木坊 5（美术）时先出草图再定。

作者审锯木坊 4 计划时同意了计划开头的取舍（面板的用法、小闭环不给提示、卡住提醒、`PuzzleDef` 只做提示要用的字段、文本表按原样读 CSV、第 3 级按灰盒写），已写进锯木坊规格第 8 节开头的补记。做完后作者又确认了实现时定的一条：**可选的节疤谜不触发“卡住闪动”**（玩家可能是有意跳过它；提示按钮照常能用）。锯木坊 4 已完成。

锯木坊 5a（可读性草图）已完成。**下一步：作者试玩草图后定：箭头还是皮带、干水渠暗示要不要、假对齐要不要，然后写 5b。** 试玩后要回答的：
- 符号用箭头还是皮带（F5）。
- 干水渠暗示要不要（F6）。
- 外景偏移系数用默认的 0.04/0.12/0.25 还是加宽的 0.02/0.20/0.32（F7）。
- 要不要加假对齐位置（这次没做）。

**美术路线（作者 2026-12-13 定）**：作者看了 5a 草图后认为它还是抽象示意，撑不起法国东部山村的景象。试过 Gemini 网页版出图后，正式美术定为“分层 AI 出图 + 代码画谜题几何”：代码出分层底稿，AI 逐层画（会动的层画在纯洋红底上），代码抠图，准确的谜题笔画由代码画，倒影由游戏做。决定和理由写在锯木坊规格第 16 节，做法写在美术规范第 11 节。出图由 Claude 通过作者的 Chrome（Claude in Chrome 扩展）操作 gemini.google.com；作者的 API 额度不够，不走 API。墨线和淡彩的拆法也已定：让 Gemini 把彩色图退回成墨线版，代码修线后相除（规格第 16 节）。外景样张和试验文件在作者家里那台电脑的 `art_ai/f_mill_trial/`（约 176 MB，没有入库，公司电脑上没有；里面有 `split/split.py`、`upscale/metalfx.swift` 等试验脚本和 Gemini 原图）。上面四个等试玩定的选择不受影响。

审阅草图时记下的两条观察，试玩时留意：
- 默认系数下远、中两层只差 0.08，离开对齐点时两个圆仍然看起来几乎是完整的（船在两端时两层也只错开约 45 像素），“风景里藏着图形”的效果弱；F7 的加宽版就是为了对照这一点。
- 对齐时，远层小丘顶上那棵小树正好立在小圆的顶上，像小轮上多了一个小圈。

已定（作者 2026-12-13）：绕过匹配的玩家从“石头最右一道当第 1 圈”数出 7，错了以后往上试 8、9，约 24 下点击、3 次按中心就能撞对（比完全乱试的 45 下、9 次少一半）。作者决定接受，不改 `RING_WIDTHS`；原因和取舍写在锯木坊规格第 8.5 节的 3b 补记里。

## 6. 后续计划（规格已定，还没写计划）

锯木坊 5 的拆分是 5a 计划末尾的建议，作者试玩 5a 后再细化。5b–5d 都按分层 AI 出图做（规格第 16 节）。

| 编号 | 内容 |
|---|---|
| 锯木坊 5b | 按分层 AI 出图（规格第 16 节）。**第一步先验证**：放大到 3840×2400 已验证，等作者选方法（第 0.2 节）；还要验证会动的层怎么拆墨线和淡彩（底层的拆法已定）、淡彩层怎么压到 12 MiB 以内，并修掉样张里的三个问题，再铺开。外景正式美术：远、中、近三层加倒影，加不动的底层；淡彩和两个 `WashController`（底层一个，近层一个）；按 5a 选定的符号版本画；入口遮盖图（齿轮箱木盖）；水位石、木勺放回河岸和屋檐下。 |
| 锯木坊 5c | 水闸、齿轮箱、锯台三个画面的正式美术（同样分层 AI 出图，顺带验证不同画面之间的画风一致），包括交互部件（石头、齿轮、木板）的画法和上色。 |
| 锯木坊 5d | 原木截面、节疤、小城全景的正式美术：年轮接上河湾，全景里锯木坊一带上色。全景按[小城全景设计](superpowers/specs/2026-12-14-town-panorama-design.md)第 8 节做（定稿外景缩到 1/3 放进底稿让 AI 往外补画，三块延续区）；放在 5d 还是单独一份计划，等 5b 做完再定。 |
| 锯木坊 5e | 收尾：提示的引路描边和 `NewMark` 分开画，提示面板换位置，按正式构图改第 3 级提示，处理第 7 节里标了“锯木坊 5”的几条；全景里的提示换成不描矩形的做法（例如让红旗闪），见全景规格第 5.8 节。 |
| 锯木坊 6 | Demo 边界 |

教堂广场、山坡牧场两个区域还没开始设计（全景里已经留了位置，见全景规格第 5.5、5.6 节）。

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
- 提示面板的说明文字和 CJK 字体只在 `HintPanel._ready` 里选一次；以后做游戏内切换语言时要处理 `NOTIFICATION_TRANSLATION_CHANGED`（说明文字、字体、刷新）。`pulse_when_stuck` 还没接到“提示闪动”设置项。
- 存档服务上线时：`debug.*` 标记绝不能存盘；JSON 读回来的数字是 float，而 `PuzzleDef.revealed()` 把非 int 当 0，所以要把 `hint.*.level` 还原成 int（或让 `revealed()` 接受 float），否则存档里的提示级数会悄悄归零。
- 锯木坊 5（美术）：提示的引路描边和没看过的 `NewMark` 描边长得一样；要把共用的发光样式从 `NewMark` 拆到一个中性的类里（现在缩放框架里的 `ZoomPortal` 依赖了 `NewMark`）；打开的提示面板会盖住锯台右边的托盘和部分齿轮托盘，揭开几级后还会盖住大半个锯台入口，要重新考虑位置。
- 锯木坊 5a 草图：`GearsLid` 的两片铰链按盖子下边宽度的比例画，往下伸 18 像素，只在盖子下边离钉板上沿（y 380）18 像素时正好接上；挪盖子要一起看。齿轮箱的连杆是按 5a 计划里的公式画的（锯条上端跟着曲柄销的高度走），长度会随曲柄变，不是真实的定长连杆；正式美术时再定。
- 锯木坊 5b：船头的眼睛在最右边两个船格会滑到锯台入口的框环下面。
- 锯木坊 5b：`DryHint` 直接取 `active_factors()[3]` 和 `[4]`，所以 `wide_factors` 必须保持五项，数组短了每帧报错。
- 锯木坊 5b：`ViewSymbolPart.lit_arrow` 是纯几何，`GearsLid`（另一个框架）借用它；5b 把它挪进 `ViewSymbol`，或随落选的那一版一起删。
- 锯木坊 5b：作者选定后，删掉所有 `debug.sketch.*` 标记和 F5–F7 按键。
- 任何对外构建之前，所有 F 键都要用 `OS.is_debug_build()` 挡住。
- 字体：`TextTable.font_for` 按名字前缀（`family + " "`）认字体，所以“Hiragino Sans GB W3”会被当成日文的“Hiragino Sans”（macOS 上目前不会发生）；Linux 上 Noto Sans CJK 的 `.ttc` 第一个字面是日文，所以 zh_CN 在 Linux 上没有显式字体（覆盖测试记为 pending）。
- 小城全景：从书房放大进全景时，全景里的锯木坊是一张 480×300 的快照，放大快结束时被拉到 640×400、比周围略软，到达后换成实时画面时会跳一下，缩回书房时一开始也跳一下（全景规格第 5.8 节）。这次不改，等作者试玩看有多明显再定。
- 小城全景：外景里三个入口在草图阶段仍是深色灰盒框（`GrayboxFrameRing`），全景里看得到几个缩小的深色方块；5b 正式美术画成闸门、窗户等真实的东西。- 小城全景（**等作者试玩时定**，全景规格第 5.8 节）：在书房墙上，全景的细线只有约 0.2–0.45 像素宽，画出来是断续的点线；而入口里的锯木坊是快照贴图，线是连续的，所以开场第一眼能从线的质感看出锯木坊那块矩形。可能的修法：全景显示得比 1 倍小时，按屏幕上至少 1 像素画、透明度按实际宽度降下来（效果接近贴图缩小）。和快照跳一下是同一类缩放引擎问题。
- 小城全景：入口边缘线的抗锯齿边不一样宽。外景的线按全尺寸画再缩到 1/3，抗锯齿的边约 1/3 像素；全景的线直接按细线画，边约 1 像素。线芯接得上，但边缘那一圈像素在入口里外深浅不同（审阅时在 `town_sketch.png` 里量到约 200 对 140），测试看不到。作者试玩时留意；要修可以把全景的线画窄约 0.3 或不开抗锯齿。
