"""Rebuild matching runtime/Windows/Linux icons with Pillow (development only)."""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SIZE = 1024
S = SIZE / 256
image = Image.new("RGBA", (SIZE, SIZE))
mask = Image.new("L", image.size)
ImageDraw.Draw(mask).rounded_rectangle((16*S, 16*S, 240*S, 240*S), 54*S, fill=255)
gradient = Image.new("RGBA", image.size)
pixels = gradient.load()
for y in range(SIZE):
    for x in range(SIZE):
        t = (x + y) / (2 * SIZE)
        pixels[x, y] = tuple(round(a + (b-a)*t) for a,b in zip((49,91,101),(18,38,49))) + (255,)
image.paste(gradient, (0,0), mask)
draw = ImageDraw.Draw(image)
def line(points, color, width):
    coords = [(x*S,y*S) for x,y in points]
    draw.line(coords, fill=color, width=round(width*S), joint="curve")
    r=width*S/2
    for x,y in (coords[0],coords[-1]):
        draw.ellipse((x-r,y-r,x+r,y+r),fill=color)

# A spacious page, two quiet text lines, and one unmistakable completion mark.
draw.rounded_rectangle((62*S,48*S,194*S,207*S), 20*S, fill="#d6f5eb")
draw.rounded_rectangle((62*S,48*S,75*S,207*S), 6*S, fill="#91d9ca")
line([(92,84),(163,84)], "#538b88", 10)
line([(92,112),(139,112)], "#78aaa0", 10)
draw.ellipse((125*S,137*S,218*S,230*S),fill="#173b43")
draw.ellipse((130*S,137*S,216*S,223*S),fill="#8de4cc")
line([(151,180),(167,196),(196,165)], "#174b4b", 11)
(ROOT / "assets").mkdir(exist_ok=True)
image.resize((256,256),Image.Resampling.LANCZOS).save(ROOT / "assets/icon.png")
image.save(ROOT / "assets/icon.ico", sizes=[(n,n) for n in (16,20,24,32,40,48,64,128,256)])
svg = '''<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">
  <defs><linearGradient id="tile" x2="1" y2="1"><stop stop-color="#315b65"/><stop offset="1" stop-color="#122631"/></linearGradient></defs>
  <rect x="16" y="16" width="224" height="224" rx="54" fill="url(#tile)"/>
  <rect x="62" y="48" width="132" height="159" rx="20" fill="#d6f5eb"/>
  <rect x="62" y="48" width="13" height="159" rx="6" fill="#91d9ca"/>
  <path d="M92 84h71" stroke="#538b88" stroke-width="10" stroke-linecap="round"/>
  <path d="M92 112h47" stroke="#78aaa0" stroke-width="10" stroke-linecap="round"/>
  <circle cx="171.5" cy="183.5" r="46.5" fill="#173b43"/>
  <circle cx="173" cy="180" r="43" fill="#8de4cc"/>
  <path d="m151 180 16 16 29-31" fill="none" stroke="#174b4b" stroke-width="11" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
'''
(ROOT / "packaging/liubai.svg").write_text(svg, encoding="utf-8")
