# 자동 부활 상태 머신 진리표 (2026-09-25 설계 합의 A+B - 목록 1절 1번, 09-21 22:33 실사고. 구현 리뷰 1차 반려 반영 포함)
#
# 09-21 22:33: 남은 부활 0회 화면에서 거점 버튼 글자를 못 찾아 예비 좌표를 7회 클릭 → 전부 무효(화면 그대로)인데 '전송됨' 만으로
# revive.maxPerCycle(10) 을 소진 → 상한 도달 뒤 파티 전멸 화면을 24분 방치(전투 연장이 사망 화면을 '전투 중' 으로 읽음).
# 여기서 고정하는 계약 (운영 함수를 AST 로 추출해 실행 - 사본 재구현 금지):
#   ① 계상은 전송이 아니라 성공 확인(전송 뒤 다음 유효 표본이 사망·전멸 아님) - 거점 성공 수만 checkpointReviveLimit 의 대상(가루는 로그용)
#   ② 사망 1회(에피소드)당 실제 전송은 $reviveDispatchBudget 회. 그 뒤 유효 사망 표본 = 'stop-exhausted' (마지막 전송 직후가 아님)
#   ③ 거점 부활(캠프파이어·여신상·전멸 재도전) 성공이 상한(기본 3)에 닿은 뒤 **거점 부활이 필요한** 사망·전멸 = 'leave' (어비스: 부활 대신 퇴장 →
#      호출부가 선택 화면 복귀 + 코드 10). 가루(R) 부활은 세지 않음. 던전·심층·사냥터(LeaveOnLimit 거짓)는 상한 없음. 2026-09-25 저녁 사용자 확정 -
#      옛 '전체 부활 상한 10 → 코드 4' 는 게임 규칙이 아니었음(캠프파이어 착석·여신상 부활로 횟수 초기화, 실기 1 에서 이길 수 있는 판을 끊음)
#   ④ 무효 표본(캡처 실패·판독 도중 실패)은 성공도 실패도 아님 - 카운터·pending 유지, stop 확정 금지 (규칙 15)
#   ⑤ 생략(user-active)은 예산·20초 상한을 소모하지 않음 / cursor-not-ready·전면 미확인만 20초 (연속 생략 사이 경과 합 - 시도 없는 회전 제외)
#   ⑥ Dead↔Wiped 전환은 같은 에피소드(전송 수 유지) / R키 뒤 구매 팝업은 표시만(pending · 정착 창 · 전송 수 유지) - 다음 유효 생존 = R 성공(가루 계상),
#      정착 창 뒤 개인 사망 = 가루 부족(거점 전환 · 그 표본의 상한 판정 포함), 전멸 = 표시만 지움 (2026-11-26 실사고 - ⑭)
#   ⑦ 정착 창(구현 리뷰 P1): 전송 뒤 $reviveSettleSeconds 안의 사망 표본은 'settling' - 무효 전송으로 확정하지 않음. 생존 표본은 즉시 확인
#   ⑧ 캡처 실패 누적 시계(Get-CaptureFailTotalMs): 끝난 구간 합 + 진행 중 경과, 단조 증가 (연장 절대 한도 동결의 근거)
#   ⑨ 호출부 배선: 마감 판정이 사망 화면·pending 에서 물러섬, 표본·앵커·재확인 전부 일련번호 게이트, 개인 예비 좌표는 개인 사망에서만,
#      팝업 검사는 에피소드 중 매 폴, 마감 초기화는 confirmed 에서만, stop 은 진단 + [완료] + exit 4, 시도 없는 회전은 연속 끊기
#   ⑩ 퇴장 배선: 'leave' → Invoke-AbyssDeathExit(문 아이콘은 사망 화면일 때만, '나가기' 는 팝업 제목 확인 뒤 글자 위치 클릭, 캡처 동결(마감 시계 · 탐침 복구 표식)·양보,
#      필드 2연속 + 그 두 표본이 필드 후보(분류기 C 단계 6 - 2026-12-04) = 'left') → 어비스 본류는 'left' 를 코드 10(마무리 실행은 4) · 파티원은 코드 4 로 마침 (회차 미계상). config 는 schema 10 (maxPerCycle 제거)
#      퇴장 대기 중 파티 클리어(2026-12-05 - 설계 .claude\설계\사망퇴장_파티클리어\설계_v1.md 2절 · 6.2): HUD 없는 회전의 하단이 3버튼 보상 = 'reward' · 클리어 문구 엄격 = 'clear'('나가기' 전송 전후 모두) → 호출부 두 곳이 'left' 와 같은 모양(계측 → 그대로 return)으로 돌려줌 - R-NC1 ~ R-NC6 · R-NC8
#   ⑬ 2026-11-22 사망 퇴장 '나가기' 뒤 알 수 없는 화면 → 이벤트 정리(연속마다 1회 · 정리 동안 90초 마감 정지 · 전용 진단) · 창 좌표 제한 catch 배선
#      (설계 .claude\설계\사망퇴장NPC\설계안_v1.6.md 5.1 · 14.2 · 14.3 - 행동은 tests\test_abyss_death_exit.ps1)
#   ⑭ 2026-11-26 실사고(물약 0 이면 R 로 살아난 순간 물약 구매 팝업 → 가루 부족으로 오판 → 상한 0 에서 불필요한 퇴장): 팝업은 표시만, 판단은 다음 유효 표본 ·
#      팝업에 막힌 pending 은 마감을 미루지 않음 - 마감 사슬은 AST 로 고정 (설계 .claude\설계\물약팝업가루오판\설계_v1.1.md)
#      2026-11-27 사후 리뷰: 물러섬 본문 · 마감 사슬의 대입문과 명령을 AST 로 고정(복합 대입 · Set-Variable) · 확정 안내 문구는 워커 1곳 · 02:11 관측(팝업 없는 거짓 생존)을 지금 동작 그대로 행으로
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$root = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $root 'mabinogi_run_once.ps1'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -eq "$Expected") { "OK   $Name" }
  else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }
}

# ── 운영 코드 추출 ─────────────────────────────────────────────────────────────
foreach ($name in @('New-ReviveState', 'Resolve-ReviveSample', 'Register-ReviveDispatch', 'Register-RevivePurchasePopup',
    'Register-ReviveNoAttempt', 'Resolve-ReviveDispatchSkip', 'Reset-ReviveUnseenDeath', 'Get-CaptureFailTotalMs', 'Register-CaptureSuccess', 'Test-AbyssExitPopupText', 'Get-ReviveEpisodeAgeMs')) {
  Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @($name)))
}
$workerSource = [IO.File]::ReadAllText($workerPath)
$workerCode = Remove-SourceComments -Text $workerSource
# 2026-11-27 사후 리뷰 뒤 내부 검토: 추출 헬퍼는 같은 이름의 정의가 여럿이면 첫 정의만 돌려주는데 PowerShell 은 나중 정의를 씁니다 - 뒤쪽에 같은 이름을 한 번 더 정의하면
#   이 진리표 전체가 쓰이지 않는 정의를 재게 됩니다. 이 테스트가 뽑아 쓰는 함수들은 워커에 정의가 하나씩임을 먼저 단언합니다 (공용 헬퍼는 그대로)
$workerAstAll = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
$extractedNames = @('New-ReviveState', 'Resolve-ReviveSample', 'Register-ReviveDispatch', 'Register-RevivePurchasePopup', 'Register-ReviveNoAttempt', 'Resolve-ReviveDispatchSkip', 'Reset-ReviveUnseenDeath',
  'Get-CaptureFailTotalMs', 'Register-CaptureSuccess', 'Test-AbyssExitPopupText', 'Get-ReviveEpisodeAgeMs', 'Wait-ForDungeonClearScreen', 'Test-DeathScreenValid')
$definitionCounts = @{}
foreach ($functionAst in @($workerAstAll.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true))) { $definitionCounts[$functionAst.Name] = 1 + [int]$definitionCounts[$functionAst.Name] }
Check-Equal '추출: 이 테스트가 쓰는 워커 함수 13개는 정의가 하나씩 (같은 이름을 뒤에서 다시 정의하면 실행은 나중 정의 · 추출은 첫 정의)' ((@($extractedNames | ForEach-Object { [int]$definitionCounts[$_] })) -join ',') '1,1,1,1,1,1,1,1,1,1,1,1,1'
# 계약 상수는 소스에서 캡처하되, 설계 합의로 못 박은 값은 그 값 자체도 단언합니다 (바꾸려면 합의부터 - 구현 리뷰 지적)
$budgetMatch = [regex]::Match($workerCode, '(?m)^\$reviveDispatchBudget = (\d+)\s*$')
Check-Equal '상수: $reviveDispatchBudget 선언 1곳' $budgetMatch.Success $true
$budget = [int]$budgetMatch.Groups[1].Value
Check-Equal '상수: 전송 예산은 설계 합의 값 3 (첫 시도 + 재시도 2)' $budget 3
$settleMatch = [regex]::Match($workerCode, '(?m)^\$reviveSettleSeconds = (\d+)\s*$')
Check-Equal '상수: $reviveSettleSeconds 선언 1곳' $settleMatch.Success $true
$settle = [int]$settleMatch.Groups[1].Value
Check-Equal '상수: 정착 창은 실측 상한 4초 + 회전 오버헤드 여유 1초 = 5초 (자체 리뷰: 4초는 3초 대기 뒤 여유가 0~1초)' $settle 5
$limitMatch = [regex]::Match($workerCode, "\`$reviveCheckpointLimit = Get-ConfigInteger \`$config @\('revive', 'checkpointReviveLimit'\) (\d+) 0 1000")
Check-Equal '상수: 거점 부활 상한 config 키 checkpointReviveLimit (기본 3 - 사용자 확정 "3회까지 허용")' ('{0}/{1}' -f $limitMatch.Success, $limitMatch.Groups[1].Value) 'True/3'

# ── 시나리오 러너: 표본·이벤트 열을 순서대로 먹이고 행동 열을 기록 ──────────────
# 표본 'A'=유효 생존 / 'D'=유효 사망(R키 경로 - 남은 횟수 있음) / 'C'=유효 사망 + 거점 필요(남은 0회·가루 부족 전환) / 'W'=유효 전멸(거점 필요) /
#      'B'=유효 사망 ∧ 전멸 동시(호출부는 전멸 경로 - 2026-11-26) / 'X'=무효(캡처 실패·판독 도중 실패)
# 이벤트 'ok:<종류>'=입력이 실제로 나감 / 'skip:<사유>'=입력 생략 / 'noattempt'=시도 없는 회전 / 'popup'=R키 뒤 구매 팝업 /
#      'yield:<ms>'=간접 양보(구매 팝업 스윕의 커서 대피 등 - userYieldTotalMs 누적만 움직임) /
#      'blocked'=호출부가 부활 불가 대기를 세움(BlockedSince = 그 시각 · 누적 기준값 - 2026-11-26) /
#      'cover:<ms>'=그동안 다른 창에 가려져 기다림(총 장부만 늘고 손댐 장부는 그대로 - 2026-12-27) / 'anchor'=호출부가 거점 버튼 · 안내를 봄(CheckpointSeen)
# 시각: 각 단계에 '@<초>' 를 붙이면 그 절대 시각, 없으면 직전 시각 + 5초 (전송 뒤 3초 대기 + 판독 1회를 넘는 보통 회전 간격)
function Run-Scenario {
  param([string[]]$Steps, [int]$Limit = 3, [bool]$Leave = $true)
  $s = New-ReviveState
  $actions = @(); $skips = @()
  $yieldTotal = [double]0
  $coverTotal = [double]3000   # 가려져 있던 시간의 합(총 장부 - 손댐 장부 - 창 확인 장부). 0 이 아닌 값에서 시작 - 이 대기 앞에서 이미 가려진 적이 있는 판
  $base = [datetime]'2026-01-01 00:00:00'
  $clock = -5.0
  foreach ($raw in $Steps) {
    $step = $raw
    if ($raw -match '^(.*)@([0-9.]+)$') { $step = $Matches[1]; $clock = [double]$Matches[2] } else { $clock += 5 }
    $now = $base.AddSeconds($clock)
    if ($step -like 'ok:*') { Register-ReviveDispatch -State $s -Kind $step.Substring(3) -Now $now -SettleSeconds $settle -UnseenMs $coverTotal; $actions += 'sent'; continue }
    if ($step -like 'skip:*') { $skips += (Resolve-ReviveDispatchSkip -State $s -Reason $step.Substring(5) -Now $now -YieldTotalMs $yieldTotal); $actions += 'skip'; continue }
    if ($step -like 'yield:*') { $yieldTotal += [double]$step.Substring(6); $actions += 'yield'; continue }
    if ($step -like 'cover:*') { $yieldTotal += [double]$step.Substring(6); $coverTotal += [double]$step.Substring(6); $actions += 'cover'; continue }
    if ($step -eq 'anchor') { $s.CheckpointSeen = $true; $actions += 'anchor'; continue }
    if ($step -eq 'noattempt') { Register-ReviveNoAttempt -State $s; $actions += 'noattempt'; continue }
    if ($step -eq 'popup') { Register-RevivePurchasePopup -State $s; $actions += 'popup'; continue }
    # 'blocked' 기준값: 아래 판정 호출은 -YieldTotalMs · -CaptureFailTotalMs 를 넘기지 않아(기본 0) 기준값도 0 - 누적 양보를 넣으면 부활 불가 경과가 그만큼
    #   부풀어 거짓 blocked-timeout 이 납니다(검토 11-26 tests-6). 호출부는 대기를 세울 때 CheckpointSeen 도 세우고 그 뒤 표본의 거점 필요에 합치므로 러너도 같게 둡니다
    #   (사후 리뷰 11-27 - 앞서 있던 행의 결과는 그대로: 대기가 선 동안의 사망 표본은 거점 필요와 무관하게 대기 판정이 먼저. 이 합침을 가르는 행은 ⑭ '(러너 고정)' - 대기 → 전멸 → 개인 사망)
    if ($step -eq 'blocked') { $s.BlockedSince = $now; $s.BlockedFailMs = [double]0; $s.BlockedYieldMs = [double]0; $s.CheckpointSeen = $true; $actions += 'blocked'; continue }
    $valid = ($step -ne 'X')
    $dead = ($step -eq 'D' -or $step -eq 'C' -or $step -eq 'B'); $wiped = ($step -eq 'W' -or $step -eq 'B')
    # 못 본 사이 또 쓰러졌는지는 호출부처럼 거점 필요를 정하기 앞에서 봅니다 (2026-12-27) - 되돌렸으면 행동 열에 'again'
    if ($valid -and ($dead -or $wiped) -and (Reset-ReviveUnseenDeath -State $s -Now $now -UnseenMs $coverTotal)) { $actions += 'again' }
    # 거점 필요 = 'C' · 'W' · 'B' 또는 이미 가루 부족 전환(StatueMode) 또는 이 에피소드의 거점 앵커 · 안내 관측(CheckpointSeen) - 호출부 $checkpointNeeded
    #   (전멸 ∨ StatueMode ∨ 남은 0, 판정 직전에 ∨ CheckpointSeen)와 같게 (2026-11-26: 전환 뒤 다음 사망의 leave 를 재현하려고 · 11-27: CheckpointSeen 합침)
    $needCheckpoint = ($step -eq 'C' -or $step -eq 'W' -or $step -eq 'B' -or [bool]$s.StatueMode -or [bool]$s.CheckpointSeen)
    $actions += (Resolve-ReviveSample -State $s -Valid $valid -Dead $dead -Wiped $wiped -CheckpointNeeded $needCheckpoint -CheckpointLimit $Limit -LeaveOnLimit $Leave -Now $now -DispatchBudget $budget)
  }
  return [pscustomobject]@{
    State = $s; Actions = ($actions -join ','); Skips = ($skips -join ',')
    Summary = ('{0}/{1}/{2}/{3}' -f ($s.PowderConfirmed + $s.CheckpointConfirmed), $s.Dispatched, $s.Pending, $s.Episode)
  }
}
function Last-Action { param($Result) return ($Result.Actions -split ',')[-1] }

# ── ① 계상은 성공 확인 시점 ──────────────────────────────────────────────────────
$r = Run-Scenario @('A', 'D', 'ok:가루 부활', 'A')
Check-Equal '① 기준 행동열: 생존→사망→전송→생존' $r.Actions 'none,dispatch,sent,confirmed'
Check-Equal '① 기준 상태 Confirmed/Dispatched/Pending/Episode' $r.Summary '1/0/False/False'
Check-Equal '① 완료 로그용 종류 전달' $r.State.LastConfirmedKind '가루 부활'
$r = Run-Scenario @('D', 'ok:가루 부활')
Check-Equal '① 전송 직후: Confirmed 0 (전송은 계상이 아님), Dispatched 1, pending' $r.Summary '0/1/True/True'

# ── ② 에피소드 전송 예산 ───────────────────────────────────────────────────────────
$steps = @('D'); foreach ($i in 1..$budget) { $steps += 'ok:여신상 부활'; $steps += 'D' }
$r = Run-Scenario $steps
Check-Equal '② 예산 소진 뒤 유효 사망 표본 = stop-exhausted' (Last-Action $r) 'stop-exhausted'
Check-Equal '② 그때 Confirmed 0 / Dispatched = 예산' ('{0}/{1}' -f ($r.State.PowderConfirmed + $r.State.CheckpointConfirmed), $r.State.Dispatched) "0/$budget"
Check-Equal '② 예산 안의 재시도는 전부 dispatch (09-21 은 이 자리에서 7회를 계상했음)' (@(($r.Actions -split ',') | Where-Object { $_ -eq 'dispatch' }).Count) $budget
$steps = @('D'); foreach ($i in 1..$budget) { $steps += 'ok:여신상 부활'; if ($i -lt $budget) { $steps += 'D' } }; $steps += 'A'
$r = Run-Scenario $steps
Check-Equal '② 마지막 전송이 먹으면 confirmed (마지막 전송 직후 stop 금지)' (Last-Action $r) 'confirmed'
Check-Equal '② 그 뒤 상태: Confirmed 1, 에피소드 종료' $r.Summary '1/0/False/False'

# ── ③ 거점 부활 상한 → 퇴장 (2026-09-25 저녁 사용자 확정: 3회까지 허용, 4회째 필요 시 나가기) ──
$r = Run-Scenario @('C', 'ok:여신상 부활', 'A', 'C', 'ok:캠프파이어 부활', 'A', 'W', 'ok:전멸 재도전', 'A', 'C')
Check-Equal '③ 거점 3회(여신상·캠프파이어·전멸 재도전) 뒤 거점이 필요한 사망 = leave (전송 없이)' (Last-Action $r) 'leave'
Check-Equal '③ 그때 거점 3 / 가루 0 / Dispatched 0 / 에피소드 열림' ('{0}/{1}/{2}/{3}' -f $r.State.CheckpointConfirmed, $r.State.PowderConfirmed, $r.State.Dispatched, $r.State.Episode) '3/0/0/True'
$r = Run-Scenario @('D', 'ok:가루 부활', 'A', 'D', 'ok:가루 부활', 'A', 'D', 'ok:가루 부활', 'A', 'D', 'ok:가루 부활', 'A', 'D', 'ok:가루 부활', 'A', 'C')
Check-Equal '③ 가루(R) 부활은 세지 않는다 - 5회 뒤 거점 필요 사망도 dispatch' ('{0}/{1}/{2}' -f (Last-Action $r), $r.State.PowderConfirmed, $r.State.CheckpointConfirmed) 'dispatch/5/0'
$r = Run-Scenario @('C', 'ok:여신상 부활', 'A', 'C', 'ok:여신상 부활', 'A', 'C', 'ok:여신상 부활', 'A', 'D')
Check-Equal '③ 거점 3회 뒤라도 R 경로 사망(남은 횟수 있음)은 dispatch (거점이 필요할 때만 퇴장)' (Last-Action $r) 'dispatch'
$r = Run-Scenario @('W', 'ok:전멸 재도전', 'A', 'W', 'ok:전멸 재도전', 'A', 'W', 'ok:전멸 재도전', 'A', 'W')
Check-Equal '③ 전멸 재도전도 거점 - 3회 뒤 전멸 = leave' (Last-Action $r) 'leave'
$r = Run-Scenario @('C') -Limit 0
Check-Equal '③ 상한 0: 첫 거점 필요 사망에서 leave' $r.Actions 'leave'
$r = Run-Scenario @('D') -Limit 0
Check-Equal '③ 상한 0 이라도 R 경로 사망은 dispatch' $r.Actions 'dispatch'
$r = Run-Scenario @('C', 'ok:여신상 부활', 'A', 'C', 'ok:여신상 부활', 'A', 'C', 'ok:여신상 부활', 'A', 'C', 'ok:여신상 부활', 'A', 'C') -Leave $false
Check-Equal '③ 던전·심층·사냥터(LeaveOnLimit 거짓): 거점 4회 뒤에도 dispatch (상한 없음)' ('{0}/{1}' -f (Last-Action $r), $r.State.CheckpointConfirmed) 'dispatch/4'
$r = Run-Scenario @('C', 'ok:여신상 부활', 'A', 'C', 'ok:여신상 부활', 'A', 'C', 'ok:여신상 부활', 'A', 'D', 'ok:가루 부활', 'D', 'ok:가루 부활', 'D', 'ok:가루 부활', 'C')
Check-Equal '③ 같은 에피소드에서 예산을 다 쓴 뒤의 거점 필요 사망은 stop-exhausted 가 leave 보다 먼저 (입력 계통 장애 우선)' (Last-Action $r) 'stop-exhausted'
$r = Run-Scenario @('C', 'ok:여신상 부활', 'A', 'C', 'ok:여신상 부활', 'A', 'C', 'ok:여신상 부활', 'A', 'C', 'ok:여신상 부활', 'A')
Check-Equal '③ 상한 뒤 leave 없이 거점 부활이 확인되면 그대로 4 (호출부가 nagagi 전 화면이 바뀐 stay 경로)' $r.State.CheckpointConfirmed 4
$r = Run-Scenario @('C', 'ok:여신상 부활', 'A', 'X', 'C')
Check-Equal '③ 무효 표본은 거점 계수·판정에 영향 없음 (1회 뒤 dispatch)' ((($r.Actions -split ',')[-2..-1]) -join ',') 'skip,dispatch'
$r = Run-Scenario @('C', 'ok:여신상 부활', 'A', 'C', 'ok:캠프파이어 부활', 'A', 'W', 'ok:전멸 재도전', 'A', 'C@100', 'A@101', 'C@102')
Check-Equal '③ leave 판정 뒤 생존 표본(직접 부활 등) → cleared, 다시 거점 필요 사망 → 다시 leave' ((($r.Actions -split ',')[-3..-1]) -join ',') 'leave,cleared,leave'

# ── ④ 무효 표본은 성공도 실패도 아님 ─────────────────────────────────────────────
$r = Run-Scenario @('D', 'ok:가루 부활', 'X', 'X', 'A')
Check-Equal '④ 전송 뒤 무효 표본 2회는 skip, 그 뒤 생존에서 confirmed' $r.Actions 'dispatch,sent,skip,skip,confirmed'
$r = Run-Scenario @('D', 'ok:가루 부활', 'X')
Check-Equal '④ 무효 표본은 pending·Dispatched 유지' $r.Summary '0/1/True/True'
$steps = @('D'); foreach ($i in 1..$budget) { $steps += 'ok:여신상 부활'; $steps += 'D' }
$steps[-1] = 'X'; $steps += 'A'
$r = Run-Scenario $steps
Check-Equal '④ 예산 소진 뒤 무효 표본은 stop 을 확정하지 않음 (다음 생존에서 confirmed)' ((($r.Actions -split ',')[-2..-1]) -join ',') 'skip,confirmed'
$r = Run-Scenario @('X', 'X')
Check-Equal '④ 무효 표본만으로는 에피소드도 열리지 않음' $r.Summary '0/0/False/False'
$r = Run-Scenario @('C', 'ok:여신상 부활', 'A', 'C', 'ok:여신상 부활', 'A', 'C', 'ok:여신상 부활', 'A', 'X', 'C')
Check-Equal '④ 거점 상한 뒤 무효 표본은 leave 아님, 그 뒤 유효 거점 필요 사망에서 leave' ((($r.Actions -split ',')[-2..-1]) -join ',') 'skip,leave'

# ── ⑤ 생략 3갈래 (규칙 4) ─────────────────────────────────────────────────────────
$r = Run-Scenario @('D', 'skip:user-active@0', 'D', 'skip:user-active@30', 'D', 'skip:user-active@60', 'D', 'ok:가루 부활', 'A')
Check-Equal '⑤ user-active 생략 3회: 전부 yield (상한 시계 없음)' $r.Skips 'yield,yield,yield'
Check-Equal '⑤ 생략 뒤 전송·확인은 정상 (Dispatched 는 생략을 세지 않음)' $r.Summary '1/0/False/False'
$r = Run-Scenario @('D', 'skip:user-active')
Check-Equal '⑤ 생략 직후 Dispatched 0 (생략은 전송이 아님)' $r.State.Dispatched 0
$r = Run-Scenario @('D', 'skip:cursor-not-ready@0', 'D', 'skip:cursor-not-ready@10', 'D', 'skip:cursor-not-ready@21')
Check-Equal '⑤ cursor-not-ready 연속: 0→10초 wait, 21초 누적 timeout' $r.Skips 'wait,wait,timeout'
$r = Run-Scenario @('D', 'skip:foreground@0', 'D', 'skip:foreground@19.9', 'D', 'skip:foreground@20.0')
Check-Equal '⑤ 전면 미확인(R키)도 같은 상한, 정확히 20.0초 경계에서 timeout' $r.Skips 'wait,wait,timeout'
$r = Run-Scenario @('D', 'skip:cursor-not-ready@0', 'D', 'skip:user-active@5', 'D', 'skip:cursor-not-ready@30')
Check-Equal '⑤ user-active 가 끼면 누적 초기화 (30초 뒤 생략도 wait)' $r.Skips 'wait,yield,wait'
$r = Run-Scenario @('D', 'skip:cursor-not-ready@0', 'X', 'D', 'skip:cursor-not-ready@30')
Check-Equal '⑤ 캡처 실패 표본이 끼면 누적 초기화 (현행 유지 - 동결 아닌 초기화)' $r.Skips 'wait,wait'
$r = Run-Scenario @('D', 'skip:cursor-not-ready@0', 'A', 'D', 'skip:cursor-not-ready@30')
Check-Equal '⑤ 생존 표본 뒤 새 에피소드는 새 시계' $r.Skips 'wait,wait'
$r = Run-Scenario @('D', 'skip:cursor-not-ready@0', 'D', 'ok:가루 부활@5', 'D', 'skip:cursor-not-ready@30')
Check-Equal '⑤ 전송 성공이 시계를 초기화' $r.Skips 'wait,wait'
$r = Run-Scenario @('D', 'skip:cursor-not-ready@0', 'D', 'noattempt@5', 'D', 'skip:cursor-not-ready@30', 'D', 'skip:cursor-not-ready@31')
Check-Equal '⑤ 시도 없는 회전(앵커 미탐)이 끼면 그 구간은 제외 - 30초 뒤 wait, 이어진 1초만 누적' ('{0}/{1}' -f $r.Skips, [int]$r.State.SkipElapsedMs) 'wait,wait,wait/1000'
$r = Run-Scenario @('D', 'skip:cursor-not-ready@0', 'D', 'skip:cursor-not-ready@12', 'D', 'noattempt@13', 'D', 'skip:cursor-not-ready@40', 'D', 'skip:cursor-not-ready@48')
Check-Equal '⑤ 누적은 유지되고 연속만 끊김: 12초 + (40→48) 8초 = 20초 timeout' $r.Skips 'wait,wait,wait,timeout'
$r = Run-Scenario @('D', 'skip:cursor-not-ready@0', 'yield:30000', 'D', 'skip:cursor-not-ready@35', 'D', 'skip:cursor-not-ready@40')
Check-Equal '⑤ 두 생략 사이 간접 양보(30초)가 있었으면 그 생략은 yield 로 (누적 0), 양보 뒤 첫 생략은 새 연속의 시작이라 누적 0 → wait (자체 리뷰 P2)' ('{0}/{1}' -f $r.Skips, [int]$r.State.SkipElapsedMs) 'wait,yield,wait/0'
$r = Run-Scenario @('D', 'skip:cursor-not-ready@0', 'yield:1', 'D', 'skip:cursor-not-ready@25')
Check-Equal '⑤ 양보 누적이 1ms 라도 움직였으면 사용자 시간 - timeout 아님' $r.Skips 'wait,yield'
$r = Run-Scenario @('D', 'skip:user-active@0', 'A')
Check-Equal '⑤ 전송 없이 해소 = cleared, Confirmed 0' ('{0}/{1}' -f $r.Actions, ($r.State.PowderConfirmed + $r.State.CheckpointConfirmed)) 'dispatch,skip,cleared/0'
# 2026-11-27 사후 리뷰 뒤 내부 검토: 위 '캡처 실패 표본이 끼면 누적 초기화' 행은 X 앞의 누적이 0 이라 초기화와 유지를 가르지 못했습니다 - 12초를 쌓은 뒤 X 를 끼워 가릅니다
$r = Run-Scenario @('D', 'skip:cursor-not-ready@0', 'D', 'skip:cursor-not-ready@12', 'X', 'D', 'skip:cursor-not-ready@40', 'D', 'skip:cursor-not-ready@48')
Check-Equal '⑤ 누적 12초 뒤 캡처 실패 표본이 끼면 누적도 0 부터 - 이어진 8초는 wait (누적을 남기면 20초 timeout)' ('{0}/{1}' -f $r.Skips, [int]$r.State.SkipElapsedMs) 'wait,wait,wait,wait/8000'

