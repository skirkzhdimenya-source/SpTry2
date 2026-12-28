using System;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;
using System.Globalization;
using System.Collections;
using System.Collections.Generic;
using System.Reflection;
using CUE4Parse.Encryption.Aes;
using CUE4Parse.FileProvider;
using CUE4Parse.UE4.Assets.Exports;
using CUE4Parse.UE4.Assets.Exports.Engine;
using CUE4Parse.UE4.Kismet;
using CUE4Parse.UE4.Objects.Core.Misc;
using CUE4Parse.UE4.Objects.Engine;
using CUE4Parse.UE4.Objects.UObject;
using CUE4Parse.UE4.Versions;

var home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
var documents = Path.Combine(home, "Library", "Containers", "com.elementagames.silverpalace.apple", "Data", "Documents", "SilverPalace");
var activePakDir = Path.Combine(documents, "PersistentDownloadDir", "Paks", "Normal-1.0.0.1-005");
var playCoverPakRoot = Path.Combine(home, "Library", "Containers", "io.playcover.PlayCover", "Applications", "com.elementagames.silverpalace.apple.app", "cookeddata", "silverpalace", "content", "paks");
var globalUtoc = Path.Combine(playCoverPakRoot, "global.utoc");
var aesFile = "/tmp/SilverPalace_AES_Key_All342.txt";
var bpAssetPath = "/Game/ArtRes/EnvRes/OpenWorld/PeerageDistrict/Blueprints/RingTower/BP_PD_BLDN_Tower_RingTower_A_MoonPhases";
var outputPath = "/tmp/SilverPalace_RingTower_Blueprint.txt";

foreach (var path in new[] { documents, activePakDir, playCoverPakRoot, globalUtoc, aesFile })
{
    if (!File.Exists(path) && !Directory.Exists(path))
        throw new Exception("Path not found: " + path);
}

var matches = Regex.Matches(
    File.ReadAllText(aesFile),
    @"(?m)^([0-9A-Fa-f]{32})\s*=\s*([0-9A-Fa-f]{64})\s*$"
);

var keys = matches.Cast<Match>()
    .Select(m => new
    {
        Guid = m.Groups[1].Value.ToUpperInvariant(),
        Key = m.Groups[2].Value
    })
    .ToArray();

if (keys.Length != 342 || keys.Select(x => x.Guid).Distinct().Count() != 342)
    throw new Exception($"AES validation failed: entries={keys.Length}, unique={keys.Select(x => x.Guid).Distinct().Count()}");

var utocSet = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

foreach (var root in new[] { documents, playCoverPakRoot })
{
    foreach (var path in Directory.GetFiles(root, "*.utoc", SearchOption.AllDirectories))
        utocSet.Add(Path.GetFullPath(path));
}

var activeUtocs = Directory.GetFiles(activePakDir, "*.utoc", SearchOption.TopDirectoryOnly)
    .Select(Path.GetFullPath)
    .ToHashSet(StringComparer.OrdinalIgnoreCase);

var provider = new DefaultFileProvider(
    activePakDir,
    SearchOption.TopDirectoryOnly,
    new VersionContainer(EGame.GAME_SilverPalace),
    StringComparer.OrdinalIgnoreCase
);

provider.Initialize();
provider.ReadScriptData = true;
provider.RegisterVfs(globalUtoc);

var extraRegistered = 0;

foreach (var path in utocSet)
{
    if (activeUtocs.Contains(path) ||
        path.Equals(Path.GetFullPath(globalUtoc), StringComparison.OrdinalIgnoreCase))
        continue;

    provider.RegisterVfs(path);
    extraRegistered++;
}

var initialMounts = provider.Mount();
var mountedByKeys = 0;

foreach (var entry in keys)
    mountedByKeys += provider.SubmitKey(new FGuid(entry.Guid), new FAesKey(entry.Key));

provider.Mount();

var encoding = new UTF8Encoding(false);

using var writer = new StreamWriter(outputPath, false, encoding);

