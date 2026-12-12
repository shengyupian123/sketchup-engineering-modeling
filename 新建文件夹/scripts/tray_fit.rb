# ---- [skill] 路径自适配：无需绑定任何个人机器 ----
# 用法：把本技能包放到任意目录，设置环境变量 SK_KB 指向一个可写工作目录即可。
# 未设置时回退到脚本所在目录，保证解压即用。
SK_KB ||= ENV['SK_KB'] || File.expand_path('.', __dir__)
# ---- [skill] end ----

# tray_fit.rb — 钣金放样板件（按平板拼装，而非沿路径扫掠）
# 用于：水平直角弯通（内角 45° 斜切）、水平三通（八字斜切过渡）、上垂直三通
# 坐标：入参毫米，构件落到底面 z=0；单位转换沿用 tray_lib.rb 的 tmm/tpt/tvec/tscale

# 带厚度的平板：pts 为外表面多边形（有序），nrm 为朝外法向，板向 -nrm 方向长出 t
def tplate(ge, pts, nrm, t, mat, matb = nil)
  matb ||= mat
  n = nrm.normalize
  d = tscale(n, tmm(t))
  back = pts.map { |p| p - d }
  f = ge.add_face(pts)
  if f
    f.material = mat
    f.back_material = matb
    f.reverse! if f.normal.dot(n) < 0
  end
  b = ge.add_face(back)
  if b
    b.material = mat
    b.back_material = matb
    b.reverse! if b.normal.dot(n) > 0
  end
  m = pts.length
  (0...m).each do |i|
    j = (i + 1) % m
    e = Geom::Vector3d.new(pts[j].x - pts[i].x, pts[j].y - pts[i].y, pts[j].z - pts[i].z)
    out = e.cross(n)
    q = ge.add_face(pts[i], pts[j], back[j], back[i])
    next unless q
    q.material = mat
    q.back_material = matb
    q.reverse! if q.normal.dot(out) < 0
  end
end

# 竖直墙板：平面折线的一段（p1,p2 为平面坐标），从 z0 立到 z1
def twall(ge, p1, p2, z0, z1, nrm2d, t, mat)
  a = tpt(p1[0], p1[1], z0)
  b = tpt(p2[0], p2[1], z0)
  c = tpt(p2[0], p2[1], z1)
  d = tpt(p1[0], p1[1], z1)
  tplate(ge, [a, b, c, d], tvec(nrm2d[0], nrm2d[1], 0), t, mat)
end

# 一块水平底板（x1,y1)-(x2,y2)，顶面在 z
def tfloor(ge, x1, y1, x2, y2, z, t, mat)
  pts = [tpt(x1, y1, z), tpt(x2, y1, z), tpt(x2, y2, z), tpt(x1, y2, z)]
  tplate(ge, pts, tvec(0, 0, 1), t, mat)
end

# 水平三角底板
def ttri_floor(ge, p1, p2, p3, z, t, mat)
  pts = [tpt(p1[0], p1[1], z), tpt(p2[0], p2[1], z), tpt(p3[0], p3[1], z)]
  a = Geom::Vector3d.new(pts[1].x - pts[0].x, pts[1].y - pts[0].y, 0)
  b = Geom::Vector3d.new(pts[2].x - pts[0].x, pts[2].y - pts[0].y, 0)
  pts = [pts[0], pts[2], pts[1]] if a.cross(b).z < 0
  tplate(ge, pts, tvec(0, 0, 1), t, mat)
end

# 任意水平多边形底板；失败时返回 false 由调用方兜底
def tpoly_floor(ge, pts2d, z, t, mat)
  pts = pts2d.map { |x, y| tpt(x, y, z) }
  f = ge.add_face(pts)
  return false if f.nil?
  # 交给 tplate 重做（带厚度），先把试建的面试掉
  ge.erase_entities(f)
  tplate(ge, pts, tvec(0, 0, 1), t, mat)
  true
end

