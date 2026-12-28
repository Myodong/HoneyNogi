# 어비스 클리어 감시 필드 증명 · 계측 진리표 (필드 표본 분류기 C 호출부 단계 1 - 설계 .claude\설계\필드표본분류기\설계_v1.2.md 2절 '클리어 감시' 행 · 3절 · 4.3 ·
#   구현 메모 구현_호출부1_클리어감시.md - 2026-11-28 신설)
# 문제: 클리어 감시가 'HUD 보임 + 추적기 던전명 없음' 표본 2개(던전 안 표본만 끊는 누적 · 시간 조건 없음)를 래치($fieldSeen)로 잡아 마감 사유(코드 4)로 썼다 -
#   던전 안 오판(보스 이펙트 · 입장 과도)이 두 번이면 래치가 서고, 그 뒤 던전 안 표본이 와도 풀리지 않았다(이슈 1절 C 카드).
# 여기서 고정하는 것:
#   §0 소스 - 새 함수 일곱이 워커에 1개씩 · 함수 안 exit 0건(같은 프로세스에서 부르기 전에 - exit 는 행이 아니라 시험을 끝냄) · W 상수 캡처 ·
#      W · 복귀 W 재증명 몫 정확값(계약값 12 · 24 - 2026-11-29 분류기 C ① 고침 설계 v1.3 E5 · E6a)과 두 상수의 대입 자리
#   §1 걸음 진리표 - Step-AbyssClearFieldProof(필드 후보 2표본 그리고 W · 던전 안 · 미정이 끊음 · 확정 뒤 다시 세지 않음 · 무효 · HUD 없음은 그대로)
#   §2 계측 진리표 - 끊김 없는 연속의 세 최대(표본 수 · 안쪽 폭 · 바깥 폭)를 따로 · 열린 구간 닫기 · 같으면 먼저 닫힌 구간 · 증명 규칙 · 사유별 수 · 줄 꼴
#   §3 본문 구조 - 분류 · 걸음 · 표본 전달의 인자와 조건 조상(필드 블록 두 가드) · 상태 쓰기 자리 · 회전 시작 알림 자리 · 계측 출구 8곳 · 옛 변수 0 · 재판독 0
# 클리어 감시 본문을 실제로 돌리는 시험은 없습니다(다른 시험은 대역으로 바꿔 돎) - 그래서 §3 이 배선을 글자 · AST 로 지킵니다.
# 판독문은 손으로 쓴 표본만 씁니다(캐릭터 이름 없음).
param([string]$WorkerPath = '')   # 변이 검증에서만: 다른 워커 사본
$fails = 0
$script:rowCount = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
[Console]::OutputEncoding = [Text.Encoding]::UTF8
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  $script:rowCount++
  if ("$Actual" -ceq "$Expected") { "OK   $Name" } else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }
}

$workerPath = $(if ($WorkerPath) { $WorkerPath } else { Join-Path $projectRoot 'mabinogi_run_once.ps1' })
$parseErrors = $null
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$parseErrors)
if ($parseErrors.Count -gt 0) { "FAIL 준비: 워커 파싱 오류 $($parseErrors.Count)건 - $($parseErrors[0].Message)"; exit 1 }
$allFunctionAsts = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true))
$functionAsts = @{}
$definitionTotals = @{}
foreach ($functionAst in $allFunctionAsts) {
  if (-not $functionAsts.ContainsKey($functionAst.Name)) { $functionAsts[$functionAst.Name] = $functionAst }
  $definitionTotals[$functionAst.Name] = 1 + [int]$definitionTotals[$functionAst.Name]
}

# ── §0 소스 ──
$PURE_FUNCTIONS = @('Step-AbyssClearFieldProof', 'New-AbyssClearFieldMetrics', 'Close-AbyssClearFieldRun', 'Step-AbyssClearFieldMetrics', 'Complete-AbyssClearFieldMetrics', 'Format-AbyssClearFieldMetricsLines')
$NEW_FUNCTIONS = $PURE_FUNCTIONS + @('Write-AbyssClearFieldMetrics')
Check-Equal '§0 정의 수: 새 함수 일곱이 워커에 1개씩 (다시 정의하면 실물은 나중 정의를 씀)' (@($NEW_FUNCTIONS | ForEach-Object { [int]$definitionTotals[$_] }) -join ' · ') '1 · 1 · 1 · 1 · 1 · 1 · 1'
Check-Equal '§0 정의 수: 걸음 함수가 감싸는 Step-AbyssFieldSettle 1개' ([int]$definitionTotals['Step-AbyssFieldSettle']) 1
$exitCounts = foreach ($functionName in ($NEW_FUNCTIONS + @('Step-AbyssFieldSettle'))) {
  if ($functionAsts.ContainsKey($functionName)) { @($functionAsts[$functionName].FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count } else { '없음' }
}
Check-Equal '§0 정적: 새 함수 일곱 · Step-AbyssFieldSettle 안 exit 0건 (같은 프로세스 실행 - exit 는 시험을 FAIL 줄 없이 끝냄)' (@($exitCounts) -join ' · ') '0 · 0 · 0 · 0 · 0 · 0 · 0 · 0'
if ((@($exitCounts) -join ' · ') -ne '0 · 0 · 0 · 0 · 0 · 0 · 0 · 0') { exit ([Math]::Max($fails, 1)) }
# W 상수 - 진리표의 경계 시각은 이 캡처값으로 셈(숫자를 시험에 다시 박지 않음)
$settleStatement = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq '$memberFieldSettleSeconds') })
Check-Equal '§0 W 상수 $memberFieldSettleSeconds: 워커 최상위 대입 1곳' $settleStatement.Count 1
if ($settleStatement.Count -ge 1) { Invoke-Expression ([string]$settleStatement[0].Extent.Text) }
$W = [double]$memberFieldSettleSeconds
Check-Equal '§0 W 캡처값이 양수(아래 경계 행의 전제)' ($W -gt 1) $true
# W · 복귀 W 재증명 몫 정확값 (2026-11-29 분류기 C ① 고침 - 설계 .claude\설계\필드표본분류기\고침_추적기깨짐\설계_v1.md v1.3 E5 · E6a · 3절 '정확값'):
#   이 파일과 다른 시험의 진리표는 캡처값으로 세므로 W 가 11 · 13 이어도 그대로 통과합니다(범위 단언만으로는 변이가 살아남음 - 설계 리뷰 1 P2). 그래서 아래 두 값만 계약값(사용자 결정
#   11-29)을 박습니다 - W 12 = 11-29 관측 최대 바깥 폭 11.5초 + 0.5 · 몫 24 = 재증명 넷 × (12 − 6). 값을 바꾸려면 설계 재합의부터입니다.
#   대입이 워커 전체에서 1곳(그것이 최상위 문장)이 아니면 값을 읽지 않고 '(…)' 를 내 정확값 행도 FAIL 합니다 - 함수 안 다시 대입이 있는데 첫 대입만 읽어 헛통과하지 않게
$W_CONTRACT_SECONDS = 12
$REPROOF_ALLOWANCE_CONTRACT_SECONDS = 24
function Get-WorkerAssignmentsTo {
  # 워커 전체(함수 안 포함)에서 그 변수에 대입하는 문장들 - 범위 접두와 무관하게 셉니다($script:이름 도 같은 변수. VariablePath 의 접두 없는 이름 속성은 공개가 아니라
  #   UserPath 에서 범위 접두를 뗍니다)
  param([string]$VariableName)
  return @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left -is [System.Management.Automation.Language.VariableExpressionAst]) -and
        (([string]$node.Left.VariablePath.UserPath -replace '^(?:script|global|local|private):', '') -eq $VariableName) }, $true))
}
$settleAllAssignments = @(Get-WorkerAssignmentsTo 'memberFieldSettleSeconds')
$settleExactText = $(if (($settleAllAssignments.Count -eq 1) -and ($settleStatement.Count -eq 1)) { [string]$W } else { '(대입 전체 {0}곳 · 최상위 {1}곳 - 값을 읽지 않음)' -f $settleAllAssignments.Count, $settleStatement.Count })
Check-Equal ('§0 W 정확값 = {0} · 워커 전체 대입 1곳(함수 안 다시 대입 0) - 설계 v1.3 E5 계약값 (진리표는 캡처값으로 세므로 11 · 13 · 6 변이는 이 행이 잡음)' -f $W_CONTRACT_SECONDS) (
  '{0} · 전체 대입 {1}' -f $settleExactText, $settleAllAssignments.Count) ('{0} · 전체 대입 1' -f $W_CONTRACT_SECONDS)
$allowanceAllAssignments = @(Get-WorkerAssignmentsTo 'abyssReturnReproofAllowanceSeconds')
$allowanceStatement = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq '$abyssReturnReproofAllowanceSeconds') })
$allowanceCommands = $(if ($allowanceStatement.Count -eq 1) { @($allowanceStatement[0].Right.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true)).Count } else { -1 })
Check-Equal '§0 복귀 W 재증명 몫 $abyssReturnReproofAllowanceSeconds: 워커 전체 대입 1곳이 최상위 문장 · 오른쪽에 명령 0 (설정 · 함수를 거치지 않는 스크립트 상수 - configSchemaVersion 무관)' (
  '전체 {0} · 최상위 {1} · 명령 {2}' -f $allowanceAllAssignments.Count, $allowanceStatement.Count, $allowanceCommands) '전체 1 · 최상위 1 · 명령 0'
