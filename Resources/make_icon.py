#!/usr/bin/env python3
"""Draw the DeepSeek Pulse app icon: a whale with a heartbeat line."""
from PIL import Image, ImageDraw
import math, os

S = 2048
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))

# Background with a smooth diagonal gradient.
bg = Image.new("RGBA", (S, S))
px = bg.load()
for y in range(S):
    for x in range(0, S, 4):
        t = (x / S * 0.62 + y / S * 0.38)
        r = int(10 + 44 * (1 - t) + 8 * t)
        g = int(24 + 62 * (1 - t) + 20 * t)
        b = int(58 + 150 * (1 - t) + 54 * t)
        for k in range(4):
            if x + k < S:
                px[x + k, y] = (r, g, b, 255)

mask = Image.new("L", (S, S), 0)
md = ImageDraw.Draw(mask)
md.rounded_rectangle((28, 28, S - 28, S - 28), radius=452, fill=255)
img.alpha_composite(Image.composite(bg, Image.new("RGBA", (S, S), (0, 0, 0, 0)), mask))

# Soft light bloom top-left and cyan glow bottom-right.
glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
for r, a in [(760, 34), (560, 40), (360, 52)]:
    gd.ellipse((160 - r, 80 - r, 160 + r, 80 + r), fill=(122, 151, 255, a))
for r, a in [(620, 28), (430, 34), (260, 45)]:
    gd.ellipse((S - 250 - r, S - 250 - r, S - 250 + r, S - 250 + r), fill=(99, 230, 255, a))
img.alpha_composite(Image.composite(glow, Image.new("RGBA", (S, S), (0, 0, 0, 0)), mask))

d = ImageDraw.Draw(img)
# Bubbles.
for cx, cy, r, a in [(1520, 480, 30, 105), (1610, 380, 20, 80), (1670, 300, 13, 60)]:
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(210, 225, 255, a))

white = (245, 249, 255, 255)
# Whale body.
body = [
    (420, 1160),
    (470, 980), (610, 850), (820, 820),
    (1050, 790), (1240, 860), (1370, 980),
    (1490, 1090), (1460, 1230), (1310, 1330),
    (1130, 1450), (850, 1470), (640, 1400),
    (500, 1340), (430, 1250), (420, 1160),
]
d.polygon(body, fill=white)
# Smooth over the polygon edges with big rounded ellipses.
d.ellipse((440, 835, 1390, 1440), fill=white)
# Tail flukes.
d.polygon([(500, 1060), (280, 900), (230, 1090), (410, 1200)], fill=white)
d.polygon([(500, 1200), (260, 1350), (300, 1510), (510, 1380)], fill=white)
# Small pectoral fin.
d.polygon([(1000, 1320), (940, 1510), (1110, 1450)], fill=(222, 235, 255, 255))
# Eye.
d.ellipse((1340, 1015, 1390, 1065), fill=(21, 38, 92, 255))
d.ellipse((1352, 1022, 1368, 1038), fill=(255, 255, 255, 230))

# Heartbeat line across the whale.
pts = [(590, 1180), (760, 1180), (820, 1080), (900, 1310), (975, 1130), (1030, 1180), (1300, 1180)]
for width, color in [(34, (255, 255, 255, 255)), (18, (88, 121, 255, 255))]:
    d.line(pts, fill=color, width=width, joint="curve")
for x, y in pts:
    d.ellipse((x - 9, y - 9, x + 9, y + 9), fill=(88, 121, 255, 255))

img = img.resize((1024, 1024), Image.LANCZOS)
out = os.path.join(os.path.dirname(__file__), "AppIcon-1024.png")
img.save(out)
print(out)
