"""Houses, garages, the featured buildings of the stages.   blender -b -P tools/art3d/buildings.py -- houses | garages | venues
A house stands on a lot of 8 x 8 m, everything else on 16 x 16 m; the front looks to -Y."""
import sys, os, math, random, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *


def hexc(c, k=1.0):
    return "#%02X%02X%02X" % tuple(int(max(0, min(1, v * k)) * 255) for v in c)


class B(Model):
    """A model with walls: `face` puts what follows on one side of a block (local x along the wall, -y outwards)."""
    ox = oy = oz = 0.0

    def face(self, side, w, d, cx=0.0, cy=0.0, z=0.0):
        a = [0, 90, 180, 270][side]
        r = d / 2 if side % 2 == 0 else w / 2
        dx, dy = [(0, -1), (1, 0), (0, 1), (-1, 0)][side]
        return self.at_(cx + dx * r, cy + dy * r, z, rz=a)

    def off(self):
        return self.at_()

    def window(self, x, z, w=0.95, h=1.25, frame="satin#F2F0EA", bars=(1, 1), sill="concrete#E8E4DC", shutters=None, glass="window"):
        t = 0.07
        self.box(x, -0.015, z, w, 0.05, h, glass)
        for s in (1, -1):
            self.box(x + s * w / 2, -0.04, z - t / 2, t, 0.12, h + t, frame)
        self.box(x, -0.04, z + h - t / 2, w + t, 0.12, t, frame); self.box(x, -0.04, z - t / 2, w + t, 0.12, t, frame)
        for k in range(1, bars[0] + 1):
            self.box(x - w / 2 + w * k / (bars[0] + 1), -0.045, z, 0.04, 0.05, h, frame)
        for k in range(1, bars[1] + 1):
            self.box(x, -0.045, z + h * k / (bars[1] + 1) - 0.02, w, 0.05, 0.035, frame)
        if sill:
            self.box(x, -0.09, z - 0.13, w + 0.24, 0.22, 0.07, sill, 0.01)
        if shutters:
            for s in (1, -1):
                self.box(x + s * (w * 0.75 + 0.06), -0.03, z - 0.02, w * 0.46, 0.06, h + 0.04, shutters, 0.01)
                for k in range(6):
                    self.box(x + s * (w * 0.75 + 0.06), -0.065, z + 0.08 + k * (h - 0.1) / 6, w * 0.36, 0.02, 0.05, shutters)

    def door(self, x, z, w=0.95, h=2.05, leaf="satin#5A3A26", frame="satin#F2F0EA", light=True, lamp=True):
        self.box(x, -0.02, z, w, 0.06, h, leaf, 0.01)
        for s in (1, -1):
            self.box(x + s * (w / 2 + 0.05), -0.05, z, 0.11, 0.14, h + 0.1, frame)
            self.box(x + s * w * 0.22, -0.055, z + 0.15, w * 0.32, 0.03, h * 0.36, leaf, 0.015)
        self.box(x, -0.05, z + h, w + 0.2, 0.14, 0.11, frame)
        if light:
            self.box(x, -0.055, z + h * 0.62, w * 0.62, 0.03, h * 0.27, "window")
        self.ball(x + w * 0.36, -0.09, z + h * 0.47, 0.04, "chrome", sub=1)
        if lamp:
            self.box(x + w / 2 + 0.25, -0.10, z + 1.75, 0.12, 0.14, 0.2, "nightlamp", 0.02)

    def gable(self, w, d, z, h, mat, wall, over=0.35, axis="x", cx=0, cy=0, thick=0.14, trim="satin#F2F0EA"):
        """Roof with the ridge along `axis`; w and d are the walls under it."""
        if axis == "y":
            self.at_(cx, cy, 0, rz=90); w, d = d, w
        else:
            self.at_(cx, cy, 0)
        L, H = w / 2 + over, d / 2
        k = h / H
        lo = z - over * k
        for s in (1, -1):
            n = Vector((0, s * k, 1)).normalized() * thick
            a, b = (0, z + h), (s * (H + over), lo)
            vs = []
            for x in (-L, L):
                for (y, zz) in (a, b):
                    vs += [(x, y, zz), (x, y + n.y, zz + n.z)] if y != 0 else [(x, 0, zz), (x, 0, zz + thick * math.sqrt(1 + k * k))]
            self.mesh(vs, [(1, 5, 7, 3), (0, 2, 6, 4), (0, 1, 3, 2), (4, 6, 7, 5), (2, 3, 7, 6)], mat)
            self.box(0, s * (H + over + 0.05), lo - 0.02, L * 2, 0.13, 0.12, trim, 0.03)
            for x in (-L - 0.02, L + 0.02):
                self.bar((x, 0, z + h + 0.02), (x, s * (H + over), lo + 0.02), 0.05, trim, 0.2)
        self.bar((-L, 0, z + h + thick * 1.2), (L, 0, z + h + thick * 1.2), 0.2, mat, round_=True)
        for x in (-w / 2 + 0.005, w / 2 - 0.005):
            self.mesh([(x, -H, z), (x, H, z), (x, 0, z + h)], [(0, 1, 2)], wall)
            self.mesh([(x * 0.985, -H, z), (x * 0.985, H, z), (x * 0.985, 0, z + h)], [(2, 1, 0)], wall)
        self.off()

    def hip(self, w, d, z, h, mat, over=0.4, cx=0, cy=0, trim="satin#F2F0EA", top=None):
        W, D = w / 2 + over, d / 2 + over
        lo = z
        r = max(0.0, W - D) if top is None else top
        ry = max(0.0, D - W) if top is None else top
        vs = [(cx - W, cy - D, lo), (cx + W, cy - D, lo), (cx + W, cy + D, lo), (cx - W, cy + D, lo), (cx - r, cy - ry, lo + h), (cx + r, cy - ry, lo + h), (cx + r, cy + ry, lo + h), (cx - r, cy + ry, lo + h)]
        self.mesh(vs, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)], mat, smooth=1)
        self.box(cx, cy, lo - 0.16, W * 2, D * 2, 0.16, trim, 0.03)

    def parapet(self, w, d, z, h, mat, cap="concrete#E6E2DA", cx=0, cy=0, t=0.22, floor="gravel#C8C4BC"):
        self.box(cx, cy, z, w - 0.1, d - 0.1, 0.05, floor)
        for s in (1, -1):
            self.box(cx, cy + s * (d / 2 - t / 2), z, w, t, h, mat); self.box(cx + s * (w / 2 - t / 2), cy, z, t, d, h, mat)
            self.box(cx, cy + s * (d / 2 - t / 2), z + h, w + 0.08, t + 0.1, 0.08, cap); self.box(cx + s * (w / 2 - t / 2), cy, z + h, t + 0.1, d + 0.08, 0.08, cap)

    def dome(self, x, y, z, r, mat, h=None, ribs=0, rib="satin#D8B050"):
        h = h or r
        prof = [(r * math.cos(math.radians(a)), h * math.sin(math.radians(a))) for a in range(0, 90, 9)] + [(0.02, h)]
        self.lathe(x, y, z, prof, mat, 32, 180)
        for k in range(ribs):
            a = math.pi * 2 * k / ribs
            for (r0, h0), (r1, h1) in zip(prof, prof[1:]):
                self.bar((x + math.cos(a) * r0 * 1.01, y + math.sin(a) * r0 * 1.01, z + h0), (x + math.cos(a) * r1 * 1.01, y + math.sin(a) * r1 * 1.01, z + h1), 0.09, rib)

    def ac(self, x, y, z, s=1.0):
        self.box(x, y, z, 1.1 * s, 0.9 * s, 0.75 * s, "panel#D6D9DC", 0.03); self.cyl(x, y, z + 0.75 * s, 0.34 * s, 0.05, "trim", seg=16)

    def plant(self, x, y, z, r, mat="leaf_dark"):
        """A trimmed bush made of leaf cards."""
        rnd = random.Random(int(x * 91 + y * 37 + r * 11))
        cards(self, x, y, z + r * 0.75, r, r, r * 0.8, 14, r * 1.5, mat, rnd)

    def hedge(self, a, b, h=0.8, w=0.5, mat="leaf_dark"):
        a, b = Vector((a[0], a[1], 0)), Vector((b[0], b[1], 0))
        n = max(1, int((b - a).length / 0.55)); rnd = random.Random(int(a.x * 13 + b.y * 7))
        for k in range(n):
            p = a.lerp(b, (k + 0.5) / n)
            cards(self, p.x, p.y, h * 0.52, 0.34, w * 0.5, h * 0.42, 6, 0.85, mat, rnd)

    def flowers(self, x, y, w, d, cols=("#E8485A", "#F2C230", "#F4F0F4"), z=0.05):
        rnd = random.Random(int(x * 31 + y * 17 + w * 5))
        self.box(x, y, 0, w, d, z, "dirt#9A7A62")
        for k in range(int(w * d * 14) + 4):
            px, py = x + (rnd.random() - 0.5) * w * 0.9, y + (rnd.random() - 0.5) * d * 0.85
            hh = 0.16 + rnd.random() * 0.16
            self.box(px, py, z, 0.10, 0.10, hh, "flat#3E6B2A", taper=(0.3, 0.3)); self.ball(px, py, z + hh, 0.065, "flat" + cols[k % len(cols)], sub=1)


