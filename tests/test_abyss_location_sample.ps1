# 어비스 위치 표본 분류(필드 표본 분류기 C) 진리표 (설계 .claude\설계\필드표본분류기\설계_v1.2.md 1.1 · 4.1 - 2026-11-23 신설 · 1단계: 호출부 0곳)
# 문제: 'HUD 보임 + 추적기에 던전명 없음' 을 곧바로 필드로 세어, 던전 안(보스 이펙트 · 입장 과도 · '정박' 이 깨진 판독)을 필드로 오판 - 이슈 목록 1절 C 카드.
# 여기서 고정하는 것:
#   §0 소스 - 표지 · 조각 · 시계 상수 여섯(워커 최상위 대입 1곳씩 · 값) · 분류 함수 넷(있음 · 함수 안 exit 0건 - 같은 프로세스에서 부르기 전에 단언:
#      exit 는 행이 아니라 시험을 끝내 FAIL 줄 없이 통과로 보일 수 있음) · 호출부 목록(단계마다 이 행을 갱신 - 2026-11-28 단계 1: 클리어 감시 · 같은 날 단계 2:
#      복귀 루프 · 이어받기 선분기 · 재입장 대기 · 단계 3: 나가기 헬퍼 · 단계 4: 본류 시작(워커 최상위 - 함수 밖) · 12-01 단계 5: 퇴장 절차 P · 관측 루프 D ·
#      12-04 단계 6: 사망 퇴장) · 위치 표본 미정 집계 함수 넷(단계 2 - 정의 1개씩 · 함수 안 exit 0건)
#   §1 순수 분류 행 - 다섯 상태 차례(무효 > HUD 없음 > 던전명 > 빈 판독 · 조각 · 시계 > 필드 후보) · 표지 앞부분만 · '클리' · '들리어' 토큰 제외(앞말 '…전' · '냥터' ·
#      진행 분수 '클리어N/' · '들리어N/') · 토큰마다 처음부터 찾음 · 던전 시계 · 조각 '이내로'('이내' 만 · 낱말 경계로 붙은 '이내' 는 조각 아님) · 객체 반환
#   §2 기록 판독문 107개 · §3 그림 재생 268장(개발 PC - 던전이미지\어비스\20261123_필드표본분류기_진리표\location_corpus.json · 던전이미지 가 없으면
#      SKIP · 있는데 자료나 목록 그림이 없으면 FAIL). 기대 상태는 기준 구현(파이썬 - 11-23 측정 자료에 지금 규칙을 적용 · 11-27 다시 만듦 · 11-29 2판으로 다시 만듦:
#      .claude\설계\필드표본분류기\고침_추적기깨짐\자료\build_location_corpus.py - 조각 '허상' · '이내로' / 토큰 '클리' · '들리어')이 낸 값이고, 이 시험은 워커 구현이 실제 판독 경로
#      (§2 는 실물 Test-InDungeonQuest 에 판독문을 넣음 · §3 은 캡처의 화면 취득 한 줄만 그림 복사)로 같은 결과를 내는지 대조합니다
#   §4 위치 표본 미정 집계 진리표(2026-11-28 단계 2 - [진단] 줄 전용 · 순수): 빈 집계 · 사유별 한 걸음 · 순수 · 줄 글(0 이면 빈 글 · 자리 그대로 · 판독문 자르지 않음 ·
#      중괄호 · 홑따옴표) · 기록(0 이면 없음). 파일에서는 §1 바로 뒤(§2 · §3 앞)에 둡니다 - 그 둘은 던전이미지 가 없으면 거기서 끝나므로 이 순수 진리표가 늘 돌게
#   2026-11-27 설계 리뷰 · 점검 반영: 정의 수(이 시험은 첫 정의를 돌리고 워커 실물은 나중 정의를 씀) · 판독 경로 함수 묶음의 재정의 · exit · 상수가 워커 전체에서
#      한 번만 대입되는지 · Text 보존 · 던전명 > 빈 판독 · 좁힌 두 식의 경계(진행 분수는 '클리어N/' 꼴만 · 시계는 왼쪽 두 자리 이상 + 구분자 : . • 셋 - 관측한 꼴만 받음) ·
#      조각 범위(표지 셋 각각 · 맨 앞 · 가장 앞 · 처음 나오는 자리) · 앞말 창 · 분수 뒤 탐색 · 기준 구현의 기대 상태와 따로 고정한 행 번호(필드인데 막히는 그림 ·
#      던전 안인데 필드 후보인 판독문 - 두 구현과 자료를 같은 틀린 규칙으로 함께 바꿔도 이 행들은 움직이지 않음) · 끝 행(중간에 조용히 끝나면 그 줄이 없음)
#   2026-11-27 설계 리뷰 2/2-가 반영: '부활' + '이내' 짝 규칙을 뺌 - 그 짝이 혼자 가른 관측 표본이 0 이라 관측을 하나도 바꾸지 않는 규칙이었음
#      (상수 일곱 → 여섯 · 짝 행은 '함께여도 조각 아님' 한 행으로)
#   2026-11-29 고침_추적기깨짐 설계 v1.3(.claude\설계\필드표본분류기\고침_추적기깨짐\설계_v1.md 0절 · 3절) 반영: 짝 대신 관측한 꼴 '이내로' 하나를 조각으로(옛 짝 행은
#      ''이내로' 하나로 조각' 으로 뜻을 바꿈 - '부활' + '이내'(로 없음)가 조각 아님은 '이내' 만 행이 이어 받음) · '클리' 토큰을 목록 $abyssLocationClearTokens('클리' · '들리어')로
#      (상수 이름 바뀜 · §0 이 원소 수까지 고정) · 진행 분수 '들리어N/' · 자료 2판(그림 +2 Z01 · Z02 · 판독문 +4 T103 ~ T106 · 기대 바뀜 Nh14m27s04 · T046 · T102 필드 후보 →
#      미정 조각 · S027 · S098 사유 시계 → 조각). '조각 아님 · 필드 후보' 를 단언하는 새 행은 같은 규칙의 조각 행을 전제로 겁니다 - 전제가 기대대로가 아니면 본 행도 FAIL
#      (그 규칙이 꺼지면 '조각 아님' 이 저절로 맞아 헛통과하므로)
# 판독문 원문에는 캐릭터 이름이 들 수 있어 출력하지 않습니다(행 번호 · 상태만). §4 가 줄 글로 비교하는 판독문 둘(T003 · T045)은 캐릭터 이름이 없는 추적기 글입니다.
# §1 의 '이내로' · '들리어' 행은 11-29 실기 판독문 원문이 아니라 같은 조각 꼴만 손으로 쓴 글입니다(캐릭터 이름 없음).
param([string]$WorkerPath = '', [string]$CorpusPath = '')   # 변이 검증에서만: 다른 워커 사본 · 다른 진리표 자료 (그림은 늘 이 저장소의 던전이미지)
$fails = 0
$script:rowCount = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
[Console]::OutputEncoding = [Text.Encoding]::UTF8
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  $script:rowCount++
  if ("$Actual" -ceq "$Expected") { "OK   $Name" } else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }   # 대소문자까지 - '\d' 와 '\D' 는 다른 식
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
$CLASSIFIER_FUNCTIONS = @('Get-AbyssLocationFragmentScope', 'Test-AbyssLocationClearFragment', 'Test-AbyssLocationFragment', 'Resolve-AbyssLocationSample')
# 2026-11-29: '클리' 토큰이 문자열 $abyssLocationClearToken 에서 목록 $abyssLocationClearTokens('클리' · '들리어')로 바뀜(고침_추적기깨짐 설계 v1.3 E2) - 옛 이름으로 잡으면
#   캡처가 비어 §1 · §2 의 '클리' · '들리어' 조각이 오류 없이 꺼집니다(§2 는 §3 이 워커 최상위 대입을 다시 올리기 전이라 이 캡처 값으로 돎)
$CLASSIFIER_CONSTANTS = @('abyssLocationMarkers', 'abyssLocationNameFragments', 'abyssLocationClearTokens', 'abyssLocationClearSkipPrefixes',
  'abyssLocationClearProgressPattern', 'abyssLocationTimerPattern')
