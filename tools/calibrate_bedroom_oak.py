"""Remap only the project's bedroom satin-oak finish; keep the existing color/UV."""
from pathlib import Path
from PIL import Image,ImageFilter
root=Path(__file__).resolve().parents[1]/"native"
grey=Image.open(root/"surfaces/satin-wood-rough.jpg").convert("RGB").getchannel("R")
grey=grey.filter(ImageFilter.GaussianBlur(.54))
grey.point([max(145,min(196,round(168.+1.50*(i-130)))) for i in range(256)]).save(
    root/"surfaces/bedroom-oak-matte.png",optimize=True)
