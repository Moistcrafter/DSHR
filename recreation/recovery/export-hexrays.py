"""Export static Hex-Rays pseudocode from the analyzed ChatKit IDB."""

import csv
import json
import os
from pathlib import Path

import ida_auto
import ida_funcs
import ida_hexrays
import ida_kernwin
import ida_nalt
import ida_pro


REFERENCE_SHA256 = "2940282f9293d552a6830143984a39350c4c3d68614778dc9192a3eea6d2bac6"


def addresses_from(path):
    with path.open(newline="") as source:
        return [int(row["address"], 16) for row in csv.DictReader(source, delimiter="\t")]


def export():
    output = Path(os.environ["CHATKIT_HEXRAYS_OUTPUT"])
    inventory = Path(os.environ["CHATKIT_FUNCTION_INVENTORY"])
    sha256 = ida_nalt.retrieve_input_file_sha256()
    if not sha256 or sha256.hex() != REFERENCE_SHA256:
        raise RuntimeError("IDA database input hash does not match the arm64 ChatKit reference")
    if not ida_auto.auto_wait():
        raise RuntimeError("IDA analysis did not complete")
    if not ida_hexrays.init_hexrays_plugin():
        raise RuntimeError("The IDA session could not initialize Hex-Rays for this image")

    from idautils import Functions

    output.mkdir(parents=True, exist_ok=True)
    identity = {"input_sha256": REFERENCE_SHA256, "format": 1,
                "hexrays": ida_hexrays.get_hexrays_version()}
    identity_file = output / "identity.json"
    if identity_file.exists() and json.loads(identity_file.read_text()) != identity:
        raise RuntimeError("Export directory belongs to a different input or Hex-Rays version")
    identity_file.write_text(json.dumps(identity, indent=2) + "\n")

    ledger = output / "functions.tsv"
    recorded = set()
    if ledger.exists():
        with ledger.open(newline="") as source:
            for address, status, _, body in csv.reader(source, delimiter="\t"):
                if status == "decompiled" and not (output / body).is_file():
                    raise RuntimeError(f"Missing previously exported file: {body}")
                recorded.add(int(address, 16))

    addresses = dict.fromkeys(addresses_from(inventory) + list(Functions()))
    with ledger.open("a", newline="") as log:
        writer = csv.writer(log, delimiter="\t", lineterminator="\n")
        for address in addresses:
            if address in recorded:
                continue
            if ida_kernwin.user_cancelled():
                return 130
            name = ida_funcs.get_func_name(address)
            function = ida_funcs.get_func(address)
            status, detail = "missing", "No IDA function starts at this address"
            if function and function.start_ea == address:
                try:
                    error = ida_hexrays.hexrays_failure_t()
                    body = ida_hexrays.decompile_function(address, error, ida_hexrays.DECOMP_NO_CACHE)
                    if body is None:
                        status, detail = "failure", error.desc()
                    else:
                        path = output / f"{address >> 16:x}" / f"{address:x}.c"
                        path.parent.mkdir(exist_ok=True)
                        path.write_text(str(body) + "\n")
                        status, detail = "decompiled", str(path.relative_to(output))
                except ida_hexrays.DecompilationFailure as error:
                    status, detail = "failure", str(error)
            writer.writerow([f"{address:x}", status, name, detail])
            log.flush()
    return 0


if __name__ == "__main__":
    exit_code = export()
    if os.environ.get("CHATKIT_HEXRAYS_HEADLESS") == "1":
        ida_pro.qexit(exit_code)
