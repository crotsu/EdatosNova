"""
EDATOS NOVA のイラストを全て描くスクリプト．

図形（多角形・円・線）を4倍の大きさで描いてから縮小することで，なめらかな線にしている．
光る線（ネオン）は別の層に描き，ぼかしたものを重ねて発光させる．

使い方:  python3 tools/make_art.py
必要なもの: numpy, Pillow
"""

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 4  # 何倍の大きさで描いてから縮小するか
OUT = Path(__file__).resolve().parent.parent / "EdatosNova" / "data"


def rgb(c):
    c = c.lstrip("#")
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16))


def blur_rgba(img, radius, gain=1.0):
    """透明部分の色がにじまないように，色に不透明度を掛けてからぼかす"""
    a = np.asarray(img).astype(np.float32) / 255.0
    pre = a.copy()
    pre[..., :3] *= a[..., 3:4]
    chans = []
    for i in range(4):
        ch = Image.fromarray((pre[..., i] * 255).astype(np.uint8))
        chans.append(np.asarray(ch.filter(ImageFilter.GaussianBlur(radius))).astype(np.float32) / 255.0)
    out = np.stack(chans, axis=-1)
    alpha = np.clip(out[..., 3:4], 1e-4, 1)
    out[..., :3] = np.clip(out[..., :3] / alpha, 0, 1)
    out[..., 3] = np.clip(out[..., 3] * gain, 0, 1)
    return Image.fromarray((out * 255).astype(np.uint8), "RGBA")


class Art:
    """原点を画像の中心にして絵を描く．hull が機体，neon が光る部分"""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.hull = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
        self.neon = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))

    def _xy(self, pts):
        return [((x + self.w / 2) * S, (y + self.h / 2) * S) for x, y in pts]

    def poly(self, pts, top, bottom=None, neon=False, mirror=False):
        """多角形を塗る．top から bottom へ上下のグラデーションをかける"""
        layer = self.neon if neon else self.hull
        bottom = bottom or top
        c0 = np.array(rgb(top), np.float32)
        c1 = np.array(rgb(bottom), np.float32)
        for m in ([1, -1] if mirror else [1]):
            p = self._xy([(x * m, y) for x, y in pts])
            mask = Image.new("L", layer.size, 0)
            ImageDraw.Draw(mask).polygon(p, fill=255)
            ys = [q[1] for q in p]
            y0, y1 = min(ys), max(ys)
            t = np.clip((np.arange(layer.size[1]) - y0) / max(1, y1 - y0), 0, 1)[:, None, None]
            col = c0 * (1 - t) + c1 * t
            grad = np.broadcast_to(col, (layer.size[1], layer.size[0], 3)).astype(np.uint8)
            layer.paste(Image.fromarray(grad, "RGB"), (0, 0), mask)

    def sym(self, half, top, bottom=None, neon=False):
        """左右対称の多角形．中心線から右側だけを指定する"""
        self.poly(half + [(-x, y) for x, y in reversed(half)], top, bottom, neon)

    def line(self, pts, color, width=1.0, neon=True, mirror=False, closed=False):
        layer = self.neon if neon else self.hull
        d = ImageDraw.Draw(layer)
        for m in ([1, -1] if mirror else [1]):
            p = self._xy([(x * m, y) for x, y in pts])
            if closed:
                p = p + [p[0]]
            d.line(p, fill=rgb(color) + (255,), width=max(1, int(width * S)), joint="curve")
            r = width * S / 2
            for q in p:  # 線の端を丸くする
                d.ellipse([q[0] - r, q[1] - r, q[0] + r, q[1] + r], fill=rgb(color) + (255,))

    def circle(self, x, y, r, color, neon=False, mirror=False, width=0, ry=None):
        layer = self.neon if neon else self.hull
        d = ImageDraw.Draw(layer)
        ry = ry or r
        for m in ([1, -1] if mirror else [1]):
            cx, cy = self._xy([(x * m, y)])[0]
            box = [cx - r * S, cy - ry * S, cx + r * S, cy + ry * S]
            if width:
                d.ellipse(box, outline=rgb(color) + (255,), width=int(width * S))
            else:
                d.ellipse(box, fill=rgb(color) + (255,))

    def orb(self, x, y, r, color, mirror=False):
        """光る球：色の円の中に白い芯"""
        self.circle(x, y, r, color, neon=True, mirror=mirror)
        self.circle(x, y, r * 0.5, "#ffffff", neon=True, mirror=mirror)

    def finish(self, name, rim=None, glow=3.0, gain=1.8):
        size = (self.w, self.h)
        hull = self.hull.resize(size, Image.LANCZOS)
        neon = self.neon.resize(size, Image.LANCZOS)
        out = Image.new("RGBA", size, (0, 0, 0, 0))
        if rim:  # 機体のまわりをうっすら光らせる
            sil = Image.new("RGBA", size, rgb(rim) + (0,))
            sil.putalpha(hull.getchannel("A"))
            out = Image.alpha_composite(out, blur_rgba(sil, 4, 0.75))
        out = Image.alpha_composite(out, hull)
        out = Image.alpha_composite(out, blur_rgba(neon, glow, gain))
        out = Image.alpha_composite(out, blur_rgba(neon, glow / 3, 1.2))
        out = Image.alpha_composite(out, neon)
        out.save(OUT / name)
        print(name, size)
        return out


