# 마지막 판 '나가기'의 사용자 조작 양보 계약 (2026-09-13)
#
# 09-09 전수 감사 잔여의 마지막 던전 자리. 첫 클릭·재클릭 모두 전송 확인이 없어 취소돼도 '나가며
# 마칩니다'를 기록했고, 40초 마감에 양보가 반영되지 않았습니다. 여기서 고정하는 계약(설계 합의):
#   첫 클릭: 전송 → 로그 / user-active → 기다린 뒤 확인 루프 진입 / cursor-not-ready → 사유 로그 후 루프
#   루프: 판독 뒤·분기 전 게이트(Space·wait 경로는 클릭 메타에 안 잡힘) → 양보 후 전체 재판독, 증거 연속 리셋
#   재클릭: 'reclick' 판정(결과 화면 잔존)일 때만, 전송 확인, user-active 면 양보
#   40초 마감은 양보 차분만큼 연장 (Get-YieldAdjustedDeadline), 캡처 실패 재설정 시 기준값 갱신
#   완료 마커·은동전 순서·실패 래치·필드 증거 2연속·미확인 시 exit 0 은 불변 (test_last_run_exit 가 봄)
#   'wait' 회전의 블로커 스윕 (2026-09-13 14:22 관측 - 나가기 뒤 필드 위 구매 팝업이 HUD 를 가려 40초 경고):
#     아무 화면도 인식 못 한 회전에만 Invoke-PurchasePopupSweep, 닫으면 continue 로 재판독. 결과/필드/탐험 팝업 회전에는
#     호출하지 않음(호출 위치 카운터로 단언). 'continue 제거' 변이는 루프 끝이라 행동이 같아 구조 단언으로만 고정.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$root = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $root 'mabinogi_run_once.ps1'
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-DgLastRunExitStep', 'Get-YieldAdjustedDeadline')) {
  Invoke-Expression $definition
}

$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -eq "$Expected") { "OK   $Name" }
  else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }
}

# ── 운영 코드 추출: 최상위 흐름의 `if ($script:dgLastRun -and -not $script:customCleanupOnly) { … }` 블록 ──
# 함수가 아니라 AST 로 그 if 문을 그대로 잘라 실행합니다 (사본 재구현 금지 - test_party_find_yield 선례).
$tokens = $null; $parseErrors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$tokens, [ref]$parseErrors)
$lastRunIf = $ast.Find({
    param($n)
    $n -is [System.Management.Automation.Language.IfStatementAst] -and
    $n.Clauses[0].Item1.Extent.Text -eq '$script:dgLastRun -and -not $script:customCleanupOnly'
  }, $true)
if (-not $lastRunIf) { 'FAIL 마지막 판 나가기 if 블록을 찾지 못했습니다'; exit 1 }
# 블록 끝의 `exit 0` 은 테스트 프로세스를 죽이므로 결과 기록으로 바꿉니다 (그 자리 하나뿐)
$blockText = $lastRunIf.Extent.Text
Check-Equal '추출: 블록 안 exit 0 은 정확히 1곳' ([regex]::Matches($blockText, '(?m)^\s*exit 0\s*$').Count) 1
$blockText = $blockText -replace '(?m)^(\s*)exit 0\s*$', '$1$script:exitCode = 0'
$lastRunBlock = [scriptblock]::Create($blockText)

Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-InputSkipText')))   # 못 누른 까닭의 글 (2026-12-27 '다른 창' 설계 나40)

# ── 모의: 가상 시계 + 화면 상태 + 클릭 결과 시퀀스 ───────────────────────────────
$script:vclock = [datetime]'2026-01-01 00:00:00'
function Get-Date { return $script:vclock }
function Start-Sleep {
  param([int]$Milliseconds, [int]$Seconds)
  $ms = $Milliseconds; if ($Seconds) { $ms = $Seconds * 1000 }
  $script:vclock = $script:vclock.AddMilliseconds($ms)
  if (($null -ne $script:loadingUntil) -and ($script:screen -eq 'loading') -and ($script:vclock -ge $script:loadingUntil)) { $script:screen = 'field'; $script:loadingUntil = $null }   # 팝업에서 Space 를 누른 뒤의 로딩이 끝남
}
function Focus-Game { param($Game) }
function Write-RunLog { param([string]$Message) $script:logs += $Message }
function Test-SafeStopDuringCaptureFail {}
function Test-CaptureRecovered { param($Game) $script:screenCaptureFailing = $false; $true }
function Write-DgStageDiagnostics { param($Game, $Context, $MapKind) $script:diagCalls++ }
# 키: 보냈으면 셈 · 화면이 바뀜. 물러났으면(user-active · not-foreground) 못 보냈다고 까닭만 적고 아무것도 안 바뀜 - 원문의 키 함수가 그렇게 적습니다 (2026-12-27 '다른 창' 설계 가8)
$script:keySeq = @(); $script:keyIdx = 0
function Press-KeyOnce {
  param($VirtualKey)
  $r = 'sent'
  if ($script:keyIdx -lt $script:keySeq.Count) { $r = $script:keySeq[$script:keyIdx]; $script:keyIdx++ }
  $script:lastKeyPerformed = ($r -eq 'sent')
  $script:lastKeySkipReason = if ($r -eq 'sent') { '' } else { $r }
  if ($r -ne 'sent') { return }
  $script:spacePresses++
  if ($script:screen -eq 'popup') {
    $script:screen = 'field'
    if ($script:loadingAfterKeyMs -gt 0) { $script:screen = 'loading'; $script:loadingUntil = $script:vclock.AddMilliseconds($script:loadingAfterKeyMs) }
  }
}
$script:contentTag = '[심층]'
$ptDgResultExit = @(470, 655); $rgQuestTracker = @(1,1,1,1); $ocrKoreanEngine = $null
$script:customCleanupOnly = $false

