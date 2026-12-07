#!/usr/bin/env python3
"""Add Backblaze folder exclusions to bzinfo.xml. Run only with bzserv stopped.

usage: sudo python3 -I add-exclusions.py BZINFO_XML HOME EXCLUSIONS_TXT

Inserts <bzdirfilter dir="<home>/<dir>/" whichfiles="none" /> lines (lowercased,
trailing slash) before </do_backup>. Skips entries already present, so it is
safe to re-run. Writes in place so owner and mode are kept.
"""
import sys

path, home, listfile = sys.argv[1], sys.argv[2].rstrip("/").lower(), sys.argv[3]
dirs = [l.strip() for l in open(listfile) if l.strip() and not l.lstrip().startswith("#")]
s = open(path).read()
if s.count("</do_backup>") != 1:
    sys.exit("expected exactly one </do_backup> in " + path)
new = ""
for d in dirs:
    p = f"{home}/{d.strip('/').lower()}/"
    if f'dir="{p}"' not in s:
        new += f'    <bzdirfilter dir="{p}" whichfiles="none" /> \n'
i = s.index("</do_backup>")
with open(path, "r+") as f:
    f.seek(0)
    f.write(s[:i] + new + s[i:])
    f.truncate()
print(f"added {new.count(chr(10))} of {len(dirs)} entries")
