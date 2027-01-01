# Reusable read-only IDAPython audit with camera-pitch and FPS/texture profiles.
# Extension rationale: the existing string audit found FPS and t.MaxFPS references,
# but did not trace the iOS frame-pacer function, its object initializer, or vtable call.
# This extension reuses that audit rather than adding a second overlapping IDA tool.
# Run in the open Silver Palace IDA database: File -> Script file...
# It reads IDB strings, xrefs, instructions, and optional pseudocode only.
# It does not patch executable bytes or alter IDB metadata.

import datetime
import itertools
import re
import subprocess
import time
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

try:
    import ida_kernwin
except Exception:
    ida_kernwin = None


OUTPUT_DIR = Path.home() / "SpTry2" / "reports" / "ida"
STAMP = datetime.datetime.now().strftime("%Y%m%d_%H%M%S_%f")


def report_build_label():
    try:
        database_name = Path(idc.get_root_filename() or "").stem
    except Exception:
        database_name = ""
    match = re.search(r"(?<!\d)(\d+\.\d+\.\d+\.\d+)(?!\d)", database_name)
    return match.group(1) if match else "unknown"


AUDIT_PROFILE = "camera_pitch"  # Set to "full" for the previous FPS/texture audit.
REPORT_TOPIC = {"camera_pitch": "CameraPitch_Audit", "full": "FPS_TextureStreaming_Audit"}.get(AUDIT_PROFILE, "Invalid_Audit")
OUTPUT = OUTPUT_DIR / (report_build_label() + "_" + REPORT_TOPIC + "_" + STAMP + ".txt")

# Reusable filter: edit this expression for another investigation.
SEARCH_PATTERN_TEXT = (
    r"(FPS|frame.?rate|frame.?pace|framepacer|maxfps|"
    r"FrameRateLock|bEnableDynamicMaxFPS|MaxRefreshRate|"
    r"r\.setframepace|rhi\.|SyncInterval|VSync|FrameRateLock=|t\.MaxFPS|FrameRateLimit|"
    r"PreferredFrameRate|MaximumFramesPerSecond|"
    r"CADisableMinimumFrameDurationOnPhone|IOSRuntimeSettings|"
    r"FPlatformRHIFramePacer|FIOSPlatformRHIFramePacer|"
    r"FramePacing|FramePacer|FrameRateManager|"
    r"sp\.PlayerStateOptimization|PlayerStateOptimization|"
    r"Enable player state driven CVar optimization|LogPlayerStateOptimization|"
    r"r\.Streaming\.(MipBias|PoolSize|UsePerTextureBias|FullyLoadUsedTextures)|"
    r"r\.MipMapLODBias|r\.HighQualityLightMaps|"
    r"r\.ScreenPercentage|r\.MobileContentScaleFactor|r\.DynamicRes\.OperationMode|"
    r"TextureLODGroups|MaxLODSizeMobile|MaxLODSize|"
    r"TextureStreaming|StreamingManagerTexture|FStreamingManagerTexture|IStreamingManager|"
    r"TexturePool|Texture Pool|TextureMemory|Texture Memory|"
    r"WantedMips|RequiredMips|ResidentMips|RequestedMips|"
    r"NumWantingTextures|NumStreamingTextures|"
    r"GetTextureMemory|GetTexturePoolSize|GetTextureMemoryStats|GetTextureGroupMemoryStats|"
    r"GetMemoryStats|StreamingMemory|TextureStreamingStats|TextureStreamingBuildInfo|"
    r"STAT_TexturePool|STAT_Streaming|stat streaming|stat texturegroup|"
    r"30.?fps|45.?fps|60.?fps|120.?fps|"
    r"UDeviceProfileManager|FDeviceProfile|DeviceProfileManager|DeviceProfileSelector|"
    r"DeviceProfileName|BaseProfileName|GetActiveProfileName|GetActiveProfile|DeviceProfile|"
    r"ScalabilityGroups|Scalability|"
    r"sg\.(ResolutionQuality|ViewDistanceQuality|AntiAliasingQuality|ShadowQuality|"
    r"PostProcessQuality|TextureQuality|EffectsQuality|FoliageQuality|ShadingQuality|"
    r"GlobalIlluminationQuality|ReflectionQuality)|"
    r"C_GraphicsSetting|GraphicsSetting|DeviceProcessedName|LevelSetting|MappingLevel|EnableRT|"
    r"r\.(MobileHDR|MobileMSAA|MobileContentScaleFactor|Mobile\.ShadingPath|"
    r"MaxAnisotropy|ViewDistanceScale|StaticMeshLODDistanceScale|SkeletalMeshLODBias|"
    r"LandscapeLODBias|Shadow\.MaxResolution|Shadow\.CSM\.MaxCascades|Shadow\.DistanceScale|"
    r"BloomQuality|DepthOfFieldQuality|MotionBlurQuality|AmbientOcclusionLevels|"
    r"SSR\.Quality|VolumetricFog|RefractionQuality)|foliage\.LODDistanceScale)"
)

DEVICE_GRAPHICS_PRIORITY_TEXT = (
    r"(?:UDeviceProfileManager|FDeviceProfile|DeviceProfileManager|"
    r"DeviceProfileSelector|DeviceProfileName|BaseProfileName|"
    r"GetActiveProfileName|GetActiveProfile|DeviceProfile|"
    r"ScalabilityGroups|Scalability|sg\.(?:ResolutionQuality|ViewDistanceQuality|"
    r"AntiAliasingQuality|ShadowQuality|PostProcessQuality|TextureQuality|"
    r"EffectsQuality|FoliageQuality|ShadingQuality|GlobalIlluminationQuality|"
    r"ReflectionQuality)|C_GraphicsSetting|GraphicsSetting|DeviceProcessedName|"
    r"LevelSetting|MappingLevel|EnableRT|r\.(?:MobileHDR|MobileMSAA|"
    r"MobileContentScaleFactor|Mobile\.ShadingPath|MaxAnisotropy|ViewDistanceScale|"
    r"StaticMeshLODDistanceScale|SkeletalMeshLODBias|LandscapeLODBias|"
    r"Shadow\.MaxResolution|Shadow\.CSM\.MaxCascades|Shadow\.DistanceScale|"
    r"BloomQuality|DepthOfFieldQuality|MotionBlurQuality|AmbientOcclusionLevels|"
    r"SSR\.Quality|VolumetricFog|RefractionQuality)|foliage\.LODDistanceScale)"
)

# Symbol names are resolved in the active IDB; no preferred EAs are baked into the script.
# These are the three CVar-related globals visible in the supplied InitFunc_10321 decompilation.
DATA_TARGET_SYMBOLS = (
    ("qword_10D3510A8", "t.MaxFPS registration object"),
    ("qword_10D3510B0", "t.MaxFPS value/interface object"),
    ("qword_10D3510B8", "t.MaxFPS accessor result"),
    ("qword_10D21E050", "iOS frame-pacer target object storage slot"),
    ("qword_10D21E0B8", "r.SetFramePace command object", 8),
    ("unk_10D242EA8", "rhi.EnableConsole120Fps registration object", 8),
    ("dword_10D53E540", "conditional one-shot 60-FPS reset state", 4),
    ("dword_10D53E544", "rhi.EnableConsole120Fps CVar storage", 4),
    ("qword_10D21E030", "r.vsync IConsoleVariable reference", 8),
    ("qword_10D21E040", "rhi.syncinterval IConsoleVariable reference", 8),
    ("qword_10D21E060", "iOS frame-pacer rate getter object", 8),
    ("qword_10D331390", "secondary rhi.syncinterval-related storage", 8),
    ("dword_10D06B860", "active iOS RHI sync interval", 4),
    ("dword_10D5387B0", "derived iOS preferred frame rate", 4),
    ("off_10B601F28", "r.SetFramePace command-object vtable pointer", 8),
    ("dword_10D0BEFF8", "claimed sp.PlayerStateOptimization enable flag; verify all xrefs", 4),
    ("qword_10D57ACA8", "claimed r.Streaming.PoolSize object/reference", 8),
    ("qword_10D57ACB0", "claimed r.Streaming.PoolSize scalar value candidate; role unverified", 4),
    ("qword_10D57AE58", "claimed r.Streaming.MipBias object/reference", 8),
    ("qword_10D57AE60", "claimed r.Streaming.MipBias float value candidate; role unverified", 4),
    ("qword_10D57AE70", "claimed r.Streaming.UsePerTextureBias object/reference", 8),
    ("qword_10D57AE78", "claimed r.Streaming.UsePerTextureBias scalar value candidate; role unverified", 4),
    ("qword_10D57AE88", "claimed r.Streaming.FullyLoadUsedTextures object/reference", 8),
    ("qword_10D57AE90", "claimed r.Streaming.FullyLoadUsedTextures scalar value candidate; role unverified", 4),
    ("qword_10D350288", "claimed r.HighQualityLightMaps object/reference", 8),
    ("qword_10D350290", "claimed r.HighQualityLightMaps scalar value candidate; role unverified", 4),
    ("qword_10D53D6A8", "texture-pool byte-count storage from the previously confirmed LDRSW/LSL/STR path", 8),
    ("dword_10D53D6B0", "TextureStreaming/PoolSizeVRAMPercentage value storage", 4),
    ("byte_10D53D898", "texture-pool fallback selector byte read before CMP #5", 1),
    ("qword_10D473AB0", "fallback texture-pool-size array pointer", 8),
)

MAX_XREFS_PER_DATA_SYMBOL = 512
MAX_DATA_BACKREFS = 64
MAX_XREFS_PER_DATA_FUNCTION = 512
MAX_MATCHED_STRINGS = 400
MAX_XREFS_PER_STRING = 100
MAX_CONTEXT_INSTRUCTIONS = 10
MAX_DECOMPILE_FUNCTIONS = 32

# Keep all requested static targets explicit in the report.
TEXTURE_STREAMING_TARGET_TERMS = (
    ("CVar r.Streaming.PoolSize", ("r.Streaming.PoolSize",)),
    ("CVar r.Streaming.MipBias", ("r.Streaming.MipBias",)),
    ("CVar r.MipMapLODBias", ("r.MipMapLODBias",)),
    ("CVar r.Streaming.UsePerTextureBias", ("r.Streaming.UsePerTextureBias",)),
    ("CVar r.Streaming.FullyLoadUsedTextures", ("r.Streaming.FullyLoadUsedTextures",)),
    ("CVar r.ScreenPercentage", ("r.ScreenPercentage",)),
    ("CVar r.MobileContentScaleFactor", ("r.MobileContentScaleFactor",)),
    ("CVar r.DynamicRes.OperationMode", ("r.DynamicRes.OperationMode",)),
    ("TextureLODGroups container", ("TextureLODGroups",)),
    ("TextureLODGroups field MaxLODSize", ("MaxLODSize",)),
    ("TextureLODGroups field LODBias", ("LODBias",)),
    ("TextureLODGroups field MaxLODSizeMobile", ("MaxLODSizeMobile",)),
    ("Streaming used/required memory and stats candidates", (
        "WantedMips", "RequiredMips", "ResidentMips", "RequestedMips",
        "NumWantingTextures", "NumStreamingTextures", "GetTextureMemory",
        "GetTexturePoolSize", "GetTextureMemoryStats", "GetTextureGroupMemoryStats",
        "GetMemoryStats", "StreamingMemory", "TextureMemory", "TexturePool",
        "TextureStreamingStats", "TextureStreamingBuildInfo", "STAT_TexturePool",
        "STAT_Streaming", "FStreamingManagerTexture", "IStreamingManager",
    )),
)

DEVICE_GRAPHICS_TARGET_TERMS = (
    ("Unreal DeviceProfile selection", (
        "UDeviceProfileManager", "FDeviceProfile", "DeviceProfileManager",
        "DeviceProfileSelector", "DeviceProfileName", "BaseProfileName",
        "GetActiveProfileName", "GetActiveProfile", "DeviceProfile",
    )),
    ("Unreal Scalability groups", (
        "ScalabilityGroups", "sg.ResolutionQuality", "sg.ViewDistanceQuality",
        "sg.AntiAliasingQuality", "sg.ShadowQuality", "sg.PostProcessQuality",
        "sg.TextureQuality", "sg.EffectsQuality", "sg.FoliageQuality",
        "sg.ShadingQuality", "sg.GlobalIlluminationQuality", "sg.ReflectionQuality",
    )),
    ("iOS/mobile renderer controls", (
        "r.MobileHDR", "r.MobileMSAA", "r.MobileContentScaleFactor",
        "r.Mobile.ShadingPath", "r.ScreenPercentage", "r.DynamicRes.OperationMode",
        "r.MaxAnisotropy",
    )),
    ("View distance and geometry LOD", (
        "r.ViewDistanceScale", "r.StaticMeshLODDistanceScale",
        "r.SkeletalMeshLODBias", "r.LandscapeLODBias", "foliage.LODDistanceScale",
    )),
    ("Shadow and post-process quality", (
        "r.Shadow.MaxResolution", "r.Shadow.CSM.MaxCascades",
        "r.Shadow.DistanceScale", "r.BloomQuality", "r.DepthOfFieldQuality",
        "r.MotionBlurQuality", "r.AmbientOcclusionLevels", "r.SSR.Quality",
        "r.VolumetricFog", "r.RefractionQuality",
    )),
    ("Silver Palace C_GraphicsSetting table linkage", (
        "C_GraphicsSetting", "GraphicsSetting", "DeviceProcessedName",
        "LevelSetting", "MappingLevel", "EnableRT",
    )),
)

