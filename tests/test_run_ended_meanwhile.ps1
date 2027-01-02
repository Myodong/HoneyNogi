# 게임이 가려져 있던 사이 판이 끝나 있을 때 - 입장을 못 봤어도 클리어 화면부터 이어 가기 (2026-12-27 신설 - '다른 창이 게임을 가릴 때 기다리기' 단위 5-2)
#
# '입장하기' 를 누른 뒤 다른 창이 게임을 덮으면, 걷혔을 때는 판이 이미 끝나 클리어 화면이 떠 있을 수 있습니다 (8월 뒤 가장 빨랐던 판: 던전 70초 · 심층 70초 · 사냥터 182초 · 어비스 120초).
# 입장을 기다리는 자리들은 던전 안의 표시(HUD · 추적기)만 봐서, 클리어 화면 앞에서 한도까지 기다리다 오류로 멈췄습니다.
# 그래서 단추를 누른 뒤 정말로 기다린 적이 있을 때만 '판이 끝난 화면' 도 봅니다. 맞으면 입장 뒤의 키를 보내지 않고 클리어 대기로 보냅니다 (판을 세는 자리는 지금 그대로).
#
# 화면은 이름 하나이고, 그 화면에서 칸마다 읽히는 글을 표로 둡니다. 맨 아래의 읽는 함수 셋(칸의 글 · 글자 찾기 · HUD)만 가짜이고, 그 위의 판정 · 기다리기 · 올리기 · 입장 문장은 워커의 원문입니다.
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
foreach ($text in Import-WorkerFunctions -Names ($coverWorldFunctions + @('Focus-Game', 'Wait-ForScreen', 'Invoke-ClickUntil', 'Get-YieldAdjustedDeadline', 'Test-DungeonEntered', 'Test-InDungeonQuest', 'Resolve-DgEntryAfterYield', 'Resolve-HtEntryAfterYield',
      'Resolve-DgEnterConfirmPopup', 'Read-DgTitleText', 'Get-DgStageEnterButtonText', 'Test-DgImePopupVisible', 'Test-ImeOverlayText', 'Find-DgRetryButtonPoint', 'Find-HtNewMissionPoint', 'Find-HtEntryButtonPoint',
      'Get-GameOcrText', 'Test-DungeonClearPrompt', 'Get-AbyssClearPromptTextLevel', 'Test-AbyssClearScoreText', 'Read-AbyssClearScoreText',
      'Test-WaitedSinceEntryPress', 'Test-HtMissionQuestText', 'Test-LootRevealScreen', 'Test-RunEndedScreen', 'Test-RunEndedMeanwhile', 'Test-AbyssPartyNeededPopupText', 'Test-AbyssPartyNeededPopup', 'Invoke-AbyssPartyNeededPopupEnter', 'Get-DetailTitleText', 'Test-AbyssEnterStillShown',
      'Invoke-PurchasePopupSweep', 'Get-UnplayableScreenKind', 'Resolve-UnplayableScreenKind', 'Get-UnplayableStopReason', 'Test-GameRestartPopup', 'Close-QuestRewardScreen', 'Test-AttendanceDoneScreen', 'Get-InputSkipText',
      'Test-ReconnectDialogText', 'Test-ReconnectDialogVisible', 'Wait-ReconnectDialogGone'))) { . ([scriptblock]::Create($text)) }
. $wrapFocus

# ── 화면과 칸 ─────────────────────────────────────────────────────────────
# 칸은 워커가 넘긴 자리의 첫 수로 가립니다 - 다른 칸을 읽으면 그 칸의 글(대개 빈 글)이 나와 판정이 어긋납니다
$areaNames = @{ 11 = '추적기'; 12 = '제목'; 13 = '점수표'; 14 = '전리품'; 15 = '결과 단추'; 16 = '새 임무'; 17 = '입장 단추'; 18 = '첫 화면 단추'; 19 = '입력기'; 20 = '확인 팝업'; 21 = '하단'; 22 = '대화'; 23 = '닫기'; 24 = '재시작'; 25 = '보상'; 400 = '보상 확인' }
$rgQuestTracker = @(11, 1, 1, 1); $rgDgTitle = @(12, 1, 1, 1); $rgClearScore = @(13, 1, 1, 1); $rgDgLootReveal = @(14, 1, 1, 1); $rgDgRetryBtn = @(15, 1, 1, 1); $rgHtRetryBtn = @(16, 1, 1, 1)
$rgDgEnterBtn = @(17, 1, 1, 1); $rgHtEnterBtn = @(18, 1, 1, 1); $rgImePopup = @(19, 1, 1, 1); $rgDgWeekPopup = @(20, 1, 1, 1); $rgClearExit = @(21, 1, 1, 1); $rgUnplayableDialog = @(22, 1, 1, 1); $rgPopupClose = @(23, 1, 1, 1); $rgRestartPopup = @(24, 1, 1, 1); $rgEventReward = @(25, 1, 1, 1)
$ocrKoreanEngine = 'ko'; $allDungeonKeywords = @('정박지'); $referenceWidth = 1272; $referenceHeight = 717
$rgDetailTitle = $rgDgTitle; $dungeonMatch = '정박'   # 어비스 상세 화면의 이름 칸 - 혼자하기가 시간을 넘긴 뒤 한 번 읽음
Invoke-Expression (Get-SourceAssignmentText -Path $workerPath -Name '$minRunDurationMs')   # 한 판이 끝날 만한 길이 (소스에 없거나 둘이면 던짐)
$insideTracker = @{ dungeon = '룬다 1층 1구역 클리어'; hunting = '•거인의 무덤 몬스터 소탕 0/45'; abyss = '허상의 정박지 클리어' }
$screenTexts = @{
  'loading' = @{ }
  'reconnect' = @{ '대화' = '서H{접속종료서버통신중오류가발생하여재접속을시도합니다.' }   # '서버 접속 종료' 창 - 2026-11-13 그림의 판독
  'lost' = @{ }
  'inside' = @{ HUD = $true; '추적기' = $insideTracker }
  'field' = @{ HUD = $true; '추적기' = '[주간 목표] 모험가 길드의 정기 의뢰' }
  'fieldPromo' = @{ HUD = $true; '추적기' = '추천 十 퀘스트 수요일 던전 소탕 요일 던전으로 이동' }   # 필드의 추천 탭 - 저장 그림 515장에 있는 글
  'options' = @{ '제목' = '<룬다 1층 1구역'; '입장 단추' = 'Space 입장하기'; '첫 화면 단추' = '입장하기'; '결과 단추' = '입장하기'; '새 임무' = '임무 시작' }   # 던전 옵션 화면 · 사냥터 첫 화면 · 어비스 상세 화면
  'optionsNoTitle' = @{ '제목' = '로다0'; '입장 단추' = 'Space 입장하기'; '결과 단추' = '입장하기' }
  'optionsNoButton' = @{ '제목' = '<룬다 1층 1구역'; '결과 단추' = '입장하기' }
  'huntFirst' = @{ '첫 화면 단추' = '임무 시작'; '새 임무' = '임무 시작' }
  'huntFirstIme' = @{ '입력기' = '한국어 Microsoft 입력기'; '새 임무' = '임무 시작' }
  'clear' = @{ '하단' = '화면을 터치해 주세요' }
  'clearHud' = @{ HUD = $true; '하단' = '화면을 터치해 주세요'; '전리품' = '발견한 전리품'; '결과 단추' = '다시 하기'; '새 임무' = '새 임무 선택' }
  'weakScore' = @{ '하단' = '면백치해'; '점수표' = '몬스터 처치 완벽한 클리어' }
  'weakOnly' = @{ '하단' = '면백치해' }
  'scoreOnly' = @{ '점수표' = '몬스터 처치 완벽한 클리어' }
  'loot' = @{ '전리품' = '발견한 전리품' }
  'lootItems' = @{ '전리품' = '발견한 전리품'; '하단' = '특급 생가죽+ 별러디 허브 변형의 마나석 끈기 풀' }   # 저장 그림의 글
  'result' = @{ '하단' = '나가기 다시 하기 다음 구역으로'; '결과 단추' = '다시 하기' }
  'coinResult' = @{ '하단' = '나가기 다시 하기 다음 구역으로'; '전리품' = '발견한 전리품'; '결과 단추' = '다시 하기' }   # 물건이 많으면 전리품 글이 전리품 화면과 같은 자리에 있음
  'huntResult' = @{ '하단' = '나가기 머무르기 새 임무 선택'; '전리품' = '발견한 전리품'; '새 임무' = '새 임무 선택' }
  'reward' = @{ '하단' = '나가기 다시 하기 다른 던전 가기'; '점수표' = '몬스터 처치 완벽한 클리어'; '결과 단추' = '다시 하기' }   # 어비스 3버튼 보상 화면
  'waiting' = @{ '하단' = '나가기 파티장 선택 대기' }   # 어비스 파티원의 보상 화면 - 클리어 문구가 아니라 점수표까지 읽음
  'network' = @{ '하단' = '나가기 다시 시도하기'; '결과 단추' = '다시 시도하기' }   # 네트워크 창의 단추는 '다시 하기' 처럼 읽힘
  'partyPopup' = @{ '하단' = '취소 Space 우연한 만남으로 입장' }   # 어비스 '같이 할 동료가 필요합니다' 창
}
function Get-ScreenText {
  param([string]$Area, [string]$Screen)
  if (-not $screenTexts.ContainsKey($Screen)) { throw "모르는 화면: $Screen" }
  $text = $screenTexts[$Screen][$Area]
  if ($text -is [hashtable]) { return [string]$text[$script:entryKind] }
  return $text
}
function Get-AreaText {
  param([int]$ReferenceX)
  if (-not $areaNames.ContainsKey($ReferenceX)) { throw "모르는 칸: $ReferenceX" }
  $area = $areaNames[$ReferenceX]
  return ([string](Get-ScreenText -Area $area -Screen (Read-World $area)))
}
function Get-GameRegionOcrText { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine, [switch]$BinaryWhiteText) return (Get-AreaText $ReferenceX) }
function Find-GameTextPoint {
  param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $SearchText, $ExactText, $Scale, $Engine, [switch]$BinaryWhiteText, [string[]]$ExcludeText = @())
  $text = (Get-AreaText $ReferenceX) -replace '\s', ''
  if ($text.Contains($SearchText) -and @($ExcludeText | Where-Object { $text.Contains($_) }).Count -eq 0) { return @{ X = 1; Y = 1 } }
  return $null
}
function Test-HomeEndEscHud { param($Game) return [bool](Get-ScreenText -Area 'HUD' -Screen (Read-World 'HUD')) }
$script:behindNetwork = 'clear'
function Close-NetworkUnstablePopup {
  # 네트워크 창이 보이면 '다시 시도하기' 를 누르고 3초 쉰 뒤 참 (워커의 것과 같은 끝). 뒤에 있던 화면이 드러남
  param($Game, $LogPrefix)
  if ((Read-World '네트워크') -ne 'network') { return $false }
  $script:screenName = $script:behindNetwork
  Start-Sleep -Seconds 3
  return $true
}
# 공용 스윕은 워커의 원문입니다 - '서버 접속 종료' 창을 기다리는 길까지 입장 문장과 이어 돕니다. 이 시험에 안 나오는 팝업 셋과 그림만 가짜
foreach ($name in 'Close-CoopMissionScreen', 'Close-CoopMissionBoardScreen', 'Close-WeeklyCoopResetPopup') { Set-Item -Path "function:script:$name" -Value { return $false } }
function Write-LifeDiagnostics { param($Game, $Context, [switch]$CaptureOnly, $FilePrefix) }
foreach ($name in '$reconnectWaitLimitSeconds', '$script:reconnectWaitMs', '$script:reconnectDialogSince', '$script:reconnectDialogMs', '$script:unplayableDialogText', '$script:unplayableArmSerial') { Invoke-Expression (Get-SourceAssignmentText -Path $workerPath -Name $name) }
function Get-ReadTotal { return [int](@($script:readCounts.Values) | Measure-Object -Sum).Sum }

