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

## Owner-path normalization regression — PASS
Captured: 2026-12-30T17:15:00+01:00

Build .31 report: /Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.31_20261230_171412_397923.txt
Build .41 report: /Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_171442_836819.txt

### Complete raw test output

```text

=== PYTHON_SYNTAX (exit 0) ===
PYTHON_SYNTAX_PASS=5

=== U6_SELF_TEST (exit 0) ===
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

=== STAGE5_SELF_TEST (exit 0) ===
STAGE5_CONTAINER_ENUM_AND_TYPE_DEPENDENCY_TESTS=PASS
STAGE5_SELF_TEST=PASS

=== BUILD_DETECTOR_SELF_TEST (exit 0) ===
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

=== U6_PREVIEW_1.0.0.31 (exit 0) ===
SILVER PALACE UNIVERSAL SDK EXPORTER — U6
========================================
RUN_LOCAL_TIME=2026-12-30T17:14:34+01:00
TARGET_BUILD=1.0.0.31
PROFILE_ID=silverpalace-content-1.0.0.31
EXPORT_MODE=PREVIEW
SDK_OUTPUT_KIND=U6_RECONSTRUCTION_TEST_NOT_FINAL_STAGE5_SDK
INPUTS_OPENED_READ_ONLY=YES
SQLITE_OPENED=NO
CP37_REQUIRED=NO
CP38_REQUIRED=NO
CP80_REQUIRED=NO

INPUT IDENTITY
U5_CATALOG_PATH=/Users/denisrazuvaev/neznay/archive/data/SilverPalace_Reflection_Catalog_U5_1.0.0.31_20261224_191028_829206.jsonl.gz
U5_CATALOG_BYTES=36753885
U5_CATALOG_SHA256=6026b5d0adbf9ecf08c1d8bb948a0278a2ca1f87e1b7e960b6106114fb0d7292
U5_CATALOG_FIXTURE_VALIDATION=CANONICAL_GOLDEN_BYTE_MATCH
U5_CATALOG_SCHEMA=silverpalace_reflection_catalog/v1
UENUM_INVENTORY_PATH=/Users/denisrazuvaev/neznay/archive/data/SilverPalace_UEnum_Inventory_U6_1.0.0.31_20261224_202250.jsonl.gz
UENUM_INVENTORY_BYTES=1998524
UENUM_INVENTORY_SHA256=82c788590f3df09dcad8203c74737d5ac59d785f79ca153a101bb55a47ebe361
UENUM_INVENTORY_SCHEMA=silverpalace_uenum_inventory/v1
REGISTRY_SHA256=ea5174a7343b93d6474b95ac1312194990d1e915b993d64722bdeab49d608672
CORE_PATH=/Users/denisrazuvaev/sp.multikey.core
CORE_BYTES=11733532672
CORE_MTIME_NS=1797579623114551911
UENUM_CORE_PATH=/Users/denisrazuvaev/sp.multikey.core
UENUM_CORE_MTIME_NS=1797579623114551911
EXECUTABLE_UUID=149022eb5fdb350f8818f8ab7ae9daa0
RUNTIME_SLIDE=0x4D0000

REFLECTION CATALOG
CATALOG_TYPE_COUNTS={'UCLASS': 8542, 'USCRIPTSTRUCT': 8956, 'UFUNCTION': 23141}
CATALOG_RECORD_COUNTS={'reflected_type': 40639, 'reflected_field': 143058, 'reflected_type_relation': 12557, 'reflected_field_relation': 10784, 'reflected_pointer_candidate': 223365}
CHILD_FIELD_REFERENCES=132413
UNIQUE_CHILD_FIELD_REFERENCES=132274
CATALOG_PARTIAL_ROWS=0
NESTED_NAME_RULE_ANOMALIES=1690
PROPERTY_LINK_CANDIDATE_ROWS=163847
REGISTRY_POINTER_CANDIDATE_ROWS=59518

UENUM INVENTORY
UENUM_OBJECTS=3243
UENUM_UNIQUE_NAMES=3243
UENUM_DUPLICATE_NAME_ROWS=0
UENUM_PAIR_ENTRIES=20434
UENUM_PAIR_ARRAY_INVALID_ROWS=0
UENUM_CPP_TYPE_STATUS_COUNTS={'DECODED_UTF16': 3231, 'NULL_DATA_POINTER': 12}
UENUM_PAIR_ARRAY_STATUS_COUNTS={'ALL_PAIR_NAMES_VALID': 3241, 'EMPTY_ARRAY': 2}

SDK OUTPUT
SELECTED_CLASS_ROOTS=5
SELECTED_STRUCT_ROOTS=5
SELECTED_TYPES=815
TYPE_CPP_NAME_RESOLUTION={'policy': 'VERIFIED_OUTER_OBJECT_PATH_OWNER_QUALIFICATION', 'path_hash': 'SHA256_FIRST_12_HEX_OF_IMMEDIATE_OUTER_OBJECT_PATH', 'declaration_type_population': 17498, 'base_identifier_collision_group_count': 3, 'owner_path_qualified_group_count': 2, 'owner_path_qualified_type_count': 58, 'unresolved_collision_group_count': 1, 'resolved_collision_groups': [{'base_cpp_identifier': 'AnimBlueprintGeneratedConstantData', 'qualified_cpp_identifiers': ['AnimBlueprintGeneratedConstantData_Outer_ABP_PlotActor_Common_C_Path_35C3D0B265DE', 'AnimBlueprintGeneratedConstantData_Outer_ABP_PlotActor_Simple_C_Path_9D5942843401', 'AnimBlueprintGeneratedConstantData_Outer_ABP_PlotActorItem_Template_C_Path_DD17F3556C53', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_N_VelocityLocomotionBase_C_Path_1F0498766AD8', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_C_LocomotionBase_Hero_C_Path_42737B076286', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_SpecialMoveBase_C_Path_9CF50614719F', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_Sneak_Template_C_Path_301DAF387617', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_CoupleWalk_Template_C_Path_DD944CF6B11C', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_Snowball_Template_C_Path_5A9C84BA64E1', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_SkCtrl_Munin_C_Path_BF6446A76311', 'AnimBlueprintGeneratedConstantData_Outer_ABP_Weapon_Common_C_Path_03FD7B14CE99', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_Drowsy_Template_C_Path_9E71AD293A8E', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_SkillProcess_Custom_C_Path_6E6C1AD1560E', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_FlashLight_LocomotionBase_C_Path_06F4A48963FF', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_Focus_LocomotionBase_C_Path_97F5CDB5464A', 'AnimBlueprintGeneratedConstantData_Outer_ABP_HandHold_Template_C_Path_134E0EF1C7B0', 'AnimBlueprintGeneratedConstantData_Outer_ABP_BusDoor_C_Path_54BF7A0D21DC', 'AnimBlueprintGeneratedConstantData_Outer_ABP_Horse_SkeletalConrtol_C_Path_389691C497EA', 'AnimBlueprintGeneratedConstantData_Outer_ABP_Horse_C_Path_B10C60BB6FB9', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_RolePresentation_Base_C_Path_B7C17CD905D4', 'AnimBlueprintGeneratedConstantData_Outer_ABP_HorseLocomotion_Template_C_Path_7330113BEB9C', 'AnimBlueprintGeneratedConstantData_Outer_SP_PABP_Pegasus01_C_Path_7791459AA77C', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_SkeletonBlendBase_C_Path_10486E4F9268', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_BeHitBase_C_Path_0044448D953D', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_Humanoid_SkCtrlBase_C_Path_751743A3DE8C', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_DebuffBase_C_Path_1A8F156B70D3', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_SkillProcessBase_C_Path_5CADF515A869', 'AnimBlueprintGeneratedConstantData_Outer_SP_PABP_Munin_C_Path_2CBFEE248272', 'AnimBlueprintGeneratedConstantData_Outer_ABP_CharacterBase_C_Path_D4D2CBEA3017', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_ScenarioBinding_C_Path_4317FE094851', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_LocomoIdle_C_Path_6EABFE781F87', 'AnimBlueprintGeneratedConstantData_Outer_SP_PABP_Lorin_C_Path_28F7F08CFB9E', 'AnimBlueprintGeneratedConstantData_Outer_ABP_JellyFish_C_Path_CE978981EB6B', 'AnimBlueprintGeneratedConstantData_Outer_SK_Bellboy_01_Skeleton_AnimBlueprint_C_Path_DEF6302BA13C'], 'type_addresses': ['0x7B0D49190', '0x7B641D5F0', '0x7B641E4D0', '0x7CD7C6D90', '0x7CD7C6230', '0x7D8BDE850', '0x7ADDFEAF0', '0x7ADDFFB90', '0x7ADDFE070', '0x7ADDFF490', '0x7ADDFE5B0', '0x7ADDFD510', '0x7ADDFC2B0', '0x7ADDFC1D0', '0x7B9E2DC10', '0x7B69DD6D0', '0x7B6849EB0', '0x7B914B730', '0x7B914B8F0', '0x7B914BB90', '0x7B83FFF10', '0x7BCB13110', '0x7C52A6CB0', '0x7C52A6E70', '0x7C52A7030', '0x7C52A71F0', '0x7C52A73B0', '0x7C52A7B90', '0x7C52A7730', '0x7C520C2B0', '0x7C50F50B0', '0x7CB39A3F0', '0x7C2E9EBD0', '0x7C912A770']}, {'base_cpp_identifier': 'AnimBlueprintGeneratedMutableData', 'qualified_cpp_identifiers': ['AnimBlueprintGeneratedMutableData_Outer_ABP_PlotActor_Common_C_Path_35C3D0B265DE', 'AnimBlueprintGeneratedMutableData_Outer_ABP_PlotActor_Simple_C_Path_9D5942843401', 'AnimBlueprintGeneratedMutableData_Outer_ABP_PlotActorItem_Template_C_Path_DD17F3556C53', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_N_VelocityLocomotionBase_C_Path_1F0498766AD8', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_C_LocomotionBase_Hero_C_Path_42737B076286', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_SpecialMoveBase_C_Path_9CF50614719F', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_Sneak_Template_C_Path_301DAF387617', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_SkCtrl_Munin_C_Path_BF6446A76311', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_Drowsy_Template_C_Path_9E71AD293A8E', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_SkillProcess_Custom_C_Path_6E6C1AD1560E', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_FlashLight_LocomotionBase_C_Path_06F4A48963FF', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_Focus_LocomotionBase_C_Path_97F5CDB5464A', 'AnimBlueprintGeneratedMutableData_Outer_ABP_HandHold_Template_C_Path_134E0EF1C7B0', 'AnimBlueprintGeneratedMutableData_Outer_ABP_Horse_SkeletalConrtol_C_Path_389691C497EA', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_RolePresentation_Base_C_Path_B7C17CD905D4', 'AnimBlueprintGeneratedMutableData_Outer_ABP_HorseLocomotion_Template_C_Path_7330113BEB9C', 'AnimBlueprintGeneratedMutableData_Outer_SP_PABP_Pegasus01_C_Path_7791459AA77C', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_BeHitBase_C_Path_0044448D953D', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_Humanoid_SkCtrlBase_C_Path_751743A3DE8C', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_DebuffBase_C_Path_1A8F156B70D3', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_SkillProcessBase_C_Path_5CADF515A869', 'AnimBlueprintGeneratedMutableData_Outer_SP_PABP_Munin_C_Path_2CBFEE248272', 'AnimBlueprintGeneratedMutableData_Outer_ABP_CharacterBase_C_Path_D4D2CBEA3017', 'AnimBlueprintGeneratedMutableData_Outer_SP_PABP_Lorin_C_Path_28F7F08CFB9E'], 'type_addresses': ['0x7B0D49270', '0x7B641D6D0', '0x7B641E5B0', '0x7CD7C6150', '0x7CD7C7730', '0x7CD7C4A90', '0x7ADDFDA50', '0x7ADDFCE10', '0x7ADDFF1F0', '0x7ADDFD7B0', '0x7ADDFCC50', '0x7B4789EB0', '0x7B69DD7B0', '0x7B914B810', '0x7B914BC70', '0x7B6E1DB30', '0x7BCB13030', '0x7C52A6F50', '0x7C52A7110', '0x7C52A72D0', '0x7C52A7490', '0x7C52A7C70', '0x7C52A7650', '0x7CB39A230']}], 'unresolved_collision_groups': [{'base_cpp_identifier': 'UMG_Common_Toast_C', 'type_addresses': ['0x78DAE3610', '0x7C7BD6410'], 'statuses': ['COLLISION_UNRESOLVED_OWNER_PATH', 'COLLISION_UNRESOLVED_OWNER_PATH'], 'reasons': ['OWNER_PATH_VERIFICATION_FAILED:OUTER_NOT_IN_REFLECTION_CATALOG']}]}
DEPENDENCY_TYPES=795
UNRESOLVED_TYPE_DEPENDENCIES=0
RENDERED_FIELDS=6575
TYPE_FNAME_NUMBER_NONZERO=131
FIELD_FNAME_NUMBER_NONZERO=10945
ADDRESS_BOUND_TYPE_REFERENCES=54828
ADDRESS_UNRESOLVED_TYPE_REFERENCES=545656
ADDRESS_BOUND_NESTED_POINTERS=6804
RENDERED_MEMBER_FUNCTIONS=2290
RENDERED_DETACHED_FUNCTIONS=0
FUNCTION_ALIAS_CANDIDATES=0
UFUNCTION_INVENTORY_SUMMARY={'reflected_ufunction_objects': 23141, 'canonical_callable_objects': 23088, 'lua_override_alias_candidates': 53, 'detached_canonical_callables': 677, 'canonical_outer_class_counts': {'AnimBlueprintGeneratedClass': 367, 'BlueprintGeneratedClass': 794, 'Class': 19792, 'LuaOverridesClass': 83, 'Package': 594, 'WidgetBlueprintGeneratedClass': 1458}, 'canonical_callable_group_counts': {'ANIM_BLUEPRINT': 367, 'BLUEPRINT': 2252, 'LUA_OVERRIDES': 83, 'NATIVE_UCLASS': 19792, 'PACKAGE_OUTER': 594}, 'render_scope_counts': {'TYPE_MEMBER_UCLASS_OR_USCRIPTSTRUCT': 22411, 'DETACHED_OUTER': 677}, 'alias_status': 'EXACT_NAME_AND_CHILDPROPERTIES_ADDRESS_SEQUENCE_ONLY', 'function_flags_status': 'NOT_CAPTURED_IN_U5_CATALOG', 'parameter_roles_status': 'NOT_DECODED_FROM_RAW_PROPERTY_FLAGS', 'function_abi_status': 'NOT_RECONSTRUCTED', 'd8_pointer_member_semantics': 'NOT_CAPTURED_IN_U5_CATALOG'}
UFUNCTION_PARAMETER_ROLES=NOT_DECODED_FROM_RAW_PROPERTY_FLAGS
UFUNCTION_ABI=NOT_RECONSTRUCTED
REQUIRED_ENUM_NAMES=322
RENDERED_ENUMS=322
UENUM_HEADER_DECLARATIONS=COMMENTED_CANDIDATES_ONLY_NOT_ACTIVE
MISSING_ENUM_NAMES=[]
AMBIGUOUS_ENUM_NAMES=[]
RETAINED_TYPE_RELATION_ROWS=390
RETAINED_FIELD_RELATION_ROWS=665
RETAINED_POINTER_CANDIDATE_ROWS=13331
SELECTED_SOURCE_FIELD_ADDRESSES=11412
TYPE_OWNER_PATH_QUALIFIED_IDENTIFIERS=58
TYPE_NAME_COLLISION_GROUPS_UNRESOLVED=1
CPP_TYPE_IDENTIFIER_COLLISIONS=0
CPP_FIELD_IDENTIFIER_COLLISIONS=0
CPP_FUNCTION_IDENTIFIER_COLLISIONS=0
CPP_ENUM_IDENTIFIER_COLLISIONS=0
CPP_IDENTIFIER_AUDIT_STATUS=NO_COLLISIONS_IN_EXPORTED_SCOPE

OUTPUT READBACK
HEADER_PATH=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.31_20261230_171412_397923.hpp
HEADER_BYTES=4813022
HEADER_SHA256=c3b6768af667ebf966ec4568b919a7ca0e9a694580a14d8fe7ed1ee3aea6be5d
HEADER_READBACK=PASS
JSON_PATH=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.31_20261230_171412_397923.json
JSON_BYTES=109833232
JSON_SHA256=50954fb2a36c24f86a4c4b9cf58e6dbbd0aea824149d0dfb79ecf0e39ef10b85
JSON_READBACK={'types': 815, 'fields': 6575, 'unique_field_addresses': 6575, 'shared_field_membership_occurrences': 0, 'nested_field_memberships': 517, 'function_parameter_memberships': 4172, 'enums': 322, 'raw_enum_objects': 3243, 'raw_enum_entries': 20434, 'raw_enum_unique_names_casefold': 3243, 'raw_enum_duplicate_name_rows': 0, 'functions': 2290, 'aliases': 0, 'unresolved_dependencies': 0, 'type_relationships': 390, 'field_relationships': 665, 'pointer_candidates': 13331, 'cpp_identifier_collisions': {'type_identifier_collision_groups': [], 'field_identifier_collision_groups': [], 'function_identifier_collision_groups': [], 'enum_identifier_collision_groups': [], 'type_identifier_collision_count': 0, 'field_identifier_collision_count': 0, 'function_identifier_collision_count': 0, 'enum_identifier_collision_count': 0, 'status': 'NO_COLLISIONS_IN_EXPORTED_SCOPE'}}
JSON_SCHEMA_AND_POPULATION_READBACK=PASS

CONFIDENCE / LIMITATIONS
BOOL_PROPERTY_DESCRIPTOR=RAW_CANDIDATES_ONLY_NOT_REDECODED_BY_U6
PROPERTIES_SIZE_0x58=CANDIDATE_NOT_PROMOTED
OFFSET_INTERNAL_0x44=CANDIDATE_NOT_PROMOTED
ARRAY_DIM_0x2C=NOT_EXPORTED_BY_U5_CATALOG
ENUM_UNDERLYING_TYPE=UNKNOWN
ENUM_NUMERIC_VALUES=RAW_SIGNED_INT64_OBSERVATIONS_ONLY
UFUNCTION_PLUS_0xD8_MEMBER_SEMANTICS=NOT_CAPTURED_IN_U5_CATALOG
PARAMETER_RETURN_OUT_CONST_ROLES=NOT_DECODED
FUNCTION_ABI=NOT_RECONSTRUCTED
GENERATED_HEADER_COMPILER_VALIDATION=NOT_RUN
STAGE5_SDK_EXPORT_AUTHORIZED=NO

U6_RUN_STATUS=PASS
U6_DUAL_BUILD_ACCEPTANCE=PENDING_OTHER_BUILD_AND_ARCHIVE_READBACK
STAGE5_SDK_EXPORT_AUTHORIZED=NO
ELAPSED_SECONDS=30.717
REPORT_PATH=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.31_20261230_171412_397923.txt
HEADER_PATH=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.31_20261230_171412_397923.hpp
JSON_PATH=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.31_20261230_171412_397923.json
REPORT_PATH=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.31_20261230_171412_397923.txt

=== U6_PREVIEW_1.0.0.41 (exit 0) ===
SILVER PALACE UNIVERSAL SDK EXPORTER — U6
========================================
RUN_LOCAL_TIME=2026-12-30T17:14:57+01:00
TARGET_BUILD=1.0.0.41
PROFILE_ID=silverpalace-content-1.0.0.41
EXPORT_MODE=PREVIEW
SDK_OUTPUT_KIND=U6_RECONSTRUCTION_TEST_NOT_FINAL_STAGE5_SDK
INPUTS_OPENED_READ_ONLY=YES
SQLITE_OPENED=NO
CP37_REQUIRED=NO
CP38_REQUIRED=NO
CP80_REQUIRED=NO

INPUT IDENTITY
U5_CATALOG_PATH=/Users/denisrazuvaev/neznay/archive/data/SilverPalace_Reflection_Catalog_U5_1.0.0.41_20261224_191115_107510.jsonl.gz
U5_CATALOG_BYTES=36352898
U5_CATALOG_SHA256=5300368debbe137164f9fda3c3eec4f8c7fc737407f147e8d6a4c1fc7df43399
U5_CATALOG_FIXTURE_VALIDATION=CANONICAL_GOLDEN_BYTE_MATCH
U5_CATALOG_SCHEMA=silverpalace_reflection_catalog/v1
UENUM_INVENTORY_PATH=/Users/denisrazuvaev/neznay/archive/data/SilverPalace_UEnum_Inventory_U6_1.0.0.41_20261224_203349.jsonl.gz
UENUM_INVENTORY_BYTES=1993433
UENUM_INVENTORY_SHA256=0dd61d4bb7ca5058367ae8be42d8027d557862bc0ddfe18f24680236aa8fb2df
UENUM_INVENTORY_SCHEMA=silverpalace_uenum_inventory/v1
REGISTRY_SHA256=95418040d2582bf6aeed4e301f30648a2c7741d8e1e27c4de71168ebf4ad8872
CORE_PATH=/Users/denisrazuvaev/sp.multikey_1.0.0.41_full.core
CORE_BYTES=11599642624
CORE_MTIME_NS=1798125447057859436
UENUM_CORE_PATH=/Users/denisrazuvaev/sp.multikey_1.0.0.41_full.core
UENUM_CORE_MTIME_NS=1798125447057859436
EXECUTABLE_UUID=149022eb5fdb350f8818f8ab7ae9daa0
RUNTIME_SLIDE=0x75C000

REFLECTION CATALOG
CATALOG_TYPE_COUNTS={'UCLASS': 8475, 'USCRIPTSTRUCT': 8972, 'UFUNCTION': 22951}
CATALOG_RECORD_COUNTS={'reflected_type': 40398, 'reflected_field': 142869, 'reflected_type_relation': 12456, 'reflected_field_relation': 10746, 'reflected_pointer_candidate': 225031}
CHILD_FIELD_REFERENCES=132262
UNIQUE_CHILD_FIELD_REFERENCES=132123
CATALOG_PARTIAL_ROWS=0
NESTED_NAME_RULE_ANOMALIES=1690
PROPERTY_LINK_CANDIDATE_ROWS=165233
REGISTRY_POINTER_CANDIDATE_ROWS=59798

UENUM INVENTORY
UENUM_OBJECTS=3243
UENUM_UNIQUE_NAMES=3243
UENUM_DUPLICATE_NAME_ROWS=0
UENUM_PAIR_ENTRIES=20434
UENUM_PAIR_ARRAY_INVALID_ROWS=0
UENUM_CPP_TYPE_STATUS_COUNTS={'DECODED_UTF16': 3231, 'NULL_DATA_POINTER': 12}
UENUM_PAIR_ARRAY_STATUS_COUNTS={'ALL_PAIR_NAMES_VALID': 3241, 'EMPTY_ARRAY': 2}

SDK OUTPUT
SELECTED_CLASS_ROOTS=5
SELECTED_STRUCT_ROOTS=5
SELECTED_TYPES=816
TYPE_CPP_NAME_RESOLUTION={'policy': 'VERIFIED_OUTER_OBJECT_PATH_OWNER_QUALIFICATION', 'path_hash': 'SHA256_FIRST_12_HEX_OF_IMMEDIATE_OUTER_OBJECT_PATH', 'declaration_type_population': 17447, 'base_identifier_collision_group_count': 4, 'owner_path_qualified_group_count': 2, 'owner_path_qualified_type_count': 73, 'unresolved_collision_group_count': 2, 'resolved_collision_groups': [{'base_cpp_identifier': 'AnimBlueprintGeneratedConstantData', 'qualified_cpp_identifiers': ['AnimBlueprintGeneratedConstantData_Outer_ABP_PlotActor_Common_C_Path_35C3D0B265DE', 'AnimBlueprintGeneratedConstantData_Outer_ABP_PlotActor_Simple_C_Path_9D5942843401', 'AnimBlueprintGeneratedConstantData_Outer_ABP_PlotActorItem_Template_C_Path_DD17F3556C53', 'AnimBlueprintGeneratedConstantData_Outer_ABP_HandHold_Template_C_Path_134E0EF1C7B0', 'AnimBlueprintGeneratedConstantData_Outer_ABP_BusDoor_C_Path_54BF7A0D21DC', 'AnimBlueprintGeneratedConstantData_Outer_ABP_HorseLocomotion_Template_C_Path_7330113BEB9C', 'AnimBlueprintGeneratedConstantData_Outer_ABP_Horse_SkeletalConrtol_C_Path_389691C497EA', 'AnimBlueprintGeneratedConstantData_Outer_SP_PABP_Pegasus01_C_Path_7791459AA77C', 'AnimBlueprintGeneratedConstantData_Outer_ABP_Horse_C_Path_B10C60BB6FB9', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_RolePresentation_Base_C_Path_B7C17CD905D4', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_N_StrafePatrol_C_Path_A48FD066C3C9', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_NPCPostProcess_C_Path_9D2E654C1CB9', 'AnimBlueprintGeneratedConstantData_Outer_ABP_PatrolBase_C_Path_000DEF6E056E', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_N_CynthiaCatLocomotion_C_Path_05BDAD433AF2', 'AnimBlueprintGeneratedConstantData_Outer_ABP_CynthiaCat_C_Path_8AC2D95D8E7E', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_Focus_LocomotionBase_C_Path_97F5CDB5464A', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_FlashLight_LocomotionBase_C_Path_06F4A48963FF', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_SkeletonBlendBase_C_Path_10486E4F9268', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_BeHitBase_C_Path_0044448D953D', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_Humanoid_SkCtrlBase_C_Path_751743A3DE8C', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_DebuffBase_C_Path_1A8F156B70D3', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_SkillProcessBase_C_Path_5CADF515A869', 'AnimBlueprintGeneratedConstantData_Outer_ABP_CharacterBase_C_Path_D4D2CBEA3017', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_SpecialMoveBase_C_Path_9CF50614719F', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_C_LocomotionBase_Hero_C_Path_42737B076286', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_LocomoIdle_C_Path_6EABFE781F87', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_N_VelocityLocomotionBase_C_Path_1F0498766AD8', 'AnimBlueprintGeneratedConstantData_Outer_SP_PABP_Bentham_C_Path_8E225B5E949C', 'AnimBlueprintGeneratedConstantData_Outer_ABP_Weapon_Common_C_Path_03FD7B14CE99', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_ScenarioBinding_C_Path_4317FE094851', 'AnimBlueprintGeneratedConstantData_Outer_PABP_Gratia_C_Path_5B6A0EABB3AA', 'AnimBlueprintGeneratedConstantData_Outer_ABP_Cynthia_Moon_Base_C_Path_59494229B3BC', 'AnimBlueprintGeneratedConstantData_Outer_PABP_Firtho_C_C_Path_9F09539C7D0F', 'AnimBlueprintGeneratedConstantData_Outer_SP_PABP_Cynthia_C_Path_7492F94032C4', 'AnimBlueprintGeneratedConstantData_Outer_SP_PABP_Firtho_C_Path_09F23E46B9B9', 'AnimBlueprintGeneratedConstantData_Outer_SP_PABP_Munin_C_Path_2CBFEE248272', 'AnimBlueprintGeneratedConstantData_Outer_SP_PABP_Gratia_C_Path_924DD38D70B2', 'AnimBlueprintGeneratedConstantData_Outer_ABP_Cynthia_Baguette_Base_C_Path_6DFC9095600E', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_C_StrafeIntergratedBase_Humob_C_Path_6F76682AD57F', 'AnimBlueprintGeneratedConstantData_Outer_ABP_MonsterBase_C_Path_1B7D156BAA8F', 'AnimBlueprintGeneratedConstantData_Outer_ABP_ALI_C_CynthiaCatLocomotion_C_Path_6CBE4CA30C51', 'AnimBlueprintGeneratedConstantData_Outer_ABP_JellyFish_C_Path_CE978981EB6B', 'AnimBlueprintGeneratedConstantData_Outer_SK_Bellboy_01_Skeleton_AnimBlueprint_C_Path_DEF6302BA13C'], 'type_addresses': ['0x9A5CC9DD0', '0x9A5CCA4D0', '0x9A5CCA770', '0x9A5DF23F0', '0x9A25532D0', '0x9A16C3730', '0x9A16C3AB0', '0x9A16C3D50', '0x9A16C0710', '0x9A16C2E70', '0x99E3FA070', '0x99E3FA310', '0x99E3FA5B0', '0x99D7C2E70', '0x99D7C3110', '0x99D7C3650', '0x99D7C39D0', '0x99D7C3D50', '0x99C5D8010', '0x99C5D82B0', '0x99C5D8550', '0x99C5D87F0', '0x99C5D8A90', '0x99C347490', '0x99C344470', '0x99C346E70', '0x99C347030', '0x99BF1F490', '0x99B38E310', '0x99B38E850', '0x99B38FAB0', '0x99B3A9270', '0x99AF97E30', '0x99AF955F0', '0x99A6C8470', '0x999C95DD0', '0x999C96D90', '0x998BD0C50', '0x99829ABD0', '0x99827F650', '0x995B98390', '0x99739C9B0', '0x994BB1890']}, {'base_cpp_identifier': 'AnimBlueprintGeneratedMutableData', 'qualified_cpp_identifiers': ['AnimBlueprintGeneratedMutableData_Outer_ABP_PlotActor_Common_C_Path_35C3D0B265DE', 'AnimBlueprintGeneratedMutableData_Outer_ABP_PlotActor_Simple_C_Path_9D5942843401', 'AnimBlueprintGeneratedMutableData_Outer_ABP_PlotActorItem_Template_C_Path_DD17F3556C53', 'AnimBlueprintGeneratedMutableData_Outer_ABP_HandHold_Template_C_Path_134E0EF1C7B0', 'AnimBlueprintGeneratedMutableData_Outer_ABP_HorseLocomotion_Template_C_Path_7330113BEB9C', 'AnimBlueprintGeneratedMutableData_Outer_ABP_Horse_SkeletalConrtol_C_Path_389691C497EA', 'AnimBlueprintGeneratedMutableData_Outer_SP_PABP_Pegasus01_C_Path_7791459AA77C', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_RolePresentation_Base_C_Path_B7C17CD905D4', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_N_StrafePatrol_C_Path_A48FD066C3C9', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_NPCPostProcess_C_Path_9D2E654C1CB9', 'AnimBlueprintGeneratedMutableData_Outer_ABP_PatrolBase_C_Path_000DEF6E056E', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_N_CynthiaCatLocomotion_C_Path_05BDAD433AF2', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_Focus_LocomotionBase_C_Path_97F5CDB5464A', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_FlashLight_LocomotionBase_C_Path_06F4A48963FF', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_BeHitBase_C_Path_0044448D953D', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_Humanoid_SkCtrlBase_C_Path_751743A3DE8C', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_DebuffBase_C_Path_1A8F156B70D3', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_SkillProcessBase_C_Path_5CADF515A869', 'AnimBlueprintGeneratedMutableData_Outer_ABP_CharacterBase_C_Path_D4D2CBEA3017', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_SpecialMoveBase_C_Path_9CF50614719F', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_C_LocomotionBase_Hero_C_Path_42737B076286', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_N_VelocityLocomotionBase_C_Path_1F0498766AD8', 'AnimBlueprintGeneratedMutableData_Outer_SP_PABP_Bentham_C_Path_8E225B5E949C', 'AnimBlueprintGeneratedMutableData_Outer_SP_PABP_Cynthia_C_Path_7492F94032C4', 'AnimBlueprintGeneratedMutableData_Outer_SP_PABP_Firtho_C_Path_09F23E46B9B9', 'AnimBlueprintGeneratedMutableData_Outer_SP_PABP_Munin_C_Path_2CBFEE248272', 'AnimBlueprintGeneratedMutableData_Outer_SP_PABP_Gratia_C_Path_924DD38D70B2', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_C_StrafeIntergratedBase_Humob_C_Path_6F76682AD57F', 'AnimBlueprintGeneratedMutableData_Outer_ABP_MonsterBase_C_Path_1B7D156BAA8F', 'AnimBlueprintGeneratedMutableData_Outer_ABP_ALI_C_CynthiaCatLocomotion_C_Path_6CBE4CA30C51'], 'type_addresses': ['0x9A5CC9EB0', '0x9A5CCA5B0', '0x9A5CCA850', '0x9A5DF24D0', '0x9A16C3810', '0x9A16C3B90', '0x9A16C3E30', '0x9A16C2A10', '0x99E3FA150', '0x99E3FA3F0', '0x99E3FA690', '0x99D7C2F50', '0x99D7C3730', '0x99D7C3AB0', '0x99C5D80F0', '0x99C5D8390', '0x99C5D8630', '0x99C5D88D0', '0x99C5D8B70', '0x99C346CB0', '0x99C344390', '0x99C3471F0', '0x99BF1F3B0', '0x99AF95510', '0x99A6C8550', '0x999C95EB0', '0x999C96E70', '0x99829BE30', '0x99827F1F0', '0x995B9BAB0']}], 'unresolved_collision_groups': [{'base_cpp_identifier': 'BP_InteractableActorCollectableNormal_flower_C', 'type_addresses': ['0xA1DBBD810', '0xA1DBBF610'], 'statuses': ['COLLISION_UNRESOLVED_OWNER_PATH', 'COLLISION_UNRESOLVED_OWNER_PATH'], 'reasons': ['OWNER_PATH_VERIFICATION_FAILED:OUTER_NOT_IN_REFLECTION_CATALOG']}, {'base_cpp_identifier': 'UMG_Common_Toast_C', 'type_addresses': ['0x9C0808610', '0x9DA4F6A10'], 'statuses': ['COLLISION_UNRESOLVED_OWNER_PATH', 'COLLISION_UNRESOLVED_OWNER_PATH'], 'reasons': ['OWNER_PATH_VERIFICATION_FAILED:OUTER_NOT_IN_REFLECTION_CATALOG']}]}
DEPENDENCY_TYPES=796
UNRESOLVED_TYPE_DEPENDENCIES=0
RENDERED_FIELDS=6583
TYPE_FNAME_NUMBER_NONZERO=97
FIELD_FNAME_NUMBER_NONZERO=11875
ADDRESS_BOUND_TYPE_REFERENCES=55091
ADDRESS_UNRESOLVED_TYPE_REFERENCES=545034
ADDRESS_BOUND_NESTED_POINTERS=6788
RENDERED_MEMBER_FUNCTIONS=2290
RENDERED_DETACHED_FUNCTIONS=0
FUNCTION_ALIAS_CANDIDATES=0
UFUNCTION_INVENTORY_SUMMARY={'reflected_ufunction_objects': 22951, 'canonical_callable_objects': 22898, 'lua_override_alias_candidates': 53, 'detached_canonical_callables': 677, 'canonical_outer_class_counts': {'AnimBlueprintGeneratedClass': 463, 'BlueprintGeneratedClass': 766, 'Class': 19792, 'LuaOverridesClass': 83, 'Package': 594, 'WidgetBlueprintGeneratedClass': 1200}, 'canonical_callable_group_counts': {'ANIM_BLUEPRINT': 463, 'BLUEPRINT': 1966, 'LUA_OVERRIDES': 83, 'NATIVE_UCLASS': 19792, 'PACKAGE_OUTER': 594}, 'render_scope_counts': {'TYPE_MEMBER_UCLASS_OR_USCRIPTSTRUCT': 22221, 'DETACHED_OUTER': 677}, 'alias_status': 'EXACT_NAME_AND_CHILDPROPERTIES_ADDRESS_SEQUENCE_ONLY', 'function_flags_status': 'NOT_CAPTURED_IN_U5_CATALOG', 'parameter_roles_status': 'NOT_DECODED_FROM_RAW_PROPERTY_FLAGS', 'function_abi_status': 'NOT_RECONSTRUCTED', 'd8_pointer_member_semantics': 'NOT_CAPTURED_IN_U5_CATALOG'}
UFUNCTION_PARAMETER_ROLES=NOT_DECODED_FROM_RAW_PROPERTY_FLAGS
UFUNCTION_ABI=NOT_RECONSTRUCTED
REQUIRED_ENUM_NAMES=321
RENDERED_ENUMS=321
UENUM_HEADER_DECLARATIONS=COMMENTED_CANDIDATES_ONLY_NOT_ACTIVE
MISSING_ENUM_NAMES=[]
AMBIGUOUS_ENUM_NAMES=[]
RETAINED_TYPE_RELATION_ROWS=391
RETAINED_FIELD_RELATION_ROWS=662
RETAINED_POINTER_CANDIDATE_ROWS=13515
SELECTED_SOURCE_FIELD_ADDRESSES=11417
TYPE_OWNER_PATH_QUALIFIED_IDENTIFIERS=73
TYPE_NAME_COLLISION_GROUPS_UNRESOLVED=2
CPP_TYPE_IDENTIFIER_COLLISIONS=0
CPP_FIELD_IDENTIFIER_COLLISIONS=0
CPP_FUNCTION_IDENTIFIER_COLLISIONS=0
CPP_ENUM_IDENTIFIER_COLLISIONS=0
CPP_IDENTIFIER_AUDIT_STATUS=NO_COLLISIONS_IN_EXPORTED_SCOPE

OUTPUT READBACK
HEADER_PATH=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_171442_836819.hpp
HEADER_BYTES=4819653
HEADER_SHA256=bfd9234e74c74f998600c1eea7dcb384cd17fd889a8508e5616ff2d8493e04d4
HEADER_READBACK=PASS
JSON_PATH=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_171442_836819.json
JSON_BYTES=110110766
JSON_SHA256=04312e7cf714812ea324df9c3cbae0f51d4b9f56c1760159248108c1e530e327
JSON_READBACK={'types': 816, 'fields': 6583, 'unique_field_addresses': 6583, 'shared_field_membership_occurrences': 0, 'nested_field_memberships': 514, 'function_parameter_memberships': 4172, 'enums': 321, 'raw_enum_objects': 3243, 'raw_enum_entries': 20434, 'raw_enum_unique_names_casefold': 3243, 'raw_enum_duplicate_name_rows': 0, 'functions': 2290, 'aliases': 0, 'unresolved_dependencies': 0, 'type_relationships': 391, 'field_relationships': 662, 'pointer_candidates': 13515, 'cpp_identifier_collisions': {'type_identifier_collision_groups': [], 'field_identifier_collision_groups': [], 'function_identifier_collision_groups': [], 'enum_identifier_collision_groups': [], 'type_identifier_collision_count': 0, 'field_identifier_collision_count': 0, 'function_identifier_collision_count': 0, 'enum_identifier_collision_count': 0, 'status': 'NO_COLLISIONS_IN_EXPORTED_SCOPE'}}
JSON_SCHEMA_AND_POPULATION_READBACK=PASS

CONFIDENCE / LIMITATIONS
BOOL_PROPERTY_DESCRIPTOR=RAW_CANDIDATES_ONLY_NOT_REDECODED_BY_U6
PROPERTIES_SIZE_0x58=CANDIDATE_NOT_PROMOTED
OFFSET_INTERNAL_0x44=CANDIDATE_NOT_PROMOTED
ARRAY_DIM_0x2C=NOT_EXPORTED_BY_U5_CATALOG
ENUM_UNDERLYING_TYPE=UNKNOWN
ENUM_NUMERIC_VALUES=RAW_SIGNED_INT64_OBSERVATIONS_ONLY
UFUNCTION_PLUS_0xD8_MEMBER_SEMANTICS=NOT_CAPTURED_IN_U5_CATALOG
PARAMETER_RETURN_OUT_CONST_ROLES=NOT_DECODED
FUNCTION_ABI=NOT_RECONSTRUCTED
GENERATED_HEADER_COMPILER_VALIDATION=NOT_RUN
STAGE5_SDK_EXPORT_AUTHORIZED=NO

U6_RUN_STATUS=PASS
U6_DUAL_BUILD_ACCEPTANCE=PENDING_OTHER_BUILD_AND_ARCHIVE_READBACK
STAGE5_SDK_EXPORT_AUTHORIZED=NO
ELAPSED_SECONDS=21.019
REPORT_PATH=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_171442_836819.txt
HEADER_PATH=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_171442_836819.hpp
JSON_PATH=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_171442_836819.json
REPORT_PATH=/Users/denisrazuvaev/SpTry2/reports/sdk/SilverPalace_SDK_U6_Preview_1.0.0.41_20261230_171442_836819.txt

=== OWNER_PATH_JSON_ASSERTIONS (exit 0) ===
BUILD_1.0.0.31_COLLISIONS=0
BUILD_1.0.0.31_OWNER_PATH=PASS
BUILD_1.0.0.41_TARGET_OBJECTS=2/2
BUILD_1.0.0.41_OWNER_PATH=PASS
BUILD_1.0.0.41_DISTINCT_CPP_IDENTIFIERS=PASS
BUILD_1.0.0.41_COLLISIONS=0
```

Selected-preview owner-path assertions passed for both builds. Compiler validation remains NOT_RUN; Stage 5 authorization remains NO.
