using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text;
using CUE4Parse.Encryption.Aes;
using CUE4Parse.FileProvider;
using CUE4Parse.FileProvider.Objects;
using CUE4Parse.UE4.IO;
using CUE4Parse.UE4.Objects.Core.Misc;
using CUE4Parse.UE4.Versions;
using CUE4Parse.UE4.VirtualFileSystem;

var home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
var app = Path.Combine(home, "Library/Containers/io.playcover.PlayCover/Applications/com.elementagames.silverpalace.apple.app");
var binary = Path.Combine(app, "SilverPalaceClient");
var documents = Path.Combine(home, "Library/Containers/com.elementagames.silverpalace.apple/Data/Documents/SilverPalace");
var pakRoot = Path.Combine(documents, "PersistentDownloadDir/Paks");
var playCoverPakRoot = Path.Combine(app, "cookeddata/silverpalace/content/paks");
var globalUtoc = Path.Combine(playCoverPakRoot, "global.utoc");
var externUtoc = Path.Combine(playCoverPakRoot, "pakchunk0-extern-iosclient.utoc");
var tablePak = Path.Combine(playCoverPakRoot, "pakchunk0-tabledata-iosclient.pak");
var outputRoot = Path.GetFullPath(args[0]);
const ulong defaultKeyAddress = 0x10A8249F8;
var zeroGuid = new FGuid(0);

var requiredNames = new[]
{
    "c_collectionobjecticoninfo.data",
    "c_mapicontable.data",
    "c_maptagtable.data",
    "p_collectiontable.data",
    "p_worldcollectobjtable.data",
    "c_worldcollectclientdata.data",
    "c_interactingobjectentrytable.data",
    "c_interactingobjectentrytableqd.data",
    "c_interactingobjecttypetable.data",
    "c_interactingobjecttypetableqd.data",
    "c_collectsystemconst.data"
};

RequireFile(binary);
RequireFile(globalUtoc);
RequireFile(Path.ChangeExtension(globalUtoc, ".ucas"));
RequireFile(externUtoc);
RequireFile(Path.ChangeExtension(externUtoc, ".ucas"));
RequireFile(tablePak);

var provider = new DefaultFileProvider(
    pakRoot,
    SearchOption.TopDirectoryOnly,
    new VersionContainer(EGame.GAME_SilverPalace),
    StringComparer.OrdinalIgnoreCase);

provider.Initialize();
provider.ReadScriptData = true;
provider.RegisterVfs(globalUtoc);
provider.RegisterVfs(externUtoc);
provider.RegisterVfs(tablePak);
var initialMounts = provider.Mount();

var allReaders = provider.MountedVfs
    .Concat(provider.UnloadedVfs)
    .OfType<IAesVfsReader>()
    .ToArray();

IAesVfsReader FindReader(string path)
{
    var fullPath = Path.GetFullPath(path);
    var matches = allReaders
        .Where(reader => Path.GetFullPath(reader.Path).Equals(fullPath, StringComparison.OrdinalIgnoreCase))
        .ToArray();

    if (matches.Length != 1)
        throw new InvalidOperationException("Expected one reader for " + path + ", found " + matches.Length);

    return matches[0];
}

var externReader = FindReader(externUtoc);
var tableReader = FindReader(tablePak);

foreach (var entry in new[] { ("Extern", externReader), ("TableData", tableReader) })
{
    if (!entry.Item2.IsEncrypted || entry.Item2.EncryptionKeyGuid != zeroGuid || !entry.Item2.HasDirectoryIndex)
        throw new InvalidOperationException(entry.Item1 + " container does not match expected zero-GUID encryption.");
}

var keyBytes = ReadStaticKey(binary, defaultKeyAddress, 32);

if (keyBytes.Length != 32 || keyBytes.All(value => value == 0))
    throw new InvalidDataException("Embedded Default Key is empty.");

var keyHex = Convert.ToHexString(keyBytes);
var keyFingerprint = Convert.ToHexString(SHA256.HashData(keyBytes));
CryptographicOperations.ZeroMemory(keyBytes);

var aesKey = new FAesKey(keyHex);

if (!externReader.TestAesKey(aesKey) || !tableReader.TestAesKey(aesKey))
    throw new InvalidOperationException("Default Key validation failed.");

var keyMounts = provider.SubmitKey(zeroGuid, aesKey);
provider.Mount();