def cards(m, x, y, z, rx, ry, rz, n, size, mat, rnd, keep_uv=True):
    """Leaf cards around an ellipsoid with normals that point outwards: reads as one soft crown."""
    vs, fs, no, co = [], [], [], []
    for k in range(n):
        t = (k + 0.5) / n; ph = math.acos(1 - 2 * t); th = math.pi * (1 + 5 ** 0.5) * k + rnd.random() * 0.6
        d = Vector((math.sin(ph) * math.cos(th), math.sin(ph) * math.sin(th), math.cos(ph)))
        q = 0.62 + 0.3 * rnd.random()
        c = Vector((x + d.x * rx * q, y + d.y * ry * q, z + d.z * rz * q))
        f = (d + Vector((rnd.random() - 0.5, rnd.random() - 0.5, rnd.random() - 0.5)) * 0.9).normalized()
        u = f.cross(Vector((0, 0, 1))); u = u.normalized() if u.length > 0.01 else Vector((1, 0, 0))
        v = f.cross(u).normalized(); a = rnd.random() * 6.28; u, v = u * math.cos(a) + v * math.sin(a), v * math.cos(a) - u * math.sin(a)
        s = size * (0.42 + 0.16 * rnd.random())
        i = len(vs)
        for (p, w_) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            q_ = c + u * p * s + v * w_ * s; vs.append(q_)
            nn = Vector(((q_.x - x) / rx, (q_.y - y) / ry, (q_.z - z) / rz + 0.25)); no.append(nn.normalized() if nn.length > 0 else Vector((0, 0, 1)))
            co.append((1.0, max(0.12, min(1.0, 0.42 + 0.42 * (q_.z - z) / rz + 0.22 * nn.length)), 0, 1))
        fs.append((i, i + 1, i + 2, i + 3))
    me = bpy.data.meshes.new("p"); me.from_pydata(vs, [], fs); me.materials.append(mat_(mat))
    uv = me.uv_layers.new(name="uv"); me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER"); uv = me.uv_layers[0]; ca = me.color_attributes[0]
    for p in me.polygons:
        p.use_smooth = True
        for q_, li in enumerate(p.loop_indices):
            uv.data[li].uv = ((0, 0), (1, 0), (1, 1), (0, 1))[q_]; ca.data[li].color = co[me.loops[li].vertex_index]
    me.use_auto_smooth = True
    me.normals_split_custom_set_from_vertices([tuple(n_) for n_ in no])
    ob = bpy.data.objects.new("p", me); ob["cards"] = 1; ob.matrix_world = m.m.copy(); m.parts.append(ob)


mat_ = mat


# ------------------------------------------------------------------ houses
PAL = {
    "meadow": (["plaster#F3E7CF", "plaster#E9D9C2", "brick#FFFFFF", "plaster#DCE4E6", "wood#F2EADC", "plaster#F6EFE2", "brick#E8C8A8", "wood#B8CCD6"], ["tiles#B0563C", "shingle#6E6A70", "tiles#8E4433", "shingle#7A6456", "tiles#C06A48"], ["satin#3E6B58", "satin#4A5D7C", "satin#8A3B32"]),
    "autumn": (["wood#D8B48C", "plaster#EAD8B8", "brick#F4E0D0", "wood#A8684A", "plaster#D9C6A4", "brick#D8B8A8"], ["shingle#5B4B46", "tiles#7A3E2E", "shingle#6B5A4C", "tiles#94503A"], ["satin#5A3A26", "satin#6E3228", "satin#3E5240"]),
    "oldtown": (["plaster#EFD9A8", "plaster#E8B896", "plaster#D9CDB8", "plaster#C8D2C0", "brick#EBD8C8", "plaster#F0E4D0", "plaster#D8A890"], ["tiles#A24C34", "tiles#B4593C", "tiles#8F4030"], ["satin#3F6A5A", "satin#5C4632", "satin#41607E"]),
    "desert": (["plaster#EBD3A6", "plaster#F2E4C8", "plaster#DDBB8A", "plaster#F6EEDC", "plaster#D9A878"], ["tiles#C27A50"], ["satin#2F7F8C", "satin#7A4A2A", "satin#2E6A9A"]),
    "snow": (["wood#9A6A44", "wood#B98A5C", "wood#7E5238", "plaster#E9E4DA", "wood#C4503E", "wood#5E7A8C"], ["shingle#59606C", "shingle#6A5148", "tiles#6E3A34"], ["satin#A33A30", "satin#2E5A46", "satin#F0ECE4"]),
}
HOUSES = 8


