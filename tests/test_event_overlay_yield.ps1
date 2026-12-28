# 출석·공지 팝업 넘기기(Clear-EventOverlay)의 사용자 조작 양보 계약 (2026-09-11)
#
# 실측 09-10 23:51: 조작으로 생략된 클릭이 '클릭' 로그를 남기고 시도 횟수를 소모했습니다.
# 시도 횟수는 예산(20)·격상 문턱(6)·X 후보 인덱스 세 가지로 쓰이고, X 후보 첫 좌표는
# 던전 우상단 X 와 겹쳐 던전을 닫고 필드로 나간 실사고가 있는 자리입니다.
#
# 여기서 고정하는 계약 (설계 합의):
#   클릭 전송 → 시도 소모 + 로그 / user-active 생략 → 미소모 + 로그 없음 + 기다림 /
#   cursor-not-ready → 기존대로 소모 / Space 전송 → 소모 / 헬퍼가 양보 후 $false → 폴백 안 탐
#   12. 시작 시도 수 · 쓴 시도 수 공개 (2026-11-22 사망 퇴장 설계 v1.4 ~ v1.6): -StartAttempt 이어 가기(0~20 · 격상 차례 유지) / 공개 시점 = 입력 전 throw 는
#       안 셈 · 꼬리 throw 는 셈 / 갈래 안 캡처 실패 + 입력 0 → 미소모(실패 뒤 커서 미확인 · 클릭 · Space 는 셈) / 시작 값을 넘기는 호출부는 사망 퇴장 1곳
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$root = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $root 'mabinogi_run_once.ps1'

# 운영 함수를 소스에서 그대로 추출합니다 (사본 재구현 금지).
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @(
    'Clear-EventOverlay', 'Invoke-EventSkipOrConfirm')) {
  Invoke-Expression $definition
}

$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ($Actual -eq $Expected) { "OK   $Name" }
  else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }
}
$game = Get-Process -Id $PID

# 이 시험은 두 함수를 같은 프로세스에서 실물로 돌립니다 - 안에 exit 가 생기면 시험이 그 코드로 끝나 FAIL 줄 없이 통과로 보일 수 있음(러너는 종료 코드 · FAIL 줄만 봄).
#   그래서 실물을 처음 부르기 전(여기)에 단언합니다 (11-23 사전 리뷰 - 9월부터 있던 빈틈. 사망 퇴장 시험 §0 과 같은 꼴)
$overlayExitAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
$overlayExitCounts = foreach ($exitCheckName in @('Clear-EventOverlay', 'Invoke-EventSkipOrConfirm')) {
  $exitCheckFunction = $overlayExitAst.Find({ param($node) ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and ($node.Name -eq $exitCheckName) }, $true)
  if ($null -ne $exitCheckFunction) { @($exitCheckFunction.FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count } else { '없음' }
}
Check-Equal '구조: 실물로 돌리는 두 함수(정리 · 건너뛰기/확인) 안 exit 0건' (@($overlayExitCounts) -join ' · ') '0 · 0'

# ── 화면 모형: 팝업은 상태이고, **실제로 전송된 클릭으로만** 사라집니다 ─────────────
# 'known' = 자동화가 아는 화면 / 'notice' = 공지 보드 / 'stella' = 스텔라 픽 1단계 /
# 'reward' = 출석 완료(Space) / 'unknown' = 아무것도 못 알아보는 화면
$script:screen = 'known'
$script:clicks = 0
$script:yieldWaits = 0
$script:logs = @()
$script:lastClickPerformed = $false
$script:lastClickSkipReason = ''
$script:screenCaptureFailing = $false
$script:userYieldTotalMs = [double]0; $script:userTouchTotalMs = [double]0

# 영역·좌표 상수 (값은 무의미 - 스텁이 이름으로 구분)
$rgStellaTitle = @(1,1,1,1); $rgStellaPickBtn = @(2,2,2,2); $rgEventTodayOff = @(3,3,3,3)
$rgEventCloseBtn = @(4,4,4,4); $rgNoticeBoardTabs = @(5,5,5,5); $rgNpcDialogue = @(6,6,6,6)
$rgEventSkip = @(7,7,7,7); $rgEventReward = @(8,8,8,8); $rgEventConfirm = @(9,9,9,9)
$ptStellaCard = @(640,420); $ptStellaClose = @(1229,67)
$ptClearCenter = @(636,358); $ocrKoreanEngine = $null

function Write-RunLog { param([string]$Message) $script:logs += $Message }
function Focus-Game { param($Game) }
function Start-Sleep { param([int]$Milliseconds, [int]$Seconds) }
function Test-SafeStopDuringCaptureFail {}
function Test-KnownScreen { param($Game) $script:screen -eq 'known' }
function Close-GhostRegisterPrompt { param($Game, $LogPrefix) $false }
function Close-CoopMissionBoardScreen { param($Game, $LogPrefix) $false }
function Close-NetworkUnstablePopup { param($Game, $LogPrefix) $false }
function Close-WeeklyCoopResetPopup { param($Game, $LogPrefix) $false }

function Get-GameRegionOcrText {
  param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine)
  switch ($ReferenceX) {
    1 { if ($script:screen -eq 'stella') { return '오늘의스텔라픽' }; return '' }
    8 { if ($script:screen -eq 'reward') { return '지원품이지급되었습니다' }; return '' }
    6 { return '' }   # 말풍선 없음 → 알 수 없는 화면은 격상 경로
  }
  return ''
}
function Find-GameTextPoint {
  param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $SearchText)
  if ($ReferenceX -eq 5 -and $script:screen -eq 'notice') { return [pscustomobject]@{ X = 1092; Y = 135 } }
  return $null
}