var mountedTable = provider.MountedVfs
    .Where(reader => Path.GetFullPath(reader.Path).Equals(Path.GetFullPath(tablePak), StringComparison.OrdinalIgnoreCase))
    .ToArray();

if (mountedTable.Length != 1)
    throw new InvalidOperationException("TableData was not mounted exactly once.");

GameFile GetTableFile(string name)
{
    var matches = mountedTable[0].Files.Values
        .Where(file => file.Name.Equals(name, StringComparison.OrdinalIgnoreCase))
        .ToArray();

    if (matches.Length != 1)
        throw new InvalidOperationException("Expected one " + name + ", found " + matches.Length);

    return matches[0];
}

var schemas = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);

List<List<ProtoField>> LoadRows(string name)
{
    var outer = ParseFields(GetTableFile(name).Read());

    var schema = outer.FirstOrDefault(field => field.Number == 1 && field.Wire == 2)?.Bytes
        ?? throw new InvalidDataException(name + ": protobuf schema field missing");

    var arrayPayload = outer.FirstOrDefault(field => field.Number == 2 && field.Wire == 2)?.Bytes
        ?? throw new InvalidDataException(name + ": protobuf array field missing");

    schemas[name] = Encoding.UTF8.GetString(schema);

    return ParseFields(arrayPayload)
        .Where(field => field.Number == 1 && field.Wire == 2 && field.Bytes is not null)
        .Select(field => ParseFields(field.Bytes!))
        .ToList();
}

var loaded = requiredNames.ToDictionary(name => name, LoadRows, StringComparer.OrdinalIgnoreCase);

var mapIcons = loaded["c_mapicontable.data"]
    .Select(fields => new MapIconRow(
        GetVarint(fields, 1),
        GetString(fields, 2),
        GetString(fields, 3)))
    .ToList();

var regionalMapIcons = mapIcons
    .Where(row =>
        row.IconPath.Contains("T_Navigation_Regional_Box", StringComparison.OrdinalIgnoreCase) ||
        row.TopIconPath.Contains("T_Navigation_Hud_Regional_Box", StringComparison.OrdinalIgnoreCase))
    .ToList();

var regionalMapIconIds = regionalMapIcons
    .Where(row => row.Id.HasValue)
    .Select(row => row.Id!.Value)
    .ToHashSet();

var iconInfos = loaded["c_collectionobjecticoninfo.data"]
    .Select(fields => new IconInfoRow(
        GetVarint(fields, 1),
        GetVarint(fields, 2),
        GetVarint(fields, 3),
        GetString(fields, 5),
        GetSigned32(fields, 6),
        GetVarint(fields, 7)))
    .ToList();

var regionalIconInfos = iconInfos
    .Where(row => row.MapIconId.HasValue && regionalMapIconIds.Contains(row.MapIconId.Value))
    .ToList();

var regionalIconInfoIds = regionalIconInfos
    .Where(row => row.Id.HasValue)
    .Select(row => row.Id!.Value)
    .ToHashSet();

var mapTags = loaded["c_maptagtable.data"]
    .Select(fields => new MapTagRow(
        GetVarint(fields, 1),
        GetSigned32(fields, 2),
        GetSigned32(fields, 3),
        GetSigned32(fields, 4),
        GetSigned32(fields, 5),
        GetSigned32(fields, 6),
        GetBool(fields, 11),
        GetBool(fields, 12)))
    .ToList();

var collectionRows = loaded["p_collectiontable.data"]
    .Select(fields => new CollectionRow(
        GetVarint(fields, 1),
        GetVarint(fields, 2),
        GetVarint(fields, 3),
        GetRepeatedVarints(fields, 4),
        GetVarint(fields, 5),
        GetVarint(fields, 6),
        GetVarint(fields, 7),
        GetBool(fields, 8),
        GetVarint(fields, 9),
        GetVarint(fields, 12),
        GetVarint(fields, 19),
        GetSigned32(fields, 23)))
    .ToList();

var targetCollections = collectionRows
    .Where(row => row.IconId.HasValue && regionalIconInfoIds.Contains(row.IconId.Value))
    .ToList();

var targetCollectionIds = targetCollections
    .Where(row => row.Id.HasValue)
    .Select(row => row.Id!.Value)
    .ToHashSet();

var targetUuids = targetCollections
    .Where(row => row.Uuid.HasValue)
    .Select(row => row.Uuid!.Value)
    .ToHashSet();

