# 어비스 위치 표본 분류(필드 표본 분류기 C) 진리표 (설계 .claude\설계\필드표본분류기\설계_v1.2.md 1.1 · 4.1 - 2026-11-23 신설 · 1단계: 호출부 0곳)
# 문제: 'HUD 보임 + 추적기에 던전명 없음' 을 곧바로 필드로 세어, 던전 안(보스 이펙트 · 입장 과도 · '정박' 이 깨진 판독)을 필드로 오판 - 이슈 목록 1절 C 카드.
# 여기서 고정하는 것:
#   §0 소스 - 표지 · 조각 · 시계 상수 여섯(워커 최상위 대입 1곳씩 · 값) · 분류 함수 넷(있음 · 함수 안 exit 0건 - 같은 프로세스에서 부르기 전에 단언:
#      exit 는 행이 아니라 시험을 끝내 FAIL 줄 없이 통과로 보일 수 있음) · 1단계 호출부 0곳(분류기만 넣어 동작 변화 0 - 호출부 단계에서 이 행을 갱신)
#   §1 순수 분류 행 - 다섯 상태 차례(무효 > HUD 없음 > 던전명 > 빈 판독 · 조각 · 시계 > 필드 후보) · 표지 앞부분만 · '클리' 제외(앞말 '…전' · '냥터' ·
#      진행 분수) · 던전 시계 · '부활' + '이내' 가 함께여도 조각 아님 · 객체 반환
#   §2 기록 판독문 103개 · §3 그림 재생 266장(개발 PC - 던전이미지\어비스\20261123_필드표본분류기_진리표\location_corpus.json · 던전이미지 가 없으면
#      SKIP · 있는데 자료나 목록 그림이 없으면 FAIL). 기대 상태는 기준 구현(파이썬 - 11-23 측정 자료에 지금 규칙을 적용 · 11-27 다시 만듦)이 낸 값이고, 이 시험은 워커 구현이 실제 판독 경로
#      (§2 는 실물 Test-InDungeonQuest 에 판독문을 넣음 · §3 은 캡처의 화면 취득 한 줄만 그림 복사)로 같은 결과를 내는지 대조합니다
#   2026-11-27 설계 리뷰 · 점검 반영: 정의 수(이 시험은 첫 정의를 돌리고 워커 실물은 나중 정의를 씀) · 판독 경로 함수 묶음의 재정의 · exit · 상수가 워커 전체에서
#      한 번만 대입되는지 · Text 보존 · 던전명 > 빈 판독 · 좁힌 두 식의 경계(진행 분수는 '클리어N/' 꼴만 · 시계는 왼쪽 두 자리 이상 + 구분자 : . • 셋 - 관측한 꼴만 받음) ·
#      조각 범위(표지 셋 각각 · 맨 앞 · 가장 앞 · 처음 나오는 자리) · 앞말 창 · 분수 뒤 탐색 · 기준 구현의 기대 상태와 따로 고정한 행 번호(필드인데 막히는 그림 ·
#      던전 안인데 필드 후보인 판독문 - 두 구현과 자료를 같은 틀린 규칙으로 함께 바꿔도 이 행들은 움직이지 않음) · 끝 행(중간에 조용히 끝나면 그 줄이 없음)
#   2026-11-27 설계 리뷰 2/2-가 반영: '부활' + '이내' 짝 규칙을 뺌 - 그 짝이 혼자 가른 관측 표본이 0 이라 관측을 하나도 바꾸지 않는 규칙이었음
#      (상수 일곱 → 여섯 · 짝 행은 '함께여도 조각 아님' 한 행으로)
# 판독문 원문에는 캐릭터 이름이 들 수 있어 출력하지 않습니다(행 번호 · 상태만).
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
$CLASSIFIER_CONSTANTS = @('abyssLocationMarkers', 'abyssLocationNameFragments', 'abyssLocationClearToken', 'abyssLocationClearSkipPrefixes',
  'abyssLocationClearProgressPattern', 'abyssLocationTimerPattern')
