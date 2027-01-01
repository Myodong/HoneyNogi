# '서버 접속 종료 - … 재접속을 시도합니다' 창이 뜨면 누르지 않고 없어질 때까지 기다리기 (2027-01-01 신설)
#
# 관측: 던전에 들어간 직후 이 창이 화면 글자를 덮어, 들어간 줄 모르고 기다리다 멈췄습니다 (2026-11-13 심층 · 11-30 어비스). 창 뒤에서는 판이 그대로 돌아 깨지기까지 했습니다.
#   이제 들어간 것을 알아봐야 하는 고리와 시작부의 공용 스윕이 이 창을 알아보고, 창이 없어질 때까지 기다린 뒤 같은 회전에 새 화면을 읽습니다 (한 판에 합쳐 10분까지).
#
# 화면은 이름 하나이고, 그 화면에서 칸마다 읽히는 글을 표로 둡니다. 가짜는 읽는 함수 셋(칸의 글 · 글자 찾기 · HUD) · 누르기 · 커서 치우기 · 복구 확인 · 팝업 닫기 넷과 주기 전면화(늘 거짓) · 그림 저장 · 키 번호 적기이고(시계 · 손 · 덮는 창은 sim_cover_world), 그 위의 판정 · 기다리기 · 스윕 · 키 함수는 워커의 원문입니다.
# 기대 시각은 손으로 센 것입니다 - 달라졌으면 나온 값을 옮겨 적지 말고 다시 세어 주세요. 읽기는 0초, 한 바퀴는 쉼 1초입니다.
#   1 글 판정   2 기다리는 함수   3 공용 스윕   4 입장 직후 키   5 입장을 기다리는 고리 · 시작부의 스윕 반복   6 어비스 '다시 하기' 뒤 대기   7 켠 자리와 부르는 이름(원문에서만 봄)
# 던전 · 사냥터 · 어비스의 입장 문장 다섯 자리는 test_run_ended_meanwhile 4절이 원문으로 돌립니다
param([string]$WorkerPath = '')   # 변이 검증에서만: 다른 워커 사본
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
if (-not $WorkerPath) { $WorkerPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'mabinogi_run_once.ps1' }
$fails = 0
$script:bodyCompleted = $false   # 끝까지 돌았는가 - 새어 나온 break · continue · exit 는 오류 없이 시험을 끝내 버립니다
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -ceq "$Expected") { "OK   $Name" }
  else { "FAIL $Name : 실제 [$Actual] 기대 [$Expected]"; $script:fails++ }
}

. (Join-Path $PSScriptRoot 'sim_cover_world.ps1')
$newFunctions = @('Test-ReconnectDialogText', 'Test-ReconnectDialogVisible', 'Wait-ReconnectDialogGone')
foreach ($text in Import-WorkerFunctions -Names ($coverWorldFunctions + $newFunctions + @('Focus-Game', 'Get-YieldAdjustedDeadline', 'Get-CaptureFailTotalMs', 'Wait-ForScreen', 'Get-FocusWithdrawDetail', 'Get-CoverSkipDetail', 'Get-InputSkipText',
      'Invoke-PurchasePopupSweep', 'Get-UnplayableScreenKind', 'Resolve-UnplayableScreenKind', 'Get-UnplayableStopReason', 'Test-GameRestartPopup', 'Close-QuestRewardScreen', 'Test-AttendanceDoneScreen', 'Get-GameOcrText',
      'Invoke-AfterEntryKeys', 'Close-AfterEntryPurchasePopup', 'Press-KeyVerified', 'Press-KeyOnce', 'Get-KeyDisplayName',
      'Wait-AbyssReentry', 'Resolve-AbyssReentryVerdict', 'Resolve-AbyssHandoffStartScreen', 'Resolve-AbyssLocationSample', 'Resolve-AbyssMemberSweepTurn', 'Resolve-AbyssResumeGrace', 'Step-AbyssFieldSettle',
      'New-AbyssMemberClock', 'Set-AbyssMemberClock', 'Update-AbyssMemberClockFreeze', 'Test-AbyssMemberClockExpired', 'Get-FreezeAdjustedDeadline', 'New-AbyssLocationUndecidedTally', 'Step-AbyssLocationUndecidedTally', 'Write-AbyssLocationUndecidedLine', 'Format-AbyssLocationUndecidedLine',
      'Get-AbyssLocationFragmentScope', 'Test-AbyssLocationFragment', 'Test-AbyssLocationClearFragment', 'Format-AbyssReentryDiagSummary', 'Get-AbyssClearPromptTextLevel', 'Test-AbyssClearScoreText', 'Read-AbyssClearScoreText',
      'Test-DungeonClearPrompt', 'Get-AbyssPanelKind', 'Test-AbyssReadyPanelText', 'Test-AbyssMatchingPanelText', 'Test-AbyssEntryWaitingText', 'Test-AbyssFewMembersPopupText', 'Test-AbyssRewardText', 'Test-InDungeonQuest'))) { . ([scriptblock]::Create($text)) }
. $wrapFocus
foreach ($name in '$reconnectWaitLimitSeconds', '$script:reconnectWaitMs', '$script:reconnectDialogSince', '$script:reconnectDialogMs', '$script:unplayableDialogText', '$script:unplayableArmSerial',
    '$minRunDurationMs', '$memberFieldSettleSeconds', '$memberSweepStreakLimit', '$abyssReclickQuietSeconds', '$abyssReentryDiagSeconds', '$abyssChallengeResendSeconds', '$allDungeonKeywords',
    '$abyssLocationMarkers', '$abyssLocationNameFragments', '$abyssLocationClearTokens', '$abyssLocationClearSkipPrefixes', '$abyssLocationClearProgressPattern', '$abyssLocationTimerPattern') { Invoke-Expression (Get-SourceAssignmentText -Path $WorkerPath -Name $name) }
Check-Equal '준비: 한도 10분 · 처음에는 지켜본 시간 0 · 떠 있는 창 없음' "$reconnectWaitLimitSeconds · $($script:reconnectWaitMs) · $($null -eq $script:reconnectDialogSince) · $($script:reconnectDialogMs)" '600 · 0 · True · 0'

