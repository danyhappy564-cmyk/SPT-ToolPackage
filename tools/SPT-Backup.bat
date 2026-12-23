<# : SPT-Backup
@echo off
chcp 65001 > nul
title SPT 백업
set "BK_DIR=%~dp0"
set "BK_FILE=%~f0"
powershell -noProfile -executionPolicy bypass -command "[System.IO.File]::ReadAllText($env:BK_FILE, [System.Text.Encoding]::UTF8) | Invoke-Expression"
exit /b
#>

# ============================================================================
#  SPT 백업 v1 (2026-10-12)
#
#  SPT 최상위 폴더(SPT_Runtime·BepInEx가 보이는 곳)에 넣고 더블클릭.
#  프로필 / 클라 모드 설정(BepInEx\config) / 서버 모드 설정 을 zip 하나로 백업하고 되돌립니다.
#  백업 위치: SPT 폴더\_SPT_Backup\SPT_백업_<년월일_시분>.zip (최근 15개 보관)
#
#  - 모드 본체(DLL·데이터)는 백업하지 않습니다 — 설정 파일만이라 작고 빠릅니다.
#    서버 모드 설정 = 모드 폴더 맨 위의 설정 파일 + config/configs/settings 폴더 안 파일.
#  - 복원 직전 지금 상태를 "복원직전" 백업으로 자동 저장합니다(잘못 복원해도 되돌릴 수 있게).
#  - 복원은 백업에 든 파일만 덮어씁니다. 그 뒤에 새로 생긴 파일은 지우지 않습니다.
#  - 지금 없는 서버 모드의 설정은 복원하지 않습니다(설정만 든 빈 모드 폴더가 생기지 않게).
# ============================================================================

$ErrorActionPreference = 'Continue'
$Root = $env:BK_DIR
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

if (-not ((Test-Path -LiteralPath (Join-Path $Root 'BepInEx')) -or (Test-Path -LiteralPath (Join-Path $Root 'SPT_Runtime')))) {
    Write-Host '여기는 SPT 폴더가 아닙니다 (BepInEx / SPT_Runtime 이 안 보임).' -ForegroundColor Red
    Write-Host 'SPT 최상위 폴더(예: E:\SPT 4.1)에 이 파일을 넣고 실행하세요.' -ForegroundColor Red
    Pause-Exit 1
}

$userDir = 'SPT_Runtime\user'
if (-not (Test-Path -LiteralPath (Join-Path $Root $userDir)) -and (Test-Path -LiteralPath (Join-Path $Root 'user'))) { $userDir = 'user' }
$bkDir = Join-Path $Root '_SPT_Backup'
$keepNormal = 15
$keepPre = 5

$cats = [ordered]@{
    '프로필'         = "$userDir\profiles"
    '클라 모드 설정' = 'BepInEx\config'
    '서버 모드 설정' = "$userDir\mods"
    '모드 저장 자료' = "$userDir\profileData"
    '게임 설정'      = "$userDir\sptSettings"
}
$cfgExt = @('.json', '.jsonc', '.json5', '.cfg', '.toml', '.yaml', '.yml', '.ini', '.txt', '.xml')
$cfgDirNames = '^(config|configs|settings|cfg|presets?)$'
$skipDirNames = '^(backups|logs?|cache|journal|simlab|db|database|data|bundles|assets|runs)$'

function Test-Running {
    return @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match '^(EscapeFromTarkov|SPT\.Server)$' })
}

