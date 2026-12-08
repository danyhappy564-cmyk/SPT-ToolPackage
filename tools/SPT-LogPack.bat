<# : SPT-LogPack
@echo off
chcp 65001 > nul
title SPT 로그 묶음
set "LP_DIR=%~dp0"
set "LP_FILE=%~f0"
powershell -noProfile -executionPolicy bypass -command "[System.IO.File]::ReadAllText($env:LP_FILE, [System.Text.Encoding]::UTF8) | Invoke-Expression"
exit /b
#>

# ============================================================================
#  SPT 로그 묶음 v1 (2026-10-12)
#
#  SPT 최상위 폴더(SPT_Runtime·BepInEx가 보이는 곳)에 넣고 더블클릭.
#  버그 제보에 필요한 것을 zip 하나로 묶어 바탕화면에 저장합니다.
#    - BepInEx LogOutput.log / ErrorLog.log
#    - SPT 서버 로그 최근 3개
#    - 게임(EFT) 로그 가장 최근 판 폴더
#    - 모드 기록 최근 것: SAIN 일지·시뮬 요약, RAM 클리너 기록·보고서
#    - 모드 목록(이름·버전), PC 정보(OS·CPU·RAM·그래픽카드·남은 용량)
#    - 바탕화면의 최근 SPT 진단 결과(SPT-Doctor) 가 있으면 같이
#  텍스트 파일 속 Windows 사용자 이름은 <USER>, 사용자 폴더는 %USERPROFILE% 로 가립니다 (디스코드 등에 올려도 되게).
#  게임이 켜져 있어도 됩니다(쓰는 중인 로그도 읽기만 함).
# ============================================================================

