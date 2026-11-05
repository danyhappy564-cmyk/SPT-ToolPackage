<# : SPT-ModList
@echo off
chcp 65001 > nul
title SPT 모드 목록
set "ML_DIR=%~dp0"
set "ML_FILE=%~f0"
powershell -noProfile -executionPolicy bypass -command "[System.IO.File]::ReadAllText($env:ML_FILE, [System.Text.Encoding]::UTF8) | Invoke-Expression"
exit /b
#>

# ============================================================================
#  SPT 모드 목록 v2 (2026-10-12)
#
#  SPT 최상위 폴더(SPT_Runtime·BepInEx가 보이는 곳)에 넣고 더블클릭.
#  - 서버 모드(SPT_Runtime\user\mods) / 클라 모드(BepInEx\plugins) / 패처(BepInEx\patchers)를
#    버전·용량·수정 날짜와 함께 바탕화면 Mod_List_<년월일_시분>.txt 로 저장하고 클립보드에도 복사합니다.
#  - 바탕화면의 가장 최근 Mod_List_*.txt 와 비교해서 추가·삭제·버전 바뀐 모드를 맨 위에 보여줍니다.
#  - 모드 이사할 때: 옛 PC의 Mod_List_*.txt 를 새 PC 바탕화면에 두고 돌리면 빠진 모드가 바로 보입니다.
#
#  버전은 DLL 파일 버전 → 제품 버전 → package.json 순으로 읽습니다.
#  모드 제작자가 DLL 버전을 안 바꾸는 경우가 있어 "버전 같음 ≠ 같은 빌드"일 수 있습니다
#  (그래서 DLL 수정 날짜도 같이 적습니다).
# ============================================================================

