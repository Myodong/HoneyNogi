# '파티 찾기' 클릭의 사용자 조작 양보 계약 (2026-09-10 Codex 설계 합의 + 구현 리뷰)
#
# 배경: 던전·사냥터의 '파티 찾기'는 전송 확인 없이 한 번만 누르고 로그도 클릭 **전에** 남겼다.
# 조작으로 클릭이 생략되면 매칭이 시작되지 않은 채 매칭/입장 대기(기본 300초)를 다 태우고
# throw → 오류 종료였다 (2026-09-09 전수 감사. 사냥터는 matching 기본값이 '파티찾기'라 기본 경로).
#
# 계약 3가지 (Codex 가 회귀 핵심 단언으로 지정):
#   ① 취소 뒤 재판독 - 기다린 다음 화면을 다시 읽고, 조건이 맞을 때만 누른다
#   ② 실제 전송 뒤 추가 클릭 0회 - 매칭이 시작된 뒤 같은 자리를 다시 누르면 매칭 취소가 될 수 있다
#   ③ 화면이 확인되지 않으면 추가 클릭 금지, 관측으로 넘긴다
# 던전 전용: '구역' 단독으로는 부족하다 - 그사이 토글이 켜졌을 수 있고, 버튼이 넓은 '입장하기' 하나뿐인 화면이면
#   같은 자리를 눌러 혼자 들어간다 (그런 화면은 워커 Test-DgPartyFindButtonVisible 주석). 토글 off 확정을 함께 요구한다.
#
# ★ 캡처 실패 경계 (2026-09-10 Codex 구현 리뷰가 잡은 실결함 2건):
#   P1) 판독 **도중** 캡처가 끊기면 빈 값이 나오는데, 그걸 '화면이 바뀌었다'로 확정하고
#       break 하면 화면이 곧 돌아와 옵션 화면이 그대로여도 재클릭 루프를 이미 빠져나온 뒤라
#       클릭 0회로 300초를 태우고 오류로 끝난다.
#   P2) 재판독 표시를 블록 **진입 즉시** 지우면, 동결 continue 뒤 사용자가 유휴가 됐을 때
#       다음 회전이 재판독을 통째로 건너뛰고 **캡처 실패 플래그가 참인 채로 클릭**한다.
#   → 첫 버전 테스트는 캡처 플래그를 항상 정상으로 둬서 이 둘을 놓쳤다. 스텁을 시퀀스 기반으로
#     바꿔 '판독 도중 실패 / 복구 탐침 여러 번 / 복구 후 소스 없음'을 직접 모형화한다.
#
# 루프 본문은 소스에서 그대로 잘라 실행한다 (사본 재구현 금지 - 진리표 계약).
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerText = [IO.File]::ReadAllText((Join-Path $projectRoot 'mabinogi_run_once.ps1'))

function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -eq "$Expect") { "OK   {0}" -f $Name }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $Actual, $Expect; $script:fails++ }
}

