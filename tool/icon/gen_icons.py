#!/usr/bin/env python3
"""Generate ikon semua platform dari assets/icon/icon.png & icon_foreground.png.

Pemakaian (dari root project):
    python3 tool/icon/gen_icons.py
"""
import os

from PIL import Image, ImageDraw

A = "assets/icon/"
BG = (255, 255, 255, 255)
BG_HEX = "#FFFFFF"

full = Image.open(A + "icon.png").convert("RGBA")
fg = Image.open(A + "icon_foreground.png").convert("RGBA")


def rs(im, s):
    return im.resize((s, s), Image.LANCZOS)


def rounded(im, s, radius_frac=0.22, margin=0.0):
    big = s * 4
    m = int(big * margin)
    inner = big - 2 * m
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (m, m, m + inner - 1, m + inner - 1), radius=int(inner * radius_frac), fill=255
    )
    canvas = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    canvas.paste(im.resize((inner, inner), Image.LANCZOS), (m, m))
    canvas.putalpha(mask)
    return canvas.resize((s, s), Image.LANCZOS)


def maskable():
    c = Image.new("RGBA", (1024, 1024), BG)
    c.alpha_composite(fg)
    return c


# Android: legacy + adaptive foreground
for k, s in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
    p = f"android/app/src/main/res/mipmap-{k}/"
    rounded(full, s).save(p + "ic_launcher.png")
    rs(fg, int(s * 108 / 48)).save(p + "ic_launcher_foreground.png")

with open("android/app/src/main/res/values/colors.xml", "w") as fh:
    fh.write(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        f'    <color name="ic_launcher_background">{BG_HEX}</color>\n</resources>\n'
    )

# iOS (tanpa alpha)
ios = "ios/Runner/Assets.xcassets/AppIcon.appiconset/"
for f in os.listdir(ios):
    if f.endswith(".png"):
        sz = Image.open(ios + f).size[0]
        rs(full.convert("RGB"), sz).save(ios + f)

# macOS
mac = "macos/Runner/Assets.xcassets/AppIcon.appiconset/"
for f in os.listdir(mac):
    if f.endswith(".png"):
        sz = Image.open(mac + f).size[0]
        rounded(full, sz, 0.225, 0.098).save(mac + f)

# Web
rounded(full, 64).save("web/favicon.png")
for s in (192, 512):
    rounded(full, s).save(f"web/icons/Icon-{s}.png")
    rs(maskable(), s).save(f"web/icons/Icon-maskable-{s}.png")

# Windows
rounded(full, 256).save(
    "windows/runner/resources/app_icon.ico",
    sizes=[(256, 256), (128, 128), (64, 64), (48, 48), (32, 32), (16, 16)],
)

rounded(full, 512).save(A + "icon_rounded.png")
print("Ikon diperbarui untuk Android, iOS, macOS, Web, Windows.")
