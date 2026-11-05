<# : SPT-TraderQuestClear
@echo off
chcp 65001 > nul
title SPT Trader Quest Clear
set "TQ_DIR=%~dp0"
set "TQ_FILE=%~f0"
set "TQ_ARGS=%*"
powershell -noProfile -executionPolicy bypass -command "[System.IO.File]::ReadAllText($env:TQ_FILE, [System.Text.Encoding]::UTF8) | Invoke-Expression"
exit /b %ERRORLEVEL%
#>

# ============================================================================
#  SPT 모드 상인 퀘스트 일괄 완료 v1.0 (2026-11-05)
#
#  SPT 최상위 폴더(SPT_Runtime·BepInEx가 보이는 곳)에 넣고 더블클릭.
#  - user\mods의 JSON을 전부 읽어 기본 상인이 아닌 상인의 퀘스트를 찾습니다.
#  - 찾은 퀘스트를 고른 상태로 프로필에 기록합니다. 보상은 주지 않습니다.
#    상태: Locked / AvailableForStart / Started / Fail / AvailableForFinish / Success
#  - 기본 상인 퀘스트와 프로필의 나머지 내용은 한 글자도 바꾸지 않습니다.
#  - 게임·서버·런처가 켜져 있으면 수정하지 않습니다.
#  - 원본은 _TraderQuestClear_Backup\<시각>\에 먼저 백업합니다.
#  - 파이썬 없이 Windows 기본 PowerShell 5.1만 씁니다. 줄바꿈은 CRLF 필수.
#
#  옵션(시험용): --root <서버 폴더> --profile <파일> --backup <폴더>
#                --status <상태> --dry-run --yes --lang ko|en
# ============================================================================

$ErrorActionPreference = 'Stop'

$source = @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

public class JN
{
    public int K, S, E;   // K: 0 객체, 1 배열, 2 문자열, 3 숫자·참거짓·null
    public List<string> Keys = null;
    public List<JN> Vals = null;
    public string T = null;

    public JN Get(string key)
    {
        if (K != 0) return null;
        for (int i = Keys.Count - 1; i >= 0; i--)
            if (Keys[i] == key) return Vals[i];
        return null;
    }

    public string Str() { return K == 2 ? T : null; }
}

// 주석과 끝 쉼표를 허용하고, 각 값의 원문 위치를 기억하는 JSON 읽기
public class JP
{
    readonly string s;
    int i;

    JP(string text) { s = text; }

    public static JN Parse(string text)
    {
        JP p = new JP(text);
        if (text.Length > 0 && text[0] == '﻿') p.i = 1;
        JN n = p.Value();
        p.Skip();
        if (p.i != text.Length) throw new FormatException("extra text at " + p.i);
        return n;
    }

    void Skip()
    {
        while (i < s.Length)
        {
            char c = s[i];
            if (c == ' ' || c == '\n' || c == '\r' || c == '\t') { i++; continue; }
            if (c == '/' && i + 1 < s.Length && s[i + 1] == '/')
            {
                while (i < s.Length && s[i] != '\n') i++;
                continue;
            }
            if (c == '/' && i + 1 < s.Length && s[i + 1] == '*')
            {
                int end = s.IndexOf("*/", i + 2, StringComparison.Ordinal);
                if (end < 0) throw new FormatException("open comment");
                i = end + 2;
                continue;
            }
            break;
        }
    }

    JN Value()
    {
        Skip();
        if (i >= s.Length) throw new FormatException("unexpected end");
        char c = s[i];
        if (c == '{') return Obj();
        if (c == '[') return Arr();
        if (c == '"') return StrNode();
        return Lit();
    }

    JN Obj()
    {
        JN n = new JN();
        n.K = 0; n.S = i; n.Keys = new List<string>(); n.Vals = new List<JN>();
        i++;
        while (true)
        {
            Skip();
            if (i >= s.Length) throw new FormatException("open object");
            if (s[i] == '}') { i++; n.E = i; return n; }
            if (s[i] != '"') throw new FormatException("key expected at " + i);
            string key = StrNode().T;
            Skip();
            if (i >= s.Length || s[i] != ':') throw new FormatException("colon expected at " + i);
            i++;
            n.Keys.Add(key);
            n.Vals.Add(Value());
            Skip();
            if (i < s.Length && s[i] == ',') { i++; continue; }
            if (i < s.Length && s[i] == '}') continue;
            throw new FormatException("comma expected at " + i);
        }
    }

