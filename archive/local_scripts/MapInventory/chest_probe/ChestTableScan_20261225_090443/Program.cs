using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using CUE4Parse.Encryption.Aes;
using CUE4Parse.FileProvider;
using CUE4Parse.FileProvider.Objects;
using CUE4Parse.UE4.Assets.Exports.Engine;
using CUE4Parse.UE4.IO;
using CUE4Parse.UE4.Objects.Core.Misc;
using CUE4Parse.UE4.Versions;
using CUE4Parse.UE4.VirtualFileSystem;
using Newtonsoft.Json;

var home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
var app = Path.Combine(home, "Library/Containers/io.playcover.PlayCover/Applications/com.elementagames.silverpalace.apple.app");
var binary = Path.Combine(app, "SilverPalaceClient");
var documents = Path.Combine(home, "Library/Containers/com.elementagames.silverpalace.apple/Data/Documents/SilverPalace");
var pakRoot = Path.Combine(documents, "PersistentDownloadDir/Paks");
var playCoverPakRoot = Path.Combine(app, "cookeddata/silverpalace/content/paks");
var globalUtoc = Path.Combine(playCoverPakRoot, "global.utoc");
var externUtoc = Path.Combine(playCoverPakRoot, "pakchunk0-extern-iosclient.utoc");
var tableDataPak = Path.Combine(playCoverPakRoot, "pakchunk0-tabledata-iosclient.pak");
var projectPak = Path.Combine(playCoverPakRoot, "pakchunk0-project-iosclient.pak");
var logicResUtoc = Path.Combine(playCoverPakRoot, "pakchunk0-logicres-iosclient.utoc");
var outputRoot = Path.GetFullPath(args[0]);
var reportPath = Path.Combine(outputRoot, "ChestTableScan_Report.txt");
var zeroGuid = new FGuid(0);
const ulong defaultKeyAddress = 0x10A8249F8;

var sources = new (string Name, string Path)[]
{
    ("TableData", tableDataPak),
    ("Project", projectPak),
    ("LogicRes", logicResUtoc)
};

RequireFile(binary);
RequireFile(globalUtoc);
RequireFile(Path.ChangeExtension(globalUtoc, ".ucas"));
RequireFile(externUtoc);
RequireFile(Path.ChangeExtension(externUtoc, ".ucas"));

foreach (var source in sources)
{
    RequireFile(source.Path);
    if (source.Path.EndsWith(".utoc", StringComparison.OrdinalIgnoreCase))
        RequireFile(Path.ChangeExtension(source.Path, ".ucas"));
}

var provider = new DefaultFileProvider(
    pakRoot,
    SearchOption.TopDirectoryOnly,
    new VersionContainer(EGame.GAME_SilverPalace),
    StringComparer.OrdinalIgnoreCase);

provider.Initialize();
provider.ReadScriptData = true;
provider.RegisterVfs(globalUtoc);
provider.RegisterVfs(externUtoc);

foreach (var source in sources)
    provider.RegisterVfs(source.Path);

var initialMounts = provider.Mount();

var allReaders = provider.MountedVfs
    .Concat(provider.UnloadedVfs)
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
var sourceReaders = sources
    .Select(source => (source.Name, Reader: FindReader(source.Path)))
    .ToArray();

foreach (var entry in new[] { (Name: "Extern", Reader: externReader) }.Concat(sourceReaders))
{
    if (!entry.Reader.IsEncrypted ||
        entry.Reader.EncryptionKeyGuid != zeroGuid ||
        !entry.Reader.HasDirectoryIndex)
        throw new InvalidOperationException(entry.Name + " is not an expected encrypted zero-GUID container.");
}

var keyBytes = ReadStaticKey(binary, defaultKeyAddress, 32);
if (keyBytes.Length != 32 || keyBytes.All(value => value == 0))
    throw new InvalidDataException("Embedded Default Key is empty.");

var keyHex = Convert.ToHexString(keyBytes);
var fingerprint = Convert.ToHexString(SHA256.HashData(keyBytes));
CryptographicOperations.ZeroMemory(keyBytes);

