"""Generates the Honeypot tower sprite + icon (hex badge with a honey pot & drip).
Run: python game/tools/make_honeypot_art.py
"""
from PIL import Image, ImageDraw, ImageFilter
import math, os

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures")
SS = 4  # supersample factor


def hex_points(cx, cy, r, rot=0.0):
    return [(cx + r * math.cos(rot + i * math.pi / 3), cy + r * math.sin(rot + i * math.pi / 3)) for i in range(6)]


def make(size, sym_scale=1.0):
    S = size * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    c = S / 2

    # outer glow
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.polygon(hex_points(c, c, S * 0.44), fill=(255, 60, 160, 220))
    glow = glow.filter(ImageFilter.GaussianBlur(S * 0.07))
    img = Image.alpha_composite(img, glow)

    d = ImageDraw.Draw(img)
    # dark hex body + bright outline
    d.polygon(hex_points(c, c, S * 0.39), fill=(42, 12, 36, 255), outline=(255, 110, 190, 255))
    d.line(hex_points(c, c, S * 0.39) + [hex_points(c, c, S * 0.39)[0]], fill=(255, 120, 195, 255), width=max(2, int(S * 0.045)), joint="curve")
    d.polygon(hex_points(c, c, S * 0.33), fill=(70, 20, 58, 255), outline=(190, 60, 130, 255))

    # symbol: honey pot + drop
    k = sym_scale
    def P(x, y):
        return (c + (x - 32) * k * S / 64.0, c + (y - 34) * k * S / 64.0)

    # drop
    drop = [P(32, 13), P(37, 22), P(35.5, 26), P(32, 27.5), P(28.5, 26), P(27, 22)]
    d.polygon(drop, fill=(255, 190, 230, 255), outline=(255, 110, 190, 255))
    d.ellipse([P(29.5, 20.5)[0], P(29.5, 20.5)[1], P(32, 24)[0], P(32, 24)[1]], fill=(255, 255, 255, 200))

    # pot body
    body = [P(21, 31), P(43, 31), P(45, 36), P(43, 50), P(38, 54), P(26, 54), P(21, 50), P(19, 36)]
    d.polygon(body, fill=(255, 86, 170, 255), outline=(120, 20, 70, 255))
    d.line(body + [body[0]], fill=(255, 150, 210, 255), width=max(2, int(S * 0.022)), joint="curve")
    # rim
    rim = [P(17, 27), P(47, 27), P(46, 33), P(18, 33)]
    d.polygon(rim, fill=(255, 205, 238, 255), outline=(150, 30, 90, 255))
    # highlight
    d.line([P(24, 37), P(23.5, 46)], fill=(255, 210, 240, 230), width=max(2, int(S * 0.03)))
    # little drip over the rim
    d.polygon([P(33, 33), P(37, 33), P(36, 39), P(34, 39)], fill=(255, 190, 230, 255))
    return img.resize((size, size), Image.LANCZOS)


def main():
    make(64, 1.0).save(os.path.join(OUT, "towers", "honeypot.png"))
    make(48, 1.12).save(os.path.join(OUT, "icon_honeypot.png"))
    print("honeypot art written")


if __name__ == "__main__":
    main()
