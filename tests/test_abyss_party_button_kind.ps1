# 어비스 함께하기 하단 버튼 둘째 판독 (2026-12-18 - 이동하기 설계 명세 v6 8.1)
#
# 사고: 1908 창(창 DPI 96) · 150% 창(창 DPI 144)의 함께하기 2버튼('파티 찾기' + '입장하기/이동하기') 배치에서 오른쪽 버튼 왼쪽 위의 'Space' 표지가
#   기존 두 영역($rgEnterButton · $rgPartyEnterBtn)에 들어와 '이동하기' 를 'Space0`동6\기' 로, '입장하기' 를 'Space일장6\기' 로 깨뜨려 함께하기 대기 ·
#   재확정 대기가 시간 초과로 멈췄습니다(오류 세트 5벌 - 던전이미지\어비스\20261218_토글앵커실기\). 이제 첫 판독(자리마다 지금 쓰던 함수 · 영역 · 꼴)이
#   못 맞출 때만 표지를 피한 영역($rgPartyRightBtnText)을 한 번 더 읽고(Get-AbyssPartyButtonKind), 이동 갈래(②)는 캡처 실패가 끼지 않은 회전의
#   판정만 받습니다(Read-AbyssMoveBranchKind - 규칙 15).
# 둘째 사고(2026-12-19 실기 판 2 · 3): 던전에 도착했는데 도착 대기가 180초 시간 초과로 멈췄습니다. 함께하기(1908 창 · 창 DPI 96)는 같은 표지 때문이라 도착 대기에도
#   둘째 판독을 붙였고(옛 두 판독이 모두 못 맞춘 회전만), 혼자하기(1272 창)는 이동하기를 누른 커서가 도착 화면의 넓은 '입장하기' 글자를 덮어서라 판독 직전마다
#   커서를 창 밖으로 뺍니다(설계 보충 1).
# 층:
#   S  소스 단언 - 주석 뺀 사본 · AST (상수 · 판정 함수 · 9자리 원문 · 호출 수 · 혼자하기 판독 그대로 · 계측 · 이동 갈래 판독 함수 꼴 · 혼자하기 도착 대기의 커서 대피)
#   T  판정 함수 진리표 - 진짜 Get-AbyssPartyButtonKind, 판독 셋(Test-PartyDetailScreen · Get-EnterButtonText · Get-GameRegionOcrText)은 차례 대역
#   M  이동 루프 계측 - 함께하기 이동 갈래 본문을 잘라 exit 4 만 표지 예외로 바꿔 점소싱 (규칙 3)
#   C  클릭 결합 - 진짜 Invoke-ClickUntil · 진짜 판독 사슬 · 진짜 실패 등록, 공용 판독 하나만 대역 (⑤⑥ · ⑦⑧ 호출문은 소스 그대로)
#   W  이동 갈래 판독 함수 - 진짜 Read-AbyssMoveBranchKind (동결 · 탐침 뒤 회전 · 같은 회전 복구 · 판독 전 마감 · 창 좌표 throw)
#   D  함께하기 도착 대기 - 소스의 도착 대기 문장 그대로 · 진짜 Wait-ForScreen · 진짜 판독 사슬, 공용 판독 하나만 대역
#   E  혼자하기 도착 대기 - 소스의 두 문장(클릭 0회 throw if · 도착 대기) 그대로 · 진짜 Wait-ForScreen, 대피는 커서 가림과 양보 시간만 흉내 낸 대역
#   LM 파티장의 시작 화면 판독 (구현 단위 ⑥d - 2026-12, 명세 8.3) - LM8 = 진짜 Read-AbyssLeaderStartScreen 혼자 / LM6 · LM7 = 본류의 시작 판독 갈래부터 입장 방식 탭
#      클릭까지 소스 그대로(exit 만 표지 예외) · 진짜 Invoke-ClickUntil · 진짜 제목 판독 사슬, 공용 판독 · 선택 화면 판정 · 클릭만 대역
#   R  그림 재생 - 개발 PC. 그림 56장을 워커 캡처 본문 그대로(화면 취득 한 줄만 그림 복사) · 진짜 판독으로 세 차례(party · base · party-base) 판정하고,
#      모든 그림에서 도착 조건의 옛 값(시험 안 고정)과 새 값(소스에서 자른 조건)을 견줍니다.
#      재생 전제(바꿀 자리 · 적재 글 전체의 화면 취득 0)가 깨지면 그 행 FAIL 뒤 적재 전에 SKIP, 던전이미지 루트가 없으면 SKIP,
#      루트가 있는데 그림이 없으면 FAIL, 한국어 OCR 엔진이 없으면 그 단만 SKIP
# 규칙 9: 같은 모델 안의 확인입니다 - 근거는 실기 판(1908 · 150% 창)이고, R 은 저장된 그림의 재현입니다.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$root = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $root 'mabinogi_run_once.ps1'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
Add-Type -AssemblyName System.Drawing
$fails = 0
function Check-Equal {
  # 대소문자 구분 비교 (-ceq) - 문구 바이트 단언이 대소문자 차이를 삼키지 않게
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -ceq "$Expected") { "OK   ${Name}: $Actual" }
  else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }
}
function Invoke-Safe {
  # 단언 식이 모양 다름으로 예외를 내도 시험 전체가 멈추지 않게 - 그 단언만 실패로 셉니다
  param([scriptblock]$Block)
  try { return (& $Block) } catch { return "<모양 다름: $($_.Exception.Message)>" }
}
function Get-SpacedText {
  # 공백 묶음을 한 칸으로
  param([string]$Text)
  return (($Text -replace '\s+', ' ').Trim())
}
function Get-NormalizedCode {
  # 주석 빼기 → 줄 잇기(` + 줄바꿈) 제거 → 공백 정규화
  param([string]$Text)
  $code = Remove-SourceComments -Text $Text
  $code = $code -replace '`\r?\n', ' '
  return (Get-SpacedText $code)
}
function Find-AstNodes {
  # 형 이름으로 하위 노드를 찾습니다 (중첩 포함, 자기 자신 포함)
  param($Root, [string]$TypeName)
  if ($null -eq $Root) { return @() }
  return @($Root.FindAll({ $true }, $true) | Where-Object { $_.GetType().Name -eq $TypeName })
}
function Find-CommandAsts {
  param($Root, [string]$Name)
  return @(Find-AstNodes -Root $Root -TypeName 'CommandAst' | Where-Object { $_.GetCommandName() -eq $Name })
}
function Get-CommandArgumentAst {
  # -Name 다음 요소(또는 -Name:값) - 없으면 $null
  param($CommandAst, [string]$ParameterName)
  $elements = @($CommandAst.CommandElements)
  for ($index = 0; $index -lt $elements.Count; $index++) {
    $element = $elements[$index]
    if (($element -is [System.Management.Automation.Language.CommandParameterAst]) -and ($element.ParameterName -eq $ParameterName)) {
      if ($null -ne $element.Argument) { return $element.Argument }
      if ($index + 1 -lt $elements.Count) { return $elements[$index + 1] }
      return $null
    }
  }
  return $null
}
function Get-StatementTexts {
  # 문장마다 주석 뺀 · 공백 정규화 글을 ' ;; ' 로 이음
  param($StatementBlock)
  return (@($StatementBlock.Statements | ForEach-Object { Get-NormalizedCode $_.Extent.Text }) -join ' ;; ')
}
function Get-IfShape {
  # if 문 모양: 절마다 '조건 => 본문 문장' 을 ' || ' 로 잇고, else 가 있으면 'else => …'
  param($IfAst)
  $parts = @($IfAst.Clauses | ForEach-Object { '{0} => {1}' -f (Get-NormalizedCode $_.Item1.Extent.Text), (Get-StatementTexts $_.Item2) })
  if ($IfAst.ElseClause) { $parts += ('else => {0}' -f (Get-StatementTexts $IfAst.ElseClause)) }
  return ($parts -join ' || ')
}
function New-StringList {
  param([string[]]$Items = @())
  $list = New-Object System.Collections.Generic.List[string]
  foreach ($item in $Items) { $list.Add($item) }
  return , $list
}
function Join-Ordinal {
  # 순서 고정(서수 비교)으로 고유값을 잇습니다 - 문화권 정렬이 '-' 를 건너뛰는 차이를 피함
  param([string[]]$Items, [string]$Separator = ',')
  $unique = [string[]]@($Items | Select-Object -Unique)
  [Array]::Sort($unique, [StringComparer]::Ordinal)
  return ($unique -join $Separator)
}

# ── 소스: 한 번 파싱해 함수 · 상수를 그대로 씁니다 (사본 금지) ──
$workerText = [IO.File]::ReadAllText($workerPath)
$workerTokens = $null; $workerParseErrors = $null
$workerAst = [System.Management.Automation.Language.Parser]::ParseInput($workerText, [ref]$workerTokens, [ref]$workerParseErrors)
if ($workerParseErrors.Count -gt 0) { "FAIL 워커 파싱 오류 $($workerParseErrors.Count)건 - 첫 오류: $($workerParseErrors[0].Message)"; exit 1 }
$functionAsts = @{}
$functionDefinitionCounts = @{}
foreach ($functionAst in $workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
  $functionDefinitionCounts[$functionAst.Name] = 1 + [int]$functionDefinitionCounts[$functionAst.Name]
  if (-not $functionAsts.ContainsKey($functionAst.Name)) { $functionAsts[$functionAst.Name] = $functionAst }   # 같은 이름이면 첫 정의
}
function Get-WorkerFunctionText {
  param([string]$Name)
  if (-not $functionAsts.ContainsKey($Name)) { throw "워커에서 함수를 찾지 못했습니다: $Name" }
  return [string]$functionAsts[$Name].Extent.Text
}
$workerCommandAsts = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true))

# 상수: 소스 최상위 대입문을 그대로 실행 (config 미정의 → 기본값)
$config = $null
function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }
function Get-ConfigInteger { param([object]$Root, [string[]]$Path, $Default, $Minimum, $Maximum) return $Default }
$constantAssignments = @{}
foreach ($constantName in @('$referenceWidth', '$referenceHeight', '$rgClearExit', '$rgEnterButton', '$rgPartyEnterBtn', '$rgPartyRightBtnText', '$ptPartyEnter', '$ptPartyFind', '$ptEnter', '$timeoutTravel')) {
  $sourceAssignments = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq $constantName) })
  if ($sourceAssignments.Count -ne 1) { "FAIL 셋업: 워커 최상위의 $constantName 대입문이 1곳이 아닙니다 ($($sourceAssignments.Count)곳)"; exit 1 }
  $constantAssignments[$constantName] = $sourceAssignments[0]
  Invoke-Expression $sourceAssignments[0].Extent.Text
}

# 함께하기 갈래 if 문: `if ($dungeonMode -eq 'party') { … } else { … }` (else = 혼자하기)
$partyIfs = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ($node.Clauses.Count -eq 1) -and ($node.Clauses[0].Item1.Extent.Text -eq "`$dungeonMode -eq 'party'") -and ($null -ne $node.ElseClause) }, $true))
if ($partyIfs.Count -ne 1) { "FAIL 셋업: 함께하기 갈래 if 문(else 있음)이 1곳이 아닙니다 ($($partyIfs.Count)곳)"; exit 1 }
$partyBody = $partyIfs[0].Clauses[0].Item2
$soloBody = $partyIfs[0].ElseClause
$moveIfs = @(Find-AstNodes -Root $partyBody -TypeName 'IfStatementAst' | Where-Object { $_.Clauses[0].Item1.Extent.Text -eq "(Read-AbyssMoveBranchKind -Game `$game) -eq 'move'" })
if ($moveIfs.Count -ne 1) { "FAIL 셋업: 함께하기 이동 갈래 if 문(조건 (Read-AbyssMoveBranchKind -Game `$game) -eq 'move')이 1곳이 아닙니다 ($($moveIfs.Count)곳)"; exit 1 }
$moveStatements = @($moveIfs[0].Clauses[0].Item2.Statements)

# ── S. 소스 단언 (주석 뺀 사본 · AST) ──
Check-Equal 'S1 둘째 판독 영역 $rgPartyRightBtnText: 최상위 대입 1곳 · Get-ConfigValue 를 거치지 않는 스크립트 상수(coordsVersion 무관) · 계약값 - 바꾸면 그림 재생(R) 재측정' `
  $constantAssignments['$rgPartyRightBtnText'].Right.Extent.Text '@(1005, 630, 195, 48)'

$kindAst = $functionAsts['Get-AbyssPartyButtonKind']
$kindParamText = Remove-SourceComments -Text $kindAst.Body.ParamBlock.Extent.Text
Check-Equal 'S2 판정 함수 param: -First 는 ValidateSet 세 값 · Mandatory 없음' `
  ('{0}/{1}' -f ($kindParamText -match "\[ValidateSet\('party', 'base', 'party-base'\)\]\[string\]\`$First"), ($kindParamText -match 'Mandatory')) 'True/False'
# 2026-12-27 '다른 창' 설계 나21: 본문이 고리 하나로 감싸였습니다 - 판독들 사이에 다른 창이 걷히기를 기다렸으면 앞 판독은 기다리기 앞의 화면이라 처음부터 다시 읽습니다
#   (자기를 다시 부르지 않습니다 - S6 의 호출 수 9 그대로)
$kindBodyStatements = @($kindAst.Body.EndBlock.Statements)
Check-Equal 'S2 판정 함수 본문 = 고리 하나' (Invoke-Safe { '{0}|{1}|{2}' -f $kindBodyStatements.Count, $kindBodyStatements[0].GetType().Name, $kindBodyStatements[0].Condition.Extent.Text }) '1|WhileStatementAst|$true'
$kindStatements = @(Invoke-Safe { $kindBodyStatements[0].Body.Statements })
Check-Equal 'S2 고리의 첫 두 문장 = 그 바퀴를 시작할 때의 판독 번호 · 끊김 번호' (Invoke-Safe { @(0, 1 | ForEach-Object { Get-NormalizedCode $kindStatements[$_].Extent.Text }) -join ' ;; ' }) `
  '$entrySerial = $script:captureFailSerial ;; $entryLossSerial = $script:captureLossSerial'
Check-Equal 'S2 첫 판독 둘 (자리마다 지금 쓰던 함수 · 꼴 · party 먼저 · 단락 평가)' `
  (Invoke-Safe { (Get-IfShape $kindStatements[2]) + ' ## ' + (Get-IfShape $kindStatements[3]) }) `
  ("(`$First -ne 'base') -and (Test-PartyDetailScreen -Game `$Game) => `$script:abyssPartyButtonSecondHitKey = '' ;; return 'enter' ## " +
    "(`$First -ne 'party') -and ((Get-EnterButtonText -Game `$Game) -match '이동|동하') => `$script:abyssPartyButtonSecondHitKey = '' ;; return 'move'")
foreach ($gateCase in @(@('첫 판독 뒤 · 둘째 판독 앞', 4), @('둘째 판독 뒤 · 꼴을 보기 앞', 7))) {
  Check-Equal "S2 게이트 ($($gateCase[0])): 실패 중이거나 끊김 번호가 바뀌었으면 키 비움 → 빈 반환, 판독 번호만 바뀌었으면(기다림만 낌) 처음부터 다시" `
    (Invoke-Safe { (Get-IfShape $kindStatements[$gateCase[1]]) + ' ## ' + (Get-IfShape $kindStatements[$gateCase[1] + 1]) }) `
    ("`$script:screenCaptureFailing -or (`$script:captureLossSerial -ne `$entryLossSerial) => `$script:abyssPartyButtonSecondHitKey = '' ;; return '' ## " +
      "`$script:captureFailSerial -ne `$entrySerial => continue")
}
Check-Equal 'S2 공용 판독 호출 1곳' @(Find-CommandAsts -Root $kindAst -Name 'Get-GameRegionOcrText').Count 1
Check-Equal 'S2 둘째 판독 대입 (영역 $rgPartyRightBtnText · 배율 4 · 한국어 엔진 · 공백 제거)' (Invoke-Safe { Get-NormalizedCode $kindStatements[6].Extent.Text }) `
  "`$secondText = (Get-GameRegionOcrText -Game `$Game -ReferenceX `$rgPartyRightBtnText[0] -ReferenceY `$rgPartyRightBtnText[1] -RegionWidth `$rgPartyRightBtnText[2] -RegionHeight `$rgPartyRightBtnText[3] -Scale 4 -Engine `$ocrKoreanEngine) -replace '\s', ''"
$patternIfs = @(Find-AstNodes -Root $kindAst -TypeName 'IfStatementAst' | Where-Object { (Get-NormalizedCode $_.Clauses[0].Item1.Extent.Text) -eq "`$secondText -match '입장하기|장하기'" })
Check-Equal 'S2 둘째 판독 꼴: 좁은 꼴 둘 · 입장 먼저 · else 없음' ('{0}|{1}' -f $patternIfs.Count, (Invoke-Safe { Get-IfShape $patternIfs[0] })) `
  "1|`$secondText -match '입장하기|장하기' => `$secondKind = 'enter' || `$secondText -match '이동하기|동하기' => `$secondKind = 'move'"
$kindLogCalls = @(Find-CommandAsts -Root $kindAst -Name 'Write-RunLog')
Check-Equal 'S2 [진단] 줄 1곳 · 문구' ('{0}|{1}' -f $kindLogCalls.Count, (Invoke-Safe { Get-NormalizedCode $kindLogCalls[0].Extent.Text })) `
  '1|Write-RunLog "[진단] 함께하기 하단 버튼 둘째 판독 적중 - $Site ''$kindLabel'' (둘째 판독 ''$secondText'')"'

# S3 함께하기 절 안 호출 수 (HEAD: Get-EnterButtonText 3 · Test-PartyDetailScreen 8 · 팝업 3 · 대기 4)
$partyCommandCounts = foreach ($commandName in @('Get-AbyssPartyButtonKind', 'Read-AbyssMoveBranchKind', 'Get-EnterButtonText', 'Test-PartyDetailScreen', 'Test-DetailScreen', 'Test-AbyssPartyNeededPopup', 'Wait-ForScreen')) {
  '{0}={1}' -f $commandName, @(Find-CommandAsts -Root $partyBody -Name $commandName).Count
}
Check-Equal 'S3 함께하기 절 안 호출 수 (판정 8 · 이동 갈래 판독 1 · 기존 판독 0 · 파티 판독 1(도착 대기) · 혼자 상세 1(도착 대기) · 팝업 3 · 대기 4 - ② 가 대기를 더하지 않음)' `
  ($partyCommandCounts -join ' ') 'Get-AbyssPartyButtonKind=8 Read-AbyssMoveBranchKind=1 Get-EnterButtonText=0 Test-PartyDetailScreen=1 Test-DetailScreen=1 Test-AbyssPartyNeededPopup=3 Wait-ForScreen=4'
function Get-CallByArgument {
  param($Calls, [string]$ParameterName, [string]$ArgumentText)
  return @($Calls | Where-Object { $argumentAst = Get-CommandArgumentAst $_ $ParameterName; $argumentAst -and ($argumentAst.Extent.Text -eq $ArgumentText) })
}
$partyWaitCalls = @(Find-CommandAsts -Root $partyBody -Name 'Wait-ForScreen')
$partyClickCalls = @(Find-CommandAsts -Root $partyBody -Name 'Invoke-ClickUntil')
$firstWaitCalls = Get-CallByArgument $partyWaitCalls 'Description' "'함께하기 화면(입장하기/이동하기 버튼)'"
$arriveWaitCalls = Get-CallByArgument $partyWaitCalls 'Description' "'던전 도착(상세 화면)'"
$reconfirmWaitCalls = Get-CallByArgument $partyWaitCalls 'Description' "'함께하기 화면(입장하기 버튼)'"
$enterCalls = Get-CallByArgument $partyClickCalls 'Point' '$ptPartyEnter'
$findCalls = Get-CallByArgument $partyClickCalls 'Point' '$ptPartyFind'
Check-Equal 'S3 ① 첫 대기 원문' ('{0}|{1}' -f $firstWaitCalls.Count, (Invoke-Safe { Get-NormalizedCode $firstWaitCalls[0].Extent.Text })) `
  "1|Wait-ForScreen -Game `$game -TimeoutSeconds 10 -Description '함께하기 화면(입장하기/이동하기 버튼)' -Condition { (Get-AbyssPartyButtonKind -Game `$game -First party-base -Site '첫 대기') -ne '' }"
Check-Equal 'S3 ② 이동 갈래 if: 조건 1곳 · 본문 첫 문장 = 이동하기 클릭 로그' (Invoke-Safe { Get-NormalizedCode $moveStatements[0].Extent.Text }) "Write-RunLog '[어비스] 이동하기 클릭 - 던전까지 자동 이동'"
$moveLoopKindIfs = @(Find-AstNodes -Root $moveIfs[0].Clauses[0].Item2 -TypeName 'IfStatementAst' | Where-Object { (Get-NormalizedCode $_.Clauses[0].Item1.Extent.Text) -like '(Get-AbyssPartyButtonKind *' })
Check-Equal 'S3 ③ 이동 루프 판정 조건 (첫 전송 뒤 자리 이름 바꿈)' ('{0}|{1}' -f $moveLoopKindIfs.Count, (Invoke-Safe { Get-NormalizedCode $moveLoopKindIfs[0].Clauses[0].Item1.Extent.Text })) `
  "1|(Get-AbyssPartyButtonKind -Game `$game -First base -Site `$(if (`$moveClicked) { '이동 루프 전송 뒤' } else { '이동 루프' })) -eq 'move'"
Check-Equal 'S3 ⑨ 도착 대기 원문 (옛 두 판독 먼저 → 그 회전에 새 실패가 있으면 거짓 → 둘째 판독)' ('{0}|{1}' -f $arriveWaitCalls.Count, (Invoke-Safe { Get-NormalizedCode $arriveWaitCalls[0].Extent.Text })) `
  ("1|Wait-ForScreen -Game `$game -TimeoutSeconds `$timeoutTravel -Description '던전 도착(상세 화면)' -Condition { `$arriveSerial = `$script:captureFailSerial " +
    "if ((Test-PartyDetailScreen -Game `$game) -or (Test-DetailScreen -Game `$game)) { return `$true } if (`$script:captureFailSerial -ne `$arriveSerial) { return `$false } " +
    "(Get-AbyssPartyButtonKind -Game `$game -First party -Site '도착 대기') -eq 'enter' }")
