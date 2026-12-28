import hashlib
import traceback
from datetime import datetime
from pathlib import Path

import ida_bytes
import ida_funcs
import ida_nalt
import idautils
import idc

EXPECTED_IMAGEBASE = 0x100000000
EXPECTED_INPUT_SIZE = 223521760
EXPECTED_SHA256 = "978739a2a278519231263e78320b4c9e70a69badddc076209b7ad227b019119b"
EXPECTED_BASENAME = "SilverPalaceClient"

TARGETS = (
    ("QuickMountingPaks", 0x10A24578A),
    ("SPBasePakStager.cpp", 0x10A244101),
    ("Pak_Mount", 0x10A26540A),
    ("FPakPlatformFile::Initialize", 0x10A2653E7),
    ("*.pak", 0x10A265404),
    ("Previous mount process is still working.", 0x10A228605),
    ("MountPak_01", 0x10A2F82AA),
    ("MountPak_02", 0x10A317F01),
    ("MountPak_03", 0x10A317F17),
    ("MountPak_04", 0x10A317F24),
    ("MountPak_05", 0x10A317F38),
    ("MountPak_06", 0x10A317F4F),
    ("MountPak_07", 0x10A317F67),
    ("MountPak_08", 0x10A318010),
    ("MountPak_09", 0x10A318031),
    ("SignedArchiveReader.cpp", 0x10A26542E),
    ("PakFile_LoadPrimaryIndex", 0x10A2652A4),
    ("PakFile_HashPrimaryIndex", 0x10A2652BD),
)

MAX_XREFS_PER_TARGET = 200
MAX_DIRECT_FUNCTIONS = 40
MAX_CALLER_FUNCTIONS = 28
MAX_CONTEXT_HEADS = 36
MAX_PSEUDOCODE_CHARS = 16000
REPORT = []

def add(value=""):
    REPORT.append(str(value))

def safe_name(ea):
    try:
        return idc.get_name(ea) or "<unnamed>"
    except Exception:
        return "<name-error>"

def safe_xref_type(value):
    try:
        return idautils.XrefTypeName(value)
    except Exception:
        return str(value)

def sha256_file(path):
    digest = hashlib.sha256()
    with open(path, "rb") as stream:
        while True:
            chunk = stream.read(8 * 1024 * 1024)
            if not chunk:
                break
            digest.update(chunk)
    return digest.hexdigest()

def read_c_string(ea):
    try:
        raw = ida_bytes.get_bytes(ea, 256)
    except Exception:
        raw = None
    if raw is None:
        return "<unavailable>"
    raw = bytes(raw).split(b"\x00", 1)[0]
    return raw.decode("utf-8", errors="replace")

def get_function(ea):
    try:
        func = ida_funcs.get_func(ea)
    except Exception:
        func = None
    if func is None:
        return None
    start = int(func.start_ea)
    end = int(func.end_ea)
    return {
        "start": start,
        "end": end,
        "size": end - start,
        "name": safe_name(start),
    }

def disasm(ea):
    try:
        return idc.generate_disasm_line(ea, 0) or "<no-disassembly>"
    except Exception as exc:
        return f"<disassembly-error:{type(exc).__name__}>"

def emit_context(ea, before=0x20, after=0x30):
    func = get_function(ea)
    if func:
        left = max(func["start"], ea - before)
        right = min(func["end"], ea + after)
        add(
            f"  CONTEXT_FUNCTION start=0x{func['start']:X} "
            f"end=0x{func['end']:X} size=0x{func['size']:X} "
            f"name={func['name']}"
        )
    else:
        left = max(0, ea - before)
        right = ea + after
        add("  CONTEXT_FUNCTION=<none>")

    try:
        heads = list(idautils.Heads(left, right))
    except Exception:
        heads = []

    for head in heads[:MAX_CONTEXT_HEADS]:
        marker = "=>" if head == ea else "  "
        add(f"  {marker} 0x{head:X}: {disasm(head)}")

def emit_decompilation(func, label):
    add(f"DECOMPILATION label={label} function=0x{func['start']:X} name={func['name']}")
    try:
        import ida_hexrays
        code = ida_hexrays.decompile(func["start"])
        if code is None:
            add("  DECOMPILER_RESULT=<none>")
            return
        pseudo = str(code)
        if len(pseudo) > MAX_PSEUDOCODE_CHARS:
            pseudo = pseudo[:MAX_PSEUDOCODE_CHARS]
            pseudo += "\n<TRUNCATED>"
        for line in pseudo.splitlines():
            add("  " + line)
    except Exception as exc:
        add(f"  DECOMPILER_ERROR={type(exc).__name__}:{exc}")

