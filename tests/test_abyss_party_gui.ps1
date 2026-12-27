# 어비스 파티 GUI(⑥b) - 매칭 줄 3종 + 역할 줄 · 배치 · 이벤트 · 불러오기/저장 왕복 · 커스텀 불러오기 정규화 (2026-12-10 ⑥b 신설)
#
# 왜 필요한가: ⑥b 는 매칭 라디오 넷('우연한 만남' · '파티 찾기' · '파티(파티장)' · '파티(파티원)')을 셋('우연한 만남' · '파티 찾기' · '파티')과
#   역할 줄('파티장' · '파티원')로 나누고 config 에 dungeons.partyRole 을 더합니다(설계 R7 D3 · D5 · G1 ~ G8). 역할 Checked 는 줄을 숨겨도 남으므로
#   배치 식 · 불러오기 · 저장이 그 값을 매칭과 따로 다뤄야 합니다. 이 전까지 배치 · 불러오기 · 저장 본체를 실제 값으로 돌린 시험은 없었습니다
#   (Save-SettingsFromUi 는 정적 단언만 - test_abyss_custom_owner_generation, 커스텀 항목 불러오기 루프를 보는 행 0).
#
# 하니스(R7 열린 점 O1 - 2026-12-10 구현 명세에서 닫음):
#   ① 본체 셋(Load-SettingsToUi · Save-SettingsFromUi · $updateCategoryPanels 블록)은 통째로 돌리지 않습니다 - 본체가 읽는 컨트롤 · 명령이 수십 개라
#      모형이 본체만큼 커집니다. 바뀌는 자리만 주석 뺀 GUI 의 AST 에서 잘라(조각) 실제 WinForms 컨트롤(폼 없음 · 핸들 없음)과 모형 cfg 로 점소싱합니다.
#      점소싱(.)이어야 조각 안 대입이 같은 범위의 다음 조각 · 맺음 블록에 보입니다('&' 는 새 범위라 대입이 닿지 않음 - 규칙 3).
#   ② 조각마다 준비 행(P-…)이 '조각이 읽는 바깥 이름 ⊆ 하니스가 주는 이름 · 부르는 명령 ⊆ 허용' 을 봅니다. 조각이 하니스 밖의 이름을 읽게 바뀌면
#      행이 엉뚱한 값으로 도는 대신 준비 FAIL 한 줄로 멈추고, 그 조각을 쓰는 묶음은 행 대신 '<묶음>-준비' FAIL 한 줄만 남깁니다.
#   ③ 같은 부모 안 라디오의 자동 배타(핸들 없이 동기)를 실물 그대로 써서 '숨은 파티원 Checked' 를 재현합니다(test_repeat_mode_restore 꼴).
#   ④ 배치 행은 R → L → H 를 반대 초기값 두 벌로 따로 돌려 같은 글일 때만 받습니다 - 상태마다 다시 쓰지 않는 자리(생성 값이 우연히 맞는 꼴)를 잡음
#      (흔드는 자리는 Set-LayoutPrestate 의 줄 보임 · Top · 그룹 높이 · 반복 그룹 보임뿐 - 줄 안 자식 자리 · 패널 가로는 흔들지 않음).
# 배치 수치는 설계 D5 표 값을 박습니다 - 소스 조각을 실행한 결과를 설계 표와 견주는 행이라 소스에서 캡처하면 자기 자신과 견주게 됩니다.
#   실기 2 에서 D5 수치가 바뀌면 D5 표와 아래 TEXT_ 상수를 함께 고칩니다.
# 고치기 전(HEAD 80b42b0)에는 준비 FAIL 7 · 묶음 준비 FAIL 5 · G7-1 ~ 3 · E0 ~ 3 · X1 · X2 로 끝납니다(시험이 죽지 않음).
# 코드와 진리표는 같은 모델이라 함께 틀릴 수 있습니다 - 실제 화면(줄 열 자리 · 크기 · 글자 잘림)은 실기 2 가 봅니다(규칙 9).
#   시험은 소스 값끼리의 겹침 · 넘침만 셉니다 - 줄끼리 세로와 그룹 높이(L9) · 줄 안 자식끼리 가로 · 패널 밖 · 그룹 가로 밖(생성 직후 C8 · C9, 배치 뒤 L10).
#   그룹 폭은 하니스 상수(New-PartyGuiControls)라 GUI 의 그룹 크기 대입과 C10 이 잇습니다(2026-12-11 구현 리뷰 ③ P2 - 패널이 그룹 오른쪽 끝을 넘어 놓여
#   패널 기준 자식 오른쪽 500 ~ 524(그룹 기준 515 ~ 539)가 그룹에 잘리는 띠를 '넘침 0' 으로 지나가던 틈).
using namespace System.Management.Automation.Language

$fails = 0
# 행 밖으로 샌 오류는 FAIL 로 셉니다(test_abyss_death_exit 꼴). 조각은 [scriptblock]::Create, 실물 함수는 Invoke-Expression 으로 올려 그 안의 줄 번호가
# 이 파일 줄이 아니므로 ScriptStackTrace 첫 줄과 이 파일 쪽 첫 줄을 함께 찍습니다. 본문을 끝내는 exit · 빠져나간 break · continue 는 trap 이 못 보므로
# 본문 완주 표지(아래)와 P-Z(조각 · 실물 함수 안 exit · 빠져나가는 break · continue 0건 - 모든 묶음 게이트)가 받습니다
trap {
  $trapError = $_
  $trapWhere = "줄 $($trapError.InvocationInfo.ScriptLineNumber)"
  try {
    $trapFrames = @(([string]$trapError.ScriptStackTrace) -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if ($trapFrames.Count -gt 0) {
      $trapWhere = $trapFrames[0]
      $trapTestFileName = [System.IO.Path]::GetFileName([string]$PSCommandPath)
      $trapTestFrames = @($trapFrames | Where-Object { $trapTestFileName -and $_.Contains($trapTestFileName) })
      if (($trapTestFrames.Count -gt 0) -and ($trapTestFrames[0] -ne $trapFrames[0])) { $trapWhere = '{0} ← {1}' -f $trapFrames[0], $trapTestFrames[0] }
    }
  } catch { }
  "FAIL 행 밖으로 오류가 샜습니다 ($trapWhere): $($trapError.Exception.Message)"
  $script:fails++
  continue
}
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$projectRoot = Split-Path -Parent $PSScriptRoot
$guiPath = Join-Path $projectRoot 'mabinogi_gui.ps1'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# ── 이름 · 기대 글 · 실물 함수 계약 ─────────────────────────────────────────────
# 이름은 R7 G1 · G2 그대로. 하니스가 컨트롤로 만들어 주는 이름 = 배치 조각(R · L · H)이 읽어도 되는 이름
$script:partyRadioNames = @('rbAbyssChance', 'rbAbyssFindParty', 'rbAbyssParty', 'rbAbyssRoleLeader', 'rbAbyssRoleMember')
$script:partyPanelNames = @('pnlAbyssMatching', 'pnlAbyssPartyRole')
$script:rowPanelNames = @('pnlMode', 'pnlDifficulty', 'pnlDungeon')
$script:layoutPanelNames = @('pnlMode', 'pnlDifficulty', 'pnlAbyssMatching', 'pnlAbyssPartyRole', 'pnlDungeon')
$script:harnessControlNames = @('grpContentDetail', 'grpRepeat', 'rbModeSolo', 'rbModeParty') + $script:layoutPanelNames + $script:partyRadioNames
$script:layoutNames = @('isEtc', 'isLife', 'isDungeon', 'isDeep', 'isAbyss', 'isAbyssCustom') + $script:harnessControlNames
$script:automaticVariableNames = @('true', 'false', 'null', '_', 'PSItem', 'this', 'args', 'input', 'PSBoundParameters',
  'MyInvocation', 'Matches', 'PSCmdlet', 'LASTEXITCODE')
# D5 표의 네 상태 + 단일 줄 모두 숨김. 방식 · 난이도 · 던전 줄은 배치 함수가 자리를 정하지 않아 보임/숨김만(자리 겹침은 L9 가 실제 자리로 봄)
# 2026-12-23 시즌3: 던전이 여섯 곳이 되어 라디오 한 줄 대신 펼침 목록이 되고 난이도와 한 줄에 나란히 놓였습니다(사용자가 시안에서 고름) - 던전 줄이 없어진 만큼 그룹 높이가 32 낮아졌습니다
$TEXT_SOLO = '방식 보임 · 난이도 보임 · 매칭 숨김 · 역할 숨김 · 던전 보임 · 높이 90 · 반복 보임'
$TEXT_OPEN = '방식 보임 · 난이도 보임 · 매칭 84 · 역할 숨김 · 던전 보임 · 높이 118 · 반복 보임'
$TEXT_LEADER = '방식 보임 · 난이도 보임 · 매칭 84 · 역할 110 · 던전 보임 · 높이 144 · 반복 보임'
$TEXT_MEMBER = '방식 보임 · 난이도 숨김 · 매칭 52 · 역할 78 · 던전 숨김 · 높이 116 · 반복 보임'
$TEXT_ALL_HIDDEN = '방식 숨김 · 난이도 숨김 · 매칭 숨김 · 역할 숨김 · 던전 숨김 · 반복 보임'
# 줄 안 자식(Get-LineChildFitText): 매칭 줄 = 라벨 + 라디오 셋 · 역할 줄 = 라벨 + 라디오 둘 - 생성 직후(C8 · C9)와 배치 뒤(L10)가 같은 글
$TEXT_MATCHING_CHILDREN = '자식 4 · 겹침 0 · 넘침 0 · 그룹 가로 밖 0'
$TEXT_ROLE_CHILDREN = '자식 3 · 겹침 0 · 넘침 0 · 그룹 가로 밖 0'
# 실물로 올리는 GUI 함수와 그 함수가 읽어도 되는 바깥 이름 · 부르는 명령(P-FN). Resolve · ConvertTo 는 순수 함수
# (⑦ 두 사본 본문 동일 - 워커 사본은 GUI 이름을 읽을 수 없음)
$functionContracts = [ordered]@{
  'Resolve-AbyssPartyConfig'           = @{ Inputs = @(); Commands = @() }
  'ConvertTo-AbyssCustomMatchingValue' = @{ Inputs = @(); Commands = @() }
  'Set-AbyssListRowTexts'              = @{ Inputs = @(); Commands = @() }
  'Add-AbyssCustomListRow'             = @{ Inputs = @('lvAcrList'); Commands = @('New-Object', 'Set-AbyssListRowTexts') }
  'Update-AbyssCustomListNumbers'      = @{ Inputs = @('lvAcrList', 'script:crLoading'); Commands = @() }
  'Get-AbyssCustomItemsFromList'       = @{ Inputs = @('lvAcrList', 'script:customViewShuffled'); Commands = @('Sort-Object') }
  'Get-AbyssListLock'                  = @{ Inputs = @(); Commands = @() }
  'Set-AbyssCustomRepeatOnConfig'      = @{ Inputs = @('chkAcrRandom', 'rbAcrCount', 'numAcrLaps'); Commands = @('Get-AbyssCustomItemsFromList', 'Add-Member') }
  # 시즌3(2026-12-23) - 불러올 때 지금 고를 수 있는 난이도로 바꾸는 두 순수 함수. 던전 표는 아래에서 소스 대입 그대로 올립니다
  'Get-AbyssDifficultyOptions'         = @{ Inputs = @('script:abyssDungeonTable'); Commands = @() }
  'Resolve-AbyssDifficulty'            = @{ Inputs = @('script:abyssDungeonTable'); Commands = @('Get-AbyssDifficultyOptions', 'ForEach-Object') }
}
Invoke-Expression (Get-SourceAssignmentText -Path $guiPath -Name '$script:abyssDungeonTable')
$script:prepState = @{}
$script:harnessEventCalls = 0
$script:harnessInputLockCalls = 0
$script:harnessLoadLogs = @()
# GUI 조각 · 실물 함수가 $script: 로 읽고 쓰는 이름 - 점소싱한 조각과 Invoke-Expression 으로 올린 함수의 '스크립트 범위' 는 이 시험 파일의 범위입니다.
# 반대로 $cfg · 컨트롤 이름은 스크립트 범위 · 하니스 함수 지역에 두지 않습니다(동적 범위라 조각이 못 받은 이름을 부모에서 읽어 준비 검사를 비켜감)
$script:crLoading = $false
$script:customViewShuffled = $false
$script:contentDetailEnabledSnapshot = $null

# ── 공용 도우미 ─────────────────────────────────────────────────────────────
function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -ceq "$Expect") { "OK   {0}: {1}" -f $Name, $Actual }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $Actual, $Expect; $script:fails++ }
}

function Invoke-Row {
  # 행 하나: 동작 블록이 낸 글(여럿이면 ' ¦ ' 로 이음)을 기대와 견줌. 예외는 '예외: …' 글로 바꿔 그 행의 FAIL 로 보이고 다음 행은 그대로 돎
  param([string]$Name, [string]$Expect, [scriptblock]$Action)
  $rowActual = ''
  try { $rowActual = (@(. $Action) | ForEach-Object { [string]$_ }) -join ' ¦ ' }
  catch { $rowActual = '예외: ' + $_.Exception.Message }
  Assert-Case $Name $rowActual $Expect
}

