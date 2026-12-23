"""Baut die Handyversion nach build/web: python art/build_web.py
Braucht die Web-Exportvorlagen von Godot 4.8. Der Ordner lässt sich auf jeden Webspace mit HTTPS legen."""
import json, os, shutil, subprocess, sys, time
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.environ.get("GODOT") or open(os.path.join(ROOT, "art", "godot_pfad.txt"), encoding="utf-8").read().strip()  # Pfad zur Godot-Konsolenversion
OUT = os.path.join(ROOT, "build", "web")
version = time.strftime("%Y%m%d%H%M%S")
shutil.rmtree(OUT, ignore_errors=True)
os.makedirs(OUT)
open(os.path.join(ROOT, "build", ".gdignore"), "w").close()
base = f"game_{version}"
r = subprocess.run([GODOT, "--headless", "--path", ROOT, "--export-release", "Handy", os.path.join(OUT, base + ".html")], capture_output=True, text=True, encoding="utf-8", errors="replace")
if not os.path.exists(os.path.join(OUT, base + ".wasm")) or "SCRIPT ERROR" in r.stdout + r.stderr:
    sys.exit(r.stdout[-3000:] + r.stderr[-3000:])
os.replace(os.path.join(OUT, base + ".html"), os.path.join(OUT, "index.html"))
for name in os.listdir(OUT): # von Godot erzeugte Bilder, die die eigene Hülle nicht braucht
    if name.endswith(".png"):
        os.remove(os.path.join(OUT, name))
icon = Image.open(os.path.join(ROOT, "icon.png")).convert("RGBA")
for size in (180, 192, 512):
    icon.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, f"icon-{size}.png"))
full = Image.new("RGBA", (512, 512), (15, 17, 25, 255)) # Android schneidet den Rand rund ab
small = icon.resize((400, 400), Image.LANCZOS)
full.alpha_composite(small, (56, 56))
full.convert("RGB").save(os.path.join(OUT, "icon-rund-512.png"))
flat = Image.new("RGBA", (180, 180), (15, 17, 25, 255))
flat.alpha_composite(icon.resize((180, 180), Image.LANCZOS))
flat.convert("RGB").save(os.path.join(OUT, "icon-180.png"))
Image.open(os.path.join(ROOT, "textures_handy", "titel.png")).convert("RGB").resize((1280, 720), Image.LANCZOS).save(os.path.join(OUT, "laden.jpg"), quality=78)
logo = Image.open(os.path.join(ROOT, "ui", "logo.png")).convert("RGBA")
logo.thumbnail((640, 640), Image.LANCZOS)
logo.save(os.path.join(OUT, "logo.png"), optimize=True)
json.dump({
    "name": "MoneyInc", "short_name": "MoneyInc", "description": "Vom Schrottplatz zum Imperium", "lang": "de",
    "id": "./", "start_url": "./", "scope": "./", "display": "fullscreen", "display_override": ["fullscreen", "standalone"], "orientation": "any",
    "background_color": "#0f1119", "theme_color": "#0f1119", "categories": ["games"],
    "icons": [{"src": "icon-192.png", "sizes": "192x192", "type": "image/png"}, {"src": "icon-512.png", "sizes": "512x512", "type": "image/png"},
              {"src": "icon-rund-512.png", "sizes": "512x512", "type": "image/png", "purpose": "maskable"}],
}, open(os.path.join(OUT, "manifest.webmanifest"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
index = os.path.join(OUT, "index.html")
page = open(index, encoding="utf-8").read()
open(index, "w", encoding="utf-8", newline="\n").write(page.replace("@VERSION@", version))
files = ["./"] + sorted(n for n in os.listdir(OUT) if n != "index.html")
sw = open(os.path.join(ROOT, "web", "sw.js"), encoding="utf-8").read()
open(os.path.join(OUT, "sw.js"), "w", encoding="utf-8", newline="\n").write(sw.replace("@VERSION@", version).replace("@FILES@", json.dumps(files)))
open(os.path.join(OUT, ".nojekyll"), "w").close()
for n in sorted(os.listdir(OUT)):
    print(f"{os.path.getsize(os.path.join(OUT, n)) / 1048576:7.2f} MB  {n}")
