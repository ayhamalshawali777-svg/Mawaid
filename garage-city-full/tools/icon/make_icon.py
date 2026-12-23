"""Pit Stop City icon: dusk street in perspective, hero car, glowing garage. Pure code (PIL + numpy)."""
import math, numpy as np
from PIL import Image, ImageDraw, ImageFilter

U = 2
N = 1024 * U
def px(v): return int(round(v * U))
def blank(): return Image.new("RGBA", (N, N), (0, 0, 0, 0))
def over(base, *ls):
    for l in ls: base = Image.alpha_composite(base, l)
    return base
def blur(img, r): return img.filter(ImageFilter.GaussianBlur(px(r)))

def vgrad(stops):
    """stops: [(y0..1, (r,g,b)), ...] vertical gradient over the full canvas."""
    ys = np.linspace(0, 1, N)
    arr = np.zeros((N, 3))
    for c in range(3):
        arr[:, c] = np.interp(ys, [s[0] for s in stops], [s[1][c] for s in stops])
    a = np.repeat(arr[:, None, :], N, axis=1).astype(np.uint8)
    return Image.fromarray(np.dstack([a, np.full((N, N), 255, np.uint8)]), "RGBA")

def glow(c, r, col, alpha, power=2.0, sx=1.0, sy=1.0):
    y, x = np.mgrid[0:N, 0:N]
    d = np.sqrt(((x - px(c[0])) / (px(r) * sx)) ** 2 + ((y - px(c[1])) / (px(r) * sy)) ** 2)
    a = np.clip(1 - d, 0, 1) ** power * alpha
    arr = np.zeros((N, N, 4), np.uint8)
    arr[..., 0], arr[..., 1], arr[..., 2] = col
    arr[..., 3] = (a * 255).astype(np.uint8)
    return Image.fromarray(arr, "RGBA")

def poly_grad(pts, top, bot, y0, y1):
    """polygon filled with a vertical gradient between y0 and y1 (design units)."""
    m = Image.new("L", (N, N), 0)
    ImageDraw.Draw(m).polygon([(px(x), px(y)) for x, y in pts], fill=255)
    ys = np.linspace(0, 1, N)
    t = np.clip((ys - y0 / 1024) / ((y1 - y0) / 1024), 0, 1)
    arr = np.zeros((N, 3))
    for c in range(3): arr[:, c] = top[c] + (bot[c] - top[c]) * t
    a = np.repeat(arr[:, None, :], N, axis=1).astype(np.uint8)
    g = Image.fromarray(np.dstack([a, np.full((N, N), 255, np.uint8)]), "RGBA")
    out = blank(); out.paste(g, (0, 0), m); return out

def rrect_grad(box, r, top, bot):
    m = Image.new("L", (N, N), 0)
    ImageDraw.Draw(m).rounded_rectangle([px(box[0]), px(box[1]), px(box[2]), px(box[3])], px(r), fill=255)
    ys = np.linspace(0, 1, N)
    t = np.clip((ys - box[1] / 1024) / ((box[3] - box[1]) / 1024), 0, 1)
    arr = np.zeros((N, 3))
    for c in range(3): arr[:, c] = top[c] + (bot[c] - top[c]) * t
    a = np.repeat(arr[:, None, :], N, axis=1).astype(np.uint8)
    g = Image.fromarray(np.dstack([a, np.full((N, N), 255, np.uint8)]), "RGBA")
    out = blank(); out.paste(g, (0, 0), m); return out

def shadow(layer, off=(0, 10), r=10, a=0.5):
    m = Image.new("L", layer.size, 0); m.paste(layer.split()[3], (px(off[0]), px(off[1])))
    m = m.filter(ImageFilter.GaussianBlur(px(r)))
    s = Image.new("RGBA", layer.size, (4, 6, 18, 0)); s.putalpha(m.point(lambda v: int(v * a))); return s

VX, VY = 512, 470          # vanishing point
def road_x(y, half_at_bottom=640):
    t = (y - VY) / (1024 - VY)
    return half_at_bottom * t + 12

