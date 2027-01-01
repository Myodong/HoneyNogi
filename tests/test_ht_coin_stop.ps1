# 사냥터 · 던전 · 심층의 재화가 모자랄 때 제때 멈추기 (2026-12-25 신설)
#
# 2026-12-25 실사고: 게임이 결과 화면의 재화를 '가진 수/최대 수'로 적게 바뀌어 은동전 5개를 150개로 읽고 다음 판으로 갔고, 첫 화면에는 수가 없어
# 모자란 줄 몰랐습니다. '은동전 사용'을 끄고 시작하면 사냥 임무 없이 들어가 워커가 들어간 것을 알 수 없었습니다.
#   1 수 고르기   : 실제로 읽힌 글과 깨진 글
#   2 결과 화면   : 커서를 뺀 뒤 읽고, 모자라면 배율을 바꿔 한 번 더 (같을 때만 모자람)
#   3 첫 화면의 색 : 빨간 비용 · 단추 바탕 · [입장하기] 바탕 → 'short' / 'doubleShort' / 'none', 두 번 확인, 화면을 못 뜨면 동결
#   4 사냥터 한 판 : 가짜 게임에서 워커의 진짜 함수로 처음부터 끝까지 (누른 것 · 종료 코드 · 글)
#   5 던전 · 심층의 결과 화면(14-1)
#   6 패널        : 멈춘 판을 1회로 세기 · 꼬리 숨기기 · 시작 막기
# 실제 그림 재생은 tests\test_ht_coin_offline.ps1
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
$panelPath = Join-Path $projectRoot 'mabinogi_gui.ps1'
$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  $actualText = $(if ($null -eq $Actual) { '(null)' } else { [string]$Actual })
  $expectedText = $(if ($null -eq $Expected) { '(null)' } else { [string]$Expected })
  if ($actualText -ceq $expectedText) { Write-Host "OK   ${Name}: $actualText" }
  else { Write-Host "FAIL ${Name}: 실제 [$actualText] 기대 [$expectedText]"; $script:fails++ }
}

# 워커 원문의 함수를 그대로 싣되, exit 는 시험을 끝내지 않게 'EXIT:코드' 예외로 바꿉니다
function Convert-ExitToThrow {
  param([string]$Text)
  $tree = [System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$null, [ref]$null)
  $exits = @($tree.FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true) | Sort-Object { $_.Extent.StartOffset } -Descending)
  foreach ($exitNode in $exits) {
    $Text = $Text.Remove($exitNode.Extent.StartOffset, $exitNode.Extent.EndOffset - $exitNode.Extent.StartOffset).Insert($exitNode.Extent.StartOffset, "throw 'EXIT:$($exitNode.Pipeline.Extent.Text)'")
  }
  return $Text
}
$workerFunctions = @('Resolve-DgBalanceText', 'Get-DgCoinBalance', 'Read-DgBalancePair', 'Get-DgResultCoinBalance', 'Get-PixelAreaMean', 'Test-ColorNear', 'Get-HtCostCard',
  'Resolve-HtCoinShortage', 'Read-HtCoinShortage', 'Get-HtCoinShortage', 'Exit-HuntingGroundExhausted', 'Invoke-VerifiedContentExit', 'Test-BattleFieldEvidence',
  'Get-YieldAdjustedDeadline', 'Get-FreezeAdjustedDeadline', 'Get-CaptureFailTotalMs', 'Get-CustomCoinDecision', 'Invoke-SafeStopExitIfRequested', 'Get-InputSkipText', 'Test-HtMissionQuestText', 'Invoke-HuntingGroundCycle')
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names $workerFunctions) { . ([scriptblock]::Create((Convert-ExitToThrow -Text $definition))) }
$realSafeStop = ${function:Invoke-SafeStopExitIfRequested}

# ── 1. 수 고르기 ──
$plainMaxCoin = 150; $plainMaxTribute = 15
foreach ($row in @(
    # 실제로 읽힌 글 (2026-12-25 촬영 · 저장 그림)
    @('사냥터 결과 5/150',                 $false, '30,414,757 5/150',              5),
    @('사냥터 결과 앞에 0 이 붙음',         $false, '0 30,414,757 5/150',            5),
    @('던전 결과 - 그림이 글자로 읽힘',      $false, '30,267,253 ㉦ 14/150',          14),
    @('던전 결과 - 괄호가 붙음',            $false, ')30,272,129 ㉦ 14/150',         14),
    @('던전 옵션 - 수만',                  $false, '30,267,253 14',                 14),
    @('은동전 그림이 0 으로 붙음',          $false, '10,994,078 026',                26),
    @('커서가 5/1 을 덮은 50 (모자라지 않은 쪽)', $false, '930,414,757 너50',         50),
    @('필드 - 가진 수가 더 큼',             $false, '30,414,757 160/100',            160),
    @('심층 결과',                         $true,  '30,246,153 014/150 2/15',       2),
    @('심층 결과 앞에 0 이 붙음',           $true,  '0 30,250,639 014/150 2/15',     2),
    @('심층 결과 - 공물 쌍이 잘림',         $true,  '(0 30,254,916 14 /150 2/',      $null),
    @('심층 필드 - 가진 수가 더 큼',        $true,  '30,246,153 160/100 12/10',      12),
    @('심층 옵션 - 하트토큰 다섯 자리',      $true,  '30,242,255 014 뗳2 011,695',    2),
    @('심층 옵션 - 공물 0',                $true,  '30,242,255 014 뗳0 011,695',    0),
    @('심층 - 배율 5 의 다른 글자',         $true,  '@15.477.491 (㉦67 뗙3',          3),
    # 깨진 글: 적게 읽고 잘못 멈추느니 모름
    @('14 가 1 과 4 로 갈라짐',             $false, '30,267,253 1 4/150',            $null),
    @('/ 가 1 로 읽힘',                    $false, '30,414,757 51150',              $null),
    @('/ 가 1 로 읽히고 떨어짐',            $false, '30,414,757 5 1150',             $null),
    @('최대 수가 글자로 읽힘',              $false, '30,414,757 5/ISO',              $null),
    @('금화가 안 읽힘',                    $false, '5/150',                         $null),
    @('최대 수 뒤에 숫자가 더 붙음',         $false, '30,414,757 5/1500,1',           $null),
    @('금화만 붙어 읽힘 (6자리 넘음)',       $false, '30,414,757',                    $null),
    @('금화만 - 끝 세 자리가 작은 수 (쉼표를 안 빼면 78)', $false, '10,994,078',        $null),
    @('심층 옵션 - 공물이 빠지고 하트 토큰이 글자에 붙어 옴 (지어낸 글)', $true, '30,242,255 014 뗳11,695', $null),
    @('상한을 넘는 수',                    $false, '30,414,757 151',                $null),
    @('심층 - 은동전 쌍만',                $true,  '30,246,153 014/150',            $null),
    @('심층 - 공물 쌍 앞에 숫자가 낌',       $true,  '30,246,153 014/150 1 2/15',     $null),
    @('심층 옵션 - 공물 그림이 안 읽힘',     $true,  '30,242,255 014 2 011,695',      $null),
    @('심층 옵션 - 공물이 통째로 안 읽힘',   $true,  '30,242,255 014 011,695',        $null),
    @('심층 옵션 - 상한을 넘는 수',         $true,  '30,242,255 014 뗳21 011,695',   $null),
    @('빈 글',                            $false, '',                              $null),
    @('심층 빈 글',                       $true,  '',                              $null))) {
  Check-Equal "1 수 고르기: $($row[0]) '$($row[2])'" (Resolve-DgBalanceText -Text $row[2] -Deep $row[1] -PlainMax $(if ($row[1]) { $plainMaxTribute } else { $plainMaxCoin })) $row[3]
}
# -PairOnly (결과 화면): 쌍일 때만 받음. 수만 있으면 이미 다음 화면이거나 '/' 를 놓친 것
foreach ($row in @(
    @('쌍이면 받음',                      $false, '30,414,757 5/150',            5),
    @('심층도 쌍이면 받음',                $true,  '30,246,153 014/150 2/15',     2),
    @('던전 옵션 화면으로 넘어감',          $false, '30,267,253 14',               $null),
    @("'/' 를 놓치고 14 가 1 과 4 로 갈라짐", $false, '30,267,253 1 4',              $null),
    @('커서가 5/1 을 덮음',                $false, '930,414,757 너50',            $null),
    @('심층 옵션 화면으로 넘어감',          $true,  '30,242,255 014 뗳2 011,695',  $null))) {
  Check-Equal "1 쌍만: $($row[0]) '$($row[2])'" (Resolve-DgBalanceText -Text $row[2] -Deep $row[1] -PlainMax $(if ($row[1]) { $plainMaxTribute } else { $plainMaxCoin }) -PairOnly) $row[3]
}
# 최대 수를 박아 두지 않음: 쌍일 때는 상한과 무관
Check-Equal '1 수 고르기: 쌍이면 상한을 보지 않음 (은동전 200/300)' (Resolve-DgBalanceText -Text '30,414,757 200/300' -Deep $false -PlainMax 150) 200
Check-Equal '1 수 고르기: 쌍이면 상한을 보지 않음 (공물 20/30)' (Resolve-DgBalanceText -Text '30,414,757 160/300 20/30' -Deep $true -PlainMax 15) 20

# ── 가짜 게임: 화면 이름과 은동전 수만 가지고, 워커가 부르는 읽기 · 입력을 대신함 ──
$script:contentTag = '[사냥터]'; $script:customMode = $false; $deepMode = $false; $ocrKoreanEngine = $null
$dgSweepCost = 10; $dgFullCost = 20; $dgValidCosts = @(10, 20); $dgBalanceMax = 150; $dgCurrencyName = '은동전'
$timeoutEntry = 45; $timeoutPartyMatch = 300; $timeoutClear = 900
# 자리는 원문의 값 그대로가 아니라 서로 다른 이름표면 충분합니다 (누른 자리를 이름으로 적으려고)
$rgDgCoinBalance = @(1, 1, 1, 1); $rgQuestTracker = @(2, 1, 1, 1); $rgHtDifficulty = @(3, 1, 1, 1); $rgClearExit = @(4, 1, 1, 1)
$rgHtCardButton = @(5, 1, 1, 1); $rgHtCardButtonAlt = @(5, 2, 1, 1); $rgHtLootButton = @(6, 1, 1, 1); $rgHtLootButtonAlt = @(6, 2, 1, 1)
$ptHtCardButton = @(10, 0); $ptHtLootButton = @(11, 0); $ptDgPartyFind = @(12, 0); $ptDgEnterFinal = @(13, 0); $ptHtNewMission = @(14, 0); $ptHtClose = @(15, 0)
$ptDgResultExit = @(16, 0); $ptClearCenter = @(17, 0); $ptDgRetry = @(18, 0)
$POINT_NAMES = @{ 10 = '임무 카드'; 11 = '더블 루팅'; 12 = '파티 찾기'; 13 = '입장하기'; 14 = '새 임무 선택'; 15 = '닫기 X'; 16 = '나가기'; 17 = '화면 터치'; 18 = '다시 하기' }

