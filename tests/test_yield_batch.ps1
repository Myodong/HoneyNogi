# 사용자 조작 양보 일괄 적용 (v2.1.7, 2026-09-08) 진리표 + 배선 가드
# 배경: 09-07(카드 설정)·09-08(구역 전환) 실사고로 확정된 기전 - 조작 중 Click-ScreenPoint 가 클릭을
#   버리는데 유한 재시도 루프가 그걸 모른 채 회수/시간을 소진해 정지. 클릭 호출부 138곳 전수 분류
#   (69곳 확정)에서 던전 회차 시작 구간·사냥터·허브 2개를 이 배치로 수정 (Codex: 루프별 재개 위치).
# 검증 단위(Codex 제안): ①시간 보정(허브 - 원래 마감을 넘는 양보 후 예산 보존, 중복 연장 없음)
#   ②급성 루프(한도 초과 반복 양보 후 성공, 대기 중 목표 도달 시 클릭 없음, 커서 실패 유한 종료)
#   ③저수준 계약(Click-ScreenPoint 는 대기하지 않고 취소만 - B1 기각 유지)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing   # 추출 함수의 [System.Drawing.Point] 타입 리터럴 해석용
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @(
    'Invoke-ClickUntil', 'Invoke-VerifiedContentExit', 'Confirm-DifficultySelected',
    'Set-DgOptionDifficulty', 'Resume-DgOptionDifficultyAfterYield', 'Get-KoreanObjectParticle',
    'Invoke-UserYieldWithDeadline', 'Wait-ForResultScreen', 'Get-YieldAdjustedDeadline',
    'Resolve-DgEntryAfterYield', 'Resolve-HtEntryAfterYield', 'Get-InputSkipText', 'Test-HtMissionQuestText',
    'Wait-DgOptionDifficultyPoint', 'Get-FreezeAdjustedDeadline', 'Get-CaptureFailTotalMs')) {
  Invoke-Expression $definition
}
function Test-RunEndedMeanwhile { param($Game, [string]$Kind) return $false }   # 가려진 사이 판이 끝난 때는 test_run_ended_meanwhile 이 봅니다

function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -eq "$Expect") { "OK   {0}: {1}" -f $Name, $Actual }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $Actual, $Expect; $script:fails++ }
}
# 배선 검사용 주석 제거 사본 (여러 섹션이 쓰므로 맨 앞에서 한 번 정의)
# 2026-11-25 (09-20 사후 리뷰의 테스트 지적): 줄 머리가 '#' 인 줄만 버리던 방식은 줄 끝 주석과 블록 주석을 남겨, 코드를 지우고 그 글자를
#   주석에만 남겨도 배선 단언이 통과할 수 있었습니다. 주석 토큰을 같은 길이의 공백으로 바꾸는 공용 Remove-SourceComments 로 통일합니다
#   (이 파일의 주석 제거 사본 넷 모두 - 맨 끝 행이 사본에 주석이 남지 않았는지 봅니다). 줄 수 · 줄 끝은 원문 그대로라 `\s+` · `\r?\n` 으로
#   문장 사이를 잇는 정규식은 그대로 맞지만, 글자 수로 재는 창 `[\s\S]{0,N}` 은 주석 줄이 지워지지 않고 공백으로 남아 거리가 늘어납니다 -
#   그 꼴이던 세 행(생활 메뉴 재시도 · 냥 상인 안전 중지 순서 · 목표 던전 판정)은 문장 순서나 공백 아닌 글자 수로 고쳤습니다.
$workerSource = [IO.File]::ReadAllText($workerPath)
$workerCode = Remove-SourceComments -Text $workerSource

# ---- 공용 모의: 가상 시계 + 입력 경계 ----
$script:vclock = [datetime]'2026-01-01 00:00:00'
function Get-Date { return $script:vclock }
function Start-Sleep {
  param([int]$Milliseconds, [int]$Seconds)
  $ms = $Milliseconds; if ($Seconds) { $ms = $Seconds * 1000 }
  $script:vclock = $script:vclock.AddMilliseconds($ms)
}
function Focus-Game { param($Game) }
function Move-CursorOutsideGame { param($Game) }   # v2.1.7: 양보 재판독 직전 커서 대피 (모의 - 판정에 영향 없음)
function Write-RunLog { param([string]$Message) $script:runLogs += $Message }
function Test-SafeStopDuringCaptureFail {}
function Test-CaptureRecovered { param($Game) return $true }
function Test-UserRecentlyActive {
  if ($script:mockActiveQueue.Count -gt 0) { return [bool]$script:mockActiveQueue.Dequeue() }
  return $false
}
function Wait-UserYieldEnd {
  # 실제 함수와 같은 계약: 양보 시간을 누적 변수에 더함 (가상 시계도 그만큼 전진)
  param($Game, [string]$Context)
  $script:yieldCalls++
  $script:vclock = $script:vclock.AddMilliseconds($script:mockYieldMs)
  $script:userYieldTotalMs = [double]$script:userYieldTotalMs + $script:mockYieldMs; $script:userTouchTotalMs = [double]$script:userTouchTotalMs + $script:mockYieldMs
  if ($script:selectedAfterYield) { $script:selectedNow = $true }
}
function Invoke-MockClickOutcome {
  $outcome = 'performed'
  if ($script:mockClickQueue.Count -gt 0) { $outcome = $script:mockClickQueue.Dequeue() }
  if ($outcome -eq 'performed') {
    $script:lastClickPerformed = $true; $script:lastClickSkipReason = ''; $script:performedCount++
  } else {
    # '까닭' 또는 '까닭:자세한 값'
    $script:lastClickPerformed = $false; $script:lastClickSkipReason, $script:lastClickSkipDetail = $outcome -split ':'
  }
}
function Click-ScreenPoint { param($X, $Y); $script:clickCount++; Invoke-MockClickOutcome }
function Click-GamePoint { param($Game, $ReferenceX, $ReferenceY); $script:clickCount++; Invoke-MockClickOutcome }
function Reset-Mock {
  param([object[]]$ActiveSeq = @(), [string[]]$ClickSeq = @(), [int]$YieldMs = 30000, [object[]]$SelectedSeq = @())
  $script:vclock = [datetime]'2026-01-01 00:00:00'
  $script:mockActiveQueue = New-Object System.Collections.Queue
  foreach ($a in $ActiveSeq) { $script:mockActiveQueue.Enqueue($a) }
  $script:mockClickQueue = New-Object System.Collections.Queue
  foreach ($c in $ClickSeq) { $script:mockClickQueue.Enqueue($c) }
  $script:mockSelectedQueue = New-Object System.Collections.Queue
  foreach ($s in $SelectedSeq) { $script:mockSelectedQueue.Enqueue($s) }
  $script:mockYieldMs = $YieldMs
  $script:yieldCalls = 0; $script:clickCount = 0; $script:performedCount = 0; $script:findCalls = 0
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''
  $script:userYieldTotalMs = [double]0; $script:userTouchTotalMs = [double]0
  $script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0   # 워커가 시작할 때 두는 값 (비어 있으면 '번호가 그대로' 가 늘 거짓이라 안 끝남)
  $script:selectedAfterYield = $false; $script:selectedNow = $false
  $script:runLogs = @()
  $script:fieldQueue = New-Object System.Collections.Queue
}
function Get-LogCount { param([string]$Needle) return @($script:runLogs | Where-Object { $_.Contains($Needle) }).Count }
$script:contentTag = '[던전]'
$game = $null

