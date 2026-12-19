"""Rebuild NiceRice's Lucide assets from the pinned lucide-static archive."""
from hashlib import sha256
import json
from pathlib import Path
import sys
import tarfile
from xml.etree import ElementTree

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path

ROOT = Path(__file__).resolve().parent
VERSION = "1.94.0"
ARCHIVE_HASH = "87657154b89374c1d11842cfe2e86f128d5a0991ef28324e6442d8b1ec8fe124"
ICONS = dict(search="search", close="x", right="chevron-right", left="chevron-left",
             check="check", enter="corner-down-left", lock="lock", bluetooth="bluetooth",
             wifi="wifi", wired="monitor", moon="moon", image="image", sound="volume-2",
             muted="volume-x", music="music-2", play="play", pause="pause", prev="skip-back",
             next="skip-forward", bell="bell", folder="folder", calendar="calendar-days",
             globe="globe", terminal="square-terminal", plane="send", chat="message-circle",
             headset="headphones", sliders="sliders-horizontal", app="layout-grid",
             reload="refresh-cw", shield="shield-check", equalizer="audio-lines",
             quiet="volume", medium="volume-1", off="volume-off", disconnected="wifi-off",
             code="code-xml", game="gamepad-2", video="circle-play", book="book-open", note="music")
TRAY = ("chat", "equalizer", "note", "plane", "shield")


def build(archive, dest=ROOT / "lucide"):
    if sha256(archive.read_bytes()).hexdigest() != ARCHIVE_HASH:
        raise ValueError(f"Expected the official lucide-static-{VERSION}.tgz archive")
    dest.mkdir(exist_ok=True, parents=True)
    with tarfile.open(archive, "r:gz") as package:
        def asset(name):
            return package.extractfile("package/" + name).read()

        # Resolve aliases through the upstream map. Some glyph names in the
        # font differ from the current public icon names.
        numbers = json.loads(asset("font/codepoints.json"))
        source = ElementTree.fromstring(asset("font/lucide.svg"))
        paths = {g.get("unicode"): g.get("d") for g in source.findall(".//{*}glyph")}
        license_text = asset("LICENSE")
        for name in TRAY:
            svg = asset(f"icons/{ICONS[name]}.svg").decode()
            svg = svg.replace('width="24"', 'width="56"', 1).replace('height="24"', 'height="56"', 1)
            (dest / (name + ".svg")).write_text(svg.replace("currentColor", "#e1e4eb"))
        (dest / "LICENSE").write_bytes(license_text)

    codes = {name: 0xF5200 + i for i, name in enumerate(ICONS)}
    font = FontBuilder(1000, isTTF=True)
    font.setupGlyphOrder([".notdef", *ICONS])
    font.setupCharacterMap({point: name for name, point in codes.items()})
    outlines = {".notdef": TTGlyphPen(None).glyph()}
    for name, slug in ICONS.items():
        pen = TTGlyphPen(None)
        # Match the baseline of NiceRice Solar and SF while retaining Lucide's
        # stroke widths and original 24-unit alignment, including speaker waves.
        target = TransformPen(Cu2QuPen(pen, 0.3), (1, 0, 0, 1, 0, -188))
        parse_path(paths[chr(numbers[slug])], target)
        outlines[name] = pen.glyph()
    font.setupGlyf(outlines)
    font.setupHorizontalMetrics({n: (1000, getattr(g, "xMin", 0)) for n, g in outlines.items()})
    font.setupHorizontalHeader(ascent=812, descent=-188)
    font.setupNameTable(dict(familyName="NiceRice Lucide", styleName="Regular",
                             fullName="NiceRice Lucide Regular", psName="NiceRiceLucide-Regular",
                             uniqueFontIdentifier="NiceRiceLucide-" + VERSION,
                             version="Version " + VERSION, designer="Lucide Icons and Contributors",
                             licenseDescription=license_text.decode(), licenseInfoURL="https://lucide.dev/license"))
    font.setupOS2(sTypoAscender=812, sTypoDescender=-188, usWinAscent=812, usWinDescent=188)
    font.setupPost()
    font.font["head"].created = font.font["head"].modified = 3881520000
    font.save(dest / "NiceRiceLucide.ttf")
    mapping = {name: chr(code) for name, code in codes.items()}
    (dest / "glyphs.json").write_text(json.dumps(mapping, indent=2) + "\n")


if __name__ == "__main__":
    build(Path(sys.argv[1]))
