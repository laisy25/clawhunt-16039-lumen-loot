# LUMEN LOOT · 流光抢夺

**Godot 4.8 · 2D 本地派对小游戏 · 投标阶段可运行垂直切片**

![标题界面](screenshots/01_title.png)

四人同屏，在一座会旋转的灯台上抢灯芯。每人最多拿两枚，回自己的 HOME 灯座入账；按冲刺可以把对手手里的灯芯撞落；躲开两条旋转的光束。三回合、每回合 30 秒，最后总分最高者胜。

> **当前边界**：这是投标阶段的技术切片，不是已经完成的最终题包。这里先把“可玩参考实现 + 可复现测试 + 实机画面”跑通，中标后再在同一仓库补齐起始工程、题面、Agent 试玩方案与完整的验收文档。所有已经写出的结果均来自本机实际运行，未编写的部分明确列为后续工作。

## 这次已经验证什么

| 检查 | 命令 | 本机结果 |
| --- | --- | --- |
| 无头规则与输入检查 | `godot --headless --path . --script res://tests/run_tests.gd` | **77 passed, 0 failed**（退出码 0） |
| 四机器人完整对局 | `godot --headless --path . --script res://tests/run_autoplay.gd` | seed 20261229，**6,120 ticks / 102.0 s**，`MATCH_COMPLETE`，比分 35 / 25 / 22 / 33 |
| 同种子、同输入重放 | 包含在 `run_tests.gd` | 900 ticks 后状态摘要完全相同 |
| 真实窗口截图 | `godot --path . --script res://tests/capture_screens.gd` | 4 张 1280×720：标题、倒计时、游玩中、结算 |
| 工具链 | `godot --version` | `4.8.stable.official.6b1d9928d`（Windows x64、GL Compatibility） |

原始输出保存在 [`tests/test-output.txt`](tests/test-output.txt)、[`tests/autoplay-output.txt`](tests/autoplay-output.txt) 与 [`tests/autoplay-result.json`](tests/autoplay-result.json)。截图是真实窗口渲染出的画面，不是手工绘制的效果图。

已验证的测试面包括：边界与移动、拾取与入账、两枚携带上限、普通/金色灯芯计分、冲刺命中与掉落锁定、光束命中与眩晕、三回合时序、Gold Rush 最后 10 秒双倍、平分时依次比较入账数量/眩晕次数/座位号、刷新节奏与场上上限、固定种子重放、整场对局、物理键位映射，以及真实场景中的 W 移动和 Space 冲刺。

## 玩法

- **座位**：固定 4 个座位，支持 1–4 名真人；空位由确定性机器人补齐。4 人同屏时可在标题页按数字 1–4 选择真人数量，Enter 开始。
- **得分**：场上每次生成 1 枚普通灯芯（1 分），每 N 枚出现一枚金色灯芯（2 分）。玩家最多携带 2 枚；站进自己的 HOME 光圈即自动入账。未入账的携带物不算分。
- **冲刺**：一次冲刺命中一名对手，使其眩晕 0.45 秒并掉落 1 枚携带物；每轮有独立冷却。空手被撞也会眩晕，但不会产生掉落物。
- **旋转光束**：以场地中心为轴的两条相反方向光束。碰到光束会眩晕 0.60 秒并掉落 1 枚携带物。可见的 0.9 秒保护窗口防止连续多帧重复判定。
- **回合**：3 回合 × 30 秒；每回合前有 2 秒倒计时，回合之间有 2 秒结算展示。

| 回合 | 规则卡 | 光束速度 | 生成间隔 | 金色灯芯 | 冲刺冷却 | 结算倍率 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | WARM GLOW | 40°/s | 1.05 s | 每 5 枚 | 2.2 s | 1× |
| 2 | QUICK CURRENT | 56°/s | 0.88 s | 每 4 枚 | 1.8 s | 1× |
| 3 | GOLD RUSH | 68°/s | 0.95 s | 每 3 枚 | 2.0 s | 最后 10 秒 2× |

平分时的顺序固定为：总分 → 入账灯芯数量更多 → 被眩晕次数更少 → 座位号更小。

## 运行

需要官方 **Godot 4.8 stable 标准版**；本切片不依赖 .NET、插件、账号或网络。Windows 11 x64 已实测。播放和截图需要可用的图形环境；无头测试不需要显示器。

```powershell
# 游玩（工程根目录就是 Godot 项目）
godot --path .

# 无头验收
godot --headless --path . --script res://tests/run_tests.gd

# 完整四机器人对局与机器可读结果
godot --headless --path . --script res://tests/run_autoplay.gd

# 真实窗口截图（生成到 screenshots/）
godot --path . --script res://tests/capture_screens.gd
```

如果 `godot` 不在 PATH 中，把它换成官方可执行文件的完整路径即可，例如 Windows 上的 `Godot_v4.8-stable_win64_console.exe`。

## 操作

| 座位 | 移动 | 冲刺 |
| --- | --- | --- |
| P1 | W / A / S / D | Space |
| P2 | 方向键 | Enter |
| P3 | I / J / K / L | U |
| P4 | 小键盘 8 / 4 / 5 / 6，或 T / F / G / H | 小键盘 0，或 V |

`P` 暂停/继续；`R` 重开本场；`Esc` 返回标题。标题页按 `1`–`4` 选择真人席位数，`Enter` 开始。窗口固定为 1280×720 逻辑画布，可随窗口等比缩放。

