import os
import hashlib
import datetime
import pathlib
import collections

import idaapi
import ida_bytes
import ida_funcs
import ida_segment
import idautils
import idc

EXPECTED_SHA256 = "978739a2a278519231263e78320b4c9e70a69badddc076209b7ad227b019119b"
EXPECTED_IMAGEBASE = 0x100000000

TERMS = [
    "SPMapSystem",
    "QueryTagsData",
    "QueryMapMiniGridTagsData",
    "SetTagToGrid",
    "SetTagToMapMiniGrid",
    "SPMapGrid",
    "SPMapMiniGrid",
    "SPMapCell",
    "TagUID",
    "CollectionObject",
    "VitalCollection",
    "MapTag",
    "ShowInBigMap",
    "MiniMap",
    "BigMap",
    "MapIconID",
    "TagType",
]

def emit(lines, value=""):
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

def main():
    lines = []
    emit(lines, "SILVER PALACE IDA MAP STATIC RECON")
    emit(lines, "MODE=READ_ONLY")
    emit(lines, "TIMESTAMP=" + datetime.datetime.now().astimezone().isoformat())

    input_path = get_input_path()
    emit(lines, "IDA_INPUT_PATH=" + str(input_path))
    emit(lines, "IDA_IMAGEBASE=" + hex(idaapi.get_imagebase()))
    emit(lines, "EXPECTED_IMAGEBASE=" + hex(EXPECTED_IMAGEBASE))

    if not input_path or not os.path.isfile(input_path):
        emit(lines, "RUN_STATUS=ABORT_INPUT_FILE_NOT_FOUND")
        print("\n".join(lines))
        return

    actual_hash = sha256_file(input_path)
    emit(lines, "IDA_INPUT_SHA256=" + actual_hash)
    emit(lines, "EXPECTED_SHA256=" + EXPECTED_SHA256)
    hash_match = actual_hash.lower() == EXPECTED_SHA256.lower()
    emit(lines, "IDA_INPUT_HASH_MATCH=" + str(hash_match))

    if not hash_match:
        emit(lines, "RUN_STATUS=ABORT_WRONG_BINARY")
        report_dir = pathlib.Path.home() / "SilverPalaceMapInventory" / "ida_map_recon"
        report_dir.mkdir(parents=True, exist_ok=True)
        report = report_dir / ("IDA_MapStaticRecon_" + datetime.datetime.now().strftime("%Y%m%d_%H%M%S") + ".txt")
        report.write_text("\n".join(lines) + "\n", encoding="utf-8")
        print("\n".join(lines))
        print("LOCAL_REPORT=" + str(report))
        return

    emit(lines, "IMAGEBASE_MATCH=" + str(idaapi.get_imagebase() == EXPECTED_IMAGEBASE))
    emit(lines)

    emit(lines, "=== SEGMENTS ===")
    for ea in idautils.Segments():
        seg = ida_segment.getseg(ea)
        if not seg:
            continue
        perms = ""
        perms += "R" if seg.perm & ida_segment.SEGPERM_READ else "-"
        perms += "W" if seg.perm & ida_segment.SEGPERM_WRITE else "-"
        perms += "X" if seg.perm & ida_segment.SEGPERM_EXEC else "-"
        emit(lines, f"SEGMENT {idc.get_segm_name(ea)} START={hex(seg.start_ea)} END={hex(seg.end_ea)} PERM={perms}")

    lowered_terms = [x.lower() for x in TERMS]

    emit(lines)
    emit(lines, "=== IDA NAME MATCHES ===")
    name_hits = []
    for ea, name in idautils.Names():
        low = name.lower()
        matched = [TERMS[i] for i, term in enumerate(lowered_terms) if term in low]
        if matched:
            name_hits.append((ea, name, matched))

    emit(lines, "NAME_MATCH_COUNT=" + str(len(name_hits)))
    for ea, name, matched in name_hits[:300]:
        emit(lines, f"NAME EA={hex(ea)} NAME={name} MATCH={','.join(matched)}")

    emit(lines)
    emit(lines, "=== STRING MATCHES ===")

    string_hits = []
    string_errors = 0
    try:
        string_list = idautils.Strings()
        string_list.setup()
        for item in string_list:
            try:
                value = str(item)
                low = value.lower()
                matched = [TERMS[i] for i, term in enumerate(lowered_terms) if term in low]
                if matched:
                    string_hits.append((int(item.ea), value, matched))
            except Exception:
                string_errors += 1
    except Exception as e:
        emit(lines, "STRING_ENUMERATION_ERROR=" + repr(e))

    emit(lines, "STRING_MATCH_COUNT=" + str(len(string_hits)))
    emit(lines, "STRING_ENUMERATION_ERRORS=" + str(string_errors))

    string_hits.sort(key=lambda x: x[0])
    selected_strings = string_hits[:250]

    for ea, value, matched in selected_strings:
        safe_value = value.replace("\n", "\\n").replace("\r", "\\r")
        emit(lines, f"STRING EA={hex(ea)} MATCH={','.join(matched)} VALUE={safe_value[:500]}")

    emit(lines)
    emit(lines, "=== STRING XREFS AND CALLER CONTEXT ===")

    xref_count = 0
    function_context_count = 0
    seen_contexts = set()

    for string_ea, value, matched in selected_strings:
        refs = list(idautils.XrefsTo(string_ea, 0))
        if not refs:
            continue

        safe_value = value.replace("\n", "\\n").replace("\r", "\\r")
        emit(lines, f"STRING_XREF_TARGET EA={hex(string_ea)} VALUE={safe_value[:240]} REF_COUNT={len(refs)}")

        for xr in refs[:24]:
            xref_count += 1
            frm = int(xr.frm)
            func = ida_funcs.get_func(frm)
            func_start = func.start_ea if func else None
            func_name = idc.get_func_name(func_start) if func else ""

            emit(lines, f"  XREF FROM={hex(frm)} TYPE={xr.type} FUNC_START={hex(func_start) if func_start is not None else 'NONE'} FUNC={func_name}")

            if not func or func.start_ea in seen_contexts:
                continue

            seen_contexts.add(func.start_ea)
            function_context_count += 1

            context = [frm]
            p = frm
            for _ in range(4):
                p = idc.prev_head(p, func.start_ea)
                if p == idc.BADADDR or p >= context[0]:
                    break
                context.insert(0, p)

            p = frm
            for _ in range(7):
                p = idc.next_head(p, func.end_ea)
                if p == idc.BADADDR or p <= context[-1]:
                    break
                context.append(p)

            for ea in context:
                disasm = idc.generate_disasm_line(ea, 0) or ""
                marker = ">>" if ea == frm else "  "
                emit(lines, f"    {marker} {hex(ea)} {disasm}")

    emit(lines, "TOTAL_XREFS_PRINTED=" + str(xref_count))
    emit(lines, "UNIQUE_CALLER_FUNCTIONS=" + str(function_context_count))

    emit(lines)
    emit(lines, "=== NAMED FUNCTIONS MATCHING MAP TERMS ===")
    func_hits = []
    for ea in idautils.Functions():
        name = idc.get_func_name(ea) or ""
        low = name.lower()
        matched = [TERMS[i] for i, term in enumerate(lowered_terms) if term.lower() in low]
        if matched:
            f = ida_funcs.get_func(ea)
            end = f.end_ea if f else idc.BADADDR
            func_hits.append((ea, end, name, matched))

    emit(lines, "FUNCTION_MATCH_COUNT=" + str(len(func_hits)))
    for start, end, name, matched in func_hits[:300]:
        emit(lines, f"FUNCTION START={hex(start)} END={hex(end) if end != idc.BADADDR else 'UNKNOWN'} NAME={name} MATCH={','.join(matched)}")

    emit(lines)
    emit(lines, "IDA_DATABASE_MODIFIED=False")
    emit(lines, "GAME_MEMORY_MODIFIED=False")
    emit(lines, "RESULT=IDA_MAP_STATIC_RECON_COMPLETE")
    emit(lines, "RUN_STATUS=PASS")

    report_dir = pathlib.Path.home() / "SilverPalaceMapInventory" / "ida_map_recon"
    report_dir.mkdir(parents=True, exist_ok=True)
    run_id = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
    report = report_dir / ("IDA_MapStaticRecon_" + run_id + ".txt")
    report.write_text("\n".join(lines) + "\n", encoding="utf-8")

    print("\n".join(lines))
    print("LOCAL_REPORT=" + str(report))

main()
