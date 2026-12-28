using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text;
using CUE4Parse.Encryption.Aes;
using CUE4Parse.FileProvider;
using CUE4Parse.FileProvider.Objects;
using CUE4Parse.UE4.IO;
using CUE4Parse.UE4.Objects.Core.Misc;
using CUE4Parse.UE4.Versions;

var home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
var app = Path.Combine(home, "Library/Containers/io.playcover.PlayCover/Applications/com.elementagames.silverpalace.apple.app");
var binary = Path.Combine(app, "SilverPalaceClient");
var playRoot = Path.Combine(app, "cookeddata/silverpalace/content/paks");
var pakRoot = Path.Combine(home, "Library/Containers/com.elementagames.silverpalace.apple/Data/Documents/SilverPalace/PersistentDownloadDir/Paks");
var globalUtoc = Path.Combine(playRoot, "global.utoc");
var externUtoc = Path.Combine(playRoot, "pakchunk0-extern-iosclient.utoc");
var outputRoot = Path.GetFullPath(args[0]);
var zeroGuid = new FGuid(0);
const ulong defaultKeyAddress = 0x10A8249F8;

var uiSources = new[]
{
    (Name: "UIIcon_Base", Relative: "Normal-1.0.0.1-002/pakchunk1-loaduiicon-iosclient.utoc"),
    (Name: "UISprites_Base", Relative: "Normal-1.0.0.1-003/pakchunk1-loaduisprites-iosclient.utoc"),
    (Name: "UICommon_Base", Relative: "Normal-1.0.0.1-004/pakchunk1-uicommon-iosclient.utoc"),
    (Name: "UI_Base", Relative: "Normal-1.0.0.1-013/pakchunk2-ui-iosclient.utoc"),
    (Name: "UIIcon_1.0.0.10", Relative: "Normal-1.0.0.10-001/pakchunk1-loaduiicon-iosclient_1_p.utoc"),
    (Name: "UISprites_1.0.0.10", Relative: "Normal-1.0.0.10-001/pakchunk1-loaduisprites-iosclient_1_p.utoc"),
    (Name: "UICommon_1.0.0.10", Relative: "Normal-1.0.0.10-001/pakchunk1-uicommon-iosclient_1_p.utoc"),
    (Name: "UICommon_1.0.0.17", Relative: "Normal-1.0.0.17-001/pakchunk1-uicommon-iosclient_7_p.utoc"),
    (Name: "UISprites_1.0.0.20", Relative: "Normal-1.0.0.20-001/pakchunk1-loaduisprites-iosclient_8_p.utoc"),
    (Name: "UISprites_1.0.0.21", Relative: "Normal-1.0.0.21-001/pakchunk1-loaduisprites-iosclient_9_p.utoc"),
    (Name: "UICommon_1.0.0.29", Relative: "Normal-1.0.0.29-001/pakchunk1-uicommon-iosclient_17_p.utoc"),
    (Name: "UIIcon_1.0.0.34", Relative: "Normal-1.0.0.34-001/pakchunk1-loaduiicon-iosclient_21_p.utoc")
};

RequireFile(binary);
RequireFile(globalUtoc);
RequireFile(Path.ChangeExtension(globalUtoc, ".ucas"));
RequireFile(externUtoc);
RequireFile(Path.ChangeExtension(externUtoc, ".ucas"));

var sources = uiSources.Select(item =>
    (Name: item.Name, Path: Path.Combine(pakRoot, item.Relative))).ToArray();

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

var allReaders = provider.MountedVfs
    .Concat(provider.UnloadedVfs)
    .OfType<IoStoreReader>()
    .ToArray();

IoStoreReader FindReader(string path)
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
var uiReaders = sources.Select(source => (source.Name, source.Path, Reader: FindReader(source.Path))).ToArray();

var keyBytes = ReadStaticKey(binary, defaultKeyAddress, 32);
if (keyBytes.Length != 32 || keyBytes.All(value => value == 0))
    throw new InvalidDataException("Embedded Default Key is empty.");

var keyHex = Convert.ToHexString(keyBytes);
var fingerprint = Convert.ToHexString(SHA256.HashData(keyBytes));
CryptographicOperations.ZeroMemory(keyBytes);