# ── ⑥ 에피소드 경계 ────────────────────────────────────────────────────────────────
$steps = @('D', 'ok:가루 부활', 'W', 'ok:전멸 재도전')
if ($budget -gt 2) { foreach ($i in 3..$budget) { $steps += 'W'; $steps += 'ok:전멸 재도전' } }
$steps += 'W'
$r = Run-Scenario $steps
Check-Equal '⑥ 사망→전멸 전환 뒤에도 전송 수 누적 → 예산 뒤 stop-exhausted' (Last-Action $r) 'stop-exhausted'
$r = Run-Scenario @('D', 'ok:가루 부활', 'W')
Check-Equal '⑥ 사망→전멸 전환은 같은 에피소드 (Dispatched 1 유지, 재전송 차례)' ('{0}/{1}' -f (Last-Action $r), $r.State.Dispatched) 'dispatch/1'
$r = Run-Scenario @('W', 'ok:전멸 재도전', 'D')
Check-Equal '⑥ 전멸→사망 역전환도 같은 에피소드' ('{0}/{1}' -f (Last-Action $r), $r.State.Dispatched) 'dispatch/1'
$r = Run-Scenario @('D', 'ok:가루 부활', 'popup')
Check-Equal '⑥ 팝업 뒤 상태: 표시만 - StatueMode 아님 · pending 유지 · Dispatched 1 유지 · 표시 참 (2026-11-26)' ('{0}/{1}/{2}/{3}' -f $r.State.StatueMode, $r.State.Pending, $r.State.Dispatched, $r.State.PowderPopupSeen) 'False/True/1/True'
$r = Run-Scenario @('D', 'ok:가루 부활', 'popup', 'D', 'ok:여신상 부활', 'A')
Check-Equal '⑥ 팝업 뒤 정착 창이 지난 사망 → 가루 부족 → 거점 전송 → 성공 확인 종류는 거점' ('{0}/{1}/{2}' -f (Last-Action $r), $r.State.LastConfirmedKind, $r.State.StatueMode) 'confirmed/여신상 부활/True'
$r = Run-Scenario @('D', 'ok:가루 부활', 'popup', 'A')
Check-Equal '⑥ 팝업 뒤 생존 = R 성공 → confirmed · 가루 1 · 전환 없음 (2026-11-26 실사고 - 옛 계약 cleared/0 은 물약 구매 팝업을 가루 부족으로 오판)' ('{0}/{1}/{2}/{3}' -f (Last-Action $r), $r.State.PowderConfirmed, $r.State.StatueMode, $r.State.PowderPopupSeen) 'confirmed/1/False/False'
$r = Run-Scenario @('D', 'ok:가루 부활@0', 'popup@1', 'D@2')
Check-Equal '⑥ 팝업 뒤라도 정착 창 안 사망 표본은 settling (판단을 미룸 - 표시 · pending 유지)' ('{0}/{1}/{2}' -f (Last-Action $r), $r.State.PowderPopupSeen, $r.State.Pending) 'settling/True/True'
$steps = @('D'); foreach ($i in 1..$budget) { $steps += 'ok:여신상 부활'; if ($i -lt $budget) { $steps += 'D' } }; $steps += @('A', 'D')
$r = Run-Scenario $steps
Check-Equal '⑥ 확인 뒤 새 사망은 dispatch (예산 초기화)' (Last-Action $r) 'dispatch'
$r = Run-Scenario @('D', 'ok:가루 부활', 'A', 'D', 'ok:가루 부활', 'A')
Check-Equal '⑥ 에피소드 2회 성공 = 가루 2 (거점 0)' ('{0}/{1}' -f $r.State.PowderConfirmed, $r.State.CheckpointConfirmed) '2/0'
# 2026-11-27 사후 리뷰 뒤 내부 검토: cleared 갈래(전송이 무효로 확정된 뒤의 생존 - 가루 부족 확정 뒤 수동 부활 · 퇴장 직전 해소도 이 길)가 전송 수와 에피소드를 닫는지.
#   기존 cleared 행은 그 시점 전송 수가 0 이거나 행동열만 봐서, 전송 수가 다음 사망으로 넘어가거나(예산이 1 ~ 2회로 줆) 에피소드가 열린 채 남는 꼴을 못 가렸습니다
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', "D@$settle", 'A@7', 'A@8')
Check-Equal '⑥ 무효 전송 뒤 생존 = cleared: 계상 0 · 전송 수 0 · pending 없음 · 에피소드 닫힘, 이어진 생존은 none (에피소드가 열린 채 남으면 cleared 반복)' ('{0}|{1}' -f ((($r.Actions -split ',') | Select-Object -Last 3) -join ','), $r.Summary) 'dispatch,cleared,none|0/0/False/False'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', "D@$settle", 'A@7', 'D@10', 'ok:가루 부활@10', "D@$(10 + $settle)", "ok:가루 부활@$(10 + $settle)", "D@$(10 + 2 * $settle)")
Check-Equal '⑥ cleared 뒤 새 에피소드는 예산이 처음부터 - 전송 2회 뒤 사망 표본은 dispatch (앞 에피소드의 전송 수가 넘어오면 stop-exhausted)' ('{0}/{1}' -f (Last-Action $r), $r.State.Dispatched) 'dispatch/2'

# ── ⑭ R 뒤 구매 팝업 = 표시만 · 판단은 다음 유효 표본 (2026-11-26 실사고 09:28 · 09:36 - 물약 0 의 물약 구매 팝업) ──
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@6', 'A@8')
Check-Equal '⑭ 09:36 재연: R → 정착 창 뒤 팝업 → 생존 = confirmed · 가루 1 · 전환 없음 · 표시 지움' ('{0}|{1}/{2}/{3}/{4}' -f $r.Actions, $r.State.PowderConfirmed, $r.State.StatueMode, $r.State.PowderPopupSeen, $r.State.LastConfirmedKind) 'dispatch,sent,popup,confirmed|1/False/False/가루 부활'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@5', 'A@6', 'D@9') -Limit 0
Check-Equal '⑭ 09:28 재연(상한 0): 팝업 뒤 생존 확인(가루 1) → 다음 사망은 R 재전송 차례(dispatch) - leave 아님 · 전환 없음' ('{0}/{1}/{2}' -f (Last-Action $r), $r.State.StatueMode, $r.State.PowderConfirmed) 'dispatch/False/1'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@5', 'A@6', 'D@9', 'ok:가루 부활@9', 'popup@14', 'A@15') -Limit 0
Check-Equal '⑭ 물약 0 이 이어지면 R 부활마다 팝업 - 매번 confirmed · 가루 2' ('{0}/{1}/{2}' -f (Last-Action $r), $r.State.PowderConfirmed, $r.State.StatueMode) 'confirmed/2/False'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@3', 'D@4', "D@$settle")
Check-Equal '⑭ 가루 부족: 팝업 뒤 정착 창 안 사망 = settling, 창 끝 사망 = 가루 부족 확정 → 거점 dispatch' ('{0}|{1}/{2}/{3}/{4}' -f $r.Actions, $r.State.StatueMode, $r.State.PowderPopupSeen, $r.State.Pending, $r.State.Dispatched) 'dispatch,sent,popup,settling,dispatch|True/False/False/1'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@3', 'D@4', "D@$settle") -Limit 0
Check-Equal '⑭ 가루 부족 확정 표본은 상한 판정도 거점 필요로 - 어비스 상한 0 이면 그 표본에서 leave (옛 규칙의 팝업 뒤 첫 사망과 같음)' (Last-Action $r) 'leave'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@3', 'D@4', "D@$settle") -Limit 0 -Leave $false
Check-Equal '⑭ 던전 · 심층 · 사냥터(LeaveOnLimit 거짓)는 가루 부족 확정 뒤 거점 dispatch' ('{0}/{1}' -f (Last-Action $r), $r.State.StatueMode) 'dispatch/True'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@3', "W@$settle")
Check-Equal '⑭ 팝업 뒤 정착 창이 지난 전멸 표본은 가루 부족으로 보지 않음 - 표시만 지우고 전멸 경로(dispatch)' ('{0}/{1}/{2}' -f (Last-Action $r), $r.State.StatueMode, $r.State.PowderPopupSeen) 'dispatch/False/False'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@3', "B@$settle")
Check-Equal '⑭ 팝업 뒤 정착 창이 지난 사망 ∧ 전멸 동시 표본도 전멸로 봄 - 가루 부족 아님 · 표시 지움 (호출부 전멸 경로)' ('{0}/{1}/{2}' -f (Last-Action $r), $r.State.StatueMode, $r.State.PowderPopupSeen) 'dispatch/False/False'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@2', 'W@3', "D@$settle")
Check-Equal '⑭ 정착 창 안 전멸 표본은 settling(표시 유지) → 창 뒤 개인 사망에서 가루 부족 확정' ('{0}|{1}/{2}' -f $r.Actions, $r.State.StatueMode, $r.State.PowderPopupSeen) 'dispatch,sent,popup,settling,dispatch|True/False'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@3', 'blocked@4', "D@$settle")
Check-Equal '⑭ 부활 불가 대기 중에도 창 뒤 개인 사망이면 가루 부족을 확정하고 대기 판정(dispatch) - 표시를 남기지 않음' ('{0}/{1}/{2}' -f (Last-Action $r), $r.State.StatueMode, $r.State.PowderPopupSeen) 'dispatch/True/False'
$steps = @('D@0', 'ok:가루 부활@0', "D@$settle", "ok:가루 부활@$settle", "D@$(2 * $settle)", "ok:가루 부활@$(2 * $settle)", "popup@$(2 * $settle + 3)", "D@$(3 * $settle)")
$r = Run-Scenario $steps
Check-Equal '⑭ 예산을 다 쓴 R 뒤 팝업 → 창 뒤 사망 = stop-exhausted 이고 가루 부족도 확정 (표시 소비가 예산 판정보다 앞)' ('{0}/{1}/{2}' -f (Last-Action $r), $r.State.StatueMode, $r.State.PowderPopupSeen) 'stop-exhausted/True/False'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@3', "D@$settle", "ok:여신상 부활@$($settle + 1)", "A@$($settle + 3)", "D@$($settle + 7)") -Limit 1
Check-Equal '⑭ 가루 부족 확정 뒤에는 그 회차 내내 거점 - 거점 성공 1회 뒤 다음 개인 사망은 상한 1 에서 leave' ('{0}/{1}' -f (Last-Action $r), $r.State.StatueMode) 'leave/True'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@3', "D@$settle", "W@$($settle + 2)", "ok:전멸 재도전@$($settle + 2)", "A@$($settle + 5)", "D@$($settle + 9)") -Limit 1
Check-Equal '⑭ 가루 부족 확정 뒤 전멸 재도전을 거쳐도 전환 유지 - 다음 개인 사망은 상한 1 에서 leave' ('{0}/{1}' -f (Last-Action $r), $r.State.StatueMode) 'leave/True'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@3', "D@$settle", "A@$($settle + 2)", "D@$($settle + 4)") -Limit 0
Check-Equal '⑭ 가루 부족 확정(상한 0 leave) → 퇴장 전 사망 화면 해소 · 수동 부활(cleared) → 다음 개인 사망도 leave - cleared 가 전환을 지우지 않음 (검토 11-26 tests-5)' ('{0}|{1}' -f ((($r.Actions -split ',') | Select-Object -Last 3) -join ','), $r.State.StatueMode) 'leave,cleared,leave|True'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@3', 'X@6')
# 2026-11-27 사후 리뷰 뒤 내부 검토: 두 행에 전환(StatueMode)을 더합니다 - 무효 표본이 표시를 보고 가루 부족을 확정하는 꼴(호출부가 그 표본에서 확정 안내를 찍고, 뒤의 생존이 confirmed 여도 전환이 남음)을 못 봤음
Check-Equal '⑭ 팝업 뒤 무효 표본은 skip - 표시 · pending 유지 · 전환 없음 (규칙 15 - 무효 표본은 가루 부족을 확정하지 않음)' ('{0}/{1}/{2}/{3}' -f (Last-Action $r), $r.State.PowderPopupSeen, $r.State.Pending, $r.State.StatueMode) 'skip/True/True/False'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@3', 'X@6', 'A@7')
Check-Equal '⑭ 무효 표본 뒤 생존 = confirmed (가루 1 · 전환 없음)' ('{0}/{1}/{2}' -f (Last-Action $r), $r.State.PowderConfirmed, $r.State.StatueMode) 'confirmed/1/False'
# 2026-11-27 사후 리뷰 뒤 내부 검토: 창이 지난 표본이 남은 0 을 읽은 사망('C' - 이미 거점 필요)이어도 가루 부족을 확정합니다 - 지금까지는 부활 불가 대기 행이 간접으로만 덮었음
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@3', "C@$settle") -Limit 0
Check-Equal '⑭ 팝업 뒤 정착 창이 지난 표본이 남은 0 사망(거점 필요)이어도 가루 부족 확정 · 표시 지움 · 상한 0 이면 그 표본에서 leave' ('{0}/{1}/{2}' -f (Last-Action $r), $r.State.StatueMode, $r.State.PowderPopupSeen) 'leave/True/False'
# 2026-11-27 사후 리뷰 확인 라운드 P3: 러너의 'blocked' 가 호출부처럼 CheckpointSeen 을 세우고 거점 필요에 합치는지 가르는 행 - 대기가 선 뒤 전멸(대기는 풀리고 상한 0 이라 leave) →
#   이어진 개인 사망도 앵커 · 안내 관측이 남아 거점 필요 → leave. 러너에서 그 합침이 빠지면 마지막이 dispatch(R 경로)로 바뀝니다 (운영 상태기가 그 관측을 생존 전까지 지키는 것은 ⑬ 행이 따로 봄)
$r = Run-Scenario @('D@0', 'blocked@1', 'W@2', 'D@3') -Limit 0
Check-Equal '⑭ (러너 고정) 부활 불가 대기 뒤 전멸 → 개인 사망: 대기는 풀리고 앵커 · 안내 관측은 남아 그 사망도 거점 필요 → 상한 0 에서 leave' ('{0}|{1}/{2}' -f $r.Actions, $r.State.CheckpointSeen, ($null -eq $r.State.BlockedSince)) 'dispatch,blocked,leave,leave|True/True'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@5', 'A@6', 'D@10', 'ok:가루 부활@10', "D@$(10 + $settle + 1)") -Limit 0
Check-Equal '⑭ 확인 뒤 표시가 남지 않음 - 팝업 없는 다음 R 이 정착 창 뒤에도 사망이면 R 재전송 차례(가루 부족 아님 · leave 아님)' ('{0}/{1}' -f (Last-Action $r), $r.State.StatueMode) 'dispatch/False'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@5', 'popup@6', 'A@7')
Check-Equal '⑭ 팝업 두 번(같은 R) → 생존 = confirmed 1회' ('{0}/{1}' -f (Last-Action $r), $r.State.PowderConfirmed) 'confirmed/1'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@2', 'D@3', 'A@6')
Check-Equal '⑭ 정착 창 안 팝업 → 창 안 사망 settling → 생존 confirmed (전환 없음)' ('{0}|{1}' -f $r.Actions, $r.State.StatueMode) 'dispatch,sent,popup,settling,confirmed|False'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@3', 'A@4', 'D@6', 'ok:가루 부활@6', 'popup@9', 'A@10')
Check-Equal '⑭ (교환 고정 · 설계 9절) 팝업 뒤 생존 표본은 거짓이어도 R 성공으로 셈 - 옛 코드는 cleared(무해) · 새 코드는 confirmed + 예산 · 마감 재시작 + R 재허용 (규칙 8: 전제 관측 0 이라 방어 없음)' ('{0}/{1}/{2}/{3}' -f (Last-Action $r), $r.State.PowderConfirmed, $r.State.StatueMode, $r.State.Dispatched) 'confirmed/2/False/0'
# 2026-11-27 사후 리뷰: 02:11 실사용 관측을 지금 동작 그대로 굳힙니다 - 남은 0 의 R(팝업 없음) 6초 뒤 사망 판독이 빈 유효 표본이 와 생존으로 읽힘 → confirmed → 1초 뒤 남은 0 사망 → 상한 0 에서 leave.
#   방어가 아니라 기록입니다(규칙 8: 관측 1회 · 피해는 그 회차 로그의 가루 수 +1). 고치기 전 코드도 같은 생존 갈래에서 곧바로 confirmed 였고, 팝업이 없어 위 D9 행(팝업 뒤 거짓 생존)과는 다른 꼴입니다.
#   첫 'D' 는 남은 횟수를 못 읽은 사망(거점 필요 아님 → R), 'A' 는 진짜 생존이 아니라 Valid ∧ -Dead ∧ -Wiped 인 표본, 'C' 는 남은 0 을 읽은 사망입니다
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'A@6', 'C@7') -Limit 0
Check-Equal '⑭ (기존 위험 고정 · 11-27 02:11 관측) 팝업 없는 R 뒤 생존으로 읽힌 표본은 거짓이어도 confirmed(가루 1 · 전송 수 0) → 1초 뒤 남은 0 사망은 상한 0 에서 leave · 전환 없음' ('{0}|{1}/{2}/{3}/{4}/{5}' -f $r.Actions, $r.State.PowderConfirmed, $r.State.StatueMode, $r.State.Dispatched, $r.State.Episode, $r.State.PowderPopupSeen) 'dispatch,sent,confirmed,leave|1/False/0/True/False'
Check-Equal '⑭ 새 상태의 표시 초기값 거짓 (키 있음)' ('{0}/{1}' -f (New-ReviveState).ContainsKey('PowderPopupSeen'), (New-ReviveState).PowderPopupSeen) 'True/False'

# ── ⑦ 정착 창 (구현 리뷰 P1 - 3초 대기 직후 표본으로 무효 확정 금지) ──────────────
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'D@3')
Check-Equal '⑦ 전송 3초 뒤 사망 표본 = settling (pending·Dispatched 유지, 재전송 없음)' ('{0}/{1}' -f (Last-Action $r), $r.Summary) 'settling/0/1/True/True'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'D@3', 'A@4')
Check-Equal '⑦ 3초 사망 → 4초 생존 = confirmed (재전송 없이, 실측 3~4초 완료)' $r.Actions 'dispatch,sent,settling,confirmed'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'A@1')
Check-Equal '⑦ 생존 표본은 창과 무관하게 즉시 confirmed' (Last-Action $r) 'confirmed'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'D@3', "D@$settle")
Check-Equal '⑦ 창 끝(=정착 초)의 사망 표본은 무효 전송 확정 → dispatch (Dispatched 1 유지)' ('{0}/{1}' -f (Last-Action $r), $r.State.Dispatched) 'dispatch/1'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'X@3', 'D@3.5')
Check-Equal '⑦ 창 안의 무효 표본은 skip, 이어진 창 안 사망은 settling' ((($r.Actions -split ',')[-2..-1]) -join ',') 'skip,settling'
$steps = @('D@0'); $clockAt = 0
foreach ($i in 1..$budget) { $steps += "ok:여신상 부활@$clockAt"; $clockAt += 3; $steps += "D@$clockAt"; $clockAt += 2; $steps += "D@$clockAt" }
$r = Run-Scenario $steps
Check-Equal '⑦ 예산 소진은 정착 창 밖 표본에서만 센다 (3초 settling, 5초 dispatch 반복 뒤 stop-exhausted)' (Last-Action $r) 'stop-exhausted'
Check-Equal '⑦ 그 열의 settling 수 = 예산' (@(($r.Actions -split ',') | Where-Object { $_ -eq 'settling' }).Count) $budget

# ── ⑧ 캡처 실패 누적 시계 (연장 절대 한도 동결의 근거 - 규칙 15) ────────────────────
# 운영 Register-CaptureSuccess 를 그대로 쓰되 주변 의존은 최소 모의 (가상 시계·로그·세션 이름)
function Get-Date { return $script:vclock }
function Write-RunLog { param([string]$Message) $script:logs += $Message }
function Get-CaptureRecoveryMessage { param($FailCause) return '복구' }
function Get-SessionStationName { return 'Console' }
$script:logs = @(); $script:lastGoodStationName = $null; $script:gameWindowMissingSince = $null
$script:captureFailTotalMs = [double]0; $script:screenCaptureFailing = $false; $script:captureFailingSince = $null
$script:captureFailMessage = $null; $script:captureFailCause = $null
$t0 = [datetime]'2026-01-01 00:00:00'
$script:vclock = $t0
Check-Equal '⑧ 실패 없음 = 0' (Get-CaptureFailTotalMs) 0
$script:screenCaptureFailing = $true; $script:captureFailingSince = $t0.AddSeconds(10)   # Register-CaptureFailure 가 세우는 상태
$script:vclock = $t0.AddSeconds(15)
Check-Equal '⑧ 진행 중 구간은 경과를 실시간으로 더함 (10→15초 = 5000)' (Get-CaptureFailTotalMs) 5000
$script:vclock = $t0.AddSeconds(17)
Register-CaptureSuccess
Check-Equal '⑧ 복구 시 끝난 구간을 정확히 한 번 가산 (7000) + 플래그·시작 시각 해제' ('{0}/{1}/{2}' -f (Get-CaptureFailTotalMs), $script:screenCaptureFailing, ($null -eq $script:captureFailingSince)) '7000/False/True'
$script:vclock = $t0.AddSeconds(30)
Check-Equal '⑧ 복구 뒤에는 시간이 흘러도 불변 (단조, 진행 구간 없음)' (Get-CaptureFailTotalMs) 7000
$script:screenCaptureFailing = $true; $script:captureFailingSince = $t0.AddSeconds(40)
$script:vclock = $t0.AddSeconds(43)
Check-Equal '⑧ 두 번째 구간 진행 중 = 7000 + 3000' (Get-CaptureFailTotalMs) 10000
$script:vclock = $t0.AddSeconds(44)
Register-CaptureSuccess
Check-Equal '⑧ 두 번째 복구 뒤 = 11000' (Get-CaptureFailTotalMs) 11000
# 대기 루프의 차분 적용식 (회전 서두): 마지막 관측값과의 차분만큼 한도를 미룸 - 여러 회전에 걸쳐도 합이 정확히 누적과 같음
$extendLimit = $t0.AddSeconds(1800); $seen = [double]0
foreach ($probe in @(0, 5000, 7000, 7000, 10000, 11000)) {
  $script:captureFailTotalMs = $probe; $script:screenCaptureFailing = $false; $script:captureFailingSince = $null
  $delta = (Get-CaptureFailTotalMs) - $seen
  if ($delta -gt 0) { $extendLimit = $extendLimit.AddMilliseconds($delta); $seen += $delta }
}
Check-Equal '⑧ 차분 누적의 합 = 총 실패 시간 (1800초 + 11초)' (($extendLimit - $t0).TotalSeconds) 1811

