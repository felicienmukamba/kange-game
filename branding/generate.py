"""Generateur de l'identite SOSIDE KANGE (logo, icones d'application).

Une seule geometrie (grille 1024) produit le SVG vectoriel et les PNG / ICO. Meme langage que les
icones des suites Apple (Pages, Numbers, Keynote) et que SOSIDE SCHOOL : carre a coins continus
(superellipse), degrade vertical avec un leger reflet, glyphe en relief (tranche + ombre portee
douce) ; une seule touche de couleur, le bouton braise de la manette.

La palette reprend la charte de l'application « Nuit de stade » (mobile/lib/core/theme/app_colors.dart) :
fond Volt (#D7FF3A), glyphe Encre (#0D0E10), accent Braise (#FF5B2E). L'icone et l'application
parlent donc la meme langue : un aplat volt, une forme encre, un point braise.

    python branding/generate.py

Necessite Pillow (pip install pillow). Ecrit :
  - branding/        marque (SVG + PNG), logos horizontaux clair / sombre ;
  - mobile/          application Flutter : icones Windows, Android (classiques + adaptatives 8.0+,
                     monochrome 13+), iOS, web (favicon, PWA) et les assets affiches dans
                     l'application (assets/branding) ;
  - frontend/        favicon et icones Next.js, si ce dossier existe.
Relancer apres toute modification des constantes ci-dessous ; les fichiers generes sont versionnes.
"""
from __future__ import annotations

import json
import math
import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "branding"
APP = ROOT / "mobile"
FONTS = APP / "assets" / "fonts"

# Nom affiche par le logo horizontal (l'icone seule n'a pas de texte). Meme gabarit que SOSIDE SCHOOL :
# la maison en gras, le produit en capitales fines et espacees.
WORDMARK = "SOSIDE"
TAGLINE = "KANGE"
FILE_PREFIX = "soside-kange"

# Palette : charte « Nuit de stade ».
VOLT_TOP = (234, 255, 122)     # #EAFF7A  haut du degrade, plus clair que le volt
VOLT_BOTTOM = (146, 204, 0)    # #92CC00  bas du degrade, volt assombri
VOLT = (215, 255, 58)          # #D7FF3A  volt de l'application (boutons, accents)
VOLT_DEEP = (77, 115, 0)       # #4D7300  volt lisible sur fond blanc (logo clair)
INK = (13, 14, 16)             # #0D0E10  encre (fond de l'application, glyphe)
INK_SOFT = (23, 25, 28)        # #17191C  corps de la manette, a peine releve
EDGE = (0, 0, 0)               # tranche du glyphe (relief)
SHADOW = (38, 60, 0)           # ombre portee vert nuit
EMBER = (255, 91, 46)          # #FF5B2E  braise : la seule touche de couleur
CUT = (178, 228, 30)           # creux de la manette (croix, boutons) : le fond qui « traverse »
WHITE = (255, 255, 255)
TEXT_DARK = (242, 241, 236)    # #F2F1EC  texte sur fond encre

SIZE = 1024
SUPERELLIPSE_N = 5.0
# Composition legerement remontee : les poignees alourdissent le bas de la silhouette.
DY = -24
GLYPH_SCALE = 1.12
# Icone adaptative Android : seul le disque central de 66/108 est garanti visible.
ADAPTIVE_SCALE = 0.70
# macOS (Big Sur et suivants) : le carre occupe 824/1024 de la tuile, avec une ombre.
MAC_SCALE = 824 / 1024
# Epaisseur de la tranche sous le glyphe (grille 1024).
EDGE_DEPTH = 16

# Primitives (coordonnees sur la grille 1024) :
#   ("poly", [(x, y)...], rayon_des_coins, couleur)      polygone a coins arrondis
#   ("ellipse", (x1, y1, x2, y2), couleur)
#   ("line", [(x, y)...], epaisseur, couleur)             trait a extremites et jonctions rondes
#   ("circle", (cx, cy), rayon, couleur)
#   ("rrect", (x1, y1, x2, y2), rayon, couleur)
# La couleur CUT designe un creux : peint dans la teinte du fond, il devient transparent en monochrome.
Shape = tuple


