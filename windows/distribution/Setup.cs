using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

[assembly: AssemblyTitle("Reverie for Windows")]
[assembly: AssemblyDescription("Offline installer and recovery")]
[assembly: AssemblyProduct("Reverie for Windows")]

internal sealed class Package
{
    const string Index = "Reverie.package";
    readonly string root;
    readonly string[] manifest;
    readonly HashSet<string> payload;
    readonly HashSet<string> legacyFiles;
    const string Legacy = "Reverie.Windows.1";
    const string Extracting = "Reverie.Windows.2";
    const string Bundled = "Reverie.Windows.3";
    public string Current { get { return Path.Combine(root, "Current"); } }
    public string Previous { get { return Path.Combine(root, "Previous"); } }
    string Pending { get { return Path.Combine(root, "Pending"); } }
    public string Exe { get { return Path.Combine(Current, "ReverieWin.exe"); } }
    public string Version { get { return manifest[1]; } }

    public static string Text(string cn, string en)
    {
        return CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "zh" ? cn : en;
    }

    static void Check(bool condition)
    {
        if (!condition) throw new InvalidDataException(Text(
            "程序文件或目录未通过检查。请检查文件来源并保留原目录。", "Invalid application files or directory. Verify the source and keep the original folder."));
    }

    static void NoLink(string path)
    {
        if (File.Exists(path) || Directory.Exists(path))
            Check((File.GetAttributes(path) & FileAttributes.ReparsePoint) == 0);
    }

    // Keep paths anchored inside a dedicated product directory. Uninstall never
    // follows links, enumerates a user profile or recursively removes a tree.
    void Guard(string slot)
    {
        Check(String.Equals(Path.GetDirectoryName(Path.GetFullPath(slot)), root, StringComparison.OrdinalIgnoreCase));
        NoLink(root);
        NoLink(slot);
        NoLink(Path.Combine(slot, Index));
        NoLink(Path.Combine(slot, "Resources"));
    }

    static Stream Resource(string name)
    {
        return Assembly.GetExecutingAssembly().GetManifestResourceStream(name);
    }

