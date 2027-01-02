# 어비스 혼자하기: '입장하기' 를 눌렀는데 들어가지 못한 때의 글 (2027-01-02 신설)
#
# 관측 두 번(2026-11-27 04:15 · 11-28 06:06): 전투력과 마도 저항이 모자라 '입장하기' 가 흐렸습니다. '입장하기 클릭' 줄 1 ~ 2초 뒤 '던전 로딩 중...' 으로 넘어가 45초를 기다리다
# '던전 입장 완료 화면 대기 시간이 초과됐습니다.' 로 멈춰, 까닭을 알 수 없었습니다. (누르는 고리는 단추 글자가 한 번만 안 읽혀도 들어간 것으로 보고 넘어갑니다)
# 이제 시간이 다 돼 멈추는 그 순간에만 화면을 한 번 더 읽고, 고른 던전의 이름과 '입장하기' 글자가 둘 다 읽히면 입장 조건을 확인하라는 글로 멈춥니다.
# 누르는 곳 · 기다리는 길이 · 종료 코드(1)는 그대로이고, 하나라도 못 읽으면 지금 글 그대로여야 합니다.
#
# 화면은 이름 하나이고 칸마다 읽히는 글을 표로 둡니다. 맨 아래의 읽는 함수(칸의 글 · HUD)와 누르기만 가짜이고, 그 위의 판정 · 누르기 고리 · 기다리기 · 입장 문장은 워커의 원문입니다.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -ceq "$Expected") { "OK   $Name" }
  else { "FAIL $Name : 실제 [$Actual] 기대 [$Expected]"; $script:fails++ }
}
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
. (Join-Path $PSScriptRoot 'sim_cover_world.ps1')
$workerTexts = @(Import-WorkerFunctions -Names ($coverWorldFunctions + @('Focus-Game', 'Wait-ForScreen', 'Invoke-ClickUntil', 'Get-YieldAdjustedDeadline', 'Test-DungeonEntered',
      'Get-EnterButtonText', 'Test-DetailScreen', 'Get-DetailTitleText', 'Resolve-AbyssDungeonName', 'Get-AbyssOtherDetailName', 'Test-AbyssEnterStillShown',
      'Get-GameOcrText', 'Test-DungeonClearPrompt', 'Get-AbyssClearPromptTextLevel', 'Test-AbyssClearScoreText', 'Read-AbyssClearScoreText', 'Test-WaitedSinceEntryPress', 'Test-RunEndedScreen', 'Test-RunEndedMeanwhile',
      'Invoke-PurchasePopupSweep', 'Get-UnplayableScreenKind', 'Resolve-UnplayableScreenKind', 'Get-UnplayableStopReason', 'Test-GameRestartPopup', 'Close-QuestRewardScreen', 'Test-AttendanceDoneScreen', 'Get-InputSkipText',
      'Test-ReconnectDialogText', 'Test-ReconnectDialogVisible', 'Wait-ReconnectDialogGone')))
function Stop-IfExitLeft {
  # 바꾸지 못한 exit 가 남으면 시험이 그 자리에서 끝나고, exit 0 이면 통과로 보입니다. 그래서 워커와 패널에서 가져온 글은 돌리기 앞에서 모두 봅니다
  param([string]$What, [string[]]$Texts)
  $left = @([System.Management.Automation.Language.Parser]::ParseInput(($Texts -join "`n"), [ref]$null, [ref]$null).FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true))
  if ($left.Count -gt 0) { "FAIL 바꾸지 못한 exit 가 있어 돌리지 않습니다: $What"; exit 1 }
}
Stop-IfExitLeft '불러온 워커 함수' $workerTexts
foreach ($text in $workerTexts) { . ([scriptblock]::Create($text)) }
. $wrapFocus

