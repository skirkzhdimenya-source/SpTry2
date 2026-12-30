# IDAPython read-only verifier for the Silver Palace texture-pool setup.
# Run in the open IDA database: File -> Script file...
# It reads IDB bytes/disassembly only. It does not patch code or change IDB metadata.

import contextlib
import datetime
import io
import re
import subprocess
import traceback
from pathlib import Path

import ida_bytes
import ida_funcs
import ida_nalt
import idautils
import idc

PREFERRED_IMAGE_BASE = 0x100000000
OUTPUT_DIR = Path.home() / "SpTry2" / "reports" / "ida"
STAMP = datetime.datetime.now().strftime("%Y%m%d_%H%M%S_%f")


def report_build_label():
    try:
        database_name = Path(idc.get_root_filename() or "").stem
    except Exception:
        database_name = ""
    match = re.search(r"(?<!\d)(\d+\.\d+\.\d+\.\d+)(?!\d)", database_name)
    return match.group(1) if match else "unknown"


OUTPUT = OUTPUT_DIR / (report_build_label() + "_TexturePoolSiteConfirmation_" + STAMP + ".txt")

FUNC_VA = 0x107D77044
ZERO_MOV_VA = 0x107D777F4
ZERO_BRANCH_VA = 0x107D777F8
ARRAY_ADRP_VA = 0x107D77808
ARRAY_LDR_VA = 0x107D7780C
TBNZ_VA = 0x107D77814
SELECTOR_CALL_VA = 0x107D77818
INDEX_EOR_VA = 0x107D7781C
POOL_LOAD_VA = 0x107D77820
POOL_SHIFT_VA = 0x107D77824
POOL_STORE_VA = 0x107D77828

EXPECTED = {
    POOL_LOAD_VA: bytes.fromhex("88 7B A8 B8"),   # LDRSW X8, [X28, X8, LSL #2]
    POOL_SHIFT_VA: bytes.fromhex("09 AD 6C D3"),  # LSL X9, X8, #0x14
    POOL_STORE_VA: bytes.fromhex("49 B7 00 F9"),  # STR X9, [X26, #0x168]
}


def ea(va):
    return va + ida_nalt.get_imagebase() - PREFERRED_IMAGE_BASE


def disasm(address):
    return idc.generate_disasm_line(address, 0) or "<no instruction / undecoded>"


def mnemonic(address):
    return (idc.print_insn_mnem(address) or "").upper()


def raw_bytes(address, size=4):
    value = ida_bytes.get_bytes(address, size)
    return value.hex(" ").upper() if value else "<unmapped>"


def show(va, label):
    address = ea(va)
    print("{0:#018x}  {1:<27} bytes=[{2}]  {3}".format(
        va, label, raw_bytes(address), disasm(address)
    ))
    return address


