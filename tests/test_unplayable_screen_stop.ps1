# 진행 불가 화면 3종 정지 회귀 - 연결 끊김 창 · 서버 점검 창 · 타이틀 화면 (설계 .claude\설계\점검이벤트\설계_v1.3.md 8.1 - 2026-12-07 신설)
# 사고: 2026-09-03 · 09-06 클리어 대기 중 연결 끊김 창('게임 서버와 연결이 끊어졌습니다 … (ERROR 83 · 25)')에서 600초를 다 쓰고 코드 1(입력 0줄),
#   2026-11-12 06시 점검 창('서버 점검으로 인해 게임에 접속할 수 없습니다') · 타이틀 화면에서 이벤트 정리가 20회전 동안 X 후보를 누른 뒤 코드 1.
#   고친 동작: 공용 스윕(Invoke-PurchasePopupSweep - 세 화면)과 클리어 대기(연결 끊김 창)가 아무것도 누르지 않고 전용 그림(unplayable_*.png)
#   → [완료] 사유 → 코드 4. 캡처 실패 뒤 첫 판정은 무장만 하고(양성이면 보류 값 - 스윕은 클릭 없이 참) 다음 판정이 확정합니다(설계 4.2 · 4.5).
# 절 차례 (실행 차례 - §3 은 실물 판독 함수로 모의를 덮으므로 맨 끝):
#   §0 상수 캡처 · 정적 - 대화 상자 영역 상수 모양(최상위 1곳 · 전체 쓰기 1곳 · 정수 상수 넷 - 맞을 때만 평가) · 새 함수 넷이 하나씩 · 워커 함수 정의가 이름마다 하나(12-08) ·
#      같은 프로세스에서 부르는 실물 함수 안 exit 0건 · 함수 밖으로 빠져나가는 break · continue 0건(실물을 부르기 전에 단언 - exit 는 시험을 끝내고, 빠져나간
#      break · continue 는 시험 반복문 밖이면 시험을 끝내고 안이면 그 반복문이 받아 그 회전의 남은 행이 FAIL 줄 없이 빠짐 - 뒤의 것은 이 정적 행만 막음) ·
#      무장 초기화 문장(캡처 - §2 · §7 이 그대로 평가) · 무장 일련번호와 표식의 쓰기 · 읽기 자리 · 보류 값(판정 반환 = 스윕 비교 · 워커 문자열 상수 둘뿐) ·
#      보류 [안내] 줄 · 정지 문구 셋 · 대화 상자 판독 배율 · 창 좌표 throw 문구 · 새 함수 셋의 하위 명령(두 방향) (사본 하드코딩 금지)
#   §1 순수 판정 진리표(Resolve-UnplayableScreenKind) - 실측 판독문 · 참 조합 · 조각 단독 · 교차 조합 · 입력 칸 분리 · 우선순위 · 빈 글 · 공백 · 대소문자
#   §4 정지 문구(Get-UnplayableStopReason) - 종류 셋 → 캡처 문구 · 모르는 종류 · 보류 throw · 갈래 집합(AST) · 연결 끊김 문구 = 생활 문구 · 종류 ↔ 문구 짝
#   §5 전용 그림(Save-UnplayableScreenDiagnostics) - test_abyss_death_exit §1 행을 접두만 바꿔 옮김 (+ 창 핸들 인자 정적 · 정렬 키 고정물의 차례를 서로 엇갈림 ·
#      캡처 실패 중에 시작한 상태 무변화(플래그 · 일련번호 · 그림 · 샘 · 이 호출의 로그 줄 · 탐침 사건) · 캡처 계층 호출 0 정적 - 12-08 형제 시험 점검)
#   §2 화면 함수(Get-UnplayableScreenKind) - 모의 판독 · 대피의 호출 차례 · 판독 인자 · 무장 행 A1 ~ A11 · 창 좌표 throw 를 그대로 올림 A12 · A12b ·
#      판정 안 대피 · 하단 판독이 받은 게임 A13
#   §6 배선 - 스윕 · 클리어 대기의 문장 차례 · 본문 · 조건 글 · 허용 목록 · 판정 자리 수 · 스윕 호출의 회전 범위(24)
#   §7 실행 행 - 원문 스윕 S1 ~ S11b(시작 반복 셋) · 클리어 대기 블록 C1 ~ C8b · 회전 구간 C9a ~ C9j(명령 · 하위 명령 · 변수 두 방향 준비 검사 · 실행 때 해석 대조)
#   §3 오프라인 재생(개발 PC) - 워커 캡처 본문의 화면 취득 한 줄만 그림 복사로 바꿔 실제 한국어 엔진으로 판정(판독문은 길이 · SHA1 만 출력)
# 모의 판독의 실패는 실물 등록과 같은 효과로 흉내 냅니다: 일련번호 +1 · 플래그 참 · 빈 글. 복구(성공 캡처)는 플래그만 거짓(일련번호 그대로).
# 고치기 전(새 함수 · 배선 없음)에는 절마다 준비 FAIL 줄을 내고 건너뜁니다 - 시험이 죽지 않고 FAIL 로 끝남.
# 끝 확인: 본문 try 를 끝까지 돌지 못하면(행 밖으로 샌 break · continue · exit · 오류) finally 가 FAIL 한 줄을 남깁니다(본문 완주 표지). 시험 반복문 안에서
#   부른 실물이 낸 break · continue 는 그 반복문이 받아 본문이 끝까지 돌므로 표지가 못 받습니다 - §0 정적 행(빠져나가는 break · continue 0건)이 막음.
param([string]$WorkerPath = '', [switch]$SkipReplay)
$fails = 0
# 행 밖으로 샌 오류는 FAIL 로 셉니다 (2026-12-07 변이 7c: 진단 함수의 catch 를 지우자 §5 중간의 .NET 예외가 본문 try 를 통째로 끝냈고, catch 가 없어
# 아래 'exit $fails' 가 그때까지의 FAIL 수 0 으로 끝나 통과로 셌음). 본문 try 밖(§0 · 준비)의 문장 종료 오류는 trap 이 없으면 그 문장만 조용히 빠지고
# 다음 문장으로 갑니다 - 행이 FAIL 줄 없이 사라짐. trap 은 FAIL 한 줄을 남기고 다음 문장(본문 try 안에서 났으면 finally 정리 뒤 try 다음)으로 이어 갑니다.
# 함수 밖으로 빠져나간 break · continue 와 같은 프로세스의 exit 는 오류가 아니라 trap 이 보지 못합니다 - 본문을 끝내는 것은 본문 완주 표지(본문 try 의
# finally)가 받고, 시험 반복문 안에서 샌 break · continue 는 §0 정적 행만 막습니다(아래 표지 주석)
trap {
  "FAIL 행 밖으로 오류가 샜습니다 (줄 $($_.InvocationInfo.ScriptLineNumber)): $($_.Exception.Message)"
  $script:fails++
  continue
}
$projectRoot = Split-Path -Parent $PSScriptRoot
[Console]::OutputEncoding = [Text.Encoding]::UTF8
Add-Type -AssemblyName System.Drawing
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -ceq "$Expected") { "OK   $Name" }
  else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }
}
function Check-True {
  param([string]$Name, [bool]$Condition, [string]$Detail = '')
  if ($Condition) { "OK   $Name" }
  else { "FAIL $Name ($Detail)"; $script:fails++ }
}
function Write-SectionFail {
  # 절 준비가 안 됐을 때 FAIL 한 줄 (고치기 전 - 시험이 죽지 않고 FAIL 로 끝남). 최상위에서만 부름(출력이 곧 결과 줄)
  param([string]$Message)
  "FAIL $Message"
  $script:fails++
}

# ── 준비: 워커 AST ──
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
if (-not $WorkerPath) { $WorkerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1' }
$workerTokens = $null; $parseErrors = $null
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($WorkerPath, [ref]$workerTokens, [ref]$parseErrors)
if ($parseErrors.Count -gt 0) { "FAIL 준비: 워커 파싱 오류 $($parseErrors.Count)건 - $($parseErrors[0].Message)"; exit 1 }
$workerLines = [IO.File]::ReadAllLines($WorkerPath)

# AST 형 줄임 - 조건식 · FindAll 술어에서 씁니다
$T_Function = [System.Management.Automation.Language.FunctionDefinitionAst]
$T_Assign = [System.Management.Automation.Language.AssignmentStatementAst]
$T_Variable = [System.Management.Automation.Language.VariableExpressionAst]
$T_Convert = [System.Management.Automation.Language.ConvertExpressionAst]
$T_Unary = [System.Management.Automation.Language.UnaryExpressionAst]
$T_If = [System.Management.Automation.Language.IfStatementAst]
$T_While = [System.Management.Automation.Language.WhileStatementAst]
$T_For = [System.Management.Automation.Language.ForStatementAst]
$T_ForEach = [System.Management.Automation.Language.ForEachStatementAst]
$T_Loop = [System.Management.Automation.Language.LoopStatementAst]
$T_ScriptBlockExpr = [System.Management.Automation.Language.ScriptBlockExpressionAst]
$T_Command = [System.Management.Automation.Language.CommandAst]
$T_CommandExpr = [System.Management.Automation.Language.CommandExpressionAst]
$T_CommandParameter = [System.Management.Automation.Language.CommandParameterAst]
$T_Pipeline = [System.Management.Automation.Language.PipelineAst]
$T_Return = [System.Management.Automation.Language.ReturnStatementAst]
$T_Exit = [System.Management.Automation.Language.ExitStatementAst]
$T_String = [System.Management.Automation.Language.StringConstantExpressionAst]
$T_Continue = [System.Management.Automation.Language.ContinueStatementAst]
$T_Break = [System.Management.Automation.Language.BreakStatementAst]
$T_Throw = [System.Management.Automation.Language.ThrowStatementAst]
$T_Labeled = [System.Management.Automation.Language.LabeledStatementAst]
$T_Trap = [System.Management.Automation.Language.TrapStatementAst]
$T_InvokeMember = [System.Management.Automation.Language.InvokeMemberExpressionAst]
$T_Constant = [System.Management.Automation.Language.ConstantExpressionAst]
$T_Index = [System.Management.Automation.Language.IndexExpressionAst]
$INC_DEC_TOKENS = @('PlusPlus', 'MinusMinus', 'PostfixPlusPlus', 'PostfixMinusMinus')
$AUTOMATIC_VARIABLES = @('true', 'false', 'null', '_', 'PSItem', 'PSBoundParameters', 'args', 'this', 'input', 'Matches', 'Error', 'LASTEXITCODE',
  'ErrorActionPreference', 'PSScriptRoot', 'MyInvocation')

# 함수 정의 - 이름별 첫 정의 · 정의 수 (새 함수가 둘씩 생기면 §0 이 잡음)
$functionAsts = @{}
$functionDefinitionCounts = @{}
foreach ($functionAst in $workerAst.FindAll({ param($node) $node -is $T_Function }, $true)) {
  if (-not $functionAsts.ContainsKey($functionAst.Name)) { $functionAsts[$functionAst.Name] = $functionAst; $functionDefinitionCounts[$functionAst.Name] = 0 }
  $functionDefinitionCounts[$functionAst.Name] = $functionDefinitionCounts[$functionAst.Name] + 1
}
function Get-WorkerFunctionText {
  param([string]$Name)
  if (-not $functionAsts.ContainsKey($Name)) { throw "워커에서 함수를 찾지 못했습니다: $Name" }
  return [string]$functionAsts[$Name].Extent.Text
}
function Get-WorkerParamBlock {
  # 모의를 실제 서명으로 만들기 위한 원문 param 블록(없으면 대체 블록)
  param([string]$Name, [string]$Fallback)
  if ($functionAsts.ContainsKey($Name) -and $functionAsts[$Name].Body.ParamBlock) { return [string]$functionAsts[$Name].Body.ParamBlock.Extent.Text }
  return $Fallback
}
function Get-NormalizedText {
  # 주석 뺀 사본 + 공백 한 칸 - 글 정확 일치 단언용 (주석에만 걸리는 단언 방지)
  param([string]$Text)
  return ((Remove-SourceComments -Text ([string]$Text)) -replace '\s+', ' ').Trim()
}
function Convert-ExitSentinel {
  # 줄 단독 exit 를 센티널 throw('__EXIT__N')로 바꿉니다 (test_abyss_weekly_loot_popup 과 같은 구현)
  param([string]$Text)
  return ($Text -replace '(?m)^(\s*)exit (\d+)\s*$', '$1throw "__EXIT__$2"')
}
function Convert-RowException {
  # 행 실행 예외 → 'EXIT N'(센티널) 또는 'EXC: 메시지'
  param($ErrorRecord)
  $exceptionMessage = [string]$ErrorRecord.Exception.Message
  if ($exceptionMessage -match '^__EXIT__(\d+)$') { return ('EXIT {0}' -f $Matches[1]) }
  return ('EXC: {0}' -f $exceptionMessage)
}
function Get-ExitStatementCount {
  # 글을 파싱해 남은 exit 문 수 (센티널 변환 뒤 0 이어야 같은 프로세스에서 돌릴 수 있음)
  param([string]$Text)
  $exitTokens = $null; $exitErrors = $null
  $exitAst = [System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$exitTokens, [ref]$exitErrors)
  return @($exitAst.FindAll({ param($node) $node -is $T_Exit }, $true)).Count
}
function Get-TextDigest {
  # 판독문 대신 출력하는 지문(SHA1 앞 12자리) - 캐릭터 · 서버 이름이 시험 출력에 남지 않게
  param([string]$Text)
  $sha = [System.Security.Cryptography.SHA1]::Create()
  try {
    $hashBytes = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes([string]$Text))
    return (-join ($hashBytes | ForEach-Object { $_.ToString('x2') })).Substring(0, 12)
  } finally { $sha.Dispose() }
}
function Get-OwnerFunctionName {
  # 노드를 품은 가장 가까운 함수 이름 (없으면 '<top>')
  param($Node)
  $cursorAst = $Node.Parent
  while ($cursorAst -and -not ($cursorAst -is $T_Function)) { $cursorAst = $cursorAst.Parent }
  if ($cursorAst) { return $cursorAst.Name }
  return '<top>'
}
function Get-AstKey {
  # AST 노드 식별 글 (형 · 시작 · 끝 위치) - 참조 비교 대신 씁니다
  param($Ast)
  if ($null -eq $Ast) { return '(없음)' }
  return ('{0}@{1}-{2}' -f $Ast.GetType().Name, $Ast.Extent.StartOffset, $Ast.Extent.EndOffset)
}
function Test-VariableWrite {
  # 변수 노드가 쓰기 자리인지 (대입 왼쪽 · 형 변환 대입 왼쪽 · ++/-- · foreach 변수)
  param($VariableAst)
  $parentAst = $VariableAst.Parent
  $variableKey = Get-AstKey $VariableAst
  if (($parentAst -is $T_Assign) -and ((Get-AstKey $parentAst.Left) -ceq $variableKey)) { return $true }
  if (($parentAst -is $T_Convert) -and ($parentAst.Parent -is $T_Assign) -and ((Get-AstKey $parentAst.Parent.Left) -ceq (Get-AstKey $parentAst))) { return $true }
  if (($parentAst -is $T_Unary) -and ($INC_DEC_TOKENS -contains [string]$parentAst.TokenKind)) { return $true }
  if (($parentAst -is $T_ForEach) -and ((Get-AstKey $parentAst.Variable) -ceq $variableKey)) { return $true }
  return $false
}
function Get-StringReturnValue {
  # return '<글자>' 꼴 문장이면 그 글자, 아니면 $null
  param($Statement)
  if (-not ($Statement -is $T_Return)) { return $null }
  $returnPipeline = $Statement.Pipeline
  if (-not ($returnPipeline -is $T_Pipeline) -or $returnPipeline.PipelineElements.Count -ne 1) { return $null }
  $returnElement = $returnPipeline.PipelineElements[0]
  if (-not ($returnElement -is $T_CommandExpr) -or -not ($returnElement.Expression -is $T_String)) { return $null }
  return [string]$returnElement.Expression.Value
}
function Get-RunLogStringArgument {
  # Write-RunLog '<글>' 꼴 문장이면 그 글, 아니면 $null
  param($Statement)
  if (-not ($Statement -is $T_Pipeline) -or $Statement.PipelineElements.Count -ne 1) { return $null }
  $logCommand = $Statement.PipelineElements[0]
  if (-not ($logCommand -is $T_Command) -or $logCommand.GetCommandName() -ne 'Write-RunLog' -or $logCommand.CommandElements.Count -ne 2) { return $null }
  if (-not ($logCommand.CommandElements[1] -is $T_String)) { return $null }
  return [string]$logCommand.CommandElements[1].Value
}
function Get-CommandNameList {
  # 노드들 안에서 부르는 명령 이름(중복 없음 · 동적 호출은 '<동적>') - 호출부는 @() 로 받음
  param([object[]]$Nodes)
  $commandNames = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
  foreach ($node in @($Nodes)) {
    if ($null -eq $node) { continue }
    foreach ($commandAst in $node.FindAll({ param($n) $n -is $T_Command }, $true)) {
      $commandName = $commandAst.GetCommandName()
      if (-not $commandName) { $commandName = '<동적>' }
      [void]$commandNames.Add($commandName)
    }
  }
  return @($commandNames)
}
function Compare-NameSets {
  # 두 이름 목록(대소문자 무시)이 같으면 '같음', 다르면 양쪽 차집합 - 두 방향 준비 검사용
  param([object[]]$Actual, [object[]]$Expected)
  $actualSet = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
  $expectedSet = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
  foreach ($actualName in @($Actual)) { if ($null -ne $actualName) { [void]$actualSet.Add([string]$actualName) } }
  foreach ($expectedName in @($Expected)) { if ($null -ne $expectedName) { [void]$expectedSet.Add([string]$expectedName) } }
  $onlyActual = @($actualSet | Where-Object { -not $expectedSet.Contains($_) } | Sort-Object)
  $onlyExpected = @($expectedSet | Where-Object { -not $actualSet.Contains($_) } | Sort-Object)
  if (($onlyActual.Count -eq 0) -and ($onlyExpected.Count -eq 0)) { return '같음' }
  return ('실제에만 [{0}] / 목록에만 [{1}]' -f ($onlyActual -join ', '), ($onlyExpected -join ', '))
}
function Get-CommandArgumentText {
  # 명령 호출의 -이름 인자 글 (-Scale 3 · -Scale:3 둘 다)
  param($CommandAst, [string]$ParameterName)
  $elements = @($CommandAst.CommandElements)
  for ($elementIndex = 0; $elementIndex -lt $elements.Count; $elementIndex++) {
    if (($elements[$elementIndex] -is $T_CommandParameter) -and ($elements[$elementIndex].ParameterName -eq $ParameterName)) {
      if ($elements[$elementIndex].Argument) { return [string]$elements[$elementIndex].Argument.Extent.Text }
      if ($elementIndex + 1 -lt $elements.Count) { return [string]$elements[$elementIndex + 1].Extent.Text }
    }
  }
  return $null
}
function Format-Kind {
  # 판정 결과 표시: 빈 글 → '(빈)', 보류 값 → 'PENDING'
  param($Kind)
  $kindText = [string]$Kind
  if ($kindText -ceq '') { return '(빈)' }
  if ($PENDING -and ($kindText -ceq $PENDING)) { return 'PENDING' }
  return $kindText
}

# ── 준비: 워커 최상위 상수 (config 없음 → 기본값). 숫자를 다시 박지 않고 원문 대입문을 그대로 평가합니다 ──
$config = $null
function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }
function Get-ConfigInteger { param([object]$Root, [string[]]$Path, [int]$Default, [int]$Minimum, [int]$Maximum) return $Default }
function Get-ConfigBoolean { param([object]$Root, [string[]]$Path, [bool]$Default) return $Default }
function Add-ConfigValidationWarning { param([string]$Message) }
$topStatements = @($workerAst.EndBlock.Statements)
function Get-TopAssignments {
  # 워커 최상위(함수 밖 · 블록 밖) 대입문 가운데 왼쪽이 그 변수인 것 - 호출부는 @() 로 받음
  param([string]$Name)
  return @($topStatements | Where-Object { ($_ -is $T_Assign) -and ($_.Left -is $T_Variable) -and ($_.Left.VariablePath.UserPath -eq $Name) })
}
$REQUIRED_CONSTANTS = @('referenceWidth', 'referenceHeight', 'rgClearExit', 'rgPopupClose', 'rgCutsceneTop', 'rgCutsceneBottom', 'reviveEnabled', 'reviveKey',
  'reviveCheckpointLimit', 'reviveDispatchBudget', 'reviveSettleSeconds', 'reviveAnchorSettleMs', 'reviveBlockedWaitSeconds', 'reviveResumeKey',
  'ptStatueRevive', 'ptWipeStatueRevive', 'assistAutoOn', 'assistKey')
foreach ($constantName in $REQUIRED_CONSTANTS) {
  $constantAssignments = @(Get-TopAssignments $constantName)
  if ($constantAssignments.Count -ne 1) { "FAIL 준비: 워커 최상위 `$$constantName 대입문이 $($constantAssignments.Count)곳입니다 (1곳이어야 함)"; exit 1 }
  Invoke-Expression ([string]$constantAssignments[0].Extent.Text)
}
# 대화 상자 영역 상수 (설계 3절 - 스크립트 상수 · config 아님): 최상위 대입문 1곳 · 워커 전체 쓰기 1곳 · 오른쪽 = 정수 상수 넷. 모양을 먼저 보고 맞을 때만 평가합니다
#   (2026-12-07 점검: 오른쪽이 다른 영역 상수나 설정 함수 호출로 바뀌어도 평가는 되고, §2 판독 인자 행은 평가한 그 값끼리 비교해 통과했음. 블록 안 덮어쓰기 ·
#   요소 대입은 최상위 대입만 평가하는 이 시험이 보지 못하는 실행 때 값을 만듦). 쓰기 = 대입 왼쪽 · 형 변환 대입 · ++/-- · foreach 변수 · 요소 대입 왼쪽
$dialogRegionAssignments = @(Get-TopAssignments 'rgUnplayableDialog')
$dialogRegionWrites = @($workerAst.FindAll({ param($node) ($node -is $T_Variable) -and (($node.VariablePath.UserPath -replace '^(script|global):', '') -eq 'rgUnplayableDialog') }, $true) |
    Where-Object { (Test-VariableWrite $_) -or (($_.Parent -is $T_Index) -and ($_.Parent.Parent -is $T_Assign) -and ((Get-AstKey $_.Parent.Parent.Left) -ceq (Get-AstKey $_.Parent))) }).Count
$dialogRegionShape = '(최상위 대입문 1곳 아님)'
if ($dialogRegionAssignments.Count -eq 1) {
  $dialogRegionRight = $dialogRegionAssignments[0].Right
  $dialogRegionShape = '명령 {0} · 변수 {1} · 정수 상수 {2}' -f @($dialogRegionRight.FindAll({ param($node) $node -is $T_Command }, $true)).Count,
    @($dialogRegionRight.FindAll({ param($node) $node -is $T_Variable }, $true)).Count,
    @($dialogRegionRight.FindAll({ param($node) ($node -is $T_Constant) -and ($node.Value -is [int]) }, $true)).Count
}
$haveDialogRegion = ($dialogRegionAssignments.Count -eq 1) -and ($dialogRegionWrites -eq 1) -and ($dialogRegionShape -ceq '명령 0 · 변수 0 · 정수 상수 4')
if ($haveDialogRegion) { Invoke-Expression ([string]$dialogRegionAssignments[0].Extent.Text) }

# 창 좌표를 읽는 함수들을 돌리는 가짜 형 - 시작 Add-Type 은 user32 를 부르므로 같은 이름 · 같은 멤버의 형을 씁니다(test_abyss_death_exit 꼴)
Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static bool RectReadable = true;
  public static int WindowLeft, WindowTop, WindowWidth, WindowHeight;
  public static IntPtr LastHandle;
  public static bool GetWindowRect(IntPtr hWnd, out RECT rect) {
    LastHandle = hWnd;
    rect = new RECT();
    if (!RectReadable) { return false; }
    rect.Left = WindowLeft; rect.Top = WindowTop; rect.Right = WindowLeft + WindowWidth; rect.Bottom = WindowTop + WindowHeight;
    return true;
  }
  public static bool IsIconic(IntPtr hWnd) { return false; }
}
'@
$fakeGame = [System.Diagnostics.Process]::GetCurrentProcess()
function Set-FakeWindow {
  param([int]$Width, [int]$Height)
  [HoneyNogiInput]::WindowLeft = 0; [HoneyNogiInput]::WindowTop = 0; [HoneyNogiInput]::WindowWidth = $Width; [HoneyNogiInput]::WindowHeight = $Height; [HoneyNogiInput]::RectReadable = $true
}

# ── §0 상수 캡처 · 정적 ──
Check-Equal '§0 대화 상자 영역 상수 $rgUnplayableDialog: 워커 최상위 대입문 1곳 · 워커 전체 쓰기 1곳 (블록 안 덮어쓰기 · 요소 대입 없음 - 설계 3절)' `
  ('{0} · {1}' -f $dialogRegionAssignments.Count, $dialogRegionWrites) '1 · 1'
Check-Equal '§0 대화 상자 영역 상수: 오른쪽 = 정수 상수 넷 (명령 0 · 변수 0 - 설정 · 다른 상수를 거치지 않는 스크립트 상수 · 설계 3절)' $dialogRegionShape '명령 0 · 변수 0 · 정수 상수 4'
# 평가값: 원점 ≥ 0 · 폭 · 높이 > 0 · 원점 + 크기 ≤ 기준 크기(워커 최상위 값) - 숫자 오타(예: 높이 한 자리 더)를 재생 그림이 없는 PC 에서도 잡음(2026-12-07 점검 제안)
$dialogRegionValue = '(평가 안 함)'
if ($haveDialogRegion) {
  $regionValues = @($rgUnplayableDialog)
  $regionInside = ($regionValues.Count -eq 4) -and ($regionValues[0] -ge 0) -and ($regionValues[1] -ge 0) -and ($regionValues[2] -gt 0) -and ($regionValues[3] -gt 0) -and
    (($regionValues[0] + $regionValues[2]) -le $referenceWidth) -and (($regionValues[1] + $regionValues[3]) -le $referenceHeight)
  $dialogRegionValue = $(if ($regionInside) { '기준 창 안' } else { '기준 창 밖: ' + ($regionValues -join ',') })
}
Check-Equal '§0 대화 상자 영역 평가값: 폭 · 높이 > 0 · 기준 창(제목줄 포함 기준 좌표계) 안' $dialogRegionValue '기준 창 안'
$NEW_FUNCTIONS = @('Resolve-UnplayableScreenKind', 'Get-UnplayableScreenKind', 'Get-UnplayableStopReason', 'Save-UnplayableScreenDiagnostics')
$newDefinitionCounts = foreach ($newFunctionName in $NEW_FUNCTIONS) { if ($functionDefinitionCounts.ContainsKey($newFunctionName)) { $functionDefinitionCounts[$newFunctionName] } else { 0 } }
Check-Equal '§0 새 함수 넷이 워커에 하나씩 (순수 판정 · 화면 판정 · 정지 문구 · 전용 그림 - 설계 4.1 ~ 4.4)' (@($newDefinitionCounts) -join ' · ') '1 · 1 · 1 · 1'
# 워커 함수 정의가 이름마다 하나 (2026-12-08 형제 시험 점검 검토 - test_abyss_death_exit §0 과 같은 행): 이 시험은 실물을 이름별 첫 정의로 올려 돌립니다(§2 · §5 · §7 의
#   Get-WorkerFunctionText · 정적 행들의 AST). 위 행은 새 함수 넷만 세어, 공용 함수(예: 아래 exit 열의 Get-GameOcrText)에 같은 이름의 둘째 정의가 생기면 운영은 나중 정의를
#   쓰는데 이 시험은 첫 정의를 시험해 그대로 통과했음
$duplicateDefinitionNames = @($functionDefinitionCounts.GetEnumerator() | Where-Object { $_.Value -gt 1 } | ForEach-Object { '{0}({1})' -f $_.Key, $_.Value } | Sort-Object)
Check-Equal '§0 정적: 워커 함수 정의가 이름마다 하나 (이름별 첫 정의를 올려 돌리므로 둘째 정의가 생기면 운영과 다른 함수를 시험함 - 둘 이상인 이름 목록)' `
  ($duplicateDefinitionNames -join ', ') ''
