"""Rebuild the small, seamless original normal maps used by the apartment finishes."""
from pathlib import Path
import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / 'native/home'
SIZE = 256
rng = np.random.default_rng(771)
grid = np.arange(SIZE) / SIZE * 2 * np.pi
x, y = np.meshgrid(grid, grid)

def periodic_lobes(components):
    values = np.zeros_like(x)
    for low, high, amp, count in components:
        for _ in range(count):
            kx, ky = rng.integers(low, high, 2) * rng.choice([-1, 1], 2)
            values += amp / np.sqrt(count) * np.sin(kx*x + ky*y + rng.uniform(0, 2*np.pi))
    return values

def normal(name, height):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * .5
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * .5
    n = np.stack((-dx, dy, np.ones_like(dx)), axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    Image.fromarray(np.rint((n*.5+.5)*255).astype(np.uint8), 'RGB').save(OUT / (name + '-normal.png'), optimize=True)

normal('enamel', periodic_lobes([(1, 5, .45, 12), (5, 14, .17, 32), (15, 42, .033, 22)]))
height = np.zeros_like(x)
for i in range(70):
    kx = rng.integers(0, 3)
    ky = rng.integers(21, 86)
    height += rng.uniform(.0008,.009) * np.sin(x*kx + y*ky + rng.uniform(0, 2*np.pi))
normal('brushed', height)
