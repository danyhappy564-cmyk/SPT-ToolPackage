<# : SPT-ModToggle
@echo off
chcp 65001 > nul
title SPT 모드 켜고 끄기
set "MT_DIR=%~dp0"
set "MT_FILE=%~f0"
powershell -noProfile -executionPolicy bypass -command "[System.IO.File]::ReadAllText($env:MT_FILE, [System.Text.Encoding]::UTF8) | Invoke-Expression"
exit /b
#>

# ============================================================================
#  SPT 모드 켜고 끄기 v1.2 (2026-10-12)
#
#  SPT 최상위 폴더(SPT_Runtime·BepInEx가 보이는 곳)에 넣고 더블클릭.
#  모드를 지우지 않고 옆 폴더로 옮겨서 끕니다.
#    클라: BepInEx\plugins\X        ↔ BepInEx\plugins_disabled\X
#    서버: SPT_Runtime\user\mods\X  ↔ SPT_Runtime\user\mods_disabled\X
#    패처: BepInEx\patchers\X       ↔ BepInEx\patchers_disabled\X   (BlackDiv 처럼 패처가 같이 오는 모드)
#
#  범인 찾기(반씩 끄기): 후보 모드의 절반을 끄고 → 게임에서 확인 → 다시 실행해서
#  "문제 그대로/사라짐"만 답하면 후보가 절반씩 줄어듭니다. 모드 32개면 5번이면 끝.
#  진행 상태는 SPT 폴더의 _ModToggle_탐색.json 에 저장되어 게임을 껐다 켜도 이어집니다.
#  다른 모드가 필요로 하는 공용 모드(라이브러리)는 "항상 켜둠"으로 빼야 결과가 정확합니다.
#
#  짝 모드: 클라 모드와 서버 모드의 이름(폴더 이름 + 안에 든 DLL 이름)이 비슷하면
#  "짝"으로 보고 같이 켜고 끕니다 (예: 클라 SAIN ↔ 서버 SAINServerMod).
#  번호로 끌 때는 짝도 같이 바꿀지 물어보고, 범인 찾기에서는 짝을 한 묶음으로 다룹니다.
#  짝은 이름으로 추정한 것이라 틀릴 수 있습니다 — [P] 로 목록을 확인하세요.
#  이름이 전혀 다른 짝은 아래 $knownPairs 표, 또는 SPT 폴더의 _ModToggle_짝.txt 에 적습니다:
#    gekos_api = Gekos_BetterProgression      ← 짝으로 묶기
#    SAIN != SAIN-KR-Personalities            ← 잘못 묶인 짝 풀기
# ============================================================================

$ErrorActionPreference = 'Continue'
$Root = $env:MT_DIR
if (-not $Root) { $Root = (Get-Location).Path }
$Root = $Root.TrimEnd('\')
Set-Location -LiteralPath $Root

function Pause-Exit([int]$code) { Write-Host ''; Read-Host '종료하려면 엔터' | Out-Null; exit $code }

if (-not ((Test-Path -LiteralPath (Join-Path $Root 'BepInEx')) -or (Test-Path -LiteralPath (Join-Path $Root 'SPT_Runtime')))) {
    Write-Host '여기는 SPT 폴더가 아닙니다 (BepInEx / SPT_Runtime 이 안 보임).' -ForegroundColor Red
    Write-Host 'SPT 최상위 폴더(예: E:\SPT 4.1)에 이 파일을 넣고 실행하세요.' -ForegroundColor Red
    Pause-Exit 1
}

$running = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match '^(EscapeFromTarkov|SPT\.Server)$' }
if ($running) {
    Write-Host ('실행 중: ' + (($running | Select-Object -ExpandProperty ProcessName -Unique) -join ', ')) -ForegroundColor Red
    Write-Host '게임과 서버를 끄고 다시 실행하세요 (켜진 채로 모드 폴더를 옮기면 꼬입니다).' -ForegroundColor Red
    Pause-Exit 1
}