$allowanceExactText = '(대입 전체 {0}곳 · 최상위 {1}곳 · 명령 {2} - 값을 읽지 않음)' -f $allowanceAllAssignments.Count, $allowanceStatement.Count, $allowanceCommands
if (($allowanceAllAssignments.Count -eq 1) -and ($allowanceStatement.Count -eq 1) -and ($allowanceCommands -eq 0)) {
  try { $allowanceExactText = [string](Invoke-Expression ([string]$allowanceStatement[0].Right.Extent.Text)) } catch { $allowanceExactText = '(평가 실패: {0})' -f $_.Exception.Message }
}
Check-Equal ('§0 복귀 W 재증명 몫 정확값 = {0} (설계 v1.3 E6a 계약값 - 0 · 12 변이가 RED · 기본 예산 식은 test_abyss_screen_signatures 복귀연장 E6b 행)' -f $REPROOF_ALLOWANCE_CONTRACT_SECONDS) $allowanceExactText (
  [string]$REPROOF_ALLOWANCE_CONTRACT_SECONDS)
foreach ($functionName in ($PURE_FUNCTIONS + @('Step-AbyssFieldSettle'))) { if ($functionAsts.ContainsKey($functionName)) { Invoke-Expression ([string]$functionAsts[$functionName].Extent.Text) } }

# ── §1 걸음 진리표 (가상 시계) ──
$t0 = [datetime]'2026-11-28 00:00:00'
function Get-At { param([double]$Seconds) return $t0.AddSeconds($Seconds) }
function Format-Proof {
  param($Proof)
  if ($null -eq $Proof) { return 'null' }
  $sinceText = $(if ($null -eq $Proof.Since) { '-' } else { '{0:0.0}' -f ([datetime]$Proof.Since - $t0).TotalSeconds })
  return ('{0}/{1}/{2}/{3}' -f [int]$Proof.Count, [bool]$Proof.Confirmed, [bool]$Proof.NewlyConfirmed, $sinceText)
}
function Step-Proof {
  param($State, [string]$SampleState, [double]$Seconds)
  try { return (Step-AbyssClearFieldProof -State $State -SampleState $SampleState -SampleAt (Get-At $Seconds)) } catch { return @{ Since = $null; Count = -1; Confirmed = 'threw'; NewlyConfirmed = 'threw' } }
}
$p1 = Step-Proof $null 'field-candidate' 0
Check-Equal '§1 필드 후보 1표본 → 미확정 (Count/확정/새로 확정/Since)' (Format-Proof $p1) '1/False/False/0.0'
$p2 = Step-Proof $p1 'field-candidate' ($W - 1)
Check-Equal '§1 필드 후보 2표본 · W 전 → 미확정' (Format-Proof $p2) '2/False/False/0.0'
Check-Equal '§1 둘째 표본이 W - 0.1초 → 미확정' (Format-Proof (Step-Proof $p1 'field-candidate' ($W - 0.1))) '2/False/False/0.0'
Check-Equal '§1 둘째 표본이 W 정각 → 확정 · 새로 확정 (2표본 그리고 W - 정각 포함)' (Format-Proof (Step-Proof $p1 'field-candidate' $W)) '2/True/True/0.0'
Check-Equal '§1 첫 표본만 W 를 넘겨도 1표본이면 미확정 (그리고 - 또는이 아님)' (Format-Proof (Step-Proof $null 'field-candidate' ($W + 30))) ('1/False/False/{0:0.0}' -f ($W + 30))
$p3 = Step-Proof $p2 'field-candidate' $W
Check-Equal '§1 셋째 표본이 W 정각 → 확정 · 새로 확정' (Format-Proof $p3) '3/True/True/0.0'
$p4 = Step-Proof $p3 'field-candidate' ($W + 3)
Check-Equal '§1 확정 뒤 필드 후보는 다시 세지 않음 (Count 고정 · 새로 확정 아님)' (Format-Proof $p4) '3/True/False/0.0'
Check-Equal '§1 확정 유지 중 필드 후보 또 - 그대로' (Format-Proof (Step-Proof $p4 'field-candidate' ($W + 9))) '3/True/False/0.0'
Check-Equal '§1 확정 전 던전 안이 끊음' (Format-Proof (Step-Proof $p2 'inside' ($W - 0.5))) '0/False/False/-'
Check-Equal '§1 확정 전 미정이 끊음' (Format-Proof (Step-Proof $p2 'hud-undecided' ($W - 0.5))) '0/False/False/-'
$q1 = Step-Proof $p4 'hud-undecided' ($W + 10)
Check-Equal '§1 확정 → 미정 → 증명 없음 (확정 뒤에도 미정이 끊음)' (Format-Proof $q1) '0/False/False/-'
$q2 = Step-Proof $q1 'field-candidate' ($W + 11)
Check-Equal '§1 확정 → 미정 → 증명 없음 → 필드 후보 1 = 미확정' (Format-Proof $q2) ('1/False/False/{0:0.0}' -f ($W + 11))
Check-Equal '§1 확정 → 던전 안 → 증명 없음' (Format-Proof (Step-Proof $p4 'inside' ($W + 10))) '0/False/False/-'
$r1 = Step-Proof $q2 'field-candidate' ($W + 11 + $W - 0.5)
Check-Equal '§1 끊긴 뒤 다시: 2표본이어도 W 전이면 미확정' (Format-Proof $r1) ('2/False/False/{0:0.0}' -f ($W + 11))
$r2 = Step-Proof $r1 'field-candidate' ($W + 11 + $W)
Check-Equal '§1 끊긴 뒤 다시: 2표본 그리고 W 면 다시 확정 · 새로 확정' (Format-Proof $r2) ('3/True/True/{0:0.0}' -f ($W + 11))
Check-Equal '§1 2표본 뒤 W 가 지나도 다음 필드 후보 전에는 미확정 (마감은 상태의 Confirmed 만 읽음 - 다시 계산하지 않음)' ([bool]$p2.Confirmed) $false
Check-Equal '§1 무효 → 상태 그대로 · 새로 확정 거짓 (본문이 넘기지 않는 입력의 안전값)' (Format-Proof (Step-Proof $p3 'invalid' ($W + 1))) '3/True/False/0.0'
Check-Equal '§1 HUD 없음 → 상태 그대로' (Format-Proof (Step-Proof $p2 'no-hud' ($W + 1))) '2/False/False/0.0'
Check-Equal '§1 처음(상태 없음)에 무효 → 상태 없음' (Format-Proof (Step-Proof $null 'invalid' 0)) 'null'
Check-Equal '§1 처음(상태 없음)에 던전 안 → 빈 상태' (Format-Proof (Step-Proof $null 'inside' 0)) '0/False/False/-'
Check-Equal '§1 입력 상태를 바꾸지 않음 (앞 행들 뒤에도 p2 · p3 그대로)' ('{0} | {1}' -f (Format-Proof $p2), (Format-Proof $p3)) '2/False/False/0.0 | 3/True/True/0.0'

