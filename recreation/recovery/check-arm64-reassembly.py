#!/usr/bin/env python3
"""Assemble recovered instruction text and compare the encoded arm64 bytes."""

import argparse
import csv
import re
import struct
import subprocess
import tempfile
from pathlib import Path


WORD = re.compile(r"^\s*([0-9a-f]+): ([0-9a-f]{8})\s+(.*)$")
TARGET = re.compile(r"0x([0-9a-f]+)(?:\s+<.*>)?$")


def source_line(pc, operation):
    mnemonic, _, operands = operation.partition("\t")
    if mnemonic.startswith("."):
        raise ValueError(f"{pc:#x}: raw assembler directive is not an instruction")
    relative = mnemonic in {"adr", "adrp", "b", "bl", "cbz", "cbnz", "tbz", "tbnz"} or mnemonic.startswith("b.")
    literal = mnemonic in {"ldr", "ldrsw", "prfm"} and "[" not in operands
    if relative or literal:
        match = TARGET.search(operands)
        if match is None:
            raise ValueError(f"{pc:#x}: cannot resolve target in {operation}")
        origin = (pc & ~0xFFF) if mnemonic == "adrp" else pc
        operands = operands[:match.start()] + f"#{int(match[1], 16) - origin}"
    return f"{mnemonic} {operands}"


def text_section(macho):
    magic, _, _, _, commands, _, _, _ = struct.unpack_from("<8I", macho)
    if magic != 0xFEEDFACF:
        raise ValueError("Expected a 64-bit little-endian Mach-O")
    cursor = 32
    for _ in range(commands):
        kind, size = struct.unpack_from("<2I", macho, cursor)
        if kind == 0x19:
            sections, = struct.unpack_from("<I", macho, cursor + 64)
            for index in range(sections):
                section = cursor + 72 + index * 80
                name, segment, address, length, offset = struct.unpack_from("<16s16sQQI", macho, section)
                if name.rstrip(b"\0") == b"__text" and segment.rstrip(b"\0") == b"__TEXT":
                    return address, macho[offset:offset + length]
        cursor += size
    raise ValueError("Expected __TEXT,__text")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reference", type=Path)
    parser.add_argument("listings", type=Path, nargs="*")
    parser.add_argument("--entrypoints", type=Path, help="TSV with an imp column")
    parser.add_argument("--inventory", type=Path, help="Assembly export directory")
    args = parser.parse_args()
    if bool(args.entrypoints) != bool(args.inventory) or not (args.listings or args.entrypoints):
        parser.error("Provide listings or both --entrypoints and --inventory")
    base, original = text_section(args.reference.read_bytes())
    sdk = subprocess.check_output(["xcrun", "--sdk", "iphonesimulator", "--show-sdk-path"], text=True).strip()
    mismatch = False
    listings = [(listing.name, listing.read_text()) for listing in args.listings]
    if args.entrypoints:
        listings.extend(indexed_listings(args.entrypoints, args.inventory))
    for name, listing in listings:
        entries = [(int(match[1], 16), match[3].split(";", 1)[0].strip())
                   for line in listing.splitlines() if (match := WORD.match(line))]
        if not entries:
            print(f"{name}: not checked (no indexed instructions)")
            mismatch = True
            continue
        addresses = [pc for pc, _ in entries]
        if addresses != list(range(addresses[0], addresses[-1] + 4, 4)):
            print(f"{name}: not checked (instruction addresses are not contiguous)")
            mismatch = True
            continue
        with tempfile.TemporaryDirectory() as directory:
            source, obj = (Path(directory) / name for name in ("recovered.s", "recovered.o"))
            try:
                source.write_text(".text\n" + "\n".join(source_line(pc, op) for pc, op in entries) + "\n")
            except ValueError as error:
                print(f"{name}: not checked ({error})")
                mismatch = True
                continue
            result = subprocess.run(["xcrun", "clang", "-target", "arm64-apple-ios27.3-simulator",
                                     "-isysroot", sdk, "-c", str(source), "-o", str(obj)],
                                    capture_output=True, text=True)
            if result.returncode:
                print(f"{name}: not checked (assembler rejected source)")
                for error in result.stderr.splitlines():
                    match = re.search(r":(\d+):\d+: error: (.*)$", error)
                    if match and 0 <= (index := int(match[1]) - 2) < len(entries):
                        print(f"{entries[index][0]:#x}: {match[2]}")
                    else:
                        print(error)
                mismatch = True
                continue
            _, rebuilt = text_section(obj.read_bytes())
        start = addresses[0] - base
        end = start + 4 * len(entries)
        if not 0 <= start < end <= len(original) or len(rebuilt) != end - start:
            raise ValueError(f"{name}: range or rebuilt size does not match __TEXT,__text")
        differences = 0
        for index, address in enumerate(addresses):
            word = slice(4 * index, 4 * index + 4)
            expected = original[start + word.start:start + word.stop]
            if expected != rebuilt[word]:
                print(f"{address:#x}: expected {expected.hex()}, assembled {rebuilt[word].hex()}")
                differences += 1
        print(f"{name}: {len(entries) - differences}/{len(entries)} instruction words match")
        mismatch |= bool(differences)
    return int(mismatch)


def indexed_listings(entrypoints, inventory):
    with (inventory / "functions.tsv").open(newline="") as stream:
        index = {int(row["address"], 16): row for row in csv.DictReader(stream, delimiter="\t")}
    with entrypoints.open(newline="") as stream, (inventory / "__TEXT.__text.asm").open("rb") as assembly:
        seen = set()
        for row in csv.DictReader(stream, delimiter="\t"):
            address = int(row["imp"], 16)
            if address in seen:
                continue
            seen.add(address)
            entry = index.get(address)
            name = f'{address:#x} {row["class"]} {row["selector"]}'
            if not entry or entry["section"] != "__TEXT.__text" or entry["status"] != "exported":
                yield name, ""
                continue
            start, end = int(entry["asm_offset"]), int(entry["asm_end_offset"])
            assembly.seek(start)
            yield name, assembly.read(end - start).decode()


if __name__ == "__main__":
    raise SystemExit(main())