    JN Arr()
    {
        JN n = new JN();
        n.K = 1; n.S = i; n.Vals = new List<JN>();
        i++;
        while (true)
        {
            Skip();
            if (i >= s.Length) throw new FormatException("open array");
            if (s[i] == ']') { i++; n.E = i; return n; }
            n.Vals.Add(Value());
            Skip();
            if (i < s.Length && s[i] == ',') { i++; continue; }
            if (i < s.Length && s[i] == ']') continue;
            throw new FormatException("comma expected at " + i);
        }
    }

    JN StrNode()
    {
        JN n = new JN();
        n.K = 2; n.S = i;
        i++;
        StringBuilder b = new StringBuilder();
        while (true)
        {
            if (i >= s.Length) throw new FormatException("open string");
            char c = s[i++];
            if (c == '"') break;
            if (c != '\\') { b.Append(c); continue; }
            if (i >= s.Length) throw new FormatException("open string");
            char e = s[i++];
            switch (e)
            {
                case 'n': b.Append('\n'); break;
                case 't': b.Append('\t'); break;
                case 'r': b.Append('\r'); break;
                case 'b': b.Append('\b'); break;
                case 'f': b.Append('\f'); break;
                case 'u':
                    if (i + 4 > s.Length) throw new FormatException("bad escape");
                    b.Append((char)Convert.ToInt32(s.Substring(i, 4), 16));
                    i += 4;
                    break;
                default: b.Append(e); break;
            }
        }
        n.T = b.ToString();
        n.E = i;
        return n;
    }

    JN Lit()
    {
        JN n = new JN();
        n.K = 3; n.S = i;
        while (i < s.Length && ",}] \t\r\n/".IndexOf(s[i]) < 0) i++;
        if (i == n.S) throw new FormatException("value expected at " + i);
        n.T = s.Substring(n.S, i - n.S);
        n.E = i;
        return n;
    }
}

public class Quest
{
    public string Id, Mod, Name, Trader, Side;
    public List<string> Finish = new List<string>();
    public List<KeyValuePair<string, string>> Needs = new List<KeyValuePair<string, string>>();
}

public class ProfileChoice
{
    public string Path, Nick, Level;
    public DateTime Time;
}

public class Edit
{
    public int S, E;
    public string R;
    public Edit(int s, int e, string r) { S = s; E = e; R = r; }
}

public static class TQ
{
    [DllImport("kernel32.dll")]
    static extern ushort GetUserDefaultUILanguage();

    static bool Ko;
    // 배열 위치가 프로필에 저장되는 상태 번호입니다.
    static readonly string[] StatusNames =
        { "Locked", "AvailableForStart", "Started", "AvailableForFinish", "Success", "Fail" };
    static readonly string[] StatusKorean =
        { "잠김", "수락 가능", "진행 중", "완료 가능", "성공", "실패" };
    static readonly int[] MenuOrder = { 0, 1, 2, 5, 3, 4 };
    const int Success = 4;
    static readonly Regex IdRe = new Regex("^[0-9a-fA-F]{24}$");
    static readonly string[] GameProcesses =
        { "EscapeFromTarkov", "SPT.Server", "SPT.Launcher", "Aki.Server", "Aki.Launcher" };

    static string M(string ko, string en) { return Ko ? ko : en; }
    static void P(string text) { Console.WriteLine(text); }

    static List<string> Running()
    {
        List<string> names = new List<string>();
        foreach (string name in GameProcesses)
            if (Process.GetProcessesByName(name).Length > 0) names.Add(name);
        return names;
    }