function Get-StatementExpression {
  # 문장이 식 하나뿐인 파이프라인이면 그 식(멤버 호출 등), 아니면 $null
  param($StatementAst)
  if (($StatementAst -is [PipelineAst]) -and ($StatementAst.PipelineElements.Count -eq 1) -and
      ($StatementAst.PipelineElements[0] -is [CommandExpressionAst])) {
    return $StatementAst.PipelineElements[0].Expression
  }
  return $null
}

function Get-RootVariableName {
  # 식의 뿌리 변수 이름('$a.B.C' · '[int]$a' · '$a[0].B' → 'a', 변수가 아니면 '')
  param($ExpressionAst)
  $cursorAst = $ExpressionAst
  while (($cursorAst -is [ConvertExpressionAst]) -or ($cursorAst -is [MemberExpressionAst]) -or ($cursorAst -is [IndexExpressionAst])) {
    if ($cursorAst -is [ConvertExpressionAst]) { $cursorAst = $cursorAst.Child }
    elseif ($cursorAst -is [MemberExpressionAst]) { $cursorAst = $cursorAst.Expression }
    else { $cursorAst = $cursorAst.Target }
  }
  if ($cursorAst -is [VariableExpressionAst]) { return [string]$cursorAst.VariablePath.UserPath }
  return ''
}

function Get-AssignmentTargetText {
  # 대입 왼쪽 글: '$a = …' → 'a' · '$a.B = …' → 'a.B' · 그 밖 ''
  param($AssignmentAst)
  $leftAst = $AssignmentAst.Left
  while ($leftAst -is [ConvertExpressionAst]) { $leftAst = $leftAst.Child }
  if ($leftAst -is [VariableExpressionAst]) { return [string]$leftAst.VariablePath.UserPath }
  if (($leftAst -is [MemberExpressionAst]) -and ($leftAst.Expression -is [VariableExpressionAst])) {
    return ('{0}.{1}' -f $leftAst.Expression.VariablePath.UserPath, $leftAst.Member.Extent.Text)
  }
  return ''
}

function Get-ControlsAddInfo {
  # '$owner.Controls.Add($x)' · '$owner.Controls.AddRange(@($a, $b))' 이면 @{ Owner; Names }, 아니면 $null
  param($StatementAst)
  $expressionAst = Get-StatementExpression $StatementAst
  if (-not ($expressionAst -is [InvokeMemberExpressionAst])) { return $null }
  if (@('Add', 'AddRange') -notcontains [string]$expressionAst.Member.Extent.Text) { return $null }
  $collectionAst = $expressionAst.Expression
  if (-not (($collectionAst -is [MemberExpressionAst]) -and ([string]$collectionAst.Member.Extent.Text -eq 'Controls'))) { return $null }
  $childNames = @()
  if ($expressionAst.Arguments) {
    foreach ($argumentAst in $expressionAst.Arguments) {
      foreach ($variableAst in @($argumentAst.FindAll({ param($node) $node -is [VariableExpressionAst] }, $true))) {
        $childNames += [string]$variableAst.VariablePath.UserPath
      }
    }
  }
  return @{ Owner = (Get-RootVariableName $collectionAst.Expression); Names = $childNames }
}

function Get-SliceInfo {
  # 조각(문장 묶음 · 함수 정의)의 바깥 입력 · 대입한 이름 · 부르는 명령.
  # 입력 = 읽은 변수 - 조각 안에서 대입한 이름(형 변환 벗김) - foreach 변수 - 매개변수 - 자동 변수. 이름은 VariablePath.UserPath('script:x' 는 그대로).
  # 한계(알고 둠): 같은 이름을 대입 전에 읽어도 입력으로 세지 않음 · '$x++' 는 읽기로만 셈
  param([object[]]$Roots)
  $assignedNames = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
  $writeOffsets = New-Object 'System.Collections.Generic.HashSet[int]'
  $inputNames = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
  $commandNames = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
  foreach ($rootAst in $Roots) {
    foreach ($nodeAst in @($rootAst.FindAll({ param($node) ($node -is [AssignmentStatementAst]) -or ($node -is [ForEachStatementAst]) -or ($node -is [ParameterAst]) }, $true))) {
      $writtenAst = $null
      if ($nodeAst -is [AssignmentStatementAst]) {
        $writtenAst = $nodeAst.Left
        while ($writtenAst -is [ConvertExpressionAst]) { $writtenAst = $writtenAst.Child }
      } elseif ($nodeAst -is [ForEachStatementAst]) { $writtenAst = $nodeAst.Variable }
      else { $writtenAst = $nodeAst.Name }
      if ($writtenAst -is [VariableExpressionAst]) {
        [void]$assignedNames.Add([string]$writtenAst.VariablePath.UserPath)
        [void]$writeOffsets.Add($writtenAst.Extent.StartOffset)
      }
    }
  }
  foreach ($rootAst in $Roots) {
    foreach ($nodeAst in @($rootAst.FindAll({ param($node) ($node -is [VariableExpressionAst]) -or ($node -is [CommandAst]) }, $true))) {
      if ($nodeAst -is [CommandAst]) {
        $commandName = $nodeAst.GetCommandName()
        [void]$commandNames.Add($(if ($commandName) { [string]$commandName } else { '(이름 없는 명령)' }))
        continue
      }
      if ($writeOffsets.Contains($nodeAst.Extent.StartOffset)) { continue }
      $variableName = [string]$nodeAst.VariablePath.UserPath
      if ($assignedNames.Contains($variableName) -or ($script:automaticVariableNames -contains $variableName)) { continue }
      [void]$inputNames.Add($variableName)
    }
  }
  return @{ Inputs = @($inputNames | Sort-Object); Assigned = @($assignedNames | Sort-Object); Commands = @($commandNames | Sort-Object) }
}

function Test-SlicePrep {
  # 조각 준비 행 하나: 문장 수 · 바깥 입력 ⊆ 허용 · 명령 ⊆ 허용 + 조각마다 더한 문제. 결과(준비됨 여부)를 $script:prepState 에 남김.
  # -InfoRoots 를 주면 입력 · 명령은 그 부분만 봄(H - 실행되는 뒤 절만)
  param([string]$Key, [object[]]$Statements, [int]$ExpectedCount = -1, [string[]]$AllowedInputs = @(),
    [string[]]$AllowedCommands = @(), [string[]]$ExtraProblems = @(), [object[]]$InfoRoots = $null)
  $problems = @()
  $statementList = @($Statements | Where-Object { $null -ne $_ })
  if ($statementList.Count -eq 0) { $problems += '조각 없음' }
  elseif (($ExpectedCount -ge 0) -and ($statementList.Count -ne $ExpectedCount)) { $problems += ('문장 {0}(기대 {1})' -f $statementList.Count, $ExpectedCount) }
  if ($statementList.Count -gt 0) {
    $infoRootList = $(if ($null -ne $InfoRoots) { @($InfoRoots) } else { $statementList })
    $sliceInfo = Get-SliceInfo -Roots $infoRootList
    $extraInputs = @($sliceInfo.Inputs | Where-Object { $AllowedInputs -notcontains $_ })
    if ($extraInputs.Count -gt 0) { $problems += ('바깥 입력 ' + ($extraInputs -join ',')) }
    $extraCommands = @($sliceInfo.Commands | Where-Object { $AllowedCommands -notcontains $_ })
    if ($extraCommands.Count -gt 0) { $problems += ('명령 ' + ($extraCommands -join ',')) }
  }
  $problems += @($ExtraProblems | Where-Object { $_ })
  $script:prepState[$Key] = ($problems.Count -eq 0)
  Assert-Case ('P-' + $Key) $(if ($problems.Count -eq 0) { '준비됨' } else { $problems -join ' · ' }) '준비됨'
}

function Get-BundleBlocker {
  # 묶음 게이트: 요구한 준비 행 가운데 준비되지 않은 것의 이름(모두 준비됐으면 빈 글 - 출력과 반환을 섞지 않음)
  param([string[]]$Keys)
  return ((@($Keys | Where-Object { -not $script:prepState[$_] })) -join ',')
}

function Test-InsideAny {
  # 위치(StartOffset)가 문장 묶음 가운데 하나의 범위 안인가(끝 포함)
  param([int]$Offset, [object[]]$Asts)
  foreach ($rangeAst in @($Asts | Where-Object { $null -ne $_ })) {
    if (($Offset -ge $rangeAst.Extent.StartOffset) -and ($Offset -le $rangeAst.Extent.EndOffset)) { return $true }
  }
  return $false
}

function Test-IfConditionReads {
  # if 의 절 조건 가운데 하나라도 이름 목록의 변수를 읽는가
  param($IfAst, [string[]]$Names)
  foreach ($clause in $IfAst.Clauses) {
    foreach ($variableAst in @($clause.Item1.FindAll({ param($node) $node -is [VariableExpressionAst] }, $true))) {
      if ($Names -contains [string]$variableAst.VariablePath.UserPath) { return $true }
    }
  }
  return $false
}

function Test-ControlRule {
  # C 규칙: 대입의 뿌리 변수가 C 이름 집합에 있거나, Controls.Add · AddRange 의 주인이 C 이름이거나 인자에 두 파티 패널이 있는 문장
  param($StatementAst)
  if ($StatementAst -is [AssignmentStatementAst]) { return $script:controlNameSet.Contains((Get-RootVariableName $StatementAst.Left)) }
  $addInfo = Get-ControlsAddInfo $StatementAst
  if ($null -eq $addInfo) { return $false }
  if ($script:controlNameSet.Contains([string]$addInfo.Owner)) { return $true }
  return (@($addInfo.Names | Where-Object { $script:partyPanelNames -contains $_ }).Count -gt 0)
}

function Get-EscapingJumpCount {
  # 뿌리(조각 문장 · 함수) 밖으로 빠져나가는 break · continue 수 - 뿌리 범위 안에 감싸는 반복문 · switch(LabeledStatementAst) · trap 이 없으면 셈.
  # 이름표가 있으면 같은 이름표여야 하고 상수가 아니면 빠져나가는 것으로 셈(test_unplayable_screen_stop:338 꼴 - 경계만 뿌리 범위로 바꿈)
  param($RootAst)
  $escapingCount = 0
  foreach ($jumpAst in @($RootAst.FindAll({ param($node) ($node -is [BreakStatementAst]) -or ($node -is [ContinueStatementAst]) }, $true))) {
    $jumpLabel = $null
    if ($jumpAst.Label) {
      if (-not ($jumpAst.Label -is [StringConstantExpressionAst])) { $escapingCount++; continue }
      $jumpLabel = [string]$jumpAst.Label.Value
    }
    $jumpEnclosed = $false
    $cursorAst = $jumpAst.Parent
    while (($null -ne $cursorAst) -and ($cursorAst.Extent.StartOffset -ge $RootAst.Extent.StartOffset) -and
        ($cursorAst.Extent.EndOffset -le $RootAst.Extent.EndOffset)) {
      if ($cursorAst -is [TrapStatementAst]) { $jumpEnclosed = $true; break }
      if (($cursorAst -is [LabeledStatementAst]) -and ((-not $jumpLabel) -or ([string]$cursorAst.Label -eq $jumpLabel))) { $jumpEnclosed = $true; break }
      if (($cursorAst -is [FunctionDefinitionAst]) -and ($cursorAst.Extent.StartOffset -ne $RootAst.Extent.StartOffset)) { break }
      $cursorAst = $cursorAst.Parent
    }
    if (-not $jumpEnclosed) { $escapingCount++ }
  }
  return $escapingCount
}

function New-SliceBlock {
  # 조각 문장들의 글을 이어 실행 블록 하나로(조각이 없으면 $null - 그 묶음은 준비 게이트가 막음)
  param([object[]]$Statements)
  $statementList = @($Statements | Where-Object { $null -ne $_ })
  if ($statementList.Count -eq 0) { return $null }
  return [scriptblock]::Create((@($statementList | ForEach-Object { $_.Extent.Text }) -join "`r`n"))
}

function Get-FunctionAst {
  # 이름이 정확히 한 번 정의된 GUI 함수(없거나 둘 이상이면 $null - @($null).Count 는 1 이라 ContainsKey 로 먼저 거름)
  param([string]$Name)
  if (-not $script:allFunctionAsts.ContainsKey($Name)) { return $null }
  if ($script:allFunctionAsts[$Name].Count -ne 1) { return $null }
  return $script:allFunctionAsts[$Name][0]
}

# ── 하니스 ──────────────────────────────────────────────────────────────────
function Invoke-HarnessSlices {
  # 조각 실행: 받은 이름을 이 함수의 지역 변수로 두고 조각을 차례로 점소싱 - 조각 안 대입이 다음 조각 · 맺음 블록에 보임.
  # 이 함수의 지역 이름은 매개변수 셋과 __harness 접두뿐(조각 변수와 겹치지 않게). 조각 출력은 버리고 맺음 블록의 출력만 돌려줌
  param([hashtable]$HarnessVariables, [scriptblock[]]$HarnessBlocks, [scriptblock]$HarnessAfter = $null)
  foreach ($__harnessName in @($HarnessVariables.Keys)) { Set-Variable -Name $__harnessName -Value $HarnessVariables[$__harnessName] -Scope 0 }
  foreach ($__harnessBlock in $HarnessBlocks) { $null = . $__harnessBlock }
  if ($null -ne $HarnessAfter) { . $HarnessAfter }
}

