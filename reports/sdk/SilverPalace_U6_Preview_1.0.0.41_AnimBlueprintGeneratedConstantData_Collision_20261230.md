# U6 Preview .41 — duplicate AnimBlueprintGeneratedConstantData investigation

Date: 2026-12-30  
Build: `1.0.0.41`  
Evidence source: full JSON records pasted by the user from a read-only scan of the existing U5 Reflection Catalog. This file preserves both complete result objects, including every reported child-field address.

## Input identity

- Source Catalog: `~/neznay/archive/data/SilverPalace_Reflection_Catalog_U5_1.0.0.41_20261224_191115_107510.jsonl.gz`
- Bytes: `36,352,898`
- SHA256: `5300368debbe137164f9fda3c3eec4f8c7fc737407f147e8d6a4c1fc7df43399`
- Target UObject addresses: `0x99D7C2E70`, `0x9A16C3AB0`
- Terminal readback: `FOUND_RECORDS=2/2`
- Header readback for both: 96 bytes, `raw_header_status=OK`

## Findings

1. These are two distinct UObject registry entries, not one record duplicated by the U6 renderer:
   - `0x99D7C2E70`: `registry_index=306166`, `InternalIndex=306166`.
   - `0x9A16C3AB0`: `registry_index=284477`, `InternalIndex=284477`.
2. Both are `ScriptStruct` objects with the same `ClassPrivate` target (`0x9B7B70C10`, class `ScriptStruct`).
3. Their FName identity is identical and directly verified from each UObject header at `+0x18`: Entry ID `7334169`, Number `0`. The FName Number restoration is not the cause; no numeric suffix is present in the source identity.
4. Their immediate Outer pointers are different:
   - `0xA04D34810` — `ABP_ALI_N_CynthiaCatLocomotion_C` (`AnimBlueprintGeneratedClass`).
   - `0x9FD4A3010` — `ABP_Horse_SkeletalConrtol_C` (`AnimBlueprintGeneratedClass`).
5. Their full object paths are different and identify separate Blueprint assets:
   - `/Game/LogicRes/Configs/SPCharacterDataDriven/InstanceCharacterData/Cynthia/CatData/AnimBP/ABP_ALI_N_CynthiaCatLocomotion/ABP_ALI_N_CynthiaCatLocomotion_C/AnimBlueprintGeneratedConstantData`
   - `/Game/LogicRes/DevelopGame/Horse/AnimBP/ABP_Horse_SkeletalConrtol/ABP_Horse_SkeletalConrtol_C/AnimBlueprintGeneratedConstantData`
6. Both share the same parent `USCRIPTSTRUCT AnimBlueprintConstantData` at `0x9B525DDD0`, but have separate child-property chains:
   - first: 63 fields, 63 owner-tag matches, zero mismatches; `PropertiesSize` candidate `0x7E8` (2024).
   - second: 68 fields, 68 owner-tag matches, zero mismatches; `PropertiesSize` candidate `0x838` (2104).
7. `outer_path_status=ROOT` describes the result of traversing the complete Outer chain: traversal reached its terminal root. It does **not** mean the current struct has a null immediate Outer. Both records have a non-null immediate Outer pointer and a full object path. The earlier interpretation of ROOT as “this object has no Outer” was incorrect.

## Conclusion and next implementation target

The collision is a real duplicate base FName shared by two distinct Blueprint-generated ScriptStruct objects. It is not a FName Number decoding defect.

The two objects are distinguishable by their full object paths / owning generated classes. The U6 renderer implementation now uses a deterministic owner-qualified global C++ identifier for duplicate `UCLASS/USCRIPTSTRUCT` base names:

```text
<base>_Outer_<sanitized Outer name>_Path_<first 12 uppercase hex SHA256(immediate Outer object path)>
```

