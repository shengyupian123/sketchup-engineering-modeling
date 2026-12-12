# ---- [skill] 路径自适配：无需绑定任何个人机器 ----
# 用法：把本技能包放到任意目录，设置环境变量 SK_KB 指向一个可写工作目录即可。
# 未设置时回退到脚本所在目录，保证解压即用。
SK_KB ||= ENV['SK_KB'] || File.expand_path('.', __dir__)
# ---- [skill] end ----

# tray_lib.rb — 镀锌金属线槽（400×200）族库几何库
# 单位纪律：本机 1 内部单位 = 25.4mm。所有毫米数值必须 * TRAY_U 后再交给 API，
# 否则模型会被等比放大 25.4 倍（这个坑已经踩过，这里从库层面强制约束）。

TRAY_U = 1.0 / 25.4
TRAY_LOG = File.join(SK_KB, 'tray_log.txt')

def tlog(msg)
  File.open(TRAY_LOG, 'a') { |f| f.puts("#{Time.now.strftime('%H:%M:%S')} #{msg}") }
end

# mm -> 内部单位
def tmm(v)
  v * TRAY_U
end

# 以毫米给出的点
def tpt(x, y, z)
  Geom::Point3d.new(tmm(x), tmm(y), tmm(z))
end

# 纯方向向量（无量纲）
def tvec(x, y, z)
  Geom::Vector3d.new(x, y, z)
end

# 本机 Vector3d#* 不接受标量，必须逐分量乘
def tscale(v, k)
  Geom::Vector3d.new(v.x * k, v.y * k, v.z * k)
end

def tdelta(x, y, z)
  Geom::Vector3d.new(tmm(x), tmm(y), tmm(z))
end

# Rodrigues 旋转：绕轴转向量（左手/右手按标准右手系）
def trot(v, axis, ang)
  a = axis.normalize
  c = Math.cos(ang)
  s = Math.sin(ang)
  t1 = tscale(v, c)
  t2 = tscale(a.cross(v), s)
  t3 = tscale(a, a.dot(v) * (1.0 - c))
  Geom::Vector3d.new(t1.x + t2.x + t3.x, t1.y + t2.y + t3.y, t1.z + t2.z + t3.z)
end

# 生成路径站点：segs = [[:line, 长度mm, 0], [:arc, 转角deg, 半径mm], ...]
# axis = 平面法向；弧形段按右手规则绕 axis 转
def tray_path(p0, t0, segs, axis)
  st = []
  p = p0
  t = t0.normalize
  st << [p, t]
  segs.each do |kind, a, _b|
    if kind == :line
      len = tmm(a)
      n = [(len / tmm(250)).ceil, 1].max
      step = len / n
      n.times do
        p = p + tscale(t, step)
        st << [p, t]
      end
    else
      r = tmm(_b)
      ang = a * Math::PI / 180.0
      n = [(a.abs / 7.5).ceil, 3].max
      da = ang / n
      n.times do
        # 步长必须取绝对值：da 为负（反向弯）时 r*da 也变负，会让路径原地倒退，
        # 表现为 S 型弯/反向弧折回成 Z 字形。方向已由 rot(t, da/2) 承担符号。
        chord = (2.0 * r * Math.sin(da / 2.0)).abs
        p = p + tscale(trot(t, axis, da / 2.0), chord)
        t = trot(t, axis, da).normalize
        st << [p, t]
      end
    end
  end
  st
end

# 截面标架：horiz 模式 = 高度恒定沿 +Z；vert 模式 = 宽度恒定沿 sconst
def tray_frames(st, mode, sconst = nil)
  st.map do |p, t|
    if mode == :horiz
      [p, t.cross(tvec(0, 0, 1)).normalize, tvec(0, 0, 1)]
    else
      [p, sconst, t.cross(sconst).normalize]
    end
  end
end

# 三角面 + 强制朝向：绕序不一致会让同一块板出现深浅分块（背面被反向法线着色）
def ttri(ge, p1, p2, p3, exp, mat, matb)
  a = Geom::Vector3d.new(p2.x - p1.x, p2.y - p1.y, p2.z - p1.z)
  b = Geom::Vector3d.new(p3.x - p1.x, p3.y - p1.y, p3.z - p1.z)
  n = a.cross(b)
  p1, p2 = p2, p1 if n.dot(exp) < 0
  f = ge.add_face(p1, p2, p3)
  return unless f
  f.material = mat
  f.back_material = matb
end

