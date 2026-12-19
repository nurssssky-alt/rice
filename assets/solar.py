"""Rebuild the tiny Solar subset from Iconify's json/solar.json using fontTools."""
import json
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.areaPen import AreaPen
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.pointInsidePen import PointInsidePen
from fontTools.pens.recordingPen import RecordingPen
from fontTools.pens.reverseContourPen import ReverseContourPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path

ROOT = Path(__file__).resolve().parent
ICONS = dict(search="magnifier", close="close", right="alt-arrow-right",
             left="alt-arrow-left", check="check", enter="undo-left", lock="lock-keyhole",
             bluetooth="bluetooth", wifi="wi-fi", wired="monitor", moon="moon",
             image="gallery", sound="volume-loud", muted="volume-cross", music="music-note-2",
             play="play-bold", pause="pause-bold", prev="skip-previous-bold", next="skip-next-bold",
             bell="bell", folder="folder", calendar="calendar", globe="global", terminal="programming",
             plane="plane", chat="chat-round-dots", headset="headphones-round", sliders="tuning-2",
             app="widget", reload="refresh", shield="shield-check", equalizer="soundwave",
             quiet="volume-small", medium="volume", off="volume-off", disconnected="wi-fi-off",
             code="code-square", game="gamepad", video="play-circle", book="document-text",
             note="music-notes")
TRAY = ["chat", "equalizer", "note", "plane", "shield"]


def outline(path, output):
    """Translate Solar's even-odd SVG holes into TrueType's winding rule."""
    drawing = RecordingPen()
    parse_path(path, drawing)
    contours = []
    start = 0
    for i, (op, _) in enumerate(drawing.value):
        if op in {"closePath", "endPath"}:
            pen = RecordingPen()
            pen.value = drawing.value[start:i] + [("closePath", ())]
            contours.append(pen)
            start = i + 1
    for contour in contours:
        inside = PointInsidePen(None, contour.value[0][1][0], evenOdd=True)
        for other in contours:
            if other is not contour:
                other.replay(inside)
        area = AreaPen(None)
        contour.replay(area)
        reverse = (area.value > 0) == inside.getResult()
        contour.replay(ReverseContourPen(output) if reverse else output)


def build(path):
    source = json.loads(path.read_text())
    assert source["prefix"] == "solar" and source["info"]["license"]["spdx"] == "CC-BY-4.0"
    font = FontBuilder(2400, isTTF=True)
    names = [".notdef", *ICONS]
    font.setupGlyphOrder(names)
    codes = {name: 0xF5000 + i for i, name in enumerate(ICONS)}
    font.setupCharacterMap({code: name for name, code in codes.items()})
    glyphs = {".notdef": TTGlyphPen(None).glyph()}
    for name, slug in ICONS.items():
        key = slug if slug.endswith("-bold") else slug + "-outline"
        body = source["icons"][key]["body"]
        pen = TTGlyphPen(None)
        view = TransformPen(Cu2QuPen(pen, 0.6), (100, 0, 0, -100, 0, 1950))
        assert body.count("<path") and "transform=" not in body
        for element in ET.fromstring("<svg>" + body + "</svg>").iter("path"):
            outline(element.attrib["d"], view)
        glyphs[name] = pen.glyph()
        if name in TRAY:
            svg = '<svg xmlns="http://www.w3.org/2000/svg" width="56" height="56" viewBox="0 0 24 24">'
            (ROOT.parent / f"config/waybar/icons/{name}.svg").write_text(
                svg + body.replace("currentColor", "#e1e4eb") + "</svg>\n")
    font.setupGlyf(glyphs)
    font.setupHorizontalMetrics({n: (2400, getattr(g, "xMin", 0)) for n, g in glyphs.items()})
    font.setupHorizontalHeader(ascent=1950, descent=-450)
    font.setupNameTable(dict(familyName="NiceRice Solar", styleName="Regular",
                             fullName="NiceRice Solar Regular", psName="NiceRiceSolar-Regular",
                             uniqueFontIdentifier="NiceRiceSolar-Regular-1.0", version="Version 1.0",
                             designer="Damir Tuarshe / 480 Design", licenseDescription="CC BY 4.0",
                             licenseInfoURL="https://creativecommons.org/licenses/by/4.0/",
                             description="Solar icons converted to a monochrome subset for NiceRice"))
    font.setupOS2(sTypoAscender=1950, sTypoDescender=-450, usWinAscent=1950, usWinDescent=450)
    font.setupPost()
    font.font["head"].created = font.font["head"].modified = 3881520000
    font.save(ROOT / "NiceRiceSolar.ttf")
    mapping = {n: chr(c) for n, c in codes.items()}
    (ROOT.parent / "config/nicerice/solar.json").write_text(json.dumps(mapping, indent=2) + "\n")


if __name__ == "__main__":
    build(Path(sys.argv[1]))
