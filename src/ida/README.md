# IDA scripts

- `ida_string_xref_audit.py` — reusable read-only IDAPython audit with two profiles. Default `AUDIT_PROFILE = "camera_pitch"` enumerates IDB strings and named symbols with progress, resolves camera/view-rotation xrefs, then scans candidate offsets only in functions found through those strings/xrefs/names and a bounded set of direct callees. It does **not** sweep every instruction in the IDB. The camera pass traces at most 12 candidate functions and 6 direct helpers, and decompiles at most 12 selected functions. The report is streamed to `reports/ida/` and flushed while the audit runs; pressing Esc keeps a partial report and skips automatic upload. Set the profile to `"full"` to run the previous FPS/frame-pacing/player-state/texture-streaming audit.
- `ida_texture_pool_confirm.py` — read-only confirmation of the previously investigated ARM64 texture-pool setup.
- `tools/send_ida_report.sh` remains the report sender; it accepts build-labelled reports from `reports/ida/`, including `*_CameraPitch_Audit_*.txt`, and archives them on `main`.

The camera offset search is intentionally scoped to discovered camera-related functions; a negative result does not prove that no use exists elsewhere in the binary. The full FPS/texture profile retains its previous tracing behavior.

Both IDAPython scripts operate on the already-open IDA database. They do not attach to the game, read live process memory, modify the executable, patch instructions, rename IDB items, or write IDB comments. The camera profile treats SDK Preview 1.0.0.41 offsets `0x3ACC` and `0x3AD0` as unverified search candidates, not as confirmed offsets for the current 1.0.0.46 executable. Hex-Rays is optional; when unavailable, xrefs and disassembly are still collected.
