# [skill] 路径自适配：设置环境变量 SK_KB 指向可写工作目录；未设置用脚本所在目录
import os
SK_KB = os.environ.get('SK_KB') or os.path.dirname(os.path.abspath(__file__))

# annotate_300.py — 300×150 线槽两件图：按 SK 投影锚点自动标名称 + 底部规则说明
import re
from PIL import Image, ImageDraw, ImageFont

LOG = os.path.join(SK_KB, 'tray_log.txt')
SRC = os.path.join(SK_KB, 't300_family.png')
DST = os.path.join(SK_KB, 't300_family_labeled.png')
LEGEND_H = 242

BG = (238, 240, 243)
ACCENT = (20, 84, 142)
INK = (30, 38, 46)
LINE = (72, 88, 104)
SUB = (98, 110, 122)


def fnt(size, bold=False):
    """按优先级探测本机中文字体，找不到就回退到 PIL 默认字体。"""
    cands = [
        'C:/Windows/Fonts/msyhbd.ttc' if bold else 'C:/Windows/Fonts/msyh.ttc',
        '/usr/share/fonts/truetype/wqy/wqy-microhei.ttc',
        '/System/Library/Fonts/PingFang.ttc',
        'NotoSansCJK-Bold.ttc' if bold else 'NotoSansCJK-Regular.ttc',
        'SimHei.ttf', 'simhei.ttf', 'msyh.ttc',
    ]
    for p in cands:
        try:
            return ImageFont.truetype(p, size)
        except Exception:
            continue
    return ImageFont.load_default()


f_title = fnt(34, bold=True)
f_name = fnt(26, bold=True)
f_leg = fnt(22)

# 短名 -> 图面标签文字
SHORT = {
    '水平弯通': '① 水平弯通 300×150',
    '水平四通': '② 水平四通 300×150',
}
CANDS = [(0, -165), (-250, -135), (250, -135), (0, -250),
         (-280, 40), (280, 40), (0, 165), (-250, 165), (250, 165)]


def anchors():
    seen = {}
    pat = re.compile(r'LBL\|(.+?)\|(-?\d+(?:\.\d+)?)\|(-?\d+(?:\.\d+)?)')
    with open(LOG, 'r', encoding='utf-8', errors='replace') as f:
        for ln in f:
            m = pat.search(ln)
            if m:
                seen[m.group(1)] = (float(m.group(2)), float(m.group(3)))
    out = []
    for key, label in SHORT.items():
        for nm, (x, y) in seen.items():
            if key in nm:
                out.append((key, label, x, y))
                break
    return out


def main():
    items = anchors()
    if not items:
        raise RuntimeError('no LBL anchors in ' + LOG)
    im = Image.open(SRC).convert('RGB')
    W, H = im.size
    canvas = Image.new('RGB', (W, H + LEGEND_H), BG)
    canvas.paste(im, (0, 0))
    d = ImageDraw.Draw(canvas)

    # 标题（放在图例带顶部，不占模型区）
    d.text((52, H + 16), '300×150 镀锌金属线槽 · 水平转向件（板厚统一 2mm）',
           font=f_title, fill=INK)

    boxes = []
    for i, (key, label, ax, ay) in enumerate(items):
        tb = d.textbbox((0, 0), label, font=f_name)
        bw = tb[2] - tb[0] + 62
        bh = 54
        chosen = None
        for dx, dy in CANDS:
            x0 = ax + dx - bw / 2.0
            y0 = ay + dy - bh / 2.0
            if x0 < 12 or y0 < 12 or x0 + bw > W - 12 or y0 + bh > H - 12:
                continue
            rect = (x0, y0, x0 + bw, y0 + bh)
            if any(not (rect[2] < b[0] or rect[0] > b[2] or
                        rect[3] < b[1] or rect[1] > b[3]) for b in boxes):
                continue
            # 不要把另一个构件的锚点盖进框里
            covers_other = False
            for _k, _l, ox, oy in items:
                if _k != key and rect[0] < ox < rect[2] and rect[1] < oy < rect[3]:
                    covers_other = True
                    break
            if covers_other:
                continue
            chosen = rect
            break
        if chosen is None:
            chosen = (max(12, min(W - bw - 12, ax - bw / 2.0)),
                      max(12, min(H - bh - 12, ay - 165 - bh / 2.0)),
                      0, 0)
            chosen = (chosen[0], chosen[1], chosen[0] + bw, chosen[1] + bh)
        boxes.append(chosen)
        # 引线：锚点 -> 标签框最近边中点
        cx = min(max(ax, chosen[0]), chosen[2])
        cy = min(max(ay, chosen[1]), chosen[3])
        d.line([(ax, ay), (cx, cy)], fill=LINE, width=2)
        d.ellipse([ax - 8, ay - 8, ax + 8, ay + 8], fill=ACCENT, outline=(255, 255, 255), width=2)
        d.rounded_rectangle(chosen, radius=10, fill=(255, 255, 255), outline=ACCENT, width=2)
        d.text((chosen[0] + 20, chosen[1] + 10), label, font=f_name, fill=INK)

    y = H + 66
    lines = [
        '① 水平弯通：外廓 740×740，转向后直线段 290（与四通一致）；内角 45° 斜切，严禁 90° 硬角；两端两侧板各 3-M10 腰圆孔 10×22、距端面 60/120/180',
        '② 水平四通：外廓 1180×1180（四臂各 590），转向后直线段 290；四个内角均 45° 八字过渡；四个开口各按同一规格开孔，共 24 孔',
        '统一规则：转向后直线段一律 290（> 最远孔位 180+11）；弯通臂长 = 槽宽+斜切+290，四通臂长 = 半槽宽+斜切+290',
        '长期默认：以后画水平弯通 / 三通 / 四通，未特殊说明一律「内角斜切 150 + 每口两侧各 3 孔」',
        '地铁工程中金属线槽水平转向理论上不允许内角为 90° 直角弯（线缆转向会折损）',
    ]
    for s in lines:
        d.text((54, y), s, font=f_leg, fill=SUB)
        y += 32
    canvas.save(DST)
    print('saved', DST, canvas.size, 'labels', len(items))


if __name__ == '__main__':
    main()
