# 사용자 조작 양보 (v2.1.1 - 2026-08-16 신설) 진리표 + 배선 가드
# 배경: 자동화 중 사용자가 가방 확인 등으로 게임을 조작하면 커서 대피가 커서를 계속 뺏는
# 실사용 불편 제보. 실측(2026-08-16 오프라인): SetCursorPos 는 GetLastInputInfo.dwTime 을
# 갱신하지 않고 mouse_event/keybd_event 만 갱신 → 자기 주입 시각 기록으로 사용자 입력 구분.
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
foreach ($definition in Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') `
    -Names @('Get-TickDeltaMilliseconds', 'Test-UserInputContinuing', 'Test-UserInputBurstEnded', 'Test-UserInputNearSelfInput')) {
  Invoke-Expression $definition
}
$workerText = [IO.File]::ReadAllText((Join-Path $projectRoot 'mabinogi_run_once.ps1'))

function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -eq "$Expect") { "OK   {0}" -f $Name }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $Actual, $Expect; $script:fails++ }
}

# ── 부호 있는 tick 차 (사용자 입력 판별의 핵심 - 랩어라운드 오인 방지) ──
Assert-Case '틱차: 100ms 뒤 → +100' (Get-TickDeltaMilliseconds -From 1000 -To 1100) 100
Assert-Case '틱차: 100ms 전 → -100 (기존 elapsed 헬퍼는 +42.9억으로 오인 - 주입 직후 dwTime 이 기준보다 과거인 실제 상황)' `
  (Get-TickDeltaMilliseconds -From 1100 -To 1000) (-100)
Assert-Case '틱차: 같은 tick → 0' (Get-TickDeltaMilliseconds -From 5000 -To 5000) 0
Assert-Case '틱차: 랩 통과 미래 (4294967290 → 10) → +16' (Get-TickDeltaMilliseconds -From 4294967290 -To 10) 16
Assert-Case '틱차: 랩 통과 과거 (10 → 4294967290) → -16' (Get-TickDeltaMilliseconds -From 10 -To 4294967290) (-16)

# ── 지속 확인 순수부 (2026-09-08 실측: 자기 클릭 뒤 ~100ms 단발 커서 이벤트 / 자동출발 뒤 게임 커서 워프
#    4건/92ms 가 '사용자'로 분류돼 매 회차 양보 1초 오발동 - 실제 이동은 2~4초에 51~52건 연속) ──
Assert-Case '지속: 확정 조작 없음(0) → 연장 아님(재확인 필요)' (Test-UserInputContinuing -Candidate 5000 -ConfirmedTick 0 -IdleMs 2500) $false
Assert-Case '지속: 확정 1초 뒤 후보 → 연장(재확인 없이 인정)' (Test-UserInputContinuing -Candidate 6000 -ConfirmedTick 5000 -IdleMs 2500) $true
Assert-Case '지속: 확정 3초 뒤 후보 → 연장 아님(유휴 뒤 재개 = 재확인)' (Test-UserInputContinuing -Candidate 8000 -ConfirmedTick 5000 -IdleMs 2500) $false
Assert-Case '지속: 랩어라운드 후보(4294967290 → 10) 도 연장' (Test-UserInputContinuing -Candidate 10 -ConfirmedTick 4294967290 -IdleMs 2500) $true
# 흡수 대상 창: 우리 주입 뒤 2.5초 안의 후보만 (반박 검토 major - 그 밖의 '이동 후 정지' 조작은 예전 2.5초 보호 유지)
Assert-Case '여파 창: 클릭 뒤 100ms 후보 → 지속 확인 대상' (Test-UserInputNearSelfInput -Candidate 5100 -SelfTick 5000 -WindowMs 2500) $true
Assert-Case '여파 창: Space 뒤 1.7초 후보(실측 게임 워프) → 대상' (Test-UserInputNearSelfInput -Candidate 6700 -SelfTick 5000 -WindowMs 2500) $true
Assert-Case '여파 창: 주입 뒤 4초 후보(사용자 조작) → 대상 아님(바로 확정)' (Test-UserInputNearSelfInput -Candidate 9000 -SelfTick 5000 -WindowMs 2500) $false
Assert-Case '여파 창: 후보가 주입보다 과거(주입 직전 보존된 사용자 입력) → 대상 아님(Codex P1)' (Test-UserInputNearSelfInput -Candidate 4900 -SelfTick 5000 -WindowMs 2500) $false
Assert-Case '여파 창: 후보 = 주입 시각 → 대상 아님(하한 0 배타)' (Test-UserInputNearSelfInput -Candidate 5000 -SelfTick 5000 -WindowMs 2500) $false
# 재확인 2창: **진전이 전혀 없을 때만** 흡수 (Codex P2 - 둘째 창에서 조작을 시작한 사용자를 놓치지 않음)
Assert-Case '재확인: 두 창 모두 진전 없음 → 끝난 묶음(흡수)' (Test-UserInputBurstEnded -Candidate 5000 -RecheckDw1 5000 -RecheckDw2 5000) $true
Assert-Case '재확인: 첫 창 진전 → 사용자(흡수 안 함)' (Test-UserInputBurstEnded -Candidate 5000 -RecheckDw1 5200 -RecheckDw2 5200) $false
Assert-Case '재확인: 첫 창 없음, 둘째 창 진전 → 사용자(둘째 창 시작 조작 보호)' (Test-UserInputBurstEnded -Candidate 5000 -RecheckDw1 5000 -RecheckDw2 5600) $false
Assert-Case '재확인: 두 창 모두 진전 → 사용자' (Test-UserInputBurstEnded -Candidate 5000 -RecheckDw1 5200 -RecheckDw2 5600) $false
Assert-Case '재확인: dwTime 이 후보보다 과거(틱 해상도 겹침) → 끝난 묶음' (Test-UserInputBurstEnded -Candidate 5000 -RecheckDw1 4990 -RecheckDw2 4990) $true

# ── 배선 가드 (워커) ──
Assert-Case '배선: 양보 상태 변수 3종 초기화' `
  (($workerText -match '(?m)^\$script:lastSelfInputTick = \[uint32\]0') -and
   ($workerText -match '(?m)^\$script:lastUserInputTick = \[uint32\]0') -and
   ($workerText -match '(?m)^\$script:lastYieldClickNoticeTick = \[uint32\]0')) 'True'
