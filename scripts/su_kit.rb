# ---- [skill] 路径自适配：无需绑定任何个人机器 ----
# 用法：把本技能包放到任意目录，设置环境变量 SK_KB 指向一个可写工作目录即可。
# 未设置时回退到脚本所在目录，保证解压即用。
SK_KB ||= ENV['SK_KB'] || File.expand_path('.', __dir__)
# ---- [skill] end ----

# ============================================================
# su_kit.rb — SketchUp 2025 建模工具箱（函数均已实测通过）
#   用法：load File.join(__dir__, 'su_kit.rb')   （同目录兄弟脚本一律用 __dir__）
#   注意：改库后必须 load，不能 require（有缓存）
#   约定：所有入参单位 mm；内部 1 单位 = 25.4mm，换算一律 mm * SU_U
#
# 三条铁律（踩过的坑，写在函数里）：
#   1. mm → 内部是 mm * SU_U（= mm/25.4）。写成 /SU_U 会把相机丢到 258 米外，出图全空白
#   2. add_group 会把组原点挪到包围盒角点 → 组内坐标≠世界坐标，遍历一律乘 transformation
#   3. 圆画在已有面上时 add_face 可能返回 nil（得到环形面），必须按"相邻+水平+同z+面积最小"挑面
# ============================================================

SU_U = 1.0 / 25.4 unless defined?(SU_U)
$SU_LOG ||= File.join(SK_KB, 'su_kit.log')

def rlog(s)
  File.open($SU_LOG, 'a') { |f| f.puts('[' + Time.now.strftime('%H:%M:%S') + '] ' + s.to_s) }
rescue StandardError
  nil
end

# mm 坐标 → Point3d
def p3(x, y, z)
  Geom::Point3d.new(x * SU_U, y * SU_U, z * SU_U)
end

# 盒体：底面左下角 (x0,y0,z0)，尺寸 dx,dy,dz（向上拉伸）
def abox(ents, x0, y0, z0, dx, dy, dz, tag = nil)
  f = ents.add_face([p3(x0, y0, z0), p3(x0 + dx, y0, z0),
                     p3(x0 + dx, y0 + dy, z0), p3(x0, y0 + dy, z0)])
  unless f
    rlog('!! abox nil ' + tag.to_s)
    return false
  end
  f.reverse! if f.normal.z < 0.0
  f.pushpull(dz * SU_U)
  true
rescue StandardError => e
  rlog('!! abox ' + e.class.to_s + ' ' + e.message + ' ' + tag.to_s)
  false
end

# 竖直实心圆柱：底面圆心 (cx,cy,z0)，直径 dia，高 hh（负数向下）
# 环形面挑面：圆套在已有孔外圈时 add_face 返回 nil
def acyl(ents, cx, cy, z0, dia, hh, segs = 24)
  e = ents.add_circle(p3(cx, cy, z0), Geom::Vector3d.new(0, 0, 1), dia * 0.5 * SU_U, segs)
  f = ents.add_face(e)
  if f.nil?
    cand = e.map(&:faces).flatten.uniq.select { |ff|
      ff.normal.z.abs > 0.9 &&
        ff.vertices.all? { |v| (v.position.z / SU_U - z0).abs < 0.6 }
    }
    f = cand.min_by(&:area)
  end
  return false if f.nil?
  f.pushpull(hh * SU_U)
  true
rescue StandardError => e
  rlog('!! acyl ' + e.class.to_s + ' ' + e.message)
  false
end

# 六角柱（螺栓头 / 螺母）：af = 对边距，hh = 高
def ahex(ents, cx, cy, z0, af, hh)
  r = af / Math.sqrt(3.0)
  pts = (0...6).map { |i|
    a = Math::PI / 3.0 * i + Math::PI / 6.0
    p3(cx + r * Math.cos(a), cy + r * Math.sin(a), z0)
  }
  f = ents.add_face(pts)
  return false if f.nil?
  f.reverse! if f.normal.z < 0.0
  f.pushpull(hh * SU_U)
  true
