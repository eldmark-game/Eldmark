#!/usr/bin/env python3
"""Turns a capture into the two WebP files the devlog uses: the full image and its "_sm" thumbnail.

    python tools/web/blog_images.py SOURCE NAME [--crop X0,Y0,X1,Y1] [--max 1600] [--small 720] [--quality 82]

writes web/assets/blog/NAME.webp (at most --max pixels wide) and web/assets/blog/NAME_sm.webp (at most
--small pixels wide). The front matter of a post then points at "assets/blog/NAME.webp" and the generator
finds the thumbnail by itself.

The captures come from the capture bench (tools/quality/) and usually live outside the repository, in
Eldmark-capturas/<date>_<batch>/. A crop is worth it for windows and HUD pieces: at 1600 px the text of a
window that takes a third of a 1920 x 1080 frame is too small to read.

This is the only tool of the website that needs something outside the standard library (Pillow); the
pages themselves are written by build_blog.py, which uses the standard library only.
"""
from __future__ import annotations

import argparse
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "web", "assets", "blog")


def main() -> int:
	parser = argparse.ArgumentParser(description="Writes web/assets/blog/NAME.webp and NAME_sm.webp from a capture")
	parser.add_argument("source")
	parser.add_argument("name", help="file name without extension")
	parser.add_argument("--crop", help="X0,Y0,X1,Y1 in source pixels")
	parser.add_argument("--max", type=int, default=1600, help="width of the full image (default 1600)")
	parser.add_argument("--small", type=int, default=720, help="width of the thumbnail (default 720)")
	parser.add_argument("--quality", type=int, default=82)
	args = parser.parse_args()

	if not re_is_name(args.name):
		print(f"error: the name {args.name!r} must be lowercase letters, digits, '-' and '_'", file=sys.stderr)
		return 1
	image = Image.open(args.source).convert("RGB")
	if args.crop:
		try:
			box = tuple(int(v) for v in args.crop.split(","))
		except ValueError:
			print("error: --crop takes four integers: X0,Y0,X1,Y1", file=sys.stderr)
			return 1
		if len(box) != 4 or box[0] >= box[2] or box[1] >= box[3]:
			print(f"error: --crop {args.crop!r} is not a box", file=sys.stderr)
			return 1
		image = image.crop(box)

	os.makedirs(OUT, exist_ok=True)
	written = []
	for suffix, width in (("", args.max), ("_sm", args.small)):
		copy = image.copy()
		if copy.width > width:
			copy = copy.resize((width, round(copy.height * width / copy.width)), Image.LANCZOS)
		path = os.path.join(OUT, f"{args.name}{suffix}.webp")
		copy.save(path, "WEBP", quality=args.quality, method=6)
		written.append(f"{os.path.relpath(path, ROOT)} ({copy.width}x{copy.height}, {os.path.getsize(path) // 1024} KB)")
	print("\n".join(written))
	return 0


def re_is_name(name: str) -> bool:
	return bool(name) and all(c.islower() or c.isdigit() or c in "-_" for c in name)


if __name__ == "__main__":
	sys.exit(main())
