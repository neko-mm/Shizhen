"""Create a local review archive from an explicit file allowlist."""
import hashlib
import zipfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
paths = [
    "docs/about.png", "LICENSE", "Sources/About.swift", "tests/notices.py",
    ".gitignore", "README.md", "README.en.md", "CHANGELOG.md", "THIRD_PARTY.md",
    "SECURITY.md", "dependencies.json", "Resources/Frame.icns", "Resources/Info.plist",
    "Resources/zh-Hans.lproj/InfoPlist.strings",
    "Resources/guest.py", "Resources/session.py", "Sources/App.swift", "Sources/FrameApp.swift",
    "Sources/Login.swift", "Sources/Panel.swift", "Sources/Parts.swift", "Sources/Queue.swift",
    "Sources/Titles.swift", "docs/BUILD.md", "docs/RELEASE.md", "docs/Install.txt",
    "docs/dark.png", "docs/light.png", "docs/icon.png", "scripts/build.py", "scripts/icon.swift",
    "scripts/media.sh", "scripts/package.sh", "scripts/source.py", "scripts/test.sh",
    "tests/helpers.py", "tests/Smoke.swift"
]
dist = root / "dist"
dist.mkdir(exist_ok=True)
dest = dist / "Shizhen-0.1.1-source.zip"
with zipfile.ZipFile(dest, "w", compression=zipfile.ZIP_DEFLATED) as archive:
    for name in sorted(paths):
        src = root / name
        assert not src.is_symlink() and src.resolve().is_relative_to(root)
        data = src.read_bytes()
        if str(Path.home()).encode() in data or b"-----BEGIN " + b"PRIVATE KEY-----" in data:
            raise ValueError(name)
        archive.writestr("Shizhen/"+name,data)
with zipfile.ZipFile(dest) as archive:
    assert archive.testzip() is None
for file in (dest, dist / "Shizhen-0.1.1-preview-arm64.dmg"):
    if file.exists():
        print(hashlib.sha256(file.read_bytes()).hexdigest(),file.name,sep="  ")
