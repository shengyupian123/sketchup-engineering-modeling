---
name: sketchup-engineering-modeling
description: "Use this skill when the user asks to model, draw, or export engineering components in SketchUp (SU / SketchUp 2025 / SK), especially construction-grade metal cable trays, cable ladders, steel channels/angles, equipment bases, adjustable support legs and racks, or to produce .skp files, engineering drawings, dimensioned views, rendered PNGs, or .layout documents. Triggers include SketchUp, skp, cable tray bend/tee/cross, waist-shaped holes, Tr42 trapezoidal thread, channel steel, angle steel, assembly interference and installation-space design. Bundles a proven hard-rule handbook, a tested Ruby utility library, a zero-distraction background execution channel and worked engineering examples so any AI model can reproduce construction-ready modeling without re-discovering past pitfalls."
agent_created: true
---

# SketchUp 工程级建模（落地施工级）

## Overview

把 SketchUp 变成一个**能出"工人照着就能做"的施工图**的工程建模工具，而不是画效果图。
判断标准永远是四句话：**装得上吗？拧得动吗？焊得到吗？承得住吗？**

这套方法来自地铁机电/弱电工程一线长期实战，把"按图形画"纠偏成"按安装要求设计"。
技能自带：12 条硬规则手册、实测过的 Ruby API 差异表、可直接复用的函数库、
零抢屏后台执行通道，以及线槽族库 / 散力架可调底座等完整工程案例参数。

**核心理念（本技能的立身之本）**：经验落在硬盘上、与用哪个 AI 模型无关。
任何人接手，只要先读本技能带的 `references/MASTER.md`，就能继承全部历史经验。

## Quick Start（强制第一步）

在写任何一行 Ruby 之前，**必须先完整读一遍主手册**：

```
references/MASTER.md
```

一次读完，不要分片。读完的标志：能复述下面 6 条最致命规则。
不读就动手 = 把已经踩过的坑再踩一遍。

## 六条最致命规则（没读手册也不许违反）

1. **单位换算**：SK 内部单位 = 25.4mm。入参 mm → 内部必须 **× U**（`U = 1/25.4`）。
   写成 `÷U` 会把构件/相机丢到 258 米外，出图纯背景。**这是最高频致命 bug。**
2. **线槽水平转向严禁 90° 直角内角** → 一律 45° 斜切过渡，斜切量默认 **150mm**（穿线会折损电缆）。
3. **线槽板厚默认 2mm、尺寸默认 mm**——都不用问。
4. **按"安装要求"设计，不按"图形要求"设计**：每个连接面留扳手空间（M12≥30 净空）；
   每个连接必须明确**焊接**或**螺栓**，不许"搭着/贴着"；焊接要**面接触 + 周边满焊**。
5. **需求不清先提问**：直径指管径还是转弯半径、双 S 是串联还是扭转、壁厚与管径是否匹配——
   问清楚再画，不许猜。
6. **经验即时落盘**：学到新东西立刻写回 `references/MASTER.md` 对应章节。
   只在对话里说"记住了"等于没记住。

完整 12 条规则及依据见 `references/MASTER.md` §1。

## Environment Setup（首次使用配置）

本技能包**不绑定任何个人机器**。所有脚本通过根目录变量自适配：

- `SK_KB`（环境变量，可选）：指向一个**可写工作目录**，用于放日志、PNG、临时脚本。
  未设置时脚本回退到自身所在目录。
- `SK_OUT`（环境变量，可选）：成品 `.skp` / PNG 输出目录。未设置时回退到 `SK_KB/out`。
- SK 可执行文件：运行时按本机实际安装位置探测，常见路径如
  `C:\Program Files\SketchUp\SketchUp 2025\SketchUp.exe`；用 `Glob` 搜索 `SketchUp.exe` 定位。

**路径分工（关键）**：脚本之间的 `load` 一律用 `__dir__`（脚本自身所在目录，放技能包的 `scripts/`），
与 `SK_KB` 无关；`SK_KB` / `SK_OUT` 只管日志、中间 PNG、成品输出。这样技能包解压到任何位置都能跑。

Windows PowerShell 下的环境变量设置示例（改成你自己的目录）：
```powershell
$env:SK_KB  = "D:\SK工作区"
$env:SK_OUT = "D:\SK成品"
```

## Workflow（八步固定流程）

### Step 1 · 读手册
`references/MASTER.md`（必读，见 Quick Start）。

### Step 2 · 澄清歧义
按 MASTER §1-R7 判断是否必须先提问。宁可多问一句，不要画错一版。

### Step 3 · 查现成脚本（禁止重复造轮子）
```bash
ls scripts/
grep -l "关键词" scripts/*.rb
```
已有可复用族库：`tray_*`（金属线槽/桥架）、`rack_adj` / `rack_shots2`（散力架可调底座）。
同类任务一律参数化复用。

