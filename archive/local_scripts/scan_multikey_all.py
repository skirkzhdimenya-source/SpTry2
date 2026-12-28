from pathlib import Path
from Crypto.Cipher import AES
import numpy as np
import struct
import subprocess
import hashlib
import getpass
import re
import base64

HOME = Path.home()
CORE = HOME / "sp.multikey.core"
REPORT = Path("/tmp/SilverPalace_MultiKeyScan.txt")
OUT = Path("/tmp/SilverPalace_AllUTOCKeyScan.txt")
CHUNK = 64 * 1024 * 1024
EXPECTED_SIZE = 11733532672
USER = getpass.getuser()

ROOTS = [
    ("PersistentDownloadDir", HOME / "Library/Containers/com.elementagames.silverpalace.apple/Data/Documents/SilverPalace/PersistentDownloadDir/Paks"),
    ("SavedPaks", HOME / "Library/Containers/com.elementagames.silverpalace.apple/Data/Library/SilverPalace/Saved/Paks"),
    ("PlayCover", HOME / "Library/Containers/io.playcover.PlayCover/Applications/com.elementagames.silverpalace.apple.app/cookeddata/silverpalace/content/paks"),
]

HEX = re.compile(rb"(?<![0-9A-Fa-f])[0-9A-Fa-f]{64}(?![0-9A-Fa-f])")
B64 = re.compile(rb"(?<![A-Za-z0-9+/])[A-Za-z0-9+/]{43}=(?![A-Za-z0-9+/=])")

def keychain_read(guid):
    p = subprocess.run(
        ["/usr/bin/security", "find-generic-password",
         "-a", USER, "-s", "SilverPalace-IoStore-" + guid, "-w"],
        capture_output=True, text=True
    )
    if p.returncode:
        return None
    value = p.stdout.strip().removeprefix("0x")
    if not re.fullmatch(r"[0-9a-fA-F]{64}", value):
        return None
    return bytes.fromhex(value)

def keychain_write(guid, key):
    p = subprocess.run(
        ["/usr/bin/security", "add-generic-password", "-U",
         "-a", USER, "-s", "SilverPalace-IoStore-" + guid,
         "-w", key.hex()],
        capture_output=True, text=True
    )
    return p.returncode == 0

def load_target(path, root_label, root):
    try:
        size = path.stat().st_size
        with path.open("rb") as f:
            d = f.read(144)

            if len(d) < 144:
                return None, "short_header"

            if d[16] != 7:
                return None, "not_version_7"

            hsize, entries, blocks, block_entry_size, mcount, mlen, block_size, dirsize, partitions = struct.unpack_from("<9I", d, 20)
            flags = d[80]

            if hsize != 144:
                return None, "unexpected_header_size"

            if (flags & 0x0A) != 0x0A or (flags & 0x04):
                return None, "not_encrypted_directory_index"

            if block_entry_size != 12 or dirsize < 16 or dirsize % 16:
                return None, "unsupported_directory_layout"

            seeds = struct.unpack_from("<I", d, 84)[0]
            nohash = struct.unpack_from("<I", d, 96)[0]

            off = hsize + entries * 12 + entries * 10
            off += seeds * 4 + nohash * 4
            off += blocks * block_entry_size + mcount * mlen

            if off + dirsize > size:
                return None, "directory_index_out_of_bounds"

            f.seek(off)
            first = f.read(16)

            if len(first) != 16:
                return None, "short_directory_index"

            guid = "".join(f"{x:08X}" for x in struct.unpack_from("<4I", d, 0x40))

            return {
                "guid": guid,
                "name": path.name,
                "path": str(path),
                "relative": str(path.relative_to(root)),
                "root": root_label,
                "first": first,
            }, None

    except Exception as e:
        return None, "error_" + type(e).__name__

def valid_key(key, target):
    try:
        p = AES.new(key, AES.MODE_ECB).decrypt(target["first"])
        n = struct.unpack_from("<i", p)[0]

        if not 3 <= n <= 2048:
            return False

        if p[4:7] not in (b"../", b"..\\", b"/"):
            return False

        sample = p[4:16].split(b"\0", 1)[0]
        return len(sample) >= 3 and all(32 <= x < 127 for x in sample)

    except Exception:
        return False

if not CORE.is_file():
    raise SystemExit("Existing dump not found: " + str(CORE))

if not REPORT.is_file():
    raise SystemExit("Previous MultiKeyScan report not found.")

dump_size = CORE.stat().st_size

if dump_size != EXPECTED_SIZE:
    raise SystemExit("Dump size differs from the previously verified snapshot. Stopping.")

offsets = [
    int(x) for x in re.findall(
        r"\|\s*aligned-memory\s*\|\s*(\d+)\s*\|",
        REPORT.read_text(errors="replace")
    )
]

if not offsets:
    raise SystemExit("No previous aligned-memory offsets found.")

