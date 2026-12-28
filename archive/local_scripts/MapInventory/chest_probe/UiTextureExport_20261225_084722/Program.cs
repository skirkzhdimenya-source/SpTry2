using System.Buffers.Binary;
using System.Security.Cryptography;
using System.Text;
using CUE4Parse.Encryption.Aes;
using CUE4Parse.FileProvider;
using CUE4Parse.FileProvider.Objects;
using CUE4Parse.UE4.Assets.Exports.Texture;
using CUE4Parse.UE4.IO;
using CUE4Parse.UE4.Objects.Core.Misc;
using CUE4Parse.UE4.Versions;
using CUE4Parse_Conversion;
using CUE4Parse_Conversion.Options;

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
    (Name: "UICommon_Base", Relative: "Normal-1.0.0.1-004/pakchunk1-uicommon-iosclient.utoc"),
    (Name: "UIIcon_1.0.0.10", Relative: "Normal-1.0.0.10-001/pakchunk1-loaduiicon-iosclient_1_p.utoc"),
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
var uiReaders = sources.Select(source =>
    (source.Name, source.Path, Reader: FindReader(source.Path))).ToArray();

var keyBytes = ReadStaticKey(binary, defaultKeyAddress, 32);
if (keyBytes.Length != 32 || keyBytes.All(value => value == 0))
    throw new InvalidDataException("Embedded Default Key is empty.");

var keyHex = Convert.ToHexString(keyBytes);
var fingerprint = Convert.ToHexString(SHA256.HashData(keyBytes));
CryptographicOperations.ZeroMemory(keyBytes);

if (!externReader.TestAesKey(new FAesKey(keyHex)))
    throw new InvalidOperationException("Default Key validation failed against Extern.");

var report = new StringBuilder();
report.AppendLine("SILVER PALACE UI ICON TEXTURE EXPORT");
report.AppendLine("Initial mounts: " + initialMounts);
report.AppendLine("Default Key fingerprint: " + fingerprint);
report.AppendLine("Registered UI containers: " + uiReaders.Length);
report.AppendLine();

foreach (var item in uiReaders)
{
    if (!item.Reader.IsEncrypted || item.Reader.EncryptionKeyGuid != zeroGuid)
        throw new InvalidOperationException("Unexpected encryption metadata: " + item.Name);

    if (!item.Reader.TestAesKey(new FAesKey(keyHex)))
        throw new InvalidOperationException("Default Key validation failed: " + item.Name);

    report.AppendLine("KEY_VALIDATION: " + item.Name + " | PASS");
}

var defaultKeyMounts = provider.SubmitKey(zeroGuid, new FAesKey(keyHex));
provider.Mount();

var mountedReaders = provider.MountedVfs
    .OfType<IoStoreReader>()
    .ToArray();

var totalPackages = 0;
var totalTextures = 0;
var successfulExports = 0;
var packageErrors = 0;
var exportErrors = 0;

