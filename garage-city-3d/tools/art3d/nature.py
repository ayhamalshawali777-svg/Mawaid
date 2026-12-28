"""Trees, bushes, flowers, rocks.   blender -b -P tools/art3d/nature.py"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
from buildings import B, cards


def limb(m, pts, r0, r1, mt="bark#FFFFFF", seg=7):
    """A branch through pts that gets thinner."""
    vs, fs = [], []
    n = len(pts)
    for i, p in enumerate(pts):
        p = Vector(p)
        d = (Vector(pts[min(i + 1, n - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
        u = d.cross(Vector((0.3, 1, 0.1))).normalized(); v = d.cross(u)
        r = r0 + (r1 - r0) * i / (n - 1)
        for k in range(seg):
            a = 2 * math.pi * k / seg
            vs.append(p + u * math.cos(a) * r + v * math.sin(a) * r)
    for i in range(n - 1):
        for k in range(seg):
            j = (k + 1) % seg
            fs.append((i * seg + k, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k))
    fs.append(tuple((n - 1) * seg + k for k in range(seg)))
    m.mesh(vs, fs, mt, smooth=170, sub=1 if r0 > 0.15 else 0)          # thick trunks are rounded by a subdivision surface


def broad(name, leaf, k, h=5.6, w=2.0, bark="bark#FFFFFF", dens=1.0, tall=1.0):
    r = random.Random(name)
    m = B(name)
    th = h * (0.36 + 0.05 * r.random())
    lx, ly = (r.random() - 0.5) * 0.4, (r.random() - 0.5) * 0.4
    limb(m, [(0, 0, -0.2), (0, 0, 0.12), (lx * 0.4, ly * 0.4, th * 0.6), (lx, ly, th), (lx * 1.3, ly * 1.3, h * 0.72)], 0.24, 0.07, bark, 8)
    limb(m, [(0.0, 0, -0.1), (0.0, 0, 0.18)], 0.36, 0.22, bark, 8)
    blobs = [(lx, ly, h * 0.80, w * 0.72, w * 0.62 * tall)]
    n = 5
    for q in range(n):
        a = 2 * math.pi * (q + r.random() * 0.5) / n
        rr = w * (0.55 + 0.15 * r.random())
        z = h * (0.52 + 0.16 * r.random())
        blobs.append((lx + math.cos(a) * rr, ly + math.sin(a) * rr, z, w * (0.46 + 0.12 * r.random()), w * 0.44 * tall))
        limb(m, [(lx * 0.7, ly * 0.7, th * (0.7 + 0.2 * r.random())), (lx + math.cos(a) * rr * 0.55, ly + math.sin(a) * rr * 0.55, z * 0.86), (lx + math.cos(a) * rr, ly + math.sin(a) * rr, z)], 0.09, 0.03, bark, 5)
    # one soft crown: normals and shade are taken from the whole crown, not from the single ball
    crown = (lx, ly, h * 0.64, w * 1.15, h * 0.40)
    for (x, y, z, rx, rz) in blobs:
        cards(m, x, y, z, rx, rx, rz, int((26 if rx > w * 0.6 else 18) * dens), 1.45, leaf, r)
        soften(m.parts[-1], crown)
    m.done()


def soften(ob, crown):
    cx, cy, cz, rr, rh = crown
    me = ob.data
    no = []
    for i, v in enumerate(me.vertices):
        own = Vector(v.normal)
        d = Vector(((v.co.x - cx) / rr, (v.co.y - cy) / rr, (v.co.z - cz) / rh))
        no.append((d.normalized() * 0.75 + Vector((0, 0, 0.35))).normalized())
    ca = me.color_attributes["Col"]
    for li, l in enumerate(me.loops):
        v = me.vertices[l.vertex_index].co
        d = Vector(((v.x - cx) / rr, (v.y - cy) / rr, (v.z - cz) / rh))
        ca.data[li].color = (1, max(0.10, min(1.0, 0.30 + 0.36 * d.length + 0.34 * d.z)), 0, 1)
    me.normals_split_custom_set_from_vertices([tuple(n) for n in no])


def skirt(m, z, r, drop, n, leaf, rnd, size, tilt=0.0):
    """A ring of hanging branches of a conifer."""
    vs, fs, no, co = [], [], [], []
    for q in range(n):
        a = 2 * math.pi * (q + rnd.random() * 0.4) / n
        o = Vector((math.cos(a), math.sin(a), 0)); s = Vector((-math.sin(a), math.cos(a), 0))
        L = r * (0.88 + 0.24 * rnd.random()); w = size * L
        i = len(vs)
        p0 = Vector((0, 0, z)) + o * 0.05; p1 = p0 + o * L + Vector((0, 0, -drop * (0.85 + 0.3 * rnd.random())))
        mid = (p0 + p1) / 2 + Vector((0, 0, 0.12 * L))
        for (c, ww, g) in ((p0, w * 0.55, 0.2), (mid, w, 0.62), (p1, w * 0.8, 1.0)):
            for sgn in (-1, 1):
                vs.append(c + s * ww * sgn * 0.5 + Vector((0, 0, -0.10 * w))); co.append((g, 0.28 + 0.72 * g, 0, 1))
                no.append((o * (0.35 + 0.5 * g) + Vector((0, 0, 0.75)) + s * sgn * 0.25).normalized())
        fs += [(i, i + 1, i + 3, i + 2), (i + 2, i + 3, i + 5, i + 4)]
    me = bpy.data.meshes.new("p"); me.from_pydata(vs, [], fs); me.materials.append(mat(leaf))
    uv = me.uv_layers.new(name="uv"); me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); uv = me.uv_layers[0]; ca = me.color_attributes[0]
    for p in me.polygons:
        p.use_smooth = True
        for li in p.loop_indices:
            vi = me.loops[li].vertex_index; k = vi % 6
            uv.data[li].uv = (k % 2, [0.02, 0.5, 0.98][k // 2]); ca.data[li].color = co[vi]
    me.use_auto_smooth = True; me.normals_split_custom_set_from_vertices([tuple(x) for x in no])
    ob = bpy.data.objects.new("p", me); ob["cards"] = 1; ob.matrix_world = m.m.copy(); m.parts.append(ob)


def conifer(name, h, w, leaf="leaf_needle"):
    r = random.Random(name); m = B(name)
    limb(m, [(0, 0, -0.2), (0, 0, h * 0.5), (0, 0, h * 0.97)], 0.19, 0.02, "bark#D8C0B0", 7)
    n = int(h * 1.75)
    for q in range(n):
        t = q / (n - 1)
        rad = w * (1 - t) ** 0.85 + 0.16
        skirt(m, h * (0.17 + 0.80 * t), rad, rad * 0.52 + 0.05, max(6, int(13 - 6 * t)), leaf, r, 0.85)
    m.done()


def palm(name, h):
    r = random.Random(name); m = B(name)
    bx = 0.6 * (r.random() - 0.3)
    pts = [(bx * (t ** 2) * 1.6, 0.1 * t, h * t - 0.1) for t in [0, 0.15, 0.35, 0.55, 0.75, 0.9, 1.0]]
    limb(m, pts, 0.24, 0.13, "bark#E8D0B0", 8)
    top = Vector(pts[-1])
    m.ball(top.x, top.y, top.z, 0.24, "bark#C8A878", sub=1)
    for q in range(5):
        a = q * 1.3; m.ball(top.x + math.cos(a) * 0.24, top.y + math.sin(a) * 0.24, top.z - 0.16, 0.13, "flat#7A4E22", sub=1)
    vs, fs, no, co = [], [], [], []
    for q in range(15):
        a = q * 2.4 + r.random() * 0.3; up = 0.75 - 0.10 * (q % 8) - 0.1 * r.random(); L = 2.3 + 0.5 * r.random()
        o = Vector((math.cos(a), math.sin(a), 0)); s = Vector((-math.sin(a), math.cos(a), 0))
        N = 6
        for sgn in (-1, 1):
            i = len(vs)
            for k in range(N):
                t = k / (N - 1)
                c = top + o * L * (t - 0.12 * t * t) + Vector((0, 0, L * (up * t - 0.85 * t * t) + 0.1))
                wd = 0.62 * math.sin(math.pi * min(1, 0.15 + t * 0.83)) + 0.05
                vs.append(c); vs.append(c + s * sgn * wd + Vector((0, 0, -wd * 0.45)))
                for z in (0, 1):
                    no.append((Vector((0, 0, 1)) + o * 0.3 * t + s * sgn * 0.3 * z).normalized()); co.append((t * 0.8, 0.5 + 0.5 * t, 0, 1))
            for k in range(N - 1):
                b = i + k * 2; fs.append((b, b + 1, b + 3, b + 2))
    me = bpy.data.meshes.new("p"); me.from_pydata(vs, [], fs); me.materials.append(mat("frond"))
    uv = me.uv_layers.new(name="uv"); me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); uv = me.uv_layers[0]; ca = me.color_attributes[0]
    for p in me.polygons:
        p.use_smooth = True
        for li in p.loop_indices:
            vi = me.loops[li].vertex_index; loc = vi % (12); uv.data[li].uv = (loc % 2, (loc // 2) / 5.0); ca.data[li].color = co[vi]
    me.use_auto_smooth = True; me.normals_split_custom_set_from_vertices([tuple(x) for x in no])
    ob = bpy.data.objects.new("p", me); ob["cards"] = 1; m.parts.append(ob); m.done()


def bare(name, h):
    r = random.Random(name); m = B(name)

    def grow(p, d, L, rad, lev):
        q = Vector(p) + d * L * 0.5 + Vector((r.random() - 0.5, r.random() - 0.5, 0)) * L * 0.12; e = Vector(p) + d * L
        limb(m, [tuple(p), tuple(q), tuple(e)], rad, rad * 0.55, "bark#C8BCB0", 6 if lev < 2 else 4)
        if lev >= 3:
            return
        for k in range(3 if lev else 4):
            a = 2 * math.pi * (k + r.random() * 0.6) / (3 if lev else 4)
            nd = (d * 0.75 + Vector((math.cos(a), math.sin(a), 0.25)) * 0.65).normalized()
            grow(Vector(p) + d * L * (0.62 + 0.38 * r.random()), nd, L * 0.62, rad * 0.5, lev + 1)
    grow((0, 0, -0.1), Vector((0.05, 0, 1)).normalized(), h * 0.45, 0.19, 0); m.done()


def cactus(name, k):
    m = B(name); c = "cactus"

    def rib(pts, r):
        seg = 14; vs, fs = [], []
        pts = [Vector(p) for p in pts]; n = len(pts)
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized(); u = d.cross(Vector((0.2, 1, 0.1))).normalized(); v = d.cross(u)
            rr = r * (1.0 if i < n - 2 else (0.8 if i == n - 2 else 0.25))
            for q in range(seg):
                a = 2 * math.pi * q / seg; e = rr * (1.0 if q % 2 else 0.80); vs.append(p + u * math.cos(a) * e + v * math.sin(a) * e)
        for i in range(n - 1):
            for q in range(seg):
                j = (q + 1) % seg; fs.append((i * seg + q, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + q))
        fs.append(tuple((n - 1) * seg + q for q in range(seg))); m.mesh(vs, fs, c, smooth=30)
    H = 3.2 + k * 0.6
    rib([(0, 0, -0.1), (0, 0, H * 0.4), (0, 0, H * 0.8), (0, 0, H * 0.95), (0, 0, H)], 0.27)
    rib([(0.1, 0, H * 0.42), (0.62, 0, H * 0.45), (0.8, 0, H * 0.56), (0.82, 0, H * 0.74), (0.82, 0, H * 0.79)], 0.18)
    rib([(-0.1, 0, H * 0.30), (-0.55, 0.05, H * 0.32), (-0.7, 0.05, H * 0.44), (-0.72, 0.05, H * 0.58), (-0.72, 0.05, H * 0.62)], 0.17)
    m.ball(0, 0, H + 0.03, 0.11, "flat#E85A8A", sub=1); m.done()


def low(name, leaf, h, w, n, blobs=3, flowers=None):
    r = random.Random(name); m = B(name)
    for q in range(blobs):
        a = q * 2.3; d = w * 0.45 if q else 0
        cards(m, math.cos(a) * d, math.sin(a) * d, h * (0.5 if q else 0.58), w * 0.55, w * 0.55, h * 0.48, n, 0.85 * max(w, 0.7), leaf, r)
    if flowers:
        for q in range(12):
            a = r.random() * 6.28; d = w * 0.85 * math.sqrt(r.random()); m.ball(math.cos(a) * d, math.sin(a) * d, h * (0.75 + 0.25 * r.random()) * (1 - 0.35 * (d / w) ** 2), 0.07, "flat" + flowers, sub=1)
    m.done()


def tuft(name, col, h, n, spread, tip=None):
    """Grass blades: three-sided leaves, COLOR.r = height for the wind."""
    r = random.Random(name); vs, fs, co, no = [], [], [], []
    for k in range(n):
        a = r.random() * 6.28; d = spread * math.sqrt(r.random()); x, y = math.cos(a) * d, math.sin(a) * d
        t = r.random() * 6.28; hh = h * (0.6 + 0.6 * r.random()); w = 0.028 + 0.03 * h; le = Vector((math.cos(t), math.sin(t), 0)) * hh * (0.2 + 0.4 * r.random()); s = Vector((-math.sin(t), math.cos(t), 0)) * w
        i = len(vs); b = Vector((x, y, 0))
        vs += [b - s, b + s, b + le * 0.35 + Vector((0, 0, hh * 0.6)) - s * 0.7, b + le * 0.35 + Vector((0, 0, hh * 0.6)) + s * 0.7, b + le + Vector((0, 0, hh))]
        fs += [(i, i + 1, i + 3, i + 2), (i + 2, i + 3, i + 4)]
        co += [(0, 0.35, 0, 1)] * 2 + [(0.5, 0.75, 0, 1)] * 2 + [(1, 1, 0, 1)]
    m = B(name)
    me = bpy.data.meshes.new("p"); me.from_pydata(vs, [], fs); me.materials.append(mat(col)); me.uv_layers.new(name="uv"); me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); ca = me.color_attributes[0]
    for li, l in enumerate(me.loops):
        ca.data[li].color = co[l.vertex_index]
    for p in me.polygons:
        p.use_smooth = True
    me.use_auto_smooth = True; me.normals_split_custom_set_from_vertices([(0, 0, 1)] * len(vs))
    ob = bpy.data.objects.new("p", me); ob["cards"] = 1; m.parts.append(ob)
    if tip:
        for k in range(5):
            a = r.random() * 6.28; d = spread * 0.8 * r.random(); x, y = math.cos(a) * d, math.sin(a) * d; hh = h * (0.9 + 0.3 * r.random())
            m.box(x, y, 0, 0.018, 0.018, hh, "flat#4A7A30")
            if tip == "reed":
                m.cyl(x, y, hh, 0.045, 0.28, "flat#6A4424", seg=6)
            else:
                m.cyl(x, y, hh, 0.02, 0.05, "flat" + tip, seg=7, r2=0.11); m.ball(x, y, hh + 0.05, 0.04, "flat#F2C230", sub=1)
    m.done()


def rock(name, r0, mt="rock#FFFFFF", flat=0.62):
    r = random.Random(name); m = B(name)
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    pl = [(Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 0.8))).normalized(), 0.62 + 0.26 * r.random()) for _ in range(13)]
    sx, sy = 0.9 + 0.35 * r.random(), 0.75 + 0.3 * r.random()
    for v in bm.verts:
        d = v.co.normalized(); q = 1.0
        for n, o in pl:
            k = d.dot(n)
            if k > 0.01:
                q = min(q, o / k)
        v.co = Vector((d.x * q * sx, d.y * q * sy, d.z * q * flat + 0.22)) * r0
    me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free(); ob = bpy.data.objects.new("p", me); me.materials.append(mat(mt))
    q = ob.modifiers.new("s", "SUBSURF"); q.levels = q.render_levels = 1                       # soft weathered edges, and small bumps on them
    t = bpy.data.textures.new(name, "CLOUDS"); t.noise_scale = 0.28; d = ob.modifiers.new("d", "DISPLACE"); d.texture = t; d.strength = 0.07 * r0; d.mid_level = 0.5
    ob.data = evaluated(ob); ob.modifiers.clear(); m._finish(ob, 60, True); m.done()


if __name__ == "__main__":
    clear()
    for k in range(3):
        broad(f"broad_{k}", ["leaf_broad", "leaf_dark", "leaf_broad"][k], k, 5.6 + k * 0.6, 1.95 + 0.12 * k)
        broad(f"autumn_{k}", ["leaf_autumn", "leaf_red", "leaf_autumn#FFE8A0"][k], k, 5.4 + k * 0.5, 1.95)
        conifer(f"conifer_{k}", 6.2 + k * 1.1, 1.75 + k * 0.1)
        rock(f"rock_{k}", 0.55 + 0.28 * k)
        rock(f"sandrock_{k}", 0.6 + 0.35 * k, "rock#F0B080", 0.75)
    for k in range(2):
        broad(f"blossom_{k}", "leaf_blossom", k, 4.8 + k * 0.4, 1.9)
        broad(f"birch_{k}", "leaf_broad#F0FFB0" if k == 0 else "leaf_autumn#FFF0A0", k, 7.0, 1.35, "birchbark", 0.9, 1.5)
        palm(f"palm_{k}", 5.6 + k * 1.0); bare(f"bare_{k}", 5.0 + k * 0.6); cactus(f"cactus_{k}", k)
        broad(f"olive_{k}", "leaf_dry", k, 4.4 + 0.3 * k, 1.7, dens=0.9)
    low("shrub_0", "leaf_dark", 1.3, 1.1, 14); low("shrub_1", "leaf_dry", 1.1, 1.0, 12); low("shrub_2", "leaf_autumn", 1.2, 1.05, 13); low("bush_0", "leaf_broad", 0.95, 0.8, 12, 3, "#F4F0F4"); low("bush_1", "leaf_dark", 0.95, 0.8, 12, 3, "#E8485A")
    for n, c in (("green", "blade#6E9A3C"), ("gold", "blade#B89A48"), ("dry", "blade#C8B070"), ("frost", "blade#A8B49C")):
        tuft(f"grass_{n}", c, 0.30, 16, 0.42)
    tuft("flower_red", "blade#6E9A3C", 0.28, 9, 0.35, "#E8385A"); tuft("flower_white", "blade#6E9A3C", 0.26, 9, 0.35, "#FFFFFF"); tuft("flower_blue", "blade#6E9A3C", 0.28, 9, 0.35, "#6A78F0")
    tuft("reeds", "blade#7E9A4A", 1.2, 18, 0.5, "reed")
    # a mushroom and a pumpkin for the autumn, a snowman for the winter, a log
    m = B("mushroom"); m.cyl(0, 0, 0, 0.05, 0.16, "flat#F4ECD8", seg=8); m.lathe(0, 0, 0.13, [(0.17, 0), (0.15, 0.07), (0.07, 0.13), (0.01, 0.145)], "satin#C8281E", 12); m.done()
    m = B("log"); m.cyl(0, 0, 0.22, 0.22, 1.9, "bark#FFFFFF", "x", 10); m.cyl(0.96, 0, 0.22, 0.19, 0.02, "wood#F0D0A0", "x", 10); m.cyl(-0.96, 0, 0.22, 0.19, 0.02, "wood#F0D0A0", "x", 10); m.done()
    m = B("stump"); m.cyl(0, 0, -0.05, 0.30, 0.38, "bark#FFFFFF", seg=10, r2=0.24); m.cyl(0, 0, 0.33, 0.21, 0.015, "wood#F0D0A0", seg=10); m.done()
    m = B("snowman"); m.ball(0, 0, 0.42, 0.48, "snow#FFFFFF"); m.ball(0, 0, 1.08, 0.35, "snow#FFFFFF"); m.ball(0, 0, 1.58, 0.25, "snow#FFFFFF"); m.cyl(0, -0.25, 1.58, 0.05, 0.3, "cone", "y", 8, 0.005); m.cyl(0, 0, 1.76, 0.27, 0.03, "trim", seg=14); m.cyl(0, 0, 1.78, 0.18, 0.28, "trim", seg=14)
    for s in (1, -1):
        m.ball(s * 0.09, -0.22, 1.66, 0.03, "trim", sub=1); m.bar((s * 0.3, 0, 1.15), (s * 0.85, -0.1, 1.5), 0.03, "bark#A08060")
    m.done()
    export("nature.glb")