Check-Equal 'S3 ④ 재확정 대기 원문' ('{0}|{1}' -f $reconfirmWaitCalls.Count, (Invoke-Safe { Get-NormalizedCode $reconfirmWaitCalls[0].Extent.Text })) `
  "1|Wait-ForScreen -Game `$game -TimeoutSeconds 10 -Description '함께하기 화면(입장하기 버튼)' -Condition { (Get-AbyssPartyButtonKind -Game `$game -First party -Site '재확정 대기') -eq 'enter' }"
Check-Equal 'S3 ⑤⑥ 우연한 만남 입장 클릭 원문 (종료 조건 넷째 줄까지 · 재클릭 조건)' ('{0}|{1}' -f $enterCalls.Count, (Invoke-Safe { Get-NormalizedCode $enterCalls[0].Extent.Text })) `
  ("1|Invoke-ClickUntil -Game `$game -Point `$ptPartyEnter -Description '입장하기 클릭 확인(상세 화면 종료)' -TimeoutSeconds 30 -Condition { " +
    "`$popupSerial = `$script:captureFailSerial `$popupShown = Test-AbyssPartyNeededPopup -Game `$game if (`$script:captureFailSerial -ne `$popupSerial) { return `$false } " +
    "`$popupShown -or ((Get-AbyssPartyButtonKind -Game `$game -First party -Site '우연한 만남 입장 클릭') -ne 'enter') } " +
    "-SourceCondition { `$enterSerial = `$script:captureFailSerial (-not (Get-AbyssOtherDetailName -Game `$game)) -and ((Get-AbyssPartyButtonKind -Game `$game -First party -Site '우연한 만남 입장 클릭') -eq 'enter') -and -not (Test-AbyssPartyNeededPopup -Game `$game) -and (`$script:captureFailSerial -eq `$enterSerial) }")
Check-Equal 'S3 ⑦⑧ 파티 찾기 클릭 원문' ('{0}|{1}' -f $findCalls.Count, (Invoke-Safe { Get-NormalizedCode $findCalls[0].Extent.Text })) `
  ("1|Invoke-ClickUntil -Game `$game -Point `$ptPartyFind -Description '파티 찾기 클릭 확인(상세 화면 종료)' -TimeoutSeconds 30 " +
    "-Condition { (Get-AbyssPartyButtonKind -Game `$game -First party -Site '파티 찾기 클릭') -ne 'enter' } " +
    "-SourceCondition { `$enterSerial = `$script:captureFailSerial (-not (Get-AbyssOtherDetailName -Game `$game)) -and ((Get-AbyssPartyButtonKind -Game `$game -First party -Site '파티 찾기 클릭') -eq 'enter') -and (`$script:captureFailSerial -eq `$enterSerial) }")
Check-Equal 'S4 혼자하기 절: Get-EnterButtonText 3곳 · Get-AbyssPartyButtonKind 0곳 (결정 ② - 혼자하기 판독은 그대로)' `
  ('{0}/{1}' -f @(Find-CommandAsts -Root $soloBody -Name 'Get-EnterButtonText').Count, @(Find-CommandAsts -Root $soloBody -Name 'Get-AbyssPartyButtonKind').Count) '3/0'

# S5 D 계측 (파일 전용 [진단] 한 줄)
$moveStatementTexts = @($moveStatements | ForEach-Object { Get-NormalizedCode $_.Extent.Text })
Check-Equal 'S5 계측 세 줄이 이동하기 클릭 로그 바로 다음 세 문장' (Invoke-Safe { $moveStatementTexts[1..3] -join ' ;; ' }) `
  "`$moveLoopTimer = [System.Diagnostics.Stopwatch]::StartNew() ;; `$moveClickSent = 0 ;; `$moveLoopEnd = '마감'"
$moveWhileIndexes = @(for ($statementIndex = 0; $statementIndex -lt $moveStatements.Count; $statementIndex++) { if ($moveStatements[$statementIndex] -is [System.Management.Automation.Language.WhileStatementAst]) { $statementIndex } })
if ($moveWhileIndexes.Count -ne 1) { "FAIL 셋업: 이동 갈래 본문의 while 문이 1곳이 아닙니다 ($($moveWhileIndexes.Count)곳)"; exit 1 }
$moveWhileIndex = $moveWhileIndexes[0]
Check-Equal 'S5 계측 줄은 이동 루프 바로 뒤 · 그다음 문장이 클릭 0회 throw if' `
  (Invoke-Safe { '{0}|{1}' -f $moveStatementTexts[$moveWhileIndex + 1], (Get-NormalizedCode $moveStatements[$moveWhileIndex + 2].Clauses[0].Item1.Extent.Text) }) `
  ("Write-RunLog ('[진단] 함께하기 이동 루프 끝 - {0} · {1}초 · 클릭 전송 {2}회' -f `$moveLoopEnd, `$moveLoopTimer.Elapsed.TotalSeconds.ToString('F1', [System.Globalization.CultureInfo]::InvariantCulture), `$moveClickSent)|-not `$moveClicked")
# 도착 대기 문장의 자리 (구현 리뷰 43): 원문(S3 ⑨)과 행동(D)은 그 문장이 어디에 있는지 보지 않습니다 - 탭 클릭 뒤로 옮겨도 통과하므로 차례를 따로 고정합니다
Check-Equal 'S5 클릭 0회 throw if 다음 차례: 도착 대기(D 가 돌리는 그 문장) → 도착 로그 → 전면화 → 함께하기 탭 클릭' `
  (Invoke-Safe { '{0} ;; {1}' -f [object]::ReferenceEquals($moveStatements[$moveWhileIndex + 3].PipelineElements[0], $arriveWaitCalls[0]), (@(4, 5, 6 | ForEach-Object { $moveStatementTexts[$moveWhileIndex + $_] }) -join ' ;; ') }) `
  "True ;; Write-RunLog '[어비스] 던전 도착 - 상세 화면 다시 열림' ;; Focus-Game -Game `$game ;; Click-GamePoint -Game `$game -ReferenceX `$ptPartyTab[0] -ReferenceY `$ptPartyTab[1]"
$clickSentIfs = @(Find-AstNodes -Root $moveStatements[$moveWhileIndex].Body -TypeName 'IfStatementAst' | Where-Object { $_.Clauses[0].Item1.Extent.Text -eq '$script:lastClickPerformed' })
Check-Equal 'S5 이동 루프 안 전송 확인 if 1곳 · 그 본문 문장에 $moveClickSent++' `
  ('{0}|{1}' -f $clickSentIfs.Count, (Invoke-Safe { @($clickSentIfs[0].Clauses[0].Item2.Statements | Where-Object { (Get-NormalizedCode $_.Extent.Text) -eq '$moveClickSent++' }).Count })) '1|1'
$moveBodyCode = Get-NormalizedCode $moveIfs[0].Clauses[0].Item2.Extent.Text
Check-Equal 'S5 $moveClickSent++ 는 갈래 본문 전체에 1곳 · 소멸 2연속 break 줄 1곳' `
  ('{0}/{1}' -f [regex]::Matches($moveBodyCode, [regex]::Escape('$moveClickSent++')).Count, [regex]::Matches($moveBodyCode, [regex]::Escape("if (`$goneCount -ge 2 -and `$moveClicked) { `$moveLoopEnd = '소멸 2연속'; break }")).Count) '1/1'

# S6 워커 전체의 판정 함수 호출 (함께하기 절 8 + 이동 갈래 판독 함수 1)
$allKindCalls = @($workerCommandAsts | Where-Object { $_.GetCommandName() -eq 'Get-AbyssPartyButtonKind' })
$firstArgumentValues = @($allKindCalls | ForEach-Object {
    $firstArgument = Get-CommandArgumentAst $_ 'First'
    if ($firstArgument -is [System.Management.Automation.Language.StringConstantExpressionAst]) { $firstArgument.Value } else { '<식 또는 없음>' }
  })
$badSiteCalls = @($allKindCalls | Where-Object {
    $siteArgument = Get-CommandArgumentAst $_ 'Site'
    if ($siteArgument -is [System.Management.Automation.Language.StringConstantExpressionAst]) { [string]::IsNullOrEmpty($siteArgument.Value) }
    elseif ($siteArgument -is [System.Management.Automation.Language.SubExpressionAst]) {
      $innerStrings = @(Find-AstNodes -Root $siteArgument -TypeName 'StringConstantExpressionAst')
      -not (($innerStrings.Count -eq 2) -and (@($innerStrings | Where-Object { [string]::IsNullOrEmpty($_.Value) }).Count -eq 0))
    } else { $true }
  })
Check-Equal 'S6 워커 전체 판정 함수 호출 9 · -First 는 세 값 글자 그대로 · -Site 빈 글 없음(③ 은 하위식 안 글자 둘)' `
  ('{0}|{1}|{2}' -f $allKindCalls.Count, (Join-Ordinal $firstArgumentValues), $badSiteCalls.Count) '9|base,party,party-base|0'
Check-Equal 'S6 정의 수 (판정 함수 · 이동 갈래 판독 함수) · 이동 갈래 판독 호출 수' `
  ('{0}/{1}/{2}' -f $functionDefinitionCounts['Get-AbyssPartyButtonKind'], $functionDefinitionCounts['Read-AbyssMoveBranchKind'], @($workerCommandAsts | Where-Object { $_.GetCommandName() -eq 'Read-AbyssMoveBranchKind' }).Count) '1/1/1'

# S7 이동 갈래 판독 함수 꼴 (v6)
$readAst = $functionAsts['Read-AbyssMoveBranchKind']
$timeoutThrowText = "throw '함께하기 하단 버튼 판독(이동 갈래) 대기 시간이 초과됐습니다.'"
$freezeDeadlineText = '(Get-Date) -ge (Get-FreezeAdjustedDeadline -Deadline ([ref]$deadline) -SeenYieldMs ([ref]$seenYieldMs) -SeenCaptureFailMs ([ref]$seenFailMs))'
Check-Equal 'S7 부르는 명령은 정확히 일곱 가지 (입력 · 전면화 · 커서 대피 · 양보 · Wait-ForScreen · Get-YieldAdjustedDeadline 단독 없음)' `
  (Join-Ordinal @(Find-AstNodes -Root $readAst -TypeName 'CommandAst' | ForEach-Object { $_.GetCommandName() })) `
  'Get-AbyssPartyButtonKind,Get-CaptureFailTotalMs,Get-Date,Get-FreezeAdjustedDeadline,Start-Sleep,Test-CaptureRecovered,Test-SafeStopDuringCaptureFail'
$readWhiles = @(Find-AstNodes -Root $readAst -TypeName 'WhileStatementAst')
$readLoopStatements = @(Invoke-Safe { $readWhiles[0].Body.Statements })
Check-Equal 'S7 while 1곳 · 조건 $true · 본문 6문장' ('{0}|{1}|{2}' -f $readWhiles.Count, (Invoke-Safe { $readWhiles[0].Condition.Extent.Text }), $readLoopStatements.Count) '1|$true|6'
Check-Equal 'S7 ⓐ 서두 동결: 안전 검사 → 400ms → 복구 탐침 → 표식 → continue' (Invoke-Safe { Get-IfShape $readLoopStatements[0] }) `
  '$script:screenCaptureFailing => Test-SafeStopDuringCaptureFail ;; Start-Sleep -Milliseconds 400 ;; [void](Test-CaptureRecovered -Game $Game) ;; $probeRecovered = -not $script:screenCaptureFailing ;; continue'
Check-Equal 'S7 ⓑ 탐침이 되살린 다음 회전: 표식 거짓 → 조정 마감 → 400ms → continue (판독 없음)' (Invoke-Safe { Get-IfShape $readLoopStatements[1] }) `
  ('$probeRecovered => $probeRecovered = $false ;; if (' + $freezeDeadlineText + ') { ' + $timeoutThrowText + ' } ;; Start-Sleep -Milliseconds 400 ;; continue')
Check-Equal 'S7 ⓒ 판독 전 조정 마감 (본문 = 문구 throw 하나)' (Invoke-Safe { Get-IfShape $readLoopStatements[2] }) ($freezeDeadlineText + ' => ' + $timeoutThrowText)
Check-Equal 'S7 ⓓ 회전 일련번호' (Invoke-Safe { Get-NormalizedCode $readLoopStatements[3].Extent.Text }) '$turnSerial = $script:captureFailSerial'
Check-Equal 'S7 ⓕ 판정 받기: 실패 없던 회전만 반환 · 같은 회전 복구는 400ms (마감 검사 없음)' (Invoke-Safe { Get-IfShape $readLoopStatements[5] }) `
  '-not $script:screenCaptureFailing => if ($script:captureFailSerial -eq $turnSerial) { return $kind } ;; Start-Sleep -Milliseconds 400'
$readCode = Get-NormalizedCode $readAst.Extent.Text
Check-Equal 'S7 개수: 조정 마감 2 · AddSeconds 1(시작 마감 - 되돌림 0) · 문구 throw 2 · return 1 · continue 3 · 판정 호출 1' `
  ('{0}/{1}/{2}/{3}/{4}/{5}' -f @(Find-CommandAsts -Root $readAst -Name 'Get-FreezeAdjustedDeadline').Count, [regex]::Matches($readCode, '\.AddSeconds\(').Count,
    @(Find-AstNodes -Root $readAst -TypeName 'ThrowStatementAst' | Where-Object { $_.Pipeline }).Count, @(Find-AstNodes -Root $readAst -TypeName 'ReturnStatementAst').Count,
    @(Find-AstNodes -Root $readAst -TypeName 'ContinueStatementAst').Count, [regex]::Matches($readCode, [regex]::Escape("Get-AbyssPartyButtonKind -Game `$Game -First party-base -Site '이동 갈래'")).Count) '2/1/2/1/3/1'
# (문구 throw 2곳의 글은 ⓑ · ⓒ 가 원문으로, 개수는 위 행이 고정 - '모두 시간 초과 문구' 행은 그 진부분집합이라 뺌, 구현 리뷰 1차 반영)
$readTry = $readLoopStatements[4]
$ourCatchCondition = Invoke-Safe { Get-NormalizedCode $readTry.CatchClauses[0].Body.Statements[0].Clauses[0].Item1.Extent.Text }
Check-Equal 'S7 ⓔ try: 본문 = 판독 대입 한 문장 · catch 1절(형 없음) · catch 본문 = if (조건) { throw } → continue · finally 없음' `
  (Invoke-Safe {
      $catchStatements = @($readTry.CatchClauses[0].Body.Statements)
      'try {0} || catch[{1}/{2}/{3}] {4} ;; {5} || finally {6}' -f (Get-StatementTexts $readTry.Body), $readTry.CatchClauses.Count, $readTry.CatchClauses[0].CatchTypes.Count, $catchStatements.Count,
        (Get-NormalizedCode $catchStatements[0].Extent.Text).Replace($ourCatchCondition, '<조건>'), (Get-NormalizedCode $catchStatements[1].Extent.Text), [bool]$readTry.Finally
    }) "try `$kind = Get-AbyssPartyButtonKind -Game `$Game -First party-base -Site '이동 갈래' || catch[1/0/2] if (<조건>) { throw } ;; continue || finally False"
$precedentIfs = @(Find-AstNodes -Root $functionAsts['Read-AbyssChanceToggle'] -TypeName 'CatchClauseAst' | ForEach-Object { $_.Body.Statements[0] } |
    Where-Object { ($_ -is [System.Management.Automation.Language.IfStatementAst]) -and ($_.Clauses[0].Item1.Extent.Text -match 'gameWindowGone') })
$precedentCondition = Invoke-Safe { Get-NormalizedCode $precedentIfs[0].Clauses[0].Item1.Extent.Text }
Check-Equal 'S7 선례(Read-AbyssChanceToggle) 제한 catch 조건 1곳 · $roundSerial 1회' ('{0}/{1}' -f $precedentIfs.Count, [regex]::Matches($precedentCondition, '\$roundSerial\b').Count) '1/1'
Check-Equal 'S7 제한 catch 조건 = 선례 조건에서 $roundSerial 만 $turnSerial 로 (플래그 · 이번 판독 등록 · 원인 · 두 문구)' $ourCatchCondition $precedentCondition.Replace('$roundSerial', '$turnSerial')

# S8 혼자하기 도착 대기 (2026-12-19 설계 보충 1): 판독 직전마다 커서를 창 밖으로 - 캡처 실패 중에는 대피만 건너뛰고 판독은 합니다
$soloMoveIfs = @(Find-AstNodes -Root $soloBody -TypeName 'IfStatementAst' | Where-Object {
    ($_.Clauses[0].Item1.Extent.Text -eq "(Get-EnterButtonText -Game `$game) -match '이동|동하'") -and (@($_.Clauses[0].Item2.Statements | Where-Object { $_ -is [System.Management.Automation.Language.WhileStatementAst] }).Count -eq 1) })
if ($soloMoveIfs.Count -ne 1) { "FAIL 셋업: 혼자하기 이동 갈래 if 문(본문에 이동 루프)이 1곳이 아닙니다 ($($soloMoveIfs.Count)곳)"; exit 1 }
$soloMoveStatements = @($soloMoveIfs[0].Clauses[0].Item2.Statements)
$soloWhileIndex = @(for ($statementIndex = 0; $statementIndex -lt $soloMoveStatements.Count; $statementIndex++) { if ($soloMoveStatements[$statementIndex] -is [System.Management.Automation.Language.WhileStatementAst]) { $statementIndex } })[0]
Check-Equal 'S8 혼자하기 이동 갈래 차례: 이동 루프 → 클릭 0회 throw if → 도착 대기(조건 = 실패 중이 아니면 대피(출력은 버림) → 판독) → 도착 로그' `
  (Invoke-Safe { (@($soloWhileIndex + 1; $soloWhileIndex + 2; $soloWhileIndex + 3) | ForEach-Object { Get-NormalizedCode $soloMoveStatements[$_].Extent.Text }) -join ' ;; ' }) `
  ("if (-not `$moveClicked) { throw `"'이동하기' 클릭을 한 번도 보내지 못했습니다 (커서 확인 실패/판독 불안정) - 도착 대기를 시작하지 않고 중단합니다.`" } ;; " +
    "Wait-ForScreen -Game `$game -TimeoutSeconds `$timeoutTravel -Description '던전 도착(상세 화면의 입장하기 버튼)' -Condition { " +
    "if (-not `$script:screenCaptureFailing) { Move-CursorOutsideGame -Game `$game | Out-Null } Test-DetailScreen -Game `$game } ;; " +
    "Write-RunLog '[어비스] 던전 도착 - 상세 화면 다시 열림'")
