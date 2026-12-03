// Leonida Launcher: one window to start the game, change its settings, get shaders ready and keep this package up to
// date from the project's GitHub releases. It drives the package's own scripts (Play.cmd and the files it calls), so
// starting from here and starting Play.cmd by hand do the same things.
// Built with the C# compiler that comes with Windows (.NET Framework 4): build-launcher.cmd beside this file.
// Part of Leonida-Merged, GPL-3.0-or-later (see LICENSE).
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Management;
using System.Net;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;

namespace LeonidaLauncher
{
    static class Program
    {
        // (3 Dec 2026) Without this, Windows draws the window at 100 % and stretches the picture to the screen's
        // scaling (125 % on a 2560x1440 screen by default): blurry text and edges. With it the window is drawn at
        // the screen's own scaling; the layout grows with it (MainForm: AutoScaleMode.Dpi).
        [DllImport("user32.dll")]
        static extern bool SetProcessDPIAware();

        /// <summary>--snapshot: the window is drawn off the screen into a picture, and nothing is started or checked.</summary>
        public static bool Snapshot;

        [STAThread]
        static int Main(string[] args)
        {
            try { SetProcessDPIAware(); } catch { }
            ServicePointManager.SecurityProtocol = (SecurityProtocolType)3072; // TLS 1.2
            var app = new App(AppDomain.CurrentDomain.BaseDirectory);
            if (args.Length > 0 && args[0] == "--check-update")
            {
                // For tests: what the update check finds, nothing changed.
                var u = app.CheckUpdate();
                Console.WriteLine(u == null ? "no answer: " + app.LastError : ("installed " + app.InstalledVersion() + ", latest " + u.Tag + ", zip " + u.ZipUrl + ", sha256 " + u.Sha256));
                return 0;
            }
            if (args.Length > 1 && args[0] == "--update-into")
            {
                // For tests: the whole update, into another folder (args[1]) holding a copy of the package.
                var target = new App(args[1]);
                var u = target.CheckUpdate();
                if (u == null) { Console.WriteLine("no answer: " + target.LastError); return 1; }
                string msg;
                bool ok = target.ApplyUpdate(u, s => Console.WriteLine(s), out msg);
                Console.WriteLine((ok ? "OK: " : "FAILED: ") + msg);
                return ok ? 0 : 1;
            }
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            if (args.Length > 1 && args[0] == "--snapshot")
            {
                // For tests: --snapshot <file.png> [page]. Drawn off the screen, out of the taskbar; no update check.
                Snapshot = true;
                var f = new MainForm(app, args.Length > 2 ? args[2] : "Play", false);
                f.StartPosition = FormStartPosition.Manual;
                f.Location = new Point(-32000, -32000);
                f.ShowInTaskbar = false;
                f.Show();
                Application.DoEvents();
                using (var bmp = new Bitmap(f.Width, f.Height))
                {
                    f.DrawToBitmap(bmp, new Rectangle(Point.Empty, f.Size));
                    bmp.Save(args[1], System.Drawing.Imaging.ImageFormat.Png);
                }
                Console.WriteLine("dpi " + f.DeviceDpiOrSystem() + ", window " + f.Width + "x" + f.Height);
                f.Close();
                return 0;
            }
            string page = args.Length > 1 && args[0] == "--page" ? args[1] : "Play";
            Application.Run(new MainForm(app, page, args.Contains("--play")));
            return 0;
        }
    }

    /// <summary>A release found on GitHub.</summary>
    class Release
    {
        public string Tag, ZipUrl, Sha256;
    }

    /// <summary>The package folder this launcher sits in, its settings and its scripts.</summary>
    class App
    {
        public readonly string Dir;
        public readonly Dictionary<string, string> Ini = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        public string LastError = "";
        public const string ZipName = "leonida-merged-win64.zip";
        public const string LauncherExe = "Leonida Launcher.exe";
        // Files of the player's that an update never replaces.
        static readonly string[] Kept = { "game-path.txt", "saves-path.txt", "settings.txt", "launcher.ini", "version.txt" };

        public App(string dir)
        {
            Dir = Path.GetFullPath(dir);
            if (!Dir.EndsWith("\\")) Dir += "\\";
            string ini = Path.Combine(Dir, "launcher.ini");
            if (File.Exists(ini))
                foreach (string line in File.ReadAllLines(ini))
                {
                    string t = line.Trim();
                    if (t.Length == 0 || t.StartsWith("#") || t.StartsWith(";")) continue;
                    int eq = t.IndexOf('=');
                    if (eq > 0) Ini[t.Substring(0, eq).Trim()] = t.Substring(eq + 1).Trim();
                }
        }

        public string Get(string key, string fallback)
        {
            string v;
            return Ini.TryGetValue(key, out v) && v.Length > 0 ? Environment.ExpandEnvironmentVariables(v) : fallback;
        }

        public string Repo { get { return Get("repo", "risasxxl-web/Leonida-Merged"); } }
        public string Name { get { return Get("name", ""); } }
        /// <summary>LM_HOME: cache, F1 choices, log (as _env.cmd: %LOCALAPPDATA%\leonida-merged unless set).</summary>
        public string Home { get { return Get("home", Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "leonida-merged")); } }
        public bool HomeGiven { get { return Ini.ContainsKey("home"); } }
        public string MenuFile { get { return Path.Combine(Home, "leonida-settings.txt"); } }
        public string SettingsTxt { get { return Path.Combine(Dir, "settings.txt"); } }

        public string InstalledVersion()
        {
            string f = Path.Combine(Dir, "version.txt");
            return File.Exists(f) ? File.ReadAllText(f).Trim() : "";
        }

        // ---------------------------------------------------------------- the game
        public string GamePath()
        {
            string g = Get("game", "");
            if (g.Length == 0)
            {
                string f = Path.Combine(Dir, "game-path.txt");
                if (File.Exists(f)) g = (File.ReadAllLines(f).FirstOrDefault() ?? "").Trim().Trim('"');
            }
            if (g.Length > 0 && Directory.Exists(g))
            {
                // A folder: its largest .exe, as _env.cmd does.
                var exe = new DirectoryInfo(g).GetFiles("*.exe").OrderByDescending(x => x.Length).FirstOrDefault();
                g = exe == null ? "" : exe.FullName;
            }
            if (g.Length > 0 && File.Exists(g)) return g;
            // Beside a copy of the package kept inside the game's own folder tree (two levels up, one level down).
            try
            {
                var up = new DirectoryInfo(Dir).Parent;
                for (int i = 0; i < 3 && up != null; i++, up = up.Parent)
                    foreach (var sub in up.GetDirectories())
                    {
                        string c = Path.Combine(sub.FullName, "game_scarlett_master.exe");
                        if (File.Exists(c)) return c;
                    }
            }
            catch { }
            return "";
        }

