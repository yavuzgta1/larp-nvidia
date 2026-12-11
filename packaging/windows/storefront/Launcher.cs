using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

internal static class Launcher
{
    [STAThread]
    static void Main()
    {
        string root = AppDomain.CurrentDomain.BaseDirectory;
        string script = Path.Combine(root, "LauncherUI.ps1");
        try
        {
            if (!File.Exists(script))
                throw new FileNotFoundException("Extract the entire release before opening the launcher.");
            string shell = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
            var start = new ProcessStartInfo(shell, "-NoProfile -STA -ExecutionPolicy Bypass -File \"" + script + "\"");
            start.UseShellExecute = false;
            start.CreateNoWindow = true;
            start.WorkingDirectory = root;
            using (Process process = Process.Start(start)) process.WaitForExit();
        }
        catch (Exception error)
        {
            MessageBox.Show(error.Message, "larp-nvidia", MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
    }
}