def house(theme, k):
    r = random.Random(f"{theme}{k}")
    walls, roofs, accents = PAL[theme]
    wall, roof, acc = walls[k % len(walls)], roofs[(k * 3 + 1) % len(roofs)], accents[k % len(accents)]
    m = B(f"house_{theme}_{k}")
    trim = "satin#F4F1EA" if theme != "snow" or k % 2 else "satin#E9DCC4"
    floors = 2 if theme in ("oldtown",) or r.random() < 0.55 else 1
    w, d = 5.0 + r.random() * 0.7, 4.2 + r.random() * 0.5
    fh = 2.65
    base = 0.32
    cy = 0.35
    H = base + floors * fh
    sh = acc if theme in ("oldtown", "meadow", "snow") and k % 3 != 1 else None
    m.box(0, cy, 0, w + 0.12, d + 0.12, base, "rock#C8C0B4" if theme != "desert" else "plaster#C9A97C", 0.02)
    m.box(0, cy, base, w, d, floors * fh, wall)
    if theme in ("meadow", "oldtown", "autumn") and "brick" not in wall:       # corner stones
        for sx in (1, -1):
            for sy in (1, -1):
                for q in range(int(floors * fh / 0.5)):
                    m.box(sx * (w / 2 - 0.10 + (0.03 if q % 2 else 0)), cy + sy * (d / 2 - 0.10), base + q * 0.5, 0.32 if q % 2 else 0.26, 0.32, 0.44, trim if theme != "oldtown" else "concrete#E0D6C4", 0.01)
    if floors == 2 and theme != "desert":
        m.box(0, cy, base + fh - 0.06, w + 0.09, d + 0.09, 0.12, trim, 0.02)
    # ground floor
    dx = (-1 if k % 2 else 1) * w * 0.24
    porch = k % 4
    m.face(0, w, d, 0, cy)
    m.door(dx, base, leaf=acc)
    m.window(-dx * 1.05, base + 0.75, 1.5 if k % 2 else 1.15, 1.25, trim, (2 if k % 2 else 1, 1), shutters=sh)
    if floors == 2:
        for x in ((-w * 0.28, w * 0.28) if k % 3 else (-w * 0.32, 0, w * 0.32)):
            m.window(x, base + fh + 0.65, 0.9, 1.2, trim, (1, 1), shutters=sh if k % 3 else None)
    for side in (1, 3):
        m.face(side, w, d, 0, cy)
        for f in range(floors):
            for x in (-d * 0.24, d * 0.24):
                m.window(x, base + f * fh + 0.75, 0.85, 1.15, trim, (1, 1), shutters=sh if f == 1 else None)
    m.face(2, w, d, 0, cy)
    m.door(w * 0.28, base, leaf=acc, lamp=False); m.window(-w * 0.2, base + 0.8, 1.3, 1.1, trim, (1, 0))
    if floors == 2:
        for x in (-w * 0.28, w * 0.28):
            m.window(x, base + fh + 0.7, 0.9, 1.1, trim)
    m.off()
    # steps and porch
    yf = cy - d / 2
    for q in range(2):
        m.box(dx, yf - 0.28 - 0.26 * (1 - q), 0, 1.5, 0.55 - 0.0 * q, base * (0.5 + 0.5 * q), "concrete#D8D4CC", 0.015)
    if theme != "desert":
        if porch == 0:
            for s in (1, -1):
                m.box(dx + s * 0.78, yf - 0.95, 0, 0.13, 0.13, base + 2.35, trim, 0.01)
            m.gable(1.75, 1.15, base + 2.32, 0.55, roof, wall, 0.16, "y", dx, yf - 0.52, 0.09, trim)
        elif porch == 1:
            m.mesh([(dx - 0.9, yf, base + 2.75), (dx + 0.9, yf, base + 2.75), (dx + 0.9, yf - 1.0, base + 2.35), (dx - 0.9, yf - 1.0, base + 2.35), (dx - 0.9, yf, base + 2.63), (dx + 0.9, yf, base + 2.63), (dx + 0.9, yf - 1.0, base + 2.23), (dx - 0.9, yf - 1.0, base + 2.23)],
                   [(0, 1, 2, 3), (4, 7, 6, 5), (3, 2, 6, 7), (0, 3, 7, 4), (1, 5, 6, 2)], roof)
            for s in (1, -1):
                m.bar((dx + s * 0.75, yf, base + 1.8), (dx + s * 0.75, yf - 0.8, base + 2.32), 0.08, trim)
        elif porch == 2 and floors == 2:         # balcony over the door
            m.box(dx, yf - 0.5, base + fh - 0.1, 1.9, 1.05, 0.14, "concrete#DCD6CA", 0.02)
            for q in range(10):
                m.box(dx - 0.88 + q * 0.196, yf - 0.99, base + fh + 0.04, 0.03, 0.03, 0.85, "trim")
            m.box(dx, yf - 0.99, base + fh + 0.88, 1.9, 0.06, 0.05, "trim")
            for s in (1, -1):
                m.box(dx + s * 0.92, yf - 0.5, base + fh + 0.88, 0.05, 1.0, 0.05, "trim"); m.box(dx + s * 0.85, yf - 0.95, 0, 0.12, 0.12, base + fh - 0.1, trim, 0.01)
    # roof
    if theme == "desert":
        m.parapet(w, d, H, 0.45, wall, "plaster#F6EAD0", 0, cy, floor="plaster#D9C6A0")
        m.ac(w * 0.2, cy + 0.6, H + 0.05, 0.9)
        m.cyl(-w * 0.28, cy + 0.9, H + 0.05, 0.5, 1.0, "satin#E8E6E0", seg=16, bevel=0.03)
        for q in range(4):
            m.cyl(-w / 2 + 0.6 + q * (w - 1.2) / 3, cy - d / 2 - 0.12, H - 0.25, 0.07, 0.35, "wood#9A6B42", "y", 8)
        if k % 2:            # pergola on the terrace
            for sx in (1, -1):
                for sy in (1, -1):
                    m.box(sx * w * 0.22 - 0.4, cy + sy * 0.75 - 0.6, H, 0.1, 0.1, 2.1, "wood#8A5E3A")
            for q in range(8):
                m.box(-0.4, cy - 1.5 + q * 0.27, H + 2.1, w * 0.52, 0.07, 0.1, "wood#8A5E3A")
        if k % 3 == 0:
            m.dome(w * 0.18, cy - 0.5, H + 0.05, 1.05, "plaster#F4E8D0", 0.95)
        m.box(dx, yf - 0.55, base + 2.35, 1.9, 1.15, 0.09, "wood#8A5E3A", 0.01)
        for s in (1, -1):
            m.box(dx + s * 0.85, yf - 1.05, 0, 0.12, 0.12, base + 2.35, "wood#8A5E3A")
    else:
        steep = {"snow": 1.05, "autumn": 0.85, "oldtown": 0.62, "meadow": 0.72}[theme]
        if k % 4 == 3 and theme in ("meadow", "oldtown"):
            m.hip(w, d, H + 0.12, d * 0.42, roof, 0.42, 0, cy, trim); rt = d * 0.42
        else:
            ax = "y" if k % 3 == 2 else "x"
            span = w if ax == "y" else d
            rt = span / 2 * steep
            m.gable(w, d, H, rt, roof, wall, 0.38, ax, 0, cy, 0.15, trim)
            if ax == "y":
                m.face(0, w, d, 0, cy); m.window(0, H + rt * 0.18, 0.8, min(1.0, rt * 0.45), trim, (1, 0)); m.off()
            elif k % 2 == 0 and rt > 1.4:             # dormer
                x0 = -w * 0.22 if k % 4 else 0.0
                yd = cy - d * 0.27
                m.box(x0, yd + 0.35, H + rt * 0.25, 1.15, 1.35, 0.95, wall); m.face(0, 1.15, 0.65, x0, yd); m.window(0, H + rt * 0.25 + 0.2, 0.72, 0.65, trim, (1, 0), None); m.off()
                m.gable(1.15, 1.9, H + rt * 0.25 + 0.92, 0.42, roof, wall, 0.14, "y", x0, yd + 0.55, 0.08, trim)
        cx = w * 0.28 * (1 if k % 2 else -1)
        m.box(cx, cy + 0.55, H + rt * 0.2, 0.62, 0.62, rt * 0.8 + 0.75, "brick#E8D8CC" if theme != "snow" else "rock#D8D2C8", 0.01)
        m.box(cx, cy + 0.55, H + rt + 0.9, 0.78, 0.78, 0.12, "concrete#CFCAC0", 0.02)
        for s in (1, -1):
            m.cyl(cx + s * 0.14, cy + 0.55, H + rt + 1.0, 0.10, 0.28, "tiles#A85A40", seg=10)
        for s in (1, -1):         # rain pipes
            m.bar((s * (w / 2 + 0.05), cy - d / 2 - 0.06, 0.1), (s * (w / 2 + 0.05), cy - d / 2 - 0.06, H - 0.1), 0.09, "trim" if k % 2 else trim, round_=True)
    # garden
    if theme == "desert":
        m.box(0, -3.0, 0, 7.2, 1.6, 0.05, "paving#EAD8B0"); m.box(-3.3, -2.9, 0.02, 0.5, 0.5, 0.5, "tiles#C27A50", 0.05); m.box(3.2, 3.1, 0, 0.9, 0.9, 0.45, "tiles#B86E48", 0.05)
    else:
        m.box(dx, -3.05, 0, 1.25, 1.95, 0.05, "paving#FFFFFF")
        if k % 3 == 0:                 # picket fence
            for s in (1, -1):
                x0, x1 = (dx + 0.75, 3.75) if s > 0 else (-3.75, dx - 0.75)
                n = int((x1 - x0) / 0.24)
                for q in range(n + 1):
                    m.box(x0 + q * (x1 - x0) / max(n, 1), -3.72, 0, 0.10, 0.04, 0.82, "satin#F4F2EC")
                for zz in (0.25, 0.6):
                    m.box((x0 + x1) / 2, -3.69, zz, x1 - x0, 0.03, 0.08, "satin#F4F2EC")
        elif k % 3 == 1:
            m.hedge((dx + 0.95, -3.55), (3.7, -3.55)); m.hedge((-3.7, -3.55), (dx - 0.95, -3.55))
        else:
            for s in (1, -1):
                x0, x1 = (dx + 0.75, 3.8) if s > 0 else (-3.8, dx - 0.75)
                m.box((x0 + x1) / 2, -3.7, 0, x1 - x0, 0.22, 0.55, "rock#D8D0C4", 0.03)
        if theme != "snow":
            m.flowers(-dx * 1.05, yf - 0.30, 1.9, 0.42)
            for s in (1, -1):
                m.plant(s * (w / 2 + 0.55), cy + d / 2 - 0.4, 0, 0.55)
        else:
            m.plant(-dx * 1.3, yf - 0.45, 0, 0.45)
        m.box(dx + 0.95, -3.55, 0, 0.07, 0.07, 1.0, "wood#8A6A48"); m.box(dx + 0.95, -3.55, 1.0, 0.24, 0.42, 0.24, acc, 0.05, 2)
        if k % 4 == 1:
            m.box(3.3, 2.7, 0, 1.0, 1.4, 1.9, "wood#B08A60"); m.gable(1.0, 1.4, 1.9, 0.4, roof, "wood#B08A60", 0.12, "y", 3.3, 2.7, 0.06, trim)
    m.done()


# ------------------------------------------------------------------ garages. bays: x = -8 + (15 + 16.5 k) * 8/38, z = 52 px
COL = [(0.16, 0.36, 0.85), (0.96, 0.50, 0.08), (0.10, 0.62, 0.32), (0.85, 0.16, 0.14), (0.05, 0.60, 0.70), (0.93, 0.95, 0.98)]
PX = 8.0 / 38.0


def bay_x(k):
    return -8 + (15 + 16.5 * k) * PX