foreach (var item in uiReaders)
{
    var mounted = mountedReaders.Any(reader =>
        Path.GetFullPath(reader.Path).Equals(
            Path.GetFullPath(item.Path),
            StringComparison.OrdinalIgnoreCase));

    if (!mounted)
        throw new InvalidOperationException("UI container did not mount: " + item.Name);

    var packages = item.Reader.Files.Values
        .Where(file => file.Path.EndsWith(".uasset", StringComparison.OrdinalIgnoreCase))
        .Where(file => file.IsUePackage)
        .GroupBy(file => file.Path, StringComparer.OrdinalIgnoreCase)
        .Select(group => group.First())
        .OrderBy(file => file.Path, StringComparer.OrdinalIgnoreCase)
        .ToArray();

    totalPackages += packages.Length;
    report.AppendLine();
    report.AppendLine("CONTAINER: " + item.Name);
    report.AppendLine("PACKAGE_COUNT: " + packages.Length);
    Console.WriteLine("CONTAINER=" + item.Name + " | PACKAGES=" + packages.Length);

    var containerOutput = Path.Combine(outputRoot, item.Name);
    var textures = new List<UTexture2D>();
    var batchNumber = 0;

    async Task FlushAsync()
    {
        if (textures.Count == 0)
            return;

        batchNumber++;
        var session = new ExportSession();

        foreach (var texture in textures)
            session.Add(texture);

        var batchSize = textures.Count;

        try
        {
            var results = await session.RunAsync(
                containerOutput,
                new ExportOptions(exportMaterials: false));

            var batchSuccess = results.Count(result => result.Success);
            successfulExports += batchSuccess;

            foreach (var result in results)
            {
                if (result.Error is not null)
                {
                    exportErrors++;
                    report.AppendLine("EXPORT_ERROR: " + item.Name + " | " + result.Error);
                }
            }

            report.AppendLine(
                "BATCH: " + item.Name +
                " | NUMBER=" + batchNumber +
                " | TEXTURES=" + batchSize +
                " | SUCCESS=" + batchSuccess);

            Console.WriteLine(
                "BATCH=" + item.Name +
                " | NUMBER=" + batchNumber +
                " | TEXTURES=" + batchSize +
                " | SUCCESS=" + batchSuccess);
        }
        catch (Exception ex)
        {
            exportErrors++;
            report.AppendLine("BATCH_ERROR: " + item.Name + " | " + ex.GetType().Name + " | " + ex.Message);
            Console.WriteLine("BATCH_ERROR=" + item.Name + " | " + ex.Message);
        }

        textures.Clear();
    }

    foreach (var file in packages)
    {
        try
        {
            var package = provider.LoadPackage(file);
            var exports = package.GetExports().OfType<UTexture2D>().ToArray();

            foreach (var texture in exports)
            {
                textures.Add(texture);
                totalTextures++;

                if (textures.Count >= 75)
                    await FlushAsync();
            }
        }
        catch (Exception ex)
        {
            packageErrors++;
            report.AppendLine(
                "PACKAGE_ERROR: " + item.Name +
                " | " + file.Path +
                " | " + ex.GetType().Name +
                " | " + ex.Message);
        }
    }

    await FlushAsync();

    var pngCount = Directory.Exists(containerOutput)
        ? Directory.GetFiles(containerOutput, "*.png", SearchOption.AllDirectories).Length
        : 0;

    report.AppendLine("CONTAINER_PNG_COUNT: " + item.Name + " | " + pngCount);
    Console.WriteLine("CONTAINER_PNG_COUNT=" + item.Name + " | " + pngCount);
}

var allPngs = Directory.GetFiles(outputRoot, "*.png", SearchOption.AllDirectories);

report.AppendLine();
report.AppendLine("DEFAULT_KEY_MOUNTS: " + defaultKeyMounts);
report.AppendLine("TOTAL_PACKAGES: " + totalPackages);
report.AppendLine("TOTAL_TEXTURES: " + totalTextures);
report.AppendLine("SUCCESSFUL_EXPORTS: " + successfulExports);
report.AppendLine("PNG_FILES_ON_DISK: " + allPngs.Length);
report.AppendLine("PACKAGE_ERRORS: " + packageErrors);
report.AppendLine("EXPORT_ERRORS: " + exportErrors);

foreach (var path in allPngs)
    report.AppendLine("PNG: " + path);

Directory.CreateDirectory(outputRoot);
var reportPath = Path.Combine(outputRoot, "UiIconTextureExport_Report.txt");
File.WriteAllText(reportPath, report.ToString(), new UTF8Encoding(false));

Console.WriteLine("TOTAL_PACKAGES=" + totalPackages);
Console.WriteLine("TOTAL_TEXTURES=" + totalTextures);
Console.WriteLine("SUCCESSFUL_EXPORTS=" + successfulExports);
Console.WriteLine("PNG_FILES_ON_DISK=" + allPngs.Length);
Console.WriteLine("PACKAGE_ERRORS=" + packageErrors);
Console.WriteLine("EXPORT_ERRORS=" + exportErrors);
Console.WriteLine("REPORT=" + reportPath);
Console.WriteLine("OUTPUT=" + outputRoot);

if (allPngs.Length == 0)
    throw new InvalidOperationException("No PNG files were exported.");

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