function New-Game {
  # 시험 한 줄의 처음 상태. 준 것만 바꿉니다
  param([hashtable]$Set = @{})
  $script:sim = @{
    Screen = 'first'; Below = 'field'; Coins = 50; Clicks = @(); Log = @(); Order = @(); Clock = [datetime]'2026-12-25T09:00:00'
    ReadTexts = $null; ReadCount = 0; ReadHook = $null; Looks = $null; LookCount = 0; Scales = @(); ParkHook = $null; ParkCount = 0; SkippedByUser = $false; Popups = 0
    Freeze = 1; SkipReasons = @(); ClickCount = 0   # ReadHook = 재화 줄을 읽기 직전에 그 차례(1, 2 …)를 받아 부르는 것, Freeze = 못 뜬 뒤 되살아나기까지의 탐침 수, SkipReasons = 그 차례의 클릭을 생략할 까닭('' = 누름)
  }
  foreach ($key in $Set.Keys) { $script:sim[$key] = $Set[$key] }
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''; $script:lastClickSkipDetail = ''; $script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0
  $script:captureFailTotalMs = [double]0; $script:captureFailingSince = $null
  $script:userYieldTotalMs = [double]0; $script:userTouchTotalMs = [double]0; $script:resultScreenSkippedByUser = $false; $script:dgToggleClicked = $false; $script:dgToggleRechecked = $true; $script:dgCostImeBlocked = $false
}
function Write-RunLog { param([string]$Message) $script:sim.Log += $Message }
function Get-Date { return $script:sim.Clock }
function Start-Sleep {
  param([double]$Seconds, [int]$Milliseconds)
  $script:sim.Clock = $script:sim.Clock.AddMilliseconds($Seconds * 1000 + $Milliseconds)
  if ($script:sim.Clock -gt [datetime]'2026-12-25T11:00:00') { throw '가짜 시각이 두 시간을 넘음 (끝나지 않는 고리)' }
}
function Lose-Screen {
  # 화면을 못 뜸 (진짜는 Register-CaptureFailure)
  if (-not $script:screenCaptureFailing) { $script:captureFailingSince = Get-Date }
  $script:screenCaptureFailing = $true; $script:captureFailSerial++; $script:captureLossSerial++
}
function Regain-Screen {
  # 화면이 다시 떠짐 (진짜는 Register-CaptureSuccess) - 끊겨 있던 시간을 누적에 더함
  if ($script:screenCaptureFailing) { $script:captureFailTotalMs += ((Get-Date) - $script:captureFailingSince).TotalMilliseconds }
  $script:screenCaptureFailing = $false; $script:captureFailingSince = $null
}
function Focus-Game { param($Game) }
function Test-UserRecentlyActive { return $false }
function Wait-UserYieldEnd { param($Game, $Context) }
function Invoke-UserYieldWithDeadline { param($Game, $Context, $Deadline, $SeenYieldMs) }
function Invoke-PurchasePopupSweep { param($Game) $script:sim.Order += '팝업 정리'; return $false }
function Close-WeeklyCoopResetPopup { param($Game, $LogPrefix) return $false }
function Test-NoticeBoardPopup { param($Game) return $false }
function Click-NoticeBoardClose { param($Game) }
function Test-DgImePopupVisible { param($Game) return $false }
function Resolve-DgEnterConfirmPopup { param($Game) return $false }
function Resolve-HtEntryAfterYield { param($Game) return 'entered' }
function Test-RunEndedMeanwhile { param($Game, [string]$Kind) return $false }   # 가려진 사이 판이 끝난 때는 test_run_ended_meanwhile 이 봅니다
function Wait-DgTributeCostSettles { param($Game, $ValidCosts, $ExpectedCost) return @{ Matched = $true; Value = $ExpectedCost } }
function Invoke-AfterEntryKeys { param($Game, $LogPrefix) }
function Press-KeyOnce { param($VirtualKey) $script:lastKeyPerformed = $true; $script:lastKeySkipReason = ''; $script:sim.Clicks += "키 $VirtualKey" }
function Press-KeyVerified { param($Game, $VirtualKey, $Label) $script:lastKeyPerformed = $true; $script:lastKeySkipReason = ''; $script:sim.Clicks += "키 $VirtualKey"; return $true }
function Get-GameOcrText { param($Game) return '' }
function Test-SafeStopDuringCaptureFail { $script:sim.Order += '동결 진입점' }
function Test-CaptureRecovered { param($Game) $script:sim.Order += '탐침'; $script:sim.Freeze--; if ($script:sim.Freeze -le 0) { Regain-Screen }; return (-not $script:screenCaptureFailing) }
function Find-HtEntryButtonPoint { param($Game) if (-not $script:screenCaptureFailing -and $script:sim.Screen -eq 'first') { return @{ X = 1; Y = 1 } }; return $null }
function Find-HtNewMissionPoint { param($Game) if (-not $script:screenCaptureFailing -and $script:sim.Screen -eq 'result') { return @{ X = 2; Y = 2 } }; return $null }
function Test-DungeonClearPrompt { param($Game) return ($script:sim.Screen -eq 'clear') }
function Test-HomeEndEscHud { param($Game) return ($script:sim.Screen -in @('field', 'inside')) }
function Find-GameTextPoint { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $SearchText, $ExactText, $Scale) if ($ReferenceX -eq 3 -and $script:sim.Screen -eq 'first') { return @{ X = 3; Y = 3 } }; return $null }
function Confirm-DifficultySelected { param($Game, $ClickPoint, $Label, $RefindPoint) return $true }
function Test-DifficultySelectedAt { param($Game, $ScreenPoint) return $true }
function Move-CursorOutsideGame {
  param($Game)
  $script:sim.ParkCount++; $script:sim.Order += '커서 빼기'
  if ($script:sim.ParkHook) { & $script:sim.ParkHook }
}
function Read-FakeCoinRow {
  # 재화 줄: 결과 화면은 '가진 수/최대 수', 첫 화면은 수가 없음. ReadTexts 를 주면 그 차례대로 ($null = 화면을 못 뜸)
  param($Scale, [string]$By)
  $script:sim.Scales += $Scale; $script:sim.Order += "잔량 읽기 x$Scale"; $script:sim.ReadCount++
  if ($script:sim.ReadHook) { & $script:sim.ReadHook $script:sim.ReadCount }
  $text = ''
  if ($null -ne $script:sim.ReadTexts) {
    if ($script:sim.ReadCount -gt $script:sim.ReadTexts.Count) { throw '준 글보다 더 읽음' }
    $text = $script:sim.ReadTexts[$script:sim.ReadCount - 1]
    if ($null -eq $text) { Lose-Screen }
  } elseif ($script:sim.Screen -eq 'result') {
    if ($By -eq '글') { throw '결과 화면의 재화 줄은 낱말로 읽어야 함 (글로 읽는 함수는 창 좌표를 못 읽으면 예외를 던짐)' }
    $text = $(if ($deepMode) { "30,246,153 014/150 $($script:sim.Coins)/15" } else { "30,414,757 $($script:sim.Coins)/150" })
  }
  return $text
}
function Get-GameRegionOcrText {
  param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine)
  if ($ReferenceX -eq 2) { return $(if ($script:sim.Screen -eq 'inside') { '몬스터 소탕 45회' } else { '주간 목표 모험가 길드의 정기 의뢰' }) }
  if ($ReferenceX -ne 1) { return '' }
  $text = Read-FakeCoinRow -Scale $Scale -By '글'
  if ($null -eq $text) { throw '창 좌표를 못 읽음' }   # 진짜도 던짐 (-ThrowOnWindowRectFailure)
  return $text
}
function Get-GameRegionOcrWords {
  param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine)
  $text = Read-FakeCoinRow -Scale $Scale -By '낱말'   # 못 뜨면 진짜도 빈 배열
  return @("$text" -split ' ' | Where-Object { $_ } | ForEach-Object { @{ Text = $_; X = 0; Y = 0 } })
}
function Read-HtCoinShortage {
  param($Game)
  $script:sim.LookCount++; $script:sim.Order += '첫 화면 색'
  if ($null -ne $script:sim.Looks) {
    if ($script:sim.LookCount -gt $script:sim.Looks.Count) { throw '준 것보다 더 봄' }
    $look = $script:sim.Looks[$script:sim.LookCount - 1]
    if ($null -eq $look) { Lose-Screen } else { Regain-Screen }
    return $look
  }
  if ($script:sim.Coins -lt 10) { return 'short' }
  if ($script:sim.Coins -lt 20) { return 'doubleShort' }
  return 'none'
}
function Set-DgToggleCard {
  # 카드 상태를 원하는 쪽으로 맞춤. 이미 그 상태면 누르지 않음 (진짜 함수와 같은 약속)
  param($Game, $Region, $AltRegion, $ClickPoint, $WantSelected, $Label)
  $key = $(if ($Label -eq '더블 루팅') { 'DoubleOn' } else { 'MissionOn' })
  $script:dgToggleClicked = $false; $script:dgToggleRechecked = $true
  if ([bool]$script:sim[$key] -ne [bool]$WantSelected) {
    $script:sim.Clicks += $Label; $script:dgToggleClicked = $true
    if ($key -eq 'DoubleOn' -and $WantSelected -and $script:sim.Coins -lt 20) { $script:sim.Popups++; return $false }   # 흐린 더블 루팅 → '은동전이 부족합니다' 창
    $script:sim[$key] = [bool]$WantSelected
  }
  return $true
}
function Get-DgTributeCost {
  param($Game, $ValidCosts)
  if ($script:sim.DoubleOn) { return 20 }
  if ($script:sim.MissionOn) { return 10 }
  return $null
}
function Click-ScreenPoint {
  param($X, $Y)
  if ([int]$X -eq 18) { Click-GamePoint -Game $null -ReferenceX 18 -ReferenceY 0; return }   # 글자로 찾은 '다시 하기'
  $script:lastClickPerformed = $true; $script:lastClickSkipReason = ''                        # 난이도 알약
}
function Find-DgRetryButtonPoint { param($Game) if (-not $script:screenCaptureFailing -and $script:sim.Screen -eq 'result') { return @{ X = 18; Y = 0 } }; return $null }
function Click-GamePoint {
  param($Game, $ReferenceX, $ReferenceY)
  $script:sim.ClickCount++
  $reason = $(if ($script:sim.ClickCount -le $script:sim.SkipReasons.Count) { $script:sim.SkipReasons[$script:sim.ClickCount - 1] } else { '' })
  $script:lastClickPerformed = (-not $reason); $script:lastClickSkipReason = $reason
  if ($reason) { return }
  $script:sim.Clicks += $POINT_NAMES[[int]$ReferenceX]; $script:sim.Order += "누름 $($POINT_NAMES[[int]$ReferenceX])"
  switch ([int]$ReferenceX) {
    12 { if ($script:sim.Screen -eq 'first') { Enter-Hunt } }
    13 { if ($script:sim.Screen -eq 'first') { Enter-Hunt } }
    14 { if ($script:sim.Screen -eq 'result') { $script:sim.Screen = 'first'; $script:sim.Below = 'result' } }
    15 { if ($script:sim.Screen -eq 'first') { $script:sim.Screen = $script:sim.Below } }
    16 { if ($script:sim.Screen -eq 'result') { $script:sim.Screen = 'field' } }
    17 { if ($script:sim.Screen -eq 'clear') { $script:sim.Screen = 'result' } }
    18 { if ($script:sim.Screen -eq 'result') { $script:sim.Screen = 'option' } }
  }
}
function Enter-Hunt {
  # 모자라면 게임이 들여보내지 않음 (12-25 실측은 임무 카드를 끈 때뿐이라, 여기서는 '화면이 그대로'로만 둠)
  $cost = $(if ($script:sim.DoubleOn) { 20 } elseif ($script:sim.MissionOn) { 10 } else { 0 })
  if ($script:sim.Coins -lt $cost) { return }
  $script:sim.Coins -= $cost; $script:sim.Screen = 'inside'
}
function Wait-ForScreen { param($Game, $TimeoutSeconds, $Description, $Condition) if (-not (& $Condition)) { throw "시간 초과: $Description ($TimeoutSeconds 초)" } }
function Wait-ForDungeonClearScreen { param($Game, $TimeoutSeconds, [switch]$DungeonMode, $FindResultButton) $script:sim.Screen = 'clear'; return 'clear' }
function Wait-ForResultScreen {
  param($Game, $MissingMessage, $FindRetryButton, $PastResultCondition)
  if ($script:sim.SkippedByUser) { $script:sim.Screen = 'first'; $script:sim.Below = 'result'; $script:resultScreenSkippedByUser = $true; return $null }
  return @{ X = 2; Y = 2 }
}
$safeStopFlagPath = Join-Path ([IO.Path]::GetTempPath()) "honeynogi_test_coin_stop_$PID.flag"   # 안전 중지 신호 (있는 줄만 만듦)
function Invoke-SafeStopExitIfRequested { param($Game) $script:sim.Order += '안전 중지 확인'; & $realSafeStop -Game $Game }
function Get-DgStageEnterButtonText { param($Game) return $(if ($script:sim.Screen -eq 'option') { 'Space 입장하기' } else { '' }) }
function Read-DgTitleText { param($Game) return '' }
function Test-DgQuestStageMatch { param($QuestText, $Stage) return $false }
$game = [System.Diagnostics.Process]::GetCurrentProcess()