# 시퀀스는 인덱스로 소비 (소진 후 기본값으로 - 무한 루프 방지, 09-10 교훈)
$script:userActiveSeq = @(); $script:userActiveIdx = 0
$script:sendSeq = @();       $script:sendIdx = 0
function Test-UserRecentlyActive {
  if ($script:userActiveIdx -lt $script:userActiveSeq.Count) {
    $v = $script:userActiveSeq[$script:userActiveIdx]; $script:userActiveIdx++; return $v
  }
  return $false
}
function Wait-UserYieldEnd { param($Game, $Context) $script:yieldWaits++; $script:userYieldTotalMs += 3000; $script:userTouchTotalMs += 3000 }

# 클릭 스텁: 시퀀스로 전송/생략 사유를 정합니다. 'sent' | 'user-active' | 'cursor-not-ready'
function Invoke-ClickModel {
  $result = 'sent'
  if ($script:sendIdx -lt $script:sendSeq.Count) { $result = $script:sendSeq[$script:sendIdx]; $script:sendIdx++ }
  $script:lastClickPerformed = ($result -eq 'sent')
  $script:lastClickSkipReason = if ($result -eq 'sent') { '' } else { $result }
  if ($result -eq 'sent') { $script:clicks++; $script:screen = 'known' }   # 실제 전송으로만 닫힘
}
function Click-GamePoint { param($Game, $ReferenceX, $ReferenceY) Invoke-ClickModel }
function Click-NoticeBoardClose { param($Game) Invoke-ClickModel }
function Click-ScreenPoint { param($X, $Y) Invoke-ClickModel }
$script:spacePresses = 0
function Press-KeyOnce { param($VirtualKey) $script:spacePresses++; $script:screen = 'known' }   # 메타를 건드리지 않음 (실제 계약)

function Reset-Case {
  param([string]$Screen = 'notice', $ActiveSeq = @(), $SendSeq = @())
  $script:screen = $Screen
  $script:clicks = 0; $script:yieldWaits = 0; $script:spacePresses = 0; $script:logs = @()
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''
  $script:userActiveIdx = 0; $script:userActiveSeq = @($ActiveSeq)
  $script:sendIdx = 0;       $script:sendSeq = @($SendSeq)
}
function Count-Log { param([string]$Pattern) @($script:logs | Where-Object { $_ -match $Pattern }).Count }

# ── 1. 기준: 조작이 없으면 한 번 눌러 닫습니다 ──────────────────────────────
Reset-Case -Screen 'notice'
[void](Clear-EventOverlay -Game $game)
Check-Equal '조작 없음: 클릭 1회로 닫힘' $script:clicks 1
Check-Equal '조작 없음: 클릭 로그 1건' (Count-Log '공지 보드 팝업 - 우상단 닫기') 1
Check-Equal '조작 없음: 양보 대기 없음' $script:yieldWaits 0

# ── 2. 사전 게이트: 루프 머리에서 조작이 잡히면 기다리고 시도를 안 씁니다 ─────
#    조작 3회 뒤 정상 → 클릭 1회로 닫혀야 하고, 로그의 시도 번호가 (1/20) 이어야 합니다.
#    (게이트 없이 시도가 소모됐다면 다음 유효 시도가 4번째로 찍혔을 것)
Reset-Case -Screen 'unknown' -ActiveSeq @($true, $true, $true, $false)
$script:sendSeq = @('sent'); $script:sendIdx = 0
[void](Clear-EventOverlay -Game $game)
Check-Equal '사전 게이트: 조작한 만큼 양보 대기' $script:yieldWaits 3
Check-Equal '사전 게이트: 시도 번호가 1부터 (횟수 미소모)' (Count-Log '\(1/20\)') 1

# ── 3. 경합 백업: 게이트는 통과했는데 클릭 직전 조작으로 생략 ────────────────
#    생략 2회(user-active) 뒤 전송 → 기다린 뒤 되돌려, 시도 번호가 계속 1 이어야 합니다.
Reset-Case -Screen 'unknown' -SendSeq @('user-active', 'user-active', 'sent')
[void](Clear-EventOverlay -Game $game)
Check-Equal '경합 백업: 생략된 만큼 양보 대기' $script:yieldWaits 2
Check-Equal '경합 백업: 되돌려서 시도 번호가 1' (Count-Log '\(1/20\)') 1
Check-Equal '경합 백업: 생략된 클릭은 로그를 남기지 않음' (Count-Log '중앙 클릭으로 진행 시도') 1

# ── 4. 커서 미확인은 **기존대로** 시도를 씁니다 (자동화의 실패 시도) ───────────
Reset-Case -Screen 'unknown' -SendSeq @('cursor-not-ready', 'cursor-not-ready', 'sent')
[void](Clear-EventOverlay -Game $game)
Check-Equal '커서 미확인: 양보 대기 없음' $script:yieldWaits 0
Check-Equal '커서 미확인: 시도가 소모돼 3번째에 전송' (Count-Log '\(3/20\)') 1

