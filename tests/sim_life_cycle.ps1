# 생활(채집) 사이클 시뮬레이터 - test_life_gather.ps1 이 자식 프로세스로 실행합니다.
# (파일명이 test_ 로 시작하지 않아 run_all_tests 집계 대상이 아닙니다)
# 워커의 Invoke-LifeGatherCycle 본체를 AST 로 추출하고, 화면/입력 의존을 전부 스텁으로
# 바꾼 뒤 시나리오별 모의 시퀀스를 돌려 '종료 코드'와 '호출 궤적'을 검증 가능하게 합니다.
# 궤적은 [Console]::WriteLine 으로 남깁니다 (Write-Output 은 함수 반환값을 오염시킴 - PS 5.1).
# -FrameDir / -FrameFrom 은 'replay' · 'replay-resume' 시나리오 전용입니다 (test_life_ocr_offline.ps1 ⑦ 이 부름)
param([string]$Scenario, [string]$FrameDir = '', [string]$FrameFrom = '')

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
foreach ($definition in Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') `
    -Names @('Invoke-LifeGatherCycle', 'Get-LifeDetailLabelIndex', 'Test-LifeDetailHasLabel', 'Get-LifeRequiredLevel', 'Get-LifeNormalizedName',
      'Get-LifeRepairedTexts', 'Get-LifeQuestOwner', 'Get-LifeAllTargetNames', 'Test-LifeNameMatches', 'Test-LifeQuestFragments', 'Get-LifeQuestConceptHits', 'Get-LifeQuestCompactMatch', 'Get-LifeQuestOwnerText', 'Get-LifeProgressValue', 'Get-LifeQuestGoalValue', 'Get-LifeQuestGoalConsensus',
      # 도중에 끊긴 판 가르기와 준비물 안내 (2026-12-25 - 끊긴 판을 '다 캔 것'으로 세던 일)
      'Test-LifeGatherCutShort', 'Get-LifeMissingItemName', 'Get-LifeMissingItemGuide', 'Get-KoreanObjectParticle',
      # 시간 지정은 생활 워커가 보지 않습니다 (2026-10-02 생활 확장 - 다음 사이클은 GUI 가 사이클이 끝난 뒤 판단). 지정 시각 해석·정지
      # 함수는 일부러 올리지 않습니다: until-* 시나리오는 env 에 지난 시각을 넣고도 사이클을 끝까지 하는지 보는데, 사이클 함수가 지정 시각을
      # 다시 읽으면 함수 없음 오류(exit 1 - 이 파일은 $ErrorActionPreference = 'Stop', 사이클 첫머리에서 읽으면 모든 시나리오)나 정지로 실패합니다.
      # 사이클 한도 x 사용자 양보 상호작용도 본체로 검증합니다 (2026-09-09 사후 리뷰 P1)
      'Get-YieldAdjustedDeadline', 'Get-LifeCycleDeadline',
      # 못 누른 까닭의 글 (2026-12-27 '다른 창' 설계 나40) · '없음' 으로 정하기 앞의 확인
      'Get-InputSkipText', 'Confirm-LifeQuestAbsent',
      # 다음 판독까지의 3초 - '없음' 뒤에는 가운데서 한 번 더 읽음 (2026-12-29 '3초마다 지나가는 빛')
      'Wait-LifeNextRead',
      # 캐는 화면이 안 보이는 회전 - 출석체크 · 스텔라 픽 화면 넘기기 · 넘긴 뒤 캔 수를 다시 봤는지 (2026-12-30)
      'Step-LifeHiddenScreen', 'Get-LifeLineProgressValue')) {
  Invoke-Expression $definition
}
# 소유 판정이 쓰는 실제 데이터 (이형 표 / 공통 치환 쌍) - 스텁이 아니라 본체 값을 그대로 씁니다
$simAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $projectRoot 'mabinogi_run_once.ps1'), [ref]$null, [ref]$null)
foreach ($simVar in @('lifeTargetVariants', 'lifeNameRepairPairs', 'lifeDetailLabelFragments', 'lifeDetailLabelMaxIndex', 'rgLifeQuestWide', 'lifeHiddenReadsLong', 'lifeAttendancePressLimit')) {
  $simAssign = $simAst.Find({
      param($node)
      ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and
      ($node.Left.Extent.Text -eq ('$' + $simVar))
    }, $true)
  if (-not $simAssign) { [Console]::WriteLine("FAIL 본체에서 `$$simVar 정의를 찾지 못했습니다"); exit 97 }
  Invoke-Expression $simAssign.Extent.Text
}

# ── 공통 스텁 (화면/입력/대기 제거) ──
function Write-RunLog { param([string]$Message) [Console]::WriteLine("LOG $Message") }
# 가상 시계: '한도 초과'를 검증하려면 시간이 흘러야 하는데(deadline 은 사이클 함수 내부의
# 지역 변수라 밖에서 앞당길 수 없음), 실제로 기다리면 느린 머신에서 초기 확인 단계가 먼저
# 만료되는 플래키가 생깁니다 (리뷰 지적). Get-Date 를 덮고 Start-Sleep 이 가상 시각만
# 앞으로 돌리면 대기 없이 결정적으로 재현됩니다 - 운영 코드는 그대로.
$script:useVirtualClock = $false
$script:virtualNow = [datetime]'2026-08-07T00:00:00'
function Get-Date {
  if ($script:useVirtualClock) { return $script:virtualNow }
  return [datetime]::Now
}
function Start-Sleep {
  param([int]$Seconds, [int]$Milliseconds)
  if (-not $script:useVirtualClock) { return }
  $advanceMs = ($Seconds * 1000) + $Milliseconds
  if ($advanceMs -le 0) { $advanceMs = 1000 }
  $script:virtualNow = $script:virtualNow.AddMilliseconds($advanceMs)
}
function Close-LifeOpenWindows { param($Game) return $false }
function Clear-EventOverlay { param($Game) return $false }
# ── 시작 팝업 3종 (2026-09-10 신설) ──
# ★ Codex 지침: '팝업 존재 상태를 클릭 결과와 연결'하고 **감지 호출 횟수로 사라지는 스텁은 금지**.
#   팝업은 **실제 전송된 클릭**으로만 사라집니다. 그래야 '미전송이 예산만 태우는' 사고를 잡습니다.
$script:noticeOpen = $false        # 공지 게시판이 떠 있는가
$script:noticeOpenAtState = 0      # 이 번째 상태 판독이 답한 뒤에 공지가 뜸 (0 = 안 씀) - 시작 확인은 끝났고 메뉴를 열기 전
$script:purchaseOpen = $false      # 구매 팝업
$script:weeklyOpen = $false        # 주간 리셋 팝업
# 주간 리셋 캡처 실패 게이트 모형 (구현 단위 ④′ - 2026-10-18): 아래 두 값이 기본값이면 기존 시나리오는 그대로입니다
$script:weeklyCaptureGateLeft = 0  # 남은 게이트 회전 수 - 0 보다 크면 주간 모의가 클릭 없이 $true (아래 게이트 모형)
$script:weeklyViaSweep = $false    # 참이면 스윕 모의가 스윕 안에서 주간 리셋 닫기를 부름 (월요일 실제 경로 - 아래 스윕 모의 서두)
# 구매·주간 스윕은 자기 안에서 클릭하고 $true 를 돌려줍니다 - 미전송이어도 $true 입니다
# (리뷰 확인: 미전송을 이유로 반환값을 $false 로 바꾸면 팝업이 남은 채 판독으로 내려갑니다).
# 주간 리셋은 캡처 실패 게이트(구현 단위 ④′)에서 클릭 없이 $true 를 돌려줄 수 있습니다 - 아래 게이트 모형
function Invoke-PurchasePopupSweep {
  param($Game)
  # 스윕 안 주간 처리: 원문 스윕은 하단 판독에 '협동'·'참여' 가 보이면 주간 리셋 닫기를 불러 그 참으로 끝납니다(시작 확인 루프의 월요일
  # 실제 경로). 거짓(기본)이면 예전처럼 주간 리셋을 부르지 않아, 시작 확인 루프는 스윕이 거짓인 뒤의 직접 호출로만 주간 리셋을 만납니다
  if ($script:weeklyViaSweep -and $script:weeklyOpen -and -not $script:screenCaptureFailing) { return (Close-WeeklyCoopResetPopup -Game $Game) }
  if (-not $script:purchaseOpen) { return $false }
  Click-GamePoint -Game $Game -ReferenceX 1 -ReferenceY 1
  if ($script:lastClickPerformed) { $script:purchaseOpen = $false }
  return $true
}
function Close-WeeklyCoopResetPopup {
  param($Game, [string]$LogPrefix)
  if ($script:screenCaptureFailing) { return $false }   # 원문 서두 가드와 같음 - 캡처 실패 중에는 판독 없이 거짓
  if (-not $script:weeklyOpen) { return $false }
  # 게이트 모형: 원문은 첫 판독이 팝업을 확정한 뒤 두 번째 판독(닫기 탐색)이 캡처 실패를 등록하면 포커스·클릭·클릭 메타 쓰기 없이 $true 를
  # 돌려줍니다. 남은 횟수만큼 그 회전을 흉내 냅니다 - 플래그만 세우고 궤적 WEEKLYGATE (복구는 호출부 동결 블록의 탐침이 맡음)
  if ($script:weeklyCaptureGateLeft -gt 0) {
    $script:weeklyCaptureGateLeft--
    $script:screenCaptureFailing = $true
    [Console]::WriteLine('WEEKLYGATE')
    return $true
  }
  Click-GamePoint -Game $Game -ReferenceX 2 -ReferenceY 2
  if ($script:lastClickPerformed) { $script:weeklyOpen = $false }
  return $true
}
# 공지는 호출부가 직접 클릭합니다 - 여기서는 존재 여부만
function Test-NoticeBoardPopup { param($Game) return $script:noticeOpen }
# 준비물 부족 창 모형 (2026-12-25): 정해 둔 메뉴 횟수(또는 상태 판독 횟수)에 이르면 그때부터 창이 떠 있다고 답합니다. 0 이면 안 뜹니다.
# 실제로도 창은 '가까운 위치 찾기'를 누른 뒤에 뜹니다 (2026-10-07 실기 - 빈 병이 떨어진 순간에는 게임에 아무 글도 안 뜸)
$script:materialFromMenu = 0
$script:materialFromState = 0
$script:materialLeftAtStart = $false   # 시작할 때 이미 떠 있던 창 - 처음 한 번만 답하고 닫힘
$script:materialItemText = ''
$script:dialogWaitAtState = 0          # 이 번째 상태 판독 바로 뒤의 창 확인이 사용자 조작을 기다리느라 늦어짐 (가상 시계 전용)
$script:dialogWaitSeconds = 0
function Close-LifeBlockingDialog {
  param($Game)
  if ($script:dialogWaitAtState -gt 0 -and $script:stateCalls -eq $script:dialogWaitAtState) { Start-Sleep -Seconds $script:dialogWaitSeconds }
  $materialOpen = ($script:materialLeftAtStart -or ($script:materialFromMenu -gt 0 -and $script:menuCalls -ge $script:materialFromMenu) -or
    ($script:materialFromState -gt 0 -and $script:stateCalls -ge $script:materialFromState))
  $script:materialLeftAtStart = $false
  if (-not $materialOpen) { return 'none' }
  $script:lifeMissingItemText = $script:materialItemText
  return 'material'
}
function Write-LifeDiagnostics { param($Game, [string]$Context, [switch]$CaptureOnly, [switch]$WithLogCopy, [string]$FilePrefix = 'error') [Console]::WriteLine("DIAG $FilePrefix $Context") }
# '모름' 을 읽은 회전마다 본체의 Step-LifeHiddenScreen 이 화면 표시(HUD)를 다시 봅니다. 여기서는 늘 보여 아무것도 하지 않습니다 - 출석체크 화면은 'daily-*' 장면이 바꿔 넣습니다.
# 보이는데도 떠 있는 화면을 고르러 가면 그 함수(Get-LifeAttendanceStep)가 여기 없어 오류로 끝납니다
function Test-HomeEndEscHud { param($Game) return $true }
function Test-SafeStopDuringCaptureFail { }
# 양보 대기 스텁 - 호출 사실만 궤적에 남깁니다 (2026-09-09 Codex 구현 리뷰 P2 가드:
# 조작으로 접은 회전은 **재진입 전에** 기다려야 합니다. 다음 회전의 게이트가 알아서
# 기다릴 것이라는 판단이 틀렸음 - 시퀀스 서두의 잔존 창 X 닫기가 게이트보다 먼저 오고,
# 커서가 게임 밖이면 대피는 안 기다리는데 X 클릭은 취소돼 재시도가 소모됐습니다)
# 2026-09-10 보강 (Codex 지침): 호출만 세면 '마감 연장'을 검증할 수 없습니다 -
# 가상 시계와 $script:userYieldTotalMs 를 **같은 시간만큼** 올려 실제 계약을 흉내 냅니다.
$script:yieldSeconds = 0        # 한 번 대기할 때 흐르는 가상 시간(초). 0 이면 시간 안 흐름
function Wait-UserYieldEnd {
  param($Game, [string]$Context)
  [Console]::WriteLine("YIELDWAIT $Context")
  if ($script:yieldSeconds -gt 0) {
    Start-Sleep -Seconds $script:yieldSeconds
    $script:userYieldTotalMs = [double]$script:userYieldTotalMs + ($script:yieldSeconds * 1000); $script:userTouchTotalMs = [double]$script:userTouchTotalMs + ($script:yieldSeconds * 1000)
  }
}
# 캡처 복구 탐침: N 번 탐침한 뒤 복구되도록 흉내 냅니다 (0 = 영영 복구 안 됨).
# 운영 코드에서 이 탐침이 빠지면 캡처 실패 플래그가 영영 안 풀려 한도까지 갇힙니다
# (2026-08-07 실사고) - 'capture-recover' 시나리오가 그 회귀를 잡습니다
$script:captureProbes = 0
$script:captureRecoverAfterProbes = 0
function Test-CaptureRecovered {
  param($Game)
  $script:captureProbes++
  [Console]::WriteLine("PROBE#$($script:captureProbes)")
  if ($script:captureRecoverAfterProbes -gt 0 -and $script:captureProbes -ge $script:captureRecoverAfterProbes) {
    $script:screenCaptureFailing = $false
  }
  return (-not $script:screenCaptureFailing)
}
function Focus-Game { param($Game) }
function Test-GameForeground { param($Game) return $true }   # 시뮬레이션은 항상 전면 가정
function Confirm-LifeGameFront { param($Game) return $true }   # 위와 같은 가정 - 앞 창이 아닌 때는 아래 'gone-*' 시나리오와 test_cover_read_entry 의 R15 가 봄
# 클릭 스텁: **매번 두 메타를 초기화**하고 시나리오 시퀀스로 전송/생략을 정합니다 (Codex 지침).
# 시퀀스가 소진되면 전송 성공으로 봅니다. 공지 X 입구(Click-NoticeBoardClose)의 전송 성공만 공지를 닫습니다.
$script:clickSeq = @()          # 'ok' / 'user-active' / 'cursor-not-ready'
$script:clickCalls = 0
$script:noticeClickSent = 0
function Click-GamePoint {
  param($Game, [int]$ReferenceX, [int]$ReferenceY)
  $i = $script:clickCalls; $script:clickCalls++
  $r = if ($i -lt $script:clickSeq.Count) { [string]$script:clickSeq[$i] } else { 'ok' }
  $script:lastClickPerformed = ($r -eq 'ok')
  $script:lastClickSkipReason = $(if ($r -eq 'ok') { '' } else { $r })
  [Console]::WriteLine("CLICK#$($script:clickCalls)=$r")
  if ($ReferenceX -eq $script:simNoticeClosePoint[0] -and $ReferenceY -eq $script:simNoticeClosePoint[1]) {
    if ($script:lastClickPerformed) { $script:noticeOpen = $false; $script:noticeClickSent++ }
  }
}
function Click-NoticeBoardClose { param($Game) Click-GamePoint -Game $Game -ReferenceX $script:simNoticeClosePoint[0] -ReferenceY $script:simNoticeClosePoint[1] }
# 수량 판독 스텁: 시나리오가 시퀀스를 주면 순서대로, 소진 후에는 마지막 값을 계속 돌려줍니다
$script:countSeq = @()
$script:countCalls = 0
function Get-LifeQuestCountText {
  param($Game)
  if (@($script:countSeq).Count -eq 0) { return '' }
  $script:countCalls++
  $countIndex = [Math]::Min($script:countCalls - 1, @($script:countSeq).Count - 1)
  return [string]$script:countSeq[$countIndex]
}
# 초기 퀘스트 대상 확인용 - 시뮬레이션에서는 설정 대상과 같은 퀘스트로 간주
$script:questTrackerText = ''      # 비우면 '설정 대상의 퀘스트'로 응답 (시나리오가 덮어씀)
function Get-GameRegionOcrText {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale, $Engine)
  if ($script:questTrackerText) { return $script:questTrackerText }
  return "채집 장소 탐색 $lifeTargetName 채집 0/10"
}
$rgLifeQuestTracker = @(980, 212, 285, 55)
$ocrKoreanEngine = $null
$simNoticeClosePoint = @(1228, 67)
$script:screenCaptureFailing = $false