function New-PartyGuiControls {
  # 실제 WinForms 컨트롤 묶음: 부모 없는 그룹 둘 + ROW · C 조각을 이 함수 범위에 점소싱해 만든 패널 · 라디오 + 방식 라디오 둘(하니스가 만듦 - ⑥b 무관).
  # 그룹을 폼에 넣지 않는 이유: Form 은 Show 전 Visible 이 거짓이라 자식 Visible 게터가 늘 거짓(P0 이 부모 없는 그룹의 게터를 확인)
  $grpContentDetail = New-Object System.Windows.Forms.GroupBox
  $grpContentDetail.Size = New-Object System.Drawing.Size(514, 122)
  $grpRepeat = New-Object System.Windows.Forms.GroupBox
  $null = . $script:rowBlock
  $null = . $script:controlBlock
  $rbModeSolo = New-Object System.Windows.Forms.RadioButton
  $rbModeSolo.Text = '혼자하기'
  $rbModeSolo.Checked = $true
  $rbModeParty = New-Object System.Windows.Forms.RadioButton
  $rbModeParty.Text = '함께하기'
  $pnlMode.Controls.Add($rbModeSolo)
  $pnlMode.Controls.Add($rbModeParty)
  $controls = @{}
  foreach ($controlName in $script:harnessControlNames) { $controls[$controlName] = Get-Variable -Name $controlName -ValueOnly -Scope 0 }
  return $controls
}

function Remove-PartyGuiControls {
  # 그룹 둘을 해제(자식 패널 · 라디오도 함께 해제됨)
  param([hashtable]$Controls)
  if ($null -eq $Controls) { return }
  foreach ($groupName in @('grpContentDetail', 'grpRepeat')) { if ($null -ne $Controls[$groupName]) { $Controls[$groupName].Dispose() } }
}

function Set-PartyState {
  # 모형 상태: 방식 · 매칭 · 역할 라디오를 실제 Checked 로(같은 부모 안 자동 배타는 WinForms 가 처리 - 역할은 매칭과 다른 부모라 서로 끄지 않음)
  param([hashtable]$Controls, [ValidateSet('solo', 'party')][string]$Mode, [ValidateSet('chance', 'find', 'party')][string]$Matching,
    [ValidateSet('leader', 'member')][string]$Role)
  $Controls[$(if ($Mode -eq 'party') { 'rbModeParty' } else { 'rbModeSolo' })].Checked = $true
  $Controls[@{ chance = 'rbAbyssChance'; find = 'rbAbyssFindParty'; party = 'rbAbyssParty' }[$Matching]].Checked = $true
  $Controls[$(if ($Role -eq 'member') { 'rbAbyssRoleMember' } else { 'rbAbyssRoleLeader' })].Checked = $true
}

function Get-PartyRadioText {
  # 라디오 상태 글 '매칭/역할' - 매칭 우연 · 찾기 · 파티, 역할 파티장 · 파티원(아무것도 아니면 '없음', 둘 이상이면 '+' 로 이음)
  param([hashtable]$Controls)
  $matchingLabels = @()
  if ($Controls['rbAbyssChance'].Checked) { $matchingLabels += '우연' }
  if ($Controls['rbAbyssFindParty'].Checked) { $matchingLabels += '찾기' }
  if ($Controls['rbAbyssParty'].Checked) { $matchingLabels += '파티' }
  $roleLabels = @()
  if ($Controls['rbAbyssRoleLeader'].Checked) { $roleLabels += '파티장' }
  if ($Controls['rbAbyssRoleMember'].Checked) { $roleLabels += '파티원' }
  $matchingText = $(if ($matchingLabels.Count -eq 0) { '없음' } else { $matchingLabels -join '+' })
  $roleText = $(if ($roleLabels.Count -eq 0) { '없음' } else { $roleLabels -join '+' })
  return ('{0}/{1}' -f $matchingText, $roleText)
}

function Format-RowPosition {
  # 줄 하나: 숨었으면 '숨김', 보이면 Top(-VisibilityOnly 면 '보임'). Visible 게터 = 자기 ∧ 부모 사슬
  param($Panel, [switch]$VisibilityOnly)
  if (-not $Panel.Visible) { return '숨김' }
  if ($VisibilityOnly) { return '보임' }
  return [string]$Panel.Top
}

function Get-LayoutText {
  # D5 표의 칸: 방식 · 난이도 · 던전 보임/숨김 · 매칭 · 역할 Top · 그룹 높이 · 반복 그룹
  param([hashtable]$Controls, [switch]$NoHeight)
  $parts = @(
    ('방식 ' + (Format-RowPosition $Controls['pnlMode'] -VisibilityOnly)),
    ('난이도 ' + (Format-RowPosition $Controls['pnlDifficulty'] -VisibilityOnly)),
    ('매칭 ' + (Format-RowPosition $Controls['pnlAbyssMatching'])),
    ('역할 ' + (Format-RowPosition $Controls['pnlAbyssPartyRole'])),
    ('던전 ' + (Format-RowPosition $Controls['pnlDungeon'] -VisibilityOnly)))
  if (-not $NoHeight) { $parts += ('높이 ' + $Controls['grpContentDetail'].Height) }
  $parts += ('반복 ' + $(if ($Controls['grpRepeat'].Visible) { '보임' } else { '숨김' }))
  return ($parts -join ' · ')
}

function Get-LayoutFitText {
  # 보이는 줄 가운데 서로 겹치는 쌍의 수(맞닿음은 겹침 아님) · 가장 아래 줄 아래끝 ≥ 그룹 높이(넘침)를 셈. 난이도와 던전은 한 줄에 나란히 있어(2026-12-23) 세로 차례가 아니라 실제 네모가 겹치는지로 봅니다
  param([hashtable]$Controls)
  $visibleRows = @($script:layoutPanelNames | ForEach-Object { $Controls[$_] } | Where-Object { $_.Visible })
  $overlapCount = 0
  for ($firstIndex = 0; $firstIndex -lt $visibleRows.Count; $firstIndex++) {
    for ($secondIndex = $firstIndex + 1; $secondIndex -lt $visibleRows.Count; $secondIndex++) {
      if ($visibleRows[$firstIndex].Bounds.IntersectsWith($visibleRows[$secondIndex].Bounds)) { $overlapCount++ }
    }
  }
  $lowestBottom = $(if ($visibleRows.Count -gt 0) { [int](@($visibleRows | ForEach-Object { $_.Bottom } | Measure-Object -Maximum)[0].Maximum) } else { 0 })
  $overflowCount = $(if (($visibleRows.Count -gt 0) -and ($lowestBottom -ge $Controls['grpContentDetail'].Height)) { 1 } else { 0 })
  return ('겹침 {0} · 넘침 {1}' -f $overlapCount, $overflowCount)
}

function Get-LineChildFitText {
  # 줄 패널 하나의 자식(라벨 · 라디오) Bounds(C8 · C9 · L10): 가로 구간 [Left, Right) 가 겹치는 자식 쌍 수 · 패널 밖(가로 0 ~ Width · 세로 0 ~ Height)으로
  # 나간 자식 수 · 부모 그룹의 가로 0 ~ ClientSize.Width(그룹 기준 = 패널 Left + 자식 Left · Right) 밖으로 나간 자식 수. 한 줄이라 가로 구간만 견줌(맞닿음은
  # 겹침 아님 · 테두리 없는 패널이라 Right = Width 까지 안). 자식 수를 함께 찍어 자식이 비어 '겹침 0 · 넘침 0' 이 저절로 맞는 꼴을 막음.
  # 그룹은 가로만 봅니다 - 세로는 줄 Top 이 배치마다 바뀌어 생성 직후에는 정해지지 않고, 배치 뒤 줄과 그룹 높이는 L9 가 봄. 패널(폭 524)이 그룹(폭 514)의
  # 오른쪽 끝을 넘어 놓여 패널 안이라도 그룹에 잘리는 띠가 있어 따로 셉니다(2026-12-11 구현 리뷰 ③ P2 - 파티원 x 420 이면 그룹 기준 오른쪽 520 인데 '넘침 0').
  # 2026-12-11 GUI 에 AutoSize · AutoScaleMode 0건 · 테마(Apply-HoneyTheme)는 라벨 · 라디오 · 패널의 색만 바꿈 - 그래서 이 Bounds 는 소스 값 그대로이고,
  # 실제 화면 수치 · 글자 잘림은 실기 2
  param($Panel)
  $lineChildren = @($Panel.Controls)
  $overlapCount = 0
  for ($firstIndex = 0; $firstIndex -lt $lineChildren.Count; $firstIndex++) {
    for ($secondIndex = $firstIndex + 1; $secondIndex -lt $lineChildren.Count; $secondIndex++) {
      if (($lineChildren[$firstIndex].Left -lt $lineChildren[$secondIndex].Right) -and ($lineChildren[$secondIndex].Left -lt $lineChildren[$firstIndex].Right)) { $overlapCount++ }
    }
  }
  $outsideCount = @($lineChildren | Where-Object { ($_.Left -lt 0) -or ($_.Right -gt $Panel.Width) -or ($_.Top -lt 0) -or ($_.Bottom -gt $Panel.Height) }).Count
  $groupText = '그룹 없음'
  if ($null -ne $Panel.Parent) {
    $groupWidth = $Panel.Parent.ClientSize.Width
    $groupOutsideCount = @($lineChildren | Where-Object { (($Panel.Left + $_.Left) -lt 0) -or (($Panel.Left + $_.Right) -gt $groupWidth) }).Count
    $groupText = '그룹 가로 밖 {0}' -f $groupOutsideCount
  }
  return ('자식 {0} · 겹침 {1} · 넘침 {2} · {3}' -f $lineChildren.Count, $overlapCount, $outsideCount, $groupText)
}

function Set-LayoutPrestate {
  # 배치 전 초기값: R · L · H 가 상태마다 반드시 다시 써야 하는 자리(다섯 줄 Visible · 매칭 · 역할 Top · 그룹 높이 · 반복 그룹 Visible)만 흔듦
  param([hashtable]$Controls, [hashtable]$Prestate)
  foreach ($panelName in $script:layoutPanelNames) { $Controls[$panelName].Visible = $Prestate.Visible }
  foreach ($panelName in @('pnlAbyssMatching', 'pnlAbyssPartyRole')) { $Controls[$panelName].Top = $Prestate.Top }
  $Controls['grpContentDetail'].Height = $Prestate.Height
  $Controls['grpRepeat'].Visible = $Prestate.Repeat
}

function Get-LayoutVariables {
  # 배치 조각이 읽는 이름: 카테고리 여섯(어비스 단일이면 높이 if 의 앞 다섯 절이 모두 거짓) + 하니스 컨트롤 전부
  param([hashtable]$Controls, [bool]$AbyssOn, [bool]$AbyssCustomOn, [bool]$HuntingOn = $false)
  $layoutVariables = @{
    isEtc = $false; isLife = $false; isDungeon = ((-not $AbyssOn) -and (-not $HuntingOn)); isDeep = $false
    isAbyss = $AbyssOn; isAbyssCustom = ($AbyssOn -and $AbyssCustomOn)
  }
  foreach ($controlName in $script:harnessControlNames) { $layoutVariables[$controlName] = $Controls[$controlName] }
  return $layoutVariables
}

function Invoke-LayoutCase {
  # 배치 행 하나: 실제 컨트롤로 상태를 만든 뒤 R → L → H(커스텀 · 어비스 아님은 R → L)를 반대 초기값 두 벌로 따로 돌려 같은 글일 때만 받음.
  #   -Read: layout = D5 칸 · fit = 줄끼리 겹침 · 넘침(L9) · hiddenRole = 숨은 파티원 Checked(H4) · childFit = 배치 뒤 두 파티 줄의 줄 안 자식(L10 - 숨은 줄은 '숨김')
  param([ValidateSet('solo', 'party')][string]$Mode, [ValidateSet('chance', 'find', 'party')][string]$Matching,
    [ValidateSet('leader', 'member')][string]$Role, [bool]$AbyssOn = $true, [bool]$AbyssCustomOn = $false, [bool]$HuntingOn = $false, [switch]$NoHeight,
    [ValidateSet('layout', 'fit', 'hiddenRole', 'childFit')][string]$Read = 'layout')
  $prestates = @(
    @{ Visible = $true; Top = -7; Height = 1; Repeat = $false },
    @{ Visible = $false; Top = 999; Height = 999; Repeat = $true })
  $texts = @()
  foreach ($prestate in $prestates) {
    $controls = New-PartyGuiControls
    try {
      Set-PartyState -Controls $controls -Mode $Mode -Matching $Matching -Role $Role
      Set-LayoutPrestate -Controls $controls -Prestate $prestate
      $layoutBlocks = @($script:repeatBlock, $script:layoutBlock)
      if (-not $NoHeight) { $layoutBlocks += $script:heightBlock }
      Invoke-HarnessSlices -HarnessVariables (Get-LayoutVariables -Controls $controls -AbyssOn $AbyssOn -AbyssCustomOn $AbyssCustomOn -HuntingOn $HuntingOn) -HarnessBlocks $layoutBlocks
      if ($Read -eq 'fit') { $texts += Get-LayoutFitText -Controls $controls }
      elseif ($Read -eq 'hiddenRole') { $texts += ('숨은 파티원 {0}' -f $controls['rbAbyssRoleMember'].Checked) }
      elseif ($Read -eq 'childFit') {
        $lineTexts = @(foreach ($partyLine in @(@{ Label = '매칭'; Panel = 'pnlAbyssMatching' }, @{ Label = '역할'; Panel = 'pnlAbyssPartyRole' })) {
            if ($controls[$partyLine.Panel].Visible) { '{0} [{1}]' -f $partyLine.Label, (Get-LineChildFitText -Panel $controls[$partyLine.Panel]) }
            else { '{0} 숨김' -f $partyLine.Label }
          })
        $texts += ($lineTexts -join ' · ')
      }
      else { $texts += Get-LayoutText -Controls $controls -NoHeight:$NoHeight }
    } finally { Remove-PartyGuiControls $controls }
  }
  if ($texts[0] -ceq $texts[1]) { return $texts[0] }
  return ('불안정: [{0}] / [{1}]' -f $texts[0], $texts[1])
}