# ── §2 계측 진리표 (가상 시계 - 회전 시작 알림 · 표본 전달 · 닫기 · 글 만들기) ──
function New-Sample { param([string]$State, [string]$Reason = '', [string]$Text = '') return [pscustomobject]@{ State = $State; Reason = $Reason; Text = $Text } }
function Step-Turn { param($Metrics, [double]$Seconds) return (Step-AbyssClearFieldMetrics -Metrics $Metrics -TurnStartAt (Get-At $Seconds)) }
function Step-Sample {
  param($Metrics, [string]$State, [double]$Seconds, [string]$Text = '', [string]$Reason = '', $Proof = $null)
  return (Step-AbyssClearFieldMetrics -Metrics $Metrics -Sample (New-Sample -State $State -Reason $Reason -Text $Text) -SampleAt (Get-At $Seconds) -Proof $Proof)
}
function Get-MetricLines {
  param($Metrics, [double]$NowSeconds)
  try { return @(Format-AbyssClearFieldMetricsLines -Metrics (Complete-AbyssClearFieldMetrics -Metrics $Metrics -Now (Get-At $NowSeconds))) } catch { return @('threw') }
}
function Format-MetricLine1 {
  param([int]$MaxCount, [double]$MaxInner, [double]$MaxOuter, [int]$ProofCount, [double]$ProofSeconds, [int]$Confirms, [int]$Empty, [int]$Fragment, [int]$Timer, [int]$Inside)
  return ('[진단] 클리어 대기 위치 표본: 필드 후보 끊김 없는 연속 - 표본 수 최대 {0} · 안쪽 폭 최대 {1:0.0}초 · 바깥 폭 최대 {2:0.0}초 / 증명 규칙 최대 {3}표본 · {4:0.0}초 · 확정 {5}회 / 미정 {6}(빈 판독 {7} · 조각 {8} · 시계 {9}) · 던전 안 {10} (판정에 쓰지 않음)' -f `
    $MaxCount, $MaxInner, $MaxOuter, $ProofCount, $ProofSeconds, $Confirms, ($Empty + $Fragment + $Timer), $Empty, $Fragment, $Timer, $Inside)
}
function Format-MetricLine2 { param([int]$Count, [double]$Outer, [string]$First, [string]$Last) return ("[진단] 클리어 대기 위치 표본: 바깥 폭 최대 연속({0}표본 · {1:0.0}초) 첫 판독 '{2}' / 끝 판독 '{3}'" -f $Count, $Outer, $First, $Last) }

$emptyLines = @(Get-MetricLines -Metrics (New-AbyssClearFieldMetrics -StartAt $t0) -NowSeconds 5)
Check-Equal '§2 표본 없음: 줄 1개 · 모두 0' ('{0} | {1}' -f $emptyLines.Count, $emptyLines[0]) ('1 | ' + (Format-MetricLine1 0 0 0 0 0 0 0 0 0 0))

# 바깥 폭은 실제 오판 구간의 위쪽 한계(구현 리뷰 1/2 P2): 시작 = 직전 다른 회전의 시작(없으면 함수 시작) · 끝 = 직후 다른 관측 - 던전 안 · 미정 표본 시각,
#   표본 없는 회전이면 그 회전이 끝난 시각(다음 알림), 출구면 줄 시각
# 세 최대가 서로 다른 구간에서 남 - A = 3표본 · 안쪽 2초 · 바깥 4초 / B = 2표본 · 안쪽 5초 · 바깥 6초 / C = 2표본 · 안쪽 3초 · 바깥 7초 (설계 4.3)
$m = New-AbyssClearFieldMetrics -StartAt $t0
$m = Step-Turn $m 0                                                     # 회전 0 - 다른 회전(표본 없음)
$m = Step-Turn $m 1; $m = Step-Sample $m 'field-candidate' 1 'A1'      # A - 바깥 시작 = 회전 0 의 시작 0
$m = Step-Turn $m 2; $m = Step-Sample $m 'field-candidate' 2 'A2'
$m = Step-Turn $m 3; $m = Step-Sample $m 'field-candidate' 3 'A3'
$m = Step-Turn $m 3.5                                                   # 다른 회전(표본 없음)
$m = Step-Turn $m 4; $m = Step-Sample $m 'field-candidate' 4 'B1'      # 알림 4 = 그 회전의 끝 → A 바깥 4 - 0 = 4 · B 바깥 시작 3.5
$m = Step-Turn $m 9; $m = Step-Sample $m 'field-candidate' 9 'B2'      # B 안쪽 9 - 4 = 5
$m = Step-Turn $m 9.2                                                   # 다른 회전
$m = Step-Turn $m 9.5; $m = Step-Sample $m 'field-candidate' 9.5 'C1'  # 알림 9.5 → B 바깥 9.5 - 3.5 = 6 · C 바깥 시작 9.2
$m = Step-Turn $m 12.5; $m = Step-Sample $m 'field-candidate' 12.5 'C2' # C 안쪽 3
$abcLines = @(Get-MetricLines -Metrics $m -NowSeconds 16.2)            # 마지막 회전이 필드 후보 → 끝 = 줄 시각 → C 바깥 16.2 - 9.2 = 7
Check-Equal '§2 세 최대가 다른 구간(표본 수 3 = A · 안쪽 5 = B · 바깥 7 = C)' $abcLines[0] (Format-MetricLine1 3 5 7 0 0 0 0 0 0 0)
Check-Equal '§2 판독문 줄 = 2표본 이상 가운데 바깥 폭 최대 구간 C 의 첫 · 끝' ('{0} | {1}' -f $abcLines.Count, $abcLines[1]) ('2 | ' + (Format-MetricLine2 2 7 'C1' 'C2'))

# 바깥 폭이 같으면 먼저 닫힌 구간의 판독문
$m = New-AbyssClearFieldMetrics -StartAt $t0
$m = Step-Turn $m 0
$m = Step-Turn $m 1; $m = Step-Sample $m 'field-candidate' 1 'D1'      # D 바깥 시작 0
$m = Step-Turn $m 2; $m = Step-Sample $m 'field-candidate' 2 'D2'
$m = Step-Turn $m 2.5                                                   # 다른 회전
$m = Step-Turn $m 5; $m = Step-Sample $m 'field-candidate' 5 'E1'      # 알림 5 → D 바깥 5 - 0 = 5 · E 바깥 시작 2.5
$m = Step-Turn $m 6; $m = Step-Sample $m 'field-candidate' 6 'E2'
$m = Step-Turn $m 6.5                                                   # 다른 회전
$m = Step-Turn $m 7.5                                                   # 알림 7.5 → E 바깥 7.5 - 2.5 = 5
$tieLines = @(Get-MetricLines -Metrics $m -NowSeconds 12)
Check-Equal '§2 바깥 폭이 같으면 먼저 닫힌 구간(D)의 판독문' $tieLines[1] (Format-MetricLine2 2 5 'D1' 'D2')

# 열린 구간 닫기 ① 함수 시작부터 필드 후보 → 바깥 시작 = 함수 시작 · 마지막 회전이 필드 후보 → 끝 = 줄 시각
$m = New-AbyssClearFieldMetrics -StartAt $t0
$m = Step-Turn $m 0.5; $m = Step-Sample $m 'field-candidate' 0.5 'F1'
$m = Step-Turn $m 1.5; $m = Step-Sample $m 'field-candidate' 1.5 'F2'
$openLines = @(Get-MetricLines -Metrics $m -NowSeconds 3)
Check-Equal '§2 열린 구간 ①: 함수 시작부터 필드 후보 · 마지막 회전도 필드 후보 → 바깥 = 줄 시각 3 - 함수 시작 0' ('{0} | {1}' -f $openLines[0], $openLines[1]) `
  ('{0} | {1}' -f (Format-MetricLine1 2 1 3 0 0 0 0 0 0 0), (Format-MetricLine2 2 3 'F1' 'F2'))
# ② 알림 뒤 표본 없이 출구(클리어 문구 · 보상 등 필드 블록 앞 반환) → 출구를 정한 관측이 줄 시각 앞이므로 끝 = 줄 시각
$m = New-AbyssClearFieldMetrics -StartAt $t0
$m = Step-Turn $m 0.5
$m = Step-Turn $m 1; $m = Step-Sample $m 'field-candidate' 1 'G1'
$m = Step-Turn $m 2; $m = Step-Sample $m 'field-candidate' 2 'G2'
$m = Step-Turn $m 3
Check-Equal '§2 열린 구간 ②: 마지막 회전이 표본 없이 출구 → 바깥 끝 = 줄 시각 3.6 (회전 시작 3 이 아님 - 위쪽 한계) · 시작 0.5' @(Get-MetricLines -Metrics $m -NowSeconds 3.6)[1] (Format-MetricLine2 2 3.1 'G1' 'G2')
# ③ 마감 출구(회전 시작 알림 앞) - 직전 회전이 필드 후보 → 줄 시각
$m = New-AbyssClearFieldMetrics -StartAt $t0
$m = Step-Turn $m 0.5
$m = Step-Turn $m 1; $m = Step-Sample $m 'field-candidate' 1 'K1'
$m = Step-Turn $m 2; $m = Step-Sample $m 'field-candidate' 2 'K2'
Check-Equal '§2 열린 구간 ③: 마감 출구 · 직전 회전이 필드 후보 → 바깥 = 줄 시각 9 - 0.5' @(Get-MetricLines -Metrics $m -NowSeconds 9)[1] (Format-MetricLine2 2 8.5 'K1' 'K2')

# 던전 안 · 미정 표본은 그 표본 시각(직후 다른 관측)에서 구간을 닫고 사유별로 셈
$m = New-AbyssClearFieldMetrics -StartAt $t0
$m = Step-Turn $m 0.5
$m = Step-Turn $m 1; $m = Step-Sample $m 'field-candidate' 1 'H1'
$m = Step-Turn $m 2; $m = Step-Sample $m 'field-candidate' 2 'H2'
$m = Step-Turn $m 3; $m = Step-Sample $m 'hud-undecided' 3.5 '' 'empty'   # 표본 시각 3.5 에서 닫음 → 바깥 3.5 - 0.5 = 3
$m = Step-Turn $m 4; $m = Step-Sample $m 'hud-undecided' 4.2 '허상' 'fragment'
$m = Step-Turn $m 5; $m = Step-Sample $m 'hud-undecided' 5.1 '06:14' 'timer'
$m = Step-Turn $m 6; $m = Step-Sample $m 'inside' 6.1 '정박지클리어' 'keyword'
$m = Step-Turn $m 7; $m = Step-Sample $m 'hud-undecided' 7.1 '' 'empty'
$m = Step-Turn $m 8; $m = Step-Sample $m 'hud-undecided' 8.1 '10:42' 'timer'
$m = Step-Turn $m 9; $m = Step-Sample $m 'hud-undecided' 9.1 '09:58' 'timer'
$reasonLines = @(Get-MetricLines -Metrics $m -NowSeconds 10)
Check-Equal '§2 미정 · 던전 안 표본이 그 표본 시각에서 구간을 닫음(바깥 3.5 - 0.5 = 3) · 사유별 수를 따로(빈 판독 2 · 조각 1 · 시계 3 · 던전 안 1 - 서로 달라야 뒤바뀜이 드러남)' ('{0} | {1}' -f $reasonLines[0], $reasonLines[1]) `
  ('{0} | {1}' -f (Format-MetricLine1 2 1 3 0 0 0 2 1 3 1), (Format-MetricLine2 2 3 'H1' 'H2'))
# 판독문 줄 대상은 2표본 이상 연속만 - 바깥 폭이 더 넓은 1표본 연속이 뒤에 와도 2표본 연속의 판독문이 남음
$m = New-AbyssClearFieldMetrics -StartAt $t0
$m = Step-Turn $m 0.5
$m = Step-Turn $m 1; $m = Step-Sample $m 'field-candidate' 1 'N1'
$m = Step-Turn $m 2; $m = Step-Sample $m 'field-candidate' 2 'N2'
$m = Step-Turn $m 3                                                     # 다른 회전
$m = Step-Turn $m 4; $m = Step-Sample $m 'field-candidate' 4 'O1'      # 알림 4 → N 바깥 4 - 0.5 = 3.5 · O 바깥 시작 3
$m = Step-Turn $m 9
$onlyTwoLines = @(Get-MetricLines -Metrics $m -NowSeconds 10)          # O 1표본 · 바깥 10 - 3 = 7 (더 넓음)
Check-Equal '§2 판독문 줄 대상은 2표본 이상 연속만 (바깥 폭이 더 넓은 1표본 연속 O 가 뒤에 와도 N 의 판독문)' ('{0} | {1}' -f $onlyTwoLines.Count, $onlyTwoLines[1]) ('2 | ' + (Format-MetricLine2 2 3.5 'N1' 'N2'))
# 1표본 연속은 세 최대에는 들고 판독문 줄 대상은 아님
$m = New-AbyssClearFieldMetrics -StartAt $t0
$m = Step-Turn $m 0.5
$m = Step-Turn $m 1; $m = Step-Sample $m 'field-candidate' 1 'I1'
$m = Step-Turn $m 4
$singleLines = @(Get-MetricLines -Metrics $m -NowSeconds 6)
Check-Equal '§2 1표본 연속: 세 최대에 듦(바깥 = 줄 시각 6 - 0.5) · 판독문 줄 없음' ('{0} | {1}' -f $singleLines.Count, $singleLines[0]) ('1 | ' + (Format-MetricLine1 1 0 5.5 0 0 0 0 0 0 0))
# 다른 회전이 하나라도 끼면 끊김 (중립 회전 - 표본 없는 회전)
$m = New-AbyssClearFieldMetrics -StartAt $t0
$m = Step-Turn $m 0.5
$m = Step-Turn $m 1; $m = Step-Sample $m 'field-candidate' 1 'L1'
$m = Step-Turn $m 2                                                     # 중립 회전
$m = Step-Turn $m 3; $m = Step-Sample $m 'field-candidate' 3 'L2'      # 알림 3 → L1 바깥 3 - 0.5 = 2.5 · L2 바깥 시작 2
$m = Step-Turn $m 4
$neutralLines = @(Get-MetricLines -Metrics $m -NowSeconds 5)            # L2 바깥 5 - 2 = 3
Check-Equal '§2 중립 회전이 끼면 끊김 없는 연속이 끊김(1표본 둘 · 판독문 줄 없음 · 바깥 최대 = L2 의 3)' ('{0} | {1}' -f $neutralLines.Count, $neutralLines[0]) ('1 | ' + (Format-MetricLine1 1 0 3 0 0 0 0 0 0 0))

# 증명 규칙 최대 · 확정 수 · 증명 첫 표본 판독문
$m = New-AbyssClearFieldMetrics -StartAt $t0
$m = Step-Turn $m 0; $m = Step-Sample $m 'field-candidate' 0 'J1' '' @{ Since = (Get-At 0); Count = 1; Confirmed = $false; NewlyConfirmed = $false }
$firstAfterOne = [string]$m.ProofFirstText
$m = Step-Turn $m 1; $m = Step-Sample $m 'field-candidate' 1 'J2' '' @{ Since = (Get-At 0); Count = 2; Confirmed = $false; NewlyConfirmed = $false }
$firstAfterTwo = [string]$m.ProofFirstText
$m = Step-Turn $m 6; $m = Step-Sample $m 'field-candidate' 6 'J3' '' @{ Since = (Get-At 0); Count = 3; Confirmed = $true; NewlyConfirmed = $true }
$m = Step-Turn $m 6.5; $m = Step-Sample $m 'field-candidate' 6.5 'J3b' '' @{ Since = (Get-At 0); Count = 3; Confirmed = $true; NewlyConfirmed = $false }   # 확정 유지 중(Count 고정)
$m = Step-Turn $m 7; $m = Step-Sample $m 'inside' 7 'J4' 'keyword' @{ Since = $null; Count = 0; Confirmed = $false; NewlyConfirmed = $false }
$firstAfterInside = [string]$m.ProofFirstText
$m = Step-Turn $m 8; $m = Step-Sample $m 'field-candidate' 8 'J5' '' @{ Since = (Get-At 8); Count = 1; Confirmed = $false; NewlyConfirmed = $false }
Check-Equal '§2 증명 첫 표본 판독문: Count 1 이면 그 표본 · 2 면 그대로 · 0 이면 비움 · 다시 1 이면 새 표본' ('{0}|{1}|{2}|{3}' -f $firstAfterOne, $firstAfterTwo, $firstAfterInside, [string]$m.ProofFirstText) 'J1|J1||J5'
$proofLines = @(Get-MetricLines -Metrics $m -NowSeconds 9)
Check-Equal '§2 증명 규칙 최대 3표본 · 6초 · 확정 1회 (확정 순간까지의 값 - 확정 유지 중 표본 J3b 는 초도 확정 수도 늘리지 않음 · 연속 J1~J3b 4표본 · 안쪽 6.5 · 바깥 7 은 따로)' $proofLines[0] (Format-MetricLine1 4 6.5 7 3 6 1 0 0 0 1)

# 순수 - 입력 상태를 바꾸지 않음
$m0 = New-AbyssClearFieldMetrics -StartAt $t0
$m1 = Step-Turn $m0 1
$m2 = Step-Sample $m1 'field-candidate' 1 'P1'
$null = Complete-AbyssClearFieldMetrics -Metrics $m2 -Now (Get-At 5)
$null = Step-Sample $m2 'inside' 2 'P2' 'keyword'
Check-Equal '§2 순수: 알림 · 표본 · 닫기가 앞 상태를 바꾸지 않음(m0 알림 없음 · m1 구간 없음 · m2 구간 열림)' ('{0}|{1}|{2}' -f ($null -eq $m0.TurnStart), ($null -eq $m1.Run), ($null -ne $m2.Run)) 'True|True|True'

# 쓰기 함수 = 닫기(지금 시각) → 글 만들기 → 줄마다 Write-RunLog
$script:writtenLines = New-Object System.Collections.Generic.List[string]
function Write-RunLog { param([string]$Message) $script:writtenLines.Add($Message) }
if ($functionAsts.ContainsKey('Write-AbyssClearFieldMetrics')) { Invoke-Expression ([string]$functionAsts['Write-AbyssClearFieldMetrics'].Extent.Text) }
$m = New-AbyssClearFieldMetrics -StartAt $t0
$m = Step-Turn $m 0
$m = Step-Turn $m 1; $m = Step-Sample $m 'field-candidate' 1 'W1'
$m = Step-Turn $m 2; $m = Step-Sample $m 'field-candidate' 2 'W2'
$m = Step-Turn $m 3; $m = Step-Sample $m 'inside' 3.2 'W3' 'keyword'   # 던전 안 표본이 구간을 닫음 - 쓰기 함수의 지금 시각과 무관한 상태
try { Write-AbyssClearFieldMetrics -Metrics $m } catch { $script:writtenLines.Add('threw') }
Check-Equal '§2 쓰기 함수: 닫은 계측의 줄을 그대로 기록(구간이 닫힌 상태라 지금 시각과 무관)' ($script:writtenLines -join ' || ') (@(Get-MetricLines -Metrics $m -NowSeconds 99) -join ' || ')
# 구현 리뷰 2/2 P2: 열린 구간을 쓰기 함수가 닫아 글로 넘기는지 - 닫기 전 상태를 글 만들기에 넘기면 열린 2표본 연속이 사라져 줄 1개 · 표본 수 최대 0 (지금 시각과 무관한 두 값만 봄)
$script:writtenLines.Clear()
$m = New-AbyssClearFieldMetrics -StartAt $t0
$m = Step-Turn $m 0
$m = Step-Turn $m 1; $m = Step-Sample $m 'field-candidate' 1 'V1'
$m = Step-Turn $m 2; $m = Step-Sample $m 'field-candidate' 2 'V2'      # 열린 2표본 연속
try { Write-AbyssClearFieldMetrics -Metrics $m } catch { $script:writtenLines.Add('threw') }
Check-Equal '§2 쓰기 함수: 열린 연속을 닫은 상태로 글을 만듦 (줄 2개 · 표본 수 최대 2)' ('{0} | {1}' -f $script:writtenLines.Count, ([string]$script:writtenLines[0]).Contains('표본 수 최대 2 ')) '2 | True'

# ── §3 본문 구조 (Wait-ForDungeonClearScreen) ──
$watchAst = $functionAsts['Wait-ForDungeonClearScreen']
function Find-Commands { param($Root, [string]$Name) return @($Root.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq $Name) }, $true) | Sort-Object { $_.Extent.StartOffset }) }
function Get-StatementOf {
  # 명령이 든 가장 가까운 문장(StatementBlock · NamedBlock 의 원소)
  param($Node)
  $current = $Node
  while (($null -ne $current.Parent) -and -not (($current.Parent -is [System.Management.Automation.Language.StatementBlockAst]) -or ($current.Parent -is [System.Management.Automation.Language.NamedBlockAst]))) { $current = $current.Parent }
  return $current
}
function Get-NextStatement {
  param($Statement)
  $siblings = @($Statement.Parent.Statements)
  for ($index = 0; $index -lt $siblings.Count; $index++) { if ([object]::ReferenceEquals($siblings[$index], $Statement)) { if ($index + 1 -lt $siblings.Count) { return $siblings[$index + 1] } else { return $null } } }
  return $null
}
function Get-ConditionAncestors {
  # 노드를 감싼 if 절 조건(가까운 것부터) - while 머리까지
  param($Node)
  $conditions = New-Object System.Collections.Generic.List[string]
  $child = $Node
  $current = $Node.Parent
  while (($null -ne $current) -and ($current -isnot [System.Management.Automation.Language.WhileStatementAst])) {
    if ($current -is [System.Management.Automation.Language.IfStatementAst]) {
      $found = $false
      foreach ($clause in $current.Clauses) { if ([object]::ReferenceEquals($clause.Item2, $child)) { $conditions.Add([string]$clause.Item1.Extent.Text); $found = $true } }
      if (-not $found) { $conditions.Add('else') }
    }
    $child = $current
    $current = $current.Parent
  }
  return @($conditions)
}
function Format-CommandArguments {
  # -이름 값 목록을 '이름=값' 으로 (위치 인자는 '?=값')
  param($CommandAst)
  $parts = New-Object System.Collections.Generic.List[string]
  $elements = @($CommandAst.CommandElements)
  $index = 1
  while ($index -lt $elements.Count) {
    $element = $elements[$index]
    if ($element -is [System.Management.Automation.Language.CommandParameterAst]) {
      if ($null -ne $element.Argument) { $parts.Add(('{0}={1}' -f $element.ParameterName, $element.Argument.Extent.Text)); $index++; continue }
      if (($index + 1 -lt $elements.Count) -and ($elements[$index + 1] -isnot [System.Management.Automation.Language.CommandParameterAst])) { $parts.Add(('{0}={1}' -f $element.ParameterName, $elements[$index + 1].Extent.Text)); $index += 2; continue }
      $parts.Add(('{0}=' -f $element.ParameterName)); $index++; continue
    }
    $parts.Add(('?={0}' -f $element.Extent.Text)); $index++
  }
  return ($parts -join ' ')
}
function Get-AssignmentsTo {
  param($Root, [string]$VariableName)
  return @($Root.FindAll({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left -is [System.Management.Automation.Language.VariableExpressionAst]) -and ([string]$node.Left.VariablePath.UserPath -eq $VariableName) }, $true) | Sort-Object { $_.Extent.StartOffset })
}

if ($null -eq $watchAst) { Check-Equal '§3 Wait-ForDungeonClearScreen 있음' $false $true; Check-Equal '끝: 이 줄 앞까지 돈 행 수' $script:rowCount 0; exit $fails }
$whileAst = @($watchAst.Body.FindAll({ param($node) $node -is [System.Management.Automation.Language.WhileStatementAst] }, $false) | Where-Object { [object]::ReferenceEquals((Get-StatementOf $_).Parent, $watchAst.Body.EndBlock) })[0]
$GUARD1 = '-not $script:screenCaptureFailing -and (Test-HomeEndEscHud -Game $Game)'
$GUARD2 = '-not $script:screenCaptureFailing -and $script:captureFailSerial -eq $fieldSerial'
$ABYSS_BLOCK = '-not $DungeonMode'

$classifyCalls = Find-Commands $watchAst 'Resolve-AbyssLocationSample'
Check-Equal '§3 분류 호출 1곳' $classifyCalls.Count 1
$stepCalls = Find-Commands $watchAst 'Step-AbyssClearFieldProof'
Check-Equal '§3 걸음 호출 1곳' $stepCalls.Count 1
$metricStepCalls = Find-Commands $watchAst 'Step-AbyssClearFieldMetrics'
Check-Equal '§3 계측 누적 호출 2곳(회전 시작 알림 · 표본 전달)' $metricStepCalls.Count 2
if (($classifyCalls.Count -eq 1) -and ($stepCalls.Count -eq 1) -and ($metricStepCalls.Count -eq 2)) {
  $sampleMetricCall = @($metricStepCalls | Where-Object { (Format-CommandArguments $_) -match 'Sample=' })[0]
  $turnMetricCall = @($metricStepCalls | Where-Object { (Format-CommandArguments $_) -match 'TurnStartAt=' })[0]
  Check-Equal '§3 분류 인자 넷과 값 (-Valid · -HudVisible 은 리터럴 참 - 두 가드가 이미 세운 가지 · 빠뜨리면 기본값 거짓으로 조용히 invalid · no-hud)' (Format-CommandArguments $classifyCalls[0]) `
    'Valid=$true HudVisible=$true InDungeonQuest=$questNow TrackerText=$clearTrackerText'
  Check-Equal '§3 걸음 인자 셋 (직전 증명 상태 · 그 분류 결과의 State · 일련번호 줄에서 잡은 시각)' (Format-CommandArguments $stepCalls[0]) 'State=$clearFieldProof SampleState=$clearFieldSample.State SampleAt=$fieldSampleAt'
  Check-Equal '§3 표본 전달 인자 (직전 누적 · 그 회전 분류 결과 · 걸음과 같은 시각 · 걸음 결과)' (Format-CommandArguments $sampleMetricCall) 'Metrics=$clearFieldMetrics Sample=$clearFieldSample SampleAt=$fieldSampleAt Proof=$clearFieldProof'
  Check-Equal '§3 회전 시작 알림 인자' (Format-CommandArguments $turnMetricCall) 'Metrics=$clearFieldMetrics TurnStartAt=(Get-Date)'
  $classifyStatement = Get-StatementOf $classifyCalls[0]
  $stepStatement = Get-StatementOf $stepCalls[0]
  $sampleStatement = Get-StatementOf $sampleMetricCall
  $turnStatement = Get-StatementOf $turnMetricCall
  Check-Equal '§3 세 호출은 대입문 (분류 결과 · 증명 상태 · 누적 상태 변수에)' ('{0} | {1} | {2}' -f $classifyStatement.Left.Extent.Text, $stepStatement.Left.Extent.Text, $sampleStatement.Left.Extent.Text) '$clearFieldSample | $clearFieldProof | $clearFieldMetrics'
  Check-Equal '§3 알림도 누적 상태 변수에 대입' $turnStatement.Left.Extent.Text '$clearFieldMetrics'
  $expectedAncestors = (@($GUARD2, $GUARD1, $ABYSS_BLOCK) -join ' / ')
  Check-Equal '§3 분류 호출의 조건 조상 = 필드 블록 두 가드 · 어비스 블록뿐 (다른 if 안이면 던전 안 · 미정이 증명을 못 끊음)' ((Get-ConditionAncestors $classifyCalls[0]) -join ' / ') $expectedAncestors
  Check-Equal '§3 걸음 호출의 조건 조상 = 같음' ((Get-ConditionAncestors $stepCalls[0]) -join ' / ') $expectedAncestors
  Check-Equal '§3 표본 전달의 조건 조상 = 같음' ((Get-ConditionAncestors $sampleMetricCall) -join ' / ') $expectedAncestors
  $guardBodyStatements = @($classifyStatement.Parent.Statements)
  $orderText = '{0}<{1}<{2}' -f [array]::IndexOf($guardBodyStatements, $classifyStatement), [array]::IndexOf($guardBodyStatements, $stepStatement), [array]::IndexOf($guardBodyStatements, $sampleStatement)
  Check-Equal '§3 가드 안 차례: 분류 → 걸음 → 표본 전달 (같은 블록의 첫 세 문장)' $orderText '0<1<2'
  Check-Equal '§3 회전 시작 알림은 어비스 조건 안 한 문장' ((Get-ConditionAncestors $turnMetricCall) -join ' / ') $ABYSS_BLOCK
  $turnIf = $turnStatement.Parent.Parent
  $loopStatements = @($whileAst.Body.Statements)
  $turnIfIndex = [array]::IndexOf($loopStatements, $turnIf)
  Check-Equal '§3 알림 자리: 마감 if 바로 뒤 · $pollCounter++ 바로 앞' ('{0} | {1}' -f $(if ($turnIfIndex -gt 0) { $loopStatements[$turnIfIndex - 1].Extent.Text.Split("`n")[0].Trim() } else { '없음' }), $(if (($turnIfIndex -ge 0) -and ($turnIfIndex + 1 -lt $loopStatements.Count)) { $loopStatements[$turnIfIndex + 1].Extent.Text.Trim() } else { '없음' })) `
    'if ((Get-Date) -ge $deadline) { | $pollCounter++'
}
$settleInProof = @($(if ($functionAsts.ContainsKey('Step-AbyssClearFieldProof')) { Find-Commands $functionAsts['Step-AbyssClearFieldProof'] 'Step-AbyssFieldSettle' }) | ForEach-Object { Format-CommandArguments $_ })
Check-Equal '§3 걸음 함수가 감싸는 Step-AbyssFieldSettle 호출 1곳 · W 는 상수 이름 그대로 (숫자를 박으면 값이 같아도 상수와 갈라짐 - 다른 두 자리와 같은 상수)' ($settleInProof -join ' ¦ ') 'State=$State IsFieldSample=$true TurnStart=$SampleAt SettleSeconds=$memberFieldSettleSeconds'
$guard1Ifs = @($watchAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ($node.Clauses[0].Item1.Extent.Text -eq $GUARD1) }, $true))
Check-Equal '§3 첫 가드(HUD 판정 호출을 조건 안에 그대로 담음) 1곳' $guard1Ifs.Count 1
if ($guard1Ifs.Count -eq 1) {
  $guard1Body = @($guard1Ifs[0].Clauses[0].Item2.Statements)
  Check-Equal '§3 첫 가드 안 첫 두 문장: 추적기 판독 · 그 바로 뒤 지역값 (분류 입력 계약 - 다른 판독이 끼기 전)' ('{0} | {1}' -f $guard1Body[0].Extent.Text, $guard1Body[1].Extent.Text) `
    '$questNow = Test-InDungeonQuest -Game $Game | $clearTrackerText = [string]$script:lastQuestTrackerText'
  Check-Equal '§3 첫 가드 셋째 문장 = 둘째 가드' $guard1Body[2].Clauses[0].Item1.Extent.Text $GUARD2
  $serialStatement = Get-StatementOf $guard1Ifs[0]
  $serialPrevious = @($serialStatement.Parent.Statements)[[array]::IndexOf(@($serialStatement.Parent.Statements), $serialStatement) - 1]
  Check-Equal '§3 표본 시각은 일련번호 줄에서 (첫 가드 바로 앞 두 문장이 같은 줄)' $(if ($null -ne $serialPrevious) { ('{0} | {1}' -f @($serialStatement.Parent.Statements)[[array]::IndexOf(@($serialStatement.Parent.Statements), $serialStatement) - 2].Extent.Text, $serialPrevious.Extent.Text) + ' | 같은 줄 ' + (@($serialStatement.Parent.Statements)[[array]::IndexOf(@($serialStatement.Parent.Statements), $serialStatement) - 2].Extent.StartLineNumber -eq $serialPrevious.Extent.StartLineNumber) } else { '없음' }) `
    '$fieldSerial = $script:captureFailSerial | $fieldSampleAt = Get-Date | 같은 줄 True'
}
$proofWrites = Get-AssignmentsTo $watchAst 'clearFieldProof'
Check-Equal '§3 증명 상태를 쓰는 대입문 = 머리 초기화 1 + 가드 안 걸음 1 (회전 서두 · HUD 없는 회전에서 비우지 않음)' ('{0} | {1}' -f $proofWrites.Count, (@($proofWrites | ForEach-Object { $_.Right.Extent.Text.Split(' ')[0] }) -join ', ')) '2 | $null, Step-AbyssClearFieldProof'
$metricWrites = Get-AssignmentsTo $watchAst 'clearFieldMetrics'
Check-Equal '§3 누적 상태를 쓰는 대입문 = 머리 초기화 1 + 알림 1 + 표본 전달 1' ('{0} | {1}' -f $metricWrites.Count, (@($metricWrites | ForEach-Object { $_.Right.Extent.Text.Split(' ')[0] }) -join ', ')) '3 | New-AbyssClearFieldMetrics, Step-AbyssClearFieldMetrics, Step-AbyssClearFieldMetrics'
$whileStart = $(if ($null -ne $whileAst) { $whileAst.Extent.StartOffset } else { 0 })
$initsBeforeWhile = @(@($proofWrites + $metricWrites) | Where-Object { $_.Extent.StartOffset -lt $whileStart } | ForEach-Object { $_.Left.Extent.Text })
Check-Equal '§3 두 상태의 초기화는 while 앞 (파티원 경로의 동적 범위 - 부르는 쪽 값이 새지 않음)' ($initsBeforeWhile -join ', ') '$clearFieldProof, $clearFieldMetrics'
# 구현 리뷰 2/2 P2: 계측 초기화가 함수 시작 시각을 넘기는지(빠뜨리거나 다른 시각이면 첫 구간의 바깥 시작이 깨짐 - §2 는 시작 시각을 직접 넘겨 못 봄)
$metricInit = @($metricWrites | Where-Object { $_.Extent.StartOffset -lt $whileStart })
Check-Equal '§3 계측 초기화 = 함수 시작 시각을 넘김' $(if ($metricInit.Count -eq 1) { $metricInit[0].Extent.Text } else { '없음 또는 여럿' }) '$clearFieldMetrics = New-AbyssClearFieldMetrics -StartAt (Get-Date)'
# 구현 리뷰 2/2 P2: 첫 확정 1회 플래그 - while 앞 거짓 초기화(참이면 첫 확정 줄 · 진단 그림이 영영 안 나옴)와 블록 안 참 대입 둘뿐 · 패널 창 첫 확정 줄이 그 블록 안
$loggedWrites = Get-AssignmentsTo $watchAst 'clearFieldProofLogged'
# 확인 라운드 P2: 참 대입은 자리까지 - 첫 확정 if 안(조건 조상 = 첫 확정 조건 · 두 가드 · 어비스 블록)이어야 함. if 앞으로 옮기면 조건이 늘 거짓이 돼 첫 확정 줄이 영영 안 나옴
Check-Equal '§3 첫 확정 1회 플래그 쓰기 = while 앞 거짓 초기화 1 + 첫 확정 블록 안 참 1 (참 대입의 조건 조상까지)' ((@($loggedWrites | ForEach-Object {
      if ($_.Extent.StartOffset -lt $whileStart) { '앞:{0}' -f $_.Right.Extent.Text } else { '안:{0}@{1}' -f $_.Right.Extent.Text, ((Get-ConditionAncestors $_) -join ' / ') } })) -join ', ') `
  ('앞:$false, 안:$true@' + (@('$clearFieldProof.NewlyConfirmed -and -not $clearFieldProofLogged', $GUARD2, $GUARD1, $ABYSS_BLOCK) -join ' / '))
$confirmLogCalls = @(Find-Commands $watchAst 'Write-RunLog' | Where-Object { $_.Extent.Text -match '클리어 대기 중 필드 상태 확인\(' })
Check-Equal '§3 첫 확정 줄(패널 창에 보임) 1곳 · 첫 확정 블록 안' ('{0} | {1}' -f $confirmLogCalls.Count, $(if ($confirmLogCalls.Count -eq 1) { (Get-ConditionAncestors $confirmLogCalls[0]) -join ' / ' } else { '' })) `
  ('1 | ' + (@('$clearFieldProof.NewlyConfirmed -and -not $clearFieldProofLogged', $GUARD2, $GUARD1, $ABYSS_BLOCK) -join ' / '))
$writeCalls = Find-Commands $watchAst 'Write-AbyssClearFieldMetrics'
$exitTexts = foreach ($writeCall in $writeCalls) {
  $writeStatement = Get-StatementOf $writeCall
  $prefix = ''
  $holder = $writeStatement
  if (($writeStatement.Parent.Statements.Count -eq 1) -and ($writeStatement.Parent.Parent -is [System.Management.Automation.Language.IfStatementAst]) -and ($writeStatement.Parent.Parent.Clauses[0].Item1.Extent.Text -eq $ABYSS_BLOCK)) {
    $prefix = 'guarded:'
    $holder = $writeStatement.Parent.Parent
  }
  $nextStatement = Get-NextStatement $holder
  '{0}{1}{2}' -f $prefix, (Format-CommandArguments $writeCall), $(if ($null -ne $nextStatement) { ' → ' + $nextStatement.Extent.Text.Trim() } else { ' → 없음' })
}
# 2026-12-05 사망퇴장_파티클리어 설계 v1 2.3 · 6.3: 사망 퇴장 호출부 두 곳(끝 둘)은 헬퍼 결과를 대입한 뒤 'left' · 'clear' · 'reward'(퇴장 대기 중 파티 클리어)를 같은 모양으로
#   돌려줘 출구가 return $deathExitOutcome 입니다 (개수 8 · 행 수 그대로 - 호출부 모양 · 통과 목록은 test_revive_state_machine ⑩ · ⑬ · R-NC1 이 맡음)
Check-Equal '§3 계측 출구 8곳: 같은 누적 상태를 넘기고 바로 다음 문장이 출구 (던전과 함께 쓰는 clear · 마감 throw 는 어비스 조건 안 · 사망 퇴장 두 곳은 헬퍼 결과 그대로)' (@($exitTexts) -join ' ¦ ') (@(
    "Metrics=`$clearFieldMetrics → exit 4",
    "guarded:Metrics=`$clearFieldMetrics → throw '던전 클리어 화면 감지 대기 시간이 초과됐습니다.'",
    "guarded:Metrics=`$clearFieldMetrics → return 'clear'",
    "Metrics=`$clearFieldMetrics → return `$memberExit",
    "Metrics=`$clearFieldMetrics → return 'member-reward'",
    "Metrics=`$clearFieldMetrics → return 'reward'",
    "Metrics=`$clearFieldMetrics → return `$deathExitOutcome",
    "Metrics=`$clearFieldMetrics → return `$deathExitOutcome") -join ' ¦ ')
