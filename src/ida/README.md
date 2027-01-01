# IDA scripts

- `ida_string_xref_audit.py` — reusable read-only IDAPython audit with two profiles. Default `AUDIT_PROFILE = "camera_pitch"` enumerates IDB strings and named symbols, resolves camera/view-rotation xrefs, and checks candidate offsets only in discovered camera functions and a bounded set of direct callees. It does **not** sweep every instruction in the IDB.
- The camera profile now follows bounded incoming data xrefs from the exact `LimitPitchMin`, `LimitPitchMax`, `UpdateViewRotation`, `RecoverViewRotation`, and `SPPlayerCameraManager` references. It emits IDB-only qword windows around the referenced metadata slots and promotes reached code functions for tracing/decompilation. The data-chain traversal is capped at two incoming-reference levels, 24 nodes per root and 32 xrefs per node.
- The camera pass traces at most 16 candidate functions and 6 direct helpers, and decompiles at most 16 selected functions. It emits up to 200 matching camera strings (the previous report had 184 matches), streams the report to `reports/ida/`, and flushes while running. Pressing Esc keeps a partial report and skips automatic upload.
- Set the profile to `"full"` to run the previous FPS/frame-pacing/player-state/texture-streaming audit.
- `ida_texture_pool_confirm.py` — read-only confirmation of the previously investigated ARM64 texture-pool setup.
- `tools/send_ida_report.sh` remains the report sender; it accepts build-labelled reports from `reports/ida/`, including `*_CameraPitch_Audit_*.txt`, and archives them on `main`.

Camera offset search remains scoped to discovered camera-related functions; a negative result does not prove that no use exists elsewhere in the binary. The SDK Preview 1.0.0.41 offsets `0x3ACC` and `0x3AD0` remain unverified search candidates, not confirmed offsets for the current 1.0.0.46 executable. The qword windows are static IDB bytes, not runtime memory values.

Both IDAPython scripts operate on the already-open IDA database. They do not attach to the game, read live process memory, modify the executable, patch instructions, rename IDB items, or write IDB comments. Hex-Rays is optional; when unavailable, xrefs and disassembly are still collected.
