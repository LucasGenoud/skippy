#!/usr/bin/env python3
"""Build app/assets/icons/SkippyIcons.ttf, the glyphs Material Icons lacks.

Each glyph is drawn on Material's 24 unit grid as filled contours, y down,
the same numbers as its SVG path in web/src/lib/theme/material-icons.ts.
A contour is a list of points; ("q", control, end) is a quadratic curve.

    python3 scripts/build-icon-font.py
"""

from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

GRID = 24
UNITS_PER_EM = 960
SCALE = UNITS_PER_EM // GRID
FAMILY = "SkippyIcons"
STYLE = "Regular"
OUT = Path(__file__).resolve().parent.parent / "app/assets/icons/SkippyIcons.ttf"

# The Markdown mark: a 2 unit frame, a blocky M and a down arrow.
#
#   +--------------------+
#   | |\  /|     |  |    |
#   | | \/ |   __|  |__  |
#   | |    |   \      /  |
#   | |    |    \    /   |
#   | |    |     \  /    |
#   +--------------------+
MARKDOWN = [
    # Frame, outside then inside, wound the other way to cut the hole.
    [(4.5, 4.5), (19.5, 4.5), ("q", (23, 4.5), (23, 8)), (23, 16), ("q", (23, 19.5), (19.5, 19.5)),
     (4.5, 19.5), ("q", (1, 19.5), (1, 16)), (1, 8), ("q", (1, 4.5), (4.5, 4.5))],
    [(4.5, 6.5), ("q", (3, 6.5), (3, 8)), (3, 16), ("q", (3, 17.5), (4.5, 17.5)), (19.5, 17.5),
     ("q", (21, 17.5), (21, 16)), (21, 8), ("q", (21, 6.5), (19.5, 6.5))],
    # M
    [(4.5, 15.5), (4.5, 8.5), (6.5, 8.5), (8.5, 11.1), (10.5, 8.5), (12.5, 8.5), (12.5, 15.5),
     (10.5, 15.5), (10.5, 11.5), (8.5, 14.1), (6.5, 11.5), (6.5, 15.5)],
    # Arrow
    [(16.5, 15.5), (13.5, 12.1), (15.5, 12.1), (15.5, 8.5), (17.5, 8.5), (17.5, 12.1), (19.5, 12.1)],
]

GLYPHS = {0xE000: ("markdown", MARKDOWN)}


def _point(p):
    """Grid (y down) to font units (y up)."""
    return (round(p[0] * SCALE), round((GRID - p[1]) * SCALE))


def _glyph(contours):
    # Clockwise on screen stays clockwise in font units, which is the way
    # TrueType fills; the frame's inner contour runs the other way.
    pen = TTGlyphPen(None)
    for contour in contours:
        pen.moveTo(_point(contour[0]))
        for step in contour[1:]:
            if isinstance(step[0], str):
                pen.qCurveTo(_point(step[1]), _point(step[2]))
            else:
                pen.lineTo(_point(step))
        pen.closePath()
    return pen.glyph()


def main():
    fb = FontBuilder(UNITS_PER_EM, isTTF=True)
    names = [".notdef"] + [name for name, _ in GLYPHS.values()]
    fb.setupGlyphOrder(names)
    fb.setupCharacterMap({code: name for code, (name, _) in GLYPHS.items()})
    glyphs = {".notdef": TTGlyphPen(None).glyph()}
    glyphs.update({name: _glyph(contours) for name, contours in GLYPHS.values()})
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics({name: (UNITS_PER_EM, 0) for name in names})
    fb.setupHorizontalHeader(ascent=UNITS_PER_EM, descent=0)
    # App Store validation refuses a font without its full and PostScript names.
    fb.setupNameTable({
        "familyName": FAMILY,
        "styleName": STYLE,
        "uniqueFontIdentifier": f"{FAMILY}-{STYLE}",
        "fullName": f"{FAMILY} {STYLE}",
        "version": "Version 1.000",
        "psName": f"{FAMILY}-{STYLE}",
    })
    fb.setupOS2(sTypoAscender=UNITS_PER_EM, sTypoDescender=0, usWinAscent=UNITS_PER_EM, usWinDescent=0)
    fb.setupPost()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    fb.save(str(OUT))
    print(f"wrote {OUT}")


if __name__ == "__main__":
    main()