var worldRows = loaded["p_worldcollectobjtable.data"]
    .Select(fields => new WorldRow(
        GetVarint(fields, 1),
        GetVarint(fields, 2),
        GetVarint(fields, 3),
        GetVarint(fields, 4),
        GetDouble(fields, 5),
        GetDouble(fields, 6),
        GetDouble(fields, 7),
        GetDouble(fields, 8),
        GetSigned32(fields, 11),
        GetVarint(fields, 13),
        GetVarint(fields, 14)))
    .ToList();

var clientRows = loaded["c_worldcollectclientdata.data"]
    .Select(fields => new ClientRow(
        GetVarint(fields, 1),
        GetVarint(fields, 2),
        GetBytes(fields, 3) ?? Array.Empty<byte>()))
    .ToList();

var clientById = clientRows
    .Where(row => row.Id.HasValue)
    .GroupBy(row => row.Id!.Value)
    .ToDictionary(group => group.Key, group => group.First());

var targetWorldRows = worldRows
    .Where(row => row.TemplateId.HasValue && targetCollectionIds.Contains(row.TemplateId.Value))
    .OrderBy(row => row.Id)
    .ToList();

var worldByTemplate = targetWorldRows
    .GroupBy(row => row.TemplateId!.Value)
    .OrderBy(group => group.Key)
    .ToList();

var mainEntries = loaded["c_interactingobjectentrytable.data"]
    .Select(fields => new EntryRow(
        GetVarint(fields, 1),
        GetVarint(fields, 2),
        GetVarint(fields, 3),
        GetSigned32(fields, 4)))
    .ToList();

var qdEntries = loaded["c_interactingobjectentrytableqd.data"]
    .Select(fields => new EntryRow(
        GetVarint(fields, 1),
        GetVarint(fields, 2),
        GetVarint(fields, 3),
        GetSigned32(fields, 4)))
    .ToList();

var mainTypes = loaded["c_interactingobjecttypetable.data"]
    .Select(fields => new TypeRow(GetVarint(fields, 1), GetString(fields, 2)))
    .ToList();

var qdTypes = loaded["c_interactingobjecttypetableqd.data"]
    .Select(fields => new TypeRow(GetVarint(fields, 1), GetString(fields, 2)))
    .ToList();

var mainTypeById = mainTypes
    .Where(row => row.Id.HasValue)
    .GroupBy(row => row.Id!.Value)
    .ToDictionary(group => group.Key, group => group.First());

var qdTypeById = qdTypes
    .Where(row => row.Id.HasValue)
    .GroupBy(row => row.Id!.Value)
    .ToDictionary(group => group.Key, group => group.First());

var matchingMainEntries = mainEntries
    .Where(row => row.Id.HasValue && targetUuids.Contains(row.Id.Value))
    .ToList();

var matchingQdEntries = qdEntries
    .Where(row => row.Id.HasValue && targetUuids.Contains(row.Id.Value))
    .ToList();

var collectSystemRows = loaded["c_collectsystemconst.data"];

var stateCounts = targetWorldRows
    .Select(world => world.Id.HasValue ? clientById.GetValueOrDefault(world.Id.Value) : null)
    .GroupBy(client => client?.InitialState?.ToString() ?? "(missing)")
    .OrderBy(group => group.Key)
    .ToList();

var report = new StringBuilder();
report.AppendLine("SILVER PALACE REGIONAL BOX WORLD DETAILS");
report.AppendLine("TARGET_MAP_ICON=T_Navigation_Regional_Box");
report.AppendLine("DEFAULT_KEY_VALIDATION=PASS");
report.AppendLine("DEFAULT_KEY_FINGERPRINT=" + keyFingerprint);
report.AppendLine("INITIAL_MOUNTS=" + initialMounts);
report.AppendLine("DEFAULT_KEY_MOUNTS=" + keyMounts);
report.AppendLine();

report.AppendLine("TABLE_ROW_COUNTS");
report.AppendLine("----------------");
foreach (var name in requiredNames)
    report.AppendLine("TABLE_ROWS: " + name + " | Count=" + loaded[name].Count);

report.AppendLine();
report.AppendLine("REGIONAL_MAP_ICON_ROWS_RESOLVED_BY_MAPICONID");
report.AppendLine("--------------------------------------------");
report.AppendLine("REGIONAL_MAP_ICON_IDS=" + string.Join(",", regionalMapIconIds.Order()));

