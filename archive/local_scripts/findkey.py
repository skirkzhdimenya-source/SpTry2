import struct, re, os, base64
from Crypto.Cipher import AES

C = os.path.expanduser("~/Library/Containers/com.elementagames.silverpalace.apple/Data/Documents/SilverPalace/PersistentDownloadDir/Paks/Normal-1.0.0.1-005/pakchunk10-mapswpsp_ow_main_a_to_m-iosclient.utoc")
B = os.path.expanduser("~/Library/Containers/io.playcover.PlayCover/Applications/com.elementagames.silverpalace.apple.app/SilverPalaceClient")

d = open(C, "rb").read()
ver = d[16]
(hsize, entries, blocks, blocksz, mcount, mlen, cbs, dirsize, parts) = struct.unpack_from("<9I", d, 20)
seeds = struct.unpack_from("<I", d, 84)[0]
nohash = struct.unpack_from("<I", d, 96)[0]
off = 144 + entries * 12 + entries * 10
if ver >= 4: off += seeds * 4
if ver >= 5: off += nohash * 4
off += blocks * 12 + mcount * mlen
enc = d[off:off + 16]
print("toc version", ver, "| dir index size", dirsize, "| mod16 =", dirsize % 16)

def test(k):
    pt = AES.new(k, AES.MODE_ECB).decrypt(enc)
    n = struct.unpack("<i", pt[:4])[0]
    return 0 < n < 512 and pt[4:7] == b"../"

b = open(B, "rb").read()
print("binary size", len(b))

print("1) ищу ключи, записанные текстом...")
for m in re.finditer(rb"(?:0x)?([0-9A-Fa-f]{64})", b):
    if test(bytes.fromhex(m.group(1).decode())):
        print("НАЙДЕН (hex): 0x" + m.group(1).decode()); raise SystemExit
for m in re.finditer(rb"[A-Za-z0-9+/]{43}=", b):
    try: k = base64.b64decode(m.group(0))
    except Exception: continue
    if len(k) == 32 and test(k):
        print("НАЙДЕН (base64):", m.group(0).decode(), "| hex: 0x" + k.hex()); raise SystemExit

print("2) перебираю сырые 32 байта (несколько минут)...")
for i in range(0, len(b) - 32, 8):
    w = b[i:i + 32]
    if w.count(0) > 4: continue
    if test(w):
        print("НАЙДЕН (raw) по смещению", i, ": 0x" + w.hex()); raise SystemExit
print("не найден")
