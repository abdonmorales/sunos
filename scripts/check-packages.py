#!/usr/bin/env python3

"""Check that every package build.sh would install exists in a FreeBSD package repository.

FreeBSD removes and renames packages every quarter; this catches that
before a build fails halfway through on a FreeBSD machine.

Packages listed as 'optional:<name>' are only reported, since build.sh
skips them when the repository does not have them.

usage: check-packages.py [--arch <arch>] <packagesite.yaml> <settings/packages.* file>...

Lines marked '!<arch>' are skipped when checking for that architecture, as build.sh does.

packagesite.yaml is inside https://pkg.freebsd.org/FreeBSD:<major>:amd64/quarterly/packagesite.pkg
(a zstd-compressed tar archive)
"""

import json
import re
import sys

args = sys.argv[1:]
arch = "amd64"
if args[:1] == ["--arch"]:
    arch, args = args[1], args[2:]
site, lists = args[0], args[1:]
names, origins = set(), set()
with open(site) as f:
    for line in f:
        p = json.loads(line)
        names.add(p["name"])
        origins.add(p["origin"])

total = 0
for path in lists:
    with open(path) as f:
        for n, line in enumerate(f, 1):
            if "!" + arch in line:
                continue
            if line.startswith("optional:"):
                pkg = line[len("optional:"):].strip()
                if pkg not in names:
                    print(f"{path}:{n}: optional package '{pkg}' is not in the repository; the build skips it")
                continue
            # Same filter as packages() in build.sh: sed '/^#/d;/\!i386/d;/\!<arch>/d;/^cirrus:/d;/^https:/d;/^optional:/d;s/[[:space:]]*#.*//' | xargs
            if re.match(r"#|cirrus:|https:", line) or "!i386" in line:
                continue
            for pkg in line.split("#")[0].split():
                if pkg not in names and pkg not in origins:
                    print(f"{path}:{n}: '{pkg}' is not in the repository")
                    total += 1

if total:
    print(f"{total} package(s) missing")
    sys.exit(1)
print("All packages found")
