using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Text;
using System.Windows.Forms;

[assembly: AssemblyTitle("SPT-ToolPackage")]
[assembly: AssemblyProduct("SPT-ToolPackage")]
[assembly: AssemblyCompany("R_F")]
[assembly: AssemblyVersion("1.0.0.0")]
[assembly: AssemblyFileVersion("1.0.0.0")]

public class ToolInfo
{
    public string File, NameKo, NameEn, SummaryKo, SummaryEn, DetailKo, DetailEn;

    public ToolInfo(string file, string nameKo, string nameEn, string summaryKo, string summaryEn, string detailKo, string detailEn)
    {
        File = file; NameKo = nameKo; NameEn = nameEn;
        SummaryKo = summaryKo; SummaryEn = summaryEn; DetailKo = detailKo; DetailEn = detailEn;
    }
}

public static class Tools
{
    public static readonly ToolInfo[] All =
    {
        new ToolInfo("SPT-Backup.bat", "백업·복원", "Backup and Restore",
            "프로필과 모드 설정을 zip 하나로 백업하고 되돌립니다.",
            "Backs up your profiles and mod settings to one zip, and restores them.",
            "모드 업데이트나 새 모드 설치 전에 실행하면 좋습니다.\r\n\r\n- 백업: 프로필, BepInEx 설정, 서버 모드 설정\r\n- 저장 위치: SPT 폴더의 _SPT_Backup\r\n- 복원: 항목을 골라 되돌리며, 복원 직전 상태를 먼저 자동 백업합니다.\r\n- 복원은 게임과 서버가 켜져 있으면 거부합니다.",
            "Run this before updating mods or installing new ones.\r\n\r\n- Backs up: profiles, BepInEx settings, server mod settings\r\n- Saved to: _SPT_Backup in your SPT folder\r\n- Restore: pick what to restore. The current state is backed up first.\r\n- Restore is refused while the game or server is running."),
        new ToolInfo("SPT-Doctor.bat", "오류 진단", "Doctor",
            "설치와 로그를 검사해 오류 원인 후보를 알려 줍니다.",
            "Checks your install and logs and lists likely causes of errors.",
            "아무것도 고치지 않고 결과만 보여 줍니다.\r\n\r\n- 설치 위치, BepInEx, 서버 파일, 모드 위치, 포트 6969를 검사합니다.\r\n- 게임·서버 로그에서 모드 불러오기 오류를 찾습니다.\r\n- 결과는 바탕화면에 txt로 저장합니다.\r\n- 범인 후보는 추정이므로 확정이 아닙니다.",
            "This only reports. It does not fix anything.\r\n\r\n- Checks the install location, BepInEx, server files, mod locations, and port 6969.\r\n- Looks for mod loading errors in game and server logs.\r\n- Saves the result as a txt file on your desktop.\r\n- Suspects are estimates, not confirmed causes."),
        new ToolInfo("SPT-LogPack.bat", "로그 묶음", "Log Pack",
            "버그 제보에 필요한 로그를 zip 하나로 묶습니다.",
            "Packs the logs needed for a bug report into one zip.",
            "게임이 켜져 있어도 실행할 수 있습니다.\r\n\r\n- 게임·서버 로그, 모드 목록, PC 정보를 담습니다.\r\n- 결과는 바탕화면에 zip으로 저장합니다.\r\n- 로그 안의 Windows 사용자 이름은 가립니다.",
            "This can run while the game is open.\r\n\r\n- Includes game and server logs, the mod list, and PC info.\r\n- Saves a zip file on your desktop.\r\n- Your Windows user name is hidden in the logs."),
        new ToolInfo("SPT-ModList.bat", "모드 목록", "Mod List",
            "설치한 모드와 버전을 txt로 저장하고 복사합니다.",
            "Saves your installed mods and versions to a txt file and copies the list.",
            "모드를 옮기거나 업데이트할 때 확인용으로 씁니다.\r\n\r\n- 서버 모드, 클라이언트 플러그인, 패처를 모두 적습니다.\r\n- 결과는 바탕화면에 저장하고 클립보드에도 복사합니다.\r\n- 지난번 목록과 비교해 추가, 삭제, 버전 변경을 표시합니다.",
            "Useful when moving or updating mods.\r\n\r\n- Lists server mods, client plugins, and patchers.\r\n- Saves to your desktop and copies to the clipboard.\r\n- Compares with the last list and shows added, removed, and updated mods."),
        new ToolInfo("SPT-ModToggle.bat", "모드 켜고 끄기", "Mod Toggle",
            "모드를 켜고 끄며, 문제를 일으키는 모드를 절반씩 나눠 찾습니다.",
            "Turns mods on and off, and finds a problem mod by testing half at a time.",
            "모드를 지우지 않고 다른 폴더로 옮겨 끕니다.\r\n\r\n- 클라이언트와 서버 모드의 짝을 찾아 같이 끌 수 있습니다.\r\n- 범인 찾기: 절반을 끄고 게임을 확인하는 일을 반복합니다.\r\n- 끝나면 처음 상태로 되돌립니다.\r\n- 게임이나 서버가 켜져 있으면 멈춥니다.",
            "Mods are moved to another folder, not deleted.\r\n\r\n- Finds client and server parts of a mod so they can be toggled together.\r\n- Problem finder: turn off half, test the game, and repeat.\r\n- Your original state is restored at the end.\r\n- It stops while the game or server is running."),
        new ToolInfo("SPT-JunkCleaner.bat", "찌꺼기 청소", "Junk Cleaner",
            "캐시, 로그, 모드 기록을 종류별로 보여 주고 지웁니다.",
            "Shows caches, logs, and mod records by type, then deletes them.",
            "프로필, 설정, 프리셋, 모드 본체는 지우지 않습니다.\r\n\r\n- 지우기 전에 종류별 용량을 보여 줍니다.\r\n- 번호로 지울 항목을 고릅니다.\r\n- 오늘 것을 남길 수 있어 제보할 로그를 지키기 좋습니다.\r\n- 지운 파일은 되돌릴 수 없습니다.\r\n- 게임이나 서버가 켜져 있으면 멈춥니다.",
            "Profiles, settings, presets, and mod files are not deleted.\r\n\r\n- Shows the size of each type before deleting.\r\n- Pick items by number.\r\n- You can keep today's files, which helps when reporting a bug.\r\n- Deleted files cannot be recovered.\r\n- It stops while the game or server is running."),
        new ToolInfo("SPT-ItemTweaker.bat", "아이템 조정", "Item Tweaker",
            "모드 아이템의 무게, 플리마켓, 페널티 등을 한 번에 조정합니다.",
            "Adjusts weight, flea market rules, penalties, and more for mod items.",
            "모드의 데이터 파일을 직접 고칩니다. 원본은 자동으로 백업합니다.\r\n\r\n- 조정할 모드와 항목을 고릅니다.\r\n- 적용 전에 바뀔 내용을 미리 보여 줍니다.\r\n- 백업 위치: SPT 폴더의 _ItemTweaker_Backup\r\n- 메뉴에서 최초 원본으로 되돌릴 수 있습니다.",
            "This edits mod data files directly. Originals are backed up first.\r\n\r\n- Pick the mods and options to change.\r\n- A preview shows the changes before they are applied.\r\n- Backups: _ItemTweaker_Backup in your SPT folder\r\n- The menu can restore the first original files."),
        new ToolInfo("SPT-TraderQuestClear.bat", "상인 퀘스트 일괄 변경", "Trader Quest Clear",
            "모드 상인 퀘스트를 보상 없이 원하는 상태로 한 번에 바꿉니다.",
            "Sets every modded trader quest to the status you choose, with no rewards.",
            "아직 뜨지 않은 퀘스트까지 처리합니다. 기본 상인 퀘스트는 그대로 둡니다.\r\n\r\n- 상태: Locked, AvailableForStart, Started, Fail, AvailableForFinish, Success\r\n- 프로필과 건수를 확인한 뒤 Y를 입력해야 적용됩니다.\r\n- 백업 위치: SPT 폴더의 _TraderQuestClear_Backup\r\n- 게임, 서버, 런처가 켜져 있으면 멈춥니다.",
            "Includes quests that have not appeared yet. Base trader quests are left alone.\r\n\r\n- Status: Locked, AvailableForStart, Started, Fail, AvailableForFinish, Success\r\n- Nothing is applied until you check the profile and counts and type Y.\r\n- Backups: _TraderQuestClear_Backup in your SPT folder\r\n- It stops while the game, server, or launcher is running."),
    };
}