# 沿平面折线立墙；skip 为不建墙的边序号（即槽口）
def twall_loop(ge, pts2d, z0, z1, t, mat, skip)
  m = pts2d.length
  (0...m).each do |i|
    next if skip.include?(i)
    j = (i + 1) % m
    p1 = pts2d[i]
    p2 = pts2d[j]
    # 逆时针遍历时，该段朝外法向 = (dy, -dx)
    nx = p2[1] - p1[1]
    ny = -(p2[0] - p1[0])
    len = Math.sqrt(nx * nx + ny * ny)
    next if len < 1e-9
    twall(ge, p1, p2, z0, z1, [nx / len, ny / len], t, mat)
  end
end

# ---------- 腰圆连接孔（贯穿板厚）----------
# 轮廓：短轴沿 u（水平顺墙），长轴沿 Z；宽 wid、总长 len，两端半圆
def tslot_loop(c, u, len, wid, segs = 9)
  r = tmm(wid / 2.0)
  half = tmm(len / 2.0) - r

  up = tvec(0, 0, 1)
  pts = []
  (0..segs).each do |i|                     # 上半圆，含两端点
    a = Math::PI * i / segs
    pts << c + tscale(u, r * Math.cos(a)) + tscale(up, half + r * Math.sin(a))
  end
  (1...segs).each do |i|                    # 下半圆，跳过两个端点；圆心在 -half
    a = Math::PI + Math::PI * i / segs
    pts << c + tscale(u, r * Math.cos(a)) + tscale(up, -half + r * Math.sin(a))
  end
  pts
end

# 在墙板上开贯穿腰圆孔：前后表面各挖内环孔，再补孔壁（pushpull 在非流形板上只做盲孔）
def tslot_cut(ge, c, u, nrm, len, wid, t, mat = nil, matb = nil)
  n = nrm.normalize
  d = tscale(n, tmm(t))
  fr = tslot_loop(c, u, len, wid)
  bk = fr.map { |q| q - d }
  hf = ge.add_face(fr)
  return false unless hf
  hb = ge.add_face(bk)
  hf.erase!
  hb.erase! if hb
  m = fr.length
  (0...m).each do |i|
    j = (i + 1) % m
    q = ge.add_face(fr[i], fr[j], bk[j], bk[i])
    next unless q
    if mat
      q.material = mat
      q.back_material = matb || mat
    end
    mid = Geom::Point3d.new((fr[i].x + fr[j].x) / 2.0,
                            (fr[i].y + fr[j].y) / 2.0,
                            (fr[i].z + fr[j].z) / 2.0)
    radial = Geom::Vector3d.new(mid.x - c.x, mid.y - c.y, mid.z - c.z)
    q.reverse! if q.normal.dot(radial) > 0
  end
  true
rescue StandardError
  false
end

# 沿墙开一排腰圆孔：(x0,y0) 为槽口面上的起点，(dx,dy) 指向墙内，nrm2d 为墙面朝外法向
def tslot_row(ge, x0, y0, dx, dy, zc, t, nrm2d,
              offs = [60.0, 120.0, 180.0], len = 22.0, wid = 10.0)
  u = tvec(dx, dy, 0)
  n = tvec(nrm2d[0], nrm2d[1], 0)
  ok = 0
  offs.each do |o|
    c = tpt(x0 + dx * o, y0 + dy * o, zc)
    ok += 1 if tslot_cut(ge, c, u, n, len, wid, t)
  end
  ok
end