$serverOn = Join-Path $Root 'SPT_Runtime\user\mods'
if (-not (Test-Path -LiteralPath $serverOn) -and (Test-Path -LiteralPath (Join-Path $Root 'user\mods'))) { $serverOn = Join-Path $Root 'user\mods' }
$dirs = @{
    '클라' = @{ On = (Join-Path $Root 'BepInEx\plugins'); Off = (Join-Path $Root 'BepInEx\plugins_disabled') }
    '서버' = @{ On = $serverOn; Off = ($serverOn + '_disabled') }
    '패처' = @{ On = (Join-Path $Root 'BepInEx\patchers'); Off = (Join-Path $Root 'BepInEx\patchers_disabled') }
}
$pairFile = Join-Path $Root '_ModToggle_짝.txt'
$stateFile = Join-Path $Root '_ModToggle_탐색.json'

# 목록에서 빼는 것: SPT 자체 클라 플러그인 폴더(plugins\spt)와 SPT 패처 — 끄면 게임이 서버에 못 붙음
# SPT 5.0은 이름이 다름: 플러그인 plugins\sptushonka, 패처 sptushonka-prepatch.dll (2026-12-08)
function Test-Skip([string]$kind, [string]$name) {
    if ($kind -eq '클라') { return ($name -eq 'spt' -or $name -eq 'sptushonka') }       # BepInEx\plugins\spt(4.x), sptushonka(5.0)
    if ($kind -eq '패처') { return ($name -match '^spt(ushonka)?[-_.].*\.dll$') }       # SPT 자체 패처
    return $false
}
$skipExt = @('.txt', '.md', '.log', '.json', '.cfg', '.ini', '.zip', '.7z', '.rar')

function Get-Mods {
    $list = New-Object System.Collections.ArrayList
    foreach ($kind in @('서버', '클라', '패처')) {
        foreach ($state in @('On', 'Off')) {
            $d = $dirs[$kind][$state]
            if (-not (Test-Path -LiteralPath $d)) { continue }
            foreach ($it in (Get-ChildItem -LiteralPath $d -Force -ErrorAction SilentlyContinue)) {
                if (Test-Skip $kind $it.Name) { continue }
                if (-not $it.PSIsContainer -and $skipExt -contains $it.Extension.ToLowerInvariant()) { continue }
                [void]$list.Add([PSCustomObject]@{ Kind = $kind; Name = $it.Name; On = ($state -eq 'On'); Key = "$kind|$($it.Name)"; Path = $it.FullName; IsDir = $it.PSIsContainer })
            }
        }
    }
    $order = @{ '서버' = 0; '클라' = 1; '패처' = 2 }
    return @($list | Sort-Object @{ e = { $order[$_.Kind] } }, Name)
}