# Symbol names are looked up in the active IDB; no build-specific EAs are embedded.
# These are the already observed frame-pacer path and its known callers.
FRAME_PACER_FUNCTION_SYMBOLS = (
    ("sub_1014921E4", "iOS frame-pacer rate selector"),
    ("sub_1014993B4", "first text-to-rate caller"),
    ("sub_101499460", "second text-to-rate caller"),
    ("sub_1019AFBE8", "conditional reset caller that requests 60"),
    ("sub_109E74C14", "guarded initializer for qword_10D21E050"),
    ("sub_107C079A8", "helper receiving &qword_10D21E050"),
    ("sub_100FB7490", "UTF-16 numeric-text conversion helper"),
    ("sub_10149D2C0", "implementation behind the guarded object-storage thunk"),
    ("sub_10149D244", "initializer dependency behind sub_107C07988"),
    ("sub_10149D27C", "initializer dependency behind sub_107C07994"),
    ("sub_107C0797C", "guarded-initializer request thunk"),
    ("sub_107C07988", "initializer dependency thunk"),
    ("sub_107C07994", "initializer dependency thunk"),
    ("sub_107C079AC", "guarded-initializer completion thunk"),
    ("sub_107C079A0", "guarded-initializer fast-path thunk"),
    ("InitFunc_528", "r.SetFramePace command registration"),
    ("InitFunc_1012", "rhi.EnableConsole120Fps registration and callback setup"),
    ("-[FIOSFramePacer run:]", "Objective-C FIOSFramePacer run method"),
    ("-[FIOSFramePacer signal:]", "Objective-C FIOSFramePacer signal method"),
    ("sub_101492034", "adjacent iOS frame-rate configuration helper"),
    ("sub_10149233C", "adjacent iOS frame-pacer settings helper"),
    ("sub_109E74B64", "guarded lookup for r.vsync"),
    ("sub_109E74BBC", "guarded lookup for rhi.syncinterval"),
    ("sub_109F22CE0", "secondary rhi.syncinterval reference path"),
    ("sub_107C07980", "guarded initializer request for frame-pacer getter"),
    ("sub_107C079B0", "console-manager wrapper used by CVar lookups"),
    ("sub_107C079A4", "console-variable lookup by exact name"),
    ("sub_107C079C0", "console-variable post-lookup helper"),
    ("sub_107C0799C", "console-variable pointer storage helper"),
    ("GameUserSettings::execGetFramePace", "GameUserSettings frame-pacer getter"),
)
TRACE_DIRECT_HELPER_PARENT_SYMBOLS = (
    "sub_109E74C14", "sub_107C079A8", "sub_107C07988", "sub_107C07994",
    "sub_109E74B64", "sub_109E74BBC",
)

# Focused player-state quality optimization trace requested after the FPS fix.
# The symbols and globals are resolved by name in the active IDB; no writes are made.
QUALITY_OPTIMIZATION_FUNCTION_SYMBOLS = (
    ("sub_1047242C0", "player-state optimization tick / enable-gate branch"),
    ("sub_104721500", "player-state quality-tier selection"),
    ("sub_1047258C4", "player-state CVar profile application path A"),
    ("sub_104722B1C", "player-state CVar profile application path B"),
    ("sub_104722054", "CVar special-value reader used when vtable+72 returns nonzero"),
    ("sub_104735444", "base-CVar restoration preparation helper"),
    ("sub_104735610", "claimed base-CVar restoration helper"),
)
MAX_FRAME_TRACE_CALLERS = 160
MAX_FRAME_TRACE_INSTRUCTIONS = 1800
MAX_FRAME_TRACE_DIRECT_HELPERS = 48
INDIRECT_CALL_MNEMONICS = (
    "BLR", "BLRAA", "BLRAB", "BLRAAZ", "BLRABZ",
)

trace_dumped_functions = set()
trace_direct_callees = {}
trace_indirect_call_count = 0
trace_slot90_candidate_count = 0

lines = []
discovered_functions = []
priority_functions = []
discovered_function_starts = set()
priority_function_starts = set()
data_xref_functions = []
string_match_records = []
texture_target_match_count = 0
device_graphics_target_match_count = 0



REPORT_HANDLE = None
REPORT_LINE_COUNT = 0
LAST_PROGRESS_TIME = 0.0
WAIT_BOX_VISIBLE = False


class AuditCancelled(Exception):
    pass


def flush_report():
    if REPORT_HANDLE is not None:
        REPORT_HANDLE.flush()


def add(value=""):
    global REPORT_LINE_COUNT
    text_value = str(value)
    if REPORT_HANDLE is None:
        lines.append(text_value)
        return
    REPORT_HANDLE.write(text_value + "\n")
    REPORT_LINE_COUNT += 1
    if REPORT_LINE_COUNT % 128 == 0:
        REPORT_HANDLE.flush()


def report_progress(stage, current=None, total=None, force=False):
    global LAST_PROGRESS_TIME, WAIT_BOX_VISIBLE
    now = time.monotonic()
    if not force and now - LAST_PROGRESS_TIME < 2.0:
        return
    LAST_PROGRESS_TIME = now
    if current is None:
        message = stage
    elif total is None:
        message = "%s: %d processed" % (stage, current)
    else:
        message = "%s: %d/%d" % (stage, current, total)
    print("[camera_pitch] " + message, flush=True)
    flush_report()
    if ida_kernwin is None:
        return
    try:
        if not WAIT_BOX_VISIBLE:
            ida_kernwin.show_wait_box(message)
            WAIT_BOX_VISIBLE = True
        else:
            ida_kernwin.replace_wait_box(message)
        if hasattr(ida_kernwin, "user_cancelled") and ida_kernwin.user_cancelled():
            raise AuditCancelled()
    except AuditCancelled:
        raise
    except Exception:
        pass


def hide_progress():
    global WAIT_BOX_VISIBLE
    if ida_kernwin is not None and WAIT_BOX_VISIBLE:
        try:
            ida_kernwin.hide_wait_box()
        except Exception:
            pass
    WAIT_BOX_VISIBLE = False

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
    if func[0] not in discovered_function_starts:
        discovered_function_starts.add(func[0])
        discovered_functions.append(func)
    if priority and func[0] not in priority_function_starts:
        priority_function_starts.add(func[0])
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

    # Prioritize device-profile / game graphics selectors and their quality CVar xrefs.
    device_graphics_priority = re.compile(DEVICE_GRAPHICS_PRIORITY_TEXT, re.IGNORECASE)
    # Keep the existing FPS and streaming targets in the same ranked string pass.
    quality_priority = re.compile(
        r"(?:PlayerStateOptimization|Enable player state driven CVar optimization|"
        r"LogPlayerStateOptimization|r\.Streaming\.|r\.MipMapLODBias|"
        r"r\.HighQualityLightMaps|r\.ScreenPercentage|r\.MobileContentScaleFactor|"
        r"r\.DynamicRes\.OperationMode|TextureLODGroups|MaxLODSizeMobile|"
        r"MaxLODSize|FStreamingManagerTexture|IStreamingManager|TextureStreaming|"
        r"WantedMips|RequiredMips|ResidentMips|GetTextureMemory|GetTexturePoolSize|"
        r"GetTextureMemoryStats|PoolSizeVRAMPercentage|"
        + DEVICE_GRAPHICS_PRIORITY_TEXT + r")",
        re.IGNORECASE,
    )
    matches.sort(key=lambda item: (0 if quality_priority.search(item[1]) else 1, item[0]))
    priority_matches = [item for item in matches if quality_priority.search(item[1])]
    ordinary_matches = [item for item in matches if not quality_priority.search(item[1])]
    emitted_matches = priority_matches + ordinary_matches[:max(0, MAX_MATCHED_STRINGS - len(priority_matches))]
    string_match_records[:] = matches
    add("ALL_IDA_STRINGS=%d" % len(strings))
    add("MATCHED_STRINGS=%d" % len(matches))
    add("PRIORITY_MATCHED_STRINGS=%d" % len(priority_matches))
    add("EMITTED_MATCHED_STRINGS=%d" % len(emitted_matches))
    add("SEARCH_PATTERN=" + SEARCH_PATTERN_TEXT)
    add("")

    for string_ea, value in emitted_matches:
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
                remember_function(func, priority=bool(device_graphics_priority.search(value)))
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

    if len(matches) > len(emitted_matches):
        add("MATCH_LIST_TRUNCATED=%d" % (len(matches) - len(emitted_matches)))
    return len(strings), len(matches)



def dump_device_graphics_target_summary():
    global device_graphics_target_match_count
    add("=" * 96)
    add("REQUESTED DEVICE-PROFILE / GRAPHICS-QUALITY TARGETS")
    add("SOURCE=ACTIVE_IDB_STRINGS_AND_STATIC_XREFS_ONLY")
    device_graphics_target_match_count = 0
    for target_label, terms in DEVICE_GRAPHICS_TARGET_TERMS:
        found = []
        lowered_terms = tuple(term.lower() for term in terms)
        for string_ea, value in string_match_records:
            if any(term.lower() in value.lower() for term in lowered_terms):
                found.append((string_ea, value))
        device_graphics_target_match_count += len(found)
        add("-" * 88)
        add("TARGET=%s | MATCHED_STRINGS=%d" % (target_label, len(found)))
        for string_ea, value in found:
            add("  FOUND_STRING EA=0x%X | %s" % (string_ea, clean(value, 1600)))
        if not found:
            add("  STATUS=NOT_FOUND_AS_IDB_STRING")
    add("")
    add("ACTIVE_UNREAL_DEVICE_PROFILE_NAME=NOT_READ")
    add("EFFECTIVE_DEVICE_PROFILE_CVARS=NOT_READ")
    add("SCALABILITY_GROUP_VALUES=NOT_READ")
    add("SILVER_PALACE_GRAPHICS_SETTING_SELECTED_ROW=NOT_READ")
    add("NOTE=The game C_GraphicsSetting table is separate evidence; do not assume it is Unreal DeviceProfile.")
    add("NEXT_EVIDENCE=Trace DeviceProfile selector and game table lookup xrefs; then add read-only runtime sampling.")
    add("")


def dump_texture_streaming_target_summary():
    global texture_target_match_count
    add("=" * 96)
    add("REQUESTED TEXTURE-STREAMING / DEVICE-PROFILE TARGETS")
    add("SOURCE=ACTIVE_IDB_STRINGS_AND_STATIC_XREFS_ONLY")
    texture_target_match_count = 0
    for target_label, terms in TEXTURE_STREAMING_TARGET_TERMS:
        found = []
        lowered_terms = tuple(term.lower() for term in terms)
        for string_ea, value in string_match_records:
            if any(term in value.lower() for term in lowered_terms):
                found.append((string_ea, value))
        texture_target_match_count += len(found)
        add("-" * 88)
        add("TARGET=%s | MATCHED_STRINGS=%d" % (target_label, len(found)))
        for string_ea, value in found:
            add("  FOUND_STRING EA=0x%X | %s" % (string_ea, clean(value, 1200)))
        if not found:
            add("  STATUS=NOT_FOUND_AS_IDB_STRING")
    add("")
    add("RUNTIME_CVAR_VALUES=NOT_READ")
    add("TEXTURE_LOD_GROUP_EFFECTIVE_CONFIG_VALUES=NOT_READ")
    add("USED_REQUIRED_STREAMING_MEMORY_RUNTIME_COUNTERS=NOT_READ")
    add("NEXT_EVIDENCE=Inspect emitted xrefs / callers / pseudocode; verify actual config source and runtime getter path.")
    add("")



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
    add("DIRECT INCOMING XREFS TO FPS / QUALITY / TEXTURE-STREAMING GLOBAL DATA SYMBOLS")
    add("XREF_API=idautils.XrefsTo(symbol_ea, 0)")
    add("SYMBOL_RESOLUTION=idc.get_name_ea_simple(name)")
    add("STATIC_BYTES_SOURCE=IDB_ONLY; NOT A RUNTIME VALUE")
    add("")

    resolved_symbols = 0
    total_xrefs = 0
    for target in DATA_TARGET_SYMBOLS:
        symbol_name, purpose = target[0], target[1]
        byte_count = int(target[2]) if len(target) > 2 else 8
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
            raw = ida_bytes.get_bytes(symbol_ea, byte_count)
        except Exception:
            raw = None
        if raw is not None and len(raw) == byte_count:
            value = int.from_bytes(raw, "little")
            if byte_count == 8:
                add("  IDB_STATIC_BYTES=%s IDB_STATIC_QWORD=0x%016X" % (raw.hex(), value))
            else:
                add("  IDB_STATIC_BYTES=%s IDB_STATIC_VALUE=0x%X SIZE=%d" % (raw.hex(), value, byte_count))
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
    add("PURPOSE=Find callers of CVar / texture-streaming global data references.")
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
    add("PSEUDOCODE FOR REMAINING DISCOVERED FUNCTIONS (FULL; NO CHARACTER LIMIT)")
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
    ordered = [item for item in ordered if item[0] not in trace_dumped_functions]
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
                add(body)
        except Exception:
            add("  DECOMPILE_ERROR")
            add(traceback.format_exc())