Qualification is accepted only when all available evidence agrees: the UObject raw header pointer at `+0x20` equals the Catalog Outer address; that address resolves to a `UCLASS` record with the same name and object class; the child's `object_path` ends with its own name and has the Outer name as its immediate parent segment; and the Outer record's own `object_path` equals that parent path. If any gate fails, or the generated identifier conflicts with another type, the original base identifiers remain and the collision stays visible. No FName Number or registry-index suffix is invented.

The reference binder remains address-based. The renderer carries base/emitted identifier, resolution status, Outer and object-path evidence into JSON, and readback recomputes the path qualification from that evidence. A focused self-test fixture for two generated classes and address-bound references has been added.

Implementation commit: `e2ea4ee952a8ad7509d67be1b8ac2a282c3471b0`. The self-test and new dual-build Preview runs have not yet been executed locally, so the original `.41` collision is still OPEN pending actual verification: both target records must be present in the selected JSON with `OWNER_PATH_DISAMBIGUATED` status and distinct C++ identifiers, and the selected Preview audit must report `CPP_TYPE_IDENTIFIER_COLLISIONS=0` with `JSON_SCHEMA_AND_POPULATION_READBACK=PASS`. `TYPE_NAME_COLLISION_GROUPS_UNRESOLVED` is a whole-Catalog metric, not a selected-Preview acceptance gate. `GENERATED_HEADER_COMPILER_VALIDATION=NOT_RUN`; `STAGE5_SDK_EXPORT_AUTHORIZED=NO`.

`GENERATED_HEADER_COMPILER_VALIDATION=NOT_RUN`  
`STAGE5_SDK_EXPORT_AUTHORIZED=NO`

## Complete preserved result objects

### UObject `0x99D7C2E70`

```json
{
  "address": "0x99D7C2E70",
  "registry_index": 306166,
  "name": "AnimBlueprintGeneratedConstantData",
  "object_class": "ScriptStruct",
  "class_object": {
    "address": "0x9B7B70C10",
    "registry_index": 9,
    "name": "ScriptStruct",
    "object_class": "Class"
  },
  "outer": {
    "address": "0xA04D34810",
    "registry_index": 306158,
    "name": "ABP_ALI_N_CynthiaCatLocomotion_C",
    "object_class": "AnimBlueprintGeneratedClass"
  },
  "object_path": "/Game/LogicRes/Configs/SPCharacterDataDriven/InstanceCharacterData/Cynthia/CatData/AnimBP/ABP_ALI_N_CynthiaCatLocomotion/ABP_ALI_N_CynthiaCatLocomotion_C/AnimBlueprintGeneratedConstantData",
  "outer_path_status": "ROOT",
  "raw_header_bytes": 96,
  "internal_index_at_0x0C": 306166,
  "class_private_at_0x10": "0x9B7B70C10",
  "fname_words_at_0x18": [
    7334169,
    0
  ],
  "outer_pointer_at_0x20": "0xA04D34810",
  "super_struct_pointer_at_0x40": "0x9B525DDD0",
  "super_struct": {
    "address": "0x9B525DDD0",
    "registry_index": 14786,
    "name": "AnimBlueprintConstantData",
    "object_class": "ScriptStruct"
  },
  "child_properties": {
    "head": "0xA03E35550",
    "chain_status": "NULL_TERMINATED",
    "field_count": 63,
    "owner_tag1_and_owner_match": 63,
    "owner_mismatch_or_other_tag": 0,
    "field_addresses": [
      "0xA03E35550",
      "0xA03E355F0",
      "0xA03E35690",
      "0xA03E35730",
      "0xA03E357D0",
      "0xA03E35870",
      "0xA03E35910",
      "0xA03E35A50",
      "0xA03E35B90",
      "0xA03E35CD0",
      "0xA03E35D70",
      "0xA03E35E10",
      "0xA03E35EB0",
      "0xA03E35F50",
      "0xA03E35FF0",
      "0xA03E36090",
      "0xA03E36130",
      "0xA03E36270",
      "0xA03E36310",
      "0xA03E363B0",
      "0xA03E36450",
      "0xA03E364F0",
      "0xA03E36590",
      "0xA03E36630",
      "0xA03E366D0",
      "0xA03E36770",
      "0xA03E36810",
      "0xA03E368B0",
      "0xA03E36950",
      "0xA03E369F0",
      "0xA03E36A90",
      "0xA03E36B30",
      "0xA03E36BD0",
      "0xA03E36C70",
      "0xA03E36D10",
      "0xA03E36DB0",
      "0xA03E36E50",
      "0xA03E36EF0",
      "0xA03E36F90",
      "0xA03E37030",
      "0xA03E370D0",
      "0xA03E37170",
      "0xA03E37210",
      "0xA03E372B0",
      "0xA03E37350",
      "0xA03E373F0",
      "0xA03E37490",
      "0xA03E37530",
      "0xA03E375D0",
      "0xA03E37670",
      "0xA03E37710",
      "0xA03E377B0",
      "0xA03E37850",
      "0xA03E378F0",
      "0xA03E37990",
      "0xA03E37A30",
      "0xA03E37AD0",
      "0xA03E37B70",
      "0xA03E37C10",
      "0xA03E37CB0",
      "0xA03E37D50",
      "0xA03E37DF0",
      "0xA03E37E90"
    ]
  },
  "raw_header_status": "OK"
}
```

