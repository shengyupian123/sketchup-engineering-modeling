# ---- [skill] 路径自适配：无需绑定任何个人机器 ----
# 用法：把本技能包放到任意目录，设置环境变量 SK_KB 指向一个可写工作目录即可。
# 未设置时回退到脚本所在目录，保证解压即用。
SK_KB ||= ENV['SK_KB'] || File.expand_path('.', __dir__)
# ---- [skill] end ----

# ============================================================
# rack_shots2.rb — 只调机位出图（模型已存在，不重建）
#   1) adj_joint.png  角部俯视：槽钢与柱顶板的 M12 沉头螺栓
#   2) adj_under.png  底部仰视：节点连接板 + M12 螺栓头/螺母
# ============================================================
u = 1.0 / 25.4
LOG = File.join(SK_KB, 'rack_shot_log.txt')
File.delete(LOG) if File.exist?(LOG)

def slog(s)
  File.open(LOG, 'a') { |f| f.puts('[' + Time.now.strftime('%H:%M:%S') + '] ' + s.to_s) }
rescue StandardError
  nil
end

def acam(view, eye, tgt, fov, up = [0, 0, 1], persp = true)
  view.camera = Sketchup::Camera.new(
    Geom::Point3d.new(eye[0] / 25.4, eye[1] / 25.4, eye[2] / 25.4),
    Geom::Point3d.new(tgt[0] / 25.4, tgt[1] / 25.4, tgt[2] / 25.4),
    Geom::Vector3d.new(up[0], up[1], up[2])
  )
  view.camera.perspective = persp
  view.camera.fov = fov
end

m = Sketchup.active_model
v = m.active_view
begin
  m.shadow_info['DisplayShadows'] = false
rescue StandardError
  nil
end
# 统一背景色，消除天空/地面分界线
begin
  ro = m.rendering_options
  bg = Sketchup::Color.new(233, 236, 239)
  ro['BackgroundColor'] = bg
  ro['SkyColor'] = bg
  ro['GroundColor'] = bg
  ro['DrawGround'] = false
  ro['DrawUnderground'] = false
rescue StandardError => e
  slog('bg warn ' + e.message)
end
m.entities.each do |e|
  next unless e.is_a?(Sketchup::Group)
  e.entities.each do |c|
    next unless c.is_a?(Sketchup::Group)
    c.entities.grep(Sketchup::Edge).each { |ed| ed.hidden = false }
  end
  e.entities.grep(Sketchup::Edge).each { |ed| ed.hidden = false }
end

shots = [
  # 角部俯视：看槽钢腹板上的 4 个沉头螺栓 + 柱顶板
  ['adj_joint.png', [-430.0, -430.0, 640.0], [95.0, 95.0, 258.0], 30.0, 1500, 1150, [0, 0, 1]],
  # 底部仰视：看节点连接板与螺栓头
  ['adj_under.png', [1520.0, 1420.0, 55.0], [960.0, 880.0, 243.0], 34.0, 1600, 1200, [0, 0, 1]]
]

shots.each do |fn, eye, tgt, fov, iw, ih, up|
  begin
    acam(v, eye, tgt, fov, up)
    ok = v.write_image(File.join(SK_KB, '') + fn, iw, ih, true)
    slog('出图 ' + fn + ' ' + ok.to_s)
  rescue StandardError => e
    slog('出图失败 ' + fn + ' ' + e.class.to_s + ': ' + e.message)
  end
end

# 平面布置：隐藏散力架 + 节点板组，只留 6 套支腿
begin
  hid = []
  m.entities.grep(Sketchup::Group).each do |g|
    nm = g.name.to_s
    next unless nm.include?('散力架') || nm.include?('节点连接板')
    g.hidden = true
    hid << g
  end
  acam(v, [1500.0, 900.0, 5200.0], [1500.0, 900.0, 0.0], 26.0, [0, 1, 0], false)
  v.camera.height = 2400.0 / 25.4
  ok = v.write_image(File.join(SK_KB, 'adj_plan.png'), 1700, 1200, true)
  slog('出图 adj_plan.png ' + ok.to_s + ' 隐藏 ' + hid.length.to_s + ' 组')
ensure
  hid.each { |g| g.hidden = false } if hid
end

slog('=== DONE ===')
