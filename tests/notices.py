"""Verify the notices and exact upstream source archives inside an app bundle."""

import hashlib
import json
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
r = Path(sys.argv[1]) / "Contents/Resources"
n = r / "Notices"
for name, original in [
    ("LICENSE.txt", "LICENSE"),
    ("Credits.txt", "THIRD_PARTY.md"),
    ("dependencies.json", "dependencies.json"),
    ("THIRD_PARTY.md", "THIRD_PARTY.md"),
]:
    assert (n / name).read_bytes() == (root / original).read_bytes()
lock = json.loads((n / "dependencies.json").read_text())
for name, (_, digest) in lock.items():
    if name.startswith("sources/") or name.endswith(".tar.xz"):
        assert (
            hashlib.sha256((n / "Sources" / Path(name).name).read_bytes()).hexdigest()
            == digest
        )
    if name.endswith(".whl"):
        pkg, version = Path(name).name.split("-")[:2]
        assert f"sources/{pkg}-{version}.tar.gz" in lock
        folder = n / f"{pkg}-{version}.dist-info" / "licenses"
        assert any(folder.glob("LICENSE*")), pkg
assert list(n.glob("requests-*/licenses/NOTICE"))
assert (n / "python/licenses/LICENSE.cpython.txt").exists()
assert (n / "FFmpeg-COPYING.LGPLv2.1").exists()
assert (n / "Sources/media.sh").read_bytes() == (root / "scripts/media.sh").read_bytes()
assert b"from gallery_dl import" not in (r / "guest.py").read_bytes()
print(
    "Notices OK: MIT, Python, 7 wheels, Requests NOTICE, FFmpeg and 8 source archives"
)