public static class Program
{
    [STAThread]
    public static int Main(string[] args)
    {
        if (args.Length == 3 && args[0] == "--extract")
        {
            Runner.Extract(args[1] == "ko", args[2]);
            return 0;
        }
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new MainForm());
        return 0;
    }
}

public static class Runner
{
    static readonly string TempRoot = Path.Combine(Path.GetTempPath(), "SPT-ToolPackage");
    static readonly List<string> Sessions = new List<string>();

    static byte[] Resource(string name)
    {
        using (Stream stream = Assembly.GetExecutingAssembly().GetManifestResourceStream(name))
        {
            if (stream == null) throw new FileNotFoundException(name);
            using (MemoryStream memory = new MemoryStream())
            {
                stream.CopyTo(memory);
                return memory.ToArray();
            }
        }
    }

    public static string Text(string name)
    {
        return new UTF8Encoding(false).GetString(Resource(name));
    }

    // 도구가 자기 위치를 SPT 폴더로 쓰는 줄만 바꿉니다. 도구 사이의 호출을 위해 모두 같은 폴더에 풉니다.
    public static void Extract(bool korean, string folder)
    {
        Directory.CreateDirectory(folder);
        UTF8Encoding utf8 = new UTF8Encoding(false);
        foreach (ToolInfo tool in Tools.All)
        {
            string text = utf8.GetString(Resource((korean ? "ko/" : "en/") + tool.File));
            int index = text.IndexOf("_DIR=%~dp0\"", StringComparison.Ordinal);
            if (index < 0) throw new InvalidDataException(tool.File);
            text = text.Replace("_DIR=%~dp0\"", "_DIR=%SPT_TOOLPACKAGE_ROOT%\\\"");
            File.WriteAllBytes(Path.Combine(folder, tool.File), utf8.GetBytes(text));
        }
    }

