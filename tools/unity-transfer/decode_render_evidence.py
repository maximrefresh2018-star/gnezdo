"""Reassemble original JPEG bytes from a private Unity visual QA build log."""
from __future__ import annotations
import argparse
import base64
import hashlib
from pathlib import Path
import re

BEGIN = re.compile(r"UNITY_QA_FRAME_BEGIN (\w+) (\d+) (\d+) (\d+) ([0-9a-f]{64}) (\d+)")
CHUNK = re.compile(r"UNITY_QA_FRAME_CHUNK (\w+) (\d+) ([A-Za-z0-9+/=]+)")
END = re.compile(r"UNITY_QA_FRAME_END (\w+) (\d+)")

def decode(log: str, output: Path) -> list[Path]:
    frames = {}
    chunks = {}
    finishes = {}
    for line in log.splitlines():
        if match := BEGIN.search(line):
            name, width, height, size, sha, count = match.groups()
            frames[name] = (int(width), int(height), int(size), sha, int(count))
            chunks[name] = {}
            finishes.pop(name, None)
        elif match := CHUNK.search(line):
            name, index, encoded = match.groups()
            if name in chunks:
                index = int(index)
                if index in chunks[name] and chunks[name][index] != encoded:
                    raise ValueError(f"{name}: conflicting duplicate chunk {index}")
                chunks[name][index] = encoded
        elif match := END.search(line):
            finishes[match[1]] = int(match[2])
    if set(frames) != {"plaza", "plaza_alt"}:
        raise ValueError(f"Expected two distinct QA views, got {list(frames)}")
    output.mkdir(parents=True, exist_ok=True)
    paths = []
    for name, (width, height, size, sha, count) in frames.items():
        if (width, height) != (1280,720) or finishes.get(name) != count:
            raise ValueError(f"{name}: missing end record or unexpected dimensions")
        if sorted(chunks[name]) != list(range(count)):
            raise ValueError(f"{name}: missing or extra chunks")
        data = base64.b64decode("".join(chunks[name][i] for i in range(count)),validate=True)
        if size != len(data) or sha != hashlib.sha256(data).hexdigest():
            raise ValueError(f"{name}: length or SHA256 mismatch")
        if not (data.startswith(b"\xff\xd8") and data.endswith(b"\xff\xd9")):
            raise ValueError(f"{name}: not a complete JPEG")
        path = output / (name + ".jpg")
        path.write_bytes(data)
        paths.append(path)
    return paths

if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log",type=Path)
    parser.add_argument("output",type=Path)
    args=parser.parse_args()
    for path in decode(args.log.read_text(encoding="utf-8"),args.output):
        print(path)
