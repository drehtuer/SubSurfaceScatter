#!/usr/bin/env python3
"""Create symlinks that emulate Windows' case-insensitive #include lookup.

Code written for Windows often spells headers differently from the files on
disk (e.g. `#include <D3D11.h>` while the Windows SDK ships `d3d11.h`, or the
DirectX SDK's `D3DX11.h` including `"d3dx11core.h"` which is `D3DX11core.h`).
On a case-sensitive Linux filesystem these includes fail.

This script scans sources for #include directives. Every include that does not
resolve with its exact spelling, but does resolve case-insensitively in one of
the search directories, gets a symlink with the exact spelling in OUT_DIR.
Put OUT_DIR on the compiler's include path and the includes resolve.

usage: case_shims.py OUT_DIR --search DIR [DIR ...] --scan DIR [DIR ...]
"""
import argparse
import os
import re
import sys

INCLUDE_RE = re.compile(r'^\s*#\s*include\s*[<"]([^>"]+)[>"]', re.MULTILINE)
SOURCE_EXTS = {'.h', '.hh', '.hpp', '.hxx', '.inl', '.c', '.cc', '.cpp', '.cxx'}
SKIP_DIRS = {'.git', 'build', 'bin', 'lib'}


def build_index(search_dirs):
    """Map lower-cased relative path -> absolute path (first search dir wins)."""
    index = {}
    exact = set()
    for base in search_dirs:
        if not os.path.isdir(base):
            continue
        for root, _dirs, files in os.walk(base, followlinks=True):
            rel_root = os.path.relpath(root, base)
            for name in files:
                rel = name if rel_root == '.' else os.path.join(rel_root, name)
                rel = rel.replace(os.sep, '/')
                exact.add(rel)
                index.setdefault(rel.lower(), os.path.join(root, name))
    return index, exact


def scan_includes(scan_dirs):
    """Yield (including_dir, include_name) for all #include directives."""
    for base in scan_dirs:
        for root, dirs, files in os.walk(base):
            dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
            for name in files:
                if os.path.splitext(name)[1].lower() not in SOURCE_EXTS:
                    continue
                path = os.path.join(root, name)
                try:
                    with open(path, 'r', encoding='latin-1') as fh:
                        text = fh.read()
                except OSError:
                    continue
                for inc in INCLUDE_RE.findall(text):
                    yield root, inc.strip().replace('\\', '/')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('out_dir')
    ap.add_argument('--search', nargs='+', default=[])
    ap.add_argument('--scan', nargs='+', default=[])
    args = ap.parse_args()

    index, exact = build_index(args.search)
    os.makedirs(args.out_dir, exist_ok=True)

    created = 0
    for inc_dir, inc in sorted(set(scan_includes(args.scan))):
        if inc.startswith('/') or '..' in inc.split('/'):
            continue  # relative-to-includer paths are left alone
        if inc in exact or os.path.exists(os.path.join(inc_dir, inc)):
            continue  # resolves as written
        target = index.get(inc.lower())
        if target is None:
            continue  # unknown header (e.g. optional dependency), not our business
        link = os.path.join(args.out_dir, inc)
        if os.path.lexists(link):
            continue
        os.makedirs(os.path.dirname(link), exist_ok=True)
        os.symlink(target, link)
        created += 1

    print(f'case_shims: {created} new symlink(s) in {args.out_dir}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
