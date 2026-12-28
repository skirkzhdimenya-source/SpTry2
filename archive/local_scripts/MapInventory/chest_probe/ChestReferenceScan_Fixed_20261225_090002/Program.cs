using CUE4Parse.Encryption.Aes;
using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text;
using CUE4Parse.FileProvider;
using CUE4Parse.FileProvider.Objects;
using CUE4Parse.UE4.IO;
using CUE4Parse.UE4.IO.Objects;
using CUE4Parse.UE4.Objects.Core.Misc;
using CUE4Parse.UE4.Versions;

var home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
var app = Path.Combine(home, "Library/Containers/io.playcover.PlayCover/Applications/com.elementagames.silverpalace.apple.app");
var binary = Path.Combine(app, "SilverPalaceClient");
var documents = Path.Combine(home, "Library/Containers/com.elementagames.silverpalace.apple/Data/Documents/SilverPalace");
var pakRoot = Path.Combine(documents, "PersistentDownloadDir/Paks");
var playCoverPakRoot = Path.Combine(app, "cookeddata/silverpalace/content/paks");
var globalUtoc = Path.Combine(playCoverPakRoot, "global.utoc");
var externUtoc = Path.Combine(playCoverPakRoot, "pakchunk0-extern-iosclient.utoc");
var outputRoot = Path.GetFullPath(args[0]);
var reportPath = Path.Combine(outputRoot, "ChestReferenceScan_Report.txt");
var zeroGuid = new FGuid(0);
const ulong defaultKeyAddress = 0x10A8249F8;

var sources = new (string Name, string Path)[]
{
    ("UIIcon_Base", Path.Combine(pakRoot, "Normal-1.0.0.1-002/pakchunk1-loaduiicon-iosclient.utoc")),
    ("UISprites_Base", Path.Combine(pakRoot, "Normal-1.0.0.1-003/pakchunk1-loaduisprites-iosclient.utoc")),
    ("UICommon_Base", Path.Combine(pakRoot, "Normal-1.0.0.1-004/pakchunk1-uicommon-iosclient.utoc")),
    ("UIIcon_1.0.0.10", Path.Combine(pakRoot, "Normal-1.0.0.10-001/pakchunk1-loaduiicon-iosclient_1_p.utoc")),
    ("UISprites_1.0.0.10", Path.Combine(pakRoot, "Normal-1.0.0.10-001/pakchunk1-loaduisprites-iosclient_1_p.utoc")),
    ("UICommon_1.0.0.10", Path.Combine(pakRoot, "Normal-1.0.0.10-001/pakchunk1-uicommon-iosclient_1_p.utoc")),
    ("UICommon_1.0.0.17", Path.Combine(pakRoot, "Normal-1.0.0.17-001/pakchunk1-uicommon-iosclient_7_p.utoc")),
    ("UISprites_1.0.0.20", Path.Combine(pakRoot, "Normal-1.0.0.20-001/pakchunk1-loaduisprites-iosclient_8_p.utoc")),
    ("UISprites_1.0.0.21", Path.Combine(pakRoot, "Normal-1.0.0.21-001/pakchunk1-loaduisprites-iosclient_9_p.utoc")),
    ("UICommon_1.0.0.29", Path.Combine(pakRoot, "Normal-1.0.0.29-001/pakchunk1-uicommon-iosclient_17_p.utoc")),
    ("UIIcon_1.0.0.34", Path.Combine(pakRoot, "Normal-1.0.0.34-001/pakchunk1-loaduiicon-iosclient_21_p.utoc"))
};

RequireFile(binary);
RequireFile(globalUtoc);
RequireFile(Path.ChangeExtension(globalUtoc, ".ucas"));
RequireFile(externUtoc);
RequireFile(Path.ChangeExtension(externUtoc, ".ucas"));

