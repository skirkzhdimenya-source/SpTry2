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

var allAesReaders = provider.MountedVfs
    .Concat(provider.UnloadedVfs)
    .OfType<IAesVfsReader>()
    .ToArray();

IAesVfsReader FindReader(string path)
{
    var fullPath = Path.GetFullPath(path);
    var matches = allAesReaders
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

var tableRows = new Dictionary<string, List<List<ProtoField>>>(StringComparer.OrdinalIgnoreCase);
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

    tableRows[name] = ParseFields(arrayPayload)
        .Where(field => field.Number == 1 && field.Wire == 2 && field.Bytes is not null)
        .Select(field => ParseFields(field.Bytes!))
        .ToList();
}

var iconInfoRows = tableRows["c_collectionobjecticoninfo.data"]
    .Select(fields => (
        Id: GetVarint(fields, 1),
        IconNameId: GetVarint(fields, 2),
        IconFuncNameId: GetVarint(fields, 3),
        IconPath: GetString(fields, 5),
        TagType: GetSigned32(fields, 6),
        MapIconId: GetVarint(fields, 7)))
    .ToList();

var mapIconTableRows = tableRows["c_mapicontable.data"]
    .Select(fields => (
        Id: GetVarint(fields, 1),
        IconPath: GetString(fields, 2),
        TopIconPath: GetString(fields, 3)))
    .ToList();

var mapIconRows = tableRows["c_mapicon.data"]
    .Select(fields => (
        Id: GetVarint(fields, 1),
        IconPath: GetString(fields, 2)))
    .ToList();

var mapTagRows = tableRows["c_maptagtable.data"]
    .Select(fields => (
        Id: GetVarint(fields, 1),
        TagType: GetSigned32(fields, 2),
        LayerType: GetSigned32(fields, 3),
        ZoomType: GetSigned32(fields, 4),
        ShowInBigMap: GetBool(fields, 11),
        ShowInMiniMap: GetBool(fields, 12)))
    .ToList();

var collectionRows = tableRows["p_collectiontable.data"]
    .Select(fields => (
        Id: GetVarint(fields, 1),
        CollectionType: GetVarint(fields, 2),
        Uuid: GetVarint(fields, 3),
        IconId: GetVarint(fields, 19),
        CollectionCategory: GetSigned32(fields, 23)))
    .ToList();

var worldRows = tableRows["p_worldcollectobjtable.data"]
    .Select(fields => (
        Id: GetVarint(fields, 1),
        BlockId: GetVarint(fields, 2),
        TemplateId: GetVarint(fields, 3),
        CollectType: GetVarint(fields, 4),
        X: GetDouble(fields, 5),
        Y: GetDouble(fields, 6),
        Z: GetDouble(fields, 7),
        Direction: GetDouble(fields, 8),
        UnlockType: GetSigned32(fields, 11),
        EnrichmentAreaId: GetVarint(fields, 13),
        ClientBlockId: GetVarint(fields, 14)))
    .ToList();

var clientRows = tableRows["c_worldcollectclientdata.data"]
    .Select(fields => new WorldClientRow(
        GetVarint(fields, 1),
        GetVarint(fields, 2),
        GetBytes(fields, 3) ?? Array.Empty<byte>()))
    .ToList();

var collectionById = collectionRows
    .Where(row => row.Id.HasValue)
    .GroupBy(row => row.Id!.Value)
    .ToDictionary(group => group.Key, group => group.First());

var collectionByUuid = collectionRows
    .Where(row => row.Uuid.HasValue)
    .GroupBy(row => row.Uuid!.Value)
    .ToDictionary(group => group.Key, group => group.ToList());

var clientById = clientRows
    .Where(row => row.Id.HasValue)
    .GroupBy(row => row.Id!.Value)
    .ToDictionary(group => group.Key, group => group.First());

var matchingWorldByCollectionId = worldRows
    .Where(row => row.TemplateId.HasValue && collectionById.ContainsKey(row.TemplateId.Value))
    .ToList();

var matchingWorldByCollectionUuid = worldRows
    .Where(row => row.TemplateId.HasValue && collectionByUuid.ContainsKey(row.TemplateId.Value))
    .ToList();

var worldIdMatchesClientId = worldRows
    .Count(row => row.Id.HasValue && clientById.ContainsKey(row.Id.Value));

var worldIdSet = worldRows
    .Where(row => row.Id.HasValue)
    .Select(row => row.Id!.Value)
    .ToHashSet();

var clientIdSet = clientRows
    .Where(row => row.Id.HasValue)
    .Select(row => row.Id!.Value)
    .ToHashSet();

var worldIdsMissingClient = worldIdSet.Except(clientIdSet).Order().ToList();
var clientIdsMissingWorld = clientIdSet.Except(worldIdSet).Order().ToList();

