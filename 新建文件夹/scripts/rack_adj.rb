# ---- [skill] 路径自适配：无需绑定任何个人机器 ----
# 用法：把本技能包放到任意目录，设置环境变量 SK_KB 指向一个可写工作目录即可。
# 未设置时回退到脚本所在目录，保证解压即用。
SK_KB ||= ENV['SK_KB'] || File.expand_path('.', __dir__)
# ---- [skill] end ----
SK_OUT ||= ENV['SK_OUT'] || File.join(SK_KB, 'out')

# ============================================================
# rack_adj.rb v2 — 蓄电池散力架 3000x1800 + 可调高度支撑座（6 套）
#   散力架：10# 槽钢开口朝下、腹板朝上，顶部连续平面
#   支腿：锚固底板240x240x16 + M42 螺纹升降螺杆 + M42 调节螺母
#         + 立柱法兰 + □140x140x8 立柱 + 柱顶板240x240x40
#   调节：螺母在螺纹杆上升降，螺杆上端藏在立柱内腔
#   高度：leg = 16 + h + 35 + 14 + L + 40 = 105 + h + L
#   本模型：L=80, h=61.7 -> leg=246.7，架顶 246.7+53.3 = 300.0
#
#   v2 改动（用户 2026-12-04 指出）：
#   1) 柱顶板 200x200x30 -> 240x240x40，M12 螺纹孔改到槽钢腹板正上方
#   2) 槽钢腹板 φ24 沉孔 + M12x90 沉头内六角螺栓拧入柱顶板（20 处）
#      腹板底面焊 40x40x8 加强垫板补强沉孔削弱
#   3) 槽钢 T 形节点 8 块 220x220x10 连接板 + M12x45 螺栓（内腔拧螺母）
#      共 36 个 —— 解决"槽钢与槽钢只是端面碰"
#   4) M42 螺杆车制 Tr42x7 梯形螺纹（18 圈），本体 φ34
#   5) 螺母内孔 φ43 + 孔口 φ47x2 倒角
# ============================================================
require 'sketchup'

LOG = File.join(SK_KB, 'rack_log.txt')
File.delete(LOG) if File.exist?(LOG)

def rlog(s)
  File.open(LOG, 'a') { |f| f.puts('[' + Time.now.strftime('%H:%M:%S') + '] ' + s.to_s) }
rescue StandardError
  nil
end

rlog('=== rack_adj v2 start ===')

U = 1.0 / 25.4

# ---------- 槽钢 10# GB/T 706 ----------
CH_H  = 100.0                # 横向宽（= 标准槽钢腹板高 h）
CH_B  = 48.0                 # 翼缘高（= 标准翼缘宽 b）
CH_D  = 5.3                  # 腹板厚
CH_T  = 8.5                  # 翼缘厚
CH_R  = 8.5
CH_Z  = CH_D + CH_B          # 53.3 总高（开口朝下）

FL = 3000.0
FW = 1800.0

# ---------- 柱顶板 240x240x40 ----------
TPW  = 240.0
TPT  = 40.0
CP_D = 10.2                  # M12 螺纹底孔
CP_DEPTH = 30.0              # 螺纹深度

# ---------- 可调支腿 ----------
BPW   = 240.0
BPT   = 16.0
ROD_ROOT = 34.0              # 螺杆本体直径
ROD_MAJ  = 42.0              # 螺纹大径
ROD_MIN  = 35.0              # 螺纹小径
ROD_P    = 7.0               # 螺距 Tr42x7
ROD_L = 132.0
NUT_AF = 65.0
NUT_H  = 35.0
NUT_D  = 43.0                # 螺母内孔（> 螺纹大径 1mm）
FLG_W  = 160.0
FLG_T  = 14.0
FLG_H  = 46.0
COL_W  = 140.0
COL_T  = 8.0
LT     = 80.0                # 立柱长
HADJ   = 61.7                # 螺母底面距底板上表面

BOLT_D = 12.0
BOLT_AG = 180.0
BOLT_HOLE = 14.0

# 槽钢-柱顶板 沉头螺栓
CB_D   = 12.0                # M12
CB_HEAD = 24.0               # 沉头 φ24
CB_SINK = 4.2                # 沉孔深（腹板 5.3 留 1.1 台阶）
CB_OFF = 60.0                # 长边孔距支腿中心 ±60
SBO_1  = 75.0                # 短边孔距 ±75
SBO_2  = 105.0               # 短边孔距 ±105

# 节点连接板
NP_T   = 10.0                # 厚
NP_GAP = 0.05                # 与翼缘底面的缝（避免共面）
NB_D   = 12.0                # M12
NB_HEAD_H = 7.5
NB_NUT_H  = 10.0

# ---------- 关键高度 ----------
Z_NUT   = BPT + HADJ                   # 77.7
Z_FLG   = Z_NUT + NUT_H                # 112.7
Z_COL   = Z_FLG + FLG_T                # 126.7
Z_TP    = Z_COL + LT                   # 206.7 柱顶板底面
LEG_Z   = Z_TP + TPT                   # 246.7 柱顶板顶面 = 槽钢底面
RAIL_Z  = LEG_Z
TOP_Z   = RAIL_Z + CH_Z                # 300.0