function Get-LoopBlock {
  param([string]$SentVar)
  $pattern = '(?s)( *\$' + $SentVar + ' = \$false\r?\n.*?\r?\n    \})\r?\n    Start-Sleep -Milliseconds 1200'
  $m = [regex]::Match($script:workerText, $pattern)
  if (-not $m.Success) { throw "루프 본문을 소스에서 찾지 못했습니다: $SentVar" }
  # 고리 안의 정지(exit 4)는 이 시험까지 끝내므로 예외로 바꿔 돌립니다. 다른 exit 가 남으면 멈춥니다 (exit 0 이면 통과로 세어짐)
  $block = [scriptblock]::Create(($m.Groups[1].Value -replace '(?m)^(\s*)exit 4\s*$', "`$1throw 'EXIT4'"))
  if (@($block.Ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count -gt 0) {
    throw "루프 본문에 exit 4 가 아닌 정지가 있습니다: $SentVar"
  }
  return $block
}
$dgLoop = Get-LoopBlock -SentVar 'dgPartyFindSent'
$htLoop = Get-LoopBlock -SentVar 'htPartyFindSent'

$Game = $null
# 누르는 자리는 워커의 값을 그대로 씁니다 (사본을 두면 자리를 옮겨도 이 시험이 모름 - 2026-12-23)
$partyFindAssign = [regex]::Match($workerText, '(?m)^\$ptDgPartyFind\s*=\s*(@\(\d+, \d+\))')
if (-not $partyFindAssign.Success) { throw '워커에서 파티 찾기 자리를 찾지 못했습니다' }
$ptDgPartyFind = Invoke-Expression $partyFindAssign.Groups[1].Value
$enterButtonAssign = [regex]::Match($workerText, '(?m)^\$rgDgEnterBtn\s*=\s*@\(Get-ConfigValue \$config @\([^)]*\) (@\(\d+, \d+, \d+, \d+\))\)')
if (-not $enterButtonAssign.Success) { throw '워커에서 아래 버튼 줄을 읽는 칸을 찾지 못했습니다' }
$rgDgEnterBtn = Invoke-Expression $enterButtonAssign.Groups[1].Value
$ocrKoreanEngine = 'ko-engine'

# ══════════ 글자 확인 함수 (2026-12-23) ══════════
# 버튼이 그 자리까지 넓은 '입장하기' 하나뿐인 옵션 화면이 있어('다시 하기'로 돌아온 화면 · 재화가 모자란데 소탕이 켜진 화면) 자리만 보고
# 누르면 혼자 들어갑니다. 글자는 그림에서 읽힌 그대로입니다.
# 실제 그림은 test_dg_season3_offline 이 봅니다.
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') -Names @('Test-DgPartyFindButtonVisible')))
function Get-GameRegionOcrText {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale, $Engine)
  $script:buttonReads += , ("$ReferenceX,$ReferenceY,$RegionWidth,$RegionHeight/$Scale/$Engine/$([object]::ReferenceEquals($Game, $buttonGame))")
  return [string]$script:buttonTexts[$script:buttonReads.Count - 1]
}
$buttonGame = [System.Diagnostics.Process]::GetCurrentProcess()
$readAt3 = '660,620,520,70/3/ko-engine/True'; $readAt2 = '660,620,520,70/2/ko-engine/True'
foreach ($case in @(
    @{ N = '두 버튼 화면'; T = @('파티찾기Space(㉦10)입장하기'); E = "True / $readAt3" },
    @{ N = '글자 사이가 벌어져도 (소탕 끔)'; T = @('.재도전 Space 파 티 찾 기 입장하기'); E = "True / $readAt3" },
    @{ N = "'파티'만 읽혀도"; T = @('파티칮가'); E = "True / $readAt3" },
    @{ N = "'찾기'만 읽혀도"; T = @('까티찾기'); E = "True / $readAt3" },
    @{ N = '배율 3 에서 깨지면 배율 2 로 한 번 더'; T = @('까F/尠/Pace', '파티찾기'); E = "True / $readAt3 $readAt2" },
    @{ N = '넓은 입장하기 하나뿐이면 없음'; T = @('Space이자6\7`', '입장하기'); E = "False / $readAt3 $readAt2" },
    @{ N = '빈 판독이면 없음'; T = @('', ''); E = "False / $readAt3 $readAt2" })) {
  $script:buttonReads = @(); $script:buttonTexts = @($case.T)
  $buttonVisible = Test-DgPartyFindButtonVisible -Game $buttonGame
  Assert-Case "글자 확인: $($case.N)" ('{0} / {1}' -f $buttonVisible, ($script:buttonReads -join ' ')) $case.E
}

