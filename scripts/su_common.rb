# ---- [skill] 路径自适配：无需绑定任何个人机器 ----
# 用法：把本技能包放到任意目录，设置环境变量 SK_KB 指向一个可写工作目录即可。
# 未设置时回退到脚本所在目录，保证解压即用。
SK_KB ||= ENV['SK_KB'] || File.expand_path('.', __dir__)
# ---- [skill] end ----

# SketchUp 2025 (25.0.571 / Ruby 3.2.2) verified common helpers.
# Load with:  load "SK_KB/su_common.rb"
# All helpers discovered/fixed on 2026-12-03. See project memory for details.

require 'sketchup.rb'

SU_SCRIPTS = File.join(__dir__, '')

# --- logging ---------------------------------------------------------------
def su_step(log, name)
  t = Time.now
  begin
    result = yield
    log << "OK   #{name} (#{(Time.now - t).round(2)}s)"
    result
  rescue => e
    log << "FAIL #{name}: #{e.class}: #{e.message}"
    log << "  #{e.backtrace.first(4).join("\n  ")}"
    nil
  end
end

# --- entity collection (Entities has NO .faces / .edges in this build) -----
def su_faces(ge)
  ge.to_a.select { |e| e.is_a?(Sketchup::Face) }
end

def su_edges(ge)
  ge.to_a.select { |e| e.is_a?(Sketchup::Edge) }
end

def su_pt(x, y, z)
  Geom::Point3d.new(x, y, z)
end

def su_vec(x, y, z)
  Geom::Vector3d.new(x, y, z)
end

# WARNING: in this build Vector3d#* does NOT accept a scalar
# ("Cannot convert argument to Geom::Vector3d"). Scale components manually.
def su_scale(v, s)
  Geom::Vector3d.new(v.x * s, v.y * s, v.z * s)
end

# Vector3d#normalize returns a new vector; it does not mutate in place.
def su_unit(v)
  v.normalize
end

# --- materials -------------------------------------------------------------
def su_material(model, name, rgb, alpha = nil)
  m = model.materials[name] || model.materials.add(name)
  m.color = Sketchup::Color.new(*rgb)
  m.alpha = alpha unless alpha.nil?
  m
end

def su_rainbow_color(t)
  stops = [
    [255, 60, 60], [255, 200, 40], [80, 220, 90],
    [60, 220, 230], [70, 110, 245], [200, 80, 235], [255, 60, 60]
  ]
  x = (t % 1.0) * (stops.length - 1)
  i = x.floor
  f = x - i
  a, b = stops[i], stops[i + 1]
  Sketchup::Color.new(
    (a[0] + (b[0] - a[0]) * f).round,
    (a[1] + (b[1] - a[1]) * f).round,
    (a[2] + (b[2] - a[2]) * f).round
  )
end

# --- basic solids ----------------------------------------------------------
# Extrude a polygon so it moves toward `vec` regardless of face orientation.
def su_prism(ge, points, vec)
  f = ge.add_face(points)
  return nil unless f
  d = f.normal.dot(vec) >= 0 ? vec.length : -vec.length
  f.pushpull(d)
  f
end

def su_slab(ge, x, y, z, w, d, h)
  su_prism(ge, [su_pt(x, y, z), su_pt(x + w, y, z),
                su_pt(x + w, y + d, z), su_pt(x, y + d, z)], su_vec(0, 0, h))
end

def su_circle_face(ge, center, normal, radius, segments = 24)
  # add_circle creates loose edges only; it does NOT auto-create a face.
  # Must call add_face(edges) explicitly (verified 2026-12-03).
  edges = ge.add_circle(center, normal, radius, segments)
  face = ge.add_face(edges)
  [face, edges]
end

# IMPORTANT: an empty Group is auto-deleted in this build. Always seed it.
def su_group(root, name, seed = true)
  g = root.add_group
  g.name = name
  g.entities.add_line(su_pt(0, 0, 0), su_pt(1, 0, 0)) if seed
  g
end

def su_remove_seed(g)
  t = g.entities.to_a.find { |e| e.is_a?(Sketchup::Edge) && e.length < 2 }
  g.entities.erase_entities([t]) if t
end

def su_hide_edges(ge)
  su_edges(ge).each { |e| e.hidden = true }
end

# --- parametric mesh helpers ----------------------------------------------
# Curved pipe frame: centerline arc of radius R in XY plane, cross-section
# spanned by radial normal and global Z.
def su_arc_point(s, alpha, radius, r_center)
  phi = s / r_center
  c = Math.cos(phi)
  n = Math.sin(phi)
  su_pt(r_center * c + radius * Math.cos(alpha) * c,
        r_center * n + radius * Math.cos(alpha) * n,
        radius * Math.sin(alpha))
end

def su_rifling_radius(alpha, s, r_in, depth, grooves, pitch, sigma = 0.13)
  phase = 2 * Math::PI * s / pitch
  period = 2 * Math::PI / grooves
  d = (alpha - phase) % period
  d -= period if d > period / 2.0
  r_in + depth * Math.exp(-((d / sigma) ** 2))
end

# Build a swept surface mesh. `twisted` surfaces MUST use triangles:
# add_faces_from_mesh silently skips twisted quads (verified 2026-12-03).
def su_sweep_mesh(s0, s1, r_center, r0, r1, seg_circ, twisted = false)
  mesh = Geom::PolygonMesh.new
  a0 = []; a1 = []
  (0..seg_circ).each do |j|
    alpha = j * 2 * Math::PI / seg_circ
    r0j = r0.is_a?(Proc) ? r0.call(alpha, s0) : r0
    r1j = r1.is_a?(Proc) ? r1.call(alpha, s1) : r1
    a0 << mesh.add_point(su_arc_point(s0, alpha, r0j, r_center))
    a1 << mesh.add_point(su_arc_point(s1, alpha, r1j, r_center))
  end
  (0...seg_circ).each do |j|
    if twisted
      mesh.add_polygon([a0[j], a1[j], a0[j + 1]])
      mesh.add_polygon([a0[j + 1], a1[j], a1[j + 1]])
    else
      mesh.add_polygon([a0[j], a1[j], a1[j + 1], a0[j + 1]])
    end
  end
  mesh
end

SMOOTH_FLAGS = Geom::PolygonMesh::AUTO_SOFTEN

# --- output ----------------------------------------------------------------
# Model#save_as does NOT exist. save(path) works; first save may show a
# "Purge unused" modal -> Alt+N ("No") from the caller / automation wrapper.
def su_save(model, skp_path, png_path = nil, w = 1600, h = 1000)
  model.save(skp_path)
  model.active_view.write_image(png_path, w, h, true) if png_path
end