rescue StandardError => e
  rlog('!! ahex ' + e.class.to_s + ' ' + e.message)
  false
end

# 竖直圆孔：从 cz 平面向下挖 depth
def adrill(ents, cx, cy, cz, dia, depth, tag = '')
  acyl(ents, cx, cy, cz, dia, -depth, 24)
end

# 沉头孔：孔口 head_dia x head_h，再 dia 贯穿（总深 depth）
def asink(ents, cx, cy, ztop, dia, head_dia, head_h, depth, tag = '')
  return false unless adrill(ents, cx, cy, ztop, head_dia, head_h, tag)
  adrill(ents, cx, cy, ztop - head_h, dia, depth - head_h, tag)
end

# 相机：eye / tgt 单位 mm，fov 为竖向视场（SK 的 fov 是竖向，不是横向！）
def acam(view, eye, tgt, fov, up = [0, 0, 1])
  view.camera = Sketchup::Camera.new(p3(eye[0], eye[1], eye[2]),
                                     p3(tgt[0], tgt[1], tgt[2]),
                                     Geom::Vector3d.new(up[0], up[1], up[2]))
  view.camera.perspective = true
  view.camera.fov = fov
end

# 递归遍历：组内组也要走，tr 累乘变换（组内坐标≠世界坐标）
def walk_geo(ent, tr = Geom::Transformation.new, &blk)
  ent.entities.each do |c|
    if c.is_a?(Sketchup::Group) || c.is_a?(Sketchup::ComponentInstance)
      walk_geo(c, tr * c.transformation, &blk)
    elsif c.is_a?(Sketchup::Face)
      blk.call(c, tr)
    end
  end
end

# 总包围盒（mm）
def bb_mm(groups)
  bb = Geom::BoundingBox.new
  groups.each { |g| bb.add(g.bounds) }
  [[bb.min.x / SU_U, bb.min.y / SU_U, bb.min.z / SU_U],
   [bb.max.x / SU_U, bb.max.y / SU_U, bb.max.z / SU_U]]
end

# 自动取景：给定包围盒(mm)、方位角 az、仰角 el、竖向 fov、宽高比 aspect
# 返回 [eye_mm, 距离_mm]，并已设置好相机。aspect 用 宽/高
def fit_cam(view, bmin, bmax, az, el, fov, aspect, margin = 0.06, up = [0, 0, 1])
  tx = (bmin[0] + bmax[0]) / 2.0
  ty = (bmin[1] + bmax[1]) / 2.0
  tz = (bmin[2] + bmax[2]) / 2.0
  corners = []
  [bmin[0], bmax[0]].each do |x|
    [bmin[1], bmax[1]].each do |y|
      [bmin[2], bmax[2]].each do |z|
        corners << [(x - tx) * SU_U, (y - ty) * SU_U, (z - tz) * SU_U]
      end
    end
  end
  ar = az * Math::PI / 180.0
  er = el * Math::PI / 180.0
  dirv = [Math.cos(er) * Math.sin(ar), -Math.cos(er) * Math.cos(ar), Math.sin(er)]
  f = [-dirv[0], -dirv[1], -dirv[2]]
  u0 = up
  r = [f[1] * u0[2] - f[2] * u0[1], f[2] * u0[0] - f[0] * u0[2], f[0] * u0[1] - f[1] * u0[0]]
  rn = Math.sqrt(r[0]**2 + r[1]**2 + r[2]**2)
  r = r.map { |v| v / rn }
  uu = [r[1] * f[2] - r[2] * f[1], r[2] * f[0] - r[0] * f[2], r[0] * f[1] - r[1] * f[0]]
  th = Math.tan(fov * Math::PI / 360.0)
  lo = 10.0
  hi = 400000.0
  44.times do
    d = (lo + hi) / 2.0
    hh = 0.0
    vv = 0.0
    corners.each do |c|
      d3 = [c[0] - dirv[0] * d, c[1] - dirv[1] * d, c[2] - dirv[2] * d]
      z = d3[0] * f[0] + d3[1] * f[1] + d3[2] * f[2]
      if z <= 1e-9
        hh = 1e9
        break
      end
      hh = [hh, (d3[0] * r[0] + d3[1] * r[1] + d3[2] * r[2]).abs / z].max
      vv = [vv, (d3[0] * uu[0] + d3[1] * uu[1] + d3[2] * uu[2]).abs / z].max
    end
    need = [vv, hh / aspect].max
    if need > th * (1.0 - margin)
      lo = d
    else
      hi = d
    end
  end
  dm = hi / SU_U
  eye = [tx + dm * dirv[0], ty + dm * dirv[1], tz + dm * dirv[2]]
  acam(view, eye, [tx, ty, tz], fov, up)
  [eye, dm]