$writerAst = $functionAsts['Write-AbyssClearFieldMetrics']
$writerCommands = $(if ($null -ne $writerAst) { @($writerAst.Body.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true) | Sort-Object { $_.Extent.StartOffset } | ForEach-Object { $_.GetCommandName() }) -join ', ' } else { '없음' })
Check-Equal '§3 쓰기 함수 본문 = 닫기(지금 시각) → 글 만들기 → 줄마다 기록' $writerCommands 'Complete-AbyssClearFieldMetrics, Get-Date, Format-AbyssClearFieldMetricsLines, Write-RunLog'
# 구현 리뷰 2/2 P2: 명령 이름 차례만으로는 닫기 전 상태를 글 만들기에 넘기는 꼴을 못 봄 - 두 문장의 자료 흐름(닫은 결과 변수 → 글 만들기 인자 · 반복 변수 → 기록)을 글자째
$writerFlow = $(if ($null -ne $writerAst) { (@($writerAst.Body.EndBlock.Statements) | ForEach-Object { $_.Extent.Text -replace '\s+', ' ' }) -join ' ¦ ' } else { '없음' })
Check-Equal '§3 쓰기 함수 본문 두 문장: 닫은 결과를 받아 그 값을 글 만들기에 넘기고 반복 변수를 기록' $writerFlow `
  '$closedMetrics = Complete-AbyssClearFieldMetrics -Metrics $Metrics -Now (Get-Date) ¦ foreach ($metricLine in @(Format-AbyssClearFieldMetricsLines -Metrics $closedMetrics)) { Write-RunLog $metricLine }'
$oldReferences = @($watchAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.VariableExpressionAst]) -and (@('fieldStreak', 'fieldSeen') -contains [string]$node.VariablePath.UserPath) }, $true))
Check-Equal '§3 옛 변수 $fieldStreak · $fieldSeen 참조 0 (파티원 D 에도 같은 이름이 있어 남으면 동적 범위로 D 값을 읽음)' $oldReferences.Count 0
$deadlineClauses = @($watchAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ($node.Clauses[0].Item1.Extent.Text -eq '(Get-Date) -ge $deadline') }, $true))
$fieldClause = $(if ($deadlineClauses.Count -ge 1) { @($deadlineClauses[0].Clauses[0].Item2.Statements[0].Clauses | Where-Object { $_.Item1.Extent.Text -match 'ambiguousOverlaySeen' } | ForEach-Object { $_.Item1.Extent.Text }) -join ' ¦ ' } else { '없음' })
Check-Equal '§3 마감 사슬의 필드 절 = 오버레이 래치 또는 증명의 Confirmed (마감 때 다시 계산하지 않음)' $fieldClause '$ambiguousOverlaySeen -or $clearFieldProof.Confirmed'
$firstConfirmIfs = @($watchAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ($node.Clauses[0].Item1.Extent.Text -eq '$clearFieldProof.NewlyConfirmed -and -not $clearFieldProofLogged') }, $true))
Check-Equal '§3 첫 확정 블록 1곳 (새로 확정 그리고 아직 안 남김)' $firstConfirmIfs.Count 1
if ($firstConfirmIfs.Count -eq 1) {
  $confirmBody = @($firstConfirmIfs[0].Clauses[0].Item2.Statements)
  Check-Equal '§3 첫 확정 블록 첫 문장이 호출당 1회 플래그' $confirmBody[0].Extent.Text '$clearFieldProofLogged = $true'
  $diagCalls = @(Find-Commands $firstConfirmIfs[0] 'Write-LifeDiagnostics' | ForEach-Object { Format-CommandArguments $_ })
  Check-Equal '§3 첫 확정 진단 그림 1회 (문맥 이름 그대로 - 09-22 진단 이력과 이어짐)' ($diagCalls -join ' ¦ ') "Game=`$Game Context='어비스 클리어 대기 필드 판정' CaptureOnly="
  Check-Equal '§3 첫 확정 블록의 조건 조상 = 두 가드 · 어비스 블록 (그 회전의 표본으로만)' ((Get-ConditionAncestors $firstConfirmIfs[0]) -join ' / ') (@($GUARD2, $GUARD1, $ABYSS_BLOCK) -join ' / ')
}
$trackerRereads = @(Find-Commands $watchAst 'Get-GameRegionOcrText' | Where-Object { $_.Extent.Text -match 'rgQuestTracker' })
Check-Equal '§3 클리어 감시 안 추적기 직접 재판독 0 (분류 입력은 같은 회전의 지역값 - 판독을 늘리지 않음)' $trackerRereads.Count 0
$diagnosticWrites = @(Find-Commands $watchAst 'Write-LifeDiagnostics' | ForEach-Object { Format-CommandArguments $_ } | Where-Object { $_ -match '필드 판정' })
Check-Equal '§3 필드 판정 진단 그림을 부르는 자리는 첫 확정 블록 하나' $diagnosticWrites.Count 1

