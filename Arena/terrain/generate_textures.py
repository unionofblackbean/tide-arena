"""Original painted-style arena textures. Run with NumPy and Pillow to regenerate."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent
RNG = np.random.default_rng(2918)


def tile_noise(w, h, columns, rows):
    grid = RNG.uniform(-1, 1, (rows, columns))
    x, y = np.meshgrid(np.arange(w) * columns / w, np.arange(h) * rows / h)
    i, j = x.astype(int), y.astype(int)
    u, v = x - i, y - j
    u, v = u*u*(3-2*u), v*v*(3-2*v)
    lo = grid[j, i]*(1-u) + grid[j, (i+1) % columns]*u
    hi = grid[(j+1) % rows, i]*(1-u) + grid[(j+1) % rows, (i+1) % columns]*u
    return lo*(1-v) + hi*v


def tones(light, rgb, axis=(1., 1., 1.)):
    return np.asarray(rgb, dtype=float) + light[..., None] * np.asarray(axis)


def raster(pixels):
    return Image.fromarray(np.uint8(np.clip(pixels, 0, 255)))


def save(image, filename):
    if isinstance(image, np.ndarray):
        image = raster(image)
    image.save(OUT / (filename + ".png"), optimize=True)


def paving():
    size = 512
    y, x = np.mgrid[0:size, 0:size]
    base = tile_noise(size, size, 4, 4)
    brick_w, brick_h = size/5, size/7
    row = np.floor(y / brick_h).astype(int)
    u = (x + (row % 2) * brick_w/2) % brick_w
    v = y % brick_h
    col = np.floor((x + (row % 2) * brick_w/2) / brick_w).astype(int)
    tint = RNG.uniform(-5, 5, (7,5))[row % 7, col % 5]
    edge = np.minimum(np.minimum(u, brick_w-u), np.minimum(v, brick_h-v))
    corner = np.minimum(u, brick_w-u)*.63 + np.minimum(v, brick_h-v)*.63
    face = np.clip((np.minimum(edge,corner-2.)-1.)/2.1, 0, 1)
    lip = np.exp(-((edge-3.2)/1.9)**2)*5
    color = tones(base*6 + tint + lip, (112, 107, 132), (.90, 1., 1.07))
    mortar = tones(base*3, (91, 90, 117))
    save(color*face[..., None] + mortar*(1-face[..., None]), "paving")


def stone():
    size = 256
    broad = tile_noise(size, size, 4, 4)
    smaller = tile_noise(size, size, 9, 7)
    color = tones(10*broad + 2.4*smaller, (169, 180, 193), (1.04, 1., .84))
    patina = np.maximum(tile_noise(size,size,6,7)-.36,0)
    color += patina[..., None] * np.array([-12, 2, -10])
    image = raster(color)
    draw = ImageDraw.Draw(image,"RGBA")
    for x,y in [(27,35),(177,57),(80,174),(202,217)]:
        draw.line([(x,y),(x+13,y-4),(x+21,y+1),(x+25,y-1)], fill=(77,92,116,44), width=2)
    save(image, "stone")


def leaf_marks(canvas, count, rgb, length, seed):
    rng = np.random.default_rng(seed)
    draw = ImageDraw.Draw(canvas)
    w, h = canvas.size
    for _ in range(count):
        x, y = rng.uniform((0,0),(w,h))
        angle = rng.uniform(0,2*np.pi)
        size = rng.uniform(*length)
        delta = rng.integers(-9, 9)
        color = tuple(int(a+delta) for a in rgb)
        u, v = np.array([np.cos(angle), np.sin(angle)])*size, np.array([-np.sin(angle), np.cos(angle)])*size*.34
        points = [u, u*.24+v, -u*.43+v*.7, -u, -u*.42-v*.56, u*.31-v]
        for dx in (-w,0,w):
            for dy in (-h,0,h):
                if -size<=x+dx<w+size and -size<=y+dy<h+size:
                    draw.polygon([(x+dx+p[0],y+dy+p[1]) for p in points],fill=color)


def soil():
    size = 256
    growth = tile_noise(size, size, 7, 7)
    color = tones(11*growth, (65, 106, 93), (.91, 1.28, .9))
    img = raster(color)
    leaf_marks(img, 145, (80, 126, 97), (2.2, 5.4), 4)
    leaf_marks(img, 80, (62, 97, 85), (2.3, 6.5), 9)
    save(img, "forest_floor")


def crowns():
    size = 256
    growth = tile_noise(size,size,7,7)
    img = raster(tones(13*growth, (149, 175, 154), (.99, 1., 1.07)))
    leaf_marks(img, 185, (136, 162, 145), (3.7, 10.), 92)
    leaf_marks(img, 137, (166, 185, 157), (3.5, 10.), 36)
    save(img, "canopy")


def bark():
    w, h = 128, 256
    _, x = np.mgrid[0:h, 0:w]
    sway = tile_noise(w,h,6,7)
    stripe = np.sin((x/w*12 + sway*.24)*2*np.pi)
    crease = np.clip((stripe-.49)*2.5,0,1)
    color = tones(sway*9+stripe*5-crease*18, (130, 102, 91), (1.06, .92, .96))
    save(color, "bark")


def blades():
    w, h = 32, 128
    y, x = np.mgrid[0:h, 0:w]
    tip = y/(h-1)
    vein = np.clip((3.5-abs(x-w*.44))*.6,0,1)*10
    face = np.clip((x/w-.58)*4,0,1)*15
    save(tones(81*tip+vein-face,(123,146,123),(1.,1.08,.91)), "grass_blade")


if __name__ == "__main__":
    paving()
    stone()
    soil()
    crowns()
    bark()
    blades()