blocks = sorted({x // CHUNK * CHUNK for x in offsets})

if any(x >= dump_size for x in blocks):
    raise SystemExit("Previous scan offsets do not match current dump.")

print("========== EXISTING DUMP ==========")
print("Bytes:", dump_size)
print("Memory blocks to inspect:", len(blocks))
for block in blocks:
    print("Block:", block)

targets = []
skipped = {}
root_counts = {}
seen_paths = set()

for root_label, root in ROOTS:
    if not root.is_dir():
        print("ROOT MISSING:", root)
        continue

    found = 0

    for path in root.rglob("*"):
        if not path.is_file() or path.suffix.lower() != ".utoc":
            continue

        real_path = str(path.resolve())

        if real_path in seen_paths:
            continue

        seen_paths.add(real_path)
        found += 1

        target, reason = load_target(path, root_label, root)

        if target:
            targets.append(target)
        else:
            skipped[reason] = skipped.get(reason, 0) + 1

    root_counts[root_label] = found

if not targets:
    raise SystemExit("No supported encrypted Directory-Index UTOCs found.")

grouped = {}

for target in targets:
    grouped.setdefault(target["guid"], []).append(target)

for guid in grouped:
    grouped[guid].sort(key=lambda x: (x["root"], x["path"]))

print()
print("========== UTOC INVENTORY ==========")
for root, count in root_counts.items():
    print(root, ":", count)

print("Encrypted/indexed UTOC files:", len(targets))
print("Unique EncryptionKey GUIDs:", len(grouped))
print("Skipped UTOC files:", sum(skipped.values()))

for reason, count in sorted(skipped.items()):
    print("SKIPPED", reason, ":", count)

matched = {}
candidate_count = 0

def check_group(key, rows):
    return [t for t in rows if valid_key(key, t)]

for guid, rows in grouped.items():
    existing = keychain_read(guid)

    if existing is None:
        continue

    hits = check_group(existing, rows)

    if hits:
        matched[guid] = {
            "key": existing,
            "offset": -1,
            "source": "existing-keychain",
            "saved": True,
            "hits": hits,
        }
        print("Already available:", guid, "|", hits[0]["name"])

def consider(key, absolute_offset, source):
    global candidate_count

    if len(key) != 32:
        return

    candidate_count += 1

    if candidate_count % 1000000 == 0:
        print(
            "Candidates tested:", candidate_count,
            "| GUIDs found:", len(matched), "/", len(grouped),
            flush=True
        )

    for guid, rows in grouped.items():
        if guid in matched:
            continue

        hits = check_group(key, rows)

        if not hits:
            continue

        saved = keychain_write(guid, key)
        fingerprint = hashlib.sha256(key).hexdigest()[:16]

        matched[guid] = {
            "key": key,
            "offset": absolute_offset,
            "source": source,
            "saved": saved,
            "hits": hits,
        }

        print(
            "\nSTRUCTURAL MATCH:",
            "| GUID:", guid,
            "| offset:", absolute_offset,
            "| source:", source,
            "| fingerprint:", fingerprint,
            "| Keychain:", "OK" if saved else "ERROR",
            "| files:", len(hits),
            flush=True
        )

for block_start in blocks:
    if len(matched) == len(grouped):
        break

    length = min(CHUNK, dump_size - block_start)

    print()
    print("========== SCANNING MEMORY BLOCK ==========")
    print("Start:", block_start)
    print("Length:", length)

    with CORE.open("rb") as f:
        f.seek(block_start)
        buf = f.read(length + 96)

    for m in HEX.finditer(buf):
        if m.start() >= length:
            break

        consider(bytes.fromhex(m.group().decode()), block_start + m.start(), "hex")

    for m in B64.finditer(buf):
        if m.start() >= length:
            break

        try:
            key = base64.b64decode(m.group())

            if len(key) == 32:
                consider(key, block_start + m.start(), "base64")

        except Exception:
            pass

    rows = len(buf) // 8

    if rows >= 4:
        a = np.frombuffer(
            buf,
            dtype=np.uint8,
            count=rows * 8
        ).reshape(rows, 8)

        good = (a != 0).sum(axis=1) >= 7
        m = rows - 3
        ok = good[:m] & good[1:m+1] & good[2:m+2] & good[3:m+3]

        for i in np.flatnonzero(ok):
            pos = int(i) * 8

            if pos >= length:
                break

            consider(buf[pos:pos+32], block_start + pos, "aligned-memory")

            if len(matched) == len(grouped):
                break

    print("Candidates tested:", candidate_count)
    print("GUIDs found:", len(matched), "/", len(grouped))

out = [
    "SILVER PALACE ALL UTOC KEY SCAN",
    f"Dump size: {dump_size}",
    f"Memory blocks checked: {len(blocks)}",
    f"UTOC files discovered: {sum(root_counts.values())}",
    f"Encrypted/indexed UTOC files: {len(targets)}",
    f"Unique GUIDs: {len(grouped)}",
    f"Candidates tested: {candidate_count}",
    f"Matched GUIDs: {len(matched)}/{len(grouped)}",
    "",
    "========== FOUND ==========",
]

for guid in sorted(matched):
    item = matched[guid]
    fp = hashlib.sha256(item["key"]).hexdigest()[:16]

    out.append(
        f'{guid} | FOUND | offset:{item["offset"]} | '
        f'source:{item["source"]} | sha256:{fp} | '
        f'keychain:{item["saved"]}'
    )

    for hit in item["hits"]:
        out.append(f'  {hit["root"]} | {hit["path"]}')

out.extend(["", "========== NOT FOUND IN TESTED BLOCKS =========="])

for guid in sorted(grouped):
    if guid in matched:
        continue

    out.append(f"{guid} | NOT FOUND")

    for target in grouped[guid]:
        out.append(f'  {target["root"]} | {target["path"]}')

out.extend(["", "========== SKIPPED UTOC FILES =========="])

for reason, count in sorted(skipped.items()):
    out.append(f"{reason} | {count}")

OUT.write_text("\n".join(out) + "\n", encoding="utf-8")

print()
print("========== SUMMARY ==========")
print("UTOC files:", sum(root_counts.values()))
print("Encrypted/indexed files:", len(targets))
print("Unique GUIDs:", len(grouped))
print("Candidates tested:", candidate_count)
print("Matched GUIDs:", len(matched), "/", len(grouped))
print("Remaining GUIDs:", len(grouped) - len(matched))
print("Report:", OUT)
print("Dump retained:", CORE)
print("No new dump created.")
print("Keys were not printed.")