def verify_input():
    input_path = Path(idc.get_input_file_path()).expanduser()
    add(f"INPUT_PATH={input_path}")
    if input_path.name != EXPECTED_BASENAME:
        raise RuntimeError(f"Unexpected input basename: {input_path.name}")
    if not input_path.is_file():
        raise RuntimeError(f"Input executable is not readable: {input_path}")

    size = input_path.stat().st_size
    add(f"INPUT_SIZE={size}")
    if size != EXPECTED_INPUT_SIZE:
        raise RuntimeError(f"Unexpected executable size: {size}")

    digest = sha256_file(input_path)
    add(f"INPUT_SHA256={digest}")
    if digest.lower() != EXPECTED_SHA256:
        raise RuntimeError("Executable SHA-256 does not match the previously verified target")

    imagebase = int(ida_nalt.get_imagebase())
    add(f"IDA_IMAGEBASE=0x{imagebase:X}")
    if imagebase != EXPECTED_IMAGEBASE:
        raise RuntimeError(f"Unexpected IDA image base: 0x{imagebase:X}")

    add("INPUT_IDENTITY=VERIFIED")
    add("IDB_ADDRESS_SPACE=VERIFIED")

def scan_targets():
    direct_functions = {}
    total_xrefs = 0

    add("")
    add("STRING TARGETS AND XREFS")

    for label, ea in TARGETS:
        loaded = bool(ida_bytes.is_loaded(ea))
        segment_start = idc.get_segm_start(ea)
        segment_end = idc.get_segm_end(ea)
        segment_name = idc.get_segm_name(ea) or "<none>"
        actual = read_c_string(ea) if loaded else "<not-loaded>"

        add("")
        add(
            f"TARGET label={label} ea=0x{ea:X} loaded={int(loaded)} "
            f"segment={segment_name} "
            f"segment_start=0x{segment_start:X} "
            f"segment_end=0x{segment_end:X}"
        )
        add(f"  STRING_CONTENT={actual!r}")

        if not loaded:
            add("  TARGET_STATUS=NOT_LOADED")
            continue

        refs = list(idautils.XrefsTo(ea, 0))
        total_xrefs += len(refs)
        add(f"  XREF_COUNT={len(refs)}")

        for ref in refs[:MAX_XREFS_PER_TARGET]:
            frm = int(ref.frm)
            ref_type = int(ref.type)
            func = get_function(frm)
            add(
                f"  XREF from=0x{frm:X} type={ref_type}:"
                f"{safe_xref_type(ref_type)} iscode={int(bool(ref.iscode))} "
                f"source_name={safe_name(frm)}"
            )
            if func:
                key = func["start"]
                if key not in direct_functions:
                    direct_functions[key] = dict(func)
                    direct_functions[key]["targets"] = set()
                    direct_functions[key]["xref_sites"] = set()
                direct_functions[key]["targets"].add(label)
                direct_functions[key]["xref_sites"].add(frm)
                add(
                    f"    FUNCTION start=0x{func['start']:X} "
                    f"end=0x{func['end']:X} size=0x{func['size']:X} "
                    f"name={func['name']}"
                )
            else:
                add("    FUNCTION=<none>")
            add(f"    DISASM={disasm(frm)}")
            emit_context(frm)

        if len(refs) > MAX_XREFS_PER_TARGET:
            add(f"  XREFS_TRUNCATED shown={MAX_XREFS_PER_TARGET} total={len(refs)}")

    return direct_functions, total_xrefs

def inspect_direct_functions(direct_functions):
    ordered = sorted(direct_functions.values(), key=lambda item: item["start"])
    add("")
    add("DIRECT FUNCTIONS REFERENCING TARGET STRINGS")
    add(f"DIRECT_FUNCTION_COUNT={len(ordered)}")

    selected = ordered[:MAX_DIRECT_FUNCTIONS]
    callers = {}

    for func in selected:
        add("")
        add(
            f"DIRECT_FUNCTION start=0x{func['start']:X} "
            f"end=0x{func['end']:X} size=0x{func['size']:X} "
            f"name={func['name']}"
        )
        add(f"  TARGET_LABELS={','.join(sorted(func['targets']))}")
        add(
            "  XREF_SITES="
            + ",".join(f"0x{ea:X}" for ea in sorted(func["xref_sites"]))
        )
        emit_decompilation(func, "DIRECT")

        try:
            callsites = list(idautils.CodeRefsTo(func["start"], 0))
        except Exception as exc:
            add(f"  CALLER_ENUM_ERROR={type(exc).__name__}:{exc}")
            callsites = []

        add(f"  CALLER_XREF_COUNT={len(callsites)}")
        for callsite in callsites:
            caller = get_function(int(callsite))
            add(
                f"  CALLSITE ea=0x{int(callsite):X} "
                f"disasm={disasm(int(callsite))}"
            )
            if caller and caller["start"] != func["start"]:
                key = caller["start"]
                if key not in callers:
                    callers[key] = dict(caller)
                    callers[key]["callsites"] = set()
                    callers[key]["callees"] = set()
                callers[key]["callsites"].add(int(callsite))
                callers[key]["callees"].add(func["start"])

    if len(ordered) > MAX_DIRECT_FUNCTIONS:
        add(
            f"DIRECT_FUNCTIONS_TRUNCATED shown={MAX_DIRECT_FUNCTIONS} "
            f"total={len(ordered)}"
        )

    return callers

