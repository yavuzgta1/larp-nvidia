using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Text;
using System.Windows.Forms;

sealed class Launcher : Form
{
    readonly TextBox game = new TextBox(), save = new TextBox();
    readonly ComboBox fg = new ComboBox(), profile = new ComboBox();
    readonly NumericUpDown cap = new NumericUpDown();
    readonly Label status = new Label();
    readonly Button play = new Button(), check = new Button(), warm = new Button(), log = new Button();
    readonly string root = AppDomain.CurrentDomain.BaseDirectory;
    string lastLog;
    public Launcher()
    {
        Text = "larp-nvidia"; Font = new Font("Segoe UI", 10);
        BackColor = Color.FromArgb(246,247,244);
        ClientSize = new Size(690, 488); FormBorderStyle = FormBorderStyle.FixedDialog;
        MaximizeBox = false; StartPosition = FormStartPosition.CenterScreen;
        Label title = Caption("larp-nvidia",24,16,440);
        title.Height = 46; title.Font = new Font("Segoe UI", 23, FontStyle.Bold);
        Caption("Choose a graphics profile",26,64,625);
        profile.DropDownStyle=ComboBoxStyle.DropDownList;profile.SetBounds(26,91,632,30);
        profile.Items.AddRange(new object[]{"Automatic (detect graphics adapter)","NVIDIA RTX - 4K DLSS Quality with hardware RT","Compatibility - native 1080p, ray tracing off"});
        profile.SelectedIndex=0;Controls.Add(profile);
        profile.SelectedIndexChanged+=delegate { fg.Enabled=profile.SelectedIndex!=2; };
        Field("Game executable",game,148,false);
        Field("Save directory",save,223,true);
        Caption("Frame generation",26,301,210); Caption("Frame rate cap",270,301,150);
        fg.SetBounds(26,327,200,30);fg.DropDownStyle=ComboBoxStyle.DropDownList;
        fg.Items.AddRange(new object[]{"Off","2x","3x"});fg.SelectedIndex=0;Controls.Add(fg);
        cap.SetBounds(270,327,120,30);cap.Minimum=1;cap.Maximum=240;cap.Value=60;Controls.Add(cap);
        ButtonAt(play,"Play",26,393,120);play.BackColor=Color.FromArgb(31,93,68);play.ForeColor=Color.White;
        ButtonAt(check,"Set up / repair",158,393,140);ButtonAt(warm,"Warm pipelines",310,393,145);ButtonAt(log,"View log",467,393,105);log.Enabled=false;
        status.SetBounds(26,444,645,26);status.AutoEllipsis=true;Controls.Add(status);
        play.Click+=delegate{Run("play");};check.Click+=delegate{Run("setup");};
        warm.Click+=delegate{Run("warm");};
        log.Click+=delegate{if(File.Exists(lastLog))Process.Start("notepad.exe",Quote(lastLog));};
        save.Text=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"victory","data");
        string path=Path.Combine(root,"game-path.txt");
        if(File.Exists(path))game.Text=File.ReadAllText(path).Trim();
        try {
            string settings=Path.Combine(root,"launcher-settings.txt");
            if(File.Exists(settings)){
                string[] lines=File.ReadAllLines(settings);
                int mode,limit;
                if(lines.Length>=3 && int.TryParse(lines[1],out mode) && mode>=0 && mode<=2 &&
                   int.TryParse(lines[2],out limit) && limit>=1 && limit<=240){
                    save.Text=lines[0];fg.SelectedIndex=mode;cap.Value=limit;
                    int savedProfile; if(lines.Length>=4 && int.TryParse(lines[3],out savedProfile) && savedProfile>=0 && savedProfile<3)profile.SelectedIndex=savedProfile;
                }
            }
        } catch(IOException){status.Text="Saved launcher settings could not be read.";}
        AcceptButton=play;
    }
    Label Caption(string text,int x,int y,int w){
        Label label=new Label();label.Text=text;label.SetBounds(x,y,w,25);Controls.Add(label);return label;
    }
    void ButtonAt(Button b,string text,int x,int y,int w){
        b.Text=text;b.SetBounds(x,y,w,34);Controls.Add(b);
    }
    void Field(string name,TextBox box,int y,bool directory){
        Caption(name,26,y,590);box.SetBounds(26,y+27,505,30);Controls.Add(box);
        Button browse=new Button();ButtonAt(browse,"Browse...",545,y+24,115);
        browse.Click+=delegate{
            if(directory){using(var d=new FolderBrowserDialog()){if(Directory.Exists(box.Text))d.SelectedPath=box.Text;
                if(d.ShowDialog(this)==DialogResult.OK)box.Text=d.SelectedPath;}}
            else {using(var d=new OpenFileDialog()){d.Filter="Xbox Series title|game_scarlett_master.exe";
                if(d.ShowDialog(this)==DialogResult.OK)box.Text=d.FileName;}}
        };
    }
    static string Quote(string value){return "\"" + value + new string('\\', value.Length - value.TrimEnd('\\').Length) + "\"";}
    void Run(string action){
        try{
            string exe=Path.GetFullPath(game.Text.Trim());
            if(!File.Exists(exe) || !String.Equals(Path.GetFileName(exe),"game_scarlett_master.exe",StringComparison.OrdinalIgnoreCase))
                throw new IOException("Select game_scarlett_master.exe in your game directory.");
            string data=Path.GetFullPath(save.Text.Trim());
            string script=Path.Combine(root,"Play.ps1");
            if(!File.Exists(script))throw new IOException("Extract the full ZIP before launching.");
            string mode=new[]{"off","2","3"}[fg.SelectedIndex];
            string args="-NoProfile -ExecutionPolicy Bypass -File "+Quote(script)+" -GamePath "+Quote(exe)+
                " -DataDirectory "+Quote(data)+" -FrameGeneration "+mode+" -FpsCap "+cap.Value+" -Action "+action+" -Profile "+new[]{"auto","rtx","native"}[profile.SelectedIndex];
            Directory.CreateDirectory(Path.Combine(root,"logs"));
            lastLog=Path.Combine(root,"logs",DateTime.Now.ToString("yyyyMMdd-HHmmss-fff")+".txt");
            File.WriteAllLines(Path.Combine(root,"launcher-settings.txt"),new[]{data,fg.SelectedIndex.ToString(),cap.Value.ToString(),profile.SelectedIndex.ToString()});
            File.WriteAllText(Path.Combine(root,"game-path.txt"),exe);
            var proc=new Process();proc.StartInfo=new ProcessStartInfo(Path.Combine(Environment.SystemDirectory,@"WindowsPowerShell\v1.0\powershell.exe"),args);
            proc.StartInfo.WorkingDirectory=root;proc.StartInfo.UseShellExecute=false;proc.StartInfo.CreateNoWindow=true;
            proc.StartInfo.RedirectStandardOutput=true;proc.StartInfo.RedirectStandardError=true;
            string output=lastLog;
            var stream=new StreamWriter(output,false,new UTF8Encoding(false));stream.AutoFlush=true;
            DataReceivedEventHandler record=delegate(object sender,DataReceivedEventArgs e){
                if(e.Data!=null){
                    lock(stream){stream.WriteLine(e.Data);}
                    if(e.Data.StartsWith("STEP ") && IsHandleCreated && !IsDisposed)
                        BeginInvoke((Action)delegate{status.Text=e.Data.Substring(5);});
                }
            };
            proc.OutputDataReceived+=record;proc.ErrorDataReceived+=record;
            try {proc.Start();}catch{stream.Dispose();proc.Dispose();throw;}
            proc.BeginOutputReadLine();proc.BeginErrorReadLine();warm.Enabled=check.Enabled=play.Enabled=false;log.Enabled=true;
            status.Text="Preparing your installation...";
            System.Threading.ThreadPool.QueueUserWorkItem(delegate{
                proc.WaitForExit();int code=proc.ExitCode;stream.Dispose();proc.Dispose();
                if(IsHandleCreated && !IsDisposed)try {BeginInvoke((Action)delegate{
                    warm.Enabled=play.Enabled=check.Enabled=true;status.Text=code!=0?"Launch failed. Open the log for details.":
                    (action=="setup"?"Setup complete. Ready to play.":action=="warm"?"Pipeline warm-up complete.":"Game closed.");
                });}catch(InvalidOperationException){}
            });
        } catch(Exception e){status.Text=e.Message;}
    }
    protected override void OnFormClosing(FormClosingEventArgs e){
        if(!play.Enabled){e.Cancel=true;WindowState=FormWindowState.Minimized;return;}
        base.OnFormClosing(e);
    }
    [STAThread] static void Main(){Application.EnableVisualStyles();Application.SetCompatibleTextRenderingDefault(false);Application.Run(new Launcher());}
}