$ErrorActionPreference = 'Continue'
$Root = $env:LP_DIR
if (-not $Root) { $Root = (Get-Location).Path }
$Root = $Root.TrimEnd('\')
Set-Location -LiteralPath $Root
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Pause-Exit([int]$code) { Write-Host ''; Read-Host '종료하려면 엔터' | Out-Null; exit $code }
function Format-Size([double]$b) {
    if ($b -ge 1GB) { return ('{0:N2} GB' -f ($b / 1GB)) }
    if ($b -ge 1MB) { return ('{0:N1} MB' -f ($b / 1MB)) }
    return ('{0:N0} KB' -f [math]::Ceiling($b / 1KB))
}

# 압축을 풀면서 폴더가 하나 더 생긴 경우(SPT\SPT-진단키트\이 파일): 바로 위가 SPT 폴더면 그걸 씀
function Test-SptRoot([string]$d) { return ((Test-Path -LiteralPath (Join-Path $d 'BepInEx')) -and ((Test-Path -LiteralPath (Join-Path $d 'SPT_Runtime')) -or (Test-Path -LiteralPath (Join-Path $d 'EscapeFromTarkov.exe')))) }
if (-not (Test-SptRoot $Root)) {
    $up = Split-Path -Parent $Root
    if ($up -and (Test-SptRoot $up)) {
        Write-Host "이 파일이 SPT 폴더 안의 하위 폴더에 있어서, 바로 위 폴더를 SPT 폴더로 씁니다: $up" -ForegroundColor DarkGray
        $Root = $up.TrimEnd('\')
        Set-Location -LiteralPath $Root
    }
}
if (-not ((Test-Path -LiteralPath (Join-Path $Root 'BepInEx')) -or (Test-Path -LiteralPath (Join-Path $Root 'SPT_Runtime')))) {
    Write-Host '여기는 SPT 폴더가 아닙니다 (BepInEx / SPT_Runtime 이 안 보임).' -ForegroundColor Red
    Write-Host 'SPT 최상위 폴더(예: E:\SPT 4.1)에 이 파일을 넣고 실행하세요.' -ForegroundColor Red
    Pause-Exit 1
}

$desk = [Environment]::GetFolderPath('Desktop')
if (-not $desk -or -not (Test-Path -LiteralPath $desk)) { $desk = $Root }
$stamp = Get-Date -Format 'yyyyMMdd_HHmm'
$zipPath = Join-Path $desk "SPT_로그묶음_$stamp.zip"

# 가릴 문자열: 사용자 이름, 사용자 폴더 경로
$userName = $env:USERNAME
$textExt = @('.log', '.txt', '.md', '.html', '.json', '.jsonl', '.cfg', '.csv')

# 쓰는 중인 파일도 읽을 수 있게 공유 모드로 연다
function Read-SharedBytes([string]$path) {
    $fs = [System.IO.File]::Open($path, 'Open', 'Read', ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
    try {
        $ms = New-Object System.IO.MemoryStream
        $fs.CopyTo($ms)
        return $ms.ToArray()
    } finally { $fs.Dispose() }
}

function Mask-Text([string]$t) {
    # 사용자 폴더 경로 먼저(더 긴 것), 그다음 이름만 나온 곳
    if ($env:USERPROFILE) { $t = [regex]::Replace($t, [regex]::Escape($env:USERPROFILE), '%USERPROFILE%', 'IgnoreCase') }
    if ($userName -and $userName.Length -ge 3) { $t = [regex]::Replace($t, '(?<![A-Za-z0-9])' + [regex]::Escape($userName) + '(?![A-Za-z0-9])', '<USER>', 'IgnoreCase') }
    return $t
}

$added = New-Object System.Collections.ArrayList
$skipped = New-Object System.Collections.ArrayList
$maxFile = 200MB

function Add-Bytes($zip, [string]$entryName, [byte[]]$bytes) {
    $e = $zip.CreateEntry(($entryName -replace '\\', '/'), [System.IO.Compression.CompressionLevel]::Optimal)
    $s = $e.Open()
    try { $s.Write($bytes, 0, $bytes.Length) } finally { $s.Dispose() }
}

function Add-File($zip, [System.IO.FileInfo]$f, [string]$entryName) {
    if ($f.Length -gt $maxFile) { [void]$skipped.Add("$entryName (너무 큼: $(Format-Size $f.Length))"); return }
    try {
        $bytes = Read-SharedBytes $f.FullName
        if ($textExt -contains $f.Extension.ToLowerInvariant()) {
            $txt = [System.Text.Encoding]::UTF8.GetString($bytes)
            $bytes = [System.Text.Encoding]::UTF8.GetBytes((Mask-Text $txt))
        }
        Add-Bytes $zip $entryName $bytes
        [void]$added.Add([PSCustomObject]@{ Name = $entryName; Size = [double]$f.Length })
    } catch {
        [void]$skipped.Add("$entryName (읽기 실패: $($_.Exception.Message))")
    }
}

# 상대 경로(와일드카드 가능) 아래에서 최근 파일 N개
function Get-Recent([string]$rel, [string[]]$patterns, [int]$n, [switch]$Recurse) {
    $out = @()
    foreach ($d in @(Resolve-Path -Path (Join-Path $Root $rel) -ErrorAction SilentlyContinue | ForEach-Object { $_.ProviderPath })) {
        if (-not (Test-Path -LiteralPath $d -PathType Container)) { continue }
        foreach ($p in $patterns) {
            if ($Recurse) { $out += @(Get-ChildItem -LiteralPath $d -Filter $p -File -Recurse -Force -ErrorAction SilentlyContinue) }
            else { $out += @(Get-ChildItem -LiteralPath $d -Filter $p -File -Force -ErrorAction SilentlyContinue) }
        }
    }
    return @($out | Sort-Object LastWriteTime -Descending | Select-Object -First $n)
}

function Rel([System.IO.FileInfo]$f) {
    if ($f.FullName.StartsWith($Root, [System.StringComparison]::OrdinalIgnoreCase)) { return $f.FullName.Substring($Root.Length).TrimStart('\') }
    return $f.Name
}

Write-Host '===================================================='
Write-Host '  SPT 로그 묶음 만드는 중...'
Write-Host '===================================================='

# --- PC 정보 / 모드 목록 (텍스트로 만들어 넣음) -----------------------------
function Get-PcInfo {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("만든 시각: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
    [void]$sb.AppendLine("SPT 위치: $Root")
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
        [void]$sb.AppendLine("OS: $($os.Caption) $($os.Version)")
        [void]$sb.AppendLine(("RAM: {0:N1} GB (남음 {1:N1} GB)" -f ($os.TotalVisibleMemorySize / 1MB), ($os.FreePhysicalMemory / 1MB)))
        [void]$sb.AppendLine(("페이지 파일(가상 메모리) 최대: {0:N1} GB" -f ($os.TotalVirtualMemorySize / 1MB)))
    } catch { [void]$sb.AppendLine('OS 정보 못 읽음') }
    try { foreach ($c in (Get-CimInstance Win32_Processor -ErrorAction Stop)) { [void]$sb.AppendLine("CPU: $($c.Name.Trim()) ($($c.NumberOfCores)코어/$($c.NumberOfLogicalProcessors)스레드)") } } catch { }
    try { foreach ($g in (Get-CimInstance Win32_VideoController -ErrorAction Stop)) { [void]$sb.AppendLine("그래픽: $($g.Name) / 드라이버 $($g.DriverVersion) ($($g.DriverDate))") } } catch { }
    try {
        $drv = (Get-Item -LiteralPath $Root).PSDrive
        [void]$sb.AppendLine(("SPT 드라이브 남은 용량: {0}" -f (Format-Size $drv.Free)))
    } catch { }
    $proc = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match '^(EscapeFromTarkov|SPT\.Server|SPT\.Launcher)$' }
    if ($proc) { [void]$sb.AppendLine("실행 중: $((($proc | Select-Object -ExpandProperty ProcessName -Unique) -join ', '))") }
    return $sb.ToString()
}

function Get-DllVersion([System.IO.FileInfo]$f) {
    try {
        $vi = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($f.FullName)
        $v = $vi.FileVersion
        if (-not $v -or $v -eq '0.0.0.0' -or $v -eq '1.0.0.0') { if ($vi.ProductVersion) { $v = $vi.ProductVersion } }
        if ($v) { return (($v -split '\+')[0]).Trim() }
    } catch { }
    return '?'
}

function Get-ModListText {
    $sb = New-Object System.Text.StringBuilder
    foreach ($sec in @(@('서버 모드', 'SPT_Runtime\user\mods'), @('클라 모드', 'BepInEx\plugins'), @('패처', 'BepInEx\patchers'))) {
        $p = Join-Path $Root $sec[1]
        [void]$sb.AppendLine("■ $($sec[0]) ($($sec[1]))")
        if (-not (Test-Path -LiteralPath $p)) { [void]$sb.AppendLine('  (폴더 없음)'); continue }
        foreach ($it in (Get-ChildItem -LiteralPath $p -Force -ErrorAction SilentlyContinue | Sort-Object Name)) {
            if ($it.PSIsContainer) {
                $dll = Get-ChildItem -LiteralPath $it.FullName -Filter '*.dll' -File -Recurse -ErrorAction SilentlyContinue | Sort-Object Length -Descending | Select-Object -First 1
                $v = '?'; if ($dll) { $v = Get-DllVersion $dll }
                [void]$sb.AppendLine("  $($it.Name)  $v")
            } else {
                $v = ''; if ($it.Extension -eq '.dll') { $v = Get-DllVersion $it }
                [void]$sb.AppendLine("  $($it.Name)  $v")
            }
        }
        [void]$sb.AppendLine('')
    }
    return $sb.ToString()
}

# --- 묶기 --------------------------------------------------------------------
if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
$zip = [System.IO.Compression.ZipFile]::Open($zipPath, 'Create')
try {
    Add-Bytes $zip '00_PC정보.txt' ([System.Text.Encoding]::UTF8.GetBytes((Mask-Text (Get-PcInfo))))
    Add-Bytes $zip '00_모드목록.txt' ([System.Text.Encoding]::UTF8.GetBytes((Mask-Text (Get-ModListText))))

    # BepInEx
    foreach ($n in @('LogOutput.log', 'ErrorLog.log')) {
        $f = Join-Path $Root "BepInEx\$n"
        if (Test-Path -LiteralPath $f) { Add-File $zip (Get-Item -LiteralPath $f) "BepInEx\$n" }
    }
    $cfg = Join-Path $Root 'BepInEx\config\BepInEx.cfg'
    if (Test-Path -LiteralPath $cfg) { Add-File $zip (Get-Item -LiteralPath $cfg) 'BepInEx\config\BepInEx.cfg' }

    # 서버 로그 최근 3개
    foreach ($f in (Get-Recent 'SPT_Runtime\user\logs' @('*.log', '*.txt') 3 -Recurse)) { Add-File $zip $f (Rel $f) }
    foreach ($f in (Get-Recent 'user\logs' @('*.log', '*.txt') 3 -Recurse)) { Add-File $zip $f (Rel $f) }

    # 게임(EFT) 로그: 가장 최근 판 폴더 하나
    $eftLogs = Join-Path $Root 'Logs'
    if (Test-Path -LiteralPath $eftLogs) {
        $last = Get-ChildItem -LiteralPath $eftLogs -Directory -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($last) { foreach ($f in (Get-ChildItem -LiteralPath $last.FullName -File -Recurse -ErrorAction SilentlyContinue)) { Add-File $zip $f (Rel $f) } }
    }

    # SPT 5.0 게임 기록(게임 폴더 바로 아래): tushonka.log·날짜별 최근 2개, 충돌 기록 tushonka.fault.<번호>.log 중 내용 있는 최근 3개 (2026-12-08)
    foreach ($f in (Get-Recent '.' @('tushonka.log') 1)) { Add-File $zip $f (Rel $f) }
    foreach ($f in (Get-Recent '.' @('tushonka.2*.log') 2)) { Add-File $zip $f (Rel $f) }
    foreach ($f in @(Get-Recent '.' @('tushonka.fault.*.log') 10 | Where-Object { $_.Length -gt 0 } | Select-Object -First 3)) { Add-File $zip $f (Rel $f) }

    # 모드 기록 최근 것
    foreach ($f in (Get-Recent 'BepInEx\config\SAIN*\Journal' @('*') 2 -Recurse)) { Add-File $zip $f (Rel $f) }
    foreach ($f in (Get-Recent 'BepInEx\config\SAIN*\SimLab' @('*.md') 1 -Recurse)) { Add-File $zip $f (Rel $f) }
    foreach ($f in (Get-Recent 'BepInEx\RamCleaner' @('*.log') 1)) { Add-File $zip $f (Rel $f) }
    foreach ($f in (Get-Recent 'BepInEx\RamCleaner' @('*.html') 1)) { Add-File $zip $f (Rel $f) }

    # 바탕화면의 최근 진단 결과
    $doc = Get-ChildItem -LiteralPath $desk -Filter 'SPT_진단_*.txt' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($doc) { Add-File $zip $doc "00_$($doc.Name)" }
} finally {
    $zip.Dispose()
}

$zipSize = (Get-Item -LiteralPath $zipPath).Length
Write-Host ''
foreach ($a in $added) { Write-Host ("  + {0,-60} {1,9}" -f $a.Name, (Format-Size $a.Size)) -ForegroundColor Gray }
foreach ($s in $skipped) { Write-Host "  ! $s" -ForegroundColor Yellow }
if (-not (Test-Path -LiteralPath (Join-Path $Root 'BepInEx\LogOutput.log'))) {
    Write-Host ''
    Write-Host '  ! LogOutput.log 이 없습니다 — 게임을 한 번 켜서 문제를 재현한 뒤 다시 실행하세요.' -ForegroundColor Yellow
}
Write-Host ''
Write-Host '===================================================='
Write-Host "  저장: $zipPath  ($(Format-Size $zipSize))" -ForegroundColor Green
Write-Host '  사용자 이름은 <USER> 로 가렸습니다. 이 zip 하나만 보내면 됩니다.' -ForegroundColor Green
Write-Host '  ※ 문제가 난 판 직후에 실행하세요 — 게임을 다시 켜면 LogOutput.log 가 새로 써집니다.' -ForegroundColor Gray
Write-Host '===================================================='
try { Start-Process explorer.exe -ArgumentList "/select,`"$zipPath`"" } catch { }
Pause-Exit 0