$script:contentTag = '[던전]'
function Write-RunLog { param([string]$Message) $script:logs += $Message }
function Focus-Game { param($Game) $script:order += 'focus' }
function Start-Sleep { param([int]$Seconds, [int]$Milliseconds) $script:order += "sleep$($Seconds * 1000 + $Milliseconds)" }
function Test-SafeStopDuringCaptureFail { $script:safeStopCalls++ }
function Move-CursorOutsideGame {
  param($Game)
  $script:parkCalls++; $script:order += 'park'
  if ($script:parkCalls -eq $script:parkYieldAt) { $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 3000; $script:userTouchTotalMs = [double]$script:userTouchTotalMs + 3000 }   # 커서를 빼다 조작이 끝나길 기다린 회전
}
function Wait-UserYieldEnd { param($Game, [string]$Context = '자동화') $script:waitCalls++ }
function Test-UserRecentlyActive {
  param([int]$IdleMs = 2500)
  $i = $script:activeCalls; $script:activeCalls++
  if ($i -lt $script:activeSeq.Count) { return [bool]$script:activeSeq[$i] }
  return $false
}
function Click-GamePoint {
  param($Game, $ReferenceX, $ReferenceY)
  $i = $script:clickCalls; $script:clickCalls++; $script:order += "click($ReferenceX,$ReferenceY)"
  # 캡처 실패 플래그가 참인 채로 클릭하면 안 됩니다 (Codex 구현 리뷰 P2 의 직접 증거)
  if ($script:screenCaptureFailing) { $script:clickedWhileFailing++ }
  $r = if ($i -lt $script:clickSeq.Count) { [string]$script:clickSeq[$i] } else { 'ok' }
  $script:lastClickPerformed = ($r -eq 'ok')
  $script:lastClickSkipReason = $(if ($r -eq 'ok') { '' } else { $r })
}
# 판독 스텁: 회차별로 '판독값 + 그 판독 도중의 캡처 실패 여부'를 주입합니다.
# 시퀀스가 소진되면 스칼라 기본값을 쓰고 플래그는 건드리지 않습니다 (기존 케이스 보존).
function Step-ReadSeq {
  param([object[]]$Seq, [int]$Index)
  if ($Index -lt $Seq.Count) { return $Seq[$Index] }
  return $null
}
function Read-DgTitleText {
  param($Game)
  $i = $script:titleCalls; $script:titleCalls++
  $e = Step-ReadSeq -Seq $script:titleSeq -Index $i
  if ($null -ne $e) {
    $script:screenCaptureFailing = [bool]$e.Fail
    return [string]$e.Text
  }
  $script:screenCaptureFailing = $false   # 기본 판독 = 성공 (Register-CaptureSuccess 계약)
  return [string]$script:titleValue
}
function Find-DgChanceTogglePoint {
  param($Game)
  $i = $script:togglePointCalls; $script:togglePointCalls++
  $e = Step-ReadSeq -Seq $script:togglePointSeq -Index $i
  if ($null -ne $e) {
    $script:screenCaptureFailing = [bool]$e.Fail
    return $(if ([bool]$e.Found) { @{ X = 1136; Y = 443 } } else { $null })
  }
  $script:screenCaptureFailing = $false   # 기본 판독 = 성공 (Register-CaptureSuccess 계약)
  return $(if ($script:togglePointFound) { @{ X = 1136; Y = 443 } } else { $null })
}
function Get-ChanceToggleState {
  # ★ 2026-09-10 Codex 정정: 실제 Get-ChanceToggleState 는 Get-GamePixel 직접 픽셀 판독이라
  #   Register-CaptureSuccess 를 부르지 않습니다 - **캡처 플래그를 갱신하지 않습니다**.
  #   (원본 실행 확인: 플래그 참 + 픽셀 성공 → 'off' 이면서 플래그 참 유지 / 플래그 거짓 +
  #    픽셀 예외 → 'unknown' 이면서 플래그 거짓 유지). 픽셀 판독 실패는 'unknown' 으로 모형화하고,
  #   '판독 중 캡처 실패'는 앵커 OCR(togglePointSeq) 쪽으로 주입해야 합니다.
  param($Game, $Point)
  $i = $script:toggleCalls; $script:toggleCalls++
  $e = Step-ReadSeq -Seq $script:toggleSeq -Index $i
  if ($null -ne $e) { return [string]$e.State }
  return [string]$script:toggleValue
}
function Test-DgPartyFindButtonVisible {
  # 위에서 따로 본 글자 확인의 대역: 회차별로 '보임 여부 + 그 판독 도중의 캡처 실패 여부'를 주입합니다. 차례가 끝나면 늘 보임
  param($Game)
  $i = $script:visibleCalls; $script:visibleCalls++; $script:order += 'text'
  if ($i -gt 50) { throw 'LOOP' }
  $e = Step-ReadSeq -Seq $script:visibleSeq -Index $i
  if ($null -ne $e) {
    if ($e.Fail -or $e.Blink) { $script:captureFailSerial++; $script:captureLossSerial++ }   # Blink = 배율 3 은 못 찍고 배율 2 에서 돌아온 회전
    $script:screenCaptureFailing = [bool]$e.Fail
    return [bool]$e.Visible
  }
  $script:screenCaptureFailing = $false
  return $true
}
function Save-DgCardDiagnostics { param($Game, [string]$Tag, $Region, $AltRegion, [string]$Label) $script:diagTags += $Tag }
function Find-HtEntryButtonPoint {
  param($Game)
  $i = $script:htButtonCalls; $script:htButtonCalls++
  $e = Step-ReadSeq -Seq $script:htSeq -Index $i
  if ($null -ne $e) {
    $script:screenCaptureFailing = [bool]$e.Fail
    return $(if ([bool]$e.Found) { @{ X = 900; Y = 650 } } else { $null })
  }
  $script:screenCaptureFailing = $false   # 기본 판독 = 성공 (Register-CaptureSuccess 계약)
  return $(if ($script:htButtonFound) { @{ X = 900; Y = 650 } } else { $null })
}

