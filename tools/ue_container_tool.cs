using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using CUE4Parse.Encryption.Aes;
using CUE4Parse.FileProvider;
using CUE4Parse.FileProvider.Objects;
using CUE4Parse.UE4.IO;
using CUE4Parse.UE4.Objects.Core.Misc;
using CUE4Parse.UE4.Versions;
using CUE4Parse.UE4.VirtualFileSystem;

// Generic read-only Unreal container inventory and file extractor.
// Container registration and GameFile.Read() are adapted from the existing
// SafeCoordinateTableProbe / MapAssetInventory helpers in neznay.
// This tool does not parse DataTable schemas or deserialize UE packages.

try
{
    var options = ParseOptions(args);
    if (options.ShowHelp)
    {
        PrintUsage();
        return;
    }

    if (string.IsNullOrWhiteSpace(options.Game))
        throw new ArgumentException("Specify the CUE4Parse game profile with --game (for this game: GAME_SilverPalace).");

    if (!Enum.TryParse<EGame>(options.Game, true, out var game) ||
        !Enum.IsDefined(typeof(EGame), game))
        throw new ArgumentException("Unknown CUE4Parse EGame profile: " + options.Game);

    var containerPaths = DiscoverContainers(options);
    if (containerPaths.Count == 0)
        throw new InvalidOperationException("No .pak or .utoc containers were selected or discovered.");

    // Do not call DefaultFileProvider.Initialize(): it automatically scans the
    // bootstrap directory and may register unrelated archives. Register only
    // the exact containers selected by the command line.
    using var provider = new DefaultFileProvider(
        Environment.CurrentDirectory,
        SearchOption.TopDirectoryOnly,
        new VersionContainer(game),
        StringComparer.OrdinalIgnoreCase)
    {
        ReadScriptData = options.ReadScriptData
    };

    foreach (var containerPath in containerPaths)
    {
        provider.RegisterVfs(containerPath);
        var after = GetReaders(provider);
        if (!after.Any(reader => SamePhysicalPath(reader.Path, containerPath)))
        {
            Console.Error.WriteLine("REGISTER_FAILED: " + containerPath);
            continue;
        }
    }

    if (GetReaders(provider).Count == 0)
        throw new InvalidOperationException("CUE4Parse did not register any selected container. Check container files and game profile.");

    var initialMounts = provider.Mount();
    var keyMappings = options.KeysFile is null
        ? new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
        : ReadKeyMappings(options.KeysFile);

    var namedKeyMappings = keyMappings
        .Where(pair => !pair.Key.Equals(ToolConstants.ZeroGuidText, StringComparison.OrdinalIgnoreCase))
        .ToArray();

    var namedKeyMounts = 0;
    foreach (var mapping in namedKeyMappings)
    {
        try
        {
            namedKeyMounts += provider.SubmitKey(
                new FGuid(mapping.Key),
                new FAesKey(mapping.Value));
        }
        catch (Exception exception)
        {
            Console.Error.WriteLine(
                "KEY_SUBMISSION_ERROR: GUID=" + mapping.Key +
                " | " + exception.GetType().Name + ": " + exception.Message);
        }
    }

    var defaultKeyStatus = ApplyDefaultKey(provider, keyMappings, options.DefaultKeyCheckContainer);
    provider.Mount();
    var mountedPayloadKeyAssignments = ApplyMountedPayloadKeys(
        provider,
        keyMappings,
        defaultKeyStatus.StartsWith("VALIDATED_AND_SUBMITTED", StringComparison.Ordinal));

    Console.WriteLine("UE CONTAINER TOOL");
    Console.WriteLine("================");
    Console.WriteLine("Game profile: " + game);
    Console.WriteLine("Selected containers: " + containerPaths.Count);
    Console.WriteLine("Registered containers: " + GetReaders(provider).Count);
    Console.WriteLine("Initial mounts: " + initialMounts);
    Console.WriteLine("Mounts unlocked by named AES GUIDs: " + namedKeyMounts);
    Console.WriteLine("AES mappings loaded: " + keyMappings.Count + " (key bytes are never printed)");
    Console.WriteLine("Zero-GUID Default key: " + defaultKeyStatus);
    Console.WriteLine("Mounted containers: " + provider.MountedVfs.Count);
    Console.WriteLine("Unloaded containers: " + provider.UnloadedVfs.Count);
    Console.WriteLine("Mounted readers assigned AES for encrypted payloads: " + mountedPayloadKeyAssignments.Count);
    Console.WriteLine("Indexed virtual paths: " + provider.Files.Count);
    Console.WriteLine();

    switch (options.Command)
    {
        case "containers":
            PrintContainers(provider);
            break;
        case "files":
            PrintFiles(provider, options);
            break;
        case "search":
            SearchFiles(provider, options, keyMappings.Count, defaultKeyStatus, mountedPayloadKeyAssignments);
            break;
        case "extract":
            ExtractFiles(provider, options);
            break;
        default:
            throw new ArgumentException("Unknown command: " + options.Command);
    }
}
catch (Exception exception)
{
    Console.Error.WriteLine("ERROR: " + exception.GetType().Name + ": " + exception.Message);
    Environment.ExitCode = 1;
}

