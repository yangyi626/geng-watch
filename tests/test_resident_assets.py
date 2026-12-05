"""Verify assets against real runtime references and shipping audio metadata."""

from pathlib import Path
import hashlib, json, subprocess, unittest
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


class ResidentAssetTests(unittest.TestCase):
    def test_twenty_independent_rgba_motion_atlases_and_diaries(self):
        profiles = json.loads((ROOT / "data/residents/profiles.json").read_text())
        for p in profiles["people"]:
            for name, size in [
                ("people/" + p["id"] + "_sheet.png", (1024, 1024)),
                ("diary/diary_" + p["id"] + ".png", (512, 512)),
            ]:
                with self.subTest(name=name):
                    image = Image.open(ROOT / "assets/art/streets" / name)
                    self.assertEqual(image.mode, "RGBA")
                    self.assertEqual(image.size, size)
                    low, high = image.getchannel("A").getextrema()
                    self.assertEqual(low, 0)
                    self.assertEqual(high, 255)
            self.assertTrue(0 < p["position"][0] < 1 and 0 < p["position"][1] < 1)

    def test_region_edits_remain_transparent_outside_their_original_frame(self):
        layers = json.loads((ROOT / "data/residents/scene_layers.json").read_text())
        for p in layers["patches"]:
            image = Image.open(
                ROOT / "assets/art/streets/layers" / (p["name"] + ".png")
            )
            self.assertEqual(image.size, (1376, 768))
            self.assertEqual(image.mode, "RGBA")
            box = image.getchannel("A").getbbox()
            self.assertIsNotNone(box)
            self.assertLess((box[2] - box[0]) * (box[3] - box[1]), 1376 * 768 * 0.3)

    def test_every_labor_and_new_cue_is_a_registered_real_audio_file(self):
        media = json.loads((ROOT / "data/director_v7_media.json").read_text())
        index = {a["name"]: a for a in media["assets"]}
        profiles = json.loads((ROOT / "data/residents/profiles.json").read_text())
        names = {p["sound"] for p in profiles["people"] if p["sound"]} | {
            "hull_scrape_wood",
            "cough_stifled",
            "pebble_slip",
            "shutter_latch",
            "granny_water",
            "granny_net",
            "lin_lin_cheng",
            "lin_soy",
            "stone_q1",
            "stone_q3",
            "bridge_sorrow",
        }
        for name in names:
            with self.subTest(name=name):
                entry = index[name]
                file = ROOT / entry["file"]
                self.assertTrue(file.is_file())
                self.assertEqual(
                    hashlib.sha256(file.read_bytes()).hexdigest(),
                    entry["sha256"],
                )

    def test_new_foley_and_voice_use_their_shipping_sample_rates(self):
        media = json.loads((ROOT / "data/director_v7_media.json").read_text())
        index = {a["name"]: a for a in media["assets"]}
        for name in [
            "hull_scrape_wood",
            "cough_stifled",
            "pebble_slip",
            "shutter_latch",
            "granny_water",
            "granny_net",
            "lin_lin_cheng",
            "lin_soy",
            "stone_q1",
            "stone_q3",
        ]:
            data = json.loads(
                subprocess.check_output(
                    [
                        "ffprobe",
                        "-v",
                        "error",
                        "-show_streams",
                        "-of",
                        "json",
                        str(ROOT / index[name]["file"]),
                    ]
                )
            )["streams"][0]
            self.assertEqual(
                int(data["sample_rate"]),
                (
                    44100
                    if name
                    in [
                        "hull_scrape_wood",
                        "cough_stifled",
                        "pebble_slip",
                        "shutter_latch",
                    ]
                    else 32000
                ),
            )
            self.assertEqual(data["channels"], 1)

    def test_schema_normalizes_all_character_enums(self):
        profiles = json.loads((ROOT / "data/residents/profiles.json").read_text())
        schema = json.loads(
            (ROOT / "data/residents/agent-response.schema.json").read_text()
        )
        self.assertEqual(
            set(schema["properties"]["resident_id"]["enum"]),
            {p["id"] for p in profiles["people"]},
        )
        self.assertEqual(len(schema["properties"]["demeanor"]["enum"]), 5)

    def test_cue_times_match_the_corrected_task(self):
        data = json.loads((ROOT / "data/director_nights.json").read_text())
        self.assertTrue(
            any(
                x["sound"] == "hull_scrape_wood"
                and x["at"] == 18
                and x["direction"] == "west"
                for x in data["4"]["cues"]
            )
        )
        self.assertTrue(
            any(
                x["sound"] == "cough_stifled"
                and x["at"] == 30
                and x["direction"] == "east"
                for x in data["4"]["cues"]
            )
        )
        self.assertTrue(
            any(
                x["sound"] == "pebble_slip"
                and x["at"] == 20
                and x.get("variant") == "B"
                for x in data["6"]["cues"]
            )
        )
        self.assertTrue(
            any(
                x["sound"] == "shutter_latch" and x["direction"] == "town"
                for x in data["7"]["cues"]
            )
        )


if __name__ == "__main__":
    unittest.main()
