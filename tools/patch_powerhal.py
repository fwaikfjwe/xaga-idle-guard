#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Build a patched libpowerhal.so from the stock one.

Usage:
    patch_powerhal.py <stock so> <output so>

Patch point: 8 bytes at the mtkScnHanler thread entry.
    0x30E30:  mov x0, x19 ; bl checkFPSupdate
    ->
    0x30E30:  mov w0, #3600 ; bl sleep
This turns the busy loop into one wake per hour, effectively stopping it.

The script validates the stock SHA256 and the original bytes; unknown files are rejected.
"""
import hashlib
import sys

STOCK_SHA = "f1daeb31c81cd56d32e9c70c940c9232bba23929ccbcd5cf18d9c16cdffde209"
PATCHED_SHA = "c8b95090d514859a22e02110e2c1b26053ed0fd21db78ff8304d6d474ffa8b29"
OFFSET = 0x30E30
OLD = bytes.fromhex("e00313aa" "6f540094")   # mov x0, x19 ; bl checkFPSupdate
NEW = bytes.fromhex("00c28152" "2b550094")   # mov w0, #3600 ; bl sleep


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__)
        return 2

    src_path, dst_path = sys.argv[1], sys.argv[2]
    data = bytearray(open(src_path, "rb").read())

    digest = hashlib.sha256(data).hexdigest()
    if digest != STOCK_SHA:
        print(f"unknown libpowerhal.so: {digest}", file=sys.stderr)
        print(f"expected: {STOCK_SHA}", file=sys.stderr)
        return 1

    if bytes(data[OFFSET:OFFSET + 8]) != OLD:
        print("bytes at patch offset do not match; refusing to modify", file=sys.stderr)
        return 1

    data[OFFSET:OFFSET + 8] = NEW
    out = bytes(data)
    out_digest = hashlib.sha256(out).hexdigest()
    if out_digest != PATCHED_SHA:
        print(f"patched checksum mismatch: {out_digest}", file=sys.stderr)
        return 1

    open(dst_path, "wb").write(out)
    print(f"written {dst_path} ({len(out)} bytes)")
    print(f"sha256 {out_digest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
