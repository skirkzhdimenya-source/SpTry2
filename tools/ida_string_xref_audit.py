# Reusable read-only IDAPython string/xref audit.
# Run in the open Silver Palace IDA database: File -> Script file...
# It reads IDB strings, xrefs, instructions, and optional pseudocode only.
# It does not patch executable bytes or alter IDB metadata.

import datetime
import re
import traceback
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
    r"r\\.setframepace|t\\.MaxFPS|FrameRateLimit|"
    r"PreferredFrameRate|MaximumFramesPerSecond|"
    r"CADisableMinimumFrameDurationOnPhone|IOSRuntimeSettings|"
    r"FPlatformRHIFramePacer|FIOSPlatformRHIFramePacer|"
    r"FramePacing|FramePacer|FrameRateManager|"
    r"30.?fps|45.?fps|60.?fps|120.?fps)"
)

MAX_MATCHED_STRINGS = 400
MAX_XREFS_PER_STRING = 100
MAX_CONTEXT_INSTRUCTIONS = 10
MAX_DECOMPILE_FUNCTIONS = 16
MAX_PSEUDOCODE_CHARS = 14000

lines = []
discovered_functions = []


def add(value=""):
    lines.append(str(value))


def clean(value, limit=900):
    value = str(value).replace("\\r", " ").replace("\\n", " ")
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


def remember_function(func):
    if func and all(existing[0] != func[0] for existing in discovered_functions):
        discovered_functions.append(func)


def dump_instruction_window(func, xref_ea):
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
        marker = "  <== STRING XREF" if ea == xref_ea else ""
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


def dump_pseudocode():
    add("=" * 96)
    add("PSEUDOCODE FOR FUNCTIONS REFERENCING MATCHED STRINGS")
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

    selected = discovered_functions[:MAX_DECOMPILE_FUNCTIONS]
    add("DISCOVERED_FUNCTIONS=%d" % len(discovered_functions))
    add("DECOMPILED_FUNCTIONS=%d" % len(selected))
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
                    body = body[:MAX_PSEUDOCODE_CHARS] + "\\n[PSEUDOCODE_TRUNCATED]"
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
        dump_pseudocode()

    add("")
    add("=" * 96)
    add("SUMMARY")
    add("=" * 96)
    add("TOTAL_IDA_STRINGS=%d" % total_strings)
    add("MATCHED_STRINGS=%d" % matched_strings)
    add("FUNCTIONS_WITH_MATCHED_STRING_XREFS=%d" % len(discovered_functions))
    add("STRING_XREF_AUDIT_COMPLETE=YES")
    add("READ_ONLY=YES (IDB and game binary unchanged)")


def run_and_save_report():
    try:
        main()
        report = "\\n".join(lines) + "\\n"
    except Exception:
        report = "\\n".join(lines) + "\\nSCRIPT_RUNTIME_ERROR=YES\\n" + traceback.format_exc()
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
