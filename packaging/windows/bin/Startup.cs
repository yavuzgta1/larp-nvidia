using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows.Forms;

namespace LarpNvidia {
    public sealed class StartupState {
        private readonly HashSet<string> planned = new HashSet<string>(StringComparer.Ordinal);
        private readonly HashSet<string> seen = new HashSet<string>(StringComparer.Ordinal);
        private static readonly Regex Recipe = new Regex(@"\brecipe=""([a-f0-9]{32})""", RegexOptions.Compiled);
        public int Checked { get { return seen.Count; } }
        public int Total { get { return planned.Count; } }
        public bool Done { get; private set; }
        public StartupState(string plan) {
            if (String.IsNullOrEmpty(plan)) return;
            foreach (string line in File.ReadLines(plan)) {
                string[] parts = line.Split(new char[]{' ','\t'}, StringSplitOptions.RemoveEmptyEntries);
                if (parts.Length == 3) planned.Add(parts[1]);
            }
        }
        public void Observe(string line) {
            if (line.Contains("the title's render phases are built") || line.Contains("the title's first upscaler dispatch")) {
                Done = true;
                return;
            }
            if (!line.Contains("selected live cached attempt") && !line.Contains("during loading")) return;
            Match match = Recipe.Match(line);
            if (match.Success && planned.Contains(match.Groups[1].Value)) seen.Add(match.Groups[1].Value);
        }

    }

    public sealed class PipelineBar : ProgressBar {
        public PipelineBar() {
            SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint |
                     ControlStyles.OptimizedDoubleBuffer, true);
        }
        protected override void OnPaint(PaintEventArgs e) {
            e.Graphics.Clear(Color.FromArgb(46, 54, 70));
            int width = (int)((long)ClientSize.Width * Value / Math.Max(1, Maximum));
            using (var fill = new SolidBrush(Color.FromArgb(120, 170, 255)))
                e.Graphics.FillRectangle(fill, 0, 0, width, ClientSize.Height);
        }
    }

    public sealed class StartupWindow : Form {
        protected override bool ShowWithoutActivation { get { return true; } }
        protected override CreateParams CreateParams {
            get { var p = base.CreateParams; p.ExStyle |= 0x08000000 | 0x80; return p; }
        }
    }

    public static class Startup {
        private sealed class GameOwner : IWin32Window {
            public IntPtr Handle { get; private set; }
            public GameOwner(IntPtr handle) { Handle = handle; }
        }
        [StructLayout(LayoutKind.Sequential)] struct Rect { public int Left, Top, Right, Bottom; }
        [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr hwnd, out Rect rect);
        [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr hwnd, ref Point point);
        [DllImport("user32.dll")] static extern bool IsIconic(IntPtr hwnd);
        public static void Run(int pid, long startTicks, string log, string plan) {
            using (var game = Process.GetProcessById(pid)) {
                if (game.StartTime.ToUniversalTime().Ticks != startTicks || game.HasExited) return;
                Application.EnableVisualStyles();
                using (var form = new StartupWindow())
                using (var timer = new System.Windows.Forms.Timer())
                using (var context = new ApplicationContext()) {
                    var state = new StartupState(plan);
                    form.Text = "larp-nvidia"; form.ShowInTaskbar = false;
                    form.FormBorderStyle = FormBorderStyle.None; form.AutoScaleMode = AutoScaleMode.None;
                    form.ClientSize = new Size(377,40); form.StartPosition = FormStartPosition.Manual;
                    form.BackColor = Color.FromArgb(16,18,24);
                    form.Font = new Font("Consolas", 15, FontStyle.Regular, GraphicsUnit.Pixel);
                    var label = new Label { Bounds=new Rectangle(9,4,198,21), Text="Compiling pipelines",
                        ForeColor=Color.FromArgb(216,224,235), TextAlign=ContentAlignment.MiddleLeft };
                    var count = new Label { Bounds=new Rectangle(206,4,162,21), ForeColor=Color.FromArgb(126,208,255),
                        TextAlign=ContentAlignment.MiddleRight };
                    var bar = new PipelineBar { Bounds=new Rectangle(10,26,357,3) };
                    form.Controls.Add(label); form.Controls.Add(count); form.Controls.Add(bar);
                    StreamReader reader = null;
                    var partial = new StringBuilder();
                    var chunk = new char[8192];
                    timer.Interval = 250;
                    timer.Tick += delegate {
                        if (game.HasExited) { context.ExitThread(); return; }
                        game.Refresh();
                        if (!state.Done) {
                            if (reader == null && File.Exists(log)) {
                                try {reader = new StreamReader(new FileStream(log,FileMode.Open,FileAccess.Read,FileShare.ReadWrite|FileShare.Delete));}
                                catch(IOException) {}
                            }
                            if (reader != null) {
                                for (int block=0; block<64 && !state.Done; block++) {
                                    int n=reader.Read(chunk,0,chunk.Length);
                                    if(n==0) break;
                                    for(int i=0;i<n;i++) {
                                        if(chunk[i]=='\n') {state.Observe(partial.ToString()); partial.Clear();}
                                        else if(partial.Length<16384) partial.Append(chunk[i]);
                                    }
                                }
                            }
                            if(state.Done) {form.Hide(); if(reader!=null){reader.Dispose(); reader=null;} timer.Interval=1500;}
                            else {
                                IntPtr window = game.MainWindowHandle;
                                Rect rect; var origin = new Point();
                                if (window != IntPtr.Zero && !IsIconic(window)
                                    && GetClientRect(window,out rect) && ClientToScreen(window,ref origin)) {
                                    form.Location = new Point(origin.X + (rect.Right - form.Width)/2, origin.Y + 12);
                                    count.Text = state.Total > 0 ? String.Format("{0} / {1}",state.Checked,state.Total) : "";
                                    bar.Maximum = Math.Max(1,state.Total); bar.Value = state.Checked; bar.Invalidate();
                                    if(!form.Visible) form.Show(new GameOwner(window));
                                } else if(form.Visible) form.Hide();
                            }
                        }
                    };
                    try { timer.Start(); Application.Run(context); }
                    finally {timer.Stop(); if(reader!=null) reader.Dispose();}
                }
            }
        }
    }
}
