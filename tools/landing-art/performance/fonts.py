"""Subset the existing brand fonts for the English and Turkish film."""
from pathlib import Path
from sys import argv

from fontTools import subset
from fontTools.ttLib import TTFont


def build(source, output, family):
    font = TTFont(source, recalcTimestamp=False)
    options = subset.Options()
    options.name_IDs.extend([13, 14, 25])
    options.layout_features = ["*"]
    selected = subset.Subsetter(options)
    selected.populate(unicodes=subset.parse_unicodes(
        "0000-017F,2000-206F,20AC,20BA,2122,2190-2199,2212"
    ))
    selected.subset(font)
    # Give the derived fonts distinct family and PostScript names. Preserve
    # the original copyright and license records in the WOFF2 metadata.
    names = font["name"]
    original = names.getDebugName(1)
    for record in names.names:
        if record.nameID in (1, 3, 4, 6, 16, 21, 25) or record.nameID > 255:
            value = record.toUnicode().replace(original, family)
            value = value.replace(original.replace(" ", ""), family.replace(" ", ""))
            record.string = value.encode(record.getEncoding())
    font.flavor = "woff2"
    font.save(output)


if __name__ == "__main__":
    fonts = Path(__file__).resolve().parents[2] / "fonts"
    dest = Path(argv[1])
    dest.mkdir(exist_ok=True, parents=True)
    build(fonts / "PlayfairDisplay-Variable.ttf", dest / "story-serif.woff2", "Ruella Story Serif")
    build(fonts / "PlayfairDisplay-Italic-Variable.ttf", dest / "story-italic.woff2", "Ruella Story Serif")
    build(fonts / "PlusJakartaSans-Variable.ttf", dest / "story-sans.woff2", "Ruella Story Sans")