function Reset-Sim {
  param([object[]]$Active = @(), [object[]]$Clicks = @())
  $script:activeSeq = $Active; $script:clickSeq = $Clicks
  $script:activeCalls = 0; $script:clickCalls = 0
  $script:waitCalls = 0; $script:parkCalls = 0; $script:safeStopCalls = 0
  $script:titleCalls = 0; $script:toggleCalls = 0; $script:togglePointCalls = 0; $script:htButtonCalls = 0
  $script:clickedWhileFailing = 0
  $script:titleSeq = @(); $script:toggleSeq = @(); $script:togglePointSeq = @(); $script:htSeq = @()
  $script:visibleSeq = @(); $script:visibleCalls = 0; $script:captureFailSerial = 7; $script:order = @(); $script:logs = @(); $script:diagTags = @()
  $script:parkYieldAt = 0; $script:userYieldTotalMs = [double]4000; $script:userTouchTotalMs = [double]0
  $script:screenCaptureFailing = $false
  $script:titleValue = '허상의 정박지 2층 2구역'
  $script:togglePointFound = $true; $script:toggleValue = 'off'
  $script:htButtonFound = $true
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''
}

# ══════════ 던전 ══════════
Reset-Sim -Active @($false) -Clicks @('ok')
. $dgLoop
Assert-Case '던전: 조작 없으면 클릭 1회로 전송 확정' ('{0}/{1}' -f $script:clickCalls, $dgPartyFindSent) '1/True'
Assert-Case '던전: 전송됐으면 대기·재판독을 하지 않는다' ('{0}/{1}' -f $script:waitCalls, $script:titleCalls) '0/0'

Reset-Sim -Active @($false, $false) -Clicks @('user-active', 'ok')
. $dgLoop
Assert-Case '던전: 조작 취소 → 기다렸다가 다시 눌러 전송 (클릭 2회)' ('{0}/{1}' -f $script:clickCalls, $dgPartyFindSent) '2/True'
Assert-Case '던전: 취소 뒤 반드시 기다린다' $script:waitCalls 1
# 대피 3 = 첫 글자 확인 앞 · 취소 뒤 재확인 앞 · 다시 누르기 앞 글자 확인 앞 (2026-12-23 글자 확인을 넣기 전에는 재확인 앞 1)
Assert-Case '던전: 취소 뒤 반드시 재판독한다 (대피 + 제목 + 토글 + 글자)' ('{0}/{1}/{2}/{3}' -f $script:parkCalls, $script:titleCalls, $script:toggleCalls, $script:visibleCalls) '3/1/1/2'

Reset-Sim -Active @($false, $false) -Clicks @('user-active', 'ok')
$script:titleValue = '허상의 정박지'
. $dgLoop
Assert-Case '던전: 옵션 화면이 확인되지 않으면 다시 누르지 않는다 (클릭 1회에서 멈춤)' ('{0}/{1}' -f $script:clickCalls, $dgPartyFindSent) '1/False'

Reset-Sim -Active @($false, $false) -Clicks @('user-active', 'ok')
$script:toggleValue = 'on'
. $dgLoop
Assert-Case "던전: 토글이 'on' 이면 그 자리가 '입장하기'라 누르지 않는다" ('{0}/{1}' -f $script:clickCalls, $dgPartyFindSent) '1/False'

Reset-Sim -Active @($false, $false) -Clicks @('user-active', 'ok')
$script:toggleValue = 'unknown'
. $dgLoop
Assert-Case "던전: 토글이 'unknown' 이어도 누르지 않는다 (off 확정 요구)" $script:clickCalls 1

Reset-Sim -Active @($false, $false) -Clicks @('user-active', 'ok')
$script:togglePointFound = $false
. $dgLoop
Assert-Case '던전: 토글 앵커를 못 찾으면 누르지 않는다 (고정점 폴백 금지 계약)' $script:clickCalls 1