# 정의 수 - 이 시험은 같은 이름의 첫 정의를 뽑아 돌리지만 워커 실물은 나중 정의가 앞 정의를 덮습니다 (없는 함수는 0 으로 찍힘)
Check-Equal '§0 정의 수: 분류 함수 넷이 워커에 1개씩 (다시 정의하면 실물은 나중 정의를 씀)' (@($CLASSIFIER_FUNCTIONS | ForEach-Object { [int]$definitionTotals[$_] }) -join ' · ') '1 · 1 · 1 · 1'
# 판독 경로 - §2 · §3 이 같은 프로세스에서 실물로 부르는 판독 함수 둘과 거기서 닿는 워커 함수 묶음: 다시 정의된 것 0 · exit 가 든 것 0
#   (exit 는 행이 아니라 시험을 끝내 FAIL 줄 없이 통과로 보일 수 있음 - 아래에서 대역으로 덮는 함수도 덮기 전 실물 기준으로 봄)
$READ_ROOTS = @('Test-InDungeonQuest', 'Test-HomeEndEscHud')
$readPath = New-Object System.Collections.Generic.List[string]
$readQueue = New-Object System.Collections.Queue
foreach ($rootName in $READ_ROOTS) { $readQueue.Enqueue($rootName); $readPath.Add($rootName) }
while ($readQueue.Count -gt 0) {
  $readName = [string]$readQueue.Dequeue()
  if (-not $functionAsts.ContainsKey($readName)) { continue }
  foreach ($commandAst in $functionAsts[$readName].FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true)) {
    $calleeName = [string]$commandAst.GetCommandName()
    if ($calleeName -and $functionAsts.ContainsKey($calleeName) -and (-not $readPath.Contains($calleeName))) { $readPath.Add($calleeName); $readQueue.Enqueue($calleeName) }
  }
}
$readPathBad = @($readPath | Where-Object {
    (-not $functionAsts.ContainsKey($_)) -or ([int]$definitionTotals[$_] -ne 1) -or
    (@($functionAsts[$_].FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count -gt 0)
  } | Sort-Object)
Check-Equal '§0 판독 경로: 판독 함수 둘과 거기서 닿는 워커 함수 가운데 없거나 · 다시 정의됐거나 · exit 가 든 것 (이름)' $(if ($readPathBad.Count -eq 0) { '없음' } else { $readPathBad -join ',' }) '없음'
$exitCounts = foreach ($functionName in $CLASSIFIER_FUNCTIONS) {
  if ($functionAsts.ContainsKey($functionName)) { @($functionAsts[$functionName].FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count } else { '없음' }
}
Check-Equal '§0 정적: 분류 함수 넷 안 exit 0건 (같은 프로세스 실행 - exit 는 시험을 FAIL 줄 없이 끝냄)' (@($exitCounts) -join ' · ') '0 · 0 · 0 · 0'
if ((@($exitCounts) -join ' · ') -ne '0 · 0 · 0 · 0') { exit $fails }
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
Check-Equal '§0 캡처: 표지 | 던전명 조각 | 클리 | 앞말 | 진행 분수 | 시계 (배열은 원소 수:원소¦원소 - 바꾸면 진리표 자료도 다시 만듦)' `
  ('{0} | {1} | {2} | {3} | {4} | {5}' -f (Format-ConstantList $abyssLocationMarkers), (Format-ConstantList $abyssLocationNameFragments), $abyssLocationClearToken,
    (Format-ConstantList $abyssLocationClearSkipPrefixes), $abyssLocationClearProgressPattern, $abyssLocationTimerPattern) `
  '3:[주간¦주간목표¦모험가 | 1:허상 | 클리 | 2:전¦냥터 | ^클리어\d/ | \d{2}[:.•]\d{2}'
$classifierCalls = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($CLASSIFIER_FUNCTIONS -contains $node.GetCommandName()) }, $true))
$outsideCalls = @($classifierCalls | Where-Object {
    $owner = $_.Parent
    while (($null -ne $owner) -and ($owner -isnot [System.Management.Automation.Language.FunctionDefinitionAst])) { $owner = $owner.Parent }
    -not (($null -ne $owner) -and ($CLASSIFIER_FUNCTIONS -contains $owner.Name))
  })