## 为什么选择这套规则

- **60 Hz 固定步进，不依赖物理引擎**：位置、眩晕、冷却、拾取、光束碰撞全部由 `core.gd` 在一个确定性的逻辑时钟内推进。渲染层只读状态并绘制，不反过来改规则。因此同种子、同输入序列可逐 tick 重放，也能在无头模式下检查边界。
- **同屏可读但不简单**：携带上限、自动入账、冲刺掉落、旋转光束、三张规则卡和最后 10 秒双倍，五套互相牵制的机制放在 90 秒的有效游玩时间内。困难来自时机、路线和对手压力，而不是把数值或页面堆到很长。
- **零外部素材**：画面全部由 GDScript 的 `_draw()` 生成，不下载图片、字体、音频或模板。这样来源与许可问题最小，也让项目可以直接在干净环境运行。当前版本没有音频，音频不是验收必需项；正式交付时再决定是否加入程序化音效。
- **机器人只读公开状态**：空位 AI 依据灯芯位置、携带数量、冷却和对手位置作决定，不读取隐藏输入。1 真人 + 3 机器人可用于反复试玩和自动化观察。

## 工程与测试结构

```text
project.godot                  Godot 工程配置（1280×720，GL Compatibility）
main.tscn                     唯一主场景
core.gd                       纯规则层：状态机、移动、拾取、得分、光束、回合
bots.gd                       确定性演示机器人
input_setup.gd                物理键位 → InputMap 动作映射
main.gd                       标题/游玩/暂停/结算界面，全部代码绘制
tests/run_tests.gd            77 项无头检查
tests/run_autoplay.gd         四机器人整场对局与摘要输出
tests/capture_screens.gd      真实窗口截图
tests/test-output.txt         本次 77 项检查的原始输出
tests/autoplay-output.txt     本次完整对局输出
tests/autoplay-result.json    本次完整对局的机器可读结果
screenshots/                  4 张 1280×720 实机截图
```

`core.gd` 不创建节点、不引用渲染或 `Input` 单例；`tests/run_tests.gd` 直接加载它并用数组形式的输入驱动。`main.gd` 只负责读取输入、按固定 tick 推进、展示和局部 UI 状态。这样的分层让后续把规则留空、做成起始工程时，测试契约不需要重写。

## 截图

| 标题与选人 | 倒计时 |
| --- | --- |
| ![标题](screenshots/01_title.png) | ![倒计时](screenshots/02_countdown.png) |
| 游玩中（自动对局取帧） | 三回合结算 |
| ![游玩](screenshots/03_play.png) | ![结算](screenshots/04_results.png) |

截图脚本会把 4 个座位都交给机器人推进到指定时间，然后从真实窗口抓帧；标题页与结算页也是实时的界面状态，非后期合成。结算截图的种子和分数与 `tests/autoplay-result.json` 一致。

## 中标后在同一仓库补齐

1. **原始需求与可执行题面**：保留客户的公开要求，写清规则、输入、数值、完成条件、禁止替代项和逐条验收；另写一份原创虚构委托背景，并明确它不对应真实客户。
2. **`starter/` 起始工程**：保留 `main.tscn`、画布/HUD、输入映射、数据契约、正常启动的壳和失败基线；把规则实现留成明确 TODO。同一套测试在 starter 上失败、在 reference 上通过。
3. **两套验收材料**：继续扩充无头验收（含 starter 负对照）；增加 Agent 试玩方案、操作流程、目标、逐项 rubric 和记录模板。`tests/run_autoplay.gd` 已有可复用的整场对局入口。
4. **文档与合规**：`TASK.md`、环境锁、设计改版记录、AI 开发轨迹、试玩反馈、验收矩阵、来源与许可清单、文件哈希和打包说明。
5. **收尾**：固定一次公开提交，记录提交号；按验收意见做范围内返修。当前未完成的部分不提前包装成“已验收”。

## 目前不包含

- 尚未交付 `starter/`、正式题面、Agent 试玩 rubric、逐条验收矩阵、设计改版和 AI 开发轨迹；这些是中标后工作。
- 无音频、无联机、无存档、无手柄/触屏、无移动端；未导出独立 `.exe`，运行方式是 Godot 工程加官方引擎。
- 只在 Windows 11 x64 + Godot 4.8 stable 上实测；Linux/macOS 未验证。
- 没有真人试玩反馈；“整场对局”证据来自确定性机器人和自动测试，不冒充真人评审。

## 来源与授权

- 代码、规则、程序化画面、文本、测试和截图均为本切片原创；没有第三方图片、字体、音频、数据或代码。
- 代码与测试：**MIT**，见 [`LICENSE`](LICENSE)。
- 文档、截图与程序化视觉内容：**CC0 1.0 Universal**，见 [`LICENSE-ASSETS.md`](LICENSE-ASSETS.md)。
- 另附明确的 AI 训练、评测与改写授权，见 [`AI_TRAINING_GRANT.md`](AI_TRAINING_GRANT.md)。
- 运行环境 Godot Engine 4.8 为 MIT 许可的独立程序，本仓库不打包其二进制；不含真实生产数据、个人信息、凭据或无权交付的第三方内容。
- 详细来源说明见 [`SOURCES_AND_LICENSES.md`](SOURCES_AND_LICENSES.md)。