# 주입 4곳(클릭/ALT 전면화/범용 키/생활 드래그) 전부: 직전 관측 + 직후 자기 시각 기록.
# 하나라도 빠지면 그 주입이 dwTime 을 덮어 이후 판별이 전부 '사용자'로 오인됩니다.
# 2026-09-25 +1: 클릭 함수의 SetCursorPos 확인 직후 (커서 이동 되돌림이 사용자 후보로 잡혀 자기 클릭 뒤 매번 양보하던 실기 2·3 관측) → 5곳
# 2026-12-23 시즌3: 어비스 던전 목록 끌기(Invoke-AbyssListDrag)가 자기 입력 표시 둘(커서를 옮긴 뒤 · 뗀 뒤)과 누르기 전 관측 하나를 더함
# 2026-12-27 '다른 창': 누르기 바로 앞에서 가려져 물러나며 커서를 되돌린 뒤 하나 (Undo-ClickApproach)
Assert-Case '배선: 주입 직후 Register-SelfInput 9곳 (09-25 밤 +1: 커서 대피 SetCursorPos - 실기 5 창 밖 즉시 확정 양보 5건 · 12-27 +1: 커서 되돌리기)' `
  ([regex]::Matches($workerText, '(?m)^\s+Register-SelfInput\b').Count) 9
Assert-Case '배선: 커서 대피(Move-CursorOutsideGame)는 SetCursorPos 성공 직후 자기 입력 등록 (기준점 갱신만으로는 창 밖 즉시 확정 양보)' `
  ([bool]($workerText -match '(?s)if \(-not \[HoneyNogiInput\]::SetCursorPos\(\[int\]\$park\.X, \[int\]\$park\.Y\)\) \{\s*\r?\n\s*throw "SetCursorPos 실패[^\r\n]*\r?\n\s*\}\s*\r?\n(?:\s*#[^\r\n]*\r?\n)*\s*Register-SelfInput\s*\r?\n')) $true