Check-Equal '§0 1단계: 분류 함수를 분류 함수 밖에서 부르는 곳 0 (동작 변화 0 - 호출부 단계에서 이 행을 갱신)' $outsideCalls.Count 0
# 던전명 키워드는 §1 앞에 올립니다 - 비어 있으면 '분류 함수가 판독문에서 던전명을 다시 판정' 하는 변화가 §1 에서 한 번도 돌지 않아 그 행이 빈 목록을 잽니다
$allDungeonKeywordsStatement = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq '$allDungeonKeywords') }) | Select-Object -First 1
if ($allDungeonKeywordsStatement) { Invoke-Expression ([string]$allDungeonKeywordsStatement.Extent.Text) }
Check-Equal "§0 던전명 키워드가 올라와 있음('정박' 포함 - §1 의 던전명 재판정 행이 실물을 재게)" (@($allDungeonKeywords) -contains '정박') $true
foreach ($functionName in $CLASSIFIER_FUNCTIONS) { if ($functionAsts.ContainsKey($functionName)) { Invoke-Expression ([string]$functionAsts[$functionName].Extent.Text) } }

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
Check-Equal '§1 표지 뒤 조각은 보지 않음' (Get-SampleText -Text '추천[주간목표]모험가길드의정기의뢰허상') 'field-candidate/'
Check-Equal '§1 표지 앞 조각은 봄' (Get-SampleText -Text '허상[주간목표]모험가길드') 'hud-undecided/fragment'
Check-Equal "§1 표지 '[주간' 만으로도 자름('목표' · '모험가' 가 깨진 꼴)" (Get-SampleText -Text '추천[주간옥표]오험가길드허상') 'field-candidate/'
Check-Equal "§1 표지 '주간목표' 만으로도 자름('[' · '모험가' 가 깨진 꼴)" (Get-SampleText -Text '추천주간목표]오험가길드허상') 'field-candidate/'
Check-Equal '§1 표지가 판독문 맨 앞이면 범위가 비어 필드 후보(빈 판독과 다름)' (Get-SampleText -Text '모험가길드의정기의뢰허상') 'field-candidate/'
Check-Equal '§1 표지가 여럿이면 가장 앞 표지에서 자름' (Get-SampleText -Text '추천[주간허상모험가길드') 'field-candidate/'
Check-Equal "§1 목록에서 뒤인 표지가 판독문에서는 앞이면 그 자리에서 자름(목록 차례가 아니라 위치가 가장 앞)" (Get-SampleText -Text '추천모험가허상[주간목표]') 'field-candidate/'
Check-Equal '§1 같은 표지가 두 번이면 처음 나오는 자리에서 자름' (Get-SampleText -Text '추천모험가허상모험가') 'field-candidate/'
Check-Equal "§1 '[주간' 이 깨져도 '모험가' 가 표지" (Get-SampleText -Text '목표]모험가길드의정기의뢰(2)•바지클리어') 'field-candidate/'
Check-Equal "§1 '부활' 과 '이내' 가 함께여도 조각 아님(짝 규칙은 뺌 - 그 짝이 혼자 가른 관측 표본 0)" (Get-SampleText -Text '추천부활6회이내') 'field-candidate/'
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
Check-Equal '§2 기록 판독문 103개: 기준 구현과 같은 상태 · 사유 (다른 행 번호)' $(if ($stringMismatch.Count -eq 0) { '0' } else { $stringMismatch -join ',' }) '0'
Check-Equal '§2 개수' @($corpus.strings).Count 103
$fieldStrings = @($corpus.strings | Where-Object { $_.truth -eq 'field' })
$insideStrings = @($corpus.strings | Where-Object { $_.truth -eq 'inside' })
Check-Equal '§2 필드 판독문 14개 → 모두 필드 후보' ('{0}/{1}' -f @($fieldStrings | Where-Object { $stringStates[$_.id] -eq 'field-candidate' }).Count, $fieldStrings.Count) '14/14'
Check-Equal '§2 던전 안 판독문 89개 → 필드 후보 5개 (지금 규칙이면 64)' ('{0}/{1}' -f @($insideStrings | Where-Object { $stringStates[$_.id] -eq 'field-candidate' }).Count, $insideStrings.Count) '5/89'
Check-Equal '§2 던전 안인데 필드 후보인 판독문 - 행 번호 고정(기준 구현의 기대 상태와 따로)' (@($insideStrings | Where-Object { $stringStates[$_.id] -eq 'field-candidate' } | ForEach-Object { [string]$_.id } | Sort-Object) -join ',') 'T008,T019,T046,T071,T102'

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
$captureSource = [string]$functionAsts['Get-GameRegionCapture'].Extent.Text
$screenCopyLine = '$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)'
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
function Register-CaptureFailure { param($GameWindowIssue) $script:captureFailSerial++; $script:screenCaptureFailing = $true }
function Write-RunLog { param([string]$Message) }
$script:captureFailSerial = 0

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
Check-Equal '§3 개수' @($corpus.images).Count 266
$fieldHudImages = @($corpus.images | Where-Object { ($_.truth -eq 'field') -and $_.hud })
Check-Equal '§3 필드 HUD 보임 136장 → 필드 후보 134 (빈 판독 2장은 미정)' ('{0}/{1}' -f @($fieldHudImages | Where-Object { $imageStates[$_.id] -eq 'field-candidate' }).Count, $fieldHudImages.Count) '134/136'
$blockedFieldImages = @($fieldHudImages | Where-Object { $imageStates[$_.id] -ne 'field-candidate' } | ForEach-Object { '{0}:{1}/{2}' -f $_.id, $imageStates[$_.id], $imageReasons[$_.id] } | Sort-Object)
Check-Equal '§3 필드인데 막히는 그림 - 행 번호 · 사유 고정(개수만 보면 다른 두 장으로 바뀌어도 통과)' ($blockedFieldImages -join ',') 'X027:hud-undecided/empty,X095:hud-undecided/empty'
$insideCandidates = @($corpus.images | Where-Object { ($_.truth -eq 'inside') -and ($imageStates[$_.id] -eq 'field-candidate') } | ForEach-Object { [string]$_.id } | Sort-Object)
Check-Equal '§3 던전 안 → 필드 후보(남은 오판 - 누적 규칙이 막음) 목록' ($insideCandidates -join ',') 'Nh14m27s04,Nh14m31s35,S006,S071,S106,X138'
$otherTruthImages = @($corpus.images | Where-Object { @('field', 'inside') -notcontains [string]$_.truth } | ForEach-Object { '{0}:{1}' -f $_.id, $_.truth } | Sort-Object)
Check-Equal '§3 진리값이 없는 그림 1장(진리값 표본이 아니라 두 구현의 교차 대조 표본 - 위 개수 · 목록 행에는 들지 않음)' ($otherTruthImages -join ',') 'Nh14m39s44:unknown-truth'
# 공지 게시판 그림(측정 3 의 P01 ~ P08): 공지가 덮은 7장은 이 PC 에서 HUD 가 가려져 no-hud 입니다. HUD 가 공지 위로 읽히는 PC 를 가정해 HUD 만 참으로 놓으면 모두 필드 후보
# (복귀 루프는 필드 확정 뒤에야 공지를 닫으므로, 이 그림들이 미정으로 읽히면 공지에 닿지 못합니다 - 설계 1.1 · 9절)
$noticeImages = @($corpus.images | Where-Object { [string]$_.id -cmatch '^P\d\d$' })
Check-Equal '§3 공지 그림 8장: 실제 HUD 로는 no-hud 7 · 필드 후보 1 / HUD 를 참으로 놓으면 필드 후보 8' ('{0}·{1} / {2}' -f @($noticeImages | Where-Object { $imageStates[$_.id] -eq 'no-hud' }).Count,
  @($noticeImages | Where-Object { $imageStates[$_.id] -eq 'field-candidate' }).Count, @($noticeImages | Where-Object { $forcedHudStates[$_.id] -eq 'field-candidate' }).Count) '7·1 / 8'

# 끝 행 - 같은 프로세스에서 부른 워커 함수가 exit 로 시험을 끝내면 이 줄이 없습니다(러너는 FAIL 줄과 종료 코드만 봄 - 변이 도구의 전체 실행과 사람이 이 줄로 완주를 확인)
Check-Equal '끝: 이 줄 앞까지 돈 행 수' $script:rowCount 70
exit $fails