        public void SetGamePath(string exe)
        {
            File.WriteAllText(Path.Combine(Dir, "game-path.txt"), exe + "\r\n");
        }

        // ---------------------------------------------------------------- settings
        public static readonly string[][] Presets =
        {
            new[] { "settings-seriesx-1440p-24gb-card.txt", "Series X detail, 2560x1440 - card with 20 GB or more" },
            new[] { "settings-seriesx-1440p-8-to-16gb-card.txt", "Series X detail, 2560x1440 - card with 8 to 16 GB" },
            new[] { "settings-seriess-1080p-8gb-card.txt", "Series S detail, drawn at 0.7 - card with 8 GB" },
            new[] { "settings-seriess-720p-8gb-card.txt", "Series S detail, drawn at 720 lines - lightest" },
        };

        /// <summary>The settings file Play.cmd uses: settings.txt if there is one, else the 24 GB file.</summary>
        public string SettingsInUse()
        {
            return File.Exists(SettingsTxt) ? SettingsTxt : Path.Combine(Dir, Presets[0][0]);
        }

        /// <summary>Which preset settings.txt equals, -1 for one changed by hand.</summary>
        public int PresetInUse()
        {
            if (!File.Exists(SettingsTxt)) return 0;
            string now = Norm(File.ReadAllText(SettingsTxt));
            for (int i = 0; i < Presets.Length; i++)
            {
                string f = Path.Combine(Dir, Presets[i][0]);
                if (File.Exists(f) && Norm(File.ReadAllText(f)) == now) return i;
            }
            return -1;
        }

        static string Norm(string s) { return s.Replace("\r\n", "\n").Trim(); }

        public void UsePreset(int i)
        {
            File.Copy(Path.Combine(Dir, Presets[i][0]), SettingsTxt, true);
            // The preset decides the console profile: a console chosen in F1 earlier would win over it.
            SetMenuValue("LEONIDA_MENU_CONSOLE", null);
        }

        public static Dictionary<string, string> ReadVars(string file)
        {
            var d = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            if (!File.Exists(file)) return d;
            foreach (string line in File.ReadAllLines(file))
            {
                var m = Regex.Match(line, @"^\s*(LEONIDA_[A-Z0-9_]+)\s*=(.*)$");
                if (m.Success) d[m.Groups[1].Value] = m.Groups[2].Value.Trim();
            }
            return d;
        }

        /// <summary>A setting as the game will get it: the F1 file over the settings file.</summary>
        public string Value(string key)
        {
            var menu = ReadVars(MenuFile);
            string v;
            if (menu.TryGetValue(key, out v)) return v;
            return ReadVars(SettingsInUse()).TryGetValue(key, out v) ? v : "";
        }

        /// <summary>Writes one value into the F1 file (the same file the in-game F1 menu writes); null removes it.</summary>
        public void SetMenuValue(string key, string value)
        {
            Directory.CreateDirectory(Home);
            var lines = new List<string>();
            if (File.Exists(MenuFile))
                lines.AddRange(File.ReadAllLines(MenuFile).Where(l => !Regex.IsMatch(l, @"^\s*" + Regex.Escape(key) + @"\s*=", RegexOptions.IgnoreCase)));
            if (lines.Count == 0 || !lines[0].StartsWith("#"))
                lines.Insert(0, "# Saved by the F1 menu; play.ps1 applies these after its own settings (an empty value: unset).");
            if (value != null) lines.Add(key + "=" + value);
            File.WriteAllText(MenuFile, string.Join("\r\n", lines) + "\r\n");
        }

        public void ResetMenu()
        {
            if (File.Exists(MenuFile)) File.Delete(MenuFile);
        }

        // ---------------------------------------------------------------- update
        public Release CheckUpdate()
        {
            try
            {
                string json = Fetch("https://api.github.com/repos/" + Repo + "/releases/latest");
                var tag = Regex.Match(json, "\"tag_name\"\\s*:\\s*\"([^\"]+)\"");
                if (!tag.Success) { LastError = "no tag in GitHub's answer"; return null; }
                var r = new Release { Tag = tag.Groups[1].Value };
                var url = Regex.Match(json, "\"browser_download_url\"\\s*:\\s*\"([^\"]*" + Regex.Escape(ZipName) + ")\"");
                r.ZipUrl = url.Success ? url.Groups[1].Value : "https://github.com/" + Repo + "/releases/download/" + r.Tag + "/" + ZipName;
                // The release notes name the zip's SHA-256: "`leonida-merged-win64.zip`: `<64 hex>`".
                var sha = Regex.Match(json, Regex.Escape(ZipName) + "`:\\s*`([0-9a-f]{64})`");
                r.Sha256 = sha.Success ? sha.Groups[1].Value : "";
                return r;
            }
            catch (Exception e) { LastError = e.Message; return null; }
        }

        static string Fetch(string url)
        {
            using (var w = new WebClient())
            {
                w.Headers[HttpRequestHeader.UserAgent] = "leonida-launcher";
                w.Encoding = Encoding.UTF8;
                return w.DownloadString(url);
            }
        }

        /// <summary>Windows 10 (build under 22000) without the D3D12 folder beside leonida.exe.</summary>
        public bool NeedsD3D12()
        {
            int build = 0;
            try { int.TryParse((Microsoft.Win32.Registry.GetValue(@"HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion", "CurrentBuildNumber", "0") ?? "0").ToString(), out build); } catch { }
            return build > 0 && build < 22000 && !File.Exists(Path.Combine(Dir, "D3D12", "D3D12Core.dll"));
        }

        /// <summary>Ends a preload running in its own window (it goes on here; what it made stays made).</summary>
        public static void EndPreloadsElsewhere()
        {
            try
            {
                using (var q = new ManagementObjectSearcher("SELECT ProcessId, ParentProcessId, CommandLine FROM Win32_Process WHERE Name = 'powershell.exe'"))
                    foreach (ManagementObject o in q.Get())
                        if (IsPreload((o["CommandLine"] ?? "").ToString()))
                            foreach (var id in new[] { o["ParentProcessId"], o["ProcessId"] })
                                try { Process.Start(new ProcessStartInfo("taskkill", "/PID " + id + " /T /F") { CreateNoWindow = true, UseShellExecute = false }).WaitForExit(); } catch { }
            }
            catch { }
        }

        /// <summary>A preload already running (its own window, or another launcher's).</summary>
        public static bool PreloadRunningElsewhere()
        {
            try
            {
                using (var q = new ManagementObjectSearcher("SELECT CommandLine FROM Win32_Process WHERE Name = 'powershell.exe'"))
                    foreach (ManagementObject o in q.Get())
                        if (IsPreload((o["CommandLine"] ?? "").ToString())) return true;
            }
            catch { }
            return false;
        }

