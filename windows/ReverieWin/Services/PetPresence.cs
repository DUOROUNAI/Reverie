using System.IO;
using System.Text.Json;

namespace ReverieWin.Services;

// A visual preference only. The model identity and the heartbeat stay intact.
internal static class PetGlowColors
{
    internal const string Auto = "auto";
    internal static readonly (string Label, string Value)[] Models =
        [("DeepSeek","deepseek"),("GPT","gpt"),("Gemini","gemini"),("Claude","claude")];

    internal static bool Known(string? id) => Array.Exists(Models, m => m.Value == id);
    internal static string Clean(string? id) => Known(id) ? id! : Auto;
    internal static string? Resolve(string? preference, string? model) =>
        Known(preference) ? preference : model;
}

/// <summary>An opt-in heartbeat from an external pet integration. Neither a paused ledger
/// nor the absence of an active session is evidence that the pet is asleep.</summary>
internal readonly record struct PetPresence(bool Thinking, bool Sleeping, string? Model, bool Idle=false)
{
    private const int MaxBytes = 1024;
    private const string FileName = "pet-presence.json";

    internal static PetPresence Read(bool enabled)
    {
        if (!enabled || AppSettings.OfflineDemo) return default;
        return ReadLocal(AppSettings.FolderPath, DateTimeOffset.UtcNow);
    }

    private static PetPresence ReadLocal(string folder, DateTimeOffset now)
    {
        try
        {
            if (!Path.IsPathFullyQualified(folder) || folder.StartsWith(@"\\") || folder.StartsWith("//"))
                return default;
            var dir = new DirectoryInfo(folder);
            if (new DriveInfo(dir.Root.FullName).DriveType != DriveType.Fixed || !Local(dir))
                return default;
            var file = new FileInfo(Path.Combine(folder, FileName));
            if (!file.Exists || (file.Attributes & FileAttributes.ReparsePoint) != 0) return default;
            using var input = file.Open(FileMode.Open, FileAccess.Read, FileShare.Read | FileShare.Delete);
            long size = input.Length;
            if (size is < 1 or > MaxBytes) return default;
            var bytes = new byte[(int)size];
            input.ReadExactly(bytes);
            return Parse(bytes, now);
        }
        catch (Exception e) when (e is UnauthorizedAccessException or IOException or System.Security.SecurityException
                                  or NotSupportedException or ArgumentException)
        {
            return default;
        }

        static bool Local(DirectoryInfo d) => (d.Parent == null || Local(d.Parent)) &&
            d.Exists && (d.Attributes & FileAttributes.ReparsePoint) == 0;
    }

    // Preview uses the receiver's normal validation, without creating or
    // overwriting the external integration's heartbeat on disk.
    internal static PetPresence Sample(string state, string model, DateTimeOffset now) =>
        Parse(JsonSerializer.SerializeToUtf8Bytes(new { v=1, updatedAt=now.UtcDateTime, state, model }),now);

    private static PetPresence Parse(ReadOnlyMemory<byte> data, DateTimeOffset now)
    {
        if (data.Length is < 1 or > MaxBytes) return default;
        if (data.Span.StartsWith("\uFEFF"u8)) data = data[3..];
        try
        {
            using var doc = JsonDocument.Parse(data, new JsonDocumentOptions { MaxDepth = 2 });
            if (doc.RootElement.ValueKind != JsonValueKind.Object) return default;
            bool v1 = false;
            DateTimeOffset? at = null;
            string? state = null, model = null;
            foreach (var property in doc.RootElement.EnumerateObject())
            {
                var value = property.Value;
                switch (property.Name)
                {
                    case "v" when !v1 && value.ValueKind == JsonValueKind.Number &&
                                       value.TryGetInt32(out int version) && version == 1:
                        v1 = true;
                        break;
                    case "updatedAt" when at == null && value.ValueKind == JsonValueKind.String &&
                                          value.GetString()!.EndsWith('Z') && value.TryGetDateTimeOffset(out var timestamp):
                        at = timestamp;
                        break;
                    case "state" when state == null && value.ValueKind == JsonValueKind.String:
                        state = value.GetString();
                        break;
                    case "model" when model == null && value.ValueKind == JsonValueKind.String:
                        model = value.GetString()!.ToLowerInvariant();
                        if (model!="unknown" && !PetGlowColors.Known(model))
                            return default;
                        break;
                    // Extra or repeated fields might contain arbitrary text or conflicting states.
                    default: return default;
                }
            }
            if (!v1 || !at.HasValue || (now - at.Value).TotalSeconds is < -2 or >= 15)
                return default;
            return state switch
            {
                "sleeping" => new(false, true, model),
                "thinking" => new(true, false, model),
                "idle" => new(false, false, model, true),
                _ => default
            };
        }
        catch (JsonException) { return default; }
    }

#if CALIBRATION
    internal static int Check()
    {
        int count = 0;
        void Expect(bool actual)
        {
            if (!actual) throw new InvalidOperationException($"Pet presence check {count + 1} failed");
            count++;
        }
        DateTimeOffset now = new(2026, 1, 1, 12, 0, 0, TimeSpan.Zero);
        const string sample = """{"v":1,"updatedAt":"2026-01-01T12:00:00Z","state":"thinking","model":"GPT"}""";
        PetPresence Try(string json, int elapsed = 0) =>
            Parse(System.Text.Encoding.UTF8.GetBytes(json), now.AddSeconds(elapsed));
        Expect(Try(sample) == new PetPresence(true, false, "gpt"));
        Expect(Try(sample, 14).Thinking && Try(sample, 15) == default && Try(sample, -3) == default);
        Expect(Try("\uFEFF" + sample.Replace("thinking", "sleeping").Replace("GPT", "DeepSeek")) ==
               new PetPresence(false, true, "deepseek"));
        foreach (string name in new[] { "claude", "gemini", "unknown" })
            Expect(Try(sample.Replace("GPT", name)).Model == name);
        Expect(Try(sample.Replace("thinking", "idle")).Idle);
        Expect(Try(sample.Replace("thinking", "idle"),15)==default);
        Expect(Try(sample.Replace("GPT", "not-a-model")) == default);
        Expect(Try(sample.Replace("Z\"", "\"")) == default);
        Expect(Try(sample.Replace("\"v\":1", "\"v\":2")) == default);
        Expect(Try(sample.Replace("\"v\":1", "\"v\":1,\"state\":\"sleeping\"")) == default);
        Expect(Try(sample.Replace("\"v\":1", "\"v\":1,\"details\":\"\"")) == default);
        Expect(Try(sample[..^1]) == default && Try(new string(' ', MaxBytes) + sample) == default);
        Expect(Read(false) == default && ReadLocal(@"\\server\folder", now) == default);
        return count;
    }
#endif
}