Check-Equal 'S8 커서 대피 호출 수: 혼자하기 절 2 (탭이 물러난 뒤 상세 화면을 다시 읽기 전 · 도착 대기) · 함께하기 이동 갈래 본문 0 (2버튼 글자는 커서가 덮지 않음 - 관측 0 이라 넣지 않음)' `
  ('{0}/{1}' -f @(Find-CommandAsts -Root $soloBody -Name 'Move-CursorOutsideGame').Count, @(Find-CommandAsts -Root $moveIfs[0].Clauses[0].Item2 -Name 'Move-CursorOutsideGame').Count) '2/0'
# 도착 조건 둘 (D · R 이 씀 - 소스에서 자른 그대로)
$soloArriveCalls = Get-CallByArgument @(Find-CommandAsts -Root $soloBody -Name 'Wait-ForScreen') 'Description' "'던전 도착(상세 화면의 입장하기 버튼)'"
if (($arriveWaitCalls.Count -ne 1) -or ($soloArriveCalls.Count -ne 1)) { "FAIL 셋업: 도착 대기가 각 1곳이 아닙니다 (함께하기 $($arriveWaitCalls.Count)곳 · 혼자하기 $($soloArriveCalls.Count)곳)"; exit 1 }
$arriveCondition = Invoke-Expression (Get-CommandArgumentAst $arriveWaitCalls[0] 'Condition').Extent.Text
$soloArriveCondition = Invoke-Expression (Get-CommandArgumentAst $soloArriveCalls[0] 'Condition').Extent.Text
# 고치기 전 함께하기 도착 조건 (옛 원문을 시험 안에 고정 - 지금 소스에는 더 읽는 줄이 붙어 있음)
$headArriveConditionText = '(Test-PartyDetailScreen -Game $game) -or (Test-DetailScreen -Game $game)'
$headArriveCondition = [scriptblock]::Create($headArriveConditionText)

# ── T. 판정 함수 진리표 (진짜 Get-AbyssPartyButtonKind · 판독 셋은 차례 대역) ──
# 대역 항목 '<fail>' = 캡처 실패 등록(일련번호 +1 · 플래그 참) 뒤 빈 판독, 그 밖 = 성공 등록(플래그 거짓) 뒤 그 값. 차례를 다 쓰고 더 읽으면 throw
$ocrKoreanEngine = New-Object System.Text.StringBuilder 'ko-engine-placeholder'   # 같은 객체인지(ReferenceEquals)로 엔진을 봅니다 (.NET 객체)
$script:caseGame = [System.Diagnostics.Process]::GetCurrentProcess()
$game = $script:caseGame   # 소스에서 자른 호출문(M · C)이 쓰는 이름
$script:wrongGameCalls = 0
function Note-CaseGame {
  # 대역마다 같은 게임 객체를 받는지 봅니다 ($null 이면 호출부가 인자를 빠뜨려도 통과하므로 비어 있지 않은 객체를 씀)
  param($Value)
  if (-not [object]::ReferenceEquals($Value, $script:caseGame)) { $script:wrongGameCalls++ }
}
$script:logLines = New-Object System.Collections.Generic.List[string]
function Write-RunLog { param([string]$Message) $script:logLines.Add($Message) }
Invoke-Expression (Get-WorkerFunctionText 'Get-AbyssPartyButtonKind')
$script:secondArgs = New-Object System.Collections.Generic.List[string]
function Pop-KindItem {
  param([string]$QueueName)
  $queue = $script:kindQueues[$QueueName]
  if ($queue.Count -eq 0) { throw "대역 소진: $QueueName" }
  $item = $queue[0]; $queue.RemoveAt(0)
  # '<wait>값' = 그 판독이 다른 창이 걷히기를 30초 기다린 뒤 새로 읽은 값 - 판독 번호와 총 장부만 오르고 끊김 번호 · 실패 표시는 그대로 (2026-12-27)
  if ($item.StartsWith('<wait>')) { $script:captureFailSerial++; $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 30000; $item = $item.Substring(6) }
  # '<healed>값' = 그 판독 안에서 화면이 끊겼다가 되살아난 뒤 읽은 값 - 두 번호가 오르고 실패 표시는 풀림
  if ($item.StartsWith('<healed>')) { $script:captureFailSerial++; $script:captureLossSerial++; $item = $item.Substring(8) }
  return $item
}
function Test-PartyDetailScreen {
  param($Game)
  Note-CaseGame $Game
  $script:kindReads['party']++
  $item = Pop-KindItem 'party'
  if ($item -eq '<fail>') { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; return $false }
  $script:screenCaptureFailing = $false
  return ($item -eq 'T')
}
function Get-EnterButtonText {
  param($Game)
  Note-CaseGame $Game
  $script:kindReads['base']++
  $item = Pop-KindItem 'base'
  if ($item -eq '<fail>') { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; return '' }
  $script:screenCaptureFailing = $false
  return $item
}
function Get-GameRegionOcrText {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale = 3, $Engine, [switch]$BinaryWhiteText)
  Note-CaseGame $Game
  $script:kindReads['second']++
  $script:secondArgs.Add(('{0},{1},{2},{3},{4},{5}' -f $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, [object]::ReferenceEquals($Engine, $ocrKoreanEngine)))
  $item = Pop-KindItem 'second'
  if ($item -eq '<fail>') { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; return '' }
  $script:screenCaptureFailing = $false
  return $item
}
function Reset-KindState {
  $script:abyssPartyButtonSecondHitKey = ''
  $script:screenCaptureFailing = $false
  $script:captureFailSerial = 7; $script:captureLossSerial = 3   # 두 번호는 서로 다른 값에서 시작 (섞어 견주는 잘못이 드러나게)
  $script:kindReads = @{ party = 0; base = 0; second = 0 }
  $script:logLines.Clear()
}
function Invoke-KindCall {
  # 상태(키 · 플래그 · 일련번호)는 그대로 두고 한 번 부릅니다
  # 반환 모양: @() 가 호출을 직접 감싸 출력 객체를 그대로 모읍니다 - 한 칸 배열 반환(return ,@(…))이 [0] = 배열로 남아 '문자열 한 개' 가 거짓이 됨
  #   (중간 변수 · [object] · return 식을 거치면 배열이 다시 풀려 못 봄 - 구현 리뷰 26). Text = 반환 글 · Count = 출력 개수 · IsString = 개수 1 이고 [0] 이 문자열
  param([string]$First, [string[]]$Party = @(), [string[]]$Base = @(), [string[]]$Second = @(), [string]$Site = '시험 자리')
  $script:kindQueues = @{ party = (New-StringList $Party); base = (New-StringList $Base); second = (New-StringList $Second) }
  try {
    $output = @(Get-AbyssPartyButtonKind -Game $script:caseGame -First $First -Site $Site)
  } catch {
    return [pscustomobject]@{ Text = "THROW<$($_.Exception.Message)>"; Count = '-'; IsString = '-' }
  }
  return [pscustomobject]@{ Text = "$output"; Count = $output.Count; IsString = (($output.Count -eq 1) -and ($output[0] -is [string])) }
}
function Get-DiagnosticCount { return @($script:logLines | Where-Object { $_.StartsWith('[진단]') }).Count }
function Invoke-KindRow {
  # 행 출력 꼴: <반환>|반환 개수|문자열인가|P 파티 판독 B 기존 판독 S 둘째 판독|D [진단] 줄|끝난 뒤 플래그
  param([string]$First, [string[]]$Party = @(), [string[]]$Base = @(), [string[]]$Second = @(), [switch]$EnterFailing)
  Reset-KindState
  if ($EnterFailing) { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true }   # 들어올 때 실패 중
  $call = Invoke-KindCall -First $First -Party $Party -Base $Base -Second $Second
  return ('<{0}>|{1}|{2}|P{3}B{4}S{5}|D{6}|{7}' -f $call.Text, $call.Count, $call.IsString, $script:kindReads['party'], $script:kindReads['base'], $script:kindReads['second'], (Get-DiagnosticCount), $script:screenCaptureFailing)
}
$broken1908 = 'Space0`동6\기'   # 1908 창 2버튼 '이동하기' 의 기존 영역 판독 (오류 그림)
Check-Equal 'T P1 party 첫 판독 적중 → enter · 둘째 판독 0' (Invoke-KindRow party -Party 'T') '<enter>|1|True|P1B0S0|D0|False'
Check-Equal "T P2 party 거짓 · 둘째 '입장하기' → enter · [진단] 1" (Invoke-KindRow party -Party 'F' -Second '입장하기') '<enter>|1|True|P1B0S1|D1|False'
Check-Equal "T P3 party 거짓 · 둘째 '이동하기' → move" (Invoke-KindRow party -Party 'F' -Second '이동하기') '<move>|1|True|P1B0S1|D1|False'
Check-Equal "T P4 party 거짓 · 둘째 '' → ''" (Invoke-KindRow party -Party 'F' -Second '') '<>|1|True|P1B0S1|D0|False'
Check-Equal "T P5 party 거짓 · 둘째 매칭 패널 '입장합LI다•' → '' (좁은 꼴 - 매칭 문구를 새 enter 로 더하지 않음)" (Invoke-KindRow party -Party 'F' -Second '입장합LI다•') '<>|1|True|P1B0S1|D0|False'
Check-Equal "T P6 둘째 '장하기' → enter" (Invoke-KindRow party -Party 'F' -Second '장하기') '<enter>|1|True|P1B0S1|D1|False'
Check-Equal "T P7 둘째 'OI동하기' → move" (Invoke-KindRow party -Party 'F' -Second 'OI동하기') '<move>|1|True|P1B0S1|D1|False'
Check-Equal "T P8 둘째 '입장하기이동하기'(합성) → enter (차례 고정)" (Invoke-KindRow party -Party 'F' -Second '입장하기이동하기') '<enter>|1|True|P1B0S1|D1|False'
Check-Equal "T P9 base 깨짐 · 둘째 '동하'(합성) → '' (이동 꼴 좁음 고정)" (Invoke-KindRow base -Base $broken1908 -Second '동하') '<>|1|True|P0B1S1|D0|False'
Check-Equal "T P10 base 깨짐 · 둘째 '이동'(합성) → ''" (Invoke-KindRow base -Base $broken1908 -Second '이동') '<>|1|True|P0B1S1|D0|False'
Check-Equal "T P11 party 거짓 · 둘째 '장하'(합성) → '' (입장 꼴 좁음 고정)" (Invoke-KindRow party -Party 'F' -Second '장하') '<>|1|True|P1B0S1|D0|False'
Check-Equal "T B1 base '이동하기' → move · 파티 판독 0 · 둘째 판독 0" (Invoke-KindRow base -Base '이동하기') '<move>|1|True|P0B1S0|D0|False'
Check-Equal "T B2 base 깨짐 · 둘째 '이동하기' → move" (Invoke-KindRow base -Base $broken1908 -Second '이동하기') '<move>|1|True|P0B1S1|D1|False'
Check-Equal "T B3 base '입장하기' · 둘째 '입장하기' → enter" (Invoke-KindRow base -Base '입장하기' -Second '입장하기') '<enter>|1|True|P0B1S1|D1|False'
Check-Equal "T B4 base '' · 둘째 '' → ''" (Invoke-KindRow base -Base '' -Second '') '<>|1|True|P0B1S1|D0|False'
Check-Equal 'T PB1 party-base · party 적중 → enter · 기존 판독 0' (Invoke-KindRow party-base -Party 'T') '<enter>|1|True|P1B0S0|D0|False'
Check-Equal "T PB2 party 거짓 · base '이동하기' → move · 둘째 판독 0" (Invoke-KindRow party-base -Party 'F' -Base '이동하기') '<move>|1|True|P1B1S0|D0|False'
Check-Equal "T PB3 party 거짓 · base 깨짐 · 둘째 '이동하기' → move" (Invoke-KindRow party-base -Party 'F' -Base $broken1908 -Second '이동하기') '<move>|1|True|P1B1S1|D1|False'
Check-Equal "T PB4 party 적중 · base '이동하기'(합성) → enter · 기존 판독 0 (party 먼저 - HEAD ② 의 -not party 고정)" (Invoke-KindRow party-base -Party 'T' -Base '이동하기') '<enter>|1|True|P1B0S0|D0|False'
Check-Equal "T G1 party 캡처 실패 · 둘째 '입장하기' 예약 → '' · 둘째 판독 0 · 플래그 참" (Invoke-KindRow party -Party '<fail>' -Second '입장하기') '<>|1|True|P1B0S0|D0|True'
Check-Equal "T G2 party 실패 · base 성공(깨짐 - 플래그 풀림) · 둘째 예약 → '' · 둘째 판독 0 (일련번호 게이트)" (Invoke-KindRow party-base -Party '<fail>' -Base $broken1908 -Second '이동하기') '<>|1|True|P1B1S0|D0|False'
Check-Equal "T G3 들어올 때 실패 중 · party 성공(거짓) · 둘째 '입장하기' → enter (진입 실패를 게이트에 넣는 변이를 잡음)" (Invoke-KindRow party -EnterFailing -Party 'F' -Second '입장하기') '<enter>|1|True|P1B0S1|D1|False'
Check-Equal "T G4 들어올 때 실패 중 · base 실패 · 둘째 예약 → '' · 플래그 참" (Invoke-KindRow base -EnterFailing -Base '<fail>' -Second '이동하기') '<>|1|True|P0B1S0|D0|True'
Check-Equal "T G5 party 거짓 · 둘째 캡처 실패 → '' · 플래그 참" (Invoke-KindRow party -Party 'F' -Second '<fail>') '<>|1|True|P1B0S1|D0|True'
Check-Equal "T G6 party 거짓 · 둘째 판독 안에서 끊겼다 되살아남 → 다시 읽지 않고 '' (끊김 번호)" (Invoke-KindRow party -Party 'F' -Second '<healed>입장하기') '<>|1|True|P1B0S1|D0|False'
# T W: 판독들 사이에 다른 창이 걷히기를 기다림 (2026-12-27 '다른 창' 설계 나21). 부르는 곳 둘은 'enter 가 아님' 을 '눌려서 화면이 닫힘' 으로 봅니다 - 기다림 때문에 '' 를 돌려주면 안 눌렸는데 눌린 것으로 칩니다
Check-Equal "T W1 party 를 읽는 사이 기다림 · 못 맞춤 → 처음부터 다시 → enter ('' 가 아님)" (Invoke-KindRow party -Party '<wait>F', 'T') '<enter>|1|True|P2B0S0|D0|False'
Check-Equal 'T W2 party 를 읽는 사이 기다림 · 맞춤 → 기다린 뒤의 화면이라 바로 enter' (Invoke-KindRow party -Party '<wait>T') '<enter>|1|True|P1B0S0|D0|False'
Check-Equal "T W3 둘째 판독을 읽는 사이 기다림 → 앞의 'party 거짓' 은 기다리기 앞의 화면 → 처음부터 다시 → 첫 판독이 맞춤 ([진단] 0)" (Invoke-KindRow party -Party 'F', 'T' -Second '<wait>입장하기') '<enter>|1|True|P2B0S1|D0|False'
Check-Equal "T W4 둘째 판독을 읽는 사이 기다림 · 빈 글 → 처음부터 다시 → 둘째 판독 '이동하기' → move" (Invoke-KindRow party -Party 'F', 'F' -Second '<wait>', '이동하기') '<move>|1|True|P2B0S2|D1|False'
Check-Equal "T W5 party-base · base 를 읽는 사이 기다림 · 깨짐 → 처음부터 다시(party 도) → base '이동하기' → move" (Invoke-KindRow party-base -Party 'F', 'F' -Base "<wait>$broken1908", '이동하기') '<move>|1|True|P2B2S0|D0|False'
Check-Equal "T W6 base 를 읽는 사이 기다림 · 맞춤 → 바로 move" (Invoke-KindRow base -Base '<wait>이동하기') '<move>|1|True|P0B1S0|D0|False'
Check-Equal "T W7 party 에서 기다리고 base 는 화면이 안 찍힘 → 다시 읽지 않고 지금처럼 '' · 플래그 참" (Invoke-KindRow party-base -Party '<wait>F' -Base '<fail>') '<>|1|True|P1B1S0|D0|True'
Check-Equal "T W8 두 번 이어서 기다림 → 두 번 다시 읽음" (Invoke-KindRow party -Party '<wait>F', '<wait>F', 'F' -Second '입장하기') '<enter>|1|True|P3B0S1|D1|False'

# L: [진단] 줄 억제 키 (같은 자리 · 같은 종류가 이어지면 첫 회전만, 둘째 판독 적중이 아닌 반환이 끼면 다시)
#    행 출력 꼴: 반환 글(차례)|D [진단] 줄|모양 (부를 때마다 '개수/문자열인가' 의 고유값)
function Invoke-KindSequence {
  param([object[]]$Calls)
  Reset-KindState
  $callResults = @(foreach ($callSpec in $Calls) { Invoke-KindCall @callSpec })   # 변수 이름은 대소문자를 가리지 않으므로 $Calls 와 다른 이름
  return ('{0}|D{1}|모양 {2}' -f (@($callResults | ForEach-Object { $_.Text }) -join ','), (Get-DiagnosticCount), (Join-Ordinal @($callResults | ForEach-Object { '{0}/{1}' -f $_.Count, $_.IsString }) ' ; '))
}
$p2SiteA = @{ First = 'party'; Party = @('F'); Second = @('입장하기'); Site = '자리 A' }
$p2SiteB = @{ First = 'party'; Party = @('F'); Second = @('입장하기'); Site = '자리 B' }
$p1SiteA = @{ First = 'party'; Party = @('T'); Site = '자리 A' }
$p4SiteA = @{ First = 'party'; Party = @('F'); Second = @(''); Site = '자리 A' }
$p3SiteA = @{ First = 'party'; Party = @('F'); Second = @('이동하기'); Site = '자리 A' }
$g1SiteA = @{ First = 'party'; Party = @('<fail>'); Second = @('입장하기'); Site = '자리 A' }
Check-Equal 'T L1 P2 를 같은 자리로 3번 → [진단] 1' (Invoke-KindSequence @($p2SiteA, $p2SiteA, $p2SiteA)) 'enter,enter,enter|D1|모양 1/True'
Check-Equal 'T L2 P2 → P1 → P2 → [진단] 2 (첫 판독 적중이 키를 비움)' (Invoke-KindSequence @($p2SiteA, $p1SiteA, $p2SiteA)) 'enter,enter,enter|D2|모양 1/True'
Check-Equal 'T L3 P2 자리 A → B → A → [진단] 3' (Invoke-KindSequence @($p2SiteA, $p2SiteB, $p2SiteA)) 'enter,enter,enter|D3|모양 1/True'
Check-Equal 'T L4 P2 → P4 → P2 → [진단] 2 (못 맞춤이 키를 비움)' (Invoke-KindSequence @($p2SiteA, $p4SiteA, $p2SiteA)) 'enter,,enter|D2|모양 1/True'
Check-Equal 'T L5 P2(자리 A) → P3(자리 A) → [진단] 2 (종류가 다르면 새 줄)' (Invoke-KindSequence @($p2SiteA, $p3SiteA)) 'enter,move|D2|모양 1/True'
Check-Equal 'T L6 P2 → G1 → P2 → [진단] 2 (게이트 반환도 키를 비움)' (Invoke-KindSequence @($p2SiteA, $g1SiteA, $p2SiteA)) 'enter,,enter|D2|모양 1/True'
Check-Equal 'T L7 P2 → 둘째 판독에서 기다린 뒤 다시 읽어 같은 자리 · 같은 종류 → [진단] 1 (다시 읽는 것은 반환이 아니라 키를 안 비움)' `
  (Invoke-KindSequence @($p2SiteA, @{ First = 'party'; Party = @('F', 'F'); Second = @('<wait>입장하기', '입장하기'); Site = '자리 A' })) 'enter,enter|D1|모양 1/True'
Reset-KindState
[void](Invoke-KindCall -First party -Party 'F' -Second '입장하기' -Site '재확정 대기')
[void](Invoke-KindCall -First party -Party 'F' -Second 'OI동 하기' -Site '이동 갈래')
Check-Equal 'T [진단] 줄 문구 (입장 · 이동 각 1줄 - 둘째 판독 글은 공백 뺀 것)' ($script:logLines -join ' // ') `
  "[진단] 함께하기 하단 버튼 둘째 판독 적중 - 재확정 대기 '입장' (둘째 판독 '입장하기') // [진단] 함께하기 하단 버튼 둘째 판독 적중 - 이동 갈래 '이동' (둘째 판독 'OI동하기')"
Reset-KindState
$script:kindQueues = @{ party = (New-StringList @('T')); base = (New-StringList @('이동하기')); second = (New-StringList @('입장하기')) }
$v1Error = '예외 없음'
try { [void](Get-AbyssPartyButtonKind -Game $script:caseGame -First 'other' -Site '시험 자리') } catch { $v1Error = ($_.Exception -is [System.Management.Automation.ParameterBindingException]) }
Check-Equal "T V1 -First 'other' → ParameterBindingException · 판독 0" ('{0}|P{1}B{2}S{3}' -f $v1Error, $script:kindReads['party'], $script:kindReads['base'], $script:kindReads['second']) 'True|P0B0S0'
Check-Equal 'T 둘째 판독 인자: 모든 행에서 $rgPartyRightBtnText · 배율 4 · 한국어 엔진 (고유값)' (Join-Ordinal @($script:secondArgs) ' ; ') `
  ('{0},{1},{2},{3},4,True' -f $rgPartyRightBtnText[0], $rgPartyRightBtnText[1], $rgPartyRightBtnText[2], $rgPartyRightBtnText[3])
Check-Equal 'T 대역이 받은 게임 객체가 모두 같은 객체' $script:wrongGameCalls 0

# ── M. 이동 루프 계측 행동 (함께하기 이동 갈래 본문을 '이동하기 클릭' 줄부터 클릭 0회 throw if 까지 잘라 점소싱 - 규칙 3) ──
$moveCutStart = $moveStatements[0].Extent.StartOffset
$moveCutText = $workerText.Substring($moveCutStart, $moveStatements[$moveWhileIndex + 2].Extent.EndOffset - $moveCutStart)
Check-Equal 'M 셋업: 잘라 낸 글(주석 뺀 글)의 exit 4 가 1곳 (거부 토스트 - 표지 예외로 바꿈)' ([regex]::Matches((Remove-SourceComments -Text $moveCutText), '\bexit 4\b').Count) 1
$moveCutBlock = [scriptblock]::Create(($moveCutText -replace '\bexit 4\b', "throw 'EXIT4'"))
function Invoke-MoveCase {
  # 판독 종류 · 클릭 결과(sent · user · cursor)는 차례, 다 쓰면 나머지 값. 마감은 회전 수로 끊음 (Get-YieldAdjustedDeadline 대역)
  param([string[]]$Kinds = @(), [string]$KindRest = '', [string[]]$Clicks = @(), [string]$ClickRest = 'sent', [int]$TurnLimit = 50, [switch]$Toast)
  $script:moveKinds = New-StringList $Kinds; $script:moveKindRest = $KindRest
  $script:moveClickOutcomes = New-StringList $Clicks; $script:moveClickRest = $ClickRest
  $script:moveTurnLimit = $TurnLimit; $script:moveTurnCount = 0; $script:moveToast = [bool]$Toast
  $script:moveFirsts = New-StringList; $script:moveSites = New-StringList; $script:moveClickPoints = New-StringList
  $script:moveYields = 0; $script:moveSafeStops = 0
  $script:logLines.Clear()
  $script:screenCaptureFailing = $false; $script:userYieldTotalMs = 0; $script:userTouchTotalMs = [double]0
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''
  # 이 함수 안의 대역은 이 호출에서만 보입니다 (점소싱한 글이 여기서 돌므로)
  function Get-AbyssPartyButtonKind {
    # 항목 '<fail>' = 이 호출 안의 캡처 실패(일련번호 +1 · 플래그 참 · '' 반환), 그 밖(나머지 값 포함) = 플래그 거짓 뒤 그 값.
    #   반환 때 플래그 = 이 호출의 실패 - 첫 판독이 하나인 base · party 에서 성립 (party-base 는 party 실패 뒤 base 성공이 플래그를 풀어 깨짐 - T G2)
    param($Game, [string]$First, [string]$Site)
    Note-CaseGame $Game
    $script:moveFirsts.Add($First); $script:moveSites.Add($Site)
    if ($script:moveKinds.Count -gt 0) { $kind = $script:moveKinds[0]; $script:moveKinds.RemoveAt(0) } else { $kind = $script:moveKindRest }
    if ($kind -ceq '<fail>') { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; return '' }
    $script:screenCaptureFailing = $false
    return $kind
  }
  function Test-UserRecentlyActive { return $false }
  function Invoke-UserYieldWithDeadline { param($Game, $Context, $Deadline, $SeenYieldMs) $script:moveYields++ }
  function Focus-Game { param($Game) }
  function Click-GamePoint {
    param($Game, [int]$ReferenceX, [int]$ReferenceY)
    Note-CaseGame $Game
    $script:moveClickPoints.Add(('{0},{1}' -f $ReferenceX, $ReferenceY))
    if ($script:moveClickOutcomes.Count -gt 0) { $outcome = $script:moveClickOutcomes[0]; $script:moveClickOutcomes.RemoveAt(0) } else { $outcome = $script:moveClickRest }
    $script:lastClickPerformed = ($outcome -eq 'sent')
    $script:lastClickSkipReason = $(if ($outcome -eq 'user') { 'user-active' } elseif ($outcome -eq 'cursor') { 'cursor-not-ready' } else { '' })
  }
  function Test-AbyssFieldOnlyToast { param($Game) return $script:moveToast }
  function Get-YieldAdjustedDeadline {
    param($Deadline, $SeenYieldMs)
    $script:moveTurnCount++
    if ($script:moveTurnCount -gt $script:moveTurnLimit) { return [DateTime]::MinValue }
    return [DateTime]::MaxValue
  }
  function Start-Sleep { param([int]$Milliseconds, [int]$Seconds) }
  function Test-SafeStopDuringCaptureFail { $script:moveSafeStops++ }   # 셈만 (실제 exit 4 조건은 모형 밖)
  $caseError = ''
  try { . $moveCutBlock } catch { $caseError = $_.Exception.Message }
  $measureLines = @($script:logLines | Where-Object { $_.StartsWith('[진단] 함께하기 이동 루프 끝') })
  $measureMatch = [regex]::Match(($measureLines -join "`n"), '^\[진단\] 함께하기 이동 루프 끝 - (소멸 2연속|마감) · \d+\.\d초 · 클릭 전송 (\d+)회$')
  return [pscustomobject]@{
    Row          = '{0}|전송{1}|{2}|양보{3}' -f $(if ($measureMatch.Success) { $measureMatch.Groups[1].Value } else { '<계측 없음>' }), $(if ($measureMatch.Success) { $measureMatch.Groups[2].Value } else { '?' }), ($script:moveSites -join ','), $script:moveYields
    Error        = $caseError
    MeasureCount = $measureLines.Count
    Firsts       = Join-Ordinal @($script:moveFirsts)
    Points       = Join-Ordinal @($script:moveClickPoints)
    DoneCount    = @($script:logLines | Where-Object { $_.StartsWith('[완료]') }).Count
    SafeStops    = $script:moveSafeStops
  }
}
$movePointText = '{0},{1}' -f $ptEnter[0], $ptEnter[1]
$noClickPrefix = "'이동하기' 클릭을 한 번도 보내지 못했습니다"
$script:wrongGameCalls = 0   # T 몫은 위 행이 봤음 - 아래 'M 대역 게임 객체' 행이 M 행만 보게 여기서 비움
$m1 = Invoke-MoveCase -Kinds @('move', '', '') -Clicks @('sent')
Check-Equal "M1 '이동' → 전송 → '' → '' : 소멸 2연속 · 전송 1 · throw 없음 · 자리 '이동 루프 → 전송 뒤 ×2'" ('{0}|{1}' -f $m1.Row, $m1.Error) '소멸 2연속|전송1|이동 루프,이동 루프 전송 뒤,이동 루프 전송 뒤|양보0|'
$m2 = Invoke-MoveCase -Kinds @('move', 'move', '', '') -Clicks @('sent', 'sent')
Check-Equal "M2 '이동' → 전송 → '이동' → 전송 → '' → '' : 전송 2 · 자리 '이동 루프 → 전송 뒤 ×3'" ('{0}|{1}' -f $m2.Row, $m2.Error) '소멸 2연속|전송2|이동 루프,이동 루프 전송 뒤,이동 루프 전송 뒤,이동 루프 전송 뒤|양보0|'
$m3 = Invoke-MoveCase -Kinds @('move', 'move', '', '') -Clicks @('user', 'sent')
Check-Equal "M3 '이동' → 양보 생략 → '이동' → 전송 → '' → '' : 전송 1 · 양보 1 · 생략은 자리를 바꾸지 않음" ('{0}|{1}' -f $m3.Row, $m3.Error) '소멸 2연속|전송1|이동 루프,이동 루프,이동 루프 전송 뒤,이동 루프 전송 뒤|양보1|'
$m4 = Invoke-MoveCase -Kinds @('move') -KindRest '' -Clicks @('cursor') -TurnLimit 5
Check-Equal "M4 '이동' → 커서 미확인 → '' 계속 … 마감 : 전송 0 · 클릭 0회 throw · 자리 '이동 루프' 뿐" ('{0}|{1}' -f $m4.Row, $m4.Error.StartsWith($noClickPrefix)) '마감|전송0|이동 루프,이동 루프,이동 루프,이동 루프,이동 루프|양보0|True'
$m5 = Invoke-MoveCase -KindRest 'move' -ClickRest 'sent' -TurnLimit 4
Check-Equal "M5 '이동' 계속 · 전송 계속 … 마감 : 전송 4 · throw 없음(도착 대기로 감)" ('{0}|{1}' -f $m5.Row, $m5.Error) '마감|전송4|이동 루프,이동 루프 전송 뒤,이동 루프 전송 뒤,이동 루프 전송 뒤|양보0|'
Check-Equal "M1 ~ M5 계측 줄 정확히 1줄 · 판정은 모두 -First base · 클릭점은 모두 `$ptEnter" `
  ((@($m1, $m2, $m3, $m4, $m5) | ForEach-Object { '{0}/{1}/{2}' -f $_.MeasureCount, $_.Firsts, $_.Points }) -join ' ') `
  (@(1..5 | ForEach-Object { "1/base/$movePointText" }) -join ' ')