# 화면: 'result'(결과 화면, 나가기 버튼 보임) / 'popup'(탐험 계속 팝업) / 'field'(필드) / 'loading'(아무것도 아님)
#       / 'purchase'(필드 위 구매 팝업 - 14:22 캡처 재현: HUD 미탐·재시도 미탐·중앙 문구에 탐험/계속하 없음 = 'wait')
# 읽기 하나하나의 계획 (2026-12-27 '다른 창' 설계 나14 ~ 나17 - 글자 여럿을 읽는 사이에 낀 기다림). 계획이 비어 있으면 지금처럼 그때 화면의 값을 그대로 줍니다
#   '' 보통 / 'wait:<화면>' 읽는 입구 안에서 다른 창이 걷히기를 기다림 - 시계와 총 장부가 흐르고 판독 번호만 오름 · 값은 기다린 **뒤** 화면의 것
#   'lost' 화면이 안 찍힘 - 두 번호가 오르고 표시가 섬 · 빈 값 / 'healed' 안 찍혔다가 같은 읽기에서 되살아남 - 두 번호가 오르고 표시는 풀림 · 화면의 값
$script:readSeq = @(); $script:readIdx = 0
function Step-ReadPlan {
  if ($script:readSeq.Count -eq 0) { return $true }
  $plan = ''
  if ($script:readIdx -lt $script:readSeq.Count) { $plan = [string]$script:readSeq[$script:readIdx]; $script:readIdx++ }
  if ($plan.StartsWith('wait:')) {
    $script:vclock = $script:vclock.AddMilliseconds($script:coverWaitMs); $script:userYieldTotalMs = [double]$script:userYieldTotalMs + $script:coverWaitMs
    $script:captureFailSerial++; $script:screen = $plan.Substring(5)
  } elseif ($plan -eq 'lost' -or $plan -eq 'healed') { $script:captureFailSerial++; $script:captureLossSerial++ }
  $script:screenCaptureFailing = ($plan -eq 'lost')
  return ($plan -ne 'lost')
}
function Find-GameTextPoint { param($Game,$ReferenceX,$ReferenceY,$RegionWidth,$RegionHeight,$SearchText,$ExactText) if (-not (Step-ReadPlan)) { return $null }; if ($script:screen -eq 'result') { [pscustomobject]@{ X = 480; Y = 660 } } else { $null } }
function Find-DgRetryButtonPoint { param($Game) if (-not (Step-ReadPlan)) { return $null }; if ($script:screen -eq 'result') { [pscustomobject]@{ X = 640; Y = 660 } } else { $null } }
function Test-HomeEndEscHud { param($Game) if (-not (Step-ReadPlan)) { return $false }; $script:screen -eq 'field' }
function Get-GameRegionOcrText { param($Game,$ReferenceX,$ReferenceY,$RegionWidth,$RegionHeight,$Scale,$Engine) if (-not (Step-ReadPlan)) { return '' }; if ($script:screen -eq 'field') { '주간목표' } elseif ($script:screen -eq 'purchase') { '' } else { '심층2층1구역클리어' } }
function Get-GameOcrText { param($Game) if (-not (Step-ReadPlan)) { return '' }; if ($script:screen -eq 'popup') { '던전탐험을계속하시겠습니까' } else { '' } }

$script:activeSeq = @(); $script:activeIdx = 0
$script:sendSeq = @();   $script:sendIdx = 0
$script:sweepSeq = @();  $script:sweepIdx = 0
# 구매 팝업 스윕 모의: 'purchase' 일 때만 팝업을 처리합니다. 전송이면 닫고 'field' 로(+1초 - 소스의 클릭 후 1초 대기),
# user-active 면 소스 계약(Wait-UserYieldEnd 뒤 즉시 $true, 화면 유지). 그 외 화면은 $false + 가상 시계 불변
# (기존 '경과 40초대' 단언이 그대로 살아야 함). 호출 시점의 화면을 기록해 '어느 회전에서 불렸나'를 단언합니다.
function Invoke-PurchasePopupSweep {
  param($Game)
  $script:sweepCalls++; $script:sweepScreens += $script:screen
  if ($script:screen -ne 'purchase') { return $false }
  $r = 'sent'
  if ($script:sweepIdx -lt $script:sweepSeq.Count) { $r = $script:sweepSeq[$script:sweepIdx]; $script:sweepIdx++ }
  if ($r -eq 'user-active') { Wait-UserYieldEnd -Game $Game -Context '구매 팝업 닫기'; return $true }
  $script:vclock = $script:vclock.AddSeconds(1); $script:screen = 'field'; $script:sweepClosed++
  return $true
}
function Test-UserRecentlyActive {
  if ($script:activeIdx -lt $script:activeSeq.Count) { $v = $script:activeSeq[$script:activeIdx]; $script:activeIdx++; return [bool]$v }
  return $false
}
function Wait-UserYieldEnd {
  param($Game, $Context)
  $script:yieldWaits++; $script:yieldContexts += $Context
  $script:vclock = $script:vclock.AddMilliseconds($script:yieldMs)
  $script:userYieldTotalMs = [double]$script:userYieldTotalMs + $script:yieldMs; $script:userTouchTotalMs = [double]$script:userTouchTotalMs + $script:yieldMs
  if ($script:screenAfterYield) { $script:screen = $script:screenAfterYield; $script:screenAfterYield = $null }
}
function Invoke-ClickModel {
  $r = 'sent'
  if ($script:sendIdx -lt $script:sendSeq.Count) { $r = $script:sendSeq[$script:sendIdx]; $script:sendIdx++ }
  $script:lastClickPerformed = ($r -eq 'sent')
  $script:lastClickSkipReason = if ($r -eq 'sent') { '' } else { $r }
  $script:lastClickSkipDetail = $(if ($r -eq 'user-active') { $script:skipDetail } else { '' })
  # 실제로 전송된 '나가기'만 화면을 바꿉니다 (결과 → 필드. 'purchase' 로 지정하면 필드에 팝업이 덮인 상태)
  if ($r -eq 'sent') { $script:clicksSent++; if ($script:screen -eq 'result') { $script:screen = $script:screenAfterExit } }
}
function Click-ScreenPoint { param($X, $Y) Invoke-ClickModel }
function Click-GamePoint { param($Game, $ReferenceX, $ReferenceY) Invoke-ClickModel }

function Reset-Case {
  param([string]$Screen = 'result', $ActiveSeq = @(), $SendSeq = @(), [int]$YieldMs = 3000, [string]$ScreenAfterExit = 'field', $SweepSeq = @(), $KeySeq = @(), $ReadSeq = @(), [int]$CoverWaitMs = 90000, [int]$LoadingAfterKeyMs = 0)
  $script:vclock = [datetime]'2026-01-01 00:00:00'
  $script:screen = $Screen; $script:screenAfterYield = $null; $script:screenAfterExit = $ScreenAfterExit
  $script:sweepCalls = 0; $script:sweepScreens = @(); $script:sweepClosed = 0
  $script:sweepIdx = 0;  $script:sweepSeq = @($SweepSeq)
  $script:logs = @(); $script:yieldWaits = 0; $script:yieldContexts = @(); $script:clicksSent = 0; $script:spacePresses = 0; $script:diagCalls = 0
  $script:exitCode = $null
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = 'user-active'; $script:skipDetail = 'touching'   # 잔존 메타 - 서두 초기화로 무해해야 함 · 물러난 까닭의 자세한 값
  $script:userYieldTotalMs = [double]0; $script:userTouchTotalMs = [double]0; $script:screenCaptureFailing = $false
  $script:yieldMs = $YieldMs
  $script:activeIdx = 0; $script:activeSeq = @($ActiveSeq)
  $script:sendIdx = 0;   $script:sendSeq = @($SendSeq)
  $script:keyIdx = 0;    $script:keySeq = @($KeySeq); $script:lastKeyPerformed = 'POISON'; $script:lastKeySkipReason = 'POISON'   # 앞 키의 값이 남아 있어도 이번 결과만 보는지
  $script:readIdx = 0;   $script:readSeq = @($ReadSeq); $script:coverWaitMs = $CoverWaitMs
  $script:loadingAfterKeyMs = $LoadingAfterKeyMs; $script:loadingUntil = $null
  $script:captureFailSerial = 7; $script:captureLossSerial = 3   # 두 번호의 처음 값을 서로 다르게 - 섞어 견주면 드러나게
  $script:dgLastRun = $true
}
function Count-Log { param([string]$Pattern) @($script:logs | Where-Object { $_ -match $Pattern }).Count }
function Run-Block { & $lastRunBlock }
function Elapsed { ($script:vclock - [datetime]'2026-01-01 00:00:00').TotalSeconds }