Reset-Sim -Active @($false) -Clicks @('cursor-not-ready')
. $dgLoop
Assert-Case '던전: 커서 미확인이면 재시도하지 않고 관측으로 넘긴다' ('{0}/{1}' -f $script:clickCalls, $dgPartyFindSent) '1/False'

# ── 캡처 실패 경계 (Codex 구현 리뷰 P1) ──
# 제목 판독 **도중** 캡처가 끊김 → 빈 값. 이걸 '화면이 바뀌었다'로 확정하면 안 된다.
# 다음 회전에 복구되면 옵션 화면이 그대로이므로 눌러야 한다.
Reset-Sim -Active @($false, $false, $false) -Clicks @('user-active', 'ok')
$script:titleSeq = @(
  @{ Text = ''; Fail = $true },                              # 1회 판독 도중 실패
  @{ Text = '허상의 정박지 2층 2구역'; Fail = $false },        # 동결 분기의 복구 탐침 = 복구
  @{ Text = '허상의 정박지 2층 2구역'; Fail = $false })        # 재판독 - 옵션 화면 그대로
. $dgLoop
Assert-Case '던전: 제목 판독 도중 캡처 실패는 화면 변경이 아니다 (복구 후 눌러야 함)' `
  ('{0}/{1}' -f $script:clickCalls, $dgPartyFindSent) '2/True'
Assert-Case '던전: 캡처 실패 중에는 클릭하지 않는다' $script:clickedWhileFailing 0

# 토글 **앵커 OCR** 판독 도중 캡처 실패도 같은 계약 (상태 판독은 픽셀이라 플래그를 안 건드립니다)
Reset-Sim -Active @($false, $false, $false) -Clicks @('user-active', 'ok')
$script:togglePointSeq = @(
  @{ Found = $false; Fail = $true },                         # 앵커 OCR 도중 실패
  @{ Found = $true; Fail = $false })                         # 재판독 - 앵커 정상
. $dgLoop
Assert-Case '던전: 토글 앵커 OCR 도중 캡처 실패도 미확정으로 다룬다 (관측으로 새지 않음)' `
  ('{0}/{1}' -f $script:clickCalls, $dgPartyFindSent) '2/True'
Assert-Case '던전: 그때도 캡처 실패 중 클릭 0회' $script:clickedWhileFailing 0

# 픽셀 판독 실패는 캡처 플래그가 아니라 'unknown' 으로 나타납니다 - off 확정 요구에 걸려 관측으로
Reset-Sim -Active @($false, $false) -Clicks @('user-active', 'ok')
$script:toggleSeq = @(@{ State = 'unknown' })
. $dgLoop
Assert-Case '던전: 픽셀 판독 실패(unknown)는 off 확정 요구에 걸려 누르지 않는다' `
  ('{0}/{1}' -f $script:clickCalls, $dgPartyFindSent) '1/False'

# ── 동결 continue 뒤 재판독 우회 금지 (Codex 구현 리뷰 P2) ──
# 진입 시 이미 캡처 실패 + 사용자는 곧 유휴. 복구 탐침이 2회 필요한 경우.
Reset-Sim -Active @($true, $false, $false, $false) -Clicks @('ok')
$script:screenCaptureFailing = $true
$script:titleSeq = @(
  @{ Text = ''; Fail = $true },                              # 동결 탐침 1 - 아직 실패
  @{ Text = ''; Fail = $false },                             # 동결 탐침 2 - 복구
  @{ Text = '허상의 정박지 2층 2구역'; Fail = $false })        # 재판독 - 검증 통과
. $dgLoop
Assert-Case '던전: 동결 continue 뒤에도 재판독을 건너뛰지 않는다 (탐침 2회 필요)' `
  ('{0}/{1}' -f $script:clickCalls, $dgPartyFindSent) '1/True'
