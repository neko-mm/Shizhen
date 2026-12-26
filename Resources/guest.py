import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


import concurrent.futures
import fcntl
import hashlib
import shutil
import threading
import time
from urllib.error import HTTPError


def fetch(url, extra=None):
    return build_opener(NoRedirect).open(
        Request(
            url,
            headers={
                "User-Agent": "ShizhenPreview/0.1",
                "Accept-Encoding": "identity",
                **(extra or {}),
            },
        ),
        timeout=18,
    )


class NoRange(Exception):
    pass


def transfer(url, target, staging):
    with fetch(url, {"Range": "bytes=0-0"}) as probe:
        m = re.fullmatch(r"bytes 0-0/(\d+)", probe.headers.get("Content-Range", ""))
        ranged = probe.status == 206 and bool(m)
        size = int(m[1]) if ranged else int(probe.headers.get("Content-Length", 0))
        tag = probe.headers.get("ETag") or probe.headers.get("Last-Modified", "")
    key = hashlib.sha256((urlsplit(url).path + str(size) + tag).encode()).hexdigest()[
        :32
    ]
    root = Path(staging) / (".frame-v2-" + key)
    root.mkdir(mode=0o700, exist_ok=True)
    if root.is_symlink():
        raise PermissionError()
    with (root / "lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        count = 4 if ranged and size >= 1024 * 1024 else 1
        halt = threading.Event()
        paths = [root / f"{i}.part" for i in range(count)]
        bounds = [(size * i // count, size * (i + 1) // count) for i in range(count)]

        def length(p):
            return p.stat().st_size if p.exists() else 0

        def worker(i):
            path = paths[i]
            start, end = bounds[i]
            for attempt in range(4):
                if halt.is_set():
                    return
                offset = length(path)
                if size and offset == end - start:
                    return
                if offset > end - start or not ranged:
                    path.unlink(missing_ok=True)
                    offset = 0
                headers = (
                    {"Range": f"bytes={start + offset}-{end - 1}"} if ranged else {}
                )
                try:
                    with fetch(url, headers) as res:
                        if ranged and (
                            res.status != 206
                            or res.headers.get("Content-Range")
                            != f"bytes {start + offset}-{end - 1}/{size}"
                        ):
                            raise NoRange()
                        if (
                            tag
                            and (
                                res.headers.get("ETag")
                                or res.headers.get("Last-Modified", "")
                            )
                            != tag
                        ):
                            raise ValueError()
                        with path.open("ab", buffering=0) as out:
                            while not halt.is_set():
                                chunk = res.read1(65536)
                                if not chunk:
                                    break
                                if size and out.tell() + len(chunk) > end - start:
                                    raise ValueError()
                                if out.write(chunk) != len(chunk):
                                    raise IOError()
                    if not size or length(path) == end - start:
                        return
                    raise IOError()
                except HTTPError as exc:
                    if exc.code < 500 or attempt == 3:
                        raise
                except OSError as exc:
                    if attempt == 3 or exc.errno in (13, 28):
                        raise
                halt.wait(1 << attempt)

        def total():
            return sum(map(length, paths))

        previous = total()
        last = time.monotonic()

        def report():
            nonlocal previous, last
            now = time.monotonic()
            n = total()
            speed = max(0, n - previous) / max(0.05, now - last)
            print(f"P{100 * n / size if size else 0:.2f}%|{speed:.0f}", flush=True)
            previous, last = n, now

        report()
        with concurrent.futures.ThreadPoolExecutor(max_workers=count) as pool:
            try:
                jobs = [pool.submit(worker, i) for i in range(count)]
                while jobs:
                    done, jobs = concurrent.futures.wait(
                        jobs,
                        timeout=0.65,
                        return_when=concurrent.futures.FIRST_EXCEPTION,
                    )
                    report()
                    for job in done:
                        job.result()
            finally:
                halt.set()
        if size and total() != size:
            raise ValueError()
        with tempfile.NamedTemporaryFile(dir=staging, prefix=".frame-join-") as tmp:
            for part in paths:
                with part.open("rb") as src:
                    shutil.copyfileobj(src, tmp, 1024 * 1024)
            tmp.flush()
            if not valid(tmp.name):
                for part in paths:
                    part.unlink(missing_ok=True)
                raise ValueError()
            os.link(tmp.name, target)
        shutil.rmtree(root)


def video(url):
    u = urlsplit(url)
    return (
        u.scheme == "https"
        and u.netloc == "video.twimg.com"
        and u.path.endswith(".mp4")
    )


def valid(path):
    check = subprocess.run(
        [
            str(Path(__file__).resolve().parent / "tools/bin/ffprobe"),
            "-v",
            "error",
            "-protocol_whitelist",
            "file",
            "-f",
            "mov",
            "-select_streams",
            "v:0",
            "-show_entries",
            "stream=codec_name",
            "-of",
            "csv=p=0",
            str(path),
        ],
        capture_output=True,
        timeout=15,
    )
    return check.returncode == 0 and bool(check.stdout.strip())


def resolve(route, tid):
    if route == "gallery":
        # Use the unmodified gallery-dl CLI and its public JSON output.
        result = subprocess.run(
            [
                sys.executable,
                "-I",
                "-B",
                "-m",
                "gallery_dl",
                "--config-ignore",
                "--no-input",
                "--retries",
                "0",
                "-o",
                "timeout=12",
                "-o",
                "extractor.twitter.ratelimit=abort",
                "-o",
                "extractor.twitter.quoted=false",
                "-j",
                "https://x.com/i/status/" + tid,
            ],
            stdin=subprocess.DEVNULL,
            capture_output=True,
            timeout=45,
            check=True,
        )
        data = {"tweetID": tid, "media_extended": []}
        for row in json.loads(result.stdout):
            if len(row) != 3 or row[0] != 3:
                continue
            kind, url, d = row
            if kind != 3 or str(d.get("tweet_id")) != tid or not video(url):
                continue
            data["text"] = d.get("content") or ""
            data["user_screen_name"] = d["author"]["name"]
            n = int(d["num"])
            if not 1 <= n <= 4:
                continue
            items = data["media_extended"]
            while len(items) < max(n, min(4, int(d.get("count") or n))):
                items.append({})
            items[n - 1] = {"type": "video", "url": url}
        return data
    host = {"vx": "api.vxtwitter.com", "fx": "api.fxtwitter.com"}[route]
    with fetch("https://" + host + "/i/status/" + tid) as response:
        data = json.loads(response.read(2000000))
    if route == "vx":
        return data
    tweet = data.get("tweet") or {}
    items = []
    for item in (tweet.get("media") or {}).get("all", []):
        choices = [v for v in item.get("variants") or [] if video(v.get("url", ""))]
        url = (
            max(choices, key=lambda v: int(v.get("bitrate") or 0))["url"]
            if choices
            else item.get("url", "")
        )
        items.append({"type": item.get("type"), "url": url})
    return dict(
        tweetID=tweet.get("id"),
        user_screen_name=(tweet.get("author") or {}).get("screen_name", "post"),
        text=tweet.get("text"),
        media_extended=items,
    )


def run(link, folder, staging, route):
    match = re.search(r"/status(?:es)?/(\d+)(?:/video/(\d+))?$", link, re.I)
    tid, num = match.groups()
    data = resolve(route, tid)
    if str(data.get("tweetID")) != tid:
        raise ValueError()
    user = data.get("user_screen_name", "")
    if not re.fullmatch("[a-zA-Z0-9_]{1,30}", user):
        user = "post"
    items = data["media_extended"]
    chosen = [
        (i, item)
        for i, item in enumerate(items, 1)
        if item.get("type") in ("video", "gif") and (not num or int(num) == i)
    ]
    if not chosen:
        sys.exit("ERROR: guest notfound")
    for i, item in chosen:
        url = item["url"]
        if not video(url):
            raise ValueError()
        suffix = f"_{i}" if len(items) > 1 else ""
        target = Path(folder) / f"X_{user}_{tid}{suffix}.mp4"
        if not target.exists():
            transfer(url, target, staging)
        elif target.is_symlink() or not valid(target):
            raise ValueError()
        print("TITLE" + json.dumps(data.get("text") or ""), flush=True)
        print("FILE" + str(target), flush=True)


if __name__ == "__main__":
    try:
        run(*sys.argv[1:])
    except HTTPError as exc:
        if exc.code == 429 and urlsplit(exc.url).hostname in (
            "api.vxtwitter.com",
            "api.fxtwitter.com",
        ):
            delay = exc.headers.get("Retry-After", "")
            if not delay.isdigit():
                import math
                from email.utils import parsedate_to_datetime

                try:
                    delay = str(
                        max(
                            5,
                            math.ceil(
                                parsedate_to_datetime(delay).timestamp() - time.time()
                            ),
                        )
                    )
                except (TypeError, ValueError, OverflowError):
                    delay = "300"
            sys.exit("ERROR: sourcelimit " + delay)
        sys.exit("ERROR: guest http " + str(exc.code))
    except OSError as exc:
        if exc.errno == 28:
            sys.exit("ERROR: no space left")
        if exc.errno in (1, 13, 30):
            sys.exit("ERROR: Permission denied")
        sys.exit("ERROR: guest unavailable")
    except Exception:
        sys.exit("ERROR: guest unavailable")