def _silhouette(color: tuple[int, int, int]) -> list[Shape]:
    """Manette : corps arrondi et deux poignees."""
    return [
        ("rrect", (196, 372, 828, 598), 113, color),
        ("circle", (318, 592), 128, color),
        ("circle", (706, 592), 128, color),
    ]


def glyph() -> list[Shape]:
    """Manette de jeu : tranche, corps encre, croix directionnelle et boutons en creux, un bouton braise."""
    edge = [_translate(s, 0, EDGE_DEPTH) for s in _silhouette(EDGE)]
    body = _silhouette(INK_SOFT)
    dpad_c = (330, 486)
    dpad = [
        ("rrect", (dpad_c[0] - 70, dpad_c[1] - 25, dpad_c[0] + 70, dpad_c[1] + 25), 13, CUT),
        ("rrect", (dpad_c[0] - 25, dpad_c[1] - 70, dpad_c[0] + 25, dpad_c[1] + 70), 13, CUT),
    ]
    bx, by, gap, r = 694, 486, 50, 27
    buttons = [
        ("circle", (bx, by - gap), r, CUT),
        ("circle", (bx - gap, by), r, CUT),
        ("circle", (bx, by + gap), r, CUT),
        ("circle", (bx + gap, by), r, EMBER),
    ]
    center = [
        ("rrect", (466, 446, 500, 466), 10, CUT),
        ("rrect", (524, 446, 558, 466), 10, CUT),
    ]
    shapes = edge + body + dpad + buttons + center
    return [_scale(_translate(s, 0, DY), GLYPH_SCALE) for s in shapes]


def _map_points(shape: Shape, f) -> Shape:
    kind = shape[0]
    if kind == "poly":
        return ("poly", [f(x, y) for x, y in shape[1]], shape[2], shape[3])
    if kind == "line":
        return ("line", [f(x, y) for x, y in shape[1]], shape[2], shape[3])
    if kind == "circle":
        return ("circle", f(*shape[1]), shape[2], shape[3])
    x1, y1 = f(shape[1][0], shape[1][1])
    x2, y2 = f(shape[1][2], shape[1][3])
    if kind == "ellipse":
        return ("ellipse", (x1, y1, x2, y2), shape[2])
    return ("rrect", (x1, y1, x2, y2), shape[2], shape[3])


def _translate(shape: Shape, dx: float, dy: float) -> Shape:
    return _map_points(shape, lambda x, y: (x + dx, y + dy))


def _scale(shape: Shape, factor: float, cx: float = SIZE / 2, cy: float = SIZE / 2) -> Shape:
    scaled = _map_points(shape, lambda x, y: (cx + (x - cx) * factor, cy + (y - cy) * factor))
    kind = scaled[0]
    if kind in ("poly", "line", "circle", "rrect"):
        return scaled[:2] + (scaled[2] * factor,) + scaled[3:]
    return scaled


def glyph_scaled(factor: float) -> list[Shape]:
    return [_scale(s, factor) for s in glyph()]


def squircle(size: float, n: float = SUPERELLIPSE_N, steps: int = 720, inset: float = 0.0,
             offset: float = 0.0) -> list[tuple[float, float]]:
    """Contour superellipse |x|^n + |y|^n = 1 (coins continus des icones Apple)."""
    a = size / 2 - inset
    c = size / 2 + offset
    pts = []
    for i in range(steps):
        t = 2 * math.pi * i / steps
        ct, st = math.cos(t), math.sin(t)
        x = a * math.copysign(abs(ct) ** (2 / n), ct)
        y = a * math.copysign(abs(st) ** (2 / n), st)
        pts.append((c + x, c + y))
    return pts


# ----------------------------------------------------------------------------- SVG

