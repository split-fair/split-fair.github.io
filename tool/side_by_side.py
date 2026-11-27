"""Compose the direction-C mockups next to the Flutter goldens.

    python tool/side_by_side.py [MOCK_DIR] [OUT_PNG]

MOCK_DIR defaults to the redesign folder on D:, OUT_PNG to
D:/ProjectAssets/SplitFair/redesign_2026-11/c_delta_mock_vs_flutter.png.
Goldens come from `flutter test test/screenshots --update-goldens`.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
GOLDENS = ROOT / "test" / "screenshots" / "goldens"
MOCKS = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("D:/Data_Recovery/0_Projects/SplitFair/Assets/redesign_2026-11/mockups")
OUT = Path(sys.argv[2]) if len(sys.argv) > 2 else Path("D:/ProjectAssets/SplitFair/redesign_2026-11/c_delta_mock_vs_flutter.png")
SCREENS = [("1_home", "Home"), ("2_input", "Room input"), ("3_results", "Results"), ("4_share", "Share")]
SCALE = 0.42
GAP, PAD, HEAD = 36, 60, 120


def font(size):
    for name in ["arialbd.ttf", "DejaVuSans-Bold.ttf"]:
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default()


def main():
    pairs = []
    for key, label in SCREENS:
        mock = Image.open(MOCKS / f"c_delta_{key}.png").convert("RGB")
        gold = Image.open(GOLDENS / f"c_delta_{key}.png").convert("RGB")
        size = (int(mock.width * SCALE), int(mock.height * SCALE))
        pairs.append((label, mock.resize(size, Image.LANCZOS), gold.resize(size, Image.LANCZOS)))
    w, h = pairs[0][1].size
    cols = len(pairs) * 2
    sheet = Image.new("RGB", (PAD * 2 + cols * w + (cols - 1) * GAP + (len(pairs) - 1) * GAP, PAD * 2 + HEAD + h), "#5B6762")
    d = ImageDraw.Draw(sheet)
    x = PAD
    for label, mock, gold in pairs:
        d.text((x, PAD), label, fill="white", font=font(38))
        d.text((x, PAD + 52), "Mock", fill="#D6DED9", font=font(26))
        d.text((x + w + GAP, PAD + 52), "Flutter", fill="#D6DED9", font=font(26))
        sheet.paste(mock, (x, PAD + HEAD))
        sheet.paste(gold, (x + w + GAP, PAD + HEAD))
        x += 2 * w + 2 * GAP
    OUT.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(OUT, optimize=True)
    print(OUT, sheet.size)


if __name__ == "__main__":
    main()
