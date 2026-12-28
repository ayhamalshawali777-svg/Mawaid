"""Street furniture, people, building-site things.   blender -b -P tools/art3d/props.py"""
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
from buildings import B, icon, boat, cards


def person(k, shirt, trousers, hair, skin, helmet=False):
    b = B(f"person_{k}")          # without legs: those swing
    b.lathe(0, 0, 0.82, [(0.13, 0), (0.17, 0.05), (0.165, 0.25), (0.20, 0.48), (0.16, 0.58), (0.06, 0.62)], shirt, 12)
    b.cyl(0, 0, 1.42, 0.05, 0.1, skin, seg=8); b.ball(0, 0, 1.62, 0.125, skin, sy=0.95, sz=1.15)
    if helmet:
        b.lathe(0, 0, 1.66, [(0.19, 0), (0.145, 0.02), (0.13, 0.09), (0.03, 0.15)], "machine", 14); b.box(0, 0, 0.98, 0.42, 0.36, 0.05, "glow#C8F020"); b.box(0, 0, 1.2, 0.42, 0.36, 0.04, "satin#E8E8E8")
    else:
        b.ball(-0.02, 0, 1.68, 0.135, hair, sz=0.85)
    b.ball(0.12, 0, 1.6, 0.025, skin, sub=1); b.done()
    a = B(f"arm_{k}"); a.bar((0, 0, 0), (0, 0, -0.32), 0.09, shirt, round_=True); a.bar((0, 0, -0.30), (0.05, 0, -0.56), 0.065, skin, round_=True); a.done()
    l = B(f"leg_{k}"); l.bar((0, 0, 0.03), (0, 0, -0.78), 0.135, trousers, round_=True); l.box(0.05, 0, -0.86, 0.26, 0.10, 0.09, "trim", 0.03, 2); l.done()


def main():
    clear()
    looks = [("#D8403C", "#2A3650", "#2A1C14", "#D8A480"), ("#3E78D0", "#4A4A52", "#5A3A20", "#B07850"), ("#F0B830", "#38445A", "#1A1614", "#8A5A3C"), ("#48A068", "#6A5A48", "#8A6030", "#E8BC98"), ("#9A5AC0", "#22262E", "#C8A050", "#D8A480"), ("#F2F2EE", "#3A5A88", "#241A14", "#6A4430")]
    for k, (a, b, c, d) in enumerate(looks):
        person(k, "flat" + a, "flat" + b, "flat" + c, "flat" + d)
    person("w", "cone", "flat#2A3A5A", "flat#2A1C14", "flat#D8A480", True)
    m = B("dog"); m.box(0, 0, 0.24, 0.52, 0.18, 0.2, "flat#9A6A3C", 0.06, 2); m.box(0.33, 0, 0.40, 0.2, 0.15, 0.17, "flat#9A6A3C", 0.05, 2); m.box(0.45, 0, 0.42, 0.12, 0.09, 0.08, "flat#4A3220", 0.02)
    for x in (-0.2, 0.2):
        for y in (-0.06, 0.06):
            m.box(x, y, 0, 0.06, 0.05, 0.27, "flat#8A5C32")
    m.bar((-0.25, 0, 0.4), (-0.42, 0, 0.56), 0.05, "flat#9A6A3C", round_=True); m.done()
    m = B("bird"); m.ball(0, 0, 0, 0.16, "flat#F4F4F6", sx=1.7, sy=0.7, sz=0.7); m.ball(0.26, 0, 0.05, 0.08, "flat#F4F4F6", sub=1); m.bar((0.3, 0, 0.05), (0.42, 0, 0.03), 0.035, "flat#F0A020"); m.mesh([(-0.2, 0.05, 0), (-0.2, -0.05, 0), (-0.45, -0.1, 0), (-0.45, 0.1, 0)], [(0, 1, 2, 3)], "flat#5A6068"); m.done()
    m = B("wing"); m.mesh([(0.12, 0, 0), (-0.14, 0, 0), (-0.10, 0.4, 0.03), (0.10, 0.38, 0.03), (-0.14, 0.72, 0)], [(0, 1, 2, 3), (3, 2, 4)], "flat#D8DCE2"); m.done()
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