# ── ⑨ 호출부 배선 (주석 뺀 사본) ─────────────────────────────────────────────────
$clearBody = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Wait-ForDungeonClearScreen'))
$clearCode = Remove-SourceComments -Text $clearBody
Check-Equal '⑨ 선언: 상태 머신 1개 + 누적 관측값 + 마감 안내 플래그' ('{0}/{1}/{2}' -f ([regex]::Matches($clearCode, '\$reviveState = New-ReviveState').Count), ([regex]::Matches($clearCode, '\$seenCaptureFailMs = Get-CaptureFailTotalMs').Count), ([regex]::Matches($clearCode, '\$deadlineDeathLogged = \$false').Count)) '1/1/2'
Check-Equal '⑨ 회전 서두: 캡처 실패 누적 차분만큼 연장 절대 한도를 미룸 → 기다린 시간만큼 두 한도를 늦춤(기준값은 한도마다 하나씩 - 2026-12-27) → 마감 블록' ($clearCode -match '(?s)while \(\$true\) \{\s*\r?\n\s*\$captureFailDelta = \(Get-CaptureFailTotalMs\) - \$seenCaptureFailMs\s*\r?\n\s*if \(\$captureFailDelta -gt 0\) \{ \$extendLimit = \$extendLimit\.AddMilliseconds\(\$captureFailDelta\); \$seenCaptureFailMs \+= \$captureFailDelta \}\s*\r?\n\s*\$yieldTotalNow = \[double\]\$script:userYieldTotalMs\s*\r?\n\s*\$deadline = \$deadline\.AddMilliseconds\(\$yieldTotalNow - \$deadlineYieldMs\); \$deadlineYieldMs = \$yieldTotalNow\s*\r?\n\s*\$extendLimit = \$extendLimit\.AddMilliseconds\(\$yieldTotalNow - \$extendYieldMs\); \$extendYieldMs = \$yieldTotalNow\s*\r?\n\s*\$deadlineSerial = \$script:captureFailSerial\s*\r?\n\s*if \(\(Get-Date\) -ge \$deadline\)') $true
Check-Equal '⑨ 마감 블록: 캡처 실패 → (팝업에 막히지 않은 pending 또는 유효 사망 화면이면 물러섬) → 전투 연장 순서' ($clearCode -match '(?s)if \(\(Get-Date\) -ge \$deadline\) \{\s*\r?\n\s*if \(\$script:screenCaptureFailing\) \{\s*\r?\n\s*\} elseif \(\$reviveEnabled -and \(\(\$reviveState\.Pending -and -not \$reviveState\.PowderPopupSeen\) -or \(Test-DeathScreenValid -Game \$Game\)\)\) \{[\s\S]{0,900}?\} elseif \(\(Get-Date\) -lt \$extendLimit -and \(Test-CombatStillRunning') $true   # 09-25: 사이에 일련번호 동결 분기 1개 (구현 리뷰 2차)
Check-Equal '⑨ 마감 물러섬 조건 줄 뒤 600자 안에 다음 elseif (본문이 짧게 유지됨 - throw · exit 검사는 아래 행과 ⑭ AST 가 함, 검토 11-26 tests-7)' ($clearCode -match '(?s)elseif \(\$reviveEnabled -and \(\(\$reviveState\.Pending[^\r\n]*\r?\n[\s\S]{0,600}?\} elseif') $true
# 2026-11-26: 창을 조건 줄 끝부터 셉니다 - 조건 줄 가운데서 세면 조건이 길어질 때 일치가 사라져 아래 행이 빈 참이 됐음(시제품 638 > 600). 본문을 잡았는지도 함께 단언
$deferRegion = [regex]::Match($clearCode, '(?s)elseif \(\$reviveEnabled -and \(\(\$reviveState\.Pending[^\r\n]*\r?\n[\s\S]{0,600}?\} elseif').Value
Check-Equal '⑨ 마감 물러섬 분기 본문에 throw/exit 없음 (본문을 실제로 잡았는지 함께)' ('{0}/{1}' -f ($deferRegion.Length -gt 0), ($deferRegion -match '\b(throw|exit)\b')) 'True/False'
$validHelper = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Test-DeathScreenValid')))
Check-Equal '⑨ Test-DeathScreenValid: 일련번호·플래그 게이트 뒤에만 Dead/Wiped 를 믿음' ($validHelper -match '(?s)\$serial = \$script:captureFailSerial\s*\r?\n\s*\$info = Get-DeathScreenInfo -Game \$Game\s*\r?\n\s*if \(\$script:screenCaptureFailing -or \(\$script:captureFailSerial -ne \$serial\)\) \{ return \$false \}\s*\r?\n\s*return \[bool\]\(\$info\.Dead -or \$info\.Wiped\)') $true
Check-Equal '⑨ 표본 유효성: 기준 일련번호·차단 플래그는 구매 팝업 스윕 **앞**에서 기록 (스윕 도중 실패·스윕 생략도 표본 무효 - 구현 리뷰 2차 P2)' ($clearCode -match '(?s)\$deathSampleSerial = \$script:captureFailSerial\s*\r?\n\s*\$deathSampleBlocked = \[bool\]\$script:screenCaptureFailing\s*\r?\n\s*if \(\(\(\$pollCounter % 2\) -eq 0 -or \$reviveState\.Episode\) -and -not \$script:screenCaptureFailing\)') $true
Check-Equal '⑨ 표본 유효성: 사망 판독 뒤 차단 플래그·실패 플래그·일련번호 셋을 대조' ($clearCode -match '(?s)\$death = Get-DeathScreenInfo -Game \$Game\s*\r?\n\s*\$deathValid = \(-not \$deathSampleBlocked\) -and \(-not \$script:screenCaptureFailing\) -and \(\$script:captureFailSerial -eq \$deathSampleSerial\)') $true
Check-Equal '⑨ 표본 유효성: 옛 판독 직전 기준(deathSerial)은 클리어 대기에 남지 않음' ($clearCode -match '\$deathSerial\b') $false
Check-Equal '⑨ 거점 필요 판정 = 전멸 ∨ 가루 부족 전환 ∨ 남은 횟수 0 (판독 실패 null 은 아님)' ($clearCode -match '\$checkpointNeeded = \[bool\]\(\$death\.Wiped -or \$reviveState\.StatueMode -or \(\(\$null -ne \$death\.Remaining\) -and \(\$death\.Remaining -le 0\)\)\)') $true
Check-Equal '⑨ 판정 호출이 유효성·거점 필요·상한·퇴장 허용(어비스만)·시각·예산을 전부 넘김' ($clearCode -match 'Resolve-ReviveSample -State \$reviveState -Valid \$deathValid -Dead \(\[bool\]\$death\.Dead\) -Wiped \(\[bool\]\$death\.Wiped\)\s*`\s*\r?\n\s*-CheckpointNeeded \$checkpointNeeded -CheckpointLimit \$reviveCheckpointLimit -LeaveOnLimit \(-not \$DungeonMode\)\s*`\s*\r?\n\s*-Now \(Get-Date\) -DispatchBudget \$reviveDispatchBudget') $true
Check-Equal '⑨ 전송 등록이 시각·정착 창 상수를 넘김 + 3초 대기 + continue' ($clearCode -match '(?s)if \(\$dispatchKind\) \{\s*\r?\n\s*Register-ReviveDispatch -State \$reviveState -Kind \$dispatchKind -Now \(Get-Date\) -SettleSeconds \$reviveSettleSeconds[^\r\n]*\r?\n\s*Start-Sleep -Seconds 3\s*\r?\n\s*continue') $true
Check-Equal '⑨ 계상은 상태 머신 안 종류별 1곳씩 (가루/거점)' ('{0}/{1}' -f ([regex]::Matches($workerCode, 'PowderConfirmed\+\+').Count), ([regex]::Matches($workerCode, 'CheckpointConfirmed\+\+').Count)) '1/1'
Check-Equal '⑨ 클리어 마감 초기화는 선언·성공 확인·캡처 동결 3곳만 (전송 시점 초기화 제거)' (@([regex]::Matches($clearCode, '\$deadline = \(Get-Date\)\.AddSeconds\(\$TimeoutSeconds\)')).Count) 3
Check-Equal '⑨ 성공 확인 분기: 완료 로그 → 마감 초기화 → 마감 안내 플래그 초기화' ($clearCode -match "(?s)if \(\`$reviveAction -eq 'confirmed'\) \{[\s\S]{0,600}?부활 완료[\s\S]{0,300}?\`$deadline = \(Get-Date\)\.AddSeconds\(\`$TimeoutSeconds\)\s*\r?\n\s*\`$deadlineDeathLogged = \`$false\s*\r?\n\s*\} elseif") $true
$stopStart = $clearCode.IndexOf("if (`$reviveAction -eq 'stop-exhausted') {")
$stopEnd = $(if ($stopStart -ge 0) { $clearCode.IndexOf('exit 4', $stopStart) } else { -1 })
Check-Equal '⑨ stop 분기 존재 + exit 4 로 끝남' (($stopStart -ge 0) -and ($stopEnd -gt $stopStart) -and (($stopEnd - $stopStart) -lt 1500)) $true
$stopRegion = $(if ($stopEnd -gt $stopStart -and $stopStart -ge 0) { $clearCode.Substring($stopStart, $stopEnd - $stopStart) } else { '' })
$diagMax = [regex]::Matches($stopRegion, "Write-LifeDiagnostics -Game \`$Game -Context '자동 부활 상한 도달 뒤 사망' -CaptureOnly").Count
$diagBudget = [regex]::Matches($stopRegion, "Write-LifeDiagnostics -Game \`$Game -Context '부활 입력 예산 소진 뒤 사망 화면 지속' -CaptureOnly").Count
$doneLogs = [regex]::Matches($stopRegion, 'Write-RunLog "\[완료\]').Count
Check-Equal '⑨ stop 분기: 상한 진단 없음(폐기) + 예산 진단 1 + [완료] 사유 1줄' ('{0}/{1}/{2}' -f $diagMax, $diagBudget, $doneLogs) '0/1/1'
Check-Equal '⑨ stop 분기에 throw 없음 (코드 1 은 죽은 화면에 재시작을 붙임)' ($stopRegion -match '\bthrow\b') $false
Check-Equal '⑨ stop-max 분기·옛 상한 상수가 남아 있지 않다' (($workerCode -match "'stop-max'") -or ($workerCode -match '\$reviveMaxPerCycle')) $false
# ⑩ 퇴장 배선
# 2026-12-05 사망퇴장_파티클리어 설계 v1 2.3: 호출부는 헬퍼 결과를 대입한 뒤 'left' · 'clear' · 'reward'(퇴장 대기 중 파티 클리어)를 같은 모양(계측 → 그대로 return)으로 돌려줍니다.
#   대입 줄과 if 줄 사이는 주석만(주석 뺀 사본에서는 공백). 헬퍼 반환값과 통과 목록의 정합은 아래 ⑬ R-NC1
Check-Equal '⑩ leave 분기: 퇴장 헬퍼 결과가 left · clear · reward 면 클리어 대기가 계측 뒤 그 값을 그대로 반환, 아니면(stay) 재판정(continue)' ($clearCode -match "(?s)elseif \(\`$reviveAction -eq 'leave'\) \{[\s\S]{0,900}?\`$deathExitOutcome = Invoke-AbyssDeathExit -Game \`$Game\s*\r?\n\s*if \(@\('left', 'clear', 'reward'\) -contains \`$deathExitOutcome\) \{ Write-AbyssClearFieldMetrics -Metrics \`$clearFieldMetrics; return \`$deathExitOutcome \}[\s\S]{0,300}?continue") $true
# 2026-10-13 구현 명세 ② 2.3 (3.4 · 설계 R2 3.3 ④): 'left' 의 복귀 호출 줄 끝에 코드 10 출구의 열쇠 닫기 사유 ` -LeaveEntryReason 'abandoned-death-exit'` 가
#   붙었습니다 - 바로 아래 'left' 흐름 단언과 ⑬ 의 [완료] 문구 조합 단언은 그 꼬리를 정확히 그 글자로 받습니다(순서·나머지 그대로). 다른 사유·꼬리 없음은 둘 다 FAIL
# 2026-10-25 구현 명세 ⑤b5 W3 (3.4): 'left' 의 복귀 호출 안전 중지 코드가 식 `$(if ($script:finishOnly) { 4 } else { 10 })` 가 되고(마무리 실행은 exit 10 을 내지
#   않음 - 설계 v11 R2 M4 · R1 2.4), 원인 대입과 준비 실행 [완료] 줄 사이에 마무리 실행 갈래 if 블록([완료] 마무리 줄 + exit 4)이 섭니다. 아래 두 단언(⑩ · ⑬)은
#   그 식과 블록을 정확한 글자로 받습니다(다른 꼴 · 블록 없음은 FAIL - 지금 정밀도 유지)
Check-Equal '⑩ 어비스 본류: left → 선택 화면 복귀(안전 중지 코드 = 마무리 실행이면 4 · 아니면 10 · 열쇠 닫기 사유 abandoned-death-exit) → 마무리 실행이면 [완료] 마무리 줄 → exit 4 / 아니면 [완료] 준비 실행 → exit 10 (회차 미계상)' ($workerCode -match "(?s)\`$clearOutcome = Wait-ForDungeonClearScreen -Game \`$game -TimeoutSeconds \`$timeoutClear\s*\r?\n\s*if \(\`$clearOutcome -eq 'left'\) \{\s*\r?\n\s*Return-ToAbyssSelection -Game \`$game -SafeStopExitCode \`$\(if \(\`$script:finishOnly\) \{ 4 \} else \{ 10 \}\) -LeaveEntryReason 'abandoned-death-exit'\s*\r?\n(?:\s*#[^\r\n]*\r?\n)*\s*\`$leaveCause = [^\r\n]*\r?\n\s*if \(\`$script:finishOnly\) \{\s*\r?\n\s*Write-RunLog `"\[완료\] \`$\{leaveCause\} 던전을 나왔습니다 - 마무리 실행이라 다시 입장하지 않고 멈춥니다`"\s*\r?\n\s*exit 4\s*\r?\n\s*\}\s*\r?\n\s*Write-RunLog `"\[완료\] \`$\{leaveCause\} 던전을 나왔습니다[^\r\n]*준비 실행[^\r\n]*`"\s*\r?\n\s*exit 10") $true   # 09-26: [완료] 사유는 원인 조각(거점 상한 / 부활 불가 대기 초과) 조합
Check-Equal '⑩ 파티원: left → [완료] 사유(원인 조각 조합) → exit 4 (파티원은 퇴장 뒤 자동 재입장 흐름이 없음 - 코드 10 이면 30분 준비 대기 뒤 코드 1)' ($workerCode -match "(?s)if \(\`$clearOutcome -eq 'left'\) \{\s*\r?\n\s*\`$leaveCause = [^\r\n]*\r?\n\s*Write-RunLog `"\[완료\] 파티원: \`$\{leaveCause\} 던전을 나왔습니다[^\r\n]*자동 재입장 흐름이 없어[^\r\n]*`"\s*\r?\n\s*exit 4") $true
# ⑬ 부활 불가 화면 대기 (2026-09-26 03:13 실사고 - 파티 회차, 부활 제한 구역 남은 0회 + 파티 생존 → 거점 버튼 없음. 사용자 확정 설계)
Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Test-ReviveBlockedNoteText')))
Check-Equal '⑬ 안내 판정: 09-26 파티 캡처 실측(할→한 깨짐)' (Test-ReviveBlockedNoteText -Text '남은부활횟수가없어서부활한수없습니다.') $true
Check-Equal '⑬ 안내 판정: 실기 5 솔로 0회 프레임 실측(정상)' (Test-ReviveBlockedNoteText -Text '남은부활횟수가없어서부활할수없습니다.') $true
Check-Equal '⑬ 안내 판정: 공백·전투 프레임·버튼 영역 판독은 거짓 (여기서부활/성장가이드 조각 미사용)' ((@('', '0크로스+18', '되수-.”아난검은파도선원x38', '여기서부활9성장가이드', '여신상에서부활') | ForEach-Object { Test-ReviveBlockedNoteText -Text $_ }) -join ',') 'False,False,False,False,False'
$bs = New-ReviveState; $t0 = Get-Date '2026-09-26 03:13:00'
Check-Equal '⑬ 상태 머신: BlockedSince 없으면 기존과 동일 (dispatch)' (Resolve-ReviveSample -State $bs -Valid $true -Dead $true -Wiped $false -CheckpointNeeded $true -CheckpointLimit 3 -LeaveOnLimit $true -Now $t0 -DispatchBudget 3) 'dispatch'
$bs.BlockedSince = $t0; $bs.BlockedFailMs = [double]1000; $bs.BlockedYieldMs = [double]2000; $bs.Dispatched = 3; $bs.CheckpointConfirmed = 3
Check-Equal '⑬ 상태 머신: 대기 중(599초)에는 예산 소진·상한(leave)보다 앞서 dispatch (호출부가 앵커 재탐색)' (Resolve-ReviveSample -State $bs -Valid $true -Dead $true -Wiped $false -CheckpointNeeded $true -CheckpointLimit 3 -LeaveOnLimit $true -Now $t0.AddSeconds(599) -DispatchBudget 3 -CaptureFailTotalMs 1000 -YieldTotalMs 2000 -BlockedWaitSeconds 600) 'dispatch'
Check-Equal '⑬ 상태 머신: 600초 도달이면 blocked-timeout' (Resolve-ReviveSample -State $bs -Valid $true -Dead $true -Wiped $false -CheckpointNeeded $true -CheckpointLimit 3 -LeaveOnLimit $true -Now $t0.AddSeconds(600) -DispatchBudget 3 -CaptureFailTotalMs 1000 -YieldTotalMs 2000 -BlockedWaitSeconds 600) 'blocked-timeout'
Check-Equal '⑬ 상태 머신: 캡처 실패 300초 + 양보 200초는 대기에서 뺀다 (1099초 경과여도 dispatch - 유효 599초)' (Resolve-ReviveSample -State $bs -Valid $true -Dead $true -Wiped $false -CheckpointNeeded $true -CheckpointLimit 3 -LeaveOnLimit $true -Now $t0.AddSeconds(1099) -DispatchBudget 3 -CaptureFailTotalMs 301000 -YieldTotalMs 202000 -BlockedWaitSeconds 600) 'dispatch'
Check-Equal '⑬ 상태 머신: 같은 차감으로 유효 600초면 blocked-timeout (1100초 경과)' (Resolve-ReviveSample -State $bs -Valid $true -Dead $true -Wiped $false -CheckpointNeeded $true -CheckpointLimit 3 -LeaveOnLimit $true -Now $t0.AddSeconds(1100) -DispatchBudget 3 -CaptureFailTotalMs 301000 -YieldTotalMs 202000 -BlockedWaitSeconds 600) 'blocked-timeout'
Check-Equal '⑬ 상태 머신: 무효 표본은 skip (대기 유지)' ((Resolve-ReviveSample -State $bs -Valid $false -Dead $true -Wiped $false -CheckpointNeeded $true -CheckpointLimit 3 -LeaveOnLimit $true -Now $t0.AddSeconds(700) -DispatchBudget 3 -CaptureFailTotalMs 1000 -YieldTotalMs 2000 -BlockedWaitSeconds 600) + '/' + $(if ($null -ne $bs.BlockedSince) { 'kept' } else { 'reset' })) 'skip/kept'
Check-Equal '⑬ 상태 머신: 전멸 표본은 대기 해제 뒤 정상 판정 (예산 소진 상태라 stop-exhausted)' ((Resolve-ReviveSample -State $bs -Valid $true -Dead $false -Wiped $true -CheckpointNeeded $true -CheckpointLimit 3 -LeaveOnLimit $true -Now $t0.AddSeconds(700) -DispatchBudget 3 -CaptureFailTotalMs 1000 -YieldTotalMs 2000 -BlockedWaitSeconds 600) + '/' + $(if ($null -eq $bs.BlockedSince) { 'reset' } else { 'kept' })) 'stop-exhausted/reset'
$bs.BlockedSince = $t0; $bs.BlockedLogged = $true
Check-Equal '⑬ 상태 머신: 생존 표본은 대기·안내 플래그 해제' ((Resolve-ReviveSample -State $bs -Valid $true -Dead $false -Wiped $false -CheckpointNeeded $false -CheckpointLimit 3 -LeaveOnLimit $true -Now $t0.AddSeconds(10) -DispatchBudget 3) + '/' + $(if ($null -eq $bs.BlockedSince -and -not $bs.BlockedLogged) { 'reset' } else { 'kept' })) 'cleared/reset'
Check-Equal '⑬ 배선: 상수 (대기 600초, 안내 영역 900,585,210,55)' (($workerCode -match '\$reviveBlockedWaitSeconds = 600') -and ($workerCode -match '\$rgReviveBlockedNote = @\(900, 585, 210, 55\)')) $true
$deathInfoFn = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-DeathScreenInfo')))
Check-Equal '⑬ 배선: 사망 판독은 개인 사망·전멸 아님·남은 0 또는 공백에서만 안내를 읽어 Blocked 로' ($deathInfoFn -match '(?s)\$info\.Blocked = \$false\s*\r?\n\s*if \(\$info\.Dead -and -not \$info\.Wiped -and \(\(\$null -eq \$info\.Remaining\) -or \(\$info\.Remaining -le 0\)\)\) \{[\s\S]{0,400}?\$rgReviveBlockedNote\[0\][\s\S]{0,300}?\$info\.Blocked = Test-ReviveBlockedNoteText -Text \$noteText') $true
Check-Equal '⑬ 배선: 판정 호출이 캡처 실패 누적·양보 누적·대기 상한을 넘김' ($clearCode -match 'Resolve-ReviveSample -State \$reviveState[\s\S]{0,400}?-CaptureFailTotalMs \(Get-CaptureFailTotalMs\) -YieldTotalMs \(\[double\]\$script:userYieldTotalMs\) -BlockedWaitSeconds \$reviveBlockedWaitSeconds') $true
Check-Equal '⑬ 배선: 안내·대기 중·같은 회전 거점 필요·에피소드 앵커 관측이면 판독 공백이어도 거점 경로 (R 헛전송 방지 - 2라운드 P2)' ($clearCode -match 'if \(\$reviveState\.StatueMode -or \(\$null -ne \$death\.Remaining -and \$death\.Remaining -le 0\) -or \$death\.Blocked -or \$blockedNow -or \$checkpointNeeded -or \$reviveState\.CheckpointSeen\) \{') $true
Check-Equal '⑬ 배선: 사전 블록이 앵커 적중·미탐 모두 CheckpointSeen 을 세움' ('{0}/{1}' -f ([regex]::Matches($clearCode, '\$reviveState\.CheckpointSeen = \$true').Count), [int]($clearCode -match '(?s)\} elseif \(\$preAnchorHit\) \{[\s\S]{0,400}?\$reviveState\.CheckpointSeen = \$true\s*\r?\n\s*\$checkpointNeeded = \$true[\s\S]{0,300}?\} else \{\s*\r?\n\s*\$blockedNow = \$true\s*\r?\n\s*\$reviveState\.CheckpointSeen = \$true')) '2/1'
$rsFn = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Resolve-ReviveSample')))
Check-Equal '⑬ 상태 머신: 생존 표본이 CheckpointSeen 도 해제' ($rsFn -match '\$State\.BlockedSince = \$null; \$State\.BlockedLogged = \$false; \$State\.CheckpointSeen = \$false\s*\r?\n\s*if \(\$State\.Pending\)') $true
$cs = New-ReviveState; $cs.CheckpointSeen = $true; $cs.BlockedSince = Get-Date '2026-09-26 03:13:00'
Check-Equal '⑬ 상태 머신: 생존 표본 뒤 CheckpointSeen·BlockedSince 해제' ((Resolve-ReviveSample -State $cs -Valid $true -Dead $false -Wiped $false -CheckpointNeeded $false -CheckpointLimit 3 -LeaveOnLimit $true -Now (Get-Date '2026-09-26 03:13:05') -DispatchBudget 3) + '/' + $(if (-not $cs.CheckpointSeen -and $null -eq $cs.BlockedSince) { 'reset' } else { 'kept' })) 'none/reset'
Check-Equal '⑬ 배선: 클릭 직전 재확인이 Blocked 면 예비 좌표 대신 대기 재확립(입력 없음), 아니면 기존 예비 좌표' ($clearCode -match '(?s)if \(\$recheckValid -and \$deadRecheck\.Dead -and -not \$deadRecheck\.Wiped -and \$deadRecheck\.Blocked\) \{\s*\r?\n\s*if \(\$null -eq \$reviveState\.BlockedSince\) \{\s*\r?\n\s*\$reviveState\.BlockedSince = Get-Date;[^\r\n]*\r?\n\s*\}\s*\r?\n\s*if \(-not \$reviveState\.BlockedLogged\) \{[\s\S]{0,400}?\}\s*\r?\n\s*\} elseif \(\$recheckValid -and \$deadRecheck\.Dead -and -not \$deadRecheck\.Wiped\) \{\s*\r?\n\s*Write-RunLog "\[경고\] 거점 부활 버튼 글자') $true
$recheckBlocked = [regex]::Match($clearCode, '(?s)-and \$deadRecheck\.Blocked\) \{(.*?)\} elseif \(\$recheckValid -and \$deadRecheck\.Dead').Groups[1].Value
Check-Equal '⑬ 배선: 재확인 Blocked 분기에 클릭·키 전송·시도 표시 없음' (($recheckBlocked -match 'Click-|Press-Key|dispatchAttempted = \$true')) $false
Check-Equal '⑬ 배선: 판정기 호출 직전에 거점 필요 판정이 CheckpointSeen 을 합침 (상한 leave 가 클릭 경로와 같은 근거 - 3라운드 P2)' ($clearCode -match '(?s)\$checkpointNeeded = \[bool\]\(\$checkpointNeeded -or \$reviveState\.CheckpointSeen\)\s*\r?\n\s*\$reviveAction = Resolve-ReviveSample -State \$reviveState') $true
$ws = New-ReviveState; $ws.CheckpointSeen = $true; $ws.BlockedSince = Get-Date '2026-09-26 03:13:00'
$wsAct = Resolve-ReviveSample -State $ws -Valid $true -Dead $false -Wiped $true -CheckpointNeeded $true -CheckpointLimit 3 -LeaveOnLimit $true -Now (Get-Date '2026-09-26 03:13:10') -DispatchBudget 3
Check-Equal '⑬ 상태 머신: 전멸 표본은 BlockedSince 만 해제하고 CheckpointSeen 은 유지 (같은 에피소드 - 생존 표본에서만 해제)' ($wsAct + '/' + $(if ($ws.CheckpointSeen -and $null -eq $ws.BlockedSince) { 'seen-kept,blocked-reset' } else { 'wrong' })) 'dispatch/seen-kept,blocked-reset'
$ls = New-ReviveState; $ls.CheckpointConfirmed = 3; $ls.CheckpointSeen = $true
Check-Equal '⑬ 상태 머신: 상한 도달 + 거점 필요(CheckpointSeen 합산)면 공백 표본에서도 leave' (Resolve-ReviveSample -State $ls -Valid $true -Dead $true -Wiped $false -CheckpointNeeded ([bool]($false -or $ls.CheckpointSeen)) -CheckpointLimit 3 -LeaveOnLimit $true -Now (Get-Date '2026-09-26 03:13:20') -DispatchBudget 3) 'leave'
Check-Equal '⑬ 배선: 부활 불가 상태는 판정기보다 앞에서 확정 - 안내 또는 대기 중이면 사전 앵커 탐색(일련번호 게이트) → 무효면 표본 무효 / 적중이면 대기 해제 + 거점 필요=참 / 미탐이면 대기 확립(시각·누적 기록·안내 1회)' ($clearCode -match '(?s)\$blockedNow = \$false\s*\r?\n\s*if \(\$deathValid -and \$death\.Dead -and -not \$death\.Wiped -and \(\$death\.Blocked -or \(\$null -ne \$reviveState\.BlockedSince\)\)\) \{\s*\r?\n\s*\$preAnchorSerial = \$script:captureFailSerial\s*\r?\n\s*\$preAnchorHit = Find-ReviveAnchorPoint -Game \$Game\s*\r?\n\s*\$preAnchorValid = \(-not \$script:screenCaptureFailing\) -and \(\$script:captureFailSerial -eq \$preAnchorSerial\)\s*\r?\n\s*if \(-not \$preAnchorValid\) \{\s*\r?\n\s*\$deathValid = \$false[\s\S]{0,300}?\} elseif \(\$preAnchorHit\) \{[\s\S]{0,400}?\$reviveState\.BlockedSince = \$null; \$reviveState\.BlockedLogged = \$false\s*\r?\n\s*\$reviveState\.CheckpointSeen = \$true[^\r\n]*\r?\n\s*\$checkpointNeeded = \$true[\s\S]{0,300}?\} else \{\s*\r?\n\s*\$blockedNow = \$true\s*\r?\n\s*\$reviveState\.CheckpointSeen = \$true\s*\r?\n\s*if \(\$null -eq \$reviveState\.BlockedSince\) \{\s*\r?\n\s*\$reviveState\.BlockedSince = Get-Date; \$reviveState\.BlockedFailMs = Get-CaptureFailTotalMs; \$reviveState\.BlockedYieldMs = \[double\]\$script:userYieldTotalMs') $true
Check-Equal '⑬ 배선: 사전 확정 블록이 판정기 호출보다 앞' (($clearCode.IndexOf('$blockedNow = $false') -gt 0) -and ($clearCode.IndexOf('$blockedNow = $false') -lt $clearCode.IndexOf('$reviveAction = Resolve-ReviveSample'))) $true
Check-Equal '⑬ 배선: 거점 경로는 대기 중이면 통째로 무입력(빈 분기) / 아닐 때만 전면화·앵커 탐색·클릭·예비 좌표' ($clearCode -match '(?s)\$statueReason = [^\r\n]*\r?\n\s*if \(\$blockedNow\) \{\s*\r?\n\s*\} else \{\s*\r?\n\s*Focus-Game -Game \$Game[\s\S]{0,1400}?\} elseif \(\$anchorHit\) \{\s*\r?\n\s*\$reviveState\.BlockedSince = \$null; \$reviveState\.BlockedLogged = \$false\s*\r?\n\s*\$dispatchAttempted = \$true') $true
Check-Equal '⑬ 배선: 옛 앵커 미탐 뒤 안내 분기(elseif $death.Blocked)는 남지 않음 (사전 확정 블록으로 이동)' ($clearCode -match 'elseif \(\$death\.Blocked\)') $false
$blockedNoop = [regex]::Match($clearCode, '(?s)if \(\$blockedNow\) \{(.*?)\} else \{\s*\r?\n\s*Focus-Game -Game \$Game').Groups[1].Value
Check-Equal '⑬ 배선: 대기 분기 본문에 클릭·키 전송·시도 표시가 없다 (시도 없는 회전)' (($blockedNoop -match 'Click-|Press-Key|dispatchAttempted = \$true')) $false
Check-Equal '⑬ 배선: blocked-timeout 분기 - 어비스는 원인 조각 뒤 퇴장 헬퍼(결과 left · clear · reward 면 계측 뒤 그대로 반환 - 2026-12-05 파티 클리어), 던전류는 진단 캡처 + [완료] + exit 4' ($clearCode -match "(?s)elseif \(\`$reviveAction -eq 'blocked-timeout'\) \{\s*\r?\n\s*if \(-not \`$DungeonMode\) \{[\s\S]{0,300}?\`$script:abyssLeaveCause = '부활 불가 화면 대기 초과로'\s*\r?\n\s*\`$deathExitOutcome = Invoke-AbyssDeathExit -Game \`$Game\s*\r?\n\s*if \(@\('left', 'clear', 'reward'\) -contains \`$deathExitOutcome\) \{ Write-AbyssClearFieldMetrics -Metrics \`$clearFieldMetrics; return \`$deathExitOutcome \}[\s\S]{0,400}?continue\s*\r?\n\s*\}\s*\r?\n\s*Write-LifeDiagnostics -Game \`$Game -Context '부활 불가 화면 대기 초과' -CaptureOnly\s*\r?\n\s*Write-RunLog `"\[완료\] 부활 불가 화면[^\r\n]*`"\s*\r?\n\s*exit 4") $true
Check-Equal '⑬ 배선: leave 분기도 원인 조각을 둔다 (퇴장 헬퍼 호출 앞)' ($clearCode -match "(?s)elseif \(\`$reviveAction -eq 'leave'\) \{[\s\S]{0,600}?\`$script:abyssLeaveCause = '거점 부활 상한으로'[\s\S]{0,400}?Invoke-AbyssDeathExit -Game \`$Game") $true
Check-Equal '⑬ 배선: 어비스 본류 [완료] 문구가 원인 조각으로 조합 (기본 거점 부활 상한으로 · 마무리 실행 갈래 블록도 같은 조각)' ($workerCode -match "(?s)Return-ToAbyssSelection -Game \`$game -SafeStopExitCode \`$\(if \(\`$script:finishOnly\) \{ 4 \} else \{ 10 \}\) -LeaveEntryReason 'abandoned-death-exit'\s*\r?\n(?:\s*#[^\r\n]*\r?\n)*\s*\`$leaveCause = \`$\(if \(\`$script:abyssLeaveCause\) \{ \`$script:abyssLeaveCause \} else \{ '거점 부활 상한으로' \}\)\s*\r?\n\s*if \(\`$script:finishOnly\) \{\s*\r?\n\s*Write-RunLog `"\[완료\] \`$\{leaveCause\} 던전을 나왔습니다 - 마무리 실행이라 다시 입장하지 않고 멈춥니다`"\s*\r?\n\s*exit 4\s*\r?\n\s*\}\s*\r?\n\s*Write-RunLog `"\[완료\] \`$\{leaveCause\} 던전을 나왔습니다 - 선택 화면 복귀 완료[^\r\n]*`"\s*\r?\n\s*exit 10") $true
Check-Equal "⑩ settling 은 사망 화면 - 아래 감시로 내려가지 않고 800ms 뒤 continue" ($clearCode -match "(?s)elseif \(\`$reviveAction -eq 'settling'\) \{\s*\r?\n\s*Start-Sleep -Milliseconds 800\s*\r?\n\s*continue") $true
Check-Equal "⑩ R키가 못 나간 까닭은 키 함수가 적어 둔 것을 그대로 씀 (손댐이면 그 값이 user-active - 규칙 4)" ($clearCode -match "\`$dispatchKind = '가루 부활'[\s\S]{0,300}\} else \{ \`$dispatchSkipReason = \`$script:lastKeySkipReason; \`$dispatchSkipDetail = \`$script:lastKeySkipDetail \}") $true
Check-Equal "⑩ 생략 헬퍼 호출이 양보 누적을 넘김" ($clearCode -match 'Resolve-ReviveDispatchSkip -State \$reviveState -Reason \$dispatchSkipReason -Now \(Get-Date\) -YieldTotalMs \(\[double\]\$script:userYieldTotalMs\)') $true
# 2026-10-13 구현 명세 ② 2.3 (3.4 · 부록 B-16): 옛 단언은 주석 뺀 사본에서 `if ($clearOutcome -eq 'left') {` 부터 `.{0,600}?exit 10` 창을 잘라 마커를 찾았습니다.
#   'left' 복귀 호출에 ` -LeaveEntryReason 'abandoned-death-exit'`(41자)가 붙으면 창 안이 566 → 607자라 일치가 없고, 빈 값('')이 기대 거짓과 늘 같아져
#   마커를 넣어도 통과합니다(빈 참). 그래서 창 대신 AST 로 본류(함수 밖)의 'left' if 블록을 잘라 블록 1개를 먼저 단언하고, 그 본문(주석 뺀 사본)에서 마커를
#   봅니다 - 파티원 사이클의 같은 조건 if 는 함수 안이라 뺍니다(그 블록은 exit 4). 블록이 없으면 마커 단언도 '(블록 없음)' 으로 FAIL
$leftWorkerAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
$mainLeftIfs = @($leftWorkerAst.FindAll({ param($node)
      ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ($node.Clauses[0].Item1.Extent.Text -eq "`$clearOutcome -eq 'left'") }, $true) | Where-Object {
      $leftInsideFunction = $false
      for ($leftAncestor = $_.Parent; $null -ne $leftAncestor; $leftAncestor = $leftAncestor.Parent) {
        if ($leftAncestor -is [System.Management.Automation.Language.FunctionDefinitionAst]) { $leftInsideFunction = $true }
      }
      -not $leftInsideFunction })