$m6 = Invoke-MoveCase -Kinds @('move') -Clicks @('sent') -Toast
Check-Equal "M6 '이동' → 전송 → 거부 토스트 : exit 4 · 계측 줄 0 · [완료] 1" ('{0}|계측 {1}|완료 {2}' -f $m6.Error, $m6.MeasureCount, $m6.DoneCount) 'EXIT4|계측 0|완료 1'
# 이동 루프의 캡처 실패 회전 (③ 의 판정 호출 안 R1 판독 실패 - 명세 504): 소멸로 세지 않고 안전 검사 · continue (구현 리뷰 24)
#   두 차례가 서로 다른 변이를 잡습니다 - M7(실패가 첫 유효 미적중 뒤): 블록 빼기 · continue 빼기 · 블록에서 0 으로 / M8(실패가 첫 유효 미적중 앞): 블록 빼기 · 증가 두 꼴 · continue 빼기
$m7 = Invoke-MoveCase -Kinds @('move', '', '<fail>', '') -Clicks @('sent')
Check-Equal "M7 '이동' → 전송 → '' → 캡처 실패 → '' : 실패 회전은 소멸로 세지 않음(안전 검사 1) · 소멸 2연속은 둘째 유효 미적중에서" ('{0}|{1}|안전{2}' -f $m7.Row, $m7.Error, $m7.SafeStops) `
  '소멸 2연속|전송1|이동 루프,이동 루프 전송 뒤,이동 루프 전송 뒤,이동 루프 전송 뒤|양보0||안전1'
$m8 = Invoke-MoveCase -Kinds @('move', '<fail>', '', '') -Clicks @('sent')
Check-Equal "M8 '이동' → 전송 → 캡처 실패 → '' → '' : 실패 회전은 소멸로 세지 않음(안전 검사 1) · 소멸 2연속은 실패 뒤 유효 미적중 둘에서" ('{0}|{1}|안전{2}' -f $m8.Row, $m8.Error, $m8.SafeStops) `
  '소멸 2연속|전송1|이동 루프,이동 루프 전송 뒤,이동 루프 전송 뒤,이동 루프 전송 뒤|양보0||안전1'
Check-Equal 'M 대역이 받은 게임 객체가 모두 같은 객체 (M1 ~ M8)' $script:wrongGameCalls 0

# ── C · W 공통 적재 (진짜 실패 등록 · 원인 판별 - 그 의존만 대역) ──
# 가짜 형: 시작 Add-Type 은 user32 를 부르므로 같은 이름 · 같은 서명의 형을 씁니다 (RECT 중첩 · GetWindowRect · IsIconic · GetSystemMetrics 0 → 원인 other). R 의 화면 취득도 씀
Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static int WindowLeft, WindowTop, WindowWidth, WindowHeight;
  public static bool GetWindowRect(IntPtr hWnd, out RECT rect) {
    rect = new RECT();
    rect.Left = WindowLeft; rect.Top = WindowTop; rect.Right = WindowLeft + WindowWidth; rect.Bottom = WindowTop + WindowHeight;
    return true;
  }
  public static bool IsIconic(IntPtr hWnd) { return false; }
  public static int GetSystemMetrics(int index) { return 0; }
}
'@
foreach ($functionName in @('Register-CaptureFailure', 'Register-CaptureSuccess', 'Get-CaptureFailTotalMs', 'Get-CaptureFailInfo')) { Invoke-Expression (Get-WorkerFunctionText $functionName) }
function Get-SessionConnectState { return 0 }
function Get-SessionStationName { return 'Console' }
$recoveryMessage = '[안내] 시험 복구 문구'
function Get-CaptureRecoveryMessage { param([string]$FailCause) return $recoveryMessage }
$rectMessage = 'OCR용 게임 창 좌표를 읽지 못했습니다.'
$rectClickMessage = '게임 창 좌표를 읽지 못했습니다.'   # 클릭 경로(Click-GamePoint 의 좌표 환산)의 문구 - 제한 catch 가 함께 받는 두 문구
Check-Equal 'C·W 셋업: 공용 캡처의 창 좌표 throw 문구 1곳 (대역 <rect> 가 같은 문구를 던짐)' `
  ([regex]::Matches((Remove-SourceComments -Text (Get-WorkerFunctionText 'Get-GameRegionCapture')), [regex]::Escape("throw '$rectMessage'")).Count) 1
$script:regionByX = @{}
$script:regionByX[[int]$rgClearExit[0]] = '하단'; $script:regionByX[[int]$rgPartyEnterBtn[0]] = '파티'
$script:regionByX[[int]$rgEnterButton[0]] = '기존'; $script:regionByX[[int]$rgPartyRightBtnText[0]] = 'R1'
Check-Equal 'C·W 셋업: 네 영역(하단 · 파티 · 기존 · R1)의 x 가 서로 다름' $script:regionByX.Count 4
$script:vbase = [datetime]'2026-12-18T12:00:00'
$script:eventLimit = 400
function Add-CaseEvent {
  param([string]$Name)
  $script:events.Add($Name)
  if ($script:events.Count -gt $script:eventLimit) { throw '__EVENT_LIMIT__' }   # 헛돌기
}
function Reset-CaseState {
  $script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:captureFailingSince = $null; $script:gameWindowMissingSince = $null
  $script:captureFailTotalMs = 0; $script:captureFailMessage = $null; $script:captureFailCause = $null
  $script:userYieldTotalMs = 0; $script:userTouchTotalMs = [double]0; $script:lastGoodStationName = ''; $script:abyssPartyButtonSecondHitKey = ''
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''
  $script:vnow = $script:vbase; $script:sleepCalls = 0
  $script:events = New-StringList; $script:logLines.Clear()
  $script:clicks = New-StringList; $script:clickTimes = New-Object System.Collections.Generic.List[datetime]
  $script:inputCalls = 0; $script:yieldWaits = 0; $script:safeStopCount = 0; $script:safeStopThrowAt = 0; $script:probeCount = 0
  $script:probeQueue = New-StringList
  $script:regionQueues = @{}; $script:regionReadCount = @{ '하단' = 0; '파티' = 0; '기존' = 0; 'R1' = 0 }; $script:regionPhaseReads = @{}; $script:regionDefaults = @{}
  $script:clickPhase = 'before'
  $script:wrongGameCalls = 0
}
function Set-RegionQueue { param([string]$Name, [string[]]$Items) $script:regionQueues[$Name] = New-StringList $Items }
function Get-GameRegionOcrText {
  # 통합 공용 판독 대역 - 영역은 ReferenceX 로 가름. 차례 → 비면 단계(클릭 전 · 뒤) 기본값 → 없으면 대역 소진 throw
  # 항목: '<+N>글' = 판독이 가상 N초 걸림 · '<fail>' = 진짜 실패 등록 뒤 '' · '<rect>' = 창 소실 등록 뒤 공용 판독 문구 throw ·
  #   '<rect-other>' = 같은 등록 뒤 다른 문구 · '<min-rect>' = 최소화 등록 뒤 공용 판독 문구 · '<bare-rect>' = 등록 없이 공용 판독 문구 ·
  #   '<rect-click>' = 창 소실 등록 뒤 클릭 경로 문구(LM 만 씀 - 판독은 이 문구를 내지 않아 제한 catch 의 문구 목록만 보는 합성 입력) ·
  #   '<cover>글' = 성공 등록 뒤 그 글을 돌려주고 커서가 다시 글자 위로(단계를 before 로 - E 만 씀) ·
  #   '<hold+N>글' = 다른 창이 걷히기를 가상 N초 기다린 뒤 읽음(시계 · 총 장부 · 판독 번호가 오름 - 2026-12-27) · 그 밖 = 진짜 성공 등록 뒤 그 값
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale = 3, $Engine, [switch]$BinaryWhiteText)
  Note-CaseGame $Game
  $regionName = $script:regionByX[$ReferenceX]
  if (-not $regionName) { throw "알 수 없는 판독 영역 x=$ReferenceX" }
  $script:regionReadCount[$regionName]++
  $phaseKey = '{0}|{1}' -f $script:clickPhase, $regionName
  $script:regionPhaseReads[$phaseKey] = 1 + [int]$script:regionPhaseReads[$phaseKey]
  $queue = $script:regionQueues[$regionName]
  if (($null -ne $queue) -and ($queue.Count -gt 0)) { $item = $queue[0]; $queue.RemoveAt(0) }
  elseif ($script:regionDefaults.ContainsKey($phaseKey)) { $item = [string]$script:regionDefaults[$phaseKey] }
  else { Add-CaseEvent "$regionName?"; throw '__STUB_EXHAUSTED__' }
  $clockMatch = [regex]::Match($item, '^<\+(\d+)>(.*)$')
  if ($clockMatch.Success) { $script:vnow = $script:vnow.AddTicks([long]$clockMatch.Groups[1].Value * [TimeSpan]::TicksPerSecond); $item = $clockMatch.Groups[2].Value }
  $holdMatch = [regex]::Match($item, '^<hold\+(\d+)>(.*)$')
  if ($holdMatch.Success) {
    $script:vnow = $script:vnow.AddTicks([long]$holdMatch.Groups[1].Value * [TimeSpan]::TicksPerSecond)
    $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 1000 * [int]$holdMatch.Groups[1].Value
    $script:captureFailSerial++; $item = $holdMatch.Groups[2].Value
  }
  if ($item -ceq '<fail>') { Register-CaptureFailure; Add-CaseEvent "$regionName!"; return '' }
  if ($item -ceq '<rect>') { Register-CaptureFailure -GameWindowIssue 'rect-failed'; Add-CaseEvent "$regionName!"; throw $rectMessage }
  if ($item -ceq '<rect-click>') { Register-CaptureFailure -GameWindowIssue 'rect-failed'; Add-CaseEvent "$regionName!"; throw $rectClickMessage }
  if ($item -ceq '<rect-other>') { Register-CaptureFailure -GameWindowIssue 'rect-failed'; Add-CaseEvent "$regionName!"; throw '시험용 다른 예외 (창 좌표와 무관)' }
  if ($item -ceq '<min-rect>') { Register-CaptureFailure -GameWindowIssue 'minimized'; Add-CaseEvent "$regionName!"; throw $rectMessage }
  if ($item -ceq '<bare-rect>') { Add-CaseEvent "$regionName!"; throw $rectMessage }
  Register-CaptureSuccess
  Add-CaseEvent $regionName
  if ($item.StartsWith('<cover>')) { $script:clickPhase = 'before'; return $item.Substring(7) }
  return $item
}
function Test-CaptureRecovered {
  param($Game)
  Note-CaseGame $Game
  $script:probeCount++
  if ($script:probeQueue.Count -eq 0) { Add-CaseEvent 'probe?'; throw '__PROBE_EXHAUSTED__' }
  $item = $script:probeQueue[0]; $script:probeQueue.RemoveAt(0)
  if ($item -eq 'ok') { Register-CaptureSuccess; Add-CaseEvent 'probe:ok'; return $true }
  Register-CaptureFailure; Add-CaseEvent 'probe:fail'; return $false
}
function Test-SafeStopDuringCaptureFail {
  $script:safeStopCount++
  Add-CaseEvent 'safestop'
  if (($script:safeStopThrowAt -gt 0) -and ($script:safeStopCount -ge $script:safeStopThrowAt)) { throw 'EXIT4' }
}
function Click-GamePoint {
  param($Game, [int]$ReferenceX, [int]$ReferenceY)
  Note-CaseGame $Game
  $script:inputCalls++
  $script:clicks.Add(('{0},{1}' -f $ReferenceX, $ReferenceY))
  $script:clickTimes.Add($script:vnow)
  Add-CaseEvent 'click'
  $script:lastClickPerformed = $true
  $script:lastClickSkipReason = ''
  $script:clickPhase = 'after'
}
# 그 밖 입력 함수는 셈만 (사건 기록 없음 - Invoke-ClickUntil 의 Focus-Game 이 사건 차례를 흩뜨리지 않게)
function Click-ScreenPoint { $script:inputCalls++ }
function Press-KeyOnce { $script:inputCalls++ }
function Press-KeyVerified { $script:inputCalls++ }
function Focus-Game { param($Game) $script:inputCalls++ }
function Invoke-AutoRefocus { param($Game) $script:inputCalls++ }
function Move-CursorOutsideGame { $script:inputCalls++ }
function Wait-UserYieldEnd { param($Game, $Context) $script:yieldWaits++ }
function Test-UserRecentlyActive { return $false }
function Invoke-VirtualCase {
  # 이 함수 안의 지역 Get-Date · Start-Sleep 은 부른 함수들에도 보입니다(동적 스코프) - 가상 시계
  # 시계는 DateTime 에 정수 틱으로만 나아갑니다(선례 test_abyss_clear_retouch 의 Step-RetouchClock) - 실수 초를 쌓지 않아 10.0초 경계의 판독 회전 수가 흔들리지 않음
  param([scriptblock]$Body, [int]$EventLimit = 400)
  $script:eventLimit = $EventLimit
  function Get-Date { return $script:vnow }
  function Start-Sleep {
    param([int]$Milliseconds, [int]$Seconds)
    $script:sleepCalls++
    if ($script:sleepCalls -gt 20000) { throw '__SLEEP_LIMIT__' }
    $script:vnow = $script:vnow.AddTicks([long]($Milliseconds + (1000 * $Seconds)) * [TimeSpan]::TicksPerMillisecond)
  }
  $caseValue = $null; $caseError = $null
  try { $caseValue = & $Body } catch { $caseError = $_.Exception.Message }
  return [pscustomobject]@{ Value = $caseValue; Error = $caseError }
}
function Get-EventSpan {
  # 시작 사건부터 N번째 click 까지의 사건 차례
  param([string[]]$Events, [string]$StartName, [int]$ClickNumber)
  $startIndex = [array]::IndexOf($Events, $StartName)
  if ($startIndex -lt 0) { return '<시작 사건 없음>' }
  $clickSeen = 0
  for ($eventIndex = 0; $eventIndex -lt $Events.Count; $eventIndex++) {
    if ($Events[$eventIndex] -eq 'click') { $clickSeen++; if ($clickSeen -eq $ClickNumber) { break } }
  }
  if (($clickSeen -lt $ClickNumber) -or ($eventIndex -lt $startIndex)) { return '<click 없음>' }
  return ($Events[$startIndex..$eventIndex] -join ',')
}

# ── C. 클릭 결합 (진짜 Invoke-ClickUntil · 진짜 판독 사슬 · 진짜 실패 등록 - 공용 판독 하나만 대역) ──
# 입장 · 파티 찾기 재클릭 조건 맨 앞의 '다른 던전이 열렸는지' 판독(시즌3 - 2026-12-23): C 행은 고른 던전 화면이라 빈 글입니다(이름 판정은 test_abyss_dungeon_pick). -NameFail 이면 첫 판독이
# 캡처 실패를 등록하고 빈 글을 돌려줍니다 - 뒤의 단추 판독이 캡처를 되살려 플래그는 풀리므로, 그 회전을 가르는 것은 일련번호뿐입니다
function Get-AbyssOtherDetailName { param($Game)
  Note-CaseGame $Game
  $script:otherNameReads++
  if ($script:otherNameFail) { $script:otherNameFail = $false; Register-CaptureFailure }
  return ''
}
# C 가 쓰는 진짜 함수를 싣습니다 - 스크립트 스코프에 남은 T 의 대역(Test-PartyDetailScreen · Get-EnterButtonText)을 덮어씀 (M 의 대역은 Invoke-MoveCase 안 지역 함수라 남지 않음)
foreach ($functionName in @('Invoke-ClickUntil', 'Get-YieldAdjustedDeadline', 'Test-AbyssPartyNeededPopup', 'Test-AbyssPartyNeededPopupText', 'Get-GameOcrText', 'Test-PartyDetailScreen', 'Get-EnterButtonText', 'Get-AbyssPartyButtonKind')) {
  Invoke-Expression (Get-WorkerFunctionText $functionName)
}
# HEAD ⑤ ⑥ (고치기 전 원문 - 지금 소스에 없는 옛 꼴이라 시험 안에 고정)
$headEnterCallText = @'
Invoke-ClickUntil -Game $game -Point $ptPartyEnter -Description '입장하기 클릭 확인(상세 화면 종료)' `
  -TimeoutSeconds 30 -Condition { (Test-AbyssPartyNeededPopup -Game $game) -or -not (Test-PartyDetailScreen -Game $game) } `
  -SourceCondition { (Test-PartyDetailScreen -Game $game) -and -not (Test-AbyssPartyNeededPopup -Game $game) }
'@
Check-Equal 'C 셋업: HEAD ⑤ ⑥ 옛 꼴은 지금 소스에 없음 · 지금 ⑤⑥ · ⑦⑧ 호출문 각 1곳' `
  ('{0}|{1}/{2}' -f $workerText.Contains('-Condition { (Test-AbyssPartyNeededPopup -Game $game) -or -not (Test-PartyDetailScreen -Game $game) }'), $enterCalls.Count, $findCalls.Count) 'False|1/1'
$headEnterBlock = [scriptblock]::Create($headEnterCallText)
$enterBlock = [scriptblock]::Create($enterCalls[0].Extent.Text)
$findBlock = [scriptblock]::Create($findCalls[0].Extent.Text)
$partyBroken150 = 'Space일장6\기'   # 150% 창 2버튼 '입장하기' 의 파티 영역 판독 (오류 그림)
$popupText = '취소Space우연한만남으로입장'   # '같이 할 동료가 필요합니다' 팝업의 하단 판독
function Invoke-ClickCase {
  # 기본값(150% 꼴): 클릭 전 = 하단 '' · 파티 깨짐 · 기존 '' · R1 '입장하기', 클릭 뒤 = 전부 '' (상세 화면 닫힘)
  param([scriptblock]$Block, [hashtable]$Queues = @{}, [hashtable]$Defaults = @{}, [switch]$NameFail)
  Reset-CaseState
  $script:otherNameReads = 0; $script:otherNameFail = [bool]$NameFail
  $script:regionDefaults = @{ 'before|하단' = ''; 'before|파티' = $partyBroken150; 'before|기존' = ''; 'before|R1' = '입장하기'; 'after|하단' = ''; 'after|파티' = ''; 'after|기존' = ''; 'after|R1' = '' }
  foreach ($key in @($Defaults.Keys)) { $script:regionDefaults[$key] = $Defaults[$key] }
  foreach ($name in @($Queues.Keys)) { Set-RegionQueue $name $Queues[$name] }
  $run = Invoke-VirtualCase -Body $Block -EventLimit 200
  return [pscustomobject]@{
    Row             = '{0}|클릭 {1}|안전 {2}|기존 {3}' -f $(if ($null -ne $run.Error) { "THROW<$($run.Error)>" } else { '끝' }), ($script:clicks -join ';'), $script:safeStopCount, $script:regionReadCount['기존']
    Events          = [string[]]@($script:events)
    Diagnostics     = Get-DiagnosticCount
    PartyReads      = $script:regionReadCount['파티']
    R1Before        = [int]$script:regionPhaseReads['before|R1']
    R1After         = [int]$script:regionPhaseReads['after|R1']
    ClickGapSeconds = $(if ($script:clickTimes.Count -ge 2) { ($script:clickTimes[1] - $script:clickTimes[0]).TotalSeconds } else { -1 })
    WrongGame       = $script:wrongGameCalls
    NameReads       = $script:otherNameReads
  }
}
$enterPointText = '{0},{1}' -f $ptPartyEnter[0], $ptPartyEnter[1]
$findPointText = '{0},{1}' -f $ptPartyFind[0], $ptPartyFind[1]
$c0 = Invoke-ClickCase -Block $headEnterBlock
Check-Equal "C0 고치기 전 재현: HEAD ⑤⑥ 은 150% 꼴에서 첫 회전에 '상세 화면 닫힘' 으로 끝남 · 클릭 0" $c0.Row '끝|클릭 |안전 0|기존 0'
$c1 = Invoke-ClickCase -Block $enterBlock
Check-Equal "C1 ⑤⑥ 150% 꼴: 클릭 1($enterPointText) · 종료 조건으로 끝남 · [진단] 1" ('{0}|D{1}' -f $c1.Row, $c1.Diagnostics) "끝|클릭 $enterPointText|안전 0|기존 0|D1"
$c2 = Invoke-ClickCase -Block $enterBlock -Defaults @{ 'before|하단' = $popupText }
Check-Equal 'C2 ⑤⑥ 처음부터 팝업: 클릭 0 · 파티 판독 0 (팝업이 단락)' ('{0}|파티 {1}' -f $c2.Row, $c2.PartyReads) '끝|클릭 |안전 0|기존 0|파티 0'
$c3 = Invoke-ClickCase -Block $enterBlock -Queues @{ '하단' = @('<fail>') }
Check-Equal "C3 ⑤⑥ 첫 회전 팝업 판독 실패: '하단!' 다음 곧바로 safestop(그 회전 버튼 판독 · 클릭 없음) → 다음 회전 파티 판독이 탐침 → 클릭 1" `
  ('{0}|{1}' -f $c3.Row, (@($c3.Events)[0..2] -join ',')) "끝|클릭 $enterPointText|안전 1|기존 0|하단!,safestop,파티"
$c4 = Invoke-ClickCase -Block $enterBlock -Queues @{ '파티' = @($partyBroken150, '<fail>') }
Check-Equal 'C4 ⑤⑥ 재클릭 조건의 파티 판독 실패: 그 회전 클릭 없이 다음 회전 클릭 1 · safestop 0' $c4.Row "끝|클릭 $enterPointText|안전 0|기존 0"
$c5 = Invoke-ClickCase -Block $findBlock
Check-Equal "C5 ⑦⑧ 150% 꼴: 클릭 1($findPointText)" $c5.Row "끝|클릭 $findPointText|안전 0|기존 0"
$c6 = Invoke-ClickCase -Block $findBlock -Defaults @{ 'before|파티' = '입장하기' }
Check-Equal 'C6 ⑦⑧ 1272 2버튼(파티 첫 판독 적중): 클릭 1 · 클릭 전 R1 판독 0 · 클릭 뒤 R1 판독 1 이상' `
  ('{0}|R1 전 {1}|R1 뒤 있음 {2}' -f $c6.Row, $c6.R1Before, ($c6.R1After -ge 1)) "끝|클릭 $findPointText|안전 0|기존 0|R1 전 0|R1 뒤 있음 True"