# 沿路径扫掠一块矩形板：s0..s1 为横向偏移，u0..u1 为竖向偏移（mm）
# smooth=true 用于曲面（四边面会被判扭曲丢弃，必须三角化）
# 每一侧条带的朝外方向在截面内是固定的：u0 侧 -uv、s1 侧 +sv、u1 侧 +uv、s0 侧 -sv
def tray_band(ge, frames, s0, s1, u0, u1, mat, matb = nil, smooth: false)
  matb ||= mat
  corners = [[s0, u0], [s1, u0], [s1, u1], [s0, u1]]
  rows = frames.map do |o, sv, uv|
    corners.map { |a, b| o + tscale(sv, tmm(a)) + tscale(uv, tmm(b)) }
  end
  outward = lambda do |k, sv, uv|
    case k
    when 0 then tscale(uv, -1.0)
    when 1 then sv
    when 2 then uv
    else tscale(sv, -1.0)
    end
  end
  (0...rows.length - 1).each do |i|
    ra = rows[i]
    rb = rows[i + 1]
    _o, sv, uv = frames[i]
    (0...4).each do |k|
      k2 = (k + 1) % 4
      exp = outward.call(k, sv, uv)
      if smooth
        ttri(ge, ra[k], ra[k2], rb[k2], exp, mat, matb)
        ttri(ge, ra[k], rb[k2], rb[k], exp, mat, matb)
      else
        # 平面板：整块四边面（视觉更干净），但同样要保证朝向正确
        f = ge.add_face(ra[k], ra[k2], rb[k2], rb[k])
        next unless f
        f.material = mat
        f.back_material = matb
        f.reverse! if f.normal.dot(exp) < 0
      end
    end
  end
  # 两端封板：朝外方向用"本端截面中心 - 相邻截面中心"判定，避免依赖标架叉乘的符号约定
  return if rows.length < 2
  cen = rows.map do |r|
    x = r.inject(0.0) { |a, p| a + p.x } / r.length.to_f
    y = r.inject(0.0) { |a, p| a + p.y } / r.length.to_f
    z = r.inject(0.0) { |a, p| a + p.z } / r.length.to_f
    Geom::Point3d.new(x, y, z)
  end
  [[0, 1], [rows.length - 1, rows.length - 2]].each do |i, j|
    r = rows[i]
    exp = Geom::Vector3d.new(cen[i].x - cen[j].x, cen[i].y - cen[j].y, cen[i].z - cen[j].z).normalize
    if smooth
      ttri(ge, r[0], r[1], r[2], exp, mat, matb)
      ttri(ge, r[0], r[2], r[3], exp, mat, matb)
    else
      f = ge.add_face(r[0], r[1], r[2], r[3])
      next unless f
      f.material = mat
      f.back_material = matb
      f.reverse! if f.normal.dot(exp) < 0
    end
  end
end

# 完整槽段：底板 + 两侧板 + 可选盖板
# parts 可只做部分板件（做三通时主线侧壁要断开留支口）
def tray_run(ge, frames, w: 400.0, h: 200.0, t: 2.0, mat: nil, cover: false, cmat: nil, parts: nil, smooth: false)
  hw = w / 2.0
  parts ||= [:bottom, :left, :right]
  tray_band(ge, frames, -hw, hw, 0, t, mat, nil, smooth: smooth) if parts.include?(:bottom)
  tray_band(ge, frames, -hw, -hw + t, 0, h, mat, nil, smooth: smooth) if parts.include?(:left)
  tray_band(ge, frames, hw - t, hw, 0, h, mat, nil, smooth: smooth) if parts.include?(:right)
  # 盖板抬高 0.3mm：与侧板顶面共面会产生 z-fighting（表面斑驳）
  tray_band(ge, frames, -hw, hw, h + 0.3, h + 2.3, cmat || mat, nil, smooth: smooth) if cover
end

# 轴对齐盒子（用于连接板、加强框），尺寸单位 mm
# 本机 PolygonMesh 在该场景下 add_polygon 报索引越界，改用 add_face 直接构面
def tray_box(ge, c, sx, sy, sz, mat)
  hx = tmm(sx) / 2.0
  hy = tmm(sy) / 2.0
  hz = tmm(sz) / 2.0
  p = []
  [-1, 1].each do |i|
    [-1, 1].each do |j|
      [-1, 1].each do |k|
        p << Geom::Point3d.new(c.x + i * hx, c.y + j * hy, c.z + k * hz)
      end
    end
  end
  # 索引顺序 (i,j,k)，k 变化最快
  quads = [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]
  quads.each do |a, b, c2, d|
    f = ge.add_face(p[a], p[b], p[c2], p[d])
    next unless f
    f.material = mat
    f.back_material = mat
  end
end

