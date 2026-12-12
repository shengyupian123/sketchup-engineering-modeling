# [skill] 路径自适配：设置环境变量 SK_KB 指向可写工作目录；未设置用脚本所在目录
import os
SK_KB = os.environ.get('SK_KB') or os.path.dirname(os.path.abspath(__file__))

# annotate_plan.py — 可调支撑座平面布置图：自动定位 6 个支腿 -> 标尺寸与零件引注
import sys
from PIL import Image, ImageDraw, ImageFont

SRC = os.path.join(SK_KB, 'adj_plan.png')
DST = os.path.join(SK_KB, 'adj_plan_lbl.png')

INK = (28, 36, 46)
ACC = (18, 82, 138)
LINE = (70, 86, 102)
SUB = (96, 108, 120)
WHT = (255, 255, 255)


def fnt(s, bold=False):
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
            return ImageFont.truetype(p, s)
        except Exception:
            continue
    return ImageFont.load_default()


f_t = fnt(34, bold=True)
f_s = fnt(22)
f_n = fnt(21, bold=True)
f_d = fnt(19)

im = Image.open(SRC).convert('RGB')
W, H = im.size
# 背景（SK 中性灰）换成纸白：只替换"中性灰"像素，蓝灰色构件保留
_bg = im.getpixel((30, 760))
for _y in range(H):
    for _x in range(W):
        _c = im.getpixel((_x, _y))
        if (abs(_c[0] - _c[1]) <= 3 and abs(_c[1] - _c[2]) <= 3
                and abs(_c[0] - _bg[0]) <= 7):
            im.putpixel((_x, _y), (247, 249, 251))
px = im.load()

# 世界坐标（支腿中心 mm）
LEGS = [(50, 50), (1550, 50), (2950, 50), (50, 1750), (1550, 1750), (2950, 1750)]

# 在预估位置附近找深色底板质心
GUESS = [(120, 1020), (860, 1020), (1560, 1020), (120, 160), (860, 160), (1560, 160)]


def centroid_in(cx, cy, r=62):
    sx = sy = n = 0
    for y in range(max(0, cy - r), min(H, cy + r)):
        for x in range(max(0, cx - r), min(W, cx + r)):
            c = px[x, y]
            if max(c) < 186:
                sx += x
                sy += y
                n += 1
    return (sx / n, sy / n, n) if n > 40 else None


obs = []
for i, (gx, gy) in enumerate(GUESS):
    r = centroid_in(gx, gy)
    if r is None:
        print('!! 未找到支腿', i, file=sys.stderr)
        sys.exit(1)
    obs.append(r)

# 最小二乘：px = a + b*X , py = c + d*Y
xs = [p[0] for p in LEGS]
ys = [p[1] for p in LEGS]
ox = [o[0] for o in obs]
oy = [o[1] for o in obs]
n = 6.0
bx = (n * sum(xs[i] * ox[i] for i in range(6)) - sum(xs) * sum(ox)) / (n * sum(v * v for v in xs) - sum(xs) ** 2)
ax = (sum(ox) - bx * sum(xs)) / n
by = (n * sum(ys[i] * oy[i] for i in range(6)) - sum(ys) * sum(oy)) / (n * sum(v * v for v in ys) - sum(ys) ** 2)
ay = (sum(oy) - by * sum(ys)) / n
print('scale x %.4f px/mm  y %.4f px/mm  origin (%.1f,%.1f)' % (bx, by, ax, ay))


def P(X, Y):
    return (ax + bx * X, ay + by * Y)


dr = ImageDraw.Draw(im)


def arrow(p, q, col=LINE, sz=9):
    dr.line([p, q], fill=col, width=2)
    import math
    ang = math.atan2(q[1] - p[1], q[0] - p[0])
    for s in (1, -1):
        a2 = ang + s * 0.42
        dr.line([q, (q[0] - sz * math.cos(a2), q[1] - sz * math.sin(a2))], fill=col, width=2)


