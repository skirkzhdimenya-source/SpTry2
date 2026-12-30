# Reusable read-only IDAPython string/xref audit.
# Run in the open Silver Palace IDA database: File -> Script file...
# It reads IDB strings, xrefs, instructions, and optional pseudocode only.
# It does not patch executable bytes or alter IDB metadata.

import datetime
import re
import traceback

import ida_bytes
from pathlib import Path

import ida_funcs
import ida_nalt
import ida_segment
import idautils
import idc

try:
    import ida_hexrays
except Exception:
    ida_hexrays = None


OUTPUT_DIR = Path.home() / "SpTry2" / "reports"
STAMP = datetime.datetime.now().strftime("%Y%m%d_%H%M%S_%f")
OUTPUT = OUTPUT_DIR / ("IDA_StringXrefAudit_" + STAMP + ".txt")

# Reusable filter: edit this expression for another investigation.
SEARCH_PATTERN_TEXT = (
    r"(FPS|frame.?rate|frame.?pace|framepacer|maxfps|"
    r"FrameRateLock|bEnableDynamicMaxFPS|MaxRefreshRate|"
    r"r\.setframepace|t\.MaxFPS|FrameRateLimit|"
    r"PreferredFrameRate|MaximumFramesPerSecond|"
    r"CADisableMinimumFrameDurationOnPhone|IOSRuntimeSettings|"
    r"FPlatformRHIFramePacer|FIOSPlatformRHIFramePacer|"
    r"FramePacing|FramePacer|FrameRateManager|"
    r"30.?fps|45.?fps|60.?fps|120.?fps)"
)

# Symbol names are resolved in the active IDB; no preferred EAs are baked into the script.
# These are the three CVar-related globals visible in the supplied InitFunc_10321 decompilation.
DATA_TARGET_SYMBOLS = (
    ("qword_10D3510A8", "t.MaxFPS registration object"),
    ("qword_10D3510B0", "t.MaxFPS value/interface object"),
    ("qword_10D3510B8", "t.MaxFPS accessor result"),
)

MAX_XREFS_PER_DATA_SYMBOL = 512
MAX_DATA_BACKREFS = 64
MAX_XREFS_PER_DATA_FUNCTION = 512
MAX_MATCHED_STRINGS = 400
MAX_XREFS_PER_STRING = 100
MAX_CONTEXT_INSTRUCTIONS = 10
MAX_DECOMPILE_FUNCTIONS = 32
MAX_PSEUDOCODE_CHARS = 14000

lines = []
discovered_functions = []
priority_functions = []
data_xref_functions = []


def add(value=""):
    lines.append(str(value))


def clean(value, limit=900):
    value = str(value).replace("\r", " ").replace("\n", " ")
    return value if len(value) <= limit else value[:limit] + "...[TRUNCATED]"


def owner(ea):
    func = ida_funcs.get_func(ea)
    if func is None:
        return None
    start = func.start_ea
    return (start, func.end_ea, idc.get_func_name(start) or ("sub_%X" % start))


def segment_info(ea):
    seg = ida_segment.getseg(ea)
    if seg is None:
        return "SEG=<none>"
    return "SEG=%s RANGE=0x%X-0x%X" % (
        idc.get_segm_name(ea) or "?",
        seg.start_ea,
        seg.end_ea,
    )


def disasm(ea):
    try:
        return clean(idc.generate_disasm_line(ea, 0) or "<no disassembly>", 420)
    except Exception as exc:
        return "DISASM_ERROR=" + clean(exc, 240)


def remember_function(func, priority=False):
    if not func:
        return
    if all(existing[0] != func[0] for existing in discovered_functions):
        discovered_functions.append(func)
    if priority and all(existing[0] != func[0] for existing in priority_functions):
        priority_functions.append(func)


def remember_data_xref_function(func):
    if not func:
        return
    remember_function(func, priority=True)
    if all(existing[0] != func[0] for existing in data_xref_functions):
        data_xref_functions.append(func)


def dump_instruction_window(func, xref_ea, marker_label="XREF"):
    try:
        items = list(idautils.FuncItems(func[0]))
    except Exception:
        items = []
    if not items:
        add("    INSTRUCTION_WINDOW=<unavailable>")
        return
    try:
        index = items.index(xref_ea)
    except ValueError:
        candidates = [i for i, ea in enumerate(items) if abs(ea - xref_ea) <= 16]
        if not candidates:
            add("    INSTRUCTION_WINDOW=<xref is not a function instruction>")
            return
        index = candidates[0]
    lo = max(0, index - MAX_CONTEXT_INSTRUCTIONS)
    hi = min(len(items), index + MAX_CONTEXT_INSTRUCTIONS + 1)
    for ea in items[lo:hi]:
        marker = "  <== " + marker_label if ea == xref_ea else ""
        add("      0x%X  %s%s" % (ea, disasm(ea), marker))