def rgb(c: tuple[int, int, int]) -> str:
    return "#%02X%02X%02X" % c


def _svg_shape(shape: Shape) -> str:
    kind = shape[0]
    if kind == "poly":
        pts = " ".join(f"{x:.0f},{y:.0f}" for x, y in shape[1])
        r = shape[2]
        stroke = f' stroke="{rgb(shape[3])}" stroke-width="{2 * r:.0f}" stroke-linejoin="round"' if r else ""
        return f'<polygon points="{pts}" fill="{rgb(shape[3])}"{stroke}/>'
    if kind == "ellipse":
        x1, y1, x2, y2 = shape[1]
        return (f'<ellipse cx="{(x1 + x2) / 2:.0f}" cy="{(y1 + y2) / 2:.0f}" rx="{(x2 - x1) / 2:.0f}" '
                f'ry="{(y2 - y1) / 2:.0f}" fill="{rgb(shape[2])}"/>')
    if kind == "line":
        pts = " ".join(f"{x:.0f},{y:.0f}" for x, y in shape[1])
        return (f'<polyline points="{pts}" fill="none" stroke="{rgb(shape[3])}" stroke-width="{shape[2]:.0f}" '
                f'stroke-linecap="round" stroke-linejoin="round"/>')
    if kind == "circle":
        (cx, cy), r = shape[1], shape[2]
        return f'<circle cx="{cx:.0f}" cy="{cy:.0f}" r="{r:.0f}" fill="{rgb(shape[3])}"/>'
    x1, y1, x2, y2 = shape[1]
    return (f'<rect x="{x1:.0f}" y="{y1:.0f}" width="{x2 - x1:.0f}" height="{y2 - y1:.0f}" '
            f'rx="{shape[2]:.0f}" fill="{rgb(shape[3])}"/>')


def mark_svg_body(prefix: str = "sk") -> str:
    path = "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in squircle(SIZE, steps=240)) + " Z"
    parts = [
        f'<defs>'
        f'<linearGradient id="{prefix}-bg" x1="0" y1="0" x2="0.3" y2="1">'
        f'<stop offset="0" stop-color="{rgb(VOLT_TOP)}"/><stop offset="1" stop-color="{rgb(VOLT_BOTTOM)}"/></linearGradient>'
        f'<linearGradient id="{prefix}-gloss" x1="0" y1="0" x2="0" y2="1">'
        f'<stop offset="0" stop-color="#FFFFFF" stop-opacity="0.24"/><stop offset="0.55" stop-color="#FFFFFF" stop-opacity="0"/></linearGradient>'
        f'<filter id="{prefix}-shadow" x="-20%" y="-20%" width="140%" height="140%">'
        f'<feDropShadow dx="0" dy="16" stdDeviation="18" flood-color="{rgb(SHADOW)}" flood-opacity="0.38"/></filter>'
        f'<clipPath id="{prefix}-clip"><path d="{path}"/></clipPath>'
        f'</defs>',
        f'<path d="{path}" fill="url(#{prefix}-bg)"/>',
        f'<rect width="{SIZE}" height="{SIZE}" fill="url(#{prefix}-gloss)" clip-path="url(#{prefix}-clip)"/>',
        f'<g filter="url(#{prefix}-shadow)" clip-path="url(#{prefix}-clip)">',
    ]
    parts += [_svg_shape(s) for s in glyph()]
    parts.append('</g>')
    return "".join(parts)


def mark_svg() -> str:
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {SIZE} {SIZE}" width="{SIZE}" height="{SIZE}" '
            f'role="img" aria-label="{WORDMARK} {TAGLINE}">{mark_svg_body()}</svg>\n')