# ---- 1. Invoke-ClickUntil: 양보 시간만큼 마감 연장 ----
# 20초 상한인데 첫 회전에서 30초 양보 → 연장 없으면 마감 초과 throw, 연장하면 이어서 조건 도달
Reset-Mock -ActiveSeq @($true) -YieldMs 30000
$script:conditionChecks = 0
$threw = $false
try {
  Invoke-ClickUntil -Game $game -Point @(1, 1) -Description '테스트 화면' -TimeoutSeconds 20 `
    -Condition { [void]($script:conditionChecks++); $script:conditionChecks -ge 3 } -SourceCondition { $true }
} catch { $threw = $true }
Assert-Case '허브 ClickUntil: 상한(20초)을 넘는 양보(30초) 후에도 초과 아님(마감 연장)' $threw $false
Assert-Case '허브 ClickUntil: 양보 1회 + 대기 후 클릭 1회' "$($script:yieldCalls)/$($script:performedCount)" '1/1'
# 경합 백업: 게이트 통과 후 클릭이 user-active 로 생략 → 같은 연장 경로 (재클릭 간격 대기 없이 재판독)
Reset-Mock -ClickSeq @('user-active') -YieldMs 30000
$script:conditionChecks = 0
$threw = $false
try {
  Invoke-ClickUntil -Game $game -Point @(1, 1) -Description '테스트 화면' -TimeoutSeconds 20 `
    -Condition { [void]($script:conditionChecks++); $script:conditionChecks -ge 2 } -SourceCondition { $true }
} catch { $threw = $true }
Assert-Case '허브 ClickUntil: 경합 생략 → 대기 후 조건 재확인으로 종료(재클릭 없음)' "$threw/$($script:clickCount)/$($script:performedCount)/$($script:yieldCalls)" 'False/1/0/1'
# 대조: 양보 없이 조건이 영영 거짓이면 기존대로 초과 throw (연장이 무한 대기를 만들지 않음)
Reset-Mock
$threw = $false
try { Invoke-ClickUntil -Game $game -Point @(1, 1) -Description '테스트 화면' -TimeoutSeconds 5 -Condition { $false } -SourceCondition { $true } }
catch { $threw = $true }
Assert-Case '허브 ClickUntil: 양보 없는 조건 미충족은 기존대로 초과 throw' $threw $true
# 캡처 실패로 마감을 새로 잡으면 기준값도 갱신 - 과거 양보(30초)가 새 마감에 또 더해지지 않음
# (더해지면 5초 상한이 35초가 되어 조건 미충족 throw 가 늦어짐 - 가상 시계로 관측)
Reset-Mock -ActiveSeq @($true) -YieldMs 30000
$script:conditionChecks = 0
$script:captureFlip = 0
$threw = $false
try {
  Invoke-ClickUntil -Game $game -Point @(1, 1) -Description '테스트 화면' -TimeoutSeconds 5 `
    -Condition {
      $script:conditionChecks++
      # 2번째 확인부터 캡처 실패 1회 → 마감 재설정 → 복구. 그 뒤 영영 거짓
      if ($script:conditionChecks -eq 2) { $script:screenCaptureFailing = $true }
      if ($script:conditionChecks -eq 3) { $script:screenCaptureFailing = $false }
      $false
    } -SourceCondition { $true }
} catch { $threw = $true }
$elapsedAfterReset = ($script:vclock - [datetime]'2026-01-01 00:00:00').TotalSeconds
# 흐름: 양보 30초(연장) → 확인2 캡처실패 → 마감=지금+5 (기준값 갱신) → 확인3 복구 → 클릭·대기 → 5초 안에 초과.
# 기준값 갱신이 없으면 마감이 +30초 더 늘어 총 경과가 35초를 넘습니다.
Assert-Case '허브 ClickUntil: 캡처 실패 마감 재설정 시 과거 양보 중복 가산 없음(총 경과 < 45초)' ($threw -and $elapsedAfterReset -lt 45) $true

# ---- 2. Invoke-VerifiedContentExit: 40초 상한 + 50초 양보 → 연장으로 필드 증거 도달 ----
function Get-GameOcrText { param($Game) return '' }
function Press-KeyVerified { param($Game, $VirtualKey, $Label) return $true }
function Test-BattleFieldEvidence {
  param($Game)
  if ($script:fieldQueue.Count -gt 0) { return [bool]$script:fieldQueue.Dequeue() }
  return $false
}
Reset-Mock -ActiveSeq @($true) -YieldMs 50000
foreach ($f in @($false, $true, $true)) { $script:fieldQueue.Enqueue($f) }
$script:reclickCalls = 0
$exitOk = Invoke-VerifiedContentExit -Game $game -TimeoutSeconds 40 -ReclickIfSource { $script:reclickCalls++ }
Assert-Case '허브 VerifiedExit: 상한(40초)을 넘는 양보(50초) 뒤 필드 증거 2연속으로 성공' $exitOk $true
Assert-Case '허브 VerifiedExit: 양보 중 재클릭 없음(양보 1회, 재클릭 0회)' "$($script:yieldCalls)/$($script:reclickCalls)" '1/0'
# 대조: 양보 없이 증거가 영영 없으면 기존대로 $false
Reset-Mock
$exitOk = Invoke-VerifiedContentExit -Game $game -TimeoutSeconds 5 -ReclickIfSource { $script:reclickCalls++ }
Assert-Case '허브 VerifiedExit: 양보 없는 증거 부재는 기존대로 실패 반환' $exitOk $false
# 2b. '계속하시겠습니까' 팝업의 나가기(Space)가 사용자 시간으로 물러나면('user-active') 기다린 만큼 40초를 늦춥니다. 예전에는 옆 창에 글을 쓰는 동안 40초를 다 써
#     다 끝난 판이 '회차로 세지 않고 정지' 가 됐습니다. 앞으로 못 올린 것('not-foreground')은 지금처럼 40초를 씁니다 (2026-12-27 '다른 창' 설계 나42).
#     키는 FreeAfter 초가 지나야 나갑니다. 값 = 나감/기다린 횟수/보낸 Space
function Get-GameOcrText { param($Game) if ($script:popupOpen) { return '던전 탐험을 계속하시겠습니까?' }; return '' }
function Press-KeyVerified {
  param($Game, $VirtualKey, $Label)
  if ($script:vclock -ge $script:keyFreeAt) {
    $script:lastKeyPerformed = $true; $script:lastKeySkipReason = ''; $script:keysSent++; $script:popupOpen = $false
    return $true
  }
  $script:lastKeyPerformed = $false; $script:lastKeySkipReason = $script:keyHoldReason
  return $false
}
foreach ($popupCase in @(
    @{ Name = '사용자 시간이 60초 이어짐 → 한 번 기다린 뒤 보내고 나감'; Reason = 'user-active'; FreeAfter = 60; Expect = 'True/1/1' },
    @{ Name = '앞으로 못 올림이 10초 이어짐 → 기다리지 않고 40초 안에서 보냄'; Reason = 'not-foreground'; FreeAfter = 10; Expect = 'True/0/1' },
    @{ Name = '앞으로 못 올림이 계속됨 → 지금처럼 40초 뒤 실패'; Reason = 'not-foreground'; FreeAfter = 600; Expect = 'False/0/0' })) {
  Reset-Mock -YieldMs 60000
  $script:fieldQueue.Enqueue($true); $script:fieldQueue.Enqueue($true)
  $script:popupOpen = $true; $script:keysSent = 0; $script:keyHoldReason = $popupCase.Reason
  $script:keyFreeAt = ([datetime]'2026-01-01 00:00:00').AddSeconds($popupCase.FreeAfter)
  $exitOk = Invoke-VerifiedContentExit -Game $game -TimeoutSeconds 40 -ReclickIfSource { }
  Assert-Case ('허브 VerifiedExit 팝업: {0}' -f $popupCase.Name) "$exitOk/$($script:yieldCalls)/$($script:keysSent)" $popupCase.Expect
}
function Get-GameOcrText { param($Game) return '' }
function Press-KeyVerified { param($Game, $VirtualKey, $Label) return $true }

# ---- 3. Confirm-DifficultySelected: 재클릭 루프 양보 (같은 좌표 계약 유지) ----
function Test-DifficultySelectedAt {
  param($Game, $ScreenPoint)
  if ($script:selectedNow) { return $true }
  if ($script:mockSelectedQueue.Count -gt 0) { return [bool]$script:mockSelectedQueue.Dequeue() }
  return $false
}
$script:lastPillProbe = ''
# 3a. 조작 4회전(3회 상한 초과) → 시도 미소모로 기다렸다가 클릭 1회 → 다음 확인에서 선택
#     (v2.1.7: 양보 게이트가 선택 확인보다 **앞** - 옛 좌표를 성공으로 인정하지 않기 위함, Codex P1)
Reset-Mock -ActiveSeq @($true, $true, $true, $true) -SelectedSeq @($false, $true)
$ok = Confirm-DifficultySelected -Game $game -ClickPoint @{ X = 1; Y = 2 } -Label '어려움'
Assert-Case '난이도 확인: 조작 4회전 후 성공(tryNo 미소모)' "$ok/$($script:yieldCalls)/$($script:performedCount)" 'True/4/1'
# 3b. 경합 생략(user-active) 도 미소모
Reset-Mock -ClickSeq @('user-active') -SelectedSeq @($false, $false, $true)
$ok = Confirm-DifficultySelected -Game $game -ClickPoint @{ X = 1; Y = 2 } -Label '어려움'
Assert-Case '난이도 확인: 경합 생략 → 대기 후 재클릭 성공(호출 2·실제 1)' "$ok/$($script:clickCount)/$($script:performedCount)" 'True/2/1'
# 3c. 커서 미확인은 기존대로 유한 소모 → 3회 후 $false, 양보 없음
Reset-Mock -ClickSeq @('cursor-not-ready', 'cursor-not-ready')
$ok = Confirm-DifficultySelected -Game $game -ClickPoint @{ X = 1; Y = 2 } -Label '어려움'
Assert-Case '난이도 확인: 커서 미확인 2회는 소모 → 실패 반환, 양보 0' "$ok/$($script:yieldCalls)" 'False/0'

# ---- 4. Set-DgOptionDifficulty: 확정 클릭 전/재전송/최종 재클릭의 양보 재개 ----
$rgDgOptDifficulty = @(0, 0, 10, 10)
$dgOptHardX = 0
# 2026-12-31: 글자 찾기가 30초까지 다시 읽는 고리(Wait-DgOptionDifficultyPoint)가 됐습니다. 그 고리도 원문을 돌리고 그림 찍기만 비웁니다 - 첫 판독에 찾으면 조작 확인을 부르지 않으므로
#   아래 4a ~ 4e 의 기대값은 예전 그대로입니다. 고리 자체는 test_dg_option_pill_wait 가 봅니다
$dgOptPillWaitSeconds = 30; $script:captureFailTotalMs = 0; $script:captureFailSerial = 0; $script:captureFailingSince = $null
function Save-DgPillMissDiagnostics { param($Game, $Context) }
function Find-DgDifficultyPoint { param($Game, $Region, $Label, $HardX); $script:findCalls++; return @{ X = 5; Y = 6 } }
function Read-DgTitleText { param($Game) return '페카고분 1층 1구역' }
# 4a. 확정 클릭 전 양보 - 대기 중 사용자가 골라 둠 → 재탐색 후 선확인으로 클릭 없이 성공
Reset-Mock -ActiveSeq @($true) -SelectedSeq @($false, $false, $false, $false, $false)
$script:selectedAfterYield = $true
$ok = Set-DgOptionDifficulty -Game $game -Label '어려움'
Assert-Case '옵션 난이도: 확정 전 양보 + 대기 중 선택됨 → 클릭 0·재탐색 1' "$ok/$($script:clickCount)/$($script:findCalls)" 'True/0/2'
Assert-Case '옵션 난이도: 양보 후 재확인 로그' (Get-LogCount '클릭 생략 (양보 후 재확인)') 1
# 4b. 재전송 루프: 경합 생략 3회 연속(2회 상한 초과)이어도 미소모 → 재탐색 후 전송 성공
Reset-Mock -ClickSeq @('user-active', 'user-active', 'user-active') -SelectedSeq @($false, $false, $false, $false, $false, $false, $false, $false, $true)
$ok = Set-DgOptionDifficulty -Game $game -Label '어려움'
Assert-Case '옵션 난이도: 재전송 경합 3회 → 미소모·재탐색 후 성공(호출 4·실제 1·재탐색 4)' "$ok/$($script:clickCount)/$($script:performedCount)/$($script:findCalls)" 'True/4/1/4'
Assert-Case '옵션 난이도: 끝내 눌렸으면 확정 클릭 줄 1' (Get-LogCount '확정 클릭 (옵션 화면)') 1
# 4b-2. 두 번 물러난 뒤 커서 미확인 (2026-12-28): 물러난 것은 횟수에 안 세므로 재전송이 남아 있어, 한 번 더 보내 누릅니다. 횟수를 돌려주는 줄이 없으면 여기서 횟수가 다해 못 누른 채 고리를 나갑니다.
#       4b 로는 안 드러납니다 - 고리 조건에 'user-active' 를 더한 뒤로(2026-12-27) 물러나기만 이어지면 횟수와 상관없이 돕니다. 값 = 결과/호출/실제/자리 찾기/확정 클릭 줄
Reset-Mock -ClickSeq @('user-active', 'user-active', 'cursor-not-ready') -SelectedSeq @((@($false) * 7) + $true)
$ok = Set-DgOptionDifficulty -Game $game -Label '어려움'
Assert-Case '옵션 난이도: 두 번 물러난 뒤 커서 미확인 → 물러난 것은 횟수에 안 세고 한 번 더 재전송해 누름' "$ok/$($script:clickCount)/$($script:performedCount)/$($script:findCalls)/$(Get-LogCount '확정 클릭 (옵션 화면)')" 'True/4/1/3/1'
# 4c. 커서 미확인 재전송은 기존 2회 상한 유지 (재탐색 없음)
Reset-Mock -ClickSeq @('cursor-not-ready', 'cursor-not-ready', 'cursor-not-ready', 'cursor-not-ready') -SelectedSeq @($false, $false, $false, $false, $false)
$ok = Set-DgOptionDifficulty -Game $game -Label '어려움'
Assert-Case '옵션 난이도: 커서 미확인 재전송은 2회 상한(확정 1+재전송 2+최종 1 = 호출 4)' "$ok/$($script:clickCount)/$($script:findCalls)" 'False/4/1'
Assert-Case "옵션 난이도: 한 번도 못 눌렀으면 확정 클릭 줄 0 (2026-12-27 '다른 창' 설계 나40 - 예전에는 못 눌러도 적었음)" (Get-LogCount '확정 클릭 (옵션 화면)') 0
# 4c-2. 커서 미확인 두 번 뒤 마지막 재전송이 물러남 (바로 앞의 제목 판독에서 다른 창이 걷히기를 기다렸거나 게임 창을 다시 맞춤): 횟수에 세지 않고 자리부터 다시 찾습니다 (2026-12-27).
#       예전에는 고리가 횟수로 끝나 옛 자리 5,6 의 색을 보고 그 자리를 눌렀습니다. 다시 찾은 자리는 7,8 이고, 그 자리를 눌러야 골라집니다. 값 = 결과/기다림/자리 찾기/눌린 자리
& {
  function Find-DgDifficultyPoint { param($Game, $Region, $Label, $HardX); $script:findCalls++; if ($script:findCalls -ge 2) { return @{ X = 7; Y = 8 } }; return @{ X = 5; Y = 6 } }
  function Click-ScreenPoint { param($X, $Y); $script:clickCount++; Invoke-MockClickOutcome; if ($script:lastClickPerformed) { $script:clickedAt += "$X,$Y" } }
  function Test-DifficultySelectedAt { param($Game, $ScreenPoint) return ($ScreenPoint.X -eq 7 -and $script:clickedAt -contains '7,8') }
  Reset-Mock -ClickSeq @('cursor-not-ready', 'cursor-not-ready', 'user-active:stale-read'); $script:clickedAt = @()
  $ok = Set-DgOptionDifficulty -Game $game -Label '어려움'
  Assert-Case '옵션 난이도: 커서 미확인 두 번 뒤 마지막 재전송이 물러남 → 다시 찾은 자리를 누름' "$ok/$($script:yieldCalls)/$($script:findCalls)/$($script:clickedAt -join ' ')" 'True/1/2/7,8'
  # 4c-3. 첫 누르기가 커서 미확인이고, 재전송 앞의 제목 판독이 기다렸거나 창을 맞췄는데 그 제목을 못 읽음: 고리를 나가지 않고 자리부터 다시 찾습니다.
  #       바뀐 창에서 옛 자리 5,6 에는 다른 알약의 밝은 테두리가 있어 '골라짐' 으로 보입니다 - 예전에는 한 번도 안 누르고 성공을 돌려줬습니다
  function Click-ScreenPoint {
    param($X, $Y)
    $script:clickCount++
    if ($script:clickHoldAfterWait) { $script:clickHoldAfterWait = $false; $script:lastClickPerformed = $false; $script:lastClickSkipReason = 'user-active'; $script:lastClickSkipDetail = 'stale-read'; return }
    Invoke-MockClickOutcome; if ($script:lastClickPerformed) { $script:clickedAt += "$X,$Y" }
  }
  function Read-DgTitleText { param($Game) $script:titleReads++; $script:clickHoldAfterWait = $true; return '' }
  function Test-DifficultySelectedAt { param($Game, $ScreenPoint) if ($ScreenPoint.X -eq 5) { return ($script:titleReads -gt 0) }; return ($script:clickedAt -contains '7,8') }
  Reset-Mock -ClickSeq @('cursor-not-ready'); $script:clickedAt = @(); $script:titleReads = 0; $script:clickHoldAfterWait = $false
  $ok = Set-DgOptionDifficulty -Game $game -Label '어려움'
  Assert-Case '옵션 난이도: 제목을 읽다가 기다렸는데 못 읽음 → 옛 자리의 색을 보지 않고 다시 찾은 자리를 누름' "$ok/$($script:yieldCalls)/$($script:findCalls)/$($script:clickedAt -join ' ')" 'True/1/2/7,8'
  # 4c-4. 기다린 적 없이 제목만 사라졌으면 예전처럼 재전송을 그만두고 확인으로 갑니다. 값 = 결과/기다림/자리 찾기/눌린 자리/확정 클릭 줄 (재전송으로 눌렀으면 그 줄이 1)
  function Read-DgTitleText { param($Game) $script:titleReads++; return '' }
  function Test-DifficultySelectedAt { param($Game, $ScreenPoint) return ($script:clickedAt -contains '5,6') }
  Reset-Mock -ClickSeq @('cursor-not-ready'); $script:clickedAt = @(); $script:titleReads = 0; $script:clickHoldAfterWait = $false
  $ok = Set-DgOptionDifficulty -Game $game -Label '어려움'
  Assert-Case '옵션 난이도: 기다린 적 없이 제목이 사라짐 → 재전송하지 않고 확인과 최종 재클릭으로' "$ok/$($script:yieldCalls)/$($script:findCalls)/$($script:clickedAt -join ' ')/$(Get-LogCount '확정 클릭 (옵션 화면)')" 'True/0/1/5,6/0'
}
# 4d. 최종 재클릭 전 양보 - 대기 중 선택됨 → 재클릭 없이 성공
Reset-Mock -ActiveSeq @($false, $true) -SelectedSeq @($false, $false, $false, $false, $false, $false, $false, $false)
$script:selectedAfterYield = $true
$ok = Set-DgOptionDifficulty -Game $game -Label '어려움'
Assert-Case '옵션 난이도: 최종 재클릭 전 양보 + 선택됨 → 확정 클릭 1회뿐' "$ok/$($script:performedCount)" 'True/1'
Assert-Case '옵션 난이도: 최종 재클릭 생략 로그' (Get-LogCount '재클릭 생략, 옵션 화면') 1
# 4d-2. 최종 재클릭이 물러나면(게이트를 지난 뒤 손을 댐) 손이 쉬고 있어도 기다린 뒤 자리부터 다시 찾습니다. 예전에는 쉬지 않고 옛 자리를 되풀이해 눌렀습니다
#       (2026-12-27 '다른 창' 설계 나26). 선택 확인 = 앞 5 · 첫 클릭 뒤 3 · 다시 찾은 뒤 1 · 재클릭 뒤 1. 값 = 결과/기다림/자리 찾기/눌린 자리
#       처음 찾은 자리는 5,6 · 다시 찾은 자리는 7,8 - 같은 자리를 주면 옛 자리를 눌러도 통과합니다
& {
  function Find-DgDifficultyPoint { param($Game, $Region, $Label, $HardX); $script:findCalls++; if ($script:findCalls -ge 2) { return @{ X = 7; Y = 8 } }; return @{ X = 5; Y = 6 } }
  function Click-ScreenPoint { param($X, $Y); $script:clickCount++; Invoke-MockClickOutcome; if ($script:lastClickPerformed) { $script:clickedAt += "$X,$Y" } }
  Reset-Mock -ClickSeq @('performed', 'user-active', 'performed') -SelectedSeq @((@($false) * 9) + $true); $script:clickedAt = @()
  $ok = Set-DgOptionDifficulty -Game $game -Label '어려움'
  Assert-Case '옵션 난이도: 최종 재클릭이 물러남 → 한 번 기다리고 다시 찾은 자리를 누름' "$ok/$($script:yieldCalls)/$($script:findCalls)/$($script:clickedAt -join ' ')" 'True/1/2/5,6 7,8'
  # 4d-3. 다시 찾았을 때 이미 골라져 있으면(기다리는 사이 사용자가 고름) 누르지 않음. 값 = 결과/기다림/누르려 한 수/눌린 자리
  Reset-Mock -ClickSeq @('performed', 'user-active') -SelectedSeq @((@($false) * 8) + $true); $script:clickedAt = @()
  $ok = Set-DgOptionDifficulty -Game $game -Label '어려움'
  Assert-Case '옵션 난이도: 최종 재클릭이 물러난 뒤 이미 골라져 있음 → 더 누르지 않음' "$ok/$($script:yieldCalls)/$($script:clickCount)/$($script:clickedAt -join ' ')" 'True/1/2/5,6'
}
# 4e. 양보 후 재탐색 실패 = fail-closed (옛 좌표 클릭 금지)
function Find-DgDifficultyPoint { param($Game, $Region, $Label, $HardX); $script:findCalls++; if ($script:findCalls -ge 2) { return $null }; return @{ X = 5; Y = 6 } }
Reset-Mock -ActiveSeq @($true) -SelectedSeq @($false, $false, $false, $false, $false)
$ok = Set-DgOptionDifficulty -Game $game -Label '어려움'
Assert-Case '옵션 난이도: 양보 후 재탐색 실패 → 클릭 없이 실패 반환' "$ok/$($script:clickCount)" 'False/0'
# 4f. 사냥터 난이도 정정: 누르기가 물러나면 기다린 뒤 글자부터 다시 찾아 그 자리를 누릅니다 (나26). 흐름 안의 if 문이라 워커에서 그대로 잘라 돌립니다.
#     처음 자리는 10,20 · 다시 찾은 자리는 30,40. 값 = 확인됨/기다림/자리 찾기/눌린 자리
$workerAstForHunt = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
$huntFixIfs = @($workerAstForHunt.FindAll({ param($node) $node -is [System.Management.Automation.Language.IfStatementAst] }, $true) |
    Where-Object { ($_.Clauses[0].Item1.Extent.Text -ceq '-not $htDiffConfirmed') -and $_.Extent.Text.Contains('정정') })
Assert-Case '사냥터 난이도 정정: 잘라 낼 if 문 1곳' $huntFixIfs.Count 1
if ($huntFixIfs.Count -eq 1) {
  $huntFixBlock = [scriptblock]::Create($huntFixIfs[0].Extent.Text)
  function Invoke-HuntDifficultyFix {
    param([string[]]$ClickSeq, [string]$EntryHidden = '', [bool]$SelectedAfterYield = $false)
    # 가짜는 이 함수 안에만 있습니다 - 뒤의 단이 쓰는 같은 이름의 가짜를 안 바꿈
    # 첫 화면의 단추: 'touching' = 물러난 뒤 기다리기 전까지 사용자의 커서가 덮음 / 'gone' = 기다리는 사이 다른 화면으로 넘어감 / 빈 값 = 늘 보임
    function Find-HtEntryButtonPoint {
      param($Game)
      if (($EntryHidden -eq 'touching') -and ($script:clickCount -gt 0) -and ($script:yieldCalls -eq 0)) { return $null }
      if (($EntryHidden -eq 'gone') -and ($script:yieldCalls -gt 0)) { return $null }
      return @{ X = 1; Y = 1 }
    }
    function Find-GameTextPoint { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $SearchText, $Scale, $ExactText) $script:findCalls++; return @{ X = 30; Y = 40 } }
    function Confirm-DifficultySelected { param($Game, $ClickPoint, $Label, $RefindPoint) return $true }
    function Click-ScreenPoint { param($X, $Y) $script:clickCount++; Invoke-MockClickOutcome; if ($script:lastClickPerformed) { $script:clickedAt += "$X,$Y" } }
    Reset-Mock -ClickSeq $ClickSeq
    $script:clickedAt = @(); $script:selectedAfterYield = $SelectedAfterYield   # 참 = 기다린 뒤 그 자리의 색이 '선택됨'
    $htDifficulty = '어려움'; $difficultySearch = '어려움'; $difficultyKey = '어려움'; $rgHtDifficulty = @(0, 0, 10, 10)
    $difficultyPoint = @{ X = 10; Y = 20 }; $htDiffConfirmed = $false
    . $huntFixBlock
    return ('{0}/{1}/{2}/{3}' -f $htDiffConfirmed, $script:yieldCalls, $script:findCalls, ($script:clickedAt -join ' '))
  }
  Assert-Case '사냥터 난이도 정정: 그냥 눌리면 지금과 같음' (Invoke-HuntDifficultyFix -ClickSeq @('performed')) 'True/0/0/10,20'
  Assert-Case '사냥터 난이도 정정: 물러나면 기다린 뒤 다시 찾은 자리를 누름' (Invoke-HuntDifficultyFix -ClickSeq @('user-active', 'performed')) 'True/1/1/30,40'
  Assert-Case '사냥터 난이도 정정: 커서 미확인은 지금처럼 한 번으로 끝' (Invoke-HuntDifficultyFix -ClickSeq @('cursor-not-ready')) 'False/0/0/'
  Assert-Case '사냥터 난이도 정정: 물러난 때 커서가 첫 화면의 단추를 덮고 있어도 기다린 뒤 보고 누름 (멈추지 않음)' `
    (Invoke-HuntDifficultyFix -ClickSeq @('user-active', 'performed') -EntryHidden 'touching') 'True/1/1/30,40'
  Assert-Case '사냥터 난이도 정정: 기다리는 사이 다른 화면으로 넘어갔으면 글자를 찾지도 누르지도 않음' `
    (Invoke-HuntDifficultyFix -ClickSeq @('user-active', 'performed') -EntryHidden 'gone') 'False/1/0/'
  # 난이도 글자와 색은 다른 화면(던전 옵션)에도 있습니다. 첫 화면이 아닌데 그것만 보고 '고름' 으로 정하면 다른 화면에서 이어 갑니다 (2026-12-27 구현 리뷰)
  Assert-Case '사냥터 난이도 정정: 다른 화면인데 글자와 색이 맞아 보여도 고른 것으로 안 침' `
    (Invoke-HuntDifficultyFix -ClickSeq @('user-active', 'performed') -EntryHidden 'gone' -SelectedAfterYield $true) 'False/1/0/'
  Assert-Case '사냥터 난이도 정정: 첫 화면 그대로이고 기다리는 사이 사용자가 골라 두었으면 누르지 않고 고른 것으로 침' `
    (Invoke-HuntDifficultyFix -ClickSeq @('user-active', 'performed') -SelectedAfterYield $true) 'True/1/1/'
}

# ---- 4a-2. 클리어 화면 터치 두 곳(던전 · 사냥터): 눌렸을 때만 '화면 터치' 로 끝남 (2026-12-27 '다른 창' 설계 나40) ----
# 던전 줄의 앞부분은 패널이 '클리어 완료' 로 바꿔 보여 주므로 못 눌렀을 때도 남습니다. 흐름 안의 if 문이라 워커에서 그대로 잘라 돌립니다
$clearTouchIfs = @($workerAstForHunt.FindAll({ param($node) $node -is [System.Management.Automation.Language.IfStatementAst] }, $true) |
    Where-Object { ($_.Clauses[0].Item1.Extent.Text -ceq '$clearOutcome -eq ''clear''') -and ($_.Extent.Text.Contains('던전 클리어 - 화면 터치') -or $_.Extent.Text.Contains('사냥 완료 - 화면 터치')) })
Assert-Case '클리어 터치: 잘라 낼 if 문 2곳 (던전 · 사냥터)' $clearTouchIfs.Count 2
if ($clearTouchIfs.Count -eq 2) {
  $clearTouchHeads = @('[심층] 던전 클리어 - 화면 터치', '[사냥터] 사냥 완료 - 화면 터치')
  foreach ($touchIndex in 0, 1) {
    $clearTouchBlock = [scriptblock]::Create($clearTouchIfs[$touchIndex].Extent.Text)
    foreach ($touchRow in @(
        @{ Click = 'performed'; Tail = '' },
        @{ Click = 'user-active:covered'; Tail = '를 건너뜀 (다른 창에 가려짐) - 결과 화면 대기 중 다시 누릅니다' },
        @{ Click = 'user-active:touching'; Tail = '를 건너뜀 (사용자 조작) - 결과 화면 대기 중 다시 누릅니다' },
        @{ Click = 'cursor-not-ready:covered'; Tail = '를 건너뜀 (커서 미확인) - 결과 화면 대기 중 다시 누릅니다' })) {
      Reset-Mock -ClickSeq @($touchRow.Click)
      $script:contentTag = '[심층]'; $ptClearCenter = @(636, 400); $clearOutcome = 'clear'
      . $clearTouchBlock
      Assert-Case ("클리어 터치 {0} '{1}'" -f $(if ($touchIndex) { '사냥터' } else { '던전' }), $touchRow.Click) "$($script:clickCount)/$($script:runLogs -join ' / ')" "1/$($clearTouchHeads[$touchIndex])$($touchRow.Tail)"
    }
  }
  $script:contentTag = '[던전]'
}

# ---- 4b. 결과 화면 대기(Wait-ForResultScreen, 90초) + 마감 연장 헬퍼 (2026-09-08 18:16 실기 후 추가) ----
$rgCutsceneTop = @(0, 0, 10, 10); $rgDgLootReveal = @(0, 0, 10, 10); $ptClearCenter = @(636, 400)
function Find-GameTextPoint { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $SearchText, $Scale, $ExactText) return $null }
function Test-DungeonClearPrompt {
  param($Game)
  if ($script:mockPromptQueue.Count -gt 0) { return [bool]$script:mockPromptQueue.Dequeue() }
  return $false
}
function Close-NetworkUnstablePopup { param($Game, $LogPrefix) return $false }
function Close-CurrencyOverviewScreen { param($Game) return $false }
function Close-WeeklyCoopResetPopup { param($Game, $LogPrefix) return $false }
function Close-CoopMissionBoardScreen { param($Game, $LogPrefix) return $false }
$script:mockPromptQueue = New-Object System.Collections.Queue
# 헬퍼: 양보 차분만큼 마감 연장, 두 번째 호출(새 양보 0)은 연장 0
Reset-Mock -ActiveSeq @($true) -YieldMs 30000
$dl = [datetime]'2026-01-01 00:00:40'; $seen = [double]0
Invoke-UserYieldWithDeadline -Game $game -Context '테스트' -Deadline ([ref]$dl) -SeenYieldMs ([ref]$seen)
$firstDl = $dl
$script:mockYieldMs = 0   # 두 번째 호출은 새 양보 없음(실제 Wait 는 유휴면 즉시 반환) - 차분 0 이어야 함
Invoke-UserYieldWithDeadline -Game $game -Context '테스트' -Deadline ([ref]$dl) -SeenYieldMs ([ref]$seen)
Assert-Case '헬퍼: 양보 30초 → 마감 +30초, 재호출(새 양보 없음)은 +0' "$(($firstDl - [datetime]'2026-01-01 00:00:40').TotalSeconds)/$(($dl - $firstDl).TotalSeconds)" '30/0'
# R1. 90초 상한, 첫 회전 양보 100초 → 연장으로 이어서 반복 버튼 발견 (연장 없으면 throw)
Reset-Mock -ActiveSeq @($true) -YieldMs 100000
$script:mockPromptQueue = New-Object System.Collections.Queue
$script:retryCalls = 0
$threw = $false
try { $rp = Wait-ForResultScreen -Game $game -MissingMessage '결과 없음' -FindRetryButton { $script:retryCalls++; if ($script:retryCalls -ge 2) { @{ X = 1; Y = 1 } } else { $null } } }
catch { $threw = $true }
Assert-Case '결과 대기: 상한(90초)을 넘는 양보(100초) 후에도 반복 버튼 도달(마감 연장)' "$threw/$($script:yieldCalls)/$($null -ne $rp)" 'False/1/True'
# R2. 클리어 재터치가 경합으로 생략(user-active) → 대기 후 서두부터 → '다시 터치' 로그 없음
Reset-Mock -ClickSeq @('user-active') -YieldMs 5000
$script:mockPromptQueue = New-Object System.Collections.Queue; $script:mockPromptQueue.Enqueue($true)
$script:retryCalls = 0
$rp = Wait-ForResultScreen -Game $game -MissingMessage '결과 없음' -FindRetryButton { $script:retryCalls++; if ($script:retryCalls -ge 1) { @{ X = 1; Y = 1 } } else { $null } }
Assert-Case '결과 대기: 재터치 경합 생략 → 양보 1·실제 클릭 0·거짓 터치 로그 0' "$($script:yieldCalls)/$($script:performedCount)/$(Get-LogCount '클리어 화면이 남아 있어 다시 터치')" '1/0/0'
# R3. 커서 미확인 재터치는 기존대로 건너뜀 로그 + 다음 감지 (양보 없음)
Reset-Mock -ClickSeq @('cursor-not-ready')
$script:mockPromptQueue = New-Object System.Collections.Queue; $script:mockPromptQueue.Enqueue($true)
$script:retryCalls = 0
$rp = Wait-ForResultScreen -Game $game -MissingMessage '결과 없음' -FindRetryButton { $script:retryCalls++; if ($script:retryCalls -ge 1) { @{ X = 1; Y = 1 } } else { $null } }
Assert-Case '결과 대기: 커서 미확인 재터치 → 건너뜀 로그 1·양보 0' "$(Get-LogCount '클리어 화면 재터치를 건너뜀 (커서 미확인)')/$($script:yieldCalls)" '1/0'
# R5. 판독 헬퍼 안의 커서 대피 양보(이 루프 코드가 부르지 않는 곳)도 만료 판정에 반영 (반박 검토 major):
#     Close-NetworkUnstablePopup 모의가 첫 호출에서 '커서 대피 양보 100초'처럼 누적 변수만 올리고 시계를
#     전진 → while 조건의 Get-YieldAdjustedDeadline 이 반영해야 90초 상한을 넘겨도 반복 버튼에 도달
function Close-NetworkUnstablePopup {
  param($Game, $LogPrefix)
  if (-not $script:helperYieldDone) {
    $script:helperYieldDone = $true
    $script:vclock = $script:vclock.AddMilliseconds(100000)
    $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 100000; $script:userTouchTotalMs = [double]$script:userTouchTotalMs + 100000
  }
  return $false
}
Reset-Mock
$script:helperYieldDone = $false
$script:mockPromptQueue = New-Object System.Collections.Queue
$script:retryCalls = 0
$threw = $false
try { $rp = Wait-ForResultScreen -Game $game -MissingMessage '결과 없음' -FindRetryButton { $script:retryCalls++; if ($script:retryCalls -ge 2) { @{ X = 1; Y = 1 } } else { $null } } }
catch { $threw = $true }
Assert-Case '결과 대기: 판독 헬퍼 안 커서 대피 양보(100초)도 만료 판정에 반영돼 도달' "$threw/$($null -ne $rp)/$($script:yieldCalls)" 'False/True/0'
function Close-NetworkUnstablePopup { param($Game, $LogPrefix) return $false }
# 헬퍼 단위: 차분 반영 1회 + 재호출 0 + 반환값이 갱신된 마감
$script:userYieldTotalMs = [double]25000
$dl2 = [datetime]'2026-01-01 00:01:00'; $seen2 = [double]5000
$ret = Get-YieldAdjustedDeadline -Deadline ([ref]$dl2) -SeenYieldMs ([ref]$seen2)
$ret2 = Get-YieldAdjustedDeadline -Deadline ([ref]$dl2) -SeenYieldMs ([ref]$seen2)
Assert-Case '만료 판정 헬퍼: 차분 20초 반영 → +20, 재호출 +0, 반환 = 갱신 마감' "$(($ret - [datetime]'2026-01-01 00:01:00').TotalSeconds)/$(($ret2 - $ret).TotalSeconds)/$($seen2)" '20/0/25000'
# R4. 양보 없이 끝내 못 찾으면 기존대로 throw (연장이 무한 대기를 만들지 않음)
Reset-Mock
$script:mockPromptQueue = New-Object System.Collections.Queue
$threw = $false
try { [void](Wait-ForResultScreen -Game $game -MissingMessage '결과 없음' -FindRetryButton { $null }) } catch { $threw = $true }
Assert-Case '결과 대기: 양보 없는 미발견은 기존대로 throw' $threw $true
# 배선: 다음 층·다시 하기 루프
Assert-Case "배선: '다음 층으로' 대기 루프 양보 2곳(서두 게이트+재클릭 경합) + 초기 클릭 양보 후 재탐색" `
  (([regex]::Matches($workerCode, "Invoke-UserYieldWithDeadline -Game \`$Game -Context `"'다음 층으로' 전환 대기`"").Count -eq 3) -and
   ($workerCode -match "Wait-UserYieldEnd -Game \`$Game -Context `"'다음 층으로' 클릭`"\s+\`$yieldedBeforeRetry = \`$true\s+\`$nextFloorPoint = Find-DgNextFloorButtonPoint")) 'True'
Assert-Case "배선: '다시 하기' 복귀 루프 양보 2곳 + 초기 클릭 양보 후 재탐색(못 찾으면 고정 좌표 강행 금지)" `
  (([regex]::Matches($workerCode, "Invoke-UserYieldWithDeadline -Game \`$Game -Context `"'다시 하기' 복귀 대기`"").Count -eq 4) -and
   ($workerCode -match "Wait-UserYieldEnd -Game \`$Game -Context `"'다시 하기' 클릭`"\s+\`$dgRetryPoint = Find-DgRetryButtonPoint") -and
   ($workerCode.Contains('$dgRetryClickSkipped = $true'))) 'True'
Assert-Case '배선: 결과 화면 대기 루프 양보 4곳(서두 게이트 + 컷신/재터치/전리품 경합)' `
  ([regex]::Matches($workerCode, "Invoke-UserYieldWithDeadline -Game \`$Game -Context '결과 화면 대기'").Count) 4
# 반박 검토 반영: 5개 시간 상한 루프의 만료 판정이 전부 누적 양보를 반영 (ClickUntil 외·내부 while 2 +
# VerifiedExit + 결과 화면 + 다음 층 + 다시 하기 = 6 조건식)
# 09-08 어비스 배치 +3: Return-ToAbyssSelection(60초) + 이동하기 2곳(30초) / +1: 사냥터 첫 화면 복귀(40초)
# 2026-09-09 +1: Wait-ForScreen (Codex P2 - Condition 안의 팝업 스윕이 판독 직전 커서 대피를
#   부르고 그 양보가 상한 없는데 마감에서 빠지지 않아, 양보 뒤 스윕이 팝업을 닫아 Condition 이
#   거짓이 된 회전에서 시간 초과 throw → 코드 1 + 자동 재시도 소모였음)
# 2026-09-13 +1: 마지막 판 '나가기' 필드 복귀 확인(40초) - 취소된 클릭·Space·wait 경로의 양보가 마감에서 빠지던 자리
# 2026-09-21 -1: Return-ToAbyssSelection 의 만료 판정이 while 조건에서 본문 `if (-not 캡처실패 -and (Get-Date) -ge (Get-YieldAdjustedDeadline …)) { break }`
#   로 옮겨감(마감 직전 캡처 실패가 동결 처리 전에 throw 로 새던 경계 - 구현 리뷰 P2). 양보 반영은 그대로이고 그 형태는
#   test_abyss_screen_signatures 가 단언합니다. 아래 패턴은 '-lt' 형만 세므로 11.
# 2026-12-27 +1: 카드를 누른 뒤 소모량 표시가 따라오기를 기다리는 16초(Wait-DgTributeCostSettles 의 do { } while - '다른 창' 설계 나3)
Assert-Case '배선: 시간 상한 루프 만료 판정 12곳이 while 조건의 Get-YieldAdjustedDeadline 경유 (+ 어비스 복귀 루프는 본문 -ge 형)' `
  ([regex]::Matches($workerCode, '-lt \(Get-YieldAdjustedDeadline -Deadline \(\[ref\]\$\w+\) -SeenYieldMs \(\[ref\]\$\w+\)\)\)').Count) 12
# 2차 배치 잔여분 (생활·냥 상인·더블 루팅 정정) - 2026-09-08 사용자 지시로 전량 처리
# 2026-11-25: 셋째 조건을 '양보 분기 → 대기 → $menuTry-- → continue' 의 문장 순서로 봅니다(아래 이웃 행 `…\s+\$xxTry--\s+continue` 와 같은 꼴).
#   옛 창 `[\s\S]{0,200}?` 은 주석 제거 사본에서 그 분기의 설명 주석이 같은 길이의 공백으로 남아 닿지 않았고, 감소가 continue 뒤로 밀려
#   죽은 코드가 돼도 참이었습니다.
Assert-Case '생활: 메뉴 사이클 입력 5곳 양보 게이트 + 회전 미계상(while 전환)' `
  (([regex]::Matches($workerCode, 'Test-LifeYieldBeforeInput -Game \$Game -Step').Count -eq 5) -and
   ($workerCode.Contains('while ($menuTry -lt 3 -and -not $menuOk -and (Get-Date) -le (Get-LifeCycleDeadline))')) -and
   ($workerCode -match '\$script:lifeMenuYielded\) \{\s+Wait-UserYieldEnd -Game \$Game -Context ''채집 메뉴 재시도''\s+\$menuTry--\s+continue')) 'True'
Assert-Case '생활: 링크 클릭 전송 확인(생략이면 퀘스트 확인으로 안 넘어감)' `
  ($workerCode.Contains("[생활] '가까운 위치 찾기' 클릭이 전송되지 않았습니다")) 'True'
# 시계 동결은 **두 경로 모두**(사전 게이트·경합 백업) 필요 - 하나만 세면 한쪽 제거를 놓칩니다
# (2026-09-09 변이 검증 적발: M4 가 한 곳만 지워도 통과했음)
Assert-Case '냥 상인: 구매·재클릭·다시 뽑기 3곳 양보(재클릭 기회·구매 확인 시계 보호)' `
  (([regex]::Matches($workerCode, "Wait-UserYieldEnd -Game \`$Game -Context '냥 상인").Count -ge 5) -and
   ([regex]::Matches($workerCode, '\$purchaseWaitClock\.Stop\(\)\s+Wait-UserYieldEnd -Game \$Game -Context ''냥 상인 구매 확인''\s+\$purchaseWaitClock\.Start\(\)').Count -eq 2)) 'True'
# 2026-11-25: 다시 뽑기 앞 양보 게이트는 두 곳(앵커 판독 앞 · 앵커 판독 뒤)이고, 안전 중지 확인은 둘째 게이트 바로 다음 문장이어야 합니다. 옛 창
#   `…\}[\s\S]{0,900}Test-Path …` 은 주석 제거 사본에서 사이 설명 주석이 공백으로 남아 첫 게이트가 닿지 않고 둘째 게이트로만 맞아, 결과가 주석
#   길이에 좌우됐습니다(첫 게이트를 지워도 통과). 게이트 개수와 '둘째 게이트 → 안전 중지 확인' 인접으로 봅니다 - 사이에 대기 · 판독이 끼면
#   '클릭 직전 마지막 동작' 계약이 깨집니다.
$nyanRerollGatePattern = 'if \(Test-UserRecentlyActive\) \{\s+Wait-UserYieldEnd -Game \$Game -Context ''냥 상인 다시 뽑기''\s+continue\s+\}'
$nyanRerollGates = [regex]::Matches($workerCode, $nyanRerollGatePattern).Count
$nyanGateThenSafeStop = [regex]::Matches($workerCode, $nyanRerollGatePattern + '\s+if \(Test-Path -LiteralPath \$safeStopFlagPath\) \{').Count
Assert-Case '냥 상인: 안전 중지 확인은 여전히 클릭 직전 마지막 동작(양보 게이트 두 곳은 그 앞, 둘째 게이트 바로 다음이 안전 중지 확인)' `
  "$nyanRerollGates/$nyanGateThenSafeStop" '2/1'
Assert-Case '더블 루팅 정정 2곳: 양보 후 소모량 재확인으로 정정 필요성 재판단' `
  (([regex]::Matches($workerCode, "Wait-UserYieldEnd -Game \`$Game -Context '더블 루팅 정정'").Count -eq 2) -and
   ([regex]::Matches($workerCode, '양보 중 공물 소모량이 예상').Count -eq 2)) 'True'
Assert-Case '사냥터: 첫 화면 복귀 루프 양보(서두 게이트 + 재클릭·정리 Space)' `
  ([regex]::Matches($workerCode, "Invoke-UserYieldWithDeadline -Game \`$Game -Context '사냥터 첫 화면 복귀'").Count) 3

# ---- 4d. 어비스 경로 배치 (2026-09-08 22:51 실사고: 마우스 사용 중 난이도 3회 소진 → 코드 4 정지) ----
Assert-Case '어비스: 난이도 루프 재개(대기 → 목표 던전 확정 → 재탐색) + 시도 미소모' `
  (($workerCode.Contains("if (`$script:lastClickSkipReason -eq 'user-active') { `$abyssDiffTry--; `$abyssDiffRefind = `$true; continue }")) -and
   ($workerCode.Contains("`$abyssDiffStopReason = '양보 후 난이도 글자 재탐색 실패'; break")) -and
   ($workerCode.Contains("`$abyssDiffStopReason = '양보 후 목표 던전 상세 화면을 확인하지 못함'; break"))) 'True'
# 제목이 읽히면 목표 일치 필수, 안 읽히면 3회 재판독 후 거짓 ('입장 버튼만으로 통과' 는
# 양보 재개에 쓰면 다른 던전도 통과 - 리뷰 P1. 그렇게 통과시키던 Test-DetailTitleMatches 는 2026-12-23 에 없앰)
# 2026-11-25: 두 거리를 '공백이 아닌 글자 수' 로 잽니다 - 주석 제거 사본에서 함수 머리 설명 주석이 같은 길이의 공백으로 남아, 옛 글자 수 창은
#   주석 몇 줄만 더해도 코드가 그대로인데 닿지 않았습니다.
# 2026-12-13: 끝을 '반복문을 닫은 뒤 함수 끝의 return $false' 로 잡습니다 - 어비스 토글 읽기용 -StopOnCaptureFailure 줄(제목 일치 검사 뒤 '{ return $false }')이
#   생겨 옛 뒤 창(100자)의 첫 return $false 가 그 줄에 걸려 '3번 판독 뒤 거짓' 을 더는 지키지 못했습니다. 스위치 동작은 test_abyss_chance_toggle_anchor B′ 가 지킵니다.
Assert-Case '어비스: 양보 재개 전용 목표 던전 판정(fail-closed)' `
  (($workerCode -match 'function Test-AbyssDetailTargetConfirmed(?:\s*\S){0,200}?\s*if \(\$titleNow\) \{ return \$titleNow\.Contains\(\$dungeonMatch\) \}(?:\s*\S){0,200}?\s*\}\s*return \$false\s*\}')) 'True'
Assert-Case '어비스: 탭 확인 실패는 정지(반환을 버리지 않음) 4곳' `
  ([regex]::Matches($workerCode, "if \(-not \(Confirm-TabSelected -Game \`$game[^\r\n]*\)\) \{").Count) 4
Assert-Case '탭 확인: 양보 시 재클릭 기회 미소모 + 경합 pending' `
  (($workerCode.Contains('$script:tabConfirmYieldPending = $true')) -and
   ($workerCode -match '\(\(Test-UserRecentlyActive\)\) -or \$script:tabConfirmYieldPending|\(Test-UserRecentlyActive\) -or \$script:tabConfirmYieldPending')) 'True'
# 2026-09-11: 대기와 반환 사이에 호출부용 결과 전달($Outcome = 'user-active')이 한 줄 들어감 -
# 계약(대기 후 $false)은 그대로라 그 한 줄만 허용. 결과 전달 자체는 test_event_overlay_yield.ps1 이 봄
Assert-Case '이벤트 화면: Space 주입 전 양보 게이트(대기 후 재판독)' `
  ([bool]($workerCode -match "if \(Test-UserRecentlyActive\) \{\s+Wait-UserYieldEnd -Game \`$Game -Context '이벤트 화면 처리'\s+(?:if \(\`$Outcome[^\r\n]*\s+)?return \`$false")) 'True'
# unknownSince 보정은 누적 변수 차분으로 (서두 게이트뿐 아니라 판독 헬퍼 안 커서 대피 양보까지 - 리뷰 P2)
# 2026-09-21 구현 리뷰 3차 P1: 복귀 루프의 모든 양보 호출 직전에 필드 토큰 폐기 한 줄이 들어감 - 그 한 줄만 허용 (폐기 자체는 test_abyss_screen_signatures 가 봄)
Assert-Case '어비스: 선택 화면 복귀 루프 서두 게이트 + 알 수 없는 화면 20초 판정에서 양보 제외' `
  (($workerCode -match "if \(Test-UserRecentlyActive\) \{\s+(?:\`$fieldProven = \`$false[^\r\n]*\s+)?Invoke-UserYieldWithDeadline -Game \`$Game -Context '어비스 선택 화면 복귀' -Deadline \(\[ref\]\`$deadline\) -SeenYieldMs \(\[ref\]\`$seenYieldMs\)\s+continue") -and
   ($workerCode.Contains('if ($null -eq $unknownSince) { $unknownSince = Get-Date; $unknownSeenYieldMs = [double]$script:userYieldTotalMs }')) -and
   ($workerCode -match '\$unknownSince = \$unknownSince\.AddMilliseconds\(\[double\]\$script:userYieldTotalMs - \$unknownSeenYieldMs\)')) 'True'
Assert-Case '어비스: X 후보 순환 - 조작 생략은 유지, 커서 미확인은 다음 후보로' `
  (($workerCode -match "\`$xAttempts\+\+\s+Write-RunLog `"\[안내\] 복귀 중 닫기\(X\) 후보[^\r\n]*커서 미확인")) 'True'
Assert-Case '어비스: 복구 ESC 키 주입 전 양보 게이트(Press-KeyOnce 는 물러나기만 하고 기다리지는 않음)' `
  ([bool]($workerCode -match "Invoke-UserYieldWithDeadline -Game \`$Game -Context '어비스 선택 화면 복귀'[^\r\n]*\r?\n\s+continue\s+\}\s+Focus-Game -Game \`$Game\s+Press-KeyOnce -VirtualKey 0x1B")) 'True'
Assert-Case '난이도 확인: 양보 후 RefindPoint 재탐색(호출부 5곳 전달) + 실패 시 재클릭 금지' `
  (([regex]::Matches($workerCode, '-RefindPoint \{').Count -eq 5) -and
   ($workerCode.Contains('Write-RunLog "[경고] 양보 후 난이도 ''$Label'' 글자를 다시 찾지 못했습니다 - 재클릭하지 않고 확인 실패로 처리합니다"')) -and
   ($workerCode.Contains('$script:difficultyConfirmYieldPending = $true'))) 'True'
# 2026-09-10: 같은 '재판독 계약'을 던전·사냥터 '파티 찾기' 2곳이 추가로 채택했습니다
#   (단일 줄 elseif 형은 토글 전용 그대로 - 파티찾기는 여러 줄 형태)
# 2026-09-16: 어비스 '우연한 만남' 켜기가 4곳째 (실기 재현 - 취소된 켜기 클릭을 경고 진행하던 자리, test_abyss_chance_toggle_yield)
# 2026-12-27: '다른 창' 설계가 여섯 곳을 더함(6 → 12) - 더블 루팅 정정 둘(던전 · 사냥터) · 혼자하기 탭 · 난이도 재클릭 · 소탕 해제 폴백 · 사냥터 난이도 정정. 모두 여러 줄 형태라 앞의 4 는 그대로
Assert-Case '토글 4곳 + 다시 누르는 8곳: user-active 생략 뒤에는 유휴 여부와 무관하게 재판독(옛 상태 재사용 금지)' `
  (([regex]::Matches($workerCode, "elseif \(\`$script:lastClickSkipReason -eq 'user-active'\) \{ \`$\w+Recheck = \`$true \}").Count -eq 4) -and
   ([regex]::Matches($workerCode, '\$\w+Recheck -or \(Test-UserRecentlyActive\)').Count -eq 12)) 'True'
# 2026-09-18: '나가기' 는 Invoke-AbyssExitClick 헬퍼로 이동(전송 확인·사유 로그는 헬퍼 안) - 복귀 루프 안의 생략 로그는 메뉴·ESC 2곳.
# 개수는 워커 전체가 아니라 Return-ToAbyssSelection 본문(주석 제거)에서 셉니다 (전체 카운트는 던전·사냥터 줄로 통과해 버림)
$abyssReturnCode = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Return-ToAbyssSelection')))
Assert-Case '어비스: 복귀 루프 클릭 로그 정직화 2곳(메뉴/ESC) + 나가기는 헬퍼 위임' `
  (([regex]::Matches($abyssReturnCode, '클릭 건너뜀 \(\$\(Get-InputSkipText -Reason \$script:lastClickSkipReason -Detail \$script:lastClickSkipDetail\)\)').Count -eq 2) -and
   ([regex]::Matches($abyssReturnCode, 'Invoke-AbyssExitClick -Game \$Game').Count -eq 1)) 'True'
Assert-Case '어비스: 스텔라·X 후보 카운터는 실제 클릭 뒤에만 증가(생략으로 상한 소진 금지)' `
  (($workerCode -match '\$script:lastClickPerformed\) \{\s+\$stellaHandled\+\+') -and
   ($workerCode -match '\$script:lastClickPerformed\) \{\s+\$xAttempts\+\+')) 'True'
Assert-Case '어비스: 이동하기 루프 2곳 서두 게이트 + 경합 백업(마감 연장)' `
  ([regex]::Matches($workerCode, "Invoke-UserYieldWithDeadline -Game \`$game -Context '이동하기 클릭'").Count) 4
Assert-Case '어비스: 파티찾기 토글 단발 전송 확인 루프(양보 중 사용자가 끄면 클릭 생략)' `
  (($workerCode.Contains("while (-not `$abyssToggleSent -and `$toggleState -eq 'on')")) -and
   ($workerCode.Contains("[어비스] '우연한 만남' 토글 꺼짐 확인 (양보 중 전환됨 - 파티찾기 준비)"))) 'True'
Assert-Case "배선: '다음 층으로' 양보 사실을 '다시 하기' 게이트에 전달(옛 좌표 낙하 경로 차단)" `
  (($workerCode.Contains('$yieldedBeforeRetry = $true')) -and
   ($workerCode.Contains('if ($yieldedBeforeRetry -or (Test-UserRecentlyActive)) {'))) 'True'
Assert-Case "배선: 40초 루프의 '계속하기'·공지 닫기 로그는 실제 클릭일 때만" `
  (([regex]::Matches($workerCode, "'계속하기' 클릭을 건너뜀").Count -eq 2) -and
   ($workerCode.Contains('공지 게시판 X 닫기 클릭을 건너뜀'))) 'True'
# 어비스 복귀 루프의 클릭 생략 → 즉시 마감 연장 (메뉴·ESC·공지 X 두 블록 4곳 + 스텔라 2·X 후보 1 = elseif)
# 2026-09-18: '나가기' 분기는 Invoke-AbyssExitClick 헬퍼로 이동 - 헬퍼의 Wait-UserYieldEnd 가 $script:userYieldTotalMs 에
# 누적하고 이 루프의 while 조건(Get-YieldAdjustedDeadline)이 반영하므로 직접 호출 1곳이 줄어 9→8
# 2026-11-04: 공지가 HUD 까지 가린 화면을 5) 분기에서 닫는 소비 블록(사용자 결정 U-R-8)이 생략 뒤 양보 1곳을 더해 8→9
Assert-Case '배선: 어비스 복귀 루프 클릭 생략 시 즉시 마감 연장 7곳' `
  ([regex]::Matches($workerCode, "Invoke-UserYieldWithDeadline -Game \`$Game -Context '어비스 선택 화면 복귀'").Count) 9   # 서두 게이트 1 + 복구 ESC 게이트 1 + 클릭 생략 7
# 2026-09-30 ⑥e 설계 2.13 (뒤집음): 복귀 루프의 만료 판정은 모두 Get-FreezeAdjustedDeadline(양보 + 캡처 실패 누적 차분)이라 헬퍼 안 캡처 실패
#   시간은 누적 차분이 다음 판정 때 더합니다 - 헬퍼의 FrozenMs 를 따로 더하면 같은 실패 시간이 두 번 더해집니다(⑥a 필드 복귀 루프의 선례).
#   대신 호출 직전의 조정 마감을 부모 마감(-ParentDeadline $exitParentDeadline)으로 넘기고, 헬퍼 안 복구 회전만 이어져 그 마감에 닿은
#   'expired' 는 바로 다음 줄에서 break(→ 안전 중지가 없으면 throw, 있으면 while 뒤 마감 출구)로 받습니다 (09-30 리뷰4 P1-2 - 2초 뒤 continue 면 정지가 늦어짐)
$abyssReturnForExit = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Return-ToAbyssSelection')))
Assert-Case "배선: 어비스 복귀 루프 '나가기' 분기는 헬퍼 FrozenMs 를 마감에 더하지 않음 (캡처 실패 누적 차분과 이중 가산 금지)" `
  ([regex]::Matches($abyssReturnForExit, 'FrozenMs').Count) 0
Assert-Case "배선: 어비스 복귀 루프 '나가기' 분기는 부모 마감을 넘기고 'expired' 를 바로 다음 줄에서 break 로 받음" `
  ([bool]($abyssReturnForExit -match "Invoke-AbyssExitClick -Game \`$Game [^\r\n]*-ParentDeadline \`$exitParentDeadline\s*\r?\n\s*if \(\`$exitClick\.Result -eq 'expired'\) \{ break \}")) 'True'

# ---- 4c. Codex 리뷰 반영 (2026-09-08): 양보 후 입장 판정은 긍정 증거 / 결과 화면 인계 / 재탐색 실패 폐기 ----
$rgQuestTracker = @(0, 0, 10, 10); $ocrKoreanEngine = $null
function Get-GameRegionOcrText { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine) return $script:mockQuestText }
function Test-HomeEndEscHud { param($Game) return $script:mockHud }
function Test-DgImePopupVisible { param($Game) return $false }
function Find-HtEntryButtonPoint { param($Game) return $script:mockHtEntry }
# 던전: 옵션 화면 그대로 → 'options' (클릭 없이 다음 회전)
function Read-DgTitleText { param($Game) return $script:mockTitle }
Reset-Mock; $script:mockTitle = '페카고분 심층 2층 2구역'; $script:mockQuestText = ''; $script:mockHud = $true
Assert-Case '입장 양보 후(던전): 제목에 구역 = 옵션 화면 그대로' (Resolve-DgEntryAfterYield -Game $game) 'options'
# 던전: 필드로 나감(HUD 만 있고 추적기에 구역 없음) → 15초 뒤 'unknown' (예전 판정은 여기서 입장으로 오인)
Reset-Mock; $script:mockTitle = ''; $script:mockQuestText = '일일 임무 진행'; $script:mockHud = $true
$r = Resolve-DgEntryAfterYield -Game $game
Assert-Case '입장 양보 후(던전): HUD 만 있고 추적기에 구역 없음(필드) = unknown, 15초 폴링' "$r/$(($script:vclock - [datetime]'2026-01-01 00:00:00').TotalSeconds -ge 15)" 'unknown/True'
# 던전: 로딩 뒤 던전 내부(HUD + 추적기 '2구역 클리어') → 'entered'
Reset-Mock; $script:mockTitle = ''; $script:mockQuestText = '심층2층2구역클리어'; $script:mockHud = $true
Assert-Case '입장 양보 후(던전): HUD + 추적기 구역 = entered' (Resolve-DgEntryAfterYield -Game $game) 'entered'
# 사냥터: 첫 화면 / 내부 / unknown
Reset-Mock; $script:mockHtEntry = @{ X = 1; Y = 1 }; $script:mockQuestText = ''
Assert-Case '입장 양보 후(사냥터): 입장 버튼 보임 = options' (Resolve-HtEntryAfterYield -Game $game) 'options'
Reset-Mock; $script:mockHtEntry = $null; $script:mockQuestText = '소탕임무진행'
Assert-Case '입장 양보 후(사냥터): 추적기 소탕 = entered' (Resolve-HtEntryAfterYield -Game $game) 'entered'
Reset-Mock; $script:mockHtEntry = $null; $script:mockQuestText = ''
Assert-Case '입장 양보 후(사냥터): 둘 다 아님 = unknown' (Resolve-HtEntryAfterYield -Game $game) 'unknown'
# 2026-12-27 '다른 창' 설계 나1: ① 판독 안에서 기다린 시간은 15초에서 뺍니다(걷힌 뒤 15초를 온전히 봄). ② 판독 번호가 바뀐 회전(판독 도중 화면이 끊겼거나 기다렸다가 새로 읽음)은
#   정하지 않고 다시 읽습니다 - 기다리기 앞에 읽은 추적기와 뒤에 읽은 HUD 를 섞으면 필드를 던전 안으로 봄. ③ 화면이 끊겨 15초를 처음부터 다시 셀 때 기준값도 그때로 맞춥니다.
# 판독마다 '부르는 이름 + 차례' 로 그 판독 안에서 일어날 일을 정합니다: waitN = N초 기다림(시계와 총 장부가 함께 흐름) · number = 판독 번호가 오름 · fail = 화면이 끊김(플래그와 두 번호)
#   · healed = 끊겼다가 같은 판독 안에서 되살아남(두 번호가 오르고 플래그는 풀려 있음).
#   화면은 그 일이 다 끝난 때의 것을 돌려줍니다. 총 장부와 번호는 0 이 아닌 값에서 시작합니다 - 앞에서 이미 기다리거나 끊긴 적이 있는 판에서도 들어온 때가 기준이어야 합니다
& {
  function Get-EntryElapsed { return ($script:vclock - [datetime]'2026-01-01 00:00:00').TotalSeconds }
  function Invoke-EntryRead {
    param([string]$Name)
    $script:entryReads[$Name] = 1 + [int]$script:entryReads[$Name]
    if ((Get-EntryElapsed) -gt 120) { throw '2분이 지나도 안 끝남' }
    foreach ($part in @(([string]$script:entryEvents["$Name$($script:entryReads[$Name])"]) -split ' ' | Where-Object { $_ })) {
      if ($part -match '^wait(\d+)$') {
        $script:vclock = $script:vclock.AddSeconds([int]$Matches[1])
        $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 1000 * [int]$Matches[1]
      } elseif ($part -eq 'number') { $script:captureFailSerial++ }
      elseif ($part -eq 'fail') { $script:screenCaptureFailing = $true; $script:captureFailSerial++; $script:captureLossSerial++ }
      elseif ($part -eq 'healed') { $script:captureFailSerial++; $script:captureLossSerial++ }
    }
    if ($script:screenCaptureFailing) { return @{ First = $false; Quest = ''; Hud = $false } }
    return (& $script:entryScreen (Get-EntryElapsed))
  }
  # first = 회전의 첫 판독(던전은 제목 · 사냥터는 입장 버튼)
  function Read-DgTitleText { param($Game) if ((Invoke-EntryRead 'first').First) { return '페카고분 심층 2층 2구역' }; return '' }
  function Find-HtEntryButtonPoint { param($Game) if ((Invoke-EntryRead 'first').First) { return @{ X = 1; Y = 1 } }; return $null }
  function Get-GameRegionOcrText { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine) return [string](Invoke-EntryRead 'quest').Quest }
  function Test-HomeEndEscHud { param($Game) return [bool](Invoke-EntryRead 'hud').Hud }
  function Test-CaptureRecovered { param($Game) $script:screenCaptureFailing = $false; return $true }
  function Invoke-EntryCase {
    param([string]$Kind, [hashtable]$Events = @{}, [scriptblock]$Screen)
    Reset-Mock
    $script:userYieldTotalMs = [double]5000; $script:captureFailSerial = 40; $script:captureLossSerial = 10
    $script:entryEvents = $Events; $script:entryReads = @{}; $script:entryScreen = $Screen
    $judged = $(try { if ($Kind -eq '던전') { Resolve-DgEntryAfterYield -Game $game } else { Resolve-HtEntryAfterYield -Game $game } } catch { $_.Exception.Message })
    return ('{0} · {1}초 · 첫 판독 {2}번' -f $judged, (Get-EntryElapsed), [int]$script:entryReads['first'])
  }
  $fieldScreen = { param($t) @{ First = $false; Quest = '일일 임무 진행'; Hud = $true } }
  foreach ($kind in '던전', '사냥터') {
    $insideQuest = $(if ($kind -eq '던전') { '심층2층2구역클리어' } else { '소탕임무진행' })
    $lateInside = { param($t) if ($t -ge 40) { @{ First = $false; Quest = $insideQuest; Hud = $true } } else { @{ First = $false; Quest = ''; Hud = $false } } }.GetNewClosure()
    $nowInside = { param($t) @{ First = $false; Quest = $insideQuest; Hud = $true } }.GetNewClosure()
    Assert-Case "입장 양보 후($kind): 기다린 적이 없으면 15초를 채운 뒤 unknown (들어오기 앞의 장부는 안 셈)" (Invoke-EntryCase $kind -Screen $fieldScreen) 'unknown · 16초 · 첫 판독 9번'
    Assert-Case "입장 양보 후($kind): 판독 안에서 30초를 기다린 뒤 10초 만에 안이 보임 → entered (기다린 시간은 15초 밖)" (Invoke-EntryCase $kind -Events @{ quest1 = 'wait30' } -Screen $lateInside) 'entered · 40초 · 첫 판독 6번'
    Assert-Case "입장 양보 후($kind): 30초를 기다렸고 끝내 모름 → 기다린 만큼만 늦춰 45초를 넘긴 회전에서 unknown" (Invoke-EntryCase $kind -Events @{ quest1 = 'wait30' } -Screen $fieldScreen) 'unknown · 46초 · 첫 판독 9번'
    Assert-Case "입장 양보 후($kind): 기다린 뒤 화면이 끊겨 15초를 다시 셀 때 앞의 기다림을 또 더하지 않음" (Invoke-EntryCase $kind -Events @{ first1 = 'wait30'; quest1 = 'fail' } -Screen $fieldScreen) 'unknown · 48초 · 첫 판독 9번'
    Assert-Case "입장 양보 후($kind): 15초가 찬 회전의 판독 도중 번호가 바뀌면 정하지 않고 다시 읽음 → options" `
      (Invoke-EntryCase $kind -Events @{ quest9 = 'number' } -Screen { param($t) @{ First = ($t -ge 18); Quest = ''; Hud = $false } }) 'options · 18초 · 첫 판독 10번'
    Assert-Case "입장 양보 후($kind): 첫 판독이 기다렸다가 새로 읽은 회전도 정하지 않고 다시 읽음" `
      (Invoke-EntryCase $kind -Events @{ first1 = 'wait5 number' } -Screen { param($t) @{ First = $true; Quest = ''; Hud = $false } }) 'options · 7초 · 첫 판독 2번'
    Assert-Case "입장 양보 후($kind): 추적기 판독이 기다렸다가 새로 읽은 회전도 정하지 않고 다시 읽음" (Invoke-EntryCase $kind -Events @{ quest1 = 'wait5 number' } -Screen $nowInside) 'entered · 7초 · 첫 판독 2번'
    # 끊겼다 같은 회전에 되살아난 회전은 무엇인지 정하지는 않지만 15초는 봅니다 (규칙 15 ① - 2026-12-27 구현 리뷰). 안 보면 회전마다 첫 판독만 그래도 영영 안 끝납니다
    $healedEvents = @{}; foreach ($turn in 1..80) { $healedEvents["first$turn"] = 'healed' }
    Assert-Case "입장 양보 후($kind): 회전마다 첫 판독이 끊겼다 되살아나도 15초를 채운 뒤 unknown" (Invoke-EntryCase $kind -Events $healedEvents -Screen $fieldScreen) 'unknown · 16초 · 첫 판독 9번'
    Assert-Case "입장 양보 후($kind): 한 번 끊겼다 되살아난 회전으로는 정하지 않고, 다음 회전의 깨끗한 판독으로 정함" (Invoke-EntryCase $kind -Events @{ first1 = 'healed' } -Screen $nowInside) 'entered · 2초 · 첫 판독 2번'
    Assert-Case "입장 양보 후($kind): 기다림과 되살아남이 한 회전에 겹치면 기다린 만큼 늦춘 15초를 봄" (Invoke-EntryCase $kind -Events ($healedEvents + @{ quest1 = 'wait30' }) -Screen $fieldScreen) 'unknown · 46초 · 첫 판독 9번'
  }
  # 던전만: 추적기를 읽은 뒤 HUD 를 읽는 사이에 5초를 기다렸고, 그사이 던전 창을 닫고 필드로 나감 → 옛 추적기와 새 HUD 를 섞어 entered 로 보면 필드에서 클리어를 기다림
  Assert-Case '입장 양보 후(던전): 기다리기 앞의 추적기와 뒤의 HUD 를 섞지 않음 → 필드 = unknown' `
    (Invoke-EntryCase '던전' -Events @{ hud1 = 'wait5 number' } -Screen { param($t) if ($t -lt 5) { @{ First = $false; Quest = '심층2층2구역클리어'; Hud = $true } } else { @{ First = $false; Quest = '일일 임무 진행'; Hud = $true } } }) 'unknown · 21초 · 첫 판독 9번'
}
Reset-Mock
function Read-DgTitleText { param($Game) return '페카고분 1층 1구역' }
# 결과 화면 인계: 양보가 있었던 호출에서만 PastResultCondition 을 보고, 참이면 $null + 플래그
Reset-Mock -ActiveSeq @($true) -YieldMs 5000
$script:mockPromptQueue = New-Object System.Collections.Queue
$script:pastCalls = 0
$rp = Wait-ForResultScreen -Game $game -MissingMessage '결과 없음' -FindRetryButton { $null } -PastResultCondition { $script:pastCalls++; $true }
Assert-Case '결과 대기: 양보 후 다음 화면 도달 → $null 반환 + 플래그' "$($null -eq $rp)/$($script:resultScreenSkippedByUser)/$($script:pastCalls)" 'True/True/1'
Reset-Mock
$script:mockPromptQueue = New-Object System.Collections.Queue
$script:pastCalls = 0
$script:retryCalls = 0
$rp = Wait-ForResultScreen -Game $game -MissingMessage '결과 없음' -FindRetryButton { $script:retryCalls++; if ($script:retryCalls -ge 2) { @{ X = 1; Y = 1 } } else { $null } } -PastResultCondition { $script:pastCalls++; $true }
Assert-Case '결과 대기: 양보 없으면 다음 화면 조건을 보지 않음(기존 흐름 불변)' "$($null -ne $rp)/$($script:resultScreenSkippedByUser)/$($script:pastCalls)" 'True/False/0'
# 판독 안에서 기다린 것도 양보임 (2026-12-27 '다른 창' 설계 나12): 읽는 입구가 다른 창이 걷히기를 기다리는 사이 사용자가 결과 화면을 넘겼을 수 있음. 이 루프의 양보 자리를 안 거치므로 들어올 때의 총 장부와 견줌
& {
  function Find-GameTextPoint {
    # 컷신 글자('넘기')를 읽는 자리의 가짜. $script:coverAt 번째 읽기에서 30초를 기다린 뒤 읽고(시계 · 총 장부 · 판독 번호가 오름), $script:lostAt 번째 읽기는 화면이 안 찍힘(두 번호가 오르고 표시가 섬)
    param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $SearchText, $Scale, $ExactText)
    $script:screenCaptureFailing = $false
    if ($SearchText -ne '넘기') { return $null }
    $script:findCalls++
    if ($script:findCalls -eq $script:coverAt) { $script:vclock = $script:vclock.AddSeconds(30); $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 30000; $script:captureFailSerial++ }
    if ($script:findCalls -eq $script:lostAt) { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true }
    return $null
  }
  function Invoke-ResultCase {
    # 돌려주는 글: 반복 단추 없음(= 다음 화면으로 넘김) / 넘어갔다는 표시 / 다음 화면을 본 횟수 / 양보 자리를 거친 횟수. 반복 단추는 둘째로 찾을 때 나옴
    param([int]$CoverAt = 0, [int]$LostAt = 0, [double]$LedgerAtStart = 0, [bool]$NextScreen = $true)
    Reset-Mock
    $script:mockPromptQueue = New-Object System.Collections.Queue
    $script:userYieldTotalMs = $LedgerAtStart; $script:coverAt = $CoverAt; $script:lostAt = $LostAt; $script:nextScreenShown = $NextScreen
    $script:pastCalls = 0; $script:retryCalls = 0
    $resultPoint = Wait-ForResultScreen -Game $game -MissingMessage '결과 없음' -FindRetryButton { $script:retryCalls++; if ($script:retryCalls -ge 2) { @{ X = 1; Y = 1 } } else { $null } } -PastResultCondition { $script:pastCalls++; $script:nextScreenShown }
    return ('{0}/{1}/{2}/{3}' -f ($null -eq $resultPoint), $script:resultScreenSkippedByUser, $script:pastCalls, $script:yieldCalls)
  }
  Assert-Case '결과 대기: 판독 안에서 기다린 뒤 다음 화면이면 넘어간 것으로 봄 (양보 자리 0번)' (Invoke-ResultCase -CoverAt 1) 'True/True/1/0'
  Assert-Case '결과 대기: 판독 안에서 기다렸지만 다음 화면이 아니면 이어서 반복 단추를 찾음' (Invoke-ResultCase -CoverAt 1 -NextScreen $false) 'False/False/2/0'
  Assert-Case '결과 대기: 들어오기 앞에 기다린 것은 이 호출의 양보가 아님 (다음 화면을 보지 않음)' (Invoke-ResultCase -LedgerAtStart 77000) 'False/False/0/0'
  Assert-Case '결과 대기: 기다린 바로 뒤 화면이 끊겨 제한 시간을 다시 셌어도 기다린 것은 남음' (Invoke-ResultCase -CoverAt 1 -LostAt 1) 'True/True/1/0'
}
# 배선
# 2026-12-27 각 +1: 누른 뒤에 기다린 때(확인 팝업에서 손을 댐 · 화면을 읽다 가려짐)도 같은 헬퍼로. 하는 일은 test_cover_read_entry 가 고리를 통째로 돌려 봄
Assert-Case '배선: 던전·사냥터 입장 루프 양보 후 판정이 긍정 증거 헬퍼 경유(각 3곳) + unknown 은 정지' `
  (([regex]::Matches($workerCode, '\$yieldEntry = Resolve-DgEntryAfterYield -Game \$Game').Count -eq 3) -and
   ([regex]::Matches($workerCode, '\$yieldEntry = Resolve-HtEntryAfterYield -Game \$Game').Count -eq 3) -and
   ([regex]::Matches($workerCode, "if \(\`$yieldEntry -eq 'unknown'\) \{\s+Write-RunLog[^\r\n]+\s+exit 4").Count -eq 6)) 'True'
Assert-Case '배선: 우연한 만남 켜기/끄기 재탐색 실패 = 앵커 폐기(정지)' `
  ([regex]::Matches($workerCode, "if \(-not \`$chance(?:Off)?Refound\) \{\s+Write-RunLog[^\r\n]+\s+exit 4").Count) 2
Assert-Case '배선: 사냥터 정정 재탐색 실패 = 정정 없이 종료(옛 절대 좌표 폐기)' `
  ([bool]($workerCode -match 'if \(-not \$htDiffRefound\) \{\s+Write-RunLog[^\r\n]+\s+break')) 'True'
Assert-Case '배선: 40초 루프 팝업 클릭의 조작 생략은 즉시 마감 연장(3곳)' `
  ([regex]::Matches($workerCode, "(?<!else)if \(\`$script:lastClickSkipReason -eq 'user-active'\) \{\s+Invoke-UserYieldWithDeadline -Game \`$Game -Context `"'(?:다음 층으로' 전환|다시 하기' 복귀) 대기`"").Count) 3
Assert-Case '배선: 결과 화면 인계 - 호출부 2곳이 PastResultCondition 전달 + 다시 하기/새 임무 선택 클릭 생략' `
  (([regex]::Matches($workerCode, '-PastResultCondition \{').Count -eq 2) -and
   ($workerCode.Contains('if ($script:resultScreenSkippedByUser) {') -and
   ($workerCode.Contains('if (-not $script:resultScreenSkippedByUser) {')))) 'True'

# ---- 5. 조사 헬퍼 ----
Assert-Case '조사: 받침 있음 → 을' ((Get-KoreanObjectParticle -Word '구역 2-2 전환') + '|' + (Get-KoreanObjectParticle -Word '소탕 해제 폴백') + '|' + (Get-KoreanObjectParticle -Word '입장하기 클릭')) '을|을|을'
Assert-Case '조사: 받침 없음 → 를' ((Get-KoreanObjectParticle -Word "'우연한 만남' 토글 켜기") + '|' + (Get-KoreanObjectParticle -Word '선택 화면 복귀')) '를|를'
Assert-Case '조사: 한글 아님 → 을(를)' (Get-KoreanObjectParticle -Word 'ABC') '을(를)'

# ---- 6. 배선 가드 (주석 제거 사본) ----
# (맨 앞에서 만든 주석 제거 사본 $workerCode 를 그대로 씁니다 - 2026-11-25 같은 파일을 다시 읽어 같은 사본을 만들던 두 줄을 뺐습니다)
Assert-Case '배선: 던전 탭 전환 사전 게이트(대기 → tabTry 미소모 → 도달 확인)' `
  ([regex]::Matches($workerCode, "Wait-UserYieldEnd -Game \`$Game -Context `"'\`$tabTargetLabel' 탭 전환`"\s+\`$tabTry--\s+if \(Test-DgTabProbeMatchesMode").Count) 2
Assert-Case '배선: 커스텀 난이도 루프 양보 2곳(사전+경합, diffTry 미소모)' `
  ([regex]::Matches($workerCode, "Wait-UserYieldEnd -Game \`$Game -Context `"난이도 '\`$ndDifficulty' 선택`"\s+\`$diffTry--\s+continue").Count) 2
Assert-Case '배선: 비커스텀 난이도 재개 = 선택 화면 확인 → 재탐색(정지 사유 변수)' `
  (($workerCode.Contains("`$ndDiffStopReason = '양보 후 난이도 글자 재탐색 실패'; break")) -and
   ($workerCode.Contains("if (`$script:lastClickSkipReason -eq 'user-active') { `$ndDiffTry--; `$ndDiffRefind = `$true; continue }"))) 'True'
Assert-Case '배선: 선택 화면 구역 카드 양보 2곳(stageTry 미소모)' `
  ([regex]::Matches($workerCode, "Wait-UserYieldEnd -Game \`$Game -Context `"구역 \`$\{ndStage\} 선택`"\s+\`$stageTry--\s+continue").Count) 2
Assert-Case '배선: 우연한 만남 켜기/끄기 단발 토글 = 전송 확인 루프' `
  (($workerCode.Contains("while (-not `$chanceClickSent -and `$toggleState -ne 'on')")) -and
   ($workerCode.Contains("while (-not `$chanceOffSent -and `$toggleState -eq 'on')"))) 'True'
Assert-Case '배선: 던전·사냥터 입장 루프 양보 4곳(enterTry 미소모)' `
  ([regex]::Matches($workerCode, "Wait-UserYieldEnd -Game \`$Game -Context '입장하기 클릭'\s+\`$enterTry--").Count) 4
Assert-Case '배선: 선택 화면 복귀 경합 백업(backInputs 되돌림)' `
  ([bool]($workerCode -match '\$backInputs--\s+Wait-UserYieldEnd -Game \$Game -Context ''선택 화면 복귀''\s+\$backTry--')) 'True'
Assert-Case '배선: 사냥터 난이도 재개(재탐색) + 정정 양보' `
  (($workerCode.Contains("if (`$script:lastClickSkipReason -eq 'user-active') { `$diffDispatchTry--; `$htDiffRefind = `$true; continue }")) -and
   ($workerCode.Contains("Wait-UserYieldEnd -Game `$Game -Context `"난이도 '`$htDifficulty' 정정`""))) 'True'
$clickUntilCode = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Invoke-ClickUntil')))
Assert-Case '배선: 허브 ClickUntil 마감 연장 2곳 + 기준값 갱신 3곳(시작·캡처 실패·연장)' `
  (([regex]::Matches($clickUntilCode, '\$deadline = \$deadline\.AddMilliseconds\(\[double\]\$script:userYieldTotalMs - \$seenYieldMs\)').Count -eq 2) -and
   ([regex]::Matches($clickUntilCode, '\$seenYieldMs = \[double\]\$script:userYieldTotalMs').Count -eq 4)) 'True'
Assert-Case '배선: 허브 ClickUntil 클릭 전 생략 메타 초기화(잔존 user-active 오발동 방지)' `
  ([bool]($clickUntilCode -match "\`$script:lastClickSkipReason = ''\s+if \(\`$sourceStillVisible\)")) 'True'
$verifiedExitCode = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Invoke-VerifiedContentExit')))
Assert-Case '배선: 허브 VerifiedExit 마감 연장 2곳 + 재클릭 전 메타 초기화' `
  (([regex]::Matches($verifiedExitCode, '\$verifyDeadline = \$verifyDeadline\.AddMilliseconds').Count -eq 2) -and
   ($verifiedExitCode -match "\`$script:lastClickSkipReason = ''[^\r\n]*\r?\n\s+& \`$ReclickIfSource")) 'True'   # 줄 끝 인라인 주석 허용
Assert-Case '배선: 양보 시간 누적 2경로(Wait-UserYieldEnd + 커서 대피 양보)' `
  ([regex]::Matches($workerCode, '\$script:userYieldTotalMs = \[double\]\$script:userYieldTotalMs \+ \$\w+\.Elapsed\.TotalMilliseconds').Count) 2
# 셋째 자리 (2026-12-27): 본체로 넘어온 뒤 게임 창을 살펴본 시간. 사용자가 만진 시간이 아니라서 손댐 장부에는 안 넣습니다 - 넣으면 '워커가 연 화면' 이라는 증거가 까닭 없이 버려집니다
$addedToYield = @([regex]::Matches($workerCode, '\$script:userYieldTotalMs = \[double\]\$script:userYieldTotalMs \+ ([^\r\n]+)') | ForEach-Object { $_.Groups[1].Value.Trim() })
$addedToTouch = @([regex]::Matches($workerCode, '\$script:userTouchTotalMs = \[double\]\$script:userTouchTotalMs \+ ([^\r\n]+)') | ForEach-Object { $_.Groups[1].Value.Trim() })
# 넷째 자리 (2027-01): '서버 접속 종료' 창이 없어지기를 기다린 시간. 사용자가 만진 시간이 아니라서 이것도 총 장부에만 넣습니다
Assert-Case '배선: 총 장부에 더하는 셋째 · 넷째 자리는 본체로 넘어온 뒤 창을 살펴본 시간과 ''서버 접속 종료'' 창을 기다린 시간 · 손댐 장부에 더하는 자리는 둘 그대로' `
  "$($addedToYield -join ' · ') / $($addedToTouch -join ' · ')" `
  '$clock.Elapsed.TotalMilliseconds · $userYieldClock.Elapsed.TotalMilliseconds · $watchMs · $watchedMs / $touchMs · $userYieldClock.Elapsed.TotalMilliseconds'
# 저수준 계약 유지: Click-ScreenPoint 는 조작 중 '취소만' (내부 대기 = 대기 후 호출부의 연속 클릭이
# 재판독 없이 나가는 B1 위험 - Codex 기각). 주석 제거 사본으로 검사.
$clickCode = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Click-ScreenPoint')))
Assert-Case '계약: Click-ScreenPoint 는 내부에서 양보 대기하지 않음(취소 후 즉시 반환)' `
  ($clickCode -notmatch 'Wait-(UserYieldEnd|GameUsable|GameUncoveredForRead)') 'True'


# ---- 7. 주석 제거 사본 확인 (2026-11-25) ----
# 위 사본들이 정말 주석 없는 사본인지 봅니다 - 옛 방식(줄 머리 '#' 줄만 버림)이나 원문으로 되돌리면 줄 끝 주석이 남아 이 행이 잡습니다
# (줄 끝 주석이 없는 함수 사본은 옛 방식과 구별되지 않습니다 - 원문과는 구별됩니다).
function Get-CommentTokenCount {
  param([string]$Text)
  $commentTokens = $null; $commentErrors = $null
  [void][System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$commentTokens, [ref]$commentErrors)
  return @($commentTokens | Where-Object { $_.Kind -eq [System.Management.Automation.Language.TokenKind]::Comment }).Count
}
$strippedCopies = [ordered]@{ '$workerCode' = $workerCode; '$clickUntilCode' = $clickUntilCode; '$verifiedExitCode' = $verifiedExitCode; '$clickCode' = $clickCode }
$commentLeft = @($strippedCopies.Keys | Where-Object { (Get-CommentTokenCount -Text $strippedCopies[$_]) -gt 0 })
if ($commentLeft.Count -gt 0) { "     └ 주석이 남은 사본: $($commentLeft -join ', ')" }
Assert-Case "주석 제거 사본 $($strippedCopies.Count)개 모두 주석 토큰 0" $commentLeft.Count 0

if ($fails -gt 0) { Write-Output "FAIL 합계: $fails"; exit 1 }
Write-Output '전체 통과'
exit 0