### UObject `0x9A16C3AB0`

```json
{
  "address": "0x9A16C3AB0",
  "registry_index": 284477,
  "name": "AnimBlueprintGeneratedConstantData",
  "object_class": "ScriptStruct",
  "class_object": {
    "address": "0x9B7B70C10",
    "registry_index": 9,
    "name": "ScriptStruct",
    "object_class": "Class"
  },
  "outer": {
    "address": "0x9FD4A3010",
    "registry_index": 284467,
    "name": "ABP_Horse_SkeletalConrtol_C",
    "object_class": "AnimBlueprintGeneratedClass"
  },
  "object_path": "/Game/LogicRes/DevelopGame/Horse/AnimBP/ABP_Horse_SkeletalConrtol/ABP_Horse_SkeletalConrtol_C/AnimBlueprintGeneratedConstantData",
  "outer_path_status": "ROOT",
  "raw_header_bytes": 96,
  "internal_index_at_0x0C": 284477,
  "class_private_at_0x10": "0x9B7B70C10",
  "fname_words_at_0x18": [
    7334169,
    0
  ],
  "outer_pointer_at_0x20": "0x9FD4A3010",
  "super_struct_pointer_at_0x40": "0x9B525DDD0",
  "super_struct": {
    "address": "0x9B525DDD0",
    "registry_index": 14786,
    "name": "AnimBlueprintConstantData",
    "object_class": "ScriptStruct"
  },
  "child_properties": {
    "head": "0x9FD1DF2B0",
    "chain_status": "NULL_TERMINATED",
    "field_count": 68,
    "owner_tag1_and_owner_match": 68,
    "owner_mismatch_or_other_tag": 0,
    "field_addresses": [
      "0x9FD1DF2B0",
      "0x9FD1DF350",
      "0x9FD1DF3F0",
      "0x9FD1DF490",
      "0x9FD1DF530",
      "0x9FD1DF5D0",
      "0x9FD1DF670",
      "0x9FD1DF710",
      "0x9FD1DF7B0",
      "0x9FD1DF8F0",
      "0x9FD1DF990",
      "0x9FD1DFA30",
      "0x9FD1DFAD0",
      "0x9FD1DFB70",
      "0x9FD1DFC10",
      "0x9FD1DFCB0",
      "0x9FD1DFD50",
      "0x9FD1DFE90",
      "0x9FD4D4010",
      "0x9FD4D4150",
      "0x9FD4D41F0",
      "0x9FD4D4290",
      "0x9FD4D4330",
      "0x9FD4D43D0",
      "0x9FD4D4470",
      "0x9FD4D4510",
      "0x9FD4D45B0",
      "0x9FD4D4650",
      "0x9FD4D46F0",
      "0x9FD4D4790",
      "0x9FD4D4830",
      "0x9FD4D48D0",
      "0x9FD4D4970",
      "0x9FD4D4A10",
      "0x9FD4D4AB0",
      "0x9FD4D4B50",
      "0x9FD4D4BF0",
      "0x9FD4D4C90",
      "0x9FD4D4D30",
      "0x9FD4D4DD0",
      "0x9FD4D4E70",
      "0x9FD4D4F10",
      "0x9FD4D4FB0",
      "0x9FD4D5050",
      "0x9FD4D50F0",
      "0x9FD4D5190",
      "0x9FD4D5230",
      "0x9FD4D52D0",
      "0x9FD4D5370",
      "0x9FD4D5410",
      "0x9FD4D54B0",
      "0x9FD4D5550",
      "0x9FD4D55F0",
      "0x9FD4D5690",
      "0x9FD4D5730",
      "0x9FD4D57D0",
      "0x9FD4D5870",
      "0x9FD4D5910",
      "0x9FD4D59B0",
      "0x9FD4D5A50",
      "0x9FD4D5AF0",
      "0x9FD4D5B90",
      "0x9FD4D5C30",
      "0x9FD4D5CD0",
      "0x9FD4D5D70",
      "0x9FD4D5E10",
      "0x9FD4D5EB0",
      "0x9FD4D5F50"
    ]
  },
  "raw_header_status": "OK"
}
```