# 2026-12-27 '다른 창': 게임이 다시 보인 뒤 다시 찍기 전에 한 번 (Wait-GameUncoveredForRead)
# 2026-12-27 '원격 끊김': 본체로 넘어온 뒤 창을 살펴보기 앞과 뒤에 하나씩 (Invoke-WindowFitAfterHandover)
Assert-Case '배선: 주입 직전 관측(Update-UserInputObservation) 5곳 + 판별 내 1곳 + 다시 보인 뒤 1곳 + 창을 살펴보는 앞뒤 2곳' `
  ([regex]::Matches($workerText, '(?m)^\s+Update-UserInputObservation\b').Count) 9
# v2.1.7: 50ms 조건 뒤에 '흡수 tick 이하 재후보 금지' 조건이 -and 로 붙음
Assert-Case '배선: 판별 여유 50ms + 유휴 기본 2500ms' `
  (($workerText -match '-gt 50 -and\r?\n\s+\(\$script:lastAbsorbedInputTick[^\r\n]*\)\) \{\r?\n\s+\$script:lastUserInputTick = \[uint32\]\$observedInfo\.dwTime') -and
   ($workerText -match '\[int\]\$IdleMs = 2500')) 'True'
# 양보 루프: 커서가 게임 위 + 사용자 활동 중일 때만, 상한 없음 (Codex: 조작 중 상한 도달로
# 커서를 뺏으면 요청을 정면으로 깸 - 손을 떼거나 커서가 게임 밖으로 나가면 즉시 풀림)
Assert-Case '배선: 대피 진입부 양보 루프 (게임 위 + 최근 입력)' `
  ([bool]($workerText -match 'while \(\(Test-CursorOverGame -Game \$Game\) -and \(Test-UserRecentlyActive\)\)')) 'True'
Assert-Case '배선: 양보 루프에 시간 상한 없음' `
  ([bool]($workerText -match '\$userYieldClock\.Elapsed\.TotalSeconds -g[et]')) 'False'
# v2.1.7: 안내에 입력 종류($script:lastUserInputKind - '마우스 이동'/'키/버튼 입력')를 표기 (2026-09-08 사용자
# 지적 "꿀비 자기 클릭에 양보하는 것 같다" - 채팅 타이핑 등 키보드 입력도 조작으로 잡히는 것을 로그로 구분)
Assert-Case '배선: 양보 시작/재개 안내 로그 (입력 종류 표기)' `
  (($workerText.Contains('사용자 입력 감지($($script:lastUserInputKind)) - 조작이 끝날 때까지 자동화를 잠시 양보합니다')) -and
   ($workerText.Contains('사용자 조작이 끝나 자동화를 재개합니다 (양보 {0}초)'))) 'True'
Assert-Case '배선: 입력 종류 추정 - 관측 커서 기준점 갱신 2곳(관측/자기 주입 - 대피 이동은 09-25 밤부터 Register-SelfInput 경유)' `
  ([regex]::Matches($workerText, '(?m)^\s+Update-ObservedCursor\b').Count) 2
Assert-Case '배선: 입력 종류는 커서 이동 여부로 분기' `
  (($workerText.Contains("`$script:lastUserInputKind = '마우스 이동'")) -and ($workerText.Contains("`$script:lastUserInputKind = '키/버튼 입력'"))) 'True'
# 지속 확인 배선: 새 후보(확정과 다름) → 연장 아니면 350ms 재확인 → 단발이면 기준 시각을 그 이벤트로 옮기고
# 사용자 기록을 확정값으로 되돌림 (같은 dwTime 이 다시 후보가 되지 않음), 지속이면 확정 갱신
Assert-Case '배선: 새 후보 3단 판정(연장 / 창 밖 즉시 확정 / 여파 창 안 2창 재확인) + 흡수는 주입 시각 불변·흡수 tick 기록' `
  (($workerText -match 'if \(\$script:lastUserInputTick -ne \$script:userInputConfirmedTick\) \{') -and
   ($workerText -match 'elseif \(-not \(Test-UserInputNearSelfInput -Candidate \$candidate -SelfTick \$script:lastSelfInputTick -WindowMs 2500\)\) \{') -and
   ($workerText -match 'Start-Sleep -Milliseconds 350\s+\$recheckDw1 = Get-LastInputTick\s+Start-Sleep -Milliseconds 350\s+\$recheckDw2 = Get-LastInputTick') -and
   ($workerText -match '\$script:lastAbsorbedInputTick = \$candidate\s+\$script:lastUserInputTick = \$script:userInputConfirmedTick') -and
   ($workerText -notmatch '\$script:lastSelfInputTick = \$candidate') -and
   ($workerText -match '\$script:userInputConfirmedTick = \$script:lastUserInputTick')) 'True'