static List<string> DiscoverContainers(ToolOptions options)
{
    var candidates = new List<string>(options.ContainerPaths);

    foreach (var directory in options.ContainerDirectories)
    {
        if (!Directory.Exists(directory))
            throw new DirectoryNotFoundException("Container directory not found: " + directory);

        var search = options.Recursive ? SearchOption.AllDirectories : SearchOption.TopDirectoryOnly;
        foreach (var file in Directory.EnumerateFiles(directory, "*", search))
        {
            var extension = Path.GetExtension(file);
            if (extension.Equals(".pak", StringComparison.OrdinalIgnoreCase) ||
                extension.Equals(".utoc", StringComparison.OrdinalIgnoreCase))
                candidates.Add(Path.GetFullPath(file));
        }
    }

    if (options.DefaultKeyCheckContainer is not null)
        candidates.Add(options.DefaultKeyCheckContainer);

    var selected = candidates
        .Select(Path.GetFullPath)
        .Distinct(StringComparer.OrdinalIgnoreCase)
        .OrderBy(path => path, StringComparer.OrdinalIgnoreCase)
        .ToList();

    var valid = new List<string>();
    foreach (var path in selected)
    {
        if (!File.Exists(path))
        {
            if (options.ContainerPaths.Contains(path, StringComparer.OrdinalIgnoreCase) ||
                options.DefaultKeyCheckContainer is not null &&
                SamePhysicalPath(path, options.DefaultKeyCheckContainer))
                throw new FileNotFoundException("Selected container not found", path);

            Console.Error.WriteLine("DISCOVERY_SKIP: missing file: " + path);
            continue;
        }

        var extension = Path.GetExtension(path);
        if (extension.Equals(".utoc", StringComparison.OrdinalIgnoreCase))
        {
            var ucasPath = Path.ChangeExtension(path, ".ucas");
            if (!File.Exists(ucasPath))
            {
                Console.Error.WriteLine("DISCOVERY_SKIP: UTOC has no sibling UCAS: " + path);
                continue;
            }
        }
        else if (!extension.Equals(".pak", StringComparison.OrdinalIgnoreCase))
        {
            throw new ArgumentException("Only .pak and .utoc container files are supported: " + path);
        }

        valid.Add(path);
    }

    return valid;
}

static List<IAesVfsReader> GetReaders(DefaultFileProvider provider) =>
    provider.MountedVfs
        .Concat(provider.UnloadedVfs)
        .GroupBy(reader => NormalizePhysicalPath(reader.Path), StringComparer.OrdinalIgnoreCase)
        .Select(group => group.First())
        .ToList();

static bool SamePhysicalPath(string left, string right) =>
    NormalizePhysicalPath(left).Equals(NormalizePhysicalPath(right), StringComparison.OrdinalIgnoreCase);

static string NormalizePhysicalPath(string path) => Path.GetFullPath(path);

static Dictionary<string, string> ReadKeyMappings(string path)
{
    if (!File.Exists(path))
        throw new FileNotFoundException("AES mapping file not found", path);

    var result = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
    var lineNumber = 0;
    foreach (var rawLine in File.ReadLines(path))
    {
        lineNumber++;
        var line = rawLine.Trim();
        if (line.Length == 0 || line.StartsWith('#') || line.StartsWith(';'))
            continue;

        var match = Regex.Match(
            line,
            @"^(?<guid>[0-9A-Fa-f]{32})\s*=\s*(?<key>[0-9A-Fa-f]{64})$");

        if (!match.Success)
            throw new InvalidDataException("Malformed AES mapping at line " + lineNumber + ".");

        var guid = match.Groups["guid"].Value.ToUpperInvariant();
        var key = match.Groups["key"].Value.ToUpperInvariant();
        if (!result.TryAdd(guid, key))
            throw new InvalidDataException("Duplicate AES GUID at line " + lineNumber + ": " + guid);
    }

    return result;
}

static string ApplyDefaultKey(
    DefaultFileProvider provider,
    IReadOnlyDictionary<string, string> mappings,
    string? validationContainer)
{
    if (!mappings.TryGetValue(ToolConstants.ZeroGuidText, out var key))
        return "NOT_PRESENT_IN_KEY_FILE";

    if (validationContainer is null)
        return "NOT_SUBMITTED: provide --default-key-check-container to validate it first";

    var matches = GetReaders(provider)
        .OfType<IoStoreReader>()
        .Where(reader => SamePhysicalPath(reader.Path, validationContainer))
        .ToArray();

    if (matches.Length != 1)
        return "NOT_SUBMITTED: exact validation UTOC reader count=" + matches.Length;

    var reader = matches[0];
    var zeroGuid = new FGuid(0);
    if (!reader.IsEncrypted || reader.EncryptionKeyGuid != zeroGuid || !reader.HasDirectoryIndex)
        return "NOT_SUBMITTED: validation container metadata did not match encrypted zero-GUID IoStore";

    if (!reader.TestAesKey(new FAesKey(key)))
        return "VALIDATION_FAILED: exact container directory-index test failed";

    var mounted = provider.SubmitKey(zeroGuid, new FAesKey(key));
    return "VALIDATED_AND_SUBMITTED; newly mounted readers=" + mounted;
}

