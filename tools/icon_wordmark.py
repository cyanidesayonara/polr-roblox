"""Sets the LEASH FIESTA wordmark over the icon's scene (BACKLOG item 51).

The scene comes from `lune run tools/icon`. The lettering follows
docs/SERIES.md: Bricolage Grotesque, LEASH the big word in the leash red,
FIESTA under it in the ink, both rimmed in cream with a warm brown drop,
tilted slightly upward. The series line is left off: at icon size it
cannot be read.

The font is OFL and not in the repo. Fetch it once:
  curl -L -o <dir>/bricolage.ttf "https://raw.githubusercontent.com/google/fonts/main/ofl/bricolagegrotesque/BricolageGrotesque%5Bopsz%2Cwdth%2Cwght%5D.ttf"
Then:
  python3 tools/icon_wordmark.py out/launch/icon-scene.png <dir>/bricolage.ttf docs/launch/icon.png
"""

import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

RED = "#bd4733"
INK = "#452617"
RIM = "#fff7e0"
DROP = "#734024"
OUT_SIZE = 512
WORK = 1024  # px the lettering is set at, before the downscale
TILT = 4  # degrees, rising to the right
MARGIN = 0.14  # of the side, clear of the rounded corners
LEASH_TOP = 0.045  # of the side
GAP = -0.01  # of the side, between LEASH and FIESTA
FIESTA_SHARE = 0.62  # FIESTA's width against LEASH's
RIM_W = 0.018  # of the side
DROP_AT = (0.012, 0.016)  # of the side
# The variable font's axes: optical size, width, weight.
AXES = {"opsz": 96, "wdth": 100, "wght": 800}
# A soft darkening behind the lettering, so it reads over any sky.
SHADE = 0.22


def font_at(path, size):
    f = ImageFont.truetype(path, size)
    try:
        names = [a["name"].decode() if isinstance(a["name"], bytes) else a["name"] for a in f.get_variation_axes()]
        values = []
        for a, n in zip(f.get_variation_axes(), names):
            key = {"Optical size": "opsz", "Optical Size": "opsz", "Width": "wdth", "Weight": "wght"}.get(n, n)
            values.append(AXES.get(key, a["default"]))
        f.set_variation_by_axes(values)
    except OSError:
        pass
    return f


def fit(path, word, width):
    size = 400
    while size > 10:
        f = font_at(path, size)
        box = f.getbbox(word)
        if box[2] - box[0] <= width:
            return f, box
        size -= 4
    raise SystemExit(f"cannot fit {word}")


def word_layer(path, word, color, width, top):
    side = WORK
    f, box = fit(path, word, width)
    w, h = box[2] - box[0], box[3] - box[1]
    x = (side - w) / 2 - box[0]
    y = top - box[1]
    rim = round(RIM_W * side)
    dx, dy = round(DROP_AT[0] * side), round(DROP_AT[1] * side)
    layer = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.text((x + dx, y + dy), word, font=f, fill=DROP, stroke_width=rim, stroke_fill=DROP)
    d.text((x, y), word, font=f, fill=color, stroke_width=rim, stroke_fill=RIM)
    return layer, top + h + rim


def main():
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    scene_path, font_path, out_path = sys.argv[1:]
    scene = Image.open(scene_path).convert("RGBA").resize((WORK, WORK), Image.LANCZOS)
    inner = WORK * (1 - 2 * MARGIN)
    leash, bottom = word_layer(font_path, "LEASH", RED, inner, LEASH_TOP * WORK)
    fiesta, bottom = word_layer(font_path, "FIESTA", INK, inner * FIESTA_SHARE, bottom + GAP * WORK)
    mark = Image.alpha_composite(leash, fiesta)
    mark = mark.rotate(TILT, resample=Image.BICUBIC, center=(WORK / 2, bottom / 2))
    # Shade under the mark: its own shape, blurred wide.
    alpha = mark.getchannel("A").filter(ImageFilter.GaussianBlur(WORK * 0.03))
    shade = Image.new("RGBA", (WORK, WORK), (20, 32, 61, 0))
    shade.putalpha(alpha.point(lambda a: int(a * SHADE)))
    out = Image.alpha_composite(Image.alpha_composite(scene, shade), mark)
    out.convert("RGB").resize((OUT_SIZE, OUT_SIZE), Image.LANCZOS).save(out_path)
    print(f"wrote {out_path} ({OUT_SIZE}x{OUT_SIZE})")


if __name__ == "__main__":
    main()