# 2026-11-28 분류기 C 호출부 단계 2(설계 v1.2 3절 · 구현 메모 결정 2): 위치 표본 미정 집계 함수 넷 - [진단] 줄 전용(판정에 쓰지 않음) · §4 진리표가 부름
$TALLY_FUNCTIONS = @('New-AbyssLocationUndecidedTally', 'Step-AbyssLocationUndecidedTally', 'Format-AbyssLocationUndecidedLine', 'Write-AbyssLocationUndecidedLine')
$SECTION0_FUNCTIONS = @($CLASSIFIER_FUNCTIONS + $TALLY_FUNCTIONS)
# 정의 수 - 이 시험은 같은 이름의 첫 정의를 뽑아 돌리지만 워커 실물은 나중 정의가 앞 정의를 덮습니다 (없는 함수는 0 으로 찍힘)
Check-Equal '§0 정의 수: 분류 함수 넷 · 집계 함수 넷이 워커에 1개씩 (다시 정의하면 실물은 나중 정의를 씀)' (@($SECTION0_FUNCTIONS | ForEach-Object { [int]$definitionTotals[$_] }) -join ' · ') '1 · 1 · 1 · 1 · 1 · 1 · 1 · 1'
# 판독 경로 - §2 · §3 이 같은 프로세스에서 실물로 부르는 판독 함수 둘과 거기서 닿는 워커 함수 묶음: 다시 정의된 것 0 · exit 가 든 것 0
#   (exit 는 행이 아니라 시험을 끝내 FAIL 줄 없이 통과로 보일 수 있음 - 아래에서 대역으로 덮는 함수도 덮기 전 실물 기준으로 봄)
# 2026-12-27: 읽는 입구가 게임이 가려졌으면 걷힐 때까지 기다리게 되어(Wait-GameUncoveredForRead), 그 안쪽에는 게임이 꺼졌을 때 끝내는 문장(코드 4)이 있습니다. 이 시험은 그 함수를 §3 의
#   대역으로 덮고 부르므로 그 함수에서 멈춰 셉니다 (안쪽으로 더 따라가지 않음). 대역이 정말 걸렸는지는 §3 의 첫 행이 봅니다
$READ_ROOTS = @('Test-InDungeonQuest', 'Test-HomeEndEscHud')
$READ_STUBBED = @('Wait-GameUncoveredForRead')
$readPath = New-Object System.Collections.Generic.List[string]
$readQueue = New-Object System.Collections.Queue
foreach ($rootName in $READ_ROOTS) { $readQueue.Enqueue($rootName); $readPath.Add($rootName) }
while ($readQueue.Count -gt 0) {
  $readName = [string]$readQueue.Dequeue()
  if (-not $functionAsts.ContainsKey($readName) -or $READ_STUBBED -contains $readName) { continue }
  foreach ($commandAst in $functionAsts[$readName].FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true)) {
    $calleeName = [string]$commandAst.GetCommandName()
    if ($calleeName -and $functionAsts.ContainsKey($calleeName) -and (-not $readPath.Contains($calleeName))) { $readPath.Add($calleeName); $readQueue.Enqueue($calleeName) }
  }
}
$readPathBad = @($readPath | Where-Object {
    (-not $functionAsts.ContainsKey($_)) -or ([int]$definitionTotals[$_] -ne 1) -or
    (@($functionAsts[$_].FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count -gt 0)
  } | Sort-Object)
Check-Equal '§0 판독 경로: 판독 함수 둘과 거기서 닿는 워커 함수 가운데 없거나 · 다시 정의됐거나 · exit 가 든 것 (이름 · 기다리는 함수는 대역이라 그 안쪽은 안 봄)' $(if ($readPathBad.Count -eq 0) { '없음' } else { $readPathBad -join ',' }) '없음'
Check-Equal '§0 판독 경로: 대역으로 덮는 기다리는 함수에 정말 닿음 (안 닿으면 위의 예외가 쓸모없음)' (@($READ_STUBBED | Where-Object { $readPath.Contains($_) }) -join ',') 'Wait-GameUncoveredForRead'
$exitCounts = foreach ($functionName in $SECTION0_FUNCTIONS) {
  if ($functionAsts.ContainsKey($functionName)) { @($functionAsts[$functionName].FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count } else { '없음' }
}
Check-Equal '§0 정적: 분류 함수 넷 · 집계 함수 넷 안 exit 0건 (같은 프로세스 실행 - exit 는 시험을 FAIL 줄 없이 끝냄)' (@($exitCounts) -join ' · ') '0 · 0 · 0 · 0 · 0 · 0 · 0 · 0'
# 분류 함수 넷은 §1 부터 줄곧 부르므로 없거나 exit 가 들면 여기서 끝냅니다(단계 1 그대로). 집계 함수 넷은 §4 만 부르므로 exit 가 든 것만 막습니다 - 없는 함수는
#   §4 행이 'threw' 로 FAIL 하고, 집계 함수가 없는 워커(단계 2 앞)에서도 §1 ~ §3 은 끝까지 돕니다
if ((@($exitCounts)[0..3] -join ' · ') -ne '0 · 0 · 0 · 0') { exit $fails }
if (@(@($exitCounts)[4..7] | Where-Object { ($_ -is [int]) -and ($_ -gt 0) }).Count -gt 0) { exit $fails }
$constantStatements = @{}
foreach ($constantName in $CLASSIFIER_CONSTANTS) {
  $constantStatements[$constantName] = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq ('$' + $constantName)) })
}
Check-Equal '§0 상수 여섯: 워커 최상위 대입 1곳씩' (@($CLASSIFIER_CONSTANTS | ForEach-Object { $constantStatements[$_].Count }) -join ' · ') '1 · 1 · 1 · 1 · 1 · 1'
# 워커 전체(함수 · if 블록 안 · 범위 접두 포함)에서도 대입은 그 1곳뿐 - 다시 대입하면 이 시험은 첫 값으로 돌고 워커 실물은 나중 값으로 돕니다
$constantWrites = @{}
foreach ($assignmentAst in $workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true)) {
  $leftAst = $assignmentAst.Left
  while ($leftAst -is [System.Management.Automation.Language.AttributedExpressionAst]) { $leftAst = $leftAst.Child }
  if ($leftAst -is [System.Management.Automation.Language.VariableExpressionAst]) {
    $leftName = ([string]$leftAst.VariablePath.UserPath) -replace '^(?i)(script|global|local|private):', ''
    if ($CLASSIFIER_CONSTANTS -contains $leftName) { $constantWrites[$leftName] = 1 + [int]$constantWrites[$leftName] }
  }
}
$constantSetters = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and (@('Set-Variable', 'New-Variable', 'sv', 'nv', 'set') -contains [string]$node.GetCommandName()) }, $true) |
    Where-Object { $setterText = [string]$_.Extent.Text; @($CLASSIFIER_CONSTANTS | Where-Object { $setterText -match [regex]::Escape($_) }).Count -gt 0 })
Check-Equal '§0 상수 여섯: 워커 전체에서 대입 1곳씩 / 변수 명령으로 쓰는 곳 0 (단순 변수 대입문과 변수 명령 다섯 이름만 셈 - 원소 대입 · 여러 변수 대입 꼴은 보지 않음)' ('{0} / {1}' -f (@($CLASSIFIER_CONSTANTS | ForEach-Object { [int]$constantWrites[$_] }) -join ' · '), $constantSetters.Count) '1 · 1 · 1 · 1 · 1 · 1 / 0'
function Format-ConstantList { param($Values) $valueList = @($Values); return ('{0}:{1}' -f $valueList.Count, ($valueList -join '¦')) }   # 원소 수까지 - '[주간,주간목표' 한 원소와 두 원소를 가름
foreach ($constantName in $CLASSIFIER_CONSTANTS) {
  if ($constantStatements[$constantName].Count -ge 1) { Invoke-Expression ([string]$constantStatements[$constantName][0].Extent.Text) }
}
# 목록 상수는 원소 수까지 고정합니다 - 이것이 '목록이 비면 조각이 조용히 꺼짐' 을 막는 계약입니다: 분류 함수는 조각 · 토큰 목록을 고리로 돌아 목록이 비면(@()) 고리가
#   0회 돌고 그 조각이 오류 없이 꺼지는데, 원소 수가 찍히면 '0:' 으로 FAIL 합니다(캡처가 비어 $null 이면 '1:' 로 FAIL - 2026-11-29 토큰이 문자열에서 목록으로)
Check-Equal '§0 캡처: 표지 | 추적기 조각 | 클리 토큰 | 앞말 | 진행 분수 | 시계 (배열은 원소 수:원소¦원소 - 원소 수 고정 = 목록이 비면 조각이 조용히 꺼지는 것을 막음 · 바꾸면 진리표 자료도 다시 만듦)' `
  ('{0} | {1} | {2} | {3} | {4} | {5}' -f (Format-ConstantList $abyssLocationMarkers), (Format-ConstantList $abyssLocationNameFragments), (Format-ConstantList $abyssLocationClearTokens),
    (Format-ConstantList $abyssLocationClearSkipPrefixes), $abyssLocationClearProgressPattern, $abyssLocationTimerPattern) `
  '3:[주간¦주간목표¦모험가 | 2:허상¦이내로 | 2:클리¦들리어 | 2:전¦냥터 | ^(클리어|들리어)\d/ | \d{2}[:.•]\d{2}'