$haveResolve = ($functionDefinitionCounts['Resolve-UnplayableScreenKind'] -eq 1)
$haveJudge = ($functionDefinitionCounts['Get-UnplayableScreenKind'] -eq 1)
$haveStop = ($functionDefinitionCounts['Get-UnplayableStopReason'] -eq 1)
$haveSave = ($functionDefinitionCounts['Save-UnplayableScreenDiagnostics'] -eq 1)
# 정적: 같은 프로세스에서 부르는 실물 함수 안 exit 0건 - 실물을 부르기 전인 여기서 단언합니다(exit 는 catch 로 못 받고 시험을 그 코드로 끝냄 ·
#   FAIL 줄 없이 코드 0 으로 끝나면 러너가 통과로 침). 원문 스윕 · 시작 반복은 exit 를 센티널로 바꿔 돌리므로 여기 없음(§7 준비가 변환 뒤 0 을 단언).
#   §5 사례 함수가 실물로 다시 정의하는 설정 함수 셋도 같은 프로세스에서 돕니다 (2026-12-07 점검에서 목록에 더함)
$EXIT_CHECK_FUNCTIONS = $NEW_FUNCTIONS + @('Resolve-ReviveSample', 'Get-CaptureFailTotalMs', 'Get-ReviveEpisodeAgeMs', 'Register-ReviveDispatch', 'Register-ReviveNoAttempt',
  'Register-RevivePurchasePopup', 'Resolve-ReviveDispatchSkip', 'Reset-ReviveUnseenDeath', 'New-ReviveState', 'Get-GameRegionCapture', 'Invoke-OcrOnBitmap', 'Await-WinRt', 'Get-GameRegionOcrText', 'Get-GameOcrText',
  'Get-ConfigValue', 'Get-ConfigInteger', 'Resolve-ConfigInteger')
$exitCounts = foreach ($exitCheckName in $EXIT_CHECK_FUNCTIONS) {
  if ($functionAsts.ContainsKey($exitCheckName)) { @($functionAsts[$exitCheckName].FindAll({ param($node) $node -is $T_Exit }, $true)).Count } else { '없음' }
}
Check-Equal ('§0 정적: 같은 프로세스에서 부르는 실물 함수 {0}개 안 exit 0건 (실물을 부르기 전 - exit 는 행이 아니라 시험을 끝냄)' -f $EXIT_CHECK_FUNCTIONS.Count) `
  (@($exitCounts) -join ' · ') ((@($EXIT_CHECK_FUNCTIONS | ForEach-Object { '0' })) -join ' · ')
# 정적: 같은 함수들 · 원문 스윕 안 break · continue 가운데 그 함수 안에 감싸는 반복문 · switch · trap 이 없는 것 0건. 그런 문장은 함수 밖으로 빠져나가 부른 쪽의
#   반복문을 끊고, 반복문이 없으면 시험을 코드 0 으로 조용히 끝냅니다 - trap · catch 는 보지 못하고 finally 만 돕니다(2026-12-07 점검). 이름표가 있으면 같은 이름표의
#   반복문 · switch 가 함수 안에 있어야 하고, 이름표가 상수가 아니면 빠져나가는 것으로 셉니다. 함수 안 반복문 안의 정상 continue 는 셈에 들지 않음
function Get-EscapingJumpCount {
  param($FunctionAst)
  $escapingCount = 0
  foreach ($jumpAst in $FunctionAst.Body.FindAll({ param($node) ($node -is $T_Break) -or ($node -is $T_Continue) }, $true)) {
    $jumpLabel = $null
    if ($jumpAst.Label) {
      if (-not ($jumpAst.Label -is $T_String)) { $escapingCount++; continue }
      $jumpLabel = [string]$jumpAst.Label.Value
    }
    $jumpEnclosed = $false
    $cursorAst = $jumpAst.Parent
    # 가장 가까운 함수 경계까지 올라가며 감싸는 반복문 · switch(LabeledStatementAst) · trap 을 찾음 - 스크립트 블록(ForEach-Object { } 등)은 경계가 아니라 지나감
    while ($cursorAst -and -not ($cursorAst -is $T_Function)) {
      if ($cursorAst -is $T_Trap) { $jumpEnclosed = $true; break }
      if (($cursorAst -is $T_Labeled) -and ((-not $jumpLabel) -or ([string]$cursorAst.Label -eq $jumpLabel))) { $jumpEnclosed = $true; break }
      $cursorAst = $cursorAst.Parent
    }
    if (-not $jumpEnclosed) { $escapingCount++ }
  }
  return $escapingCount
}
$JUMP_CHECK_FUNCTIONS = $EXIT_CHECK_FUNCTIONS + @('Invoke-PurchasePopupSweep')
$jumpCounts = foreach ($jumpCheckName in $JUMP_CHECK_FUNCTIONS) { if ($functionAsts.ContainsKey($jumpCheckName)) { Get-EscapingJumpCount $functionAsts[$jumpCheckName] } else { '없음' } }
Check-Equal ('§0 정적: 같은 함수 {0}개 + 원문 스윕 안 함수 밖으로 빠져나가는 break · continue 0건 (감싸는 반복문 · switch · trap 없음 - 시험을 코드 0 으로 끝낼 수 있음)' -f $EXIT_CHECK_FUNCTIONS.Count) `
  (@($jumpCounts) -join ' · ') ((@($JUMP_CHECK_FUNCTIONS | ForEach-Object { '0' })) -join ' · ')

# 무장 초기화 문장: 최상위 정확히 1곳 · '$script:captureFailSerial = 0' 바로 다음 문장 · 오른쪽 글. 그 글을 캡처해 §2 · §7 이 그대로 평가(사본 금지)
$serialInitIndexes = @(for ($topIndex = 0; $topIndex -lt $topStatements.Count; $topIndex++) {
    if (($topStatements[$topIndex] -is $T_Assign) -and ((Get-NormalizedText $topStatements[$topIndex].Extent.Text) -ceq '$script:captureFailSerial = 0')) { $topIndex }
  })
$armInitIndexes = @(for ($topIndex = 0; $topIndex -lt $topStatements.Count; $topIndex++) {
    $topStatement = $topStatements[$topIndex]
    if (($topStatement -is $T_Assign) -and ($topStatement.Left -is $T_Variable) -and ($topStatement.Left.VariablePath.UserPath -eq 'script:unplayableArmSerial')) { $topIndex }
  })
$ARM_INIT_TEXT = ''
$armInitRight = ''
$armInitAfterSerial = $false
if ($armInitIndexes.Count -eq 1) {
  $armInitStatement = $topStatements[$armInitIndexes[0]]
  $armInitRight = Get-NormalizedText $armInitStatement.Right.Extent.Text
  $armInitAfterSerial = ($serialInitIndexes.Count -eq 1) -and ($armInitIndexes[0] -eq ($serialInitIndexes[0] + 1))
  $ARM_INIT_TEXT = [string]$armInitStatement.Extent.Text
}
Check-Equal '§0 무장 초기화: 워커 최상위 정확히 1곳 | $script:captureFailSerial = 0 바로 다음 문장 | 오른쪽 글 (설계 4.2 · 8.1 §0)' `
  ('{0}|{1}|{2}' -f $armInitIndexes.Count, $armInitAfterSerial, $armInitRight) '1|True|$script:captureFailSerial'
$haveArmInit = ($armInitIndexes.Count -eq 1) -and $armInitAfterSerial -and ($armInitRight -ceq '$script:captureFailSerial')

function Get-ReferenceSummary {
  # 변수 참조의 쓰기 · 읽기 자리를 소속(최상위 · 그 함수 · 그 밖)으로 셈
  param([string]$UserPath, [string]$OwnerName)
  $writeTop = 0; $writeOwner = 0; $writeOther = 0; $readOwner = 0; $readOther = 0
  foreach ($variableAst in $workerAst.FindAll({ param($node) ($node -is $T_Variable) -and ($node.VariablePath.UserPath -eq $UserPath) }, $true)) {
    $referenceOwner = Get-OwnerFunctionName $variableAst
    if (Test-VariableWrite $variableAst) {
      if ($referenceOwner -eq '<top>') { $writeTop++ } elseif ($referenceOwner -eq $OwnerName) { $writeOwner++ } else { $writeOther++ }
    } else {
      if ($referenceOwner -eq $OwnerName) { $readOwner++ } else { $readOther++ }
    }
  }
  return ('쓰기 최상위 {0} · 판정 {1} · 그 밖 {2} / 읽기 판정 {3} · 그 밖 {4}' -f $writeTop, $writeOwner, $writeOther, $readOwner, $readOther)
}
Check-Equal '§0 무장 일련번호 $script:unplayableArmSerial 쓰기 · 읽기 자리 (최상위 초기화 · 판정 함수 안 한 곳씩 - 설계 v1.2)' `
  (Get-ReferenceSummary -UserPath 'script:unplayableArmSerial' -OwnerName 'Get-UnplayableScreenKind') '쓰기 최상위 1 · 판정 1 · 그 밖 0 / 읽기 판정 1 · 그 밖 0'
