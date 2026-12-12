# [skill] 路径自适配：设置环境变量 SK_KB 指向可写工作目录；未设置用脚本所在目录
import os
SK_KB = os.environ.get('SK_KB') or os.path.dirname(os.path.abspath(__file__))

#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""su_bg.py — 给运行中的 SketchUp 投递后台任务，完全不抢前台。

依赖：SK 内已加载 su_bg_server.rb
      （由 Plugins/su_bg_watcher.rb 随 SK 启动自动加载）

  python su_bg.py status                         看监听器是否活着、队列积压
  python su_bg.py run <脚本.rb> [--timeout 300]   投一个脚本文件
  python su_bg.py code "<ruby 代码>" [--timeout 120]  后台执行 Ruby 片段，返回 inspect 结果
  python su_bg.py flush                          清空未执行的队列

原理：把任务写成 .rb 丢进 bg/in/，SK 内的 timer 自己取走执行，
      本脚本只轮询 bg/log/ 等 "=== END <name> rc=<n> ===" 结束标记。
      全程零键盘、零鼠标、零焦点。
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
import time
from datetime import datetime

try:
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')
except Exception:
    pass

ROOT = os.path.join(SK_KB, 'bg')
IN_DIR = ROOT + '/in'
DONE_DIR = ROOT + '/done'
LOG_DIR = ROOT + '/log'
HB = ROOT + '/heartbeat.txt'
HOLO = 25.0                 # 心跳超过这么多秒就算监听器没在跑

END_RE = re.compile(r'=== END (\S+) rc=(\d+) ===')


def ensure_dirs():
    for d in (IN_DIR, DONE_DIR, LOG_DIR):
        try:
            os.makedirs(d, exist_ok=True)
        except OSError:
            pass


def hb_age():
    try:
        return time.time() - os.path.getmtime(HB)
    except OSError:
        return None


def alive():
    a = hb_age()
    return a is not None and a <= HOLO


def check_alive():
    if alive():
        return True
    a = hb_age()
    print('[x] 后台监听器没有心跳：' +
          ('从未启动' if a is None else '上次心跳 %.0f 秒前' % a))
    print('    处理办法：重启 SketchUp（Plugins/su_bg_watcher.rb 会自动加载），')
    print('              或用旧注入通道执行一次  load "SK_KB/su_bg_server.rb"')
    return False


def safe_tag(s):
    t = re.sub(r'[^0-9A-Za-z_-]+', '_', s).strip('_')
    return (t or 'job')[:24]


def new_name(tag):
    return datetime.now().strftime('%Y%m%d-%H%M%S') + '_' + safe_tag(tag) + '.rb'


def log_path_of(name):
    return LOG_DIR + '/' + re.sub(r'\.rb$', '', name) + '.log'


def queue():
    try:
        return sorted(f for f in os.listdir(IN_DIR) if f.endswith('.rb'))
    except OSError:
        return []


def clear_queue(verbose=True):
    dropped = []
    for f in queue():
        try:
            os.remove(os.path.join(IN_DIR, f))
            dropped.append(f)
        except OSError:
            pass
    if verbose and dropped:
        print('[i] 作废队列里未执行的 %d 个任务：%s' % (len(dropped), ', '.join(dropped)))
    return dropped


def close_modal():
    """卡在模态对话框时，从外部发 WM_CLOSE 解除（零抢屏）。返回是否真的发过。"""
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'win_enum.py')
    if not os.path.isfile(p):
        return False
    try:
        r = subprocess.run([sys.executable, p, 'close'], capture_output=True,
                           text=True, timeout=25, errors='replace')
        return 'WM_CLOSE' in (r.stdout or '')
    except Exception:
        return False


def wait_job(name, timeout, watchdog=30.0):
    """返回 (timed_out, text, rc, elapsed)。超过 watchdog 秒无进展就尝试解除模态框。"""
    lp = log_path_of(name)
    t0 = time.time()
    txt = ''
    wd_hits = 0
    while True:
        try:
            with open(lp, 'r', encoding='utf-8', errors='replace') as f:
                txt = f.read()
        except OSError:
            txt = txt or ''
        m = END_RE.search(txt)
        if m:
            return False, txt, int(m.group(2)), time.time() - t0
        el = time.time() - t0
        if el > timeout:
            return True, txt, None, el
        if wd_hits < 3 and el > watchdog * (wd_hits + 1):
            wd_hits += 1
            if close_modal():
                print('[!] 等了 %.0f 秒无进展，已发 WM_CLOSE 解除模态对话框' % el)
            else:
                print('[!] 等了 %.0f 秒无进展（未发现模态对话框）' % el)
        time.sleep(0.4)


def ensure_ready(args):
    ensure_dirs()
    if not check_alive():
        return False
    if not args.keep_queue:
        clear_queue()
    return True


def submit(body, tag, name=None):
    name = name or new_name(tag)
    dst = os.path.join(IN_DIR, name)
    with open(dst, 'w', encoding='utf-8', newline='\n') as f:
        f.write(body)
    return name