Check-Equal "⑩ 본류 left 분기 - 함수 밖 'left' if 블록 1개 (아래 마커 단언의 대상 - 창 단언의 빈 참 방지, ② 2.3)" $mainLeftIfs.Count 1
$mainLeftMarker = $(if ($mainLeftIfs.Count -eq 1) { [bool]((Remove-SourceComments -Text $mainLeftIfs[0].Clauses[0].Item2.Extent.Text) -match 'Write-CustomClearMarker') } else { '(블록 없음)' })
Check-Equal '⑩ 본류 left 분기는 커스텀 클리어 마커를 쓰지 않는다 (클리어가 아님)' $mainLeftMarker $false
$exitBody = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Invoke-AbyssDeathExit')))
Check-Equal '⑩ 퇴장 헬퍼: 캡처 실패 동결(안전 중지 진입점 + 복구 탐침 + 탐침 복구 표식 + continue - 마감은 되돌리지 않음, 규칙 15 ①)' ($exitBody -match '(?s)if \(\$script:screenCaptureFailing\) \{\s*\r?\n\s*Test-SafeStopDuringCaptureFail\s*\r?\n\s*Start-Sleep -Seconds 2\s*\r?\n\s*\[void\]\(Test-CaptureRecovered -Game \$Game\)\s*\r?\n\s*\$freezeRecovered = -not \$script:screenCaptureFailing\s*\r?\n\s*continue') $true
Check-Equal '⑩ 퇴장 헬퍼: 마감은 파티원 시계(양보 · 캡처 실패 누적 차분 - 규칙 15 ①) + 초과는 진단 캡처 뒤 throw' ($exitBody -match '(?s)if \(Test-AbyssMemberClockExpired -Clock \$exitClock\) \{[\s\S]{0,900}?Write-LifeDiagnostics[\s\S]{0,200}?throw') $true   # 사이에 캡처 탐침 + 주석 (구현 리뷰 2차)
Check-Equal '⑩ 퇴장 헬퍼: 조작 중이면 양보(Wait-UserYieldEnd) + 연속 수 초기화' ($exitBody -match 'if \(Test-UserRecentlyActive\) \{ \$fieldStreak = 0; \$insideStreak = 0; Wait-UserYieldEnd -Game \$Game -Context') $true
Check-Equal "⑩ 퇴장 헬퍼: '나가기' 는 팝업 제목(Test-AbyssExitPopupText)이 확인된 뒤 버튼 영역에서 글자 위치 클릭, 전송 여부로 계수" ($exitBody -match "(?s)if \(Test-AbyssExitPopupText -Text \`$popupTitle\) \{[\s\S]{0,400}?Find-GameTextPoint -Game \`$Game -ReferenceX \`$rgAbyssExitPopupButtons\[0\][\s\S]{0,300}?-SearchText '나가기'[\s\S]{0,400}?Click-ScreenPoint -X \`$exitWord\.X -Y \`$exitWord\.Y\s*\r?\n\s*if \(\`$script:lastClickPerformed\) \{ \`$exitClicks\+\+") $true
Check-Equal '⑩ 퇴장 헬퍼: 문 아이콘은 사망·전멸 화면이 유효하게 확인될 때만 (팝업 분기 뒤)' ($exitBody -match '(?s)\$death = Get-DeathScreenInfo -Game \$Game\s*\r?\n\s*if \(\$script:screenCaptureFailing -or \$script:captureFailSerial -ne \$deathSerial\) \{ continue \}\s*\r?\n\s*if \(\$death\.Dead -or \$death\.Wiped\) \{[\s\S]{0,300}?Click-GamePoint -Game \$Game -ReferenceX \$ptAbyssDeathExit\[0\] -ReferenceY \$ptAbyssDeathExit\[1\]') $true
Check-Equal '⑩ 퇴장 헬퍼: 본문의 직접 키 입력 0 (출석 완료 Space 는 게이트 뒤 이벤트 정리 안에서만 - 2026-11-22 결정 ③ · 키를 보낼 수 있는 호출은 ⑬ 명령 허용 목록이 지킴)' ($exitBody -match 'Press-Key|keybd_event|SendKeys') $false
# 2026-12-04 분류기 C 호출부 단계 6(설계 v1.2 2절 '사망 퇴장' 행 · 구현 메모 구현_호출부6_사망퇴장.md 결정 5): 필드 2연속 if 는 평평한 두 if - 전송 0 이면 stay, 그 두 표본이
#   필드 후보(후보 연속 2 이상)일 때만 left, 모자라면 결론 없이 관측을 이어 감(꼬리 return 'stay' 가 남으면 전송 뒤에도 stay 가 나 호출부가 클리어 감시를 다시 돎)
Check-Equal "⑩ 퇴장 헬퍼: 필드 2연속은 '나가기' 를 보낸 뒤에만 그리고 그 두 표본이 필드 후보일 때만 left(후보가 모자라면 결론 없이 관측 계속 - 분류기 C 단계 6), 안 보냈으면 stay (던전 안 필드 오판 방어) / 던전 안 2연속(나가기 전) → stay, 나가기 뒤면 관측 경고 1회 + 재시도(규칙 8)" ($exitBody -match "(?s)if \(\`$fieldStreak -ge 2\) \{\s*\r?\n\s*if \(\`$exitClicks -eq 0\) \{ return 'stay' \}\s*\r?\n\s*if \(\`$deathExitCandidateStreak -ge 2\) \{[\s\S]{0,200}?return 'left'\s*\r?\n\s*\}\s*\r?\n\s*\}\s*\r?\n\s*if \(\`$insideStreak -ge 2\) \{\s*\r?\n\s*if \(\`$exitClicks -eq 0\) \{ return 'stay' \}\s*\r?\n\s*if \(-not \`$insideAfterExitLogged\) \{[\s\S]{0,600}?\`$insideAfterExitLogged = \`$true") $true
# ⑫ 구현 리뷰 2차 반영 배선 (2026-09-25 밤)
Check-Equal '⑫ 마감 블록: 진입 전 일련번호 기록' ($clearCode -match '(?s)\$deadlineSerial = \$script:captureFailSerial\s*\r?\n\s*if \(\(Get-Date\) -ge \$deadline\) \{') $true
Check-Equal '⑫ 마감 블록: 사망 표본 탐침 뒤(전투 연장 앞)에 플래그∨일련번호 동결 분기' ($clearCode -match '(?s)\} elseif \(\$reviveEnabled -and \(\(\$reviveState\.Pending -and -not \$reviveState\.PowderPopupSeen\) -or \(Test-DeathScreenValid -Game \$Game\)\)\) \{[\s\S]{0,600}?\} elseif \(\$script:screenCaptureFailing -or \(\$script:captureFailSerial -ne \$deadlineSerial\)\) \{\s*\r?\n\s*\} elseif \(\(Get-Date\) -lt \$extendLimit') $true
# 2026-09-30 ⑥e 설계 3절 4: 파티원(-MemberMode) 마감 탐침 뒤에 같은 모양의 동결 분기가 하나 더 붙어 4 → 5 (비파티원에게는 탐침이 단락돼 무동작 -
#   탐침 도중 같은 회전 실패 → 복구면 종료를 확정하지 않고 동결에 맡김, 규칙 15). 개수는 test_audit_fixes 의 '캡처 실패 분기 6곳' 과 짝입니다
Check-Equal '⑫ 마감 블록: 동결 분기 5곳 전부 일련번호 대조 (탐침 사이 실패를 뒤 성공이 가리지 못함)' ([regex]::Matches($clearCode, '\} elseif \(\$script:screenCaptureFailing -or \(\$script:captureFailSerial -ne \$deadlineSerial\)\) \{').Count) 5
Check-Equal '⑫ 마감 블록: 플래그만 보는 elseif 는 남지 않음' ([regex]::Matches($clearCode, '\} elseif \(\$script:screenCaptureFailing\) \{').Count) 0
Check-Equal '⑫ 퇴장 헬퍼: 회전 서두에서 생략 사유 비움 (규칙 4)' ($exitBody -match '(?s)\$turnSerial = \$script:captureFailSerial\s*\r?\n\s*\$script:lastClickSkipReason = ''''\s*\r?\n\s*if \(\$script:screenCaptureFailing\)') $true
Check-Equal '⑫ 퇴장 헬퍼: 조작 양보가 마감 판정보다 앞' ($exitBody -match '(?s)if \(Test-UserRecentlyActive\) \{ \$fieldStreak = 0; \$insideStreak = 0; Wait-UserYieldEnd -Game \$Game -Context ''던전 퇴장''; continue \}\s*\r?\n\s*if \(Test-AbyssMemberClockExpired -Clock \$exitClock\) \{') $true
Check-Equal "⑫ 퇴장 헬퍼: 두 클릭('나가기'·문 아이콘) 모두 user-active 생략이면 양보 뒤 continue (마감 미소비)" ([regex]::Matches($exitBody, "elseif \(\`$script:lastClickSkipReason -eq 'user-active'\) \{[^\r\n]*Wait-UserYieldEnd -Game \`$Game -Context '던전 퇴장'; continue \}").Count) 2
Check-Equal "⑫ 퇴장 헬퍼: '나가기' 클릭 직후 전송 판정 → 바로 다음 줄이 user-active 양보 (지역 짝)" ($exitBody -match "(?s)Click-ScreenPoint -X \`$exitWord\.X -Y \`$exitWord\.Y\s*\r?\n\s*if \(\`$script:lastClickPerformed\) \{ \`$exitClicks\+\+; \`$lastExitClickAt = Get-Date;[^\r\n]*\}\s*\r?\n\s*elseif \(\`$script:lastClickSkipReason -eq 'user-active'\) \{ \`$fieldStreak = 0; \`$insideStreak = 0; Wait-UserYieldEnd") $true
Check-Equal "⑫ 퇴장 헬퍼: 문 아이콘 클릭 뒤 전송 판정 블록 → 바로 user-active 양보 (지역 짝)" ($exitBody -match "(?s)Click-GamePoint -Game \`$Game -ReferenceX \`$ptAbyssDeathExit\[0\] -ReferenceY \`$ptAbyssDeathExit\[1\]\s*\r?\n\s*if \(\`$script:lastClickPerformed\) \{[\s\S]{0,400}?\}\s*\r?\n\s*elseif \(\`$script:lastClickSkipReason -eq 'user-active'\) \{ Wait-UserYieldEnd -Game \`$Game -Context '던전 퇴장'; continue \}\s*\r?\n\s*Start-Sleep -Milliseconds 1500") $true
Check-Equal '⑫ 퇴장 헬퍼: 마감 확정 전 캡처 탐침(Test-CaptureRecovered) - 실패면 continue (동결이 마감을 멈춤 - 되돌리지 않음), 성공 뒤에만 진단·throw' ($exitBody -match '(?s)if \(Test-AbyssMemberClockExpired -Clock \$exitClock\) \{\s*\r?\n\s*if \(-not \(Test-CaptureRecovered -Game \$Game\)\) \{ continue \}\s*\r?\n\s*Write-LifeDiagnostics -Game \$Game -Context ''던전 퇴장 확인 초과'' -CaptureOnly\s*\r?\n\s*throw') $true
Check-Equal '⑫ 기준 변수 대입은 각 1회 (탐침 뒤에서 덮어쓰지 않음 - 리뷰 보강)' ('{0}/{1}/{2}' -f ([regex]::Matches($clearCode, '\$deathSampleSerial = ').Count), ([regex]::Matches($clearCode, '\$deathSampleBlocked = ').Count), ([regex]::Matches($clearCode, '\$deadlineSerial = ').Count)) '1/1/1'
Check-Equal '⑫ 퇴장 헬퍼: 회전 일련번호 대입 1회 + 마지막 나가기 시각 기록' ('{0}/{1}' -f ([regex]::Matches($exitBody, '\$turnSerial = ').Count), ([regex]::Matches($exitBody, '\$lastExitClickAt = Get-Date').Count)) '1/1'
Check-Equal '⑫ 퇴장 헬퍼: 팝업 회전이 필드/던전 안 연속을 끊음' ($exitBody -match '(?s)if \(Test-AbyssExitPopupText -Text \$popupTitle\) \{\s*\r?\n\s*\$fieldStreak = 0; \$insideStreak = 0') $true
Check-Equal '⑫ 퇴장 헬퍼: 관측 경고 플래그 선언' ($exitBody -match '\$insideAfterExitLogged = \$false') $true
# ⑬ 2026-11-22 사망 퇴장 게이트 · 마감 시계 · 창 좌표 catch 배선 (설계 .claude\설계\사망퇴장NPC\설계안_v1.6.md 5.1 · 14.2 · 14.3). 주석 뺀 사본 · AST 로 봅니다
$exitSourceText = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Invoke-AbyssDeathExit'))
$exitFunctionAst = [System.Management.Automation.Language.Parser]::ParseInput($exitSourceText, [ref]$null, [ref]$null).Find({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)
function Get-ExitNodeCode { param($Node) return (((Remove-SourceComments -Text ([string]$Node.Extent.Text)) -replace '\s+', ' ').Trim()) }
$exitLoops = @($exitFunctionAst.Body.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.WhileStatementAst]) -and ($_.Condition.Extent.Text -eq '$true') })
Check-Equal '⑬ 퇴장 헬퍼: 최상위 while ($true) 1개' $exitLoops.Count 1
Check-Equal '⑬ 마감 시계: $exitClock 생성 1 · 지역 마감 $deadline 0 · AddSeconds 0 · 단독 양보 마감 0 · 직접 차분 마감 0 · 시계 원소 대입 0 · AddMilliseconds 0' `
  ('{0} · {1} · {2} · {3} · {4} · {5} · {6}' -f [regex]::Matches($exitBody, '\$exitClock = New-AbyssMemberClock -LimitSeconds \$TimeoutSeconds').Count, [regex]::Matches($exitBody, '\$deadline').Count,
    [regex]::Matches($exitBody, 'AddSeconds').Count, [regex]::Matches($exitBody, 'Get-YieldAdjustedDeadline').Count, [regex]::Matches($exitBody, 'Get-FreezeAdjustedDeadline').Count,
    [regex]::Matches($exitBody, '\.Deadline\s*=').Count, [regex]::Matches($exitBody, 'AddMilliseconds').Count) '1 · 0 · 0 · 0 · 0 · 0 · 0'
$exitFreezeIfs = @($exitFunctionAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ($node.Clauses[0].Item1.Extent.Text -eq '$script:screenCaptureFailing') }, $true))
$exitFreezeWhiles = @($exitFunctionAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.WhileStatementAst]) -and ($node.Condition.Extent.Text -eq '$script:screenCaptureFailing') }, $true))
$exitFreezeBody = $(if ($exitFreezeIfs.Count -eq 1) { Remove-SourceComments -Text $exitFreezeIfs[0].Clauses[0].Item2.Extent.Text } else { '(동결 if 없음)' })
Check-Equal '⑬ 동결 블록: 조건이 정확히 $script:screenCaptureFailing 인 if 1 · while 0 · 본문의 시계 명령 · 마감 · 알 수 없음 상태 0 (되돌림 부활 변이 - 위 ⑩ 동결 꼴 단언은 꼴만 봄)' `
  ('{0} · {1} · {2}' -f $exitFreezeIfs.Count, $exitFreezeWhiles.Count, [regex]::Matches($exitFreezeBody, 'New-AbyssMemberClock|Set-AbyssMemberClock|Suspend-AbyssMemberClock|Resume-AbyssMemberClock|Deadline|AddSeconds|AddMilliseconds|\$unknownClock|\$overlayTried|\$exitClock').Count) '1 · 0 · 0'
$exitLoopStatements = $(if ($exitLoops.Count -eq 1) { @($exitLoops[0].Body.Statements) } else { @() })
Check-Equal '⑬ 회전 차례: 일련번호 · 메타 비움 · 동결 · 양보 · 만료 · 탐침 복구 표식 · 판독 try · 1초 대기 (8문장 - 2026-12-05 3b 파티 클리어 하단 판독은 판독 try 안이라 그대로)' `
  ((@($exitLoopStatements | ForEach-Object { $_.GetType().Name -replace 'StatementAst$', '' -replace 'Ast$', '' })) -join ',') 'Assignment,Assignment,If,If,If,If,Try,Pipeline'
Check-Equal '⑬ 탐침 복구 표식 블록: 만료 블록 바로 뒤 · 내용은 표식 끔 + 700ms + continue 뿐' $(if ($exitLoopStatements.Count -ge 6) { Get-ExitNodeCode $exitLoopStatements[5] } else { '' }) 'if ($freezeRecovered) { $freezeRecovered = $false; Start-Sleep -Milliseconds 700; continue }'
Check-Equal '⑬ 탐침 복구 표식: $freezeRecovered 대입 셋(첫머리 거짓 · 동결 -not 플래그 · 표식 블록 거짓)' `
  ((@($exitFunctionAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$freezeRecovered') }, $true) | ForEach-Object { $_.Right.Extent.Text })) -join ' | ') '$false | -not $script:screenCaptureFailing | $false'
$exitOuterTry = $(if ($exitLoopStatements.Count -ge 7) { $exitLoopStatements[6] } else { $null })
$exitCatchCondition = $(if (($null -ne $exitOuterTry) -and ($exitOuterTry -is [System.Management.Automation.Language.TryStatementAst]) -and ($exitOuterTry.CatchClauses.Count -eq 1) -and ($exitOuterTry.CatchClauses[0].Body.Statements.Count -ge 1) -and ($exitOuterTry.CatchClauses[0].Body.Statements[0] -is [System.Management.Automation.Language.IfStatementAst])) {
    (($exitOuterTry.CatchClauses[0].Body.Statements[0].Clauses[0].Item1.Extent.Text) -replace '\s+', ' ').Trim() } else { '' })
Check-Equal '⑬ 창 좌표 catch: 판독 · 입력 구간 try 1 · catch 절 1(형식 없음) · finally 없음 · catch 본문 = if(조건) { throw } + continue · try 첫 문장 = 팝업 제목 판독' `
  $(if ($exitOuterTry -is [System.Management.Automation.Language.TryStatementAst]) { '{0} · {1} · {2} · {3} · {4}' -f $exitOuterTry.CatchClauses.Count, $(if ($exitOuterTry.CatchClauses.Count -eq 1) { $exitOuterTry.CatchClauses[0].CatchTypes.Count } else { -1 }), [bool]$exitOuterTry.Finally,
      $(if ($exitOuterTry.CatchClauses.Count -eq 1) { (@($exitOuterTry.CatchClauses[0].Body.Statements) | ForEach-Object { if ($_ -is [System.Management.Automation.Language.IfStatementAst]) { 'if{' + (Get-ExitNodeCode $_.Clauses[0].Item2) + '}' } else { Get-ExitNodeCode $_ } }) -join ' + ' } else { '' }),
      ((Get-ExitNodeCode $exitOuterTry.Body.Statements[0]) -replace ' -ReferenceY.*$', '') } else { '(try 없음)' }) `
  '1 · 0 · False · if{{ throw }} + continue · $popupTitle = (Get-GameRegionOcrText -Game $Game -ReferenceX $rgAbyssExitPopupTitle[0]'
Check-Equal '⑬ 창 좌표 catch 조건 = 선례 글자 그대로(실패 중 ∧ 원인 gameWindowGone ∧ 두 문구 정확 일치)' $exitCatchCondition "-not (`$script:screenCaptureFailing -and (`$script:captureFailCause -eq 'gameWindowGone') -and (@('OCR용 게임 창 좌표를 읽지 못했습니다.', '게임 창 좌표를 읽지 못했습니다.') -contains `$_.Exception.Message))"
$exitGateTries = @($exitFunctionAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.TryStatementAst]) -and (@($node.Body.Statements | Where-Object { (Get-ExitNodeCode $_) -eq '[void](Clear-EventOverlay -Game $Game -StartAttempt $overlayAttemptsUsed)' }).Count -eq 1) }, $true))
Check-Equal '⑬ 정리 호출: 본문 Clear-EventOverlay 1곳 · 그 문장을 직접 담은 try 1 · Suspend 1 · Resume 1 · $overlayTried = $true 1' `
  ('{0} · {1} · {2} · {3} · {4}' -f [regex]::Matches($exitBody, 'Clear-EventOverlay').Count, $exitGateTries.Count, [regex]::Matches($exitBody, 'Suspend-AbyssMemberClock').Count, [regex]::Matches($exitBody, 'Resume-AbyssMemberClock').Count,
    [regex]::Matches($exitBody, '\$overlayTried = \$true').Count) '1 · 1 · 1 · 1 · 1'
$exitGateOuterIf = $null
if ($exitGateTries.Count -eq 1) {
  $exitGateTry = $exitGateTries[0]
  $exitGateBlock = @($exitGateTry.Parent.Statements)
  $exitGateIndex = [array]::IndexOf($exitGateBlock, $exitGateTry)
  # 11-22 설계 v1.4 · v1.5(확인 라운드 2 · 3): 정리는 그 연속에서 이미 쓴 시도 수부터(-StartAttempt) 부르고, finally 는 Resume 뒤 정리가 공개한 쓴 시도 수를 받아 둠
  Check-Equal '⑬ 정리 try: 문장 셋(첫 시작이면 전용 진단 · 쓴 시도 수부터 정리 · 정상 반환 뒤 시도 표식) · catch 0 · finally = Resume · 쓴 시도 기록' `
    ('{0} · {1} · {2}' -f ((@($exitGateTry.Body.Statements) | ForEach-Object { Get-ExitNodeCode $_ }) -join ' ; '), $exitGateTry.CatchClauses.Count, $(if ($exitGateTry.Finally) { (@($exitGateTry.Finally.Statements) | ForEach-Object { Get-ExitNodeCode $_ }) -join ' ; ' } else { '' })) `
    ("if (`$overlayFirst) { [void](Save-AbyssDeathExitDiagnostics -Game `$Game -Context '던전 퇴장 이벤트 정리 전') } ; [void](Clear-EventOverlay -Game `$Game -StartAttempt `$overlayAttemptsUsed) ; `$overlayTried = `$true · 0 · Resume-AbyssMemberClock -Clock `$exitClock ; `$overlayAttemptsUsed = [int]`$script:eventOverlayAttempt")
  Check-Equal '⑬ 정리 try 앞뒤: 바로 앞 Suspend · 그 앞 안내 if/else · $overlayStarted = $true · $overlayFirst = -not $overlayStarted / 뒤 연속 0 · continue' `
    ('{0} / {1}' -f ((@($exitGateBlock[0..($exitGateIndex - 1)]) | ForEach-Object { (Get-ExitNodeCode $_) -replace '^if \(\$overlayFirst\) \{ Write-RunLog .*$', 'if-log' }) -join ' ; '),
      ((@($exitGateBlock[($exitGateIndex + 1)..($exitGateBlock.Count - 1)]) | ForEach-Object { Get-ExitNodeCode $_ }) -join ' ; ')) `
    ('$overlayFirst = -not $overlayStarted ; $overlayStarted = $true ; if-log ; Suspend-AbyssMemberClock -Clock $exitClock / $fieldStreak = 0 ; $insideStreak = 0 ; continue')
  $exitGateIf = $exitGateTry.Parent.Parent
  $exitGateOuterIf = $(if ($exitGateIf.Parent.Parent -is [System.Management.Automation.Language.IfStatementAst]) { $exitGateIf.Parent.Parent } else { $null })
  Check-Equal '⑬ 게이트 조건: 연속 시도 표식 거짓 ∧ 알 수 없음 시계 만료 ∧ 90초 시계 미만료 / 앞 갈래 = 시계 없으면 생성 / 바깥 = if ($hud) 다시 무장 · elseif ($exitClicks -gt 0)' `
    $(if ($exitGateIf -is [System.Management.Automation.Language.IfStatementAst]) { '{0} / {1} / {2}' -f ((($exitGateIf.Clauses[1].Item1.Extent.Text) -replace '\s+', ' ').Trim()),
        ((Get-ExitNodeCode $exitGateIf.Clauses[0].Item1) + ' => ' + (Get-ExitNodeCode $exitGateIf.Clauses[0].Item2)),
        $(if ($exitGateIf.Parent.Parent -is [System.Management.Automation.Language.IfStatementAst]) { $outerHud = $exitGateIf.Parent.Parent; ((Get-ExitNodeCode $outerHud.Clauses[0].Item1) + ' => ' + (Get-ExitNodeCode $outerHud.Clauses[0].Item2) + ' | elseif ' + (Get-ExitNodeCode $outerHud.Clauses[1].Item1)) } else { '' }) } else { '' }) `
    '(-not $overlayTried) -and (Test-AbyssMemberClockExpired -Clock $unknownClock) -and (-not (Test-AbyssMemberClockExpired -Clock $exitClock)) / $null -eq $unknownClock => { $unknownClock = New-AbyssMemberClock -LimitSeconds $memberUnknownOverlaySeconds } / $hud => { $unknownClock = $null; $overlayTried = $false; $overlayStarted = $false; $overlayAttemptsUsed = 0 } | elseif $exitClicks -gt 0'
}
# 게이트 자리(설계 5.1 · 3.5): 판독 try 안에서 추적기 판독 → 바로 다음 문장이 HUD 판독 가드(회전 일련번호) → 그 뒤 분류 → 게이트(바깥 if ($hud) … elseif)
#   앵커를 못 찾으면 거짓이라 FAIL (11-23 사전 리뷰: 옛 단언은 정리 호출 글자가 추적기 판독 글자보다 뒤인지만 봐서 앵커가 없으면 빈 참이 될 수 있었고, 기준도
#   설계의 HUD 가드보다 한 문장 앞이었음 - 추적기 판독과 가드 사이에 게이트를 끼우는 변이는 D15 가 행동으로 잡지만 글자 계약도 맞춤)
$exitTryStatements = $(if ($exitOuterTry -is [System.Management.Automation.Language.TryStatementAst]) { @($exitOuterTry.Body.Statements) } else { @() })
$questReadIndex = -1
for ($statementIndex = 0; $statementIndex -lt $exitTryStatements.Count; $statementIndex++) {
  if ((Get-ExitNodeCode $exitTryStatements[$statementIndex]).StartsWith('$quest = $(if ($hud)', [StringComparison]::Ordinal)) { $questReadIndex = $statementIndex }
}
$hudGuardIndex = $(if (($questReadIndex -ge 0) -and (($questReadIndex + 1) -lt $exitTryStatements.Count) -and
    ((Get-ExitNodeCode $exitTryStatements[$questReadIndex + 1]) -eq 'if ($script:screenCaptureFailing -or $script:captureFailSerial -ne $turnSerial) { continue }')) { $questReadIndex + 1 } else { -1 })
$gateOuterIndex = $(if ($null -ne $exitGateOuterIf) { [array]::IndexOf($exitTryStatements, $exitGateOuterIf) } else { -1 })
Check-Equal '⑬ 게이트 자리: 추적기 판독 바로 뒤 HUD 판독 가드 · 게이트 바깥 if 는 그 가드 뒤 (판독 try 의 문장 차례 - 앵커 없으면 FAIL)' `
  ('{0} · {1} · {2}' -f ($questReadIndex -ge 0), ($hudGuardIndex -ge 0), (($hudGuardIndex -ge 0) -and ($gateOuterIndex -gt $hudGuardIndex))) 'True · True · True'
Check-Equal '⑬ 초기화 · 다시 무장: while 앞 두 줄($freezeRecovered = $false · 알 수 없음 상태 셋) · 본문 글자 개수 4(초기화 1 + 팝업 · 사망 · HUD 다시 무장 3) · 알 수 없음 시계 생성 1' `
  ('{0} · {1} · {2} · {3}' -f (@($exitFunctionAst.Body.EndBlock.Statements | Where-Object { (Get-ExitNodeCode $_) -eq '$freezeRecovered = $false' }).Count),
    (@($exitFunctionAst.Body.EndBlock.Statements | Where-Object { (Get-ExitNodeCode $_) -eq '$unknownClock = $null' }).Count),
    [regex]::Matches($exitBody, '\$unknownClock = \$null; \$overlayTried = \$false; \$overlayStarted = \$false').Count,
    [regex]::Matches($exitBody, '\$unknownClock = New-AbyssMemberClock -LimitSeconds \$memberUnknownOverlaySeconds').Count) '1 · 1 · 4 · 1'
# 연속별 정리 시도 수(설계 v1.4 14.2): 초기화 · 다시 무장 세 곳에서 0 - 네 곳 모두 세 변수 묶음 바로 뒤 · while 앞 초기화 문장 1 · 대입은 그 넷과 finally 기록뿐
Check-Equal '⑬ 연속별 정리 시도 수: 묶음 뒤 0 네 곳 · while 앞 초기화 1 · 대입 전체 5(0 넷 + finally 기록)' `
  ('{0} · {1} · {2}' -f [regex]::Matches($exitBody, '\$overlayStarted = \$false; \$overlayAttemptsUsed = 0').Count,
    (@($exitFunctionAst.Body.EndBlock.Statements | Where-Object { (Get-ExitNodeCode $_) -eq '$overlayAttemptsUsed = 0' }).Count),
    [regex]::Matches($exitBody, '\$overlayAttemptsUsed = ').Count) '4 · 1 · 5'
# 초기화 자리(설계 5.1): 탐침 복구 표식 · 알 수 없음 상태 · 연속별 시도 수의 초기화 문장이 모두 최상위 while 앞 (11-23 사전 리뷰: 위 단언은 개수만 봐서 자리를 못 지킴)
$exitEndStatements = @($exitFunctionAst.Body.EndBlock.Statements)
$exitWhileIndex = $(if ($exitLoops.Count -eq 1) { [array]::IndexOf($exitEndStatements, $exitLoops[0]) } else { -1 })
# 2026-12-04 분류기 C 단계 6: 필드 후보 연속도 while 앞 단독 문장으로 초기화(파티원 경로 D → 클리어 감시 → 이 함수의 동적 범위 - 구현 메모 결정 2)
$exitInitChecks = foreach ($initCode in @('$freezeRecovered = $false', '$unknownClock = $null', '$overlayAttemptsUsed = 0', '$deathExitCandidateStreak = 0')) {
  $initIndex = -1
  for ($statementIndex = 0; $statementIndex -lt $exitEndStatements.Count; $statementIndex++) { if ((Get-ExitNodeCode $exitEndStatements[$statementIndex]) -eq $initCode) { $initIndex = $statementIndex } }
  (($initIndex -ge 0) -and ($exitWhileIndex -gt $initIndex))
}
Check-Equal '⑬ 초기화 자리: 표식 · 알 수 없음 상태 · 연속별 시도 수 · 필드 후보 연속(단계 6) 초기화 문장이 모두 while 앞' ((@($exitInitChecks) | ForEach-Object { [string]$_ }) -join ' · ') 'True · True · True · True'
# 2026-12-04 분류기 C 단계 6 정적 배선(구현 메모 결정 2 ~ 6 · 설계와 다른 점 - 행동이 같아지는 바꿈은 진리표가 못 가르므로 글자로 지킴: -HudVisible $true · -InDungeonQuest $false ·
#   "-ne 'hud-undecided'" · 0 대입 자리마다 후보 0 · 분류를 게이트 뒤로 · 복사를 가드 앞으로). 'left' = 끊김 없는 마지막 두 판독 표본이 모두 필드 후보(필드 후보 ⊂ HUD + 던전명 없음)라
#   그 바꿈들은 결과가 같습니다 - 단계 3 메모와 같은 처리
$deathExitAfterGuard = $(if (($hudGuardIndex -ge 0) -and (($hudGuardIndex + 4) -lt $exitTryStatements.Count)) {
    '{0} ; {1} ; {2} ; {3}' -f (Get-ExitNodeCode $exitTryStatements[$hudGuardIndex + 1]), (Get-ExitNodeCode $exitTryStatements[$hudGuardIndex + 2]), (Get-ExitNodeCode $exitTryStatements[$hudGuardIndex + 3]),
      (Get-ExitNodeCode $exitTryStatements[$hudGuardIndex + 4]) } else { '(가드 뒤 문장 넷 없음)' })
Check-Equal '⑬ 단계 6 가드 뒤 문장 차례: 판독문 복사(HUD 거짓이면 빈 글) → 분류(네 인자 글자 그대로 · Valid = 회전 가드) → 후보 연속 갱신(필드 후보면 +1 · 그 밖 0) → 옛 세 갈래 그대로 · 함수 안 분류 호출 1 (그 바로 뒤 +5 가 3b 파티 클리어 - R-NC2)' `
  ('{0} · {1}' -f $deathExitAfterGuard, [regex]::Matches($exitBody, 'Resolve-AbyssLocationSample').Count) `
  ('$deathExitTrackerText = $(if ($hud) { [string]$script:lastQuestTrackerText } else { '''' }) ; $deathExitLocationSample = Resolve-AbyssLocationSample -Valid $true -HudVisible $hud -InDungeonQuest $quest -TrackerText $deathExitTrackerText ; if ($deathExitLocationSample.State -eq ''field-candidate'') { $deathExitCandidateStreak++ } else { $deathExitCandidateStreak = 0 } ; if ($hud -and -not $quest) { $fieldStreak++; $insideStreak = 0 } elseif ($hud -and $quest) { $insideStreak++; $fieldStreak = 0 } else { $fieldStreak = 0; $insideStreak = 0 } · 1')