var templateFrequencies = worldRows
    .Where(row => row.TemplateId.HasValue)
    .GroupBy(row => row.TemplateId!.Value)
    .Select(group => (TemplateId: group.Key, Count: group.Count()))
    .OrderByDescending(item => item.Count)
    .ThenBy(item => item.TemplateId)
    .ToList();

var iconInfoIds = iconInfoRows
    .Where(row => row.Id.HasValue)
    .Select(row => row.Id!.Value)
    .ToHashSet();

var targetInfoRows = iconInfoRows
    .Where(row => row.IconPath.Contains("T_Navigation_Regional_Box", StringComparison.OrdinalIgnoreCase))
    .ToList();

var collectionRowsUsingRegionalIcon = collectionRows
    .Where(row => row.IconId.HasValue && iconInfoIds.Contains(row.IconId.Value))
    .ToList();

var worldCollectTypeValues = worldRows
    .Where(row => row.CollectType.HasValue)
    .GroupBy(row => row.CollectType!.Value)
    .Select(group => (Value: group.Key, Count: group.Count()))
    .OrderBy(item => item.Value)
    .ToList();

var collectionTypeValues = collectionRows
    .Where(row => row.CollectionType.HasValue)
    .GroupBy(row => row.CollectionType!.Value)
    .Select(group => (Value: group.Key, Count: group.Count()))
    .OrderBy(item => item.Value)
    .ToList();

var relatedTokens = new[] { "collect", "chest", "treasure", "box", "container", "object" };

var relatedFiles = mountedTable[0].Files.Values
    .Where(file => file.Path.EndsWith(".data", StringComparison.OrdinalIgnoreCase))
    .Where(file => relatedTokens.Any(token =>
        file.Name.Contains(token, StringComparison.OrdinalIgnoreCase) ||
        file.Path.Contains(token, StringComparison.OrdinalIgnoreCase)))
    .OrderBy(file => file.Path, StringComparer.OrdinalIgnoreCase)
    .ToList();

var report = new StringBuilder();
report.AppendLine("SILVER PALACE CHEST WORLD REFERENCE AUDIT - FIXED");
report.AppendLine("TARGET_TEXTURE=T_Navigation_Regional_Box");
report.AppendLine("DEFAULT_KEY_VALIDATION=PASS");
report.AppendLine("DEFAULT_KEY_FINGERPRINT=" + keyFingerprint);
report.AppendLine("INITIAL_MOUNTS=" + initialMounts);
report.AppendLine("DEFAULT_KEY_MOUNTS=" + keyMounts);
report.AppendLine();

report.AppendLine("TABLE_ROW_COUNTS");
report.AppendLine("----------------");
foreach (var name in requiredNames)
    report.AppendLine("TABLE_ROWS: " + name + " | Count=" + tableRows[name].Count);

report.AppendLine();
report.AppendLine("ALL_COLLECTION_ICON_INFO_ROWS");
report.AppendLine("-----------------------------");
foreach (var row in iconInfoRows)
{
    report.AppendLine(
        "ICON_INFO: ID=" + row.Id +
        " | IconNameID=" + row.IconNameId +
        " | IconFuncNameID=" + row.IconFuncNameId +
        " | TagType=" + row.TagType +
        " | MapIconID=" + row.MapIconId +
        " | IconPath=" + row.IconPath);
}

report.AppendLine();
report.AppendLine("MAP_ICON_TABLE_REFERENCE_CHECK");
report.AppendLine("------------------------------");
report.AppendLine("MAP_ICON_TABLE_ROWS=" + mapIconTableRows.Count);
foreach (var row in mapIconTableRows.Where(row => row.Id == 1 || row.Id == 101033))
{
    report.AppendLine(
        "MAP_ICON_TABLE_ROW: ID=" + row.Id +
        " | IconPath=" + row.IconPath +
        " | TopIconPath=" + row.TopIconPath);
}

report.AppendLine("C_MAPICON_ROWS=" + mapIconRows.Count);
foreach (var row in mapIconRows.Where(row => row.Id == 1 || row.Id == 101033))
    report.AppendLine("C_MAPICON: ID=" + row.Id + " | IconPath=" + row.IconPath);

report.AppendLine();
report.AppendLine("TARGET_TAG_CONFIGURATION");
report.AppendLine("------------------------");
foreach (var info in targetInfoRows)
{
    foreach (var tag in mapTagRows.Where(row => row.TagType == info.TagType))
    {
        report.AppendLine(
            "MAP_TAG: ID=" + tag.Id +
            " | TagType=" + tag.TagType +
            " | LayerType=" + tag.LayerType +
            " | ZoomType=" + tag.ZoomType +
            " | ShowInBigMap=" + tag.ShowInBigMap +
            " | ShowInMiniMap=" + tag.ShowInMiniMap);
    }
}