# ── 화면과 칸 ─────────────────────────────────────────────────────────────
$areaNames = @{ 11 = '하단'; 12 = '대화'; 13 = '닫기'; 14 = '재시작'; 15 = '보상'; 16 = '패널'; 17 = '추적기'; 18 = '점수표'; 400 = '확인' }   # 칸은 워커가 넘긴 자리의 첫 수로 가립니다 (400 은 보상 화면의 '확인')
$rgClearExit = @(11, 1, 1, 1); $rgUnplayableDialog = @(12, 2, 3, 4); $rgPopupClose = @(13, 1, 1, 1); $rgRestartPopup = @(14, 1, 1, 1); $rgEventReward = @(15, 1, 1, 1); $rgAbyssMenu = @(16, 1, 1, 1); $rgQuestTracker = @(17, 1, 1, 1); $rgClearScore = @(18, 1, 1, 1)
$ocrKoreanEngine = 'ko'; $refocusEverySeconds = 0
$dialogAlone = '서H{접속종료서버통신중오류가발생하여재접속을시도합니다.'   # 11-13 그림의 실제 판독
$dialogOverPotion = '〔까1]뛰어난회복물약S울수뛰어난자동회복물약S서H{접속종료거까소혜서구團거21소혜서구團서버통신중오류)卜발생하며재접속을人l도합니다.'   # 11-30 그림의 실제 판독 (물약 창이 밑에 깔림)
$disconnectText = '게임 서버와 연결이 끊어졌습니다. 다시 접속해 주세요. (ERROR 83)'
$screenTexts = @{
  'loading' = @{ }
  'inside' = @{ HUD = $true; '추적기' = '허상의 정박지 매우 어려움 클리어' }
  'dialog' = @{ '대화' = $dialogAlone }
  'dialogOverPotion' = @{ '대화' = $dialogOverPotion }   # 물약 창의 '닫기' 는 이 창의 [확인] 밑에 가려 안 읽힘
  'dialogOverPotionSeen' = @{ '대화' = $dialogOverPotion; '닫기' = '닫기' }   # 그 '닫기' 가 읽히는 때 (본 적은 없음) - 기다림이 '닫기' 찾기보다 앞인지 가리려고 둠
  'potion' = @{ '대화' = '뛰어난 회복 물약 뛰어난 자동 회복 물약'; '닫기' = '닫기' }
  'disconnect' = @{ '대화' = $disconnectText }
  'clear' = @{ '하단' = '화면을 터치해 주세요' }
  'rewardButtons' = @{ '하단' = '아이템을 누르면 상세 정보를 볼 수 있습니다 나가기 Space 다시 하기 다른 던전 가기' }
  'attendance' = @{ '하단' = '아이템을 누르면 상세 정보를 볼 수 있습니다 확인'; '보상' = '출석 완료 우편으로 지원품이 지급되었습니다'; '확인' = '확인' }
}
function Read-World {
  # 시험 도구의 읽기 한 번에 둘을 더합니다: 끊긴 시간을 진짜 등록 함수처럼 복구 때 장부에 넣고, 창 좌표를 못 읽은 때('rect')는 까닭을 적고 던집니다
  # 읽을 때마다 부르는 글($script:everyRead)이 'lost'(안 찍힘) · 'misread'(글을 잘못 읽음) · 'rect' 를 돌려줄 수 있음
  param([string]$Name)
  $script:readCounts[$Name] = 1 + [int]$script:readCounts[$Name]
  $moment = $script:readMoments["$Name$($script:readCounts[$Name])"]
  if ($null -eq $moment -and $script:everyRead) { $moment = & $script:everyRead $Name $script:readCounts[$Name] }
  if ($moment -is [scriptblock]) { . $moment }
  if ($moment -in 'lost', 'rect') {
    $script:captureFailSerial++; $script:captureLossSerial++
    if (-not $script:screenCaptureFailing) { $script:captureFailingSince = Get-Date }
    $script:screenCaptureFailing = $true
    $script:captureFailCause = $(if ($moment -eq 'rect') { 'gameWindowGone' } else { 'sessionDisconnected' })
    if ($moment -eq 'rect') { throw 'OCR용 게임 창 좌표를 읽지 못했습니다.' }
    return 'loading'
  }
  if ($script:screenCaptureFailing) {
    $script:captureFailTotalMs = [double]$script:captureFailTotalMs + ((Get-Date) - $script:captureFailingSince).TotalMilliseconds
    $script:screenCaptureFailing = $false; $script:captureFailingSince = $null; $script:captureFailCause = $null
  }
  [void](Wait-GameUncoveredForRead -Game $Game)
  if ($moment -eq 'misread') { return 'loading' }
  return $script:screenName
}
function Get-AreaText {
  param([int]$ReferenceX)
  if (-not $areaNames.ContainsKey($ReferenceX)) { throw "모르는 칸: $ReferenceX" }
  $seen = Read-World $areaNames[$ReferenceX]
  if (-not $screenTexts.ContainsKey($seen)) { throw "모르는 화면: $seen" }
  return [string]$screenTexts[$seen][$areaNames[$ReferenceX]]
}
function Get-GameRegionOcrText {
  param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine)
  $script:readArguments["$ReferenceX,$ReferenceY,$RegionWidth,$RegionHeight ×$Scale $Engine"] = $true
  return (Get-AreaText $ReferenceX)
}
function Find-GameTextPoint {
  param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $SearchText)
  if (((Get-AreaText $ReferenceX) -replace '\s', '').Contains($SearchText)) { return @{ X = 1; Y = 1; Text = $SearchText } }
  return $null
}
function Test-HomeEndEscHud { param($Game) return [bool]$screenTexts[(Read-World 'HUD')]['HUD'] }
function Click-ScreenPoint {
  # 누르기: 진짜와 같은 차례로 물러납니다 (가려짐 → 읽다가 기다린 뒤의 첫 누르기 → 손을 대고 있음). 눌리면 물약 창이 닫히고 뒤의 화면이 드러남
  param($X, $Y)
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''; $script:lastClickSkipDetail = ''
  if (Test-GameCovered -Game $fakeGame) { $script:lastClickSkipReason = 'user-active'; $script:lastClickSkipDetail = 'covered'; return }
  if ($script:clickHoldAfterWait) { $script:clickHoldAfterWait = $false; $script:lastClickSkipReason = 'user-active'; $script:lastClickSkipDetail = 'stale-read'; return }
  if (Test-UserRecentlyActive) { $script:lastClickSkipReason = 'user-active'; $script:lastClickSkipDetail = 'touching'; return }
  [HoneyNogiInput]::Sent.Add('누름'); [HoneyNogiInput]::LastInput = [HoneyNogiInput]::Now; Register-SelfInput
  $script:lastClickPerformed = $true
  $script:screenName = $script:behind
}
foreach ($name in 'Close-CoopMissionScreen', 'Close-CoopMissionBoardScreen', 'Close-WeeklyCoopResetPopup', 'Close-NetworkUnstablePopup') { Set-Item -Path "function:script:$name" -Value { return $false } }
function Save-UnplayableScreenDiagnostics { param($Game, $Context) }
function Write-LifeDiagnostics { param($Game, $Context, [switch]$CaptureOnly, $FilePrefix) $script:shots += "$FilePrefix$(if (-not $CaptureOnly) { '(글까지 읽음)' })" }
function Invoke-AutoRefocus { param($Game) return $false }
function Get-CaptureRecoveryMessage { param($FailCause) return '[안내] 화면 복구' }

function Start-Case {
  # Every 읽을 때마다 부르는 글 · Idle 손을 뗀 지 몇 초 · Behind 물약 창을 닫으면 드러날 화면 · CursorOver 커서가 게임 위에 있음(손을 대면 커서 치우기가 기다림)
  param([string]$Screen = 'dialog', [hashtable]$Moments = @{}, [scriptblock]$Every = $null, [double]$Idle = 61, [string]$Behind = 'inside', [switch]$CursorOver)
  Reset-World -Front -IdleSeconds $Idle
  Set-Reads $Screen $Moments
  $script:world.CursorAway = -not $CursorOver
  $script:everyRead = $Every; $script:behind = $Behind
  $script:captureFailTotalMs = [double]0; $script:captureFailCause = $null
  $script:reconnectWaitMs = [double]0; $script:reconnectDialogSince = $null; $script:reconnectDialogMs = [double]0; $script:unplayableDialogText = ''; $script:unplayableArmSerial = 7   # 앞 판정이 무장해 둔 상태 (판독 번호의 처음 값과 같음)
  $script:cycleResultSeen = $false; $script:lastClickPerformed = $false; $script:readArguments = @{}; $script:shots = @()
}
$at = { param([double]$Seconds, [string]$Screen) Add-WorldEvent -At $Seconds -Do ([scriptblock]::Create("`$script:screenName = '$Screen'")) }   # Seconds 초에 화면이 바뀜
$lostBetween = { param([double]$From, [double]$To) return [scriptblock]::Create("`$t = Get-WorldSeconds; if (`$t -ge $From -and `$t -lt $To) { 'lost' }") }
function Get-NoteText {
  # 남은 줄을 짧은 이름으로. 이름이 없는 줄은 그 글을 그대로 돌려줍니다 - 말없이 버리면 새로 생긴 줄을 아무 행도 못 봅니다 (키를 보낼 때마다 나는 '키 입력완료' 만 뺌)
  $notes = @(foreach ($line in $script:worldLogs) {
      if ($line.EndsWith(' 키 입력완료)')) { continue }
      if ($line.StartsWith("[안내] '서버 접속 종료'(재접속 시도) 창이 떠 있습니다")) { '떠 있음' }
      elseif ($line -match "^\[안내\] '서버 접속 종료' 창이 없어졌습니다 - 이어서 진행합니다 \((.+) 기다림 · (.+)\)$") { "없어짐($($Matches[1]) · $($Matches[2] -replace '사용자 입력', '입력'))" }
      elseif ($line.StartsWith('[완료]')) { $(if ($line.EndsWith(' (cycle-done)')) { '완료+꼬리' } else { '완료' }) }
      elseif ($line -match '구매 팝업 감지 - 닫기 클릭 ') { '물약 닫음' }
      elseif ($line -match '구매 팝업 감지 - 닫기 클릭을 건너뜀') { '물약 누르기 물러남' }
      elseif ($line -match '남은 키를 보내지 않습니다') { '남은 키 안 보냄' }
      elseif ($line -match '누르지 않고 한 번 더 확인합니다') { '보류' }
      elseif ($line.EndsWith('구매 팝업 감지 - 닫은 뒤 키 입력 진행')) { '물약 닫고 키로' }
      elseif ($line.EndsWith('퀘스트 클리어 보상 화면 감지 - 확인 클릭')) { '보상 화면 확인 누름' }
      elseif ($line -match ' 게임을 가리고 있습니다 - 걷히거나 .+ 기다립니다$') { '가려짐' }
      elseif ($line.StartsWith('[안내] 게임 화면이 다시 보입니다 - 이어서 진행합니다 (')) { '걷힘' }
      elseif ($line.StartsWith('[안내] 게임을 앞으로 올렸습니다 - 이어서 진행합니다 (')) { '올림' }
      elseif ($line.EndsWith(' 게임을 가려 게임을 앞으로 올렸습니다')) { '가려져 바로 올림' }
      elseif ($line.StartsWith('[어비스] 입장 계측 - ')) { '입장 계측' }
      elseif ($line -match '^\[진단\] .+ 분류 집계 - ') { '분류 집계' }
      else { $line }
    })
  return $(if ($notes.Count) { $notes -join ' → ' } else { '줄 없음' })
}
function Get-SentText { return $(if ([HoneyNogiInput]::Sent.Count) { [HoneyNogiInput]::Sent -join ',' } else { '0' }) }

