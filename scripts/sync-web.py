#!/usr/bin/env python3
"""把三端共用的网页资源同步成同一份。

权威源：android/app/src/main/assets/web.css、web.js
分发到：
  - windows/EZShare/Assets/（作为嵌入资源与输出文件）
  - Sources/EZShare/Net/WebAssets.swift（Swift 内嵌 raw string）

改网页样式或脚本时只改 assets 里的那份，然后运行本脚本。
"""
import os
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "android/app/src/main/assets")
WIN_ASSETS = os.path.join(ROOT, "windows/EZShare/Assets")
SWIFT = os.path.join(ROOT, "Sources/EZShare/Net/WebAssets.swift")


def read(path):
    with open(path, "r", encoding="utf-8") as f:
        return f.read()


def write(path, text):
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def sync_windows(name):
    src = os.path.join(ASSETS, name)
    dst = os.path.join(WIN_ASSETS, name)
    shutil.copyfile(src, dst)


def sync_swift():
    swift = read(SWIFT)
    for var, name in (("css", "web.css"), ("js", "web.js")):
        body = read(os.path.join(ASSETS, name)).rstrip("\n")
        start_marker = '    static let %s = #"""\n' % var
        start = swift.index(start_marker)
        body_start = start + len(start_marker)
        end = swift.index('\n"""#', body_start)
        swift = swift[:body_start] + body + swift[end:]
    write(SWIFT, swift)


def main():
    for name in ("web.css", "web.js"):
        sync_windows(name)
    sync_swift()
    print("[web] 已同步 windows Assets 与 WebAssets.swift")


if __name__ == "__main__":
    sys.exit(main())