    static Quest ToQuest(JN o, string id, string trader, string mod)
    {
        Quest q = new Quest();
        q.Id = id; q.Trader = trader; q.Mod = mod;
        JN name = o.Get("QuestName");
        q.Name = name != null ? (name.Str() ?? "") : "";
        JN side = o.Get("side");
        q.Side = side != null ? (side.Str() ?? "") : "";
        JN conditions = o.Get("conditions");
        if (conditions == null || conditions.K != 0) return q;
        for (int c = 0; c < conditions.Keys.Count; c++)
        {
            JN list = conditions.Vals[c];
            if (list.K != 1) continue;
            foreach (JN item in list.Vals)
            {
                if (item.K != 0) continue;
                JN itemId = item.Get("id");
                if (conditions.Keys[c] == "AvailableForFinish" && itemId != null && itemId.K == 2)
                    q.Finish.Add(itemId.T);
                JN type = item.Get("conditionType");
                JN target = item.Get("target");
                if (type == null || type.Str() != "Quest" || target == null) continue;
                if (target.K == 2)
                    q.Needs.Add(new KeyValuePair<string, string>(conditions.Keys[c], target.T));
                else if (target.K == 1)
                    foreach (JN t in target.Vals)
                        if (t.K == 2) q.Needs.Add(new KeyValuePair<string, string>(conditions.Keys[c], t.T));
            }
        }
        return q;
    }

    static void Collect(JN n, string mod, Dictionary<string, Quest> found)
    {
        if (n.K == 0)
        {
            JN trader = n.Get("traderId");
            JN conditions = n.Get("conditions");
            JN id = n.Get("_id") ?? n.Get("id");
            if (trader != null && trader.K == 2 && conditions != null && id != null && id.K == 2)
            {
                if (!found.ContainsKey(id.T)) found[id.T] = ToQuest(n, id.T, trader.T, mod);
                return;
            }
        }
        if (n.Vals == null) return;
        foreach (JN v in n.Vals) Collect(v, mod, found);
    }

    static Dictionary<string, Quest> ScanMods(string modsDir, List<string> unreadable)
    {
        Dictionary<string, Quest> found = new Dictionary<string, Quest>();
        foreach (string dir in Directory.GetDirectories(modsDir))
        {
            string mod = Path.GetFileName(dir);
            foreach (string file in Directory.EnumerateFiles(dir, "*", SearchOption.AllDirectories))
            {
                string ext = Path.GetExtension(file).ToLowerInvariant();
                if (ext != ".json" && ext != ".jsonc" && ext != ".json5") continue;
                try
                {
                    string text = File.ReadAllText(file, Encoding.UTF8);
                    if (text.IndexOf("\"traderId\"", StringComparison.Ordinal) >= 0)
                        Collect(JP.Parse(text), mod, found);
                }
                catch (Exception error)
                {
                    unreadable.Add(file + ": " + error.Message);
                }
            }
        }
        return found;
    }

    static JN PmcOf(JN profile)
    {
        JN characters = profile.Get("characters");
        return characters != null ? characters.Get("pmc") : null;
    }

    static JN QuestsOf(JN profile)
    {
        JN pmc = PmcOf(profile);
        JN quests = pmc != null ? pmc.Get("Quests") : null;
        return quests != null && quests.K == 1 ? quests : null;
    }

    static string InfoText(JN pmc, string key)
    {
        JN info = pmc.Get("Info");
        JN value = info != null ? info.Get(key) : null;
        return value == null ? "" : (value.K == 2 || value.K == 3 ? value.T : "");
    }

    static string ReadProfile(string path)
    {
        return new UTF8Encoding(false, true).GetString(File.ReadAllBytes(path));
    }

    static List<ProfileChoice> FindProfiles(string dir)
    {
        List<ProfileChoice> list = new List<ProfileChoice>();
        foreach (string file in Directory.GetFiles(dir, "*.json"))
        {
            try
            {
                JN root = JP.Parse(ReadProfile(file));
                if (QuestsOf(root) == null) continue;
                JN pmc = PmcOf(root);
                ProfileChoice c = new ProfileChoice();
                c.Path = file;
                c.Nick = InfoText(pmc, "Nickname");
                c.Level = InfoText(pmc, "Level");
                c.Time = File.GetLastWriteTime(file);
                list.Add(c);
            }
            catch (Exception) { }
        }
        return list.OrderByDescending(c => c.Time).ToList();
    }