def dump_frame_pacer_function(function_ea, label):
    """Dump one function, its callers, direct callees, indirect calls and pseudocode."""
    global trace_indirect_call_count, trace_slot90_candidate_count

    func = ida_funcs.get_func(function_ea)
    if func is None:
        add("FRAME_TRACE_FUNCTION_NOT_DEFINED symbol_or_ea=%s label=%s" % (
            clean(function_ea), clean(label, 320)
        ))
        return set()

    start, end = func.start_ea, func.end_ea
    name = idc.get_func_name(start) or ("sub_%X" % start)
    if start in trace_dumped_functions:
        add("FRAME_TRACE_FUNCTION_ALREADY_DUMPED 0x%X %s" % (start, clean(name)))
        return set(trace_direct_callees.get(start, set()))

    trace_dumped_functions.add(start)
    remember_function((start, end, name), priority=True)
    add("=" * 104)
    add("TARGET FUNCTION TRACE: %s" % clean(label, 320))
    add("FUNCTION=0x%X-0x%X | %s | %s" % (
        start, end, clean(name, 320), segment_info(start)
    ))

    try:
        callers = sorted(set(int(x) for x in idautils.CodeRefsTo(start, False)))
    except Exception as exc:
        callers = []
        add("CALLER_ENUMERATION_ERROR=%s: %s" % (
            type(exc).__name__, clean(exc, 500)
        ))
    add("CODE_CALLERS=%d" % len(callers))
    for ref_ea in callers[:MAX_FRAME_TRACE_CALLERS]:
        caller = owner(ref_ea)
        if caller:
            add("  CALLER 0x%X | FUNC 0x%X-0x%X %s | %s" % (
                ref_ea, caller[0], caller[1], clean(caller[2], 320), disasm(ref_ea)
            ))
            if caller[0] != start:
                remember_function(caller, priority=True)
        else:
            add("  CALLER 0x%X | %s | %s" % (
                ref_ea, segment_info(ref_ea), disasm(ref_ea)
            ))
    if len(callers) > MAX_FRAME_TRACE_CALLERS:
        add("CALLERS_TRUNCATED=%d" % (len(callers) - MAX_FRAME_TRACE_CALLERS))

    try:
        items = list(idautils.FuncItems(start))
    except Exception as exc:
        items = []
        add("FUNCTION_ITEM_ENUMERATION_ERROR=%s: %s" % (
            type(exc).__name__, clean(exc, 500)
        ))

    direct_callees = {}
    tail_branch_targets = {}
    indirect_sites = []
    data_names = set()
    add("DISASSEMBLY")
    for index, insn_ea in enumerate(items[:MAX_FRAME_TRACE_INSTRUCTIONS]):
        mnemonic = (idc.print_insn_mnem(insn_ea) or "").upper()
        add("  0x%X  %s" % (insn_ea, disasm(insn_ea)))

        if mnemonic == "BL":
            try:
                targets = list(idautils.CodeRefsFrom(insn_ea, False))
            except Exception:
                targets = []
            for target_ea in targets:
                target_ea = int(target_ea)
                target_func = owner(target_ea)
                if target_func:
                    direct_callees[target_func[0]] = target_func
                else:
                    add("    DIRECT_CALL_TARGET=0x%X | %s" % (
                        target_ea, disasm(target_ea)
                    ))

        if mnemonic == "B":
            try:
                branch_targets = list(idautils.CodeRefsFrom(insn_ea, False))
            except Exception:
                branch_targets = []
            for target_ea in branch_targets:
                target_ea = int(target_ea)
                target_func = owner(target_ea)
                if target_func and target_func[0] != start:
                    tail_branch_targets[target_func[0]] = target_func
                elif not target_func:
                    add("    TAIL_BRANCH_TARGET=0x%X | %s" % (target_ea, disasm(target_ea)))

        if mnemonic in INDIRECT_CALL_MNEMONICS:
            indirect_sites.append((index, insn_ea, mnemonic))

        try:
            for data_ea in idautils.DataRefsFrom(insn_ea):
                data_name = idc.get_name(int(data_ea)) or ""
                if data_name:
                    data_names.add(data_name)
        except Exception:
            pass

    if len(items) > MAX_FRAME_TRACE_INSTRUCTIONS:
        add("DISASSEMBLY_TRUNCATED=%d" % (
            len(items) - MAX_FRAME_TRACE_INSTRUCTIONS
        ))

    add("DIRECT_CALL_TARGET_FUNCTIONS=%d" % len(direct_callees))
    for target_start, target_func in sorted(direct_callees.items()):
        add("  CALLEE 0x%X-0x%X %s" % (
            target_func[0], target_func[1], clean(target_func[2], 320)
        ))
    add("TAIL_BRANCH_TARGET_FUNCTIONS=%d" % len(tail_branch_targets))
    for target_start, target_func in sorted(tail_branch_targets.items()):
        add("  TAIL_BRANCH 0x%X-0x%X %s" % (
            target_func[0], target_func[1], clean(target_func[2], 320)
        ))
    add("REFERENCED_DATA_SYMBOLS=%d" % len(data_names))
    for data_name in sorted(data_names, key=str.lower):
        add("  DATA_SYMBOL " + clean(data_name, 320))

    add("INDIRECT_CALL_SITES=%d" % len(indirect_sites))
    for index, insn_ea, mnemonic in indirect_sites:
        lo = max(0, index - 12)
        hi = min(len(items), index + 3)
        context = [disasm(items[i]) for i in range(lo, hi)]
        context_text = "\n".join(context)
        slot_candidate = bool(re.search(
            r"(?:#|\+|,)\s*(?:0x0*90|144)\b",
            context_text,
            re.IGNORECASE
        ))
        trace_indirect_call_count += 1
        if slot_candidate:
            trace_slot90_candidate_count += 1
        add("  INDIRECT_CALL 0x%X %s | POSSIBLE_VTABLE_SLOT_0x90=%s" % (
            insn_ea, mnemonic, "YES" if slot_candidate else "NO"
        ))
        for context_ea in items[lo:hi]:
            marker = "  <== INDIRECT CALL" if context_ea == insn_ea else ""
            add("    0x%X  %s%s" % (
                context_ea, disasm(context_ea), marker
            ))

    if ida_hexrays is None:
        add("PSEUDOCODE=IDA_HEXRAYS_IMPORT_UNAVAILABLE")
    else:
        add("PSEUDOCODE")
        try:
            if not ida_hexrays.init_hexrays_plugin():
                add("  HEXRAYS_PLUGIN_NOT_INITIALIZED")
            else:
                pseudocode = ida_hexrays.decompile(start)
                if pseudocode is None:
                    add("  DECOMPILE_RETURNED_NONE")
                else:
                    body = str(pseudocode)
                    add(body)
        except Exception:
            add("  DECOMPILE_ERROR")
            add(traceback.format_exc())

    trace_direct_callees[start] = set(direct_callees) | set(tail_branch_targets)
    return set(trace_direct_callees[start])


def dump_frame_pacer_trace():
    add("=" * 104)
    add("AUTOMATIC iOS FRAME-PACER CALL / OBJECT TRACE")
    add("LOOKUP_MODE=IDA symbol names; no absolute EAs are configured")
    add("DATA_TARGET=qword_10D21E050")
    add("INDIRECT_CALL_SCAN=BLR-family; 0x90/144 context match is heuristic, not proof")
    add("")

    resolved = {}
    root_starts = set()
    for symbol_name, label in FRAME_PACER_FUNCTION_SYMBOLS:
        symbol_ea = resolve_symbol_ea(symbol_name)
        if symbol_ea is None:
            add("ROOT_SYMBOL_NOT_FOUND name=%s | %s" % (
                symbol_name, clean(label, 320)
            ))
            continue
        func = owner(symbol_ea)
        if func is None:
            add("ROOT_SYMBOL_NOT_A_FUNCTION name=%s | EA=0x%X | %s" % (
                symbol_name, symbol_ea, clean(label, 320)
            ))
            continue
        resolved[symbol_name] = func[0]
        root_starts.add(func[0])
        add("ROOT_SYMBOL_RESOLVED name=%s | EA=0x%X | FUNCTION=0x%X-0x%X %s" % (
            symbol_name, symbol_ea, func[0], func[1], clean(func[2], 320)
        ))
        dump_frame_pacer_function(symbol_ea, label)

    helper_candidates = {}
    for parent_symbol in TRACE_DIRECT_HELPER_PARENT_SYMBOLS:
        parent_start = resolved.get(parent_symbol)
        if parent_start is None:
            continue
        for helper_start in trace_direct_callees.get(parent_start, set()):
            helper_func = owner(helper_start)
            if helper_func and helper_start not in root_starts:
                helper_candidates[helper_start] = (
                    helper_func,
                    "one-hop direct callee of %s" % parent_symbol
                )

    add("=" * 104)
    add("ONE-HOP HELPERS OF THE GUARDED INITIALIZER / STORAGE HELPER")
    add("CANDIDATE_HELPER_FUNCTIONS=%d" % len(helper_candidates))
    selected_helpers = sorted(helper_candidates.items())[:MAX_FRAME_TRACE_DIRECT_HELPERS]
    for helper_start, (helper_func, label) in selected_helpers:
        dump_frame_pacer_function(helper_start, label)
    if len(helper_candidates) > MAX_FRAME_TRACE_DIRECT_HELPERS:
        add("HELPER_FUNCTIONS_TRUNCATED=%d" % (
            len(helper_candidates) - MAX_FRAME_TRACE_DIRECT_HELPERS
        ))

    add("FRAME_PACER_ROOT_SYMBOLS_CONFIGURED=%d" % len(FRAME_PACER_FUNCTION_SYMBOLS))
    add("FRAME_PACER_ROOT_SYMBOLS_RESOLVED=%d" % len(resolved))
    add("FRAME_PACER_FUNCTIONS_TRACED=%d" % len(trace_dumped_functions))
    add("FRAME_PACER_INDIRECT_CALLS=%d" % trace_indirect_call_count)
    add("FRAME_PACER_SLOT_0x90_CONTEXT_CANDIDATES=%d" % trace_slot90_candidate_count)
    add("")



def dump_player_state_optimization_trace():
    add("=" * 104)
    add("TARGETED PLAYER-STATE QUALITY / CVar OPTIMIZATION TRACE")
    add("PURPOSE=Verify sp.PlayerStateOptimization gate, profile writers, and base-value restore path")
    add("SCOPE=7 named functions plus incoming xrefs to 11 claimed globals")
    add("READ_ONLY=YES; no IDB or executable writes")
    add("")

    resolved = {}
    for symbol_name, label in QUALITY_OPTIMIZATION_FUNCTION_SYMBOLS:
        symbol_ea = resolve_symbol_ea(symbol_name)
        if symbol_ea is None:
            add("QUALITY_ROOT_SYMBOL_NOT_FOUND name=%s | %s" % (
                symbol_name, clean(label, 320)
            ))
            continue
        func = owner(symbol_ea)
        if func is None:
            add("QUALITY_ROOT_SYMBOL_NOT_A_FUNCTION name=%s | EA=0x%X | %s" % (
                symbol_name, symbol_ea, clean(label, 320)
            ))
            continue
        resolved[symbol_name] = func[0]
        add("QUALITY_ROOT_SYMBOL_RESOLVED name=%s | EA=0x%X | FUNCTION=0x%X-0x%X %s" % (
            symbol_name, symbol_ea, func[0], func[1], clean(func[2], 320)
        ))
        dump_frame_pacer_function(symbol_ea, label)

    add("QUALITY_OPTIMIZATION_ROOTS_CONFIGURED=%d" % len(QUALITY_OPTIMIZATION_FUNCTION_SYMBOLS))
    add("QUALITY_OPTIMIZATION_ROOTS_RESOLVED=%d" % len(resolved))
    add("QUALITY_OPTIMIZATION_FUNCTIONS_TRACED=%d" % len(resolved))
    add("QUALITY_OPTIMIZATION_UNRESOLVED_ROOTS=%d" % (
        len(QUALITY_OPTIMIZATION_FUNCTION_SYMBOLS) - len(resolved)
    ))
    add("")


