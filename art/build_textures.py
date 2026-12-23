"""Berechnet alle Texturen (nahtlos kachelbar) nach textures/. Aufruf (nutzt das numpy aus Blender):
blender --background --factory-startup --python art/build_textures.py"""
import os
import struct
import zlib
import numpy as np

N = 1024
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "textures")
rng = np.random.default_rng(42)
fx, fy = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N)
FR = np.hypot(fx, fy)
yy, xx = np.mgrid[0:N, 0:N]


def norm(a):
    lo, hi = np.percentile(a, [0.5, 99.5])
    return np.clip((a - lo) / (hi - lo), 0, 1)


def fbm(beta=1.8, lo=2, hi=400, stretch=(1, 1)):
    """Rauschen über das Frequenzspektrum, dadurch automatisch kachelbar."""
    f = np.hypot(fx * stretch[0], fy * stretch[1])
    amp = np.where((f >= lo) & (f <= hi), np.maximum(f, 1) ** -beta, 0)
    return norm(np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * amp).real)


def blur(a, s):
    return np.fft.ifft2(np.fft.fft2(a) * np.exp(-2 * (np.pi * s / N) ** 2 * FR ** 2)).real


def step(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def stones(count, rmin, rmax):
    """Kiesel: Höhe und zufällige Helligkeit je Stein."""
    h, tone = np.zeros((N, N)), np.zeros((N, N))
    for r in np.sort(rng.uniform(rmin ** .5, rmax ** .5, count) ** 2):
        cx, cy = rng.integers(0, N, 2)
        R = int(r * 1.6) + 2
        ix, iy = np.meshgrid(np.arange(-R, R + 1), np.arange(-R, R + 1))
        a, e = rng.uniform(0, np.pi), rng.uniform(.6, 1)
        u, v = ix * np.cos(a) + iy * np.sin(a), (iy * np.cos(a) - ix * np.sin(a)) / e
        ang = np.arctan2(v, u)
        rad = r * (1 + .12 * np.sin(3 * ang + rng.uniform(0, 6)) + .08 * np.sin(5 * ang + rng.uniform(0, 6)))
        d = np.hypot(u, v) / rad
        m = np.sqrt(np.clip(1 - d ** 2.6, 0, 1))
        Y, X = (cy + iy) % N, (cx + ix) % N
        inside = d < 1
        h[Y[inside], X[inside]] = m[inside] * r / rmax
        tone[Y[inside], X[inside]] = rng.uniform(.25, 1)
    return h, tone


def cracks(n, length, width=1.3):
    img = np.zeros((N, N))
    for _ in range(n):
        p, a = rng.uniform(0, N, 2), rng.uniform(0, 2 * np.pi)
        kink = 0.0
        for k in range(int(rng.uniform(.4, 1) * length)):
            if k % 9 == 0:
                kink = rng.normal(0, .55)  # Richtung springt, bleibt aber im Mittel gerade
            p += (np.cos(a + kink), np.sin(a + kink))
            img[int(p[1]) % N, int(p[0]) % N] = 1
    return np.clip(blur(img, width) * width * 4, 0, 1)


def normal_map(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * .5 + .5


def mix(a, b, t):
    return np.asarray(a) * (1 - t[..., None]) + np.asarray(b) * t[..., None]


def save(name, a):
    px = (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)
    ch = px.shape[2]
    raw = np.hstack([np.zeros((N, 1), np.uint8), px.reshape(N, -1)]).tobytes()
    chunk = lambda k, d: struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    with open(os.path.join(OUT, name + ".png"), "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, {3: 2, 4: 6}[ch], 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))
    print("TEXTUR", name)


def ramp(t, cols):
    pos = np.linspace(0, 1, len(cols))
    c = np.array(cols)
    return np.stack([np.interp(t, pos, c[:, i]) for i in range(3)], -1)


os.makedirs(OUT, exist_ok=True)

# --- Erde mit Kieseln. Alpha = Höhe, zum Mischen im Shader
big, mid, fine = fbm(1.6, 2, 60), fbm(1.2, 12, 300), fbm(.5, 60, 512)
h1, t1 = stones(1100, 2, 8)
h2, t2 = stones(22, 9, 20)
sh, tone = np.maximum(h1 * .55, h2), np.where(h2 > 0, t2, t1)
height = .28 * big + .26 * mid + .08 * fine + .55 * sh
soil = ramp(.55 * big + .35 * mid + .1 * fine, [(.27, .20, .145), (.37, .285, .21), (.44, .345, .26), (.50, .40, .31)])
stone = ramp(tone, [(.30, .25, .20), (.42, .355, .29), (.53, .46, .385)]) * (.9 + .2 * fine[..., None])
alb = mix(soil, stone, step(sh, .08, .3))
ao = np.clip(1 - 2.6 * np.clip(blur(height, 7) - height, 0, 1), .35, 1)
save("dirt_albedo", np.dstack([alb * ao[..., None], norm(height)]))
save("dirt_normal", normal_map(height, 5.5))

# --- Beton mit Poren, Flecken, Rissen
big, mid, fine = fbm(1.7, 2, 50), fbm(1.1, 10, 250), fbm(.3, 80, 512)
pores = step(fbm(.4, 60, 220), .80, .95)
cr = cracks(8, 600, 1.0)
stain = step(fbm(1.9, 2, 80), .55, .85)
height = .5 + .10 * mid + .05 * fine - .25 * pores - .5 * cr
alb = ramp(.45 * big + .35 * mid + .2 * fine, [(.34, .33, .31), (.47, .455, .43), (.58, .565, .535)])
alb = mix(alb, (.24, .20, .165), .45 * stain) * (1 - .45 * pores - .75 * cr)[..., None]
save("concrete_albedo", np.dstack([alb, norm(height)]))
save("concrete_normal", normal_map(height, 7))

# --- Holz, Maserung in x-Richtung
g1, g2 = fbm(1.1, 3, 300, (9, 1)), fbm(.7, 20, 500, (22, 1))
grain = .6 * g1 + .4 * g2
save("wood_albedo", ramp(grain, [(.45, .40, .36), (.80, .77, .73), (1, 1, 1)]))

# --- Abnutzung: R Lackplatzer (Schwelle im Shader), G Kratzer, B Schmutz, A Fleckigkeit
chips = norm(.62 * fbm(1.35, 5, 200) + .38 * fbm(.8, 30, 400))
scr = np.zeros((N, N))
for _ in range(330):
    p, a, L = rng.uniform(0, N, 2), rng.normal(.5, .5), rng.uniform(20, 190)
    t = np.arange(0, L, .5)
    c = rng.normal(0, .0015)
    X, Y = p[0] + t * np.cos(a + c * t), p[1] + t * np.sin(a + c * t)
    np.maximum.at(scr, (Y.astype(int) % N, X.astype(int) % N), rng.uniform(.3, 1) * np.sin(np.pi * t / L))
scr = np.clip(blur(scr, .7) * 1.9, 0, 1)
grime = norm(.7 * fbm(1.8, 2, 90) + .3 * fbm(1.0, 10, 300))
save("wear_mask", np.dstack([chips, scr, grime, fbm(.9, 8, 400)]))
dents = fbm(2.2, 3, 30)
save("wear_normal", normal_map(.8 * dents + .035 * fbm(.4, 80, 512) - .10 * step(chips, .70, .76) - .05 * scr, 7))
