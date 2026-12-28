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
var documents = Path.Combine(home, "Library/Containers/com.elementagames.silverpalace.apple", "Data/Documents/SilverPalace");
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
    "c_mapicon.data",
    "c_maptagtable.data",
    "p_collectiontable.data",
    "p_worldcollectobjtable.data",
    "c_worldcollectclientdata.data"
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

var allReaders = provider.MountedVfs.Concat(provider.UnloadedVfs).ToArray();
IAesVfsReader FindReader(string path)
{
    var fullPath = Path.GetFullPath(path);
    var matches = allReaders.Where(reader =>
        Path.GetFullPath(reader.Path).Equals(fullPath, StringComparison.OrdinalIgnoreCase)).ToArray();
    if (matches.Length != 1)
        throw new InvalidOperationException("Expected one reader for " + path + ", found " + matches.Length);
    return matches[0];
}

var externReader = FindReader(externUtoc);
var tableReader = FindReader(tablePak);

foreach (var entry in new[] { ("Extern", externReader), ("TableData", tableReader) })
{
    if (!entry.Item2.IsEncrypted || entry.Item2.EncryptionKeyGuid != zeroGuid || !entry.Item2.HasDirectoryIndex)
        throw new InvalidOperationException(entry.Item1 + " is not an encrypted zero-GUID container.");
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
        .Where(file => file.Name.Equals(name, StringComparison.OrdinalIgnoreCase)).ToArray();
    if (matches.Length != 1)
        throw new InvalidOperationException("Expected one " + name + ", found " + matches.Length);
    return matches[0];
}

var tableRows = new Dictionary<string, List<byte[]>>(StringComparer.OrdinalIgnoreCase);
var schemas = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);

foreach (var name in requiredNames)
{
    var data = GetTableFile(name).Read();
    var outer = ParseFields(data);
    var schema = outer.FirstOrDefault(field => field.Number == 1 && field.Wire == 2)?.Bytes
        ?? throw new InvalidDataException(name + ": protobuf schema field missing");
    var arrayPayload = outer.FirstOrDefault(field => field.Number == 2 && field.Wire == 2)?.Bytes
        ?? throw new InvalidDataException(name + ": protobuf array field missing");

    schemas[name] = Encoding.UTF8.GetString(schema);
    var arrayFields = ParseFields(arrayPayload);
    tableRows[name] = arrayFields
        .Where(field => field.Number == 1 && field.Wire == 2 && field.Bytes is not null)
        .Select(field => field.Bytes!)
        .ToList();
}

var iconInfoRows = tableRows["c_collectionobjecticoninfo.data"]
    .Select(bytes => new IconInfo(ParseFields(bytes)))
    .ToList();

var targetInfoRows = iconInfoRows
    .Where(row => row.IconPath.Contains("T_Navigation_Regional_Box", StringComparison.OrdinalIgnoreCase))
    .ToList();

var mapTableRows = tableRows["c_mapicontable.data"]
    .Select(bytes => new MapIconTableRow(ParseFields(bytes)))
    .ToList();

var targetMapRows = mapTableRows
    .Where(row =>
        row.IconPath.Contains("T_Navigation_Regional_Box", StringComparison.OrdinalIgnoreCase) ||
        row.TopIconPath.Contains("T_Navigation_Regional_Box", StringComparison.OrdinalIgnoreCase))
    .ToList();

var collectionRows = tableRows["p_collectiontable.data"]
    .Select(bytes => new CollectionRow(ParseFields(bytes)))
    .ToList();

var tagRows = tableRows["c_maptagtable.data"]
    .Select(bytes => new MapTagRow(ParseFields(bytes)))
    .ToList();

var mapIconRows = tableRows["c_mapicon.data"]
    .Select(bytes => new MapIconRow(ParseFields(bytes)))
    .ToList();

var worldRows = tableRows["p_worldcollectobjtable.data"]
    .Select(bytes => new WorldCollectRow(ParseFields(bytes)))
    .ToList();

var clientRows = tableRows["c_worldcollectclientdata.data"]
    .Select(bytes => new WorldClientRow(ParseFields(bytes)))
    .ToList();

var report = new StringBuilder();
report.AppendLine("SILVER PALACE CHEST LINK DECODE");
report.AppendLine("TARGET_TEXTURE=T_Navigation_Regional_Box");
report.AppendLine("DEFAULT_KEY_VALIDATION=PASS");
report.AppendLine("DEFAULT_KEY_FINGERPRINT=" + keyFingerprint);
report.AppendLine("INITIAL_MOUNTS=" + initialMounts);
report.AppendLine("DEFAULT_KEY_MOUNTS=" + keyMounts);
report.AppendLine();