    public Package(string directory)
    {
        root = Path.GetFullPath(directory);
        using (var reader = new StreamReader(Resource("Manifest")))
            manifest = reader.ReadToEnd().Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
        payload = new HashSet<string>(manifest.Skip(2).Select(s => s.Substring(65)), StringComparer.Ordinal);
        Check(manifest[0] == Bundled && payload.Count == manifest.Length - 2 &&
            payload.Contains("ReverieWin.exe") && payload.Contains("Reverie-Lab.html"));
        using (var reader = new StreamReader(Resource("LegacyFiles")))
            legacyFiles = new HashSet<string>(reader.ReadToEnd().Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries), StringComparer.Ordinal);
        foreach (string file in payload.Concat(legacyFiles))
            Check(Regex.IsMatch(file, @"^(?:[A-Za-z0-9._-]+\.(?:exe|dll|json|txt)|Resources/Reverie\.ico|Reverie-Lab\.html)$"));
    }

    // Only the lists embedded at build time authorize file operations.
    HashSet<string> FilesFor(string format)
    {
        // The first self-contained preview embedded all native DLLs.
        if (format == Extracting)
            return new HashSet<string>(payload.Where(n => !n.EndsWith(".dll", StringComparison.OrdinalIgnoreCase)), StringComparer.Ordinal);
        Check(format == Legacy || format == Bundled);
        return format == Legacy ? legacyFiles : payload;
    }

    public string InstalledVersion(string slot, bool verify = false)
    {
        Guard(slot);
        if (!Directory.Exists(slot)) return "";
        var marker = Path.Combine(slot, Index);
        Check(File.Exists(marker) && new FileInfo(marker).Length < 16384);
        string[] lines = File.ReadAllLines(marker);
        Check(lines.Length >= 3 &&
              Regex.IsMatch(lines[1], @"^[A-Za-z0-9][A-Za-z0-9._-]{0,48}$"));
        var remaining = new HashSet<string>(FilesFor(lines[0]), StringComparer.Ordinal);
        Check(lines.Length == remaining.Count + 2);
        foreach (string line in lines.Skip(2))
        {
            Check(line.Length > 65 && line[64] == ' ' && remaining.Remove(line.Substring(65)));
            string file = Path.Combine(slot, line.Substring(65));
            NoLink(file);
            if (verify)
                using (var input = File.OpenRead(file))
                using (var hash = SHA256.Create())
                    Check(BitConverter.ToString(hash.ComputeHash(input)).Replace("-", "") == line.Substring(0, 64));
        }
        Check(remaining.Count == 0);
        return lines[1];
    }

    // Each destination is a sibling generated by this program. Unlisted files
    // (including any runtime log or fallback cache) stay on disk in their folder.
    void Move(string from, string to)
    {
        Guard(from);
        Guard(to);
        Check(Directory.Exists(from) && !Directory.Exists(to));
        Directory.Move(from, to);
    }

    void Retire(string slot)
    {
        if (InstalledVersion(slot, true) == "") return;
        string saved = Path.Combine(root, "Retained-" + Guid.NewGuid().ToString("N"));
        Move(slot, saved);
        foreach (string file in FilesFor(File.ReadLines(Path.Combine(saved, Index)).First()))
            File.Delete(Path.Combine(saved, file));
        File.Delete(Path.Combine(saved, Index));
        RemoveIfEmpty(Path.Combine(saved, "Resources"));
        RemoveIfEmpty(saved);
    }

    static void RemoveIfEmpty(string directory)
    {
        NoLink(directory);
        if (Directory.Exists(directory) && !Directory.EnumerateFileSystemEntries(directory).Any())
            Directory.Delete(directory);
    }

    // A power loss between renames leaves the old Current in Pending. Restore
    // it if promotion did not complete, or finish rotating it into Previous.
    public void Recover()
    {
        if (InstalledVersion(Pending, true) == "") return;
        if (InstalledVersion(Current, true) == "") Move(Pending, Current);
        else
        {
            Retire(Previous);
            Move(Pending, Previous);
        }
    }

    internal static void RequireSystem(Version system, bool x64)
    {
        if (!x64)
            throw new InvalidOperationException(Text("此安装包需要 64 位 Windows（x64）。",
                "This package requires 64-bit Windows (x64)."));
        if (system < new Version(10, 0, 19041))
            throw new InvalidOperationException(Text(
                "需要 Windows 10 版本 2004（内部版本 19041）或更高版本，也支持 Windows 11。\n当前检测到 ",
                "Requires Windows 10 version 2004 (build 19041) or later, including Windows 11.\nDetected ") + system);
    }

    static void RequireLegacyRuntime()
    {
#if REHEARSAL
        if (LegacyAvailable) return;
#else
        string[] roots = {
            Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "dotnet"),
            Registry.GetValue(@"HKEY_LOCAL_MACHINE\SOFTWARE\dotnet\Setup\InstalledVersions\x64", "InstallLocation", null) as string
        };
        if (roots.Where(p => !String.IsNullOrEmpty(p)).Any(rootDir => new[] {"Microsoft.WindowsDesktop.App", "Microsoft.NETCore.App"}.All(framework =>
            {
                string shared = Path.Combine(rootDir, "shared", framework);
                return Directory.Exists(shared) && Directory.EnumerateDirectories(shared, "9.0.*").Any(dir =>
                    Regex.IsMatch(Path.GetFileName(dir), @"^9\.0\.[0-9]+$") && File.Exists(Path.Combine(dir, framework + ".deps.json")));
            }))) return;
#endif
        throw new InvalidOperationException(Text("旧版需要 .NET 9 桌面运行时 x64，但未检测到该组件。当前版本已保留。仅在需要回退时补装。",
            "The previous build requires .NET 9 Desktop Runtime x64. The current version has been kept. Install this runtime only for rollback.") +
            "\nhttps://dotnet.microsoft.com/download/dotnet/9.0");
    }

#if REHEARSAL
    internal static bool LegacyAvailable;
    internal IEnumerable<string> LegacyNames { get { return legacyFiles; } }