        /// <summary>The preload of either program: leonida.exe's (preload-all.ps1) or, with ray tracing on, the ray
        /// tracing program's (rt-engine.ps1 -Preload).</summary>
        static bool IsPreload(string commandLine)
        {
            if (commandLine.IndexOf("preload-all.ps1", StringComparison.OrdinalIgnoreCase) >= 0) return true;
            return commandLine.IndexOf("rt-engine.ps1", StringComparison.OrdinalIgnoreCase) >= 0
                && commandLine.IndexOf("-Preload", StringComparison.OrdinalIgnoreCase) >= 0;
        }

        /// <summary>The two programs of this package that run the game: leonida.exe, and with ray tracing on darner.exe.</summary>
        public static readonly string[] Programs = { "leonida", "darner" };

        public bool HasRayTracingProgram { get { return File.Exists(Path.Combine(Dir, "darner.exe")); } }

        public bool GameRunning()
        {
            foreach (string name in Programs)
            {
                string mine = Path.Combine(Dir, name + ".exe");
                foreach (var p in Process.GetProcessesByName(name))
                {
                    try { if (string.Equals(p.MainModule.FileName, mine, StringComparison.OrdinalIgnoreCase)) return true; }
                    catch { return true; } // cannot tell: better not to replace files under it
                }
            }
            return false;
        }

        /// <summary>Downloads the release, checks its SHA-256 against the release notes, and puts its files in place.
        /// The player's own files (game path, saves path, settings.txt, launcher.ini) are kept.</summary>
        public bool ApplyUpdate(Release r, Action<string> say, out string message)
        {
            message = "";
            if (GameRunning()) { message = "the game is running from this folder: updating after it ends"; return false; }
            string temp = Path.Combine(Path.GetTempPath(), "leonida-launcher-update");
            try
            {
                if (Directory.Exists(temp)) Directory.Delete(temp, true);
                Directory.CreateDirectory(temp);
                string zip = Path.Combine(temp, ZipName);
                say("Downloading " + r.Tag + " ...");
                using (var w = new WebClient())
                {
                    w.Headers[HttpRequestHeader.UserAgent] = "leonida-launcher";
                    w.DownloadFile(r.ZipUrl, zip);
                }
                string got;
                using (var s = File.OpenRead(zip)) got = BitConverter.ToString(SHA256.Create().ComputeHash(s)).Replace("-", "").ToLowerInvariant();
                if (r.Sha256.Length == 64 && got != r.Sha256) { message = "the download does not match the release's SHA-256: nothing changed"; return false; }
                say("Unpacking ...");
                string unpacked = Path.Combine(temp, "unpacked");
                ZipFile.ExtractToDirectory(zip, unpacked);
                string top = Path.Combine(unpacked, "leonida-merged-win64");
                if (!Directory.Exists(top)) top = unpacked;
                bool launcherChanged = false;
                int n = 0;
                foreach (string f in Directory.GetFiles(top))
                {
                    string name = Path.GetFileName(f);
                    if (Kept.Contains(name, StringComparer.OrdinalIgnoreCase)) continue;
                    string to = Path.Combine(Dir, name);
                    if (File.Exists(to) && SameBytes(f, to)) continue;
                    if (string.Equals(name, LauncherExe, StringComparison.OrdinalIgnoreCase) && File.Exists(to))
                    {
                        // A running program can be renamed, not overwritten.
                        string old = Path.Combine(Dir, "Leonida Launcher.old.exe");
                        if (File.Exists(old)) File.Delete(old);
                        File.Move(to, old);
                        launcherChanged = true;
                    }
                    File.Copy(f, to + ".new", true);
                    if (File.Exists(to)) File.Delete(to);
                    File.Move(to + ".new", to);
                    n++;
                }
                File.WriteAllText(Path.Combine(Dir, "version.txt"), r.Tag + "\r\n");
                message = n + " files updated to " + r.Tag + (launcherChanged ? " (the launcher too: it starts again)" : "");
                if (launcherChanged) message += "|restart";
                return true;
            }
            catch (Exception e) { message = "update failed: " + e.Message; return false; }
            finally { try { Directory.Delete(temp, true); } catch { } }
        }

        static bool SameBytes(string a, string b)
        {
            var fa = new FileInfo(a); var fb = new FileInfo(b);
            if (fa.Length != fb.Length) return false;
            using (var h = SHA256.Create())
            using (var sa = fa.OpenRead())
            using (var sb = fb.OpenRead())
                return h.ComputeHash(sa).SequenceEqual(h.ComputeHash(sb));
        }

        // ---------------------------------------------------------------- programs closed while playing
        public class Closed { public string Exe, Args; }

        /// <summary>Closes the programs launcher.ini names in close= (they took part of the graphics card on the build
        /// PC) and returns how to start them again.</summary>
        public List<Closed> CloseApps(Action<string> say)
        {
            var list = new List<Closed>();
            foreach (string raw in Get("close", "").Split(','))
            {
                string name = raw.Trim();
                if (name.Length == 0) continue;
                string bare = name.EndsWith(".exe", StringComparison.OrdinalIgnoreCase) ? name.Substring(0, name.Length - 4) : name;
                using (var q = new ManagementObjectSearcher("SELECT ProcessId, ExecutablePath, CommandLine FROM Win32_Process WHERE Name = '" + bare.Replace("'", "") + ".exe'"))
                    foreach (ManagementObject o in q.Get())
                    {
                        string exe = (o["ExecutablePath"] ?? "").ToString();
                        string cmd = (o["CommandLine"] ?? "").ToString();
                        string args = "";
                        if (exe.Length > 0)
                        {
                            int at = cmd.IndexOf(exe, StringComparison.OrdinalIgnoreCase);
                            if (at >= 0) args = cmd.Substring(at + exe.Length).TrimStart('"', ' ');
                            if (!list.Any(c => string.Equals(c.Exe, exe, StringComparison.OrdinalIgnoreCase))) list.Add(new Closed { Exe = exe, Args = args });
                        }
                        try { Process.GetProcessById(Convert.ToInt32(o["ProcessId"])).Kill(); } catch { }
                    }
            }
            foreach (var c in list) say("Closed while playing: " + Path.GetFileName(c.Exe));
            return list;
        }

        public void ReopenApps(List<Closed> list)
        {
            foreach (var c in list)
                try { Process.Start(new ProcessStartInfo(c.Exe, c.Args) { UseShellExecute = true, WorkingDirectory = Path.GetDirectoryName(c.Exe) }); } catch { }
        }

