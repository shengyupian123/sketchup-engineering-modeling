# ---- [skill] 路径自适配：无需绑定任何个人机器 ----
# 用法：把本技能包放到任意目录，设置环境变量 SK_KB 指向一个可写工作目录即可。
# 未设置时回退到脚本所在目录，保证解压即用。
SK_KB ||= ENV['SK_KB'] || File.expand_path('.', __dir__)
# ---- [skill] end ----
SK_OUT ||= ENV['SK_OUT'] || File.join(SK_KB, 'out')

# tray_300.rb — 300×150 镀锌线槽：水平弯通 + 水平四通
# 用户长期默认规则：内角一律 45° 斜切 150（严禁 90° 硬内角）、每个开口两侧板各 3 个 M10 腰圆孔、板厚 2mm
load File.join(__dir__, 'su_common.rb')
load File.join(__dir__, 'tray_lib.rb')
load File.join(__dir__, 'tray_fit.rb')

File.delete(TRAY_LOG) if File.exist?(TRAY_LOG)
tlog('=== 300x150 水平弯通 + 水平四通 开始 ===')

model = Sketchup.active_model
model.entities.clear!

begin
  model.options['UnitsOptions']['LengthUnit'] = 2
  model.options['UnitsOptions']['LengthPrecision'] = 1
rescue StandardError => e
  tlog('units warn ' + e.message)
end

begin
  si = model.shadow_info
  si['DisplayShadows'] = true
  si['DisplayOnGroundPlane'] = false
  si['Dark'] = 58
  si['Light'] = 80
  si['ShadowTime'] = Time.new(2026, 3, 21, 9, 40, 0)
rescue StandardError => e
  tlog('shadow warn ' + e.message)
end
begin
  model.rendering_options['RenderMode'] = 2
rescue StandardError => e
  tlog('rendermode warn ' + e.message)
end

galv = su_material(model, '镀锌钢板', [150, 158, 166])

# 统一参数：槽宽 / 槽高 / 板厚 / 内角斜切量 / 臂长
w = 300.0
h = 150.0
t = 2.0
d = 150.0
# 统一基准：ls = 转向后直线段长度（斜切板起点 → 槽口端面），290 与四通完全一致。
# 弯通臂长 = 槽宽 300 + 斜切 150 + ls 290 = 740；四通臂长 = 半槽宽 150 + 斜切 150 + 290 = 590。
ls = 290.0

specs = []
specs << ['水平弯通 300×150 斜切150', [400, 400, 0], lambda do |ge|
  fit_bend_chamfer(ge, w: w, h: h, t: t, d: d, ls: ls, mat: galv)
end]
specs << ['水平四通 300×150 斜切150', [1700, 700, 0], lambda do |ge|
  fit_cross_h(ge, w: w, h: h, t: t, d: d, ls: ls, mat: galv)
end]

insts = []
boxes = []
specs.each do |name, pos, fn|
  before = model.entities.to_a
  fn.call(model.entities)
  added = model.entities.to_a - before
  added.each do |e|
    if e.is_a?(Sketchup::Edge)
      e.hidden = true
      fs = e.faces
      if fs.length == 2
        ang = fs[0].normal.angle_between(fs[1].normal)
        if ang < 30.degrees
          e.smooth = true
          e.soft = true
        end
      end
    elsif e.is_a?(Sketchup::Face)
      mm = e.material || galv
      e.material = mm
      e.back_material = mm
    end
  end
  g = model.entities.add_group(added)
  g.name = name
  inst = g.to_component
  inst.definition.name = name
  b0 = tbb([inst])
  if b0
    cx = (b0[:min][0] + b0[:max][0]) / 2.0
    cy = (b0[:min][1] + b0[:max][1]) / 2.0
    inst.transform!(Geom::Transformation.translation(
                      Geom::Vector3d.new(tmm(pos[0]) - cx, tmm(pos[1]) - cy, -b0[:min][2])))
  end
  insts << [name, inst]
  boxes << tbb([inst])
  dd = tdims_mm(inst)
  tlog(format('%-28s 外廓(mm) %4.0f x %4.0f x %3.0f', name, dd[0], dd[1], dd[2])) if dd
end

bb = tbb(insts.map { |_n, i| i })
tlog(format('总包络 %.0f x %.0f x %.0f mm',
            (bb[:max][0] - bb[:min][0]) / TRAY_U,
            (bb[:max][1] - bb[:min][1]) / TRAY_U,
            (bb[:max][2] - bb[:min][2]) / TRAY_U))