static List<string> ApplyMountedPayloadKeys(
    DefaultFileProvider provider,
    IReadOnlyDictionary<string, string> mappings,
    bool defaultKeyValidated)
{
    var assignments = new List<string>();

    foreach (var reader in provider.MountedVfs
        .Where(reader => reader.EncryptedFileCount > 0)
        .OrderBy(reader => reader.Name, StringComparer.OrdinalIgnoreCase)
        .ThenBy(reader => reader.Path, StringComparer.OrdinalIgnoreCase))
    {
        var guid = reader.EncryptionKeyGuid.ToString().ToUpperInvariant();
        if (guid.Equals(ToolConstants.ZeroGuidText, StringComparison.OrdinalIgnoreCase) &&
            !defaultKeyValidated)
            continue;

        if (!mappings.TryGetValue(guid, out var keyBytes))
            continue;

        // CUE4Parse SubmitKeysAsync only visits unloaded VFS readers. A PAK can
        // mount with a plaintext index while its individual file payloads are
        // encrypted; those already-mounted readers need the matching AES key
        // assigned explicitly before GameFile.Read().
        reader.AesKey = new FAesKey(keyBytes);
        assignments.Add(
            reader.Name + " | GUID=" + guid +
            " | encrypted files=" + reader.EncryptedFileCount +
            " | " + reader.Path);
    }

    return assignments;
}

static void PrintContainers(DefaultFileProvider provider)
{
    Console.WriteLine("STATUS\tNAME\tGUID\tENCRYPTED\tDIRECTORY_INDEX\tFILES\tENCRYPTED_FILES\tREAD_ORDER\tPATH");
    foreach (var reader in GetReaders(provider).OrderBy(item => item.Name, StringComparer.OrdinalIgnoreCase))
    {
        var status = provider.MountedVfs.Contains(reader) ? "MOUNTED" : "UNLOADED";
        Console.WriteLine(string.Join("\t",
            status,
            reader.Name,
            reader.EncryptionKeyGuid,
            reader.IsEncrypted,
            reader.HasDirectoryIndex,
            reader.FileCount,
            reader.EncryptedFileCount,
            reader.ReadOrder,
            reader.Path));
    }
}

static IEnumerable<FileRecord> EnumerateMountedFiles(DefaultFileProvider provider)
{
    foreach (var reader in provider.MountedVfs)
    {
        foreach (var file in reader.Files.Values)
            yield return new FileRecord(reader, file);
    }
}

static IEnumerable<FileRecord> FilterFiles(
    IEnumerable<FileRecord> records,
    ToolOptions options)
{
    var matches = options.Matches;
    var paths = options.ExactPaths.Select(NormalizeVirtualPath).ToArray();
    var extensions = options.Extensions
        .Select(value => value.Trim().TrimStart('.'))
        .Where(value => value.Length > 0)
        .ToHashSet(StringComparer.OrdinalIgnoreCase);

    return records.Where(record =>
    {
        var path = NormalizeVirtualPath(record.File.Path);
        var source = record.Reader.Name + " " + record.Reader.Path;

        if (matches.Count > 0 &&
            !matches.Any(value => path.Contains(value, StringComparison.OrdinalIgnoreCase)))
            return false;

        if (paths.Length > 0 && !paths.Contains(path, StringComparer.OrdinalIgnoreCase))
            return false;

        if (extensions.Count > 0 && !extensions.Contains(record.File.Extension))
            return false;

        if (options.SourceFilter is not null &&
            !source.Contains(options.SourceFilter, StringComparison.OrdinalIgnoreCase))
            return false;

        return true;
    });
}

static void PrintFiles(DefaultFileProvider provider, ToolOptions options)
{
    var selected = FilterFiles(EnumerateMountedFiles(provider), options)
        .OrderBy(record => record.Reader.Name, StringComparer.OrdinalIgnoreCase)
        .ThenBy(record => record.File.Path, StringComparer.OrdinalIgnoreCase)
        .ToArray();

    var limit = options.All ? int.MaxValue : options.Limit;
    Console.WriteLine("SOURCE\tEXTENSION\tBYTES\tENCRYPTED\tCOMPRESSION\tVIRTUAL_PATH");

    foreach (var record in selected.Take(limit))
    {
        Console.WriteLine(string.Join("\t",
            record.Reader.Name,
            record.File.Extension,
            record.File.Size,
            record.File.IsEncrypted,
            record.File.CompressionMethod,
            record.File.Path));
    }

    Console.WriteLine();
    Console.WriteLine("Matching files: " + selected.Length);
    Console.WriteLine("Displayed files: " + Math.Min(selected.Length, limit));
    if (selected.Length > limit)
        Console.WriteLine("More results are available; increase --limit or use --all.");
}

