import os
import hashlib
import datetime
import traceback
import pathlib

import idaapi
import ida_bytes
import ida_funcs
import ida_hexrays
import ida_kernwin
import idautils
import idc

EXPECTED_SHA = "978739a2a278519231263e78320b4c9e70a69badddc076209b7ad227b019119b"
EXPECTED_BASE = 0x100000000
OUT_DIR = pathlib.Path.home() / "SilverPalaceMapInventory" / "lua_map_recon"

TARGETS = [
    (0x10A24578A, "QuickMountingPaks"),
    (0x10A244101, "SPBasePakStager.cpp"),
    (0x10A228605, "Previous mount process is still working."),
    (0x10A26540A, "Pak_Mount"),
    (0x10A2653E7, "FPakPlatformFile::Initialize"),
    (0x10A265404, "*.pak"),
    (0x10A26542E, "SignedArchiveReader.cpp"),
    (0x10A2652A4, "PakFile_LoadPrimaryIndex"),
    (0x10A2652BD, "PakFile_HashPrimaryIndex"),
    (0x10A2F82AA, "MountPak"),
    (0x10A317F01, "MountPak"),
    (0x10A317F17, "MountPak"),
    (0x10A317F24, "MountPak"),
    (0x10A317F38, "MountPak"),
    (0x10A317F4F, "MountPak"),
    (0x10A317F67, "MountPak"),
    (0x10A318010, "MountPak"),
    (0x10A318031, "MountPak"),
]

def hx(ea):
    return "0x%X" % ea

def fname(ea):
    return idc.get_func_name(ea) or ("sub_%X" % ea)

def disasm_function(fn, limit=500):
    result = []
    items = list(idautils.FuncItems(fn.start_ea))
    if len(items) > limit:
        items = items[:limit // 2] + items[-limit // 2:]
    for ea in items:
        line = idc.generate_disasm_line(ea, 0)
        if line:
            result.append(hx(ea) + "  " + line)
    return result

def main():
    input_path = pathlib.Path(idc.get_input_file_path())
    if not input_path.is_file():
        raise RuntimeError("IDA_INPUT_FILE_NOT_FOUND: " + str(input_path))

    h = hashlib.sha256()
    with input_path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    actual_sha = h.hexdigest()

    if actual_sha != EXPECTED_SHA:
        raise RuntimeError("INPUT_SHA256_MISMATCH: " + actual_sha)

    imagebase = idaapi.get_imagebase()
    if imagebase != EXPECTED_BASE:
        raise RuntimeError("IMAGEBASE_MISMATCH: " + hx(imagebase))

    lines = [
        "SILVER PALACE PAK MOUNT XREF TRACE FROM EXISTING IDB",
        "MODE=READ_ONLY_EXISTING_DATABASE",
        "TIMESTAMP=" + datetime.datetime.now().astimezone().isoformat(),
        "INPUT_FILE=" + str(input_path),
        "INPUT_SHA256=" + actual_sha,
        "IMAGEBASE=" + hx(imagebase),
        "IDA_VERSION=" + str(idaapi.get_kernel_version()),
        "AUTO_ANALYSIS_STARTED=False",
        "NEW_DATABASE_CREATED=False",
    ]

    primary = {}
    total_refs = 0

    for ea, label in TARGETS:
        lines += ["", "=" * 76, "TARGET=" + label, "EA=" + hx(ea)]

        if not ida_bytes.is_loaded(ea):
            lines.append("TARGET_NOT_LOADED=True")
            continue

        refs = list(idautils.XrefsTo(ea, 0))
        total_refs += len(refs)
        lines.append("XREF_COUNT=" + str(len(refs)))

        for ref in refs:
            fn = ida_funcs.get_func(ref.frm)
            fn_start = fn.start_ea if fn else idc.BADADDR
            lines.append(
                "XREF_FROM=" + hx(ref.frm)
                + " TYPE=" + str(ref.type)
                + " FUNCTION=" + (hx(fn_start) if fn else "NONE")
                + " NAME=" + (fname(fn_start) if fn else "NONE")
                + " INSN=" + (idc.generate_disasm_line(ref.frm, 0) or "")
            )
            if fn:
                primary[fn.start_ea] = fn

    lines += [
        "",
        "=" * 76,
        "PRIMARY_FUNCTIONS=" + str(len(primary)),
        "PRIMARY_FUNCTION_DETAILS",
    ]

    caller_functions = {}

    for start, fn in sorted(primary.items()):
        callers = list(idautils.XrefsTo(start, 0))
        lines += [
            "",
            "-" * 76,
            "FUNCTION=" + fname(start),
            "START=" + hx(start),
            "END=" + hx(fn.end_ea),
            "SIZE=" + str(fn.end_ea - start),
            "CALLER_XREF_COUNT=" + str(len(callers)),
        ]

        for ref in callers:
            caller = ida_funcs.get_func(ref.frm)
            caller_start = caller.start_ea if caller else idc.BADADDR
            lines.append(
                "CALLER=" + hx(ref.frm)
                + " FUNCTION=" + (hx(caller_start) if caller else "NONE")
                + " NAME=" + (fname(caller_start) if caller else "NONE")
            )
            if caller and caller_start not in primary:
                caller_functions[caller_start] = caller

        lines.append("DISASSEMBLY_BEGIN")
        lines.extend(disasm_function(fn))
        lines.append("DISASSEMBLY_END")

        try:
            if ida_hexrays.init_hexrays_plugin():
                pseudocode = ida_hexrays.decompile(start)
                lines.append("PSEUDOCODE_BEGIN")
                lines.append(str(pseudocode))
                lines.append("PSEUDOCODE_END")
            else:
                lines.append("HEX_RAYS_UNAVAILABLE=True")
        except Exception as e:
            lines.append("DECOMPILATION_ERROR=" + repr(e))

    lines += [
        "",
        "=" * 76,
        "FIRST_LEVEL_CALLER_FUNCTIONS=" + str(len(caller_functions)),
    ]

    for start, fn in sorted(caller_functions.items()):
        lines += [
            "",
            "CALLER_FUNCTION=" + fname(start),
            "START=" + hx(start),
            "END=" + hx(fn.end_ea),
            "DISASSEMBLY_BEGIN",
        ]
        lines.extend(disasm_function(fn, 250))
        lines.append("DISASSEMBLY_END")

    lines += [
        "",
        "TOTAL_STRING_XREFS=" + str(total_refs),
        "PRIMARY_FUNCTIONS=" + str(len(primary)),
        "CALLER_FUNCTIONS=" + str(len(caller_functions)),
        "GAME_FILES_MODIFIED=False",
        "GAME_MEMORY_MODIFIED=False",
        "RESULT=PAK_MOUNT_XREF_TRACE_EXISTING_IDB",
        "RUN_STATUS=PASS",
    ]

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    report = OUT_DIR / (
        "LUA_PakMountXrefs_GUI_"
        + datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
        + ".txt"
    )
    report.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("REPORT_PATH=" + str(report))
    ida_kernwin.info("XREF report saved:\n" + str(report))

try:
    main()
except Exception:
    error = traceback.format_exc()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    report = OUT_DIR / "LUA_PakMountXrefs_GUI_ERROR.txt"
    report.write_text(error, encoding="utf-8")
    ida_kernwin.warning("IDAPython error:\n" + error)