# ── 1. 기준: 조작 없음 → 1클릭, 필드 2연속, 회차 완료 ──────────────────────────
Reset-Case
Run-Block
Check-Equal '기준: 나가기 1클릭으로 필드 복귀' ("$($script:clicksSent)/$($script:exitCode)") '1/0'
Check-Equal '기준: 전송된 클릭에만 클릭 로그' (Count-Log "'나가기' 클릭 - 필드 복귀를 확인합니다") 1
Check-Equal '기준: 필드 복귀 확인 로그' (Count-Log '필드 복귀 확인 - 회차 완료') 1
Check-Equal '기준: 잔존 user-active 메타로 오발동 없음(양보 0)' $script:yieldWaits 0
Check-Equal '기준: 필드 회전에서는 스윕을 부르지 않음' $script:sweepCalls 0

# ── 2. 첫 클릭이 user-active 로 취소 → 기다린 뒤 루프의 reclick 이 다시 누름 ─────
Reset-Case -SendSeq @('user-active', 'sent')
Run-Block
Check-Equal '첫 클릭 취소: 옛 "나가며 마칩니다" 로그 없음' (Count-Log '나가며 자동화를 마칩니다') 0
Check-Equal '첫 클릭 취소: 사유 로그 + 양보 1회' ("$((Count-Log "'나가기' 클릭을 건너뜀 \(사용자 조작\) - 기다린 뒤 재확인$"))/$($script:yieldWaits)") '1/1'
Check-Equal '첫 클릭 취소: 루프의 reclick 으로 전송 1회 → 완료' ("$($script:clicksSent)/$($script:exitCode)") '1/0'
Check-Equal '첫 클릭 취소: 재클릭 로그는 전송된 것만' (Count-Log "다시 클릭했습니다") 1
Check-Equal '첫 클릭 취소: 결과 화면(reclick) 회전에서는 스윕을 부르지 않음' $script:sweepCalls 0

#    다른 창에 가려져 물러난 것도 같은 길 - 줄의 까닭만 다름 (2026-12-27 '다른 창' 설계 나40)
Reset-Case -SendSeq @('user-active', 'sent'); $script:skipDetail = 'covered'
Run-Block
Check-Equal "첫 클릭이 가려져 물러남: 까닭 '다른 창에 가려짐' 1 · '사용자 조작' 0 · 양보 1 · 전송 1 → 완료" ("$((Count-Log "'나가기' 클릭을 건너뜀 \(다른 창에 가려짐\)"))/$((Count-Log '사용자 조작'))/$($script:yieldWaits)/$($script:clicksSent)/$($script:exitCode)") '1/0/1/1/0'

# ── 3. 첫 클릭 cursor-not-ready → 사유 로그, 기다리지 않고 루프에서 재시도 ─────────
Reset-Case -SendSeq @('cursor-not-ready', 'sent')
Run-Block
Check-Equal '커서 미확인: 사유 로그 + 양보 없음' ("$((Count-Log '커서 확인이 안 돼 .나가기. 클릭을 건너뜀'))/$($script:yieldWaits)") '1/0'
Check-Equal '커서 미확인: 루프에서 재클릭해 완료' ("$($script:clicksSent)/$($script:exitCode)") '1/0'

# ── 4. ★ 40초를 넘는 양보에도 초과로 끝나지 않음 (마감 연장) ─────────────────────
#    첫 클릭 취소 + 50초 양보 → 마감은 그 뒤에 잡힘 → 루프 첫 회전에 reclick 전송 → 완료
Reset-Case -SendSeq @('user-active', 'sent') -YieldMs 50000
Run-Block
Check-Equal '긴 양보(50초): 첫 클릭 앞 양보는 마감에 안 들어가 정상 완료' ("$($script:clicksSent)/$($script:exitCode)/$($script:diagCalls)") '1/0/0'
#    루프 안 게이트 양보 50초 (판독은 되지만 조작 중) → 연장 → 조작 끝난 뒤 reclick → 완료
Reset-Case -ActiveSeq @($true) -SendSeq @('user-active', 'sent') -YieldMs 50000
Run-Block
Check-Equal '긴 양보(루프 안 50초): 마감 연장으로 초과 없이 완료' ("$($script:exitCode)/$($script:diagCalls)") '0/0'
Check-Equal '긴 양보(루프 안): 게이트 문맥으로 기다림' (@($script:yieldContexts | Where-Object { $_ -eq '마지막 판 필드 복귀 확인' }).Count) 1
#    대조: 양보 없이 화면이 영영 안 바뀌면 기존대로 40초 뒤 경고 종료 (연장이 무한 대기를 만들지 않음)
Reset-Case -Screen 'loading'
Run-Block
Check-Equal '대조: 양보 없는 미확인은 40초 뒤 진단 + 경고 + exit 0' ("$($script:diagCalls)/$((Count-Log '필드 복귀를 확인하지 못했습니다'))/$($script:exitCode)") '1/1/0'
Check-Equal '대조: 경과가 40초대(연장 없음)' ((Elapsed) -ge 40 -and (Elapsed) -lt 46) $true
Check-Equal '대조: 인식 못 한(wait) 회전마다 스윕을 불렀고 전부 무팝업($false)' (($script:sweepCalls -ge 10) -and ($script:sweepClosed -eq 0)) $true

# ── 5. ★ 판독 뒤 게이트: 조작 중에는 분기(Space/재클릭)로 내려가지 않고 증거 연속 리셋 ──
#    탐험 계속 팝업 + 조작 중 → Space 가 나가면 안 됨 → 조작 끝난 뒤 Space → 필드
Reset-Case -Screen 'popup' -ActiveSeq @($true, $true, $false)
Run-Block
Check-Equal '게이트: 조작 중 2회전은 Space 없이 양보' ("$($script:yieldWaits)/$($script:spacePresses)") '2/1'
Check-Equal '게이트: 그 뒤 Space 로 나가기 선택 → 완료' ("$((Count-Log '나가기\(Space\) 선택'))/$($script:exitCode)") '1/0'
Check-Equal '게이트: 탐험 팝업(popup-exit) 회전에서는 스윕을 부르지 않음' $script:sweepCalls 0
#    필드 증거 1회 뒤 조작 → 연속이 리셋돼 2연속을 다시 채워야 확정
Reset-Case -Screen 'field' -ActiveSeq @($false, $true, $false, $false)
Run-Block
Check-Equal '게이트: 증거 1회 뒤 양보 → 연속 리셋 → 이후 2연속으로 확정' ("$($script:yieldWaits)/$($script:exitCode)") '1/0'
Check-Equal '게이트: 리셋 때문에 회전이 4회 이상 (2초 간격)' ((Elapsed) -ge 8) $true
#    Space 가 물러난 회전은 '선택' 이라고 적지 않고 다음 회전에서 다시 보냄 (2026-12-27 '다른 창' 설계 나15 - 예전에는 안 나간 것도 적었음). 값 = Space/줄/코드
Reset-Case -Screen 'popup' -KeySeq @('user-active', 'not-foreground', 'sent')
Run-Block
Check-Equal '게이트: 물러난 Space 는 안 적고 보낸 것만 한 줄 → 완료' ("$($script:spacePresses)/$((Count-Log '나가기\(Space\) 선택'))/$($script:exitCode)") '1/1/0'