$ErrorActionPreference = 'Continue'
$Root = $env:ML_DIR
if (-not $Root) { $Root = (Get-Location).Path }
$Root = $Root.TrimEnd('\')
Set-Location -LiteralPath $Root

function Pause-Exit([int]$code) { Write-Host ''; Read-Host '종료하려면 엔터' | Out-Null; exit $code }

function Format-Size([double]$b) {
    if ($b -ge 1GB) { return ('{0:N2} GB' -f ($b / 1GB)) }
    if ($b -ge 1MB) { return ('{0:N1} MB' -f ($b / 1MB)) }
    return ('{0:N0} KB' -f [math]::Ceiling($b / 1KB))
}

if (-not ((Test-Path -LiteralPath (Join-Path $Root 'BepInEx')) -or (Test-Path -LiteralPath (Join-Path $Root 'SPT_Runtime')))) {
    Write-Host '여기는 SPT 폴더가 아닙니다 (BepInEx / SPT_Runtime 이 안 보임).' -ForegroundColor Red
    Write-Host 'SPT 최상위 폴더(예: E:\SPT 4.1)에 이 파일을 넣고 실행하세요.' -ForegroundColor Red
    Pause-Exit 1
}

# DLL 하나의 버전 문자열
function Get-DllVersion([System.IO.FileInfo]$f) {
    try {
        $vi = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($f.FullName)
        $v = $vi.FileVersion
        if (-not $v -or $v -eq '0.0.0.0' -or $v -eq '1.0.0.0') { if ($vi.ProductVersion) { $v = $vi.ProductVersion } }
        if ($v) { return (($v -split '\+')[0]).Trim() }   # "1.2.3+커밋해시" → "1.2.3"
    } catch { }
    return ''
}

# 모드 폴더/파일 하나 → 한 줄 정보
function Get-ModEntry($item, [string]$kind) {
    $name = $item.Name
    $ver = ''; $dll = ''; $date = $item.LastWriteTime; $size = 0.0
    if ($item.PSIsContainer) {
        $files = @(Get-ChildItem -LiteralPath $item.FullName -Recurse -File -Force -ErrorAction SilentlyContinue)
        $size = [double](($files | Measure-Object -Property Length -Sum).Sum)
        $dlls = @($files | Where-Object { $_.Extension -eq '.dll' })
        # 대표 DLL: 폴더 이름과 비슷한 것 → 맨 위 폴더에 있는 가장 큰 것 → 가장 큰 것
        $key = ($name -replace '[^A-Za-z0-9]', '').ToLowerInvariant()
        $main = $dlls | Where-Object { $k = ($_.BaseName -replace '[^A-Za-z0-9]', '').ToLowerInvariant(); $k -and ($key.Contains($k) -or $k.Contains($key)) } | Sort-Object Length -Descending | Select-Object -First 1
        if (-not $main) { $main = $dlls | Where-Object { $_.DirectoryName -eq $item.FullName } | Sort-Object Length -Descending | Select-Object -First 1 }
        if (-not $main) { $main = $dlls | Sort-Object Length -Descending | Select-Object -First 1 }
        if ($main) { $ver = Get-DllVersion $main; $dll = $main.Name; $date = $main.LastWriteTime }
        $pkg = Join-Path $item.FullName 'package.json'
        if (-not $ver -and (Test-Path -LiteralPath $pkg)) {
            try { $j = Get-Content -LiteralPath $pkg -Raw -Encoding UTF8 | ConvertFrom-Json; if ($j.version) { $ver = [string]$j.version } } catch { }
        }
    } else {
        $size = [double]$item.Length
        if ($item.Extension -eq '.dll') { $ver = Get-DllVersion $item; $dll = $item.Name }
    }
    if (-not $ver) { $ver = '?' }
    return [PSCustomObject]@{ Kind = $kind; Name = $name; Version = $ver; Dll = $dll; Date = $date; Size = $size }
}

$sections = @(
    @{ Kind = '서버'; Title = '서버 모드 (SPT_Runtime\user\mods)'; Path = 'SPT_Runtime\user\mods' }
    @{ Kind = '클라'; Title = '클라 모드 (BepInEx\plugins)';       Path = 'BepInEx\plugins' }
    @{ Kind = '패처'; Title = '패처 (BepInEx\patchers)';           Path = 'BepInEx\patchers' }
)

Write-Host '모드 목록 읽는 중...'
$all = New-Object System.Collections.ArrayList
$missing = @()
foreach ($s in $sections) {
    $p = Join-Path $Root $s.Path
    if (-not (Test-Path -LiteralPath $p)) { $missing += $s.Path; continue }
    foreach ($it in (Get-ChildItem -LiteralPath $p -Force -ErrorAction SilentlyContinue | Sort-Object Name)) {
        if (-not $it.PSIsContainer -and $it.Extension -notin @('.dll', '.disabled', '.bak') -and $it.Name -notlike '*.dll.*') { continue }  # .txt/.log 등은 모드 아님
        [void]$all.Add((Get-ModEntry $it $s.Kind))
    }
}

# --- 지난 목록과 비교 ---------------------------------------------------------
# 결과는 바탕화면에 Mod_List_<년월일_시분>.txt 로 (OneDrive 바탕화면도 이 함수가 찾음). 못 찾으면 SPT 폴더에.
# 비교는 바탕화면에 남은 가장 최근 Mod_List_*.txt 의 표를 다시 읽어서 한다(따로 기록 폴더 없음).
$desk = [Environment]::GetFolderPath('Desktop')
if (-not $desk -or -not (Test-Path -LiteralPath $desk)) { $desk = $Root }

# v2 초판이 만들던 Mod_List_History 폴더 정리 (안에 그 기록 csv만 있을 때만)
foreach ($h in @((Join-Path $desk 'Mod_List_History'), (Join-Path $Root 'Mod_List_History'))) {
    if (Test-Path -LiteralPath $h) {
        $other = @(Get-ChildItem -LiteralPath $h -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike 'Mod_List_*.csv' })
        if ($other.Count -eq 0) { Remove-Item -LiteralPath $h -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

$prevFile = Get-ChildItem -LiteralPath $desk -Filter 'Mod_List_*.txt' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1

$diff = New-Object System.Collections.ArrayList
if ($prevFile) {
    # 표 한 줄: "  이름  버전  2026-10-12  1.2 MB"  /  구역 제목: "■ 서버 모드 ..."
    $prev = @{}; $kind = $null
    foreach ($line in (Get-Content -LiteralPath $prevFile.FullName -Encoding UTF8)) {
        if ($line -match '^■ (서버|클라|패처) ') { $kind = $Matches[1]; continue }
        if ($line -match '^■ ') { $kind = $null; continue }
        if ($kind -and $line -match '^  (.+?)\s+(\S+)\s+(\d{4}-\d{2}-\d{2})\s+[\d.,]+ (KB|MB|GB)\s*$') {
            $prev["$kind|$($Matches[1])"] = [PSCustomObject]@{ Kind = $kind; Name = $Matches[1]; Version = $Matches[2]; Date = $Matches[3] }
        }
    }
    $now = @{}
    foreach ($m in $all) {
        $k = "$($m.Kind)|$($m.Name)"; $now[$k] = $true
        if (-not $prev.ContainsKey($k)) { [void]$diff.Add("  + 추가   [$($m.Kind)] $($m.Name)  $($m.Version)") }
        elseif ($prev[$k].Version -ne $m.Version) { [void]$diff.Add("  ~ 버전   [$($m.Kind)] $($m.Name)  $($prev[$k].Version) → $($m.Version)") }
        elseif ($m.Dll -and $prev[$k].Date -ne $m.Date.ToString('yyyy-MM-dd')) { [void]$diff.Add("  ~ 파일   [$($m.Kind)] $($m.Name)  (버전 같고 DLL 날짜만 바뀜)") }
    }
    foreach ($k in $prev.Keys) { if (-not $now.ContainsKey($k)) { $r = $prev[$k]; [void]$diff.Add("  - 삭제   [$($r.Kind)] $($r.Name)  $($r.Version)") } }
}

# --- 출력 ---------------------------------------------------------------------
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("SPT 모드 목록  —  $(Get-Date -Format 'yyyy-MM-dd HH:mm')")
[void]$sb.AppendLine("위치: $Root")
$sptDll = Get-ChildItem -LiteralPath (Join-Path $Root 'SPT_Runtime') -Filter 'SPT.Server*.dll' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($sptDll) { [void]$sb.AppendLine("SPT 서버: $(Get-DllVersion $sptDll)") }
foreach ($s in $sections) {
    $c = @($all | Where-Object { $_.Kind -eq $s.Kind }).Count
    [void]$sb.Append("$($s.Kind) ${c}개  ")
}
[void]$sb.AppendLine('')
foreach ($m in $missing) { [void]$sb.AppendLine("[!] $m 폴더가 없습니다") }
[void]$sb.AppendLine('')

if ($prevFile) {
    [void]$sb.AppendLine("■ 지난 목록($($prevFile.BaseName))과 달라진 점")
    if ($diff.Count -eq 0) { [void]$sb.AppendLine('  (변화 없음)') } else { foreach ($d in $diff) { [void]$sb.AppendLine($d) } }
    [void]$sb.AppendLine('')
}

foreach ($s in $sections) {
    $list = @($all | Where-Object { $_.Kind -eq $s.Kind })
    if ($list.Count -eq 0) { continue }
    $w = [math]::Max(10, ($list | ForEach-Object { $_.Name.Length } | Measure-Object -Maximum).Maximum)
    [void]$sb.AppendLine("■ $($s.Title)  —  $($list.Count)개")
    [void]$sb.AppendLine(('-' * 90))
    foreach ($m in $list) {
        # 이름은 자르지 않음 — 다음 실행 때 이 표를 다시 읽어 비교하기 때문
        [void]$sb.AppendLine(("  {0}  {1,-14} {2:yyyy-MM-dd} {3,9}" -f $m.Name.PadRight($w), $m.Version, $m.Date, (Format-Size $m.Size)))
    }
    [void]$sb.AppendLine('')
}

$text = $sb.ToString()
$outFile = Join-Path $desk ("Mod_List_{0}.txt" -f (Get-Date -Format 'yyyyMMdd_HHmm'))
[System.IO.File]::WriteAllText($outFile, $text, (New-Object System.Text.UTF8Encoding $true))

$clip = $false
try { Set-Clipboard -Value $text -ErrorAction Stop; $clip = $true } catch { }

Write-Host ''
Write-Host $text
Write-Host '===================================================='
Write-Host "  저장: $outFile" -ForegroundColor Green
if ($clip) { Write-Host '  클립보드에도 복사했습니다 — 바로 붙여넣기 가능' -ForegroundColor Green }
Write-Host '===================================================='
Pause-Exit 0