var report = new StringBuilder();
report.AppendLine("SILVER PALACE UI CONTAINER PROBE");
report.AppendLine("Initial mounts: " + initialMounts);
report.AppendLine("Default Key fingerprint: " + fingerprint);
report.AppendLine("Registered UI containers: " + uiReaders.Length);
report.AppendLine();

void WriteContainer(string name, IoStoreReader reader)
{
    report.AppendLine("CONTAINER: " + name);
    report.AppendLine("PATH: " + reader.Path);
    report.AppendLine("ENCRYPTED: " + reader.IsEncrypted);
    report.AppendLine("ENCRYPTION_GUID: " + reader.EncryptionKeyGuid);
    report.AppendLine("DIRECTORY_INDEX: " + reader.HasDirectoryIndex);
    report.AppendLine("MOUNT_POINT: " + reader.MountPoint);
    report.AppendLine("FILES_BEFORE_KEY: " + reader.Files.Count);

    Console.WriteLine(
        "CONTAINER=" + name +
        " | ENCRYPTED=" + reader.IsEncrypted +
        " | GUID=" + reader.EncryptionKeyGuid +
        " | DIRECTORY=" + reader.HasDirectoryIndex +
        " | FILES_BEFORE_KEY=" + reader.Files.Count);

    if (reader.IsEncrypted && reader.EncryptionKeyGuid == zeroGuid)
    {
        var valid = reader.TestAesKey(new FAesKey(keyHex));
        report.AppendLine("DEFAULT_KEY_TEST: " + (valid ? "PASS" : "FAIL"));
        Console.WriteLine("DEFAULT_KEY_TEST=" + name + " | " + (valid ? "PASS" : "FAIL"));
    }
    else
    {
        report.AppendLine("DEFAULT_KEY_TEST: NOT_APPLICABLE");
    }

    report.AppendLine();
}

WriteContainer("Extern_PlayCover", externReader);

foreach (var item in uiReaders)
    WriteContainer(item.Name, item.Reader);

var mountedByDefaultKey = provider.SubmitKey(zeroGuid, new FAesKey(keyHex));
var remounts = provider.Mount();

report.AppendLine("DEFAULT_KEY_MOUNT_COUNT: " + mountedByDefaultKey);
report.AppendLine("REMOUNT_COUNT: " + remounts);
report.AppendLine();

var mountedReaders = provider.MountedVfs
    .OfType<IoStoreReader>()
    .ToArray();

foreach (var item in uiReaders)
{
    var mounted = mountedReaders.Any(reader =>
        Path.GetFullPath(reader.Path).Equals(
            Path.GetFullPath(item.Path),
            StringComparison.OrdinalIgnoreCase));

    report.AppendLine("MOUNTED: " + item.Name + " | " + mounted);
    report.AppendLine("FILES_AFTER_KEY: " + item.Name + " | " + item.Reader.Files.Count);

    Console.WriteLine(
        "MOUNTED=" + item.Name +
        " | " + mounted +
        " | FILES=" + item.Reader.Files.Count);
}

report.AppendLine();
report.AppendLine("PROVIDER_INDEXED_FILES: " + provider.Files.Count);

var indexedUiFiles = provider.Files.Values
    .Where(file => file.Path.Contains("/UI/", StringComparison.OrdinalIgnoreCase))
    .ToArray();

report.AppendLine("PROVIDER_UI_FILES: " + indexedUiFiles.Length);

foreach (var file in indexedUiFiles
    .Where(file => file.Path.EndsWith(".uasset", StringComparison.OrdinalIgnoreCase))
    .OrderBy(file => file.Path, StringComparer.OrdinalIgnoreCase)
    .Take(250))
{
    report.AppendLine("UI_FILE: " + file.Path);
}

Directory.CreateDirectory(outputRoot);
var reportPath = Path.Combine(outputRoot, "UiContainerProbe_Report.txt");
File.WriteAllText(reportPath, report.ToString(), new UTF8Encoding(false));

Console.WriteLine("PROVIDER_UI_FILES=" + indexedUiFiles.Length);
Console.WriteLine("REPORT=" + reportPath);
Console.WriteLine("OUTPUT=" + outputRoot);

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