foreach (var row in regionalMapIcons)
{
    report.AppendLine(
        "MAP_ICON: ID=" + row.Id +
        " | IconPath=" + row.IconPath +
        " | TopIconPath=" + row.TopIconPath);
}

report.AppendLine();
report.AppendLine("ICON_INFO_ROWS_RESOLVED_BY_MAPICONID");
report.AppendLine("------------------------------------");
report.AppendLine("REGIONAL_ICON_INFO_IDS=" + string.Join(",", regionalIconInfoIds.Order()));

foreach (var row in iconInfos)
{
    var resolved = row.MapIconId.HasValue
        ? mapIcons.FirstOrDefault(item => item.Id == row.MapIconId)
        : null;

    report.AppendLine(
        "ICON_INFO: ID=" + row.Id +
        " | TagType=" + row.TagType +
        " | MapIconID=" + row.MapIconId +
        " | DirectIconPath=" + row.IconPath +
        " | ResolvedMapIconPath=" + resolved?.IconPath +
        " | ResolvedTopIconPath=" + resolved?.TopIconPath);
}

report.AppendLine();
report.AppendLine("REGIONAL_TAG_CONFIGURATION");
report.AppendLine("---------------------------");

foreach (var info in regionalIconInfos)
{
    foreach (var tag in mapTags.Where(row => row.TagType == info.TagType))
    {
        report.AppendLine(
            "MAP_TAG: ID=" + tag.Id +
            " | TagType=" + tag.TagType +
            " | LayerType=" + tag.LayerType +
            " | ZoomType=" + tag.ZoomType +
            " | OrderType=" + tag.OrderType +
            " | TagIconType=" + tag.TagIconType +
            " | ShowInBigMap=" + tag.ShowInBigMap +
            " | ShowInMiniMap=" + tag.ShowInMiniMap);
    }
}

report.AppendLine();
report.AppendLine("COLLECTION_TYPES_USING_REGIONAL_MAP_ICON");
report.AppendLine("-----------------------------------------");
report.AppendLine("REGIONAL_COLLECTION_COUNT=" + targetCollections.Count);

foreach (var row in targetCollections.OrderBy(row => row.Id))
{
    report.AppendLine(
        "REGIONAL_COLLECTION: ID=" + row.Id +
        " | UUID=" + row.Uuid +
        " | CollectionType=" + row.CollectionType +
        " | IconInfoID=" + row.IconId +
        " | CollectionCategory=" + row.CollectionCategory +
        " | DropIDs=" + string.Join(",", row.DropIds) +
        " | RefreshConfigID=" + row.RefreshConfigId +
        " | RewardLimitID=" + row.RewardLimitId +
        " | CollectionDropID=" + row.CollectionDropId +
        " | AutoDestroy=" + row.AutoDestroy +
        " | AutoCollectTime=" + row.AutoCollectTime +
        " | RadarID=" + row.RadarId);
}

report.AppendLine();
report.AppendLine("INTERACTING_OBJECT_UUID_RESOLUTION");
report.AppendLine("----------------------------------");
report.AppendLine("TARGET_UUIDS=" + string.Join(",", targetUuids.Order()));
report.AppendLine("MAIN_ENTRY_MATCHES=" + matchingMainEntries.Count);
report.AppendLine("QD_ENTRY_MATCHES=" + matchingQdEntries.Count);

void AppendEntry(StringBuilder builder, string source, EntryRow row, Dictionary<ulong, TypeRow> typeMap)
{
    TypeRow? stateType = row.StateLoaderTypeId.HasValue
        ? typeMap.GetValueOrDefault(row.StateLoaderTypeId.Value)
        : null;

    TypeRow? actorType = row.InteractingActorTypeId.HasValue
        ? typeMap.GetValueOrDefault(row.InteractingActorTypeId.Value)
        : null;

    builder.AppendLine(
        source +
        ": UUID=" + row.Id +
        " | StateLoaderTypeID=" + row.StateLoaderTypeId +
        " | StateLoaderPath=" + stateType?.Path +
        " | InteractingActorTypeID=" + row.InteractingActorTypeId +
        " | ActorTypePath=" + actorType?.Path +
        " | HeavyType=" + row.HeavyType);
}

