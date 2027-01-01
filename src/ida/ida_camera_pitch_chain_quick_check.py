#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Fast, standalone IDAPython check for the open-world camera object-chain metadata.

Why this is separate: ida_string_xref_audit.py is the reusable broad audit; its
camera profile scans many candidate functions, performs bounded call tracing,
and may decompile functions. This task only needs a quick pass over nine exact
reflected property names plus GWorld-related IDA names/strings. The existing
neznay IDA probes target GUObjectArray globals, core identity, or specific
FField registration paths; they do not check this camera-property/GWorld pair.

Run in the already-open Silver Palace IDB: IDA -> File -> Script file...
Read-only: IDB bytes, names, strings, xrefs and disassembly only.
No IDB edits, binary patches, process attachment, live-memory reads or writes.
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


# These are SDK Preview member-offset candidates. Matching a reflected record
# is useful evidence, but does not by itself prove the owning class.
TARGETS = {
    "OwningGameInstance": (0x2B0, "SDK Preview candidate"),
    "LocalPlayers": (0x38, "SDK Preview candidate"),
    "PlayerController": (0x30, "SDK Preview candidate"),
    "PlayerCameraManager": (0x348, "SDK Preview candidate"),
    "CameraCachePrivate": (0x1EB0, "SDK Preview candidate"),
    "POV": (0x10, "SDK Preview candidate"),
    "Rotation": (0x18, "SDK Preview candidate"),
    "ViewPitchMin": (0x3ACC, "current-build metadata reference; PlayerCameraManager owner"),
    "ViewPitchMax": (0x3AD0, "current-build metadata reference; PlayerCameraManager owner"),
}

# Established in the current-build IDA findings: the encoded property offset
# is stored at the name-pointer slot +0x30.
METADATA_OFFSET_DELTA = 0x30
MAX_PROPERTY_XREFS = 32
MAX_GWORLD_XREFS = 24
MAX_RELATED_NAMES = 100

REPORT_DIR = Path.home() / "SpTry2" / "reports" / "ida"
SENDER = Path.home() / "SpTry2" / "tools" / "send_ida_report.sh"
STAMP = datetime.datetime.now().strftime("%Y%m%d_%H%M%S_%f")


def build_label():
    root = Path(idc.get_root_filename() or "unknown").stem
    match = re.search(r"(?<!\d)(\d+\.\d+\.\d+\.\d+)(?!\d)", root)
    return match.group(1) if match else "unknown"


OUTPUT = REPORT_DIR / (build_label() + "_CameraPitch_Audit_" + STAMP + ".txt")
LINES = []


def emit(value=""):
    line = str(value)
    LINES.append(line)
    print(line)


def read_qword(ea):
    try:
        raw = ida_bytes.get_bytes(int(ea), 8)
    except Exception:
        return None
    if raw is None or len(raw) != 8:
        return None
    return int.from_bytes(bytes(raw), "little", signed=False)


def disasm(ea):
    try:
        return idc.generate_disasm_line(int(ea), 0) or "<no disassembly>"
    except Exception as exc:
        return "<disassembly error: {0}>".format(type(exc).__name__)


def owner(ea):
    try:
        func = ida_funcs.get_func(int(ea))
    except Exception:
        func = None
    if func is None:
        return "<no function>"
    name = idc.get_func_name(func.start_ea) or "<unnamed>"
    return "0x{0:X}-0x{1:X} {2}".format(func.start_ea, func.end_ea, name)


def is_code_xref(ref):
    try:
        return bool(ref.iscode)
    except Exception:
        return int(getattr(ref, "type", 0)) >= 16


def collect_strings():
    found = {name: [] for name in TARGETS}
    gworld = []
    for item in idautils.Strings():
        try:
            value = str(item)
            ea = int(item.ea)
        except Exception:
            continue
        if value in found:
            found[value].append(ea)
        if "gworld" in value.lower():
            gworld.append((ea, value))
    for values in found.values():
        values.sort()
    gworld.sort(key=lambda row: row[0])
    return found, gworld