# ---------- 1. 水平直角弯通（内角 45° 斜切）----------
# 平面：外角在原点，两腿沿 +X / +Y；内角斜切掉 d×d
# **臂长基准注意**：弯通的 la/lb 从外角量起，含"槽宽 w + 斜切 d"，短边可用板长只有 la-(w+d)。
# 因此这里不直接收臂长，而收 ls = 转向后直线段长度（斜切板起点 → 槽口端面），
# 默认 290 与四通（臂 590 = 半槽宽150 + 斜切150 + 290）完全一致，保证 3 个孔都落在板上。
# 最远孔位 180 + 孔半长 11 = 191，ls < 191 时孔必悬空，故做下限保护。
def fit_bend_chamfer(ge, w: 400.0, h: 200.0, t: 2.0, la: nil, lb: nil, d: 200.0,
                     ls: 290.0, mat: nil)
  need = w + d + 191.0
  la = la ? [la, need].max : w + d + ls
  lb = lb ? [lb, need].max : w + d + ls
  tlog(format('弯通 la=%.0f lb=%.0f（转向后直线段 %.0f）', la, lb, la - w - d))
  plan = [[0, 0], [la, 0], [la, w], [w + d, w], [w, w + d], [w, lb], [0, lb]]
  ok = tpoly_floor(ge, plan, t, t, mat)
  # 兜底：多边形建面失败时拆成两块矩形 + 一块三角（三角形必须补在底板内侧，不是切掉的那个角）
  unless ok
    tfloor(ge, 0, 0, la, w, t, mat)
    tfloor(ge, 0, w, w, lb, t, mat)
    ttri_floor(ge, [w, w], [w + d, w], [w, w + d], t, t, mat)
  end
  twall_loop(ge, plan, 0, h, t, mat, [1, 5])
  # 两个开口各两侧板中心 3 个 M10 腰圆孔（孔位距端面 60/120/180，直线段仍需容纳最远 191）
  zc = h / 2.0
  tslot_row(ge, la, 0, -1, 0, zc, t, [0, -1])
  tslot_row(ge, la, w, -1, 0, zc, t, [0, 1])
  tslot_row(ge, w, lb, 0, -1, zc, t, [1, 0])
  tslot_row(ge, 0, lb, 0, -1, zc, t, [-1, 0])
  [la, lb]
end

# ---------- 2. 水平三通（支线同平面，八字斜切过渡）----------
def fit_tee_h(ge, w: 400.0, h: 200.0, t: 2.0, lm: 690.0, lb: 590.0, d: 200.0, mat: nil)
  plan = [[-lm, 0], [-w / 2.0 - d, 0], [-w / 2.0, -d], [-w / 2.0, -lb],
          [w / 2.0, -lb], [w / 2.0, -d], [w / 2.0 + d, 0], [lm, 0],
          [lm, w], [-lm, w]]
  ok = tpoly_floor(ge, plan, t, t, mat)
  unless ok
    tfloor(ge, -lm, 0, lm, w, t, mat)
    tfloor(ge, -w / 2.0, -lb, w / 2.0, 0, t, mat)
    ttri_floor(ge, [-w / 2.0 - d, 0], [-w / 2.0, -d], [-w / 2.0, 0], t, t, mat)
    ttri_floor(ge, [w / 2.0 + d, 0], [w / 2.0, 0], [w / 2.0, -d], t, t, mat)
  end
  # 槽口：支线口 3、主线右口 7、主线左口 9
  twall_loop(ge, plan, 0, h, t, mat, [3, 7, 9])
  # 三个开口、每个开口两侧板中心各 3 个腰圆孔
  zc = h / 2.0
  tslot_row(ge, -w / 2.0, -lb, 0, 1, zc, t, [-1, 0])   # 支线口左侧板
  tslot_row(ge, w / 2.0, -lb, 0, 1, zc, t, [1, 0])     # 支线口右侧板
  tslot_row(ge, lm, 0, -1, 0, zc, t, [0, -1])          # 主线右口前侧板
  tslot_row(ge, lm, w, -1, 0, zc, t, [0, 1])           # 主线右口后侧板
  tslot_row(ge, -lm, 0, 1, 0, zc, t, [0, -1])          # 主线左口前侧板
  tslot_row(ge, -lm, w, 1, 0, zc, t, [0, 1])           # 主线左口后侧板
  [lm, lb, d]
end