# --- 짝 찾기 ------------------------------------------------------------------
# 비교용 이름: 소문자·영숫자만, 앞뒤의 server/client/plugin/mod 같은 말 떼기
$genericDll = '^(0Harmony.*|Harmony.*|Newtonsoft\..*|System\..*|Microsoft\..*|Mono\..*|BepInEx.*|SPTarkov\..*|spt-.*|Assembly-CSharp.*|UnityEngine.*|Unity\..*|netstandard|mscorlib|Sirenix.*|DOTween.*|MonoMod.*|YamlDotNet|LiteDB|ini-parser.*)$'
$affixes = @('servermod', 'clientmod', 'server', 'client', 'plugins', 'plugin', 'bepinex', 'spt', 'mod', 'mods', 'zzapbootleg', 'zzap', 'bootleg')
function Norm([string]$s) {
    $t = ($s -replace '\.dll$', '').ToLowerInvariant() -replace '[^a-z0-9]', ''
    $t2 = $t -replace '(server|client)', ''              # 중간에 낀 것도 (WTT-ClientCommonLib ↔ WTT-ServerCommonLib)
    if ($t2.Length -ge 3) { $t = $t2 }
    $changed = $true
    while ($changed -and $t.Length -gt 3) {
        $changed = $false
        foreach ($a in $affixes) {
            if ($t.Length -gt $a.Length + 2 -and $t.EndsWith($a)) { $t = $t.Substring(0, $t.Length - $a.Length); $changed = $true }
            elseif ($t.Length -gt $a.Length + 2 -and $t.StartsWith($a)) { $t = $t.Substring($a.Length); $changed = $true }
        }
        if ($t -match '^(.{3,}?)v?\d+$') { $t = $Matches[1]; $changed = $true }   # 끝의 버전 숫자
    }
    return $t
}
function Get-NameKeys($m) {
    $names = @($m.Name)
    if ($m.IsDir) {
        $names += @(Get-ChildItem -LiteralPath $m.Path -Filter '*.dll' -File -Recurse -Depth 2 -ErrorAction SilentlyContinue |
            Where-Object { $_.BaseName -notmatch $genericDll } | ForEach-Object { $_.BaseName })
    }
    return @($names | ForEach-Object { Norm $_ } | Where-Object { $_.Length -ge 3 } | Select-Object -Unique)
}
function Test-Similar([string[]]$a, [string[]]$b) {
    foreach ($x in $a) { foreach ($y in $b) {
        if ($x -eq $y) { return $true }
        if ($x.Length -ge 4 -and $y.Length -ge 4 -and ($x.StartsWith($y) -or $y.StartsWith($x))) { return $true }
        # 앞에 제작자 이름이 붙은 경우 (CactusPie.RamCleanerInterval ↔ RamCleanerInterval.Server)
        if ($x.Length -ge 6 -and $y.Length -ge 6 -and ($x.Contains($y) -or $y.Contains($x))) { return $true }
    } }
    return $false
}
# 이름이 전혀 달라서 자동으로 못 찾는 짝 (zzap 포크 설치 구조 확인, 2026-10-12)
# 각 줄: 한쪽 이름 정규식, 다른 쪽 이름 정규식 (폴더/파일 이름 기준, 대소문자 무시)
$knownPairs = @(
    @('^gekos_api$', '^Gekos_BetterProgression$'),          # Geko's Better Progression
    @('^RaidArmorRepair(\.dll)?$', '^MiniArmorRepairKit$'),  # armorrepair
    @('^QuestTweaksLive(\.dll)?$', '^sgtlaggyQuestTweaks$')  # spt-quest-tweaks
)
function Read-PairFile {
    $add = @(); $del = @()
    if (-not (Test-Path -LiteralPath $pairFile)) { return @{ Add = $add; Del = $del } }
    foreach ($l in (Get-Content -LiteralPath $pairFile -Encoding UTF8 -ErrorAction SilentlyContinue)) {
        $l = ($l -replace '#.*$', '').Trim()
        if ($l -match '^(.+?)\s*!=\s*(.+)$') { $del += , @($Matches[1].Trim(), $Matches[2].Trim()) }
        elseif ($l -match '^(.+?)\s*=\s*(.+)$') { $add += , @($Matches[1].Trim(), $Matches[2].Trim()) }
    }
    return @{ Add = $add; Del = $del }
}
function Test-NameIs($m, [string]$pat, [bool]$regex) {
    $n = $m.Name; $b = $n -replace '\.dll$', ''
    if ($regex) { return ($n -match "(?i)$pat") }
    return ($n -like $pat -or $b -like $pat)
}
# 결과: Key → 짝 Key 목록 (클라·서버·패처 중 종류가 다른 것끼리)
function Get-Pairs($mods) {
    $pairs = @{}
    $keys = @{}
    foreach ($m in $mods) { $keys[$m.Key] = Get-NameKeys $m; $pairs[$m.Key] = @() }
    $pf = Read-PairFile
    $arr = @($mods)
    for ($i = 0; $i -lt $arr.Count; $i++) { for ($j = $i + 1; $j -lt $arr.Count; $j++) {
        $a = $arr[$i]; $b = $arr[$j]
        if ($a.Kind -eq $b.Kind) { continue }
        $hit = Test-Similar $keys[$a.Key] $keys[$b.Key]
        if (-not $hit) {
            foreach ($kp in $knownPairs) {
                if (((Test-NameIs $a $kp[0] $true) -and (Test-NameIs $b $kp[1] $true)) -or ((Test-NameIs $a $kp[1] $true) -and (Test-NameIs $b $kp[0] $true))) { $hit = $true; break }
            }
        }
        if (-not $hit) {
            foreach ($kp in $pf.Add) {
                if (((Test-NameIs $a $kp[0] $false) -and (Test-NameIs $b $kp[1] $false)) -or ((Test-NameIs $a $kp[1] $false) -and (Test-NameIs $b $kp[0] $false))) { $hit = $true; break }
            }
        }
        if ($hit) {
            foreach ($kp in $pf.Del) {
                if (((Test-NameIs $a $kp[0] $false) -and (Test-NameIs $b $kp[1] $false)) -or ((Test-NameIs $a $kp[1] $false) -and (Test-NameIs $b $kp[0] $false))) { $hit = $false; break }
            }
        }
        if ($hit) { $pairs[$a.Key] += $b.Key; $pairs[$b.Key] += $a.Key }
    } }
    return $pairs
}
function Label([string]$key) { return ($key -replace '\|', ' ') }

