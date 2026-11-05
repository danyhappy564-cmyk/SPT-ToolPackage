<# : SPT-ItemTweaker
@echo off
chcp 65001 > nul
title SPT 아이템 조정기
set "TWEAKER_DIR=%~dp0"
set "TWEAKER_FILE=%~f0"
powershell -noProfile -executionPolicy bypass -command "[System.IO.File]::ReadAllText($env:TWEAKER_FILE, [System.Text.Encoding]::UTF8) | Invoke-Expression"
exit /b
#>

# ============================================================================
#  SPT 아이템 조정기 - 무게 0 / 플리마켓 밴 해제 / 페널티 중화 / 방탄+리그 혼합
#                      / 트레이더 로열티 완화 / 의상 퀘스트락 해제
#
#  SPT 설치 폴더(SPT_Runtime 폴더 또는 user 폴더가 보이는 곳)에 넣고
#  더블클릭하면 됩니다. 그 폴더의 user\mods 를 읽어서 모드 목록을 띄웁니다.
#  다른 곳에 두면 실행하지 않고 안내만 띄웁니다.
#
#  v10 (2026-10-12) 배포용 수정
#   - [변경] 경로 자동 추측 제거. 예전엔 위로 올라가며 찾거나 E:\SPT 4.1 같은
#     특정 PC 경로를 추측했는데, 다른 사람 PC에서 엉뚱한 SPT 폴더(예: 예전
#     버전 설치본)를 건드릴 수 있었다. 이제 "배치 파일이 있는 폴더"만 본다.
#
#  v2 추가/수정 사항 (ISB-Aishi 대응 과정에서 발견한 문제들)
#   - [버그 수정] 무게/페널티 필드가 "overrideProperties" 블록 밖에 떨어져
#     있는 아이템(주로 다중 아이템 파일의 하위 파츠 - 예: 리그에 딸린
#     소프트 아머 인서트)은 예전 방식(전체 텍스트 정규식)으로는 숫자를
#     0으로 바꿔도 서버 로더가 그 위치를 안 읽어서 실제로는 적용이 안 됐다.
#     이제 아이템 블록 단위로 overrideProperties 안쪽인지 검사해서, 밖에
#     있으면 그 자리에서 떼어내 overrideProperties 안으로 옮긴 다음 값을
#     바꾼다. (ISB-Aishi 실사례: aishi_rig_bd02_ferro_enhanced.json 등)
#   - [신규] 트레이더 로열티 완화: "loyaltyLevels" 배열이 있는 트레이더
#     base.json 을 찾아서, 필요 레벨(minLevel)을 1/2/3/4 순서로, 필요 거래
#     금액(minSalesSum)을 전부 0으로 맞춘다. (평판 요구치 minStanding 은 안
#     건드림)
#   - [신규] 의상 퀘스트 잠금 해제: 커스텀 트레이더 의상(상/하의) 설정의
#     "questRequirements" 배열을 전부 비워서, 관련 퀘스트를 안 깨도 구매만
#     가능하면 바로 입을 수 있게 한다.
#   - [신규] 백업 복원: 이 스크립트가 만든 백업 스냅샷 중 하나를 골라
#     그대로 되돌릴 수 있다 (메인 메뉴 [2]).
#
#  v3 수정 사항 (실사용 중 드러난 문제들)
#   - [버그 수정] "결과가 올바른 json 이 아니다"라는 오진. PowerShell 의
#     ConvertFrom-Json 은 같은 객체에 대소문자만 다른 키가 있으면
#     (staticLootContainers / StaticLootContainers, ExplDelay / explDelay)
#     **문법상 멀쩡한 json 인데도** 예외를 던진다. 그래서 멀쩡한 수정까지
#     되돌려 버렸다. 이제 원본도 같이 검사해서, 원본조차 PowerShell 로 못
#     읽는 파일이면 괄호 균형 검사로 대신 판정한다.
#   - [신규] .jsonc(주석 있는 json) 파일도 대상에 포함. 검증할 때만 주석과
#     후행 쉼표를 걷어낸 사본을 쓰고, 저장하는 파일의 주석은 그대로 둔다.
#     (예: WTT-CAG 의 db\CustomItems\*.jsonc)
#   - [버그 수정] 필드 이름을 대소문자 구분 없이 찾는다. 모드마다 표기가
#     달라서(ISB-Aishi "MousePenalty" vs WTT-CAG "mousePenalty") 한쪽만
#     잡히던 문제. 값을 바꿔 쓸 때는 원본 파일의 키 철자를 그대로 유지한다.
#   - [신규] 페널티 필드에 weaponErgonomicPenalty 추가 (리그/방탄 계열).
#   - [신규] "바꿀 게 없던 파일" 개수를 마지막에 표시. 이미 적용된 파일이
#     조용히 넘어가는 걸 보고 "안 읽었나?" 오해하던 부분.
#
#  v4 수정 사항 (실사고 대응)
#   - [제거] 스택 배율 기능을 통째로 뺐다. 배율이 "현재 값 x 배수"라서 같은
#     파일에 두 번 돌리면 10배 -> 100배 -> 1000배로 누적됐고, 실제로
#     StackMaxSize 10000 까지 올라가서 게임이
#     "has too large stack count" 로 아이템을 거부했다. 애초에 설계가
#     잘못된 기능이라 되살리지 않는다.
#   - [⚠️ 중대 버그 수정] 제외목록(블랙리스트)이 조용히 안 먹던 문제.
#     기본 시드에 'Manimal-Lighthouse'(하이픈 있음)라고 적어뒀는데 실제
#     폴더명은 'ManimalLighthouse'(하이픈 없음)여서 매칭이 안 됐고, 그 결과
#     맵 백포트 모드의 db 파일이 수정돼 서버가 아예 안 켜지는 사고가 났다.
#     이제 (1) 비교할 때 양쪽의 하이픈/언더바/공백을 지우고 맞춰보고,
#     (2) 기본 시드에 실제 폴더명들을 넣고,
#     (3) [0] 일괄 적용에서도 제외 대상 모드는 아예 목록에서 빼고,
#     (4) 제외된 모드를 실행 전에 눈에 띄게 다시 보여준다.
#
#  v5 추가 (안전장치)
#   - [신규] 미리보기(dry-run) 모드. 기본값이 "미리보기 먼저"다. 파일을
#     하나도 안 건드린 채 "무엇이 몇 개 바뀔지"를 먼저 보여주고, 확인을
#     받은 뒤에야 실제로 적용한다. 미리보기와 실제 적용이 완전히 같은
#     코드(Invoke-TweakPass)를 쓰기 때문에 미리 본 숫자와 결과가 어긋나지
#     않는다.
#   - [신규] 백업 복원에 [0] "맨 처음 원본으로 전부 되돌리기" 추가.
#     실행할 때마다 스냅샷이 쌓이는데 최신 것을 복원하면 "마지막 실행
#     직전"으로만 돌아간다(= 이미 한 번 수정된 상태). [0]은 파일마다 가장
#     오래된 스냅샷을 찾아 진짜 원본으로 되돌린다.
#
#  v9 수정 사항 (2026-10-09, 실제 모드 1,870개 파일 사본으로 전수 검증하며 찾은 것)
#   - [⚠️ 중대 버그 수정] 아이템이 1개뿐인 파일(ISB-Aishi, SalcosArmory 등 대부분)이
#     무게/페널티/플리 처리에서 통째로 빠지던 문제. PowerShell 이 원소 1개짜리
#     목록을 풀어버리고, Windows PowerShell 5.1 에서는 그 .Count 가 비어 있어서
#     "블록 0개"로 판정됐다. 검증 결과 처리 파일 27개 -> 278개.
#   - [⚠️ 중대 버그 수정] 백업 복원 [0] 이 그 사이 업데이트된 모드 파일을 옛
#     원본으로 덮어쓰던 문제 (예: 9/19 백업이 10/5 업데이트된 WTT-ContentBackport
#     파일을 덮음). 이제 "지금 파일 = 그 백업에 이 도구가 바꾸는 값만 달라진 것"
#     일 때만 되돌리고, 그 밖의 차이가 있으면(=모드가 업데이트됨) 건너뛰고 알려준다.
#   - [버그 수정] 플리 해제에서 "가격을 만들 수 없어 제외"라고 표시한 아이템도
#     판매 가능 플래그는 이미 바뀌어 저장되던 문제 -> 제외하면 그 아이템은 손대지 않는다.
#     퀘스트 아이템(QuestItem: true, CustomQuestItems 폴더)도 플리 해제 대상에서 뺀다.
#   - [버그 수정] 핸드북 가격이 소수(123.5)면 플리 가격 삽입 위치가 어긋나 파일이
#     깨지던 문제, 비어 있는 overrideProperties({}) 에 옮겨 넣으면 "{," 가 되던 문제,
#     LF 줄바꿈 파일에 CRLF 를 섞어 넣던 문제.
#   - [버그 수정] 로열티 완화 결과의 "트레이더 N개"가 실제로는 단계 수를 세던 문제.
#   - [안전] 의상 퀘스트락 해제는 의상 설정 파일("suiteId" 가 있는 파일)에만 적용.
#   - [안전] 주석 안에 괄호/따옴표가 있는 .jsonc 는 구조 파악이 틀릴 수 있어 건너뛴다.
#   - [안전] 맵 모드(Manimal*, LennoxP90 맵 계열)는 제외목록 파일 내용과 상관없이 항상 제외.
#   - 배치 경로에 작은따옴표(')가 있어도 실행되게 함.
#
#  구 스크립트에서 고친 것
#   1) ConvertFrom-Json | ConvertTo-Json 왕복 제거
#      -> 들여쓰기가 뭉개지던 문제 해결. 바꾸는 값 외에는 1바이트도 안 건드림
#   2) Set-Content -Encoding UTF8 이 UTF-8 BOM 을 심던 문제 제거 (기존 BOM 도 떼어냄)
#   3) -Recurse 누락으로 하위 폴더를 못 읽던 문제 해결
#   4) registerInFleaPrices 만 켜고 fleaPriceRoubles 를 안 채워서 WTT 가
#      "Nullable object must have a value" 로 터지던 문제 해결
#   5) 매니페스트 검증이 붙은 맵 백포트 모드를 건드려 서버가 죽던 문제
#      -> 폴더 블랙리스트 추가
#   6) .bak 이 원본 옆에 쌓이던 문제 -> 백업 폴더를 따로 만들어 거기 보관
# ============================================================================

