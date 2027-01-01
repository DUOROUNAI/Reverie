using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Interop;
using ReverieWin.Services;

namespace ReverieWin;

// Keep only bounded, typed observations. Never collect exception text or serialize settings.
internal static class SupportReport
{
    internal enum Area { SettingsRead, SettingsWrite, Display, Layout, Usage }
    internal readonly record struct Fault(DateTime At, Area Area, int Code);
    private static readonly Queue<Fault> Recent = new();

    internal static void Record(Area area, Exception error)
    {
        lock (Recent)
        {
            if (Recent.Count >= 24) Recent.Dequeue();
            Recent.Enqueue(new(DateTime.Now, area, error.HResult));
        }
    }

    internal static string Format(IReadOnlyList<PanelMonitor>? screens, MainWindow? host,
                                  IEnumerable<Fault> errors)
    {
        var b = new StringBuilder();
        b.AppendLine("Reverie · 诊断报告 / Diagnostics 1");
        b.AppendLine($"Local time: {DateTime.Now:yyyy-MM-dd HH:mm:ss}   {WindowsUpdates.Label}");
        b.AppendLine($"Windows {Environment.OSVersion.Version} {RuntimeInformation.OSArchitecture}   .NET {Environment.Version} {RuntimeInformation.ProcessArchitecture}");
        b.AppendLine($"Simulation={AppSettings.Simulation}   CursorFence={AppSettings.CursorFenceEnabled}   LyricsEnabled={AppSettings.Lyrics}");
        b.AppendLine($"Display preference saved={ !string.IsNullOrEmpty(AppSettings.TargetDisplay) }");
        b.AppendLine();
        b.AppendLine("屏幕 / Displays (physical pixels)");
        if (screens == null) b.AppendLine("Enumeration unavailable");
        else
        {
            b.AppendLine($"Count={screens.Count}");
            int i = 0;
            foreach (var s in screens)
                b.AppendLine($"#{++i} {(s.Primary ? "primary" : "secondary")} {s.Width}x{s.Height} at ({s.Left},{s.Top}) DPI={s.DpiX}x{s.DpiY} scale={s.DpiX*100.0/96:0}%");
        }
        if (host == null) b.AppendLine("Panel state unavailable");
        else host.AppendPanelState(b);
        b.AppendLine();
        b.AppendLine("本次运行最近异常 / Recent captured errors (last 24)");
        int count = 0;
        foreach (var e in errors)
        {
            b.AppendLine($"{e.At:MM-dd HH:mm:ss} {e.Area} 0x{e.Code:X8}");
            count++;
        }
        if (count == 0) b.AppendLine("未捕获到上述模块的异常 / None captured");
        if (AppSettings.CredentialIssue is {} issue)
            b.AppendLine($"Protected storage: {issue.Stage} 0x{issue.Code:X8}");
        b.AppendLine();
        b.AppendLine("反馈时请补充发生时间、操作步骤、预期和实际现象。分享前请检查内容。");
        b.AppendLine("Please review before sharing. Include when, steps, expected and actual behavior.");
        return b.ToString();
    }

    internal static string Capture(MainWindow? host)
    {
        using var pixels = new ScreenLocator.PhysicalPixels();
        IReadOnlyList<PanelMonitor>? screens = null;
        try { screens = ScreenLocator.All(); }
        catch (Exception e) { Record(Area.Display, e); }
        Fault[] errors;
        lock (Recent) errors = Recent.ToArray();
        return Format(screens, host, errors);
    }

    internal static void Export(SettingsWindow owner, MainWindow? host)
    {
        string L(string zh, string en) => Sk.Tr(zh,en);
        var title = L("导出诊断报告","Export diagnostics");
        try
        {
            var dialog = new Microsoft.Win32.SaveFileDialog {
                Title=title, Filter=L("文本文件 (*.txt)|*.txt","Text files (*.txt)|*.txt"),
                DefaultExt=".txt", FileName=$"Reverie-Diagnostics-{DateTime.Now:yyyyMMdd-HHmmss}.txt",
                OverwritePrompt=true
            };
            if (dialog.ShowDialog(owner) != true) return;
            File.WriteAllText(dialog.FileName, Capture(host), new UTF8Encoding(true));
            System.Windows.MessageBox.Show(owner,L("已保存到本地。分享前请检查报告，并补充复现步骤。","Saved locally. Review the report and include reproduction steps before sharing."),title);
        }
        catch (Exception)
        {
            System.Windows.MessageBox.Show(owner,L("导出失败。请选择可写入的文件夹后重试。","Export failed. Try a writable folder."),title);
        }
    }
}

public partial class MainWindow
{
    internal void AppendPanelState(StringBuilder b)
    {
        b.AppendLine($"WindowMode={WindowMode} Visible={IsVisible} Released={_released} HiddenForDisplay={_panelHiddenForDisplay}");
        b.AppendLine($"Playing={_playing} LyricsLoaded={_lyrics is { Count: > 0 }}");
        if (_panelTarget is not {} target)
        {
            b.AppendLine("Panel target: none");
            return;
        }
        b.AppendLine($"Target: {target.Width}x{target.Height} at ({target.Left},{target.Top})");
        if (GetWindowRect(new WindowInteropHelper(this).Handle, out var r))
            b.AppendLine($"Window: {r.Right-r.Left}x{r.Bottom-r.Top} at ({r.Left},{r.Top}) Aligned={target.MatchesBounds(r.Left,r.Top,r.Right,r.Bottom)}");
        else b.AppendLine("Window bounds unavailable");
    }
}
