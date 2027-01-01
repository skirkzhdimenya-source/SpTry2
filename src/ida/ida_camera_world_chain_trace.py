#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Focused read-only IDAPython audit for the direct camera acquisition chain:
GEngine -> GameViewport -> GameInstance -> LocalPlayers ->
PlayerController -> PlayerCameraManager.

The pass checks reflected property metadata using the current-build encoded
offset at name-pointer slot +0x30, compares known chain fields with their
expected offsets, enumerates all observed GameViewport/GameInstance records,
and audits qword_10D57B620 as a candidate GEngine singleton.

Run in the existing SilverPalaceClient IDB: IDA -> File -> Script file...
No IDB edits, renames, comments, patches, process attachment, live-memory reads,
or game-memory writes. WorldContexts and UWorld resolution are deliberately
outside this pass; no full code-segment scan is performed.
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

MAX_FUNCTIONS = 0
MAX_INSTRUCTIONS_PER_FUNCTION = 420
MAX_CALLERS_PER_FUNCTION = 64
MAX_DATA_REFS_PER_FUNCTION = 96
MAX_PSEUDOCODE_CHARS = 10000
MAX_METADATA_RECORDS_PER_FIELD = 16
MAX_GLOBAL_SLOT_XREFS = 192
MAX_GLOBAL_SLOT_PSEUDOCODE_FUNCTIONS = 24
MAX_GLOBAL_SLOT_PSEUDOCODE_CHARS = 6000
METADATA_OFFSET_DELTA = 0x30

# The exact reflected property name is located in IDB Strings; the encoded
# Offset_Internal candidate is read from the qword at name-pointer slot +0x30.
# GameViewport has no SDK-derived expected offset, so every metadata record is
# emitted. GameInstance is checked against the SDK Preview .41 candidate +0x78.
PROPERTY_TARGETS = {
    "GameViewport": (None, "UEngine.GameViewport — resolve from current-build reflected metadata"),
    "GameInstance": (0x78, "SDK Preview .41 GameViewportClient.GameInstance candidate"),
    "LocalPlayers": (0x38, "SDK Preview .41 GameInstance.LocalPlayers; code path previously confirmed"),
    "PlayerController": (0x30, "SDK Preview .41 LocalPlayer.PlayerController; code path previously confirmed"),
    "PlayerCameraManager": (0x348, "SDK Preview .41 PlayerController.PlayerCameraManager; code path previously confirmed"),
    "ViewPitchMin": (0x3ACC, "confirmed current-build PlayerCameraManager metadata"),
    "ViewPitchMax": (0x3AD0, "confirmed current-build PlayerCameraManager metadata"),
}