Terminal summary:

```text
FOUND_RECORDS=2/2
```


## Local owner-path regression attempt — NOT PASS
Captured at: 2026-12-30T17:07:19+01:00

### Complete raw command output

```text

===== U6_PREVIEW_1.0.0.31 (exit 1) =====
U6_EXPORT_ERROR=ExportError: SDK_JSON_TYPE_CPP_QUALIFIED_IDENTIFIER_MISMATCH=0x7B914B730
===== U6_PREVIEW_1.0.0.41 (exit 1) =====
U6_EXPORT_ERROR=ExportError: SDK_JSON_TYPE_CPP_QUALIFIED_IDENTIFIER_MISMATCH=0x99D7C2E70
Both Preview runs and JSON outputs are required for the owner-path regression assertion.
```

Interpretation: this run did not satisfy all regression gates. The .41 collision remains open; Stage 5 authorization remains NO.


## Local dual-build regression — readback failure and root cause

User terminal session: 2026-12-30 16:47 (Europe/Brussels).

### Raw output supplied by user

```text
PYTHON_SYNTAX_PASS=5
U6_SELF_TEST_REGISTRY_PATH_ROOT=PASS
U6_SELF_TEST_CATALOG_GOLDEN_FIXTURE_PATH_SCOPE=PASS
U6_SELF_TEST_ADDRESS_NORMALIZATION=PASS
U6_SELF_TEST_FUOBJECT_LAYOUT_ZERO_POINTER_OFFSET=PASS
U6_SELF_TEST_FNAME_DISPLAY_CANDIDATE=PASS
U6_SELF_TEST_REFERENCE_KIND_GATES=PASS
U6_SELF_TEST_ENUM_NAME_AMBIGUITY_GATE=PASS
U6_SELF_TEST_NESTED_RELATION_CONVERSION=PASS
U6_SELF_TEST_NESTED_BYTE_ENUM_SLOT=PASS
U6_SELF_TEST_UNKNOWN_LAYOUT_STATUS=PASS
U6_SELF_TEST_FUNCTION_ALIAS_EVIDENCE=PASS
U6_SELF_TEST_USCRIPTSTRUCT_OWNED_UFUNCTION_SCOPE=PASS
U6_SELF_TEST_DETACHED_PARAMETER_SOURCE_EVIDENCE=PASS
U6_SELF_TEST_NESTED_FIELD_SOURCE_EVIDENCE=PASS
U6_SELF_TEST_CPP_IDENTIFIER_COLLISION_AUDIT=PASS
U6_SELF_TEST_OWNER_PATH_TYPE_NAME_QUALIFICATION=PASS
U6_SELF_TEST_OWNER_PATH_REFERENCE_BINDING=PASS
U6_SELF_TEST=PASS
STAGE5_CONTAINER_ENUM_AND_TYPE_DEPENDENCY_TESTS=PASS
STAGE5_SELF_TEST=PASS
BUILD_DETECTOR_REAL_PROFILE_DATA_SELF_TEST=PASS
BUILD_DETECTOR_REAL_PROFILE_SELECTION_SELF_TEST=PASS
BUILD_DETECTOR_BINARY_IDENTITY_SELF_TEST=PASS
BUILD_DETECTOR_SAME_BINARY_AMBIGUITY_SELF_TEST=PASS
BUILD_DETECTOR_EXPLICIT_VERSION_SELECTION_SELF_TEST=PASS
BUILD_DETECTOR_UNKNOWN_VERSION_REJECTION_SELF_TEST=PASS
BUILD_DETECTOR_INVALID_VERSION_REJECTION_SELF_TEST=PASS
BUILD_DETECTOR_BINARY_MISMATCH_REJECTION_SELF_TEST=PASS
BUILD_DETECTOR_UNKNOWN_BINARY_REJECTION_SELF_TEST=PASS
BUILD_DETECTOR_AMBIGUOUS_PROFILE_REJECTION_SELF_TEST=PASS

U6_PREVIEW_1.0.0.31 (exit 1):
U6_EXPORT_ERROR=ExportError: SDK_JSON_TYPE_CPP_QUALIFIED_IDENTIFIER_MISMATCH=0x7B914B730

U6_PREVIEW_1.0.0.41 (exit 1):
U6_EXPORT_ERROR=ExportError: SDK_JSON_TYPE_CPP_QUALIFIED_IDENTIFIER_MISMATCH=0x99D7C2E70

tools/check.py:
Файлов: 203. Отсутствующих ссылок: 0

LOCAL_SHA=e7a58199465187a7b88ba107195de4ede6c2e1bd
REMOTE_SHA=e7a58199465187a7b88ba107195de4ede6c2e1bd
GIT_CYCLE=PASS; SDK_REGRESSION=NOT_PASS; диагностические результаты сохранены.
```