CYAN, MAGENTA, LIME, AMBER, VIOLET, WHITE = "#35f0ff", "#ff3fa4", "#8dff4a", "#ffb02e", "#a36bff", "#ffffff"


# ---------------------------------------------------------------- 自機
def ship():
    a = Art(72, 76)
    # 主翼
    a.poly([(5, -4), (28, 16), (30, 26), (17, 20), (5, 20)], "#c9d6ea", "#5d6e8c", mirror=True)
    a.poly([(8, 2), (24, 16), (17, 17), (8, 14)], "#3b4a68", "#27324a", mirror=True)
    # 翼端の垂直尾翼
    a.poly([(24, 12), (28, -6), (31, 24)], "#eef4ff", "#7f90ad", mirror=True)
    # エンジン
    a.poly([(7, 14), (15, 14), (14, 28), (8, 28)], "#55627c", "#20283a", mirror=True)
    # 胴体
    a.sym([(0, -32), (4, -22), (7, -2), (6, 20), (0, 26)], "#ffffff", "#8494b0")
    a.sym([(0, -30), (1.6, -22), (2.4, 0), (0, 22)], "#ffffff", "#c5d0e2")
    # 操縦席
    a.sym([(0, -19), (3, -12), (2.6, -3), (0, 0)], "#0d2b4a", "#0a1830")
    a.sym([(0, -17), (2, -12), (1.6, -6), (0, -4)], "#35f0ff", "#1670c0", neon=True)
    # 光る線
    a.line([(6, -3), (28, 16)], CYAN, 1.1, mirror=True)
    a.line([(28, -5), (30.5, 23)], CYAN, 0.9, mirror=True)
    a.line([(9, 21), (16, 20)], MAGENTA, 1.0, mirror=True)
    a.orb(11, 28.5, 2.6, CYAN, mirror=True)
    a.finish("ship.png", rim="#2aa8ff")


# ---------------------------------------------------------------- 敵（下向き）
def enemy_drone():  # 直進型：矢じりの形
    a = Art(60, 64)
    a.poly([(6, -12), (25, -22), (22, -2), (9, 8)], "#4a2140", "#22112a", mirror=True)
    a.poly([(20, -18), (27, -26), (26, 0), (21, -4)], "#6c2d55", "#30143a", mirror=True)
    a.sym([(0, 27), (6, 12), (9, -8), (5, -22), (0, -17)], "#5b2a52", "#1c0f26")
    a.sym([(0, 20), (3, 10), (4, -6), (0, -12)], "#2a1430", "#120a1a")
    a.line([(7, -11), (24, -20)], MAGENTA, 1.1, mirror=True)
    a.line([(26.5, -24), (25.5, -2)], MAGENTA, 0.9, mirror=True)
    a.line([(0, 26), (6, 12), (9, -8)], MAGENTA, 0.8, mirror=True)
    a.orb(0, 6, 3.4, "#ff5a7a")
    a.orb(4.5, -21, 1.6, AMBER, mirror=True)
    a.finish("enemy_drone.png", rim="#ff2a80")


