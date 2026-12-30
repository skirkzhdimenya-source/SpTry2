# Silver Palace — FPS / frame-pacing CVar and iOS frame-pacer evidence

Date: 2026-12-30  
Repository: \`skirkzhdimenya-source/SpTry2\`  
Evidence source: decompiled function supplied by the user in the conversation.  
Function label: \`InitFunc_10321\`  
Function VA / original instruction bytes: not included in the supplied excerpt.  
Binary version / Mach-O identity: not included in this excerpt.

## Raw decompilation supplied by the user

The block below preserves the complete text supplied in the conversation. It is decompiler output, not original source code.

\`\`\`cpp
__int64 InitFunc_10321()
{
  __int64 v0; // x0
  __int64 v1; // x0
  __int64 v2; // x0
  __int64 v3; // x0
  void *v4; // x19
  __int64 v5; // x20
  _QWORD *v6; // x0
  __int64 v7; // x0
  __int64 v8; // x0
  __int64 v9; // x0
  __int64 v10; // x0
  unsigned int v11; // w0
  __int64 v12; // x0
  __int64 v13; // x0
  __int64 v14; // x0
  __int64 v15; // x0
  __int64 v16; // x0
  __int64 v17; // x0
  __int64 v18; // x0
  __int64 v19; // x0
  __int64 v20; // x0
  __int64 v21; // x0
  __int64 v22; // x0
  __int64 v23; // x0
  __int64 v24; // x0
  __int64 v25; // x0
  __int64 (__fastcall ***v26)(_QWORD, const char *, __int64, const __int16 *, __int64); // x0
  __int64 v27; // x0
  __int64 v34; // x0
  __int64 v35; // x0
  __int64 v36; // x0
  __int64 v37; // x0
  __int64 v38; // x0
  __int64 v39; // x0
  __int64 v40; // x0
  __int64 v41; // x0
  __int64 v42; // x0
  __int64 v43; // x0
  __int64 v44; // x0
  __int64 v45; // x0
  __int64 v46; // x0
  __int64 v47; // x0
  __int64 v48; // x0
  __int64 v49; // x0
  __int64 v50; // x0
  __int64 v51; // x0
  __int64 v52; // x0
  __int64 v53; // x0
  __int64 v54; // x0
  __int64 v55; // x0
  _QWORD *v56; // x24
  unsigned __int64 v57; // x0
  __int64 v58; // x0
  __int64 v59; // x0
  _QWORD *v60; // x25
  unsigned __int64 v61; // x0
  __int64 v62; // x0
  __int64 v63; // x0
  __int64 v64; // x0
  __int64 v65; // x0
  __int64 v66; // x0
  __int64 v67; // x0
  __int64 v68; // x0
  __int64 v69; // x0
  __int64 v70; // x0
  __int64 v71; // x0
  __int64 v72; // x0
  __int64 v73; // x0
  __int64 (__fastcall ***v74)(_QWORD, const __int16 *, __int64, const char *, __int64); // x0
  __int64 v75; // x0
  __int64 (__fastcall ***v76)(_QWORD, const __int16 *, _QWORD, const char *, _QWORD); // x0
  __int64 v77; // x0
  _QWORD *v78; // x21
  unsigned __int64 v79; // x0
  __int64 v80; // x0
  __int64 v81; // x0
  __int64 v82; // x0
  __int64 v83; // x0
  _QWORD *v84; // x21
  unsigned __int64 v85; // x0
  __int64 v86; // x0
  __int64 v87; // x0
  __int64 v89; // [xsp+10h] [xbp-70h] BYREF
  __int64 v90; // [xsp+18h] [xbp-68h] BYREF
  void *__p; // [xsp+20h] [xbp-60h] BYREF
  __int64 v92; // [xsp+28h] [xbp-58h]

  sub_101185C68(result: (unsigned __int64 *)&unk_10D350B48, __s: "bone", a3: 1);
  sub_101185C68(result: &qword_10D57B628, __s: ".UnknownData", a3: 1);
  sub_101185C68(result: &qword_10D57B630, __s: ".ScriptData", a3: 1);
  sub_101185BE8(a1: &qword_10D350B58, a2: (char *)L"Trigger");
  sub_10140D4A0(a1: "/", a2: off_10BCEF6B0, a3: 1, a4: 0, a5: 0, a6: 0, a7: 0);
  sub_10140D4A0(a1: "/", a2: off_10BCEFE90, a3: 1, a4: 0, a5: 0, a6: 0, a7: 0);
  v0 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v0 = qword_10D4D3600;
  }
  v1 = (*(__int64 (__fastcall **)(__int64, const __int16 *, _QWORD, const __int16 *, _QWORD))(*(_QWORD *)v0 + 8LL))(
         a1: v0,
         a2: L"AllowFuzzySearchInPIE",
         a3: 0,
         a4: L"Allow fuzzy search in PIE mode",
         a5: 0);
  sub_100F6B5C4(a1: &qword_10D350FD0, a2: v1);
  qword_10D350FD0 = (__int64)off_10CD5CFF0;
  qword_10D350FE0 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D350FD8 + 104LL))(a1: qword_10D350FD8);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F5BE84,
    obj: &qword_10D350FD0,
    lpdso_handle: (void *)&_mh_execute_header);
  v2 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v2 = qword_10D4D3600;
  }
  v3 = (*(__int64 (__fastcall **)(__int64, const char *, _QWORD, const __int16 *, _QWORD))(*(_QWORD *)v2 + 8LL))(
         a1: v2,
         a2: "F",
         a3: 0,
         a4: L"Load object if fuzzy search found an object in PIE mode",
         a5: 0);
  sub_100F6B5C4(a1: &qword_10D350FE8, a2: v3);
  qword_10D350FE8 = (__int64)off_10CD5CFF0;
  qword_10D350FF8 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D350FF0 + 104LL))(a1: qword_10D350FF0);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F5BE84,
    obj: &qword_10D350FE8,
    lpdso_handle: (void *)&_mh_execute_header);
  byte_10D57B668 = -1;
  byte_10D57B669 = -1;
  byte_10D57B66A = -1;
  byte_10D57B66B = -1;
  sub_101185BE8(a1: &__p, a2: "L");
  sub_10107E2D0(a1: &byte_10D350E40, a2: &__p, a3: 5u, a4: 7u);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_10478A6F8,
    obj: &byte_10D350E40,
    lpdso_handle: (void *)&_mh_execute_header);
  sub_101185BE8(a1: &v90, a2: "/");
  sub_101185BE8(a1: &v89, a2: "P");
  __p = nullptr;
  v92 = 0;
  sub_101405468(a1: &__p, a2: v90, a3: v89);
  v4 = __p;
  v5 = v92;
  v6 = operator new(__sz: 0x10u);
  v6[1] = 0x1000000C60LL;
  *v6 = &off_10BA26768;
  sub_1012970E4(a1: v4, a2: v5, a3: v6);
  v7 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v7 = qword_10D4D3600;
  }
  v8 = (*(__int64 (__fastcall **)(__int64, const char *, void *, const __int16 *, _QWORD))(*(_QWORD *)v7 + 48LL))(
         a1: v7,
         a2: "r",
         a3: &unk_10D350AE8,
         a4: L"Enables GPU capture of hit proxy rendering on the next update.",
         a5: 0);
  sub_100F6B5C4(a1: &qword_10D350E50, a2: v8);
  qword_10D350E50 = (__int64)off_10B642870;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F61658,
    obj: &qword_10D350E50,
    lpdso_handle: (void *)&_mh_execute_header);
  sub_101185BE8(a1: &qword_10D350B70, a2: "D");
  xmmword_10D57B6A0 = 0u;
  unk_10D57B6B0 = 2;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100FA4DA8,
    obj: &xmmword_10D57B6A0,
    lpdso_handle: (void *)&_mh_execute_header);
  xmmword_10D57B6B8 = 0u;
  qword_10D57B6C8 = 2;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_103FC0378,
    obj: &xmmword_10D57B6B8,
    lpdso_handle: (void *)&_mh_execute_header);
  qword_10D57B670 = 0;
  qword_10D57B678 = 0;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F591C0,
    obj: &qword_10D57B670,
    lpdso_handle: (void *)&_mh_execute_header);
  qword_10D57B6D0 = 0;
  qword_10D57B6D8 = 0;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F591C0,
    obj: &qword_10D57B6D0,
    lpdso_handle: (void *)&_mh_execute_header);
  qword_10D57B688 = 0;
  qword_10D57B690 = 0;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_10162317C,
    obj: &qword_10D57B688,
    lpdso_handle: (void *)&_mh_execute_header);
  v9 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v9 = qword_10D4D3600;
  }
  v10 = (*(__int64 (__fastcall **)(__int64, const __int16 *, _QWORD, const __int16 *, _QWORD))(*(_QWORD *)v9 + 8LL))(
          a1: v9,
          a2: L"FullSizeUnitGraph",
          a3: 0,
          a4: L"If true, the unit graph is the old full size, full brightness version.",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D351000, a2: v10);
  qword_10D351000 = (__int64)off_10CD5CFF0;
  qword_10D351010 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D351008 + 104LL))(a1: qword_10D351008);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F5BE84,
    obj: &qword_10D351000,
    lpdso_handle: (void *)&_mh_execute_header);
  xmmword_10D57B6E0 = 0u;
  unk_10D57B6F0 = 2;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_10478E7C4,
    obj: &xmmword_10D57B6E0,
    lpdso_handle: (void *)&_mh_execute_header);
  sub_101185C68(result: &qword_10D350BD8, __s: "SMInstance", a3: 1);
  sub_101185C68(result: &qword_10D350BE0, __s: "AssetRegistry", a3: 1);
  sub_101185BE8(a1: &__p, a2: (char *)L"LogEngine");
  sub_10107E2D0(a1: byte_10D57B710, a2: &__p, a3: 5u, a4: 7u);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_104792EFC,
    obj: byte_10D57B710,
    lpdso_handle: (void *)&_mh_execute_header);
  v11 = sub_1011882B4(a1: (unsigned __int64)L"Engine", a2: 6);
  sub_1047B83B0(a1: &unk_10D350AE1, a2: 0x800000010A8C0408LL, a3: v11 | (unsigned __int64)&_mh_execute_header);
  qword_10D57B6F8 = 0;
  dword_10D57B700 = 2;
  byte_10D57B704 = 0;
  v12 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v12 = qword_10D4D3600;
  }
  v13 = (*(__int64 (__fastcall **)(__int64, const char *, __int64, const __int16 *, __int64))(*(_QWORD *)v12 + 8LL))(
          a1: v12,
          a2: "r",
          a3: 1,
          a4: L"Whether to allow the rendering thread to lag one frame behind the game thread (0: disabled, otherwise enabled)",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D57B720, a2: v13);
  qword_10D57B720 = (__int64)off_10CD5CFF0;
  qword_10D57B730 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D57B728 + 104LL))(a1: qword_10D57B728);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F5BE84,
    obj: &qword_10D57B720,
    lpdso_handle: (void *)&_mh_execute_header);
  v14 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v14 = qword_10D4D3600;
  }
  v15 = (*(__int64 (__fastcall **)(__int64, const char *, const char *, const char *, _QWORD))(*(_QWORD *)v14 + 24LL))(
          a1: v14,
          a2: "r",
          a3: "1",
          a4: "S",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D350E60, a2: v15);
  qword_10D350E60 = (__int64)off_10BC52910;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100FC02B0,
    obj: &qword_10D350E60,
    lpdso_handle: (void *)&_mh_execute_header);
  v16 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v16 = qword_10D4D3600;
  }
  v17 = (*(__int64 (__fastcall **)(__int64, const __int16 *, _QWORD, const __int16 *, __int64))(*(_QWORD *)v16 + 8LL))(
          a1: v16,
          a2: L"r",
          a3: 0,
          a4: L"Select the operation mode for dynamic resolution.\n"
           " 0: Disabled (default);\n"
           " 1: Enable according to the game user settings;\n"
           " 2: Enable regardless of the game user settings.",
          a5: 32);
  sub_100F6B5C4(a1: &qword_10D351018, a2: v17);
  qword_10D351018 = (__int64)off_10CD5CFF0;
  qword_10D351028 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D351020 + 104LL))(a1: qword_10D351020);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F5BE84,
    obj: &qword_10D351018,
    lpdso_handle: (void *)&_mh_execute_header);
  v18 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v18 = qword_10D4D3600;
  }
  v19 = (*(__int64 (__fastcall **)(__int64, const char *, void *, const char *, _QWORD))(*(_QWORD *)v18 + 48LL))(
          a1: v18,
          a2: "E",
          a3: &unk_10D57B738,
          a4: "0",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D350E70, a2: v19);
  qword_10D350E70 = (__int64)off_10B642870;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F61658,
    obj: &qword_10D350E70,
    lpdso_handle: (void *)&_mh_execute_header);
  v20 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v20 = qword_10D4D3600;
  }
  v21 = (*(__int64 (__fastcall **)(__int64, const __int16 *, int *, const __int16 *, _QWORD))(*(_QWORD *)v20 + 48LL))(
          a1: v20,
          a2: L"Engine.DelayTrimMemoryDuringMapLoadMode",
          a3: &dword_10D57B73C,
          a4: L"0: TrimMemory during LoadMap as normal\n"
           "1: Delay TrimMemory until the end of LoadMap (initial boot up)\n"
           "2: Delay TrimMemory in _every_ LoadMap call",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D350E80, a2: v21);
  qword_10D350E80 = (__int64)off_10B642870;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F61658,
    obj: &qword_10D350E80,
    lpdso_handle: (void *)&_mh_execute_header);
  v22 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v22 = qword_10D4D3600;
  }
  v23 = (*(__int64 (__fastcall **)(__int64, const __int16 *, int *, const char *, _QWORD))(*(_QWORD *)v22 + 48LL))(
          a1: v22,
          a2: L"Engine.VerifyLoadMapWorldCleanup.Severity.Shipping",
          a3: &dword_10D0BFCAC,
          a4: "C",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D350E90, a2: v23);
  qword_10D350E90 = (__int64)off_10B642870;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F61658,
    obj: &qword_10D350E90,
    lpdso_handle: (void *)&_mh_execute_header);
  v24 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v24 = qword_10D4D3600;
  }
  v25 = (*(__int64 (__fastcall **)(__int64, const char *, int *, const char *, _QWORD))(*(_QWORD *)v24 + 48LL))(
          a1: v24,
          a2: "E",
          a3: &dword_10D350AF0,
          a4: "C",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D350EA0, a2: v25);
  qword_10D350EA0 = (__int64)off_10B642870;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F61658,
    obj: &qword_10D350EA0,
    lpdso_handle: (void *)&_mh_execute_header);
  v26 = (__int64 (__fastcall ***)(_QWORD, const char *, __int64, const __int16 *, __int64))qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v26 = (__int64 (__fastcall ***)(_QWORD, const char *, __int64, const __int16 *, __int64))qword_10D4D3600;
  }
  v27 = (**v26)(
          a1: v26,
          a2: "r",
          a3: 1,
          a4: L"When enabled, stat fps shows the output framerate after frame generation if available.",
          a5: 32);
  sub_100F6B5C4(a1: &qword_10D351030, a2: v27);
  qword_10D351030 = (__int64)off_10B608F08;
  qword_10D351040 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D351038 + 96LL))(a1: qword_10D351038);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100FFD480,
    obj: &qword_10D351030,
    lpdso_handle: (void *)&_mh_execute_header);
  qword_10D35113C = -1;
  qword_10D35114C = -1;
  __asm { FMOV            V1.2S, #-1.0 }
  qword_10D351154 = _D1;
  __asm { FMOV            V1.2S, #1.0 }
  qword_10D351160 = _D1;
  byte_10D351138 = 0;
  dword_10D351144 = 0;
  byte_10D351148 = 4;
  dword_10D351168 = -1;
  qword_10D57B760 = 0;
  xmmword_10D57B768 = 0u;
  unk_10D57B778 = 2;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_104795ACC,
    obj: &xmmword_10D57B768,
    lpdso_handle: (void *)&_mh_execute_header);
  v34 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v34 = qword_10D4D3600;
  }
  v35 = (*(__int64 (__fastcall **)(__int64, const char *, int *, const char *, _QWORD))(*(_QWORD *)v34 + 48LL))(
          a1: v34,
          a2: "g",
          a3: &dword_10D57B780,
          a4: "A",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D350EB0, a2: v35);
  qword_10D350EB0 = (__int64)off_10B642870;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F61658,
    obj: &qword_10D350EB0,
    lpdso_handle: (void *)&_mh_execute_header);
  v36 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v36 = qword_10D4D3600;
  }
  v37 = (*(__int64 (__fastcall **)(__int64, const __int16 *, _QWORD, const __int16 *, _QWORD))(*(_QWORD *)v36 + 8LL))(
          a1: v36,
          a2: L"gc.CollectGarbageEveryFrame",
          a3: 0,
          a4: L"Used to debug garbage collection...Collects garbage every N frames if the value is > 0.",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D351048, a2: v37);
  qword_10D351048 = (__int64)off_10CD5CFF0;
  qword_10D351058 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D351050 + 104LL))(a1: qword_10D351050);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F5BE84,
    obj: &qword_10D351048,
    lpdso_handle: (void *)&_mh_execute_header);
  v38 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v38 = qword_10D4D3600;
  }
  v39 = (*(__int64 (__fastcall **)(__int64, const __int16 *, _QWORD, const char *, _QWORD))(*(_QWORD *)v38 + 8LL))(
          a1: v38,
          a2: L"gc.ContinuousIncrementalGC",
          a3: 0,
          a4: "U",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D351060, a2: v39);
  qword_10D351060 = (__int64)off_10CD5CFF0;
  qword_10D351070 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D351068 + 104LL))(a1: qword_10D351068);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F5BE84,
    obj: &qword_10D351060,
    lpdso_handle: (void *)&_mh_execute_header);
  v40 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v40 = qword_10D4D3600;
  }
  v41 = (*(__int64 (__fastcall **)(__int64, const char *, int *, const char *, _QWORD))(*(_QWORD *)v40 + 56LL))(
          a1: v40,
          a2: "g",
          a3: &dword_10D0BFCB0,
          a4: "T",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D350EC0, a2: v41);
  qword_10D350EC0 = (__int64)off_10B642870;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F61658,
    obj: &qword_10D350EC0,
    lpdso_handle: (void *)&_mh_execute_header);
  v42 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v42 = qword_10D4D3600;
  }
  v43 = (*(__int64 (__fastcall **)(__int64, const __int16 *, void *, const __int16 *, _QWORD))(*(_QWORD *)v42 + 56LL))(
          a1: v42,
          a2: L"gc.TimeBetweenPurgingPendingKillObjectsOnIdleServerMultiplier",
          a3: &unk_10D0BFCB4,
          a4: L"Multiplier to apply to time between purging pending kill objects when on an idle server.",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D350ED0, a2: v43);
  qword_10D350ED0 = (__int64)off_10B642870;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F61658,
    obj: &qword_10D350ED0,
    lpdso_handle: (void *)&_mh_execute_header);
  v44 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v44 = qword_10D4D3600;
  }
  v45 = (*(__int64 (__fastcall **)(__int64, const char *, int *, const char *, _QWORD))(*(_QWORD *)v44 + 56LL))(
          a1: v44,
          a2: "g",
          a3: &dword_10D0BFCB8,
          a4: "T",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D350EE0, a2: v45);
  qword_10D350EE0 = (__int64)off_10B642870;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F61658,
    obj: &qword_10D350EE0,
    lpdso_handle: (void *)&_mh_execute_header);
  v46 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v46 = qword_10D4D3600;
  }
  v47 = (*(__int64 (__fastcall **)(__int64, const __int16 *, int *, const char *, _QWORD))(*(_QWORD *)v46 + 56LL))(
          a1: v46,
          a2: L"gc.LowMemory.TimeBetweenPurgingPendingLevels",
          a3: &unk_10D0BFCBC,
          a4: "T",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D350EF0, a2: v47);
  qword_10D350EF0 = (__int64)off_10B642870;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F61658,
    obj: &qword_10D350EF0,
    lpdso_handle: (void *)&_mh_execute_header);
  v48 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v48 = qword_10D4D3600;
  }
  v49 = (*(__int64 (__fastcall **)(__int64, const __int16 *, int *, const char *, _QWORD))(*(_QWORD *)v48 + 56LL))(
          a1: v48,
          a2: L"gc.LowMemory.MemoryThresholdMB",
          a3: &dword_10D350B0C,
          a4: "M",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D350F00, a2: v49);
  qword_10D350F00 = (__int64)off_10B642870;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F61658,
    obj: &qword_10D350F00,
    lpdso_handle: (void *)&_mh_execute_header);
  v50 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v50 = qword_10D4D3600;
  }
  v51 = (*(__int64 (__fastcall **)(__int64, const __int16 *, int *, const char *, _QWORD))(*(_QWORD *)v50 + 56LL))(
          a1: v50,
          a2: L"gc.LowMemory.IncrementalGCTimePerFrame",
          a3: &dword_10D0BFCC0,
          a4: "H",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D350F10, a2: v51);
  qword_10D350F10 = (__int64)off_10B642870;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F61658,
    obj: &qword_10D350F10,
    lpdso_handle: (void *)&_mh_execute_header);
  v52 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v52 = qword_10D4D3600;
  }
  v53 = (*(__int64 (__fastcall **)(__int64, const __int16 *, int *, const char *, _QWORD))(*(_QWORD *)v52 + 56LL))(
          a1: v52,
          a2: L"gc.IncrementalGCTimePerFrame",
          a3: &dword_10D0BFCC4,
          a4: "H",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D350F20, a2: v53);
  qword_10D350F20 = (__int64)off_10B642870;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F61658,
    obj: &qword_10D350F20,
    lpdso_handle: (void *)&_mh_execute_header);
  v54 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v54 = qword_10D4D3600;
  }
  v55 = (*(__int64 (__fastcall **)(__int64, const __int16 *, _QWORD, const char *, __int64))(*(_QWORD *)v54 + 8LL))(
          a1: v54,
          a2: L"t.FramePacing.SleepForFrameRemainder",
          a3: 0,
          a4: "C",
          a5: 4);
  sub_100F6B5C4(a1: &qword_10D351078, a2: v55);
  qword_10D351078 = (__int64)off_10CD5CFF0;
  qword_10D351088 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D351080 + 104LL))(a1: qword_10D351080);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F5BE84,
    obj: &qword_10D351078,
    lpdso_handle: (void *)&_mh_execute_header);
  __p = nullptr;
  LODWORD(v92) = 0;
  sub_100F832A0(a1: (__int64 *)&__p, a2: 0, a3: 2u, a4: 16);
  LODWORD(v92) = 2;
  v56 = __p;
  *(_QWORD *)__p = off_10BB5D8F0;
  v57 = sub_100F8F154();
  *v56 = &off_10B602318;
  v56[2] = v57;
  v56[3] = sub_10479CE2C;
  v58 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v58 = qword_10D4D3600;
  }
  v59 = (*(__int64 (__fastcall **)(__int64, const char *, const __int16 *, void **, _QWORD))(*(_QWORD *)v58 + 104LL))(
          a1: v58,
          a2: "C",
          a3: L"Resets the current custom step.",
          a4: &__p,
          a5: 0);
  *sub_100F6B5C4(a1: qword_10D350F30, a2: v59) = off_10B601F28;
  if ( (_DWORD)v92 != 0 )
  {
    if ( __p == nullptr )
      goto LABEL_54;
    (**(void (__fastcall ***)(void *))__p)(a1: __p);
    sub_100F832A0(a1: (__int64 *)&__p, a2: 0, a3: 0, a4: 16);
    LODWORD(v92) = 0;
  }
  if ( __p != nullptr )
    operator delete(__p);
LABEL_54:
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F651E4,
    obj: qword_10D350F30,
    lpdso_handle: (void *)&_mh_execute_header);
  __p = nullptr;
  LODWORD(v92) = 0;
  sub_100F832A0(a1: (__int64 *)&__p, a2: 0, a3: 2u, a4: 16);
  LODWORD(v92) = 2;
  v60 = __p;
  *(_QWORD *)__p = off_10BB5D8F0;
  v61 = sub_100F8F154();
  *v60 = &off_10B602318;
  v60[2] = v61;
  v60[3] = sub_10479CE38;
  v62 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v62 = qword_10D4D3600;
  }
  v63 = (*(__int64 (__fastcall **)(__int64, const __int16 *, const char *, void **, _QWORD))(*(_QWORD *)v62 + 104LL))(
          a1: v62,
          a2: L"TimecodeProvider.reset",
          a3: "R",
          a4: &__p,
          a5: 0);
  *sub_100F6B5C4(a1: qword_10D350F40, a2: v63) = off_10B601F28;
  if ( (_DWORD)v92 != 0 )
  {
    if ( __p == nullptr )
      goto LABEL_61;
    (**(void (__fastcall ***)(void *))__p)(a1: __p);
    sub_100F832A0(a1: (__int64 *)&__p, a2: 0, a3: 0, a4: 16);
    LODWORD(v92) = 0;
  }
  if ( __p != nullptr )
    operator delete(__p);
LABEL_61:
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F651E4,
    obj: qword_10D350F40,
    lpdso_handle: (void *)&_mh_execute_header);
  v64 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v64 = qword_10D4D3600;
  }
  v65 = (*(__int64 (__fastcall **)(__int64, const __int16 *, const __int16 *, _QWORD, float))(*(_QWORD *)v64 + 16LL))(
          a1: v64,
          a2: L"t.MaxFPS",
          a3: L"Caps FPS to the given value.  Set to <= 0 to be uncapped.",
          a4: 0,
          a5: 0.0);
  sub_100F6B5C4(a1: &qword_10D3510A8, a2: v65);
  qword_10D3510A8 = (__int64)off_10BB5DD40;
  qword_10D3510B8 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D3510B0 + 112LL))(a1: qword_10D3510B0);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F5BEDC,
    obj: &qword_10D3510A8,
    lpdso_handle: (void *)&_mh_execute_header);
  v66 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v66 = qword_10D4D3600;
  }
  v67 = (*(__int64 (__fastcall **)(__int64, const __int16 *, _QWORD, const char *, _QWORD))(*(_QWORD *)v66 + 8LL))(
          a1: v66,
          a2: L"CauseHitches",
          a3: 0,
          a4: "C",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D3510C0, a2: v67);
  qword_10D3510C0 = (__int64)off_10CD5CFF0;
  qword_10D3510D0 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D3510C8 + 104LL))(a1: qword_10D3510C8);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F5BE84,
    obj: &qword_10D3510C0,
    lpdso_handle: (void *)&_mh_execute_header);
  v68 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v68 = qword_10D4D3600;
  }
  v69 = (*(__int64 (__fastcall **)(__int64, const char *, __int64, const char *, _QWORD))(*(_QWORD *)v68 + 8LL))(
          a1: v68,
          a2: "C",
          a3: 200,
          a4: "C",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D3510D8, a2: v69);
  qword_10D3510D8 = (__int64)off_10CD5CFF0;
  qword_10D3510E8 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D3510E0 + 104LL))(a1: qword_10D3510E0);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F5BE84,
    obj: &qword_10D3510C0,
    lpdso_handle: (void *)&_mh_execute_header);
  v70 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v70 = qword_10D4D3600;
  }
  v71 = (*(__int64 (__fastcall **)(__int64, const __int16 *, _QWORD, const __int16 *, _QWORD))(*(_QWORD *)v70 + 8LL))(
          a1: v70,
          a2: L"t.UnsteadyFPS",
          a3: 0,
          a4: L"Causes FPS to bounce around randomly in the 8-32 range.",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D3510F0, a2: v71);
  qword_10D3510F0 = (__int64)off_10CD5CFF0;
  qword_10D351100 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D3510F8 + 104LL))(a1: qword_10D3510F8);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F5BE84,
    obj: &qword_10D3510F0,
    lpdso_handle: (void *)&_mh_execute_header);
  qword_10D350F50 = 0;
  qword_10D350F58 = 0;
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_1047A58EC,
    obj: &qword_10D350F50,
    lpdso_handle: (void *)&_mh_execute_header);
  v72 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v72 = qword_10D4D3600;
  }
  v73 = (*(__int64 (__fastcall **)(__int64, const char *, _QWORD, const char *, _QWORD))(*(_QWORD *)v72 + 8LL))(
          a1: v72,
          a2: "D",
          a3: 0,
          a4: "D",
          a5: 0);
  sub_100F6B5C4(a1: &qword_10D351108, a2: v73);
  qword_10D351108 = (__int64)off_10CD5CFF0;
  qword_10D351118 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D351110 + 104LL))(a1: qword_10D351110);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F5BE84,
    obj: &qword_10D351108,
    lpdso_handle: (void *)&_mh_execute_header);
  v74 = (__int64 (__fastcall ***)(_QWORD, const __int16 *, __int64, const char *, __int64))qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v74 = (__int64 (__fastcall ***)(_QWORD, const __int16 *, __int64, const char *, __int64))qword_10D4D3600;
  }
  v75 = (**v74)(a1: v74, a2: L"cpfuo.AuditAggressiveReferenceReplacment", a3: 1, a4: "W", a5: 1);
  sub_100F6B5C4(a1: &qword_10D57B788, a2: v75);
  qword_10D57B788 = (__int64)off_10B608F08;
  qword_10D57B798 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D57B790 + 96LL))(a1: qword_10D57B790);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100FFD480,
    obj: &qword_10D57B788,
    lpdso_handle: (void *)&_mh_execute_header);
  v76 = (__int64 (__fastcall ***)(_QWORD, const __int16 *, _QWORD, const char *, _QWORD))qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v76 = (__int64 (__fastcall ***)(_QWORD, const __int16 *, _QWORD, const char *, _QWORD))qword_10D4D3600;
  }
  v77 = (**v76)(a1: v76, a2: L"cpfuo.UseAggressiveReferenceReplacment", a3: 0, a4: "W", a5: 0);
  sub_100F6B5C4(a1: &qword_10D57B7A0, a2: v77);
  qword_10D57B7A0 = (__int64)off_10B608F08;
  qword_10D57B7B0 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D57B7A8 + 96LL))(a1: qword_10D57B7A8);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100FFD480,
    obj: &qword_10D57B7A0,
    lpdso_handle: (void *)&_mh_execute_header);
  __p = nullptr;
  LODWORD(v92) = 0;
  sub_100F832A0(a1: (__int64 *)&__p, a2: 0, a3: 2u, a4: 16);
  LODWORD(v92) = 2;
  v78 = __p;
  *(_QWORD *)__p = off_10B602498;
  v79 = sub_100F8F154();
  *v78 = &off_10B602418;
  v78[2] = v79;
  v78[3] = sub_1047B1874;
  v80 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v80 = qword_10D4D3600;
  }
  v81 = (*(__int64 (__fastcall **)(__int64, const __int16 *, const char *, void **, _QWORD))(*(_QWORD *)v80 + 112LL))(
          a1: v80,
          a2: L"r.SetNearClipPlane",
          a3: "S",
          a4: &__p,
          a5: 0);
  *sub_100F6B5C4(a1: qword_10D57B7B8, a2: v81) = off_10B601F28;
  if ( (_DWORD)v92 != 0 )
  {
    if ( __p == nullptr )
      goto LABEL_82;
    (**(void (__fastcall ***)(void *))__p)(a1: __p);
    sub_100F832A0(a1: (__int64 *)&__p, a2: 0, a3: 0, a4: 16);
    LODWORD(v92) = 0;
  }
  if ( __p != nullptr )
    operator delete(__p);
LABEL_82:
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F651E4,
    obj: qword_10D57B7B8,
    lpdso_handle: (void *)&_mh_execute_header);
  v82 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v82 = qword_10D4D3600;
  }
  v83 = (*(__int64 (__fastcall **)(__int64, const char *, __int64, const __int16 *, __int64))(*(_QWORD *)v82 + 8LL))(
          a1: v82,
          a2: "r",
          a3: 1,
          a4: L"If set to 1, allow high quality lightmaps which don't bake in direct lighting of stationary lights",
          a5: 36);
  sub_100F6B5C4(a1: &qword_10D351120, a2: v83);
  qword_10D351120 = (__int64)off_10CD5CFF0;
  qword_10D351130 = (*(__int64 (__fastcall **)(__int64))(*(_QWORD *)qword_10D351128 + 104LL))(a1: qword_10D351128);
  __cxa_atexit(
    lpfunc: (void (__fastcall *)(void *))sub_100F5BE84,
    obj: &qword_10D351120,
    lpdso_handle: (void *)&_mh_execute_header);
  dword_10D350F78 = 0;
  qword_10D350F70 = -1;
  dword_10D350F88 = 0;
  qword_10D350F80 = -1;
  dword_10D350F98 = 0;
  qword_10D350F90 = -1;
  dword_10D350FA8 = 0;
  qword_10D350FA0 = -1;
  dword_10D350FB8 = 0;
  qword_10D350FB0 = -1;
  __p = nullptr;
  LODWORD(v92) = 0;
  sub_100F832A0(a1: (__int64 *)&__p, a2: 0, a3: 2u, a4: 16);
  LODWORD(v92) = 2;
  v84 = __p;
  *(_QWORD *)__p = off_10B602498;
  v85 = sub_100F8F154();
  *v84 = &off_10B602418;
  v84[2] = v85;
  v84[3] = sub_1047B2198;
  v86 = qword_10D4D3600;
  if ( qword_10D4D3600 == 0 )
  {
    sub_100FBF708();
    v86 = qword_10D4D3600;
  }
  v87 = (*(__int64 (__fastcall **)(__int64, const char *, const __int16 *, void **, _QWORD))(*(_QWORD *)v86 + 112LL))(
          a1: v86,
          a2: "S",
          a3: L"Sets a thread Priority and/or Affinity. A single arg of default resets all the thread Priorities and Affinitie"
           "s, otherwise [GT|RT|RHI|Task|TaskBP] both/either [TPri_type] [0x|CPU#|Core#|All] sets the Priority and/or Aff"
           "inity. Task workers are restarted only when Task/TaskBP/default is specified.",
          a4: &__p,
          a5: 0);
  *sub_100F6B5C4(a1: qword_10D350FC0, a2: v87) = off_10B601F28;
  if ( (_DWORD)v92 != 0 )
  {
    if ( __p == nullptr )
      return __cxa_atexit(
               lpfunc: (void (__fastcall *)(void *))sub_100F651E4,
               obj: qword_10D350FC0,
               lpdso_handle: (void *)&_mh_execute_header);
    (**(void (__fastcall ***)(void *))__p)(a1: __p);
    sub_100F832A0(a1: (__int64 *)&__p, a2: 0, a3: 0, a4: 16);
    LODWORD(v92) = 0;
  }
  if ( __p != nullptr )
    operator delete(__p);
  return __cxa_atexit(
           lpfunc: (void (__fastcall *)(void *))sub_100F651E4,
           obj: qword_10D350FC0,
           lpdso_handle: (void *)&_mh_execute_header);
}
\`\`\`

## Analysis

### Confirmed by this decompilation

1. **\`t.MaxFPS\` is a float CVar registration.** It is passed to the console-variable registration interface with the description:
   \`Caps FPS to the given value. Set to <= 0 to be uncapped.\`
   The supplied default value is exactly \`0.0\`.
2. **This function does not set the cap to 60.** In the shown registration call, the default is 0.0, not 60. No write assigning 60 to this CVar appears in this excerpt.
3. The returned object is stored through \`qword_10D3510A8\`; a value/handle returned through the object at \`qword_10D3510B0\` is then stored in \`qword_10D3510B8\`. The precise class layout and meaning of that accessor result still need confirmation from the registration helper and xrefs.
4. **\`t.FramePacing.SleepForFrameRemainder\`** is also registered here with default argument 0. The excerpt does not establish its complete runtime semantics or whether it participates in the 60 FPS selection.
5. The CVar whose description says \`Whether to allow the rendering thread to lag one frame behind the game thread\` is registered with default 1. This is a render-pipeline setting, not proof of a 60 FPS cap.
6. \`t.UnsteadyFPS\` is registered with default 0; its description says it deliberately varies FPS in the 8–32 range. It is not an unlock mechanism.
7. The \`stat fps\`-related registration describes output framerate after frame generation when available. It is diagnostic display behavior, not a frame-rate limit.
8. Dynamic-resolution operation mode is registered with default 0 and its description says mode 0 is disabled. Dynamic resolution is separate from the FPS cap.

### What this means for the 120 FPS investigation

- The engine CVar contract explicitly supports an uncapped state: \`t.MaxFPS <= 0\`.
- Since this function registers it with \`0.0\`, changing this registration's default to 0 would do nothing; that is already the value shown here.
- The observed 60 FPS ceiling must therefore be traced to a later setter/override, another independent frame-pacing/present limit, or the platform frame-pacing path. This excerpt alone does not distinguish those possibilities.
- Do not patch this initialization function blindly and do not infer that the runtime CVar still equals 0 after game settings have loaded.

### Next reverse-engineering targets

1. Find code references to \`qword_10D3510A8\` and \`qword_10D3510B8\`; identify the CVar read/set methods and all callers.
2. Find the game-settings code that maps the 30/45/60 menu choices to runtime values. Check whether it writes \`t.MaxFPS\`, a separate frame-rate-limit variable, or a platform-specific frame-pacing object.
3. Inspect the consumers of \`t.FramePacing.SleepForFrameRemainder\` and the iOS frame-pacer / present path, but do not assume that this switch itself imposes 60.
4. Only after the setter or limiting branch is confirmed, select a guarded runtime patch in the existing V4.4 dylib, following the texture-pool method: exact target, expected original bytes, surrounding-control-flow validation, patch, readback, and runtime log.

## Evidence boundary

- Confirmed: the CVar name, description, default argument \`0.0\`, and the other registrations listed above are visible in the user-supplied decompilation.
- Not yet confirmed: the function's preferred VA, exact machine bytes, runtime value of \`t.MaxFPS\`, the code path that changes it to 60, or whether the iOS present/frame-pacing layer independently clamps output.
- This report is analysis of the decompiled excerpt only. It is not a binary patch, a runtime test, or proof that 120 FPS output is currently possible through this CVar alone.

## IDA — iOS frame-pacer rate selection (sub_1014921E4)

Date: 2026-12-30  
Evidence source: complete decompiler excerpt and Xref list supplied by the user in chat.  
Function VA: 0x1014921E4 (from IDA symbol label).  
Binary version / Mach-O identity for this exact excerpt: not restated by the user; do not infer it from adjacent reports.

### User-provided decompilation

The following is the complete pseudocode supplied by the user, normalized only for Markdown formatting. It is decompiler output, not original source code.

~~~cpp
__int64 __fastcall sub_1014921E4(int a1)
{
  unsigned __int8 v2; // w8
  signed int v3; // w20
  __int64 v4; // x22
  __int64 v5; // x19
  __int16 *v6; // x1
  void *__p; // [xsp+10h] [xbp-30h] BYREF
  int v9; // [xsp+18h] [xbp-28h]

  v2 = atomic_load((unsigned __int8 *)&byte_10D21E058);
  if ( (v2 & 1) != 0 )
  {
    if ( qword_10D21E050 == 0 )
      return 0;
  }
  else
  {
    sub_107C0797C();
    if ( qword_10D21E050 == 0 )
      return 0;
  }
  if ( (byte_10D21DF6F & 1) == 0 )
  {
    sub_1010CA4CC(
      a1: qword_10D4D8480,
      a2: L"/Script/IOSRuntimeSettings.IOSRuntimeSettings",
      a3: "b",
      a4: &byte_10D21DF6E,
      a5: &xmmword_10D4D8488);
    byte_10D21DF6F = 1;
  }
  if ( (byte_10D21DF6E & 1) != 0 )
  {
    v3 = (unsigned int)-[UIScreen maximumFramesPerSecond](
                         +[UIScreen mainScreen](&OBJC_CLASS___UIScreen, "mainScreen"),
                         "maximumFramesPerSecond");
    if ( a1 < 1 )
    {
LABEL_7:
      v4 = 0;
      goto LABEL_10;
    }
  }
  else
  {
    v3 = 60;
    if ( a1 < 1 )
      goto LABEL_7;
  }
  v4 = (unsigned int)(v3 / a1);
LABEL_10:
  v5 = qword_10D21E050;
  sub_100F8B23C(a1: &__p, a2: "%", v4);
  if ( v9 != 0 )
    v6 = (__int16 *)__p;
  else
    v6 = &word_10A89FC26;
  (*(void (__fastcall **)(__int64, __int16 *, __int64, _QWORD))(*(QWORD *)v5 + 144LL))(
    a1: v5,
    a2: v6,
    a3: 218103808,
    a4: 0);
  if ( __p != nullptr )
    operator delete(__p);
  if ( (int)v4 >= 1 )
    return (unsigned int)(v3 / (int)v4);
  return 0;
}
~~~

### User-provided Xrefs

IDA Xrefs list, preserved as supplied:

| Direction | Type | Address | Instruction |
|---|---|---|---|
| Down | p | sub_1014993B4+0x70 | BL sub_1014921E4 |
| Down | p | sub_101499460+0x70 | BL sub_1014921E4 |
| Down | p | sub_1019AFBE8+0x2C | BL sub_1014921E4 |

The call-site argument values and surrounding caller logic have not yet been inspected.

### Facts directly visible in this function

1. The function checks whether qword_10D21E050 is initialized. If the initialization guard is not set, it calls sub_107C0797C() and then checks the pointer again. The pointed-to object's class and purpose are not identified by this excerpt.
2. The configuration value is lazily read once through sub_1010CA4CC from /Script/IOSRuntimeSettings.IOSRuntimeSettings, using the literal key "b", into byte_10D21DF6E. The decompilation does not itself spell out a long property name for this byte.
3. If bit 0 of byte_10D21DF6E is set, v3 is read from [UIScreen mainScreen].maximumFramesPerSecond. Otherwise v3 is hard-coded to 60.
4. For a1 >= 1, the function computes v4 = v3 / a1 using integer division. For a1 < 1, it sets v4 = 0.
5. It formats v4 using the format string "%", then passes that string to a virtual method at vtable byte offset 0x90 (144) on qword_10D21E050, together with flags 218103808 and a final zero argument.
6. If v4 >= 1, the function returns v3 / v4; otherwise it returns zero.

### Bounded interpretation and unresolved identity

- The arithmetic makes v4 look like a refresh-interval divisor rather than the requested FPS itself. For example, if v3 is 120 and a1 is the requested rate, values a1=120, 60, and 30 produce v4=1, 2, and 4; the return value is the resulting integer rate v3/v4.
- This is consistent with a frame-pacing mechanism that selects every Nth display refresh. It makes a sync-interval interpretation plausible, but it does not identify qword_10D21E050 as the rhi.SyncInterval CVar. The formatted string, object initialization, vtable target, and caller-provided a1 still need to be traced.
- Earlier rejection of the rhi.SyncInterval possibility based on the idea that this function passes the requested FPS was too strong: this decompilation shows that the value passed to the object is v3/a1, not a1. Treat the object identity as unresolved, not disproved.
- The association between the config byte and the bEnableDynamicMaxFPS setting remains a candidate mapping from surrounding binary strings/context; this exact excerpt exposes only the config path and key "b".

### Next static targets

1. Decompile the three callers listed above and inspect the exact value and source of a1 at each call.
2. Trace all xrefs to qword_10D21E050, especially writes/initialization, and inspect sub_107C0797C().
3. Identify the virtual method reached through vtable offset 0x90 before naming the object or changing any CVar.
4. Do not patch rhi.SyncInterval, the config byte, or this call until the caller values and object/method identity are confirmed.

### Evidence boundary

Confirmed here: the user-supplied pseudocode, the three Xref call sites, the config lookup path/key, the 60-versus-UIScreen maximum branch, the integer-division formula, and the virtual call target offset.  
Not confirmed here: exact Mach-O identity, actual runtime value of the config byte, caller-provided a1 values, object class at qword_10D21E050, virtual method identity, or runtime effect of changing the value. No binary patch or runtime test is represented by this report.

## IDA — first caller of iOS frame-pacer rate selection (sub_1014993B4)

Date: 2026-12-30  
Evidence source: complete decompiler excerpt supplied by the user in chat.  
Caller VA: 0x1014993B4 (from IDA symbol label).  
Call site: sub_1014993B4+0x70, BL sub_1014921E4.  
Binary version / Mach-O identity for this exact excerpt: not restated by the user; do not infer it from adjacent reports.

### User-provided decompilation

The following pseudocode is preserved from the user's submission, with only whitespace and Markdown formatting normalized. It is decompiler output, not original source code.

~~~cpp
void __fastcall sub_1014993B4(__int64 a1, __int64 a2)
{
  __int16 *v2; // x0
  __int64 v3; // x2
  __int64 v4; // x3
  __int64 v5; // x4
  __int64 v6; // x5
  __int64 v7; // x6
  __int64 v8; // x7
  __int64 v9; // x19
  __int64 v10; // x2
  __int64 v11; // x3
  __int64 v12; // x4
  __int64 v13; // x5
  __int64 v14; // x6
  __int64 v15; // x7
  char v16; // [xsp+0h] [xbp-20h]

  if ( *(int *)(a2 + 8) < 1 )
  {
    if ( (unsigned __int8)byte_10D21E08C[0] >= 4u )
    {
      v16 = sub_10149233C();
      sub_10106FB24(
        a1: (__int64)byte_10D21E08C,
        a2: off_10B64DC48,
        a3: v3,
        a4: v4,
        a5: v5,
        a6: v6,
        a7: v7,
        a8: v8,
        a9: v16);
    }
  }
  else
  {
    if ( *(_DWORD *)(*(_QWORD *)a2 + 8LL) != 0 )
      v2 = **(__int16 ***)a2;
    else
      v2 = &word_10A89FC26;
    v9 = (unsigned int)(int)sub_100FB7490(a1: v2);
    sub_1014921E4(a1: v9);
    if ( (unsigned __int8)byte_10D21E08C[0] >= 4u )
      sub_10106FB24(
        a1: (__int64)byte_10D21E08C,
        a2: &off_10B64DC28,
        a3: v10,
        a4: v11,
        a5: v12,
        a6: v13,
        a7: v14,
        a8: v15,
        a9: v9);
  }
}
~~~

### Facts directly visible in this caller

1. The call to `sub_1014921E4` occurs only in the `else` branch where `*(int *)(a2 + 8) >= 1`.
2. The caller chooses a UTF-16 pointer (`__int16 *v2`): if `*(_DWORD *)(*(_QWORD *)a2 + 8LL) != 0`, it uses `**(__int16 ***)a2`; otherwise it uses the empty-string-like global `word_10A89FC26`.
3. It passes that pointer to `sub_100FB7490`, casts the returned value to `int` and then to an unsigned 32-bit value stored in `v9`, and passes `v9` as `a1` to `sub_1014921E4`.
4. At log verbosity 4 or higher, the caller logs `v9` after the frame-pacer call.
5. The branch where `*(int *)(a2 + 8) < 1` does not call `sub_1014921E4`; it takes a separate diagnostic path when logging is enabled.

### Interpretation boundary

- This caller establishes that its `a1` argument to `sub_1014921E4` is derived from the return value of `sub_100FB7490`, with a UTF-16 string pointer as that helper's input.
- The helper's exact conversion semantics, accepted input format, error behavior, and the origin/meaning of the supplied text are not yet established. Do not yet label the result as a particular FPS setting or menu option.
- Only the caller at `sub_1014993B4` has been examined. The other two call sites remain unresolved.

### Next single IDA target

Open and decompile `sub_100FB7490` to identify what it does with the UTF-16 input and what value it returns. Do not move to the other callers until this helper is understood.

### Evidence boundary

Confirmed here: the user-supplied caller pseudocode; the call to `sub_1014921E4`; the selected UTF-16 pointer source; the call to `sub_100FB7490`; and the cast/forwarding of its return value as `v9`.  
Not confirmed here: the helper's conversion behavior, the semantic meaning of the text, actual runtime input values, or any relation to a specific CVar. No binary patch or runtime test is represented by this caller excerpt.

## IDA — numeric text conversion helper (sub_100FB7490)

Date: 2026-12-30  
Evidence source: complete decompiler excerpt supplied by the user in chat.  
Function VA: 0x100FB7490 (from IDA symbol label).  
Known caller in this investigation: sub_1014993B4.  
Binary version / Mach-O identity for this exact excerpt: not restated by the user; do not infer it from adjacent reports.

### User-provided decompilation

The following pseudocode is preserved from the user's submission, with only whitespace and Markdown formatting normalized. It is decompiler output, not original source code.

~~~cpp
double __fastcall sub_100FB7490(unsigned __int16 *a1)
{
  __int64 v1; // x2
  unsigned __int16 *v2; // x8
  int v3; // t1
  void *v4; // x19
  double result; // d0
  double v6; // d8
  _BYTE v7[128]; // [xsp+8h] [xbp-B8h] BYREF
  void *v8; // [xsp+88h] [xbp-38h]
  const char *v9; // [xsp+90h] [xbp-30h]

  v8 = nullptr;
  if ( a1 == nullptr )
    return j__atof(a1: nullptr);
  LODWORD(v1) = -1;
  v2 = a1;
  do
  {
    v1 = (unsigned int)(v1 + 1);
    v3 = *v2++;
  }
  while ( v3 != 0 );
  sub_100FD1824(a1: v7, a2: a1, a3: v1, a4: 1);
  v4 = v8;
  result = j__atof(a1: v9);
  if ( v4 != nullptr )
  {
    v6 = result;
    operator delete(__p: v4);
    return v6;
  }
  return result;
}
~~~

### Facts directly visible in this helper

1. The input type is `unsigned __int16 *`, i.e. a pointer to 16-bit code units; the known caller supplies the selected UTF-16 pointer `v2`.
2. For a non-null input, the function scans code units until the zero terminator and computes the input length.
3. It calls `sub_100FD1824` with a 128-byte local buffer, the input pointer, the computed length, and final argument `1`. The output is subsequently consumed through `v9`; the decompilation shows a temporary-buffer ownership path through `v8`.
4. The function calls `j__atof(v9)` and returns the resulting `double`. If `v8` is non-null, it saves the result, frees that temporary allocation with `operator delete`, and returns the saved value.
5. For a null input, it directly calls `j__atof(nullptr)`. The behavior of that null call is not inferred here.

### What this establishes for the frame-pacer caller

- In `sub_1014993B4`, the result of `sub_100FB7490(v2)` is explicitly converted to `int`, then to an unsigned 32-bit value stored in `v9`, before being passed to `sub_1014921E4(v9)`.
- Therefore, on this caller path, the frame-pacer's `a1` is derived from parsing a numeric value from the selected UTF-16 text, then applying the caller's integer conversion. It is not passed directly from the `t.MaxFPS` CVar in the shown code.
- This identifies the conversion helper, but it does not identify who produced the input text, what exact values it contains at runtime, or whether the text represents a menu choice, a platform setting, or another source.
- The implementation and encoding behavior of `sub_100FD1824` have not been independently inspected; do not assume a particular character encoding from this excerpt alone.

### Next single IDA target

Open and decompile the second known caller, `sub_101499460` (call site `sub_101499460+0x70`), and inspect the argument expression passed to `sub_1014921E4`. Do not skip ahead to the third caller or the object initializer yet.

### Evidence boundary

Confirmed here: the user-supplied pseudocode; UTF-16 input scanning; call to `sub_100FD1824`; call to `atof`; temporary allocation cleanup; and the known caller's int/uint32 conversion before forwarding the value.  
Not confirmed here: the exact conversion performed by `sub_100FD1824`, the runtime text/value, the origin/meaning of that text, null-input behavior, or any direct connection to a CVar. No binary patch or runtime test is represented by this helper excerpt.

## IDA — second caller of iOS frame-pacer rate selection (sub_101499460)

Date: 2026-12-30  
Evidence source: complete decompiler excerpt supplied by the user in chat.  
Caller VA: 0x101499460 (from IDA symbol label).  
Call site: sub_101499460+0x70, BL sub_1014921E4.  
Binary version / Mach-O identity for this exact excerpt: not restated by the user; do not infer it from adjacent reports.

### User-provided decompilation

The following pseudocode is preserved from the user's submission, with only whitespace and Markdown formatting normalized. It is decompiler output, not original source code.

~~~cpp
__int64 __fastcall sub_101499460(__int64 a1, __int64 a2)
{
  unsigned __int16 *v2; // x0
  __int64 v3; // x2
  __int64 v4; // x3
  __int64 v5; // x4
  __int64 v6; // x5
  __int64 v7; // x6
  __int64 v8; // x7
  int v9; // w19
  __int64 v10; // x2
  __int64 v11; // x3
  __int64 v12; // x4
  __int64 v13; // x5
  __int64 v14; // x6
  __int64 v15; // x7
  char v17; // [xsp+0h] [xbp-20h]

  if ( *(int *)(a2 + 8) < 1 )
  {
    if ( (unsigned __int8)byte_10D21E08C[0] >= 4u )
    {
      v17 = sub_10149233C();
      sub_10106FB24(
        a1: (__int64)byte_10D21E08C,
        a2: off_10B64DC48,
        a3: v3,
        a4: v4,
        a5: v5,
        a6: v6,
        a7: v7,
        a8: v8,
        a9: v17);
    }
  }
  else
  {
    if ( *(_DWORD *)(*(_QWORD *)a2 + 8LL) != 0 )
      v2 = **(unsigned __int16 ***)a2;
    else
      v2 = (unsigned __int16 *)&word_10A89FC26;
    v9 = (int)sub_100FB7490(a1: v2);
    sub_1014921E4(a1: v9);
    if ( (unsigned __int8)byte_10D21E08C[0] >= 4u )
      sub_10106FB24(
        a1: (__int64)byte_10D21E08C,
        a2: &off_10B64DC28,
        a3: v10,
        a4: v11,
        a5: v12,
        a6: v13,
        a7: v14,
        a8: v15,
        a9: v9);
  }
  return 1;
}
~~~

### Facts directly visible in this caller

1. The call to `sub_1014921E4` occurs only in the `else` branch where `*(int *)(a2 + 8) >= 1`.
2. The caller chooses a UTF-16 pointer (`unsigned __int16 *v2`): if `*(_DWORD *)(*(_QWORD *)a2 + 8LL) != 0`, it uses `**(unsigned __int16 ***)a2`; otherwise it uses the address of `word_10A89FC26` cast to an unsigned 16-bit pointer.
3. It passes the selected text pointer to `sub_100FB7490`, casts the returned `double` directly to `int` in `v9`, and passes `v9` as `a1` to `sub_1014921E4`.
4. At log verbosity 4 or higher, the caller logs `v9` after the frame-pacer call.
5. The function returns integer `1` on the shown path after either branch.
6. The branch where `*(int *)(a2 + 8) < 1` does not call `sub_1014921E4`; it takes a separate diagnostic path when logging is enabled.

### Comparison with the first caller

- This repeats the same visible text-to-rate path as `sub_1014993B4`: select a UTF-16 pointer, call `sub_100FB7490`, convert its `double` result to an integer, and pass that integer to `sub_1014921E4`.
- Unlike the first caller's explicit `(unsigned int)(int)` assignment, this caller stores the conversion directly in an `int` local. Both callers therefore feed an integer-converted parser result to the frame-pacer, but their surrounding return/dispatch semantics differ.
- The supplied excerpt does not establish the semantic identity of the input text, its runtime contents, or why the caller is invoked.

### Next single IDA target

Open and decompile the remaining known caller, `sub_1019AFBE8`, at call site `sub_1019AFBE8+0x2C`. Inspect the argument expression passed to `sub_1014921E4`. Do not skip ahead to the object initializer or qword xrefs yet.

### Evidence boundary

Confirmed here: the user-supplied pseudocode; the call to `sub_1014921E4`; the selected UTF-16 pointer source; the call to `sub_100FB7490`; direct conversion of its `double` result to `int`; logging of that integer at verbosity 4 or higher; and the function's return value `1`.  
Not confirmed here: the runtime text/value, the origin/meaning of that text, the semantics of the surrounding dispatch, or any direct connection to a CVar. No binary patch or runtime test is represented by this caller excerpt.

## IDA — third caller of iOS frame-pacer rate selection (sub_1019AFBE8)

Date: 2026-12-30  
Evidence source: complete decompiler excerpt supplied by the user in chat.  
Caller VA: 0x1019AFBE8 (from IDA symbol label).  
Call site: sub_1019AFBE8+0x2C, BL sub_1014921E4.  
Binary version / Mach-O identity for this exact excerpt: not restated by the user; do not infer it from adjacent reports.

### User-provided decompilation

The following pseudocode is preserved from the user's submission, with only whitespace and Markdown formatting normalized. It is decompiler output, not original source code.

~~~cpp
__int64 sub_1019AFBE8()
{
  __int64 result; // x0
  __int64 v1; // x2
  __int64 v2; // x3
  __int64 v3; // x4
  __int64 v4; // x5
  __int64 v5; // x6
  __int64 v6; // x7

  dword_10D53E544 = 0;
  if ( dword_10D53E540 != 0 )
  {
    dword_10D53E540 = 0;
    result = sub_1014921E4(a1: 60);
    if ( (unsigned __int8)byte_10D53D898 >= 5u )
      return sub_10106FB24(
               a1: (__int64)&byte_10D53D898,
               a2: &off_10B6919E0,
               a3: v1,
               a4: v2,
               a5: v3,
               a6: v4,
               a7: v5,
               a8: v6,
               a9: dword_10D53E540);
  }
  return result;
}
~~~

### Facts directly visible in this caller

1. The function unconditionally clears `dword_10D53E544`.
2. It calls `sub_1014921E4(60)` only if `dword_10D53E540` was nonzero on entry.
3. On that branch it first clears `dword_10D53E540`, then calls the frame-pacer selector with the literal integer argument `60`.
4. If log verbosity `byte_10D53D898` is at least 5, it logs after clearing the flag and after the frame-pacer call; the logged `dword_10D53E540` value is therefore zero on this branch.
5. The decompiler excerpt declares a local `result` and returns it even when the conditional branch is not entered. The excerpt alone does not establish whether the original machine-level control flow guarantees a defined value in that path; do not infer additional semantics from the decompiler's local-variable recovery.

### Interpretation

- Unlike the first two callers, this caller does not parse a supplied text value. It directly requests rate `60` from `sub_1014921E4`, conditionally on a nonzero state flag that it then clears.
- This is a concrete path that can re-issue a 60-FPS frame-pacer request during a state transition/reset. It is not evidence that the path runs continuously, nor does the excerpt identify what `dword_10D53E540` represents or which event enters this function.
- With `UIScreen.maximumFramesPerSecond=120` and dynamic-max-FPS enabled, the downstream function computes `v4 = 120 / 60 = 2` for this request. The object receiving the formatted value is still unidentified, so the exact underlying setting/API must not yet be named.
- This completes inspection of all three known Xrefs to `sub_1014921E4`. Two callers pass an integer parsed from selected UTF-16 text; the third conditionally passes literal `60`.

### Next single IDA target

Inspect the data xrefs to `qword_10D21E050`: press `X` on that global and identify the references that initialize or write the pointer. Start with the write/initialization reference, if present. Do not patch the global or assume its object class. The purpose is to identify the object whose vtable method at byte offset `0x90` receives the formatted interval string.

### Evidence boundary

Confirmed here: the user-supplied caller pseudocode; unconditional clearing of `dword_10D53E544`; conditional clearing of `dword_10D53E540`; literal call `sub_1014921E4(60)`; and the conditional verbosity-5 logging.  
Not confirmed here: the semantic name of either state dword, the event that invokes this function, whether this reset path executes during normal gameplay, the identity of `qword_10D21E050`, or the runtime effect of the 60 request. No binary patch or runtime test is represented by this caller excerpt.

## IDA — data xrefs to frame-pacer target global (qword_10D21E050)

Date: 2026-12-30  
Evidence source: complete Xrefs listing supplied by the user from IDA.  
Target global: qword_10D21E050.  
Binary version / Mach-O identity for this exact Xrefs listing: not restated by the user; do not infer it from adjacent reports.

### User-provided Xrefs

The following entries are preserved exactly in substance and order; only the table formatting has been normalized.

| Direction | Type | Address | Instruction |
|---|---|---|---|
| Up | o | sub_1014921E4+28 | `ADRP X21, #qword_10D21E050@PAGE` |
| Up | r | sub_1014921E4+2C | `LDR X8, [X21,#qword_10D21E050@PAGEOFF]` |
| Up | r | sub_1014921E4:loc_1014922A0 | `LDR X19, [X21,#qword_10D21E050@PAGEOFF]` |
| Up | o | sub_1014921E4+134 | `ADRP X21, #qword_10D21E050@PAGE` |
| Up | r | sub_1014921E4+138 | `LDR X8, [X21,#qword_10D21E050@PAGEOFF]` |
| Up | o | sub_109E74C14+30 | `ADRL X8, qword_10D21E050` |

