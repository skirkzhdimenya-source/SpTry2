# U6 SDK Preview outputs

This directory is the approved output location for U6 SDK Preview runs.

For each run, `src/sdk/universal_sdk_exporter.py` writes three timestamped artifacts here:

- `.hpp` — generated C++ Preview header.
- `.json` — structured Preview model, including type and field identity data.
- `.txt` — run summary, validation gates, and identifier-collision audit.

The exporter reads the selected U5 Reflection Catalog and matching U6 UEnum Inventory from `~/neznay/archive/data/` as read-only inputs. Generated output stays inside `~/SpTry2/reports/sdk/`.

These are Preview artifacts, not a compiler-ready SDK. Their existence does not authorize Stage 5 export. Review remaining identifier collisions and unresolved UE semantics, then validate the generated header with the compiler before changing the Stage 5 authorization gate.
