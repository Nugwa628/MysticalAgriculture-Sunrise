#!/usr/bin/env python3
"""Count the rows of PARITY.md by status and print the parity figure and the counts line.

Usage: python3 tools/parity_counts.py [--check] [PARITY.md]
--check also fails when the header's figure or counts line differs from the table rows.
A table has 4 cells (Area, Feature, Status, Notes) or 5 with a leading row ID such as 1C1.
"""
import re
import sys
from collections import Counter

ID_RE = re.compile(r"^[0-9]*[A-Z][A-Z0-9.-]*[0-9]$")
STATUSES = ["Same", "Differs", "Missing", "Untested", "Engine-blocked"]
args = [a for a in sys.argv[1:] if a != "--check"]
check = "--check" in sys.argv[1:]
path = args[0] if args else "PARITY.md"
text = open(path, encoding="utf-8").read()
rows = [ln for ln in text.split("\n") if ln.startswith("| ")]
rows = [r for r in rows if not r.startswith(("| Area |", "| ID |"))]
count = Counter()
for r in rows:
    cells = r[2:-2]
    head, sep, rest = cells.partition(" | ")
    if sep and ID_RE.match(head):
        cells = rest
    parts = cells.split(" | ", 3)
    if len(parts) != 4 or parts[2] not in STATUSES:
        sys.exit(f"bad row or status in: {r[:100]}")
    count[parts[2]] += 1
total = sum(count.values())
if total == 0:
    sys.exit("no rows found")
same = count["Same"]
figure = f"Parity: {round(100 * same / total)}% ({same} of {total} rows are Same)"
line = " · ".join(f"{s} {count[s]}" for s in STATUSES)
print(figure)
print(line)
if check:
    pct = round(100 * same / total)
    for needle in (f"**Parity: {pct}%**", f"({same} of {total} rows are Same)", line):
        if needle not in text:
            sys.exit(f"header does not match the rows: missing {needle!r}")
