#!/usr/bin/env python3
"""Account for each independently enumerated Mach-O function start."""

import argparse
import csv
import sys
from collections import Counter
from pathlib import Path


def reconcile(inventory: Path, ledger: Path, output: Path) -> Counter:
    results = {}
    with ledger.open(newline="") as source:
        for address, status, name, detail in csv.reader(source, delimiter="\t"):
            entry = int(address, 16)
            if entry in results:
                raise ValueError(f"Duplicate decompiler record: {address}")
            if status == "decompiled":
                body = ledger.parent / detail
                if not body.is_file() or body.stat().st_size == 0:
                    status, detail = "failure", f"Missing pseudocode artifact: {detail}"
            results[entry] = (status, name, detail)

    counts = Counter()
    with inventory.open(newline="") as source, output.open("w", newline="") as target:
        writer = csv.writer(target, delimiter="\t", lineterminator="\n")
        writer.writerow(["address", "status", "symbol", "decompiler_name", "detail"])
        for row in csv.DictReader(source, delimiter="\t"):
            address = row["address"]
            status, name, detail = results.pop(int(address, 16), ("missing", "", "No decompiler record"))
            counts[status] += 1
            writer.writerow([address, status, row["symbol"], name, detail])
        for address, (status, name, detail) in sorted(results.items()):
            counts["decompiler_only"] += 1
            writer.writerow([hex(address), f"decompiler_only:{status}", "", name, detail])
    return counts


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inventory", type=Path)
    parser.add_argument("ledger", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    counts = reconcile(args.inventory, args.ledger, args.output)
    for status, count in sorted(counts.items()):
        print(f"{status}\t{count}")
    sys.exit(int(any(count for status, count in counts.items() if status not in {"decompiled", "decompiler_only"})))