# 후보 연속을 쓰는 자리: 대입 2(while 앞 '= 0' · 갱신 if 의 else '= 0') · ++ 1(갱신 if 본문 - ++ 는 대입문이 아니라 따로 셈) · 비교 1('-ge 2' - 필드 2연속 if 안).
#   지금의 0 대입 자리(양보 둘 · 팝업 · 사망 · HUD 없음 · 정리 뒤)에서 후보도 0 으로 돌리면 대입이 늘어 이 행이 FAIL 합니다(그 바꿈은 행동이 같음 - 설계 '그대로')
$deathExitUpdateIf = $(if (($hudGuardIndex -ge 0) -and (($hudGuardIndex + 3) -lt $exitTryStatements.Count)) { $exitTryStatements[$hudGuardIndex + 3] } else { $null })
$deathExitFieldIfs = @($exitTryStatements | Where-Object { ($_ -is [System.Management.Automation.Language.IfStatementAst]) -and ((($_.Clauses[0].Item1.Extent.Text) -replace '\s+', ' ').Trim() -eq '$fieldStreak -ge 2') })
function Test-DeathExitInside { param($Node, $Container) if ($null -eq $Container) { return $false }; for ($ancestor = $Node.Parent; $null -ne $ancestor; $ancestor = $ancestor.Parent) { if ([object]::ReferenceEquals($ancestor, $Container)) { return $true } }; return $false }
$deathExitCandidateAssignments = @($exitFunctionAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$deathExitCandidateStreak') }, $true))
$deathExitCandidatePlus = @($exitFunctionAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.UnaryExpressionAst]) -and ($node.TokenKind -eq [System.Management.Automation.Language.TokenKind]::PostfixPlusPlus) -and ($node.Child.Extent.Text -eq '$deathExitCandidateStreak') }, $true))
$deathExitCandidateCompares = @($exitFunctionAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.BinaryExpressionAst]) -and ($node.Left.Extent.Text -eq '$deathExitCandidateStreak') }, $true))
Check-Equal '⑬ 단계 6 후보 연속 쓰기 자리: 대입 2(while 앞 1 · 갱신 if 1 · 모두 = 0) · ++ 1(갱신 if) · 비교 1(-ge 2 · 필드 2연속 if 안)' `
  ('대입 {0}(while 앞 {1} · 갱신 if {2} · 오른쪽 {3}) · ++ {4}(갱신 if {5}) · 비교 {6}({7} · 필드 if {8})' -f $deathExitCandidateAssignments.Count,
    @($deathExitCandidateAssignments | Where-Object { [array]::IndexOf($exitEndStatements, $_) -ge 0 }).Count,
    @($deathExitCandidateAssignments | Where-Object { Test-DeathExitInside -Node $_ -Container $deathExitUpdateIf }).Count,
    ((@($deathExitCandidateAssignments | ForEach-Object { $_.Right.Extent.Text }) | Sort-Object -Unique) -join '/'),
    $deathExitCandidatePlus.Count, @($deathExitCandidatePlus | Where-Object { Test-DeathExitInside -Node $_ -Container $deathExitUpdateIf }).Count,
    $deathExitCandidateCompares.Count, ((@($deathExitCandidateCompares | ForEach-Object { $_.Extent.Text })) -join '/'),
    @($deathExitCandidateCompares | Where-Object { ($deathExitFieldIfs.Count -eq 1) -and (Test-DeathExitInside -Node $_ -Container $deathExitFieldIfs[0]) }).Count) `
  '대입 2(while 앞 1 · 갱신 if 1 · 오른쪽 0) · ++ 1(갱신 if 1) · 비교 1($deathExitCandidateStreak -ge 2 · 필드 if 1)'
# 후보 연속의 언급 전부(AST): 위 행은 대입 왼쪽 글자 · 후위 ++ · 비교 왼쪽 글자만 세어 '${deathExitCandidateStreak} = 0' · '$local:deathExitCandidateStreak = 0' ·
#   '$deathExitCandidateStreak--' 를 놓침(12-04 시험 검증 변이 제안 P-02 ~ P-04 - 팝업 제목 판독 가드에 넣으면 이 행 전에는 행동 행도 없었음 → D78a 도 더함).
#   이름 꼴 · 범위 · 드라이브 접두와 상관없이(VariablePath.UserPath 에서 'local:' · 'script:' · 'variable:' 같은 접두를 뗀 이름 · 대소문자 무시 - PS 5.1 의
#   UnqualifiedPath 는 비공개 속성이라 읽으면 빈 값: 12-04 첫 실행에서 언급 0 으로 FAIL) 그 변수의 언급을 모두 모아 부모 꼴로 고정합니다 - 다른 연산(-- · 앞 ++ · 복합 대입)이나
#   다른 자리의 읽기 · 쓰기를 더하면 개수나 꼴이 달라져 FAIL
$deathExitCandidateMentions = @($exitFunctionAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.VariableExpressionAst]) -and (($node.VariablePath.UserPath -replace '^[A-Za-z]+:', '') -eq 'deathExitCandidateStreak') }, $true))
$deathExitCandidateMentionKinds = @($deathExitCandidateMentions | ForEach-Object {
    $mentionParent = $_.Parent
    if (($mentionParent -is [System.Management.Automation.Language.AssignmentStatementAst]) -and [object]::ReferenceEquals($mentionParent.Left, $_)) { '대입 왼쪽({0} {1})' -f $mentionParent.Operator, $mentionParent.Right.Extent.Text }
    elseif ($mentionParent -is [System.Management.Automation.Language.UnaryExpressionAst]) { '단항({0})' -f $mentionParent.TokenKind }
    elseif (($mentionParent -is [System.Management.Automation.Language.BinaryExpressionAst]) -and [object]::ReferenceEquals($mentionParent.Left, $_)) { '비교 왼쪽({0} {1})' -f $mentionParent.Operator, $mentionParent.Right.Extent.Text }
    else { '그 밖({0})' -f $mentionParent.GetType().Name }
  } | Sort-Object)
Check-Equal '⑬ 단계 6 후보 연속 언급 전부(이름 꼴 무관 - $ · ${} · local: · 대소문자): 넷 = 후위 ++ 1 · 대입 왼쪽 = 0 둘 · 비교 왼쪽 -ge 2 하나' ($deathExitCandidateMentionKinds -join ' · ') `
  '단항(PostfixPlusPlus) · 대입 왼쪽(Equals 0) · 대입 왼쪽(Equals 0) · 비교 왼쪽(Ige 2)'
# 필드 2연속 if 의 꼴(AST): 판독 try 안 1개 · 절 1 · else 없음 · 본문 두 문장(전송 0 이면 stay · 후보 2 이상이면 지금 줄 + left) · 바로 다음 형제가 던전 안 2연속 if
$deathExitFieldIfShape = $(if ($deathExitFieldIfs.Count -eq 1) {
    $fieldIf = $deathExitFieldIfs[0]
    $fieldIfIndex = [array]::IndexOf($exitTryStatements, $fieldIf)
    $nextSibling = $(if (($fieldIfIndex -ge 0) -and (($fieldIfIndex + 1) -lt $exitTryStatements.Count)) { Get-ExitNodeCode $exitTryStatements[$fieldIfIndex + 1] } else { '' })
    '{0} · {1} · {2} · {3}' -f $fieldIf.Clauses.Count, [bool]$fieldIf.ElseClause, ((@($fieldIf.Clauses[0].Item2.Statements) | ForEach-Object { Get-ExitNodeCode $_ }) -join ' ; '),
      $nextSibling.StartsWith('if ($insideStreak -ge 2) {', [StringComparison]::Ordinal) } else { '(필드 2연속 if {0}개)' -f $deathExitFieldIfs.Count })
Check-Equal '⑬ 단계 6 필드 2연속 if 꼴: 절 1 · else 없음 · 본문 두 문장 · 다음 형제 = 던전 안 2연속 if' $deathExitFieldIfShape `
  ('1 · False · if ($exitClicks -eq 0) { return ''stay'' } ; if ($deathExitCandidateStreak -ge 2) { Write-RunLog "$($script:contentTag) 던전 퇴장 확인 - 필드 (HUD, 던전 목표 없음 2연속)" return ''left'' } · True')
# 사망 퇴장 마감에는 [진단] 미정 줄을 두지 않음(구현 메모 결정 6 · 설계 9절 끝 - 규칙 8): 주석 뺀 본문에 글자 '[진단]' 0 - Write-RunLog 를 따옴표 · 괄호 · -f
#   어느 꼴로 써도 걸림(12-04 검증 지적: 첫 인자 머리만 보던 옛 정규식은 괄호 꼴을 놓침). [진단] 줄을 쓰는 다른 함수 호출은 아래 ⑬ 명령 허용 목록이 막고, 진단 저장 줄은
#   허용 목록의 Write-LifeDiagnostics · Save-AbyssDeathExitDiagnostics 안(본문 밖). 마감 경로를 실제로 돌린 확인은 test_abyss_death_exit D73c ~ e 의 '[진단] 줄' 열
Check-Equal '⑬ 단계 6: 주석 뺀 본문의 글자 [진단] 0 (사망 퇴장 마감 [진단] 미정 줄 없음 - 쓰는 꼴 무관)' ([regex]::Matches($exitBody, [regex]::Escape('[진단]')).Count) 0
# 게이트 안내 줄의 초는 상수 변수(설계 3.8 '선분기 모양 - 초는 변수' · 11-23 사전 리뷰: D2 는 캡처한 값 30 과 비교해 글자 '30초' 를 박아도 통과)
Check-Equal '⑬ 게이트 안내 줄: 초는 ${memberUnknownOverlaySeconds} 변수 1곳 · 글자 숫자 초 0' `
  ('{0} · {1}' -f [regex]::Matches($exitBody, [regex]::Escape('알 수 없는 화면이 ${memberUnknownOverlaySeconds}초 이어져')).Count, [regex]::Matches($exitBody, '알 수 없는 화면이 \d+초').Count) '1 · 0'
$exitCommandNames = ((@($exitFunctionAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { ([string]$_.GetCommandName()).ToLowerInvariant() }) | Sort-Object -Unique) -join ',')
# 명령 허용 목록 = 설계 계약(설계안_v1.6.md 5.1) - 구현 결과에서 역산하지 않습니다. 바꾸려면 리뷰 사유를 적고 설계 문서를 먼저 고칩니다(키를 보낼 수 있는 호출은 정리 1곳)
# 2026-12-04 분류기 C 단계 6: 'Resolve-AbyssLocationSample'(분류 - 순수 · 판독 · 클릭 · 키 · 대기 · 시계 없음)을 더함 - 설계안_v1.6.md 5.1 · 17절을 먼저 고침(구현 메모 결정 10)
# 2026-12-05 퇴장 대기 중 파티 클리어(사망퇴장_파티클리어 설계 v1 2.2): 'Get-GameOcrText'(HUD 없는 회전의 하단 판독 1) · 'Get-AbyssDeathExitClearKind'(순수 판정 래퍼 - 안은 기존 판정 둘,
#   아래 R-NC6 이 본문 고정)를 더함(24 → 26) - 설계안_v1.6.md 5.1 · 18절을 먼저 고침. 클릭 · 키 · 대기 · 시계가 없어 '키를 보낼 수 있는 호출은 정리 1곳' 그대로
Check-Equal '⑬ 명령 허용 목록(설계 계약 - 본문 명령 이름 집합 정확 일치)' $exitCommandNames ((@('Get-GameRegionOcrText', 'Test-AbyssExitPopupText', 'Find-GameTextPoint', 'Get-DeathScreenInfo', 'Test-HomeEndEscHud', 'Test-InDungeonQuest',
    'Focus-Game', 'Click-ScreenPoint', 'Click-GamePoint', 'Test-UserRecentlyActive', 'Wait-UserYieldEnd', 'Test-SafeStopDuringCaptureFail', 'Test-CaptureRecovered',
    'New-AbyssMemberClock', 'Test-AbyssMemberClockExpired', 'Suspend-AbyssMemberClock', 'Resume-AbyssMemberClock', 'Get-Date', 'Write-RunLog', 'Write-LifeDiagnostics',
    'Save-AbyssDeathExitDiagnostics', 'Start-Sleep', 'Clear-EventOverlay', 'Resolve-AbyssLocationSample', 'Get-AbyssDeathExitClearKind', 'Get-GameOcrText') | ForEach-Object { $_.ToLowerInvariant() } | Sort-Object -Unique) -join ',')
# ── ⑬ 퇴장 대기 중 파티 클리어 (2026-12-05 - 설계 .claude\설계\사망퇴장_파티클리어\설계_v1.md 2.1 ~ 2.4 · 6.2, 행동은 tests\test_abyss_death_exit.ps1) ──
#   2026-11-26 09:28 · 17:02: 퇴장 대기 중 파티가 클리어해 클리어 화면 → 3버튼 보상 화면이 됐는데 퇴장 대기가 그 화면을 몰라 90초 throw(코드 1). HUD 없는 회전마다 하단을
#   한 번 더 읽어(3b) 3버튼 보상 = 'reward' · 클리어 문구 엄격 = 'clear' 를 돌려주고, 클리어 감시의 호출부 두 곳이 'left' 와 같은 모양으로 받습니다.
#   이 파일은 $ErrorActionPreference 'Stop' 이라 예외가 나면 남은 행이 FAIL 줄 없이 사라집니다 - 함수 · 노드를 못 찾으면 '(없음)' 꼴 값을 내 행마다 FAIL 줄이 남게 둡니다
# R-NC1 반환 · 호출부 정합: 헬퍼 return 값의 차례와, 그 가운데 'stay' 를 뺀 집합 = 호출부 두 곳의 통과 목록. 통과 if 는 절 1 · else 없음 · 바로 다음 형제가 재판정 줄
#   ('stay' 만 지나감). 반환값을 더하거나 호출부 목록에서 하나를 빼거나 한 곳만 고치면 FAIL
$deathExitReturnValues = @($exitFunctionAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.ReturnStatementAst] }, $true) | Sort-Object { $_.Extent.StartOffset } |
    ForEach-Object { if ($null -ne $_.Pipeline) { (($_.Pipeline.Extent.Text) -replace '\s+', ' ').Trim() } else { '(값 없음)' } })
$deathExitPassValues = @($deathExitReturnValues | Where-Object { $_ -ne "'stay'" } | ForEach-Object { $_.Trim("'") } | Sort-Object -Unique)
$deathExitCallRows = @($workerAstAll.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Invoke-AbyssDeathExit') }, $true) | Sort-Object { $_.Extent.StartOffset } | ForEach-Object {
    $deathExitCall = $_
    $callOwner = $deathExitCall.Parent
    while (($null -ne $callOwner) -and (-not ($callOwner -is [System.Management.Automation.Language.FunctionDefinitionAst]))) { $callOwner = $callOwner.Parent }
    $callStatement = $(if ($deathExitCall.Parent -is [System.Management.Automation.Language.PipelineAst]) { $deathExitCall.Parent.Parent } else { $null })
    $callRow = '{0}: ' -f $(if ($null -ne $callOwner) { $callOwner.Name } else { '(최상위)' })
    if (($callStatement -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($callStatement.Parent -is [System.Management.Automation.Language.StatementBlockAst])) {
      $callSiblings = @($callStatement.Parent.Statements)
      $callIndex = [array]::IndexOf($callSiblings, $callStatement)
      $passIf = $(if (($callIndex -ge 0) -and (($callIndex + 1) -lt $callSiblings.Count) -and ($callSiblings[$callIndex + 1] -is [System.Management.Automation.Language.IfStatementAst])) { $callSiblings[$callIndex + 1] } else { $null })
      $callRow += (Get-ExitNodeCode $callStatement)
      if ($null -ne $passIf) {
        $passValues = @($passIf.Clauses[0].Item1.FindAll({ param($node) $node -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true) | ForEach-Object { [string]$_.Value } | Sort-Object -Unique)
        $passNext = $(if (($callIndex + 2) -lt $callSiblings.Count) { Get-ExitNodeCode $callSiblings[$callIndex + 2] } else { '(없음)' })
        $callRow += (' → if 절 {0} · else {1} · 통과 {2} · 반환 집합과 같음 {3} · 다음 {4}' -f $passIf.Clauses.Count, ($null -ne $passIf.ElseClause), ($passValues -join ','),
          (($passValues -join ',') -ceq ($deathExitPassValues -join ',')), $passNext)
      } else { $callRow += ' → (다음 형제가 if 아님)' }
    } else { $callRow += ('(대입 문장 아님: {0})' -f $(if ($null -ne $callStatement) { $callStatement.GetType().Name } else { '없음' })) }
    $callRow
  })
$deathExitCallExpected = 'Wait-ForDungeonClearScreen: $deathExitOutcome = Invoke-AbyssDeathExit -Game $Game → if 절 1 · else False · 통과 clear,left,reward · 반환 집합과 같음 True · 다음 Write-RunLog "$($script:contentTag) 던전 퇴장 전에 사망 화면이 사라졌습니다 - 상태를 다시 판정합니다"'
Check-Equal '⑬ R-NC1 반환 · 호출부 정합: 헬퍼 반환 차례 reward · clear · stay · left · stay / stay 뺀 집합 = 호출부 두 곳(거점 상한 · 부활 불가 대기 초과)의 통과 목록 · 통과 if 절 1 · else 없음 · 다음 형제 = 재판정 줄' `
  ('반환 {0} | 집합 {1} | 호출 {2}곳 | {3}' -f ($deathExitReturnValues -join ' · '), ($deathExitPassValues -join ','), $deathExitCallRows.Count, ($deathExitCallRows -join ' ¦ ')) `
  ("반환 'reward' · 'clear' · 'stay' · 'left' · 'stay' | 집합 clear,left,reward | 호출 2곳 | " + (@($deathExitCallExpected, $deathExitCallExpected) -join ' ¦ '))
# R-NC2 3b 자리: 판독 try 직계에서 조건이 정확히 '-not $hud' 인 if 1개(함수 전체에서도 1) · 자리 = HUD 판독 가드 + 5(연속 갱신 바로 뒤 - 이 회전의 HUD 없음 표본이 연속을 0 으로 돌린 뒤)
#   · 바로 다음 형제 = 알 수 없음 게이트 if(같은 회전에 정리가 돌지 않음) · 절 1 · else 없음
$deathExitClearIfs = @($exitTryStatements | Where-Object { ($_ -is [System.Management.Automation.Language.IfStatementAst]) -and (((($_.Clauses[0].Item1.Extent.Text) -replace '\s+', ' ').Trim()) -eq '-not $hud') })
$deathExitClearIfsAll = @($exitFunctionAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and (((($node.Clauses[0].Item1.Extent.Text) -replace '\s+', ' ').Trim()) -eq '-not $hud') }, $true))
$deathExitClearIf = $(if ($deathExitClearIfs.Count -eq 1) { $deathExitClearIfs[0] } else { $null })
$deathExitClearIndex = $(if ($null -ne $deathExitClearIf) { [array]::IndexOf($exitTryStatements, $deathExitClearIf) } else { -1 })
Check-Equal '⑬ R-NC2 3b 자리: 판독 try 직계 if(조건 정확히 -not $hud) 1 · 함수 전체 1 · HUD 판독 가드 + 5(연속 갱신 뒤) · 다음 형제 = 알 수 없음 게이트 if · 절 1 · else 없음' `
  ('직계 {0} · 전체 {1} · 가드 +{2} · 다음 형제 게이트 {3} · 절 {4} · else {5}' -f $deathExitClearIfs.Count, $deathExitClearIfsAll.Count,
    $(if (($deathExitClearIndex -ge 0) -and ($hudGuardIndex -ge 0)) { $deathExitClearIndex - $hudGuardIndex } else { '(없음)' }),
    $(if (($deathExitClearIndex -ge 0) -and (($deathExitClearIndex + 1) -lt $exitTryStatements.Count) -and ($null -ne $exitGateOuterIf)) { [object]::ReferenceEquals($exitTryStatements[$deathExitClearIndex + 1], $exitGateOuterIf) } else { '(없음)' }),
    $(if ($null -ne $deathExitClearIf) { $deathExitClearIf.Clauses.Count } else { -1 }), $(if ($null -ne $deathExitClearIf) { $null -ne $deathExitClearIf.ElseClause } else { '(없음)' })) `
  '직계 1 · 전체 1 · 가드 +5 · 다음 형제 게이트 True · 절 1 · else False'
# R-NC3 3b 내용(주석 뺀 글자): 하단 판독 → 회전 가드(팝업 · HUD 판독 가드와 같은 일련번호 꼴) → 순수 판정 → 'reward' · 'clear' 갈래(감지 줄 + return). 명령 · 흐름문 차례와
#   함수 안 회전 가드 글자 수 3 → 4(팝업 제목 · '나가기' 탐색 · HUD 판독 + 3b). 가드를 지우거나 플래그만 보게 하거나 판정을 넓은 식으로 바꾸면 FAIL
$deathExitRewardLog = 'Write-RunLog "$($script:contentTag) 던전 퇴장 대기 중 보상 화면 감지 - 파티가 클리어해 퇴장하지 않고 보상 화면부터 마무리합니다 (문 아이콘 ${iconClicks}회, ''나가기'' ${exitClicks}회)"'
$deathExitClearLog = 'Write-RunLog "$($script:contentTag) 던전 퇴장 대기 중 클리어 화면 감지 - 파티가 클리어해 퇴장하지 않고 클리어 화면부터 마무리합니다 (문 아이콘 ${iconClicks}회, ''나가기'' ${exitClicks}회)"'
$deathExitTurnGuard = 'if ($script:screenCaptureFailing -or $script:captureFailSerial -ne $turnSerial) { continue }'
$deathExitClearContent = '(3b if 없음)'
if ($null -ne $deathExitClearIf) {
  $deathExitClearContent = '{0} | 명령 {1} | 흐름 {2}' -f ((@($deathExitClearIf.Clauses[0].Item2.Statements) | ForEach-Object { Get-ExitNodeCode $_ }) -join ' ; '),
    ((@($deathExitClearIf.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true) | Sort-Object { $_.Extent.StartOffset } | ForEach-Object { [string]$_.GetCommandName() })) -join ','),
    ((@($deathExitClearIf.FindAll({ param($node) ($node -is [System.Management.Automation.Language.ThrowStatementAst]) -or ($node -is [System.Management.Automation.Language.ExitStatementAst]) -or
          ($node -is [System.Management.Automation.Language.ContinueStatementAst]) -or ($node -is [System.Management.Automation.Language.BreakStatementAst]) -or ($node -is [System.Management.Automation.Language.ReturnStatementAst]) }, $true) |
        Sort-Object { $_.Extent.StartOffset } | ForEach-Object { Get-ExitNodeCode $_ })) -join ' ; ')
}
Check-Equal '⑬ R-NC3 3b 내용: 문장 글자(하단 판독 → 회전 가드 → 판정 → reward · clear 갈래) · 명령 · 흐름문 차례 · 함수 안 회전 가드 글자 수 4(팝업 제목 · 나가기 탐색 · HUD 판독 + 3b)' `
  ('{0} | 회전 가드 {1}' -f $deathExitClearContent, [regex]::Matches($exitBody, [regex]::Escape($deathExitTurnGuard)).Count) `
  (('$deathExitBottomText = Get-GameOcrText -Game $Game ; {0} ; $deathExitClearKind = Get-AbyssDeathExitClearKind -Text $deathExitBottomText ; if ($deathExitClearKind -eq ''reward'') {{ {1} return ''reward'' }} ; if ($deathExitClearKind -eq ''clear'') {{ {2} return ''clear'' }}' -f
      $deathExitTurnGuard, $deathExitRewardLog, $deathExitClearLog) + ' | 명령 Get-GameOcrText,Get-AbyssDeathExitClearKind,Write-RunLog,Write-RunLog | 흐름 continue ; return ''reward'' ; return ''clear'' | 회전 가드 4')
# R-NC4 감지 줄 문구: 두 줄이 함수 안에 1번씩 · 3b 의 로그 호출 2 · 그 글에 '실패' · '오류'(심각도) · '[진단]' · '[완료]' · '[경고]' · GUI 꼬리 규칙 K1 지문
#   '클리어 문구(화면을 터치)'(tests\test_log_tail_offset.ps1) 0 - 클리어 감시의 감지 줄과 섞이지 않는 새 문구 · 심각도 일반
$deathExitLogArgs = @()
if ($null -ne $deathExitClearIf) {
  $deathExitLogArgs = @($deathExitClearIf.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Write-RunLog') }, $true) |
      ForEach-Object { if ($_.CommandElements.Count -ge 2) { [string]$_.CommandElements[1].Extent.Text } else { '' } })
}
$deathExitLogJoined = ($deathExitLogArgs -join "`n")
$deathExitForbiddenCounts = @(foreach ($forbiddenWord in @('실패', '오류', '[진단]', '[완료]', '[경고]', '클리어 문구(화면을 터치)')) { [regex]::Matches($deathExitLogJoined, [regex]::Escape($forbiddenWord)).Count })
$deathExitPhraseArgs = @([regex]::Matches($exitBody, [regex]::Escape($deathExitRewardLog)).Count, [regex]::Matches($exitBody, [regex]::Escape($deathExitClearLog)).Count, $deathExitLogArgs.Count) + $deathExitForbiddenCounts
Check-Equal '⑬ R-NC4 감지 줄 문구: 보상 · 클리어 감지 줄 함수 안 각 1 · 3b 로그 호출 2 · 그 글에 실패 · 오류 · [진단] · [완료] · [경고] · K1 지문(클리어 문구(화면을 터치)) 0' `
  ('보상 줄 {0} · 클리어 줄 {1} · 3b 로그 {2} · 실패 {3} · 오류 {4} · [진단] {5} · [완료] {6} · [경고] {7} · K1 지문 {8}' -f $deathExitPhraseArgs) `
  '보상 줄 1 · 클리어 줄 1 · 3b 로그 2 · 실패 0 · 오류 0 · [진단] 0 · [완료] 0 · [경고] 0 · K1 지문 0'
