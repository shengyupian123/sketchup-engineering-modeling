# ---- [skill] 路径自适配：无需绑定任何个人机器 ----
# 用法：把本技能包放到任意目录，设置环境变量 SK_KB 指向一个可写工作目录即可。
# 未设置时回退到脚本所在目录，保证解压即用。
SK_KB ||= ENV['SK_KB'] || File.expand_path('.', __dir__)
# ---- [skill] end ----
SK_OUT ||= ENV['SK_OUT'] || File.join(SK_KB, 'out')

# tray_family.rb — 镀锌金属线槽 400×200 族库（v2 按实物修正）
# 1 直段 / 2 水平直角弯通(内角45°斜切) / 3 直角上弯 / 4 断面样板
# 5 水平三通(八字斜切) / 6 上垂直三通(竖直上翻) / 7 S型上折弯
load File.join(__dir__, 'su_common.rb')
load File.join(__dir__, 'tray_lib.rb')
load File.join(__dir__, 'tray_fit.rb')

File.delete(TRAY_LOG) if File.exist?(TRAY_LOG)
tlog('=== 镀锌线槽族库 v2 开始 ===')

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
cov  = su_material(model, '镀锌盖板', [176, 184, 191])

tw = 400.0
th = 200.0
tt = 2.0

base  = { w: tw, h: th, t: tt, mat: galv }
run_c = base.merge(cover: true, cmat: cov)
run_o = base.merge(cover: false)
run_s = base.merge(cover: true, cmat: cov, smooth: true)

specs = []

# ---------- 1. 直段 2000（2m 一节，盖板每侧宽 15，两端两侧板各 3 个腰圆孔）----------
specs << ['直段 400×200 L2000', [1000, 300, 0], lambda do |ge|
  fit_straight(ge, w: tw, h: th, t: tt, ln: 2000, ov: 15, lip: 25, mat: galv, cmat: cov)
end]

# ---------- 2. 水平直角弯通（内角 45° 斜切，两开口直线段加长到 300 开腰圆孔）----------
specs << ['水平直角弯通 400×200', [2670, 300, 0], lambda do |ge|
  fit_bend_chamfer(ge, w: tw, h: th, t: tt, d: 200, ls: 290, mat: galv)
end]

# ---------- 3. 直角上弯（垂直上弯 90°，R300）----------
specs << ['直角上弯 90° R300', [3520, 300, 0], lambda do |ge|
  st = tray_path(tpt(0, 0, 0), tvec(1, 0, 0),
                 [[:line, 60, 0], [:arc, 90, 300], [:line, 60, 0]], tvec(0, -1, 0))
  tray_run(ge, tray_frames(st, :vert, tvec(0, 1, 0)), **run_o.merge(smooth: true))
end]

# ---------- 4. 断面样板 L240 ----------
specs << ['断面样板 400×200 t2', [4220, 300, 0], lambda do |ge|
  st = tray_path(tpt(0, 0, 0), tvec(0, 1, 0), [[:line, 240, 0]], tvec(0, 0, 1))
  tray_run(ge, tray_frames(st, :horiz), **run_o)
end]

# ---------- 5. 水平三通（支线同平面，八字斜切过渡）----------
specs << ['水平三通 400×200', [800, -1000, 0], lambda do |ge|
  fit_tee_h(ge, w: tw, h: th, t: tt, lm: 690, lb: 590, d: 200, mat: galv)
end]

# ---------- 6. 上垂直三通（支线竖直向上立起，顶口敞开）----------
specs << ['上垂直三通 400×200', [2420, -1000, 0], lambda do |ge|
  fit_tee_v(ge, w: tw, h: th, t: tt, lm: 450, d: 100, hb: 400, mat: galv)
end]

