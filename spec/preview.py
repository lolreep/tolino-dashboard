"""Zeichnet die in spec/smoke.lua aufgezeichnete Übersicht als PNG (ungefähre Vorschau).
Aufruf: PREVIEW_OUT=/tmp/ops luajit spec/smoke.lua && python3 spec/preview.py /tmp/ops-hoch.json out.png
(weitere Varianten: /tmp/ops-quer.json, /tmp/ops-ha.json)
Benötigt Pillow und cairosvg."""
import io
import json
import sys
import cairosvg
from PIL import Image, ImageDraw, ImageFont

FD = "/usr/share/fonts/truetype/liberation/"
data = json.load(open(sys.argv[1]))
if isinstance(data, dict):
    ops, size = data["ops"], (int(data["w"]), int(data["h"]))
else:
    ops, size = data, (1072, 1448)
im = Image.new("L", size, 255)
d = ImageDraw.Draw(im)
for op in ops:
    k = op[0]
    if k == "rect":
        _, x, y, w, h, c = op
        d.rectangle([x, y, x + w - 1, y + h - 1], fill=int(c))
    elif k == "rrect":
        _, x, y, w, h, c, r = op
        d.rounded_rectangle([x, y, x + w - 1, y + h - 1], radius=max(0, min(r, w / 2, h / 2)), fill=int(c))
    elif k == "border":
        _, x, y, w, h, bw, c, r = op
        d.rounded_rectangle([x, y, x + w - 1, y + h - 1], radius=r, outline=int(c), width=int(bw))
    elif k == "circle":
        _, cx, cy, r, c, w = op
        if w >= r:
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=int(c))
        else:
            d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=int(c), width=int(w))
    elif k == "text":
        _, x, y, s, size, bold, c, maxw = op
        f = ImageFont.truetype(FD + ("LiberationSans-Bold.ttf" if bold else "LiberationSans-Regular.ttf"), int(size))
        if maxw and f.getlength(s) > maxw:
            while s and f.getlength(s + "…") > maxw:
                s = s[:-1]
            s += "…"
        d.text((x, y + size * 0.12), s, font=f, fill=int(c))
    elif k == "icon":
        _, x, y, path, w, h = op
        png = cairosvg.svg2png(url=path, output_width=int(w), output_height=int(h))
        ic = Image.open(io.BytesIO(png)).convert("LA")
        im.paste(ic.split()[0], (int(x), int(y)), ic.split()[1])
im.save(sys.argv[2])
print("ok")