foreach (var source in sources)
{
    RequireFile(source.Path);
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
var readersBeforeKey = provider.MountedVfs
    .Concat(provider.UnloadedVfs)
    .OfType<IoStoreReader>()
    .ToArray();

IoStoreReader FindReader(string path)
{
    var fullPath = Path.GetFullPath(path);
    var matches = readersBeforeKey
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

if (!externReader.IsEncrypted || externReader.EncryptionKeyGuid != zeroGuid || !externReader.HasDirectoryIndex)
    throw new InvalidOperationException("Extern container does not match expected zero-GUID encrypted container.");

foreach (var entry in sourceReaders)
{
    if (!entry.Reader.IsEncrypted || entry.Reader.EncryptionKeyGuid != zeroGuid || !entry.Reader.HasDirectoryIndex)
        throw new InvalidOperationException(entry.Name + " does not match expected zero-GUID encrypted container.");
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

var mountedByDefaultKey = provider.SubmitKey(zeroGuid, aesKey);
provider.Mount();

var mountedReaders = provider.MountedVfs.OfType<IoStoreReader>().ToArray();

IoStoreReader GetMountedReader(string name, string path)
{
    var fullPath = Path.GetFullPath(path);
    var matches = mountedReaders
        .Where(reader => Path.GetFullPath(reader.Path).Equals(fullPath, StringComparison.OrdinalIgnoreCase))
        .ToArray();

    if (matches.Length != 1)
        throw new InvalidOperationException(name + " was not mounted exactly once; found " + matches.Length);

    return matches[0];
}

var scanReaders = new List<(string Name, IoStoreReader Reader)>
{
    ("Extern", GetMountedReader("Extern", externUtoc))
};

foreach (var source in sources)
    scanReaders.Add((source.Name, GetMountedReader(source.Name, source.Path)));

var needles = new[]
{
    "T_Navigation_Regional_Box",
    "Navigation_Regional_Box",
    "Regional_Box",
    "C_CollectionObjectIconInfo",
    "P_CollectionTable",
    "MapIconID",
    "TagType"
};

var extensions = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
{
    "uasset", "umap", "data", "json", "bin"
};

var report = new StringBuilder();
report.AppendLine("SILVER PALACE CHEST ICON REFERENCE SCAN");
report.AppendLine("TARGET_TEXTURE=T_Navigation_Regional_Box");
report.AppendLine("DEFAULT_KEY_VALIDATION=PASS");
report.AppendLine("DEFAULT_KEY_FINGERPRINT=" + fingerprint);
report.AppendLine("INITIAL_MOUNTS=" + initialMounts);
report.AppendLine("DEFAULT_KEY_MOUNTS=" + mountedByDefaultKey);
report.AppendLine("REGISTERED_UI_CONTAINERS=" + sources.Length);
report.AppendLine();

var totalFiles = 0;
var scannedFiles = 0;
var readErrors = 0;
var totalHits = 0;

foreach (var entry in scanReaders)
{
    var files = entry.Reader.Files.Values
        .Where(file => extensions.Contains(file.Extension))
        .Where(file => !file.IsHidden && file.Size <= 48L * 1024 * 1024)
        .ToArray();

    totalFiles += files.Length;
    var containerHits = 0;
    var containerErrors = 0;

    report.AppendLine("CONTAINER=" + entry.Name);
    report.AppendLine("CONTAINER_PATH=" + entry.Reader.Path);
    report.AppendLine("SEARCHABLE_FILES=" + files.Length);

    foreach (var file in files)
    {
        if (file.Path.Contains("T_Navigation_Regional_Box", StringComparison.OrdinalIgnoreCase) ||
            file.Path.Contains("C_CollectionObjectIconInfo", StringComparison.OrdinalIgnoreCase) ||
            file.Path.Contains("P_CollectionTable", StringComparison.OrdinalIgnoreCase) ||
            file.Path.Contains("MapIcon", StringComparison.OrdinalIgnoreCase))
        {
            report.AppendLine("PATH_MATCH=" + file.Path);
        }

        byte[] data;
        try
        {
            data = file.Read();
            scannedFiles++;
        }
        catch (Exception ex)
        {
            readErrors++;
            containerErrors++;
            if (containerErrors <= 20)
                report.AppendLine("READ_ERROR=" + file.Path + " | " + ex.GetType().Name + ": " + ex.Message);
            continue;
        }

        var matches = new List<string>();

        foreach (var needle in needles)
        {
            var asciiOffsets = FindAll(data, Encoding.ASCII.GetBytes(needle));
            var unicodeOffsets = FindAll(data, Encoding.Unicode.GetBytes(needle));

            if (asciiOffsets.Count > 0)
                matches.Add(needle + " ASCII@" + string.Join(",", asciiOffsets.Take(8)));

            if (unicodeOffsets.Count > 0)
                matches.Add(needle + " UTF16@" + string.Join(",", unicodeOffsets.Take(8)));
        }

        if (matches.Count == 0)
            continue;

        containerHits++;
        totalHits++;

        report.AppendLine("CONTENT_MATCH_FILE=" + file.Path);
        report.AppendLine("CONTENT_MATCH_SIZE=" + data.Length);
        foreach (var match in matches)
            report.AppendLine("CONTENT_MATCH=" + match);
    }

    report.AppendLine("CONTAINER_SCANNED=" + files.Length);
    report.AppendLine("CONTAINER_HIT_FILES=" + containerHits);
    report.AppendLine("CONTAINER_READ_ERRORS=" + containerErrors);
    report.AppendLine();
}

report.AppendLine("TOTAL_SEARCHABLE_FILES=" + totalFiles);
report.AppendLine("TOTAL_FILES_READ=" + scannedFiles);
report.AppendLine("TOTAL_FILES_WITH_MATCHES=" + totalHits);
report.AppendLine("TOTAL_READ_ERRORS=" + readErrors);
report.AppendLine("RESULT=" + (totalHits > 0 ? "MATCHES_FOUND" : "NO_MATCHES_IN_SCANNED_UI_CONTAINERS"));

Directory.CreateDirectory(outputRoot);
File.WriteAllText(reportPath, report.ToString(), new UTF8Encoding(false));

Console.WriteLine("TOTAL_SEARCHABLE_FILES=" + totalFiles);
Console.WriteLine("TOTAL_FILES_READ=" + scannedFiles);
Console.WriteLine("TOTAL_FILES_WITH_MATCHES=" + totalHits);
Console.WriteLine("TOTAL_READ_ERRORS=" + readErrors);
Console.WriteLine("REPORT=" + reportPath);

static List<int> FindAll(byte[] data, byte[] needle)
{
    var result = new List<int>();
    if (needle.Length == 0 || data.Length < needle.Length)
        return result;

    var span = data.AsSpan();
    var position = 0;

    while (position <= data.Length - needle.Length)
    {
        var relative = span[position..].IndexOf(needle);
        if (relative < 0)
            break;

        var found = position + relative;
        result.Add(found);
        position = found + 1;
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
