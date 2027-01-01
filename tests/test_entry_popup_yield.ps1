# 입장 직후 팝업 정리(Invoke-AfterEntryKeys 가 부르는 Close-AfterEntryPurchasePopup)와 클리어 대기의 구매 팝업 분기 - 사용자 조작 양보 계약 (2026-09-13)
#
# 09-13 실기가 새로 잡은 자리(09-09 감사 목록에 없었음). 회복 물약 팝업은 던전 안에 들어간 뒤 뜨므로 공용
# 스윕이 아니라 이 두 자리가 실제로 만납니다. 둘 다 전송은 세지만 user-active 를 구분하지 않았습니다.
# 고정하는 계약(설계 합의):
#   자리 1: 전송 → 클릭 +1 / user-active → 사유 로그 + Wait-UserYieldEnd + $popupTry-- (시도 미소모, 같은 번호 재탐색)
#           / cursor-not-ready → 시도 소모. 4회째는 클릭 없이 잔존 판정(클릭보다 앞이라 되돌림은 1~3회에서만).
#   자리 2: 사유 3갈래 로그만. user-active 도 **기다리지 않고** 1초 뒤 다음 감지 (600초 감시형 - 컷신 처리와 같은 방식).
#           가루 부활 직후의 표시(PowderPopupSeen - 가루 부족 판단은 다음 유효 표본, 2026-11-26)는 사유와 무관하게 서고, 마감 · 정착 창은 건드리지 않음.
#           정착 창이 지난 시각 · 전투 연장 한도 · 일반 갈래(새 상태 포함)의 표시 안 섬도 고정 (2026-11-26 검토).
#           블록 실행의 로그는 갈래마다 한 줄뿐 · 팝업을 본 순간에는 가루 부족을 말하지 않음 · 소스 단언은 공용 주석 제거 사본으로 (2026-11-27 사후 리뷰).
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$root = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $root 'mabinogi_run_once.ps1'
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Invoke-AfterEntryKeys', 'Close-AfterEntryPurchasePopup', 'Get-InputSkipText')) {
  Invoke-Expression $definition
}

$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -eq "$Expected") { "OK   $Name" }
  else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }
}
$game = $null

# ── 모의 ─────────────────────────────────────────────────────────────────────
$script:vclock = [datetime]'2026-01-01 00:00:00'
function Get-Date { return $script:vclock }
function Start-Sleep { param([int]$Milliseconds, [int]$Seconds) $ms = $Milliseconds; if ($Seconds) { $ms = $Seconds * 1000 }; $script:vclock = $script:vclock.AddMilliseconds($ms) }
function Focus-Game { param($Game) }
function Move-CursorOutsideGame { param($Game) }   # 창 밖 조작 모형 - 대피 게이트가 안 도는 상황
function Write-RunLog { param([string]$Message) $script:logs += $Message }
function Press-KeyVerified { param($Game, $VirtualKey, $Label) $script:keysSent += $Label; $true }
function Test-GameCovered { param($Game) return $false }      # 안 가려짐 · 앞 창 · 손 뗌 - 가려진 때는 test_cover_read_entry 의 R18
function Test-GameForeground { param($Game) return $true }
function Test-HomeEndEscHud { param($Game) return $true }     # 양보한 뒤에도 게임플레이 화면 - 판이 끝나 있던 때는 test_cover_read_entry 의 K1
function Get-UserHandsOffSeconds { return 99.0 }
function Test-ReconnectDialogVisible { param($Game) return $false }   # '서버 접속 종료' 창 없음 - 떠 있는 때는 test_reconnect_dialog_wait 4절
function Get-KeyDisplayName { param($Key) "K$Key" }
$rgPopupClose = @(1,1,1,1)
$afterEntryActions = @(@{ Key = 32; Label = '자동출발' })
$afterEntryDelayMs = 100
# 팝업 상태: 남은 연쇄 개수. 전송된 클릭이 하나를 닫음.
$script:popupChain = 0
function Find-GameTextPoint { param($Game,$ReferenceX,$ReferenceY,$RegionWidth,$RegionHeight,$SearchText) if ($script:popupChain -gt 0) { [pscustomobject]@{ X = 640; Y = 500 } } else { $null } }
$script:sendSeq = @(); $script:sendIdx = 0
function Click-ScreenPoint {
  param($X, $Y)
  $r = 'sent'
  if ($script:sendIdx -lt $script:sendSeq.Count) { $r = $script:sendSeq[$script:sendIdx]; $script:sendIdx++ }
  $script:lastClickPerformed = ($r -eq 'sent')
  $script:lastClickSkipReason = if ($r -eq 'sent') { '' } else { $r }
  $script:lastClickSkipDetail = $(if ($r -eq 'user-active') { $script:skipDetail } else { '' })
  if ($r -eq 'sent') { $script:clicksSent++; $script:popupChain-- }
}
$script:userBusyMs = 0
function Wait-UserYieldEnd {
  param($Game, $Context)
  $script:yieldCalls++; $script:yieldContexts += $Context
  if ($script:userBusyMs -le 0) { return }
  $script:vclock = $script:vclock.AddMilliseconds($script:userBusyMs); $script:userYieldTotalMs += $script:userBusyMs; $script:userTouchTotalMs += $script:userBusyMs; $script:userBusyMs = 0
  if ($script:popupGoneDuringYield) { $script:popupChain = 0 }   # 양보 중 사용자가 닫음
}
function Reset-Case {
  param([int]$Chain = 1, $SendSeq = @(), [int]$BusyMs = 3000, [bool]$GoneDuringYield = $false)
  $script:vclock = [datetime]'2026-01-01 00:00:00'
  $script:popupChain = $Chain; $script:popupGoneDuringYield = $GoneDuringYield
  $script:logs = @(); $script:keysSent = @(); $script:clicksSent = 0; $script:yieldCalls = 0; $script:yieldContexts = @()
  $script:userBusyMs = $BusyMs; $script:userYieldTotalMs = [double]0; $script:userTouchTotalMs = [double]0
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = 'user-active'; $script:skipDetail = 'touching'   # 잔존 메타 · 물러난 까닭의 자세한 값
  $script:screenCaptureFailing = $false
  $script:sendIdx = 0; $script:sendSeq = @($SendSeq)
}
function Count-Log { param([string]$Pattern) @($script:logs | Where-Object { $_ -match $Pattern }).Count }