# 운영 기본 설정값 (시나리오가 덮어씀)
$lifeSkillMenuTable = @{
  daily = @{ Name = '일상 채집'; Cell = @(236, 205); Sig = @('둥지')
             Order = @('둥지', '거미줄', '물', '우물', '젖소', '사과 나무', '차나무', '거미줄 뭉치', '헤이즐넛', '얽힌 거미줄') }
}
$lifeContent = 'gather'
$safeStopFlagPath = Join-Path ([System.IO.Path]::GetTempPath()) "honeynogi_sim_stop_$PID.flag"
[Console]::WriteLine("FLAGPATH $safeStopFlagPath")
$lifeSkillId = 'daily'
$lifeTargetName = '사과나무'
$lifeGatherWait = 600
$lifeGatherHardCapSeconds = 3600      # 절대 상한 (진행이 있어도 이 시간을 넘으면 정지)

# 메뉴 사이클 스텁: 시나리오 시퀀스대로 성공/실패를 돌려주고 호출 궤적을 남깁니다
$script:menuResults = @()
$script:menuCalls = 0
$script:menuDetailText = ''
# 회전별 '사용자 조작 양보' 주입 초 (0/미지정 = 양보 없음). 실제 양보와 같은 방식으로
# $script:userYieldTotalMs 를 늘리고 가상 시계를 앞당깁니다. **$script:lifeMenuYielded 는
# 세우지 않습니다** - '화면이 그대로라 그 자리에서 이어서 진행'한 회전을 흉내 내는 것이
# 목적이고, 그 경로의 양보가 사이클 한도에서 빠지지 않던 것이 2026-09-09 P1 이었습니다.
$script:menuYieldSeconds = @()
$script:userYieldTotalMs = [double]0; $script:userTouchTotalMs = [double]0
# 회전별 '사용자 조작으로 접음'($script:lifeMenuYielded) 주입 - 재시도 미계상 + 재진입 전 대기 검증용
$script:menuFoldSeq = @()
function Invoke-LifeMenuSequence {
  param($Game, $SkillEntry, [string]$TargetName)
  $script:menuCalls++
  [Console]::WriteLine("MENU#$($script:menuCalls)")
  if ($script:noticeOpen) { [Console]::WriteLine('MENUCOVERED') }   # 공지가 덮인 채로 메뉴를 열러 감
  $yieldIndex = $script:menuCalls - 1
  if ($yieldIndex -lt $script:menuYieldSeconds.Count) {
    $yieldSeconds = [int]$script:menuYieldSeconds[$yieldIndex]
    if ($yieldSeconds -gt 0) {
      Start-Sleep -Seconds $yieldSeconds
      $script:userYieldTotalMs = [double]$script:userYieldTotalMs + ($yieldSeconds * 1000); $script:userTouchTotalMs = [double]$script:userTouchTotalMs + ($yieldSeconds * 1000)
      [Console]::WriteLine("YIELD#$($script:menuCalls)=${yieldSeconds}s")
    }
  }
  # 실제 메뉴 시퀀스는 '상세를 이 대상의 팝업으로 확정한 뒤에만' 요구 레벨을 남깁니다.
  # 여기서도 같은 계약으로 채워 실제 추출 함수(Get-LifeRequiredLevel)까지 태웁니다
  if ($script:menuDetailText) {
    $script:lifeLastDetail = @{
      Target = [string]$TargetName
      Level  = (Get-LifeRequiredLevel -DetailText $script:menuDetailText)
    }
  }
  $menuIndex = $script:menuCalls - 1
  # 본체와 같이 매 회전 초기화한 뒤, 시나리오가 지정한 회전에서만 '접음'으로 표시합니다
  $script:lifeMenuYielded = $false
  if ($menuIndex -lt $script:menuFoldSeq.Count -and $script:menuFoldSeq[$menuIndex]) { $script:lifeMenuYielded = $true }
  if ($menuIndex -lt $script:menuResults.Count) { return [bool]$script:menuResults[$menuIndex] }
  return $false
}

# 퀘스트 상태 스텁: 시퀀스 소진 후에는 tail 값을 계속 반환합니다 (무한 루프 방지)
$script:stateSeq = @()
$script:stateTail = 'unknown'
$script:stateCalls = 0
$script:narrowSeq = @()      # 상태 판독마다 증거로 남길 좁은 칸의 글 (본체의 $script:lifeQuestStateEvidence.Narrow). 비우면 남기지 않음
# N 번째 판독 이후부터 캡처 실패로 전환 (0 = 사용 안 함) - '진행 중 화면이 안 그려지는' 재현용
$script:captureFailAfterStateCalls = 0
# N 번째 상태 판독 안에서 기다림 (0 = 사용 안 함). 조작 양보 · 가려짐 기다림처럼 시계와 총 장부가 함께 흐릅니다 (2026-12-27 '다른 창' 설계 나6). 가상 시계에서만
$script:readWaitAtState = 0
$script:readWaitSeconds = 0
# 쉬는 가운데의 판독(Wait-LifeNextRead)은 위의 차례를 쓰지 않고 여기서 따로 답합니다 (궤적 MID#). 비었거나 다 쓰면 '없음' = 가운데서도 못 본 것이라 흐름이 예전과 같습니다.
# 'capture-fail' = 그 판독에서 화면이 안 그려짐 / 'present+popup' = 보인 바로 뒤에 구매 팝업이 뜸
$script:midSeq = @()
$script:midCalls = 0
function Test-MidwayRead { return ((Get-PSCallStack)[2].FunctionName -eq 'Wait-LifeNextRead') }   # 이것을 부른 판독 함수를 누가 불렀는가
function Get-LifeQuestState {
  param($Game)
  if (Test-MidwayRead) {
    $midState = $(if ($script:midCalls -lt $script:midSeq.Count) { [string]$script:midSeq[$script:midCalls] } else { 'absent' })
    $script:midCalls++
    [Console]::WriteLine("MID#$($script:midCalls)=$midState")
    if ($midState -eq 'capture-fail') { $script:screenCaptureFailing = $true; return 'unknown' }
    if ($midState -eq 'present+popup') { $script:purchaseOpen = $true; return 'present' }
    return $midState
  }
  $script:stateCalls++
  if ($script:readWaitAtState -gt 0 -and $script:stateCalls -eq $script:readWaitAtState) {
    Start-Sleep -Seconds $script:readWaitSeconds
    $script:userYieldTotalMs = [double]$script:userYieldTotalMs + ($script:readWaitSeconds * 1000)
    [Console]::WriteLine("READWAIT#$($script:stateCalls)=$($script:readWaitSeconds)s")
  }
  # -eq 로 '그 판독에서 한 번만' 장애를 주입합니다 (-ge 면 복구된 뒤 판독마다 다시 켜져
  # 일회성 장애 재현이 아니게 됨 - 리뷰 지적)
  if ($script:captureFailAfterStateCalls -gt 0 -and $script:stateCalls -eq $script:captureFailAfterStateCalls) {
    $script:screenCaptureFailing = $true
  }
  # ★ 공지 게시판이 덮인 채 판독하면 가장자리 HUD 는 그대로 보여 '게임 화면인데 퀘스트 없음
  #   (absent)'으로 확정됩니다 - 그게 남의 채집을 끊은 실사고 기전입니다 (2026-08-07 감사).
  #   독립 시퀀스로 present 를 돌려주면 그 가림을 무시하게 되므로 여기서 모형화합니다 (Codex 지침).
  #   ※ 이 스텁은 'HUD 가 보이고 부재 판정 조건을 충족한 경우'를 모형화한 것입니다 - 실제
  #     Get-LifeQuestState 에는 넓은 판독이 10자 미만이면 최초 두 번 unknown 으로 유예하는
  #     절차가 있어, '공지면 항상 첫 판독부터 absent' 로 확대 해석하면 안 됩니다 (Codex 정정).
  if ($script:noticeOpen) {
    [Console]::WriteLine("STATE#$($script:stateCalls)=absent(공지가림)")
    return 'absent'
  }
  $stateIndex = $script:stateCalls - 1
  $state = if ($stateIndex -lt $script:stateSeq.Count) { [string]$script:stateSeq[$stateIndex] } else { [string]$script:stateTail }
  [Console]::WriteLine("STATE#$($script:stateCalls)=$state")
  if ($stateIndex -lt $script:narrowSeq.Count) {
    $script:lifeQuestStateEvidence = @{ Narrow = [string]$script:narrowSeq[$stateIndex] }
    [Console]::WriteLine("NARROW#$($script:stateCalls)=$($script:narrowSeq[$stateIndex])")   # 행 이름이 말하는 글이 정말 들어갔는지 시험이 봅니다
  }
  if ($script:noticeOpenAtState -gt 0 -and $script:stateCalls -eq $script:noticeOpenAtState) { $script:noticeOpen = $true }
  return $state
}