# ---------- 6 个支腿位置 ----------
LEGS = [
  [50.0, 50.0], [1550.0, 50.0], [2950.0, 50.0],
  [50.0, 1750.0], [1550.0, 1750.0], [2950.0, 1750.0]
]
CORNERS = [0, 2, 3, 5]       # 角部（有短边经过）
MIDS    = [1, 4]             # 中段（只有长边经过）

# ============================================================
# 基础几何函数
# ============================================================
def p3(x, y, z)
  Geom::Point3d.new(x * $u, y * $u, z * $u)
end

$u = U
ZAXIS = Geom::Vector3d.new(0, 0, 1)

def abox(ents, x0, y0, z0, dx, dy, dz, log_tag = nil)
  pts = [p3(x0, y0, z0), p3(x0 + dx, y0, z0), p3(x0 + dx, y0 + dy, z0), p3(x0, y0 + dy, z0)]
  f = ents.add_face(pts)
  unless f
    rlog('!! box face nil ' + log_tag.to_s)
    return false
  end
  f.reverse! if f.normal.z < 0.0
  f.pushpull(dz * U)
  true
rescue StandardError => e
  rlog('!! box err ' + log_tag.to_s + ' ' + e.class.to_s + ' ' + e.message)
  false
end

# 圆面挑面：圆落在已有面（尤其套在已有小孔外圈变成环形面）时 add_face 返回 nil
def apick(e, zref, tol = 0.6)
  cand = e.map(&:faces).flatten.uniq.select do |ff|
    ff.normal.z.abs > 0.9 &&
      ff.vertices.all? { |v| (v.position.z / U - zref).abs < tol }
  end
  cand.min_by { |ff| ff.area }
end

def acyl(ents, cx, cy, z0, dia, hh, segs = 24)
  e = ents.add_circle(p3(cx, cy, z0), ZAXIS, dia * 0.5 * U, segs)
  f = ents.add_face(e) || apick(e, z0)
  unless f
    rlog('!! cyl face nil @' + cx.round(1).to_s + ',' + cy.round(1).to_s)
    return false
  end
  f.reverse! if f.normal.z < 0.0
  f.pushpull(hh * U)
  true
rescue StandardError => e
  rlog('!! cyl err ' + e.class.to_s + ' ' + e.message)
  false
end

def ahex(ents, cx, cy, z0, af, hh)
  r = af / Math.sqrt(3.0)
  pts = (0...6).map do |k|
    ang = k * 60.0 * Math::PI / 180.0
    p3(cx + r * Math.cos(ang), cy + r * Math.sin(ang), z0)
  end
  before = ents.to_a
  f = ents.add_face(pts)
  if f.nil?
    es = (ents.to_a - before).select { |x| x.is_a?(Sketchup::Edge) }
    f = es.map(&:faces).flatten.uniq.find { |ff| ff.edges.length == 6 } if es.length == 6
  end
  unless f
    rlog('!! hex face nil @' + cx.round(1).to_s + ',' + cy.round(1).to_s)
    return false
  end
  f.reverse! if f.normal.z < 0.0
  f.pushpull(hh * U)
  true
rescue StandardError => e
  rlog('!! hex err ' + e.class.to_s + ' ' + e.message)
  false
end

def adrill(ents, cx, cy, cz, dia, depth, tag = '')
  e = ents.add_circle(p3(cx, cy, cz), ZAXIS, dia * 0.5 * U, 24)
  f = ents.add_face(e) || apick(e, cz)
  unless f
    rlog('!! drill nil @' + cx.round(1).to_s + ',' + cy.round(1).to_s + ' ' + tag)
    return false
  end
  f.reverse! if f.normal.z < 0.0
  f.pushpull(-depth * U)
  true
rescue StandardError => e
  rlog('!! drill err ' + tag + ' ' + e.class.to_s + ' ' + e.message)
  false
end

# 沉孔：先 φd_bot 通孔，再 φd_top 沉孔深 depth
def asink(ents, cx, cy, z_top, d_bot, d_top, depth, tag = '')
  return false unless adrill(ents, cx, cy, z_top, d_bot, CH_D + 0.6, tag + '_th')
  e = ents.add_circle(p3(cx, cy, z_top), ZAXIS, d_top * 0.5 * U, 24)
  f = ents.add_face(e) || apick(e, z_top)
  unless f
    rlog('!! sink nil ' + tag)
    return false
  end
  f.reverse! if f.normal.z < 0.0
  f.pushpull(-depth * U)
  true
rescue StandardError => e
  rlog('!! sink err ' + tag + ' ' + e.class.to_s + ' ' + e.message)
  false
end

# 槽钢截面（局部 a=横向, b=竖向）
def ch_pts
  hw = CH_H / 2.0
  fb = hw - CH_T
  z1 = CH_B
  z2 = CH_B + CH_D
  p = []
  p << [-hw, 0.0]
  p << [-hw, z1]
  p << [-hw, z2]
  p << [ hw, z2]
  p << [ hw, z1]
  p << [ hw, 0.0]
  p << [ fb, 0.0]
  p << [ fb, z1 - CH_R]
  4.times do |k|
    ang = (k + 1) * 22.5 * Math::PI / 180.0
    p << [fb - CH_R + CH_R * Math.cos(ang), z1 - CH_R + CH_R * Math.sin(ang)]
  end
  p << [-(fb - CH_R), z1]
  4.times do |k|
    ang = (90.0 + (k + 1) * 22.5) * Math::PI / 180.0
    p << [-(fb - CH_R) + CH_R * Math.cos(ang), z1 - CH_R + CH_R * Math.sin(ang)]
  end
  p << [-fb, 0.0]
  p