# R-NC5 지역 변수 둘: 언급 전부(이름 꼴 · 범위 접두 · 대소문자 무관)가 3b 안 · 대입은 각 1 - while 앞 초기화 목록(파티원 D 동적 범위)에 넣거나 3b 밖에서 읽으면 FAIL
$deathExitLocalRows = foreach ($localName in @('deathExitBottomText', 'deathExitClearKind')) {
  $localMentions = @($exitFunctionAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.VariableExpressionAst]) -and (($node.VariablePath.UserPath -replace '^[A-Za-z]+:', '') -eq $localName) }, $true))
  $localAssigns = @($exitFunctionAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left -is [System.Management.Automation.Language.VariableExpressionAst]) -and
        (($node.Left.VariablePath.UserPath -replace '^[A-Za-z]+:', '') -eq $localName) }, $true))
  '{0} 언급 {1} · 3b 안 {2} · 대입 {3}' -f $localName, $localMentions.Count, @($localMentions | Where-Object { Test-DeathExitInside -Node $_ -Container $deathExitClearIf }).Count, $localAssigns.Count
}
Check-Equal '⑬ R-NC5 지역 변수: $deathExitBottomText(대입 1 · 판정 인자 1) · $deathExitClearKind(대입 1 · 갈래 조건 2)의 언급이 모두 3b 안 · 대입 각 1' ((@($deathExitLocalRows)) -join ' / ') `
  'deathExitBottomText 언급 2 · 3b 안 2 · 대입 1 / deathExitClearKind 언급 3 · 3b 안 3 · 대입 1'
# R-NC6 분류 래퍼 본문: 위 명령 허용 목록은 래퍼 안을 못 봅니다 - 정의 1 · param([string]$Text) · 문장 넷(종류 → 'reward' → 'prompt' 그리고 단계 strong → 'clear' → 'none') ·
#   명령은 기존 순수 판정 둘뿐. 판독 · 클릭 · 키 · 대기를 넣거나 넓은 식 · weak 를 받거나 차례를 바꾸면 FAIL
$clearKindDefinitions = @($workerAstAll.FindAll({ param($node) ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and ($node.Name -eq 'Get-AbyssDeathExitClearKind') }, $true))
$clearKindShape = '(래퍼 정의 0개)'
if ($clearKindDefinitions.Count -ge 1) {
  $clearKindFunction = $clearKindDefinitions[0]
  $clearKindShape = '{0} · {1} · {2} · 명령 {3}' -f $clearKindDefinitions.Count,
    $(if ($null -ne $clearKindFunction.Body.ParamBlock) { (($clearKindFunction.Body.ParamBlock.Extent.Text) -replace '\s+', ' ').Trim() } else { '(param 없음)' }),
    $(if ($null -ne $clearKindFunction.Body.EndBlock) { (@($clearKindFunction.Body.EndBlock.Statements) | ForEach-Object { Get-ExitNodeCode $_ }) -join ' ; ' } else { '(end 없음)' }),
    ((@($clearKindFunction.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true) | Sort-Object { $_.Extent.StartOffset } | ForEach-Object { [string]$_.GetCommandName() })) -join ',')
}
Check-Equal '⑬ R-NC6 분류 래퍼 Get-AbyssDeathExitClearKind 본문: 정의 1 · param · 문장 넷 · 명령 = 기존 판정 둘(Get-AbyssClearRetouchBottomKind · Get-AbyssClearPromptTextLevel)' $clearKindShape `
  ('1 · param([string]$Text) · $bottomKind = Get-AbyssClearRetouchBottomKind -Text $Text ; if ($bottomKind -eq ''reward'') { return ''reward'' } ; if (($bottomKind -eq ''prompt'') -and ((Get-AbyssClearPromptTextLevel -Text $Text) -eq ''strong'')) { return ''clear'' } ; return ''none'' · 명령 Get-AbyssClearRetouchBottomKind,Get-AbyssClearPromptTextLevel')
# R-NC8 퇴장 헬퍼 머리 주석의 반환 줄(설계 2.4): param 과 첫 문장 사이 주석에 'clear' · 'reward' 반환 줄이 1번 (주석이라 원문 토큰에서 봅니다)
$exitHeaderTokens = $null; $exitHeaderErrors = $null
$exitHeaderRoot = [System.Management.Automation.Language.Parser]::ParseInput($exitSourceText, [ref]$exitHeaderTokens, [ref]$exitHeaderErrors)
$exitHeaderFunction = $exitHeaderRoot.Find({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)
$exitHeaderComments = ''
if (($null -ne $exitHeaderFunction) -and ($null -ne $exitHeaderFunction.Body.ParamBlock) -and ($null -ne $exitHeaderFunction.Body.EndBlock) -and (@($exitHeaderFunction.Body.EndBlock.Statements).Count -gt 0)) {
  $exitHeaderFrom = $exitHeaderFunction.Body.ParamBlock.Extent.EndOffset
  $exitHeaderTo = @($exitHeaderFunction.Body.EndBlock.Statements)[0].Extent.StartOffset
  $exitHeaderComments = (@($exitHeaderTokens | Where-Object { ($_.Kind -eq [System.Management.Automation.Language.TokenKind]::Comment) -and ($_.Extent.StartOffset -ge $exitHeaderFrom) -and ($_.Extent.EndOffset -le $exitHeaderTo) } |
      ForEach-Object { $_.Text })) -join "`n"
}
$exitReturnCommentLine = "'clear' · 'reward' = 퇴장 대기 중 파티 클리어 - HUD 없는 회전의 하단이 클리어 문구 엄격 · 3버튼 보상('나가기' 전송 전후 모두 - 3b 갈래, 사망퇴장_파티클리어 설계 v1)."
Check-Equal '⑬ R-NC8 퇴장 헬퍼 머리 주석(param ~ 첫 문장 사이)에 clear · reward 반환 줄 1번 (설계 2.4 글자 그대로)' `
  ('머리 주석 {0} · 반환 줄 {1}' -f ($exitHeaderComments.Length -gt 0), [regex]::Matches($exitHeaderComments, [regex]::Escape($exitReturnCommentLine)).Count) '머리 주석 True · 반환 줄 1'
$exitDiagBody = try { Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Save-AbyssDeathExitDiagnostics'))) } catch { '' }
$exitDiagAst = [System.Management.Automation.Language.Parser]::ParseInput($exitDiagBody, [ref]$null, [ref]$null)
# 캡처 계층 호출에 탐침(Test-CaptureRecovered)도 셉니다 (2026-12-08 형제 시험 점검 검토 - 탐침은 공용 캡처를 거쳐 플래그를 풀거나 일련번호를 올림)
Check-Equal '⑬ 전용 진단 함수: deathexit_ 이름 · deathexit_*.png 보관 · keepScreenshots · error_ 글자 0 · 캡처 계층 호출 0 · try 의 catch 1 · [진단] 줄 · 실패 줄' `
  ('{0} · {1} · {2} · {3} · {4} · {5} · {6} · {7}' -f $exitDiagBody.Contains('"deathexit_$diagStamp.png"'), $exitDiagBody.Contains("-Filter 'deathexit_*.png'"), $exitDiagBody.Contains("'keepScreenshots'"),
    [regex]::Matches($exitDiagBody, 'error_').Count, [regex]::Matches($exitDiagBody, 'Get-GameRegionCapture|Register-Capture|Test-CaptureRecovered').Count,
    ((@($exitDiagAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.TryStatementAst] }, $true) | ForEach-Object { $_.CatchClauses.Count }) | Measure-Object -Sum).Sum),
    $exitDiagBody.Contains('"[진단] $Context - 화면 캡처 저장: $diagShot"'), $exitDiagBody.Contains('[진단] 던전 퇴장 진단 저장 실패')) 'True · True · True · 0 · 0 · 1 · True · True'