    public static void Run(ToolInfo tool, bool korean, string root)
    {
        string folder = Path.Combine(TempRoot, Guid.NewGuid().ToString("N"));
        Extract(korean, folder);
        Sessions.Add(folder);
        ProcessStartInfo info = new ProcessStartInfo();
        info.FileName = Environment.GetEnvironmentVariable("ComSpec") ?? "cmd.exe";
        info.Arguments = "/c \"\"" + Path.Combine(folder, tool.File) + "\" --lang " + (korean ? "ko" : "en") + "\"";
        info.WorkingDirectory = root;
        info.UseShellExecute = false;
        info.EnvironmentVariables["SPT_TOOLPACKAGE_ROOT"] = root.TrimEnd('\\');
        Process.Start(info);
    }

    public static void CleanUp(bool stale)
    {
        List<string> targets = new List<string>(Sessions);
        if (stale && Directory.Exists(TempRoot))
            targets.AddRange(Directory.GetDirectories(TempRoot).Where(d => Directory.GetLastWriteTime(d) < DateTime.Now.AddDays(-1)));
        foreach (string folder in targets)
        {
            try { Directory.Delete(folder, true); }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
    }
}

public class MainForm : Form
{
    readonly ListBox list = new ListBox();
    readonly Label title = new Label();
    readonly Label summary = new Label();
    readonly TextBox detail = new TextBox();
    readonly Button run = new Button();
    readonly Button help = new Button();
    readonly Button choose = new Button();
    readonly Label languageLabel = new Label();
    readonly Label credit = new Label();
    readonly ComboBox language = new ComboBox();
    readonly Label rootLabel = new Label();
    readonly string settingsPath;
    string root;
    bool loading = true;

    static bool SystemKorean()
    {
        return CultureInfo.InstalledUICulture.TwoLetterISOLanguageName == "ko"
            || CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "ko";
    }

    bool Korean
    {
        get
        {
            if (language.SelectedIndex == 1) return true;
            if (language.SelectedIndex == 2) return false;
            return SystemKorean();
        }
    }

    string M(string ko, string en) { return Korean ? ko : en; }

    public MainForm()
    {
        string exeDir = Path.GetDirectoryName(Application.ExecutablePath);
        settingsPath = Path.Combine(exeDir, "SPT-ToolPackage.ini");
        root = FindRoot(exeDir);

        Text = "SPT-ToolPackage 1.0";
        Font = new Font("Malgun Gothic", 9.5f);
        AutoScaleMode = AutoScaleMode.Dpi;
        ClientSize = new Size(820, 500);
        MinimumSize = new Size(700, 440);
        StartPosition = FormStartPosition.CenterScreen;
        try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); }
        catch (ArgumentException) { }

