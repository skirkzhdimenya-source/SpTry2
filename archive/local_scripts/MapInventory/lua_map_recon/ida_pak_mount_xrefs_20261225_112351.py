import os
import traceback
import datetime
import idaapi
import ida_auto
import ida_funcs
import idautils
import idc

REPORT = os.environ["PAK_XREF_REPORT"]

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

def hx(value):
    return "0x%X" % value

def func_name(ea):
    try:
        return idc.get_func_name(ea) or "sub_" + ("%X" % ea)
    except Exception:
        return "UNKNOWN"

def disasm(ea):
    try:
        return idc.generate_disasm_line(ea, 0) or ""
    except Exception:
        return ""

def run():
    ida_auto.auto_wait()

    lines = [
        "SILVER PALACE PAK MOUNT DETAILED XREF TRACE",
        "MODE=READ_ONLY",
        "TIMESTAMP=" + datetime.datetime.now().astimezone().isoformat(),
        "IDA_VERSION=" + str(idaapi.get_kernel_version()),
        "INPUT_FILE=" + str(idc.get_input_file_path()),
        "IMAGE_BASE=" + hx(idaapi.get_imagebase()),
        "TARGET_COUNT=" + str(len(TARGETS)),
    ]

    functions = {}
    total_xrefs = 0

    for target, label in TARGETS:
        lines += [
            "",
            "=" * 76,
            "TARGET=" + label,
            "TARGET_EA=" + hx(target),
        ]

        if not idaapi.is_loaded(target):
            lines.append("TARGET_NOT_LOADED=True")
            continue

        refs = list(idautils.XrefsTo(target, 0))
        lines.append("XREF_COUNT=" + str(len(refs)))
        total_xrefs += len(refs)

        for ref in refs:
            frm = ref.frm
            fn = ida_funcs.get_func(frm)
            fn_start = fn.start_ea if fn else idc.BADADDR
            lines.append(
                "XREF_FROM=" + hx(frm)
                + " TYPE=" + str(ref.type)
                + " FUNCTION=" + (hx(fn_start) if fn else "NONE")
                + " NAME=" + (func_name(fn_start) if fn else "NONE")
                + " INSN=" + disasm(frm)
            )

            if fn:
                functions[fn_start] = fn

    lines += [
        "",
        "=" * 76,
        "REFERENCING_FUNCTIONS=" + str(len(functions)),
        "FUNCTION_CALLERS_AND_DISASSEMBLY",
    ]

    expanded = set()

    for start, fn in sorted(functions.items()):
        end = fn.end_ea
        size = end - start
        items = list(idautils.FuncItems(start))

        lines += [
            "",
            "-" * 76,
            "FUNCTION=" + func_name(start),
            "START=" + hx(start),
            "END=" + hx(end),
            "SIZE=" + str(size),
            "INSTRUCTION_COUNT=" + str(len(items)),
        ]

        callers = list(idautils.XrefsTo(start, 0))
        lines.append("CALLER_XREF_COUNT=" + str(len(callers)))

        for ref in callers[:100]:
            caller_fn = ida_funcs.get_func(ref.frm)
            caller_start = caller_fn.start_ea if caller_fn else idc.BADADDR
            lines.append(
                "CALLER_FROM=" + hx(ref.frm)
                + " FUNCTION=" + (
                    hx(caller_start) if caller_fn else "NONE"
                )
                + " NAME=" + (
                    func_name(caller_start) if caller_fn else "NONE"
                )
                + " INSN=" + disasm(ref.frm)
            )

            if caller_fn and caller_start not in functions:
                expanded.add(caller_start)

        if len(items) <= 500:
            selected = items
        else:
            selected = items[:350] + items[-100:]

        lines.append("DISASSEMBLY_BEGIN")
        for ea in selected:
            text = disasm(ea)
            if text:
                lines.append(hx(ea) + "  " + text)
        lines.append("DISASSEMBLY_END")

    lines += [
        "",
        "SECOND_LEVEL_CALLER_FUNCTIONS=" + str(len(expanded)),
    ]

    for start in sorted(expanded):
        fn = ida_funcs.get_func(start)
        if not fn:
            continue
        lines += [
            "",
            "CALLER_FUNCTION=" + func_name(start),
            "START=" + hx(start),
            "END=" + hx(fn.end_ea),
        ]
        for ea in list(idautils.FuncItems(start))[:100]:
            text = disasm(ea)
            if text:
                lines.append(hx(ea) + "  " + text)

    lines += [
        "",
        "TOTAL_STRING_XREFS=" + str(total_xrefs),
        "UNIQUE_REFERENCING_FUNCTIONS=" + str(len(functions)),
        "GAME_FILES_MODIFIED=False",
        "GAME_MEMORY_MODIFIED=False",
        "RESULT=PAK_MOUNT_DETAILED_XREF_TRACE",
        "RUN_STATUS=PASS",
    ]

    with open(REPORT, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")

try:
    run()
    idc.qexit(0)
except Exception:
    with open(REPORT, "w", encoding="utf-8") as f:
        f.write("RUN_STATUS=ERROR\n")
        f.write(traceback.format_exc())
    idc.qexit(1)