$c7 = Invoke-ClickCase -Block $enterBlock -Defaults @{ 'after|하단' = $popupText }
Check-Equal 'C7 ⑤⑥ 클릭 뒤 팝업: 클릭 1 · 클릭 뒤 R1 판독 0 (팝업이 단락)' ('{0}|R1 뒤 {1}' -f $c7.Row, $c7.R1After) "끝|클릭 $enterPointText|안전 0|기존 0|R1 뒤 0"
$c8 = Invoke-ClickCase -Block $enterBlock -Queues @{ '하단' = @('', '', '<fail>'); 'R1' = @('입장하기', '입장하기', '입장하기', '입장하기') }
Check-Equal "C8 ⑤⑥ 클릭 뒤 폴에서 팝업 판독 실패: 안쪽 폴을 끊고 바깥 재판독(팝업은 캡처 없이 거짓 · 파티 판독이 탐침 복구 · R1 '입장하기') → 클릭 2 · 두 클릭 사이 5초 미만" `
  ('{0}|사이 5초 미만 {1}|{2}' -f $c8.Row, (($c8.ClickGapSeconds -ge 0) -and ($c8.ClickGapSeconds -lt 5)), (Get-EventSpan $c8.Events '하단!' 2)) `
  "끝|클릭 $enterPointText;$enterPointText|안전 0|기존 0|사이 5초 미만 True|하단!,파티,R1,파티,R1,하단,click"
$c9 = Invoke-ClickCase -Block $enterBlock -Queues @{ '하단' = @('', '<fail>') }
Check-Equal "C9 ⑥ 'enter' 뒤 팝업 판독 실패: 그 회전 클릭 없음 → 다음 회전 ⑤(팝업은 캡처 없이 거짓 · 파티 판독이 탐침 복구) → ⑥(버튼 먼저 · 팝업 다음) → 클릭 1" `
  ('{0}|{1}' -f $c9.Row, (Get-EventSpan $c9.Events '하단!' 1)) "끝|클릭 $enterPointText|안전 0|기존 0|하단!,파티,R1,파티,R1,하단,click"
$c10 = Invoke-ClickCase -Block $enterBlock -NameFail
Check-Equal 'C10 ⑥ 던전 이름만 못 찍은 회전: 뒤의 버튼 · 팝업 판독이 캡처를 되살려도 그 회전은 누르지 않고 다음 회전에 누름 → 클릭 1 · 이름 판독 2' `
  ('{0}|이름 {1}' -f $c10.Row, $c10.NameReads) "끝|클릭 $enterPointText|안전 0|기존 0|이름 2"
$c11 = Invoke-ClickCase -Block $findBlock -NameFail
Check-Equal 'C11 ⑧ 던전 이름만 못 찍은 회전: 뒤의 버튼 판독이 캡처를 되살려도 그 회전은 누르지 않고 다음 회전에 누름 → 클릭 1 · 이름 판독 2' `
  ('{0}|이름 {1}' -f $c11.Row, $c11.NameReads) "끝|클릭 $findPointText|안전 0|기존 0|이름 2"
Check-Equal 'C 대역이 받은 게임 객체가 모두 같은 객체 (행 합계)' ((@($c0, $c1, $c2, $c3, $c4, $c5, $c6, $c7, $c8, $c9, $c10, $c11) | ForEach-Object { $_.WrongGame } | Measure-Object -Sum).Sum) 0

# ── W. 이동 갈래 판독 함수 (진짜 Read-AbyssMoveBranchKind - 호출 자리는 S3) ──
foreach ($functionName in @('Read-AbyssMoveBranchKind', 'Get-FreezeAdjustedDeadline')) { Invoke-Expression (Get-WorkerFunctionText $functionName) }
$timeoutMessage = '함께하기 하단 버튼 판독(이동 갈래) 대기 시간이 초과됐습니다.'
$otherMessage = '시험용 다른 예외 (창 좌표와 무관)'
function Invoke-ReadCase {
  # 1908 꼴 기본값: 파티 · 기존 깨짐 (R1 · 하단은 기본값 없음 - 차례를 다 쓰면 대역 소진 throw)
  # 행 출력 꼴: <반환> 또는 THROW<문구>|영역별 판독 수|탐침|안전 검사|입력|가상 벽시계
  param([hashtable]$Queues = @{}, [string[]]$Probes = @(), [int]$SafeStopThrowAt = 0, [int]$EventLimit = 400, [switch]$EnterFailing)
  Reset-CaseState
  $script:regionDefaults = @{ 'before|파티' = $broken1908; 'before|기존' = $broken1908 }
  foreach ($name in @($Queues.Keys)) { Set-RegionQueue $name $Queues[$name] }
  foreach ($probe in $Probes) { $script:probeQueue.Add($probe) }
  $script:safeStopThrowAt = $SafeStopThrowAt
  $script:readEnterFailing = [bool]$EnterFailing
  $run = Invoke-VirtualCase -EventLimit $EventLimit -Body {
    if ($script:readEnterFailing) { Register-CaptureFailure }   # 들어올 때 실패 중
    Read-AbyssMoveBranchKind -Game $script:caseGame
  }
  return [pscustomobject]@{
    Row       = '{0}|파티={1}|기존={2}|R1={3}|탐침={4}|안전={5}|입력={6}|{7}초' -f $(if ($null -ne $run.Error) { "THROW<$($run.Error)>" } else { "<$($run.Value)>" }),
      $script:regionReadCount['파티'], $script:regionReadCount['기존'], $script:regionReadCount['R1'], $script:probeCount, $script:safeStopCount, $script:inputCalls,
      ($script:vnow - $script:vbase).TotalSeconds.ToString('F1', [System.Globalization.CultureInfo]::InvariantCulture)
    Shape     = $(if ($null -eq $run.Error) { '{0}/{1}' -f @($run.Value).Count, ($run.Value -is [string]) } else { '' })
    Events    = [string[]]@($script:events)
    WrongGame = $script:wrongGameCalls
  }
}
function Format-ReadRow { param($Run) return ('{0}|{1}' -f $Run.Row, $Run.Shape) }
$w1 = Invoke-ReadCase -Queues @{ 'R1' = @('<fail>', '이동하기') } -Probes @('ok')
Check-Equal "W1 ① 통과 뒤 ② 의 R1 판독 실패 → 동결(안전 검사 1 · 탐침 ok) → 마감만(판독 0) → 'move'" (Format-ReadRow $w1) '<move>|파티=2|기존=2|R1=2|탐침=1|안전=1|입력=0|0.8초|1/True'
$w2 = Invoke-ReadCase -Queues @{ '파티' = @('<fail>'); 'R1' = @('이동하기') }
Check-Equal "W2 1회전 party 실패 · base 깨짐(성공) → 판정 버림(동결 없음) → 2회전 R1 '이동하기' → 'move'" (Format-ReadRow $w2) '<move>|파티=2|기존=2|R1=1|탐침=0|안전=0|입력=0|0.4초|1/True'
$w3 = Invoke-ReadCase -Queues @{ '파티' = @('<fail>'); '기존' = @('이동하기', '이동하기') }
Check-Equal "W3 1회전 party 실패 · base '이동하기'(게이트 전 'move') → 판정 버림 → 2회전이 실제로 다시 읽어 'move'" (Format-ReadRow $w3) '<move>|파티=2|기존=2|R1=0|탐침=0|안전=0|입력=0|0.4초|1/True'
$w4 = Invoke-ReadCase -Queues @{ 'R1' = @('입장하기') }
Check-Equal "W4 R1 '입장하기' → 'enter' (판독 1회전)" (Format-ReadRow $w4) '<enter>|파티=1|기존=1|R1=1|탐침=0|안전=0|입력=0|0.0초|1/True'
$w5 = Invoke-ReadCase -Queues @{ 'R1' = @('') }
Check-Equal "W5 R1 '' → '' (판독 1회전 - 종류 무관)" (Format-ReadRow $w5) '<>|파티=1|기존=1|R1=1|탐침=0|안전=0|입력=0|0.0초|1/True'
$w6 = Invoke-ReadCase -Queues @{ '파티' = @(@('<fail>') * 25) }
Check-Equal 'W6 같은 회전 복구만 계속 → 26번째 회전의 판독 전 마감(가상 10.0초)에서 시간 초과 throw · 판독 회전 25' (Format-ReadRow $w6) "THROW<$timeoutMessage>|파티=25|기존=25|R1=0|탐침=0|안전=0|입력=0|10.0초|"
$w7 = Invoke-ReadCase -Queues @{ '파티' = @('<fail>'); '기존' = @('<fail>'); 'R1' = @('이동하기') } -Probes (@(@('fail') * 149) + @('ok')) -EventLimit 2000
Check-Equal "W7 둘 다 실패 → 동결 150회전(가상 60초) → 마감만(조정 마감 ≈ 시작 + 10초 + 실패 누적 60초) → 'move'" (Format-ReadRow $w7) '<move>|파티=2|기존=2|R1=1|탐침=150|안전=150|입력=0|60.4초|1/True'
$w8 = Invoke-ReadCase -Queues @{ '파티' = @(@('<fail>') * 25); '기존' = (@(@('<fail>', $broken1908) * 12) + @('<fail>')) } -Probes @(@('ok') * 13)
Check-Equal "W8 교대('둘 다 실패' → 동결 · 탐침 ok → 마감만 → '같은 회전 복구') → 판정 0 · 시간 초과 문구로 throw(13번째 교대의 같은 회전 복구 회전 서두 15.2초)" (Format-ReadRow $w8) `
  "THROW<$timeoutMessage>|파티=25|기존=25|R1=0|탐침=13|안전=13|입력=0|15.2초|"
$w9 = Invoke-ReadCase -EnterFailing -Probes @('ok') -Queues @{ 'R1' = @('이동하기') }
Check-Equal "W9 실패 중 진입 → 1회전 동결(판독 0 · 탐침 ok) → 2회전 마감만 → 3회전 'move' · 탐침 전 판독 0" ('{0}|{1}' -f (Format-ReadRow $w9), ($w9.Events -join ',')) `
  '<move>|파티=1|기존=1|R1=1|탐침=1|안전=1|입력=0|0.8초|1/True|safestop,probe:ok,파티,기존,R1'
$w10 = Invoke-ReadCase -Queues @{ '파티' = @(@('<fail>') * 25); '기존' = @(@('<fail>') * 25) } -Probes @(@('ok') * 25)
Check-Equal "W10 탐침 교대('둘 다 실패' → 동결 · 탐침 ok → 마감만) → 26번째 교대의 판독 회전 서두(비실패 10초 · 실패 누적 10초 = 20.0초)에서 시간 초과 throw" (Format-ReadRow $w10) `
  "THROW<$timeoutMessage>|파티=25|기존=25|R1=0|탐침=25|안전=25|입력=0|20.0초|"
$w11 = Invoke-ReadCase -Queues @{ '파티' = @('<rect>'); 'R1' = @('이동하기') } -Probes @('ok')
Check-Equal "W11 창 좌표 throw(이번 판독이 등록한 창 소실) → catch → 동결(탐침 ok) → 마감만 → 'move'" (Format-ReadRow $w11) '<move>|파티=2|기존=1|R1=1|탐침=1|안전=1|입력=0|0.8초|1/True'
$w12a = Invoke-ReadCase -Queues @{ '파티' = @('<rect-other>') }
Check-Equal 'W12a 창 소실 등록 · 다른 문구 → 그 문구 그대로 다시 던짐' (Format-ReadRow $w12a) "THROW<$otherMessage>|파티=1|기존=0|R1=0|탐침=0|안전=0|입력=0|0.0초|"
$w12b = Invoke-ReadCase -Queues @{ '파티' = @('<min-rect>') }
Check-Equal 'W12b 원인 gameMinimized · 공용 판독 문구 → 그 문구 그대로 다시 던짐' (Format-ReadRow $w12b) "THROW<$rectMessage>|파티=1|기존=0|R1=0|탐침=0|안전=0|입력=0|0.0초|"
$w12c = Invoke-ReadCase -Queues @{ '파티' = @('<bare-rect>') }
Check-Equal 'W12c 등록 없음(플래그 거짓 · 일련번호 그대로) · 공용 판독 문구 → 그 문구 그대로 다시 던짐' (Format-ReadRow $w12c) "THROW<$rectMessage>|파티=1|기존=0|R1=0|탐침=0|안전=0|입력=0|0.0초|"
$w13 = Invoke-ReadCase -Queues @{ '파티' = @(@('<fail>') * 25); 'R1' = @('이동하기') }
Check-Equal "W13 같은 회전 복구 25번 뒤 유효 판독을 대역에 두어도 26번째 회전의 판독 전 마감(10.0초)에서 throw · R1 판독 0" (Format-ReadRow $w13) `
  "THROW<$timeoutMessage>|파티=25|기존=25|R1=0|탐침=0|안전=0|입력=0|10.0초|"
$w14 = Invoke-ReadCase -Queues @{ '파티' = @('<fail>'); '기존' = @('<fail>') } -Probes @(@('fail') * 4) -SafeStopThrowAt 5
Check-Equal 'W14 영구 실패 → 안전 검사 다섯째 부름의 정지(EXIT4)가 그대로 나감 (제한 catch 밖) · 판독 회전 1 · 탐침 4' (Format-ReadRow $w14) 'THROW<EXIT4>|파티=1|기존=1|R1=0|탐침=4|안전=5|입력=0|1.6초|'
$w15 = Invoke-ReadCase -Queues @{ 'R1' = @('<+11>이동하기') }
Check-Equal "W15 느린 첫 판독(가상 11초)의 유효 판정 → 'move' (마감은 판독 전에만 봄)" (Format-ReadRow $w15) '<move>|파티=1|기존=1|R1=1|탐침=0|안전=0|입력=0|11.0초|1/True'
# W16: 탐침 뒤 회전의 마감 검사를 행동으로 고정 (구현 리뷰 25 - 빼면 400ms 더 쉬고 다음 회전 판독 전 검사에서 11.8초에 throw)
#   느린 판독은 11초로 둠 - 10 이면 조정 마감 10.4 와 같은 시각(-ge 경계)에 걸리고, 9 이하면 R1 대역을 다 써 다른 동작이 됨
$w16 = Invoke-ReadCase -Queues @{ '기존' = @("<+11>$broken1908"); 'R1' = @('<fail>') } -Probes @('ok')
Check-Equal "W16 느린 판독(가상 11초) 뒤 같은 회전 R1 캡처 실패 → 동결(탐침 ok) → 탐침 뒤 회전이 새 판독 없이 조정 마감(10 + 실패 0.4 = 10.4초)에서 throw - 11.4초" (Format-ReadRow $w16) `
  "THROW<$timeoutMessage>|파티=1|기존=1|R1=1|탐침=1|안전=1|입력=0|11.4초|"
Check-Equal 'W 대역이 받은 게임 객체가 모두 같은 객체 (행 합계)' ((@($w1, $w2, $w3, $w4, $w5, $w6, $w7, $w8, $w9, $w10, $w11, $w12a, $w12b, $w12c, $w13, $w14, $w15, $w16) | ForEach-Object { $_.WrongGame } | Measure-Object -Sum).Sum) 0