def enemy_weaver():  # 蛇行型：エイのような形
    a = Art(72, 56)
    a.sym([(0, 20), (9, 10), (29, -2), (32, -16), (19, -9), (8, -16), (0, -12)], "#1f4a3c", "#0c1f22")
    a.sym([(0, 14), (7, 6), (18, -1), (14, -6), (6, -10), (0, -7)], "#12302c", "#081416")
    a.poly([(24, -4), (32, -18), (33, -4), (28, 2)], "#2f6b4e", "#12302a", mirror=True)
    a.line([(0, 19.5), (9, 10), (29, -2), (32, -16)], LIME, 1.0, mirror=True)
    a.line([(8, -15), (19, -8.5), (31, -15)], "#3dffb0", 0.8, mirror=True)
    a.line([(-6, 1), (6, 1)], LIME, 1.6)
    a.orb(0, 1, 2.6, "#d8ff7a")
    a.orb(12, -14, 1.6, "#3dffb0", mirror=True)
    a.finish("enemy_weaver.png", rim="#35ff7a")


def enemy_gunner():  # 砲台型：六角形の重装甲
    a = Art(76, 80)
    a.poly([(14, 6), (22, 6), (21, 32), (15, 32)], "#5a4a3a", "#1e1812", mirror=True)
    a.poly([(20, -14), (33, -8), (33, 8), (20, 12)], "#4c3a2c", "#1f1710", mirror=True)
    a.sym([(0, 28), (13, 21), (24, 6), (24, -12), (13, -26), (0, -29)], "#5c4632", "#1a130e")
    a.sym([(0, 20), (9, 15), (17, 4), (17, -9), (9, -19), (0, -21)], "#2c2118", "#120d09")
    a.line([(0, 28), (13, 21), (24, 6), (24, -12), (13, -26), (0, -29)], AMBER, 1.0, mirror=True)
    a.line([(16, 30), (20, 30)], "#ff5a2e", 1.6, mirror=True)
    a.line([(33, -7), (33, 7)], AMBER, 1.0, mirror=True)
    a.circle(0, 0, 10.5, AMBER, neon=True, width=1.2)
    a.orb(0, 0, 6, "#ff7a2e")
    for k in range(6):
        t = math.radians(60 * k + 30)
        a.circle(14.5 * math.cos(t), 14.5 * math.sin(t), 1.1, "#ffd27a", neon=True)
    a.finish("enemy_gunner.png", rim="#ff8a1e")


# ---------------------------------------------------------------- ボス
def boss1():  # 大きな翼を持つ戦艦
    a = Art(300, 180)
    # 後ろの翼
    a.poly([(24, -46), (136, -70), (142, -40), (100, -6), (62, 22), (28, 18)], "#3a2f66", "#151030", mirror=True)
    a.poly([(40, -34), (124, -56), (128, -40), (94, -14), (60, 8), (40, 6)], "#211a44", "#0d0a20", mirror=True)
    # 翼端の砲
    a.poly([(108, -58), (126, -62), (124, 14), (112, 14)], "#57468f", "#1a1438", mirror=True)
    a.poly([(60, -30), (74, -32), (72, 42), (63, 42)], "#57468f", "#1a1438", mirror=True)
    # 中央の胴体
    a.sym([(0, 76), (16, 60), (30, 14), (27, -44), (12, -72), (0, -78)], "#6453a8", "#1c1540")
    a.sym([(0, 62), (10, 50), (20, 12), (18, -38), (8, -60), (0, -64)], "#2a2155", "#0f0b26")
    a.poly([(8, -74), (20, -84), (22, -56), (12, -52)], "#4a3c88", "#1a1438", mirror=True)
    # 光る線
    a.line([(26, -45), (136, -69), (141, -41), (100, -6), (62, 22)], VIOLET, 1.4, mirror=True)
    a.line([(42, -32), (122, -53)], MAGENTA, 1.0, mirror=True)
    a.line([(46, -20), (104, -36)], "#6a4bd0", 0.9, mirror=True)
    a.line([(0, 75), (16, 60), (30, 14), (27, -44)], CYAN, 1.2, mirror=True)
    a.line([(113, 14), (123, 14)], MAGENTA, 2.2, mirror=True)
    a.line([(64, 42), (71, 42)], MAGENTA, 2.2, mirror=True)
    a.orb(118, -44, 4, MAGENTA, mirror=True)
    a.orb(67, -18, 3.4, MAGENTA, mirror=True)
    a.orb(15, -80, 3, CYAN, mirror=True)
    # コア
    a.circle(0, 6, 19, CYAN, neon=True, width=1.6)
    a.circle(0, 6, 15, "#0a1028")
    a.orb(0, 6, 11, "#ff4f9e")
    a.sym([(0, 40), (5, 34), (5, 28), (0, 30)], CYAN, neon=True)
    a.finish("boss1.png", rim="#7a4bff", glow=4)