# ── 5-2. 네 글자를 읽는 사이 다른 창에 가려졌다 걷힌 회전은 아무것도 정하지 않음 (2026-12-27 '다른 창' 설계 나15) ──────────
#    회전마다 읽기 넷(HUD · 목표 줄 · 가운데 글자 · 다시 하기). 첫 읽기 하나는 '나가기' 글자 찾기. 값 = Space/끝/걸린 초/다 쓴 계획
#    팝업의 글자를 읽은 뒤 가려진 사이 사용자가 필드로 나감: 섞어서 정하면 필드에서 Space 를 누릅니다
Reset-Case -Screen 'popup' -SendSeq @('cursor-not-ready') -ReadSeq @('', '', '', '', 'wait:field')
Run-Block
Check-Equal '섞인 회전: 팝업 글자를 읽은 뒤 필드로 바뀜 → Space 0 · 새로 읽은 필드 두 번으로 끝' ("$($script:spacePresses)/$($script:exitCode)/$(Elapsed)/$($script:readIdx)") '0/0/96/5'
#    필드 증거 한 번 뒤의 섞인 회전: 이어진 수도 처음부터 (걷힌 뒤의 한 번을 앞의 것에 붙이지 않음)
Reset-Case -Screen 'field' -SendSeq @('cursor-not-ready') -ReadSeq @('', '', '', '', '', '', 'wait:field', '', '')
Run-Block
Check-Equal '섞인 회전: 필드 증거 한 번 뒤에 끼면 이어진 수를 비움 (두 번을 다시 채움)' ("$($script:exitCode)/$(Elapsed)") '0/98'
#    같은 회전에서 화면이 안 찍혔다가 되살아난 때도 같음 (표시는 이미 풀려 있어 번호로만 보임)
Reset-Case -Screen 'popup' -SendSeq @('cursor-not-ready') -ReadSeq @('', '', '', '', 'healed')
Run-Block
Check-Equal '섞인 회전: 읽는 사이 화면이 안 찍혔다가 되살아난 회전도 Space 를 안 보내고 다음 회전에서 보냄' ("$($script:spacePresses)/$($script:exitCode)/$(Elapsed)") '1/0/9'

# ── 6. 양보 중 사용자가 직접 필드로 나간 경우: 재클릭 없이 필드 확정 ──────────────
Reset-Case -Screen 'result' -SendSeq @('user-active')
$script:screenAfterYield = 'field'
Run-Block
Check-Equal '양보 중 사용자가 나감: 재클릭 0 + 필드 확정' ("$($script:clicksSent)/$($script:exitCode)") '0/0'

# ── 7. 재클릭 경합: 게이트는 지났는데 재클릭이 취소 → 기다린 뒤 다음 회전 ────────
Reset-Case -SendSeq @('cursor-not-ready', 'user-active', 'sent')
Run-Block
Check-Equal '재클릭 경합: 취소된 재클릭은 로그 없이 양보 → 다음 회전에 전송' ("$((Count-Log '다시 클릭했습니다'))/$($script:yieldWaits)/$($script:clicksSent)") '1/1/1'
Check-Equal '재클릭 경합: 재클릭 문맥으로 기다림' (@($script:yieldContexts | Where-Object { $_ -like "*재클릭*" }).Count) 1

# ── 8. 캡처 실패 재설정 시 기준값 갱신 (과거 양보 중복 가산 없음) ───────────────────
# 리뷰 지적: 양보가 재설정 **뒤**에 오면 중복 가산을 검증하지 못한다 → 복구 탐침 **안에서** 30초 양보를
# 누적한 뒤 마감이 재설정되는 순서로. 기준값 갱신이 없으면 그 30초가 새 마감에 또 더해져 경과가 70초를 넘는다.
Reset-Case -Screen 'loading' -YieldMs 30000
$script:screenCaptureFailing = $true
function Test-CaptureRecovered { param($Game)
  # 탐침 안의 커서 대피 양보를 모형화: 이 회전에서 30초 양보가 누적된 뒤 캡처가 복구됨
  $script:vclock = $script:vclock.AddMilliseconds(30000); $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 30000; $script:userTouchTotalMs = [double]$script:userTouchTotalMs + 30000
  $script:screenCaptureFailing = $false; $true }
Run-Block
# 산식: 탐침 30초(양보) + 재설정 뒤 40초 + 폴링 2초 = 72초. 기준값 갱신이 없으면 그 30초가 새 마감에 또
# 붙어 102초가 된다 - 경계 80 은 두 값 사이(실측 72 / 결함 102).
Check-Equal '캡처 실패 재설정: 탐침 안 30초 양보가 새 마감에 또 더해지지 않음 (경과 72 < 80, 결함이면 102)' ((Elapsed) -lt 80) $true
Check-Equal '캡처 실패 재설정: 재설정 뒤 40초 안에 미확인 종료' ("$($script:diagCalls)/$($script:exitCode)") '1/0'
function Test-CaptureRecovered { param($Game) $script:screenCaptureFailing = $false; $true }

# ── 10. ★ 'wait' 회전의 블로커 스윕 (2026-09-13 14:22 관측 재현) ────────────────────
#    나가기 전송 → 필드에 도착했지만 구매 팝업이 덮음('purchase') → HUD 미탐이라 'wait' → 스윕이 닫음 → 필드 2연속 → 완료
Reset-Case -ScreenAfterExit 'purchase'
Run-Block
Check-Equal '팝업 가림: 스윕 1회로 닫고 필드 확정 (exit 0, 진단 0)' ("$($script:sweepClosed)/$($script:exitCode)/$($script:diagCalls)") '1/0/0'
Check-Equal '팝업 가림: 스윕은 purchase 회전에서만 불림 (result/field 회전 0)' (@($script:sweepScreens | Where-Object { $_ -ne 'purchase' }).Count) 0
Check-Equal '팝업 가림: 40초 안에 완료' ((Elapsed) -lt 40) $true
Check-Equal '팝업 가림: 옛 경고 없음' (Count-Log '필드 복귀를 확인하지 못했습니다') 0
#    스윕의 닫기 클릭이 user-active 로 취소 → 함수가 50초 기다린 뒤 $true → continue → 마감 연장 → 다음 회전 재스윕 → 완료
#    (양보 50초는 40초 잔여 예산을 넘어야 연장 여부가 판정을 가릅니다 - 케이스 4 와 같은 이유)
Reset-Case -ScreenAfterExit 'purchase' -SweepSeq @('user-active', 'sent') -YieldMs 50000
Run-Block
Check-Equal '스윕 취소(50초 양보): 마감 연장으로 초과 없이 재스윕 → 완료' ("$($script:sweepClosed)/$($script:exitCode)/$($script:diagCalls)") '1/0/0'
Check-Equal '스윕 취소: 양보 1회(스윕 안) + 재클릭 없음(팝업 회전은 reclick 이 아님)' ("$($script:yieldWaits)/$($script:clicksSent)") '1/1'
#    대조: 스윕이 팝업을 못 닫으면(전송 0) 기존대로 40초 뒤 경고 종료 - 스윕이 무한 대기를 만들지 않음
Reset-Case -ScreenAfterExit 'purchase' -SweepSeq @(@('user-active') * 20) -YieldMs 1000
Run-Block
Check-Equal '대조: 취소만 반복돼 못 닫으면 40초(+양보) 뒤 경고 종료' ("$($script:diagCalls)/$($script:exitCode)/$($script:sweepClosed)") '1/0/0'
#    산식: 회전마다 폴링 2초 + 양보 1초, 마감은 양보만큼만 연장 → 3n ≥ 40 + n → n = 20 회전, 경과 60초 중 양보 20초.
#    리뷰 지적: 위 단언만으로는 '양보를 절반만 연장'하는 변이(16회·48초 종료)도 통과 → 벽시계 예산이 정확히 40초임을 못 박음.
Check-Equal '대조: 벽시계 예산은 정확히 40초 (경과 60 − 양보 20), 양보 20회' ("$((Elapsed) - $script:userYieldTotalMs / 1000)/$($script:yieldWaits)") '40/20'

