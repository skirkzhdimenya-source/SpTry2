#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Focused read-only IDAPython trace for the Silver Palace World -> CameraManager path.

This is separate from ida_camera_pitch_chain_quick_check.py because the first
pass only enumerates reflected offsets and names. This pass disassembles a short
allowlist of already identified World/Camera functions, records their callers,
direct code/data xrefs and optional pseudocode, and prints small static metadata
windows for matching camera-chain fields.

Run in the existing SilverPalaceClient IDB: IDA -> File -> Script file...
No IDB edits, renames, comments, patches, process attachment, live-memory reads,
or game-memory writes. No full code-segment scan.
"""

import datetime
import re
import subprocess
import traceback
from pathlib import Path

import ida_bytes
import ida_funcs
import ida_nalt
import idautils
import idc

try:
    import ida_hexrays
except Exception:
    ida_hexrays = None


REPORT_DIR = Path.home() / "SpTry2" / "reports" / "ida"
SENDER = Path.home() / "SpTry2" / "tools" / "send_ida_report.sh"
STAMP = datetime.datetime.now().strftime("%Y%m%d_%H%M%S_%f")
ROOT_NAME = Path(idc.get_root_filename() or "unknown").stem
VERSION = re.search(r"(?<!\d)(\d+\.\d+\.\d+\.\d+)(?!\d)", ROOT_NAME)
BUILD = VERSION.group(1) if VERSION else "unknown"
OUTPUT = REPORT_DIR / (BUILD + "_CameraPitch_Audit_" + STAMP + ".txt")

MAX_FUNCTIONS = 18
MAX_INSTRUCTIONS_PER_FUNCTION = 420
MAX_CALLERS_PER_FUNCTION = 64
MAX_DATA_REFS_PER_FUNCTION = 96
MAX_PSEUDOCODE_CHARS = 10000
MAX_METADATA_RECORDS_PER_FIELD = 4
MAX_GLOBAL_SLOT_XREFS = 192
MAX_GLOBAL_SLOT_PSEUDOCODE_FUNCTIONS = 20
MAX_GLOBAL_SLOT_PSEUDOCODE_CHARS = 6000
METADATA_OFFSET_DELTA = 0x30

# Resolve by current IDA names. No preferred VAs from another build are baked in.
FUNCTION_TARGETS = (
    ("GetWorld_FromContextObject", "World resolution from a context object"),
    ("HYP_EngineWorldContextLookup", "FWorldContext allocation and registration helper"),
    ("HYP_WorldContext_FromOwner", "World-context lookup from owner"),
    ("GameplayStatics::execGetGameInstance", "GameplayStatics GetGameInstance"),
    ("GameplayStatics_GetPlayerController_Lookup",
     "resolve PlayerController from World and local player index"),
    ("GameplayStatics_GetPlayerCameraManager_Reflected",
     "GameplayStatics reflected GetPlayerCameraManager"),
    ("PlayerCameraManager_ExecGetViewRotation",
     "PlayerCameraManager reflected GetViewRotation"),
    ("PlayerCameraManager::execGetCameraRotation",
     "PlayerCameraManager native GetCameraRotation"),
    ("HYP_Resolve_ContextObject_FromHandle", "resolve UObject from validated object handle and locate Engine_Level outer"),
    ("Validate_PlayerController_Class", "validate candidate PlayerController object"),
    ("Get_Validated_LocalPlayer", "retrieve validated LocalPlayer from PlayerController"),
    ("sub_1012DCEBC", "conditional helper used by GetPlayerCameraManager wrapper"),
    ("HYP_FindOuterObjectByClass", "find an outer UObject by exact UClass"),
    ("Engine_World_StaticClass", "resolve Engine.World UClass"),
    ("sub_1047A5838", "UEngine caller that creates/registers a world-context record"),
    ("sub_1047A5A98", "UEngine caller that creates/registers a world-context record"),
    ("sub_1047A5BA4", "UEngine caller with repeated world-context lookup/registration"),
    ("sub_1047A6064", "UEngine caller that creates/registers a world-context record"),
)

# SDK Preview values are still candidates until their owning reflected type is
# established in this IDB. The two pitch fields have separate confirmed evidence.
PROPERTY_TARGETS = {
    "OwningGameInstance": (0x2B0, "SDK Preview candidate"),
    "LocalPlayers": (0x38, "SDK Preview candidate"),
    "PlayerController": (0x30, "SDK Preview candidate"),
    "PlayerCameraManager": (0x348, "SDK Preview candidate"),
    "CameraCachePrivate": (0x1EB0, "SDK Preview candidate"),
    "POV": (0x10, "SDK Preview candidate"),
    "Rotation": (0x18, "SDK Preview candidate"),
    "ViewPitchMin": (0x3ACC, "confirmed current-build PlayerCameraManager metadata"),
    "ViewPitchMax": (0x3AD0, "confirmed current-build PlayerCameraManager metadata"),
}

# Symbol names were observed as data references in the previous focused report.
# Their roles are intentionally not promoted without incoming-xref evidence.
GLOBAL_SLOT_TARGETS = (
    ("qword_10D57B620", "global passed as first argument to GetWorld_FromContextObject; role unresolved"),
    ("byte_10D5244C8", "flag checked before the PlayerCameraManager helper call"),
)

LINES = []
FUNCTIONS_FOUND = 0
TOTAL_DATA_REFS = 0
TOTAL_CODE_REFS = 0
GLOBAL_SLOTS_FOUND = 0
GLOBAL_SLOT_XREFS = 0
GLOBAL_SLOT_OWNER_FUNCTIONS = 0


def emit(value=""):
    line = str(value)
    LINES.append(line)
    print(line)


def qword(ea):
    try:
        if not ida_bytes.is_loaded(int(ea)) or not ida_bytes.is_loaded(int(ea) + 7):
            return None
        return int(ida_bytes.get_qword(int(ea))) & 0xFFFFFFFFFFFFFFFF
    except Exception:
        return None


def clean(value, limit=500):
    try:
        text = str(value).replace("\r", " ").replace("\n", " ")
    except Exception:
        text = "<?>"
    text = " ".join(text.split())
    return text if len(text) <= limit else text[:limit] + "...<truncated>"


def function_owner(ea):
    try:
        func = ida_funcs.get_func(int(ea))
    except Exception:
        func = None
    if func is None:
        return None
    name = idc.get_func_name(func.start_ea) or ("sub_%X" % func.start_ea)
    return func.start_ea, func.end_ea, name


def describe_address(ea):
    parts = []
    try:
        name = idc.get_name(int(ea))
        if name:
            parts.append("name=" + clean(name, 180))
    except Exception:
        pass
    owner = function_owner(ea)
    if owner and owner[0] == int(ea):
        parts.append("function=" + clean(owner[2], 180))
    try:
        segment = idc.get_segm_name(int(ea))
        if segment:
            parts.append("segment=" + clean(segment, 80))
    except Exception:
        pass
    value = qword(ea)
    if value is not None:
        target_name = ""
        try:
            target_name = idc.get_name(value) or ""
        except Exception:
            pass
        if target_name:
            parts.append("qword=0x%016X->%s" % (value, clean(target_name, 180)))
        elif value == 0:
            parts.append("qword=NULL")
        elif value < 0x100000000:
            parts.append("qword=0x%X" % value)
        else:
            target_owner = function_owner(value)
            if target_owner and target_owner[0] == value:
                parts.append("qword=0x%X->%s" % (value, clean(target_owner[2], 180)))
            else:
                parts.append("qword=0x%016X" % value)
    return "; ".join(parts) if parts else "unresolved"


def resolve_named_function(name, names):
    try:
        ea = int(idc.get_name_ea_simple(name))
        if ea != idc.BADADDR and ida_funcs.get_func(ea) is not None:
            return ea
    except Exception:
        pass
    for ea, current_name in names:
        if current_name == name and ida_funcs.get_func(ea) is not None:
            return int(ea)
    return None


def dump_function(ea, label):
    global TOTAL_CODE_REFS, TOTAL_DATA_REFS
    func = ida_funcs.get_func(int(ea))
    emit("")
    emit("=" * 104)
    if func is None:
        emit("FUNCTION_NOT_DEFINED ea=0x%X label=%s" % (ea, label))
        return False

    start, end = func.start_ea, func.end_ea
    name = idc.get_func_name(start) or ("sub_%X" % start)
    emit("FUNCTION=0x%X-0x%X NAME=%s LABEL=%s" % (
        start, end, clean(name), clean(label, 300)
    ))

    callers = set()
    try:
        for call_ea in idautils.CodeRefsTo(start, False):
            owner = function_owner(call_ea)
            if owner:
                callers.add((owner[0], int(call_ea), owner[2]))
    except Exception as exc:
        emit("CALLER_ENUM_ERROR=%s:%s" % (type(exc).__name__, clean(exc)))
    emit("DIRECT_CALLERS=%d" % len(callers))
    for caller_start, call_ea, caller_name in sorted(callers)[:MAX_CALLERS_PER_FUNCTION]:
        emit("  CALLER=0x%X CALLSITE=0x%X NAME=%s INSN=%s" % (
            caller_start, call_ea, clean(caller_name, 220),
            clean(idc.generate_disasm_line(call_ea, 0) or "", 260)
        ))
    if len(callers) > MAX_CALLERS_PER_FUNCTION:
        emit("  CALLERS_OMITTED=%d" % (len(callers) - MAX_CALLERS_PER_FUNCTION))

    code_targets = {}
    data_targets = {}
    indirect_sites = []
    emitted = 0
    emit("DISASSEMBLY")
    try:
        for insn_ea in idautils.FuncItems(start):
            disasm = idc.generate_disasm_line(insn_ea, 0) or ""
            if disasm:
                emit("  0x%X  %s" % (insn_ea, clean(disasm, 320)))
                emitted += 1

            mnemonic = (idc.print_insn_mnem(insn_ea) or "").upper()
            if mnemonic in ("BLR", "BLRAA", "BLRAB", "BLRAAZ", "BLRABZ", "BR"):
                indirect_sites.append((insn_ea, mnemonic, disasm))

            try:
                for target in idautils.CodeRefsFrom(insn_ea, False):
                    target = int(target)
                    target_owner = function_owner(target)
                    key = (target, target_owner[2] if target_owner else (idc.get_name(target) or ""))
                    code_targets.setdefault(key, insn_ea)
            except Exception:
                pass

            try:
                for target in idautils.DataRefsFrom(insn_ea):
                    target = int(target)
                    data_targets.setdefault(target, insn_ea)
            except Exception:
                pass

            if emitted >= MAX_INSTRUCTIONS_PER_FUNCTION:
                emit("  DISASSEMBLY_TRUNCATED_AT=%d" % MAX_INSTRUCTIONS_PER_FUNCTION)
                break
    except Exception as exc:
        emit("DISASSEMBLY_ERROR=%s:%s" % (type(exc).__name__, clean(exc)))

    emit("DIRECT_CODE_TARGETS=%d" % len(code_targets))
    TOTAL_CODE_REFS += len(code_targets)
    for (target, target_name), call_ea in sorted(code_targets.items())[:96]:
        emit("  CALLSITE=0x%X TARGET=0x%X NAME=%s" % (
            call_ea, target, clean(target_name or "<unnamed>", 220)
        ))

    emit("DATA_REFERENCE_TARGETS=%d" % len(data_targets))
    TOTAL_DATA_REFS += len(data_targets)
    for target, from_ea in sorted(data_targets.items())[:MAX_DATA_REFS_PER_FUNCTION]:
        emit("  DATA_FROM=0x%X TARGET=0x%X %s" % (
            from_ea, target, describe_address(target)
        ))
    if len(data_targets) > MAX_DATA_REFS_PER_FUNCTION:
        emit("  DATA_REFS_OMITTED=%d" % (len(data_targets) - MAX_DATA_REFS_PER_FUNCTION))

    emit("INDIRECT_BRANCH_SITES=%d" % len(indirect_sites))
    for site, mnemonic, disasm in indirect_sites[:40]:
        emit("  0x%X %s %s" % (site, mnemonic, clean(disasm, 260)))

    if ida_hexrays is not None:
        emit("HEX_RAYS")
        try:
            pseudocode = str(ida_hexrays.decompile(start))
            if len(pseudocode) > MAX_PSEUDOCODE_CHARS:
                pseudocode = pseudocode[:MAX_PSEUDOCODE_CHARS] + "\n...<PSEUDOCODE_TRUNCATED>"
            emit(pseudocode)
        except Exception as exc:
            emit("DECOMPILE_ERROR=%s:%s" % (type(exc).__name__, clean(exc, 1000)))
    else:
        emit("HEX_RAYS=UNAVAILABLE")

    return True



def emit_xref_instruction_context(ea, owner):
    """Emit a small read-only instruction window around a data xref."""
    func_start, func_end, _ = owner
    before = []
    cursor = int(ea)
    for _ in range(4):
        try:
            prev = int(ida_bytes.prev_head(cursor, func_start))
        except Exception:
            break
        if prev == idc.BADADDR or prev >= cursor:
            break
        before.append(prev)
        cursor = prev
    before.reverse()

    addresses = before + [int(ea)]
    cursor = int(ea)
    for _ in range(6):
        try:
            nxt = int(ida_bytes.next_head(cursor, func_end))
        except Exception:
            break
        if nxt == idc.BADADDR or nxt <= cursor:
            break
        addresses.append(nxt)
        cursor = nxt

    for insn_ea in addresses:
        disasm = idc.generate_disasm_line(insn_ea, 0) or ""
        emit("      CONTEXT 0x%X %s" % (insn_ea, clean(disasm, 300)))


def audit_global_slot(symbol, label):
    global GLOBAL_SLOTS_FOUND, GLOBAL_SLOT_XREFS, GLOBAL_SLOT_OWNER_FUNCTIONS

    emit("")
    emit("=" * 104)
    emit("GLOBAL DATA SLOT=%s LABEL=%s" % (symbol, clean(label, 320)))
    try:
        slot = int(idc.get_name_ea_simple(symbol))
    except Exception:
        slot = idc.BADADDR
    if slot == idc.BADADDR:
        emit("SLOT_NOT_FOUND=YES")
        return

    GLOBAL_SLOTS_FOUND += 1
    segment_name = idc.get_segm_name(slot) or "<unknown>"
    emit("SLOT_EA=0x%X SEGMENT=%s" % (slot, clean(segment_name, 80)))
    if segment_name == "__common":
        emit("STATIC_IDB_VALUE=UNAVAILABLE_COMMON_STORAGE")
    elif symbol.startswith("byte_"):
        try:
            emit("STATIC_IDB_BYTE=0x%02X" % int(ida_bytes.get_byte(slot)))
        except Exception as exc:
            emit("STATIC_IDB_BYTE_ERROR=%s:%s" % (type(exc).__name__, clean(exc)))
    else:
        value = qword(slot)
        emit("STATIC_IDB_QWORD=%s" % (
            ("0x%016X" % value) if value is not None else "<unavailable>"
        ))

    try:
        refs = list(idautils.XrefsTo(slot, 0))
    except Exception as exc:
        emit("INCOMING_XREF_ENUM_ERROR=%s:%s" % (type(exc).__name__, clean(exc)))
        return

    def ref_key(ref):
        try:
            source = int(ref.frm)
        except Exception:
            source = 0
        try:
            ref_type = int(ref.type)
        except Exception:
            ref_type = -1
        return source, ref_type

    refs.sort(key=ref_key)
    GLOBAL_SLOT_XREFS += len(refs)
    emit("INCOMING_XREFS=%d" % len(refs))

    owners = {}
    owner_sources = {}
    for ref in refs[:MAX_GLOBAL_SLOT_XREFS]:
        try:
            src = int(ref.frm)
            ref_type = int(ref.type)
        except Exception:
            continue
        owner = function_owner(src)
        owner_text = (
            "0x%X %s" % (owner[0], clean(owner[2], 180))
            if owner else "<data>"
        )
        is_code = bool(getattr(ref, "iscode", False))
        emit("  XREF_FROM=0x%X REF_TYPE=0x%X ISCODE=%s OWNER=%s INSN=%s" % (
            src, ref_type, "YES" if is_code else "NO", owner_text,
            clean(idc.generate_disasm_line(src, 0) or "", 300)
        ))
        if owner:
            owners[owner[0]] = owner
            owner_sources.setdefault(owner[0], set()).add(src)
            emit_xref_instruction_context(src, owner)
        else:
            emit("    SOURCE=%s" % describe_address(src))

    if len(refs) > MAX_GLOBAL_SLOT_XREFS:
        emit("  XREFS_OMITTED=%d" % (len(refs) - MAX_GLOBAL_SLOT_XREFS))

    GLOBAL_SLOT_OWNER_FUNCTIONS += len(owners)
    emit("UNIQUE_OWNER_FUNCTIONS=%d" % len(owners))
    if ida_hexrays is None:
        emit("OWNER_PSEUDOCODE=UNAVAILABLE")
        return

    for owner in sorted(owners.values(), key=lambda item: item[0])[
        :MAX_GLOBAL_SLOT_PSEUDOCODE_FUNCTIONS
    ]:
        start, end, name = owner
        sources = sorted(owner_sources.get(start, ()))
        emit("")
        emit("  OWNER_PSEUDOCODE=0x%X-0x%X NAME=%s XREF_SOURCES=%s" % (
            start, end, clean(name, 220),
            ",".join("0x%X" % ea for ea in sources)
        ))
        try:
            pseudocode = str(ida_hexrays.decompile(start))
            if len(pseudocode) > MAX_GLOBAL_SLOT_PSEUDOCODE_CHARS:
                pseudocode = pseudocode[:MAX_GLOBAL_SLOT_PSEUDOCODE_CHARS] + "\n...<PSEUDOCODE_TRUNCATED>"
            emit(pseudocode)
        except Exception as exc:
            emit("  DECOMPILE_ERROR=%s:%s" % (type(exc).__name__, clean(exc, 1000)))

    if len(owners) > MAX_GLOBAL_SLOT_PSEUDOCODE_FUNCTIONS:
        emit("  OWNER_PSEUDOCODE_OMITTED=%d" % (
            len(owners) - MAX_GLOBAL_SLOT_PSEUDOCODE_FUNCTIONS
        ))


def audit_global_slots():
    emit("")
    emit("=" * 104)
    emit("INCOMING XREF AUDIT FOR OBSERVED GLOBAL DATA SLOTS")
    emit("STATIC_IDB_ONLY=YES")
    for symbol, label in GLOBAL_SLOT_TARGETS:
        audit_global_slot(symbol, label)


def dump_metadata_window(slot, field, expected, actual):
    emit("  MATCH_RECORD field=%s slot=0x%X encoded_offset=0x%X expected=0x%X" % (
        field, slot, actual, expected
    ))
    start = slot - 0x40
    end = slot + 0x50
    for ea in range(start, end, 8):
        value = qword(ea)
        if value is None:
            continue
        emit("    QWORD 0x%X = 0x%016X | %s" % (
            ea, value, describe_address(value) if value >= 0x100000000 else "scalar"
        ))

    for label, target in (("NAME_SLOT", slot), ("OFFSET_SLOT", slot + METADATA_OFFSET_DELTA)):
        try:
            refs = list(idautils.XrefsTo(target, 0))
        except Exception:
            refs = []
        emit("    XREFS_TO_%s=%d" % (label, len(refs)))
        for ref in refs[:24]:
            src = int(ref.frm)
            owner = function_owner(src)
            emit("      FROM=0x%X OWNER=%s INSN=%s" % (
                src,
                (("0x%X %s" % (owner[0], owner[2])) if owner else "<data>"),
                clean(idc.generate_disasm_line(src, 0) or "", 260)
            ))


def audit_property_context():
    emit("")
    emit("=" * 104)
    emit("REFLECTED FIELD RECORD CONTEXT")
    string_addresses = {field: [] for field in PROPERTY_TARGETS}
    try:
        for item in idautils.Strings():
            try:
                value = str(item)
                if value in string_addresses:
                    string_addresses[value].append(int(item.ea))
            except Exception:
                continue
    except Exception as exc:
        emit("STRING_ENUM_ERROR=%s:%s" % (type(exc).__name__, clean(exc)))
        return

    total_matches = 0
    for field, (expected, basis) in PROPERTY_TARGETS.items():
        emit("")
        emit("FIELD=%s EXPECTED=0x%X BASIS=%s" % (field, expected, basis))
        addresses = string_addresses[field]
        if not addresses:
            emit("  STRING_NOT_FOUND")
            continue
        seen = set()
        matches = 0
        for string_ea in addresses:
            try:
                refs = list(idautils.XrefsTo(string_ea, 0))
            except Exception:
                continue
            for ref in refs:
                if getattr(ref, "iscode", False):
                    continue
                slot = int(ref.frm) & ~7
                if slot in seen:
                    continue
                seen.add(slot)
                if qword(slot) != string_ea:
                    continue
                encoded = qword(slot + METADATA_OFFSET_DELTA)
                if encoded is None:
                    continue
                actual = (encoded >> 16) & 0xFFFF
                if actual != expected:
                    continue
                matches += 1
                total_matches += 1
                if matches <= MAX_METADATA_RECORDS_PER_FIELD:
                    dump_metadata_window(slot, field, expected, actual)
        emit("  EXACT_OFFSET_MATCHES=%d RECORDS_ENUMERATED=%d" % (matches, len(seen)))
        if matches > MAX_METADATA_RECORDS_PER_FIELD:
            emit("  MATCH_CONTEXTS_OMITTED=%d" % (matches - MAX_METADATA_RECORDS_PER_FIELD))
    emit("")
    emit("TOTAL_EXACT_OFFSET_MATCHES=%d" % total_matches)


def main():
    global FUNCTIONS_FOUND
    emit("SILVER PALACE — FOCUSED WORLD / CAMERA CHAIN TRACE")
    emit("=" * 104)
    emit("DATABASE=" + clean(idc.get_root_filename(), 240))
    emit("INPUT_PATH=" + clean(ida_nalt.get_input_file_path(), 500))
    emit("IMAGEBASE=0x%X" % ida_nalt.get_imagebase())
    emit("IDB_MODIFICATION=NO")
    emit("EXECUTABLE_PATCH=NO")
    emit("PROCESS_ATTACH=NO")
    emit("LIVE_MEMORY_READ=NO")
    emit("GAME_MEMORY_WRITE=NO")
    emit("FULL_CODE_SCAN=NO")
    emit("TARGET_FUNCTION_LIMIT=%d" % MAX_FUNCTIONS)

    names = list(idautils.Names())
    resolved = []
    missing = []
    for symbol, label in FUNCTION_TARGETS:
        ea = resolve_named_function(symbol, names)
        if ea is None:
            missing.append((symbol, label))
        else:
            resolved.append((ea, symbol, label))

    emit("")
    emit("FUNCTION SYMBOL RESOLUTION")
    for ea, symbol, label in resolved:
        owner = function_owner(ea)
        emit("  FOUND=0x%X SYMBOL=%s LABEL=%s OWNER=%s" % (
            ea, symbol, label,
            (("0x%X-0x%X %s" % owner) if owner else "<none>")
        ))
    for symbol, label in missing:
        emit("  NOT_FOUND SYMBOL=%s LABEL=%s" % (symbol, label))

    emit("")
    emit("TARGET FUNCTION BODIES / CALLERS / DATA REFERENCES")
    for ea, symbol, label in resolved[:MAX_FUNCTIONS]:
        if dump_function(ea, symbol + " — " + label):
            FUNCTIONS_FOUND += 1

    audit_global_slots()
    audit_property_context()

    emit("")
    emit("=" * 104)
    emit("SUMMARY")
    emit("FUNCTIONS_FOUND=%d" % FUNCTIONS_FOUND)
    emit("FUNCTION_SYMBOLS_NOT_FOUND=%d" % len(missing))
    emit("DIRECT_CODE_TARGETS_TOTAL=%d" % TOTAL_CODE_REFS)
    emit("DATA_REFERENCE_TARGETS_TOTAL=%d" % TOTAL_DATA_REFS)
    emit("GLOBAL_SLOTS_FOUND=%d" % GLOBAL_SLOTS_FOUND)
    emit("GLOBAL_SLOT_INCOMING_XREFS=%d" % GLOBAL_SLOT_XREFS)
    emit("GLOBAL_SLOT_OWNER_FUNCTIONS_SAMPLED=%d" % GLOBAL_SLOT_OWNER_FUNCTIONS)
    emit("GLOBAL_SLOT_XREF_SAMPLE_LIMIT_PER_SYMBOL=%d" % MAX_GLOBAL_SLOT_XREFS)
    emit("GLOBAL_SLOT_XREF_SAMPLING_EXHAUSTIVE=NO")
    emit("GWorld_GLOBAL_ADDRESS=NOT_ASSERTED; qword_10D57B620 role requires xref interpretation")
    emit("SDK_CANDIDATE_FIELD_OWNERS=NOT_AUTO_CONFIRMED_BY_OFFSET_MATCH")
    emit("PITCH_OFFSETS=0x3ACC_AND_0x3AD0_CONFIRMED_BY_PRIOR_CURRENT_BUILD_METADATA")
    emit("STATIC_IDB_ANALYSIS_ONLY=YES")
    emit("AUDIT_STATUS=COMPLETE")


def run():
    if not REPORT_DIR.is_dir():
        print("REPORT_WRITE_STATUS=FAILED")
        print("REPORT_DIR_NOT_FOUND=" + str(REPORT_DIR))
        return
    if OUTPUT.exists():
        print("REPORT_WRITE_STATUS=REFUSED_EXISTING_FILE")
        return

    status = "PASS"
    try:
        main()
    except Exception:
        status = "FAILED"
        emit("SCRIPT_RUNTIME_ERROR=YES")
        emit(traceback.format_exc())
        emit("AUDIT_STATUS=ERROR")

    try:
        OUTPUT.write_text("\n".join(LINES) + "\n", encoding="utf-8")
        print("REPORT_PATH=" + str(OUTPUT))
        print("REPORT_BYTES=%d" % OUTPUT.stat().st_size)
        print("REPORT_WRITE_STATUS=PASS")
    except Exception as exc:
        print("REPORT_WRITE_STATUS=FAILED")
        print("REPORT_WRITE_ERROR=%s:%s" % (type(exc).__name__, clean(exc)))
        return

    print("SCRIPT_EXECUTION_STATUS=" + status)
    if status != "PASS":
        print("REPORT_TRANSFER_STATUS=SKIPPED_INCOMPLETE_REPORT")
        return
    if not SENDER.is_file():
        print("REPORT_TRANSFER_STATUS=SKIPPED_SENDER_NOT_FOUND")
        print("EXPECTED_SENDER=" + str(SENDER))
        return

    transfer = subprocess.run(
        ["/bin/bash", str(SENDER), str(OUTPUT)],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=False,
    )
    if transfer.stdout:
        print(transfer.stdout, end="" if transfer.stdout.endswith("\n") else "\n")
    if transfer.stderr:
        print("REPORT_TRANSFER_STDERR_BEGIN")
        print(transfer.stderr, end="" if transfer.stderr.endswith("\n") else "\n")
        print("REPORT_TRANSFER_STDERR_END")
    print("REPORT_TRANSFER_STATUS=%s" % ("PASS" if transfer.returncode == 0 else "FAILED"))
    print("REPORT_TRANSFER_EXIT=%d" % transfer.returncode)


if __name__ == "__main__":
    run()