Check-Equal '⑬ 호출부 · 상수: 전용 진단 호출은 [void] 로 감쌈 1 · 알 수 없음 상수 머리 주석에 사망 퇴장 기재' `
  ('{0} · {1}' -f [regex]::Matches($exitBody, "\[void\]\(Save-AbyssDeathExitDiagnostics -Game \`$Game -Context '던전 퇴장 이벤트 정리 전'\)").Count, $workerSource.Contains("사망 퇴장 대기(Invoke-AbyssDeathExit)의 '나가기' 뒤 알 수 없음")) '1 · True'   # 주석이라 원문($workerSource)에서 봅니다
Check-Equal '⑩ 팝업 제목 판정: 실측 제목' (Test-AbyssExitPopupText -Text '던전에서 퇴장하시겠습니까?') $true
Check-Equal '⑩ 팝업 제목 판정: 공백 제거·조각' (Test-AbyssExitPopupText -Text '던전에서 퇴장 하시겠') $true
Check-Equal '⑩ 팝업 제목 판정: 음성 - 빈 문자열/사망 안내/보상 나가기/전멸 재도전 문구' ((@('', '행동불능 부활 제한 구역입니다', '나가기 다시 하기', '마지막 캠프파이어에서부터 재도전하시겠습니까?') | ForEach-Object { Test-AbyssExitPopupText -Text $_ }) -join ',') 'False,False,False,False'
Check-Equal '⑩ 팝업 제목 판정: 실기 2 오프라인 재현 판독(제목+본문) 3장·수동 캡처 1장' ((@('던전에서퇴장하ÅI겠습LI)가?완료하지못한도전이있습니다.', '던전에서퇴장하kl겠습LI)가?완료하天l못한도전이있습니다.', '완료하지못한도전이있습니다.', '-00') | ForEach-Object { Test-AbyssExitPopupText -Text $_ }) -join ',') 'True,True,True,False'
Check-Equal '⑩ 팝업 제목 영역 기본값은 제목+본문을 덮는 (400,440,470,110) (실기 2: (420,465,430,55)는 실제 팝업에서 -00)' ($workerCode -match "\`$rgAbyssExitPopupTitle   = @\(Get-ConfigValue \`$config @\('ocrRegions', 'abyssExitPopupTitle'\) @\(400, 440, 470, 110\)\)") $true
Check-Equal '⑩ 좌표·영역 config 키 (실측 1229,62 / 팝업 제목·버튼 줄)' ($workerCode -match "\`$ptAbyssDeathExit  = @\(Get-ConfigValue \`$config @\('clickPoints', 'abyssDeathExit'\) @\(1229, 62\)\)") $true
Check-Equal '⑨ 팝업 훅: 가루 부활 pending 에서만 표시 헬퍼(PowderPopupSeen - 2026-11-26)' ($clearCode -match "if \(\`$reviveState\.Pending -and \`$reviveState\.PendingKind -eq '가루 부활'\) \{\s*\r?\n\s*Register-RevivePurchasePopup -State \`$reviveState") $true
Check-Equal '⑨ 팝업 검사는 사망 에피소드 중 매 폴 (짝수 폴 게이트에 Episode 병기)' ($clearCode -match 'if \(\(\(\$pollCounter % 2\) -eq 0 -or \$reviveState\.Episode\) -and -not \$script:screenCaptureFailing\) \{') $true
# ⑭ 배선 (2026-11-26 - 팝업은 표시만 · 판정 뒤 안내 · 팝업에 막힌 pending 은 마감을 미루지 않음)
$popupFn = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Register-RevivePurchasePopup')))
Check-Equal '⑭ 팝업 등록 함수는 표시만 세움 - 대입 1개(PowderPopupSeen = $true) · StatueMode · Pending · PendingNotBefore 대입 0' ('{0}/{1}' -f ([regex]::Matches($popupFn, '\$State\.\w+\s*=').Count), ([regex]::Matches($popupFn, '\$State\.PowderPopupSeen = \$true').Count)) '1/1'
# 2026-11-27 사후 리뷰 뒤 내부 검토: 위 행은 글자 수만 세어 `($State.PowderPopupSeen = $true)` 를 못 봤습니다 - 괄호 친 대입은 값을 내보내, 훅을 지난 클리어 대기의 반환값에 True 가 섞입니다
$popupFnAst = $workerAstAll.Find({ param($n) ($n -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and $n.Name -eq 'Register-RevivePurchasePopup' }, $true)
$popupFnStmts = @(); if ($null -ne $popupFnAst) { $popupFnStmts = @($popupFnAst.Body.EndBlock.Statements) }
Check-Equal '⑭ 팝업 등록 함수 본문(AST)은 대입문 하나 · 호출해도 내보내는 값 0 (값을 내보내면 클리어 대기의 반환값이 오염)' ('{0}|{1}|{2}' -f ((@($popupFnStmts | ForEach-Object { $_.GetType().Name -replace 'Ast$', '' })) -join ','), ((@($popupFnStmts | ForEach-Object { $_.Extent.Text -replace '\s+', ' ' })) -join ' ; '), @(Register-RevivePurchasePopup -State (New-ReviveState)).Count) 'AssignmentStatement|$State.PowderPopupSeen = $true|0'
Check-Equal '⑭ 판정 앞 기준값 → 거점 필요 합침 → 판정 호출 차례 (그 사이 StatueMode 를 바꾸는 문 없음)' ($clearCode -match '\$statueModeBefore = \[bool\]\$reviveState\.StatueMode\s*\r?\n\s*\$checkpointNeeded = \[bool\]\(\$checkpointNeeded -or \$reviveState\.CheckpointSeen\)\s*\r?\n\s*\$reviveAction = Resolve-ReviveSample -State \$reviveState') $true
Check-Equal '⑭ 가루 부족 확정 안내는 판정 호출 바로 뒤 · confirmed 갈래 앞 (전환이 처음 선 표본에서 1줄 · 결과를 단정하지 않는 문구)' ($clearCode -match '(?s)-BlockedWaitSeconds \$reviveBlockedWaitSeconds\s*\r?\n\s*if \(\(-not \$statueModeBefore\) -and \$reviveState\.StatueMode\) \{\s*\r?\n\s*Write-RunLog "\$\(\$script:contentTag\) 부활 직후 구매 팝업을 닫아도 사망 화면 그대로 - 가루 부족으로 판단"\s*\r?\n\s*\}\s*\r?\n\s*if \(\$reviveAction -eq ''confirmed''\) \{') $true
$hookRegion = [regex]::Match($clearCode, "(?s)if \(\`$reviveState\.Pending -and \`$reviveState\.PendingKind -eq '가루 부활'\) \{.*?\} elseif \(\`$script:lastClickPerformed\) \{").Value
Check-Equal '⑭ 팝업 훅(가루 부활 pending)의 로그 3갈래에 전환 말이 없음 - 전환은 판정 뒤 안내가 말함' ('{0}/{1}/{2}' -f ($hookRegion.Length -gt 0), ([regex]::Matches($hookRegion, '부활 직후 구매 팝업 - ').Count), ($hookRegion -match '전환')) 'True/3/False'
# 2026-11-27 사후 리뷰 P3: 위 두 행은 확정 안내가 제자리에 '있는지' 와 훅의 세 문구만 봤습니다 - 같은 안내를 팝업을 본 순간(확정 전)에 한 번 더 내도 통과했음.
#   확정 안내 문구는 워커 전체에서 그 한 곳뿐이고, 훅 안의 로그 호출은 세 갈래의 세 줄뿐(다른 말로 미리 안내하는 꼴도 FAIL)
$powderNotice = '가루 부족으로 판단'
Check-Equal '⑭ 가루 부족 확정 안내 문구: 워커 전체(주석 뺀 사본) 1곳 · 클리어 대기 1곳 · 팝업 훅 0곳' ('{0}/{1}/{2}/{3}' -f ([regex]::Matches($workerCode, [regex]::Escape($powderNotice)).Count), ([regex]::Matches($clearCode, [regex]::Escape($powderNotice)).Count), ($hookRegion.Length -gt 0), ([regex]::Matches($hookRegion, [regex]::Escape($powderNotice)).Count)) '1/1/True/0'
Check-Equal '⑭ 팝업 훅(가루 부활 pending) 안 로그 호출은 3개뿐 (갈래마다 1줄 - 훅에 안내를 더하면 FAIL)' ('{0}/{1}' -f ($hookRegion.Length -gt 0), ([regex]::Matches($hookRegion, '\bWrite-RunLog\b').Count)) 'True/3'
# 마감 블록 사슬(AST): 앞 세 절의 조건 글자를 통째로 고정 - 물러섬 뒤에 분기를 끼우거나 pending 을 읽는 절을 더하면 FAIL (D4 를 글자 창이 아니라 구조로 지킴)
$clearAst = [System.Management.Automation.Language.Parser]::ParseInput($clearBody, [ref]$null, [ref]$null)
$deadlineIf = $clearAst.Find({ param($n) $n -is [System.Management.Automation.Language.IfStatementAst] -and $n.Clauses[0].Item1.Extent.Text -eq '(Get-Date) -ge $deadline' }, $true)
$deadlineChain = $(if ($null -ne $deadlineIf) { @($deadlineIf.Clauses[0].Item2.Statements)[0] } else { $null })
$deadlineConds = @($(if ($deadlineChain -is [System.Management.Automation.Language.IfStatementAst]) { $deadlineChain.Clauses | ForEach-Object { $_.Item1.Extent.Text -replace '\s+', ' ' } }))
Check-Equal '⑭ 마감 사슬 앞 세 절: 캡처 실패 → 팝업에 막히지 않은 부활 대기 물러섬 → 일련번호 동결 (사이에 분기를 끼우면 FAIL)' (($deadlineConds | Select-Object -First 3) -join ' || ') '$script:screenCaptureFailing || $reviveEnabled -and (($reviveState.Pending -and -not $reviveState.PowderPopupSeen) -or (Test-DeathScreenValid -Game $Game)) || $script:screenCaptureFailing -or ($script:captureFailSerial -ne $deadlineSerial)'
Check-Equal '⑭ 마감 사슬에서 pending · 표시를 읽는 절은 물러섬 하나뿐 (뒤쪽에 pending 물러섬을 더하면 FAIL)' (@($deadlineConds | Where-Object { $_ -match 'reviveState\.(Pending|PowderPopupSeen)' }).Count) 1
$deferClause = $(if (($deadlineChain -is [System.Management.Automation.Language.IfStatementAst]) -and $deadlineChain.Clauses.Count -ge 2) { $deadlineChain.Clauses[1].Item2 } else { $null })
$deferThrow = $(if ($null -ne $deferClause) { $deferClause.Find({ param($n) ($n -is [System.Management.Automation.Language.ThrowStatementAst]) -or ($n -is [System.Management.Automation.Language.ExitStatementAst]) -or
    ($n -is [System.Management.Automation.Language.ContinueStatementAst]) -or ($n -is [System.Management.Automation.Language.BreakStatementAst]) -or ($n -is [System.Management.Automation.Language.ReturnStatementAst]) }, $true) } else { $null })
Check-Equal '⑭ 물러섬 절 본문(AST): 잡힘 · throw · exit · continue · break · return 없음 · 마감 대입 없음 (본문 끝 continue 는 상태 머신을 영영 건너뜀 - 검토 11-26 tests-2)' ('{0}/{1}/{2}' -f ($null -ne $deferClause), ($null -ne $deferThrow), ($null -ne $deferClause -and ((Remove-SourceComments -Text $deferClause.Extent.Text) -match '\$deadline\s*='))) 'True/False/False'
# 2026-11-27 사후 리뷰 P2: 위 행의 '마감 대입 없음' 은 글자식(`$deadline =`)이라 복합 대입(`$deadline += …`)과 Set-Variable 을 못 봤습니다 - 물러섬 본문의 대입문 · 명령 · 증감을
#   AST 로 통째 고정합니다(대입은 안내 플래그 하나 · 명령은 안내 로그 하나). 마감 사슬 전체의 대입문도 넷으로 고정(2026-12-27 전까지 셋) - 다른 절에서 마감 · 연장 한도를 옮기는 꼴까지
$deferAssigns = @(); $deferCommands = @(); $deferIncDec = @()
if ($null -ne $deferClause) {
  $deferAssigns = @($deferClause.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true))
  $deferCommands = @($deferClause.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true))
  $deferIncDec = @($deferClause.FindAll({ param($n) ($n -is [System.Management.Automation.Language.UnaryExpressionAst]) -and ("$($n.TokenKind)" -match 'PlusPlus|MinusMinus') }, $true))
}
Check-Equal '⑭ 물러섬 절 본문(AST): 대입문은 안내 플래그 하나뿐 - 마감 · 연장 한도 · 상태를 어떤 연산자(= · += · -=)로든 바꾸면 FAIL' ('{0}|{1}' -f $deferAssigns.Count, ((@($deferAssigns | ForEach-Object { $_.Extent.Text -replace '\s+', ' ' })) -join ' ; ')) '1|$deadlineDeathLogged = $true'
Check-Equal '⑭ 물러섬 절 본문(AST): 명령은 안내 로그 하나뿐 · 증감(++ · --) 0 - Set-Variable 같은 명령으로 마감을 바꾸면 FAIL' ('{0}|{1}|{2}' -f $deferCommands.Count, ((@($deferCommands | ForEach-Object { "$($_.GetCommandName())" })) -join ','), $deferIncDec.Count) '1|Write-RunLog|0'
# 본문의 문장 꼴도 고정합니다 - 대입 · 명령이 없는 문장(빈 반복문 등)을 끼워 이 회전을 붙잡는 꼴까지: 문장 1개 = '안내를 아직 안 남겼으면' if(절 1 · else 없음) · 그 안에 로그와 플래그 두 문장
$deferTop = @(); if ($null -ne $deferClause) { $deferTop = @($deferClause.Statements) }
$deferInnerIf = $(if (($deferTop.Count -eq 1) -and ($deferTop[0] -is [System.Management.Automation.Language.IfStatementAst])) { $deferTop[0] } else { $null })
$deferLoops = @(); if ($null -ne $deferClause) { $deferLoops = @($deferClause.FindAll({ param($n) $n -is [System.Management.Automation.Language.LoopStatementAst] }, $true)) }
Check-Equal '⑭ 물러섬 절 본문 꼴(AST): 문장 1개(if · 절 1 · else 없음 · 조건 -not $deadlineDeathLogged) · 그 안 문장 2개 · 반복문 0' ('{0}/{1}/{2}/{3}/{4}/{5}' -f $deferTop.Count, ($null -ne $deferInnerIf),
    $(if ($null -ne $deferInnerIf) { $deferInnerIf.Clauses.Count } else { -1 }), $(if ($null -ne $deferInnerIf) { ($null -eq $deferInnerIf.ElseClause) } else { '' }),
    $(if ($null -ne $deferInnerIf) { '{0}|{1}' -f ($deferInnerIf.Clauses[0].Item1.Extent.Text -replace '\s+', ' '), @($deferInnerIf.Clauses[0].Item2.Statements).Count } else { '' }), $deferLoops.Count) '1/True/1/True/-not $deadlineDeathLogged|2/0'
$chainAssigns = @(); if ($deadlineChain -is [System.Management.Automation.Language.IfStatementAst]) { $chainAssigns = @($deadlineChain.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true)) }
Check-Equal '⑭ 마감 사슬 전체(AST)의 대입문은 넷뿐: 안내 플래그 둘 + 전투 연장의 60초와 그 기준값(되돌린 뒤 지난 기다림을 또 더하지 않게 - 2026-12-27) (다른 절에서 마감 · 연장 한도를 바꾸면 FAIL - 바꾸면 이 행과 설계를 함께)' ((@($chainAssigns | ForEach-Object { $_.Extent.Text -replace '\s+', ' ' })) -join ' ; ') '$deadlineDeathLogged = $true ; $extendLogged = $true ; $deadline = (Get-Date).AddSeconds(60) ; $deadlineYieldMs = [double]$script:userYieldTotalMs'
# 2026-11-27 사후 리뷰 뒤 내부 검토: 뒤쪽 아홉 절의 조건은 글자식이 앞머리만 봐서, 전투 연장 절 꼬리에 `-or (Test-CombatStillRunning …)` 을 붙여 절대 한도를 없애는 꼴을 못 봤습니다
#   (-and · -or 는 같은 우선순위 · 왼쪽 결합이라 '한도 안 ∧ 전투 중 ∨ 전투 중' = '전투 중'). 4 ~ 12절 조건을 글자째, 사슬의 명령 목록도 통째 고정합니다
$freezeCond = '$script:screenCaptureFailing -or ($script:captureFailSerial -ne $deadlineSerial)'
$tailCondsExpected = @(
  '(Get-Date) -lt $extendLimit -and (Test-CombatStillRunning -Game $Game)', $freezeCond,
  '(Test-DungeonClearPrompt -Game $Game) -or ($FindResultButton -and ((& $FindResultButton) -or (Test-LootRevealScreen -Game $Game)) -and -not (Test-HomeEndEscHud -Game $Game)) -or ((-not $DungeonMode) -and (Test-ExitButton -Game $Game) -and -not (Test-HomeEndEscHud -Game $Game))', $freezeCond,
  '$MemberMode -and (Test-AbyssMemberClearWaitProbe -Game $Game -BottomText $script:lastClearPromptText)', $freezeCond,
  'Close-QuestRewardScreen -Game $Game -LogPrefix "$($script:contentTag) "', $freezeCond,
  '$ambiguousOverlaySeen -or $clearFieldProof.Confirmed')   # 2026-11-28 분류기 C 호출부 단계 1 - 래치 → 필드 증명의 Confirmed
Check-Equal '⑭ 마감 사슬 뒤 아홉 절(4 ~ 12)의 조건도 글자째 고정 - 연장 한도 · 탐침 · 동결 절에 조건을 덧붙이면 FAIL (바꾸면 이 행과 설계를 함께)' (($deadlineConds | Select-Object -Skip 3) -join ' || ') ($tailCondsExpected -join ' || ')
$chainCommands = @(); if ($deadlineChain -is [System.Management.Automation.Language.IfStatementAst]) { $chainCommands = @($deadlineChain.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { "$($_.GetCommandName())" }) }
Check-Equal '⑭ 마감 사슬 전체(AST · 조건 · 본문)의 명령 목록 고정 (빈 이름은 & $FindResultButton) - 사슬 안에서 명령으로 마감 · 연장 한도 · 상태를 바꾸면 FAIL' ($chainCommands -join ',') 'Test-DeathScreenValid,Write-RunLog,Get-Date,Test-CombatStillRunning,Write-RunLog,Get-Date,Test-DungeonClearPrompt,,Test-LootRevealScreen,Test-HomeEndEscHud,Test-ExitButton,Test-HomeEndEscHud,Test-AbyssMemberClearWaitProbe,Close-QuestRewardScreen,Write-LifeDiagnostics,Write-RunLog,Write-RunLog,Write-AbyssClearFieldMetrics,Write-AbyssClearFieldMetrics'
$deferInvokes = @(); if ($null -ne $deferClause) { $deferInvokes = @($deferClause.FindAll({ param($n) $n -is [System.Management.Automation.Language.InvokeMemberExpressionAst] }, $true)) }
Check-Equal '⑭ 물러섬 절 본문(AST): 메서드 호출 식 0 (문자열 안 $() 포함 - 대입도 명령도 아닌 꼴로 상태를 바꾸면 FAIL)' $deferInvokes.Count 0
# 2026-11-26 검토 tests-3(P2): 앞 세 절만으로는 else · 뒤쪽 절 · 탐침 본문에서 pending 을 읽어 D4 가 없앤 무한 물러섬을 되살리는 꼴을 못 잡음 - 사슬 전체를 구조로 고정
$deadlineOuterOk = ($null -ne $deadlineIf) -and ($deadlineIf.Clauses.Count -eq 1) -and ($null -eq $deadlineIf.ElseClause) -and (@($deadlineIf.Clauses[0].Item2.Statements).Count -eq 1)
Check-Equal '⑭ 마감 블록 바깥 if: 절 1개 · else 없음 · 본문 문장 1개(사슬) - 사슬 뒤에 문장을 더하면 FAIL' $deadlineOuterOk $true
$chainElseStmts = @(); if (($deadlineChain -is [System.Management.Automation.Language.IfStatementAst]) -and ($null -ne $deadlineChain.ElseClause)) { $chainElseStmts = @($deadlineChain.ElseClause.Statements) }
# 2026-11-28 분류기 C 호출부 단계 1(설계 v1.2 3절): else 의 throw 앞에 어비스일 때만 계측 줄 한 문장(판정에 쓰지 않음 - 던전과 함께 쓰는 출구라 어비스 조건 안)
$chainElseOk = ($chainElseStmts.Count -eq 2) -and ($chainElseStmts[1] -is [System.Management.Automation.Language.ThrowStatementAst]) -and ($chainElseStmts[0] -is [System.Management.Automation.Language.IfStatementAst]) -and
  ($chainElseStmts[0].Clauses.Count -eq 1) -and ($null -eq $chainElseStmts[0].ElseClause) -and ($chainElseStmts[0].Clauses[0].Item1.Extent.Text -eq '-not $DungeonMode') -and
  (((@($chainElseStmts[0].Clauses[0].Item2.Statements) | ForEach-Object { $_.Extent.Text }) -join ' ; ') -eq 'Write-AbyssClearFieldMetrics -Metrics $clearFieldMetrics')
Check-Equal '⑭ 마감 사슬: 절 12개 + else 본문은 (어비스면 계측 줄 한 문장) + 조건 없는 throw (바꾸면 이 행과 설계를 함께)' ('{0}/{1}/{2}' -f $deadlineConds.Count, $chainElseStmts.Count, $chainElseOk) '12/2/True'
# 2026-11-27 사후 리뷰 확인 라운드 P2: 물러섬 절 밖의 절 본문에 흐름문 · 문장을 끼우는 꼴(동결 절에 throw · continue · 빈 반복문 - 조건 · 명령 · 대입 목록은 그대로)을 못 봤습니다.
#   캡처 실패 동결 절에 throw 가 들어가면 규칙 15 의 동결 대신 워커가 끝납니다 → 사슬 전체의 흐름문은 12절의 exit 와 else 의 throw 둘뿐 · 반복문 0 · 절마다 본문 문장 꼴 고정(동결 · 탐침 절은 빈 본문)
$chainFlow = @(); $chainLoops = @(); $chainBodyKinds = @()
if ($deadlineChain -is [System.Management.Automation.Language.IfStatementAst]) {
  $chainFlow = @($deadlineChain.FindAll({ param($n) ($n -is [System.Management.Automation.Language.ThrowStatementAst]) -or ($n -is [System.Management.Automation.Language.ExitStatementAst]) -or
      ($n -is [System.Management.Automation.Language.ContinueStatementAst]) -or ($n -is [System.Management.Automation.Language.BreakStatementAst]) -or ($n -is [System.Management.Automation.Language.ReturnStatementAst]) }, $true) | ForEach-Object { $_.GetType().Name -replace 'StatementAst$', '' })
  $chainLoops = @($deadlineChain.FindAll({ param($n) $n -is [System.Management.Automation.Language.LoopStatementAst] }, $true))
  $chainBodyKinds = @($deadlineChain.Clauses | ForEach-Object { '[' + ((@($_.Item2.Statements) | ForEach-Object { $_.GetType().Name -replace 'Ast$', '' }) -join ',') + ']' })
}
Check-Equal '⑭ 마감 사슬 전체(AST)의 흐름문은 12절의 exit 와 else 의 throw 둘뿐 · 반복문 0 (동결 · 탐침 절에 throw · continue · return · 반복문을 끼우면 FAIL)' ('{0}/{1}' -f ($chainFlow -join ','), $chainLoops.Count) 'Exit,Throw/0'
Check-Equal '⑭ 마감 사슬 절마다 본문 문장 꼴 고정: 동결 · 탐침 절(1 · 3 · 5 ~ 11)은 빈 본문 · 물러섬 1문장 · 전투 연장 3문장(안내 · 60초 · 기준값) · 불명 종료 4문장(진단 · 문구 · 계측 줄 · exit - 계측 줄은 2026-11-28 분류기 C 호출부 단계 1)' ($chainBodyKinds -join ' ') '[] [IfStatement] [] [IfStatement,AssignmentStatement,AssignmentStatement] [] [] [] [] [] [] [] [Pipeline,IfStatement,Pipeline,ExitStatement]'
$chainReviveRefs = @(); if ($deadlineChain -is [System.Management.Automation.Language.IfStatementAst]) { $chainReviveRefs = @($deadlineChain.FindAll({ param($n) ($n -is [System.Management.Automation.Language.VariableExpressionAst]) -and (($n.VariablePath.UserPath -replace '^.*:', '') -eq 'reviveState') }, $true)) }
$deferCond = $(if (($deadlineChain -is [System.Management.Automation.Language.IfStatementAst]) -and $deadlineChain.Clauses.Count -ge 2) { $deadlineChain.Clauses[1].Item1 } else { $null })
$refsInDeferCond = @($chainReviveRefs | Where-Object { ($null -ne $deferCond) -and ($_.Extent.StartOffset -ge $deferCond.Extent.StartOffset) -and ($_.Extent.EndOffset -le $deferCond.Extent.EndOffset) })
Check-Equal '⑭ 마감 사슬 전체(조건 · 본문 · else)에서 $reviveState 를 읽는 자리는 물러섬 조건 안 2곳뿐 (스코프 한정자를 뗀 이름으로 셈 - else · 연장 절 · 다른 본문 · $local: 꼴로 읽으면 FAIL)' ('{0}/{1}' -f $chainReviveRefs.Count, $refsInDeferCond.Count) '2/2'
$validFnAst = [System.Management.Automation.Language.Parser]::ParseInput([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Test-DeathScreenValid')), [ref]$null, [ref]$null).Find({ param($n) ($n -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and $n.Name -eq 'Test-DeathScreenValid' }, $true)
$validStmts = @(); $validReviveRefs = @()
if ($null -ne $validFnAst) {
  $validStmts = @($validFnAst.Body.EndBlock.Statements)
  $validReviveRefs = @($validFnAst.FindAll({ param($n) ($n -is [System.Management.Automation.Language.VariableExpressionAst]) -and (($n.VariablePath.UserPath -replace '^.*:', '') -eq 'reviveState') }, $true))
}
Check-Equal '⑭ Test-DeathScreenValid: 본문 문장 4개 · 첫 문장이 일련번호 기록 · $reviveState 읽기 0 (동적 스코프로 호출자 상태를 읽어 물러섬을 이어 가면 FAIL)' ('{0}/{1}/{2}' -f $validStmts.Count, $(if ($validStmts.Count -gt 0) { $validStmts[0].Extent.Text } else { '' }), $validReviveRefs.Count) '4/$serial = $script:captureFailSerial/0'
# 2026-11-27 사후 리뷰 뒤 내부 검토: 위 행은 문장 수와 변수 식만 봐서, return 꼬리에 `-or [bool](Get-Variable -Name reviveState -ValueOnly).Pending` 을 붙이는 꼴(이름이 글자 인자라 변수 식이 아님)을
#   못 봤습니다 - 팝업에 막힌 pending 이 이 함수를 거쳐 다시 마감을 미룹니다. 본문 네 문장을 글자째 고정하고 변수 명령(Get-/Set-Variable 류 · Invoke-Expression)도 0 으로
$variableCmdlets = @('Get-Variable', 'Set-Variable', 'New-Variable', 'Remove-Variable', 'Clear-Variable', 'gv', 'sv', 'nv', 'rv', 'clv', 'set', 'Invoke-Expression', 'iex')
$validVarCmds = @(); if ($null -ne $validFnAst) { $validVarCmds = @($validFnAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true) | Where-Object { $variableCmdlets -contains "$($_.GetCommandName())" }) }
Check-Equal '⑭ Test-DeathScreenValid 본문 네 문장을 글자째 고정 (return 꼬리에 조건을 덧붙여 호출자 상태 · 팝업을 읽으면 FAIL) · 변수 명령 0' ('{0}|{1}' -f ((@($validStmts | ForEach-Object { $_.Extent.Text -replace '\s+', ' ' })) -join ' ; '), $validVarCmds.Count) '$serial = $script:captureFailSerial ; $info = Get-DeathScreenInfo -Game $Game ; if ($script:screenCaptureFailing -or ($script:captureFailSerial -ne $serial)) { return $false } ; return [bool]($info.Dead -or $info.Wiped)|0'
# 검토 11-26 tests-1 · tests-4: 팝업 훅(가루 부활 pending)은 표시 헬퍼 호출과 로그뿐 - 상태 · 마감 · 연장 한도 대입이 끼면 FAIL, 표시 헬퍼 호출은 이 훅 한 곳뿐
Check-Equal '⑭ 팝업 훅(가루 부활 pending) 안 대입문 0 (주석 뺀 사본 - 정착 창 시각을 보고 옛 규칙으로 돌아가거나 연장 한도를 미는 꼴을 잡음)' ('{0}/{1}' -f ($hookRegion.Length -gt 0), ([regex]::Matches($hookRegion, '\$[\w:]+(?:\.\w+)*\s*[+\-]?=(?!=)').Count)) 'True/0'
Check-Equal '⑭ 클리어 대기에서 표시 헬퍼(Register-RevivePurchasePopup) 호출은 1곳뿐 (일반 갈래가 표시를 세우면 FAIL)' ([regex]::Matches($clearCode, 'Register-RevivePurchasePopup\b').Count) 1
# ── 2026-11-27 사후 리뷰 뒤 내부 검토: 클리어 대기 함수 전체와 팝업 블록을 구조(AST)로 고정 ──
#   위 행들은 고정된 줄 '사이' 와 '안' 만 봐서, 사슬 · 훅 · 등록 함수 밖 자리에 끼운 쓰기를 못 봤습니다 - (가) 마감 블록 바로 뒤에서 팝업에 막힌 pending 이면 회전마다 마감을 60초 뒤로
#   (나) 판정 호출 앞에서 호출부가 표시를 보고 StatueMode 를 직접 세움(옛 규칙이 자리만 옮겨 복귀 · 확정 안내도 없음) (다) 팝업 블록 앞에서 PendingKind 를 덮어 훅 게이트를 넓힘
#   (라) 훅 안 `$TimeoutSeconds *= 2` · 팝업이 사라질 때까지 도는 반복문 · 로그 문자열 안 $(if …) 로 창이 지난 시각에만 가루 부족을 말함. 호출부는 어느 행도 실행하지 않으므로 쓰기 목록을 통째로 고정합니다
function Get-AstVariableNames {
  # AST 조각 안의 변수 이름들 - 스코프 한정자($script: · $local: 등)를 뗀 이름으로 (한정자를 붙여 이름 비교를 피하는 꼴까지 세려고)
  param($Ast)
  if ($null -eq $Ast) { return @() }
  return @($Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.VariableExpressionAst] }, $true) | ForEach-Object { $_.VariablePath.UserPath -replace '^.*:', '' })
}
$clearAssigns = @($clearAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true))
$timeNames = @('deadline', 'extendLimit', 'TimeoutSeconds')
$timeWrites = @($clearAssigns | Where-Object { $leftNames = @(Get-AstVariableNames -Ast $_.Left); @($leftNames | Where-Object { $timeNames -contains $_ }).Count -gt 0 } | ForEach-Object { $_.Extent.Text -replace '\s+', ' ' })
Check-Equal '⑭ 클리어 대기 전체(AST)에서 마감 · 연장 한도 · 제한 시간을 쓰는 대입문은 여덟뿐: 선언 둘 · 캡처 실패 차분 · 기다린 시간 둘 · 전투 연장 60초 · 성공 확인 · 캡처 동결 (연산자 · 한정자 무관 - 다른 자리에서 옮기면 FAIL)' ($timeWrites -join ' ; ') '$deadline = (Get-Date).AddSeconds($TimeoutSeconds) ; $extendLimit = (Get-Date).AddSeconds([Math]::Max($TimeoutSeconds * 3, 1800)) ; $extendLimit = $extendLimit.AddMilliseconds($captureFailDelta) ; $deadline = $deadline.AddMilliseconds($yieldTotalNow - $deadlineYieldMs) ; $extendLimit = $extendLimit.AddMilliseconds($yieldTotalNow - $extendYieldMs) ; $deadline = (Get-Date).AddSeconds(60) ; $deadline = (Get-Date).AddSeconds($TimeoutSeconds) ; $deadline = (Get-Date).AddSeconds($TimeoutSeconds)'
# 2026-11-27 사후 리뷰 확인 라운드 P2: 처음에는 쓰는 멤버 이름의 '집합' 만 견줘, 이미 허용된 멤버에 쓰기를 하나 더하는 꼴(판정 호출 앞에서 `$reviveState.BlockedSince = Get-Date` - 개인 사망마다 대기 시각이
#   다시 잡혀 부활 불가 대기가 끝나지 않음)과 값을 바꾸는 꼴을 못 봤습니다 → 대입문 열여덟을 차례 · 값째 고정합니다
$reviveWriteStmts = @($clearAssigns | Where-Object { (@(Get-AstVariableNames -Ast $_.Left)) -contains 'reviveState' } | ForEach-Object { $_.Extent.Text -replace '\s+', ' ' })
$reviveWritesExpected = @(
  '$reviveState = New-ReviveState',
  '$reviveState.BlockedSince = $null', '$reviveState.BlockedLogged = $false', '$reviveState.CheckpointSeen = $true',
  '$reviveState.CheckpointSeen = $true', '$reviveState.BlockedSince = Get-Date', '$reviveState.BlockedFailMs = Get-CaptureFailTotalMs', '$reviveState.BlockedYieldMs = [double]$script:userYieldTotalMs', '$reviveState.BlockedLogged = $true',
  '$reviveState.BlockedSince = $null', '$reviveState.BlockedLogged = $false',
  '$reviveState.BlockedSince = $null', '$reviveState.BlockedLogged = $false',
  '$reviveState.BlockedSince = Get-Date', '$reviveState.BlockedFailMs = Get-CaptureFailTotalMs', '$reviveState.BlockedYieldMs = [double]$script:userYieldTotalMs', '$reviveState.BlockedLogged = $true',
  '$reviveState.SkipLoggedReason = $skipGroup')
$reviveInvokes = @($clearAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.InvokeMemberExpressionAst] }, $true) | Where-Object { (@(Get-AstVariableNames -Ast $_.Expression)) -contains 'reviveState' })
$reviveIncDec = @($clearAst.FindAll({ param($n) ($n -is [System.Management.Automation.Language.UnaryExpressionAst]) -and ("$($n.TokenKind)" -match 'PlusPlus|MinusMinus') }, $true) | Where-Object { (@(Get-AstVariableNames -Ast $_.Child)) -contains 'reviveState' })
$clearCommands = @($clearAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true))
$clearVarCmds = @($clearCommands | Where-Object { $variableCmdlets -contains "$($_.GetCommandName())" })
Check-Equal '⑭ 클리어 대기(AST)가 직접 쓰는 $reviveState 대입문 열여덟을 차례 · 값째 고정: 선언 1 + 부활 불가 대기 · 앵커 관측 · 생략 안내 키뿐 - StatueMode · 표시 · pending · 종류 · 정착 창 · 전송 수 · 에피소드는 상태 함수만 씀 (같은 키에 쓰기를 더하거나 값을 바꿔도 FAIL) · 메서드 호출 0 · 증감 0 · 변수 명령 0' ('{0}|{1}|{2}|{3}' -f ($reviveWriteStmts -join ' ; '), $reviveInvokes.Count, $reviveIncDec.Count, $clearVarCmds.Count) ('{0}|0|0|0' -f ($reviveWritesExpected -join ' ; '))
# 2026-11-27 사후 리뷰 확인 라운드 P2: 판정 호출이 제자리에 '있는지' 만 보고 개수는 세지 않았습니다 - 앞에 버리는 호출을 하나 더 두면 첫 호출이 pending 을 확인 · 해제하고 둘째가 none 을 돌려줘
#   확정 로그와 마감 재시작이 빠집니다 → 클리어 대기의 상태 함수 호출 수를 고정하고, 판정 호출은 `$reviveAction` 대입의 오른쪽 하나뿐임을 봅니다
$stateCallNames = @('New-ReviveState', 'Resolve-ReviveSample', 'Register-ReviveDispatch', 'Register-RevivePurchasePopup', 'Register-ReviveNoAttempt', 'Resolve-ReviveDispatchSkip', 'Get-ReviveEpisodeAgeMs', 'Test-DeathScreenValid')
$stateCallCounts = @($stateCallNames | ForEach-Object { $callName = $_; '{0}={1}' -f $callName, @($clearCommands | Where-Object { "$($_.GetCommandName())" -eq $callName }).Count })
$resolveCalls = @($clearCommands | Where-Object { "$($_.GetCommandName())" -eq 'Resolve-ReviveSample' })
$resolveParent = $(if ($resolveCalls.Count -eq 1) { $resolveCalls[0].Parent } else { $null })
$resolveAssign = $(if (($resolveParent -is [System.Management.Automation.Language.PipelineAst]) -and (@($resolveParent.PipelineElements).Count -eq 1)) { $resolveParent.Parent } else { $null })
Check-Equal '⑭ 클리어 대기(AST)의 상태 함수 호출 수 고정 · 판정 호출은 하나이고 $reviveAction 대입의 오른쪽(파이프라인 요소 1개) - 버리는 호출 · 겹친 전송 등록을 더하면 FAIL' ('{0}|{1}' -f ($stateCallCounts -join ','), $(if ($resolveAssign -is [System.Management.Automation.Language.AssignmentStatementAst]) { '{0} {1}' -f $resolveAssign.Left.Extent.Text, $resolveAssign.Operator } else { '' })) 'New-ReviveState=1,Resolve-ReviveSample=1,Register-ReviveDispatch=1,Register-RevivePurchasePopup=1,Register-ReviveNoAttempt=1,Resolve-ReviveDispatchSkip=1,Get-ReviveEpisodeAgeMs=2,Test-DeathScreenValid=1|$reviveAction Equals'
# 팝업 블록(`if ($popupClosePoint) { … continue }`) - test_entry_popup_yield 가 잘라 실행하는 그 문장. 실행 모형은 '전송 = 닫힘' 한 번 · 창 안 시각 위주라 구조로도 묶습니다
$popupIfAst = $clearAst.Find({ param($n) ($n -is [System.Management.Automation.Language.IfStatementAst]) -and $n.Clauses[0].Item1.Extent.Text -eq '$popupClosePoint' }, $true)
$sweepGate = $clearAst.Find({ param($n) ($n -is [System.Management.Automation.Language.IfStatementAst]) -and (($n.Clauses[0].Item1.Extent.Text -replace '\s+', ' ') -eq '(($pollCounter % 2) -eq 0 -or $reviveState.Episode) -and -not $script:screenCaptureFailing') }, $true)
$sweepStmts = @(); if ($null -ne $sweepGate) { $sweepStmts = @($sweepGate.Clauses[0].Item2.Statements) }
Check-Equal '⑭ 스윕 게이트 본문 머리(AST): 커서 대피 → 닫기 탐색 대입 → 팝업 블록 (사이에 문장을 끼우면 FAIL) · $popupClosePoint 를 쓰는 대입문은 탐색 한 곳' ('{0}|{1}|{2}' -f ((@($sweepStmts | Select-Object -First 3 | ForEach-Object { $_.GetType().Name -replace 'Ast$', '' })) -join ','), (($sweepStmts.Count -ge 3) -and ($null -ne $popupIfAst) -and [object]::ReferenceEquals($sweepStmts[2], $popupIfAst)), @($clearAssigns | Where-Object { (@(Get-AstVariableNames -Ast $_.Left)) -contains 'popupClosePoint' }).Count) 'Pipeline,AssignmentStatement,IfStatement|True|1'
$popupTopKinds = @(); $popupAssigns = @(); $popupLoops = @(); $popupIncDec = @(); $popupFlow = @(); $popupCommands = @(); $hookIfAst = $null
if ($null -ne $popupIfAst) {
  $popupTop = @($popupIfAst.Clauses[0].Item2.Statements)
  $popupTopKinds = @($popupTop | ForEach-Object { $_.GetType().Name -replace 'Ast$', '' })
  $popupAssigns = @($popupIfAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true))
  $popupLoops = @($popupIfAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.LoopStatementAst] }, $true))
  $popupIncDec = @($popupIfAst.FindAll({ param($n) ($n -is [System.Management.Automation.Language.UnaryExpressionAst]) -and ("$($n.TokenKind)" -match 'PlusPlus|MinusMinus') }, $true))
  $popupFlow = @($popupIfAst.FindAll({ param($n) ($n -is [System.Management.Automation.Language.ThrowStatementAst]) -or ($n -is [System.Management.Automation.Language.ExitStatementAst]) -or
      ($n -is [System.Management.Automation.Language.ContinueStatementAst]) -or ($n -is [System.Management.Automation.Language.BreakStatementAst]) -or ($n -is [System.Management.Automation.Language.ReturnStatementAst]) }, $true) | ForEach-Object { $_.GetType().Name -replace 'StatementAst$', '' })
  $popupCommands = @($popupIfAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { "$($_.GetCommandName())" })
  if (($popupTop.Count -ge 3) -and ($popupTop[2] -is [System.Management.Automation.Language.IfStatementAst])) { $hookIfAst = $popupTop[2] }
}
Check-Equal '⑭ 팝업 블록 꼴(AST): 절 1 · else 없음 · 문장은 전면화 → 클릭 → 사유 갈래 if → 1초 대기 → continue' ('{0}/{1}/{2}' -f $(if ($null -ne $popupIfAst) { $popupIfAst.Clauses.Count } else { -1 }), $(if ($null -ne $popupIfAst) { ($null -eq $popupIfAst.ElseClause) } else { '' }), ($popupTopKinds -join ',')) '1/True/Pipeline,Pipeline,IfStatement,Pipeline,ContinueStatement'
Check-Equal '⑭ 팝업 블록(AST)에 대입문 0(연산자 무관 - *= 포함) · 반복문 0 · 증감 0 · 흐름문은 끝의 continue 하나 (훅이 마감 · 제한 시간 · 상태를 쓰거나 팝업이 사라질 때까지 붙잡거나 exit 하면 FAIL)' ('{0}/{1}/{2}/{3}' -f $popupAssigns.Count, $popupLoops.Count, $popupIncDec.Count, ($popupFlow -join ',')) '0/0/0/Continue'
Check-Equal '⑭ 팝업 블록(AST)의 명령 목록 고정: 전면화 · 클릭 1 · 표시 헬퍼 1 · 로그 6(가루 3 + 일반 3 - 사용자 시간 갈래 둘만 까닭 글을 부름) · 1초 대기 (로그 문자열 안 $() 의 다른 명령 · 추가 클릭 · 추가 대기도 FAIL)' ($popupCommands -join ',') 'Focus-Game,Click-ScreenPoint,Register-RevivePurchasePopup,Write-RunLog,Write-RunLog,Get-InputSkipText,Write-RunLog,Write-RunLog,Write-RunLog,Get-InputSkipText,Write-RunLog,Start-Sleep'
$hookConds = @(); $hookFirstKinds = @(); $hookFirstCommands = @(); $hookInnerConds = @(); $hookInnerElse = $false
if ($null -ne $hookIfAst) {
  $hookConds = @($hookIfAst.Clauses | ForEach-Object { $_.Item1.Extent.Text -replace '\s+', ' ' })
  $hookFirst = $hookIfAst.Clauses[0].Item2
  $hookFirstKinds = @(@($hookFirst.Statements) | ForEach-Object { $_.GetType().Name -replace 'Ast$', '' })
  $hookFirstCommands = @($hookFirst.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { "$($_.GetCommandName())" })
  $hookInner = @($hookFirst.Statements) | Where-Object { $_ -is [System.Management.Automation.Language.IfStatementAst] } | Select-Object -First 1
  if ($null -ne $hookInner) { $hookInnerConds = @($hookInner.Clauses | ForEach-Object { $_.Item1.Extent.Text -replace '\s+', ' ' }); $hookInnerElse = ($null -ne $hookInner.ElseClause) }
}
Check-Equal '⑭ 사유 갈래 if(AST): 가루 부활 pending 훅 → 전송됨 → 사용자 조작 → else(커서 실패) · 훅 본문은 표시 헬퍼 한 줄 + 클릭 사유 3갈래 if(전송됨 · 사용자 조작 · else) · 훅의 명령은 헬퍼 1 + 로그 3 + 까닭 글 1' ('{0}|{1}|{2}|{3}|{4}|{5}' -f ($hookConds -join ' || '), $(if ($null -ne $hookIfAst) { ($null -ne $hookIfAst.ElseClause) } else { '' }), ($hookFirstKinds -join ','), ($hookInnerConds -join ' || '), $hookInnerElse, ($hookFirstCommands -join ',')) '$reviveState.Pending -and $reviveState.PendingKind -eq ''가루 부활'' || $script:lastClickPerformed || $script:lastClickSkipReason -eq ''user-active''|True|Pipeline,IfStatement|$script:lastClickPerformed || $script:lastClickSkipReason -eq ''user-active''|True|Register-RevivePurchasePopup,Write-RunLog,Write-RunLog,Get-InputSkipText,Write-RunLog'
Check-Equal '⑨ 앵커 탐색 2곳 전부 정착 게이트(에피소드 1.5초) 안에서 일련번호 게이트 (정착 전·무효면 시도·미탐·예산 불변)' (@([regex]::Matches($clearCode, '(?s)\$anchorSerial = \$script:captureFailSerial\s*\r?\n\s*\$\w+ = \$null; \$anchorValid = \$false\s*\r?\n\s*if \(\(Get-ReviveEpisodeAgeMs -State \$reviveState -Now \(Get-Date\)\) -ge \$reviveAnchorSettleMs\) \{\s*\r?\n\s*\$\w+ = Find-ReviveAnchorPoint -Game \$Game\s*\r?\n\s*\$anchorValid = \(-not \$script:screenCaptureFailing\) -and \(\$script:captureFailSerial -eq \$anchorSerial\)\s*\r?\n\s*\}\s*\r?\n\s*if \(-not \$anchorValid\) \{')).Count) 2
$settleAnchorMatch = [regex]::Match($workerCode, '(?m)^\$reviveAnchorSettleMs = (\d+)\s*$')
Check-Equal '상수: 거점 버튼 등장 정착 1500ms (실기 2 첫 클릭 미수신 3/3, 실기 1 등장 2초 뒤 클릭 4/4)' ('{0}/{1}' -f $settleAnchorMatch.Success, $settleAnchorMatch.Groups[1].Value) 'True/1500'
# 에피소드 시작 시각: 첫 유효 사망 표본에서 기록, 같은 에피소드에서는 유지, 종료(confirmed/cleared)에서 해제
$r = Run-Scenario @('D@10', 'ok:가루 부활@11', 'D@16', 'ok:가루 부활@17', 'A@21')
Check-Equal '⑥ 에피소드 시작 시각은 첫 사망 표본(10초)에서 잡고 재전송에도 유지, 확인 뒤 해제' ('{0}/{1}' -f (($r.State.EpisodeSince -eq $null)), 'x') 'True/x'
$s2 = New-ReviveState; $base2 = [datetime]'2026-01-01 00:00:00'
[void](Resolve-ReviveSample -State $s2 -Valid $true -Dead $true -Wiped $false -CheckpointNeeded $true -CheckpointLimit 3 -LeaveOnLimit $true -Now $base2.AddSeconds(10) -DispatchBudget $budget)
$age1 = Get-ReviveEpisodeAgeMs -State $s2 -Now $base2.AddSeconds(10.8)
Register-ReviveDispatch -State $s2 -Kind '여신상 부활' -Now $base2.AddSeconds(12) -SettleSeconds $settle
[void](Resolve-ReviveSample -State $s2 -Valid $true -Dead $true -Wiped $false -CheckpointNeeded $true -CheckpointLimit 3 -LeaveOnLimit $true -Now $base2.AddSeconds(17) -DispatchBudget $budget)
$age2 = Get-ReviveEpisodeAgeMs -State $s2 -Now $base2.AddSeconds(17.5)
Check-Equal '⑥ 에피소드 경과: 시작 0.8초 뒤 800ms(정착 전), 재전송 뒤에도 시작 시각 기준 7500ms' ('{0}/{1}' -f [int]$age1, [int]$age2) '800/7500'
Check-Equal '⑥ 에피소드 밖의 경과는 아주 큰 값 (정착 게이트를 막지 않음)' ((Get-ReviveEpisodeAgeMs -State (New-ReviveState) -Now $base2) -ge 100000) $true
Check-Equal '⑨ 개인 예비 좌표 직전 재확인: 일련번호 게이트 + 개인 사망(전멸 아님)에서만' ($clearCode -match '(?s)\$recheckSerial = \$script:captureFailSerial\s*\r?\n\s*\$deadRecheck = Get-DeathScreenInfo -Game \$Game\s*\r?\n\s*\$recheckValid = \(-not \$script:screenCaptureFailing\) -and \(\$script:captureFailSerial -eq \$recheckSerial\)\s*\r?\n\s*if \(\$recheckValid -and \$deadRecheck\.Dead -and -not \$deadRecheck\.Wiped -and \$deadRecheck\.Blocked\) \{[\s\S]{0,900}?\} elseif \(\$recheckValid -and \$deadRecheck\.Dead -and -not \$deadRecheck\.Wiped\) \{[\s\S]{0,700}ptStatueRevive\[0\]') $true   # 09-26: Blocked 선행 분기(대기 재확립) 뒤 예비 좌표
Check-Equal '⑨ 개인 예비 좌표 조건에 Dead -or Wiped 가 남아 있지 않다' ($clearCode -match '\$deadRecheck\.Dead -or \$deadRecheck\.Wiped') $false
Check-Equal '⑨ 시도 없는 회전은 연속 끊기 (Register-ReviveNoAttempt) 뒤 800ms + continue' ($clearCode -match '(?s)\} else \{\s*\r?\n\s*Register-ReviveNoAttempt -State \$reviveState\s*\r?\n\s*\}\s*\r?\n\s*Start-Sleep -Milliseconds 800\s*\r?\n\s*continue') $true
Check-Equal '⑨ 생략 안내는 사유군이 바뀔 때마다 (SkipLoggedReason 대조)' ($clearCode -match '(?s)\$skipGroup = \$\(if \(\$skipOutcome -eq ''yield''\) \{ ''user'' \} else \{ ''auto'' \}\)\s*\r?\n\s*if \(\$reviveState\.SkipLoggedReason -ne \$skipGroup\) \{\s*\r?\n\s*\$reviveState\.SkipLoggedReason = \$skipGroup') $true
$diagWipeFlag = [regex]::Matches($clearCode, "if \(-not \`$wipeAnchorDiagDone\) \{ \`$wipeAnchorDiagDone = \`$true; Write-LifeDiagnostics -Game \`$Game -Context '전멸 거점 부활 앵커 미탐'").Count
$diagDeadFlag = [regex]::Matches($clearCode, "if \(-not \`$reviveAnchorDiagDone\) \{ \`$reviveAnchorDiagDone = \`$true; Write-LifeDiagnostics -Game \`$Game -Context '거점 부활 앵커 미탐'").Count
Check-Equal '⑨ 진단 플래그 분리: 전멸/개인 각각 1곳' ('{0}/{1}' -f $diagWipeFlag, $diagDeadFlag) '1/1'
Check-Equal '⑨ 바닥 동결 블록은 마감만 되돌림 - 두 감시의 판독에서 시작된 실패는 빼고 (2026-12-20 · 회전 표식 $freezeMark 제거)' (($clearCode -match '(?s)Test-SafeStopDuringCaptureFail\s*\r?\n\s*if \(-not \$watchReadFailed\) \{ \$deadline = \(Get-Date\)\.AddSeconds\(\$TimeoutSeconds\) \}\s*\r?\n\s*\}') -and ($clearCode -notmatch '\$freezeMark')) $true
Check-Equal '⑨ 캡처 복구 등록이 끝난 구간을 누적 (Register-CaptureSuccess)' ((Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Register-CaptureSuccess')))) -match '(?s)if \(\$script:screenCaptureFailing\) \{\s*\r?\n\s*if \(\$script:captureFailingSince\) \{ \$script:captureFailTotalMs = \[double\]\$script:captureFailTotalMs \+ \(\(Get-Date\) - \$script:captureFailingSince\)\.TotalMilliseconds \}\s*\r?\n\s*\$script:screenCaptureFailing = \$false') $true
$clickBody = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Click-ScreenPoint')))
Check-Equal '⑪ 클릭 함수: 커서 이동 확인 뒤 자기 입력 등록 → 250ms → 가려졌는지 한 번 더 → 주입 직전 관측 → 클릭 → 자기 입력 등록 (커서 이동 되돌림이 사용자 후보가 되지 않게 - 실기 3)' ($clickBody -match "(?s)if \(-not \`$cursorReady\) \{ \`$script:lastClickSkipReason = 'cursor-not-ready'; return \}\s*\r?\n\s*Register-SelfInput\s*\r?\n\s*Start-Sleep -Milliseconds 250\s*\r?\n\s*if \(Test-InputBlockedByCover\) \{ Undo-ClickApproach -CursorBefore \`$cursorBefore -X \`$X -Y \`$Y; return \}\s*\r?\n\s*Update-UserInputObservation\s*\r?\n\s*\[HoneyNogiInput\]::mouse_event\(0x0002[\s\S]{0,200}?Register-SelfInput") $true
Check-Equal '⑨ 옛 변수 잔존 없음 (reviveCount/reviveConfirmPending/useStatueRevive/reviveBlockedLogged/reviveDispatchDeadline/SkipDeadline)' (@([regex]::Matches($workerCode, '\$(reviveCount|reviveConfirmPending|useStatueRevive|reviveBlockedLogged|reviveDispatchDeadline)\b|SkipDeadline')).Count) 0
$configText = [IO.File]::ReadAllText((Join-Path $root 'config.json'))
Check-Equal '⑨ config: schema 17(이 상태 머신이 10, 10-08 커스텀 진행 세대가 11, 12 = ui.theme, 13 = 어비스 partyRole, 14 = 어비스 토글 고정점 키 삭제, 15 = 어시스트 · 자동사냥 고정점 키 삭제, 16 = 어비스 카드 자리 키 삭제, 17 = 게임을 올리기까지의 초 15 → 60), maxPerCycle 제거, checkpointReviveLimit 3 + 설명(거점·재입장), 퇴장 좌표·영역 키' (('{0}/{1}/{2}/{3}/{4}' -f ($configText -match '"configSchemaVersion":\s*17,'), ($configText -match 'maxPerCycle'), ($configText -match '"_checkpointReviveLimit":\s*"[^"]*거점[^"]*재입장[^"]*",\s*\r?\n\s*"checkpointReviveLimit":\s*3,'), ($configText -match '"abyssDeathExit":'), (($configText -match '"abyssExitPopupTitle":') -and ($configText -match '"abyssExitPopupButtons":')))) 'True/False/True/True/True'
$guiText = [IO.File]::ReadAllText((Join-Path $root 'mabinogi_gui.ps1'))
Check-Equal '⑨ GUI 저장의 revive 신규 객체는 checkpointReviveLimit 을 UI 값으로 쓰고 maxPerCycle 은 없음 (09-26 GUI 노출)' (('{0}/{1}/{2}' -f ($guiText -match 'checkpointReviveLimit = \[int\]\$numCheckpointLimit\.Value'), ($guiText -match '\$numCheckpointLimit\.Value = 3'), ($guiText -match 'maxPerCycle'))) 'True/True/False'

# ── ⑮ 기다린 시간은 두 한도(클리어 대기 · 전투 연장 30분)에서 뺌 (2026-12-27 '다른 창' 설계 나2) ──────────
# 선언 · 회전 서두(마감 판정 앞의 문장 전부) · 마감을 되돌리는 세 자리를 워커에서 그대로 잘라 차례로 돌립니다. 총 장부는 0 이 아닌 값에서 시작합니다 - 이 대기 앞에서 이미 기다린
#   적이 있는 판에서도 들어온 때가 기준이어야 합니다. 기준값을 하나로 함께 쓰면 마감을 되돌릴 때 전투 연장 한도가 그만큼 덜 늦춰지고, 되돌린 뒤 안 맞추면 지난 기다림이 마감에 또 더해집니다
function Get-StatementsText { param($Statements) return ((@($Statements | ForEach-Object { $_.Extent.Text })) -join "`n") }
$limitNames = @('deadline', 'extendLimit', 'deadlineYieldMs', 'extendYieldMs')
$clearFnAst = $clearAst.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)
$clearTop = @($clearFnAst.Body.EndBlock.Statements)
$limitDecls = @($clearTop | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($limitNames -contains @(Get-AstVariableNames -Ast $_.Left)[0]) })
$clearLoop = @($clearTop | Where-Object { $_ -is [System.Management.Automation.Language.WhileStatementAst] })[0]
$loopHead = @(); foreach ($statement in @($clearLoop.Body.Statements)) { if ($statement.Extent.StartOffset -ge $deadlineIf.Extent.StartOffset) { break }; $loopHead += $statement }
$confirmIf = $clearAst.Find({ param($n) ($n -is [System.Management.Automation.Language.IfStatementAst]) -and ($n.Clauses[0].Item1.Extent.Text -eq "`$reviveAction -eq 'confirmed'") }, $true)
$floorIf = @($clearLoop.Body.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.IfStatementAst]) -and ($_.Clauses[0].Item1.Extent.Text -eq '$script:screenCaptureFailing') -and $_.Extent.Text.Contains('Test-SafeStopDuringCaptureFail') })
Check-Equal '⑮ 잘라 낸 조각: 선언 넷(한도 둘 · 기준값 둘) · 서두 문장 여덟 · 성공 확인 절 · 바닥 동결 절 하나' ('{0}/{1}/{2}/{3}' -f $limitDecls.Count, $loopHead.Count, ($null -ne $confirmIf), $floorIf.Count) '4/8/True/1'
$limitBlocks = @{
  Declare = [scriptblock]::Create((Get-StatementsText $limitDecls)); Head = [scriptblock]::Create((Get-StatementsText $loopHead))
  Extend = [scriptblock]::Create((Get-StatementsText $deadlineChain.Clauses[3].Item2.Statements)); Confirm = [scriptblock]::Create((Get-StatementsText $confirmIf.Clauses[0].Item2.Statements))
  Floor = [scriptblock]::Create((Get-StatementsText $floorIf[0].Clauses[0].Item2.Statements))
}
& {
  $limitBase = [datetime]'2026-01-01 00:00:00'
  function Test-SafeStopDuringCaptureFail { }
  function Get-LimitText { return ('{0}/{1}' -f ($deadline - $limitBase).TotalSeconds, ($extendLimit - $limitBase).TotalSeconds) }
  function Step-LimitClock { param([double]$At, [double]$Waited) $script:vclock = $limitBase.AddSeconds($At); $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 1000 * $Waited }
  $TimeoutSeconds = 600; $DungeonMode = $false; $reviveCheckpointLimit = 3; $extendLogged = $false; $watchReadFailed = $false; $reviveState = New-ReviveState
  $script:captureFailTotalMs = [double]0; $script:screenCaptureFailing = $false; $script:captureFailingSince = $null; $seenCaptureFailMs = [double]0
  $script:vclock = $limitBase; $script:userYieldTotalMs = [double]7000
  . $limitBlocks.Declare; . $limitBlocks.Head
  Check-Equal '⑮ 기다린 적이 없으면 두 한도 그대로 (들어오기 앞의 장부는 안 셈)' (Get-LimitText) '600/1800'
  Step-LimitClock -At 45 -Waited 40; . $limitBlocks.Head
  Check-Equal '⑮ 40초 기다린 뒤의 서두: 두 한도 모두 40초 늦춤' (Get-LimitText) '640/1840'
  . $limitBlocks.Head
  Check-Equal '⑮ 다음 서두에서 같은 기다림을 또 더하지 않음' (Get-LimitText) '640/1840'
  Step-LimitClock -At 800 -Waited 90; . $limitBlocks.Extend; . $limitBlocks.Head
  Check-Equal '⑮ 전투 연장: 마감은 그때부터 60초 그대로 · 연장 한도만 90초 늦춤' (Get-LimitText) '860/1930'
  Step-LimitClock -At 900 -Waited 15; . $limitBlocks.Confirm; . $limitBlocks.Head
  Check-Equal '⑮ 부활 성공 확인: 마감은 그때부터 600초 그대로 · 연장 한도만 15초 늦춤' (Get-LimitText) '1500/1945'
  Step-LimitClock -At 950 -Waited 5; . $limitBlocks.Floor; . $limitBlocks.Head
  Check-Equal '⑮ 바닥 동결: 마감은 그때부터 600초 그대로 · 연장 한도만 5초 늦춤' (Get-LimitText) '1550/1950'
  $watchReadFailed = $true
  Step-LimitClock -At 990 -Waited 8; . $limitBlocks.Floor; . $limitBlocks.Head
  Check-Equal '⑮ 두 감시의 판독에서 시작된 실패는 마감을 안 되돌리므로 기준값도 그대로 - 기다린 8초를 두 한도에 더함' (Get-LimitText) '1558/1958'
}