    static string PickProfile(string dir, bool ask)
    {
        List<ProfileChoice> list = FindProfiles(dir);
        if (list.Count == 0) return null;
        if (list.Count == 1 || !ask) return list[0].Path;
        P(M("프로필을 고르십시오. 그냥 Enter를 누르면 1번입니다.", "Choose a profile. Press Enter for number 1."));
        for (int i = 0; i < list.Count; i++)
            P("  " + (i + 1) + ") " + list[i].Nick + " / Lv " + list[i].Level + " / " + list[i].Time.ToString("yyyy-MM-dd HH:mm"));
        Console.Write("> ");
        string answer = Console.ReadLine();
        int number;
        if (int.TryParse(answer, out number) && number >= 1 && number <= list.Count)
            return list[number - 1].Path;
        return list[0].Path;
    }

    static int StatusOf(JN entry)
    {
        JN status = entry.Get("status");
        if (status == null) return -1;
        int number;
        if (int.TryParse(status.T, out number)) return number;
        return Array.IndexOf(StatusNames, status.T);
    }

    static string StatusLabel(int status)
    {
        if (status < 0 || status >= StatusNames.Length) return M("기타 ", "Other ") + status;
        return Ko ? StatusNames[status] + " (" + StatusKorean[status] + ")" : StatusNames[status];
    }

    static int ChooseStatus(List<string> args, bool ask)
    {
        string option = OptionValue(args, "--status");
        if (option != null)
        {
            int index = Array.FindIndex(StatusNames, n => string.Equals(n, option, StringComparison.OrdinalIgnoreCase));
            if (index < 0) throw new ArgumentException("--status " + option);
            return index;
        }
        if (!ask) return Success;
        P("");
        P(M("바꿀 상태를 고르십시오. 그냥 Enter를 누르면 Success입니다.", "Choose the new status. Press Enter for Success."));
        for (int i = 0; i < MenuOrder.Length; i++)
            P("  " + (i + 1) + ") " + StatusLabel(MenuOrder[i]));
        Console.Write("> ");
        string answer = Console.ReadLine();
        int number;
        if (int.TryParse(answer, out number) && number >= 1 && number <= MenuOrder.Length)
            return MenuOrder[number - 1];
        return Success;
    }

    static string JsonIds(IEnumerable<string> ids)
    {
        return string.Join(",", ids.Select(id => "\"" + id + "\"").ToArray());
    }

    static string TimersFor(int status, long now)
    {
        if (status == 0) return "{}";
        if (status == 3) return "{\"2\":" + now + ",\"3\":" + now + "}";
        if (status == Success) return "{\"2\":" + now + ",\"3\":" + now + ",\"4\":" + now + "}";
        return "{\"" + status + "\":" + now + "}";
    }

    static void EditEntry(JN entry, Quest q, int target, long now, List<Edit> edits)
    {
        string extra = "";
        int oldStatus = StatusOf(entry);
        bool finished = target == 3 || target == Success;

        JN status = entry.Get("status");
        if (status != null) edits.Add(new Edit(status.S, status.E, target.ToString()));
        else extra += ",\"status\":" + target;

        JN start = entry.Get("startTime");
        if (start != null && target <= 1) edits.Add(new Edit(start.S, start.E, "0"));
        else if (start != null && start.T == "0" && target >= 2) edits.Add(new Edit(start.S, start.E, now.ToString()));
        else if (start == null) extra += ",\"startTime\":" + (target <= 1 ? 0 : now);

        JN timers = entry.Get("statusTimers");
        if (timers != null && timers.K == 0 && finished)
        {
            string key = target.ToString();
            JN done = timers.Get(key);
            if (done != null) edits.Add(new Edit(done.S, done.E, now.ToString()));
            else edits.Add(new Edit(timers.E - 1, timers.E - 1, (timers.Vals.Count > 0 ? "," : "") + "\"" + key + "\":" + now));
        }
        else if (timers != null) edits.Add(new Edit(timers.S, timers.E, TimersFor(target, now)));
        else extra += ",\"statusTimers\":" + TimersFor(target, now);

        JN completed = entry.Get("completedConditions");
        bool clear = target <= 1 || (target == 2 && (oldStatus == 3 || oldStatus == Success));
        if (completed != null && completed.K == 1 && clear)
            edits.Add(new Edit(completed.S, completed.E, "[]"));
        else if (completed != null && completed.K == 1 && finished)
        {
            HashSet<string> have = new HashSet<string>(completed.Vals.Where(v => v.K == 2).Select(v => v.T));
            List<string> missing = q.Finish.Where(id => !have.Contains(id)).ToList();
            if (missing.Count > 0)
                edits.Add(new Edit(completed.E - 1, completed.E - 1, (completed.Vals.Count > 0 ? "," : "") + JsonIds(missing)));
        }
        else if (completed == null || completed.K != 1)
        {
            string value = "[" + (finished ? JsonIds(q.Finish) : "") + "]";
            if (completed != null) edits.Add(new Edit(completed.S, completed.E, value));
            else extra += ",\"completedConditions\":" + value;
        }

        JN after = entry.Get("availableAfter");
        if (after != null) edits.Add(new Edit(after.S, after.E, "0"));
        else extra += ",\"availableAfter\":0";

        if (extra.Length > 0) edits.Add(new Edit(entry.E - 1, entry.E - 1, extra));
    }