# ── 11. 같은 팝업을 받는 이웃 자리들 (2026-12-27 '다른 창' 설계 나14 · 나16 · 나17) ─────────────────
# 키가 물러날 수 있게 되면 ①안 나간 키를 '선택' · '정리하기' 라고 적고 ②마무리 복구는 여덟 번을 12초에 다 써 오류로 끝납니다. 자리마다 문장을 워커에서 그대로 잘라 돌립니다.
function Get-WorkerStatement {
  # 조건 글이 맞고 글 안에 정해 둔 낱말이 든 문장을 찾습니다 (1곳이어야 돌림)
  param([string]$Type, [string]$Condition, [string]$Contains)
  return @($ast.FindAll({ param($n) $true }, $true) | Where-Object {
      ($_.GetType().Name -eq $Type) -and $_.Extent.Text.Contains($Contains) -and
      ($(if ($Type -eq 'WhileStatementAst') { $_.Condition.Extent.Text } else { $_.Clauses[0].Item1.Extent.Text }).Contains($Condition)) })
}
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Invoke-UserYieldWithDeadline')) { Invoke-Expression $definition }
$rgClearExit = @(2, 2, 2, 2)

# 11-1. 던전 마무리 복구(나14): 필드 · 팝업을 여덟 번 봅니다. 사용자 시간으로 물러난 Space 는 여덟 번에서 안 뺌
$recoveryIfs = @(Get-WorkerStatement -Type 'IfStatementAst' -Condition '$script:dgLastRun -and -not $onOptionsScreen -and -not $optionsByProbe -and -not $recoveryOnSelection' -Contains '마지막 판 복구')
Check-Equal '마무리 복구: 잘라 낼 if 문 1곳' $recoveryIfs.Count 1
if ($recoveryIfs.Count -eq 1) {
  $recoveryText = $recoveryIfs[0].Extent.Text
  Check-Equal '마무리 복구: exit 0 은 1곳' ([regex]::Matches($recoveryText, '(?m)^\s*exit 0\s*$').Count) 1
  $recoveryBlock = [scriptblock]::Create(($recoveryText -replace '(?m)^(\s*)exit 0\s*$', '$1$script:exitCode = 0; return'))
  function Invoke-RecoveryCase {
    # 값 = 기다림/Space/'선택' 줄/끝(0 = 복구 완료, 빈 값 = 여덟 번을 다 씀)
    param([string]$Screen = 'popup', $KeySeq = @(), $ReadSeq = @(), [int]$LoadingAfterKeyMs = 0, [string]$ScreenAfterYield = '')
    Reset-Case -Screen $Screen -KeySeq $KeySeq -ReadSeq $ReadSeq -LoadingAfterKeyMs $LoadingAfterKeyMs
    $script:screenAfterYield = $ScreenAfterYield
    $onOptionsScreen = $false; $optionsByProbe = $false; $recoveryOnSelection = $false
    . $recoveryBlock
    return ('{0}/{1}/{2}/{3}' -f $script:yieldWaits, $script:spacePresses, (Count-Log '나가기\(Space\) 선택 \(마지막 판 복구\)'), $script:exitCode)
  }
  Check-Equal '마무리 복구: 그냥 나가면 지금과 같음' (Invoke-RecoveryCase) '0/1/1/0'
  Check-Equal '마무리 복구: 사용자 시간으로 열 번 물러나도 여덟 번을 안 씀 (기다린 뒤 다시)' (Invoke-RecoveryCase -KeySeq (@('user-active') * 10)) '10/1/1/0'
  Check-Equal '마무리 복구: 앞으로 못 올림은 지금처럼 여덟 번을 쓰고 끝 (안 보낸 것은 안 적음)' (Invoke-RecoveryCase -KeySeq (@('not-foreground') * 10)) '0/0/0/'
  Check-Equal '마무리 복구: 못 올린 뒤 나간 것은 한 줄 · 복구 완료' (Invoke-RecoveryCase -KeySeq @('not-foreground', 'user-active', 'sent')) '1/1/1/0'
  # Space 뒤의 로딩은 필드도 팝업도 아닌 화면으로 읽힘 - 우리가 눌렀을 때만 더 기다리고, 안 눌렀으면 지금처럼 곧바로 다른 복구에 맡김
  Check-Equal '마무리 복구: Space 뒤 로딩이 두 번 보여도 끊지 않고 필드 두 번까지 봄 (걸린 초 = 1.5 네 번)' ("$(Invoke-RecoveryCase -LoadingAfterKeyMs 3500)/$(Elapsed)") '0/1/1/0/6'
  Check-Equal '마무리 복구: 안 누르고 만난 로딩 화면은 곧바로 맡김' ("$(Invoke-RecoveryCase -Screen 'loading')/$(Elapsed)") '0/0/0//0'
  Check-Equal '마무리 복구: 물러난 Space 는 누른 것이 아님 - 기다리는 사이 로딩으로 바뀌었으면 맡김 (걸린 초 = 양보 3)' ("$(Invoke-RecoveryCase -KeySeq @('user-active') -ScreenAfterYield 'loading')/$(Elapsed)") '1/0/0//3'
  # 세 글자(HUD · 목표 줄 · 가운데 글자)를 읽는 사이에 낀 기다림: 정하지 않고 여덟 번에서도 안 뺌. 화면이 안 찍힌 것은 지금처럼 한 번을 씀
  Check-Equal '마무리 복구: 목표 줄을 읽다 가려진 회전이 아홉 번 이어져도 여덟 번을 안 씀 (걷힌 뒤 필드 두 번으로 끝)' `
    (Invoke-RecoveryCase -Screen 'loading' -ReadSeq (@('', 'wait:loading', '') * 8 + @('', 'wait:field', ''))) '0/0/0/0'
  Check-Equal '마무리 복구: 가운데 글자를 읽다 가려진 사이 필드로 나감 → 정하지 않고 새로 읽음 (Space 0 · 끝)' (Invoke-RecoveryCase -Screen 'popup' -ReadSeq @('', '', 'wait:field')) '0/0/0/0'
  Check-Equal '마무리 복구: 목표 줄을 읽다 가려진 사이 팝업이 뜸 → 다음 회전의 새 판독으로 Space 한 번 (걸린 초 = 90 + 1.5 세 번)' `
    ("$(Invoke-RecoveryCase -Screen 'loading' -ReadSeq @('', 'wait:popup', ''))/$(Elapsed)") '0/1/1/0/94.5'
  Check-Equal '마무리 복구: 필드 증거 한 번 뒤의 섞인 회전은 이어진 수를 비움 (걸린 초 = 1.5 · 가려짐 90 + 1.5 · 1.5)' `
    ("$(Invoke-RecoveryCase -Screen 'field' -ReadSeq @('', '', '', '', 'wait:field', ''))/$(Elapsed)") '0/0/0/0/94.5'
  Check-Equal '마무리 복구: 화면이 안 찍힌 회전은 지금처럼 한 번을 씀 (여섯 번 뒤 필드 두 번 = 끝)' (Invoke-RecoveryCase -Screen 'field' -ReadSeq (@('lost', '', '') * 6)) '0/0/0/0'
  Check-Equal '마무리 복구: 일곱 번 안 찍히면 여덟 번을 다 쓰고 끝 (지금과 같음)' (Invoke-RecoveryCase -Screen 'field' -ReadSeq (@('lost', '', '') * 7)) '0/0/0/'
  Check-Equal '마무리 복구: 안 찍혔다가 같은 회전에 되살아난 것도 한 번을 씀 (여섯 번은 끝 · 일곱 번은 다 씀)' `
    ("$(Invoke-RecoveryCase -Screen 'field' -ReadSeq (@('', 'healed', '') * 6)) $(Invoke-RecoveryCase -Screen 'field' -ReadSeq (@('', 'healed', '') * 7))") '0/0/0/0 0/0/0/'
}