report.AppendLine();
report.AppendLine("COLLECTION_TABLE_ROWS_USING_REGIONAL_ICON");
report.AppendLine("-----------------------------------------");
report.AppendLine("TOTAL_COLLECTION_ROWS=" + collectionRows.Count);
report.AppendLine("ROWS_USING_ICON_INFO_ID=" + collectionRowsUsingRegionalIcon.Count);
foreach (var row in collectionRowsUsingRegionalIcon)
{
    report.AppendLine(
        "COLLECTION_ICON_LINK: ID=" + row.Id +
        " | UUID=" + row.Uuid +
        " | CollectionType=" + row.CollectionType +
        " | IconID=" + row.IconId +
        " | CollectionCategory=" + row.CollectionCategory);
}

report.AppendLine();
report.AppendLine("COLLECTION_TYPE_VALUES");
report.AppendLine("---------------------");
foreach (var item in collectionTypeValues)
    report.AppendLine("COLLECTION_TYPE_FREQ: Value=" + item.Value + " | Count=" + item.Count);

report.AppendLine();
report.AppendLine("WORLD_COLLECT_TYPE_VALUES");
report.AppendLine("-------------------------");
foreach (var item in worldCollectTypeValues)
    report.AppendLine("WORLD_COLLECT_TYPE_FREQ: Value=" + item.Value + " | Count=" + item.Count);

report.AppendLine();
report.AppendLine("WORLD_TABLE_TEMPLATE_ID_DISTRIBUTION");
report.AppendLine("------------------------------------");
report.AppendLine("TOTAL_WORLD_ROWS=" + worldRows.Count);
report.AppendLine("UNIQUE_TEMPLATE_IDS=" + templateFrequencies.Count);
foreach (var item in templateFrequencies.Take(250))
    report.AppendLine("WORLD_TEMPLATE_FREQ: TemplateID=" + item.TemplateId + " | Count=" + item.Count);

if (templateFrequencies.Count > 250)
    report.AppendLine("WORLD_TEMPLATE_FREQ_TRUNCATED=" + (templateFrequencies.Count - 250));

report.AppendLine();
report.AppendLine("WORLD_TEMPLATE_ID_MATCHES_COLLECTION_ID");
report.AppendLine("----------------------------------------");
report.AppendLine("MATCHED_WORLD_ROWS=" + matchingWorldByCollectionId.Count);

foreach (var world in matchingWorldByCollectionId.Take(400))
{
    var collection = collectionById[world.TemplateId!.Value];
    var client = world.Id.HasValue ? clientById.GetValueOrDefault(world.Id.Value) : null;

    report.AppendLine(
        "WORLD_TEMPLATE_MATCH_ID: WORLD_ID=" + world.Id +
        " | TemplateID=" + world.TemplateId +
        " | CollectionID=" + collection.Id +
        " | CollectionUUID=" + collection.Uuid +
        " | CollectionIconID=" + collection.IconId +
        " | CollectType=" + world.CollectType +
        " | X=" + world.X + " | Y=" + world.Y + " | Z=" + world.Z +
        " | ClientDataFound=" + (client is not null) +
        " | InitialState=" + client?.InitialState +
        " | ObjectParamHex=" + (client is null ? "" : Convert.ToHexString(client.ObjectParam)));
}

report.AppendLine();
report.AppendLine("WORLD_TEMPLATE_ID_MATCHES_COLLECTION_UUID");
report.AppendLine("------------------------------------------");
report.AppendLine("MATCHED_WORLD_ROWS=" + matchingWorldByCollectionUuid.Count);

foreach (var world in matchingWorldByCollectionUuid.Take(400))
{
    foreach (var collection in collectionByUuid[world.TemplateId!.Value])
    {
        var client = world.Id.HasValue ? clientById.GetValueOrDefault(world.Id.Value) : null;

        report.AppendLine(
            "WORLD_TEMPLATE_MATCH_UUID: WORLD_ID=" + world.Id +
            " | TemplateID=" + world.TemplateId +
            " | CollectionID=" + collection.Id +
            " | CollectionUUID=" + collection.Uuid +
            " | CollectionIconID=" + collection.IconId +
            " | CollectType=" + world.CollectType +
            " | X=" + world.X + " | Y=" + world.Y + " | Z=" + world.Z +
            " | ClientDataFound=" + (client is not null) +
            " | InitialState=" + client?.InitialState +
            " | ObjectParamHex=" + (client is null ? "" : Convert.ToHexString(client.ObjectParam)));
    }
}