The two failed exports nevertheless produced `.hpp` files before the JSON readback failure. Their declarations prove the owner-path resolver selected the expected owners:

- `.31`, type `0x7B914B730`: `AnimBlueprintGeneratedConstantData_Outer_ABP_Horse_SkeletalConrtol_C_Path_389691C497EA`.
- `.41`, type `0x99D7C2E70`: `AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_N_CynthiaCatLocomotion_C_Path_05BDAD433AF2`.

Both `.hpp` files are committed in `reports/sdk/`. The full generated JSON outputs were moved by the user's terminal block to the existing local-only `big/sdk/` directory; their byte sizes and SHA256 values are recorded in `BIG_FILES.md`. Their JSON readback did not pass.

### Confirmed root cause

The resolver initially constructed candidates with `__Outer_` and `__Path_`. `stage5.render_type()` then called `stage5.cpp_ident()`, whose implementation collapses all repeated underscores (`re.sub(r"_+", "_", text)`). The emitted HPP identifier therefore contained `_Outer_` / `_Path_`, but `validate_type_cpp_name_record()` recomputed the expected name using the unnormalized `__` form and rejected it. This is a deterministic normalization mismatch, not a failed UObject Outer proof.

### Correction

The candidate now uses single-underscore separators from the outset and passes through `stage5.cpp_ident()` before being stored. A self-test additionally asserts that both qualified names are unchanged by a second `cpp_ident()` call. Outer-pointer/catalog/path verification and address-based reference binding are unchanged. The new `.31` / `.41` Preview runs are still required before closing this collision.