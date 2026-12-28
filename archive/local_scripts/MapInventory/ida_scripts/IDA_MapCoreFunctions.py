import os
import hashlib
import pathlib
import datetime

import idaapi
import ida_bytes
import ida_funcs
import ida_hexrays
import idautils
import idc

EXPECTED_SHA256 = "978739a2a278519231263e78320b4c9e70a69badddc076209b7ad227b019119b"
EXPECTED_IMAGEBASE = 0x100000000

TARGETS = [
    "USPMapSystem_QueryTagsData",
    "USPMapSystem_SetTagToGrid",
    "USPMapSystem_QueryMapMiniGridTagsData",
    "USPMapSystem_SetTagToMapMiniGrid",
    "USPMapSystem_BuildMapGrid",
    "USPMapSystem_CreateMapGrid",
    "USPMapSystem_CreateMapMiniGrid",
    "USPMapSystem_RemoveTagFromMiniGrid",
    "SPMapGrid::execQueryTagUIDs",
    "SPMapGrid::execSetTagToGrid",
    "SPMapMiniGrid::execQueryTagUIDs",
    "SPMapMiniGrid::execSetTagToGrid",
    "SPMapSystem::execBuildMapGrid",
]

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

def add(lines, value=""):
    lines.append(str(value))

def main():
    lines = []
    add(lines, "SILVER PALACE MAP CORE FUNCTIONS")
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

    name_to_ea = {}
    for ea, name in idautils.Names():
        if name in TARGETS:
            name_to_ea[name] = ea

    add(lines, "TARGET_FUNCTIONS_FOUND=" + str(len(name_to_ea)))
    add(lines, "TARGET_FUNCTIONS_EXPECTED=" + str(len(TARGETS)))

    missing = [name for name in TARGETS if name not in name_to_ea]
    add(lines, "MISSING_TARGETS=" + (";".join(missing) if missing else "NONE"))
    add(lines)

    for name in TARGETS:
        ea = name_to_ea.get(name)
        add(lines, "=" * 78)
        add(lines, "TARGET=" + name)

        if ea is None:
            add(lines, "STATUS=NOT_FOUND")
            continue

        func = ida_funcs.get_func(ea)
        if not func:
            add(lines, "STATUS=NO_FUNCTION_BOUNDARY")
            add(lines, "EA=" + hex(ea))
            continue

        start = func.start_ea
        end = func.end_ea
        add(lines, "EA=" + hex(ea))
        add(lines, "FUNC_START=" + hex(start))
        add(lines, "FUNC_END=" + hex(end))
        add(lines, "FUNC_SIZE=" + str(end - start))

        callers = []
        seen_callers = set()
        for ref in idautils.CodeRefsTo(start, 0):
            caller_func = ida_funcs.get_func(ref)
            caller_start = caller_func.start_ea if caller_func else None
            caller_name = idc.get_func_name(caller_start) if caller_start is not None else ""
            key = (ref, caller_start)
            if key not in seen_callers:
                seen_callers.add(key)
                callers.append((ref, caller_start, caller_name))

        add(lines, "CALLER_XREF_COUNT=" + str(len(callers)))
        for ref, caller_start, caller_name in callers[:60]:
            add(lines, "CALLER REF=" + hex(ref) +
                " FUNC_START=" + (hex(caller_start) if caller_start is not None else "NONE") +
                " FUNC=" + caller_name)

        call_targets = []
        seen_targets = set()
        for insn in idautils.FuncItems(start):
            for target in idautils.CodeRefsFrom(insn, 0):
                if target == insn or target in seen_targets:
                    continue
                seen_targets.add(target)
                target_func = ida_funcs.get_func(target)
                target_start = target_func.start_ea if target_func else None
                target_name = idc.get_func_name(target_start) if target_start is not None else ""
                call_targets.append((insn, target, target_start, target_name))

        add(lines, "DIRECT_CODE_REFERENCE_COUNT=" + str(len(call_targets)))
        for insn, target, target_start, target_name in call_targets[:100]:
            add(lines, "CALL AT=" + hex(insn) +
                " TARGET=" + hex(target) +
                " TARGET_FUNC=" + (hex(target_start) if target_start is not None else "NONE") +
                " NAME=" + target_name)

        add(lines, "PSEUDOCODE_BEGIN")
        try:
            if ida_hexrays.init_hexrays_plugin():
                pseudocode = ida_hexrays.decompile(start)
                if pseudocode:
                    text = str(pseudocode).splitlines()
                    add(lines, "\n".join(text[:260]))
                    if len(text) > 260:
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
            if count >= 120:
                add(lines, "DISASSEMBLY_TRUNCATED=True")
                break
        add(lines, "DISASSEMBLY_INSTRUCTIONS_PRINTED=" + str(count))
        add(lines, "DISASSEMBLY_END")
        add(lines)

    add(lines, "IDA_DATABASE_MODIFIED=False")
    add(lines, "GAME_MEMORY_MODIFIED=False")
    add(lines, "RESULT=MAP_CORE_FUNCTIONS_EXTRACTED")
    add(lines, "RUN_STATUS=PASS")

    report_dir = pathlib.Path.home() / "SilverPalaceMapInventory" / "ida_map_recon"
    report_dir.mkdir(parents=True, exist_ok=True)
    run_id = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
    report = report_dir / ("IDA_MapCoreFunctions_" + run_id + ".txt")
    report.write_text("\n".join(lines) + "\n", encoding="utf-8")

    print("\n".join(lines))
    print("LOCAL_REPORT=" + str(report))

main()