def logo_svg(dark: bool = False) -> str:
    """Logo horizontal : icone + maison (gras) + produit (capitales espacees, couleur de la marque)."""
    word = rgb(TEXT_DARK) if dark else rgb(INK)
    accent = rgb(VOLT) if dark else rgb(VOLT_DEEP)
    font = "'Space Grotesk',-apple-system,'SF Pro Display','Helvetica Neue','Segoe UI',Roboto,Arial,sans-serif"
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1240 320" width="1240" height="320" role="img" '
            f'aria-label="{WORDMARK} {TAGLINE}">'
            f'<g transform="translate(16 16) scale(0.28125)">{mark_svg_body("lg" + ("d" if dark else "l"))}</g>'
            f'<text x="352" y="176" font-family="{font}" font-size="132" font-weight="700" letter-spacing="-2" fill="{word}">{WORDMARK}</text>'
            f'<text x="356" y="262" font-family="{font}" font-size="72" font-weight="500" letter-spacing="30" fill="{accent}">{TAGLINE}</text>'
            f'</svg>\n')


# ----------------------------------------------------------------------------- Raster

def _gradient(big: int) -> Image.Image:
    grad = Image.new("RGBA", (big, big))
    gd = ImageDraw.Draw(grad)
    for y in range(big):
        t = y / (big - 1)
        c = tuple(round(VOLT_TOP[i] + (VOLT_BOTTOM[i] - VOLT_TOP[i]) * t) for i in range(3))
        gd.line([(0, y), (big, y)], fill=c + (255,))
    gloss = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    gl = ImageDraw.Draw(gloss)
    for y in range(int(big * 0.55)):
        a = round(255 * 0.24 * (1 - y / (big * 0.55)))
        gl.line([(0, y), (big, y)], fill=(255, 255, 255, a))
    return Image.alpha_composite(grad, gloss)


def _paint(d: ImageDraw.ImageDraw, shape: Shape, k: float, color: tuple[int, ...]) -> None:
    kind = shape[0]
    if kind == "poly":
        pts = [(x * k, y * k) for x, y in shape[1]]
        d.polygon(pts, fill=color)
        r = shape[2] * k
        if r:
            d.line(pts + [pts[0], pts[1]], fill=color, width=round(2 * r), joint="curve")
            for x, y in pts:
                d.ellipse([x - r, y - r, x + r, y + r], fill=color)
    elif kind == "ellipse":
        x1, y1, x2, y2 = shape[1]
        d.ellipse([x1 * k, y1 * k, x2 * k, y2 * k], fill=color)
    elif kind == "line":
        pts = [(x * k, y * k) for x, y in shape[1]]
        w = shape[2] * k
        d.line(pts, fill=color, width=round(w), joint="curve")
        for x, y in (pts[0], pts[-1]):
            d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=color)
    elif kind == "circle":
        (cx, cy), r = shape[1], shape[2]
        d.ellipse([(cx - r) * k, (cy - r) * k, (cx + r) * k, (cy + r) * k], fill=color)
    else:
        x1, y1, x2, y2 = shape[1]
        # Aux tres petites tailles, Pillow refuse un rayon qui atteint la moitie du cote.
        radius = min(shape[2] * k, (x2 - x1) * k / 2 - 1, (y2 - y1) * k / 2 - 1)
        if radius < 1:
            d.rectangle([x1 * k, y1 * k, x2 * k, y2 * k], fill=color)
        else:
            d.rounded_rectangle([x1 * k, y1 * k, x2 * k, y2 * k], radius=radius, fill=color)


def _color(shape: Shape) -> tuple[int, int, int]:
    return shape[2] if shape[0] == "ellipse" else shape[3]


