"""Setzt die Steam-Bilder zusammen (braucht Pillow): python art/build_steam.py <Ordner mit den Bildern aus dev/keyart>"""
import sys, os
from PIL import Image, ImageDraw, ImageFilter, ImageChops
src, out = sys.argv[1], os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "steam")
logo = Image.open(src + "/logo_roh.png").convert("RGBA")
logo = logo.crop(logo.getbbox())
logo.resize((1280, round(logo.height * 1280 / logo.width)), Image.LANCZOS).save(out + "/logo.png")


def with_logo(name, size, width, y, target):
    im = Image.open(f"{src}/{name}.png").convert("RGBA").resize(size, Image.LANCZOS)
    dark = Image.new("L", (1, size[1]))  # oben leicht abdunkeln, damit der Schriftzug trägt
    for i in range(size[1]):
        dark.putpixel((0, i), int(150 * max(0, 1 - i / (size[1] * .55))))
    im.paste((38, 18, 52, 255), (0, 0), dark.resize(size))
    l = logo.resize((width, round(logo.height * width / logo.width)), Image.LANCZOS)
    x = (size[0] - width) // 2
    sh = Image.new("RGBA", size)
    sh.paste((10, 5, 20, 210), (x, y + 8), l.getchannel("A"))
    im = Image.alpha_composite(im, sh.filter(ImageFilter.GaussianBlur(12)))
    im.alpha_composite(l, (x, y))
    im.convert("RGB").save(f"{out}/{target}")


with_logo("cover", (600, 900), 500, 60, "cover_600x900.png")
with_logo("breit", (920, 430), 330, 12, "breitbild_920x430.png")
Image.open(src + "/hero.png").convert("RGB").save(out + "/hintergrund_3840x1240.png")
n = 1024
bg = Image.new("RGB", (1, n))
for i in range(n):
    t = i / n
    bg.putpixel((0, i), tuple(round(a + (b - a) * t) for a, b in zip((74, 178, 196), (16, 52, 84))))
bg = bg.resize((n, n)).convert("RGBA")
car = Image.open(src + "/icon_roh.png").convert("RGBA")
car = car.crop(car.getbbox())
k = 930 / max(car.size)
car = car.resize((round(car.width * k), round(car.height * k)), Image.LANCZOS)
pos = ((n - car.width) // 2, (n - car.height) // 2)
sh = Image.new("RGBA", (n, n))
sh.paste((0, 10, 25, 170), (pos[0], pos[1] + 26), car.getchannel("A"))
bg = Image.alpha_composite(bg, sh.filter(ImageFilter.GaussianBlur(22)))
bg.alpha_composite(car, pos)
mask = Image.new("L", (n, n))
ImageDraw.Draw(mask).rounded_rectangle((0, 0, n - 1, n - 1), 190, fill=255)
bg.putalpha(mask)
bg.resize((512, 512), Image.LANCZOS).save(out + "/icon.png")
root = os.path.dirname(out)
bg.resize((256, 256), Image.LANCZOS).save(root + "/icon.png")
bg.resize((256, 256), Image.LANCZOS).save(root + "/icon.ico", sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])