### Facts directly visible in this Xrefs list

1. Five listed references are inside `sub_1014921E4` itself: two page-address materializations and three loads of the global pointer.
2. The only listed reference outside the target function is at `sub_109E74C14+0x30`, where the instruction materializes the address of `qword_10D21E050` into `X8`.
3. The external instruction is `ADRL X8, qword_10D21E050`; this instruction obtains the global's address. The Xrefs excerpt alone does not show a store into the global and does not prove that `sub_109E74C14` is a constructor or initializer.
4. The list therefore narrows the next static inspection target to `sub_109E74C14`, specifically the use of `X8` after the `ADRL` and any called helper that may receive this address.

### Next single IDA target

Open and decompile `sub_109E74C14` (start at `0x109E74C14`, press `F5`). Inspect the instructions/decompiler output immediately after the `ADRL X8, qword_10D21E050` reference and determine whether the address is passed to another function, dereferenced, or written through. Send the full pseudocode of this function. Do not rename the global, identify its class, or patch it yet.

### Evidence boundary

Confirmed here: the six Xrefs entries and their directions/types/locations/instructions exactly as supplied by the user; five are internal to `sub_1014921E4`, and one external address reference occurs in `sub_109E74C14+0x30`.  
Not confirmed here: a write to `qword_10D21E050`, the identity or role of `sub_109E74C14`, whether it initializes the global, the global's object class, or the meaning of the vtable method at offset `0x90`.