# 11-2. 사냥터 첫 화면 복귀(나17): '계속하기' 는 자리를 누르거나(글자를 찾음) ESC(못 찾음), 아이템 정리는 Space. 물러났으면 안 적고 다음 회전에서 다시
$huntReturns = @(Get-WorkerStatement -Type 'WhileStatementAst' -Condition '$returnDeadline' -Contains '아이템 정리 화면 감지')
Check-Equal '사냥터 복귀: 잘라 낼 while 문 1곳' $huntReturns.Count 1
if ($huntReturns.Count -eq 1) {
  $huntReturnBlock = [scriptblock]::Create($huntReturns[0].Extent.Text)
  function Invoke-HuntReturnCase {
    # 화면: 'cleanup' 아이템 정리 · 'popup' 탐험 계속 → 보낸 입력 뒤 'first'(첫 화면). 값 = 키/누르기/기다림/줄 수/첫 화면
    param([string]$Screen, [bool]$HasPoint = $false, $KeySeq = @(), $SendSeq = @(), $ActiveSeq = @(), $ReadSeq = @(), [string]$LogPattern)
    # 가짜는 이 함수 안에만 있습니다
    function Find-HtEntryButtonPoint { param($Game) if (-not (Step-ReadPlan)) { return $null }; if ($script:screen -eq 'first') { return [pscustomobject]@{ X = 1; Y = 1 } }; return $null }
    function Get-GameOcrText { param($Game) if (-not (Step-ReadPlan)) { return '' }; if ($script:screen -eq 'cleanup') { return '정리 대상' } elseif ($script:screen -eq 'popup') { return '던전 탐험을 계속하시겠습니까?' }; return '' }
    function Find-GameTextPoint { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $SearchText) if (-not (Step-ReadPlan)) { return $null }; if ($HasPoint -and $script:screen -eq 'popup') { return [pscustomobject]@{ X = 7; Y = 8 } }; return $null }
    function Press-KeyOnce {
      param($VirtualKey)
      $r = $(if ($script:keyIdx -lt $script:keySeq.Count) { $script:keySeq[$script:keyIdx] } else { 'sent' }); $script:keyIdx++
      $script:lastKeyPerformed = ($r -eq 'sent'); $script:lastKeySkipReason = $(if ($r -eq 'sent') { '' } else { $r })
      if ($r -eq 'sent') { $script:spacePresses++; $script:keysPressed += [int]$VirtualKey; $script:screen = 'first' }
    }
    function Click-ScreenPoint { param($X, $Y) Invoke-ClickModel; if ($script:lastClickPerformed) { $script:screen = 'first' } }
    function Close-WeeklyCoopResetPopup { param($Game, $LogPrefix) return $false }
    function Test-NoticeBoardPopup { param($Game) return $false }
    function Find-HtNewMissionPoint { param($Game) return $null }
    Reset-Case -Screen $Screen -KeySeq $KeySeq -SendSeq $SendSeq -ActiveSeq $ActiveSeq -ReadSeq $ReadSeq
    $script:keysPressed = @()
    $returnDeadline = (Get-Date).AddSeconds(40); $returnSeenYieldMs = [double]0; $returnedToEntry = $false
    . $huntReturnBlock
    return ('{0}/{1}/{2}/{3}/{4}' -f ($script:keysPressed -join ' '), $script:clicksSent, $script:yieldWaits, (Count-Log $LogPattern), $returnedToEntry)
  }
  $cleanupLog = 'Space로 정리하기'; $continueLog = '계속하기 선택'
  Check-Equal "사냥터 복귀: 정리 Space 가 나가면 지금과 같음" (Invoke-HuntReturnCase -Screen 'cleanup' -LogPattern $cleanupLog) '32/0/0/1/True'
  Check-Equal "사냥터 복귀: 물러난 정리 Space 는 안 적고, 손을 대고 있으면 다음 회전에서 기다린 뒤 다시 한 줄" `
    (Invoke-HuntReturnCase -Screen 'cleanup' -KeySeq @('user-active', 'sent') -ActiveSeq @($false, $false, $true) -LogPattern $cleanupLog) '32/0/1/1/True'
  Check-Equal "사냥터 복귀: '계속하기' 자리를 못 찾아 ESC - 나가면 지금과 같음" (Invoke-HuntReturnCase -Screen 'popup' -LogPattern $continueLog) '27/0/0/1/True'
  Check-Equal "사냥터 복귀: 물러난 ESC 는 안 적고 다음 회전에서 다시" (Invoke-HuntReturnCase -Screen 'popup' -KeySeq @('user-active', 'sent') -LogPattern $continueLog) '27/0/0/1/True'
  Check-Equal "사냥터 복귀: '계속하기' 자리를 누름 - 눌리면 지금과 같음" (Invoke-HuntReturnCase -Screen 'popup' -HasPoint $true -LogPattern $continueLog) '/1/0/1/True'
  Check-Equal "사냥터 복귀: 물러난 누르기는 안 적고 다음 회전에서 다시" (Invoke-HuntReturnCase -Screen 'popup' -HasPoint $true -SendSeq @('user-active', 'sent') -LogPattern $continueLog) '/1/0/1/True'
  Check-Equal "사냥터 복귀: 커서 미확인 누르기도 안 적음" (Invoke-HuntReturnCase -Screen 'popup' -HasPoint $true -SendSeq @('cursor-not-ready', 'sent') -LogPattern $continueLog) '/1/0/1/True'
  # 팝업 글자를 읽은 뒤 누를 자리를 찾는 사이 가려졌다 걷힘: 자리를 못 찾았다고 ESC 를 보내지 않습니다 (그사이 화면이 바뀌었으면 ESC 가 다른 창을 닫음)
  Check-Equal "사냥터 복귀: 자리를 찾는 사이 가려진 동안 첫 화면으로 바뀜 → ESC 0 · 새로 읽어 끝" `
    (Invoke-HuntReturnCase -Screen 'popup' -ReadSeq @('', '', 'wait:first') -LogPattern $continueLog) '/0/0/0/True'
  Check-Equal "사냥터 복귀: 가려졌다 걷혀도 팝업이 그대로면 다음 회전의 새 판독으로 ESC 한 번" `
    ("$(Invoke-HuntReturnCase -Screen 'popup' -ReadSeq @('', '', 'wait:popup') -LogPattern $continueLog)/$(Elapsed)") '27/0/0/1/True/98'
  Check-Equal "사냥터 복귀: 자리를 찾는 사이 화면이 안 찍힌 때도 그 회전에는 ESC 를 안 보냄 (되살아난 뒤 한 번)" `
    ("$(Invoke-HuntReturnCase -Screen 'popup' -ReadSeq @('', '', 'lost') -LogPattern $continueLog)/$(Elapsed)") '27/0/0/1/True/10'
  Check-Equal "사냥터 복귀: 팝업 글자를 읽다 기다린 회전도 ESC 를 안 보내고 다음 회전의 새 판독으로 한 번" `
    ("$(Invoke-HuntReturnCase -Screen 'popup' -ReadSeq @('', 'wait:popup', '') -LogPattern $continueLog)/$(Elapsed)") '27/0/0/1/True/98'
  Check-Equal "사냥터 복귀: 가려졌다 걷힌 뒤 자리를 찾았으면 그대로 누름 (누르기는 물림이 받음)" `
    (Invoke-HuntReturnCase -Screen 'popup' -HasPoint $true -ReadSeq @('', '', 'wait:popup') -LogPattern $continueLog) '/1/0/1/True'
}

