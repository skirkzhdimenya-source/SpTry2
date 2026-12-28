from pathlib import Path
from multiprocessing import get_context
from Crypto.Cipher import AES
import numpy as np
import struct
import subprocess
import hashlib
import getpass
import re
import os
import sys
import time

PAKS = Path.home() / "Library/Containers/com.elementagames.silverpalace.apple/Data/Documents/SilverPalace/PersistentDownloadDir/Paks/Normal-1.0.0.1-005"
CORE = Path(sys.argv[1])
CHUNK = 64 * 1024 * 1024
USER = getpass.getuser()
BASE_SERVICE = "SilverPalace-IoStore-AES256"

HEX = re.compile(rb"(?<![0-9A-Fa-f])[0-9A-Fa-f]{64}(?![0-9A-Fa-f])")
B64 = re.compile(rb"(?<![A-Za-z0-9+/])[A-Za-z0-9+/]{43}=(?![A-Za-z0-9+/=])")

TARGETS = []
G_TARGETS = []
G_CORE = None
KNOWN_FP = None

def keychain_read(service):
    p = subprocess.run(
        ["security", "find-generic-password", "-a", USER, "-s", service, "-w"],
        capture_output=True, text=True
    )
    if p.returncode:
        return None
    value = p.stdout.strip().removeprefix("0x")
    if not re.fullmatch(r"[0-9a-fA-F]{64}", value):
        return None
    return bytes.fromhex(value)

def keychain_write(guid, key):
    service = "SilverPalace-IoStore-" + guid
    p = subprocess.run(
        ["security", "add-generic-password", "-U", "-a", USER, "-s", service, "-w", key.hex()],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.PIPE,
        text=True
    )
    return p.returncode == 0

def guid_string(data):
    parts = struct.unpack_from("<4I", data, 0x40)
    return "".join(f"{x:08X}" for x in parts)

def load_targets():
    targets = {}
    for path in sorted(PAKS.rglob("*.utoc")):
        try:
            d = path.read_bytes()
            if len(d) < 144 or d[16] != 7:
                continue

            hsize, entries, blocks, block_entry_size, mcount, mlen, block_size, dirsize, partitions = struct.unpack_from("<9I", d, 20)
            flags = d[80]

            if hsize != 144 or (flags & 0x0A) != 0x0A or (flags & 0x04):
                continue
            if block_entry_size != 12 or dirsize < 16 or dirsize % 16:
                continue

            seeds = struct.unpack_from("<I", d, 84)[0]
            nohash = struct.unpack_from("<I", d, 96)[0]

            off = hsize + entries * 12 + entries * 10
            off += seeds * 4 + nohash * 4
            off += blocks * block_entry_size + mcount * mlen

            if off + dirsize > len(d):
                continue

            guid = guid_string(d)
            item = {
                "guid": guid,
                "name": path.name,
                "path": str(path),
                "first": d[off:off+16],
                "offset": off
            }
            if guid not in targets:
                targets[guid] = item
        except (OSError, ValueError, struct.error):
            continue
    return list(targets.values())

def valid_key(key, target):
    try:
        p = AES.new(key, AES.MODE_ECB).decrypt(target["first"])
        n = struct.unpack_from("<i", p)[0]
        if not 3 <= n <= 2048:
            return False
        prefix = p[4:7]
        if prefix not in (b"../", b"..\\", b"/"):
            return False
        sample = p[4:16].split(b"\0", 1)[0]
        return len(sample) >= 3 and all(32 <= x < 127 for x in sample)
    except Exception:
        return False

def init_worker(core, targets, known_fp):
    global G_CORE, G_TARGETS, KNOWN_FP
    G_CORE = core
    G_TARGETS = targets
    KNOWN_FP = known_fp