def icon(m, t, x, y, z, s, mat, th=0.22):
    """The sign of a service as a solid shape, looking to -Y."""
    P = lambda pts: [(x + px * s, z + pz * s) for px, pz in pts]
    add = lambda pts, mt=mat: m.poly(P(pts), mt, 0.02, th, "y", y - th / 2)
    if t == 0:          # spanner
        add([(-0.10, -0.75), (0.10, -0.75), (0.10, 0.18), (0.38, 0.42), (0.38, 0.85), (0.16, 0.72), (0.16, 0.48), (-0.16, 0.48), (-0.16, 0.72), (-0.38, 0.85), (-0.38, 0.42), (-0.10, 0.18)])
    elif t == 1:        # pump
        add([(-0.5, -0.75), (0.2, -0.75), (0.2, 0.75), (-0.5, 0.75)]); add([(0.2, -0.2), (0.42, -0.3), (0.42, 0.42), (0.28, 0.62), (0.36, 0.70), (0.58, 0.46), (0.58, -0.36), (0.42, -0.5), (0.2, -0.38)])
        m.box(x - 0.15 * s, y - th / 2 - 0.02, z + 0.15 * s, 0.42 * s, 0.06, 0.4 * s, "glass")
    elif t == 2:        # lightning
        add([(0.12, 0.85), (-0.45, -0.10), (-0.05, -0.10), (-0.18, -0.85), (0.45, 0.18), (0.05, 0.18)])
    elif t == 3:        # spray gun
        add([(-0.6, 0.25), (0.35, 0.25), (0.35, 0.6), (-0.6, 0.6)]); add([(0.0, -0.65), (0.32, -0.65), (0.35, 0.3), (0.05, 0.3)]); add([(-0.35, 0.6), (0.0, 0.6), (0.05, 0.9), (-0.4, 0.9)]); add([(-0.95, 0.15), (-0.68, 0.36), (-0.68, 0.5), (-0.95, 0.7)])
    elif t == 4:        # drop
        pts = [(math.sin(a) * 0.52 * (1 if a < math.pi else 1), -0.25 - math.cos(a) * 0.5) for a in [math.radians(q) for q in range(-125, 126, 18)]] + [(0, 0.85)]
        add(pts)
    else:               # cross
        add([(-0.22, -0.7), (0.22, -0.7), (0.22, -0.22), (0.7, -0.22), (0.7, 0.22), (0.22, 0.22), (0.22, 0.7), (-0.22, 0.7), (-0.22, 0.22), (-0.7, 0.22), (-0.7, -0.22), (-0.22, -0.22)])


def garage(t):
    c = COL[t]
    hexs = hexc(c)
    m = B(f"garage_{t}")
    dark = t == 5
    accent = "satin" + (hexs if not dark else "#C8202A")
    W, D, H, cy = 14.8, 6.6, 5.0, 4.1
    wall = ["panel#E9EDF2", "panel#F3EEE6", "panel#E8F1EA", "brick#F0E2D8", "panel#E4F0F3", "panel#F5F7F9"][t]
    # the yard
    m.box(0, -0.0, 0, 15.9, 15.9, 0.10, "concrete#C9C7C2", 0.02)
    m.box(0, -3.6, 0.10, 15.0, 7.6, 0.02, "asphalt#D8D8DC")
    for k in range(5):
        x = (bay_x(k) + bay_x(k - 1)) / 2 if k else bay_x(0) - 16.5 * PX / 2
        m.box(x, -2.95, 0.12, 0.11, 5.4, 0.006, "line")
    # main hall
    m.box(0, cy, 0.1, W, D, H, wall)
    m.box(0, cy, 0.1, W + 0.12, D + 0.12, 0.7, "concrete#9C9A96", 0.02)
    m.parapet(W + 0.1, D + 0.1, 0.1 + H, 0.7, accent, "satin#F4F6F8", 0, cy)
    m.face(0, W, D, 0, cy)
    for k in range(4):          # roller doors, half open: light and shelves inside
        x = bay_x(k)
        m.box(x, 0.02, 0.1, 2.95, 0.10, 3.35, "glow#FFE2A8" if False else "hall")
        m.box(x, -0.05, 2.15, 2.95, 0.10, 1.35, "metal#DDE2E7")
        for s in (1, -1):
            m.box(x + s * 1.53, -0.08, 0.1, 0.14, 0.2, 3.5, accent, 0.01)
        m.box(x, -0.10, 3.5, 3.2, 0.26, 0.28, accent, 0.03)
        m.box(x, -0.30, 3.98, 0.5, 0.35, 0.10, "nightlamp", 0.02)
    m.box(0, -0.10, 4.35, W * 0.985, 0.10, 0.12, "satin#F4F6F8")
    for side in (1, 3):
        m.face(side, W, D, 0, cy)
        for x in (-1.8, 0, 1.8):
            m.window(x, 1.7, 1.4, 1.5, "satin#3A4048", (1, 0), None)
    m.face(2, W, D, 0, cy)
    for k in range(5):
        m.window(-5.6 + k * 2.8, 2.6, 1.9, 1.1, "satin#3A4048", (2, 0), None)
    m.off()
    # roof: skylights, air conditioning, the big sign
    for k in range(3):
        m.box(-4.6 + k * 3.1, cy + 0.9, H + 0.1, 2.1, 1.5, 0.45, "panel#D8DCE0", 0.04); m.box(-4.6 + k * 3.1, cy + 0.9, H + 0.55, 1.8, 1.2, 0.05, "window")
    m.ac(5.3, cy + 1.2, H + 0.12, 1.4); m.ac(5.3, cy - 0.6, H + 0.12, 1.1)
    m.box(0, cy - D / 2 + 0.55, H + 0.75, 7.4, 0.25, 0.10, "trim")
    for x in (-3.2, 0, 3.2):
        m.box(x, cy - D / 2 + 0.55, H + 0.1, 0.12, 0.12, 0.7, "trim")
    m.box(0, cy - D / 2 + 0.52, H + 0.85, 7.4, 0.26, 1.7, accent, 0.05, 2)
    m.box(0, cy - D / 2 + 0.37, H + 0.98, 7.1, 0.03, 1.44, "satin#FFFFFF" if dark else accent)
    m.cyl(6.0, cy - D / 2 + 0.55, H + 2.35, 1.25, 0.25, "satin#FFFFFF" if not dark else "satin#C8202A", "y", 28, bevel=0.03); m.cyl(6.0, cy - D / 2 + 0.55, H + 0.1, 0.14, 1.1, "trim", seg=10)
    icon(m, t, 6.0, cy - D / 2 + 0.38, H + 2.35, 0.85, accent if not dark else "satin#FFFFFF", 0.18)
    # what a mechanic of this trade needs, at the back of every bay
    for k in range(4):
        x = bay_x(k)
        if t == 0:              # two-post lift
            for s in (1, -1):
                m.box(x + s * 1.38, -2.6, 0.12, 0.22, 0.34, 2.9, accent, 0.02); m.box(x + s * 1.38, -2.6, 0.12, 0.5, 0.7, 0.06, "trim")
            m.box(x + 1.2, 0.35, 0.12, 0.7, 0.45, 0.95, "satin#C02A22", 0.02)
        elif t == 1:            # pump
            m.box(x + 1.42, -2.7, 0.12, 0.7, 1.7, 0.16, "concrete#E0DED8", 0.04); m.box(x + 1.42, -2.7, 0.28, 0.48, 0.85, 1.55, "satin#F4F6F8", 0.05, 2); m.box(x + 1.42, -2.7, 1.45, 0.52, 0.89, 0.42, accent, 0.05, 2); m.box(x + 1.17, -2.7, 1.05, 0.02, 0.5, 0.3, "screen")
            m.bar((x + 1.14, -2.4, 1.2), (x + 1.10, -2.4, 0.45), 0.05, "tyre", round_=True)
        elif t == 2:            # charging post
            m.box(x + 1.42, -1.1, 0.12, 0.42, 0.34, 1.65, "satin#F4F6F8", 0.06, 2); m.box(x + 1.42, -1.29, 1.1, 0.30, 0.03, 0.42, "screen"); m.box(x + 1.42, -1.1, 1.77, 0.44, 0.36, 0.08, "glow#30E080", 0.02)
            pts = [(x + 1.2, -1.1, 0.95), (x + 1.05, -1.35, 0.5), (x + 0.85, -1.7, 0.35), (x + 0.75, -1.95, 0.75)]
            for a, b in zip(pts, pts[1:]):
                m.bar(a, b, 0.06, "tyre", round_=True)
        elif t == 3:            # spray booth frame with lamps
            for s in (1, -1):
                for y in (-1.0, -4.6):
                    m.box(x + s * 1.45, y, 0.12, 0.10, 0.10, 2.75, "satin#E4E8EC")
                m.box(x + s * 1.45, -2.8, 2.8, 0.10, 3.7, 0.10, "satin#E4E8EC"); m.box(x + s * 1.40, -2.8, 2.66, 0.08, 3.0, 0.08, "glow#F4F8FF")
        elif t == 4:            # wash arch with brushes
            for s in (1, -1):
                m.box(x + s * 1.42, -2.0, 0.12, 0.20, 0.7, 2.7, accent, 0.03); m.cyl(x + s * 1.14, -2.0, 0.3, 0.24, 1.9, "brush", seg=12)
            m.box(x, -2.0, 2.75, 3.05, 0.75, 0.32, accent, 0.05, 2); m.cyl(x, -2.0, 2.42, 0.20, 2.0, "brush", "x", 12)
        else:                   # emergency: red-white posts
            for s in (1, -1):
                for z in range(4):
                    m.cyl(x + s * 1.46, -5.2, 0.12 + z * 0.25, 0.08, 0.25, "signal_red" if z % 2 else "satin#F8F8F8", seg=10)
    if t == 1:                  # canopy behind the pumps
        for x in (-6.6, 6.6):
            m.cyl(x, 0.2, 0.1, 0.16, 4.3, "satin#F4F6F8", seg=12)
        m.box(0, -0.05, 4.4, 15.2, 2.2, 0.42, "satin#F4F6F8", 0.05, 2); m.box(0, -1.17, 4.46, 15.2, 0.06, 0.30, accent)
    if t == 2:                  # solar roof
        for k in range(6):
            m.box(-6.2 + k * 2.48, cy - 1.45, H + 0.35, 2.3, 1.5, 0.06, "solar", rot=(22, 0, 0))
    if t == 0 or t == 3:
        for q, (x, y) in enumerate([(7.1, 0.2), (6.7, 0.3), (7.0, 0.1)]):
            m.lathe(x, y, 0.12 + q * 0.23, [(0.2, 0), (0.34, 0.02), (0.36, 0.11), (0.34, 0.20), (0.2, 0.22)], "tyre", 16)
    for x in (-7.5, 7.5):
        m.box(x, -7.4, 0.1, 0.6, 0.6, 0.45, "concrete#E4E0D8", 0.04); m.plant(x, -7.4, 0.4, 0.45)
        m.cyl(x, 0.45, 0.1, 0.07, 4.6, "trim", seg=8); m.box(x * 0.965, 0.35, 4.66, 0.75, 0.24, 0.10, "nightlamp", 0.02)
    m.done()