foreach (var name in requiredNames)
{
    report.AppendLine("SCHEMA=" + name);
    report.AppendLine(schemas[name]);
    report.AppendLine("ROWS=" + tableRows[name].Count);
    report.AppendLine();
}

report.AppendLine("TARGET_COLLECTION_ICON_INFO");
report.AppendLine("---------------------------");
report.AppendLine("TOTAL_ICON_INFO_ROWS=" + iconInfoRows.Count);
report.AppendLine("TARGET_ROWS=" + targetInfoRows.Count);

foreach (var row in targetInfoRows)
{
    report.AppendLine(
        "ICON_INFO: ID=" + row.Id +
        " | IconNameID=" + row.IconNameId +
        " | IconFuncNameID=" + row.IconFuncNameId +
        " | TagType=" + row.TagType +
        " | MapIconID=" + row.MapIconId +
        " | IconPath=" + row.IconPath);

    report.AppendLine("ICON_OFFSET=" + string.Join(" || ", row.IconOffsets));
}

report.AppendLine();
report.AppendLine("TARGET_MAP_ICON_TABLE");
report.AppendLine("---------------------");
report.AppendLine("TOTAL_MAP_ICON_TABLE_ROWS=" + mapTableRows.Count);
report.AppendLine("TARGET_ROWS=" + targetMapRows.Count);

foreach (var row in targetMapRows)
{
    report.AppendLine(
        "MAP_ICON_TABLE: ID=" + row.Id +
        " | IconPath=" + row.IconPath +
        " | TopIconPath=" + row.TopIconPath);
}

var targetInfoIds = targetInfoRows.Select(row => row.Id).ToHashSet();
var linkedCollections = collectionRows
    .Where(row => row.IconId.HasValue && targetInfoIds.Contains(row.IconId.Value))
    .ToList();

report.AppendLine();
report.AppendLine("COLLECTIONS_LINKED_TO_TARGET_ICON_INFO");
report.AppendLine("--------------------------------------");
report.AppendLine("TOTAL_COLLECTION_ROWS=" + collectionRows.Count);
report.AppendLine("LINKED_COLLECTION_ROWS=" + linkedCollections.Count);

foreach (var row in linkedCollections)
{
    report.AppendLine(
        "COLLECTION: ID=" + row.Id +
        " | CollectionType=" + row.CollectionType +
        " | IconID=" + row.IconId +
        " | CollectionCategory=" + row.CollectionCategory +
        " | AutoDestroy=" + row.AutoDestroy +
        " | AutoCollectTime=" + row.AutoCollectTime +
        " | DropID=" + string.Join(",", row.DropIds));
}

var targetTagTypes = targetInfoRows
    .Where(row => row.TagType.HasValue)
    .Select(row => row.TagType!.Value)
    .ToHashSet();

var matchingTagRows = tagRows
    .Where(row => row.TagType.HasValue && targetTagTypes.Contains(row.TagType.Value))
    .ToList();

report.AppendLine();
report.AppendLine("MAP_TAG_SETTINGS_FOR_TARGET_TAG_TYPES");
report.AppendLine("-------------------------------------");
report.AppendLine("TOTAL_MAP_TAG_ROWS=" + tagRows.Count);
report.AppendLine("MATCHING_TAG_ROWS=" + matchingTagRows.Count);

foreach (var row in matchingTagRows)
{
    report.AppendLine(
        "MAP_TAG: ID=" + row.Id +
        " | TagType=" + row.TagType +
        " | LayerType=" + row.LayerType +
        " | ZoomType=" + row.ZoomType +
        " | OrderType=" + row.OrderType +
        " | TagIconType=" + row.TagIconType +
        " | ShowInBigMap=" + row.ShowInBigMap +
        " | ShowInMiniMap=" + row.ShowInMiniMap +
        " | ScaleInBigMap=" + row.ScaleInBigMap +
        " | ScaleInMiniMap=" + row.ScaleInMiniMap +
        " | RangeStyle=" + row.RangeStyle);
}

var targetMapIconIds = targetInfoRows
    .Where(row => row.MapIconId.HasValue)
    .Select(row => row.MapIconId!.Value)
    .ToHashSet();

var linkedMapIconRows = mapTableRows
    .Where(row => targetMapIconIds.Contains(row.Id))
    .ToList();

report.AppendLine();
report.AppendLine("MAP_ICON_ID_RESOLUTION");
report.AppendLine("----------------------");
report.AppendLine("TARGET_MAP_ICON_IDS=" + string.Join(",", targetMapIconIds.Order()));
report.AppendLine("RESOLVED_MAP_ICON_ROWS=" + linkedMapIconRows.Count);

