"""Subset the fonts in a disposable copy of game/ before Godot imports it."""

from io import BytesIO
from pathlib import Path
import re
import sys

from fontTools import subset
from fontTools.ttLib import TTFont


SOURCE = Path(__file__).resolve().parents[2] / "game"
FONTS = (
    ("NotoSansSC.ttf", "OFL.txt", "Fufeng Text"),
    ("MaShanZheng.ttf", "MaShanZheng-OFL.txt", "Fufeng Brush"),
)


def characters(project):
    # Generated numbers, keyboard labels and the literal text of all rooms,
    # settings, menus, HUDs and any exported text resources.
    required = set(range(32, 127))
    for path in project.rglob("*"):
        if path.suffix not in {".gd", ".tscn", ".tres", ".godot", ".csv", ".json"}:
            continue
        if ".godot" in path.relative_to(project).parts or not path.is_file():
            continue
        text = path.read_text(encoding="utf-8-sig")
        required.update(ord(c) for c in text if c.isprintable())
        required.update(int(c, 16) for c in re.findall(r"\\u([0-9a-fA-F]{4})", text))
    # Extra punctuation, non-US key labels, arrows and full-width variants.
    extra = set()
    for first, last in [(0xA0, 0x24F), (0x370, 0x52F), (0x2000, 0x206F),
                        (0x2190, 0x21FF), (0x3000, 0x303F), (0xFF01, 0xFFEF)]:
        extra.update(range(first, last + 1))
    return required, extra


def subset_font(path, license_text, family, required, extra):
    font = TTFont(path, recalcTimestamp=False)
    supported = set(font.getBestCmap())
    # The brush font has no middle dot. Menus already use the body fallback.
    if family == "Fufeng Text" and required - supported:
        raise ValueError(f"Missing text glyphs: {sorted(required - supported)}")
    selected = (required | extra) & supported
    options = subset.Options()
    options.name_IDs = options.name_languages = options.layout_features = ["*"]
    cutter = subset.Subsetter(options=options)
    cutter.populate(unicodes=selected)
    cutter.subset(font)

    # Keep the attribution, trademark and axis/instance records. Give the
    # derivatives distinct family names and embed each complete original OFL.
    style = font["name"].getDebugName(17) or "Regular"
    prefix = family.replace(" ", "")
    postscript = f"{prefix}-{style}"
    names = {
        1: family if style == "Regular" else f"{family} {style}",
        3: f"1.0;FFX;{postscript}", 4: f"{family} {style}", 6: postscript,
        13: license_text, 16: family, 21: family, 25: prefix,
    }
    for record in font["name"].names:
        if record.nameID in names:
            record.string = names[record.nameID].encode(record.getEncoding())
    output = BytesIO()
    font.save(output)
    check = TTFont(output)
    if not selected.issubset(check.getBestCmap()) or check["name"].getDebugName(13) != license_text:
        raise ValueError(f"Glyph or license verification failed for {family}")
    print(f"{family}: {len(selected)} characters, {path.stat().st_size} -> {output.tell()} bytes")
    return output.getvalue()


def main(project):
    if project.is_relative_to(SOURCE) or not (project / "project.godot").is_file():
        raise SystemExit("Pass a disposable copy of game/, never the source project.")
    required, extra = characters(project)
    results = {}
    for filename, license_name, family in FONTS:
        path = project / "fonts" / filename
        if not path.resolve().is_relative_to(project) or path.samefile(SOURCE / "fonts" / filename):
            raise SystemExit("Expected independent copies of both fonts.")
        license_text = (SOURCE / "fonts" / license_name).read_text(encoding="utf-8")
        results[path] = subset_font(path, license_text, family, required, extra)
    for path, data in results.items():
        path.write_bytes(data)
    print(f"WEB_FONTS_OK {len(required)} required characters")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Usage: fonts.py <copied-project-directory>")
    main(Path(sys.argv[1]).resolve())