end

def build_channel(ents, ox, oy, len, dir, z0)
  pts = ch_pts
  p3d = if dir == :x
          pts.map { |a, b| p3(ox, oy + a, z0 + b) }
        else
          pts.map { |a, b| p3(ox + a, oy, z0 + b) }
        end
  f = ents.add_face(p3d)
  unless f
    rlog('!! channel nil ' + dir.to_s)
    return false
  end
  want = (dir == :x) ? Geom::Vector3d.new(1, 0, 0) : Geom::Vector3d.new(0, 1, 0)
  f.reverse! if f.normal.dot(want) < 0.0
  f.pushpull(len * U)
  true
rescue StandardError => e
  rlog('!! channel err ' + e.message)
  false
end

# Tr42x7 梯形螺纹：螺旋牙型扫掠
def build_thread(ents, cx, cy, z0, len, r_root, r_crest, pitch, segs = 24)
  turns = len / pitch
  n = (turns * segs).round
  seg_len = len / n.to_f
  frac = [0.0, 0.18, 0.42, 0.62]
  rad  = [r_root, r_crest, r_crest, r_root]
  mesh = Geom::PolygonMesh.new(n * 4 + 8, n * 4 + 8)
  rows = []
  (0..n).each do |i|
    z_base = i * seg_len
    ang0 = 2.0 * Math::PI * i / segs
    row = []
    4.times do |k|
      zk = z_base + frac[k] * pitch
      ang = ang0 + 2.0 * Math::PI * frac[k]
      row << mesh.add_point(Geom::Point3d.new(
        (cx + rad[k] * Math.cos(ang)) * U,
        (cy + rad[k] * Math.sin(ang)) * U,
        (z0 + zk) * U))
    end
    rows << row
  end
  made = 0
  (0...n).each do |i|
    a = rows[i]
    b = rows[i + 1]
    4.times do |k|
      k2 = (k + 1) % 4
      mesh.add_polygon(a[k], a[k2], b[k2], b[k])
      made += 1
    end
  end
  ents.add_faces_from_mesh(mesh, Geom::PolygonMesh::AUTO_SOFTEN, $mat_rod)
  made
end

# 长边腹板螺栓孔位：靠近端部时整体内移，避免超出槽钢端头
def rail_holes(cx, cy)
  lo = 20.0
  hi = 2980.0
  xs = if cx - CB_OFF < lo
         [cx + CB_OFF, cx + CB_OFF + 55.0]
       elsif cx + CB_OFF > hi
         [cx - CB_OFF, cx - CB_OFF - 55.0]
       else
         [cx - CB_OFF, cx + CB_OFF]
       end
  xs.map { |x| [x, cy] }
end

# ============================================================
# 材质
# ============================================================
model = Sketchup.active_model
ents = model.entities
ents.clear!
begin; model.definitions.purge_unused; rescue StandardError; end
begin; model.materials.purge_unused; rescue StandardError; end

t0 = Time.now

$mat_rail = model.materials['Q235A 型钢 喷金属漆'] || model.materials.add('Q235A 型钢 喷金属漆')
$mat_rail.color = Sketchup::Color.new(176, 182, 188)
$mat_leg = model.materials['Q235A 支腿 喷金属漆'] || model.materials.add('Q235A 支腿 喷金属漆')
$mat_leg.color = Sketchup::Color.new(146, 153, 160)
$mat_base = model.materials['Q235A 锚固底板 热浸锌'] || model.materials.add('Q235A 锚固底板 热浸锌')
$mat_base.color = Sketchup::Color.new(104, 112, 122)
$mat_rod = model.materials['M42 螺杆 发黑'] || model.materials.add('M42 螺杆 发黑')
$mat_rod.color = Sketchup::Color.new(62, 68, 76)
$mat_bolt = model.materials['螺栓 8.8级 达克罗'] || model.materials.add('螺栓 8.8级 达克罗')
$mat_bolt.color = Sketchup::Color.new(118, 124, 132)
mat_rail = $mat_rail

# ============================================================
# 1. 散力架 —— 9 件槽钢
# ============================================================
rack_before = ents.to_a

specs = [
  [0.0,    50.0,   FL,    :x, '长边1'],
  [0.0,  1750.0,   FL,    :x, '长边2'],
  [50.0,  100.0, 1600.0, :y, '短边1'],
  [2950.0, 100.0, 1600.0, :y, '短边2'],
  [1000.0, 100.0, 1600.0, :y, '横梁1'],
  [2000.0, 100.0, 1600.0, :y, '横梁2'],
  [100.0,  900.0,  850.0, :x, '纵梁1'],
  [1050.0, 900.0,  900.0, :x, '纵梁2'],
  [2050.0, 900.0,  850.0, :x, '纵梁3']
]
specs.each do |ox, oy, len, dir, nm|
  ok = build_channel(ents, ox, oy, len, dir, RAIL_Z)
  rlog(format('槽钢 %-6s %5.0f,%5.0f len=%5.0f %s %s', nm, ox, oy, len, dir, ok ? 'ok' : '!!'))
end

# ---------- 伞衣架连接孔（长边腹板 8 个）----------
n_umb = 0
[50.0, 1750.0].each do |cy|
  [200.0, 300.0, 2700.0, 2800.0].each do |cx|
    n_umb += 1 if adrill(ents, cx, cy, TOP_Z, 13.5, CH_D, 'umb')
  end