# ==================== 数据自检（不靠肉眼）====================
# 迭代阶段只跑这一段：只建模 + 自检，不渲染、不存盘（quick.txt 开关）
# 判定一个内环是不是 M10 腰圆孔：bbox 三个维度里，中间那个 ≈10、最大那个 ≈22
# （孔壁圆弧段、板端共面细缝都会被这条判据排除）
def tslot_ok?(lp, u)
  ps = lp.vertices.map { |v| v.position }
  xs = ps.map { |p| p.x / u }
  ys = ps.map { |p| p.y / u }
  zs = ps.map { |p| p.z / u }
  ds = [xs.max - xs.min, ys.max - ys.min, zs.max - zs.min].sort
  ds[1] > 9.0 && ds[1] < 11.0 && ds[2] > 21.0 && ds[2] < 23.0
end

def tselfcheck(tag, inst, w, h, d, nch, floor_exp)
  u = TRAY_U
  u2 = u * u
  fs = inst.definition.entities.to_a.select { |e| e.is_a?(Sketchup::Face) }
  rep = []
  # 1) 底板：法向竖直的面里面积最大的那块，与理论面积比对
  hor = fs.select { |f| f.normal.z.abs > 0.99 }
  fl = hor.max_by { |f| f.area }
  fa = fl ? fl.area / u2 : 0.0
  okf = (fa - floor_exp).abs <= floor_exp * 0.01
  rep << format('底板 最大 %.0f mm² 期望 %.0f %s', fa, floor_exp, okf ? 'OK' : '!! 偏差')
  # 2) 45° 斜切板：法向水平且 x/y 分量都显著，面积过滤掉孔壁圆弧小面
  ch = fs.select do |f|
    n = f.normal
    n.z.abs < 0.01 && n.x.abs > 0.5 && n.y.abs > 0.5 && f.area / u2 > 1000
  end
  ch_exp = d * Math.sqrt(2.0) * h
  chas = ch.map { |f| f.area / u2 }
  okc = ch.length >= nch && chas.all? { |a| (a - ch_exp).abs <= ch_exp * 0.03 }
  rep << format('45°斜切板 %d 块 面积 %.0f~%.0f 期望 %.0f %s',
                ch.length, (chas.empty? ? 0 : chas.min), (chas.empty? ? 0 : chas.max),
                ch_exp, okc ? 'OK' : '!! 偏差')
  # 3) 侧板面（内外两面各一块）上的真腰圆孔，每面应 3 个
  hl = fs.select { |f| f.loops.length > 1 }
  per = hl.map { |f| f.loops[1..-1].count { |lp| tslot_ok?(lp, u) } }
  okr = !per.empty? && per.all? { |c| c == 3 }
  rep << format('侧板面 %d 块 每面腰圆孔 %s %s 合计 %d',
                hl.length, per.inspect, okr ? 'OK' : '!! 偏差', per.sum)
  # 4) 非腰圆内环：目前只应来自侧板与底板端面的共面重叠（2mm 细缝，同平面同材质，视觉无影响）
  odd = hl.sum { |f| f.loops[1..-1].count { |lp| !tslot_ok?(lp, u) } }
  rep << format('非腰圆内环 %d 个%s', odd, odd.zero? ? '' : '（板端共面重叠细缝，无害）')
  # 5) 腰圆孔内环的 z 范围必须在板高之内（否则就是孔开在空气里）
  zs = []
  hl.each do |f|
    f.loops[1..-1].each do |lp|
      next unless tslot_ok?(lp, u)
      lp.vertices.each { |v| zs << v.position.z }
    end
  end
  unless zs.empty?
    zmin = zs.min / u
    zmax = zs.max / u
    okz = zmin > -1.0 && zmax < h + 1.0
    rep << format('孔内环 z %.1f..%.1f mm（板高 0..%.0f）%s', zmin, zmax, h, okz ? 'OK' : '!! 悬空')
  end
  # 6) 悬空孔圈：tslot_cut 在没有板的位置也能生成环面，会在模型里留下孤立的双环小面
  orp = fs.select { |f| f.loops.length == 2 && f.area / u2 > 120 && f.area / u2 < 300 }
  rep << format('疑似悬空孔圈 %d 个 %s', orp.length, orp.empty? ? 'OK' : '!! 有悬空孔')
  rep << format('面总数 %d', fs.length)
  rep.each { |s| tlog('CHK|' + tag + '|' + s) }
end

tselfcheck('弯通', insts[0][1], w, h, d, 1, 365250.0)
tselfcheck('四通', insts[1][1], w, h, d, 4, 663000.0)

IMG_W = 2100
IMG_H = 1100
view = model.active_view

if File.exist?(File.join(SK_KB, 'quick.txt'))
  tray_fit_points(view, boxes, tvec(0.20, -0.80, 0.56), 32.0,
                  IMG_W.to_f / IMG_H.to_f, 1.10)
  tlog('QUICK：跳过 4 张渲染与存盘')
  tlog('=== DONE ===')
  return
end

