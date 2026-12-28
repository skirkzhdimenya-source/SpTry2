import struct, os, re, base64, time
import numpy as np
from multiprocessing import Pool
from Crypto.Cipher import AES

C = os.path.expanduser("~/Library/Containers/com.elementagames.silverpalace.apple/Data/Documents/SilverPalace/PersistentDownloadDir/Paks/Normal-1.0.0.1-005/pakchunk10-mapswpsp_ow_main_a_to_m-iosclient.utoc")
CORE = os.path.expanduser("~/sp.core")

d = open(C, "rb").read()
ver = d[16]
(hsize, entries, blocks, blocksz, mcount, mlen, cbs, dirsize, parts) = struct.unpack_from("<9I", d, 20)
seeds = struct.unpack_from("<I", d, 84)[0]
nohash = struct.unpack_from("<I", d, 96)[0]
off = 144 + entries * 12 + entries * 10
if ver >= 4: off += seeds * 4
if ver >= 5: off += nohash * 4
off += blocks * 12 + mcount * mlen
ENC = d[off:off + 16]

HEX = re.compile(rb"[0-9A-Fa-f]{64}")
B64 = re.compile(rb"[A-Za-z0-9+/]{43}=")

def test(k):
    pt = AES.new(k, AES.MODE_ECB).decrypt(ENC)
    n = struct.unpack("<i", pt[:4])[0]
    return 0 < n < 512 and pt[4:7] == b"../"

def scan(task):
    start, length = task
    with open(CORE, "rb") as f:
        f.seek(start)
        buf = f.read(length + 96)
    for m in HEX.finditer(buf):
        if test(bytes.fromhex(m.group(0).decode())):
            return "0x" + m.group(0).decode()
    for m in B64.finditer(buf):
        try: k = base64.b64decode(m.group(0))
        except Exception: continue
        if len(k) == 32 and test(k):
            return "0x" + k.hex() + " (base64: " + m.group(0).decode() + ")"
    rows = len(buf) // 8
    a = np.frombuffer(buf, dtype=np.uint8, count=rows * 8).reshape(rows, 8)
    good = (a != 0).sum(axis=1) >= 7
    m = rows - 3
    if m <= 0:
        return None
    ok = good[:m] & good[1:m+1] & good[2:m+2] & good[3:m+3]
    for i in np.nonzero(ok)[0]:
        if i * 8 >= length:
            break
        w = buf[i*8:i*8+32]
        if test(w):
            return "0x" + w.hex() + " (смещение в дампе " + str(start + int(i) * 8) + ")"
    return None

if __name__ == "__main__":
    print("toc version", ver, "| mod16 =", dirsize % 16)
    size = os.path.getsize(CORE)
    CH = 64 * 1024 * 1024
    tasks = [(s, min(CH, size - s)) for s in range(0, size, CH)]
    t0 = time.time()
    found = None
    with Pool() as p:
        for i, r in enumerate(p.imap_unordered(scan, tasks)):
            if r:
                found = r
                break
            print(f"{i+1}/{len(tasks)} готово, {int(time.time()-t0)} с", flush=True)
    if found:
        print("\nНАЙДЕН КЛЮЧ:", found)
    else:
        print("\nне найден")
