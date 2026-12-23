import math, sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter

U = 2            # supersample factor over the 1024 design grid
N = 1024 * U

def px(v): return int(round(v * U))

def vgrad(w, h, top, bot):
    t = np.linspace(0, 1, h)[:, None, None]
    a = np.array(top, float)[None, None, :]; b = np.array(bot, float)[None, None, :]
    arr = (a + (b - a) * t) * np.ones((1, w, 1))
    return Image.fromarray(arr.astype(np.uint8), "RGBA")

def radial(w, h, c, r, col, alpha, power=1.7):
    y, x = np.mgrid[0:h, 0:w]
    d = np.sqrt((x - c[0]) ** 2 + (y - c[1]) ** 2) / r
    a = np.clip(1 - d, 0, 1) ** power * alpha
    arr = np.zeros((h, w, 4), np.uint8)
    arr[..., 0], arr[..., 1], arr[..., 2] = col
    arr[..., 3] = (a * 255).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")

def blank(): return Image.new("RGBA", (N, N), (0, 0, 0, 0))

def drop_shadow(layer, off=(0, 18), blur=22, alpha=0.45, col=(6, 12, 30)):
    a = layer.split()[3]
    m = Image.new("L", layer.size, 0)
    m.paste(a, (px(off[0]), px(off[1])))
    m = m.filter(ImageFilter.GaussianBlur(px(blur)))
    sh = Image.new("RGBA", layer.size, col + (0,))
    sh.putalpha(m.point(lambda v: int(v * alpha)))
    return sh

def over(base, *layers):
    for l in layers:
        base = Image.alpha_composite(base, l)
    return base

def rrect(d, box, r, fill, outline=None, width=0):
    d.rounded_rectangle([px(box[0]), px(box[1]), px(box[2]), px(box[3])], px(r), fill=fill, outline=outline, width=px(width) if width else 0)

def catmull(pts, n=40):
    out = []
    P = [pts[0]] + pts + [pts[-1]]
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for j in range(n):
            t = j / n
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * p1[k]) + (-p0[k] + p2[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2 + (-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * t3) for k in (0, 1)))
    out.append(pts[-1])
    return out

def thick(d, pts, w, fill):
    for p in pts:
        d.ellipse([px(p[0] - w / 2), px(p[1] - w / 2), px(p[0] + w / 2), px(p[1] + w / 2)], fill=fill)