def audit_property(field, expected, basis, string_eas):
    emit("")
    emit("FIELD={0} EXPECTED_OFFSET=0x{1:X} BASIS={2}".format(field, expected, basis))
    if not string_eas:
        emit("  PROPERTY_STRING=NOT_FOUND")
        return 0, 0

    records_seen = set()
    matches = 0
    xref_count = 0
    for string_ea in string_eas:
        try:
            refs = list(idautils.XrefsTo(string_ea, 0))
        except Exception as exc:
            emit("  XREF_ENUM_ERROR ea=0x{0:X} error={1}:{2}".format(
                string_ea, type(exc).__name__, exc
            ))
            continue

        emit("  STRING_EA=0x{0:X} XREFS={1}".format(string_ea, len(refs)))
        for ref in refs[:MAX_PROPERTY_XREFS]:
            xref_count += 1
            source = int(ref.frm)
            code = is_code_xref(ref)
            emit("    XREF from=0x{0:X} code={1} owner={2} instruction={3}".format(
                source, "YES" if code else "NO", owner(source), disasm(source)
            ))
            if code:
                continue

            slot = source & ~7
            name_pointer = read_qword(slot)
            if name_pointer != string_ea:
                emit("      NAME_POINTER_SLOT=0x{0:X} value={1} MATCH=NO".format(
                    slot,
                    "UNREADABLE" if name_pointer is None else "0x{0:X}".format(name_pointer)
                ))
                continue

            encoded_ea = slot + METADATA_OFFSET_DELTA
            encoded = read_qword(encoded_ea)
            if encoded is None:
                emit("      NAME_POINTER_SLOT=0x{0:X} OFFSET_QWORD=0x{1:X} UNREADABLE".format(
                    slot, encoded_ea
                ))
                continue
            offset = (encoded >> 16) & 0xFFFF
            marker = encoded & 0xFFFF
            key = (slot, encoded)
            if key in records_seen:
                continue
            records_seen.add(key)
            matched = offset == expected
            matches += int(matched)
            emit(
                "      NAME_POINTER_SLOT=0x{0:X} OFFSET_QWORD=0x{1:X} "
                "RAW=0x{2:016X} OFFSET=0x{3:X} MARKER=0x{4:X} MATCH={5}".format(
                    slot, encoded_ea, encoded, offset, marker,
                    "YES" if matched else "NO"
                )
            )
        if len(refs) > MAX_PROPERTY_XREFS:
            emit("    XREFS_TRUNCATED shown={0} total={1}".format(
                MAX_PROPERTY_XREFS, len(refs)
            ))

    emit("  UNIQUE_METADATA_RECORDS={0} EXPECTED_OFFSET_MATCHES={1}".format(
        len(records_seen), matches
    ))
    return matches, xref_count


def audit_gworld(gworld_strings):
    emit("")
    emit("=== GWORLD STRING REFERENCES ===")
    if not gworld_strings:
        emit("GWORLD_LITERAL_STRINGS=NOT_FOUND")
    for string_ea, value in gworld_strings[:MAX_RELATED_NAMES]:
        emit("GWORLD_STRING ea=0x{0:X} value={1!r}".format(string_ea, value))
        try:
            refs = list(idautils.XrefsTo(string_ea, 0))
        except Exception as exc:
            emit("  XREF_ENUM_ERROR={0}:{1}".format(type(exc).__name__, exc))
            continue
        emit("  XREFS={0}".format(len(refs)))
        for ref in refs[:MAX_GWORLD_XREFS]:
            source = int(ref.frm)
            emit("  XREF from=0x{0:X} code={1} owner={2} instruction={3}".format(
                source,
                "YES" if is_code_xref(ref) else "NO",
                owner(source),
                disasm(source)
            ))
        if len(refs) > MAX_GWORLD_XREFS:
            emit("  XREFS_TRUNCATED shown={0} total={1}".format(
                MAX_GWORLD_XREFS, len(refs)
            ))

    emit("")
    emit("=== GWORLD / WORLD / CAMERA IDA NAMES ===")
    exact_gworld = []
    related = []
    needles = ("gworld", "getworld", "getgameinstance",
               "getplayercameramanager", "getviewrotation", "worldcontext")
    try:
        for ea, name in idautils.Names():
            text = str(name)
            lower = text.lower()
            if "gworld" in lower:
                exact_gworld.append((int(ea), text))
            elif any(needle in lower for needle in needles[1:]):
                related.append((int(ea), text))
    except Exception as exc:
        emit("NAME_ENUM_ERROR={0}:{1}".format(type(exc).__name__, exc))

    emit("NAMED_GWORLD_SYMBOLS={0}".format(len(exact_gworld)))
    for ea, name in exact_gworld[:MAX_RELATED_NAMES]:
        emit("  SYMBOL ea=0x{0:X} name={1}".format(ea, name))
    if len(exact_gworld) > MAX_RELATED_NAMES:
        emit("  SYMBOLS_TRUNCATED shown={0} total={1}".format(
            MAX_RELATED_NAMES, len(exact_gworld)
        ))

    emit("RELATED_WORLD_CAMERA_SYMBOLS={0}".format(len(related)))
    for ea, name in related[:MAX_RELATED_NAMES]:
        emit("  SYMBOL ea=0x{0:X} name={1}".format(ea, name))
    if len(related) > MAX_RELATED_NAMES:
        emit("  SYMBOLS_TRUNCATED shown={0} total={1}".format(
            MAX_RELATED_NAMES, len(related)
        ))
    return len(exact_gworld), len(gworld_strings)


