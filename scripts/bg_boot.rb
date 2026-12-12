# ---- [skill] 路径自适配：无需绑定任何个人机器 ----
# 用法：把本技能包放到任意目录，设置环境变量 SK_KB 指向一个可写工作目录即可。
# 未设置时回退到脚本所在目录，保证解压即用。
SK_KB ||= ENV['SK_KB'] || File.expand_path('.', __dir__)
# ---- [skill] end ----

# bg_boot.rb — 由 SketchUp.exe -RubyStartup "<本文件>" 在启动时执行
# 目的：绕开 Plugins 目录自动加载不生效的问题，启动即挂后台监听器。
# 任何异常只写日志，绝不弹窗（后台模式一弹窗就是死锁）。

BOOT_LOG = File.join(SK_KB, 'bg/_boot.log')

def bg_boot_note(msg)
  File.open(BOOT_LOG, 'a') { |f| f.puts("[#{Time.now.strftime('%Y-%m-%d %H:%M:%S')}] #{msg}") }
rescue Exception
  nil
end

bg_boot_note('RubyStartup fired')
begin
  load File.join(__dir__, 'su_bg_server.rb')
  bg_boot_note('server loaded, timer=' + $su_bg_timer.inspect)
rescue Exception => e
  bg_boot_note("load fail #{e.class}: #{e.message}")
  (e.backtrace || []).first(6).each { |b| bg_boot_note('  ' + b) }
end