# Current static IDA evidence treats this as a GEngine candidate, not a proven
# symbol identity. Its incoming references and owner functions are inspected.
GLOBAL_SLOT_TARGETS = (
    ("qword_10D57B620", "candidate GEngine singleton; check Engine-style member accesses and call contexts"),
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

    ref_type_counts = {}
    code_ref_count = 0
    for ref in refs:
        try:
            ref_type = int(ref.type)
        except Exception:
            ref_type = -1
        ref_type_counts[ref_type] = ref_type_counts.get(ref_type, 0) + 1
        if bool(getattr(ref, "iscode", False)):
            code_ref_count += 1
    emit("INCOMING_XREF_TYPE_COUNTS=%s" % clean(
        ",".join("0x%X:%d" % (key, ref_type_counts[key]) for key in sorted(ref_type_counts)),
        1000
    ))
    emit("INCOMING_CODE_REFS=%d" % code_ref_count)
    emit("XREF_SAMPLE_LIMIT=%d" % MAX_GLOBAL_SLOT_XREFS)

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
    encoded = qword(slot + METADATA_OFFSET_DELTA)
    expected_text = "ANY" if expected is None else "0x%X" % expected
    status = "UNFILTERED" if expected is None else (
        "MATCH" if actual == expected else "MISMATCH"
    )
    emit("  METADATA_RECORD field=%s slot=0x%X encoded_offset=0x%X encoded_qword=%s expected=%s status=%s" % (
        field, slot, actual,
        ("0x%016X" % encoded) if encoded is not None else "<unavailable>",
        expected_text, status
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
    emit("REFLECTED FIELD RECORD CONTEXT — DIRECT GENGINE CAMERA CHAIN")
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

    total_records = 0
    for field, (expected, basis) in PROPERTY_TARGETS.items():
        emit("")
        emit("FIELD=%s SDK_EXPECTED_OFFSET=%s BASIS=%s" % (
            field, ("ANY" if expected is None else "0x%X" % expected), clean(basis, 320)
        ))
        addresses = string_addresses[field]
        if not addresses:
            emit("  STRING_NOT_FOUND")
            continue

        records = {}
        for string_ea in addresses:
            try:
                refs = list(idautils.XrefsTo(string_ea, 0))
            except Exception:
                continue
            for ref in refs:
                if getattr(ref, "iscode", False):
                    continue
                slot = int(ref.frm) & ~7
                if qword(slot) != string_ea:
                    continue
                encoded = qword(slot + METADATA_OFFSET_DELTA)
                if encoded is None:
                    continue
                actual = (encoded >> 16) & 0xFFFF
                records[slot] = (encoded, actual)

        offsets = sorted(set(value[1] for value in records.values()))
        matches = sorted(slot for slot, value in records.items()
                         if expected is not None and value[1] == expected)
        emit("  NAME_STRINGS=%d METADATA_RECORDS=%d" % (len(addresses), len(records)))
        emit("  OBSERVED_ENCODED_OFFSETS=%s" % (
            ",".join("0x%X" % value for value in offsets) if offsets else "<none>"
        ))
        if expected is not None:
            emit("  SDK_OFFSET_MATCHES=%d" % len(matches))

        # For a known SDK candidate, show exact matches when available. If no
        # exact match exists, show the discovered records instead of hiding them.
        selected = matches if (expected is not None and matches) else sorted(records)
        if not selected:
            emit("  NO_REFLECTED_NAME_POINTER_RECORDS")
            continue

        total_records += len(records)
        for slot in selected[:MAX_METADATA_RECORDS_PER_FIELD]:
            actual = records[slot][1]
            dump_metadata_window(slot, field, expected, actual)
        if len(selected) > MAX_METADATA_RECORDS_PER_FIELD:
            emit("  RECORD_CONTEXTS_OMITTED=%d" % (
                len(selected) - MAX_METADATA_RECORDS_PER_FIELD
            ))
        if expected is None and len(offsets) == 1:
            emit("  UNIQUE_CURRENT_BUILD_OFFSET_CANDIDATE=0x%X" % offsets[0])
        elif expected is not None and matches:
            emit("  CURRENT_BUILD_METADATA_CONFIRMS_SDK_OFFSET=0x%X" % expected)
        elif expected is not None:
            emit("  CURRENT_BUILD_METADATA_MATCH=NO")

    emit("")
    emit("TOTAL_REFLECTED_METADATA_RECORDS=%d" % total_records)


def audit_engine_name_presence():
    emit("")
    emit("=" * 104)
    emit("GENGINE / GAME VIEWPORT SYMBOL AND STRING CHECK")
    name_hits = []
    try:
        for ea, name in idautils.Names():
            if any(term in str(name).lower() for term in ("gengine", "gameviewport")):
                name_hits.append((int(ea), str(name)))
    except Exception as exc:
        emit("NAME_ENUM_ERROR=%s:%s" % (type(exc).__name__, clean(exc)))
    emit("ENGINE_NAME_HITS=%d" % len(name_hits))
    for ea, name in name_hits[:128]:
        emit("  NAME=0x%X %s" % (ea, clean(name, 240)))

    string_hits = []
    try:
        for item in idautils.Strings():
            try:
                value = str(item)
            except Exception:
                continue
            if "gengine" in value.lower():
                string_hits.append((int(item.ea), value))
    except Exception as exc:
        emit("STRING_ENUM_ERROR=%s:%s" % (type(exc).__name__, clean(exc)))
    emit("GENGINE_LITERAL_STRINGS=%d" % len(string_hits))
    for ea, value in string_hits[:64]:
        emit("  STRING=0x%X VALUE=%s" % (ea, clean(value, 300)))


def main():
    emit("SILVER PALACE — DIRECT GENGINE / GAME VIEWPORT / CAMERA CHAIN METADATA AUDIT")
    emit("=" * 104)
    emit("DATABASE=" + clean(idc.get_root_filename(), 240))
    emit("INPUT_PATH=" + clean(ida_nalt.get_input_file_path(), 500))
    emit("IMAGEBASE=0x%X" % ida_nalt.get_imagebase())
    emit("IDB_MODIFICATION=NO")
    emit("EXECUTABLE_PATCH=NO")
    emit("PROCESS_ATTACH=NO")
    emit("LIVE_MEMORY_READ=NO")
    emit("GAME_MEMORY_WRITE=NO")
    emit("WORLD_CONTEXTS_ANALYSIS=SKIPPED_BY_REQUEST")
    emit("UWORLD_RESOLUTION_ANALYSIS=SKIPPED_BY_REQUEST")
    emit("FUNCTION_BODY_TRACE=SKIPPED; this pass is limited to global xrefs and reflected property metadata")
    emit("METADATA_OFFSET_RULE=name-pointer slot +0x%X" % METADATA_OFFSET_DELTA)

    audit_global_slots()
    audit_property_context()
    audit_engine_name_presence()

    emit("")
    emit("=" * 104)
    emit("SUMMARY")
    emit("GLOBAL_SLOTS_FOUND=%d" % GLOBAL_SLOTS_FOUND)
    emit("GLOBAL_SLOT_INCOMING_XREFS=%d" % GLOBAL_SLOT_XREFS)
    emit("GLOBAL_SLOT_OWNER_FUNCTIONS_SAMPLED=%d" % GLOBAL_SLOT_OWNER_FUNCTIONS)
    emit("GLOBAL_SLOT_XREF_SAMPLE_LIMIT_PER_SYMBOL=%d" % MAX_GLOBAL_SLOT_XREFS)
    emit("GLOBAL_SLOT_XREF_SAMPLING_EXHAUSTIVE=NO")
    emit("GENGINE_CANDIDATE=qword_10D57B620")
    emit("GENGINE_IDENTITY=NOT_PROMOTED_UNTIL_FIELD_ACCESS_AND_OWNER_EVIDENCE_ARE_CORRELATED")
    emit("GAMEVIEWPORT_AND_GAMEINSTANCE_OFFSETS=SEE_REFLECTED_FIELD_RECORD_CONTEXT")
    emit("VIEW_PITCH_OFFSETS=0x3ACC_AND_0x3AD0_EXPECTED_CURRENT_BUILD_METADATA_MATCH")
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
