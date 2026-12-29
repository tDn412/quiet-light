"""Makes the noise pictures the pack ships: src/puffs.png and src/land.png. Same result every run.

    python tools/make_noise.py        (needs numpy and pillow)

puffs.png  64 slices of 64x64, stacked: a volume that repeats in all three directions.
           r round billows broken up by soft noise, g coarse cells, b fine cells, a the finest cells
land.png   512x512, repeats: r where clouds gather, g broad soft noise, b and a the slope of ripples along x and y
"""
import os
import numpy as np
from PIL import Image

SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'src')
rng = np.random.default_rng(412)


def smooth(t):
    return t * t * t * (t * (t * 6 - 15) + 10)


def perlin(n, cells, dims):
    """Gradient noise with `cells` periods over `n` texels, about -1..1."""
    g = rng.normal(size=(cells,) * dims + (dims,))
    g /= np.linalg.norm(g, axis=-1, keepdims=True)
    c = (np.arange(n) + .5) * cells / n
    p = np.stack(np.meshgrid(*[c] * dims, indexing='ij'), -1)
    i = np.floor(p).astype(int)
    f = p - i
    w = smooth(f)
    out = 0
    for k in range(2 ** dims):
        o = np.array([(k >> d) & 1 for d in range(dims)])
        grad = g[tuple(((i + o) % cells)[..., d] for d in range(dims))]
        weight = np.prod(np.where(o == 1, w, 1 - w), -1)
        out = out + weight * np.sum(grad * (f - o), -1)
    return out * 1.6


def worley(n, cells, dims):
    """1 at a scattered point, 0 far from any: round billows."""
    pts = rng.random(size=(cells,) * dims + (dims,))
    c = (np.arange(n) + .5) * cells / n
    p = np.stack(np.meshgrid(*[c] * dims, indexing='ij'), -1)
    i = np.floor(p).astype(int)
    best = np.full(p.shape[:-1], 9.)
    for k in range(3 ** dims):
        o = np.array([(k // 3 ** d) % 3 - 1 for d in range(dims)])
        q = i + o
        at = pts[tuple((q % cells)[..., d] for d in range(dims))] + q
        best = np.minimum(best, np.sum((at - p) ** 2, -1))
    return 1 - np.clip(np.sqrt(best), 0, 1)


def fbm(make, n, cells, dims, octaves=3, gain=.5):
    s = t = 0
    a = 1.
    for o in range(octaves):
        s = s + a * make(n, cells * 2 ** o, dims)
        t += a
        a *= gain
    return s / t


def level(x, lo=.5, hi=99.5):
    a, b = np.percentile(x, [lo, hi])
    return np.clip((x - a) / (b - a), 0, 1)


def even(x):
    """Spreads the values so each is as common as any other: a share of them is then a share of the sky."""
    r = np.empty(x.size)
    r[np.argsort(x, axis=None, kind='stable')] = np.arange(x.size) / (x.size - 1)
    return r.reshape(x.shape)


def save(name, channels):
    a = np.stack(channels, -1)
    img = np.round(a * 255).astype('u1')
    if img.ndim == 4:                       # z, y, x: the slices one below the other
        img = img.reshape(-1, *img.shape[2:])
    Image.fromarray(img, 'RGBA').save(os.path.join(SRC, name), optimize=True)
    print(name, img.shape, os.path.getsize(os.path.join(SRC, name)))


n = 64
w1 = fbm(worley, n, 4, 3)
soft = level(fbm(perlin, n, 4, 3, 4))
billow = level(w1)
save('puffs.png', [level(billow * .62 + soft * .38), level(worley(n, 6, 3)), level(fbm(worley, n, 9, 3, 2)), level(worley(n, 20, 3))])

n = 512
heaps = level(fbm(worley, n, 9, 2, 2))
broad = level(fbm(perlin, n, 3, 2, 4))
gather = even(broad * .55 + heaps * .45)
wide = level(fbm(perlin, n, 5, 2, 5))
h = fbm(perlin, n, 16, 2, 4, .6)
sx = (np.roll(h, -1, 1) - np.roll(h, 1, 1))
sy = (np.roll(h, -1, 0) - np.roll(h, 1, 0))
m = np.percentile(np.abs(sx), 99.5)
save('land.png', [gather, wide, np.clip(sx / m * .5 + .5, 0, 1), np.clip(sy / m * .5 + .5, 0, 1)])