end
rlog('伞衣架孔 ' + n_umb.to_s + ' / 8')

# ---------- 电池柜固定孔（长边腹板 8 个，M12）----------
# 电池柜落座后用 M12 螺栓锁定，杜绝"柜子只是放在架面上、一推就滑"
# 螺栓头朝上（在柜内），平垫 + 螺母在槽钢腔内 —— 腔向下敞开，从下方伸套筒紧固
# 孔位避开 20 个沉头孔与 8 个伞衣架孔：与沉头孔最小净距 235，与伞衣架孔 100
BC_XS = [400.0, 1100.0, 1900.0, 2600.0]
BC_YS = [50.0, 1750.0]
n_bc = 0
bc0 = ents.to_a
BC_XS.each do |bx|
  BC_YS.each do |by|
    next unless adrill(ents, bx, by, TOP_Z, 13.5, CH_D, 'BC')
    zw = TOP_Z - CH_D                                     # 294.7 腹板底面
    acyl(ents, bx, by, zw - 3.0, 24.0, 3.0, 16)           # 平垫 φ24x3
    ahex(ents, bx, by, zw - 3.0 - 10.8, 19.0, 10.8)       # M12 螺母（对边 19 高 10.8）
    acyl(ents, bx, by, zw - 3.0 - 10.8, 12.0, CH_D + 13.8, 16)  # 螺杆 φ12，顶与架面齐平
    n_bc += 1
  end
end
if n_bc > 0
  g_bc = ents.add_group(ents.to_a - bc0)
  g_bc.name = '电池柜M12固定螺栓8'
  g_bc.material = $mat_bolt
  g_bc.entities.grep(Sketchup::Face).each { |f| f.back_material = $mat_bolt }
end
rlog('电池柜固定孔 ' + n_bc.to_s + ' / 8')

# ---------- 角部角撑：150x150x8 三角板，嵌在角部内腔，连接长边与短边 ----------
# 纯拉伸三角棱柱，顶面留 0.5 缝避免与腹板底面共面
GUSSET_LEG = 150.0
GUSSET_T   = 8.0
n_gs = 0
[[100.0, 100.0, 1, 1], [2900.0, 100.0, -1, 1],
 [100.0, 1700.0, 1, -1], [2900.0, 1700.0, -1, -1]].each do |gx, gy, dx, dy|
  pts = [p3(gx, gy, RAIL_Z + 0.5), p3(gx + dx * GUSSET_LEG, gy, RAIL_Z + 0.5),
         p3(gx, gy + dy * GUSSET_LEG, RAIL_Z + 0.5)]
  f = ents.add_face(pts)
  next unless f
  f.reverse! if f.normal.z < 0.0
  f.pushpull((CH_B - 1.0) * U)
  n_gs += 1
end
rlog(format('角部角撑 %d / 4 块 %.0fx%.0fx%.0f', n_gs, GUSSET_LEG, GUSSET_LEG, GUSSET_T))

# ---------- 长边外露端封板 -6（封住槽钢开口端，不影响包络）----------
n_ep = 0
[[-6.0, 50.0, 5.5], [-6.0, 1750.0, 5.5],
 [3006.0, 50.0, -5.5], [3006.0, 1750.0, -5.5]].each do |ex, ey, el|
  n_ep += 1 if build_channel(ents, ex, ey, el, :x, RAIL_Z)
end
rlog(format('长边端封板 %d / 4 块 -6', n_ep))

# ============================================================
# 2. 槽钢 -> 柱顶板 沉头螺栓孔（20 个）+ 腹板加强垫板
# ============================================================
HOLES_RAIL = []          # [x, y, 所属支腿序号]
LEGS.each_with_index do |(cx, cy), li|
  rail_holes(cx, cy).each { |hx, hy| HOLES_RAIL << [hx, hy, li] }
  next unless CORNERS.include?(li)
  sy = (cy < 900.0) ? 1.0 : -1.0
  HOLES_RAIL << [cx, cy + sy * SBO_1, li]
  HOLES_RAIL << [cx, cy + sy * SBO_2, li]
end
n_cb = 0
HOLES_RAIL.each do |hx, hy, _li|
  n_cb += 1 if asink(ents, hx, hy, TOP_Z, 13.5, CB_HEAD, CB_SINK, 'CB')
end
rlog('槽钢腹板沉孔 ' + n_cb.to_s + ' / ' + HOLES_RAIL.length.to_s)

# 腹板底面 40x40x8 加强垫板（补强 φ24 沉孔削弱）
n_pad = 0
HOLES_RAIL.each do |hx, hy, _li|
  ok = abox(ents, hx - 20.0, hy - 20.0, RAIL_Z + CH_B - 8.0, 40.0, 40.0, 8.0, 'PAD')
  next unless ok
  n_pad += 1 if adrill(ents, hx, hy, RAIL_Z + CH_B - 8.0, 13.5, 8.0, 'PAD')
end
rlog('腹板加强垫板 ' + n_pad.to_s + ' / ' + HOLES_RAIL.length.to_s)

# ---------- 成组 ----------
added = ents.to_a - rack_before
g_rail = ents.add_group(added)
g_rail.name = '蓄电池散力架 10#槽钢 3000x1800 Q235A'
g_rail.material = mat_rail
g_rail.entities.grep(Sketchup::Face).each { |f| f.back_material = mat_rail }
rlog('散力架成组 实体 ' + g_rail.entities.count.to_s)