Assert-Case '던전: 동결 중 클릭 0회 + 안전 중지 확인 2회' `
  ('{0}/{1}' -f $script:clickedWhileFailing, $script:safeStopCalls) '0/2'

# 복구했는데 소스 화면이 없으면 → 그때는 관측으로 (클릭 금지)
Reset-Sim -Active @($true, $false, $false) -Clicks @('ok')
$script:screenCaptureFailing = $true
$script:titleSeq = @(
  @{ Text = ''; Fail = $false },                             # 동결 탐침 - 복구
  @{ Text = '허상의 정박지'; Fail = $false })                  # 재판독 - '구역' 없음
. $dgLoop
Assert-Case '던전: 복구 후 소스 화면이 없으면 누르지 않는다' ('{0}/{1}' -f $script:clickCalls, $dgPartyFindSent) '0/False'

# ── '파티 찾기' 글자가 읽힐 때만 누름 (2026-12-23) ──
$miss = @{ Visible = $false; Fail = $false }; $seen = @{ Visible = $true; Fail = $false }; $cut = @{ Visible = $false; Fail = $true }
$blink = @{ Visible = $false; Fail = $false; Blink = $true }
function Invoke-VisibleCase {
  param([object[]]$Visible, [object[]]$Active = @(), [object[]]$Clicks = @('ok'), [object[]]$Title = @(), [int]$ParkYieldAt = 0, [string]$Toggle = 'off')
  Reset-Sim -Active $Active -Clicks $Clicks
  $script:visibleSeq = $Visible; $script:titleSeq = $Title; $script:parkYieldAt = $ParkYieldAt; $script:toggleValue = $Toggle
  $end = '이어 감'
  try { . $dgLoop } catch { $end = $_.Exception.Message }
  return ('{0} / 누름 {1} / 글자 {2} / 전송 {3}' -f $end, $script:clickCalls, $script:visibleCalls, $dgPartyFindSent)
}
[void](Invoke-VisibleCase -Visible @(, $seen))
Assert-Case '던전 글자: 게임을 앞에 두고 커서를 치운 뒤 글자를 읽고, 그다음에 그 자리를 누름' ($script:order -join ' ') "focus park text click($($ptDgPartyFind -join ','))"
Assert-Case '던전 글자: 네 번 모두 안 보이면 한 번도 누르지 않고 정지' (Invoke-VisibleCase -Visible $miss, $miss, $miss, $miss) 'EXIT4 / 누름 0 / 글자 4 / 전송 False'
Assert-Case '던전 글자: 그때 그림 한 장과 까닭' ("$($script:diagTags -join ',') / $($script:logs -join ' | ')") ("party-find / [완료] '파티 찾기' 버튼이 보이지 않습니다 - " +
  "그 자리가 '입장하기'면 혼자 들어가게 되어, 누르지 않고 정지합니다. 화면을 확인하고 다시 시작해 주세요.")
Assert-Case '던전 글자: 늦게 보이면 그때 한 번 누름' (Invoke-VisibleCase -Visible $miss, $miss, $miss, $seen) '이어 감 / 누름 1 / 글자 4 / 전송 True'
Assert-Case '던전 글자: 판독 도중 캡처 실패는 세지 않음 (안 보임 3 + 실패 2 + 보임)' (Invoke-VisibleCase -Visible $miss, $cut, $miss, $cut, $miss, $seen) '이어 감 / 누름 1 / 글자 6 / 전송 True'
Assert-Case '던전 글자: 안 보이면 0.9초, 캡처가 끊기면 2초 쉬고 다시' (@($script:order | Where-Object { $_ -like 'sleep*' }) -join ' ') 'sleep900 sleep2000 sleep900 sleep2000 sleep900'
Assert-Case '던전 글자: 그 실패마다 안전 검사 · 복구 확인 · 제목과 토글 재확인' ('안전 {0} · 제목 {1} · 토글 {2} · 실패 중 누름 {3}' -f $script:safeStopCalls, $script:titleCalls, $script:toggleCalls, $script:clickedWhileFailing) `
  '안전 2 · 제목 4 · 토글 2 · 실패 중 누름 0'
