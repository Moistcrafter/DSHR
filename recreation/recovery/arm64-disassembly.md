# Offline ChatKit arm64 disassembly

Run from the repository root:

```sh
python3 recreation/recovery/export-arm64-disassembly.py \
  recon/reference/binaries/ChatKit /tmp/sloplang-chatkit-static-arm64
```

The exporter reads the local thin Mach-O with ipsw and Apple LLVM. It does not
load the framework or launch a simulator. The input SHA-256, UUID, tool versions,
and disassembler flags are recorded in `identity.json`. A rerun with matching
settings reuses completed sections and retries missing or partial sections.
Use a new output directory when changing the image or tool version.

- `report.json` records section coverage and function status counts.
- `functions.tsv` provides one row per ipsw `LC_FUNCTION_STARTS` address and
  includes seekable byte ranges in the corresponding assembly file.
- `flagged-words.tsv` lists raw directives, unknown encodings, and `udf` words
  that warrant review.
- `__TEXT.*.asm` contains annotated machine disassembly, approximately 153 MiB
  across five files for this image.

The saved [report](chatkit-arm64-disassembly-report.json) accounts for all
72,709 function starts and 2,883,533 words in the five executable sections.
The exporter compared every printed word with the original bytes. Apple LLVM's
independent list of function starts also matched all 72,709 index addresses.
The 135 flagged `__text` words disassemble as `udf`, which can denote data
or deliberate invalid instructions.

Function ranges end at the next recorded start or section end and may include
padding or embedded data. No pseudocode, function signatures, or behavioral
equivalence is established by this export.