# ── D. 함께하기 도착 대기 (소스의 도착 대기 문장 그대로 · 진짜 Wait-ForScreen · 진짜 판독 사슬 - 공용 판독 하나만 대역) ──
foreach ($functionName in @('Wait-ForScreen', 'Test-DetailScreen')) { Invoke-Expression (Get-WorkerFunctionText $functionName) }
$refocusEverySeconds = 0   # 주기 전면화는 이 시험의 대상이 아님 (대역이 시각을 되돌리지 않아 헛돌기를 막음)
$arriveBlock = [scriptblock]::Create($arriveWaitCalls[0].Extent.Text)
$headArriveBlock = [scriptblock]::Create("Wait-ForScreen -Game `$game -TimeoutSeconds `$timeoutTravel -Description '던전 도착(상세 화면)' -Condition { $headArriveConditionText }")
$arriveTimeoutText = 'THROW<던전 도착(상세 화면) 대기 시간이 초과됐습니다.>'
# 실기 판 2 의 원문 (1908 창 · 창 DPI 96 2버튼 '입장하기')
$arriveParty = 'spaceo`자6`기'; $arriveBase = 'Space일장6\기'
function Invoke-ArriveCase {
  # 판독 기본값 = 실기 판 2 의 도착 화면. 행 출력 꼴: 끝 또는 THROW<문구>|영역별 판독 수|안전 검사|가상 벽시계 ('!' 가 붙은 사건 = 그 영역의 캡처 실패)
  param([scriptblock]$Block, [hashtable]$Queues = @{}, [hashtable]$Defaults = @{}, [switch]$EnterFailing, [int]$EventLimit = 4000)
  Reset-CaseState
  $script:regionDefaults = @{ 'before|파티' = $arriveParty; 'before|기존' = $arriveBase; 'before|R1' = '입장하기' }
  foreach ($key in @($Defaults.Keys)) { $script:regionDefaults[$key] = $Defaults[$key] }
  foreach ($name in @($Queues.Keys)) { Set-RegionQueue $name $Queues[$name] }
  $script:arriveCaseBlock = $Block; $script:caseEnterFailing = [bool]$EnterFailing
  $run = Invoke-VirtualCase -EventLimit $EventLimit -Body {
    if ($script:caseEnterFailing) { Register-CaptureFailure }   # 이동 루프가 실패 중에 30초 마감으로 끝난 꼴 (가상 시계 안에서 등록 - 실제 시각이 섞이면 실패 누적이 틀어짐)
    . $script:arriveCaseBlock
  }
  return [pscustomobject]@{
    Row       = '{0}|파티={1}|기존={2}|R1={3}|안전={4}|{5}초' -f $(if ($null -ne $run.Error) { "THROW<$($run.Error)>" } else { '끝' }),
      $script:regionReadCount['파티'], $script:regionReadCount['기존'], $script:regionReadCount['R1'], $script:safeStopCount,
      ($script:vnow - $script:vbase).TotalSeconds.ToString('F1', [System.Globalization.CultureInfo]::InvariantCulture)
    Events    = ($script:events -join ',')
    Hits      = (@($script:logLines | Where-Object { $_.StartsWith('[진단] 함께하기 하단 버튼 둘째 판독 적중') }) -join ';')
    Recovered = @($script:logLines | Where-Object { $_ -eq $recoveryMessage }).Count   # 실패 중이던 화면을 성공 판독이 되살린 횟수
    FailTotal = ([double]$script:captureFailTotalMs / 1000).ToString('F1', [System.Globalization.CultureInfo]::InvariantCulture)
    WrongGame = $script:wrongGameCalls
  }
}
$arriveHitText = "[진단] 함께하기 하단 버튼 둘째 판독 적중 - 도착 대기 '입장' (둘째 판독 '입장하기')"
$d0 = Invoke-ArriveCase -Block $headArriveBlock
Check-Equal 'D0 고치기 전 재현: 옛 도착 조건은 판 2 화면에서 180초 시간 초과 (R1 은 읽지 않음)' $d0.Row "$arriveTimeoutText|파티=450|기존=450|R1=0|안전=0|180.0초"
$d1 = Invoke-ArriveCase -Block $arriveBlock
Check-Equal 'D1 판 2 화면: 첫 회전 통과 - 옛 두 판독이 먼저, 둘 다 못 맞춘 뒤에만 둘째 판독 · 적중 줄 1' ('{0}|{1}|{2}' -f $d1.Row, $d1.Events, $d1.Hits) "끝|파티=2|기존=1|R1=1|안전=0|0.0초|파티,기존,파티,R1|$arriveHitText"
$d2 = Invoke-ArriveCase -Block $arriveBlock -Queues @{ '파티' = @('', '', '', '', '', '', '', '', '', ''); '기존' = @('', '', '', '', ''); 'R1' = @('', '', '', '', '') }
Check-Equal 'D2 필드 5회전(모두 빈 판독) 뒤 도착: 6회전째 통과 · 적중 줄 1' ('{0}|{1}' -f $d2.Row, $d2.Hits) "끝|파티=12|기존=6|R1=6|안전=0|2.0초|$arriveHitText"
$d3 = Invoke-ArriveCase -Block $arriveBlock -Queues @{ '파티' = @('당하기'); '기존' = @('입장하기'); 'R1' = @('<rect>') }
Check-Equal "D3 기존 영역만 '입장하기' (11-27 그림 꼴): 옛 판독이 받아 통과 · 둘째 판독 0회(예약해 둔 창 좌표 throw 에 닿지 않음) · 적중 줄 0" ('{0}|{1}' -f $d3.Row, $d3.Hits) '끝|파티=1|기존=1|R1=0|안전=0|0.0초|'
$d3b = Invoke-ArriveCase -Block $arriveBlock -Queues @{ '파티' = @('입장하기'); '기존' = @('<rect>'); 'R1' = @('<rect>') }
Check-Equal "D3b 파티 영역이 '입장하기': 나머지 두 영역은 읽지 않고 통과 (예전과 같은 단락 평가)" $d3b.Row '끝|파티=1|기존=0|R1=0|안전=0|0.0초'
$d3c = Invoke-ArriveCase -Block $arriveBlock -Queues @{ '파티' = @('', '입장하기'); 'R1' = @('<rect>') }
Check-Equal "D3c 옛 두 판독이 못 맞춘 사이 화면이 열려 판정 함수의 첫 판독(파티)이 '입장하기' 를 읽음: 첫 회전 통과 · R1 0회 · 적중 줄 0" ('{0}|{1}|{2}' -f $d3c.Row, $d3c.Events, $d3c.Hits) '끝|파티=2|기존=1|R1=0|안전=0|0.0초|파티,기존,파티|'
$d4 = Invoke-ArriveCase -Block $arriveBlock -Defaults @{ 'before|파티' = '이동하기'; 'before|기존' = '이동하기'; 'before|R1' = '이동하기' }
Check-Equal "D4 '이동하기' 가 남은 화면: 도착으로 보지 않음(180초 시간 초과) · '이동' 적중 줄 1" ('{0}|{1}' -f $d4.Row, $d4.Hits) `
  "$arriveTimeoutText|파티=900|기존=450|R1=450|안전=0|180.0초|[진단] 함께하기 하단 버튼 둘째 판독 적중 - 도착 대기 '이동' (둘째 판독 '이동하기')"
$d5 = Invoke-ArriveCase -Block $arriveBlock -Defaults @{ 'before|파티' = ''; 'before|기존' = ''; 'before|R1' = '자동입장합니다' }
Check-Equal "D5 옛 두 판독이 못 맞추고 R1 에 매칭 문구 '…입장합니다': 도착으로 보지 않음(좁은 꼴) · 적중 줄 0" ('{0}|{1}' -f $d5.Row, $d5.Hits) "$arriveTimeoutText|파티=900|기존=450|R1=450|안전=0|180.0초|"
# D6 캡처 실패 (설계 보충 1 6절 표) - 옛 두 판독에서 실패가 등록된 회전은 더 읽지 않아 예전 판정 · 동결 그대로, 둘 다 성공 · 불일치일 때만 더 읽음
$d6a = Invoke-ArriveCase -Block $arriveBlock -Queues @{ '파티' = @('<fail>'); '기존' = @('입장하기') }
Check-Equal "D6a 파티 실패 → 기존 '입장하기'(성공한 캡처): 같은 회전 통과 (예전과 같음)" $d6a.Row '끝|파티=1|기존=1|R1=0|안전=0|0.0초'
$d6b = Invoke-ArriveCase -Block $arriveBlock -Queues @{ '파티' = @('<fail>') }
Check-Equal 'D6b 파티 실패 → 기존 불일치(성공): 그 회전은 더 읽지 않음 · 동결 없음(예전과 같음) → 다음 회전 통과' ('{0}|{1}' -f $d6b.Row, $d6b.Events) '끝|파티=3|기존=2|R1=1|안전=0|0.4초|파티!,기존,파티,기존,파티,R1'
$d6c = Invoke-ArriveCase -Block $arriveBlock -Queues @{ '파티' = @('<fail>'); '기존' = @('<fail>') }
Check-Equal 'D6c 파티 · 기존 모두 실패: 동결(안전 검사 1) → 다음 회전 통과' ('{0}|{1}' -f $d6c.Row, $d6c.Events) '끝|파티=3|기존=2|R1=1|안전=1|0.4초|파티!,기존!,safestop,파티,기존,파티,R1'
$d6d = Invoke-ArriveCase -Block $arriveBlock -Queues @{ '기존' = @('<fail>') }
Check-Equal 'D6d 파티 불일치(성공) → 기존 실패: 더 읽지 않고 동결(예전과 같음) → 다음 회전 통과' ('{0}|{1}' -f $d6d.Row, $d6d.Events) '끝|파티=3|기존=2|R1=1|안전=1|0.4초|파티,기존!,safestop,파티,기존,파티,R1'
$d6e = Invoke-ArriveCase -Block $arriveBlock -Queues @{ '파티' = @('', '<fail>') }
Check-Equal 'D6e 옛 두 판독은 불일치(성공) · 판정 함수의 첫 판독이 실패: 둘째 판독 없이 동결(새로 생긴 동결) → 다음 회전 통과' ('{0}|{1}' -f $d6e.Row, $d6e.Events) '끝|파티=4|기존=2|R1=1|안전=1|0.4초|파티,기존,파티!,safestop,파티,기존,파티,R1'
$d6f = Invoke-ArriveCase -Block $arriveBlock -Queues @{ 'R1' = @('<fail>') }
Check-Equal 'D6f 옛 두 판독은 불일치(성공) · R1 이 실패: 동결(새로 생긴 동결) → 다음 회전 통과' ('{0}|{1}' -f $d6f.Row, $d6f.Events) '끝|파티=4|기존=2|R1=2|안전=1|0.4초|파티,기존,파티,R1!,safestop,파티,기존,파티,R1'
$d6g = Invoke-ArriveCase -Block $arriveBlock -Queues @{ 'R1' = @('<fail>', '<fail>', '<fail>') } -Defaults @{ 'before|파티' = ''; 'before|기존' = ''; 'before|R1' = '' }
Check-Equal 'D6g R1 실패 3회전 뒤 필드가 이어짐: 실패 회전마다 안전 검사 1 · 마감은 마지막 실패 회전부터 180초' $d6g.Row "$arriveTimeoutText|파티=904|기존=452|R1=452|안전=3|180.8초"
$d6h = Invoke-ArriveCase -Block $arriveBlock -EnterFailing
Check-Equal 'D6h 캡처 실패 중에 들어왔지만 첫 판독이 되살림: 그 회전에 둘째 판독까지 해 통과 (실패 플래그가 아니라 그 회전의 새 실패만 봄)' ('{0}|{1}|복구 {2}회 · 실패 누적 {3}초' -f $d6h.Row, $d6h.Events, $d6h.Recovered, $d6h.FailTotal) '끝|파티=2|기존=1|R1=1|안전=0|0.0초|파티,기존,파티,R1|복구 1회 · 실패 누적 0.0초'
$d7 = Invoke-ArriveCase -Block $arriveBlock -Queues @{ 'R1' = @('<rect>') }
Check-Equal 'D7 옛 두 판독이 모두 못 맞춘 뒤 R1 에서 창 좌표 throw: 그대로 올라감 (이 대기는 받지 않음 - 파티 · 기존 판독과 같음)' $d7.Row "THROW<$rectMessage>|파티=2|기존=1|R1=1|안전=0|0.0초"
Check-Equal 'D 대역이 받은 게임 객체가 모두 같은 객체 (행 합계)' ((@($d0, $d1, $d2, $d3, $d3b, $d3c, $d4, $d5, $d6a, $d6b, $d6c, $d6d, $d6e, $d6f, $d6g, $d6h, $d7) | ForEach-Object { $_.WrongGame } | Measure-Object -Sum).Sum) 0

# ── E. 혼자하기 도착 대기 (소스의 두 문장 그대로 - 클릭 0회 throw if · 도착 대기) ──
# 커서 가림 흉내: 커서가 글자 위(단계 before)면 기존 영역 = 실기 판 3 원문 '입#k71', 대피가 먹으면 단계가 after 로 바뀌어 '입장하기'
$soloArriveStart = $soloMoveStatements[$soloWhileIndex + 1].Extent.StartOffset
$soloArriveText = $workerText.Substring($soloArriveStart, $soloArriveCalls[0].Extent.EndOffset - $soloArriveStart)
$soloArriveBlock = [scriptblock]::Create($soloArriveText)
# 고치기 전 문장 (대피 없이 판독만 - 시험 안에 고정)
$headSoloArriveBlock = [scriptblock]::Create("Wait-ForScreen -Game `$game -TimeoutSeconds `$timeoutTravel -Description '던전 도착(상세 화면의 입장하기 버튼)' -Condition { Test-DetailScreen -Game `$game }")
$soloTimeoutText = 'THROW<던전 도착(상세 화면의 입장하기 버튼) 대기 시간이 초과됐습니다.>'
function Invoke-SoloArriveCase {
  # 행 출력 꼴: 끝 또는 THROW<문구>|대피 수|기존 판독 수|안전 검사|가상 벽시계
  # -ParkQueue = 대피 부름마다의 결과('ok' 커서가 나감 · 'fail' 그대로 · 'yield<N>' 조작이 끝나길 N초 기다린 뒤 나감), 비면 -ParkDefault · -ParkEmits = 대피가 값을 냄
  param([scriptblock]$Block, [hashtable]$Queues = @{}, [string]$CoveredText = '입#k71', [string]$UncoveredText = '입장하기', [string[]]$ParkQueue = @(), [string]$ParkDefault = 'ok', [switch]$ParkEmits, [switch]$NoMoveClick, [switch]$EnterFailing)
  Reset-CaseState
  $script:regionDefaults = @{ 'before|기존' = $CoveredText; 'after|기존' = $UncoveredText }
  foreach ($name in @($Queues.Keys)) { Set-RegionQueue $name $Queues[$name] }
  $script:parkCount = 0; $script:parkQueue = New-StringList $ParkQueue; $script:parkDefault = $ParkDefault; $script:parkEmits = [bool]$ParkEmits
  $script:parkPhases = New-StringList   # 대피를 부를 때 커서 자리 (before = 글자 위 · after = 창 밖)
  $script:soloBlock = $Block; $script:soloMoveClicked = -not $NoMoveClick; $script:caseEnterFailing = [bool]$EnterFailing
  function Move-CursorOutsideGame {
    # 워커 함수의 결과만 흉내 냅니다 (조작을 기다린 시간은 양보 누적에 더해짐)
    param($Game)
    Note-CaseGame $Game
    $script:parkCount++
    $script:parkPhases.Add($script:clickPhase)
    Add-CaseEvent 'park'
    $outcome = $script:parkDefault
    if ($script:parkQueue.Count -gt 0) { $outcome = $script:parkQueue[0]; $script:parkQueue.RemoveAt(0) }
    if ($outcome.StartsWith('yield')) {
      $yieldSeconds = [int]$outcome.Substring(5)
      $script:vnow = $script:vnow.AddTicks([long]$yieldSeconds * [TimeSpan]::TicksPerSecond)
      $script:userYieldTotalMs = [double]$script:userYieldTotalMs + (1000 * $yieldSeconds); $script:userTouchTotalMs = [double]$script:userTouchTotalMs + (1000 * $yieldSeconds)
    }
    if ($outcome -ne 'fail') { $script:clickPhase = 'after' }
    if ($script:parkEmits) { '시험용 대피 출력' }
  }
  $run = Invoke-VirtualCase -EventLimit 4000 -Body {
    if ($script:caseEnterFailing) { Register-CaptureFailure }   # 이동 루프가 실패 중에 30초 마감으로 끝난 꼴 (D 와 같이 가상 시계 안에서)
    $moveClicked = $script:soloMoveClicked
    . $script:soloBlock
  }
  return [pscustomobject]@{
    Row       = '{0}|대피={1}|기존={2}|안전={3}|{4}초' -f $(if ($null -ne $run.Error) { "THROW<$($run.Error)>" } else { '끝' }), $script:parkCount, $script:regionReadCount['기존'], $script:safeStopCount,
      ($script:vnow - $script:vbase).TotalSeconds.ToString('F1', [System.Globalization.CultureInfo]::InvariantCulture)
    Events    = ($script:events -join ',')
    Phases    = ($script:parkPhases -join ',')
    OutReads  = [int]$script:regionPhaseReads['after|기존']   # 커서가 창 밖일 때 읽은 횟수
    FailTotal = ([double]$script:captureFailTotalMs / 1000).ToString('F1', [System.Globalization.CultureInfo]::InvariantCulture)
    WrongGame = $script:wrongGameCalls
  }
}
$e0 = Invoke-SoloArriveCase -Block $headSoloArriveBlock
Check-Equal 'E0 고치기 전 재현: 커서가 글자를 덮은 도착 화면(판 3)에서 180초 시간 초과' $e0.Row "$soloTimeoutText|대피=0|기존=450|안전=0|180.0초"
$e1 = Invoke-SoloArriveCase -Block $soloArriveBlock
Check-Equal 'E1 같은 화면: 대피 → 판독 → 첫 회전 통과' ('{0}|{1}' -f $e1.Row, $e1.Events) '끝|대피=1|기존=1|안전=0|0.0초|park,기존'
$e2 = Invoke-SoloArriveCase -Block $soloArriveBlock -ParkQueue @('fail')
Check-Equal 'E2 첫 대피가 먹지 않음: 다음 회전에 다시 대피해 통과' ('{0}|{1}' -f $e2.Row, $e2.Events) '끝|대피=2|기존=2|안전=0|0.4초|park,기존,park,기존'
$e2b = Invoke-SoloArriveCase -Block $soloArriveBlock -ParkDefault 'fail'
Check-Equal 'E2b 대피가 계속 먹지 않음: 예전처럼 180초 시간 초과 (다른 예외 없음)' $e2b.Row "$soloTimeoutText|대피=450|기존=450|안전=0|180.0초"
$e3 = Invoke-SoloArriveCase -Block $soloArriveBlock -ParkQueue @('yield40') -UncoveredText ''
Check-Equal 'E3 첫 대피가 조작을 40초 기다림 · 그 뒤 도착하지 않음: 마감이 그만큼만 늘어 벽시계 220초에 시간 초과 (두 번 더하지 않음)' $e3.Row "$soloTimeoutText|대피=450|기존=450|안전=0|220.0초"
$e3b = Invoke-SoloArriveCase -Block $soloArriveBlock -ParkQueue @('yield40') -Queues @{ '기존' = @('<fail>') } -UncoveredText ''
Check-Equal 'E3b 첫 대피가 조작을 40초 기다린 뒤 판독이 실패 · 그 뒤 도착하지 않음: 실패 회전이 새로 잡은 마감에 앞 양보를 또 더하지 않아 벽시계 220초에 시간 초과' $e3b.Row "$soloTimeoutText|대피=449|기존=450|안전=1|220.0초"
$e4 = Invoke-SoloArriveCase -Block $soloArriveBlock -UncoveredText '이동하기'
Check-Equal "E4 '이동하기' 가 남은 화면: 도착으로 보지 않음(180초 시간 초과)" $e4.Row "$soloTimeoutText|대피=450|기존=450|안전=0|180.0초"
$e5 = Invoke-SoloArriveCase -Block $soloArriveBlock -Queues @{ '기존' = @('<cover>') }
Check-Equal 'E5 이동 중 사용자가 커서를 다시 글자 자리에 둔 채 손을 뗌: 다음 회전에 다시 대피해 통과' ('{0}|{1}|대피 때 커서 {2}|커서가 밖일 때 판독 {3}' -f $e5.Row, $e5.Events, $e5.Phases, $e5.OutReads) `
  '끝|대피=2|기존=2|안전=0|0.4초|park,기존,park,기존|대피 때 커서 before,before|커서가 밖일 때 판독 2'
$e6 = Invoke-SoloArriveCase -Block $soloArriveBlock -EnterFailing -Queues @{ '기존' = @('<fail>') }
Check-Equal 'E6 캡처 실패 중에 들어옴: 실패 중에는 대피 0회 · 판독은 계속(복구 탐침) · 안전 검사 → 되살아난 회전은 가린 글이라 불일치 → 다음 회전에 대피하고 통과' ('{0}|{1}|실패 누적 {2}초' -f $e6.Row, $e6.Events, $e6.FailTotal) `
  '끝|대피=1|기존=3|안전=1|0.8초|기존!,safestop,기존,park,기존|실패 누적 0.4초'
$e6b = Invoke-SoloArriveCase -Block $soloArriveBlock -Queues @{ '기존' = @('<fail>') }
Check-Equal 'E6b 대피 뒤 판독이 실패: 동결(안전 검사 1) → 다음 회전은 대피 없이 판독만 해 통과' ('{0}|{1}' -f $e6b.Row, $e6b.Events) '끝|대피=1|기존=2|안전=1|0.4초|park,기존!,safestop,기존'
$e7 = Invoke-SoloArriveCase -Block $soloArriveBlock -NoMoveClick
Check-Equal 'E7 이동 클릭 0회: 예전 예외로 곧바로 끝남 · 대피 0 · 도착 판독 0' ('{0}|{1}' -f $e7.Row.StartsWith("THROW<$noClickPrefix"), $e7.Row.Substring($e7.Row.IndexOf('>|') + 2)) 'True|대피=0|기존=0|안전=0|0.0초'
$e8 = Invoke-SoloArriveCase -Block $soloArriveBlock -ParkEmits -UncoveredText ''
Check-Equal 'E8 대피가 값을 내도 도착으로 보지 않음: 필드가 이어지면 180초 시간 초과 (조건 블록의 출력이 곧 판정이라 대피의 출력은 버림)' $e8.Row "$soloTimeoutText|대피=450|기존=450|안전=0|180.0초"
Check-Equal 'E 대역이 받은 게임 객체가 모두 같은 객체 (행 합계)' ((@($e0, $e1, $e2, $e2b, $e3, $e3b, $e4, $e5, $e6, $e6b, $e7, $e8) | ForEach-Object { $_.WrongGame } | Measure-Object -Sum).Sum) 0

# ── LM. 파티장의 시작 화면 판독 (구현 단위 ⑥d · 명세 8.3 - 파티 없이 시작해 멈춘 판을 그 화면 그대로 다시 시작하면 '<' · 카드 · 탭을 누르기 전에 같은 안내로 멈춤) ──
foreach ($functionName in @('Get-DetailTitleText', 'Test-AbyssKnownDetailScreen', 'Invoke-AbyssBackRefocus', 'Test-AbyssPartyLeaderRun')) { Invoke-Expression (Get-WorkerFunctionText $functionName) }
# 새 판독 함수는 본문 그대로 새 이름으로 싣고, 원래 이름은 부른 수만 세는 얇은 감싸개로 둡니다 (우연한 만남 · 파티 찾기 · 혼자하기는 부르지 않아야 함)
$leaderStartText = Get-WorkerFunctionText 'Read-AbyssLeaderStartScreen'
$leaderStartHead = 'function Read-AbyssLeaderStartScreen {'
Check-Equal 'LM 셋업: 시작 화면 판독 함수 머리 1곳 (새 이름으로 바꿀 자리)' ([regex]::Matches($leaderStartText, [regex]::Escape($leaderStartHead)).Count) 1
Invoke-Expression ($leaderStartText.Replace($leaderStartHead, 'function Invoke-WorkerLeaderStartScreen {'))
function Read-AbyssLeaderStartScreen { param($Game) $script:leaderStartCalls++; return (Invoke-WorkerLeaderStartScreen -Game $Game) }
foreach ($constantName in @('$rgDetailTitle', '$ptDetailBack', '$ptPartyTab', '$ptSoloTab', '$timeoutAbyssSelect', '$timeoutDetail')) {
  $sourceAssignments = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq $constantName) })
  if ($sourceAssignments.Count -ne 1) { "FAIL LM 셋업: 워커 최상위의 $constantName 대입문이 1곳이 아닙니다 ($($sourceAssignments.Count)곳)"; exit 1 }
  Invoke-Expression $sourceAssignments[0].Extent.Text
}
$script:regionByX[[int]$rgDetailTitle[0]] = '제목'
Check-Equal 'LM 셋업: 제목 영역의 x 가 앞 네 영역과 다름' $script:regionByX.Count 5
$leaderPopupBottom = '취소 Space 우연한 만남으로 입장'     # '같이 할 동료가 필요합니다' 팝업의 하단 판독 (2026-09-16 01:21 실측 원문)
$leaderTimeoutMessage = '파티장 시작 화면 판독 대기 시간이 초과됐습니다.'
$leaderStopLine = '[완료] 파티 없이 파티장으로 시작했습니다 - 게임에서 파티를 짠 뒤 다시 시작해 주세요'   # 명세 9절 M4 (고정 사본)