$classifierCalls = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($CLASSIFIER_FUNCTIONS -contains $node.GetCommandName()) }, $true))
$outsideCalls = @($classifierCalls | Where-Object {
    $owner = $_.Parent
    while (($null -ne $owner) -and ($owner -isnot [System.Management.Automation.Language.FunctionDefinitionAst])) { $owner = $owner.Parent }
    -not (($null -ne $owner) -and ($CLASSIFIER_FUNCTIONS -contains $owner.Name))
  })
# 2026-11-28 분류기 C 호출부 단계 1(설계 v1.2 5절 2): 첫 호출부는 클리어 감시 필드 블록 - 단계마다 그때의 호출부 목록으로 이 행을 갱신합니다
# 2026-11-28 단계 2: 복귀 루프 3) HUD 분기 · 이어받기 선분기 ⑧ · 재입장 대기 ⑧ 이 더해져 넷. 함수당 1호출이 설계라(구현 메모 결정 7) 겹친 이름을 지우지 않습니다
#   (-Unique 없음) - 한 함수가 두 번 부르면 이름이 두 번 찍혀 이 행이 FAIL 합니다
# 2026-11-28 단계 3: 나가기 헬퍼(Invoke-AbyssExitClick) 후속 화면 HUD 분기의 동결 아님 가드 안 호출이 더해져 다섯(구현 메모 구현_호출부3_나가기헬퍼.md 결정 1). 정렬은 아래
#   Sort-Object(문화권 · 대소문자 무시)라 'Invoke-AbyssExitClick' 이 'Invoke-AbyssHandoffStart' 앞('E' < 'H')
# 2026-11-28 단계 4: 본류 시작(워커 최상위 try 안 - 함수 밖이라 소속 이름 '(최상위)')의 Role none 첫 표본 · 미정 재판독이 한 고리의 분류 호출 1곳을 함께 써 여섯(설계 v1.2
#   2절 '본류 시작' 행 - 첫 표본과 재판독이 같은 판독 · 복사 · 분류 문장). 함수당 1호출은 최상위에도 그대로라 재판독을 따로 부르면 '(최상위)' 가 두 번 찍혀 이 행이 FAIL 합니다.
#   문화권 정렬에서 '(최상위)' 는 영문 이름 앞입니다
# 2026-12-01 단계 5: 퇴장 절차 P(Invoke-AbyssMemberLeave) · 관측 루프 D(Invoke-AbyssPartyMemberCycle)가 유효 표본 else 안 ⑦ 분류 바로 앞에서 1호출씩 더해 여덟(구현 메모
#   구현_호출부5_파티원PD.md 결정 4). 정렬에서 둘은 'Invoke-AbyssHandoffStart' 뒤('H' < 'M' < 'P')
# 2026-12-04 단계 6: 사망 퇴장(Invoke-AbyssDeathExit)이 판독 가드 바로 뒤에서 1호출을 더해 아홉(구현 메모 구현_호출부6_사망퇴장.md 결정 2). 정렬에서 '(최상위)' 바로 뒤
#   ('Invoke-AbyssDeathExit' 의 'D' < 'Invoke-AbyssExitClick' 의 'E')
$outsideOwners = @($outsideCalls | ForEach-Object {
    $owner = $_.Parent
    while (($null -ne $owner) -and ($owner -isnot [System.Management.Automation.Language.FunctionDefinitionAst])) { $owner = $owner.Parent }
    $(if ($null -ne $owner) { $owner.Name } else { '(최상위)' })
  } | Sort-Object)