foreach (var row in matchingMainEntries.OrderBy(row => row.Id))
    AppendEntry(report, "MAIN_ENTRY", row, mainTypeById);

foreach (var row in matchingQdEntries.OrderBy(row => row.Id))
    AppendEntry(report, "QD_ENTRY", row, qdTypeById);

report.AppendLine();
report.AppendLine("REGIONAL_WORLD_PLACEMENT_COUNTS");
report.AppendLine("-------------------------------");
report.AppendLine("TOTAL_WORLD_ROWS=" + worldRows.Count);
report.AppendLine("REGIONAL_WORLD_ROWS=" + targetWorldRows.Count);
report.AppendLine("UNIQUE_REGIONAL_TEMPLATE_IDS=" + worldByTemplate.Count);

foreach (var group in worldByTemplate)
{
    var collection = targetCollections.First(row => row.Id == group.Key);
    report.AppendLine(
        "REGIONAL_TEMPLATE: TemplateID=" + group.Key +
        " | UUID=" + collection.Uuid +
        " | Count=" + group.Count() +
        " | IconInfoID=" + collection.IconId);
}

report.AppendLine();
report.AppendLine("REGIONAL_WORLD_PLACEMENTS");
report.AppendLine("-------------------------");

foreach (var world in targetWorldRows)
{
    var client = world.Id.HasValue ? clientById.GetValueOrDefault(world.Id.Value) : null;
    var collection = targetCollections.First(row => row.Id == world.TemplateId);

    report.AppendLine(
        "REGIONAL_WORLD: WORLD_ID=" + world.Id +
        " | TemplateID=" + world.TemplateId +
        " | UUID=" + collection.Uuid +
        " | CollectType=" + world.CollectType +
        " | X=" + world.X +
        " | Y=" + world.Y +
        " | Z=" + world.Z +
        " | Direction=" + world.Direction +
        " | InitialState=" + client?.InitialState +
        " | ObjectParamHex=" + (client is null ? "" : Convert.ToHexString(client.ObjectParam)) +
        " | BlockID=" + world.BlockId +
        " | ClientBlockID=" + world.ClientBlockId +
        " | EnrichmentAreaID=" + world.EnrichmentAreaId +
        " | UnlockType=" + world.UnlockType);
}

report.AppendLine();
report.AppendLine("REGIONAL_INITIAL_STATE_DISTRIBUTION");
report.AppendLine("-----------------------------------");
foreach (var group in stateCounts)
    report.AppendLine("INITIAL_STATE_FREQ: State=" + group.Key + " | Count=" + group.Count());

report.AppendLine();
report.AppendLine("COLLECT_SYSTEM_CONSTANTS");
report.AppendLine("------------------------");
report.AppendLine("ROWS=" + collectSystemRows.Count);

foreach (var row in collectSystemRows)
{
    foreach (var field in row.OrderBy(field => field.Number))
    {
        var value = field.Wire switch
        {
            0 => "VARINT:" + field.Varint,
            1 => "FIXED64:" + field.Fixed,
            2 => "BYTES_HEX:" + Convert.ToHexString(field.Bytes ?? Array.Empty<byte>()) +
                 " | TEXT:" + Encoding.UTF8.GetString(field.Bytes ?? Array.Empty<byte>()),
            5 => "FIXED32:" + field.Fixed,
            _ => "WIRE:" + field.Wire
        };

        report.AppendLine("COLLECT_SYSTEM_FIELD: Number=" + field.Number + " | " + value);
    }
}

report.AppendLine();
report.AppendLine("SUMMARY");
report.AppendLine("-------");
report.AppendLine("REGIONAL_MAP_ICON_IDS=" + string.Join(",", regionalMapIconIds.Order()));
report.AppendLine("REGIONAL_ICON_INFO_IDS=" + string.Join(",", regionalIconInfoIds.Order()));
report.AppendLine("REGIONAL_COLLECTION_IDS=" + string.Join(",", targetCollectionIds.Order()));
report.AppendLine("REGIONAL_WORLD_PLACEMENTS=" + targetWorldRows.Count);
report.AppendLine("MAIN_UUID_ENTRY_MATCHES=" + matchingMainEntries.Count);
report.AppendLine("QD_UUID_ENTRY_MATCHES=" + matchingQdEntries.Count);
report.AppendLine("RESULT=DETAILS_EXPORTED");