writer.WriteLine("========== RINGTOWER MOONPHASES BLUEPRINT ==========");
writer.WriteLine($"Asset: {bpAssetPath}");
writer.WriteLine($"AES keys: {keys.Length}");
writer.WriteLine($"UTOC files: {utocSet.Count}");
writer.WriteLine($"Additional UTOCs registered: {extraRegistered}");
writer.WriteLine($"Initial mounts: {initialMounts}");
writer.WriteLine($"VFS mounted by AES keys: {mountedByKeys}");
writer.WriteLine($"Mounted VFS: {provider.MountedVfs.Count}");
writer.WriteLine($"Unloaded VFS: {provider.UnloadedVfs.Count}");
writer.WriteLine($"Virtual files: {provider.Files.Count}");
writer.WriteLine($"ReadScriptData: {provider.ReadScriptData}");
writer.WriteLine();

Console.WriteLine("Loading Blueprint package...");
var package = provider.LoadPackage(bpAssetPath);
var exports = package.GetExports().ToArray();

writer.WriteLine("========== PACKAGE EXPORTS ==========");

foreach (var export in exports)
{
    writer.WriteLine(
        $"{export.GetType().Name} | {export.ExportType} | {export.Name} | {SafePath(export)}"
    );
}

writer.WriteLine();
writer.WriteLine($"Total exports: {exports.Length}");
writer.WriteLine();

var generatedClasses = new Dictionary<string, UBlueprintGeneratedClass>(StringComparer.OrdinalIgnoreCase);

foreach (var blueprint in exports.OfType<UBlueprintCore>())
{
    writer.WriteLine("========== BLUEPRINT CORE ==========");
    writer.WriteLine($"Name: {blueprint.Name}");
    writer.WriteLine($"Path: {SafePath(blueprint)}");

    if (blueprint.GeneratedClass is { IsNull: false } generatedPtr)
    {
        writer.WriteLine($"GeneratedClass index: {generatedPtr.Index}");

        if (generatedPtr.TryLoad<UBlueprintGeneratedClass>(out var generatedClass))
        {
            writer.WriteLine($"GeneratedClass loaded: {SafePath(generatedClass)}");
            generatedClasses[SafePath(generatedClass)] = generatedClass;
        }
        else
        {
            writer.WriteLine("GeneratedClass could not be loaded as UBlueprintGeneratedClass.");
        }
    }
    else
    {
        writer.WriteLine("GeneratedClass reference is null.");
    }

    if (blueprint.SkeletonGeneratedClass is { IsNull: false } skeletonPtr)
    {
        writer.WriteLine($"SkeletonGeneratedClass index: {skeletonPtr.Index}");

        if (skeletonPtr.TryLoad<UObject>(out var skeleton))
            writer.WriteLine($"Skeleton: {skeleton.ExportType} | {SafePath(skeleton)}");
    }

    DumpObject(
        blueprint,
        "BLUEPRINT OBJECT PROPERTIES",
        0,
        2,
        new HashSet<string>(StringComparer.OrdinalIgnoreCase),
        writer
    );

    writer.WriteLine();
}

foreach (var generatedClass in exports.OfType<UBlueprintGeneratedClass>())
    generatedClasses[SafePath(generatedClass)] = generatedClass;

writer.WriteLine("========== GENERATED CLASS COUNT ==========");
writer.WriteLine(generatedClasses.Count.ToString(CultureInfo.InvariantCulture));
writer.WriteLine();

foreach (var generatedClass in generatedClasses.Values)
    DumpGeneratedClass(generatedClass, writer);

writer.Flush();

Console.WriteLine();
Console.WriteLine("Blueprint exports: " + exports.Length);
Console.WriteLine("Generated classes: " + generatedClasses.Count);
Console.WriteLine("Report: " + outputPath);

string SafePath(UObject obj)
{
    try { return obj.GetPathName(); }
    catch { return obj.Name; }
}

object? Member(object? source, string name)
{
    if (source == null)
        return null;

    var type = source.GetType();
    const BindingFlags flags = BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic;

    var property = type.GetProperty(name, flags);

    if (property != null)
    {
        try { return property.GetValue(source); }
        catch { }
    }

    var field = type.GetField(name, flags);

    if (field != null)
    {
        try { return field.GetValue(source); }
        catch { }
    }

    return null;
}