# ============================================================
# 3. 槽钢节点连接板 8 块 + M12 螺栓（解决端面碰、搭接不完整）
# ============================================================
# 每项: [中心x, 中心y, 长x, 长y, [[孔x,孔y],...]]
NODES = [
  # 横梁1/2 下端 <-> 长边1
  [1000.0, 150.0, 220.0, 220.0, [[930.0, 95.75], [1070.0, 95.75], [1045.75, 140.0], [1045.75, 240.0]]],
  [2000.0, 150.0, 220.0, 220.0, [[1930.0, 95.75], [2070.0, 95.75], [1954.25, 140.0], [1954.25, 240.0]]],
  # 横梁1/2 上端 <-> 长边2
  [1000.0, 1650.0, 220.0, 220.0, [[930.0, 1704.25], [1070.0, 1704.25], [1045.75, 1560.0], [1045.75, 1660.0]]],
  [2000.0, 1650.0, 220.0, 220.0, [[1930.0, 1704.25], [2070.0, 1704.25], [1954.25, 1560.0], [1954.25, 1660.0]]],
  # 纵梁1/3 端部 <-> 短边
  [100.0, 900.0, 220.0, 220.0, [[160.0, 854.25], [160.0, 945.75], [95.75, 840.0], [95.75, 960.0]]],
  [2900.0, 900.0, 220.0, 220.0, [[2840.0, 854.25], [2840.0, 945.75], [2904.25, 840.0], [2904.25, 960.0]]],
  # 纵梁1+2 / 纵梁2+3 端部 <-> 横梁（一块板跨横梁）
  [1000.0, 900.0, 300.0, 220.0,
   [[900.0, 854.25], [900.0, 945.75], [1100.0, 854.25], [1100.0, 945.75],
    [954.25, 900.0], [1045.75, 900.0]]],
  [2000.0, 900.0, 300.0, 220.0,
   [[1900.0, 854.25], [1900.0, 945.75], [2100.0, 854.25], [2100.0, 945.75],
    [1954.25, 900.0], [2045.75, 900.0]]]
]

NP_TOP = LEG_Z - NP_GAP          # 246.65 板顶面
NP_BOT = NP_TOP - NP_T           # 236.65 板底面

n_np = 0
n_nb = 0
NP_HOLES = []
node_before = ents.to_a
NODES.each do |nx, ny, sx, sy, hlist|
  ok = abox(ents, nx - sx / 2.0, ny - sy / 2.0, NP_BOT, sx, sy, NP_T, 'NP')
  next unless ok
  n_np += 1
  hlist.each do |hx, hy|
    next unless adrill(ents, hx, hy, NP_TOP, 13.5, NP_T, 'NPH')
    NP_HOLES << [hx, hy]
    # 螺栓：平垫 + 六角头在板下（朝下），杆穿过板(10)+翼缘(8.5)，进内腔
    acyl(ents, hx, hy, NP_BOT - 3.25, 24.0, 3.0, 16)
    ahex(ents, hx, hy, NP_BOT - 3.25 - NB_HEAD_H - 0.25, 19.0, NB_HEAD_H)
    acyl(ents, hx, hy, NP_BOT, NB_D, 45.0, 16)
    # 内腔侧：平垫 φ24x3 + 六角螺母 19 对边 x10
    acyl(ents, hx, hy, 277.0, 24.0, 3.0, 16)
    ahex(ents, hx, hy, 280.0, 19.0, NB_NUT_H)
    n_nb += 1
  end
end
rlog(format('节点连接板 %d / 8 块，螺栓 %d / 36 个', n_np, n_nb))

g_node = ents.add_group(ents.to_a - node_before)
g_node.name = '槽钢节点连接板 8块 + M12螺栓36套'
g_node.material = $mat_rail
g_node.entities.grep(Sketchup::Face).each { |f| f.back_material = $mat_rail }