static void SearchFiles(
    DefaultFileProvider provider,
    ToolOptions options,
    int aesMappingCount,
    string defaultKeyStatus,
    IReadOnlyList<string> mountedPayloadKeyAssignments)
{
    List<string> terms = [];
    var termComparer = options.CaseSensitive ? StringComparer.Ordinal : StringComparer.OrdinalIgnoreCase;
    Regex? regex = null;

    if (!string.IsNullOrWhiteSpace(options.RegexPattern))
    {
        var regexOptions = RegexOptions.CultureInvariant;
        if (!options.CaseSensitive)
            regexOptions |= RegexOptions.IgnoreCase;

        regex = new Regex(
            options.RegexPattern,
            regexOptions,
            TimeSpan.FromSeconds(2));

        if (regex.Match("").Success && regex.Match("").Length == 0)
            throw new ArgumentException("The search regex must not match an empty string.");
    }
    else
    {
        var input = options.SearchTermsInput;
        if (input is null)
        {
            Console.Write("Введите строки для поиска через | (пример: primer1|primer2|primer3): ");
            input = Console.ReadLine();
        }

        terms = (input ?? "")
            .Split('|', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
            .Where(term => term.Length > 0)
            .Distinct(termComparer)
            .ToList();

        if (terms.Count == 0)
            throw new ArgumentException("No search terms were entered. Separate literal terms with '|'.");
    }

    if (!options.EncodingMode.Equals("raw", StringComparison.OrdinalIgnoreCase) &&
        !options.EncodingMode.Equals("utf16le", StringComparison.OrdinalIgnoreCase) &&
        !options.EncodingMode.Equals("both", StringComparison.OrdinalIgnoreCase))
        throw new ArgumentException("--encoding must be raw, utf16le, or both.");

    var selected = FilterFiles(EnumerateMountedFiles(provider), options)
        .OrderBy(record => record.Reader.Name, StringComparer.OrdinalIgnoreCase)
        .ThenBy(record => record.File.Path, StringComparer.OrdinalIgnoreCase)
        .ToArray();

    var repositoryRoot = FindSpTry2Root();
    var reportsDirectory = Path.Combine(repositoryRoot, "reports");
    if (!Directory.Exists(reportsDirectory))
        throw new DirectoryNotFoundException("The existing SpTry2 reports directory is missing: " + reportsDirectory);

    var reportPath = options.ReportPath is null
        ? Path.Combine(reportsDirectory, "UEContainerSearch_" + DateTime.Now.ToString("yyyyMMdd_HHmmss_fff") + ".txt")
        : Path.GetFullPath(options.ReportPath);
    EnsurePathInsideRoot(repositoryRoot, reportPath);

    var reportParent = Path.GetDirectoryName(reportPath);
    if (reportParent is null || !Directory.Exists(reportParent))
        throw new DirectoryNotFoundException("Search report parent directory must already exist: " + reportParent);
    if (File.Exists(reportPath))
        throw new IOException("Refusing to overwrite an existing search report: " + reportPath);

    var filesScanned = 0;
    var filesMatched = 0;
    long totalMatches = 0;
    var skippedBySize = 0;
    var readErrors = 0;
    var termMatchCounts = terms.ToDictionary(term => term, _ => 0L, termComparer);
    var comparison = options.CaseSensitive ? StringComparison.Ordinal : StringComparison.OrdinalIgnoreCase;

    using var reportStream = new FileStream(reportPath, FileMode.CreateNew, FileAccess.Write, FileShare.None);
    using var writer = new StreamWriter(reportStream, new UTF8Encoding(false));

    void Add(string value = "") => writer.WriteLine(value);

    Add("UE CONTAINER CONTENT SEARCH");
    Add("===========================");
    Add("Generated: " + DateTimeOffset.Now.ToString("yyyy-MM-dd HH:mm:ss zzz"));
    Add("Game profile: " + options.Game);
    Add("Search mode: " + (regex is null ? "literal terms separated by | (OR)" : "regular expression"));
    Add("Search terms: " + (regex is null ? string.Join(" | ", terms.Select(EscapeSearchValue)) : EscapeSearchValue(options.RegexPattern!)));
    Add("Case-sensitive: " + options.CaseSensitive);
    Add("Encoding views: " + options.EncodingMode);
    Add("AES mappings loaded: " + aesMappingCount + " (key bytes are never printed)");
    Add("Zero-GUID Default key: " + defaultKeyStatus);
    Add("Mounted readers assigned AES for encrypted payloads: " + mountedPayloadKeyAssignments.Count);
    foreach (var assignment in mountedPayloadKeyAssignments)
        Add("PAYLOAD_AES_ASSIGNED | " + assignment);
    Add("Mounted containers: " + provider.MountedVfs.Count);
    Add("Unloaded containers: " + provider.UnloadedVfs.Count + " (not searched)");
    Add("Selected mounted files: " + selected.Length);
    Add("Maximum uncompressed file size: " + options.MaxFileBytes + " bytes");
    Add("Search input: GameFile.Read() payloads after CUE4Parse decryption/decompression");
    Add("Byte offsets refer to the decoded/decompressed file payload, not physical .ucas/.pak offsets.");
    Add("Every matching occurrence is written below; RAW and UTF16LE are reported as separate views.");
    Add("");

    Console.WriteLine("Поиск запущен. Все совпадения записываются в:");
    Console.WriteLine(reportPath);
    Console.WriteLine("Файлов-кандидатов: " + selected.Length);

    foreach (var record in selected)
    {
        if (record.File.Size > options.MaxFileBytes)
        {
            skippedBySize++;
            Add("SKIP_SIZE_LIMIT: " + record.Reader.Name + " | " + record.File.Path +
                " | declared bytes=" + record.File.Size);
            continue;
        }

        try
        {
            var bytes = record.File.Read();
            if (bytes.LongLength > options.MaxFileBytes)
            {
                skippedBySize++;
                Add("SKIP_SIZE_LIMIT_AFTER_READ: " + record.Reader.Name + " | " + record.File.Path +
                    " | actual bytes=" + bytes.LongLength);
                continue;
            }

            filesScanned++;
            long fileHitCount = 0;

            void EmitHit(string viewName, int characterIndex, int bytesPerCharacter, string value)
            {
                var byteOffset = checked((long)characterIndex * bytesPerCharacter);
                Add("HIT | container=" + EscapeSearchValue(record.Reader.Name) +
                    " | source=" + EscapeSearchValue(record.Reader.Path) +
                    " | virtual_path=" + EscapeSearchValue(record.File.Path) +
                    " | view=" + viewName +
                    " | byte_offset=0x" + byteOffset.ToString("X") +
                    " (" + byteOffset + ")" +
                    " | value=" + EscapeSearchValue(value));

                fileHitCount++;
                totalMatches++;
                if (termMatchCounts.ContainsKey(value))
                    termMatchCounts[value]++;
            }

            void ScanView(string content, string viewName, int bytesPerCharacter)
            {
                if (regex is not null)
                {
                    foreach (Match match in regex.Matches(content))
                        EmitHit(viewName, match.Index, bytesPerCharacter, match.Value);

                    return;
                }

                foreach (var term in terms)
                {
                    var searchFrom = 0;
                    while (searchFrom <= content.Length - term.Length)
                    {
                        var foundAt = content.IndexOf(term, searchFrom, comparison);
                        if (foundAt < 0)
                            break;

                        EmitHit(viewName, foundAt, bytesPerCharacter, term);
                        // Advance by one character so overlapping occurrences are retained.
                        searchFrom = foundAt + 1;
                    }
                }
            }

            if (options.EncodingMode.Equals("raw", StringComparison.OrdinalIgnoreCase) ||
                options.EncodingMode.Equals("both", StringComparison.OrdinalIgnoreCase))
                ScanView(Encoding.Latin1.GetString(bytes), "RAW", 1);

            if (options.EncodingMode.Equals("utf16le", StringComparison.OrdinalIgnoreCase) ||
                options.EncodingMode.Equals("both", StringComparison.OrdinalIgnoreCase))
                ScanView(Encoding.Unicode.GetString(bytes), "UTF16LE", 2);

            if (fileHitCount > 0)
            {
                filesMatched++;
                Add("END_FILE_HITS | virtual_path=" + EscapeSearchValue(record.File.Path) +
                    " | hit_count=" + fileHitCount);
                Add("");
            }
        }
        catch (Exception exception)
        {
            readErrors++;
            Add("SEARCH_ERROR: " + record.Reader.Name + " | " + record.File.Path +
                " | " + exception.GetType().Name + ": " + exception.Message);
        }
    }

    Add("UNLOADED CONTAINERS (not searched; key bytes omitted)");
    foreach (var reader in provider.UnloadedVfs.OrderBy(item => item.Name, StringComparer.OrdinalIgnoreCase))
        Add(reader.Name + " | GUID=" + reader.EncryptionKeyGuid + " | " + reader.Path);
    Add("");
    Add("SUMMARY");
    Add("-------");
    Add("Files selected: " + selected.Length);
    Add("Files read successfully: " + filesScanned);
    Add("Files with matches: " + filesMatched);
    Add("Total matching occurrences across encoding views: " + totalMatches);
    foreach (var item in termMatchCounts)
        Add("TERM_HITS | " + EscapeSearchValue(item.Key) + " | " + item.Value);
    Add("Skipped by size limit: " + skippedBySize);
    Add("Read/search errors: " + readErrors);
    Add("Report: " + reportPath);

    writer.Flush();
    Console.WriteLine();
    Console.WriteLine("Поиск завершён.");
    Console.WriteLine("Файлов прочитано: " + filesScanned);
    Console.WriteLine("Файлов с совпадениями: " + filesMatched);
    Console.WriteLine("Все совпадения (с учётом RAW/UTF16LE): " + totalMatches);
    Console.WriteLine("Пропущено по размеру: " + skippedBySize);
    Console.WriteLine("Ошибок чтения: " + readErrors);
    Console.WriteLine("SEARCH_REPORT: " + reportPath);
}

static string EscapeSearchValue(string value)
{
    var builder = new StringBuilder();
    foreach (var character in value)
    {
        switch (character)
        {
            case '\\':
                builder.Append("\\\\");
                break;
            case '"':
                builder.Append("\\\"");
                break;
            case '\r':
                builder.Append("\\r");
                break;
            case '\n':
                builder.Append("\\n");
                break;
            case '\t':
                builder.Append("\\t");
                break;
            default:
                if (char.IsControl(character))
                    builder.Append("\\u").Append(((int)character).ToString("X4"));
                else
                    builder.Append(character);
                break;
        }
    }
    return "\"" + builder + "\"";
}

static string FormatRawMatch(string value)
{
    var builder = new StringBuilder();
    foreach (var character in value)
    {
        var valueByte = (byte)character;
        if (valueByte >= 0x20 && valueByte <= 0x7E)
            builder.Append((char)valueByte);
        else
            builder.Append("\\x").Append(valueByte.ToString("X2"));
    }
    return builder.ToString();
}

static string FormatTextMatch(string value)
{
    var builder = new StringBuilder();
    foreach (var character in value)
    {
        if (char.IsControl(character))
            builder.Append("\\u").Append(((int)character).ToString("X4"));
        else
            builder.Append(character);
    }
    return builder.ToString();
}

static void ExtractFiles(DefaultFileProvider provider, ToolOptions options)
{
    if (options.ExactPaths.Count == 0 && options.Matches.Count == 0)
        throw new ArgumentException("extract requires --path <exact-virtual-path> or --match <substring>.");

    if (options.OutputDirectory is null)
        throw new ArgumentException("extract requires --out-dir <existing-directory>.");

    var repositoryRoot = FindSpTry2Root();
    var outputDirectory = Path.GetFullPath(options.OutputDirectory);
    if (!Directory.Exists(outputDirectory))
        throw new DirectoryNotFoundException("Output directory must already exist: " + outputDirectory);

    EnsurePathInsideRoot(repositoryRoot, outputDirectory);

    var selected = FilterFiles(EnumerateMountedFiles(provider), options)
        .OrderBy(record => record.File.Path, StringComparer.OrdinalIgnoreCase)
        .ThenBy(record => record.Reader.Name, StringComparer.OrdinalIgnoreCase)
        .ToArray();

    if (selected.Length == 0)
        throw new FileNotFoundException("No mounted virtual files matched the extraction filters.");

    var duplicateVirtualPaths = selected
        .GroupBy(record => NormalizeVirtualPath(record.File.Path), StringComparer.OrdinalIgnoreCase)
        .Where(group => group.Count() > 1)
        .ToArray();

    if (duplicateVirtualPaths.Length > 0)
    {
        Console.Error.WriteLine("AMBIGUOUS_VIRTUAL_PATHS: the same path exists in multiple mounted containers.");
        foreach (var group in duplicateVirtualPaths)
        {
            Console.Error.WriteLine("  " + group.Key);
            foreach (var record in group)
                Console.Error.WriteLine("    " + record.Reader.Name + " | " + record.Reader.Path);
        }
        throw new InvalidOperationException("Add --source to choose one source container; no files were extracted.");
    }

    var outputNames = selected
        .Select(record => SafeFileName(Path.GetFileName(NormalizeVirtualPath(record.File.Path))))
        .ToArray();

    var collisions = outputNames
        .GroupBy(name => name, StringComparer.OrdinalIgnoreCase)
        .Where(group => group.Count() > 1)
        .ToArray();

    if (collisions.Length > 0)
        throw new InvalidOperationException("Output filename collision: " + string.Join(", ", collisions.Select(group => group.Key)));

    var existing = outputNames
        .Select(name => Path.Combine(outputDirectory, name))
        .Where(File.Exists)
        .ToArray();

    if (existing.Length > 0)
        throw new IOException("Refusing to overwrite existing output: " + string.Join(", ", existing));

    Console.WriteLine("EXTRACTION");
    Console.WriteLine("----------");
    Console.WriteLine("Destination directory: " + outputDirectory);
    Console.WriteLine("Files selected: " + selected.Length);
    Console.WriteLine("Maximum uncompressed file size: " + options.MaxFileBytes + " bytes");
    Console.WriteLine("Existing files will never be overwritten.");
    Console.WriteLine();

    var successes = 0;
    var failures = 0;
    var skippedBySize = 0;

    for (var index = 0; index < selected.Length; index++)
    {
        var record = selected[index];
        var destination = Path.Combine(outputDirectory, outputNames[index]);
        var created = false;

        if (record.File.Size > options.MaxFileBytes)
        {
            Console.Error.WriteLine(
                "EXTRACT_SKIPPED_SIZE_LIMIT: " + record.File.Path +
                " | declared bytes=" + record.File.Size +
                " | limit=" + options.MaxFileBytes);
            skippedBySize++;
            continue;
        }

        try
        {
            // GameFile.Read() returns the file payload through CUE4Parse
            // (including the required decompression/decryption handling).
            var bytes = record.File.Read();
            if (bytes.LongLength > options.MaxFileBytes)
            {
                Console.Error.WriteLine(
                    "EXTRACT_SKIPPED_SIZE_LIMIT_AFTER_READ: " + record.File.Path +
                    " | actual bytes=" + bytes.LongLength +
                    " | limit=" + options.MaxFileBytes);
                skippedBySize++;
                continue;
            }

            using (var stream = new FileStream(
                destination,
                FileMode.CreateNew,
                FileAccess.Write,
                FileShare.None))
            {
                created = true;
                stream.Write(bytes, 0, bytes.Length);
            }

            var digest = Convert.ToHexString(SHA256.HashData(bytes));
            Console.WriteLine("EXTRACTED: " + record.File.Path);
            Console.WriteLine("  SOURCE: " + record.Reader.Name + " | " + record.Reader.Path);
            Console.WriteLine("  BYTES: " + bytes.Length);
            Console.WriteLine("  SHA256: " + digest);
            Console.WriteLine("  OUTPUT: " + destination);
            successes++;
        }
        catch (Exception exception)
        {
            if (created && File.Exists(destination))
            {
                try { File.Delete(destination); }
                catch { /* Preserve the original extraction error. */ }
            }

            failures++;
            Console.Error.WriteLine(
                "EXTRACT_ERROR: " + record.File.Path + " | " +
                exception.GetType().Name + ": " + exception.Message);
        }
    }

    Console.WriteLine();
    Console.WriteLine("Extracted successfully: " + successes);
    Console.WriteLine("Skipped by size limit: " + skippedBySize);
    Console.WriteLine("Failed: " + failures);
}

static string FindSpTry2Root()
{
    var starts = new[] { Environment.CurrentDirectory, AppContext.BaseDirectory };
    foreach (var start in starts)
    {
        var current = new DirectoryInfo(Path.GetFullPath(start));
        while (current is not null)
        {
            if (File.Exists(Path.Combine(current.FullName, "RULES.md")) &&
                File.Exists(Path.Combine(current.FullName, "tools", "check.py")))
                return current.FullName;

            current = current.Parent;
        }
    }

    throw new DirectoryNotFoundException(
        "Could not locate the SpTry2 root (expected RULES.md and tools/check.py above the running tool).");
}

static void EnsurePathInsideRoot(string root, string path)
{
    var relative = Path.GetRelativePath(root, path);
    if (Path.IsPathRooted(relative) ||
        relative.Equals("..", StringComparison.Ordinal) ||
        relative.StartsWith(".." + Path.DirectorySeparatorChar, StringComparison.Ordinal))
        throw new InvalidOperationException("Extraction output must remain inside SpTry2: " + path);
}

static string NormalizeVirtualPath(string path) =>
    path.Replace('\\', '/').TrimStart('/');

static string SafeFileName(string value)
{
    var invalid = Path.GetInvalidFileNameChars().ToHashSet();
    var safe = new string(value.Select(character =>
        invalid.Contains(character) ? '_' : character).ToArray());

    safe = safe.Trim();
    return safe.Length == 0 ? "extracted_file.bin" : safe;
}

static ToolOptions ParseOptions(string[] arguments)
{
    var options = new ToolOptions();
    if (arguments.Any(value => value.Equals("--help", StringComparison.OrdinalIgnoreCase) ||
                               value.Equals("-h", StringComparison.OrdinalIgnoreCase)))
    {
        options.ShowHelp = true;
        return options;
    }

    var commandIndex = Array.FindIndex(arguments, value =>
        value.Equals("containers", StringComparison.OrdinalIgnoreCase) ||
        value.Equals("files", StringComparison.OrdinalIgnoreCase) ||
        value.Equals("search", StringComparison.OrdinalIgnoreCase) ||
        value.Equals("extract", StringComparison.OrdinalIgnoreCase));

    if (commandIndex < 0)
        throw new ArgumentException("Specify one command: containers, files, search, or extract. Use --help for usage.");

    options.Command = arguments[commandIndex].ToLowerInvariant();

    for (var index = 0; index < commandIndex; index++)
    {
        var option = arguments[index];
        switch (option)
        {
            case "--game":
                options.Game = ReadOptionValue(arguments, ref index, option);
                break;
            case "--container":
                options.ContainerPaths.Add(Path.GetFullPath(ReadOptionValue(arguments, ref index, option)));
                break;
            case "--container-dir":
                options.ContainerDirectories.Add(Path.GetFullPath(ReadOptionValue(arguments, ref index, option)));
                break;
            case "--keys":
                options.KeysFile = Path.GetFullPath(ReadOptionValue(arguments, ref index, option));
                break;
            case "--default-key-check-container":
                options.DefaultKeyCheckContainer = Path.GetFullPath(ReadOptionValue(arguments, ref index, option));
                break;
            case "--recursive":
                options.Recursive = true;
                break;
            case "--read-script-data":
                options.ReadScriptData = true;
                break;
            default:
                throw new ArgumentException("Unknown global option: " + option);
        }
    }

    for (var index = commandIndex + 1; index < arguments.Length; index++)
    {
        var option = arguments[index];
        switch (option)
        {
            case "--terms":
                options.SearchTermsInput = ReadOptionValue(arguments, ref index, option);
                break;
            case "--regex":
                options.RegexPattern = ReadOptionValue(arguments, ref index, option);
                break;
            case "--encoding":
                options.EncodingMode = ReadOptionValue(arguments, ref index, option);
                break;
            case "--case-sensitive":
                options.CaseSensitive = true;
                break;
            case "--report":
                options.ReportPath = ReadOptionValue(arguments, ref index, option);
                break;
            case "--match":
                options.Matches.Add(ReadOptionValue(arguments, ref index, option));
                break;
            case "--path":
                options.ExactPaths.Add(ReadOptionValue(arguments, ref index, option));
                break;
            case "--extension":
                options.Extensions.AddRange(
                    ReadOptionValue(arguments, ref index, option)
                        .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries));
                break;
            case "--source":
                options.SourceFilter = ReadOptionValue(arguments, ref index, option);
                break;
            case "--limit":
                if (!int.TryParse(ReadOptionValue(arguments, ref index, option), out var limit) || limit < 1)
                    throw new ArgumentException("--limit must be a positive integer.");
                options.Limit = limit;
                break;
            case "--all":
                options.All = true;
                break;
            case "--out-dir":
                options.OutputDirectory = Path.GetFullPath(ReadOptionValue(arguments, ref index, option));
                break;
            case "--max-bytes":
                if (!long.TryParse(ReadOptionValue(arguments, ref index, option), out var maxBytes) || maxBytes < 1)
                    throw new ArgumentException("--max-bytes must be a positive integer.");
                options.MaxFileBytes = maxBytes;
                break;
            default:
                throw new ArgumentException("Unknown command option: " + option);
        }
    }

    return options;
}