#endif

    void Promote(string next)
    {
        Recover();
        bool updating = InstalledVersion(Current, true) != "";
        if (next == Previous && !updating) throw new InvalidOperationException();
        InstalledVersion(Previous, true);
        Check(InstalledVersion(next, true) != "");
        if (updating) Move(Current, Pending);
        try { Move(next, Current); }
        catch
        {
            if (updating && !Directory.Exists(Current)) Move(Pending, Current);
            throw;
        }
        Recover();
    }

    public void Install()
    {
        RequireSystem(Environment.OSVersion.Version, Environment.Is64BitOperatingSystem);
        Recover();
        if (InstalledVersion(Current, true) == Version &&
            File.ReadAllLines(Path.Combine(Current, Index)).SequenceEqual(manifest)) return;
        Directory.CreateDirectory(root);
        string stage = Path.Combine(root, "Stage-" + Guid.NewGuid().ToString("N"));
        Guard(stage);
        Directory.CreateDirectory(Path.Combine(stage, "Resources"));
        using (var zip = new ZipArchive(Resource("Payload"), ZipArchiveMode.Read))
        {
            var remaining = new HashSet<string>(payload, StringComparer.Ordinal);
            foreach (var entry in zip.Entries)
            {
                Check(remaining.Remove(entry.FullName));
                using (var source = entry.Open())
                using (var file = new FileStream(Path.Combine(stage, entry.FullName), FileMode.CreateNew, FileAccess.Write))
                    source.CopyTo(file);
            }
            Check(remaining.Count == 0);
        }
        File.WriteAllLines(Path.Combine(stage, Index), manifest);
        try { Promote(stage); }
        finally { if (Directory.Exists(stage)) Retire(stage); }
    }

    public void Rollback()
    {
        RequireSystem(Environment.OSVersion.Version, Environment.Is64BitOperatingSystem);
        Recover();
        Check(InstalledVersion(Previous, true) != "");
        if (File.ReadLines(Path.Combine(Previous, Index)).First() == Legacy) RequireLegacyRuntime();
        Promote(Previous);
    }

    public void Uninstall()
    {
        Recover();
        InstalledVersion(Current, true);
        Retire(Previous);
        Retire(Current);
        RemoveIfEmpty(root);
    }