# ============================================================
# 4. 六套可调支撑座
# ============================================================
# 返回 4 个子组：锚固件 / 螺杆螺母 / 法兰立柱柱顶板 / 沉头螺栓
def build_leg(ents, cx, cy, holes)
  # --- 子组 A：锚固底板 + 膨胀螺栓 ---
  a0 = ents.to_a
  abox(ents, cx - BPW / 2, cy - BPW / 2, 0.0, BPW, BPW, BPT, 'BP')
  [[-1, -1], [1, -1], [1, 1], [-1, 1]].each do |sx, sy|
    adrill(ents, cx + sx * BOLT_AG / 2, cy + sy * BOLT_AG / 2, BPT, BOLT_HOLE, BPT, 'BP')
  end
  [[-1, -1], [1, -1], [1, 1], [-1, 1]].each do |sx, sy|
    bx = cx + sx * BOLT_AG / 2
    by = cy + sy * BOLT_AG / 2
    acyl(ents, bx, by, BPT, 24.0, 3.0, 16)
    ahex(ents, bx, by, BPT + 3.0, 19.0, 10.0)
  end
  ga = ents.add_group(ents.to_a - a0)
  ga.material = $mat_base
  ga.entities.grep(Sketchup::Face).each { |f| f.back_material = $mat_base }

  # --- 子组 B：升降螺杆（Tr42x7 螺纹）+ 调节螺母 ---
  b0 = ents.to_a
  acyl(ents, cx, cy, BPT, ROD_ROOT, ROD_L, 20)
  build_thread(ents, cx, cy, BPT, ROD_L, ROD_MIN * 0.5, ROD_MAJ * 0.5, ROD_P, 24)
  gb = ents.add_group(ents.to_a - b0)
  gb.material = $mat_rod
  gb.entities.grep(Sketchup::Face).each { |f| f.back_material = $mat_rod }

  # --- 子组 B2：调节螺母 M42（六角 65 对边，达克罗浅色，与螺杆区分）---
  b2 = ents.to_a
  ahex(ents, cx, cy, Z_NUT, NUT_AF, NUT_H)
  adrill(ents, cx, cy, Z_NUT + NUT_H, NUT_D, NUT_H, 'NUT')
  adrill(ents, cx, cy, Z_NUT + NUT_H, 47.0, 2.0, 'NUTC')
  gb2 = ents.add_group(ents.to_a - b2)
  gb2.material = $mat_bolt
  gb2.entities.grep(Sketchup::Face).each { |f| f.back_material = $mat_bolt }

  # --- 子组 C：法兰 + 立柱 + 柱顶板（含 M12 螺纹孔）---
  c0 = ents.to_a
  abox(ents, cx - FLG_W / 2, cy - FLG_W / 2, Z_FLG, FLG_W, FLG_W, FLG_T, 'FLG')
  adrill(ents, cx, cy, Z_FLG + FLG_T, FLG_H, FLG_T, 'FLG')
  o = COL_W / 2.0
  i2 = o - COL_T
  abox(ents, cx - o,  cy - o,  Z_COL, COL_T,      COL_W,      LT, 'COLw')
  abox(ents, cx + i2, cy - o,  Z_COL, COL_T,      COL_W,      LT, 'COLe')
  abox(ents, cx - i2, cy - o,  Z_COL, i2 * 2,     COL_T,      LT, 'COLs')
  abox(ents, cx - i2, cy + i2, Z_COL, i2 * 2,     COL_T,      LT, 'COLn')
  abox(ents, cx - TPW / 2, cy - TPW / 2, Z_TP, TPW, TPW, TPT, 'TP')
  tp_ok = 0
  holes.each do |hx, hy|
    tp_ok += 1 if adrill(ents, hx, hy, LEG_Z, CP_D, CP_DEPTH, 'TPH')
  end
  gc = ents.add_group(ents.to_a - c0)
  gc.material = $mat_leg
  gc.entities.grep(Sketchup::Face).each { |f| f.back_material = $mat_leg }

  # --- 子组 D：槽钢 -> 柱顶板 M12x90 沉头内六角螺栓 ---
  d0 = ents.to_a
  holes.each do |hx, hy|
    acyl(ents, hx, hy, TOP_Z - CB_SINK, 23.5, CB_SINK - 0.2, 20)   # 沉头
    adrill(ents, hx, hy, TOP_Z - 0.2, 10.0, 3.0, 'socket')          # 内六角
    acyl(ents, hx, hy, LEG_Z + 0.3, CB_D, CH_B - 0.3, 16)            # 杆（空腔内，孔口留 0.3 缝）
  end
  gd = ents.add_group(ents.to_a - d0)
  gd.material = $mat_bolt
  gd.entities.grep(Sketchup::Face).each { |f| f.back_material = $mat_bolt }

  [ga, gb, gb2, gc, gd, tp_ok]
rescue StandardError => e
  rlog('!! leg err ' + e.class.to_s + ' ' + e.message)
  []
end

leg_groups = []
n_tp = 0
LEGS.each_with_index do |(cx, cy), i|
  hl = HOLES_RAIL.select { |_x, _y, li| li == i }.map { |hx, hy, _li| [hx, hy] }
  subs = build_leg(ents, cx, cy, hl)
  if subs.empty?
    rlog('!! 支腿 ' + (i + 1).to_s + ' 建失败')
    next
  end
  n_tp += subs.pop
  g = ents.add_group(subs)
  nm = format('可调支腿%d L%.0f h%.1f' % [i + 1, LT, HADJ])
  g.name = nm
  leg_groups << g
  rlog(format('支腿%d @%.0f,%.0f 孔 %d 实体 %d', i + 1, cx, cy, hl.length, g.entities.count))
end
rlog('柱顶板 M12 螺纹孔 ' + n_tp.to_s + ' / ' + HOLES_RAIL.length.to_s)

rlog('支腿完成 ' + (Time.now - t0).round(2).to_s + 's')

# ============================================================
# 5. 边平滑（相邻面夹角 < 25 度）—— 递归遍历嵌套组
# ============================================================
def walk_geo(ent, tr, fout, eout)
  ent.entities.each do |c|
    if c.is_a?(Sketchup::Group) || c.is_a?(Sketchup::ComponentInstance)
      walk_geo(c, tr * c.transformation, fout, eout)
    elsif c.is_a?(Sketchup::Face)
      fout << [c, tr]
    elsif c.is_a?(Sketchup::Edge)
      eout << c
    end
  end
end

all_groups = [g_rail, g_node] + leg_groups
all_faces = []
all_edges = []
all_groups.each { |g| walk_geo(g, g.transformation, all_faces, all_edges) }

nsm = 0
all_edges.each do |e|
  fe = e.faces
  next if fe.length != 2
  ang = fe[0].normal.angle_between(fe[1].normal)
  if ang < 25.0 * Math::PI / 180.0
    e.smooth = true
    e.soft = true
    nsm += 1
  end