# ── 1. 자리 1 기준 동작 ────────────────────────────────────────────────────────
Reset-Case -Chain 0
Invoke-AfterEntryKeys -Game $game -LogPrefix '[심층]'
Check-Equal '팝업 없음: 클릭 0, 키 입력 진행, 잔존 메타 오발동 없음' ("$($script:clicksSent)/$($script:keysSent.Count)/$($script:yieldCalls)") '0/1/0'

Reset-Case -Chain 1
Invoke-AfterEntryKeys -Game $game -LogPrefix '[심층]'
Check-Equal '팝업 1개: 1클릭으로 닫고 키 입력' ("$($script:clicksSent)/$((Count-Log '닫은 뒤 키 입력 진행'))/$($script:keysSent.Count)") '1/1/1'

# ── 2. ★ user-active 취소는 시도를 쓰지 않는다 ─────────────────────────────────
#    취소 3회 뒤 전송. 예전엔 취소가 4회 시도를 소모해 '한 번도 보내지 못했습니다(커서 확인)' 경고 + 키 입력.
Reset-Case -Chain 1 -SendSeq @('user-active','user-active','user-active','sent')
Invoke-AfterEntryKeys -Game $game -LogPrefix '[심층]'
Check-Equal '취소 3회: 그래도 닫힘 (시도 미소모)' ("$($script:clicksSent)/$($script:popupChain)") '1/0'
Check-Equal '취소 3회: 사유 로그 3 + 양보 호출 3' ("$((Count-Log '구매 팝업 감지 - 닫기 클릭을 건너뜀 \(사용자 조작\) - 기다린 뒤 재확인'))/$($script:yieldCalls)") '3/3'
Check-Equal '취소 3회: 옛 커서 실패 경고 없음' ((Count-Log '보내지 못했습니다') + (Count-Log '커서 확인')) 0
Check-Equal '취소 3회: 정상 닫힘 로그 후 키 입력' ("$((Count-Log '닫은 뒤 키 입력 진행'))/$($script:keysSent.Count)") '1/1'

#    다른 창에 가려져 물러난 것도 같은 길 - 적는 까닭만 다름 (2026-12-27 '다른 창' 설계 나40)
Reset-Case -Chain 1 -SendSeq @('user-active','sent'); $script:skipDetail = 'covered'
Invoke-AfterEntryKeys -Game $game -LogPrefix '[심층]'
Check-Equal "가려져 물러남: 까닭 '다른 창에 가려짐' 1 · '사용자 조작' 0 · 양보 1 · 닫힌 뒤 키 1" ("$((Count-Log '구매 팝업 감지 - 닫기 클릭을 건너뜀 \(다른 창에 가려짐\)'))/$((Count-Log '사용자 조작'))/$($script:yieldCalls)/$($script:keysSent.Count)") '1/0/1/1'