Check-Equal '§0 호출부: 분류 함수를 분류 함수 밖에서 부르는 함수 목록 (단계마다 갱신 - 단계 1 클리어 감시 · 단계 2 복귀 루프 · 이어받기 선분기 · 재입장 대기 · 단계 3 나가기 헬퍼 · 단계 4 본류 시작(최상위) · 단계 5 퇴장 절차 P · 관측 루프 D · 단계 6 사망 퇴장 · 함수당 1호출)' `
  ($outsideOwners -join ', ') '(최상위), Invoke-AbyssDeathExit, Invoke-AbyssExitClick, Invoke-AbyssHandoffStart, Invoke-AbyssMemberLeave, Invoke-AbyssPartyMemberCycle, Return-ToAbyssSelection, Wait-AbyssReentry, Wait-ForDungeonClearScreen'
# 던전명 키워드는 §1 앞에 올립니다 - 비어 있으면 '분류 함수가 판독문에서 던전명을 다시 판정' 하는 변화가 §1 에서 한 번도 돌지 않아 그 행이 빈 목록을 잽니다
$allDungeonKeywordsStatement = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq '$allDungeonKeywords') }) | Select-Object -First 1
if ($allDungeonKeywordsStatement) { Invoke-Expression ([string]$allDungeonKeywordsStatement.Extent.Text) }
Check-Equal "§0 던전명 키워드가 올라와 있음('정박' 포함 - §1 의 던전명 재판정 행이 실물을 재게)" (@($allDungeonKeywords) -contains '정박') $true
foreach ($functionName in $SECTION0_FUNCTIONS) { if ($functionAsts.ContainsKey($functionName)) { Invoke-Expression ([string]$functionAsts[$functionName].Extent.Text) } }

# ── §1 순수 분류 행 (손으로 쓴 판독문 - 관측된 꼴과 그 경계) ──
function Get-SampleText {
  param([bool]$Valid = $true, [bool]$Hud = $true, [bool]$Quest = $false, [string]$Text = '')
  # 분류 함수 안의 예외(범위 밖 Substring 등)는 워커에서는 회차를 끝냅니다 - 여기서는 'threw' 로 드러냅니다(기본 오류 설정이면 그 문장만 건너뛰고 평범한 값이 나옴)
  try {
    $result = Resolve-AbyssLocationSample -Valid $Valid -HudVisible $Hud -InDungeonQuest $Quest -TrackerText $Text
  } catch { return 'threw' }
  return ('{0}/{1}' -f $result.State, $result.Reason)
}
function Invoke-ClassifierRow {
  # 자료 행(§2 · §3)용: 분류 함수 안의 예외는 워커 실물($ErrorActionPreference = 'Stop')에서는 회차 오류입니다 - 기본 오류 설정에서는 그 문장만 건너뛴 값이
  # 기대 상태와 같아 통과로 보일 수 있어, 예외면 상태 'threw' 를 돌려 '기준 구현과 같은 상태 · 사유' 행이 받게 합니다
  param([bool]$Valid, [bool]$Hud, [bool]$Quest, [string]$Text)
  try { return (Resolve-AbyssLocationSample -Valid $Valid -HudVisible $Hud -InDungeonQuest $Quest -TrackerText $Text) }
  catch { return [pscustomobject]@{ State = 'threw'; Reason = 'threw'; Text = [string]$Text } }
}
function Get-PremisedSampleText {
  # 전제가 걸린 본 행(2026-11-29): '조각 아님 · 필드 후보' 를 단언하는 행은 그 조각 규칙이 꺼지면(목록에서 빠짐 · 캡처가 빔) 같은 값이 저절로 나와 헛통과합니다.
  #   그래서 같은 규칙이 켜져 조각을 내는 전제 행의 값(Get-SampleText 결과)을 받아, 전제가 'hud-undecided/fragment' 가 아니면 본 글을 분류하지 않고 '전제 실패' 를 돌려
  #   본 행도 FAIL 하게 합니다(전제 행 자신은 따로 FAIL 함)
  param([string]$Premise, [string]$Text)
  if ($Premise -cne 'hud-undecided/fragment') { return ('전제 실패(' + $Premise + ')') }
  return (Get-SampleText -Text $Text)
}
Check-Equal '§1 무효가 가장 먼저' (Get-SampleText -Valid $false -Quest $true -Text '허상의정박지클리어') 'invalid/'
Check-Equal '§1 무효는 HUD 없음보다 먼저(호출부가 캡처 실패는 회전 가드로, HUD 없음은 HUD 없음 갈래로 가름)' (Get-SampleText -Valid $false -Hud $false) 'invalid/'
Check-Equal '§1 HUD 없음은 던전명보다 먼저' (Get-SampleText -Hud $false -Quest $true -Text '허상의정박지클리어') 'no-hud/'
Check-Equal '§1 던전명(Test-InDungeonQuest 참)' (Get-SampleText -Quest $true -Text '허상의정박지클리어•부활6회이내로클리어') 'inside/keyword'
Check-Equal '§1 던전명이 조각 · 시계보다 먼저' (Get-SampleText -Quest $true -Text '06:14퀘스트十부활6회이내로클리어') 'inside/keyword'
Check-Equal '§1 던전명이 빈 판독보다 먼저(던전명 판정이 참이면 판독문이 비어도 던전 안)' (Get-SampleText -Quest $true -Text '') 'inside/keyword'
Check-Equal '§1 던전명 판정은 Test-InDungeonQuest 값을 따름(키워드 식을 두 벌로 두지 않음)' ('{0} · {1}' -f (Get-SampleText -Quest $true -Text '추천'), (Get-SampleText -Quest $false -Text '추천정박지')) 'inside/keyword · field-candidate/'
Check-Equal '§1 빈 판독 → 미정' (Get-SampleText -Text '') 'hud-undecided/empty'
Check-Equal '§1 던전명 조각 허상' (Get-SampleText -Text '퀘스트十61상으뉴허상지') 'hud-undecided/fragment'
Check-Equal "§1 '클리'(던전 목표)" (Get-SampleText -Text '퀘스트十바지클리어') 'hud-undecided/fragment'
Check-Equal "§1 앞말 '던전' 의 '클리' 는 뺌" (Get-SampleText -Text '추천던전클리어') 'field-candidate/'
Check-Equal "§1 앞말이 '전' 한 글자로 끝나면 뺌('던' 이 깨진 꼴 · '심층던전' 도 같은 두 글자 창)" (Get-SampleText -Text '추천딘전클리어') 'field-candidate/'
Check-Equal "§1 앞말 창의 첫 글자만 '전' 이면 빼지 않음('전투클리어')" (Get-SampleText -Text '추천전투클리어') 'hud-undecided/fragment'
Check-Equal "§1 앞말 '사냥터' 의 '클리' 는 뺌" (Get-SampleText -Text '추천사냥터클리어') 'field-candidate/'
Check-Equal "§1 진행 분수가 붙은 '클리' 는 뺌(공지가 앞말을 가린 꼴)" (Get-SampleText -Text '사길드의정기의뢰--클리어3/5') 'field-candidate/'
Check-Equal "§1 분수가 아닌 숫자가 붙은 '클리' 는 조각" (Get-SampleText -Text '--클리어3회') 'hud-undecided/fragment'
Check-Equal "§1 '어' 가 빠진 '클리N/' 는 조각(분수 제외는 관측한 '클리어N/' 꼴만)" (Get-SampleText -Text '--클리3/5') 'hud-undecided/fragment'
Check-Equal "§1 두 자리 분수가 붙은 '클리' 는 조각(관측한 진행 분수는 한 자리)" (Get-SampleText -Text '--클리어12/20') 'hud-undecided/fragment'
Check-Equal "§1 진행 분수로 뺀 뒤에도 남은 '클리' 를 계속 찾음" (Get-SampleText -Text '--클리어3/5•바지클리어') 'hud-undecided/fragment'
Check-Equal "§1 뒤쪽의 진행 분수가 앞의 '클리' 를 빼지 않음(분수는 그 '클리' 자리에서만)" (Get-SampleText -Text '바지클리어•--클리어3/5') 'hud-undecided/fragment'
Check-Equal "§1 '클리' 가 판독문 맨 앞이어도 조각(범위 오류 없음)" (Get-SampleText -Text '클리어') 'hud-undecided/fragment'
Check-Equal "§1 '클리' 앞이 한 글자 '전' 이어도 뺌(범위 오류 없음)" (Get-SampleText -Text '전클리어') 'field-candidate/'
Check-Equal "§1 앞 '클리' 는 빠지고 뒤 '클리' 가 남음" (Get-SampleText -Text '던전클리어0/5•바지클리') 'hud-undecided/fragment'
# 2026-11-29 '들리어' 토큰(고침_추적기깨짐 설계 v1.3 E2 ~ E4 - '클리어' 의 전투 중 깨짐): '클리' 와 같은 제외(앞말 '…전' · '냥터' · 진행 분수)를 받고, 토큰마다 처음부터 찾음.
#   11-29 실기 판독문 원문은 넣지 않고 같은 꼴만 손으로 씁니다(캐릭터 이름 없음). 필드 후보 · 조각 아님 행은 아래 전제 행('…전투들리어' 가 조각)이 기대대로일 때만 분류합니다
$premiseGarbledClear = Get-SampleText -Text '추천전투들리어'
Check-Equal "§1 '…전투들리어' 는 조각(앞말 창 '전투' 는 첫 글자만 '전' - 아래 '들리어' 필드 후보 · 조각 아님 행들의 전제: 토큰이 꺼지면 그 행들이 헛통과)" $premiseGarbledClear 'hud-undecided/fragment'
Check-Equal "§1 앞말 '던전' 의 '들리어' 는 뺌(표지 · 분수 없이 - '클리' 와 같은 앞말 제외)" (Get-PremisedSampleText -Premise $premiseGarbledClear -Text '추천던전들리어') 'field-candidate/'
Check-Equal "§1 앞말 '사냥터' 의 '들리어' 는 뺌(표지 · 분수 없이)" (Get-PremisedSampleText -Premise $premiseGarbledClear -Text '추천사냥터들리어') 'field-candidate/'
Check-Equal "§1 진행 분수가 붙은 '들리어' 는 뺌('들리어N/' - 관측 0 · 공지가 앞말을 가린 '클리어N/' 와 필드 '들리어' 깨짐이 겹치는 꼴을 같은 규칙으로)" (Get-PremisedSampleText -Premise $premiseGarbledClear -Text '사길드의정기의뢰--들리어3/5') 'field-candidate/'
Check-Equal "§1 '들리' 만('어' 없음)은 조각 아님(토큰은 관측한 꼴 '들리어' - 전제 행과 '어' 하나만 다름)" (Get-PremisedSampleText -Premise $premiseGarbledClear -Text '추천전투들리') 'field-candidate/'
Check-Equal "§1 '들리어' 가 표지 뒤면 조각 아님(필드 판독문의 '들리어' 는 표지 뒤 주간 목표 줄에만)" (Get-PremisedSampleText -Premise $premiseGarbledClear -Text '추천[주간목표]모험가길드의정기의뢰--들리어') 'field-candidate/'
Check-Equal "§1 표지 없는 글에서 '들리어' 뒤에 앞말로 빠지는 '클리'('…던전클리어')가 와도 조각(검색 위치를 토큰마다 처음부터 - '클리' 를 찾던 자리에서 이어 찾으면 앞의 '들리어' 를 놓침)" `
  (Get-SampleText -Text '퀘스트十들리어추천던전클리어') 'hud-undecided/fragment'