function Invoke-EventCase {
  # 이벤트 행: E 조각(배선 문장)을 셈 스텁 처리기로 돌린 뒤 전환 하나를 실제 Checked 로 일으켜 처리기 호출 수를 셈(실제 배치 연쇄는 배치 행이 따로 봄)
  #   정확한 수를 돌려줍니다 - 라디오 전환은 꺼지는 · 켜지는 버튼이 모두 CheckedChanged 를 내므로 한 그룹에 배선이 둘이면 전환마다 2 가 되어
  #   배치가 두 번 돕니다(GUI 는 그룹마다 한 버튼만 배선 - 2026-12-11 구현 리뷰 ② P2: '1 이상' 은 중복 배선을 못 잡음)
  param([string]$FromRadio, [string]$ToRadio)
  $controls = New-PartyGuiControls
  try {
    $controls[$FromRadio].Checked = $true
    $eventVariables = @{ updateCategoryPanels = $script:eventCountStub }
    foreach ($radioName in $script:partyRadioNames) { $eventVariables[$radioName] = $controls[$radioName] }
    Invoke-HarnessSlices -HarnessVariables $eventVariables -HarnessBlocks @($script:eventBlock)
    $script:harnessEventCalls = 0
    $controls[$ToRadio].Checked = $true
    return [string]$script:harnessEventCalls
  } finally { Remove-PartyGuiControls $controls }
}

function New-CfgJson {
  # 시험 cfg 의 JSON - 행마다 ConvertFrom-Json 으로 새 사본(불러오기 · 저장이 서로의 사본을 건드리지 않게). 넘기지 않은 키는 없는 키
  param([string]$Matching, [string]$PartyRole, [string]$PartyState, [int]$Schema = 12, [switch]$NoDungeons)
  $cfgRoot = [ordered]@{ configSchemaVersion = $Schema }
  if (-not $NoDungeons) {
    $dungeonsNode = [ordered]@{ selected = '허상의 정박지'; mode = 'party'; difficulty = '어려움' }
    if ($PSBoundParameters.ContainsKey('Matching')) { $dungeonsNode['matching'] = $Matching }
    if ($PSBoundParameters.ContainsKey('PartyRole')) { $dungeonsNode['partyRole'] = $PartyRole }
    if ($PSBoundParameters.ContainsKey('PartyState')) { $dungeonsNode['partyState'] = $PartyState; $dungeonsNode['_partyState'] = '과도기 설명 키' }
    $dungeonsNode['profiles'] = [ordered]@{
      '허상의 정박지' = [ordered]@{ card = @(956, 157); stage = 'full'; match = '정박' }
      '광기의 동굴'   = [ordered]@{ card = @(956, 272); stage = 'full'; match = '광기' }
      '흩어진 물길'   = [ordered]@{ card = @(956, 387); stage = 'full'; match = '물길' }
    }
    $cfgRoot['dungeons'] = $dungeonsNode
  }
  return (ConvertTo-Json -InputObject $cfgRoot -Depth 6)
}

function Get-SavedDungeonsText {
  # 저장 결과 글 'matching/partyRole/partyState 유무'(-Detail 이면 selected · profiles 유무까지 - 던전별 카드 자리는 스키마 16 에서 없앴으니 새로 만들지 않아야 함). partyState 는 _partyState 까지 둘 다 없어야 '없음'
  param($Config, [switch]$Detail)
  if ($null -eq $Config.dungeons) { return 'dungeons 없음' }
  $savedNode = $Config.dungeons
  $roleText = $(if ($savedNode.PSObject.Properties['partyRole']) { [string]$savedNode.partyRole } else { 'partyRole 없음' })
  $stateText = $(if ($savedNode.PSObject.Properties['partyState'] -or $savedNode.PSObject.Properties['_partyState']) { 'partyState 남음' } else { 'partyState 없음' })
  $savedText = '{0}/{1}/{2}' -f [string]$savedNode.matching, $roleText, $stateText
  if ($Detail) { $savedText += (' · selected {0} · profiles {1}' -f [string]$savedNode.selected, $(if ($savedNode.PSObject.Properties['profiles']) { '있음' } else { '없음' })) }
  return $savedText
}

function New-SaveVariables {
  # SV 조각이 읽는 이름: cfg(JSON 의 새 사본) · Save 앞부분이 계산하는 세 값(행과 무관한 고정값) · 라디오 다섯
  param([string]$CfgJson, [hashtable]$Controls)
  $saveVariables = @{ cfg = ($CfgJson | ConvertFrom-Json); dungeonName = '허상의 정박지'; modeValue = 'party'; difficultyValue = '' }
  foreach ($radioName in $script:partyRadioNames) { $saveVariables[$radioName] = $Controls[$radioName] }
  return $saveVariables
}