def inspect_callers(callers):
    ordered = sorted(callers.values(), key=lambda item: item["start"])
    add("")
    add("ONE-LEVEL CALLERS OF DIRECT FUNCTIONS")
    add(f"CALLER_FUNCTION_COUNT={len(ordered)}")

    for func in ordered[:MAX_CALLER_FUNCTIONS]:
        add("")
        add(
            f"CALLER_FUNCTION start=0x{func['start']:X} "
            f"end=0x{func['end']:X} size=0x{func['size']:X} "
            f"name={func['name']}"
        )
        add(
            "  CALLEES="
            + ",".join(f"0x{ea:X}" for ea in sorted(func["callees"]))
        )
        for site in sorted(func["callsites"]):
            add(f"  CALLSITE ea=0x{site:X} disasm={disasm(site)}")
            emit_context(site, 0x30, 0x40)
        emit_decompilation(func, "CALLER")

    if len(ordered) > MAX_CALLER_FUNCTIONS:
        add(
            f"CALLER_FUNCTIONS_TRUNCATED shown={MAX_CALLER_FUNCTIONS} "
            f"total={len(ordered)}"
        )

def run():
    add("SILVER PALACE PAK MOUNT XREF AND CALL-CHAIN PROBE")
    add("MODE=READ_ONLY_STATIC_IDA_DATABASE")
    add(f"TIMESTAMP={datetime.now().astimezone().isoformat()}")
    add("PURPOSE=Trace verified PAK-mount strings to referencing functions and their immediate callers.")
    add("")

    verify_input()
    direct_functions, total_xrefs = scan_targets()
    callers = inspect_direct_functions(direct_functions)
    inspect_callers(callers)

    add("")
    add("SUMMARY")
    add(f"TARGET_COUNT={len(TARGETS)}")
    add(f"TOTAL_STRING_XREFS={total_xrefs}")
    add(f"DIRECT_FUNCTION_COUNT={len(direct_functions)}")
    add(f"ONE_LEVEL_CALLER_COUNT={len(callers)}")
    add("IDB_MODIFIED=NO")
    add("FUNCTION_RENAMES=0")
    add("COMMENTS_ADDED=0")
    add("BYTES_PATCHED=0")
    add("TYPE_INFO_CHANGED=NO")
    add("PROCESS_ATTACHED=NO")
    add("LIVE_MEMORY_READ=NO")
    add("GAME_FILES_MODIFIED=NO")
    add("RUN_STATUS=PASS")

def main():
    try:
        run()
    except Exception as exc:
        add("")
        add("RUN_STATUS=FAILED")
        add(f"FAILURE={type(exc).__name__}:{exc}")
        add(traceback.format_exc())
        add("IDB_MODIFIED=NO")
        add("FUNCTION_RENAMES=0")
        add("COMMENTS_ADDED=0")
        add("BYTES_PATCHED=0")
        add("TYPE_INFO_CHANGED=NO")
        add("PROCESS_ATTACHED=NO")
        add("LIVE_MEMORY_READ=NO")
        add("GAME_FILES_MODIFIED=NO")

    output_dir = Path.home() / "SilverPalaceMapInventory" / "ida_map_recon"
    output_dir.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now().strftime("%Y%m%d_%H%M%S_%f")
    output = output_dir / f"IDA_PakMountXrefs_{stamp}.txt"
    report_text = "\n".join(REPORT) + "\n"
    output.write_text(report_text, encoding="utf-8")
    print(report_text, end="")
    print(f"LOCAL_REPORT={output}")
    print(f"REPORT_SHA256={hashlib.sha256(report_text.encode('utf-8')).hexdigest()}")

if __name__ == "__main__":
    main()