# LM8 - 판독 함수 혼자. 행 출력 꼴: <제목|팝업> 또는 THROW<문구>|제목 판독 수|하단 판독 수|탐침|안전 검사|입력|가상 벽시계 (W 와 같은 꼴)
function Invoke-LeaderReadCase {
  param([hashtable]$Queues = @{}, [hashtable]$Defaults = @{}, [string[]]$Probes = @(), [int]$SafeStopThrowAt = 0, [int]$EventLimit = 400, [switch]$EnterFailing)
  Reset-CaseState
  foreach ($key in @($Defaults.Keys)) { $script:regionDefaults["before|$key"] = $Defaults[$key] }
  foreach ($name in @($Queues.Keys)) { Set-RegionQueue $name $Queues[$name] }
  foreach ($probe in $Probes) { $script:probeQueue.Add($probe) }
  $script:safeStopThrowAt = $SafeStopThrowAt
  $script:readEnterFailing = [bool]$EnterFailing
  $run = Invoke-VirtualCase -EventLimit $EventLimit -Body {
    if ($script:readEnterFailing) { Register-CaptureFailure }   # 들어올 때 실패 중
    Read-AbyssLeaderStartScreen -Game $script:caseGame
  }
  $resultText = $(if ($null -ne $run.Error) { "THROW<$($run.Error)>" } elseif ($run.Value -isnot [hashtable]) { '<모양 다름>' } else { '<{0}|{1}>' -f $run.Value.Title, $run.Value.PartyNeeded })
  return [pscustomobject]@{
    Row       = '{0}|제목={1}|하단={2}|탐침={3}|안전={4}|입력={5}|{6}초' -f $resultText, [int]$script:regionReadCount['제목'], $script:regionReadCount['하단'], $script:probeCount, $script:safeStopCount, $script:inputCalls,
      ($script:vnow - $script:vbase).TotalSeconds.ToString('F1', [System.Globalization.CultureInfo]::InvariantCulture)
    Keys      = $(if ($run.Value -is [hashtable]) { Join-Ordinal @($run.Value.Keys) } else { '' })
    Events    = ($script:events -join ',')
    WrongGame = $script:wrongGameCalls
  }
}
$lm8a = Invoke-LeaderReadCase -Defaults @{ '제목' = ''; '하단' = '' }
Check-Equal 'LM8 (가) 제목 빈 글자 · 하단에 두 낱말 없음 → 그대로 · 팝업 거짓 · 한 회전(제목 → 하단)' ('{0}|{1}|{2}' -f $lm8a.Row, $lm8a.Keys, $lm8a.Events) '<|False>|제목=1|하단=1|탐침=0|안전=0|입력=0|0.0초|PartyNeeded,Title|제목,하단'
$lm8a2 = Invoke-LeaderReadCase -Defaults @{ '제목' = '!힌 어비스'; '하단' = 'Space 우연한 만남' }
Check-Equal "LM8 (가) 제목 = 선택 화면 글자(공백만 뺌) · 하단에 '만남' 만('입장' 없음) → 그대로 · 팝업 거짓" $lm8a2.Row '<!힌어비스|False>|제목=1|하단=1|탐침=0|안전=0|입력=0|0.0초'
$lm8b = Invoke-LeaderReadCase -Defaults @{ '제목' = '허상의 정박지' } -Queues @{ '하단' = @('<fail>') } -Probes @('fail') -SafeStopThrowAt 2
Check-Equal 'LM8 (나) 동결 중 안전 확인이 끝냄(게임 종료) → 그 종료가 그대로 나감 (제한 catch 밖) · 판독 회전 1' $lm8b.Row 'THROW<EXIT4>|제목=1|하단=1|탐침=1|안전=2|입력=0|0.4초'
$lm8c1 = Invoke-LeaderReadCase -Defaults @{ '하단' = '' } -Queues @{ '제목' = @(@('<fail>') * 25) } -Probes @(@('ok') * 25)
Check-Equal 'LM8 (다) 제목 실패 ↔ 탐침 복구가 번갈아 이어짐 → 조정 10초(비실패 10초 · 실패 누적 10초)에 오류 문구 · 하단 판독 0' $lm8c1.Row "THROW<$leaderTimeoutMessage>|제목=25|하단=0|탐침=25|안전=25|입력=0|20.0초"
$lm8c2 = Invoke-LeaderReadCase -Defaults @{ '제목' = '허상의 정박지' } -Queues @{ '하단' = @(@('<fail>') * 25) } -Probes @(@('ok') * 25)
Check-Equal 'LM8 (다) 하단 실패 ↔ 탐침 복구가 번갈아 이어짐 → 조정 10초에 오류 문구' $lm8c2.Row "THROW<$leaderTimeoutMessage>|제목=25|하단=25|탐침=25|안전=25|입력=0|20.0초"
$lm8c3 = Invoke-LeaderReadCase -Queues @{ '제목' = @('<+11>허상의 정박지'); '하단' = @('<fail>') } -Probes @('ok')
Check-Equal 'LM8 (다) 느린 제목(가상 11초) 뒤 하단 실패 → 동결(탐침 ok) → 되살린 다음 회전이 새 판독 없이 조정 마감(10 + 실패 0.4초)에서 오류 문구 - 11.4초' $lm8c3.Row `
  "THROW<$leaderTimeoutMessage>|제목=1|하단=1|탐침=1|안전=1|입력=0|11.4초"
foreach ($lm8Pass in @(@('제목', '<rect-other>', $otherMessage, 0), @('제목', '<min-rect>', $rectMessage, 0), @('제목', '<bare-rect>', $rectMessage, 0), @('하단', '<rect-other>', $otherMessage, 1), @('하단', '<min-rect>', $rectMessage, 1), @('하단', '<bare-rect>', $rectMessage, 1))) {
  $lm8d = Invoke-LeaderReadCase -Defaults @{ '제목' = '허상의 정박지'; '하단' = '' } -Queues @{ $lm8Pass[0] = @($lm8Pass[1]) }
  Check-Equal "LM8 (라) $($lm8Pass[0]) 판독의 $($lm8Pass[1]) - 그 밖의 예외 · 원인이 창 좌표가 아닌 같은 문구 · 등록 없는 같은 문구는 그대로 밖으로" $lm8d.Row "THROW<$($lm8Pass[2])>|제목=1|하단=$($lm8Pass[3])|탐침=0|안전=0|입력=0|0.0초"
}
$LM8_CATCH_NAMES = @{ '<rect>' = '창 좌표 예외(판독 경로 문구 - 운영에서 나는 꼴)'; '<rect-click>' = '창 좌표 예외(클릭 경로 문구 - 합성: catch 의 문구 목록 확인)' }
foreach ($lm8Catch in @(@('제목', '<rect>', 0), @('제목', '<rect-click>', 0), @('하단', '<rect>', 1), @('하단', '<rect-click>', 1))) {
  $lm8r = Invoke-LeaderReadCase -Defaults @{ '제목' = '허상의 정박지'; '하단' = $leaderPopupBottom } -Queues @{ $lm8Catch[0] = @($lm8Catch[1]) } -Probes @('ok')
  Check-Equal "LM8 (라) $($lm8Catch[0]) 판독의 $($LM8_CATCH_NAMES[$lm8Catch[1]]) → 받아 동결 → 되살린 다음다음 회전의 새 판독으로 판정" $lm8r.Row "<허상의정박지|True>|제목=2|하단=$(1 + $lm8Catch[2])|탐침=1|안전=1|입력=0|0.8초"
}
$lm8e = Invoke-LeaderReadCase -Defaults @{ '제목' = '<+11>허상의 정박지'; '하단' = $leaderPopupBottom }
Check-Equal 'LM8 (마) 첫 판독이 10초 넘게 걸림 · 유효 → 그 판정을 돌려줌 (마감은 판독 앞에서만 봄)' $lm8e.Row '<허상의정박지|True>|제목=1|하단=1|탐침=0|안전=0|입력=0|11.0초'
$lm8f = Invoke-LeaderReadCase -EnterFailing -Probes @('fail', 'ok') -Defaults @{ '제목' = '광기의 동굴'; '하단' = $leaderPopupBottom }
Check-Equal 'LM8 (바) 들어올 때 이미 캡처 실패 중 → 탐침이 되살리기 전 판독 0 → 되살린 다음다음 회전의 판독으로 판정' ('{0}|{1}' -f $lm8f.Row, $lm8f.Events) `
  '<광기의동굴|True>|제목=1|하단=1|탐침=2|안전=2|입력=0|1.2초|safestop,probe:fail,safestop,probe:ok,제목,하단'
$lm8g = Invoke-LeaderReadCase -Defaults @{ '제목' = '허상의 정박지'; '하단' = $leaderPopupBottom } -Queues @{ '제목' = @('<fail>') } -Probes @('ok')
Check-Equal 'LM8 (사) 제목의 캡처만 실패 · 하단에는 팝업 글자 → 그 회전의 하단 캡처 0 · 판정 안 돌려줌 → 복구 뒤 새 판독으로 참' ('{0}|{1}' -f $lm8g.Row, $lm8g.Events) `
  '<허상의정박지|True>|제목=2|하단=1|탐침=1|안전=1|입력=0|0.8초|제목!,safestop,probe:ok,제목,하단'
# (아) 두 글자를 읽는 사이 다른 창이 걷히기를 기다림 (2026-12-27 '다른 창' 설계 나41): 제목과 하단이 서로 다른 때의 화면이라 돌려주지 않고 0.4초 뒤 둘 다 다시 읽음. 기다린 시간은 10초 한도에서 빠짐
$lm8h = Invoke-LeaderReadCase -Defaults @{ '제목' = '광기의 동굴'; '하단' = $leaderPopupBottom } -Queues @{ '제목' = @('허상의 정박지'); '하단' = @('<hold+30>') }
Check-Equal 'LM8 (아) 하단을 읽는 사이 30초 기다림 · 화면이 바뀜 → 섞지 않고 둘 다 다시 읽음' $lm8h.Row '<광기의동굴|True>|제목=2|하단=2|탐침=0|안전=0|입력=0|30.4초'
$lm8h2 = Invoke-LeaderReadCase -Defaults @{ '제목' = '광기의 동굴'; '하단' = $leaderPopupBottom } -Queues @{ '제목' = @('<hold+30>허상의 정박지'); '하단' = @('') }
Check-Equal 'LM8 (아) 제목을 읽는 사이 30초 기다림 → 둘 다 다시 읽음' $lm8h2.Row '<광기의동굴|True>|제목=2|하단=2|탐침=0|안전=0|입력=0|30.4초'
$lm8h3 = Invoke-LeaderReadCase -Defaults @{ '제목' = '광기의 동굴'; '하단' = $leaderPopupBottom } -Queues @{ '하단' = @('<hold+30>', '<hold+30>', '<hold+30>') }
Check-Equal 'LM8 (아) 세 번 이어서 기다림(90초) → 10초 한도에 안 들어가고 넷째 판독으로 판정' $lm8h3.Row '<광기의동굴|True>|제목=4|하단=4|탐침=0|안전=0|입력=0|91.2초'

# LM6 · LM7 - 본류 조각: 시작 판독 갈래(바로 앞 $needCardClick 대입 포함)부터 입장 방식 탭 if 까지 소스 그대로. 탭 클릭에 닿으면 대역이 세고 거기서 끝냅니다
$leaderBranchIfs = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ($node.Clauses[0].Item1.Extent.Text -eq 'Test-AbyssPartyLeaderRun') -and
        (@(Find-CommandAsts -Root $node.Clauses[0].Item2 -Name 'Read-AbyssLeaderStartScreen').Count -eq 1) }, $true))
if ($leaderBranchIfs.Count -ne 1) { "FAIL LM 셋업: 시작 판독 갈래 if 문이 1곳이 아닙니다 ($($leaderBranchIfs.Count)곳)"; exit 1 }
$leaderBlockStatements = @($leaderBranchIfs[0].Parent.Statements)
$leaderBranchIndex = [Array]::IndexOf($leaderBlockStatements, $leaderBranchIfs[0])
$leaderTabIndex = [Array]::IndexOf($leaderBlockStatements, $partyIfs[0])
Check-Equal 'LM 셋업: 시작 판독 갈래 바로 앞 문장 = $needCardClick 대입 · 입장 방식 탭 if 는 같은 문장 열의 뒤' ('{0}|{1}' -f (Get-NormalizedCode $leaderBlockStatements[$leaderBranchIndex - 1].Extent.Text), ($leaderTabIndex -gt $leaderBranchIndex)) '$needCardClick = $true|True'
$leaderCutStart = $leaderBlockStatements[$leaderBranchIndex - 1].Extent.StartOffset
$leaderCutText = $workerText.Substring($leaderCutStart, $partyIfs[0].Extent.EndOffset - $leaderCutStart)
$leaderCutBlock = [scriptblock]::Create(($leaderCutText -replace '\bexit (\d+)\b', "throw 'EXIT`$1'"))
# 화면마다 영역 글자: 제목 · 하단 · 기존(혼자하기 입장 버튼 자리 - 제목이 목표가 아닐 때만 읽음). 선택 화면의 제목 자리는 빈 글자
$LEADER_SCREENS = @{
  '목표'      = @{ '제목' = '허상의 정박지'; '하단' = '파티 찾기 입장하기'; '기존' = '' }
  '다른'      = @{ '제목' = '광기의 동굴'; '하단' = '파티 찾기 입장하기'; '기존' = '' }
  '목표+팝업' = @{ '제목' = '허상의 정박지'; '하단' = $leaderPopupBottom; '기존' = '' }
  '다른+팝업' = @{ '제목' = '광기의 동굴'; '하단' = $leaderPopupBottom; '기존' = '' }
  '선택'      = @{ '제목' = ''; '하단' = ''; '기존' = '' }
}
function Set-LeaderScreen {
  param([string]$Name)
  $script:leaderScreen = $Name
  $script:regionDefaults = @{}
  foreach ($regionKey in @($LEADER_SCREENS[$Name].Keys)) { $script:regionDefaults["before|$regionKey"] = $LEADER_SCREENS[$Name][$regionKey] }
}
function Invoke-LeaderStartCase {
  # 행 출력 꼴: 끝(EXIT4 · __TAB__ · 그 밖 예외)|클릭 자리|새 판독 함수 부름|정지 줄|진단|사건 차례(판독 · 클릭 · 안전 확인 · 탐침). 사건에 '제목' 이 처음 나온 것이 시작 판독이고,
  #   클릭 바로 앞의 '제목' 은 공용 클릭 헬퍼가 누르기 전에 화면을 다시 확인하는 판독입니다
  param([string]$Screen, [string]$Mode = 'party', [string]$Matching = '파티장', [hashtable]$Queues = @{}, [string[]]$Probes = @())
  Reset-CaseState
  Set-LeaderScreen $Screen
  foreach ($name in @($Queues.Keys)) { Set-RegionQueue $name $Queues[$name] }
  foreach ($probe in $Probes) { $script:probeQueue.Add($probe) }
  $script:leaderStartCalls = 0; $script:leaderDiagnostics = 0
  # 본류가 쓰는 이름들 (이 함수의 지역 변수 - 점소싱한 글과 그 안에서 부르는 함수들에만 보임)
  $dungeonMode = $Mode; $abyssMatching = $Matching
  $selectedDungeon = '허상의 정박지'; $dungeonMatch = '정박'; $allDungeonKeywords = @('신전', '환영의', '요람', '정박', '광기', '물길'); $dungeonDifficulty = ''
  function Test-AbyssSelectionScreen { param($Game) Note-CaseGame $Game; return ($script:leaderScreen -ceq '선택') }
  function Write-LifeDiagnostics { $script:leaderDiagnostics++ }
  # 던전 카드는 이름으로 찾아 누릅니다(시즌3 - 2026-12-23) - 여기서는 불렸는지와 차례만 봅니다(찾고 누르는 회전은 test_abyss_dungeon_pick)
  function Open-AbyssDungeonDetail { param($Game) Note-CaseGame $Game; $script:clicks.Add('카드'); Add-CaseEvent 'card'; Set-LeaderScreen '목표'; return @{ Result = 'opened'; Name = $selectedDungeon; Seen = @() } }
  function Click-GamePoint {
    param($Game, [int]$ReferenceX, [int]$ReferenceY)
    Note-CaseGame $Game
    $pointText = '{0},{1}' -f $ReferenceX, $ReferenceY
    $script:clicks.Add($pointText); Add-CaseEvent 'click'
    $script:lastClickPerformed = $true; $script:lastClickSkipReason = ''
    if ($pointText -ceq ($ptDetailBack -join ',')) { Set-LeaderScreen '선택' }
    else { throw '__TAB__' }
  }
  $run = Invoke-VirtualCase -Body { . $leaderCutBlock }
  return [pscustomobject]@{
    Row       = '{0}|{1}|새 {2}|정지 {3}|진단 {4}|{5}' -f $(if ($null -ne $run.Error) { $run.Error } else { '끝' }), (@($script:clicks) -join ' '), $script:leaderStartCalls, @($script:logLines | Where-Object { $_ -ceq $leaderStopLine }).Count, $script:leaderDiagnostics, ($script:events -join ',')
    DoneLines = @($script:logLines | Where-Object { $_.StartsWith('[완료]') }).Count
    WrongGame = $script:wrongGameCalls
  }
}
$leaderBackText = $ptDetailBack -join ','; $leaderCardText = '카드'; $leaderTabText = $ptPartyTab -join ','; $leaderSoloTabText = $ptSoloTab -join ','
$leaderFreeze = '하단!,safestop,probe:fail,safestop,probe:ok'                          # 첫 회전의 하단 실패 → 동결 두 회전 → 탐침이 되살림 (그다음 회전은 판독 없음)
$leaderOtherPath = '제목,click,card,click'                              # '<' 앞 재확인 → '<' → 카드 찾아 누르기(대역) → 탭
$leaderStartRows = @(
  @('LM6 (가) 파티장 · 목표 던전 상세 화면 + 동료 필요 팝업 → 클릭 0 · M4 · 코드 4', @{ Screen = '목표+팝업' }, 'EXIT4||새 1|정지 1|진단 0|제목,하단'),
  @('LM6 (나) 파티장 · 다른 던전 상세 화면 + 같은 팝업 → 클릭 0 · M4 · 코드 4', @{ Screen = '다른+팝업' }, 'EXIT4||새 1|정지 1|진단 0|제목,하단'),
  @('LM6 (다) 파티장 · 팝업 없는 목표 던전 → 정지 0 · 바로 탭 · 시작 판독의 제목 1', @{ Screen = '목표' }, "__TAB__|$leaderTabText|새 1|정지 0|진단 0|제목,하단,click"),
  @("LM6 (다) 파티장 · 팝업 없는 다른 던전 → 정지 0 · '<' → 카드 → 탭 · 시작 판독의 제목 1", @{ Screen = '다른' }, "__TAB__|$leaderBackText $leaderCardText $leaderTabText|새 1|정지 0|진단 0|제목,하단,$leaderOtherPath"),
  @('LM6 (라) 하단 판독 캡처 실패(빈 값) · 복구 뒤 (가) → 복구 전 클릭 · 종료 0 → M4 · 코드 4', @{ Screen = '목표+팝업'; Queues = @{ '하단' = @('<fail>') }; Probes = @('fail', 'ok') }, "EXIT4||새 1|정지 1|진단 0|제목,$leaderFreeze,제목,하단"),
  @('LM6 (라) 하단 판독의 창 좌표 예외(판독 경로 문구) · 복구 뒤 (가) → 같음', @{ Screen = '목표+팝업'; Queues = @{ '하단' = @('<rect>') }; Probes = @('fail', 'ok') }, "EXIT4||새 1|정지 1|진단 0|제목,$leaderFreeze,제목,하단"),
  @('LM6 (라) 하단 판독의 창 좌표 예외(클릭 경로 문구 - 합성) · 복구 뒤 (가) → 같음', @{ Screen = '목표+팝업'; Queues = @{ '하단' = @('<rect-click>') }; Probes = @('fail', 'ok') }, "EXIT4||새 1|정지 1|진단 0|제목,$leaderFreeze,제목,하단"),
  @("LM6 (마) 하단 판독 캡처 실패(빈 값) · 멈춘 동안 팝업 없는 다른 던전으로 바뀜 → 새로 읽은 제목으로 '<' → 카드 → 탭", @{ Screen = '다른'; Queues = @{ '제목' = @('허상의 정박지'); '하단' = @('<fail>') }; Probes = @('fail', 'ok') },
    "__TAB__|$leaderBackText $leaderCardText $leaderTabText|새 1|정지 0|진단 0|제목,$leaderFreeze,제목,하단,$leaderOtherPath"),
  @('LM6 (마) 창 좌표 예외(판독 경로 문구) · 같은 바뀜 → 같음', @{ Screen = '다른'; Queues = @{ '제목' = @('허상의 정박지'); '하단' = @('<rect>') }; Probes = @('fail', 'ok') },
    "__TAB__|$leaderBackText $leaderCardText $leaderTabText|새 1|정지 0|진단 0|제목,$leaderFreeze,제목,하단,$leaderOtherPath"),
  @('LM6 (마) 창 좌표 예외(클릭 경로 문구 - 합성) · 같은 바뀜 → 같음', @{ Screen = '다른'; Queues = @{ '제목' = @('허상의 정박지'); '하단' = @('<rect-click>') }; Probes = @('fail', 'ok') },
    "__TAB__|$leaderBackText $leaderCardText $leaderTabText|새 1|정지 0|진단 0|제목,$leaderFreeze,제목,하단,$leaderOtherPath"),
  @('LM6 (바) 팝업이 떠 있는데 첫 제목 판독만 빈 글자(캡처는 성공) → 클릭 0 · M4 · 코드 4', @{ Screen = '목표+팝업'; Queues = @{ '제목' = @('') } }, 'EXIT4||새 1|정지 1|진단 0|제목,하단'),
  @('LM7 (가) 우연한 만남 · 같은 팝업 화면 → 새 함수 0 · 시작 판독은 제목 1 · 하단 0 · 탭', @{ Screen = '목표+팝업'; Matching = '우연한 만남' }, "__TAB__|$leaderTabText|새 0|정지 0|진단 0|제목,click"),
  @('LM7 (가) 파티 찾기 · 같은 팝업 화면 → 같음', @{ Screen = '목표+팝업'; Matching = '파티찾기' }, "__TAB__|$leaderTabText|새 0|정지 0|진단 0|제목,click"),
  @('LM7 (가) 혼자하기(매칭 값은 파티장으로 남아 있음) · 같은 팝업 화면 → 새 함수 0 · 혼자하기 탭', @{ Screen = '목표+팝업'; Mode = 'solo' }, "__TAB__|$leaderSoloTabText|새 0|정지 0|진단 0|제목,click"),
  @('LM7 (나) 파티장이 선택 화면에서 시작 → 시작 판독은 제목 1 · 하단 1 · 정지 0 → 카드 → 탭', @{ Screen = '선택' }, "__TAB__|$leaderCardText $leaderTabText|새 1|정지 0|진단 0|제목,하단,card,click")
)
$leaderWrongGame = 0; $leaderExtraDone = 0
foreach ($leaderRow in $leaderStartRows) {
  $leaderArguments = $leaderRow[1]
  $leaderRun = Invoke-LeaderStartCase @leaderArguments
  Check-Equal $leaderRow[0] $leaderRun.Row $leaderRow[2]
  $leaderWrongGame += $leaderRun.WrongGame
  if ($leaderRun.DoneLines -ne $(if ($leaderRow[2].StartsWith('EXIT4')) { 1 } else { 0 })) { $leaderExtraDone++ }
}
Check-Equal "LM6 · LM7 정지 줄은 멈춘 행에 하나 · 이어 간 행에 0 (어긋난 행 수) · 대역이 받은 게임 객체가 모두 같은 객체 (LM 행 합계)" `
  ('{0} · {1}' -f $leaderExtraDone, ($leaderWrongGame + (@($lm8a, $lm8a2, $lm8b, $lm8c1, $lm8c2, $lm8c3, $lm8d, $lm8r, $lm8e, $lm8f, $lm8g) | ForEach-Object { $_.WrongGame } | Measure-Object -Sum).Sum)) '0 · 0'

# ── R. 그림 재생 (개발 PC) ──
# 행: @(무리, party 기대, base 기대, party-base 기대, 경로) - 기대 꼴 '종류/둘째 판독 여부'. 기대값은 넓은 표본 재생 원문에서 새 함수 흉내로 계산했습니다(명세 8.1 R 표)
$replayRows = @(
  @('목표', 'move/1', 'move/1', 'move/1', '어비스\20261218_토글앵커실기\1908_error_20261218_h15m35s09.png'),
  @('목표', 'move/1', 'move/1', 'move/1', '어비스\20261218_토글앵커실기\1908_error_20261218_h15m36s58.png'),
  @('목표', 'enter/1', 'enter/1', 'enter/1', '어비스\20261218_토글앵커실기\150pct_error_20261218_h16m24s41.png'),
  @('목표', 'enter/1', 'enter/1', 'enter/1', '어비스\20261218_토글앵커실기\150pct_판2_error_20261218_h16m47s34.png'),
  @('목표', 'enter/1', 'enter/1', 'enter/1', '어비스\20261218_토글앵커실기\150pct_판3_error_20261218_h16m59s13.png'),
  @('2버튼', 'move/1', 'move/0', 'move/0', '어비스\20260916_어비스상세_제목판독_탭별\1_함께하기_토글끔.png'),
  @('2버튼', 'enter/0', 'enter/1', 'enter/0', '어비스\20261212_v2113_⑥b실기2_파티GUI통합\live2\a_error_20261212_h03m39s04.png'),
  @('2버튼', 'enter/0', 'enter/1', 'enter/0', '어비스\20260921_파티장4인_토글ON풀파티_다시하기_팝업없음_보상화면대기_준비패널_실측\cap_211416_549_1272x717.png'),
  @('2버튼', 'enter/0', 'enter/1', 'enter/0', '어비스\20260921_파티장4인_토글OFF_입장하기_파티패널준비취소_다른던전가기2회_실측\cap_204026_923_1272x717.png'),
  @('넓은', 'enter/0', '/1', 'enter/0', '어비스\20260916_어비스상세_제목판독_탭별\2_함께하기_토글켬.png'),
  @('넓은', 'enter/0', 'enter/1', 'enter/0', '어비스\20260915_타PC_어비스_입장미감지_트래커상단잘림\error_20260915_h02m48s43.png'),
  @('넓은', 'enter/0', '/1', 'enter/0', '어비스\20261008_메뉴아이콘_실기3_2차\frames\cap_091223_321_1914x1079.png'),
  @('넓은', 'enter/0', '/1', 'enter/0', '어비스\20261001_⑥e_실기\frames\cap_105437_521_1908x1076.png'),
  @('넓은', 'enter/0', '/1', 'enter/0', '어비스\20261123_필드표본분류기_관측기표본\obs_20261103_102453_cap_102453_876_00001_start.png'),
  @('넓은', 'enter/0', '/1', 'enter/0', '어비스\20260918_다른던전가기_01b_카드클릭후_상세화면_광기의동굴_함께하기_1272x717.png'),
  @('넓은', 'enter/0', '/1', 'enter/0', '어비스\20261008_메뉴아이콘_실기3_2차\frames\cap_091225_539_1914x1079.png'),
  @('넓은', 'enter/0', '/1', 'enter/0', '어비스\20261008_메뉴아이콘_실기3_2차\frames\cap_091227_757_1914x1079.png'),
  @('넓은', 'enter/0', '/1', 'enter/0', '어비스\20261001_⑥e_실기\frames\cap_110656_490_1908x1076.png'),
  @('넓은', 'enter/0', '/1', 'enter/0', '어비스\20261001_⑥e_실기\frames2\cap_133623_989_1908x1076.png'),
  @('넓은', 'enter/0', '/1', 'enter/0', '어비스\20261001_⑥e_실기\frames2\cap_134620_019_1908x1076.png'),
  @('넓은', 'enter/0', '/1', 'enter/0', '어비스\20261001_⑥e_실기\frames2\cap_135405_924_1908x1076.png'),
  @('넓은', '/1', 'move/0', 'move/0', '어비스\20260916_어비스상세_제목판독_탭별\3_혼자하기.png'),
  @('넓은', '/1', 'move/0', 'move/0', '공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260813_h21m41s33.png'),
  @('넓은', '/1', 'move/0', 'move/0', '공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260813_h22m02s21.png'),
  @('미달', 'enter/0', '/1', 'enter/0', '어비스\20261127_v2113_입장조건미달_입장하기비활성\error_20261127_h04m15s44.png'),
  @('미달', 'enter/0', '/1', 'enter/0', '어비스\20261128_v2113_입장조건미달_재발\error_20261128_h06m06s25.png'),
  @('매칭', 'enter/0', '/1', 'enter/0', '어비스\20260918_다른던전가기_02_카드클릭직후_광기의동굴_우연한만남_00_1272x717.png'),
  @('매칭', 'enter/0', '/1', 'enter/0', '어비스\20260918_다시하기_01_클릭직후_우연한만남패널_1of4_1272x717.png'),
  @('매칭', 'enter/0', '/1', 'enter/0', '어비스\20260918_다시하기_02_4명모임_1272x717.png'),
  @('매칭', 'enter/0', '/1', 'enter/0', '어비스\20260918_다른던전가기_03_매칭중_3of4_1272x717.png'),
  @('매칭', 'enter/0', '/1', 'enter/0', '어비스\20260918_다시하기_03_입장카운트다운_1272x717.png'),
  @('매칭', 'enter/0', '/1', 'enter/0', '어비스\20261001_⑥e_실기\frames_실기20\cap_133104_177_1908x1076.png'),
  @('밖', '/1', '/1', '/1', '어비스\20260921_파티원2인_자동준비패널_보상화면_파티장선택대기_필드이동_실측\cap_184311_315_1272x717.png'),
  @('밖', '/1', '/1', '/1', '생활\흐름캡처\4_자동이동_퀘스트트래커.jpg'),
  @('밖', '/1', '/1', '/1', '생활\흐름캡처\4b_자동이동_몬스터지역통과.jpg'),
  @('밖', '/1', '/1', '/1', '어비스\20261130_v2113_분류기C고침실기_1914_1908\ⓑ마감_error_20261201_h00m17s13.png'),
  @('밖', '/1', '/1', '/1', '어비스\20261129_v2113_분류기C실기_클리어감시거짓확정\ⓑ마감_error_20261129_h16m32s28.png'),
  @('밖', '/1', '/1', '/1', '어비스\20260918_다시하기_06_던전내부_HUD_1272x717.png'),
  @('밖', '/1', '/1', '/1', '어비스\20260915_타PC_어비스_입장미감지_트래커상단잘림\error_20260915_h03m24s43.png'),
  @('밖', '/1', '/1', '/1', '어비스\20260918_다시하기_04_로딩_던전제목_1272x717.png'),
  @('밖', '/1', '/1', '/1', '어비스\20260925_사망화면_던전퇴장_수동조작_흐름\02_나가기뒤_로딩_이멘마하.png'),
  @('밖', '/1', '/1', '/1', '공통\20260817_주간리셋팝업_입장대기_1272.png'),
  @('밖', '/1', '/1', '/1', '어시스트\네트워크불안정_다시시도_1810.png'),
  @('밖', '/1', '/1', '/1', '공통\20261210_점검이벤트_06시실기\Log폴더_사본\unplayable_20261210_h06m00s20.png'),
  @('밖', '/1', '/1', '/1', '공통\20261029_이멘마하도착_NPC인사_출석완료_관측기\cap_091543_534_00002_bf.png'),
  @('밖', '/1', '/1', '/1', '어비스\20260918_다시하기_00_보상화면_3버튼_1272x717.png'),
  @('밖', '/1', '/1', '/1', '어비스\20260918_다른던전가기_01_어비스선택오버레이_3카드_X_1272x717.png'),
  # 2026-12-19 설계 보충 1 - 도착 대기 (목표 = 1908 · 창 DPI 96 2버튼, 가림 = 이동하기를 누른 커서가 넓은 '입장하기' 글자 위)
  @('목표', 'enter/1', 'enter/1', 'enter/1', '어비스\20261219_이동하기실기\판2_1908_error_20261219_h21m36s50.png'),
  @('가림', '/1', '/1', '/1', '어비스\20261219_이동하기실기\판3_1272_error_20261219_h20m58s20.png'),
  @('가림', '/1', '/1', '/1', '어비스\20261008_메뉴아이콘_실기3_콘솔전환\frames\cap_085922_696_1908x1076.png'),
  @('가림', '/1', '/1', '/1', '어비스\20261026_⑤_다시하기\1차\frames\cap_182135_144_1272x717.png'),
  @('넓은', 'enter/0', '/1', 'enter/0', '어비스\20261026_⑤_다시하기\1차\frames\cap_182128_584_1272x717.png'),
  @('넓은', '/1', '/1', '/1', '던전\20261127_v2113_제목오독문다_구역2-1카드미발견\error_20261127_h16m09s37.png'),
  @('밖', '/1', '/1', '/1', '어비스\20261026_⑤_다시하기\1차\frames\cap_182032_113_1272x717.png'),
  @('밖', '/1', '/1', '/1', '어비스\20261026_⑤_다시하기\1차\frames\cap_182057_869_1272x717.png'),
  @('밖', '/1', '/1', '/1', '어비스\20261026_⑤_다시하기\1차\frames\cap_182127_833_1272x717.png')
)
# 도착 조건까지 값으로 고정하는 그림: 파일 이름 = 함께하기 도착 조건 옛 값/새 값/혼자하기 도착 조건(Test-DetailScreen)
$replayArriveRows = @{
  '판2_1908_error_20261219_h21m36s50.png' = 'False/True/False'    # 고치기 전 실패 → 고친 뒤 통과
  '판3_1272_error_20261219_h20m58s20.png' = 'False/False/False'   # 커서에 덮인 글자는 어느 영역으로도 못 읽음 → 커서를 빼야 함
  'cap_085922_696_1908x1076.png'          = 'False/False/False'   # 화살표 커서(옛 모양)도 같음
  'cap_182135_144_1272x717.png'           = 'True/True/True'      # 덮였지만 '입장•기' 로 읽힌 예 (읽힐 때도 있음)
  'cap_182128_584_1272x717.png'           = 'True/True/True'      # 같은 도착 화면 · 커서가 글자 밖
  'error_20261127_h16m09s37.png'          = 'True/True/True'      # 파티 영역 '당하기' · 기존 영역만 '입장하기' - 기존 판독을 남기는 까닭
  'cap_182032_113_1272x717.png'           = 'False/False/False'   # 자동 이동 중
  'cap_182057_869_1272x717.png'           = 'False/False/False'
  'cap_182127_833_1272x717.png'           = 'False/False/False'
}
Check-Equal 'R 목록: 56 = 목표 6 · 2버튼 4 · 넓은 17 · 입장 조건 미달 2 · 매칭 패널 6 · 화면 밖 18 · 가림 3' `
  ('{0} = 목표 {1} · 2버튼 {2} · 넓은 {3} · 입장 조건 미달 {4} · 매칭 패널 {5} · 화면 밖 {6} · 가림 {7}' -f $replayRows.Count, @($replayRows | Where-Object { $_[0] -eq '목표' }).Count, @($replayRows | Where-Object { $_[0] -eq '2버튼' }).Count,
    @($replayRows | Where-Object { $_[0] -eq '넓은' }).Count, @($replayRows | Where-Object { $_[0] -eq '미달' }).Count, @($replayRows | Where-Object { $_[0] -eq '매칭' }).Count, @($replayRows | Where-Object { $_[0] -eq '밖' }).Count, @($replayRows | Where-Object { $_[0] -eq '가림' }).Count) `
  '56 = 목표 6 · 2버튼 4 · 넓은 17 · 입장 조건 미달 2 · 매칭 패널 6 · 화면 밖 18 · 가림 3'
# 이름이 겹치면 같은 그림을 두 번 재고 하나를 빠뜨려도 아래 '모두 쟀음' 의 개수가 맞습니다 (구현 리뷰 45)
Check-Equal 'R 목록의 그림 이름이 모두 다름 (도착 조건 표는 이름으로 찾음)' @($replayRows | ForEach-Object { (Split-Path -Leaf $_[4]).ToLowerInvariant() } | Select-Object -Unique).Count $replayRows.Count
# 재생 전제 (그림 폴더 검사 앞 - 그림이 없는 PC 에서도 봄): 워커 캡처 본문의 화면 취득 한 줄을 그림 복사로, 공용 판독 함수 머리를 새 이름으로 바꾼 글과
#   나머지 여섯 함수 글을 한 목록에 만들고, 그 목록 전체(주석 뺀 사본)에 화면 취득이 남지 않았는지와 캡처 치환 글(주석 뺀 사본)의 그림 복사 호출이 1곳인지 본 뒤 같은 목록을 그대로 적재합니다 (구현 리뷰 23 -
#   치환이 빗나가면 원본이 실제 화면을 읽으므로 적재 전에 건너뜀. 치환은 글자 그대로 String.Replace. 그림 복사 셈도 주석 뺀 글 - 치환이 주석 안에서만 일어나면 복사가 없음: 구현 리뷰 확인 30)
$replayScreenCopyLine = '$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)'
$replayCopyCall = 'Copy-ReplayRegion -Graphics $sourceGraphics -Left $cropLeft -Top $cropTop -Width $cropWidth -Height $cropHeight'
$replayRegionHead = 'function Get-GameRegionOcrText {'
function Wait-GameUncoveredForRead { param($Game) return $false }   # 여기서는 안 가려진 게임만 - 가려진 때는 test_cover_read_entry
$replayCaptureSource = Get-WorkerFunctionText 'Get-GameRegionCapture'
$replayRegionSource = Get-WorkerFunctionText 'Get-GameRegionOcrText'
$replayLoadTexts = New-Object System.Collections.Generic.List[string]
$replayLoadTexts.Add($replayCaptureSource.Replace($replayScreenCopyLine, $replayCopyCall))
# 공용 판독은 워커 본문 그대로 새 이름으로 싣고, 아래 래퍼(원래 이름)가 영역(x) · 엔진을 기록한 뒤 부릅니다
$replayLoadTexts.Add($replayRegionSource.Replace($replayRegionHead, 'function Invoke-WorkerRegionOcrText {'))
foreach ($functionName in @('Invoke-OcrOnBitmap', 'Await-WinRt', 'Test-PartyDetailScreen', 'Get-EnterButtonText', 'Test-DetailScreen', 'Get-AbyssPartyButtonKind')) { $replayLoadTexts.Add((Get-WorkerFunctionText $functionName)) }
$replayGate = '{0}/{1}/{2}/{3}' -f [regex]::Matches($replayCaptureSource, [regex]::Escape($replayScreenCopyLine)).Count, [regex]::Matches($replayRegionSource, [regex]::Escape($replayRegionHead)).Count,
  [regex]::Matches((Remove-SourceComments -Text ($replayLoadTexts -join "`n")), 'CopyFromScreen', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase).Count, [regex]::Matches((Remove-SourceComments -Text $replayLoadTexts[0]), [regex]::Escape($replayCopyCall)).Count