def _draw_glyph(img: Image.Image, k: float, items: list[Shape], clip: Image.Image | None,
                shadow: bool = True, mono: tuple[int, int, int] | None = None) -> Image.Image:
    big = img.size[0]
    if shadow:
        layer = Image.new("RGBA", (big, big), (0, 0, 0, 0))
        sd = ImageDraw.Draw(layer)
        for s in items:
            if _color(s) != CUT:
                _paint(sd, _translate(s, 0, 16), k, SHADOW + (110,))
        layer = layer.filter(ImageFilter.GaussianBlur(18 * k))
        if clip is not None:
            layer = Image.composite(layer, Image.new("RGBA", (big, big), (0, 0, 0, 0)), clip)
        img = Image.alpha_composite(img, layer)
    d = ImageDraw.Draw(img)
    for s in items:
        color = _color(s)
        if mono is not None:
            # Monochrome (Android 13+) : une seule teinte, les creux et la tranche sont retires.
            if color == EDGE:
                continue
            _paint(d, s, k, (0, 0, 0, 0) if color in (CUT, EMBER) else mono + (255,))
        else:
            _paint(d, s, k, color + (255,))
    return img


def render_mark(px: int, full_bleed: bool = False) -> Image.Image:
    """Icone complete. full_bleed : carre plein, sans coins (iOS et Android appliquent leur masque)."""
    ss = 4 if px <= 256 else 2
    big = px * ss
    k = big / SIZE
    if full_bleed:
        mask = Image.new("L", (big, big), 255)
    else:
        mask = Image.new("L", (big, big), 0)
        ImageDraw.Draw(mask).polygon([(x * k, y * k) for x, y in squircle(SIZE)], fill=255)
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    img.paste(_gradient(big), (0, 0), mask)
    img = _draw_glyph(img, k, glyph(), mask)
    out = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    out.paste(img, (0, 0), mask)
    return out.resize((px, px), Image.LANCZOS)


def render_mac(px: int) -> Image.Image:
    """Icone macOS : superellipse reduite au gabarit Big Sur, posee sur une ombre douce."""
    big = px * (4 if px <= 256 else 2)
    inner = round(big * MAC_SCALE)
    tile = render_mark(inner)
    canvas = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    offset = (big - inner) // 2
    shadow = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    alpha = tile.split()[3].point(lambda a: round(a * 0.30))
    shadow.paste(Image.new("RGBA", tile.size, (0, 0, 0, 255)), (offset, offset + round(big * 0.012)), alpha)
    shadow = shadow.filter(ImageFilter.GaussianBlur(big * 0.012))
    canvas = Image.alpha_composite(canvas, shadow)
    canvas.alpha_composite(tile, (offset, offset))
    return canvas.resize((px, px), Image.LANCZOS)


def render_adaptive_foreground(px: int, mono: bool = False) -> Image.Image:
    """Calque avant de l'icone adaptative Android : la manette seule, dans la zone sure."""
    ss = 4 if px <= 256 else 2
    big = px * ss
    k = big / SIZE
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    img = _draw_glyph(img, k, glyph_scaled(ADAPTIVE_SCALE), None, shadow=not mono, mono=WHITE if mono else None)
    return img.resize((px, px), Image.LANCZOS)


def render_adaptive_background(px: int) -> Image.Image:
    return _gradient(px * 2).resize((px, px), Image.LANCZOS)


def render_splash(px: int) -> Image.Image:
    """Ecran de lancement : l'icone seule, sans marge, posee par le systeme sur le fond encre."""
    return render_mark(px)


def font(names: tuple[str, ...], size: int) -> ImageFont.FreeTypeFont:
    candidates = [FONTS / n for n in names] + [Path("C:/Windows/Fonts") / n for n in names] + [
        Path("C:/Windows/Fonts/segoeuib.ttf"),
        Path("/System/Library/Fonts/SFNS.ttf"),
        Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"),
    ]
    for candidate in candidates:
        if candidate.exists():
            return ImageFont.truetype(str(candidate), size)
    return ImageFont.load_default(size)