Check-Equal "§1 앞 '클리어3/5'(진행 분수로 뺌) 뒤의 '들리어' 는 조각('클리' 가 더 없으면 다음 토큰으로 - 없을 때 곧바로 거짓을 돌리면 놓침)" (Get-SampleText -Text '--클리어3/5퀘스트十들리어') 'hud-undecided/fragment'
Check-Equal '§1 표지 뒤 조각은 보지 않음' (Get-SampleText -Text '추천[주간목표]모험가길드의정기의뢰허상') 'field-candidate/'
Check-Equal '§1 표지 앞 조각은 봄' (Get-SampleText -Text '허상[주간목표]모험가길드') 'hud-undecided/fragment'
Check-Equal "§1 표지 '[주간' 만으로도 자름('목표' · '모험가' 가 깨진 꼴)" (Get-SampleText -Text '추천[주간옥표]오험가길드허상') 'field-candidate/'
Check-Equal "§1 표지 '주간목표' 만으로도 자름('[' · '모험가' 가 깨진 꼴)" (Get-SampleText -Text '추천주간목표]오험가길드허상') 'field-candidate/'
Check-Equal '§1 표지가 판독문 맨 앞이면 범위가 비어 필드 후보(빈 판독과 다름)' (Get-SampleText -Text '모험가길드의정기의뢰허상') 'field-candidate/'
Check-Equal '§1 표지가 여럿이면 가장 앞 표지에서 자름' (Get-SampleText -Text '추천[주간허상모험가길드') 'field-candidate/'
Check-Equal "§1 목록에서 뒤인 표지가 판독문에서는 앞이면 그 자리에서 자름(목록 차례가 아니라 위치가 가장 앞)" (Get-SampleText -Text '추천모험가허상[주간목표]') 'field-candidate/'
Check-Equal '§1 같은 표지가 두 번이면 처음 나오는 자리에서 자름' (Get-SampleText -Text '추천모험가허상모험가') 'field-candidate/'
Check-Equal "§1 '[주간' 이 깨져도 '모험가' 가 표지" (Get-SampleText -Text '목표]모험가길드의정기의뢰(2)•바지클리어') 'field-candidate/'
# 2026-11-29 조각 '이내로'(고침_추적기깨짐 설계 v1.3 E1 - 목표 '부활 N회 이내로 클리어' 의 관측한 꼴: 다른 조각 없이 '이내로' 만 남은 던전 안 판독이 '부활' 없이(11-23 T102 ·
#   Nh14m27s04) · '부활' 과 함께(11-29 실기 T103) 관측 · 필드 판독문에는 '이내' · '이내로' 0):
#   옛 행 ''부활' 과 '이내' 가 함께여도 조각 아님(짝 규칙은 뺌)' 은 ''이내로' 하나로 조각' 으로 뜻이 바뀌고, '부활' + '이내'(로 없음)가 조각 아님은 아래 '이내' 만 행이 이어
#   받습니다(옛 짝 규칙이 돌아와도 FAIL). '이내' 만 · 낱말 경계 · 표지 뒤 행은 첫 행('이내로' 가 조각)을 전제로 겁니다. 판독문 원문은 넣지 않고 같은 꼴만 손으로(캐릭터 이름 없음)
$premiseWithinFragment = Get-SampleText -Text '퀘스트十6회이내로회'
Check-Equal "§1 '이내로' 하나로 조각('부활' 없이 - 옛 짝 행의 뜻이 바뀜 · 아래 '이내' 조각 아님 행들의 전제)" $premiseWithinFragment 'hud-undecided/fragment'
Check-Equal "§1 '이내' 만(뒤에 '로' 없음)은 조각 아님 - '부활' 이 함께여도(관측한 꼴 '이내로' 로 좁힘 · 옛 '부활' + '이내' 짝 규칙도 없음)" (Get-PremisedSampleText -Premise $premiseWithinFragment -Text '퀘스트十부활6회이내회') 'field-candidate/'
Check-Equal "§1 낱말 경계로 붙은 '이내' 는 조각 아님(워커가 공백을 지운 판독문의 '…이' + '내…' - '보상이 내일' → '보상이내일')" (Get-PremisedSampleText -Premise $premiseWithinFragment -Text '추천길드보상이내일갱신') 'field-candidate/'
Check-Equal "§1 '이내로' 가 표지 뒤면 조각 아님(조각은 표지 앞에서만)" (Get-PremisedSampleText -Premise $premiseWithinFragment -Text '추천[주간목표]모험가길드6회이내로') 'field-candidate/'
Check-Equal '§1 던전 시계(콜론)' (Get-SampleText -Text '06:14퀘스트十') 'hud-undecided/timer'
Check-Equal '§1 던전 시계(점)' (Get-SampleText -Text '11.00퀘스트十') 'hud-undecided/timer'
Check-Equal '§1 던전 시계(굵은 점 •)' (Get-SampleText -Text '008•36M퀘스트') 'hud-undecided/timer'
Check-Equal '§1 던전 시계(세 자리 숫자열 - 왼쪽 경계를 두지 않음)' (Get-SampleText -Text '010:04퀘스트十') 'hud-undecided/timer'
Check-Equal '§1 한 자리 시각은 시계가 아님(관측한 시계는 왼쪽 두 자리 이상)' (Get-SampleText -Text '6:14퀘스트十') 'field-candidate/'
Check-Equal '§1 세미콜론은 시계 구분자가 아님(관측한 구분자는 : . • 셋)' (Get-SampleText -Text '06;14퀘스트十') 'field-candidate/'
Check-Equal '§1 두 자리 분수는 시계가 아님' (Get-SampleText -Text '추천요일던전소탕11/30') 'field-candidate/'
Check-Equal '§1 구분자 뒤가 한 자리면 시계가 아님' (Get-SampleText -Text '12.5퀘스트十') 'field-candidate/'
Check-Equal '§1 표지 앞 시계는 봄' (Get-SampleText -Text '06:14퀘스트十[주간목표]모험가길드') 'hud-undecided/timer'
Check-Equal '§1 조각과 시계가 함께면 사유는 조각' (Get-SampleText -Text '06:14퀘스트十바지클리어') 'hud-undecided/fragment'
Check-Equal '§1 진행 분수는 시계가 아님' (Get-SampleText -Text '추천요일던전소탕1/3') 'field-candidate/'
Check-Equal '§1 시계도 표지 앞에서만' (Get-SampleText -Text '[주간목표]모험가06:14') 'field-candidate/'
Check-Equal '§1 그 밖 → 필드 후보' (Get-SampleText -Text '추천요일던전소탕•요일던전으로이동') 'field-candidate/'
$sampleObject = Resolve-AbyssLocationSample -Valid $true -HudVisible $true -InDungeonQuest $false -TrackerText '추천'
Check-Equal '§1 객체 반환(문자열 아님 · State · Reason · Text)' ('{0} · {1} · {2}' -f ($sampleObject -is [System.Management.Automation.PSCustomObject]), ($sampleObject -is [string]),
  (@('State', 'Reason', 'Text') | Where-Object { $sampleObject.PSObject.Properties[$_] }).Count) 'True · False · 3'
# Text 는 입력 그대로 · 반환은 객체 - 일곱 반환 갈래 모두 (속성이 있는지만 보면 모든 반환이 빈 Text 를 돌려줘도 통과합니다).
# 속성 이름도 갈래마다 찍습니다 - 없는 속성은 $null 이라 빈 글로 찍혀, 무효 · HUD 없음 갈래에서 Reason 속성을 빼도 'invalid/' · 'no-hud/' 가 그대로였습니다
# 범위를 자른 뒤의 세 갈래(조각 · 시계 · 필드 후보)는 표지가 든 글로 - 표지가 없으면 범위와 판독문이 같은 글이라 'Text = 범위' 로 바뀌어도 통과합니다
$textRows = @(
  @{ Valid = $false; Hud = $true; Quest = $false; Text = '무효표본글' },
  @{ Valid = $true; Hud = $false; Quest = $false; Text = '허드없음표본글' },
  @{ Valid = $true; Hud = $true; Quest = $true; Text = '허상의정박지클리어' },
  @{ Valid = $true; Hud = $true; Quest = $false; Text = '' },
  @{ Valid = $true; Hud = $true; Quest = $false; Text = '허상[주간목표]모험가길드' },
  @{ Valid = $true; Hud = $true; Quest = $false; Text = '06:14퀘스트[주간목표]모험가' },
  @{ Valid = $true; Hud = $true; Quest = $false; Text = '추천[주간목표]모험가길드의정기의뢰' }
)
$textActual = foreach ($textRow in $textRows) {
  $textResult = Resolve-AbyssLocationSample -Valid $textRow.Valid -HudVisible $textRow.Hud -InDungeonQuest $textRow.Quest -TrackerText $textRow.Text
  '{0}/{1}={2}#{3}#{4}' -f $textResult.State, $textResult.Reason, $textResult.Text, $(if ($textResult -is [System.Management.Automation.PSCustomObject]) { '객체' } else { '객체아님' }),
    (@($textResult.PSObject.Properties | ForEach-Object { $_.Name }) -join ',')
}
Check-Equal '§1 Text 는 입력 그대로 · 반환은 객체 · 속성은 State · Reason · Text 셋(일곱 반환 갈래)' (@($textActual) -join ' | ') 'invalid/=무효표본글#객체#State,Reason,Text | no-hud/=허드없음표본글#객체#State,Reason,Text | inside/keyword=허상의정박지클리어#객체#State,Reason,Text | hud-undecided/empty=#객체#State,Reason,Text | hud-undecided/fragment=허상[주간목표]모험가길드#객체#State,Reason,Text | hud-undecided/timer=06:14퀘스트[주간목표]모험가#객체#State,Reason,Text | field-candidate/=추천[주간목표]모험가길드의정기의뢰#객체#State,Reason,Text'

