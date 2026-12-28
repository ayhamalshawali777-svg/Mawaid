"""Paints every surface of the 3D town: colour, normal and roughness maps that tile without a seam.
All of it is computed (noise and geometry), nothing is taken from anywhere.   python3 tools/art3d/make_textures.py [name ...]"""
import sys, os
import numpy as np
from PIL import Image

N = 1024
OUT = os.path.join(os.path.dirname(__file__), "../../assets/3d/tex")
yy, xx = np.mgrid[0:N, 0:N] / N


def noise(seed, beta=1.0, lo=1, hi=512, stretch=(1.0, 1.0)):
    """Tileable noise from a random spectrum. beta: how much weaker fine detail is; lo..hi: waves per tile."""
    r = np.random.default_rng(seed)
    fy = np.fft.fftfreq(N)[:, None] * N * stretch[1]
    fx = np.fft.rfftfreq(N)[None, :] * N * stretch[0]
    f = np.sqrt(fx * fx + fy * fy)
    amp = np.where((f >= lo) & (f <= hi), 1.0 / np.maximum(f, 1.0) ** beta, 0.0)
    sp = amp * np.exp(2j * np.pi * r.random(amp.shape))
    n = np.fft.irfft2(sp, s=(N, N))
    n -= n.mean()
    return n / (n.std() + 1e-9)


def n01(*a, **k):
    return np.clip(noise(*a, **k) * 0.22 + 0.5, 0, 1)


def cells(seed, count, jitter=0.9):
    """Tileable Worley cells: distance to the nearest and second nearest point, id of the cell."""
    r = np.random.default_rng(seed)
    g = count
    px = (np.arange(g)[None, :] + 0.5 + (r.random((g, g)) - 0.5) * jitter)
    py = (np.arange(g)[:, None] + 0.5 + (r.random((g, g)) - 0.5) * jitter)
    X, Y = xx * g, yy * g
    cx, cy = X.astype(int), Y.astype(int)
    d1 = np.full((N, N), 9.0); d2 = np.full((N, N), 9.0); ids = np.zeros((N, N), int)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            ix, iy = cx + dx, cy + dy
            qx = px[iy % g, ix % g] + (ix - ix % g); qy = py[iy % g, ix % g] + (iy - iy % g)
            d = np.hypot(X - qx, Y - qy)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d)); ids = np.where(near, (iy % g) * g + ix % g, ids); d1 = np.where(near, d, d1)
    return d1, d2, ids


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = t[..., None] if np.ndim(t) == 2 else t
    return np.asarray(a) * (1 - t) + np.asarray(b) * t


def flat(c):
    return np.ones((N, N, 3)) * np.asarray(c)


