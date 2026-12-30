[object Object]

## IDA autotrace findings — iOS frame-pacer / RHI sync interval (30.12.2026)

Evidence source: `reports/IDA_FramePacer_AutoTrace_20261230_214649_561197.txt`, generated from the active `SilverPalaceClient` IDA database and uploaded by the IDA script. This is static IDB evidence, not a runtime trace. The report states `READ_ONLY=YES`, `BYTE_PATCHES=NO`, `IDB_RENAMES=NO`, `IDB_COMMENTS=NO`, `PROCESS_ATTACH=NO`, `LIVE_MEMORY_READ=NO`, and `CORE_SCAN=NO`.

### 1. iOS frame-pacer rate selector

Function: `sub_1014921E4(int a1)`, VA `0x1014921E4–0x10149233C`.

- It checks the initialization guard `byte_10D21E058`. If initialization is incomplete, it calls `sub_107C0797C`, which routes to the guarded initializer `sub_109E74C14`, then re-reads `qword_10D21E050`.
- It lazily reads `/Script/IOSRuntimeSettings.IOSRuntimeSettings`, key `b`, through `sub_1010CA4CC`, caching the value in `byte_10D21DF6E` and the “read already” flag in `byte_10D21DF6F`.
- If bit 0 of the setting is set, the base rate is `UIScreen.mainScreen.maximumFramesPerSecond`; otherwise the base rate is the constant 60.
- For `a1 >= 1`, it computes the integer interval `baseFPS / a1`. It formats that interval as text and dispatches through the object stored in `qword_10D21E050` at vtable offset `0x90`, with arguments `(object, intervalText, 0x0D000000, 0)`.
- Thus, on a 120-Hz display with the setting enabled, a requested 60 becomes interval 2 (present every second VBlank), while a requested 120 becomes interval 1 (every VBlank). This mechanism can independently produce a 60-Hz presentation cadence even when `t.MaxFPS` is uncapped.

### 2. RHI VSync interval identification — strong candidate, name still to verify

The same string scan found help text at `0x10A93E500` describing the “frequency of VSyncs in supported RHIs”, in multiples of the 60-Hz interval. It explicitly defines 0 as unlocked/present immediately, 1 as every VBlank, 2 as every second VBlank, 3 as every third, etc.

- Those semantics match the interval value passed by `sub_1014921E4` to the `+0x90` setter.
- The likely engine control is `rhi.SyncInterval`; however, the report does not include that name or a direct name-to-registration xref. This is a high-confidence semantic match, not yet a proven symbol identity.
- The known `t.MaxFPS` setter candidate `sub_1047A427C(float)` also dispatches through vtable offset `+0x90`, but its object is `qword_10D3510B0`, not `qword_10D21E050`. The two vtable pointers have not yet been compared. Do not equate the objects solely because the slot offset is the same.

### 3. Frame-pacer command and console-120 callback

- `r.SetFramePace` is registered in `InitFunc_528` (function range `0x10149D340–0x10149E4B0`) and its help text says it sets a target frame rate for the frame pacer, with `r.SetFramePace 30` as an example. Its registration object is stored in `qword_10D21E0B8`.
- `sub_1014993B4` and `sub_101499460` both convert UTF-16 numeric text through `sub_100FB7490` and call `sub_1014921E4`; their logs include `r.FramePace : requesting %d, set as %d`. Their exact callback linkage to the `r.SetFramePace` registration remains to be demonstrated by data/xref tracing.
- `rhi.EnableConsole120Fps` is registered in `InitFunc_1012` (range `0x1019B2380–0x1019B2EE8`) with description “Enable Console 120fps if Monitor supports it and Console is properly setup”. The registration record stores `sub_1019AFBE8` as its callback.
- `sub_1019AFBE8` has a condition on `dword_10D53E540`; when set, it clears that dword and calls `sub_1014921E4(60)`. This is a concrete path that requests the 60 interval again, associated with the console-120 setting. The exact upstream condition writer still needs its own xrefs.

### 4. Guarded object construction is one thunk deeper than the first trace

The guarded initializer `sub_109E74C14` passes `&qword_10D21E050` to `sub_107C079A8`. The autotrace shows that `sub_107C079A8` is a one-instruction tail-branch thunk to `sub_10149D2C0`; it is not the storage implementation itself. The neighboring wrappers are also thunks: `sub_107C07988 → sub_10149D244` and `sub_107C07994 → sub_10149D27C`. The actual object construction/storage implementation and the returned object's vtable remain unknown. The Objective-C methods `-[FIOSFramePacer run:]` and `-[FIOSFramePacer signal:]` also use the same cached `IOSRuntimeSettings.b` byte but were only seen in xref windows, not fully traced.

### 5. Next static pass

Extend the existing `tools/ida_string_xref_audit.py` (no new script) to:
1. Trace tail-branch targets as well as direct `BL` callees, beginning with `sub_10149D2C0`, `sub_10149D244`, and `sub_10149D27C`.
2. Include `InitFunc_528`, `InitFunc_1012`, `-[FIOSFramePacer run:]`, `-[FIOSFramePacer signal:]`, and `sub_101492034`.
3. Add data xrefs for `qword_10D21E0B8`, `unk_10D242EA8`, `dword_10D53E540`, and `dword_10D53E544`; compare the object/vtable paths for `qword_10D21E050` and `qword_10D3510B0`.
4. Search the exact `rhi.` / `SyncInterval` / `VSync` / `FrameRateLock=` names and recover the RHI interval CVar's registration xref.

No executable patch should be attempted until the actual interval variable, object class/vtable, and the 30/60/120 callback path are confirmed.