def main():
    imagebase = ida_nalt.get_imagebase()
    print("========== SILVER PALACE TEXTURE POOL CHECK ==========")
    print("IDB_PATH={0}".format(ida_nalt.get_input_file_path()))
    print("IDA_IMAGEBASE={0:#x}".format(imagebase))
    print("PREFERRED_IMAGEBASE={0:#x}".format(PREFERRED_IMAGE_BASE))
    print("VA_TO_EA_DELTA={0:+#x}".format(imagebase - PREFERRED_IMAGE_BASE))

    func_ea = ea(FUNC_VA)
    func = ida_funcs.get_func(func_ea)
    function_ok = func is not None and func.start_ea == func_ea
    if function_ok:
        print("FUNCTION={0} [{1:#x}..{2:#x})".format(
            idc.get_func_name(func.start_ea), func.start_ea, func.end_ea
        ))
    else:
        print("FUNCTION_NOT_DEFINED_AT={0:#x}".format(func_ea))
    print("CHECK_FUNCTION_START=" + ("PASS" if function_ok else "FAIL"))

    print("\n--- Control flow and pool-size data path ---")
    sites = [
        (ZERO_MOV_VA, "zero-index MOV"),
        (ZERO_BRANCH_VA, "branch to shared load"),
        (ARRAY_ADRP_VA, "fallback array ADRP"),
        (ARRAY_LDR_VA, "fallback array pointer load"),
        (TBNZ_VA, "fallback selector branch"),
        (SELECTOR_CALL_VA, "fallback selector call"),
        (INDEX_EOR_VA, "fallback index EOR"),
        (POOL_LOAD_VA, "selected pool MB load"),
        (POOL_SHIFT_VA, "MB to bytes shift"),
        (POOL_STORE_VA, "store pool byte count"),
    ]
    for address, label in sites:
        show(address, label)

    pool_ea = ea(POOL_LOAD_VA)
    shift_ea = ea(POOL_SHIFT_VA)
    store_ea = ea(POOL_STORE_VA)
    actual = {va: ida_bytes.get_bytes(ea(va), 4) for va in EXPECTED}
    for va, expected in EXPECTED.items():
        key = {POOL_LOAD_VA: "LDRSW", POOL_SHIFT_VA: "LSL", POOL_STORE_VA: "STR"}[va]
        got = actual[va]
        print("CHECK_{0}_BYTES={1}".format(key, "PASS" if got == expected else "FAIL"))
        print("  EXPECTED={0}".format(expected.hex(" ").upper()))
        print("  ACTUAL={0}".format(got.hex(" ").upper() if got else "<unmapped>"))

    chain_ok = (
        actual[POOL_LOAD_VA] == EXPECTED[POOL_LOAD_VA]
        and actual[POOL_SHIFT_VA] == EXPECTED[POOL_SHIFT_VA]
        and actual[POOL_STORE_VA] == EXPECTED[POOL_STORE_VA]
        and mnemonic(pool_ea) == "LDRSW"
        and mnemonic(shift_ea) == "LSL"
        and mnemonic(store_ea) == "STR"
    )
    print("CHECK_LDRSW_LSL_STR_CHAIN=" + ("PASS" if chain_ok else "FAIL"))

    zero_ea = ea(ZERO_MOV_VA)
    branch_ea = ea(ZERO_BRANCH_VA)
    tbnz_ea = ea(TBNZ_VA)
    eor_ea = ea(INDEX_EOR_VA)
    adrp_ea = ea(ARRAY_ADRP_VA)
    array_ldr_ea = ea(ARRAY_LDR_VA)
    zero_text = disasm(zero_ea).upper().replace(" ", "")
    branch_target = idc.get_operand_value(branch_ea, 0)
    tbnz_target = idc.get_operand_value(tbnz_ea, 2)
    eor_text = disasm(eor_ea).upper().replace(" ", "")

    zero_branch_ok = (
        mnemonic(zero_ea) == "MOV" and "X8" in zero_text and "#0" in zero_text
        and mnemonic(branch_ea) == "B" and branch_target == pool_ea
    )
    tbnz_ok = mnemonic(tbnz_ea) == "TBNZ" and tbnz_target == zero_ea
    eor_fallthrough_ok = (
        mnemonic(eor_ea) == "EOR" and "W8" in eor_text and "W0" in eor_text
        and eor_ea + 4 == pool_ea
    )
    array_setup_ok = mnemonic(adrp_ea) == "ADRP" and mnemonic(array_ldr_ea) == "LDR"

    print("CHECK_ARRAY_POINTER_SETUP_ADRP_LDR=" + ("PASS" if array_setup_ok else "FAIL"))
    print("CHECK_TBNZ_TO_ZERO_INDEX_BLOCK=" + ("PASS" if tbnz_ok else "FAIL"))
    print("CHECK_ZERO_INDEX_BRANCH_TO_LOAD=" + ("PASS" if zero_branch_ok else "FAIL"))
    print("CHECK_EOR_FALLTHROUGH_TO_LOAD=" + ("PASS" if eor_fallthrough_ok else "FAIL"))

    print("\nIncoming xrefs to pool load:")
    xrefs = list(idautils.XrefsTo(pool_ea, 0))
    if not xrefs:
        print("  <none returned by IDA>")
    for ref in xrefs:
        print("  from {0:#x} type={1}  {2}".format(ref.frm, ref.type, disasm(ref.frm)))

    base_va = 0x10D53D540
    store_offset = 0x168
    global_va = base_va + store_offset
    print("\nStore target arithmetic:")
    print("  X26_BASE={0:#x}".format(base_va))
    print("  STR_OFFSET={0:#x}".format(store_offset))
    print("  EFFECTIVE_GLOBAL={0:#x} (expected qword_10D53D6A8)".format(global_va))
    print("  IDA_GLOBAL_NAME={0}".format(idc.get_name(ea(global_va)) or "<unnamed>"))

    print("\nRelevant globals from the supplied decompile:")
    for address, label in [
        (0x10D53D6B0, "PoolSizeVRAMPercentage storage (dword)"),
        (0x10D53D6A8, "pool size in bytes (qword)"),
        (0x10D473AB0, "fallback pool-size array pointer"),
    ]:
        mapped = ea(address)
        print("  {0:#x} {1:<42} name={2} bytes={3}".format(
            address, label, idc.get_name(mapped) or "<unnamed>", raw_bytes(mapped, 8)
        ))

    print("\n--- Nearby instructions ---")
    for address in range(0x107D77750, 0x107D7783C, 4):
        marker = "  <== POOL LOAD" if address == POOL_LOAD_VA else ""
        print("  {0:#018x}  {1}{2}".format(ea(address), disasm(ea(address)), marker))

    overall = all([
        function_ok, chain_ok, zero_branch_ok, tbnz_ok,
        eor_fallthrough_ok, array_setup_ok
    ])
    print("\nTEXTURE_POOL_SITE_CONFIRMATION=" + ("PASS" if overall else "FAIL"))
    print("READ_ONLY=YES (IDB bytes/disassembly read only; no IDB or binary writes)")
    print("=======================================================")