# ── §4 위치 표본 미정 집계 진리표 (분류기 C 호출부 단계 2 - 설계 v1.2 3절 · 구현 메모 결정 2 · 3 · 4) ──
# 복귀 루프 · 이어받기 선분기 · 재입장 대기가 미정 표본(hud-undecided)을 세어 W 확정 줄 뒤 · 확정 없는 마감 출구에서 [진단] 한 줄로 냅니다(판정에 쓰지 않음).
#   집계는 값을 새로 만들어 돌려주는 순수 함수라 부르는 쪽이 반환을 같은 변수에 다시 대입합니다(선분기가 재입장 대기를 부르므로 동적 범위로 남의 집계를 고치지 않게).
#   §2 · §3 앞에 둡니다 - 그 둘은 던전이미지 가 없으면 거기서 끝나므로 이 순수 진리표가 늘 돌게. 표본은 실물 분류 함수가 진리표 자료의 판독문으로 낸 객체이고
#   (자료 location_corpus.json 의 글자 그대로 - T003 던전 안 조각 · T045 던전 안 시계 · 빈 판독), 중괄호 · 홑따옴표 판독문만 손으로 씁니다(캐릭터 이름 없음).
#   집계 함수가 없는 워커(단계 2 앞)에서는 부르는 자리마다 'threw' 로 FAIL 합니다(§0 이 exit 든 함수는 막음)
$TALLY_TEXT_FRAGMENT = '01029뮈스트十수허상의경박자클리어부활6회이내로클i'   # location_corpus.json T003 (던전 안 · 미정 조각)
$TALLY_TEXT_TIMER = ',兮10:33뮈스트十'                                         # location_corpus.json T045 (던전 안 · 미정 시계)
$TALLY_TEXT_BRACES = "퀘스트{0}十'허상'{1}"                                     # 손으로 쓴 판독문 - 중괄호 · 홑따옴표(형식 문자열로 다루면 예외가 나거나 글이 바뀜)
function Get-SampleObject {
  # 실물 분류 표본(유효 · HUD 보임 · 던전명 없음 - 이 판독문들에는 던전명 키워드가 없음). 분류 함수 안의 예외는 상태 'threw' (§1 의 자료 행 도우미)
  param([string]$Text)
  return (Invoke-ClassifierRow -Valid $true -Hud $true -Quest $false -Text $Text)
}
function Format-TallyState {
  # 집계 → '표본 수/빈 판독/조각/시계/[마지막 판독]' (없는 칸은 빈 값으로 찍힘 · 'threw' 는 그대로)
  param($Tally)
  if ($null -eq $Tally) { return 'null' }
  if ($Tally -is [string]) { return $Tally }
  return ('{0}/{1}/{2}/{3}/[{4}]' -f $Tally.Count, $Tally.Empty, $Tally.Fragment, $Tally.Timer, $Tally.LastText)
}
function Invoke-TallyStep {
  # 집계 한 걸음 - 집계 함수 안의 예외(함수가 없는 워커 포함)는 'threw' 로 드러냅니다
  param($Tally, $Sample)
  try { return (Step-AbyssLocationUndecidedTally -Tally $Tally -Sample $Sample) } catch { return 'threw' }
}
function Invoke-TallyFormat {
  # 줄 글 만들기 - 예외는 'threw'
  param([string]$Site, $Tally)
  try { return (Format-AbyssLocationUndecidedLine -Site $Site -Tally $Tally) } catch { return 'threw' }
}
function Get-UndecidedLineExpected {
  # 설계 v1.2 3절 · 구현 메모 결정 2 의 줄 꼴 - 자리 · 판독문은 형식 문자열에 넣지 않고 이어 붙입니다(중괄호가 든 글도 글자 그대로)
  param([string]$Site, [int]$Count, [int]$Empty, [int]$Fragment, [int]$Timer, [string]$LastText)
  return ('[진단] 위치 표본 미정 - ' + $Site + ': ' + $Count + '표본(빈 판독 ' + $Empty + ' · 조각 ' + $Fragment + ' · 시계 ' + $Timer + ") · 마지막 미정 판독 '" + $LastText + "' (판정에 쓰지 않음)")
}
$sampleFragment = Get-SampleObject -Text $TALLY_TEXT_FRAGMENT
$sampleTimer = Get-SampleObject -Text $TALLY_TEXT_TIMER
$sampleEmpty = Get-SampleObject -Text ''
Check-Equal '§4 표본 셋(실물 분류 · HUD 보임 · 던전명 없음): T003 · T045 · 빈 판독 → 미정 조각 · 시계 · 빈 판독 (아래 걸음 행의 전제)' `
  ('{0}/{1} · {2}/{3} · {4}/{5}' -f $sampleFragment.State, $sampleFragment.Reason, $sampleTimer.State, $sampleTimer.Reason, $sampleEmpty.State, $sampleEmpty.Reason) `
  'hud-undecided/fragment · hud-undecided/timer · hud-undecided/empty'
$tallyEmpty = $(try { New-AbyssLocationUndecidedTally } catch { 'threw' })
Check-Equal '§4 New: 빈 집계 - 표본 수 · 빈 판독 · 조각 · 시계 0 · 마지막 판독 빈 글(문자열)' ('{0} · {1}' -f (Format-TallyState $tallyEmpty), ($tallyEmpty.LastText -is [string])) '0/0/0/0/[] · True'
$tallyStep1 = Invoke-TallyStep $tallyEmpty $sampleFragment
Check-Equal '§4 Step: 조각 표본 → 표본 수 · 조각만 +1 · 마지막 판독 = 그 표본 Text' (Format-TallyState $tallyStep1) ('1/0/1/0/[' + $TALLY_TEXT_FRAGMENT + ']')
$tallyStep2 = Invoke-TallyStep $tallyStep1 $sampleTimer
Check-Equal '§4 Step: 시계 표본 → 시계만 +1(조각 그대로) · 마지막 판독이 그 표본으로 바뀜' (Format-TallyState $tallyStep2) ('2/0/1/1/[' + $TALLY_TEXT_TIMER + ']')
$tallyStep3 = Invoke-TallyStep $tallyStep2 $sampleEmpty
Check-Equal '§4 Step: 빈 판독 표본 → 빈 판독만 +1 · 마지막 판독은 빈 글(마지막 미정 표본의 판독문 그대로)' (Format-TallyState $tallyStep3) '3/1/1/1/[]'
$tallyStep4 = Invoke-TallyStep $tallyStep3 $sampleFragment
Check-Equal '§4 Step: 같은 사유가 다시 오면 그 칸이 2 (조각)' (Format-TallyState $tallyStep4) ('4/1/2/1/[' + $TALLY_TEXT_FRAGMENT + ']')
$tallyStep6 = Invoke-TallyStep (Invoke-TallyStep $tallyStep4 $sampleTimer) $sampleTimer
Check-Equal '§4 Step: 시계 두 번 더 → 사유별 수가 서로 다름(빈 판독 1 · 조각 2 · 시계 3 - 아래 줄 글 행에서 칸이 뒤바뀌면 드러남)' (Format-TallyState $tallyStep6) ('6/1/2/3/[' + $TALLY_TEXT_TIMER + ']')
Check-Equal '§4 Step: 순수 - 앞 집계를 바꾸지 않고 새 객체를 돌려줌 (빈 집계 · 첫 걸음 그대로 · 같은 객체 아님)' `
  ('{0} | {1} | {2}' -f (Format-TallyState $tallyEmpty), (Format-TallyState $tallyStep1), [object]::ReferenceEquals($tallyEmpty, $tallyStep1)) `
  ('0/0/0/0/[] | 1/0/1/0/[' + $TALLY_TEXT_FRAGMENT + '] | False')
$formatZero = Invoke-TallyFormat -Site '복귀 루프 마감까지' -Tally $tallyEmpty
Check-Equal '§4 Format: 미정 0 이면 빈 글(줄 없음)' ('{0}:[{1}]' -f ($formatZero -is [string]), $formatZero) 'True:[]'
$formatLine = Invoke-TallyFormat -Site '복귀 루프 필드 확정까지' -Tally $tallyStep6
Check-Equal '§4 Format: 정확한 글 - [진단] 머리 · 자리 그대로 · 표본 수 · 사유별 수(빈 판독 · 조각 · 시계 차례) · 마지막 미정 판독 · 끝말 (판정에 쓰지 않음)' $formatLine `
  (Get-UndecidedLineExpected -Site '복귀 루프 필드 확정까지' -Count 6 -Empty 1 -Fragment 2 -Timer 3 -LastText $TALLY_TEXT_TIMER)
$longText = $TALLY_TEXT_FRAGMENT * 4   # 60자 넘는 판독문 - 재입장 대기 요약 줄은 60자에서 자르지만 이 줄은 자르지 않습니다(표지 자리가 분류를 가름 - 단계 1 결정과 같음)
$longSample = Get-SampleObject -Text $longText
$formatLong = Invoke-TallyFormat -Site '이어받기 시작 미결 마감까지' -Tally (Invoke-TallyStep $tallyEmpty $longSample)
Check-Equal '§4 Format: 판독문을 자르지 않음 (60자 넘는 조각 판독문 그대로)' ('{0} | {1}/{2} | {3}' -f ($longText.Length -gt 60), $longSample.State, $longSample.Reason, $formatLong) `
  ('True | hud-undecided/fragment | ' + (Get-UndecidedLineExpected -Site '이어받기 시작 미결 마감까지' -Count 1 -Empty 0 -Fragment 1 -Timer 0 -LastText $longText))