try {
$Game = $fakeGame

# ── 1. 글 판정 ────────────────────────────────────────────────────────────
# 두 조각이 함께 있을 때만. 이 판정으로 저장 그림 48,253장을 읽었을 때 참은 이 창이 찍힌 두 장뿐이고, 한 조각만 걸린 그림도 없었습니다 (2027-01-01)
foreach ($row in @(
    @('11-13 그림 (창만)', $dialogAlone, 'True'), @('11-30 그림 (물약 창이 밑에 깔림)', $dialogOverPotion, 'True'),
    @('띄어쓰기가 섞여 읽힘', '서버 접속 종료 서버 통신 중 오류가 발생하여 재 접속을 시도합니다.', 'True'),
    @('제목만', '서버접속종료', 'False'), @('본문만', '서버통신중오류가발생하여재접속을시도합니다.', 'False'),
    @('연결 끊김 창 - [확인]이 게임을 끔', $disconnectText, 'False'), @('서버 점검 창', '캐릭터 접속 실패 서버 점검 중이라 접속할 수 없습니다', 'False'),
    @('주간 전리품 창', '입장 불가 이번 주 전리품을 모두 받았습니다', 'False'), @('물약 창만', $screenTexts['potion']['대화'], 'False'), @('빈 글', '', 'False'), @('값 없음', $null, 'False'))) {
  Check-Equal "글 판정: $($row[0])" (Test-ReconnectDialogText -Text $row[1]) $row[2]
}
Check-Equal '진행 불가 판정은 이 창을 모름 (알면 곧바로 멈춤)' "[$(Resolve-UnplayableScreenKind -DialogText $dialogAlone)][$(Resolve-UnplayableScreenKind -DialogText $dialogOverPotion)]" '[][]'

# ── 2. 기다리는 함수 ───────────────────────────────────────────────────────
# 값 = 끝 · 초 · 장부(총 · 손댐) · 줄 · 그림 수 · 보낸 입력. 끝은 돌아옴 / 끊겨 돌아옴 / 멈춤 4 / 던짐
function Invoke-Wait {
  try { $out = @(Wait-ReconnectDialogGone -Game $fakeGame); $end = $(if ($script:screenCaptureFailing) { '끊겨 돌아옴' } else { '돌아옴' }); if ($out.Count) { $end += " · 새어 나온 값 [$($out -join ',')]" } } catch { $end = $_.Exception.Message }
  return $end
}
function Get-WaitText { param([string]$End) return ('{0} · {1}초 · {2} · {3} · 그림 {4} · 입력 {5}' -f $End, (Get-WorldSeconds), (Get-LedgerText), (Get-NoteText), $script:shots.Count, (Get-SentText)) }
Start-Case; . $at 130 'inside'
Check-Equal '기다림: 130초에 없어짐 → 이어서 두 번 안 읽힌 131초에 돌아옴' (Get-WaitText (Invoke-Wait)) '돌아옴 · 131초 · 총 131 · 손댐 0 · 떠 있음 → 없어짐(2분 11초 · 그사이 입력 없음) · 그림 2 · 입력 0'
Check-Equal '기다림: 떠 있을 때의 글' $script:worldLogs[0] "[안내] '서버 접속 종료'(재접속 시도) 창이 떠 있습니다 - 누르지 않고 없어질 때까지 기다립니다 (많아야 10분)"
Check-Equal '기다림: 그림은 전용 이름 · 글은 안 읽음' ($script:shots -join ' ') 'reconnect reconnect'
Check-Equal '기다림: 게임을 올리지 않음 · 읽는 칸과 배율은 진행 불가 판정의 것' "$(Get-RaiseText) · $($script:readArguments.Keys -join ' | ')" '올림 [] · 12,2,3,4 ×3 ko'
Start-Case; Check-Equal '기다림: 10분이 지나도 그대로 → 코드 4 · 아무것도 안 누름' (Get-WaitText (Invoke-Wait)) '멈춤 4 · 600초 · 총 0 · 손댐 0 · 떠 있음 → 완료 · 그림 2 · 입력 0'
# 패널은 이 글을 상태줄에 보이며 80자에서 자릅니다 ('[완료] ' 를 뗀 지금 글은 73자)
Check-Equal '기다림: 멈출 때의 글' $script:worldLogs[-1] "[완료] '서버 접속 종료' 창이 10분 넘게 없어지지 않아 멈춥니다 - 게임에서 그 창을 직접 닫은 뒤 다시 시작해 주세요 (조건부 정지)"
Start-Case; $script:cycleResultSeen = $true; Check-Equal "기다림: 〃 앞 판의 결과 화면까지 본 뒤('다시 하기' 뒤)면 꼬리를 붙임" (Get-WaitText (Invoke-Wait)) '멈춤 4 · 600초 · 총 0 · 손댐 0 · 떠 있음 → 완료+꼬리 · 그림 2 · 입력 0'
Start-Case; . $at 600 'inside'; Check-Equal '기다림: 한도와 동시에 없어지면 멈추지 않고 이어 감' (Get-WaitText (Invoke-Wait)) '돌아옴 · 600초 · 총 600 · 손댐 0 · 떠 있음 → 없어짐(10분 · 그사이 입력 없음) · 그림 2 · 입력 0'
Start-Case -Every { param($name, $count) if ((Get-WorldSeconds) -eq 600) { 'misread' } }
Check-Equal '기다림: 한도에 닿은 회전에 잘못 읽음 → 돌아갔다가, 창이 그대로라 다시 오면 곧바로 멈춤' "$(Invoke-Wait) → $(Get-WaitText (Invoke-Wait))" '돌아옴 → 멈춤 4 · 600초 · 총 600 · 손댐 0 · 떠 있음 → 없어짐(10분 · 그사이 입력 없음) → 떠 있음 → 완료 · 그림 4 · 입력 0'
Start-Case -Moments @{ 대화5 = 'misread' }; . $at 130 'inside'
Check-Equal '기다림: 한 번 잘못 읽은 것으로는 안 끝남' (Get-WaitText (Invoke-Wait)) '돌아옴 · 131초 · 총 131 · 손댐 0 · 떠 있음 → 없어짐(2분 11초 · 그사이 입력 없음) · 그림 2 · 입력 0'
Start-Case; Add-WorldEvent -At 50 -Touch -Do { $script:screenName = 'inside' }
Check-Equal '기다림: 사람이 50초에 눌러 닫음 → 마지막 입력이 언제였는지 남김' (Get-WaitText (Invoke-Wait)) '돌아옴 · 51초 · 총 51 · 손댐 0 · 떠 있음 → 없어짐(51초 · 마지막 입력 0초 전) · 그림 2 · 입력 0'

# 손 · 가려짐: 한도에서 빼고 손댐 장부에는 손을 댄 몫만
Start-Case -CursorOver; Add-Hands -From 100 -To 220
Check-Equal '기다림: 게임 위에서 120초 손을 댐 → 그만큼(손을 뗀 뒤 2.5초까지) 늦게 멈춤' (Invoke-Wait) '멈춤 4'
Check-Equal '기다림: 〃 걸린 시간과 장부 (600 + 손 120 + 2.5)' "$(Get-WorldSeconds) · $(Get-LedgerText)" '722.5 · 총 122.5 · 손댐 122.5'
# 저절로 뜬 창: 손을 뗀 지 1분이 넘어 읽는 입구가 게임을 올림 (51초에 올림 0.51 + 0.65 + 다시 찍기 0.35 → 52.51 부터 1초마다)
Start-Case; Add-WorldEvent -At 50.5 -Do { Open-UserWindow 'plain100:chrome' }; . $at 130 'inside'
Check-Equal '기다림: 다른 창이 저절로 덮음 → 읽는 입구가 지금처럼 게임을 올리고 이어서 봄 (누르기 0)' "$(Invoke-Wait) · $(Get-WorldSeconds)초 · $(Get-RaiseText) · 입력 $(Get-SentText) · $(Get-LedgerText)" '돌아옴 · 131.51초 · 올림 [51] · 입력 0 · 총 131.51 · 손댐 0'
# 사용자가 띄운 창: 51초부터 기다리다 1초마다 봄 → 81초에 걷힌 것을 봄 + 다시 찍기 0.35 → 81.35 부터 1초마다
Start-Case; Add-WorldEvent -At 50.5 -Touch -Do { Open-UserWindow 'plain100:chrome' }; Add-WorldEvent -At 80.5 -Do { Close-Covers }; . $at 130 'inside'
Check-Equal '기다림: 사용자가 다른 창을 30초 띄워 둠 → 올리지 않고 기다렸다가 이어서 봄. 총 장부는 걸린 시간만큼만 (두 번 안 더함)' "$(Invoke-Wait) · $(Get-WorldSeconds)초 · $(Get-RaiseText) · 입력 $(Get-SentText) · 총 $(Format-Seconds ($script:userYieldTotalMs - 5000))" '돌아옴 · 131.35초 · 올림 [] · 입력 0 · 총 131.35'
# 한 번 안 읽힘 → 사용자가 다른 창을 30초 씀 → 걷힌 바로 뒤 한 번 안 읽힘. 이어서 세면 창이 그대로인데 '없어짐' 이 됨
$usesOther = {
  $from = Get-WorldSeconds
  Add-Hands -From $from -To ($from + 29); Open-UserWindow 'plain100:chrome'
  Add-WorldEvent -At ($from + 30) -Do { Close-Covers; $script:screenName = 'loading' }
  . $at ($from + 31) 'dialog'
}
Start-Case -Moments @{ 대화3 = 'misread'; 대화4 = $usesOther }; . $at 200 'inside'
Check-Equal '기다림: 가려짐을 기다린 앞뒤의 안 읽힘을 이어 세지 않음' ((Invoke-Wait) + ' · ' + ((Get-WorldSeconds) -ge 200) + ' · ' + $script:screenName) '돌아옴 · True · inside'
Start-Case -CursorOver -Moments @{ 대화3 = 'misread'; 대화4 = 'misread' }; Add-Hands -From 3.5 -To 6; . $at 60 'inside'   # 손은 커서 치우기가 기다려 판독 번호는 그대로이고 총 장부만 늚
Check-Equal '기다림: 게임 위의 손을 기다린 앞뒤도 이어 세지 않음' ((Invoke-Wait) + ' · ' + ((Get-WorldSeconds) -ge 60) + ' · ' + $script:screenName) '돌아옴 · True · inside'
# 회전마다 가려짐을 기다리면 안 읽힌 것이 이어서 둘이 되지 않습니다. 그래도 지켜본 시간은 쌓이므로 한도에서는 벗어나야 합니다
# 한 바퀴 = 쉼 1 + 가려짐 1(장부에 들어가 한도에서 빠짐) + 다시 찍기 0.35. 100초 뒤로 372번 읽으면 지켜본 것이 100.35 + 371 × 1.35 = 601.2초. 2.5초 안의 입력은 '0초 전' 으로 적힙니다
$coverEachRead = { param($name, $count) if ($name -eq '대화' -and (Get-WorldSeconds) -ge 100) { Send-UserTouch; Open-UserWindow 'plain100:chrome'; Add-WorldEvent -At ((Get-WorldSeconds) + 0.3) -Touch -Do { Close-Covers } } }
Start-Case -Every $coverEachRead; . $at 100 'inside'
$waitText = Get-WaitText (Invoke-Wait); $coverCount = [regex]::Matches($waitText, '가려짐 → 걷힘 → ').Count
Check-Equal '기다림: 없어진 뒤 읽을 때마다 가려짐이 낌 → 끝없이 돌지 않고, 지켜본 것이 10분이 되면 없어진 것으로 보고 돌아감' ($waitText -replace '(가려짐 → 걷힘 → )+', "가려졌다 걷힘 ${coverCount}번 → ") '돌아옴 · 973.2초 · 총 973.2 · 손댐 372 · 떠 있음 → 가려졌다 걷힘 372번 → 없어짐(16분 13초 · 마지막 입력 0초 전) · 그림 2 · 입력 0'

# 끊김: 곧바로 돌아가고, 다시 왔을 때 줄 · 그림 없이 시간만 이어 셈
Start-Case -Every (. $lostBetween 20 40)
Check-Equal '끊김: 그 회전에 돌아감 - 없어졌다는 줄도 그림도 없음' (Get-WaitText (Invoke-Wait)) '끊겨 돌아옴 · 20초 · 총 20 · 손댐 0 · 떠 있음 · 그림 1 · 입력 0'
while ($script:screenCaptureFailing) { Start-Sleep -Seconds 2; [void](Test-CaptureRecovered -Game $fakeGame) }
. $at 60 'inside'
Check-Equal '끊김: 돌아와 창이 그대로면 이어서 기다림 (줄 · 그림은 창 하나에 한 번, 시간은 합쳐 20 + 21초)' (Get-WaitText (Invoke-Wait)) '돌아옴 · 61초 · 총 41 · 손댐 0 · 떠 있음 → 없어짐(41초 · 그사이 입력 없음) · 그림 2 · 입력 0'
$script:screenName = 'dialog'; . $at 90 'inside'
Check-Equal '둘째 창: 없어졌다가 또 뜬 것은 새 창이라 줄과 그림을 다시 남김' (Get-WaitText (Invoke-Wait)) '돌아옴 · 91초 · 총 71 · 손댐 0 · 떠 있음 → 없어짐(41초 · 그사이 입력 없음) → 떠 있음 → 없어짐(30초 · 그사이 입력 없음) · 그림 4 · 입력 0'
Start-Case -Every (. $lostBetween 300 400)
$first = Invoke-Wait
while ($script:screenCaptureFailing) { Start-Sleep -Seconds 2; [void](Test-CaptureRecovered -Game $fakeGame) }
Check-Equal '끊김: 한도는 돌아갔다 다시 와도 합쳐 600초 (300 + 끊긴 100 + 300)' "$first → $(Get-WaitText (Invoke-Wait))" '끊겨 돌아옴 → 멈춤 4 · 700초 · 총 300 · 손댐 0 · 떠 있음 → 완료 · 그림 2 · 입력 0'
Start-Case -Every (. $lostBetween 2 31); Add-WorldEvent -At 25 -Touch -Do { }; . $at 33 'inside'
$first = Invoke-Wait
while ($script:screenCaptureFailing) { Start-Sleep -Seconds 2; [void](Test-CaptureRecovered -Game $fakeGame) }
Check-Equal '끊김: 끊긴 사이 25초에 한 입력도 적음 (기다린 합 2 + 2초와 견주면 놓침)' "$first → $(Get-WaitText (Invoke-Wait))" '끊겨 돌아옴 → 돌아옴 · 34초 · 총 4 · 손댐 0 · 떠 있음 → 없어짐(4초 · 마지막 입력 9초 전) · 그림 2 · 입력 0'
Start-Case -Moments @{ 대화5 = 'misread'; 대화6 = 'lost' }
Check-Equal '끊김: 한 번 안 읽힌 바로 다음 판독에서 끊김 → 없어진 것으로 안 봄' (Get-WaitText (Invoke-Wait)) '끊겨 돌아옴 · 6초 · 총 6 · 손댐 0 · 떠 있음 · 그림 1 · 입력 0'
Start-Case -Moments @{ 대화5 = 'rect' }
Check-Equal '끊김: 창 좌표를 못 읽은 것도 던지지 않고 돌아감' (Get-WaitText (Invoke-Wait)) '끊겨 돌아옴 · 5초 · 총 5 · 손댐 0 · 떠 있음 · 그림 1 · 입력 0'
foreach ($row in @(@('끊김 표시가 없는 같은 글', $false, 'gameWindowGone', 'OCR용 게임 창 좌표를 읽지 못했습니다.'), @('까닭이 다른 같은 글', $true, 'sessionDisconnected', 'OCR용 게임 창 좌표를 읽지 못했습니다.'), @('다른 글', $true, 'gameWindowGone', '알 수 없는 오류'))) {
  Start-Case -Moments @{ 대화2 = [scriptblock]::Create("`$script:screenCaptureFailing = `$$($row[1]); `$script:captureFailCause = '$($row[2])'; throw '$($row[3])'") }
  Check-Equal "예외: $($row[0])은 그대로 올림" (Invoke-Wait) $row[3]
}

# ── 3. 공용 스윕 ──────────────────────────────────────────────────────────
# 값 = 돌려준 값 · 초 · 줄 · 보낸 입력 · 그때 화면
function Invoke-Sweep {
  param([switch]$Off, [switch]$LeaveAttendance)
  try { $out = @(Invoke-PurchasePopupSweep -Game $fakeGame -WaitReconnect:(-not $Off) -LeaveAttendance:$LeaveAttendance) -join ',' } catch { $out = $_.Exception.Message }
  return ('{0} · {1}초 · {2} · 입력 {3} · {4}' -f $out, (Get-WorldSeconds), (Get-NoteText), (Get-SentText), $script:screenName)
}
Start-Case; . $at 130 'inside'
Check-Equal '스윕: 창 → 기다린 뒤 거짓 (부른 고리가 같은 회전에 새 화면을 읽음)' (Invoke-Sweep) 'False · 131초 · 떠 있음 → 없어짐(2분 11초 · 그사이 입력 없음) · 입력 0 · inside'
Start-Case -Screen 'dialogOverPotion'; . $at 130 'potion'
Check-Equal '스윕: 물약 창 위에 뜬 창 → 기다린 뒤 물약 창을 닫고 참' (Invoke-Sweep) 'True · 132.51초 · 떠 있음 → 없어짐(2분 11초 · 그사이 입력 없음) → 물약 닫음 · 입력 누름 · inside'
Start-Case -Screen 'dialogOverPotionSeen'; . $at 130 'potion'
Check-Equal "스윕: 밑에 깔린 물약 창의 '닫기' 가 읽혀도 창이 있는 동안은 안 누름 (그 자리가 이 창의 [확인] 안)" (Invoke-Sweep) 'True · 132.51초 · 떠 있음 → 없어짐(2분 11초 · 그사이 입력 없음) → 물약 닫음 · 입력 누름 · inside'
# 가려짐을 기다린 적이 있으면 읽는 함수가 다음 누르기 하나를 물리고, 진행 불가 판정은 무장만 합니다. 81초에 걷힌 것을 봄 + 다시 찍기 0.35 → 81.35 부터 1초마다 → 130.35 · 131.35 에 안 읽힘
$coverInWait = { Add-WorldEvent -At 50.5 -Touch -Do { Open-UserWindow 'plain100:chrome' }; Add-WorldEvent -At 80.5 -Do { Close-Covers } }
Start-Case -Screen 'dialogOverPotion'; . $coverInWait; . $at 130 'potion'; $held = Invoke-Sweep; $next = Invoke-Sweep
Check-Equal '스윕: 기다리는 사이 가려진 적이 있고 없어진 자리에 물약 창 → 첫 누르기는 물러나고 다음 스윕이 닫음' "$($held -replace '\(.*?\)', '') / $($next -replace '^(\w+) · .* · 입력 ', '$1 · 입력 ')" 'True · 131.86초 · 떠 있음 → 가려짐 → 걷힘 → 없어짐 → 물약 누르기 물러남 · 입력 0 · potion / True · 입력 누름 · inside'
Start-Case; . $coverInWait; . $at 130 'disconnect'; $held = Invoke-Sweep; $next = Invoke-Sweep
Check-Equal '스윕: 기다리는 사이 가려진 적이 있고 연결 끊김 창으로 바뀜 → 이 회전은 누르지 않고 보류, 다음 스윕이 코드 4' ("$held / $next" -replace '\(.*?\)', '') 'True · 131.35초 · 떠 있음 → 가려짐 → 걷힘 → 없어짐 → 보류 · 입력 0 · disconnect / 멈춤 4 · 131.35초 · 떠 있음 → 가려짐 → 걷힘 → 없어짐 → 보류 → 완료 · 입력 0 · disconnect'
Start-Case; . $at 130 'disconnect'
Check-Equal '스윕: 기다리는 사이 연결 끊김 창으로 바뀜 → 누르지 않고 코드 4' (Invoke-Sweep) '멈춤 4 · 131초 · 떠 있음 → 없어짐(2분 11초 · 그사이 입력 없음) → 완료 · 입력 0 · disconnect'
Check-Equal '스윕: 〃 멈춘 까닭은 연결 끊김' ([string]$script:worldLogs[-1]).StartsWith('[완료] 게임 서버 연결이 끊어졌습니다') 'True'
Start-Case -Every (. $lostBetween 20 40)
Check-Equal '스윕: 기다리다 화면이 끊김 → 참으로 돌아가 부른 고리의 동결이 받음 (거짓이면 같은 회전의 다른 판독이 끊김을 풀어 버림)' (Invoke-Sweep) 'True · 20초 · 떠 있음 · 입력 0 · dialog'
# 창이 그대로인데 잘못 읽고 일찍 돌아오면, 다시 도는 스윕이 알아보고 그 자리에서 다시 기다립니다. 밑의 '닫기' 가 읽히는 화면으로 돌려, 떠 있는 동안 누르지 않는 것까지 봅니다
# 7 · 8번째 판독(6 · 7초)을 놓침 → 7초에 돌아와 바로 다시 기다림 → 60 · 61초에 안 읽힘 → 물약 창을 닫는 데 1.51초
$missTwice = { param($name, $count) if ($name -eq '대화' -and $count -in 7, 8) { 'misread' } }
$missAtLimit = { param($name, $count) if ($name -eq '대화' -and (Get-WorldSeconds) -eq 600 -and -not $script:missed) { $script:missed = $true; 'misread' } }   # 10분에 닿은 회전에 한 번만
Start-Case -Screen 'dialogOverPotionSeen' -Every $missTwice; . $at 60 'potion'
Check-Equal '스윕: 두 번 잘못 읽어 일찍 돌아감 → 누르지 않고 그 자리에서 다시 기다리고, 없어진 뒤에 물약 창을 닫음' (Invoke-Sweep) 'True · 62.51초 · 떠 있음 → 없어짐(7초 · 그사이 입력 없음) → 떠 있음 → 없어짐(54초 · 그사이 입력 없음) → 물약 닫음 · 입력 누름 · inside'
Start-Case -Screen 'dialogOverPotionSeen' -Every $missAtLimit; $script:missed = $false
Check-Equal '스윕: 10분에 닿은 바로 그 회전에 한 번 잘못 읽음 → 지나가지도 누르지도 않고 멈춤' (Invoke-Sweep) '멈춤 4 · 600초 · 떠 있음 → 없어짐(10분 · 그사이 입력 없음) → 떠 있음 → 완료 · 입력 0 · dialogOverPotionSeen'
Start-Case -Moments @{ 하단2 = 'lost' }; . $at 130 'inside'
Check-Equal '스윕: 창이 없어진 뒤 다시 도는 스윕이 읽다가 끊김 → 끊긴 채면 늘 참 (다음 회전의 동결이 마감을 지킴)' (Invoke-Sweep) 'True · 131초 · 떠 있음 → 없어짐(2분 11초 · 그사이 입력 없음) · 입력 0 · inside'
Start-Case; Check-Equal '스윕: 안 켠 자리는 지금처럼 지나감' (Invoke-Sweep -Off) 'False · 0초 · 줄 없음 · 입력 0 · dialog'
Start-Case -Screen 'inside'; $plain = Invoke-Sweep -Off; $plainReads = @($script:readCounts.Values | Measure-Object -Sum).Sum
Start-Case -Screen 'inside'; Check-Equal '스윕: 창이 없으면 켜도 지금과 같음 (읽는 수까지)' "$(Invoke-Sweep) · $(@($script:readCounts.Values | Measure-Object -Sum).Sum)" "$plain · $plainReads"
# 출석 완료 화면은 하단 글이 퀘스트 보상 화면과 같아 그것을 닫는 함수(Close-QuestRewardScreen)가 '확인' 을 누릅니다
Start-Case -Screen 'attendance'; Check-Equal '스윕: 출석 완료 화면은 닫음 (스위치를 안 준 때)' (Invoke-Sweep) 'True · 1.51초 · 보상 화면 확인 누름 · 입력 누름 · inside'
Start-Case; . $at 130 'attendance'; Check-Equal '스윕: 기다린 뒤의 스윕에도 출석 완료를 남기는 스위치가 그대로 감' (Invoke-Sweep -LeaveAttendance) 'False · 131초 · 떠 있음 → 없어짐(2분 11초 · 그사이 입력 없음) · 입력 0 · attendance'
Start-Case; . $at 130 'attendance'; Check-Equal '스윕: 〃 스위치를 안 준 때는 안 준 것으로 가서 출석 완료를 닫음' (Invoke-Sweep) 'True · 132.51초 · 떠 있음 → 없어짐(2분 11초 · 그사이 입력 없음) → 보상 화면 확인 누름 · 입력 누름 · inside'
# 대화 상자를 안 읽고 끝난 판정이 앞 회전의 글을 남기면, 창이 없는데 기다림으로 들어갑니다 (하단을 읽다 화면이 끊긴 회전은 그 앞의 끊김 확인에서 돌아가 여기에 안 닿음)
Start-Case -Screen 'inside' -Moments @{ 하단1 = { Open-UserWindow 'plain100:chrome'; Add-WorldEvent -At 5 -Do { Close-Covers } } }; $script:unplayableDialogText = $dialogAlone
# 손을 뗀 지 1분이 넘어 바로 올림: 올림 0.51 + 0.65 + 다시 찍기 0.35
Check-Equal '스윕: 하단을 읽다 가려짐을 기다린 회전은 앞 회전의 글로 기다리지 않음' (Invoke-Sweep) 'False · 1.51초 · 가려져 바로 올림 · 입력 0 · inside'

# ── 4. 입장 직후 키 ───────────────────────────────────────────────────────
$afterEntryActions = @(@{ Key = 32; Label = '자동출발' }, @{ Key = 66; Label = '음식 먹기' }); $afterEntryDelayMs = 300
function Set-AbyssAfterEntryIndex { param($Nonce, $Index, $Keys, $Total) $script:keyIndexes += "$($Index + 1)번 $(Get-WorldSeconds)초"; return 'changed' }
function Invoke-Keys {
  # 값 = 보낸 키 · 끝난 초 · 줄. -Recorded 는 보낼 키의 번호를 적어 두는 어비스 본류의 흐름 (적은 번호와 그때가 덧붙음)
  param([switch]$Recorded)
  $script:keyIndexes = @(); $contract = $(if ($Recorded) { @{ Nonce = 'n'; AfterEntry = @{ Index = 0; Keys = $null } } })
  try { $out = @(Invoke-AfterEntryKeys -Game $fakeGame -LogPrefix '[시험]' -KeyContract $contract) } catch { $out = @("던짐 '$($_.Exception.Message)'") }
  $sent = @([HoneyNogiInput]::Sent | Where-Object { $_ -like '키누름*' } | ForEach-Object { $_.Substring(4).Replace('32', 'Space').Replace('66', 'B') })
  return ('[{0}] · {1}초 · {2}{3}{4}' -f ($sent -join ','), (Get-WorldSeconds), (Get-NoteText), $(if ($out.Count) { " · $($out -join ',')" }), $(if ($Recorded) { " · 적은 번호 [$($script:keyIndexes -join ', ')]" }))
}
Start-Case -Screen 'inside'; Check-Equal '키: 창이 없는 판은 지금과 같음' (Invoke-Keys) '[Space,B] · 0.54초 · 줄 없음'
Start-Case -Screen 'inside' -CursorOver -Moments @{ 대화1 = { Add-Hands -From 0.05 -To 5 } }
Check-Equal '키: 창이 없는 판에서 첫 키 뒤 게임 위의 마우스를 5초 움직여도 둘째 키가 늦어지지 않음' (Invoke-Keys) '[Space,B] · 0.54초 · 줄 없음'
Start-Case; . $at 130 'inside'; Check-Equal '키: 첫 키 앞에 창이 떠 있음 → 없어진 뒤 두 키' (Invoke-Keys) '[Space,B] · 131.54초 · 떠 있음 → 없어짐(2분 11초 · 그사이 입력 없음)'
Start-Case -Screen 'inside'; . $at 0.2 'dialog'; . $at 60 'inside'
Check-Equal '키: 첫 키와 둘째 키 사이에 창이 뜸 → 둘째 키는 없어진 뒤에 한 번' ((Invoke-Keys) -replace ' · [\d.]+초 · ', ' · ') '[Space,B] · 떠 있음 → 없어짐(61초 · 그사이 입력 없음)'
# 첫 키 0.12 + 쉼 0.3 → 0.42초에 창을 보고 1초마다 읽음: 60.42 · 61.42 에 안 읽힘 → 단축키 글자를 0.7초 사이 두 번 봄
Start-Case -Screen 'inside'; . $at 0.2 'dialog'; . $at 60 'clear'
Check-Equal '키: 두 키 사이에 창이 뜨고, 없어진 자리는 클리어 화면 → 첫 키만' (Invoke-Keys) '[Space] · 62.12초 · 떠 있음 → 없어짐(61초 · 그사이 입력 없음) → 남은 키 안 보냄'
Start-Case; . $at 130 'clear'; Check-Equal '키: 기다린 사이 판이 끝남 → 키를 하나도 안 보냄' (Invoke-Keys) '[] · 131.7초 · 떠 있음 → 없어짐(2분 11초 · 그사이 입력 없음) → 남은 키 안 보냄'
Start-Case -Screen 'dialogOverPotion'; . $at 130 'potion'; Check-Equal '키: 없어진 자리에 물약 창 → 먼저 닫고 키 (안 닫으면 음식 키를 그 창이 먹음)' ((Invoke-Keys) -replace ' · [\d.]+초 · ', ' · ') '[Space,B] · 떠 있음 → 없어짐(2분 11초 · 그사이 입력 없음) → 물약 닫고 키로'
Check-Equal '키: 〃 누르기는 물약 창의 닫기 한 번이고 키보다 앞' (([HoneyNogiInput]::Sent | Where-Object { $_ -notlike '키뗌*' }) -join ',') '누름,키누름 32,키누름 66'
Start-Case -Screen 'inside' -Moments @{ 대화1 = 'rect' }; Check-Equal '키: 창 좌표를 그 순간 못 읽음 → 지금처럼 보냄 (던지면 판이 멈춤)' (Invoke-Keys) '[Space,B] · 0.54초 · 줄 없음'
Start-Case -Screen 'inside' -Moments @{ 대화1 = 'lost' }; Check-Equal '키: 화면이 그 순간 안 찍힘 → 지금처럼 보냄' (Invoke-Keys) '[Space,B] · 0.54초 · 줄 없음'
Start-Case -Screen 'inside' -Every { 'lost' }; Check-Equal '키: 화면이 줄곧 안 찍히는 중 → 새로 읽지 않고 지금처럼 보냄' "$(Invoke-Keys) · 대화 상자 판독 $([int]$script:readCounts['대화'])" '[Space,B] · 0.54초 · 줄 없음 · 대화 상자 판독 0'
Start-Case -Every (. $lostBetween 20 30)
Check-Equal '키: 기다리다 화면이 끊김 → 던전 안인 것이 안 보여 키를 안 보냄 (자동사냥 감시가 이어받음)' ((Invoke-Keys) -replace ' · [\d.]+초 · ', ' · ') '[] · 떠 있음 → 남은 키 안 보냄'
# 2번째 판독은 기다리는 중 · 3번째는 돌아온 바로 뒤 · 4번째는 단축키 글자를 읽은 뒤의 키 바로 앞입니다 - 셋 다 못 읽음
Start-Case -Moments @{ 대화2 = 'lost'; 대화3 = 'lost'; 대화4 = 'lost' }; . $at 1 'inside'
Check-Equal '키: 기다리다 끊겼다가 곧바로 돌아옴 → 단축키 글자가 읽혔으면 창이 없는 것이라 보냄' (Invoke-Keys) '[Space,B] · 1.54초 · 떠 있음'
Start-Case -Moments @{ 대화2 = 'lost' }; . $at 60 'inside'
Check-Equal '키: 기다리다 한 번 끊겼는데 돌아와 보니 창이 그대로 → 키를 접지 않고 이어서 기다렸다가 보냄' (Invoke-Keys) '[Space,B] · 61.54초 · 떠 있음 → 없어짐(61초 · 그사이 입력 없음)'
Start-Case -Screen 'inside' -Idle 10 -Moments @{ 대화1 = { Send-UserTouch; Open-UserWindow 'plain100:chrome'; Add-WorldEvent -At 30 -Do { $script:screenName = 'clear' } } }
Check-Equal '키: 창을 읽는 바로 그때 가려지고 그 뒤에서 판이 끝남 → 키를 안 보냄' ((Invoke-Keys) -replace ' · [\d.]+초 · ', ' · ') '[] · 가려짐 → 올림 → 남은 키 안 보냄'
Start-Case; Check-Equal '키: 10분이 지나도 그대로 → 코드 4 · 키 0' (Invoke-Keys) "[] · 600초 · 떠 있음 → 완료 · 던짐 '멈춤 4'"
Start-Case -Every $missAtLimit; $script:missed = $false
Check-Equal '키: 10분에 닿은 바로 그 회전에 한 번 잘못 읽음 → 클리어 대기로 지나가지 않고 멈춤' (Invoke-Keys) "[] · 600초 · 떠 있음 → 없어짐(10분 · 그사이 입력 없음) → 떠 있음 → 완료 · 던짐 '멈춤 4'"
# 번호를 먼저 적고 기다리면, 안 보낸 키가 '보낸 키' 로 남아 이어받은 다음 실행이 그 키를 안 보냅니다
Start-Case; Check-Equal '키 · 번호를 적는 흐름: 10분이 지나도 그대로 → 안 보낸 키는 안 적힘' (Invoke-Keys -Recorded) "[] · 600초 · 떠 있음 → 완료 · 던짐 '멈춤 4' · 적은 번호 []"
Start-Case; . $at 60 'inside'; Check-Equal '키 · 번호를 적는 흐름: 없어진 뒤에 적고 보냄' (Invoke-Keys -Recorded) '[Space,B] · 61.54초 · 떠 있음 → 없어짐(61초 · 그사이 입력 없음) · ok · 적은 번호 [1번 61초, 2번 61.42초]'

# ── 5. 입장을 기다리는 고리 · 시작부의 스윕 반복 ───────────────────────────────
function Invoke-Entry {
  # 첫 입장 대기(45초)의 짜임 그대로: 스윕이 참이면 이번 회전은 끝, 거짓이면 같은 회전에 던전 안인지 봄
  param([int]$Seconds = 45)
  try { Wait-ForScreen -Game $fakeGame -TimeoutSeconds $Seconds -Description '입장' -Condition { if (Invoke-PurchasePopupSweep -Game $fakeGame -WaitReconnect) { return $false }; Test-HomeEndEscHud -Game $fakeGame }; $end = '들어감' } catch { $end = $_.Exception.Message }
  return ('{0} · {1} · 입력 {2}' -f $end, (Get-NoteText), (Get-SentText))
}
Start-Case -Screen 'loading'; . $at 10 'dialog'; . $at 160 'inside'
Check-Equal '고리: 45초 한도인데 창이 150초 떠 있음 → 기다린 만큼 늦춰져 들어감' (Invoke-Entry) '들어감 · 떠 있음 → 없어짐(2분 31초 · 그사이 입력 없음) · 입력 0'
Start-Case -Screen 'loading'; . $at 44.7 'dialog'; . $at 160 'inside'
Check-Equal '고리: 한도를 0.3초쯤 남기고 창이 뜸 → 없어진 그 회전에 새 화면을 읽어 들어감' ((Invoke-Entry) -replace ' · .*$', '') '들어감'
Start-Case -Every { param($name, $count) if ($name -eq '대화' -and ($count % 2) -eq 0) { 'lost' } }
Check-Equal '고리: 읽을 때마다 끊겼다 돌아오기를 되풀이해도 지켜본 1초씩이 쌓여 10분에 멈춤 (끝없이 안 돎 · 1.8초에 1초씩)' "$((Invoke-Entry) -replace ' · .*$', '') · $(Get-WorldSeconds)초" '멈춤 4 · 1080초'
Start-Case -Every { param($name, $count) if ($name -eq '대화' -and (Get-WorldSeconds) -ge 300 -and $script:misreads -lt 2) { $script:misreads++; 'misread' } }; $script:misreads = 0
Check-Equal '고리: 300초에 두 번 잘못 읽음 → 그 자리에서 이어 기다리고 합쳐 10분에 멈춤' "$((Invoke-Entry) -replace ' · .*$', '') · $(Get-WorldSeconds)초" '멈춤 4 · 600초'
Start-Case -Screen 'loading' -Every { param($name, $count) if ($name -eq '대화' -and $script:screenName -eq 'dialog' -and (Get-WorldSeconds) -ge 46 -and -not $script:cutOnce) { $script:cutOnce = $true; 'lost' } }; $script:cutOnce = $false
. $at 44.7 'dialog'; . $at 160 'inside'
Check-Equal '고리: 한도를 0.3초쯤 남기고 창이 뜨고 기다리다 한 번 끊김 → 돌아와 창이 그대로라 이어서 기다리고 들어감' "$((Invoke-Entry) -replace ' · .*$', '') · $(Get-WorldSeconds)초" '들어감 · 161.6초'
Start-Case -Screen 'loading' -Every { param($name, $count) if ($script:screenName -eq 'dialog' -and (Get-WorldSeconds) -ge 50) { if ($name -eq '대화' -and $script:misreads -lt 2) { $script:misreads++; 'misread' } elseif ($name -eq '하단' -and $script:misreads -eq 2 -and -not $script:cutOnce) { $script:cutOnce = $true; 'lost' } } }; $script:misreads = 0; $script:cutOnce = $false
. $at 44.7 'dialog'; . $at 160 'inside'
Check-Equal '고리: 〃 두 번 잘못 읽고 돌아온 바로 그때 끊김 → 마감에 걸리지 않고 이어서 기다려 들어감' "$((Invoke-Entry) -replace '\(.*?\)', '') · $(Get-WorldSeconds)초" '들어감 · 떠 있음 → 없어짐 → 떠 있음 → 없어짐 · 입력 0 · 161.6초'

$workerTree = [System.Management.Automation.Language.Parser]::ParseFile($WorkerPath, [ref]$null, [ref]$null)
$startLoops = @($workerTree.FindAll({ param($node) $node -is [System.Management.Automation.Language.ForStatementAst] -and $node.Extent.Text -match '\(Invoke-PurchasePopupSweep -Game \$game -WaitReconnect\)' }, $true))
Check-Equal '시작부: 스윕 반복은 셋' $startLoops.Count '3'
foreach ($loop in $startLoops) {
  $owner = $loop.Parent
  while ($owner -and $owner -isnot [System.Management.Automation.Language.FunctionDefinitionAst]) { $owner = $owner.Parent }
  $name = "시작부($(if ($owner) { $owner.Name } else { '본체' }))"
  $run = [scriptblock]::Create($loop.Extent.Text)
  Start-Case; . $at 60 'inside'; . $run
  Check-Equal "${name}: 켜자마자 창이 떠 있음 → 기다린 뒤 이어 감" "$(Get-NoteText) · 입력 $(Get-SentText) · $($script:screenName)" '떠 있음 → 없어짐(61초 · 그사이 입력 없음) · 입력 0 · inside'
  # 첫 시도는 물약 창을 닫는 데 쓰고(2.71초) 둘째 시도에서 기다리다 7 · 8번째 판독을 놓침 → 8.71초에 다시 기다림 → 60.71 · 61.71초에 안 읽힘. 셋째 시도는 없습니다
  Start-Case -Screen 'potion' -Behind 'dialog' -Every $missTwice; . $at 60 'inside'; . $run
  Check-Equal "${name}: 둘째 시도에서 두 번 잘못 읽음 → 창이 떠 있는 채 시작 판정으로 가지 않고 다시 기다림" "$(Get-NoteText) · 입력 $(Get-SentText) · $($script:screenName)" '물약 닫음 → 떠 있음 → 없어짐(6초 · 그사이 입력 없음) → 떠 있음 → 없어짐(53초 · 그사이 입력 없음) · 입력 누름 · inside'
  Start-Case -Screen 'potion' -Behind 'dialog'; . $at 60 'potion'; . $run
  Check-Equal "${name}: 물약 창을 닫자 창이 뜨고, 없어진 자리에 물약 창이 또 있음 → 둘 다 닫음" "$((Get-NoteText) -replace '\(.*?\)', '') · 입력 $(Get-SentText)" '물약 닫음 → 떠 있음 → 없어짐 → 물약 닫음 · 입력 누름,누름'
}

# ── 6. 어비스 '다시 하기' 뒤 대기 (11-30 자리) ─────────────────────────────────
# 대기 함수 · 판정 · 시계 · 스윕이 모두 원문입니다. 한도 300초. 0.7초마다 보므로 창을 처음 보는 때는 20.3초이고, 그 뒤 기다림은 1초마다 봅니다 (적은 초는 소수를 버린 것)
function Invoke-Reentry {
  try { $found = Wait-AbyssReentry -Game $fakeGame -LimitSeconds 300 -Context "'다시 하기' 뒤 입장 대기" -ReportRewardReturn -ReportFieldReturn -ClearScreenGrace -ClearScreenEarlyEnd; $end = "$($found.Result) · 클리어 $([Math]::Min(3, $found.PromptStreak)) · 오래 못 봄 $($found.LongUnseen)" } catch { $end = $_.Exception.Message }
  return ('{0} · {1}초 · {2} · 입력 {3}' -f $end, [Math]::Floor((Get-WorldSeconds)), ((Get-NoteText) -replace '\(.*?\)', ''), (Get-SentText))
}
Start-Case -Screen 'loading'; . $at 20 'dialog'; . $at 150 'loading'; . $at 159.5 'clear'
Check-Equal '다시 하기 뒤: 20초에 뜬 창이 150초에 없어지고 159.5초에 클리어 글 → 한도를 다 기다리지 않고 셋째 표본에서 넘김' (Invoke-Reentry) 'timeout · 클리어 3 · 오래 못 봄 True · 161초 · 떠 있음 → 없어짐 → 분류 집계 · 입력 0'
Start-Case -Screen 'loading'; . $at 20 'dialog'; . $at 80 'inside'
Check-Equal '다시 하기 뒤: 창이 없어졌을 때 아직 싸우는 중 → 들어간 것으로 봄' (Invoke-Reentry) 'entered · 클리어 0 · 오래 못 봄 True · 82초 · 떠 있음 → 없어짐 → 입장 계측 · 입력 0'
# 끊긴 회전은 동결(2초) → 탐침 → 마감만 보는 회전(2초)을 거쳐 34.3초에 다시 기다립니다. 지켜본 것은 10 + 47초라 60초를 안 넘고, 끊긴 사이 4초를 잘못 더하면 넘습니다
Start-Case -Screen 'loading' -Every { param($name, $count) if ($name -eq '대화' -and (Get-WorldSeconds) -ge 30 -and -not $script:cutOnce) { $script:cutOnce = $true; 'lost' } }; $script:cutOnce = $false
. $at 20 'dialog'; . $at 80 'inside'
Check-Equal '다시 하기 뒤: 기다리다 한 번 끊김 → 동결을 거쳐 이어서 기다리고, 없어지면 들어간 것으로 봄 (끊긴 동안은 못 본 시간에 안 들어감)' (Invoke-Reentry) 'entered · 클리어 0 · 오래 못 봄 False · 82초 · 떠 있음 → 없어짐 → 입장 계측 · 입력 0'
Start-Case -Screen 'loading' -Every { param($name, $count) if ($name -eq '대화' -and (Get-WorldSeconds) -ge 30 -and $script:misreads -lt 2) { $script:misreads++; 'misread' } }; $script:misreads = 0
. $at 20 'dialog'; . $at 80 'inside'
Check-Equal '다시 하기 뒤: 두 번 잘못 읽음 → 그 자리에서 다시 기다리고, 없어지면 들어간 것으로 봄' (Invoke-Reentry) 'entered · 클리어 0 · 오래 못 봄 True · 82초 · 떠 있음 → 없어짐 → 떠 있음 → 없어짐 → 입장 계측 · 입력 0'
Start-Case -Screen 'loading'; . $at 20 'dialog'; . $at 150 'rewardButtons'
Check-Equal '다시 하기 뒤: 사람이 결과 화면의 3버튼까지 넘김 → 매칭 패널을 못 봤으면 무변화 창 뒤 한 번 더 누르자고 함(오래 못 본 것을 함께 알림)' (Invoke-Reentry) 'reclick · 클리어 0 · 오래 못 봄 True · 151초 · 떠 있음 → 없어짐 · 입력 0'
Start-Case -Screen 'loading'; . $at 20 'dialog'
Check-Equal '다시 하기 뒤: 창이 그대로 → 창이 보인 때부터 10분에 코드 4' (Invoke-Reentry) '멈춤 4 · 620초 · 떠 있음 → 완료 · 입력 0'
$script:bodyCompleted = $true
} finally { if (-not $script:bodyCompleted) { 'FAIL 시험이 끝까지 돌지 않았습니다'; $script:fails++ } }

