"""Faz assets/banners/*.jpg (as paisagens prontas do perfil) a partir de assets/paisagem.json.

Precisa de cairosvg e Pillow. Correr na raiz do repositorio.
"""
import io
import json

import cairosvg
from PIL import Image

W, H, ALTO = 1600, 600, 640  # tamanho da imagem e altura (px) que a cena toda teria
d = json.load(open("assets/paisagem.json"))
larg = d["w"]
for nome, cores in d["paletas"].items():
    vw, vh = W * 1000 / ALTO, H * 1000 / ALTO
    y0 = 1000 - vh - 40
    paradas = "".join(f'<stop offset="{b}" stop-color="{a}"/>' for a, b in cores["ceu"])
    o, defs = [], [f'<linearGradient id="ceu" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="0" y2="1000">{paradas}</linearGradient>']
    o.append(f'<rect x="0" y="{y0}" width="{vw}" height="{vh}" fill="url(#ceu)"/>')
    astro, ay = cores["astro"], cores["astroY"] * 1000
    cx, r = vw * (0.8 if ay < 300 else 0.5), 46 if ay < 300 else 62
    cy = max(ay, y0 + 130)
    o.append(f'<circle cx="{cx}" cy="{cy}" r="{r * 2.2}" fill="{astro[2][:7]}" opacity="0.18"/><circle cx="{cx}" cy="{cy}" r="{r}" fill="{astro[0]}"/>')
    n = 0
    for c in d["camadas"]:
        for p in c["p"]:
            cor = cores[p[0]]
            if len(p) > 2:
                n += 1
                defs.append(f'<linearGradient id="g{n}" gradientUnits="userSpaceOnUse" x1="0" y1="{p[3]}" x2="0" y2="{p[4]}"><stop offset="0" stop-color="{cor}"/><stop offset="1" stop-color="{cores[p[2]]}"/></linearGradient>')
                cor = f"url(#g{n})"
            for x in (-larg, 0, larg):
                o.append(f'<path transform="translate({x} 0)" fill="{cor}" d="{p[1]}"/>')
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 {y0} {vw} {vh}" width="{W}" height="{H}"><defs>{"".join(defs)}</defs>{"".join(o)}</svg>'
    Image.open(io.BytesIO(cairosvg.svg2png(svg.encode(), output_width=W))).convert("RGB").save(f"assets/banners/{nome}.jpg", quality=84, optimize=True)