string FormatValue(object? value)
{
    if (value == null)
        return "<null>";

    if (value is FPackageIndex index)
        return $"FPackageIndex({index.Index})";

    if (value is FName name)
        return name.Text;

    if (value is string s)
        return s;

    var type = value.GetType();

    if (type.IsPrimitive || value is decimal)
        return Convert.ToString(value, CultureInfo.InvariantCulture) ?? "";

    if (Member(value, "Text") is { } text)
        return text.ToString() ?? "";

    if (Member(value, "AssetPathName") is { } assetPath)
        return assetPath.ToString() ?? "";

    if (value is IEnumerable sequence && value is not string)
    {
        var items = new List<string>();
        foreach (var item in sequence)
        {
            if (items.Count >= 12)
                break;
            items.Add(FormatValue(item));
        }
        return "[" + string.Join(", ", items) + "]";
    }

    return value.ToString() ?? type.Name;
}

void DumpObject(
    UObject obj,
    string heading,
    int depth,
    int maxDepth,
    HashSet<string> visited,
    StreamWriter output
)
{
    if (depth > maxDepth)
        return;

    var path = SafePath(obj);

    if (!visited.Add(path))
        return;

    output.WriteLine();
    output.WriteLine($"{heading}: {obj.ExportType} | {obj.Class?.Name.Text} | {obj.Name}");
    output.WriteLine($"PATH: {path}");

    foreach (var property in obj.Properties)
    {
        var name = property.Name.Text;
        var propertyType = property.PropertyType.Text;
        var value = Member(property.Tag, "Value");

        output.WriteLine($"  {name} [{propertyType}] = {FormatValue(value)}");

        DumpValue(
            value,
            depth,
            maxDepth,
            visited,
            output
        );
    }

    if (obj.SerializedSparseClassData is { } sparse)
    {
        output.WriteLine("  SERIALIZED SPARSE CLASS DATA:");
        output.WriteLine(sparse.ToString());
    }
}

void DumpValue(
    object? value,
    int depth,
    int maxDepth,
    HashSet<string> visited,
    StreamWriter output
)
{
    if (value == null || depth >= maxDepth)
        return;

    if (value is FPackageIndex packageIndex)
    {
        if (packageIndex.IsNull)
            return;

        if (packageIndex.TryLoad<UObject>(out var target) && target != null)
        {
            output.WriteLine(
                $"    -> REF {target.ExportType} | {target.Class?.Name.Text} | {target.Name} | {SafePath(target)}"
            );

            DumpObject(
                target,
                "REFERENCED OBJECT",
                depth + 1,
                maxDepth,
                visited,
                output
            );
        }
        else
        {
            output.WriteLine($"    -> REF INDEX {packageIndex.Index} unresolved");
        }

        return;
    }

    var nested = Member(value, "Properties") as IEnumerable;

    if (nested != null)
    {
        var count = 0;

        foreach (var item in nested)
        {
            if (item == null || count >= 24)
                break;

            var itemName = Member(item, "Name");
            var itemType = Member(item, "PropertyType");
            var tag = Member(item, "Tag");
            var itemValue = Member(tag, "Value");

            if (itemName != null)
            {
                output.WriteLine(
                    $"    FIELD {FormatValue(itemName)} [{FormatValue(itemType)}] = {FormatValue(itemValue)}"
                );

                DumpValue(
                    itemValue,
                    depth + 1,
                    maxDepth,
                    visited,
                    output
                );
            }

            count++;
        }

        return;
    }

    if (value is IEnumerable sequence && value is not string)
    {
        var count = 0;

        foreach (var item in sequence)
        {
            if (count++ >= 24)
                break;

            DumpValue(
                item,
                depth + 1,
                maxDepth,
                visited,
                output
            );
        }
    }
}