def dim_h(Xa, Xb, Y, off, label):
    """水平尺寸：在 Y 处、向下偏移 off 像素"""
    x1, y1 = P(Xa, Y)
    x2, y2 = P(Xb, Y)
    yy = y1 + off
    dr.line([(x1, y1 + 16), (x1, yy + 8)], fill=LINE, width=1)
    dr.line([(x2, y2 + 16), (x2, yy + 8)], fill=LINE, width=1)
    arrow((x1, yy), ((x1 + x2) / 2 - 6, yy))
    arrow((x2, yy), ((x1 + x2) / 2 + 6, yy))
    tw = dr.textlength(label, font=f_d)
    dr.rectangle([(x1 + x2) / 2 - tw / 2 - 5, yy - 13, (x1 + x2) / 2 + tw / 2 + 5, yy + 13], fill=WHT)
    dr.text(((x1 + x2) / 2 - tw / 2, yy - 11), label, font=f_d, fill=INK)


def dim_v(Ya, Yb, X, off, label):
    x1, y1 = P(X, Ya)
    x2, y2 = P(X, Yb)
    xx = x1 + off
    dr.line([(x1 + 16, y1), (xx + 8, y1)], fill=LINE, width=1)
    dr.line([(x2 + 16, y2), (xx + 8, y2)], fill=LINE, width=1)
    arrow((xx, y1), (xx, (y1 + y2) / 2 - 6))
    arrow((xx, y2), (xx, (y1 + y2) / 2 + 6))
    tw = dr.textlength(label, font=f_d)
    dr.rectangle([xx - tw / 2 - 5, (y1 + y2) / 2 - 13, xx + tw / 2 + 5, (y1 + y2) / 2 + 13], fill=WHT)
    dr.text((xx - tw / 2, (y1 + y2) / 2 - 11), label, font=f_d, fill=INK)


# ---- 尺寸标注 ----
dim_h(50, 1550, 50, 80, '1500')
dim_h(1550, 2950, 50, 80, '1400')
dim_v(50, 1750, 2950, 70, '1700')

# ---- 单套支腿零件表（右侧空白，图例式，不画引线）----
LEGEND = [
    ('柱顶板 240×240×40（4×M12 螺纹孔，与槽钢栓接）'),
    ('立柱 □140×140×8（内腔容螺杆上端）'),
    ('法兰 160×160×14（坐在调节螺母上）'),
    ('调节螺母 M42（对边 65，高 35）'),
    ('升降螺杆 Tr42×7（大径42 / 小径35，L=132）'),
    ('锚固底板 240×240×16（4×M12 膨胀螺栓 + 二次灌浆）'),
]
gx0 = 760
gy0 = 470
dr.rectangle([gx0 - 18, gy0 - 34, 1545, gy0 + 6 + 34 * len(LEGEND)], outline=LINE, width=2, fill=WHT)
dr.text((gx0, gy0 - 30), '单套可调支撑座（自下而上）', font=f_n, fill=ACC)
for i, txt in enumerate(LEGEND):
    yy = gy0 + 8 + i * 34
    dr.ellipse([gx0 - 6, yy + 3, gx0 + 2, yy + 11], fill=ACC)
    dr.text((gx0 + 14, yy), txt, font=f_d, fill=INK)

# ---- 标题 ----
dr.rectangle([0, 0, W, 92], fill=WHT)
dr.line([(0, 92), (W, 92)], fill=LINE, width=2)
dr.text((28, 16), '可调支撑座 平面布置（6 套）', font=f_t, fill=ACC)
dr.text((30, 60), '蓄电池散力架 3000×1800 · 支腿中心距 1500/1400 × 1700 · 单位 mm', font=f_s, fill=SUB)

dr.text((W - 30 - dr.textlength('比例 ±0.5%（正交投影）', font=f_s), H - 40),
        '比例 ±0.5%（正交投影）', font=f_s, fill=SUB)

im.save(DST)
print('saved', DST, im.size)