#    양보 중 사용자가 팝업을 닫음 → 재탐색에서 없음 → 이미 봤으므로 연쇄 재확인(1.2초) 한 번 뒤 종료, 클릭 0
Reset-Case -Chain 1 -SendSeq @('user-active') -GoneDuringYield $true
Invoke-AfterEntryKeys -Game $game -LogPrefix '[심층]'
Check-Equal '양보 중 소멸: 재클릭 0, 연쇄 재확인 뒤 종료' ("$($script:clicksSent)/$($script:yieldCalls)") '0/1'
Check-Equal '양보 중 소멸: 잔존 경고 없음 (봤지만 닫힘)' (Count-Log '남아 있습니다') 0

# ── 3. cursor-not-ready 는 기존대로 시도를 쓴다 (3회 → 잔존 경고 + 키 입력 진행) ──
Reset-Case -Chain 1 -SendSeq @('cursor-not-ready','cursor-not-ready','cursor-not-ready','sent')
Invoke-AfterEntryKeys -Game $game -LogPrefix '[심층]'
Check-Equal '커서 실패 3회: 클릭 0 + 양보 없음 (시도 소모)' ("$($script:clicksSent)/$($script:yieldCalls)") '0/0'
Check-Equal '커서 실패 3회: 0회 잔존 경고(커서 확인) + 키 입력 진행' ("$((Count-Log '한 번도 보내지 못했습니다\(커서 확인\)'))/$($script:keysSent.Count)") '1/1'

# ── 4. 연쇄 팝업 + 취소 섞임: 2개 연쇄, 첫 클릭 취소 → 전송 → 전송 ─────────────
Reset-Case -Chain 2 -SendSeq @('user-active','sent','sent')
Invoke-AfterEntryKeys -Game $game -LogPrefix '[심층]'
Check-Equal '연쇄 2 + 취소 1: 전송 2회로 모두 닫힘' ("$($script:clicksSent)/$($script:popupChain)") '2/0'

# ── 5. 자리 2: 클리어 대기의 팝업 블록을 AST 로 잘라 **1회 루프 안에서 실행** ──────────────
# 구현 리뷰 지적: 문구 존재·IndexOf 비교만으로는 여신상 대입 삭제·분기 조건 변경·% 2 게이트 제거를 못 잡았다
# (IndexOf 가 -1 이어도 '< 양수' 로 통과). 실제 `if ($popupClosePoint) { … continue }` 블록을 잘라 1회 루프에
# 넣어 돌리면 로그 분류·상태 변수 두 개·1초 대기·양보 미호출·continue 까지 실행으로 확인된다.
$tokens = $null; $parseErrors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$tokens, [ref]$parseErrors)
$popupIf = $ast.Find({
    param($n)
    $n -is [System.Management.Automation.Language.IfStatementAst] -and
    $n.Clauses[0].Item1.Extent.Text -eq '$popupClosePoint' -and
    $n.Extent.Text -match '구매 팝업 감지 - 닫기 클릭"'
  }, $true)
