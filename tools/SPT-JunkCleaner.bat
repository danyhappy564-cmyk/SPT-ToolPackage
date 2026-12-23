<# : SPT-JunkCleaner
@echo off
chcp 65001 > nul
title SPT 찌꺼기 청소기
set "JC_DIR=%~dp0"
set "JC_FILE=%~f0"
powershell -noProfile -executionPolicy bypass -command "[System.IO.File]::ReadAllText($env:JC_FILE, [System.Text.Encoding]::UTF8) | Invoke-Expression"
exit /b
#>

# ============================================================================
#  SPT 찌꺼기 청소기 v2.1 (2026-10-12)
#
#  SPT 최상위 폴더(SPT_Runtime·BepInEx가 보이는 곳)에 넣고 더블클릭.
#  - 캐시 / 게임·서버 로그 / 모드 기록(RAM 클리너, SAIN 일지·시뮬, 모드 logs 폴더)
#    / 모드 폴더 곳곳의 *.log 를 찾아 종류별 용량을 보여주고 지웁니다.
#  - "오늘 것 남기기"를 고르면 24시간 안에 만들어진 파일은 남깁니다
#    (방금 판 LogOutput.log를 버그 제보용으로 남길 때).
#  - 게임·서버가 켜져 있으면 지우지 않습니다(쓰는 중인 파일·서버 캐시 보호).
#  - 설정·프리셋·모드 본체(.dll/.json/.cfg)는 건드리지 않습니다.
#    모드 폴더 전체를 훑는 규칙은 *.log 하나뿐입니다.
#
#  v1과 다른 점: 실행 위치 고정(관리자 실행 시 System32에서 돌던 위험 제거),
#  종류별 묶음·용량 표시, 모드 기록 추가, 오늘 것 남기기, 실행 중 차단,
#  지운 개수·확보 용량 집계.
# ============================================================================