# ── 화면과 칸 ─────────────────────────────────────────────────────────────
# 칸은 워커가 넘긴 자리의 첫 수로 가립니다 - 다른 칸을 읽으면 그 칸의 글(대개 빈 글)이 나와 판정이 어긋납니다
$areaNames = @{ 12 = '제목'; 17 = '입장 단추'; 13 = '점수표'; 21 = '하단'; 22 = '대화'; 23 = '닫기'; 24 = '재시작'; 25 = '보상'; 400 = '보상 확인' }
$rgDetailTitle = @(12, 1, 1, 1); $rgEnterButton = @(17, 1, 1, 1); $rgClearScore = @(13, 1, 1, 1); $rgClearExit = @(21, 1, 1, 1)
$rgUnplayableDialog = @(22, 1, 1, 1); $rgPopupClose = @(23, 1, 1, 1); $rgRestartPopup = @(24, 1, 1, 1); $rgEventReward = @(25, 1, 1, 1)
$ocrKoreanEngine = 'ko'; $referenceWidth = 1272; $referenceHeight = 717
foreach ($name in '$abyssDungeonTable', '$dungeonMatch', '$minRunDurationMs', '$reconnectWaitLimitSeconds', '$script:reconnectWaitMs', '$script:reconnectDialogSince', '$script:reconnectDialogMs', '$script:unplayableDialogText', '$script:unplayableArmSerial') {
  if ($name -eq '$dungeonMatch') { $selectedDungeon = '허상의 정박지' }   # 고른 던전 (두 번의 기록과 같음)
  Invoke-Expression (Get-SourceAssignmentText -Path $workerPath -Name $name)
}
$screenTexts = @{
  'open' = @{ '제목' = '허상의 정박지'; '입장 단추' = 'Space 입장하기' }                            # 조건이 맞는 상세 화면
  'refused1127' = @{ '제목' = '허상의 정박지'; '입장 단추' = '입장하기'; '하단' = '30 • 1320 기700' }   # 2026-11-27 04:15:44 멈춘 때 로그의 판독 (입장하기 칸 · 하단 문구 · HUD 는 빈 글). 이름은 그때 그림에서 읽은 글
  'refused1128' = @{ '제목' = '허상의 정박지'; '입장 단추' = '입장하기'; '하단' = '320 • 880 기700' }   # 2026-11-28 06:06:25 〃
  'blank' = @{ '제목' = '허상의 정박지' }                                                    # 상세 화면인데 단추 글자만 안 읽힘
  'noTitle' = @{ '입장 단추' = '입장하기' }                                                  # 이름이 안 읽힘
  'other' = @{ '제목' = '광기의 동굴'; '입장 단추' = '입장하기' }                                  # 아는 다른 어비스 던전
  'moveTo' = @{ '제목' = '허상의 정박지'; '입장 단추' = '이동하기' }                                # 캐릭터가 던전에서 멂
  'loading' = @{ }
  'inside' = @{ HUD = $true }
  'reconnect' = @{ '대화' = '서H{접속종료서버통신중오류가발생하여재접속을시도합니다.' }                       # '서버 접속 종료' 창 - 2026-11-13 그림의 판독
  '덮은 창' = @{ }
  'lost' = @{ }
}
function Get-ScreenText {
  param([string]$Area, [string]$Screen)
  if (-not $screenTexts.ContainsKey($Screen)) { throw "모르는 화면: $Screen" }
  return $screenTexts[$Screen][$Area]
}
function Get-AreaText {
  param([int]$ReferenceX)
  if (-not $areaNames.ContainsKey($ReferenceX)) { throw "모르는 칸: $ReferenceX" }
  $area = $areaNames[$ReferenceX]
  $text = [string](Get-ScreenText -Area $area -Screen (Read-World $area))
  $afterRead = $script:readMoments["$area$($script:readCounts[$area]) 뒤"]   # '제목2' 는 둘째로 읽기 바로 앞, '제목2 뒤' 는 글이 나온 바로 뒤에 일어날 일
  if ($afterRead) { . $afterRead }
  return $text
}
function Get-GameRegionOcrText { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine, [switch]$BinaryWhiteText) return (Get-AreaText $ReferenceX) }
function Find-GameTextPoint {
  param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $SearchText, $ExactText, $Scale, $Engine, [switch]$BinaryWhiteText, [string[]]$ExcludeText = @())
  if (((Get-AreaText $ReferenceX) -replace '\s', '').Contains($SearchText)) { return @{ X = 1; Y = 1 } }
  return $null
}
function Test-HomeEndEscHud { param($Game) return [bool](Get-ScreenText -Area 'HUD' -Screen (Read-World 'HUD')) }
foreach ($name in 'Close-NetworkUnstablePopup', 'Close-CoopMissionScreen', 'Close-CoopMissionBoardScreen', 'Close-WeeklyCoopResetPopup') { Set-Item -Path "function:script:$name" -Value { return $false } }   # 이 시험에 안 나오는 팝업
function Write-LifeDiagnostics { param($Game, $Context, [switch]$CaptureOnly, $FilePrefix) }