# ── 2. 결과 화면의 두 번 확인 ──
$coinRow = '30,414,757'
$DISTURBED = '[사냥터] 은동전 잔량을 읽는 동안 사용자 조작을 기다렸습니다 - 결과 화면이 그대로인지 다시 보고 누릅니다'
$COVERED = '[사냥터] 은동전 잔량을 읽는 동안 게임 화면을 보지 못한 때가 있었습니다 - 결과 화면이 그대로인지 다시 보고 누릅니다'
$UNREAD = '[사냥터] 은동전 잔량을 읽지 못했습니다 - 결과 화면이 그대로인지 다시 보고 누릅니다'
foreach ($row in @(
    # 이름, 읽히는 글 차례($null = 화면을 못 뜸), 돌려주는 수, 읽은 배율, 남기는 글, 결과 화면이 넘어갔을 수 있다고 보는지
    @('넉넉하면 한 번만',                     @("$coinRow 50/150"),                        50,    '4',   ''),
    @('두 카드 몫과 같으면 한 번만',            @("$coinRow 20/150"),                        20,    '4',   ''),
    @('못 읽으면 한 번만, 모름',               @(''),                                       $null, '4',   $UNREAD, $true),
    @('수만 보이면 모름 (옵션 화면으로 넘어감)', @("$coinRow 14"),                            $null, '4',   $UNREAD, $true),
    @('모자라면 배율 5 로 한 번 더 - 같음',     @("$coinRow 5/150", "$coinRow 5/150"),       5,     '4 5', ''),
    @('19개도 한 번 더',                      @("$coinRow 19/150", "$coinRow 19/150"),     19,    '4 5', ''),
    @('0개 두 번',                           @("$coinRow 0/150", "$coinRow 0/150"),       0,     '4 5', ''),
    @('다시 읽으니 다름',                     @("$coinRow 4/150", "$coinRow 14/150"),      $null, '4 5', '[사냥터] 은동전 잔량이 4개로 읽혔다가 14개로 읽혀 멈추지 않습니다 - 결과 화면이 그대로인지 다시 보고 누릅니다', $true),
    @('다시 읽으니 넉넉함',                    @("$coinRow 5/150", "$coinRow 50/150"),      $null, '4 5', '[사냥터] 은동전 잔량이 5개로 읽혔다가 50개로 읽혀 멈추지 않습니다 - 결과 화면이 그대로인지 다시 보고 누릅니다', $true),
    @('다시 못 읽음',                        @("$coinRow 0/150", ''),                     $null, '4 5', '[사냥터] 은동전 잔량이 0개로 읽혔다가 다시 읽히지 않아 멈추지 않습니다 - 결과 화면이 그대로인지 다시 보고 누릅니다', $true),
    @('다시 읽으니 다음 화면 (수만)',           @("$coinRow 14/150", "$coinRow 14"),         $null, '4 5', '[사냥터] 은동전 잔량이 14개로 읽혔다가 다시 읽히지 않아 멈추지 않습니다 - 결과 화면이 그대로인지 다시 보고 누릅니다', $true),
    @('첫 읽기에서 화면을 못 뜸',               @($null, ''),                                $null, '4',   $UNREAD, $true),
    @('둘째 읽기에서 화면을 못 뜸',             @("$coinRow 5/150", $null),                  $null, '4 5', '[사냥터] 은동전 잔량이 5개로 읽혔다가 다시 읽히지 않아 멈추지 않습니다 - 결과 화면이 그대로인지 다시 보고 누릅니다', $true))) {
  New-Game @{ Screen = 'result'; ReadTexts = $row[1] }
  $got = Get-DgResultCoinBalance -Game $game
  Check-Equal "2 결과 화면: $($row[0])" $got $row[2]
  Check-Equal "2 결과 화면: $($row[0]) - 읽은 배율" ($sim.Scales -join ' ') $row[3]
  Check-Equal "2 결과 화면: $($row[0]) - 글" ($sim.Log -join ' / ') $row[4]
  Check-Equal "2 결과 화면: $($row[0]) - 넘어갔을 수 있음" $script:resultScreenSkippedByUser ([bool]$row[5])
  # 커서는 읽을 때마다 바로 앞에서 뺌
  Check-Equal "2 결과 화면: $($row[0]) - 차례" ($sim.Order -join ' → ') (@($row[3] -split ' ' | ForEach-Object { "커서 빼기 → 잔량 읽기 x$_" }) -join ' → ')
}
New-Game @{ Screen = 'result'; ReadTexts = @("$coinRow 5/150", "$coinRow 5/150"); ParkAt = @(); ParkHook = { $script:sim.ParkAt += [int]($script:sim.Clock - [datetime]'2026-12-25T09:00:00').TotalMilliseconds } }
[void](Get-DgResultCoinBalance -Game $game)
Check-Equal '2 결과 화면: 두 번 사이 0.7초, 커서는 쉰 뒤에 다시 뺌' "$($sim.ParkAt -join ' ') / $([int]($sim.Clock - [datetime]'2026-12-25T09:00:00').TotalMilliseconds)" '0 700 / 700'
New-Game @{ Screen = 'result'; Coins = 5; ParkHook = { $script:userYieldTotalMs += 3000; $script:userTouchTotalMs += 3000 } }
Check-Equal '2 결과 화면: 사용자 조작을 기다린 뒤에도 결과 화면이면 그 수를 씀' "$(Get-DgResultCoinBalance -Game $game) $($script:resultScreenSkippedByUser) $($sim.Log -join ' / ')" "5 True $DISTURBED"
New-Game @{ Screen = 'result'; Coins = 50; ReadHook = { $script:userYieldTotalMs += 60000 } }
Check-Equal '2 결과 화면: 손을 안 댄 채 기다렸으면(다른 창이 덮음 · 본체로 넘어와 창 크기를 살펴봄) 못 본 때가 있었다고 적음' "$(Get-DgResultCoinBalance -Game $game) $($script:resultScreenSkippedByUser) $($sim.Log -join ' / ')" "50 True $COVERED"
# 첫 번 커서를 뺀 바로 뒤 사용자가 도로 넣어 '14/150' 의 앞자리를 덮은 때. 다시 빼고 읽으므로 4개로 정하지 않음
New-Game @{ Screen = 'result'; ParkHook = { $script:sim.Coins = $(if ($script:sim.ParkCount -eq 1) { 4 } else { 14 }) } }
Check-Equal '2 결과 화면: 사용자가 커서를 도로 넣어 두 번 다 덮일 뻔함' "$(Get-DgResultCoinBalance -Game $game) $($script:resultScreenSkippedByUser) $($sim.Log -join ' / ')" `
  ' True [사냥터] 은동전 잔량이 4개로 읽혔다가 14개로 읽혀 멈추지 않습니다 - 결과 화면이 그대로인지 다시 보고 누릅니다'
# 다시 뺄 때 사용자를 기다렸어도 모자란 것이 그대로면 그 수를 씀 (나가는 단추는 화면이 보일 때만 누름)
New-Game @{ Screen = 'result'; Coins = 5; ParkHook = { if ($script:sim.ParkCount -eq 2) { $script:userYieldTotalMs += 3000; $script:userTouchTotalMs += 3000 } } }
Check-Equal '2 결과 화면: 둘째 앞에서 사용자를 기다린 때' "$(Get-DgResultCoinBalance -Game $game) $($script:resultScreenSkippedByUser) $($sim.Log -join ' / ')" "5 True $DISTURBED"
New-Game @{ Screen = 'result'; Coins = 50 }; $script:resultScreenSkippedByUser = $true
Check-Equal '2 결과 화면: 사용자가 넘긴 판이라는 표시는 조용히 읽어도 그대로' "$(Get-DgResultCoinBalance -Game $game) $($script:resultScreenSkippedByUser)" '50 True'
$deepMode = $true; $dgFullCost = 2; $dgSweepCost = 2; $dgBalanceMax = 15; $dgCurrencyName = '마족공물'; $script:contentTag = '[심층]'
foreach ($row in @(
    @('2개면 한 번만',                 @('30,246,153 014/150 2/15'),                                2,     '4'),
    @('1개는 배율 5 로 한 번 더 - 같음', @('30,246,153 014/150 1/15', '30,246,153 014/150 1/15'),     1,     '4 5'),
    @('배율 4 가 모르면 5 로 정하지 않음', @('30,254,916 14 /150 2/'),                                 $null, '4'),
    @('다시 읽으니 다름',               @('30,246,153 014/150 1/15', '30,246,153 014/150 2/15'),     $null, '4 5'))) {
  New-Game @{ Screen = 'result'; ReadTexts = $row[1] }
  Check-Equal "2 심층: $($row[0])" (Get-DgResultCoinBalance -Game $game) $row[2]
  Check-Equal "2 심층: $($row[0]) - 읽은 배율" ($sim.Scales -join ' ') $row[3]
}
Check-Equal '2 심층: 글' ($sim.Log -join ' / ') '[심층] 마족공물 잔량이 1개로 읽혔다가 2개로 읽혀 멈추지 않습니다 - 결과 화면이 그대로인지 다시 보고 누릅니다'
New-Game @{ Screen = 'option'; ReadTexts = @('', '', '30,242,255 014 뗳2 011,695') }
Check-Equal '2 심층 옵션 화면: 셋째 배율에서 찾은 수' (Get-DgCoinBalance -Game $game) 2
Check-Equal '2 심층 옵션 화면: 읽은 배율 셋' ($sim.Scales -join ' ') '4 5 3'
New-Game @{ Screen = 'option'; ReadTexts = @('30,242,255 014 뗳2 011,695') }
Check-Equal '2 심층 옵션 화면: 첫 배율에서 읽히면 한 번만' "$(Get-DgCoinBalance -Game $game) $($sim.Scales -join ' ')" '2 4'
$deepMode = $false; $dgFullCost = 20; $dgSweepCost = 10; $dgBalanceMax = 150; $dgCurrencyName = '은동전'; $script:contentTag = '[사냥터]'
New-Game @{ Screen = 'option'; ReadTexts = @('30,267,253 14') }
Check-Equal '2 옵션 화면: 한 번 읽고, 커서를 빼거나 표시를 세우지 않음' "$(Get-DgCoinBalance -Game $game) $($sim.Scales -join ' ') $($sim.ParkCount) $($script:resultScreenSkippedByUser) $($sim.Log.Count)" '14 4 0 False 0'
New-Game @{ Screen = 'option'; ReadTexts = @($null) }
Check-Equal '2 옵션 화면: 창 좌표를 못 읽으면 예전처럼 예외 (모자란 것으로 보지 않음)' $(try { "모름으로 넘김 $(Get-DgCoinBalance -Game $game)" } catch { $_.Exception.Message }) '창 좌표를 못 읽음'

# ── 3. 첫 화면의 색 ──
function New-Color { param([int[]]$Rgb) if ($null -eq $Rgb) { return $null }; return [pscustomobject]@{ R = $Rgb[0]; G = $Rgb[1]; B = $Rgb[2] } }
$grey = @(53, 59, 64); $bright = @(129, 99, 255); $dim = @(78, 64, 164); $redCost = @(218, 62, 60)
foreach ($row in @(
    # 이름, 임무 단추, 더블 단추, [입장하기], 기대. $null = 그 칸에 빨간 비용이 없음
    @('넉넉함 - 빨간 비용이 없음',                      $null,   $null,   $bright,       'none'),
    @('10개 미만 - 임무 선택됨 ([입장하기] 흐림)',        $grey,   $null,   $dim,          'short'),
    @('10개 미만 - 임무 꺼짐 ([입장하기] 밝음)',          $grey,   $null,   $bright,       'short'),
    @('10 ~ 19개 - 더블 루팅만 회색',                   $null,   $grey,   $bright,       'doubleShort'),
    @('임무도 더블도 빨강이면 10개 미만',                 $grey,   $grey,   $dim,          'short'),
    @('빨간 비용이 있어도 [입장하기] 색을 모르면 아님',    $grey,   $null,   @(20, 20, 20), 'none'),
    @('[입장하기]를 못 읽으면 아님',                     $grey,   $null,   $null,         'none'),
    @('임무 단추가 회색이 아니고 [입장하기]가 밝으면 아님', $bright, $null,   $bright,       'none'),
    @('더블 단추가 회색이 아니면 아님',                   $null,   $bright, $bright,       'none'),
    @('더블만 회색인데 [입장하기]가 흐리면 아님',          $null,   $grey,   $dim,          'none'))) {
  Check-Equal "3 첫 화면의 색: $($row[0])" (Resolve-HtCoinShortage -MissionButton (New-Color $row[1]) -DoubleButton (New-Color $row[2]) -EnterButton (New-Color $row[3])) $row[4]
}
foreach ($row in @(
    @('같은 색',          $grey,          $true),
    @('채널마다 16까지',   @(69, 43, 80),  $true),
    @('빨강이 17',        @(70, 59, 64),  $false),
    @('초록이 -17',       @(53, 42, 64),  $false),
    @('파랑이 17',        @(53, 59, 81),  $false),
    @('못 읽음',          $null,          $false))) {
  Check-Equal "3 색 비교: $($row[0])" (Test-ColorNear -Color (New-Color $row[1]) -Want $grey) $row[2]
}

function New-Pixels {
  # 시험용 그림: 바탕 한 색 + 네모 여럿 @(왼쪽, 위, 폭, 높이, 색). Get-BitmapBgraBytes 와 같은 모양
  param([int]$Width, [int]$Height, [int[]]$Back, [object[]]$Boxes)
  $bytes = New-Object byte[] ($Width * $Height * 4)
  for ($at = 0; $at -lt $bytes.Length; $at += 4) { $bytes[$at] = $Back[2]; $bytes[$at + 1] = $Back[1]; $bytes[$at + 2] = $Back[0]; $bytes[$at + 3] = 255 }
  foreach ($box in $Boxes) {
    for ($y = $box[1]; $y -lt $box[1] + $box[3]; $y++) {
      for ($x = $box[0]; $x -lt $box[0] + $box[2]; $x++) { $at = ($y * $Width + $x) * 4; $bytes[$at] = $box[4][2]; $bytes[$at + 1] = $box[4][1]; $bytes[$at + 2] = $box[4][0] }
    }
  }
  return [pscustomobject]@{ Bytes = $bytes; Stride = $Width * 4; Width = $Width; Height = $Height }
}
function Get-CardText { param($Color) if ($null -eq $Color) { return '없음' }; return "$($Color.R) $($Color.G) $($Color.B)" }
# 숫자 가운데 (150, 40) → 단추 칸은 (55, 82) 부터 12 x 20. 그 자리만 회색으로 칠해 두고 바탕은 다른 색
$buttonBox = @(55, 82, 12, 20, $grey)
foreach ($row in @(
    # 이름, 빨간 덩어리(왼쪽, 위, 폭, 높이, 색), 기대
    @('숫자 크기 18 x 15',                 @(141, 33, 18, 15, $redCost),         '53 59 64'),
    @('화소 40개면 봄',                    @(146, 38, 8, 5, $redCost),           '53 59 64'),
    @('화소 39개면 안 봄',                  @(144, 39, 13, 3, $redCost),          '없음'),
    @('폭 30은 봄 (끝에서 끝 29)',          @(135, 33, 30, 15, $redCost),         '53 59 64'),
    @('폭 31은 안 봄',                     @(135, 33, 31, 15, $redCost),         '없음'),
    @('높이 24는 봄 (끝에서 끝 23)',         @(141, 28, 18, 24, $redCost),         '53 59 64'),
    @('높이 25는 안 봄',                    @(141, 28, 18, 25, $redCost),         '없음'),
    @('빨강이 190 이면 봄',                 @(141, 33, 18, 15, @(190, 70, 70)),   '53 59 64'),
    @('빨강이 189 면 안 봄',                @(141, 33, 18, 15, @(189, 60, 60)),   '없음'),
    @('빨강과 초록 차이 119 면 안 봄',        @(141, 33, 18, 15, @(200, 81, 81)),   '없음'),
    @('초록과 파랑 차이 25 면 안 봄 (주황)',   @(141, 33, 18, 15, @(230, 90, 65)),   '없음'),
    @('칸 밖(왼쪽)은 안 봄',                @(100, 33, 15, 15, $redCost),         '없음'))) {
  $pixels = New-Pixels -Width 260 -Height 140 -Back @(30, 30, 30) -Boxes @(, $row[1]; , $buttonBox)
  Check-Equal "3 빨간 비용: $($row[0])" (Get-CardText (Get-HtCostCard -Pixels $pixels -Left 115 -Top 6 -Width 80 -Height 58)) $row[2]
}

# 두 번 확인 · 화면을 못 뜸
foreach ($row in @(
    # 이름, 보이는 것 차례($null = 화면을 못 뜸), 기대, 본 횟수, 쉰 시간(ms), 동결 진입점을 거친 횟수
    @('넉넉하면 한 번만 봄',                      @('none'),                                    'none',        1, 0,    0),
    @('모자람 둘이 같음',                         @('short', 'short'),                          'short',       2, 700,  0),
    @('더블만 모자람 둘이 같음',                   @('doubleShort', 'doubleShort'),              'doubleShort', 2, 700,  0),
    @('둘째가 넉넉함',                            @('short', 'none'),                           'none',        2, 700,  0),
    @('둘이 서로 다른 모자람',                     @('short', 'doubleShort'),                    'none',        2, 700,  0),
    # 못 뜬 뒤 처음 되살아난 판독($null 바로 뒤)은 세지도 정하지도 않음
    @('첫 번을 못 뜸 - 되살아난 뒤 새로 두 번',      @($null, 'short', 'short', 'short'),          'short',       4, 3400, 1),
    @('되살아난 첫 판독이 넉넉함 - 그것으로 정하지 않음', @($null, 'none', 'short', 'short'),       'short',       4, 3400, 1),
    @('되살아난 첫 판독이 모자람 - 그것으로 정하지 않음', @($null, 'short', 'none'),                'none',        3, 2700, 1),
    @('둘째를 못 뜸 - 앞의 것은 버리고 새로 두 번',  @('short', $null, 'short', 'short', 'short'), 'short',       5, 4100, 1),
    @('둘째를 못 뜸 - 되살아난 뒤 넉넉함',          @('short', $null, 'none', 'none'),            'none',        4, 3400, 1),
    @('여러 번 못 뜸',                            @($null, $null, $null, 'none', 'none'),       'none',        5, 6700, 3),
    @('두 번 끊겨도 되살아난 뒤 제대로 두 번',      @('short', $null, 'short', $null, 'short', 'short', 'short'), 'short', 7, 6800, 2),
    @('끊긴 시간은 10초에 안 들어감 (1분 끊김)',    (@($null) * 30 + @('short', 'short', 'short')), 'short',    33, 61400, 30),
    # 제대로 뜬 시간이 10초가 되면 끝: 0.7초씩 열다섯 번 = 첫 판독 1 + 끊긴 회전 14 x 판독 2
    @('끊겼다 이어졌다를 끝없이 되풀이 - 그냥 진행', (@('short') + @($null, 'short') * 30),          'none',     29, 38500, 14))) {
  New-Game @{ Looks = $row[1] }
  Check-Equal "3 두 번 확인: $($row[0])" (Get-HtCoinShortage -Game $game) $row[2]
  Check-Equal "3 두 번 확인: $($row[0]) - 본 횟수 · 쉰 시간" "$($sim.LookCount) $([int]($sim.Clock - [datetime]'2026-12-25T09:00:00').TotalMilliseconds)" "$($row[3]) $($row[4])"
  Check-Equal "3 두 번 확인: $($row[0]) - 못 뜬 회전마다 동결 진입점" (@($sim.Order | Where-Object { $_ -eq '동결 진입점' }).Count) $row[5]
}

# ── 4. 사냥터 한 판 ──
function Invoke-HuntFlow {
  # 설정과 가짜 게임으로 한 판을 끝까지. 돌려주는 글 = '종료 코드 | 누른 것 | 남은 은동전 · 끝난 화면'
  param([hashtable]$Settings, [hashtable]$Set)
  $htUseCoin = $true; $htDoubleLoot = $false; $htLootFallback = $false; $htMatching = '바로 입장'; $htDifficulty = '일반'
  foreach ($key in $Settings.Keys) { Set-Variable -Name $key -Value $Settings[$key] }
  $merged = @{ MissionOn = $true; DoubleOn = $false }
  foreach ($key in $Set.Keys) { $merged[$key] = $Set[$key] }
  New-Game $merged
  $exitText = '끝까지 옴'
  try { Invoke-HuntingGroundCycle -Game $game | Out-Null } catch { $exitText = $(if ($_.Exception.Message -like 'EXIT:*') { $_.Exception.Message.Substring(5) } else { "오류($($_.Exception.Message))" }) }
  return "$exitText | $($script:sim.Clicks -join ', ') | $($script:sim.Coins) $($script:sim.Screen)"
}
function Get-DoneLine { $done = @($script:sim.Log | Where-Object { $_.StartsWith('[완료]') }); return $(if ($done.Count -eq 0) { '(없음)' } else { $done[$done.Count - 1] }) }
$bothOn = @{ htDoubleLoot = $true; htLootFallback = $true }; $bothStrict = @{ htDoubleLoot = $true }; $party = @{ htMatching = '파티찾기' }
$tail = ' - 사냥터에서 나가고 자동화를 마칩니다'
foreach ($row in @(
    # 이름, 설정, 처음 상태, 기대(종료 코드 | 누른 것 | 남은 은동전 · 끝난 화면), 마지막 [완료] 줄
    # 첫 화면
    @('첫 화면 5개 - 아무것도 누르지 않고 X 로 나감', @{}, @{ Coins = 5 },
      '4 | 닫기 X | 5 field', "[완료] 은동전 10개 미만 (소탕에 10개 필요) - 소진$tail"),
    @('첫 화면 5개 · 파티찾기 - [파티 찾기]를 누르지 않음', $party, @{ Coins = 5 },
      '4 | 닫기 X | 5 field', "[완료] 은동전 10개 미만 (소탕에 10개 필요) - 소진$tail"),
    @('첫 화면 5개 · 임무가 꺼져 있음', @{}, @{ Coins = 5; MissionOn = $false },
      '4 | 닫기 X | 5 field', "[완료] 은동전 10개 미만 (소탕에 10개 필요) - 소진$tail"),
    @('첫 화면 5개 · 더블 켬 + 소탕만 계속 켬', $bothOn, @{ Coins = 5 },
      '4 | 닫기 X | 5 field', "[완료] 은동전 10개 미만 (소탕에 10개 필요) - 소진$tail"),
    @('결과 화면에서 연 첫 화면 5개 - X 로 결과 화면, 나가기로 필드', @{}, @{ Coins = 5; Below = 'result' },
      '4 | 닫기 X, 나가기 | 5 field', "[완료] 은동전 10개 미만 (소탕에 10개 필요) - 소진$tail"),
    @('첫 화면 14개 · 더블 켬 + 소탕만 계속 켬 - 더블을 누르지 않고 소탕으로 들어가 한 판', $bothOn, @{ Coins = 14 },
      '4 | 입장하기, 화면 터치, 나가기 | 4 field', "[완료] 은동전 잔량 4개 (소탕에 10개 필요) - 소진$tail (cycle-done)"),
    @('첫 화면 14개 · 더블 켬 + 소탕만 계속 끔 - 나감', $bothStrict, @{ Coins = 14 },
      '4 | 닫기 X | 14 field', "[완료] 은동전 20개 미만 (더블 루팅 포함 20개 필요, '소탕만 계속' 옵션 꺼짐)$tail"),
    @('첫 화면 14개 · 더블 끔 - 그대로 소탕', @{}, @{ Coins = 14 },
      '4 | 입장하기, 화면 터치, 나가기 | 4 field', "[완료] 은동전 잔량 4개 (소탕에 10개 필요) - 소진$tail (cycle-done)"),
    @('첫 화면 10개 · 더블 끔 - 마지막 한 판', @{}, @{ Coins = 10 },
      '4 | 입장하기, 화면 터치, 나가기 | 0 field', "[완료] 은동전 잔량 0개 (소탕에 10개 필요) - 소진$tail (cycle-done)"),
    # 결과 화면
    @('넉넉함 · 소탕만 - 다음 판', @{}, @{ Coins = 50 },
      '0 | 입장하기, 화면 터치, 새 임무 선택 | 40 first', '(없음)'),
    @('넉넉함 · 더블 켬 - 다음 판', $bothOn, @{ Coins = 50 },
      '0 | 더블 루팅, 입장하기, 화면 터치, 새 임무 선택 | 30 first', '(없음)'),
    @('넉넉함 · 파티찾기 - 다음 판', $party, @{ Coins = 50 },
      '0 | 파티 찾기, 화면 터치, 새 임무 선택 | 40 first', '(없음)'),
    @('끝나고 10개 · 소탕만 - 다음 판', @{}, @{ Coins = 20 },
      '0 | 입장하기, 화면 터치, 새 임무 선택 | 10 first', '(없음)'),
    @('끝나고 9개 · 소탕만 - 나감', @{}, @{ Coins = 19 },
      '4 | 입장하기, 화면 터치, 나가기 | 9 field', "[완료] 은동전 잔량 9개 (소탕에 10개 필요) - 소진$tail (cycle-done)"),
    @('끝나고 14개 · 더블 켬 + 소탕만 계속 켬 - 다음 판', $bothOn, @{ Coins = 34 },
      '0 | 더블 루팅, 입장하기, 화면 터치, 새 임무 선택 | 14 first', '(없음)'),
    @('끝나고 14개 · 더블 켬 + 소탕만 계속 끔 - 나감', $bothStrict, @{ Coins = 34 },
      '4 | 더블 루팅, 입장하기, 화면 터치, 나가기 | 14 field', "[완료] 은동전 잔량 14개 (더블 루팅 포함 20개 필요, '소탕만 계속' 옵션 꺼짐)$tail (cycle-done)"),
    @('끝나고 20개 · 더블 켬 + 소탕만 계속 끔 - 다음 판', $bothStrict, @{ Coins = 40 },
      '0 | 더블 루팅, 입장하기, 화면 터치, 새 임무 선택 | 20 first', '(없음)'),
    @('결과 화면에서 시작 5개 - 나감', @{}, @{ Coins = 5; Screen = 'result' },
      '4 | 나가기 | 5 field', "[완료] 은동전 잔량 5개 (소탕에 10개 필요) - 소진$tail (cycle-done)"),
    @('결과 화면을 못 읽음 - 다음 판', @{}, @{ Coins = 5; Screen = 'result'; ReadTexts = @('') },
      '0 | 새 임무 선택 | 5 first', '(없음)'),
    @('커서가 5/1 을 덮어 50 - 다음 판 (첫 화면이 다시 잡음)', @{}, @{ Coins = 5; Screen = 'result'; ReadTexts = @('930,414,757 너50') },
      '0 | 새 임무 선택 | 5 first', '(없음)'),
    @('못 읽는 사이 첫 화면으로 넘어가 있음 - [파티 찾기] 자리를 누르지 않음', @{},
      @{ Coins = 50; Screen = 'result'; ReadHook = { param($readNumber) $script:sim.Screen = 'first'; $script:sim.Below = 'result' } },
      '0 |  | 50 first', '(없음)'),
    @('두 번 읽은 수가 다름 - 다음 판', @{}, @{ Coins = 14; Screen = 'result'; ReadTexts = @('30,414,757 4/150', '30,414,757 14/150') },
      '0 | 새 임무 선택 | 14 first', '(없음)'),
    @('사용자가 결과 화면을 넘김 - 첫 화면에는 수가 없어 다음 판', @{}, @{ Coins = 15; SkippedByUser = $true },
      '0 | 입장하기, 화면 터치 | 5 first', '(없음)'),
    # '은동전 사용' 꺼짐
    @("'은동전 사용' 꺼짐 - 아무것도 하지 않고 멈춤", @{ htUseCoin = $false }, @{ Coins = 50 },
      '4 |  | 50 first', "[완료] 사냥터는 '은동전 사용'을 켜야 시작할 수 있습니다 (한 판에 10개) - 컨트롤 패널의 사냥터 설정에서 켠 뒤 다시 시작해 주세요"))) {
  Check-Equal "4 한 판: $($row[0])" (Invoke-HuntFlow -Settings $row[1] -Set $row[2]) $row[3]
  Check-Equal "4 한 판: $($row[0]) - 마지막 [완료]" (Get-DoneLine) $row[4]
  Check-Equal "4 한 판: $($row[0]) - '은동전이 부족합니다' 창을 띄우지 않음" $sim.Popups 0
}
# 사용자가 결과 화면을 직접 넘긴 판: 재화 줄이 없는 화면이라 읽지 않음 (못 읽었다는 글도 남기지 않음). 모자란지는 다음 판의 첫 화면이 봄
[void](Invoke-HuntFlow -Settings @{} -Set @{ Coins = 15; SkippedByUser = $true })
Check-Equal '4 한 판: 사용자가 결과 화면을 넘김 - 잔량을 읽지 않음' "읽기 $($sim.Scales.Count) 커서 $($sim.ParkCount) 글 $(@($sim.Log | Where-Object { $_ -like '*잔량*' }).Count)" '읽기 0 커서 0 글 0'
[void](Invoke-HuntFlow -Settings $bothOn -Set @{ Coins = 14 })
Check-Equal '4 한 판: 14개 · 소탕만 계속 켬 - 알리는 글' (@($sim.Log | Where-Object { $_ -like '*20개 미만*' }) -join ' / ') '[사냥터] 은동전 20개 미만 (더블 루팅 포함 20개 필요) - 더블 루팅만 끄고 소탕(10개)으로 계속합니다'
[void](Invoke-HuntFlow -Settings $bothOn -Set @{ Coins = 14; DoubleOn = $true })
Check-Equal '4 한 판: 14개인데 더블 카드가 켜진 채 - 카드를 꺼서 소탕으로' ($sim.Clicks -join ', ') '더블 루팅, 입장하기, 화면 터치, 나가기'
[void](Invoke-HuntFlow -Settings @{ htUseCoin = $false } -Set @{ Coins = 50 })
Check-Equal "4 한 판: '은동전 사용' 꺼짐 - 화면을 건드리지도 보지도 않음" "$($sim.Order.Count)" '0'
[void](Invoke-HuntFlow -Settings @{} -Set @{ Coins = 5 })
Check-Equal '4 한 판: 첫 화면 확인은 카드를 만지기 전 (팝업 정리 → 색 두 번)' ((@($sim.Order) | Select-Object -First 3) -join ' → ') '팝업 정리 → 첫 화면 색 → 첫 화면 색'
[void](Invoke-HuntFlow -Settings @{} -Set @{ Coins = 50 })
Check-Equal '4 한 판: 결과 화면은 안전 중지를 먼저 보고, 커서를 뺀 뒤 읽음' (@($sim.Order | Where-Object { $_ -in @('안전 중지 확인', '커서 빼기') -or $_ -like '잔량 읽기*' }) -join ' → ') '안전 중지 확인 → 커서 빼기 → 잔량 읽기 x4'
# 안전 중지를 걸어 둔 판: 은동전이 모자라도 안전 중지로 마침 (던전과 같은 차례). 기다리는 자리가 뒤라 나가기를 놓치지 않음
foreach ($row in @(@('5개', 5), @('50개', 50))) {
  [IO.File]::WriteAllText($safeStopFlagPath, '')
  Check-Equal "4 안전 중지 예약: 결과 화면 $($row[0])" (Invoke-HuntFlow -Settings @{} -Set @{ Coins = $row[1]; Screen = 'result' }) "0 | 나가기 | $($row[1]) field"
  Check-Equal "4 안전 중지 예약: 결과 화면 $($row[0]) - 글 · 신호를 지움" "$(Get-DoneLine) $(Test-Path -LiteralPath $safeStopFlagPath)" '[완료] 안전 중지 예약 확인 - 결과 화면에서 나가기를 눌러 회차를 마칩니다 False'
}

# 잔량을 읽는 동안 화면이 넘어갔을 수 있으면 바로 누르지 않음 - 첫 화면의 같은 자리는 [파티 찾기]. 뒤의 대기가 결과 화면이 보일 때만 누름
$CLICK_AGAIN = "[사냥터] 결과 화면이 남아 있어 '새 임무 선택'을 다시 클릭합니다"
$nextScreen = { $script:userYieldTotalMs += 5000; $script:userTouchTotalMs += 5000; $script:sim.Screen = 'first'; $script:sim.Below = 'result' }
Check-Equal '4 읽는 사이: 사용자가 첫 화면으로 넘김 - 누르지 않음' (Invoke-HuntFlow -Settings @{} -Set @{ Coins = 50; Screen = 'result'; ParkHook = $nextScreen }) '0 |  | 50 first'
Check-Equal '4 읽는 사이: 사용자가 첫 화면으로 넘김 - 글' (@($sim.Log | Where-Object { $_ -like "*'새 임무 선택'*" -or $_ -like '*잔량*' }) -join ' / ') $UNREAD
[void](Invoke-HuntFlow -Settings @{} -Set @{ Coins = 5; Screen = 'result'; ReadTexts = @('') })
Check-Equal '4 읽는 사이: 안 읽혔지만 결과 화면은 그대로 - 뒤의 대기가 누름' (@($sim.Log | Where-Object { $_ -like "*'새 임무 선택'*" -or $_ -like '*잔량*' }) -join ' / ') "$UNREAD / $CLICK_AGAIN"
Check-Equal '4 읽는 사이: 기다렸지만 화면은 그대로 - 뒤의 대기가 누름' (Invoke-HuntFlow -Settings @{} -Set @{ Coins = 50; Screen = 'result'; ParkHook = { $script:userYieldTotalMs += 5000; $script:userTouchTotalMs += 5000 } }) '0 | 새 임무 선택 | 50 first'
Check-Equal '4 읽는 사이: 기다렸지만 화면은 그대로 - 글' (@($sim.Log | Where-Object { $_ -like "*'새 임무 선택'*" -or $_ -eq $DISTURBED }) -join ' / ') "$DISTURBED / $CLICK_AGAIN"
# 두 번 읽는 0.7초 사이에 사용자가 첫 화면으로 넘김 (커서가 이미 창 밖이라 기다림이 생기지 않는 때)
$DIFFERENT = '[사냥터] 은동전 잔량이 5개로 읽혔다가 다시 읽히지 않아 멈추지 않습니다 - 결과 화면이 그대로인지 다시 보고 누릅니다'
$passBetween = { param($readNumber) if ($readNumber -eq 2) { $script:sim.Screen = 'first'; $script:sim.Below = 'result' } }
Check-Equal '4 읽는 사이: 두 번 읽는 틈에 첫 화면으로 넘김 - 누르지 않음' (Invoke-HuntFlow -Settings @{} -Set @{ Coins = 5; Screen = 'result'; ReadHook = $passBetween }) '0 |  | 5 first'
Check-Equal '4 읽는 사이: 두 번 읽는 틈에 첫 화면으로 넘김 - 글' (@($sim.Log | Where-Object { $_ -like "*'새 임무 선택'*" -or $_ -like '*잔량*' }) -join ' / ') $DIFFERENT
[void](Invoke-HuntFlow -Settings @{} -Set @{ Coins = 5; Screen = 'result'; ReadTexts = @('30,414,757 5/150', '') })
Check-Equal '4 읽는 사이: 둘째가 안 읽혔지만 결과 화면은 그대로 - 뒤의 대기가 누름' "$(@($sim.Log | Where-Object { $_ -like "*'새 임무 선택'*" -or $_ -like '*잔량*' }) -join ' / ') | $($sim.Clicks -join ', ')" "$DIFFERENT / $CLICK_AGAIN | 새 임무 선택"
Check-Equal '4 읽는 사이: 기다린 뒤 5개로 읽힘 - 나감' (Invoke-HuntFlow -Settings @{} -Set @{ Coins = 5; Screen = 'result'; ParkHook = { $script:userYieldTotalMs += 5000; $script:userTouchTotalMs += 5000 } }) '4 | 나가기 | 5 field'
foreach ($row in @(
    @('첫 읽기에서 화면을 못 뜸',   @($null)),
    @('둘째 읽기에서 화면을 못 뜸', @('30,414,757 5/150', $null)))) {
  Check-Equal "4 읽는 사이: $($row[0]) - 멈추지 않고 다음 판" (Invoke-HuntFlow -Settings @{} -Set @{ Coins = 5; Screen = 'result'; ReadTexts = $row[1]; Freeze = 2 }) '0 | 새 임무 선택 | 5 first'
  Check-Equal "4 읽는 사이: $($row[0]) - 되살아난 뒤에만 누름" ((@($sim.Order) | Select-Object -Last 5) -join ' → ') '동결 진입점 → 탐침 → 팝업 정리 → 누름 새 임무 선택'.Insert(0, '탐침 → ')
}
Check-Equal '4 클릭 생략(사용자 조작): 누른 것으로 적지 않고 다시 누름' (Invoke-HuntFlow -Settings @{} -Set @{ Coins = 50; Screen = 'result'; SkipReasons = @('user-active') }) '0 | 새 임무 선택 | 50 first'
Check-Equal '4 클릭 생략(사용자 조작): 글' (@($sim.Log | Where-Object { $_ -like "*'새 임무 선택'*" }) -join ' / ') "[사냥터] '새 임무 선택' 클릭 건너뜀 (사용자 조작) - 복귀 대기 중 결과 화면이 남아 있으면 다시 누릅니다 / [사냥터] 결과 화면이 남아 있어 '새 임무 선택'을 다시 클릭합니다"
[void](Invoke-HuntFlow -Settings @{} -Set @{ Coins = 50; Screen = 'result'; SkipReasons = @('cursor-not-ready') })
Check-Equal '4 클릭 생략(커서): 글' (@($sim.Log | Where-Object { $_ -like '*클릭 건너뜀*' }) -join ' / ') "[사냥터] '새 임무 선택' 클릭 건너뜀 (커서 미확인) - 복귀 대기 중 결과 화면이 남아 있으면 다시 누릅니다"

# ── 5. 던전 · 심층의 결과 화면 ──
# 잔량 확인(14-1)부터 옵션 화면으로 돌아올 때까지를 원문에서 글 그대로 잘라 돌립니다 (둘레 함수가 커서 통째로는 못 돌림)
$workerText = [IO.File]::ReadAllText($workerPath).Replace("`r`n", "`n")
$blockStart = $workerText.IndexOf('  if (-not $script:customMode -and $ndUseCoin -and -not $script:resultScreenSkippedByUser) {' + "`n" + '    $resultBalance = ')
$blockEnd = $(if ($blockStart -ge 0) { $workerText.IndexOf('  if ($reenteredInside) {', $blockStart) } else { -1 })
Check-Equal '5 준비: 잔량 확인 ~ 옵션 화면 복귀 대기를 찾음' "$($blockStart -gt 0) $($blockEnd -gt $blockStart)" 'True True'
$retryBlock = $(if ($blockEnd -gt 0) { [scriptblock]::Create((Convert-ExitToThrow -Text $workerText.Substring($blockStart, $blockEnd - $blockStart))) } else { {} })
function Get-CustomFinishAction { param($Item, $Next) return 'retry' }
function Invoke-DungeonResult {
  # 돌려주는 글 = '종료 코드 | 누른 것 | 끝난 화면'. 결과 화면은 이미 확인된 상태($dgRetryPoint)에서 시작
  param([hashtable]$Settings, [hashtable]$Set)
  $ndUseCoin = $true; $ndDoubleLoot = $false; $ndCoinFallback = $false; $ndLootFallback = $false; $dgRetryPoint = @{ X = 18; Y = 0 }
  foreach ($key in $Settings.Keys) { Set-Variable -Name $key -Value $Settings[$key] }
  $merged = @{ Screen = 'result' }
  foreach ($key in $Set.Keys) { $merged[$key] = $Set[$key] }
  New-Game $merged; $script:customCleanupOnly = $false; $script:resultScreenSkippedByUser = $script:sim.SkippedByUser
  $exitText = '이어 감'
  try { . $retryBlock | Out-Null } catch { $exitText = $(if ($_.Exception.Message -like 'EXIT:*') { $_.Exception.Message.Substring(5) } else { "오류($($_.Exception.Message))" }) }
  return "$exitText | $($script:sim.Clicks -join ', ') | $($script:sim.Screen)"
}
$script:contentTag = '[던전]'; $dgExhaustLabel = '동전 소진 시'
$leave = ' - 나가기를 누르고 설정대로 자동화를 마칩니다 (cycle-done)'
$double = @{ ndDoubleLoot = $true }; $doubleSweep = @{ ndDoubleLoot = $true; ndLootFallback = $true }
foreach ($row in @(
    # 이름, 설정, 처음 상태, 기대, 마지막 [완료] 줄
    @('던전 5개 · 멈춤 - 나감', @{}, @{ Coins = 5 },
      '4 | 나가기 | field', "[완료] 은동전 소진(잔량 5개, 필요 10개) - '동전 소진 시' 설정(멈춤)에 따라 자동화를 정지합니다$leave"),
    @('던전 14개 · 더블 켬 · 멈춤 - 나감', $double, @{ Coins = 14 },
      '4 | 나가기 | field', "[완료] 은동전 잔량 14개 (더블 루팅 포함 20개 필요) - '더블 루팅 불가 시' 설정(멈춤)에 따라 자동화를 정지합니다$leave"),
    @('던전 5개 · 계속 - 다시 하기', @{ ndCoinFallback = $true }, @{ Coins = 5 }, '이어 감 | 다시 하기 | option', '(없음)'),
    @('던전 14개 · 더블 켬 · 소탕만 - 다시 하기', $doubleSweep, @{ Coins = 14 }, '이어 감 | 다시 하기 | option', '(없음)'),
    @('던전 14개 · 소탕만 씀 - 다시 하기', @{}, @{ Coins = 14 }, '이어 감 | 다시 하기 | option', '(없음)'),
    @('던전 50개 - 다시 하기', $double, @{ Coins = 50 }, '이어 감 | 다시 하기 | option', '(없음)'),
    @('던전 · 두 번 읽은 수가 다름 - 다시 하기', $double, @{ ReadTexts = @('30,267,253 4/150', '30,267,253 ㉦ 14/150') }, '이어 감 | 다시 하기 | option', '(없음)'),
    @('던전 · 못 읽음 - 다시 하기', $double, @{ ReadTexts = @('') }, '이어 감 | 다시 하기 | option', '(없음)'))) {
  Check-Equal "5 결과 화면: $($row[0])" (Invoke-DungeonResult -Settings $row[1] -Set $row[2]) $row[3]
  Check-Equal "5 결과 화면: $($row[0]) - 마지막 [완료]" (Get-DoneLine) $row[4]
}
# 읽지 않는 때: 은동전을 안 쓰는 설정 · 커스텀 반복 (커서도 빼지 않음)
Check-Equal '5 읽지 않음: 은동전 미사용' "$(Invoke-DungeonResult -Settings @{ ndUseCoin = $false } -Set @{ Coins = 0 }) / 읽기 $($sim.Scales.Count) 커서 $($sim.ParkCount)" '이어 감 | 다시 하기 | option / 읽기 0 커서 0'
$script:customMode = $true; $script:customCleanupOnly = $false; $script:customItem = $null; $script:customNext = $null
Check-Equal '5 읽지 않음: 커스텀 반복' "$(Invoke-DungeonResult -Settings @{} -Set @{ Coins = 0 }) / 읽기 $($sim.Scales.Count) 커서 $($sim.ParkCount)" '이어 감 | 다시 하기 | option / 읽기 0 커서 0'
$script:customMode = $false
Check-Equal '5 읽지 않음: 사용자가 결과 화면을 넘김' "$(Invoke-DungeonResult -Settings @{} -Set @{ Coins = 0; Screen = 'option'; SkippedByUser = $true }) / 읽기 $($sim.Scales.Count) 커서 $($sim.ParkCount) 글 $($sim.Log.Count)" '이어 감 |  | option / 읽기 0 커서 0 글 0'
# 읽는 사이 화면이 바뀜 · 화면을 못 뜸 → 옛 자리를 바로 누르지 않고, 뒤의 대기가 결과 화면이 보일 때만 누름
$dungeonDisturbed = $DISTURBED.Replace('[사냥터]', '[던전]'); $dungeonUnread = $UNREAD.Replace('[사냥터]', '[던전]'); $dungeonDifferent = $DIFFERENT.Replace('[사냥터]', '[던전]'); $dungeonAgain = "[던전] 결과 화면이 남아 있어 '다시 하기'를 다시 클릭합니다"
foreach ($row in @(
    @('조용히 읽음 - 바로 누름',     @{ Coins = 50 }, '이어 감 | 다시 하기 | option', "[던전] '다시 하기' 클릭 - 옵션 화면 복귀 대기"),
    @('사용자가 옵션 화면으로 넘김', @{ Coins = 50; ParkHook = { $script:userYieldTotalMs += 5000; $script:userTouchTotalMs += 5000; $script:sim.Screen = 'option' } }, '이어 감 |  | option', $dungeonUnread),
    @('기다림 없이 옵션 화면으로 넘어가 있음', @{ Coins = 50; ReadHook = { param($readNumber) $script:sim.Screen = 'option' } }, '이어 감 |  | option', $dungeonUnread),
    @('기다렸지만 화면은 그대로',   @{ Coins = 50; ParkHook = { $script:userYieldTotalMs += 5000; $script:userTouchTotalMs += 5000 } }, '이어 감 | 다시 하기 | option', "$dungeonDisturbed / $dungeonAgain"),
    @('안 읽혔지만 결과 화면은 그대로', @{ ReadTexts = @('') }, '이어 감 | 다시 하기 | option', "$dungeonUnread / $dungeonAgain"),
    @('첫 읽기에서 화면을 못 뜸',   @{ ReadTexts = @($null); Freeze = 2 }, '이어 감 | 다시 하기 | option', "$dungeonUnread / $dungeonAgain"),
    @('둘째 읽기에서 화면을 못 뜸', @{ ReadTexts = @('30,267,253 5/150', $null); Freeze = 2 }, '이어 감 | 다시 하기 | option',
      "$dungeonDifferent / $dungeonAgain"),
    @('두 번 읽는 틈에 옵션 화면으로 넘김', @{ Coins = 5; ReadHook = { param($readNumber) if ($readNumber -eq 2) { $script:sim.Screen = 'option' } } }, '이어 감 |  | option', $dungeonDifferent))) {
  Check-Equal "5 읽는 사이: $($row[0])" (Invoke-DungeonResult -Settings @{} -Set $row[1]) $row[2]
  Check-Equal "5 읽는 사이: $($row[0]) - 글" ($sim.Log -join ' / ') $row[3]
  if ($row[1].Freeze) { Check-Equal "5 읽는 사이: $($row[0]) - 되살아난 뒤에만 누름" ((@($sim.Order) | Select-Object -Last 5) -join ' → ') '탐침 → 동결 진입점 → 탐침 → 팝업 정리 → 누름 다시 하기' }
}
# 옵션 화면으로 넘어간 뒤의 수(30,267,253 14)를 결과 화면의 수로 보지 않음
Check-Equal '5 읽는 사이: 옵션 화면의 14 를 보고 멈추지 않음' (Invoke-DungeonResult -Settings $double -Set @{ ReadTexts = @('30,267,253 14'); ParkHook = { $script:userYieldTotalMs += 5000; $script:userTouchTotalMs += 5000; $script:sim.Screen = 'option' } }) '이어 감 |  | option'
$deepMode = $true; $dgFullCost = 2; $dgSweepCost = 2; $dgBalanceMax = 15; $dgCurrencyName = '마족공물'; $script:contentTag = '[심층]'; $dgExhaustLabel = '공물 소진 시'
foreach ($row in @(
    @('심층(매우 어려움) 1개 - 나감', @{}, @{ Coins = 1 }, '4 | 나가기 | field', "[완료] 마족공물 소진(잔량 1개, 필요 2개) - '공물 소진 시' 설정(멈춤)에 따라 자동화를 정지합니다$leave"),
    @('심층(매우 어려움) 2개 - 다시 하기', @{}, @{ Coins = 2 }, '이어 감 | 다시 하기 | option', '(없음)'),
    @('심층(매우 어려움) 1개 · 계속 - 다시 하기', @{ ndCoinFallback = $true }, @{ Coins = 1 }, '이어 감 | 다시 하기 | option', '(없음)'))) {
  Check-Equal "5 결과 화면: $($row[0])" (Invoke-DungeonResult -Settings $row[1] -Set $row[2]) $row[3]
  Check-Equal "5 결과 화면: $($row[0]) - 마지막 [완료]" (Get-DoneLine) $row[4]
}
$deepMode = $false