def car(layer, c, ang, s, body, roof):
    """top-down car centred at c (design units), heading `ang` radians."""
    w, h = 118 * s, 62 * s
    tmp = Image.new("RGBA", (px(w * 1.6), px(h * 1.9)), (0, 0, 0, 0))
    d = ImageDraw.Draw(tmp)
    cx, cy = tmp.size[0] / 2 / U, tmp.size[1] / 2 / U
    rrect(d, (cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2), 20 * s, body)
    # side shading
    rrect(d, (cx - w / 2 + 3 * s, cy + h / 2 - 16 * s, cx + w / 2 - 3 * s, cy + h / 2 - 2 * s), 8 * s, tuple(max(0, int(c_ * 0.78)) for c_ in body[:3]) + (255,))
    # glass + roof
    rrect(d, (cx - w * 0.20, cy - h * 0.40, cx + w * 0.30, cy + h * 0.40), 10 * s, (34, 52, 84, 255))
    rrect(d, (cx - w * 0.14, cy - h * 0.34, cx + w * 0.16, cy + h * 0.34), 8 * s, roof)
    # headlights (front = +x)
    for sy in (-1, 1):
        d.ellipse([px(cx + w / 2 - 14 * s), px(cy + sy * h * 0.27 - 6 * s), px(cx + w / 2 - 2 * s), px(cy + sy * h * 0.27 + 6 * s)], fill=(255, 250, 200, 255))
        d.ellipse([px(cx - w / 2 + 2 * s), px(cy + sy * h * 0.27 - 5 * s), px(cx - w / 2 + 10 * s), px(cy + sy * h * 0.27 + 5 * s)], fill=(230, 50, 50, 255))
    glow = radial(tmp.size[0], tmp.size[1], (px(cx + w / 2 + 14 * s), px(cy)), px(70 * s), (255, 245, 190), 0.55)
    tmp = Image.alpha_composite(glow, tmp)
    tmp = tmp.rotate(-math.degrees(ang), resample=Image.BICUBIC, expand=True)
    layer.alpha_composite(tmp, (px(c[0]) - tmp.size[0] // 2, px(c[1]) - tmp.size[1] // 2))

def house(layer, x, y, s, wall, roof):
    d = ImageDraw.Draw(layer)
    rrect(d, (x, y + 26 * s, x + 84 * s, y + 80 * s), 6 * s, wall)
    d.polygon([(px(x - 8 * s), px(y + 32 * s)), (px(x + 42 * s), px(y - 8 * s)), (px(x + 92 * s), px(y + 32 * s))], fill=roof)
    rrect(d, (x + 32 * s, y + 46 * s, x + 52 * s, y + 80 * s), 4 * s, (120, 74, 44, 255))
    rrect(d, (x + 10 * s, y + 44 * s, x + 26 * s, y + 58 * s), 3 * s, (255, 226, 140, 255))
    rrect(d, (x + 58 * s, y + 44 * s, x + 74 * s, y + 58 * s), 3 * s, (255, 226, 140, 255))

def tree(layer, x, y, r, col):
    d = ImageDraw.Draw(layer)
    d.ellipse([px(x - r * 0.9), px(y + r * 0.7), px(x + r * 0.9), px(y + r * 1.15)], fill=(20, 60, 30, 90))
    for dx, dy, rr_, k in ((0, 0, r, 1.0), (-0.35, -0.25, r * 0.7, 1.15), (0.3, -0.3, r * 0.6, 1.25)):
        c = tuple(min(255, int(v * k)) for v in col) + (255,)
        d.ellipse([px(x + dx * r - rr_), px(y + dy * r - rr_), px(x + dx * r + rr_), px(y + dy * r + rr_)], fill=c)

def wrench(d, cx, cy, s, col):
    # simple wrench: handle + open jaw, rotated 45 degrees drawn on temp
    tmp = Image.new("RGBA", (px(120 * s), px(120 * s)), (0, 0, 0, 0))
    t = ImageDraw.Draw(tmp)
    m = 60 * s
    rrect(t, (m - 9 * s, m - 6 * s, m + 9 * s, m + 52 * s), 8 * s, col)
    t.ellipse([px(m - 22 * s), px(m - 40 * s), px(m + 22 * s), px(m + 4 * s)], fill=col)
    t.rectangle([px(m - 8 * s), px(m - 46 * s), px(m + 8 * s), px(m - 18 * s)], fill=(0, 0, 0, 0))
    tmp = tmp.rotate(40, resample=Image.BICUBIC)
    return tmp

def build(mode="full"):
    """mode: full (rounded icon), bg (adaptive background), fg (adaptive foreground), square (no rounding)."""
    base = blank()
    if mode in ("full", "bg", "square"):
        bg = vgrad(N, N, (46, 134, 214, 255), (20, 52, 124, 255))
        bg = over(bg, radial(N, N, (int(N * 0.66), int(N * 0.22)), int(N * 0.85), (140, 215, 255), 0.65),
                  radial(N, N, (int(N * 0.12), int(N * 1.0)), int(N * 0.75), (70, 230, 170), 0.35))
        # faint city grid in the background
        g = blank(); gd = ImageDraw.Draw(g)
        for i in range(0, 1100, 64):
            gd.line([px(i), 0, px(i), N], fill=(255, 255, 255, 14), width=px(2))
            gd.line([0, px(i), N, px(i)], fill=(255, 255, 255, 14), width=px(2))
        base = over(bg, g)
        if mode == "bg":
            return base
    if mode == "bg":
        return base
    fg = blank()
    # ----- the map tile (floating slab with thickness)
    tile = blank(); td = ImageDraw.Draw(tile)
    T = (150, 215, 874, 800)         # top face
    lip = 34
    rrect(td, (T[0], T[1] + lip, T[2], T[3] + lip), 96, (46, 110, 44, 255))       # side
    rrect(td, (T[0], T[1], T[2], T[3]), 96, (0, 0, 0, 255))
    top = vgrad(N, N, (132, 204, 84, 255), (80, 164, 62, 255))
    mask = Image.new("L", (N, N), 0)
    ImageDraw.Draw(mask).rounded_rectangle([px(T[0]), px(T[1]), px(T[2]), px(T[3])], px(96), fill=255)
    grass = Image.new("RGBA", (N, N), (0, 0, 0, 0)); grass.paste(top, (0, 0), mask)
    # subtle grass mottling
    rng = np.random.default_rng(7)
    mot = blank(); md = ImageDraw.Draw(mot)
    for _ in range(46):
        x = rng.uniform(T[0] + 30, T[2] - 30); y = rng.uniform(T[1] + 30, T[3] - 30); r = rng.uniform(26, 70)
        md.ellipse([px(x - r), px(y - r * 0.7), px(x + r), px(y + r * 0.7)], fill=(255, 255, 255, 10) if rng.random() < 0.5 else (20, 70, 30, 12))
    mot = mot.filter(ImageFilter.GaussianBlur(px(14)))
    ml = Image.new("RGBA", (N, N), (0, 0, 0, 0)); ml.paste(mot, (0, 0), mask)
    side = tile
    fg = over(fg, drop_shadow(Image.alpha_composite(blank(), side), (0, 26), 26, 0.55), side, grass, ml)
    # tile rim highlight
    rim = blank(); rd = ImageDraw.Draw(rim)
    rd.rounded_rectangle([px(T[0] + 2), px(T[1] + 2), px(T[2] - 2), px(T[3] - 2)], px(94), outline=(255, 255, 255, 70), width=px(4))
    fg = over(fg, rim)
    # ----- road (winding, clipped to the tile)
    path = catmull([(120, 840), (300, 770), (400, 650), (540, 600), (660, 560), (704, 470)], 40)
    road = blank(); rd = ImageDraw.Draw(road)
    thick(rd, path, 132, (214, 222, 232, 255))                    # kerb
    thick(rd, path, 116, (58, 67, 82, 255))                        # asphalt
    # centre dashes
    acc = 0.0
    for i in range(1, len(path)):
        a, b = path[i - 1], path[i]
        seg = math.hypot(b[0] - a[0], b[1] - a[1]); acc += seg
        if int(acc // 26) % 2 == 0:
            rd.line([px(a[0]), px(a[1]), px(b[0]), px(b[1])], fill=(255, 214, 90, 255), width=px(6))
    rl = Image.new("RGBA", (N, N), (0, 0, 0, 0)); rl.paste(road, (0, 0), mask)
    fg = over(fg, drop_shadow(rl, (0, 6), 6, 0.35, (20, 40, 20)), rl)
    # ----- trees and a house
    tl = blank()
    for (x, y, r, c) in ((810, 690, 40, (46, 140, 70)), (760, 735, 30, (58, 156, 78)), (218, 325, 34, (50, 148, 72)), (252, 640, 30, (60, 158, 80)), (610, 700, 26, (54, 150, 74))):
        tree(tl, x, y, r, c)
    fg = over(fg, tl)
    hl = blank()
    house(hl, 230, 300, 1.0, (250, 230, 198, 255), (204, 74, 66, 255))
    fg = over(fg, drop_shadow(hl, (4, 10), 8, 0.35, (20, 40, 20)), hl)
    # request bubble above the house
    bl = blank(); bd = ImageDraw.Draw(bl)
    bd.ellipse([px(298), px(262), px(340), px(304)], fill=(255, 120, 40, 255), outline=(255, 255, 255, 255), width=px(4))
    bd.rounded_rectangle([px(316), px(270), px(322), px(288)], px(3), fill=(255, 255, 255, 255))
    bd.ellipse([px(315.5), px(291), px(322.5), px(298)], fill=(255, 255, 255, 255))
    fg = over(fg, bl)
    # ----- the garage
    gl = blank(); gd = ImageDraw.Draw(gl)
    G = (574, 240, 836, 470)
    rrect(gd, (G[0], G[1] + 22, G[2], G[3] + 22), 26, (28, 44, 96, 255))              # base/shadow lip
    rrect(gd, G, 26, (66, 128, 255, 255))                                               # body
    rrect(gd, (G[0], G[1], G[2], G[1] + 74), 26, (110, 166, 255, 255))                  # roof band
    gd.rectangle([px(G[0]), px(G[1] + 40), px(G[2]), px(G[1] + 74)], fill=(110, 166, 255, 255))
    gd.rectangle([px(G[0]), px(G[1] + 74), px(G[2]), px(G[1] + 82)], fill=(36, 80, 190, 255))
    # roller door
    D = (G[0] + 36, G[1] + 100, G[2] - 36, G[3] - 4)
    rrect(gd, D, 14, (30, 40, 70, 255))
    for k in range(1, 5):
        y = D[1] + (D[3] - D[1]) * k / 5
        gd.line([px(D[0] + 8), px(y), px(D[2] - 8), px(y)], fill=(70, 86, 128, 255), width=px(5))
    # warm light spilling from the open bay
    gl = over(gl, radial(N, N, (px((D[0] + D[2]) / 2), px(D[3] + 20)), px(150), (255, 200, 110), 0.5))
    # wrench badge
    gd = ImageDraw.Draw(gl)
    cx, cy = (G[0] + G[2]) / 2, G[1] + 38
    gd.ellipse([px(cx - 30), px(cy - 30), px(cx + 30), px(cy + 30)], fill=(255, 255, 255, 255))
    w = wrench(gd, cx, cy, 0.95, (66, 128, 255, 255))
    gl.alpha_composite(w, (px(cx) - w.size[0] // 2, px(cy) - w.size[1] // 2))
    # cones at the corners
    for cxn in (G[0] + 10, G[2] - 10):
        gd.polygon([(px(cxn - 14), px(G[3] + 22)), (px(cxn + 14), px(G[3] + 22)), (px(cxn), px(G[3] - 16))], fill=(255, 146, 40, 255))
        gd.rectangle([px(cxn - 6), px(G[3] - 2), px(cxn + 6), px(G[3] + 5)], fill=(255, 255, 255, 255))
    fg = over(fg, drop_shadow(gl, (6, 16), 14, 0.5), gl)
    # ----- cars on the road
    cl = blank()
    def at(t):
        i = int(t * (len(path) - 2)); a, b = path[i], path[i + 1]
        return a, math.atan2(b[1] - a[1], b[0] - a[0])
    p, a = at(0.30); car(cl, p, a, 0.80, (232, 70, 70, 255), (250, 120, 120, 255))
    p, a = at(0.74); car(cl, (p[0], p[1]), a, 1.15, (255, 196, 40, 255), (255, 222, 110, 255))
    fg = over(fg, drop_shadow(cl, (3, 10), 8, 0.5), cl)
    if mode == "fg":
        return fg
    out = over(base, fg)
    # glossy sheen on the upper part
    gloss = blank(); gdd = ImageDraw.Draw(gloss)
    gdd.ellipse([px(-300), px(-760), px(1324), px(250)], fill=(255, 255, 255, 34))
    gloss = gloss.filter(ImageFilter.GaussianBlur(px(30)))
    out = over(out, gloss)
    return out

def rounded(img, r):
    m = Image.new("L", img.size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, img.size[0] - 1, img.size[1] - 1], int(r * img.size[0] / 1024), fill=255)
    o = Image.new("RGBA", img.size, (0, 0, 0, 0)); o.paste(img, (0, 0), m)
    return o


def zoom(img, f, cy=520):
    """scale the artwork about (512, cy) keeping the canvas size."""
    n = img.size[0]
    sz = int(n * f)
    r = img.resize((sz, sz), Image.LANCZOS)
    ox = int(n / 2 - (512 / 1024) * sz)
    oy = int(n / 2 - (cy / 1024) * sz)
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.alpha_composite(r, (ox, oy)) if (ox >= 0 and oy >= 0) else out.paste(r.crop((max(0, -ox), max(0, -oy), max(0, -ox) + n, max(0, -oy) + n)), (max(0, ox), max(0, oy)))
    return out

if __name__ == "__main__":
    import os
    os.makedirs("out", exist_ok=True)
    bgimg = build("bg"); fgimg = build("fg"); full = build("full")
    # full icon: artwork enlarged a bit so it fills the square
    fgz = zoom(fgimg, 1.10)
    base = build("bg")
    gl = base.copy()
    ic = over(base, fgz)
    ic.resize((1024, 1024), Image.LANCZOS).save("out/icon_1024_square.png")
    ic.resize((512, 512), Image.LANCZOS).save("out/icon_512_square.png")
    rounded(ic.resize((1024, 1024), Image.LANCZOS), 230).resize((512, 512), Image.LANCZOS).save("out/icon_512_round.png")
    rounded(ic.resize((1024, 1024), Image.LANCZOS), 230).resize((192, 192), Image.LANCZOS).save("out/launcher_192.png")
    # adaptive: foreground content inside the 66% safe zone
    fg_ad = zoom(fgimg, 0.74, 520)
    fg_ad.resize((432, 432), Image.LANCZOS).save("out/adaptive_fg_432.png")
    bgimg.resize((432, 432), Image.LANCZOS).save("out/adaptive_bg_432.png")
    print("done")
