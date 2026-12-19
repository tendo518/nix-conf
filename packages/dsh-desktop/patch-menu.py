#!/usr/bin/env python3
"""Hide DSH Desktop's Electron menu bar on Linux.

`createWindow()` builds the main `BrowserWindow` without `autoHideMenuBar`, so
Electron draws the native menu bar and keeps it visible even though the tray's
`refresh()` replaces the application menu later. Setting `autoHideMenuBar`
hides the bar while leaving the menu installed, so the menu's accelerators
(Ctrl+R, Ctrl+Shift+I, zoom, F11, ...) keep working and Alt still reveals it --
the same mechanism VS Code and other Electron apps use.

The edit keeps the archive length identical: the asar header stores absolute
offsets plus 1877 `unpacked` entries that `asar pack` cannot reproduce, so
repacking is not an option. The matched options block is minified and padded
with spaces instead, which also makes the patch independent of upstream's
formatting (it only relies on the `MAIN_WINDOW_WIDTH` ... `show: false` shape).

Every unexpected shape (no match, several matches, comments in the block, an
upstream `autoHideMenuBar: false`, no room to pad) aborts the build with a
message instead of shipping a bundle with the wrong window chrome.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

# Main window options: from the first sizing option up to `show: false,`, i.e.
# everything before the window is shown.
WINDOW_OPTIONS = re.compile(rb"width:\s*MAIN_WINDOW_WIDTH,.*?show\s*:\s*false,", re.DOTALL)

# How far past the options block an existing flag may sit (upstream placing it
# after `title:` still counts as present).
LOOKAHEAD = 256

MAX_SPAN = 4096  # refuse to chew through half the file if the pattern runs away

HIDE = b"autoHideMenuBar: true,"
EXISTING = re.compile(rb"autoHideMenuBar\s*:\s*(true|false),")
COMMENT = re.compile(rb"//|/\*")
STRING = re.compile(rb'"(?:[^"\\]|\\.)*"|\'(?:[^\'\\]|\\.)*\'|`(?:[^`\\]|\\.)*`', re.DOTALL)
# Whitespace around punctuation is insignificant in an object literal.
MINIFY = re.compile(rb"[ \t\r\n]*([,:;={}()\[\]?.!<>])[ \t\r\n]*")


def minify(code: bytes) -> bytes:
    """Drop whitespace around punctuation, leaving string literals untouched."""
    out = []
    chunks = STRING.split(code)
    literals = STRING.findall(code)
    for index, chunk in enumerate(chunks):
        out.append(MINIFY.sub(rb"\1", chunk))
        if index < len(literals):
            out.append(literals[index])
    return b"".join(out)


def main() -> int:
    archive = Path(sys.argv[1])
    data = archive.read_bytes()

    matches = list(WINDOW_OPTIONS.finditer(data))
    if len(matches) != 1:
        print(
            f"{archive}: expected one main-window options block "
            f"(MAIN_WINDOW_WIDTH ... show: false), found {len(matches)}. "
            "Upstream changed createWindow(); revisit this patch.",
            file=sys.stderr,
        )
        return 1

    match = matches[0]
    span = match.group(0)
    if len(span) > MAX_SPAN:
        print(f"{archive}: main-window options block is suspiciously large ({len(span)} bytes)", file=sys.stderr)
        return 1
    if COMMENT.search(span):
        print(
            f"{archive}: main-window options block now contains a comment, which cannot be "
            "minified safely; revisit this patch.",
            file=sys.stderr,
        )
        return 1

    existing = EXISTING.search(data, match.end(), match.end() + LOOKAHEAD)
    if existing is not None:
        if existing.group(1) == b"true":
            print(f"{archive}: menu bar already auto-hides (upstream or an earlier run); nothing to do")
            return 0
        print(
            f"{archive}: upstream now sets autoHideMenuBar: false explicitly; revisit this patch.",
            file=sys.stderr,
        )
        return 1

    body = minify(span)
    room = len(span) - len(body) - len(HIDE)
    if room < 0:
        print(
            f"{archive}: no room left in the main-window options block for {HIDE!r} "
            f"({-room} bytes short); revisit this patch.",
            file=sys.stderr,
        )
        return 1

    replacement = body + HIDE + b" " * room
    assert len(replacement) == len(span)
    archive.write_bytes(data[: match.start()] + replacement + data[match.end() :])
    print(
        f"{archive}: main-window menu bar set to auto-hide "
        f"({len(body)} of {len(span)} option bytes used, {room} padded)"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())