def boss2():  # 三つの頭を持つ機械
    a = Art(300, 220)
    # 左右をつなぐ腕
    a.poly([(20, -30), (70, -44), (74, -22), (24, -4)], "#1f4d57", "#0b1d24", mirror=True)
    a.poly([(20, 10), (66, 20), (62, 36), (18, 30)], "#1f4d57", "#0b1d24", mirror=True)
    # 左右のポッド
    for sx in (1, -1):
        pts = [(sx * (92 + 44 * math.cos(math.radians(45 * k + 22.5))), 4 + 44 * math.sin(math.radians(45 * k + 22.5))) for k in range(8)]
        a.poly(pts, "#2f7480", "#0c2530")
        pts = [(sx * (92 + 33 * math.cos(math.radians(45 * k + 22.5))), 4 + 33 * math.sin(math.radians(45 * k + 22.5))) for k in range(8)]
        a.poly(pts, "#153842", "#07161c")
        a.line([(sx * (92 + 44 * math.cos(math.radians(45 * k + 22.5))), 4 + 44 * math.sin(math.radians(45 * k + 22.5))) for k in range(8)], "#2effd0", 1.3, closed=True)
    # ポッドの爪
    a.poly([(66, 36), (80, 46), (74, 84), (64, 60)], "#3a8a94", "#0f2a33", mirror=True)
    a.poly([(118, 36), (104, 46), (110, 84), (120, 60)], "#3a8a94", "#0f2a33", mirror=True)
    a.poly([(112, -40), (136, -64), (140, -20), (130, -10)], "#3a8a94", "#0f2a33", mirror=True)
    # 中央の胴体
    a.sym([(0, 92), (14, 70), (26, 20), (30, -40), (16, -80), (0, -90)], "#3f93a0", "#0d2a34")
    a.sym([(0, 74), (9, 58), (17, 16), (20, -36), (10, -68), (0, -74)], "#17414c", "#081a20")
    a.line([(0, 91), (14, 70), (26, 20), (30, -40), (16, -80), (0, -90)], "#2effd0", 1.3, mirror=True)
    a.line([(74, 83), (66, 60)], LIME, 1.2, mirror=True)
    a.line([(110, 83), (119, 60)], LIME, 1.2, mirror=True)
    a.line([(136, -62), (139, -22)], LIME, 1.2, mirror=True)
    a.line([(24, -17), (70, -33)], "#1ea0c8", 1.0, mirror=True)
    a.line([(20, 20), (62, 28)], "#1ea0c8", 1.0, mirror=True)
    # コア（3つ）
    a.circle(92, 4, 22, LIME, neon=True, width=1.4, mirror=True)
    a.orb(92, 4, 13, "#ffcf3a", mirror=True)
    a.circle(0, -10, 21, "#2effd0", neon=True, width=1.6)
    a.circle(0, -10, 17, "#061218")
    a.orb(0, -10, 12, "#ff4f6e")
    for k in range(4):
        a.line([(-9, 30 + k * 9), (9, 30 + k * 9)], "#2effd0", 1.0)
    a.finish("boss2.png", rim="#1ee0c0", glow=4)