def report(name, timeout, tail=None):
    print('[>] 已投递 %s，SK 将在 1 秒内取走（后台执行，不占前台）' % name)
    timed_out, txt, rc, el = wait_job(name, timeout)
    if txt.strip():
        print('-' * 62)
        print(txt.strip())
        print('-' * 62)
    if timed_out:
        print('[x] 等待 %.0f 秒仍未结束。SK 可能卡在模态对话框，或任务过重。' % el)
        print('    检查：bg/log/%s 与 su_kb/tray_log.txt' % name)
        return 3
    if tail:
        try:
            with open(tail, 'r', encoding='utf-8', errors='replace') as f:
                lines = f.readlines()
            print('[tail] %s（末 %d 行）' % (tail, min(20, len(lines))))
            sys.stdout.write(''.join(lines[-20:]))
        except OSError as e:
            print('[!] 读不到 %s：%s' % (tail, e))
    print('[=] 完成，用时 %.1fs，rc=%d' % (el, rc))
    return rc


def cmd_status(args):
    ensure_dirs()
    a = hb_age()
    if a is None:
        print('监听器：未启动（没有 heartbeat.txt）')
    elif a <= HOLO:
        print('监听器：在线（心跳 %.0f 秒前）' % a)
    else:
        print('监听器：疑似离线（心跳 %.0f 秒前，阈值 %.0f 秒）' % (a, HOLO))
    q = queue()
    print('待执行队列：%d 个%s' % (len(q), ('  ' + ', '.join(q)) if q else ''))
    server = os.path.join(SK_KB, 'su_bg_server.rb')
    print('实现文件：%s' % ('存在' if os.path.isfile(server) else '缺失'))
    err = ROOT + '/_plugin_error.txt'
    if os.path.isfile(err):
        print('[!] 加载错误记录：')
        with open(err, 'r', encoding='utf-8', errors='replace') as f:
            print(f.read().strip()[:800])
    logs = sorted(
        (os.path.join(LOG_DIR, f) for f in os.listdir(LOG_DIR) if f.endswith('.log')),
        key=os.path.getmtime, reverse=True)[:3] if os.path.isdir(LOG_DIR) else []
    for lp in logs:
        print('· %s' % os.path.basename(lp))
        with open(lp, 'r', encoding='utf-8', errors='replace') as f:
            for line in f.readlines()[-4:]:
                print('    ' + line.rstrip())
    return 0


def cmd_flush(args):
    ensure_dirs()
    d = clear_queue()
    print('已清空 %d 个未执行任务' % len(d))
    return 0


def cmd_run(args):
    src = os.path.abspath(args.script)
    if not os.path.isfile(src):
        print('[x] 找不到脚本：%s' % src)
        return 1
    if not ensure_ready(args):
        return 2
    with open(src, 'r', encoding='utf-8', errors='replace') as f:
        body = f.read()
    name = submit(body, os.path.splitext(os.path.basename(src))[0])
    return report(name, args.timeout, args.tail)


def cmd_code(args):
    if not ensure_ready(args):
        return 2
    name = new_name('code')
    lp = log_path_of(name).replace('\\', '/')
    body = (
        "$su_bg_result = begin\n" + args.code + "\nend\n" +
        "begin\n" +
        "  File.open(\"%s\", 'a') { |f| f.puts('RESULT ' + $su_bg_result.inspect) }\n" % lp +
        "rescue Exception => e\n" +
        "  File.open(\"%s\", 'a') { |f| f.puts('RESULT-ERR ' + e.class.to_s + ': ' + e.message) }\n" % lp +
        "end\n"
    )
    submit(body, 'code', name)
    return report(name, args.timeout, args.tail)


def main():
    ap = argparse.ArgumentParser(add_help=True, description='SketchUp 后台任务投递（不抢前台）')
    sub = ap.add_subparsers(dest='action')

    p_run = sub.add_parser('run', help='投递脚本文件')
    p_run.add_argument('script')
    p_run.add_argument('--timeout', type=float, default=300.0)
    p_run.add_argument('--tail', default=None, help='结束后顺带打印该文件的末 20 行')
    p_run.add_argument('--keep-queue', action='store_true', help='保留队列中已有任务（默认作废）')

    p_code = sub.add_parser('code', help='后台执行 Ruby 片段')
    p_code.add_argument('code')
    p_code.add_argument('--timeout', type=float, default=120.0)
    p_code.add_argument('--tail', default=None)
    p_code.add_argument('--keep-queue', action='store_true')

    sub.add_parser('status', help='查看监听器状态')
    sub.add_parser('flush', help='清空未执行队列')

    args = ap.parse_args()
    if not args.action:
        ap.print_help()
        return 0
    fn = {'run': cmd_run, 'code': cmd_code, 'status': cmd_status, 'flush': cmd_flush}[args.action]
    return fn(args)


if __name__ == '__main__':
    sys.exit(main())
