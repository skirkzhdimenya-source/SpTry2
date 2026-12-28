import pathlib
import datetime
import traceback

import idaapi
import ida_bytes
import ida_funcs
import ida_hexrays
import ida_kernwin
import idautils
import idc

EXPECTED_IMAGEBASE = 0x100000000
REPORT_DIR = pathlib.Path.home() / "SilverPalaceMapInventory" / "ida_map_recon"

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

def function_name(ea):
    return idc.get_func_name(ea) or ("sub_%X" % ea)

def disassemble(fn, limit=500):
    items = list(idautils.FuncItems(fn.start_ea))
    if len(items) > limit:
        half = limit // 2
        items = items[:half] + items[-half:]

    result = []
    for ea in items:
        line = idc.generate_disasm_line(ea, 0)
        if line:
            result.append(hx(ea) + "  " + line)
    return result

def main():
    if idaapi.get_imagebase() != EXPECTED_IMAGEBASE:
        raise RuntimeError(
            "IMAGEBASE_MISMATCH=" + hx(idaapi.get_imagebase())
        )

    input_path = idc.get_input_file_path()
    if pathlib.Path(input_path).name != "SilverPalaceClient":
        raise RuntimeError("UNEXPECTED_INPUT_FILE=" + input_path)

    stamp = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
    report = REPORT_DIR / ("IDA_PakMountXrefs_" + stamp + ".txt")

    lines = [
        "SILVER PALACE PAK MOUNT STATIC XREF TRACE",
        "MODE=EXISTING_GUI_DATABASE_READ_ONLY",
        "TIMESTAMP=" + datetime.datetime.now().astimezone().isoformat(),
        "DATABASE=" + str(idc.get_root_filename()),
        "INPUT_FILE=" + str(input_path),
        "IMAGEBASE=" + hx(idaapi.get_imagebase()),
        "IDA_VERSION=" + str(idaapi.get_kernel_version()),
        "AUTOANALYSIS=NOT_STARTED",
        "NEW_DATABASE_CREATED=False",
        "IDB_RENAMED=False",
        "IDB_PATCHED=False",
    ]

    primary = {}
    total_xrefs = 0

    for ea, label in TARGETS:
        lines += [
            "",
            "=" * 76,
            "TARGET=" + label,
            "EA=" + hx(ea),
        ]

        if not ida_bytes.is_loaded(ea):
            lines.append("TARGET_NOT_LOADED=True")
            continue

        refs = list(idautils.XrefsTo(ea, 0))
        total_xrefs += len(refs)
        lines.append("XREF_COUNT=" + str(len(refs)))

        for ref in refs:
            fn = ida_funcs.get_func(ref.frm)
            start = fn.start_ea if fn else idc.BADADDR

            lines.append(
                "XREF_FROM=" + hx(ref.frm)
                + " TYPE=" + str(ref.type)
                + " FUNCTION=" + (hx(start) if fn else "NONE")
                + " NAME=" + (function_name(start) if fn else "NONE")
                + " INSN=" + (idc.generate_disasm_line(ref.frm, 0) or "")
            )

            if fn:
                primary[start] = fn

    lines += [
        "",
        "=" * 76,
        "REFERENCING_FUNCTIONS=" + str(len(primary)),
    ]

    callers = {}

    for start, fn in sorted(primary.items()):
        caller_refs = list(idautils.XrefsTo(start, 0))

        lines += [
            "",
            "-" * 76,
            "FUNCTION=" + function_name(start),
            "START=" + hx(start),
            "END=" + hx(fn.end_ea),
            "SIZE=" + str(fn.end_ea - start),
            "CALLER_XREF_COUNT=" + str(len(caller_refs)),
        ]

        for ref in caller_refs:
            caller = ida_funcs.get_func(ref.frm)
            caller_start = caller.start_ea if caller else idc.BADADDR

            lines.append(
                "CALLER_FROM=" + hx(ref.frm)
                + " FUNCTION=" + (
                    hx(caller_start) if caller else "NONE"
                )
                + " NAME=" + (
                    function_name(caller_start) if caller else "NONE"
                )
            )

            if caller and caller_start not in primary:
                callers[caller_start] = caller

        lines.append("DISASSEMBLY_BEGIN")
        lines.extend(disassemble(fn))
        lines.append("DISASSEMBLY_END")

        try:
            if ida_hexrays.init_hexrays_plugin():
                pseudocode = ida_hexrays.decompile(start)
                if pseudocode:
                    lines.append("PSEUDOCODE_BEGIN")
                    lines.extend(str(pseudocode).splitlines())
                    lines.append("PSEUDOCODE_END")
        except Exception as exc:
            lines.append("DECOMPILATION_ERROR=" + repr(exc))

    lines += [
        "",
        "=" * 76,
        "FIRST_LEVEL_CALLER_FUNCTIONS=" + str(len(callers)),
    ]

    for start, fn in sorted(callers.items()):
        lines += [
            "",
            "CALLER_FUNCTION=" + function_name(start),
            "START=" + hx(start),
            "END=" + hx(fn.end_ea),
            "DISASSEMBLY_BEGIN",
        ]
        lines.extend(disassemble(fn, 250))
        lines.append("DISASSEMBLY_END")

    lines += [
        "",
        "TOTAL_STRING_XREFS=" + str(total_xrefs),
        "PRIMARY_FUNCTIONS=" + str(len(primary)),
        "CALLER_FUNCTIONS=" + str(len(callers)),
        "GAME_FILES_MODIFIED=False",
        "GAME_MEMORY_MODIFIED=False",
        "IDB_PATCHED=False",
        "RESULT=PAK_MOUNT_XREF_TRACE",
        "RUN_STATUS=PASS",
    ]

    report.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("REPORT_PATH=" + str(report))
    ida_kernwin.info("PAK mount XREF report saved:\n" + str(report))

try:
    main()
except Exception:
    REPORT_DIR.mkdir(parents=True, exist_ok=True)
    error_path = REPORT_DIR / (
        "IDA_PakMountXrefs_ERROR_"
        + datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
        + ".txt"
    )
    error_path.write_text(traceback.format_exc(), encoding="utf-8")
    ida_kernwin.warning(
        "IDA PAK XREF script failed. Error report:\n" + str(error_path)
    )
