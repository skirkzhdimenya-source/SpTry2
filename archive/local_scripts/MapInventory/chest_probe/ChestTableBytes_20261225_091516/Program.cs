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

var targets = new[]
{
    "c_collectionobjecticoninfo.data",
    "c_mapicontable.data",
    "c_mapicon.data",
    "c_maptagtable.data",
    "p_collectiontable.data",
    "p_worldcollectobjtable.data",
    "c_worldcollectclientdata.data",
    "c_collectionenrichmentarea.data"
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
        throw new InvalidOperationException(entry.Item1 + " is not an expected encrypted zero-GUID container.");
}

var keyBytes = ReadStaticKey(binary, defaultKeyAddress, 32);
if (keyBytes.Length != 32 || keyBytes.All(value => value == 0))
    throw new InvalidDataException("Embedded Default Key is empty.");

var keyHex = Convert.ToHexString(keyBytes);
var fingerprint = Convert.ToHexString(SHA256.HashData(keyBytes));
CryptographicOperations.ZeroMemory(keyBytes);

var aesKey = new FAesKey(keyHex);
if (!externReader.TestAesKey(aesKey) || !tableReader.TestAesKey(aesKey))
    throw new InvalidOperationException("Default Key validation failed.");

var mountedByDefaultKey = provider.SubmitKey(zeroGuid, aesKey);
provider.Mount();

var mountedReaders = provider.MountedVfs.ToArray();
var mountedTable = mountedReaders
    .Where(reader => Path.GetFullPath(reader.Path).Equals(Path.GetFullPath(tablePak), StringComparison.OrdinalIgnoreCase))
    .ToArray();

if (mountedTable.Length != 1)
    throw new InvalidOperationException("TableData PAK was not mounted exactly once.");

var report = new StringBuilder();
report.AppendLine("SILVER PALACE TABLE BINARY CONTEXT DUMP");
report.AppendLine("DEFAULT_KEY_VALIDATION=PASS");
report.AppendLine("DEFAULT_KEY_FINGERPRINT=" + fingerprint);
report.AppendLine("INITIAL_MOUNTS=" + initialMounts);
report.AppendLine("DEFAULT_KEY_MOUNTS=" + mountedByDefaultKey);
report.AppendLine("TABLEDATA_FILES=" + tableReader.FileCount);
report.AppendLine();

var terms = new[]
{
    "T_Navigation_Regional_Box",
    "Navigation_Regional_Box",
    "C_CollectionObjectIconInfo",
    "P_CollectionTable",
    "WorldCollectObj",
    "MapIconID",
    "IconID",
    "TagType",
    "MapIcon",
    "MapTag"
};

foreach (var target in targets)
{
    var matches = tableReader.Files.Values
        .Where(file => file.Name.Equals(target, StringComparison.OrdinalIgnoreCase))
        .ToArray();

    report.AppendLine("===== FILE: " + target + " =====");
    report.AppendLine("MATCHING_FILES=" + matches.Length);

    if (matches.Length != 1)
    {
        report.AppendLine("STATUS=NOT_FOUND_OR_AMBIGUOUS");
        report.AppendLine();
        continue;
    }

    var file = matches[0];
    var data = file.Read();
    report.AppendLine("PATH=" + file.Path);
    report.AppendLine("SIZE=" + data.Length);
    report.AppendLine("SHA256=" + Convert.ToHexString(SHA256.HashData(data)));
    report.AppendLine("FIRST_256_HEX=" + Convert.ToHexString(data.AsSpan(0, Math.Min(256, data.Length))));
    report.AppendLine();

    report.AppendLine("PRINTABLE_STRINGS:");
    var strings = ExtractStrings(data, 3);
    var chosen = strings
        .Where(item => terms.Any(term => item.Value.Contains(term, StringComparison.OrdinalIgnoreCase)))
        .ToList();

    foreach (var item in strings.Take(80))
        report.AppendLine("STR=" + item.Offset + " | " + item.Value);

    report.AppendLine("PRINTABLE_STRING_COUNT=" + strings.Count);
    report.AppendLine("MATCHED_STRING_COUNT=" + chosen.Count);

    foreach (var item in chosen)
        report.AppendLine("MATCHED_STR=" + item.Offset + " | " + item.Value);

    report.AppendLine();
    report.AppendLine("KEYWORD_CONTEXTS:");

    foreach (var term in terms)
    {
        var offsets = FindAllAscii(data, term);
        foreach (var offset in offsets.Take(30))
        {
            var start = Math.Max(0, offset - 64);
            var length = Math.Min(data.Length - start, term.Length + 128);
            var slice = data.AsSpan(start, length).ToArray();

            report.AppendLine("CONTEXT_TERM=" + term + " | offset=" + offset + " | start=" + start);
            report.AppendLine("CONTEXT_HEX=" + Convert.ToHexString(slice));
            report.AppendLine("CONTEXT_ASCII=" + ToAscii(slice));
        }
    }

    report.AppendLine();
}

report.AppendLine("RESULT=COMPLETED");
Directory.CreateDirectory(outputRoot);
var reportPath = Path.Combine(outputRoot, "ChestTableBytes_Report.txt");
File.WriteAllText(reportPath, report.ToString(), new UTF8Encoding(false));

Console.WriteLine("TABLEDATA_FILES=" + tableReader.FileCount);
Console.WriteLine("TARGET_TABLES=" + targets.Length);
Console.WriteLine("REPORT=" + reportPath);
Console.WriteLine("REPORT_LINES=" + report.ToString().Count(c => c == '\n'));

static List<(int Offset, string Value)> ExtractStrings(byte[] data, int minimum)
{
    var result = new List<(int Offset, string Value)>();
    var start = -1;

    for (var i = 0; i <= data.Length; i++)
    {
        var printable = i < data.Length && data[i] >= 32 && data[i] <= 126;

        if (printable)
        {
            if (start < 0) start = i;
        }
        else if (start >= 0)
        {
            var length = i - start;
            if (length >= minimum)
                result.Add((start, Encoding.ASCII.GetString(data, start, length)));
            start = -1;
        }
    }

    return result;
}

static List<int> FindAllAscii(byte[] data, string term)
{
    var bytes = Encoding.ASCII.GetBytes(term);
    var result = new List<int>();

    for (var i = 0; i <= data.Length - bytes.Length; i++)
    {
        var match = true;
        for (var j = 0; j < bytes.Length; j++)
        {
            var a = (char)data[i + j];
            var b = (char)bytes[j];
            if (char.ToUpperInvariant(a) != char.ToUpperInvariant(b))
            {
                match = false;
                break;
            }
        }

        if (match) result.Add(i);
    }

    return result;
}

static string ToAscii(byte[] data)
{
    var chars = new char[data.Length];
    for (var i = 0; i < data.Length; i++)
        chars[i] = data[i] >= 32 && data[i] <= 126 ? (char)data[i] : '.';
    return new string(chars);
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