def boss3():  # 最終ボス：トゲのある輪に囲まれたコア
    a = Art(300, 300)

    def ring(r0, r1, n, gap, top, bottom, off=0.0):
        for k in range(n):
            t0 = 2 * math.pi * k / n + off + gap / 2
            t1 = 2 * math.pi * (k + 1) / n + off - gap / 2
            arc0 = [(r1 * math.cos(t0 + (t1 - t0) * i / 8), r1 * math.sin(t0 + (t1 - t0) * i / 8)) for i in range(9)]
            arc1 = [(r0 * math.cos(t1 - (t1 - t0) * i / 8), r0 * math.sin(t1 - (t1 - t0) * i / 8)) for i in range(9)]
            a.poly(arc0 + arc1, top, bottom)

    def arc_line(r, n, gap, color, w, off=0.0):
        for k in range(n):
            t0 = 2 * math.pi * k / n + off + gap / 2
            t1 = 2 * math.pi * (k + 1) / n + off - gap / 2
            a.line([(r * math.cos(t0 + (t1 - t0) * i / 12), r * math.sin(t0 + (t1 - t0) * i / 12)) for i in range(13)], color, w)

    # トゲ（8本）
    for k in range(8):
        t = 2 * math.pi * k / 8 + math.pi / 8
        L = 136 if k % 2 == 0 else 118
        c, s = math.cos(t), math.sin(t)
        tip = (L * c, L * s)
        b0 = (86 * c - 13 * s, 86 * s + 13 * c)
        b1 = (86 * c + 13 * s, 86 * s - 13 * c)
        a.poly([b0, tip, b1], "#7a2a3a", "#2a0d18")
        a.line([b0, tip, b1], "#ff3f6a", 1.2)
        a.orb(100 * c, 100 * s, 3.2, AMBER)
    off = math.pi / 8
    ring(78, 100, 8, 0.10, "#5a2440", "#1a0a16", off)
    ring(84, 94, 8, 0.16, "#2a0f20", "#12060e", off)
    arc_line(100, 8, 0.10, "#ff3f6a", 1.5, off)
    arc_line(78, 8, 0.10, "#ff8a3a", 1.0, off)
    # 内側の輪と支柱
    for k in range(4):
        t = 2 * math.pi * k / 4
        c, s = math.cos(t), math.sin(t)
        a.poly([(40 * c - 7 * s, 40 * s + 7 * c), (80 * c - 5 * s, 80 * s + 5 * c), (80 * c + 5 * s, 80 * s - 5 * c), (40 * c + 7 * s, 40 * s - 7 * c)], "#4a1c34", "#1a0a16")
        a.line([(44 * c, 44 * s), (78 * c, 78 * s)], VIOLET, 1.2)
    ring(44, 60, 6, 0.14, "#6a2a4c", "#200c1c")
    arc_line(60, 6, 0.14, VIOLET, 1.3)
    arc_line(44, 6, 0.14, "#ff3f6a", 1.0)
    # コア
    a.circle(0, 0, 38, "#0c0410")
    a.circle(0, 0, 34, AMBER, neon=True, width=1.6)
    a.circle(0, 0, 26, "#ff3f6a", neon=True, width=1.2)
    a.orb(0, 0, 19, "#ff5a2e")
    for k in range(12):
        t = 2 * math.pi * k / 12
        a.circle(30 * math.cos(t), 30 * math.sin(t), 1.3, "#ffe08a", neon=True)
    a.finish("boss3.png", rim="#ff2a5a", glow=4.5)


# ---------------------------------------------------------------- 弾・アイテム
def orb_sprite(name, size, color, core=0.42):
    """光る弾：外側の光，色の輪，白い芯"""
    n = size * S
    yy, xx = np.mgrid[0:n, 0:n]
    d = np.hypot(xx - n / 2 + 0.5, yy - n / 2 + 0.5) / (n / 2)
    c = np.array(rgb(color), np.float32) / 255
    glow = np.clip(1 - d, 0, 1) ** 2 * 0.7
    body = np.clip((0.62 - d) / 0.06, 0, 1)
    white = np.clip((core - d) / 0.12, 0, 1)
    alpha = np.clip(glow + body, 0, 1)
    col = c[None, None, :] * (1 - white[..., None]) + white[..., None]
    img = np.dstack([col, alpha])
    Image.fromarray((img * 255).astype(np.uint8), "RGBA").resize((size, size), Image.LANCZOS).save(OUT / name)
    print(name, (size, size))