def scan_strings():
    try:
        strings = list(idautils.Strings())
    except Exception:
        add("STRING_ENUMERATION_ERROR")
        add(traceback.format_exc())
        return 0, 0

    try:
        pattern = re.compile(SEARCH_PATTERN_TEXT, re.IGNORECASE)
    except re.error:
        add("SEARCH_PATTERN_ERROR=" + repr(SEARCH_PATTERN_TEXT))
        add(traceback.format_exc())
        return len(strings), 0

    matches = []
    for item in strings:
        try:
            value = str(item)
            ea = int(item.ea)
        except Exception:
            continue
        if pattern.search(value):
            matches.append((ea, value))

    matches.sort(key=lambda item: item[0])
    add("ALL_IDA_STRINGS=%d" % len(strings))
    add("MATCHED_STRINGS=%d" % len(matches))
    add("SEARCH_PATTERN=" + SEARCH_PATTERN_TEXT)
    add("")

    for string_ea, value in matches[:MAX_MATCHED_STRINGS]:
        try:
            xrefs = list(idautils.XrefsTo(string_ea))
        except Exception:
            xrefs = []
        add("=" * 96)
        add("STRING 0x%X | XREFS=%d | %s" % (
            string_ea, len(xrefs), clean(value, 1800)
        ))
        for xref in xrefs[:MAX_XREFS_PER_STRING]:
            ref_ea = int(xref.frm)
            func = owner(ref_ea)
            xref_type = getattr(xref, "type", "?")
            is_code = getattr(xref, "iscode", "?")
            if func:
                remember_function(func)
                add("  REF 0x%X | TYPE=%s IS_CODE=%s | FUNC 0x%X-0x%X %s | %s" % (
                    ref_ea, xref_type, is_code, func[0], func[1],
                    clean(func[2]), disasm(ref_ea)
                ))
                dump_instruction_window(func, ref_ea)
            else:
                add("  REF 0x%X | TYPE=%s IS_CODE=%s | %s | %s" % (
                    ref_ea, xref_type, is_code,
                    segment_info(ref_ea), disasm(ref_ea)
                ))
        if len(xrefs) > MAX_XREFS_PER_STRING:
            add("  XREFS_TRUNCATED=%d" % (len(xrefs) - MAX_XREFS_PER_STRING))
        if not xrefs:
            add("  NO_XREFS_RETURNED_BY_IDA")
        add("")

    if len(matches) > MAX_MATCHED_STRINGS:
        add("MATCH_LIST_TRUNCATED=%d" % (len(matches) - MAX_MATCHED_STRINGS))
    return len(strings), len(matches)



def resolve_symbol_ea(symbol_name):
    try:
        ea = int(idc.get_name_ea_simple(symbol_name))
    except Exception:
        return None
    badaddr = int(getattr(idc, "BADADDR", 0xFFFFFFFFFFFFFFFF))
    return None if ea == badaddr or ea < 0 else ea


def xref_type_name(xref):
    try:
        return str(idautils.XrefTypeName(int(getattr(xref, "type", -1))))
    except Exception:
        return "UNKNOWN"