$ErrorActionPreference = 'Continue'
$Root = $env:JC_DIR
if (-not $Root) { $Root = (Get-Location).Path }
$Root = $Root.TrimEnd('\')
Set-Location -LiteralPath $Root

function Pause-Exit([int]$code) { Write-Host ''; Read-Host '종료하려면 엔터' | Out-Null; exit $code }

function Format-Size([double]$b) {
    if ($b -ge 1GB) { return ('{0:N2} GB' -f ($b / 1GB)) }
    if ($b -ge 1MB) { return ('{0:N1} MB' -f ($b / 1MB)) }
    if ($b -ge 1KB) { return ('{0:N0} KB' -f ($b / 1KB)) }
    return ('{0} B' -f [int64]$b)
}

Write-Host '===================================================='
Write-Host '  SPT 찌꺼기 청소기 v2.1'
Write-Host "  위치: $Root"
Write-Host '===================================================='

# --- 1. 위치 확인: SPT 폴더가 아니면 아무것도 안 함 --------------------------
# 압축을 풀면서 폴더가 하나 더 생긴 경우: 바로 위가 SPT 폴더(BepInEx + SPT_Runtime/게임 exe)면 그걸 씀
function Test-SptRoot([string]$d) { return ((Test-Path -LiteralPath (Join-Path $d 'BepInEx')) -and ((Test-Path -LiteralPath (Join-Path $d 'SPT_Runtime')) -or (Test-Path -LiteralPath (Join-Path $d 'EscapeFromTarkov.exe')))) }
if (-not (Test-SptRoot $Root)) {
    $up = Split-Path -Parent $Root
    if ($up -and (Test-SptRoot $up)) {
        Write-Host "이 파일이 SPT 폴더 안의 하위 폴더에 있어서, 바로 위 폴더를 청소합니다: $up" -ForegroundColor Yellow
        $Root = $up.TrimEnd('\')
        Set-Location -LiteralPath $Root
    }
}
if (-not ((Test-Path -LiteralPath (Join-Path $Root 'BepInEx')) -or (Test-Path -LiteralPath (Join-Path $Root 'SPT_Runtime')))) {
    Write-Host ''
    Write-Host '여기는 SPT 폴더가 아닙니다 (BepInEx / SPT_Runtime 이 안 보임).' -ForegroundColor Red
    Write-Host 'SPT 최상위 폴더(예: E:\SPT 4.1)에 이 파일을 넣고 실행하세요.' -ForegroundColor Red
    Pause-Exit 1
}

# --- 2. 게임/서버 실행 중이면 중단 -------------------------------------------
$running = Get-Process -ErrorAction SilentlyContinue | Where-Object {
    $_.ProcessName -match '^(EscapeFromTarkov|SPT\.Server|SPT\.Launcher|Aki\.Server|Aki\.Launcher)$'
}
if ($running) {
    Write-Host ''
    Write-Host ('실행 중: ' + (($running | Select-Object -ExpandProperty ProcessName -Unique) -join ', ')) -ForegroundColor Red
    Write-Host '게임과 서버를 끄고 다시 실행하세요 (쓰는 중인 로그·서버 캐시를 지우면 꼬입니다).' -ForegroundColor Red
    Pause-Exit 1
}

# --- 3. 청소 규칙 -------------------------------------------------------------
#  Path    : SPT 폴더 기준 상대 경로. * 사용 가능 (예: 모드 이름 자리)
#  Include : 지울 파일 패턴 (여러 개 가능)
#  Recurse : 하위 폴더까지
$rules = @(
    @{ Group = '캐시';       Name = 'BepInEx 캐시';             Path = 'BepInEx\cache';                  Include = @('*');      Recurse = $true  }
    @{ Group = '캐시';       Name = 'SPT 서버 캐시';            Path = 'SPT_Runtime\user\cache';         Include = @('*');      Recurse = $true  }
    @{ Group = '캐시';       Name = 'SPT 서버 캐시(구 구조)';   Path = 'user\cache';                     Include = @('*');      Recurse = $true  }
    @{ Group = '캐시';       Name = '아이템 아이콘 캐시(모드 아이콘이 이상할 때)'; Path = 'SPT_Runtime\user\sptappdata\live'; Include = @('*'); Recurse = $true }
    @{ Group = '캐시';       Name = '게임 캐시';                Path = 'cache';                          Include = @('*');      Recurse = $true  }

    @{ Group = '로그';       Name = 'BepInEx 로그';             Path = 'BepInEx';                        Include = @('LogOutput.log', 'ErrorLog.log', '*.log.bak'); Recurse = $false }
    @{ Group = '로그';       Name = '게임(EFT) 로그';           Path = 'Logs';                           Include = @('*');      Recurse = $true  }
    @{ Group = '로그';       Name = 'SPT 서버 로그';            Path = 'SPT_Runtime\user\logs';          Include = @('*');      Recurse = $true  }
    @{ Group = '로그';       Name = 'SPT 서버 로그(구 구조)';   Path = 'user\logs';                      Include = @('*');      Recurse = $true  }
    @{ Group = '로그';       Name = '크래시 덤프';              Path = '.';                              Include = @('*.dmp');  Recurse = $false }
    @{ Group = '로그';       Name = 'SPT 5.0 게임 기록(tushonka*.log)'; Path = '.';                      Include = @('tushonka.*.log', 'tushonka.log'); Recurse = $false }

    @{ Group = '모드 기록';  Name = 'RAM 클리너 기록·보고서';   Path = 'BepInEx\RamCleaner';             Include = @('*.log', '*.html'); Recurse = $true }
    @{ Group = '모드 기록';  Name = 'SAIN 레이드 일지';         Path = 'BepInEx\config\SAIN*\Journal';   Include = @('*');      Recurse = $true  }
    @{ Group = '모드 기록';  Name = 'SAIN 시뮬 기록(PC)';       Path = 'BepInEx\config\SAIN*\SimLab';    Include = @('*.jsonl', '*.md', '*.log'); Recurse = $true }
    @{ Group = '모드 기록';  Name = 'SAIN 시뮬 기록(서버)';     Path = 'SPT_Runtime\user\mods\*\SimLab\runs'; Include = @('*.json'); Recurse = $true }
    @{ Group = '모드 기록';  Name = '서버 모드 logs 폴더(APBS 등)'; Path = 'SPT_Runtime\user\mods\*\logs'; Include = @('*');     Recurse = $true  }

    @{ Group = '기타 *.log'; Name = '클라 모드 폴더의 *.log';   Path = 'BepInEx\plugins';                Include = @('*.log');  Recurse = $true  }
    @{ Group = '기타 *.log'; Name = 'BepInEx 설정 폴더의 *.log'; Path = 'BepInEx\config';                Include = @('*.log');  Recurse = $true  }
    @{ Group = '기타 *.log'; Name = '서버 모드 폴더의 *.log';   Path = 'SPT_Runtime\user\mods';          Include = @('*.log');  Recurse = $true  }
)

# --- 4. 스캔 ------------------------------------------------------------------
Write-Host ''
Write-Host '스캔 중...'
$seen = @{}
$found = New-Object System.Collections.ArrayList
foreach ($r in $rules) {
    $dirs = @(Resolve-Path -Path (Join-Path $Root $r.Path) -ErrorAction SilentlyContinue | ForEach-Object { $_.ProviderPath })
    $files = New-Object System.Collections.ArrayList
    foreach ($d in $dirs) {
        if (-not (Test-Path -LiteralPath $d -PathType Container)) { continue }
        foreach ($pat in $r.Include) {
            if ($r.Recurse) { $hits = Get-ChildItem -LiteralPath $d -Recurse -File -Force -Filter $pat -ErrorAction SilentlyContinue }
            else            { $hits = Get-ChildItem -LiteralPath $d -File -Force -Filter $pat -ErrorAction SilentlyContinue }
            foreach ($f in $hits) {
                if ($seen.ContainsKey($f.FullName)) { continue }   # 규칙끼리 겹치면 앞 규칙에만
                $seen[$f.FullName] = $true
                [void]$files.Add($f)
            }
        }
    }
    if ($files.Count -gt 0) {
        $size = ($files | Measure-Object -Property Length -Sum).Sum
        [void]$found.Add([PSCustomObject]@{ Group = $r.Group; Name = $r.Name; Path = $r.Path; Files = $files; Size = [double]$size })
    }
}

if ($found.Count -eq 0) {
    Write-Host ''
    Write-Host '지울 찌꺼기가 없습니다. 이미 깨끗합니다.' -ForegroundColor Green
    Pause-Exit 0
}

# 화면 번호 = 이 순서 (규칙 표의 그룹 순서 그대로)
$groupOrder = @($rules | ForEach-Object { $_.Group } | Select-Object -Unique)
$ordered = @(foreach ($gn in $groupOrder) { $found | Where-Object { $_.Group -eq $gn } })

function Show-List {
    $i = 0
    foreach ($gn in $groupOrder) {
        $g = @($ordered | Where-Object { $_.Group -eq $gn })
        if ($g.Count -eq 0) { continue }
        $gs = ($g | Measure-Object -Property Size -Sum).Sum
        Write-Host ''
        Write-Host ("[{0}]  {1}" -f $gn, (Format-Size $gs)) -ForegroundColor Cyan
        foreach ($it in $g) {
            $i++
            $newest = ($it.Files | Sort-Object LastWriteTime -Descending | Select-Object -First 1).LastWriteTime
            # 한글 폭 때문에 이름은 맨 뒤에
            Write-Host ("  {0,2}. {1,5}개 {2,10}  최근 {3:MM-dd HH:mm}  {4}" -f $i, $it.Files.Count, (Format-Size $it.Size), $newest, $it.Name) -ForegroundColor Yellow
            Write-Host ("                                        {0}" -f $it.Path) -ForegroundColor DarkGray
        }
    }
}

$total = ($found | Measure-Object -Property Size -Sum).Sum
$totalCount = ($found | ForEach-Object { $_.Files.Count } | Measure-Object -Sum).Sum
Show-List
Write-Host ''
Write-Host '===================================================='
Write-Host ("  합계: {0}개 파일, {1}" -f $totalCount, (Format-Size $total))
Write-Host '===================================================='

# --- 5. 삭제 ------------------------------------------------------------------
function Remove-Junk($items, [datetime]$keepAfter) {
    $n = 0; $bytes = 0.0; $kept = 0; $fail = 0
    foreach ($it in $items) {
        foreach ($f in $it.Files) {
            # 캐시는 "오늘 것 남기기"와 상관없이 다 지움 (남길 이유가 없음)
            if ($it.Group -ne '캐시' -and $f.LastWriteTime -gt $keepAfter) { $kept++; continue }
            try {
                $len = $f.Length
                Remove-Item -LiteralPath $f.FullName -Force -ErrorAction Stop
                $n++; $bytes += $len
            } catch { $fail++ }
        }
        # 캐시·일지처럼 폴더째 비우는 규칙은 빈 하위 폴더도 정리 (규칙 폴더 자체는 남김)
        if ($it.Path -notmatch '^(\.|BepInEx|BepInEx\\plugins|BepInEx\\config|SPT_Runtime\\user\\mods)$') {
            foreach ($d in @(Resolve-Path -Path (Join-Path $Root $it.Path) -ErrorAction SilentlyContinue | ForEach-Object { $_.ProviderPath })) {
                Get-ChildItem -LiteralPath $d -Recurse -Directory -Force -ErrorAction SilentlyContinue |
                    Sort-Object { $_.FullName.Length } -Descending |
                    Where-Object { -not (Get-ChildItem -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue) } |
                    ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force -ErrorAction SilentlyContinue }
            }
        }
    }
    Write-Host ''
    Write-Host ("삭제 {0}개, 확보 {1}" -f $n, (Format-Size $bytes)) -ForegroundColor Green
    if ($kept -gt 0) { Write-Host ("오늘 것 {0}개는 남김" -f $kept) -ForegroundColor Gray }
    if ($fail -gt 0) { Write-Host ("{0}개는 못 지움 (다른 프로그램이 쓰는 중이거나 권한 없음)" -f $fail) -ForegroundColor Red }
}

while ($true) {
    Write-Host ''
    Write-Host '  [1] 전부 삭제'
    Write-Host '  [2] 오늘(24시간 안) 로그·기록은 남기고 삭제   ← 버그 제보용 (캐시는 다 지움)'
    Write-Host '  [3] 번호 골라서 삭제 (예: 1,3,5-8)'
    Write-Host '  [4] 종료 (아무것도 안 지움)'
    $c = Read-Host '선택'
    if ($c -eq '1' -or $c -eq '2') {
        $keep = [datetime]::MaxValue
        if ($c -eq '2') { $keep = (Get-Date).AddHours(-24) }
        if ((Read-Host '정말 지울까요? [y/n]') -match '^[yY]') { Remove-Junk $found $keep; break }
    } elseif ($c -eq '3') {
        $sel = Read-Host '번호'
        $idx = New-Object System.Collections.ArrayList
        foreach ($part in ($sel -split '[,\s]+' | Where-Object { $_ })) {
            if ($part -match '^(\d+)-(\d+)$') { foreach ($k in [int]$Matches[1]..[int]$Matches[2]) { [void]$idx.Add($k) } }
            elseif ($part -match '^\d+$') { [void]$idx.Add([int]$part) }
        }
        $pick = @($idx | Sort-Object -Unique | Where-Object { $_ -ge 1 -and $_ -le $ordered.Count } | ForEach-Object { $ordered[$_ - 1] })
        if ($pick.Count -eq 0) { Write-Host '고른 번호가 없습니다.' -ForegroundColor Yellow; continue }
        Write-Host ''
        foreach ($p in $pick) { Write-Host ("  - {0} ({1}개, {2})" -f $p.Name, $p.Files.Count, (Format-Size $p.Size)) }
        $k2 = Read-Host '오늘 것은 남길까요? [y/n]'
        $keep = [datetime]::MaxValue
        if ($k2 -match '^[yY]') { $keep = (Get-Date).AddHours(-24) }
        if ((Read-Host '위 항목을 지울까요? [y/n]') -match '^[yY]') { Remove-Junk $pick $keep; break }
    } elseif ($c -eq '4') {
        Write-Host '아무것도 안 지우고 종료합니다.' -ForegroundColor Cyan
        break
    } else {
        Write-Host '1~4 중에서 고르세요.' -ForegroundColor Yellow
    }
}
Pause-Exit 0