# ---------- 3. 上垂直三通（支线竖直向上立起，顶口敞开）----------
# 主线：地面槽，底板整铺、顶面敞开，z 0..h
# 支线：坐在主线顶口上的竖直方槽，四壁从 z=h 立到 z=h+hb，顶口敞开（线缆由主线转 90° 向上出线）
# 八字：支线两端墙根部 45° 外扩 d，底边落在主线槽口沿（上口 600、身体 400）
def fit_tee_v(ge, w: 400.0, h: 200.0, t: 2.0, lm: 500.0, d: 100.0, hb: 400.0, mat: nil)
  hw = w / 2.0
  zb = h + hb
  # 主线底板整铺：支线口不挖洞，线缆沿底板直接转向上翻
  tfloor(ge, -lm, 0, lm, w, 0, t, mat)
  twall(ge, [-lm, 0], [lm, 0], 0, h, [0, -1], t, mat)
  twall(ge, [lm, 0], [lm, w], 0, h, [1, 0], t, mat)
  twall(ge, [lm, w], [-lm, w], 0, h, [0, 1], t, mat)
  twall(ge, [-lm, w], [-lm, 0], 0, h, [-1, 0], t, mat)
  # 支线前后墙：与主线两侧壁共面，向上延续
  twall(ge, [-hw, 0], [hw, 0], h, zb, [0, -1], t, mat)
  twall(ge, [-hw, w], [hw, w], h, zb, [0, 1], t, mat)
  # 支线两端墙：上段竖直（z=h+d..zb）
  twall(ge, [-hw, 0], [-hw, w], h + d, zb, [-1, 0], t, mat)
  twall(ge, [hw, 0], [hw, w], h + d, zb, [1, 0], t, mat)
  # 两端 45° 八字过渡板（从 h+d 斜下到 h，水平外扩 d）
  tplate(ge, [tpt(-hw, 0, h + d), tpt(-hw, w, h + d),
              tpt(-hw - d, w, h), tpt(-hw - d, 0, h)],
         tvec(-0.7071, 0.0, 0.7071), t, mat)
  tplate(ge, [tpt(hw, 0, h + d), tpt(hw, w, h + d),
              tpt(hw + d, w, h), tpt(hw + d, 0, h)],
         tvec(0.7071, 0.0, 0.7071), t, mat)
  # 主线两个开口：每个开口两侧板中心各 3 个腰圆孔
  zc = h / 2.0
  tslot_row(ge, lm, 0, -1, 0, zc, t, [0, -1])
  tslot_row(ge, lm, w, -1, 0, zc, t, [0, 1])
  tslot_row(ge, -lm, 0, 1, 0, zc, t, [0, -1])
  tslot_row(ge, -lm, w, 1, 0, zc, t, [0, 1])
  [lm, zb]
end

# ---------- 4. 直线线槽（每节 2m，盖板略宽可扣，两端两侧板开腰圆孔）----------
def fit_straight(ge, w: 400.0, h: 200.0, t: 2.0, ln: 2000.0, ov: 15.0, lip: 25.0,
                 ov2: nil, cover: true, mat: nil, cmat: nil)
  cmat ||= mat
  ov2 = ov if ov2.nil?          # 末端外伸量：对接三通/弯通时传 0，让盖板与端面平齐
  # 槽体：底板 + 两侧壁，两端开口（对接用）
  tfloor(ge, 0, 0, ln, w, t, t, mat)
  twall(ge, [0, 0], [ln, 0], 0, h, [0, -1], t, mat)
  twall(ge, [0, w], [ln, w], 0, h, [0, 1], t, mat)
  # 盖板：比槽体每侧宽 ov，扣在槽口上，两侧下折 lip 高的折边；cover=false 时为开槽展示态
  if cover
    tfloor(ge, -ov, -ov, ln + ov2, w + ov, h + t, t, cmat)
    twall(ge, [-ov, -ov], [ln + ov2, -ov], h - lip, h + t, [0, -1], t, cmat)
    twall(ge, [-ov, w + ov], [ln + ov2, w + ov], h - lip, h + t, [0, 1], t, cmat)
  end
  # 两端各 2×3 个腰圆孔（对接连接板用）
  zc = h / 2.0
  tslot_row(ge, 0, 0, 1, 0, zc, t, [0, -1])
  tslot_row(ge, 0, w, 1, 0, zc, t, [0, 1])
  tslot_row(ge, ln, 0, -1, 0, zc, t, [0, -1])
  tslot_row(ge, ln, w, -1, 0, zc, t, [0, 1])
  [ln, w + 2 * ov]
end