# ── 7. 켠 자리와 부르는 이름 ─────────────────────────────────────────────────
# 누르기 · 키 · 올리기가 기다림에 들어오면 사용자와 한 약속('누르지 않음')이 깨지므로 부르는 이름을 통째로 못 박습니다
function Get-CallNames { param([string]$Name) $tree = [System.Management.Automation.Language.Parser]::ParseInput((Get-WorkerFunctionText -Name $Name), [ref]$null, [ref]$null); return (@($tree.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } | Sort-Object -Unique) -join ' ') }
Check-Equal '부르는 이름: 글 판정' (Get-CallNames 'Test-ReconnectDialogText') ''
Check-Equal '부르는 이름: 읽기 한 번' (Get-CallNames 'Test-ReconnectDialogVisible') 'Get-GameRegionOcrText Test-ReconnectDialogText'
Check-Equal '부르는 이름: 기다리기' (Get-CallNames 'Wait-ReconnectDialogGone') 'Get-Date Get-UserHandsOffSeconds Get-WaitTimeText Move-CursorOutsideGame Start-Sleep Test-ReconnectDialogVisible Write-LifeDiagnostics Write-RunLog'
$callSites = @{}   # 부르는 함수 → 켠 수/안 켠 수. 이 창을 본 것은 모두 입장 직후라, 들어간 것을 알아봐야 하는 고리와 시작부만 켭니다
foreach ($call in $workerTree.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Invoke-PurchasePopupSweep' }, $true)) {
  $owner = $call.Parent
  while ($owner -and $owner -isnot [System.Management.Automation.Language.FunctionDefinitionAst]) { $owner = $owner.Parent }
  $ownerName = $(if ($owner) { $owner.Name } else { '(본체)' })
  if (-not $callSites.ContainsKey($ownerName)) { $callSites[$ownerName] = @(0, 0) }
  $callSites[$ownerName][$(if ($call.Extent.Text -match '-WaitReconnect') { 0 } else { 1 })]++
}
$siteText = { param([int]$Column) return (($callSites.Keys | Sort-Object | Where-Object { $callSites[$_][$Column] } | ForEach-Object { "$_ $($callSites[$_][$Column])" }) -join ' · ') }
Check-Equal '켠 자리 13곳 + 스윕 자신의 되부르기' (& $siteText 0) '(본체) 4 · Invoke-AbyssHandoffStart 1 · Invoke-AbyssPartyMemberCycle 1 · Invoke-HuntingGroundCycle 2 · Invoke-NormalDungeonCycle 4 · Invoke-PurchasePopupSweep 1 · Wait-AbyssReentry 1'
Check-Equal '안 켠 자리 13곳' (& $siteText 1) ('Invoke-AbyssClearRetouch 1 · Invoke-AbyssMemberLeave 1 · Invoke-AbyssPartyEnterClick 1 · Invoke-AbyssPromptTimeoutClearTouch 1 · Invoke-AbyssReadyCancelClick 1 · Invoke-AbyssRetryClick 1 · ' +
  'Invoke-HuntingGroundCycle 1 · Invoke-LifeGatherCycle 3 · Invoke-NormalDungeonCycle 2 · Wait-AbyssOtherSelection 1')
$waitCalls = @($workerTree.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -in $newFunctions }, $true) | ForEach-Object { $_.GetCommandName() } | Group-Object | Sort-Object Name | ForEach-Object { "$($_.Name) $($_.Count)" }) -join ' · '
Check-Equal '새 함수를 부르는 곳의 수 (글 판정: 스윕 · 읽기 / 읽기: 기다리기 · 키 / 기다리기: 스윕 · 키)' $waitCalls 'Test-ReconnectDialogText 2 · Test-ReconnectDialogVisible 2 · Wait-ReconnectDialogGone 2'
if ($fails -gt 0) { "FAIL 합계 ${fails}건"; exit 1 }
'전부 통과'
exit 0