static string ReadOptionValue(string[] arguments, ref int index, string option)
{
    if (index + 1 >= arguments.Length || arguments[index + 1].StartsWith("--", StringComparison.Ordinal))
        throw new ArgumentException("Missing value for " + option);

    index++;
    return arguments[index];
}

static void PrintUsage()
{
    Console.WriteLine("""
UE Container Tool — CUE4Parse container inventory, content search and extraction

Global options (before the command):
  --game <EGame>                 Required profile, e.g. GAME_SilverPalace
  --container <file>             Add one .pak or .utoc; repeatable
  --container-dir <directory>    Discover .pak/.utoc in a directory; repeatable
  --recursive                    Include nested directories in container discovery
  --keys <file>                  GUID = 64-hex AES mapping file; counts are dynamic
  --default-key-check-container <utoc>
                                 Validate the zero-GUID key against this exact UTOC
                                 before submitting it to the provider
  --read-script-data             Ask CUE4Parse to read script data

Commands:
  containers
      List mounted and unloaded containers and their encryption/index metadata.

  files [--match <text>] [--path <virtual-path>] [--extension <ext[,ext...]>]
        [--source <container-substring>] [--limit <n> | --all]
      List indexed files from mounted containers. Filters may be combined.

  search [--terms <term1|term2|...> | --regex <pattern>]
         [--encoding raw|utf16le|both] [--case-sensitive]
         [--match <path-substring>] [--path <virtual-path>] [--extension <ext[,ext...]>]
         [--source <container-substring>] [--max-bytes <n>] [--report <existing-path>]
      Without --terms or --regex, asks for literal search terms separated by |.
      Every occurrence of every term is saved, including overlapping occurrences.
      RAW and UTF16LE matches are recorded separately with decoded-payload byte offsets.
      The report is written under the existing SpTry2 reports/ directory by default.
      Files larger than the configured size limit are skipped and listed in the report.

  extract (--path <virtual-path> | --match <text>) [--extension <ext[,ext...]>]
          [--source <container-substring>] --out-dir <existing-SpTry2-directory>
          [--max-bytes <n>]
      Extract selected files without overwriting. Output is flattened to basenames;
      duplicate virtual paths or output names are rejected. Files larger than 50 MiB
      are skipped by default; --max-bytes sets a positive byte limit.

Examples:
  dotnet run --project tools/ue_container_tool.csproj -- \
    --game GAME_SilverPalace \
    --container "$APP/pakchunk0-tabledata-iosclient.pak" \
    --container "$APP/pakchunk0-extern-iosclient.utoc" \
    --keys "$HOME/neznay/archive/data/AES_Key.txt" \
    --default-key-check-container "$APP/pakchunk0-extern-iosclient.utoc" \
    files --match p_collectiontable.data

  dotnet run --project tools/ue_container_tool.csproj -- \
    --game GAME_SilverPalace \
    --container "$APP/pakchunk0-tabledata-iosclient.pak" \
    --container "$APP/pakchunk0-extern-iosclient.utoc" \
    --keys "$HOME/neznay/archive/data/AES_Key.txt" \
    --default-key-check-container "$APP/pakchunk0-extern-iosclient.utoc" \
    extract --path SilverPalace/Content/TableData/Binary/Client/p_collectiontable.data \
    --out-dir "$HOME/SpTry2/game-data/collections"

Notes:
  - The tool reads containers and game files; it never modifies source containers.
  - CUE4Parse returns file payloads, not the encrypted/compressed on-disk byte ranges.
  - Search and extraction use GameFile.Read(), which loads a whole file into memory.
    Files above the default 50 MiB limit are skipped before reading; --max-bytes
    changes this limit. The returned payload size is checked again after reading.
  - Search scans decoded/decompressed payloads from mounted containers, not raw encrypted
    byte ranges inside .ucas/.pak files. Unmounted containers and size-skipped files are
    listed in the report so their contents are not mistaken for a negative result.
  - After mounting, AES mappings are also assigned to already-mounted readers that contain
    encrypted file payloads. This covers PAKs whose index is plaintext but whose entries
    are encrypted; the zero-GUID Default key is assigned only after exact UTOC validation.
  - Interactive search accepts literal terms separated by | and writes every occurrence
    to the report; --regex remains available for advanced regular-expression searches.
  - Search reports are written under the existing SpTry2 reports/ directory by default.
  - Extraction output must be an existing directory inside the SpTry2 checkout.
  - Existing output files are never overwritten.
""");
}