# ── 1. 한 표본: 판이 끝난 화면인가 ──────────────────────────────────────────
# 던전 · 사냥터는 클리어 화면 → 전리품 → 결과 화면까지, 어비스는 클리어 화면까지입니다 (3버튼 보상 화면은 앞 판의 것일 수 있어 끝난 증거로 안 씀)
# 결과 화면도 앞 판의 것일 수 있는 때가 있습니다 - 던전 옵션 화면과 사냥터 첫 화면은 앞 판의 결과 화면 위에 떠 있어 닫히면 그 화면이 다시 보입니다(2026-12-25 피오드 · 12-27 사냥터 그림). 새 판의 끝으로
# 보면 안 한 판을 세므로, 그런 때는 결과 화면을 빼고(NoResult) 단추가 아직 없는 전리품 화면까지만 받습니다. 언제 빼는지는 2절
# 흐린 문구는 던전 · 사냥터가 그대로 받고, 보는 순간 판을 세는 어비스만 점수표까지 봅니다. 문구가 통째로 안 읽힌 던전 클리어 화면은 점수표로 압니다 (클리어 대기와 같음 - 7절의 그림 아홉 장)
$script:contentTag = '[시험]'
$screenKinds = @(@('dungeon', $false), @('dungeon', $true), @('hunting', $false), @('hunting', $true), @('abyss', $false))   # 종류 · 결과 화면을 빼나
foreach ($row in @(
    # 화면 · 던전 · 던전(결과 뺌) · 사냥터 · 사냥터(결과 뺌) · 어비스
    @('clear', 'True True True True True', '클리어 화면'),
    @('weakScore', 'True True True True True', '클리어 화면 - 글이 깨졌지만 점수표가 보임'),
    @('weakOnly', 'True True True True False', '깨진 글만 (점수표 없음)'),
    @('scoreOnly', 'True True True True False', '점수표만 - 문구가 통째로 안 읽힌 클리어 화면'),
    @('loot', 'True True True True False', '전리품 화면'),
    @('lootItems', 'True True True True False', '전리품 화면 - 물건 이름이 함께 읽힘'),
    @('result', 'True False False False False', "던전 결과 화면 ('다시 하기')"),
    @('coinResult', 'True False True False False', "결과 화면 - '발견한 전리품' 도 읽힘"),
    @('huntResult', 'True False True False False', "사냥터 결과 화면 ('새 임무 선택')"),
    @('reward', 'True False True False False', "어비스 보상 화면 (3버튼) - 점수표가 남아 있어도 '나가기' 가 있으면 클리어 화면이 아님 (던전 · 사냥터에는 없는 화면)"),
    @('clearHud', 'False False False False False', 'HUD 가 보이면 다른 글이 다 맞아도 아님'),
    @('inside', 'False False False False False', '싸우는 중'),
    @('loading', 'False False False False False', '로딩'))) {
  $answers = foreach ($kind in $screenKinds) { $script:entryKind = $kind[0]; Reset-World -IdleSeconds 10 -Front; Set-Reads $row[0]; Test-RunEndedScreen -Game $fakeGame -Kind $kind[0] -NoResult:$kind[1] }
  Check-Equal "판정(던전 · 〃 결과 뺌 · 사냥터 · 〃 결과 뺌 · 어비스): $($row[2])" ($answers -join ' ') $row[1]
}
$screenTexts['buttonOnly'] = @{ '결과 단추' = '다시 하기'; '새 임무' = '새 임무 선택' }   # 커서가 하단 글과 전리품 글을 덮고 단추만 읽힌 결과 화면
$answers = foreach ($kind in $screenKinds) { $script:entryKind = $kind[0]; Reset-World -IdleSeconds 10 -Front; Set-Reads 'buttonOnly'; Test-RunEndedScreen -Game $fakeGame -Kind $kind[0] -NoResult:$kind[1] }
Check-Equal "판정(던전 · 〃 결과 뺌 · 사냥터 · 〃 결과 뺌 · 어비스): 결과 화면의 단추만 읽힘" ($answers -join ' ') 'True False True False False'
foreach ($word in '나가기', '머무르기', '다셔 하기', '새임 선택', '세정보를 수 있습니다') {
  # 결과 화면을 빼는 때: 커서가 덮거나 글이 깨져 하나만 읽혀도 단추가 있는 결과 화면입니다
  $screenTexts['partResult'] = @{ '전리품' = '발견한 전리품'; '하단' = $word }
  $answers = foreach ($kind in 'dungeon', 'hunting') { $script:entryKind = $kind; Reset-World -IdleSeconds 10 -Front; Set-Reads 'partResult'; Test-RunEndedScreen -Game $fakeGame -Kind $kind -NoResult }
  Check-Equal "판정(결과 뺌): 결과 화면의 글이 '$word' 하나만 읽혀도 전리품 화면으로 안 봄" ($answers -join ' ') 'False False'
}
foreach ($row in @(
    @('dungeon', 'options', '던전 옵션 화면'), @('dungeon', 'optionsNoTitle', '던전 옵션 화면 - 제목이 깨져도 단추 글로'), @('dungeon', 'optionsNoButton', '던전 옵션 화면 - 단추를 못 읽어도 제목으로'),
    @('hunting', 'huntFirst', '사냥터 첫 화면'), @('hunting', 'huntFirstIme', '사냥터 첫 화면 - 입력기 창이 단추를 덮음'))) {
  $script:entryKind = $row[0]; Reset-World -IdleSeconds 10 -Front; Set-Reads $row[1]
  Check-Equal "판정: $($row[2]) 은 아님 ('하기' · '임무' 글자가 결과 단추처럼 읽혀도)" (Test-RunEndedScreen -Game $fakeGame -Kind $row[0]) 'False'
}
$script:entryKind = 'dungeon'; Reset-World -IdleSeconds 10 -Front; Set-Reads 'inside'
[void](Test-RunEndedScreen -Game $fakeGame -Kind 'dungeon')
Check-Equal 'HUD 가 보이면 그것만 읽음' (Get-ReadTotal) 1
# 여기서 전리품 화면으로 본 것은 클리어 대기를 거쳐 결과 화면 대기(Wait-ForResultScreen)가 이어받아 라벨을 누릅니다 - 찾는 칸이나 글자가 다르면 한쪽만 알아봅니다
$lootCalls = foreach ($name in 'Test-LootRevealScreen', 'Wait-ForResultScreen') {
  $found = @([System.Management.Automation.Language.Parser]::ParseInput((Get-WorkerFunctionText -Name $name), [ref]$null, [ref]$null).FindAll({
        param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Find-GameTextPoint') -and $node.Extent.Text.Contains('$rgDgLootReveal') }, $true))
  "$($found.Count)곳 $(($found | ForEach-Object { $_.Extent.Text -replace '[\s`]+', ' ' }) -join ' / ')"
}
Check-Equal '전리품 화면을 찾는 칸과 글자는 결과 화면 대기의 것과 같음 (저마다 한 곳)' $lootCalls[0] $(if ($lootCalls[1].StartsWith('1곳 ')) { $lootCalls[1] } else { "결과 화면 대기에서 못 찾음: $($lootCalls[1])" })

# ── 2. 두 표본: 단추를 누른 뒤 정말로 기다린 적이 있을 때만 ──────────────────────
function Invoke-EndedCase {
  # Base = 누른 때의 총 장부 (-1 = 이번 입장에서 아직 안 누름) · Waited = 그 뒤에 기다린 ms · Times = 이어서 몇 번 부르나. 값 = 답 · 걸린 초 (· 읽은 수)
  param([string]$Kind = 'dungeon', [string]$Screen = 'clear', [hashtable]$Moments = @{}, [double]$Base = 5000, [double]$Waited = 60000, [int]$Times = 1, [switch]$Reads, [switch]$NoResult)
  $script:entryKind = $Kind
  Reset-World -IdleSeconds 10 -Front
  $script:entryWaitBaseMs = $Base
  $script:userYieldTotalMs = [double]5000 + $Waited
  Set-Reads $Screen $Moments
  $answers = foreach ($time in 1..$Times) { Test-RunEndedMeanwhile -Game $fakeGame -Kind $Kind -NoResult:$NoResult }
  return ('{0} · {1}초{2}' -f ($answers -join ' '), (Get-WorldSeconds), $(if ($Reads) { " · 읽음 $(Get-ReadTotal)" }))
}
$turnTo = { param([string]$Screen) Add-WorldEvent -At 0.3 -Do ([scriptblock]::Create("`$script:screenName = '$Screen'")) }   # 두 표본 사이(0.3초)에 화면이 바뀜
Check-Equal '두 표본: 기다린 뒤 클리어 화면이 0.7초 이어짐 → 끝남' (Invoke-EndedCase) 'True · 0.7초'
Check-Equal '두 표본: 누른 적이 없으면 화면을 읽지도 않음' (Invoke-EndedCase -Base -1 -Reads) 'False · 0초 · 읽음 0'
Check-Equal '두 표본: 누른 뒤 기다린 적이 없으면 화면을 읽지도 않음 (지금과 같음)' (Invoke-EndedCase -Waited 0 -Reads) 'False · 0초 · 읽음 0'
Check-Equal '두 표본: 첫 표본이 아니면 거기서 끝' (Invoke-EndedCase -Screen 'loading') 'False · 0초'
foreach ($row in @(@('dungeon', 'result'), @('hunting', 'huntResult'))) {
  # 8월 뒤 가장 빨랐던 판이 70초라, 누른 뒤 기다린 시간이 1분이 안 되면 앞 판의 결과 화면으로 봅니다. '파티 찾기' 는 매칭만 몇 분이 걸려 시간으로 못 가르므로 부른 쪽이 늘 뺍니다.
  # 경계는 숫자로 적습니다 - 워커의 값($minRunDurationMs)을 바꾸면 이 행이 떨어져, 가장 빠른 판을 다시 재게
  Check-Equal "두 표본($($row[0])): 결과 화면은 1분을 채워 기다렸을 때만 (59.999초 · 60초 · 10분이어도 '파티 찾기' 는 안 받음)" `
    ((59999, 60000 | ForEach-Object { Invoke-EndedCase -Kind $row[0] -Screen $row[1] -Waited $_ }) + (Invoke-EndedCase -Kind $row[0] -Screen $row[1] -Waited 600000 -NoResult) -join ' / ') 'False · 0초 / True · 0.7초 / False · 0초'
  Check-Equal "두 표본($($row[0])): 클리어 화면 · 전리품 화면은 앞 판의 것일 수 없어 잠깐 기다렸어도" ("$(Invoke-EndedCase -Kind $row[0] -Waited 1) / $(Invoke-EndedCase -Kind $row[0] -Screen 'loot' -Waited 1)") 'True · 0.7초 / True · 0.7초'
}
foreach ($kind in 'dungeon', 'hunting', 'abyss') {
  Check-Equal "두 표본($kind): 첫 표본만 클리어 화면이고 곧 로딩 → 아님" (Invoke-EndedCase -Kind $kind -Moments @{ HUD1 = { . $turnTo 'loading' } }) 'False · 0.7초'
}
Check-Equal '두 표본: 네트워크 창이 떠 있으면 닫고 이번에는 아님' (Invoke-EndedCase -Screen 'network') 'False · 3초'
Check-Equal '두 표본: 두 표본 사이에 네트워크 창이 뜸 → 닫고 이번에는 아님' (Invoke-EndedCase -Moments @{ HUD1 = { . $turnTo 'network' } }) 'False · 3.7초'
Check-Equal '두 표본: 사냥터도 네트워크 창부터 봄' (Invoke-EndedCase -Kind 'hunting' -Screen 'network') 'False · 3초'
Check-Equal '두 표본: 어비스는 네트워크 창을 따로 안 봄 (그 단추를 안 읽음 - 부르는 고리의 스윕이 닫음)' ('{0} · {1}' -f (Invoke-EndedCase -Kind 'abyss' -Screen 'network'), [int]$script:readCounts['네트워크']) 'False · 0초 · 0'
Check-Equal '두 표본: 첫 표본을 읽다 가려졌으면 이번에는 안 정함 → 다음에 정함' (Invoke-EndedCase -Times 2 -Moments @{ HUD1 = { Add-Cover 5.1 'clear' } }) 'False True · 7.05초'
Check-Equal '두 표본: 둘째 표본을 읽다 가려졌으면 이번에는 안 정함 → 다음에 정함' (Invoke-EndedCase -Times 2 -Moments @{ 하단2 = { Add-Cover 5.1 'clear' } }) 'False True · 7.75초'
Check-Equal '두 표본: 읽다 화면이 끊겼으면 안 정함' (Invoke-EndedCase -Screen 'loot' -Moments @{ 하단1 = 'lost' }) 'False · 0초'
Reset-World -IdleSeconds 10 -Front; Set-Reads 'clear'; $script:entryWaitBaseMs = 5000; $script:userYieldTotalMs = 65000; $script:screenCaptureFailing = $true
Check-Equal '두 표본: 화면이 안 찍히는 중이면 안 정함' (Test-RunEndedMeanwhile -Game $fakeGame -Kind 'dungeon') 'False'
$script:screenCaptureFailing = $false
foreach ($row in @(@(-1, 9000, 'False'), @(5000, 5000, 'False'), @(5000, 5001, 'True'), @(0, 9000, 'True'))) {
  $script:entryWaitBaseMs = [double]$row[0]; $script:userYieldTotalMs = [double]$row[1]
  Check-Equal "누른 뒤 기다렸나: 누른 때 $($row[0]) · 지금 $($row[1])" (Test-WaitedSinceEntryPress) $row[2]
}

# ── 3. 사냥 임무 글 ('소탕' · '정찰') ─────────────────────────────────────────
# 필드 추적기의 추천 탭에도 '소탕' 이 있습니다 ('수요일 던전 소탕 · 요일 던전으로 이동' - 저장 그림 515장). 그 글을 사냥 임무로 보면 필드를 사냥터 안으로 보고 필드에서 클리어를 기다립니다
foreach ($row in @(
    @('추천十퀘스트수요일던전소탕요일던전으로이동', 'False', '필드의 추천 탭'),
    @('추천十퀘스트수요일던전소탕요일던', 'False', '필드의 추천 탭 - 뒤가 잘림'),
    @('추천十퀘스트수요일던전소당요일던전으로이동정찰', 'False', "필드의 추천 탭 - '소탕' 이 깨지고 다른 글에 '정찰'"),
    @('뮈스트十수거인의무덤사냥IV•거인의무덤몬스터소탕32/45', 'True', '사냥 임무 - 소탕'),
    @('뮈스트十수거인의무덤사냥IV5구역정찰지점미동', 'True', '사냥 임무 - 정찰'),
    @('[주간목표]모험가길드의정기의뢰', 'False', '필드의 주간 목표'),
    @('', 'False', '빈 글'))) {
  Check-Equal "사냥 임무 글: $($row[2])" (Test-HtMissionQuestText -Text $row[0]) $row[1]
}

# ── 4. 입장 단추를 누르기 앞부터 입장 뒤의 키까지 ──────────────────────────────
# 일곱 길의 문장을 워커에서 그대로 잘라 이어 돌립니다. 입장 뒤의 키는 보낸 수만 셉니다 (키 함수 자체는 test_cover_read_entry 의 R18)
function ConvertTo-RunBlock {
  # exit 4 만 '멈춤4' 로 적고 돌아갑니다. 다른 exit 가 남아 있으면 시험 프로세스가 끝나 버리므로 돌리기 전에 막습니다
  param([string]$Text)
  $block = [scriptblock]::Create(($Text -replace '(?m)^(\s*)exit 4[ \t\r]*$', "`$1`$script:exitCode = '멈춤4'; return" -replace '\{ exit 4 \}', "{ `$script:exitCode = '멈춤4'; return }"))
  $left = @($block.Ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count
  if ($left -gt 0) { Write-Host "FAIL 잘라 낸 구간에 exit 4 가 아닌 멈춤이 ${left}곳 있습니다"; exit 1 }
  return $block
}
function Get-StatementText {
  # 한 블록의 From 번째 문장부터 To 번째 문장까지를 원문 그대로
  param([object[]]$Statements, [int]$From, [int]$To)
  $start = $Statements[$From].Extent.StartOffset
  return $workerAst.Extent.Text.Substring($start - $workerAst.Extent.StartOffset, $Statements[$To].Extent.EndOffset - $start)
}
function Find-OneStatement {
  # 조건에 맞는 문장이 딱 하나일 때 그 문장과 그것이 든 블록의 문장들 · 자리를 돌려줌
  param([string]$Name, [scriptblock]$Match)
  $found = @($workerAst.FindAll($Match, $true))
  if ($found.Count -ne 1) { Write-Host "FAIL 자르기: $Name - 문장 $($found.Count)곳"; exit 1 }
  $statements = @($found[0].Parent.Statements)
  return @{ Statements = $statements; At = $statements.IndexOf($found[0]) }
}
function Find-IfStatement {
  param([string]$Name, [string]$Condition, [string]$Inside)
  return (Find-OneStatement $Name { param($node) $node -is [System.Management.Automation.Language.IfStatementAst] -and $node.Clauses[0].Item1.Extent.Text -ceq $Condition -and $node.Extent.Text.Contains($Inside) })
}
function Find-LineStatement {
  param([string]$Name, [string]$Line)
  return (Find-OneStatement $Name { param($node) ($node -is [System.Management.Automation.Language.PipelineAst] -or $node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Extent.EndOffset - $node.Extent.StartOffset) -eq $Line.Length -and $node.Extent.Text -ceq $Line })
}
$dungeonCut = Find-IfStatement '던전 입장' "`$ndMatching -eq '우연한 만남'" '$enterTry'
$huntCut = Find-IfStatement '사냥터 입장' "`$htMatching -eq '파티찾기'" '$enterTry'
$partyCut = Find-IfStatement '어비스 함께하기 입장' "`$abyssMatching -eq '파티장'" 'Invoke-AbyssPartyLeaderEntry'
$soloCut = Find-LineStatement '어비스 혼자하기 입장' "Write-RunLog '[어비스] 입장하기 클릭'"
$recordCut = Find-IfStatement '어비스 입장 기록과 키' "`$script:handoff.JournalState -ne 'corrupt'" 'Invoke-AfterEntryKeys'
$soloAt = $soloCut.Statements[$soloCut.At].Extent.StartOffset
$recordFrom = @(0..($recordCut.Statements.Count - 1) | Where-Object { $recordCut.Statements[$_].Extent.StartOffset -lt $soloAt -and $recordCut.Statements[$_].Extent.EndOffset -gt $soloAt })[0] + 1   # 입장 문장이 든 큰 문장의 다음부터
$abyssTail = Get-StatementText $recordCut.Statements $recordFrom $recordCut.At
Check-Equal '자르기: 잘라 낸 구간의 끝은 입장 뒤의 키' (@(
    (Get-StatementText $dungeonCut.Statements $dungeonCut.At ($dungeonCut.Statements.Count - 1)), (Get-StatementText $huntCut.Statements $huntCut.At ($huntCut.Statements.Count - 1)), $abyssTail |
      ForEach-Object { [regex]::Matches($_, 'Invoke-AfterEntryKeys -Game').Count }) -join ' ') '1 1 1'
$dungeonBlock = ConvertTo-RunBlock (Get-StatementText $dungeonCut.Statements $dungeonCut.At ($dungeonCut.Statements.Count - 1))
$huntBlock = ConvertTo-RunBlock (Get-StatementText $huntCut.Statements $huntCut.At ($huntCut.Statements.Count - 1))
$partyBlock = ConvertTo-RunBlock ((Get-StatementText $partyCut.Statements $partyCut.At ($partyCut.Statements.Count - 1)) + "`n" + $abyssTail)
$soloBlock = ConvertTo-RunBlock ((Get-StatementText $soloCut.Statements $soloCut.At ($soloCut.Statements.Count - 1)) + "`n" + $abyssTail)
$entryRoutes = [ordered]@{
  '던전 우연한 만남' = @{ Kind = 'dungeon'; Block = $dungeonBlock; Matching = '우연한 만남' }
  '던전 파티 찾기' = @{ Kind = 'dungeon'; Block = $dungeonBlock; Matching = '파티찾기' }
  '사냥터 입장하기' = @{ Kind = 'hunting'; Block = $huntBlock; Matching = '바로 입장' }
  '사냥터 파티 찾기' = @{ Kind = 'hunting'; Block = $huntBlock; Matching = '파티찾기' }
  '어비스 혼자하기' = @{ Kind = 'abyss'; Block = $soloBlock; Matching = '' }
  '어비스 우연한 만남' = @{ Kind = 'abyss'; Block = $partyBlock; Matching = '우연한 만남' }
  '어비스 파티 찾기' = @{ Kind = 'abyss'; Block = $partyBlock; Matching = '파티찾기' }
  '어비스 파티장' = @{ Kind = 'abyss'; Block = $partyBlock; Matching = '파티장' }
}
function Invoke-EntryCase {
  # AfterPress 첫 누르기 바로 뒤에 일어날 일 (그때 화면은 로딩으로 바뀌어 있음) · Scene 시작할 때 정해 둘 일 · Leader 파티장 첫 입장 함수가 할 일
  # AfterSecond 둘째 누르기 바로 뒤에 일어날 일 · Miss 첫 누르기가 커서를 확인하지 못해 안 눌림 (화면은 그대로이고 AfterPress 는 일어남)
  # 앞 판이 남긴 값(판이 끝났다는 표시 참 · 누른 때의 장부 1)에서 시작합니다 - 누르기 앞에서 비우지 않으면 아래 행들이 어긋납니다
  # 값 = 결과 · 눌린 수 · 걸린 초 · 보낸 키 묶음 · 적은 줄 (· 어비스는 입장 기록 수)
  param([string]$Route, [scriptblock]$AfterPress = { }, [scriptblock]$Scene = { }, [scriptblock]$Leader = { }, [scriptblock]$AfterSecond = { }, [switch]$Miss)
  function Find-DgChanceTogglePoint { param($Game) return @{ X = 1; Y = 1 } }
  function Get-ChanceToggleState { param($Game, $Point) if ($entryRoutes[$Route].Matching -eq '우연한 만남') { return 'on' }; return 'off' }
  function Test-DgPartyFindButtonVisible { param($Game) return ((Read-World '파티 찾기 단추') -eq 'options') }
  function Test-DetailScreen { param($Game) return ((Read-World '상세') -eq 'options') }
  function Get-AbyssPartyButtonKind { param($Game, $First, $Site) if ((Read-World '함께하기 단추') -eq 'options') { return 'enter' }; return '' }
  function Get-AbyssOtherDetailName { param($Game) return '' }
  function Read-AbyssChanceToggle { param($Game, $Retries, [switch]$ConfirmTarget, $StopReason) return @{ Point = @{ X = 1; Y = 1 }; State = 'on' } }
  function Invoke-AbyssChanceToggleOff { param($Game, $Purpose) }
  function Invoke-AbyssPartyLeaderEntry { param($Game) . $Leader }
  function Add-AbyssJournalEnteredEntry { param([bool]$CleanupOnly) $script:entryRecords++; return 'changed' }
  function Invoke-AfterEntryKeys { param($Game, $LogPrefix, $KeyContract, $SeenWaitMs = -1) $script:keyGroups++; if ($SeenWaitMs -ne -1) { $script:keyGroups += 100 }; if ($null -ne $KeyContract) { return 'ok' } }   # 던전 안에서 시작한 판이 아니면 넘기는 값은 -1
  function Click-GamePoint {
    param($Game, $ReferenceX, $ReferenceY)
    $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''
    if ((Test-GameCovered -Game $Game) -or (Test-UserRecentlyActive)) { $script:lastClickSkipReason = 'user-active'; return }
    if ($script:missNext) { $script:missNext = $false; $script:lastClickSkipReason = 'cursor-not-ready'; . $AfterPress; return }
    $script:lastClickPerformed = $true
    [HoneyNogiInput]::LastInput = [HoneyNogiInput]::Now; Register-SelfInput
    $script:presses++
    if ($script:presses -eq 1) { $script:screenName = 'loading'; . $AfterPress }
    if ($script:presses -eq 2) { . $AfterSecond }
  }
  function Click-ScreenPoint { param($X, $Y) if ($script:screenName -eq 'partyPopup') { Click-GamePoint -Game $fakeGame -ReferenceX 1 -ReferenceY 1 } else { $script:lastClickPerformed = $true } }   # 동료 창의 입장 단추 / 확인 창의 '일주일 동안 보지 않기' 체크
  $script:entryKind = $entryRoutes[$Route].Kind
  Reset-World -IdleSeconds 10 -Front
  Set-Reads 'options'
  $script:behindNetwork = 'clear'
  $script:exitCode = '이어감'; $script:presses = 0; $script:keyGroups = 0; $script:entryRecords = 0; $script:missNext = [bool]$Miss
  $script:runEndedBeforeEntry = $true; $script:entryWaitBaseMs = [double]1
  $script:reconnectWaitMs = [double]0; $script:reconnectDialogSince = $null; $script:reconnectDialogMs = [double]0; $script:cycleResultSeen = $false
  $script:handoff = @{ JournalState = 'ok'; Nonce = ''; AfterEntry = @{ Index = 0; Keys = $null } }; $script:customCleanupOnly = $false
  $script:contentTag = $(if ($script:entryKind -eq 'dungeon') { '[던전]' } elseif ($script:entryKind -eq 'hunting') { '[사냥터]' } else { '[어비스]' })
  $Game = $fakeGame
  $startInsideDetected = $false; $startSeenWaitMs = [double]1
  $ndMatching = $entryRoutes[$Route].Matching; $htMatching = $ndMatching; $abyssMatching = $ndMatching
  $ptDgEnterFinal = @(1100, 655); $ptDgPartyFind = @(800, 655); $ptDgConfirmEnter = @(1, 1); $ptPartyEnter = @(1, 1); $ptPartyFind = @(1, 1); $ptEnter = @(1, 1)
  $timeoutEntry = 10; $timeoutPartyMatch = 15; $refocusEverySeconds = 0   # 한도는 둘을 다르게 두어 어느 쪽을 쓰는지 보이게 함
  $autoRetryCleared = $true; $ndUseCoin = $false; $htUseCoin = $false; $effectiveCoin = $false; $effectiveLoot = $false; $htLootFallback = $false
  . $Scene
  try { $output = @(. $entryRoutes[$Route].Block) } catch { $script:exitCode = '던짐(' + ($_.Exception.Message -replace ' 대기 시간이 초과됐습니다\.$', '') + ')' }
  $lines = @(foreach ($line in $script:worldLogs) { if ($line.Contains('입장 완료 감지')) { '입장 줄' } elseif ($line.Contains('판이 끝나 있습니다')) { '끝남 줄' } })
  return ('{0} · 눌림 {1} · {2}초 · 키 {3} · {4}{5}{6}' -f $script:exitCode, $script:presses, (Get-WorldSeconds), $script:keyGroups, $(if ($lines) { $lines -join '+' } else { '줄 없음' }),
    $(if ($script:entryKind -eq 'abyss') { " · 기록 $($script:entryRecords)" }), $(if (@($output | Where-Object { $null -ne $_ }).Count) { " · 새어 나온 값 [$($output -join ',')]" }))
}
$later = { param([double]$Seconds, [string]$Screen) Add-WorldEvent -At ((Get-WorldSeconds) + $Seconds) -Do ([scriptblock]::Create("`$script:screenName = '$Screen'")) }
$goesIn = { . $later 3 'inside' }                                                                # 3초 로딩 뒤 던전 안
$fightBehind = { Open-UserWindow 'plain100:chrome'; . $later 3 'inside' }                          # 누른 바로 뒤 저절로 뜬 창이 덮음 · 손을 뗀 지 60초에 올림
$endBehind = { Open-UserWindow 'plain100:chrome'; . $later 30 'clear' }                            # 〃 · 그 뒤에서 판이 끝남
$endThenUserBack = { . $endBehind; Add-WorldEvent -At ((Get-WorldSeconds) + 40) -Touch -Do { Set-GameFront } }   # 〃 · 40초 뒤 사용자가 게임을 눌러 돌아옴
$endThenUserBackLate = { . $endBehind; Add-WorldEvent -At ((Get-WorldSeconds) + 30) -Touch; Add-WorldEvent -At ((Get-WorldSeconds) + 70) -Touch -Do { Set-GameFront } }   # 〃 · 30초에 덮은 창을 만지고(그래서 60초에 안 올림) 70초 뒤 게임을 눌러 돌아옴
$coverWhileWaiting = { Add-WorldEvent -At ((Get-WorldSeconds) + 4) -Do { Open-UserWindow 'plain100:chrome' }; . $later 34 'clear' }   # 입장을 기다리는 중에 덮임
$clearAtOnce = { $script:screenName = 'clear' }
$userPlays = { $script:world.BeforeFocus = @({ Send-UserTouch; Open-UserWindow 'plain100:chrome'; $script:screenName = 'clear' }) }   # 누르기 바로 앞에 사용자가 창을 띄움 · 그사이 화면은 (사용자가 한 판의) 클리어 화면
# 시각을 세는 법: 누르기 앞의 올리기 0.51 → 누름. 던전 · 사냥터는 1.2초 뒤 확인 팝업부터 읽고 1초 쉰 뒤 0.4초마다 봄. 어비스는 누른 바로 뒤부터 읽음(혼자하기만 1초 쉼).
#   덮이면 1초마다 보다가 손을 뗀 지 60초를 넘긴 때 올림(0.51) + 0.65 + 다시 찍기 0.35. 끝남은 두 표본이라 0.7초를 더 씀.
#   사용자가 게임을 눌러 걷으면 본 뒤 0.35초부터 0.5초마다 보다가 그 손이 멈춘 뒤(누른 지 2.5초)에 커서를 치우고 다시 찍음 (던전: 40.51 누름 → 40.71 봄 → 41.06 ~ 43.06 → 끝남 43.76)
foreach ($row in @(
    # 길 · 보통 입장 · 덮임 → 싸우는 중 · 덮임 → 판이 끝남 · 기다리는 중에 덮임 → 판이 끝남 · 사용자가 걷음 → 판이 끝나 있음 · 안 덮였는데 클리어 화면 · 누르기 앞에서 사용자가 한 판
    @('던전 우연한 만남', 3.51, 53.22, 53.92, 52.92, 43.76, '던짐(던전 입장 완료 화면) · 눌림 1 · 12.71초', '멈춤4 · 눌림 0 · 77.16초'),
    @('던전 파티 찾기', 3.51, 53.22, 53.92, 52.92, 44.76, '던짐(파티 매칭 완료 후 던전 입장) · 눌림 1 · 17.91초', '던짐(파티 매칭 완료 후 던전 입장) · 눌림 0 · 79.06초'),
    @('사냥터 입장하기', 3.51, 53.22, 53.92, 52.92, 43.76, '던짐(사냥터 입장 완료) · 눌림 1 · 12.71초', '멈춤4 · 눌림 0 · 77.16초'),
    @('사냥터 파티 찾기', 3.51, 53.22, 53.92, 52.92, 44.76, '던짐(사냥터 입장 완료) · 눌림 1 · 17.91초', '던짐(사냥터 입장 완료) · 눌림 0 · 78.56초'),
    @('어비스 혼자하기', 3.51, 53.02, 53.72, 52.92, 45.06, '던짐(던전 입장 완료 화면) · 눌림 1 · 11.51초', '던짐(던전 입장 완료 화면) · 눌림 0 · 72.16초'),
    @('어비스 우연한 만남', 3.71, 52.42, 53.12, 52.72, 44.46, '던짐(파티 매칭 완료 후 던전 입장) · 눌림 1 · 15.71초', '던짐(파티 매칭 완료 후 던전 입장) · 눌림 0 · 76.36초'),
    @('어비스 파티 찾기', 3.71, 52.02, 52.72, 52.72, 44.06, '던짐(파티 매칭 완료 후 던전 입장) · 눌림 1 · 15.71초', '던짐(파티 매칭 완료 후 던전 입장) · 눌림 0 · 76.36초'))) {
  $route = $row[0]
  $record = $(if ($route -like '어비스*') { ' · 기록 1' }); $noRecord = $(if ($route -like '어비스*') { ' · 기록 0' })
  Check-Equal "${route}: 보통 입장 (앞 판이 남긴 표시가 있어도)" (Invoke-EntryCase $route $goesIn) "이어감 · 눌림 1 · $($row[1])초 · 키 1 · 입장 줄$record"
  Check-Equal "${route}: 덮였다 걷혔는데 아직 싸우는 중 → 지금과 같음" (Invoke-EntryCase $route $fightBehind) "이어감 · 눌림 1 · $($row[2])초 · 키 1 · 입장 줄$record"
  Check-Equal "${route}: 덮인 사이 판이 끝남 → 키 없이 클리어 화면부터" (Invoke-EntryCase $route $endBehind) "이어감 · 눌림 1 · $($row[3])초 · 키 0 · 끝남 줄$record"
  Check-Equal "${route}: 입장을 기다리는 중에 덮이고 그사이 판이 끝남" (Invoke-EntryCase $route $coverWhileWaiting) "이어감 · 눌림 1 · $($row[4])초 · 키 0 · 끝남 줄$record"
  Check-Equal "${route}: 판이 끝난 뒤 사용자가 게임을 눌러 돌아옴" (Invoke-EntryCase $route $endThenUserBack) "이어감 · 눌림 1 · $($row[5])초 · 키 0 · 끝남 줄$record"
  Check-Equal "${route}: 덮인 적이 없으면 클리어 화면이 보여도 지금과 같음" (Invoke-EntryCase $route $clearAtOnce) "$($row[6]) · 키 0 · 줄 없음$noRecord"
  Check-Equal "${route}: 우리가 누르기 앞에서 기다린 사이 끝난 판은 우리 판이 아님 → 지금과 같음" (Invoke-EntryCase $route -Scene $userPlays) "$($row[7]) · 키 0 · 줄 없음$noRecord"
}
# '서버 접속 종료' 창: 누른 지 2초에 떠서 132초에 없어집니다. 스윕과 기다리기가 원문이라 입장 문장에서 -WaitReconnect 가 빠지면 여기서 어긋납니다 (10 · 15초 한도에서 던짐)
#   함께하기는 2.51 에 창을 보고 그 밖은 2.71 에 봄 → 1초마다 보다가 이어서 두 번 안 보인 130 · 131초 뒤에 돌아와 같은 회전에 새 화면을 읽음. 끝남은 두 표본이라 0.7초를 더 씀
$reconnectThen = { param([string]$After) . $later 2 'reconnect'; . $later 132 $After }
foreach ($route in @($entryRoutes.Keys | Where-Object { $_ -ne '어비스 파티장' })) {
  $seenAt = $(if ($route -in '어비스 우연한 만남', '어비스 파티 찾기') { 2.51 } else { 2.71 })
  $record = $(if ($route -like '어비스*') { ' · 기록 1' }); $noRecord = $(if ($route -like '어비스*') { ' · 기록 0' })
  Check-Equal "${route}: '서버 접속 종료' 창이 없어졌고 아직 싸우는 중 → 들어간 것을 알아보고 키" (Invoke-EntryCase $route { . $reconnectThen 'inside' }) "이어감 · 눌림 1 · $($seenAt + 131)초 · 키 1 · 입장 줄$record"
  Check-Equal "${route}: 〃 창이 없어졌는데 판이 끝나 있음 → 키 없이 클리어 화면부터" (Invoke-EntryCase $route { . $reconnectThen 'clear' }) "이어감 · 눌림 1 · $($seenAt + 131.7)초 · 키 0 · 끝남 줄$record"
  Check-Equal "${route}: 〃 창이 그대로 → 10분 뒤 멈춤" (Invoke-EntryCase $route { . $later 2 'reconnect' }) "던짐(멈춤 4) · 눌림 1 · $($seenAt + 600)초 · 키 0 · 줄 없음$noRecord"
}
foreach ($route in '던전 우연한 만남', '사냥터 입장하기') {
  Check-Equal "${route}: 〃 사람이 창을 닫고 결과 화면까지 넘김 → 1분 넘게 못 본 판이라 결과 화면도 끝난 것으로 봄" (Invoke-EntryCase $route { . $reconnectThen $(if ($script:entryKind -eq 'hunting') { 'huntResult' } else { 'result' }) }) '이어감 · 눌림 1 · 134.41초 · 키 0 · 끝남 줄'
}
Check-Equal '어비스 파티장: 첫 입장 함수가 입장을 봄 → 기록 · 키' (Invoke-EntryCase '어비스 파티장' -Leader { $script:runEndedBeforeEntry = $false }) '이어감 · 눌림 0 · 0초 · 키 1 · 입장 줄 · 기록 1'
Check-Equal '어비스 파티장: 첫 입장 함수가 판이 끝난 것을 봄 → 기록만 하고 키 없이 클리어 화면부터' (Invoke-EntryCase '어비스 파티장' -Leader { $script:runEndedBeforeEntry = $true }) '이어감 · 눌림 0 · 0초 · 키 0 · 끝남 줄 · 기록 1'
Check-Equal "어비스 우연한 만남: 누르기 앞에 동료 창이 이미 떠 있어 그 창의 '우연한 만남으로 입장' 만 누름 · 덮인 사이 판이 끝남 → 키 없이 클리어 화면부터" `
  (Invoke-EntryCase '어비스 우연한 만남' $endBehind -Scene { $script:screenName = 'partyPopup' }) '이어감 · 눌림 1 · 53.12초 · 키 0 · 끝남 줄 · 기록 1'
foreach ($route in '던전 우연한 만남', '사냥터 입장하기') {
  # 첫 누르기 뒤 1.2 + 2초 동안 옵션 화면이 그대로라 두 번째로 누르려는 때(3.71초)
  Check-Equal "${route}: 첫 누르기가 안 먹고, 두 번째로 누르기 앞에서 기다린 사이 끝난 판도 우리 판이 아님 (시도마다 비움)" `
    (Invoke-EntryCase $route { $script:screenName = 'options'; . $userPlays }) '멈춤4 · 눌림 1 · 80.87초 · 키 0 · 줄 없음'
  Check-Equal "${route}: 커서를 확인하지 못해 안 눌린 채 확인으로 내려갔고, 거기서 기다린 사이 끝난 판도 우리 판이 아님" (Invoke-EntryCase $route $endThenUserBack -Miss) '멈춤4 · 눌림 0 · 59.06초 · 키 0 · 줄 없음'
}
$screenTexts['confirm'] = @{ '확인 팝업' = '일주일 동안 보지 않기'; '제목' = '<룬다 1층 1구역'; '입장 단추' = 'Space 입장하기' }   # 옵션 화면 위에 뜨는 '던전에 입장하시겠습니까?' 창
$confirmCovered = { $script:screenName = 'confirm'; Open-UserWindow 'plain100:chrome'; Add-WorldEvent -At ((Get-WorldSeconds) + 30) -Touch }   # 확인 창이 뜬 채 덮임 · 30초에 덮은 창을 만져 90.71초에 올림 → 92.22초에 확인 창을 읽음
Check-Equal "던전 우연한 만남: 확인 창의 '입장하기' 를 누르기 앞에서 1분 넘게 기다렸어도 그 뒤로 안 기다렸으면 지금과 같음 (보이는 것은 앞 판의 결과 화면)" `
  (Invoke-EntryCase '던전 우연한 만남' $confirmCovered -AfterSecond { $script:screenName = 'result' }) '던짐(던전 입장 완료 화면) · 눌림 2 · 105.84초 · 키 0 · 줄 없음'
# 첫 누르기로 확인 창만 떴으면 아직 들어간 것이 아닙니다. 그 창을 누르기 앞에서 1분 넘게 기다린 사이 사용자가 창과 옵션 화면을 닫으면 그 밑의 앞 판 결과 화면이 보이는데,
# 첫 누르기를 누른 때로 두면 그 화면을 새 판의 끝으로 셉니다 (2026-12-27 점검). 창의 '입장하기' 가 눌리면 그때부터 다시 셉니다
$closedBehind = {   # 지금 다른 창이 덮음 · 30초에 그 창을 만짐(그래서 60초에 안 올림) · 69.9초에 사용자가 게임을 눌러 돌아와 두 화면을 닫음 → 앞 판의 결과 화면
  Open-UserWindow 'plain100:chrome'
  Add-WorldEvent -At ((Get-WorldSeconds) + 30) -Touch
  Add-WorldEvent -At ((Get-WorldSeconds) + 69.9) -Touch -Do { Set-GameFront; $script:screenName = $(if ($script:entryKind -eq 'dungeon') { 'result' } else { 'huntResult' }) }
}
# 시각: 0.51 누름 → 1.71 확인 창을 읽음 → 2.22 체크 → 2.82 '입장하기' 를 누르려는데 2.51 에 덮여 있음 → 72.41 에 걷힘 → 그 손이 멈춘 75.82 부터 15초 보고(2초마다) 멈춤
#   창의 '입장하기' 를 커서 미확인으로 못 누른 때: 3.33 에 덮임 → 73.23 에 걷힘 → 커서를 치운 76.18 부터 〃. 눌린 때: 3.33 누름 → 4.33 부터 가려진 채 → 50.33 올림 → 51.84 → 1초 → 0.7초
$confirmAtTwo = { $script:screenName = 'confirm'; Add-WorldEvent -At ((Get-WorldSeconds) + 2) -Do $closedBehind }
$confirmMissed = { if ($script:screenName -ne 'confirm') { $script:screenName = 'confirm'; $script:missNext = $true } else { . $closedBehind } }   # 첫 누르기 뒤 한 번 · 안 눌린 둘째 누르기 뒤 한 번 불림
foreach ($route in '던전 우연한 만남', '사냥터 입장하기') {
  Check-Equal "${route}: 확인 창을 누르기 앞에서 1분 넘게 기다린 사이 사용자가 창과 옵션 화면을 닫음 → 앞 판의 결과 화면을 세지 않고 지금처럼 멈춤" `
    (Invoke-EntryCase $route $confirmAtTwo) '멈춤4 · 눌림 1 · 91.82초 · 키 0 · 줄 없음'
  Check-Equal "${route}: 〃 그 창의 '입장하기' 를 커서를 확인하지 못해 못 누른 뒤에 기다린 때도" `
    (Invoke-EntryCase $route $confirmMissed) '멈춤4 · 눌림 1 · 92.18초 · 키 0 · 줄 없음'
  Check-Equal "${route}: 〃 사용자가 그 창의 '입장하기' 를 손으로 눌러 한 판은 우리 판이 아님 → 클리어 화면이어도 지금처럼 멈춤" `
    (Invoke-EntryCase $route { . $confirmAtTwo; . $later 72 'clear' }) '멈춤4 · 눌림 1 · 91.82초 · 키 0 · 줄 없음'
  Check-Equal "${route}: 확인 창의 '입장하기' 를 누른 뒤 덮인 사이 판이 끝남 → 키 없이 클리어 화면부터 (창을 누른 때를 다시 적음)" `
    (Invoke-EntryCase $route { $script:screenName = 'confirm' } -AfterSecond { $script:screenName = 'loading'; . $endBehind }) '이어감 · 눌림 2 · 53.54초 · 키 0 · 끝남 줄'
}
function Invoke-PressCase {
  # 어비스 입장이 쓰는 클릭 확인 함수(Invoke-ClickUntil)가 누른 자리(1 원래 단추 · 2 예비 자리)와 적은 때
  param([bool]$SourceSeen)
  function Click-GamePoint { param($Game, $ReferenceX, $ReferenceY) $script:lastClickPerformed = $true; $script:pressedAt += $ReferenceX }
  Reset-World -IdleSeconds 10 -Front
  $script:entryWaitBaseMs = [double]-1; $script:pressedAt = @()
  Invoke-ClickUntil -Game $fakeGame -Point @(1, 1) -Condition { $script:pressedAt.Count -gt 0 } -SourceCondition { $SourceSeen } -Description '시험' -FallbackPoint @(2, 2) -FallbackCondition { $true }
  return ('누른 자리 {0} · 적은 때 {1}' -f ($script:pressedAt -join ','), $script:entryWaitBaseMs)
}
Check-Equal '클릭 확인: 원래 단추를 누른 때를 적음' (Invoke-PressCase $true) '누른 자리 1 · 적은 때 5000'
Check-Equal '클릭 확인: 단추가 입력기 창에 가려 예비 자리를 누른 때도 적음' (Invoke-PressCase $false) '누른 자리 2 · 적은 때 5000'
foreach ($row in @(@('던전 우연한 만남', 'result'), @('사냥터 입장하기', 'huntResult'))) {
  Check-Equal "$($row[0]): 사용자가 클리어 화면까지 눌러 결과 화면이 됨" (Invoke-EntryCase $row[0] { . $endThenUserBackLate; . $later 70.1 $row[1] }) '이어감 · 눌림 1 · 73.76초 · 키 0 · 끝남 줄'
  Check-Equal "$($row[0]): 누른 지 1분이 안 됐는데 결과 화면 = 앞 판의 것 (옵션 화면이 닫히면 다시 보임) → 지금처럼 멈춤" (Invoke-EntryCase $row[0] { . $endThenUserBack; . $later 40.1 $row[1] }) '멈춤4 · 눌림 1 · 59.06초 · 키 0 · 줄 없음'
  # 4.51 에 덮임 → 4.71 부터 기다림 → 70.51 에 걷힘 → 70.71 에 봄 → 그 손이 멈춘 73.06 에 다시 찍음 → 0.7초. 앞의 두 행은 누르기 고리의 양보 뒤 판정이 정하고, 이 행은 입장 대기가 정함
  Check-Equal "$($row[0]): 옵션 화면을 벗어나 입장을 기다리는 중에 1분 넘게 덮이고, 사용자가 클리어 화면까지 눌러 결과 화면이 됨" `
    (Invoke-EntryCase $row[0] { Add-WorldEvent -At ((Get-WorldSeconds) + 4) -Do { Open-UserWindow 'plain100:chrome' }; Add-WorldEvent -At ((Get-WorldSeconds) + 30) -Touch; Add-WorldEvent -At ((Get-WorldSeconds) + 70) -Touch -Do { Set-GameFront }; . $later 70.1 $row[1] }) `
    '이어감 · 눌림 1 · 73.76초 · 키 0 · 끝남 줄'
}
foreach ($row in @(@('던전 우연한 만남', 43.76), @('사냥터 입장하기', 43.76), @('던전 파티 찾기', 44.76), @('사냥터 파티 찾기', 44.76))) {
  Check-Equal "$($row[0]): 사용자가 클리어 화면을 눌러 전리품 화면이 됨" (Invoke-EntryCase $row[0] { . $endThenUserBack; . $later 40.1 'loot' }) "이어감 · 눌림 1 · $($row[1])초 · 키 0 · 끝남 줄"
}
$oldResultBelow = {
  # 누르면 첫 화면이 닫히고 그 밑에 있던 앞 판의 결과 화면이 보임 · 3.2초에 다른 창이 덮고(33초에 그 창을 만짐) 68.3초에 걷힘 · 72초에 정말 들어감 (3.91 ~ 68.91 기다림 → 69.26 에 다시 찍음 → 0.4초마다)
  $script:screenName = $(if ($script:entryKind -eq 'dungeon') { 'result' } else { 'huntResult' })
  Add-WorldEvent -At ((Get-WorldSeconds) + 3.2) -Do { Open-UserWindow 'plain100:chrome' }
  Add-WorldEvent -At ((Get-WorldSeconds) + 33) -Touch
  Add-WorldEvent -At ((Get-WorldSeconds) + 68.3) -Do { Close-Covers }
  . $later 72 'inside'
}
foreach ($route in '던전 파티 찾기', '사냥터 파티 찾기') {
  Check-Equal "${route}: 매칭을 기다리는 동안 앞 판의 결과 화면이 보이고 1분 넘게 기다린 적이 있어도 끝난 판이 아님 → 정말 들어간 뒤에" (Invoke-EntryCase $route $oldResultBelow) '이어감 · 눌림 1 · 72.86초 · 키 1 · 입장 줄'
}
Check-Equal '던전: 걷히고 보니 클리어 화면 위에 네트워크 창 → 닫은 뒤에 정함' (Invoke-EntryCase '던전 우연한 만남' { Open-UserWindow 'plain100:chrome'; . $later 30 'network' }) '이어감 · 눌림 1 · 57.32초 · 키 0 · 끝남 줄'
Check-Equal '던전: 〃 사용자가 게임을 눌러 돌아온 때' (Invoke-EntryCase '던전 우연한 만남' { . $endThenUserBack; . $later 40.1 'network' }) '이어감 · 눌림 1 · 48.76초 · 키 0 · 끝남 줄'
Check-Equal "사냥터 파티 찾기: 매칭을 기다리는 필드의 추천 탭('던전 소탕')은 입장이 아님 → 정말 들어간 뒤에" (Invoke-EntryCase '사냥터 파티 찾기' { $script:screenName = 'fieldPromo'; . $later 8 'inside' }) '이어감 · 눌림 1 · 8.71초 · 키 1 · 입장 줄'
Check-Equal "사냥터 입장하기: 사용자가 돌아와 필드로 나가 있음 (추천 탭 '던전 소탕') → 입장으로 안 봄" (Invoke-EntryCase '사냥터 입장하기' { . $endThenUserBack; . $later 40.1 'fieldPromo' }) '멈춤4 · 눌림 1 · 59.06초 · 키 0 · 줄 없음'

# 양보 뒤 판정(던전 · 사냥터)만 따로: 한 회전의 판독이 서로 다른 때의 것이면 그 회전에는 안 정하고 다음 회전(2초 뒤)에 정함
# 추적기를 읽다 화면이 끊기면 던전은 바로 뒤의 HUD 판독이 찍혀 다음 회전이고, 사냥터는 추적기가 마지막 판독이라 다음 회전이 멈춰 기다림(다시 찍어 보고 2초)
foreach ($row in @(@('던전', 'dungeon', { Resolve-DgEntryAfterYield -Game $fakeGame }, '2.7'), @('사냥터', 'hunting', { Resolve-HtEntryAfterYield -Game $fakeGame }, '4.7'))) {
  $script:entryKind = $row[1]
  foreach ($case in @(@('그대로', @{ }, 'entered · 0.7초'), @('추적기를 읽다 가려짐', @{ 추적기1 = { Add-Cover 5.1 'clear' } }, 'entered · 9.05초'), @('추적기를 읽다 화면이 끊김', @{ 추적기1 = 'lost' }, "entered · $($row[3])초"))) {
    Reset-World -IdleSeconds 10 -Front; $script:entryWaitBaseMs = 4000; Set-Reads 'clear' $case[1]
    Check-Equal "양보 뒤 판정($($row[0])): 판이 끝나 있음 - $($case[0])" ('{0} · {1}초' -f (. $row[2]), (Get-WorldSeconds)) $case[2]
  }
}

# ── 5. 클리어 대기: 전리품 화면도 결과 화면처럼 (C1) ────────────────────────────
# 클리어 화면을 못 본 채 전리품 화면이 떠 있으면 '클리어 문구' 도 '다시 하기' 도 없어 한도까지 기다리다 오류로 끝났습니다. 그 두 자리의 문장을 그대로 돌립니다
$waitBody = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Wait-ForDungeonClearScreen' }, $true))[0].Body
function Get-WaitIf {
  param([string]$Condition)
  $found = @($waitBody.FindAll({ param($node) $node -is [System.Management.Automation.Language.IfStatementAst] -and $node.Clauses[0].Item1.Extent.Text -ceq $Condition }, $true))
  if ($found.Count -ne 1) { Write-Host "FAIL 자르기: 클리어 대기의 문장 $($found.Count)곳 - $Condition"; exit 1 }
  return $found[0].Extent.Text
}
$resultIf = [scriptblock]::Create((Get-WaitIf '$FindResultButton -and ($pollCounter % 2) -eq 0 -and -not $script:screenCaptureFailing'))
$deadlineIf = ConvertTo-RunBlock (Get-WaitIf '(Get-Date) -ge $deadline')
function Invoke-ClearWaitCase {
  # At = result 고리 안의 결과 화면 확인 / deadline 한도에 닿은 때
  param([string]$At, [string]$Kind, [string]$Screen, [hashtable]$Moments = @{})
  function Close-QuestRewardScreen { param($Game, $LogPrefix) return $false }
  $script:entryKind = $Kind; $script:exitCode = ''
  Reset-World -IdleSeconds 10 -Front; Set-Reads $Screen $Moments
  $Game = $fakeGame; $DungeonMode = $true; $MemberMode = $false; $pollCounter = 2; $TimeoutSeconds = 600
  $reviveEnabled = $false; $deadline = Get-Date; $extendLimit = Get-Date; $deadlineSerial = $script:captureFailSerial
  $ambiguousOverlaySeen = $false; $clearFieldProof = @{ Confirmed = $false }
  $FindResultButton = $(if ($Kind -eq 'dungeon') { { Find-DgRetryButtonPoint -Game $Game } } else { { Find-HtNewMissionPoint -Game $Game } })
  try { $output = @(. $(if ($At -eq 'result') { $resultIf } else { $deadlineIf })) } catch { return "던짐 '$($_.Exception.Message)'" }
  if ($script:exitCode) { return $script:exitCode }
  if ($output.Count) { return ($output -join ',') }
  return '계속'
}
$timeoutText = "던짐 '던전 클리어 화면 감지 대기 시간이 초과됐습니다.'"
foreach ($row in @(
    # 종류 · 화면 · 고리 안 · 한도에 닿은 때
    @('dungeon', 'loot', 'reward', '계속', '전리품 화면'), @('hunting', 'loot', 'reward', '계속', '전리품 화면'),
    @('dungeon', 'result', 'reward', '계속', '결과 화면 (지금과 같음)'), @('hunting', 'huntResult', 'reward', '계속', '결과 화면 (지금과 같음)'),
    @('dungeon', 'clearHud', '계속', '계속', 'HUD 가 보이면 결과 화면이 아님 (한도에서는 클리어 문구를 다음 바퀴가 받음)'),
    @('dungeon', 'loading', '계속', $timeoutText, '아무것도 없음 (지금과 같음)'), @('hunting', 'inside', '계속', $timeoutText, '싸우는 중 (지금과 같음)'))) {
  Check-Equal "클리어 대기($($row[0])) 고리 안: $($row[4])" (Invoke-ClearWaitCase 'result' $row[0] $row[1]) $row[2]
  Check-Equal "클리어 대기($($row[0])) 한도에 닿은 때: $($row[4])" (Invoke-ClearWaitCase 'deadline' $row[0] $row[1]) $row[3]
}
Check-Equal '클리어 대기 고리 안: 전리품을 읽다 가려졌으면 이번에는 안 정함' (Invoke-ClearWaitCase 'result' 'dungeon' 'loot' @{ 전리품1 = { Add-Cover 5.1 'loot' } }) '계속'

# ── 6. 하단 글의 번호는 글을 읽은 때의 것 ──────────────────────────────────────
# 하단 글 뒤에 점수표를 한 번 더 읽는데, 그 판독에서 기다리면 번호가 오릅니다. 그 뒤의 번호를 적으면 기다리기 앞의 글과 뒤에 읽은 HUD 가 같은 때의 것으로 지나갑니다
$promptCall = Find-LineStatement '클리어 문구 확인' '$clearPromptDetected = Test-DungeonClearPrompt -Game $Game'
$promptPair = [scriptblock]::Create((Get-StatementText $promptCall.Statements $promptCall.At ($promptCall.At + 1)))
Check-Equal '준비: 바로 다음 문장이 번호를 적음' $promptCall.Statements[$promptCall.At + 1].Extent.Text.StartsWith('$bottomSerial = ') 'True'
$script:entryKind = 'abyss'
foreach ($row in @(
    @('안 기다림', @{ }, '7 · 지금 7'),
    @('하단을 읽다 기다림 (다시 읽은 글이므로 기다린 뒤의 번호)', @{ 하단1 = { Add-Cover 5.1 'waiting' } }, '8 · 지금 8'),
    @('점수표를 읽다 기다림 (글은 기다리기 앞의 것)', @{ 점수표1 = { Add-Cover 5.1 'waiting' } }, '7 · 지금 8'))) {
  Reset-World -IdleSeconds 10 -Front; Set-Reads 'waiting' $row[1]
  $Game = $fakeGame
  . $promptPair
  Check-Equal "하단 글의 번호: $($row[0])" ('{0} · 지금 {1}' -f $bottomSerial, $script:captureFailSerial) $row[2]
}

# ── 7. 저장된 게임 그림으로 (진짜 글자 읽기) ────────────────────────────────────
$imageRoot = Join-Path $projectRoot '던전이미지'
$imageRows = @(
  # 그림 · 무엇으로 보나 · 판이 끝난 화면인가 · 무슨 화면 (· NoResult = 결과 화면을 빼는 때)
  @('던전\20261225_v2113_서리계곡_실기\프레임_옵션_결과\n_005722_480.png', 'dungeon', 'True', '던전 클리어 화면'),
  @('던전\20260813_클리어감지실패_네이티브1908_협동클리어.png', 'dungeon', 'True', '던전 클리어 화면 (1908 창)'),
  @('던전\20261225_v2113_서리계곡_실기\프레임_옵션_결과\n_005729_531.png', 'dungeon', 'True', '던전 결과 화면'),
  @('던전\20261225_v2113_피오드_매우어려움_실기\프레임_옵션_결과\n_011237_619.png', 'dungeon', 'False', '던전 옵션 화면을 닫은 뒤 - 앞 판의 결과 화면', 'NoResult'),
  @('심층던전\20260813_전리품라벨이탈_네이티브1908_심층결과.png', 'dungeon', 'True', '심층 전리품 화면 (1908 창)'),
  @('심층던전\20260813_전리품라벨이탈_네이티브1908_심층결과.png', 'dungeon', 'True', '심층 전리품 화면 (1908 창)', 'NoResult'),
  @('던전\20260811_구역전환확인실패_1908창_옵션화면.png', 'dungeon', 'False', '던전 옵션 화면 (1908 창)'),
  @('던전\20261223_시즌3_서리계곡_옵션_어려움_1층1구역_소탕안함_1272.png', 'dungeon', 'False', '던전 옵션 화면'),
  @('던전\20260813_ESC버튼이탈_네이티브1908_필드HUD.png', 'dungeon', 'False', '필드'),
  @('사냥터\20261225_v2113_거인의무덤_실기\프레임\n_012627_550.png', 'hunting', 'True', '사냥터 전리품 화면'),
  @('사냥터\20261227_v2113_은동전_실기\프레임\n_030158_473.png', 'hunting', 'True', '사냥터 전리품 화면 - 물건 이름이 함께 읽힘', 'NoResult'),
  @('사냥터\20261225_v2113_거인의무덤_실기\프레임\n_012630_591.png', 'hunting', 'True', '사냥터 결과 화면'),
  @('사냥터\20261225_v2113_거인의무덤_실기\프레임\n_012631_595.png', 'hunting', 'False', "사냥터 결과 화면 - '나가기' 가 안 읽힘", 'NoResult'),
  @('사냥터\20261227_v2113_은동전_실기\프레임\n_030203_524.png', 'hunting', 'False', "사냥터 결과 화면 - '새 임무 선택' 을 누른 바로 뒤", 'NoResult'),
  @('사냥터\20261227_v2113_은동전_실기\프레임\n_030326_507.png', 'hunting', 'False', '사냥터 첫 화면을 닫은 뒤 - 앞 판의 결과 화면', 'NoResult'),
  @('사냥터\20260813_사냥터첫화면_네이티브1908_창백한산.png', 'hunting', 'False', '사냥터 첫 화면 (1908 창)'),
  @('사냥터\20261225_v2113_거인의무덤_실기\프레임\n_012100_974.png', 'hunting', 'False', '사냥 중'),
  @('어비스\20261224_v2113_실기\프레임_새던전\n_224548_649.png', 'abyss', 'True', '어비스 클리어 화면'),
  @('어비스\20261224_v2113_실기\프레임_새던전\n_224556_722.png', 'abyss', 'False', '어비스 보상 화면 (3버튼)'))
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
  $ocrEnglishEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('en-US')))
  if (-not $ocrKoreanEngine -or -not $ocrEnglishEngine) {
    'SKIP 그림 재생: ko · en-US 글자 읽기 엔진을 만들 수 없어 건너뜁니다 (언어 팩 없음)'
  } else {
    # 위의 가짜 읽기를 워커의 원문으로 되돌립니다. 바꾸는 것은 화면을 뜨는 한 줄뿐입니다 (화면 대신 그림에서)
    $config = $null
    function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }
    foreach ($constantName in '$rgClearExit', '$rgClearScore', '$rgHomeEndEsc', '$rgDgTitle', '$rgDgLootReveal', '$rgDgRetryBtn', '$rgHtRetryBtn', '$rgDgEnterBtn', '$rgHtEnterBtn', '$rgImePopup') {
      $assignment = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.AssignmentStatementAst] -and $node.Left.Extent.Text -eq $constantName }, $true) | Sort-Object { $_.Extent.StartOffset })
      if ($assignment.Count -lt 1) { "FAIL 그림 재생: 소스에 $constantName 이 없습니다"; exit 1 }
      . ([scriptblock]::Create($assignment[0].Extent.Text))
    }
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
    Check-Equal '그림 재생: 진짜 화면을 뜨는 줄이 안 남음' $captureText.Contains('CopyFromScreen') 'False'
    if ($fails -gt 0 -and $captureText.Contains('CopyFromScreen')) { exit $fails }
    . ([scriptblock]::Create($captureText))
    foreach ($name in 'Invoke-OcrOnBitmap', 'Await-WinRt', 'Get-GameRegionOcrText', 'Find-GameTextPoint', 'Test-HomeEndEscHud') { . ([scriptblock]::Create((Get-WorkerFunctionText -Name $name))) }
    $script:dgRetryBinaryFallbackLogged = $true
    function Invoke-OnImage {
      # 그림 하나를 게임 화면으로 두고 물어봅니다. 그림이 없으면 그 말을 돌려줘 기대와 어긋나게 합니다
      param([string]$RelativePath, [scriptblock]$Ask)
      $imagePath = Join-Path $imageRoot $RelativePath
      if (-not (Test-Path -LiteralPath $imagePath)) { return "그림 없음: 던전이미지\$RelativePath" }
      $script:windowImage = New-Object System.Drawing.Bitmap($imagePath)
      try {
        Reset-World -IdleSeconds 10 -Front
        $windowRect = New-Object HoneyNogiInput+RECT
        $windowRect.Right = $script:windowImage.Width; $windowRect.Bottom = $script:windowImage.Height
        [HoneyNogiInput]::Window = $windowRect
        return (. $Ask)
      } finally { $script:windowImage.Dispose() }
    }
    foreach ($row in $imageRows) {
      Check-Equal "그림 재생($($row[1])$(if ($row[4]) { ' · 결과 뺌' })): $($row[3])" (Invoke-OnImage $row[0] { Test-RunEndedScreen -Game $fakeGame -Kind $row[1] -NoResult:([bool]$row[4]) }) $row[2]
    }
    # 사냥터의 클리어 화면은 눈밭에 글이 묻혀, 1초 간격 여섯 장 가운데 두 장만 (흐리게) 읽힙니다. 클리어 대기의 판정과 같은 장만 알아봐야 합니다 - 더 엄격하면 클리어 화면 앞에서 멈추고, 더 느슨하면 넘긴 뒤에 클리어 대기가 못 알아봄
    $snowAnswers = foreach ($frame in 'n_012613_352', 'n_012614_365', 'n_012615_379', 'n_012616_390', 'n_012617_403', 'n_012618_418') {
      Invoke-OnImage "사냥터\20261225_v2113_거인의무덤_실기\프레임\$frame.png" { '{0}/{1}' -f (Test-RunEndedScreen -Game $fakeGame -Kind 'hunting' -NoResult), (Test-DungeonClearPrompt -Game $fakeGame) }
    }
    Check-Equal '그림 재생(hunting · 결과 뺌): 사냥터 클리어 화면 여섯 장 (이 판정/클리어 대기의 판정)' ($snowAnswers -join ' ') 'False/False False/False True/True True/True False/False False/False'
    # 던전 · 심층의 클리어 화면이 막 떴거나 캐릭터가 글을 덮으면 '화면을 터치' 글이 통째로 안 읽히고 점수표만 읽힙니다 (저장 그림 20장 가운데 9장). 여기서도 클리어 대기와 같은 답이어야 합니다
    $scoreAnswers = foreach ($frame in '던전\20261225_v2113_서리계곡_실기\프레임_옵션_결과\n_005721_477', '던전\20261225_v2113_서리계곡_실기\프레임_옵션_결과\n_005933_888', '던전\20261225_v2113_서리계곡_실기\프레임_옵션_결과\n_010142_362',
      '던전\20261225_v2113_서리계곡_실기\프레임_옵션_결과\n_010143_376', '던전\20261225_v2113_피오드_매우어려움_실기\프레임_옵션_결과\n_010930_609', '심층던전\20261225_v2113_페론고분_실기\프레임_옵션_결과\n_004222_182',
      '심층던전\20261225_v2113_페론고분_실기\프레임_옵션_결과\n_004422_554', '심층던전\20261225_v2113_페론고분_실기\프레임_옵션_결과\n_004610_829', '심층던전\20261225_v2113_페론고분_실기\프레임_옵션_결과\n_005109_159') {
      Invoke-OnImage "$frame.png" { '{0}/{1}/{2}' -f (Get-AbyssClearPromptTextLevel -Text (Get-GameOcrText -Game $fakeGame)), (Test-RunEndedScreen -Game $fakeGame -Kind 'dungeon' -NoResult), (Test-DungeonClearPrompt -Game $fakeGame) }
    }
    Check-Equal '그림 재생(dungeon · 결과 뺌): 문구가 안 읽힌 던전 · 심층 클리어 화면 아홉 장 (문구 단계/이 판정/클리어 대기의 판정)' ($scoreAnswers -join ' ') ((@('none/True/True') * 9) -join ' ')
  }
}

if ($fails -eq 0) { '전부 통과' } else { "FAIL: $fails 건" }
exit $fails
