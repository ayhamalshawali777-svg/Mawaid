from make_icon import *
from PIL import ImageFont
W, H = 2048, 1000
bg = vgrad(W, H, (46, 134, 214, 255), (20, 52, 124, 255))
bg = over(bg, radial(W, H, (int(W*0.75), int(H*0.15)), int(W*0.7), (140, 215, 255), 0.6), radial(W, H, (0, H), int(W*0.5), (70, 230, 170), 0.3))
g = Image.new("RGBA", (W, H), (0, 0, 0, 0)); gd = ImageDraw.Draw(g)
for i in range(0, 2100, 64):
    gd.line([i, 0, i, H], fill=(255, 255, 255, 14), width=3)
for i in range(0, 1100, 64):
    gd.line([0, i, W, i], fill=(255, 255, 255, 14), width=3)
bg = over(bg, g)
fg = build("fg")                      # 2048 x 2048 canvas
fgs = fg.resize((int(2048*0.58), int(2048*0.58)), Image.LANCZOS)
# crop the artwork region (tile spans about y 200..860 of 1024)
crop = fgs.crop((int(120*2*0.58), int(190*2*0.58), int(905*2*0.58), int(900*2*0.58)))
bg.alpha_composite(crop, (W - crop.size[0] - 60, (H - crop.size[1]) // 2))
d = ImageDraw.Draw(bg)
def font(name, size): return ImageFont.truetype("/usr/share/fonts/opentype/inter/" + name, size)
f1 = font("InterDisplay-Black.otf", 190)
f2 = font("Inter-SemiBold.otf", 62)
x = 90
for i, (txt, y, col) in enumerate((("PIT STOP", 250, (255, 255, 255, 255)), ("CITY", 430, (255, 205, 60, 255)))):
    d.text((x + 6, y + 10), txt, font=f1, fill=(8, 18, 48, 150))
    d.text((x, y), txt, font=f1, fill=col)
d.text((x + 4, 700), "Build roads. Serve cars.", font=f2, fill=(220, 236, 255, 255))
d.text((x + 4, 776), "Keep the city moving.", font=f2, fill=(220, 236, 255, 255))
bg.resize((1024, 500), Image.LANCZOS).convert("RGB").save("out/feature_1024x500.png")
print("ok")