end
rlog(format('边平滑 %d / %d  面 %d', nsm, all_edges.length, all_faces.length))

# ============================================================
# 6. 自检
# ============================================================
begin
  fs = []
  fw = []
  all_faces.each do |f, tr|
    fs << f
    ps = f.vertices.map { |v| v.position.transform(tr) }
    fw << [f,
           ps.map { |p| p.z / U },
           f.area / (U * U),
           ps.map { |p| p.x / U },
           ps.map { |p| p.y / U }]
  end

  bb = Geom::BoundingBox.new
  all_groups.each { |g| bb.add(g.bounds) }
  mn = bb.min.to_a.map { |v| (v / U).round(2) }
  mx = bb.max.to_a.map { |v| (v / U).round(2) }
  rlog(format('CHK|包络 X %.1f..%.1f (%.1f)  Y %.1f..%.1f (%.1f)  Z %.1f..%.1f (%.1f)',
              mn[0], mx[0], mx[0] - mn[0], mn[1], mx[1], mx[1] - mn[1],
              mn[2], mx[2], mx[2] - mn[2]))

  # 底板底面 6 块各 4 内环
  bot = fw.select do |f, zs, ar, _x, _y|
    f.normal.z < -0.99 && zs.all? { |z| z.abs < 0.3 } && (ar - 56984).abs < 80
  end
  bl = bot.map { |f, *| f.loops.length - 1 }
  rlog(format('CHK|底板底面 %d 块 内环 %s 合计 %d 膨胀螺栓孔 %s',
              bot.length, bl.inspect, bl.sum,
              (bot.length == 6 && bl.all? { |c| c == 4 }) ? 'OK' : '!!'))

  # 立柱内腔
  cav = fw.select do |_f, zs, ar, _x, _y|
    zs.all? { |z| (z - Z_COL).abs < 0.4 } && (ar - 15376).abs < 60
  end
  rlog(format('CHK|立柱内腔 %d 块 期望 6 %s', cav.length, cav.length == 6 ? 'OK' : '!!'))

  # 柱顶板 M12 螺纹孔：深 30（Z_TP .. LEG_Z），每孔 24 段
  walls = fw.select do |f, zs, _ar, xs, ys|
    f.normal.z.abs < 0.05 && zs.min > Z_TP - 0.4 && zs.max < LEG_Z + 0.4 &&
      [xs.max - xs.min, ys.max - ys.min].min < 4.0
  end
  per = HOLES_RAIL.map do |hx, hy, _li|
    walls.count do |_f, _zs, _ar, xs, ys|
      ((xs.max + xs.min) / 2.0 - hx).abs < 5.6 && ((ys.max + ys.min) / 2.0 - hy).abs < 5.6
    end
  end
  rlog(format('CHK|柱顶板 M12 螺纹孔 %d 个 每孔孔壁 %d..%d 段 合计 %d %s',
              per.count { |c| c > 0 }, per.min, per.max, per.sum,
              (per.all? { |c| c >= 20 && c <= 30 } && per.length == 20) ? 'OK' : '!!'))

  # 槽钢腹板沉孔：顶面内环合计 = 8（伞衣架）+ 20（沉头孔）= 28
  nu = fw.select { |f, zs, _ar, _x, _y|
    f.normal.z > 0.99 && zs.all? { |z| (z - TOP_Z).abs < 0.05 }
  }.sum { |f, *| f.loops.length - 1 }
  rlog(format('CHK|架顶内环合计 %d 期望 36（8 伞衣架 + 20 沉头孔 + 8 电池柜孔）%s',
              nu, nu == 36 ? 'OK' : '!!'))

  # 节点连接板：底面 z=NP_BOT 的 220x220 / 300x220 板
  npl = fw.select do |f, zs, ar, _x, _y|
    f.normal.z < -0.99 && zs.all? { |z| (z - NP_BOT).abs < 0.3 } &&
      ((ar - 47828).abs < 3000 || (ar - 65428).abs < 3000)
  end
  rlog(format('CHK|节点连接板 底面 %d 块 期望 8 %s', npl.length, npl.length == 8 ? 'OK' : '!!'))

  # 节点螺栓：节点板下方 z=NP_BOT-7.5 的六角头 36 个
  nhx = fw.count do |f, zs, _ar, xs, ys|
    f.normal.z > 0.99 && zs.all? { |z| (z - (NP_BOT - 3.25 - 0.25)).abs < 0.4 } &&
      (xs.max - xs.min) > 15.0 && (xs.max - xs.min) < 25.0 &&
      (ys.max - ys.min) > 15.0 && (ys.max - ys.min) < 25.0
  end
  rlog(format('CHK|节点螺栓六角头 %d 个 期望 36 %s', nhx, nhx == 36 ? 'OK' : '!!'))

  # 支腿高度链
  rlog(format('CHK|高度链 底板%.0f + h%.1f + 螺母%.0f + 法兰%.0f + 立柱%.0f + 柱顶板%.0f = %.1f',
              BPT, HADJ, NUT_H, FLG_T, LT, TPT, LEG_Z))
  rlog(format('CHK|高度链 支腿%.1f + 槽钢%.1f = %.1f 期望 300.0 %s',
              LEG_Z, CH_Z, TOP_Z, (TOP_Z - 300.0).abs < 0.05 ? 'OK' : '!!'))

  # 螺杆 / 螺纹 / 螺母
  rod_top = BPT + ROD_L
  gap = Z_TP - rod_top
  rlog(format('CHK|螺杆顶 %.1f 柱顶板底 %.1f 余量 %.1f %s', rod_top, Z_TP, gap, gap > 3.0 ? 'OK' : '!!'))
  rlog(format('CHK|螺母顶 %.1f 螺杆顶 %.1f 啮合 %.1f（>=35）%s',
              Z_NUT + NUT_H, rod_top, rod_top - Z_NUT,
              (rod_top - Z_NUT) >= NUT_H ? 'OK' : '!!'))
  # 螺纹：杆身区间的四边形面（梯形螺纹牙 4 面/段）
  thr = fw.count do |f, zs, _ar, _xs, _ys|
    f.edges.length == 4 && zs.min > BPT + 0.5 && zs.max < rod_top - 0.5
  end
  turns = (ROD_L / ROD_P).round(2)
  rlog(format('CHK|螺纹 Tr%.0fx%.0f 圈数 %.2f 杆身区面 %d（6 腿合计，含牙面/内孔壁）',
              ROD_MAJ, ROD_P, turns, thr))

  rlog(format('CHK|总面数 %d 总边数 %d 用时 %.1fs', fs.length, all_edges.length, Time.now - t0))