void DumpGeneratedClass(
    UBlueprintGeneratedClass generatedClass,
    StreamWriter output
)
{
    output.WriteLine();
    output.WriteLine("##################################################");
    output.WriteLine("GENERATED CLASS");
    output.WriteLine("##################################################");
    output.WriteLine($"Name: {generatedClass.Name}");
    output.WriteLine($"Path: {SafePath(generatedClass)}");
    output.WriteLine($"Class flags: {generatedClass.ClassFlags}");

    if (!generatedClass.SuperStruct.IsNull &&
        generatedClass.SuperStruct.TryLoad<UObject>(out var super))
    {
        output.WriteLine($"Super: {super.ExportType} | {SafePath(super)}");
    }

    output.WriteLine();
    output.WriteLine("========== CLASS DEFAULT OBJECT ==========");

    var cdoPtr = generatedClass.ClassDefaultObject;

    output.WriteLine($"CDO index: {cdoPtr.Index}");

    if (!cdoPtr.IsNull && cdoPtr.TryLoad<UObject>(out var cdo))
    {
        DumpObject(
            cdo,
            "CLASS DEFAULT OBJECT",
            0,
            3,
            new HashSet<string>(StringComparer.OrdinalIgnoreCase),
            output
        );
    }
    else
    {
        output.WriteLine("CDO could not be loaded.");
    }

    output.WriteLine();
    output.WriteLine("========== COMPONENT TEMPLATES ==========");

    var templateCount = 0;

    foreach (var templatePtr in generatedClass.ComponentTemplates ?? Array.Empty<FPackageIndex?>())
    {
        if (templatePtr is not { IsNull: false } ptr)
            continue;

        templateCount++;
        output.WriteLine($"Template index: {ptr.Index}");

        if (ptr.TryLoad<UObject>(out var template) && template != null)
        {
            DumpObject(
                template,
                "CLASS COMPONENT TEMPLATE",
                0,
                3,
                new HashSet<string>(StringComparer.OrdinalIgnoreCase),
                output
            );
        }
        else
        {
            output.WriteLine("Template reference unresolved.");
        }
    }

    output.WriteLine($"Component template count: {templateCount}");

    output.WriteLine();
    output.WriteLine("========== SIMPLE CONSTRUCTION SCRIPT ==========");

    if (generatedClass.SimpleConstructionScript is { IsNull: false } scsPtr &&
        scsPtr.TryLoad<USimpleConstructionScript>(out var scs))
    {
        output.WriteLine($"SCS: {SafePath(scs)}");
        output.WriteLine($"Root node count: {scs.RootNodes?.Length ?? 0}");
        output.WriteLine($"All node count: {scs.AllNodes?.Length ?? 0}");

        var visitedNodes = new HashSet<int>();

        foreach (var nodePtr in scs.RootNodes ?? Array.Empty<FPackageIndex?>())
        {
            if (nodePtr is { IsNull: false } rootPtr)
                DumpScsNode(rootPtr, 0, visitedNodes, output);
        }

        if (scs.DefaultSceneRootNode is { IsNull: false } defaultRoot)
        {
            output.WriteLine($"DefaultSceneRootNode index: {defaultRoot.Index}");

            if (defaultRoot.TryLoad<USCS_Node>(out var node))
                DumpScsNode(defaultRoot, 0, visitedNodes, output);
        }
    }
    else
    {
        output.WriteLine("SimpleConstructionScript is absent or unresolved.");
    }

    output.WriteLine();
    output.WriteLine("========== INHERITABLE COMPONENT HANDLER ==========");

    if (generatedClass.InheritableComponentHandler is { IsNull: false } handlerPtr &&
        handlerPtr.TryLoad<UObject>(out var handler))
    {
        DumpObject(
            handler,
            "INHERITABLE COMPONENT HANDLER",
            0,
            3,
            new HashSet<string>(StringComparer.OrdinalIgnoreCase),
            output
        );
    }
    else
    {
        output.WriteLine("No inheritable component handler.");
    }

    output.WriteLine();
    output.WriteLine("========== DYNAMIC BINDINGS AND TIMELINES ==========");

    foreach (var ptr in generatedClass.DynamicBindingObjects ?? Array.Empty<FPackageIndex?>())
    {
        if (ptr is not { IsNull: false } bindingPtr)
            continue;

        if (bindingPtr.TryLoad<UObject>(out var binding))
        {
            DumpObject(
                binding,
                "DYNAMIC BINDING",
                0,
                2,
                new HashSet<string>(StringComparer.OrdinalIgnoreCase),
                output
            );
        }
    }

    foreach (var ptr in generatedClass.Timelines ?? Array.Empty<FPackageIndex?>())
    {
        if (ptr is not { IsNull: false } timelinePtr)
            continue;

        if (timelinePtr.TryLoad<UObject>(out var timeline))
        {
            DumpObject(
                timeline,
                "TIMELINE",
                0,
                2,
                new HashSet<string>(StringComparer.OrdinalIgnoreCase),
                output
            );
        }
    }

    output.WriteLine();
    output.WriteLine("========== UBER GRAPH FUNCTION ==========");

    if (generatedClass.UberGraphFunction is { IsNull: false } uberPtr &&
        uberPtr.TryLoad<UFunction>(out var uberFunction))
    {
        DumpFunction(uberFunction, output);
    }
    else
    {
        output.WriteLine("UberGraphFunction is absent or unresolved.");
    }

    output.WriteLine();
    output.WriteLine("========== CLASS FUNCTION MAP ==========");
    output.WriteLine($"Function count: {generatedClass.FuncMap?.Count ?? 0}");

    foreach (var entry in (generatedClass.FuncMap ?? new Dictionary<FName, FPackageIndex>())
                 .OrderBy(x => x.Key.Text))
    {
        output.WriteLine();
        output.WriteLine($"FUNCTION MAP ENTRY: {entry.Key.Text} | index={entry.Value.Index}");

        if (entry.Value.TryLoad<UFunction>(out var function))
        {
            DumpFunction(function, output);
        }
        else
        {
            output.WriteLine("Function export could not be loaded.");
        }
    }

    output.WriteLine();
    output.WriteLine("========== BLUEPRINT PSEUDOCODE ==========");

    try
    {
        output.WriteLine(generatedClass.DecompileBlueprintToPseudo());
    }
    catch (Exception ex)
    {
        output.WriteLine("Decompiler error: " + ex.GetType().Name + ": " + ex.Message);
    }

    output.WriteLine();
}