Assert-Case '던전 글자: 판독 도중 끊겼다 돌아온 회전도 세지 않음 (안 보임 3 + 그런 회전 2 + 보임)' (Invoke-VisibleCase -Visible $miss, $blink, $miss, $blink, $miss, $seen) '이어 감 / 누름 1 / 글자 6 / 전송 True'
Assert-Case '던전 글자: 그런 회전마다 제목과 토글 재확인' ('제목 {0} · 토글 {1}' -f $script:titleCalls, $script:toggleCalls) '제목 2 · 토글 2'
$blinkSeen = @{ Visible = $true; Fail = $false; Blink = $true }
Assert-Case '던전 글자: 배율 3 에서 끊기고 2 에서 읽힌 회전은 보였어도 누르지 않고 다시 확인한 뒤 누름' (Invoke-VisibleCase -Visible $blinkSeen, $seen) '이어 감 / 누름 1 / 글자 2 / 전송 True'
Assert-Case '던전 글자: 그 회전은 버리고 제목 · 토글을 본 뒤 글자를 새로 읽음' ('{0} / 제목 {1} · 토글 {2}' -f ($script:order -join ' '), $script:titleCalls, $script:toggleCalls) "focus park text park focus park text click($($ptDgPartyFind -join ',')) / 제목 1 · 토글 1"
Assert-Case '던전 글자: 캡처가 돌아왔는데 옵션 화면이 아니면 누르지 않고 입장을 지켜봄' `
  (Invoke-VisibleCase -Visible @(, $cut) -Title @{ Text = ''; Fail = $false }, @{ Text = '허상의 정박지'; Fail = $false }) '이어 감 / 누름 0 / 글자 1 / 전송 False'
# 조작이 없었는데도 이 길로 오므로 '양보 후' 라고 적지 않습니다
Assert-Case '던전 글자: 그때 적는 까닭 (조작을 기다린 것이 아님)' ('{0} / {1}' -f $script:waitCalls, ($script:logs -join ' | ')) `
  "1 / [던전] 다시 확인했을 때 옵션 화면이 보이지 않습니다 - '파티 찾기'를 다시 누르지 않고 입장 여부를 관측합니다"
# 조작 판독 차례: 서두 · 글자를 읽은 뒤. 거기서 조작을 봤으면 서두에서 이미 손을 뗐더라도 제목과 토글부터 다시 봅니다
Assert-Case '던전 글자: 판독 도중 조작한 것은 세지 않고 양보한 뒤 다시 봄' (Invoke-VisibleCase -Visible $miss, $miss, $miss, $miss, $seen -Active $false, $true) '이어 감 / 누름 1 / 글자 5 / 전송 True'
Assert-Case '던전 글자: 그때 양보 1 · 제목과 토글 재확인' ('{0} / {1} / {2}' -f $script:waitCalls, $script:titleCalls, $script:toggleCalls) '1 / 1 / 1'
Assert-Case '던전 글자: 글자가 보였어도 판독 도중 조작했으면 그 판독으로 누르지 않고 다시 확인' (Invoke-VisibleCase -Visible $seen, $seen -Active $false, $true) '이어 감 / 누름 1 / 글자 2 / 전송 True'
Assert-Case '던전 글자: 그때도 양보 1 · 제목과 토글 재확인' ('{0} / {1} / {2}' -f $script:waitCalls, $script:titleCalls, $script:toggleCalls) '1 / 1 / 1'
Assert-Case '던전 글자: 커서를 빼다 조작이 끝나길 기다렸으면 글자를 읽기 앞에 제목과 토글부터 다시 봄' (Invoke-VisibleCase -Visible @(, $seen) -ParkYieldAt 1) '이어 감 / 누름 1 / 글자 1 / 전송 True'
Assert-Case '던전 글자: 그때 글자보다 제목 · 토글을 먼저 봄' ('{0} / 제목 {1} · 토글 {2}' -f ($script:order -join ' '), $script:titleCalls, $script:toggleCalls) "focus park park focus park text click($($ptDgPartyFind -join ',')) / 제목 1 · 토글 1"
Assert-Case "던전 글자: 그사이 '우연한 만남'이 켜졌으면 누르지 않음" (Invoke-VisibleCase -Visible @(, $seen) -ParkYieldAt 1 -Toggle 'on') '이어 감 / 누름 0 / 글자 0 / 전송 False'
Assert-Case '던전 글자: 조작으로 못 눌렀으면 글자부터 새로 읽고 다시 누름' (Invoke-VisibleCase -Visible $seen, $miss, $seen -Clicks 'user-active', 'ok') '이어 감 / 누름 2 / 글자 3 / 전송 True'

# ══════════ 사냥터 ══════════
Reset-Sim -Active @($false) -Clicks @('ok')
. $htLoop
Assert-Case '사냥터: 조작 없으면 클릭 1회로 전송 확정' ('{0}/{1}' -f $script:clickCalls, $htPartyFindSent) '1/True'
Assert-Case '사냥터: 전송됐으면 첫 화면을 다시 읽지 않는다 (추가 클릭 0회)' $script:htButtonCalls 0

