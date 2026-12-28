using Gui;
using Gui.Term;
using System.Collections.Generic;
using System.Text.Json.Serialization;

namespace Gui.Core.Native;

internal sealed class ActionCatalogItem
{
    public string Id { get; set; } = string.Empty;
    public string En { get; set; } = string.Empty;
    public string Zh { get; set; } = string.Empty;
    public string EnVertical { get; set; } = string.Empty;
    public string ZhVertical { get; set; } = string.Empty;
    public string? Group { get; set; }
    public int Scope { get; set; }
    public int Precondition { get; set; }
    public bool InPalette { get; set; }
    public string Hint { get; set; } = string.Empty;
    public string VerticalHint { get; set; } = string.Empty;
}

[JsonSourceGenerationOptions(PropertyNamingPolicy = JsonKnownNamingPolicy.CamelCase)]
[JsonSerializable(typeof(List<ActionCatalogItem>))]
internal sealed partial class ActionCatalogJsonContext : JsonSerializerContext;

internal static class ActionCatalogJsonWriter
{
    private static readonly object Gate = new();

    public static string Write(Language language)
    {
        var items = new List<ActionCatalogItem>();
        lock (Gate)
        {
            Language saved = Strings.Current;
            try
            {
                foreach (ActionInfo info in ActionCatalog.All)
                {
                    var item = new ActionCatalogItem
                    {
                        Id = info.Id,
                        Group = info.Group?.ToString().ToLowerInvariant(),
                        Scope = (int)info.Scope,
                        Precondition = (int)info.Precondition,
                        InPalette = info.InPalette,
                    };

                    Strings.Use(Language.English);
                    item.En = info.Label(new ActionLabelContext(false));
                    item.EnVertical = info.Label(new ActionLabelContext(true));

                    Strings.Use(Language.Chinese);
                    item.Zh = info.Label(new ActionLabelContext(false));
                    item.ZhVertical = info.Label(new ActionLabelContext(true));

                    Strings.Use(language);
                    item.Hint = info.Hint;
                    items.Add(item);
                }
            }
            finally
            {
                Strings.Use(saved);
            }
        }

        return System.Text.Json.JsonSerializer.Serialize(items, ActionCatalogJsonContext.Default.ListActionCatalogItem);
    }
}