Assert-Case '배선: 흡수 tick 이하의 dwTime 은 재후보 금지(관측부) + 주입 시각은 Register-SelfInput 만 갱신' `
  (($workerText -match 'lastAbsorbedInputTick -eq \[uint32\]0 -or \(Get-TickDeltaMilliseconds -From \$script:lastAbsorbedInputTick') -and
   ([regex]::Matches($workerText, '(?m)^\s*\$script:lastSelfInputTick = ').Count -eq 3)) 'True'   # 선언 + 첫 호출 초기화 + Register-SelfInput (흡수 경로에서는 대입 금지)
Assert-Case '배선: 새 주입(Register-SelfInput)이 흡수 tick 초기화 (24.86일 부호 반전 방지 - Codex P3)' `
  ([bool]($workerText -match '\$script:lastSelfInputTick = \[HoneyNogiInput\]::GetTickCount\(\)\r?\n\s+\$script:lastAbsorbedInputTick = \[uint32\]0\r?\n\s+Update-ObservedCursor')) 'True'
Assert-Case '배선: 지속 확인 상태 변수 3종 초기화' `
  (($workerText -match '(?m)^\$script:userInputConfirmedTick = \[uint32\]0') -and ($workerText -match '(?m)^\$script:inputDiagNoticeTick = \[uint32\]0') -and
   ($workerText -match '(?m)^\$script:lastAbsorbedInputTick = \[uint32\]0')) 'True'
Assert-Case '배선: 판정 진단 로그(분기명 + now/후보/확정/재확인/흡수) 3분기' `
  (([regex]::Matches($workerText, "Write-UserInputDiag -Branch '흡수'").Count -eq 1) -and
   ($workerText -match "Write-UserInputDiag -Branch \`$diagBranch") -and
   ($workerText.Contains("[진단] 입력 판정 {0}: now {1} / 후보 {2} / 확정 {3} / 재확인1 {4} / 재확인2 {5} / 흡수 {6}"))) 'True'
