# Offline Hex-Rays export

Input: ChatKit 1491.300.74 arm64, UUID `F4BFA1AB-308F-3D70-AC3A-C4F18871DDBA`.
The batch script checks the database's recorded input SHA-256 before exporting.
Open a copy of the preserved binary in a licensed IDA Pro session with the ARM
Hex-Rays decompiler.

From the repository root, point IDA at the function inventory and a new export
directory. Use a single writer per directory. These commands assume the
inventory from [offline disassembly](arm64-disassembly.md) already exists.

```sh
export CHATKIT_FUNCTION_INVENTORY=/tmp/sloplang-chatkit-static-arm64/functions.tsv
export CHATKIT_HEXRAYS_OUTPUT=/tmp/sloplang-chatkit-hexrays
export CHATKIT_HEXRAYS_HEADLESS=1
ida_app='/Applications/IDA Professional 9.5.app/Contents/MacOS/idat'
idb_work="$(mktemp -d /tmp/sloplang-hexrays.XXXXXX)"
cp recon/reference/binaries/ChatKit "$idb_work/ChatKit"
"$ida_app" -A "-S$PWD/recreation/recovery/export-hexrays.py" \
  "-o$idb_work/ChatKit.i64" "$idb_work/ChatKit"
python3 recreation/recovery/reconcile-decompilation.py \
  "$CHATKIT_FUNCTION_INVENTORY" "$CHATKIT_HEXRAYS_OUTPUT/functions.tsv" \
  "$CHATKIT_HEXRAYS_OUTPUT/reconciled.tsv"
```

The exporter attempts the union of the recorded Mach-O starts and IDA's
analyzed starts, records each outcome by address, and resumes unrecorded
addresses in an output directory with the same image digest and Hex-Rays
version. A missing IDA function or a failed decompilation stays visible in the
ledger. An interrupted run leaves unvisited addresses unresolved. The script
does not label interruptions or slow functions as timeouts without a measured
timeout. Reconciliation also checks that every reported pseudocode file exists.

The installed IDA 9.5 currently exits at license validation before opening the
image. No live Hex-Rays output or reassembly match has been verified.
