"""Street furniture, people, building-site things.   blender -b -P tools/art3d/props.py"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
from buildings import B, icon, boat, cards


def rings(m, secs, material, seg=10, sub=1, caps=True):
    """A body from rings [(x, y, z, rx, ry), ...] rounded with SUBDIVISION SURFACES: few points, a smooth skin."""
    vs, fs = [], []
    for x, y, z, rx, ry in secs:
        for k in range(seg):
            a = 2 * math.pi * k / seg; vs.append((x + math.cos(a) * rx, y + math.sin(a) * ry, z))
    for i in range(len(secs) - 1):
        for k in range(seg):
            j = (k + 1) % seg; fs.append((i * seg + k, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k))
    if caps:
        for i in (0, len(secs) - 1):
            x, y, z, _, _ = secs[i]; vs.append((x, y, z)); c = len(vs) - 1
            for k in range(seg):
                fs.append((i * seg + k, i * seg + (k + 1) % seg, c))
    return m.mesh(vs, fs, material, sub=sub, smooth=180)


def person(k, shirt, trousers, hair, skin, helmet=False, long_hair=False):
    """Body and head; arms and legs are single bones ("limb_...") that inverse kinematics puts in place."""
    b = B(f"person_{k}"); sh = shirt.replace("flat", "cloth"); tr = trousers.replace("flat", "cloth"); sk = skin.replace("flat", "skin")
    rings(b, [(0, 0, 0.80, 0.10, 0.14), (0, 0, 0.86, 0.125, 0.175), (0, 0, 0.98, 0.12, 0.165)], tr)
    rings(b, [(0, 0, 0.93, 0.125, 0.17), (0, 0, 1.02, 0.115, 0.155), (0.008, 0, 1.16, 0.125, 0.175), (0.012, 0, 1.31, 0.13, 0.205), (0, 0, 1.40, 0.10, 0.185), (-0.004, 0, 1.445, 0.06, 0.085)], sh)
    rings(b, [(0, 0, 1.41, 0.05, 0.052), (0.004, 0, 1.52, 0.046, 0.048)], sk, 8, 1, False)
    rings(b, [(0.018, 0, 1.49, 0.045, 0.045), (0.016, 0, 1.525, 0.088, 0.066), (0.008, 0, 1.60, 0.108, 0.082), (0.0, 0, 1.68, 0.108, 0.086), (-0.006, 0, 1.745, 0.066, 0.058)], sk, 10, 1)
    b.ball(0.118, 0, 1.592, 0.018, sk, sz=1.5, sub=1)
    for s in (1, -1):
        b.ball(0.0, s * 0.086, 1.605, 0.022, sk, sy=0.5, sz=1.4, sub=1); b.ball(0.100, s * 0.034, 1.628, 0.0125, "trim", sub=1)
    if helmet:
        b.lathe(0, 0, 1.665, [(0.165, 0), (0.135, 0.02), (0.125, 0.08), (0.075, 0.125), (0.02, 0.14)], "machine", 16)
        for z in (0.99, 1.20):
            b.lathe(0, 0, z, [(0.150 if z < 1.1 else 0.142, 0), (0.150 if z < 1.1 else 0.142, 0.05)], "glow#C8F020", 14)
    else:
        rings(b, [(-0.030, 0, 1.585, 0.085, 0.090), (-0.022, 0, 1.66, 0.105, 0.097), (-0.004, 0, 1.715, 0.108, 0.094), (-0.008, 0, 1.765, 0.068, 0.062)], hair, 10, 1)
        if long_hair:
            rings(b, [(-0.075, 0, 1.42, 0.03, 0.07), (-0.075, 0, 1.52, 0.045, 0.092), (-0.05, 0, 1.66, 0.06, 0.092)], hair, 10, 1)
    b.done()


def limbs():
    """One metre long, hanging from the joint at the origin; all people share them (the colour comes with every copy)."""
    def bone(n, r):
        m = B("limb_" + n); rings(m, [(0, 0, -z, a, b) for z, a, b in r], "limb", 8, 1); m.done()
    bone("thigh", [(-0.06, 0.05, 0.05), (0.0, 0.086, 0.080), (0.45, 0.078, 0.070), (0.92, 0.056, 0.055), (1.05, 0.045, 0.045)])
    bone("shin", [(-0.05, 0.045, 0.045), (0.0, 0.058, 0.056), (0.30, 0.066, 0.058), (0.80, 0.056, 0.052), (1.0, 0.060, 0.056)])
    bone("upper", [(-0.10, 0.03, 0.03), (0.0, 0.060, 0.056), (0.5, 0.050, 0.047), (0.95, 0.043, 0.041), (1.06, 0.03, 0.03)])
    bone("fore", [(-0.06, 0.028, 0.028), (0.0, 0.042, 0.040), (0.35, 0.044, 0.040), (0.95, 0.030, 0.027), (1.04, 0.022, 0.02)])
    m = B("limb_hand"); rings(m, [(0, 0, 0.02, 0.026, 0.018), (0.004, 0, -0.03, 0.036, 0.018), (0.010, 0, -0.08, 0.034, 0.016), (0.022, 0, -0.125, 0.022, 0.012)], "limb", 8, 1); m.bar((0.02, 0, -0.02), (0.055, 0, -0.065), 0.018, "limb", round_=True, seg=6); m.done()
    m = B("limb_shoe"); m.box(0.045, 0, -0.075, 0.26, 0.095, 0.035, "limb", 0.015, 2); rings(m, [(0.045, 0, -0.045, 0.125, 0.046), (0.030, 0, -0.005, 0.105, 0.044), (-0.02, 0, 0.045, 0.055, 0.042)], "limb", 10, 1); m.done()
    m = B("limb_paw"); rings(m, [(0, 0, 0.04, 0.02, 0.02), (0, 0, 0, 0.034, 0.026), (0, 0, -0.5, 0.024, 0.02), (0, 0, -0.96, 0.018, 0.016), (0.015, 0, -1.0, 0.03, 0.022)], "limb", 8, 1); m.done()


# ------------------------------------------------------------------ feathers: every bird is groomed with single feathers
def feather(vs, fs, uv, co, root, tip, up, width, col, bend=0.12):
    """A narrow curved strip from root to tip; the shader draws shaft and barbs on it."""
    root, tip, up = Vector(root), Vector(tip), Vector(up).normalized()
    d = tip - root; side = d.cross(up).normalized(); n = side.cross(d).normalized(); b = len(vs); L = d.length
    seed = (b * 0.6180339) % 1.0
    for q in range(4):
        t = q / 3.0; mid = root + d * t - n * (bend * L * t * t)
        for s in (-1, 1):
            vs.append(mid + side * (s * width / 2) + n * (0.0 if s < 0 else width * 0.08)); uv.append(((s + 1) / 2, t)); co.append((*col, seed))
        if q:
            fs.append((b + q * 2 - 2, b + q * 2 - 1, b + q * 2 + 1, b + q * 2))


def plumage(m, vs, fs, uv, co, gloss=False):
    me = bpy.data.meshes.new("p"); me.from_pydata([tuple(v) for v in vs], [], fs); me.materials.append(mat("feather_gloss" if gloss else "feather"))
    me.uv_layers.new(name="uv"); me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    u = me.uv_layers[0]; ca = me.color_attributes[0]           # (looked up again: a new layer moves the ones before it in memory)
    for p in me.polygons:
        p.use_smooth = True
        for li in p.loop_indices:
            k = me.loops[li].vertex_index; u.data[li].uv = uv[k]; ca.data[li].color = co[k]
    ob = bpy.data.objects.new("p", me); ob["cards"] = 1; ob.matrix_world = m.m.copy(); m.parts.append(ob)


def coat(sec, rows, around, L, W, colour, gloss=None):
    """Covers a body with feathers that lie on each other like roof tiles. sec(t) -> (x, z, radius y, radius z), t from tail to head."""
    a = ([], [], [], []); g = ([], [], [], [])
    for i in range(rows):
        t = 1 - i / (rows - 1)
        x, z, ry, rz = sec(t); x0, z0, _, _ = sec(max(t - 0.16, 0.0))
        k = max(5, int(around * (ry + 0.02) / 0.12))
        for q in range(k):
            w = 2 * math.pi * (q + 0.5 * (i % 2)) / k
            no = Vector((0, math.sin(w), math.cos(w))); p = Vector((x, math.sin(w) * ry, z + math.cos(w) * rz))
            back = Vector((x0 - x, 0, z0 - z)).normalized() if x0 != x else Vector((-1, 0, 0))
            out = a if not gloss or not gloss(t) else g
            feather(*out, p - no * 0.004, p + back * L + no * (0.10 * L), no, W, colour(t, math.cos(w), i * 31 + q), 0.10)
    return a, g


def wing_part(m, x0, y0, y1, n, long_, col, tipcol, sweep, cover, s=1):
    """Flight feathers side by side along the arm of the wing, and two rows of shorter ones over their roots. y: outwards."""
    out = ([], [], [], [])
    for q in range(n):
        f = q / max(n - 1, 1); y = y0 + (y1 - y0) * f
        L = long_ * (1.0 - 0.10 * f); a = sweep[0] + (sweep[1] - sweep[0]) * f
        root = Vector((x0 - 0.02 * f, s * y, 0.002 * q)); tip = root + Vector((-math.cos(a) * L, s * math.sin(a) * L, 0))
        c = [col[i] * (1 - f) + tipcol[i] * f for i in range(3)]
        feather(*out, root, tip, (0, 0, 1), (y1 - y0) / n * 1.9 + 0.012, c, 0.07)
    for r in range(cover):
        for q in range(n + 1):
            f = q / n; y = y0 + (y1 - y0) * f; root = Vector((x0 + 0.035 - 0.02 * r, s * y, 0.012 + 0.006 * r)); L = long_ * (0.36 - 0.07 * r)
            feather(*out, root, root + Vector((-L, s * 0.02, -0.006)), (0, 0, 1), (y1 - y0) / n * 1.8 + 0.01, [min(1, v * (1.08 + 0.06 * r)) for v in col], 0.10)
    plumage(m, *out)
    m.bar((x0 + 0.03, s * y0, 0.022), (x0 + 0.018, s * y1, 0.010), 0.028, "flat#" + "".join("%02X" % int(min(1, max(0, v)) ** (1 / 2.2) * 255) for v in col), round_=True, seg=6)


def birds():
    r = random.Random(4)
    vary = lambda c, k, a=0.06: [max(0.01, v * (1 + a * math.sin(k * 12.9898))) for v in c]
    # flying: gull-like, white with grey wings and black tips
    m = B("bird")
    prof = [(0.0, -0.26, 0.0, 0.02, 0.018), (0.3, -0.12, -0.004, 0.075, 0.06), (0.6, 0.06, -0.006, 0.088, 0.078), (0.82, 0.20, 0.012, 0.055, 0.055), (0.92, 0.27, 0.030, 0.050, 0.050), (1.0, 0.335, 0.030, 0.018, 0.018)]
    def along(p):
        def f(t):
            for a, b in zip(p, p[1:]):
                if t <= b[0]:
                    u = (t - a[0]) / (b[0] - a[0]); return tuple(a[i] + (b[i] - a[i]) * u for i in range(1, 5))
            return p[-1][1:]
        return f
    def core(m, p, c):
        vs = []; fs = []; n = 8
        for _, x, z, ry, rz in p:
            for k in range(n):
                a = 2 * math.pi * k / n; vs.append((x, math.sin(a) * ry * 0.96, z + math.cos(a) * rz * 0.96))
        for i in range(len(p) - 1):
            for k in range(n):
                j = (k + 1) % n; fs.append((i * n + k, i * n + j, (i + 1) * n + j, (i + 1) * n + k))
        fs.append(tuple(range(n))); fs.append(tuple((len(p) - 1) * n + k for k in range(n)))
        m.mesh(vs, fs, c, sub=1, smooth=180)
    core(m, prof, "flat#E8E8EA")
    a, _ = coat(along(prof), 10, 11, 0.085, 0.055, lambda t, up, k: vary([0.80, 0.81, 0.83] if up < 0.3 or t > 0.8 else [0.60, 0.64, 0.69], k)); plumage(m, *a)
    tail = ([], [], [], [])
    for q in range(9):
        w = (q - 4) * 0.13; feather(*tail, (-0.22, w * 0.05, 0), (-0.22 - math.cos(w) * 0.22, math.sin(w) * 0.24, -0.01 + 0.002 * abs(q - 4)), (0, 0, 1), 0.055, [0.82, 0.83, 0.85], 0.04)
    plumage(m, *tail)
    m.bar((0.325, 0, 0.030), (0.40, 0, 0.018), 0.022, "flat#F0A020", round_=True, seg=6)
    for s in (1, -1):
        m.ball(0.295, s * 0.043, 0.046, 0.009, "trim", sub=1)
    m.done()
    for s, e in ((1, "_l"), (-1, "_r")):
        m = B("wing" + e); wing_part(m, 0.10, 0.03, 0.36, 9, 0.22, [0.58, 0.62, 0.67], [0.58, 0.62, 0.67], (0.02, 0.12), 2, s); m.done()
        m = B("wing_tip" + e); wing_part(m, 0.08, 0.0, 0.26, 9, 0.30, [0.56, 0.60, 0.65], [0.03, 0.03, 0.035], (0.12, 1.25), 2, s); m.done()
    # on the ground: a pigeon with folded wings, legs and a neck that shimmers; the head nods on its own
    P = [(0.0, -0.15, 0.115, 0.016, 0.014), (0.25, -0.075, 0.135, 0.050, 0.044), (0.6, 0.015, 0.155, 0.064, 0.062), (0.85, 0.075, 0.182, 0.046, 0.048), (1.0, 0.10, 0.205, 0.032, 0.034)]
    m = B("pigeon"); core(m, P, "flat#6A7078")
    a, g = coat(along(P), 10, 12, 0.055, 0.034, lambda t, up, k: vary([0.20, 0.23, 0.28] if up < 0.2 else [0.27, 0.30, 0.35], k, 0.10), lambda t: t > 0.86); plumage(m, *a); plumage(m, *g, gloss=True)
    for s in (1, -1):                                  # folded wings: long feathers along the flank, two dark bars
        w = ([], [], [], [])
        for row in range(5):
            for q in range(5):
                x = 0.055 - row * 0.036; z = 0.178 - q * 0.016 - row * 0.004; y = s * (0.052 + 0.012 * math.sin(q * 0.8) - row * 0.004)
                feather(*w, (x, y, z), (x - 0.095 - row * 0.012, y * 0.72, z - 0.018), (0, s, 0.35), 0.026, [0.05, 0.055, 0.065] if row in (2, 4) else [0.33, 0.36, 0.41], 0.06)
        plumage(m, *w); m.bar((0.0, s * 0.022, 0.10), (0.008, s * 0.024, 0.012), 0.010, "flat#C0483C", round_=True, seg=5)
        for q in (-0.5, 0, 0.5):
            m.bar((0.006, s * 0.024, 0.008), (0.036, s * 0.024 + q * 0.024, 0.004), 0.006, "flat#C0483C", seg=4)
    tail = ([], [], [], [])
    for q in range(7):
        w = (q - 3) * 0.10; feather(*tail, (-0.12, w * 0.05, 0.122), (-0.12 - math.cos(w) * 0.13, math.sin(w) * 0.13, 0.098), (0, 0, 1), 0.030, [0.20, 0.22, 0.26], 0.03)
    plumage(m, *tail); m.done()
    def head(n, c, gl, bill, size, coln):
        m = B(n); H = [(0.0, -0.028, -0.030, 0.030, 0.030), (0.4, -0.004, 0.012, 0.026, 0.028), (0.75, 0.018, 0.040, 0.026, 0.025), (1.0, 0.042, 0.038, 0.010, 0.010)]
        H = [(t, x * size, z * size, a * size, b * size) for t, x, z, a, b in H]; core(m, H, c)
        a, g = coat(along(H), 9, 26, 0.026 * size, 0.018 * size, lambda t, up, k: vary(coln, k, 0.08), gl); plumage(m, *a)
        if g[0]:
            plumage(m, *g, gloss=True)
        bill(m)
        for s in (1, -1):
            m.ball(0.022 * size, s * 0.0235 * size, 0.045 * size, 0.0055 * size, "glow#E07020" if n == "pigeon_head" else "trim", sub=1)
        m.done()
    head("pigeon_head", "flat#5A6068", lambda t: t < 0.45, lambda m: m.bar((0.046, 0, 0.036), (0.070, 0, 0.026), 0.009, "trim", round_=True, seg=5), 1.0, [0.17, 0.19, 0.24])
    # on the water: a drake and a duck (dark green head / all brown)
    for n, body, flank, hd in (("duck_a", [0.24, 0.17, 0.12], [0.52, 0.51, 0.49], None), ("duck_b", [0.26, 0.17, 0.09], [0.33, 0.23, 0.13], [0.27, 0.18, 0.10])):
        P = [(0.0, -0.27, 0.10, 0.02, 0.014), (0.2, -0.18, 0.055, 0.080, 0.055), (0.5, -0.02, 0.045, 0.115, 0.085), (0.8, 0.14, 0.055, 0.085, 0.080), (1.0, 0.20, 0.105, 0.040, 0.045)]
        m = B(n); core(m, P, "flat#8A7A68")
        a, _ = coat(along(P), 11, 13, 0.085, 0.052, lambda t, up, k: vary(body if up > 0.45 or t > 0.78 else flank, k, 0.12)); plumage(m, *a)
        for s in (1, -1):
            w = ([], [], [], [])
            for row in range(5):
                for q in range(4):
                    x = 0.08 - row * 0.055; z = 0.120 - q * 0.022; y = s * (0.078 + 0.010 * q)
                    feather(*w, (x, y, z), (x - 0.15, y * 0.72, z + 0.004), (0, s, 0.6), 0.042, [0.04, 0.10, 0.42] if (row == 3 and q > 1) else vary(body if hd else [0.36, 0.33, 0.30], row * 7 + q, 0.15), 0.05)
            plumage(m, *w)
        tail = ([], [], [], [])
        for q in range(7):
            w = (q - 3) * 0.14; feather(*tail, (-0.22, w * 0.05, 0.095), (-0.22 - math.cos(w) * 0.13, math.sin(w) * 0.13, 0.135), (0, 0, 1), 0.040, [0.75, 0.74, 0.72] if not hd else body, -0.05)
        plumage(m, *tail); m.done()
        def bill(m, c="flat#D8A828" if not hd else "flat#B07030"):
            m.box(0.105, 0, 0.052, 0.085, 0.036, 0.014, c, 0.005, 1)
        head(n + "_head", "flat#24402E" if not hd else "flat#7A5A3A", (lambda t: t > 0.12) if not hd else None, bill, 1.7, hd or [0.7, 0.7, 0.68])


def dog():
    c = "fur#A8743E"; d = "fur#6E4826"; m = B("dog")
    def tube(p, mt, seg=8):
        vs, fs = [], []
        for x, z, ry, rz in p:
            for k in range(seg):
                a = 2 * math.pi * k / seg; vs.append((x, math.sin(a) * ry, z + math.cos(a) * rz))
        for i in range(len(p) - 1):
            for k in range(seg):
                j = (k + 1) % seg; fs.append((i * seg + k, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k))
        fs.append(tuple(range(seg))); fs.append(tuple((len(p) - 1) * seg + k for k in range(seg)))
        m.mesh(vs, fs, mt, sub=1, smooth=180)
    tube([(-0.29, 0.37, 0.05, 0.055), (-0.22, 0.365, 0.088, 0.092), (-0.05, 0.365, 0.082, 0.085), (0.12, 0.355, 0.100, 0.115), (0.22, 0.39, 0.085, 0.10), (0.29, 0.47, 0.058, 0.062), (0.33, 0.52, 0.052, 0.055)], c)
    tube([(0.27, 0.535, 0.045, 0.045), (0.34, 0.55, 0.066, 0.062), (0.42, 0.54, 0.054, 0.050), (0.47, 0.522, 0.034, 0.032), (0.55, 0.515, 0.026, 0.026)], c)
    m.ball(0.555, 0, 0.525, 0.017, "trim", sub=1); tube([(-0.27, 0.40, 0.030, 0.030), (-0.36, 0.47, 0.024, 0.026), (-0.43, 0.56, 0.020, 0.022), (-0.45, 0.63, 0.010, 0.012)], d)
    for s in (1, -1):
        m.ball(0.425, s * 0.040, 0.560, 0.010, "trim", sub=1); m.ball(0.325, s * 0.066, 0.545, 0.045, d, sx=0.7, sy=0.28, sz=1.25)
    m.at_(0.255, 0, 0.435, 0, 38, 0); m.lathe(0, 0, 0, [(0.076, -0.012), (0.080, 0), (0.076, 0.012)], "satin#C8202A", 14); m.at_(); m.done()


def main():
    clear()
    looks = [("#D8403C", "#2A3650", "#2A1C14", "#D8A480"), ("#3E78D0", "#4A4A52", "#5A3A20", "#B07850"), ("#F0B830", "#38445A", "#1A1614", "#8A5A3C"), ("#48A068", "#6A5A48", "#8A6030", "#E8BC98"), ("#9A5AC0", "#22262E", "#C8A050", "#D8A480"), ("#F2F2EE", "#3A5A88", "#241A14", "#6A4430")]
    for k, (a, b, c, d) in enumerate(looks):
        person(k, "flat" + a, "flat" + b, "flat" + c, "flat" + d, long_hair=k in (2, 4))
    limbs(); birds(); dog()
    person("w", "cone", "flat#2A3A5A", "flat#2A1C14", "flat#D8A480", True)
    m = B("boat"); boat(m, 1.0); m.done()
    # --- street
    m = B("lamp"); m.cyl(0, 0, 0, 0.13, 0.35, "trim", seg=10, r2=0.09); m.cyl(0, 0, 0.3, 0.055, 4.2, "trim", seg=8, r2=0.04); m.bar((0, 0, 4.45), (0, -0.95, 4.72), 0.055, "trim", round_=True); m.box(0, -1.15, 4.66, 0.24, 0.62, 0.09, "trim", 0.03, 2); m.box(0, -1.17, 4.645, 0.17, 0.48, 0.02, "nightlamp"); m.done()
    m = B("lamp_old"); m.lathe(0, 0, 0, [(0.17, 0), (0.15, 0.2), (0.07, 0.35), (0.05, 0.6), (0.045, 2.8), (0.08, 2.86), (0.05, 2.95)], "trim", 10); m.lathe(0, 0, 2.95, [(0.10, 0), (0.17, 0.38)], "nightlamp", 6, 1); m.lathe(0, 0, 3.33, [(0.22, 0), (0.05, 0.2), (0.02, 0.32)], "trim", 6, 1); m.done()
    m = B("bench")
    for s in (1, -1):
        m.box(s * 0.65, 0, 0, 0.07, 0.42, 0.42, "trim"); m.bar((s * 0.65, 0.18, 0.4), (s * 0.65, 0.28, 0.85), 0.05, "trim")
    for q in range(4):
        m.box(0, -0.18 + q * 0.11, 0.42, 1.6, 0.09, 0.04, "wood#B07A48")
    for q in range(3):
        m.box(0, 0.21 + q * 0.03, 0.53 + q * 0.12, 1.6, 0.03, 0.09, "wood#B07A48")
    m.done()
    m = B("bin"); m.cyl(0, 0, 0, 0.21, 0.72, "satin#2E5A44", seg=14); m.cyl(0, 0, 0.72, 0.24, 0.06, "trim", seg=14); m.done()
    m = B("hydrant"); m.cyl(0, 0, 0, 0.14, 0.55, "signal_red", seg=10); m.ball(0, 0, 0.56, 0.14, "signal_red", sub=1); m.cyl(0, 0, 0.38, 0.07, 0.42, "signal_red", "y", 8); m.done()
    m = B("mailbox"); m.box(0, 0, 0, 0.09, 0.09, 0.7, "trim"); m.box(0, 0, 0.65, 0.42, 0.35, 0.55, "machine", 0.08, 2); m.done()
    # traffic light: the pole and the three lamps apart (they are switched)
    m = B("signal"); m.cyl(0, 0, 0, 0.11, 0.3, "trim", seg=10); m.cyl(0, 0, 0, 0.055, 3.0, "trim", seg=8); m.box(0, 0, 2.25, 0.30, 0.24, 1.02, "trim", 0.05, 2)
    for q in range(3):
        m.box(0, -0.18, 2.52 + q * 0.31, 0.24, 0.16, 0.03, "trim")
    m.done()
    for n, c, q in (("sig_r", "glow#FF1E10", 2), ("sig_y", "glow#FFB010", 1), ("sig_g", "glow#20F060", 0)):
        m = B(n, (0, 0, 0)); m.cyl(0, -0.13, 2.41 + q * 0.31, 0.10, 0.03, c, "y", 14); m.done()
    m = B("speedcam"); m.cyl(0, 0, 0, 0.16, 0.12, "concrete#C8C8C4", seg=12); m.cyl(0, 0, 0.1, 0.07, 2.3, "satin#C8CCD0", seg=10); m.box(0, 0, 2.3, 0.5, 0.46, 0.72, "machine", 0.06, 2); m.box(0.26, 0, 2.38, 0.02, 0.36, 0.55, "trim"); m.cyl(0.28, 0, 2.78, 0.12, 0.05, "glass", "x", 14); m.box(0.28, 0, 2.44, 0.02, 0.3, 0.14, "satin#F0F4FF"); m.box(0, 0, 3.02, 0.56, 0.5, 0.05, "trim", 0.02); m.done()
    m = B("sign_stop"); m.cyl(0, 0, 0, 0.04, 2.0, "satin#C8CCD0", seg=8); m.cyl(0, -0.04, 2.2, 0.34, 0.03, "signal_red", "y", 8); m.box(0, -0.06, 2.14, 0.42, 0.01, 0.12, "satin#FFFFFF"); m.done()
    m = B("sign_oneway"); m.cyl(0, 0, 0, 0.04, 2.0, "satin#C8CCD0", seg=8); m.box(0, -0.04, 2.0, 0.62, 0.03, 0.62, "signal_blue", 0.03); m.poly([(-0.2, 2.25), (0.05, 2.25), (0.05, 2.14), (0.25, 2.31), (0.05, 2.48), (0.05, 2.37), (-0.2, 2.37)], "satin#FFFFFF", 0, 0.01, "y", -0.07); m.done()
    m = B("cone"); m.box(0, 0, 0, 0.36, 0.36, 0.04, "trim", 0.01); m.cyl(0, 0, 0.04, 0.13, 0.55, "cone", seg=12, r2=0.03); m.cyl(0, 0, 0.26, 0.10, 0.13, "satin#FFFFFF", seg=12, r2=0.072); m.done()
    m = B("barrier")
    for s in (1, -1):
        m.box(s * 0.75, 0, 0, 0.08, 0.5, 0.06, "trim"); m.box(s * 0.75, 0, 0, 0.06, 0.06, 1.0, "satin#D8D8D8")
    for z in (0.45, 0.78):
        for q in range(8):
            m.box(-0.79 + q * 0.226, 0, z, 0.228, 0.04, 0.2, "signal_red" if q % 2 else "satin#FFFFFF")
    for s in (1, -1):
        m.ball(s * 0.75, 0, 1.08, 0.08, "beacon_a", sub=1)
    m.done()
    m = B("fence_panel")          # 2 m of site fence
    for s in (1, -1):
        m.box(s * 0.98, 0, 0, 0.05, 0.05, 1.9, "satin#C8CCD0"); m.box(s * 0.98, 0, 0, 0.18, 0.6, 0.12, "concrete#C8C6C0", 0.02)
    m.box(0, 0, 1.86, 2.0, 0.04, 0.04, "satin#C8CCD0"); m.box(0, 0, 0.15, 2.0, 0.04, 0.04, "satin#C8CCD0")
    for q in range(12):
        m.box(-0.92 + q * 0.167, 0, 0.15, 0.018, 0.018, 1.72, "satin#B8BCC0")
    for q in range(5):
        m.box(0, 0, 0.45 + q * 0.32, 1.95, 0.015, 0.018, "satin#B8BCC0")
    m.done()
    # --- tram
    m = B("tram_mast"); m.cyl(0, 0, 0, 0.16, 0.2, "concrete#B8B6B0", seg=10); m.cyl(0, 0, 0, 0.075, 5.6, "satin#3E5A4C", seg=10, r2=0.05); m.bar((0, 0, 5.35), (0, -2.15, 5.35), 0.06, "satin#3E5A4C", round_=True); m.bar((0, 0, 4.7), (0, -1.5, 5.32), 0.04, "satin#3E5A4C", round_=True); m.cyl(0, -2.0, 5.13, 0.03, 0.22, "trim", seg=6); m.done()
    m = B("platform")             # along x, 7.6 m
    m.box(0, 0, 0, 7.7, 1.55, 0.28, "concrete#D0CEC8", 0.03); m.box(0, 0, 0.28, 7.6, 1.45, 0.02, "paving#FFFFFF"); m.box(0, -0.68, 0.295, 7.6, 0.14, 0.012, "machine"); m.done()
    m = B("shelter")
    for x in (-1.5, 1.5):
        m.box(x, 0.45, 0, 0.09, 0.09, 2.45, "trim")
        m.bar((x, 0.45, 2.42), (x, -0.55, 2.62), 0.08, "trim")
    m.box(0, -0.05, 2.5, 3.5, 1.4, 0.08, "satin#D23A3A", 0.02, rot=(-8, 0, 0)); m.box(0, 0.47, 0.35, 2.9, 0.03, 1.8, "clear"); m.box(-1.5, 0.05, 0.35, 0.03, 0.75, 1.8, "clear"); m.box(0, 0.25, 0.42, 2.2, 0.36, 0.05, "wood#B07A48"); m.box(0.9, 0.25, 0, 0.05, 0.3, 0.42, "trim"); m.box(-0.9, 0.25, 0, 0.05, 0.3, 0.42, "trim"); m.box(1.5, 0.05, 0.5, 0.06, 0.7, 1.5, "screen"); m.done()
    m = B("stop_sign"); m.cyl(0, 0, 0, 0.05, 3.0, "satin#C8CCD0", seg=8); m.cyl(0, 0, 3.0, 0.42, 0.08, "signal_blue", "y", 20); m.box(0, 0, 2.86, 0.4, 0.10, 0.24, "satin#FFFFFF", 0.04); m.box(0, 0, 2.18, 0.7, 0.05, 0.42, "satin#FFFFFF"); m.done()
    m = B("crossing_light"); m.cyl(0, 0, 0, 0.055, 2.5, "satin#E8E8E8", seg=8); m.box(0, 0, 2.05, 0.3, 0.12, 0.62, "trim", 0.05, 2); m.box(0, 0, 2.95, 1.0, 0.03, 0.12, "satin#FFFFFF", rot=(0, 32, 0)); m.box(0, 0, 2.95, 1.0, 0.03, 0.12, "satin#FFFFFF", rot=(0, -32, 0)); m.done()
    # --- roundabout island: r 1.6 m
    m = B("island"); m.lathe(0, 0, 0, [(1.72, 0), (1.72, 0.14), (1.58, 0.17), (1.5, 0.17)], "concrete#E0DCD4", 28); m.lathe(0, 0, 0.1, [(1.52, 0), (1.3, 0.16), (0.7, 0.3), (0.1, 0.34)], "grass#FFFFFF", 24)
    r = random.Random(3)
    cards(m, 0, 0, 1.0, 0.62, 0.62, 0.7, 24, 0.95, "leaf_dark", r)
    for q in range(34):
        a = q * 0.62; d = 1.0 + 0.32 * (q % 2); m.ball(math.cos(a) * d, math.sin(a) * d, 0.36 - 0.07 * (q % 2), 0.085, "flat" + ["#E8385A", "#F2C230", "#FFFFFF"][q % 3], sub=1)
    m.done()
    # --- building site
    for name, w in (("frame2", 14.8), ("frame1", 5.4)):      # steel skeleton of a garage / wooden frame of a house
        d, h, n = (6.6, 5.0, 5) if w > 10 else (4.4, 2.7, 4); cy = 4.1 if w > 10 else 0.35; mt = "satin#A83A24" if w > 10 else "wood#D8AC74"
        for q in range(n):
            x = -w / 2 + 0.15 + (w - 0.3) * q / (n - 1)
            for s in (1, -1):
                c = B(f"{name}_col{q}{'a' if s > 0 else 'b'}"); c.box(x, cy + s * (d / 2 - 0.15), 0.1, 0.24, 0.24, h, mt); c.done()
            c = B(f"{name}_beam{q}"); c.box(x, cy, h - 0.1, 0.2, d, 0.3, mt); c.done()
        c = B(f"{name}_top")
        for s in (1, 0, -1):
            c.box(0, cy + s * (d / 2 - 0.15), h + 0.15, w, 0.18, 0.2, mt)
        c.done()
    m = B("scaffold")            # one field 2 x 1 x 2 m
    for x in (-1, 1):
        for y in (-0.45, 0.45):
            m.cyl(x, y, 0, 0.03, 2.0, "steel", seg=6)
    for y in (-0.45, 0.45):
        for z in (1.0, 1.95):
            m.bar((-1, y, z), (1, y, z), 0.045, "steel", round_=True, seg=6)
    m.bar((-1, -0.45, 0), (1, -0.45, 1.95), 0.04, "steel", round_=True, seg=6); m.box(0, 0, 1.9, 2.0, 0.85, 0.05, "wood#D8B080"); m.done()
    # tower crane: mast piece (2.4 m), slewing part with the jib, trolley
    m = B("tc_mast"); s = 0.6
    for sx in (1, -1):
        for sy in (1, -1):
            m.box(sx * s, sy * s, 0, 0.12, 0.12, 2.4, "machine")
    for k in range(4):
        a, b = [((-s, -s), (s, -s)), ((s, -s), (s, s)), ((s, s), (-s, s)), ((-s, s), (-s, -s))][k]
        m.bar((*a, 0.05), (*b, 1.25), 0.06, "machine"); m.bar((*b, 1.25), (*a, 2.4), 0.06, "machine"); m.bar((*a, 0.05), (*b, 0.05), 0.06, "machine")
    m.done()
    m = B("tc_base"); m.box(0, 0, 0, 3.4, 3.4, 0.5, "concrete#C8C6C0", 0.04)
    m.done()
    m = B("tc_top"); m.cyl(0, 0, 0, 0.8, 0.35, "machine_dark", seg=18); m.box(0.95, -0.95, 0.1, 1.1, 0.95, 1.4, "machine", 0.05, 2); m.box(1.3, -0.95, 0.6, 0.55, 0.99, 0.75, "glass")
    L = 15.0
    for y in (-0.45, 0.45):
        m.bar((-5.0, y, 1.55), (L, y, 1.55), 0.12, "machine")
    m.bar((0.5, 0, 2.5), (L, 0, 2.15), 0.12, "machine"); n = 14
    for k in range(n):
        x = 0.6 + (L - 0.8) * k / n; x2 = 0.6 + (L - 0.8) * (k + 0.5) / n; z = 2.5 - 0.35 * k / n
        for y in (-0.45, 0.45):
            m.bar((x, y, 1.55), (x2, 0, z), 0.05, "machine"); m.bar((x2, 0, z), (x + (L - 0.8) / n, y, 1.55), 0.05, "machine")
        m.bar((x, -0.45, 1.55), (x, 0.45, 1.55), 0.05, "machine")
    m.bar((0, -0.45, 1.5), (0, 0, 5.2), 0.12, "machine"); m.bar((0, 0.45, 1.5), (0, 0, 5.2), 0.12, "machine"); m.bar((0, 0, 5.15), (L * 0.7, 0, 2.3), 0.04, "trim", round_=True); m.bar((0, 0, 5.15), (-4.6, 0, 1.6), 0.04, "trim", round_=True)
    for k in range(3):
        m.box(-3.6 - k * 0.55, 0, 0.7, 0.5, 1.2, 1.5, "concrete#A8A6A0", 0.03)
    m.ball(0, 0, 5.25, 0.12, "beacon_r", sub=1); m.done()
    m = B("pile_dirt"); m._add(lump(1.0, 0.62, 5), "dirt#D8B898", smooth=60); m.done()
    m = B("pile_rubble"); r = random.Random(2)
    m._add(lump(0.95, 0.4, 9), "concrete#A8A098", smooth=60)
    for q in range(26):
        a = r.random() * 6.28; d = math.sqrt(r.random()) * 0.95; s = 0.12 + 0.2 * r.random(); m.box(math.cos(a) * d, math.sin(a) * d, 0.42 * (1 - d * d) - 0.02, s, s * 1.4, s * 0.6, ["concrete#D0CCC4", "brick#F0D8C8", "asphalt#A8A8AC"][q % 3], rot=(r.random() * 70, r.random() * 70, r.random() * 180))
    m.done()
    m = B("pallet_bricks"); m.box(0, 0, 0, 1.2, 0.9, 0.12, "wood#C8A070"); m.box(0, 0, 0.12, 1.1, 0.82, 0.75, "brick#FFFFFF"); m.done()
    m = B("pallet_steel")
    for q in range(7):
        m.box(0, -0.42 + q * 0.14, 0.1 + 0.1 * (q % 2), 3.6, 0.10, 0.12, "steel")
    m.box(-1.2, 0, 0, 0.12, 1.0, 0.1, "wood#C8A070"); m.box(1.2, 0, 0, 0.12, 1.0, 0.1, "wood#C8A070"); m.done()
    m = B("pipes")
    for q, (y, z) in enumerate([(-0.45, 0.2), (0, 0.2), (0.45, 0.2), (-0.22, 0.58), (0.22, 0.58)]):
        m.cyl(0, y, z, 0.21, 2.6, "concrete#C8C6C0", "x", 14)
    m.done()
    m = B("toolbox"); m.box(0, 0, 0, 1.6, 0.9, 1.0, "truck_blue", 0.04); m.box(0, 0, 1.0, 1.64, 0.94, 0.07, "trim"); m.done()
    m = B("portacabin"); m.box(0, 0, 0.15, 4.2, 2.0, 2.3, "metal#E8E8E0", 0.04); m.box(0.9, -1.01, 0.2, 0.8, 0.05, 1.9, "satin#3A5A80"); m.box(-0.7, -1.01, 1.0, 1.4, 0.05, 0.8, "window"); m.box(0, 0, 2.45, 4.3, 2.1, 0.08, "trim"); m.done()
    m = B("beam_load"); m.box(0, 0, 0, 4.4, 0.24, 0.26, "satin#A83A24"); m.bar((-1.5, 0, 0.26), (0, 0, 1.4), 0.03, "trim"); m.bar((1.5, 0, 0.26), (0, 0, 1.4), 0.03, "trim"); m.done()
    m = B("wall_load"); m.box(0, 0, 0, 3.4, 0.2, 2.6, "panel#E8ECF0"); m.bar((-1.3, 0, 2.6), (0, 0, 3.6), 0.03, "trim"); m.bar((1.3, 0, 2.6), (0, 0, 3.6), 0.03, "trim"); m.done()
    m = B("sleeper"); m.box(0, 0, 0, 0.26, 2.2, 0.14, "concrete#C0BCB4", 0.02)
    for s in (1, -1):
        m.box(0, s * 0.72, 0.13, 0.2, 0.26, 0.05, "steel")
    m.done()
    # coin, star, lock, the six service signs (for bubbles that float over a house)
    m = B("coin"); m.cyl(0, 0, 0, 0.5, 0.12, "gold", "y", 28, bevel=0.03); m.cyl(0, 0, 0, 0.36, 0.15, "gold", "y", 28, bevel=0.02); m.done()
    pts = [(math.sin(k * math.pi / 5) * (0.5 if k % 2 == 0 else 0.22), math.cos(k * math.pi / 5) * (0.5 if k % 2 == 0 else 0.22)) for k in range(10)]
    m = B("star"); m.poly(pts, "gold", 0.03, 0.2, "y", -0.1); m.done()
    for t in range(6):
        m = B(f"type_{t}"); icon(m, t, 0, 0, 0, 0.5, "paint", 0.16); m.done()
    # what the workers carry out of an upgraded part
    m = B("crate"); m.box(0, 0, 0, 0.8, 0.8, 0.7, "wood#D8B080", 0.02)
    for s in (1, -1):
        m.box(0, s * 0.41, 0.05, 0.8, 0.03, 0.10, "wood#A87848"); m.box(0, s * 0.41, 0.55, 0.8, 0.03, 0.10, "wood#A87848")
    m.done()
    m = B("ramp_sign"); m.box(0, 0, 0, 0.6, 0.05, 0.4, "machine"); m.done()
    export("props.glb")


def lump(r0, h, seed):
    r = random.Random(seed); bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=14, y_segments=14, size=r0)
    for v in bm.verts:
        d = min(1.0, v.co.length / r0); v.co.z = h * (math.cos(d * math.pi) * 0.5 + 0.5) * (0.85 + 0.3 * r.random()) - 0.03
        if d >= 1.0:
            v.co *= r0 / v.co.length if v.co.length > r0 else 1; v.co.z = -0.05
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.z for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.02)
    return bm


if __name__ == "__main__":
    main()
