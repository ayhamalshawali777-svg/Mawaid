"""Cars, vans, the ambulance, the tram and the machines of the building crews.   blender -b -P tools/art3d/vehicles.py"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

TYRE, RIM, TRIM, CHROME, GLASS = "tyre", "rim", "trim", "chrome", "glass"


def wheel(m, x, y, r, w, dual=False, rim=RIM):
    s = 1 if y > 0 else -1
    m.lathe(0, 0, 0, [(r * 0.55, -w / 2), (r * 0.93, -w / 2), (r, -w * 0.36), (r, w * 0.36), (r * 0.93, w / 2), (r * 0.55, w / 2)], TYRE, 20)
    o = m.parts[-1]; o.matrix_world = m.m @ Matrix.Translation((x, y, r)) @ Euler((math.pi / 2, 0, 0)).to_matrix().to_4x4()
    m.cyl(x, y + s * w * 0.40, r, r * 0.62, w * 0.16, rim, "y", 16, bevel=0.01)
    m.cyl(x, y + s * w * 0.47, r, r * 0.16, w * 0.14, TRIM, "y", 8)
    for k in range(5):
        a = math.radians(72 * k + 18)
        m.box(x + math.cos(a) * r * 0.38, y + s * w * 0.485, r + math.sin(a) * r * 0.38 - r * 0.09, r * 0.18, 0.012, r * 0.18, TRIM)


def wheels(name, xs, half, r, w, rim=RIM):
    """The wheels of an axle are a model of their own: they turn."""
    m = Model(name, (0, 0, 0))
    for x in xs:
        for s in (1, -1):
            wheel(m, x, s * half, r, w, rim=rim)
    m.done()


def loft(m, stations, material, sub=2, close=True):
    """stations: [(x, [(y, z), ...half section from the bottom middle up to the top middle])]; mirrored to the other side."""
    vs, fs = [], []
    n = len(stations[0][1])
    ring = 2 * n - 2
    for x, sec in stations:
        for y, z in sec:
            vs.append((x, y, z))
        for y, z in sec[-2:0:-1]:
            vs.append((x, -y, z))
    for i in range(len(stations) - 1):
        for k in range(ring):
            j = (k + 1) % ring
            fs.append((i * ring + k, (i + 1) * ring + k, (i + 1) * ring + j, i * ring + j))
    if close:
        for i, r in ((0, 1), (len(stations) - 1, -1)):
            ids = [i * ring + k for k in range(ring)]
            for k in range(1, n - 1):       # quads across the end keep the subdivision smooth
                a, b, c, d = ids[k - 1], ids[k], ids[(ring - k) % ring], ids[(ring - k + 1) % ring]
                fs.append(tuple(dict.fromkeys((a, b, c, d))))
            fs.append(tuple(dict.fromkeys((ids[n - 2], ids[n - 1], ids[n]))))
    return m.mesh(vs, fs, material, sub=sub, smooth=180)


def car(name, L, W, hood, belt, roof, nose, ws, rf, rb, tail, deck, wb, r=0.33, z0=0.2, tw=0.76, rack=False, spoiler=False, bars=False, two=None):
    """hood / belt / roof / deck: heights; ws: x where the windscreen starts, rf..rb: the roof, tail: where the rear window ends."""
    H = W / 2
    f, b = L / 2, -L / 2
    m = Model(name)

    def sec(w, top, crown=0.03, low=0.0, sh=0.88):
        return [(0, z0 + low), (w * 0.80, z0 + low), (w * 0.97, z0 + 0.10 + low), (w, z0 + (top - z0) * 0.45), (w * 0.985, z0 + (top - z0) * 0.74), (w * sh, top - 0.02), (w * 0.5, top + crown * 0.8), (0, top + crown)]
    st = [(b, sec(H * 0.84, deck - 0.20, 0, 0.16)), (b + 0.09, sec(H * 0.93, deck - 0.07, 0.01, 0.06)), (b + 0.35, sec(H * 0.98, deck)), (tail, sec(H, deck + 0.01)), (-wb / 2 + 0.55, sec(H, belt)), (0.0, sec(H * 0.985, belt)), (ws - 0.25, sec(H, belt - 0.01)),
          (ws + 0.12, sec(H, hood + 0.04)), (wb / 2 + 0.1, sec(H * 0.99, hood)), (f - 0.35, sec(H * 0.94, nose + 0.06)), (f - 0.09, sec(H * 0.86, nose - 0.05, 0, 0.05)), (f, sec(H * 0.74, nose - 0.17, 0, 0.12))]
    st.sort(key=lambda s: s[0])
    body = loft(m, st, "paint", 2)
    ax = (wb / 2, -wb / 2)
    cuts = [m.cyl(x, s * (H - 0.06), r + 0.01, r * 1.19, 0.5, TRIM, "y", 24) for x in ax for s in (1, -1)]
    m.cut(body, *cuts)
    m.box(0, 0, z0 + 0.03, L * 0.86, W * 0.74, 0.34, TRIM)                       # underbody closes the arches
    # greenhouse: glass all round, painted roof and pillars
    gw = H * 0.90
    top = H * tw

    def gs(x, zb, zt, k):       # section of the cabin at x
        return [(0, zb - 0.08), (gw * 0.98, zb - 0.08), (gw, zb), (gw + (top - gw) * 0.55 * k, zb + (zt - zb) * 0.55), (top + (gw - top) * (1 - k), zt - 0.05 * k), (top * 0.72, zt - 0.005), (0, zt + 0.02 * k)]
    bl, dk = belt - 0.02, deck
    g = [(tail - 0.02, gs(tail, dk - 0.03, dk + 0.02, 0.0)), (rb, gs(rb, (bl + dk) / 2, roof - 0.045, 1.0)), (rb + (rf - rb) * 0.2, gs(0, bl, roof - 0.008, 1.0)), (rb + (rf - rb) * 0.8, gs(0, bl, roof - 0.008, 1.0)), (rf, gs(rf, bl, roof - 0.05, 1.0)), (ws + 0.08, gs(ws, hood + 0.0, hood + 0.05, 0.0))]
    loft(m, g, GLASS, 1)
    # roof skin
    e = 0.022
    zr = roof + e
    rs = [(rb - 0.02, top * 0.86, roof - 0.05 + e), (rb + 0.12, top * 0.99, zr - 0.012), ((rb + rf) / 2, top * 1.01, zr + 0.012), (rf - 0.12, top * 0.99, zr - 0.012), (rf + 0.02, top * 0.86, roof - 0.055 + e)]
    vs, fs = [], []
    cols = [-1, -0.8, 0, 0.8, 1]
    for x, w, z in rs:
        for c in cols:
            vs.append((x, w * c, z - (0.055 if abs(c) == 1 else 0.012 if abs(c) == 0.8 else 0)))
    for i in range(len(rs) - 1):
        for k in range(4):
            fs.append((i * 5 + k, i * 5 + k + 1, i * 5 + 6 + k, i * 5 + 5 + k))
    m.mesh(vs, fs, "paint", sub=1, smooth=180)
    mid = (rb + rf) / 2 - 0.05
    for s in (1, -1):
        m.bar((rf - 0.04, s * top * 0.90, roof - 0.055), (ws + 0.02, s * gw * 0.93, hood + 0.0), 0.10, "paint", 0.06)          # A
        m.bar((mid, s * (top + 0.008), roof - 0.05), (mid, s * (gw + 0.012), bl), 0.10, TRIM, 0.03)                               # B
        m.bar((rb + 0.05, s * top * 0.90, roof - 0.055), (tail + 0.10, s * gw * 0.92, dk - 0.03), 0.17, "paint", 0.07)             # C
        m.box(0, s * (H - 0.012), z0 + 0.03, wb - r * 2.7, 0.05, 0.12, TRIM, 0.015)                                               # sill
        for hx in ((mid - 0.28, mid + 0.62) if two is None else (mid + 0.5,)):
            m.box(hx, s * (H * 0.992), belt - 0.17, 0.17, 0.025, 0.028, CHROME)
        m.box(ws - 0.02, s * (H + 0.03), belt - 0.0, 0.10, 0.17, 0.115, "paint", 0.03, 2)                                          # mirror
        m.box(ws - 0.075, s * (H + 0.03), belt + 0.015, 0.012, 0.14, 0.085, "mirror")
        # lamps
        m.box(f - 0.16, s * H * 0.665, nose - 0.20, 0.22, H * 0.34, 0.13, "lamp_white", 0.03, 2, rot=(0, 0, -s * 17))
        m.box(b + 0.10, s * H * 0.70, deck - 0.27, 0.12, H * 0.34, 0.14, "lamp_red", 0.03, 2, rot=(0, 0, s * 12))
        m.bar((mid - 0.02, s * (H + 0.004), z0 + 0.18), (mid - 0.02, s * (H * 0.985), belt - 0.03), 0.012, "seam", 0.012)
    m.box(f - 0.045, 0, nose - 0.30, 0.10, H * 0.86, 0.13, TRIM, 0.02)                                                       # grille
    m.box(f - 0.03, 0, nose - 0.255, 0.085, H * 0.80, 0.02, CHROME)
    m.box(f - 0.06, 0, z0 + 0.07, 0.13, W * 0.66, 0.12, TRIM, 0.03)
    m.box(b + 0.06, 0, z0 + 0.09, 0.12, W * 0.70, 0.13, TRIM, 0.03)
    m.box(f + 0.012, 0, z0 + 0.20, 0.02, 0.42, 0.10, "plate"); m.box(b + 0.005, 0, deck - 0.42, 0.03, 0.42, 0.10, "plate")
    if rack:
        for s in (1, -1):
            m.bar((rb + 0.1, s * top * 0.9, roof + 0.07), (rf - 0.15, s * top * 0.9, roof + 0.07), 0.035, CHROME, round_=True)
    if spoiler:
        m.box(b + 0.22, 0, deck + 0.12, 0.26, W * 0.80, 0.035, "paint", 0.012)
        for s in (1, -1):
            m.box(b + 0.24, s * H * 0.6, deck - 0.02, 0.10, 0.04, 0.15, TRIM)
    if bars:           # emergency car
        m.box((rb + rf) / 2, 0, roof + 0.03, 0.26, W * 0.62, 0.05, TRIM, 0.015)
        for s in (1, -1):
            m.box((rb + rf) / 2, s * W * 0.18, roof + 0.07, 0.22, W * 0.24, 0.10, "beacon_l" if s > 0 else "beacon_r", 0.03, 2)
    m.done()
    wheels(name + "_w", ax, H - 0.12, r, 0.22)


def pickup(name="pickup", work=False):
    car(name, 5.2, 1.95, 1.06, 1.10, 1.80, 0.98, 1.18, 0.72, -0.12, -0.42, 1.05, 3.2, 0.40, 0.32, 0.80, two=1)
    m = Model(name + "_x")
    m.box(-1.55, 0, 1.04, 1.95, 1.58, 0.05, TRIM)
    m.box(-1.55, 0, 1.09, 1.86, 1.56, 0.03, "metal#4A4D52")
    for s in (1, -1):
        m.box(-1.55, s * 0.83, 1.05, 2.0, 0.09, 0.22, "paint", 0.02)
    m.box(-2.52, 0, 0.98, 0.08, 1.66, 0.29, "paint", 0.02); m.box(-0.53, 0, 1.05, 0.08, 1.66, 0.25, "paint", 0.02)
    if work:
        m.box(-0.95, 0, 1.10, 0.55, 1.5, 0.42, "metal#C9CDD2", 0.02)
        for k in range(3):
            m.cyl(-1.75 + k * 0.05, -0.35 + k * 0.33, 1.12, 0.13, 0.5, "cone", r2=0.03, seg=10)
        m.box(0.3, 0, 1.86, 0.2, 1.1, 0.10, "beacon_a", 0.03, 2)
        for s in (1, -1):
            m.bar((-0.55, s * 0.78, 1.28), (-0.55, s * 0.78, 1.98), 0.05, TRIM); m.bar((-2.45, s * 0.78, 1.2), (-2.45, s * 0.78, 1.98), 0.05, TRIM); m.bar((-2.45, s * 0.78, 1.98), (-0.5, s * 0.78, 1.98), 0.05, TRIM)
        m.bar((-2.3, 0.5, 2.03), (0.6, 0.42, 2.03), 0.06, "wood#C8A070", 0.32)
    m.done()


def van(name, L, W, H, mat_low="paint", mat_up="paint", amb=False):
    f, b, h = L / 2, -L / 2, W / 2
    m = Model(name)
    side = [(b, 0.34), (f - 0.10, 0.34), (f, 0.45), (f - 0.02, 0.92), (f - 0.10, 1.10), (f - 0.75, 1.30), (f - 1.42, H - 0.18), (f - 1.75, H), (b + 0.06, H), (b, H - 0.08)]
    body = m.poly(side, mat_up, 0.09, W, "y", -h, 3)
    r = 0.37; wb = L * 0.60
    cuts = [m.cyl(x, s * (h - 0.06), r, r * 1.18, 0.5, TRIM, "y", 24) for x in (wb / 2 + 0.05, -wb / 2 - 0.05) for s in (1, -1)]
    m.cut(body, *cuts)
    m.box(-0.05, 0, 0.27, L * 0.9, W * 0.72, 0.4, TRIM)
    # glass
    a, c = Vector((f - 0.75, 0, 1.30)), Vector((f - 1.42, 0, H - 0.18))
    n = Vector((c.z - a.z, 0, a.x - c.x)).normalized() * 0.012
    w0, w1 = h * 0.90, h * 0.84
    lo, hi = a.lerp(c, 0.04) + n, a.lerp(c, 0.96) + n
    m.mesh([(lo.x, -w0, lo.z), (lo.x, w0, lo.z), (hi.x, w1, hi.z), (hi.x, -w1, hi.z)], [(0, 1, 2, 3)], GLASS)
    for s in (1, -1):
        y = s * (h + 0.006)
        m.mesh([(f - 0.98, y, 1.32), (f - 1.55, y, H - 0.24), (f - 2.15, y, H - 0.24), (f - 2.15, y, 1.32)], [(0, 1, 2, 3)], GLASS)
        m.box(f - 0.07, s * h * 0.72, 0.80, 0.16, h * 0.42, 0.22, "lamp_white", 0.04, 2)
        m.box(b + 0.01, s * h * 0.86, 0.75, 0.06, h * 0.20, 0.55, "lamp_red", 0.015)
        m.box(f - 1.0, s * (h + 0.13), 1.30, 0.13, 0.20, 0.26, TRIM, 0.03, 2)
        m.bar((f - 2.25, y, 0.5), (f - 2.25, y, H - 0.2), 0.015, "seam", 0.012); m.bar((f - 3.5, y, 0.5), (f - 3.5, y, H - 0.2), 0.015, "seam", 0.012)
        m.box(f - 2.05, y, 1.15, 0.18, 0.03, 0.035, TRIM)
        m.box(0, s * (h - 0.005), 0.34, wb - 1.0, 0.05, 0.14, TRIM, 0.02)
    m.box(f - 0.03, 0, 0.72, 0.10, W * 0.42, 0.22, TRIM, 0.02); m.box(f - 0.02, 0, 0.36, 0.12, W * 0.92, 0.22, TRIM, 0.05); m.box(b, 0, 0.34, 0.12, W * 0.92, 0.18, TRIM, 0.03)
    m.box(b - 0.004, 0, 1.35, 0.02, W * 0.70, 0.55, GLASS)
    if amb:
        for s in (1, -1):
            y = s * (h + 0.009)
            m.box(-0.35, y, 1.00, L * 0.86, 0.012, 0.16, "signal_red"); m.box(-0.35, y, 0.82, L * 0.86, 0.012, 0.12, "signal_blue")
            m.box(-1.45, y, 1.42, 0.16, 0.02, 0.62, "signal_red"); m.box(-1.45, y, 1.65, 0.62, 0.02, 0.16, "signal_red")
            m.box(f - 1.95, s * h * 0.42, H + 0.0, 0.32, h * 0.72, 0.13, "beacon_l" if s > 0 else "beacon_r", 0.04, 2)
            m.box(b + 0.2, s * h * 0.75, H, 0.18, 0.18, 0.10, "beacon_r" if s > 0 else "beacon_l", 0.03)
        m.box(-1.2, 0, H, 0.42, 1.4, 0.012, "signal_red"); m.box(-1.2, 0, H, 1.4, 0.42, 0.013, "signal_red")
        m.box(-2.2, 0, H, 0.7, 0.8, 0.14, "panel#F2F4F6", 0.04, 2)
    m.done()
    wheels(name + "_w", (wb / 2 + 0.05, -wb / 2 - 0.05), h - 0.14, r, 0.24)


# ------------------------------------------------------------------ building machines
YEL = "machine"


def cab(m, x, z, w=1.5, d=1.35, h=1.55, y=0.0, color=YEL):
    m.box(x, y, z, d, w, h, GLASS, 0.03)
    m.box(x, y, z + h, d + 0.14, w + 0.12, 0.10, color, 0.04, 2)
    m.box(x, y, z, d + 0.03, w + 0.03, h * 0.30, color, 0.02)
    for sx in (1, -1):
        for s in (1, -1):
            m.bar((x + sx * d / 2, y + s * w / 2, z), (x + sx * d / 2, y + s * w / 2, z + h), 0.085, color)
    m.box(x - d * 0.2, y, z + h + 0.10, 0.16, 0.16, 0.16, "beacon_a", 0.03, 2)


def track(m, y, L, w=0.5, h=0.72):
    r = h / 2
    pts = [(L / 2 - r + math.cos(a) * r, r + math.sin(a) * r) for a in [math.radians(d) for d in range(-90, 91, 22)]] + [(-L / 2 + r + math.cos(a) * r, r + math.sin(a) * r) for a in [math.radians(d) for d in range(90, 271, 22)]]
    m.poly(pts, "track", 0.02, w, "y", y - w / 2)
    n = int(L / 0.2)
    for k in range(n):
        x = -L / 2 + r + (L - 2 * r) * (k + 0.5) / n
        m.box(x, y, h - 0.005, 0.10, w * 1.02, 0.035, TRIM); m.box(x, y, -0.02, 0.10, w * 1.02, 0.03, TRIM)
    s = 1 if y > 0 else -1
    for x in (-L / 2 + r, L / 2 - r):
        m.cyl(x, y + s * w * 0.47, r, r * 0.66, 0.08, YEL, "y", 14, bevel=0.01)
    for k in range(4):
        m.cyl(-L / 2 + r + (L - 2 * r) * (k + 0.7) / 4.4, y + s * w * 0.46, r * 0.55, r * 0.33, 0.07, TRIM, "y", 10)


def truck_cab(m, x, color, w=2.3, h=2.7, d=1.75, z=0.55):
    prof = [(x - d / 2, z), (x + d / 2 - 0.05, z), (x + d / 2, z + 0.35), (x + d / 2 - 0.02, z + 0.95), (x + d / 2 - 0.28, h - 0.12), (x + d / 2 - 0.42, h), (x - d / 2, h)]
    m.poly(prof, color, 0.08, w, "y", -w / 2, 3)
    a, c = Vector((x + d / 2 - 0.02, 0, z + 0.95)), Vector((x + d / 2 - 0.28, 0, h - 0.12))
    n = Vector((0.014, 0, 0.004))
    lo, hi = a.lerp(c, 0.05) + n, a.lerp(c, 0.95) + n
    m.mesh([(lo.x, -w * 0.45, lo.z), (lo.x, w * 0.45, lo.z), (hi.x, w * 0.43, hi.z), (hi.x, -w * 0.43, hi.z)], [(0, 1, 2, 3)], GLASS)
    for s in (1, -1):
        y = s * (w / 2 + 0.006)
        m.mesh([(x + d / 2 - 0.18, y, z + 1.0), (x + d / 2 - 0.38, y, h - 0.25), (x - d * 0.15, y, h - 0.25), (x - d * 0.15, y, z + 1.0)], [(0, 1, 2, 3)], GLASS)
        m.box(x + d / 2 - 0.02, s * w * 0.36, z + 0.18, 0.08, 0.34, 0.20, "lamp_white", 0.03, 2)
        m.box(x + d / 2 + 0.02, s * (w / 2 + 0.17), z + 1.05, 0.10, 0.22, 0.55, TRIM, 0.03)
        m.box(x + d / 2 - 0.45, y, z + 0.80, 0.18, 0.03, 0.04, TRIM)
    m.box(x + d / 2 + 0.0, 0, z + 0.45, 0.05, w * 0.62, 0.34, TRIM, 0.01)
    for k in range(3):
        m.box(x + d / 2 + 0.02, 0, z + 0.50 + k * 0.10, 0.03, w * 0.56, 0.025, CHROME)
    m.box(x + d / 2, 0, z - 0.18, 0.16, w * 0.98, 0.30, TRIM, 0.04)
    m.box(x - d * 0.1, 0, h, 0.2, w * 0.5, 0.12, "beacon_a", 0.03, 2)


def chassis(m, L, x0, w=0.9, z=0.62):
    m.box(x0, 0, z, L, w, 0.22, TRIM)
    for s in (1, -1):
        m.cyl(x0 + 0.2, s * 0.78, 0.62, 0.24, 0.8, "metal#B9BEC4", "x", 12)


def lorry_axles(name, xs, half=1.0, r=0.48):
    m = Model(name)
    for x in xs:
        for s in (1, -1):
            wheel(m, x, s * half, r, 0.36)
    m.done()


def flatbed():
    m = Model("flatbed")
    truck_cab(m, 2.55, "truck_blue"); chassis(m, 6.4, -0.2)
    m.box(-1.0, 0, 0.98, 4.9, 2.35, 0.16, "wood#A98058", 0.02)
    for s in (1, -1):
        m.box(-1.0, s * 1.18, 0.98, 4.9, 0.06, 0.20, "truck_blue"); m.box(-1.0, s * 1.12, 0.60, 2.2, 0.05, 0.30, TRIM)
        m.box(-3.46, s * 0.95, 0.70, 0.06, 0.34, 0.14, "lamp_red")
    m.box(1.48, 0, 1.0, 0.10, 2.35, 1.1, "truck_blue", 0.02); m.done()
    lorry_axles("flatbed_w", (2.45, -1.6, -2.6))
    m = Model("load_planks")
    for z in range(3):
        for k in range(6):
            m.box(-1.0 + 0.05 * (k % 2), -0.88 + k * 0.35, 1.15 + z * 0.17, 4.2, 0.31, 0.14, "wood#D9B27C", 0.01)
    m.done()
    m = Model("load_steel")
    for k in range(5):
        y = -0.8 + k * 0.4
        for z in range(2):
            m.box(-1.0, y, 1.16 + z * 0.33, 4.6, 0.26, 0.04, "steel"); m.box(-1.0, y, 1.20 + z * 0.33, 4.6, 0.05, 0.22, "steel"); m.box(-1.0, y, 1.42 + z * 0.33, 4.6, 0.26, 0.04, "steel")
    m.done()
    m = Model("load_rubble")
    import random
    r = random.Random(4)
    for s in (1, -1):
        m.box(-1.0, s * 1.12, 1.14, 4.8, 0.08, 0.75, "metal#5A6068", 0.02)
    m.box(-3.4, 0, 1.14, 0.08, 2.3, 0.75, "metal#5A6068", 0.02)
    m.ball(-1.0, 0, 1.25, 1.0, "dirt#B8A898", 2.1, 1.0, 0.55, 2)
    for k in range(40):
        a = r.random() * 6.28; q = r.random() ** 0.5
        m.box(-1.0 + math.cos(a) * q * 1.9, math.sin(a) * q * 0.85, 1.30 + 0.5 * (1 - q) + r.random() * 0.1, 0.2 + r.random() * 0.35, 0.2 + r.random() * 0.25, 0.14 + r.random() * 0.16, ["concrete#C8C8C4", "brick#FFFFFF", "concrete#A0A09C"][k % 3], 0.02, rot=(r.random() * 60, r.random() * 60, r.random() * 180))
    m.done()
    m = Model("load_rails")
    for k in range(6):
        y = -0.85 + k * 0.34
        m.box(-1.0, y, 1.15, 4.7, 0.16, 0.03, "rail"); m.box(-1.0, y, 1.18, 4.7, 0.03, 0.12, "rail"); m.box(-1.0, y, 1.29, 4.7, 0.08, 0.04, "rail")
    for k in range(7):
        m.box(-2.9 + k * 0.62, 0, 1.36, 0.24, 2.0, 0.16, "concrete#B8B6B0", 0.02)
    m.done()


def crane():
    m = Model("crane")
    truck_cab(m, 2.7, YEL); chassis(m, 6.8, -0.3)
    m.box(-0.9, 0, 0.92, 5.2, 2.3, 0.22, TRIM, 0.03); m.box(0.9, 0, 1.12, 0.9, 2.1, 0.45, YEL, 0.05, 2)
    for x in (1.2, -3.0):
        for s in (1, -1):
            m.box(x, s * 1.35, 0.55, 0.22, 0.9, 0.18, YEL); m.box(x, s * 1.72, 0.08, 0.14, 0.14, 0.6, CHROME); m.box(x, s * 1.72, 0.02, 0.5, 0.42, 0.07, TRIM, 0.02)
    m.done()
    lorry_axles("crane_w", (2.6, -1.5, -2.5))
    m = Model("crane_top", (-1.5, 0, 1.15))
    m.cyl(0, 0, 0, 0.75, 0.16, TRIM, seg=20); m.box(-0.5, 0, 0.16, 2.0, 1.7, 0.75, YEL, 0.07, 2); m.box(-1.55, 0, 0.18, 0.5, 1.8, 0.85, "machine_dark", 0.05, 2)
    cab(m, 0.55, 0.16, 0.85, 1.1, 1.35, 0.62); m.done()
    m = Model("crane_boom", (-1.4, -0.25, 1.85))                 # lies along +X, turns around its foot
    m.box(2.6, 0, -0.26, 5.6, 0.50, 0.52, YEL, 0.03); m.done()
    m = Model("crane_boom2", (0, 0, 0))
    m.box(2.6, 0, -0.19, 5.4, 0.38, 0.38, "metal#E8E4D0", 0.02); m.box(5.35, 0, -0.34, 0.34, 0.42, 0.62, "machine_dark", 0.03); m.done()
    m = Model("hook")
    m.box(0, 0, 0.12, 0.26, 0.22, 0.34, YEL, 0.04, 2); m.lathe(0, 0, -0.12, [(0.03, 0.26), (0.10, 0.12), (0.10, 0.04), (0.02, 0.0)], "steel", 10); m.done()


def dozer():
    m = Model("dozer")
    for s in (1, -1):
        track(m, s * 0.98, 3.3, 0.55, 0.88)
    m.box(-0.1, 0, 0.42, 2.9, 1.45, 0.62, YEL, 0.05, 2); m.box(0.85, 0, 1.0, 1.35, 1.1, 0.62, YEL, 0.08, 2)
    for k in range(5):
        m.box(1.54, 0, 1.08 + k * 0.10, 0.03, 0.9, 0.05, TRIM)
    m.cyl(1.05, 0.35, 1.6, 0.06, 0.55, TRIM, seg=10); cab(m, -0.45, 1.02, 1.45, 1.25, 1.35)
    m.box(-1.62, 0, 0.75, 0.55, 1.2, 0.5, "machine_dark", 0.05); m.box(-1.95, 0, 0.12, 0.14, 0.3, 0.9, "machine_dark", 0.03)
    m.done()
    m = Model("dozer_blade", (0, 0, 0))
    vs, fs = [], []
    for k in range(7):
        a = k / 6.0
        x = 2.25 - math.sin(a * math.pi) * 0.22 + a * 0.10
        for y in (-1.6, 1.6):
            vs += [(x, y, 0.02 + a * 1.1), (x - 0.08, y, 0.02 + a * 1.1)]
    for k in range(6):
        i = k * 4
        fs += [(i, i + 2, i + 6, i + 4), (i + 1, i + 5, i + 7, i + 3), (i, i + 4, i + 5, i + 1), (i + 2, i + 3, i + 7, i + 6)]
    fs += [(0, 1, 3, 2), (24, 26, 27, 25)]
    m.mesh(vs, fs, YEL, smooth=50)
    for s in (1, -1):
        m.bar((2.15, s * 1.28, 0.38), (-0.2, s * 1.32, 0.45), 0.16, "machine_dark"); m.bar((2.12, s * 0.45, 0.85), (1.2, s * 0.5, 1.05), 0.10, CHROME, round_=True)
    m.done()


def paver():
    m = Model("paver")
    for s in (1, -1):
        track(m, s * 0.85, 3.0, 0.42, 0.62)
    m.box(-0.2, 0, 0.45, 3.0, 1.9, 0.85, "machine_orange", 0.06, 2); m.box(-0.7, 0, 1.3, 1.5, 1.8, 0.35, "machine_orange", 0.05, 2)
    m.mesh([(1.2, -1.5, 0.85), (2.5, -1.5, 0.85), (2.5, 1.5, 0.85), (1.2, 1.5, 0.85), (1.45, -0.8, 0.35), (2.35, -0.8, 0.35), (2.35, 0.8, 0.35), (1.45, 0.8, 0.35), (1.2, -1.62, 1.35), (2.55, -1.62, 1.15), (2.55, 1.62, 1.15), (1.2, 1.62, 1.35)],
           [(4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (3, 0, 4, 7), (1, 2, 6, 5), (0, 8, 9, 1), (2, 10, 11, 3), (3, 11, 8, 0)], "machine_dark")
    m.box(1.85, 0, 0.75, 1.1, 2.6, 0.32, "tar", 0.10, 2)
    m.box(-2.05, 0, 0.12, 0.85, 3.5, 0.45, "machine_dark", 0.05, 2); m.box(-2.05, 0, 0.55, 0.7, 3.4, 0.08, "metal#8A8F96")
    for s in (1, -1):
        m.bar((-1.9, s * 1.15, 0.55), (0.3, s * 1.15, 0.9), 0.12, "machine_orange")
        for x in (-1.5, 0.35):
            m.bar((x, s * 0.92, 1.3), (x, s * 0.92, 2.95), 0.07, TRIM)
    m.box(-0.58, 0, 2.95, 2.3, 2.2, 0.10, "machine_orange", 0.04, 2); m.box(-0.2, 0.45, 1.65, 0.5, 0.5, 0.18, TRIM, 0.04); m.box(-0.42, 0.45, 1.8, 0.12, 0.5, 0.5, TRIM, 0.04)
    m.box(0.4, 0.45, 1.6, 0.12, 0.8, 0.45, TRIM, 0.03); m.box(-0.6, 0, 3.05, 0.18, 0.18, 0.16, "beacon_a", 0.03, 2); m.done()


def roller():
    m = Model("roller")
    m.box(-0.1, 0, 0.75, 2.5, 1.5, 0.6, YEL, 0.08, 2); m.box(-1.0, 0, 1.2, 1.0, 1.4, 0.4, YEL, 0.08, 2)
    for x in (1.35, -1.35):
        for s in (1, -1):
            m.bar((x, s * 0.92, 0.55), (x * 0.65, s * 0.72, 1.02), 0.13, YEL, 0.10)
    for sx in (0.75, -0.55):
        for s in (1, -1):
            m.bar((sx, s * 0.66, 1.3), (sx, s * 0.66, 2.75), 0.07, TRIM)
    m.box(0.1, 0, 2.75, 1.75, 1.65, 0.09, YEL, 0.04, 2); m.box(-0.2, 0, 1.35, 0.5, 0.5, 0.18, TRIM, 0.04); m.box(-0.42, 0, 1.5, 0.12, 0.5, 0.5, TRIM, 0.04)
    m.bar((0.55, 0, 1.3), (0.35, 0, 1.85), 0.06, TRIM); m.cyl(0.33, 0, 1.85, 0.2, 0.03, TRIM, seg=14); m.box(0.1, 0, 2.84, 0.18, 0.18, 0.16, "beacon_a", 0.03, 2); m.done()
    m = Model("roller_w")
    for x in (1.35, -1.35):
        m.cyl(x, 0, 0.55, 0.55, 1.75, "drum", "y", 28, bevel=0.02)
        for s in (1, -1):
            m.cyl(x, s * 0.86, 0.55, 0.36, 0.06, "machine_dark", "y", 6)
    m.done()


def excavator():
    m = Model("excavator")
    for s in (1, -1):
        track(m, s * 1.02, 3.5, 0.55, 0.80)
    m.box(0, 0, 0.35, 2.0, 1.6, 0.42, "machine_dark", 0.05); m.cyl(0, 0, 0.75, 0.7, 0.18, TRIM, seg=20); m.done()
    m = Model("excavator_top", (0, 0, 0.93))
    m.box(-0.45, 0, 0, 2.7, 2.25, 0.62, YEL, 0.07, 2); m.box(-1.15, 0, 0.6, 1.25, 2.2, 0.55, YEL, 0.10, 2); m.box(-1.78, 0, 0.05, 0.35, 2.3, 1.05, "machine_dark", 0.10, 2)
    for k in range(4):
        m.box(-1.2, 1.115, 0.72 + k * 0.09, 0.8, 0.02, 0.05, TRIM)
    m.cyl(-0.85, -0.6, 1.1, 0.06, 0.5, TRIM, seg=10); cab(m, 0.25, 0.55, 0.95, 1.35, 1.35, 0.6); m.done()
    m = Model("ex_boom", (0.75, -0.25, 0.65))                        # along +X, bent like the real thing
    m.poly([(0, -0.22), (0.3, -0.28), (2.0, 0.55), (3.75, 0.02), (3.85, 0.22), (2.05, 1.05), (1.6, 1.0), (-0.12, 0.18)], YEL, 0.03, 0.42, "y", -0.21)
    m.box(1.72, 0, 0.98, 0.26, 0.12, 0.20, YEL, 0.02); m.cyl(1.72, 0, 0.60, 0.07, 0.72, TRIM, "y", 10); m.done()
    for n, r, c in (("ex_tube", 0.075, "machine_dark"), ("ex_rod", 0.042, CHROME)):       # hydraulics: one metre long, hanging down; the game stretches them
        m = Model(n); m.cyl(0, 0, -1.0, r, 1.0, c, seg=12); m.done()
    m = Model("ex_stick", (3.72, 0, 0.12))
    m.poly([(-0.55, 0.42), (-0.28, 0.52), (2.35, 0.10), (2.40, -0.08), (0.1, -0.16)], YEL, 0.03, 0.32, "y", -0.16)
    m.box(0.25, 0, 0.36, 0.22, 0.12, 0.20, YEL, 0.02); m.done()
    m = Model("ex_bucket", (2.32, 0, 0.0))
    pts = [(0.0, 0.10), (0.42, 0.05), (0.62, -0.30), (0.45, -0.72), (0.08, -0.85), (-0.38, -0.62), (-0.33, -0.56), (0.05, -0.72), (0.36, -0.62), (0.50, -0.30), (0.34, 0.0), (0.02, 0.0)]
    m.poly(pts, "machine_dark", 0.01, 0.95, "y", -0.475)
    for s in (1, -1):
        m.poly([(0.0, 0.05), (0.42, 0.05), (0.6, -0.30), (0.45, -0.70), (0.08, -0.83), (-0.36, -0.60)], "machine_dark", 0, 0.05, "y", s * 0.45 - 0.025)
    for k in range(5):
        m.box(-0.44, -0.38 + k * 0.19, -0.66, 0.22, 0.09, 0.07, "steel", 0.01, rot=(0, 25, 0))
    m.done()
    m = Model("ex_hammer", (2.32, 0, 0.0))
    m.box(0.05, 0, -1.05, 0.38, 0.40, 1.15, "machine_dark", 0.05, 2); m.cyl(0.05, 0, -1.85, 0.05, 0.85, "steel", r2=0.10, seg=10); m.done()


def lowloader():
    m = Model("lowloader")
    truck_cab(m, 4.6, "truck_red"); chassis(m, 4.0, 3.2)
    m.box(1.9, 0, 1.05, 2.0, 2.4, 0.25, "machine_dark", 0.03); m.bar((1.0, 0, 1.15), (0.4, 0, 0.75), 2.4, "machine_dark", 0.25)
    m.box(-5.0, 0, 0.62, 11.6, 2.5, 0.24, "machine_dark", 0.03); m.box(-5.0, 0, 0.86, 11.4, 2.3, 0.05, "wood#8A6A48")
    for s in (1, -1):
        m.box(-5.0, s * 1.27, 0.66, 11.6, 0.05, 0.16, "truck_red"); m.box(-10.85, s * 0.95, 0.60, 0.06, 0.36, 0.16, "lamp_red")
    m.done()
    lorry_axles("lowloader_w", (4.5, 2.4, 1.4, -7.6, -8.7, -9.8), 1.02, 0.40)


def mixer():
    m = Model("mixer")
    truck_cab(m, 2.7, "truck_blue"); chassis(m, 6.6, -0.3); m.box(-2.9, 0, 0.9, 0.3, 1.5, 1.5, "machine_dark", 0.03); m.box(1.2, 0, 0.9, 0.35, 1.5, 0.9, "machine_dark", 0.03); m.done()
    lorry_axles("mixer_w", (2.6, -1.5, -2.5))
    m = Model("mixer_drum", (-0.9, 0, 2.05))
    m.lathe(0, 0, 0, [(0.5, -2.05), (0.62, -1.9), (0.95, -1.0), (1.18, -0.1), (1.18, 0.6), (0.85, 1.55), (0.4, 1.7)], "panel#F0F0EC", 24)
    m.parts[-1].matrix_world = Euler((0, math.radians(78), 0)).to_matrix().to_4x4()
    for k in range(3):
        a = k * 2.094
        for j in range(12):
            t0, t1 = j / 12, (j + 1) / 12
            R = lambda t: 0.72 + 0.5 * math.sin(min(1, t * 1.15) * math.pi * 0.86)
            p = lambda t: Euler((0, math.radians(78), 0)).to_matrix() @ Vector((math.cos(a + t * 3) * R(t), math.sin(a + t * 3) * R(t), -1.75 + t * 3.1))
            m.bar(p(t0), p(t1), 0.10, "truck_red", 0.03)
    m.done()


# ------------------------------------------------------------------ the tram: three sections, 1 px of the map = 8/38 m
def tram():
    K = 8.0 / 38.0
    W, H = 2.36, 3.05
    for name, L, nose in (("tram_a", 27 * K, 1), ("tram_b", 21 * K, 0), ("tram_c", 27 * K, -1)):
        m = Model(name)
        f, b = L / 2, -L / 2
        n = 0.95
        side = [(b, 0.28), (f, 0.28), (f, H - 0.12), (f - 0.12, H), (b + 0.12, H), (b, H - 0.12)]
        if nose == 1:
            side = [(b, 0.28), (f - 0.10, 0.28), (f, 0.62), (f - 0.06, 1.05), (f - 0.62, H - 0.42), (f - 1.05, H), (b + 0.05, H), (b, H - 0.05)]
        elif nose == -1:
            side = [(b + 0.10, 0.28), (f, 0.28), (f, H - 0.05), (f - 0.05, H), (b + 1.05, H), (b + 0.62, H - 0.42), (b + 0.06, 1.05), (b, 0.62)]
        m.poly(side, "tram_paint", 0.10, W, "y", -W / 2, 3)
        x0, x1 = (b + 0.18, f - 1.15) if nose == 1 else ((b + 1.15, f - 0.18) if nose == -1 else (b + 0.18, f - 0.18))
        for s in (1, -1):
            y = s * (W / 2 + 0.004)
            m.box((x0 + x1) / 2, y, 1.18, x1 - x0, 0.03, 1.22, GLASS, 0.0)
            m.box((x0 + x1) / 2, y, 0.62, x1 - x0, 0.022, 0.30, "tram_cream"); m.box((b + f) / 2, s * (W / 2 - 0.03), 0.18, L * 0.8, 0.08, 0.3, TRIM)
            k = 1
            while x0 + k * 1.15 < x1 - 0.3:
                m.box(x0 + k * 1.15, y + s * 0.008, 1.16, 0.07, 0.03, 1.26, "tram_paint"); k += 1
            dx = (x0 + x1) / 2
            m.box(dx, y + s * 0.012, 0.36, 1.25, 0.03, 2.05, GLASS); m.box(dx, y + s * 0.02, 0.36, 0.05, 0.035, 2.05, TRIM)
        if nose:
            a = Vector((nose * (L / 2 - 0.06), 0, 1.05)); c = Vector((nose * (L / 2 - 0.62), 0, H - 0.42)); q = Vector((nose * 0.014, 0, 0.005))
            lo, hi = a.lerp(c, 0.10) + q, a.lerp(c, 0.98) + q
            m.mesh([(lo.x, -W * 0.44, lo.z), (lo.x, W * 0.44, lo.z), (hi.x, W * 0.42, hi.z), (hi.x, -W * 0.42, hi.z)], [(0, 1, 2, 3)], GLASS)
            for s in (1, -1):
                m.box(nose * (L / 2 - 0.05), s * W * 0.33, 0.66, 0.12, 0.42, 0.16, "lamp_white" if nose > 0 else "lamp_red", 0.04, 2)
            m.box(nose * (L / 2 - 0.05), 0, 0.30, 0.12, W * 0.8, 0.22, TRIM, 0.04)
        for e in (1, -1):
            if (e == 1 and nose != 1) or (e == -1 and nose != -1):
                m.box(e * (L / 2 + 0.12), 0, 0.45, 0.26, W * 0.86, H - 0.65, "bellows", 0.02)
        m.box(0, 0, H, L * 0.45, W * 0.62, 0.22, "panel#D8DCE0", 0.05, 2); m.box(-L * 0.12, 0, H + 0.22, 0.7, W * 0.4, 0.05, TRIM)
        m.done()
        wm = Model(name + "_w")
        for x in ((-L * 0.25, L * 0.2) if nose == 0 else (nose * -L * 0.22, nose * L * 0.14)):
            for s in (1, -1):
                wm.cyl(x, s * 0.78, 0.30, 0.30, 0.12, "steel", "y", 18)
        wm.done()
    m = Model("pantograph")
    for s in (1, -1):
        m.bar((0.55, s * 0.45, 0.0), (-0.45, s * 0.35, 0.62), 0.045, TRIM, round_=True); m.bar((-0.45, s * 0.35, 0.62), (0.35, s * 0.28, 1.25), 0.035, TRIM, round_=True)
    m.box(0.35, 0, 1.25, 0.22, 1.5, 0.05, "steel", 0.01); m.done()


if __name__ == "__main__":
    clear()
    car("sedan", 4.5, 1.82, 0.93, 0.98, 1.44, 0.80, 0.98, 0.42, -0.78, -1.48, 1.00, 2.72)
    car("hatch", 3.95, 1.76, 0.96, 1.02, 1.50, 0.82, 1.02, 0.52, -1.35, -1.78, 1.06, 2.52)
    car("suv", 4.6, 1.90, 1.12, 1.18, 1.74, 0.98, 1.05, 0.55, -1.70, -2.05, 1.20, 2.72, 0.38, 0.30, 0.80, rack=True)
    car("sport", 4.4, 1.90, 0.80, 0.86, 1.24, 0.64, 0.80, 0.12, -0.72, -1.62, 0.92, 2.60, 0.34, 0.14, 0.72, spoiler=True, two=1)
    car("police", 4.6, 1.86, 0.95, 1.00, 1.48, 0.82, 1.00, 0.44, -0.80, -1.52, 1.02, 2.78, bars=True)
    pickup("pickup"); pickup("workcar", True)
    van("van", 4.9, 1.96, 2.15); van("ambulance", 5.6, 2.08, 2.55, amb=True)
    flatbed(); crane(); dozer(); paver(); roller(); excavator(); lowloader(); mixer(); tram()
    export("vehicles.glb")
