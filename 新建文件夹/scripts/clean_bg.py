# [skill] 路径自适配：设置环境变量 SK_KB 指向可写工作目录；未设置用脚本所在目录
import os
SK_KB = os.environ.get('SK_KB') or os.path.dirname(os.path.abspath(__file__))

import sys
from PIL import Image

def clean(path, thr=225, tol=4):
    im = Image.open(path).convert('RGB')
    W, H = im.size
    px = im.load()
    n = 0
    for y in range(H):
        for x in range(W):
            r, g, b = px[x, y]
            if r >= thr and abs(r - g) <= tol and abs(g - b) <= tol:
                px[x, y] = (255, 255, 255)
                n += 1
    im.save(path)
    print(path, 'cleaned px', n)

for p in sys.argv[1:]:
    clean(p)