CAMERA_PITCH_STRING_RE = re.compile(
    r"(?:PlayerCameraManager|SPPlayerCameraManager|ProcessViewRotation|LimitViewPitch|"
    r"LimitPitchMin|LimitPitchMax|UpdateViewRotation|RecoverViewRotation|"
    r"ViewPitchMin|ViewPitchMax|GetViewRotation|GetControlRotation|"
    r"GetPlayerViewPoint|ViewRotation|ControlRotation|DesiredRotation|"
    r"CameraManager|CameraView|AddPitchInput|AddYawInput|"
    r"SetControlRotation|PitchMin|PitchMax|"
    r"ClampPitchAngle|PovPitchLimit|PitchLimitRange|CameraCorrectPitchClamp|"
    r"SPCameraFocusComponent|DebugFocusTarget)", re.IGNORECASE
)
CAMERA_PITCH_FUNCTION_RE = re.compile(
    r"(?:SPPlayerCameraManager|UpdateViewRotation|RecoverViewRotation|"
    r"LimitPitchMin|LimitPitchMax|ProcessViewRotation|LimitViewPitch|"
    r"ViewPitchMin|ViewPitchMax|PlayerCameraManager|GetViewRotation|"
    r"GetControlRotation|GetPlayerViewPoint|SetControlRotation|"
    r"AddPitchInput|AddYawInput|ClampPitchAngle|PovPitchLimit|"
    r"CameraCorrectPitchClamp|SPCameraFocusComponent|DebugFocusTarget)",
    re.IGNORECASE
)
CAMERA_PITCH_FOCUS_STRING_RE = re.compile(
    r"(?:LimitPitchMin|LimitPitchMax|ViewPitchMin|ViewPitchMax|"
    r"UpdateViewRotation|RecoverViewRotation|SPPlayerCameraManager|"
    r"ClampPitchAngle|PovPitchLimit|PitchLimitRange|CameraCorrectPitchClamp|"
    r"SPCameraFocusComponent|DebugFocusTarget)",
    re.IGNORECASE
)
CAMERA_PITCH_FOCUS_FUNCTION_RE = re.compile(
    r"(?:SPPlayerCameraManager|UpdateViewRotation|RecoverViewRotation|"
    r"LimitPitchMin|LimitPitchMax|ClampPitchAngle|PovPitchLimit|"
    r"CameraCorrectPitchClamp|SPCameraFocusComponent|DebugFocusTarget)",
    re.IGNORECASE
)
CAMERA_PITCH_PRIORITY_FOCUS_STRING_RE = re.compile(
    r"(?:ClampPitchAngle|PovPitchLimit|CameraCorrectPitchClamp)",
    re.IGNORECASE
)
CAMERA_PITCH_OFFSETS = {
    0x40: "PovPitchLimit current-build reflected offset candidate #3; owner unresolved",
    0x80: "PovPitchLimit current-build reflected offset candidate #2; owner unresolved",
    0x100: "PovPitchLimit current-build reflected offset candidate #1; owner unresolved",
    0x290: "PrimitiveComponent bClampPitchAngle / bOverrideClampPitchAngle SDK Preview offset candidate",
    0x294: "PrimitiveComponent.ClampPitchAngleMin SDK Preview and current-build metadata offset",
    0x298: "PrimitiveComponent.ClampPitchAngleMax SDK Preview and current-build metadata offset",
    0x3ACC: "PlayerCameraManager.ViewPitchMin Offset_Internal candidate from SDK Preview 1.0.0.41",
    0x3AD0: "PlayerCameraManager.ViewPitchMax Offset_Internal candidate from SDK Preview 1.0.0.41",
}
# Keep the expensive all-__text exact sweep restricted to the two PlayerCameraManager
# fields. The smaller component/Pov candidates are checked only inside discovered
# camera/pitch-related functions and their selected direct callees.
CAMERA_PITCH_GLOBAL_EXACT_OFFSETS = {0x3ACC, 0x3AD0}
CAMERA_PITCH_OFFSET_MIN = 0x3AAC
CAMERA_PITCH_OFFSET_MAX = 0x3AF0

CAMERA_PITCH_MAX_STRINGS = 200
CAMERA_PITCH_MAX_STRING_XREFS = 20
CAMERA_PITCH_MAX_OPERAND_HITS = 240
CAMERA_PITCH_MAX_CONTEXTS = 48
CAMERA_PITCH_MAX_FUNCTIONS = 16
CAMERA_PITCH_MAX_HELPERS = 6
CAMERA_PITCH_MAX_OFFSET_SCAN_FUNCTIONS = 180
CAMERA_PITCH_MAX_OFFSET_SCAN_INSTRUCTIONS_PER_FUNCTION = 1200
CAMERA_PITCH_MAX_TRACE_INSTRUCTIONS = 400
CAMERA_PITCH_MAX_TRACE_CALLERS = 40
CAMERA_PITCH_MAX_DECOMPILE_FUNCTIONS = 16
CAMERA_PITCH_MAX_DATA_CHAIN_DEPTH = 2
CAMERA_PITCH_MAX_DATA_CHAIN_NODES = 24
CAMERA_PITCH_MAX_DATA_CHAIN_XREFS = 32
CAMERA_PITCH_MAX_FORWARD_METADATA_RECORDS = 24
CAMERA_PITCH_MAX_GLOBAL_EXACT_INSTRUCTIONS = 100000000
CAMERA_PITCH_MAX_GLOBAL_EXACT_STORED_HITS = 1000
CAMERA_PITCH_METADATA_OFFSET_DELTA = 0x30
CAMERA_PITCH_METADATA_NAME_SYMBOLS = {
    "aViewpitchmin": ("ViewPitchMin", 0x3ACC),
    "aViewpitchmax": ("ViewPitchMax", 0x3AD0),
    "aViewyawmin": ("ViewYawMin", 0x3AD4),
    "aViewyawmax": ("ViewYawMax", 0x3AD8),
    "aViewrollmin": ("ViewRollMin", 0x3ADC),
    "aViewrollmax": ("ViewRollMax", 0x3AE0),
    "aClamppitchangl": ("ClampPitchAngleMin", 0x294),
    "aClamppitchangl_0": ("ClampPitchAngleMax", 0x298),
    "aPovpitchlimit": ("PovPitchLimit", None),
}
CAMERA_PITCH_MAX_DECOMPILE_FUNCTION_BYTES = 0x10000
CAMERA_PITCH_STRONG_RE = re.compile(
    r"(?:SPPlayerCameraManager|UpdateViewRotation|RecoverViewRotation|"
    r"LimitPitchMin|LimitPitchMax|ProcessViewRotation|LimitViewPitch|"
    r"ViewPitchMin|ViewPitchMax|PlayerCameraManager)", re.IGNORECASE
)
camera_pitch_candidates = {}
camera_pitch_name_matches = set()
camera_pitch_offset_functions = set()
camera_pitch_offset_scanned = set()
camera_pitch_string_count = 0
camera_pitch_xref_count = 0
camera_pitch_string_hits = []
camera_pitch_data_chain_functions = set()
camera_pitch_metadata_code_functions = set()
camera_pitch_data_chain_root_count = 0
camera_pitch_data_chain_node_count = 0
camera_pitch_data_chain_xref_count = 0
camera_pitch_forward_metadata_tables_seen = set()
camera_pitch_forward_metadata_records_seen = set()
camera_pitch_forward_metadata_record_count = 0
camera_pitch_global_exact_offset_functions = set()
camera_pitch_global_exact_displacements = 0
camera_pitch_global_exact_immediates = 0
camera_pitch_global_exact_hit_count = 0
camera_pitch_global_exact_scan_complete = False
camera_pitch_metadata_field_offsets = {}
camera_pitch_exact_displacements = 0
camera_pitch_near_displacements = 0
camera_pitch_exact_immediates = 0
camera_pitch_near_immediates = 0


def add_camera_pitch_candidate(func, reason):
    if not func:
        return
    reasons = camera_pitch_candidates.setdefault(func[0], [])
    if reason not in reasons:
        reasons.append(reason)
    remember_function(func, priority=True)


def dump_camera_instruction_window(func, xref_ea, marker_label="XREF"):
    # Inspect only a small local address range, not the whole containing function.
    try:
        radius = MAX_CONTEXT_INSTRUCTIONS * 4
        lo = max(func[0], xref_ea - radius)
        hi = min(func[1], xref_ea + radius + 4)
        items = list(idautils.Heads(lo, hi))
    except Exception:
        items = []
    if not items:
        add("    INSTRUCTION_WINDOW=<unavailable>")
        return
    index = min(range(len(items)), key=lambda i: abs(items[i] - xref_ea))
    if abs(items[index] - xref_ea) > 16:
        add("    INSTRUCTION_WINDOW=<xref is not near an item head>")
        return
    begin = max(0, index - MAX_CONTEXT_INSTRUCTIONS)
    finish = min(len(items), index + MAX_CONTEXT_INSTRUCTIONS + 1)
    for ea in items[begin:finish]:
        marker = "  <== " + marker_label if ea == xref_ea else ""
        add("      0x%X  %s%s" % (ea, disasm(ea), marker))


def scan_camera_pitch_strings():
    global camera_pitch_string_count, camera_pitch_xref_count
    global camera_pitch_string_hits
    hits = []
    total_strings = 0
    report_progress("Enumerating IDB strings", force=True)
    try:
        for item in idautils.Strings():
            total_strings += 1
            if total_strings % 5000 == 0:
                report_progress("Enumerating IDB strings", total_strings)
            try:
                value = str(item)
                ea = int(item.ea)
            except Exception:
                continue
            if CAMERA_PITCH_STRING_RE.search(value):
                hits.append((ea, value))
    except AuditCancelled:
        raise
    except Exception:
        add("CAMERA_STRING_ENUMERATION_ERROR")
        add(traceback.format_exc())
        return 0

    hits.sort(key=lambda hit: (
        0 if CAMERA_PITCH_FOCUS_STRING_RE.search(hit[1]) else
        1 if CAMERA_PITCH_STRONG_RE.search(hit[1]) else 2,
        hit[0]
    ))
    camera_pitch_string_hits = list(hits)
    camera_pitch_string_count = len(hits)
    add("=" * 96)
    add("CAMERA / VIEW ROTATION / PITCH LIMIT STRINGS")
    add("ALL_IDA_STRINGS=%d MATCHED=%d EMITTED=%d" % (
        total_strings, len(hits), min(len(hits), CAMERA_PITCH_MAX_STRINGS)
    ))
    for index, (string_ea, value) in enumerate(hits[:CAMERA_PITCH_MAX_STRINGS], 1):
        if index % 20 == 0:
            report_progress("Resolving xrefs to camera strings", index, min(len(hits), CAMERA_PITCH_MAX_STRINGS))
        try:
            refs = list(itertools.islice(
                idautils.XrefsTo(string_ea, 0), CAMERA_PITCH_MAX_STRING_XREFS + 1
            ))
        except Exception as exc:
            refs = []
            add("XREF_ERROR 0x%X %s" % (string_ea, clean(exc, 300)))
        xrefs_truncated = len(refs) > CAMERA_PITCH_MAX_STRING_XREFS
        refs = refs[:CAMERA_PITCH_MAX_STRING_XREFS]
        add("-" * 72)
        add("STRING 0x%X XREFS_READ=%d TRUNCATED=%s VALUE=%s" % (
            string_ea, len(refs), xrefs_truncated, clean(value, 1000)
        ))
        for ref in refs:
            camera_pitch_xref_count += 1
            source_ea = int(ref.frm)
            func = owner(source_ea)
            add("  XREF 0x%X TYPE=%s CODE=%s %s" % (
                source_ea, xref_type_name(ref),
                bool(getattr(ref, "iscode", False)), disasm(source_ea)
            ))
            if func:
                add_camera_pitch_candidate(
                    func, "string xref %r at 0x%X" % (value, source_ea)
                )
                add("    FUNCTION=0x%X-0x%X %s" % (
                    func[0], func[1], clean(func[2], 280)
                ))
                dump_camera_instruction_window(func, source_ea, "CAMERA STRING XREF")
        if xrefs_truncated:
            add("  XREFS_OMITTED=AT_LEAST_1")
    if len(hits) > CAMERA_PITCH_MAX_STRINGS:
        add("MATCHED_STRINGS_OMITTED=%d" % (len(hits) - CAMERA_PITCH_MAX_STRINGS))
    add("STRINGS_ENUMERATED=%d" % total_strings)
    add("")
    report_progress("Camera string/xref pass complete", force=True)
    return total_strings


def scan_camera_pitch_function_names():
    hits = []
    named_items = 0
    report_progress("Scanning named IDB symbols", force=True)
    try:
        for ea, name in idautils.Names():
            named_items += 1
            if named_items % 10000 == 0:
                report_progress("Scanning named IDB symbols", named_items)
            if not CAMERA_PITCH_FUNCTION_RE.search(name or ""):
                continue
            func = owner(ea)
            if func:
                hits.append(func)
                camera_pitch_name_matches.add(func[0])
                add_camera_pitch_candidate(func, "IDB function-name match: " + clean(name, 180))
    except AuditCancelled:
        raise
    except Exception as exc:
        add("CAMERA_FUNCTION_NAME_ENUMERATION_ERROR=" + clean(exc, 400))
    unique = {func[0]: func for func in hits}
    ordered = [unique[key] for key in sorted(unique)]
    add("=" * 96)
    add("CAMERA / PITCH-RELATED NAMED FUNCTIONS=%d NAMED_IDB_ITEMS_SCANNED=%d" % (
        len(ordered), named_items
    ))
    for func in ordered:
        add("FUNCTION 0x%X-0x%X %s" % (
            func[0], func[1], clean(func[2], 320)
        ))
    add("")
    report_progress("Named-symbol pass complete", force=True)
    return len(ordered)