def scan_data_symbol_xrefs():
    add("=" * 96)
    add("DIRECT INCOMING XREFS TO FPS-RELATED GLOBAL DATA SYMBOLS")
    add("XREF_API=idautils.XrefsTo(symbol_ea, 0)")
    add("SYMBOL_RESOLUTION=idc.get_name_ea_simple(name)")
    add("STATIC_BYTES_SOURCE=IDB_ONLY; NOT A RUNTIME VALUE")
    add("")

    resolved_symbols = 0
    total_xrefs = 0
    for symbol_name, purpose in DATA_TARGET_SYMBOLS:
        symbol_ea = resolve_symbol_ea(symbol_name)
        add("-" * 88)
        if symbol_ea is None:
            add("DATA_SYMBOL name=%s | STATUS=NOT_FOUND_IN_ACTIVE_IDB | PURPOSE=%s" % (
                symbol_name, purpose
            ))
            continue

        resolved_symbols += 1
        actual_name = idc.get_name(symbol_ea) or "<unnamed>"
        add("DATA_SYMBOL name=%s | EA=0x%X | IDB_NAME=%s | PURPOSE=%s" % (
            symbol_name, symbol_ea, clean(actual_name, 240), purpose
        ))
        try:
            raw = ida_bytes.get_bytes(symbol_ea, 8)
        except Exception:
            raw = None
        if raw is not None and len(raw) == 8:
            add("  IDB_STATIC_BYTES=%s IDB_STATIC_QWORD=0x%016X" % (
                raw.hex(), int.from_bytes(raw, "little")
            ))
        else:
            add("  IDB_STATIC_BYTES=<unavailable>")

        try:
            xrefs = list(idautils.XrefsTo(symbol_ea, 0))
            xrefs.sort(key=lambda x: (
                int(getattr(x, "frm", 0)),
                int(getattr(x, "type", -1)),
                int(getattr(x, "to", symbol_ea)),
            ))
        except Exception as exc:
            add("  XREF_ENUMERATION_ERROR=%s: %s" % (
                type(exc).__name__, clean(exc, 500)
            ))
            continue

        total_xrefs += len(xrefs)
        add("  XREF_COUNT=%d" % len(xrefs))
        emitted = xrefs[:MAX_XREFS_PER_DATA_SYMBOL]
        for index, xref in enumerate(emitted, 1):
            source_ea = int(xref.frm)
            target_ea = int(getattr(xref, "to", symbol_ea))
            type_code = int(getattr(xref, "type", -1))
            type_name = xref_type_name(xref)
            is_code = bool(getattr(xref, "iscode", False))
            func = owner(source_ea)
            add("  XREF[%03d] FROM=0x%X TO=0x%X TYPE=%s(%d) IS_CODE=%s" % (
                index, source_ea, target_ea, type_name, type_code, is_code
            ))
            if func:
                remember_data_xref_function(func)
                add("    SOURCE_FUNCTION=0x%X-0x%X %s" % (
                    func[0], func[1], clean(func[2], 320)
                ))
                add("    SOURCE_DISASM=" + disasm(source_ea))
                dump_instruction_window(func, source_ea, "GLOBAL DATA XREF")
            else:
                add("    SOURCE_FUNCTION=<none>")
                add("    SOURCE_SEGMENT=" + segment_info(source_ea))
                add("    SOURCE_DISASM=" + disasm(source_ea))
                # One level only: a data xref may point into a constant record
                # whose own incoming references identify the code consumer.
                try:
                    backrefs = list(idautils.XrefsTo(source_ea, 0))
                except Exception as exc:
                    backrefs = []
                    add("    BACKREF_ENUMERATION_ERROR=%s: %s" % (
                        type(exc).__name__, clean(exc, 300)
                    ))
                add("    BACKREF_COUNT=%d" % len(backrefs))
                for back_index, backref in enumerate(backrefs[:MAX_DATA_BACKREFS], 1):
                    back_ea = int(backref.frm)
                    back_func = owner(back_ea)
                    add("    BACKREF[%03d] FROM=0x%X TYPE=%s(%d) IS_CODE=%s" % (
                        back_index, back_ea,
                        xref_type_name(backref),
                        int(getattr(backref, "type", -1)),
                        bool(getattr(backref, "iscode", False))
                    ))
                    if back_func:
                        remember_data_xref_function(back_func)
                        add("      BACKREF_FUNCTION=0x%X-0x%X %s" % (
                            back_func[0], back_func[1], clean(back_func[2], 320)
                        ))
                        add("      BACKREF_DISASM=" + disasm(back_ea))
                        dump_instruction_window(back_func, back_ea, "DATA BACKREF")
                    else:
                        add("      BACKREF_SEGMENT=" + segment_info(back_ea))
                        add("      BACKREF_DISASM=" + disasm(back_ea))
                if len(backrefs) > MAX_DATA_BACKREFS:
                    add("    BACKREFS_TRUNCATED=%d" % (
                        len(backrefs) - MAX_DATA_BACKREFS
                    ))
            add("")

        if len(xrefs) > MAX_XREFS_PER_DATA_SYMBOL:
            add("  XREFS_TRUNCATED=%d" % (
                len(xrefs) - MAX_XREFS_PER_DATA_SYMBOL
            ))
        if not xrefs:
            add("  NO_INCOMING_XREFS_RETURNED_BY_IDA")
        add("")

    add("DATA_SYMBOLS_CONFIGURED=%d" % len(DATA_TARGET_SYMBOLS))
    add("DATA_SYMBOLS_RESOLVED=%d" % resolved_symbols)
    add("DATA_SYMBOL_INCOMING_XREFS_TOTAL=%d" % total_xrefs)
    return resolved_symbols, total_xrefs