# ── 6. 패널 ──
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$panelFunctions = @('Remove-WorkerDoneMarkerTails', 'Get-WorkerDoneMarkers', 'Convert-WorkerLogLineForGui', 'Invoke-Code4Accounting', 'Test-HuntingStartBlocked')
foreach ($definition in Get-SourceFunctionDefinitions -Path $panelPath -Names $panelFunctions) {
  # 안내 창은 실제로 띄우지 않고 글만 받습니다
  $replaced = $definition.Replace('[System.Windows.Forms.MessageBox]::Show(', '$script:boxStub.Show(')
  if ($replaced.Contains('MessageBox]::')) { throw '안내 창 호출이 남음' }
  . ([scriptblock]::Create($replaced))
}
$script:boxes = New-Object System.Collections.ArrayList
$script:boxStub = New-Object PSObject
Add-Member -InputObject $script:boxStub -MemberType ScriptMethod -Name Show -Value { param($Text, $Title, $Buttons, $Icon) [void]$script:boxes.Add("$Title|$Text|$([int]$Buttons)|$([int]$Icon)"); return 'OK' }

# 코드 4 의 판 세기
$script:panel = @{}
function Add-GuiLog { param([string]$Message) $script:panel.Log += $Message }
function Stop-AllRun { param($Reason, [switch]$IsError) $script:panel.Stop = "$Reason" }
function Test-AbyssHandoffRunActive { return $script:panel.InRange }
function Get-Code4JournalPlan { param($MarkerValid, $InRange, $ReadStatus, $Journal, $Owner, $Generation) return @{ Rule = $(if ($MarkerValid) { 'marker' } else { $script:panel.Rule }); Nonce = '' } }
function Read-AbyssJournal { param($Path) return @{ Status = 'ok'; Journal = $null; Warnings = @() } }
function Get-CustomCurrentContext { return $null }
function Test-CustomMarkerValidForCurrent { return $script:panel.Marker }
function Step-CustomProgress { return $true }
function Clear-CustomMarkerFile { param($Path) return $true }
function Test-AbyssKeepLaunchOnStop { param($LaunchKind, $AfterClear, $Release) return $false }
function Complete-AbyssExitJournal { param($ExitCode, $Context, [switch]$KeepLaunched) return $true }
$lblStatus = New-Object System.Windows.Forms.Label; $abyssJournalPath = ''; $customMarkerFile = ''; $script:runId = 'r'; $script:finishOnlyHold = @{ Kind = '' }; $script:lastLaunchKind = ''
$shortReason = '은동전 잔량 5개 (소탕에 10개 필요) - 소진 - 사냥터에서 나가고 자동화를 마칩니다'
foreach ($row in @(
    # 이름, [완료] 사유, 커스텀, 유효 마커, 어비스 기록, 기록 규칙, 앞서 끝낸 판, 기대(판 수 | 로그)
    @('결과 화면에서 모자라 멈춤 - 1회',      "$shortReason (cycle-done)", $false, $false, $false, 'none',    0, '1 | === 1회차 완료 ==='),
    @('세 판 뒤에 멈춤 - 4회',              "$shortReason (cycle-done)", $false, $false, $false, 'none',    3, '4 | === 4회차 완료 ==='),
    @('첫 화면에서 멈춤 - 세지 않음',         '은동전 10개 미만 (소탕에 10개 필요) - 소진 - 사냥터에서 나가고 자동화를 마칩니다', $false, $false, $false, 'none', 2, '2 | '),
    @('다른 까닭의 조건 정지 - 세지 않음',     '안전 중지 요청에 따라 마칩니다',   $false, $false, $false, 'none',    2, '2 | '),
    @('결과 화면 뒤 게임이 꺼짐 - 1회',        '게임이 꺼졌습니다 - 자동화를 멈춥니다. 게임을 다시 켠 뒤 시작해 주세요 (cycle-done)', $false, $false, $false, 'none', 2, '3 | === 3회차 완료 ==='),
    @('깨기 전에 게임이 꺼짐 - 세지 않음',     '게임이 꺼졌습니다 - 자동화를 멈춥니다. 게임을 다시 켠 뒤 시작해 주세요', $false, $false, $false, 'none', 2, '2 | '),
    @("'다시 하기' 뒤 '서버 접속 종료' 창이 10분 남음 - 앞 판 1회", "'서버 접속 종료' 창이 10분 넘게 없어지지 않아 멈춥니다 - 게임에서 그 창을 직접 닫은 뒤 다시 시작해 주세요 (조건부 정지) (cycle-done)", $false, $false, $false, 'none', 2, '3 | === 3회차 완료 ==='),
    @("첫 입장에서 '서버 접속 종료' 창이 10분 남음 - 세지 않음", "'서버 접속 종료' 창이 10분 넘게 없어지지 않아 멈춥니다 - 게임에서 그 창을 직접 닫은 뒤 다시 시작해 주세요 (조건부 정지)", $false, $false, $false, 'none', 2, '2 | '),
    @('커스텀 · 마커 있음 - 마커로만 1회',     "$shortReason (cycle-done)", $true,  $true,  $false, 'none',    0, '1 | === 1회차 완료 ==='),
    @('커스텀 · 마커 없음 - 세지 않음',       "$shortReason (cycle-done)", $true,  $false, $false, 'none',    0, '0 | '),
    @('어비스 기록 실행 · 기록 없음 - 세지 않음', "$shortReason (cycle-done)", $false, $false, $true,  'none',    0, '0 | '),
    @('어비스 기록 실행 · 클리어 기록 - 1회',   '필드 상태 확인',              $false, $false, $true,  'journal', 0, '1 | === 1회차 완료 ==='))) {
  $script:panel = @{ Log = @(); Stop = ''; InRange = $row[4]; Rule = $row[5]; Marker = $row[3] }
  $script:customActive = $row[2]; $script:customMarkerIgnore = $false; $script:completedCycles = $row[6]; $script:lastWorkerDoneReason = $row[1]
  $result = Invoke-Code4Accounting
  Check-Equal "6 판 세기: $($row[0])" "$($script:completedCycles) | $($script:panel.Log -join ' / ')" $row[7]
  Check-Equal "6 판 세기: $($row[0]) - 이어서 타이머가 멈춤" "$result $($script:panel.Stop)" 'True '
}
Check-Equal '6 꼬리 숨기기: 상태 줄' (Remove-WorkerDoneMarkerTails -Text "$shortReason (cycle-done)") $shortReason
Check-Equal '6 꼬리 숨기기: 로그 창' ([string](Convert-WorkerLogLineForGui -Line "[2026-12-25 01:26:30] [완료] $shortReason (cycle-done)" -CustomActive $false)).Contains('cycle-done') $false
Check-Equal '6 꼬리 숨기기: 문장 가운데는 그대로' (Remove-WorkerDoneMarkerTails -Text '가 (cycle-done) 나') '가 (cycle-done) 나'