def dump_camera_pitch_data_record(slot_ea, label):
    seg = ida_segment.getseg(slot_ea)
    if seg is None:
        add("  DATA_RECORD_WINDOW=<no segment> EA=0x%X LABEL=%s" % (
            slot_ea, clean(label, 180)
        ))
        return
    center = int(slot_ea) & ~7
    first = max(seg.start_ea, center - 0x20)
    first = (first + 7) & ~7
    last = min(seg.end_ea, center + 0x28)
    add("  DATA_RECORD_WINDOW EA=0x%X LABEL=%s RANGE=0x%X-0x%X SOURCE=IDB_STATIC_BYTES" % (
        slot_ea, clean(label, 180), first, last
    ))
    for ea in range(first, last, 8):
        raw = ida_bytes.get_bytes(ea, 8)
        if raw is None or len(raw) != 8:
            continue
        value = int.from_bytes(raw, "little")
        target_name = idc.get_name(value) or ""
        target_seg = ida_segment.getseg(value)
        target_segment = idc.get_segm_name(value) if target_seg else ""
        add("    QWORD EA=0x%X RAW=%s VALUE=0x%016X NAME=%s TARGET_SEGMENT=%s" % (
            ea, raw.hex(), value, clean(target_name, 180),
            clean(target_segment, 80)
        ))
        if target_seg is not None and target_segment == "__text":
            target_func = owner(value)
            if target_func:
                camera_pitch_metadata_code_functions.add(target_func[0])
                camera_pitch_data_chain_functions.add(target_func[0])
                reason = "code pointer in %s metadata qword 0x%X -> 0x%X" % (
                    clean(label, 140), ea, value
                )
                add_camera_pitch_candidate(target_func, reason)
                add("      CODE_POINTER_CANDIDATE=0x%X FUNCTION=0x%X-0x%X %s" % (
                    value, target_func[0], target_func[1],
                    clean(target_func[2], 220)
                ))

    # In this generated metadata layout, a property's encoded offset is at
    # +0x30 from its name-pointer slot. Validate against adjacent properties.
    name_raw = ida_bytes.get_bytes(center, 8)
    if name_raw is not None and len(name_raw) == 8:
        name_ea = int.from_bytes(name_raw, "little")
        name_symbol = (idc.get_name(name_ea) or "").lower()
        field_info = CAMERA_PITCH_METADATA_NAME_SYMBOLS.get(name_symbol)
        if field_info:
            field_name, expected_offset = field_info
            offset_ea = center + CAMERA_PITCH_METADATA_OFFSET_DELTA
            offset_raw = ida_bytes.get_bytes(offset_ea, 8)
            if offset_raw is None or len(offset_raw) != 8:
                add("    REFLECTED_PROPERTY_OFFSET FIELD=%s STATUS=OFFSET_SLOT_UNAVAILABLE EA=0x%X" % (
                    field_name, offset_ea
                ))
            else:
                encoded = int.from_bytes(offset_raw, "little")
                actual_offset = (encoded >> 16) & 0xFFFF
                marker = encoded & 0xFFFF
                camera_pitch_metadata_field_offsets[field_name] = actual_offset
                if expected_offset is None:
                    add("    REFLECTED_PROPERTY_OFFSET FIELD=%s NAME_SYMBOL=%s NAME_SLOT=0x%X OFFSET_SLOT=0x%X RAW=%s VALUE=0x%016X CURRENT_BUILD_METADATA_OFFSET=0x%X MARKER=0x%X SDK_EXPECTATION=OWNER_AND_OFFSET_UNRESOLVED" % (
                        field_name, clean(name_symbol, 120), center, offset_ea,
                        offset_raw.hex(), encoded, actual_offset, marker
                    ))
                else:
                    add("    REFLECTED_PROPERTY_OFFSET FIELD=%s NAME_SYMBOL=%s NAME_SLOT=0x%X OFFSET_SLOT=0x%X RAW=%s VALUE=0x%016X ENCODED_OFFSET=0x%X MARKER=0x%X EXPECTED_SDK41=0x%X MATCH=%s" % (
                        field_name, clean(name_symbol, 120), center, offset_ea,
                        offset_raw.hex(), encoded, actual_offset, marker,
                        expected_offset, actual_offset == expected_offset
                    ))


def dump_camera_pitch_forward_metadata_records(table_ea, root_value):
    global camera_pitch_forward_metadata_record_count
    seg = ida_segment.getseg(table_ea)
    if seg is None or idc.get_segm_name(table_ea) != "__const":
        add("  FORWARD_METADATA_TABLE_SKIPPED=NO_CONST_SEGMENT EA=0x%X" % table_ea)
        return

    center = int(table_ea) & ~7
    table_key = center & ~0x3F
    if table_key in camera_pitch_forward_metadata_tables_seen:
        add("  FORWARD_METADATA_TABLE_ALREADY_EXPANDED=0x%X ROOT=%s" % (
            table_key, clean(root_value, 120)
        ))
        return
    camera_pitch_forward_metadata_tables_seen.add(table_key)

    # Include the parent/header qwords immediately preceding the sibling-pointer
    # array. The earlier window began at table_key + 8 and could miss its owner.
    header_first = max(seg.start_ea, table_key - 0x20)
    header_last = min(seg.end_ea, table_key + 0x08)
    add("  FORWARD_METADATA_TABLE_HEADER EA=0x%X KEY=0x%X RANGE=0x%X-0x%X SOURCE=IDB_STATIC_BYTES" % (
        table_ea, table_key, header_first, header_last
    ))
    for header_ea in range(header_first, header_last, 8):
        raw = ida_bytes.get_bytes(header_ea, 8)
        if raw is None or len(raw) != 8:
            continue
        value = int.from_bytes(raw, "little")
        target_seg = ida_segment.getseg(value)
        target_segment = idc.get_segm_name(value) if target_seg else ""
        add("    HEADER_QWORD EA=0x%X RAW=%s VALUE=0x%016X NAME=%s TARGET_SEGMENT=%s" % (
            header_ea, raw.hex(), value, clean(idc.get_name(value) or "", 160),
            clean(target_segment, 80)
        ))
        if (target_seg is not None and target_segment == "__const"
                and value != table_key and abs(value - center) <= 0x1000
                and value not in camera_pitch_forward_metadata_records_seen
                and camera_pitch_forward_metadata_record_count < CAMERA_PITCH_MAX_FORWARD_METADATA_RECORDS):
            camera_pitch_forward_metadata_records_seen.add(value)
            camera_pitch_forward_metadata_record_count += 1
            dump_camera_pitch_data_record(
                value, "backward sibling metadata from %s table 0x%X" % (
                    root_value, table_ea
                )
            )
    try:
        table_refs = list(idautils.XrefsTo(table_key, 0))
        table_refs.sort(key=lambda x: (
            int(getattr(x, "frm", 0)), int(getattr(x, "type", -1))
        ))
    except Exception as exc:
        table_refs = []
        add("  FORWARD_METADATA_TABLE_XREF_ERROR=%s" % clean(exc, 320))
    add("  FORWARD_METADATA_TABLE_INCOMING_XREFS=%d" % len(table_refs))
    for ref_index, ref in enumerate(table_refs[:CAMERA_PITCH_MAX_DATA_CHAIN_XREFS], 1):
        ref_ea = int(ref.frm)
        ref_func = owner(ref_ea)
        add("    TABLE_BACKREF[%02d] FROM=0x%X TYPE=%s IS_CODE=%s DISASM=%s" % (
            ref_index, ref_ea, xref_type_name(ref),
            bool(getattr(ref, "iscode", False)), disasm(ref_ea)
        ))
        if ref_func:
            add_camera_pitch_candidate(
                ref_func, "incoming xref to ViewPitch field metadata table at 0x%X" % table_key
            )
            camera_pitch_data_chain_functions.add(ref_func[0])
            dump_camera_instruction_window(ref_func, ref_ea, "VIEW PITCH TABLE OWNER")
        else:
            dump_camera_pitch_data_record(ref_ea, "incoming xref to ViewPitch field metadata table")

    first = max(seg.start_ea, center - 0x20)
    first = (first + 7) & ~7
    last = min(seg.end_ea, center + 0x30)
    add("  FORWARD_METADATA_TABLE EA=0x%X KEY=0x%X ROOT=%s RANGE=0x%X-0x%X SOURCE=IDB_STATIC_BYTES" % (
        table_ea, table_key, clean(root_value, 120), first, last
    ))

    for slot_ea in range(first, last, 8):
        raw = ida_bytes.get_bytes(slot_ea, 8)
        if raw is None or len(raw) != 8:
            continue
        target_ea = int.from_bytes(raw, "little")
        if target_ea == 0 or (target_ea & 7) != 0:
            continue
        target_seg = ida_segment.getseg(target_ea)
        if target_seg is None or idc.get_segm_name(target_ea) != "__const":
            continue
        if abs(target_ea - center) > 0x1000:
            continue

        add("    FORWARD_METADATA_TARGET SLOT=0x%X TARGET=0x%X NAME=%s" % (
            slot_ea, target_ea, clean(idc.get_name(target_ea) or "", 160)
        ))
        if target_ea in camera_pitch_forward_metadata_records_seen:
            add("      FORWARD_METADATA_RECORD_ALREADY_DUMPED=0x%X" % target_ea)
            continue
        if camera_pitch_forward_metadata_record_count >= CAMERA_PITCH_MAX_FORWARD_METADATA_RECORDS:
            add("    FORWARD_METADATA_RECORD_LIMIT_REACHED=%d" % (
                CAMERA_PITCH_MAX_FORWARD_METADATA_RECORDS
            ))
            break

        camera_pitch_forward_metadata_records_seen.add(target_ea)
        camera_pitch_forward_metadata_record_count += 1
        dump_camera_pitch_data_record(
            target_ea,
            "forward sibling metadata from %s table 0x%X" % (root_value, table_ea)
        )


def trace_camera_pitch_data_reference_chains():
    global camera_pitch_data_chain_root_count
    global camera_pitch_data_chain_node_count
    global camera_pitch_data_chain_xref_count
    focus_hits = [
        (ea, value) for ea, value in camera_pitch_string_hits
        if CAMERA_PITCH_FOCUS_STRING_RE.search(value)
    ]
    priority_hits = [
        hit for hit in focus_hits
        if CAMERA_PITCH_PRIORITY_FOCUS_STRING_RE.search(hit[1])
    ]
    secondary_hits = [hit for hit in focus_hits if hit not in priority_hits]
    # Do not let the earlier ViewPitch/manager names crowd the newly targeted
    # ClampPitchAngle and PovPitchLimit fields out of the bounded reference pass.
    focus_hits = (priority_hits + secondary_hits)[:24]
    add("=" * 96)
    add("CAMERA PITCH FIELD / METHOD METADATA — BOUNDED INCOMING DATA-XREF CHAINS")
    add("FOCUS_STRINGS=%d MAX_DEPTH=%d MAX_NODES_PER_ROOT=%d MAX_XREFS_PER_NODE=%d" % (
        len(focus_hits), CAMERA_PITCH_MAX_DATA_CHAIN_DEPTH,
        CAMERA_PITCH_MAX_DATA_CHAIN_NODES, CAMERA_PITCH_MAX_DATA_CHAIN_XREFS
    ))
    add("PURPOSE=Resolve code consumers for LimitPitchMin/Max, ViewPitchMin/Max, UpdateViewRotation, RecoverViewRotation, and SPPlayerCameraManager; boundedly expand sibling property records from nearby const tables.")
    add("STATIC_BYTES_SOURCE=IDB_ONLY; NOT RUNTIME MEMORY")
    for root_index, (string_ea, value) in enumerate(focus_hits, 1):
        report_progress("Tracing pitch field metadata references", root_index, len(focus_hits), force=True)
        camera_pitch_data_chain_root_count += 1
        add("-" * 88)
        add("FOCUS_STRING[%02d] EA=0x%X VALUE=%s" % (
            root_index, string_ea, clean(value, 360)
        ))
        try:
            direct_refs = list(idautils.XrefsTo(string_ea, 0))
            direct_refs.sort(key=lambda x: (
                int(getattr(x, "frm", 0)),
                int(getattr(x, "type", -1))
            ))
        except Exception as exc:
            direct_refs = []
            add("  DIRECT_XREF_ERROR=%s: %s" % (
                type(exc).__name__, clean(exc, 360)
            ))
        add("  STRING_XREF_COUNT=%d" % len(direct_refs))
        camera_pitch_data_chain_xref_count += len(direct_refs)
        queue = []
        seen_nodes = set()
        for ref_index, ref in enumerate(direct_refs[:CAMERA_PITCH_MAX_DATA_CHAIN_XREFS], 1):
            source_ea = int(ref.frm)
            is_code = bool(getattr(ref, "iscode", False))
            func = owner(source_ea)
            add("  STRING_XREF[%02d] FROM=0x%X TYPE=%s IS_CODE=%s DISASM=%s" % (
                ref_index, source_ea, xref_type_name(ref), is_code, disasm(source_ea)
            ))
            if func:
                reason = "direct xref to focus string %r at 0x%X" % (value, source_ea)
                add_camera_pitch_candidate(func, reason)
                camera_pitch_data_chain_functions.add(func[0])
                add("    CODE_FUNCTION=0x%X-0x%X %s" % (
                    func[0], func[1], clean(func[2], 280)
                ))
                dump_camera_instruction_window(func, source_ea, "PITCH METADATA STRING")
            else:
                add("    DATA_XREF_SEGMENT=" + segment_info(source_ea))
                dump_camera_pitch_data_record(source_ea, value)
                if (ida_segment.getseg(source_ea) is not None
                        and source_ea not in seen_nodes
                        and len(seen_nodes) < CAMERA_PITCH_MAX_DATA_CHAIN_NODES):
                    seen_nodes.add(source_ea)
                    queue.append((source_ea, 0))
        if len(direct_refs) > CAMERA_PITCH_MAX_DATA_CHAIN_XREFS:
            add("  STRING_XREFS_OMITTED=%d" % (
                len(direct_refs) - CAMERA_PITCH_MAX_DATA_CHAIN_XREFS
            ))

        processed_nodes = 0
        while queue and processed_nodes < CAMERA_PITCH_MAX_DATA_CHAIN_NODES:
            node_ea, depth = queue.pop(0)
            processed_nodes += 1
            camera_pitch_data_chain_node_count += 1
            add("  DATA_CHAIN_NODE DEPTH=%d EA=0x%X %s" % (
                depth + 1, node_ea, segment_info(node_ea)
            ))
            dump_camera_pitch_data_record(
                node_ea, "incoming-xref chain node depth %d" % (depth + 1)
            )
            if depth >= 1 and re.search(
                r"(?:LimitPitchMin|LimitPitchMax|ViewPitchMin|ViewPitchMax)",
                value, re.IGNORECASE
            ):
                dump_camera_pitch_forward_metadata_records(node_ea, value)
            try:
                backrefs = list(idautils.XrefsTo(node_ea, 0))
                backrefs.sort(key=lambda x: (
                    int(getattr(x, "frm", 0)),
                    int(getattr(x, "type", -1))
                ))
            except Exception as exc:
                backrefs = []
                add("    BACKREF_ERROR=%s: %s" % (
                    type(exc).__name__, clean(exc, 360)
                ))
            camera_pitch_data_chain_xref_count += len(backrefs)
            add("    INCOMING_XREF_COUNT=%d" % len(backrefs))
            for back_index, backref in enumerate(
                backrefs[:CAMERA_PITCH_MAX_DATA_CHAIN_XREFS], 1
            ):
                back_ea = int(backref.frm)
                back_func = owner(back_ea)
                add("    DATA_BACKREF[%02d] FROM=0x%X TYPE=%s IS_CODE=%s DISASM=%s" % (
                    back_index, back_ea, xref_type_name(backref),
                    bool(getattr(backref, "iscode", False)), disasm(back_ea)
                ))
                if back_func:
                    reason = "incoming data-xref chain from %r depth=%d at 0x%X" % (
                        value, depth + 1, back_ea
                    )
                    add_camera_pitch_candidate(back_func, reason)
                    camera_pitch_data_chain_functions.add(back_func[0])
                    add("      CODE_FUNCTION=0x%X-0x%X %s" % (
                        back_func[0], back_func[1], clean(back_func[2], 280)
                    ))
                    dump_camera_instruction_window(back_func, back_ea, "PITCH DATA BACKREF")
                elif depth < CAMERA_PITCH_MAX_DATA_CHAIN_DEPTH:
                    if (ida_segment.getseg(back_ea) is not None
                            and back_ea not in seen_nodes):
                        if len(seen_nodes) >= CAMERA_PITCH_MAX_DATA_CHAIN_NODES:
                            add("    DATA_CHAIN_NODE_LIMIT_REACHED=YES")
                            break
                        seen_nodes.add(back_ea)
                        queue.append((back_ea, depth + 1))
            if len(backrefs) > CAMERA_PITCH_MAX_DATA_CHAIN_XREFS:
                add("    BACKREFS_OMITTED=%d" % (
                    len(backrefs) - CAMERA_PITCH_MAX_DATA_CHAIN_XREFS
                ))
        if queue:
            add("  DATA_CHAIN_STOPPED_AT_NODE_LIMIT=YES")
        if not direct_refs:
            add("  NO_DIRECT_XREFS_RETURNED_BY_IDA")
        add("")

    add("DATA_CHAIN_ROOTS=%d DATA_CHAIN_NODES=%d INCOMING_XREFS=%d CODE_FUNCTIONS=%d FORWARD_METADATA_RECORDS=%d" % (
        camera_pitch_data_chain_root_count, camera_pitch_data_chain_node_count,
        camera_pitch_data_chain_xref_count, len(camera_pitch_data_chain_functions),
        camera_pitch_forward_metadata_record_count
    ))
    add("")
    report_progress("Pitch metadata reference chains complete", force=True)
    return (
        camera_pitch_data_chain_root_count, camera_pitch_data_chain_node_count,
        camera_pitch_data_chain_xref_count, len(camera_pitch_data_chain_functions)
    )