def render_logo(height: int = 320, dark: bool = False) -> Image.Image:
    scale = height / 320
    w = round(1240 * scale)
    img = Image.new("RGBA", (w, height), (0, 0, 0, 0))
    img.alpha_composite(render_mark(round(288 * scale)), (round(16 * scale), round(16 * scale)))
    d = ImageDraw.Draw(img)
    word = (TEXT_DARK if dark else INK) + (255,)
    accent = (VOLT if dark else VOLT_DEEP) + (255,)
    bold = font(("SpaceGrotesk-Bold.ttf", "segoeuib.ttf"), round(132 * scale))
    x = 352 * scale
    for ch in WORDMARK:
        d.text((x, 176 * scale), ch, font=bold, fill=word, anchor="ls")
        x += d.textlength(ch, font=bold) - 2 * scale
    x = 356 * scale
    f = font(("SpaceGrotesk-Medium.ttf", "seguisb.ttf", "segoeui.ttf"), round(72 * scale))
    for ch in TAGLINE:
        d.text((x, 262 * scale), ch, font=f, fill=accent, anchor="ls")
        x += d.textlength(ch, font=f) + 30 * scale
    # Recadre a droite sur le texte reel (les polices n'ont pas toutes la meme chasse).
    bbox = img.getbbox()
    return img.crop((0, 0, min(w, bbox[2] + round(16 * scale)), height)) if bbox else img


# ----------------------------------------------------------------------------- Ecriture