Reset-Sim -Active @($false, $false) -Clicks @('user-active', 'ok')
. $htLoop
Assert-Case '사냥터: 조작 취소 → 기다렸다가 첫 화면 확인 후 재클릭' ('{0}/{1}' -f $script:clickCalls, $htPartyFindSent) '2/True'
Assert-Case '사냥터: 취소 뒤 대기 + 대피 + 첫 화면 재판독' ('{0}/{1}/{2}' -f $script:waitCalls, $script:parkCalls, $script:htButtonCalls) '1/1/1'

Reset-Sim -Active @($false, $false) -Clicks @('user-active', 'ok')
$script:htButtonFound = $false
. $htLoop
Assert-Case '사냥터: 첫 화면이 확인되지 않으면 다시 누르지 않는다 (관측으로)' ('{0}/{1}' -f $script:clickCalls, $htPartyFindSent) '1/False'

Reset-Sim -Active @($false) -Clicks @('cursor-not-ready')
. $htLoop
Assert-Case '사냥터: 커서 미확인이면 재시도하지 않는다' ('{0}/{1}' -f $script:clickCalls, $htPartyFindSent) '1/False'

# 캡처 실패 경계
Reset-Sim -Active @($false, $false, $false) -Clicks @('user-active', 'ok')
$script:htSeq = @(
  @{ Found = $false; Fail = $true },                         # 판독 도중 실패 ($null)
  @{ Found = $true; Fail = $false },                         # 동결 탐침 - 복구
  @{ Found = $true; Fail = $false })                         # 재판독 - 첫 화면 그대로
. $htLoop
Assert-Case '사냥터: 버튼 판독 도중 캡처 실패는 화면 변경이 아니다' ('{0}/{1}' -f $script:clickCalls, $htPartyFindSent) '2/True'
Assert-Case '사냥터: 캡처 실패 중 클릭 0회' $script:clickedWhileFailing 0

Reset-Sim -Active @($true, $false, $false, $false) -Clicks @('ok')
$script:screenCaptureFailing = $true
$script:htSeq = @(
  @{ Found = $false; Fail = $true },                         # 동결 탐침 1 - 아직 실패
  @{ Found = $false; Fail = $false },                        # 동결 탐침 2 - 복구
  @{ Found = $true; Fail = $false })                         # 재판독 - 검증 통과
. $htLoop
Assert-Case '사냥터: 동결 continue 뒤에도 재판독을 건너뛰지 않는다' ('{0}/{1}' -f $script:clickCalls, $htPartyFindSent) '1/True'
Assert-Case '사냥터: 동결 중 클릭 0회 + 안전 중지 확인 2회' ('{0}/{1}' -f $script:clickedWhileFailing, $script:safeStopCalls) '0/2'

# ── 배선 가드: 로그 정직화 + 생활 잔존 창 계약 ──
Assert-Case '배선: 던전 파티찾기 로그가 전송 확인 뒤로 옮겨졌다' `
  ([bool]($workerText -match "\`$dgPartyFindSent = \`$true[\s\S]{0,200}?'파티 찾기' 클릭 - 파티 매칭을 기다립니다")) 'True'
Assert-Case '배선: 사냥터도 동일' `
  ([bool]($workerText -match "\`$htPartyFindSent = \`$true[\s\S]{0,200}?'파티 찾기' 클릭 - 파티 매칭을 기다립니다")) 'True'
Assert-Case '배선: 생활 잔존 창 X 닫기도 조작 취소를 회전 미계상으로 돌린다' `
  ([bool]($workerText -match "Invoke-LifeWindowCloseClick -Game \`$Game[\s\S]{0,1200}?if \(-not \`$script:lastClickPerformed -and \`$script:lastClickSkipReason -eq 'user-active'\) \{[\s\S]{0,300}?\`$script:lifeMenuYielded = \`$true[\s\S]{0,300}?return \`$false")) 'True'
# 미검출만으로 '화면이 바뀌었다'고 단정하지 않습니다 (Codex P3 - 문구는 '확인되지 않습니다')
Assert-Case '배선: 미검출 로그가 화면 변경을 단정하지 않는다' `
  ((-not $workerText.Contains("양보 중 옵션 화면을 벗어났습니다")) -and
   (-not $workerText.Contains("양보 중 첫 화면이 바뀌었습니다"))) 'True'

if ($fails -gt 0) { "실패 $fails 건"; exit 1 }
'전부 통과'
exit 0
