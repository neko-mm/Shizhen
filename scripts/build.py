"""Build an isolated Apple Silicon preview. Run from the project root."""

import hashlib
import json
import os
import shutil
import sys
import zipfile
from pathlib import Path
from subprocess import run

os.chdir(Path(__file__).resolve().parents[1])


def cmd(*args):
    run(args, check=True)


if sys.platform != "darwin" or os.uname().machine != "arm64":
    raise SystemExit("Requires Apple Silicon macOS")
work = Path("work")
work.mkdir(exist_ok=True)
lock = json.loads(Path("dependencies.json").read_text())
for name, (url, digest) in lock.items():
    f = work / name
    f.parent.mkdir(parents=True, exist_ok=True)
    if not f.exists():
        cmd(
            "curl",
            "--proto",
            "=https",
            "-fsSL",
            "--retry",
            "2",
            "--max-time",
            "300",
            url,
            "-o",
            str(f) + ".download",
        )
        Path(str(f) + ".download").replace(f)
    if hashlib.sha256(f.read_bytes()).hexdigest() != digest:
        raise SystemExit("Checksum mismatch: " + name)
ff = work / "ffmpeg-9.1"
if not (ff / "ffprobe").exists() or not (ff / "ffmpeg").exists():
    cmd("tar", "xf", work / "ffmpeg-9.1.tar.xz", "-C", work)
    cmd("bash", "scripts/media.sh")
app = work / "拾帧.app"
if app.exists():
    shutil.rmtree(app)
c = app / "Contents"
r = c / "Resources"
exe = c / "MacOS/Frame"
exe.parent.mkdir(parents=True)
r.mkdir()
shutil.copyfile("Resources/Info.plist", c / "Info.plist")
for name in ["Frame.icns", "guest.py", "session.py"]:
    shutil.copyfile("Resources/" + name, r / name)
lproj = Path("Resources/zh-Hans.lproj")
if lproj.exists():
    shutil.copytree(lproj, r / "zh-Hans.lproj")
notice = r / "Notices"
notice.mkdir()
shutil.copyfile("LICENSE", notice / "LICENSE.txt")
sources = notice / "Sources"
sources.mkdir()
for name in lock:
    if name.startswith("sources/") or name.endswith(".tar.xz"):
        shutil.copyfile(work / name, sources / Path(name).name)
for script in ["media.sh", "build.py"]:
    shutil.copyfile("scripts/" + script, sources / script)
shutil.copyfile("docs/BUILD.md", sources / "BUILD.md")
shutil.copyfile("THIRD_PARTY.md", notice / "Credits.txt")
cmd("tar", "xf", work / "full.tar.zst", "-C", notice, "python/licenses")
cmd(
    "tar",
    "xf",
    work / "runtime.tgz",
    "-C",
    r,
    "python/bin/python3.13",
    "python/lib/libpython3.13.dylib",
    "python/lib/python3.13",
)
py = r / "python/bin/python3.13"
lib = r / "python/lib/python3.13"
site = lib / "site-packages"
shutil.rmtree(site)
for path in list(lib.rglob("__pycache__")):
    shutil.rmtree(path, ignore_errors=True)
for path in (lib / "lib-dynload").glob("_tkinter*"):
    path.unlink()
for name in lock:
    if not name.endswith(".whl"):
        continue
    with zipfile.ZipFile(work / name) as wh:
        if any(n.startswith("/") or ".." in Path(n).parts for n in wh.namelist()):
            raise ValueError(name)
        wh.extractall(site)
for d in site.glob("*.dist-info"):
    for f in d.rglob("*"):
        if f.is_file() and (
            "licen" in str(f.relative_to(d)).lower()
            or "copying" in f.name.lower()
            or "notice" in f.name.lower()
        ):
            target = notice / d.name / f.relative_to(d)
            target.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(f, target)
for f in ["COPYING.LGPLv2.1", "LICENSE.md"]:
    shutil.copyfile(ff / f, notice / ("FFmpeg-" + f))
for f in ["dependencies.json", "THIRD_PARTY.md"]:
    shutil.copyfile(f, notice / f)
tools = r / "tools"
for dest, files in [
    ("bin", [ff / "ffprobe", ff / "ffmpeg"]),
    ("lib", list(ff.glob("lib*/lib*.[0-9]*.dylib"))),
]:
    (tools / dest).mkdir(parents=True)
    for f in files:
        shutil.copy(f, tools / dest / f.name)
for f in [py, *r.rglob("*.dylib"), *r.rglob("*.so"), *list((tools / "bin").iterdir())]:
    cmd("codesign", "--force", "-s", "-", f)
cmd(
    "swiftc",
    "-target",
    "arm64-apple-macosx15.0",
    "-O",
    "-file-prefix-map",
    str(Path.cwd()) + "=.",
    "-module-name",
    "Shizhen",
    *sorted(Path("Sources").glob("*.swift")),
    "-o",
    exe,
)
cmd("codesign", "--force", "-s", "-", app)
cmd("codesign", "--verify", "--strict", "--deep", app)
cmd(
    py,
    "-I",
    "-B",
    "-c",
    'import gallery_dl,yt_dlp,requests,ssl,sqlite3; print("Python OK")',
)
for name in ["ffprobe", "ffmpeg"]:
    cmd(tools / "bin" / name, "-version")
cmd(sys.executable, "tests/notices.py", app)
print("Built", app)