Check-Equal '클리어 대기: 팝업 if 블록 추출' ($null -ne $popupIf) $true
# 1회 루프로 감싸 continue 를 소비합니다 - 블록 뒤에 도달하면 $reachedAfter 가 참 (continue 가 없으면 실패)
$popupLoop = [scriptblock]::Create("for (`$__once = 0; `$__once -lt 1; `$__once++) {`n" + $popupIf.Extent.Text + "`n`$script:reachedAfter = `$true`n}")
$script:contentTag = '[심층]'
# 2026-09-25 상태 머신: 블록이 Register-RevivePurchasePopup 을 부르므로 운영 정의를 추출해 둡니다 (사본 재구현 금지)
Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Register-RevivePurchasePopup')))
Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('New-ReviveState')))   # 2026-11-26: 훅이 표시 말고 다른 키를 바꾸지 않는지 운영 상태 키 전부로 봄
# 2026-11-27 사후 리뷰 뒤 내부 검토: 갈래마다 남는 로그 한 줄의 글자 (창이 지난 시각 · 다른 종류 pending 에서도 정확히 이 줄 하나 - 로그 문자열 안 $(if …) 로 조건부 꼬리를 붙이는 꼴을 잡음)
$powderLogByClick = @{
  'sent'             = '[심층] 부활 직후 구매 팝업 - 닫기 클릭'
  'user-active'      = '[심층] 부활 직후 구매 팝업 - 닫기 클릭을 건너뜀 (사용자 조작) - 다음 감지에서 재시도'
  'cursor-not-ready' = '[심층] 부활 직후 구매 팝업 - 커서 확인 실패로 닫기 클릭을 건너뜀 (다음 감지에서 재시도)'
}
$plainLogByClick = @{
  'sent'             = '[심층] 구매 팝업 감지 - 닫기 클릭'
  'user-active'      = '[심층] 구매 팝업 감지 - 닫기 클릭을 건너뜀 (사용자 조작) - 다음 감지에서 재시도'
  'cursor-not-ready' = '[심층] 구매 팝업 감지 - 커서 확인 실패로 닫기 클릭을 건너뜀 (다음 감지에서 재시도)'
}
$powderWords = '가루 부족|가루가|재료 부족|부족 추정'   # 팝업을 본 순간에 나오면 안 되는 말 (옛 문구 '재료 부족 추정' 포함)
function Run-PopupBlock {
  param([bool]$Pending, [string]$Kind, [string]$Click, $Pnb = [datetime]'2026-01-01 00:00:05', [bool]$Episode = $true, [int]$Dispatched = 1, [bool]$SeenBefore = $false, [string]$SkipDetail = 'touching')
  $script:vclock = [datetime]'2026-01-01 00:00:00'
  $script:logs = @(); $script:yieldCalls = 0; $script:clicksSent = 0; $script:reachedAfter = $false
  $script:userBusyMs = 3000
  $script:sendIdx = 0; $script:sendSeq = @($Click); $script:skipDetail = $SkipDetail
  $script:popupChain = 1
  $popupClosePoint = [pscustomobject]@{ X = 640; Y = 500 }
  # 2026-09-25 상태 머신: 팝업 훅은 $reviveState.Pending/.PendingKind 를 읽고 Register-RevivePurchasePopup 이 해시테이블을 제자리 갱신
  # 2026-11-26: 상태는 운영 New-ReviveState 위에 채웁니다 - 정착 창(PendingNotBefore)은 미래 시각(훅이 창 안 팝업을 건너뛰거나 창을 지우는 변이를 잡으려고),
  # 마감($deadline)도 미리 정해 훅이 건드리지 않는지 보고, 블록 뒤 PowderPopupSeen 말고 바뀐 키가 없는지 키 전부를 견줍니다
  $reviveState = New-ReviveState
  $reviveState.Pending = $Pending; $reviveState.PendingKind = $Kind; $reviveState.Dispatched = $Dispatched; $reviveState.Episode = $Episode
  $reviveState.EpisodeSince = $(if ($Episode) { [datetime]'2026-01-01 00:00:00' } else { $null }); $reviveState.PendingNotBefore = $Pnb
  $reviveState.PowderPopupSeen = $SeenBefore   # 2026-11-27: 표시가 이미 선 상태(같은 R 의 둘째 팝업 회전)로도 돌려 봅니다 - 그 회전에만 마감 · 상태를 건드리는 꼴
  $stateBefore = @{}; foreach ($stateKey in @($reviveState.Keys)) { $stateBefore[$stateKey] = $reviveState[$stateKey] }
  $deadline = [datetime]'2026-01-01 00:10:00'
  $extendLimit = [datetime]'2026-01-01 00:30:00'   # 2026-11-26 검토 tests-1: 훅이 전투 연장 한도도 건드리지 않는지 (밀면 닫히지 않는 팝업에서 연장 절이 영영 열림)
  $Game = $null
  # 점소싱(.) 으로 실행 - & 로 부르면 새 스코프라 블록 안의 지역 변수 대입이 이 함수의 지역 변수에 닿지 않는다
  # (PS 5.1: 읽기는 부모로 올라가지만 쓰기는 새 변수를 만듦)
  # 2026-11-27: 블록이 내보내는 값을 받아 둡니다 - 팝업 블록은 클리어 대기 함수 안에서 돌므로 값이 새면 그 함수의 반환값('clear' · 'left' 등)에 섞입니다. @( ) 안의 점소싱도 같은 스코프입니다
  $blockOut = @(. $popupLoop)
  return [pscustomobject]@{
    Out = $blockOut.Count
    Statue = $reviveState.StatueMode; Pending = $reviveState.Pending; Dispatched = $reviveState.Dispatched; Seen = [bool]$reviveState.PowderPopupSeen
    DeadlineSame = ($deadline -eq [datetime]'2026-01-01 00:10:00'); PnbSame = ($reviveState.PendingNotBefore -eq $Pnb); ExtendSame = ($extendLimit -eq [datetime]'2026-01-01 00:30:00')
    KeysChanged = ((@(@($reviveState.Keys) | Where-Object { ($_ -ne 'PowderPopupSeen') -and -not ($stateBefore.ContainsKey($_) -and ("$($stateBefore[$_])" -eq "$($reviveState[$_])")) }) + @(@($stateBefore.Keys) | Where-Object { -not $reviveState.ContainsKey($_) })) -join ',')
    Sleep = (($script:vclock - [datetime]'2026-01-01 00:00:00').TotalSeconds)
    Yield = $script:yieldCalls; After = $script:reachedAfter; Logs = $script:logs
  }
}
# 일반 상태 × 클릭 3종
$r = Run-PopupBlock -Pending $false -Kind '' -Click 'sent'
Check-Equal '클리어 일반/전송: 닫기 로그 + 1초 + continue + 양보 없음' ("$((@($r.Logs | Where-Object { $_ -match '구매 팝업 감지 - 닫기 클릭$' })).Count)/$($r.Sleep)/$($r.After)/$($r.Yield)") '1/1/False/0'
$r = Run-PopupBlock -Pending $false -Kind '' -Click 'user-active'
Check-Equal '클리어 일반/user-active: 사유 로그 + 기다리지 않음(1초만) + continue' ("$((@($r.Logs | Where-Object { $_ -match '닫기 클릭을 건너뜀 \(사용자 조작\)' })).Count)/$($r.Yield)/$($r.Sleep)/$($r.After)") '1/0/1/False'
Check-Equal '클리어 일반/user-active: 커서 실패 문구 아님' (@($r.Logs | Where-Object { $_ -match '커서 확인 실패' }).Count) 0
$r = Run-PopupBlock -Pending $false -Kind '' -Click 'cursor-not-ready'
Check-Equal '클리어 일반/커서 실패: 기존 문구 + 1초 + continue' ("$((@($r.Logs | Where-Object { $_ -match '커서 확인 실패로 닫기 클릭을 건너뜀' })).Count)/$($r.Sleep)/$($r.After)") '1/1/False'
# 2026-11-26 검토 tests-4: 일반 상태(pending · 종류 없음)와 사망 에피소드 밖 새 상태에서도 클릭 3종 모두 표시 안 섬 · 바뀐 키 없음 · 연장 한도 그대로
foreach ($c in @('sent','user-active','cursor-not-ready')) {
  $r = Run-PopupBlock -Pending $false -Kind '' -Click $c
  Check-Equal ("클리어 일반/{0}: 표시 안 섬 · 전환 없음 · 바뀐 키 없음 · 연장 한도 그대로" -f $c) ("$($r.Seen)/$($r.Statue)/[$($r.KeysChanged)]/$($r.ExtendSame)") 'False/False/[]/True'
  Check-Equal ("클리어 일반/{0}: 로그는 한 줄뿐 · 가루 부족 말 없음 (2026-11-27 사후 리뷰 P3)" -f $c) ("$(@($r.Logs).Count)/$((@($r.Logs | Where-Object { $_ -match $powderWords })).Count)") '1/0'
  Check-Equal ("클리어 일반/{0}: 로그 글자 그대로 · 마감 그대로 · 내보내는 값 0 (2026-11-27 내부 검토)" -f $c) ("$(@($r.Logs) -join '|')/$($r.DeadlineSame)/$($r.Out)") ("$($plainLogByClick[$c])/True/0")
}
$r = Run-PopupBlock -Pending $false -Kind '' -Click 'sent' -Pnb $null -Episode $false -Dispatched 0
Check-Equal '클리어 에피소드 밖 새 상태/전송: 표시 안 섬 · 전환 없음 · 바뀐 키 없음 + 일반 닫기 로그' ("$($r.Seen)/$($r.Statue)/[$($r.KeysChanged)]/$((@($r.Logs | Where-Object { $_ -match '구매 팝업 감지 - 닫기 클릭$' })).Count)") 'False/False/[]/1'
# 가루 부활 pending × 클릭 3종 - 표시만 (2026-11-26: 팝업을 본 순간 여신상 전환 · pending 해제를 하지 않음 - 판단은 다음 유효 표본, 표시는 사유와 무관)
foreach ($c in @('sent','user-active','cursor-not-ready')) {
  $r = Run-PopupBlock -Pending $true -Kind '가루 부활' -Click $c
  Check-Equal ("클리어 가루부활/{0}: 표시만 - 전환 없음 + pending 유지 + 전송 수 유지 + 표시 참 + 1초 + 마감 · 정착 창 · 연장 한도 그대로 + 표시 말고 바뀐 키 없음 (사유 무관)" -f $c) ("$($r.Statue)/$($r.Pending)/$($r.Dispatched)/$($r.Seen)/$($r.Sleep)/$($r.DeadlineSame)/$($r.PnbSame)/$($r.ExtendSame)/[$($r.KeysChanged)]") 'False/True/1/True/1/True/True/True/[]'
  Check-Equal ("클리어 가루부활/{0}: '부활 직후 구매 팝업 - ' 로그 1 + 전환 말 없음 + 양보 없음 + continue" -f $c) ("$((@($r.Logs | Where-Object { $_ -match '부활 직후 구매 팝업 - ' })).Count)/$((@($r.Logs | Where-Object { $_ -match '전환' })).Count)/$($r.Yield)/$($r.After)") '1/0/0/False'
  # 2026-11-27 사후 리뷰 P3: 훅은 그 한 줄만 남깁니다 - 팝업을 본 순간(확정 전)에 가루 부족을 말하는 줄이 끼면 FAIL (위 행은 원하는 문구만 걸러 세어 덧붙은 줄을 못 봤음)
  Check-Equal ("클리어 가루부활/{0}: 로그는 그 한 줄뿐 · 가루 부족 말 없음 (확정 안내는 판정 뒤에만)" -f $c) ("$(@($r.Logs).Count)/$((@($r.Logs | Where-Object { $_ -match $powderWords })).Count)") '1/0'
  Check-Equal ("클리어 가루부활/{0}: 로그 글자 그대로 · 내보내는 값 0 (2026-11-27 내부 검토 - 표시 헬퍼가 값을 내보내면 클리어 대기 반환값이 오염)" -f $c) ("$(@($r.Logs) -join '|')/$($r.Out)") ("$($powderLogByClick[$c])/0")
}
# 2026-11-26 검토 tests-1: 실사고 팝업은 R 뒤 5~6초(정착 창 끝이나 그 뒤) - 창이 지난 시각에도 표시만 (창 시각을 보고 옛 규칙으로 돌아가는 꼴을 잡음)
foreach ($c in @('sent','user-active','cursor-not-ready')) {
  $r = Run-PopupBlock -Pending $true -Kind '가루 부활' -Click $c -Pnb ([datetime]'2025-12-31 23:59:58')
  Check-Equal ("클리어 가루부활/{0} · 정착 창이 지난 뒤: 표시만 - 전환 없음 + pending 유지 + 전송 수 유지 + 표시 참 + 1초 + 마감 · 정착 창 · 연장 한도 그대로 + 바뀐 키 없음" -f $c) ("$($r.Statue)/$($r.Pending)/$($r.Dispatched)/$($r.Seen)/$($r.Sleep)/$($r.DeadlineSame)/$($r.PnbSame)/$($r.ExtendSame)/[$($r.KeysChanged)]") 'False/True/1/True/1/True/True/True/[]'
  # 2026-11-27 사후 리뷰 뒤 내부 검토: 실사고의 팝업 줄은 늘 이 시각대입니다 - 위 문구 행은 창 안 시각으로만 돌아, 창이 지난 뒤에만 '(가루 부족 추정)' 을 덧붙이는 꼴을 못 봤음
  Check-Equal ("클리어 가루부활/{0} · 정착 창이 지난 뒤: 로그 글자 그대로 한 줄 · 가루 부족 말 없음 · 내보내는 값 0" -f $c) ("$(@($r.Logs) -join '|')/$((@($r.Logs | Where-Object { $_ -match $powderWords })).Count)/$($r.Out)") ("$($powderLogByClick[$c])/0/0")
}
# 2026-11-27 사후 리뷰 뒤 내부 검토: 표시가 이미 선 상태로 블록을 다시 돕니다(닫히지 않은 팝업의 둘째 회전) - 그 회전에만 마감을 미루거나 가루 부족을 확정하는 꼴
foreach ($c in @('sent','user-active','cursor-not-ready')) {
  $r = Run-PopupBlock -Pending $true -Kind '가루 부활' -Click $c -Pnb ([datetime]'2025-12-31 23:59:58') -SeenBefore $true
  Check-Equal ("클리어 가루부활/{0} · 표시가 이미 선 둘째 회전: 전환 없음 + pending 유지 + 전송 수 유지 + 표시 참 + 1초 + 마감 · 정착 창 · 연장 한도 그대로 + 바뀐 키 없음 + 로그 글자 그대로" -f $c) ("$($r.Statue)/$($r.Pending)/$($r.Dispatched)/$($r.Seen)/$($r.Sleep)/$($r.DeadlineSame)/$($r.PnbSame)/$($r.ExtendSame)/[$($r.KeysChanged)]/$(@($r.Logs) -join '|')") ("False/True/1/True/1/True/True/True/[]/$($powderLogByClick[$c])")
}
$r = Run-PopupBlock -Pending $true -Kind '가루 부활' -Click 'sent'
Check-Equal '클리어 가루부활/전송: 문구 그대로' (@($r.Logs | Where-Object { $_ -match '^\[심층\] 부활 직후 구매 팝업 - 닫기 클릭$' }).Count) 1
$r = Run-PopupBlock -Pending $true -Kind '가루 부활' -Click 'user-active'
Check-Equal '클리어 가루부활/user-active: 문구 그대로(사용자 조작)' (@($r.Logs | Where-Object { $_ -match '^\[심층\] 부활 직후 구매 팝업 - 닫기 클릭을 건너뜀 \(사용자 조작\) - 다음 감지에서 재시도$' }).Count) 1
$r = Run-PopupBlock -Pending $true -Kind '가루 부활' -Click 'cursor-not-ready'
Check-Equal '클리어 가루부활/커서 실패: 문구 그대로(커서 확인 실패)' (@($r.Logs | Where-Object { $_ -match '^\[심층\] 부활 직후 구매 팝업 - 커서 확인 실패로 닫기 클릭을 건너뜀 \(다음 감지에서 재시도\)$' }).Count) 1
# 다른 창에 가려져 물러난 회전 (2026-12-27 '다른 창' 설계 나40): 가는 길은 '사용자 조작' 과 같고 줄의 까닭만 다름 - 두 갈래 모두
foreach ($coverRow in @(@{ Pending = $false; Kind = ''; Line = '[심층] 구매 팝업 감지 - 닫기 클릭을 건너뜀 (다른 창에 가려짐) - 다음 감지에서 재시도' },
    @{ Pending = $true; Kind = '가루 부활'; Line = '[심층] 부활 직후 구매 팝업 - 닫기 클릭을 건너뜀 (다른 창에 가려짐) - 다음 감지에서 재시도' })) {
  $r = Run-PopupBlock -Pending $coverRow.Pending -Kind $coverRow.Kind -Click 'user-active' -SkipDetail 'covered'
  Check-Equal "클리어 '$($coverRow.Kind)'/가려짐: 로그 글자 그대로 한 줄 · 양보 없음 · 1초 · continue" ("$(@($r.Logs) -join '|')/$($r.Yield)/$($r.Sleep)/$($r.After)") "$($coverRow.Line)/0/1/False"
}
# 다른 종류 pending / pending 없이 종류만 남음 → 여신상 전환 없음, 일반 분기
$r = Run-PopupBlock -Pending $true -Kind '여신상 부활' -Click 'sent'
Check-Equal '클리어 다른 부활 pending: 여신상 전환 없음, 일반 닫기 로그' ("$($r.Statue)/$((@($r.Logs | Where-Object { $_ -match '구매 팝업 감지 - 닫기 클릭$' })).Count)") 'False/1'
# 2026-11-26: 표시는 가루 부활 pending 에서만 - 다른 종류 pending · 종류만 남은 경우는 클릭 3종 모두 표시 안 섬 (일반 갈래)
foreach ($kind in @('여신상 부활', '전멸 재도전', '캠프파이어 부활')) {
  foreach ($c in @('sent','user-active','cursor-not-ready')) {
    $r = Run-PopupBlock -Pending $true -Kind $kind -Click $c
    Check-Equal ("클리어 {0} pending/{1}: 표시 안 섬 · 전환 없음 · pending 그대로 · 바뀐 키 없음" -f $kind, $c) ("$($r.Seen)/$($r.Statue)/$($r.Pending)/[$($r.KeysChanged)]") 'False/False/True/[]'
    # 2026-11-27 사후 리뷰 뒤 내부 검토: 다른 종류 pending 의 로그도 일반 갈래의 그 한 줄 - pending 일 때만 '재료 부족 추정' 을 덧붙이는 꼴 · 마감을 건드리는 꼴
    Check-Equal ("클리어 {0} pending/{1}: 로그는 일반 갈래 글자 그대로 한 줄 · 가루 부족 말 없음 · 마감 그대로 · 내보내는 값 0" -f $kind, $c) ("$(@($r.Logs) -join '|')/$((@($r.Logs | Where-Object { $_ -match $powderWords })).Count)/$($r.DeadlineSame)/$($r.Out)") ("$($plainLogByClick[$c])/0/True/0")
  }
}
$r = Run-PopupBlock -Pending $false -Kind '가루 부활' -Click 'sent'
Check-Equal '클리어 pending 없음(종류만 잔존): 전환 없음 · 표시 안 섬' ("$($r.Statue)/$($r.Seen)") 'False/False'
# 주기 게이트: 구매 팝업 탐색을 **직접** 감싸는 조건이 % 2 인지 (함수 전체가 아니라 탐색 줄 바로 앞)
$clearBody = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Wait-ForDungeonClearScreen'))
# 2026-11-27 사후 리뷰 P3: 줄 머리 '#' 만 지우던 옛 방식은 줄 끝 주석과 블록 주석(<# … #>)을 남겨, 게이트를 바꾸고 옛 줄을 블록 주석으로 남기면 아래 행이 거짓 통과했습니다
#   → 공용 Remove-SourceComments(주석 토큰을 같은 길이 공백으로 - 줄 구조 유지)로 통일
$clearCode = Remove-SourceComments -Text $clearBody
# 2026-09-25 구현 리뷰 P1: 사망 에피소드 중에는 매 폴 - 짝수 폴에만 보면 R키 뒤 홀수 폴의 구매 팝업이 사망 판독을 덮어 허위 '부활 완료'
Check-Equal '클리어 대기: 구매 팝업 탐색이 (% 2 또는 사망 에피소드) 게이트 바로 안에' ($clearCode -match '(?s)if \(\(\(\$pollCounter % 2\) -eq 0 -or \$reviveState\.Episode\) -and -not \$script:screenCaptureFailing\) \{\s*Move-CursorOutsideGame -Game \$Game\s*\$popupClosePoint = Find-GameTextPoint') $true