#if !REHEARSAL
    void Shortcuts(bool remove)
    {
        string folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "Reverie for Windows");
        NoLink(folder);
        if (!remove) Directory.CreateDirectory(folder);
        dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell", true));
        bool hasLab = !remove && File.ReadLines(Path.Combine(Current, Index)).First() != Legacy;
        const string labTitle = "Reverie Lab";
        foreach (string title in new[] { "Reverie", "Reverie Simulator", labTitle })
        {
            string link = Path.Combine(folder, title + ".lnk");
            bool lab = title == labTitle;
            string target = lab ? Path.Combine(Current, "Reverie-Lab.html") : Exe;
            bool deleteLink = remove || (lab && !hasLab);
            if (deleteLink && !File.Exists(link)) continue;
            NoLink(link);
            dynamic shortcut = shell.CreateShortcut(link);
            if (File.Exists(link) && !String.Equals((string)shortcut.TargetPath, target, StringComparison.OrdinalIgnoreCase))
                throw new IOException(Text("请先保留同名的开始菜单快捷方式。", "A Start menu shortcut with that name already exists."));
            if (deleteLink) { File.Delete(link); continue; }
            shortcut.TargetPath = target;
            shortcut.Arguments = title == "Reverie Simulator" ? "--simulator" : "";
            shortcut.WorkingDirectory = Current;
            shortcut.Save();
        }
        if (remove) RemoveIfEmpty(folder);
    }

    void Maintain(bool remove)
    {
        if (remove)
        {
            using (var key = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Run", true))
                if (key != null && String.Equals(key.GetValue("ReverieWin") as string, "\"" + Exe + "\"", StringComparison.OrdinalIgnoreCase))
                    key.DeleteValue("ReverieWin", false);
        }
        Shortcuts(remove);
    }

    [STAThread]
    static void Main()
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        bool owner;
        using (var handle = new Mutex(true, @"Local\ReverieWin.OfflineSetup", out owner))
        {
            if (!owner) return;
            try
            {
                string folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                    "Programs", "Reverie for Windows");
                var package = new Package(folder);
                if (Process.GetProcessesByName("ReverieWin").Length != 0)
                    throw new InvalidOperationException(Text("请先保存设置，从托盘退出 Reverie 并关闭模拟器。",
                        "Save your settings, exit Reverie from the tray and close the simulator first."));
                package.Recover();
                package.ShowDialog();
            }
            catch (Exception ex) { MessageBox.Show(ex.Message, "Reverie", MessageBoxButtons.OK, MessageBoxIcon.Warning); }
        }
    }

    void ShowDialog()
    {
        string current = InstalledVersion(Current), previous = InstalledVersion(Previous);
        using (var panel = new Form { Text = "Reverie for Windows", AutoScaleMode = AutoScaleMode.Dpi,
            FormBorderStyle = FormBorderStyle.FixedDialog, MaximizeBox = false, MinimizeBox = false,
            StartPosition = FormStartPosition.CenterScreen, ClientSize = new System.Drawing.Size(520, 250),
            BackColor = System.Drawing.Color.FromArgb(254, 248, 245),
            Font = new System.Drawing.Font("Segoe UI", 10F) })
        {
            panel.Icon = System.Drawing.Icon.ExtractAssociatedIcon(Application.ExecutablePath);
            Action<string,int,int> label = (content, y, h) => panel.Controls.Add(
                new Label { Text = content, Left = 22, Top = y, Width = 474, Height = h, UseMnemonic = false });
            label("Reverie   ·   " + Version, 18, 25);
            label(current == "" ? Text("仅安装到当前 Windows 用户。", "Install for this Windows user only.")
                : Text("当前版本  ", "Installed  ") + current + (previous == "" ? "" : Text("    可回退到  ", "    Previous  ") + previous), 51, 24);
            label(Current, 81, 44);
            label(Text("已内置运行环境，无需另装 .NET。请保留此安装器，更新、回退和卸载都会保留个人设置。",
                "Runtime included. Keep this installer for updates, rollback and removal. Your preferences are retained."), 133, 50);
            Action<string,int,bool,Action> action = (title, x, enabled, apply) =>
            {
                var button = new Button { Left = x, Top = 190, Width = 150, Height = 38, Text = title, Enabled = enabled,
                    UseVisualStyleBackColor = true };
                button.Click += delegate
                {
                    if (Process.GetProcessesByName("ReverieWin").Length != 0)
                    {
                        MessageBox.Show(panel, Text("请先退出 Reverie 和模拟器。", "Exit Reverie and the simulator first."));
                        return;
                    }
                    bool remove = apply == (Action)Uninstall;
                    if (remove && MessageBox.Show(panel, Text("卸载当前版及可回退的上一版？", "Uninstall both versions?"),
                        "Reverie", MessageBoxButtons.OKCancel, MessageBoxIcon.Question) != DialogResult.OK) return;
                    panel.UseWaitCursor = true;
                    try
                    {
                        apply();
                        try { Maintain(remove); }
                        catch (Exception ex)
                        {
                            MessageBox.Show(panel, Text("程序已处理，快捷方式或登录启动项需要手动检查。\n", "Files updated, please check shortcuts or login settings.\n") +
                                Current + "\n" + ex.Message); panel.Close(); return;
                        }
                        MessageBox.Show(panel, remove ? Text("已卸载，个人设置仍保留。", "Uninstalled. Personal settings were retained.") :
                            File.Exists(Path.Combine(Current, "Reverie-Lab.html")) ?
                            Text("安装完成。在开始菜单搜索 Reverie，或打开 Reverie Lab 查看图文成果。",
                                "Done. Search Start for Reverie or open the showcase in Reverie Lab.") :
                            Text("已完成。请在开始菜单搜索 Reverie。", "Done. Search Start for Reverie."), "Reverie");
                        panel.Close();
                    }
                    catch (Exception ex)
                    {
                        MessageBox.Show(panel, ex.Message, "Reverie", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                        panel.Close();
                    }
                };
                panel.Controls.Add(button);
            };
            action(current == "" ? Text("安装", "Install") : Text("安装此版本", "Install this build"), 22, true, Install);
            action(Text("回退", "Roll back"), 184, previous != "" && current != "", Rollback);
            action(Text("卸载", "Uninstall"), 346, current != "" || previous != "", Uninstall);
            panel.ShowDialog();
        }
    }
#endif
}