switch ($Scenario) {
  'unsupported-skill' {
    # 1차 미지원 스킬(낚시) → 안내 후 조건부 정지 (exit 4)
    $lifeSkillId = 'fishing'
  }
  'process-content' {
    # 가공 콘텐츠 → 안내 후 조건부 정지 (exit 4)
    $lifeContent = 'process'
  }
  'menu-fail' {
    # 메뉴 사이클 3회 전부 실패 → 시작 확정 실패 (exit 4)
    $script:menuResults = @($false, $false, $false)
    $script:stateSeq = @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'notice-yield-budget' {
    # 2026-09-10 B1: 공지 게시판 X 클릭이 **사용자 조작으로 취소**되면 팝업 가드 예산을
    # 쓰지 않아야 합니다. 예전에는 클릭 0회여도 $initialPopupRounds 가 올라 10라운드가
    # 소진되고, 공지가 덮인 채 판독 → 가장자리 HUD 로 'absent' 확정 → 메뉴를 열어
    # **진행 중이던 남의 채집을 끊었습니다** (2026-08-07 감사가 이 가드를 넣은 이유).
    # 취소 11회 뒤 전송 성공 → 시도 12회 / 양보 11회 / **공지가 덮인 채 판독 0회**.
    $script:noticeOpen = $true
    $script:clickSeq = @('user-active') * 11 + @('ok')
    $script:stateSeq = @('present')
    $script:stateTail = 'absent'
  }
  'purchase-yield-budget' {
    # 공통 처리부가 **공지 분기 전용이 아님**을 잡습니다 (2026-09-10 Codex 구현 리뷰 P2):
    # 양보 처리를 실수로 공지 분기 안으로 옮겨도 공지 시나리오만으로는 통과해 버립니다.
    # 구매 스윕은 자기 안에서 클릭하고 **미전송이어도 $true** 를 돌려줍니다(실제 계약).
    $script:purchaseOpen = $true
    $script:clickSeq = @('user-active') * 11 + @('ok')
    $script:stateSeq = @('present')
    $script:stateTail = 'absent'
  }
  'weekly-yield-budget' {
    # 주간 리셋 분기도 동일 (구매 스윕 내부에서도 호출되는 함수라 계약이 같아야 합니다)
    $script:weeklyOpen = $true
    $script:clickSeq = @('user-active') * 11 + @('ok')
    $script:stateSeq = @('present')
    $script:stateTail = 'absent'
  }
  'weekly-capture-gate-stale-yield' {
    # 구현 단위 ④′ (2026-10-18 - test_life_gather 행 GL1): 주간 리셋 캡처 실패 게이트를 직접 호출(스윕이 거짓일 때의 elseif)로 한 번 만납니다.
    # 게이트 회전은 클릭 없이 $true 라 클릭 메타가 그 앞의 옛 값(미전송 user-active)입니다. 시작 확인 루프는 그 회전에서 옛 메타를 읽지 않고
    # (양보 0) 다음 회전 서두의 동결로 가서(탐침 1회에 복구) 다음 감지에서 팝업을 클릭으로 닫아야 합니다 - 옛 메타를 읽으면 양보가 1회 생깁니다
    $script:weeklyOpen = $true
    $script:weeklyCaptureGateLeft = 1
    $script:captureRecoverAfterProbes = 1
    $script:lastClickPerformed = $false
    $script:lastClickSkipReason = 'user-active'
    $script:stateSeq = @('present')
    $script:stateTail = 'absent'
  }
  'weekly-capture-gate-rounds' {
    # 행 GL2: 같은 게이트를 10회 연속 만납니다(회전마다 탐침 1회에 복구된 뒤 다음 감지에서 다시 실패). 게이트 회전이 팝업 가드 라운드(10)를
    # 쓰지 않아야 첫 판독 전에 팝업을 클릭으로 닫습니다(규칙 15 ②). 옛 메타는 미전송 cursor-not-ready - 그 메타를 읽으면 게이트 회전마다
    # 라운드를 써 10회째에 가드가 꺼지고(소진 줄 1) 팝업이 덮인 채 첫 판독으로 갑니다
    $script:weeklyOpen = $true
    $script:weeklyCaptureGateLeft = 10
    $script:captureRecoverAfterProbes = 1
    $script:lastClickPerformed = $false
    $script:lastClickSkipReason = 'cursor-not-ready'
    $script:stateSeq = @('present')
    $script:stateTail = 'absent'
  }
  'weekly-capture-gate-stale-yield-sweep' {
    # 행 GL3: GL1 과 같고 게이트를 스윕 안 주간 처리(월요일 실제 경로)로 만납니다
    $script:weeklyViaSweep = $true
    $script:weeklyOpen = $true
    $script:weeklyCaptureGateLeft = 1
    $script:captureRecoverAfterProbes = 1
    $script:lastClickPerformed = $false
    $script:lastClickSkipReason = 'user-active'
    $script:stateSeq = @('present')
    $script:stateTail = 'absent'
  }
  'weekly-capture-gate-rounds-sweep' {
    # 행 GL4: GL2 와 같고 스윕 경로 - 갈래를 직접 호출 분기로 좁힌 꼴은 이 경로에서 드러납니다
    $script:weeklyViaSweep = $true
    $script:weeklyOpen = $true
    $script:weeklyCaptureGateLeft = 10
    $script:captureRecoverAfterProbes = 1
    $script:lastClickPerformed = $false
    $script:lastClickSkipReason = 'cursor-not-ready'
    $script:stateSeq = @('present')
    $script:stateTail = 'absent'
  }
  'weekly-capture-gate-rounds-sent' {
    # 행 GL5: GL2 와 같고 옛 메타만 전송(True/'' - 앞 클릭이 전송된, 운용에서 가장 흔한 옛 메타)입니다. GL1~GL4 의 옛 메타는 모두 미전송이라
    # 갈래 조건에 옛 메타 항을 더한 꼴도 넷을 통과합니다 - 이 시나리오에서만 그 꼴이 게이트 회전마다 라운드를 써 10회째에 가드가 꺼집니다
    $script:weeklyOpen = $true
    $script:weeklyCaptureGateLeft = 10
    $script:captureRecoverAfterProbes = 1
    $script:lastClickPerformed = $true
    $script:lastClickSkipReason = ''
    $script:stateSeq = @('present')
    $script:stateTail = 'absent'
  }
  'notice-cursor-budget' {
    # 같은 자리의 **커서 미확인**은 자동화의 실패 시도라 기존대로 라운드를 소모합니다
    # (사용자에게 양보한 회전과 구별하는 클릭 계약 - 2026-09-10 Codex 확인).
    # 양보 0회 + 10라운드 소진이 계약입니다. 10회 연속 실패하면 팝업 가드 소진 경계가
    # 그대로 남는데, 그건 이번 범위 밖으로 확인된 사항입니다.
    $script:noticeOpen = $true
    $script:clickSeq = @('cursor-not-ready') * 15
    $script:stateSeq = @('absent', 'absent')
    $script:stateTail = 'absent'
    $script:menuResults = @($false, $false, $false)
  }
  'notice-yield-deadline' {
    # 양보한 시간이 사이클 마감에 반영되는가 (한도 60초에 양보 100초).
    # 반영되지 않으면 '[생활] 사이클 한도 초과' 로 끊기고 공지도 못 닫습니다.
    $script:useVirtualClock = $true
    $lifeGatherWait = 60
    $script:yieldSeconds = 20
    $script:noticeOpen = $true
    $script:clickSeq = @('user-active') * 5 + @('ok')
    $script:stateSeq = @('present')
    $script:stateTail = 'absent'
  }
  'menu-notice-yield' {
    # 2026-12-27 '다른 창' 설계 나28: 메뉴를 열기 전에 뜬 공지 게시판의 닫기가 사용자 조작으로 물러나면, 메뉴를 열지 않고 기다린 뒤 그 회전을 처음부터 다시 봅니다.
    # 예전에는 '다음 회전에서 재시도' 라고 적고 곧바로 메뉴를 열러 갔습니다 - 공지가 덮인 채라 그 회전이 헛돌며 3회 가운데 1회를 썼습니다.
    # 취소 3회 뒤 전송 성공 → 누르기 4회 / 기다림 3회 / 메뉴 1회 / 덮인 채 연 메뉴 0회
    $script:noticeOpenAtState = 2   # 시작 확인은 두 번 읽고 끝남
    $script:clickSeq = @('user-active') * 3 + @('ok')
    $script:menuResults = @($true)
    $script:stateSeq = @('absent', 'absent', 'absent') + @('present', 'present') + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'menu-yield-folded' {
    # 2026-09-09 Codex 구현 리뷰 P2 가드: 조작으로 접은 회전은 재시도를 쓰지 않고(MENU 4회 =
    # 미계상 1 + 정상 3), **재진입 전에 반드시 기다립니다**(YIELDWAIT 1회).
    # 대기가 빠지면 다음 시퀀스 서두의 잔존 창 X 닫기가 조작 중에 취소돼 재시도만 소모됩니다.
    $script:menuFoldSeq = @($true)
    $script:menuResults = @($false, $false, $false, $false)
    $script:stateSeq = @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'menu-yield-continues' {
    # 2026-09-09 Codex 사후 리뷰 P1 재현: 메뉴 시퀀스 **안에서** 사용자 조작 양보가 일어나고
    # 화면이 그대로라 '이어서 진행'한 회전($script:lifeMenuYielded 미설정)입니다.
    # 사이클 한도 60초에 양보 120초 - 한도가 양보만큼 밀리지 않으면 1회전 만에 while 조건이
    # 끊겨 MENU 는 1회에서 멈춥니다(수정 전 동작). 밀리면 예정대로 3회전을 돌고 소진 정지.
    # 즉 m3 = 양보가 한도에서 빠짐 / m1 = 양보가 한도를 먹음(P1 재발).
    $script:useVirtualClock = $true
    $lifeGatherWait = 60
    $script:menuYieldSeconds = @(120)
    $script:menuResults = @($false, $false, $false)
    $script:stateSeq = @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'happy' {
    # 정상: 초기 확인 3회 absent → 메뉴 성공 → 생성 확인 present 2회 → 소멸(absent 3연속) → exit 0
    # (초기 확인이 3회 판독으로 바뀜 - 2026-08-07 트래커 가림 오판 방지)
    $script:menuResults = @($true)
    $script:stateSeq = @('absent', 'absent', 'absent') + @('present', 'present') + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'confirm-retry' {
    # 1차 메뉴는 성공했지만 퀘스트가 안 생김(확인 8회 absent) → 재시도 2차에서 생성 → exit 0
    $script:menuResults = @($true, $true)
    $script:stateSeq = @('absent', 'absent', 'absent') + @('absent') * 8 + @('present', 'present', 'absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'goal-count' {
    # 2026-08-08 실사고 재현: 마지막 개를 채우는 순간 트래커가 사라져 폴링이 '10/10' 을
    # 못 봅니다. 읽은 가장 큰 수는 '9/10' 의 9 지만 **완료 로그에는 목표 개수 10 이 찍혀야** 합니다.
    # 분모가 튀는 회차('0/1')를 처음과 끝에도 두어 '가장 많이 본 분모' 합의가 도는지 확인합니다 (처음 값이나 끝 값을 쓰면 1개가 됨).
    $script:menuResults = @($true)
    # 대기 판독이 수의 개수(6)만큼 있어야 정말 9/10 까지 읽고 사라집니다 (3번뿐이던 때는 3/10 에서 사라지는 판 = 도중에 끊긴 판이었음 - 2026-12-25)
    $script:useVirtualClock = $true      # 다 캔 것인지는 못 본 시간으로 가릅니다 (회전마다 3초가 흘러야 실제와 같음)
    $script:countSeq = @('0/1', '0/10', '3/10', '6/10', '9/10', '0/1')
    $script:stateSeq = @('absent', 'absent', 'absent') + @('present', 'present') +
      (@('present') * 6) + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'goal-unknown' {
    # 분모를 한 번도 못 읽으면(전부 깨짐) 목표를 단정하지 않고 '마지막 판독'임을 밝힙니다
    # ※ 2026-08-10: 가운데 판독이 '2/1' 이었는데, '분자 > 분모' 모순 프레임을 버리도록
    #   고치면서 그 값이 -1 이 되어 시나리오 의도(분자 2가 남는다)가 깨졌습니다.
    #   분모를 **0으로** 깨뜨리면 교차 검사가 성립하지 않아 분자가 그대로 채택되므로,
    #   '분모만 못 읽는 상황'을 정확히 표현하면서 새 정책('/0 이면 분자를 믿는다')도
    #   시뮬레이터에서 함께 확인됩니다.
    $script:menuResults = @($true)
    $script:countSeq = @('0/0', '2/0', '0/0')
    $script:stateSeq = @('absent', 'absent', 'absent') + @('present', 'present') +
      @('present', 'present', 'present') + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'resume' {
    # 시작 시 이미 퀘스트 진행 중(초기 present) → 메뉴 생략하고 이어서 대기 → exit 0 (MENU 0회)
    $script:stateSeq = @('present', 'absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'resume-sibling' {
    # 형제 대상('우물')의 퀘스트가 진행 중인데 목표는 '물'. 부분 문자열 비교 시절에는 이걸
    # 자기 것으로 인수해 빈 사이클을 완료로 계상했습니다 (2026-08-07 감사).
    # 이제는 '다른 대상'으로 보고 끝나기를 기다렸다가 메뉴를 엽니다.
    $lifeTargetName = '물'
    $script:questTrackerText = '채집 장소 탐색 우물 채집 3/10'
    $script:menuResults = @($true)
    # 초기 present → (다른 대상 대기) absent 3연속 → 메뉴 → 생성 확인 present 2 → 소멸 3
    $script:stateSeq = @('present') + @('absent', 'absent', 'absent') + @('present', 'present') + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'resume-unreadable' {
    # 2026-08-14 실사고 재현: 오완료가 남긴 잔존 퀘스트를 이름 미확정('내 채집으로 보고')
    # 인수해, 자기가 만들지 않은 퀘스트의 소멸만으로 빈 사이클을 완료로 계상했습니다
    # (차나무·거미줄 뭉치 10~17초 "완주"). 이제는 미확정도 '다른 대상'과 동일하게 끝나기를
    # 기다렸다가 메뉴로 자기 퀘스트를 만듭니다 - 완료는 메뉴 진입 이후에만 (MENU 1회 필수).
    $script:questTrackerText = '채집 장소 탐색 ㅇX2 채집 8/10'
    $script:menuResults = @($true)
    # 초기 present → (미확정 잔존 대기) absent 3연속 → 메뉴 → 생성 확인 present 2 → 소멸 3
    $script:stateSeq = @('present') + @('absent', 'absent', 'absent') + @('present', 'present') + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'resume-unreadable-stuck' {
    # 미확정 잔존이 3분 상한(탐침 60회)까지 안 끝나면 메뉴 미진입 조건부 정지.
    # 설계 합의: 진짜 내 잔존이 3분을 넘기는 드문 경우도 빈 완료가 아니라 명시적 안전
    # 정지가 옳다 - 이 케이스가 그 계약을 못 박습니다 (가상 시계로 대기 생략).
    $script:useVirtualClock = $true
    # 첫 판독은 좁은 칸의 글이 비어 다시 읽습니다. 기다리는 60번의 마지막 글만 수가 다릅니다 (지어낸 글 - 멈출 때의 글에 처음이 아니라 마지막 판독이 들어가는지 봄)
    $script:questTrackerText = '채집 장소 탐색 ㅇX2 채집 0/10'
    $script:narrowSeq = @('') + (@('채집장소탐색ㅇX2채집0/10') * 59) + @('채집장소탐색ㅇX2채집9/10')
    $script:stateSeq = @('present')
    $script:stateTail = 'present'
  }
  { $_ -in @('resume-reread-mine', 'resume-reread-other', 'resume-reread-never') } {
    # 캐던 중에 시작했는데 첫 판독에 목표 수만 읽힘 (2026-12-29 눈밭의 '73/100'). 기다리면서 이름을 다시 읽고, 처음 읽힌 이름으로 정합니다
    #   -mine  = '비늘 나무' 를 고름. 둘째 판독에서 화면이 끊겨 탐침 70번(210초) 뒤에 돌아오고, '없음' 셋째에서 게임이 앞 창이 아니라 올려 다시 읽으니 그 이름이 보임 → 이어서 대기 (메뉴 0회).
    #            둘째의 '모름' 에 이름이 있는 것은 실제로는 안 나오는 짝입니다 - '모름' 으로는 정하지 않는 것을 보려고 넣음
    #   -other = '나무' 를 고름. '비늘 나무' 의 앞이 빠진 글이 앞뒤에 섞임 → 앞의 것(실제로 읽힌 글)은 빗금이 없어 이름으로 안 치고, 뒤의 것(지어낸 글)은 '비늘 나무' 로 정한
    #            뒤라 바꾸지 않음 → 끝나기를 기다렸다가 새로 캠
    #   -never = '비늘 나무' 를 고름. 끝까지 수만 읽히다 사라짐 → 이름을 확인하지 못했으니 내 것으로 세지 않고 새로 캠 (2026-08-14 빈 완료 3건의 계약)
    $script:useVirtualClock = $true
    $lifeSkillId = 'wood'
    $lifeSkillMenuTable = @{ wood = @{ Name = '나무 베기'; Cell = @(1, 1); Sig = @('나무'); Order = @('나무', '비늘 나무') } }
    $lifeTargetName = $(if ($Scenario -eq 'resume-reread-other') { '나무' } else { '비늘 나무' })
    $script:menuResults = @($true)
    $script:countSeq = @('99/100')
    $newQuest = @('present', 'present') + @('present') + @('absent', 'absent', 'absent')      # 새로 만든 것: 생성 확인 둘 · 캐는 중 · 사라짐
    switch ($Scenario) {
      'resume-reread-mine' {
        $script:narrowSeq = @('73/100', '•비늘나무채집74/100검은구멍출현', '', '', '', '•비늘나무채집90/100검은구멍출현')
        $script:stateSeq = @('present') + @('unknown') + @('absent', 'absent', 'absent', 'present') + @('present') + @('absent', 'absent', 'absent')
        $script:captureFailAfterStateCalls = 2
        $script:captureRecoverAfterProbes = 70
        function Test-GameForeground { param($Game) return ($script:stateCalls -ne 5) }
      }
      'resume-reread-other' {
        $script:narrowSeq = @('73/100', '나무채집8100-104六64', '•비늘나무채집82/100검은구멍출현', '나무채집83/100', '', '', '')
        $script:stateSeq = @('present') + @('present', 'present', 'present', 'absent', 'absent', 'absent') + $newQuest
      }
      'resume-reread-never' {
        $script:narrowSeq = @('73/100', '74/100', '75/100', '', '', '')
        $script:stateSeq = @('present') + @('present', 'present', 'absent', 'absent', 'absent') + $newQuest
      }
    }
    $script:stateTail = 'absent'
  }
  { $_ -in @('resume-cut-mine', 'resume-cut-first', 'resume-cut-other', 'resume-cut-reverse', 'resume-other-stuck', 'leftover-other') } {
    # '노을 양' 을 고름. 이름의 앞이 깨져 '양' 만 읽히거나, 퀘스트 글 뒤로 비친 나무의 이름표가 함께 읽힘 (2026-12-29 눈밭 · 1272 창). 글은 모두 워커가 읽은 그대로이고 이름 표도 본체 값입니다
    #   resume-cut-mine    = 그날 읽힌 글 넷을 이어 붙임 (처음 둘은 멈춘 판의 차례 그대로): 이름이 깨진 글 → '양' 만 → 이름표만 → 이름표 뒤에 온전한 이름 → 이어서 대기 (메뉴 0회)
    #   resume-cut-first   = 첫 판독부터 '양' 만 → 다음 판독이 온전함 → 이어서 대기
    #   resume-cut-other   = 정말 '양' 을 캐던 중 → 이어받지 않고, 끝난 뒤 새로 캠 (메뉴 1회)
    #   resume-cut-reverse = 거꾸로 '양' 을 고름. 첫 판독 '노을양재십…' 으로 다른 대상임을 알 수 있음. 그것을 버리면 셋째의 '양期집…' 에서 이어받아 남의 것을 셈 (21:41:15 · 19 · 22 의 세 글)
    #   resume-other-stuck = '갑옷 나무' 를 캐던 중이고 끝나지 않음 → 3분 뒤 멈춤
    #   leftover-other     = 메뉴를 열었는데 퀘스트가 안 생김(확인 8회 가운데 한 번만 '있음'). 남은 글이 '양' → 멈춤
    $script:useVirtualClock = $true
    Invoke-Expression (Get-SourceAssignmentText -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') -Name '$lifeSkillMenuTable')
    $lifeSkillId = 'wool'
    $lifeTargetName = $(if ($Scenario -eq 'resume-cut-reverse') { '양' } else { '노을 양' })
    $script:menuResults = @($true, $true)
    $script:countSeq = @('99/100')
    $script:stateTail = 'absent'
    $cutName = '수채집장소탐색양채집33/100'
    $gathering = @('present') + @('absent', 'absent', 'absent')                                 # 캐는 중 · 사라짐
    $newQuest = @('present', 'present') + $gathering                                            # 새로 만든 것: 생성 확인 둘부터
    switch ($Scenario) {
      'resume-cut-mine' {
        $script:narrowSeq = @('수재수장소탐색•노그채집31서00', $cutName, '•재집장쇠탐색뾰족.나무2色집53/100', '수채집장소탐색뾰족나무노을양채집41/100')
        $script:stateSeq = (@('present') * 4) + $gathering
      }
      'resume-cut-first' {
        $script:narrowSeq = @($cutName, '수채집장소탐색•노을양채집62/100')
        $script:stateSeq = (@('present') * 2) + $gathering
      }
      'resume-cut-other' {
        $script:narrowSeq = @($cutName, $cutName, $cutName)
        $script:stateSeq = (@('present') * 3) + @('absent', 'absent', 'absent') + $newQuest
      }
      'resume-cut-reverse' {
        $script:narrowSeq = @('수채집장소탐택/노을양재십14/130', '수채집장소탐색노을는들쬐집15/100', '+째집장소탐색양期집15/100')
        $script:stateSeq = (@('present') * 3) + @('absent', 'absent', 'absent') + $newQuest
      }
      'resume-other-stuck' {
        $script:questTrackerText = '수채집장소탐색갑옷나무채집28/100'
        $script:stateSeq = @('present')
        $script:stateTail = 'present'
      }
      'leftover-other' {
        $script:questTrackerText = $cutName
        $script:stateSeq = @('absent', 'absent') + (@('absent') * 7) + @('present') + $newQuest
      }
    }
  }
  'start-unknown' {
    # 초기 확인 20회가 전부 unknown(로딩/다른 화면 지속) → 입력하지 않고 조건부 정지
    $script:stateSeq = @('unknown')
    $script:stateTail = 'unknown'
  }
  'unknown-reset' {
    # absent 2연속 후 unknown 1회 = 연속 카운트 리셋 → absent 3연속을 다시 채워야 종료
    # (리셋이 없으면 STATE 5회 만에 종료 / 리셋이 있으면 7회 - 부모가 STATE 줄 수로 판별)
    $script:stateSeq = @('present', 'absent', 'absent', 'unknown', 'absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'menu-fail-level' {
    # 2026-08-07 실사고 재현: 곤충 채집 '일렁이는 빛 무리'(레벨 27 이상, 캐릭터 25).
    # 메뉴 시퀀스는 **성공**합니다 - 상세도 확인하고 '가까운 위치 찾기'까지 눌렀습니다.
    # 그런데 레벨이 모자라 게임이 퀘스트를 만들지 않아 생성 확인 8회가 전부 실패하고,
    # 그게 3회 반복돼 소진됐습니다 (메뉴 자체를 실패시키면 이 경로를 안 탐 - 리뷰 지적).
    $script:menuResults = @($true, $true, $true)
    $script:stateSeq = @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
    # 실제 메뉴 시퀀스가 남기는 판독문을 스텁이 대신 채웁니다 (사이클 함수가 시작 시
    # 초기화하므로 시나리오에서 직접 넣으면 지워집니다 - 반드시 메뉴 호출 시점에 채울 것)
    $script:menuDetailText = '일렁이는빛무리자|집물(곤충채집레벨27이실h1창백한산'
    $lifeSkillId = 'insect'
    $lifeSkillMenuTable = @{ insect = @{ Name = '곤충 채집'; Cell = @(1143, 205); Sig = @('빛무리') } }
    $lifeTargetName = '일렁이는 빛 무리'
  }
  'until-past-start' {
    # 시간 지정 '그 사이클까지' (2026-10-02 생활 확장): 워커는 지정 시각을 보지 않습니다 - env 에 이미 지난 시각이 있어도
    # 메뉴부터 사이클을 끝까지 합니다 (happy 와 같은 순서). 상태 순서(absent 3연속)로 끝나므로 가상 시계 없이도 공회전하지 않습니다
    $env:HONEYNOGI_UNTIL_TIME = '2020-01-01 00:00'
    $script:menuResults = @($true)
    $script:stateSeq = @('absent', 'absent', 'absent') + @('present', 'present') + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'until-past-other' {
    # 다른 대상('우물')의 채집이 진행 중이고 지정 시각은 이미 지났습니다 - 그 채집이 끝나기를 기다렸다가 자기 퀘스트를 만들어 끝까지 합니다
    # (resume-sibling 과 같은 순서). 옛 코드는 이 대기 루프 서두에서 지정 시각에 멈췄습니다 - 이 단계만 되살린 변이를 다른 세 시나리오가 못 잡음
    $env:HONEYNOGI_UNTIL_TIME = '2020-01-01 00:00'
    $lifeTargetName = '물'
    $script:questTrackerText = '채집 장소 탐색 우물 채집 3/10'
    $script:menuResults = @($true)
    $script:stateSeq = @('present') + @('absent', 'absent', 'absent') + @('present', 'present') + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'until-pass-menu' {
    # 메뉴 단계에서 지정 시각(00:01)이 지나도(1회전 양보 120초) 다음 회전이 이어 가 사이클을 끝까지 합니다.
    # 옛 코드는 마감 min 으로 while 이 끊겨 '지정 시간 도달' 로 끝났습니다
    $script:useVirtualClock = $true
    $env:HONEYNOGI_UNTIL_TIME = '2026-08-07 00:01'
    $lifeGatherWait = 600
    $script:menuYieldSeconds = @(120)
    $script:menuResults = @($false, $true)
    $script:stateSeq = @('absent', 'absent') + @('present', 'present') + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'until-pass-wait' {
    # 채집 대기 중 지정 시각(00:01 - 회전당 가상 3초라 21회전째에 지남)이 지나도 소멸(absent 3연속)까지 합니다.
    # 진행 마감(600초)·절대 상한(3600초)은 멀어 그 사유로 끝나지 않습니다
    $script:useVirtualClock = $true
    $env:HONEYNOGI_UNTIL_TIME = '2026-08-07 00:01'
    $lifeGatherWait = 600
    $script:stateSeq = @('present') + (@('present') * 25) + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'deadline' {
    # 진행이 없는 채로 한도 초과 (exit 4). 수량 판독이 계속 빈 값이라 진행이 인정되지 않습니다.
    # 한도를 0초로 두면 초기 확인 단계에서 이미 지나 메뉴 경로로 끝나 버려 '대기 루프의
    # 한도'를 전혀 검증하지 못했습니다 (2026-08-07 발견) - 초기 확인은 present 로 통과시키고
    # 가상 시계로 대기 루프 안에서 넘기게 합니다 (한도 1초 + 대기 1회 3초)
    $script:useVirtualClock = $true
    $lifeGatherWait = 1
    $script:stateSeq = @('present')
    $script:stateTail = 'present'
  }
  'progress-extends' {
    # **수량이 늘면 한도를 다시 잰다** (2026-08-08 설계 변경의 핵심).
    # 한도 10초 + 매 회차 3초 경과인데 수량이 계속 올라, 총 시간이 한도를 훨씬 넘겨도
    # 잘리지 않고 소멸(absent 3연속)로 정상 완료해야 합니다.
    # 진행 인정이 빠지면 4회차(12초)에서 exit 4 로 떨어집니다.
    $script:useVirtualClock = $true
    $lifeGatherWait = 10
    $script:countSeq = @('1/10', '2/10', '3/10', '4/10', '5/10', '6/10', '7/10', '8/10')
    $script:stateSeq = @('present') + (@('present') * 8) + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'progress-noise-not-extends' {
    # 판독 노이즈('6/10 → 0/10 → 6/10')는 진행이 아닙니다 - **본 적 있는 최댓값**만 기준.
    # 수량이 6 에서 오르내리기만 하면 한도가 되살아나지 않고 정지해야 합니다.
    $script:useVirtualClock = $true
    $lifeGatherWait = 10
    $script:countSeq = @('6/10', '0/10', '6/10', '0/10', '6/10', '0/10', '6/10', '0/10')
    $script:stateSeq = @('present')
    $script:stateTail = 'present'
  }
  'hard-cap' {
    # 절대 상한: 수량이 계속 올라도 1시간을 넘기면 정지 (무인 운용 백스톱).
    $script:useVirtualClock = $true
    $lifeGatherWait = 600
    $lifeGatherHardCapSeconds = 20
    $script:countSeq = @('1/10', '2/10', '3/10', '4/10', '5/10', '6/10', '7/10', '8/10', '9/10')
    $script:stateSeq = @('present')
    $script:stateTail = 'present'
  }
  { $_ -in @('wait-in-read', 'wait-then-no-progress') } {
    # 2026-12-27 '다른 창' 설계 나6: 캐는 도중 판독 하나가 3,700초를 기다립니다(다른 창에 가려짐 · 조작 양보). 진행 없음 600초와 상한 3,600초 둘 다 그 시간을 빼고 셉니다.
    #   wait-in-read          = 그 회전에서 수는 그대로(9/10)이고 그 뒤로도 끝까지 캠 → exit 0 (안 빼면 화면이 걷히자마자 진행 없음이나 상한 초과로 멈춤)
    #   wait-then-no-progress = 기다린 그 회전에서 수가 한 번 늘고(1/10 → 2/10) 더는 안 늚 → 그때부터 600초 뒤 '진행 없음' (기준값을 안 맞추면 3,700초가 또 더해져 한참 뒤 상한으로 멈춤)
    $script:useVirtualClock = $true
    $script:readWaitAtState = 3          # 1 = 시작 확인(진행 중) · 2 ~ = 채집 대기의 판독
    $script:readWaitSeconds = 3700
    $script:countSeq = $(if ($Scenario -eq 'wait-in-read') { @('9/10', '9/10') } else { @('1/10', '2/10') })
    if ($Scenario -eq 'wait-in-read') {
      $script:stateSeq = @('present') + (@('present') * 3) + @('absent', 'absent', 'absent')
      $script:stateTail = 'absent'
    } else {
      $script:stateSeq = @('present')
      $script:stateTail = 'present'
    }
  }
  { $_ -in @('waited-before-no-progress', 'waited-before-hard-cap') } {
    # 채집을 기다리기 앞에서 이미 9,000초를 기다린 워커 - 들어온 때의 총 장부가 기준이라 두 한도는 그대로여야 합니다 (수량은 안 읽혀 다시 재는 일 없음). 상한 쪽은 20초로 줄여 봄
    $script:useVirtualClock = $true
    $script:userYieldTotalMs = [double]9000000
    if ($Scenario -eq 'waited-before-hard-cap') { $lifeGatherHardCapSeconds = 20 }
    $script:stateSeq = @('present')
    $script:stateTail = 'present'
  }
  'deadline-capture-fail' {
    # 한도 초과 시점에 화면 캡처가 실패 중이면 원인을 '채집이 느림'이 아니라 '화면 미표시'로
    # 안내해야 합니다 (2026-08-07 실사고: RDP 최소화 16분 → '채집 대기를 늘리라'는 오안내).
    # 실사고 그대로: 채집이 진행 중(present)이던 도중 화면이 멈춥니다 - 초기 확인은 통과하고
    # 대기 루프의 두 번째 판독에서 캡처 실패로 전환(그 판독은 unknown). 복구는 안 됩니다.
    $script:useVirtualClock = $true
    $lifeGatherWait = 1
    $script:captureFailAfterStateCalls = 2
    $script:stateSeq = @('present', 'unknown')
    $script:stateTail = 'unknown'
  }
  'capture-recover' {
    # 캡처가 실패했다가 화면이 돌아오면 사이클을 이어가야 합니다.
    # 2026-08-07 실사고: 대기 지점들이 '캡처 실패 중이면 판독을 건너뛰고 continue' 하는 바람에
    # 아무도 캡처를 시도하지 않아 화면이 돌아와도 감지하지 못하고 한도까지 갔습니다.
    # 복구 탐침이 빠지면 이 시나리오는 exit 4(한도 초과)로 떨어집니다.
    $script:useVirtualClock = $true
    $lifeGatherWait = 600
$lifeGatherHardCapSeconds = 3600      # 절대 상한 (진행이 있어도 이 시간을 넘으면 정지)
    $script:captureFailAfterStateCalls = 2       # 대기 루프 첫 판독 직후 화면 정지
    $script:captureRecoverAfterProbes = 2        # 탐침 2회 만에 복구
    $script:stateSeq = @('present', 'unknown', 'absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  # ── 도중에 끊긴 채집 (2026-12-25) ──
  # 캐릭터가 멈춘 채 30초쯤 지나면 게임이 채집 퀘스트를 스스로 지웁니다. 워커는 퀘스트가 사라진 것만 보고 '다 캤다'고 셌습니다
  # (10-07 '물' 20/100 - 빈 병 소진 / 12-25 '설원 빛 무리' 3/100 - 눈사람에 막힘). 다시 하기는 아래 맨 끝에서 돌리는 메인 흐름의 되풀이가 합니다.
  # 한 번의 시도는 이 모양입니다:
  #   시작 확인 absent 2 → 메뉴 → 생성 확인 present 2 → 채집 대기 present n → absent 3
  'cut-then-done' {
    # 3/100 에서 끊김 → 처음부터 다시 → 99/100 까지 읽고 사라짐 = 다 캠. 한 번으로 셉니다 (메뉴 2회 · exit 0)
    $script:useVirtualClock = $true
    $script:menuResults = @($true, $true)
    $script:countSeq = @('1/100', '2/100', '3/100', '0/100', '50/100', '99/100')
    $attempt = @('absent', 'absent') + @('present', 'present') + @('present', 'present', 'present') + @('absent', 'absent', 'absent')
    $script:stateSeq = $attempt + $attempt
    $script:stateTail = 'absent'
  }
  'cut-four-times' {
    # 네 번 모두 3/100 에서 끊김 → 까닭을 적고 멈춤 (메뉴 4회 · exit 4). 다섯째 시도가 있으면 메뉴가 5회가 됩니다
    $script:useVirtualClock = $true
    $script:menuResults = @($true) * 6
    $script:countSeq = @('3/100')
    $attempt = @('absent', 'absent') + @('present', 'present') + @('present') + @('absent', 'absent', 'absent')
    $script:stateSeq = $attempt * 6
    $script:stateTail = 'absent'
  }
  'cut-safe-stop' {
    # 안전 중지를 걸어 둔 채 끊김 → 다시 캐지 않고 멈춤 (메뉴 1회 · exit 4 · 신호 파일은 지움)
    $script:useVirtualClock = $true
    [System.IO.File]::WriteAllText($safeStopFlagPath, 'sim')
    $script:menuResults = @($true, $true)
    $script:countSeq = @('3/100', '99/100')
    $attempt = @('absent', 'absent') + @('present', 'present') + @('present') + @('absent', 'absent', 'absent')
    $script:stateSeq = $attempt + $attempt
    $script:stateTail = 'absent'
  }
  'done-safe-stop' {
    # 안전 중지를 걸어 둔 채 다 캠 → 예전처럼 한 번으로 세고 끝냄 (exit 0). 신호 파일은 GUI 가 보도록 그대로 둡니다
    $script:useVirtualClock = $true
    [System.IO.File]::WriteAllText($safeStopFlagPath, 'sim')
    $script:menuResults = @($true)
    $script:countSeq = @('99/100')
    $script:stateSeq = @('absent', 'absent') + @('present', 'present') + @('present') + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'cut-then-material' {
    # 10-07 '물' 그대로: 20/100 에서 끊김 → 다시 시작하니 퀘스트가 안 만들어지고 빈 병 부족 창이 뜸 → 무엇을 사야 하는지 알리고 멈춤
    $script:useVirtualClock = $true
    $lifeTargetName = '물'
    $script:menuResults = @($true, $true, $true)
    $script:materialFromMenu = 2
    $script:materialItemText = '빈 병 0/1'
    $script:countSeq = @('20/100')
    $script:stateSeq = @('absent', 'absent') + @('present', 'present') + @('present') + @('absent', 'absent', 'absent') + @('absent', 'absent')
    $script:stateTail = 'absent'
  }
  'material-before-menu' {
    # 메뉴를 열기 전에 이미 준비물 부족 창이 떠 있음 (메뉴 0회 · exit 4)
    $script:useVirtualClock = $true
    $script:materialFromState = 2
    $script:materialItemText = '입문용 곤충 채집망 0 / 1'
    $script:stateSeq = @('absent', 'absent')
    $script:stateTail = 'absent'
  }
  'material-while-waiting' {
    # 캐는 도중 준비물 부족 창이 뜸 (품목 글자를 못 읽은 경우 - 이름 없이 안내)
    $script:useVirtualClock = $true
    $script:menuResults = @($true)
    $script:materialFromState = 6
    $script:materialItemText = ''
    $script:countSeq = @('5/100')
    $script:stateSeq = @('absent', 'absent') + @('present', 'present') + @('present') + @('unknown')
    $script:stateTail = 'unknown'
  }
  { $_ -in @('cut-still-there', 'cut-still-there-unread', 'cut-still-there-cut') } {
    # 퀘스트가 사실은 남아 있었음(잠깐 안 보인 것): 다시 시작할 때의 확인이 '진행 중'으로 보고 이어서 기다립니다 (메뉴 1회 · exit 0).
    # -unread = 그때 이름이 깨져 읽힘. 방금까지 캐던 것이라 그대로 이어서 기다려야 합니다 - 끝나기를 기다렸다가 새로 시작하면 같은 것을 두 번 캡니다.
    # 글자는 12-25 '순무' 실기 그림의 판독 그대로입니다 (1272 창 - 그 판에서 가장 흔했던 글)
    if ($Scenario -eq 'cut-still-there-unread') { $lifeTargetName = '순무'; $script:questTrackerText = '수채집장소탐색무채집0/100' }
    # -cut = 그때 이름의 끝만 읽힘 (12-29 '노을 양' 의 '양'). 다른 대상으로 보면 끝나기를 기다렸다가 새로 시작합니다. 이름 표는 본체 값
    if ($Scenario -eq 'cut-still-there-cut') {
      Invoke-Expression (Get-SourceAssignmentText -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') -Name '$lifeSkillMenuTable')
      $lifeSkillId = 'wool'; $lifeTargetName = '노을 양'; $script:questTrackerText = '수채집장소탐색양채집33/100'
    }
    $script:useVirtualClock = $true
    $script:menuResults = @($true, $true)
    $script:countSeq = @('30/100', '31/100', '99/100')
    $script:stateSeq = @('absent', 'absent') + @('present', 'present') + @('present') + @('absent', 'absent', 'absent') +
      @('present') + @('present', 'present') + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'cut-then-other' {
    # 끊긴 뒤 다시 시작하니 다른 대상('우물')의 퀘스트가 진행 중이고 이름도 읽힘: 다시 하기라도 내 것으로 보지 않고, 끝나기를 기다린 뒤 새로 캡니다 (메뉴 2회)
    $script:useVirtualClock = $true
    $lifeTargetName = '물'
    $script:questTrackerText = '채집 장소 탐색 우물 채집 3/10'
    $script:menuResults = @($true, $true)
    $script:countSeq = @('20/100', '99/100')
    $script:stateSeq = @('absent', 'absent') + @('present', 'present') + @('present') + @('absent', 'absent', 'absent') +
      @('present') + @('absent', 'absent', 'absent') + @('present', 'present') + @('present') + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  'cut-fresh-limits' {
    # 다시 할 때마다 수와 한도 셋이 새로 시작합니다 (메뉴 · 진행 없음 30초, 상한 45초). 하나라도 이어서 재면 둘째 시도가 걸려 exit 4 로 끝납니다:
    #   첫 시도   = 6초에 기다리기 시작 · 9~36초에 51~60개 · 45초에 끊김          → 그때의 한도는 메뉴 30초 · 상한 51초 · 진행 없음 66초
    #   둘째 시도 = 48초에 메뉴 · 51초에 기다리기 시작 · 69초까지 수를 못 읽음 · 72~78초에 1~3개 → 새 한도(진행 없음 81초) 안이지만 앞의 셋은 모두 지남
    # 첫 시도의 60개가 둘째 시도의 수(3개)로 남아서도 안 됩니다
    $script:useVirtualClock = $true
    $lifeGatherWait = 30
    $lifeGatherHardCapSeconds = 45
    $script:menuResults = @($true, $true, $true)
    $script:countSeq = @(foreach ($n in 51..60) { "$n/100" }) + (@('') * 6) + @('1/100', '2/100', '3/100') + @(foreach ($n in 90..99) { "$n/100" })
    foreach ($waitPolls in 10, 9, 10) {
      $script:stateSeq += @('absent', 'absent') + @('present', 'present') + (@('present') * $waitPolls) + @('absent', 'absent', 'absent')
    }
    $script:stateTail = 'absent'
  }
  'material-left-at-start' {
    # 시작할 때의 첫 확인이 준비물 부족이라고 답해도 멈추지 않고 캡니다 (다른 대상 때 뜬 창일 수 있음 - 지금 것도 모자라면 메뉴 뒤에 다시 뜸).
    # 창을 닫는 일은 흉내에 없습니다 - 첫 확인에만 창이 있다고 답합니다
    $script:useVirtualClock = $true
    $script:materialLeftAtStart = $true
    $script:materialItemText = '빈 병 0/1'
    $script:menuResults = @($true)
    $script:countSeq = @('99/100')
    $script:stateSeq = @('absent', 'absent') + @('present', 'present') + @('present') + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  { $_ -in @('unseen-allowed', 'unseen-over') } {
    # 못 본 사이 캤을 수 있는 만큼은 다 캔 것으로 둡니다 (하나에 3초 - 잰 것 가운데 가장 빠른 속도).
    # 마지막 판독의 다음 판독에서 화면이 안 그려지는 것을 알고(3초), 탐침 10회(30초) 만에 돌아와, 3초 간격으로 '없음' 세 번(9초) = 못 본 시간 42초 → 14개까지.
    #   86/100(14개 모자람) = 다 캠 / 85/100(15개 모자람) = 끊김 → 다시 하기의 메뉴가 세 번 모두 실패해 멈춤 (메뉴 1 + 3회)
    $script:useVirtualClock = $true
    $script:menuResults = @($true, $false, $false, $false)
    $script:countSeq = @($(if ($Scenario -eq 'unseen-allowed') { '86/100' } else { '85/100' }))
    $script:captureFailAfterStateCalls = 6
    $script:captureRecoverAfterProbes = 10
    $script:stateSeq = @('absent', 'absent') + @('present', 'present') + @('present') + @('unknown') + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
  }
  { $_ -in @('unseen-same-count', 'unseen-low-misread', 'unseen-wait-after-read', 'unseen-wait-after-gone') } {
    # 못 본 시간은 '가장 큰 수를 마지막으로 본 때'부터 '세 번째 없음을 읽은 때'까지입니다. 끊긴 것으로 보면 메뉴가 두 번째부터 실패해 exit 4 로 끝납니다
    $script:useVirtualClock = $true
    $script:menuResults = @($true, $false, $false, $false)
    $before = @('absent', 'absent') + @('present', 'present')
    $script:stateTail = 'absent'
    switch ($Scenario) {
      'unseen-same-count' {
        # 멈춘 채 90/100 만 1분 보이다 사라짐 = 끊김. 수가 늘어난 때부터 재면 1분을 못 본 것이 되어 '다 캠'이 됩니다
        $script:countSeq = @('90/100')
        $script:stateSeq = $before + (@('present') * 20) + @('absent', 'absent', 'absent')
      }
      'unseen-low-misread' {
        # 90/100 다음부터 끝자리만 읽힘(9/100 x 10 - 30초) = 그동안 10개를 더 캤을 수 있음 → 다 캠. 작은 수도 '본 것'으로 치면 끊김이 됩니다
        $script:countSeq = @('90/100') + (@('9/100') * 10)
        $script:stateSeq = $before + (@('present') * 11) + @('absent', 'absent', 'absent')
      }
      'unseen-wait-after-read' {
        # 다섯 번째 판독(79/100) 바로 뒤의 창 확인이 사용자 조작을 54초 기다림 → 못 본 시간 63초 = 21개까지 → 다 캠
        # (54초는 09-11 에 퀘스트가 생기기 전 시작 확인에서 잰 값입니다. 캐는 도중에 잰 것은 7초까지)
        $script:countSeq = @('75/100', '76/100', '77/100', '78/100', '79/100')
        $script:stateSeq = $before + (@('present') * 5) + @('absent', 'absent', 'absent')
        $script:dialogWaitAtState = 9
        $script:dialogWaitSeconds = 54
      }
      'unseen-wait-after-gone' {
        # 세 번째 '없음'을 읽은 뒤의 54초는 못 본 시간이 아닙니다 (퀘스트가 없는 것을 이미 봄) → 끊김
        $script:countSeq = @('90/100')
        $script:stateSeq = $before + @('present') + @('absent', 'absent', 'absent')
        $script:dialogWaitAtState = 8
        $script:dialogWaitSeconds = 54
      }
    }
  }
  { $_ -like 'light-*' } {
    # 게임은 진행 중인 퀘스트 줄에 3초마다 빛을 지나가게 하고, 그 순간에는 글이 깨져 '없음' 으로 읽히기 쉽습니다 (2026-12-29 '노을 양' 실기 그림). 여기서는 빛이 지나는 0.5초 동안은 늘 '없음' 입니다.
    # 초 = 첫 판독부터. 판독 하나에 0.06초가 들어(실기 로그의 간격 3.06초), 3초마다 읽으면 한 번 걸린 뒤 여덟 번까지 이어서 걸립니다.
    #   Light 빛이 처음 지나는 때 · Gone 퀘스트가 정말 사라지는 때 · Per 하나를 캐는 초 (목표 10개) · Owner 퀘스트 글의 이름 · Popup 판독 앞에서 팝업을 보는 데 드는 초
    #   Blur 정기 판독에서 이름이 깨져 읽히는 글 (가운데 판독에서만 온전함) · NoCount 가운데 판독의 글에 수가 없음 (바로 다시 읽으면 있음). 메뉴를 연 뒤에는 새 퀘스트가 15초 동안 있음
    #   Cap 더 늘지 않는 수 (캐릭터가 멈춤) · Wait 가운데서 본 바로 뒤의 팝업 확인이 기다리는 초 - 사용자 조작이 끝나기를, Covered 면 다른 창이 걷히기를 · Lost 그 팝업 확인에서 화면이 안 찍힘 (기다린 것은 없음)
    $script:useVirtualClock = $true
    $workerFile = Join-Path $projectRoot 'mabinogi_run_once.ps1'
    Invoke-Expression (Get-SourceAssignmentText -Path $workerFile -Name '$lifeSkillMenuTable')
    Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerFile -Names @('Get-LifeQuestCountText')))
    $lifeSkillId = 'wool'; $lifeTargetName = '노을 양'
    $script:menuResults = @($Scenario -eq 'light-other')
    $script:light = $(switch ($Scenario) {
        'light-start' { @{ Light = 0; Gone = 31; Per = 3; Owner = '노을양' } }              # 시작 확인의 첫 판독부터 걸림
        'light-other' { @{ Light = 6.1; Gone = 40; Per = 3; Owner = '뾰족나무' } }           # 다른 대상이 끝나기를 기다리는 둘째 판독부터
        'light-gather' { @{ Light = 6.1; Gone = 31; Per = 3; Owner = '노을양' } }            # 캐는 중의 둘째 판독부터
        'light-gather-gone' { @{ Light = 7.1; Gone = 8.7; Per = 3; Owner = '노을양'; Popup = 0.5 } }   # 가운데서 본(8.68초) 바로 뒤에 정말 사라짐
        'light-recount' { @{ Light = 7.1; Gone = 9.5; Per = 3; Owner = '노을양'; Popup = 0.5; NoCount = $true } }   # 가운데서 본 글에 수가 없어 바로 다시 읽음(9.24초). 그 뒤에 사라짐
        'light-name' { @{ Light = 6.1; Gone = 31; Per = 3; Owner = '노을양'; Blur = '노그' } }   # 이미 캐던 중에 시작 - 이름을 가운데 판독으로만 정할 수 있음
        'light-wait' { @{ Light = 6.1; Gone = 28.5; Per = 1; Cap = 5; Owner = '노을양'; Wait = 20 } }   # 가운데서 본(7.74초) 바로 뒤에 조작을 20초 기다림. 그 뒤(27.74초)에도 있다가 곧 끊김
        'light-wait-gone' { @{ Light = 6.1; Gone = 20; Per = 1; Cap = 5; Owner = '노을양'; Wait = 20; Covered = $true } }   # 가려져 기다리는 사이에 사라짐
        'light-lost' { @{ Light = 6.1; Gone = 10; Per = 0.5; Cap = 5; Owner = '노을양'; Lost = $true } }   # 가운데서 본(7.74초) 바로 뒤에 화면이 한 번 안 찍히고, 돌아오기 앞에 끊김
      })
    if ($null -eq $script:light) { [Console]::WriteLine("FAIL 알 수 없는 시나리오: $Scenario"); exit 98 }
    $script:lightFrom = $null; $script:questFrom = 0
    if ($script:light.Popup) { function Invoke-PurchasePopupSweep { param($Game) Start-Sleep -Milliseconds ([int]($script:light.Popup * 1000)); return $false } }
    if ($script:light.Wait) {
      function Invoke-PurchasePopupSweep {
        # 한 번만 기다립니다. 바꾸는 값은 진짜와 같게: 조작 = 두 장부 (Move-CursorOutsideGame) · 가려짐 = 총 장부와 판독 번호, 누르기 물림 (Wait-GameUncoveredForRead)
        param($Game)
        $waitSeconds = $script:light.Wait
        if ($script:midCalls -ne 1 -or -not $waitSeconds) { return $false }
        $script:light.Wait = 0
        Start-Sleep -Seconds $waitSeconds
        $script:userYieldTotalMs = [double]$script:userYieldTotalMs + $waitSeconds * 1000
        if ($script:light.Covered) { $script:captureFailSerial = 1 + [int]$script:captureFailSerial; $script:clickHoldAfterWait = $true }
        else { $script:userTouchTotalMs = [double]$script:userTouchTotalMs + $waitSeconds * 1000 }
        return $false
      }
    }
    if ($script:light.Lost) {
      $script:captureRecoverAfterProbes = 1   # 다음 회전의 탐침 한 번에 돌아옴
      function Invoke-PurchasePopupSweep {
        # 한 번만 안 찍힙니다. 바꾸는 값은 진짜(Register-CaptureFailure)와 같게 - 판독 번호 · 끊김 번호 · 안 찍히는 중. 장부는 그대로입니다
        param($Game)
        if ($script:midCalls -ne 1 -or -not $script:light.Lost) { return $false }
        $script:light.Lost = $false
        $script:captureFailSerial = 1 + [int]$script:captureFailSerial; $script:captureLossSerial = 1 + [int]$script:captureLossSerial; $script:screenCaptureFailing = $true
        [Console]::WriteLine("LOST 번호 $($script:captureFailSerial) · 끊김 $($script:captureLossSerial) · 장부 $([double]$script:userYieldTotalMs)")
        return $false
      }
    }
    function Get-LightText {
      # 지금 퀘스트 줄이 읽히는 글. 빛이 지나는 중이거나 퀘스트가 없으면 빈 글
      param([switch]$Midway)
      $at = ((Get-Date) - $script:lightFrom).TotalSeconds
      if ($at -ge $script:light.Gone -or ($at -ge $script:light.Light -and (($at - $script:light.Light) % 3) -lt 0.5)) { return '' }
      $count = [Math]::Min($(if ($script:light.Cap) { $script:light.Cap } else { 9 }), [Math]::Floor(($at - $script:questFrom) / $script:light.Per))
      return "수채집장소탐색$(if ($script:light.Blur -and -not $Midway) { $script:light.Blur } else { $script:light.Owner })채집$(if (-not ($Midway -and $script:light.NoCount)) { "$count/10" })"
    }
    function Get-GameRegionOcrText { param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale, $Engine) return (Get-LightText) }   # 상태를 읽은 글에 수가 없으면 다시 읽음
    function Get-LifeQuestState {
      param($Game)
      if ($script:screenCaptureFailing) { return 'unknown' }   # 원문 첫 줄과 같음 - 안 찍히는 중에는 읽지 않음
      $midway = Test-MidwayRead
      if ($null -eq $script:lightFrom) { $script:lightFrom = Get-Date }
      $at = ((Get-Date) - $script:lightFrom).TotalSeconds
      if ($script:menuCalls -gt 0 -and $script:questFrom -eq 0) { $script:questFrom = $at; $script:light.Gone = $at + 15; $script:light.Per = 1.5; $script:light.Owner = '노을양' }
      $text = Get-LightText -Midway:$midway
      $state = $(if ($text) { 'present' } else { 'absent' })
      $script:lifeQuestStateEvidence = @{ Narrow = $text; Wide = ''; Hud = '' }
      if ($midway) { $script:midCalls++ } else { $script:stateCalls++ }
      [Console]::WriteLine(('{0}={1}@{2:0.0}' -f $(if ($midway) { "MID#$($script:midCalls)" } else { "STATE#$($script:stateCalls)" }), $state, $at))
      Start-Sleep -Milliseconds 60
      return $state
    }
  }
  { $_ -like 'daily-*' } {
    # 캐러 간 곳에 출석체크 · 스텔라 픽 화면이 뜬 판 (2026-12-29 글란 · 화면의 차례는 2026-10-02 · 11-16 · 11-28 그림과 로그). 상태와 수의 판독 · 화면 고르기와 넘기기 · 팝업 정리(진행 불가 확인과 보상 화면 닫기)는 본체 그대로입니다.
    # 화면은 **그 화면을 정말 넘기는 누르기나 키에만** 넘어가고, 로딩과 검은 화면만 시간이 지나 넘어갑니다. 출석 완료는 Space 로만 닫힙니다 (마우스로 닫힌 기록이 없음). 그 밖의 누르기와 키는 WRONG 으로 찍습니다.
    # 퀘스트를 만들 때마다 $dailyRounds 를 하나씩 씁니다 (모자라면 마지막 것):
    #   Screens 만든 때부터 차례로 보이는 화면 @(이름, 초) - 0초는 눌러야 넘어감. 'field' 캐는 화면 · 'blank' 캐는 화면인데 퀘스트 글만 안 읽힘 · 'greeting' 인사 · 'book' 출석부 · 'reward' 출석 완료 ·
    #           'card' 스텔라 픽 카드 석 장 · 'pick' 고른 카드 · 'event' 이벤트 안내 ('닫기' 단추) · 'window' 사용자가 연 창 ('닫기' 와 오른쪽 위의 X 가 보임) · 'quest' 다른 보상 화면 · 'cutoff' 출석 완료 위에 뜬 연결 끊김 창 (아래 글이 그대로 읽힘) · 'scene' 오른쪽 위에 다른 '건너뛰기' 가 있는 장면
    #   Left 마지막 화면이 끝난 뒤 퀘스트가 남아 있는 초 · First 그 화면들이 뜨기 앞의 수 · Low 끝난 뒤 이 초까지는 0 으로 잘못 읽힘 · Per 하나를 캐는 초 (목표 10개)
    #   Text 수가 늘 이 글로 읽힘 ('' 는 안 읽힘) · Wide 끝난 뒤 이 초까지는 첫 줄이 다른 퀘스트(12/20)라 채집 줄은 넓은 칸에서만 보임 · Reread 채집 줄의 수가 안 읽혀 수만 다시 뜨면 그때는 다른 퀘스트의 12/20 ·
    #   Bare 끝난 뒤 첫 줄이 이 글뿐임 (사용자가 연 '보유한 재화' 의 100/100) · Greeting 캐는 화면도 인사로 봄 (색이 우연히 맞은 것) · Need 화면마다 넘어가는 데 드는 누르기 수 ·
    #   SkipOnly 출석부의 글이 '건너뛰기' 만 · TitleCut 스텔라 픽의 제목이 위로 넓은 칸에서만 · NoWord 스텔라 픽 단추의 글자가 안 읽힘 (셋 모두 큰 창) · NoGuide 고른 카드의 위쪽 글도 안 읽힘 (2026-11-16) ·
    #   NoX 오른쪽 위에서 X 를 못 찾음 (그 판의 X 는 정해 둔 자리에 있음) ·
    #   Behind 게임이 뒤에 있음 (앞으로 가져와야 앞 창 · 손을 뗄 때까지 기다린 뒤에는 다시 뒤로 감) · Again 앞으로 온 게임이 다음 판독에 다시 뒤에 있는 횟수 · Touch 게임이 앞에 온 뒤 손을 대고 있는 횟수 ·
    #   CutOnFocus 몇 번째로 앞으로 가져오는 사이에 연결 끊김 창이 뜨는지 ·
    #   Lost 인사를 처음 읽는 순간 화면이 끊겼다가 다음 회전의 탐침에 돌아옴
    # 찍는 줄: SEES 상태를 읽을 때 떠 있던 화면 · SHOWN 그때 읽힌 수(- 못 읽음) · CORNER 오른쪽 위 칸에서 읽힌 낱말 · FOCUS 게임을 앞으로 가져옴 · COLOR 스텔라 픽 단추의 색을 봄 · XMARK 오른쪽 위에서 X 를 찾아봄 · TITLE 스텔라 픽의 제목을 읽은 칸 · PRESS 화면을 넘기는 누르기나 키 ('close' 는 스텔라 픽의 X)
    $script:useVirtualClock = $true
    $workerFile = Join-Path $projectRoot 'mabinogi_run_once.ps1'
    foreach ($definition in Get-SourceFunctionDefinitions -Path $workerFile -Names @('Get-LifeQuestCountText', 'Close-QuestRewardScreen', 'Test-AttendanceDoneScreen', 'Get-LifeStellaCloseStep', 'Get-LifeAttendanceStep', 'Get-LifeCloseGlyphHit', 'Find-LifeCloseGlyph',
        'Invoke-PurchasePopupSweep', 'Get-UnplayableScreenKind', 'Resolve-UnplayableScreenKind', 'Get-UnplayableStopReason')) { Invoke-Expression $definition }
    Add-Type -AssemblyName System.Drawing
    $config = $null
    function Get-ConfigValue { param($Root, $Path, $Default) return $Default }      # 아래 자리들은 사용자가 바꾼 좌표가 아니라 소스의 처음 값
    foreach ($name in @('$ptClearCenter', '$rgEventSkip', '$rgEventReward', '$rgStellaTitle', '$rgStellaPickBtn', '$ptStellaCard', '$ptStellaClose', '$rgDgTitle', '$lifeStellaWord', '$rgLifeStellaGuide', '$ptLifeStellaPick', '$rgEventCloseBtn', '$rgLifeCloseGlyph', '$rgUnplayableDialog', '$rgPopupClose')) { Invoke-Expression (Get-SourceAssignmentText -Path $workerFile -Name $name) }
    Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerFile -Names @('Get-LifeQuestState')) -replace '^function Get-LifeQuestState', 'function Get-LifeQuestStateFromScreen')
    $attendance = @(@('greeting', 0), @('book', 0), @('black', 4), @('reward', 0))      # 검은 화면은 실제로 1초쯤 - 여기서는 한 번 읽히게 늘림
    $normalRound = @{ Screens = @(); Left = 33; First = 0; Per = 3 }
    $script:dailyRounds = $(switch ($Scenario) {
        'daily-pass' { , @(@{ Screens = @(@('field', 5), @('loading', 5)) + $attendance; Left = 33; First = 0; Per = 3 }) }
        'daily-stella' { , @(@{ Screens = @(@('field', 5), @('loading', 5)) + $attendance + @(@('card', 0), @('pick', 0)); Left = 33; First = 0; Per = 3; Need = @{ card = 2 } }) }
        'daily-stella-stuck' { , @(@{ Screens = @(@('field', 5), @('loading', 5), @('card', 0), @('pick', 0)); Left = 33; First = 0; Per = 3; Need = @{ pick = 9999 }; NoWord = $true; NoX = $true }) }
        # 2026-11-16 아침의 차례: 고른 카드를 못 알아봐 X 로 빠져나왔고, 스텔라 픽 뒤에 이벤트 안내가 이어 떴음
        'daily-pick-unread' { , @(@{ Screens = @(@('field', 5), @('loading', 5)) + $attendance + @(@('card', 0), @('pick', 0), @('event', 0)); Left = 33; First = 0; Per = 3; NoWord = $true; NoGuide = $true }) }
        'daily-done-first' { , @(@{ Screens = @(@('field', 5), @('loading', 5), @('reward', 0)); Left = 33; First = 0; Per = 3 }) }
        'daily-touch' { , @(@{ Screens = @(@('field', 5), @('loading', 5)) + $attendance; Left = 33; First = 0; Per = 3; Behind = $true; Touch = 2 }) }
        'daily-big' { , @(@{ Screens = @(@('field', 5), @('loading', 5)) + $attendance + @(@('card', 0), @('pick', 0)); Left = 33; First = 0; Per = 3; SkipOnly = $true; TitleCut = $true; NoWord = $true; Need = @{ book = 2 } }) }
        'daily-other-skip' { , @(@{ Screens = @(@('field', 5), @('loading', 5), @('greeting', 0), @('field', 6), @('scene', 12)); Left = 33; First = 0; Per = 3 }) }
        'daily-window' { , @(@{ Screens = @(@('field', 5), @('loading', 5), @('greeting', 0), @('field', 6), @('window', 20)); Left = 33; First = 0; Per = 3 }) }
        'daily-popup-between' { , @(@{ Screens = @(@('field', 5), @('loading', 5), @('greeting', 0), @('quest', 0), @('scene', 12)); Left = 33; First = 0; Per = 3 }) }
        'daily-other-reward' { , @(@{ Screens = @(@('field', 5), @('loading', 5), @('greeting', 0), @('quest', 0)); Left = 33; First = 0; Per = 3; Need = @{ greeting = 12 } }) }
        'daily-cutoff' { , @(@{ Screens = @(@('field', 5), @('loading', 5), @('greeting', 0), @('book', 0), @('cutoff', 0)); Left = 33; First = 0; Per = 3 }) }
        'daily-cut-raise' { , @(@{ Screens = @(@('field', 5), @('loading', 5), @('reward', 0)); Left = 33; First = 0; Per = 3; Behind = $true; CutOnFocus = 1 }) }
        'daily-cut-again' { , @(@{ Screens = @(@('field', 5), @('loading', 5), @('reward', 0)); Left = 33; First = 0; Per = 3; Behind = $true; Again = 1; CutOnFocus = 2 }) }
        'daily-raise-again' { , @(@{ Screens = @(@('field', 5), @('loading', 5), @('reward', 0)); Left = 33; First = 0; Per = 3; Behind = $true; Again = 1 }) }
        'daily-long-loading' { , @(@{ Screens = @(@('field', 5), @('loading', 45)); Left = 33; First = 0; Per = 3 }) }
        'daily-hud' { , @(@{ Screens = @(@('field', 5), @('blank', 6)); Left = 33; First = 0; Per = 3; Greeting = $true }) }
        'daily-lost' { $script:captureRecoverAfterProbes = 1; , @(@{ Screens = @(@('field', 5), @('loading', 5)) + $attendance; Left = 33; First = 0; Per = 3; Lost = $true }) }
        # 넘긴 뒤 한동안 첫 줄이 다른 퀘스트의 12/20 이다가 채집 줄이 올라오는 판 - 채집 수는 9/10 까지라 12 를 끝내 못 넘음
        'daily-foreign' { , @(@{ Screens = @(@('field', 5), @('loading', 5)) + $attendance; Left = 33; First = 0; Per = 3; Wide = 7 }) }
        # 아래 여덟은 넘기고 나니 퀘스트가 사라진 판. 둘째 시도는 화면 없이 끝까지 캡니다
        'daily-gone-unread' { , @(@{ Screens = @(@('field', 5), @('loading', 5)) + $attendance; Left = 6; First = 0; Per = 3; Text = '' }, $normalRound) }
        'daily-gone-nogoal' { , @(@{ Screens = @(@('field', 5), @('loading', 5)) + $attendance; Left = 6; First = 0; Per = 3; Text = '0/0' }, $normalRound) }
        'daily-gone-coins' { , @(@{ Screens = @(@('field', 5), @('loading', 5)) + $attendance; Left = 6; First = 0; Per = 3; Bare = '100/100' }, $normalRound) }
        'daily-gone-same' { , @(@{ Screens = @(@('field', 9), @('loading', 5)) + $attendance; Left = 12; First = 0; Per = 9999 }, $normalRound) }
        'daily-gone-zero' { , @(@{ Screens = @(@('field', 9), @('loading', 31)) + $attendance; Left = 0; First = 0; Per = 3 }, $normalRound) }
        'daily-gone-low' { , @(@{ Screens = @(@('field', 9), @('loading', 31)) + $attendance; Left = 6; Low = 6; First = 6; Per = 3 }, $normalRound) }
        # 다음 둘은 넘기기 앞에 9/10 을 세 번 보고, 넘긴 뒤에는 다른 퀘스트의 12/20 을 두 번 읽음 (목표는 10 으로 남음)
        'daily-gone-wide' { , @(@{ Screens = @(@('field', 16), @('loading', 5)) + $attendance; Left = 9; First = 9; Per = 9999; Wide = 9999 }, $normalRound) }
        'daily-gone-reread' { , @(@{ Screens = @(@('field', 16), @('loading', 5)) + $attendance; Left = 9; First = 9; Per = 9999; Reread = $true }, $normalRound) }
        'daily-idle' { , @(@{ Screens = @(@('field', 5), @('loading', 45)); Left = 9999; First = 2; Per = 9999 }) }
        'daily-stuck' { , @(@{ Screens = @(@('field', 5), @('loading', 5), @('greeting', 0)); Left = 33; First = 0; Per = 3; Need = @{ greeting = 9999 } }) }
        # 멈출 때의 글을 바꾸는 두 까닭(이어서 안 보임 · 넘긴 뒤 수를 못 봄)이 하나씩만 참인 판
        'daily-dark' { , @(@{ Screens = @(@('field', 5), @('loading', 5), @('black', 0)); Left = 33; First = 0; Per = 3 }) }
        'daily-no-count' { , @(@{ Screens = @(@('field', 5), @('loading', 5), @('greeting', 0)); Left = 9999; First = 0; Per = 9999; Text = '' }) }
      })
    if ($null -eq $script:dailyRounds) { [Console]::WriteLine("FAIL 알 수 없는 시나리오: $Scenario"); exit 98 }
    $script:round = $null; $script:screenIndex = 0; $script:screenFrom = $null; $script:pressedHere = 0; $script:touchLeft = 0; $script:lossSent = $false; $script:gameFront = $true; $script:focusCount = 0; $script:againLeft = 0
    $script:captureFailSerial = 0; $script:unplayableArmSerial = 0
    # 화면을 넘기는 자리 (기준 좌표, 또는 키). 고른 카드는 단추의 글자가 읽히면 그 자리, 안 읽히면 글자를 비켜난 자리 하나씩입니다
    $script:dailySpots = @{ greeting = '636,358'; book = '1213,67'; reward = 'key 32'; quest = '636,655'; card = '640,420'; pick = '950,657'; event = '300,640' }
    function Invoke-LifeMenuSequence {
      param($Game, $SkillEntry, [string]$TargetName)
      $script:menuCalls++; $script:lifeMenuYielded = $false
      [Console]::WriteLine("MENU#$($script:menuCalls)")
      $script:round = $script:dailyRounds[[Math]::Min($script:menuCalls, $script:dailyRounds.Count) - 1]
      $script:screenIndex = 0; $script:screenFrom = Get-Date; $script:pressedHere = 0; $script:touchLeft = [int]$script:round.Touch; $script:focusCount = 0; $script:againLeft = [int]$script:round.Again
      $script:gameFront = -not $script:round.Behind; $script:dailySpots.pick = $(if ($script:round.NoWord) { '880,657' } else { '950,657' })
      return $true
    }
    function Get-DailyScreen {
      # 지금 떠 있는 화면. 시간이 다 된 화면은 여기서 넘깁니다. 모두 지났으면 'gather' ($script:screenFrom = 그때)
      if ($null -eq $script:round) { return 'field' }
      while ($script:screenIndex -lt $script:round.Screens.Count) {
        $shown = $script:round.Screens[$script:screenIndex]
        if ($shown[1] -eq 0 -or (Get-Date) -lt $script:screenFrom.AddSeconds($shown[1])) { return $shown[0] }
        $script:screenFrom = $script:screenFrom.AddSeconds($shown[1]); $script:screenIndex++
      }
      return 'gather'
    }
    function Get-GameRegionOcrText {
      # 연결 끊김 창 · 출석 완료의 위 글 · 스텔라 픽의 제목과 위쪽 글 · 그 밖은 모두 오른쪽 퀘스트 목록의 글
      param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale, $Engine)
      $screen = Get-DailyScreen; $area = "$ReferenceX,$ReferenceY,$RegionWidth,$RegionHeight"
      if ($area -eq ($rgUnplayableDialog -join ',')) { return $(if ($screen -eq 'cutoff') { '게임 서버와 연결이 끊어졌습니다. 다시 접속해 주세요. (ERROR 25)' } else { '' }) }
      if ($area -eq ($rgEventReward -join ',')) { return $(switch ($screen) { { $_ -in @('reward', 'cutoff') } { '출석 완료 우편으로 지원품이 지급되었습니다.' } 'quest' { '퀘스트 클리어!!! [주간 목표] 모험가 길드의 정기 의뢰' } default { '' } }) }
      if ($area -eq ($rgStellaTitle -join ',')) { if ($screen -eq 'card') { [Console]::WriteLine("TITLE 첫 칸 $(if ($script:round.TitleCut) { '안 읽힘' } else { '읽힘' })") }; return $(if ($screen -eq 'card' -and -not $script:round.TitleCut) { '오늘의 스텔라 픽' } else { '' }) }
      if ($area -eq ($rgDgTitle -join ',')) { if ($screen -eq 'card') { [Console]::WriteLine('TITLE 넓은 칸 읽힘') }; return $(if ($screen -eq 'card') { '오늘의 스텔라:' } else { '' }) }
      if ($area -eq ($rgLifeStellaGuide -join ',')) { return $(if ($screen -eq 'pick' -and -not $script:round.NoGuide) { '아래 세 장의 카드 중에서 오늘의 스텔라 픽을 골라주세요!' } else { '' }) }
      if ($screen -notin @('field', 'gather')) { return '' }
      $after = $(if ($screen -eq 'gather') { ((Get-Date) - $script:screenFrom).TotalSeconds } else { -1 })
      if ($null -eq $script:round -or $after -ge $script:round.Left) { return '[주간 목표] 모험가 길드의 정기 의뢰 던전 클리어 0/5 사냥터 클리어 4/5' }
      if ($script:round.Bare -and $after -ge 0) { return $script:round.Bare }
      $count = $(if ($after -lt 0) { $script:round.First } elseif ($script:round.Low -and $after -lt $script:round.Low) { 0 } else { [Math]::Min(9, $script:round.First + [Math]::Floor($after / $script:round.Per)) })
      $otherQuest = '[주간 목표] 모험가 길드의 정기 의뢰 사냥터 클리어 12/20'      # '9/10' 이면 본체가 좁은 칸만 보고 채집 줄로 받음 (Test-LifeQuestFragments 의 ④)
      if ($script:round.Wide -and $after -ge 0 -and $after -lt $script:round.Wide -and $area -ne ($rgLifeQuestWide -join ',')) { return $otherQuest }
      if ($script:round.Reread -and $after -ge 0) { return $(if ((Get-PSCallStack)[1].FunctionName -eq 'Get-LifeQuestCountText') { $otherQuest } else { "채집 장소 탐색 $lifeTargetName 채집" }) }
      return "채집 장소 탐색 $lifeTargetName 채집 $(if ($script:round.ContainsKey('Text')) { $script:round.Text } else { "$count/10" })"
    }
    function Test-HomeEndEscHud { param($Game) return ((Get-DailyScreen) -in @('field', 'blank', 'gather')) }
    function Test-NpcGreetingScreen {
      param($Game)
      $screen = Get-DailyScreen
      if ($script:round.Lost -and $screen -eq 'greeting' -and -not $script:lossSent) {
        # 바꾸는 값은 진짜(Register-CaptureFailure)와 같게
        $script:lossSent = $true; $script:screenCaptureFailing = $true
        $script:captureFailSerial = 1 + [int]$script:captureFailSerial; $script:captureLossSerial = 1 + [int]$script:captureLossSerial
        [Console]::WriteLine('LOST')
        return $false
      }
      return ($screen -eq 'greeting' -or [bool]$script:round.Greeting)
    }
    function Get-GameRegionOcrWords {
      param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight)
      $screen = Get-DailyScreen; $area = "$ReferenceX,$ReferenceY,$RegionWidth,$RegionHeight"
      if ($area -eq ($rgEventSkip -join ',') -and $screen -in @('book', 'scene')) {
        $withBook = ($screen -eq 'book' -and -not $script:round.SkipOnly)
        [Console]::WriteLine("CORNER $(if ($withBook) { '출석부 ' })건너뛰기")
        if ($withBook) { @{ Text = '출석부'; X = 1152; Y = 67 } }
        @{ Text = '건너뛰기'; X = 1213; Y = 67 }
      }
      if ($area -eq ($rgStellaPickBtn -join ',') -and $screen -eq 'pick' -and -not $script:round.NoWord) { return @(@{ Text = 'Space'; X = 755; Y = 634 }, @{ Text = '스텔라'; X = 950; Y = 657 }, @{ Text = '픽'; X = 1000; Y = 657 }) }
      if ($area -eq ($rgEventCloseBtn -join ',') -and $screen -in @('event', 'window')) { return @(@{ Text = '자세히'; X = 200; Y = 640 }, @{ Text = '닫기'; X = 300; Y = 640 }) }
    }
    function Get-GameRegionCapture {
      # 두 가지를 뜹니다: 스텔라 픽 단추의 색(단추의 글자를 비켜난 그 칸을 뜰 때만 초록) · 오른쪽 위의 X (가는 두 줄이 기준 (1227,65) 한 점에서 만남 - 1272 그림에서 잰 자리)
      param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale)
      $screen = Get-DailyScreen; $markArea = ("$ReferenceX,$ReferenceY,$RegionWidth,$RegionHeight" -eq ($rgLifeCloseGlyph -join ',')); $marked = ($markArea -and $screen -in @('card', 'pick', 'window') -and -not $script:round.NoX)
      [Console]::WriteLine($(if ($markArea) { "XMARK $screen $(if ($marked) { '보임' } else { '안 보임' })" } else { "COLOR $ReferenceX,$ReferenceY" }))
      $patch = New-Object System.Drawing.Bitmap(($RegionWidth * $Scale), ($RegionHeight * $Scale)); $graphics = [System.Drawing.Graphics]::FromImage($patch)
      $graphics.Clear($(if ($screen -eq 'pick' -and "$ReferenceX,$ReferenceY,$RegionWidth,$RegionHeight" -eq '878,655,5,5') { [System.Drawing.Color]::FromArgb(15, 181, 116) } else { [System.Drawing.Color]::FromArgb(12, 14, 30) }))
      $graphics.Dispose()
      if ($marked) { for ($i = -12; $i -le 12; $i++) { $patch.SetPixel((31 + $i), (35 + $i), [System.Drawing.Color]::White); $patch.SetPixel((31 + $i), (35 - $i), [System.Drawing.Color]::White) } }
      return @{ Bitmap = $patch }
    }
    function Get-GameOcrText { param($Game) return $(if ((Get-DailyScreen) -in @('reward', 'cutoff', 'quest')) { '아이템을 누르면 상세 정보를 볼 수 있습니다 확인' } else { '' }) }
    function Find-GameTextPoint {
      param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [string]$SearchText)
      if ((Get-DailyScreen) -in @('reward', 'cutoff', 'quest') -and $SearchText -eq '확인') { return [pscustomobject]@{ X = 636; Y = 655 } }
    }
    # 팝업 정리는 본체 그대로 돕니다 (진행 불가 확인 → 구매 팝업 → 보상 화면 → …). 이 판에 안 뜨는 것만 대역입니다
    function Test-GameRestartPopup { param($Game) return $false }
    function Close-CoopMissionScreen { param($Game) return $false }
    function Close-CoopMissionBoardScreen { param($Game) return $false }
    function Close-NetworkUnstablePopup { param($Game) return $false }
    function Move-CursorOutsideGame { param($Game) }
    function Save-UnplayableScreenDiagnostics { param($Game, [string]$Context) }
    # 앞 창: 뒤에 있던 게임은 Focus-Game 이 불려야 앞으로 오고, 그 0.5초 사이에 손을 대거나 연결 끊김 창이 뜰 수 있습니다. 손을 뗄 때까지 기다린 뒤에는 사용자가 쓰던 창이 다시 앞입니다
    function Test-GameForeground { param($Game) return $script:gameFront }
    function Test-LifeQuestAreaCovered { param($Game) return $false }      # 뒤에 있어도 퀘스트 칸은 보임
    function Focus-Game {
      param($Game)
      [Console]::WriteLine('FOCUS'); $script:gameFront = $true; $script:focusCount++
      if ($script:focusCount -eq [int]$script:round.CutOnFocus -and (Get-DailyScreen) -eq 'reward') { $script:round.Screens[$script:screenIndex] = @('cutoff', 0) }
    }
    function Test-UserRecentlyActive { if (-not $script:gameFront -or $script:touchLeft -le 0) { return $false }; $script:touchLeft--; [Console]::WriteLine('TOUCH'); return $true }
    function Wait-UserYieldEnd { param($Game, [string]$Context) [Console]::WriteLine("YIELDWAIT $Context"); $script:gameFront = -not $script:round.Behind }
    function Send-DailyPress {
      # 누르기와 키가 모두 여기로 옵니다. $At = '기준 좌표' 또는 'key 번호'
      param([string]$At)
      $screen = Get-DailyScreen
      $closing = ($screen -in @('card', 'pick') -and $At -eq $(if ($script:round.NoX) { '1229,67' } else { '1227,65' }))
      if (-not $closing -and $At -cne $script:dailySpots[$screen]) { [Console]::WriteLine("WRONG $screen $At"); return }
      [Console]::WriteLine("PRESS $(if ($closing) { 'close' } else { $screen })")
      $script:pressedHere++
      if ($closing) { $script:screenIndex += $(if ($screen -eq 'card') { 2 } else { -1 }) }      # 고른 카드의 X 는 카드 석 장으로 돌아가고, 거기의 X 가 창을 닫음 (2026-11-16 로그)
      elseif ($script:round.Need -and $script:pressedHere -lt [int]$script:round.Need[$screen]) { return }
      else { $script:screenIndex++ }
      $script:pressedHere = 0; $script:screenFrom = Get-Date
    }
    function Click-GamePoint { param($Game, [int]$ReferenceX, [int]$ReferenceY) $script:lastClickPerformed = $true; $script:lastClickSkipReason = ''; Send-DailyPress "$ReferenceX,$ReferenceY" }
    function Click-ScreenPoint { param([int]$X, [int]$Y) $script:lastClickPerformed = $true; $script:lastClickSkipReason = ''; Send-DailyPress "$X,$Y" }
    function Press-KeyOnce { param([byte]$VirtualKey) $script:lastKeyPerformed = $true; $script:lastKeySkipReason = ''; Send-DailyPress "key $VirtualKey" }
    function Get-LifeQuestState {
      param($Game)
      $midway = Test-MidwayRead
      if ($script:focusCount -gt 0 -and $script:againLeft -gt 0) { $script:againLeft--; $script:gameFront = $false }
      [Console]::WriteLine("SEES $(Get-DailyScreen)")
      $state = Get-LifeQuestStateFromScreen -Game $Game
      if ($state -eq 'present') { $shownCount = [regex]::Match([string]$script:lifeQuestStateEvidence.Narrow, '\d+/\d+').Value; [Console]::WriteLine("SHOWN $(if ($shownCount) { $shownCount } else { '-' })$(if ($script:lifeQuestStateEvidence.Wide) { ' (넓은 칸)' })") }
      if ($midway) { $script:midCalls++ } else { $script:stateCalls++ }
      [Console]::WriteLine($(if ($midway) { "MID#$($script:midCalls)=$state" } else { "STATE#$($script:stateCalls)=$state" }))
      Start-Sleep -Milliseconds 500      # 판독에 드는 시간 (실기 로그의 회전 간격 약 3.5초)
      return $state
    }
  }
  { $_ -in @('mid-unknown', 'mid-capture-fail', 'mid-popup') } {
    # 쉬는 가운데의 판독: '모름' 은 버림 · 화면이 안 그려졌으면 이어 센 '없음' 을 비움 · 보인 바로 뒤에 팝업이 떠 회전을 되돌려도 비워 둠
    $script:useVirtualClock = $true
    $script:menuResults = @($true)
    $script:countSeq = @('9/10')
    $script:stateSeq = @('absent', 'absent') + @('present', 'present') + @('present') + @('absent', 'absent', 'absent')
    $script:stateTail = 'absent'
    $script:midSeq = $(switch ($Scenario) {
        'mid-unknown' { $script:stateSeq = @('unknown') + $script:stateSeq; @('unknown', 'unknown', 'unknown') }      # 맨 앞의 '모름' = 로딩 화면 (그 뒤의 3초에는 가운데서 안 읽음)
        'mid-capture-fail' { $script:captureRecoverAfterProbes = 1; @('absent', 'capture-fail') }
        'mid-popup' { @('absent', 'present+popup') }
      })
  }
  { $_ -like 'gone-*' } {
    # 옆에 둔 창에서 글을 쓰는 동안의 '없음' (2026-12-27 '다른 창' 점검). 상태 판독과 앞 창 확인은 본체 그대로이고, 화면은 가상 시계가 정합니다. 초 = 채집을 기다리기 시작한 때부터 (3초마다 읽음):
    #   Goal 목표 · First 처음 수 · Per 하나를 캐는 초(0 = 안 늚) · Gone 퀘스트가 사라지는 때 · Misread 퀘스트가 있는데 없다고 읽히는 때 · Until 4초부터 이때까지 옆 창에서 글을 씀 ·
    #   Side 그 창이 덮은 곳 (없음 = 안 덮음 / quest 퀘스트 칸 / slip 퀘스트 글은 가리지만 보는 점 다섯은 비낌 / all 게임 전체 - 읽는 입구가 걷힐 때까지 기다림 / none 옆 창을 안 씀) · RaiseFrom 이때 전에는 올려도 앞으로 안 나옴 ·
    #   Snow 그때(초)에 읽히는 글 @(좁은 칸, 넓은 칸)
    # 끊긴 것으로 보면 다시 하기의 메뉴가 세 번 모두 실패해 멈춥니다 (메뉴 1 + 3회 · exit 4)
    $script:useVirtualClock = $true
    $script:menuResults = @($true, $false, $false, $false)
    $script:stateSeq = @('absent', 'absent') + @('present', 'present')      # 시작 확인 둘 · 생성 확인 둘은 흉내. 그다음 판독부터 아래 화면을 봄
    $script:scene = $(switch ($Scenario) {
        'gone-typing-cut' { @{ Goal = 10; First = 3; Per = 0; Gone = 5; Until = 60 } }
        'gone-typing-done' { @{ Goal = 10; First = 9; Per = 0; Gone = 5; Until = 60 } }
        'gone-misread-100' { @{ Goal = 100; First = 93; Per = 3; Gone = 24; Until = 60; Misread = 6 } }
        'gone-misread-10' { @{ Goal = 10; First = 3; Per = 3; Gone = 24; Until = 60; Misread = 6 } }
        'gone-side-done' { @{ Goal = 10; First = 3; Per = 3; Gone = 24; Until = 60; Side = 'quest' } }
        'gone-side-slip' { @{ Goal = 10; First = 3; Per = 10; Gone = 73; Until = 30; Side = 'slip' } }
        'gone-slip-retry' { @{ Goal = 10; First = 8; Per = 40; Gone = 73; Until = 30; Side = 'slip'; RaiseFrom = 40 } }
        'gone-slip-stuck' { @{ Goal = 10; First = 8; Per = 40; Gone = 73; Until = 30; Side = 'slip'; RaiseFrom = 99999 } }
        'gone-covered' { @{ Goal = 10; First = 3; Per = 3; Gone = 24; Until = 60; Side = 'all' } }
        # 2026-12-29 '비늘 나무' 73/100 - 13:13:52 · 56 · 59 에 읽힌 글 그대로 (눈밭의 흰 글). 퀘스트는 87초에 다 캐고 사라집니다.
        # 8 은 첫 '없음' 뒤에 쉬는 가운데(7.5초)의 판독입니다 - 거기서도 깨진 것으로 두어야 뒤의 두 글이 읽힙니다
        'gone-snow' { @{ Goal = 100; First = 72; Per = 3; Gone = 87; Side = 'none'; Snow = @{ 6 = @('', 'XIXF들하자i칩\100•二0-구로.•스-0'); 8 = @('', 'XIXF들하자i칩\100•二0-구로.•스-0'); 9 = @('73/100', 'XIÄF타세73/100•二0-구로.')
              12 = @('제집7100-!생결육구명좋현|', 'EW•.H匐m7100가검은구명출현도아가기[주간목표]모험가길드의정기의뢰(기모험)卜길드의고난도심층공략016시간남음기가필요해') } } }
        # 그 퀘스트를 캐던 중에 시작함 - 첫 판독이 위의 둘째 글. 남은 27개를 10초에 하나씩 캐고 사라집니다 (기다리는 한도 3분보다 긺)
        'gone-snow-start' { @{ Goal = 100; First = 73; Per = 10; Gone = 273; Side = 'none'; Snow = @{ 3 = @('73/100', 'XIÄF타세73/100•二0-구로.') } } }
      })
    if ($null -eq $script:scene) { [Console]::WriteLine("FAIL 알 수 없는 시나리오: $Scenario"); exit 98 }
    if ($Scenario -eq 'gone-snow-start') { $script:stateSeq = @() }           # 시작 확인의 첫 판독부터 화면을 봄
    $script:gatherFrom = $null; $script:gameFront = $true; $script:sideOpened = $false
    $workerFile = Join-Path $projectRoot 'mabinogi_run_once.ps1'
    Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerFile -Names @('Confirm-LifeGameFront')))
    Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerFile -Names @('Get-LifeQuestState')) -replace '^function Get-LifeQuestState', 'function Get-LifeQuestStateFromScreen')
    function Get-GatherSeconds { if ($null -eq $script:gatherFrom) { return 0.0 }; return ((Get-Date) - $script:gatherFrom).TotalSeconds }
    function Test-GameForeground {
      param($Game)
      if (-not $script:sideOpened -and $script:scene.Side -ne 'none' -and (Get-GatherSeconds) -ge 4) { $script:sideOpened = $true; $script:gameFront = $false }   # 사용자가 옆 창을 누름
      return $script:gameFront
    }
    function Focus-Game { param($Game) $raiseAt = Get-GatherSeconds; [Console]::WriteLine('RAISE@{0:0.0}' -f $raiseAt); if ($raiseAt -ge [double]$script:scene.RaiseFrom) { $script:gameFront = $true } }
    function Test-LifeQuestAreaCovered { param($Game) return ($script:scene.Side -eq 'quest' -and -not (Test-GameForeground)) }
    function Test-HomeEndEscHud { param($Game) return $true }
    function Wait-UserYieldEnd {
      param($Game, [string]$Context)
      $leftMs = [int][Math]::Round(($script:scene.Until - (Get-GatherSeconds)) * 1000)
      if (-not $script:sideOpened -or $leftMs -le 0) { return }
      Start-Sleep -Milliseconds $leftMs
      $script:userYieldTotalMs = [double]$script:userYieldTotalMs + $leftMs
    }
    function Get-SceneCount { return ('{0}/{1}' -f [Math]::Min($script:scene.Goal - 1, $script:scene.First + $(if ($script:scene.Per) { [Math]::Floor(((Get-GatherSeconds) - 3) / $script:scene.Per) } else { 0 })), $script:scene.Goal) }
    function Get-LifeQuestCountText { param($Game) return (Get-SceneCount) }
    if ($script:scene.Snow) { Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerFile -Names @('Get-LifeQuestCountText'))) }   # 깨진 글에서 수를 읽는 것도 본체로
    function Get-GameRegionOcrText {
      param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale, $Engine)
      $front = Test-GameForeground
      if (-not $front -and $script:scene.Side -eq 'all') { Wait-UserYieldEnd; $script:scene.Side = '' }
      if (-not $front -and $script:scene.Side -in @('quest', 'slip')) { return 'mabinogi_gui.ps1 GroupBox Label CheckBox RadioButton commit' }
      $now = Get-GatherSeconds
      if ($now -ge $script:scene.Gone -or ($script:scene.Misread -and [Math]::Abs($now - $script:scene.Misread) -lt 1)) { return '[주간 목표] 모험가 길드의 정기 의뢰 던전 클리어 0/5 사냥터 클리어 4/5' }
      if ($script:scene.Snow -and $script:scene.Snow.ContainsKey([int]$now)) { return $script:scene.Snow[[int]$now][$(if ($RegionHeight -gt 100) { 1 } else { 0 })] }
      return "채집 장소 탐색 사과나무 채집 $(Get-SceneCount)"
    }
    function Get-LifeQuestState {
      param($Game)
      if (Test-MidwayRead) {
        $midState = $(if ($null -eq $script:gatherFrom) { 'absent' } else { Get-LifeQuestStateFromScreen -Game $Game })   # 화면을 보기 전(시작 확인)은 흉내
        [Console]::WriteLine("MID=$midState")
        return $midState
      }
      $script:stateCalls++
      if ($script:stateCalls -le $script:stateSeq.Count) { $state = [string]$script:stateSeq[$script:stateCalls - 1] }
      else {
        if ($null -eq $script:gatherFrom) { $script:gatherFrom = (Get-Date).AddSeconds(-3) }
        $state = Get-LifeQuestStateFromScreen -Game $Game
      }
      [Console]::WriteLine("STATE#$($script:stateCalls)=$state")
      return $state
    }
  }
  { $_ -in @('replay', 'replay-resume') } {
    # 1초마다 찍어 둔 실기 그림을 화면 대신 읽힙니다. 상태 · 수 판독은 본체 함수와 OCR 엔진 그대로이고, 가상 시계의 '지금' 에 찍힌 그림을 봅니다.
    # 시작 확인('없음' 둘)과 메뉴만 흉내이고, 생성 확인부터 끝을 정할 때까지는 그림이 정합니다. 두 번째 시작에 이르면(= 끊긴 것으로 보고 다시 하기) 77 로 끝냅니다
    # -resume = '노을 양' 을 캐던 중에 시작 - 시작 확인부터 그림이 정합니다. 메뉴를 열려고 하면(= 퀘스트가 없는 것으로 봄) 76 으로 끝냅니다
    $script:useVirtualClock = $true
    $lifeGatherWait = 3600            # 그림이 빠져 건너뛴 구간(캐는 도중 십여 분)을 '진행 없음'으로 보지 않게
    $script:menuResults = @($true)
    $replayResume = ($Scenario -eq 'replay-resume')
    if ($replayResume) {
      Invoke-Expression (Get-SourceAssignmentText -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') -Name '$lifeSkillMenuTable')
      $lifeSkillId = 'wool'; $lifeTargetName = '노을 양'
      function Invoke-LifeMenuSequence { param($Game, $SkillEntry, [string]$TargetName) [Console]::WriteLine('MENU-OPENED'); exit 76 }
    }
    Add-Type -AssemblyName System.Drawing
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
    [Windows.Graphics.Imaging.BitmapPixelFormat, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
    [Windows.Globalization.Language, Windows.Globalization, ContentType=WindowsRuntime] | Out-Null
    [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null
    [Windows.Media.Ocr.OcrResult, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null
    $asTaskMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() |
      Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 } | Select-Object -First 1
    $ocrKoreanEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('ko')))
    foreach ($definition in Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') `
        -Names @('Invoke-OcrOnBitmap', 'Await-WinRt', 'Get-LifeQuestCountText')) { Invoke-Expression $definition }
    $realStateText = [string](Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') -Names @('Get-LifeQuestState'))
    Invoke-Expression ($realStateText -replace '^function Get-LifeQuestState', 'function Get-LifeQuestStateFromFrame')
    Invoke-Expression (Get-SourceAssignmentText -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') -Name '$rgLifeQuestTracker')
    $replayDay = [datetime]'2026-12-25T00:00:00'
    # 이름이 'n_시분초_천분의일초' 인 그림만 씁니다 - 같은 폴더에 설명을 덧붙인 사본이 함께 있어도 되게
    $replayFrames = @(Get-ChildItem -LiteralPath $FrameDir -Filter 'n_*.png' | Where-Object { $_.BaseName -match '^n_\d{6}_\d{3}$' } | Sort-Object Name | ForEach-Object {
        @{ Path = $_.FullName; At = $replayDay + [datetime]::ParseExact($_.BaseName.Substring(2), 'HHmmss_fff', [System.Globalization.CultureInfo]::InvariantCulture).TimeOfDay } })
    # 시작 확인 두 번 사이의 3초를 미리 뺍니다 - 생성 확인이 -FrameFrom 의 그림부터 보게
    $script:virtualNow = $replayDay + [datetime]::ParseExact($FrameFrom, 'HHmmss', [System.Globalization.CultureInfo]::InvariantCulture).TimeOfDay - [timespan]::FromSeconds($(if ($replayResume) { 0 } else { 3 }))
    $script:replayIndex = 0
    $script:replayTexts = @{}         # 같은 그림의 같은 칸은 한 번만 읽습니다
    function Get-GameRegionOcrText {
      param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale = 3, $Engine)
      while ($replayIndex + 1 -lt $replayFrames.Count -and $replayFrames[$replayIndex + 1].At -le $script:virtualNow) { $script:replayIndex++ }
      # 그림이 5초 넘게 빠진 구간은 다음 그림이 찍힌 때로 건너뜁니다 (빠진 동안 마지막 그림 하나를 계속 보여 주면 실제로 없던 화면이 됨)
      if ($replayIndex + 1 -lt $replayFrames.Count -and ($script:virtualNow - $replayFrames[$replayIndex].At).TotalSeconds -gt 5) {
        $script:replayIndex++
        $script:virtualNow = $replayFrames[$replayIndex].At
      }
      $shown = $replayFrames[$replayIndex]
      $textKey = "$($shown.Path)|$ReferenceX,$ReferenceY,$RegionWidth,$RegionHeight,$Scale"
      if ($script:replayTexts.ContainsKey($textKey)) { return $script:replayTexts[$textKey] }
      $source = [System.Drawing.Bitmap]::FromFile($shown.Path)
      $crop = New-Object System.Drawing.Bitmap($RegionWidth, $RegionHeight)
      $scaled = New-Object System.Drawing.Bitmap(($RegionWidth * $Scale), ($RegionHeight * $Scale))
      try {
        # 워커의 화면 읽기와 같은 순서: 칸을 1:1 로 잘라 낸 뒤 배율만큼 키웁니다 (그림이 기준 크기 1272x717 이라 좌표 그대로)
        $cropGraphics = [System.Drawing.Graphics]::FromImage($crop)
        try { $cropGraphics.DrawImage($source, (New-Object System.Drawing.Rectangle(0, 0, $RegionWidth, $RegionHeight)), $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, [System.Drawing.GraphicsUnit]::Pixel) } finally { $cropGraphics.Dispose() }
        $scaledGraphics = [System.Drawing.Graphics]::FromImage($scaled)
        try {
          $scaledGraphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
          $scaledGraphics.DrawImage($crop, (New-Object System.Drawing.Rectangle(0, 0, ($RegionWidth * $Scale), ($RegionHeight * $Scale))),
            (New-Object System.Drawing.Rectangle(0, 0, $RegionWidth, $RegionHeight)), [System.Drawing.GraphicsUnit]::Pixel)
        } finally { $scaledGraphics.Dispose() }
        $script:replayTexts[$textKey] = [string](Invoke-OcrOnBitmap -Bitmap $scaled -Engine $ocrKoreanEngine).Text
      } finally { $source.Dispose(); $crop.Dispose(); $scaled.Dispose() }
      return $script:replayTexts[$textKey]
    }
    function Test-HomeEndEscHud { param($Game) return $true }     # 모두 필드 화면입니다
    function Get-LifeQuestState {
      param($Game)
      $script:stateCalls++
      if ($script:menuCalls -eq 0 -and -not $replayResume) { return 'absent' }      # 메뉴를 열기 전의 시작 확인
      $state = Get-LifeQuestStateFromFrame -Game $Game
      # 그림이 끝난 뒤를 마지막 그림으로 채우면 '없음' 세 번이 한 장에서 나올 수 있습니다 - 그런 재생은 78 로 끝냅니다
      if (($script:virtualNow - $replayFrames[$replayFrames.Count - 1].At).TotalSeconds -gt 2) { [Console]::WriteLine('FRAMES-RAN-OUT'); exit 78 }
      $script:virtualNow = $script:virtualNow.AddMilliseconds($(if ($replayResume) { 60 } else { 500 }))      # 판독에 드는 시간 (실기 로그의 회전 간격 - 캐는 중 약 3.5초 · 끝나기를 기다릴 때 3.06초)
      return $state
    }
    function Close-LifeOpenWindows {
      param($Game)
      $script:replayStarts = 1 + [int]$script:replayStarts
      if ($script:replayStarts -ge 2) { [Console]::WriteLine('SECOND-START'); exit 77 }
      return $false
    }
  }
  default {
    [Console]::WriteLine("FAIL 알 수 없는 시나리오: $Scenario")
    exit 98
  }
}

# 메인 흐름의 '생활' 갈래 본문(if 안쪽)을 본체 그대로 돌립니다 - 끊긴 판을 다시 시작하는 되풀이가 거기에 있습니다 (2026-12-25).
# 바깥 if 조건은 돌리지 않습니다 - 그 배선은 test_life_gather.ps1 이 본체 글자로 확인합니다
$lifeBranch = [regex]::Match([System.IO.File]::ReadAllText((Join-Path $projectRoot 'mabinogi_run_once.ps1')),
  "(?ms)^  if \(\`$mainCategory -eq 'life'\) \{\r?\n(.*?)^  \}")
if (-not $lifeBranch.Success) { [Console]::WriteLine('FAIL 본체에서 생활 갈래를 찾지 못함'); exit 98 }
$game = $null
Invoke-Expression $lifeBranch.Groups[1].Value
# 생활 갈래는 반드시 exit 로 끝나야 합니다 (여기 도달 = 계약 위반)
[Console]::WriteLine('RETURNED-WITHOUT-EXIT')
exit 99
