# Puts the yard pictures onto named review sheets.
#   python3 tools/machines/compose.py <yard pictures> <out folder>
import json, sys
from PIL import Image, ImageDraw, ImageFont

SHEETS = [
    ("1-arms-and-conveyors", "Arms and conveyors", [("arm", "Assembly arm"), ("rail_arm", "Overhead rail arm"),
        ("conveyor", "Parts conveyor"), ("turn", "Conveyor corner")]),
    ("2-presses-and-furnace", "Presses and hot work", [("press", "Hydraulic press"), ("stamp", "Stamping press"),
        ("furnace", "Melt furnace"), ("ladle", "Pouring ladle"), ("hopper", "Scrap hopper"), ("vat", "Coating vat")]),
    ("3-robot-building", "Building robots", [("crane", "Gantry crane"), ("cradle", "Standing build cradle"),
        ("table", "Assembly table")]),
]
src, out = sys.argv[1], sys.argv[2]
W, H, TOP = 960, 640, 80

def font(size):
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", size)

number = 0
for name, title, items in SHEETS:
    cols = 2
    rows = (len(items) + 1) // 2
    sheet = Image.new("RGB", (W * cols, TOP + H * rows), (14, 15, 17))
    draw = ImageDraw.Draw(sheet)
    draw.text((24, 20), title, font=font(40), fill=(235, 235, 230))
    for i, (key, label) in enumerate(items):
        number += 1
        im = Image.open(f"{src}/{key}.png").convert("RGB")
        x0, y0, x1, y1, view = json.load(open(f"{src}/{key}.json"))
        k = im.width / view
        x0, y0, x1, y1 = x0 * k, y0 * k, x1 * k, y1 * k
        cw = max((x1 - x0) * 1.08, (y1 - y0) * 1.08 * W / H)
        ch = cw * H / W
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        cx = min(max(cx, cw / 2), im.width - cw / 2)
        cy = min(max(cy, ch / 2), im.height - ch / 2)
        cell = im.crop((int(cx - cw / 2), int(cy - ch / 2), int(cx + cw / 2), int(cy + ch / 2))).resize((W, H), Image.LANCZOS)
        at = ((i % cols) * W, TOP + (i // cols) * H)
        sheet.paste(cell, at)
        text = f"{number}. {label}"
        box = draw.textbbox((at[0] + 22, at[1] + 18), text, font=font(34))
        draw.rectangle((box[0] - 10, box[1] - 8, box[2] + 10, box[3] + 8), fill=(14, 15, 17))
        draw.text((at[0] + 22, at[1] + 18), text, font=font(34), fill=(255, 214, 130))
    if len(items) % 2:
        x, y = W + 40, TOP + (rows - 1) * H + 40
        draw.text((x, y), "The robot beside each one is the\nplayer, for size.", font=font(28), fill=(150, 150, 145), spacing=10)
    sheet.save(f"{out}/{name}.jpg", quality=90)
    print("wrote", name)