# 点投影到像素：给图面标注提供坐标
def tproj(view, pt, iw, ih)
  cam = view.camera
  e = cam.eye
  tg = cam.target
  up = cam.up
  f = Geom::Vector3d.new(tg.x - e.x, tg.y - e.y, tg.z - e.z).normalize
  r = f.cross(up).normalize
  u = r.cross(f).normalize
  v = Geom::Vector3d.new(pt.x - e.x, pt.y - e.y, pt.z - e.z)
  dep = v.dot(f)
  return nil if dep <= 1e-4
  tv = Math.tan(cam.fov * Math::PI / 360.0)
  th = tv * (iw.to_f / ih.to_f)
  [(v.dot(r) / (dep * th) + 1.0) * 0.5 * iw,
   (1.0 - v.dot(u) / (dep * tv)) * 0.5 * ih]
end

tray_fit_points(view, boxes, tvec(0.20, -0.80, 0.56), 32.0,
                IMG_W.to_f / IMG_H.to_f, 1.10)
view.write_image(File.join(SK_KB, 't300_family.png'), IMG_W, IMG_H, true)
tlog('render family ok')

insts.each do |name, inst|
  b = tbb([inst])
  next unless b
  cx = (b[:min][0] + b[:max][0]) / 2.0
  cy = (b[:min][1] + b[:max][1]) / 2.0
  p = tproj(view, Geom::Point3d.new(cx, cy, b[:max][2]), IMG_W, IMG_H)
  tlog(format('LBL|%s|%.0f|%.0f', name, p[0], p[1])) if p
end

def tray_solo(view, insts, key, dir, fov_deg, path, margin = 1.06)
  keep = nil
  insts.each { |n, i| keep = i if n.include?(key) }
  return tlog('solo miss ' + key) unless keep
  hid = []
  insts.each do |_n, i|
    next if i == keep
    hid << i
    i.hidden = true
  end
  b = tbb([keep])
  tray_fit_camera(view, b, tvec(dir[0], dir[1], dir[2]), fov_deg, 1600.0 / 1100.0, margin) if b
  ok = view.write_image(path, 1600, 1100, true)
  hid.each { |i| i.hidden = false }
  tlog('solo ' + key + ' -> ' + ok.to_s)
end

tray_solo(view, insts, '水平弯通', [-0.38, -0.42, 0.82], 30.0,
          File.join(SK_KB, 't300_bend.png'), 1.10)
tray_solo(view, insts, '水平四通', [0.30, -0.62, 0.73], 30.0,
          File.join(SK_KB, 't300_cross.png'), 1.08)

# 局部放大：验证两端腰圆孔是真贯穿、孔位在板中心高度
def tray_zoom(view, insts, key, box_mm, dir, fov_deg, path, margin = 1.05)
  keep = nil
  insts.each { |n, i| keep = i if n.include?(key) }
  return tlog('zoom miss ' + key) unless keep
  hid = []
  insts.each do |_n, i|
    next if i == keep
    hid << i
    i.hidden = true
  end
  b = { min: [tmm(box_mm[0]), tmm(box_mm[1]), tmm(box_mm[2])],
        max: [tmm(box_mm[3]), tmm(box_mm[4]), tmm(box_mm[5])] }
  tray_fit_camera(view, b, tvec(dir[0], dir[1], dir[2]), fov_deg, 1600.0 / 1100.0, margin)
  ok = view.write_image(path, 1600, 1100, true)
  hid.each { |i| i.hidden = false }
  tlog('zoom ' + key + ' -> ' + ok.to_s)
end

tray_zoom(view, insts, '水平弯通', [480, 20, -40, 790, 380, 200], [0.55, -0.74, 0.38], 30.0,
          File.join(SK_KB, 't300_bend_holes.png'), 1.06)
tray_zoom(view, insts, '水平四通', [1970, 500, -40, 2310, 900, 200], [0.55, -0.74, 0.38], 30.0,
          File.join(SK_KB, 't300_cross_holes.png'), 1.06)

# 回到总图机位，便于用户直接在 SK 里继续查看
tray_fit_points(view, boxes, tvec(0.20, -0.80, 0.56), 32.0,
                IMG_W.to_f / IMG_H.to_f, 1.10)

if !File.exist?(File.join(SK_KB, 'save_on.txt'))
  tlog('skip save (no save_on.txt)')
  tlog('=== DONE ===')
  return
end
dst = File.join(SK_OUT, '线槽_300x150_水平弯通与四通.skp')
ok = begin
  model.save_copy(dst)
rescue StandardError => e
  tlog('save_copy fail: ' + e.message)
  false
end
unless ok
  ok = begin
    model.save(dst)
  rescue StandardError => e
    tlog('save fail: ' + e.message)
    false
  end
end
tlog('save result=' + ok.to_s + ' -> ' + dst)
tlog('=== DONE ===')