## IDA — guarded initialization path for qword_10D21E050 (sub_109E74C14)

Date: 2026-12-30  
Evidence source: complete decompiler excerpt supplied by the user in chat.  
Function VA: 0x109E74C14 (from IDA symbol label).  
This is the only external Xref to `qword_10D21E050` in the user's preceding Xrefs list.  
Binary version / Mach-O identity for this exact excerpt: not restated by the user; do not infer it from adjacent reports.

### User-provided decompilation

The following pseudocode is preserved from the user's submission, with only whitespace and Markdown formatting normalized. It is decompiler output, not original source code.

~~~cpp
__int64 sub_109E74C14()
{
  __int64 *v0; // x19
  __int64 v1; // x0
  __int64 v2; // x0
  _QWORD *v3; // x0

  if ( __cxa_guard_acquire(a1: (__guard *)&byte_10D21E058) == 0 )
    return sub_107C079A0();
  v1 = sub_107C07994();
  if ( v1 == 0 )
  {
    sub_107C05510();
    v1 = *v0;
  }
  v2 = sub_107C07988(a1: v1);
  v3 = sub_107C079A8(a1: &qword_10D21E050, a2: v2);
  return sub_107C079AC(a1: v3);
}
~~~

### Facts directly visible in this function

1. The function calls `__cxa_guard_acquire(&byte_10D21E058)`. If it returns zero, this path does not repeat the initialization sequence and instead returns `sub_107C079A0()`.
2. If the guard is acquired, it calls `sub_107C07994()`.
3. If that helper returns zero, the function calls `sub_107C05510()` and then loads `v1 = *v0`. The decompiler shows `v0` as a local pointer but does not show where it was initialized; its provenance must be resolved from assembly/register data or the helper's effects rather than guessed.
4. The resulting `v1` is passed to `sub_107C07988`.
5. The result `v2` is then passed as the second argument to `sub_107C079A8`, whose first argument is explicitly `&qword_10D21E050`. This is the first confirmed code path in the examined chain that passes the address of the target global to a helper that may initialize/store through it.
6. The pointer returned by `sub_107C079A8` is passed to `sub_107C079AC`, and that helper's result is returned. The role of this final helper is not established by this excerpt.

