# Usage: python3 tools/py/draw_shuttle.py assets/gfx/shuttle.png
# Draws the end-credits shuttle (top-down, nose to the right) as chunky pixel art.
import sys
from PIL import Image, ImageDraw
W, H = 48, 32
im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
dark, mid, light, edge = (52, 58, 74, 255), (112, 122, 142, 255), (176, 186, 204, 255), (24, 26, 34, 255)
# wings: swept back
d.polygon([(22, 15), (8, 2), (4, 2), (12, 15)], fill=dark, outline=edge)
d.polygon([(22, 16), (8, 29), (4, 29), (12, 16)], fill=dark, outline=edge)
d.line([(9, 4), (18, 13)], fill=mid); d.line([(9, 27), (18, 18)], fill=mid)
# wing-tip lights
im.putpixel((5, 3), (255, 80, 80, 255)); im.putpixel((5, 28), (80, 255, 120, 255))
# hull
d.polygon([(6, 11), (30, 10), (42, 13), (45, 15), (45, 16), (42, 18), (30, 21), (6, 20)], fill=mid, outline=edge)
d.line([(8, 12), (40, 13)], fill=light)
d.line([(8, 19), (40, 18)], fill=dark)
# cockpit
d.polygon([(33, 13), (40, 14), (42, 15), (42, 16), (40, 17), (33, 18)], fill=(60, 150, 220, 255), outline=edge)
d.line([(35, 14), (39, 15)], fill=(170, 225, 255, 255))
# engines
for y in (12, 17):
    d.rectangle([2, y, 6, y + 2], fill=dark, outline=edge)
    d.rectangle([0, y + 1, 1, y + 1], fill=(255, 170, 60, 255))
# panel lines
for x in (14, 22):
    d.line([(x, 11), (x, 20)], fill=dark)
out = im.resize((W * 2, H * 2), Image.NEAREST)
out.save(sys.argv[1])