# ---------- 5. 上翻弯线槽（S 型上折：直线段 + 45° 斜段，锐角折弯，无圆弧）----------
# 二维折线偏置（斜接）：pts 为 XZ 平面内的折线 [[x,z],...]，d 为沿左法向的偏移量。
# 折点处求两条偏置线的交点得到斜接点——这就是实物上侧板那条斜切边。
def toffset2d(pts, d)
  n = pts.length
  dir = []
  nrm = []
  (0...(n - 1)).each do |i|
    dx = pts[i + 1][0] - pts[i][0]
    dz = pts[i + 1][1] - pts[i][1]
    l = Math.sqrt(dx * dx + dz * dz)
    l = 1.0 if l < 1.0e-9
    dir << [dx / l, dz / l]
    nrm << [-dz / l, dx / l]          # 左侧法向（+z 为上，故水平段法向朝上）
  end
  out = [[pts[0][0] + d * nrm[0][0], pts[0][1] + d * nrm[0][1]]]
  (1...(n - 1)).each do |i|
    ax = pts[i][0] + d * nrm[i - 1][0]
    az = pts[i][1] + d * nrm[i - 1][1]
    bx = pts[i][0] + d * nrm[i][0]
    bz = pts[i][1] + d * nrm[i][1]
    d1 = dir[i - 1]
    d2 = dir[i]
    den = d1[0] * d2[1] - d1[1] * d2[0]
    if den.abs < 1.0e-9
      out << [bx, bz]
    else
      tt = ((bx - ax) * d2[1] - (bz - az) * d2[0]) / den
      out << [ax + tt * d1[0], az + tt * d1[1]]
    end
  end
  out << [pts[-1][0] + d * nrm[-1][0], pts[-1][1] + d * nrm[-1][1]]
  out
end

# 折线带：由 d0、d1 两条偏置线围成的闭合多边形（顺向走 d1，逆向走 d0）
def tband2d(pts, d0, d1)
  toffset2d(pts, d1) + toffset2d(pts, d0).reverse
end

def fit_offset_bend(ge, w: 400.0, h: 200.0, t: 2.0, rise: 400.0, l1: 260.0, l2: 260.0,
                    cov: 15.0, lip: 25.0, ct: 2.0, mat: nil, cmat: nil)
  cmat ||= mat
  hw = w / 2.0
  ln = l1 + rise + l2
  # 底面内表面折线：水平 l1 → 45° 上折（水平投影 = 升降 = rise）→ 水平 l2
  poly = [[0.0, 0.0], [l1, 0.0], [l1 + rise, rise], [l1 + rise + l2, rise]]
  # 底板：折线整体向下偏置 t，按展开宽度 w 折成三段（折点是斜接，不是圆弧）
  fl = tband2d(poly, -t, 0.0)
  tplate(ge, fl.map { |p| tpt(p[0], hw, p[1]) }, tvec(0, 1, 0), w, mat, mat)
  # 两侧板：从底板下表面到顶边（h 为垂直板高，故顶边是折线的法向偏置，不是竖直平移）
  sf = tband2d(poly, -t, h)
  [1, -1].each do |sgn|
    tplate(ge, sf.map { |p| tpt(p[0], sgn * hw, p[1]) }, tvec(0, sgn, 0), t, mat, mat)
  end
  # 顶盖：随顶边一起折弯的薄板，每边外伸 cov，两侧下折 lip 高的折边（扣盖样式）
  cf = tband2d(poly, h, h + ct)
  tplate(ge, cf.map { |p| tpt(p[0], hw + cov, p[1]) }, tvec(0, 1, 0), w + 2 * cov, cmat, cmat)
  if lip > 0
    lf = tband2d(poly, h - lip, h)
    [1, -1].each do |sgn|
      tplate(ge, lf.map { |p| tpt(p[0], sgn * (hw + cov), p[1]) }, tvec(0, sgn, 0), t, cmat, cmat)
    end
  end
  # 两端各两侧板中心 3 个 M10 腰圆孔（与直段、弯通同一规格）
  # 注意：远端那一节已经升高 rise，孔心必须跟着抬高，否则孔会开在空气里
  [[0.0, 1.0, h / 2.0], [ln, -1.0, rise + h / 2.0]].each do |xx, sg, zc|
    [[hw, [0, 1]], [-hw, [0, -1]]].each do |yy, nn|
      tslot_row(ge, xx, yy, sg, 0.0, zc, t, nn)
    end
  end
  [ln, h + ct]
