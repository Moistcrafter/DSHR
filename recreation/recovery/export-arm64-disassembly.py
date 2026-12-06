#!/usr/bin/env python3
"""Export offline Mach-O arm64 disassembly and reconcile LC_FUNCTION_STARTS."""

import argparse
from bisect import bisect_left
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import struct
import subprocess
import tempfile


SECTION = re.compile(
    r"(?m)^\s+sz=0x([0-9a-f]+) off=0x([0-9a-f]+)-0x[0-9a-f]+ "
    r"addr=0x([0-9a-f]+)-0x[0-9a-f]+\s+(\w+)\.(\w+)\s+(.*)$"
)
WORD = re.compile(rb"^\s*([0-9a-f]+): ([0-9a-f]{8})\s+(.*)")
LABEL = re.compile(rb"^([0-9a-f]+) <(.*)>:$")
OBJDUMP_FLAGS = ["--arch-name=arm64", "--disassemble", "--disassemble-zeroes"]


def command(*args):
    return subprocess.check_output(args, text=True).strip()


def write(path, data):
    with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", delete=False) as stream:
        stream.write(data)
        temporary = Path(stream.name)
    temporary.replace(path)


def sha256(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def index(assembly, image, vmaddr, offset, size):
    if offset + size > len(image) or size % 4:
        raise ValueError(f"Invalid arm64 section at {vmaddr:#x}")
    addresses = []
    positions = []
    labels = {}
    unknown = []
    with assembly.open("rb") as stream:
        position = 0
        for line in stream:
            match = WORD.match(line)
            if match:
                address = int(match[1], 16)
                image_offset = offset + address - vmaddr
                if (address < vmaddr or address >= vmaddr + size
                        or (address - vmaddr) % 4
                        or (addresses and address <= addresses[-1])
                        or struct.unpack_from("<I", image, image_offset)[0] != int(match[2], 16)):
                    raise ValueError(f"Unexpected instruction bytes or address at {address:#x}")
                addresses.append(address)
                positions.append(position)
                if match[3].startswith((b"<unknown>", b".word", b".long", b".byte", b".inst", b"udf")):
                    unknown.append(address)
            else:
                label = LABEL.match(line)
                if label:
                    labels[int(label[1], 16)] = label[2].decode("utf-8", "replace").replace("\t", " ")
            position += len(line)
    positions.append(position)
    return addresses, positions, labels, unknown


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--timeout", type=float, default=300)
    args = parser.parse_args()
    image = args.image.resolve()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    objdump = command("xcrun", "--find", "llvm-objdump")
    load_commands = command("ipsw", "macho", "info", "--no-color", "--loads", str(image))
    if "CPU           = AARCH64, ARM64" not in load_commands:
        parser.error("expected a thin arm64 Mach-O")
    starts_text = command("ipsw", "macho", "info", "--no-color", "--starts", str(image))
    starts = [int(line, 16) for line in starts_text.splitlines()]
    if not starts or starts != sorted(set(starts)):
        raise ValueError("No sorted, unique LC_FUNCTION_STARTS entries")
    sections = [
        (int(size, 16), int(offset, 16), int(address, 16), f"{segment}.{name}", name)
        for size, offset, address, segment, name, flags in SECTION.findall(load_commands)
        if "Instructions" in flags or "SymbolStubs" in flags
    ]
    if not sections or len({entry[4] for entry in sections}) != len(sections):
        raise ValueError("No executable sections, or ambiguous section names")
    uuid = re.search(r"LC_UUID\s+([0-9A-Fa-f-]+)", load_commands)
    identity = {
        "input_sha256": sha256(image),
        "uuid": uuid[1] if uuid else None,
        "ipsw": command("ipsw", "version"),
        "objdump": command(objdump, "--version"),
        "objdump_sha256": sha256(Path(objdump)),
        "objdump_flags": OBJDUMP_FLAGS,
        "format": 1,
    }
    identity_path = output / "identity.json"
    identity_json = json.dumps(identity, indent=2, sort_keys=True) + "\n"
    if identity_path.exists() and identity_path.read_text() != identity_json:
        parser.error("output belongs to another input or tool configuration")
    write(identity_path, identity_json)
    image_bytes = image.read_bytes()
    records = {}
    reports = {}
    flagged = ["address\tsection"]
    for size, offset, address, section, short_name in sections:
        assembly = output / f"{section}.asm"
        start = bisect_left(starts, address)
        end = bisect_left(starts, address + size)
        status = None
        temporary = None
        try:
            if not assembly.exists():
                with tempfile.NamedTemporaryFile(dir=output, delete=False) as stream:
                    temporary = Path(stream.name)
                    subprocess.run(
                        [objdump, *OBJDUMP_FLAGS, f"--section={short_name}", str(image)],
                        stdout=stream, stderr=subprocess.PIPE, check=True, timeout=args.timeout,
                    )
            addresses, positions, labels, unknown = index(
                temporary or assembly, image_bytes, address, offset, size
            )
            missing = size // 4 - len(addresses)
            if temporary:
                temporary.replace(assembly.with_suffix(".partial.asm") if missing else assembly)
            if not missing:
                assembly.with_suffix(".partial.asm").unlink(missing_ok=True)
            flagged.extend(f"{word:#x}\t{section}" for word in unknown)
            reports[section] = {
                "status": "exported" if not missing else "partial",
                "bytes": size,
                "words_exported": len(addresses),
                "words_missing": missing,
                "unknown_or_data_words": len(unknown),
                "function_starts": end - start,
                "assembly_sha256": sha256(assembly.with_suffix(".partial.asm") if not assembly.exists() else assembly),
            }
            for i in range(start, end):
                first = starts[i]
                stop = starts[i + 1] if i + 1 < end else address + size
                lo = bisect_left(addresses, first)
                hi = bisect_left(addresses, stop)
                undecoded = bisect_left(unknown, stop) - bisect_left(unknown, first)
                expected = (stop - first) // 4
                state = "exported"
                if first % 4 or stop % 4 or hi - lo != expected:
                    state = "partial" if hi > lo else "missing"
                records[first] = (
                    section, f"{stop:#x}", str(positions[lo]), str(positions[hi]),
                    str(hi - lo), str(undecoded), state, labels.get(first, ""),
                )
        except subprocess.TimeoutExpired:
            status = "timeout"
        except (subprocess.CalledProcessError, ValueError) as error:
            status = "failure"
            diagnostic = error.stderr.decode(errors="replace") if isinstance(error, subprocess.CalledProcessError) else str(error)
            write(output / f"{section}.error.txt", diagnostic + "\n")
        finally:
            if temporary:
                temporary.unlink(missing_ok=True)
        if status:
            reports[section] = {"status": status, "function_starts": end - start}
            for first in starts[start:end]:
                records[first] = (section, "", "", "", "", "", status, "")

    rows = ["address\tsection\tend_exclusive\tasm_offset\tasm_end_offset\twords\tunknown_or_data_words\tstatus\tsymbol"]
    counts = Counter()
    for start in starts:
        record = records.get(start, ("", "", "", "", "", "", "outside-executable-sections", ""))
        rows.append("\t".join((f"{start:#x}", *record)))
        counts[record[-2]] += 1
    write(output / "functions.tsv", "\n".join(rows) + "\n")
    write(output / "flagged-words.tsv", "\n".join(flagged) + "\n")
    report = {"identity": identity, "function_starts": len(starts), "function_status": counts, "sections": reports}
    assert sum(counts.values()) == len(starts)
    write(output / "report.json", json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps({"function_status": counts, "sections": {name: info["status"] for name, info in reports.items()}}))
    return 0 if counts == {"exported": len(starts)} and all(
        info["status"] == "exported" for info in reports.values()
    ) else 1


if __name__ == "__main__":
    raise SystemExit(main())