# 카테고리 하나의 백업 대상 파일
function Get-CatFiles([string]$cat) {
    $base = Join-Path $Root $cats[$cat]
    if (-not (Test-Path -LiteralPath $base)) { return @() }
    $all = @(Get-ChildItem -LiteralPath $base -Recurse -File -Force -ErrorAction SilentlyContinue)
    $out = @()
    foreach ($f in $all) {
        $rel = $f.FullName.Substring($base.Length).TrimStart('\', '/')
        $parts = @($rel -split '[\\/]')
        $dirParts = @(); if ($parts.Count -gt 1) { $dirParts = $parts[0..($parts.Count - 2)] }
        if (@($dirParts | Where-Object { $_ -match $skipDirNames }).Count -gt 0) { continue }
        if ($f.Extension -eq '.log') { continue }
        switch ($cat) {
            '프로필' { if ($f.Extension -eq '.json') { $out += $f } }
            { $_ -in '모드 저장 자료', '게임 설정' } { if ($f.Length -le 20MB) { $out += $f } }
            '클라 모드 설정' { if ($f.Length -le 20MB) { $out += $f } }
            '서버 모드 설정' {
                if ($cfgExt -notcontains $f.Extension.ToLowerInvariant() -or $f.Length -gt 5MB) { continue }
                if ($f.Name -in @('package.json', 'manifest.json')) { continue }
                # parts[0] = 모드 폴더. 모드 폴더 맨 위 파일, 또는 설정 폴더 안의 파일만
                if ($parts.Count -eq 2) { $out += $f }
                elseif (@($dirParts | Select-Object -Skip 1 | Where-Object { $_ -match $cfgDirNames }).Count -gt 0) { $out += $f }
            }
        }
    }
    return $out
}

function Read-SharedBytes([string]$path) {
    $fs = [System.IO.File]::Open($path, 'Open', 'Read', ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
    try { $ms = New-Object System.IO.MemoryStream; $fs.CopyTo($ms); return $ms.ToArray() } finally { $fs.Dispose() }
}

function New-Backup([string[]]$catNames, [string]$tag) {
    if (-not (Test-Path -LiteralPath $bkDir)) { New-Item -ItemType Directory -Path $bkDir | Out-Null }
    $name = "SPT_백업_$(Get-Date -Format 'yyyyMMdd_HHmmss')$tag.zip"
    $zipPath = Join-Path $bkDir $name
    $zip = [System.IO.Compression.ZipFile]::Open($zipPath, 'Create')
    $count = @{}; $fail = 0
    try {
        foreach ($c in $catNames) {
            $count[$c] = 0
            foreach ($f in (Get-CatFiles $c)) {
                $rel = $f.FullName.Substring($Root.Length).TrimStart('\', '/') -replace '\\', '/'
                try {
                    $bytes = Read-SharedBytes $f.FullName
                    $e = $zip.CreateEntry($rel, [System.IO.Compression.CompressionLevel]::Optimal)
                    $e.LastWriteTime = $f.LastWriteTime
                    $s = $e.Open(); try { $s.Write($bytes, 0, $bytes.Length) } finally { $s.Dispose() }
                    $count[$c]++
                } catch { $fail++ }
            }
        }
    } finally { $zip.Dispose() }
    $size = (Get-Item -LiteralPath $zipPath).Length
    $summary = ($catNames | ForEach-Object { "$_ $($count[$_])개" }) -join ', '
    Write-Host ("  저장: _SPT_Backup\{0}  ({1}, {2})" -f $name, $summary, (Format-Size $size)) -ForegroundColor Green
    if ($fail -gt 0) { Write-Host "  ! $fail 개 파일은 읽지 못해 빠졌습니다" -ForegroundColor Yellow }
    # 오래된 것 정리 (일반 / 복원직전 따로)
    $all = @(Get-ChildItem -LiteralPath $bkDir -Filter 'SPT_백업_*.zip' -File | Sort-Object Name -Descending)
    $all | Where-Object { $_.Name -notlike '*_복원직전.zip' } | Select-Object -Skip $keepNormal | Remove-Item -Force -ErrorAction SilentlyContinue
    $all | Where-Object { $_.Name -like '*_복원직전.zip' } | Select-Object -Skip $keepPre | Remove-Item -Force -ErrorAction SilentlyContinue
    return $zipPath
}

function Get-EntryCat([string]$entry) {
    $p = $entry -replace '/', '\'
    foreach ($c in $cats.Keys) { if ($p.StartsWith($cats[$c] + '\', [System.StringComparison]::OrdinalIgnoreCase)) { return $c } }
    return ''
}

function Restore-Backup([string]$zipPath) {
    $zip = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
    try {
        $byCat = @{}
        foreach ($e in $zip.Entries) { if (-not $e.Name) { continue }; $c = Get-EntryCat $e.FullName; if ($c) { if (-not $byCat[$c]) { $byCat[$c] = @() }; $byCat[$c] += $e } }
        $avail = @($cats.Keys | Where-Object { $byCat[$_] })
        if ($avail.Count -eq 0) { Write-Host '이 백업에는 복원할 파일이 없습니다.' -ForegroundColor Yellow; return }
        Write-Host ''
        $i = 0
        foreach ($c in $avail) { $i++; Write-Host ("  [{0}] {1}  ({2}개)" -f $i, $c, $byCat[$c].Count) }
        $s = Read-Host '복원할 것 번호 (예: 1,3 / 엔터 = 전부)'
        $pick = @()
        if (-not $s) { $pick = $avail } else { foreach ($n in ($s -split '[,\s]+' | Where-Object { $_ -match '^\d+$' })) { $n = [int]$n; if ($n -ge 1 -and $n -le $avail.Count) { $pick += $avail[$n - 1] } } }
        $pick = @($pick | Select-Object -Unique)
        if ($pick.Count -eq 0) { return }
        if ($pick -contains '서버 모드 설정' -or $pick -contains '클라 모드 설정') {
            Write-Host '  ※ 모드를 그 뒤에 업데이트했다면 옛 설정이 새 버전과 안 맞을 수 있습니다.' -ForegroundColor Yellow
        }
        if ((Read-Host ("{0} 을(를) 복원할까요? 지금 상태는 먼저 '복원직전'으로 백업합니다 [y/n]" -f ($pick -join ', '))) -notmatch '^[yY]') { return }

        Write-Host ''
        Write-Host '지금 상태 백업 중...'
        [void](New-Backup $pick '_복원직전')

        $ok = 0; $skipMod = @{}; $fail = 0
        foreach ($c in $pick) {
            foreach ($e in $byCat[$c]) {
                $dest = Join-Path $Root ($e.FullName -replace '/', '\')
                if ($c -eq '서버 모드 설정') {
                    $modName = (($e.FullName -replace '\\', '/').Substring($cats[$c].Length + 1) -split '/')[0]
                    if (-not (Test-Path -LiteralPath (Join-Path (Join-Path $Root $cats[$c]) $modName))) { $skipMod[$modName] = $true; continue }
                }
                try {
                    $dd = Split-Path -Parent $dest
                    if (-not (Test-Path -LiteralPath $dd)) { New-Item -ItemType Directory -Path $dd -Force | Out-Null }
                    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($e, $dest, $true)
                    $ok++
                } catch { $fail++; Write-Host "  ! $($e.FullName): $($_.Exception.Message)" -ForegroundColor Red }
            }
        }
        Write-Host ''
        Write-Host "복원 완료: $ok 개 파일" -ForegroundColor Green
        if ($skipMod.Count -gt 0) { Write-Host ("지금 없는 서버 모드라 건너뜀: " + (($skipMod.Keys | Sort-Object) -join ', ')) -ForegroundColor Gray }
        if ($fail -gt 0) { Write-Host "$fail 개는 실패 (위 메시지 참고)" -ForegroundColor Red }
    } finally { $zip.Dispose() }
}

# --- 메뉴 ---------------------------------------------------------------------
Write-Host '===================================================='
Write-Host '  SPT 백업'
Write-Host "  백업 폴더: $bkDir"
Write-Host '===================================================='
while ($true) {
    Write-Host ''
    Write-Host '  [1] 지금 백업하기 (프로필 + 모드 설정·저장 자료 + 게임 설정)'
    Write-Host '  [2] 백업에서 되돌리기'
    Write-Host '  [3] 백업 폴더 열기'
    Write-Host '  [Q] 종료'
    $c = Read-Host '선택'
    if ($c -match '^[qQ]$' -or $c -eq '') { exit 0 }
    if ($c -eq '1') {
        $run = Test-Running
        if ($run.Count -gt 0) {
            Write-Host '  ! 게임/서버가 켜져 있습니다. 프로필은 서버를 끌 때 저장되므로 지금 백업하면 최신 상태가 아닐 수 있습니다.' -ForegroundColor Yellow
            if ((Read-Host '  그래도 백업할까요? [y/n]') -notmatch '^[yY]') { continue }
        }
        Write-Host '백업 중...'
        [void](New-Backup @($cats.Keys) '')
    } elseif ($c -eq '2') {
        $run = Test-Running
        if ($run.Count -gt 0) { Write-Host '  게임과 서버를 끄고 다시 하세요 (켜진 채 복원하면 서버가 프로필을 다시 덮어씁니다).' -ForegroundColor Red; continue }
        $list = @(Get-ChildItem -LiteralPath $bkDir -Filter 'SPT_백업_*.zip' -File -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
        if ($list.Count -eq 0) { Write-Host '  백업이 없습니다.' -ForegroundColor Yellow; continue }
        Write-Host ''
        $i = 0
        foreach ($b in $list) {
            $i++
            $label = $b.BaseName -replace '^SPT_백업_', ''
            if ($label -match '^(\d{4})(\d\d)(\d\d)_(\d\d)(\d\d)(\d\d)(.*)$') { $label = "$($Matches[1])-$($Matches[2])-$($Matches[3]) $($Matches[4]):$($Matches[5])$($Matches[7] -replace '_', ' ')" }
            Write-Host ("  {0,3}. {1,-28} {2,9}" -f $i, $label, (Format-Size $b.Length))
        }
        $n = Read-Host '번호'
        if ($n -match '^\d+$' -and [int]$n -ge 1 -and [int]$n -le $list.Count) { Restore-Backup $list[[int]$n - 1].FullName }
    } elseif ($c -eq '3') {
        if (-not (Test-Path -LiteralPath $bkDir)) { New-Item -ItemType Directory -Path $bkDir | Out-Null }
        try { Start-Process explorer.exe -ArgumentList "`"$bkDir`"" } catch { }
    }
}
