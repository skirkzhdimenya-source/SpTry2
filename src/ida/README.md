# IDA scripts

- `ida_string_xref_audit.py` — reusable read-only IDAPython audit with two profiles. Default `AUDIT_PROFILE = "camera_pitch"` searches camera/view-rotation strings and xrefs, IDB function names, ARM64 displacement/immediate operands around historical SDK 1.0.0.41 `ViewPitchMin/Max` offset candidates, then dumps candidate callers/callees, disassembly and full Hex-Rays pseudocode. Set the profile to `"full"` to run the existing FPS/frame-pacing/player-state/texture-streaming audit. The camera profile embeds no build-specific executable EAs.
- `ida_texture_pool_confirm.py` — read-only confirmation of the previously investigated ARM64 texture-pool setup.
- `tools/send_ida_report.sh` remains the report sender; it accepts build-labelled reports from `reports/ida/`, including `*_CameraPitch_Audit_*.txt`, and archives them on `main`.

Both IDAPython scripts operate on the already-open IDA database. They do not attach to the game, read live process memory, modify the executable, patch instructions, rename IDB items, or write IDB comments. The camera profile treats SDK Preview 1.0.0.41 offsets `0x3ACC` and `0x3AD0` as unverified search candidates, not as confirmed offsets for the current 1.0.0.46 executable. Hex-Rays is optional; when unavailable, xrefs and disassembly are still collected.
