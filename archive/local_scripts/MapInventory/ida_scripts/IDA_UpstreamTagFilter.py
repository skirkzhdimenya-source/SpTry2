import os
import hashlib
import pathlib
import datetime

import idaapi
import ida_bytes
import ida_funcs
import ida_hexrays
import ida_segment
import idautils
import idc

EXPECTED_SHA256 = "978739a2a278519231263e78320b4c9e70a69badddc076209b7ad227b019119b"
EXPECTED_IMAGEBASE = 0x100000000

TARGET_EAS = [
    ("Shared_CellCoordinateGeneration", 0x1073F99A8),
    ("BigMap_QuadTreeBuild", 0x1073F8E0C),
]

TARGET_NAMES = [
    "SPLEInstanceManager::execInitMiniMapRange",
    "SPLEInstanceManager::execRegisterMiniMapSystem",
    "SPLEInstanceManager::execUnregisterMiniMapSystem",
    "SPLEInstanceManager::execUpdateMiniMapStateStage",
]

ANCHORS = [
    "ESPLESystemType::CollectionObjectEditMode",
    "bShowInMiniMap",
    "RegisterMiniMapSystem",
    "UpdateMiniMapStateStage",
    "SPMapSystem.cpp",
]

SEARCH_TERMS = [
    "CollectionObject",
    "WorldCollect",
    "VitalCollection",
    "BW_CO",
    "MapTag",
    "ShowIn",
    "MiniMap",
    "BigMap",
    "Notify",
    "SetTag",
    "RegisterSystem",
    "MapIcon",
    "IconID",
    "TagType",
    "SPLE",
]

def add(lines, value=""):
    lines.append(str(value))

def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()

def get_input_path():
    try:
        import ida_nalt
        return ida_nalt.get_input_file_path()
    except Exception:
        return idaapi.get_input_file_path()

def segment_name(ea):
    seg = ida_segment.getseg(ea)
    return idc.get_segm_name(ea) if seg else "NO_SEGMENT"

def dump_function(lines, label, ea):
    add(lines, "=" * 88)
    add(lines, "TARGET=" + label)
    add(lines, "REQUESTED_EA=" + hex(ea))

    func = ida_funcs.get_func(ea)
    if not func:
        add(lines, "STATUS=NO_FUNCTION_BOUNDARY")
        return

    start = func.start_ea
    end = func.end_ea
    add(lines, "STATUS=FOUND")
    add(lines, "FUNCTION_NAME=" + (idc.get_func_name(start) or ""))
    add(lines, "FUNC_START=" + hex(start))
    add(lines, "FUNC_END=" + hex(end))
    add(lines, "FUNC_SIZE=" + str(end - start))

    callers = []
    seen = set()
    for ref in idautils.CodeRefsTo(start, 0):
        caller = ida_funcs.get_func(ref)
        caller_start = caller.start_ea if caller else None
        caller_name = idc.get_func_name(caller_start) if caller_start is not None else ""
        key = (ref, caller_start)
        if key not in seen:
            seen.add(key)
            callers.append((ref, caller_start, caller_name))

    add(lines, "CALLER_COUNT=" + str(len(callers)))
    for ref, caller_start, caller_name in callers[:80]:
        add(lines, "CALLER REF=" + hex(ref) +
            " FUNC_START=" + (hex(caller_start) if caller_start is not None else "NONE") +
            " NAME=" + caller_name)

    calls = []
    seen = set()
    for insn in idautils.FuncItems(start):
        for target in idautils.CodeRefsFrom(insn, 0):
            target_func = ida_funcs.get_func(target)
            target_start = target_func.start_ea if target_func else target
            key = (insn, target_start)
            if key not in seen or target_start == start:
                if key not in seen and target_start != start:
                    seen.add(key)
                    calls.append((insn, target, target_start, idc.get_func_name(target_start) or ""))

    add(lines, "OUTGOING_CALL_COUNT=" + str(len(calls)))
    for insn, target, target_start, target_name in calls[:100]:
        add(lines, "CALL AT=" + hex(insn) +
            " TARGET=" + hex(target) +
            " TARGET_FUNC=" + hex(target_start) +
            " NAME=" + target_name)

    add(lines, "PSEUDOCODE_BEGIN")
    try:
        pseudocode = ida_hexrays.decompile(start) if ida_hexrays.init_hexrays_plugin() else None
        if pseudocode:
            source_lines = str(pseudocode).splitlines()
            add(lines, "\n".join(source_lines[:420]))
            if len(source_lines) > 420:
                add(lines, "PSEUDOCODE_TRUNCATED=True")
        else:
            add(lines, "DECOMPILER_RETURNED_NONE")
    except Exception as e:
        add(lines, "DECOMPILE_ERROR=" + repr(e))
    add(lines, "PSEUDOCODE_END")

def dump_data_neighborhood(lines, ref_ea):
    add(lines, "DATA_NEIGHBORHOOD XREF=" + hex(ref_ea))
    start = max(0, ref_ea - 0x40)
    end = ref_ea + 0x48
    start &= ~7

    for ea in range(start, end, 8):
        if not ida_bytes.is_loaded(ea):
            continue
        value = ida_bytes.get_qword(ea)
        target = ""
        if value and ida_bytes.is_loaded(value):
            target = " TARGET_SEG=" + segment_name(value)
            target += " TARGET_NAME=" + (idc.get_name(value) or "")
        marker = " <XREF>" if ea == ref_ea else ""
        add(lines, f"  {hex(ea)} QWORD={hex(value)}{target}{marker}")