rescue StandardError => e
  rlog('!! 自检异常 ' + e.class.to_s + ': ' + e.message)
  (e.backtrace || []).first(4).each { |b| rlog('   at ' + b.to_s) }
end

# ============================================================
# 7. QUICK 出口
# ============================================================
if File.exist?(File.join(SK_KB, 'quick.txt'))
  rlog('QUICK 模式：跳过渲染与存盘')
  rlog('=== DONE ===')
  return
end

# ============================================================
# 8. 出图
# ============================================================
begin
  si = model.shadow_info
  si['DisplayShadows'] = false
rescue StandardError => e
  rlog('shadow warn ' + e.message)
end
begin
  ro = model.rendering_options
  bg = Sketchup::Color.new(233, 236, 239)
  ro['BackgroundColor'] = bg
  ro['SkyColor'] = bg
  ro['GroundColor'] = bg
  ro['DrawGround'] = false
  ro['DrawUnderground'] = false
rescue StandardError => e
  rlog('bg warn ' + e.message)
end

def acam(view, eye, tgt, fov, up = [0, 0, 1])
  view.camera = Sketchup::Camera.new(
    Geom::Point3d.new(eye[0] / 25.4, eye[1] / 25.4, eye[2] / 25.4),
    Geom::Point3d.new(tgt[0] / 25.4, tgt[1] / 25.4, tgt[2] / 25.4),
    Geom::Vector3d.new(up[0], up[1], up[2])
  )
  view.camera.perspective = true
  view.camera.fov = fov
end

view = model.active_view
all_edges.each { |e| e.hidden = false }

shots = [
  ['adj_full.png',  [3560.0, -1980.0, 1900.0], [1560.0, 940.0, 140.0], 37.0, 1800, 1050, [0, 0, 1]],
  ['adj_leg.png',   [562.0, -837.0, 282.0],    [50.0, 50.0, 120.0],    26.0, 1300, 1250, [0, 0, 1]],
  ['adj_joint.png', [-470.0, -520.0, 690.0],   [330.0, 300.0, 292.0],  32.0, 1500, 1150, [0, 0, 1]],
  ['adj_under.png', [1560.0, 1450.0, 120.0],   [980.0, 880.0, 242.0],  34.0, 1600, 1200, [0, 0, 1]]
]
shots.each do |fn, eye, tgt, fov, iw, ih, up|
  begin
    acam(view, eye, tgt, fov, up)
    ok = view.write_image(File.join(SK_KB, '') + fn, iw, ih, true)
    rlog('出图 ' + fn + ' ' + ok.to_s)
  rescue StandardError => e
    rlog('出图失败 ' + fn + ' ' + e.class.to_s + ': ' + e.message)
  end
end

# 第三张：隐藏散力架，只看 6 套支腿的平面布置
begin
  g_rail.hidden = true
  acam(view, [1500.0, 900.0, 5200.0], [1500.0, 900.0, 0.0], 26.0, [0, 1, 0])
  view.camera.perspective = false
  view.camera.height = 2400.0 / 25.4
  ok = view.write_image(File.join(SK_KB, 'adj_plan.png'), 1700, 1200, true)
  rlog('出图 adj_plan.png ' + ok.to_s)
  g_rail.hidden = false
rescue StandardError => e
  rlog('出图失败 adj_plan ' + e.class.to_s + ': ' + e.message)
  g_rail.hidden = false
end

# ============================================================
# 9. 存盘
# ============================================================
begin; model.definitions.purge_unused; rescue StandardError; end
begin; model.materials.purge_unused; rescue StandardError; end
begin; model.layers.purge_unused; rescue StandardError; end

dst = File.join(SK_OUT, '蓄电池散力架_10号槽钢_可调底座_3000x1800.skp')
ok = begin
  model.save(dst)
rescue StandardError => e
  rlog('save err ' + e.message)
  false
end
rlog('存盘 ' + ok.to_s + ' -> ' + dst)
rlog('总用时 ' + (Time.now - t0).round(2).to_s + 's')
rlog('=== DONE ===')