# ── 5. ★ 격상 문턱: 생략이 6번 넘게 이어져도 X 후보로 격상되지 않아야 합니다 ───
#    수정 전에는 생략 6회로 attempt 가 6이 되어 X 후보(1229,67 = 던전 우상단 X) 맹클릭이 시작됐습니다.
Reset-Case -Screen 'unknown' -SendSeq @('user-active','user-active','user-active','user-active','user-active','user-active','user-active','sent')
[void](Clear-EventOverlay -Game $game)
Check-Equal '격상 문턱: 생략 7회 뒤에도 X 후보로 격상 안 됨' (Count-Log '닫기\(X\) 후보') 0
Check-Equal '격상 문턱: 첫 유효 시도는 여전히 중앙 클릭' (Count-Log '중앙 클릭으로 진행 시도 \(1/20\)') 1

# ── 6. X 후보 순환: 생략된 후보는 '써 본 후보'가 아닙니다 ─────────────────────
#    5회를 전송해 격상(6회)에 도달한 뒤, 6번째(첫 후보 1229,67)가 생략되면 다음 유효 시도도
#    같은 번호·같은 후보여야 합니다.
Reset-Case -Screen 'unknown' -SendSeq @('sent','sent','sent','sent','sent','user-active','sent')
$script:screen = 'unknown'
function Invoke-ClickModel {
  $result = 'sent'
  if ($script:sendIdx -lt $script:sendSeq.Count) { $result = $script:sendSeq[$script:sendIdx]; $script:sendIdx++ }
  $script:lastClickPerformed = ($result -eq 'sent')
  $script:lastClickSkipReason = if ($result -eq 'sent') { '' } else { $result }
  if ($result -eq 'sent') { $script:clicks++; if ($script:clicks -ge 6) { $script:screen = 'known' } }  # 6번째 전송에서 닫힘
}
[void](Clear-EventOverlay -Game $game)
Check-Equal 'X 후보 순환: 생략된 6번째 뒤 유효 6번째가 같은 후보(1229,67)' (Count-Log '후보\(1229,67\) 클릭 시도 \(6/20\)') 1
Check-Equal 'X 후보 순환: 두 번째 후보로 건너뛰지 않음' (Count-Log '후보\(1090,137\)') 0
# 클릭 모형 원복
function Invoke-ClickModel {
  $result = 'sent'
  if ($script:sendIdx -lt $script:sendSeq.Count) { $result = $script:sendSeq[$script:sendIdx]; $script:sendIdx++ }
  $script:lastClickPerformed = ($result -eq 'sent')
  $script:lastClickSkipReason = if ($result -eq 'sent') { '' } else { $result }
  if ($result -eq 'sent') { $script:clicks++; $script:screen = 'known' }
}

# ── 7. 스텔라 카드 카운터는 실제 전송 뒤에만 오릅니다 ─────────────────────────
#    수정 전: 생략 2회로 카운터가 2가 되어 카드를 한 번도 못 고른 채 닫기 X(1229,67)로 전환.
Reset-Case -Screen 'stella' -SendSeq @('user-active', 'user-active', 'sent')
[void](Clear-EventOverlay -Game $game)
Check-Equal '스텔라: 생략 2회 뒤에도 닫기(X)로 새지 않고 카드 선택' (Count-Log '가운데 카드 선택') 1
Check-Equal '스텔라: 닫기(X) 클릭 없음' (Count-Log '닫기\(X\) 클릭') 0

# ── 8. 헬퍼가 양보 후 $false 를 돌려주면 폴백을 타지 않습니다 ────────────────
#    출석 완료(Space) 화면에서 조작 중 → 헬퍼가 기다린 뒤 $false + 'user-active'.
#    수정 전에는 그 $false 를 '처리할 이벤트 없음'으로 읽어 **중앙 클릭 폴백**으로 내려갔습니다.
Reset-Case -Screen 'reward'
# 헬퍼 안의 게이트만 조작으로: 루프 머리 게이트는 통과, 헬퍼 안 Test-UserRecentlyActive 는 참
$script:userActiveSeq = @($false, $true, $false, $false); $script:userActiveIdx = 0
[void](Clear-EventOverlay -Game $game)
Check-Equal '헬퍼 양보: 폴백 중앙 클릭이 나가지 않음' (Count-Log '중앙 클릭') 0
Check-Equal '헬퍼 양보: 이후 Space 로 정상 처리' $script:spacePresses 1

# ★ 헬퍼 양보의 예산 반환을 **직접** 검증합니다. 위 단언들은 폴백 차단만 보고 있어서,
#   '$attempt--' 만 지워도 통과했습니다 (2026-09-11 구현 리뷰가 변이로 확인한 구멍).
#   시나리오: 헬퍼 양보 2회 → Space 전송(시도 1 소모) → 화면이 '알 수 없음'으로 바뀜 →
#   중앙 클릭. 양보 2회가 되돌려졌으면 그 중앙 클릭 로그는 (2/20) 이어야 합니다.
#   (되돌리지 않았으면 (4/20). Space 가 시도를 쓰는 것도 같이 확인됩니다.)
Reset-Case -Screen 'reward'
$script:userActiveSeq = @($false, $true, $false, $true, $false, $false, $false); $script:userActiveIdx = 0
function Press-KeyOnce { param($VirtualKey) $script:spacePresses++; $script:screen = 'unknown' }   # Space 뒤 다른 팝업
[void](Clear-EventOverlay -Game $game)
Check-Equal '헬퍼 양보 예산 반환: 양보 2회 + Space 뒤 중앙 클릭이 (2/20)' (Count-Log '중앙 클릭으로 진행 시도 \(2/20\)') 1
Check-Equal '헬퍼 양보 예산 반환: 양보 회전이 소모됐다면 나올 (4/20) 없음' (Count-Log '\(4/20\)') 0
function Press-KeyOnce { param($VirtualKey) $script:spacePresses++; $script:screen = 'known' }   # 원복

