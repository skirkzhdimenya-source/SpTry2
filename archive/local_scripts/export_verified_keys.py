from pathlib import Path
import subprocess
import getpass
import re
import hashlib
import os
from collections import Counter

HOME = Path.home()

SCAN = Path("/tmp/SilverPalace_AllUTOCKeyScan.txt")
VALIDATION = Path("/tmp/SilverPalace_CUE4Parse_AllKeyValidation.txt")
OUTPUT = Path("/tmp/SilverPalace_AES_Key_Additions.txt")

USER = getpass.getuser()

ROOTS = {
    "PersistentDownloadDir": HOME / "Library/Containers/com.elementagames.silverpalace.apple/Data/Documents/SilverPalace/PersistentDownloadDir/Paks",
    "SavedPaks": HOME / "Library/Containers/com.elementagames.silverpalace.apple/Data/Library/SilverPalace/Saved/Paks",
    "PlayCover": HOME / "Library/Containers/io.playcover.PlayCover/Applications/com.elementagames.silverpalace.apple.app/cookeddata/silverpalace/content/paks",
}

def read_keychain(guid):
    p = subprocess.run(
        [
            "/usr/bin/security",
            "find-generic-password",
            "-a", USER,
            "-s", "SilverPalace-IoStore-" + guid,
            "-w"
        ],
        capture_output=True,
        text=True
    )

    if p.returncode != 0:
        return None

    value = p.stdout.strip().removeprefix("0x")

    if not re.fullmatch(r"[0-9a-fA-F]{64}", value):
        return None

    return bytes.fromhex(value)

for path in (SCAN, VALIDATION):
    if not path.is_file():
        raise SystemExit("Required report missing: " + str(path))

scan_entries = {}
current = None

header_re = re.compile(
    r"^([0-9A-F]{32}) \| FOUND \| offset:(-?\d+) \| "
    r"source:([^|]+) \| sha256:([0-9a-f]+) \|"
)

for line in SCAN.read_text(errors="replace").splitlines():
    match = header_re.match(line)

    if match:
        guid = match.group(1)
        current = {
            "offset": int(match.group(2)),
            "source": match.group(3).strip(),
            "fingerprint": match.group(4),
            "paths": []
        }
        scan_entries[guid] = current
        continue

    if current is not None and line.startswith("  ") and " | " in line:
        root_label, path = line.strip().split(" | ", 1)

        if root_label in ROOTS:
            try:
                relative = Path(path).relative_to(ROOTS[root_label])
                current["paths"].append(root_label + "/" + relative.as_posix())
            except ValueError:
                current["paths"].append(root_label + "/" + Path(path).parent.name + "/" + Path(path).name)

validation = {}

for line in VALIDATION.read_text(errors="replace").splitlines():
    match = re.match(
        r"^([0-9A-F]{32}) \| ([^|]+) \| ([A-Z_]+) \| (\d+)$",
        line
    )

    if match:
        validation[match.group(1)] = {
            "source": match.group(2).strip(),
            "status": match.group(3),
            "mounted": int(match.group(4))
        }

selected = []

for guid, item in scan_entries.items():
    if guid == "00000000000000000000000000000000":
        continue

    if item["source"] not in ("aligned-memory", "base64"):
        continue

    result = validation.get(guid)

    if not result or result["status"] != "MOUNTED" or result["mounted"] <= 0:
        continue

    key = read_keychain(guid)

    if key is None:
        raise SystemExit("Keychain entry missing: " + guid)

    fingerprint = hashlib.sha256(key).hexdigest()[:16]

    if fingerprint.lower() != item["fingerprint"].lower():
        raise SystemExit("Fingerprint mismatch: " + guid)

    paths = sorted(set(item["paths"]))

    if not paths:
        raise SystemExit("No UTOC path associated with GUID: " + guid)

    selected.append({
        "guid": guid,
        "key": key.hex(),
        "source": item["source"],
        "offset": item["offset"],
        "fingerprint": fingerprint,
        "paths": paths,
        "mounted": result["mounted"]
    })

selected.sort(key=lambda x: x["guid"])

if len(selected) != 330:
    raise SystemExit(
        f"Expected 330 verified new keys, got {len(selected)}. "
        "No output file written."
    )

lines = [
    "# Silver Palace — additional CUE4Parse-validated AES-256 keys",
    "# Generated from local macOS Keychain.",
    "# Only non-zero GUID entries with CUE4Parse status MOUNTED are included.",
    "# Existing 12 keys are excluded.",
    "# Full keys are intentionally stored only in this file.",
    ""
]

source_counts = Counter()

for item in selected:
    source_counts[item["source"]] += 1

    lines.append("# Source: " + item["source"])
    lines.append("# Dump offset: " + str(item["offset"]))
    lines.append("# SHA-256 prefix: " + item["fingerprint"])
    lines.append("# CUE4Parse newly mounted VFS: " + str(item["mounted"]))

    for path in item["paths"]:
        lines.append("# UTOC: " + path)

    lines.append(item["guid"] + " = " + item["key"])
    lines.append("")

OUTPUT.write_text("\n".join(lines), encoding="utf-8")
os.chmod(OUTPUT, 0o600)

print("========== EXPORT COMPLETE ==========")
print("Verified new keys:", len(selected))
print("Aligned-memory:", source_counts["aligned-memory"])
print("Base64:", source_counts["base64"])
print("Container mappings:", sum(len(x["paths"]) for x in selected))
print("Fingerprint checks: OK")
print("Keychain checks: OK")
print("CUE4Parse status: MOUNTED")
print("Output:", OUTPUT)
print("File permissions: 600")
print("AES values were not printed.")