# ── ⑯ 부활을 보낸 뒤 가려진 사이 살아났다가 또 쓰러짐 (2026-12-27 '다른 창' 점검) ──────────────────────
# 살아난 모습을 못 읽어 앞의 쓰러짐이 이어지는 것으로 보면: 구매 팝업을 본 판은 '가루 부족' 으로 굳어 남은 횟수가 있어도 R 을 안 쓰고, 거점에서 살아났던 판은 횟수가 돌아왔는데도 거점으로 가고,
#   세 번이면 '보냈지만 그대로' 로 멈춥니다. 보낸 때부터 1초 넘게 가려져 있었고 정착 창이 지났으면 새로 쓰러진 것으로 봅니다
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@4', 'cover:60000@5', 'D@66')
Check-Equal '⑯ 구매 팝업 뒤 가려진 사이 또 쓰러짐: 가루 부족으로 안 봄 · 표시 지움 · 전송 수 0 → R 을 보낼 차례' ('{0}|{1}/{2}/{3}/{4}' -f $r.Actions, $r.State.StatueMode, $r.State.PowderPopupSeen, $r.State.Dispatched, $r.State.Pending) `
  'dispatch,sent,popup,cover,again,dispatch|False/False/0/False'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@4', 'yield:60000@5', 'D@66')
Check-Equal '⑯ 가려진 적 없이 조작만 있었으면 지금처럼 가루 부족' ('{0}|{1}' -f $r.Actions, $r.State.StatueMode) 'dispatch,sent,popup,yield,dispatch|True'
$r = Run-Scenario @('C@0', 'anchor@1', 'ok:여신상 부활@2', 'cover:60000@5', 'D@66') -Limit 0
Check-Equal '⑯ 거점에서 살아난 뒤 가려진 사이 또 쓰러짐: 앞에서 본 거점 버튼을 잊고 R 을 보낼 차례 (안 잊으면 상한 0 에서 leave)' ('{0}|{1}/{2}' -f ((($r.Actions -split ',') | Select-Object -Last 2) -join ','), $r.State.CheckpointSeen, $r.State.CheckpointConfirmed) 'again,dispatch|False/0'
$r = Run-Scenario @('C@0', 'anchor@1', 'ok:여신상 부활@2', 'D@66') -Limit 0
Check-Equal '⑯ 가려진 적이 없으면 거점 버튼을 본 것이 그대로 남음' (Last-Action $r) 'leave'
$steps = @('D@0'); foreach ($i in 0..5) { $steps += "ok:가루 부활@$(100 * $i)"; $steps += "cover:60000@$(100 * $i + 5)"; $steps += "D@$(100 * $i + 66)" }
$r = Run-Scenario $steps
Check-Equal '⑯ 여섯 번 되풀이해도 멈추지 않음 (예산 3 은 가려진 적 없는 전송만 셈)' ('{0}|again {1}' -f (Last-Action $r), @(($r.Actions -split ',') | Where-Object { $_ -eq 'again' }).Count) 'dispatch|again 6'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'cover:60000@1', "D@$($settle - 1)", "D@$settle")
Check-Equal '⑯ 정착 창 안에서는 아직 안 정함 (정하면 R 이 겹쳐 나가 가루를 두 번 씀) → 창이 끝나면 새로 쓰러진 것' ('{0}|{1}' -f $r.Actions, $r.State.Dispatched) 'dispatch,sent,cover,settling,again,dispatch|0'
foreach ($edge in @(@(1000, 'dispatch,sent,cover,dispatch|1'), @(1001, 'dispatch,sent,cover,again,dispatch|0'))) {
  $r = Run-Scenario @('D@0', 'ok:가루 부활@0', "cover:$($edge[0])@3", 'D@6')
  Check-Equal "⑯ 가려져 있던 시간 $($edge[0])ms (1초까지는 조작을 기다린 뒤의 자투리일 수 있어 안 셈)" ('{0}|{1}' -f $r.Actions, $r.State.Dispatched) $edge[1]
}
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'D@6', 'cover:60000@7', 'D@68')
Check-Equal '⑯ 보낸 뒤 쓰러진 채인 것을 이미 봤으면 그 전송은 안 먹은 것 - 그 뒤 가려졌어도 새 쓰러짐이 아님 (전송 수 1 그대로)' ('{0}|{1}' -f $r.Actions, $r.State.Dispatched) 'dispatch,sent,dispatch,cover,dispatch|1'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'cover:60000@1', 'D@62', 'ok:가루 부활@62', 'D@68')
Check-Equal '⑯ 다음 전송은 그때부터 새로 셈 - 앞의 가림으로 또 되돌리지 않음' ('{0}|{1}' -f $r.Actions, $r.State.Dispatched) 'dispatch,sent,cover,again,dispatch,sent,dispatch|1'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'cover:60000@1', 'A@62')
Check-Equal '⑯ 가려졌다 걷혔는데 살아 있으면 지금처럼 부활 성공' ('{0}|{1}' -f $r.Actions, $r.State.PowderConfirmed) 'dispatch,sent,cover,confirmed|1'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'cover:60000@1', 'X@62', 'D@63')
Check-Equal '⑯ 무효 표본에서는 안 정하고 다음 유효 표본에서 정함' ('{0}|{1}' -f $r.Actions, $r.State.Dispatched) 'dispatch,sent,cover,skip,again,dispatch|0'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'D@6', 'ok:가루 부활@6', 'cover:60000@7', 'W@68')
Check-Equal '⑯ 가려진 사이 파티가 전멸했어도 새 쓰러짐 (전송 수 2 → 0)' ('{0}|{1}' -f ((($r.Actions -split ',') | Select-Object -Last 2) -join ','), $r.State.Dispatched) 'again,dispatch|0'
$r = Run-Scenario @('C@0', 'ok:여신상 부활@0', 'blocked@2', 'cover:60000@3', 'D@64') -Limit 0
Check-Equal '⑯ 앞의 부활 불가 대기도 풀림 - 남은 횟수가 있는 새 쓰러짐에서 입력 없이 기다리지 않게' ('{0}|{1}/{2}' -f ((($r.Actions -split ',') | Select-Object -Last 2) -join ','), ($null -eq $r.State.BlockedSince), $r.State.CheckpointSeen) 'again,dispatch|True/False'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'popup@3', "D@$settle", 'ok:여신상 부활@6', 'cover:60000@7', 'D@68')
Check-Equal '⑯ 이미 확인한 가루 부족은 그대로 (그 판에 가루가 생기지는 않음)' ('{0}|{1}' -f (Last-Action $r), $r.State.StatueMode) 'dispatch|True'
$r = Run-Scenario @('D@0', 'ok:가루 부활@0', 'cover:60000@1', 'D@62')
Check-Equal '⑯ 쓰러진 때도 새로 셈 - 갓 나온 거점 버튼을 바로 누르지 않게' ((Get-ReviveEpisodeAgeMs -State $r.State -Now ([datetime]'2026-01-01 00:01:03'))) 1000
$r = Run-Scenario @('C@0', 'ok:여신상 부활@0', 'A@6', 'D@10', 'ok:가루 부활@10', 'cover:60000@11', 'C@72') -Limit 1
Check-Equal '⑯ 확인된 거점 부활 수는 그대로 셈 - 거점 상한 1 을 이미 썼으면 새 쓰러짐이 또 거점을 찾을 때 나감' ('{0}|{1}' -f ((($r.Actions -split ',') | Select-Object -Last 2) -join ','), $r.State.CheckpointConfirmed) 'again,leave|1'
# 지우는 칸과 남기는 칸을 칸마다 견줍니다 - 모든 칸에 새 상태와 다른 값을 넣고 함수만 부릅니다 (바로 뒤의 판정이 같은 칸을 또 지우면 행동 열로는 안 보임)
$filledAt = [datetime]'2026-01-01 00:10:00'
$filled = @{ PowderConfirmed = 1; CheckpointConfirmed = 2; Dispatched = 3; Pending = $true; PendingKind = '여신상 부활'; PendingNotBefore = $filledAt.AddSeconds(-1); SentUnseenMs = [double]3000; LastConfirmedKind = '가루 부활'
  Episode = $true; EpisodeSince = $filledAt.AddSeconds(-60); StatueMode = $true; PowderPopupSeen = $true; SkipElapsedMs = [double]4000; SkipLastAt = $filledAt.AddSeconds(-2); SkipLastYieldMs = [double]500; SkipLoggedReason = 'user'
  BlockedSince = $filledAt.AddSeconds(-50); BlockedFailMs = [double]10; BlockedYieldMs = [double]20; BlockedLogged = $true; CheckpointSeen = $true }
$fresh = New-ReviveState
Check-Equal '⑯ 칸마다: 견줄 상태가 새 상태의 칸을 빠짐없이 다른 값으로 채움' ((@($fresh.Keys | Where-Object { -not $filled.ContainsKey($_) -or ("$($filled[$_])" -eq "$($fresh[$_])") }) | Sort-Object) -join ',') ''
$cleared = $filled.Clone()
$clearedAnswer = Reset-ReviveUnseenDeath -State $cleared -Now $filledAt -UnseenMs 9000
$changedKeys = @($cleared.Keys | Where-Object { "$($cleared[$_])" -ne "$($filled[$_])" } | Sort-Object)
Check-Equal '⑯ 칸마다: 앞 쓰러짐의 칸 열만 새 상태의 값으로 돌아가고 확인된 수 · 가루 부족 · 생략 셈은 그대로' `
  ('{0}|{1}|{2}' -f $clearedAnswer, ($changedKeys -join ','), (@($changedKeys | Where-Object { "$($cleared[$_])" -ne "$($fresh[$_])" }) -join ',')) `
  'True|BlockedLogged,BlockedSince,CheckpointSeen,Dispatched,Episode,EpisodeSince,Pending,PendingKind,PendingNotBefore,PowderPopupSeen|'
$unseenArgument = '-UnseenMs \(\[double\]\$script:userYieldTotalMs - \[double\]\$script:userTouchTotalMs - \[double\]\$script:windowFitTotalMs\)'
Check-Equal '⑯ 호출부: 유효한 쓰러진 표본이면 거점 필요를 정하기 앞에서 봄 · 값은 총 장부 - 손댐 장부 - 창 확인 장부' ([regex]::Matches(($clearCode -replace '\s+', ' '),
    ('\$deathValid = [^;]+?-eq \$deathSampleSerial\) if \(\$deathValid -and \(\$death\.Dead -or \$death\.Wiped\) -and \(Reset-ReviveUnseenDeath -State \$reviveState -Now \(Get-Date\) ' + $unseenArgument + '\)\) \{ Write-RunLog "[^"]+" \} .{0,200}?\$checkpointNeeded = \[bool\]\(\$death\.Wiped')).Count) 1
Check-Equal '⑯ 호출부: 보낼 때도 같은 값을 적음' ([regex]::Matches(($clearCode -replace '\s+', ' '), ('Register-ReviveDispatch -State \$reviveState -Kind \$dispatchKind -Now \(Get-Date\) -SettleSeconds \$reviveSettleSeconds ' + $unseenArgument + ' Start-Sleep -Seconds 3 continue')).Count) 1

if ($fails -gt 0) { "FAIL 합계 $fails" }
exit $fails
