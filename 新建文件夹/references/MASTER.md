# SK 建模主手册 MASTER

> **版本** v1.1 ｜ **建立** 2026-12-04 ｜ **唯一真相源**
>
> 本文件与「用哪个 AI 模型」完全无关。任何模型（含未来新模型）接手本项目的 SK 建模任务，
> **必须先完整读完本文件再动手**。读完的标志是：能复述第 1 章 12 条硬规则。
>
> **修改纪律**：每学到一条新知识 → 立即追加到对应章节 → 在 `90-changelog.md` 记一行。
> 不写下来的经验等于没有，换模型就归零。

> ⚠️ **重要声明（务必先读）**：本手册记录的是 SketchUp 建模方法与个人工程经验，仅供**学习、
> 参考和方案辅助**使用。文中所有尺寸、荷载、承载力、材料规格等数值均为**特定项目的经验示例**，
> 不构成任何工程设计、施工或安全依据，**不得直接用于真实工程项目**。
> 任何实际工程必须由具备相应资质的设计/结构/注册工程师按现行国家与行业标准独立核算、复核并签认，
> 施工前须完成审批。因照搬、引用本手册数据于实际工程所造成的任何损失或后果，作者不承担任何责任。

---

## 0. 一句话背景

使用者是**轨道交通/机房机电工程**从业者，用 SketchUp 画**金属线槽、型钢支架、
设备底座、散力架**这类要真实落地施工的构件。目标是画到工人能照着做的程度，
而不是画效果图。所以判断标准永远是：**装得上吗？拧得动吗？焊得到吗？承得住吗？**

---

## 1. 硬规则（违反即返工，共 12 条）

### 1.1 线槽类
| # | 规则 | 依据 |
|---|---|---|
| R1 | **水平转向严禁 90° 直角内角**，一律 45° 斜切过渡，斜切量默认 **150mm** | 地铁穿线 90° 会折损电缆 |
| R2 | 线槽板材厚度默认 **2mm**，不问 | 用户定 |
| R3 | 连接孔参考做法：竖长圆**腰圆孔（长轴竖直）**、**只开两侧侧板**、底板**不开孔**、端头**沿长度多孔**。旧做法「单排 3 个 M10 腰圆孔 10×22 @60/120/180」**已弃用**。具体孔型须按项目图纸与现场实测确定 | 现场经验（示例，非通用规范） |
| R4 | 转向件基准 **ls = 290mm**（斜切板起点→槽口端面）。**弯通臂长 = 槽宽+150+290**（300 槽＝**740**）；**四通臂长 = 半槽宽+150+290**（300 槽＝**590**）。两者基准不同，**绝不可互抄** | 用户纠正 |
| R5 | 盖板 = 每边外伸 **15** + 两侧下折 **25** 折边扣盖；转向件展示用**开槽态**（不扣盖） | 用户定 |