# ── 9. Space 는 메타를 안 건드려도 시도를 씁니다 (전송이므로) ─────────────────
Reset-Case -Screen 'reward'
[void](Clear-EventOverlay -Game $game)
Check-Equal 'Space: 양보 대기 없음' $script:yieldWaits 0
Check-Equal 'Space: 1회로 닫힘' $script:spacePresses 1

# ── 10. 헬퍼의 -Outcome 계약 (직접 호출) ───────────────────────────────────────
$script:screen = 'reward'
$script:userActiveSeq = @($true); $script:userActiveIdx = 0
$outcome = ''
$ret = Invoke-EventSkipOrConfirm -Game $game -Outcome ([ref]$outcome)
Check-Equal 'Outcome: 양보 경로는 $false + user-active' ("$ret/$outcome") 'False/user-active'
$script:userActiveSeq = @(); $script:userActiveIdx = 0
$outcome = ''
$ret = Invoke-EventSkipOrConfirm -Game $game -Outcome ([ref]$outcome)
Check-Equal 'Outcome: Space 경로는 $true + sent' ("$ret/$outcome") 'True/sent'
$script:screen = 'known'
$outcome = 'stale'
$ret = Invoke-EventSkipOrConfirm -Game $game -Outcome ([ref]$outcome)
Check-Equal 'Outcome: 처리할 것 없으면 $false + 빈 값 (진입 시 초기화)' ("$ret/$outcome") 'False/'
Check-Equal 'Outcome 없이 불러도 동작 (기존 호출부 호환)' (Invoke-EventSkipOrConfirm -Game $game) $false

# ── 10-2. 출석 완료의 Space 가 물러난 때 (2026-12-27 '다른 창' 설계 나29 · 시험 I19) ──────────────────
#   사용자 시간('user-active')  → 기다린 뒤 거짓 + 'user-active' (양보 경로와 같음 - 시도 안 씀 · '확인' 이라고 안 적음)
#   앞으로 못 올림('not-foreground') → **참** + 'not-sent' (안 적음 · 시도 하나를 씀). 거짓을 돌려주면 부른 쪽이 창이 없는 줄 알고 화면 가운데를 누릅니다
#   보냈으면 지금과 같음(참 + 'sent' · 한 줄)
$script:keySeq = @(); $script:keyIdx = 0
function Press-KeyOnce {
  param($VirtualKey)
  $r = $(if ($script:keyIdx -lt $script:keySeq.Count) { $script:keySeq[$script:keyIdx] } else { 'sent' }); $script:keyIdx++
  $script:lastKeyPerformed = ($r -eq 'sent'); $script:lastKeySkipReason = $(if ($r -eq 'sent') { '' } else { $r })
  if ($r -eq 'sent') { $script:spacePresses++; $script:screen = $script:screenAfterSpace }
}
foreach ($keyCase in @(
    @{ Key = 'sent'; Expect = 'True/sent/0/1' },
    @{ Key = 'user-active'; Expect = 'False/user-active/1/0' },
    @{ Key = 'not-foreground'; Expect = 'True/not-sent/0/0' })) {
  Reset-Case -Screen 'reward'
  $script:keySeq = @($keyCase.Key); $script:keyIdx = 0; $script:screenAfterSpace = 'known'
  $outcome = ''
  $ret = Invoke-EventSkipOrConfirm -Game $game -Outcome ([ref]$outcome)
  Check-Equal "Space '$($keyCase.Key)': 결과/알림/기다림/'확인' 줄" ("$ret/$outcome/$($script:yieldWaits)/$((Count-Log '출석 완료\(지원품 지급\) 화면 - Space로 확인'))") $keyCase.Expect
}
# 부르는 고리로 봄: Space 한 번이 못 나간 뒤 나가고, 화면이 '알 수 없음' 으로 바뀌어 가운데를 누름 → 그 줄의 번호가 쓴 시도 수
foreach ($keyCase in @(
    @{ Key = 'user-active'; Tries = '2/20'; Name = '사용자 시간은 시도를 안 씀' },
    @{ Key = 'not-foreground'; Tries = '3/20'; Name = '앞으로 못 올린 것은 시도 하나를 씀 · 그 회전에 가운데를 안 누름' })) {
  Reset-Case -Screen 'reward'
  $script:keySeq = @($keyCase.Key, 'sent'); $script:keyIdx = 0; $script:screenAfterSpace = 'unknown'
  [void](Clear-EventOverlay -Game $game)
  Check-Equal "Space '$($keyCase.Key)': $($keyCase.Name)" ("$($script:spacePresses)/$($script:clicks)/$((Count-Log "중앙 클릭으로 진행 시도 \($($keyCase.Tries)\)"))") '1/1/1'
}
function Press-KeyOnce { param($VirtualKey) $script:spacePresses++; $script:screen = 'known' }   # 원복 (까닭을 안 적는 옛 가짜 - 빈 값이면 보낸 것으로 봄)
$script:lastKeyPerformed = $true; $script:lastKeySkipReason = ''