$ErrorActionPreference = 'Stop'
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$FleaMultiplier = 1.5

# 배치 파일이 자기 폴더를 TWEAKER_DIR 로 넘겨준다.
# Invoke-Expression 으로 실행되면 $PSScriptRoot 도 $MyInvocation 도 경로를 못 주기 때문.
$ScriptDir = $env:TWEAKER_DIR
if (-not $ScriptDir) { $ScriptDir = $PSScriptRoot }
if (-not $ScriptDir) { $ScriptDir = (Get-Location).Path }
$ScriptDir = $ScriptDir.TrimEnd('\')

function Write-Head($t) {
    Write-Host ""
    Write-Host "====================================================" -ForegroundColor DarkCyan
    Write-Host "  $t" -ForegroundColor Cyan
    Write-Host "====================================================" -ForegroundColor DarkCyan
}

# ---------------------------------------------------------------------------
# SPT 설치 폴더 확인 (v10)
#  배치 파일이 놓인 폴더 자체가 SPT 설치 폴더여야 한다.
#  위로 올라가며 찾거나 특정 드라이브 경로를 추측하지 않는다 - 여러 사람이 쓰는
#  배포본이라, 엉뚱한 SPT 설치본을 건드리는 일을 막기 위함.
# ---------------------------------------------------------------------------
function Test-ModsPath([string]$base) {
    # 존재하지 않는 드라이브를 Join-Path 하면 예외가 나므로 문자열로 이어붙이고 감싼다
    foreach ($sub in @('SPT_Runtime\user\mods', 'user\mods')) {
        $try = $base.TrimEnd('\') + '\' + $sub
        try { if (Test-Path -LiteralPath $try) { return $try } } catch { }
    }
    return $null
}

$ModsDir = Test-ModsPath $ScriptDir
if (-not $ModsDir) {
    Write-Head 'SPT 폴더에서 실행해 주세요'
    Write-Host " 이 배치 파일은 SPT 설치 폴더 안에 넣어야 작동합니다." -ForegroundColor Yellow
    Write-Host ""
    Write-Host " 지금 위치 : $ScriptDir" -ForegroundColor Red
    Write-Host "  -> 여기엔 SPT_Runtime\user\mods (또는 user\mods) 폴더가 없습니다."
    Write-Host ""
    Write-Host " 넣을 곳   : SPT_Runtime 폴더(또는 user 폴더)와 BepInEx 폴더가"
    Write-Host "             함께 보이는 SPT 최상위 폴더"
    Write-Host "             예) D:\SPT\SPT-ItemTweaker.bat" -ForegroundColor DarkGray
    Write-Host ""
    Read-Host ' 엔터를 누르면 종료합니다'
    exit
}

# SPT 최상위 = user\mods 에서 두세 단계 위
$SptRoot = Split-Path -Parent (Split-Path -Parent $ModsDir)
if ((Split-Path -Leaf $SptRoot) -eq 'SPT_Runtime') { $SptRoot = Split-Path -Parent $SptRoot }

$BackupRoot    = Join-Path $SptRoot '_ItemTweaker_Backup'
$BackupDir     = Join-Path $BackupRoot (Get-Date -Format 'yyyyMMdd-HHmmss')
$BlacklistPath = Join-Path $SptRoot 'ItemTweaker_제외목록.txt'

# ---------------------------------------------------------------------------
# 블랙리스트. 여기 적힌 이름이 경로에 들어있으면 통째로 건너뛴다.
# 맵 백포트 모드는 자기 파일 해시를 검사해서, 한 글자만 바뀌어도 서버가 안 켜진다.
# ---------------------------------------------------------------------------
if (-not (Test-Path $BlacklistPath)) {
    $seed = @(
        '# 여기 적은 이름이 경로에 포함된 폴더는 전부 건너뜁니다.',
        '# 한 줄에 하나씩, # 로 시작하면 주석입니다.',
        '#',
        '# 맵 백포트 모드는 자기 파일 해시를 검사합니다.',
        '# 파일을 한 글자라도 고치면 서버가 안 켜지니 아래 줄들은 빼지 마세요.',
        '# (하이픈/언더바/공백 차이는 무시하고 비교하므로 표기가 조금 달라도 걸립니다)',
        'ManimalLighthouse',
        'ManimalInterchange',
        'ManimalIcebreaker',
        'ManimalLabsBoiler',
        'LennoxP90-InterchangeRework',
        'LennoxP90-MapVariants',
        'LennoxP90-COTI'
    )
    [System.IO.File]::WriteAllLines($BlacklistPath, $seed, $Utf8NoBom)
}

$Blacklist = @()
foreach ($line in [System.IO.File]::ReadAllLines($BlacklistPath, $Utf8NoBom)) {
    $t = $line.Trim()
    if ($t -and -not $t.StartsWith('#')) { $Blacklist += $t }
}
# 제외목록 파일은 처음 한 번만 만들어지므로, 그 뒤에 기본값을 늘려도 예전 파일엔
# 안 들어간다(실제 사용자 파일엔 Manimal 3개만 있었음). 맵 모드는 파일 내용과
# 상관없이 항상 제외한다 - 해시 검사로 서버가 안 켜지는 사고 방지(v9).
foreach ($must in @('ManimalLighthouse', 'ManimalInterchange', 'ManimalIcebreaker', 'ManimalLabsBoiler',
                    'LennoxP90-InterchangeRework', 'LennoxP90-MapVariants', 'LennoxP90-FactoryClassic')) {
    if ($Blacklist -notcontains $must) { $Blacklist += $must }
}
# 표기 차이(하이픈/언더바/공백)로 제외가 조용히 실패하면 맵 백포트 모드의
# 파일이 수정돼 서버가 아예 안 켜진다(실사고 있었음: 목록엔 'Manimal-Lighthouse'
# 라고 적혀 있었는데 실제 폴더명은 'ManimalLighthouse' 라서 안 걸렸다).
# 그래서 양쪽 다 하이픈/언더바/공백을 지우고 비교한다.
function Get-CompareKey([string]$s) {
    return ($s -replace '[-_\s]', '').ToLowerInvariant()
}
function Test-Blacklisted($p) {
    $pk = Get-CompareKey $p
    foreach ($b in $Blacklist) {
        $bk = Get-CompareKey $b
        if ($bk -and $pk.Contains($bk)) { return $true }
    }
    return $false
}

# ---------------------------------------------------------------------------
# 최상위 { "아이템ID": { ... } } 를 블록 단위로 쪼갠다.
# 문자열 안의 중괄호와 역슬래시 이스케이프까지 인식하므로 정규식보다 안전하다.
# ---------------------------------------------------------------------------
# 공백류 판정용. PowerShell 의 -contains 는 배열 연산자라 문자열 좌변에서는
# 항상 false 가 나온다. 반드시 문자 배열이나 .Contains() 를 써야 한다.
$Ws      = [char[]]" `t`r`n"
$WsComma = [char[]]" `t`r`n,"

function Split-TopLevelItems([string]$text) {
    $result = New-Object System.Collections.ArrayList
    $n = $text.Length; $i = 0
    while ($i -lt $n -and $text[$i] -ne '{') { $i++ }
    $i++
    while ($i -lt $n) {
        while ($i -lt $n -and $WsComma.Contains($text[$i])) { $i++ }
        if ($i -ge $n -or $text[$i] -eq '}') { break }
        if ($text[$i] -ne '"') { break }
        $j = $i + 1
        $sb = New-Object System.Text.StringBuilder
        while ($j -lt $n) {
            $c = $text[$j]
            if ($c -eq '\') { [void]$sb.Append($text[$j+1]); $j += 2; continue }
            if ($c -eq '"') { break }
            [void]$sb.Append($c); $j++
        }
        $key = $sb.ToString(); $j++
        while ($j -lt $n -and $Ws.Contains($text[$j])) { $j++ }
        if ($j -ge $n -or $text[$j] -ne ':') { break }
        $j++
        while ($j -lt $n -and $Ws.Contains($text[$j])) { $j++ }
        if ($j -ge $n -or $text[$j] -ne '{') { $i = $j; continue }
        $start = $j; $depth = 0; $inStr = $false
        while ($j -lt $n) {
            $c = $text[$j]
            if ($inStr) {
                if ($c -eq '\') { $j += 2; continue }
                if ($c -eq '"') { $inStr = $false }
            } else {
                if     ($c -eq '"') { $inStr = $true }
                elseif ($c -eq '{') { $depth++ }
                elseif ($c -eq '}') { $depth--; if ($depth -eq 0) { $j++; break } }
            }
            $j++
        }
        [void]$result.Add([pscustomobject]@{ Start = $start; End = $j })
        $i = $j
    }
    # 쉼표 연산자 필수: 그냥 return 하면 PowerShell 이 원소 1개짜리 목록을 풀어서
    # pscustomobject 하나만 돌려주고, Windows PowerShell 5.1 에서는 그 .Count 가
    # $null 이라 "블록 0개"로 판정됐다 -> 아이템 1개짜리 파일이 통째로 건너뛰어졌다(v9 수정).
    return ,$result
}

# ---------------------------------------------------------------------------
# 범용: 텍스트 조각 안에서 "key": { ... } 객체 하나의 중괄호 범위를 찾는다.
# BraceOpen/BraceClose 는 각각 여는/닫는 중괄호 "그 문자 자신"의 인덱스다
# (Split-TopLevelItems 의 End 와 달리 +1 을 안 한 inclusive 인덱스).
# 못 찾으면 $null.
# ---------------------------------------------------------------------------
function Find-ObjectSpan([string]$text, [string]$key, [int]$from = 0, [int]$searchTo = -1) {
    if ($searchTo -lt 0) { $searchTo = $text.Length }
    if ($from -ge $searchTo) { return $null }
    # (?i) = 대소문자 무시. 모드마다 키 표기가 달라서(overrideProperties /
    # OverrideProperties) 정규식은 전부 대소문자 무시로 찾는다.
    $pat = '(?i)"{0}"\s*:\s*\{{' -f [regex]::Escape($key)
    $sub = $text.Substring($from, $searchTo - $from)
    $m = [regex]::Match($sub, $pat)
    if (-not $m.Success) { return $null }
    $braceOpen = $from + $m.Index + $m.Length - 1
    $n = $text.Length; $j = $braceOpen; $depth = 0; $inStr = $false
    while ($j -lt $n) {
        $c = $text[$j]
        if ($inStr) {
            if ($c -eq '\') { $j += 2; continue }
            if ($c -eq '"') { $inStr = $false }
        } else {
            if     ($c -eq '"') { $inStr = $true }
            elseif ($c -eq '{') { $depth++ }
            elseif ($c -eq '}') { $depth--; if ($depth -eq 0) { break } }
        }
        $j++
    }
    return [pscustomobject]@{ BraceOpen = $braceOpen; BraceClose = $j }
}

# ---------------------------------------------------------------------------
# 범용: 텍스트 조각 안에서 "key": [ {...}, {...}, ... ] 배열 하나를 찾아서
# 그 안의 객체들을 순서대로 쪼갠다 (트레이더 loyaltyLevels 배열 등에 사용).
# ---------------------------------------------------------------------------
function Split-ArrayObjects([string]$text, [string]$key) {
    $pat = '(?i)"{0}"\s*:\s*\[' -f [regex]::Escape($key)
    $m = [regex]::Match($text, $pat)
    if (-not $m.Success) { return $null }
    $bracketOpen = $m.Index + $m.Length - 1
    $n = $text.Length; $j = $bracketOpen; $depth = 0; $inStr = $false
    while ($j -lt $n) {
        $c = $text[$j]
        if ($inStr) {
            if ($c -eq '\') { $j += 2; continue }
            if ($c -eq '"') { $inStr = $false }
        } else {
            if     ($c -eq '"') { $inStr = $true }
            elseif ($c -eq '[') { $depth++ }
            elseif ($c -eq ']') { $depth--; if ($depth -eq 0) { $j++; break } }
        }
        $j++
    }
    $bracketCloseExcl = $j   # ] 바로 다음 인덱스

    $items = New-Object System.Collections.ArrayList
    $i = $bracketOpen + 1
    while ($i -lt $bracketCloseExcl) {
        while ($i -lt $bracketCloseExcl -and $WsComma.Contains($text[$i])) { $i++ }
        if ($i -ge $bracketCloseExcl -or $text[$i] -ne '{') { break }
        $start = $i; $depth2 = 0; $inStr2 = $false; $k = $i
        while ($k -lt $bracketCloseExcl) {
            $c = $text[$k]
            if ($inStr2) {
                if ($c -eq '\') { $k += 2; continue }
                if ($c -eq '"') { $inStr2 = $false }
            } else {
                if     ($c -eq '"') { $inStr2 = $true }
                elseif ($c -eq '{') { $depth2++ }
                elseif ($c -eq '}') { $depth2--; if ($depth2 -eq 0) { $k++; break } }
            }
            $k++
        }
        [void]$items.Add([pscustomobject]@{ Start = $start; End = $k })
        $i = $k
    }
    return [pscustomobject]@{ Items = $items; ArrayStart = $bracketOpen; ArrayEnd = $bracketCloseExcl }
}

# ---------------------------------------------------------------------------
# .jsonc(주석 있는 json) 대응: 검증용으로만 주석과 후행 쉼표를 걷어낸 사본을
# 만든다. 실제로 저장하는 파일에는 절대 적용하지 않는다(원본 주석 보존).
# 문자열 안의 "//"(예: URL)는 주석으로 오인하면 안 되므로 문자열 상태를 추적한다.
# ---------------------------------------------------------------------------
function Remove-JsonComments([string]$s) {
    if ($s -notmatch '/[/*]') { return $s }
    $sb = New-Object System.Text.StringBuilder
    $n = $s.Length; $i = 0; $inStr = $false
    while ($i -lt $n) {
        $c = $s[$i]
        if ($inStr) {
            [void]$sb.Append($c)
            if ($c -eq '\') { if ($i + 1 -lt $n) { [void]$sb.Append($s[$i+1]) }; $i += 2; continue }
            if ($c -eq '"') { $inStr = $false }
            $i++; continue
        }
        if ($c -eq '"') { $inStr = $true; [void]$sb.Append($c); $i++; continue }
        if ($c -eq '/' -and $i + 1 -lt $n -and $s[$i+1] -eq '/') {
            while ($i -lt $n -and $s[$i] -ne "`n") { $i++ }
            continue
        }
        if ($c -eq '/' -and $i + 1 -lt $n -and $s[$i+1] -eq '*') {
            $i += 2
            while ($i + 1 -lt $n -and -not ($s[$i] -eq '*' -and $s[$i+1] -eq '/')) { $i++ }
            $i += 2
            continue
        }
        [void]$sb.Append($c); $i++
    }
    return [regex]::Replace($sb.ToString(), ',(\s*[}\]])', '$1')
}

# 주석 하나하나를 꺼내서, 중괄호/대괄호가 있거나 따옴표가 홀수 개인 주석이 있으면 $true.
# (주석을 모르는 중괄호 세기 함수들이 그런 주석에서 문자열/객체 경계를 잘못 잡는다)
function Test-RiskyComments([string]$s) {
    $n = $s.Length; $i = 0; $inStr = $false
    while ($i -lt $n) {
        $c = $s[$i]
        if ($inStr) {
            if ($c -eq '\') { $i += 2; continue }
            if ($c -eq '"') { $inStr = $false }
            $i++; continue
        }
        if ($c -eq '"') { $inStr = $true; $i++; continue }
        if ($c -eq '/' -and $i + 1 -lt $n -and ($s[$i+1] -eq '/' -or $s[$i+1] -eq '*')) {
            $block = $s[$i+1] -eq '*'
            $j = $i + 2
            if ($block) { while ($j + 1 -lt $n -and -not ($s[$j] -eq '*' -and $s[$j+1] -eq '/')) { $j++ } }
            else        { while ($j -lt $n -and $s[$j] -ne "`n") { $j++ } }
            $body = $s.Substring($i, [Math]::Min($j, $n) - $i)
            if ($body -match '[{}\[\]]' -or (([regex]::Matches($body, '"')).Count % 2) -eq 1) { return $true }
            $i = $j + $(if ($block) { 2 } else { 0 }); continue
        }
        $i++
    }
    return $false
}

# ---------------------------------------------------------------------------
# 괄호/따옴표 균형 검사. PowerShell 의 ConvertFrom-Json 이 못 읽는 파일을
# 대신 판정할 때 쓴다.
# ---------------------------------------------------------------------------
function Test-JsonBalanced([string]$s) {
    $curly = 0; $square = 0; $inStr = $false
    $n = $s.Length; $i = 0
    while ($i -lt $n) {
        $c = $s[$i]
        if ($inStr) {
            if ($c -eq '\') { $i += 2; continue }
            if ($c -eq '"') { $inStr = $false }
        } else {
            if     ($c -eq '"') { $inStr = $true }
            elseif ($c -eq '{') { $curly++ }
            elseif ($c -eq '}') { $curly--; if ($curly  -lt 0) { return $false } }
            elseif ($c -eq '[') { $square++ }
            elseif ($c -eq ']') { $square--; if ($square -lt 0) { return $false } }
        }
        $i++
    }
    return ((-not $inStr) -and $curly -eq 0 -and $square -eq 0)
}

# ---------------------------------------------------------------------------
# 저장 전 안전 검사.
#
# 그냥 ConvertFrom-Json 만 쓰면 안 되는 이유: PowerShell 의 ConvertFrom-Json 은
# "대소문자만 다른 키"가 같은 객체에 있으면 (staticLootContainers 와
# StaticLootContainers, ExplDelay 와 explDelay 처럼) **문법상 멀쩡한 json 인데도**
# 예외를 던진다. 실제 ISB-Aishi 에도 그런 파일이 있어서, 멀쩡한 수정까지
# "json 이 깨졌다"며 되돌리는 오진이 났다.
#
# 그래서 원본도 같이 검사한다:
#   - 수정본이 읽히면          -> 통과
#   - 수정본이 안 읽히는데 원본도 안 읽히면 -> 내 수정 탓이 아니므로
#                                 괄호 균형 검사로 대신 판정
#   - 원본은 읽히는데 수정본만 안 읽히면    -> 진짜로 내가 깨뜨린 것, 중단
# ---------------------------------------------------------------------------
function Test-EditSafe([string]$origText, [string]$newText) {
    $o = Remove-JsonComments $origText
    $t = Remove-JsonComments $newText
    $newOk = $true
    try { [void]($t | ConvertFrom-Json) } catch { $newOk = $false }
    if ($newOk) { return [pscustomobject]@{ Ok = $true; Reason = '' } }

    $origOk = $true
    try { [void]($o | ConvertFrom-Json) } catch { $origOk = $false }
    if (-not $origOk) {
        if (Test-JsonBalanced $t) {
            return [pscustomobject]@{ Ok = $true; Reason = 'PowerShell이 원본도 못 읽는 파일(대소문자만 다른 키 등) - 구조 검사로 통과' }
        }
        return [pscustomobject]@{ Ok = $false; Reason = '구조 검사 실패' }
    }
    return [pscustomobject]@{ Ok = $false; Reason = '수정 결과가 올바른 json 이 아님' }
}

# ---------------------------------------------------------------------------
# 아이템 블록 하나의 플리마켓 밴을 푼다.
# fleaPriceRoubles 가 없으면 handbookPriceRoubles 의 1.5배로 새로 넣는다.
# 둘 다 없으면 손대지 않는다. 플래그만 켜면 서버가 터지기 때문.
# ---------------------------------------------------------------------------
function Repair-FleaBlock([string]$b) {
    $notes = @(); $changed = $false
    $orig = $b
    # 퀘스트 아이템은 플리에 풀면 퀘스트 진행이 꼬일 수 있어 건드리지 않는다(v9)
    if ([regex]::IsMatch($b, '(?i)"QuestItem"\s*:\s*true')) {
        return [pscustomobject]@{ Text=$orig; Notes=@(); Changed=$false; Skipped=$false }
    }
    $flips = @(
        @('CanSellOnRagfair',    'false', 'true'),
        @('CanRequireOnRagfair', 'false', 'true'),
        @('IsUnsaleable',        'true',  'false'),
        @('IsUnbuyable',         'true',  'false'),
        @('addtoItemBlacklist',  'true',  'false')
    )
    foreach ($f in $flips) {
        $pat = '(?i)("{0}"\s*:\s*){1}\b' -f [regex]::Escape($f[0]), $f[1]
        if ([regex]::IsMatch($b, $pat)) {
            $b = [regex]::Replace($b, $pat, ('${1}' + $f[2]))
            $notes += $f[0]; $changed = $true
        }
    }
    if (-not [regex]::IsMatch($b, '(?i)"fleaPriceRoubles"\s*:')) {
        # 가격이 소수(123.5)여도 숫자 전체를 잡는다 - \d+ 만 잡으면 "123" 뒤에 끼워 넣어 파일이 깨졌다(v9)
        $mHb = [regex]::Match($b, '(?i)(?<indent>[ \t]*)"handbookPriceRoubles"\s*:\s*(?<price>[0-9]+(\.[0-9]+)?)')
        if ($mHb.Success) {
            $price  = [long][math]::Round([double]::Parse($mHb.Groups['price'].Value, [Globalization.CultureInfo]::InvariantCulture) * $FleaMultiplier)
            $indent = $mHb.Groups['indent'].Value
            $nl     = if ($b.Contains("`r`n")) { "`r`n" } else { "`n" }
            $ins    = "," + $nl + $indent + '"fleaPriceRoubles":  ' + $price
            $b = $b.Substring(0, $mHb.Index + $mHb.Length) + $ins + $b.Substring($mHb.Index + $mHb.Length)
            $notes += "flea가격 $price"; $changed = $true
        } else {
            # 가격을 못 만들면 이 아이템은 통째로 원래대로 둔다. 예전엔 위에서 바꾼
            # 판매 플래그가 그대로 저장돼 "제외"라고 해놓고 실제로는 반쯤 바뀌었다(v9).
            # (원래 플리 판매 가능해서 바꿀 게 없던 아이템은 "제외"로 세지 않는다)
            return [pscustomobject]@{ Text=$orig; Notes=@(); Changed=$false; Skipped=$changed }
        }
    }
    $mReg = [regex]::Match($b, '(?i)("registerInFleaPrices"\s*:\s*)(true|false)')
    if ($mReg.Success -and $mReg.Groups[2].Value -eq 'false') {
        $b = $b.Substring(0, $mReg.Index) + $mReg.Groups[1].Value + 'true' + $b.Substring($mReg.Index + $mReg.Length)
        $notes += 'registerInFleaPrices'; $changed = $true
    }
    return [pscustomobject]@{ Text=$b; Notes=$notes; Changed=$changed; Skipped=$false }
}

# ---------------------------------------------------------------------------
# 범용 필드 수리기 - 아이템 블록 하나(overrideProperties 위치 정보 $ov 포함)
# 안에서 지정한 필드들을 찾아 $transform 이 돌려주는 값으로 바꾼다.
#
#   - 필드가 overrideProperties 안에 이미 있으면: 그 자리에서 값만 교체.
#   - 필드가 있긴 한데 overrideProperties "밖"에 떨어져 있으면(모드 작성자의
#     JSON 오타 - ISB-Aishi 다중 아이템 파일에서 실사례 확인): 그 자리에서
#     통째로 떼어내고, overrideProperties 안으로 옮겨 넣는다. 서버 로더가
#     overrideProperties 밖의 값은 아예 안 읽기 때문에, 값만 바꿔봐야
#     게임에는 반영이 안 되는 문제를 근본적으로 고친다.
#   - overrideProperties 자체가 없는 아이템이면: 옮길 곳이 없으니 있던
#     자리에서 값만 바꾼다 (예전 동작과 동일, 최소한 퇴행은 없음).
#   - $transform 은 (필드명, 현재값 문자열)을 받아 새 값 문자열을 돌려주고,
#     $null 을 돌려주면 그 필드는 건드리지 않는다(예: 양수 페널티는 유지).
#
#   $ov 는 참조형(pscustomobject)이라 이 함수 안에서 relocate 를 하면서
#   BraceOpen/BraceClose 를 갱신해두면, 같은 $ov 를 넘겨 이 함수를 여러 번
#   (Weight -> Penalty 순서로) 호출해도 위치 계산이
#   누적으로 계속 맞게 따라간다.
# ---------------------------------------------------------------------------
function Repair-ItemFields([string]$block, $ov, [string[]]$fields, [scriptblock]$transform) {
    $count = 0
    foreach ($field in $fields) {
        # (?i) 로 대소문자 무시 검색 - 모드마다 표기가 다르다
        # (ISB-Aishi: "MousePenalty" / WTT-CAG: "mousePenalty").
        # 단, 바꿔 쓸 때는 그룹 1(원본 키 표기 + 공백)을 그대로 재사용해서
        # 키 철자를 절대 내 맘대로 바꾸지 않는다 - 로더가 대소문자를 가릴 수 있다.
        $pat = '(?i)("{0}"\s*:\s*)([-+]?[0-9]*\.?[0-9]+)' -f [regex]::Escape($field)
        $m = [regex]::Match($block, $pat)
        if (-not $m.Success) { continue }
        $prefix = $m.Groups[1].Value
        $rawVal = $m.Groups[2].Value
        $newVal = & $transform $field $rawVal
        if ($null -eq $newVal) { continue }

        $matchStart = $m.Index
        $matchEnd   = $m.Index + $m.Length
        $insideOv = $ov -and $matchStart -ge $ov.BraceOpen -and $matchEnd -le $ov.BraceClose

        if ($insideOv -or -not $ov) {
            # 이미 그 값이면 바꾼 것으로 세지 않는다 - 예전엔 0인 무게도 "무게 1"로 세서 결과 숫자가 부풀었다(v9)
            if ([double]::Parse($rawVal, [Globalization.CultureInfo]::InvariantCulture) -eq [double]::Parse($newVal, [Globalization.CultureInfo]::InvariantCulture)) { continue }
            $block = $block.Substring(0, $matchStart) + $prefix + $newVal + $block.Substring($matchEnd)
            $count++
            continue
        }

        # overrideProperties 밖에 떨어져 있음 -> 떼어내서 안으로 옮긴다
        $removeStart = $matchStart; $removeEnd = $matchEnd
        $before = $block.Substring(0, $matchStart)
        $lc = [regex]::Match($before, ',\s*$')
        if ($lc.Success) {
            $removeStart = $lc.Index
        } else {
            $after = $block.Substring($matchEnd)
            $tc = [regex]::Match($after, '^\s*,')
            if ($tc.Success) { $removeEnd = $matchEnd + $tc.Length }
        }
        $shift = $removeEnd - $removeStart
        $newBlock = $block.Substring(0, $removeStart) + $block.Substring($removeEnd)
        if ($removeEnd -le $ov.BraceOpen) {
            $ov.BraceOpen  = $ov.BraceOpen  - $shift
            $ov.BraceClose = $ov.BraceClose - $shift
        }
        # 옮겨 넣을 때도 원본 파일에 적혀 있던 키 철자를 그대로 쓴다
        $keyText = ([regex]::Match($prefix, '"([^"]+)"')).Groups[1].Value
        if (-not $keyText) { $keyText = $field }
        # 넣을 자리 앞이 '{'(비어 있는 객체)나 ','(후행 쉼표)면 쉼표를 또 붙이지 않는다 -
        # 예전엔 overrideProperties 가 {} 이면 "{," 가 돼서 파일 전체가 검사에서 걸러졌다(v9).
        # 줄바꿈은 파일 것(CRLF/LF)을, 들여쓰기는 안쪽 마지막 키의 것을 따른다.
        $inner   = $newBlock.Substring($ov.BraceOpen + 1, $ov.BraceClose - $ov.BraceOpen - 1)
        $tail    = (Remove-JsonComments $inner).TrimEnd()
        $comma   = if ($tail.Length -eq 0 -or $tail.EndsWith(',')) { '' } else { ',' }
        $nl      = if ($newBlock.Contains("`r`n")) { "`r`n" } else { "`n" }
        $mIndent = [regex]::Match($inner, '(?m)^([ \t]+)"[^"\r\n]+"\s*:')
        $indent  = if ($mIndent.Success) { $mIndent.Groups[1].Value } else { '      ' }
        $insertText = "$comma$nl$indent`"$keyText`": $newVal"
        $block = $newBlock.Substring(0, $ov.BraceClose) + $insertText + $newBlock.Substring($ov.BraceClose)
        $ov.BraceClose = $ov.BraceClose + $insertText.Length
        $count++
    }
    return [pscustomobject]@{ Block = $block; Count = $count }
}

$TransformWeight = {
    param($field, $raw)
    return '0'
}
$TransformPenalty = {
    param($field, $raw)
    if ($raw.StartsWith('-')) { return '0' }
    return $null
}

# ---------------------------------------------------------------------------
# 방탄복(ArmorVest 슬롯) + 리그(TacticalVest 슬롯) 혼합 착용 허용.
# 자체 방탄이 내장된 일부 리그(플레이트 캐리어 등)는 BlocksArmorVest 가
# true 라서, 그걸 입으면 방탄복 슬롯 자체가 막혀서 따로 방탄복을 못 입는다.
# false 로 풀면 리그 + 방탄복을 동시에 걸칠 수 있다.
# ---------------------------------------------------------------------------
function Enable-ArmorVestMix([string]$text) {
    $pat = '(?i)("BlocksArmorVest"\s*:\s*)true'
    $hits = ([regex]::Matches($text, $pat)).Count
    if ($hits -gt 0) {
        $text = [regex]::Replace($text, $pat, '${1}false')
    }
    return [pscustomobject]@{ Text = $text; Count = $hits }
}

# ---------------------------------------------------------------------------
# 트레이더 로열티 완화. "loyaltyLevels" 배열(보통 4단계: LL1~LL4)에서
#   - minLevel(필요 플레이어 레벨)을 1, 2, 3, 4 순서로 맞춘다
#   - minSalesSum(필요 누적 거래 금액)은 전부 0으로
# minStanding(평판)은 건드리지 않는다 - 요청 범위 밖.
# ---------------------------------------------------------------------------
function Repair-LoyaltyLevels([string]$text, [bool]$zeroStanding) {
    $split = Split-ArrayObjects $text 'loyaltyLevels'
    if (-not $split -or $split.Items.Count -eq 0) {
        return [pscustomobject]@{ Text = $text; Count = 0 }
    }
    $count = 0
    $sb = New-Object System.Text.StringBuilder
    $last = $split.ArrayStart
    $idx = 0
    foreach ($obj in $split.Items) {
        $idx++
        [void]$sb.Append($text.Substring($last, $obj.Start - $last))
        $seg = $text.Substring($obj.Start, $obj.End - $obj.Start)
        $before = $seg
        $seg = [regex]::Replace($seg, '(?i)("minLevel"\s*:\s*)-?\d+', ('${{1}}{0}' -f $idx))
        $seg = [regex]::Replace($seg, '(?i)("minSalesSum"\s*:\s*)-?\d+(\.\d+)?', '${1}0')
        if ($zeroStanding) {
            $seg = [regex]::Replace($seg, '(?i)("minStanding"\s*:\s*)-?\d+(\.\d+)?', '${1}0')
        }
        if ($seg -ne $before) { $count++ }
        [void]$sb.Append($seg)
        $last = $obj.End
    }
    [void]$sb.Append($text.Substring($last, $split.ArrayEnd - $last))
    $newText = $text.Substring(0, $split.ArrayStart) + $sb.ToString() + $text.Substring($split.ArrayEnd)
    # 결과 요약은 "트레이더 N개"라서 단계 수가 아니라 트레이더(파일) 1개로 센다(v9)
    return [pscustomobject]@{ Text = $newText; Count = [int]($count -gt 0) }
}

# ---------------------------------------------------------------------------
# 커스텀 트레이더 의상(상/하의) 설정의 questRequirements 를 전부 비운다.
# (achievementRequirements 는 건드리지 않음 - 요청 범위 밖)
# ---------------------------------------------------------------------------
function Clear-ClothingQuestLock([string]$text) {
    $pat = '(?i)("questRequirements"\s*:\s*)\[[^\[\]]*\]'
    # $matches 는 PowerShell 자동 변수라서 -match/-notmatch 가 실행될 때마다
    # 덮어써진다. 직접 만든 목록은 반드시 다른 이름을 쓴다.
    $mlist = [regex]::Matches($text, $pat)
    $count = 0
    foreach ($mm in $mlist) {
        if ($mm.Value -notmatch '\[\s*\]') { $count++ }
    }
    if ($count -gt 0) {
        $text = [regex]::Replace($text, $pat, '${1}[]')
    }
    return [pscustomobject]@{ Text = $text; Count = $count }
}

# ---------------------------------------------------------------------------
# 백업 복원 - 이 스크립트가 만든 스냅샷 중 하나를 골라 그대로 되돌린다.
# ---------------------------------------------------------------------------
# 복원해도 되는지: 지금 파일이 "백업본 + 이 도구가 바꾸는 값들만 다름"이어야 한다.
# 그 밖의 차이가 있으면 백업 이후 모드가 업데이트된 것이라, 옛 백업으로 덮으면
# 새 버전 파일이 옛 버전으로 돌아가 버린다(v9 - 9/19 백업이 10/5 업데이트된
# WTT-ContentBackport 를 덮을 수 있던 문제). 양쪽에서 도구가 건드리는 키/값,
# 공백, 쉼표를 지우고 비교한다(필드를 overrideProperties 안으로 옮긴 경우도 같게 나온다).
$TweakKeysPattern = '(?i)"(Weight|Ergonomics|SpeedPenaltyPercent|MousePenalty|weaponErgonomicPenalty|CanSellOnRagfair|CanRequireOnRagfair|IsUnsaleable|IsUnbuyable|addtoItemBlacklist|fleaPriceRoubles|registerInFleaPrices|BlocksArmorVest|minLevel|minSalesSum|minStanding|StackMaxSize)"\s*:\s*(-?[0-9.]+([eE][-+]?[0-9]+)?|true|false)'
function Get-RestoreKey([string]$path) {
    $t = [System.IO.File]::ReadAllText($path, $Utf8NoBom)
    if ($t.Length -gt 0 -and $t[0] -eq [char]0xFEFF) { $t = $t.Substring(1) }
    $t = [regex]::Replace($t, $TweakKeysPattern, '')
    $t = [regex]::Replace($t, '(?i)"questRequirements"\s*:\s*\[[^\[\]]*\]', '')
    return ($t -replace '[\s,]', '')
}
function Test-RestoreSafe([string]$backupFile, [string]$currentFile) {
    if (-not (Test-Path -LiteralPath $currentFile)) { return $true }   # 지워졌으면 되살려도 무방
    try { return (Get-RestoreKey $backupFile) -eq (Get-RestoreKey $currentFile) } catch { return $false }
}
function Invoke-SafeRestore($pairs) {   # $pairs: @{ 상대경로 = 백업파일 }
    $okCount = 0; $ngCount = 0; $skipped = @()
    foreach ($r in ($pairs.Keys | Sort-Object)) {
        $dest = Join-Path $ModsDir $r
        if (-not (Test-RestoreSafe $pairs[$r] $dest)) { $skipped += $r; continue }
        try {
            $destDir = Split-Path -Parent $dest
            if (-not (Test-Path $destDir)) { [void](New-Item -ItemType Directory -Path $destDir -Force) }
            Copy-Item -LiteralPath $pairs[$r] -Destination $dest -Force
            $okCount++
        } catch {
            Write-Host "  [복원실패] $r : $($_.Exception.Message)" -ForegroundColor Red
            $ngCount++
        }
    }
    Write-Head '복원 완료'
    Write-Host "  되돌린 파일 : $okCount 개"
    if ($skipped.Count -gt 0) {
        Write-Host "  건너뛴 파일 : $($skipped.Count) 개 - 백업 이후 모드가 업데이트돼서 옛 백업으로 덮으면 안 되는 파일" -ForegroundColor Yellow
        Write-Host "               (이 파일들을 원래대로 하려면 그 모드를 다시 설치하세요)" -ForegroundColor Yellow
        $mods = @($skipped | ForEach-Object { ($_ -split '\\')[0] } | Sort-Object -Unique)
        Write-Host "               해당 모드: $($mods -join ', ')" -ForegroundColor Yellow
    }
    if ($ngCount -gt 0) { Write-Host "  복원 실패   : $ngCount 건" -ForegroundColor Red }
    Write-Host ""
    Read-Host ' 엔터를 누르면 종료합니다'
}

function Invoke-Restore {
    Write-Head '백업 복원'
    if (-not (Test-Path $BackupRoot)) {
        Write-Host " 백업이 하나도 없습니다 ($BackupRoot)." -ForegroundColor Yellow
        Read-Host ' 엔터를 누르면 종료합니다'
        return
    }
    $backups = @(Get-ChildItem -Path $BackupRoot -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
    if ($backups.Count -eq 0) {
        Write-Host " 백업이 하나도 없습니다 ($BackupRoot)." -ForegroundColor Yellow
        Read-Host ' 엔터를 누르면 종료합니다'
        return
    }
    Write-Host " 최근 백업부터 표시합니다."
    Write-Host ""
    Write-Host " [0] 맨 처음 원본으로 전부 되돌리기 (권장)" -ForegroundColor Green
    Write-Host "     여러 번 실행했으면 스냅샷이 여러 개 쌓여 있고, 최신 스냅샷에는"
    Write-Host "     이미 한 번 수정된 값이 들어있습니다. 0번은 각 파일마다 가장"
    Write-Host "     오래된(=진짜 원본) 버전을 찾아서 한 번에 되돌립니다."
    Write-Host " ---------------------------------------------------"
    for ($i = 0; $i -lt $backups.Count; $i++) {
        $cnt = @(Get-ChildItem -Path $backups[$i].FullName -File -Recurse -ErrorAction SilentlyContinue).Count
        Write-Host (" [{0}] {1}  (파일 {2}개)" -f ($i + 1), $backups[$i].Name, $cnt)
    }
    Write-Host ""
    $pick = (Read-Host ' 번호 입력 (0 = 맨 처음 원본으로, 취소는 엔터)').Trim()
    if (-not $pick -or $pick -notmatch '^\d+$') {
        Write-Host ' 취소했습니다.' -ForegroundColor Yellow
        Read-Host ' 엔터'
        return
    }

    # ----- [0] 전체 되돌리기: 파일마다 "가장 오래된 스냅샷"의 버전을 쓴다 -----
    if ($pick -eq '0') {
        $oldestFirst = @($backups | Sort-Object Name)   # 오래된 것부터
        $plan = @{}                                      # 상대경로 -> 가장 오래된 백업 파일
        foreach ($snap in $oldestFirst) {
            foreach ($bf in @(Get-ChildItem -Path $snap.FullName -File -Recurse -ErrorAction SilentlyContinue)) {
                $r = $bf.FullName.Replace($snap.FullName, '').TrimStart('\')
                if (-not $plan.ContainsKey($r)) { $plan[$r] = $bf.FullName }
            }
        }
        Write-Host ""
        Write-Host " 스냅샷 $($backups.Count) 개를 훑어서, 파일 $($plan.Count) 개의 최초 원본을 찾았습니다." -ForegroundColor Green
        Write-Host " 이 파일들을 전부 최초 상태로 덮어씁니다." -ForegroundColor Yellow
        Write-Host " (백업 이후 업데이트된 모드 파일은 자동으로 건너뜁니다)" -ForegroundColor DarkGray
        $confirmAll = (Read-Host ' 진행할까요? (Y/N)') -match '^[Yy]'
        if (-not $confirmAll) {
            Write-Host ' 취소했습니다.' -ForegroundColor Yellow
            Read-Host ' 엔터'
            return
        }
        Invoke-SafeRestore $plan
        return
    }
    $idx = [int]$pick - 1
    if ($idx -lt 0 -or $idx -ge $backups.Count) {
        Write-Host ' 잘못된 번호입니다.' -ForegroundColor Red
        Read-Host ' 엔터'
        return
    }
    $chosen = $backups[$idx]
    Write-Host ""
    Write-Host " '$($chosen.Name)' 백업을 모드 폴더에 그대로 덮어씁니다." -ForegroundColor Yellow
    $confirm = (Read-Host ' 진행할까요? (Y/N)') -match '^[Yy]'
    if (-not $confirm) {
        Write-Host ' 취소했습니다.' -ForegroundColor Yellow
        Read-Host ' 엔터'
        return
    }

    $pairs = @{}
    foreach ($bf in @(Get-ChildItem -Path $chosen.FullName -File -Recurse -ErrorAction SilentlyContinue)) {
        $pairs[$bf.FullName.Replace($chosen.FullName, '').TrimStart('\')] = $bf.FullName
    }
    Invoke-SafeRestore $pairs
}

# ---------------------------------------------------------------------------
Write-Head 'SPT 아이템 조정기'
Write-Host " SPT 폴더  : $SptRoot" -ForegroundColor Green
Write-Host " 모드 폴더 : $ModsDir" -ForegroundColor Green
Write-Host " 제외 목록 : $(if ($Blacklist) { $Blacklist -join ', ' } else { '(없음)' })" -ForegroundColor DarkGray
Write-Host "             $BlacklistPath" -ForegroundColor DarkGray

Write-Host ""
Write-Host " [1] 아이템/트레이더 조정 실행" -ForegroundColor Yellow
Write-Host " [2] 이전 백업으로 되돌리기 (복원)" -ForegroundColor Yellow
$mode = (Read-Host ' 선택 (1/2, 기본 1)').Trim()
if ($mode -eq '2') {
    Invoke-Restore
    exit
}

$mods = @(Get-ChildItem -Path $ModsDir -Directory -ErrorAction SilentlyContinue |
          Sort-Object Name)
if ($mods.Count -eq 0) {
    Write-Host ""
    Write-Host " [오류] 모드 폴더가 하나도 없습니다." -ForegroundColor Red
    Read-Host ' 엔터'
    exit
}

Write-Host ""
Write-Host " [0] 일괄 적용 - 모드 $($mods.Count) 개 전부" -ForegroundColor Yellow
Write-Host " ---------------------------------------------------"
for ($i = 0; $i -lt $mods.Count; $i++) {
    $mark = ''
    if (Test-Blacklisted $mods[$i].FullName) { $mark = '  [제외됨]' }
    Write-Host (" [{0}] {1}{2}" -f ($i + 1), $mods[$i].Name, $mark)
}
Write-Host ""
$pick = (Read-Host ' 번호 입력 (0 = 전부, 여러 개는 1,3,5 처럼)').Trim()

$targets = @()
if ($pick -eq '0' -or $pick -eq '') {
    $targets = $mods
} else {
    foreach ($p in $pick -split '[,\s]+') {
        if ($p -match '^\d+$') {
            $idx = [int]$p - 1
            if ($idx -ge 0 -and $idx -lt $mods.Count) { $targets += $mods[$idx] }
        }
    }
}

# 제외 대상 모드는 여기서 한 번 더 걸러낸다(파일 단위 필터가 있긴 하지만,
# 이 단계에서 빼야 목록에도 안 뜨고 실수로 선택될 일도 없다).
$blocked  = @($targets | Where-Object { Test-Blacklisted $_.FullName })
$targets  = @($targets | Where-Object { -not (Test-Blacklisted $_.FullName) })
if ($blocked.Count -gt 0) {
    Write-Host ""
    Write-Host " [제외] 아래 $($blocked.Count) 개 모드는 제외목록에 있어서 건드리지 않습니다:" -ForegroundColor Yellow
    foreach ($b in $blocked) { Write-Host "        - $($b.Name)" -ForegroundColor Yellow }
}

if ($targets.Count -eq 0) {
    Write-Host " 선택된 모드가 없습니다. 종료합니다." -ForegroundColor Yellow
    Read-Host ' 엔터'
    exit
}

Write-Host ""
Write-Host " 대상 모드 $($targets.Count) 개" -ForegroundColor Green
Write-Host ""
$doWeight   = (Read-Host ' 무게를 0으로 만들까요? (Y/N)') -match '^[Yy]'
$doFlea     = (Read-Host ' 플리마켓 밴을 풀까요? (Y/N)') -match '^[Yy]'
$doPenalty  = (Read-Host ' 이동속도/회전속도/인체공학 페널티(음수)를 0으로 중화할까요? (Y/N)') -match '^[Yy]'
$doArmorMix = (Read-Host ' 방탄복 + 리그 혼합 착용을 허용할까요? (BlocksArmorVest 해제) (Y/N)') -match '^[Yy]'
$doLoyalty  = (Read-Host ' 트레이더 로열티 필요 레벨을 1/2/3/4로, 필요 거래 금액을 0으로 맞출까요? (Y/N)') -match '^[Yy]'
$doLoyaltyStanding = $false
if ($doLoyalty) {
    $doLoyaltyStanding = (Read-Host ' 평판(minStanding) 요구치도 0으로 만들까요? (Y/N)') -match '^[Yy]'
}
$doClothing = (Read-Host ' 트레이더 의상(상/하의)의 퀘스트 잠금을 해제할까요? (Y/N)') -match '^[Yy]'
if (-not $doWeight -and -not $doFlea -and -not $doPenalty -and -not $doArmorMix -and -not $doLoyalty -and -not $doClothing) {
    Write-Host ' 선택된 작업이 없습니다. 종료합니다.' -ForegroundColor Yellow
    Read-Host ' 엔터'
    exit
}

Write-Host ""
$dryRun = (Read-Host ' 먼저 미리보기로 무엇이 바뀔지 확인할까요? (파일은 안 건드립니다) (Y/N, 기본 Y)') -notmatch '^[Nn]'

# 실제로 뭐가 켜졌는지 한 줄로 보여준다. "선택한 것 같은데 적용이 안 된다"는
# 문의가 나오면 이 줄부터 확인하면 된다 - Y/N 답변이 실제로 뭘로 들어갔는지
# 여기서 바로 드러난다.
$enabled = @()
if ($doWeight)   { $enabled += '무게0' }
if ($doFlea)     { $enabled += '플리해제' }
if ($doPenalty)  { $enabled += '페널티중화' }
if ($doArmorMix) { $enabled += '방탄혼합' }
if ($doLoyalty)  { $enabled += ('로열티완화' + $(if ($doLoyaltyStanding) { '+평판0' } else { '' })) }
if ($doClothing) { $enabled += '의상퀘스트락해제' }
Write-Host ""
Write-Host " 적용할 작업: $($enabled -join ', ')" -ForegroundColor Cyan

Write-Host ""
Write-Host ' json 파일을 찾는 중...' -ForegroundColor DarkGray
$allFiles = @()
foreach ($t in $targets) {
    # 모드마다 확장자가 .json 이기도 .jsonc(주석 허용) 이기도 하다.
    # 예: WTT-CAG 의 db\CustomItems\*.jsonc
    $allFiles += @(Get-ChildItem -Path $t.FullName -File -Recurse -ErrorAction SilentlyContinue |
                   Where-Object { $_.Extension -eq '.json' -or $_.Extension -eq '.jsonc' })
}
$files    = @($allFiles | Where-Object { -not (Test-Blacklisted $_.FullName) })
$excluded = $allFiles.Count - $files.Count
Write-Host " 발견 $($allFiles.Count) 개 / 제외 $excluded 개 / 처리 대상 $($files.Count) 개"
Write-Host ""

# ---------------------------------------------------------------------------
# 파일 처리 본체. $DryRun = $true 면 "무엇이 바뀔지"만 계산하고 파일은 절대
# 건드리지 않는다 (백업도 안 만든다). 같은 함수를 미리보기 -> 실제 적용
# 순서로 두 번 부르므로, 미리보기에서 본 내용과 실제 결과가 어긋날 일이 없다.
# ---------------------------------------------------------------------------
function Invoke-TweakPass([bool]$DryRun) {
$wFiles=0; $wCount=0; $fFiles=0; $fItems=0; $fSkipped=0; $pFiles=0; $pCount=0; $aFiles=0; $aCount=0
$lFiles=0; $lCount=0; $qFiles=0; $qCount=0; $errors=0; $backedUp=0; $noChange=0
$shown=0; $hidden=0

foreach ($file in $files) {
    $rel = $file.FullName.Replace($ModsDir, '').TrimStart('\')
    try { $orig = [System.IO.File]::ReadAllText($file.FullName, $Utf8NoBom) }
    catch { Write-Host "  [읽기실패] $rel" -ForegroundColor DarkYellow; $errors++; continue }

    if ($orig.Length -gt 0 -and $orig[0] -eq [char]0xFEFF) { $orig = $orig.Substring(1) }

    # 주석 하나 안에 중괄호/대괄호가 있거나 따옴표가 홀수 개면 아래 구조 파악(중괄호 세기)이
    # 틀릴 수 있다 -> 건너뜀(v9). 짝이 맞는 따옴표(예: // Spiritus "The Thing 3")는 안전.
    if ($orig -match '/[/*]') {
        if (Test-RiskyComments $orig) {
            if ($orig -match '(?i)"(overrideProperties|BlocksArmorVest|loyaltyLevels|questRequirements)"') {
                Write-Host "  [건너뜀] $rel - 주석 안에 괄호/따옴표가 있어 안전하게 고칠 수 없음" -ForegroundColor DarkYellow
            }
            $noChange++; continue
        }
    }

    $text = $orig
    $touchedW = 0; $touchedF = 0; $skipF = 0; $touchedP = 0; $touchedA = 0
    $touchedL = 0; $touchedQ = 0

    # 무게 / 페널티: 아이템 블록 단위로, overrideProperties 밖에
    # 떨어진 필드는 안으로 옮기면서 처리한다.
    if (($doWeight -or $doPenalty) -and $text -match '"overrideProperties"\s*:') {
        try {
            $blocksWP = Split-TopLevelItems $text
            if ($blocksWP.Count -gt 0) {
                $sbWP = New-Object System.Text.StringBuilder
                $lastWP = 0
                foreach ($blk in $blocksWP) {
                    [void]$sbWP.Append($text.Substring($lastWP, $blk.Start - $lastWP))
                    $itemBlock = $text.Substring($blk.Start, $blk.End - $blk.Start)
                    $ovInfo = Find-ObjectSpan $itemBlock 'overrideProperties' 0 $itemBlock.Length

                    if ($doWeight) {
                        $r = Repair-ItemFields $itemBlock $ovInfo @('Weight') $TransformWeight
                        $itemBlock = $r.Block; $touchedW += $r.Count
                    }
                    if ($doPenalty) {
                        $r = Repair-ItemFields $itemBlock $ovInfo @('Ergonomics', 'SpeedPenaltyPercent', 'MousePenalty', 'weaponErgonomicPenalty') $TransformPenalty
                        $itemBlock = $r.Block; $touchedP += $r.Count
                    }
                    [void]$sbWP.Append($itemBlock)
                    $lastWP = $blk.End
                }
                [void]$sbWP.Append($text.Substring($lastWP))
                $text = $sbWP.ToString()
            }
        } catch {
            Write-Host "  [무게/페널티처리실패] $rel : $($_.Exception.Message)" -ForegroundColor DarkYellow
            $errors++
        }
    }

    # 퀘스트 아이템 전용 폴더(WTT 의 CustomQuestItems 등)는 플리 해제에서 뺀다(v9)
    if ($doFlea -and $text -match '"overrideProperties"\s*:' -and $rel -notmatch '(?i)QuestItem') {
        try {
            $blocks = Split-TopLevelItems $text
            if ($blocks.Count -gt 0) {
                $sb = New-Object System.Text.StringBuilder
                $last = 0
                foreach ($blk in $blocks) {
                    [void]$sb.Append($text.Substring($last, $blk.Start - $last))
                    $r = Repair-FleaBlock $text.Substring($blk.Start, $blk.End - $blk.Start)
                    [void]$sb.Append($r.Text)
                    $last = $blk.End
                    if ($r.Skipped) { $skipF++ } elseif ($r.Changed) { $touchedF++ }
                }
                [void]$sb.Append($text.Substring($last))
                $text = $sb.ToString()
            }
        } catch {
            Write-Host "  [플리처리실패] $rel : $($_.Exception.Message)" -ForegroundColor DarkYellow
            $errors++
        }
    }

    if ($doArmorMix -and $text -match '"BlocksArmorVest"\s*:') {
        $r = Enable-ArmorVestMix $text
        $text = $r.Text
        $touchedA = $r.Count
    }

    if ($doLoyalty -and $text -match '"loyaltyLevels"\s*:') {
        $r = Repair-LoyaltyLevels $text $doLoyaltyStanding
        $text = $r.Text
        $touchedL = $r.Count
    }

    # 의상 설정 파일(suiteId 가 있는 파일)에만 - 다른 모드 설정의 questRequirements 까지 비우지 않게(v9)
    if ($doClothing -and $text -match '"questRequirements"\s*:' -and $text -match '(?i)"suiteId"\s*:') {
        $r = Clear-ClothingQuestLock $text
        $text = $r.Text
        $touchedQ = $r.Count
    }

    if ($text -eq $orig) { $noChange++; continue }

    # 쓰기 전에 문법이 깨지지 않았는지 먼저 확인한다.
    # (Test-EditSafe 는 PowerShell 이 원본조차 못 읽는 파일까지 오진하지 않는다)
    $safe = Test-EditSafe $orig $text
    if (-not $safe.Ok) {
        Write-Host "  [중단] $rel - $($safe.Reason) - 원본을 그대로 둡니다" -ForegroundColor Red
        $errors++; continue
    }

    if (-not $DryRun) {
        # 백업: 원본 옆이 아니라 SPT 폴더 밑 백업 폴더에 폴더 구조 그대로 보관
        $bakPath = Join-Path $BackupDir $rel
        $bakDir  = Split-Path -Parent $bakPath
        if (-not (Test-Path $bakDir)) { [void](New-Item -ItemType Directory -Path $bakDir -Force) }
        Copy-Item $file.FullName $bakPath -Force
        $backedUp++

        [System.IO.File]::WriteAllText($file.FullName, $text, $Utf8NoBom)
    }

    $msg = @()
    if ($touchedW -gt 0) { $msg += "무게 $touchedW"; $wFiles++; $wCount += $touchedW }
    if ($touchedF -gt 0) { $msg += "플리 $touchedF"; $fFiles++; $fItems += $touchedF }
    if ($skipF    -gt 0) { $msg += "제외 $skipF" }
    if ($touchedP -gt 0) { $msg += "페널티 $touchedP"; $pFiles++; $pCount += $touchedP }
    if ($touchedA -gt 0) { $msg += "방탄혼합 $touchedA"; $aFiles++; $aCount += $touchedA }
    if ($touchedL -gt 0) { $msg += "로열티 $touchedL"; $lFiles++; $lCount += $touchedL }
    if ($touchedQ -gt 0) { $msg += "의상잠금해제 $touchedQ"; $qFiles++; $qCount += $touchedQ }
    $fSkipped += $skipF

    # 미리보기에서 수백 줄이 쏟아지면 오히려 못 읽으니 앞부분만 보여준다
    if ($DryRun -and $shown -ge 40) {
        $hidden++
    } else {
        $tag = if ($DryRun) { '[바뀔 예정]' } else { '[수정]' }
        $col = if ($DryRun) { 'Cyan' } else { 'Green' }
        Write-Host "  $tag $rel  ($($msg -join ' / '))" -ForegroundColor $col
        $shown++
    }
}

if ($DryRun -and $hidden -gt 0) {
    Write-Host "  ... 외 $hidden 개 파일 (목록 생략)" -ForegroundColor DarkGray
}

return [pscustomobject]@{
    wFiles=$wFiles; wCount=$wCount; fFiles=$fFiles; fItems=$fItems; fSkipped=$fSkipped
    pFiles=$pFiles; pCount=$pCount; aFiles=$aFiles; aCount=$aCount
    lFiles=$lFiles; lCount=$lCount; qFiles=$qFiles; qCount=$qCount
    errors=$errors; backedUp=$backedUp; noChange=$noChange
    changedFiles = ($wFiles + $fFiles + $pFiles + $aFiles + $lFiles + $qFiles)
}
}

# ---------------------------------------------------------------------------
# 결과 요약 출력 (미리보기/실제 적용 공용)
# ---------------------------------------------------------------------------
function Show-Summary($st, [bool]$IsPreview) {
    if ($IsPreview) { Write-Head '미리보기 결과 - 아직 아무것도 안 바꿨습니다' }
    else            { Write-Head '작업 완료' }
    if ($doWeight)   { Write-Host "  무게 0 적용            : 파일 $($st.wFiles) 개 / 항목 $($st.wCount) 개" }
    if ($doFlea)     { Write-Host "  플리밴 해제            : 파일 $($st.fFiles) 개 / 아이템 $($st.fItems) 개" }
    if ($st.fSkipped -gt 0) { Write-Host "  플리 제외              : $($st.fSkipped) 개 (핸드북 가격이 없어 값을 만들 수 없음)" -ForegroundColor DarkYellow }
    if ($doPenalty)  { Write-Host "  페널티 중화            : 파일 $($st.pFiles) 개 / 항목 $($st.pCount) 개" }
    if ($doArmorMix) { Write-Host "  방탄복+리그 혼합 허용  : 파일 $($st.aFiles) 개 / 항목 $($st.aCount) 개" }
    if ($doLoyalty)  { Write-Host "  로열티 완화            : 파일 $($st.lFiles) 개 / 트레이더 $($st.lCount) 개" }
    if ($doClothing) { Write-Host "  의상 퀘스트락 해제     : 파일 $($st.qFiles) 개 / 항목 $($st.qCount) 개" }
    Write-Host "  바꿀 게 없던 파일      : $($st.noChange) 개 (이미 적용돼 있거나 해당 항목이 없는 파일)" -ForegroundColor DarkGray
    if ($excluded -gt 0) { Write-Host "  제외 목록              : $excluded 개 파일 건너뜀" -ForegroundColor DarkGray }
    if ($st.errors -gt 0) { Write-Host "  오류                  : $($st.errors) 건" -ForegroundColor Red }
}

# ---------------------------------------------------------------------------
# 미리보기 -> 확인 -> 실제 적용
# ---------------------------------------------------------------------------
if ($dryRun) {
    Write-Head '미리보기 (파일은 절대 건드리지 않습니다)'
    $preview = Invoke-TweakPass $true
    Show-Summary $preview $true
    Write-Host ""
    if ($preview.changedFiles -eq 0) {
        Write-Host " 바뀔 파일이 없습니다. 그냥 종료합니다." -ForegroundColor Yellow
        Read-Host ' 엔터'
        exit
    }
    Write-Host " 위 내용대로 실제 파일에 적용합니다. (적용 전 원본은 자동 백업됩니다)" -ForegroundColor Yellow
    $go = (Read-Host ' 진행할까요? (Y/N)') -match '^[Yy]'
    if (-not $go) {
        Write-Host ' 취소했습니다. 파일은 하나도 안 바뀌었습니다.' -ForegroundColor Yellow
        Read-Host ' 엔터'
        exit
    }
    Write-Host ""
    Write-Head '실제 적용 중'
}

$result = Invoke-TweakPass $false
Show-Summary $result $false
$backedUp = $result.backedUp
Write-Host ""
if ($backedUp -gt 0) {
    Write-Host "  원본 $backedUp 개를 아래에 백업했습니다. 문제가 있으면 다음에 실행할 때" -ForegroundColor DarkGray
    Write-Host "  메인 메뉴 [2] 백업 복원 -> [0] 을 고르면 맨 처음 원본으로 되돌아갑니다." -ForegroundColor DarkGray
    Write-Host "  $BackupDir" -ForegroundColor DarkGray
} else {
    Write-Host "  바뀐 파일이 없어 백업도 만들지 않았습니다." -ForegroundColor DarkGray
}
Write-Host ""
Read-Host ' 엔터를 누르면 종료합니다'
