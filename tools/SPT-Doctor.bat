<# : SPT-Doctor
@echo off
chcp 65001 > nul
title SPT 진단기
set "DR_DIR=%~dp0"
set "DR_FILE=%~f0"
powershell -noProfile -executionPolicy bypass -command "[System.IO.File]::ReadAllText($env:DR_FILE, [System.Text.Encoding]::UTF8) | Invoke-Expression"
exit /b
#>

# ============================================================================
#  SPT 진단기 v1.3 (2026-10-12, v1.1 2026-12-05: SPT 판(4.x/5.0)이 다른 모드 검사, v1.2 2026-12-08: 5.0 구성·충돌 기록·IL2CPP 패치 검사,
#  v1.3 2026-12-23: 서버 로그는 마지막으로 켠 뒤만, 짝이 되는 서버 모드가 빠진 요청, 5.0에서 안 먹는 패치)
#
#  SPT 최상위 폴더(SPT_Runtime·BepInEx가 보이는 곳)에 넣고 더블클릭.
#  설치 실수와 로그 속 오류를 찾아 한국어로 풀어주고, 결과를 바탕화면
#  SPT_진단_<년월일_시분>.txt 로 남깁니다. 아무 파일도 고치거나 지우지 않습니다.
#
#  [문제] 이것 때문에 안 켜지거나 모드가 안 먹을 가능성이 큼
#  [주의] 당장 문제는 아닐 수 있지만 확인 권장
#  [정상] 검사 통과
#
#  로그 분석은 "게임을 한 번 켜서 문제를 재현한 직후"에 돌려야 정확합니다.
#  "범인 후보"는 오류 문장에 나온 이름을 모드 DLL 이름과 맞춰 본 추정입니다.
# ============================================================================

