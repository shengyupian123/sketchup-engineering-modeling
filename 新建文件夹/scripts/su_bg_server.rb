# ---- [skill] 路径自适配：无需绑定任何个人机器 ----
# 用法：把本技能包放到任意目录，设置环境变量 SK_KB 指向一个可写工作目录即可。
# 未设置时回退到脚本所在目录，保证解压即用。
SK_KB ||= ENV['SK_KB'] || File.expand_path('.', __dir__)
# ---- [skill] end ----

# su_bg_server.rb — SK 后台任务监听器（零前台占用，不抢鼠标键盘）
# 由 Plugins/su_bg_watcher.rb 在 SK 启动时自动 load。
#
# 协议：
#   su_kb/su_bg.py 把 .rb 任务文件投进 bg/in/，本监听器按文件名顺序 load，
#   日志写 bg/log/<任务名>.log，结束行固定为：  === END <任务名> rc=<n> ===
#   其中 rc=0 成功，rc=1 脚本抛异常。
#
# 设计要点：
#   1) 用 UI.start_timer 轮询目录 —— SK 主线程内执行，不需要任何键盘/焦点。
#   2) 任务执行期间 busy=true，防止 timer 重入。
#   3) 执行前 purge_unused，避免 model.save 弹「清除未使用项」模态框把 SK 卡死
#      （watcher 模式下没人按键，弹窗 = 死锁）。
#   4) rescue Exception（含 SyntaxError），失败只写日志，绝不弹窗打扰用户。

require 'sketchup.rb'
require 'fileutils'

module SuBg
  ROOT     = File.join(SK_KB, 'bg')
  DIR_IN   = ROOT + '/in'
  DIR_DONE = ROOT + '/done'
  DIR_LOG  = ROOT + '/log'
  HB       = ROOT + '/heartbeat.txt'
  TICK     = 1.0
  HB_EVERY = 5.0

  class << self
    attr_accessor :busy, :hb_at
  end
  self.busy  = false
  self.hb_at = Time.at(0)

  def self.log(path, msg)
    File.open(path, 'a') { |f| f.puts("[#{Time.now.strftime('%m-%d %H:%M:%S')}] #{msg}") }
  rescue StandardError
    nil
  end

  def self.dirs
    [DIR_IN, DIR_DONE, DIR_LOG].each { |d| FileUtils.mkdir_p(d) unless File.directory?(d) }
  rescue StandardError
    nil
  end

  def self.beat(force = false)
    return unless force || (Time.now - self.hb_at) >= HB_EVERY
    self.hb_at = Time.now
    File.write(HB, Time.now.strftime('%Y-%m-%d %H:%M:%S'))
  rescue StandardError
    nil
  end

  # 清掉未引用项，让 save 时不弹「清除未使用项」模态框
  def self.purge_unused(model)
    return if model.nil?
    begin; model.definitions.purge_unused; rescue StandardError; end
    begin; model.materials.purge_unused;   rescue StandardError; end
    begin; model.layers.purge_unused;      rescue StandardError; end
  rescue StandardError
    nil
  end

  def self.run_job(src)
    name = File.basename(src)
    lg   = DIR_LOG + '/' + name.sub(/\.rb\z/, '.log')
    work = DIR_DONE + '/' + name
    FileUtils.mv(src, work)          # 先移出 in/，防重入也防被客户端误删
    log(lg, "START #{name}")
    t0 = Time.now
    rc = 0
    begin
      purge_unused(Sketchup.active_model)
      load work                      # 用 load 而非 eval：文件顶层 return 合法
      log(lg, format('OK   %.1fs', Time.now - t0))
    rescue Exception => e
      rc = 1
      log(lg, "ERROR #{e.class}: #{e.message}")
      (e.backtrace || []).first(8).each { |b| log(lg, '  ' + b) }
    end
    log(lg, "=== END #{name} rc=#{rc} ===")
    rc
  end

  def self.tick
    beat
    dirs
    return if self.busy
    src = Dir.glob(DIR_IN + '/*.rb').sort.first
    return if src.nil?
    self.busy = true
    $su_bg_running = true
    begin
      run_job(src)
    rescue Exception => e
      log(DIR_LOG + '/_watcher.log', "tick fatal #{e.class}: #{e.message}")
    ensure
      self.busy = false
      $su_bg_running = false
    end
  end

  def self.start
    return if $su_bg_timer
    dirs
    beat(true)
    $su_bg_timer = UI.start_timer(TICK, true) do
      begin
        tick
      rescue Exception => e
        log(DIR_LOG + '/_watcher.log', "tick outer #{e.class}: #{e.message}")
      end
    end
    log(DIR_LOG + '/_watcher.log', "监听器启动 pid=#{Process.pid} tick=#{TICK}s")
  end
end

SuBg.start
