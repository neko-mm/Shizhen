import json
import sys
from http.cookiejar import Cookie

import yt_dlp


def download():
    opts = yt_dlp.parse_options(sys.argv[1:])
    session = json.load(sys.stdin)
    with yt_dlp.YoutubeDL(opts.ydl_opts) as ydl:
        for name in ("auth_token", "ct0"):
            ydl.cookiejar.set_cookie(
                Cookie(
                    0,
                    name,
                    session[name],
                    None,
                    False,
                    ".x.com",
                    True,
                    True,
                    "/",
                    True,
                    True,
                    None,
                    True,
                    None,
                    None,
                    {"HttpOnly": None},
                )
            )
        return ydl.download(opts.urls)


if __name__ == "__main__":
    sys.exit(download())