### Bounded interpretation

- This is a guarded, one-time initialization path for state associated with `byte_10D21E058`. The guard is the same byte checked by `sub_1014921E4` before it reads `qword_10D21E050`.
- `sub_107C079A8(&qword_10D21E050, v2)` is the most direct next target because it receives both the address of the global storage slot and the value produced by `sub_107C07988`. It may perform the actual storage or wrap/decorate the object before storage; the exact behavior is not visible yet.
- Do not yet label `sub_109E74C14` a constructor in the C++ object-model sense, name the object class, or claim that `qword_10D21E050` is a CVar. The helper sequence and the fast path `sub_107C079A0()` remain unidentified.
- The decompiler's `v0` recovery is incomplete in the supplied text. Do not treat `*v0` as a verified pointer source until the relevant assembly or called helper establishes it.

### Next single IDA target

Open and decompile `sub_107C079A8` (jump to `0x107C079A8` with `G`, then `F5`). Focus on how its first parameter (the address `&qword_10D21E050`) and second parameter (`v2`) are used. Send the full pseudocode. Do not proceed to the other helper functions until this one is understood.

### Evidence boundary

Confirmed here: the user-supplied decompilation; use of `__cxa_guard_acquire` with `byte_10D21E058`; the conditional initialization path; the helper-call order; and the explicit passing of `&qword_10D21E050` to `sub_107C079A8`.  
Not confirmed here: the meaning of `sub_107C07994`, `sub_107C05510`, `sub_107C07988`, `sub_107C079A8`, or `sub_107C079AC`; the source of `v0`; the exact object class; whether the helper stores the pointer directly; or the meaning of the vtable method at offset `0x90`. No binary patch or runtime test is represented by this decompilation.