# 표식 $unplayableReadFailed: 클리어 대기 함수 안에서만 · 쓰기 둘(되돌림 · 세움 - 자리는 §6 차례 단언) · 읽기 셋은 모두 -not 꼴(입력 셋의 조건 - §6 정확 일치)
$markerReferences = @($workerAst.FindAll({ param($node) ($node -is $T_Variable) -and ($node.VariablePath.UserPath -eq 'unplayableReadFailed') }, $true))
$markerOutside = @($markerReferences | Where-Object { (Get-OwnerFunctionName $_) -ne 'Wait-ForDungeonClearScreen' }).Count
$markerWrites = @($markerReferences | Where-Object { Test-VariableWrite $_ }).Count
$markerReads = @($markerReferences | Where-Object { -not (Test-VariableWrite $_) })
$markerNotReads = @($markerReads | Where-Object { ($_.Parent -is $T_Unary) -and ([string]$_.Parent.TokenKind -eq 'Not') }).Count
Check-Equal '§0 표식 $unplayableReadFailed: 바깥 함수 · 쓰기 · 읽기 · -not 읽기 (설계 v1.2)' `
  ('바깥 {0} · 쓰기 {1} · 읽기 {2} · -not 읽기 {3}' -f $markerOutside, $markerWrites, $markerReads.Count, $markerNotReads) '바깥 0 · 쓰기 2 · 읽기 3 · -not 읽기 3'

# 보류 값 (v1.3): 판정 함수 끝 두 문장 'if ($kind -and -not $armed) { return '<보류>' }' → 'return $kind' 의 글자와 스윕 보류 if 의 비교 글자
$PENDING = ''
$judgeTailOk = $false
if ($haveJudge) {
  $judgeStatements = @($functionAsts['Get-UnplayableScreenKind'].Body.EndBlock.Statements)
  if ($judgeStatements.Count -ge 2) {
    $judgeLast = $judgeStatements[$judgeStatements.Count - 1]
    $judgePenultimate = $judgeStatements[$judgeStatements.Count - 2]
    if (($judgePenultimate -is $T_If) -and ($judgePenultimate.Clauses.Count -eq 1) -and ($null -eq $judgePenultimate.ElseClause) -and
        ((Get-NormalizedText $judgePenultimate.Clauses[0].Item1.Extent.Text) -ceq '$kind -and -not $armed') -and
        (@($judgePenultimate.Clauses[0].Item2.Statements).Count -eq 1) -and
        ((Get-NormalizedText $judgeLast.Extent.Text) -ceq 'return $kind')) {
      $judgePendingValue = Get-StringReturnValue $judgePenultimate.Clauses[0].Item2.Statements[0]
      if ($null -ne $judgePendingValue) { $PENDING = $judgePendingValue; $judgeTailOk = $true }
    }
  }
}
Check-True '§0 판정 함수 끝 두 문장 = if ($kind -and -not $armed) { return ''<보류>'' } → return $kind (조건 글 정확 일치 - 설계 4.2 v1.3)' $judgeTailOk '판정 함수가 없거나 끝 두 문장이 다름'
$sweepAst = $functionAsts['Invoke-PurchasePopupSweep']
$sweepStatements = @()
if ($sweepAst) { $sweepStatements = @($sweepAst.Body.EndBlock.Statements) }
$sweepPendingIf = $null
$SWEEP_PENDING = $null
foreach ($sweepStatement in $sweepStatements) {
  if (($sweepStatement -is $T_If) -and ($sweepStatement.Clauses.Count -eq 1)) {
    $sweepCondition = Get-NormalizedText $sweepStatement.Clauses[0].Item1.Extent.Text
    if ($sweepCondition -cmatch '^\$unplayableKind -eq ''([^'']*)''$') { $sweepPendingIf = $sweepStatement; $SWEEP_PENDING = $Matches[1] }
  }
}
$KINDS = @('disconnect-dialog', 'maintenance-dialog', 'title-screen')
$pendingConstantCount = 0
if ($PENDING) { $pendingConstantCount = @($workerAst.FindAll({ param($node) ($node -is $T_String) -and ([string]$node.Value -ceq $PENDING) }, $true)).Count }
Check-True '§0 보류 글자: 판정 반환 = 스윕 비교 (AST 로 꺼냄 - 사본 금지)' ([bool]$PENDING -and ($SWEEP_PENDING -ceq $PENDING)) ("판정='$PENDING' 스윕='$SWEEP_PENDING'")
Check-True '§0 보류 글자가 종류 셋 · 빈 글과 다름' ([bool]$PENDING -and ($KINDS -cnotcontains $PENDING)) ("보류='$PENDING'")
Check-Equal '§0 보류 글자: 워커 문자열 상수 가운데 판정 반환 · 스윕 비교 둘뿐 (이미 있는 다른 뜻의 글자와 겹치지 않음 - 주석은 세지 않음)' $pendingConstantCount 2
$havePending = $judgeTailOk -and ($SWEEP_PENDING -ceq $PENDING) -and ($KINDS -cnotcontains $PENDING) -and ($pendingConstantCount -eq 2)
if ($PENDING) { "  (정보: 보류 값 '$PENDING')" }
$PENDING_LINE = ''
if ($sweepPendingIf) {
  $pendingFirstStatement = @($sweepPendingIf.Clauses[0].Item2.Statements) | Select-Object -First 1
  $pendingLineValue = Get-RunLogStringArgument $pendingFirstStatement
  if ($null -ne $pendingLineValue) { $PENDING_LINE = $pendingLineValue }
}
Check-True '§0 스윕 보류 [안내] 줄 캡처 (보류 if 첫 문장의 Write-RunLog 글 - §7 이 그대로 대조)' ($PENDING_LINE.StartsWith('[안내]', [StringComparison]::Ordinal)) ("줄='$PENDING_LINE'")
Check-Equal "§0 그 줄의 글: 다른 창이 걷힌 직후에도 나오므로 '캡처 복구' 라고 적지 않음 (2026-12-27)" $PENDING_LINE '[안내] 진행 불가 화면으로 보입니다 - 화면을 다시 본 직후라 누르지 않고 한 번 더 확인합니다'

# 정지 문구 셋: Get-UnplayableStopReason 의 'if ($Kind -ceq '<종류>') { return '<문구>' }' 절에서 꺼냄
$STOP_PHRASES = @{}
if ($haveStop) {
  foreach ($stopStatement in @($functionAsts['Get-UnplayableStopReason'].Body.EndBlock.Statements)) {
    if (-not ($stopStatement -is $T_If)) { continue }
    foreach ($stopClause in $stopStatement.Clauses) {
      $stopCondition = Get-NormalizedText $stopClause.Item1.Extent.Text
      $stopBody = @($stopClause.Item2.Statements)
      if (($stopCondition -cmatch '^\$Kind -ceq ''([^'']+)''$') -and ($stopBody.Count -eq 1)) {
        $stopKind = $Matches[1]
        $stopValue = Get-StringReturnValue $stopBody[0]
        if ($null -ne $stopValue) { $STOP_PHRASES[$stopKind] = $stopValue }
      }
    }
  }
}
Check-Equal '§0 정지 문구 셋 캡처 (종류 - 설계 4.3)' ((@($STOP_PHRASES.Keys) | Sort-Object) -join ' · ') 'disconnect-dialog · maintenance-dialog · title-screen'
# 대화 상자 판독 배율: 판정 함수의 Get-GameRegionOcrText 호출(1곳)의 -Scale 상수
$DIALOG_SCALE = $null
if ($haveJudge) {
  $judgeRegionCalls = @($functionAsts['Get-UnplayableScreenKind'].Body.FindAll({ param($node) ($node -is $T_Command) -and ($node.GetCommandName() -eq 'Get-GameRegionOcrText') }, $true))
  if ($judgeRegionCalls.Count -eq 1) { $DIALOG_SCALE = Get-CommandArgumentText -CommandAst $judgeRegionCalls[0] -ParameterName 'Scale' }
}
Check-True '§0 대화 상자 판독 배율 캡처 (판정 함수의 Get-GameRegionOcrText 호출 1곳 · -Scale 상수)' ([string]$DIALOG_SCALE -match '^\d+$') ("배율='$DIALOG_SCALE'")
# 창 좌표 throw 문구: 공용 캡처(Get-GameRegionCapture)의 'if ($ThrowOnWindowRectFailure) { throw '<문구>' }' 한 곳. 판정 함수는 이 throw 를 그대로 올려야
#   호출부의 동결 catch(문구 정확 일치)가 받습니다(워커 판정 함수 머리 주석 끝). §2 A12 · A12b 가 이 문구로 모의 판독을 던지게 해 확인합니다(2026-12-07 점검)
$RECT_THROW_TEXT = ''
$rectThrowIfs = @()
if ($functionAsts.ContainsKey('Get-GameRegionCapture')) {
  $rectThrowIfs = @($functionAsts['Get-GameRegionCapture'].Body.FindAll({ param($node) ($node -is $T_If) -and ($node.Clauses.Count -eq 1) -and
        ((Get-NormalizedText $node.Clauses[0].Item1.Extent.Text) -ceq '$ThrowOnWindowRectFailure') }, $true))
}
if ($rectThrowIfs.Count -eq 1) {
  $rectThrowBody = @($rectThrowIfs[0].Clauses[0].Item2.Statements)
  if (($rectThrowBody.Count -eq 1) -and ($rectThrowBody[0] -is $T_Throw) -and ($rectThrowBody[0].Pipeline -is $T_Pipeline) -and
      (@($rectThrowBody[0].Pipeline.PipelineElements).Count -eq 1) -and ($rectThrowBody[0].Pipeline.PipelineElements[0] -is $T_CommandExpr) -and
      ($rectThrowBody[0].Pipeline.PipelineElements[0].Expression -is $T_String)) {
    $RECT_THROW_TEXT = [string]$rectThrowBody[0].Pipeline.PipelineElements[0].Expression.Value
  }
}
Check-True '§0 창 좌표 throw 문구 캡처 (공용 캡처의 if ($ThrowOnWindowRectFailure) { throw ''<문구>'' } 1곳 - §2 A12 · A12b 가 씀)' ([bool]$RECT_THROW_TEXT) ('if 수={0}' -f $rectThrowIfs.Count)
# 하위 명령 (두 방향): 실물로 적재해 이 프로세스에서 부르는 새 함수 셋이 부르는 명령 = 정해진 목록. 목록 밖 호출이 생기면 그 이름은 모의가 없어 실물로 돌거나
#   없는 명령이 됩니다(2026-12-07 점검 - 순수 판정이 워커에만 있는 도우미를 새로 불러도 다른 행은 그대로였음). 어긋나면 그 함수를 부르는 절을 건너뜁니다(준비 FAIL).
#   전용 그림 함수는 §5 가 화면 취득 줄만 바꿔 적재하고, 그 함수가 부르는 보관 · 설정 함수는 위 exit 단언 대상
$NEW_FUNCTION_CALLEES = [ordered]@{
  'Resolve-UnplayableScreenKind' = @()
  'Get-UnplayableScreenKind' = @('Move-CursorOutsideGame', 'Get-GameOcrText', 'Get-GameRegionOcrText', 'Resolve-UnplayableScreenKind')
  'Get-UnplayableStopReason' = @()
}
foreach ($calleeOwner in @($NEW_FUNCTION_CALLEES.Keys)) {
  $calleeCheck = '(함수 없음)'
  if ($functionAsts.ContainsKey($calleeOwner)) { $calleeCheck = Compare-NameSets -Actual @(Get-CommandNameList @($functionAsts[$calleeOwner].Body)) -Expected @($NEW_FUNCTION_CALLEES[$calleeOwner]) }
  Check-Equal ('§0 하위 명령: {0} 가 부르는 명령 = 정해진 목록 (두 방향 - 목록 밖 호출은 모의 없이 실물로 돎)' -f $calleeOwner) $calleeCheck '같음'
  if ($calleeCheck -cne '같음') {
    if ($calleeOwner -ceq 'Resolve-UnplayableScreenKind') { $haveResolve = $false }
    elseif ($calleeOwner -ceq 'Get-UnplayableScreenKind') { $haveJudge = $false }
    else { $haveStop = $false }
  }
}

# ── 준비: 실물 함수 적재 (위 exit 단언 뒤) ──
foreach ($realFunctionName in @('Resolve-UnplayableScreenKind', 'Get-UnplayableScreenKind', 'Get-UnplayableStopReason')) {
  if ($functionAsts.ContainsKey($realFunctionName)) { Invoke-Expression (Get-WorkerFunctionText $realFunctionName) }
}
foreach ($realFunctionName in @('New-ReviveState', 'Resolve-ReviveSample', 'Get-CaptureFailTotalMs', 'Get-ReviveEpisodeAgeMs', 'Register-ReviveDispatch',
    'Register-ReviveNoAttempt', 'Register-RevivePurchasePopup', 'Resolve-ReviveDispatchSkip', 'Reset-ReviveUnseenDeath')) {
  if (-not $functionAsts.ContainsKey($realFunctionName)) { "FAIL 준비: 워커에 $realFunctionName 가 없습니다"; exit 1 }
  Invoke-Expression (Get-WorkerFunctionText $realFunctionName)
}

# ── 준비: 모의 세계 ──
# 사건 · 로그 기록과 화면 상태. 판독 모의는 Invoke-MockRead 로 사건을 적고, 계획된 차례면 실물 실패 등록과 같은 효과(일련번호 +1 · 플래그 참)로 실패합니다.
# 성공 판독은 플래그만 거짓(실물 성공 등록과 같음 - 일련번호 그대로). 실패 시작 시각은 세우지 않습니다(누적 실패 시간을 벽시계와 떼어 결정적으로)
$script:mockEvents = New-Object System.Collections.Generic.List[string]
$script:mockLogs = New-Object System.Collections.Generic.List[string]
$script:mockDialogArgs = New-Object System.Collections.Generic.List[string]
# 판정 함수 안의 대피 · 하단 판독이 받은 게임('park|참거짓' · 'bottom|참거짓' - §2 A13). 대화 상자 판독의 게임은 판독 인자 기록(위 목록)이 봄
$script:mockJudgeGames = New-Object System.Collections.Generic.List[string]
$script:judgeResultLog = New-Object System.Collections.Generic.List[string]
$script:mockReadCounts = @{}
$script:mockFailPlan = @{}
$script:mockThrowPlan = @{}
$script:mockScreen = @{}
$script:spyEngine = New-Object System.Object
$script:sweepCalls = 0
$script:contentTag = '[어비스]'
function Reset-MockWorld {
  $script:mockEvents.Clear(); $script:mockLogs.Clear(); $script:mockDialogArgs.Clear(); $script:mockJudgeGames.Clear()
  $script:mockReadCounts = @{}; $script:mockFailPlan = @{}; $script:mockThrowPlan = @{}
  $script:mockScreen = @{ Dialog = ''; Bottom = ''; Restart = $false; Points = @{}; Delegates = $false; AfterClick = $null; Dead = $false; Hunt = 'unknown'; Assist = 'unknown' }
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''
  $script:sweepCalls = 0
  $script:screenCaptureFailing = $false; $script:captureFailTotalMs = [double]0; $script:captureFailingSince = $null; $script:userYieldTotalMs = [double]0; $script:userTouchTotalMs = [double]0; $script:windowFitTotalMs = [double]0
  # 모든 행은 §0 이 캡처한 무장 초기화 문장을 먼저 평가합니다(일련번호 0) - 행 머리가 그 뒤 행의 꼴대로 세움
  $script:captureFailSerial = 0; $script:captureLossSerial = 0
  if ($ARM_INIT_TEXT) { Invoke-Expression $ARM_INIT_TEXT } else { $script:unplayableArmSerial = 0 }
}
function Set-CaptureState {
  param([int]$Serial, [int]$Arm, [bool]$Failing = $false)
  $script:captureFailSerial = $Serial; $script:unplayableArmSerial = $Arm; $script:screenCaptureFailing = $Failing
}
function Clear-RowEvents {
  # 같은 세계로 한 번 더 돌릴 때 - 사건 · 로그 · 판독 차례만 비움
  $script:mockEvents.Clear(); $script:mockLogs.Clear(); $script:mockReadCounts = @{}; $script:sweepCalls = 0
}
function Invoke-MockRead {
  # 모의 판독 한 번: 사건을 적고 그 키의 몇 번째 판독인지 셉니다. 계획된 차례면 실패(일련번호 +1 · 플래그 참 → 거짓 반환), 아니면 복구 · 성공.
  # 던짐 계획 차례면 창 좌표 실패 흉내 - 실물 공용 캡처는 실패를 등록(일련번호 +1 · 플래그 참)한 뒤 §0 이 캡처한 문구로 throw 합니다(-ThrowOnWindowRectFailure)
  param([string]$Key)
  $script:mockEvents.Add($Key)
  if (-not $script:mockReadCounts.ContainsKey($Key)) { $script:mockReadCounts[$Key] = 0 }
  $script:mockReadCounts[$Key] = $script:mockReadCounts[$Key] + 1
  $occurrence = $script:mockReadCounts[$Key]
  if ($script:mockThrowPlan.ContainsKey($Key) -and (@($script:mockThrowPlan[$Key]) -contains $occurrence)) {
    $script:captureFailSerial++; $script:captureLossSerial++
    $script:screenCaptureFailing = $true
    throw $RECT_THROW_TEXT
  }
  if ($script:mockFailPlan.ContainsKey($Key) -and (@($script:mockFailPlan[$Key]) -contains $occurrence)) {
    $script:captureFailSerial++; $script:captureLossSerial++
    $script:screenCaptureFailing = $true
    return $false
  }
  $script:screenCaptureFailing = $false
  return $true
}
function Get-MockCallerTag {
  # 모의를 부른 쪽이 진행 불가 판정 함수면 'judge', 아니면 'other' - [0] 이 함수 · [1] 모의 · [2] 모의를 부른 함수
  $callStack = @(Get-PSCallStack)
  if (($callStack.Count -gt 2) -and ($callStack[2].Command -eq 'Get-UnplayableScreenKind')) { return 'judge' }
  return 'other'
}
function Set-MockFunction {
  # 워커 원문 param 블록(없으면 대체 블록)으로 모의를 스크립트 범위에 정의합니다 - 서명이 바뀌면 모의도 따라감(손으로 적은 서명 금지)
  param([string]$Name, [string]$Fallback = 'param()', [scriptblock]$Body)
  $mockParamText = Get-WorkerParamBlock -Name $Name -Fallback $Fallback
  Invoke-Expression ("function script:{0} {{`r`n{1}`r`n{2}`r`n}}" -f $Name, $mockParamText, $Body.ToString())
}
Set-MockFunction -Name 'Test-GameRestartPopup' -Fallback 'param($Game)' -Body {
  if (-not (Invoke-MockRead -Key 'restart')) { return $false }
  return [bool]$script:mockScreen.Restart
}
Set-MockFunction -Name 'Get-GameOcrText' -Fallback 'param($Game)' -Body {
  $bottomCallerTag = Get-MockCallerTag
  # 판정 함수 안의 하단 판독이 받은 게임 - §2 A13 (판정에 넘긴 게임과 같은 개체인지)
  if ($bottomCallerTag -eq 'judge') { $script:mockJudgeGames.Add('bottom|' + [object]::ReferenceEquals($Game, $fakeGame)) }
  if (-not (Invoke-MockRead -Key ('bottom:' + $bottomCallerTag))) { return '' }
  return [string]$script:mockScreen.Bottom
}
Set-MockFunction -Name 'Get-GameRegionOcrText' -Fallback 'param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine)' -Body {
  if ((Get-MockCallerTag) -eq 'judge') {
    $script:mockDialogArgs.Add(('{0},{1},{2},{3}|{4}|{5}|{6}' -f $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale,
        [object]::ReferenceEquals($Engine, $script:spyEngine), [object]::ReferenceEquals($Game, $fakeGame)))
    if (-not (Invoke-MockRead -Key 'dialog:judge')) { return '' }
    return [string]$script:mockScreen.Dialog
  }
  if (-not (Invoke-MockRead -Key 'region:other')) { return '' }
  return ''
}
Set-MockFunction -Name 'Move-CursorOutsideGame' -Fallback 'param($Game)' -Body {
  $parkCallerTag = Get-MockCallerTag
  $script:mockEvents.Add('park:' + $parkCallerTag)
  # 판정 함수 안의 대피가 받은 게임 - §2 A13
  if ($parkCallerTag -eq 'judge') { $script:mockJudgeGames.Add('park|' + [object]::ReferenceEquals($Game, $fakeGame)) }
}
Set-MockFunction -Name 'Find-GameTextPoint' -Fallback 'param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $SearchText)' -Body {
  if (-not (Invoke-MockRead -Key ('find:' + $SearchText))) { return $null }
  if ($script:mockScreen.Points.ContainsKey($SearchText)) { return $script:mockScreen.Points[$SearchText] }
  return $null
}
Set-MockFunction -Name 'Click-ScreenPoint' -Fallback 'param($X, $Y)' -Body {
  $script:mockEvents.Add('click')
  $script:lastClickPerformed = $true; $script:lastClickSkipReason = ''
  if ($script:mockScreen.AfterClick) { [void](& $script:mockScreen.AfterClick) }
}
Set-MockFunction -Name 'Click-GamePoint' -Fallback 'param($Game, $ReferenceX, $ReferenceY)' -Body {
  $script:mockEvents.Add('gameclick'); $script:lastClickPerformed = $true; $script:lastClickSkipReason = ''
}
Set-MockFunction -Name 'Focus-Game' -Fallback 'param($Game)' -Body { $script:mockEvents.Add('focus') }
Set-MockFunction -Name 'Wait-UserYieldEnd' -Fallback 'param($Game, $Context)' -Body { $script:mockEvents.Add('yieldwait') }
Set-MockFunction -Name 'Close-QuestRewardScreen' -Fallback 'param($Game, $LogPrefix, $BottomText)' -Body { $script:mockEvents.Add('reward'); return [bool]$script:mockScreen.Delegates }
Set-MockFunction -Name 'Close-CoopMissionScreen' -Fallback 'param($Game)' -Body { $script:mockEvents.Add('coop'); return [bool]$script:mockScreen.Delegates }
Set-MockFunction -Name 'Close-CoopMissionBoardScreen' -Fallback 'param($Game, $LogPrefix)' -Body { $script:mockEvents.Add('board'); return [bool]$script:mockScreen.Delegates }
Set-MockFunction -Name 'Close-WeeklyCoopResetPopup' -Fallback 'param($Game, $LogPrefix)' -Body { $script:mockEvents.Add('weekly'); return [bool]$script:mockScreen.Delegates }
Set-MockFunction -Name 'Close-NetworkUnstablePopup' -Fallback 'param($Game, $LogPrefix)' -Body { $script:mockEvents.Add('network'); return [bool]$script:mockScreen.Delegates }
Set-MockFunction -Name 'Close-CurrencyOverviewScreen' -Fallback 'param($Game)' -Body { $script:mockEvents.Add('currency'); return [bool]$script:mockScreen.Delegates }
Set-MockFunction -Name 'Start-Sleep' -Fallback 'param([double]$Seconds = 0, [int]$Milliseconds = 0)' -Body {
  $script:mockEvents.Add(('sleep:{0}' -f [int]($Seconds * 1000 + $Milliseconds)))
}
Set-MockFunction -Name 'Write-RunLog' -Fallback 'param([string]$Message)' -Body { $script:mockEvents.Add('log'); $script:mockLogs.Add([string]$Message) }
Set-MockFunction -Name 'Get-DeathScreenInfo' -Fallback 'param($Game)' -Body {
  if (-not (Invoke-MockRead -Key 'death')) { return @{ Dead = $false; Remaining = $null; Wiped = $false; Blocked = $false } }
  return @{ Dead = [bool]$script:mockScreen.Dead; Remaining = $null; Wiped = $false; Blocked = $false }
}
# 두 감시의 판독도 공용 캡처를 씁니다 (2026-12-20 모양 찾기 - 화면을 못 뜨면 실패를 등록하고 'unknown')
Set-MockFunction -Name 'Get-AutoHuntState' -Fallback 'param($Game)' -Body {
  if (-not (Invoke-MockRead -Key 'hunt')) { return 'unknown' }
  return [string]$script:mockScreen.Hunt
}
Set-MockFunction -Name 'Get-AssistState' -Fallback 'param($Game)' -Body {
  if (-not (Invoke-MockRead -Key 'assist')) { return 'unknown' }
  return [string]$script:mockScreen.Assist
}
Set-MockFunction -Name 'Press-KeyVerified' -Fallback 'param($Game, $VirtualKey, $Label)' -Body { $script:mockEvents.Add(('key:{0}' -f [int]$VirtualKey)); return $true }
Set-MockFunction -Name 'Test-SafeStopDuringCaptureFail' -Body { $script:mockEvents.Add('safecheck') }
Set-MockFunction -Name 'Test-CaptureRecovered' -Fallback 'param($Game)' -Body { $script:mockEvents.Add('probe'); $script:screenCaptureFailing = $false; return $true }
Set-MockFunction -Name 'Test-UserRecentlyActive' -Fallback 'param($IdleMs)' -Body { return $false }
Set-MockFunction -Name 'Get-InputSkipText' -Fallback 'param($Reason, $Detail)' -Body { return '사유' }
Set-MockFunction -Name 'Invoke-AbyssDeathExit' -Fallback 'param($Game, $TimeoutSeconds)' -Body { $script:mockEvents.Add('deathexit'); return 'left' }
Set-MockFunction -Name 'Find-ReviveAnchorPoint' -Fallback 'param($Game)' -Body { $script:mockEvents.Add('anchor'); return $null }
Set-MockFunction -Name 'Write-AbyssClearFieldMetrics' -Fallback 'param($Metrics)' -Body { $script:mockEvents.Add('metrics') }
Set-MockFunction -Name 'Write-LifeDiagnostics' -Fallback 'param($Game, $Context)' -Body { $script:mockEvents.Add('lifediag') }
$ocrKoreanEngine = $script:spyEngine
function Get-EventCount {
  param([string]$Pattern)
  return @($script:mockEvents | Where-Object { $_ -like $Pattern }).Count
}
function Get-ListCount {
  param([object[]]$List, [string]$Pattern)
  return @(@($List) | Where-Object { $_ -like $Pattern }).Count
}
# 화면 취득 대역 (test_abyss_death_exit §1 꼴): 인자 다섯을 적고 대상 사각형만 칠함 - 원점이나 크기가 바뀌면 그림 모서리가 비거나 적힌 인자가 다름
$script:fakeCopyArgs = ''
function Copy-FakeScreen {
  param($Graphics, [object[]]$CopyArgs)
  $script:fakeCopyArgs = '{6}:{0},{1},{2},{3},{4}x{5}' -f $CopyArgs[0], $CopyArgs[1], $CopyArgs[2], $CopyArgs[3], $CopyArgs[4].Width, $CopyArgs[4].Height, $CopyArgs.Count
  $fakeBrush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::DarkSlateGray)
  try { $Graphics.FillRectangle($fakeBrush, [int]$CopyArgs[2], [int]$CopyArgs[3], [int]$CopyArgs[4].Width, [int]$CopyArgs[4].Height) } finally { $fakeBrush.Dispose() }
}

# 실측 판독문 (설계 2절 - 공백 뺀 판독. 캐릭터 · 서버 이름이 없는 줄만)
$OBS_D83 = '게임서버와연결이끊어졌습니다.잠시후다시접속해주세요.(ERROR83)Space확인'
$OBS_D25 = '게임서버와연결이끊어졌습니다.잠시후다시접속해주세요.(ERROR25)Space확인'
# 2026-12-10 06:00 정기 점검 실기(설계 9절 2 · 5항 - 1788x1008 본체 150% · 클리어 대기) 정지 그림 재현. '서버와' 가 '서H{와' 로 깨져 첫 묶음은 대안 '연결이끊' 만 맞고
#   '잠시 후' 의 '후' 가 빠짐(둘째 묶음은 '다시접속' · 'ERROR' 둘 다 맞음)
$OBS_D83_1788 = '게임서H{와연결이끊어졌습니다.잠시다시접속해주세요.(ERROR83)Space확인'
$OBS_M = '캐릭터접속실패서버점검으로인해게임에접속할수없습니다.'
$OBS_T1272 = '게임시작02025NEXONKoreaCorp.&devCATCO.,LTD.AIIRightsreserved.'
$OBS_T1914 = ')ace게임시작@2025NEXONKoreaCorp.&devCATCO.,LTD.AIIRightsreserved.'
# 2026-12-08 타이틀 시험(설계 9절 1 · 5항 - 1908x1076 원격 150%) 정지 그림 재현. 같은 창 크기에서 'AII' 가 '세' 로 갈림(그림은 판정 캡처보다 조금 뒤)
$OBS_T1908 = '게임시작@2025NEXONKoreaCorp.&devCATCO.,LTD.AIIRightsreserved.'
$OBS_T1908_SE = '게임시작@2025NEXONKoreaCorp.&devCATCO.,LTD.세Rightsreserved.'
$OBS_NEG_SERVER = '서버접속종료서버통신중오류가발생하여재접속을시도합니다.'
$OBS_NEGATIVES = @(
  @{ Name = '서버 접속 종료(1272 깨짐 판독)'; Text = '서H{접속종료서버통신중오류가발생하여재접속을시도합니다.' },
  @{ Name = '서버 접속 종료(1276)'; Text = $OBS_NEG_SERVER },
  @{ Name = '주간 전리품 입장 불가'; Text = '입장불가주간전리품을먼저정산하세요.' },
  @{ Name = '점검 예고 띠(깨짐 판독)'; Text = "'¯10[점검안내]9/17(목)06:00부터점검이진출010총탐험전리품도전" },
  @{ Name = '점검 예고 띠'; Text = '[점검안내]9/17(목)06:00부터점검이진행됩니다.' }
)

# 임시 폴더 (§5 · §7 그림) - 끝에 지움
$tempRoot = Join-Path ([IO.Path]::GetTempPath()) ('hn_unplayable_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempRoot | Out-Null
# 본문 완주 표지: 본문 try 의 마지막 문장에서만 참. finally 가 거짓을 보면 FAIL 한 줄 - 같은 프로세스의 exit 와 시험 반복문 밖에서 빠져나간 break · continue 는
#   trap · catch 를 거치지 않고 시험을 끝내(종료 코드 0 일 수 있음) 그 뒤 행이 FAIL 줄 없이 사라집니다. finally 만 돌아 여기서 잡음(2026-12-07 점검).
#   한계: 시험 반복문(foreach) 안에서 부른 실물이 낸 break · continue 는 그 반복문이 받아 그 회전의 남은 행만 FAIL 줄 없이 지우고 본문은 끝까지 돌아
#   이 표지로는 못 잡습니다 - §0 정적 행(EXIT_CHECK_FUNCTIONS + 원문 스윕의 빠져나가는 break · continue 0건)이 막으므로, 같은 프로세스에서 새 실물을
#   부르면 그 목록에 더할 것(2026-12-08 검토)
$script:bodyCompleted = $false
try {

  # ── §1 순수 판정 진리표 (설계 4.1) ──
  if (-not $haveResolve) {
    Write-SectionFail '§1 준비: 워커에 Resolve-UnplayableScreenKind 가 없어 진리표를 건너뜁니다 (설계 4.1)'
  } else {
    function Get-ResolvedKind { param($Dialog, $Bottom) return ('[{0}]' -f [string](Resolve-UnplayableScreenKind -DialogText $Dialog -BottomText $Bottom)) }
    Check-Equal '§1 실측 연결 끊김 (ERROR 83) → disconnect-dialog' (Get-ResolvedKind $OBS_D83 '') '[disconnect-dialog]'
    Check-Equal '§1 실측 연결 끊김 (ERROR 25) → disconnect-dialog' (Get-ResolvedKind $OBS_D25 '') '[disconnect-dialog]'
    Check-Equal '§1 실측 연결 끊김 1788 (ERROR 83 · 서버와 → 서H{와 깨짐 - 대안 연결이끊만 맞음) → disconnect-dialog' (Get-ResolvedKind $OBS_D83_1788 '') '[disconnect-dialog]'
    Check-Equal '§1 실측 점검 창 → maintenance-dialog' (Get-ResolvedKind $OBS_M '') '[maintenance-dialog]'
    Check-Equal '§1 실측 타이틀 하단 1272 → title-screen' (Get-ResolvedKind '' $OBS_T1272) '[title-screen]'
    Check-Equal '§1 실측 타이틀 하단 1914 → title-screen' (Get-ResolvedKind '' $OBS_T1914) '[title-screen]'
    Check-Equal '§1 실측 타이틀 하단 1908 → title-screen' (Get-ResolvedKind '' $OBS_T1908) '[title-screen]'
    Check-Equal '§1 실측 타이틀 하단 1908 (AII → 세 깨짐) → title-screen' (Get-ResolvedKind '' $OBS_T1908_SE) '[title-screen]'
    foreach ($negativeCase in $OBS_NEGATIVES) {
      Check-Equal ('§1 실측 음성 {0} (대화 칸 / 하단 칸) → 빈 결과' -f $negativeCase.Name) ('{0}/{1}' -f (Get-ResolvedKind $negativeCase.Text ''), (Get-ResolvedKind '' $negativeCase.Text)) '[]/[]'
    }
    # 참 조합 전부 (설계 2절 표 - 연결 끊김 4 · 점검 2 · 타이틀 2)
    foreach ($comboCase in @(
        @('서버와연결다시접속', '', '[disconnect-dialog]'), @('서버와연결ERROR', '', '[disconnect-dialog]'),
        @('연결이끊다시접속', '', '[disconnect-dialog]'), @('연결이끊ERROR', '', '[disconnect-dialog]'),
        @('서버점검접속할수없', '', '[maintenance-dialog]'), @('서버점검접속실패', '', '[maintenance-dialog]'),
        @('', '게임시작NEXON', '[title-screen]'), @('', '게임시작devCAT', '[title-screen]'))) {
      Check-Equal ('§1 참 조합 대화 ''{0}'' · 하단 ''{1}''' -f $comboCase[0], $comboCase[1]) (Get-ResolvedKind $comboCase[0] $comboCase[1]) $comboCase[2]
    }
    $fragmentOffenders = @(foreach ($fragment in @('서버와연결', '연결이끊', '다시접속', 'ERROR', '서버점검', '접속할수없', '접속실패', '게임시작', 'NEXON', 'devCAT')) {
        $asDialog = Get-ResolvedKind $fragment ''
        $asBottom = Get-ResolvedKind '' $fragment
        if (($asDialog -cne '[]') -or ($asBottom -cne '[]')) { '{0}→{1}/{2}' -f $fragment, $asDialog, $asBottom }
      })
    Check-Equal '§1 조각 10개 각각 단독 (대화 칸 · 하단 칸) → 모두 빈 결과' $(if ($fragmentOffenders.Count) { $fragmentOffenders -join ', ' } else { '(없음)' }) '(없음)'
    $crossOffenders = @(foreach ($crossCase in @(@('서버점검다시접속', ''), @('서버와연결접속실패', ''), @('연결이끊접속할수없', ''), @('서버점검ERROR', ''),
          @('', '게임시작ERROR'), @('', '서버점검NEXON'), @('게임시작NEXON', ''), @('게임시작devCAT', ''))) {
        $crossResult = Get-ResolvedKind $crossCase[0] $crossCase[1]
        if ($crossResult -cne '[]') { '{0}|{1}→{2}' -f $crossCase[0], $crossCase[1], $crossResult }
      })
    Check-Equal '§1 교차 조합 (다른 종류의 앞 · 뒤 조각 · 타이틀 조각을 대화 칸에) → 모두 빈 결과' $(if ($crossOffenders.Count) { $crossOffenders -join ', ' } else { '(없음)' }) '(없음)'
    Check-Equal '§1 입력 칸 분리: 타이틀 글을 대화 칸 · 대화 상자 글을 하단 칸에 → 빈 결과 (T1272 / T1914 / D83 / M)' `
      ('{0}/{1}/{2}/{3}' -f (Get-ResolvedKind $OBS_T1272 ''), (Get-ResolvedKind $OBS_T1914 ''), (Get-ResolvedKind '' $OBS_D83), (Get-ResolvedKind '' $OBS_M)) '[]/[]/[]/[]'
    # 두 대화 상자 종류(연결 끊김 · 점검) 사이 차례는 고정하지 않습니다 - 두 조합이 한 판독에 함께 나온 관측이 없음(워커 순수 판정 머리 주석 끝 줄 · 2026-12-07 점검)
    Check-Equal '§1 우선순위: 대화 상자 종류(연결 끊김 · 점검) > 타이틀 (두 칸이 다 양성일 때)' `
      ('{0}/{1}' -f (Get-ResolvedKind $OBS_D83 $OBS_T1272), (Get-ResolvedKind $OBS_M $OBS_T1272)) '[disconnect-dialog]/[maintenance-dialog]'
    Check-Equal '§1 빈 글 · 공백 글 · $null → 빈 결과' ('{0}/{1}/{2}' -f (Get-ResolvedKind '' ''), (Get-ResolvedKind "   `t`r`n" "  `t "), (Get-ResolvedKind $null $null)) '[]/[]/[]'
    Check-Equal '§1 공백 섞인 원문 (판독 그대로 · 공백 정규화)' `
      ('{0}/{1}/{2}/{3}' -f (Get-ResolvedKind '게임 서버와 연결이 끊어졌습니다. 잠시 후 다시 접속해 주세요. (ERROR 83) Space 확인' ''),
        (Get-ResolvedKind '캐릭터 접속 실패 서버 점검으로 인해 게임에 접속할 수 없습니다.' ''),
        (Get-ResolvedKind '' '게임 시작 ©2025 NEXON Korea Corp. & devCAT CO., LTD. All Rights reserved.'),
        (Get-ResolvedKind "게임`t서버와`r`n연결이`n끊어졌습니다 다시`t접속" '')) '[disconnect-dialog]/[maintenance-dialog]/[title-screen]/[disconnect-dialog]'
    Check-Equal '§1 대소문자 (지금 동작 고정 - 조각은 실측 대문자 그대로 · 글자째 비교)' `
      ('{0}/{1}/{2}/{3}' -f (Get-ResolvedKind '서버와연결error' ''), (Get-ResolvedKind '서버와연결Error' ''), (Get-ResolvedKind '' '게임시작nexon'), (Get-ResolvedKind '' '게임시작DEVCAT')) '[]/[]/[]/[]'
  }

  # ── §4 정지 문구 (설계 4.3) ──
  if (-not $haveStop) {
    Write-SectionFail '§4 준비: 워커에 Get-UnplayableStopReason 이 없어 정지 문구 행을 건너뜁니다 (설계 4.3)'
  } else {
    foreach ($phraseKind in $KINDS) {
      $phraseResult = try { [string](Get-UnplayableStopReason -Kind $phraseKind) } catch { 'throw' }
      Check-Equal ('§4 {0} → 캡처한 문구' -f $phraseKind) $phraseResult $STOP_PHRASES[$phraseKind]
    }
    $pendingProbe = $(if ($PENDING) { $PENDING } else { '(보류 값 없음)' })
    $throwResults = foreach ($badKind in @('xyz', $pendingProbe, '', 'Disconnect-Dialog')) { try { [void](Get-UnplayableStopReason -Kind $badKind); 'return' } catch { 'throw' } }
    Check-Equal '§4 모르는 종류 · 보류 · 빈 글 · 대소문자 다른 종류 → throw (정지 블록이 보류를 받으면 코드 1 - S8 이 그 변이를 잡음)' (@($throwResults) -join ' · ') 'throw · throw · throw · throw'
    function Get-FunctionStringReturns {
      # 함수 안 'return <글자 상수>' 의 글자들 - 호출부는 @() 로 받음
      param([string]$Name)
      if (-not $functionAsts.ContainsKey($Name)) { return }
      foreach ($returnAst in $functionAsts[$Name].FindAll({ param($node) $node -is $T_Return }, $true)) {
        $returnValue = Get-StringReturnValue $returnAst
        if ($null -ne $returnValue) { $returnValue }
      }
    }
    $resolveReturns = @(Get-FunctionStringReturns 'Resolve-UnplayableScreenKind')
    $judgeReturns = @(Get-FunctionStringReturns 'Get-UnplayableScreenKind')
    $branchKinds = @(@($resolveReturns + $judgeReturns) | Where-Object { ($_ -cne '') -and ($_ -cne $PENDING) } | Sort-Object -Unique)
    Check-Equal '§4 갈래 집합 = 판정 결과 집합 − {보류, 빈 글} = 정지 문구의 종류 (AST)' ($branchKinds -join ' · ') ((@($STOP_PHRASES.Keys) | Sort-Object) -join ' · ')
    Check-Equal '§4 갈래 집합 = 종류 셋' ($branchKinds -join ' · ') 'disconnect-dialog · maintenance-dialog · title-screen'
    Check-Equal '§4 판정 함수의 글자 반환 = 빈 글 · 보류 (종류는 순수 판정이 냄)' ((@($judgeReturns | ForEach-Object { Format-Kind $_ }) | Sort-Object -Unique) -join ' · ') '(빈) · PENDING'
    # 연결 끊김 문구 = 생활 문구 (글자째 같아야 로그 분류 1종 유지 - pending_advance PC5′)
    $lifePhraseNodes = @($workerAst.FindAll({ param($node) ($node -is $T_String) -and ([string]$node.Value).StartsWith('[완료] 게임 서버 연결이 끊어졌습니다', [StringComparison]::Ordinal) }, $true))
    $lifePhraseValues = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    foreach ($lifePhraseNode in $lifePhraseNodes) { [void]$lifePhraseValues.Add([string]$lifePhraseNode.Value) }
    $lifePhraseOutside = @($lifePhraseNodes | Where-Object { (Get-OwnerFunctionName $_) -ne 'Get-UnplayableStopReason' }).Count
    Check-Equal '§4 연결 끊김 문구 = 생활 문구 (워커 전체 글자 1종 / 판정 문구와 같음 / 판정 함수 밖 4곳)' `
      ('{0} / {1} / {2}' -f $lifePhraseValues.Count, (($lifePhraseValues.Count -eq 1) -and $lifePhraseValues.Contains([string]$STOP_PHRASES['disconnect-dialog'])), $lifePhraseOutside) '1 / True / 4'
    $phraseValues = @($STOP_PHRASES.Values)
    Check-Equal '§4 문구 셋: 서로 다름 · [완료] 로 시작 · (조건부 정지) 로 끝남' `
      ('{0} / {1} / {2}' -f @($phraseValues | Sort-Object -Unique).Count, @($phraseValues | Where-Object { $_.StartsWith('[완료] ', [StringComparison]::Ordinal) }).Count,
        @($phraseValues | Where-Object { $_.EndsWith('(조건부 정지)', [StringComparison]::Ordinal) }).Count) '3 / 3 / 3'
    # 종류 ↔ 문구 짝: 두 종류의 문구를 맞바꿔도 위 행들(캡처 문구끼리 비교 · 집합 · 접두 · 꼬리)과 §7 정지 행은 그대로라 짝을 낱말로 따로 고정합니다(2026-12-07 점검).
    #   문구마다 제 종류의 낱말(연결 · 점검 · 타이틀) 하나만 - 칸 차례 = 연결 끊김 · 점검 창 · 타이틀, 각 칸은 낱말 셋의 포함 여부(T/F)
    $phraseMapping = @(foreach ($mapKind in $KINDS) {
        -join @(foreach ($mapWord in @('연결', '점검', '타이틀')) { if (([string]$STOP_PHRASES[$mapKind]).Contains($mapWord)) { 'T' } else { 'F' } })
      }) -join '/'
    Check-Equal '§4 종류 ↔ 문구 짝: 연결 끊김 · 점검 창 · 타이틀 문구가 각각 연결 · 점검 · 타이틀 낱말만 (맞바꾸면 잡힘)' $phraseMapping 'TFF/FTF/FFT'
  }

  # ── §5 전용 그림 (설계 4.4 - test_abyss_death_exit §1 의 행을 접두만 바꿔 옮김) ──
  if (-not $haveSave) {
    Write-SectionFail '§5 준비: 워커에 Save-UnplayableScreenDiagnostics 가 없어 전용 그림 행을 건너뜁니다 (설계 4.4)'
  } else {
    # 실물 함수의 화면 취득 한 줄(CopyFromScreen)만 대역 Copy-FakeScreen 으로 바꿉니다 - 이름 · 보관 · 로그 · 예외 처리는 실물 그대로(§7 도 이 적재를 씀)
    $saveSource = Get-WorkerFunctionText 'Save-UnplayableScreenDiagnostics'
    $copyMatches = [regex]::Matches($saveSource, '\$\w+\.CopyFromScreen\([^\r\n]*\)')
    Check-Equal '§5 준비: 화면 취득(CopyFromScreen) 줄 1곳 (그 줄만 바꿔 재생)' $copyMatches.Count 1
    $saveCode = Remove-SourceComments -Text $saveSource
    Check-True '§5 준비: 그래픽 · 그림 해제가 각각 finally 안' (($saveCode -match 'finally\s*\{\s*\$diagGraphics\.Dispose\(\)\s*\}') -and ($saveCode -match '\}\s*finally\s*\{\s*[\r\n]+\s*\$diagBitmap\.Dispose\(\)')) ''
    # 캡처 계층 호출 0 (2026-12-08 검토 U5-1 - test_revive_state_machine ⑬ 이 사망 퇴장 진단 함수에 두는 정적 행과 같은 꼴): §5 시점에 등록 함수 · 공용 캡처가
    #   정의돼 있지 않아, 그 호출은 아래 실행 행에서 '명령 없음' 으로만 보입니다 - 본문 글에서도 막음(주석 뺀 사본)
    Check-Equal '§5 준비 (정적): 주석 뺀 본문에 캡처 계층 호출(Get-GameRegionCapture · Register-Capture* · Test-CaptureRecovered) 0곳' `
      ([regex]::Matches($saveCode, 'Get-GameRegionCapture|Register-Capture|Test-CaptureRecovered').Count) 0
    Invoke-Expression ([regex]::Replace($saveSource, '(\$\w+)\.CopyFromScreen\(([^\r\n]*)\)', 'Copy-FakeScreen $1 @($2)'))
    $diagRoot = Join-Path $tempRoot 'diag'
    New-Item -ItemType Directory -Path $diagRoot | Out-Null
    $logDir = $diagRoot
    $oldBase = [datetime]'2026-11-01T00:00:00'
    for ($oldIndex = 0; $oldIndex -lt 12; $oldIndex++) {
      $oldPath = Join-Path $diagRoot ('unplayable_20261101_h00m00s{0:00}.png' -f $oldIndex)
      [IO.File]::WriteAllBytes($oldPath, [byte[]](1, 2, 3))
      (Get-Item -LiteralPath $oldPath).LastWriteTime = $oldBase.AddMinutes($oldIndex)
    }
    foreach ($otherName in @('error_20261101_h01m00s00.png', 'error_20261101_h01m00s01.png', 'carddiag_20261101_h01m00s00_x.png', 'carddiag_20261101_h01m00s01_x.png',
        'deathexit_20261101_h01m00s00.png', 'deathexit_20261101_h01m00s01.png')) {
      $otherPath = Join-Path $diagRoot $otherName
      [IO.File]::WriteAllBytes($otherPath, [byte[]](1, 2, 3))
      (Get-Item -LiteralPath $otherPath).LastWriteTime = $oldBase.AddMinutes(-30)
    }
    Set-FakeWindow -Width 1272 -Height 717
    $script:screenCaptureFailing = $false; $script:captureFailSerial = 5
    $script:mockLogs.Clear()
    $saveOutput = @(Save-UnplayableScreenDiagnostics -Game $fakeGame -Context '진행 불가 화면 정지 전(disconnect-dialog)')
    $unplayableFiles = @(Get-ChildItem -LiteralPath $diagRoot -Filter 'unplayable_*.png' -File)
    $newFiles = @($unplayableFiles | Where-Object { $_.Name -notlike 'unplayable_20261101_*' })
    Check-Equal '§5 저장: 파이프라인 출력 0개 (호출부 [void] 와 같은 계약)' $saveOutput.Count 0
    Check-Equal '§5 저장: 새 그림 1장 · 이름 unplayable_yyyyMMdd_hHHmmmsss.png' ('{0} / {1}' -f $newFiles.Count, (@($newFiles | Where-Object { $_.Name -match '^unplayable_\d{8}_h\d{2}m\d{2}s\d{2}\.png$' }).Count)) '1 / 1'
    Check-Equal '§5 보관: unplayable_* 최신 keepScreenshots(10)장만 남고 새 그림 포함' ('{0} / {1}' -f $unplayableFiles.Count, [bool]($newFiles.Count -eq 1)) '10 / True'
    Check-Equal '§5 보관: error_* · carddiag_* · deathexit_* 는 그대로 (공용 풀 · 다른 전용 풀과 분리)' `
      ('{0} / {1} / {2}' -f @(Get-ChildItem -LiteralPath $diagRoot -Filter 'error_*.png' -File).Count, @(Get-ChildItem -LiteralPath $diagRoot -Filter 'carddiag_*.png' -File).Count,
        @(Get-ChildItem -LiteralPath $diagRoot -Filter 'deathexit_*.png' -File).Count) '2 / 2 / 2'
    Check-True '§5 로그: [진단] 문맥 - 화면 캡처 저장: …unplayable_….png 한 줄' `
      (@($script:mockLogs | Where-Object { $_ -match '^\[진단\] 진행 불가 화면 정지 전\(disconnect-dialog\) - 화면 캡처 저장: .*unplayable_\d{8}_h\d{2}m\d{2}s\d{2}\.png$' }).Count -eq 1) ($script:mockLogs -join ' | ')
    Check-Equal '§5 캡처 상태 무변화 (캡처 계층 밖 - 탐침 구실을 하지 않음)' ('{0} / {1}' -f $script:screenCaptureFailing, $script:captureFailSerial) 'False / 5'
    # 시작값을 '캡처 실패 중' 으로도 봅니다 (2026-12-08 형제 시험 점검 - test_abyss_death_exit §1 과 같은 행): 위 행은 플래그 거짓에서 시작해, 이 함수가 플래그를 푸는
    #   탐침(Test-CaptureRecovered 호출 · 거짓 대입)이 되어도 같은 'False / 5' 였음. 여기서 Test-CaptureRecovered 는 위 모의(플래그를 풀고 'probe' 사건을 남김)라 그 호출은
    #   플래그 · 탐침 사건 열이 잡습니다. 등록 함수(Register-Capture*) · 공용 캡처는 §5 시점에 정의돼 있지 않아(§3 에서야 올림) 그 호출은 '명령 없음' 이 되고, 함수 try
    #   안이면 진단 함수 catch 가 받아 '저장 실패' 줄(그 밖 줄 열 - 같은 날 검토 U5-1), try 앞이면 '샘' 열로 FAIL 합니다(위 '§5 준비 (정적)' 행도 본문 글로 막음).
    #   그림 1장 · 성공 줄 1 은 현행 동작 고정입니다(계약 아님 - 운영 호출부 둘은 실패 중에 부르지 않음). 실패 중 저장을 바꾸면 이 행도 함께 고칩니다.
    #   하위 폴더에 저장해 위 · 아래 행의 개수 셈과 섞이지 않게 하고, 끝나면 플래그를 거짓으로 되돌립니다
    $logDir = Join-Path $diagRoot 'capturefailing'
    New-Item -ItemType Directory -Path $logDir | Out-Null
    $script:screenCaptureFailing = $true; $script:captureFailSerial = 5
    $script:mockLogs.Clear()
    $script:mockEvents.Clear()
    $failingStartThrew = $false
    try { [void](Save-UnplayableScreenDiagnostics -Game $fakeGame -Context '진행 불가 화면 정지 전(disconnect-dialog)') } catch { $failingStartThrew = $true }
    $failingStartSuccessLines = @($script:mockLogs | Where-Object { $_ -match '^\[진단\] 진행 불가 화면 정지 전\(disconnect-dialog\) - 화면 캡처 저장: .*unplayable_\d{8}_h\d{2}m\d{2}s\d{2}\.png$' }).Count
    $failingStartState = '{0} / {1} / {2} / {3} / {4} / {5} / {6}' -f $script:screenCaptureFailing, $script:captureFailSerial, @(Get-ChildItem -LiteralPath $logDir -Filter 'unplayable_*.png' -File).Count,
      $failingStartThrew, $failingStartSuccessLines, ($script:mockLogs.Count - $failingStartSuccessLines), (Get-EventCount 'probe')
    $script:screenCaptureFailing = $false
    $logDir = $diagRoot
    Check-Equal '§5 캡처 상태 무변화 - 캡처 실패 중에 시작 (플래그 / 일련번호 / 그림 / 샘 / 성공 줄 / 그 밖 줄 / 탐침 사건 - 플래그를 풀지 않고 일련번호를 올리지 않음)' $failingStartState 'True / 5 / 1 / False / 1 / 0 / 0'
    [HoneyNogiInput]::RectReadable = $false
    $script:mockLogs.Clear()
    $rectOutput = @(Save-UnplayableScreenDiagnostics -Game $fakeGame -Context '진행 불가 화면 정지 전(disconnect-dialog)')
    Check-Equal '§5 창 좌표 실패: 새 그림 0 · 로그 0 · 출력 0' ('{0} / {1} / {2}' -f (@(Get-ChildItem -LiteralPath $diagRoot -Filter 'unplayable_*.png' -File).Count - 10), $script:mockLogs.Count, $rectOutput.Count) '0 / 0 / 0'
    [HoneyNogiInput]::RectReadable = $true
    $logDir = Join-Path $diagRoot 'none\deeper'
    $script:mockLogs.Clear()
    # 예외가 함수 밖으로 새면(catch 가 없어짐) 이 행이 FAIL 하고 시험은 이어 갑니다 - 새는 예외를 행 안에서 받아 표지로 남김 (2026-12-07 변이 7c)
    $failThrew = $false
    try { $failOutput = @(Save-UnplayableScreenDiagnostics -Game $fakeGame -Context '진행 불가 화면 정지 전(disconnect-dialog)') } catch { $failThrew = $true; $failOutput = @() }
    Check-True '§5 저장 예외: 삼키고(밖으로 새지 않음) [진단] 진행 불가 화면 진단 저장 실패 줄 · 출력 0' `
      ((-not $failThrew) -and ($failOutput.Count -eq 0) -and (@($script:mockLogs | Where-Object { $_ -like '`[진단`] 진행 불가 화면 진단 저장 실패*' }).Count -eq 1)) `
      ('샘={0} · {1}' -f $failThrew, ($script:mockLogs -join ' | '))
    Check-Equal '§5 저장 예외: 성공(화면 캡처 저장) 줄 없음' (@($script:mockLogs | Where-Object { $_ -like '*화면 캡처 저장:*' }).Count) 0
    # 보관 설정 · 가드 경계 - 사례마다 새 하위 폴더(옛 그림 12장)에서 저장 한 번 → '남은 장수 / 새 그림 / 로그 줄 / 출력'.
    # $logDir · $config 는 사례 함수의 지역 변수로 두어(동적 범위로 저장 함수가 읽음) 이 스크립트의 값을 바꾸지 않습니다
    function New-UnplayableDiagFixture {
      param([string]$Name)
      $fixtureDir = Join-Path $diagRoot $Name
      New-Item -ItemType Directory -Path $fixtureDir | Out-Null
      for ($fixtureIndex = 0; $fixtureIndex -lt 12; $fixtureIndex++) {
        $fixturePath = Join-Path $fixtureDir ('unplayable_20261101_h00m00s{0:00}.png' -f $fixtureIndex)
        [IO.File]::WriteAllBytes($fixturePath, [byte[]](1, 2, 3))
        (Get-Item -LiteralPath $fixturePath).LastWriteTime = $oldBase.AddMinutes($fixtureIndex)
      }
      return $fixtureDir
    }
    function Invoke-UnplayableDiagCase {
      param([string]$Name, [string]$ConfigJson = '', [int]$Width = 1272, [int]$Height = 717, [switch]$NoGame)
      # 설정 함수는 최상위에서 '늘 기본값' 대역으로 덮었습니다 - 이 사례 함수 안에서만 워커 실물 셋을 지역으로 다시 정의합니다
      foreach ($configFunctionName in @('Get-ConfigValue', 'Get-ConfigInteger', 'Resolve-ConfigInteger')) { Invoke-Expression (Get-WorkerFunctionText $configFunctionName) }
      $logDir = New-UnplayableDiagFixture -Name $Name
      $config = $(if ($ConfigJson) { $ConfigJson | ConvertFrom-Json } else { $null })
      Set-FakeWindow -Width $Width -Height $Height
      $script:mockLogs.Clear()
      $caseGame = $(if ($NoGame) { $null } else { $fakeGame })
      $caseOutput = @(Save-UnplayableScreenDiagnostics -Game $caseGame -Context '진행 불가 화면 정지 전(disconnect-dialog)')
      $caseFiles = @(Get-ChildItem -LiteralPath $logDir -Filter 'unplayable_*.png' -File)
      $caseNew = @($caseFiles | Where-Object { $_.Name -notlike 'unplayable_20261101_*' })
      return ('{0} / {1} / {2} / {3}' -f $caseFiles.Count, $caseNew.Count, $script:mockLogs.Count, $caseOutput.Count)
    }
    Check-Equal '§5 보관 설정 3: 최신 3장(새 그림 포함) · 로그 1 · 출력 0' (Invoke-UnplayableDiagCase -Name 'keep3' -ConfigJson '{"diagnostics":{"keepScreenshots":3}}') '3 / 1 / 1 / 0'
    Check-Equal '§5 보관 설정 1: 새 그림 1장만' (Invoke-UnplayableDiagCase -Name 'keep1' -ConfigJson '{"diagnostics":{"keepScreenshots":1}}') '1 / 1 / 1 / 0'
    Check-Equal '§5 보관 설정 0: 자동 삭제 안 함(옛 12 + 새 1)' (Invoke-UnplayableDiagCase -Name 'keep0' -ConfigJson '{"diagnostics":{"keepScreenshots":0}}') '13 / 1 / 1 / 0'
    Check-Equal '§5 보관 설정 키 없음: 기본 10장' (Invoke-UnplayableDiagCase -Name 'keepdefault' -ConfigJson '{"other":{"value":1}}') '10 / 1 / 1 / 0'
    Check-Equal '§5 보관 설정 1001(허용 범위 0~1000 밖): 기본 10장' (Invoke-UnplayableDiagCase -Name 'keep1001' -ConfigJson '{"diagnostics":{"keepScreenshots":1001}}') '10 / 1 / 1 / 0'
    Check-Equal '§5 Game 없음: 저장 0 · 로그 0 · 출력 0 (예외 줄도 없음)' (Invoke-UnplayableDiagCase -Name 'nogame' -NoGame) '12 / 0 / 0 / 0'
    Check-Equal '§5 창 너비 0: 저장 0 · 로그 0 · 출력 0' (Invoke-UnplayableDiagCase -Name 'width0' -Width 0) '12 / 0 / 0 / 0'
    Check-Equal '§5 창 높이 0: 저장 0 · 로그 0 · 출력 0' (Invoke-UnplayableDiagCase -Name 'height0' -Height 0) '12 / 0 / 0 / 0'
    Check-Equal '§5 창 1x1: 저장 1 · 기본 보관 10장' (Invoke-UnplayableDiagCase -Name 'onepixel' -Width 1 -Height 1) '10 / 1 / 1 / 0'
    # 화면 취득 인자 · 저장 그림 모서리: 창 원점(37,11) → 그림 원점(0,0) · 그림 크기 = 창 크기. 두 모서리가 대역의 색이어야 함
    $geometryDir = Join-Path $diagRoot 'geometry'
    New-Item -ItemType Directory -Path $geometryDir | Out-Null
    $logDir = $geometryDir
    Set-FakeWindow -Width 1272 -Height 717
    [HoneyNogiInput]::WindowLeft = 37; [HoneyNogiInput]::WindowTop = 11
    $script:fakeCopyArgs = ''
    [void](Save-UnplayableScreenDiagnostics -Game $fakeGame -Context '진행 불가 화면 정지 전(disconnect-dialog)')
    $geometryShot = @(Get-ChildItem -LiteralPath $geometryDir -Filter 'unplayable_*.png' -File) | Select-Object -First 1
    $cornerText = '그림 없음'
    if ($geometryShot) {
      $geometryImage = New-Object System.Drawing.Bitmap $geometryShot.FullName
      try {
        $cornerText = '{0}x{1} · {2} · {3} · {4}' -f $geometryImage.Width, $geometryImage.Height, $geometryImage.GetPixel(0, 0).ToArgb(), $geometryImage.GetPixel($geometryImage.Width - 1, $geometryImage.Height - 1).ToArgb(),
          $(if ($geometryImage.RawFormat.Guid -eq [System.Drawing.Imaging.ImageFormat]::Png.Guid) { 'png' } else { 'png 아님' })
      } finally { $geometryImage.Dispose() }
    }
    Check-Equal '§5 화면 취득: 인자(개수: 창 원점 → 그림 원점 · 크기) · 그림 크기 · 두 모서리 칠해짐 · 형식' ('{0} · {1}' -f $script:fakeCopyArgs, $cornerText) ('5:37,11,0,0,1272x717 · 1272x717 · {0} · {0} · png' -f [System.Drawing.Color]::DarkSlateGray.ToArgb())
    Check-True '§5 창 좌표: 게임 창 핸들(MainWindowHandle)로 읽음' ([HoneyNogiInput]::LastHandle -eq $fakeGame.MainWindowHandle) ('{0} vs {1}' -f [HoneyNogiInput]::LastHandle, $fakeGame.MainWindowHandle)
    # 위 행은 실행으로 보지만 이 시험 프로세스는 창이 없어 MainWindowHandle 이 0 이라(러너 · 하위 프로세스에서 실측) 0 = 0 비교가 됩니다 - [IntPtr]::Zero 로
    #   바꿔도 통과(2026-12-07 점검). 인자 글을 정적으로도 고정합니다(실행으로 가르려면 창이 있는 다른 실제 프로세스를 넘겨야 하는데, 러너 환경에 그런
    #   프로세스가 늘 있다는 보장이 없음 - 매개변수 형이 Process 라 가짜 핸들을 지어 넣을 수도 없음)
    $rectCalls = @($functionAsts['Save-UnplayableScreenDiagnostics'].Body.FindAll({ param($node) ($node -is $T_InvokeMember) -and ($node.Member.Extent.Text -ceq 'GetWindowRect') }, $true))
    $rectArgument = '(없음)'
    if (($rectCalls.Count -eq 1) -and (@($rectCalls[0].Arguments).Count -ge 1)) { $rectArgument = Get-NormalizedText $rectCalls[0].Arguments[0].Extent.Text }
    Check-Equal '§5 창 좌표 (정적): GetWindowRect 호출 1곳 | 첫 인자 글 = $Game.MainWindowHandle' ('{0}|{1}' -f $rectCalls.Count, $rectArgument) '1|$Game.MainWindowHandle'
    Set-FakeWindow -Width 1272 -Height 717
    # 보관 정렬 키 = 마지막으로 쓴 시각 내림차순. 고정물 12장의 이름 · 크기 · 만든 시각 · 접근 시각 · 쓴 시각 차례를 서로 엇갈리게 둡니다 - 쓴 시각 차례가
    #   이름 차례와 같으면 이름 정렬로 바꿔도 같은 두 장이 남아 통과했음(2026-12-07 점검). 이름의 날짜 2099 는 새 그림(오늘 날짜)보다 뒤라 이름 내림차순이면 새 그림이 지워짐.
    #   쓴 시각 분 = (5 × 번호) mod 12 → 가장 늦은 둘은 07(11분) · 02(10분), 접근 시각 분 = (7 × 번호) mod 12 → 05 · 10, 크기 · 만든 시각은 번호가 클수록 작고
    #   이름은 번호가 클수록 큼. 다른 키로 바꾸면 남는 세 장이 모두 다름: 이름 내림차순 s11 · s10 · s09(새 그림 지워짐) · 크기 s00 · s01 · s02(새 그림은 단색이라 작음) ·
    #   만든 시각 new · s00 · s01 · 접근 시각 new · s05 · s10 · 쓴 시각 오름차순 s00 · s05 · s10 (2026-12-08 검토에서 원문 계산으로 확인)
    $sortDir = Join-Path $diagRoot 'sortkey'
    New-Item -ItemType Directory -Path $sortDir | Out-Null
    for ($sortIndex = 0; $sortIndex -lt 12; $sortIndex++) {
      $sortPath = Join-Path $sortDir ('unplayable_20991231_h00m00s{0:00}.png' -f $sortIndex)
      [IO.File]::WriteAllBytes($sortPath, (New-Object byte[] ((12 - $sortIndex) * 20000)))
      $sortItem = Get-Item -LiteralPath $sortPath
      $sortItem.CreationTime = $oldBase.AddMinutes(-$sortIndex)
      $sortItem.LastWriteTime = $oldBase.AddMinutes((5 * $sortIndex) % 12)
      $sortItem.LastAccessTime = $oldBase.AddMinutes((7 * $sortIndex) % 12)
    }
    $sortKept = & {
      foreach ($configFunctionName in @('Get-ConfigValue', 'Get-ConfigInteger', 'Resolve-ConfigInteger')) { Invoke-Expression (Get-WorkerFunctionText $configFunctionName) }
      $logDir = $sortDir
      $config = '{"diagnostics":{"keepScreenshots":3}}' | ConvertFrom-Json
      [void](Save-UnplayableScreenDiagnostics -Game $fakeGame -Context '진행 불가 화면 정지 전(disconnect-dialog)')
      (@(Get-ChildItem -LiteralPath $sortDir -Filter 'unplayable_*.png' -File | ForEach-Object { if ($_.Name -like 'unplayable_20991231_*') { $_.Name } else { 'new' } }) | Sort-Object) -join ','
    }
    # 표시는 이름 정렬이라 'new' 가 'unplayable_…' 보다 앞 (n < u - 원본 death-exit 시험은 'deathexit_…' 가 앞)
    Check-Equal '§5 보관 정렬 키: 마지막 쓴 시각 내림차순 (이름 · 크기 · 만든 시각 · 접근 시각 · 오름차순 아님)' $sortKept 'new,unplayable_20991231_h00m00s02.png,unplayable_20991231_h00m00s07.png'
    # 지울 옛 그림 하나가 잠겨 있어도 저장 성공 줄 그대로 · 실패 줄 없음 · 나머지는 지움 - 워커 첫 줄의 오류 기본값 'Stop' 아래에서
    $lockResult = & {
      $ErrorActionPreference = 'Stop'
      $logDir = Join-Path $diagRoot 'locked'
      New-Item -ItemType Directory -Path $logDir | Out-Null
      for ($lockIndex = 0; $lockIndex -lt 12; $lockIndex++) {
        $lockPath = Join-Path $logDir ('unplayable_20261101_h00m00s{0:00}.png' -f $lockIndex)
        [IO.File]::WriteAllBytes($lockPath, [byte[]](1, 2, 3))
        (Get-Item -LiteralPath $lockPath).LastWriteTime = $oldBase.AddMinutes($lockIndex)
      }
      $lockedPath = Join-Path $logDir 'unplayable_20261101_h00m00s00.png'
      $lockStream = [IO.File]::Open($lockedPath, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
      try {
        $script:mockLogs.Clear()
        [void](Save-UnplayableScreenDiagnostics -Game $fakeGame -Context '진행 불가 화면 정지 전(disconnect-dialog)')
      } finally { $lockStream.Dispose() }
      '{0} / {1} / {2} / {3}' -f @(Get-ChildItem -LiteralPath $logDir -Filter 'unplayable_*.png' -File).Count, [bool](Test-Path -LiteralPath $lockedPath),
        @($script:mockLogs | Where-Object { $_ -like '*화면 캡처 저장:*' }).Count, @($script:mockLogs | Where-Object { $_ -like '*저장 실패*' }).Count
    }
    Check-Equal '§5 지우기 실패(잠긴 옛 그림) · 오류 기본값 Stop: 남은 장수 · 잠긴 그림 남음 · 성공 줄 · 실패 줄' $lockResult '11 / True / 1 / 0'
    # 이름의 시각은 24시간제 · 두 자리 (오후 19:04:05 · 오전 06:04:05 - 06시 점검 직후가 이 정지의 주 시각)
    $stampNames = foreach ($stampTime in @('2026-11-22T19:04:05', '2026-11-22T06:04:05')) {
      & {
        $fixedStamp = [datetime]$stampTime
        function Get-Date { param([string]$Format) if ($Format) { return $fixedStamp.ToString($Format) } return $fixedStamp }
        $logDir = Join-Path $diagRoot ('stamp_' + $fixedStamp.ToString('HHmmss'))
        New-Item -ItemType Directory -Path $logDir | Out-Null
        [void](Save-UnplayableScreenDiagnostics -Game $fakeGame -Context '진행 불가 화면 정지 전(disconnect-dialog)')
        (@(Get-ChildItem -LiteralPath $logDir -Filter 'unplayable_*.png' -File) | ForEach-Object { $_.Name }) -join ','
      }
    }
    Check-Equal '§5 이름 시각: 24시간제 · 두 자리 (19:04:05 → h19m04s05 · 06:04:05 → h06m04s05)' ($stampNames -join ' | ') 'unplayable_20261122_h19m04s05.png | unplayable_20261122_h06m04s05.png'
    # 저장이 실패하면 보관 정리도 하지 않음 (저장 대상 이름의 폴더를 미리 두어 저장만 실패시킴)
    $saveFailResult = & {
      $fixedStamp = [datetime]'2026-11-22T06:04:05'
      function Get-Date { param([string]$Format) if ($Format) { return $fixedStamp.ToString($Format) } return $fixedStamp }
      $logDir = Join-Path $diagRoot 'savefail'
      New-Item -ItemType Directory -Path $logDir | Out-Null
      for ($failIndex = 0; $failIndex -lt 12; $failIndex++) {
        $failPath = Join-Path $logDir ('unplayable_20261101_h00m00s{0:00}.png' -f $failIndex)
        [IO.File]::WriteAllBytes($failPath, [byte[]](1, 2, 3))
        (Get-Item -LiteralPath $failPath).LastWriteTime = $oldBase.AddMinutes($failIndex)
      }
      New-Item -ItemType Directory -Path (Join-Path $logDir 'unplayable_20261122_h06m04s05.png') | Out-Null
      $script:mockLogs.Clear()
      $saveFailThrew = $false
      try { $saveFailOutput = @(Save-UnplayableScreenDiagnostics -Game $fakeGame -Context '진행 불가 화면 정지 전(disconnect-dialog)') } catch { $saveFailThrew = $true; $saveFailOutput = @() }
      '{0} / {1} / {2} / {3} / {4}' -f @(Get-ChildItem -LiteralPath $logDir -Filter 'unplayable_*.png' -File).Count, @($script:mockLogs | Where-Object { $_ -like '*화면 캡처 저장:*' }).Count,
        @($script:mockLogs | Where-Object { $_ -like '*저장 실패*' }).Count, $saveFailOutput.Count, $(if ($saveFailThrew) { '샘' } else { '삼킴' })
    }
    Check-Equal '§5 저장 실패(대상 이름이 폴더) · 옛 그림 12: 남은 장수(정리 안 함) · 성공 줄 · 실패 줄 · 출력 · 예외(밖으로 새지 않음)' $saveFailResult '12 / 0 / 1 / 0 / 삼킴'
  }

  # ── §2 화면 함수 (설계 4.2 · 4.5 - 모의 판독 · 모의 대피, 호출 차례 기록) ──
  $canRunJudgeRows = $haveResolve -and $haveJudge -and $haveArmInit -and $havePending -and $haveDialogRegion -and ([string]$DIALOG_SCALE -match '^\d+$')
  if (-not $canRunJudgeRows) {
    Write-SectionFail '§2 준비: 판정 함수 · 무장 초기화 · 보류 값 · 대화 상자 영역 · 배율 가운데 없는 것이 있어 화면 함수 행을 건너뜁니다 (설계 4.2)'
  } else {
    function Start-JudgeRow {
      param([int]$Serial, [int]$Arm, [bool]$Failing = $false, [string]$Dialog = '', [string]$Bottom = '', [hashtable]$FailPlan = @{}, [hashtable]$ThrowPlan = @{})
      Reset-MockWorld
      $script:mockScreen.Dialog = $Dialog; $script:mockScreen.Bottom = $Bottom
      $script:mockFailPlan = $FailPlan
      $script:mockThrowPlan = $ThrowPlan
      Set-CaptureState -Serial $Serial -Arm $Arm -Failing $Failing
    }
    function Invoke-Judge {
      # 판정 한 번 → '결과|대화 상자 판독 수|하단 판독 수|판정 안 대피 수|판정 뒤 무장 값' (판독 차례는 행 안에서 이어 셈)
      param([switch]$IncludeTitle)
      $script:mockEvents.Clear()
      $judgeKind = Get-UnplayableScreenKind -Game $fakeGame -IncludeTitle:$IncludeTitle
      $script:lastJudgeKind = [string]$judgeKind
      $script:judgeResultLog.Add([string]$judgeKind)
      $script:lastJudgeEvents = (@($script:mockEvents) -join '>')
      return ('{0}|{1}|{2}|{3}|{4}' -f (Format-Kind $judgeKind), (Get-EventCount 'dialog:judge'), (Get-EventCount 'bottom:judge'), (Get-EventCount 'park:judge'), $script:unplayableArmSerial)
    }
    Start-JudgeRow -Serial 3 -Arm 3 -Dialog $OBS_D83
    Check-Equal '§2 A1 무장 · 연결 끊김 글 → 종류 (결과|대화 판독|하단 판독|대피|판정 뒤 무장 값)' (Invoke-Judge) 'disconnect-dialog|1|0|1|3'
    Check-Equal '§2 A1 호출 차례: 대피가 첫 판독보다 먼저 · -IncludeTitle 없으면 하단 판독 0' $script:lastJudgeEvents 'park:judge>dialog:judge'
    Check-Equal '§2 대화 상자 판독 인자 (영역 X,Y,폭,높이 = 상수 | 배율 = 캡처 | 엔진 = 그 상수 | 받은 게임)' ($script:mockDialogArgs[$script:mockDialogArgs.Count - 1]) `
      ('{0}|{1}|True|True' -f ($rgUnplayableDialog -join ','), $DIALOG_SCALE)
    Start-JudgeRow -Serial 4 -Arm 3 -Dialog $OBS_D83
    Check-Equal '§2 A2 무장 아님(일련번호 ≠ 무장 값 · 플래그 거짓 = 복구 뒤) · 연결 끊김 → 보류 · 대화 판독 1 · 무장 값 = 진입 일련번호' (Invoke-Judge) 'PENDING|1|0|1|4'
    Check-Equal '§2 A3 A2 바로 뒤 같은 글 → 종류 (실패 없이 이어진 다음 판정이 확정)' (Invoke-Judge) 'disconnect-dialog|1|0|1|4'
    Start-JudgeRow -Serial 5 -Arm 5 -Dialog $OBS_D83 -FailPlan @{ 'dialog:judge' = @(1) }
    Check-Equal '§2 A4 무장 · 대화 상자 판독 실패 → 빈 결과 (보류 아님 - 실패한 판독은 빈 글)' (Invoke-Judge) '(빈)|1|0|1|5'
    Check-Equal '§2 A4 실패 등록 흉내 (일련번호 | 플래그)' ('{0}|{1}' -f $script:captureFailSerial, $script:screenCaptureFailing) '6|True'
    $script:screenCaptureFailing = $false
    Check-Equal '§2 A4 복구(플래그 거짓) 뒤 연결 끊김 → 보류' (Invoke-Judge) 'PENDING|1|0|1|6'
    Check-Equal '§2 A4 그다음 판정 → 종류' (Invoke-Judge) 'disconnect-dialog|1|0|1|6'
    Start-JudgeRow -Serial 7 -Arm 7 -Dialog $OBS_D83 -FailPlan @{ 'bottom:judge' = @(1) }
    Check-Equal '§2 A5 무장 · -IncludeTitle · 하단 판독 실패 → 빈 결과 · 대화 판독 0 (하단 판독 뒤 일련번호 확인)' (Invoke-Judge -IncludeTitle) '(빈)|0|1|1|7'
    Check-Equal '§2 A5 실패 등록 흉내 (일련번호 | 플래그)' ('{0}|{1}' -f $script:captureFailSerial, $script:screenCaptureFailing) '8|True'
    $script:screenCaptureFailing = $false
    Check-Equal '§2 A5 복구 뒤 (하단 음성 · 대화 상자 연결 끊김) → 보류' (Invoke-Judge -IncludeTitle) 'PENDING|1|1|1|8'
    Start-JudgeRow -Serial 8 -Arm 7 -Failing $true -Dialog $OBS_D83
    Check-Equal '§2 A6 진입 때 실패 중 → 빈 · 대피 0 · 판독 0 · 무장 값 그대로' (Invoke-Judge) '(빈)|0|0|0|7'
    $script:screenCaptureFailing = $false
    Check-Equal '§2 A6 복구 뒤 첫 판정 (그 실패의 등록이 일련번호를 올림) → 보류' (Invoke-Judge) 'PENDING|1|0|1|8'
    Start-JudgeRow -Serial 9 -Arm 9 -Dialog $OBS_D83 -Bottom $OBS_T1272
    Check-Equal '§2 A7 무장 · 타이틀 → title-screen · 대화 판독 0 (타이틀 단축)' (Invoke-Judge -IncludeTitle) 'title-screen|0|1|1|9'
    Set-CaptureState -Serial 10 -Arm 9
    Check-Equal '§2 A7 무장 아님 · 타이틀 → 보류 · 대화 판독 0 · 무장 값 갱신' (Invoke-Judge -IncludeTitle) 'PENDING|0|1|1|10'
    Start-JudgeRow -Serial 0 -Arm -99 -Dialog $OBS_D83
    Invoke-Expression $ARM_INIT_TEXT
    $a8Arm = $script:unplayableArmSerial
    Check-Equal '§2 A8 캡처한 초기화 문장을 일련번호 0 에서 평가 → 무장 값 0 · 첫 판정이 종류 (시작은 무장)' ('{0} · {1}' -f $a8Arm, (Invoke-Judge)) '0 · disconnect-dialog|1|0|1|0'
    Start-JudgeRow -Serial 12 -Arm 11 -Dialog $OBS_NEG_SERVER
    Check-Equal '§2 A9 무장 아님 · 음성 글 → 빈 결과 (보류 아님) · 무장 값 갱신' (Invoke-Judge) '(빈)|1|0|1|12'
    $script:mockScreen.Dialog = $OBS_D83
    Check-Equal '§2 A9 이어 연결 끊김 → 종류 (음성 판정도 무장 - 실패 뒤 창이 늦게 떠도 첫 판정에 잡힘)' (Invoke-Judge) 'disconnect-dialog|1|0|1|12'
    $a10Results = foreach ($a10Case in @(
        @{ Dialog = $OBS_D83; Bottom = ''; Title = $false }, @{ Dialog = $OBS_M; Bottom = ''; Title = $false }, @{ Dialog = ''; Bottom = $OBS_T1272; Title = $true },
        @{ Dialog = ''; Bottom = ''; Title = $false }, @{ Dialog = '   '; Bottom = '   '; Title = $true })) {
      Start-JudgeRow -Serial 21 -Arm 20 -Dialog $a10Case.Dialog -Bottom $a10Case.Bottom
      [void](Invoke-Judge -IncludeTitle:$a10Case.Title)
      Format-Kind $script:lastJudgeKind
    }
    Check-Equal '§2 A10 무장 아님 · 종류마다(연결 끊김 · 점검 창 · -IncludeTitle 타이틀) → 보류 셋 / 빈 글 · 공백 글 → 빈 결과' (@($a10Results) -join ' · ') 'PENDING · PENDING · PENDING · (빈) · (빈)'
    Start-JudgeRow -Serial 30 -Arm 30 -Dialog $OBS_NEG_SERVER -Bottom $OBS_NEG_SERVER
    [void](Invoke-Judge -IncludeTitle)
    Check-Equal '§2 -IncludeTitle 음성: 대피 → 하단 판독 → 대화 상자 판독 차례' $script:lastJudgeEvents 'park:judge>bottom:judge>dialog:judge'
    # A13: 대피 · 하단 판독도 판정에 넘긴 게임을 받음 - 대화 상자 판독의 게임만 위 인자 행이 봐서, 둘에 '-Game $null' 을 넘겨도 모든 행이 통과했음
    #   (2026-12-08 요청서 대조 검증 - 변이 P11 · P12). 빈 게임을 받은 실물 대피는 커서 밑 창 비교에서 바로 돌아가 커서를 물리지 않음
    Check-Equal '§2 A13 판정 안 대피 · 하단 판독이 받은 게임 = 판정에 넘긴 게임 (위 -IncludeTitle 음성 판정 한 번)' (@($script:mockJudgeGames) -join ',') 'park|True,bottom|True'
    # A12 · A12b: 창 좌표 실패의 throw 를 그대로 올림 (워커 판정 함수 머리 주석 끝). 판정 함수의 이 throw 가 닿는 동결 catch 는 공용 스윕을 try 안에서 부르는 호출부 다섯
    #   (Wait-AbyssReentry · Wait-AbyssOtherSelection · Invoke-AbyssRetryClick · Invoke-AbyssPromptTimeoutClearTouch · Invoke-AbyssClearRetouch)의 동결 catch 라
    #   (문구 정확 일치 · 원인 gameWindowGone), 판정 함수가 삼키거나 다른 문구로 감싸면 그 동결 길이 끊김. 클리어 대기(Wait-ForDungeonClearScreen)가 판정을
    #   직접 부르는 자리는 그 함수에 catch 가 없어 지금도 최상위 catch 로 갑니다(게임이 꺼졌거나 창이 1분 넘게 없으면 코드 4, 그 밖은 코드 1 - 규칙 15 의 미반영 구간과 같은 노출 - 2026-12-08 검토로 예시 고침).
    #   호출부 catch 의 원인 조건은 이 시험 밖. 모의 판독은 실물처럼 실패를 등록한 뒤 §0 이 캡처한 문구로 던집니다(2026-12-07 점검)
    if (-not $RECT_THROW_TEXT) {
      Write-SectionFail '§2 A12 준비: 창 좌표 throw 문구를 캡처하지 못해 throw 행을 건너뜁니다'
    } else {
      function Invoke-JudgeThrow {
        # 판정 한 번 (throw 기대) → '<던짐 같은 문구 | 던짐 다른 문구 | 반환 결과>|대화 N|하단 N|일련번호 N|플래그 B|무장 N'
        param([switch]$IncludeTitle)
        $script:mockEvents.Clear()
        $throwOutcome = ''
        try {
          $throwKind = Get-UnplayableScreenKind -Game $fakeGame -IncludeTitle:$IncludeTitle
          $script:judgeResultLog.Add([string]$throwKind)
          $throwOutcome = '반환 ' + (Format-Kind $throwKind)
        } catch {
          if ([string]$_.Exception.Message -ceq $RECT_THROW_TEXT) { $throwOutcome = '던짐 같은 문구' } else { $throwOutcome = '던짐 다른 문구' }
        }
        return ('{0}|대화 {1}|하단 {2}|일련번호 {3}|플래그 {4}|무장 {5}' -f $throwOutcome, (Get-EventCount 'dialog:judge'), (Get-EventCount 'bottom:judge'), $script:captureFailSerial,
          $script:screenCaptureFailing, $script:unplayableArmSerial)
      }
      Start-JudgeRow -Serial 40 -Arm 40 -Dialog $OBS_D83 -ThrowPlan @{ 'dialog:judge' = @(1) }
      Check-Equal '§2 A12 무장 · 대화 상자 판독에서 창 좌표 throw → 같은 문구로 밖까지 · 실패 등록(일련번호 +1 · 플래그 참) · 무장 값 = 진입 일련번호' (Invoke-JudgeThrow) `
        '던짐 같은 문구|대화 1|하단 0|일련번호 41|플래그 True|무장 40'
      Start-JudgeRow -Serial 42 -Arm 42 -Dialog $OBS_D83 -Bottom $OBS_T1272 -ThrowPlan @{ 'bottom:judge' = @(1) }
      Check-Equal '§2 A12b 무장 · -IncludeTitle · 하단 판독에서 창 좌표 throw → 같은 문구로 밖까지 · 대화 판독 0 · 실패 등록 · 무장 값 = 진입 일련번호' (Invoke-JudgeThrow -IncludeTitle) `
        '던짐 같은 문구|대화 0|하단 1|일련번호 43|플래그 True|무장 42'
    }
    $a11Allowed = @('disconnect-dialog', 'maintenance-dialog', 'title-screen', $PENDING, '')
    $a11Outside = @($script:judgeResultLog | Where-Object { $a11Allowed -cnotcontains $_ })
    Check-True ('§2 A11 §2 모든 판정 결과({0}개) ∈ {{종류 셋, 보류, 빈}} - 함수가 다른 값을 내지 않음' -f $script:judgeResultLog.Count) `
      (($script:judgeResultLog.Count -ge 20) -and ($a11Outside.Count -eq 0)) ('밖: ' + ($a11Outside -join ', '))
  }

  # ── §6 배선 (주석 뺀 사본 AST - 설계 5.1 · 5.2) ──
  function Get-SweepStatementLabel {
    # 스윕 본문 최상위 문장의 이름표 - 차례 단언용
    param($Statement)
    if ($Statement -is $T_If) {
      if (($Statement.Clauses.Count -eq 1) -and ($null -eq $Statement.ElseClause)) {
        $labelCondition = Get-NormalizedText $Statement.Clauses[0].Item1.Extent.Text
        $labelBody = Get-NormalizedText $Statement.Clauses[0].Item2.Extent.Text
        if (($labelCondition -ceq '$script:screenCaptureFailing') -and ($labelBody -ceq '{ return $false }')) { return 'guard' }
        if ($labelCondition -ceq 'Test-GameRestartPopup -Game $Game') { return 'restart' }
        if ($PENDING -and ($labelCondition -ceq ('$unplayableKind -eq ''' + $PENDING + ''''))) { return 'pending' }
        if ($labelCondition -ceq '$unplayableKind') { return 'stop' }
        if ($labelCondition -ceq '$WaitReconnect -and (Test-ReconnectDialogText -Text $script:unplayableDialogText)') { return 'reconnect' }
        if ($labelCondition -ceq '$sweepPoint') { return 'click' }
      }
      return 'if?'
    }
    if (-not ($Statement -is $T_Assign) -and -not ($Statement -is $T_Pipeline)) { return 'other' }
    $labelText = Get-NormalizedText $Statement.Extent.Text
    if ($labelText -ceq '$unplayableKind = Get-UnplayableScreenKind -Game $Game -IncludeTitle') { return 'judge' }
    if ($labelText -ceq 'Move-CursorOutsideGame -Game $Game') { return 'park' }
    if ($labelText.StartsWith('$sweepPoint = Find-GameTextPoint', [StringComparison]::Ordinal)) { return 'find' }
    return 'other'
  }
  function Get-BodyStatementTexts {
    # if 첫 절 본문 문장들의 주석 뺀 글 (' ¦ ' 로 이음)
    param($IfAst)
    if ($null -eq $IfAst) { return '(없음)' }
    return (@($IfAst.Clauses[0].Item2.Statements | ForEach-Object { Get-NormalizedText $_.Extent.Text }) -join ' ¦ ')
  }
  function Test-ExitAloneOnLine {
    # exit 문이 ExitStatement 이고 그 줄에 홀로 있는지 (센티널 변환 · 다른 시험 정규식의 전제)
    param($Statement, [int]$Code)
    if (-not ($Statement -is $T_Exit)) { return $false }
    return ($workerLines[$Statement.Extent.StartLineNumber - 1].Trim() -ceq ('exit {0}' -f $Code))
  }
  function Test-NoColumnZeroBrace {
    # 새 if 의 둘째 줄부터 끝 줄까지 0열 '}' 없음 (test_after_entry_popup 의 함수 끝 정규식을 끊지 않게)
    param($Ast)
    for ($braceLine = $Ast.Extent.StartLineNumber + 1; $braceLine -le $Ast.Extent.EndLineNumber; $braceLine++) { if ($workerLines[$braceLine - 1] -match '^\}') { return $false } }
    return $true
  }
  function Get-AllowListSummary {
    # 새 문장 안의 명령 · 대입 · 멈춤이 허용 목록 안인지 (클릭 · 키 · continue · 시간 변수 · 부활 상태 쓰기 0)
    param([object[]]$Statements, [string[]]$AllowedAssignments)
    $allowedCommands = @('Get-UnplayableScreenKind', 'Save-UnplayableScreenDiagnostics', 'Get-UnplayableStopReason', 'Write-RunLog')
    $commandOutside = @(@(Get-CommandNameList -Nodes $Statements) | Where-Object { $allowedCommands -notcontains $_ } | Sort-Object)
    $assignmentOutside = New-Object System.Collections.Generic.List[string]
    $jumpCount = 0
    foreach ($allowStatement in @($Statements)) {
      foreach ($assignAst in $allowStatement.FindAll({ param($node) $node -is $T_Assign }, $true)) {
        $leftAst = $assignAst.Left
        if ($leftAst -is $T_Convert) { $leftAst = $leftAst.Child }
        if (($leftAst -is $T_Variable) -and ($AllowedAssignments -contains $leftAst.VariablePath.UserPath)) { continue }
        $assignmentOutside.Add((Get-NormalizedText $assignAst.Left.Extent.Text))
      }
      foreach ($unaryAst in $allowStatement.FindAll({ param($node) ($node -is $T_Unary) -and ($INC_DEC_TOKENS -contains [string]$node.TokenKind) }, $true)) {
        $assignmentOutside.Add((Get-NormalizedText $unaryAst.Extent.Text))
      }
      $jumpCount += @($allowStatement.FindAll({ param($node) ($node -is $T_Continue) -or ($node -is $T_Break) }, $true)).Count
    }
    return ('문장 {0} · 명령 밖 [{1}] · 대입 밖 [{2}] · 멈춤 {3}' -f @($Statements).Count, ($commandOutside -join ', '), (@($assignmentOutside) -join ', '), $jumpCount)
  }
  $SWEEP_ORDER_EXPECTED = 'guard>restart>guard>judge>pending>stop>guard>reconnect>park>find>click'
  $sweepOrder = (@($sweepStatements | Select-Object -First 11 | ForEach-Object { Get-SweepStatementLabel $_ }) -join '>')
  Check-Equal '§6 스윕 본문 최상위 문장 차례: 가드 → 재시작 → 가드 → 판정(-IncludeTitle) → 보류 if → 정지 if → 가드(새) → ''서버 접속 종료'' 기다림 → 대피 → ''닫기'' 탐색 → 클릭 if (사이에 문장을 끼우면 FAIL)' `
    $sweepOrder $SWEEP_ORDER_EXPECTED
  $haveSweepWiring = ($sweepOrder -ceq $SWEEP_ORDER_EXPECTED)
  $sweepStopIf = $null
  if ($haveSweepWiring) {
    $sweepStopIf = $sweepStatements[5]
    $pendingBody = @($sweepPendingIf.Clauses[0].Item2.Statements)
    $pendingFirstLabel = $(if (($pendingBody.Count -ge 1) -and ($null -ne (Get-RunLogStringArgument $pendingBody[0]))) { 'Write-RunLog:1' } else { 'other' })
    $pendingSecondText = $(if ($pendingBody.Count -ge 2) { Get-NormalizedText $pendingBody[1].Extent.Text } else { '(없음)' })
    Check-Equal '§6 스윕 보류 if 본문: 정확히 둘 - [안내] 줄(문자열 하나) → return $true (탐색 · 클릭 · 키 · 대피 · 판독 · 대기 0)' `
      ('{0}|{1}|{2}' -f $pendingBody.Count, $pendingFirstLabel, $pendingSecondText) '2|Write-RunLog:1|return $true'
    Check-Equal '§6 스윕 정지 if 본문: 진단(그림) → [완료] 문구 → exit 4 (정확히 셋)' (Get-BodyStatementTexts $sweepStopIf) `
      '[void](Save-UnplayableScreenDiagnostics -Game $Game -Context "진행 불가 화면 정지 전($unplayableKind)") ¦ Write-RunLog (Get-UnplayableStopReason -Kind $unplayableKind) ¦ exit 4'
    $sweepStopStatements = @($sweepStopIf.Clauses[0].Item2.Statements)
    Check-True '§6 스윕 정지 if 의 exit 4 는 ExitStatement · 줄 단독' (Test-ExitAloneOnLine $sweepStopStatements[$sweepStopStatements.Count - 1] 4) ''
    Check-Equal '§6 스윕 새 문장 넷(판정 · 보류 if · 정지 if · 가드) 허용 목록 (명령: 판정 · 진단 · 정지 문구 · Write-RunLog / 대입: $unplayableKind)' `
      (Get-AllowListSummary -Statements @($sweepStatements[3], $sweepStatements[4], $sweepStatements[5], $sweepStatements[6]) -AllowedAssignments @('unplayableKind')) '문장 4 · 명령 밖 [] · 대입 밖 [] · 멈춤 0'
  }

  # 클리어 대기: while 본문 최상위 차례 - 필드 증명 블록 → 표식 되돌림 → 새 if → $deathSampleSerial → $deathSampleBlocked → 게이트 if
  $CLEAR_NEW_CONDITION = '(-not $script:screenCaptureFailing) -and (($pollCounter % 2) -eq 0 -or $reviveState.Episode)'
  $CLEAR_GATE_CONDITION = '(($pollCounter % 2) -eq 0 -or $reviveState.Episode) -and -not $script:screenCaptureFailing'
  function Get-ClearStatementLabel {
    param($Statement)
    if ($null -eq $Statement) { return '(없음)' }
    if (($Statement -is $T_Assign) -or ($Statement -is $T_Pipeline)) {
      $clearLabelText = Get-NormalizedText $Statement.Extent.Text
      if ($clearLabelText -ceq '$unplayableReadFailed = $false') { return 'reset' }
      if ($clearLabelText -ceq '$deathSampleSerial = $script:captureFailSerial') { return 'serial' }
      if ($clearLabelText -ceq '$deathSampleBlocked = [bool]$script:screenCaptureFailing') { return 'blocked' }
      return 'other'
    }
    if (($Statement -is $T_If) -and ($Statement.Clauses.Count -ge 1)) {
      $clearLabelCondition = Get-NormalizedText $Statement.Clauses[0].Item1.Extent.Text
      if ($clearLabelCondition -ceq $CLEAR_NEW_CONDITION) { return 'newif' }
      if ($clearLabelCondition -ceq $CLEAR_GATE_CONDITION) { return 'gate' }
    }
    if ($Statement.Extent.Text -match 'Step-AbyssClearFieldProof') { return 'fieldproof' }
    return 'other'
  }
  $clearWaitAst = $functionAsts['Wait-ForDungeonClearScreen']
  $clearWhile = $null
  if ($clearWaitAst) {
    foreach ($whileAst in @($clearWaitAst.Body.FindAll({ param($node) $node -is $T_While }, $true))) {
      if (@($whileAst.Body.Statements | Where-Object { ($_ -is $T_Assign) -and ((Get-NormalizedText $_.Extent.Text) -ceq '$deathSampleSerial = $script:captureFailSerial') }).Count -eq 1) { $clearWhile = $whileAst; break }
    }
  }
  $clearStatements = @()
  $serialIndex = -1
  if ($clearWhile) {
    $clearStatements = @($clearWhile.Body.Statements)
    for ($clearIndex = 0; $clearIndex -lt $clearStatements.Count; $clearIndex++) {
      if (($clearStatements[$clearIndex] -is $T_Assign) -and ((Get-NormalizedText $clearStatements[$clearIndex].Extent.Text) -ceq '$deathSampleSerial = $script:captureFailSerial')) { $serialIndex = $clearIndex }
    }
  }
  $CLEAR_ORDER_EXPECTED = 'fieldproof>reset>newif>serial>blocked>gate'
  $clearOrder = (@(for ($offset = -3; $offset -le 2; $offset++) {
        $orderIndex = $serialIndex + $offset
        if (($serialIndex -ge 0) -and ($orderIndex -ge 0) -and ($orderIndex -lt $clearStatements.Count)) { Get-ClearStatementLabel $clearStatements[$orderIndex] } else { '(없음)' }
      }) -join '>')
  Check-Equal '§6 클리어 대기 while 본문 차례: 필드 증명 → 표식 되돌림 → 새 if → $deathSampleSerial → $deathSampleBlocked → 게이트 (블록과 게이트 사이 캡처 0)' $clearOrder $CLEAR_ORDER_EXPECTED
  $haveClearWiring = ($clearOrder -ceq $CLEAR_ORDER_EXPECTED)
  $clearNewIf = $null
  if ($haveClearWiring) {
    $clearNewIf = $clearStatements[$serialIndex - 1]
    $newIfBody = @($clearNewIf.Clauses[0].Item2.Statements)
    Check-Equal '§6 클리어 대기 새 if 본문 문장 수 (판정 대입 → 정지 if → 표식 세움)' $newIfBody.Count 3
    Check-Equal '§6 클리어 대기 판정 대입 (-IncludeTitle 없음)' (Get-NormalizedText $newIfBody[0].Extent.Text) '$clearWaitUnplayableKind = Get-UnplayableScreenKind -Game $Game'
    $clearStopIf = $newIfBody[1]
    $clearStopShape = ($clearStopIf -is $T_If) -and ($clearStopIf.Clauses.Count -eq 1) -and ($null -eq $clearStopIf.ElseClause)
    Check-Equal '§6 클리어 대기 정지 if 조건 = 연결 끊김만 (보류 · 점검 · 타이틀은 받지 않음 - 일련번호 · 차분 조건 없음)' `
      $(if ($clearStopShape) { Get-NormalizedText $clearStopIf.Clauses[0].Item1.Extent.Text } else { '(if 아님)' }) '$clearWaitUnplayableKind -eq ''disconnect-dialog'''
    Check-Equal '§6 클리어 대기 정지 if 본문: 진단 → [완료] 문구 → exit 4' $(if ($clearStopShape) { Get-BodyStatementTexts $clearStopIf } else { '(if 아님)' }) `
      '[void](Save-UnplayableScreenDiagnostics -Game $Game -Context "클리어 대기 진행 불가 화면 정지 전($clearWaitUnplayableKind)") ¦ Write-RunLog (Get-UnplayableStopReason -Kind $clearWaitUnplayableKind) ¦ exit 4'
    if ($clearStopShape) {
      $clearStopStatements = @($clearStopIf.Clauses[0].Item2.Statements)
      Check-True '§6 클리어 대기 정지 if 의 exit 4 는 ExitStatement · 줄 단독' (Test-ExitAloneOnLine $clearStopStatements[$clearStopStatements.Count - 1] 4) ''
    }
    Check-Equal '§6 클리어 대기 표식 세움 = 새 if 본문의 마지막 문장 (정지 if 뒤)' (Get-NormalizedText $newIfBody[$newIfBody.Count - 1].Extent.Text) '$unplayableReadFailed = [bool]$script:screenCaptureFailing'
    Check-Equal '§6 클리어 대기 새 문장 둘(표식 되돌림 · 새 if) 허용 목록 (대입: 판정 결과 · 표식)' `
      (Get-AllowListSummary -Statements @($clearStatements[$serialIndex - 2], $clearNewIf) -AllowedAssignments @('clearWaitUnplayableKind', 'unplayableReadFailed')) '문장 2 · 명령 밖 [] · 대입 밖 [] · 멈춤 0'
    # 새 블록 조건과 게이트 조건: 8가지 입력(짝수 여부 × 에피소드 × 캡처 실패)에서 같은 값 · 글자는 다름(⑭ 게이트 찾기가 새 블록을 잡지 않게)
    function Get-ConditionEquivalence {
      param([string]$NewText, [string]$GateText)
      $equivalenceRows = 0; $equivalenceMismatches = 0
      $savedFailing = $script:screenCaptureFailing
      foreach ($pollCounter in @(6, 7)) {
        foreach ($episodeValue in @($false, $true)) {
          foreach ($failingValue in @($false, $true)) {
            $reviveState = @{ Episode = $episodeValue }
            $script:screenCaptureFailing = $failingValue
            $equivalenceRows++
            if ([bool](Invoke-Expression $NewText) -ne [bool](Invoke-Expression $GateText)) { $equivalenceMismatches++ }
          }
        }
      }
      $script:screenCaptureFailing = $savedFailing
      return ('{0} · {1}' -f $equivalenceRows, $equivalenceMismatches)
    }
    $newConditionText = [string]$clearNewIf.Clauses[0].Item1.Extent.Text
    $gateConditionTextForCheck = [string]$clearStatements[$serialIndex + 2].Clauses[0].Item1.Extent.Text
    Check-Equal '§6 새 블록 조건 ≡ 게이트 조건 (8입력 · 어긋남 · 글자 다름)' `
      ('{0} · {1}' -f (Get-ConditionEquivalence -NewText $newConditionText -GateText $gateConditionTextForCheck), ((Get-NormalizedText $newConditionText) -cne (Get-NormalizedText $gateConditionTextForCheck))) '8 · 0 · True'
  }
  $braceTargets = @(@($sweepPendingIf, $sweepStopIf, $clearNewIf) | Where-Object { $null -ne $_ })
  Check-Equal '§6 새 if 셋(스윕 보류 · 스윕 정지 · 클리어 대기)의 닫는 괄호가 0열 아님 (있는 수 · 0열 수)' ('{0} · {1}' -f $braceTargets.Count, @($braceTargets | Where-Object { -not (Test-NoColumnZeroBrace $_) }).Count) '3 · 0'
  # 입력 셋의 조건 글 (v1.2 - 표식이 붙음) · 옛 꼴 0 · 바닥 동결 조건은 그대로 플래그
  $clearIfConditions = @()
  if ($clearWaitAst) {
    $clearIfConditions = @(foreach ($clearIfAst in $clearWaitAst.Body.FindAll({ param($node) $node -is $T_If }, $true)) { foreach ($clearClause in $clearIfAst.Clauses) { Get-NormalizedText $clearClause.Item1.Extent.Text } })
  }
  $inputConditionCounts = foreach ($inputCondition in @(
      '$reviveResumeKey -gt 0 -and -not $script:screenCaptureFailing -and -not $unplayableReadFailed',
      '$assistAutoOn -and -not $script:screenCaptureFailing -and -not $unplayableReadFailed',
      '($pollCounter % 3) -eq 0 -and -not $script:screenCaptureFailing -and -not $unplayableReadFailed',
      '$reviveResumeKey -gt 0 -and -not $script:screenCaptureFailing',
      '$assistAutoOn -and -not $script:screenCaptureFailing',
      '($pollCounter % 3) -eq 0 -and -not $script:screenCaptureFailing')) { @($clearIfConditions | Where-Object { $_ -ceq $inputCondition }).Count }
  $inputConditionCounts = @($inputConditionCounts)
  Check-Equal '§6 입력 셋(Space · ASSIST · 컷신)의 조건 글: 표식 붙은 꼴 1 · 1 · 1 / 옛 꼴 0 · 0 · 0' `
    ('{0} · {1} · {2} / {3} · {4} · {5}' -f $inputConditionCounts[0], $inputConditionCounts[1], $inputConditionCounts[2], $inputConditionCounts[3], $inputConditionCounts[4], $inputConditionCounts[5]) '1 · 1 · 1 / 0 · 0 · 0'
  $freezeIndexes = @()
  if ($serialIndex -ge 0) {
    $freezeIndexes = @(for ($freezeIndex = $serialIndex + 1; $freezeIndex -lt $clearStatements.Count; $freezeIndex++) {
        $freezeCandidate = $clearStatements[$freezeIndex]
        if (($freezeCandidate -is $T_If) -and ($freezeCandidate.Clauses.Count -eq 1) -and ((Get-NormalizedText $freezeCandidate.Clauses[0].Item1.Extent.Text) -ceq '$script:screenCaptureFailing') -and
            ($freezeCandidate.Extent.Text -match 'Test-SafeStopDuringCaptureFail')) { $freezeIndex }
      })
  }
  Check-Equal '§6 바닥 동결 if (조건 정확히 플래그 · 안전 확인 포함) 1곳 - 회전 구간 C9 의 끝' $freezeIndexes.Count 1
  Check-Equal '§6 판정 자리 수: 워커 전체 Get-UnplayableScreenKind 호출 둘 (스윕 · 클리어 대기 - 한 회전에 판정이 둘 이상이 되는 것은 스윕의 되부르기 하나뿐. 아래 범위 표)' `
    @($workerAst.FindAll({ param($node) ($node -is $T_Command) -and ($node.GetCommandName() -eq 'Get-UnplayableScreenKind') }, $true)).Count 2
  # 스윕 호출의 회전 범위 (v1.3 P3-e): 가장 가까운 바깥 반복문 또는 스크립트 블록 식. 총 27(2026-12-21 ⑥d 파티장 클릭 루프 둘 +2 · 2027-01 스윕이 스스로를 다시 부르는 것 +1) · 범위마다 1 · 중첩 0 · 기대 표(줄 번호 없음)
  # 스스로를 다시 부르는 하나('서버 접속 종료' 창을 기다린 뒤)만 한 회전에 판정이 둘 이상이 됩니다. 두 판정 사이에 1초 넘게 지나며 화면을 새로 찍었고, 그사이 끊김이나 기다림이 있었으면 뒤의 것은 보류만 하므로 무장 계약은 그대로입니다
  #   (test_reconnect_dialog_wait 3절이 아무것도 안 낀 때와 가려짐이 낀 때를 실제로 돌려 봄). 10분은 합쳐 세므로 끝없이 부르지 않습니다
  function Get-ScopeKindName {
    param($Scope)
    if ($null -eq $Scope) { return 'none' }
    switch ($Scope.GetType().Name) {
      'ForStatementAst' { return 'For' }
      'WhileStatementAst' { return 'While' }
      'DoWhileStatementAst' { return 'DoWhile' }
      'DoUntilStatementAst' { return 'DoUntil' }
      'ForEachStatementAst' { return 'ForEach' }
      'ScriptBlockExpressionAst' { return 'SB' }
    }
    return $Scope.GetType().Name
  }
  $sweepCallAsts = @($workerAst.FindAll({ param($node) ($node -is $T_Command) -and ($node.GetCommandName() -eq 'Invoke-PurchasePopupSweep') }, $true))
  $scopeRows = @(foreach ($sweepCallAst in $sweepCallAsts) {
      $scopeAst = $sweepCallAst.Parent
      while ($scopeAst -and -not (($scopeAst -is $T_Loop) -or ($scopeAst -is $T_ScriptBlockExpr))) { $scopeAst = $scopeAst.Parent }
      [pscustomobject]@{ Scope = $scopeAst; Key = (Get-AstKey $scopeAst); Label = ('{0}|{1}' -f (Get-OwnerFunctionName $sweepCallAst), (Get-ScopeKindName $scopeAst)) }
    })
  $scopeCounts = @{}
  foreach ($scopeRow in $scopeRows) { if (-not $scopeCounts.ContainsKey($scopeRow.Key)) { $scopeCounts[$scopeRow.Key] = 0 }; $scopeCounts[$scopeRow.Key] = $scopeCounts[$scopeRow.Key] + 1 }
  $scopesNotOne = @($scopeCounts.Keys | Where-Object { $scopeCounts[$_] -ne 1 }).Count
  $scopeKeys = @($scopeRows | ForEach-Object { $_.Key })
  $nestedScopes = 0
  foreach ($scopeRow in $scopeRows) {
    if ($null -eq $scopeRow.Scope) { continue }
    $ancestorAst = $scopeRow.Scope.Parent
    while ($ancestorAst) {
      if ($scopeKeys -ccontains (Get-AstKey $ancestorAst)) { $nestedScopes++; break }
      $ancestorAst = $ancestorAst.Parent
    }
  }
  Check-Equal '§6 스윕 호출 회전 범위: 총 · 범위당 1 아님 · 중첩' ('총 {0} · 범위당 1 아님 {1} · 중첩 {2}' -f $scopeRows.Count, $scopesNotOne, $nestedScopes) '총 27 · 범위당 1 아님 0 · 중첩 0'
  $SWEEP_SCOPE_EXPECTED = @(
    'Invoke-NormalDungeonCycle|For', 'Invoke-NormalDungeonCycle|SB', 'Invoke-NormalDungeonCycle|SB', 'Invoke-NormalDungeonCycle|While', 'Invoke-NormalDungeonCycle|While', 'Invoke-NormalDungeonCycle|While',
    'Invoke-HuntingGroundCycle|For', 'Invoke-HuntingGroundCycle|SB', 'Invoke-HuntingGroundCycle|While',
    'Invoke-AbyssMemberLeave|While', 'Invoke-AbyssPartyMemberCycle|While', 'Invoke-AbyssHandoffStart|While', 'Wait-AbyssReentry|While',
    'Wait-AbyssOtherSelection|While', 'Invoke-AbyssRetryClick|While', 'Invoke-AbyssPromptTimeoutClearTouch|While', 'Invoke-AbyssClearRetouch|While',
    'Invoke-AbyssPartyEnterClick|While', 'Invoke-AbyssReadyCancelClick|While',
    'Invoke-LifeGatherCycle|While', 'Invoke-LifeGatherCycle|While', 'Invoke-LifeGatherCycle|While',
    '<top>|For', '<top>|While', '<top>|SB', '<top>|SB',
    'Invoke-PurchasePopupSweep|none'
  )
  $actualScopeLabels = [string[]]@($scopeRows | ForEach-Object { $_.Label })
  [Array]::Sort($actualScopeLabels, [StringComparer]::Ordinal)
  $expectedScopeLabels = [string[]]$SWEEP_SCOPE_EXPECTED
  [Array]::Sort($expectedScopeLabels, [StringComparer]::Ordinal)
  Check-Equal '§6 스윕 호출 회전 범위 기대 표 (소속 함수 | 범위 꼴 - for 3 · while 18 · 스크립트 블록 5 · 반복문 밖 1 · 자리가 늘거나 옮겨지면 회전마다 판정 한 번인지 다시 봄)' `
    ($actualScopeLabels -join ' ; ') ($expectedScopeLabels -join ' ; ')

  # ── §7 실행 행 ──
  Set-FakeWindow -Width 1272 -Height 717
  $script:rowRoot = Join-Path $tempRoot 'rows'
  New-Item -ItemType Directory -Path $script:rowRoot | Out-Null
  $canRunSweepRows = $haveResolve -and $haveJudge -and $haveStop -and $haveSave -and $haveArmInit -and $havePending -and $haveDialogRegion -and $haveSweepWiring -and
    ([bool]$PENDING_LINE) -and ($STOP_PHRASES.Count -eq 3)
  $canRunClearRows = $haveResolve -and $haveJudge -and $haveStop -and $haveSave -and $haveArmInit -and $havePending -and $haveDialogRegion -and $haveClearWiring -and
    ($STOP_PHRASES.Count -eq 3)
  function Start-SweepRow {
    # 행 머리: 모의 세계 되돌림 → 화면 · 실패 계획 → 일련번호 · 무장 값 · 플래그 → 행 그림 폴더
    param([string]$Name, [int]$Serial, [int]$Arm, [bool]$Failing = $false, [string]$Dialog = '', [string]$Bottom = '', [bool]$ClosePoint = $false, [bool]$Delegates = $false,
      [hashtable]$FailPlan = @{})
    Reset-MockWorld
    $script:mockScreen.Dialog = $Dialog
    $script:mockScreen.Bottom = $Bottom
    $script:mockScreen.Delegates = $Delegates
    if ($ClosePoint) { $script:mockScreen.Points['닫기'] = [pscustomobject]@{ X = 640; Y = 620 } }
    $script:mockFailPlan = $FailPlan
    Set-CaptureState -Serial $Serial -Arm $Arm -Failing $Failing
    $script:logDir = Join-Path $script:rowRoot $Name
    New-Item -ItemType Directory -Path $script:logDir -Force | Out-Null
  }
  function Get-RowDiagCount { return @(Get-ChildItem -LiteralPath $script:logDir -Filter 'unplayable_*.png' -File -ErrorAction SilentlyContinue).Count }
  function Get-DoneLineCount { return @($script:mockLogs | Where-Object { $_.StartsWith('[완료]', [StringComparison]::Ordinal) }).Count }
  function Get-PendingLineCount { return @($script:mockLogs | Where-Object { $_ -ceq $PENDING_LINE }).Count }
  function Format-SweepSummary {
    param([string]$Outcome)
    $delegateCount = @($script:mockEvents | Where-Object { @('reward', 'coop', 'board', 'weekly', 'network', 'currency') -contains $_ }).Count
    return ('{0} | 탐색 {1} · 클릭 {2} · 키 {3} | 대피 판정 {4} · 기존 {5} | 대화 {6} · 하단 판정 {7} · 하단 기존 {8} | 위임 {9} | 그림 {10} · 완료 {11} · 보류줄 {12} | 무장 {13}' -f
      $Outcome, (Get-EventCount 'find:*'), ((Get-EventCount 'click') + (Get-EventCount 'gameclick')), (Get-EventCount 'key:*'), (Get-EventCount 'park:judge'), (Get-EventCount 'park:other'),
      (Get-EventCount 'dialog:judge'), (Get-EventCount 'bottom:judge'), (Get-EventCount 'bottom:other'), $delegateCount, (Get-RowDiagCount), (Get-DoneLineCount), (Get-PendingLineCount),
      $script:unplayableArmSerial)
  }
  function Format-SweepShort {
    param([string]$Outcome)
    return ('{0} | 클릭 {1} · 보류줄 {2} · 완료 {3}' -f $Outcome, ((Get-EventCount 'click') + (Get-EventCount 'gameclick')), (Get-PendingLineCount), (Get-DoneLineCount))
  }
  function Format-StopLogs {
    # 정지 회전의 로그: [완료] 줄 하나 = 캡처 문구 · [진단] 줄(문맥(종류) - 화면 캡처 저장) 하나 · [진단] 이 [완료] 보다 먼저
    param([string]$Kind, [string]$ContextPrefix)
    $rowLogs = @($script:mockLogs)
    $doneLines = @($rowLogs | Where-Object { $_.StartsWith('[완료]', [StringComparison]::Ordinal) })
    $diagIndex = -1; $doneIndex = -1
    for ($logIndex = 0; $logIndex -lt $rowLogs.Count; $logIndex++) {
      if (($diagIndex -lt 0) -and $rowLogs[$logIndex].StartsWith('[진단]', [StringComparison]::Ordinal)) { $diagIndex = $logIndex }
      if (($doneIndex -lt 0) -and $rowLogs[$logIndex].StartsWith('[완료]', [StringComparison]::Ordinal)) { $doneIndex = $logIndex }
    }
    $diagPattern = '^\[진단\] ' + [regex]::Escape($ContextPrefix + '(' + $Kind + ')') + ' - 화면 캡처 저장: .*unplayable_\d{8}_h\d{2}m\d{2}s\d{2}\.png$'
    return ('문구 같음 {0} · 진단 줄 {1} · 진단 먼저 {2}' -f (($doneLines.Count -eq 1) -and ($doneLines[0] -ceq [string]$STOP_PHRASES[$Kind])),
      @($rowLogs | Where-Object { $_ -match $diagPattern }).Count, (($diagIndex -ge 0) -and ($diagIndex -lt $doneIndex)))
  }

  if (-not $canRunSweepRows) {
    Write-SectionFail '§7 준비: 새 함수 · 무장 · 보류 · 영역 · 스윕 배선 가운데 없는 것이 있어 스윕 행 S1 ~ S11b 를 건너뜁니다 (설계 5.1)'
  } else {
    # 원문 스윕: exit 를 센티널로 바꾸고 이름을 바꿔 적재 → 호출을 세는 덮개(같은 이름)가 원문을 부름. 판정 · 정지 문구 · 그림 함수는 원문
    $sweepRealText = (Convert-ExitSentinel -Text (Get-WorkerFunctionText 'Invoke-PurchasePopupSweep')) -replace '^function Invoke-PurchasePopupSweep', 'function Invoke-RealPurchasePopupSweep'
    Check-Equal '§7 준비: 원문 스윕의 exit 를 모두 센티널로 (남은 exit 0 - 같은 프로세스 실행)' (Get-ExitStatementCount $sweepRealText) 0
    Invoke-Expression $sweepRealText
    # 덮개는 -WaitReconnect 를 넘기지 않습니다 - 이 절의 '서버 접속 종료' 글은 '아님' 표본일 뿐이고, 그 창을 기다리는 것은 test_reconnect_dialog_wait 가 봅니다
    function Invoke-PurchasePopupSweep {
      param([System.Diagnostics.Process]$Game)
      $script:mockEvents.Add('sweep')
      $script:sweepCalls++
      if ($script:sweepCalls -gt 50) { throw '스윕 호출 50회 초과 - 하니스 무한 반복 방지' }
      return (Invoke-RealPurchasePopupSweep -Game $Game)
    }
    function Invoke-SweepRow {
      try {
        $sweepResult = Invoke-PurchasePopupSweep -Game $fakeGame
        return [string]$sweepResult
      } catch { return (Convert-RowException $_) }
    }
    # S1 ~ S3: 무장 · 양성(구매 '닫기' 모의는 좌표 · 위임 모의는 참) → 아무것도 누르지 않고 그림 → [완료] → EXIT 4
    foreach ($stopCase in @(
        @{ Id = 'S1'; Kind = 'disconnect-dialog'; Dialog = $OBS_D83; Bottom = ''; Dialogs = 1 },
        @{ Id = 'S2'; Kind = 'maintenance-dialog'; Dialog = $OBS_M; Bottom = ''; Dialogs = 1 },
        @{ Id = 'S3'; Kind = 'title-screen'; Dialog = $OBS_D83; Bottom = $OBS_T1272; Dialogs = 0 })) {
      Start-SweepRow -Name $stopCase.Id -Serial 5 -Arm 5 -Dialog $stopCase.Dialog -Bottom $stopCase.Bottom -ClosePoint $true -Delegates $true
      $stopOutcome = Invoke-SweepRow
      Check-Equal ('§7 {0} 무장 · {1} (닫기 좌표 · 위임 참) → 탐색 · 클릭 · 키 0 · 그림 1 · [완료] 1 · EXIT 4' -f $stopCase.Id, $stopCase.Kind) (Format-SweepSummary $stopOutcome) `
        ('EXIT 4 | 탐색 0 · 클릭 0 · 키 0 | 대피 판정 1 · 기존 0 | 대화 {0} · 하단 판정 1 · 하단 기존 0 | 위임 0 | 그림 1 · 완료 1 · 보류줄 0 | 무장 5' -f $stopCase.Dialogs)
      Check-Equal ('§7 {0} 로그: [완료] = 캡처 문구 · [진단] 줄(종류) · 진단 먼저' -f $stopCase.Id) (Format-StopLogs -Kind $stopCase.Kind -ContextPrefix '진행 불가 화면 정지 전') '문구 같음 True · 진단 줄 1 · 진단 먼저 True'
    }
    Start-SweepRow -Name 'S4' -Serial 5 -Arm 5 -Dialog $OBS_D83 -ClosePoint $true -Delegates $true -FailPlan @{ 'restart' = @(1) }
    Check-Equal '§7 S4 재시작 판독에서 실패 시작 → 판정 호출 0 · 정지 0 · 거짓 · 무장 값 그대로' (Format-SweepSummary (Invoke-SweepRow)) `
      'False | 탐색 0 · 클릭 0 · 키 0 | 대피 판정 0 · 기존 0 | 대화 0 · 하단 판정 0 · 하단 기존 0 | 위임 0 | 그림 0 · 완료 0 · 보류줄 0 | 무장 5'
    Start-SweepRow -Name 'S5' -Serial 5 -Arm 5 -Dialog $OBS_D83 -ClosePoint $true -Delegates $true -FailPlan @{ 'bottom:judge' = @(1) }
    Check-Equal '§7 S5 판정의 하단 판독에서 실패 시작 (대화 상자 모의는 연결 끊김) → 대화 판독 0 · 정지 0 · 기존 대피 · 탐색 0 · 거짓' (Format-SweepSummary (Invoke-SweepRow)) `
      'False | 탐색 0 · 클릭 0 · 키 0 | 대피 판정 1 · 기존 0 | 대화 0 · 하단 판정 1 · 하단 기존 0 | 위임 0 | 그림 0 · 완료 0 · 보류줄 0 | 무장 5'
    Start-SweepRow -Name 'S6' -Serial 5 -Arm 5 -Dialog $OBS_D83 -ClosePoint $true -Delegates $true -FailPlan @{ 'dialog:judge' = @(1) }
    Check-Equal '§7 S6 판정의 대화 상자 판독에서 실패 시작 → 정지 0 · 기존 대피 · 탐색 0 · 거짓 (새 가드)' (Format-SweepSummary (Invoke-SweepRow)) `
      'False | 탐색 0 · 클릭 0 · 키 0 | 대피 판정 1 · 기존 0 | 대화 1 · 하단 판정 1 · 하단 기존 0 | 위임 0 | 그림 0 · 완료 0 · 보류줄 0 | 무장 5'
    Start-SweepRow -Name 'S7' -Serial 5 -Arm 5 -Dialog $OBS_NEG_SERVER -ClosePoint $true -Delegates $true
    Check-Equal '§7 S7 무장 · 음성 · 구매 팝업 열림 → 판정 1 뒤 기존 흐름 그대로 (''닫기'' 클릭 1 · 참)' (Format-SweepSummary (Invoke-SweepRow)) `
      'True | 탐색 1 · 클릭 1 · 키 0 | 대피 판정 1 · 기존 1 | 대화 1 · 하단 판정 1 · 하단 기존 0 | 위임 0 | 그림 0 · 완료 0 · 보류줄 0 | 무장 5'
    # S8 (v1.3 P2-c): 앞선 실패 → 복구(일련번호 = 무장 값 + 1 · 플래그 거짓) · 양성 · 누를 거리 전부 있음 → 클릭 없는 참 · 보류 줄 1 / S9: 바로 뒤 같은 화면 → EXIT 4
    foreach ($pendingCase in @(
        @{ Id = 'S8'; Kind = 'disconnect-dialog'; Dialog = $OBS_D83; Bottom = ''; Dialogs = 1 },
        @{ Id = 'S8-M'; Kind = 'maintenance-dialog'; Dialog = $OBS_M; Bottom = ''; Dialogs = 1 },
        @{ Id = 'S8-T'; Kind = 'title-screen'; Dialog = $OBS_D83; Bottom = $OBS_T1272; Dialogs = 0 })) {
      Start-SweepRow -Name $pendingCase.Id -Serial 6 -Arm 5 -Dialog $pendingCase.Dialog -Bottom $pendingCase.Bottom -ClosePoint $true -Delegates $true
      Check-Equal ('§7 {0} 무장 아님 · {1} (닫기 좌표 · 위임 참) → 참 · 보류 줄 1 · 판정 안 대피만 · 탐색 · 클릭 · 하단 기존 · 위임 · 그림 · [완료] 0 · 무장 값 = 진입 일련번호' -f $pendingCase.Id, $pendingCase.Kind) `
        (Format-SweepSummary (Invoke-SweepRow)) ('True | 탐색 0 · 클릭 0 · 키 0 | 대피 판정 1 · 기존 0 | 대화 {0} · 하단 판정 1 · 하단 기존 0 | 위임 0 | 그림 0 · 완료 0 · 보류줄 1 | 무장 6' -f $pendingCase.Dialogs)
      Clear-RowEvents
      Check-Equal ('§7 S9({0}) 바로 뒤 같은 화면(사이 실패 없음) → EXIT 4 · 클릭 0 · 보류 줄 0' -f $pendingCase.Kind) (Format-SweepSummary (Invoke-SweepRow)) `
        ('EXIT 4 | 탐색 0 · 클릭 0 · 키 0 | 대피 판정 1 · 기존 0 | 대화 {0} · 하단 판정 1 · 하단 기존 0 | 위임 0 | 그림 1 · 완료 1 · 보류줄 0 | 무장 6' -f $pendingCase.Dialogs)
    }
    Start-SweepRow -Name 'S10' -Serial 6 -Arm 5 -Dialog $OBS_NEG_SERVER -ClosePoint $true -Delegates $true
    Check-Equal '§7 S10 무장 아님 · 음성 · 구매 팝업 열림 → 기존 흐름 그대로 (보류는 양성에만)' (Format-SweepShort (Invoke-SweepRow)) 'True | 클릭 1 · 보류줄 0 · 완료 0'
    Start-SweepRow -Name 'S10b' -Serial 6 -Arm 5 -Dialog $OBS_NEG_SERVER
    Check-Equal '§7 S10b 무장 아님 · 음성 · 누를 거리 없음 → 거짓 · 보류 줄 0 (시작 반복은 여기서 끝남 - 현행과 같음)' (Format-SweepShort (Invoke-SweepRow)) 'False | 클릭 0 · 보류줄 0 · 완료 0'

    # S11 · S11b: 시작 스윕 반복 셋을 AST 로 잘라 원문 스윕과 함께 돌림 (test_popup_helper_yield 의 반복 자르기와 같은 꼴)
    function Invoke-StartLoopRow {
      param([string]$LoopText)
      $Game = $fakeGame
      $loopOutcome = 'END'
      $loopLeak = 0
      try {
        $loopLeaked = @(& ([scriptblock]::Create($LoopText)))
        $loopLeak = $loopLeaked.Count
      } catch { $loopOutcome = Convert-RowException $_ }
      return [pscustomobject]@{ Outcome = $loopOutcome; Leak = $loopLeak }
    }
    function Format-LoopSummary {
      param($LoopResult)
      return ('{0} | 스윕 {1} · 1.2초 {2} · 클릭 {3} · 보류줄 {4} · 안전확인 {5} · 탐침 {6} · 새는 출력 {7}' -f $LoopResult.Outcome, (Get-EventCount 'sweep'), (Get-EventCount 'sleep:1200'),
        ((Get-EventCount 'click') + (Get-EventCount 'gameclick')), (Get-PendingLineCount), (Get-EventCount 'safecheck'), (Get-EventCount 'probe'), $LoopResult.Leak)
    }
    $startLoops = @($workerAst.FindAll({ param($node) ($node -is $T_For) -and ($node.Extent.Text -match 'Invoke-PurchasePopupSweep') -and ($node.Extent.Text -match '\$startSweep') }, $true))
    Check-Equal '§7 S11 준비: 시작 스윕 반복(for · 스윕 호출 · $startSweep) 3곳' $startLoops.Count 3
    $startLoopNumber = 0
    foreach ($startLoopAst in $startLoops) {
      $startLoopNumber++
      $startLoopOwner = Get-OwnerFunctionName $startLoopAst
      $startLoopText = Convert-ExitSentinel -Text ([string]$startLoopAst.Extent.Text)
      # 센티널은 줄 단독 exit 만 바꿉니다 - 한 줄에 붙은 exit(예: 'elseif (…) { exit 0 }')가 남으면 그 반복은 시험을 그 코드로 끝내므로 돌리지 않음(2026-12-07 점검)
      $startLoopExitCount = Get-ExitStatementCount $startLoopText
      Check-Equal ('§7 S11 준비: 시작 반복({0})의 exit 를 센티널로 (남은 exit 0 - 같은 프로세스 실행)' -f $startLoopOwner) $startLoopExitCount 0
      if ($startLoopExitCount -ne 0) { continue }
      Start-SweepRow -Name ('S11_{0}' -f $startLoopNumber) -Serial 1 -Arm 0 -Dialog $OBS_D83 -ClosePoint $true -Delegates $true
      Check-Equal ('§7 S11 시작 반복({0}) 반복 전 실패 → 복구(무장 아님) · 연결 끊김 → 시도 1 보류(참 · 1.2초 1) → 시도 2 EXIT 4 · 클릭 0' -f $startLoopOwner) `
        (Format-LoopSummary (Invoke-StartLoopRow -LoopText $startLoopText)) 'EXIT 4 | 스윕 2 · 1.2초 1 · 클릭 0 · 보류줄 1 · 안전확인 0 · 탐침 0 · 새는 출력 0'
      Start-SweepRow -Name ('S11b_{0}' -f $startLoopNumber) -Serial 5 -Arm 5 -Dialog $OBS_NEG_SERVER -ClosePoint $true -Delegates $true -FailPlan @{ 'restart' = @(2) }
      $script:mockScreen.AfterClick = { $script:mockScreen.Dialog = $OBS_D83; $script:mockScreen.Points = @{} }
      Check-Equal ('§7 S11b 시작 반복({0}) 남는 꼴 기록: 시도 1 닫기(참) → 창이 연결 끊김으로 → 시도 2 재시작 판독 실패 → 동결 · 탐침 → 되돌린 시도 2 보류(참) → 반복 끝 (고칠 방법 α 를 넣으면 EXIT 4 로 바뀜)' -f $startLoopOwner) `
        (Format-LoopSummary (Invoke-StartLoopRow -LoopText $startLoopText)) 'END | 스윕 3 · 1.2초 2 · 클릭 1 · 보류줄 1 · 안전확인 1 · 탐침 1 · 새는 출력 0'
    }
  }

  if (-not $canRunClearRows) {
    Write-SectionFail '§7 준비: 새 함수 · 무장 · 보류 · 영역 · 클리어 대기 배선 가운데 없는 것이 있어 클리어 대기 행 C1 ~ C9j 를 건너뜁니다 (설계 5.2)'
  } else {
    # 클리어 대기 블록: 표식 되돌림 + 새 if 두 문장을 잘라 한 번짜리 foreach 안에서 점소싱(규칙 3 - 상태 대입이 보이게)
    $clearBlockText = Convert-ExitSentinel -Text ([string]$clearStatements[$serialIndex - 2].Extent.Text + "`r`n" + [string]$clearStatements[$serialIndex - 1].Extent.Text)
    Check-Equal '§7 준비: 클리어 대기 블록의 exit 를 센티널로 (남은 exit 0)' (Get-ExitStatementCount $clearBlockText) 0
    $script:clearBlock = [scriptblock]::Create($clearBlockText)
    $script:gateConditionText = [string]$clearStatements[$serialIndex + 2].Clauses[0].Item1.Extent.Text
    function Invoke-ClearBlockRow {
      param([int]$Poll, [bool]$Episode = $false)
      $Game = $fakeGame
      $pollCounter = $Poll
      $reviveState = @{ Episode = $Episode }
      $clearWaitUnplayableKind = 'unset'
      $unplayableReadFailed = 'unset'
      $blockOutcome = 'END'
      $blockLeak = 0
      try {
        $blockLeaked = @(foreach ($once in 1) { . $script:clearBlock })
        $blockLeak = $blockLeaked.Count
      } catch { $blockOutcome = Convert-RowException $_ }
      $gateValue = [bool](Invoke-Expression $script:gateConditionText)
      return [pscustomobject]@{ Outcome = $blockOutcome; Kind = [string]$clearWaitUnplayableKind; Marker = [string]$unplayableReadFailed; Gate = $gateValue; Leak = $blockLeak }
    }
    function Format-ClearSummary {
      param($BlockResult)
      return ('{0} | 종류 {1} · 표식 {2} | 대화 {3} · 하단 {4} · 대피 {5} | 그림 {6} · 완료 {7} · 로그 {8} | 클릭 {9} · 새는 출력 {10}' -f $BlockResult.Outcome, (Format-Kind $BlockResult.Kind),
        $BlockResult.Marker, (Get-EventCount 'dialog:judge'), (Get-EventCount 'bottom:*'), (Get-EventCount 'park:*'), (Get-RowDiagCount), (Get-DoneLineCount), $script:mockLogs.Count,
        ((Get-EventCount 'click') + (Get-EventCount 'gameclick')), $BlockResult.Leak)
    }
    Start-SweepRow -Name 'C1' -Serial 5 -Arm 5 -Dialog $OBS_D83
    Check-Equal '§7 C1 짝수 폴 · 무장 · 연결 끊김 → 그림 1 · [완료] 1 · EXIT 4 · 클릭 0' (Format-ClearSummary (Invoke-ClearBlockRow -Poll 6)) `
      'EXIT 4 | 종류 disconnect-dialog · 표식 False | 대화 1 · 하단 0 · 대피 1 | 그림 1 · 완료 1 · 로그 2 | 클릭 0 · 새는 출력 0'
    Check-Equal '§7 C1 로그: [완료] = 캡처 문구 · [진단] 줄(종류) · 진단 먼저' (Format-StopLogs -Kind 'disconnect-dialog' -ContextPrefix '클리어 대기 진행 불가 화면 정지 전') '문구 같음 True · 진단 줄 1 · 진단 먼저 True'
    foreach ($recoverCase in @(@{ Id = 'C2'; FailMs = 0 }, @{ Id = 'C8'; FailMs = 1234 })) {
      Start-SweepRow -Name $recoverCase.Id -Serial 6 -Arm 5 -Dialog $OBS_D83
      $script:captureFailTotalMs = [double]$recoverCase.FailMs
      Check-Equal ('§7 {0} 짝수 폴 · 무장 아님(회전 안 앞선 실패 → 복구{1}) · 연결 끊김 → 보류 · 그림 0 · 로그 0 · 정지 0 · 표식 거짓' -f $recoverCase.Id, $(if ($recoverCase.FailMs) { ' - 같은 눈금 · 실패 누적 그대로' } else { '' })) `
        (Format-ClearSummary (Invoke-ClearBlockRow -Poll 6)) 'END | 종류 PENDING · 표식 False | 대화 1 · 하단 0 · 대피 1 | 그림 0 · 완료 0 · 로그 0 | 클릭 0 · 새는 출력 0'
      Clear-RowEvents
      Check-Equal ('§7 {0}b 이어 다음 짝수 폴(사이 실패 없음) → EXIT 4' -f $recoverCase.Id) (Format-ClearSummary (Invoke-ClearBlockRow -Poll 8)) `
        'EXIT 4 | 종류 disconnect-dialog · 표식 False | 대화 1 · 하단 0 · 대피 1 | 그림 1 · 완료 1 · 로그 2 | 클릭 0 · 새는 출력 0'
      Check-Equal ('§7 {0} 실패 누적 그대로 (판정은 누적을 보지 않음)' -f $recoverCase.Id) $script:captureFailTotalMs $recoverCase.FailMs
    }
    Start-SweepRow -Name 'C3' -Serial 5 -Arm 5 -Dialog $OBS_M
    Check-Equal '§7 C3 무장 · 점검 창 → 종류는 maintenance-dialog 이지만 정지 0 (클리어 대기는 연결 끊김만)' (Format-ClearSummary (Invoke-ClearBlockRow -Poll 6)) `
      'END | 종류 maintenance-dialog · 표식 False | 대화 1 · 하단 0 · 대피 1 | 그림 0 · 완료 0 · 로그 0 | 클릭 0 · 새는 출력 0'
    Start-SweepRow -Name 'C3T' -Serial 5 -Arm 5 -Dialog '' -Bottom $OBS_T1272
    Check-Equal '§7 C3 타이틀 하단 → 하단 판독 0 (-IncludeTitle 없음) · 빈 결과 · 정지 0' (Format-ClearSummary (Invoke-ClearBlockRow -Poll 6)) `
      'END | 종류 (빈) · 표식 False | 대화 1 · 하단 0 · 대피 1 | 그림 0 · 완료 0 · 로그 0 | 클릭 0 · 새는 출력 0'
    Start-SweepRow -Name 'C4' -Serial 5 -Arm 5 -Dialog $OBS_D83
    Check-Equal '§7 C4 홀수 폴 · 에피소드 아님 → 판정 호출 0 · 표식 거짓' (Format-ClearSummary (Invoke-ClearBlockRow -Poll 7)) `
      'END | 종류 unset · 표식 False | 대화 0 · 하단 0 · 대피 0 | 그림 0 · 완료 0 · 로그 0 | 클릭 0 · 새는 출력 0'
    Start-SweepRow -Name 'C5' -Serial 5 -Arm 5 -Dialog ''
    Check-Equal '§7 C5 홀수 폴 · 에피소드 → 판정 호출 1 (게이트와 같은 주기)' (Format-ClearSummary (Invoke-ClearBlockRow -Poll 7 -Episode $true)) `
      'END | 종류 (빈) · 표식 False | 대화 1 · 하단 0 · 대피 1 | 그림 0 · 완료 0 · 로그 0 | 클릭 0 · 새는 출력 0'
    Start-SweepRow -Name 'C6' -Serial 5 -Arm 5 -Failing $true -Dialog $OBS_D83
    Check-Equal '§7 C6 캡처 실패 중 → 판정 호출 0 · 표식 거짓' (Format-ClearSummary (Invoke-ClearBlockRow -Poll 6)) `
      'END | 종류 unset · 표식 False | 대화 0 · 하단 0 · 대피 0 | 그림 0 · 완료 0 · 로그 0 | 클릭 0 · 새는 출력 0'
    Start-SweepRow -Name 'C7' -Serial 5 -Arm 5 -Dialog $OBS_D83 -FailPlan @{ 'dialog:judge' = @(1) }
    $c7Result = Invoke-ClearBlockRow -Poll 6
    Check-Equal '§7 C7 판정 판독에서 실패 시작 → 정지 0 · 표식 참' (Format-ClearSummary $c7Result) 'END | 종류 (빈) · 표식 True | 대화 1 · 하단 0 · 대피 1 | 그림 0 · 완료 0 · 로그 0 | 클릭 0 · 새는 출력 0'
    Check-Equal '§7 C7 블록 뒤 게이트 조건 = 거짓 (대피 · 탐색 · 클릭이 그 회전에 안 돎)' $c7Result.Gate $false

    # C9 회전 구간 (P2-b · v1.3 P2-d): while 본문 최상위 문장 중 표식 되돌림부터 바닥 동결 if 까지를 잘라 한 번짜리 foreach 안에서 점소싱
    if ($freezeIndexes.Count -ne 1) {
      Write-SectionFail '§7 C9 준비: 바닥 동결 if 를 정확히 하나 찾지 못해 회전 구간 행을 건너뜁니다'
    } else {
      $segmentStatements = @($clearStatements[($serialIndex - 2)..($freezeIndexes[0])])
      $segmentText = Convert-ExitSentinel -Text ((@($segmentStatements | ForEach-Object { [string]$_.Extent.Text })) -join "`r`n")
      $segmentExitCount = Get-ExitStatementCount $segmentText
      Check-Equal '§7 C9 준비: 회전 구간의 exit 를 센티널로 (남은 exit 0 - 줄 단독이 아닌 exit 가 생기면 여기서 막힘)' $segmentExitCount 0
      $C9_REAL = @('Get-UnplayableScreenKind', 'Get-UnplayableStopReason', 'Resolve-ReviveSample', 'Get-CaptureFailTotalMs', 'Get-ReviveEpisodeAgeMs', 'Register-ReviveDispatch',
        'Register-ReviveNoAttempt', 'Register-RevivePurchasePopup', 'Resolve-ReviveDispatchSkip', 'Reset-ReviveUnseenDeath', 'Get-Date')
      $C9_MOCK = @('Move-CursorOutsideGame', 'Find-GameTextPoint', 'Click-ScreenPoint', 'Click-GamePoint', 'Focus-Game', 'Close-CoopMissionScreen', 'Close-CoopMissionBoardScreen',
        'Close-CurrencyOverviewScreen', 'Close-WeeklyCoopResetPopup', 'Find-ReviveAnchorPoint', 'Get-AutoHuntState', 'Get-AssistState', 'Get-DeathScreenInfo', 'Press-KeyVerified',
        'Test-SafeStopDuringCaptureFail', 'Get-InputSkipText', 'Write-AbyssClearFieldMetrics', 'Write-LifeDiagnostics', 'Write-RunLog', 'Save-UnplayableScreenDiagnostics',
        'Start-Sleep', 'Invoke-AbyssDeathExit')
      $C9_REAL_CALLEES = @('Move-CursorOutsideGame', 'Get-GameOcrText', 'Get-GameRegionOcrText', 'Resolve-UnplayableScreenKind', 'Get-Date')
      $c9RealOwners = @(@($C9_REAL | Where-Object { $_ -ne 'Get-Date' }) + @('Resolve-UnplayableScreenKind'))
      # 행 머리 (변수 대조 목록 = 이 사전의 이름) - 워커 상수는 위에서 평가한 원문 값
      $script:c9HeaderDefaults = [ordered]@{
        'Game' = $fakeGame; 'DungeonMode' = $false; 'TimeoutSeconds' = 300; 'pollCounter' = 6; 'reviveState' = $null; 'clearFieldMetrics' = @{}
        'reviveEnabled' = $reviveEnabled; 'reviveKey' = $reviveKey; 'reviveResumeKey' = $reviveResumeKey; 'reviveSettleSeconds' = $reviveSettleSeconds
        'reviveAnchorSettleMs' = $reviveAnchorSettleMs; 'reviveBlockedWaitSeconds' = $reviveBlockedWaitSeconds; 'reviveCheckpointLimit' = $reviveCheckpointLimit
        'reviveDispatchBudget' = $reviveDispatchBudget; 'ptStatueRevive' = $ptStatueRevive; 'ptWipeStatueRevive' = $ptWipeStatueRevive
        'assistAutoOn' = $assistAutoOn; 'assistKey' = $assistKey; 'rgPopupClose' = $rgPopupClose; 'rgCutsceneTop' = $rgCutsceneTop; 'rgCutsceneBottom' = $rgCutsceneBottom
        'rgUnplayableDialog' = $rgUnplayableDialog; 'ocrKoreanEngine' = $script:spyEngine
        'script:captureFailSerial' = 5; 'script:screenCaptureFailing' = $false; 'script:contentTag' = '[어비스]'; 'script:lastClickPerformed' = $false
        'script:lastClickSkipReason' = ''; 'script:userYieldTotalMs' = [double]0; 'script:userTouchTotalMs' = [double]0; 'script:windowFitTotalMs' = [double]0; 'script:unplayableArmSerial' = 5; 'script:captureFailTotalMs' = [double]0
        'script:captureFailingSince' = $null; 'script:lastKeySkipReason' = ''; 'script:lastClickSkipDetail' = ''; 'script:lastKeySkipDetail' = ''
      }
      # 준비 검사 - 명령 (두 방향): 구간이 직접 부르는 명령 = 실물 ∪ 모의
      $segmentCommands = @(Get-CommandNameList -Nodes $segmentStatements)
      $c9Overlap = @($C9_REAL | Where-Object { $C9_MOCK -contains $_ }).Count
      $c9Distinct = @(@($C9_REAL + $C9_MOCK) | Sort-Object -Unique).Count
      $c9CommandCheck = Compare-NameSets -Actual $segmentCommands -Expected @($C9_REAL + $C9_MOCK)
      Check-Equal '§7 C9 준비 - 명령(두 방향): 구간이 부르는 명령 = 실물 11 ∪ 모의 22' $c9CommandCheck '같음'
      Check-Equal '§7 C9 준비 - 실물 · 모의 목록: 겹침 · 합' ('{0} · {1}' -f $c9Overlap, $c9Distinct) '0 · 33'
      # 준비 검사 - 실물의 하위 명령 (두 방향)
      $realCalleeNodes = @(foreach ($c9RealOwner in $c9RealOwners) { if ($functionAsts.ContainsKey($c9RealOwner)) { $functionAsts[$c9RealOwner].Body } })
      $c9CalleeCheck = Compare-NameSets -Actual @(Get-CommandNameList -Nodes $realCalleeNodes) -Expected $C9_REAL_CALLEES
      Check-Equal '§7 C9 준비 - 실물의 하위 명령(두 방향) = 대피 · 하단 판독 · 대화 상자 판독 · 순수 판정 · Get-Date' $c9CalleeCheck '같음'
      # 준비 검사 - 변수 (두 방향): 구간이 읽기만 하는 변수 ∪ 실물이 읽는 바깥 값 = 행 머리 이름
      $segmentWritten = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
      $segmentRead = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
      foreach ($segmentStatement in $segmentStatements) {
        foreach ($segmentVariable in $segmentStatement.FindAll({ param($node) $node -is $T_Variable }, $true)) {
          if (Test-VariableWrite $segmentVariable) { [void]$segmentWritten.Add($segmentVariable.VariablePath.UserPath) } else { [void]$segmentRead.Add($segmentVariable.VariablePath.UserPath) }
        }
      }
      $segmentInputs = @($segmentRead | Where-Object { (-not $segmentWritten.Contains($_)) -and ($AUTOMATIC_VARIABLES -notcontains $_) })
      function Get-FunctionOutsideReads {
        # 실물 함수가 읽는 바깥 값: script: 값은 읽으면 모두(쓰기가 있어도 바깥 상태), 그 밖은 매개변수 · 함수 안 대입 · 자동 변수를 뺀 읽기 - 호출부는 @() 로 받음
        param([string]$Name)
        if (-not $functionAsts.ContainsKey($Name)) { return }
        $outsideFunctionAst = $functionAsts[$Name]
        $outsideParameters = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
        if ($outsideFunctionAst.Body.ParamBlock) { foreach ($outsideParameter in $outsideFunctionAst.Body.ParamBlock.Parameters) { [void]$outsideParameters.Add($outsideParameter.Name.VariablePath.UserPath) } }
        if ($outsideFunctionAst.Parameters) { foreach ($outsideParameter in $outsideFunctionAst.Parameters) { [void]$outsideParameters.Add($outsideParameter.Name.VariablePath.UserPath) } }
        $outsideWritten = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
        $outsideRead = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
        foreach ($outsideVariable in $outsideFunctionAst.Body.FindAll({ param($node) $node -is $T_Variable }, $true)) {
          if (Test-VariableWrite $outsideVariable) { [void]$outsideWritten.Add($outsideVariable.VariablePath.UserPath) } else { [void]$outsideRead.Add($outsideVariable.VariablePath.UserPath) }
        }
        foreach ($outsideName in $outsideRead) {
          if ($AUTOMATIC_VARIABLES -contains $outsideName) { continue }
          if ($outsideParameters.Contains($outsideName)) { continue }
          if ($outsideName.StartsWith('script:', [StringComparison]::OrdinalIgnoreCase)) { $outsideName; continue }
          if (-not $outsideWritten.Contains($outsideName)) { $outsideName }
        }
      }
      $realOutsideReads = @(foreach ($c9RealOwner in $c9RealOwners) { Get-FunctionOutsideReads $c9RealOwner })
      $c9VariableCheck = Compare-NameSets -Actual @($segmentInputs + $realOutsideReads) -Expected @($script:c9HeaderDefaults.Keys)
      Check-Equal '§7 C9 준비 - 변수(두 방향): 구간이 읽기만 하는 변수 ∪ 실물이 읽는 바깥 값 = 행 머리 이름 목록' $c9VariableCheck '같음'
      Check-Equal '§7 C9 준비 - 행 머리 이름 수 (구간 32 + 바깥 5)' $script:c9HeaderDefaults.Count 37
      $c9Ready = ($segmentExitCount -eq 0) -and ($c9CommandCheck -ceq '같음') -and ($c9Overlap -eq 0) -and ($c9Distinct -eq 33) -and ($c9CalleeCheck -ceq '같음') -and ($c9VariableCheck -ceq '같음')
      if (-not $c9Ready) {
        Write-SectionFail '§7 C9 준비 검사가 어긋나 회전 구간 행 C9a ~ C9j 를 건너뜁니다 (모의 밖 명령이 실물로 돌거나 빈 값이 길을 몰래 바꿀 수 있음)'
      } else {
        $script:c9Block = [scriptblock]::Create($segmentText)
        function Get-C9Resolution {
          # 실행 때 해석 대조 (2026-12-07 변이 4fT6 - 두 목록은 선언뿐이라 실물 하나를 모의 목록으로 옮겨도 겹침 · 합 · 명령 합집합이 그대로여서 살아남았음).
          # 이름마다 지금 풀리는 명령을 봅니다: 실물 = 워커 함수 원문을 그대로 적재한 함수(정의 글 = 워커 함수 글 - 모의도 Invoke-Expression 으로 정의돼 정의 파일로는
          # 가를 수 없음) · Get-Date 는 cmdlet, 모의 = 정의 글이 워커 함수 글과 다른 함수(워커에 없는 이름은 함수이기만 하면 됨 - Start-Sleep 이 cmdlet 이면 모의 빠짐).
          # 실물이 부르는 하위 명령도 같은 규칙(순수 판정 · Get-Date 는 실물, 대피 · 판독 둘은 모의). Invoke-C9Run 안에서 불러 그 안의 지역 모의(진단 그림)까지
          # 회전이 실제로 부르는 자리와 같은 범위에서 봅니다. 반환: '어긋남 없음' 또는 어긋난 이름 목록
          $resolutionMismatches = New-Object System.Collections.Generic.List[string]
          $resolutionReal = @(@($C9_REAL) + @('Resolve-UnplayableScreenKind') | Sort-Object -Unique)
          $resolutionMock = @(@($C9_MOCK) + @($C9_REAL_CALLEES | Where-Object { $resolutionReal -notcontains $_ }) | Sort-Object -Unique)
          foreach ($resolutionName in $resolutionReal) {
            $resolvedCommand = Get-Command -Name $resolutionName -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($resolutionName -ceq 'Get-Date') { $resolutionOk = ($null -ne $resolvedCommand) -and ($resolvedCommand.CommandType -eq 'Cmdlet') }
            else {
              $resolutionOk = ($null -ne $resolvedCommand) -and ($resolvedCommand.CommandType -eq 'Function') -and $functionAsts.ContainsKey($resolutionName) -and
                ([string]$resolvedCommand.ScriptBlock.Ast.Extent.Text -ceq (Get-WorkerFunctionText $resolutionName))
            }
            if (-not $resolutionOk) { $resolutionMismatches.Add('실물 ' + $resolutionName) }
          }
          foreach ($resolutionName in $resolutionMock) {
            $resolvedCommand = Get-Command -Name $resolutionName -ErrorAction SilentlyContinue | Select-Object -First 1
            $resolutionOk = ($null -ne $resolvedCommand) -and ($resolvedCommand.CommandType -eq 'Function') -and
              (-not ($functionAsts.ContainsKey($resolutionName) -and ([string]$resolvedCommand.ScriptBlock.Ast.Extent.Text -ceq (Get-WorkerFunctionText $resolutionName))))
            if (-not $resolutionOk) { $resolutionMismatches.Add('모의 ' + $resolutionName) }
          }
          if ($resolutionMismatches.Count -eq 0) { return '어긋남 없음' }
          return ($resolutionMismatches -join ', ')
        }
        function Invoke-C9Run {
          # 회전 구간을 회전마다 한 번짜리 foreach 안에서 점소싱 (continue 는 회전 끝으로) - 회전마다 사건 · 결과를 남김
          param([object[]]$C9Turns, [hashtable]$C9Overrides = @{})
          foreach ($c9HeaderKey in @($script:c9HeaderDefaults.Keys)) {
            $c9HeaderValue = $script:c9HeaderDefaults[$c9HeaderKey]
            if ($C9Overrides.ContainsKey($c9HeaderKey)) { $c9HeaderValue = $C9Overrides[$c9HeaderKey] }
            if ($c9HeaderKey.StartsWith('script:', [StringComparison]::Ordinal)) { Set-Variable -Name $c9HeaderKey.Substring(7) -Value $c9HeaderValue -Scope Script }
            else { Set-Variable -Name $c9HeaderKey -Value $c9HeaderValue }
          }
          $reviveState = New-ReviveState
          function Save-UnplayableScreenDiagnostics { param([System.Diagnostics.Process]$Game, [string]$Context) $script:mockEvents.Add('diagsave') }
          # 실행 때 해석이 어긋나면 회전을 돌리지 않습니다 - 모의가 빠진 이름이 실물로 돌아 진짜 입력 · 대기가 나지 않게 (행은 결과 없음으로 FAIL)
          $script:c9Resolution = Get-C9Resolution
          if ($script:c9Resolution -cne '어긋남 없음') { return }
          # 시작 마감은 '지금 + 한도' 보다 5초 앞 - 동결 블록의 되돌림('지금 + 한도')이 이 줄과 같은 시계 눈금 안에 나면 두 값이 같아져 'reset' 이 'same' 으로
          # 읽혔음 (2026-12-07 변이 실행 67번 중 5번 흔들림 - C9c 3 · C9d 3, 4d 는 둘 다). 5초 앞이어도 남은 시간이 길어 회전 안의 마감 검사 길은 그대로
          $deadline = (Get-Date).AddSeconds($TimeoutSeconds - 5)
          $autoHuntPresses = 0; $assistPresses = 0; $assistMissCount = 0; $wipeButtonMisses = 0
          $reviveAnchorDiagDone = $false; $wipeAnchorDiagDone = $false; $deadlineDeathLogged = $false
          $c9Results = New-Object System.Collections.Generic.List[object]
          foreach ($c9Turn in $C9Turns) {
            $pollCounter = [int]$c9Turn.Poll
            $script:mockReadCounts = @{}
            $script:mockFailPlan = $(if ($c9Turn.ContainsKey('FailPlan')) { $c9Turn.FailPlan } else { @{} })
            $script:mockEvents.Clear(); $script:mockLogs.Clear()
            $clearWaitUnplayableKind = 'unset'
            $reviveAction = 'unset'   # 부활 판정기 결과 - 표본이 무효(판정 판독 실패 회전)면 'skip', 유효 생존이면 'none' 인지 회전마다 봄(설계 5.2 ④′)
            $c9DeadlineBefore = $deadline
            $c9TurnStart = Get-Date
            $c9Outcome = 'END'
            $c9Leak = 0
            try {
              $c9Leaked = @(foreach ($once in 1) { . $script:c9Block })
              $c9Leak = $c9Leaked.Count
            } catch { $c9Outcome = Convert-RowException $_ }
            $c9Results.Add([pscustomobject]@{ Outcome = $c9Outcome; Kind = [string]$clearWaitUnplayableKind; Marker = [string]$unplayableReadFailed; DeadlineBefore = $c9DeadlineBefore
                DeadlineAfter = $deadline; TurnStart = $c9TurnStart; TurnEnd = (Get-Date); Timeout = $TimeoutSeconds; Events = @($script:mockEvents); Leak = $c9Leak
                ReviveAction = [string]$reviveAction })
          }
          return $c9Results.ToArray()
        }
        function Format-C9Turn {
          param($C9Turn)
          if (($null -eq $C9Turn) -or ($null -eq $C9Turn.PSObject.Properties['Events'])) { return ('(회전 결과 없음: {0})' -f [string]$C9Turn) }
          $turnEvents = @($C9Turn.Events)
          $deadlineState = 'other'
          if ($C9Turn.DeadlineAfter -eq $C9Turn.DeadlineBefore) { $deadlineState = 'same' }
          elseif (($C9Turn.DeadlineAfter -ge $C9Turn.TurnStart.AddSeconds($C9Turn.Timeout)) -and ($C9Turn.DeadlineAfter -le $C9Turn.TurnEnd.AddSeconds($C9Turn.Timeout))) { $deadlineState = 'reset' }
          $skipSearches = Get-ListCount -List $turnEvents -Pattern 'find:넘기'
          return ('{0} | 종류 {1} · 표식 {2} | 자동사냥 키 {3} · ASSIST 키 {4} · 넘기 탐색 {5} · 클릭 {6} | 사망판독 {7} · 판정 {8} · 안전확인 {9} · 마감 {10} · 사망퇴장 {11} · 그림 {12} · 새는 출력 {13} | 부활 판정 {14}' -f
            $C9Turn.Outcome, (Format-Kind $C9Turn.Kind), $C9Turn.Marker, (Get-ListCount -List $turnEvents -Pattern ('key:{0}' -f $reviveResumeKey)),
            (Get-ListCount -List $turnEvents -Pattern ('key:{0}' -f $assistKey)), $(if ($skipSearches -ge 1) { '1+' } else { '0' }),
            ((Get-ListCount -List $turnEvents -Pattern 'click') + (Get-ListCount -List $turnEvents -Pattern 'gameclick')), (Get-ListCount -List $turnEvents -Pattern 'death'),
            (Get-ListCount -List $turnEvents -Pattern 'dialog:judge'), (Get-ListCount -List $turnEvents -Pattern 'safecheck'), $deadlineState,
            (Get-ListCount -List $turnEvents -Pattern 'deathexit'), (Get-ListCount -List $turnEvents -Pattern 'diagsave'), $C9Turn.Leak, $C9Turn.ReviveAction)
        }
        function Start-C9Row {
          param([string]$Dialog = '')
          Reset-MockWorld
          $script:mockScreen.Dialog = $Dialog
          $script:mockScreen.Dead = $false; $script:mockScreen.Hunt = 'off'; $script:mockScreen.Assist = 'off'
        }
        # 준비 검사 - 실행 때 해석: 회전 0개로 한 번 불러 Invoke-C9Run 안의 지역 모의까지 회전과 같은 범위에서 봄 (어긋나면 아래 행은 회전 없이 결과 없음으로 FAIL)
        $script:c9Resolution = '검사 안 함'
        [void](Invoke-C9Run -C9Turns @())
        Check-Equal '§7 C9 준비 - 실행 때 해석: 실물 이름 → 워커 함수 원문 적재(Get-Date 는 cmdlet) · 모의 이름 → 시험의 정의 (하위 명령 포함)' $script:c9Resolution '어긋남 없음'
        # 판정 판독 실패 회전: 사망 표본은 그 실패로 무효($deathSampleBlocked) → 부활 판정 'skip'(갈래 사슬에 skip 갈래 없음 - 아무것도 안 함)
        $C9_QUIET = 'END | 종류 (빈) · 표식 True | 자동사냥 키 0 · ASSIST 키 0 · 넘기 탐색 0 · 클릭 0 | 사망판독 1 · 판정 1 · 안전확인 0 · 마감 same · 사망퇴장 0 · 그림 0 · 새는 출력 0 | 부활 판정 skip'
        Start-C9Row
        $c9Run = @(Invoke-C9Run -C9Turns @(@{ Poll = 6 }))
        Check-Equal '§7 C9a 대조: 판정 판독 성공 · 음성 · 사망 아님 → Space · H 누름 · ''넘기'' 탐색 · 안전 확인 0' (Format-C9Turn $c9Run[0]) `
          'END | 종류 (빈) · 표식 False | 자동사냥 키 1 · ASSIST 키 1 · 넘기 탐색 1+ · 클릭 0 | 사망판독 1 · 판정 1 · 안전확인 0 · 마감 same · 사망퇴장 0 · 그림 0 · 새는 출력 0 | 부활 판정 none'
        Start-C9Row
        $c9Run = @(Invoke-C9Run -C9Turns @(@{ Poll = 6; FailPlan = @{ 'dialog:judge' = @(1) } }))
        Check-Equal '§7 C9b 판정 판독 실패 · 사망 판독이 복구(생존) → 누름 0 · ''넘기'' 탐색 0 · 클릭 0 · 안전 확인 0 · 마감 그대로 · 사망 퇴장 0' (Format-C9Turn $c9Run[0]) $C9_QUIET
        Start-C9Row
        $c9Run = @(Invoke-C9Run -C9Turns @(@{ Poll = 6; FailPlan = @{ 'dialog:judge' = @(1); 'death' = @(1) } }))
        Check-Equal '§7 C9c 판정 판독 실패 · 사망 판독도 실패 → 누름 0 · ''넘기'' 탐색 0 · 안전 확인 1 · 마감 = 지금 + 한도' (Format-C9Turn $c9Run[0]) `
          'END | 종류 (빈) · 표식 True | 자동사냥 키 0 · ASSIST 키 0 · 넘기 탐색 0 · 클릭 0 | 사망판독 1 · 판정 1 · 안전확인 1 · 마감 reset · 사망퇴장 0 · 그림 0 · 새는 출력 0 | 부활 판정 skip'
        Start-C9Row
        $c9Run = @(Invoke-C9Run -C9Turns @(@{ Poll = 6; FailPlan = @{ 'dialog:judge' = @(1) } }) -C9Overrides @{ 'reviveEnabled' = $false })
        Check-Equal '§7 C9d 부활 끔 · 판정 판독 실패 → 사망 판독 0 · 누름 0 · 안전 확인 1' (Format-C9Turn $c9Run[0]) `
          'END | 종류 (빈) · 표식 True | 자동사냥 키 0 · ASSIST 키 0 · 넘기 탐색 0 · 클릭 0 | 사망판독 0 · 판정 1 · 안전확인 1 · 마감 reset · 사망퇴장 0 · 그림 0 · 새는 출력 0 | 부활 판정 unset'
        Start-C9Row
        $c9Run = @(Invoke-C9Run -C9Turns @(@{ Poll = 6; FailPlan = @{ 'dialog:judge' = @(1) } }, @{ Poll = 7 }))
        Check-Equal '§7 C9e 회전 1 (= C9b)' (Format-C9Turn $c9Run[0]) $C9_QUIET
        Check-Equal '§7 C9e 회전 2 (홀수 폴 · 실패 없음 · 판정 0) → 누름 2 (표식이 매 회전 되돌려짐)' (Format-C9Turn $c9Run[1]) `
          'END | 종류 unset · 표식 False | 자동사냥 키 1 · ASSIST 키 1 · 넘기 탐색 0 · 클릭 0 | 사망판독 1 · 판정 0 · 안전확인 0 · 마감 same · 사망퇴장 0 · 그림 0 · 새는 출력 0 | 부활 판정 none'
        Start-C9Row -Dialog $OBS_D83
        $c9Run = @(Invoke-C9Run -C9Turns @(@{ Poll = 6 }) -C9Overrides @{ 'script:unplayableArmSerial' = 4 })
        Check-Equal '§7 C9f 무장 아님(일련번호 = 무장 값 + 1 · 플래그 거짓) · 연결 끊김 · 사망 아님 → 보류 · 정지 0 · 그림 0 · 표식 거짓 · 입력 셋은 C9a 와 같음 (보류 회전을 지금 동작으로 흘림 - 5.2 ③)' `
          (Format-C9Turn $c9Run[0]) 'END | 종류 PENDING · 표식 False | 자동사냥 키 1 · ASSIST 키 1 · 넘기 탐색 1+ · 클릭 0 | 사망판독 1 · 판정 1 · 안전확인 0 · 마감 same · 사망퇴장 0 · 그림 0 · 새는 출력 0 | 부활 판정 none'
        # 두 감시의 판독이 화면을 못 뜬 회전 (2026-12-20 - 두 감시가 공용 캡처를 쓰게 되어 실패를 등록): 그 회전의 남은 감시와 컷신 찾기는 건너뛰고 바닥 동결이 안전 확인을
        # 하되 마감은 그대로 둡니다 - 그 전에는 이 판독이 실패를 등록하지 않아 되돌림도 없었고, 한 번의 짧은 실패가 마감을 한 한도만큼 늦추지 않아야 합니다 (설계 리뷰 2차)
        Start-C9Row
        $c9Run = @(Invoke-C9Run -C9Turns @(@{ Poll = 6; FailPlan = @{ 'hunt' = @(1) } }))
        Check-Equal '§7 C9g 자동사냥 감시의 판독 실패 → 누름 0 · ''넘기'' 탐색 0 · 안전 확인 1 · 마감 그대로' (Format-C9Turn $c9Run[0]) `
          'END | 종류 (빈) · 표식 False | 자동사냥 키 0 · ASSIST 키 0 · 넘기 탐색 0 · 클릭 0 | 사망판독 1 · 판정 1 · 안전확인 1 · 마감 same · 사망퇴장 0 · 그림 0 · 새는 출력 0 | 부활 판정 none'
        Check-Equal '§7 C9g 그 회전의 판독 수: 자동사냥 1 · ASSIST 0 (다음 감시가 화면을 다시 떠 실패 표시를 풀지 않음)' `
          ('{0}/{1}' -f (Get-ListCount -List $c9Run[0].Events -Pattern 'hunt'), (Get-ListCount -List $c9Run[0].Events -Pattern 'assist')) '1/0'
        Start-C9Row
        $c9Run = @(Invoke-C9Run -C9Turns @(@{ Poll = 6; FailPlan = @{ 'assist' = @(1) } }, @{ Poll = 7; FailPlan = @{ 'death' = @(1) } }))
        Check-Equal '§7 C9h 회전 1: ASSIST 감시의 판독 실패 → ASSIST 키 0 · ''넘기'' 탐색 0 · 안전 확인 1 · 마감 그대로 (자동사냥 키는 그 앞 감시)' (Format-C9Turn $c9Run[0]) `
          'END | 종류 (빈) · 표식 False | 자동사냥 키 1 · ASSIST 키 0 · 넘기 탐색 0 · 클릭 0 | 사망판독 1 · 판정 1 · 안전확인 1 · 마감 same · 사망퇴장 0 · 그림 0 · 새는 출력 0 | 부활 판정 none'
        Check-Equal '§7 C9h 회전 2: 실패가 이어져 사망 판독도 못 함 → 누름 0 · 안전 확인 1 · 마감 = 지금 + 한도 (감시에서 시작됐다는 표식은 회전마다 새로 정함)' (Format-C9Turn $c9Run[1]) `
          'END | 종류 unset · 표식 False | 자동사냥 키 0 · ASSIST 키 0 · 넘기 탐색 0 · 클릭 0 | 사망판독 1 · 판정 0 · 안전확인 1 · 마감 reset · 사망퇴장 0 · 그림 0 · 새는 출력 0 | 부활 판정 skip'
        Start-C9Row
        $c9Run = @(Invoke-C9Run -C9Turns @(@{ Poll = 6; FailPlan = @{ 'find:넘기' = @(1, 2) } }))
        Check-Equal '§7 C9i 두 감시는 성공 · 컷신 찾기에서 실패 → 예전처럼 마감 = 지금 + 한도 (두 감시가 시작한 실패만 뺌)' (Format-C9Turn $c9Run[0]) `
          'END | 종류 (빈) · 표식 False | 자동사냥 키 1 · ASSIST 키 1 · 넘기 탐색 1+ · 클릭 0 | 사망판독 1 · 판정 1 · 안전확인 1 · 마감 reset · 사망퇴장 0 · 그림 0 · 새는 출력 0 | 부활 판정 none'
        Start-C9Row
        $c9Run = @(Invoke-C9Run -C9Turns @(@{ Poll = 6; FailPlan = @{ 'find:넘기' = @(1, 2) } }) -C9Overrides @{ 'assistAutoOn' = $false })
        Check-Equal '§7 C9j 어시스트 자동 켜기를 끈 채 자동사냥 감시는 성공 · 컷신 찾기에서 실패 → 마감 = 지금 + 한도 (자동사냥 감시의 표식을 어시스트 감시가 덮지 않는 길)' (Format-C9Turn $c9Run[0]) `
          'END | 종류 (빈) · 표식 False | 자동사냥 키 1 · ASSIST 키 0 · 넘기 탐색 1+ · 클릭 0 | 사망판독 1 · 판정 1 · 안전확인 1 · 마감 reset · 사망퇴장 0 · 그림 0 · 새는 출력 0 | 부활 판정 none'
      }
    }
  }

  # ── §3 오프라인 재생 (설계 8.1 §3 - 실물 판독 함수로 모의를 덮으므로 맨 끝) ──
  $imageRoot = Join-Path $projectRoot '던전이미지'
  $replayCases = @(
    @{ Id = 'D1'; Name = '연결 끊김 창 09-03 06:09'; Path = '공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260903_h06m09s05.png'; Title = 'disconnect-dialog'; Plain = 'disconnect-dialog' },
    @{ Id = 'D2'; Name = '연결 끊김 창 09-03 06:10'; Path = '공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260903_h06m10s26.png'; Title = 'disconnect-dialog'; Plain = 'disconnect-dialog' },
    @{ Id = 'D3'; Name = '연결 끊김 창 09-03 06:11'; Path = '공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260903_h06m11s46.png'; Title = 'disconnect-dialog'; Plain = 'disconnect-dialog' },
    @{ Id = 'D4'; Name = '연결 끊김 창 09-06 02:42'; Path = '공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260906_h02m42s51.png'; Title = 'disconnect-dialog'; Plain = 'disconnect-dialog' },
    @{ Id = 'D5'; Name = '연결 끊김 창 09-06 02:44'; Path = '공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260906_h02m44s13.png'; Title = 'disconnect-dialog'; Plain = 'disconnect-dialog' },
    @{ Id = 'D6'; Name = '연결 끊김 창 09-06 02:45'; Path = '공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260906_h02m45s35.png'; Title = 'disconnect-dialog'; Plain = 'disconnect-dialog' },
    @{ Id = 'D7'; Name = '연결 끊김 창 12-10 06:00 (1788 · 클리어 대기 실기)'; Path = '공통\20261210_점검이벤트_06시실기\Log폴더_사본\unplayable_20261210_h06m00s20.png'; Title = 'disconnect-dialog'; Plain = 'disconnect-dialog' },
    @{ Id = 'M1'; Name = '서버 점검 창 11-12 06:00 (입장 로딩 화면 위)'; Path = '공통\20261113_다크모드\Log폴더_실기3전\error_20261112_h06m00s50.png'; Title = 'maintenance-dialog'; Plain = 'maintenance-dialog' },
    @{ Id = 'T1'; Name = '타이틀 11-12 06:02'; Path = '공통\20261113_다크모드\Log폴더_실기3전\error_20261112_h06m02s37.png'; Title = 'title-screen'; Plain = '' },
    @{ Id = 'T2'; Name = '타이틀 11-12 06:04'; Path = '공통\20261113_다크모드\Log폴더_실기3전\error_20261112_h06m04s24.png'; Title = 'title-screen'; Plain = '' },
    @{ Id = 'T3'; Name = '타이틀 10-08 09:11:10'; Path = '어비스\20261008_메뉴아이콘_실기3_2차\frames\cap_091110_695_1914x1093.png'; Title = 'title-screen'; Plain = '' },
    @{ Id = 'T4'; Name = '타이틀 10-08 09:11:21'; Path = '어비스\20261008_메뉴아이콘_실기3_2차\frames\cap_091121_819_1914x1093.png'; Title = 'title-screen'; Plain = '' },
    @{ Id = 'T5'; Name = '타이틀 12-08 14:43:09 (1908 · AII → 세)'; Path = '공통\20261208_점검이벤트_타이틀시험\Log폴더_사본\unplayable_20261208_h14m43s09.png'; Title = 'title-screen'; Plain = '' },
    @{ Id = 'T6'; Name = '타이틀 12-08 14:43:33 (1908)'; Path = '공통\20261208_점검이벤트_타이틀시험\Log폴더_사본\unplayable_20261208_h14m43s33.png'; Title = 'title-screen'; Plain = '' },
    @{ Id = 'N1'; Name = '서버 접속 종료 11-13 01:48'; Path = '공통\20261113_다크모드\Log폴더_실기전\error_20261113_h01m48s36.png'; Title = ''; Plain = '' },
    @{ Id = 'N2'; Name = '서버 접속 종료 11-30 09:39'; Path = '어비스\20261130_재입장대기_팝업중HUD글자없음_클리어추론불발\error_20261130_h09m39s43.png'; Title = ''; Plain = '' },
    @{ Id = 'N3'; Name = '클리어 화면 11-30 09:43'; Path = '어비스\20261130_재입장대기_팝업중HUD글자없음_클리어추론불발\error_20261130_h09m43s13.png'; Title = ''; Plain = '' },
    @{ Id = 'N4'; Name = '점검 예고 띠 09-17 05:46 (던전)'; Path = '던전\20260917_콘솔카드_정지프레임_3장\carddiag_20260917_h05m46s40_stop.png'; Title = ''; Plain = '' },
    @{ Id = 'N5'; Name = '점검 예고 띠 10-15 05:00 (어비스)'; Path = '어비스\20261014_②_이어받기\신버전_②\08_D-1\error_20261015_h05m00s55.png'; Title = ''; Plain = '' },
    @{ Id = 'N6'; Name = '네트워크 불안정 팝업 09-02 02:52'; Path = '공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260902_h02m52s09.png'; Title = ''; Plain = '' },
    @{ Id = 'N7'; Name = '주간 전리품 입장 불가 11-16 06:02'; Path = '어비스\20261116_⑤d_S분리_실기\주간전리품팝업_밤샘무한반복_error_20261116_h06m02s53.png'; Title = ''; Plain = '' },
    @{ Id = 'N8'; Name = '주간 전리품 입장 불가 11-16 09:01'; Path = '어비스\20261116_⑤d_S분리_실기\worker_logs\error_20261116_h09m01s34.png'; Title = ''; Plain = '' },
    @{ Id = 'N9'; Name = '어비스 선택 화면'; Path = '어비스\20260918_다른던전가기_01_어비스선택오버레이_3카드_X_1272x717.png'; Title = ''; Plain = '' },
    @{ Id = 'N10'; Name = '어비스 상세 화면'; Path = '어비스\20260918_다른던전가기_01b_카드클릭후_상세화면_광기의동굴_함께하기_1272x717.png'; Title = ''; Plain = '' },
    @{ Id = 'N11'; Name = '우연한 만남 매칭 패널'; Path = '어비스\20260918_다시하기_01_클릭직후_우연한만남패널_1of4_1272x717.png'; Title = ''; Plain = '' },
    @{ Id = 'N12'; Name = '회복 물약 팝업'; Path = '어비스\20260918_다시하기_05_입장직후_회복물약팝업_1272x717.png'; Title = ''; Plain = '' },
    @{ Id = 'N13'; Name = '클리어 화면 11-16 14:19'; Path = '어비스\20261116_v2112_재입장대기300초_새판클리어화면_정지\error_20261116_h14m19s04_정지순간_새판클리어화면.png'; Title = ''; Plain = '' },
    @{ Id = 'N14'; Name = '던전 안 11-16 13:57'; Path = '어비스\20261116_v2112_재입장대기300초_새판클리어화면_정지\error_20261116_h13m57s32_클리어대기필드판정_추적기깨짐.png'; Title = ''; Plain = '' }
  )
  if ($SkipReplay) {
    'SKIP §3 오프라인 재생: -SkipReplay 로 건너뜁니다'
  } elseif (-not ($haveResolve -and $haveJudge -and $haveDialogRegion -and $haveArmInit)) {
    Write-SectionFail '§3 준비: 판정 함수 · 대화 상자 영역 · 무장 초기화가 없어 재생을 건너뜁니다'
  } elseif (-not (Test-Path -LiteralPath $imageRoot)) {
    "SKIP §3 오프라인 재생: 던전이미지 폴더가 없어 건너뜁니다 (로컬 전용 - 개발 PC 외): $imageRoot"
  } else {
    $missingImages = @($replayCases | Where-Object { -not (Test-Path -LiteralPath (Join-Path $imageRoot $_.Path)) })
    foreach ($missingImage in $missingImages) { Write-SectionFail ('§3 재생 그림 없음: {0} - 폴더를 옮겼다면 이 시험의 경로도 함께 고칠 것' -f $missingImage.Path) }
    $replayEngine = $null
    try {
      Add-Type -AssemblyName System.Runtime.WindowsRuntime
      [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
      [Windows.Graphics.Imaging.BitmapPixelFormat, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
      [Windows.Globalization.Language, Windows.Globalization, ContentType=WindowsRuntime] | Out-Null
      [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null
      $asTaskMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() |
        Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 } | Select-Object -First 1
      $replayEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('ko')))
    } catch { $replayEngine = $null }
    if ($missingImages.Count -gt 0) {
      # 위에서 FAIL 로 셌습니다
    } elseif (-not $replayEngine) {
      'SKIP §3 오프라인 재생: ko OCR 엔진을 만들 수 없어 건너뜁니다 (언어 팩 없음)'
    } else {
      # 워커 캡처 본문 그대로 - 화면 취득 한 줄만 그림의 같은 자리를 옮김(test_abyss_weekly_loot_popup §2 와 같은 방식). 대피는 모의(사건만 적음)
      Set-MockFunction -Name 'Test-BlankCapture' -Fallback 'param($Bitmap)' -Body { return $false }
      Set-MockFunction -Name 'Test-DesktopRenderingAlive' -Body { return $true }
      Set-MockFunction -Name 'Register-CaptureSuccess' -Body { $script:screenCaptureFailing = $false }
      Set-MockFunction -Name 'Register-CaptureFailure' -Fallback 'param($GameWindowIssue)' -Body { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true }
      Set-MockFunction -Name 'Invoke-AutoRefocus' -Fallback 'param($Game)' -Body { }
      $script:replayWindow = $null
      function Copy-ReplayRegion {
        param($Graphics, [int]$Left, [int]$Top, [int]$Width, [int]$Height)
        $Graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
        $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
        $Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
        $Graphics.DrawImage($script:replayWindow, (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)), (New-Object System.Drawing.Rectangle($Left, $Top, $Width, $Height)), [System.Drawing.GraphicsUnit]::Pixel)
      }
      function Wait-GameUncoveredForRead { param($Game) return $false }   # 여기서는 안 가려진 게임만 - 가려진 때는 test_cover_read_entry
      $captureSource = Get-WorkerFunctionText 'Get-GameRegionCapture'
      $screenCopyLine = '$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)'
      Check-Equal '§3 재생 전제: 워커 캡처 본문의 화면 취득 줄 = 1곳' ([regex]::Matches($captureSource, [regex]::Escape($screenCopyLine)).Count) 1
      Invoke-Expression ($captureSource.Replace($screenCopyLine, 'Copy-ReplayRegion -Graphics $sourceGraphics -Left $cropLeft -Top $cropTop -Width $cropWidth -Height $cropHeight'))
      foreach ($replayFunctionName in @('Invoke-OcrOnBitmap', 'Await-WinRt', 'Get-GameOcrText')) { Invoke-Expression (Get-WorkerFunctionText $replayFunctionName) }
      Invoke-Expression ((Get-WorkerFunctionText 'Get-GameRegionOcrText') -replace '^function Get-GameRegionOcrText', 'function Get-RealGameRegionOcrText')
      $script:replayReads = New-Object System.Collections.Generic.List[string]
      Set-MockFunction -Name 'Get-GameRegionOcrText' -Body {
        $replayText = [string](Get-RealGameRegionOcrText @PSBoundParameters)
        $script:replayReads.Add(('{0}:{1}' -f $ReferenceY, $replayText))
        return $replayText
      }
      $ocrKoreanEngine = $replayEngine
      foreach ($replayCase in $replayCases) {
        $script:replayWindow = New-Object System.Drawing.Bitmap((Join-Path $imageRoot $replayCase.Path))
        $titleKind = ''; $plainKind = ''; $titleReads = @(); $plainReads = @(); $imageSize = ''
        try {
          $imageSize = '{0}x{1}' -f $script:replayWindow.Width, $script:replayWindow.Height
          Set-FakeWindow -Width $script:replayWindow.Width -Height $script:replayWindow.Height
          $script:replayReads.Clear()
          $script:screenCaptureFailing = $false; $script:unplayableArmSerial = $script:captureFailSerial
          $titleKind = [string](Get-UnplayableScreenKind -Game $fakeGame -IncludeTitle)
          $titleReads = @($script:replayReads)
          $script:replayReads.Clear()
          $script:screenCaptureFailing = $false; $script:unplayableArmSerial = $script:captureFailSerial
          $plainKind = [string](Get-UnplayableScreenKind -Game $fakeGame)
          $plainReads = @($script:replayReads)
        } finally { $script:replayWindow.Dispose(); $script:replayWindow = $null }
        $readInfo = @(@($titleReads) + @($plainReads) | ForEach-Object {
            $readSeparator = $_.IndexOf(':')
            $readText = $_.Substring($readSeparator + 1)
            '{0}:{1}자:{2}' -f $_.Substring(0, $readSeparator), $readText.Length, (Get-TextDigest $readText)
          })
        "  ($($replayCase.Id) 판독 - 영역 Y:글자 수:SHA1 앞 12자리 · $($readInfo -join ' · '))"
        Check-Equal ('§3 {0} {1} ({2}) → 타이틀 포함 · 대화 상자만' -f $replayCase.Id, $replayCase.Name, $imageSize) ('{0} · {1}' -f (Format-Kind $titleKind), (Format-Kind $plainKind)) `
          ('{0} · {1}' -f (Format-Kind $replayCase.Title), (Format-Kind $replayCase.Plain))
      }
    }
  }
  $script:bodyCompleted = $true
} finally {
  Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
  if (-not $script:bodyCompleted) {
    'FAIL 본문이 끝까지 돌지 않았습니다 (break · continue · exit 가 행 밖으로 샜거나 오류가 본문을 끊음 - 오류면 아래에 trap 줄이 이어짐)'
    $script:fails++
  }
}

exit $fails