# ── 1. 입장 문장: '입장하기' 를 누르기 앞부터 멈추거나 들어갈 때까지 ────────────────────
# 워커의 문장을 그대로 잘라 돌립니다
$entryStatements = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.PipelineAst] -and $node.Extent.Text -ceq "Write-RunLog '[어비스] 입장하기 클릭'" }, $true))
if ($entryStatements.Count -ne 1) { "FAIL 자르기: 혼자하기 입장의 첫 문장이 $($entryStatements.Count)곳"; exit 1 }
$entryBlockStatements = @($entryStatements[0].Parent.Statements)
$entryFrom = $entryStatements[0].Extent.StartOffset
$entryBlock = [scriptblock]::Create($workerAst.Extent.Text.Substring($entryFrom - $workerAst.Extent.StartOffset, $entryBlockStatements[-1].Extent.EndOffset - $entryFrom))
Stop-IfExitLeft '잘라 낸 입장 문장 (못 들어간 때도 코드 1 로 끝나야 오류 그림이 남고 커스텀이 다시 시작함)' "$entryBlock"

$oldText = '던전 입장 완료 화면 대기 시간이 초과됐습니다.'
$newText = '입장하기가 진행되지 않습니다. 입장 조건(전투력 · 마도 저항 등)을 확인해 주세요.'
function Invoke-EntryCase {
  # Screen 처음 화면 · AfterPress 첫 누르기 바로 뒤에 일어날 일 · Scene 시작할 때 정해 둘 일 · Moments 몇 번째 판독에서 일어날 일
  # 값 = 끝난 글 · 눌린 수 · 걸린 초 (· 진단 줄)
  param([string]$Screen = 'open', [scriptblock]$AfterPress = { }, [scriptblock]$Scene = { }, [hashtable]$Moments = @{}, [scriptblock]$Block = $entryBlock)
  function Click-GamePoint {
    param($Game, $ReferenceX, $ReferenceY)
    $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''
    if ((Test-GameCovered -Game $Game) -or (Test-UserRecentlyActive)) { $script:lastClickSkipReason = 'user-active'; return }
    $script:lastClickPerformed = $true
    [HoneyNogiInput]::LastInput = [HoneyNogiInput]::Now; Register-SelfInput
    $script:presses++
    if ($script:presses -eq 1) { . $AfterPress }
  }
  Reset-World -IdleSeconds 10 -Front
  Set-Reads $Screen $Moments
  $script:presses = 0; $script:reconnectWaitMs = [double]0; $script:reconnectDialogSince = $null; $script:reconnectDialogMs = [double]0; $script:cycleResultSeen = $false
  $script:contentTag = '[어비스]'; $script:entryWaitBaseMs = [double]1; $script:runEndedBeforeEntry = $true   # 앞 입장이 남긴 값 - 누르기 앞에서 비워야 함
  $game = $fakeGame; $ptEnter = @(1, 1); $timeoutEntry = 45; $refocusEverySeconds = 0
  . $Scene
  $ending = '들어감'
  try { $output = @(. $Block) } catch { $ending = $_.Exception.Message }
  $script:lastEnding = $ending
  if ($ending -ceq '들어감' -and $script:worldLogs[-1] -cne '[어비스] 던전 입장 완료 감지') { $ending = "이어감: $($script:worldLogs[-1])" }
  $diagnostics = @($script:worldLogs | Where-Object { $_.StartsWith('[진단]') })
  return ('{0} · 눌림 {1} · {2}초{3}{4}{5}' -f $ending, $script:presses, (Get-WorldSeconds), $(if ($diagnostics.Count) { ' · ' + ($diagnostics -join ' / ') }), $(if (@($output | Where-Object { $null -ne $_ }).Count) { " · 새어 나온 값 [$($output -join ',')]" }),
    $(if ($script:coverWaitSuspended) { ' · 가려짐 기다림이 꺼진 채' }))
}
$later = { param([double]$Seconds, [string]$Name) Add-WorldEvent -At ((Get-WorldSeconds) + $Seconds) -Do ([scriptblock]::Create("`$script:screenName = '$Name'")) }
$blankOnce = { param([string]$Then) $script:screenName = 'blank'; . $later 0.1 $Then }   # 누른 바로 뒤 단추 글자가 한 번 안 읽히고 곧 다시 보임 (그 순간의 그림은 없음 - '던전 로딩 중...' 으로 넘어가려면 한 번은 안 읽혀야 해서 이렇게 둠)
$sentNote = "[진단] 시간이 다 된 뒤에도 고른 던전의 이름과 '입장하기' 글자가 읽힙니다 (입장하기 누름: 보냄)"
$notSentNote = $sentNote.Replace('보냄', '못 보냄')
# 시각을 세는 법: 누르기 앞의 올리기 0.51 → 누름 · 1초 쉼 → 1.51 부터 0.4초마다 45초 → 46.71
Check-Equal '조건이 모자란 채 누름 (11-27 04:15 기록): 단추 글자가 한 번 안 읽힘 → 45초 뒤 입장 조건 안내' (Invoke-EntryCase 'refused1127' { . $blankOnce 'refused1127' }) "$newText · 눌림 1 · 46.71초 · $sentNote"
Check-Equal '조건이 모자란 채 누름 (11-28 06:06 기록): 〃' (Invoke-EntryCase 'refused1128' { . $blankOnce 'refused1128' }) "$newText · 눌림 1 · 46.71초 · $sentNote"
Check-Equal '조건이 모자란 채 누르기 앞에서 글자가 한 번 안 읽혀 안 누르고 넘어감 → 안내는 같고 진단 줄만 다름' (Invoke-EntryCase 'refused1127' -Moments @{ '입장 단추1' = { . $blankOnce 'refused1127' } }) "$newText · 눌림 0 · 46.2초 · $notSentNote"
Check-Equal '이 실행에서 기다린 적이 한 번도 없어도(장부 0) 누른 것으로 적음' (Invoke-EntryCase 'refused1127' { . $blankOnce 'refused1127' } -Scene { $script:userYieldTotalMs = [double]0 }) "$newText · 눌림 1 · 46.71초 · $sentNote"
Check-Equal '로딩이 안 끝남 → 지금 글 그대로 · 기다린 길이도 같음' (Invoke-EntryCase -AfterPress { $script:screenName = 'loading' }) "$oldText · 눌림 1 · 46.71초"
Check-Equal '시간이 다 된 때 단추 글자가 안 읽힘 → 지금 글 그대로' (Invoke-EntryCase 'refused1127' { $script:screenName = 'blank' }) "$oldText · 눌림 1 · 46.71초"
Check-Equal '시간이 다 된 때 던전 이름이 안 읽힘 → 어느 화면인지 모르니 지금 글 그대로' (Invoke-EntryCase 'refused1127' { . $blankOnce 'noTitle' }) "$oldText · 눌림 1 · 46.71초"
Check-Equal '단추가 이동하기로 바뀌어 있음 → 지금 글 그대로' (Invoke-EntryCase 'open' { $script:screenName = 'moveTo' }) "$oldText · 눌림 1 · 46.71초"
Check-Equal '아는 다른 던전이 열려 있음 → 지금 글 그대로' (Invoke-EntryCase 'refused1127' { . $blankOnce 'other' }) "$oldText · 눌림 1 · 46.71초"

