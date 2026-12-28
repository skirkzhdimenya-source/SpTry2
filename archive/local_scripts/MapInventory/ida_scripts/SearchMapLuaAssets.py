import os
import pathlib
import datetime

HOME = pathlib.Path.home()
INVENTORY = HOME / "SilverPalaceMapInventory"
GAME_DOCS = HOME / "Library/Containers/io.playcover.PlayCover/Applications/com.elementagames.silverpalace.apple.app/Data/Documents/SilverPalace"

ROOTS = [INVENTORY, GAME_DOCS]

EXCLUDED_DIRS = {
    ".git", "ida_scripts", "ida_map_recon", "sdk_map_search",
    "macho_identity", "__pycache__", ".cache", "bin", "obj"
}

EXTENSIONS = {
    ".lua", ".txt", ".json", ".jsonl", ".csv",
    ".xml", ".ini", ".md", ".cfg", ".bytes"
}

TERMS = [
    "s_BW_CO_CollectionUISystem",
    "BW_CO_CollectionUISystem",
    "GetMiniMapTagData",
    "OnSetMapTagNotify",
    "RegisterSystemSetTagNotify",
    "ShowInBigMap",
    "CollectionObjectEditMode",
    "BuildBigMapSystemData",
    "HandleAllQueueTag",
    "SetTagNotifyMap",
    "C_MapTagTable",
    "P_WorldCollectObjTable",
    "C_CollectionObjectIconInfo",
    "VitalCollection",
    "MapIconID",
]

MAX_FILE_SIZE = 12 * 1024 * 1024
MAX_TOTAL_BYTES = 500 * 1024 * 1024
MAX_FILES = 50000
MAX_EXCERPTS_PER_FILE = 12
MAX_EXCERPT_LENGTH = 260

lines = []

def add(value=""):
    lines.append(str(value))

def excerpt(text, position, term):
    start = max(0, position - 100)
    end = min(len(text), position + len(term) + 160)
    value = text[start:end].replace("\n", "\\n").replace("\r", "\\r").replace("\t", " ")
    if len(value) > MAX_EXCERPT_LENGTH:
        value = value[:MAX_EXCERPT_LENGTH] + "..."
    return value

add("SILVER PALACE MAP LUA / ASSET TEXT SEARCH")
add("MODE=READ_ONLY")
add("TIMESTAMP=" + datetime.datetime.now().astimezone().isoformat())
add("SEARCH_TERMS=" + ";".join(TERMS))
add()

total_files = 0
total_bytes = 0
skipped_large = 0
skipped_binary = 0
read_errors = 0
matched_files = 0
root_results = []

for root in ROOTS:
    add("ROOT=" + str(root))
    if not root.is_dir():
        add("ROOT_STATUS=NOT_FOUND")
        add()
        continue

    root_files = 0
    root_matches = []

    for current, dirs, filenames in os.walk(root):
        dirs[:] = sorted(d for d in dirs if d not in EXCLUDED_DIRS)

        for filename in filenames:
            path = pathlib.Path(current) / filename

            if path.suffix.lower() not in EXTENSIONS:
                continue

            total_files += 1
            root_files += 1

            if total_files > MAX_FILES or total_bytes >= MAX_TOTAL_BYTES:
                add("SCAN_LIMIT_REACHED=True")
                break

            try:
                size = path.stat().st_size
                if size == 0:
                    continue
                if size > MAX_FILE_SIZE:
                    skipped_large += 1
                    continue
                if total_bytes + size > MAX_TOTAL_BYTES:
                    add("TOTAL_BYTE_LIMIT_REACHED=True")
                    break

                data = path.read_bytes()
                total_bytes += len(data)

                if b"\x00" in data:
                    skipped_binary += 1
                    continue

                text = data.decode("utf-8", errors="replace")
                low = text.casefold()
                hits = []

                for term in TERMS:
                    term_low = term.casefold()
                    pos = 0
                    count = 0
                    while True:
                        found = low.find(term_low, pos)
                        if found < 0:
                            break
                        hits.append((found, term))
                        pos = found + len(term_low)
                        count += 1
                        if count >= MAX_EXCERPTS_PER_FILE:
                            break

                if hits:
                    hits.sort()
                    root_matches.append((path, size, hits))

            except Exception:
                read_errors += 1

        if total_files > MAX_FILES or total_bytes >= MAX_TOTAL_BYTES:
            break

    root_results.append((root, root_files, root_matches))

for root, root_files, matches in root_results:
    add()
    add("ROOT_SUMMARY=" + str(root))
    add("TEXT_FILES_VISITED=" + str(root_files))
    add("MATCHED_FILES=" + str(len(matches)))

    for path, size, hits in matches:
        matched_files += 1
        relative = str(path)
        add()
        add("FILE=" + relative)
        add("SIZE=" + str(size))
        add("HIT_COUNT=" + str(len(hits)))

        for pos, term in hits[:MAX_EXCERPTS_PER_FILE]:
            add("  TERM=" + term)
            add("  CONTEXT=" + excerpt(
                path.read_text(encoding="utf-8", errors="replace"),
                pos,
                term
            ))

add()
add("TOTAL_TEXT_FILES_VISITED=" + str(total_files))
add("TOTAL_BYTES_READ=" + str(total_bytes))
add("MATCHED_FILES_TOTAL=" + str(matched_files))
add("SKIPPED_LARGE_FILES=" + str(skipped_large))
add("SKIPPED_BINARY_FILES=" + str(skipped_binary))
add("READ_ERRORS=" + str(read_errors))
add("GAME_FILES_MODIFIED=False")
add("GAME_MEMORY_MODIFIED=False")
add("RESULT=MAP_LUA_ASSET_TEXT_SEARCH")
add("RUN_STATUS=PASS")

run_id = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
report = INVENTORY / "ida_map_recon" / ("IDA_AssetScriptSearch_" + run_id + ".txt")
report.parent.mkdir(parents=True, exist_ok=True)
report.write_text("\n".join(lines) + "\n", encoding="utf-8")

print("\n".join(lines))
print("LOCAL_REPORT=" + str(report))