end

# ---------- 6. 水平四通（十字形，四个内角 45° 斜切/八字过渡）----------
# 与水平三通同一规则：四臂同平面、侧壁在四个槽口处断开、每个内凹角用 45° 斜板过渡。
# 地铁金属线槽水平转向不允许 90° 硬内角（线缆转向会折损），故四个内角全部斜切。
# 每个开口两侧板中心各 3 个 M10 腰圆孔。
# 臂长由"转向后直线段 ls"反算：lx = 半槽宽 hw + 斜切 d + ls，默认 150+150+290 = 590。
# 以后改槽宽/斜切量时臂长自动跟随，不会出现短边放不下 3 个孔的情况。
# 底板面积自检常数（ls=290、w=300 时）：2×1180×300 − 300×300 + 4×(150×150/2) = 663000 mm²。
def fit_cross_h(ge, w: 300.0, h: 150.0, t: 2.0, lx: nil, ly: nil, d: 150.0,
                ls: 290.0, mat: nil)
  hw = w / 2.0
  need = hw + d + 191.0
  lx = lx ? [lx, need].max : hw + d + ls
  ly = ly ? [ly, need].max : hw + d + ls
  tlog(format('四通 lx=%.0f ly=%.0f（转向后直线段 %.0f）', lx, ly, lx - hw - d))
  # 逆时针 16 点十字平面：边 0/4/8/12 为四个槽口，边 2/6/10/14 为 45° 斜切板
  plan = [[lx, -hw], [lx, hw], [hw + d, hw], [hw, hw + d],
          [hw, ly], [-hw, ly], [-hw, hw + d], [-hw - d, hw],
          [-lx, hw], [-lx, -hw], [-hw - d, -hw], [-hw, -hw - d],
          [-hw, -ly], [hw, -ly], [hw, -hw - d], [hw + d, -hw]]
  ok = tpoly_floor(ge, plan, t, t, mat)
  unless ok
    # 兜底：十字主体（X 带 + Y 带）+ 四块斜切三角（斜板是"补"进凹角，不是切掉）
    tfloor(ge, -lx, -hw, lx, hw, t, t, mat)
    tfloor(ge, -hw, -ly, hw, ly, t, t, mat)
    ttri_floor(ge, [hw, hw], [hw + d, hw], [hw, hw + d], t, t, mat)
    ttri_floor(ge, [-hw, hw], [-hw, hw + d], [-hw - d, hw], t, t, mat)
    ttri_floor(ge, [-hw, -hw], [-hw - d, -hw], [-hw, -hw - d], t, t, mat)
    ttri_floor(ge, [hw, -hw], [hw, -hw - d], [hw + d, -hw], t, t, mat)
  end
  twall_loop(ge, plan, 0, h, t, mat, [0, 4, 8, 12])
  zc = h / 2.0
  # +X 端（两侧板 y=±hw，法向 ∓Y）
  tslot_row(ge, lx, -hw, -1, 0, zc, t, [0, -1])
  tslot_row(ge, lx, hw, -1, 0, zc, t, [0, 1])
  # +Y 端（两侧板 x=±hw，沿 -Y 往墙里排）
  tslot_row(ge, -hw, ly, 0, -1, zc, t, [-1, 0])
  tslot_row(ge, hw, ly, 0, -1, zc, t, [1, 0])
  # -X 端
  tslot_row(ge, -lx, -hw, 1, 0, zc, t, [0, -1])
  tslot_row(ge, -lx, hw, 1, 0, zc, t, [0, 1])
  # -Y 端
  tslot_row(ge, -hw, -ly, 0, 1, zc, t, [-1, 0])
  tslot_row(ge, hw, -ly, 0, 1, zc, t, [1, 0])
  [lx, ly]
end