# 잘 들어가는 판: 판정을 부르지 않습니다 (제목은 누르기 앞에서 한 번만 읽음)
Check-Equal '평소대로 6초에 들어감' (Invoke-EntryCase -AfterPress { $script:screenName = 'loading'; . $later 6 'inside' }) '들어감 · 눌림 1 · 6.71초'
Check-Equal '평소대로 들어간 판은 제목을 더 읽지 않음' $script:readCounts['제목'] 1
Check-Equal '시간이 다 되기 바로 앞에 들어감' (Invoke-EntryCase 'refused1127' { . $blankOnce 'loading'; . $later 45.5 'inside' }) '들어감 · 눌림 1 · 46.31초'
Check-Equal '바로 앞에 들어간 판도 제목을 더 읽지 않음' $script:readCounts['제목'] 1

# 헷갈릴 수 있는 것들
$reconnectThen = { param([string]$Then) . $blankOnce $Then; . $later 2 'reconnect'; . $later 132 $Then }   # 2초에 떠서 132초에 없어짐: 2.71 에 봄 → 131초 기다림 → 그만큼 늦게 멈춤
Check-Equal "'서버 접속 종료' 창이 없어졌는데 누른 화면 그대로 → 기다린 131초만큼 늦게 안내" (Invoke-EntryCase 'refused1127' { . $reconnectThen 'refused1127' }) "$newText · 눌림 1 · 177.71초 · $sentNote"
Check-Equal "'서버 접속 종료' 창이 없어졌는데 로딩이 안 끝남 → 멈추는 때가 위와 같고 지금 글 그대로" (Invoke-EntryCase 'open' { . $reconnectThen 'loading' }) "$oldText · 눌림 1 · 177.71초"
Check-Equal '시간이 다 된 그 순간 다른 창이 덮음 → 걷히기를 기다리지 않고 지금 글 그대로' (Invoke-EntryCase 'refused1127' { . $blankOnce 'refused1127'; Add-WorldEvent -At 46.6 -Do { Open-UserWindow 'plain100:chrome' } }) "$oldText · 눌림 1 · 46.71초"
Check-Equal '마지막으로 읽는 사이 화면이 끊김 → 지금 글 그대로' (Invoke-EntryCase 'refused1127' { . $blankOnce 'refused1127' } -Moments @{ '제목2' = 'lost' }) "$oldText · 눌림 1 · 46.71초"
Check-Equal '마지막으로 읽는 사이 창이 사라져 읽기가 오류를 냄 → 그 오류가 지금 글을 덮지 않음' (Invoke-EntryCase 'refused1127' { . $blankOnce 'refused1127' } -Moments @{ '제목2' = { throw 'OCR용 게임 창 좌표를 읽지 못했습니다.' } }) "$oldText · 눌림 1 · 46.71초"
# 기다리는 중에 코드 4 로 멈추는 두 길 (exit 4 는 가짜 세계가 '멈춤 4' 라는 오류로 바꿈)
Check-Equal "'서버 접속 종료' 창이 10분 넘게 남음 → 지금처럼 코드 4" (Invoke-EntryCase 'refused1127' { . $blankOnce 'refused1127'; . $later 2 'reconnect' }) '멈춤 4 · 눌림 1 · 602.71초'
Check-Equal '기다리는 사이 게임이 꺼짐 → 지금처럼 코드 4' (Invoke-EntryCase 'refused1127' { . $blankOnce 'refused1127'; Add-WorldEvent -At 2 -Do { $script:world.Gone = $true } } -Moments @{ 'HUD3' = 'lost' }) '멈춤 4 · 눌림 1 · 2.31초'
foreach ($otherError in 'OCR용 게임 창 좌표를 읽지 못했습니다.', '다른 화면 대기 시간이 초과됐습니다.') {
  Check-Equal "기다리는 중 다른 오류가 나면 그 오류 그대로 · 판정도 안 부름: $otherError" `
    ((Invoke-EntryCase 'refused1127' { . $blankOnce 'refused1127' } -Moments @{ 'HUD3' = { throw $otherError } }) + " · 제목 $($script:readCounts['제목'])번") "$otherError · 눌림 1 · 2.31초 · 제목 1번"
}

# ── 1-나. 맨 끝 catch 까지 이어서: 사용자가 보는 글과 종료 코드 ────────────────────────────────
# 입장 문장을 워커의 맨 끝 catch 로 감쌉니다. 그 본문에서는 '[오류]' 줄까지와 마지막 exit 만 씁니다 (그 사이는 그림과 로그 사본 남기기 - test_game_gone_stop 이 봄)
$bottomStatements = @(@($workerAst.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.TryStatementAst] })[-1].CatchClauses[0].Body.Statements)
$shownAt = @(0..($bottomStatements.Count - 1) | Where-Object { $bottomStatements[$_].Extent.Text.StartsWith('Write-RunLog "[오류] ') })[0]
$bottomText = (@($bottomStatements[0..$shownAt]) + $bottomStatements[-1] | ForEach-Object { $_.Extent.Text }) -join "`n"
$entryToEnd = [scriptblock]::Create("try {`n$entryBlock`n} catch {`n$($bottomText -replace '(?m)^exit (\d+)$', 'throw "멈춤 $1"')`n}")
Stop-IfExitLeft '맨 끝 catch 까지 이은 문장' "$entryToEnd"
function Invoke-EntryToEnd {
  # 11-27 기록 꼴로 시간이 다 될 때까지 간 뒤 맨 끝 catch 까지. 값 = 종료 코드 · 걸린 초 · 남은 글
  param([hashtable]$Moments)
  [void](Invoke-EntryCase 'refused1127' { . $blankOnce 'refused1127' } -Moments $Moments -Block $entryToEnd)
  return ('{0} · {1}초 · {2}' -f $script:lastEnding, (Get-WorldSeconds), (@($script:worldLogs | Where-Object { $_ -match '^\[(완료|오류)\]|끝까지 올라온' }) -join ' ⏎ '))
}
$goneText = '[완료] 게임이 꺼졌습니다 - 자동화를 멈춥니다. 게임을 다시 켠 뒤 시작해 주세요'
Check-Equal '끝까지: 조건이 모자람 → 안내 글 · 코드 1 · 마지막으로 읽는 데 걸린 0.7초만큼만 늦음' (Invoke-EntryToEnd @{ '제목2' = { [HoneyNogiInput]::Now += 700 } }) "멈춤 1 · 47.41초 · [진단] 끝까지 올라온 오류: $newText ⏎ [오류] $newText"
Check-Equal '끝까지: 마지막으로 읽다가 창 좌표 오류 · 게임은 살아 있음 → 지금 글 · 코드 1' (Invoke-EntryToEnd @{ '제목2' = { throw 'OCR용 게임 창 좌표를 읽지 못했습니다.' } }) "멈춤 1 · 46.71초 · [진단] 끝까지 올라온 오류: $oldText ⏎ [오류] $oldText"
Check-Equal '끝까지: 마지막으로 읽는 사이 게임이 꺼짐 → 코드 4 · 오류 줄 없음' (Invoke-EntryToEnd @{ '제목2' = { $script:world.Gone = $true; throw 'OCR용 게임 창 좌표를 읽지 못했습니다.' } }) "멈춤 4 · 46.71초 · [진단] 끝까지 올라온 오류: $oldText ⏎ $goneText"
Check-Equal '끝까지: 이름과 단추를 다 읽은 바로 뒤 게임이 꺼짐 → 안내 글 대신 코드 4' (Invoke-EntryToEnd @{ '입장 단추4 뒤' = { $script:world.Gone = $true } }) "멈춤 4 · 46.71초 · [진단] 끝까지 올라온 오류: $newText ⏎ $goneText"

# ── 2. 판정: 읽는 동안만 가려짐 기다림을 끔 ────────────────────────────────────────
$script:suspendedWhileRead = @()
foreach ($row in @(@('refused1127', 'True'), @('refused1128', 'True'), @('open', 'True'), @('noTitle', 'False'), @('blank', 'False'), @('loading', 'False'), @('inside', 'False'), @('other', 'False'), @('moveTo', 'False'))) {
  Reset-World -IdleSeconds 10 -Front
  Set-Reads $row[0] @{ '제목1' = { $script:suspendedWhileRead += [bool]$script:coverWaitSuspended }; '입장 단추1' = { $script:suspendedWhileRead += [bool]$script:coverWaitSuspended } }
  $script:suspendedWhileRead = @()
  $answer = @(Test-AbyssEnterStillShown -Game $fakeGame)
  Check-Equal "판정: $($row[0])" ('{0} · 값 {1}개 · 읽는 동안 꺼짐 {2} · 끝난 뒤 {3}' -f $answer[0], $answer.Count, ($script:suspendedWhileRead -notcontains $false), $script:coverWaitSuspended) "$($row[1]) · 값 1개 · 읽는 동안 꺼짐 True · 끝난 뒤 False"
}
foreach ($area in '제목', '입장 단추') {
  Reset-World -IdleSeconds 10 -Front
  Set-Reads 'refused1127' @{ "${area}1" = { throw '창이 사라짐' } }
  $answer = @(try { Test-AbyssEnterStillShown -Game $fakeGame } catch { "오류 $($_.Exception.Message)" })
  Check-Equal "판정: $area 을(를) 읽다가 오류가 나면 거짓 · 가려짐 기다림은 다시 켬" "$($answer -join ',') · $script:coverWaitSuspended" 'False · False'
}
$callers = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Test-AbyssEnterStillShown' }, $true))
Check-Equal '판정을 부르는 곳은 입장 문장의 한 곳' ('{0} · {1}' -f $callers.Count, ($callers.Count -eq 1 -and $callers[0].Extent.StartOffset -gt $entryFrom -and $callers[0].Extent.EndOffset -le $entryBlockStatements[-1].Extent.EndOffset)) '1 · True'

# ── 3. 패널에 보이는 글 ──────────────────────────────────────────────────────
$panelTexts = @(Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_gui.ps1') -Names @('Remove-WorkerDoneMarkerTails', 'Convert-WorkerLogLineForGui'))
Stop-IfExitLeft '패널 함수' $panelTexts
foreach ($definition in $panelTexts) { Invoke-Expression $definition }
foreach ($custom in $false, $true) {
  Check-Equal "패널 로그 창($(if ($custom) { '커스텀' } else { '일반 반복' })): 안내 글이 그대로 보이고 진단 줄은 파일에만" `
    ('{0} / {1}' -f (Convert-WorkerLogLineForGui "04:15:44 [오류] $newText" $custom), (Convert-WorkerLogLineForGui "04:15:44 $sentNote" $custom)) "04:15:44 [오류] $newText / "
}

# ── 4. 저장된 게임 그림으로 (진짜 글자 읽기) ────────────────────────────────────
$imageRoot = Join-Path $projectRoot '던전이미지'
$imageRows = @(
  # 그림 · 던전 이름과 '입장하기' 가 둘 다 읽히나 · 무슨 화면
  @('어비스\20261127_v2113_입장조건미달_입장하기비활성\error_20261127_h04m15s44.png', 'True', '전투력 · 마도 저항이 모자람 (11-27 04:15)'),
  @('어비스\20261128_v2113_입장조건미달_재발\error_20261128_h06m06s25.png', 'True', '전투력 · 마도 저항이 모자람 (11-28 06:06)'),
  @('어비스\20261008_메뉴아이콘_실기3_콘솔전환\frames\cap_085919_350_1908x1076.png', 'True', '조건이 맞는 상세 화면 (1908 창 · 혼자하기)'),
  @('어비스\20260918_다시하기_04_로딩_던전제목_1272x717.png', 'False', '로딩 화면'),
  @('어비스\20260916_어비스상세_제목판독_탭별\3_혼자하기.png', 'False', "상세 화면 - 단추가 '이동하기'"),
  @('어비스\20260918_다른던전가기_01b_카드클릭후_상세화면_광기의동굴_함께하기_1272x717.png', 'False', '아는 다른 던전의 상세 화면'),
  @('어비스\20261116_v2112_재입장대기300초_새판클리어화면_정지\error_20261116_h13m57s32_클리어대기필드판정_추적기깨짐.png', 'False', '던전 안'),
  @('던전\20260813_ESC버튼이탈_네이티브1908_필드HUD.png', 'False', '필드 (1908 창)'))
if (-not (Test-Path -LiteralPath $imageRoot)) {
  "SKIP 그림 재생: 던전이미지 폴더가 없어 건너뜁니다 (로컬 전용 - 개발 PC 외): $imageRoot"
} else {
  # 폴더가 있는데 그림이 없으면 건너뛰지 않고 실패로 칩니다 - 파일 하나를 옮긴 것이 이 확인을 조용히 끄지 않게
  Add-Type -AssemblyName System.Drawing
  Add-Type -AssemblyName System.Runtime.WindowsRuntime
  [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType = WindowsRuntime] | Out-Null
  [Windows.Graphics.Imaging.BitmapPixelFormat, Windows.Graphics.Imaging, ContentType = WindowsRuntime] | Out-Null
  [Windows.Globalization.Language, Windows.Globalization, ContentType = WindowsRuntime] | Out-Null
  [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime] | Out-Null
  $asTaskMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 } | Select-Object -First 1
  $ocrKoreanEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('ko')))
  if (-not $ocrKoreanEngine) {
    'SKIP 그림 재생: ko 글자 읽기 엔진을 만들 수 없어 건너뜁니다 (언어 팩 없음)'
  } else {
    # 위의 가짜 읽기를 워커의 원문으로 되돌립니다. 바꾸는 것은 화면을 뜨는 한 줄뿐입니다 (화면 대신 그림에서)
    $config = $null
    function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }
    foreach ($constantName in '$rgDetailTitle', '$rgEnterButton') { . ([scriptblock]::Create((Get-SourceAssignmentText -Path $workerPath -Name $constantName))) }
    function Test-BlankCapture { param($Bitmap) return $false }
    function Register-CaptureSuccess { }
    function Register-CaptureFailure { throw '캡처 실패가 불림' }
    function Copy-ReplayRegion {
      # 늘리거나 섞지 않고 그 칸의 점을 그대로 옮깁니다
      param($Graphics, [int]$Left, [int]$Top, [int]$Width, [int]$Height)
      $Graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
      $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
      $Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
      $Graphics.DrawImage($script:windowImage, (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)), (New-Object System.Drawing.Rectangle($Left, $Top, $Width, $Height)), [System.Drawing.GraphicsUnit]::Pixel)
    }
    $screenCopyLine = '$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)'
    $captureText = (Get-WorkerFunctionText -Name 'Get-GameRegionCapture').Replace($screenCopyLine, 'Copy-ReplayRegion -Graphics $sourceGraphics -Left $cropLeft -Top $cropTop -Width $cropWidth -Height $cropHeight')
    if ($captureText.Contains('CopyFromScreen')) { 'FAIL 그림 재생: 진짜 화면을 뜨는 줄이 남았습니다'; exit 1 }
    $replayTexts = @($captureText) + @(foreach ($name in 'Invoke-OcrOnBitmap', 'Await-WinRt', 'Get-GameRegionOcrText') { Get-WorkerFunctionText -Name $name })
    Stop-IfExitLeft '그림을 읽는 워커 함수' $replayTexts
    foreach ($text in $replayTexts) { . ([scriptblock]::Create($text)) }
    foreach ($row in $imageRows) {
      $imagePath = Join-Path $imageRoot $row[0]
      if (-not (Test-Path -LiteralPath $imagePath)) { "FAIL 그림 없음: 던전이미지\$($row[0]) - 폴더를 옮겼다면 이 시험의 경로도 함께 고칠 것"; $fails++; continue }
      $script:windowImage = New-Object System.Drawing.Bitmap($imagePath)
      try {
        Reset-World -IdleSeconds 10 -Front
        $windowRect = New-Object HoneyNogiInput+RECT
        $windowRect.Right = $script:windowImage.Width; $windowRect.Bottom = $script:windowImage.Height
        [HoneyNogiInput]::Window = $windowRect
        "  (제목 '$(Get-DetailTitleText -Game $fakeGame)' · 단추 '$(Get-EnterButtonText -Game $fakeGame)')"
        Check-Equal "그림: $($row[2])" (Test-AbyssEnterStillShown -Game $fakeGame) $row[1]
      } finally { $script:windowImage.Dispose() }
    }
  }
}

if ($fails -eq 0) { '전부 통과' } else { "FAIL: $fails 건" }
exit $fails