def scene_bg():
    bg = vgrad([(0, (14, 20, 64)), (0.22, (52, 38, 112)), (0.38, (190, 72, 120)), (0.45, (255, 140, 70)), (0.47, (255, 190, 100)), (1, (18, 22, 40))])
    bg = over(bg, glow((VX, VY - 6), 520, (255, 170, 90), 0.85, 1.6, 1.0, 0.55), glow((VX, VY - 30), 180, (255, 235, 180), 0.9, 2.2))
    # stars
    rng = np.random.default_rng(3); st = blank(); d = ImageDraw.Draw(st)
    for _ in range(70):
        x, y = rng.uniform(0, 1024), rng.uniform(0, 250); r = rng.uniform(1.2, 2.6)
        d.ellipse([px(x - r), px(y - r), px(x + r), px(y + r)], fill=(255, 255, 255, int(rng.uniform(90, 220))))
    bg = over(bg, st)
    # skyline: two layers
    rng = np.random.default_rng(11)
    for layer, (col, hmin, hmax, win) in enumerate(((( 74, 52, 120), 40, 150, 0.0), ((38, 30, 78), 60, 210, 1.0))):
        sk = blank(); d = ImageDraw.Draw(sk); x = -20
        while x < 1060:
            w = rng.uniform(46, 100); h = rng.uniform(hmin, hmax)
            d.rectangle([px(x), px(VY - h), px(x + w), px(VY + 4)], fill=col + (255,))
            if win:
                for wy in np.arange(VY - h + 14, VY - 8, 22):
                    for wx in np.arange(x + 9, x + w - 10, 17):
                        if rng.random() < 0.38: d.rectangle([px(wx), px(wy), px(wx + 7), px(wy + 11)], fill=(255, 205, 110, 230))
            x += w + rng.uniform(-4, 6)
        bg = over(bg, sk)
    # ground either side of the road
    ground = poly_grad([(0, VY), (1024, VY), (1024, 1024), (0, 1024)], (36, 40, 66), (12, 16, 30), VY, 1024)
    bg = over(bg, ground)
    # sidewalks / kerbs
    for sgn in (-1, 1):
        k = poly_grad([(VX + sgn * 14, VY), (VX + sgn * 52, VY), (VX + sgn * (road_x(1024) + 150), 1024), (VX + sgn * road_x(1024), 1024)], (120, 112, 140), (70, 70, 96), VY, 1024)
        bg = over(bg, k)
    # asphalt
    asp = poly_grad([(VX - 12, VY), (VX + 12, VY), (VX + road_x(1024), 1024), (VX - road_x(1024), 1024)], (88, 72, 96), (30, 32, 46), VY, 1024)
    bg = over(bg, asp)
    # wet sheen from the horizon glow
    bg = over(bg, glow((VX, VY + 80), 380, (255, 160, 90), 0.55, 1.8, 0.55, 1.0))
    # lane dashes in perspective
    ds = blank(); d = ImageDraw.Draw(ds)
    for k in range(0, 14):
        s0 = (k / 14) ** 1.9; s1 = s0 + (0.045 + 0.03 * s0)
        y0 = VY + (1024 - VY) * s0; y1 = VY + (1024 - VY) * min(s1, 1.0)
        w0 = 1.5 + 16 * s0; w1 = 1.5 + 16 * min(s1, 1.0)
        d.polygon([(px(VX - w0), px(y0)), (px(VX + w0), px(y0)), (px(VX + w1), px(y1)), (px(VX - w1), px(y1))], fill=(255, 218, 120, 235))
    bg = over(bg, ds)
    # lamps
    lamps = blank(); d = ImageDraw.Draw(lamps); gl = blank()
    for sgn in (-1, 1):
        for s in (0.10, 0.26, 0.50, 0.86):
            y = VY + (1024 - VY) * s; x = VX + sgn * (road_x(y) + 26 + 60 * s); h = 40 + 330 * s; wd = 2 + 9 * s
            d.rectangle([px(x - wd / 2), px(y - h), px(x + wd / 2), px(y)], fill=(40, 40, 62, 255))
            hx = x - sgn * (14 + 40 * s)
            d.line([px(x), px(y - h), px(hx), px(y - h - 6 * s - 2)], fill=(40, 40, 62, 255), width=px(2 + 6 * s))
            lx, ly = hx, y - h - 4 * s
            d.ellipse([px(lx - 3 - 8 * s), px(ly - 3 - 5 * s), px(lx + 3 + 8 * s), px(ly + 3 + 5 * s)], fill=(255, 238, 190, 255))
            gl = over(gl, glow((lx, ly), 30 + 120 * s, (255, 200, 120), 0.8, 2.0))
    bg = over(bg, lamps, gl)
    return bg

