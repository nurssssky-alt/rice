"""Build the local SF Symbols option. No Apple font or artwork is part of the checkout."""
from hashlib import sha256
from io import BytesIO
import os
from pathlib import Path

# The PUA numbers are specific to this revision of SF Pro. Other builds can
# put completely different symbols at the same positions.
FONT_HASH = "216c8f70fc35fb8161d03a7f8ddf5fff5760e1879688d70eb20ed9779b8ffee2"
CODES = {
    "search": 0x1002AB, "close": 0x100184, "right": 0x10018A, "left": 0x100189,
    "check": 0x100185, "enter": 0x100134, "lock": 0x1003A0, "bluetooth": 0x100487,
    "wifi": 0x100647, "wired": 0x1008B9, "moon": 0x1001B9, "image": 0x1003C5,
    "sound": 0x1002A8, "muted": 0x1002A2, "music": 0x10046A, "play": 0x100284,
    "pause": 0x100286, "prev": 0x10028E, "next": 0x100290, "bell": 0x1002D9,
    "folder": 0x100215, "calendar": 0x100249, "globe": 0x1001AA, "terminal": 0x100A7C,
    "plane": 0x10021F, "chat": 0x10057A, "headset": 0x100448, "sliders": 0x100306,
    "app": 0x1001F7, "reload": 0x100148, "shield": 0x100666, "equalizer": 0x10066B,
    "quiet": 0x1002A4, "medium": 0x1002A6, "off": 0x1002A0, "disconnected": 0x100648,
    "code": 0x10065A, "game": 0x1006F8, "video": 0x100295, "book": 0x10023F,
    "note": 0x100469,
}
TRAY = {"chat", "equalizer", "note", "plane", "shield"}


def source(config):
    override = os.environ.get("NICERICE_SF_FONT")
    paths = [Path(override).expanduser()] if override else []
    for path in paths:
        if path.is_file() and path.stat().st_size == 6110460:
            data = path.read_bytes()
            if sha256(data).hexdigest() == FONT_HASH:
                return data
    raise ValueError("Для SF нужен локальный sf-pro.ttf версии 16.0d18e1. "
                     "Укажи NICERICE_SF_FONT или выбери --icons solar.")


def build(config):
    data = source(config)
    try:
        from fontTools.fontBuilder import FontBuilder
        from fontTools.ttLib import TTFont
        from fontTools.pens.boundsPen import BoundsPen
        from fontTools.pens.recordingPen import DecomposingRecordingPen
        from fontTools.pens.svgPathPen import SVGPathPen
        from fontTools.pens.transformPen import TransformPen
        from fontTools.pens.ttGlyphPen import TTGlyphPen
    except ImportError as exc:
        raise ValueError("Для локального варианта SF нужен python-fonttools") from exc

    original = TTFont(BytesIO(data), lazy=True)
    cmap = original.getBestCmap()
    glyphs = original.getGlyphSet(location={"opsz": 17, "wght": 350})
    codes = {name: 0xF5100 + i for i, name in enumerate(CODES)}
    outlines = {".notdef": TTGlyphPen(None).glyph()}
    tray = {}
    font = FontBuilder(2048, isTTF=True)
    font.setupGlyphOrder([".notdef", *CODES])
    font.setupCharacterMap({point: name for name, point in codes.items()})
    def outline(code):
        pen = DecomposingRecordingPen(glyphs)
        glyphs[cmap[code]].draw(pen)
        bounds = BoundsPen(None)
        pen.replay(bounds)
        x0, y0, x1, y1 = bounds.bounds
        return pen, bounds.bounds, max(x1 - x0, y1 - y0)

    shapes = {name: outline(code) for name, code in CODES.items()}
    for name, (pen, (x0, y0, x1, y1), span) in shapes.items():
        # A common square box keeps controls stationary as their symbols change.
        # Let thin navigation marks take a little less space than a device icon.
        extent = 0.88
        if name in {"left", "right", "close", "check", "play", "pause", "prev", "next"}:
            extent = 0.71
        elif name in {"image", "wired", "game", "code", "terminal", "sound", "headset"}:
            extent = 0.94
        elif name in {"medium", "quiet", "off", "muted"}:
            # Use the same cone height as the three-wave speaker.
            span = shapes["sound"][2]
            extent = 0.94
        scale = 2048 * extent / span
        left = 1024 - scale * (x0 + x1) / 2
        center = 640 - scale * (y0 + y1) / 2
        output = TTGlyphPen(None)
        pen.replay(TransformPen(output, (scale, 0, 0, scale, left, center)))
        outlines[name] = output.glyph()
        if name in TRAY:
            svg = SVGPathPen(None, ntos=lambda n: str(round(n, 2)))
            pen.replay(TransformPen(svg, (scale, 0, 0, -scale, left, 1664 - center)))
            tray[name] = ('<svg xmlns="http://www.w3.org/2000/svg" width="56" height="56" '
                          'viewBox="0 0 2048 2048"><path fill="#e1e4eb" d="'
                          + svg.getCommands() + '"/></svg>\n')
    font.setupGlyf(outlines)
    font.setupHorizontalMetrics({n: (2048, getattr(g, "xMin", 0)) for n, g in outlines.items()})
    font.setupHorizontalHeader(ascent=1664, descent=-384)
    names = dict(familyName="NiceRice SF", styleName="Regular", fullName="NiceRice SF Regular",
                 psName="NiceRiceSF-Regular", uniqueFontIdentifier="NiceRiceSF-Regular-1.0",
                 version="Version 1.0")
    for number, name in [(0, "copyright"), (7, "trademark"), (8, "manufacturer"),
                         (13, "licenseDescription"), (14, "licenseInfoURL")]:
        value = original["name"].getDebugName(number)
        if value:
            names[name] = value
    font.setupNameTable(names)
    font.setupOS2(sTypoAscender=1664, sTypoDescender=-384, usWinAscent=1664, usWinDescent=384)
    font.setupPost()
    font.font["head"].created = font.font["head"].modified = 3881520000
    buf = BytesIO()
    font.save(buf)
    return buf.getvalue(), {name: chr(point) for name, point in codes.items()}, tray
