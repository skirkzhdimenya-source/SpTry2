from pathlib import Path
from Crypto.Cipher import AES
import numpy as np
import struct
import subprocess
import hashlib
import getpass
import re
import base64

ROOT = Path.home() / "Library/Containers/com.elementagames.silverpalace.apple/Data/Documents/SilverPalace/PersistentDownloadDir/Paks"
CORE = Path.home() / "sp.multikey.core"
REPORT = Path("/tmp/SilverPalace_MultiKeyScan.txt")
OUT = Path("/tmp/SilverPalace_LatestMapKeyProbe.txt")
CHUNK = 64 * 1024 * 1024
USER = getpass.getuser()

TARGET_PATHS = [
    ("A-M", "Normal-1.0.0.31-001", "pakchunk10-mapswpsp_ow_main_a_to_m-iosclient_19_p.utoc"),
    ("N-Z", "Normal-1.0.0.31-001", "pakchunk11-mapswpsp_ow_main_n_to_z-iosclient_19_p.utoc"),
    ("0-1", "Normal-1.0.0.31-001", "pakchunk8aa-mapswpsp_ow_main_zero_and_one-iosclient_19_p.utoc"),
    ("2-3", "Normal-1.0.0.27-001", "pakchunk8ab-mapswpsp_ow_main_two_and_three-iosclient_15_p.utoc"),
    ("4-5", "Normal-1.0.0.27-001", "pakchunk8ac-mapswpsp_ow_main_four_and_five-iosclient_15_p.utoc"),
    ("6-7", "Normal-1.0.0.31-001", "pakchunk8ad-mapswpsp_ow_main_six_and_seven-iosclient_19_p.utoc"),
    ("8-9", "Normal-1.0.0.31-001", "pakchunk8ae-mapswpsp_ow_main_eight_and_nine-iosclient_19_p.utoc"),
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

def load_target(label, folder, filename):
    path = ROOT / folder / filename
    if not path.is_file():
        raise FileNotFoundError(path)

    d = path.read_bytes()

    if len(d) < 144 or d[16] != 7:
        raise ValueError(f"Unexpected TOC header: {path.name}")

    hsize, entries, blocks, block_entry_size, mcount, mlen, block_size, dirsize, partitions = struct.unpack_from("<9I", d, 20)
    flags = d[80]

    if hsize != 144 or (flags & 0x0A) != 0x0A or (flags & 0x04):
        raise ValueError(f"Unexpected TOC flags/header: {path.name}")

    if block_entry_size != 12 or dirsize < 16 or dirsize % 16:
        raise ValueError(f"Unexpected Directory Index layout: {path.name}")

    seeds = struct.unpack_from("<I", d, 84)[0]
    nohash = struct.unpack_from("<I", d, 96)[0]

    off = hsize + entries * 12 + entries * 10
    off += seeds * 4 + nohash * 4
    off += blocks * block_entry_size + mcount * mlen

    if off + dirsize > len(d):
        raise ValueError(f"Directory Index outside TOC: {path.name}")

    guid = "".join(f"{x:08X}" for x in struct.unpack_from("<4I", d, 0x40))

    return {
        "label": label,
        "guid": guid,
        "name": filename,
        "path": str(path),
        "first": d[off:off+16],
    }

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

targets = [
    load_target(*item)
    for item in TARGET_PATHS
]

print("========== TARGETS ==========")

for t in targets:
    print(f'{t["label"]} | {t["guid"]} | {t["name"]}')

matched = {}

for t in targets:
    existing = keychain_read(t["guid"])
    if existing and valid_key(existing, t):
        matched[t["guid"]] = {
            "target": t,
            "key": existing,
            "offset": -1,
            "source": "existing-keychain",
        }
        print("Already available:", t["label"], t["guid"])

report_text = REPORT.read_text(errors="replace")
offsets = [
    int(x) for x in re.findall(
        r"\|\s*aligned-memory\s*\|\s*(\d+)\s*\|",
        report_text
    )
]

if not offsets:
    raise SystemExit("No previous aligned-memory offsets found.")

blocks = sorted({x // CHUNK * CHUNK for x in offsets})
dump_size = CORE.stat().st_size

if any(x >= dump_size for x in blocks):
    raise SystemExit("Previous scan offsets do not match current dump.")

print()
print("========== EXISTING DUMP ==========")
print("Bytes:", dump_size)
print("Size unchanged:", dump_size == 11733532672)
print("Previously successful memory blocks:", len(blocks))

seen = set()

def consider(key, absolute_offset, source):
    if len(key) != 32:
        return

    fp = hashlib.sha256(key).digest()

    if fp in seen:
        return

    seen.add(fp)

    for t in targets:
        guid = t["guid"]

        if guid in matched:
            continue

        if valid_key(key, t):
            saved = keychain_write(guid, key)

            matched[guid] = {
                "target": t,
                "key": key,
                "offset": absolute_offset,
                "source": source,
                "saved": saved,
            }

            fingerprint = hashlib.sha256(key).hexdigest()[:16]

            print(
                "\nMATCH:",
                t["label"],
                "| GUID:", guid,
                "| offset:", absolute_offset,
                "| source:", source,
                "| fingerprint:", fingerprint,
                "| Keychain:", "OK" if saved else "ERROR",
                flush=True
            )

for block_start in blocks:
    length = min(CHUNK, dump_size - block_start)

    print()
    print("========== SCANNING MEMORY BLOCK ==========")
    print("Start:", block_start)
    print("Length:", length)

    with open(CORE, "rb") as f:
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
        a = np.frombuffer(buf, dtype=np.uint8, count=rows * 8).reshape(rows, 8)
        good = (a != 0).sum(axis=1) >= 7
        m = rows - 3
        ok = good[:m] & good[1:m+1] & good[2:m+2] & good[3:m+3]

        for i in np.flatnonzero(ok):
            pos = int(i) * 8
            if pos >= length:
                break
            consider(buf[pos:pos+32], block_start + pos, "aligned-memory")

    print("Matches so far:", len(matched), "/", len(targets))

    if len(matched) == len(targets):
        break

out = [
    "SILVER PALACE LATEST MAP KEY PROBE",
    f"Dump size: {dump_size}",
    f"Memory blocks checked: {len(blocks)}",
    f"Matched GUIDs: {len(matched)}/{len(targets)}",
    "",
]

for t in targets:
    item = matched.get(t["guid"])

    if item:
        fp = hashlib.sha256(item["key"]).hexdigest()[:16]
        out.append(
            f'{t["label"]} | {t["guid"]} | FOUND | '
            f'{item["offset"]} | {item["source"]} | '
            f'sha256:{fp} | keychain:{item.get("saved", True)}'
        )
    else:
        out.append(f'{t["label"]} | {t["guid"]} | NOT FOUND IN TESTED BLOCKS')

OUT.write_text("\n".join(out) + "\n", encoding="utf-8")

print()
print("========== SUMMARY ==========")
print(f"Matched GUIDs: {len(matched)}/{len(targets)}")
print("Report:", OUT)
print("Dump retained:", CORE)