    static string NewEntry(Quest q, int target, long now)
    {
        bool finished = target == 3 || target == Success;
        return "{\"qid\":\"" + q.Id + "\",\"startTime\":" + (target <= 1 ? 0 : now) + ",\"status\":" + target
            + ",\"statusTimers\":" + TimersFor(target, now) + ",\"completedConditions\":["
            + (finished ? JsonIds(q.Finish) : "") + "],\"availableAfter\":0}";
    }

    static string Apply(string text, List<Edit> edits)
    {
        StringBuilder b = new StringBuilder(text.Length + 65536);
        int position = 0;
        foreach (Edit e in edits.OrderBy(x => x.S))
        {
            b.Append(text, position, e.S - position);
            b.Append(e.R);
            position = e.E;
        }
        b.Append(text, position, text.Length - position);
        return b.ToString();
    }

    static string Hash(byte[] data)
    {
        using (SHA256 sha = SHA256.Create()) return Convert.ToBase64String(sha.ComputeHash(data));
    }

    static bool Verify(string before, JN oldQuests, string after, HashSet<string> targetIds, int status, int expected)
    {
        JN newRoot = JP.Parse(after);
        JN newQuests = QuestsOf(newRoot);
        if (newQuests == null) return false;
        if (before.Substring(0, oldQuests.S) != after.Substring(0, newQuests.S)) return false;
        if (before.Substring(oldQuests.E) != after.Substring(newQuests.E)) return false;
        List<string> oldOthers = new List<string>();
        foreach (JN entry in oldQuests.Vals)
            if (!targetIds.Contains(entry.Get("qid").Str())) oldOthers.Add(before.Substring(entry.S, entry.E - entry.S));
        List<string> newOthers = new List<string>();
        int matched = 0;
        foreach (JN entry in newQuests.Vals)
        {
            if (targetIds.Contains(entry.Get("qid").Str())) { if (StatusOf(entry) == status) matched++; }
            else newOthers.Add(after.Substring(entry.S, entry.E - entry.S));
        }
        return matched == expected && oldOthers.SequenceEqual(newOthers);
    }

    static string FindServerRoot(string start)
    {
        string dir = start.TrimEnd('\\');
        List<string> bases = new List<string> { dir };
        string parent = Path.GetDirectoryName(dir);
        if (!string.IsNullOrEmpty(parent)) bases.Add(parent);
        foreach (string b in bases)
            foreach (string sub in new[] { "SPT_Runtime", "SPT", "" })
            {
                string candidate = sub.Length > 0 ? Path.Combine(b, sub) : b;
                if (Directory.Exists(Path.Combine(candidate, "SPT_Data", "database", "traders"))
                    && Directory.Exists(Path.Combine(candidate, "user", "profiles")))
                    return candidate;
            }
        return null;
    }

    static string OptionValue(List<string> args, string name)
    {
        int index = args.IndexOf(name);
        return index >= 0 && index + 1 < args.Count ? args[index + 1] : null;
    }