var aesKey = new FAesKey(keyHex);

if (!externReader.TestAesKey(aesKey))
    throw new InvalidOperationException("Default Key validation failed against Extern.");

foreach (var entry in sourceReaders)
{
    if (!entry.Reader.TestAesKey(aesKey))
        throw new InvalidOperationException("Default Key validation failed against " + entry.Name);
}

var defaultKeyMounts = provider.SubmitKey(zeroGuid, aesKey);
provider.Mount();

var mountedReaders = provider.MountedVfs.ToArray();

IAesVfsReader GetMounted(string name, string path)
{
    var fullPath = Path.GetFullPath(path);
    var matches = mountedReaders
        .Where(reader => Path.GetFullPath(reader.Path).Equals(fullPath, StringComparison.OrdinalIgnoreCase))
        .ToArray();

    if (matches.Length != 1)
        throw new InvalidOperationException(name + " failed to mount exactly once; found " + matches.Length);

    return matches[0];
}

var externMounted = GetMounted("Extern", externUtoc);
var mountedSources = sources
    .Select(source => (source.Name, Reader: GetMounted(source.Name, source.Path)))
    .ToArray();

var extensions = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
{
    "uasset", "umap", "data", "json", "bin", "bytes", "dat",
    "txt", "csv", "lua", "locres", "locmeta", "uexp"
};

var needles = new[]
{
    "T_Navigation_Regional_Box",
    "Navigation_Regional_Box",
    "Regional_Box",
    "C_CollectionObjectIconInfo",
    "CollectionObjectIconInfo",
    "P_CollectionTable",
    "p_collectiontable",
    "CollectionTable",
    "WorldCollectObj",
    "CollectionObject",
    "TreasureChest",
    "Treasure_Chest",
    "MapIconID",
    "MapIcon",
    "IconID",
    "TagType",
    "MapTag"
};

var pathTerms = new[]
{
    "CollectionObject",
    "Collection",
    "Treasure",
    "Chest",
    "MapTag",
    "MapIcon",
    "Regional",
    "WorldCollect",
    "IconInfo",
    "POI"
};

var report = new StringBuilder();
report.AppendLine("SILVER PALACE CHEST / COLLECTION TABLE SCAN");
report.AppendLine("TARGET_TEXTURE=T_Navigation_Regional_Box");
report.AppendLine("DEFAULT_KEY_VALIDATION=PASS");
report.AppendLine("DEFAULT_KEY_FINGERPRINT=" + fingerprint);
report.AppendLine("INITIAL_MOUNTS=" + initialMounts);
report.AppendLine("DEFAULT_KEY_MOUNTS=" + defaultKeyMounts);
report.AppendLine("PROVIDER_INDEXED_FILES=" + provider.Files.Count);
report.AppendLine();

var candidatePackages = new Dictionary<string, (string Source, GameFile File, string Reason)>(StringComparer.OrdinalIgnoreCase);
var totalFiles = 0;
var totalRead = 0;
var totalBytes = 0L;
var totalErrors = 0;