def wrench(size, col):
    t = Image.new("RGBA", (px(size), px(size)), (0, 0, 0, 0)); d = ImageDraw.Draw(t); m = size / 2; s = size / 120
    d.rounded_rectangle([px(m - 9 * s), px(m - 6 * s), px(m + 9 * s), px(m + 52 * s)], px(8 * s), fill=col)
    d.ellipse([px(m - 22 * s), px(m - 40 * s), px(m + 22 * s), px(m + 4 * s)], fill=col)
    d.rectangle([px(m - 8 * s), px(m - 46 * s), px(m + 8 * s), px(m - 18 * s)], fill=(0, 0, 0, 0))
    return t.rotate(40, resample=Image.BICUBIC)

def garage():
    L = blank(); d = ImageDraw.Draw(L)
    G = (392, 330, 632, 472)
    L = over(L, glow((512, 470), 230, (255, 160, 70), 0.75, 1.8, 1.0, 0.7))
    d = ImageDraw.Draw(L)
    body = rrect_grad(G, 10, (92, 108, 190), (52, 62, 128)); L = over(L, body)
    roof = rrect_grad((G[0] - 10, G[1] - 22, G[2] + 10, G[1] + 18), 8, (140, 156, 236), (98, 112, 204)); L = over(L, roof)
    d = ImageDraw.Draw(L)
    D = (G[0] + 28, G[1] + 40, G[2] - 28, G[3])
    door = rrect_grad(D, 6, (255, 222, 140), (255, 130, 50)); L = over(L, door)
    d = ImageDraw.Draw(L)
    for k in range(1, 5):
        y = D[1] + (D[3] - D[1]) * k / 5
        d.line([px(D[0]), px(y), px(D[2]), px(y)], fill=(210, 110, 40, 160), width=px(3))
    # sign
    d.ellipse([px(512 - 26), px(G[1] - 8 - 26), px(512 + 26), px(G[1] - 8 + 26)], fill=(255, 255, 255, 255))
    w = wrench(60, (66, 110, 230, 255)); L.alpha_composite(w, (px(512) - w.size[0] // 2, px(G[1] - 8) - w.size[1] // 2))
    L = over(shadow(L, (0, 6), 6, 0.45), L)
    L = over(L, glow((512, G[1] - 8), 60, (140, 190, 255), 0.5, 2.0))
    # light spill onto the road
    sp = glow((512, 560), 260, (255, 170, 80), 0.55, 1.7, 0.75, 1.0)
    return over(sp, L)

def car():
    """rear view hero car, centred at x=512, wheels on y~846"""
    C = blank()
    cx = 512
    # ground contact shadow + red tail-light bloom on the wet road
    sh = blank(); sd = ImageDraw.Draw(sh)
    sd.ellipse([px(cx - 270), px(800), px(cx + 270), px(884)], fill=(0, 0, 0, 200)); sh = blur(sh, 18)
    C = over(C, sh)
    C = over(C, glow((cx - 150, 900), 200, (255, 40, 50), 0.45, 1.6, 1.0, 0.7), glow((cx + 150, 900), 200, (255, 40, 50), 0.45, 1.6, 1.0, 0.7))
    # tyres
    for sx in (-1, 1):
        t = rrect_grad((cx + sx * 205 - 34, 700, cx + sx * 205 + 34, 846), 22, (34, 34, 44), (8, 8, 12)); C = over(C, t)
    # lower body
    lower = poly_grad([(cx - 232, 640), (cx + 232, 640), (cx + 244, 770), (cx + 226, 812), (cx - 226, 812), (cx - 244, 770)], (236, 52, 62), (110, 16, 36), 640, 812)
    # cabin
    cab = poly_grad([(cx - 150, 500), (cx + 150, 500), (cx + 196, 650), (cx - 196, 650)], (255, 96, 96), (200, 36, 56), 500, 650)
    C = over(C, shadow(over(lower, cab), (0, 10), 10, 0.55), cab, lower)
    # rear glass with sunset reflection
    glass = poly_grad([(cx - 124, 524), (cx + 124, 524), (cx + 160, 632), (cx - 160, 632)], (255, 150, 90), (22, 26, 62), 524, 632)
    C = over(C, glass)
    gs = blank(); gd = ImageDraw.Draw(gs)
    gd.polygon([(px(cx - 70), px(524)), (px(cx - 20), px(524)), (px(cx - 66), px(632)), (px(cx - 116), px(632))], fill=(255, 255, 255, 34))
    C = over(C, gs)
    # spoiler lip + trunk highlight
    sp = rrect_grad((cx - 214, 632, cx + 214, 650), 8, (255, 120, 120), (150, 24, 44)); C = over(C, sp)
    hl = blank(); hd = ImageDraw.Draw(hl)
    hd.line([(px(cx - 206), px(656)), (px(cx + 206), px(656))], fill=(255, 190, 190, 150), width=px(4))
    hd.line([(px(cx - 236), px(700)), (px(cx - 232), px(770))], fill=(255, 170, 170, 120), width=px(5))
    hd.line([(px(cx + 236), px(700)), (px(cx + 232), px(770))], fill=(120, 20, 40, 160), width=px(5))
    C = over(C, blur(hl, 1.2))
    # tail lights (bars), bright core + bloom
    tl = blank(); td = ImageDraw.Draw(tl); bl = blank()
    for sx in (-1, 1):
        x0, x1 = (cx + sx * 40, cx + sx * 218) if sx > 0 else (cx - 218, cx - 40)
        td.rounded_rectangle([px(x0), px(668), px(x1), px(706)], px(14), fill=(120, 4, 20, 255))
        td.rounded_rectangle([px(x0 + 6), px(674), px(x1 - 6), px(700)], px(10), fill=(255, 52, 60, 255))
        td.rounded_rectangle([px(x0 + 14), px(680), px(x1 - 14), px(690)], px(6), fill=(255, 190, 170, 255))
        bl = over(bl, glow(((x0 + x1) / 2, 687), 150, (255, 40, 50), 0.85, 1.8, 1.0, 0.6))
    C = over(C, tl, bl)
    # bumper + diffuser + plate
    bump = rrect_grad((cx - 212, 730, cx + 212, 806), 22, (60, 24, 40), (16, 10, 20)); C = over(C, bump)
    pl = rrect_grad((cx - 56, 748, cx + 56, 790), 6, (250, 250, 255), (196, 200, 214)); C = over(C, pl)
    pd = blank(); dd = ImageDraw.Draw(pd)
    for i in range(6): dd.rectangle([px(cx - 44 + i * 15), px(760), px(cx - 36 + i * 15), px(778)], fill=(34, 40, 78, 255))
    C = over(C, pd)
    for sx in (-1, 1):
        e = blank(); ed = ImageDraw.Draw(e)
        ed.ellipse([px(cx + sx * 150 - 20), px(776), px(cx + sx * 150 + 20), px(800)], fill=(150, 150, 170, 255))
        ed.ellipse([px(cx + sx * 150 - 12), px(780), px(cx + sx * 150 + 12), px(796)], fill=(30, 30, 40, 255))
        C = over(C, e)
    return C

def finish(img):
    # vignette + gentle gloss
    y, x = np.mgrid[0:N, 0:N]
    d = np.sqrt((x - N / 2) ** 2 + (y - N * 0.52) ** 2) / (N * 0.75)
    v = np.zeros((N, N, 4), np.uint8); v[..., 0], v[..., 1], v[..., 2] = 6, 8, 24
    v[..., 3] = (np.clip(d - 0.45, 0, 1) ** 1.5 * 230).astype(np.uint8)
    img = over(img, Image.fromarray(v, "RGBA"))
    g = blank(); ImageDraw.Draw(g).ellipse([px(-300), px(-820), px(1324), px(230)], fill=(255, 255, 255, 22))
    return over(img, blur(g, 30))

def rounded(img, r):
    m = Image.new("L", img.size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, img.size[0] - 1, img.size[1] - 1], int(r * img.size[0] / 1024), fill=255)
    o = Image.new("RGBA", img.size, (0, 0, 0, 0)); o.paste(img, (0, 0), m); return o

def build():
    bgl = scene_bg(); gar = garage(); c = car()
    return bgl, gar, c

if __name__ == "__main__":
    import os
    os.makedirs("out", exist_ok=True)
    bgl, gar, c = build()
    full = finish(over(bgl, gar, c)).convert("RGBA")
    full.resize((1024, 1024), Image.LANCZOS).save("out/icon_1024_square.png")
    full.resize((512, 512), Image.LANCZOS).save("out/icon_512_square.png")
    r = rounded(full.resize((1024, 1024), Image.LANCZOS), 230)
    r.resize((512, 512), Image.LANCZOS).save("out/icon_512_round.png")
    r.resize((192, 192), Image.LANCZOS).save("out/launcher_192.png")
    # adaptive: background = scene with garage, foreground = hero car (inside the safe zone)
    finish(over(bgl, gar)).resize((432, 432), Image.LANCZOS).save("out/adaptive_bg_432.png")
    c.resize((432, 432), Image.LANCZOS).save("out/adaptive_fg_432.png")
    print("done")
