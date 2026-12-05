"""Gera o ícone do KRUXVOX: icon.svg (projeto Godot) e icon.ico (exe + instalador).

Motivo: um "orbe" central pulsando dentro de um túnel de anéis (as camadas 3D),
cercado por um espectro radial simétrico (as 64 bandas de áudio), em neon
magenta → violeta → ciano sobre fundo escuro.

Uso: python tools/make_icon.py   (requer Pillow). A mesma geometria alimenta o SVG
e a renderização raster, então os dois ficam idênticos.
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = 1024          # canvas lógico
C = S / 2
MAGENTA = (255, 43, 214)
VIOLET = (140, 70, 255)
CYAN = (33, 230, 255)
BG_TOP = (26, 10, 44)
BG_BOT = (5, 4, 12)


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def grad3(t):
    """magenta → violeta → ciano, t em 0..1"""
    return lerp(MAGENTA, VIOLET, t * 2) if t < 0.5 else lerp(VIOLET, CYAN, (t - 0.5) * 2)


def hexc(c):
    return "#%02x%02x%02x" % c


# ── Geometria ───────────────────────────────────────────────
N_BARS = 40
R_IN = 268

def bar_len(i):
    # espectro "musical" determinístico, espelhado esquerda/direita
    k = i if i <= N_BARS // 2 else N_BARS - i
    u = k / (N_BARS / 2)                    # 0 (topo) .. 1 (base)
    v = 0.55 + 0.45 * math.sin(u * math.pi * 3.0 + 0.6) ** 2
    v *= 0.75 + 0.25 * math.cos(u * math.pi * 7.0)
    return 34 + 150 * v

bars = []
for i in range(N_BARS):
    a = -math.pi / 2 + 2 * math.pi * i / N_BARS
    L = bar_len(i)
    x0, y0 = C + R_IN * math.cos(a), C + R_IN * math.sin(a)
    x1, y1 = C + (R_IN + L) * math.cos(a), C + (R_IN + L) * math.sin(a)
    t = (math.sin(a) + 1) / 2               # topo magenta, base ciano
    bars.append(((x0, y0, x1, y1), grad3(t), 17))

# túnel: anéis concêntricos encolhendo em perspectiva, levemente deslocados para cima
rings = []
for j, (r, w) in enumerate([(228, 14), (176, 11), (132, 9), (96, 7), (68, 5)]):
    cy = C - j * 7
    rings.append(((C, cy, r), grad3(1 - j / 4), w))

ORB = (C, C - 34, 44)


# ── SVG ─────────────────────────────────────────────────────
def build_svg():
    o = []
    o.append(f'<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 {S} {S}">')
    o.append('<defs>')
    o.append(f'<linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{hexc(BG_TOP)}"/><stop offset="1" stop-color="{hexc(BG_BOT)}"/></linearGradient>')
    o.append('<radialGradient id="orb"><stop offset="0" stop-color="#ffffff"/><stop offset="0.45" stop-color="#bff6ff"/><stop offset="1" stop-color="#21e6ff" stop-opacity="0"/></radialGradient>')
    o.append('</defs>')
    o.append(f'<rect x="16" y="16" width="{S-32}" height="{S-32}" rx="200" fill="url(#bg)"/>')
    for pass_w, op in ((2.6, 0.22), (1.0, 1.0)):
        o.append(f'<g opacity="{op}" fill="none" stroke-linecap="round">')
        for (cx, cy, r), col, w in rings:
            o.append(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r}" stroke="{hexc(col)}" stroke-width="{w*pass_w:.1f}"/>')
        for (x0, y0, x1, y1), col, w in bars:
            o.append(f'<line x1="{x0:.1f}" y1="{y0:.1f}" x2="{x1:.1f}" y2="{y1:.1f}" stroke="{hexc(col)}" stroke-width="{w*pass_w:.1f}"/>')
        o.append('</g>')
    ox, oy, orr = ORB
    o.append(f'<circle cx="{ox:.1f}" cy="{oy:.1f}" r="{orr*2.2:.1f}" fill="url(#orb)"/>')
    o.append('</svg>')
    return "\n".join(o) + "\n"


# ── Raster (supersampling 4x) ───────────────────────────────
def render(size):
    k = 4 * size / S
    W = round(S * k)

    def sc(v):
        return v * k

    # fundo com gradiente vertical recortado em quadrado arredondado
    grad = Image.new("RGBA", (1, 256))
    for y in range(256):
        grad.putpixel((0, y), lerp(BG_TOP, BG_BOT, y / 255) + (255,))
    grad = grad.resize((W, W), Image.BILINEAR)
    mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(mask).rounded_rectangle([sc(16), sc(16), sc(S - 16), sc(S - 16)], radius=sc(200), fill=255)
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    img.paste(grad, (0, 0), mask)

    for pass_w, op in ((2.6, 0.22), (1.0, 1.0)):
        layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        for (cx, cy, r), col, w in rings:
            ww = sc(w * pass_w)
            d.ellipse([sc(cx - r) - ww / 2, sc(cy - r) - ww / 2, sc(cx + r) + ww / 2, sc(cy + r) + ww / 2],
                      outline=col + (255,), width=max(1, round(ww)))
        for (x0, y0, x1, y1), col, w in bars:
            ww = sc(w * pass_w)
            d.line([sc(x0), sc(y0), sc(x1), sc(y1)], fill=col + (255,), width=max(1, round(ww)))
            for x, y in ((x0, y0), (x1, y1)):
                d.ellipse([sc(x) - ww / 2, sc(y) - ww / 2, sc(x) + ww / 2, sc(y) + ww / 2], fill=col + (255,))
        if op < 1:
            layer.putalpha(layer.getchannel("A").point(lambda a: round(a * op)))
        img = Image.alpha_composite(img, layer)

    # orbe: gradiente radial branco → ciano → transparente
    ox, oy, orr = ORB
    R = orr * 2.2
    orb = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(orb)
    steps = 96
    for s in range(steps, 0, -1):
        t = s / steps
        if t <= 0.45:
            col = lerp((255, 255, 255), (191, 246, 255), t / 0.45)
            a = 255
        else:
            u = (t - 0.45) / 0.55
            col = lerp((191, 246, 255), CYAN, u)
            a = round(255 * (1 - u))
        rr = sc(R * t)
        d.ellipse([sc(ox) - rr, sc(oy) - rr, sc(ox) + rr, sc(oy) + rr], fill=col + (a,))
    img = Image.alpha_composite(img, orb)

    img = img.resize((size, size), Image.LANCZOS)
    if size <= 48:
        img = img.filter(ImageFilter.UnsharpMask(radius=0.6, percent=60, threshold=0))
    return img


def main():
    with open(os.path.join(ROOT, "icon.svg"), "w", encoding="utf-8", newline="\n") as f:
        f.write(build_svg())
    sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
    imgs = [render(s) for s in sizes]
    imgs[-1].save(os.path.join(ROOT, "icon.ico"), format="ICO",
                  sizes=[(s, s) for s in sizes], append_images=imgs[:-1])
    if len(sys.argv) > 1:  # preview opcional: python tools/make_icon.py preview.png
        render(1024).save(sys.argv[1])
    print("icon.svg e icon.ico gerados")


if __name__ == "__main__":
    main()