## IDA automation — iOS frame-pacer autotrace

Date: 2026-12-30
Purpose: automate the next static pass after identifying the iOS frame-pacer entrypoint and the guarded object-storage path.

### Existing-tool review and implementation choice

- The existing SpTry2/tools/ida_string_xref_audit.py already scans FPS/frame-rate strings and the known t.MaxFPS registration/value globals. It was the closest reusable tool in SpTry2, so it was extended rather than creating a duplicate IDA script.
- The neznay tool inventory was reviewed by directory and README: archive/source/tools/core_sdk_explorer/ (183 entries) is focused on core/reflection/FName/SDK extraction; archive/source/tools/map_asset_inventory/chest_probe/ida/ (20 entries) and the related root-level IDA probes (62 entries) cover map, Lua, IoStore, and other specific subsystems. No FPS/frame-pacer trace tool was found.
- The closest neznay candidates were read in full: the Pak/IoStore symbol and data-record xref tracer uses IoStore-specific filters and fixed startup EAs; the provider-vtable tracer targets a different object and fixed virtual slots; the iOS command-line configuration tracer follows an unrelated configuration path and applies an IDB rename/comment delta. None is a safe direct fit for this frame-pacer path.
- The updated SpTry2 helper therefore reuses the established string/xref collector and adds this investigation-specific trace within the same file.