def write(path: Path, data: str | bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    if isinstance(data, str):
        path.write_text(data, encoding="utf-8", newline="\n")
    else:
        path.write_bytes(data)
    print("ecrit", path.relative_to(ROOT))


def save_png(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True)
    print("ecrit", path.relative_to(ROOT))


def save_ico(img: Image.Image, path: Path, sizes: list[tuple[int, int]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, sizes=sizes)
    print("ecrit", path.relative_to(ROOT))


def opaque(img: Image.Image) -> Image.Image:
    """iOS refuse la transparence : aplat sur le volt fonce de la marque."""
    base = Image.new("RGBA", img.size, VOLT_BOTTOM + (255,))
    base.alpha_composite(img)
    return base.convert("RGB")


ICO_SIZES = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
ANDROID_DENSITIES = (("mdpi", 1.0), ("hdpi", 1.5), ("xhdpi", 2.0), ("xxhdpi", 3.0), ("xxxhdpi", 4.0))

ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<!-- Genere par branding/generate.py : ne pas modifier a la main. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />
</adaptive-icon>
"""

LAUNCH_XML = f"""<?xml version="1.0" encoding="utf-8"?>
<!-- Genere par branding/generate.py : fond encre et icone centree. -->
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/launch_background" />
    <item>
        <bitmap android:gravity="center" android:src="@drawable/launch_image" />
    </item>
</layer-list>
"""

COLORS_XML = f"""<?xml version="1.0" encoding="utf-8"?>
<!-- Genere par branding/generate.py. -->
<resources>
    <color name="launch_background">{rgb(INK)}</color>
</resources>
"""


def brand_assets() -> None:
    write(OUT / f"{FILE_PREFIX}-mark.svg", mark_svg())
    write(OUT / f"{FILE_PREFIX}-logo.svg", logo_svg())
    write(OUT / f"{FILE_PREFIX}-logo-dark.svg", logo_svg(dark=True))
    for px in (1024, 512, 256, 128):
        save_png(render_mark(px), OUT / f"{FILE_PREFIX}-mark-{px}.png")
    save_png(render_logo(320), OUT / f"{FILE_PREFIX}-logo.png")
    save_png(render_logo(320, dark=True), OUT / f"{FILE_PREFIX}-logo-dark.png")


def next_assets() -> None:
    """Next.js (si present) : app/favicon.ico, app/icon.svg et app/apple-icon.png par convention."""
    web = ROOT / "frontend"
    if not (web / "app").exists():
        return
    save_ico(render_mark(256), web / "app" / "favicon.ico", ICO_SIZES)
    write(web / "app" / "icon.svg", mark_svg())
    save_png(opaque(render_mark(180, full_bleed=True)), web / "app" / "apple-icon.png")
    brand = web / "public" / "brand"
    write(brand / f"{FILE_PREFIX}-mark.svg", mark_svg())
    write(brand / f"{FILE_PREFIX}-logo.svg", logo_svg())
    write(brand / f"{FILE_PREFIX}-logo-dark.svg", logo_svg(dark=True))
    save_png(render_mark(192), brand / "icon-192.png")
    save_png(render_mark(512), brand / "icon-512.png")
    save_png(opaque(render_mark(512, full_bleed=True)), brand / "icon-maskable-512.png")


def flutter_assets() -> None:
    if not APP.exists():
        return
    # Windows (.ico multi-tailles).
    if (APP / "windows").exists():
        save_ico(render_mark(256), APP / "windows" / "runner" / "resources" / "app_icon.ico", ICO_SIZES)

    # Android : icone classique (< 8.0) + adaptative (fond degrade, manette, monochrome 13+) + lancement.
    res = APP / "android" / "app" / "src" / "main" / "res"
    if res.exists():
        for folder, density in ANDROID_DENSITIES:
            legacy = round(48 * density)
            adaptive = round(108 * density)
            save_png(render_mark(legacy), res / f"mipmap-{folder}" / "ic_launcher.png")
            save_png(render_adaptive_foreground(adaptive), res / f"mipmap-{folder}" / "ic_launcher_foreground.png")
            save_png(render_adaptive_background(adaptive), res / f"mipmap-{folder}" / "ic_launcher_background.png")
            save_png(render_adaptive_foreground(adaptive, mono=True), res / f"mipmap-{folder}" / "ic_launcher_monochrome.png")
            save_png(render_splash(round(96 * density)), res / f"drawable-{folder}" / "launch_image.png")
        write(res / "mipmap-anydpi-v26" / "ic_launcher.xml", ADAPTIVE_XML)
        for folder in ("drawable", "drawable-v21"):
            if (res / folder).exists():
                write(res / folder / "launch_background.xml", LAUNCH_XML)
        write(res / "values" / "colors.xml", COLORS_XML)

    # iOS : chaque entree du catalogue AppIcon, opaque et plein cadre (iOS applique ses coins).
    _appiconset(APP / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset",
                lambda px: opaque(render_mark(px, full_bleed=True)))
    # macOS : gabarit Big Sur (marge + ombre), transparence conservee.
    _appiconset(APP / "macos" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset", render_mac)

    # Web : favicon et icones PWA (classiques et « maskable » plein cadre).
    web = APP / "web"
    if web.exists():
        save_png(render_mark(64), web / "favicon.png")
        save_png(render_mark(192), web / "icons" / "Icon-192.png")
        save_png(render_mark(512), web / "icons" / "Icon-512.png")
        save_png(opaque(render_mark(192, full_bleed=True)), web / "icons" / "Icon-maskable-192.png")
        save_png(opaque(render_mark(512, full_bleed=True)), web / "icons" / "Icon-maskable-512.png")

    # Assets affiches dans l'application (connexion, barre de navigation, a propos) et source 1024
    # pour un eventuel flutter_launcher_icons.
    assets = APP / "assets"
    save_png(render_mark(256), assets / "branding" / "mark.png")
    save_png(render_logo(160), assets / "branding" / "logo.png")
    save_png(render_logo(160, dark=True), assets / "branding" / "logo-dark.png")
    save_png(render_mark(1024), assets / "icon" / "app_icon.png")
    save_png(render_adaptive_foreground(1024), assets / "icon" / "app_icon_foreground.png")


def _appiconset(appicon: Path, render) -> None:
    contents = appicon / "Contents.json"
    if not contents.exists():
        return
    done: set[str] = set()
    for image in json.loads(contents.read_text(encoding="utf-8")).get("images", []):
        filename = image.get("filename")
        if not filename or filename in done:
            continue
        points = float(image["size"].split("x")[0])
        scale = float(image.get("scale", "1x").rstrip("x"))
        save_png(render(round(points * scale)), appicon / filename)
        done.add(filename)


def main() -> None:
    brand_assets()
    next_assets()
    flutter_assets()


if __name__ == "__main__":
    os.chdir(ROOT)
    main()
