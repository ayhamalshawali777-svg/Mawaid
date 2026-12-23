from make_icon import *
from PIL import ImageFont
sq = Image.open("out/icon_1024_square.png").convert("RGBA")
W, H = 2048, 1000
bg = Image.open("out/icon_1024_square.png").convert("RGBA").resize((W, W), Image.LANCZOS).crop((0, 560, W, 560 + H))
bg = bg.filter(ImageFilter.GaussianBlur(14))
dark = Image.new("RGBA", (W, H), (8, 10, 30, 150)); bg = Image.alpha_composite(bg, dark)
card = rounded(sq.resize((820, 820), Image.LANCZOS), 190)
sh = Image.new("RGBA", (W, H), (0, 0, 0, 0)); sh.paste(card, (W - 820 - 110, 90))
bg = Image.alpha_composite(bg, shadow_ := Image.new("RGBA", (W, H), (0, 0, 0, 0)))
m = sh.split()[3].filter(ImageFilter.GaussianBlur(30)); s2 = Image.new("RGBA", (W, H), (0, 0, 0, 0)); s2.putalpha(m.point(lambda v: int(v * .6)))
bg = Image.alpha_composite(bg, s2); bg.alpha_composite(card, (W - 820 - 110, 90))
d = ImageDraw.Draw(bg)
F = lambda n, s: ImageFont.truetype("/usr/share/fonts/opentype/inter/" + n, s)
for txt, y, col in (("PIT STOP", 230, (255, 255, 255, 255)), ("CITY", 420, (255, 190, 60, 255))):
    d.text((106, y + 10), txt, font=F("InterDisplay-Black.otf", 190), fill=(0, 0, 0, 140)); d.text((100, y), txt, font=F("InterDisplay-Black.otf", 190), fill=col)
d.text((104, 700), "Build roads. Serve cars.", font=F("Inter-SemiBold.otf", 62), fill=(230, 238, 255, 255))
d.text((104, 776), "Keep the city moving.", font=F("Inter-SemiBold.otf", 62), fill=(230, 238, 255, 255))
bg.resize((1024, 500), Image.LANCZOS).convert("RGB").save("out/feature_1024x500.png")