### Added trace coverage

- Resolves functions by their active IDA symbol names, not absolute EAs: sub_1014921E4, sub_1014993B4, sub_101499460, sub_1019AFBE8, sub_109E74C14, sub_107C079A8, and sub_100FB7490.
- Adds qword_10D21E050 to the existing data-symbol incoming-xref audit.
- For each resolved target, records code callers, disassembly, direct call targets, referenced data-symbol names, indirect BLR-family callsites and their surrounding instruction windows, plus Hex-Rays pseudocode when available.
- Automatically dumps one-hop direct callees of sub_109E74C14 and sub_107C079A8, so the object-storage helper and its immediate implementation helpers are collected in one IDA run.
- Heuristically marks an indirect-call context that contains an immediate matching 0x90/144 as a possible vtable-slot candidate. This is a lead only; the disassembly and pseudocode must confirm the actual load/dispatch chain.

### Output and safety boundaries

- Report path: the existing ~/SpTry2/reports/IDA_FramePacer_AutoTrace_<timestamp>.txt; the script refuses to create the report if the established reports directory is missing or if its timestamped output already exists.
- After writing the report, the IDAPython script invokes the existing ~/SpTry2/tools/send_ida_report.sh with this exact path. The sender now recognizes the IDA_FramePacer_AutoTrace_ prefix and performs the established guarded pull/check/commit/push/hash-readback workflow; it does not stage unrelated changes.
- Read-only: no IDB renames/comments, no executable-byte patches, no process attachment, no live-memory reads, and no core scan.
- Dependencies: IDAPython modules available inside IDA; Hex-Rays is optional for pseudocode. No separate Python packages or UE installation are required.
- The script source and its sender integration were updated and read back from GitHub. They have not yet been executed in the user's IDA database; the actual xref counts, helper bodies, vtable method target, and cause of the 60 FPS presentation limit remain unverified.
- This autotrace supersedes the manual next action of opening only sub_107C079A8: run the updated script once and review its consolidated report. Do not patch qword_10D21E050, the config byte, or a guessed sync-interval setting based only on the heuristic.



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