$braceSite = "재입장 대기('다시 하기' 뒤 입장 대기) 필드 확정까지"
$braceSample = Get-SampleObject -Text $TALLY_TEXT_BRACES
$formatBrace = Invoke-TallyFormat -Site $braceSite -Tally (Invoke-TallyStep $tallyEmpty $braceSample)
Check-Equal '§4 Format: 중괄호 · 홑따옴표가 든 판독문 · 홑따옴표가 든 자리(재입장 대기 문맥)도 글자 그대로' ('{0}/{1} | {2}' -f $braceSample.State, $braceSample.Reason, $formatBrace) `
  ('hud-undecided/fragment | ' + (Get-UndecidedLineExpected -Site $braceSite -Count 1 -Empty 0 -Fragment 1 -Timer 0 -LastText $TALLY_TEXT_BRACES))
# 기록 - Write-RunLog 모의(실제 서명 param([string]$Message)). §3 이 워커 함수를 다시 올린 뒤 자기 모의로 덮으므로 여기 모의는 §4 안에서만 쓰입니다
$script:tallyWritten = New-Object System.Collections.Generic.List[string]
function Write-RunLog { param([string]$Message) $script:tallyWritten.Add($Message) }
try { Write-AbyssLocationUndecidedLine -Site '복귀 루프 마감까지' -Tally $tallyEmpty } catch { $script:tallyWritten.Add('threw') }
$writtenAfterZero = $script:tallyWritten.Count
try { Write-AbyssLocationUndecidedLine -Site '복귀 루프 필드 확정까지' -Tally $tallyStep6 } catch { $script:tallyWritten.Add('threw') }
Check-Equal '§4 Write: 미정 0 이면 기록 0 · 미정이 있으면 그 줄 글 한 줄을 그대로 기록' ('{0} | {1} | {2}' -f $writtenAfterZero, $script:tallyWritten.Count, (@($script:tallyWritten) -join ' || ')) `
  ('0 | 1 | ' + (Get-UndecidedLineExpected -Site '복귀 루프 필드 확정까지' -Count 6 -Empty 1 -Fragment 2 -Timer 3 -LastText $TALLY_TEXT_TIMER))

# ── §2 · §3 진리표 자료 (개발 PC) ──
$imageRoot = Join-Path $projectRoot '던전이미지'
$corpusPath = $(if ($CorpusPath) { $CorpusPath } else { Join-Path $imageRoot '어비스\20261123_필드표본분류기_진리표\location_corpus.json' })
if (-not (Test-Path -LiteralPath $imageRoot)) {
  "SKIP §2 · §3 진리표 자료: 던전이미지 폴더가 없어 건너뜁니다 (로컬 전용 - 개발 PC 외): $imageRoot"
  exit $fails
}
if (-not (Test-Path -LiteralPath $corpusPath)) { "FAIL §2 · §3 준비: 진리표 자료가 없습니다 (던전이미지 는 있음 - 파일 이동이 진리표를 조용히 끄지 않게): $corpusPath"; $fails++; exit $fails }
$corpus = Get-Content -LiteralPath $corpusPath -Raw -Encoding UTF8 | ConvertFrom-Json

# §2 기록 판독문 - 실물 Test-InDungeonQuest 에 판독문을 넣어(판독 함수만 대역) 던전명 판정 · 정규화까지 실물로
$rgQuestTracker = @(980, 150, 285, 117)
$ocrKoreanEngine = $null
Invoke-Expression ([string]$functionAsts['Test-InDungeonQuest'].Extent.Text)
$script:corpusText = ''
function Get-GameRegionOcrText { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine, [switch]$BinaryWhiteText, [switch]$ThrowOnWindowRectFailure) return $script:corpusText }
$stringMismatch = @()
$stringStates = @{}
foreach ($stringRow in @($corpus.strings)) {
  $script:corpusText = [string]$stringRow.text
  $questVisible = [bool](Test-InDungeonQuest -Game $null)
  $result = Invoke-ClassifierRow -Valid $true -Hud $true -Quest $questVisible -Text $script:lastQuestTrackerText
  $stringStates[$stringRow.id] = $result.State
  if (('{0}/{1}' -f $result.State, $result.Reason) -ne ('{0}/{1}' -f $stringRow.expect_state, $stringRow.expect_reason)) { $stringMismatch += [string]$stringRow.id }
}
# 2026-11-29 자료 2판: 11-29 실기 판독문 넷(T103 ~ T106 · 던전 안)이 더해져 103 → 107 · T046('들리어') · T102('이내로')가 필드 후보에서 미정 조각으로
Check-Equal '§2 기록 판독문 107개: 기준 구현과 같은 상태 · 사유 (다른 행 번호)' $(if ($stringMismatch.Count -eq 0) { '0' } else { $stringMismatch -join ',' }) '0'
Check-Equal '§2 개수' @($corpus.strings).Count 107
$fieldStrings = @($corpus.strings | Where-Object { $_.truth -eq 'field' })
$insideStrings = @($corpus.strings | Where-Object { $_.truth -eq 'inside' })
Check-Equal '§2 필드 판독문 14개 → 모두 필드 후보' ('{0}/{1}' -f @($fieldStrings | Where-Object { $stringStates[$_.id] -eq 'field-candidate' }).Count, $fieldStrings.Count) '14/14'
Check-Equal '§2 던전 안 판독문 93개 → 필드 후보 4개 (던전명만 보던 옛 판정이면 68)' ('{0}/{1}' -f @($insideStrings | Where-Object { $stringStates[$_.id] -eq 'field-candidate' }).Count, $insideStrings.Count) '4/93'
# 행 번호 고정 - T106 은 11-29 실기의 남은 오판(조각 없는 판독 - 누적 규칙이 막음) · T046 · T102 는 2판에서 빠짐(위 주석)
Check-Equal '§2 던전 안인데 필드 후보인 판독문 - 행 번호 고정(기준 구현의 기대 상태와 따로)' (@($insideStrings | Where-Object { $stringStates[$_.id] -eq 'field-candidate' } | ForEach-Object { [string]$_.id } | Sort-Object) -join ',') 'T008,T019,T071,T106'

# §3 그림 재생 - 워커 판독 경로 그대로(사망 퇴장 시험 §2 꼴): 워커 함수 · 안전한 최상위 대입을 올리고 캡처의 화면 취득 한 줄만 그림 복사
$ocrUnavailable = ''
try {
  Add-Type -AssemblyName System.Drawing
  Add-Type -AssemblyName System.Runtime.WindowsRuntime
  [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
  [Windows.Graphics.Imaging.BitmapPixelFormat, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
  [Windows.Globalization.Language, Windows.Globalization, ContentType=WindowsRuntime] | Out-Null
  [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null
  $asTaskMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 } | Select-Object -First 1
  $replayKoreanEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('ko')))
  $replayEnglishEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('en-US')))
} catch { $ocrUnavailable = $_.Exception.Message }
if ((-not $replayKoreanEngine) -or (-not $replayEnglishEngine)) {
  "SKIP §3 그림 재생: ko · en-US OCR 엔진을 만들 수 없어 건너뜁니다 (언어 팩 없음) $ocrUnavailable"
  exit $fails
}
foreach ($functionName in @($functionAsts.Keys)) { Invoke-Expression ([string]$functionAsts[$functionName].Extent.Text) }
$config = $null
function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }
function Get-ConfigInteger { param([object]$Root, [string[]]$Path, $Default, $Minimum, $Maximum) return $Default }
function Get-ConfigBoolean { param([object]$Root, [string[]]$Path, $Default) return $Default }
$UNSAFE_RIGHT = 'Mutex|Start-Process|Add-Type|New-Item|Set-Content|Out-File|Add-Content|Remove-Item|Register-|Start-Job|WriteAll|Copy-Item|Move-Item|Invoke-|\bexit\b|\[HoneyNogi|Get-Process|Stop-Process|ComObject|\.Open\(|ReadAllText|Get-Content|ConvertFrom-Json|New-Object\s+System\.IO'
foreach ($statement in $workerAst.EndBlock.Statements) {
  if ($statement -isnot [System.Management.Automation.Language.AssignmentStatementAst]) { continue }
  if ($statement.Left.Extent.Text -eq '$null') { continue }
  if ($statement.Right.Extent.Text -match $UNSAFE_RIGHT) { continue }
  try { Invoke-Expression $statement.Extent.Text } catch { }
}
$ErrorActionPreference = 'Continue'
$ocrKoreanEngine = $replayKoreanEngine
$ocrEnglishEngine = $replayEnglishEngine
Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static int WindowWidth, WindowHeight;
  public static bool GetWindowRect(IntPtr hWnd, out RECT rect) { rect = new RECT(); rect.Right = WindowWidth; rect.Bottom = WindowHeight; return true; }
  public static bool IsIconic(IntPtr hWnd) { return false; }
}
'@
$fakeGame = [System.Diagnostics.Process]::GetCurrentProcess()
function Wait-GameUncoveredForRead { param($Game) return $false }   # 여기서는 안 가려진 게임만 - 가려진 때는 test_cover_read_entry
$captureSource = [string]$functionAsts['Get-GameRegionCapture'].Extent.Text
$screenCopyLine = '$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)'
Check-Equal '§3 재생 전제: 기다리는 함수는 위의 대역이 걸려 있음 (실물이면 게임이 꺼진 것으로 보고 이 시험을 끝낼 수 있음)' ([string](Get-Command Wait-GameUncoveredForRead).Definition).Trim() 'param($Game) return $false'
$screenCopyCalls = @($functionAsts['Get-GameRegionCapture'].FindAll({ param($node) ($node -is [System.Management.Automation.Language.InvokeMemberExpressionAst]) -and ([string]$node.Extent.Text -eq $screenCopyLine) }, $true))
Check-Equal '§3 재생 전제: 워커 캡처 본문의 화면 취득 호출 1곳 · 글로도 1곳(주석 속 같은 글 0 - 그 줄만 그림 복사로 바꿈)' ('{0}/{1}' -f $screenCopyCalls.Count, ([regex]::Matches($captureSource, [regex]::Escape($screenCopyLine))).Count) '1/1'
$script:replayWindow = $null
function Copy-ReplayRegion {
  param($Graphics, [int]$Left, [int]$Top, [int]$Width, [int]$Height)
  $Graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
  $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $Graphics.DrawImage($script:replayWindow, (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)), (New-Object System.Drawing.Rectangle($Left, $Top, $Width, $Height)), [System.Drawing.GraphicsUnit]::Pixel)
}
Invoke-Expression ($captureSource.Replace($screenCopyLine, 'Copy-ReplayRegion -Graphics $sourceGraphics -Left $cropLeft -Top $cropTop -Width $cropWidth -Height $cropHeight'))
function Test-BlankCapture { param($Bitmap) return $false }
function Register-CaptureSuccess { $script:screenCaptureFailing = $false }
function Register-CaptureFailure { param($GameWindowIssue) $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true }
function Write-RunLog { param([string]$Message) }
$script:captureFailSerial = 0; $script:captureLossSerial = 0