# 包围盒（本机 Model/Entities 没有 bounds，只能遍历实体）
def tbb(ents)
  xs = []
  ys = []
  zs = []
  ents.each do |e|
    b = begin
      e.bounding_box
    rescue StandardError
      nil
    end
    b ||= begin
      e.bounds
    rescue StandardError
      nil
    end
    next unless b
    xs << b.min.x << b.max.x
    ys << b.min.y << b.max.y
    zs << b.min.z << b.max.z
  end
  return nil if xs.empty?
  { min: [xs.min, ys.min, zs.min], max: [xs.max, ys.max, zs.max] }
end

# 尺寸自检：把包围盒换算回毫米
def tdims_mm(inst)
  b = tbb([inst])
  return nil unless b
  [(b[:max][0] - b[:min][0]) / TRAY_U,
   (b[:max][1] - b[:min][1]) / TRAY_U,
   (b[:max][2] - b[:min][2]) / TRAY_U].map { |v| (v * 10).round / 10.0 }
end

# 解析取景：按包围盒 8 角点反算相机距离（本机 zoom_extents 会强制改成正俯视，不能用）
def tray_fit_camera(view, bb, dir, fov_deg, aspect, margin = 1.12)
  cx = (bb[:min][0] + bb[:max][0]) / 2.0
  cy = (bb[:min][1] + bb[:max][1]) / 2.0
  cz = (bb[:min][2] + bb[:max][2]) / 2.0
  ctr = Geom::Point3d.new(cx, cy, cz)
  f = tscale(dir, -1.0).normalize
  r = f.cross(tvec(0, 0, 1))
  r = f.cross(tvec(0, 1, 0)) if r.length < 1e-6
  r = r.normalize
  u = r.cross(f).normalize
  # 实测：SketchUp 的 camera.fov 是【垂直】视场角，水平视场 = 垂直 * 宽高比
  tv = Math.tan(fov_deg * Math::PI / 360.0)
  th = tv * aspect
  dmax = 0.0
  [bb[:min][0], bb[:max][0]].each do |x|
    [bb[:min][1], bb[:max][1]].each do |y|
      [bb[:min][2], bb[:max][2]].each do |z|
        v = Geom::Vector3d.new(x - cx, y - cy, z - cz)
        c = v.dot(f)
        d1 = v.dot(r).abs / th - c
        d2 = v.dot(u).abs / tv - c
        dmax = d1 if d1 > dmax
        dmax = d2 if d2 > dmax
      end
    end
  end
  cam = view.camera
  tlog(format('fit dmax=%.0f d=%.0f mm fov=%.1f aspect=%.2f', dmax / TRAY_U, dmax * margin / TRAY_U, fov_deg, aspect))
  cam.set(ctr + tscale(dir.normalize, dmax * margin), ctr, tvec(0, 0, 1))
  cam.fov = fov_deg
  view.camera = cam
  ctr
end

# 多构件取景：拿【每个构件各自包围盒的角点】参与反算。
# 斜视角下若只用"总体包络盒"的 8 个角，空角会把相机顶得很远，构件显得很小。
def tray_fit_points(view, boxes, dir, fov_deg, aspect, margin = 1.03)
  pts = []
  boxes.each do |b|
    next unless b
    [b[:min][0], b[:max][0]].each do |x|
      [b[:min][1], b[:max][1]].each do |y|
        [b[:min][2], b[:max][2]].each do |z|
          pts << Geom::Point3d.new(x, y, z)
        end
      end
    end
  end
  return nil if pts.empty?
  xs = pts.map { |p| p.x }
  ys = pts.map { |p| p.y }
  zs = pts.map { |p| p.z }
  ctr = Geom::Point3d.new((xs.min + xs.max) / 2.0,
                          (ys.min + ys.max) / 2.0,
                          (zs.min + zs.max) / 2.0)
  d = tscale(dir, 1.0).normalize   # 由目标指向相机的方向
  f = tscale(d, -1.0)              # 视线方向
  r = f.cross(tvec(0, 0, 1))
  r = f.cross(tvec(0, 1, 0)) if r.length < 1e-6
  r = r.normalize
  u = r.cross(f).normalize
  tv = Math.tan(fov_deg * Math::PI / 360.0)
  th = tv * aspect
  need = 0.0
  pts.each do |p|
    v = Geom::Vector3d.new(p.x - ctr.x, p.y - ctr.y, p.z - ctr.z)
    a = v.dot(f)
    need = [need, v.dot(r).abs / th - a, v.dot(u).abs / tv - a].max
  end
  cam = view.camera
  cam.set(ctr + tscale(d, need * margin), ctr, tvec(0, 0, 1))
  cam.fov = fov_deg
  view.camera = cam
  tlog(format('fitpts need=%.0f d=%.0f mm fov=%.1f aspect=%.2f',
              need / TRAY_U, need * margin / TRAY_U, fov_deg, aspect))
  ctr
end