report.AppendLine();
report.AppendLine("WORLD_DISTRIBUTION_ID_TO_CLIENT_DATA_ID");
report.AppendLine("--------------------------------------");
report.AppendLine("WORLD_ROWS=" + worldRows.Count);
report.AppendLine("CLIENT_ROWS=" + clientRows.Count);
report.AppendLine("WORLD_ID_MATCHES_CLIENT_ID=" + worldIdMatchesClientId);
report.AppendLine("WORLD_ID_MISSING_CLIENT_DATA=" + worldIdsMissingClient.Count);
report.AppendLine("CLIENT_ID_MISSING_WORLD=" + clientIdsMissingWorld.Count);
report.AppendLine("WORLD_AND_CLIENT_ID_SETS_EQUAL=" + worldIdsMissingClient.Count.Equals(0).ToString().ToUpperInvariant() + "," + clientIdsMissingWorld.Count.Equals(0).ToString().ToUpperInvariant());

foreach (var id in worldIdsMissingClient.Take(30))
    report.AppendLine("WORLD_CLIENT_ID_MISSING: ID=" + id);

foreach (var id in clientIdsMissingWorld.Take(30))
    report.AppendLine("CLIENT_WORLD_ID_MISSING: ID=" + id);

report.AppendLine();
report.AppendLine("RELATED_TABLEDATA_SCHEMA_CANDIDATES");
report.AppendLine("-----------------------------------");
report.AppendLine("RELATED_TABLE_COUNT=" + relatedFiles.Count);

foreach (var file in relatedFiles.Take(100))
{
    report.AppendLine("TABLE_CANDIDATE: " + file.Path);

    try
    {
        var outer = ParseFields(file.Read());
        var schema = outer.FirstOrDefault(field => field.Number == 1 && field.Wire == 2)?.Bytes;
        var array = outer.FirstOrDefault(field => field.Number == 2 && field.Wire == 2)?.Bytes;

        if (schema is not null)
            report.AppendLine("TABLE_SCHEMA: " + Encoding.UTF8.GetString(schema));

        if (array is not null)
        {
            var count = ParseFields(array).Count(field => field.Number == 1 && field.Wire == 2);
            report.AppendLine("TABLE_CANDIDATE_ROWS=" + count);
        }
    }
    catch (Exception exception)
    {
        report.AppendLine("TABLE_CANDIDATE_READ_ERROR=" + exception.GetType().Name + ": " + exception.Message);
    }
}

if (relatedFiles.Count > 100)
    report.AppendLine("TABLE_CANDIDATES_TRUNCATED=" + (relatedFiles.Count - 100));

report.AppendLine();
report.AppendLine("SUMMARY");
report.AppendLine("-------");
report.AppendLine("REGIONAL_ICON_INFO_IDS=" + string.Join(",", iconInfoIds.Order()));
report.AppendLine("TARGET_ICON_INFO_IDS=" + string.Join(",", targetInfoRows.Select(row => row.Id).Where(value => value.HasValue).Select(value => value!.Value).Order()));
report.AppendLine("COLLECTIONS_USING_REGIONAL_ICON=" + string.Join(",", collectionRowsUsingRegionalIcon.Select(row => row.Id).Where(value => value.HasValue).Select(value => value!.Value).Order()));
report.AppendLine("WORLD_MATCHES_BY_COLLECTION_ID=" + matchingWorldByCollectionId.Count);
report.AppendLine("WORLD_MATCHES_BY_COLLECTION_UUID=" + matchingWorldByCollectionUuid.Count);
report.AppendLine("WORLD_ID_TO_CLIENT_ID_MATCHES=" + worldIdMatchesClientId);
report.AppendLine("WORLD_ID_SET_EQUALS_CLIENT_ID_SET=" + (worldIdsMissingClient.Count == 0 && clientIdsMissingWorld.Count == 0));
report.AppendLine("RESULT=AUDIT_COMPLETED");

Directory.CreateDirectory(outputRoot);
var reportPath = Path.Combine(outputRoot, "ChestWorldReferenceAudit_Report.txt");
File.WriteAllText(reportPath, report.ToString(), new UTF8Encoding(false));

Console.WriteLine("COLLECTION_ROWS_USING_REGIONAL_ICON=" + collectionRowsUsingRegionalIcon.Count);
Console.WriteLine("WORLD_MATCHES_BY_COLLECTION_ID=" + matchingWorldByCollectionId.Count);
Console.WriteLine("WORLD_MATCHES_BY_COLLECTION_UUID=" + matchingWorldByCollectionUuid.Count);
Console.WriteLine("WORLD_ID_TO_CLIENT_ID_MATCHES=" + worldIdMatchesClientId);
Console.WriteLine("WORLD_ID_SET_EQUALS_CLIENT_ID_SET=" + (worldIdsMissingClient.Count == 0 && clientIdsMissingWorld.Count == 0));
Console.WriteLine("RELATED_TABLE_COUNT=" + relatedFiles.Count);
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
sealed record WorldClientRow(ulong? Id, ulong? InitialState, byte[] ObjectParam);