Directory.CreateDirectory(outputRoot);
var reportPath = Path.Combine(outputRoot, "RegionalBoxWorldDetails_Report.txt");
File.WriteAllText(reportPath, report.ToString(), new UTF8Encoding(false));

Console.WriteLine("REGIONAL_MAP_ICON_IDS=" + string.Join(",", regionalMapIconIds.Order()));
Console.WriteLine("REGIONAL_ICON_INFO_IDS=" + string.Join(",", regionalIconInfoIds.Order()));
Console.WriteLine("REGIONAL_COLLECTION_IDS=" + string.Join(",", targetCollectionIds.Order()));
Console.WriteLine("REGIONAL_WORLD_PLACEMENTS=" + targetWorldRows.Count);
Console.WriteLine("MAIN_UUID_ENTRY_MATCHES=" + matchingMainEntries.Count);
Console.WriteLine("QD_UUID_ENTRY_MATCHES=" + matchingQdEntries.Count);
Console.WriteLine("REPORT=" + reportPath);

static List<ProtoField> ParseFields(byte[] data)
{
    var result = new List<ProtoField>();
    var position = 0;

    while (position < data.Length)
    {
        var tag = ReadVarint(data, ref position);
        var number = (int)(tag >> 3);
        var wire = (int)(tag & 7);

        if (number <= 0)
            throw new InvalidDataException("Invalid protobuf field number.");

        switch (wire)
        {
            case 0:
                result.Add(new ProtoField(number, wire, ReadVarint(data, ref position), null, 0));
                break;
            case 1:
                if (position + 8 > data.Length) throw new InvalidDataException("Truncated fixed64.");
                var fixed64 = BinaryPrimitives.ReadUInt64LittleEndian(data.AsSpan(position, 8));
                position += 8;
                result.Add(new ProtoField(number, wire, 0, null, fixed64));
                break;
            case 2:
                var length = ReadVarint(data, ref position);
                if (length > int.MaxValue || position + (long)length > data.Length)
                    throw new InvalidDataException("Invalid protobuf byte length.");
                var bytes = data.AsSpan(position, (int)length).ToArray();
                position += (int)length;
                result.Add(new ProtoField(number, wire, 0, bytes, 0));
                break;
            case 5:
                if (position + 4 > data.Length) throw new InvalidDataException("Truncated fixed32.");
                var fixed32 = BinaryPrimitives.ReadUInt32LittleEndian(data.AsSpan(position, 4));
                position += 4;
                result.Add(new ProtoField(number, wire, 0, null, fixed32));
                break;
            default:
                throw new InvalidDataException("Unsupported protobuf wire type " + wire);
        }
    }

    return result;
}

static ulong ReadVarint(byte[] data, ref int position)
{
    ulong result = 0;
    var shift = 0;

    while (position < data.Length && shift < 70)
    {
        var value = data[position++];
        result |= (ulong)(value & 0x7F) << shift;

        if ((value & 0x80) == 0)
            return result;

        shift += 7;
    }

    throw new InvalidDataException("Invalid or truncated protobuf varint.");
}

static ulong? GetVarint(List<ProtoField> fields, int number) =>
    fields.FirstOrDefault(field => field.Number == number && field.Wire == 0)?.Varint;

static byte[]? GetBytes(List<ProtoField> fields, int number) =>
    fields.FirstOrDefault(field => field.Number == number && field.Wire == 2)?.Bytes;

static string GetString(List<ProtoField> fields, int number)
{
    var bytes = GetBytes(fields, number);
    return bytes is null ? "" : Encoding.UTF8.GetString(bytes).TrimEnd('\0');
}

static double? GetDouble(List<ProtoField> fields, int number)
{
    var field = fields.FirstOrDefault(item => item.Number == number && item.Wire == 1);
    return field is null ? null : BitConverter.Int64BitsToDouble(unchecked((long)field.Fixed));
}

static bool? GetBool(List<ProtoField> fields, int number)
{
    var value = GetVarint(fields, number);
    return value.HasValue ? value.Value != 0 : null;
}

static long? GetSigned32(List<ProtoField> fields, int number)
{
    var value = GetVarint(fields, number);
    return value.HasValue ? unchecked((int)value.Value) : null;
}

static List<ulong> GetRepeatedVarints(List<ProtoField> fields, int number) =>
    fields.Where(field => field.Number == number && field.Wire == 0)
        .Select(field => field.Varint).ToList();

