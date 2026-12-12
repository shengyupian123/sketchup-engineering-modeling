# SketchUp 工程级建模技能（Construction-Grade SketchUp Modeling Skill）

> 把 SketchUp 从"画效果图"变成"出施工图"的 AI Agent 技能。
> Turn SketchUp from a rendering toy into a construction-drawing tool for AI agents.

[![Skill format](https://img.shields.io/badge/format-SKILL.md-blue)](https://github.com/shengyupian123/sketchup-engineering-modeling)
[![SketchUp](https://img.shields.io/badge/SketchUp-2025-verified-green)](#)
[![License](https://img.shields.io/badge/license-MIT-lightgrey)](LICENSE)

---

## 一句话价值

很多人用 SketchUp 画的是**效果图**——好看，但工人没法照着做。
本技能把轨道交通机电一线的实战经验固化下来，让 AI 按**安装要求**建模：
弯通不折损电缆、螺栓留得下扳手、板厚有依据、出图能自检。

**判断标准永远是四句话：装得上吗？拧得动吗？焊得到吗？承得住吗？**

---

## 它能做什么

- 12 条硬设计规则（单位换算、45° 斜切、板厚、安装空间、焊栓二选一……）
- 20+ 条 SketchUp Ruby API 实测差异表，避开已踩过的坑
- 可复用 Ruby 函数库：箱体 / 型钢 / 圆孔沉孔 / 相机自动取景 / 尺寸标注 / LayOut 工程图
- 零抢屏后台执行通道：建模出图时不占你的鼠标键盘
- 完整工程案例参数：镀锌线槽族库（弯通/三通/四通）、蓄电池散力架可调底座

## 为什么值得用

| 痛点 | 本技能的做法 |
|---|---|
| 90° 直角弯折损电缆 | 强制 45° 斜切过渡 |
| 螺栓拧不到 | 每个连接面留扳手净空，写进规则 |
| 单位写反出白图 | 规则 + 自检双重拦截 |
| 换个 AI 就失忆 | 经验落盘成手册，换模型先读手册即可继承 |

---

## 快速开始

### 1. 安装

下载本仓库的 Release（或 `sketchup-engineering-modeling.zip`），把整个
`sketchup-engineering-modeling/` 目录放进你的 Agent 技能目录：

```
WorkBuddy : ~/.workbuddy/skills/
Claude Code: .claude/skills/
```

### 2. 配置（可选）

```powershell
$env:SK_KB  = "D:\SK工作区"   # 日志/中间文件目录
$env:SK_OUT = "D:\SK成品"     # 成品输出目录
```

不设置也能用，脚本会自动回退到自身所在目录。

### 3. 第一次验证

对 Agent 说：**"读一下这个技能的主手册，复述六条最致命规则。"**
能完整复述即说明技能加载成功。详见包内 `README.md` 的三档验证法。

### 4. 第一个任务

试一句：**"按 300×150 镀锌线槽做一个水平弯通，45° 斜切，2mm 板厚，出四视图。"**

---

## 仓库结构

```
.
├── SKILL.md                  Agent 加载入口（六条规则 + 八步流程）
├── README.md                 完整中文使用说明（安装/配置/验证/FAQ）
├── references/
│   ├── MASTER.md             主手册：12 条硬规则 + API 踩坑表 + 工程案例
│   ├── 90-changelog.md       经验增量流水
│   └── 70-shortcuts.md       快捷键与提效清单
├── scripts/                  可执行脚本
│   ├── su_kit.rb             建模函数库
│   ├── su_bg_*               零抢屏后台通道
│   ├── tray_*.rb             线槽族库
│   ├── rack_*.rb             散力架可调底座
│   └── *.py                  出图后处理
└── LICENSE                   MIT
```

---

## 适用 / 不适用

**适用**：轨道交通、机房机电、弱电桥架、金属线槽、型钢支架、设备底座、可调支座——需要落地施工的构件。

**不适用**：纯建筑效果图、室内渲染、非 SketchUp 平台。

---

## 免责声明

本技能提供建模方法、工具脚本与工程经验示例，仅供学习、研究与方案辅助。
包内所有尺寸、荷载、承载力、材料规格等数值均为特定场景的**经验示例**，
不构成工程设计、施工或安全依据，**严禁直接套用于真实工程项目**。
实际工程必须由具备相应资质的工程师按现行国家标准独立核算、复核并签认。
因使用本技能内容于实际工程所产生的任何后果，作者不承担任何责任。

另：建模脚本会清空当前 SketchUp 模型的实体，请务必在**新建空白模型**上运行。

---

## License

[MIT](LICENSE) — 自由使用、修改、分发，保留署名与免责声明。
