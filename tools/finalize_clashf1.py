"""One-time deterministic brand asset conversion. Run from repository root."""
from pathlib import Path
from PIL import Image
import re
import subprocess

root = Path(".")
marker = root / "assets/.clashf1-rotated"
if not marker.exists():
    launchers = list(root.glob("android/app/src/main/res/mipmap-*/ic_launcher*.webp"))
    launchers.append(root / "android/app/src/main/ic_launcher-playstore.png")
    for path in launchers:
        if not path.is_file():
            continue
        im = Image.open(path).convert("RGBA").transpose(Image.Transpose.ROTATE_180)
        # Background pixels are neutral white/grey; keep original colored logo.
        pixels = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = pixels[x, y]
                if a and min(r, g, b) >= 215 and max(r, g, b) - min(r, g, b) <= 18:
                    pixels[x, y] = (0, 0, 0, a)
        if path.suffix == ".webp":
            im.save(path, lossless=True)
        else:
            im.save(path)
    for path in [root / "assets/images/icon.png", *root.glob("assets/images/icon/*.png")]:
        if path.is_file():
            im = Image.open(path).convert("RGBA").transpose(Image.Transpose.ROTATE_180)
            im.save(path)
    for path in [root / "assets/images/icon.ico", *root.glob("assets/images/icon/*.ico")]:
        if path.is_file():
            with Image.open(path) as original:
                sizes = sorted(original.ico.sizes())
                layers = [original.ico.getimage(size).convert("RGBA").transpose(Image.Transpose.ROTATE_180) for size in sizes]
            layers[-1].save(path, format="ICO", sizes=sizes, append_images=layers[:-1])
    marker.write_text("180-degree brand icon rotation applied\n", encoding="utf-8")

# Keep source package names, internal identifiers and upstream attribution/URLs.
for directory in ("arb", "lib/l10n", "android", "lib"):
    for path in root.joinpath(directory).rglob("*"):
        if path.suffix not in (".arb", ".dart", ".kt", ".xml", ".json"):
            continue
        if not path.is_file():
            continue
        old = path.read_text(encoding="utf-8")
        new = re.sub(r"(?<![A-Za-z0-9_/])FlClash(?![A-Za-z0-9_/])", "ClashF1", old)
        if old != new:
            path.write_text(new, encoding="utf-8")

# Removed desktop dependencies must not retain submodule/plugin projects.
subprocess.run(["git", "rm", "-rf", "--ignore-unmatch", "plugins/tray_manager", "plugins/window_ext"], check=True)
modules = root / ".gitmodules"
if modules.exists():
    data = modules.read_text(encoding="utf-8")
    data = re.sub(r'\[submodule "plugins/tray_manager"\]\n[^\[]*', "", data)
    modules.write_text(data, encoding="utf-8")