def save(name, col, height, rough, depth=1.0, metal=None, ao=None):
    """col: linear-looking sRGB 0..1, height in 'pixels', depth: strength of the relief."""
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5 * depth
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5 * depth
    nz = 1.0 / np.sqrt(dx * dx + dy * dy + 1)
    nrm = np.stack([-dx * nz, dy * nz, nz], -1) * 0.5 + 0.5
    if ao is None:
        blur = np.fft.irfft2(np.fft.rfft2(height) * np.exp(-((np.fft.fftfreq(N)[:, None] * 40) ** 2 + (np.fft.rfftfreq(N)[None, :] * 40) ** 2)), s=(N, N))
        ao = np.clip(1 - np.clip(blur - height, 0, None) * depth * 0.25, 0.35, 1)
    orm = np.stack([ao, np.clip(rough, 0.03, 1) * np.ones((N, N)), np.zeros((N, N)) if metal is None else metal * np.ones((N, N))], -1)
    os.makedirs(OUT, exist_ok=True)
    for suf, im in (("c", col), ("n", nrm), ("r", orm)):
        Image.fromarray((np.clip(im, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/{name}_{suf}.webp", quality=93, method=4)
    print(name)


# ------------------------------------------------------------------ ground
def asphalt():
    grit = noise(1, 0.1, 150, 512); big = noise(2, 1.6, 1, 24)
    d1, d2, ids = cells(3, 150)
    st = np.random.default_rng(4).random(150 * 150)[ids]
    v = 0.235 + 0.018 * grit + 0.012 * big + (st - 0.5) * 0.07
    v += np.where(st > 0.94, 0.09, 0) * (1 - step(0.25, 0.45, d1))
    crack = np.abs(noise(5, 1.5, 3, 200)); line = (1 - step(0.0, 0.035, crack)) * step(0.4, 1.1, noise(6, 2, 1, 5))
    v = v * (1 - 0.45 * line)
    col = np.stack([v * 1.0, v * 1.005, v * 1.03], -1)
    save("asphalt", col, grit * 0.35 - d1 * 1.3 - line * 3, 0.86 - 0.05 * big + 0.1 * line, 0.8)


def paving():
    k = 8
    X, Y = xx * k, yy * k * 2
    row = Y.astype(int); X2 = X + (row % 2) * 0.5
    fx, fy = X2 % 1, Y % 1
    e = np.minimum(np.minimum(fx, 1 - fx) * 2, np.minimum(fy, 1 - fy)) * (N / k / 2)
    joint = step(1.0, 3.5, e)
    idr = np.random.default_rng(8).random((k * 2, k))[row % (k * 2), X2.astype(int) % k]
    n = noise(9, 0.9, 4, 400)
    v = 0.60 + (idr - 0.5) * 0.11 + n * 0.022
    col = mix(flat([0.33, 0.31, 0.29]), np.stack([v * 1.02, v, v * 0.955], -1), joint)
    save("paving", col, joint * 3.2 + n * 0.25, 0.85 - 0.06 * joint, 0.9)


def concrete():
    n = noise(11, 1.2, 1, 500); f = noise(12, 0.2, 100, 512)
    d1, _, ids = cells(13, 40); hole = (np.random.default_rng(1).random(1600)[ids] > 0.86) * (1 - step(0.05, 0.12, d1))
    v = 0.63 + n * 0.028 + f * 0.012 - hole * 0.16
    save("concrete", np.stack([v, v * 0.99, v * 0.965], -1), n * 0.5 + f * 0.12 - hole * 2.5, 0.82 + 0.04 * n, 0.8)


def grass():
    a, b, c = noise(21, 0.55, 20, 512, (1, 1)), noise(22, 1.7, 1, 14), noise(23, 0.4, 60, 512, (1.0, 0.35))
    t = np.clip(0.5 + 0.17 * a + 0.13 * c, 0, 1)
    col = mix([0.17, 0.27, 0.075], [0.41, 0.52, 0.19], t)
    col = mix(col, [0.52, 0.52, 0.26], np.clip(b * 0.16 + 0.08, 0, 0.38))
    save("grass", col, a * 1.3 + c * 1.2, 0.93, 0.8)


def dirt():
    a, b = noise(31, 1.0, 4, 512), noise(32, 1.6, 1, 16)
    d1, _, ids = cells(33, 46); s = np.random.default_rng(3).random(46 * 46)[ids]
    peb = (s > 0.72) * (1 - step(0.12, 0.3, d1))
    col = mix([0.33, 0.235, 0.15], [0.53, 0.40, 0.27], np.clip(0.5 + a * 0.15 + b * 0.09, 0, 1))
    col = mix(col, np.stack([0.5 + s * 0.12] * 3, -1) * [1, 0.95, 0.87], peb * 0.8)
    save("dirt", col, a * 1.1 + peb * 4, 0.95, 0.8)


def sand():
    warp = noise(41, 2, 1, 6) * 0.018
    rip = np.sin((yy * 26 + xx * 6 + warp * 26) * 2 * np.pi); a = noise(42, 0.2, 80, 512); b = noise(43, 1.8, 1, 10)
    col = mix([0.72, 0.56, 0.36], [0.90, 0.77, 0.55], np.clip(0.55 + rip * 0.09 + a * 0.06 + b * 0.09, 0, 1))
    save("sand", col, rip * 2.2 + a * 0.4, 0.94, 0.8)


def snow():
    a, b = noise(51, 1.5, 1, 90), noise(52, 0.2, 120, 512)
    v = 0.92 + a * 0.016 + b * 0.008
    save("snow", np.stack([v * 0.975, v * 0.99, v * 1.02], -1), a * 2.4 + b * 0.35, 0.62 + 0.05 * b, 0.7)


def gravel():
    d1, d2, ids = cells(61, 44); s = np.random.default_rng(6).random((44 * 44, 2))
    e = step(0.03, 0.22, d2 - d1); v = 0.42 + s[ids, 0] * 0.24 + noise(62, 0.4, 60, 512) * 0.018
    col = np.stack([v, v * (0.97 - 0.03 * s[ids, 1]), v * (0.93 - 0.07 * s[ids, 1])], -1) * (0.35 + 0.65 * e)[..., None]
    save("gravel", col, e * 7 * (0.6 + 0.6 * s[ids, 0]) - d1 * 4, 0.9, 0.8)


def rock():
    a, b = noise(71, 1.35, 2, 500), noise(72, 1.0, 6, 500, (1, 3)); cr = np.abs(noise(73, 1.6, 2, 120))
    c = 1 - step(0, 0.09, cr); v = 0.47 + a * 0.04 + b * 0.028 - c * 0.17
    col = np.stack([v * 1.02, v, v * 0.95], -1); col = mix(col, [0.36, 0.40, 0.24], np.clip(noise(74, 1.6, 1, 30) * 0.3 - 0.25, 0, 0.5))
    save("rock", col, a * 3 + b * 2 - c * 6, 0.9, 0.7)


# ------------------------------------------------------------------ buildings
def brick():
    kx, ky = 8, 24          # one tile is 2 x 2 metres
    X, Y = xx * kx, yy * ky
    row = Y.astype(int); X2 = X + (row % 2) * 0.5
    fx, fy = X2 % 1, Y % 1
    e = np.minimum(np.minimum(fx, 1 - fx) * N / kx, np.minimum(fy, 1 - fy) * N / ky)
    m = step(2.0, 5.0, e + noise(81, 0.8, 30, 400) * 0.7)
    r = np.random.default_rng(8).random((ky, kx, 2))[row % ky, X2.astype(int) % kx]
    n = noise(82, 0.7, 10, 512)
    c = mix([0.50, 0.245, 0.175], [0.70, 0.40, 0.29], np.clip(r[..., 0] + n * 0.07, 0, 1)) * (0.88 + 0.2 * r[..., 1])[..., None]
    save("brick", mix(flat([0.66, 0.62, 0.56]) + (n * 0.02)[..., None], c, m), m * 4.5 + n * 0.6, 0.93 - 0.1 * m, 0.8)


def plaster():
    a, b = noise(91, 0.7, 20, 512), noise(92, 1.8, 1, 20); drip = noise(93, 1.4, 2, 90, (0.35, 4))
    v = 0.93 + a * 0.012 + b * 0.014 + np.clip(drip, -3, 0) * 0.008
    save("plaster", np.stack([v, v * 0.995, v * 0.985], -1), a * 0.95, 0.9, 0.7)


def tiles():
    kx, ky = 10, 8          # roof tiles, one tile of the picture is 3 x 3 metres
    X, Y = xx * kx, yy * ky
    row = Y.astype(int); X2 = X + (row % 2) * 0.5
    fx, fy = X2 % 1, Y % 1
    arch = np.sqrt(np.clip(1 - (fx * 2 - 1) ** 2, 0, 1)); hgt = arch * 9 + fy * 11
    r = np.random.default_rng(10).random((ky, kx))[row % ky, X2.astype(int) % kx]; n = noise(101, 0.9, 6, 512)
    v = 0.70 + (r - 0.5) * 0.24 + n * 0.028
    dark = (0.42 + 0.58 * step(0, 0.16, fy)) * (0.55 + 0.45 * step(0.0, 0.4, arch))
    save("tiles", np.stack([v] * 3, -1) * dark[..., None], hgt, 0.78 + 0.05 * n, 0.55)


def shingle():
    kx, ky = 12, 16
    X, Y = xx * kx, yy * ky
    row = Y.astype(int); off = np.random.default_rng(2).random(ky)[row % ky]; X2 = X + off
    fx, fy = X2 % 1, Y % 1
    r = np.random.default_rng(12).random((ky, kx))[row % ky, X2.astype(int) % kx]; n = noise(111, 0.3, 60, 512)
    gap = step(0, 0.06, np.minimum(fx, 1 - fx)); v = (0.60 + (r - 0.5) * 0.26 + n * 0.035) * (0.5 + 0.5 * step(0, 0.12, fy)) * (0.6 + 0.4 * gap)
    save("shingle", np.stack([v] * 3, -1), fy * 7 + gap * 2 + n * 0.4, 0.9, 0.6)


def wood():
    k = 8
    X = xx * k; idx = X.astype(int); fx = X % 1
    r = np.random.default_rng(14).random((k, 3))[idx]
    g = noise(121, 0.9, 3, 500, (1.0, 12.0)); w = noise(122, 1.8, 1, 16, (1, 3)); ring = np.sin((xx * 30 + w * 0.7 + r[..., 1] * 9) * 2 * np.pi)
    gap = step(0.0, 0.035, np.minimum(fx, 1 - fx)); t = np.clip(0.5 + g * 0.13 + ring * 0.08 + (r[..., 0] - 0.5) * 0.5, 0, 1)
    col = mix([0.52, 0.37, 0.23], [0.80, 0.63, 0.44], t) * (0.3 + 0.7 * gap)[..., None]
    save("wood", col, gap * 5 + g * 0.6, 0.74 + 0.05 * g, 0.7)


def metal():
    k = 16                  # corrugated sheet, 4 metres wide
    w = np.sin(xx * k * 2 * np.pi); w = np.tanh(w * 2.2); n = noise(131, 1.4, 1, 300); s = noise(132, 0.4, 40, 500, (0.4, 6))
    v = 0.80 + n * 0.012 + s * 0.01
    save("metal", np.stack([v] * 3, -1), w * 7, 0.46 + 0.04 * n, 0.5, 0.35, np.clip(0.86 + 0.14 * w, 0, 1))


def panel():
    k = 4                   # smooth cladding with thin joints, 4 x 4 metres
    e = np.minimum(np.minimum(xx * k % 1, 1 - xx * k % 1), np.minimum(yy * k % 1, 1 - yy * k % 1)) * N / k
    j = step(1.0, 3.0, e); n = noise(141, 1.5, 1, 200)
    v = (0.90 + n * 0.008) * (0.55 + 0.45 * j)
    save("panel", np.stack([v] * 3, -1), j * 2.4, 0.42 + 0.03 * n, 0.8, 0.15)


def bark():
    a = noise(151, 1.0, 3, 500, (1.0, 6.0)); c = np.abs(noise(152, 1.2, 4, 120, (1, 5))); f = step(0, 0.5, c)
    col = mix([0.17, 0.125, 0.09], [0.45, 0.355, 0.27], np.clip(f * 0.8 + a * 0.09, 0, 1))
    save("bark", col, f * 9 + a * 1.2, 0.95, 0.7)


def water():
    h = noise(171, 1.5, 3, 60) + 0.45 * noise(172, 1.3, 20, 160)
    save("water", flat([0.1, 0.3, 0.35]), h * 9, 0.1, 0.55)
    for k in "cr":
        os.remove(f"{OUT}/water_{k}.webp")


# ------------------------------------------------------------------ fine relief for plain materials: only a normal map
def relief(name, height, depth=1.0, size=512):
    height = height[:size, :size] if height.shape[0] != size else height
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5 * depth; dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5 * depth
    nz = 1.0 / np.sqrt(dx * dx + dy * dy + 1)
    Image.fromarray((np.stack([-dx * nz, dy * nz, nz], -1) * 127.5 + 128).clip(0, 255).astype(np.uint8)).save(f"{OUT}/{name}_n.webp", quality=95, method=4)
    print(name)


def details():
    r = np.random.default_rng(5)                                  # metal flakes in the paint: every speck has its own tilt
    _, _, ids = cells(181, 170); a = r.random(170 * 170)[ids] * 2 * np.pi; t = 0.34 * r.random(170 * 170)[ids] ** 2
    n = np.stack([np.cos(a) * t, np.sin(a) * t, np.sqrt(1 - t * t)], -1)
    Image.fromarray((n * 127.5 + 128).clip(0, 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS).save(f"{OUT}/flakes_n.webp", quality=95, method=4); print("flakes")
    y, x = np.mgrid[0:512, 0:512] / 512
    k = 48                                                        # woven cloth: threads over and under each other
    over = (np.floor(x * k) + np.floor(y * k)) % 2
    fx, fy = np.abs(np.sin(x * k * np.pi)), np.abs(np.sin(y * k * np.pi))
    relief("weave", np.where(over > 0.5, fy * 1.0 + fx * 0.35, fx * 1.0 + fy * 0.35) * 2.2, 0.8)
    relief("brushed", np.repeat(np.repeat(r.random((512, 1)) * 0.9, 512, 1), 1, 0) + noise(182, 0.6, 4, 256)[::2, ::2] * 0.12, 0.8)   # brushed metal
    relief("rubber", noise(183, 0.4, 30, 256)[::2, ::2] * 0.5 + (np.abs(((x * 8 + np.abs(y * 8 % 2 - 1) * 0.6) % 1) - 0.5) > 0.36) * -5.0, 0.8)     # tread
    relief("skin", cells(184, 90)[0][::2, ::2] * 2.0 + noise(185, 0.8, 8, 200)[::2, ::2] * 0.3, 0.6)


# ------------------------------------------------------------------ leaves: cards with a transparent background
def leaves(name, seed, size, count, dark, light, shape, radius=0.46):
    M = 512
    from PIL import ImageDraw, ImageFilter
    r = np.random.default_rng(seed); K = 2
    im = Image.new("RGBA", (M * K, M * K), (0, 0, 0, 0)); hg = Image.new("L", (M * K, M * K), 0)
    d, dh = ImageDraw.Draw(im), ImageDraw.Draw(hg)
    twigs = [(np.cos(u) * v, np.sin(u) * v, g) for u, v, g in ((k * 2.4 + r.random(), 0.12 + 0.045 * (k % 6), 0.10 + 0.07 * r.random()) for k in range(11))]
    for k in range(count):
        t = k / count
        if shape != "needle":            # leaves sit on twigs: gaps between them, a ragged edge
            tx, ty, tr = twigs[r.integers(len(twigs))]
            a = r.random() * 2 * np.pi; q = tr * np.sqrt(r.random()); px, py = tx + np.cos(a) * q, ty + np.sin(a) * q
            a = np.arctan2(py, px); q = min(np.hypot(px, py), radius)
        else:
            a = r.random() * 2 * np.pi; q = np.sqrt(r.random()) * radius * (1.0 - 0.25 * t)
        cx, cy = (0.5 + np.cos(a) * q) * M * K, (0.5 + np.sin(a) * q) * M * K
        s = size * M * K * (0.75 + 0.5 * r.random()); ang = r.random() * 2 * np.pi
        mixv = np.clip(0.15 + 0.85 * t + (r.random() - 0.5) * 0.45, 0, 1); c = np.asarray(dark) * (1 - mixv) + np.asarray(light) * mixv
        if shape == "needle":
            ang = a + (r.random() - 0.5) * 0.9; pts = [(-s, -s * 0.035), (s, -s * 0.02), (s * 1.05, 0), (s, s * 0.02), (-s, s * 0.035)]
        else:
            w = 0.36 if shape == "leaf" else 0.62; pts = [(np.cos(u) * s * 0.5, np.sin(u) * s * w * 0.5 * (1 - 0.45 * np.cos(u))) for u in np.linspace(0, 2 * np.pi, 14)]
        P = [(cx + x * np.cos(ang) - y * np.sin(ang), cy + x * np.sin(ang) + y * np.cos(ang)) for x, y in pts]
        col = tuple(int(np.clip(v, 0, 1) * 255) for v in c)
        d.polygon(P, fill=col + (255,)); dh.polygon(P, fill=int(60 + 190 * t))
        if shape == "leaf":
            d.line([P[0], P[7]], fill=tuple(int(v * 0.8) for v in col) + (255,), width=K)
    im = im.resize((M, M), Image.LANCZOS); a = np.asarray(im).astype(float) / 255
    avg = (np.asarray(dark) + np.asarray(light)) / 2
    bl = np.asarray(im.filter(ImageFilter.GaussianBlur(9))).astype(float) / 255
    rgb = np.where(a[..., 3:] > 0.5, a[..., :3], np.where(bl[..., 3:] > 0.02, bl[..., :3] / np.maximum(bl[..., 3:], 0.02) * 0 + avg, avg))
    Image.fromarray((np.dstack([rgb, a[..., 3]]) * 255).astype(np.uint8)).save(f"{OUT}/{name}.webp", quality=93, method=4)
    print(name)


def foliage():
    leaves("leaf_broad", 1, 0.075, 900, [0.10, 0.20, 0.05], [0.40, 0.55, 0.17], "leaf")
    leaves("leaf_dark", 2, 0.065, 1000, [0.07, 0.15, 0.05], [0.27, 0.42, 0.15], "leaf")
    leaves("leaf_autumn", 3, 0.075, 900, [0.42, 0.15, 0.04], [0.93, 0.56, 0.14], "leaf")
    leaves("leaf_red", 4, 0.075, 900, [0.33, 0.07, 0.04], [0.82, 0.27, 0.12], "leaf")
    leaves("leaf_blossom", 5, 0.055, 1300, [0.62, 0.28, 0.40], [1.0, 0.82, 0.88], "petal")
    leaves("leaf_needle", 6, 0.11, 1100, [0.10, 0.19, 0.10], [0.33, 0.50, 0.25], "needle", 0.4)
    leaves("leaf_dry", 7, 0.05, 900, [0.35, 0.32, 0.16], [0.63, 0.60, 0.33], "leaf")


ALL = [asphalt, paving, concrete, grass, dirt, sand, snow, gravel, rock, brick, plaster, tiles, shingle, wood, metal, panel, bark, water, foliage, details]
if __name__ == "__main__":
    want = sys.argv[1:]
    for f in ALL:
        if not want or f.__name__ in want:
            f()
