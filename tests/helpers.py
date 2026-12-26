"""Offline checks only. Never reads the operator's browser session."""

import importlib.util
import io
import json
import re
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

spec = importlib.util.spec_from_file_location(
    "guest", Path(__file__).resolve().parents[1] / "Resources" / "guest.py"
)
guest = importlib.util.module_from_spec(spec)
spec.loader.exec_module(guest)
URL = "https://video.twimg.com/example.mp4"


class Response(io.BytesIO):
    def __init__(self, data, start, end):
        super().__init__(data[start : end + 1])
        self.status = 206
        self.headers = {
            "Content-Range": f"bytes {start}-{end}/{len(data)}",
            "ETag": "test",
        }


class Helpers(unittest.TestCase):
    def test_hosts(self):
        self.assertTrue(guest.video(URL))
        for u in (
            "https://video.twimg.com.example.org/x.mp4",
            "http://video.twimg.com/x.mp4",
            "file:///x.mp4",
            "https://video.twimg.com@invalid.test/x.mp4",
        ):
            self.assertFalse(guest.video(u))

    def test_select(self):
        data = {
            "tweet": {
                "id": "123",
                "media": {
                    "all": [
                        {
                            "type": "video",
                            "variants": [
                                {"bitrate": 2, "url": URL},
                                {"bitrate": 3, "url": "https://invalid.test/x.mp4"},
                            ],
                        }
                    ]
                },
            }
        }
        with patch.object(
            guest, "fetch", return_value=io.BytesIO(json.dumps(data).encode())
        ):
            self.assertEqual(
                guest.resolve("fx", "123")["media_extended"][0]["url"], URL
            )

    def test_wrong_post(self):
        with patch.object(guest, "resolve", return_value={"tweetID": "987"}):
            with self.assertRaises(ValueError):
                guest.run("https://x.com/example/status/123", ".", ".", "vx")

    def test_join_and_resume(self):
        data = bytes(range(256)) * 5000
        starts = []

        def fetch(url, headers):
            start, end = map(int, re.findall(r"\d+", headers["Range"]))
            if end > 0:
                starts.append(start)
            return Response(data, start, end)

        with (
            tempfile.TemporaryDirectory() as tmp,
            patch.object(guest, "fetch", fetch),
            patch.object(guest, "valid", return_value=True),
        ):
            import hashlib

            root = Path(tmp) / (
                ".frame-v2-"
                + hashlib.sha256(
                    ("/example.mp4" + str(len(data)) + "test").encode()
                ).hexdigest()[:32]
            )
            root.mkdir()
            (root / "0.part").write_bytes(data[:2000])
            target = Path(tmp) / "video.mp4"
            guest.transfer(URL, target, tmp)
            self.assertEqual(target.read_bytes(), data)
            self.assertEqual(sorted(starts), [2000, 320000, 640000, 960000])
            self.assertFalse(root.exists())


if __name__ == "__main__":
    unittest.main()
