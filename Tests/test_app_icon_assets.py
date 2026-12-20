"""Validate the iPhone app icon asset catalog and Xcode target wiring."""

import json
import pathlib
import struct
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
ASSET_DIR = ROOT / "Assets.xcassets" / "AppIcon.appiconset"
PROJECT = (ROOT / "TWINBrowser.xcodeproj" / "project.pbxproj").read_text(encoding="utf-8")

EXPECTED = {
    "Icon-20@2x.png": (40, 40),
    "Icon-29@2x.png": (58, 58),
    "Icon-40@2x.png": (80, 80),
    "Icon-60@2x.png": (120, 120),
    "Icon-1024.png": (1024, 1024),
}


def png_dimensions_without_alpha(path):
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        raise AssertionError(f"{path.name} is not a valid PNG")
    width, height = struct.unpack(">II", data[16:24])
    color_type = data[25]
    # PNG color types 0, 2 and 3 have no intrinsic alpha channel.
    if color_type not in (0, 2, 3) or b"tRNS" in data:
        raise AssertionError(f"{path.name} contains transparency")
    return width, height


class AppIconAssetTests(unittest.TestCase):
    def test_asset_catalog_declares_all_required_iphone_and_store_sizes(self):
        manifest = json.loads((ASSET_DIR / "Contents.json").read_text(encoding="utf-8"))
        actual = {item["filename"]: (item["idiom"], item["size"], item["scale"]) for item in manifest["images"]}
        for filename, dimensions in EXPECTED.items():
            self.assertIn(filename, actual)
            self.assertTrue((ASSET_DIR / filename).is_file())
            self.assertEqual(png_dimensions_without_alpha(ASSET_DIR / filename), dimensions, filename)
        self.assertEqual(actual["Icon-60@2x.png"], ("iphone", "60x60", "2x"))
        self.assertEqual(actual["Icon-1024.png"], ("ios-marketing", "1024x1024", "1x"))

    def test_xcode_compiles_appicon_asset_catalog(self):
        self.assertIn("ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;", PROJECT)
        self.assertIn("folder.assetcatalog", PROJECT)
        self.assertIn("Assets.xcassets", PROJECT)
        self.assertIn("A00000000000000401", PROJECT)


if __name__ == "__main__":
    unittest.main()