## Second IDA autotrace — exact RHI CVar and iOS display-link behavior (30.12.2026)

Evidence: `reports/IDA_FramePacer_AutoTrace_20261230_220147_123980.txt` (879,838 bytes; Git blob `c276e751614d1c87937c7ad48f411a1f262bdd2e`; committed in `fa64cb89f2999f10b231772a221badc23ecd0f7d`). This run resolved all 21 configured frame-pacer symbols and is static IDB evidence only.

### Exact CVar identities

- `sub_109E74BBC` is a guarded initializer that looks up the literal `rhi.syncinterval` via `sub_107C079A4` and stores the returned IConsoleVariable reference in `qword_10D21E040`.
- `sub_109E74B64` similarly looks up `r.vsync` and stores its reference in `qword_10D21E030`.
- Therefore the name `rhi.SyncInterval` is no longer just inferred from the VSync help text: the exact runtime CVar key `rhi.syncinterval` is present in the lookup code. The related help text defines 0 as unlocked/present immediately, 1 as every VBlank, 2 as every second VBlank, etc.

### How FIOSFramePacer applies the interval

`-[FIOSFramePacer run:]` creates a `CADisplayLink` targeting `signal:`. If `EnablePresentPacing` is false, its initial preferred rate is computed as:

[
\text{preferredFPS} = \frac{\text{baseFPS}}{\text{dword\_10D06B860}}
]

