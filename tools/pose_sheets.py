"""Puts the pictures from tools/pose_pictures.gd together:
  pose_sheets.py cards FOLDER props/poses_OUTFIT.png    five in a row, in the order of Rest.Kind
  pose_sheets.py shadow FOLDER props/stretch_shadow.png  one row for each move
  pose_sheets.py glass - props/pose_card.png            the pane behind each picture"""
import sys
from PIL import Image, ImageDraw, ImageFilter

NAMES = ["circle", "back", "hug", "edge", "calm", "tidy", "wall", "doodle", "routine"]
CELL = 256
what, folder, out = sys.argv[1:]
if what == "cards":
    sheet = Image.new("RGBA", (CELL * 5, CELL * 2))
    for i, name in enumerate(NAMES):
        im = Image.open(f"{folder}/{name}.png").convert("RGBA")
        im = im.crop(im.getchannel("A").point(lambda a: 255 * (a > 40)).getbbox())
        im.thumbnail((CELL - 16, CELL - 16), Image.LANCZOS)
        # Standing on the lower edge of its cell.
        sheet.paste(im, (i % 5 * CELL + (CELL - im.width) // 2, i // 5 * CELL + CELL - 8 - im.height))
elif what == "glass":
    w, h, s = 140, 164, 4
    a = Image.new("L", (w * s, h * s), 0)
    d = ImageDraw.Draw(a)
    d.rounded_rectangle([s, s, (w - 1) * s, (h - 1) * s], 16 * s, fill=88, outline=235, width=2 * s)
    a = a.resize((w, h), Image.LANCZOS)
    sheet = Image.merge("RGBA", [Image.new("L", (w, h), 255)] * 3 + [a])
else:
    w, h = 160, 192
    sheet = Image.new("RGBA", (w * 6, h * 8), (255, 255, 255, 0))
    for m in range(8):
        for f in range(6):
            a = Image.open(f"{folder}/shadow_{m}_{f}.png").getchannel("A").resize((w, h), Image.LANCZOS)
            sheet.paste(Image.merge("RGBA", [Image.new("L", (w, h), 255)] * 3 + [a.filter(ImageFilter.GaussianBlur(0.7))]), (f * w, m * h))
sheet.save(out)