# ── 11. 소스 구조 단언 (주석 제거본) ──────────────────────────────────────────
$workerRaw = Get-Content -LiteralPath $workerPath -Raw -Encoding UTF8
$code = (($workerRaw -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
$fnStart = $code.IndexOf('function Clear-EventOverlay')
$fnEnd = $code.IndexOf("`nfunction ", $fnStart + 10)
$fn = $code.Substring($fnStart, $fnEnd - $fnStart)
Check-Equal '구조: 사전 게이트가 attempt 증가보다 앞' ($fn.IndexOf('elseif (Test-UserRecentlyActive)') -lt $fn.IndexOf('$attempt++')) $true
Check-Equal '구조: 회전마다 사유 메타를 비움' ($fn -match '\$script:lastClickSkipReason = ''''') $true
Check-Equal '구조: 되돌림은 user-active 두 조건을 함께 봄' ($fn -match '-not \$script:lastClickPerformed -and \$script:lastClickSkipReason -eq ''user-active''') $true
Check-Equal '구조: 헬퍼 양보를 폴백 조건에서 제외' ($fn -match '\$eventOutcome -ne ''user-active''') $true
Check-Equal '구조: 되돌림 횟수 상한 없음 (설계 합의)' ($fn -notmatch 'rollback|undoCount|restoreLimit') $true
$unconditionalLogs = ([regex]::Matches($fn, '(?m)^\s*Click-(Game|Screen)Point[^\n]*\n\s*Write-RunLog')).Count
Check-Equal '구조: 클릭 직후 무조건 로그가 남아 있지 않음' $unconditionalLogs 0

# ── 12. 시작 시도 수 · 쓴 시도 수 공개 (2026-11-22 사망 퇴장 설계 v1.4 ~ v1.6 - 설계 리뷰 확인 라운드 2 ~ 4) ──
# 사망 퇴장이 창 좌표 throw 로 끊긴 정리를 다시 부를 때 같은 연속에서 쓴 시도 수(-StartAttempt)부터 이어 갑니다(0 부터면 20회 안전 상한이 계속 환급).
# 공개 값 $script:eventOverlayAttempt: 첫 Test-KnownScreen 앞에서 시작 값 · 회전마다 갈래와 공통 후처리 뒤(꼬리 판독 바로 앞)에서 갱신 →
#   입력 전 판독의 throw 는 그 회전을 세지 않고, 입력 뒤 꼬리 판독의 throw 는 셉니다. 갈래 안에서 흡수된 캡처 실패 · 입력 0 회전도 세지 않습니다(규칙 15 ②)
$WINDOW_THROW = 'OCR용 게임 창 좌표를 읽지 못했습니다.'
function Get-GameRegionOcrTextBase {
  param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine)
  switch ($ReferenceX) {
    1 { if ($script:screen -eq 'stella') { return '오늘의스텔라픽' }; return '' }
    8 { if ($script:screen -eq 'reward') { return '지원품이지급되었습니다' }; return '' }
    6 { return '' }
  }
  return ''
}
function Restore-OverlayStubs {
  # 이 절이 바꿔 끼운 대역을 원래대로 - 함수 안이라 스크립트 범위를 직접 가리킴(그냥 ${function:X} 면 이 함수의 지역 정의로 끝남)
  # 꼬리 Test-KnownScreen 은 실물처럼 캡처에 성공해 실패 플래그를 풂(Register-CaptureSuccess) - 흡수된 실패의 복구는 이 꼬리 판독이 맡음.
  # 안전 중지(Test-SafeStopDuringCaptureFail)는 실물처럼 아무것도 풀지 않고 동결 회전 수만 셈(50회를 넘으면 멈춤 - 복구 경로가 막힌 변이가 무한 루프로 남지 않게)
  #   (11-23 구현 리뷰 2 P2: 옛 대역은 안전 중지가 플래그를 풀어, 꼬리 복구가 막혀도 인위적으로 복구되어 통과할 수 있었음)
  ${function:script:Get-GameRegionOcrText} = ${function:Get-GameRegionOcrTextBase}
  ${function:script:Test-KnownScreen} = { param($Game) $script:screenCaptureFailing = $false; $script:screen -eq 'known' }
  ${function:script:Close-WeeklyCoopResetPopup} = { param($Game, $LogPrefix) $false }
  ${function:script:Test-SafeStopDuringCaptureFail} = { $script:freezeTurns++; if ($script:freezeTurns -gt 50) { throw '__FREEZE_LIMIT__ 동결 회전이 50회를 넘었습니다(복구 경로 없음)' } }
  $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:screenCaptureFailing = $false; $script:freezeTurns = 0
}
function Invoke-OverlayCase {
  # 정리를 불러 '공개 값 / 클릭 / Space / 경고 줄 / throw 문구' 를 돌려줌
  param([int]$StartAttempt, [switch]$Default)
  $caseError = ''
  try {
    if ($Default) { [void](Clear-EventOverlay -Game $game) } else { [void](Clear-EventOverlay -Game $game -StartAttempt $StartAttempt) }
  } catch { $caseError = [string]$_.Exception.Message }
  return ('{0} / {1} / {2} / {3} / {4}' -f $script:eventOverlayAttempt, $script:clicks, $script:spacePresses, (Count-Log '자동 넘기기가 끝나지 않았습니다'), $caseError)
}
Restore-OverlayStubs
# 12a 기본 호출(인자 없음): 지금과 같은 동작 + 공개 값 = 쓴 시도 1
Reset-Case -Screen 'notice'
Check-Equal '12a 기본 호출: 공개 1 · 클릭 1' (Invoke-OverlayCase -Default) '1 / 1 / 0 / 0 / '
# 12b 시작 19: 그 회전이 20번째 - X 후보 순환 칸 (20-6)%3 = 2 → (959,180) · 로그 (20/20)
Reset-Case -Screen 'unknown'
Check-Equal '12b 시작 19: 공개 20 · 클릭 1' (Invoke-OverlayCase -StartAttempt 19) '20 / 1 / 0 / 0 / '
Check-Equal '12b 시작 19: 격상 차례 이어짐(20번째 = X 후보 (959,180))' (Count-Log '닫기\(X\) 후보\(959,180\) 클릭 시도 \(20/20\)') 1
# 12c 시작 20: 루프를 돌지 않음 - 입력 0 · 끝 경고 1
Reset-Case -Screen 'unknown'
Check-Equal '12c 시작 20: 공개 20 · 입력 0 · 경고 1' (Invoke-OverlayCase -StartAttempt 20) '20 / 0 / 0 / 1 / '
# 12c′ · 12c″ 시작 값이 20 을 넘어도 상한 20 으로 공개(설계 14.3 '시작 값 20 이상 → 입력 0' · 11-23 구현 리뷰 2 P2: 정확히 20 만 보면 바깥 Min 을 지워도 통과)
Reset-Case -Screen 'unknown'
Check-Equal '12c′ 시작 21: 공개 20 · 입력 0 · 경고 1' (Invoke-OverlayCase -StartAttempt 21) '20 / 0 / 0 / 1 / '
Reset-Case -Screen 'unknown'
Check-Equal '12c″ 시작 Int32 최댓값: 공개 20 · 입력 0 · 경고 1' (Invoke-OverlayCase -StartAttempt ([int]::MaxValue)) '20 / 0 / 0 / 1 / '
# 12d 시작 음수: 0 으로 - 첫 시도 (1/20)
Reset-Case -Screen 'unknown'
[void](Invoke-OverlayCase -StartAttempt -5)
Check-Equal '12d 시작 음수: 0 부터(첫 로그 (1/20))' (Count-Log '중앙 클릭으로 진행 시도 \(1/20\)') 1
# 12e 입력 전 throw: 시작 19 → 그 회전 첫 판독(스텔라 제목)이 창 좌표 throw → 공개 19(그 회전 증가 무효) · 입력 0
Reset-Case -Screen 'unknown'
${function:Get-GameRegionOcrText} = { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine) if ($ReferenceX -eq 1) { throw $WINDOW_THROW }; return '' }
Check-Equal '12e 입력 전 throw: 공개 19 · 입력 0 · throw 그대로' (Invoke-OverlayCase -StartAttempt 19) ('19 / 0 / 0 / 0 / ' + $WINDOW_THROW)
Restore-OverlayStubs
# 12f 입력 뒤 꼬리 throw: 시작 19 → 폴백 클릭(입력) → 꼬리 Test-KnownScreen 이 throw → 공개 20
Reset-Case -Screen 'unknown'
$script:knownCalls = 0
${function:Test-KnownScreen} = { param($Game) $script:knownCalls++; if ($script:knownCalls -ge 2) { throw $WINDOW_THROW }; $script:screen -eq 'known' }
Check-Equal '12f 입력 뒤 꼬리 throw: 공개 20 · 클릭 1' (Invoke-OverlayCase -StartAttempt 19) ('20 / 1 / 0 / 0 / ' + $WINDOW_THROW)
Restore-OverlayStubs
# 12g 시작 값은 첫 Test-KnownScreen 보다 앞에서 공개 - 그 판독이 throw 해도 앞 호출 값(17)이 남지 않음
Reset-Case -Screen 'unknown'
$script:eventOverlayAttempt = 17
${function:Test-KnownScreen} = { param($Game) throw $WINDOW_THROW }
Check-Equal '12g 첫 판독 throw: 공개 = 시작 3(앞 호출 17 덮음)' (Invoke-OverlayCase -StartAttempt 3) ('3 / 0 / 0 / 0 / ' + $WINDOW_THROW)
Restore-OverlayStubs
# 12h 조작 생략 되돌림 뒤 꼬리 throw: 시작 10 → 폴백 클릭이 조작으로 생략(기다림 · 되돌림) → 꼬리 throw → 공개 10
Reset-Case -Screen 'unknown' -SendSeq @('user-active')
$script:knownCalls = 0
${function:Test-KnownScreen} = { param($Game) $script:knownCalls++; if ($script:knownCalls -ge 2) { throw $WINDOW_THROW }; $script:screen -eq 'known' }
Check-Equal '12h 생략 되돌림 뒤 꼬리 throw: 공개 10 · 클릭 0' (Invoke-OverlayCase -StartAttempt 10) ('10 / 0 / 0 / 0 / ' + $WINDOW_THROW)
Restore-OverlayStubs
# 12i 흡수된 캡처 실패 · 입력 0(확인 라운드 4 P1): 시작 19 → 주간 협동 팝업이 '닫기' 탐색 실패로 클릭을 미루고 처리했다고 돌려줌 → 세지 않음(19) →
#     꼬리 Test-KnownScreen 의 캡처 성공이 플래그를 풂(실물 복구 경로) → 다음 회전은 동결 없이 20 에서 닫기 클릭 → 클릭 1 · 공개 20 · 경고 0 · 동결 회전 0
#     (세면 20 에서 루프가 끝나 클릭 0 · 경고 1)
Reset-Case -Screen 'weekly'
$script:weeklyCalls = 0
${function:Close-WeeklyCoopResetPopup} = { param($Game, $LogPrefix)
  $script:weeklyCalls++
  if ($script:weeklyCalls -eq 1) { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; return $true }
  Invoke-ClickModel; return $true }