def run_and_save_report():
    buffer = io.StringIO()
    execution = "PASS"
    with contextlib.redirect_stdout(buffer):
        try:
            main()
        except Exception:
            execution = "FAIL"
            print("SCRIPT_RUNTIME_ERROR=YES")
            traceback.print_exc()

    report = buffer.getvalue()
    print(report, end="")
    try:
        if not OUTPUT_DIR.is_dir():
            raise FileNotFoundError("Established IDA report directory is missing: " + str(OUTPUT_DIR))
        if OUTPUT.exists():
            raise FileExistsError("Refusing to overwrite: " + str(OUTPUT))
        report += "\nSCRIPT_EXECUTION_STATUS=" + execution + "\n"
        report += "READ_ONLY=YES\n"
        report += "REPORT_PATH=" + str(OUTPUT) + "\n"
        report += "REPORT_WRITE_STATUS=PASS\n"
        OUTPUT.write_text(report, encoding="utf-8")
        print("SCRIPT_EXECUTION_STATUS=" + execution)
        print("REPORT_PATH=" + str(OUTPUT))
        print("REPORT_WRITE_STATUS=PASS")
        print("IDA_REPORT_COMPLETE=YES")
        sender = Path.home() / "SpTry2" / "tools" / "send_ida_report.sh"
        if sender.is_file():
            print("REPORT_TRANSFER_START=" + str(sender))
            try:
                transfer = subprocess.run(
                    ["/bin/bash", str(sender), str(OUTPUT)],
                    text=True,
                    encoding="utf-8",
                    errors="replace",
                    capture_output=True,
                    check=False,
                )
                if transfer.stdout:
                    safe_stdout = transfer.stdout.encode("ascii", errors="backslashreplace").decode("ascii")
                    print(safe_stdout, end="" if safe_stdout.endswith("\\n") else "\\n")
                if transfer.stderr:
                    print("REPORT_TRANSFER_STDERR_BEGIN")
                    safe_stderr = transfer.stderr.encode("ascii", errors="backslashreplace").decode("ascii")
                    print(safe_stderr, end="" if safe_stderr.endswith("\\n") else "\\n")
                    print("REPORT_TRANSFER_STDERR_END")
                if transfer.returncode == 0:
                    print("REPORT_TRANSFER_STATUS=PASS")
                else:
                    print("REPORT_TRANSFER_STATUS=FAILED EXIT_CODE=%d" % transfer.returncode)
            except Exception:
                print("REPORT_TRANSFER_STATUS=FAILED")
                print(traceback.format_exc())
        else:
            print("REPORT_TRANSFER_STATUS=SKIPPED SENDER_NOT_FOUND=" + str(sender))
    except Exception as exc:
        print("SCRIPT_EXECUTION_STATUS=" + execution)
        print("REPORT_PATH=" + str(OUTPUT))
        print("REPORT_WRITE_STATUS=FAILED")
        print("REPORT_WRITE_ERROR=" + repr(exc))
        print("IDA_REPORT_COMPLETE=NO")


if __name__ == "__main__":
    run_and_save_report()