def main():
    emit("SILVER PALACE — QUICK CAMERA CHAIN / GWORLD IDA CHECK")
    emit("=" * 88)
    emit("DATABASE=" + str(idc.get_root_filename()))
    emit("INPUT_PATH=" + str(ida_nalt.get_input_file_path()))
    emit("IMAGEBASE=0x{0:X}".format(ida_nalt.get_imagebase()))
    emit("REPORT=" + str(OUTPUT))
    emit("IDB_MODIFICATION=NO")
    emit("EXECUTABLE_PATCH=NO")
    emit("PROCESS_ATTACH=NO")
    emit("LIVE_MEMORY_READ=NO")
    emit("GAME_MEMORY_WRITE=NO")
    emit("")

    strings, gworld_strings = collect_strings()
    emit("=== REFLECTED PROPERTY OFFSETS ===")
    total_matches = 0
    total_xrefs = 0
    for field, (expected, basis) in TARGETS.items():
        matches, xrefs = audit_property(field, expected, basis, strings[field])
        total_matches += matches
        total_xrefs += xrefs

    named_gworld_count, gworld_string_count = audit_gworld(gworld_strings)

    emit("")
    emit("=== SUMMARY ===")
    emit("TARGET_FIELDS={0}".format(len(TARGETS)))
    emit("PROPERTY_XREFS={0}".format(total_xrefs))
    emit("EXPECTED_METADATA_OFFSET_MATCHES={0}".format(total_matches))
    emit("GWORLD_NAMED_SYMBOLS={0}".format(named_gworld_count))
    emit("GWORLD_LITERAL_STRINGS={0}".format(gworld_string_count))
    emit("OWNER_VALIDATION=NOT_PERFORMED_FOR_SDK_CANDIDATE_FIELDS")
    emit("GWorld_GLOBAL_ADDRESS=NOT_RESOLVED_BY_NAME_SEARCH_ALONE")
    emit("STATIC_IDB_ONLY=YES")
    emit("AUDIT_STATUS=COMPLETE")


def run_and_save_report():
    if not REPORT_DIR.is_dir():
        print("REPORT_WRITE_STATUS=FAILED")
        print("REPORT_DIR_NOT_FOUND=" + str(REPORT_DIR))
        return
    if OUTPUT.exists():
        print("REPORT_WRITE_STATUS=REFUSED_EXISTING_FILE")
        print("REPORT_PATH=" + str(OUTPUT))
        return

    execution = "PASS"
    try:
        main()
    except Exception:
        execution = "FAILED"
        emit("SCRIPT_RUNTIME_ERROR=YES")
        emit(traceback.format_exc())
        emit("AUDIT_STATUS=ERROR")

    report_text = "\n".join(LINES) + "\n"
    try:
        OUTPUT.write_text(report_text, encoding="utf-8")
        print("REPORT_PATH=" + str(OUTPUT))
        print("REPORT_BYTES={0}".format(OUTPUT.stat().st_size))
        print("REPORT_WRITE_STATUS=PASS")
    except Exception as exc:
        print("REPORT_WRITE_STATUS=FAILED")
        print("REPORT_WRITE_ERROR={0}:{1}".format(type(exc).__name__, exc))
        return

    print("SCRIPT_EXECUTION_STATUS=" + execution)
    if execution != "PASS":
        print("REPORT_TRANSFER_STATUS=SKIPPED_INCOMPLETE_REPORT")
        return

    if not SENDER.is_file():
        print("REPORT_TRANSFER_STATUS=SKIPPED_SENDER_NOT_FOUND")
        print("EXPECTED_SENDER=" + str(SENDER))
        return

    print("REPORT_TRANSFER_START=" + str(SENDER))
    try:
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
        print("REPORT_TRANSFER_STATUS={0}".format(
            "PASS" if transfer.returncode == 0 else "FAILED"
        ))
        print("REPORT_TRANSFER_EXIT={0}".format(transfer.returncode))
    except Exception:
        print("REPORT_TRANSFER_STATUS=FAILED")
        print(traceback.format_exc())


if __name__ == "__main__":
    run_and_save_report()
