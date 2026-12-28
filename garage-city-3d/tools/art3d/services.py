"""The hospital, the fire station, the fire engine and their crews.   blender -b -P tools/art3d/services.py
Both buildings have a bay door at x = -4 and x = +4: exactly behind the two road tiles in front of them."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
from buildings import B, icon
from vehicles import truck_cab, chassis, lorry_axles, wheel, TRIM, CHROME, GLASS
from props import person

WHITE, RED = "satin#F4F6F8", "satin#C8202A"


def halls(m, W, D, cy, w, h, mat, base, deep=7.0):
    """The block with two real halls in it, open to the front."""
    front = cy - D / 2
    for bh, x0, mt in ((base[0], 0.05, base[1]), ):
        ob = m.box(0, cy, 0.1, W + x0 * 2, D + x0 * 2, bh, mt, 0.0)
        m.cut(ob, *[m.box(x, front, 0.0, w, 4.0, bh + 1, "trim") for x in (-4, 4)])
    ob = m.box(0, cy, 0.1, W, D, base[2], mat)
    m.cut(ob, *[m.box(x, front + deep / 2 - 0.5, 0.0, w, deep + 1.0, 0.1 + h, "panel#C9CDD2") for x in (-4, 4)])
    for x in (-4, 4):
        m.box(x, front + deep / 2, 0.1, w, deep, 0.025, "concrete#B4B4B0")
        m.box(x, front + deep - 0.03, 0.12, w, 0.05, h - 0.02, "panel#D8DCE0")
        for y in (1.6, 4.6):
            m.box(x, front + y, h + 0.02, 0.35, 1.8, 0.06, "lamp_white")


def bay(m, x, w, h, frame, leaf):
    """The frame of an open bay door, its leaf rolled up."""
    m.box(x, 0.04, h - 0.16, w, 0.10, 0.26, leaf)
    for s in (1, -1):
        m.box(x + s * (w / 2 + 0.14), -0.08, 0.1, 0.28, 0.24, h + 0.12, frame, 0.02)
    m.box(x, -0.10, 0.1 + h, w + 0.56, 0.28, 0.30, frame, 0.03)
    m.box(x, -0.32, h + 0.55, 0.6, 0.4, 0.10, "nightlamp", 0.02)


def drive(m, x, y0, y1, w):
    m.box(x, (y0 + y1) / 2, 0.1, w, abs(y1 - y0), 0.02, "asphalt#D8D8DC")
    for s in (1, -1):
        m.box(x + s * (w / 2 - 0.12), (y0 + y1) / 2, 0.12, 0.10, abs(y1 - y0) * 0.96, 0.006, "line")


def helipad(m, x, y, z, r):
    m.cyl(x, y, z, r, 0.16, "concrete#7E848C", seg=36); m.cyl(x, y, z + 0.16, r * 0.88, 0.012, WHITE, seg=36); m.cyl(x, y, z + 0.17, r * 0.80, 0.012, "concrete#7E848C", seg=36)
    for s in (1, -1):
        m.box(x + s * r * 0.26, y, z + 0.185, r * 0.14, r * 0.95, 0.01, WHITE)
    m.box(x, y, z + 0.185, r * 0.5, r * 0.14, 0.01, WHITE)
    for k in range(8):
        a = math.pi / 4 * k
        m.cyl(x + math.cos(a) * r * 0.96, y + math.sin(a) * r * 0.96, z + 0.16, 0.10, 0.12, "nightlamp", seg=8)


def hospital():
    m = B("hospital")
    W, D, cy, F = 15.0, 8.0, 3.4, 3.3
    front = cy - D / 2
    wall, band = "panel#F4F7FA", "satin#2F8F9A"
    m.box(0, 0, 0, 15.9, 15.9, 0.1, "paving#F2F2EE", 0.02)
    for x in (-4, 4):
        drive(m, x, -7.95, front, 4.0)
        m.box(x, -5.6, 0.122, 0.45, 1.7, 0.006, "signal_red"); m.box(x, -5.6, 0.123, 1.7, 0.45, 0.006, "signal_red")
    # the wide lower block and the ward tower on it
    halls(m, W, D, cy, 3.1, 3.05, wall, (0.45, "concrete#A4A6A8", F * 2))
    m.parapet(W + 0.1, D + 0.1, 0.1 + F * 2, 0.55, WHITE, band, 0, cy)
    tw, td, ty = 8.4, 6.0, cy + 0.7
    z1 = 0.1 + F * 2
    m.box(0, ty, z1, tw, td, F * 1.75, wall); m.parapet(tw + 0.1, td + 0.1, z1 + F * 1.75, 0.45, WHITE, band, 0, ty)
    for side in range(4):
        m.face(side, W, D, 0, cy); ln = W if side % 2 == 0 else D
        n = 7 if side % 2 == 0 else 4
        for f in range(2):
            if side == 0 and f == 0:
                continue
            for k in range(n):
                m.window(-ln / 2 + ln * (k + 0.5) / n, 1.0 + f * F, 1.5, 1.55, "satin#5A6672", (1, 0), None)
        m.box(0, -0.04, F + 0.1, ln, 0.07, 0.34, band)
    m.face(0, W, D, 0, cy)
    for x in (-4, 4):
        bay(m, x, 3.1, 3.05, RED, "metal#EEF1F4")
    m.box(0, -0.05, 0.1, 3.4, 0.08, 2.75, "shopwindow")
    for x in (-1.7, -0.02, 1.7):
        m.box(x, -0.10, 0.1, 0.09, 0.10, 2.75, "satin#5A6672")
    for s in (1, -1):
        m.window(s * 6.75, 1.0, 1.0, 1.5, "satin#5A6672", (0, 0), None)
    for side in range(4):
        m.face(side, tw, td, 0, ty); ln = tw if side % 2 == 0 else td
        for k in range(3 if side % 2 else 4):
            nn = 3 if side % 2 else 4
            if side == 0 and k in (1, 2):
                continue
            m.window(-ln / 2 + ln * (k + 0.5) / nn, z1 + 1.0, 1.35, 1.5, "satin#5A6672", (1, 0), None)
    m.off()
    # the big cross on the tower, the canopy over the entrance
    m.box(0, ty - td / 2 - 0.06, z1 + 0.9, 3.7, 0.14, 3.7, RED, 0.06, 2)
    icon(m, 5, 0, ty - td / 2 - 0.2, z1 + 2.75, 2.05, "lamp_white", 0.16)
    m.box(0, front - 1.25, 2.95, 4.3, 2.5, 0.26, band, 0.05, 2); m.box(0, front - 2.52, 2.92, 4.3, 0.06, 0.32, WHITE)
    for s in (1, -1):
        m.cyl(s * 1.8, front - 2.2, 0.1, 0.09, 2.85, "chrome", seg=12); m.box(s * 1.0, front - 1.2, 2.88, 0.5, 0.5, 0.07, "nightlamp", 0.02)
        m.flowers(s * 1.25, -6.3, 0.9, 2.0, ("#F4F0F4", "#E8485A", "#8AC8E8"))
        m.hedge((s * 7.4, -7.4), (s * 7.4, -1.4), 0.75, 0.5); m.plant(s * 1.35, -4.4, 0.1, 0.42)
        m.box(s * 5.7, cy + 0.6, z1 + 0.05, 1.9, 1.5, 0.5, "panel#D6D9DC", 0.04)
    m.ac(-5.7, cy - 2.2, z1 + 0.05, 1.1); m.ac(5.7, cy - 2.2, z1 + 0.05, 1.1)
    helipad(m, 0, ty, z1 + F * 1.75 + 0.42, 2.65)
    m.done()


def flame(m, x, y, z, s, mat, th=0.2):
    pts = [(0.0, 0.95), (0.30, 0.45), (0.36, 0.10), (0.52, 0.28), (0.62, -0.15), (0.50, -0.55), (0.20, -0.80), (-0.20, -0.80), (-0.50, -0.55), (-0.60, -0.10), (-0.42, 0.30), (-0.30, 0.10), (-0.16, 0.50)]
    m.poly([(x + a * s, z + b * s) for a, b in pts], mat, 0.02, th, "y", y - th / 2)


def firestation():
    m = B("firestation")
    W, D, H, cy = 15.0, 8.0, 5.6, 3.4
    front = cy - D / 2
    brick, stone = "brick#F0C8B8", "concrete#EAE4DA"
    m.box(0, 0, 0, 15.9, 15.9, 0.1, "concrete#CFCDC8", 0.02)
    for x in (-4, 4):
        drive(m, x, -7.95, front, 4.6)
        for k in range(4):                                  # keep clear: yellow hatching
            m.box(x - 1.5 + k, -6.9, 0.122, 0.22, 1.5, 0.006, "satin#F2B81C", rot=(0, 0, 35))
    halls(m, W, D, cy, 4.1, 3.85, brick, (0.6, "concrete#9C9A96", H), 7.4)
    m.box(0, cy, H - 0.75, W + 0.12, D + 0.12, 0.22, stone, 0.02)
    m.parapet(W + 0.1, D + 0.1, 0.1 + H, 0.7, brick, stone, 0, cy)
    m.face(0, W, D, 0, cy)
    for x in (-4, 4):
        bay(m, x, 4.1, 3.85, stone, "metal#C8202A")
    m.door(0, 0.1, 1.05, 2.2, "satin#7A1418", "satin#F4F0E8")
    m.window(0, 3.1, 1.3, 1.2, "satin#F4F0E8", (1, 1), "concrete#EAE4DA")
    for s in (1, -1):
        m.box(s * 7.15, -0.02, 0.1, 0.5, 0.18, H, stone, 0.02)
    for side in (1, 2, 3):
        m.face(side, W, D, 0, cy); ln = W if side == 2 else D
        n = 5 if side == 2 else 3
        for k in range(n):
            m.window(-ln / 2 + ln * (k + 0.5) / n, 1.9, 1.5, 1.7, "satin#F4F0E8", (1, 1), "concrete#EAE4DA")
    m.off()
    # the gable with the flame over the door
    m.poly([(-2.6, H + 0.1), (2.6, H + 0.1), (2.6, H + 1.0), (0, H + 2.7), (-2.6, H + 1.0)], brick, 0.02, 0.5, "y", front - 0.12)
    for s in (1, -1):
        m.bar((s * 2.75, front + 0.13, H + 0.98), (0, front + 0.13, H + 2.82), 0.62, stone, 0.16)
    m.cyl(0, front - 0.16, H + 1.22, 0.92, 0.14, "satin#F8F6F0", "y", 32, bevel=0.03); flame(m, 0, front - 0.26, H + 1.2, 0.72, RED, 0.12); flame(m, 0, front - 0.33, H + 1.0, 0.38, "satin#FFC020", 0.06)
    # the hose tower with the siren
    x, y, t = 5.3, cy + 1.9, 3.2
    m.box(x, y, 0.1, t, t, 12.2, brick); m.box(x, y, 11.0, t + 0.12, t + 0.12, 0.25, stone, 0.02); m.hip(t, t, 12.45, 1.7, "tiles#8E3A2E", 0.35, x, y, "satin#F4F0E8")
    for side in range(4):
        m.face(side, t, t, x, y)
        for z in (6.6, 8.9):
            m.window(0, z, 0.9, 1.4, "satin#F4F0E8", (1, 1), "concrete#EAE4DA")
    m.off()
    m.cyl(x, y, 14.0, 0.06, 0.7, "steel", seg=8); m.lathe(x, y, 14.6, [(0.10, 0), (0.42, 0.1), (0.46, 0.25), (0.10, 0.36)], RED, 16)
    # skylights, a flagpole, hydrant, tyres of hoses
    for k in range(3):
        m.box(-5.0 + k * 2.6, cy + 0.6, H + 0.12, 1.9, 1.7, 0.4, "panel#D8DCE0", 0.04); m.box(-5.0 + k * 2.6, cy + 0.6, H + 0.52, 1.6, 1.4, 0.05, "window")
    m.cyl(0, -6.6, 0.1, 0.07, 7.4, WHITE, seg=10); m.ball(0, -6.6, 7.55, 0.14, "gold"); m.box(0.72, -6.6, 6.3, 1.35, 0.03, 0.85, RED)
    m.cyl(0, -6.6, 0.1, 0.45, 0.35, stone, seg=20, bevel=0.03)
    for s in (1, -1):
        m.plant(s * 0.95, -1.4, 0.1, 0.42)
        m.lathe(s * 7.2, -7.2, 0.1, [(0.16, 0), (0.16, 0.5), (0.20, 0.52), (0.18, 0.66), (0.05, 0.78)], RED, 12); m.cyl(s * 7.2, -7.2, 0.45, 0.08, 0.5, RED, "x", 10)
    m.done()


def engine():
    m = Model("firetruck")
    red = "truck_red"
    truck_cab(m, 2.55, red, 2.35, 2.75, 2.3, 0.5); chassis(m, 7.0, -0.2)
    m.box(-1.25, 0, 0.72, 5.1, 2.36, 1.95, red, 0.06, 2)                       # the body with its lockers
    m.box(1.36, 0, 0.9, 0.12, 2.1, 1.7, TRIM)
    for s in (1, -1):
        y = s * 1.185
        for k in range(3):
            x = 0.45 - k * 1.62
            m.box(x, y, 1.12, 1.42, 0.03, 1.28, "metal#D8DCE0", 0.01)
            for q in range(7):
                m.box(x, y + s * 0.016, 1.2 + q * 0.17, 1.38, 0.012, 0.02, "seam")
            m.box(x, y + s * 0.02, 1.13, 0.4, 0.03, 0.05, TRIM)
        m.box(0.0, y + s * 0.004, 0.86, 5.05, 0.03, 0.16, "satin#F8F8F4"); m.box(2.55, s * 1.183, 1.02, 2.15, 0.02, 0.16, "satin#F8F8F4")
        m.box(-3.82, s * 1.0, 0.95, 0.05, 0.22, 0.5, "lamp_red", 0.01)
        m.box(3.1, s * 0.6, 2.75, 0.34, 0.85, 0.15, "beacon_l", 0.04, 2)
        m.box(-3.6, s * 0.95, 2.67, 0.22, 0.22, 0.14, "beacon_l", 0.03)
        m.box(0.2, s * 1.1, 2.67, 0.1, 0.05, 0.22, CHROME); m.box(-1.25, s * 1.12, 2.86, 5.0, 0.05, 0.05, CHROME)
        for k in range(4):
            m.box(0.9 - k * 1.45, s * 1.12, 2.67, 0.05, 0.05, 0.2, CHROME)
        m.box(-3.83, s * 0.35, 0.8, 0.03, 0.10, 1.7, "satin#F2D21C")
    # the ladder on its turntable
    m.cyl(-2.7, 0, 2.67, 0.55, 0.22, TRIM, seg=20); m.box(-2.7, 0, 2.88, 0.7, 0.8, 0.25, "metal#C8CCD0", 0.03)
    for s in (1, -1):
        m.box(0.1, s * 0.36, 3.12, 6.6, 0.07, 0.10, "metal#E4E7EA"); m.box(0.1, s * 0.36, 3.34, 6.6, 0.05, 0.05, "metal#E4E7EA")
        for k in range(10):
            m.box(-3.0 + k * 0.7, s * 0.36, 3.2, 0.04, 0.04, 0.16, "metal#E4E7EA")
    for k in range(17):
        m.box(-3.05 + k * 0.4, 0, 3.15, 0.05, 0.7, 0.05, "metal#E4E7EA")
    m.box(2.9, 0, 2.9, 0.12, 0.9, 0.24, TRIM)
    m.cyl(-3.86, 0, 1.75, 0.42, 0.12, "satin#C0303A", "x", 20); m.cyl(-3.9, 0, 1.75, 0.18, 0.12, CHROME, "x", 14)
    m.box(-3.85, 0, 0.55, 0.2, 2.3, 0.2, TRIM, 0.03)
    m.done()
    lorry_axles("firetruck_w", (2.6, -2.0), 1.02, 0.5)


def crews():
    person("m", "flat#E8F4F4", "flat#1F6E78", "flat#3A2618", "flat#D8A480")         # paramedic
    person("f", "flat#C8A648", "flat#B08E3A", "flat#1A1A1A", "flat#D09A78", True)   # firefighter
    m = Model("stretcher")
    m.box(0, 0, 0.72, 1.9, 0.62, 0.10, "satin#F4F6F8", 0.03, 2); m.box(-0.1, 0, 0.82, 1.35, 0.56, 0.10, "satin#C8202A", 0.03, 2); m.box(0.72, 0, 0.82, 0.32, 0.44, 0.10, "satin#FFFFFF", 0.04, 2)
    for s in (1, -1):
        m.bar((-0.7, s * 0.26, 0.72), (0.6, s * 0.26, 0.14), 0.04, CHROME); m.bar((0.6, s * 0.26, 0.72), (-0.7, s * 0.26, 0.14), 0.04, CHROME)
        for x in (-0.7, 0.6):
            m.cyl(x, s * 0.26, 0.09, 0.09, 0.05, "tyre", "y", 12)
    m.done()


if __name__ == "__main__":
    clear()
    hospital(); firestation(); engine(); crews()
    export("services.glb")
