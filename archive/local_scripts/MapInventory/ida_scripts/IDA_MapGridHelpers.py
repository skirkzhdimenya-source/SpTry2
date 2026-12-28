import os
import hashlib
import pathlib
import datetime

import idaapi
import ida_funcs
import ida_hexrays
import idautils
import idc

EXPECTED_SHA256 = "978739a2a278519231263e78320b4c9e70a69badddc076209b7ad227b019119b"
EXPECTED_IMAGEBASE = 0x100000000

TARGETS = [
    ("BigMap_QuadTree_Query", 0x1073F94D0),
    ("BigMap_SetTag_GridMethod", 0x1073F95FC),
    ("Shared_SetTag_GridStorage", 0x1073F961C),
    ("BigMap_BuildGrid", 0x1073F9B20),
    ("BigMap_QueryTagUIDs", 0x1073F9D80),
    ("BigMap_CollectCellTagUIDs", 0x1073F9E00),
    ("MiniMap_SetTag", 0x1073FA12C),
    ("MiniMap_QueryTagUIDs", 0x1073FA154),
    ("MiniMap_QueryCells", 0x1073FA174),
    ("MiniMap_RemoveTag", 0x1073FA310),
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

def main():
    lines = []
    add(lines, "SILVER PALACE MAP GRID HELPERS")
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

    found = 0
    failed = 0

    for label, ea in TARGETS:
        add(lines, "=" * 88)
        add(lines, "TARGET_LABEL=" + label)
        add(lines, "REQUESTED_EA=" + hex(ea))

        func = ida_funcs.get_func(ea)
        if not func:
            add(lines, "STATUS=NO_FUNCTION_BOUNDARY")
            failed += 1
            continue

        found += 1
        start = func.start_ea
        end = func.end_ea
        name = idc.get_func_name(start) or ""

        add(lines, "STATUS=FOUND")
        add(lines, "FUNCTION_NAME=" + name)
        add(lines, "FUNC_START=" + hex(start))
        add(lines, "FUNC_END=" + hex(end))
        add(lines, "FUNC_SIZE=" + str(end - start))

        callers = []
        seen = set()
        for ref in idautils.CodeRefsTo(start, 0):
            caller_func = ida_funcs.get_func(ref)
            caller_start = caller_func.start_ea if caller_func else None
            caller_name = idc.get_func_name(caller_start) if caller_start is not None else ""
            key = (ref, caller_start)
            if key not in seen:
                seen.add(key)
                callers.append((ref, caller_start, caller_name))

        add(lines, "CALLER_COUNT=" + str(len(callers)))
        for ref, caller_start, caller_name in callers[:100]:
            add(lines, "CALLER REF=" + hex(ref) +
                " FUNC_START=" + (hex(caller_start) if caller_start is not None else "NONE") +
                " NAME=" + caller_name)

        refs = []
        seen = set()
        for insn in idautils.FuncItems(start):
            for target in idautils.CodeRefsFrom(insn, 0):
                target_func = ida_funcs.get_func(target)
                target_start = target_func.start_ea if target_func else target
                key = (insn, target_start)
                if key in seen or target_start == start:
                    continue
                seen.add(key)
                refs.append((insn, target, target_start,
                             idc.get_func_name(target_start) or ""))

        add(lines, "OUTGOING_CODE_REFERENCE_COUNT=" + str(len(refs)))
        for insn, target, target_start, target_name in refs[:120]:
            add(lines, "CALL AT=" + hex(insn) +
                " TARGET=" + hex(target) +
                " TARGET_FUNC=" + hex(target_start) +
                " NAME=" + target_name)

        add(lines, "PSEUDOCODE_BEGIN")
        try:
            if ida_hexrays.init_hexrays_plugin():
                pseudocode = ida_hexrays.decompile(start)
                if pseudocode:
                    source_lines = str(pseudocode).splitlines()
                    add(lines, "\n".join(source_lines[:500]))
                    if len(source_lines) > 500:
                        add(lines, "PSEUDOCODE_TRUNCATED=True")
                else:
                    add(lines, "DECOMPILER_RETURNED_NONE")
            else:
                add(lines, "HEX_RAYS_NOT_AVAILABLE")
        except Exception as e:
            add(lines, "DECOMPILE_ERROR=" + repr(e))
        add(lines, "PSEUDOCODE_END")

        add(lines, "DISASSEMBLY_BEGIN")
        count = 0
        for insn in idautils.FuncItems(start):
            disasm = idc.generate_disasm_line(insn, 0) or ""
            add(lines, hex(insn) + " " + disasm)
            count += 1
            if count >= 220:
                add(lines, "DISASSEMBLY_TRUNCATED=True")
                break
        add(lines, "DISASSEMBLY_INSTRUCTIONS_PRINTED=" + str(count))
        add(lines, "DISASSEMBLY_END")
        add(lines)

    add(lines, "TARGETS_EXPECTED=" + str(len(TARGETS)))
    add(lines, "TARGETS_FOUND=" + str(found))
    add(lines, "TARGETS_WITHOUT_FUNCTION=" + str(failed))
    add(lines, "IDA_DATABASE_MODIFIED=False")
    add(lines, "GAME_MEMORY_MODIFIED=False")
    add(lines, "RESULT=MAP_GRID_HELPERS_EXTRACTED")
    add(lines, "RUN_STATUS=PASS")

    report_dir = pathlib.Path.home() / "SilverPalaceMapInventory" / "ida_map_recon"
    report_dir.mkdir(parents=True, exist_ok=True)
    run_id = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
    report = report_dir / ("IDA_MapGridHelpers_" + run_id + ".txt")
    report.write_text("\n".join(lines) + "\n", encoding="utf-8")

    print("\n".join(lines))
    print("LOCAL_REPORT=" + str(report))

main()