# '은동전 사용'이 꺼진 사냥터는 시작하지 않음
$rbCatHunting = New-Object System.Windows.Forms.RadioButton; $chkHtCoin = New-Object System.Windows.Forms.CheckBox
foreach ($row in @(
    @('사냥터 · 은동전 사용 꺼짐 - 막음', 'battle', $true,  $false, $true),
    @('사냥터 · 은동전 사용 켜짐',       'battle', $true,  $true,  $false),
    @('다른 전투 콘텐츠',               'battle', $false, $false, $false),
    @('생활 (사냥터는 골라 둔 채)',       'life',   $true,  $false, $false),
    @('기타 (사냥터는 골라 둔 채)',       'etc',    $true,  $false, $false))) {
  $script:boxes.Clear(); $script:mainCategory = $row[1]; $rbCatHunting.Checked = $row[2]; $chkHtCoin.Checked = $row[3]
  Check-Equal "6 시작 막기: $($row[0])" "$(Test-HuntingStartBlocked) $($script:boxes.Count)" "$($row[4]) $([int]$row[4])"
}
$script:boxes.Clear(); $script:mainCategory = 'battle'; $rbCatHunting.Checked = $true; $chkHtCoin.Checked = $false; [void](Test-HuntingStartBlocked)
Check-Equal '6 시작 막기: 안내 창' ([string]$script:boxes[0]).Replace([Environment]::NewLine, ' / ') ("사냥터 - 시작 불가|사냥터는 '은동전 사용'을 켜야 시작할 수 있습니다. / 은동전을 쓰지 않으면 사냥 임무 없이 들어가게 되어 한 판이 시작되지 않습니다. / " +
  "(한 판에 은동전 10개, 더블 루팅까지 쓰면 20개) /  / '은동전 사용'을 켠 뒤 다시 [시작]을 눌러 주세요.|0|64")   # 확인 단추 하나 · 안내 아이콘