end

# 边平滑：相邻面夹角 < ang 才设 smooth/soft（折角保持锐利）
def smooth_edges(ents, ang_deg = 25.0)
  n = 0
  ents.grep(Sketchup::Edge).each do |e|
    fs = e.faces
    next unless fs.length == 2
    if fs[0].normal.angle_between(fs[1].normal) < ang_deg * Math::PI / 180.0
      e.smooth = true
      e.soft = true
      n += 1
    end
  end
  n
end

# 统一背景 + 关阴影：消除天空/地面分界线与薄板条纹伪影
def set_bg(model, r = 233, g = 236, b = 239)
  ro = model.rendering_options
  c = Sketchup::Color.new(r, g, b)
  ro['BackgroundColor'] = c
  ro['SkyColor'] = c
  ro['GroundColor'] = c
  ro['DrawGround'] = false
  ro['DrawUnderground'] = false
  model.shadow_info['DisplayShadows'] = false
  true
rescue StandardError => e
  rlog('!! set_bg ' + e.message)
  false
end

# 一键清场（存盘前必做，否则弹"清除未使用项"）
def purge_all(model)
  begin; model.definitions.purge_unused; rescue StandardError; end
  begin; model.materials.purge_unused; rescue StandardError; end
  begin; model.layers.purge_unused; rescue StandardError; end
  true
end

# ---- 工程出图（2026-12-04 实测新增，参数一律 mm）----

# 原生线性标注：p1/p2 传 mm 三元组，off 传 mm 三元组（标注线偏移方向+距离）
# 实测签名 ents.add_dimension_linear(p1, p2, offset_vector) → Sketchup::DimensionLinear
# 五参版（带实体引用）在本机报 ArgumentError，勿用
def adim(ents, p1, p2, off, text = nil)
  ov = Geom::Vector3d.new(off[0] * SU_U, off[1] * SU_U, off[2] * SU_U)
  d = ents.add_dimension_linear(p3(*p1), p3(*p2), ov)
  d.text = text if text && d.respond_to?(:text=)
  d
rescue StandardError => e
  rlog('!! adim ' + e.message)
  nil
end

# 屏幕文字（跟着视图转，不是 3D 实体）
def atext(ents, str, pt, n = [0, 0, 1])
  ents.add_text(str, p3(*pt), Geom::Vector3d.new(n[0], n[1], n[2]))
rescue StandardError => e
  rlog('!! atext ' + e.message)
  nil
end

# 剖切面：pt 是剖切面经过的点(mm)，n 是法向（不是点数组）
# 实测 ents.add_section_plane(pts_array, vec) 报 TypeError；必须点 + 向量
def asection(ents, pt, n)
  ents.add_section_plane(p3(*pt), Geom::Vector3d.new(n[0], n[1], n[2]))
rescue StandardError => e
  rlog('!! asection ' + e.message)
  nil
end

# LayOut 文档：实测 SK 进程内 Layout 模块完整可用
# 含 Document / Page / LinearDimension / Label / Table / SketchUpModel 等
def alayout
  Layout::Document.new
rescue StandardError => e
  rlog('!! alayout ' + e.message)
  nil
end

rlog('su_kit loaded')