function Set-Mod($m, [bool]$on) {
    if ($m.On -eq $on) { return $true }
    $from = Join-Path $dirs[$m.Kind][$(if ($m.On) { 'On' } else { 'Off' })] $m.Name
    $toDir = $dirs[$m.Kind][$(if ($on) { 'On' } else { 'Off' })]
    if (-not (Test-Path -LiteralPath $toDir)) { New-Item -ItemType Directory -Path $toDir | Out-Null }
    $to = Join-Path $toDir $m.Name
    if (Test-Path -LiteralPath $to) {
        Write-Host "  ! $($m.Name): 옮길 자리에 같은 이름이 이미 있어서 건너뜀 ($to)" -ForegroundColor Red
        return $false
    }
    try {
        Move-Item -LiteralPath $from -Destination $to -ErrorAction Stop
        $m.On = $on; $m.Path = $to
        return $true
    } catch {
        Write-Host "  ! $($m.Name): 옮기지 못함 — $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

function Show-Mods($mods, $pairs) {
    Write-Host ''
    $i = 0
    foreach ($m in $mods) {
        $i++
        $tag = if ($m.On) { '[켜짐]' } else { '[꺼짐]' }
        $col = if ($m.On) { 'Green' } else { 'DarkGray' }
        $pr = ''
        if ($pairs[$m.Key].Count -gt 0) { $pr = '   ↔ ' + (($pairs[$m.Key] | ForEach-Object { Label $_ }) -join ', ') }
        Write-Host ("  {0,3}. {1} {2}  {3}" -f $i, $tag, $m.Kind, $m.Name) -ForegroundColor $col -NoNewline
        Write-Host $pr -ForegroundColor DarkCyan
    }
}

function Parse-Numbers([string]$s, [int]$max) {
    $r = New-Object System.Collections.ArrayList
    foreach ($part in ($s -split '[,\s]+' | Where-Object { $_ })) {
        if ($part -match '^(\d+)-(\d+)$') { foreach ($k in [int]$Matches[1]..[int]$Matches[2]) { [void]$r.Add($k) } }
        elseif ($part -match '^\d+$') { [void]$r.Add([int]$part) }
    }
    return @($r | Sort-Object -Unique | Where-Object { $_ -ge 1 -and $_ -le $max })
}

function Save-State($st) { [System.IO.File]::WriteAllText($stateFile, ($st | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding $false)) }
function Load-State {
    if (-not (Test-Path -LiteralPath $stateFile)) { return $null }
    try { return (Get-Content -LiteralPath $stateFile -Raw -Encoding UTF8 | ConvertFrom-Json) } catch { return $null }
}

# 범인 찾기는 "묶음"(짝끼리 한 묶음) 단위. 묶음 = 모드 Key 들을 ';;' 로 이은 문자열
$sep = ';;'
function Expand([object[]]$units) { return @($units | ForEach-Object { $_ -split [regex]::Escape($sep) } | Where-Object { $_ }) }
function Unit-Label([string]$u) { return ((($u -split [regex]::Escape($sep)) | ForEach-Object { Label $_ }) -join '  +  ') }

# 탐색 한 단계 적용: 처음 켜져 있던 모드는 다 켜고, Test 묶음에 든 것만 끔
function Apply-Round($st) {
    $mods = Get-Mods
    $origOn = @($st.OrigOn)
    $test = Expand @($st.Test)
    foreach ($m in $mods) {
        if ($origOn -notcontains $m.Key) { continue }      # 처음부터 꺼져 있던 건 그대로
        [void](Set-Mod $m (-not ($test -contains $m.Key)))
    }
}

function Restore-Orig($st, [string[]]$keepOff) {
    $mods = Get-Mods
    $origOn = @($st.OrigOn)
    foreach ($m in $mods) {
        if ($origOn -contains $m.Key) { [void](Set-Mod $m (-not ($keepOff -contains $m.Key))) }
    }
}

function Next-Round($st) {
    $c = @($st.Cand)
    $half = [math]::Ceiling($c.Count / 2)
    $st.Test = @($c | Select-Object -First $half)
    $st.Round = [int]$st.Round + 1
    Apply-Round $st
    Save-State $st
    $left = [math]::Ceiling([math]::Log([math]::Max(2, $c.Count), 2))
    Write-Host ''
    Write-Host "===== 범인 찾기 $($st.Round)번째 — 후보 $($c.Count)묶음 중 $half 묶음을 껐습니다 (남은 횟수 약 $left 번) =====" -ForegroundColor Cyan
    foreach ($u in $st.Test) { Write-Host "    끔: $(Unit-Label $u)" -ForegroundColor DarkGray }
    Write-Host ''
    Write-Host '  1) 서버·게임을 켜서 문제가 생기는지 확인하세요.' -ForegroundColor Yellow
    Write-Host '  2) 게임·서버를 끄고 이 파일을 다시 실행해서 결과를 알려주세요.' -ForegroundColor Yellow
}

# 공용 모드(라이브러리)로 보이는 이름 — 범인 찾기에서 기본으로 "항상 켜둠"
$libPattern = '(?i)(common.?lib|lib(rary)?$|^lib|framework|core$|api$|configurationmanager|configuration.?manager|dependenc|shared|utils?$|helpers?$|bigbrain|waypoints|morebots|unitytoolkit|fixplugintypes)'
function Test-LibUnit([string]$u) {
    # 묶음 안의 모든 모드가 라이브러리처럼 보일 때만 (gekos_api 같은 모드 본체는 후보로 남김)
    foreach ($k in ($u -split [regex]::Escape($sep))) { if ((($k -split '\|')[1] -replace '\.dll$', '') -notmatch $libPattern) { return $false } }
    return $true
}

function Start-Search($mods, $pairs) {
    Write-Host ''
    Write-Host '범인 찾기 범위:  [1] 클라만   [2] 서버만   [3] 전부(클라+서버+패처)'
    Write-Host '  (어느 쪽을 골라도 짝 모드는 같이 꺼집니다)' -ForegroundColor DarkGray
    $sc = Read-Host '선택'
    $kinds = switch ($sc) { '1' { @('클라') } '2' { @('서버') } '3' { @('클라', '서버', '패처') } default { $null } }
    if (-not $kinds) { return }
    $onKeys = @($mods | Where-Object { $_.On } | ForEach-Object { $_.Key })
    # 범위 안의 켜진 모드에서 시작해서 짝(켜진 것만)을 따라가며 묶음 만들기
    $seen = @{}
    $units = @()
    foreach ($m in ($mods | Where-Object { $_.On -and $kinds -contains $_.Kind })) {
        if ($seen[$m.Key]) { continue }
        $grp = @(); $queue = New-Object System.Collections.Queue; $queue.Enqueue($m.Key)
        while ($queue.Count -gt 0) {
            $k = $queue.Dequeue()
            if ($seen[$k]) { continue }
            $seen[$k] = $true; $grp += $k
            foreach ($p in $pairs[$k]) { if (-not $seen[$p] -and $onKeys -contains $p) { $queue.Enqueue($p) } }
        }
        $units += (($grp | Sort-Object) -join $sep)
    }
    if ($units.Count -lt 2) { Write-Host '켜진 모드(묶음)가 2개 미만이라 찾을 게 없습니다.' -ForegroundColor Yellow; return }
    $pinned = @($units | Where-Object { Test-LibUnit $_ })
    while ($true) {
        Write-Host ''
        Write-Host '항상 켜둘 모드(공용 라이브러리 등 — 끄면 다른 모드까지 오류가 나서 결과가 흐려짐):' -ForegroundColor Cyan
        $i = 0
        foreach ($u in $units) { $i++; $pin = if ($pinned -contains $u) { '[항상 켜둠]' } else { '' }; Write-Host ("  {0,3}. {1} {2}" -f $i, (Unit-Label $u), $pin) -ForegroundColor $(if ($pin) { 'Cyan' } else { 'Gray' }) }
        $s = Read-Host '번호를 입력하면 "항상 켜둠"을 바꿉니다 (예: 3,5). 그대로 시작하려면 엔터'
        if (-not $s) { break }
        foreach ($n in (Parse-Numbers $s $units.Count)) {
            $u = $units[$n - 1]
            if ($pinned -contains $u) { $pinned = @($pinned | Where-Object { $_ -ne $u }) } else { $pinned += $u }
        }
    }
    $cand = @($units | Where-Object { $pinned -notcontains $_ })
    if ($cand.Count -lt 1) { Write-Host '후보가 없습니다.' -ForegroundColor Yellow; return }
    $st = [PSCustomObject]@{
        Started = (Get-Date -Format 'yyyy-MM-dd HH:mm')
        OrigOn  = $onKeys
        Cand    = $cand
        Test    = @()
        Round   = 0
    }
    Write-Host ''
    Write-Host '먼저 확인: 지금 상태(모드 다 켬)에서 문제가 "항상" 나는 게 맞나요? 가끔만 나는 문제면 결과가 틀릴 수 있습니다.' -ForegroundColor Yellow
    if ((Read-Host '시작할까요? [y/n]') -notmatch '^[yY]') { return }
    if ($cand.Count -eq 1) { Write-Host "후보가 하나뿐입니다: $(Unit-Label $cand[0])" -ForegroundColor Cyan; return }
    Next-Round $st
    Pause-Exit 0
}

function Continue-Search($st) {
    Write-Host ''
    Write-Host "===== 범인 찾기 진행 중 ($($st.Started) 시작, $($st.Round)번째, 후보 $(@($st.Cand).Count)묶음) =====" -ForegroundColor Cyan
    Write-Host '  방금 껐던 모드:'
    foreach ($u in $st.Test) { Write-Host "    $(Unit-Label $u)" -ForegroundColor DarkGray }
    Write-Host ''
    Write-Host '  게임에서 확인한 결과:'
    Write-Host '   [1] 문제가 그대로 있음'
    Write-Host '   [2] 문제가 사라짐'
    Write-Host '   [3] 범인 찾기 그만두고 원래대로 되돌리기'
    Write-Host '   [4] 아직 확인 안 함 (그대로 종료)'
    $a = Read-Host '선택'
    $c = @($st.Cand); $t = @($st.Test)
    switch ($a) {
        '1' { $st.Cand = @($c | Where-Object { $t -notcontains $_ }) }
        '2' { $st.Cand = $t }
        '3' { Restore-Orig $st @(); Remove-Item -LiteralPath $stateFile -Force; Write-Host '원래 상태로 되돌렸습니다.' -ForegroundColor Green; Pause-Exit 0 }
        default { exit 0 }
    }
    $c = @($st.Cand)
    if ($c.Count -eq 0) {
        Write-Host ''
        Write-Host '후보가 남지 않았습니다 — 문제가 모드 한 개 탓이 아니거나(두 모드의 충돌), "항상 켜둠" 모드 쪽이 원인일 수 있습니다.' -ForegroundColor Yellow
        Restore-Orig $st @(); Remove-Item -LiteralPath $stateFile -Force
        Write-Host '원래 상태로 되돌렸습니다.' -ForegroundColor Green
        Pause-Exit 0
    }
    if ($c.Count -eq 1) {
        Write-Host ''
        Write-Host '====================================================' -ForegroundColor Green
        Write-Host "  범인 후보: $(Unit-Label $c[0])" -ForegroundColor Green
        Write-Host '====================================================' -ForegroundColor Green
        Write-Host '  확인 방법: 이 모드만 끄고 게임을 켜서 문제가 사라지면 확정입니다.'
        $k = Read-Host '이 모드만 꺼둔 채로 나머지를 원래대로 되돌릴까요? [y=이것만 끔 / n=전부 원래대로]'
        if ($k -match '^[yY]') { Restore-Orig $st (Expand @($c[0])) } else { Restore-Orig $st @() }
        Remove-Item -LiteralPath $stateFile -Force
        Write-Host '정리했습니다.' -ForegroundColor Green
        Pause-Exit 0
    }
    Next-Round $st
    Pause-Exit 0
}

# --- 시작 ---------------------------------------------------------------------
Write-Host '===================================================='
Write-Host '  SPT 모드 켜고 끄기'
Write-Host '===================================================='

$st = Load-State
if ($st) { Continue-Search $st }

while ($true) {
    $mods = Get-Mods
    if ($mods.Count -eq 0) { Write-Host '모드가 없습니다.' -ForegroundColor Yellow; Pause-Exit 0 }
    $pairs = Get-Pairs $mods
    Show-Mods $mods $pairs
    $on = @($mods | Where-Object { $_.On }).Count
    Write-Host ''
    Write-Host ("  켜짐 {0} / 꺼짐 {1}" -f $on, ($mods.Count - $on))
    Write-Host '  [번호] 켜기↔끄기 (예: 3,5-8)   [A] 전부 켜기   [S] 범인 찾기(반씩 끄기)   [P] 짝 목록   [Q] 종료'
    $c = Read-Host '선택'
    if (-not $c) { continue }
    switch -Regex ($c) {
        '^[qQ]$' { exit 0 }
        '^[aA]$' {
            foreach ($m in $mods) { if (-not $m.On) { [void](Set-Mod $m $true) } }
            Write-Host '전부 켰습니다.' -ForegroundColor Green
        }
        '^[sS]$' { Start-Search $mods $pairs }
        '^[pP]$' {
            Write-Host ''
            $shown = @{}
            foreach ($m in ($mods | Where-Object { $_.Kind -eq '클라' -and $pairs[$_.Key].Count -gt 0 })) {
                Write-Host ("  {0}   ↔   {1}" -f (Label $m.Key), (($pairs[$m.Key] | ForEach-Object { Label $_ }) -join ', ')) -ForegroundColor DarkCyan
            }
            if (@($mods | Where-Object { $pairs[$_.Key].Count -gt 0 }).Count -eq 0) { Write-Host '  짝으로 묶인 모드가 없습니다.' -ForegroundColor Gray }
            Write-Host '  (폴더 이름과 안에 든 DLL 이름이 비슷한 클라·서버·패처를 짝으로 봅니다)' -ForegroundColor DarkGray
            Write-Host "  틀린 짝은 $pairFile 에 '이름1 != 이름2', 빠진 짝은 '이름1 = 이름2' 로 적으세요 (* 사용 가능)" -ForegroundColor DarkGray
        }
        default {
            $sel = @(Parse-Numbers $c $mods.Count | ForEach-Object { $mods[$_ - 1] })
            if ($sel.Count -eq 0) { continue }
            # 고른 모드마다 바뀔 상태, 짝은 같은 상태로
            $target = @{}
            foreach ($m in $sel) { $target[$m.Key] = -not $m.On }
            $extra = @()
            foreach ($m in $sel) {
                foreach ($p in $pairs[$m.Key]) {
                    if ($target.ContainsKey($p)) { continue }
                    $pm = $mods | Where-Object { $_.Key -eq $p } | Select-Object -First 1
                    if ($pm -and $pm.On -ne $target[$m.Key]) { $extra += [PSCustomObject]@{ Mod = $pm; On = $target[$m.Key]; From = $m.Key } }
                }
            }
            if ($extra.Count -gt 0) {
                Write-Host ''
                Write-Host '  짝 모드가 있습니다:' -ForegroundColor DarkCyan
                foreach ($e in $extra) { Write-Host ("    {0}  ↔  {1}  → {2}" -f (Label $e.From), (Label $e.Mod.Key), $(if ($e.On) { '켜짐' } else { '꺼짐' })) -ForegroundColor DarkCyan }
                if ((Read-Host '  짝도 같이 바꿀까요? [Y/n]') -notmatch '^[nN]') {
                    foreach ($e in $extra) { if (-not $target.ContainsKey($e.Mod.Key)) { $target[$e.Mod.Key] = $e.On; $sel += $e.Mod } }
                }
            }
            foreach ($m in $sel) {
                if (Set-Mod $m $target[$m.Key]) { Write-Host ("  {0} {1} → {2}" -f $m.Kind, $m.Name, $(if ($m.On) { '켜짐' } else { '꺼짐' })) -ForegroundColor Cyan }
            }
        }
    }
}