### Step 4 · 建模
```ruby
load File.join(__dir__, 'su_kit.rb')   # 必须 load，require 有缓存；按脚本自身目录引用
```
优先用 `su_kit.rb` 的函数：`p3 / abox / acyl / ahex / adrill / asink / acam /
fit_cam / walk_geo / bb_mm / smooth_edges / set_bg / purge_all / adim / atext / asection / alayout`。
**不要手写单位换算**。造型选型按 MASTER §4 决策树。

### Step 5 · 后台零抢屏执行（首选）
用 `scripts/bg_boot.rb` + `su_bg_server.rb` + `su_bg.py` 三件套，不抢用户鼠标键盘。
```powershell
& "SK.exe路径" -RubyStartup "技能包路径\scripts\bg_boot.rb" "种子.skp"
```
关键坑（详见 MASTER §2.3）：`-RubyStartup` 路径**不能加引号**；**必须同时传一个 .skp**
否则停在欢迎页；完成判据是日志出现 `=== END 任务名 rc=数字 ===`；
`rc=1` 但业务日志有 `=== DONE ===` 属正常。SK 必须处于"已打开模型 + 非模态"状态。

### Step 6 · 几何自检（不许跳过）
至少验：包围盒尺寸 / 关键面面积 / 法线方向 / 孔数与孔壁段数 / 高度链累加。
遍历用 `walk_geo` 递归累乘变换，**不要用 `grep(Face)` 直接查**（嵌套子组返回 0）。

### Step 7 · 出图
`fit_cam(view, bmin, bmax, az, el, fov, aspect)` 自动取景（实测一次到位）。
必查三条：① 边线不能全隐藏 ② 薄板关阴影（否则条纹伪影）③ 背景后处理 `clean_bg.py`。
至少 4 个角度：整体 / 关键构造特写 / 仰视或底部 / 平面正交。
需要尺寸标注时用 `adim / annotate_plan.py`，正规工程图用 `alayout`（LayOut 链路见 MASTER §7.4）。

### Step 8 · 交付 + 落盘
1. 存 `.skp`（校验是有效 ZIP）和 PNG 到 `SK_OUT`
2. **提炼 1~3 条新经验**，写回 `references/MASTER.md` 对应章节
3. 在 `references/90-changelog.md` 加一行（日期 + 学到的 + 影响）
4. 向用户汇报：做了什么 + 自检数据 + 还缺什么参数

## Bundled Resources

### references/（按需加载）
- `MASTER.md` —— **主手册 / 唯一真相源**。10 章：硬规则、本机环境适配、API 差异速查表
  （20+ 条实测）、建模范式决策树、出图取景、故障三段排查、三个完整工程案例参数、
  固定收尾、落盘纪律、文件索引。**这是本技能的核心价值。**
- `90-changelog.md` —— 知识增量流水（每条经验一行，标注是否已入册）。
- `70-shortcuts.md` —— 快捷键与提效清单。

### scripts/（可执行，无需读入上下文即可运行）
- `su_kit.rb` —— 建模函数库（p3/abox/acyl/ahex/adrill/asink/acam/fit_cam/walk_geo/bb_mm/
  smooth_edges/set_bg/purge_all/adim/atext/asection/alayout），入参一律 mm。
- `su_common.rb` —— 公共服务与常量。
- `bg_boot.rb` / `su_bg_server.rb` / `su_bg.py` —— 后台零抢屏执行通道三件套。
- `tray_lib.rb` / `tray_fit.rb` / `tray_family.rb` / `tray_300.rb` —— 镀锌线槽族库
  （直段/弯通/三通/四通/上弯/S 弯，开孔与钣金拼装）。
- `rack_adj.rb` / `rack_shots2.rb` —— 蓄电池散力架 + Tr42 可调底座（3000×1800，1.5t），
  含承载力核算与出图。
- `clean_bg.py` / `annotate_plan.py` / `annotate_300.py` —— 背景净化与平面图自动标注。

## Handoff Verification（换模型后的继承自检）

1. 读 MASTER.md 后能复述 6 条致命规则 → 确认读到手册
2. 跑通 `scripts/rack_shots2.rb`（只换机位重出图，约 78s，低风险）→ 确认代码库可用
3. 出图正常 → 继承成功；出白图/报错 → 查 MASTER §6 三段排查法并补进手册

## Persistence Discipline（落盘纪律）

| 知识类型 | 落到哪 |
|---|---|
| 会导致返工的设计规则 | `MASTER.md` §1（编号递增 R13、R14…） |
| SK API 差异 / 报错 | `MASTER.md` §3 速查表 |
| 建模套路 / 参数化方法 | `MASTER.md` §4 / §7 |
| 出图 / 取景 / 排查 | `MASTER.md` §5 / §6 |
| 可复用逻辑 | **写成 `su_kit.rb` 里的函数** |

**优先级：写成代码，优于写成手册，优于写进记忆，优于只在对话里说。**
能固化成函数的绝不写成经验描述——函数不会记错，模型的记忆会。