def scan_camera_pitch_offset_operands(function_starts, scan_label):
    global camera_pitch_exact_displacements, camera_pitch_near_displacements
    global camera_pitch_exact_immediates, camera_pitch_near_immediates
    displ = getattr(idc, "o_displ", None)
    imm = getattr(idc, "o_imm", None)
    accepted = {kind for kind in (displ, imm) if kind is not None}
    starts = sorted(set(
        int(ea) for ea in function_starts
        if int(ea) not in camera_pitch_offset_scanned
    ))
    remaining_function_budget = max(
        0, CAMERA_PITCH_MAX_OFFSET_SCAN_FUNCTIONS - len(camera_pitch_offset_scanned)
    )
    if len(starts) > remaining_function_budget:
        add("OFFSET_SCAN_FUNCTIONS_OMITTED=%d" % (
            len(starts) - remaining_function_budget
        ))
        starts = starts[:remaining_function_budget]

    hits = []
    scanned_instructions = 0
    add("=" * 96)
    add("ARM64 PITCH-OFFSET OPERAND SCAN: " + scan_label)
    add("SCOPE=CAMERA_CANDIDATE_FUNCTIONS_ONLY; SEPARATE_EXACT_SWEEP_COVERS_DEFINED___text_FUNCTIONS")
    add("SDK41_PLAYER_CAMERA_MANAGER_OFFSET_CANDIDATES=ViewPitchMin:0x3ACC,ViewPitchMax:0x3AD0")
    add("ADDITIONAL_COMPONENT_AND_POV_CANDIDATE_OFFSETS=" + ",".join(
        "0x%X:%s" % (offset, clean(label, 140))
        for offset, label in sorted(CAMERA_PITCH_OFFSETS.items())
        if offset not in CAMERA_PITCH_GLOBAL_EXACT_OFFSETS
    ))
    add("FUNCTIONS_SELECTED=%d" % len(starts))
    for function_index, function_ea in enumerate(starts, 1):
        if function_index % 10 == 0:
            report_progress(
                "Checking candidate-function operands (" + scan_label + ")",
                function_index, len(starts)
            )
        func = ida_funcs.get_func(function_ea)
        if func is None:
            continue
        camera_pitch_offset_scanned.add(func.start_ea)
        name = idc.get_func_name(func.start_ea) or ("sub_%X" % func.start_ea)
        try:
            items = list(itertools.islice(
                idautils.FuncItems(func.start_ea),
                CAMERA_PITCH_MAX_OFFSET_SCAN_INSTRUCTIONS_PER_FUNCTION + 1
            ))
        except Exception as exc:
            add("OFFSET_SCAN_ERROR FUNCTION=0x%X NAME=%s ERROR=%s" % (
                func.start_ea, clean(name, 160), clean(exc, 360)
            ))
            continue
        truncated = len(items) > CAMERA_PITCH_MAX_OFFSET_SCAN_INSTRUCTIONS_PER_FUNCTION
        if truncated:
            items = items[:CAMERA_PITCH_MAX_OFFSET_SCAN_INSTRUCTIONS_PER_FUNCTION]
        scanned_instructions += len(items)
        for insn in items:
            for operand in range(6):
                kind = idc.get_operand_type(insn, operand)
                if kind == getattr(idc, "o_void", 0):
                    break
                if kind not in accepted:
                    continue
                value = int(idc.get_operand_value(insn, operand))
                if (value not in CAMERA_PITCH_OFFSETS
                        and not (CAMERA_PITCH_OFFSET_MIN <= value <= CAMERA_PITCH_OFFSET_MAX)):
                    continue
                is_displ = kind == displ
                exact = value in CAMERA_PITCH_OFFSETS
                hits.append((
                    0 if is_displ and exact else 1 if is_displ else 2 if exact else 3,
                    insn, operand, value, is_displ, exact,
                    func.start_ea, func.end_ea, name,
                    idc.print_operand(insn, operand) or ""
                ))
                camera_pitch_offset_functions.add(func.start_ea)
                reason = ("displacement" if is_displ else "immediate") + " operand 0x%X" % value
                if exact:
                    reason += " equals SDK41 candidate; current-build field use is unconfirmed"
                add_camera_pitch_candidate(
                    (func.start_ea, func.end_ea, name), reason
                )
                if is_displ:
                    if exact:
                        camera_pitch_exact_displacements += 1
                    else:
                        camera_pitch_near_displacements += 1
                else:
                    if exact:
                        camera_pitch_exact_immediates += 1
                    else:
                        camera_pitch_near_immediates += 1
        if truncated:
            add("FUNCTION_INSTRUCTION_SCAN_CAPPED FUNCTION=0x%X LIMIT=%d" % (
                func.start_ea, CAMERA_PITCH_MAX_OFFSET_SCAN_INSTRUCTIONS_PER_FUNCTION
            ))

    hits.sort(key=lambda hit: (hit[0], hit[6], hit[1], hit[2]))
    add("OFFSET_OPERAND_HITS=%d INSTRUCTIONS_CHECKED=%d FUNCTIONS_SCANNED=%d" % (
        len(hits), scanned_instructions, len(camera_pitch_offset_scanned)
    ))
    add("EXACT_DISPLACEMENTS=%d NEARBY_DISPLACEMENTS=%d" % (
        camera_pitch_exact_displacements, camera_pitch_near_displacements
    ))
    add("EXACT_IMMEDIATES=%d NEARBY_IMMEDIATES=%d" % (
        camera_pitch_exact_immediates, camera_pitch_near_immediates
    ))
    add("GLOBAL_EXACT_OFFSET_HITS=%d DISPLACEMENTS=%d IMMEDIATES=%d UNIQUE_FUNCTIONS=%d" % (
        camera_pitch_global_exact_hit_count, camera_pitch_global_exact_displacements,
        camera_pitch_global_exact_immediates, len(camera_pitch_global_exact_offset_functions)
    ))
    for index, hit in enumerate(hits[:CAMERA_PITCH_MAX_OPERAND_HITS]):
        _, insn, operand, value, is_displ, exact, start, end, name, operand_text = hit
        add("%s %s EA=0x%X FUNC=0x%X-0x%X %s OPERAND[%d]=%s VALUE=0x%X TEXT=%r %s" % (
            "EXACT" if exact else "NEARBY",
            "DISPLACEMENT" if is_displ else "IMMEDIATE",
            insn, start, end, clean(name, 240), operand,
            "o_displ" if is_displ else "o_imm", value,
            clean(operand_text, 180),
            CAMERA_PITCH_OFFSETS.get(value, "nearby operand")
        ))
        add("  " + disasm(insn))
        if index < CAMERA_PITCH_MAX_CONTEXTS:
            dump_camera_instruction_window((start, end, name), insn, "PITCH OFFSET OPERAND")
    if len(hits) > CAMERA_PITCH_MAX_OPERAND_HITS:
        add("OFFSET_OPERANDS_OMITTED=%d" % (
            len(hits) - CAMERA_PITCH_MAX_OPERAND_HITS
        ))
    if not hits:
        add("NO_PITCH_OFFSET_OPERANDS_IN_SELECTED_CAMERA_FUNCTIONS")
    add("")
    report_progress("Candidate operand scan complete (" + scan_label + ")", force=True)
    return len(hits)


def dump_camera_function(func, reason):
    start, end, name = func
    add("=" * 96)
    add("CAMERA FUNCTION TRACE: " + clean(reason, 320))
    add("FUNCTION=0x%X-0x%X %s SIZE=0x%X" % (
        start, end, clean(name, 320), end - start
    ))
    try:
        callers = list(itertools.islice(
            idautils.CodeRefsTo(start, False),
            CAMERA_PITCH_MAX_TRACE_CALLERS + 1
        ))
    except Exception as exc:
        callers = []
        add("CALLER_ENUMERATION_ERROR=" + clean(exc, 400))
    callers_truncated = len(callers) > CAMERA_PITCH_MAX_TRACE_CALLERS
    callers = sorted(set(int(ea) for ea in callers[:CAMERA_PITCH_MAX_TRACE_CALLERS]))
    add("CODE_CALLERS_READ=%d TRUNCATED=%s" % (len(callers), callers_truncated))
    for ref_ea in callers:
        caller = owner(ref_ea)
        if caller:
            add("  CALLER 0x%X FUNC=0x%X-0x%X %s | %s" % (
                ref_ea, caller[0], caller[1], clean(caller[2], 240), disasm(ref_ea)
            ))
        else:
            add("  CALLER 0x%X | %s" % (ref_ea, disasm(ref_ea)))

    try:
        items = list(itertools.islice(
            idautils.FuncItems(start), CAMERA_PITCH_MAX_TRACE_INSTRUCTIONS + 1
        ))
    except Exception as exc:
        items = []
        add("FUNCTION_ITEM_ENUMERATION_ERROR=" + clean(exc, 400))
    truncated = len(items) > CAMERA_PITCH_MAX_TRACE_INSTRUCTIONS
    items = items[:CAMERA_PITCH_MAX_TRACE_INSTRUCTIONS]
    add("DISASSEMBLY_INSTRUCTIONS=%d TRUNCATED=%s" % (len(items), truncated))
    direct_callees = {}
    for insn in items:
        add("  0x%X  %s" % (insn, disasm(insn)))
        if (idc.print_insn_mnem(insn) or "").upper() != "BL":
            continue
        try:
            for target_ea in idautils.CodeRefsFrom(insn, False):
                callee = owner(int(target_ea))
                if callee and callee[0] != start:
                    direct_callees[callee[0]] = callee
        except Exception:
            pass
    add("DIRECT_CALLEES=%d" % len(direct_callees))
    for callee in sorted(direct_callees.values(), key=lambda item: item[0]):
        add("  CALLEE 0x%X-0x%X %s" % (
            callee[0], callee[1], clean(callee[2], 280)
        ))
    return direct_callees


