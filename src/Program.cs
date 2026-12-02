using System.Diagnostics;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

var root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), "ZeroShield");
var builder = Host.CreateApplicationBuilder(args);
builder.Services.AddWindowsService(o => o.ServiceName = "ZeroShield");
builder.Services.AddSingleton(new Storage(root));
builder.Services.AddHostedService<AuditWorker>();
await builder.Build().RunAsync();

public sealed record Policy(int Schema, string Mode, string[] AllowedSha256);
public sealed class Storage(string root) {
    public string Root { get; } = root;
    public static readonly JsonSerializerOptions Json = new() { PropertyNamingPolicy = JsonNamingPolicy.CamelCase, UnmappedMemberHandling = JsonUnmappedMemberHandling.Disallow };
    public HashSet<string> LoadPolicy() {
        var p = JsonSerializer.Deserialize<Policy>(File.ReadAllText(Path.Combine(Root,"policy.json")), Json) ?? throw new InvalidDataException("Empty policy");
        if (p.Schema != 1 || p.Mode != "audit" || p.AllowedSha256 is null || p.AllowedSha256.Any(h => h is null || h.Length != 64 || !h.All(Uri.IsHexDigit))) throw new InvalidDataException("Invalid audit policy");
        return new(p.AllowedSha256, StringComparer.OrdinalIgnoreCase);
    }
    public void Log(object value) {
        var path = Path.Combine(Root,"audit.jsonl");
        if (File.Exists(path) && new FileInfo(path).Length >= 10_000_000) File.Move(path,Path.Combine(Root,"audit.previous.jsonl"),true);
        File.AppendAllText(path,JsonSerializer.Serialize(value,Json)+Environment.NewLine);
    }
}
public sealed class AuditWorker(Storage store, ILogger<AuditWorker> logger) : BackgroundService {
    protected override async Task ExecuteAsync(CancellationToken stop) {
        var seen = new HashSet<(int,long)>();
        while (!stop.IsCancellationRequested) {
            HashSet<string> allowed;
            try { allowed = store.LoadPolicy(); }
            catch (Exception e) { allowed = new(StringComparer.OrdinalIgnoreCase); logger.LogError(e,"Policy invalid; audit defaults to deny"); }
            var current = new HashSet<(int,long)>();
            foreach (var process in Process.GetProcesses()) {
                using (process) {
                    if (stop.IsCancellationRequested) return;
                    try {
                        var key = (process.Id,process.StartTime.ToUniversalTime().Ticks);
                        current.Add(key);
                        if (seen.Contains(key)) continue;
                        string? path = null; string? hash = null; string? error = null;
                        try {
                            path = process.MainModule?.FileName;
                            if (path is not null) { using var f = File.Open(path,FileMode.Open,FileAccess.Read,FileShare.ReadWrite|FileShare.Delete); hash = Convert.ToHexString(SHA256.HashData(f)); }
                        } catch (Exception e) { error = e.GetType().Name; }
                        store.Log(new { utc=DateTimeOffset.UtcNow, pid=process.Id, name=process.ProcessName,path,sha256=hash,decision=hash is not null && allowed.Contains(hash)?"would_allow":"would_deny",enforced=false,error });
                    } catch (Exception e) { logger.LogDebug(e,"Process unavailable"); }
                }
            }
            seen=current;
            await Task.Delay(TimeSpan.FromSeconds(5),stop);
        }
    }
}