    public static int Run(string[] argv, string startDir)
    {
        StreamWriter output = new StreamWriter(Console.OpenStandardOutput(), new UTF8Encoding(false));
        output.AutoFlush = true;
        Console.SetOut(output);
        List<string> args = new List<string>(argv);
        string lang = OptionValue(args, "--lang");
        Ko = lang != null ? lang == "ko" : (GetUserDefaultUILanguage() & 0x3FF) == 0x12;
        int code;
        try
        {
            code = Work(args, startDir);
        }
        catch (Exception error)
        {
            P(M("오류로 중단했습니다. 프로필은 바꾸지 않았습니다: ", "Stopped by an error. The profile was not changed: ") + error.Message);
            code = 1;
        }
        P("");
        P(M("끝내려면 Enter를 누르십시오.", "Press Enter to close."));
        Console.ReadLine();
        return code;
    }

    static int Work(List<string> args, string startDir)
    {
        bool dryRun = args.Contains("--dry-run");
        bool yes = args.Contains("--yes");
        P("====================================================");
        P(M("  SPT 모드 상인 퀘스트 상태 일괄 변경 v1.0", "  SPT Trader Quest Clear v1.0"));
        P("====================================================");

        string root = OptionValue(args, "--root") ?? FindServerRoot(startDir);
        if (root == null)
        {
            P(M("SPT 폴더를 찾지 못했습니다. SPT 최상위 폴더(SPT_Runtime·BepInEx가 보이는 곳)에 이 파일을 넣고 실행하십시오.",
                "SPT folder not found. Put this file in your top SPT folder (where SPT_Runtime and BepInEx are) and run it again."));
            return 1;
        }

        List<string> running = Running();
        if (running.Count > 0 && !dryRun)
        {
            P(M("중단했습니다. 아래 프로그램을 끈 뒤 다시 실행하십시오: ", "Stopped. Close these programs and run this again: ") + string.Join(", ", running.ToArray()));
            return 1;
        }

        string profileDir = Path.Combine(root, "user", "profiles");
        string profilePath = OptionValue(args, "--profile") ?? PickProfile(profileDir, !dryRun && !yes);
        if (profilePath == null)
        {
            P(M("캐릭터가 있는 프로필을 찾지 못했습니다.", "No profile with a character was found."));
            return 1;
        }

        P(M("모드 폴더를 읽는 중입니다...", "Reading mod folders..."));
        HashSet<string> baseTraders = new HashSet<string>(
            Directory.GetDirectories(Path.Combine(root, "SPT_Data", "database", "traders")).Select(Path.GetFileName));
        Dictionary<string, Quest> database = new Dictionary<string, Quest>();
        Collect(JP.Parse(File.ReadAllText(Path.Combine(root, "SPT_Data", "database", "templates", "quests.json"), Encoding.UTF8)), "", database);
        List<string> unreadable = new List<string>();
        Dictionary<string, Quest> found = ScanMods(Path.Combine(root, "user", "mods"), unreadable);

        byte[] originalBytes = File.ReadAllBytes(profilePath);
        bool hasBom = originalBytes.Length >= 3 && originalBytes[0] == 0xEF && originalBytes[1] == 0xBB && originalBytes[2] == 0xBF;
        string text = new UTF8Encoding(false, true).GetString(originalBytes, hasBom ? 3 : 0, originalBytes.Length - (hasBom ? 3 : 0));
        JN profile = JP.Parse(text);
        JN quests = QuestsOf(profile);
        if (quests == null)
        {
            P(M("이 프로필에는 캐릭터 퀘스트 기록이 없습니다.", "This profile has no character quest list."));
            return 1;
        }
        JN pmc = PmcOf(profile);
        string side = InfoText(pmc, "Side").ToLowerInvariant();

        List<Quest> targets = new List<Quest>();
        foreach (Quest q in found.Values)
        {
            if (database.ContainsKey(q.Id) || baseTraders.Contains(q.Trader)) continue;
            if (!IdRe.IsMatch(q.Id) || !IdRe.IsMatch(q.Trader)) continue;
            string questSide = q.Side.ToLowerInvariant();
            if ((questSide == "usec" || questSide == "bear") && questSide != side) continue;
            targets.Add(q);
        }
        HashSet<string> targetIds = new HashSet<string>(targets.Select(q => q.Id));

        Dictionary<string, JN> existing = new Dictionary<string, JN>();
        foreach (JN entry in quests.Vals)
        {
            JN qid = entry.Get("qid");
            if (qid != null && qid.K == 2) existing[qid.T] = entry;
        }

        P(M("프로필: ", "Profile: ") + Path.GetFileName(profilePath) + " / " + InfoText(pmc, "Nickname") + " / Lv " + InfoText(pmc, "Level"));
        P(M("프로필의 전체 퀘스트 기록: ", "Quest records in profile: ") + quests.Vals.Count);
        P(M("모드 상인 퀘스트: ", "Modded trader quests: ") + targets.Count);
        foreach (var group in targets.GroupBy(q => q.Mod).OrderByDescending(g => g.Count()))
            P("  - " + group.Key + ": " + group.Count());
        P(M("현재 상태:", "Current status:"));
        P("  - " + M("기록 없음(아직 뜨지 않음): ", "No record yet: ") + targets.Count(q => !existing.ContainsKey(q.Id)));
        foreach (var group in targets.Where(q => existing.ContainsKey(q.Id)).GroupBy(q => StatusOf(existing[q.Id])).OrderBy(g => g.Key))
            P("  - " + StatusLabel(group.Key) + ": " + group.Count());

        int target = ChooseStatus(args, !dryRun && !yes);
        long now = DateTimeOffset.UtcNow.ToUnixTimeSeconds();
        List<Edit> edits = new List<Edit>();
        List<string> added = new List<string>();
        List<string> changed = new List<string>();
        List<string> already = new List<string>();
        List<string> newEntries = new List<string>();
        foreach (Quest q in targets)
        {
            JN entry;
            if (!existing.TryGetValue(q.Id, out entry))
            {
                newEntries.Add(NewEntry(q, target, now));
                added.Add(q.Id);
            }
            else if (StatusOf(entry) == target) already.Add(q.Id);
            else
            {
                EditEntry(entry, q, target, now, edits);
                changed.Add(q.Id);
            }
        }
        if (newEntries.Count > 0)
            edits.Add(new Edit(quests.E - 1, quests.E - 1, (quests.Vals.Count > 0 ? "," : "") + string.Join(",", newEntries.ToArray())));

        P("");
        P(M("바꿀 상태: ", "New status: ") + StatusLabel(target));
        P(M("이미 같은 상태: ", "Already set: ") + already.Count
            + M(" / 기존 기록 변경: ", " / Records changed: ") + changed.Count
            + M(" / 새로 기록: ", " / Records added: ") + added.Count);

        Dictionary<string, Quest> allQuests = new Dictionary<string, Quest>(database);
        foreach (Quest q in found.Values)
            if (!allQuests.ContainsKey(q.Id)) allQuests[q.Id] = q;
        foreach (Quest q in allQuests.Values)
        {
            if (targetIds.Contains(q.Id)) continue;
            foreach (KeyValuePair<string, string> need in q.Needs)
                if (target == Success && targetIds.Contains(need.Value))
                    P(M("참고: 기본 상인 퀘스트 '", "Note: base trader quest '") + q.Name
                        + M("'가 이 완료 기록의 영향을 받습니다(", "' depends on this result (") + need.Key + ").");
        }
        if (unreadable.Count > 0)
        {
            P(M("경고: 읽지 못한 모드 파일 ", "Warning: unreadable mod files: ") + unreadable.Count + M("개", ""));
            foreach (string line in unreadable) P("  " + line);
        }

        if (added.Count == 0 && changed.Count == 0)
        {
            P(M("바꿀 퀘스트가 없습니다.", "Nothing to change."));
            return 0;
        }
        if (dryRun)
        {
            P(M("미리보기만 했습니다. 프로필은 바꾸지 않았습니다.", "Preview only. The profile was not changed."));
            return 0;
        }
        if (!yes)
        {
            P("");
            P(M("보상은 지급하지 않고 상태만 바꿉니다.", "No rewards are given. Only the quest status changes."));
            Console.Write(M("적용하려면 Y를 입력하고 Enter를 누르십시오: ", "Type Y and press Enter to apply: "));
            string answer = Console.ReadLine();
            if (answer == null || answer.Trim().ToLowerInvariant() != "y")
            {
                P(M("취소했습니다. 프로필은 바꾸지 않았습니다.", "Cancelled. The profile was not changed."));
                return 0;
            }
        }

        running = Running();
        if (running.Count > 0)
        {
            P(M("중단했습니다. 아래 프로그램이 켜졌습니다: ", "Stopped. These programs were started: ") + string.Join(", ", running.ToArray()));
            return 1;
        }

        string newText = Apply(text, edits);
        if (!Verify(text, quests, newText, targetIds, target, targets.Count))
        {
            P(M("검증에 실패해 중단했습니다. 프로필은 바꾸지 않았습니다.", "Verification failed. The profile was not changed."));
            return 1;
        }

        string top = Directory.GetParent(root.TrimEnd('\\')).FullName;
        if (!Directory.Exists(Path.Combine(top, "BepInEx"))) top = root;
        string backupRoot = OptionValue(args, "--backup") ?? Path.Combine(top, "_TraderQuestClear_Backup");
        string backupDir = Path.Combine(backupRoot, DateTime.Now.ToString("yyyyMMdd-HHmmss"));
        Directory.CreateDirectory(backupDir);
        string backupPath = Path.Combine(backupDir, Path.GetFileName(profilePath));
        File.Copy(profilePath, backupPath, false);
        if (Hash(File.ReadAllBytes(backupPath)) != Hash(originalBytes))
        {
            P(M("백업 파일이 원본과 달라 중단했습니다: ", "Backup differs from the original, stopped: ") + backupPath);
            return 1;
        }

        byte[] body = new UTF8Encoding(false).GetBytes(newText);
        byte[] bytes = hasBom ? new byte[] { 0xEF, 0xBB, 0xBF }.Concat(body).ToArray() : body;
        string tempPath = profilePath + ".tmp";
        File.WriteAllBytes(tempPath, bytes);
        if (Hash(File.ReadAllBytes(tempPath)) != Hash(bytes))
        {
            File.Delete(tempPath);
            P(M("임시 파일 저장에 실패했습니다. 프로필은 바꾸지 않았습니다.", "Could not write the temp file. The profile was not changed."));
            return 1;
        }
        File.Replace(tempPath, profilePath, null);

        Dictionary<string, Quest> byId = targets.ToDictionary(q => q.Id);
        List<string> lines = new List<string> { "status\t" + StatusNames[target] };
        foreach (string id in added) lines.Add("added\t" + byId[id].Mod + "\t" + id + "\t" + byId[id].Name);
        foreach (string id in changed) lines.Add("changed\t" + byId[id].Mod + "\t" + id + "\t" + byId[id].Name);
        foreach (string id in already) lines.Add("already\t" + byId[id].Mod + "\t" + id + "\t" + byId[id].Name);
        File.WriteAllLines(Path.Combine(backupDir, "changes.txt"), lines.ToArray(), new UTF8Encoding(false));

        P(M("적용했습니다. 모드 상인 퀘스트 ", "Done. Modded trader quests: ") + targets.Count + M("건이 ", ", status: ") + StatusLabel(target) + M(" 상태입니다.", "."));
        P(M("백업: ", "Backup: ") + backupPath);
        P(M("되돌리려면 게임과 서버를 끈 뒤 이 파일을 user\\profiles에 덮어쓰십시오.",
            "To undo, close the game and server, then copy this file over the one in user\\profiles."));
        return 0;
    }
}
'@

Add-Type -TypeDefinition $source -Language CSharp -ReferencedAssemblies 'System.Core'

$argList = @()
if ($env:TQ_ARGS) {
    foreach ($match in [regex]::Matches($env:TQ_ARGS, '"([^"]*)"|(\S+)')) {
        if ($match.Groups[1].Success) { $argList += $match.Groups[1].Value } else { $argList += $match.Groups[2].Value }
    }
}
exit ([TQ]::Run([string[]]$argList, $env:TQ_DIR))