# ── 6. 자리 1 소스 구조 단언 ──────────────────────────────────────────────────
$entryBody = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Close-AfterEntryPurchasePopup'))
# 2026-11-27: 위 클리어 대기 사본과 같은 공용 주석 제거로 통일합니다(줄 끝 · 블록 주석까지). 주석만 있던 줄은 공백 줄로 남으므로 걷어 내 아래 글자 창(.{0,300} 등)의 거리를 예전과 같게 둡니다
$entryCode = ((Remove-SourceComments -Text $entryBody) -split "`r?`n" | Where-Object { $_.Trim() -ne '' }) -join "`n"
Check-Equal '입장 직후: 회전 서두 사유 메타 초기화' ($entryCode -match "for \(\`$popupTry = 1; \`$popupTry -le 4; \`$popupTry\+\+\) \{\s*\`$script:lastClickSkipReason = ''") $true
Check-Equal '입장 직후: 취소 되돌림이 Wait-UserYieldEnd 뒤, 1초 대기 앞' ($entryCode -match "(?s)elseif \(\`$script:lastClickSkipReason -eq 'user-active'\) \{.{0,300}?Wait-UserYieldEnd.{0,60}?\`$popupTry--\s*continue\s*\}\s*Start-Sleep -Seconds 1") $true
Check-Equal '입장 직후: 4회째 잔존 판정이 클릭보다 앞 (되돌림은 1~3회에서만)' ($entryCode.IndexOf('$popupTry -ge 4') -lt $entryCode.IndexOf('Click-ScreenPoint -X $entryPopupPoint.X')) $true
Check-Equal '입장 직후: 시도 상한·잔존 경고 문구 유지' (($entryCode -match '\$popupTry -le 4') -and ($entryCode -match '\$\{entryPopupClicks\}회 뒤에도')) $true

exit $fails