# 11-3. 던전 '계속하기' 두 자리(나16): 글자를 못 찾으면 ESC. 물러난 ESC 는 '선택' 이라고 안 적음. 값 = ESC/줄
foreach ($continuePlace in @(
    @{ Name = "'다음 층으로' 뒤"; Condition = '$floorContPoint'; Contains = "'다음 층으로' 전환 대기" },
    @{ Name = "'다시 하기' 뒤"; Condition = '$contPoint'; Contains = "'다시 하기' 복귀 대기" })) {
  $continueIfs = @(Get-WorkerStatement -Type 'IfStatementAst' -Condition $continuePlace.Condition -Contains $continuePlace.Contains | Where-Object { $_.Clauses[0].Item1.Extent.Text -ceq $continuePlace.Condition })
  Check-Equal "던전 계속하기 $($continuePlace.Name): 잘라 낼 if 문 1곳" $continueIfs.Count 1
  if ($continueIfs.Count -ne 1) { continue }
  $continueBlock = [scriptblock]::Create($continueIfs[0].Extent.Text)
  foreach ($continueCase in @(@{ Key = 'sent'; Name = '나가면 지금과 같음'; Expect = '1/1' }, @{ Key = 'user-active'; Name = '물러나면 안 적음'; Expect = '0/0' }, @{ Key = 'not-foreground'; Name = '앞으로 못 올려도 안 적음'; Expect = '0/0' })) {
    Reset-Case -Screen 'popup' -KeySeq @($continueCase.Key)
    $floorContPoint = $null; $contPoint = $null
    foreach ($serialMatch in [regex]::Matches($continueIfs[0].Extent.Text, '\$script:captureFailSerial -eq \$(\w+)')) { Set-Variable -Name $serialMatch.Groups[1].Value -Value $script:captureFailSerial }   # 읽는 사이 아무 일도 없었음
    . $continueBlock
    Check-Equal "던전 계속하기 $($continuePlace.Name): ESC 가 $($continueCase.Name)" ("$($script:spacePresses)/$((Count-Log '계속하기 선택'))") $continueCase.Expect
  }
}

# 11-4. 같은 두 자리에서 글자를 읽은 뒤 자리를 찾는 사이의 기다림 (나16). 가운데 글자를 읽기 바로 앞(번호 잡기)부터 '계속하' if 문까지의 문장들을 워커에서 그대로 잘라 한 회전만 돌립니다
#   값 = ESC/누르기/'선택' 줄/걸린 초. ESC 는 던전 창을 통째로 닫는 키라, 자리를 못 찾은 까닭이 기다림이면 보내지 않습니다
foreach ($continuePlace in @(
    @{ Name = "'다음 층으로' 뒤"; Read = '$floorCenterNow'; Condition = "`$floorCenterNow.Contains('계속하')" },
    @{ Name = "'다시 하기' 뒤"; Read = '$centerNow'; Condition = "`$centerNow.Contains('계속하')" })) {
  $popupIfs = @(Get-WorkerStatement -Type 'IfStatementAst' -Condition $continuePlace.Condition -Contains '계속하기 선택' | Where-Object { $_.Clauses[0].Item1.Extent.Text -ceq $continuePlace.Condition })
  Check-Equal "던전 계속하기 $($continuePlace.Name): 팝업 if 문 1곳" $popupIfs.Count 1
  if ($popupIfs.Count -ne 1) { continue }
  $siblings = @($popupIfs[0].Parent.Statements); $popupAt = [Array]::IndexOf($siblings, $popupIfs[0]); $readAt = -1
  for ($i = $popupAt - 1; $i -ge 0; $i--) { if ($siblings[$i].Extent.Text.StartsWith("$($continuePlace.Read) = ")) { $readAt = $i; break } }
  # 가운데 글자를 읽는 문장 바로 앞이 번호를 잡는 대입이면 거기부터 (없으면 읽는 문장부터 - 고치기 전 소스도 돌아가게)
  $startAt = $readAt; if (($readAt -gt 0) -and ($siblings[$readAt - 1].Extent.Text -match '^\$\w+Serial = \$script:captureFailSerial$')) { $startAt = $readAt - 1 }
  Check-Equal "던전 계속하기 $($continuePlace.Name): 읽기 바로 앞에서 번호를 잡고, 읽기 바로 뒤가 팝업 if" ("$($readAt - $startAt)/$($popupAt - $readAt)") '1/1'
  $turnBlock = [scriptblock]::Create("do {`n" + ((@($siblings[$startAt..$popupAt]) | ForEach-Object { $_.Extent.Text }) -join "`n") + "`n} while (`$false)")
  foreach ($turnCase in @(
      @{ Name = '끼지 않음 - 지금과 같음'; Read = @('', ''); Expect = '1/0/1/1' },
      @{ Name = '자리를 찾는 사이 가려진 동안 화면이 바뀜 → ESC 0'; Read = @('', 'wait:loading'); Expect = '0/0/0/91' },
      @{ Name = '자리를 찾는 사이 가려졌다 걷힘(팝업 그대로) → 이번 회전은 안 보냄'; Read = @('', 'wait:popup'); Expect = '0/0/0/91' },
      @{ Name = '가운데 글자를 읽다 기다린 회전도 안 보냄 (다음 회전이 새로 읽음)'; Read = @('wait:popup', ''); Expect = '0/0/0/91' },
      @{ Name = '자리를 찾는 사이 화면이 안 찍힘 → 안 보냄'; Read = @('', 'lost'); Expect = '0/0/0/1' })) {
    Reset-Case -Screen 'popup' -ReadSeq $turnCase.Read
    . $turnBlock
    Check-Equal "던전 계속하기 $($continuePlace.Name): $($turnCase.Name)" ("$($script:spacePresses)/$($script:clicksSent)/$((Count-Log '계속하기 선택'))/$(Elapsed)") $turnCase.Expect
  }
}

