#!/usr/bin/env python3
"""Generate Englobed tvOS brand-asset placeholders (monogram E on solid field).

Sizes per Apple Brand Assets / HIG:
  App Icon Large (App Store): 1280×768 @1x only (layered imagestack)
  App Icon Small (Home):      400×240 @1x, 800×480 @2x
  Top Shelf Image:            1920×720 @1x, 3840×1440 @2x
  Top Shelf Image Wide:       2320×720 @1x, 4640×1440 @2x

Does not copy Plozz artwork. Requires Pillow.
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
BRAND = ROOT / "App/Resources/Assets.xcassets/App Icon & Top Shelf Image.brandassets"

# Deep teal — Englobed accent; contrast-checked against white monogram.
BG = (12, 48, 56, 255)
FG = (245, 248, 250, 255)
ACCENT = (56, 189, 168, 255)


def solid(size: tuple[int, int], color=BG) -> Image.Image:
    return Image.new("RGBA", size, color)


def monogram(size: tuple[int, int], letter: str = "E") -> Image.Image:
    img = solid(size)
    draw = ImageDraw.Draw(img)
    # Soft accent band behind the letter for parallax depth on back/middle layers.
    band_h = max(8, size[1] // 12)
    draw.rectangle((0, size[1] // 2 - band_h, size[0], size[1] // 2 + band_h), fill=ACCENT)
    font_size = max(48, int(min(size) * 0.55))
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", font_size)
    except OSError:
        font = ImageFont.load_default()
    bbox = draw.textbbox((0, 0), letter, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    xy = ((size[0] - tw) / 2 - bbox[0], (size[1] - th) / 2 - bbox[1])
    draw.text(xy, letter, fill=FG, font=font)
    return img


def write_png(path: Path, image: Image.Image) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, format="PNG")
    print(f"wrote {path.relative_to(ROOT)} ({image.size[0]}×{image.size[1]})")


def layer_imageset(stack: Path, layer: str, variants: list[tuple[str, Image.Image]]) -> None:
    imageset = stack / f"{layer}.imagestacklayer" / "Content.imageset"
    imageset.mkdir(parents=True, exist_ok=True)
    images = []
    for scale, img in variants:
        name = f"{layer.lower()}@{scale}.png" if scale != "1x" else f"{layer.lower()}@1x.png"
        # Keep historical filenames used by the catalog when present.
        preferred = {
            ("Back", "1x"): "back@1x.png",
            ("Back", "2x"): "back@2x.png",
            ("Middle", "1x"): "middle@1x.png",
            ("Middle", "2x"): "middle@2x.png",
            ("Front", "1x"): "front@1x.png",
            ("Front", "2x"): "front@2x.png",
        }.get((layer, scale), name)
        write_png(imageset / preferred, img)
        entry = {"idiom": "tv", "filename": preferred, "scale": scale}
        images.append(entry)
    (imageset / "Contents.json").write_text(
        json.dumps({"images": images, "info": {"author": "englobed", "version": 1}}, indent=2)
        + "\n"
    )


def write_imagestack(name: str, size_1x: tuple[int, int], with_2x: bool) -> None:
    stack = BRAND / name
    layers = ["Front", "Middle", "Back"]
    # Parallax: letter on Front, accent band on Middle, solid on Back.
    back = solid(size_1x)
    middle = solid(size_1x)
    draw = ImageDraw.Draw(middle)
    band_h = max(8, size_1x[1] // 10)
    draw.rectangle((0, size_1x[1] // 2 - band_h, size_1x[0], size_1x[1] // 2 + band_h), fill=ACCENT)
    front = monogram(size_1x)
    # Clear back of letter so Front carries the glyph; Middle keeps band only.
    front_clear = solid(size_1x, (0, 0, 0, 0))
    draw_f = ImageDraw.Draw(front_clear)
    font_size = max(48, int(min(size_1x) * 0.55))
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", font_size)
    except OSError:
        font = ImageFont.load_default()
    bbox = draw_f.textbbox((0, 0), "E", font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    xy = ((size_1x[0] - tw) / 2 - bbox[0], (size_1x[1] - th) / 2 - bbox[1])
    draw_f.text(xy, "E", fill=FG, font=font)

    def variants(img_1x: Image.Image) -> list[tuple[str, Image.Image]]:
        out = [("1x", img_1x)]
        if with_2x:
            out.append(("2x", img_1x.resize((size_1x[0] * 2, size_1x[1] * 2), Image.Resampling.LANCZOS)))
        return out

    layer_imageset(stack, "Back", variants(back))
    layer_imageset(stack, "Middle", variants(middle))
    layer_imageset(stack, "Front", variants(front_clear))
    (stack / "Contents.json").write_text(
        json.dumps(
            {
                "info": {"author": "englobed", "version": 1},
                "layers": [{"filename": f"{n}.imagestacklayer"} for n in layers],
            },
            indent=2,
        )
        + "\n"
    )


def write_topshelf(name: str, size_1x: tuple[int, int]) -> None:
    imageset = BRAND / name
    imageset.mkdir(parents=True, exist_ok=True)
    img1 = monogram(size_1x)
    img2 = monogram((size_1x[0] * 2, size_1x[1] * 2))
    write_png(imageset / "topshelf@1x.png", img1)
    write_png(imageset / "topshelf@2x.png", img2)
    (imageset / "Contents.json").write_text(
        json.dumps(
            {
                "images": [
                    {"idiom": "tv", "filename": "topshelf@1x.png", "scale": "1x"},
                    {"idiom": "tv", "filename": "topshelf@2x.png", "scale": "2x"},
                ],
                "info": {"author": "englobed", "version": 1},
            },
            indent=2,
        )
        + "\n"
    )


def main() -> None:
    BRAND.mkdir(parents=True, exist_ok=True)
    write_imagestack("App Icon - App Store.imagestack", (1280, 768), with_2x=False)
    write_imagestack("App Icon.imagestack", (400, 240), with_2x=True)
    write_topshelf("Top Shelf Image.imageset", (1920, 720))
    write_topshelf("Top Shelf Image Wide.imageset", (2320, 720))
    # Remove Plozz wordmark / brand previews that must not ship as Englobed chrome.
    for obsolete in [
        ROOT / "App/Resources/Assets.xcassets/PlozzWordmark.imageset",
        ROOT / "App/Resources/Assets.xcassets/BrandPreviewDefault.imageset",
        ROOT / "App/Resources/Assets.xcassets/BrandPreviewClassic.imageset",
        ROOT / "App/Resources/Assets.xcassets/BrandPreviewMascot.imageset",
    ]:
        if obsolete.exists():
            import shutil

            shutil.rmtree(obsolete)
            print(f"removed {obsolete.relative_to(ROOT)}")
    print("done")


if __name__ == "__main__":
    main()