# ── §4 판독이 여럿인 세 판정(결과 단추 · 보상 화면 · 고르는 화면 오버레이)은 한 번에 읽은 것으로만 정함 (2026-12-27 '다른 창' 설계 나18) ──
# 앞 판독은 기다리기 앞의 화면이고 HUD 판독은 기다린 뒤의 화면일 수 있음. 화면이 안 찍힌 HUD 판독은 'HUD 없음' 으로 읽힘. 판독 번호가 바뀐 바퀴는 정하지 않고 다음 바퀴가 새로 읽음.
# 워커 문장을 문법 나무에서 그대로 잘라 두 바퀴 돌림 - 끼어드는 일은 첫 바퀴에만 있어 둘째 바퀴는 정해야 함
$dungeonResultIfs = @($whileAst.Body.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.IfStatementAst]) -and $_.Clauses[0].Item1.Extent.Text.StartsWith('$FindResultButton -and') })
$abyssPanelIfs = @($whileAst.Body.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.IfStatementAst]) -and ($_.Clauses[0].Item1.Extent.Text -eq $ABYSS_BLOCK) -and $_.Extent.Text.Contains('$panelSerial = $script:captureFailSerial') })
$abyssCutText = ''
if ($abyssPanelIfs.Count -eq 1) {
  $abyssPanelStatements = @($abyssPanelIfs[0].Clauses[0].Item2.Statements)
  $abyssCutFirst = @($abyssPanelStatements | Where-Object { $_.Extent.Text -eq '$panelSerial = $script:captureFailSerial' })
  $abyssCutLast = @($abyssPanelStatements | Where-Object { ($_ -is [System.Management.Automation.Language.IfStatementAst]) -and ($_.Clauses[0].Item1.Extent.Text -eq 'Test-AbyssSelectionScreen -Game $Game') })
  if (($abyssCutFirst.Count -eq 1) -and ($abyssCutLast.Count -eq 1)) {
    $workerText = [IO.File]::ReadAllText($workerPath)
    $abyssCutText = $workerText.Substring($abyssCutFirst[0].Extent.StartOffset, $abyssCutLast[0].Extent.EndOffset - $abyssCutFirst[0].Extent.StartOffset)
  }
}
# 파티원의 두 판정(접힌 준비 패널 · 파티원 보상)은 바퀴 머리에서 읽은 하단 글과 뒤에 읽은 HUD 를 함께 씀 → 하단 판독부터 자름 (2026-12-27 구현 리뷰)
$bottomReads = @($whileAst.Body.Statements | Where-Object { $_.Extent.Text -ceq '$clearPromptDetected = Test-DungeonClearPrompt -Game $Game' })
$memberCutText = ''
if (($bottomReads.Count -eq 1) -and ($abyssCutText.Length -gt 1000)) {
  $memberCutText = $workerText.Substring($bottomReads[0].Extent.StartOffset, $abyssPanelIfs[0].Extent.StartOffset - $bottomReads[0].Extent.StartOffset) + $abyssCutText
}
Check-Equal '§4 잘라 낸 조각: 결과 단추 if 1곳 · 어비스 조각(패널 번호 ~ 고르는 화면 if) 있음 · 하단 판독부터의 조각 있음' ('{0}/{1}/{2}' -f $dungeonResultIfs.Count, ($abyssCutText.Length -gt 1000), ($memberCutText.Length -gt $abyssCutText.Length)) '1/True/True'
if (($dungeonResultIfs.Count -eq 1) -and ($abyssCutText.Length -gt 1000) -and ($memberCutText.Length -gt 0)) {
  & {
    # 'next' 까지 가면 아무것도 안 정한 것. 'reward' 는 돌려준 값, 'continue' 는 그 바퀴를 거기서 끝낸 것(오버레이로 봄)
    $dungeonTurn = [scriptblock]::Create("do {`n" + $dungeonResultIfs[0].Extent.Text + "`n'next'`n} while (`$false)")
    $abyssTurn = [scriptblock]::Create("do {`n" + $abyssCutText + "`n'next'`n} while (`$false)")
    $memberTurn = [scriptblock]::Create("do {`n" + $memberCutText + "`n'next'`n} while (`$false)")
    function Read-ClearCaseItem {
      # 판독 하나. 첫 바퀴의 그 판독에 끼어드는 일: wait = 다른 창이 걷히기를 기다린 뒤 읽음(판독 번호만 오름) / lost = 화면이 안 찍힘(두 번호 · 표시 · 없음으로 읽힘) / healed = 안 찍혔다가 그 판독 안에서 돌아옴(두 번호)
      param([string]$Kind, $Value, $WhenLost)
      $script:clearReads += $Kind
      $fault = $(if (($script:clearTurn -eq 1) -and ($script:clearFaultAt -eq $Kind)) { $script:clearFault } else { '' })
      $script:screenCaptureFailing = $false
      if ($fault -eq 'wait') { $script:captureFailSerial++; $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 20000 }
      if (($fault -eq 'lost') -or ($fault -eq 'healed')) { $script:captureFailSerial++; $script:captureLossSerial++ }
      if ($fault -eq 'lost') { $script:screenCaptureFailing = $true; return $WhenLost }
      return $Value
    }
    function Get-AbyssPanelKind { param($Game) return (Read-ClearCaseItem 'panel' 'none' 'none') }
    function Test-ExitButton { param($Game) return (Read-ClearCaseItem 'exit' ($script:clearScreen -eq 'reward') $false) }
    function Test-AbyssSelectionScreen { param($Game) return (Read-ClearCaseItem 'selection' ($script:clearScreen -eq 'overlay') $false) }
    function Test-HomeEndEscHud { param($Game) return (Read-ClearCaseItem 'hud' $false $false) }
    foreach ($textJudge in 'Test-AbyssEntryWaitingText', 'Test-AbyssMemberRewardText', 'Resolve-AbyssMemberClearWaitExit') { . ([scriptblock]::Create($functionAsts[$textJudge].Extent.Text)) }   # 글 판정은 원문 (하단 글이 빈 행에서는 늘 거짓)
    function Test-DungeonClearPrompt {
      # 원문처럼 하단 글과 그때의 판독 번호를 함께 적은 뒤, 클리어 문구가 아니면 점수표를 한 번 더 읽음
      param($Game)
      $script:lastClearPromptText = [string](Read-ClearCaseItem 'bottom' $script:clearBottom '')
      $script:lastClearPromptSerial = [int]$script:captureFailSerial
      [void](Read-ClearCaseItem 'score' '' '')
      return $false
    }
    function Close-QuestRewardScreen { param($Game, $LogPrefix, $BottomText) return $false }
    function Close-NetworkUnstablePopup { param($Game, $LogPrefix) return [bool](Read-ClearCaseItem 'network' $false $false) }
    function Write-AbyssClearFieldMetrics { param($Metrics) }
    function Write-RunLog { param([string]$Message) }
    function Start-Sleep { param([int]$Milliseconds, [int]$Seconds) }
    function Invoke-ClearTurns {
      # Bottom 이 있으면 파티원의 바퀴 (하단 판독부터)
      param([string]$Screen, [string]$FaultAt = '', [string]$Fault = '', [string]$Bottom = '')
      $Game = $null; $MemberMode = [bool]$Bottom; $script:clearBottom = $Bottom; $DungeonMode = $false; $pollCounter = 2; $clearFieldMetrics = $null; $panelLoggedKinds = @{}; $ambiguousOverlaySeen = $false; $ambiguousLogged = $false
      $script:contentTag = '[던전]'; $script:lastClearPromptText = ''; $script:lastClearPromptSerial = -1; $script:clearScreen = $Screen; $script:clearFaultAt = $FaultAt; $script:clearFault = $Fault
      $script:screenCaptureFailing = $false; $script:captureFailSerial = 7; $script:captureLossSerial = 3; $script:userYieldTotalMs = [double]5000; $script:clearReads = @()
      $FindResultButton = $(if ($Bottom) { $null } else { { Read-ClearCaseItem 'button' $true $false } })
      $turnResults = foreach ($turnNumber in 1, 2) {
        $script:clearTurn = $turnNumber
        $script:screenCaptureFailing = $false   # 화면이 끊긴 채면 다음 바퀴 앞의 판독이 되살림
        $turnOutput = $(if ($Screen -eq 'result') { . $dungeonTurn } elseif ($Bottom) { . $memberTurn } else { . $abyssTurn })
        '{0}{1}' -f $(if ($null -eq $turnOutput) { 'continue' } else { $turnOutput }), $(if ($ambiguousOverlaySeen) { '(오버레이)' } else { '' })
      }
      return ($turnResults -join ' → ')
    }
    Check-Equal '§4 던전 결과 단추: 그냥 보이면 첫 바퀴에 정함' (Invoke-ClearTurns 'result') 'reward → reward'
    foreach ($clearCase in @(@('button', 'wait', '단추를 읽는 사이 기다림'), @('hud', 'wait', 'HUD 를 읽는 사이 기다림'), @('hud', 'lost', 'HUD 판독에서 화면이 안 찍힘'), @('hud', 'healed', 'HUD 판독 안에서 끊겼다 돌아옴'))) {
      Check-Equal "§4 던전 결과 단추: $($clearCase[2]) → 그 바퀴는 안 정하고 다음 바퀴에 정함" (Invoke-ClearTurns 'result' $clearCase[0] $clearCase[1]) 'next → reward'
    }
    Check-Equal '§4 보상 화면: 그냥 보이면 첫 바퀴에 정함' (Invoke-ClearTurns 'reward') 'reward → reward'
    foreach ($clearCase in @(@('panel', 'wait', '패널을 읽는 사이 기다림'), @('exit', 'wait', "'나가기' 를 읽는 사이 기다림"), @('hud', 'wait', 'HUD 를 읽는 사이 기다림'), @('hud', 'lost', 'HUD 판독에서 화면이 안 찍힘'), @('hud', 'healed', 'HUD 판독 안에서 끊겼다 돌아옴'))) {
      Check-Equal "§4 보상 화면: $($clearCase[2]) → 그 바퀴는 안 정하고 다음 바퀴에 정함" (Invoke-ClearTurns 'reward' $clearCase[0] $clearCase[1]) 'next → reward'
    }
    Check-Equal '§4 고르는 화면 오버레이: 그냥 보이면 첫 바퀴에 표시를 세우고 바퀴를 끝냄' (Invoke-ClearTurns 'overlay') 'continue(오버레이) → continue(오버레이)'
    foreach ($clearCase in @(@('panel', 'wait', '패널을 읽는 사이 기다림'), @('selection', 'wait', '고르는 화면을 읽는 사이 기다림'), @('hud', 'wait', 'HUD 를 읽는 사이 기다림'), @('hud', 'lost', 'HUD 판독에서 화면이 안 찍힘'), @('hud', 'healed', 'HUD 판독 안에서 끊겼다 돌아옴'))) {
      Check-Equal "§4 고르는 화면 오버레이: $($clearCase[2]) → 그 바퀴에는 표시를 안 세우고 다음 바퀴에 세움" (Invoke-ClearTurns 'overlay' $clearCase[0] $clearCase[1]) 'next → continue(오버레이)'
    }
    foreach ($memberCase in @(@{ Name = '접힌 준비 패널'; Bottom = '아이템을누르면상세정보를수있습니다나가기입장대기중'; Want = 'entry-waiting' }, @{ Name = '파티원 보상 화면'; Bottom = '아이템을누르면상세정보를수있습니다나가기파티장선택대기'; Want = 'member-reward' })) {
      Check-Equal "§4 파티원 $($memberCase.Name): 그냥 보이면 첫 바퀴에 정함" (Invoke-ClearTurns 'member' -Bottom $memberCase.Bottom) "$($memberCase.Want) → $($memberCase.Want)"
      Check-Equal "§4 파티원 $($memberCase.Name): 하단을 읽는 사이 기다린 것은 걷힌 뒤에 읽은 글이라 그대로 정함" (Invoke-ClearTurns 'member' 'bottom' 'wait' -Bottom $memberCase.Bottom) "$($memberCase.Want) → $($memberCase.Want)"
      foreach ($clearCase in @(@('score', 'wait', '하단에 이어 점수표를 읽는 사이 기다림'), @('network', 'wait', '네트워크 창을 찾는 사이 기다림'), @('panel', 'wait', '패널을 읽는 사이 기다림'), @('hud', 'wait', 'HUD 를 읽는 사이 기다림'), @('hud', 'lost', 'HUD 판독에서 화면이 안 찍힘'), @('hud', 'healed', 'HUD 판독 안에서 끊겼다 돌아옴'))) {
        Check-Equal "§4 파티원 $($memberCase.Name): $($clearCase[2]) → 그 바퀴는 안 정하고 다음 바퀴에 정함" (Invoke-ClearTurns 'member' $clearCase[0] $clearCase[1] -Bottom $memberCase.Bottom) "next → $($memberCase.Want)"
      }
    }
  }
}

# 끝 행 - 같은 프로세스에서 부른 워커 함수가 exit 로 시험을 끝내면 이 줄이 없습니다
Check-Equal '끝: 이 줄 앞까지 돈 행 수' $script:rowCount 116
exit $fails