# 클릭 취소 게이트: 조작 중에는 기다리지 않고 이번 클릭을 버림 (Codex 조건 - 판독과 클릭
# 사이에 화면이 바뀌었을 수 있어 옛 좌표 클릭 금지. lastClickPerformed=false 계약 재사용)
# v2.1.6: false 초기화와 게이트 사이에 생략 원인 메타 초기화($lastClickSkipReason = '')가
# 끼어듦 - 주석과 그 초기화 줄만 허용 (계약 = 게이트가 초기화 직후라는 순서 불변)
# 2026-12-27 '다른 창': 초기화 바로 뒤에 가려짐 확인과 물림(기다린 뒤 첫 클릭 한 번 건너뜀)이 이 차례로 끼어듦 - 셋 다 커서를 옮기기 전입니다
$clickFlat = (Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') -Names @('Click-ScreenPoint')))) -replace '\s+', ' '
$clickHead = '$script:lastClickPerformed = $false $script:lastClickSkipReason = '''' $script:lastClickSkipDetail = '''' if (Test-InputBlockedByCover) { return } if ($script:clickHoldAfterWait) { '
Assert-Case '배선: Click-ScreenPoint 는 메타 초기화 → 가려짐 → 물림 → 사용자 조작 취소 차례 (커서를 옮기기 전)' `
  ([bool]($clickFlat -match ('^function Click-ScreenPoint \{ param\([^)]*\) ' + [regex]::Escape($clickHead) + '[^{}]*return \} if \(Test-UserRecentlyActive\) \{'))) 'True'
# 2026-09-09 계약 변경(실기 실측): 생활 드래그는 '건너뛰기'가 아니라 **대기**입니다.
# 건너뛰기만 하면 호출부가 그 회전의 예산을 그대로 소모해, 목록이 한 칸도 안 움직인 채
# 탐색 12스텝이 6초 만에 소진되고 '대상 미발견' 조건부 정지가 났습니다 (20:46 실기).
# 상세 진리표는 tests/test_life_scroll_yield.ps1 (본체 실행 + 변이 검증). 2026-12-27 부터 게임이 가려진 때도 같은 게이트에서 기다립니다.
Assert-Case '배선: 생활 드래그는 조작 중이거나 가려졌으면 **대기**(건너뛰기 아님) + 양보 표시' `
  (($workerText -match 'if \(\(Test-UserRecentlyActive\) -or \(Test-GameCovered -Game \$Game\)\) \{[\s\S]{0,300}?Wait-UserYieldEnd -Game \$Game -Context ''채집 목록 스크롤''[\s\S]{0,300}?\$script:lifeScrollYielded = \$true') -and
   (-not $workerText.Contains('목록 스크롤: 사용자 마우스 조작 감지로 건너뜀'))) 'True'

# ── 두 장부 · 두 번호 · 1분 시계 (진짜 함수 + 가짜 입력 형) - 2026-12-27 '다른 창이 게임을 가릴 때 기다리기' 설계 3.2 · 4.1 ──
# 총 장부(userYieldTotalMs)는 마감을 늦추고 손댐 장부(userTouchTotalMs)는 '그사이 사용자가 무언가 했을 수 있나' 를 답합니다. 손을 대서 기다린 두 곳은 둘을 같은 만큼 올려야 합니다.
# 1분 시계(lastSeenInputTick)는 사람이 손을 댄 마지막 때이고, 2.5초 시계가 짧은 입력을 자기 입력 여파로 버려도 남습니다. 가짜 시각만 흐르고 실제 입력은 보내지 않습니다
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class HoneyNogiInput {
  public struct POINT { public int X; public int Y; }
  [StructLayout(LayoutKind.Sequential)]
  public struct LASTINPUTINFO { public uint cbSize; public uint dwTime; }
  public static uint Now = 0, LastInput = 0;
  public static uint GetTickCount() { return Now; }
  public static bool GetLastInputInfo(ref LASTINPUTINFO info) { info.dwTime = LastInput; return true; }
  public static bool GetCursorPos(out POINT point) { point.X = 5; point.Y = 5; return true; }
  public static IntPtr WindowFromPoint(POINT point) { return IntPtr.Zero; }
}
public class FakeStopwatch {   // 기다린 시간을 같은 가짜 시각으로 잽니다 - 진짜 시계면 몇 ms 라 두 장부가 같은지 볼 수 없음
  private long start = 0, stopped = -1;
  public static FakeStopwatch StartNew() { FakeStopwatch clock = new FakeStopwatch(); clock.start = HoneyNogiInput.Now; return clock; }
  public void Stop() { if (stopped < 0) { stopped = HoneyNogiInput.Now; } }
  public TimeSpan Elapsed { get { return TimeSpan.FromMilliseconds((stopped < 0 ? HoneyNogiInput.Now : stopped) - start); } }
}
'@
$swappedClocks = 0
foreach ($definition in Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') -Names @('Get-TickElapsedMilliseconds', 'Get-LastInputTick', 'Update-UserInputObservation',
    'Update-ObservedCursor', 'Register-SelfInput', 'Write-UserInputDiag', 'Test-UserRecentlyActive', 'Get-RaiseIdleSeconds', 'Test-CoverUnseen', 'Get-WaitTimeText', 'Wait-GameUsable', 'Wait-UserYieldEnd',
    'Move-CursorOutsideGame', 'Register-CaptureFailure')) {
  $swappedClocks += [regex]::Matches($definition, '\[System\.Diagnostics\.Stopwatch\]::StartNew\(\)').Count
  Invoke-Expression $definition.Replace('[System.Diagnostics.Stopwatch]::StartNew()', '[FakeStopwatch]::StartNew()')
}
Assert-Case '준비: 기다리는 두 곳의 시계를 가짜로 바꿈' $swappedClocks 2
function Get-GameCoverState { param($Game) return @{ Kind = 'clear'; State = 0; Blocks = $false; GameIsForeground = $true; Windows = @() } }   # 여기서는 안 가려진 때만 - 가려진 때는 test_cover_wait
function Write-RunLog { param([string]$Message) }
function Start-Sleep { param([int]$Milliseconds = 0, [int]$Seconds = 0) [HoneyNogiInput]::Now += [uint32]($Milliseconds + $Seconds * 1000) }
function Test-SafeStopDuringCaptureFail { }
function Get-KoreanObjectParticle { param([string]$Word) return '을' }
function Get-CaptureFailInfo { param([string]$GameWindowIssue) return @{ Cause = 'copyFailed'; Message = '모의 실패' } }
function Test-CursorOverGame { param($Game) return $true }
function Reset-InputWorld {
  # 시작 버튼을 누른 때 90000 · 워커가 입력을 처음 본 때 100000 (밀리초)
  [HoneyNogiInput]::Now = 100000; [HoneyNogiInput]::LastInput = 90000
  $script:lastSelfInputTick = [uint32]0; $script:lastUserInputTick = [uint32]0; $script:userInputConfirmedTick = [uint32]0; $script:lastAbsorbedInputTick = [uint32]0
  $script:inputDiagNoticeTick = [uint32]0; $script:lastObservedCursor = $null; $script:lastUserInputKind = ''; $script:lastSeenInputTick = [uint32]0; $script:startInputTick = [uint32]0
  $script:userYieldTotalMs = [double]500; $script:userTouchTotalMs = [double]500
  Update-UserInputObservation
}
function Get-ClockText { return '2.5초 {0} · 1분 {1} · 시작 {2}' -f $script:lastUserInputTick, $script:lastSeenInputTick, $script:startInputTick }
Reset-InputWorld
Assert-Case '시계: 처음 볼 때는 Windows 마지막 입력 시각만 받아 둠 (시작 버튼은 조작이 아님)' (Get-ClockText) '2.5초 0 · 1분 0 · 시작 90000'
[HoneyNogiInput]::LastInput = 103000; [HoneyNogiInput]::Now = 103100
Update-UserInputObservation
Assert-Case '시계: 사람의 입력은 두 시계에 같은 시각으로 · 시작 시각은 그대로' (Get-ClockText) '2.5초 103000 · 1분 103000 · 시작 90000'
[HoneyNogiInput]::Now = 110000; Register-SelfInput; [HoneyNogiInput]::LastInput = 110000; [HoneyNogiInput]::Now = 110200
Update-UserInputObservation
Assert-Case '시계: 우리가 보낸 입력은 어느 시계도 옮기지 않음' (Get-ClockText) '2.5초 103000 · 1분 103000 · 시작 90000'
Reset-InputWorld
[HoneyNogiInput]::Now = 110000; Register-SelfInput; [HoneyNogiInput]::LastInput = 110100; [HoneyNogiInput]::Now = 110200
$absorbedActive = Test-UserRecentlyActive
Assert-Case '시계: 우리 입력 바로 뒤의 짧은 입력을 2.5초 시계는 버리지만 1분 시계에는 남음' ('{0} · {1}' -f $absorbedActive, (Get-ClockText)) 'False · 2.5초 0 · 1분 110100 · 시작 90000'
function Get-LedgerText { return '총 +{0} · 손댐 +{1}' -f ([double]$script:userYieldTotalMs - 500), ([double]$script:userTouchTotalMs - 500) }
Reset-InputWorld
[HoneyNogiInput]::LastInput = 120000; [HoneyNogiInput]::Now = 120100
$yieldOutput = @(Wait-UserYieldEnd -Game $null -Context '시험')
Assert-Case '장부: 조작이 끝나길 기다린 시간은 두 장부에 같은 만큼 (아무 값도 안 내보냄)' ('{0} · 내보낸 값 {1}개' -f (Get-LedgerText), $yieldOutput.Count) '총 +3000 · 손댐 +3000 · 내보낸 값 0개'   # 1초마다 봄 - 손을 뗀 지 2.5초가 지난 첫 확인은 3초째
Reset-InputWorld
[HoneyNogiInput]::LastInput = 120000; [HoneyNogiInput]::Now = 120100
Move-CursorOutsideGame -Game $null | Out-Null
Assert-Case '장부: 커서를 빼기 전에 기다린 시간도 두 장부에 같은 만큼' (Get-LedgerText) '총 +2500 · 손댐 +2500'   # 0.5초마다 봄
Reset-InputWorld
Wait-UserYieldEnd -Game $null -Context '시험'; Move-CursorOutsideGame -Game $null | Out-Null
Assert-Case '장부: 조작이 없어 안 기다렸으면 두 장부 그대로' ('{0}/{1}' -f $script:userYieldTotalMs, $script:userTouchTotalMs) '500/500'
$script:screenCaptureFailing = $false; $script:captureFailSerial = 3; $script:captureLossSerial = 1; $script:captureFailMessage = $null; $script:captureFailCause = $null; $script:captureFailingSince = $null
Register-CaptureFailure; Register-CaptureFailure
Assert-Case '번호: 화면이 안 찍힐 때마다 판독 번호와 끊김 번호가 하나씩 함께 오름' ('{0}/{1}' -f $script:captureFailSerial, $script:captureLossSerial) '5/3'

exit $fails