def shot():  # 自機のレーザー
    a = Art(18, 40)
    a.line([(0, -13), (0, 13)], CYAN, 3.4)
    a.line([(0, -13), (0, 11)], WHITE, 1.4)
    a.finish("shot.png", glow=2.4, gain=1.6)


def item(name, color, dark, symbol):
    a = Art(36, 36)
    hexa = [(12 * math.cos(math.radians(60 * k + 30)), 12 * math.sin(math.radians(60 * k + 30))) for k in range(6)]
    a.poly(hexa, dark, "#06080e")
    a.line(hexa, color, 1.6, closed=True)
    if symbol == "power":  # 上向きの二重矢印
        a.line([(-5, 0), (0, -5), (5, 0)], WHITE, 1.8)
        a.line([(-5, 6), (0, 1), (5, 6)], WHITE, 1.8)
    else:  # 十字（回復）
        a.line([(-5.5, 0), (5.5, 0)], WHITE, 2.4)
        a.line([(0, -5.5), (0, 5.5)], WHITE, 2.4)
    a.finish(name, rim=color, glow=2.5)


# ---------------------------------------------------------------- 背景
def background(w=480, h=1440, seed=7):
    """上下がつながる星雲．波をたくさん足し合わせて雲の模様を作る"""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    def cloud(octaves=28, rough=1.5):
        f = np.zeros((h, w), np.float32)
        for _ in range(octaves):
            kx = rng.integers(-5, 6) * 0.5
            ky = rng.integers(-9, 10)  # 整数にすると上下がぴったりつながる
            k = math.hypot(kx * 3, ky)
            if k == 0:
                continue
            f += np.cos(2 * np.pi * (kx * xx / w + ky * yy / h) + rng.uniform(0, 6.28)) / k ** rough
        f = (f - f.min()) / (f.max() - f.min())
        return f

    n1, n2, n3 = cloud(), cloud(), cloud(40, 1.2)
    img = np.zeros((h, w, 3), np.float32)
    img += np.array([6, 8, 20], np.float32)
    img += (np.clip(n1 - 0.45, 0, 1) ** 1.5)[..., None] * np.array([70, 30, 150], np.float32) * 1.6
    img += (np.clip(n2 - 0.5, 0, 1) ** 1.5)[..., None] * np.array([10, 110, 150], np.float32) * 1.5
    img += (np.clip(n1 * n2 - 0.3, 0, 1) ** 2)[..., None] * np.array([220, 60, 140], np.float32) * 1.4
    img *= (0.55 + 0.6 * n3)[..., None]
    # 遠くの小さな星
    for _ in range(700):
        x, y = rng.integers(0, w), rng.integers(0, h)
        b = rng.uniform(40, 150)
        img[y, x] += np.array([b, b, b * 1.1])
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").save(OUT / "background.png")
    print("background.png", (w, h))


def contact_sheet():
    """確認用：全部の絵を1枚に並べる（ゲームでは使わない）"""
    names = ["ship", "enemy_drone", "enemy_weaver", "enemy_gunner", "shot", "bullet_pink", "bullet_cyan", "bullet_big",
             "item_power", "item_heal", "boss1", "boss2", "boss3"]
    sheet = Image.new("RGBA", (960, 660), (8, 10, 24, 255))
    x, y, rowh = 10, 10, 0
    for n in names:
        im = Image.open(OUT / f"{n}.png").convert("RGBA")
        if x + im.width > 950:
            x, y, rowh = 10, y + rowh + 10, 0
        sheet.alpha_composite(im, (x, y))
        x += im.width + 10
        rowh = max(rowh, im.height)
    return sheet


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    ship()
    enemy_drone()
    enemy_weaver()
    enemy_gunner()
    boss1()
    boss2()
    boss3()
    shot()
    orb_sprite("bullet_pink.png", 18, "#ff3fa4")
    orb_sprite("bullet_cyan.png", 14, "#35f0ff")
    orb_sprite("bullet_big.png", 30, "#ffa02e", core=0.36)
    item("item_power.png", "#ffd23a", "#4a3a08", "power")
    item("item_heal.png", "#4dff8a", "#0a4020", "heal")
    background()
    import sys
    if len(sys.argv) > 1:
        contact_sheet().save(sys.argv[1])
