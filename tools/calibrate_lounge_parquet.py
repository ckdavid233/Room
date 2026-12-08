"""Regrade the existing Room parquet scan's roughness without editing the scan."""
from pathlib import Path

from PIL import Image, ImageFilter

root=Path(__file__).resolve().parents[1]/"native"
source=Image.open(root/"surfaces/parquet-rough.jpg").getchannel("R")
# The legacy map uses red values 14-33 over the 1st–95th percentile:
# metallic micro-highlights sparkle at the floor's glancing window angle.
# Remap gently to the high 0.6 / low 0.8 region and suppress JPEG ringing
# without losing the broader board texture; retain the existing UV/normal.
source=source.filter(ImageFilter.GaussianBlur(.58))
lookup=[max(170,min(219,round(190+(i-25)*1.85))) for i in range(256)]
source.point(lookup).save(root/"home/lounge-parquet-matte.png",optimize=True)
