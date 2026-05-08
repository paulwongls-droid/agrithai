# Category icons (optional SVG overrides)

The app uses **Phosphor Icons (Regular, MIT)** as the default glyph font and can load matching **SVG** files from this folder for a sharper, consistent look on high-DPI screens.

## Bundled files (expected names)

| File            | Main category (Thai key)     |
|-----------------|------------------------------|
| `livestock.svg` | สัตว์เลี้ยงและปศุสัตว์         |
| `fish.svg`      | ปลาและสัตว์น้ำ                 |
| `crops.svg`     | พืชผักและผลไม้                 |
| `machinery.svg` | เครื่องจักรกลการเกษตร         |
| `inputs.svg`    | ปุ๋ย อาหารสัตว์ และเมล็ดพันธุ์ |
| `land.svg`      | ที่ดินและบริการ                |

Paths are configured in [`lib/constants/category_visuals.dart`](../../lib/constants/category_visuals.dart).

## Replacing or updating icons

Use **commercially safe** sets, for example:

- [Phosphor Icons](https://phosphoricons.com) (MIT) — same family as the font fallback; export **Regular** weight SVGs from [phosphor-icons/core](https://github.com/phosphor-icons/core) `assets/regular/`.
- [Iconoir](https://iconoir.com) (MIT)
- [Solar Icons](https://solaricons.com) (Apache 2.0)

Prefer SVGs with **`fill="currentColor"`** (or easy to recolour) so the app’s `ColorFilter` tints them to match each category accent.

## Build note

`pubspec.yaml` must list this directory under `flutter: assets:`. If you remove an SVG, either restore the file or set `svgAsset` to `null` for that category in code to avoid a missing-asset error at runtime.