Check-Equal '12i 흡수된 실패 · 입력 0: 세지 않음 → 다음 시도로 닫음(공개 20 · 클릭 1 · 경고 0)' (Invoke-OverlayCase -StartAttempt 19) '20 / 1 / 0 / 0 / '
Check-Equal '12i 꼬리 판독이 캡처를 되살려 동결 없이 다시 시도(동결 회전 0)' $script:freezeTurns 0
Restore-OverlayStubs
# 12i′ 꼬리 판독도 한 번 실패(캡처가 아직 안 돌아옴 - 플래그 그대로) → 다음 회전은 동결(시도 미소모 · 안전 중지는 아무것도 풀지 않음) → 그 회전 꼬리 판독이
#     되살림 → 20 에서 닫기 클릭 → 클릭 1 · 공개 20 · 동결 회전 1 (11-23 구현 리뷰 2 P2 - 복구는 꼬리 판독만 맡음)
#     꼬리 판독의 실패도 아래 대역 규약대로 일련번호 +1 · 플래그 참(11-23 보내기 전 점검 - 옛 대역은 플래그만 남겨 둠. 다음 회전이 동결이라 기대값은 같음)
Reset-Case -Screen 'weekly'
$script:weeklyCalls = 0; $script:knownCalls = 0
${function:Close-WeeklyCoopResetPopup} = { param($Game, $LogPrefix)
  $script:weeklyCalls++
  if ($script:weeklyCalls -eq 1) { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; return $true }
  Invoke-ClickModel; return $true }