def scan_task(task):
    start, length = task
    with open(G_CORE, "rb") as f:
        f.seek(start)
        buf = f.read(length + 96)

    found = {}
    seen = set()

    def consider(key, offset, source):
        if len(key) != 32:
            return
        fp = hashlib.sha256(key).digest()
        if fp in seen or (KNOWN_FP is not None and fp == KNOWN_FP):
            return
        seen.add(fp)

        for t in G_TARGETS:
            if t["guid"] in found:
                continue
            if valid_key(key, t):
                found[t["guid"]] = {
                    "key": key,
                    "offset": start + offset,
                    "source": source,
                    "name": t["name"]
                }

    for m in HEX.finditer(buf):
        if m.start() >= length:
            break
        consider(bytes.fromhex(m.group().decode()), m.start(), "hex")

    for m in B64.finditer(buf):
        if m.start() >= length:
            break
        try:
            key = __import__("base64").b64decode(m.group())
            if len(key) == 32:
                consider(key, m.start(), "base64")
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
            consider(buf[pos:pos+32], pos, "aligned-memory")

    return found

def main():
    if not PAKS.is_dir():
        raise SystemExit("Каталог Paks не найден: " + str(PAKS))
    if not CORE.is_file():
        raise SystemExit("Дамп не найден: " + str(CORE))

    all_targets = load_targets()
    if not all_targets:
        raise SystemExit("Не найдено подходящих encrypted/indexed UTOC v7.")

    print("Encrypted UTOC targets:", len(all_targets))
    for t in all_targets:
        print(t["guid"], "|", t["name"])

    known = keychain_read(BASE_SERVICE)
    known_fp = hashlib.sha256(known).digest() if known else None
    matched = {}

    if known:
        print("\nПроверяю уже сохранённый ключ...")
        for t in all_targets:
            if valid_key(known, t):
                matched[t["guid"]] = {"key": known, "name": t["name"], "offset": -1, "source": "existing-keychain"}
                keychain_write(t["guid"], known)
                print("Уже известный ключ подходит:", t["guid"], "|", t["name"])

    unresolved = [t for t in all_targets if t["guid"] not in matched]

    if not unresolved:
        print("\nВсе найденные TOC уже покрыты известным ключом.")
        return

    size = CORE.stat().st_size
    tasks = [(s, min(CHUNK, size-s)) for s in range(0, size, CHUNK)]
    workers = min(6, os.cpu_count() or 2)
    started = time.time()

    print("\nДамп:", f"{size:,}", "bytes")
    print("Осталось проверить GUID:", len(unresolved))
    print("Потоков:", workers)
    print("Начинаю сканирование...")

    ctx = get_context("spawn")
    with ctx.Pool(workers, initializer=init_worker, initargs=(str(CORE), unresolved, known_fp)) as pool:
        for i, result in enumerate(pool.imap_unordered(scan_task, tasks), 1):
            for guid, item in result.items():
                if guid in matched:
                    continue
                matched[guid] = item
                saved = keychain_write(guid, item["key"])
                fp = hashlib.sha256(item["key"]).hexdigest()[:16]
                print(
                    "\nНАЙДЕН КЛЮЧ ДЛЯ GUID:", guid,
                    "| TOC:", item["name"],
                    "| offset:", item["offset"],
                    "| fingerprint:", fp,
                    "| Keychain:", "OK" if saved else "ERROR",
                    flush=True
                )
            print(f"{i}/{len(tasks)} chunks | найдено GUID: {len(matched)}/{len(all_targets)} | {int(time.time()-started)} сек", flush=True)

    report = []
    report.append("MULTI-KEY SCAN")
    report.append(f"Dump size: {size}")
    report.append(f"TOC targets: {len(all_targets)}")
    report.append(f"Matched GUIDs: {len(matched)}")
    report.append("")
    for guid, item in sorted(matched.items()):
        fp = hashlib.sha256(item["key"]).hexdigest()[:16]
        report.append(f"{guid} | {item['name']} | {item['source']} | {item['offset']} | sha256:{fp}")

    report_path = Path("/tmp/SilverPalace_MultiKeyScan.txt")
    report_path.write_text("\n".join(report) + "\n", encoding="utf-8")

    print("\n========== SUMMARY ==========")
    print(f"Matched GUIDs: {len(matched)}/{len(all_targets)}")
    print("Report:", report_path)
    print("Dump retained:", CORE)

    if len(matched) < len(all_targets):
        print("Некоторые ключи не найдены в этом snapshot. Возможно, соответствующие ресурсы ещё не загружались в игру.")

if __name__ == "__main__":
    main()