# ---------- 7. 上翻弯线槽（S 型上折，直线段 + 45° 斜段，锐角折弯）----------
specs << ['上翻弯线槽 400×200 升400', [3900, -1000, 0], lambda do |ge|
  fit_offset_bend(ge, w: tw, h: th, t: tt, rise: 400, l1: 260, l2: 260,
                  cov: 15, lip: 25, ct: tt, mat: galv, cmat: cov)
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
  b = tbb([inst])
  boxes << b
  d = tdims_mm(inst)
  if d
    tlog(format('%-24s 外廓(mm) %4.0f x %4.0f x %3.0f', name, d[0], d[1], d[2]))
  end
end

bb = tbb(insts.map { |_n, i| i })
tlog(format('总包络 %.0f x %.0f x %.0f mm',
            (bb[:max][0] - bb[:min][0]) / TRAY_U,
            (bb[:max][1] - bb[:min][1]) / TRAY_U,
            (bb[:max][2] - bb[:min][2]) / TRAY_U))

IMG_W = 2100
IMG_H = 1050
view = model.active_view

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

tray_fit_points(view, boxes, tvec(0.26, -0.72, 0.68), 34.0,
                IMG_W.to_f / IMG_H.to_f, 1.10)
view.write_image(File.join(SK_KB, 'tray_family.png'), IMG_W, IMG_H, true)
tlog('render family ok')

# 标注锚点：每个构件包围盒顶面中心，投影成像素坐标
insts.each do |name, inst|
  b = tbb([inst])
  next unless b
  cx = (b[:min][0] + b[:max][0]) / 2.0
  cy = (b[:min][1] + b[:max][1]) / 2.0
  p = tproj(view, Geom::Point3d.new(cx, cy, b[:max][2]), IMG_W, IMG_H)
  tlog(format('LBL|%s|%.0f|%.0f', name, p[0], p[1])) if p
end

# 单件特写：临时隐藏其他构件，并按构件自身包围盒自动取景（手填距离反复失准）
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
  if b
    tray_fit_camera(view, b, tvec(dir[0], dir[1], dir[2]), fov_deg, 1600.0 / 1100.0, margin)
  end
  ok = view.write_image(path, 1600, 1100, true)
  hid.each { |i| i.hidden = false }
  tlog('solo ' + key + ' -> ' + ok.to_s)
end

tray_solo(view, insts, '水平直角弯通', [-0.38, -0.42, 0.82], 30.0,
          File.join(SK_KB, 'fit_bend.png'), 1.10)
tray_solo(view, insts, '水平三通', [0.30, -0.58, 0.76], 30.0,
          File.join(SK_KB, 'fit_teeh.png'), 1.08)
tray_solo(view, insts, '上垂直三通', [0.46, -0.56, 0.69], 30.0,
          File.join(SK_KB, 'fit_teev.png'), 1.08)
tray_solo(view, insts, '上翻弯线槽', [0.42, -0.78, 0.46], 24.0,
          File.join(SK_KB, 'fit_sbend.png'), 1.05)

# 局部放大：验证腰圆孔是真开穿了（box 为毫米，只保留该构件）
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

tray_zoom(view, insts, '直段', [-40, 30, -40, 500, 570, 280], [-0.62, -0.52, 0.59], 30.0,
          File.join(SK_KB, 'zoom_straight.png'), 1.06)
tray_zoom(view, insts, '水平三通', [360, -1680, -40, 1040, -1320, 280], [-0.58, -0.66, 0.48], 30.0,
          File.join(SK_KB, 'zoom_teeh.png'), 1.06)
tray_zoom(view, insts, '水平直角弯通', [2880, -230, -40, 3230, 310, 260], [0.34, -0.86, 0.38], 30.0,
          File.join(SK_KB, 'zoom_bend.png'), 1.06)
tray_zoom(view, insts, '上翻弯线槽', [3400, -1230, -40, 3710, -760, 260], [-0.34, -0.82, 0.46], 30.0,
          File.join(SK_KB, 'zoom_sbend.png'), 1.06)

tray_fit_points(view, boxes, tvec(0.26, -0.72, 0.68), 34.0,
                IMG_W.to_f / IMG_H.to_f, 1.10)

if !File.exist?(File.join(SK_KB, 'save_on.txt'))
  tlog('skip save (no save_on.txt)')
  tlog('=== DONE ===')
  return
end
dst = File.join(SK_OUT, '镀锌线槽族库_400x200.skp')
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
