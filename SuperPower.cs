using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Management;
using System.Runtime.InteropServices;
using System.ServiceProcess;
using System.Windows.Forms;
using Microsoft.Win32;

[assembly: System.Reflection.AssemblyTitle("SuperPower")]
[assembly: System.Reflection.AssemblyDescription("Windows super power saving mode")]
[assembly: System.Reflection.AssemblyProduct("SuperPower")]
[assembly: System.Reflection.AssemblyVersion("1.0.3.0")]
[assembly: System.Reflection.AssemblyFileVersion("1.0.3.0")]

namespace SuperPower
{
    internal static class Program
    {
        [DllImport("user32.dll")]
        private static extern bool SetProcessDPIAware();

        [DllImport("user32.dll")]
        private static extern uint GetDpiForSystem();

        internal static float SystemDpiScale()
        {
            try
            {
                uint dpi = GetDpiForSystem();
                if (dpi >= 72 && dpi <= 480) return dpi / 96f;
            }
            catch { }
            using (Graphics g = Graphics.FromHwnd(IntPtr.Zero))
            {
                return g.DpiX / 96f;
            }
        }

        [STAThread]
        private static void Main()
        {
            SetProcessDPIAware();
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new MainForm());
        }
    }

    internal sealed class RoundedPanel : Panel
    {
        public int Radius = 10;
        public Color BorderColor = Color.FromArgb(233, 233, 233);
        public Color FillColor = Color.FromArgb(250, 250, 250);

        public RoundedPanel()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                     ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
            BackColor = Color.White;
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            Rectangle rect = new Rectangle(0, 0, Width - 1, Height - 1);
            using (GraphicsPath path = RoundRect(rect, Radius))
            using (SolidBrush fill = new SolidBrush(FillColor))
            using (Pen pen = new Pen(BorderColor))
            {
                e.Graphics.FillPath(fill, path);
                e.Graphics.DrawPath(pen, path);
            }
        }

        public static GraphicsPath RoundRect(Rectangle rect, int radius)
        {
            GraphicsPath path = new GraphicsPath();
            int d = radius * 2;
            if (d <= 0) { path.AddRectangle(rect); return path; }
            path.AddArc(rect.X, rect.Y, d, d, 180, 90);
            path.AddArc(rect.Right - d, rect.Y, d, d, 270, 90);
            path.AddArc(rect.Right - d, rect.Bottom - d, d, d, 0, 90);
            path.AddArc(rect.X, rect.Bottom - d, d, d, 90, 90);
            path.CloseFigure();
            return path;
        }
    }

    internal sealed class ToggleSwitch : Control
    {
        private static readonly Color OnColor = Color.FromArgb(229, 57, 53);
        private bool isOn;
        private float pos;
        private readonly Timer anim;

        public bool Checked
        {
            get { return isOn; }
            set
            {
                if (isOn == value) return;
                isOn = value;
                anim.Start();
            }
        }

        public ToggleSwitch()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                     ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
            SetStyle(ControlStyles.StandardClick | ControlStyles.StandardDoubleClick, false);
            Size = new Size(52, 28);
            Cursor = Cursors.Hand;
            AccessibleRole = AccessibleRole.CheckButton;
            BackColor = Color.FromArgb(250, 250, 250);
            anim = new Timer();
            anim.Interval = 15;
            anim.Tick += delegate
            {
                float target = isOn ? 1f : 0f;
                pos += (target - pos) * 0.35f;
                if (Math.Abs(target - pos) < 0.02f)
                {
                    pos = target;
                    anim.Stop();
                }
                Invalidate();
            };
        }

        protected override void WndProc(ref Message m)
        {
            base.WndProc(ref m);
            if (m.Msg == 0x0202 && Enabled)
            {
                OnClick(EventArgs.Empty);
            }
        }

        protected override void OnCreateControl()
        {
            base.OnCreateControl();
            pos = isOn ? 1f : 0f;
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
            Color off = Enabled ? Color.FromArgb(214, 214, 214) : Color.FromArgb(232, 232, 232);
            Color on = Enabled ? OnColor : Color.FromArgb(240, 190, 190);
            int r = (int)Math.Round(off.R + (on.R - off.R) * pos);
            int g = (int)Math.Round(off.G + (on.G - off.G) * pos);
            int b = (int)Math.Round(off.B + (on.B - off.B) * pos);
            using (GraphicsPath pill = RoundedPanel.RoundRect(new Rectangle(0, 0, Width - 1, Height - 1), Height / 2))
            using (SolidBrush fill = new SolidBrush(Color.FromArgb(r, g, b)))
            {
                e.Graphics.FillPath(fill, pill);
            }
            int knob = Height - 6;
            int x = 3 + (int)Math.Round((Width - knob - 6) * pos);
            using (SolidBrush shadow = new SolidBrush(Color.FromArgb(30, 0, 0, 0)))
            {
                e.Graphics.FillEllipse(shadow, x, 4, knob, knob);
            }
            using (SolidBrush white = new SolidBrush(Enabled ? Color.White : Color.FromArgb(248, 248, 248)))
            {
                e.Graphics.FillEllipse(white, x, 3, knob, knob);
            }
        }
    }

    internal sealed class MainForm : Form
    {
        private const string SuperGuid = "690320ac-bda6-437f-9f1c-817ccea4debb";
        private const string BalancedGuid = "381b4222-f694-41f0-9685-ff5bb260df2e";
        private static readonly Color Accent = Color.FromArgb(229, 57, 53);

        [DllImport("powrprof.dll")]
        private static extern uint PowerGetActiveScheme(IntPtr userRootPowerKey, out IntPtr activePolicyGuid);
        [DllImport("powrprof.dll")]
        private static extern uint PowerSetActiveScheme(IntPtr userRootPowerKey, ref Guid schemeGuid);
        [DllImport("kernel32.dll")]
        private static extern IntPtr LocalFree(IntPtr hMem);
        [DllImport("wininet.dll", SetLastError = true)]
        private static extern bool InternetSetOption(IntPtr hInternet, int dwOption, IntPtr lpBuffer, int dwBufferLength);

        private static string BgRoot
        {
            get
            {
                string dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "SuperPower");
                Directory.CreateDirectory(dir);
                return dir;
            }
        }
        private static readonly Color Ink = Color.FromArgb(22, 22, 22);
        private static readonly Color Muted = Color.FromArgb(122, 122, 122);
        private static readonly string[] BgServiceNames =
        {
            "SysMain", "DiagTrack", "DoSvc", "UsoSvc", "WSAIFabricSvc", "TrkWks"
        };
        private static readonly string[] BgProcessNames =
        {
            "ex1", "mihomo", "xray", "verge-mihomo", "clash-verge", "ProxyOne",
            "windhawk", "pythonw", "AutoHotkey64", "AutoHotkeyU64", "AutoHotkey",
            "Snipaste", "IDMan", "Everything", "TranslucentTB",
            "OneDrive", "Dropbox", "GoogleDriveFS", "Motrix",
            "Steam", "EpicGamesLauncher", "Battle.net",
            "QQ", "QQEX", "QQProtect", "WeChat", "Weixin", "WeChatAppEx",
            "DingTalk", "quark_cloud_drive"
        };

        private readonly float scale;
        private RoundedPanel card;
        private Panel dot;
        private Label statusLabel;
        private Label planLabel;
        private Label batteryLabel;
        private Label percentLabel;
        private ToggleSwitch modeSwitch;
        private ToggleSwitch bgSwitch;
        private Label bgStatusLabel;
        private ToolTip tip;
        private Timer stateTimer;
        private Timer bgTimer;
        private string bgMode = "off";
        private string bgStateText = string.Empty;
        private long bgRequestTicks;
        private int bgTimerTicks;
        private bool bgPreference = true;
        private bool? lastModeOn;
        private bool bgError;
        private int killedCount;
        private bool busy;

        public MainForm()
        {
            scale = Program.SystemDpiScale();
            bgPreference = LoadBgPreference();

            Text = "超级省电模式";
            BackColor = Color.White;
            AutoScaleMode = AutoScaleMode.None;
            ClientSize = new Size(S(480), S(510));
            FormBorderStyle = FormBorderStyle.FixedSingle;
            MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;
            Font = new Font("Microsoft YaHei UI", 9F);
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }

            Panel accentBar = new Panel();
            accentBar.BackColor = Accent;
            accentBar.Dock = DockStyle.Top;
            accentBar.Height = S(4);
            Controls.Add(accentBar);

            Label title = new Label();
            title.Text = "超级省电";
            title.Font = new Font("Microsoft YaHei UI", 22F, FontStyle.Bold);
            title.ForeColor = Ink;
            Place(title, 28, 24, 424, 40);
            Controls.Add(title);

            Label subtitle = new Label();
            subtitle.Text = "只保留 Word / Excel 等办公软件需要的性能";
            subtitle.Font = new Font("Microsoft YaHei UI", 9.5F);
            subtitle.ForeColor = Muted;
            Place(subtitle, 29, 64, 424, 24);
            Controls.Add(subtitle);

            card = new RoundedPanel();
            card.Radius = S(10);
            Place(card, 28, 104, 424, 112);
            Controls.Add(card);

            dot = new Panel();
            dot.BackColor = Color.FromArgb(180, 180, 180);
            Place(dot, 22, 27, 12, 12);
            using (GraphicsPath circle = new GraphicsPath())
            {
                circle.AddEllipse(0, 0, dot.Width, dot.Height);
                dot.Region = new Region(circle);
            }
            card.Controls.Add(dot);

            statusLabel = new Label();
            statusLabel.Font = new Font("Microsoft YaHei UI", 13F, FontStyle.Bold);
            statusLabel.ForeColor = Ink;
            statusLabel.BackColor = Color.Transparent;
            Place(statusLabel, 44, 16, 220, 30);
            card.Controls.Add(statusLabel);

            planLabel = new Label();
            planLabel.Font = new Font("Microsoft YaHei UI", 9F);
            planLabel.ForeColor = Muted;
            planLabel.BackColor = Color.Transparent;
            Place(planLabel, 45, 46, 250, 22);
            card.Controls.Add(planLabel);

            batteryLabel = new Label();
            batteryLabel.Font = new Font("Microsoft YaHei UI", 9F);
            batteryLabel.ForeColor = Muted;
            batteryLabel.BackColor = Color.Transparent;
            Place(batteryLabel, 45, 70, 260, 22);
            card.Controls.Add(batteryLabel);

            percentLabel = new Label();
            percentLabel.Font = new Font("Microsoft YaHei UI", 24F, FontStyle.Bold);
            percentLabel.ForeColor = Ink;
            percentLabel.TextAlign = ContentAlignment.MiddleRight;
            percentLabel.BackColor = Color.Transparent;
            Place(percentLabel, 300, 26, 100, 56);
            card.Controls.Add(percentLabel);

            AddFeature("处理器最高 60%（电池）/ 80%（电源），空闲不拉高频", 236);
            AddFeature("屏幕亮度 40%，空闲 10 分钟自动关屏", 263);
            AddFeature("核显与无线网卡切到最高节能，风扇更安静", 290);
            AddFeature("Word / Excel 提到高优先级，输入和翻页保持跟手", 317);

            RoundedPanel optionCard = new RoundedPanel();
            optionCard.Radius = S(10);
            Place(optionCard, 28, 350, 424, 116);
            Controls.Add(optionCard);

            Label modeTitle = new Label();
            modeTitle.Text = "超级省电模式";
            modeTitle.Font = new Font("Microsoft YaHei UI", 11F, FontStyle.Bold);
            modeTitle.ForeColor = Ink;
            modeTitle.BackColor = Color.Transparent;
            Place(modeTitle, 22, 12, 300, 22);
            optionCard.Controls.Add(modeTitle);

            Label modeSub = new Label();
            modeSub.Text = "限制 CPU 与亮度，Word / Excel 保持正常";
            modeSub.Font = new Font("Microsoft YaHei UI", 8.5F);
            modeSub.ForeColor = Muted;
            modeSub.BackColor = Color.Transparent;
            Place(modeSub, 22, 34, 310, 18);
            optionCard.Controls.Add(modeSub);

            modeSwitch = new ToggleSwitch();
            modeSwitch.AccessibleName = "超级省电模式开关";
            Place(modeSwitch, 350, 14, 52, 28);
            modeSwitch.Click += delegate { ToggleMode(); };
            optionCard.Controls.Add(modeSwitch);

            Panel divider = new Panel();
            divider.BackColor = Color.FromArgb(236, 236, 236);
            Place(divider, 22, 62, 380, 1);
            optionCard.Controls.Add(divider);

            Label bgTitle = new Label();
            bgTitle.Text = "关闭后台程序与服务";
            bgTitle.Font = new Font("Microsoft YaHei UI", 10F);
            bgTitle.ForeColor = Ink;
            bgTitle.BackColor = Color.Transparent;
            Place(bgTitle, 22, 72, 300, 22);
            optionCard.Controls.Add(bgTitle);

            bgStatusLabel = new Label();
            bgStatusLabel.Font = new Font("Microsoft YaHei UI", 8.5F);
            bgStatusLabel.ForeColor = Muted;
            bgStatusLabel.BackColor = Color.Transparent;
            bgStatusLabel.Text = "系统服务正常运行";
            Place(bgStatusLabel, 22, 94, 310, 18);
            optionCard.Controls.Add(bgStatusLabel);

            bgSwitch = new ToggleSwitch();
            bgSwitch.AccessibleName = "后台服务开关";
            Place(bgSwitch, 350, 74, 52, 28);
            bgSwitch.Enabled = false;
            bgSwitch.Click += delegate
            {
                if (busy || bgTimer.Enabled || !IsSuperActive()) return;
                bgPreference = !bgPreference;
                bgSwitch.Checked = bgPreference;
                SaveBgPreference(bgPreference);
                if (bgPreference) BeginBackground("on");
                else BeginBackground("off");
            };
            optionCard.Controls.Add(bgSwitch);

            tip = new ToolTip();
            string serviceTip = "暂停：" + string.Join("、", BgServiceNames) + "\n并关闭 EX1、Windhawk、语音输入、IDM 等后台程序";
            tip.SetToolTip(bgStatusLabel, serviceTip);
            tip.SetToolTip(bgSwitch, serviceTip);

            Button settingsButton = new Button();
            settingsButton.Text = "打开 Windows 电源设置  ›";
            settingsButton.Font = new Font("Microsoft YaHei UI", 9F);
            settingsButton.ForeColor = Muted;
            settingsButton.FlatStyle = FlatStyle.Flat;
            settingsButton.FlatAppearance.BorderSize = 0;
            settingsButton.BackColor = Color.White;
            settingsButton.Cursor = Cursors.Hand;
            Place(settingsButton, 28, 478, 424, 26);
            settingsButton.Click += delegate { Process.Start("powercfg.cpl"); };
            Controls.Add(settingsButton);

            stateTimer = new Timer();
            stateTimer.Interval = 30000;
            stateTimer.Tick += delegate { RefreshState(true); };
            stateTimer.Start();

            bgTimer = new Timer();
            bgTimer.Interval = 400;
            bgTimer.Tick += delegate { PollBackground(); };

            Shown += delegate
            {
                RefreshState(true);
                if (IsSuperActive())
                {
                    if (bgPreference) BeginBackground("on");
                    else BeginBackground("off");
                }
            };
        }

        private int S(int value)
        {
            return (int)Math.Round(value * scale);
        }

        private void Place(Control control, int x, int y, int width, int height)
        {
            control.SetBounds(S(x), S(y), S(width), S(height));
        }

        private void AddFeature(string text, int y)
        {
            Label mark = new Label();
            mark.Text = "✓";
            mark.Font = new Font("Microsoft YaHei UI", 11F, FontStyle.Bold);
            mark.ForeColor = Accent;
            Place(mark, 28, y - 2, 22, 24);
            Controls.Add(mark);

            Label label = new Label();
            label.Text = text;
            label.Font = new Font("Microsoft YaHei UI", 9.5F);
            label.ForeColor = Color.FromArgb(60, 60, 60);
            Place(label, 52, y, 400, 24);
            Controls.Add(label);
        }

        private static string RunPowerCfg(string arguments)
        {
            ProcessStartInfo psi = new ProcessStartInfo("powercfg.exe", arguments);
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.RedirectStandardOutput = true;
            psi.RedirectStandardError = true;
            using (Process p = Process.Start(psi))
            {
                string output = p.StandardOutput.ReadToEnd() + p.StandardError.ReadToEnd();
                p.WaitForExit(8000);
                return output ?? string.Empty;
            }
        }

        private static bool IsSuperActive()
        {
            IntPtr ptr;
            if (PowerGetActiveScheme(IntPtr.Zero, out ptr) == 0 && ptr != IntPtr.Zero)
            {
                try
                {
                    Guid active = (Guid)Marshal.PtrToStructure(ptr, typeof(Guid));
                    return active == new Guid(SuperGuid);
                }
                finally { LocalFree(ptr); }
            }
            return false;
        }

        private static void SetActiveScheme(string guid)
        {
            Guid scheme = new Guid(guid);
            if (PowerSetActiveScheme(IntPtr.Zero, ref scheme) == 0) return;
            RunPowerCfg("/setactive " + guid);
        }

        private static T RunOnMta<T>(Func<T> work)
        {
            T result = default(T);
            System.Threading.Tasks.Task task = System.Threading.Tasks.Task.Factory.StartNew(delegate { result = work(); });
            task.Wait(5000);
            return result;
        }

        private static int ReadBrightness()
        {
            return RunOnMta(delegate
            {
                try
                {
                    using (ManagementObjectSearcher searcher = new ManagementObjectSearcher(
                        "root\\wmi", "SELECT CurrentBrightness FROM WmiMonitorBrightness"))
                    {
                        foreach (ManagementBaseObject item in searcher.Get())
                        {
                            object value = item["CurrentBrightness"];
                            if (value != null) return Convert.ToInt32(value);
                        }
                    }
                }
                catch { }
                return 80;
            });
        }

        private static void WriteBrightness(int value)
        {
            RunOnMta(delegate
            {
                try
                {
                    using (ManagementClass cls = new ManagementClass("root\\wmi", "WmiMonitorBrightnessMethods", null))
                    {
                        foreach (ManagementObject item in cls.GetInstances())
                        {
                            using (ManagementBaseObject inParams = item.GetMethodParameters("WmiSetBrightness"))
                            {
                                inParams["Timeout"] = 1u;
                                inParams["Brightness"] = (byte)value;
                                item.InvokeMethod("WmiSetBrightness", inParams, null);
                            }
                            item.Dispose();
                        }
                    }
                }
                catch { }
                return 0;
            });
        }

        private static void BoostOffice(bool enable)
        {
            string[] names = { "WINWORD", "EXCEL", "POWERPNT" };
            foreach (string name in names)
            {
                Process[] items;
                try { items = Process.GetProcessesByName(name); }
                catch { continue; }
                foreach (Process p in items)
                {
                    try
                    {
                        p.PriorityClass = enable ? ProcessPriorityClass.AboveNormal : ProcessPriorityClass.Normal;
                    }
                    catch { }
                    finally { p.Dispose(); }
                }
            }
        }

        private static int LoadSavedBrightness()
        {
            try
            {
                using (RegistryKey key = Registry.CurrentUser.OpenSubKey(@"Software\SuperPower"))
                {
                    if (key != null)
                    {
                        object value = key.GetValue("SavedBrightness");
                        if (value != null) return Convert.ToInt32(value);
                    }
                }
            }
            catch { }
            return 80;
        }

        private static void SaveBrightness(int value)
        {
            try
            {
                using (RegistryKey key = Registry.CurrentUser.CreateSubKey(@"Software\SuperPower"))
                {
                    if (key != null) key.SetValue("SavedBrightness", value, RegistryValueKind.DWord);
                }
            }
            catch { }
        }

        private static bool LoadBgPreference()
        {
            try
            {
                using (RegistryKey key = Registry.CurrentUser.OpenSubKey(@"Software\SuperPower"))
                {
                    if (key != null)
                    {
                        object value = key.GetValue("BackgroundEnabled");
                        if (value != null) return Convert.ToInt32(value) != 0;
                    }
                }
            }
            catch { }
            return true;
        }

        private static void SaveBgPreference(bool enabled)
        {
            try
            {
                using (RegistryKey key = Registry.CurrentUser.CreateSubKey(@"Software\SuperPower"))
                {
                    if (key != null) key.SetValue("BackgroundEnabled", enabled ? 1 : 0, RegistryValueKind.DWord);
                }
            }
            catch { }
        }

        private static bool StartBackgroundTask(string mode)
        {
            try { File.WriteAllText(Path.Combine(BgRoot, "bgmode.txt"), mode); }
            catch { return false; }
            try
            {
                ProcessStartInfo psi = new ProcessStartInfo("schtasks.exe", "/run /tn SuperPowerBackground");
                psi.UseShellExecute = false;
                psi.CreateNoWindow = true;
                psi.RedirectStandardOutput = true;
                psi.RedirectStandardError = true;
                using (Process p = Process.Start(psi))
                {
                    p.StandardOutput.ReadToEnd();
                    p.StandardError.ReadToEnd();
                    p.WaitForExit(4000);
                    return p.ExitCode == 0;
                }
            }
            catch { return false; }
        }

        private void BeginBackground(string mode)
        {
            bgMode = mode;
            bgRequestTicks = DateTime.Now.Ticks;
            if (!StartBackgroundTask(mode))
            {
                bgError = true;
                bgStateText = string.Empty;
                bgStatusLabel.ForeColor = Color.FromArgb(190, 90, 90);
                bgStatusLabel.Text = "服务任务不可用（缺少管理员授权）";
                return;
            }
            bgError = false;
            bgStatusLabel.ForeColor = Muted;
            bgStatusLabel.Text = mode == "on" ? "正在暂停系统服务…" : "正在恢复系统服务…";
            bgTimerTicks = 0;
            bgTimer.Start();
        }

        private void PollBackground()
        {
            bgTimerTicks++;
            try
            {
                string done = Path.Combine(BgRoot, "bgdone.txt");
                if (File.Exists(done))
                {
                    string[] parts = File.ReadAllText(done).Trim().Split(';');
                    long ticks;
                    if (parts.Length >= 3 && parts[0] == bgMode &&
                        long.TryParse(parts[parts.Length - 1], out ticks) && ticks >= bgRequestTicks)
                    {
                        bgTimer.Stop();
                        bgError = false;
                        if (bgMode == "on")
                        {
                            int stopped = 0;
                            for (int i = 1; i < parts.Length - 1; i++)
                            {
                                if (parts[i].EndsWith("=Stopped", StringComparison.OrdinalIgnoreCase)) stopped++;
                            }
                            string suffix = killedCount > 0
                                ? " · 关闭 " + killedCount + " 个程序"
                                : " · 退出时自动恢复";
                            bgStateText = stopped > 0
                                ? "已暂停 " + stopped + " 项服务" + suffix
                                : "没有可暂停的系统服务";
                        }
                        else
                        {
                            bgStateText = string.Empty;
                            bgStatusLabel.Text = IsSuperActive() && !bgPreference
                                ? "已关闭，后台保持正常运行"
                                : "系统服务正常运行";
                            return;
                        }
                        bgStatusLabel.Text = bgStateText.Length > 0 ? bgStateText : "系统服务正常运行";
                        return;
                    }
                }
            }
            catch { }
            if (bgTimerTicks > 50)
            {
                bgTimer.Stop();
                bgStatusLabel.Text = "服务切换超时";
            }
        }

        private void TurnOn()
        {
            SaveBrightness(ReadBrightness());
            SetActiveScheme(SuperGuid);
            System.Threading.Thread.Sleep(350);
            WriteBrightness(40);
            BoostOffice(true);
            if (bgPreference)
            {
                killedCount = KillUserBackgroundProcesses();
                BeginBackground("on");
            }
            else
            {
                killedCount = 0;
            }
        }

        private void TurnOff()
        {
            SetActiveScheme(BalancedGuid);
            System.Threading.Thread.Sleep(350);
            WriteBrightness(LoadSavedBrightness());
            BoostOffice(false);
            killedCount = 0;
            BeginBackground("off");
        }

        private void ToggleMode()
        {
            if (busy) return;
            busy = true;
            modeSwitch.Enabled = false;
            bgSwitch.Enabled = false;
            try
            {
                if (IsSuperActive()) TurnOff();
                else TurnOn();
            }
            catch (Exception ex)
            {
                MessageBox.Show(this, "切换失败：" + ex.Message, "超级省电模式",
                    MessageBoxButtons.OK, MessageBoxIcon.Warning);
            }
            finally
            {
                busy = false;
                modeSwitch.Enabled = true;
                RefreshState(true);
            }
        }

        private static bool IsNightWindow()
        {
            int hour = DateTime.Now.Hour;
            return hour >= 22 || hour < 8;
        }

        private int KillUserBackgroundProcesses()
        {
            int killed = 0;
            bool night = IsNightWindow();
            List<string> names = new List<string>();
            foreach (Process p in Process.GetProcesses())
            {
                try
                {
                    string name = p.ProcessName;
                    bool matched = false;
                    foreach (string target in BgProcessNames)
                    {
                        if (string.Equals(name, target, StringComparison.OrdinalIgnoreCase))
                        {
                            matched = true;
                            break;
                        }
                    }
                    if (!matched && name.StartsWith("GameViewer", StringComparison.OrdinalIgnoreCase)) matched = true;
                    if (!matched) continue;
                    if (name.Equals("GameViewerService", StringComparison.OrdinalIgnoreCase)) continue;
                    if (night && name.StartsWith("GameViewer", StringComparison.OrdinalIgnoreCase)) continue;
                    p.Kill();
                    killed++;
                    names.Add(name);
                }
                catch { }
                finally { p.Dispose(); }
            }
            bool killedProxy = names.Exists(delegate(string n)
            {
                return string.Equals(n, "ex1", StringComparison.OrdinalIgnoreCase) ||
                       string.Equals(n, "xray", StringComparison.OrdinalIgnoreCase) ||
                       string.Equals(n, "mihomo", StringComparison.OrdinalIgnoreCase) ||
                       string.Equals(n, "verge-mihomo", StringComparison.OrdinalIgnoreCase);
            });
            if (killedProxy)
            {
                DisableDeadProxy();
            }
            try
            {
                File.AppendAllText(Path.Combine(BgRoot, "process.log"),
                    DateTime.Now.ToString("s") + " killed=" + killed + " " +
                    string.Join(",", names.ToArray()) + Environment.NewLine);
            }
            catch { }
            return killed;
        }

        private static void DisableDeadProxy()
        {
            try
            {
                using (RegistryKey key = Registry.CurrentUser.OpenSubKey(
                    @"Software\Microsoft\Windows\CurrentVersion\Internet Settings", true))
                {
                    if (key == null) return;
                    object server = key.GetValue("ProxyServer");
                    if (server == null || server.ToString().IndexOf("10808", StringComparison.Ordinal) < 0) return;
                    key.SetValue("ProxyEnable", 0, RegistryValueKind.DWord);
                }
                InternetSetOption(IntPtr.Zero, 39, IntPtr.Zero, 0);
                InternetSetOption(IntPtr.Zero, 37, IntPtr.Zero, 0);
            }
            catch { }
        }

        private static int RunningBgServices()
        {
            int running = 0;
            foreach (string name in BgServiceNames)
            {
                try
                {
                    using (ServiceController controller = new ServiceController(name))
                    {
                        if (controller.Status != ServiceControllerStatus.Stopped &&
                            controller.Status != ServiceControllerStatus.StopPending)
                        {
                            running++;
                        }
                    }
                }
                catch { }
            }
            return running;
        }

        private void RefreshState(bool updateVisuals)
        {
            bool on = IsSuperActive();
            PowerStatus power = SystemInformation.PowerStatus;
            int percent = (int)Math.Round(power.BatteryLifePercent * 100);
            string percentText = (percent > 0 && percent <= 100) ? percent + "%" : "--";
            string line = power.PowerLineStatus == PowerLineStatus.Online ? "已接通电源" : "正在使用电池";

            if (on) BoostOffice(true);

            if (!updateVisuals)
            {
                batteryLabel.Text = "电池 " + percentText + " · " + line;
                return;
            }

            if (lastModeOn.HasValue && lastModeOn.Value != on && !bgTimer.Enabled)
            {
                if (on)
                {
                    if (bgPreference)
                    {
                        killedCount = KillUserBackgroundProcesses();
                        BeginBackground("on");
                    }
                }
                else
                {
                    killedCount = 0;
                    BeginBackground("off");
                }
            }
            lastModeOn = on;

            statusLabel.Text = on ? "已开启" : "未开启";
            planLabel.Text = "电源方案：" + (on ? "超级省电" : "最佳能效");
            batteryLabel.Text = "电池 " + percentText + " · " + line;
            percentLabel.Text = percentText;

            modeSwitch.Checked = on;
            bgSwitch.Enabled = on;

            if (on)
            {
                bgSwitch.Checked = bgPreference;
                if (!bgPreference)
                {
                    bgStatusLabel.Text = "已关闭，后台保持正常运行";
                }
                else if (bgError)
                {
                    bgStatusLabel.Text = "服务任务不可用（缺少管理员授权）";
                }
                else
                {
                    if (bgStateText.StartsWith("已暂停", StringComparison.Ordinal) && !bgTimer.Enabled)
                    {
                        int running = RunningBgServices();
                        int stopped = BgServiceNames.Length - running;
                        string suffix = killedCount > 0
                            ? " · 关闭 " + killedCount + " 个程序"
                            : " · 退出时自动恢复";
                        bgStateText = running == 0
                            ? "已暂停 " + BgServiceNames.Length + " 项服务" + suffix
                            : "已暂停 " + stopped + "/" + BgServiceNames.Length + " 项 · " + running + " 项被系统重启";
                    }
                    bgStatusLabel.Text = bgStateText.Length > 0 ? bgStateText : "准备暂停系统服务…";
                }
            }
            else
            {
                bgSwitch.Checked = false;
                bgError = false;
                bgStateText = string.Empty;
                bgStatusLabel.Text = bgTimer.Enabled ? "正在恢复系统服务…" : "系统服务正常运行";
            }

            card.FillColor = on ? Color.FromArgb(255, 247, 247) : Color.FromArgb(250, 250, 250);
            card.BorderColor = on ? Color.FromArgb(243, 205, 205) : Color.FromArgb(233, 233, 233);
            card.Invalidate();
            dot.BackColor = on ? Accent : Color.FromArgb(185, 185, 185);
            statusLabel.ForeColor = on ? Accent : Color.FromArgb(70, 70, 70);
            percentLabel.ForeColor = on ? Accent : Ink;
        }
    }
}