# 11-5. '다시 하기' 뒤 옵션 화면 없이 곧장 던전 안인지 (파티 재입장). 추적기의 층 · 구역과 HUD 가 두 회전 이어지면 재입장으로 칩니다. 둘을 읽는 사이 기다렸거나 화면이 끊겼으면 서로 다른
#   때의 화면이라 안 셉니다 - 옛 추적기의 목표와 필드의 HUD 를 합치면 나간 것을 재입장으로 보고, 커스텀은 필드에서 입장 후 키까지 보냅니다 (2026-12-27 구현 리뷰)
#   읽는 차례 = 추적기 · HUD. 값 = 이어진 수/재입장으로 침
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Test-DgQuestStageMatch')) { Invoke-Expression $definition }
$reenterIfs = @(Get-WorkerStatement -Type 'IfStatementAst' -Condition '-not $script:screenCaptureFailing' -Contains '$waitQuestText = ' | Where-Object { $_.Clauses[0].Item1.Extent.Text -ceq '-not $script:screenCaptureFailing' })
Check-Equal '재입장 감지: 잘라 낼 if 문 1곳' $reenterIfs.Count 1
if ($reenterIfs.Count -eq 1) {
  $reenterBlock = [scriptblock]::Create("do {`n" + $reenterIfs[0].Extent.Text + "`n} while (`$false)")
  function Invoke-ReenterCase {
    param([int]$Turns, $ReadSeq = @())
    # 가짜는 이 함수 안에만 있습니다. inside = 던전 안(목표 + HUD) · field = 필드(다른 글 + HUD)
    function Test-HomeEndEscHud { param($Game) if (-not (Step-ReadPlan)) { return $false }; return ($script:screen -in @('field', 'inside')) }
    function Get-GameRegionOcrText {
      param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine)
      if (-not (Step-ReadPlan)) { return '' }
      if ($script:screen -eq 'inside') { return '던전 클리어 심층 2층 1구역 클리어' }
      return '주간 목표 모험가 길드의 정기 의뢰'
    }
    Reset-Case -Screen 'inside' -ReadSeq $ReadSeq
    $insideStreak = 0; $reenteredInside = $false; $ndStage = '2-1'
    for ($turn = 1; $turn -le $Turns -and -not $reenteredInside; $turn++) { . $reenterBlock }
    return "$insideStreak/$reenteredInside"
  }
  Check-Equal '재입장 감지: 한 번으로는 안 침' (Invoke-ReenterCase -Turns 1) '1/False'
  Check-Equal '재입장 감지: 두 번 이어지면 재입장 (지금과 같음)' (Invoke-ReenterCase -Turns 2) '2/True'
  Check-Equal '재입장 감지: 추적기를 읽고 HUD 를 읽는 사이 가려진 동안 필드로 나감 → 안 셈' (Invoke-ReenterCase -Turns 1 -ReadSeq @('', 'wait:field')) '0/False'
  Check-Equal '재입장 감지: 앞에 한 번 세었어도 그런 회전을 둘째로 치지 않음' (Invoke-ReenterCase -Turns 2 -ReadSeq @('', '', '', 'wait:field')) '0/False'
  Check-Equal '재입장 감지: 섞인 회전은 이어진 수를 비움 (걷힌 뒤에도 안이면 깨끗한 두 번부터)' `
    ("$(Invoke-ReenterCase -Turns 3 -ReadSeq @('', '', '', 'wait:inside', '', '')) $(Invoke-ReenterCase -Turns 4 -ReadSeq @('', '', '', 'wait:inside', '', '', '', ''))") '1/False 2/True'
  Check-Equal '재입장 감지: 추적기를 읽다 기다린 회전도 안 셈 (다음 회전이 둘 다 새로 읽음)' (Invoke-ReenterCase -Turns 1 -ReadSeq @('wait:inside', '')) '0/False'
  Check-Equal '재입장 감지: 화면이 끊겼다 같은 회전에 되살아난 것도 안 셈' ("$(Invoke-ReenterCase -Turns 1 -ReadSeq @('healed', '')) $(Invoke-ReenterCase -Turns 1 -ReadSeq @('', 'healed'))") '0/False 0/False'
  Check-Equal '재입장 감지: 안 찍힌 회전은 지금처럼 비움' ("$(Invoke-ReenterCase -Turns 2 -ReadSeq @('', '', 'lost', '')) $(Invoke-ReenterCase -Turns 2 -ReadSeq @('', '', '', 'lost'))") '0/False 0/False'
}

# ── 9. 소스 구조 단언 (주석 제거본) ─────────────────────────────────────────────
$code = (($blockText -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
Check-Equal '구조: 첫 클릭·루프 서두에서 사유 메타 초기화 2곳' ([regex]::Matches($code, "\`$script:lastClickSkipReason = ''").Count) 2
Check-Equal '구조: 마감 조건식이 양보 차분 반영' ($code -match 'while \(\(Get-Date\) -lt \(Get-YieldAdjustedDeadline -Deadline \(\[ref\]\$fieldDeadline\) -SeenYieldMs \(\[ref\]\$fieldSeenYieldMs\)\)\)') $true
Check-Equal '구조: 캡처 실패 재설정 시 기준값 갱신' ([regex]::Matches($code, '\$fieldSeenYieldMs = \[double\]\$script:userYieldTotalMs').Count) 2
Check-Equal '구조: 판독 뒤·분기 전 게이트 (probeFailed 검사 다음, exitStep 앞)' ($code -match '(?s)if \(\$probeFailed\) \{ continue \}\s*if \(Test-UserRecentlyActive\) \{.{0,200}?\$fieldStreak = 0.{0,40}?continue.{0,40}?\}\s*\$exitStep = Get-DgLastRunExitStep') $true
Check-Equal '구조: 양보 되돌림은 user-active 만 (cursor-not-ready 는 소모)' ([regex]::Matches($code, "lastClickSkipReason -eq 'user-active'").Count) 2
Check-Equal '구조: 옛 무조건 로그 문구 없음' ($code -notmatch '나가며 자동화를 마칩니다') $true
# 'continue 제거' 는 루프 끝이라 행동상 동등 - 형제 루프와 같은 계약(닫은 회전은 재판독)을 구조로만 고정합니다
Check-Equal "구조: 'wait' 전용 스윕 + continue (정확 매치)" ($code -match "(?s)if \(\`$exitStep -eq 'wait'\) \{\s*if \(Invoke-PurchasePopupSweep -Game \`$Game\) \{ continue \}") $true
Check-Equal '구조: 스윕 호출은 블록에 1곳, reclick 분기 뒤' (([regex]::Matches($code, 'Invoke-PurchasePopupSweep').Count -eq 1) -and ($code.IndexOf('Invoke-PurchasePopupSweep') -gt $code.IndexOf("-eq 'reclick'"))) $true

exit $fails