        /// <summary>A package script run with this launcher's settings, its output line by line.</summary>
        public Process Run(string cmdFile, string arg, Action<string> line, Action done)
        {
            var psi = new ProcessStartInfo("cmd.exe", "/c \"\"" + Path.Combine(Dir, cmdFile) + "\"" + (arg.Length > 0 ? " \"" + arg + "\"" : "") + "\"")
            {
                WorkingDirectory = Dir,
                UseShellExecute = false,
                CreateNoWindow = true,
                RedirectStandardOutput = true,
                RedirectStandardError = true,
                RedirectStandardInput = true,
            };
            if (HomeGiven) psi.EnvironmentVariables["LM_HOME"] = Home;
            if (Get("waitfor", "").Length > 0) psi.EnvironmentVariables["LM_WAIT_FOR"] = Get("waitfor", "");
            var p = new Process { StartInfo = psi, EnableRaisingEvents = true };
            p.OutputDataReceived += (s, e) => { if (e.Data != null) line(e.Data); };
            p.ErrorDataReceived += (s, e) => { if (e.Data != null) line(e.Data); };
            p.Exited += (s, e) => done();
            p.Start();
            p.StandardInput.Close(); // a "pause" in the script goes on by itself
            p.BeginOutputReadLine();
            p.BeginErrorReadLine();
            return p;
        }
    }

    // ==================================================================== the window
    class MainForm : Form
    {
        readonly App app;
        static readonly Color Bg = Color.FromArgb(20, 21, 27), Side = Color.FromArgb(28, 29, 38), Card = Color.FromArgb(34, 36, 46),
            Text1 = Color.FromArgb(236, 236, 240), Text2 = Color.FromArgb(160, 162, 176), Accent = Color.FromArgb(214, 51, 132), Ok = Color.FromArgb(80, 200, 140);
        readonly Panel content = new Panel { Dock = DockStyle.Fill, BackColor = Bg, Padding = new Padding(28, 22, 28, 22) };
        readonly Dictionary<string, Control> pages = new Dictionary<string, Control>();
        readonly List<Button> nav = new List<Button>();
        Label status, gameLabel, versionLabel, shaderStatus;
        LinkLabel checkLink;
        Button playButton, updateButton, anywayButton;
        TextBox log;
        Process running;
        List<App.Closed> closedApps = new List<App.Closed>();
        Release pending;
        bool loading;

        readonly bool autoPlay;

        public MainForm(App app, string firstPage, bool play)
        {
            autoPlay = play;
            this.app = app;
            // Every size below is for 100 % (96 dots an inch); at ResumeLayout, the end of this constructor, the whole
            // window is scaled to the screen's own setting (Program: SetProcessDPIAware).
            SuspendLayout();
            AutoScaleDimensions = new SizeF(96F, 96F);
            AutoScaleMode = AutoScaleMode.Dpi;
            Text = "Leonida Launcher" + (app.Name.Length > 0 ? " - " + app.Name : "");
            ClientSize = new Size(900, 640);
            MinimumSize = new Size(760, 560);
            BackColor = Bg; ForeColor = Text1;
            Font = new Font("Segoe UI", 10f);
            StartPosition = FormStartPosition.CenterScreen;
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }

            var side = new Panel { Dock = DockStyle.Left, Width = 190, BackColor = Side, Padding = new Padding(0, 18, 0, 0) };
            var title = new Label { Text = "LEONIDA", Font = new Font("Segoe UI Semibold", 18f), ForeColor = Text1, AutoSize = false, Height = 40, Dock = DockStyle.Top, TextAlign = ContentAlignment.MiddleCenter };
            var sub = new Label { Text = "merged build", ForeColor = Text2, AutoSize = false, Height = 26, Dock = DockStyle.Top, TextAlign = ContentAlignment.TopCenter };
            var navPanel = new FlowLayoutPanel { Dock = DockStyle.Fill, FlowDirection = FlowDirection.TopDown, WrapContents = false, Padding = new Padding(12, 18, 12, 0) };
            foreach (string name in new[] { "Play", "Settings", "Shaders", "Help" })
            {
                string n = name;
                var b = new Button { Text = "   " + name, Width = 166, Height = 42, FlatStyle = FlatStyle.Flat, TextAlign = ContentAlignment.MiddleLeft, ForeColor = Text1, BackColor = Side, Margin = new Padding(0, 0, 0, 6), Cursor = Cursors.Hand, Tag = name };
                b.FlatAppearance.BorderSize = 0;
                b.Click += (s, e) => ShowPage(n);
                nav.Add(b); navPanel.Controls.Add(b);
            }
            versionLabel = new Label { Dock = DockStyle.Bottom, Height = 54, ForeColor = Text2, Font = new Font("Segoe UI", 8.5f), TextAlign = ContentAlignment.MiddleCenter, Text = "" };
            checkLink = new LinkLabel { Text = "Check for updates now", Dock = DockStyle.Bottom, Height = 26, TextAlign = ContentAlignment.MiddleCenter, LinkColor = Text2, ActiveLinkColor = Text1, Font = new Font("Segoe UI", 8.5f) };
            checkLink.LinkClicked += (s, e) => StartUpdateCheck(false, true);
            side.Controls.Add(navPanel); side.Controls.Add(versionLabel); side.Controls.Add(checkLink); side.Controls.Add(sub); side.Controls.Add(title);
            Controls.Add(content); Controls.Add(side);

            pages["Play"] = BuildPlay();
            pages["Settings"] = BuildSettings();
            pages["Shaders"] = BuildShaders();
            pages["Help"] = BuildHelp();
            foreach (var p in pages.Values) { p.Dock = DockStyle.Fill; p.Visible = false; content.Controls.Add(p); }
            ShowPage(pages.ContainsKey(firstPage) ? firstPage : "Play");
            var every = new System.Windows.Forms.Timer();
            int minutes;
            if (!int.TryParse(app.Get("checkminutes", "15"), out minutes) || minutes < 1) minutes = 15;
            every.Interval = minutes * 60000;
            every.Tick += (s, e) => { StartUpdateCheck(false, false); ShowUpdate(); };
            Shown += (s, e) =>
            {
                if (Program.Snapshot) return;
                RefreshGame();
                if (autoPlay) { Play(); StartUpdateCheck(false, false); }
                else if (Environment.GetCommandLineArgs().Contains("--check-now")) StartUpdateCheck(false, true); // for tests: the button, nothing applied
                else StartUpdateCheck(true, false);
                every.Start();
            };
            FormClosing += (s, e) =>
            {
                if (running != null && !running.HasExited)
                {
                    var a = MessageBox.Show(this, "The game is running. Close the launcher anyway? The game keeps running.", "Leonida Launcher", MessageBoxButtons.YesNo);
                    if (a != DialogResult.Yes) e.Cancel = true;
                }
            };
            var tidy = Path.Combine(app.Dir, "Leonida Launcher.old.exe");
            try { if (File.Exists(tidy)) File.Delete(tidy); } catch { }
            ResumeLayout(false);
            PerformLayout();
        }

        /// <summary>The dots per inch the window is drawn at (for the test switch --snapshot).</summary>
        public int DeviceDpiOrSystem()
        {
            using (var g = CreateGraphics()) return (int)Math.Round(g.DpiX);
        }

        void ShowPage(string name)
        {
            foreach (var kv in pages) kv.Value.Visible = kv.Key == name;
            foreach (var b in nav) b.BackColor = (string)b.Tag == name ? Card : Side;
            if (name == "Settings") LoadSettings();
        }

        static Label Heading(string text) { return new Label { Text = text, Font = new Font("Segoe UI Semibold", 15f), ForeColor = Text1, AutoSize = true, Margin = new Padding(0, 0, 0, 10) }; }
        static Label Note(string text, int width) { return new Label { Text = text, ForeColor = Text2, MaximumSize = new Size(width, 0), AutoSize = true, Margin = new Padding(0, 0, 0, 12) }; }

        Button MakeButton(string text, bool primary)
        {
            var b = new Button { Text = text, AutoSize = false, Height = primary ? 58 : 38, Width = primary ? 260 : 230, FlatStyle = FlatStyle.Flat, BackColor = primary ? Accent : Card, ForeColor = Color.White, Cursor = Cursors.Hand, Margin = new Padding(0, 0, 12, 12) };
            if (primary) b.Font = new Font("Segoe UI Semibold", 15f);
            b.FlatAppearance.BorderSize = 0;
            return b;
        }

        // ---------------------------------------------------------------- Play
        Control BuildPlay()
        {
            var page = new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoScroll = true };
            page.Controls.Add(Heading("Play"));
            gameLabel = Note("", 620);
            var change = new LinkLabel { Text = "Choose the game's .exe ...", LinkColor = Accent, ActiveLinkColor = Text1, AutoSize = true, Margin = new Padding(0, 0, 0, 16) };
            change.Click += (s, e) => ChooseGame();
            playButton = MakeButton("PLAY", true);
            playButton.Click += (s, e) => Play();
            status = new Label { Text = "", ForeColor = Text1, MaximumSize = new Size(620, 0), AutoSize = true, Margin = new Padding(0, 4, 0, 10) };
            anywayButton = MakeButton("PLAY NOW ANYWAY", false);
            anywayButton.Visible = false;
            anywayButton.Click += (s, e) => PlayAnyway(); // not shown: the game never starts before everything is prepared
            updateButton = MakeButton("Update now", false);
            updateButton.Width = 300;
            updateButton.Font = new Font("Segoe UI Semibold", 11f);
            updateButton.Visible = false;
            updateButton.Click += (s, e) => DoUpdate();
            log = new TextBox { Multiline = true, ReadOnly = true, ScrollBars = ScrollBars.Vertical, Width = 620, Height = 190, BackColor = Card, ForeColor = Text2, BorderStyle = BorderStyle.None, Font = new Font("Consolas", 8.5f), Margin = new Padding(0, 6, 0, 0) };
            var tip = Note("Quit the game with Alt+F4 in the game (it then saves what it compiled). F1 in the game opens its settings menu; this launcher's Settings page changes the same file.", 620);
            page.Controls.AddRange(new Control[] { gameLabel, change, playButton, status, anywayButton, updateButton, tip, log });
            return page;
        }

        void RefreshGame()
        {
            string g = app.GamePath();
            gameLabel.Text = g.Length > 0 ? "Game: " + g : "The game was not found. Choose its .exe (the large one in the game's folder).";
            gameLabel.ForeColor = g.Length > 0 ? Text2 : Accent;
            int preset = app.PresetInUse();
            status.Text = "Settings: " + (preset >= 0 ? App.Presets[preset][1] : "settings.txt (changed by hand)");
            string v = app.InstalledVersion();
            versionLabel.Text = (v.Length > 0 ? v : "version unknown") + (app.Name.Length > 0 ? "\n" + app.Name : "");
        }

        void ChooseGame()
        {
            using (var d = new OpenFileDialog { Title = "The game's .exe", Filter = "Programs (*.exe)|*.exe" })
                if (d.ShowDialog(this) == DialogResult.OK) { app.SetGamePath(d.FileName); RefreshGame(); }
        }

        void Say(string line)
        {
            if (InvokeRequired) { BeginInvoke(new Action<string>(Say), line); return; }
            log.AppendText(line + "\r\n");
            string t = line.Trim();
            if (t.Length > 0 && !t.StartsWith("rem ")) status.Text = t.Length > 160 ? t.Substring(0, 160) + " ..." : t;
        }

        void Play()
        {
            if (running != null && !running.HasExited) { status.Text = "Already running."; return; }
            string g = app.GamePath();
            if (g.Length == 0) { ChooseGame(); g = app.GamePath(); if (g.Length == 0) return; }
            if (pending != null && !app.GameRunning()) { DoUpdate(); return; }
            // Windows 10 needs Microsoft's newer Direct3D 12 runtime beside leonida.exe, once (the package's own script).
            if (app.NeedsD3D12())
            {
                log.Clear();
                Say("Getting Microsoft's Direct3D 12 runtime (once, Windows 10) ...");
                playButton.Enabled = false;
                running = app.Run("Get D3D12 (Windows 10 only).cmd", "", Say, () => BeginInvoke(new Action(() =>
                {
                    running = null; playButton.Enabled = true;
                    if (app.NeedsD3D12()) status.Text = "Direct3D 12 could not be fetched: see the text below.";
                    else Play();
                })));
                return;
            }
            string adapter = app.Get("adapter", "");
            if (adapter.Length > 0 && !App.ReadVars(app.MenuFile).ContainsKey("LEONIDA_ADAPTER")) app.SetMenuValue("LEONIDA_ADAPTER", adapter);
            // Every pipeline of the game made before it starts, always: the preload first. When all are made already it
            // only checks (seconds). On a computer where the game never ran yet it has nothing to go by and ends at once.
            log.Clear();
            // A preload in its own window is ended and run here instead, so that the game never starts before it is done.
            App.EndPreloadsElsewhere();
            playButton.Enabled = false; playButton.Text = "PREPARING ...";
            preloadCancelled = false;
            lastPreloadEnd = "";
            Say("Making every shader and pipeline of the game ready before it starts ...");
            preloading = app.Run("Preload ALL shaders once (takes hours).cmd", g, PreloadLine, () => BeginInvoke(new Action(() =>
            {
                preloading = null;
                if (preloadCancelled) return;
                if (lastPreloadEnd == "done") StartGame();
                else
                {
                    // Not complete (stopped, no space, a failure): the game is NOT started (no compiling while playing).
                    playButton.Enabled = true; playButton.Text = "PLAY";
                    status.Text = "Not everything is prepared yet, so the game was not started: " + (lastPreloadEnd.Length > 0 ? lastPreloadEnd : "the preparation ended early (see the text below)") + ". Press PLAY to go on.";
                }
            })));
        }

        Process preloading;
        bool preloadCancelled;
        string lastPreloadEnd = "";

        void PreloadLine(string line)
        {
            if (InvokeRequired) { BeginInvoke(new Action<string>(PreloadLine), line); return; }
            log.AppendText(line + "\r\n");
            var m = System.Text.RegularExpressions.Regex.Match(line, @"made: (\d+) of (\d+); (\d+) left");
            var r = System.Text.RegularExpressions.Regex.Match(line, @"^\s*(\d+) of (\d+), (\d+) s");
            if (m.Success) status.Text = "Preparing shaders before the game: " + m.Groups[1].Value + " of " + m.Groups[2].Value + " made, " + m.Groups[3].Value + " left. (Only once; after a new graphics driver again.)";
            else if (r.Success) status.Text = "Preparing shaders before the game: this round " + r.Groups[1].Value + " of " + r.Groups[2].Value + " ...";
            else if (line.Contains("DONE")) { status.Text = "All shaders are ready."; lastPreloadEnd = "done"; }
            else if (line.Contains("has not been started on this computer"))
            {
                // The game's list of its pipelines is written by its first run: nothing can be prepared before it.
                status.Text = "First start on this computer: the game has to run once to list its shaders. Quit it with Alt+F4 once it is in the world; the next PLAY then prepares everything before the game.";
                lastPreloadEnd = "done";
            }
            else if (line.Contains("stopped:")) lastPreloadEnd = line.Trim();
            else if (line.Contains("round stopped")) lastPreloadEnd = "the game or a launcher was started meanwhile";
        }

        void PlayAnyway()
        {
            preloadCancelled = true;
            if (preloading != null && !preloading.HasExited)
                try { Process.Start(new ProcessStartInfo("taskkill", "/PID " + preloading.Id + " /T /F") { CreateNoWindow = true, UseShellExecute = false }).WaitForExit(); } catch { }
            preloading = null;
            anywayButton.Visible = false;
            StartGame();
        }

        void StartGame()
        {
            string g = app.GamePath();
            playButton.Enabled = false; playButton.Text = "STARTING ...";
            closedApps = app.CloseApps(Say);
            Say("Getting shaders and pipelines ready, then the game starts ...");
            running = app.Run("Play.cmd", g, Say, () => BeginInvoke(new Action(GameEnded)));
            var watch = new System.Windows.Forms.Timer { Interval = 1500 };
            watch.Tick += (s, e) =>
            {
                if (running == null || running.HasExited) { watch.Stop(); return; }
                foreach (var p in App.Programs.SelectMany(name => Process.GetProcessesByName(name)))
                    if (p.MainWindowHandle != IntPtr.Zero)
                    {
                        playButton.Text = "PLAYING";
                        status.Text = "Playing. Quit with Alt+F4 in the game.";
                        WindowState = FormWindowState.Minimized;
                        watch.Stop();
                        return;
                    }
            };
            watch.Start();
        }

        void GameEnded()
        {
            app.ReopenApps(closedApps);
            closedApps.Clear();
            playButton.Enabled = true; playButton.Text = "PLAY";
            if (WindowState == FormWindowState.Minimized) WindowState = FormWindowState.Normal;
            status.Text = "The game has ended.";
            running = null;
            ShowUpdate();
        }

        // ---------------------------------------------------------------- update
        bool checking;

        /// <summary>Busy: the game, or a step of the launcher (preparing, playing) is running.</summary>
        bool Busy()
        {
            return app.GameRunning() || (running != null && !running.HasExited) || (preloading != null && !preloading.HasExited);
        }

        /// <summary>Asks GitHub for the latest release. At opening a newer one is put in place at once (if nothing
        /// runs); the checks every few minutes while the launcher is open, and the manual one, show the UPDATE button.</summary>
        void StartUpdateCheck(bool applyNow, bool manual)
        {
            if (!manual && app.Get("update", "on").Equals("off", StringComparison.OrdinalIgnoreCase)) return;
            if (checking) return;
            checking = true;
            if (manual) checkLink.Text = "Checking ...";
            new Thread(() =>
            {
                var r = app.CheckUpdate();
                BeginInvoke(new Action(() =>
                {
                    checking = false;
                    checkLink.Text = "Check for updates now";
                    if (r == null)
                    {
                        if (manual) checkLink.Text = "No answer from GitHub: " + app.LastError;
                        return;
                    }
                    if (r.Tag == app.InstalledVersion())
                    {
                        pending = null; ShowUpdate();
                        versionLabel.Text = app.InstalledVersion() + " (latest)" + (app.Name.Length > 0 ? "\n" + app.Name : "");
                        if (manual) checkLink.Text = "You have the latest version";
                        return;
                    }
                    pending = r; ShowUpdate();
                    if (applyNow && !Busy()) DoUpdate();
                }));
            }) { IsBackground = true }.Start();
        }

        /// <summary>The UPDATE button: shown while a newer version is waiting, usable when nothing runs.</summary>
        void ShowUpdate()
        {
            if (pending == null) { updateButton.Visible = false; return; }
            bool busy = Busy();
            updateButton.Text = busy ? "Update to " + pending.Tag + " - after the game" : "UPDATE TO " + pending.Tag;
            updateButton.Enabled = !busy;
            updateButton.BackColor = busy ? Card : Ok;
            updateButton.Visible = true;
            versionLabel.Text = app.InstalledVersion() + "\nupdate: " + pending.Tag + (app.Name.Length > 0 ? "\n" + app.Name : "");
        }

        void DoUpdate()
        {
            if (pending == null) return;
            if (Busy()) { ShowUpdate(); status.Text = "The update waits until the game and the preparation have finished."; return; }
            var r = pending;
            playButton.Enabled = false; updateButton.Visible = false;
            status.Text = "Updating to " + r.Tag + " ...";
            new Thread(() =>
            {
                string msg;
                bool ok = app.ApplyUpdate(r, Say, out msg);
                BeginInvoke(new Action(() =>
                {
                    playButton.Enabled = true;
                    bool restart = msg.EndsWith("|restart");
                    msg = msg.Replace("|restart", "");
                    Say(ok ? "Updated: " + msg : "Not updated: " + msg);
                    if (ok) pending = null; else ShowUpdate();
                    RefreshGame();
                    if (ok && restart)
                    {
                        Process.Start(new ProcessStartInfo(Path.Combine(app.Dir, App.LauncherExe)) { UseShellExecute = true, WorkingDirectory = app.Dir });
                        Close();
                    }
                }));
            }) { IsBackground = true }.Start();
        }

        // ---------------------------------------------------------------- Settings
        ComboBox presetBox, scaleBox, capBox, dlssBox, fgBox;
        CheckBox fpsBox, fullBox, rtBox, nvidiaBox;
        Label savedNote, engineNote;
        // (3 Dec 2026) DLSS and frame generation. leonida.exe has no DLSS that works with the Series X profile (its
        // DLSS path leaves the world unlit), so these run with the package's second program, darner.exe, as ray
        // tracing does (rt-engine.ps1). Darner's names; kept in the F1 file as LEONIDA_MENU_DLSS / _FRAMEGEN.
        static readonly string[][] DlssModes =
        {
            new[] { "off", "Off - native resolution, sharpest" },
            new[] { "dlaa", "DLAA - native resolution, smoother edges" },
            new[] { "quality", "Quality - lower resolution, faster" },
            new[] { "balanced", "Balanced - lower still" },
            new[] { "performance", "Performance - half the lines" },
            new[] { "ultraperformance", "Ultra Performance - fastest, softest" },
        };
        static readonly string[][] FrameGens = { new[] { "0", "Off" }, new[] { "2", "On - twice the frames shown" } };
        // (3 Dec 2026) Series S stops the game at start above 0.7: the start scripts use 0.7 there (menu-settings.ps1).
        static readonly string[][] Scales = { new[] { "1", "Native - sharpest (Series S: 0.7)" }, new[] { "0.75", "0.75 (Series S: 0.7)" }, new[] { "0.7", "0.7 - most for Series S" }, new[] { "0.6667", "0.667" }, new[] { "0.5", "0.5 - fastest" } };
        static readonly string[][] Caps = { new[] { "", "Game's own (60)" }, new[] { "30", "30" }, new[] { "60", "60" }, new[] { "120", "120" }, new[] { "0", "None" } };

        Control BuildSettings()
        {
            var page = new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoScroll = true };
            page.Controls.Add(Heading("Settings"));
            page.Controls.Add(Note("Saved as soon as you change them; they apply from the next start. The game's F1 menu changes the same settings.", 620));
            var grid = new TableLayoutPanel { ColumnCount = 2, AutoSize = true, Margin = new Padding(0, 0, 0, 10) };
            grid.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 190));
            grid.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 430));
            presetBox = Combo(App.Presets.Select(p => p[1]).Concat(new[] { "settings.txt (changed by hand)" }));
            scaleBox = Combo(Scales.Select(s => s[1]));
            capBox = Combo(Caps.Select(c => c[1]));
            fpsBox = Check("Show the frame rate at the top");
            fullBox = Check("Full screen (no border)");
            // With the ray tracing program in the folder (darner.exe) the game is started with it while this is on.
            rtBox = Check(app.HasRayTracingProgram
                ? "Ray tracing (on the card's ray tracing hardware)"
                : "Ray tracing - experimental: very slow, picture faults");
            nvidiaBox = Check("Use the NVIDIA card (laptops with two graphics chips)");
            dlssBox = Combo(DlssModes.Select(d => d[1]));
            fgBox = Combo(FrameGens.Select(f => f[1]));
            dlssBox.Enabled = fgBox.Enabled = app.HasRayTracingProgram;
            Row(grid, "Graphics", presetBox);
            Row(grid, "Render scale", scaleBox);
            Row(grid, "Frame rate limit", capBox);
            Row(grid, "DLSS (NVIDIA RTX)", dlssBox);
            Row(grid, "Frame generation", fgBox);
            Row(grid, "", fpsBox);
            Row(grid, "", fullBox);
            Row(grid, "", nvidiaBox);
            Row(grid, "", rtBox);
            page.Controls.Add(grid);
            engineNote = Note("", 620);
            page.Controls.Add(engineNote);
            savedNote = Note("", 620);
            var reset = MakeButton("Reset to the defaults", false);
            reset.Click += (s, e) => { app.ResetMenu(); LoadSettings(); savedNote.Text = "Back to the defaults of the graphics choice above."; };
            page.Controls.Add(savedNote); page.Controls.Add(reset);
            presetBox.SelectedIndexChanged += (s, e) => { if (loading) return; if (presetBox.SelectedIndex < App.Presets.Length) { app.UsePreset(presetBox.SelectedIndex); Saved(); LoadSettings(); } };
            scaleBox.SelectedIndexChanged += (s, e) => { if (!loading) { app.SetMenuValue("LEONIDA_RENDER_SCALE", Scales[scaleBox.SelectedIndex][0]); Saved(); } };
            capBox.SelectedIndexChanged += (s, e) => { if (!loading) { app.SetMenuValue("LEONIDA_FPS_CAP", Caps[capBox.SelectedIndex][0]); Saved(); } };
            fpsBox.CheckedChanged += (s, e) => { if (!loading) { app.SetMenuValue("LEONIDA_FPS_LINE", fpsBox.Checked ? "1" : "0"); Saved(); } };
            fullBox.CheckedChanged += (s, e) => { if (!loading) { app.SetMenuValue("LEONIDA_FULLSCREEN", fullBox.Checked ? "1" : "0"); Saved(); } };
            rtBox.CheckedChanged += (s, e) => { if (!loading) { app.SetMenuValue("LEONIDA_BVH_BUILDER", rtBox.Checked ? "1" : ""); Saved(); } };
            dlssBox.SelectedIndexChanged += (s, e) => { if (!loading) { app.SetMenuValue("LEONIDA_MENU_DLSS", DlssModes[dlssBox.SelectedIndex][0]); Saved(); } };
            fgBox.SelectedIndexChanged += (s, e) =>
            {
                if (loading) return;
                app.SetMenuValue("LEONIDA_MENU_FRAMEGEN", FrameGens[fgBox.SelectedIndex][0]);
                // (leonida.exe's F1 "FSR 3 FRAME GEN" asks for it too: off here turns that off as well.)
                if (fgBox.SelectedIndex == 0) app.SetMenuValue("LEONIDA_FSR_FRAMEGEN", null);
                Saved();
            };
            nvidiaBox.CheckedChanged += (s, e) => { if (!loading) { app.SetMenuValue("LEONIDA_ADAPTER", nvidiaBox.Checked ? "NVIDIA" : ""); Saved(); } };
            return page;
        }

        ComboBox Combo(IEnumerable<string> items)
        {
            var c = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Width = 420, FlatStyle = FlatStyle.Flat, BackColor = Card, ForeColor = Text1 };
            c.Items.AddRange(items.Cast<object>().ToArray());
            return c;
        }

        CheckBox Check(string text) { return new CheckBox { Text = text, AutoSize = true, ForeColor = Text1, Margin = new Padding(0, 6, 0, 6) }; }

        void Row(TableLayoutPanel g, string label, Control c)
        {
            g.Controls.Add(new Label { Text = label, ForeColor = Text2, AutoSize = true, Margin = new Padding(0, 8, 10, 8) });
            g.Controls.Add(c);
        }

        void Saved() { savedNote.Text = "Saved. Applies from the next start."; savedNote.ForeColor = Ok; ShowEngine(); RefreshGame(); }

        /// <summary>Which program the next start uses, as Play.cmd and rt-engine.ps1 decide it.</summary>
        void ShowEngine()
        {
            if (!app.HasRayTracingProgram)
            {
                engineNote.Text = "DLSS and frame generation need darner.exe in this launcher's folder (it comes with the download).";
                return;
            }
            bool rt = rtBox.Checked, dlss = dlssBox.SelectedIndex > 0, fg = fgBox.SelectedIndex > 0;
            var t = new StringBuilder();
            if (rt || dlss || fg)
                t.Append("The next start uses Darner, the package's second program: it has DLSS, frame generation and ray tracing on the card's ray tracing hardware. ");
            else
                t.Append("The next start uses Leonida, the faster program without DLSS, frame generation or ray tracing. ");
            if (fg && rt) t.Append("Frame generation stays off while ray tracing is on (the two together lost the graphics card on an RTX 3090). ");
            else if (fg && dlssBox.SelectedIndex <= 1) t.Append("Frame generation runs with DLAA at native resolution. ");
            engineNote.Text = t.ToString().Trim();
        }

        void LoadSettings()
        {
            loading = true;
            try
            {
                int p = app.PresetInUse();
                presetBox.SelectedIndex = p >= 0 ? p : App.Presets.Length;
                string scale = app.Value("LEONIDA_RENDER_SCALE");
                int si = Array.FindIndex(Scales, s => s[0] == scale);
                scaleBox.SelectedIndex = si >= 0 ? si : 0;
                string cap = app.Value("LEONIDA_FPS_CAP");
                int ci = Array.FindIndex(Caps, c => c[0] == cap);
                capBox.SelectedIndex = ci >= 0 ? ci : 0;
                fpsBox.Checked = app.Value("LEONIDA_FPS_LINE") != "0";
                fullBox.Checked = app.Value("LEONIDA_FULLSCREEN") == "1";
                rtBox.Checked = app.Value("LEONIDA_BVH_BUILDER") == "1";
                nvidiaBox.Checked = app.Value("LEONIDA_ADAPTER").Length > 0;
                string dlss = app.Value("LEONIDA_MENU_DLSS");
                int di = Array.FindIndex(DlssModes, d => d[0] == dlss);
                dlssBox.SelectedIndex = di >= 0 ? di : 0;
                string fg = app.Value("LEONIDA_MENU_FRAMEGEN");
                bool fgOn = fg.Length > 0 ? fg != "0" && fg != "1" : app.Value("LEONIDA_FSR_FRAMEGEN") == "1";
                fgBox.SelectedIndex = fgOn ? 1 : 0;
                savedNote.Text = "";
                ShowEngine();
            }
            finally { loading = false; }
        }

        // ---------------------------------------------------------------- Shaders
        Control BuildShaders()
        {
            var page = new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoScroll = true };
            page.Controls.Add(Heading("Shaders"));
            page.Controls.Add(Note("PLAY gets everything ready by itself: the game's shaders are translated (minutes the very first time on a computer, seconds after) and the pipelines earlier sessions drew with are made, before the game starts. A place the game draws for the first time on this computer is compiled once, while you play.", 620));
            var prep = MakeButton("Get shaders ready now", false);
            prep.Click += (s, e) => RunTool("Prepare only (without starting the game).cmd", "Getting shaders ready ...");
            page.Controls.Add(prep);
            page.Controls.Add(Note("Preload everything: makes every pipeline the game knows, once, so that new places do not stutter. It takes long (hours on many computers), runs at low priority in its own window, waits while the game runs, and can be closed at any time: started again, it goes on where it was. Start the game once before it.", 620));
            var all = MakeButton("Preload everything (long, once)", false);
            all.Click += (s, e) =>
            {
                if (App.PreloadRunningElsewhere()) { shaderStatus.Text = "It is running already (PLAY ends it and goes on in this window)."; return; }
                var psi = new ProcessStartInfo("cmd.exe", "/c \"\"" + Path.Combine(app.Dir, "Preload ALL shaders once (takes hours).cmd") + "\" \"" + app.GamePath() + "\"\"") { UseShellExecute = false, WorkingDirectory = app.Dir };
                if (app.HomeGiven) psi.EnvironmentVariables["LM_HOME"] = app.Home;
                if (app.Get("waitfor", "").Length > 0) psi.EnvironmentVariables["LM_WAIT_FOR"] = app.Get("waitfor", "");
                Process.Start(psi);
                shaderStatus.Text = "Started in its own window.";
            };
            page.Controls.Add(all);
            shaderStatus = Note("", 620);
            page.Controls.Add(shaderStatus);
            return page;
        }

        void RunTool(string cmd, string what)
        {
            if (running != null && !running.HasExited) { shaderStatus.Text = "Busy: the game or another step is running."; return; }
            ShowPage("Play"); log.Clear(); Say(what);
            playButton.Enabled = false;
            running = app.Run(cmd, app.GamePath(), Say, () => BeginInvoke(new Action(() => { playButton.Enabled = true; running = null; status.Text = "Done."; })));
        }

        // ---------------------------------------------------------------- Help
        Control BuildHelp()
        {
            var page = new FlowLayoutPanel { FlowDirection = FlowDirection.TopDown, WrapContents = false, AutoScroll = true };
            page.Controls.Add(Heading("Help"));
            page.Controls.Add(Note("Quit the game with Alt+F4 in the game, and give it a few seconds: it saves what it compiled then. Ending it any other way means compiling those again next time.", 620));
            page.Controls.Add(Note("This launcher looks for a newer version on GitHub each time it opens and puts it in place by itself (never while the game runs). Your game path, settings.txt and launcher.ini are kept.", 620));
            page.Controls.Add(Note("Something wrong? The last start's text is on the Play page below the button: copy it when you report a problem.", 620));
            var folder = MakeButton("Open this launcher's folder", false);
            folder.Click += (s, e) => Process.Start("explorer.exe", "\"" + app.Dir + "\"");
            var guide = MakeButton("Open the guide (README.txt)", false);
            guide.Click += (s, e) => { var f = Path.Combine(app.Dir, "README.txt"); if (File.Exists(f)) Process.Start("notepad.exe", "\"" + f + "\""); };
            page.Controls.Add(folder); page.Controls.Add(guide);
            return page;
        }
    }
}