def dump_camera_pseudocode(functions):
    add("=" * 96)
    add("HEX-RAYS PSEUDOCODE — SELECTED CAMERA FUNCTIONS ONLY")
    if ida_hexrays is None:
        add("IDA_HEXRAYS_IMPORT_UNAVAILABLE")
        return 0
    try:
        if not ida_hexrays.init_hexrays_plugin():
            add("HEX-RAYS_PLUGIN_NOT_INITIALIZED")
            return 0
    except Exception:
        add("HEX-RAYS_INIT_ERROR")
        add(traceback.format_exc())
        return 0

    selected = []
    seen = set()
    for func, reason in functions:
        if func[0] in seen:
            continue
        seen.add(func[0])
        selected.append((func, reason))
        if len(selected) >= CAMERA_PITCH_MAX_DECOMPILE_FUNCTIONS:
            break
    add("DECOMPILE_SELECTED=%d LIMIT=%d" % (
        len(selected), CAMERA_PITCH_MAX_DECOMPILE_FUNCTIONS
    ))
    decompiled = 0
    for index, (func, reason) in enumerate(selected, 1):
        report_progress("Hex-Rays camera pseudocode", index, len(selected), force=True)
        start, end, name = func
        add("-" * 80)
        add("PSEUDOCODE_FUNCTION 0x%X-0x%X %s REASON=%s" % (
            start, end, clean(name, 280), clean(reason, 280)
        ))
        if end - start > CAMERA_PITCH_MAX_DECOMPILE_FUNCTION_BYTES:
            add("PSEUDOCODE_SKIPPED=FUNCTION_SIZE_LIMIT SIZE=0x%X LIMIT=0x%X" % (
                end - start, CAMERA_PITCH_MAX_DECOMPILE_FUNCTION_BYTES
            ))
            continue
        try:
            pseudocode = ida_hexrays.decompile(start)
            if pseudocode is None:
                add("DECOMPILE_RETURNED_NONE")
            else:
                add(str(pseudocode))
                decompiled += 1
        except Exception:
            add("DECOMPILE_ERROR")
            add(traceback.format_exc())
    add("PSEUDOCODE_SUCCESS_COUNT=%d" % decompiled)
    return decompiled



def scan_camera_pitch_exact_offsets_in_text():
    """Search exact ViewPitch operands at every defined code head in __text."""
    global camera_pitch_global_exact_displacements
    global camera_pitch_global_exact_immediates
    global camera_pitch_global_exact_hit_count
    global camera_pitch_global_exact_scan_complete

    camera_pitch_global_exact_scan_complete = False
    displ = getattr(idc, "o_displ", None)
    imm = getattr(idc, "o_imm", None)
    accepted = {kind for kind in (displ, imm) if kind is not None}
    text_segments = []
    for segment_start in idautils.Segments():
        seg = ida_segment.getseg(segment_start)
        if seg is not None and idc.get_segm_name(seg.start_ea) == "__text":
            text_segments.append(seg)

    add("=" * 96)
    add("ARM64 EXACT VIEW-PITCH OFFSET SEARCH — ALL DEFINED CODE HEADS IN __text")
    add("SCOPE=__text ONLY; DECODED CODE HEADS; OPERANDS MUST EQUAL 0x3ACC OR 0x3AD0")
    add("MAX_CODE_INSTRUCTIONS=%d" % CAMERA_PITCH_MAX_GLOBAL_EXACT_INSTRUCTIONS)
    if not text_segments:
        add("GLOBAL_EXACT_OFFSET_SCAN_STATUS=NO___text_SEGMENT")
        return

    hits = []
    heads_enumerated = 0
    code_instructions_checked = 0
    scan_errors = 0
    enumeration_errors = 0
    instruction_limit_hit = False
    first_code_ea = None
    last_code_ea = None

    for seg in text_segments:
        try:
            for insn in idautils.Heads(seg.start_ea, seg.end_ea):
                heads_enumerated += 1
                if heads_enumerated % 500000 == 0:
                    report_progress(
                        "Searching exact ViewPitch offsets in decoded __text heads",
                        heads_enumerated
                    )
                try:
                    flags = ida_bytes.get_full_flags(insn)
                    if not ida_bytes.is_code(flags):
                        continue
                    if code_instructions_checked >= CAMERA_PITCH_MAX_GLOBAL_EXACT_INSTRUCTIONS:
                        instruction_limit_hit = True
                        break
                    code_instructions_checked += 1
                    if first_code_ea is None:
                        first_code_ea = insn
                    last_code_ea = insn

                    for operand in range(6):
                        kind = idc.get_operand_type(insn, operand)
                        if kind == getattr(idc, "o_void", 0):
                            break
                        if kind not in accepted:
                            continue
                        value = int(idc.get_operand_value(insn, operand))
                        if value not in CAMERA_PITCH_GLOBAL_EXACT_OFFSETS:
                            continue

                        is_displ = displ is not None and kind == displ
                        camera_pitch_global_exact_hit_count += 1
                        if is_displ:
                            camera_pitch_global_exact_displacements += 1
                        else:
                            camera_pitch_global_exact_immediates += 1

                        func = owner(insn)
                        if func:
                            start, end, name = func
                            camera_pitch_global_exact_offset_functions.add(start)
                            reason = "exact __text %s operand 0x%X" % (
                                "displacement" if is_displ else "immediate", value
                            )
                            add_camera_pitch_candidate(func, reason)
                        else:
                            start, end, name = insn, insn + 4, "<no-defined-function>"

                        if len(hits) < CAMERA_PITCH_MAX_GLOBAL_EXACT_STORED_HITS:
                            hits.append((
                                start, end, name, insn, operand, value,
                                is_displ, idc.print_operand(insn, operand) or ""
                            ))
                except AuditCancelled:
                    raise
                except Exception as exc:
                    scan_errors += 1
                    if scan_errors <= 25:
                        add("GLOBAL_EXACT_OFFSET_SCAN_ERROR EA=0x%X ERROR=%s" % (
                            insn, clean(exc, 360)
                        ))
                if instruction_limit_hit:
                    break
        except AuditCancelled:
            raise
        except Exception as exc:
            enumeration_errors += 1
            add("GLOBAL_EXACT_CODE_HEAD_ENUMERATION_ERROR SEGMENT=0x%X-0x%X ERROR=%s" % (
                seg.start_ea, seg.end_ea, clean(exc, 400)
            ))
        if instruction_limit_hit:
            break

    hits.sort(key=lambda hit: (hit[3], hit[0], hit[4]))
    truncated = instruction_limit_hit or scan_errors > 0 or enumeration_errors > 0
    camera_pitch_global_exact_scan_complete = not truncated
    add("TEXT_SEGMENTS=%d HEADS_ENUMERATED=%d CODE_INSTRUCTIONS_CHECKED=%d" % (
        len(text_segments), heads_enumerated, code_instructions_checked
    ))
    add("CODE_INSTRUCTION_EA_RANGE=%s..%s" % (
        "0x%X" % first_code_ea if first_code_ea is not None else "NONE",
        "0x%X" % last_code_ea if last_code_ea is not None else "NONE"
    ))
    add("GLOBAL_EXACT_OFFSET_HITS=%d DISPLACEMENTS=%d IMMEDIATES=%d" % (
        camera_pitch_global_exact_hit_count,
        camera_pitch_global_exact_displacements,
        camera_pitch_global_exact_immediates
    ))
    add("GLOBAL_EXACT_OFFSET_UNIQUE_FUNCTIONS=%d SCAN_ERRORS=%d ENUMERATION_ERRORS=%d TRUNCATED=%s" % (
        len(camera_pitch_global_exact_offset_functions), scan_errors,
        enumeration_errors, truncated
    ))
    for index, hit in enumerate(hits):
        start, end, name, insn, operand, value, is_displ, operand_text = hit
        add("GLOBAL_EXACT %s EA=0x%X FUNC=0x%X-0x%X %s OPERAND[%d]=%s VALUE=0x%X TEXT=%r" % (
            "DISPLACEMENT" if is_displ else "IMMEDIATE",
            insn, start, end, clean(name, 240), operand,
            "o_displ" if is_displ else "o_imm", value,
            clean(operand_text, 180)
        ))
        add("  " + disasm(insn))
        func = owner(insn)
        if index < CAMERA_PITCH_MAX_CONTEXTS and func:
            dump_camera_instruction_window(func, insn, "EXACT VIEW-PITCH OFFSET")
    if camera_pitch_global_exact_hit_count > len(hits):
        add("GLOBAL_EXACT_OFFSET_HIT_DETAILS_OMITTED=%d" % (
            camera_pitch_global_exact_hit_count - len(hits)
        ))
    add("GLOBAL_EXACT_OFFSET_SCAN_COMPLETE=%s" % camera_pitch_global_exact_scan_complete)
    add("")