Check-Equal 'R 재생 전제: 바꿀 자리 각 1곳(화면 취득 줄 · 판독 함수 머리) · 바꾼 뒤 적재 글 전체의 화면 취득 0곳 · 캡처 치환 글(주석 뺀 글)의 그림 복사 호출 1곳' $replayGate '1/1/0/1'
$replayLoadable = ($replayGate -ceq '1/1/0/1')
$imageRoot = Join-Path $root '던전이미지'
if (-not $replayLoadable) {
  'SKIP R 그림 재생: 재생 전제가 깨져(위 FAIL) 워커 캡처 함수를 적재하지 않습니다 - 치환이 빗나가면 원본이 실제 화면을 읽음'
} elseif (-not (Test-Path -LiteralPath $imageRoot)) {
  "SKIP R 그림 재생: 던전이미지 폴더가 없어 건너뜁니다 (로컬 전용 - 개발 PC 외): $imageRoot"
} else {
  # 루트가 있는데 목록 파일이 없으면 SKIP 이 아니라 FAIL - 파일 하나 이동이 핵심 재현을 조용히 끄지 않게
  foreach ($listedRow in $replayRows) {
    if (-not (Test-Path -LiteralPath (Join-Path $imageRoot $listedRow[4]))) {
      "FAIL R 목록 파일 없음: 던전이미지\$($listedRow[4]) - 폴더를 옮겼다면 이 시험의 경로도 함께 고칠 것"
      $fails++
    }
  }
  $ocrKoreanEngine = $null
  $ocrUnavailableReason = ''
  try {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
    [Windows.Graphics.Imaging.BitmapPixelFormat, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
    [Windows.Globalization.Language, Windows.Globalization, ContentType=WindowsRuntime] | Out-Null
    [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null
    $asTaskMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() |
      Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 } |
      Select-Object -First 1
    $ocrKoreanEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('ko')))
  } catch {
    $ocrUnavailableReason = $_.Exception.Message
  }
  if (-not $ocrKoreanEngine) {
    "SKIP R 그림 재생: ko OCR 엔진을 만들 수 없어 건너뜁니다 (언어 팩 없음) $ocrUnavailableReason"
  } else {
    $fakeGame = [System.Diagnostics.Process]::GetCurrentProcess()
    # 재생 그림은 빈 화면이 아니고 캡처는 늘 성공합니다 - 화면 상태를 보는 함수만 모의이고, 실패 등록이 불리면 행이 아니라 전체 단언으로 잡습니다
    function Test-BlankCapture { param($Bitmap) return $false }
    function Test-DesktopRenderingAlive { return $true }
    function Invoke-AutoRefocus { param($Game) }
    function Register-CaptureSuccess { $script:screenCaptureFailing = $false }
    function Register-CaptureFailure { param([string]$GameWindowIssue) $script:replayCaptureFailures++; $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true }
    $script:replayWindow = $null
    function Copy-ReplayRegion {
      # 1:1 복사 - 크기를 바꾸지 않고 보간 · 합성이 섞이지 않게 둡니다 (선례 test_abyss_chance_toggle_anchor A)
      param($Graphics, [int]$Left, [int]$Top, [int]$Width, [int]$Height)
      $Graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
      $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
      $Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
      $Graphics.DrawImage($script:replayWindow, (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)), (New-Object System.Drawing.Rectangle($Left, $Top, $Width, $Height)), [System.Drawing.GraphicsUnit]::Pixel)
    }
    # 위 재생 전제를 통과한 목록 그대로 적재합니다 (검사한 글 = 적재한 글 - 워커 캡처 본문은 화면 취득 한 줄만 그림의 같은 자리를 옮기는 것으로 바뀜)
    foreach ($loadText in $replayLoadTexts) { Invoke-Expression $loadText }
    # 래퍼: 앞에서 영역(x) · 엔진만 기록하고 워커 판독(새 이름)을 부르며, 그림마다 같은 판독은 한 번만 합니다(세 차례가 같은 영역을 다시 읽음 - 결과는 같음)
    $script:replayCache = @{}
    function Get-GameRegionOcrText {
      param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale = 3, $Engine = $ocrKoreanEngine, [switch]$BinaryWhiteText)
      $script:replayReadXs.Add($ReferenceX)
      $isKorean = [object]::ReferenceEquals($Engine, $ocrKoreanEngine)
      if (-not $isKorean) { $script:replayNonKoreanReads++ }
      $cacheKey = '{0}|{1}|{2}|{3}|{4}|{5}|{6}|{7}' -f $script:replayImageKey, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, [bool]$BinaryWhiteText, $isKorean
      if (-not $script:replayCache.ContainsKey($cacheKey)) {
        $script:replayCache[$cacheKey] = [string](Invoke-WorkerRegionOcrText -Game $Game -ReferenceX $ReferenceX -ReferenceY $ReferenceY -RegionWidth $RegionWidth -RegionHeight $RegionHeight -Scale $Scale -Engine $Engine -BinaryWhiteText:$BinaryWhiteText)
      }
      return $script:replayCache[$cacheKey]
    }
    $script:replayCaptureFailures = 0; $script:replayNonKoreanReads = 0
    $script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0
    $script:replayReadXs = New-Object System.Collections.Generic.List[int]
    $replayStopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    $arriveChanges = New-StringList; $arriveRowsSeen = 0
    $game = $fakeGame   # 잘라 낸 도착 조건이 쓰는 이름
    foreach ($replayRow in $replayRows) {
      $replayGroup = $replayRow[0]; $relative = $replayRow[4]
      $replayPath = Join-Path $imageRoot $relative
      if (-not (Test-Path -LiteralPath $replayPath)) { continue }   # 위에서 FAIL 로 셈
      $shortName = Split-Path -Leaf $relative
      $script:replayWindow = [System.Drawing.Bitmap]::FromFile($replayPath)
      try {
        [HoneyNogiInput]::WindowLeft = 0; [HoneyNogiInput]::WindowTop = 0
        [HoneyNogiInput]::WindowWidth = $script:replayWindow.Width; [HoneyNogiInput]::WindowHeight = $script:replayWindow.Height
        $script:replayImageKey = $relative
        $replayActual = foreach ($firstOrder in @('party', 'base', 'party-base')) {
          $script:replayReadXs.Clear()
          $script:abyssPartyButtonSecondHitKey = ''
          $replayKind = Get-AbyssPartyButtonKind -Game $fakeGame -First $firstOrder -Site '그림 재생'
          '{0}/{1}' -f $replayKind, $(if ($script:replayReadXs.Contains([int]$rgPartyRightBtnText[0])) { 1 } else { 0 })
        }
        Check-Equal "R $replayGroup - party · base · party-base 의 종류/둘째 판독: $shortName" ($replayActual -join ' ') ('{0} {1} {2}' -f $replayRow[1], $replayRow[2], $replayRow[3])
        if ($replayGroup -eq '목표') {
          # 사고 재현: HEAD 첫 판독(파티 '입장|장하' · 기존 '이동|동하')은 이 그림들에서 둘 다 거짓 (고치기 전 시간 초과)
          Check-Equal "R 고치기 전 재현 - HEAD 첫 판독(파티 · 기존) 모두 거짓: $shortName" ('{0}/{1}' -f (Test-PartyDetailScreen -Game $fakeGame), ((Get-EnterButtonText -Game $fakeGame) -match '이동|동하')) 'False/False'
        }
        # 도착 조건 (설계 보충 1): 옛 값 = 고치기 전 조건, 새 값 = 소스의 도착 대기 문장에서 자른 조건, 혼자하기 = 소스의 도착 대기 조건
        $script:abyssPartyButtonSecondHitKey = ''
        $arriveOld = [bool](& $headArriveCondition); $arriveNew = [bool](& $arriveCondition); $arriveSolo = [bool](& $soloArriveCondition)
        if ($arriveOld -ne $arriveNew) { $arriveChanges.Add(('{0}:{1}→{2}' -f $shortName, $arriveOld, $arriveNew)) }
        if ($replayArriveRows.ContainsKey($shortName)) {
          $arriveRowsSeen++
          Check-Equal "R 도착 조건 옛 값/새 값/혼자하기 - ${replayGroup}: $shortName" ('{0}/{1}/{2}' -f $arriveOld, $arriveNew, $arriveSolo) $replayArriveRows[$shortName]
        }
      } finally {
        $script:replayWindow.Dispose(); $script:replayWindow = $null
      }
    }
    Check-Equal 'R 함께하기 도착 조건의 값이 달라진 그림은 실기 판 2 하나 (거짓 → 참 · 옛 조건이 참이던 그림은 모두 그대로 참)' ($arriveChanges -join ' ') '판2_1908_error_20261219_h21m36s50.png:False→True'
    Check-Equal 'R 도착 조건 값을 고정한 그림을 모두 쟀음' $arriveRowsSeen $replayArriveRows.Count
    Check-Equal 'R 재생 중 캡처 실패 등록 0 · 한국어 아닌 엔진 판독 0' ('{0}/{1}' -f $script:replayCaptureFailures, $script:replayNonKoreanReads) '0/0'
    "INFO R 그림 재생 소요: $([int]$replayStopwatch.Elapsed.TotalSeconds)초"
  }
}

exit $fails