def scan_data_function_callers():
    add("=" * 96)
    add("INCOMING XREFS TO FUNCTIONS THAT REFERENCE FPS GLOBAL DATA")
    add("XREF_API=idautils.XrefsTo(function_start, 0)")
    add("PURPOSE=Find callers of the t.MaxFPS getter/setter candidates and registration owner.")
    add("")

    total_xrefs = 0
    unique_callers = set()
    for target in sorted(data_xref_functions, key=lambda item: item[0]):
        target_start, target_end, target_name = target
        add("-" * 88)
        add("FUNCTION_TARGET start=0x%X end=0x%X name=%s" % (
            target_start, target_end, clean(target_name, 320)
        ))
        try:
            refs = list(idautils.XrefsTo(int(target_start), 0))
            refs.sort(key=lambda x: (
                int(getattr(x, "frm", 0)),
                int(getattr(x, "type", -1)),
                int(getattr(x, "to", target_start)),
            ))
        except Exception as exc:
            add("  FUNCTION_XREF_ENUMERATION_ERROR=%s: %s" % (
                type(exc).__name__, clean(exc, 500)
            ))
            continue

        total_xrefs += len(refs)
        add("  INCOMING_XREF_COUNT=%d" % len(refs))
        for index, xref in enumerate(refs[:MAX_XREFS_PER_DATA_FUNCTION], 1):
            source_ea = int(xref.frm)
            xref_type = xref_type_name(xref)
            type_code = int(getattr(xref, "type", -1))
            is_code = bool(getattr(xref, "iscode", False))
            caller = owner(source_ea)
            add("  CALLER_XREF[%03d] FROM=0x%X TYPE=%s(%d) IS_CODE=%s" % (
                index, source_ea, xref_type, type_code, is_code
            ))
            add("    SOURCE_DISASM=" + disasm(source_ea))
            if caller:
                add("    CALLER_FUNCTION=0x%X-0x%X %s" % (
                    caller[0], caller[1], clean(caller[2], 320)
                ))
                if caller[0] != target_start:
                    unique_callers.add(caller[0])
                    remember_function(caller, priority=True)
                dump_instruction_window(caller, source_ea, "FUNCTION INCOMING XREF")
            else:
                add("    CALLER_FUNCTION=<none>")
                add("    SOURCE_SEGMENT=" + segment_info(source_ea))
            add("")

        if len(refs) > MAX_XREFS_PER_DATA_FUNCTION:
            add("  FUNCTION_XREFS_TRUNCATED=%d" % (
                len(refs) - MAX_XREFS_PER_DATA_FUNCTION
            ))
        if not refs:
            add("  NO_INCOMING_FUNCTION_XREFS_RETURNED_BY_IDA")
        add("")

    add("DATA_XREF_OWNER_FUNCTIONS=%d" % len(data_xref_functions))
    add("DATA_FUNCTION_INCOMING_XREFS_TOTAL=%d" % total_xrefs)
    add("UNIQUE_CALLER_FUNCTIONS=%d" % len(unique_callers))
    return len(data_xref_functions), total_xrefs, len(unique_callers)

def dump_pseudocode():
    add("=" * 96)
    add("PSEUDOCODE FOR FUNCTIONS REFERENCING MATCHED STRINGS OR FPS GLOBALS")
    add("=" * 96)
    if ida_hexrays is None:
        add("IDA_HEXRAYS_IMPORT_UNAVAILABLE")
        return
    try:
        if not ida_hexrays.init_hexrays_plugin():
            add("HEX-RAYS_PLUGIN_NOT_INITIALIZED")
            return
    except Exception:
        add("HEX-RAYS_INIT_ERROR")
        add(traceback.format_exc())
        return

    priority_starts = {item[0] for item in priority_functions}
    ordered = list(priority_functions) + [
        item for item in discovered_functions if item[0] not in priority_starts
    ]
    selected = ordered[:MAX_DECOMPILE_FUNCTIONS]
    add("DISCOVERED_FUNCTIONS=%d" % len(discovered_functions))
    add("PRIORITY_DATA_XREF_FUNCTIONS=%d" % len(priority_functions))
    add("DATA_XREF_OWNER_FUNCTIONS=%d" % len(data_xref_functions))
    add("DECOMPILED_FUNCTIONS=%d" % len(selected))
    add("PSEUDOCODE_FUNCTIONS_OMITTED=%d" % max(0, len(ordered) - len(selected)))
    for func in selected:
        add("-" * 80)
        add("FUNCTION 0x%X-0x%X %s" % (
            func[0], func[1], clean(func[2], 300)
        ))
        try:
            pseudocode = ida_hexrays.decompile(func[0])
            if pseudocode is None:
                add("  DECOMPILE_RETURNED_NONE")
            else:
                body = str(pseudocode)
                if len(body) > MAX_PSEUDOCODE_CHARS:
                    body = body[:MAX_PSEUDOCODE_CHARS] + "\n[PSEUDOCODE_TRUNCATED]"
                add(body)
        except Exception:
            add("  DECOMPILE_ERROR")
            add(traceback.format_exc())