def main_camera_pitch():
    add("SILVER PALACE — READ-ONLY OPEN-WORLD CAMERA PITCH AUDIT")
    add("=" * 96)
    add("DATABASE=" + clean(idc.get_root_filename(), 600))
    add("INPUT_PATH=" + clean(ida_nalt.get_input_file_path(), 1200))
    add("IMAGEBASE=0x%X" % ida_nalt.get_imagebase())
    add("READ_ONLY_IDB=YES BYTE_PATCHES=NO IDB_RENAMES=NO IDB_COMMENTS=NO")
    add("PROCESS_ATTACH=NO LIVE_MEMORY_READ=NO GAME_MEMORY_WRITE=NO")
    add("MACHO_1_0_0_41_AND_1_0_0_46_BYTE_IDENTITY=USER_VERIFIED")
    add("SDK41_PLAYER_CAMERA_MANAGER_LAYOUT_APPLIES_TO_CURRENT_BUILD=YES")
    add("SDK41_CLAMP_FIELD_OWNER_CANDIDATE=PrimitiveComponent; RUNTIME_OBJECT_NOT_CONFIRMED")
    add("POV_PITCH_LIMIT_OWNER_CLASS=UNRESOLVED")
    add("SDK41_FIELD_OFFSETS=ViewPitchMin:0x3ACC_CANDIDATE,ViewPitchMax:0x3AD0_CANDIDATE")
    add("SDK_HEADER_FIELD_OWNER_FOR_VIEWPITCH=PlayerCameraManager")
    add("SDK_OFFSET_INTERNAL_SEMANTICALLY_PROMOTED=NO")
    add("OFFSET_SEARCH=CAMERA_CANDIDATES_FOR_VIEWPITCH_AND_COMPONENT_CLAMP_FIELDS_PLUS_EXACT_0x3ACC_0x3AD0_GLOBAL_SWEEP")
    add("COMPONENT_CLAMP_SDK41_CANDIDATES=PrimitiveComponent.bClampPitchAngle:+0x290,PrimitiveComponent.bOverrideClampPitchAngle:+0x290,ClampPitchAngleMin:+0x294,ClampPitchAngleMax:+0x298")
    add("POV_PITCH_LIMIT_CURRENT_BUILD_METADATA_CANDIDATES=+0x40,+0x80,+0x100; OWNER_UNRESOLVED")
    add("EXACT_TEXT_SCAN_LIMITS=defined_code_instructions:%d" % (
        CAMERA_PITCH_MAX_GLOBAL_EXACT_INSTRUCTIONS
    ))
    add("REFLECTED_PROPERTY_OFFSET_SLOT_DELTA=0x%X (name-pointer slot to encoded property offset)" % (
        CAMERA_PITCH_METADATA_OFFSET_DELTA
    ))
    add("LIMITS: strings=%d xrefs_per_string=%d offset_functions=%d traced=%d helpers=%d pseudocode=%d data_chain_depth=%d data_chain_nodes=%d data_chain_xrefs=%d" % (
        CAMERA_PITCH_MAX_STRINGS, CAMERA_PITCH_MAX_STRING_XREFS,
        CAMERA_PITCH_MAX_OFFSET_SCAN_FUNCTIONS, CAMERA_PITCH_MAX_FUNCTIONS,
        CAMERA_PITCH_MAX_HELPERS, CAMERA_PITCH_MAX_DECOMPILE_FUNCTIONS,
        CAMERA_PITCH_MAX_DATA_CHAIN_DEPTH, CAMERA_PITCH_MAX_DATA_CHAIN_NODES,
        CAMERA_PITCH_MAX_DATA_CHAIN_XREFS
    ))
    add("FORWARD_METADATA_RECORD_LIMIT=%d" % CAMERA_PITCH_MAX_FORWARD_METADATA_RECORDS)

    total_strings = scan_camera_pitch_strings()
    named_functions = scan_camera_pitch_function_names()
    data_chain_roots, data_chain_nodes, data_chain_xrefs, data_chain_functions = (
        trace_camera_pitch_data_reference_chains()
    )

    initial_starts = sorted(camera_pitch_candidates)
    report_progress("Scanning candidate functions for SDK offset operands", force=True)
    scan_camera_pitch_offset_operands(initial_starts, "string-xref and named-function candidates")
    scan_camera_pitch_exact_offsets_in_text()

    def rank_candidate(start, reasons):
        name = idc.get_func_name(start) or ("sub_%X" % start)
        reason_text = " ".join(reasons)
        combined = name + " " + reason_text
        if CAMERA_PITCH_FOCUS_FUNCTION_RE.search(combined):
            return 0
        if start in camera_pitch_global_exact_offset_functions:
            return 1
        if start in camera_pitch_metadata_code_functions:
            return 2
        if start in camera_pitch_offset_functions and any(
            reason.startswith("displacement operand") for reason in reasons
        ):
            return 2
        if CAMERA_PITCH_STRONG_RE.search(combined):
            return 3
        if start in camera_pitch_data_chain_functions:
            return 3
        return 4

    ordered = []
    for start, reasons in camera_pitch_candidates.items():
        func = owner(start)
        if func:
            ordered.append((rank_candidate(start, reasons), start, func, reasons))
    ordered.sort(key=lambda item: (item[0], item[1]))

    add("=" * 96)
    add("CAMERA-PITCH CANDIDATE FUNCTIONS=%d" % len(ordered))
    for rank, _, func, reasons in ordered:
        add("CANDIDATE rank=%d 0x%X-0x%X %s" % (
            rank, func[0], func[1], clean(func[2], 280)
        ))
        for reason in reasons:
            add("  REASON=" + clean(reason, 500))

    trace_targets = ordered[:CAMERA_PITCH_MAX_FUNCTIONS]
    helper_candidates = {}
    trace_count = 0
    for index, (rank, _, func, reasons) in enumerate(trace_targets, 1):
        report_progress("Tracing camera-related functions", index, len(trace_targets), force=True)
        callees = dump_camera_function(
            func, "candidate rank=%d; %s" % (rank, "; ".join(reasons[:4]))
        )
        trace_count += 1
        if rank <= 1 or func[0] in camera_pitch_offset_functions:
            for callee_start, callee in callees.items():
                if callee_start not in camera_pitch_candidates:
                    helper_candidates.setdefault(callee_start, callee)

    helper_items = [
        helper_candidates[key]
        for key in sorted(helper_candidates)
    ][:CAMERA_PITCH_MAX_HELPERS]
    if helper_items:
        scan_camera_pitch_offset_operands(
            [func[0] for func in helper_items],
            "one-hop direct callees of high-priority camera candidates"
        )
        for index, func in enumerate(helper_items, 1):
            report_progress("Tracing direct camera helpers", index, len(helper_items), force=True)
            dump_camera_function(func, "one-hop direct callee of a high-priority camera function")

    pseudocode_targets = []
    for rank, _, func, reasons in ordered:
        pseudocode_targets.append((
            func, "candidate rank=%d; %s" % (rank, "; ".join(reasons[:4]))
        ))
    for func in helper_items:
        pseudocode_targets.append((func, "one-hop direct camera helper"))
    pseudocode_count = dump_camera_pseudocode(pseudocode_targets)

    add("=" * 96)
    add("CAMERA-PITCH SUMMARY")
    add("TOTAL_IDA_STRINGS=%d CAMERA_STRINGS=%d CAMERA_STRING_XREFS=%d" % (
        total_strings, camera_pitch_string_count, camera_pitch_xref_count
    ))
    add("NAMED_CAMERA_FUNCTIONS=%d CANDIDATE_FUNCTIONS=%d TRACED=%d HELPERS=%d PSEUDOCODE=%d" % (
        named_functions, len(ordered), trace_count, len(helper_items), pseudocode_count
    ))
    add("DATA_CHAIN_ROOTS=%d DATA_CHAIN_NODES=%d INCOMING_XREFS=%d CODE_FUNCTIONS=%d METADATA_CODE_POINTER_FUNCTIONS=%d FORWARD_METADATA_RECORDS=%d" % (
        data_chain_roots, data_chain_nodes, data_chain_xrefs, data_chain_functions,
        len(camera_pitch_metadata_code_functions),
        camera_pitch_forward_metadata_record_count
    ))
    add("OFFSET_SCAN_FUNCTIONS=%d OFFSET_SCAN_INSTRUCTIONS_PER_FUNCTION_MAX=%d" % (
        len(camera_pitch_offset_scanned),
        CAMERA_PITCH_MAX_OFFSET_SCAN_INSTRUCTIONS_PER_FUNCTION
    ))
    add("EXACT_DISPLACEMENTS=%d NEARBY_DISPLACEMENTS=%d EXACT_IMMEDIATES=%d NEARBY_IMMEDIATES=%d" % (
        camera_pitch_exact_displacements, camera_pitch_near_displacements,
        camera_pitch_exact_immediates, camera_pitch_near_immediates
    ))
    expected_pitch_offsets = {
        "ViewPitchMin": 0x3ACC,
        "ViewPitchMax": 0x3AD0,
    }
    pitch_metadata_offsets_match = all(
        camera_pitch_metadata_field_offsets.get(name) == expected
        for name, expected in expected_pitch_offsets.items()
    )
    add("CURRENT_BUILD_PITCH_FIELD_OFFSETS_CONFIRMED=%s" % pitch_metadata_offsets_match)
    add("CURRENT_BUILD_FIELD_OFFSETS=ViewPitchMin:%s,ViewPitchMax:%s" % (
        "0x%X" % camera_pitch_metadata_field_offsets["ViewPitchMin"]
        if "ViewPitchMin" in camera_pitch_metadata_field_offsets else "UNRESOLVED",
        "0x%X" % camera_pitch_metadata_field_offsets["ViewPitchMax"]
        if "ViewPitchMax" in camera_pitch_metadata_field_offsets else "UNRESOLVED"
    ))
    add("SDK41_LAYOUT_APPLIES_TO_CURRENT_BUILD=YES (byte-identical Mach-O .41/.46 was user-verified)")
    add("SDK_HEADER_FIELD_OWNER_FOR_VIEWPITCH=PlayerCameraManager")
    add("SDK_OFFSET_INTERNAL_SEMANTICALLY_PROMOTED=NO (Preview exporter labels +0x44 values as candidates)")
    add("IDA_METADATA_TO_SDK_FIELD_MAPPING_CONFIRMED=%s (encoded offset at name slot +0x30)" % pitch_metadata_offsets_match)
    add("CURRENT_BUILD_FIELD_OWNER_CONFIRMED=YES (SDK header owner; same Mach-O)")
    add("CURRENT_BUILD_RUNTIME_OBJECT_CONFIRMED=NO")
    add("CURRENT_BUILD_EXACT_OFFSET_CODE_REFERENCES_FOUND_IN_SCANNED_SCOPE=%s" % (
        camera_pitch_global_exact_hit_count > 0
    ))
    add("CURRENT_BUILD_EXACT_OFFSET_SEARCH_COMPLETE=%s" % camera_pitch_global_exact_scan_complete)
    if camera_pitch_global_exact_hit_count:
        exact_scan_result = "HITS_FOUND"
    elif camera_pitch_global_exact_scan_complete:
        exact_scan_result = "NO_HITS_IN_COMPLETE_DEFINED_CODE_HEAD_SCAN"
    else:
        exact_scan_result = "INCOMPLETE_NO_HITS_IN_SCANNED_SUBSET"
    add("CURRENT_BUILD_EXACT_OFFSET_GLOBAL_RESULT=" + exact_scan_result)
    add("OPEN_WORLD_CLAMP_IMPLEMENTATION_CONFIRMED=NO")
    add("PITCH_CLAMP_RUNTIME_OWNER_AND_CALL_PATH_CONFIRMED=NO; CANDIDATE_OFFSETS_ONLY")
    add("OFFSET_SCAN_SCOPE=CAMERA_CANDIDATES_FOR_COMPONENT_CLAMP_AND_POV_OFFSETS_PLUS_ALL_DEFINED_CODE_HEADS_IN___text_FOR_EXACT_0x3ACC_0x3AD0_OPERANDS")
    add("NO_WHOLE_IDB_SWEEP=YES; GLOBAL_EXACT_SWEEP=DEFINED_CODE_HEADS_IN___text_ONLY")
    add("GLOBAL_EXACT_SWEEP_LIMITS=code_instructions:%d" % (
        CAMERA_PITCH_MAX_GLOBAL_EXACT_INSTRUCTIONS
    ))
    add("FUNCTION_PSEUDOCODE_CHARACTER_TRUNCATION=NONE")
    add("READ_ONLY=YES (IDB and executable unchanged; no process/runtime memory access)")

def main():
    if AUDIT_PROFILE == "camera_pitch":
        main_camera_pitch()
        return
    if AUDIT_PROFILE != "full":
        add("INVALID_AUDIT_PROFILE=" + clean(AUDIT_PROFILE))
        add("VALID_AUDIT_PROFILES=camera_pitch,full")
        return
    add("SILVER PALACE — READ-ONLY IDA FPS / FRAME-PACER / PLAYER-STATE / TEXTURE-STREAMING AUTOTRACE")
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
    add("RUNTIME_CVAR_READ=NO")
    add("RUNTIME_TEXTURE_MEMORY_READ=NO")
    add("CVAR_WRITES=NO")
    add("GAME_THREAD_CALLBACKS=NO")
    add("CORE_SCAN=NO")
    add("OUTPUT=" + str(OUTPUT))
    add("")

    if not OUTPUT_DIR.is_dir():
        add("ABORT: established report directory is unavailable: " + str(OUTPUT_DIR))
        total_strings, matched_strings = 0, 0
    else:
        total_strings, matched_strings = scan_strings()
        dump_texture_streaming_target_summary()
        dump_device_graphics_target_summary()
        resolved_data_symbols, data_symbol_xrefs = scan_data_symbol_xrefs()
        data_function_targets, data_function_xrefs, data_caller_functions = scan_data_function_callers()
        dump_frame_pacer_trace()
        dump_player_state_optimization_trace()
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
    add("FRAME_PACER_ROOT_SYMBOLS_CONFIGURED=%d" % len(FRAME_PACER_FUNCTION_SYMBOLS))
    add("FRAME_PACER_FUNCTIONS_TRACED=%d" % len(trace_dumped_functions))
    add("FRAME_PACER_INDIRECT_CALLS=%d" % trace_indirect_call_count)
    add("FRAME_PACER_SLOT_0x90_CONTEXT_CANDIDATES=%d" % trace_slot90_candidate_count)
    add("QUALITY_OPTIMIZATION_ROOTS_CONFIGURED=%d" % len(QUALITY_OPTIMIZATION_FUNCTION_SYMBOLS))
    add("QUALITY_OPTIMIZATION_GLOBALS_CONFIGURED=%d" % 11)
    add("TEXTURE_STREAMING_TARGET_CATEGORIES_CONFIGURED=%d" % len(TEXTURE_STREAMING_TARGET_TERMS))
    add("TEXTURE_STREAMING_TARGET_MATCHED_STRINGS=%d" % texture_target_match_count)
    add("DEVICE_GRAPHICS_TARGET_CATEGORIES_CONFIGURED=%d" % len(DEVICE_GRAPHICS_TARGET_TERMS))
    add("DEVICE_GRAPHICS_TARGET_MATCHED_STRINGS=%d" % device_graphics_target_match_count)
    add("RUNTIME_CVAR_VALUES_READ=NO")
    add("RUNTIME_USED_REQUIRED_TEXTURE_MEMORY_READ=NO")
    add("FRAME_PACER_STRING_DATA_XREF_AUDIT_COMPLETE=YES")
    add("READ_ONLY=YES (IDB and game binary unchanged)")



def run_and_save_report():
    global REPORT_HANDLE, REPORT_LINE_COUNT
    completed = False
    runtime_error = False
    try:
        if not OUTPUT_DIR.is_dir():
            raise FileNotFoundError(
                "Established report directory is unavailable: " + str(OUTPUT_DIR)
            )
        REPORT_HANDLE = OUTPUT.open("x", encoding="utf-8")
        REPORT_LINE_COUNT = 0
        add("IDA_CAMERA_PITCH_AUDIT_STARTED=" + STAMP)
        add("REPORT_PATH=" + str(OUTPUT))
        try:
            main()
            add("AUDIT_STATUS=COMPLETE")
            completed = True
        except AuditCancelled:
            add("AUDIT_STATUS=INTERRUPTED_BY_USER")
            add("REPORT_IS_PARTIAL=YES")
        except Exception:
            runtime_error = True
            add("SCRIPT_RUNTIME_ERROR=YES")
            add(traceback.format_exc())
            add("AUDIT_STATUS=ERROR")
        finally:
            flush_report()
            if REPORT_HANDLE is not None:
                REPORT_HANDLE.close()
                REPORT_HANDLE = None
            hide_progress()

        print("REPORT_PATH=" + str(OUTPUT))
        print("REPORT_BYTES=%d" % OUTPUT.stat().st_size)
        print("REPORT_WRITE_STATUS=PASS")
        if completed and not runtime_error:
            print("IDA_RESEARCH_AUDIT_COMPLETE=YES")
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
                        print(safe_stdout, end="" if safe_stdout.endswith("\n") else "\n")
                    if transfer.stderr:
                        print("REPORT_TRANSFER_STDERR_BEGIN")
                        safe_stderr = transfer.stderr.encode("ascii", errors="backslashreplace").decode("ascii")
                        print(safe_stderr, end="" if safe_stderr.endswith("\n") else "\n")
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
        else:
            print("IDA_RESEARCH_AUDIT_COMPLETE=NO")
            print("REPORT_TRANSFER_STATUS=SKIPPED_INCOMPLETE_REPORT")
    except Exception:
        hide_progress()
        if REPORT_HANDLE is not None:
            try:
                REPORT_HANDLE.flush()
                REPORT_HANDLE.close()
            except Exception:
                pass
            REPORT_HANDLE = None
        print("REPORT_PATH=" + str(OUTPUT))
        print("REPORT_WRITE_STATUS=FAILED")
        print("REPORT_WRITE_ERROR=" + traceback.format_exc())

if __name__ == "__main__":
    run_and_save_report()