$ErrorActionPreference = 'Continue'
$Root = $env:DR_DIR
if (-not $Root) { $Root = (Get-Location).Path }
$Root = $Root.TrimEnd('\')
Set-Location -LiteralPath $Root

function Pause-Exit([int]$code) { Write-Host ''; Read-Host '종료하려면 엔터' | Out-Null; exit $code }
function Format-Size([double]$b) {
    if ($b -ge 1GB) { return ('{0:N1} GB' -f ($b / 1GB)) }
    if ($b -ge 1MB) { return ('{0:N1} MB' -f ($b / 1MB)) }
    return ('{0:N0} KB' -f [math]::Ceiling($b / 1KB))
}
function P([string]$rel) { return (Join-Path $Root $rel) }
function Has([string]$rel) { return (Test-Path -LiteralPath (P $rel)) }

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
if (-not ((Has 'BepInEx') -or (Has 'SPT_Runtime') -or (Has 'EscapeFromTarkov.exe'))) {
    Write-Host '여기는 SPT 폴더가 아닙니다 (BepInEx / SPT_Runtime / EscapeFromTarkov.exe 가 안 보임).' -ForegroundColor Red
    Write-Host 'SPT 최상위 폴더(예: E:\SPT 4.1)에 이 파일을 넣고 실행하세요.' -ForegroundColor Red
    Pause-Exit 1
}

# --- 결과 모음 ----------------------------------------------------------------
$results = New-Object System.Collections.ArrayList
function Add-Result([string]$level, [string]$area, [string]$title, [string[]]$detail, [string]$fix) {
    [void]$results.Add([PSCustomObject]@{ Level = $level; Area = $area; Title = $title; Detail = @($detail | Where-Object { $_ }); Fix = $fix })
}
function Bad($a, $t, $d, $f)  { Add-Result '문제' $a $t $d $f }
function Warn($a, $t, $d, $f) { Add-Result '주의' $a $t $d $f }
function Ok($a, $t)           { Add-Result '정상' $a $t @() '' }

Write-Host '===================================================='
Write-Host '  SPT 진단기 — 검사 중...'
Write-Host "  위치: $Root"
Write-Host '===================================================='

$serverMods = P 'SPT_Runtime\user\mods'
if (-not (Test-Path -LiteralPath $serverMods) -and (Has 'user\mods')) { $serverMods = P 'user\mods' }   # 구 구조
$plugins = P 'BepInEx\plugins'

# ============================================================================
# 1. 설치 위치
# ============================================================================
$A = '설치 위치'
$rootLow = $Root.ToLowerInvariant()
$locIssue = $false
if ($rootLow -match '\\program files') {
    Bad $A 'Program Files 안에 깔려 있음' @($Root) 'Windows 권한 때문에 로그·설정·프로필 저장이 막힐 수 있습니다. C:\Games\SPT 같은 곳으로 폴더째 옮기세요.'; $locIssue = $true
}
if ($rootLow -match '\\onedrive') {
    Warn $A 'OneDrive 폴더 안에 깔려 있음' @($Root) 'OneDrive 동기화가 파일을 잠그거나 "온라인 전용"으로 바꿔 모드·프로필이 깨질 수 있습니다. OneDrive 밖으로 옮기세요.'; $locIssue = $true
}
if ($rootLow -match '\\(desktop|downloads|바탕 화면|다운로드)(\\|$)') {
    Warn $A '바탕화면/다운로드 폴더 안에 깔려 있음' @($Root) '백신·정리 프로그램이 건드리기 쉬운 위치입니다. C:\Games\SPT 같은 곳을 권장합니다.'; $locIssue = $true
}
if ($rootLow -match 'battlestate games' -or (Has 'BsgLauncher.exe') -or (Has 'ConsistencyInfo')) {
    Bad $A '정식(라이브) EFT 폴더에 SPT를 깐 것으로 보임' @($Root) 'SPT는 정식 EFT를 복사한 별도 폴더에 깔아야 합니다. 정식 폴더에 깔면 정식 게임도 망가질 수 있습니다.'; $locIssue = $true
}
if ($Root -match '[^\x00-\x7F]') {
    Warn $A '경로에 한글/특수문자가 있음' @($Root) '대부분은 괜찮지만 일부 모드·도구가 이런 경로를 못 읽는 경우가 있습니다(확인된 문제 아님). 이상하면 영문 경로로 옮겨 보세요.'; $locIssue = $true
}
if (-not $locIssue) { Ok $A "설치 위치 ($Root)" }

try {
    $free = (Get-Item -LiteralPath $Root).PSDrive.Free
    if ($free -lt 2GB) { Bad $A "드라이브 남은 용량이 매우 적음 ($(Format-Size $free))" @() '용량이 모자라면 프로필 저장·캐시 생성이 실패합니다. 최소 10GB 이상 비우세요.' }
    elseif ($free -lt 10GB) { Warn $A "드라이브 남은 용량이 적음 ($(Format-Size $free))" @() '10GB 이상 여유를 권장합니다. SPT-JunkCleaner 로 캐시·로그를 지울 수 있습니다.' }
    else { Ok $A "드라이브 남은 용량 $(Format-Size $free)" }
} catch { }

# ============================================================================
# 2. 기본 구성 (게임 / BepInEx / 서버)
# ============================================================================
$A = '기본 구성'
# SPT 판 구분 (2026-12-05, 5.0 출시 대비): 5.0 = IL2CPP(GameAssembly.dll), 4.x = Mono(Managed\Assembly-CSharp.dll)
$sptVer = if (Has 'GameAssembly.dll') { '5.0' } elseif (Has 'EscapeFromTarkov_Data\Managed\Assembly-CSharp.dll') { '4.1' } else { '' }
if ($sptVer -eq '5.0') { Ok $A 'SPT 5.0 계열 설치본 (IL2CPP) — 모드도 5.0용이어야 함' }
elseif ($sptVer -eq '4.1') { Ok $A 'SPT 4.x 계열 설치본 (Mono) — 모드도 4.x용이어야 함' }
if (Has 'EscapeFromTarkov.exe') { Ok $A '게임 실행 파일 있음' }
else { Bad $A 'EscapeFromTarkov.exe 가 없음' @() '이 파일을 게임 폴더(EscapeFromTarkov.exe 가 있는 곳)에 넣었는지 확인하세요. 게임 파일이 빠졌다면 SPT 설치를 다시 해야 합니다.' }

$bepCore = @(Get-ChildItem -LiteralPath (P 'BepInEx\core') -Filter 'BepInEx*.dll' -ErrorAction SilentlyContinue)
$doorstop = (Has 'winhttp.dll') -and (Has 'doorstop_config.ini')
if ($bepCore.Count -gt 0 -and $doorstop) { Ok $A 'BepInEx 설치됨 (core + doorstop)' }
else {
    $miss = @()
    if ($bepCore.Count -eq 0) { $miss += 'BepInEx\core\BepInEx*.dll' }
    if (-not (Has 'winhttp.dll')) { $miss += 'winhttp.dll (게임 폴더)' }
    if (-not (Has 'doorstop_config.ini')) { $miss += 'doorstop_config.ini (게임 폴더)' }
    Bad $A 'BepInEx 가 빠졌거나 덜 깔림 — 클라 모드가 전부 안 켜짐' $miss '백신이 winhttp.dll 을 지웠을 수 있습니다(격리 목록 확인). SPT 설치를 다시 하거나 빠진 파일을 복구하세요.'
}
# SPT 5.0(IL2CPP) 전용 구성 (2026-12-08): BepInEx IL2CPP 로더·자체 .NET·게임 코드 변환본(interop)
if ($sptVer -eq '5.0') {
    $miss50 = @()
    if (-not (Has 'BepInEx\core\BepInEx.Unity.IL2CPP.dll')) { $miss50 += 'BepInEx\core\BepInEx.Unity.IL2CPP.dll' }
    if (-not (Has 'BepInEx\core\Il2CppInterop.Runtime.dll')) { $miss50 += 'BepInEx\core\Il2CppInterop.Runtime.dll' }
    if (-not (Has 'dotnet')) { $miss50 += 'dotnet 폴더 (게임 폴더)' }
    # (Managed\Assembly-CSharp.dll 은 라이브 게임 폴더에도 옛 파일로 남아 있어 4.x 잔재 판별에 못 씀 — 12-08 실제 5.0 폴더로 확인)
    if ($miss50.Count -gt 0) { Bad $A 'SPT 5.0 구성이 덜 깔림 — 클라 모드가 안 켜지거나 게임이 안 뜸' $miss50 'SPT 5.0은 새 폴더에 처음부터 까는 것을 권합니다(4.x 폴더 위에 덮어 깔지 말 것). 백신 격리 목록도 확인하세요.' }
    else { Ok $A 'SPT 5.0 구성 있음 (BepInEx IL2CPP + dotnet)' }
    $interop = @(Get-ChildItem -LiteralPath (P 'BepInEx\interop') -Filter '*.dll' -File -ErrorAction SilentlyContinue)
    if ($interop.Count -eq 0) { Warn $A 'BepInEx\interop 이 비어 있음 — 첫 실행이거나 지워짐' @() '처음 켤 때 게임 코드 변환에 몇 분 걸립니다(정상). 매번 몇 분씩 걸리면 백신이 BepInEx\interop 을 지우는지 확인하세요. 이 폴더는 지우지 마세요.' }
}
$dsIni = P 'doorstop_config.ini'
if (Test-Path -LiteralPath $dsIni) {
    $ds = Get-Content -LiteralPath $dsIni -Raw -ErrorAction SilentlyContinue
    if ($ds -match '(?im)^\s*enabled\s*=\s*false') { Bad $A 'doorstop 이 꺼져 있음 (enabled=false)' @('doorstop_config.ini') 'enabled=true 로 바꾸지 않으면 BepInEx(클라 모드)가 아예 안 켜집니다.' }
}

$serverExe = @(Get-ChildItem -LiteralPath $Root -Filter 'SPT.Server*.exe' -Recurse -Depth 2 -File -ErrorAction SilentlyContinue | Select-Object -First 1)
if ($serverExe.Count -gt 0) { Ok $A "SPT 서버 있음 ($($serverExe[0].FullName.Substring($Root.Length).TrimStart('\')))" }
else { Bad $A 'SPT 서버 실행 파일(SPT.Server.exe)을 못 찾음' @() 'SPT 설치가 덜 됐거나 다른 폴더에 있습니다. 백신 격리 목록도 확인하세요.' }

# 구 구조 함정: SPT_Runtime 이 있는데 바깥 user\mods 에 모드를 넣음
if ((Has 'SPT_Runtime') -and (Has 'user\mods')) {
    $outer = @(Get-ChildItem -LiteralPath (P 'user\mods') -Force -ErrorAction SilentlyContinue)
    if ($outer.Count -gt 0) {
        Bad '모드 배치' '서버 모드를 엉뚱한 user\mods 에 넣음' (@("게임폴더\user\mods 에 $($outer.Count)개: " + (($outer | Select-Object -First 8 -ExpandProperty Name) -join ', '))) 'SPT 4.1 서버 모드는 SPT_Runtime\user\mods 에 넣어야 합니다. 바깥 user\mods 는 읽히지 않습니다.'
    }
}

# ============================================================================
# 3. 모드 배치
# ============================================================================
$A = '모드 배치'
$placementIssue = $false

# 3-1. 폴더가 한 겹 더 들어간 경우
$nested = @()
foreach ($rel in @('BepInEx\BepInEx', 'BepInEx\plugins\BepInEx', 'BepInEx\plugins\plugins', 'SPT_Runtime\user\mods\user', 'SPT_Runtime\user\mods\SPT_Runtime', 'SPT_Runtime\user\mods\mods', 'BepInEx\plugins\SPT_Runtime', 'BepInEx\plugins\user')) {
    if (Has $rel) { $nested += $rel }
}
if (Test-Path -LiteralPath $serverMods) {
    foreach ($m in (Get-ChildItem -LiteralPath $serverMods -Directory -Force -ErrorAction SilentlyContinue)) {
        foreach ($inner in @('BepInEx', 'user', 'SPT_Runtime')) { if (Test-Path -LiteralPath (Join-Path $m.FullName $inner)) { $nested += "SPT_Runtime\user\mods\$($m.Name)\$inner" } }
        $top = @(Get-ChildItem -LiteralPath $m.FullName -Force -ErrorAction SilentlyContinue)
        $topFiles = @($top | Where-Object { -not $_.PSIsContainer -and $_.Extension -in @('.dll', '.json') })
        $topDirs = @($top | Where-Object { $_.PSIsContainer })
        if ($topFiles.Count -eq 0 -and $topDirs.Count -eq 1) {
            $sub = $topDirs[0]
            if (@(Get-ChildItem -LiteralPath $sub.FullName -Filter '*.dll' -File -ErrorAction SilentlyContinue).Count -gt 0) { $nested += "SPT_Runtime\user\mods\$($m.Name)\$($sub.Name)  (DLL이 한 단계 안쪽에 있음)" }
        }
    }
}
if ($nested.Count -gt 0) {
    Bad $A '압축을 풀 때 폴더가 한 겹 더 들어감' $nested '안쪽 폴더의 내용물을 한 단계 위로 꺼내세요. 예: BepInEx\plugins\BepInEx\plugins\X → BepInEx\plugins\X'; $placementIssue = $true
}

# 3-2. 압축 안 푼 파일
$archives = @()
foreach ($d in @($plugins, $serverMods)) {
    if (Test-Path -LiteralPath $d) {
        $archives += @(Get-ChildItem -LiteralPath $d -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in @('.zip', '.7z', '.rar') } | ForEach-Object { $_.FullName.Substring($Root.Length).TrimStart('\') })
    }
}
if ($archives.Count -gt 0) { Bad $A '압축 파일을 풀지 않고 그대로 넣음' $archives '압축 파일은 모드로 안 읽힙니다. 풀어서 안의 폴더를 넣고, 압축 파일은 지우세요.'; $placementIssue = $true }

# 3-3. 서버/클라 모드를 서로 반대 폴더에 넣음 (DLL이 참조하는 이름으로 판별)
function Get-DllRefs([System.IO.FileInfo]$f) {
    if ($f.Length -gt 30MB) { return '' }
    try { return [System.Text.Encoding]::GetEncoding(28591).GetString([System.IO.File]::ReadAllBytes($f.FullName)) } catch { return '' }
}
$wrong = @()
$pluginDlls = @()
if (Test-Path -LiteralPath $plugins) {
    $pluginDlls = @(Get-ChildItem -LiteralPath $plugins -Filter '*.dll' -Recurse -File -Force -ErrorAction SilentlyContinue)
    foreach ($f in $pluginDlls) {
        $s = Get-DllRefs $f
        # 서버 라이브러리 이름은 SPTarkov.Server.Core 말고 SPTushonka.Server.Core 로 빌드된 것도 있음 (Ali-babas)
        if ($s -match 'SPT[A-Za-z]*\.Server\.Core' -and -not $s.Contains('BepInEx')) { $wrong += "서버 모드가 클라 폴더에: $($f.FullName.Substring($Root.Length).TrimStart('\'))" }
    }
}
$serverDlls = @()
if (Test-Path -LiteralPath $serverMods) {
    $serverDlls = @(Get-ChildItem -LiteralPath $serverMods -Filter '*.dll' -Recurse -File -Force -ErrorAction SilentlyContinue)
    foreach ($f in $serverDlls) {
        $s = Get-DllRefs $f
        if ($s.Contains('BepInEx') -and $s.Contains('Assembly-CSharp') -and $s -notmatch 'SPT[A-Za-z]*\.Server') { $wrong += "클라 모드가 서버 폴더에: $($f.FullName.Substring($Root.Length).TrimStart('\'))" }
    }
}
if ($wrong.Count -gt 0) { Bad $A '서버/클라 모드 위치가 바뀜' $wrong '서버 모드 → SPT_Runtime\user\mods, 클라 모드(BepInEx 플러그인) → BepInEx\plugins. 모드 설명서의 폴더 구조를 다시 확인하세요.'; $placementIssue = $true }

# 3-4. 옛 SPT(3.x/4.0 이전) TypeScript 서버 모드
$tsMods = @()
if (Test-Path -LiteralPath $serverMods) {
    foreach ($m in (Get-ChildItem -LiteralPath $serverMods -Directory -Force -ErrorAction SilentlyContinue)) {
        $hasDll = @(Get-ChildItem -LiteralPath $m.FullName -Filter '*.dll' -Recurse -File -ErrorAction SilentlyContinue | Select-Object -First 1).Count -gt 0
        $hasTs = (Test-Path -LiteralPath (Join-Path $m.FullName 'src\mod.ts')) -or (Test-Path -LiteralPath (Join-Path $m.FullName 'src\mod.js'))
        $pkg = Join-Path $m.FullName 'package.json'
        if (-not $hasTs -and (Test-Path -LiteralPath $pkg)) {
            try { $j = Get-Content -LiteralPath $pkg -Raw -Encoding UTF8 | ConvertFrom-Json; if ("$($j.main)" -match '\.(js|ts)$') { $hasTs = $true } } catch { }
        }
        if ($hasTs -and -not $hasDll) { $tsMods += $m.Name }
    }
}
if ($tsMods.Count -gt 0) { Bad $A '옛 SPT용(TypeScript) 서버 모드 — SPT 4.x 에서는 안 읽힘' $tsMods 'SPT 4.x 서버는 C# DLL 모드만 읽습니다. 모드 페이지에서 4.x 버전을 받으세요.'; $placementIssue = $true }

# 3-5. 같은 DLL이 클라 폴더 두 곳 이상에
$dups = @($pluginDlls | Group-Object { $_.Name.ToLowerInvariant() } | Where-Object { $_.Count -gt 1 })
if ($dups.Count -gt 0) {
    $lines = @()
    foreach ($g in $dups) { $lines += "$($g.Group[0].Name): " + (($g.Group | ForEach-Object { $_.DirectoryName.Substring($Root.Length).TrimStart('\') }) -join '  |  ') }
    Warn $A '같은 이름의 DLL이 클라 폴더 여러 곳에 있음 (옛 버전이 남았을 수 있음)' $lines '같은 모드의 옛 버전 폴더라면 하나만 남기세요. 공용 라이브러리(여러 모드가 같이 씀)라면 그대로 둬도 되는 경우가 많습니다.'
}
# 3-6. SPT 판이 다른 모드 (2026-12-05 — 5.0용 모드를 4.x에, 4.x용 모드를 5.0에 넣는 실수)
#      클라: 참조 문자열 Il2CppInterop / BepInEx.Unity.IL2CPP / Il2Cppmscorlib = 5.0, spt-reflection 등 spt-* = 4.x
#      서버: 두 판 모두 SPTarkov.Server.Core 라 이름으로 못 가림 → 참조 버전(4.x / 5.x)으로
function Get-ServerCoreMajor([System.IO.FileInfo]$f) {
    try {
        $asm = [System.Reflection.Assembly]::ReflectionOnlyLoadFrom($f.FullName)
        foreach ($r in $asm.GetReferencedAssemblies()) { if ($r.Name -match '^SPT[A-Za-z]*\.Server\.Core$') { return $r.Version.Major } }
    } catch { }
    return 0
}
$verWrong = @()
if ($sptVer) {
    foreach ($f in $pluginDlls) {
        $rel = $f.FullName.Substring($Root.Length).TrimStart('\')
        if ($rel -match '^BepInEx\\plugins\\(spt|sptushonka)\\') { continue }
        $s = Get-DllRefs $f
        $is50 = $s -match 'Il2CppInterop|BepInEx\.Unity\.IL2CPP|Il2Cppmscorlib'
        $is41 = (-not $is50) -and ($s -match 'spt-(reflection|core|common|custom|singleplayer)')
        if ($sptVer -eq '4.1' -and $is50) { $verWrong += "5.0용 클라 모드: $rel" }
        if ($sptVer -eq '5.0' -and $is41) { $verWrong += "4.x용 클라 모드: $rel" }
    }
    foreach ($f in $serverDlls) {
        if ((Get-DllRefs $f) -notmatch 'SPT[A-Za-z]*\.Server\.Core') { continue }
        $maj = Get-ServerCoreMajor $f
        $rel = $f.FullName.Substring($Root.Length).TrimStart('\')
        if ($sptVer -eq '4.1' -and $maj -ge 5) { $verWrong += "5.0용 서버 모드: $rel" }
        if ($sptVer -eq '5.0' -and $maj -eq 4) { $verWrong += "4.x용 서버 모드: $rel" }
    }
}
if ($verWrong.Count -gt 0) {
    if ($sptVer -eq '4.1') { Bad $A 'SPT 5.0용 모드가 4.x 에 들어 있음 — 안 켜지거나 오류가 남' $verWrong '이 SPT는 4.x 입니다. 모드 페이지에서 SPT 4.x 용 판을 받으세요. 5.0용 모드는 4.x 에서 쓸 수 없습니다.' }
    else { Bad $A '옛 SPT 4.x 용 모드가 5.0 에 들어 있음 — 안 켜지거나 오류가 남' $verWrong 'SPT 5.0은 게임 구조(IL2CPP)가 바뀌어 4.x 용 모드를 쓸 수 없습니다. 모드 페이지에서 5.0용 판이 나왔는지 확인하세요.' }
    $placementIssue = $true
}
if (-not $placementIssue) { Ok $A '폴더 구조·압축·서버/클라 위치 이상 없음' }
Write-Host ("  클라 DLL {0}개, 서버 DLL {1}개 확인" -f $pluginDlls.Count, $serverDlls.Count) -ForegroundColor DarkGray

# ============================================================================
# 4. 실행 환경
# ============================================================================
$A = '실행 환경'
$procs = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match '^(EscapeFromTarkov|SPT\.Server|SPT\.Launcher)$' })
$serverRunning = @($procs | Where-Object { $_.ProcessName -eq 'SPT.Server' }).Count -gt 0
if ($procs.Count -gt 0) { Write-Host ("  실행 중: " + (($procs | Select-Object -ExpandProperty ProcessName -Unique) -join ', ')) -ForegroundColor DarkGray }

if (Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue) {
    $listen = @(Get-NetTCPConnection -LocalPort 6969 -State Listen -ErrorAction SilentlyContinue)
    if ($listen.Count -gt 0) {
        $owner = ''
        try { $owner = (Get-Process -Id $listen[0].OwningProcess -ErrorAction Stop).ProcessName } catch { }
        if ($owner -and $owner -notmatch '^SPT') { Bad $A "서버 포트 6969 를 다른 프로그램이 쓰는 중 ($owner)" @() "그 프로그램을 끄거나, 이미 켜져 있는 다른 SPT 서버 창을 닫으세요." }
        else { Ok $A 'SPT 서버가 포트 6969 에서 대기 중' }
    } elseif (-not $serverRunning) { Ok $A '포트 6969 비어 있음 (서버 꺼짐)' }
}

if (Get-Command Get-MpThreatDetection -ErrorAction SilentlyContinue) {
    try {
        $hits = @(Get-MpThreatDetection -ErrorAction Stop | Where-Object { ($_.Resources -join ' ') -like "*$Root*" })
        if ($hits.Count -gt 0) {
            $res = @($hits | ForEach-Object { $_.Resources } | Where-Object { $_ -like "*$Root*" } | Select-Object -Unique -First 10)
            Bad $A "Windows 보안(백신)이 SPT 폴더의 파일을 잡은 기록 $($hits.Count)건" $res 'Windows 보안 → 바이러스 및 위협 방지 → 보호 기록에서 복원하고, SPT 폴더를 제외 목록에 넣으세요. (모드 DLL이 오탐되는 일이 흔합니다)'
        } else { Ok $A 'Windows 보안 격리 기록 없음' }
    } catch { Write-Host '  (Windows 보안 기록은 관리자 권한이 있어야 볼 수 있어 건너뜀)' -ForegroundColor DarkGray }
}

# ============================================================================
# 5. 로그 분석
# ============================================================================
# 오류 문장 → 모드 이름 찾기용: DLL 이름 → 모드 폴더 이름
$generic = '^(Assembly-CSharp.*|UnityEngine.*|Unity\..*|mscorlib|System.*|Microsoft\..*|netstandard|0Harmony.*|Harmony.*|BepInEx.*|Mono\..*|Newtonsoft\..*|SPTarkov\..*|spt-.*|Comfort.*|Sirenix.*|Fika\.Core|DissonanceVoip|ItemComponent\.Types|bsg\..*|Cinemachine|DOTween.*|MonoMod.*)$'
$modIndex = @{}
function Add-Index($files, [string]$base, [string]$kind) {
    foreach ($f in $files) {
        if ($f.BaseName -match $generic) { continue }
        $rel = $f.FullName.Substring($base.Length).TrimStart('\', '/')
        $mod = ($rel -split '[\\/]')[0]
        $modIndex[$f.BaseName] = "$kind $mod"
    }
}
if ($pluginDlls.Count) { Add-Index $pluginDlls $plugins '[클라]' }
if ($serverDlls.Count) { Add-Index $serverDlls $serverMods '[서버]' }
$indexKeys = @($modIndex.Keys | Sort-Object Length -Descending)
function Find-Mod([string]$text) {
    foreach ($k in $indexKeys) {
        if ($k.Length -lt 3) { continue }
        if ($text -match ('(?<![A-Za-z0-9_])' + [regex]::Escape($k) + '(?![A-Za-z0-9_])')) { return $modIndex[$k] }
    }
    return ''
}

function Read-Shared([string]$path) {
    try {
        $fs = [System.IO.File]::Open($path, 'Open', 'Read', ([System.IO.FileShare]::ReadWrite -bor [System.IO.FileShare]::Delete))
        try { $sr = New-Object System.IO.StreamReader($fs, [System.Text.Encoding]::UTF8); return $sr.ReadToEnd() } finally { $fs.Dispose() }
    } catch { return $null }
}

# 같은 문제는 한 번만, 개수와 함께
function Add-Grouped([string]$level, [string]$area, [string]$title, $items, [string]$fix) {
    if (-not $items -or @($items).Count -eq 0) { return }
    $lines = @($items | Group-Object | Sort-Object Count -Descending | Select-Object -First 12 | ForEach-Object { if ($_.Count -gt 1) { "$($_.Name)   (×$($_.Count))" } else { $_.Name } })
    Add-Result $level $area $title $lines $fix
}

$A = '클라 로그 (LogOutput.log)'
$logPath = P 'BepInEx\LogOutput.log'
$log = $null
if (Test-Path -LiteralPath $logPath) { $log = Read-Shared $logPath }
if ($null -eq $log) {
    Warn $A 'LogOutput.log 이 없음' @() '게임을 한 번도 안 켰거나 BepInEx 가 안 켜진 것입니다. 게임을 켜서 문제를 재현한 뒤 다시 진단하세요. BepInEx 항목이 [문제]라면 그것부터 고치세요.'
} else {
    $lt = (Get-Item -LiteralPath $logPath).LastWriteTime
    Write-Host ("  LogOutput.log: {0:yyyy-MM-dd HH:mm} 기록, {1}" -f $lt, (Format-Size $log.Length)) -ForegroundColor DarkGray
    if (((Get-Date) - $lt).TotalDays -gt 3) { Warn $A ("로그가 오래됨 ({0:MM-dd HH:mm})" -f $lt) @() '최근 문제를 보려면 게임을 켜서 재현한 직후에 진단하세요.' }
    $lines = $log -split "`r?`n"

    $missingDep = @(); $incompat = @(); $skipped = @(); $loadErr = @(); $asmMissing = @(); $versionErr = @(); $harmony = @(); $badImg = @(); $inlined = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $l = $lines[$i]
        if ($l -match 'Could not load \[(.+?)\] because it has missing dependencies: (.+)$') { $missingDep += "$($Matches[1])  →  필요한 모드: $($Matches[2].Trim())" }
        elseif ($l -match 'Could not load \[(.+?)\] because it is incompatible with: (.+)$') { $incompat += "$($Matches[1])  ↔  $($Matches[2].Trim())" }
        elseif ($l -match 'Could not load \[(.+?)\] because (.+)$') { $loadErr += "$($Matches[1]): $($Matches[2].Trim())" }
        elseif ($l -match 'Skipping \[(.+?)\] because a newer version exists \((.+?)\)') { $skipped += "$($Matches[1])  (더 새 버전 $($Matches[2]) 이 따로 있음)" }
        elseif ($l -match 'Error loading \[(.+?)\]') { $loadErr += "$($Matches[1]) 불러오기 실패" }
        if ($l -match "Could not load (?:file or )?assembly '([^,']+)") {
            $who = Find-Mod (($lines[[math]::Max(0, $i - 3)..[math]::Min($lines.Count - 1, $i + 8)]) -join "`n")
            $asmMissing += ("없는 DLL: $($Matches[1])" + $(if ($who) { "   범인 후보: $who" } else { '' }))
        }
        if ($l -match '(MissingMethodException|MissingFieldException|TypeLoadException|EntryPointNotFoundException)\s*:\s*(.{0,160})') {
            $ctx = ($lines[$i..[math]::Min($lines.Count - 1, $i + 12)]) -join "`n"
            $who = Find-Mod $ctx
            $msg = $Matches[2] -replace "from assembly '([^,']+).*", "(어셈블리 `$1)"
            $versionErr += ("$($Matches[1]): $msg" + $(if ($who) { "   범인 후보: $who" } else { '' }))
        }
        if ($l -match 'BadImageFormatException') { $badImg += (Find-Mod (($lines[$i..[math]::Min($lines.Count - 1, $i + 6)]) -join "`n")) }
        if ($l -match '(?i)Patching exception in method (.+)$') {
            $who = Find-Mod (($lines[[math]::Max(0, $i - 2)..[math]::Min($lines.Count - 1, $i + 12)]) -join "`n")
            $harmony += ("패치 실패: $($Matches[1].Trim())" + $(if ($who) { "   범인 후보: $who" } else { '' }))
        }
        # SPT 5.0(IL2CPP): 게임이 그 함수를 직접 부르지 않아 걸어도 안 먹는 패치 (2026-12-23)
        if ($l -match '::(\w+)\(.*patched by ([\w.+`]+).*is a small method the game never calls') {
            $im = $Matches[1]; $ip = $Matches[2]; $who = Find-Mod $ip
            $inlined += ("$im ($ip)" + $(if ($who) { "   범인 후보: $who" } else { '' }))
        }
        # SPT 5.0(IL2CPP): 4.x 식 패치 인자(관리형 형식)를 쓴 모드 — 그 패치는 값이 깨지거나 안 걸림 (2026-12-08)
        if ($l -match '\]\s*([\w.+`]+)\.(\w+) takes (\w+) as (.+?) \(not an il2cpp type\)') {
            $pt = $Matches[1]; $pm = $Matches[2]; $pa = $Matches[3]
            $who = Find-Mod $pt
            $harmony += ("5.0에 안 맞는 패치: $pt.$pm ($pa)" + $(if ($who) { "   범인 후보: $who" } else { '' }))
        }
    }
    Add-Grouped '문제' $A '필요한 모드(의존 모드)가 없어서 안 켜진 모드' $missingDep '오른쪽에 적힌 모드를 설치하세요(모드 페이지의 Requirements/의존성). 이름은 모드의 고유 ID라 폴더 이름과 다를 수 있습니다.'
    Add-Grouped '문제' $A '서로 같이 못 쓰는 모드' $incompat '둘 중 하나만 남기세요.'
    Add-Grouped '문제' $A '불러오지 못한 모드' $loadErr '모드 버전이 SPT/BepInEx 버전과 맞는지 확인하세요.'
    Add-Grouped '주의' $A '같은 모드가 두 번 깔림 (옛 버전은 무시됨)' $skipped '옛 버전 폴더/DLL을 지우세요.'
    Add-Grouped '문제' $A '모드가 찾는 DLL이 없음' $asmMissing '그 모드가 요구하는 다른 모드/라이브러리가 빠졌거나, 압축을 풀 때 DLL 일부를 빠뜨렸습니다.'
    Add-Grouped '문제' $A '버전이 안 맞는 모드 (다른 SPT/EFT 버전용일 가능성 큼)' $versionErr '범인 후보 모드를 지금 SPT 버전용으로 다시 받으세요. 후보가 비어 있으면 SPT-ModToggle 로 반씩 꺼보며 찾으세요.'
    Add-Grouped '문제' $A '망가진 DLL (BadImageFormat)' ($badImg | ForEach-Object { if ($_) { $_ } else { '(모드 이름 못 찾음)' } }) '다운로드가 깨졌거나 32/64비트가 다른 파일입니다. 다시 받으세요.'
    Add-Grouped '문제' $A 'Harmony 패치 실패 (모드가 게임 코드를 못 고침)' $harmony '그 모드가 지금 SPT 버전용이 아니거나, 같은 곳을 고치는 다른 모드와 충돌입니다.'

    Add-Grouped '주의' $A '5.0에서 효과가 없을 수 있는 패치' $inlined '게임이 이 함수를 직접 부르지 않아 모드의 그 기능만 조용히 안 될 수 있습니다. 게임이 꺼지는 원인은 아닙니다. 그 기능이 안 되면 모드 제작자에게 이 줄을 보내세요.'

    if ($log -notmatch 'Chainloader startup complete') {
        Bad $A 'BepInEx 가 모드 불러오기를 끝내지 못함 (Chainloader startup complete 없음)' @() '게임이 모드를 읽다가 멈췄거나 꺼졌습니다. 로그 마지막 부분의 오류가 원인일 가능성이 큽니다 — SPT-LogPack 으로 묶어서 보내주세요.'
    } elseif (($missingDep.Count + $incompat.Count + $loadErr.Count + $asmMissing.Count + $versionErr.Count + $harmony.Count + $badImg.Count) -eq 0) {
        $pc = ([regex]::Matches($log, 'Loading \[')).Count
        Ok $A "모드 불러오기 오류 없음 (플러그인 $pc 개 로드)"
    }

    # 많이 반복된 예외 Top 5 (레이드 중 오류)
    $exc = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\[(Error|Fatal)\s*:\s*([^\]]+)\]\s*(.{0,140})') {
            $src = $Matches[2].Trim(); $msg = $Matches[3].Trim()
            if ($msg -match 'because it has missing dependencies|is incompatible with|Error loading') { continue }
            $who = ''
            if ($src -notmatch '^(Unity Log|BepInEx|Console)$') { $who = Find-Mod $src; if (-not $who) { $who = $src } }
            if (-not $who) { $who = Find-Mod (($lines[$i..[math]::Min($lines.Count - 1, $i + 10)]) -join "`n") }
            $exc += ("$msg" + $(if ($who) { "   ← $who" } else { '' }))
        }
    }
    if ($exc.Count -gt 0) { Add-Grouped '주의' $A "자주 난 오류 (전체 $($exc.Count)줄 중 상위)" $exc '수십~수백 번 반복된 오류가 렉·멈춤의 원인인 경우가 많습니다. ← 뒤가 오류를 낸 모드(추정)입니다.' }
}

# SPT 5.0 충돌 기록 (2026-12-08): 게임이 갑자기 꺼지면 게임 폴더에 tushonka.fault.<번호>.log 가 남음(내용 있는 것만 충돌)
if ($sptVer -eq '5.0') {
    $faults = @(Get-ChildItem -LiteralPath $Root -Filter 'tushonka.fault.*.log' -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Length -gt 0 -and ((Get-Date) - $_.LastWriteTime).TotalDays -le 3 } | Sort-Object LastWriteTime -Descending)
    if ($faults.Count -gt 0) {
        $fl = @()
        foreach ($f in ($faults | Select-Object -First 3)) {
            $first = (Get-Content -LiteralPath $f.FullName -TotalCount 1 -ErrorAction SilentlyContinue)
            $fl += ("{0:MM-dd HH:mm}  {1}  {2}" -f $f.LastWriteTime, $f.Name, $first)
        }
        Bad '클라 로그 (LogOutput.log)' "최근 3일 게임 충돌 기록 $($faults.Count)건 (SPT 5.0)" $fl '게임이 오류 창 없이 꺼진 기록입니다. 충돌 직전 LogOutput.log 의 마지막 모드 이름이 단서입니다. 새로 넣은 클라 모드부터 SPT-ModToggle 로 꺼 보고, SPT-LogPack 으로 묶어서(충돌 기록도 같이 담김) 모드 제작자에게 보내세요.'
    }
}

$A = '서버 로그'
$srvLog = @()
foreach ($d in @((P 'SPT_Runtime\user\logs'), (P 'user\logs'))) {
    if (Test-Path -LiteralPath $d) { $srvLog += @(Get-ChildItem -LiteralPath $d -Recurse -File -Include '*.log', '*.txt' -ErrorAction SilentlyContinue) }
}
$srvLog = @($srvLog | Sort-Object LastWriteTime -Descending | Select-Object -First 1)
if ($srvLog.Count -eq 0) {
    Warn $A '서버 로그가 없음' @() '서버를 한 번도 안 켰거나 로그 폴더가 다른 곳입니다.'
} else {
    $st = Read-Shared $srvLog[0].FullName
    Write-Host ("  서버 로그: {0} ({1:yyyy-MM-dd HH:mm})" -f $srvLog[0].Name, $srvLog[0].LastWriteTime) -ForegroundColor DarkGray
    $sl = @($st -split "`r?`n")
    # 로그 파일은 하루에 하나라 서버를 여러 번 켜면 옛 오류가 섞인다 → 마지막으로 켠 뒤만 본다 (2026-12-23)
    $lastStart = 0
    for ($i = $sl.Count - 1; $i -ge 0; $i--) { if ($sl[$i] -match 'ModValidator\] ModLoader: ') { $lastStart = $i; break } }
    if ($lastStart -gt 0) { $sl = @($sl[$lastStart..($sl.Count - 1)]) }
    $di = @(); $port = @(); $depErr = @(); $errs = @(); $noRoute = @()
    foreach ($l in $sl) {
        if ($l -match "Unable to resolve service for type '([^']+)'") { $di += ("$($Matches[1])" + $(if ($w = Find-Mod $Matches[1]) { "   범인 후보: $w" } else { '' })) }
        elseif ($l -match '(?i)(address already in use|EADDRINUSE|failed to bind|only one usage of each socket)') { $port += $l.Trim() }
        elseif ($l -match '(?i)(depend|requires|incompatible|not compatible|version range|SemVer)' -and $l -match '(?i)(error|fail|warn|disabled|cannot|could not|missing)') { $depErr += ($l.Trim() -replace '^\d{4}-\d\d-\d\d[ T][\d:.]+\s+', '') }
        elseif ($l -match 'SptLoggerMiddleware\] \[[^\]]+\]\[(/[^\]]+)\]\s*$') { if ($Matches[1] -ne '/launcher/ping') { $noRoute += $Matches[1] } }   # 5.0 런처 ping 미처리 줄은 잡음(12-08)
        elseif ($l -match "(?i)not an error") { }
        elseif ($l -match '(?i)\b(error|exception|fatal)\b' -and $l -notmatch '(?i)\b0 errors?\b') {
            $t = ($l.Trim() -replace '^\S+\s+\S+\s+', '')     # 앞쪽 날짜·시각 떼기
            if ($t.Length -gt 160) { $t = $t.Substring(0, 160) + '…' }
            $w = Find-Mod $l; if ($w) { $t += "   ← $w" }
            $errs += $t
        }
    }
    Add-Grouped '문제' $A '서버 모드 연결 실패 (Unable to resolve service) — 서버 모드 전체가 꺼질 수 있음' $di '맨 위 한 줄이 진짜 원인이고 나머지는 연쇄로 따라 나온 것인 경우가 많습니다. 범인 후보 모드를 빼고 서버를 켜보세요.'
    Add-Grouped '문제' $A '포트 충돌 — 서버가 이미 켜져 있거나 다른 프로그램이 6969 사용' $port '서버 창이 두 개 켜져 있지 않은지 확인하세요.'
    Add-Grouped '문제' $A '모드 의존성/버전 범위 문제 (하나라도 실패하면 서버 모드 전체가 꺼질 수 있음)' $depErr '줄에 나온 모드를 지금 SPT 버전용으로 맞추거나, 요구하는 모드 버전을 설치하세요.'
    Add-Grouped '주의' $A '서버가 모르는 요청 — 클라 모드의 짝(서버 모드)이 빠졌을 수 있음' $noRoute '모드 하나가 클라(BepInEx\plugins)와 서버(SPT_Runtime\user\mods) 두 부분으로 된 경우가 많습니다. 모드를 다시 받아 두 폴더를 모두 넣으세요. 주소의 첫 낱말이 모드 이름의 단서입니다.'
    Add-Grouped '주의' $A '서버 오류 줄' $errs '← 뒤가 오류를 낸 모드(추정)입니다.'
    if (($di.Count + $port.Count + $depErr.Count + $errs.Count + $noRoute.Count) -eq 0) { Ok $A '서버 로그 오류 없음' }
}

# ============================================================================
# 출력
# ============================================================================
$order = @{ '문제' = 0; '주의' = 1; '정상' = 2 }
$sorted = @($results | Sort-Object @{ e = { $order[$_.Level] } }, Area)
$nBad = @($results | Where-Object { $_.Level -eq '문제' }).Count
$nWarn = @($results | Where-Object { $_.Level -eq '주의' }).Count

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("SPT 진단 결과  —  $(Get-Date -Format 'yyyy-MM-dd HH:mm')")
[void]$sb.AppendLine("위치: $Root")
[void]$sb.AppendLine("문제 $nBad 건 / 주의 $nWarn 건")
[void]$sb.AppendLine('범인 후보는 오류 문장의 이름을 모드 DLL 이름과 맞춘 추정입니다.')
[void]$sb.AppendLine('')

Write-Host ''
Write-Host '===================================================='
Write-Host ("  결과: 문제 {0}건 / 주의 {1}건" -f $nBad, $nWarn) -ForegroundColor $(if ($nBad) { 'Red' } elseif ($nWarn) { 'Yellow' } else { 'Green' })
Write-Host '===================================================='
foreach ($r in $sorted) {
    $color = @{ '문제' = 'Red'; '주의' = 'Yellow'; '정상' = 'Green' }[$r.Level]
    $head = "[$($r.Level)] ($($r.Area)) $($r.Title)"
    Write-Host ''
    Write-Host $head -ForegroundColor $color
    [void]$sb.AppendLine($head)
    foreach ($d in $r.Detail) { Write-Host "    $d" -ForegroundColor Gray; [void]$sb.AppendLine("    $d") }
    if ($r.Fix) { Write-Host "    → $($r.Fix)" -ForegroundColor Cyan; [void]$sb.AppendLine("    → $($r.Fix)") }
    if ($r.Level -ne '정상') { [void]$sb.AppendLine('') }
}

$desk = [Environment]::GetFolderPath('Desktop')
if (-not $desk -or -not (Test-Path -LiteralPath $desk)) { $desk = $Root }
$out = Join-Path $desk ("SPT_진단_{0}.txt" -f (Get-Date -Format 'yyyyMMdd_HHmm'))
$text = $sb.ToString()
if ($env:USERPROFILE) { $text = $text.Replace($env:USERPROFILE, '%USERPROFILE%') }
[System.IO.File]::WriteAllText($out, $text, (New-Object System.Text.UTF8Encoding $true))

Write-Host ''
Write-Host '===================================================='
Write-Host "  저장: $out" -ForegroundColor Green
Write-Host '===================================================='
$here = Split-Path -Parent $env:DR_FILE
$lp = Join-Path $here 'SPT-LogPack.bat'
$mt = Join-Path $here 'SPT-ModToggle.bat'
Write-Host ''
if (Test-Path -LiteralPath $lp) { Write-Host '  [1] 로그 묶음 만들기 (SPT-LogPack) — 이 진단 결과도 같이 들어갑니다' }
if (Test-Path -LiteralPath $mt) { Write-Host '  [2] 모드 켜고 끄기 (SPT-ModToggle) — 범인 모드 찾기' }
Write-Host '  [엔터] 종료'
$c = Read-Host '선택'
if ($c -eq '1' -and (Test-Path -LiteralPath $lp)) { Start-Process -FilePath $lp -WorkingDirectory $here }
elseif ($c -eq '2' -and (Test-Path -LiteralPath $mt)) { Start-Process -FilePath $mt -WorkingDirectory $here }
exit 0