### 1.2 通用
| # | 规则 | 依据 |
|---|---|---|
| R6 | **所有尺寸单位默认毫米（mm）**。SK 内部单位是 25.4mm，脚本里 mm→内部必须 **× U**（`U = 1/25.4`）。**写成 ÷U 会把东西丢到 258 米外，出图全白** | 实测踩坑 |
| R7 | **需求不清楚必须先提问，问清楚再执行**。典型必问：直径/半径指管径还是转弯半径、双 S 是串联还是扭转、壁厚与管径是否匹配 | 用户要求 |
| R8 | **按「安装要求」设计，不按「图形要求」设计**（详见 §1.3，最高优先级） | 用户强调 |
| R9 | 交付目录唯一：`SK_OUT\`。成果同时存 **.skp + PNG**，且必须**目检**过 | 用户定 |
| R10 | 后台执行**不抢屏**，优先用 bg 通道（§2.3），不用键盘注入 | 用户偏好 |
| R11 | 每次任务结束必须**总结提炼**（技巧/踩坑/可复用参数），同类任务**参数化复用**，不重复造轮子 | 用户要求 |
| R12 | **【元规则】经验必须落盘到本地，换模型不失效**。每次学到新知识 → 立刻写入本手册对应章节 + `90-changelog.md`。禁止只在对话里说"我记住了" | 用户 2026-12-04 强调 |

### 1.3 R8 展开：安装要求四子规则（出图前逐条自检）

1. **每个连接面必须留安装操作空间**：扳手/套筒能转、手能伸进去、螺栓能从一侧穿入。
   画完自问「工人站哪、用多大扳手、从哪个方向伸进来、有没有被挡住」。
   净空经验值：M8→20、M10→26、M12→**30**、M16→40、M42 扳手→**120**。
   腔体内放螺母时：腔净高 ≥ 螺母对角 + 套筒长 + 15。
2. **每个连接必须明确二选一：焊接牢固 或 螺栓紧固**。禁止「靠上、搭着、贴着」这种
   既不焊也不栓的状态——外观再对也不算合格。
3. **焊接必须面接触 + 沿周边满焊（连续焊）**，不许线接触、点接触、点焊、断续焊。
   焊脚 ≈ 0.7×板厚。
4. **SK 里为防共面合并留的 0.05~0.3mm 缝是建模技巧，不是设计意图**。图面按「密贴+满焊」
   表达，说明里必须注明「图示间隙为建模间隙，实际密贴满焊」。

---

## 2. 本机环境与执行通道

### 2.1 基本环境
- SketchUp **2025**（简称 **SK**），常见版本 25.0.571 / Ruby 3.2.2（其他版本大同小异）
- 脚本库根目录 `SK_KB`（可配置环境变量），技能库 `scripts/su_kit.rb`
- 交付目录 `SK_OUT`（可配置环境变量，默认 `SK_KB/out`）

### 2.2 代码调用约定
```ruby
load File.join(__dir__, 'su_kit.rb')   # 必须 load，require 有缓存，改库后不生效；按脚本自身目录引用
U = 1.0/25.4
```
- 脚本**每步写日志**（`File.open(LOG,'a'){|f| f.puts ...}`），末尾必须写 `=== DONE ===`
- 方法内**禁止大写常量赋值**；用 `Math::PI` 不是 `PI`

### 2.3 后台零抢屏通道（首选）
```powershell
& "SketchUp.exe路径" -RubyStartup 技能包路径\scripts\bg_boot.rb "某个种子.skp"
```
- **坑1**：`-RubyStartup` 路径**不能加引号**（PowerShell 用 `-ArgumentList` 数组会自动加引号→静默失败）。用 `&` 调用 + 裸路径。
- **坑2**：**必须同时传一个 .skp**，否则停在「欢迎使用 SketchUp」页。
- 三件套：`bg_boot.rb` → `su_bg_server.rb`（`UI.start_timer` 1s 轮询 `bg/in/*.rb`）→ 客户端 `su_bg.py`（`status/run/code/flush`）
- 完成判据：`bg/log/<name>.log` 出现 `=== END <name> rc=<n> ===`
- **rc=1 且报 `Could not create Face` 但业务日志有 `=== DONE ===` 属正常**（延迟提交报错）
- 限制：SK 主线程被占时窗口"未响应"是正常的（出 5 张图静默 80s）；窗口不能最小化；job 前 `purge_all` 防模态框
- 提速关键：存盘弹窗用 **0.8s 轮询**检测而非等超时（端到端 153.7s → 17.9s）

### 2.4 通道失效的诊断顺序（2026-12-04 新增）

症状：`su_bg.py status` 报「监听器：疑似离线」。

1. 查 `tasklist | grep SketchUp` —— 进程不在 → 是启动问题
2. 查窗口标题 —— **只有 "SketchUp" 没有文件名 = 停在欢迎页**，此时：
   - `-RubyStartup` 不执行（`bg/_boot.log` 无新记录）
   - **Shift+R 打不开控制台**（`run_in_console.py` 报 `Failed to open Ruby console`）
   - 键盘事件全被模态页吃掉
3. 启动方式实测（2026-12-04）：
   - Git Bash 调 exe：进程活着，但**参数不生效**（即便 `MSYS_NO_PATHCONV=1` + 反斜杠路径，CommandLine 看着正确也没用）
   - PowerShell `& "exe" ...` 配 `run_in_background`：命令几秒就 completed，**SK 进程被会话回收**
   - **正解：SK 必须处于「已打开模型 + 非模态」状态**。通道只在那时可用；遇到欢迎页须人工点掉再进。
4. 权威资料站：`https://developer.sketchup.com`（Ruby API 文档 / Getting Started / 示例）

---

## 3. API 差异速查（本机实测，禁止再试错）

| 你以为有的 | 实际 | 正确做法 |
|---|---|---|
| `model.save_as` | **不存在** | `model.save(path)` |
| 首次 save 弹「清除未使用项?」 | 会卡住后台 | 先 purge definitions/materials/layers 三件套 |
| `entities.faces` / `.edges` | **不存在** | `ents.to_a.select{\|e\| e.is_a?(Sketchup::Face)}` |
| `model.bounds` / `entities.bounds` / `face.bounding_box` | **都不存在** | `Geom::BoundingBox` 累加 `g.bounds` |
| `entities.grep(Sketchup::Vertex)` | **恒为空**（each 不吐顶点） | 从 face 取 |
| `model.scenes` | — | **`model.pages`** |
| `page.camera = c` | **无 setter** | 先 `view.camera = c` 再 `pages.add` |
| `write_image(path,w,h,aa,...)` | 最多 **4 参** | `write_image(path,w,h,true)` |
| `model.export('.skp')` | **不支持** | 用 `save` |
| `view.show_ground=` | **2025 不存在** | 用 `shadow_info['DrawGround']=false` |
| `add_circle` | 只生成散边 | `ge.add_face(edges)` |
| `add_faces_from_mesh` 扭转四边面 | **静默跳过** | 三角化或检查顶点顺序 |
| `add_faces_from_mesh(mesh, flags, true)` | 第 3 参是**材质**，不是布尔 | 只传 `Geom::PolygonMesh::AUTO_SOFTEN` |
| `PolygonMesh::SMOOTH` | **不存在** | 只用 `AUTO_SOFTEN` |
| `PolygonMesh.new(n_pts,n_faces)` | 是**预分配容量** | 索引**从 1 开始** |
| 空 `Group` | **会被自动删除** | 先塞临时线再放实例 |
| `Geom::Vector3d#*` 标量 | 不收 | `tscale` |
| `Face#material=` 逐面赋 | 43264 面要 **238 秒** | 走 `add_faces_from_mesh` 材质参数 |
| `su_hide_edges` | 极慢（8 万面 6 分钟） | 超 3 万面改策略 |
| 从脚本里控制 Ruby 控制台 | — | `SKETCHUP_CONSOLE.visible?` / `.show` / `.hide` / `.clear`（官方支持） |
| 3D 文字 | — | `ents.add_3d_text(str, align, font, bold, italic, height, tolerance, z, filled, depth)`，10 参 |
| `add_dimension_linear` 五参版 | 报 `ArgumentError: Invalid arguments` | 只用 **3 参** `add_dimension_linear(p1,p2,offset_vec)`，返回 `DimensionLinear`，`text=` 可改字 |
| `add_dimension_radial` | 实测是 **2 参** | 4 参报 `wrong number of arguments (given 4, expected 2)` |
| `add_section_plane(pts_array, vec)` | 报 `TypeError: can't convert Point3d into Float` | 用 **2 参** `add_section_plane(point, normal_vector)` |
| `Layout::SketchUpModel.new(path)` | 报 `expected 2` | 需 2 参，第 2 参待确认（可能是 page 或 entities） |

### 3.1 坐标与变换三大坑
1. **组内坐标 ≠ 世界坐标**：`add_group` 会把组原点移到包围盒角点，组内 `v.position` 全部偏移。
   自检/赋材质必须 `pt.transform(g.transformation)`。
2. **嵌套子组不递归**：`g.entities.grep(Face)` 只查直接子级，结果全 0。
   必须 `walk_geo(ent, tr * c.transformation)` 累乘变换。
3. **共面合并**：`add_face` 与已有面共面 → `RuntimeError: Could not create Face`；
   螺栓头贴板底会被合并成零厚消失；φ12 杆插进 φ10.2 孔会切掉孔壁（孔壁只剩 16 段）。
   **一律留 0.2~0.3 缝 或 缩小直径 或 抬 0.5**。

---

## 4. 建模范式（选型决策树）

| 要画什么 | 用什么 | 要点 |
|---|---|---|
| 方体、墙洞、箱体 | `add_face` + `pushpull` | 带洞墙**分段拼**，不用布尔 |
| 等截面长条（型钢/柱/梁） | 截面多边形 `add_face` + `pushpull(长度)` | 9 件含圆角 0.07s、34 面/件，最快 |
| 弯管、螺旋、膛线 | `su_arc_point(s,alpha,r,r_center)`，中心线 `phi=s/r_center` | 螺旋相位用 `% period` |
| 复杂曲面 | 每段一个 `Geom::PolygonMesh` + `add_faces_from_mesh` 传材质 | **绝不逐面赋材质** |
| 参数化变形（莫比乌斯/克莱因） | 按参数生成顶点网格 | 注意三角面绕序，同块板深浅两半 → 按朝外方向 `f.reverse!` |
| 刚体摆放 | `transform_entities(tr, ents)` | tr 由多个 `Transformation.rotation` 相乘 |
| 表面浮雕/贴曲面的装饰 | 传**宿主轮廓 r(z)** + 外凸量 | 不能用自身固定半径 |
| 边线平滑 | 相邻面夹角 **< 25°** 才设 `smooth/soft` | 折角必须保持锐利 |

### 4.1 型钢默认截面（GB/T 706）
- **10# 槽钢**：h=100 b=48 d=5.3 t=8.5 r=8.5，12.74 cm²，**10.007 kg/m**
- **截面朝向陷阱**：`h=100` 是**腹板高度**方向。开口朝下后**总高 = d + b = 53.3**，
  横向宽 100，底面只剩两条 **8.5 宽**的翼缘端面。**别把 53.3 记成 58.3 或 100**。
- **50 角钢**：50×50×5；做底座常用「两根背拼」→ 100 宽顶面 + 50 高围挡

---

## 5. 出图与取景

### 5.1 取景必须自己算，不用 `zoom_extents`
`zoom_extents` 会破坏 up 向量。用 `fit_cam`（su_kit.rb）二分反解距离：
```ruby
fit_cam(view, bmin, bmax, az, el, fov, aspect)
# 实测 az38 el26 fov34 → 距离 4599，一次到位、构图居中
```
- **SK 的 `camera.fov` 是竖向视场**：`fov = 2·atan(max(v_ndc, h_ndc/aspect))`
- 深度感配方：槽深/槽宽 < 1:2 时，俯角 **35~40°**、距离 ≈ **3 倍槽宽**
- 超高扁构件要显厚度：**30° 俯角 + 远距小视场（fov 32）+ 15:30 斜光**（50° 俯角只能看布局）
- 正交俯视（平面图）：`camera.perspective = false` + `camera.height =`（内部单位），可按 px/mm 定量标注

### 5.2 出图必查三条
1. **边线不能全隐藏**：`e.hidden=true` 会把浅槽渲成一整块平板 → 展示图**必须放硬边**
2. **薄板 + shadows = 条纹伪影** → 展示图关阴影：`shadow_info['DisplayShadows']=false`
3. **背景分界线**：设 `BackgroundColor=SkyColor=GroundColor` + `DrawGround=false` +
   `DrawUnderground=false` 仍可能留淡带 → **后处理** `scripts/clean_bg.py`
   （r,g,b 三值差 ≤4 且 ≥225 的像素刷白）

---

## 6. 出图故障排查（三段法，别乱试）

**症状：出图一片纯背景**

1. `zoom_extents` 后出图对照 → **有内容**说明模型/图层正常，问题在**相机参数**
2. 检查 `pages` / 图层可见性 / 是否有 `hidden`
3. 检查**相机单位**：`mm * U` 还是 `mm / U`（÷U 会到 258 米外）

其他：
- **面明显发白** → 先补 `back_material`；补了 0 处说明是高光不是破面
- **`add_face` 返回 nil** → 圆心落在已有环形面上。正解：按「与该圆边相邻 + 法向水平 +
  同 z + 面积最小」挑面。注意：圆套在已有小孔外圈时得到的是**环形面（48 边）**
- **`tslot_cut` 在没板的位置也能 `add_face` 成功** → 孔位正确性不能靠「建面成功」判断，
  只能靠参数 + 面 bbox 复核
- **孔壁数判据**：φ10.2 的 24 段圆弧质心距孔心 **5.06**，容差卡 5.0 会漏判 → 放宽到 5.6

---

## 7. 工程案例参数（可复用）

### 7.1 镀锌线槽族库
- 库文件：`tray_lib.rb`（路径/扫掠/取景）、`tray_fit.rb`（钣金拼装）、
  `tray_family.rb`（400×200）、`tray_300.rb`（300×150）、`annotate_300.py`、`tray_wrap.rb`
- 生成器：`tplate/twall/tfloor/tpoly_floor/twall_loop/tslot_cut/tslot_row/toffset2d/tband2d`
- 拼装器：`fit_straight / fit_bend_chamfer / fit_tee_h / fit_tee_v / fit_cross_h / fit_offset_bend`
- **开孔铁律**：`pushpull` 在多面拼的板盒上只做**盲孔** → 前后表面各 `add_face(loop)` 再
  `erase!`，手补孔壁。腰圆上下半圆圆心必须 `±half`。
- 自检常数（w=300,d=150,ls=290）：四通底板 **663000 mm²**；弯通底板 **365250 mm²**；
  短边侧板 y[450,740] 长 290、面积 42920。四通：16 点 CCW 十字凹多边形，
  槽口边 [0,4,8,12]、斜切边 [2,6,10,14]、四口 24 孔。

### 7.2 蓄电池散力架 + 可调底座（3000×1800，1.5t）
- 脚本：`scripts/rack_adj.rb`（建模+自检+出图+存盘）／`rack_shots2.rb`（只换机位重出图 ~78s）
  ／`annotate_plan.py`（平面图按深色块质心定位支腿→最小二乘求 px/mm→标尺寸）
- **高度链**：底板 16 + 调节量 h + 螺母 35 + 法兰 14 + 立柱 L + 柱顶板 40 = `105 + h + L`；
  + 槽钢 53.3 = 架顶。L=80 配 M42×132（架顶 253~335）；L=40 配 M42×95（203~253）。
  单腿连续行程极限 ≈ 支腿高 − 81。
- **槽钢↔柱顶板栓接**：柱顶板 240×240×40，M12 螺纹孔（φ10.2 深 30）**20 个**：
  长边 `(cx±60, cy)`、角部 `(cx, cy±75/±105)`。槽钢腹板 φ24 沉孔深 4.2 + φ13.5 通孔；
  腹板底面焊 **40×40×8 加强垫板**（沉孔挖剩 1.1 必须补强）；**M12×90 沉头内六角**穿空腔 48 拧入 30。
- **槽钢↔槽钢**：T 形节点 **8 块连接板**（220×220×10 ×6、300×220×10 ×2），
  M12×45 从下往上穿 + 平垫 + 螺母；角部 4 块 **150×150×8 三角角撑**；长边 4 块 -6 端封板。
- **Tr42×7 梯形螺纹**：大径 42、小径 35、本体 φ34、18.86 圈、24 段/圈。
  牙型 `frac=[0,0.18,0.42,0.62]`、`rad=[r_root,r_crest,r_crest,r_root]`，角度 `ang0+2π·frac[k]`。
  螺母单独成组 + **达克罗浅色**，否则与发黑螺杆分不清。
- **承载力核算（仅为该次建模的参数演算示例，非工程结论）**：自重 389.8kg + 电池 2500kg = 28.9kN；
  楼板面荷载 5.35（标准）/6.96（设计）kN/m² 与 20 kN/m² 的关系约为 35%；
  底板局部承压 100 kPa vs C25 11900 kPa（约 0.8%）；抗冲切 5.78 kN vs 120.9 kN（约 4.8%）。
  ⚠️ 这些数字是**特定假设条件下的演算记录**，不是安全结论，严禁用于任何真实工程的承载判定。
  **概念要点**：底板接触压力**不能**直接与楼板均布面荷载比较，要走冲切/局部承压（由注册结构工程师核算）。
- **可调支腿 + 刚性联系梁不兼容**：调一条腿会牵动其余腿。正解：先调平 → 二次灌浆固化 →
  再装联系梁；梁端开**竖向腰圆孔（±30）**吸收残余高差。施工顺序必须写进图纸。

### 7.3 现场实物参照（学到的做法）
- **50 角钢设备底座**：顶框两根角钢背拼（外圈立肢朝下、内圈朝上）→ 100 宽顶面 +
  50 高内侧围挡；立柱 □100；底框 4 根角钢围成封闭地梁。
  **焊朝外、栓朝可操作侧**；螺栓**一律朝下**（人蹲下可拧）。
  ⚠️ 不照抄：它底面零固定（无膨胀螺栓）、定高焊死、50 角钢做 3m 跨抗扭差。
- **C 型钢可调支架**：侧板一排竖向椭圆孔（档距 50），**只能分级调高（精度 ±5）**，
  够不到静电地板 ±2 → **反证 Tr42 螺杆连续微调是必要的**。

### 7.4 LayOut 工程图链路（2026-12-04 实测打通，重大能力）

**关键发现：`Layout` 模块在 SK 进程内完整存在**，不用另开 LayOut GUI 就能生成工程图。
常量包含 `Document / Page / Entities / LinearDimension / AngularDimension / Label / Table /
SketchUpModel / AutoTextDefinition / Layer / Layers / PageInfo / ConnectionPoint` 等。

实测通过（`scripts/api_probe3~6.rb`，日志在 `bg/log/api_probe*.log`）：

```ruby
doc = Layout::Document.new          # => Layout::Document
pg  = doc.pages.first               # => Layout::Page，初始 count=1
es  = pg.entities                   # => Layout::Entities
doc.units = ...                     # 有 units= setter
doc.save('out.layout')              # ✅ 成功，实测 3847 字节
```

- `doc` 方法：`add_entity / remove_entity / shared_entities / pages / page_info / units= / save`
- `page` 方法：`entities / nonshared_entities / name= / name`
- `Layout::SketchUpModel.new(path)` **需 2 参**（1 参报 expected 2），第 2 参待确认
- `Layout::Entities` 没有常规 `add_*` 方法（要靠 `doc.add_entity` 或专用构造器）

**意义**：以前尺寸链/BOM/剖视靠 PIL 后处理，不是真工程图；现在可以在 SK 进程里
直接产出 `.layout`，里面是可编辑的标注对象。**这是补齐"正规工程出图"的起点。**

**待办**：确认 `SketchUpModel` 第 2 参 → 插入 SK 模型视图 → 加尺寸/标签 → 导出 PDF。

`su_kit.rb` 已新增：`adim`（线性标注）/ `atext`（屏幕文字）/ `asection`（剖切面）/ `alayout`（建文档）。

---

## 8. 每次任务的固定收尾（8 步，不用等用户提）

1. 几何自检（面积/法线/尺寸/孔数/高度链）
2. 多角度目检（整体 + 特写 + 仰视 + 平面，至少 4 张）
3. 净化背景（`clean_bg.py`）+ 必要的标注（`annotate_*.py`）
4. 归档到 `SK_OUT\`，命名 `项目_部位_{视角}.png`
5. 存 `.skp` 并校验是有效 ZIP
6. 提炼 **1~3 条**新经验 → 写入本手册对应章节
7. 在 `90-changelog.md` 记一行（日期 + 学到的 + 影响）
8. 当日日志追加到项目 `.workbuddy/memory/YYYY-MM-DD.md`

---

## 9. 落盘纪律（元规则，R12 的执行细则）

**判定标准**：一条知识如果只在本次对话里存在，就等于**不存在**。

| 知识类型 | 落到哪 |
|---|---|
| 会导致返工的设计规则 | 本手册 **§1 硬规则**（编号递增） |
| SK API 差异 / 报错 | 本手册 **§3 速查表** |
| 建模套路、参数化方法 | 本手册 **§4 / §7** |
| 出图、取景、排查 | 本手册 **§5 / §6** |
| 快捷键、界面操作 | `70-shortcuts.md` |
| 具体工程案例的全部参数 | 本手册 **§7** + 对应脚本 |
| 可复用的函数 | `su_kit.rb`（写成代码，不是写成描述） |

**优先级：写成代码 > 写成手册 > 写进记忆 > 只在对话里说。**
能固化成 `su_kit.rb` 里一个函数的，绝不写成一段"经验描述"——因为函数不会记错。

---

## 10. 文件索引

| 文件 | 作用 |
|---|---|
| `references/MASTER.md` | **本文件，主手册，唯一真相源** |
| `references/90-changelog.md` | 知识增量流水账（每次学新东西加一行） |
| `references/70-shortcuts.md` | 快捷键与提效清单（22 条原生 + Shift+R 等） |
| `scripts/su_kit.rb` | 技能库：p3 / abox / acyl / ahex / adrill / asink / acam / fit_cam / walk_geo / bb_mm / smooth_edges / set_bg / purge_all / rlog 等 |
| `scripts/su_common.rb` | 公共建模函数（材质、棱柱、圆面、扫掠网格、保存） |
| `scripts/bg_boot.rb` + `su_bg_server.rb` + `su_bg.py` | 后台零抢屏通道三件套 |
| `scripts/tray_lib.rb` / `tray_fit.rb` / `tray_family.rb` / `tray_300.rb` | 镀锌线槽族库与总装出图 |
| `scripts/rack_adj.rb` / `rack_shots2.rb` | 散力架可调底座建模、自检、出图 |
| `scripts/clean_bg.py` / `annotate_plan.py` / `annotate_300.py` | 背景净化与平面图自动标注 |
| `SKILL.md` | **Agent 加载入口**（换模型后的第一道保险） |

> 说明：手册中提到的 `run_in_console.py`、`win_enum.py`、`t300_wrap.rb`、`api_probe*.rb`、
> `baroque_*`、`penrose_*` 等为原型阶段的辅助/一次性脚本，未随本技能包发布，
> 文中仅作方法说明，不代表包内可用文件。可用文件以本表为准。