        TableLayoutPanel layout = new TableLayoutPanel();
        layout.Dock = DockStyle.Fill;
        layout.Padding = new Padding(12);
        layout.ColumnCount = 2;
        layout.RowCount = 3;
        layout.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 230));
        layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        layout.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        layout.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        Controls.Add(layout);

        FlowLayoutPanel top = new FlowLayoutPanel();
        top.AutoSize = true;
        top.Dock = DockStyle.Fill;
        top.WrapContents = false;
        languageLabel.AutoSize = true;
        languageLabel.Margin = new Padding(0, 7, 6, 0);
        language.DropDownStyle = ComboBoxStyle.DropDownList;
        language.Width = 130;
        language.Items.AddRange(new object[] { "Auto", "한국어", "English" });
        help.AutoSize = true;
        help.Margin = new Padding(14, 0, 0, 0);
        top.Controls.Add(languageLabel);
        top.Controls.Add(language);
        top.Controls.Add(help);
        TableLayoutPanel header = new TableLayoutPanel();
        header.AutoSize = true;
        header.Dock = DockStyle.Fill;
        header.ColumnCount = 2;
        header.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        header.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
        credit.AutoSize = true;
        credit.Anchor = AnchorStyles.Right;
        credit.ForeColor = SystemColors.GrayText;
        header.Controls.Add(top, 0, 0);
        header.Controls.Add(credit, 1, 0);
        layout.Controls.Add(header, 0, 0);
        layout.SetColumnSpan(header, 2);

        list.Dock = DockStyle.Fill;
        list.IntegralHeight = false;
        list.ItemHeight = 32;
        list.DrawMode = DrawMode.OwnerDrawFixed;
        list.DrawItem += DrawTool;
        layout.Controls.Add(list, 0, 1);

        TableLayoutPanel right = new TableLayoutPanel();
        right.Dock = DockStyle.Fill;
        right.ColumnCount = 1;
        right.RowCount = 4;
        right.Margin = new Padding(12, 3, 0, 3);
        right.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        right.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        right.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        right.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        title.AutoSize = true;
        title.Font = new Font(Font.FontFamily, 14f, FontStyle.Bold);
        summary.AutoSize = true;
        summary.Margin = new Padding(3, 6, 3, 8);
        detail.Dock = DockStyle.Fill;
        detail.Multiline = true;
        detail.ReadOnly = true;
        detail.ScrollBars = ScrollBars.Vertical;
        detail.BackColor = SystemColors.Window;
        run.Dock = DockStyle.Fill;
        run.Height = 42;
        run.Margin = new Padding(3, 10, 3, 0);
        run.Font = new Font(Font.FontFamily, 11f, FontStyle.Bold);
        right.Controls.Add(title, 0, 0);
        right.Controls.Add(summary, 0, 1);
        right.Controls.Add(detail, 0, 2);
        right.Controls.Add(run, 0, 3);
        layout.Controls.Add(right, 1, 1);

        TableLayoutPanel bottom = new TableLayoutPanel();
        bottom.AutoSize = true;
        bottom.Dock = DockStyle.Fill;
        bottom.ColumnCount = 2;
        bottom.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        bottom.ColumnStyles.Add(new ColumnStyle(SizeType.AutoSize));
        rootLabel.Dock = DockStyle.Fill;
        rootLabel.AutoEllipsis = true;
        rootLabel.TextAlign = ContentAlignment.MiddleLeft;
        choose.AutoSize = true;
        bottom.Controls.Add(rootLabel, 0, 0);
        bottom.Controls.Add(choose, 1, 0);
        layout.Controls.Add(bottom, 0, 2);
        layout.SetColumnSpan(bottom, 2);

        foreach (ToolInfo tool in Tools.All) list.Items.Add(tool);
        language.SelectedIndex = LoadLanguage();
        list.SelectedIndex = 0;
        list.SelectedIndexChanged += (s, e) => ShowTool();
        language.SelectedIndexChanged += (s, e) => { if (!loading) { SaveSettings(); ApplyLanguage(); } };
        run.Click += (s, e) => RunTool();
        list.DoubleClick += (s, e) => RunTool();
        help.Click += (s, e) => ShowHelp();
        choose.Click += (s, e) => ChooseRoot();
        FormClosed += (s, e) => Runner.CleanUp(false);
        Shown += (s, e) => Runner.CleanUp(true);
        ApplyLanguage();
        loading = false;
    }

    static bool IsRoot(string folder)
    {
        return Directory.Exists(Path.Combine(folder, "BepInEx"))
            && (Directory.Exists(Path.Combine(folder, "SPT_Runtime"))
                || Directory.Exists(Path.Combine(folder, "SPT"))
                || Directory.Exists(Path.Combine(folder, "user")));
    }

    static string FindRoot(string start)
    {
        if (IsRoot(start)) return start;
        string parent = Path.GetDirectoryName(start);
        return !string.IsNullOrEmpty(parent) && IsRoot(parent) ? parent : null;
    }

    int LoadLanguage()
    {
        try
        {
            if (File.Exists(settingsPath))
                foreach (string line in File.ReadAllLines(settingsPath))
                {
                    if (line == "language=ko") return 1;
                    if (line == "language=en") return 2;
                }
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
        return 0;
    }

    void SaveSettings()
    {
        string value = language.SelectedIndex == 1 ? "ko" : language.SelectedIndex == 2 ? "en" : "auto";
        try { File.WriteAllText(settingsPath, "language=" + value + "\r\n"); }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    void ApplyLanguage()
    {
        languageLabel.Text = M("언어", "Language");
        language.Items[0] = M("자동", "Auto");
        help.Text = M("설명서", "Guide");
        credit.Text = M("제작자 : R_F / 라이센스 : MIT", "Made by R_F / License: MIT");
        choose.Text = M("SPT 폴더 선택", "Choose SPT Folder");
        ShowRoot();
        ShowTool();
        list.Invalidate();
    }

    void ShowRoot()
    {
        rootLabel.Text = root != null
            ? M("SPT 폴더: ", "SPT folder: ") + root
            : M("SPT 폴더를 찾지 못했습니다. 오른쪽 버튼으로 선택하십시오.", "SPT folder not found. Use the button on the right to choose it.");
        rootLabel.ForeColor = root != null ? SystemColors.ControlText : Color.Firebrick;
        run.Enabled = root != null;
    }

    void ShowTool()
    {
        ToolInfo tool = list.SelectedItem as ToolInfo;
        if (tool == null) return;
        title.Text = Korean ? tool.NameKo : tool.NameEn;
        summary.Text = Korean ? tool.SummaryKo : tool.SummaryEn;
        detail.Text = Korean ? tool.DetailKo : tool.DetailEn;
        run.Text = M("실행", "Run");
    }

    void DrawTool(object sender, DrawItemEventArgs e)
    {
        if (e.Index < 0) return;
        ToolInfo tool = (ToolInfo)list.Items[e.Index];
        e.DrawBackground();
        TextRenderer.DrawText(e.Graphics, Korean ? tool.NameKo : tool.NameEn, Font, e.Bounds, e.ForeColor,
            TextFormatFlags.VerticalCenter | TextFormatFlags.Left | TextFormatFlags.LeftAndRightPadding);
        e.DrawFocusRectangle();
    }

    void RunTool()
    {
        ToolInfo tool = list.SelectedItem as ToolInfo;
        if (tool == null || root == null) return;
        try { Runner.Run(tool, Korean, root); }
        catch (Exception error)
        {
            MessageBox.Show(this, error.Message, Text, MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
    }

    void ChooseRoot()
    {
        using (FolderBrowserDialog dialog = new FolderBrowserDialog())
        {
            dialog.Description = M("SPT_Runtime과 BepInEx가 보이는 폴더를 고르십시오.", "Choose the folder that contains SPT_Runtime and BepInEx.");
            if (dialog.ShowDialog(this) != DialogResult.OK) return;
            if (IsRoot(dialog.SelectedPath)) root = dialog.SelectedPath;
            else MessageBox.Show(this, M("SPT 폴더가 아닙니다.", "This is not an SPT folder."), Text, MessageBoxButtons.OK, MessageBoxIcon.Warning);
            ShowRoot();
        }
    }

    void ShowHelp()
    {
        Form window = new Form();
        window.Text = M("설명서", "Guide");
        window.Font = Font;
        window.AutoScaleMode = AutoScaleMode.Dpi;
        window.ClientSize = new Size(720, 560);
        window.StartPosition = FormStartPosition.CenterParent;
        TextBox text = new TextBox();
        text.Dock = DockStyle.Fill;
        text.Multiline = true;
        text.ReadOnly = true;
        text.ScrollBars = ScrollBars.Vertical;
        text.BackColor = SystemColors.Window;
        text.Text = Runner.Text(Korean ? "README.ko.txt" : "README.en.txt");
        text.Select(0, 0);
        window.Controls.Add(text);
        window.ShowDialog(this);
        window.Dispose();
    }
}