function Invoke-RoundTripCase {
  # 왕복 행(M · N · RT-H): 기대의 반대로 둔 라디오에 LD 조각으로 cfg 를 불러와 라디오를 읽고, 같은 JSON 의 새 사본에 SV 조각으로 저장해 dungeons 를 읽음.
  # -ThrowingResolve: 던지는 Resolve 를 같은 범위에 먼저 정의해 catch 갈래만 봄(지역 함수가 스크립트 함수를 가림 - test_gui_theme T15 꼴)
  param([string]$CfgJson, [string]$PreMatching, [string]$PreRole, [switch]$ThrowingResolve)
  $controls = New-PartyGuiControls
  try {
    Set-PartyState -Controls $controls -Mode 'party' -Matching $PreMatching -Role $PreRole
    $loadVariables = @{ cfg = ($CfgJson | ConvertFrom-Json) }
    foreach ($radioName in $script:partyRadioNames) { $loadVariables[$radioName] = $controls[$radioName] }
    $loadBlocks = @($script:loadBlock)
    if ($ThrowingResolve) { $loadBlocks = @($script:throwingResolveBlock, $script:loadBlock) }
    Invoke-HarnessSlices -HarnessVariables $loadVariables -HarnessBlocks $loadBlocks
    $radioText = Get-PartyRadioText $controls
    if ($ThrowingResolve) { return ('라디오 ' + $radioText) }
    $savedText = Invoke-HarnessSlices -HarnessVariables (New-SaveVariables -CfgJson $CfgJson -Controls $controls) -HarnessBlocks @($script:saveBlock) `
      -HarnessAfter { Get-SavedDungeonsText $cfg }
    return ('라디오 {0} · 저장 {1}' -f $radioText, $savedText)
  } finally { Remove-PartyGuiControls $controls }
}

function Invoke-SaveCase {
  # 저장 두 갈래 행(SV2): 라디오만 정하고 SV 조각으로 저장
  param([string]$CfgJson, [string]$Matching, [string]$Role, [switch]$Detail)
  $controls = New-PartyGuiControls
  try {
    Set-PartyState -Controls $controls -Mode 'party' -Matching $Matching -Role $Role
    $afterBlock = $(if ($Detail) { { Get-SavedDungeonsText $cfg -Detail } } else { { Get-SavedDungeonsText $cfg } })
    return (Invoke-HarnessSlices -HarnessVariables (New-SaveVariables -CfgJson $CfgJson -Controls $controls) -HarnessBlocks @($script:saveBlock) -HarnessAfter $afterBlock)
  } finally { Remove-PartyGuiControls $controls }
}

function Invoke-CustomLoadCase {
  # G7 행: 스키마 13 cfg 의 abyssCustomRepeat.items(같은 매칭 둘)를 CU 조각으로 실제 ListView 에 불러오고 칸 · 잠금 · 저장 가운데 하나를 읽음
  param([string]$ItemMatching, [ValidateSet('cells', 'lock', 'saved', 'difficulty')][string]$Read, [string[]]$Difficulties = @('어려움', '어려움'), [string]$SecondDungeon = '광기의 동굴')
  $listView = New-Object System.Windows.Forms.ListView
  try {
    $customItems = @(
      [pscustomobject]@{ kind = 'abyss'; mode = 'party'; difficulty = $Difficulties[0]; dungeon = '허상의 정박지'; matching = $ItemMatching },
      [pscustomobject]@{ kind = 'abyss'; mode = 'party'; difficulty = $Difficulties[1]; dungeon = $SecondDungeon; matching = $ItemMatching })
    $customVariables = @{
      cfg           = [pscustomobject]@{ configSchemaVersion = 13; abyssCustomRepeat = [pscustomobject]@{
          items = $customItems; randomOrder = $false; listRepeat = 'infinite'; listRepeatCount = 1; progress = $null; progressGeneration = 0 } }
      lvAcrList     = $listView
      rbAcrCount    = [pscustomobject]@{ Checked = $false }
      rbAcrInfinite = [pscustomobject]@{ Checked = $false }
      numAcrLaps    = [pscustomobject]@{ Value = 1; Enabled = $true }
      chkAcrRandom  = [pscustomobject]@{ Checked = $false }
    }
    $script:crLoading = $false
    $script:customViewShuffled = $false
    $script:harnessInputLockCalls = 0
    $script:harnessLoadLogs = @()
    $readBlock = switch ($Read) {
      'difficulty' { { '난이도 {0} · 던전 {1} · 안내 {2}' -f ((@($lvAcrList.Items) | ForEach-Object { $_.SubItems[3].Text }) -join ','), ((@($lvAcrList.Items) | ForEach-Object { $_.SubItems[4].Text }) -join ','), $(if ($script:harnessLoadLogs.Count) { $script:harnessLoadLogs -join ' / ' } else { '없음' }) } }
      'cells' { { '칸 {0} · 잠금 갱신 {1}' -f ((@($lvAcrList.Items) | ForEach-Object { $_.SubItems[5].Text }) -join ','), $script:harnessInputLockCalls } }
      'lock' { { $listLock = Get-AbyssListLock -Items @(Get-AbyssCustomItemsFromList); '{0}/{1}/{2}' -f $listLock.Mode, $listLock.Matching, $listLock.Fixed } }
      'saved' { { $savedCopy = [pscustomobject]@{ configSchemaVersion = 13 }; Set-AbyssCustomRepeatOnConfig -Config $savedCopy
          '저장 ' + ((@($savedCopy.abyssCustomRepeat.items) | ForEach-Object { [string]$_.matching }) -join ',') } }
    }
    return (Invoke-HarnessSlices -HarnessVariables $customVariables -HarnessBlocks @($script:customLoadBlock) -HarnessAfter $readBlock)
  } finally { $listView.Dispose() }
}

function Get-RoleEnabledText {
  # 파티 · 파티장 · 파티원 라디오의 Enabled 게터(자기 ∧ 부모 사슬)
  param([hashtable]$Controls)
  return ((@('rbAbyssParty', 'rbAbyssRoleLeader', 'rbAbyssRoleMember') | ForEach-Object { [string]$Controls[$_].Enabled }) -join '/')
}

function Invoke-RunLockCase {
  # C7: Set-UiRunning 의 자식 개별 잠금 · 복원 조각(SU)을 켬 → 끔 차례로 점소싱해 파티 라디오 · 역할 라디오까지 잠기고 돌아오는지 읽음
  $controls = New-PartyGuiControls
  try {
    $script:contentDetailEnabledSnapshot = $null
    $runVariables = @{ grpContentDetail = $controls['grpContentDetail']; lvCrList = $null; lvAcrList = $null; lvDcrList = $null; lvLcrList = $null; IsRunning = $true }
    Invoke-HarnessSlices -HarnessVariables $runVariables -HarnessBlocks @($script:runLockBlock)
    $runningText = Get-RoleEnabledText $controls
    $runVariables['IsRunning'] = $false
    Invoke-HarnessSlices -HarnessVariables $runVariables -HarnessBlocks @($script:runLockBlock)
    return ('실행 중 {0} · 멈춤 {1}' -f $runningText, (Get-RoleEnabledText $controls))
  } finally {
    $script:contentDetailEnabledSnapshot = $null
    Remove-PartyGuiControls $controls
  }
}

# ── 파싱: 주석 뺀 GUI 를 한 번(줄 번호는 원본과 같음) ─────────────────────────────
$guiCode = Remove-SourceComments -Text ([IO.File]::ReadAllText($guiPath))
$parseTokens = $null
$parseErrors = $null
$guiAst = [Parser]::ParseInput($guiCode, [ref]$parseTokens, [ref]$parseErrors)
$guiTop = @($guiAst.EndBlock.Statements)
# 함수 정의 · 대입 · 멤버 호출을 한 번에 모음(술어는 형 검사만 - 술어 안에서 함수를 부르면 GUI 전체에서 느림)
$allFunctionAsts = @{}
$allAssignments = New-Object System.Collections.Generic.List[object]
$allMemberCalls = New-Object System.Collections.Generic.List[object]
foreach ($nodeAst in $guiAst.FindAll({ param($node) ($node -is [FunctionDefinitionAst]) -or ($node -is [AssignmentStatementAst]) -or ($node -is [InvokeMemberExpressionAst]) }, $true)) {
  if ($nodeAst -is [FunctionDefinitionAst]) {
    if (-not $allFunctionAsts.ContainsKey($nodeAst.Name)) { $allFunctionAsts[$nodeAst.Name] = New-Object System.Collections.Generic.List[object] }
    $allFunctionAsts[$nodeAst.Name].Add($nodeAst)
  } elseif ($nodeAst -is [AssignmentStatementAst]) { $allAssignments.Add($nodeAst) }
  else { $allMemberCalls.Add($nodeAst) }
}
$assignmentTargets = @(foreach ($assignmentAst in $allAssignments) { [pscustomobject]@{ Ast = $assignmentAst; Target = (Get-AssignmentTargetText $assignmentAst) } })

# ── P0 하니스 전제: 파스 오류 0 · 부모 없는 그룹 안 패널의 Visible 게터 · 같은 부모 라디오 자동 배타(핸들 없이) ──
$probeGroup = New-Object System.Windows.Forms.GroupBox
try {
  $probePanel = New-Object System.Windows.Forms.Panel
  $probeGroup.Controls.Add($probePanel)
  $probePanel.Visible = $false
  $probeHidden = [string]$probePanel.Visible
  $probePanel.Visible = $true
  $probeShown = [string]$probePanel.Visible
  $probeFirst = New-Object System.Windows.Forms.RadioButton
  $probeSecond = New-Object System.Windows.Forms.RadioButton
  $probePanel.Controls.Add($probeFirst)
  $probePanel.Controls.Add($probeSecond)
  $probeFirst.Checked = $true
  $probeSecond.Checked = $true
  $probeExclusive = [string](-not $probeFirst.Checked)
} finally { $probeGroup.Dispose() }
$p0Text = '파스 오류 {0} · 숨김 {1} · 보임 {2} · 배타 {3}' -f $parseErrors.Count, $probeHidden, $probeShown, $probeExclusive
$script:prepState['P0'] = ($p0Text -ceq '파스 오류 0 · 숨김 False · 보임 True · 배타 True')
Assert-Case 'P0 하니스 전제' $p0Text '파스 오류 0 · 숨김 False · 보임 True · 배타 True'

# ── 조각 자르기 ─────────────────────────────────────────────────────────────
# ROW: 최상위 '$pnlMode · $pnlDifficulty · $pnlDungeon' 의 생성 · Location · Size 대입 + $grpContentDetail.Controls.Add(그 패널)
$rowTargets = @(foreach ($panelName in $script:rowPanelNames) { $panelName; "$panelName.Location"; "$panelName.Size" })
$rowStatements = @(foreach ($statementAst in $guiTop) {
    if (($statementAst -is [AssignmentStatementAst]) -and ($rowTargets -contains (Get-AssignmentTargetText $statementAst))) { $statementAst; continue }
    $addInfo = Get-ControlsAddInfo $statementAst
    if (($null -ne $addInfo) -and ($addInfo.Owner -eq 'grpContentDetail') -and (@($addInfo.Names | Where-Object { $script:rowPanelNames -contains $_ }).Count -gt 0)) { $statementAst }
  })

# C: 두 파티 패널에 붙는 자식(라벨 포함) 이름을 최상위 Controls.Add · AddRange 에서 먼저 모은 뒤, 첫 '$pnlAbyssMatching = …' 부터 C 규칙 문장이 이어지는 런
$script:controlNameSet = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
foreach ($controlName in ($script:partyPanelNames + $script:partyRadioNames)) { [void]$script:controlNameSet.Add($controlName) }
foreach ($statementAst in $guiTop) {
  $addInfo = Get-ControlsAddInfo $statementAst
  if (($null -ne $addInfo) -and ($script:partyPanelNames -contains $addInfo.Owner)) { foreach ($childName in $addInfo.Names) { [void]$script:controlNameSet.Add($childName) } }
}
$controlStartIndexes = @(for ($topIndex = 0; $topIndex -lt $guiTop.Count; $topIndex++) {
    if (($guiTop[$topIndex] -is [AssignmentStatementAst]) -and ((Get-AssignmentTargetText $guiTop[$topIndex]) -eq 'pnlAbyssMatching')) { $topIndex }
  })
$controlStatements = @()
$controlProblems = @()
if ($controlStartIndexes.Count -ne 1) { $controlProblems += ('매칭 패널 생성 {0}곳' -f $controlStartIndexes.Count) }
else {
  $controlRunEnd = $controlStartIndexes[0]
  while (($controlRunEnd -lt $guiTop.Count) -and (Test-ControlRule $guiTop[$controlRunEnd])) { $controlStatements += $guiTop[$controlRunEnd]; $controlRunEnd++ }
  $outsideRunLines = @(for ($topIndex = 0; $topIndex -lt $guiTop.Count; $topIndex++) {
      if ((($topIndex -lt $controlStartIndexes[0]) -or ($topIndex -ge $controlRunEnd)) -and (Test-ControlRule $guiTop[$topIndex])) { $guiTop[$topIndex].Extent.StartLineNumber }
    })
  if ($outsideRunLines.Count -gt 0) { $controlProblems += ('런 밖 C 문장 줄 ' + ($outsideRunLines -join ',')) }
}
foreach ($controlName in ($script:partyPanelNames + $script:partyRadioNames)) {
  $creationCount = @($controlStatements | Where-Object { ($_ -is [AssignmentStatementAst]) -and ((Get-AssignmentTargetText $_) -eq $controlName) -and ($_.Right.Extent.Text -match '^New-Object\b') }).Count
  if ($creationCount -ne 1) { $controlProblems += ('{0} 생성 {1}' -f $controlName, $creationCount) }
}

# 배치 블록: 최상위 대입 '$updateCategoryPanels = { … }' 의 스크립트 블록(함수가 아님). Find(…, $false) 는 그 노드 자신을 검사
$panelsAssignments = @($guiTop | Where-Object { ($_ -is [AssignmentStatementAst]) -and ((Get-AssignmentTargetText $_) -eq 'updateCategoryPanels') })
$panelsTop = @()
if ($panelsAssignments.Count -eq 1) {
  $panelsBlockAst = $panelsAssignments[0].Right.Find({ param($node) $node -is [ScriptBlockExpressionAst] }, $false)
  if ($null -ne $panelsBlockAst) { $panelsTop = @($panelsBlockAst.ScriptBlock.EndBlock.Statements) }
}
# R: 블록 최상위 '$grpRepeat.Visible' 대입
$repeatStatements = @($panelsTop | Where-Object { ($_ -is [AssignmentStatementAst]) -and ((Get-AssignmentTargetText $_) -eq 'grpRepeat.Visible') })
# L: bare '$abyssSingleOn' 대입 ~ '$ndSingleOn' 대입 직전
$layoutStartIndexes = @(for ($topIndex = 0; $topIndex -lt $panelsTop.Count; $topIndex++) {
    if (($panelsTop[$topIndex] -is [AssignmentStatementAst]) -and ((Get-AssignmentTargetText $panelsTop[$topIndex]) -eq 'abyssSingleOn')) { $topIndex }
  })
$layoutEndIndexes = @(for ($topIndex = 0; $topIndex -lt $panelsTop.Count; $topIndex++) {
    if (($panelsTop[$topIndex] -is [AssignmentStatementAst]) -and ((Get-AssignmentTargetText $panelsTop[$topIndex]) -eq 'ndSingleOn')) { $topIndex }
  })
$layoutStatements = @()
$layoutProblems = @()
if (($layoutStartIndexes.Count -ne 1) -or ($layoutEndIndexes.Count -ne 1) -or ($layoutStartIndexes[0] -ge $layoutEndIndexes[0])) {
  $layoutProblems += ('앵커 시작 {0} · 끝 {1}' -f $layoutStartIndexes.Count, $layoutEndIndexes.Count)
} else {
  $layoutStatements = @($panelsTop[$layoutStartIndexes[0]..($layoutEndIndexes[0] - 1)])
}
$layoutOutputs = @($layoutStatements | Where-Object { $_ -is [AssignmentStatementAst] } | ForEach-Object { Get-AssignmentTargetText $_ } | Where-Object { $_ -and ($_ -notmatch '\.') })
# H: 블록 최상위 if 가운데 절 조건이 L 출력을 읽는 유일한 것. 앞 다섯 절 본문은 실행되지 않으므로 입력 검사는 여섯째 절부터 + else
$heightIfs = @($panelsTop | Where-Object { ($_ -is [IfStatementAst]) -and (Test-IfConditionReads -IfAst $_ -Names $layoutOutputs) })
$heightStatements = @($heightIfs | Select-Object -First 1)
$heightProblems = @()
$heightTailRoots = @()
if ($heightIfs.Count -ne 1) { $heightProblems += ('L 출력을 읽는 if {0}' -f $heightIfs.Count) }
if ($heightIfs.Count -ge 1) {
  $heightIf = $heightIfs[0]
  $leadConditions = (@($heightIf.Clauses | Select-Object -First 5 | ForEach-Object { $_.Item1.Extent.Text -replace '\s', '' })) -join ','
  if ($leadConditions -cne '$isEtc,$isLife,$isDungeon,$isDeep,$isAbyssCustom') { $heightProblems += ('앞 다섯 절 ' + $leadConditions) }
  if ($heightIf.Clauses.Count -lt 6) { $heightProblems += ('절 {0}' -f $heightIf.Clauses.Count) }
  $heightTailRoots = @($heightIf.Clauses | Select-Object -Skip 5 | ForEach-Object { $_.Item1; $_.Item2 })
  if ($heightIf.ElseClause) { $heightTailRoots += $heightIf.ElseClause }
}

# E: 최상위 '$rbAbyss*.Add_CheckedChanged(…)'
$eventStatements = @($guiTop | Where-Object {
    $wiringExpression = Get-StatementExpression $_
    ($wiringExpression -is [InvokeMemberExpressionAst]) -and ([string]$wiringExpression.Member.Extent.Text -eq 'Add_CheckedChanged') -and
    ((Get-RootVariableName $wiringExpression.Expression) -match '^rbAbyss')
  })

# LD · CU: Load-SettingsToUi 최상위 try
$loadFunctionAst = Get-FunctionAst 'Load-SettingsToUi'
$loadTop = @(if ($null -ne $loadFunctionAst) { $loadFunctionAst.Body.EndBlock.Statements })
$loadStatements = @($loadTop | Where-Object { ($_ -is [TryStatementAst]) -and
    ($null -ne $_.Body.Find({ param($node) ($node -is [CommandAst]) -and ($node.GetCommandName() -eq 'Resolve-AbyssPartyConfig') }, $true)) })
$loadProblems = @()
if ($loadStatements.Count -ne 1) { $loadProblems += ('Resolve 를 부르는 최상위 try {0}' -f $loadStatements.Count) }
elseif ($loadStatements[0].CatchClauses.Count -ne 1) { $loadProblems += ('catch {0}절' -f $loadStatements[0].CatchClauses.Count) }
$customLoadStatements = @($loadTop | Where-Object { ($_ -is [TryStatementAst]) -and
    ($null -ne $_.Body.Find({ param($node) ($node -is [ForEachStatementAst]) -and (($node.Condition.Extent.Text -replace '\s', '') -eq '@($acr.items)') }, $true)) })

# SV: Save-SettingsFromUi 최상위 - 첫 '$abyssMatchingValue 대입 또는 $rbAbyss 문장' ~ 첫 절 조건이 $cfg.PSObject.Properties['dungeons'] 인 if
$saveFunctionAst = Get-FunctionAst 'Save-SettingsFromUi'
$saveTop = @(if ($null -ne $saveFunctionAst) { $saveFunctionAst.Body.EndBlock.Statements })
$saveStartIndex = -1
$saveEndIndex = -1
$saveEndIndexes = @()
for ($topIndex = 0; $topIndex -lt $saveTop.Count; $topIndex++) {
  $saveStatement = $saveTop[$topIndex]
  $isMatchingAssignment = ($saveStatement -is [AssignmentStatementAst]) -and ((Get-AssignmentTargetText $saveStatement) -eq 'abyssMatchingValue')
  if (($saveStartIndex -lt 0) -and ($isMatchingAssignment -or ($saveStatement.Extent.Text -match '\$rbAbyss'))) { $saveStartIndex = $topIndex }
  if (($saveStatement -is [IfStatementAst]) -and (($saveStatement.Clauses[0].Item1.Extent.Text -replace '\s', '') -eq '$cfg.PSObject.Properties[''dungeons'']')) { $saveEndIndexes += $topIndex }
}
$saveStatements = @()
$saveProblems = @()
if (($saveStartIndex -lt 0) -or ($saveEndIndexes.Count -ne 1) -or ($saveStartIndex -gt $saveEndIndexes[0])) {
  $saveProblems += ('범위 시작 {0} · dungeons if {1}' -f $saveStartIndex, $saveEndIndexes.Count)
} else {
  $saveEndIndex = $saveEndIndexes[0]
  $saveStatements = @($saveTop[$saveStartIndex..$saveEndIndex])
}

# SU: Set-UiRunning 최상위 잠금 · 복원 if
$runLockFunctionAst = Get-FunctionAst 'Set-UiRunning'
$runLockStatements = @(if ($null -ne $runLockFunctionAst) {
    @($runLockFunctionAst.Body.EndBlock.Statements) | Where-Object { ($_ -is [IfStatementAst]) -and
      (($_.Clauses[0].Item1.Extent.Text -replace '\s', '') -eq '$IsRunning-and$null-eq$script:contentDetailEnabledSnapshot') }
  })

# ── P-Z 실물을 부르기 전 정적: 조각 · 실물 함수 안 exit 0 · 조각 밖으로 빠져나가는 break · continue 0 ──
$zRoots = @(@($rowStatements) + @($controlStatements) + @($repeatStatements) + @($layoutStatements) + @($heightStatements) + @($eventStatements) +
  @($loadStatements) + @($saveStatements) + @($customLoadStatements) + @($runLockStatements))
foreach ($functionName in @($functionContracts.Keys)) { $contractAst = Get-FunctionAst $functionName; if ($null -ne $contractAst) { $zRoots += $contractAst } }
$zExitCount = 0
$zJumpCount = 0
foreach ($zRoot in @($zRoots | Where-Object { $null -ne $_ })) {
  $zExitCount += @($zRoot.FindAll({ param($node) $node -is [ExitStatementAst] }, $true)).Count
  $zJumpCount += Get-EscapingJumpCount $zRoot
}
$zText = 'exit {0} · 빠져나가는 break/continue {1}' -f $zExitCount, $zJumpCount
$script:prepState['Z'] = ($zText -ceq 'exit 0 · 빠져나가는 break/continue 0')
Assert-Case 'P-Z 조각 · 실물 함수 안 exit · 빠져나가는 점프' $zText 'exit 0 · 빠져나가는 break/continue 0'

# ── 준비 행 ─────────────────────────────────────────────────────────────────
Test-SlicePrep -Key 'ROW' -Statements $rowStatements -ExpectedCount 12 -AllowedInputs @('grpContentDetail') -AllowedCommands @('New-Object')
Test-SlicePrep -Key 'C' -Statements $controlStatements -AllowedInputs @('grpContentDetail') -AllowedCommands @('New-Object') -ExtraProblems $controlProblems
Test-SlicePrep -Key 'R' -Statements $repeatStatements -ExpectedCount 1 -AllowedInputs $script:layoutNames
Test-SlicePrep -Key 'L' -Statements $layoutStatements -AllowedInputs $script:layoutNames -ExtraProblems $layoutProblems
Test-SlicePrep -Key 'H' -Statements $heightStatements -ExpectedCount 1 -AllowedInputs ($script:layoutNames + $layoutOutputs) -ExtraProblems $heightProblems -InfoRoots $heightTailRoots
Test-SlicePrep -Key 'E' -Statements $eventStatements -AllowedInputs ($script:partyRadioNames + @('updateCategoryPanels'))
Test-SlicePrep -Key 'LD' -Statements $loadStatements -ExpectedCount 1 -AllowedInputs (@('cfg') + $script:partyRadioNames) -AllowedCommands @('Resolve-AbyssPartyConfig') -ExtraProblems $loadProblems
Test-SlicePrep -Key 'SV' -Statements $saveStatements -AllowedInputs (@('cfg', 'dungeonName', 'modeValue', 'difficultyValue') + $script:partyRadioNames) -AllowedCommands @('Add-Member') -ExtraProblems $saveProblems
Test-SlicePrep -Key 'CU' -Statements $customLoadStatements -ExpectedCount 1 -AllowedInputs @('cfg', 'lvAcrList', 'rbAcrCount', 'rbAcrInfinite', 'numAcrLaps') `
  -AllowedCommands @('Add-AbyssCustomListRow', 'ConvertTo-AbyssCustomMatchingValue', 'Update-AbyssCustomListNumbers', 'Update-AbyssInputLock', 'Resolve-AbyssDifficulty', 'Add-GuiLog', 'Select-Object')
Test-SlicePrep -Key 'SU' -Statements $runLockStatements -ExpectedCount 1 `
  -AllowedInputs @('IsRunning', 'grpContentDetail', 'lvCrList', 'lvAcrList', 'lvDcrList', 'lvLcrList', 'script:contentDetailEnabledSnapshot')

# ── P-FN · 실물 올리기: 스크립트 최상위 foreach 안이라 Invoke-Expression 의 정의가 스크립트 범위에 남음(함수 안에서 하면 그 함수가 끝날 때 사라짐) ──
foreach ($functionName in @($functionContracts.Keys)) {
  $functionContract = $functionContracts[$functionName]
  $functionDefinitions = @(if ($allFunctionAsts.ContainsKey($functionName)) { $allFunctionAsts[$functionName] })
  Test-SlicePrep -Key ('FN:' + $functionName) -Statements @($functionDefinitions | Select-Object -First 1) -AllowedInputs $functionContract.Inputs `
    -AllowedCommands $functionContract.Commands -ExtraProblems @($(if ($functionDefinitions.Count -gt 1) { '정의 {0}' -f $functionDefinitions.Count }))
  if ($script:prepState['FN:' + $functionName]) { Invoke-Expression ([string]$functionDefinitions[0].Extent.Text) }
}
# 잠금 갱신 스텁 - 실물은 커스텀 입력 라디오 · 툴팁을 읽어 모형이 커지고 그 동작은 test_abyss_matching_uniform 이 봄.
# 호출 수 1 = CU 조각이 끝까지 돌았다(바깥 catch 가 오류를 삼키지 않았다)
function Update-AbyssInputLock { $script:harnessInputLockCalls++ }
# 불러오기가 난이도를 바꾸면 남기는 안내 한 줄(시즌3 - 2026-12-23)을 모읍니다
function Add-GuiLog { param([string]$Message) $script:harnessLoadLogs += $Message }

# ── 블록 ────────────────────────────────────────────────────────────────────
$script:rowBlock = New-SliceBlock $rowStatements
$script:controlBlock = New-SliceBlock $controlStatements
$script:repeatBlock = New-SliceBlock $repeatStatements
$script:layoutBlock = New-SliceBlock $layoutStatements
$script:heightBlock = New-SliceBlock $heightStatements
$script:eventBlock = New-SliceBlock $eventStatements
$script:loadBlock = New-SliceBlock $loadStatements
$script:saveBlock = New-SliceBlock $saveStatements
$script:customLoadBlock = New-SliceBlock $customLoadStatements
$script:runLockBlock = New-SliceBlock $runLockStatements
$script:throwingResolveBlock = [scriptblock]::Create("function Resolve-AbyssPartyConfig { throw '하니스: 해석 실패' }")
$script:eventCountStub = { $script:harnessEventCalls++ }

# 본문 완주 표지: 본문 try 의 마지막 문장에서만 참. finally 가 거짓을 보면 FAIL 한 줄(같은 프로세스의 exit · 반복문 밖으로 빠져나간 점프)
$script:bodyCompleted = $false
try {
  # ── 정적 행 ──
  $repeatWrites = @($assignmentTargets | Where-Object { $_.Target -eq 'grpRepeat.Visible' })
  $repeatShowHide = @($allMemberCalls | Where-Object { ((Get-RootVariableName $_.Expression) -eq 'grpRepeat') -and (@('Show', 'Hide') -contains [string]$_.Member.Extent.Text) })
  $repeatAtTop = ($repeatWrites.Count -eq 1) -and (@($panelsTop | Where-Object { $_.Extent.StartOffset -eq $repeatWrites[0].Ast.Extent.StartOffset }).Count -eq 1)
  $repeatInputs = $(if ($repeatWrites.Count -eq 1) { (@((Get-SliceInfo -Roots @($repeatWrites[0].Ast)).Inputs | Where-Object { $_ -ne 'grpRepeat' })) -join ',' } else { '-' })
  Assert-Case 'R1 반복 그룹 Visible 쓰기는 배치 블록 최상위 한 곳 · isEtc 만 읽음' `
    ('대입 {0} · 블록 최상위 {1} · 입력 {2} · Show/Hide {3}' -f $repeatWrites.Count, $repeatAtTop, $repeatInputs, $repeatShowHide.Count) '대입 1 · 블록 최상위 True · 입력 isEtc · Show/Hide 0'

  $loadSliceNote = $(if ($loadStatements.Count -eq 1) { '' } else { ' (불러오기 조각 {0})' -f $loadStatements.Count })
  $checkedOutside = @($assignmentTargets | Where-Object { ($_.Target -match '^rbAbyss\w*\.Checked$') -and
      (-not (Test-InsideAny -Offset $_.Ast.Extent.StartOffset -Asts (@($controlStatements) + @($loadStatements)))) })
  Assert-Case 'X1 매칭 · 역할 라디오 Checked 대입은 C 런 · 불러오기 매칭 try 안만' ('밖 {0}{1}' -f $checkedOutside.Count, $loadSliceNote) '밖 0'
  $loadOutside = @($loadTop | Where-Object { (-not (Test-InsideAny -Offset $_.Extent.StartOffset -Asts $loadStatements)) -and ($_.Extent.Text -match 'partyRole|partyState|dungeons\.matching') })
  Assert-Case 'X2 불러오기의 매칭 · 역할 읽기는 매칭 try 안만' ('밖 {0}{1}' -f $loadOutside.Count, $loadSliceNote) '밖 0'
  $saveOutside = @(for ($topIndex = 0; $topIndex -lt $saveTop.Count; $topIndex++) {
      if ((($saveStartIndex -lt 0) -or ($topIndex -lt $saveStartIndex) -or ($topIndex -gt $saveEndIndex)) -and ($saveTop[$topIndex].Extent.Text -match '\$rbAbyss|partyRole|partyState')) { $topIndex }
    })
  Assert-Case 'X3 저장의 매칭 · 역할 쓰기는 SV 범위 안만' ('밖 {0}' -f $saveOutside.Count) '밖 0'
  $layoutWritePattern = '^(pnlMode|pnlDifficulty|pnlDungeon|pnlAbyssMatching|pnlAbyssPartyRole)\.(Visible|Top|Left|Location|Bounds|Height|Width|Size)$|^grpContentDetail\.Height$'
  $layoutWrites = @($assignmentTargets | Where-Object { $_.Target -match $layoutWritePattern } | ForEach-Object { $_.Ast })
  $layoutCalls = @($allMemberCalls | Where-Object { ((Get-RootVariableName $_.Expression) -match '^(pnlMode|pnlDifficulty|pnlDungeon|pnlAbyssMatching|pnlAbyssPartyRole|grpContentDetail)$') -and
      (@('Show', 'Hide', 'SetBounds') -contains [string]$_.Member.Extent.Text) })
  $layoutAllowedAsts = @($rowStatements) + @($controlStatements) + @($layoutStatements) + @($heightStatements)
  $layoutOutside = @(@($layoutWrites) + @($layoutCalls) | Where-Object { -not (Test-InsideAny -Offset $_.Extent.StartOffset -Asts $layoutAllowedAsts) })
  Assert-Case 'X4 다섯 줄 배치 · 그룹 높이 쓰기는 ROW · C · L · H 안만' ('밖 {0}' -f $layoutOutside.Count) '밖 0'

  $panelsAssignmentEnd = $(if ($panelsAssignments.Count -eq 1) { $panelsAssignments[0].Extent.EndOffset } else { -1 })
  # E0: E 조각(최상위 '$rbAbyss*.Add_CheckedChanged(…)') 전체 - 파티 · 파티원 두 줄뿐. E1 · E2 는 그 두 라디오의 배선만 세므로 파티장 · 우연한 만남 ·
  #   파티 찾기 라디오에 더한 배선(전환마다 배치가 두 번 돎)을 못 잡습니다(2026-12-11 구현 리뷰 ② P2 - 동적 E4 ~ E9 의 정확한 수와 함께)
  $wiringTargets = @(@($eventStatements | ForEach-Object { Get-RootVariableName (Get-StatementExpression $_).Expression }) | Sort-Object)
  Assert-Case 'E0 어비스 라디오 배선 전체(정적) - 개수 · 대상' ('배선 {0} · 대상 {1}' -f $eventStatements.Count, ($wiringTargets -join ',')) '배선 2 · 대상 rbAbyssParty,rbAbyssRoleMember'
  foreach ($wiringCase in @(@{ Name = 'E1 파티 라디오 배선(정적)'; Radio = 'rbAbyssParty' }, @{ Name = 'E2 파티원 라디오 배선(정적)'; Radio = 'rbAbyssRoleMember' })) {
    $wirings = @($eventStatements | Where-Object { (Get-RootVariableName (Get-StatementExpression $_).Expression) -eq $wiringCase.Radio })
    $argumentText = $(if ($wirings.Count -eq 1) { (@((Get-StatementExpression $wirings[0]).Arguments | ForEach-Object { $_.Extent.Text })) -join ',' } else { '-' })
    $afterAssignment = ($wirings.Count -eq 1) -and ($panelsAssignmentEnd -ge 0) -and ($wirings[0].Extent.StartOffset -gt $panelsAssignmentEnd)
    Assert-Case $wiringCase.Name ('배선 {0} · 인자 {1} · 배치 대입 뒤 {2}' -f $wirings.Count, $argumentText, $afterAssignment) '배선 1 · 인자 $updateCategoryPanels · 배치 대입 뒤 True'
  }
  $oldNameCount = [regex]::Matches($guiCode, '\$rbAbyssParty(Lead|Member)\b', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase).Count
  Assert-Case 'E3 옛 라디오 이름 0(주석 뺀 GUI 전체)' $oldNameCount 0

  # ── C 컨트롤 (R7 7.1 ⑮ 컨트롤 · G1 · G2) ──
  $blocker = Get-BundleBlocker @('P0', 'Z', 'ROW', 'C')
  if ($blocker) { Assert-Case 'C-준비 컨트롤 묶음' ('준비 안 됨: ' + $blocker) '준비됨' }
  else {
    Invoke-Row 'C1 매칭 줄 라디오 글자(Left 순)' '우연한 만남/파티 찾기/파티' {
      $controls = New-PartyGuiControls
      try { (@($controls['pnlAbyssMatching'].Controls | Where-Object { $_ -is [System.Windows.Forms.RadioButton] } | Sort-Object Left | ForEach-Object { $_.Text })) -join '/' }
      finally { Remove-PartyGuiControls $controls }
    }
    Invoke-Row 'C2 매칭 라디오 이름 · 글자 · 부모' 'rbAbyssChance=우연한 만남 · rbAbyssFindParty=파티 찾기 · rbAbyssParty=파티' {
      $controls = New-PartyGuiControls
      try {
        (@('rbAbyssChance', 'rbAbyssFindParty', 'rbAbyssParty') | ForEach-Object {
            '{0}={1}{2}' -f $_, $controls[$_].Text, $(if ($controls['pnlAbyssMatching'].Controls.Contains($controls[$_])) { '' } else { '(부모 다름)' })
          }) -join ' · '
      } finally { Remove-PartyGuiControls $controls }
    }
    Invoke-Row 'C3 매칭 · 역할 패널 = 그룹 직속 자식' 'True/True' {
      $controls = New-PartyGuiControls
      try { '{0}/{1}' -f $controls['grpContentDetail'].Controls.Contains($controls['pnlAbyssMatching']), $controls['grpContentDetail'].Controls.Contains($controls['pnlAbyssPartyRole']) }
      finally { Remove-PartyGuiControls $controls }
    }
    Invoke-Row 'C4 역할 줄 라벨 · 라디오' '라벨 역할: · 라디오 파티장/파티원 · rbAbyssRoleLeader=파티장 · rbAbyssRoleMember=파티원' {
      $controls = New-PartyGuiControls
      try {
        $rolePanel = $controls['pnlAbyssPartyRole']
        $labelText = (@($rolePanel.Controls | Where-Object { $_ -is [System.Windows.Forms.Label] } | ForEach-Object { $_.Text })) -join '/'
        $radioText = (@($rolePanel.Controls | Where-Object { $_ -is [System.Windows.Forms.RadioButton] } | Sort-Object Left | ForEach-Object { $_.Text })) -join '/'
        $nameText = (@('rbAbyssRoleLeader', 'rbAbyssRoleMember') | ForEach-Object {
            '{0}={1}{2}' -f $_, $controls[$_].Text, $(if ($rolePanel.Controls.Contains($controls[$_])) { '' } else { '(부모 다름)' })
          }) -join ' · '
        '라벨 {0} · 라디오 {1} · {2}' -f $labelText, $radioText, $nameText
      } finally { Remove-PartyGuiControls $controls }
    }
    Invoke-Row 'C5 생성 직후 기본값' '우연/파티장' {
      $controls = New-PartyGuiControls
      try { Get-PartyRadioText $controls } finally { Remove-PartyGuiControls $controls }
    }
    Invoke-Row 'C6 매칭 · 역할 라디오는 서로 끄지 않음' 'True/True · 우연 뒤 파티원 True' {
      $controls = New-PartyGuiControls
      try {
        $controls['rbAbyssParty'].Checked = $true
        $controls['rbAbyssRoleMember'].Checked = $true
        $bothText = '{0}/{1}' -f $controls['rbAbyssParty'].Checked, $controls['rbAbyssRoleMember'].Checked
        $controls['rbAbyssChance'].Checked = $true
        '{0} · 우연 뒤 파티원 {1}' -f $bothText, $controls['rbAbyssRoleMember'].Checked
      } finally { Remove-PartyGuiControls $controls }
    }
    $runLockBlocker = Get-BundleBlocker @('SU')
    if ($runLockBlocker) { Assert-Case 'C7-준비 실행 중 잠금' ('준비 안 됨: ' + $runLockBlocker) '준비됨' }
    else { Invoke-Row 'C7 실행 중 잠금 · 복원(Set-UiRunning)' '실행 중 False/False/False · 멈춤 True/True/True' { Invoke-RunLockCase } }
    # C8 · C9 줄 안 자식의 가로 겹침 · 패널 밖(2026-12-11 변이 제안 - 역할 라벨 크기 52x20 → 110x20(먼저 Add 된 라벨이 z 위라 파티장 라디오를 덮음) ·
    #   파티원 자리 (190,2) → (110,2)(파티장 라디오와 겹침)를 C1 ~ C7 · 배치 행이 가르지 못한다고 봄 - 실행 전 정적 판단: C1 · C4 는 Left 차례만, 배치 행은
    #   줄 Top · 높이 · 보임과 그룹 높이만 봄 - L10 을 더하기 전 판단). 자리 숫자는 박지 않아 실기 2 가 열 자리를 옮겨도 겹치지 않고 패널 · 그룹 안이면 그대로 통과합니다.
    #   그룹 가로 밖(2026-12-11 구현 리뷰 ③ P2)은 Get-LineChildFitText 머리 주석 - 배치 뒤 같은 셈은 L10
    $childFitRows = @(
      @{ Name = 'C8 매칭 줄 자식 가로 겹침 · 넘침 · 그룹 가로 밖'; Panel = 'pnlAbyssMatching'; Expect = $TEXT_MATCHING_CHILDREN },
      @{ Name = 'C9 역할 줄 자식 가로 겹침 · 넘침 · 그룹 가로 밖'; Panel = 'pnlAbyssPartyRole'; Expect = $TEXT_ROLE_CHILDREN })
    foreach ($childFitRow in $childFitRows) {
      Invoke-Row $childFitRow.Name $childFitRow.Expect {
        $controls = New-PartyGuiControls
        try { Get-LineChildFitText -Panel $controls[$childFitRow.Panel] } finally { Remove-PartyGuiControls $controls }
      }
    }
    # C10 그룹 가로 크기 잇기(2026-12-11 구현 리뷰 ③ P2): C8 · C9 · L10 의 '그룹 가로 밖' 은 하니스 그룹 폭(New-PartyGuiControls 의 Size)을 씁니다. GUI 의 그룹 크기
    #   대입이 바뀌면 하니스 상수와 어긋나 그 셈이 헛돌므로, 주석 뺀 GUI 에서 뿌리 변수 이름이 정확히 grpContentDetail 인 Size · Width · ClientSize · Bounds ·
    #   Anchor · Dock 대입(연산자는 '=' 로 적음)과 SetBounds 호출을 하니스 그룹 크기와 함께 적습니다 - 한쪽만 고치면 FAIL. 두 값을 따로 박은 것이라 GUI 폭을
    #   바꿀 때는 하니스 그룹 크기도 함께 고칩니다(기대 글만 실제 글로 옮기면 C8 · C9 · L10 이 옛 폭으로 헛돎). 범위 접두 · MaximumSize 등은 모으지 않고
    #   (2026-12-11 0건), 초기 높이 · 쓰는 모양만 바꿔도 FAIL 합니다(과고정 - 관측 0 · 반영 뒤 점검). 높이는 배치(H)가 상태마다 다시 쓰고 L9 가 봄
    Invoke-Row 'C10 그룹 가로 크기 - GUI 그룹 크기 쓰기(여섯 꼴 · SetBounds) · 하니스 그룹 크기' 'GUI grpContentDetail.Size = New-Object System.Drawing.Size(514, 122) · 하니스 514x122' {
      $groupSizeWrites = @($assignmentTargets | Where-Object { $_.Target -match '^grpContentDetail\.(Size|Width|ClientSize|Bounds|Anchor|Dock)$' } |
          ForEach-Object { '{0} = {1}' -f $_.Target, (($_.Ast.Right.Extent.Text -replace '\s+', ' ').Trim()) })
      $groupSizeCalls = @($allMemberCalls | Where-Object { ((Get-RootVariableName $_.Expression) -eq 'grpContentDetail') -and ([string]$_.Member.Extent.Text -eq 'SetBounds') } |
          ForEach-Object { $_.Extent.Text })
      $groupSizeText = $(if ((@($groupSizeWrites) + @($groupSizeCalls)).Count -eq 0) { '없음' } else { (@($groupSizeWrites) + @($groupSizeCalls)) -join ' ; ' })
      $controls = New-PartyGuiControls
      try { 'GUI {0} · 하니스 {1}x{2}' -f $groupSizeText, $controls['grpContentDetail'].Width, $controls['grpContentDetail'].Height }
      finally { Remove-PartyGuiControls $controls }
    }
  }

  # ── 배치 (D5 · ⑮ 배치 진리표 · 숨은 역할 · 반복 그룹) ──
  $blocker = Get-BundleBlocker @('P0', 'Z', 'ROW', 'C', 'R', 'L', 'H')
  if ($blocker) { Assert-Case '배치-준비 배치 묶음' ('준비 안 됨: ' + $blocker) '준비됨' }
  else {
    $layoutRows = @(
      @{ Name = 'S1 혼자하기'; Mode = 'solo'; Matching = 'chance'; Role = 'leader'; Expect = $TEXT_SOLO },
      @{ Name = 'S2a 함께하기 · 우연한 만남'; Mode = 'party'; Matching = 'chance'; Role = 'leader'; Expect = $TEXT_OPEN },
      @{ Name = 'S2b 함께하기 · 파티 찾기'; Mode = 'party'; Matching = 'find'; Role = 'leader'; Expect = $TEXT_OPEN },
      @{ Name = 'S3 함께하기 · 파티 · 파티장'; Mode = 'party'; Matching = 'party'; Role = 'leader'; Expect = $TEXT_LEADER },
      @{ Name = 'S4 함께하기 · 파티 · 파티원'; Mode = 'party'; Matching = 'party'; Role = 'member'; Expect = $TEXT_MEMBER },
      @{ Name = 'H1 우연한 만남 + 숨은 파티원'; Mode = 'party'; Matching = 'chance'; Role = 'member'; Expect = $TEXT_OPEN },
      @{ Name = 'H2 파티 찾기 + 숨은 파티원'; Mode = 'party'; Matching = 'find'; Role = 'member'; Expect = $TEXT_OPEN },
      @{ Name = 'H3 혼자하기 + 숨은 파티 · 파티원'; Mode = 'solo'; Matching = 'party'; Role = 'member'; Expect = $TEXT_SOLO })
    foreach ($layoutRow in $layoutRows) {
      Invoke-Row $layoutRow.Name $layoutRow.Expect { Invoke-LayoutCase -Mode $layoutRow.Mode -Matching $layoutRow.Matching -Role $layoutRow.Role }
    }
    Invoke-Row 'H4 배치가 숨은 파티원 값을 지우지 않음' '숨은 파티원 True' { Invoke-LayoutCase -Mode 'party' -Matching 'chance' -Role 'member' -Read 'hiddenRole' }
    Invoke-Row 'LC 커스텀 반복(어비스) - 단일 줄 모두 숨김' $TEXT_ALL_HIDDEN { Invoke-LayoutCase -Mode 'party' -Matching 'party' -Role 'member' -AbyssCustomOn $true -NoHeight }
    Invoke-Row 'LX 어비스 아님(던전) - 단일 줄 모두 숨김' $TEXT_ALL_HIDDEN { Invoke-LayoutCase -Mode 'party' -Matching 'party' -Role 'member' -AbyssOn $false -NoHeight }
    Invoke-Row 'LH 사냥터 - 어비스 단일 줄 모두 숨김 · 높이 122 (어비스 혼자하기 90 과 같은 절에서 갈림)' ($TEXT_ALL_HIDDEN -replace ' · 반복 보임$', ' · 높이 122 · 반복 보임') { Invoke-LayoutCase -Mode 'solo' -Matching 'chance' -Role 'leader' -AbyssOn $false -HuntingOn $true }
    foreach ($fitRow in @($layoutRows | Select-Object -First 5)) {
      Invoke-Row ('L9-' + $fitRow.Name.Split(' ')[0] + ' 겹침 · 넘침') '겹침 0 · 넘침 0' { Invoke-LayoutCase -Mode $fitRow.Mode -Matching $fitRow.Matching -Role $fitRow.Role -Read 'fit' }
    }
    # L10 배치 뒤 줄 안 자식(2026-12-11 구현 리뷰 ③ P1 - 배치(L) 조각에 '$rbAbyssRoleMember.Left = 110' 을 더하면 파티장 라디오와 겹치는데, C9 는 생성 직후 ·
    #   X4 는 패널 쓰기 · S 행 · L9 는 줄 수치만 봐 가르지 못함). R → L → H 를 돌린 뒤 보이는 파티 줄마다 Get-LineChildFitText(숨은 줄은 '숨김' - 보임은 S 행이 따로 봄).
    #   R · L · H 조각만 상태마다 새 컨트롤로 돌리므로, 그 밖(배치 블록의 다른 자리 · 다른 처리기 · 함수)이나 숨은 상태에서만 자식 · 패널 가로 자리를 옮기는
    #   꼴은 못 봅니다(2026-12-11 GUI 에서 그 쓰기는 C 런 · 패널 Top 뿐 · 관측 0 - 반영 뒤 점검)
    $childFitLayoutExpects = @{
      'S1' = '매칭 숨김 · 역할 숨김'
      'S2a' = ('매칭 [{0}] · 역할 숨김' -f $TEXT_MATCHING_CHILDREN)
      'S2b' = ('매칭 [{0}] · 역할 숨김' -f $TEXT_MATCHING_CHILDREN)
      'S3' = ('매칭 [{0}] · 역할 [{1}]' -f $TEXT_MATCHING_CHILDREN, $TEXT_ROLE_CHILDREN)
      'S4' = ('매칭 [{0}] · 역할 [{1}]' -f $TEXT_MATCHING_CHILDREN, $TEXT_ROLE_CHILDREN)
    }
    foreach ($childFitLayoutRow in @($layoutRows | Select-Object -First 5)) {
      $childFitLayoutId = $childFitLayoutRow.Name.Split(' ')[0]
      Invoke-Row ('L10-' + $childFitLayoutId + ' 배치 뒤 줄 안 자식') $childFitLayoutExpects[$childFitLayoutId] {
        Invoke-LayoutCase -Mode $childFitLayoutRow.Mode -Matching $childFitLayoutRow.Matching -Role $childFitLayoutRow.Role -Read 'childFit'
      }
    }
  }

  # ── 이벤트 (G5 · D5 이벤트) ──
  $blocker = Get-BundleBlocker @('P0', 'Z', 'ROW', 'C', 'E')
  if ($blocker) { Assert-Case 'E-준비 이벤트 묶음' ('준비 안 됨: ' + $blocker) '준비됨' }
  else {
    $eventRows = @(
      @{ Name = 'E4 우연한 만남 → 파티'; From = 'rbAbyssChance'; To = 'rbAbyssParty' },
      @{ Name = 'E5 파티 → 우연한 만남'; From = 'rbAbyssParty'; To = 'rbAbyssChance' },
      @{ Name = 'E6 파티 찾기 → 파티'; From = 'rbAbyssFindParty'; To = 'rbAbyssParty' },
      @{ Name = 'E7 파티 → 파티 찾기'; From = 'rbAbyssParty'; To = 'rbAbyssFindParty' },
      @{ Name = 'E8 파티장 → 파티원'; From = 'rbAbyssRoleLeader'; To = 'rbAbyssRoleMember' },
      @{ Name = 'E9 파티원 → 파티장'; From = 'rbAbyssRoleMember'; To = 'rbAbyssRoleLeader' })
    foreach ($eventRow in $eventRows) { Invoke-Row $eventRow.Name '1' { Invoke-EventCase -FromRadio $eventRow.From -ToRadio $eventRow.To } }
  }

  # ── 왕복 (G6 · G8 · M1 ~ M6 · M11 · R5 ~ R10) - 불러오기 전 라디오는 기대의 반대 ──
  $blocker = Get-BundleBlocker @('P0', 'Z', 'ROW', 'C', 'LD', 'SV', 'FN:Resolve-AbyssPartyConfig')
  if ($blocker) { Assert-Case 'RT-준비 왕복 묶음' ('준비 안 됨: ' + $blocker) '준비됨' }
  else {
    $roundTripRows = @(
      @{ Name = 'M1 우연한 만남'; Cfg = (New-CfgJson -Matching '우연한 만남'); Pre = @('party', 'member'); Expect = '라디오 우연/파티장 · 저장 우연한 만남/leader/partyState 없음' },
      @{ Name = 'M2 파티찾기'; Cfg = (New-CfgJson -Matching '파티찾기'); Pre = @('party', 'member'); Expect = '라디오 찾기/파티장 · 저장 파티찾기/leader/partyState 없음' },
      @{ Name = 'M3 옛 파티(파티장)'; Cfg = (New-CfgJson -Matching '파티(파티장)'); Pre = @('find', 'member'); Expect = '라디오 파티/파티장 · 저장 파티/leader/partyState 없음' },
      @{ Name = 'M4 옛 파티(파티원)'; Cfg = (New-CfgJson -Matching '파티(파티원)'); Pre = @('chance', 'leader'); Expect = '라디오 파티/파티원 · 저장 파티/member/partyState 없음' },
      @{ Name = 'M5 과도기 partyState 파티(파티원)'; Cfg = (New-CfgJson -Matching '우연한 만남' -PartyState '파티(파티원)'); Pre = @('chance', 'leader'); Expect = '라디오 파티/파티원 · 저장 파티/member/partyState 없음' },
      @{ Name = 'M6a 별칭 파티원(모르는 값)'; Cfg = (New-CfgJson -Matching '파티원'); Pre = @('party', 'member'); Expect = '라디오 우연/파티장 · 저장 우연한 만남/leader/partyState 없음' },
      @{ Name = 'M6b 빈 값'; Cfg = (New-CfgJson -Matching ''); Pre = @('party', 'member'); Expect = '라디오 우연/파티장 · 저장 우연한 만남/leader/partyState 없음' },
      @{ Name = 'M6c 표시 글자 파티 찾기(모르는 값)'; Cfg = (New-CfgJson -Matching '파티 찾기'); Pre = @('party', 'member'); Expect = '라디오 우연/파티장 · 저장 우연한 만남/leader/partyState 없음' },
      @{ Name = 'M11a 스키마 13 + 옛 파티(파티장) + member'; Cfg = (New-CfgJson -Schema 13 -Matching '파티(파티장)' -PartyRole 'member'); Pre = @('chance', 'member'); Expect = '라디오 파티/파티장 · 저장 파티/leader/partyState 없음' },
      @{ Name = 'M11b 스키마 13 + 옛 파티(파티원) + leader'; Cfg = (New-CfgJson -Schema 13 -Matching '파티(파티원)' -PartyRole 'leader'); Pre = @('chance', 'leader'); Expect = '라디오 파티/파티원 · 저장 파티/member/partyState 없음' },
      @{ Name = 'N1 새 꼴 파티 + member'; Cfg = (New-CfgJson -Schema 13 -Matching '파티' -PartyRole 'member'); Pre = @('chance', 'leader'); Expect = '라디오 파티/파티원 · 저장 파티/member/partyState 없음' },
      @{ Name = 'N2 새 꼴 파티 + leader'; Cfg = (New-CfgJson -Schema 13 -Matching '파티' -PartyRole 'leader'); Pre = @('chance', 'member'); Expect = '라디오 파티/파티장 · 저장 파티/leader/partyState 없음' },
      @{ Name = 'RT-H1 우연한 만남 + 숨은 member'; Cfg = (New-CfgJson -Schema 13 -Matching '우연한 만남' -PartyRole 'member'); Pre = @('find', 'leader'); Expect = '라디오 우연/파티원 · 저장 우연한 만남/member/partyState 없음' },
      @{ Name = 'RT-H2 파티찾기 + 숨은 member'; Cfg = (New-CfgJson -Schema 13 -Matching '파티찾기' -PartyRole 'member'); Pre = @('chance', 'leader'); Expect = '라디오 찾기/파티원 · 저장 파티찾기/member/partyState 없음' })
    foreach ($roundTripRow in $roundTripRows) {
      Invoke-Row $roundTripRow.Name $roundTripRow.Expect { Invoke-RoundTripCase -CfgJson $roundTripRow.Cfg -PreMatching $roundTripRow.Pre[0] -PreRole $roundTripRow.Pre[1] }
    }
    Invoke-Row 'RT-catch 해석이 던지면 우연한 만남 + 파티장' '라디오 우연/파티장' {
      Invoke-RoundTripCase -CfgJson (New-CfgJson -Schema 13 -Matching '파티' -PartyRole 'member') -PreMatching 'party' -PreRole 'member' -ThrowingResolve
    }
  }

  # ── 저장 두 갈래 (G8) ──
  $blocker = Get-BundleBlocker @('P0', 'Z', 'ROW', 'C', 'SV')
  if ($blocker) { Assert-Case 'SV2-준비 저장 묶음' ('준비 안 됨: ' + $blocker) '준비됨' }
  else {
    $saveRows = @(
      @{ Name = 'SV2-a dungeons 있음 · partyRole 없음(M10 스키마 12) + 파티원'; Cfg = (New-CfgJson -Matching '파티(파티원)'); Matching = 'party'; Role = 'member'; Detail = $false; Expect = '파티/member/partyState 없음' },
      @{ Name = 'SV2-b dungeons 없음 + 파티원'; Cfg = (New-CfgJson -NoDungeons); Matching = 'party'; Role = 'member'; Detail = $true; Expect = '파티/member/partyState 없음 · selected 허상의 정박지 · profiles 없음' },
      @{ Name = 'SV2-c dungeons 있음 · partyRole 없음 + 파티장'; Cfg = (New-CfgJson -Matching '파티(파티장)'); Matching = 'party'; Role = 'leader'; Detail = $false; Expect = '파티/leader/partyState 없음' },
      @{ Name = 'SV2-c2 dungeons 없음 + 파티장'; Cfg = (New-CfgJson -NoDungeons); Matching = 'party'; Role = 'leader'; Detail = $true; Expect = '파티/leader/partyState 없음 · selected 허상의 정박지 · profiles 없음' },
      @{ Name = 'SV2-d partyRole 있음(스키마 13 leader) + 파티원'; Cfg = (New-CfgJson -Schema 13 -Matching '파티' -PartyRole 'leader'); Matching = 'party'; Role = 'member'; Detail = $false; Expect = '파티/member/partyState 없음' },
      @{ Name = 'SV2-e 우연한 만남 + 숨은 파티원'; Cfg = (New-CfgJson -Matching '우연한 만남'); Matching = 'chance'; Role = 'member'; Detail = $false; Expect = '우연한 만남/member/partyState 없음' })
    foreach ($saveRow in $saveRows) {
      Invoke-Row $saveRow.Name $saveRow.Expect { Invoke-SaveCase -CfgJson $saveRow.Cfg -Matching $saveRow.Matching -Role $saveRow.Role -Detail:$saveRow.Detail }
    }
  }

  # ── 커스텀 불러오기 (G7 · G17 · M8) - ConvertTo 준비는 요구하지 않음(빠지면 행동 행이 잡게) ──
  $blocker = Get-BundleBlocker @('P0', 'Z', 'CU', 'FN:Set-AbyssListRowTexts', 'FN:Add-AbyssCustomListRow', 'FN:Update-AbyssCustomListNumbers',
    'FN:Get-AbyssCustomItemsFromList', 'FN:Get-AbyssListLock', 'FN:Set-AbyssCustomRepeatOnConfig', 'FN:Get-AbyssDifficultyOptions', 'FN:Resolve-AbyssDifficulty')
  if ($blocker) { Assert-Case 'G7-준비 커스텀 불러오기 묶음' ('준비 안 됨: ' + $blocker) '준비됨' }
  else {
    Invoke-Row 'G7-1 옛 파티(파티장) × 2 → 리스트 칸' '칸 파티장,파티장 · 잠금 갱신 1' { Invoke-CustomLoadCase -ItemMatching '파티(파티장)' -Read 'cells' }
    Invoke-Row 'G7-2 → Get-AbyssListLock 고정 매칭(G17 함께)' 'party/파티장/True' { Invoke-CustomLoadCase -ItemMatching '파티(파티장)' -Read 'lock' }
    Invoke-Row 'G7-3 → 저장 items' '저장 파티장,파티장' { Invoke-CustomLoadCase -ItemMatching '파티(파티장)' -Read 'saved' }
    Invoke-Row 'G7-4a 손 편집 파티(파티원) × 2 → 칸 그대로(M8)' '칸 파티(파티원),파티(파티원) · 잠금 갱신 1' { Invoke-CustomLoadCase -ItemMatching '파티(파티원)' -Read 'cells' }
    Invoke-Row 'G7-4b → 저장 그대로' '저장 파티(파티원),파티(파티원)' { Invoke-CustomLoadCase -ItemMatching '파티(파티원)' -Read 'saved' }
    # G7-5 저장돼 있던 난이도(시즌3 - 2026-12-23 사용자 결정): 지금 고를 수 있는 것이면 그대로, 없어진 지옥이나 그 던전에 없는 것은 그 던전의 가장 높은 난이도 - 바꾼 것은 안내 한 줄
    Invoke-Row 'G7-5a 그대로 쓸 수 있는 난이도 → 안 바꿈 · 안내 없음' '난이도 매우 어려움2,입문 · 던전 허상의 정박지,광기의 동굴 · 안내 없음' {
      Invoke-CustomLoadCase -ItemMatching '우연한 만남' -Read 'difficulty' -Difficulties @('매우 어려움2', '입문') }
    Invoke-Row 'G7-5b 지옥1 둘 → 매우 어려움2 · 안내는 한 줄(같은 바꿈은 한 번만 적음)' '난이도 매우 어려움2,매우 어려움2 · 던전 허상의 정박지,광기의 동굴 · 안내 [안내] 어비스 커스텀 항목 2개의 난이도를 지금 고를 수 있는 것으로 바꿨습니다 (지옥1 → 매우 어려움2)' {
      Invoke-CustomLoadCase -ItemMatching '우연한 만남' -Read 'difficulty' -Difficulties @('지옥1', '지옥1') }
    Invoke-Row 'G7-5c 지옥3 · 새 던전에 없는 매우 어려움 → 각각 바꾸고 둘 다 적음' '난이도 매우 어려움2,어려움 · 던전 허상의 정박지,환영의 닻 · 안내 [안내] 어비스 커스텀 항목 2개의 난이도를 지금 고를 수 있는 것으로 바꿨습니다 (지옥3 → 매우 어려움2 · 매우 어려움 → 어려움)' {
      Invoke-CustomLoadCase -ItemMatching '우연한 만남' -Read 'difficulty' -Difficulties @('지옥3', '매우 어려움') -SecondDungeon '환영의 닻' }
  }
  $script:bodyCompleted = $true
} finally {
  if (-not $script:bodyCompleted) {
    'FAIL 본문이 끝까지 돌지 않았습니다 (break · continue · exit 가 행 밖으로 샜거나 오류가 본문을 끊음 - 오류면 아래에 trap 줄이 이어짐)'
    $script:fails++
  }
}

exit $fails