def main():
    lines = []
    add(lines, "SILVER PALACE UPSTREAM MAP TAG FILTER RECON")
    add(lines, "MODE=READ_ONLY")
    add(lines, "TIMESTAMP=" + datetime.datetime.now().astimezone().isoformat())

    input_path = get_input_path()
    imagebase = idaapi.get_imagebase()

    add(lines, "IDA_INPUT_PATH=" + str(input_path))
    add(lines, "IDA_IMAGEBASE=" + hex(imagebase))

    if not input_path or not os.path.isfile(input_path):
        add(lines, "RUN_STATUS=ABORT_INPUT_FILE_NOT_FOUND")
        print("\n".join(lines))
        return

    actual_hash = sha256_file(input_path)
    add(lines, "IDA_INPUT_SHA256=" + actual_hash)
    add(lines, "EXPECTED_SHA256=" + EXPECTED_SHA256)

    if actual_hash.lower() != EXPECTED_SHA256.lower():
        add(lines, "RUN_STATUS=ABORT_WRONG_BINARY")
        print("\n".join(lines))
        return

    if imagebase != EXPECTED_IMAGEBASE:
        add(lines, "RUN_STATUS=ABORT_WRONG_IMAGEBASE")
        print("\n".join(lines))
        return

    add(lines, "BINARY_IDENTITY_MATCH=True")
    add(lines, "HEX_RAYS_AVAILABLE=" + str(ida_hexrays.init_hexrays_plugin()))
    add(lines)

    for label, ea in TARGET_EAS:
        dump_function(lines, label, ea)

    names = {name: ea for ea, name in idautils.Names()}

    add(lines)
    add(lines, "=== SPLE REFLECTED ENTRYPOINTS ===")
    for name in TARGET_NAMES:
        ea = names.get(name)
        if ea is None:
            add(lines, "NOT_FOUND=" + name)
        else:
            dump_function(lines, name, ea)

    add(lines)
    add(lines, "=== STRING SEARCH ===")

    matched_strings = []
    try:
        strings = idautils.Strings()
        strings.setup()
        for item in strings:
            try:
                value = str(item)
                low = value.lower()
                matched = [term for term in SEARCH_TERMS if term.lower() in low]
                if matched:
                    matched_strings.append((int(item.ea), value, matched))
            except Exception:
                pass
    except Exception as e:
        add(lines, "STRING_ENUMERATION_ERROR=" + repr(e))

    add(lines, "MATCHED_STRING_COUNT=" + str(len(matched_strings)))
    for ea, value, matched in matched_strings[:400]:
        safe = value.replace("\n", "\\n").replace("\r", "\\r")
        add(lines, f"STRING EA={hex(ea)} TERMS={','.join(matched)} VALUE={safe[:360]}")

    add(lines)
    add(lines, "=== ANCHOR XREFS AND DATA CONTEXT ===")

    anchor_hits = []
    for ea, value, matched in matched_strings:
        if any(anchor.lower() in value.lower() for anchor in ANCHORS):
            anchor_hits.append((ea, value))

    add(lines, "ANCHOR_HIT_COUNT=" + str(len(anchor_hits)))

    seen_functions = set()
    for string_ea, value in anchor_hits:
        safe = value.replace("\n", "\\n").replace("\r", "\\r")
        refs = list(idautils.XrefsTo(string_ea, 0))
        add(lines, f"ANCHOR EA={hex(string_ea)} VALUE={safe[:360]} XREF_COUNT={len(refs)}")

        for xr in refs[:30]:
            frm = int(xr.frm)
            func = ida_funcs.get_func(frm)
            func_start = func.start_ea if func else None
            func_name = idc.get_func_name(func_start) if func_start is not None else ""
            add(lines, "  XREF FROM=" + hex(frm) +
                " SEGMENT=" + segment_name(frm) +
                " FUNC_START=" + (hex(func_start) if func_start is not None else "NONE") +
                " FUNC=" + func_name)

            if func and func_start not in seen_functions:
                seen_functions.add(func_start)
                dump_function(lines, "ANCHOR_CALLER_" + func_name, func_start)
            elif not func:
                dump_data_neighborhood(lines, frm)

    add(lines)
    add(lines, "=== NAME SEARCH ===")

    name_hits = []
    name_terms = [
        "Collection", "WorldCollect", "BW_CO", "MapTag",
        "MapSystem", "Notify", "BigMap", "MiniMap",
        "TagData", "TagNotify", "CollectObj"
    ]

    for ea, name in idautils.Names():
        matched = [term for term in name_terms if term.lower() in name.lower()]
        if matched:
            name_hits.append((ea, name, matched))

    add(lines, "MATCHED_NAME_COUNT=" + str(len(name_hits)))
    for ea, name, matched in name_hits[:500]:
        add(lines, f"NAME EA={hex(ea)} TERMS={','.join(matched)} NAME={name}")

    add(lines)
    add(lines, "IDA_DATABASE_MODIFIED=False")
    add(lines, "GAME_MEMORY_MODIFIED=False")
    add(lines, "RESULT=UPSTREAM_MAP_TAG_FILTER_RECON")
    add(lines, "RUN_STATUS=PASS")

    report_dir = pathlib.Path.home() / "SilverPalaceMapInventory" / "ida_map_recon"
    report_dir.mkdir(parents=True, exist_ok=True)
    run_id = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
    report = report_dir / ("IDA_UpstreamTagFilter_" + run_id + ".txt")
    report.write_text("\n".join(lines) + "\n", encoding="utf-8")

    print("\n".join(lines[:40]))
    print("REPORT_LINES=" + str(len(lines)))
    print("LOCAL_REPORT=" + str(report))

main()