sealed class FileRecord(IAesVfsReader reader, GameFile file)
{
    public IAesVfsReader Reader { get; } = reader;
    public GameFile File { get; } = file;
}

sealed class ToolOptions
{
    public bool ShowHelp { get; set; }
    public string Command { get; set; } = "";
    public string Game { get; set; } = "";
    public List<string> ContainerPaths { get; } = [];
    public List<string> ContainerDirectories { get; } = [];
    public string? KeysFile { get; set; }
    public string? DefaultKeyCheckContainer { get; set; }
    public bool Recursive { get; set; }
    public bool ReadScriptData { get; set; }
    public string? SearchTermsInput { get; set; }
    public string? RegexPattern { get; set; }
    public string EncodingMode { get; set; } = "both";
    public bool CaseSensitive { get; set; }
    public string? ReportPath { get; set; }
    public List<string> Matches { get; } = [];
    public List<string> ExactPaths { get; } = [];
    public List<string> Extensions { get; } = [];
    public string? SourceFilter { get; set; }
    public int Limit { get; set; } = 200;
    public bool All { get; set; }
    public string? OutputDirectory { get; set; }
    public long MaxFileBytes { get; set; } = 50L * 1024 * 1024;
}

static class ToolConstants
{
    public const string ZeroGuidText = "00000000000000000000000000000000";
}