foreach (var row in linkedMapIconRows)
{
    report.AppendLine(
        "RESOLVED_MAP_ICON: ID=" + row.Id +
        " | IconPath=" + row.IconPath +
        " | TopIconPath=" + row.TopIconPath);
}

var linkedCollectionIds = linkedCollections.Select(row => row.Id).ToHashSet();
var worldLinks = worldRows
    .Where(row => row.TemplateId.HasValue && linkedCollectionIds.Contains(row.TemplateId.Value))
    .ToList();

report.AppendLine();
report.AppendLine("WORLD_OBJECTS_LINKED_TO_TARGET_COLLECTIONS");
report.AppendLine("------------------------------------------");
report.AppendLine("TOTAL_WORLD_COLLECT_ROWS=" + worldRows.Count);
report.AppendLine("LINKED_WORLD_OBJECTS=" + worldLinks.Count);

foreach (var row in worldLinks.Take(500))
{
    report.AppendLine(
        "WORLD_OBJECT: ID=" + row.Id +
        " | BlockID=" + row.BlockId +
        " | TemplateID=" + row.TemplateId +
        " | CollectType=" + row.CollectType +
        " | PosX=" + row.PosX +
        " | PosY=" + row.PosY +
        " | PosZ=" + row.PosZ +
        " | Direction=" + row.Direction +
        " | CollectUnlockType=" + row.CollectUnlockType +
        " | EnrichmentAreaID=" + row.EnrichmentAreaId +
        " | ClientBlockID=" + row.ClientBlockId);
}

if (worldLinks.Count > 500)
    report.AppendLine("WORLD_OBJECTS_TRUNCATED=" + (worldLinks.Count - 500));

var linkedClientIds = worldLinks.Select(row => row.TemplateId).Where(value => value.HasValue)
    .Select(value => value!.Value).ToHashSet();

var matchingClientRows = clientRows.Where(row => linkedClientIds.Contains(row.Id)).ToList();

report.AppendLine();
report.AppendLine("WORLD_CLIENT_DATA_FOR_LINKED_COLLECTIONS");
report.AppendLine("----------------------------------------");
report.AppendLine("TOTAL_WORLD_CLIENT_ROWS=" + clientRows.Count);
report.AppendLine("MATCHING_WORLD_CLIENT_ROWS=" + matchingClientRows.Count);

foreach (var row in matchingClientRows.Take(200))
{
    report.AppendLine(
        "WORLD_CLIENT: ID=" + row.Id +
        " | InitialState=" + row.InitialState +
        " | ObjectParamHex=" + Convert.ToHexString(row.ObjectParam));
}

report.AppendLine();
report.AppendLine("SUMMARY");
report.AppendLine("-------");
report.AppendLine("TARGET_ICON_INFO_IDS=" + string.Join(",", targetInfoIds.Order()));
report.AppendLine("TARGET_TAG_TYPES=" + string.Join(",", targetTagTypes.Order()));
report.AppendLine("TARGET_MAP_ICON_IDS=" + string.Join(",", targetMapIconIds.Order()));
report.AppendLine("LINKED_COLLECTION_IDS=" + string.Join(",", linkedCollectionIds.Order()));
report.AppendLine("LINKED_WORLD_OBJECT_COUNT=" + worldLinks.Count);
report.AppendLine("RESULT=DECODE_COMPLETED");

Directory.CreateDirectory(outputRoot);
var reportPath = Path.Combine(outputRoot, "ChestLinkDecode_Report.txt");
File.WriteAllText(reportPath, report.ToString(), new UTF8Encoding(false));

Console.WriteLine("TARGET_ICON_INFO_ROWS=" + targetInfoRows.Count);
Console.WriteLine("LINKED_COLLECTION_ROWS=" + linkedCollections.Count);
Console.WriteLine("MATCHING_MAP_TAG_ROWS=" + matchingTagRows.Count);
Console.WriteLine("TARGET_MAP_ICON_IDS=" + string.Join(",", targetMapIconIds.Order()));
Console.WriteLine("LINKED_WORLD_OBJECTS=" + worldLinks.Count);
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

