"""Build a registered night plate from the same photographed courtyard as daylight."""
from pathlib import Path
import subprocess

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

surfaces = Path(__file__).resolve().parents[1] / "native/surfaces"
width, height = 2800, 1400
raw = subprocess.check_output([
    "ffmpeg", "-loglevel", "error", "-i", str(surfaces / "urban_courtyard_02.hdr"),
    "-vf", f"scale={width}:{height}", "-pix_fmt", "gbrpf32le", "-f", "rawvideo", "-",
])
planes = np.frombuffer(raw, dtype="<f4").reshape(3, height, width)
rgb = planes[[2, 0, 1]].transpose(1, 2, 0)
lum = np.clip(rgb @ np.array([.2126, .7152, .0722], np.float32), 0, 1)
night = np.power(lum[..., None], .84) * np.array([.105, .185, .32], np.float32)
# Put illuminated panes on the surveyed window positions in the original HDR.
# Coordinates are at half resolution. The strips between the panes stay dark.
mask = Image.new("L", (width, height))
draw = ImageDraw.Draw(mask)
for x, y, w, h in [(331, 259, 6, 11), (340, 259, 7, 11), (382, 295, 4, 13),
                    (422, 332, 4, 10), (461, 263, 5, 10), (469, 264, 5, 9),
                    (529, 292, 2, 4), (538, 304, 2, 4), (548, 286, 2, 4),
                    (570, 296, 2, 4), (583, 278, 2, 4), (1139, 283, 3, 7)]:
    draw.rectangle((2*x, 2*y, 2*(x+w)-1, 2*(y+h)-1), fill=255)
panes = np.asarray(mask.filter(ImageFilter.GaussianBlur(.65))) / 255.
halo = np.asarray(mask.filter(ImageFilter.GaussianBlur(5.5))) / 255.
glow = (.85 * panes + .29 * halo) * (.72 + .28 * lum)
night += glow[..., None] * np.array([1., .53, .21])
srgb = np.where(night < .0031308, 12.92*night, 1.055*np.power(night, 1/2.4)-.055)
Image.fromarray(np.uint8(255 * np.clip(srgb, 0, 1))).save(surfaces / "courtyard-night.jpg", quality=94)