# ── 7. 자리 지키기 (소스 글) ──
$workerCode = [regex]::Replace($workerText, '(?m)^\s*#.*$', '')   # 주석 줄을 뺌
$panelCode = [regex]::Replace([IO.File]::ReadAllText($panelPath).Replace("`r`n", "`n"), '(?m)^\s*#.*$', '')
function Get-Count { param([string]$Text, [string]$Part) return ([regex]::Matches($Text, [regex]::Escape($Part))).Count }
Check-Equal "7 자리: 꼬리를 붙이는 줄은 다섯 (사냥터 나가기 함수 · 던전과 심층 14-1 · 게임이 꺼짐 둘 · '서버 접속 종료' 창이 10분)" (Get-Count $workerCode '(cycle-done)') 5
Check-Equal '7 자리: 사냥터에서 꼬리를 켜는 곳은 결과 화면의 둘' (Get-Count $workerCode 'Exit-HuntingGroundExhausted -Game $Game -CycleDone') 2
Check-Equal '7 자리: 두 번 확인하는 읽기를 부르는 곳은 둘' (Get-Count $workerCode 'Get-DgResultCoinBalance -Game $Game') 2
Check-Equal "7 자리: 시작 막기는 생활 막기 바로 뒤에 두 곳" ([regex]::Matches($panelCode, 'if \(Test-LifeStartBlocked\) \{ return \}\s+if \(Test-HuntingStartBlocked\) \{ return \}')).Count 2

Write-Host ''
if ($fails -gt 0) { Write-Host "=== 실패 ${fails}건 ==="; exit 1 }
Write-Host '=== 사냥터 · 던전 재화 모자람 시험 전 케이스 통과 ==='
exit 0