void DumpScsNode(
    FPackageIndex nodePtr,
    int depth,
    HashSet<int> visited,
    StreamWriter output
)
{
    if (depth > 12 || !visited.Add(nodePtr.Index))
        return;

    var indent = new string(' ', depth * 2);

    if (!nodePtr.TryLoad<USCS_Node>(out var node))
    {
        output.WriteLine($"{indent}SCS node {nodePtr.Index}: unresolved");
        return;
    }

    output.WriteLine();
    output.WriteLine($"{indent}SCS NODE: {node.InternalVariableName.Text}");
    output.WriteLine($"{indent}Path: {SafePath(node)}");
    output.WriteLine($"{indent}Variable GUID: {node.VariableGuid}");

    if (node.ComponentTemplate is { IsNull: false } templatePtr)
    {
        output.WriteLine($"{indent}ComponentTemplate index: {templatePtr.Index}");

        if (templatePtr.TryLoad<UObject>(out var template) && template != null)
        {
            DumpObject(
                template,
                indent + "COMPONENT TEMPLATE",
                0,
                3,
                new HashSet<string>(StringComparer.OrdinalIgnoreCase),
                output
            );
        }
        else
        {
            output.WriteLine($"{indent}Component template unresolved.");
        }
    }

    foreach (var child in node.ChildNodes ?? Array.Empty<FPackageIndex?>())
    {
        if (child is { IsNull: false } childPtr)
            DumpScsNode(childPtr, depth + 1, visited, output);
    }
}

void DumpFunction(UFunction function, StreamWriter output)
{
    output.WriteLine($"Function: {function.Name}");
    output.WriteLine($"Path: {SafePath(function)}");
    output.WriteLine($"Flags: {function.FunctionFlags}");
    output.WriteLine($"ScriptBytecode statements: {function.ScriptBytecode?.Length ?? 0}");

    if (function.EventGraphFunction is { IsNull: false } eventGraphPtr)
    {
        output.WriteLine($"EventGraphFunction index: {eventGraphPtr.Index}");

        if (eventGraphPtr.TryLoad<UFunction>(out var eventGraph))
            output.WriteLine($"EventGraphFunction path: {SafePath(eventGraph)}");
    }

    var statements = function.ScriptBytecode ?? Array.Empty<KismetExpression>();
    var statementCount = 0;

    foreach (var expression in statements)
    {
        if (statementCount++ >= 2500)
        {
            output.WriteLine("Bytecode output capped at 2500 statements.");
            break;
        }

        output.WriteLine(
            $"  [{expression.StatementIndex}] {expression.GetType().Name}: {expression}"
        );

        foreach (var field in expression.GetType().GetFields(BindingFlags.Instance | BindingFlags.Public))
        {
            object? value = null;

            try { value = field.GetValue(expression); }
            catch { }

            if (value == null || field.Name == "StatementIndex")
                continue;

            output.WriteLine($"      {field.Name} = {FormatValue(value)}");
        }
    }
}