$missingImages = @()
$imageMismatch = @()
$imageStates = @{}
$imageReasons = @{}
$forcedHudStates = @{}
$sha1 = [System.Security.Cryptography.SHA1]::Create()
foreach ($imageRow in @($corpus.images)) {
  $imagePath = Join-Path $imageRoot ([string]$imageRow.rel)
  if (-not (Test-Path -LiteralPath $imagePath)) { $missingImages += [string]$imageRow.id; continue }
  if ($script:replayWindow) { $script:replayWindow.Dispose(); $script:replayWindow = $null }
  $script:replayWindow = New-Object System.Drawing.Bitmap($imagePath)
  [HoneyNogiInput]::WindowWidth = $script:replayWindow.Width; [HoneyNogiInput]::WindowHeight = $script:replayWindow.Height
  $script:screenCaptureFailing = $false
  $serialBefore = $script:captureFailSerial
  $hudVisible = [bool](Test-HomeEndEscHud -Game $fakeGame)
  $questVisible = [bool](Test-InDungeonQuest -Game $fakeGame)
  $trackerText = [string]$script:lastQuestTrackerText
  $sampleValid = (-not $script:screenCaptureFailing) -and ($script:captureFailSerial -eq $serialBefore)
  $result = Invoke-ClassifierRow -Valid $sampleValid -Hud $hudVisible -Quest $questVisible -Text $trackerText
  $imageStates[$imageRow.id] = $result.State
  $imageReasons[$imageRow.id] = $result.Reason
  $forcedHudStates[$imageRow.id] = (Invoke-ClassifierRow -Valid $sampleValid -Hud $true -Quest $questVisible -Text $trackerText).State
  if (('{0}/{1}' -f $result.State, $result.Reason) -ne ('{0}/{1}' -f $imageRow.expect_state, $imageRow.expect_reason)) {
    $textHash = (($sha1.ComputeHash([Text.Encoding]::UTF8.GetBytes($trackerText)) | ForEach-Object { $_.ToString('x2') }) -join '')
    $imageMismatch += ('{0}({1})' -f $imageRow.id, $(if ($textHash -eq [string]$imageRow.text_sha1) { '판독문 같음 - 분류 차이' } else { '판독문이 측정 때와 다름' }))
  }
}
if ($script:replayWindow) { $script:replayWindow.Dispose() }
Check-Equal '§3 목록 그림이 모두 있음 (없는 행 번호)' $(if ($missingImages.Count -eq 0) { '0' } else { $missingImages -join ',' }) '0'
Check-Equal '§3 그림 재생: 기준 구현과 같은 상태 · 사유 (다른 행)' $(if ($imageMismatch.Count -eq 0) { '0' } else { $imageMismatch -join ',' }) '0'
# 2026-11-29 자료 2판: 11-29 실기 진단 그림 둘이 더해져 266 → 268 - Z01(15:51:03 클리어 감시 거짓 확정 순간 · 던전 안 · 옛 규칙이면 필드 후보 → '들리어' 로 미정 조각) ·
#   Z02(16:32:28 ⓑ 마감 · 필드 → 필드 후보)
Check-Equal '§3 개수' @($corpus.images).Count 268
$fieldHudImages = @($corpus.images | Where-Object { ($_.truth -eq 'field') -and $_.hud })
Check-Equal '§3 필드 HUD 보임 137장 → 필드 후보 135 (빈 판독 2장은 미정)' ('{0}/{1}' -f @($fieldHudImages | Where-Object { $imageStates[$_.id] -eq 'field-candidate' }).Count, $fieldHudImages.Count) '135/137'
$blockedFieldImages = @($fieldHudImages | Where-Object { $imageStates[$_.id] -ne 'field-candidate' } | ForEach-Object { '{0}:{1}/{2}' -f $_.id, $imageStates[$_.id], $imageReasons[$_.id] } | Sort-Object)
Check-Equal '§3 필드인데 막히는 그림 - 행 번호 · 사유 고정(개수만 보면 다른 두 장으로 바뀌어도 통과)' ($blockedFieldImages -join ',') 'X027:hud-undecided/empty,X095:hud-undecided/empty'
# 2026-11-29 자료 2판: Nh14m27s04 는 '이내로' 조각으로 빠짐 · Z01(11-29 거짓 확정 순간 그림)은 미정 조각이라 이 목록에 없음(그림 재현 - 고치기 전 필드 후보 → 고친 뒤 미정)
$insideCandidates = @($corpus.images | Where-Object { ($_.truth -eq 'inside') -and ($imageStates[$_.id] -eq 'field-candidate') } | ForEach-Object { [string]$_.id } | Sort-Object)
Check-Equal '§3 던전 안 → 필드 후보(남은 오판 - 누적 규칙이 막음) 목록' ($insideCandidates -join ',') 'Nh14m31s35,S006,S071,S106,X138'
$otherTruthImages = @($corpus.images | Where-Object { @('field', 'inside') -notcontains [string]$_.truth } | ForEach-Object { '{0}:{1}' -f $_.id, $_.truth } | Sort-Object)
Check-Equal '§3 진리값이 없는 그림 1장(진리값 표본이 아니라 두 구현의 교차 대조 표본 - 위 개수 · 목록 행에는 들지 않음)' ($otherTruthImages -join ',') 'Nh14m39s44:unknown-truth'
# 공지 게시판 그림(측정 3 의 P01 ~ P08): 공지가 덮은 7장은 이 PC 에서 HUD 가 가려져 no-hud 입니다. HUD 가 공지 위로 읽히는 PC 를 가정해 HUD 만 참으로 놓으면 모두 필드 후보
# (복귀 루프는 필드 확정 뒤에야 공지를 닫으므로, 이 그림들이 미정으로 읽히면 공지에 닿지 못합니다 - 설계 1.1 · 9절)
$noticeImages = @($corpus.images | Where-Object { [string]$_.id -cmatch '^P\d\d$' })
Check-Equal '§3 공지 그림 8장: 실제 HUD 로는 no-hud 7 · 필드 후보 1 / HUD 를 참으로 놓으면 필드 후보 8' ('{0}·{1} / {2}' -f @($noticeImages | Where-Object { $imageStates[$_.id] -eq 'no-hud' }).Count,
  @($noticeImages | Where-Object { $imageStates[$_.id] -eq 'field-candidate' }).Count, @($noticeImages | Where-Object { $forcedHudStates[$_.id] -eq 'field-candidate' }).Count) '7·1 / 8'

# 끝 행 - 같은 프로세스에서 부른 워커 함수가 exit 로 시험을 끝내면 이 줄이 없습니다(러너는 FAIL 줄과 종료 코드만 봄 - 변이 도구의 전체 실행과 사람이 이 줄로 완주를 확인)
# 2026-11-28 단계 2: §4 13행이 더해져 70 → 83 (§0 은 행 수 그대로 - 정의 수 · exit 행이 집계 함수 넷을 함께 봄)
# 2026-11-29 고침_추적기깨짐: §1 '들리어' 8행 · '이내로' 4행(옛 짝 행의 뜻을 바꾼 1행 포함 - 더한 것은 3)이 더해져 83 → 94 (§0 · §2 · §3 은 행 수 그대로 - 값만 바뀜)
# 2026-12-27: 읽는 입구의 기다림을 대역으로 덮은 것을 보는 두 행(§0 · §3)이 더해져 94 → 96
Check-Equal '끝: 이 줄 앞까지 돈 행 수' $script:rowCount 96
exit $fails