${function:Test-KnownScreen} = { param($Game) $script:knownCalls++; if ($script:knownCalls -eq 2) { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true } else { $script:screenCaptureFailing = $false }; $script:screen -eq 'known' }
Check-Equal '12i′ 꼬리 판독도 실패 → 동결 → 꼬리 복구: 공개 20 · 클릭 1 · 경고 0' (Invoke-OverlayCase -StartAttempt 19) '20 / 1 / 0 / 0 / '
Check-Equal '12i′ 동결 회전 1(시도 미소모)' $script:freezeTurns 1
Restore-OverlayStubs
# 12j 앞 회전 전송 표식이 남지 않음: 시작 18 → 1회째 클릭은 나갔지만 화면 그대로(셈 19) → 2회째 흡수된 실패 · 입력 0(세지 않음 19) → 꼬리 판독이 복구 →
#     3회째 닫기(20) → 클릭 2 · 공개 20 (회전마다 표식을 비우지 않으면 2회째가 1회째의 '전송' 으로 세어 20 에서 끝남 - 클릭 1 · 경고 1)
Reset-Case -Screen 'weekly'
$script:weeklyCalls = 0
${function:Close-WeeklyCoopResetPopup} = { param($Game, $LogPrefix)
  $script:weeklyCalls++
  if ($script:weeklyCalls -eq 1) { $script:lastClickPerformed = $true; $script:lastClickSkipReason = ''; $script:clicks++; return $true }
  if ($script:weeklyCalls -eq 2) { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; return $true }
  Invoke-ClickModel; return $true }
Check-Equal '12j 앞 회전 전송 표식이 남지 않음: 공개 20 · 클릭 2 · 경고 0' (Invoke-OverlayCase -StartAttempt 18) '20 / 2 / 0 / 0 / '
Check-Equal '12j 동결 회전 0' $script:freezeTurns 0
Restore-OverlayStubs
# 대역은 실물 캡처 계층의 꼴을 따릅니다: 판독이 캡처에 실패하면 일련번호 +1 · 플래그 참('' 반환), 다음 판독이 성공하면 플래그 거짓(Register-CaptureSuccess)
#   (11-23 사전 리뷰: 12k · 12l 옛 대역은 일련번호만 올려 '같은 판독 안 복구' · '주간 헬퍼 안 실패 뒤 클릭' 처럼 실물에서 생길 수 없는 모양이었음 - 기대값은 같음)
# 12k 실패 뒤 커서 미확인 생략: 계약상 소모(셈). 실물 꼴 = 회전 앞 판독(스텔라 제목)이 캡처 실패를 등록 → 주간 팝업 헬퍼의 판독이 성공해 플래그를 풀고 닫기 클릭이
#     커서 미확인으로 생략 → 시작 19 → 20 에서 끝 · 클릭 0 · 경고 1 (헬퍼 자신의 '닫기' 판독이 실패하면 클릭 없이 흡수 - 그건 12i)
Reset-Case -Screen 'weekly' -SendSeq @('cursor-not-ready')
${function:Get-GameRegionOcrText} = { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine)
  if ($ReferenceX -eq 1) { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; return '' }
  return '' }