foreach (var entry in mountedSources)
{
    var files = entry.Reader.Files.Values
        .Where(file => !file.IsHidden)
        .ToArray();

    totalFiles += files.Length;

    report.AppendLine("CONTAINER=" + entry.Name);
    report.AppendLine("CONTAINER_PATH=" + entry.Reader.Path);
    report.AppendLine("CONTAINER_FILES=" + files.Length);
    report.AppendLine("EXTENSION_COUNTS:");

    foreach (var group in files.GroupBy(file => file.Extension, StringComparer.OrdinalIgnoreCase)
        .OrderByDescending(group => group.Count())
        .Take(35))
        report.AppendLine("  ." + group.Key + "=" + group.Count());

    var pathMatches = files
        .Where(file => pathTerms.Any(term => file.Path.Contains(term, StringComparison.OrdinalIgnoreCase)))
        .OrderBy(file => file.Path, StringComparer.OrdinalIgnoreCase)
        .ToArray();

    report.AppendLine("PATH_MATCH_COUNT=" + pathMatches.Length);
    foreach (var file in pathMatches.Take(300))
    {
        report.AppendLine("PATH_MATCH=" + file.Extension + " | size=" + file.Size + " | " + file.Path);

        if (file.Extension.Equals("uasset", StringComparison.OrdinalIgnoreCase) ||
            file.Extension.Equals("umap", StringComparison.OrdinalIgnoreCase))
            candidatePackages[entry.Name + "|" + file.Path] = (entry.Name, file, "PATH");
    }

    var scanned = 0;
    var containerErrors = 0;
    var containerHits = 0;
    var containerBytes = 0L;

    foreach (var file in files)
    {
        if (!extensions.Contains(file.Extension) || file.Size > 16L * 1024 * 1024)
            continue;

        byte[] data;
        try
        {
            data = file.Read();
            scanned++;
            totalRead++;
            containerBytes += data.Length;
            totalBytes += data.Length;
        }
        catch (Exception ex)
        {
            totalErrors++;
            containerErrors++;
            if (containerErrors <= 20)
                report.AppendLine("READ_ERROR=" + file.Path + " | " + ex.GetType().Name + ": " + ex.Message);
            continue;
        }

        var hits = new List<string>();
        foreach (var needle in needles)
        {
            var ascii = FindAscii(data, needle, 4);
            var utf16 = FindUtf16(data, needle, 4);

            if (ascii.Count > 0)
                hits.Add(needle + " ASCII@" + string.Join(",", ascii));

            if (utf16.Count > 0)
                hits.Add(needle + " UTF16@" + string.Join(",", utf16));
        }

        if (hits.Count == 0)
            continue;

        containerHits++;
        report.AppendLine("CONTENT_MATCH_FILE=" + entry.Name + " | " + file.Path);
        foreach (var hit in hits)
            report.AppendLine("CONTENT_MATCH=" + hit);

        if (file.Extension.Equals("uasset", StringComparison.OrdinalIgnoreCase) ||
            file.Extension.Equals("umap", StringComparison.OrdinalIgnoreCase))
            candidatePackages[entry.Name + "|" + file.Path] = (entry.Name, file, "CONTENT");
    }

    report.AppendLine("FILES_READ=" + scanned);
    report.AppendLine("BYTES_READ=" + containerBytes);
    report.AppendLine("CONTENT_HIT_FILES=" + containerHits);
    report.AppendLine("READ_ERRORS=" + containerErrors);
    report.AppendLine();
}

report.AppendLine("TOTAL_CONTAINER_FILES=" + totalFiles);
report.AppendLine("TOTAL_FILES_READ=" + totalRead);
report.AppendLine("TOTAL_BYTES_READ=" + totalBytes);
report.AppendLine("TOTAL_READ_ERRORS=" + totalErrors);
report.AppendLine("PACKAGE_CANDIDATES=" + candidatePackages.Count);
report.AppendLine();

Directory.CreateDirectory(outputRoot);

var packageLoads = 0;
var packageErrors = 0;
var dataTables = 0;
var loaded = 0;

report.AppendLine("CANDIDATE PACKAGE PARSING");
report.AppendLine("-------------------------");