# ------------------------------------------------------------------ the featured buildings
def venue(vid, d):
    m = B(f"venue_{vid}")
    wall, roof, trim = d["wall"], d["roof"], d["trim"]
    st, ex = d["style"], d["extra"]
    wm = ("wood" if vid in (25, 28) else "brick" if vid in (7, 12) else "panel" if st in ("sawtooth", "flat") else "plaster")
    wl = wm + (hexc(wall) if wm != "brick" else hexc(tuple(min(1, v * 1.5) for v in wall)))
    tr, rf = "satin" + hexc(trim), hexc(roof)
    m.box(0, 0, 0, 15.9, 15.9, 0.12, "paving#F2EEE6", 0.02)
    W, D, H, cy = 11.6, 7.6, 4.4, 2.6
    door_y = cy - D / 2
    z0 = 0.12

    def shop(w, h, n, cx=0.0, dep=D, yy=cy, zz=z0, glass="shopwindow"):
        m.face(0, w, dep, cx, yy)
        for k in range(n):
            x = -w / 2 + w * (k + 0.5) / n
            if k == n // 2:
                m.door(x, zz, 1.7, 2.35, tr); m.box(x, -0.06, zz + 0.2, 1.4, 0.05, 2.0, glass)
            else:
                m.window(x, zz + 0.6, w / n * 0.74, h, "satin#FAFAF6", (1, 0), "concrete#E8E4DC", glass=glass)
        m.off()

    def rows(w, dep, yy, zz, floors, fh, n, cx=0.0, sides=(0, 1, 2, 3), ww=1.1, wh=1.45, skip0=False):
        for side in sides:
            m.face(side, w, dep, cx, yy)
            ln = w if side % 2 == 0 else dep
            q = max(1, int(n * ln / w + 0.3))
            for f in range(floors):
                if skip0 and f == 0 and side == 0:
                    continue
                for k in range(q):
                    m.window(-ln / 2 + ln * (k + 0.5) / q, zz + f * fh + 0.9, ww, wh, "satin#FAFAF6", (1, 1), "concrete#EAE6DE")
        m.off()

    def awning(w, z, cx=0.0, y=door_y, dep=1.5):
        n = int(w / 0.55)
        for k in range(n):
            x = cx - w / 2 + w * (k + 0.5) / n
            c = tr if k % 2 else "satin#FBF8F2"
            m.mesh([(x - w / n / 2, y, z + 0.75), (x + w / n / 2, y, z + 0.75), (x + w / n / 2, y - dep, z + 0.12), (x - w / n / 2, y - dep, z + 0.12), (x - w / n / 2, y - dep, z - 0.12), (x + w / n / 2, y - dep, z - 0.12)], [(0, 1, 2, 3), (3, 2, 5, 4)], c)

    if st == "awning":
        m.box(0, cy, z0, W, D, H, wl); shop(W, 2.0, 5); rows(W, D, cy, z0, 1, 3, 4, sides=(1, 2, 3)); awning(W * 0.96, 2.9)
        m.parapet(W, D, z0 + H, 0.55, wl, tr, 0, cy); m.ac(3.5, cy + 1.5, z0 + H, 1.2); m.box(0, cy + 1.0, z0 + H, 5.5, 3.6, 0.15, "shingle" + rf)
    elif st == "gable":
        m.box(0, cy, z0, W, D, H * 0.86, wl); shop(W, 1.7, 5); rows(W, D, cy, z0, 1, 3, 4, sides=(1, 2, 3))
        m.gable(W, D, z0 + H * 0.86, 3.4, "tiles" + rf if vid != 25 else "shingle#6A5A54", wl, 0.7, "x", 0, cy, 0.22, tr)
        m.gable(4.4, 3.0, z0 + H * 0.80, 2.0, "tiles" + rf if vid != 25 else "shingle#6A5A54", wl, 0.4, "y", 0, door_y - 0.4, 0.16, tr)
        for s in (1, -1):
            m.box(s * 1.95, door_y - 1.7, z0, 0.28, 0.28, H * 0.80, tr, 0.02)
        if vid == 25:
            m.box(3.6, cy + 1.2, z0 + 4, 1.3, 1.3, 4.6, "rock#D8D2C8", 0.05); m.box(0, door_y - 0.3, z0 + 2.9, 10.8, 1.6, 0.16, "wood#8A5A38")
            for q in range(26):
                m.box(-5.3 + q * 0.424, door_y - 1.05, z0 + 3.06, 0.10, 0.05, 0.8, "wood#8A5A38")
            m.box(0, door_y - 1.05, z0 + 3.84, 10.8, 0.1, 0.09, "wood#8A5A38")
    elif st == "flat":
        m.box(0, cy, z0, W + 1.0, D, H, wl); shop(W + 1.0, 2.5, 5 if vid != 23 else 3); rows(W + 1, D, cy, z0, 1, 3, 4, sides=(1, 2, 3)); m.parapet(W + 1.1, D + 0.1, z0 + H, 0.7, tr, "satin#F6F6F4", 0, cy)
        m.ac(3.6, cy + 1.6, z0 + H, 1.4); m.ac(-3.6, cy + 1.6, z0 + H, 1.2); m.box(0, door_y - 0.75, z0 + 3.0, 6.0, 1.7, 0.2, tr, 0.04, 2)
        for s in (1, -1):
            m.cyl(s * 2.7, door_y - 1.45, z0, 0.10, 3.0, "satin#F2F2F0", seg=10)
        if vid == 23:           # toll gates
            for k in range(3):
                x = -5.2 + k * 5.2
                m.box(x, -4.6, z0, 1.1, 2.4, 2.4, "panel#F2F4F6", 0.05, 2); m.box(x, -4.6, z0 + 0.95, 1.14, 1.9, 0.95, "window"); m.box(x + 2.3, -4.9, z0 + 0.95, 3.0, 0.12, 0.14, "signal_red"); m.box(x + 1.6, -4.9, z0 + 0.96, 0.6, 0.13, 0.13, "satin#FFFFFF")
            m.box(0, -4.6, z0 + 3.6, 15.2, 4.2, 0.45, tr, 0.08, 2)
            for x in (-7.0, 7.0):
                m.cyl(x, -4.6, z0, 0.16, 3.6, "satin#F2F2F0", seg=12)
    elif st == "sawtooth":
        W2 = 12.8
        m.box(0, cy, z0, W2, D, H, wl); shop(W2, 2.2, 5); rows(W2, D, cy, z0, 1, 3, 5, sides=(1, 2, 3))
        n = 4
        for k in range(n):
            x0, x1 = -W2 / 2 + W2 * k / n, -W2 / 2 + W2 * (k + 1) / n
            zz = z0 + H
            m.mesh([(x0, cy - D / 2, zz), (x1, cy - D / 2, zz), (x0, cy - D / 2, zz + 1.8), (x0, cy + D / 2, zz), (x1, cy + D / 2, zz), (x0, cy + D / 2, zz + 1.8)], [(0, 1, 2), (3, 5, 4)], wl)
            m.mesh([(x1 + 0.1, cy - D / 2 - 0.2, zz), (x0, cy - D / 2 - 0.2, zz + 1.85), (x0, cy + D / 2 + 0.2, zz + 1.85), (x1 + 0.1, cy + D / 2 + 0.2, zz)], [(0, 3, 2, 1)], "metal" + hexc(tuple(min(1, v * 1.35) for v in roof)))
            m.box(x0 - 0.02, cy, zz, 0.10, D, 1.8, "window")
        m.box(0, door_y - 0.1, z0 + 3.35, W2, 0.12, 0.5, tr)
        if vid == 16:
            for k in range(2):
                m.lathe(-4.0 + k * 4.6, 5.0, z0, [(1.9, 0), (1.55, 2.5), (1.25, 5.2), (1.2, 7.0), (1.35, 9.0)], "concrete#E4E2DE", 28)
        if vid == 24:           # grandstand
            for q in range(6):
                m.box(0, -1.8 + q * 0.62 - 0.9, z0 + q * 0.42, 12.0, 0.62, 0.42 + 0.02, "concrete#C8C6C0"); m.box(0, -1.75 + q * 0.62 - 0.9, z0 + q * 0.42 + 0.44, 11.6, 0.3, 0.12, tr if q % 2 else "satin#F4F4F4")
    elif st == "tower":
        fl = 2
        m.box(0, cy, z0, W, D, 6.2, wl); rows(W, D, cy, z0, fl, 3.0, 5, skip0=True); shop(W, 1.7, 5); m.box(0, cy, z0 + 3.02, W + 0.12, D + 0.12, 0.16, tr)
        tw, tx, th = 3.2, (-3.4 if vid % 2 else 3.4), 11.5
        if vid == 18:           # the hotel is tall
            m.box(0, cy, z0 + 6.2, W - 1.6, D - 1.2, 9.0, wl); rows(W - 1.6, D - 1.2, cy, z0 + 6.2, 3, 3.0, 5); m.hip(W - 1.6, D - 1.2, z0 + 15.35, 2.2, "metal" + rf, 0.3, 0, cy, tr, 2.2); m.hip(W, D, z0 + 6.3, 0.5, "tiles" + rf, 0.3, 0, cy, tr, 4.4)
            for s in (1, -1):
                m.cyl(s * 1.9, door_y - 2.0, z0, 0.13, 3.3, "chrome", seg=12)
            m.box(0, door_y - 1.1, z0 + 3.3, 5.0, 2.5, 0.25, tr, 0.05, 2)
        elif vid in (8,):       # a lighthouse
            m.hip(W, D, z0 + 6.3, 2.0, "tiles" + rf, 0.4, 0, cy, tr)
            for q in range(6):
                m.lathe(4.6, -2.0, z0 + q * 2.1, [(1.75 - q * 0.13, 0), (1.62 - q * 0.13, 2.1)], "satin#F8F6F2" if q % 2 == 0 else "satin#C8282A", 24)
            m.cyl(4.6, -2.0, z0 + 12.6, 1.35, 0.18, "trim", seg=24); m.cyl(4.6, -2.0, z0 + 12.78, 0.75, 1.5, "beam", seg=16); m.lathe(4.6, -2.0, z0 + 14.28, [(1.1, 0), (0.6, 0.6), (0.05, 1.1)], "satin#C8282A", 24)
            for q in range(12):
                a = q * math.pi / 6; m.box(4.6 + math.cos(a) * 1.28, -2.0 + math.sin(a) * 1.28, z0 + 12.78, 0.04, 0.04, 0.8, "trim")
        else:
            m.hip(W, D, z0 + 6.3, 1.9, ("tiles" if vid != 27 else "metal") + rf, 0.45, 0, cy, tr)
            m.box(tx, door_y + 0.6, z0, tw, tw, th, wl); rows(tw, tw, door_y + 0.6, z0, 3, 3.0, 1, tx, sides=(0, 1, 3)); m.box(tx, door_y + 0.6, z0 + 9.0, tw + 0.2, tw + 0.2, 0.18, tr)
            m.hip(tw, tw, z0 + th + 0.16, 3.0 if vid in (7,) else 1.4, ("tiles" if vid != 27 else "metal") + rf, 0.35, tx, door_y + 0.6, tr)
            for side in range(4):
                m.face(side, tw, tw, tx, door_y + 0.6)
                if vid in (7, 12):
                    m.cyl(0, -0.05, z0 + 10.2, 0.85, 0.12, "satin#FBFBF6", "y", 24); m.box(0, -0.13, z0 + 10.2, 0.07, 0.03, 0.62, "trim"); m.box(0.2, -0.13, z0 + 10.17, 0.45, 0.03, 0.07, "trim")
                else:
                    m.window(0, z0 + 9.5, 1.6, 1.3, "satin#FAFAF6", (1, 0), None)
            m.off()
        if vid == 12:           # doors of the fire engines
            m.face(0, W, D, 0, cy)
            for k in range(2):
                m.box(-0.2 + k * 3.6, -0.13, z0, 3.0, 0.08, 3.0, "metal#D83028"); m.box(-0.2 + k * 3.6, -0.18, z0 + 1.6, 2.5, 0.04, 0.5, "window")
            m.off()
    else:                       # dome: a hall with columns
        HH = 5.6
        big = vid in (13, 14, 17, 30)
        m.box(0, cy, 0.12, W + 0.8, D + 0.8, 0.5, "concrete#E4DED2", 0.03); z0 = 0.62
        m.box(0, cy, z0, W, D, HH, wl); rows(W, D, cy, z0, 1, 3, 4, sides=(1, 2, 3), ww=1.2, wh=2.8)
        m.face(0, W, D, 0, cy); m.door(0, z0, 1.9, 3.2, tr)
        for s in (1, -1):
            for q in (2.7, 4.6):
                m.window(s * q, z0 + 0.9, 1.1, 2.9, "satin#FAFAF6", (1, 2), "concrete#EAE6DE")
        m.off()
        for q in range(5):
            m.box(0, door_y - 2.3 - q * 0.32 + 0.6, 0.12, 8.2, 0.34, 0.5 - q * 0.10, "concrete#EDE8DE", 0.01)
        for k in range(6):
            x = -3.6 + k * 1.44
            m.lathe(x, door_y - 1.45, z0, [(0.34, 0), (0.34, 0.14), (0.25, 0.22), (0.21, 3.9), (0.31, 4.08), (0.34, 4.25)], "concrete#F6F1E6", 16)
        m.box(0, door_y - 0.8, z0 + 4.25, 8.4, 2.2, 0.55, "concrete#F2ECE0", 0.03); m.box(0, door_y - 0.9, 0.12, 8.2, 1.8, 0.5, "concrete#EDE8DE")
        m.gable(2.2, 8.4, z0 + 4.8, 1.5, "tiles" + rf, "concrete#F6F1E6", 0.2, "y", 0, door_y - 0.8, 0.14, tr) if False else m.poly([(-4.3, z0 + 4.8), (4.3, z0 + 4.8), (0, z0 + 6.35)], "concrete#F2ECE0", 0.02, 2.3, "y", door_y - 1.95)
        m.poly([(-3.4, z0 + 4.95), (3.4, z0 + 4.95), (0, z0 + 6.1)], tr, 0, 0.05, "y", door_y - 2.0)
        m.parapet(W + 0.2, D + 0.2, z0 + HH, 0.4, "concrete#F2ECE0", "concrete#F6F1E6", 0, cy, floor="metal#C8C8C8")
        R = 3.0 if big else 2.7
        m.cyl(0, cy + 0.5, z0 + HH, R + 0.25, 1.3, "concrete#F2ECE0", seg=32)
        for k in range(12):
            a = k * math.pi / 6; m.at_(math.cos(a) * (R + 0.26), cy + 0.5 + math.sin(a) * (R + 0.26), 0, rz=math.degrees(a) + 90); m.box(0, 0, z0 + HH + 0.25, 0.7, 0.05, 0.85, "window")
        m.off(); m.dome(0, cy + 0.5, z0 + HH + 1.3, R, "metal" + hexc(tuple(min(1, v * 1.3) for v in roof)) if vid != 22 else "satin#2A9AA0", R * 0.95, 8, tr if vid != 9 else "satin#C8A050")
        m.lathe(0, cy + 0.5, z0 + HH + 1.25 + R * 0.95, [(0.5, 0), (0.42, 0.7), (0.1, 1.0), (0.03, 2.2)], tr, 14)
        if vid == 30:
            m.face(0, W, D, 0, cy); m.off(); m.cyl(0, door_y - 2.06, z0 + 5.45, 0.42, 0.08, "satin#FBFBF6", "y", 24)
    # what stands on the forecourt
    rnd = random.Random(vid)
    if ex == "flowers":
        for x in (-5.6, 5.6):
            m.flowers(x, -4.6, 2.6, 2.2); m.box(x, -3.4, 0.12, 2.8, 0.12, 0.18, "concrete#E4E0D8"); m.box(x, -5.8, 0.12, 2.8, 0.12, 0.18, "concrete#E4E0D8")
    elif ex == "tables":
        for k, (x, y) in enumerate([(-5.2, -3.4), (-2.6, -4.8), (2.8, -4.6), (5.3, -3.2)]):
            m.cyl(x, y, 0.12, 0.05, 0.75, "trim", seg=8); m.cyl(x, y, 0.85, 0.62, 0.05, "wood#C89A68", seg=20); m.cyl(x, y, 0.12, 0.03, 2.4, "satin#F0EEE8", seg=8); m.lathe(x, y, 2.35, [(1.45, 0), (0.05, 0.6)], tr if k % 2 else "satin#FBF6EC", 8, 1)
            for q in range(3):
                a = q * 2.1 + k; m.box(x + math.cos(a) * 0.95, y + math.sin(a) * 0.95, 0.12, 0.42, 0.42, 0.46, "satin#3A4048", 0.03)
    elif ex == "boat":
        for s, x in ((1, -5.0), (0.85, 5.0)):
            m.at_(x, -4.4, 0.55, rz=70); boat(m, s); m.off(); m.box(x, -5.4, 0.12, 1.4, 0.18, 0.5, "wood#8A6A48"); m.box(x, -3.4, 0.12, 1.4, 0.18, 0.5, "wood#8A6A48")
    elif ex == "stalls":
        for k in range(4):
            x = -5.7 + k * 3.8
            m.box(x, -4.6, 0.12, 2.5, 1.1, 0.95, "wood#B88A5C", 0.02)
            for sx in (1, -1):
                for y in (-5.25, -3.95):
                    m.box(x + sx * 1.2, y, 0.12, 0.08, 0.08, 2.3, "wood#8A6A48")
            for q in range(5):
                c = ["satin#D8322E", "satin#FBF8F2"][(q + k) % 2]; m.mesh([(x - 1.35 + q * 0.54, -3.75, 2.75), (x - 0.81 + q * 0.54, -3.75, 2.75), (x - 0.81 + q * 0.54, -5.55, 2.2), (x - 1.35 + q * 0.54, -5.55, 2.2)], [(0, 1, 2, 3)], c)
            for q in range(9):
                m.ball(x - 1.0 + (q % 5) * 0.5, -4.9 + (q // 5) * 0.4, 1.17, 0.15, "flat" + ["#E8762A", "#C8282A", "#6EA83A", "#F2C230"][(q + k) % 4], sub=1)
    elif ex == "trees":
        for x in (-6.0, 6.0):
            m.box(x, -4.8, 0.12, 1.7, 1.7, 0.35, "concrete#E4E0D8", 0.04); m.cyl(x, -4.8, 0.3, 0.13, 2.1, "bark#FFFFFF", seg=8, r2=0.08); cards(m, x, -4.8, 3.3, 1.35, 1.35, 1.3, 34, 1.6, "leaf_dark", rnd)
    elif ex == "cars":
        m.box(-5.4, -4.6, 0.12, 3.6, 5.0, 0.12, "satin#E8EAEE", 0.03); m.box(5.4, -4.6, 0.12, 3.6, 5.0, 0.12, "satin#E8EAEE", 0.03)
    elif ex == "mast":
        m.cyl(6.0, -4.6, 0.12, 0.09, 9.5, "satin#F0F2F4", seg=10); m.mesh([(6.08, -4.6, 9.4), (8.0, -4.5, 9.3), (8.0, -4.55, 8.2), (6.08, -4.6, 8.3)], [(0, 1, 2, 3)], tr)
        if vid in (27, 29):
            for q in range(9):
                z, w0, w1 = 6.0 + q * 1.7, 1.5 - q * 0.15, 1.5 - (q + 1) * 0.15
                c = "signal_red" if q % 2 else "satin#F4F4F4"
                for sx, sy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
                    m.bar((sx * w0 - 1, cy + 1 + sy * w0, z), (sx * w1 - 1, cy + 1 + sy * w1, z + 1.7), 0.11, c)
                    m.bar((sx * w0 - 1, cy + 1 + sy * w0, z), (-sx * w1 - 1, cy + 1 + sy * w1, z + 1.7) if (sx * sy > 0) else (sx * w1 - 1, cy + 1 - sy * w1, z + 1.7), 0.06, c)
            m.cyl(-1, cy + 1, 21.3, 0.06, 3.0, "satin#F4F4F4", seg=8); m.ball(-1, cy + 1, 24.4, 0.16, "beacon_r", sub=1)
            m.lathe(0, 0, 0, [(0.05, 0), (0.5, 0.12), (0.95, 0.42)], "satin#F0F2F4", 20); m.parts[-1].matrix_world = Matrix.Translation((0.2, cy + 0.2, 13.0)) @ Euler((1.2, 0, 0.5)).to_matrix().to_4x4()
    elif ex == "lights":
        for k in range(6):
            x = -6.6 + k * 2.64
            m.cyl(x, -5.6, 0.12, 0.07, 3.0, "trim", seg=8); m.ball(x, -5.6, 3.35, 0.26, "nightlamp", sub=2)
        m.box(0, door_y - 0.22, 4.2 if st == "flat" else 0.2, 6.0, 0.10, 0.12, "glow" + hexc(trim))
        if vid == 15:
            for z in (0.4, 4.4):
                m.box(0, door_y - 0.12, z, W + 1.0, 0.06, 0.10, "glow#F04CD0")
            m.box(0, cy - 1, 5.1, 5.0, 0.3, 1.8, "glow#8A50FF", 0.1, 2)
    elif ex == "tank":
        for x in (-5.4, 5.4):
            m.cyl(x, -4.6, 0.12, 1.5, 3.0, "panel#E4E8EC", seg=24, bevel=0.08); m.cyl(x, -4.6, 2.2, 1.53, 0.35, tr, seg=24)
    elif ex == "pumps":
        m.box(0, -4.8, 4.0, 11.0, 4.2, 0.45, tr, 0.06, 2)
        for x in (-3.4, 3.4):
            m.cyl(x, -4.8, 0.12, 0.18, 3.9, "satin#F2F2F0", seg=12); m.box(x + 1.0, -4.8, 0.12, 0.6, 0.9, 1.7, "satin#F4F6F8", 0.05, 2); m.box(x - 1.0, -4.8, 0.12, 0.6, 0.9, 1.7, "satin#F4F6F8", 0.05, 2)
    elif ex == "pool":
        m.box(0, -4.9, 0.12, 11.4, 4.2, 0.18, "paving#FFFFFF", 0.05); m.box(0, -4.9, 0.20, 10.4, 3.2, 0.12, "pool")
        for k in range(4):
            m.box(-4.5 + k * 3.0, -7.35, 0.12, 0.7, 0.9, 0.35, "satin#FBFBF8", 0.05)
    elif ex == "ferris":
        cx_, cy_, r = 3.9, -4.4, 5.2
        for s in (1, -1):
            for t_ in (1, -1):
                m.bar((cx_ + t_ * 2.6, cy_ + s * 0.9, 0.12), (cx_, cy_ + s * 0.7, r + 0.9), 0.20, "satin#F2F4F6")
        # (the wheel itself turns: model ferris_wheel)
        m.lathe(-4.6, -4.4, 0.12, [(2.3, 0), (2.3, 0.35), (2.2, 0.4)], tr, 24); m.lathe(-4.6, -4.4, 3.1, [(2.7, 0), (0.3, 1.5), (0.05, 2.2)], "satin#E8485A", 16, 1); m.cyl(-4.6, -4.4, 0.4, 0.3, 2.8, "satin#F8E8B0", seg=12)
        for k in range(8):
            a = k * math.pi / 4; m.bar((-4.6 + math.cos(a) * 1.8, -4.4 + math.sin(a) * 1.8, 0.4), (-4.6 + math.cos(a) * 1.8, -4.4 + math.sin(a) * 1.8, 3.2), 0.06, "chrome", round_=True); m.box(-4.6 + math.cos(a) * 1.8, -4.4 + math.sin(a) * 1.8, 1.1 + 0.3 * (k % 2), 0.7, 0.3, 0.4, "satin" + ["#FFFFFF", "#B87A4A", "#4A4A52", "#E8C070"][k % 4], 0.10, 2, rot=(0, 0, math.degrees(a) + 90))
    elif ex == "track":
        for k in range(8):
            for q in range(2):
                m.box(-6.6 + k * 1.9, -6.2 + q * 0.5, 0.12, 0.95, 0.5, 0.02, "satin#F8F8F8" if (k + q) % 2 else "trim"); m.box(-5.65 + k * 1.9, -6.2 + q * 0.5, 0.12, 0.95, 0.5, 0.02, "trim" if (k + q) % 2 else "satin#F8F8F8")
        for x in (-7, 7):
            m.cyl(x, -6.0, 0.12, 0.10, 4.2, "trim", seg=8)
        m.box(0, -6.0, 3.6, 14.2, 0.3, 0.9, tr, 0.05, 2)
    elif ex == "rink":
        m.box(0, -4.9, 0.12, 12.4, 4.8, 0.16, "satin#F4F6FA", 0.05); m.box(0, -4.9, 0.26, 11.8, 4.2, 0.05, "ice")
        for s in (1, -1):
            m.box(0, -4.9 + s * 2.35, 0.2, 12.4, 0.10, 0.85, tr); m.box(s * 6.2, -4.9, 0.2, 0.10, 4.8, 0.85, tr)
    # greenery at the corners
    for x, y in ((-7.2, 7.0), (7.2, 7.0), (-7.3, -7.2), (7.3, -7.2)):
        m.plant(x, y, 0.1, 0.6)
    m.done()


def boat(m, s):
    vs, fs = [], []
    n = 7
    for k in range(n):
        t = k / (n - 1); x = (-2.4 + 4.8 * t) * s; w = 0.95 * s * math.sqrt(max(0.0, 1 - max(0, t - 0.35) ** 2 / 0.4225)); z = 0.12 * t
        vs += [(x, -w, 0.75 * s + z), (x, -w * 0.62, 0.12), (x, 0, 0.0), (x, w * 0.62, 0.12), (x, w, 0.75 * s + z)]
    for k in range(n - 1):
        for q in range(4):
            fs.append((k * 5 + q, k * 5 + q + 1, k * 5 + 6 + q, k * 5 + 5 + q))
    fs.append((0, 1, 2, 3, 4))
    m.mesh(vs, fs, "satin#F6F6F2", smooth=50); m.mesh([(v[0], v[1] * 0.94, 0.62 * s) for i, v in enumerate(vs) if i % 5 in (0, 4)], [(k * 2, k * 2 + 1, k * 2 + 3, k * 2 + 2) for k in range(n - 1)], "wood#C89A68")
    for x in (-1.2, 0.2):
        m.box(x * s, 0, 0.62 * s, 0.35, 1.5 * s, 0.12, "wood#A87848")
    m.box(-2.5 * s, 0, 0.45, 0.35, 0.3, 0.75, "trim", 0.05, 2)


def ferris():
    m = B("ferris_wheel")
    r, n = 5.0, 12
    for s in (1, -1):
        for k in range(n * 2):
            a, b = k * math.pi / n, (k + 1) * math.pi / n
            for q in (r, r * 0.72):
                m.bar((math.cos(a) * q, s * 0.55, math.sin(a) * q), (math.cos(b) * q, s * 0.55, math.sin(b) * q), 0.10, "satin#F2F4F6")
        for k in range(n):
            a = k * 2 * math.pi / n; m.bar((0, s * 0.5, 0), (math.cos(a) * r, s * 0.55, math.sin(a) * r), 0.07, "satin#F2F4F6"); m.ball(math.cos(a) * r, s * 0.66, math.sin(a) * r, 0.10, "nightlamp", sub=1)
    m.cyl(0, 0, 0, 0.4, 1.7, "satin#E8485A", "y", 16)
    for k in range(n):
        a = k * 2 * math.pi / n; m.bar((math.cos(a) * r, -0.55, math.sin(a) * r), (math.cos(a) * r, 0.55, math.sin(a) * r), 0.07, "chrome", round_=True)
    m.done()
    for k, c in enumerate(["#E8485A", "#F2C230", "#3E8ADE", "#46B868"]):
        g = B(f"ferris_cabin_{k}"); g.box(0, 0, -1.35, 0.95, 0.9, 0.65, "satin" + c, 0.08, 2); g.box(0, 0, -0.35, 1.05, 1.0, 0.10, "satin" + c, 0.03)
        for sx in (1, -1):
            for sy in (1, -1):
                g.box(sx * 0.42, sy * 0.40, -0.75, 0.05, 0.05, 0.45, "satin#F4F4F4")
        g.bar((0, 0, -0.3), (0, 0, 0), 0.06, "chrome"); g.done()


def depot():
    m = B("depot")
    m.box(0, 0, 0, 15.9, 15.9, 0.1, "asphalt#D8D8DC", 0.02); m.box(0, 3.4, 0.1, 15.0, 8.2, 6.2, "metal#E4C48A"); m.box(0, 3.4, 0.1, 15.1, 8.3, 0.9, "concrete#A8A6A0", 0.02)
    m.gable(15.0, 8.2, 6.3, 1.7, "metal#8A5A3A", "metal#E4C48A", 0.3, "x", 0, 3.4, 0.16, "satin#5A4030")
    m.face(0, 15.0, 8.2, 0, 3.4)
    for k in range(4):
        x = -5.5 + k * 3.7
        m.box(x, -0.04, 0.95, 2.7, 0.10, 3.0, "metal#F2F2F0"); m.box(x, -0.35, 0.1, 2.9, 0.7, 0.85, "concrete#B8B6B0", 0.02); m.box(x, -0.12, 3.95, 3.0, 0.30, 0.30, "signal_red", 0.03)
        for s in (1, -1):
            m.box(x + s * 1.25, -0.74, 0.25, 0.22, 0.12, 0.6, "tyre")
        m.box(x, -0.3, 4.7, 0.6, 0.4, 0.12, "nightlamp", 0.02)
    m.box(0, -0.12, 5.2, 9.0, 0.12, 0.8, "satin#7A4A26", 0.03); m.off()
    for side in (1, 3):
        m.face(side, 15.0, 8.2, 0, 3.4)
        for x in (-2.4, 0, 2.4):
            m.window(x, 3.6, 1.6, 1.0, "satin#3A4048", (2, 0), None)
    m.off()
    for q in range(9):
        x, y, z = -6.6 + (q % 3) * 1.2, -5.4 + (q // 3 % 2) * 1.2, 0.1 + (q // 6) * 1.0
        m.box(x, y, z, 1.05, 1.05, 0.95, "wood#C89A64", 0.02)
    for q, c in enumerate(["#B8402E", "#2E6AA8", "#3E8A58"]):
        m.box(5.0, -5.6 + (q % 2) * 2.6, 0.1 + (q // 2) * 2.5, 5.0, 2.3, 2.45, "metal" + c, 0.03)
    m.done()


def clinic():
    m = B("clinic")
    m.box(0, 0, 0, 15.9, 15.9, 0.1, "paving#F6F6F4", 0.02); m.box(0, -5.6, 0.1, 9.0, 4.4, 0.02, "asphalt#D8D8DC")
    m.box(0, 3.0, 0.1, 13.6, 8.0, 6.4, "panel#F6F8FA"); m.parapet(13.7, 8.1, 6.5, 0.6, "satin#F4F6F8", "satin#D23A3A", 0, 3.0); m.box(-3.6, 4.0, 6.5, 5.0, 5.0, 3.0, "panel#F6F8FA"); m.parapet(5.1, 5.1, 9.5, 0.4, "satin#F4F6F8", "satin#D23A3A", -3.6, 4.0)
    for side in range(4):
        m.face(side, 13.6, 8.0, 0, 3.0); ln = 13.6 if side % 2 == 0 else 8.0; n = 6 if side % 2 == 0 else 3
        for f in range(2):
            for k in range(n):
                x = -ln / 2 + ln * (k + 0.5) / n
                if side == 0 and f == 0 and k in (2, 3):
                    continue
                m.window(x, 0.9 + f * 3.1, 1.6, 1.5, "satin#5A6672", (1, 0), None)
        m.box(0, -0.03, 3.35, ln, 0.05, 0.25, "satin#D23A3A")
    m.face(0, 13.6, 8.0, 0, 3.0); m.box(0, -0.05, 0.1, 3.8, 0.08, 2.7, "shopwindow"); m.off()
    m.box(0, -2.4, 3.0, 6.4, 3.0, 0.35, "satin#D23A3A", 0.05, 2)
    for s in (1, -1):
        m.cyl(s * 2.8, -3.6, 0.1, 0.14, 2.9, "satin#F4F6F8", seg=12)
    icon(m, 5, 3.4, -1.12, 5.3, 1.1, "glow#FF3030", 0.16)
    m.cyl(3.2, 4.2, 6.55, 2.7, 0.12, "concrete#8A8E94", seg=32); m.cyl(3.2, 4.2, 6.67, 2.3, 0.02, "satin#F8F8F8", seg=32); m.cyl(3.2, 4.2, 6.68, 2.1, 0.02, "concrete#8A8E94", seg=32)
    m.box(2.6, 4.2, 6.71, 0.3, 1.9, 0.01, "satin#F8F8F8"); m.box(3.8, 4.2, 6.71, 0.3, 1.9, 0.01, "satin#F8F8F8"); m.box(3.2, 4.2, 6.71, 1.0, 0.3, 0.01, "satin#F8F8F8")
    for x in (-6.4, 6.4):
        m.flowers(x, -5.0, 2.0, 2.6); m.plant(x, -7.2, 0.1, 0.55)
    m.done()


def defs():
    s = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../scripts/core/venues.gd"), encoding="utf8").read()
    out = {}
    for line in s.splitlines():
        q = re.match(r"\s*(\d+): \{(.*)\},?$", line)
        if q:
            d = {k: v for k, v in re.findall(r'"(style|extra|rule)": "(\w+)"', q[2])}
            for k, a, b, c in re.findall(r'"(wall|roof|trim)": Color\(([\d.]+), ([\d.]+), ([\d.]+)\)', q[2]):
                d[k] = (float(a), float(b), float(c))
            out[int(q[1])] = d
    return out


if __name__ == "__main__":
    clear()
    what = sys.argv[-1]
    if what == "houses":
        for t in PAL:
            for k in range(HOUSES):
                house(t, k)
    elif what == "garages":
        for t in range(6):
            garage(t)
        ferris(); depot(); clinic()
    else:
        for vid, d in defs().items():
            venue(vid, d)
    export(what + ".glb")