static float? GetFloat(List<ProtoField> fields, int number)
{
    var field = fields.FirstOrDefault(item => item.Number == number && item.Wire == 5);
    return field is null ? null : BitConverter.Int32BitsToSingle(unchecked((int)field.Fixed));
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

static long? GetSigned64(List<ProtoField> fields, int number)
{
    var value = GetVarint(fields, number);
    return value.HasValue ? unchecked((long)value.Value) : null;
}

static List<ulong> GetRepeatedVarints(List<ProtoField> fields, int number) =>
    fields.Where(field => field.Number == number && field.Wire == 0)
        .Select(field => field.Varint).ToList();

static void RequireFile(string path)
{
    if (!File.Exists(path))
        throw new FileNotFoundException("Required file not found", path);
}

sealed record ProtoField(int Number, int Wire, ulong Varint, byte[]? Bytes, ulong Fixed);

sealed class IconInfo
{
    private readonly List<ProtoField> fields;
    public IconInfo(List<ProtoField> value) => fields = value;
    public ulong Id => GetVarint(fields, 1) ?? 0;
    public ulong? IconNameId => GetVarint(fields, 2);
    public ulong? IconFuncNameId => GetVarint(fields, 3);
    public long? TagType => GetSigned32(fields, 6);
    public ulong? MapIconId => GetVarint(fields, 7);
    public string IconPath => GetString(fields, 5);
    public List<string> IconOffsets
    {
        get
        {
            var bytes = GetBytes(fields, 4);
            if (bytes is null) return new();
            return ParseFields(bytes)
                .Where(field => field.Number == 1 && field.Wire == 2 && field.Bytes is not null)
                .Select(field => Encoding.UTF8.GetString(field.Bytes!)).ToList();
        }
    }
}

sealed class MapIconTableRow
{
    private readonly List<ProtoField> fields;
    public MapIconTableRow(List<ProtoField> value) => fields = value;
    public ulong Id => GetVarint(fields, 1) ?? 0;
    public string IconPath => GetString(fields, 2);
    public string TopIconPath => GetString(fields, 3);
}

sealed class MapIconRow
{
    private readonly List<ProtoField> fields;
    public MapIconRow(List<ProtoField> value) => fields = value;
    public ulong Id => GetVarint(fields, 1) ?? 0;
    public string IconPath => GetString(fields, 2);
}

sealed class CollectionRow
{
    private readonly List<ProtoField> fields;
    public CollectionRow(List<ProtoField> value) => fields = value;
    public ulong Id => GetVarint(fields, 1) ?? 0;
    public ulong? CollectionType => GetVarint(fields, 2);
    public ulong? IconId => GetVarint(fields, 19);
    public long? CollectionCategory => GetSigned32(fields, 23);
    public bool? AutoDestroy => GetBool(fields, 8);
    public ulong? AutoCollectTime => GetVarint(fields, 9);
    public List<ulong> DropIds => GetRepeatedVarints(fields, 4);
}

sealed class MapTagRow
{
    private readonly List<ProtoField> fields;
    public MapTagRow(List<ProtoField> value) => fields = value;
    public ulong Id => GetVarint(fields, 1) ?? 0;
    public long? TagType => GetSigned32(fields, 2);
    public long? LayerType => GetSigned32(fields, 3);
    public long? ZoomType => GetSigned32(fields, 4);
    public long? OrderType => GetSigned32(fields, 5);
    public long? TagIconType => GetSigned32(fields, 6);
    public bool? ShowInBigMap => GetBool(fields, 11);
    public bool? ShowInMiniMap => GetBool(fields, 12);
    public float? ScaleInBigMap => GetFloat(fields, 13);
    public float? ScaleInMiniMap => GetFloat(fields, 14);
    public long? RangeStyle => GetSigned32(fields, 16);
}

sealed class WorldCollectRow
{
    private readonly List<ProtoField> fields;
    public WorldCollectRow(List<ProtoField> value) => fields = value;
    public ulong Id => GetVarint(fields, 1) ?? 0;
    public ulong? BlockId => GetVarint(fields, 2);
    public ulong? TemplateId => GetVarint(fields, 3);
    public ulong? CollectType => GetVarint(fields, 4);
    public double? PosX => GetDouble(fields, 5);
    public double? PosY => GetDouble(fields, 6);
    public double? PosZ => GetDouble(fields, 7);
    public double? Direction => GetDouble(fields, 8);
    public long? CollectUnlockType => GetSigned32(fields, 11);
    public ulong? EnrichmentAreaId => GetVarint(fields, 13);
    public ulong? ClientBlockId => GetVarint(fields, 14);
}

sealed class WorldClientRow
{
    private readonly List<ProtoField> fields;
    public WorldClientRow(List<ProtoField> value) => fields = value;
    public ulong Id => GetVarint(fields, 1) ?? 0;
    public ulong? InitialState => GetVarint(fields, 2);
    public byte[] ObjectParam => GetBytes(fields, 3) ?? Array.Empty<byte>();
}