static long ResolveMachOFileOffset(string path, ulong address, int length)
{
    using var stream = File.OpenRead(path);
    using var reader = new BinaryReader(stream);

    var header = reader.ReadBytes(32);

    if (header.Length != 32 || BinaryPrimitives.ReadUInt32LittleEndian(header.AsSpan(0, 4)) != 0xFEEDFACF)
        throw new InvalidDataException("Expected little-endian 64-bit Mach-O.");

    var commandCount = BinaryPrimitives.ReadUInt32LittleEndian(header.AsSpan(16, 4));
    var commandBytes = BinaryPrimitives.ReadUInt32LittleEndian(header.AsSpan(20, 4));
    var position = 32L;

    if (position + commandBytes > stream.Length)
        throw new InvalidDataException("Mach-O load commands exceed file size.");

    for (uint i = 0; i < commandCount; i++)
    {
        stream.Position = position;
        var prefix = reader.ReadBytes(8);

        if (prefix.Length != 8)
            throw new InvalidDataException("Truncated Mach-O command.");

        var command = BinaryPrimitives.ReadUInt32LittleEndian(prefix.AsSpan(0, 4));
        var size = BinaryPrimitives.ReadUInt32LittleEndian(prefix.AsSpan(4, 4));

        if (size < 8 || position + size > stream.Length)
            throw new InvalidDataException("Invalid Mach-O command size.");

        if (command == 0x19 && size >= 72)
        {
            stream.Position = position;
            var segment = reader.ReadBytes(72);
            var vmAddress = BinaryPrimitives.ReadUInt64LittleEndian(segment.AsSpan(24, 8));
            var vmSize = BinaryPrimitives.ReadUInt64LittleEndian(segment.AsSpan(32, 8));
            var fileOffset = BinaryPrimitives.ReadUInt64LittleEndian(segment.AsSpan(40, 8));
            var fileSize = BinaryPrimitives.ReadUInt64LittleEndian(segment.AsSpan(48, 8));
            var end = checked(address + (ulong)length);

            if (address >= vmAddress &&
                end <= checked(vmAddress + fileSize) &&
                end <= checked(vmAddress + vmSize) &&
                fileOffset + address - vmAddress + (ulong)length <= (ulong)stream.Length)
                return checked((long)(fileOffset + address - vmAddress));
        }

        position += size;
    }

    throw new InvalidDataException("Mach-O address not found: 0x" + address.ToString("X"));
}

static byte[] ReadStaticKey(string path, ulong address, int length)
{
    var offset = ResolveMachOFileOffset(path, address, length);
    using var stream = File.OpenRead(path);
    stream.Position = offset;
    var bytes = new byte[length];
    stream.ReadExactly(bytes);
    return bytes;
}

static void RequireFile(string path)
{
    if (!File.Exists(path))
        throw new FileNotFoundException("Required file not found", path);
}

sealed record ProtoField(int Number, int Wire, ulong Varint, byte[]? Bytes, ulong Fixed);
sealed record MapIconRow(ulong? Id, string IconPath, string TopIconPath);
sealed record IconInfoRow(ulong? Id, ulong? IconNameId, ulong? IconFuncNameId, string IconPath, long? TagType, ulong? MapIconId);
sealed record MapTagRow(ulong? Id, long? TagType, long? LayerType, long? ZoomType, long? OrderType, long? TagIconType, bool? ShowInBigMap, bool? ShowInMiniMap);
sealed record CollectionRow(ulong? Id, ulong? CollectionType, ulong? Uuid, List<ulong> DropIds, ulong? RefreshConfigId, ulong? RewardLimitId, ulong? CollectionDropId, bool? AutoDestroy, ulong? AutoCollectTime, ulong? RadarId, ulong? IconId, long? CollectionCategory);
sealed record WorldRow(ulong? Id, ulong? BlockId, ulong? TemplateId, ulong? CollectType, double? X, double? Y, double? Z, double? Direction, long? UnlockType, ulong? EnrichmentAreaId, ulong? ClientBlockId);
sealed record ClientRow(ulong? Id, ulong? InitialState, byte[] ObjectParam);
sealed record EntryRow(ulong? Id, ulong? StateLoaderTypeId, ulong? InteractingActorTypeId, long? HeavyType);
sealed record TypeRow(ulong? Id, string Path);