def main():
    add("SILVER PALACE — READ-ONLY IDA STRING / XREF AUDIT")
    add("=" * 96)
    add("DATABASE=" + clean(idc.get_root_filename(), 600))
    add("INPUT_PATH=" + clean(ida_nalt.get_input_file_path(), 1200))
    add("IMAGEBASE=0x%X" % ida_nalt.get_imagebase())
    add("READ_ONLY_IDB=YES")
    add("BYTE_PATCHES=NO")
    add("IDB_RENAMES=NO")
    add("IDB_COMMENTS=NO")
    add("PROCESS_ATTACH=NO")
    add("LIVE_MEMORY_READ=NO")
    add("CORE_SCAN=NO")
    add("OUTPUT=" + str(OUTPUT))
    add("")

    if not OUTPUT_DIR.is_dir():
        add("ABORT: established report directory is unavailable: " + str(OUTPUT_DIR))
        total_strings, matched_strings = 0, 0
    else:
        total_strings, matched_strings = scan_strings()
        resolved_data_symbols, data_symbol_xrefs = scan_data_symbol_xrefs()
        data_function_targets, data_function_xrefs, data_caller_functions = scan_data_function_callers()
        dump_pseudocode()

    add("")
    add("=" * 96)
    add("SUMMARY")
    add("=" * 96)
    add("TOTAL_IDA_STRINGS=%d" % total_strings)
    add("MATCHED_STRINGS=%d" % matched_strings)
    add("DATA_SYMBOLS_CONFIGURED=%d" % len(DATA_TARGET_SYMBOLS))
    add("DATA_SYMBOLS_RESOLVED=%d" % (resolved_data_symbols if OUTPUT_DIR.is_dir() else 0))
    add("DATA_SYMBOL_INCOMING_XREFS_TOTAL=%d" % (data_symbol_xrefs if OUTPUT_DIR.is_dir() else 0))
    add("DATA_XREF_OWNER_FUNCTIONS=%d" % (data_function_targets if OUTPUT_DIR.is_dir() else 0))
    add("DATA_FUNCTION_INCOMING_XREFS_TOTAL=%d" % (data_function_xrefs if OUTPUT_DIR.is_dir() else 0))
    add("UNIQUE_CALLER_FUNCTIONS=%d" % (data_caller_functions if OUTPUT_DIR.is_dir() else 0))
    add("FUNCTIONS_WITH_STRING_DATA_OR_CALLER_XREFS=%d" % len(discovered_functions))
    add("STRING_DATA_AND_FUNCTION_CALLER_AUDIT_COMPLETE=YES")
    add("READ_ONLY=YES (IDB and game binary unchanged)")


def run_and_save_report():
    try:
        main()
        report = "\n".join(lines) + "\n"
    except Exception:
        report = "\n".join(lines) + "\nSCRIPT_RUNTIME_ERROR=YES\n" + traceback.format_exc()
    try:
        if not OUTPUT_DIR.is_dir():
            raise FileNotFoundError("Established report directory is missing: " + str(OUTPUT_DIR))
        if OUTPUT.exists():
            raise FileExistsError("Refusing to overwrite: " + str(OUTPUT))
        OUTPUT.write_text(report, encoding="utf-8")
        print("REPORT_PATH=" + str(OUTPUT))
        print("REPORT_BYTES=%d" % OUTPUT.stat().st_size)
        print("REPORT_WRITE_STATUS=PASS")
        print("IDA_STRING_XREF_AUDIT_COMPLETE=YES")
    except Exception:
        print("REPORT_PATH=" + str(OUTPUT))
        print("REPORT_WRITE_STATUS=FAILED")
        print("REPORT_WRITE_ERROR=" + traceback.format_exc())


if __name__ == "__main__":
    run_and_save_report()