foreach (var candidate in candidatePackages.Values
    .OrderBy(item => item.Source, StringComparer.OrdinalIgnoreCase)
    .ThenBy(item => item.File.Path, StringComparer.OrdinalIgnoreCase)
    .Take(300))
{
    packageLoads++;
    try
    {
        var package = provider.LoadPackage(candidate.File);
        loaded++;

        report.AppendLine(
            "PACKAGE=" + candidate.Source +
            " | reason=" + candidate.Reason +
            " | name=" + package.Name +
            " | exports=" + package.ExportMapLength +
            " | imports=" + package.ImportMapLength +
            " | path=" + candidate.File.Path);

        foreach (var export in package.GetExports())
        {
            var className = export.Class?.Name.Text ?? export.ExportType;
            report.AppendLine("EXPORT=" + className + " | " + export.Name);

            if (export is UDataTable dataTable)
            {
                dataTables++;
                var rowCount = dataTable.RowMap?.Count ?? 0;
                report.AppendLine(
                    "DATATABLE=" + dataTable.Name +
                    " | rowStruct=" + dataTable.RowStructName +
                    " | rows=" + rowCount);

                try
                {
                    var json = JsonConvert.SerializeObject(dataTable, Formatting.Indented);
                    report.AppendLine("DATATABLE_JSON_BEGIN=" + dataTable.Name);

                    if (json.Length <= 180000)
                        report.AppendLine(json);
                    else
                    {
                        report.AppendLine(json[..180000]);
                        report.AppendLine("DATATABLE_JSON_TRUNCATED=true | chars=" + json.Length);
                    }

                    report.AppendLine("DATATABLE_JSON_END=" + dataTable.Name);
                }
                catch (Exception ex)
                {
                    report.AppendLine("DATATABLE_JSON_ERROR=" + dataTable.Name + " | " + ex.GetType().Name + ": " + ex.Message);
                }
            }
        }
    }
    catch (Exception ex)
    {
        packageErrors++;
        report.AppendLine("PACKAGE_LOAD_ERROR=" + candidate.File.Path + " | " + ex.GetType().Name + ": " + ex.Message);
    }
}

report.AppendLine();
report.AppendLine("PACKAGE_LOAD_ATTEMPTS=" + packageLoads);
report.AppendLine("PACKAGE_LOAD_SUCCESSES=" + loaded);
report.AppendLine("PACKAGE_LOAD_ERRORS=" + packageErrors);
report.AppendLine("DATATABLE_EXPORTS=" + dataTables);
report.AppendLine("PACKAGE_CANDIDATES_SKIPPED=" + Math.Max(0, candidatePackages.Count - 300));
report.AppendLine("RESULT=" + (totalErrors == 0 ? "SCAN_COMPLETED" : "SCAN_COMPLETED_WITH_READ_ERRORS"));

File.WriteAllText(reportPath, report.ToString(), new UTF8Encoding(false));

Console.WriteLine("TOTAL_CONTAINER_FILES=" + totalFiles);
Console.WriteLine("TOTAL_FILES_READ=" + totalRead);
Console.WriteLine("TOTAL_BYTES_READ=" + totalBytes);
Console.WriteLine("TOTAL_READ_ERRORS=" + totalErrors);
Console.WriteLine("PACKAGE_CANDIDATES=" + candidatePackages.Count);
Console.WriteLine("PACKAGE_LOAD_SUCCESSES=" + loaded);
Console.WriteLine("PACKAGE_LOAD_ERRORS=" + packageErrors);
Console.WriteLine("DATATABLE_EXPORTS=" + dataTables);
Console.WriteLine("REPORT=" + reportPath);

static List<int> FindAscii(byte[] data, string needle, int limit)
{
    var result = new List<int>();
    var length = needle.Length;

    for (var i = 0; i <= data.Length - length && result.Count < limit; i++)
    {
        var match = true;
        for (var j = 0; j < length; j++)
        {
            var actual = (char)data[i + j];
            if (char.ToUpperInvariant(actual) != char.ToUpperInvariant(needle[j]))
            {
                match = false;
                break;
            }
        }

        if (match)
            result.Add(i);
    }

    return result;
}

static List<int> FindUtf16(byte[] data, string needle, int limit)
{
    var result = new List<int>();
    var byteLength = needle.Length * 2;

    for (var i = 0; i <= data.Length - byteLength && result.Count < limit; i += 2)
    {
        var match = true;
        for (var j = 0; j < needle.Length; j++)
        {
            var actual = (char)(data[i + j * 2] | (data[i + j * 2 + 1] << 8));
            if (char.ToUpperInvariant(actual) != char.ToUpperInvariant(needle[j]))
            {
                match = false;
                break;
            }
        }

        if (match)
            result.Add(i);
    }

    return result;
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