${function:Close-WeeklyCoopResetPopup} = { param($Game, $LogPrefix) $script:screenCaptureFailing = $false; Invoke-ClickModel; return $true }
Check-Equal '12k 흡수된 실패 뒤 커서 미확인: 셈(공개 20 · 클릭 0 · 경고 1)' (Invoke-OverlayCase -StartAttempt 19) '20 / 0 / 0 / 1 / '
Restore-OverlayStubs
# 12l 실패 뒤 맹목 폴백 클릭: 말풍선 판독이 캡처 실패를 등록('' · 플래그 참)하고도 폴백 클릭이 나감(실물 클릭은 플래그를 보지 않음 - 11-17 닫은 카드 ② 의
#     맹목 클릭) → 셈(공개 20 · 클릭 1). 플래그는 꼬리 판독의 캡처 성공이 풂(실물 복구 경로 - 안전 중지 대역은 풀지 않음)
Reset-Case -Screen 'unknown'
${function:Get-GameRegionOcrText} = { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine) if ($ReferenceX -eq 6) { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true }; return '' }
Check-Equal '12l 흡수된 실패 뒤 폴백 클릭: 셈(공개 20 · 클릭 1)' (Invoke-OverlayCase -StartAttempt 19) '20 / 1 / 0 / 0 / '
Restore-OverlayStubs
# 12m 실패 뒤 Space: 스텔라 제목 판독이 캡처 실패를 등록하고 출석 완료 판독이 성공(플래그 풂)해 Space → 셈(공개 20 · Space 1)
Reset-Case -Screen 'reward'
${function:Get-GameRegionOcrText} = { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine)
  if ($ReferenceX -eq 1) { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; return '' }
  if ($ReferenceX -eq 8) { $script:screenCaptureFailing = $false; if ($script:screen -eq 'reward') { return '지원품이지급되었습니다' }; return '' }
  return '' }
Check-Equal '12m 흡수된 실패 뒤 Space: 셈(공개 20 · Space 1)' (Invoke-OverlayCase -StartAttempt 19) '20 / 0 / 1 / 0 / '
Restore-OverlayStubs
# 12n 구조(AST): 사망 퇴장 안의 호출은 시작 값을 넘기는 1곳이고, 그 밖 호출부(파티원 D · 이어받기 선분기 · 생활 채집 준비 · 시작부)는 인자가 '-Game <변수>' 하나뿐
#     (설계 v1.6 14.3 '다른 호출부는 인자를 넘기지 않음' - 11-23 사전 리뷰: 옛 정규식은 줄 단위 이름 인자만 봐서 위치 인자 · 줄 이음을 놓쳤고 호출부 총수까지 고정했음.
#     파티원 D 호출은 test_abyss_party_member 의 모의가 인자를 $args 로 삼켜 이 행이 유일한 방어)
$workerAstForCalls = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
$overlayCallAsts = @($workerAstForCalls.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Clear-EventOverlay') }, $true))
$deathExitCallArguments = New-Object System.Collections.Generic.List[string]
$otherCallProblems = New-Object System.Collections.Generic.List[string]
foreach ($overlayCallAst in $overlayCallAsts) {
  $ownerAst = $overlayCallAst.Parent
  while (($null -ne $ownerAst) -and ($ownerAst -isnot [System.Management.Automation.Language.FunctionDefinitionAst])) { $ownerAst = $ownerAst.Parent }
  $ownerName = $(if ($null -ne $ownerAst) { $ownerAst.Name } else { '(최상위)' })
  $callElements = @($overlayCallAst.CommandElements)
  $argumentText = ((@($callElements | Select-Object -Skip 1) | ForEach-Object { $_.Extent.Text }) -join ' ')
  if ($ownerName -eq 'Invoke-AbyssDeathExit') { $deathExitCallArguments.Add($argumentText) }
  elseif (-not (($callElements.Count -eq 3) -and ($callElements[1] -is [System.Management.Automation.Language.CommandParameterAst]) -and ($callElements[1].ParameterName -eq 'Game') -and
                ($callElements[2] -is [System.Management.Automation.Language.VariableExpressionAst]))) {
    $otherCallProblems.Add(('{0}: {1}' -f $ownerName, $argumentText))
  }
}
Check-Equal '12n 구조: 사망 퇴장 안 호출 = 시작 값을 넘기는 1곳 · 밖 호출은 모두 -Game <변수> 하나(어긋난 곳 목록 - 비어야 함)' `
  ('{0} / {1} / {2}' -f ($deathExitCallArguments -join ' | '), ($otherCallProblems -join ' | '), [int]($overlayCallAsts.Count -gt $deathExitCallArguments.Count)) '-Game $Game -StartAttempt $overlayAttemptsUsed /  / 1'

exit $fails