Here `baseFPS` is `UIScreen.mainScreen.maximumFramesPerSecond` when IOSRuntimeSettings key `b` bit 0 is set, or 60 otherwise. If `EnablePresentPacing` is true, the initial preferred rate passed is 0.

In `-[FIOSFramePacer signal:]`:

1. It checks the current `r.vsync` value at `qword_10D21E030 + 4`; values below 1 skip this VSync update path.
2. It reads the current `rhi.syncinterval` value at `qword_10D21E040 + 4`, falling back to `dword_10D06B860` if the reference is unavailable.
3. If the interval differs from the cached `dword_10D06B860`, it updates that cache, obtains the same 60-Hz-or-screen-maximum base rate, and calls `CADisplayLink.setPreferredFramesPerSecond(baseFPS / interval)`.
4. It records the derived preferred rate in `dword_10D5387B0`.

This is a concrete iOS-side frame-rate limiter, separate from `t.MaxFPS`. On a 120-Hz display, an active interval of 2 yields a preferred display-link rate of 60. Static analysis does not prove which value is active in the user's runtime session.

### Keep the two object slots separate

- `qword_10D21E040` is the resolved `rhi.syncinterval` IConsoleVariable reference used by `signal:`.
- `qword_10D21E030` is the separate `r.vsync` IConsoleVariable reference.
- `qword_10D21E050` is the object written by `sub_1014921E4` through vtable slot `+0x90`. Its initializer calls the console-manager vtable at `+0xB8` with `("r", 1)`, then stores the returned pointer. The IDA report does not yet prove that this object is the same CVar instance as `qword_10D21E040` or that its setter updates that CVar. This is the next critical link to resolve.

### Frame-pace getter and command

`sub_10149233C` is the getter counterpart: it reads the object in `qword_10D21E060` via vtable slot `+0xA8` and returns base rate divided by the current value. It is called by `GameUserSettings::execGetFramePace`. The setter callers `sub_1014993B4` and `sub_101499460` parse the input and call `sub_1014921E4`; their registration callback linkage remains to be confirmed through the `r.SetFramePace` command object's vtable/delegate data.

### Follow-up

Extend the existing audit to include the new CVar globals and helper functions, trace the second reference path to `rhi.syncinterval` (`sub_109F22CE0`), and compare the object/vtable used by `qword_10D21E050` against the real CVar reference at `qword_10D21E040`. Also inspect how the `r.SetFramePace` registration reaches its setter/getter callbacks. No executable patch or runtime modification was made.
