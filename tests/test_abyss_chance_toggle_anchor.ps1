# 어비스 '우연한 만남' 토글 라벨 자기앵커 (2026-12-13 - 토글 구현 명세 3.2, ⑥d 선행 단위)
#
# 사고: 어비스 상세 화면(함께하기)의 토글은 고정점 (1208,339) 로 읽고 눌렀습니다. 토글 높이는 던전이 아니라 렌더(창 크기 · 창 DPI · 게임 UI 크기)와
#   전리품 패널 배치로 갈려(기준 y ≈342 · 374~381 · 415) 타 PC · 1908 · 1914 그림에서 그 점은 토글 밖 배경이었습니다 - 켜진 토글을 'off' 로 읽고
#   빈 자리를 눌렀습니다(던전이미지\어비스\20260915_타PC_어비스_입장미감지_트래커상단잘림\ 등). 이제 라벨 '우연한 만남' 을 읽어 토글 자리를 찾고
#   (Find-AbyssChanceTogglePoint - 영역 $rgAbyssChanceLabel), 상태는 그 둘레의 작은 캡처(Get-AbyssChanceToggleState)로 읽으며, 둘을 읽기 함수
#   Read-AbyssChanceToggle(목표 확인 · 동결 · 양보)로 묶어 세 매칭 갈래가 씁니다. 파티장 · 파티 찾기는 끄기 함수 Invoke-AbyssChanceToggleOff 를 씁니다.
# 층 (우연한 만남 갈래의 행동은 test_abyss_chance_toggle_yield 의 4b 가 봅니다):
#   D  소스 단언 - 주석 뺀 사본 · AST
#   A' 탐색 단위 - 단어 판독 대역(배율별 차례)으로 진짜 탐색 함수의 사다리 · 첫 반환 · 첫 실패 즉시 반환 · 영역 · 엔진
#   A'' 상태 판독 단위 - 합성 25x5 캡처로 진짜 상태 함수의 표본 자리 · 색 문턱 · 전부 검정 · 캡처 실패 · 비트맵 해제
#   B  읽기 함수 진리표 - 소스 Read-AbyssChanceToggle 을 잘라 exit 4 만 표지 예외로 바꿔 돌림 (그 아래 판독은 차례 모의)
#   B' 목표 확인 함수의 끊기 스위치(-StopOnCaptureFailure)
#   B'' 실제 창 좌표 실패 경로 - GetWindowRect 만 실패시키고 공용 캡처 · 실패 등록 · 원인 판별 · 판독 함수는 소스 그대로 (2026-12-18 구현 리뷰 P3)
#   C  끄기 함수 진리표 - leader · find 각각 (사용자 결정 1-나 · 12-13 ② (가): 꺼짐을 확정하지 못하면 모두 코드 4 - find 의 '끈 뒤에도 켜짐' 만 옛 throw)
#   M  파티장 이동 앞의 토글 끄기 - 본류의 두 if 문(켜져 있으면 먼저 끔 → 이동 갈래)을 원문으로 이어 돌림 (구현 명세 ⑥d 17절 · 행 LM1 ~ LM5)
#   A  그림 재생 - 개발 PC. 그림 32장(on 11 · off 9 · 앵커만 1 · 음성 11)을 워커 캡처 본문 그대로(화면 취득 한 줄만 그림 복사) · 진짜 단어 판독 ·
#      진짜 탐색 · 진짜 상태로 돌림. 던전이미지 루트가 없으면 SKIP, 루트가 있는데 그림이 없으면 FAIL, OCR 엔진이 없으면 그 단만 SKIP
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$root = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $root 'mabinogi_run_once.ps1'
$configPath = Join-Path $root 'config.json'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
Add-Type -AssemblyName System.Drawing
$fails = 0
function Check-Equal {
  # 대소문자 구분 비교 (-ceq) - 문구 바이트 단언이 대소문자 차이를 삼키지 않게
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -ceq "$Expected") { "OK   ${Name}: $Actual" }
  else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }
}

# ── 소스: 한 번 파싱해 함수 · 상수를 그대로 씁니다 (사본 금지) ──
$workerText = [IO.File]::ReadAllText($workerPath)
$workerTokens = $null; $workerParseErrors = $null
$workerAst = [System.Management.Automation.Language.Parser]::ParseInput($workerText, [ref]$workerTokens, [ref]$workerParseErrors)
if ($workerParseErrors.Count -gt 0) { "FAIL 워커 파싱 오류 $($workerParseErrors.Count)건 - 첫 오류: $($workerParseErrors[0].Message)"; exit 1 }
$functionAsts = @{}
foreach ($functionAst in $workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
  if (-not $functionAsts.ContainsKey($functionAst.Name)) { $functionAsts[$functionAst.Name] = $functionAst }   # 같은 이름이면 첫 정의 (Get-SourceFunctionDefinitions 와 같은 선택)
}
function Get-WorkerFunctionText {
  param([string]$Name)
  if (-not $functionAsts.ContainsKey($Name)) { throw "워커에서 함수를 찾지 못했습니다: $Name" }
  return [string]$functionAsts[$Name].Extent.Text
}

# 상수: 소스 최상위 대입문을 그대로 실행 (config 미정의 → 기본값)
$config = $null
function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }
function Get-ConfigInteger { param([object]$Root, [string[]]$Path, $Default, $Minimum, $Maximum) return $Default }
$constantAssignments = @{}
foreach ($constantName in @('$referenceWidth', '$referenceHeight', '$rgAbyssChanceLabel', '$rgDetailTitle', '$rgPartyEnterBtn', '$rgPartyRightBtnText', '$ptPartyEnter', '$abyssPartyEnterLimitSeconds',
    '$abyssPartyEnterReclickSeconds', '$memberSweepStreakLimit')) {
  $sourceAssignments = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq $constantName) })
  if ($sourceAssignments.Count -ne 1) { "FAIL 셋업: 워커 최상위의 $constantName 대입문이 1곳이 아닙니다 ($($sourceAssignments.Count)곳)"; exit 1 }
  $constantAssignments[$constantName] = $sourceAssignments[0]
  Invoke-Expression $sourceAssignments[0].Extent.Text
}

# ── D. 소스 단언 (주석 뺀 사본 · AST) ──
$workerCode = Remove-SourceComments -Text $workerText
Check-Equal 'D 옛 고정점 $ptAbyssChanceToggle 0곳 (워커 전체)' ([regex]::Matches($workerCode, '\$ptAbyssChanceToggle\b').Count) 0
$configJson = [IO.File]::ReadAllText($configPath) | ConvertFrom-Json
Check-Equal 'D config 에 옛 토글 키 없음 (clickPoints.abyssChanceToggle / _abyssChanceToggle)' `
  ('{0}/{1}' -f [bool]$configJson.clickPoints.PSObject.Properties['abyssChanceToggle'], [bool]$configJson.clickPoints.PSObject.Properties['_abyssChanceToggle']) 'False/False'
Check-Equal 'D 라벨 영역 $rgAbyssChanceLabel: 최상위 대입 1곳 · Get-ConfigValue 를 거치지 않는 스크립트 상수(coordsVersion 무관) · 계약값 - 바꾸면 그림 재생(A) 재측정' `
  $constantAssignments['$rgAbyssChanceLabel'].Right.Extent.Text '@(1000, 300, 272, 150)'
$dgFinderCode = Remove-SourceComments -Text (Get-WorkerFunctionText 'Find-DgChanceTogglePoint')
Check-Equal 'D 던전 Find-DgChanceTogglePoint 영역 (1000,380,272,100) · 사다리 3 · 2 · 4 그대로' `
  (($dgFinderCode -match '-ReferenceX 1000 -ReferenceY 380 `\s*-RegionWidth 272 -RegionHeight 100') -and ($dgFinderCode -match 'foreach \(\$anchorScale in 3, 2, 4\)')) $true

# 세 매칭 갈래 if 문: `if ($abyssMatching -eq '파티장') {} elseif ($abyssMatching -eq '우연한 만남') {} else {}` (else = 파티 찾기)
$matchingIf = $null
foreach ($ifAst in $workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.IfStatementAst] }, $true)) {
  $conditionTexts = @($ifAst.Clauses | ForEach-Object { $_.Item1.Extent.Text })
  if (($conditionTexts.Count -eq 2) -and ($conditionTexts[0] -eq "`$abyssMatching -eq '파티장'") -and ($conditionTexts[1] -eq "`$abyssMatching -eq '우연한 만남'") -and $ifAst.ElseClause) {
    $matchingIf = $ifAst; break
  }
}
if (-not $matchingIf) { "FAIL 셋업: 세 매칭 갈래 if 문(파티장 / 우연한 만남 / else 파티 찾기)을 찾지 못했습니다"; exit 1 }
$leaderBody = $matchingIf.Clauses[0].Item2
$chanceBody = $matchingIf.Clauses[1].Item2
$findBody = $matchingIf.ElseClause
Check-Equal 'D 파티장 갈래의 첫 문장 = 끄기 함수(leader) - 꺼짐 확정 전에는 입장하기로 가지 않음' $leaderBody.Statements[0].Extent.Text 'Invoke-AbyssChanceToggleOff -Game $game -Purpose leader'
Check-Equal 'D 파티 찾기 갈래의 첫 문장 = 끄기 함수(find) - 꺼짐 확정 전에는 파티 찾기로 가지 않음' $findBody.Statements[0].Extent.Text 'Invoke-AbyssChanceToggleOff -Game $game -Purpose find'
Check-Equal 'D 우연한 만남 갈래의 첫 문장 = 읽기 함수' $chanceBody.Statements[0].Extent.Text "`$chanceRead = Read-AbyssChanceToggle -Game `$game -StopReason '오입장을 막기 위해'"
$offCallCount = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Invoke-AbyssChanceToggleOff' }, $true)).Count
Check-Equal 'D 끄기 함수 호출은 워커 전체에서 3곳 (파티장 이동 앞 · 파티장 입장 앞 · 파티 찾기)' $offCallCount 3

# 어비스 토글 경로에는 픽셀 판독 · 던전 탐색이 없음 (상태는 읽기 함수로만)
$abyssToggleNodes = @()
foreach ($toggleFunctionName in @('Find-AbyssChanceTogglePoint', 'Get-AbyssChanceToggleState', 'Read-AbyssChanceToggle', 'Invoke-AbyssChanceToggleOff')) {
  if (-not $functionAsts.ContainsKey($toggleFunctionName)) { "FAIL 셋업: 워커에 $toggleFunctionName 이 없습니다"; exit 1 }
  $abyssToggleNodes += $functionAsts[$toggleFunctionName]
}
$abyssToggleNodes += $leaderBody; $abyssToggleNodes += $chanceBody; $abyssToggleNodes += $findBody
$pixelCommandHits = @()
foreach ($toggleNode in $abyssToggleNodes) {
  foreach ($commandAst in $toggleNode.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true)) {
    if (@('Get-ChanceToggleState', 'Get-GamePixel', 'Find-DgChanceTogglePoint') -contains $commandAst.GetCommandName()) { $pixelCommandHits += $commandAst.GetCommandName() }
  }
}
Check-Equal 'D 어비스 토글 경로(세 갈래 · 탐색 · 상태 · 읽기 · 끄기)에 Get-ChanceToggleState · Get-GamePixel · Find-DgChanceTogglePoint 호출 0' ($pixelCommandHits -join ',') ''

# 두 클릭 루프의 회전 서두 · 우연한 만남 전송 뒤 확인 자리 (동작이 같아 행으로는 못 잡는 구조 - 설계 리뷰 3차 P3)
$offCode = Remove-SourceComments -Text (Get-WorkerFunctionText 'Invoke-AbyssChanceToggleOff')
$chanceCode = Remove-SourceComments -Text $chanceBody.Extent.Text
Check-Equal 'D 끄기 루프 회전 서두에서 생략 사유 초기화 (규칙 4)' ($offCode -match "while \(-not \`$abyssToggleSent -and \`$toggleState -eq 'on'\) \{\s*\`$script:lastClickSkipReason = ''") $true
Check-Equal 'D 켜기 루프 회전 서두에서 생략 사유 초기화 (규칙 4)' ($chanceCode -match "while \(-not \`$chanceOnSent -and \`$toggleState -ne 'on'\) \{\s*\`$script:lastClickSkipReason = ''") $true
Check-Equal 'D 우연한 만남 전송 뒤 확인은 elseif ($chanceOnSent) 아래' ($chanceCode -match "\} elseif \(\`$chanceOnSent\) \{\s*Start-Sleep -Milliseconds 900\s*\`$chanceRead = Read-AbyssChanceToggle -Game \`$game -Retries 0") $true

# 읽기 함수: 서두 동결 블록 · 목표 확인의 끊기 스위치
$readAst = $functionAsts['Read-AbyssChanceToggle']
$readCode = Remove-SourceComments -Text $readAst.Extent.Text
$freezeIfs = @($readAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.IfStatementAst] -and $node.Clauses[0].Item1.Extent.Text -eq '$script:screenCaptureFailing' }, $true))
Check-Equal 'D 읽기 함수: 캡처 실패 if 는 1곳 (서두 동결)' $freezeIfs.Count 1
$freezeCode = Remove-SourceComments -Text $freezeIfs[0].Clauses[0].Item2.Extent.Text
Check-Equal 'D 읽기 함수 서두 동결: 안전 검사 → 복구 탐침 → 700ms → $needTarget = $true → 복구 문맥 → continue (줄 순서)' `
  ($freezeCode -match "Test-SafeStopDuringCaptureFail\s+\[void\]\(Test-CaptureRecovered -Game \`$Game\)\s+Start-Sleep -Milliseconds 700\s+\`$needTarget = \`$true\s+\`$TargetContext = '화면 복구 후'\s+continue") $true
Check-Equal 'D 읽기 함수: 목표 확인 호출은 1곳이고 -StopOnCaptureFailure 를 넘김' `
  ('{0}/{1}' -f [regex]::Matches($readCode, 'Test-AbyssDetailTargetConfirmed').Count, [regex]::Matches($readCode, 'Test-AbyssDetailTargetConfirmed -Game \$Game -StopOnCaptureFailure').Count) '1/1'
$readCallAsts = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Read-AbyssChanceToggle' }, $true))
$readCallsMissing = @($readCallAsts | Where-Object {
    $parameterNames = @($_.CommandElements | Where-Object { $_ -is [System.Management.Automation.Language.CommandParameterAst] } | ForEach-Object { $_.ParameterName })
    -not (($parameterNames -contains 'Game') -and ($parameterNames -contains 'StopReason'))
  })
Check-Equal 'D 어비스 토글 읽기 호출 9곳(우연한 만남 4 · 끄기 함수 4 · 파티장 이동 앞 1) 모두 -Game · -StopReason 을 넘김 (빠진 곳 수)' ('{0}/{1}' -f $readCallAsts.Count, $readCallsMissing.Count) '9/0'

# 파티장 이동 앞의 토글 끄기 (구현 명세 ⑥d 17절): 이동 갈래 뒤로 가면 켜진 토글의 먼 자리에서 이동을 놓치고, 탭 확인 앞으로 가면 다른 탭의 화면을 읽습니다
$moveToggleIfs = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and $node.Clauses[0].Item1.Extent.Text.Contains('Read-AbyssChanceToggle') }, $true))
Check-Equal 'D 조건에서 토글을 읽는 if 는 워커 전체에서 1곳 (파티장 이동 앞)' $moveToggleIfs.Count 1
if ($moveToggleIfs.Count -ne 1) { 'FAIL 셋업: 파티장 이동 앞의 토글 if 를 하나로 정하지 못해 뒤 행을 돌릴 수 없습니다'; exit 1 }
$moveToggleIf = $moveToggleIfs[0]
$moveToggleSiblings = @($moveToggleIf.Parent.Statements)
$moveToggleIndex = [array]::IndexOf($moveToggleSiblings, $moveToggleIf)
$moveTabIf = $(if ($moveToggleIndex -ge 1) { $moveToggleSiblings[$moveToggleIndex - 1] } else { $null })
$moveBranchIf = $(if ($moveToggleIndex + 1 -lt $moveToggleSiblings.Count) { $moveToggleSiblings[$moveToggleIndex + 1] } else { $null })
function Get-IfConditionText { param($Statement) if ($Statement -is [System.Management.Automation.Language.IfStatementAst]) { return [string]$Statement.Clauses[0].Item1.Extent.Text } return '(if 아님)' }
Check-Equal 'D 파티장 이동 앞 토글 끄기: 조건 = 파티장 판 · 토글 켜짐 (못 알아보면 지나감)' (Get-IfConditionText $moveToggleIf) `
  "(Test-AbyssPartyLeaderRun) -and ((Read-AbyssChanceToggle -Game `$game -StopReason '모르는 사람이 빈자리를 채우지 않게').State -eq 'on')"
Check-Equal 'D 파티장 이동 앞 토글 끄기: 갈래 1 · else 없음 · 본문 = 끄기 함수(leader) 한 문장' `
  ('{0}/{1}/{2}/{3}' -f $moveToggleIf.Clauses.Count, [bool]$moveToggleIf.ElseClause, $moveToggleIf.Clauses[0].Item2.Statements.Count, $moveToggleIf.Clauses[0].Item2.Statements[0].Extent.Text) `
  '1/False/1/Invoke-AbyssChanceToggleOff -Game $game -Purpose leader'
Check-Equal 'D 파티장 이동 앞 토글 끄기의 자리: 바로 앞 문장 = 함께하기 탭 확인 if · 바로 다음 문장 = 이동 갈래 if' ((Get-IfConditionText $moveTabIf) + ' | ' + (Get-IfConditionText $moveBranchIf)) `
  "-not (Confirm-TabSelected -Game `$game -Point `$ptPartyTab -Label '함께하기') | (Read-AbyssMoveBranchKind -Game `$game) -eq 'move'"

# 게임 객체: 비어 있지 않은 것을 넘겨 대역마다 같은 객체를 받는지 봅니다 (구현 리뷰 P3 - $null 이면 호출부가 인자를 빠뜨려도 통과)
$script:caseGame = [System.Diagnostics.Process]::GetCurrentProcess()
$script:wrongGameCallers = @(); $script:gameArgSeen = @{}
function Note-Game {
  param([string]$Caller, $Value)
  $script:gameArgSeen[$Caller] = 1 + [int]$script:gameArgSeen[$Caller]
  if (-not [object]::ReferenceEquals($Value, $script:caseGame)) { $script:wrongGameCallers += $Caller }
}

# ── A'. 탐색 함수 단위 (단어 판독 대역 - 배율별 차례) ──
# 양성 그림은 모두 배율 3 에서 성공해 그림만으로는 뒤 배율 삭제 · 첫 실패 즉시 반환 삭제를 못 잡습니다(설계 리뷰 2차) - 여기서 진짜 탐색 함수로 봅니다
$ocrKoreanEngine = 'ko-engine'; $ocrEnglishEngine = 'en-engine'
$script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:captureFailCause = ''
Invoke-Expression (Get-WorkerFunctionText 'Select-DgChanceToggleAnchor')
Invoke-Expression (Get-WorkerFunctionText 'Find-AbyssChanceTogglePoint')
function Get-GameRegionOcrWords {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale = 3, $Engine)
  Note-Game 'words' $Game
  $script:wordReads += , ("$Scale")
  $script:wordRegions += , ('{0},{1},{2},{3}' -f $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight)
  $script:wordEngines += , ("$Engine")
  $planned = $script:wordPlan["$Scale"]
  if ("$planned" -eq 'fail') { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; return }   # 공용 캡처가 실패를 등록한 뒤 빈 판독
  if ($null -eq $planned) { return }
  foreach ($plannedWord in $planned) { $plannedWord }   # 워커처럼 단어 단위로 풀어 냄 - 호출부가 @() 로 모음
}
function Invoke-FindCase {
  param([hashtable]$Plan)
  $script:wordPlan = $Plan; $script:wordReads = @(); $script:wordRegions = @(); $script:wordEngines = @()
  $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:screenCaptureFailing = $false
  $anchor = Find-AbyssChanceTogglePoint -Game $script:caseGame
  $anchorText = $(if ($anchor) { '{0},{1}' -f $anchor.X, $anchor.Y } else { 'null' })
  return ('{0}|{1}' -f $anchorText, ($script:wordReads -join ','))
}
Check-Equal "A' 배율 3 · 2 빈 판독 · 4 에 '만남' → 4 의 앵커(+42,+1) · 판독 3번(3,2,4)" `
  (Invoke-FindCase @{ '3' = @(); '2' = @(); '4' = @(@{ Text = '만남'; X = 1150; Y = 341 }) }) '1192,342|3,2,4'
Check-Equal "A' 배율 3 은 라벨 아닌 글자만 · 2 에 '우연한만남' → 2 의 앵커(+64,+1) · 판독 2번" `
  (Invoke-FindCase @{ '3' = @(@{ Text = '함께하기'; X = 1100; Y = 320 }); '2' = @(@{ Text = '우연한만남'; X = 1130; Y = 341 }) }) '1194,342|3,2'
Check-Equal "A' 배율 3 에 '만남' → 첫 반환 (2 를 읽지 않음 · 판독 1번)" `
  (Invoke-FindCase @{ '3' = @(@{ Text = '만남'; X = 1155; Y = 341 }); '2' = @(@{ Text = '만남'; X = 1100; Y = 300 }) }) '1197,342|3'
Check-Equal "A' 배율 3 에서 캡처 실패 등록 → 곧바로 null (2 의 '만남' 을 읽지 않음 · 판독 1번)" `
  (Invoke-FindCase @{ '3' = 'fail'; '2' = @(@{ Text = '만남'; X = 1150; Y = 341 }) }) 'null|3'
Check-Equal "A' 배율 3 빈 · 2 에서 캡처 실패 → null (4 를 읽지 않음 · 판독 2번)" `
  (Invoke-FindCase @{ '3' = @(); '2' = 'fail'; '4' = @(@{ Text = '만남'; X = 1150; Y = 341 }) }) 'null|3,2'
Check-Equal "A' 셋 다 빈 판독 → null (판독 3번)" (Invoke-FindCase @{}) 'null|3,2,4'
[void](Invoke-FindCase @{})
Check-Equal "A' 판독 영역 = 소스 상수 `$rgAbyssChanceLabel · 엔진 = 한국어 (세 배율 모두)" `
  ('{0} / {1}' -f (@($script:wordRegions | Select-Object -Unique) -join ' '), (@($script:wordEngines | Select-Object -Unique) -join ' ')) ('{0} / ko-engine' -f ($rgAbyssChanceLabel -join ','))

# ── A''. 상태 판독 단위 (합성 캡처 - 표본 자리 · 색 문턱 · 전부 검정 · 캡처 실패 · 해제) ──
# 그림 재생(A)은 실제 그림이라 문턱 바로 위아래 색 · 표본 한 칸 옆 · 전부 검정 프레임을 만들지 못합니다(2026-12-18 변이 훑기에서 색 문턱 · 표본 자리 변이가
# 살아남음) - 여기서 25x5 합성 캡처로 봅니다. 부르는 쪽 지역 변수를 일부러 더럽혀 함수 안 초기화(0)가 빠지면 드러나게 합니다(PS 는 부모 스코프를 읽음)
Invoke-Expression (Get-WorkerFunctionText 'Get-AbyssChanceToggleState')
function Get-GameRegionCapture {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale = 3)
  Note-Game 'capture' $Game
  $script:stateCaptureArgs = '{0},{1},{2},{3},{4}' -f $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale
  $script:stateBitmap = $null
  if ($script:stateCaptureFails) { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; return $null }   # 공용 캡처는 실패를 등록하고 $null
  $script:stateBitmap = New-Object System.Drawing.Bitmap ($RegionWidth * $Scale), ($RegionHeight * $Scale)
  $fillGraphics = [System.Drawing.Graphics]::FromImage($script:stateBitmap)
  try { $fillGraphics.Clear([System.Drawing.Color]::FromArgb($script:stateFill[0], $script:stateFill[1], $script:stateFill[2])) } finally { $fillGraphics.Dispose() }
  foreach ($pixelKey in $script:statePixels.Keys) {
    $pixelXY = $pixelKey -split ','; $pixelRgb = $script:statePixels[$pixelKey]
    $script:stateBitmap.SetPixel([int]$pixelXY[0], [int]$pixelXY[1], [System.Drawing.Color]::FromArgb($pixelRgb[0], $pixelRgb[1], $pixelRgb[2]))
  }
  return @{ Bitmap = $script:stateBitmap }
}
function Invoke-StateCase {
  param([int[]]$Fill, [hashtable]$Pixels = @{}, [switch]$CaptureFails)
  $script:stateFill = $Fill; $script:statePixels = $Pixels; $script:stateCaptureFails = [bool]$CaptureFails
  $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:screenCaptureFailing = $false
  $blackSamples = 7; $totalSamples = 3   # 부모 스코프 오염 - 함수가 0 으로 시작하지 않으면 전부 검정 행이 어긋남
  $state = Get-AbyssChanceToggleState -Game $script:caseGame -Point @{ X = 1200; Y = 342 }
  $disposed = 'none'
  if ($script:stateBitmap) { try { [void]$script:stateBitmap.GetPixel(0, 0); $disposed = 'open' } catch { $disposed = 'disposed' } }   # 해제된 비트맵은 메서드 호출에서 예외
  return ('{0}|{1}|{2}|{3}' -f $state, $script:stateCaptureArgs, $disposed, $script:captureFailSerial)
}
$stateGray = @(128, 128, 128); $stateGreen = @(13, 179, 118)   # 켜짐 초록 = 실측 색
Check-Equal "A'' 회색 = off · 캡처 영역 = 앵커 (-14,-2) 부터 25x5 · 배율 1 · 비트맵 해제" (Invoke-StateCase -Fill $stateGray) 'off|1186,340,25,5,1|disposed|0'
Check-Equal "A'' 표본 x-11 자리(3,2)만 초록 → on (비트맵 해제)" (Invoke-StateCase -Fill $stateGray -Pixels @{ '3,2' = $stateGreen }) 'on|1186,340,25,5,1|disposed|0'
Check-Equal "A'' 표본 x 자리(14,2)만 초록 → on" (Invoke-StateCase -Fill $stateGray -Pixels @{ '14,2' = $stateGreen }) 'on|1186,340,25,5,1|disposed|0'
Check-Equal "A'' 표본 x+7 자리(21,2)만 초록 → on" (Invoke-StateCase -Fill $stateGray -Pixels @{ '21,2' = $stateGreen }) 'on|1186,340,25,5,1|disposed|0'
Check-Equal "A'' 표본 한 칸 옆(위 · 아래 · 좌 · 우)만 초록 → off (표본 자리만 봄)" (Invoke-StateCase -Fill $stateGray -Pixels @{ '2,2' = $stateGreen; '4,2' = $stateGreen; '13,2' = $stateGreen; '15,2' = $stateGreen
  '20,2' = $stateGreen; '22,2' = $stateGreen; '3,1' = $stateGreen; '14,1' = $stateGreen; '21,1' = $stateGreen; '3,3' = $stateGreen; '14,3' = $stateGreen; '21,3' = $stateGreen }) 'off|1186,340,25,5,1|disposed|0'
Check-Equal "A'' 초록 문턱 G: 150 은 off / 151 은 on" ('{0} {1}' -f (Invoke-StateCase -Fill @(50, 150, 100)), (Invoke-StateCase -Fill @(50, 151, 100))) 'off|1186,340,25,5,1|disposed|0 on|1186,340,25,5,1|disposed|0'
Check-Equal "A'' 초록 문턱 G-R: 80 차이는 off / 81 차이는 on" ('{0} {1}' -f (Invoke-StateCase -Fill @(100, 180, 50)), (Invoke-StateCase -Fill @(100, 181, 50))) 'off|1186,340,25,5,1|disposed|0 on|1186,340,25,5,1|disposed|0'
Check-Equal "A'' 파랑 < 초록: 같으면 off / 1 작으면 on" ('{0} {1}' -f (Invoke-StateCase -Fill @(50, 200, 200)), (Invoke-StateCase -Fill @(50, 200, 199))) 'off|1186,340,25,5,1|disposed|0 on|1186,340,25,5,1|disposed|0'
Check-Equal "A'' 밝은 노랑(빨강이 높음) → off (세 조건을 모두 요구)" (Invoke-StateCase -Fill @(150, 200, 100)) 'off|1186,340,25,5,1|disposed|0'
Check-Equal "A'' 전부 검정(합 44) → unknown / 합 45 는 off (빈 프레임 문턱)" ('{0} {1}' -f (Invoke-StateCase -Fill @(15, 15, 14)), (Invoke-StateCase -Fill @(15, 15, 15))) 'unknown|1186,340,25,5,1|disposed|0 off|1186,340,25,5,1|disposed|0'
Check-Equal "A'' 표본 하나만 회색 · 나머지 검정 → off (전부 검정일 때만 unknown)" (Invoke-StateCase -Fill @(0, 0, 0) -Pixels @{ '14,2' = $stateGray }) 'off|1186,340,25,5,1|disposed|0'
Check-Equal "A'' 캡처 실패 → unknown · 실패 등록은 공용 캡처가 함 (호출부가 일련번호로 가림)" (Invoke-StateCase -Fill $stateGray -CaptureFails) 'unknown|1186,340,25,5,1|none|1'
$script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:screenCaptureFailing = $false

# ── B. 읽기 함수 진리표 (소스 Read-AbyssChanceToggle - exit 4 만 'EXIT4:<문맥>' 표지 예외로) ──
$readSource = Get-WorkerFunctionText 'Read-AbyssChanceToggle'
Check-Equal 'B 셋업: 읽기 함수 안 exit 4 는 1곳 (목표 미확인 정지)' ([regex]::Matches($readSource, '(?m)^\s*exit 4\s*$').Count) 1
Invoke-Expression ($readSource -replace '(?m)^(\s*)exit 4\s*$', '$1throw (''EXIT4:'' + $TargetContext)')

function Register-MockCaptureFailure { param([string]$Cause = 'captureFailed') $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; $script:captureFailCause = $Cause }
function Register-MockCoverWait { $script:captureFailSerial++; $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 30000 }   # 읽는 입구가 다른 창이 걷히기를 30초 기다림 - 판독 번호와 총 장부만 오름 (2026-12-27)
function Pop-Queue {
  # 차례가 바닥나면 기본값, 기본값이 없으면 예외 - 변이로 판독이 늘어나 끝나지 않는 고리를 행 실패로 드러냄
  param([string]$Name, $Default)
  $queue = @((Get-Variable -Scope Script -Name $Name).Value)
  if ($queue.Count -eq 0) {
    if ($PSBoundParameters.ContainsKey('Default')) { return $Default }
    throw "모의 $Name 차례가 바닥났습니다 (끝나지 않는 고리)"
  }
  Set-Variable -Scope Script -Name $Name -Value @($queue | Select-Object -Skip 1)
  return $queue[0]
}
function Find-AbyssChanceTogglePoint {
  param($Game)
  Note-Game 'find' $Game
  $script:order += 'find'
  $item = Pop-Queue 'findQueue'
  if ("$item" -eq 'fail') { Register-MockCaptureFailure; return $null }
  if ("$item" -eq 'none') { return $null }
  if ("$item" -eq 'wait') { Register-MockCoverWait; return @{ X = 1197; Y = 342 } }   # 기다린 뒤 새로 읽은 자리
  return @{ X = $item[0]; Y = $item[1] }
}
function Get-AbyssChanceToggleState {
  param($Game, $Point)
  Note-Game 'state' $Game
  $script:order += 'state'
  $script:statePoints += , ('{0},{1}' -f $Point.X, $Point.Y)
  $item = Pop-Queue 'stateQueue'
  if ("$item" -eq 'fail') { Register-MockCaptureFailure; return 'unknown' }   # 공용 캡처가 실패를 등록한 뒤 'unknown'
  if ("$item" -eq 'wait') { Register-MockCoverWait; return 'on' }   # 기다린 뒤 새로 읽은 상태
  return $item
}
function Test-AbyssDetailTargetConfirmed {
  param($Game, [switch]$StopOnCaptureFailure)
  Note-Game 'title' $Game
  $script:order += 'title'
  $script:titleSwitch += , ([bool]$StopOnCaptureFailure)
  $item = Pop-Queue 'titleQueue'
  switch ($item) {
    'ok' { return $true }
    'mismatch' { return $false }
    'fail' { Register-MockCaptureFailure; return $false }
    'throw-failing' { Register-MockCaptureFailure 'gameWindowGone'; throw 'OCR용 게임 창 좌표를 읽지 못했습니다.' }
    'throw-failing-click' { Register-MockCaptureFailure 'gameWindowGone'; throw '게임 창 좌표를 읽지 못했습니다.' }   # 클릭 경로의 문구
    'throw-other-failing' { Register-MockCaptureFailure 'gameWindowGone'; throw '로그 파일 쓰기 실패 (모의)' }
    'throw-rect-other-cause' { Register-MockCaptureFailure 'captureFailed'; throw 'OCR용 게임 창 좌표를 읽지 못했습니다.' }
    'throw-other' { throw '다른 예외' }
  }
}
function Test-CaptureRecovered {
  param($Game)
  Note-Game 'probe' $Game
  $script:order += 'probe'
  $item = Pop-Queue 'probeQueue' 'ok'
  if ("$item" -eq 'fail') { Register-MockCaptureFailure; return $false }
  $script:screenCaptureFailing = $false   # 실제 계약대로 캡처 성공이 플래그를 풂
  return $true
}
function Test-UserRecentlyActive { $active = [bool](Pop-Queue 'activeQueue' $false); if ($active) { $script:order += 'active' }; return $active }
function Wait-UserYieldEnd { param($Game, $Context) Note-Game 'yield' $Game; $script:order += 'yield' }
function Move-CursorOutsideGame { param($Game) Note-Game 'park' $Game; $script:order += 'park' }
function Test-SafeStopDuringCaptureFail {
  $script:order += 'safe'
  # 복구 탐침이 빠지면 동결이 끝나지 않음 - 시험이 멈춰 서지 않고 행 실패로 드러나게 (2026-12-18 변이 훑기)
  if (@($script:order | Where-Object { $_ -eq 'safe' }).Count -gt 20) { throw '모의 안전 검사 20회 초과 (끝나지 않는 동결)' }
}
function Start-Sleep { param([int]$Milliseconds, [int]$Seconds) $script:order += ('sleep' + $Milliseconds) }
function Write-RunLog { param([string]$Message) $script:logs += , $Message }

function Invoke-ReadCase {
  param([object[]]$Find = @(), [object[]]$State = @(), [object[]]$Title = @(), [object[]]$Probe = @(), [object[]]$Active = @(),
    [bool]$StartFailing = $false, [int]$Retries = 3, [switch]$ConfirmTarget)
  $script:findQueue = @($Find); $script:stateQueue = @($State); $script:titleQueue = @($Title); $script:probeQueue = @($Probe); $script:activeQueue = @($Active)
  $script:order = @(); $script:statePoints = @(); $script:titleSwitch = @(); $script:logs = @()
  $script:screenCaptureFailing = $StartFailing; $script:captureFailSerial = 7; $script:captureLossSerial = 3; $script:captureFailCause = ''   # 두 번호는 서로 다른 값에서 시작 (섞어 견주는 잘못이 드러나게)
  $outcome = ''
  try {
    $result = Read-AbyssChanceToggle -Game $script:caseGame -Retries $Retries -ConfirmTarget:$ConfirmTarget -StopReason '오입장을 막기 위해'
    $pointText = $(if ($result.Point) { '{0},{1}' -f $result.Point.X, $result.Point.Y } else { 'null' })
    $outcome = "$pointText|$($result.State)"
  } catch {
    $outcome = [string]$_.Exception.Message
  }
  return [pscustomobject]@{
    Outcome = $outcome; Order = ($script:order -join ' ')
    Find = @($script:order | Where-Object { $_ -eq 'find' }).Count
    State = @($script:order | Where-Object { $_ -eq 'state' }).Count
    Title = @($script:order | Where-Object { $_ -eq 'title' }).Count
    Sleep900 = @($script:order | Where-Object { $_ -eq 'sleep900' }).Count
    Left = ($script:findQueue.Count + $script:stateQueue.Count + $script:titleQueue.Count)
    Log = ($script:logs -join ' / ')
  }
}

$r = Invoke-ReadCase -Find @(, @(1197, 342)) -State @('on')
Check-Equal 'B R1 첫 시도 성공 - 목표 확인 없음 (평시 흐름)' ('{0}|{1}|{2}' -f $r.Outcome, $r.Order, $r.Left) '1197,342|on|find state|0'
$r = Invoke-ReadCase -Find @('none', 'none', 'none', 'none')
Check-Equal 'B R2 네 번 미검출: 탐색 4 · 900ms 3 · 점 없음' ('{0}|{1}|{2}' -f $r.Outcome, $r.Find, $r.Sleep900) 'null|unknown|4|3'
$r = Invoke-ReadCase -Find @(@(1212, 379), 'none', 'none', 'none') -State @('unknown')
Check-Equal 'B R3 앞 시도 앵커 + unknown 뒤 미검출: 옛 좌표 버림' ('{0}|{1}' -f $r.Outcome, $r.Find) 'null|unknown|4'
$r = Invoke-ReadCase -Find @('fail', @(1224, 415)) -State @('off') -Title @('ok')
Check-Equal 'B R4 탐색 중 실패: 시도 미소모 · 동결 · 목표 재확인 뒤 다시' ('{0}|{1}' -f $r.Outcome, $r.Order) '1224,415|off|find safe probe sleep700 title find state'
$r = Invoke-ReadCase -Find @('none', 'none', 'none', 'fail', 'none') -Title @('ok')
Check-Equal 'B R5 마지막 재시도 실패: 그 시도 미소모 (탐색 5 · 900ms 3 · 목표 1)' ('{0}|{1}|{2}|{3}' -f $r.Outcome, $r.Find, $r.Sleep900, $r.Title) 'null|unknown|5|3|1'
$r = Invoke-ReadCase -Find @(, @(1197, 342)) -State @('on') -Title @('ok') -StartFailing $true
Check-Equal 'B R6 서두 실패: 안전 검사 · 탐침 · 목표 확인 뒤 탐색' ('{0}|{1}' -f $r.Outcome, $r.Order) '1197,342|on|safe probe sleep700 title find state'
$r = Invoke-ReadCase -Find @(@(1197, 342), @(1197, 342)) -State @('fail', 'on') -Title @('ok')
Check-Equal 'B R7 상태 캡처 실패(등록): 시도 미소모 · 동결 · 목표 재확인 (900ms 0 - 설계 리뷰 2차 P2)' ('{0}|{1}|{2}' -f $r.Outcome, $r.Sleep900, $r.Order) '1197,342|on|0|find state safe probe sleep700 title find state'
$r = Invoke-ReadCase -Find @(@(1197, 342), @(1197, 342)) -State @('unknown', 'on')
Check-Equal 'B R8 정상 캡처의 unknown: 시도 소모 900ms 1 · 목표 확인 없음' ('{0}|{1}|{2}' -f $r.Outcome, $r.Sleep900, $r.Title) '1197,342|on|1|0'
$r = Invoke-ReadCase -Find @('none') -Retries 0
Check-Equal 'B R9 -Retries 0: 유효 시도 한 번' ('{0}|{1}|{2}' -f $r.Outcome, $r.Find, $r.Sleep900) 'null|unknown|1|0'
$r = Invoke-ReadCase -Find @(@(1197, 342), @(1212, 379)) -State @('unknown', 'off')
Check-Equal 'B R10 상태를 읽는 자리 = 그 시도의 앵커' (($script:statePoints -join ' ') + '|' + $r.Outcome) '1197,342 1212,379|1212,379|off'
$r = Invoke-ReadCase -Find @(, @(1197, 342)) -State @('off') -Title @('ok') -ConfirmTarget
Check-Equal 'B R11 -ConfirmTarget: 목표 확인이 탐색보다 먼저 · 끊기 스위치 켬' ('{0}|{1}|{2}' -f $r.Outcome, $r.Order, ($script:titleSwitch -join ',')) '1197,342|off|title find state|True'
$r = Invoke-ReadCase -Title @('mismatch') -ConfirmTarget
Check-Equal 'B R12 -ConfirmTarget + 다른 던전: 정지 · 탐색 0 · 문구(양보 후 + 사유)' ('{0}|{1}|{2}' -f $r.Outcome, $r.Find, $r.Log) 'EXIT4:양보 후|0|[완료] 양보 후 목표 던전 상세 화면을 확인하지 못했습니다 - 오입장을 막기 위해 정지합니다. 화면을 확인하고 다시 시작해 주세요.'
$r = Invoke-ReadCase -Find @('fail') -Title @('mismatch')
Check-Equal 'B R13 확인 없이 읽다 동결 → 복구 화면이 다른 던전: 정지 · 상태 반환 없음 (설계 리뷰 2차 P1)' ('{0}|{1}|{2}' -f $r.Outcome, $r.State, $r.Order) 'EXIT4:화면 복구 후|0|find safe probe sleep700 title'
$r = Invoke-ReadCase -Find @(, @(1197, 342)) -State @('on') -Title @('fail', 'ok') -ConfirmTarget
Check-Equal 'B R14 제목 판독 첫 실패에서 끊김 → 동결 → 다시 확인 (정지 없음)' ('{0}|{1}' -f $r.Outcome, $r.Order) '1197,342|on|title safe probe sleep700 title find state'
$r = Invoke-ReadCase -Find @(, @(1197, 342)) -State @('on') -Title @('throw-failing', 'ok') -ConfirmTarget
Check-Equal 'B R15 제목 판독 창 좌표 throw(이번 판독에 등록 · 원인 창 소실 · 정확 문구) → 동결로 받음' ('{0}|{1}' -f $r.Outcome, $r.Title) '1197,342|on|2'
$r = Invoke-ReadCase -Title @('throw-other') -ConfirmTarget
Check-Equal 'B R16 캡처 실패 아닌 예외는 다시 던짐' $r.Outcome '다른 예외'
$r = Invoke-ReadCase -Find @('fail') -Title @('ok', 'mismatch') -ConfirmTarget
Check-Equal "B R17 양보 확인 통과 → 동결 → 복구 화면 다른 던전: 정지('화면 복구 후')" ('{0}|{1}|{2}' -f $r.Outcome, $r.Title, $r.State) 'EXIT4:화면 복구 후|2|0'
$r = Invoke-ReadCase -Find @(, @(1197, 342)) -State @('fail') -Title @('mismatch') -Retries 0
Check-Equal 'B R18 클릭 뒤 한 번 읽기(-Retries 0) 중 상태 캡처 실패 → 복구 뒤 목표 다름: 정지' ('{0}|{1}' -f $r.Outcome, $r.Order) 'EXIT4:화면 복구 후|find state safe probe sleep700 title'
$r = Invoke-ReadCase -Find @(, @(1197, 342)) -State @('unknown') -Title @('ok', 'mismatch') -Active @($false, $false, $true) -ConfirmTarget
Check-Equal 'B R19 목표 확인 → unknown → 재시도 사이 조작 → 양보 → 다시 확인 → 다른 던전: 정지 · 상태 반환 없음 (설계 리뷰 3차 P1)' ('{0}|{1}' -f $r.Outcome, $r.Order) 'EXIT4:양보 후|title find state sleep900 active yield park title'
$r = Invoke-ReadCase -Find @(@(1197, 342), @(1197, 342)) -State @('off', 'on') -Title @('ok') -Active @($false, $true, $true)
Check-Equal 'B R20 판독 직후 조작 → 그 판독 버림(시도 미소모) → 양보 → 목표 확인 → 다시 읽음' ('{0}|{1}|{2}' -f $r.Outcome, $r.Sleep900, $r.Order) '1197,342|on|0|find state active active yield park title find state'
$r = Invoke-ReadCase -Find @(@(1197, 342), @(1197, 342)) -State @('off', 'on') -Title @('ok') -Active @($false, $true)
Check-Equal 'B R20b 판독 직후 조작 뒤 서두에서 이미 유휴여도 목표부터 다시 확인' ('{0}|{1}' -f $r.Outcome, $r.Order) '1197,342|on|find state active title find state'
$r = Invoke-ReadCase -Title @('throw-other-failing') -ConfirmTarget
Check-Equal 'B R21 캡처 실패가 선 채라도 다른 문구의 예외는 다시 던짐 (설계 리뷰 3차 P2)' $r.Outcome '로그 파일 쓰기 실패 (모의)'
$r = Invoke-ReadCase -Title @('throw-rect-other-cause') -ConfirmTarget
Check-Equal 'B R22 창 좌표 문구라도 원인이 창 소실이 아니면 다시 던짐' $r.Outcome 'OCR용 게임 창 좌표를 읽지 못했습니다.'
$r = Invoke-ReadCase -Find @(, @(1197, 342)) -State @('on') -Title @('ok') -Active @($true)
Check-Equal 'B R23 첫 회전 서두 조작 → 양보 · 대피 → 목표 확인 뒤 판독 (확인 없이 부른 호출도)' ('{0}|{1}' -f $r.Outcome, $r.Order) '1197,342|on|active yield park title find state'
# 2026-12-18 변이 훑기에서 살아남은 자리 (확인 반복 · 문맥 · 서두 재검사 · 둘째 문구)
$r = Invoke-ReadCase -Find @(@(1197, 342), @(1197, 342)) -State @('unknown', 'on') -Title @('ok') -ConfirmTarget
Check-Equal 'B R24 -ConfirmTarget + unknown → 재시도: 목표 확인은 한 번만 (끼어든 일이 없으면 다시 읽지 않음)' ('{0}|{1}' -f $r.Outcome, $r.Order) '1197,342|on|title find state sleep900 find state'
$r = Invoke-ReadCase -Title @('mismatch') -Active @($true) -StartFailing $true
Check-Equal "B R25 동결 → 복구 → 조작 → 다른 던전: 정지 문맥은 마지막에 끼어든 일('양보 후')" ('{0}|{1}' -f $r.Outcome, $r.Order) 'EXIT4:양보 후|safe probe sleep700 active yield park title'
$r = Invoke-ReadCase -Find @(, @(1197, 342)) -State @('off') -Title @('ok', 'mismatch') -Active @($false, $true) -StartFailing $true
Check-Equal "B R26 동결 → 확인 통과 → 판독 직후 조작 → 다른 던전: 정지 문맥 '양보 후'" ('{0}|{1}' -f $r.Outcome, $r.Order) 'EXIT4:양보 후|safe probe sleep700 title find state active title'
$r = Invoke-ReadCase -Find @(, @(1197, 342)) -State @('on') -Title @('ok') -Active @($true, $true)
Check-Equal 'B R27 양보가 끝나자마자 또 조작 → 다시 양보한 뒤에 판독 (서두로 돌아감)' ('{0}|{1}' -f $r.Outcome, $r.Order) '1197,342|on|active yield park active yield park title find state'
$r = Invoke-ReadCase -Find @(, @(1197, 342)) -State @('on') -Title @('throw-failing-click', 'ok') -ConfirmTarget
Check-Equal 'B R28 창 좌표 throw 의 둘째 문구(클릭 경로)도 동결로 받음' ('{0}|{1}' -f $r.Outcome, $r.Order) '1197,342|on|title safe probe sleep700 title find state'
# 제목을 읽는 중 조작 (2026-12-18 구현 리뷰 P2): 잠깐 가려져 못 읽은 것일 수 있어 정지를 확정하지 않고 양보부터
$r = Invoke-ReadCase -Find @(, @(1197, 342)) -State @('on') -Title @('mismatch', 'ok') -Active @($false, $true, $true) -ConfirmTarget
Check-Equal 'B R29 제목 미확인 + 같은 회전 조작 → 정지하지 않고 양보 · 대피 → 제목부터 다시 → 진행' ('{0}|{1}' -f $r.Outcome, $r.Order) '1197,342|on|title active active yield park title find state'
$r = Invoke-ReadCase -Title @('mismatch', 'mismatch') -Active @($false, $true, $true) -ConfirmTarget
Check-Equal "B R30 제목 미확인 + 조작 → 양보 뒤에도 미확인: 그때 정지('양보 후') · 탐색 0" ('{0}|{1}' -f $r.Outcome, $r.Order) 'EXIT4:양보 후|title active active yield park title'
$r = Invoke-ReadCase -Title @('mismatch', 'mismatch') -Active @($false, $true) -StartFailing $true
Check-Equal "B R31 동결 → 복구 → 제목 미확인 + 조작 → 서두에서 이미 유휴: 제목부터 다시 · 정지 문맥은 마지막에 끼어든 일('양보 후')" ('{0}|{1}' -f $r.Outcome, $r.Order) 'EXIT4:양보 후|safe probe sleep700 title active title'
$r = Invoke-ReadCase -Find @(, @(1197, 342)) -State @('on') -Title @('fail', 'ok') -Active @($false, $true) -ConfirmTarget
Check-Equal 'B R32 제목 판독이 캡처 실패로 끊기면 조작을 보기 전에 동결부터 (규칙 15) - 조작은 복구 뒤 서두가 받음' ('{0}|{1}' -f $r.Outcome, $r.Order) '1197,342|on|title safe probe sleep700 active yield park title find state'
# 라벨이나 상태를 읽는 사이 다른 창이 걷히기를 기다림 (2026-12-27 '다른 창' 설계 나13): 그사이 다른 던전 화면으로 옮겨졌을 수 있어 제목부터 다시 봄. 예전 꼴은 제목을 안 보고 라벨만 다시 읽어 다른 던전에서 누를 수 있음
$r = Invoke-ReadCase -Find @('wait', @(1197, 342)) -State @('on') -Title @('ok')
Check-Equal 'B R33 라벨을 읽는 사이 기다림 → 그 판독은 버리고 제목부터 다시 → 진행' ('{0}|{1}' -f $r.Outcome, $r.Order) '1197,342|on|find title find state'
$r = Invoke-ReadCase -Find @(@(1197, 342), @(1197, 342)) -State @('wait', 'on') -Title @('ok')
Check-Equal 'B R34 상태를 읽는 사이 기다림 → 그 판독은 버리고 제목부터 다시 → 진행' ('{0}|{1}' -f $r.Outcome, $r.Order) '1197,342|on|find state title find state'
$r = Invoke-ReadCase -Find @(, 'wait') -Title @('mismatch')
Check-Equal "B R35 라벨을 읽는 사이 기다림 → 다른 던전 화면 → 정지('양보 후') · 더 읽지 않음" ('{0}|{1}' -f $r.Outcome, $r.Order) 'EXIT4:양보 후|find title'
$r = Invoke-ReadCase -Find @(, @(1197, 342)) -State @('wait') -Title @('mismatch')
Check-Equal "B R36 상태를 읽는 사이 기다림 → 다른 던전 화면 → 정지('양보 후')" ('{0}|{1}' -f $r.Outcome, $r.Order) 'EXIT4:양보 후|find state title'
$r = Invoke-ReadCase -StartFailing $true -Title @('ok', 'mismatch') -Find @(, 'wait')
Check-Equal "B R37 화면이 끊겼다 돌아온 뒤 기다림 → 다른 던전 화면 → 까닭은 마지막에 끼어든 일('양보 후')" ('{0}|{1}' -f $r.Outcome, $r.Order) 'EXIT4:양보 후|safe probe sleep700 title find title'
$r = Invoke-ReadCase -StartFailing $true -Title @('ok', 'mismatch') -Find @(, @(1197, 342)) -State @('wait')
Check-Equal "B R39 화면이 끊겼다 돌아온 뒤 상태를 읽는 사이 기다림 → 다른 던전 화면 → 까닭은 '양보 후'" ('{0}|{1}' -f $r.Outcome, $r.Order) 'EXIT4:양보 후|safe probe sleep700 title find state title'
$r = Invoke-ReadCase -Find @('wait', 'fail', @(1197, 342)) -State @('on') -Title @('ok', 'ok') -Retries 0
Check-Equal 'B R38 기다린 판독과 끊긴 판독은 횟수를 쓰지 않음 (다시 읽기 0번이어도 새로 읽음)' ('{0}|{1}|{2}' -f $r.Outcome, $r.Order, $r.Sleep900) '1197,342|on|find title find safe probe sleep700 title find state|0'
Check-Equal 'B 원문: 제한 catch 조건 = 플래그 · 이번 판독 등록 · 원인 창 소실 · 정확 문구 둘을 모두 요구 (1곳)' `
  ([regex]::Matches($readSource, [regex]::Escape("if (-not (`$script:screenCaptureFailing -and (`$script:captureFailSerial -ne `$roundSerial) -and (`$script:captureFailCause -eq 'gameWindowGone') -and (@('OCR용 게임 창 좌표를 읽지 못했습니다.', '게임 창 좌표를 읽지 못했습니다.') -contains `$_.Exception.Message))) {")).Count) 1

# ── B'. 목표 확인 함수의 끊기 스위치 (소스 Test-AbyssDetailTargetConfirmed) ──
Invoke-Expression (Get-WorkerFunctionText 'Test-AbyssDetailTargetConfirmed')
$dungeonMatch = '광기'
function Get-DetailTitleText {
  param($Game)
  Note-Game 'titletext' $Game
  $script:titleReads++
  $item = Pop-Queue 'detailTitleQueue' ''
  if ("$item" -eq 'fail') { Register-MockCaptureFailure; return '' }   # 공용 판독이 실패를 등록한 뒤 빈 문자열
  if ("$item" -eq 'wait') { $script:captureFailSerial++; return '' }   # 읽는 입구가 다른 창이 걷히기를 기다림 - 판독 번호만 오르고 끊김 번호 · 실패 플래그는 그대로 (2026-12-27 '다른 창' 설계 4.1)
  return [string]$item
}
function Invoke-TitleCase {
  param([object[]]$Titles, [switch]$Stop)
  $script:detailTitleQueue = @($Titles); $script:titleReads = 0; $script:order = @()
  $script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 1; $script:captureFailCause = ''   # 두 번호를 다르게 시작 - 섞어 견주면 빈 판독 행이 끊김
  $confirmed = Test-AbyssDetailTargetConfirmed -Game $script:caseGame -StopOnCaptureFailure:$Stop
  return ('{0}|{1}|{2}' -f $confirmed, $script:titleReads, @($script:order | Where-Object { $_ -eq 'sleep700' }).Count)
}
Check-Equal "B' 스위치 + 첫 판독 캡처 실패 → 곧바로 거짓 (판독 1번 · 대기 0)" (Invoke-TitleCase -Titles @('fail', '광기의 동굴') -Stop) 'False|1|0'
Check-Equal "B' 스위치 없음 + 첫 판독 캡처 실패 → 지금대로 최대 3번 읽음 (난이도 경로 불변)" (Invoke-TitleCase -Titles @('fail', '', '')) 'False|3|2'
Check-Equal "B' 스위치 없음 + 실패 뒤 둘째 판독 일치 → 참 (판독 2번)" (Invoke-TitleCase -Titles @('fail', '광기의 동굴 3층')) 'True|2|1'
Check-Equal "B' 스위치 + 빈 판독(실패 아님) 둘 뒤 일치 → 참 (빈 판독은 끊지 않음 · 판독 3번)" (Invoke-TitleCase -Titles @('', '', '광기의 동굴') -Stop) 'True|3|2'
Check-Equal "B' 스위치 + 제목 일치 → 참 (판독 1번)" (Invoke-TitleCase -Titles @('광기의 동굴') -Stop) 'True|1|0'
Check-Equal "B' 스위치 + 다른 던전 제목 → 거짓 (판독 1번 - 다시 읽지 않음)" (Invoke-TitleCase -Titles @('정박지 어려움') -Stop) 'False|1|0'
Check-Equal "B' 스위치 + 첫 판독이 다른 창을 기다리기만 함(빈 글) → 끊지 않고 다시 읽어 참 (판독 2번)" (Invoke-TitleCase -Titles @('wait', '광기의 동굴') -Stop) 'True|2|1'
Check-Equal "B' 스위치 + 기다린 다음 판독이 화면 끊김 → 거기서 거짓 (판독 2번)" (Invoke-TitleCase -Titles @('wait', 'fail', '광기의 동굴') -Stop) 'False|2|1'

# ── B''. 실제 창 좌표 실패 경로 (구현 리뷰 P3) ──
# 위 B 는 실패 원인 · 일련번호 · 예외 문구를 대역이 만듭니다 - 공용 캡처가 실제로 등록하는 원인이나 실제로 던지는 문구가 바뀌어도 통과합니다.
# 여기서는 GetWindowRect 만 실패시키고 공용 캡처 · 실패 등록 · 원인 판별 · 글자 / 단어 판독 · 제목 · 목표 확인 · 탐색 · 상태 함수를 소스 그대로 이어,
# 제목(예외로 나옴) · 라벨(빈 판독) · 상태(빈 캡처) 세 자리 모두 읽기 함수 서두의 동결로 들어가는지 봅니다.
# 가짜 형: 시작 Add-Type 은 user32 를 부르므로 같은 이름 · 같은 서명의 형을 씁니다 (RECT 중첩 · GetWindowRect · IsIconic). 아래 그림 재생(A)도 씁니다
Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static int WindowLeft, WindowTop, WindowWidth, WindowHeight;
  public static bool RectReadable = true;
  public static bool GetWindowRect(IntPtr hWnd, out RECT rect) {
    rect = new RECT();
    if (!RectReadable) { return false; }
    rect.Left = WindowLeft; rect.Top = WindowTop; rect.Right = WindowLeft + WindowWidth; rect.Bottom = WindowTop + WindowHeight;
    return true;
  }
  public static bool IsIconic(IntPtr hWnd) { return false; }
}
'@
function Wait-GameUncoveredForRead { param($Game) return $false }   # 여기서는 안 가려진 게임만 - 가려진 때는 test_cover_read_entry
function Invoke-RectFailCase {
  param([switch]$ConfirmTarget, [object[]]$MockFind = @())
  # 이 함수 안에서 정의한 것은 이 호출에서만 보입니다 (부른 함수들은 부모 스코프로 찾아 씀) - 바깥 대역은 그대로 남음
  foreach ($functionName in @('Get-GameRegionCapture', 'Register-CaptureFailure', 'Get-CaptureFailInfo', 'Get-GameRegionOcrText', 'Get-GameRegionOcrWords', 'Get-DetailTitleText',
      'Test-AbyssDetailTargetConfirmed', 'Get-AbyssChanceToggleState')) { Invoke-Expression (Get-WorkerFunctionText $functionName) }
  if (-not $MockFind.Count) { Invoke-Expression (Get-WorkerFunctionText 'Find-AbyssChanceTogglePoint') }
  function Test-CaptureRecovered { param($Game) Note-Game 'probe' $Game; $script:order += 'probe'; throw 'FROZEN' }   # 동결에 들어간 것까지만 봄 (복구 뒤는 B 가 봄)
  $script:captureFailMessage = $null; $script:captureFailingSince = $null
  [HoneyNogiInput]::RectReadable = $false
  try { $r = Invoke-ReadCase -Find $MockFind -ConfirmTarget:$ConfirmTarget } finally { [HoneyNogiInput]::RectReadable = $true }
  return ('{0}|{1}|{2}|{3}|{4}/{5}' -f $r.Outcome, $r.Order, $script:captureFailCause, ($script:captureFailSerial - 7),   # 판독 번호가 오른 수 (Invoke-ReadCase 가 7 에서 시작)
    [regex]::Matches($r.Log, '\[완료\]').Count, [regex]::Matches($r.Log, '\[경고\] 화면 캡처 실패 - 게임 창 좌표를 읽지 못했습니다').Count)
}
Check-Equal "B'' 제목 판독에서 실제 창 좌표 실패(등록 뒤 예외) → 정지도 예외도 아니고 동결 (원인 · 일련번호 1 · [완료] 0 · 창 좌표 경고 1)" `
  (Invoke-RectFailCase -ConfirmTarget) 'FROZEN|safe probe|gameWindowGone|1|0/1'
Check-Equal "B'' 라벨 판독에서 실제 창 좌표 실패(빈 판독) → 미검출로 세지 않고 동결 (첫 배율에서 멈춤)" (Invoke-RectFailCase) 'FROZEN|safe probe|gameWindowGone|1|0/1'
Check-Equal "B'' 상태 캡처에서 실제 창 좌표 실패 → 판별 불가로 세지 않고 동결" (Invoke-RectFailCase -MockFind @(, @(1197, 342))) 'FROZEN|find safe probe|gameWindowGone|1|0/1'
$script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:captureFailCause = ''

# ── C. 끄기 함수 진리표 (소스 Invoke-AbyssChanceToggleOff - exit 4 는 'EXIT4' 표지 예외로, 읽기 함수는 차례 모의) ──
$offSource = Get-WorkerFunctionText 'Invoke-AbyssChanceToggleOff'
Check-Equal 'C 셋업: 끄기 함수의 정지(exit 4) 자리 8곳 - 미검출 · 판별 실패 · 양보 뒤 미검출 · 양보 뒤 판별 실패 · 미전송 · 끈 뒤 미검출 · 끈 뒤 켜짐(leader) · 끈 뒤 판별 실패' `
  ([regex]::Matches($offCode, '\bexit 4\b').Count) 8
Invoke-Expression $offSource.Replace('exit 4', "throw 'EXIT4'")
function Read-AbyssChanceToggle {
  param($Game, [int]$Retries = 3, [switch]$ConfirmTarget, [string]$StopReason, [string]$TargetContext = '양보 후')
  Note-Game 'read' $Game
  $script:readCalls += , ('{0}:{1}' -f $(if ($ConfirmTarget) { 'T' } else { '-' }), $Retries)
  $script:readReasons += , $StopReason
  $script:order += 'read'
  $item = Pop-Queue 'readQueue'
  if ("$item" -eq 'target-stop') { throw 'EXIT4:target' }   # 읽기 함수 안 목표 미확인 정지
  $point = $null
  if ($item.P) { $point = @{ X = $item.P[0]; Y = $item.P[1] } }
  return @{ Point = $point; State = $item.S }
}
function Focus-Game { param($Game) Note-Game 'focus' $Game; $script:order += 'focus' }
function Click-GamePoint {
  param($Game, $ReferenceX, $ReferenceY)
  Note-Game 'click' $Game
  $script:order += 'click'
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''   # 실제 함수처럼 호출마다 메타를 비움
  $clickOutcome = Pop-Queue 'clickQueue'
  $script:clickTries += , ('{0},{1}' -f $ReferenceX, $ReferenceY)
  switch ($clickOutcome) {
    'sent' { $script:lastClickPerformed = $true; $script:clicksSent++ }
    'user-active' { $script:lastClickSkipReason = 'user-active' }
    'cursor' { $script:lastClickSkipReason = 'cursor-not-ready' }
  }
}
function New-ReadResult { param($P, [string]$S) return @{ P = $P; S = $S } }
function Invoke-OffCase {
  # 매개변수 이름을 함수의 $Purpose 와 다르게 둡니다 - 같으면 함수의 param 이 빠져도 부모 스코프 값으로 통과합니다 (2026-12-18 변이 훑기)
  param([string]$CasePurpose, [object[]]$Reads, [object[]]$Clicks = @(), [object[]]$Active = @())
  $abyssToggleSent = $true; $abyssToggleRecheck = $true   # 부모 스코프 오염 - 함수가 스스로 비우지 않으면 어긋남
  $script:readQueue = @($Reads); $script:clickQueue = @($Clicks); $script:activeQueue = @($Active)
  $script:readCalls = @(); $script:readReasons = @(); $script:clickTries = @(); $script:clicksSent = 0
  $script:logs = @(); $script:order = @()
  $outcome = 'return'
  try { Invoke-AbyssChanceToggleOff -Game $script:caseGame -Purpose $CasePurpose } catch { $outcome = [string]$_.Exception.Message }
  return [pscustomobject]@{
    Outcome = $outcome; Sent = $script:clicksSent; Tries = ($script:clickTries -join ' ')
    Reads = ($script:readCalls -join ' '); Log = $(if ($script:logs.Count) { $script:logs[-1] } else { '' })
    Left = ($script:readQueue.Count + $script:clickQueue.Count)
    Sleep900 = @($script:order | Where-Object { $_ -eq 'sleep900' }).Count
    Reason = (@($script:readReasons | Select-Object -Unique) -join ','); Order = ($script:order -join ' ')
  }
}

$P1 = @(1197, 342); $P2 = @(1212, 379)
foreach ($casePurposeName in 'leader', 'find') {
  $tag = $(if ($casePurposeName -eq 'find') { 'C-find' } else { 'C-leader' })
  $stopTail = $(if ($casePurposeName -eq 'find') { ' - 오입장을 막기 위해 정지합니다*' } else { ' - 모르는 사람이 빈자리를 채우지 않게 정지합니다*' })   # 정지 문구 꼬리 = 목적별 사유
  $r = Invoke-OffCase $casePurposeName -Reads @((New-ReadResult $P1 'off'))
  Check-Equal "$tag C1 처음 off: 클릭 0 · 종료 0 · 꺼짐 확인" ('{0}|{1}|{2}|{3}' -f $r.Outcome, $r.Sent, $r.Reads, $r.Log) $(if ($casePurposeName -eq 'find') { "return|0|-:3|[어비스] '우연한 만남' 토글 꺼짐 확인 (파티찾기 준비)" } else { "return|0|-:3|[어비스] '우연한 만남' 토글 꺼짐 확인 - 짠 파티 그대로 입장합니다" })
  $r = Invoke-OffCase $casePurposeName -Reads @((New-ReadResult $P1 'on'), (New-ReadResult $P1 'off')) -Clicks @('sent')
  Check-Equal "$tag C2 on → 앵커 점에 전송 → off: 전송 1 · 확인 읽기 -Retries 0 · 끔" ('{0}|{1}|{2}|{3}|{4}' -f $r.Outcome, $r.Sent, $r.Tries, $r.Reads, $r.Log) $(if ($casePurposeName -eq 'find') { "return|1|1197,342|-:3 -:0|[어비스] '우연한 만남' 토글 끔 (파티찾기 준비)" } else { "return|1|1197,342|-:3 -:0|[어비스] '우연한 만남' 토글 끔 - 짠 파티 그대로 입장합니다" })
  Check-Equal "$tag C2 차례: 판독 → 전면화 → 클릭 → 900ms → 확인 판독" $r.Order 'read focus click sleep900 read'
  $r = Invoke-OffCase $casePurposeName -Reads @((New-ReadResult $P1 'on'), 'target-stop') -Clicks @('user-active')
  Check-Equal "$tag C3 user-active → 양보 → 목표 확인 읽기(-ConfirmTarget)에서 정지: 전송 0" ('{0}|{1}|{2}' -f $r.Outcome, $r.Sent, $r.Reads) 'EXIT4:target|0|-:3 T:3'
  $r = Invoke-OffCase $casePurposeName -Reads @((New-ReadResult $P1 'on'), (New-ReadResult $P1 'off')) -Active @($true)
  Check-Equal "$tag C4 양보 → 사용자가 이미 끔: 클릭 시도 0 · 양보 중 꺼짐" ('{0}|{1}|{2}' -f $r.Outcome, $r.Tries, ($r.Log -like '*양보 중 전환됨*')) 'return||True'
  Check-Equal "$tag C4 차례: 조작 → 양보 대기 → 대피 → 판독 (전면화 · 클릭 없음)" $r.Order 'read active yield park read'
  $r = Invoke-OffCase $casePurposeName -Reads @((New-ReadResult $P1 'on'), (New-ReadResult $P2 'on'), (New-ReadResult $P2 'off')) -Clicks @('user-active', 'sent')
  Check-Equal "$tag C5 양보 → 자리가 바뀐 채 여전히 켜짐 → 새 점 클릭" ('{0}|{1}|{2}' -f $r.Outcome, $r.Tries, $r.Reads) 'return|1197,342 1212,379|-:3 T:3 -:0'
  Check-Equal "$tag C5 차례: 생략된 클릭 → 양보 대기 → 대피 → 판독 → 전면화 → 클릭" $r.Order 'read focus click yield park read focus click sleep900 read'
  $r = Invoke-OffCase $casePurposeName -Reads @((New-ReadResult $P1 'on'), (New-ReadResult $null 'unknown')) -Active @($true)
  Check-Equal "$tag C6 양보 → 재탐색 미검출 → 정지 · 옛 점 클릭 0" ('{0}|{1}|{2}' -f $r.Outcome, $r.Tries, ($r.Log -like ("*양보 후*위치를 다시 찾지 못했습니다" + $stopTail))) 'EXIT4||True'
  $r = Invoke-OffCase $casePurposeName -Reads @((New-ReadResult $P1 'on')) -Clicks @('cursor')
  Check-Equal "$tag C7 커서 미확인 → 정지 (전송하지 못함 - leader 는 결정 ②)" ('{0}|{1}|{2}' -f $r.Outcome, $r.Sent, ($r.Log -like ("*끄기 클릭을 전송하지 못했습니다 (커서 미확인)" + $stopTail))) 'EXIT4|0|True'
  $r = Invoke-OffCase $casePurposeName -Reads @((New-ReadResult $P1 'on'), (New-ReadResult $null 'unknown'), (New-ReadResult $null 'unknown'), (New-ReadResult $null 'unknown'), (New-ReadResult $null 'unknown')) -Clicks @('sent')
  Check-Equal "$tag C8 전송 뒤 라벨 소실 4번 → 정지 · 옛 점 'off' 확정 없음 · 다시 누르지 않음" ('{0}|{1}|{2}|{3}' -f $r.Outcome, $r.Sent, $r.Reads, ($r.Log -like ("*끈 뒤 위치를 다시 찾지 못했습니다" + $stopTail))) 'EXIT4|1|-:3 -:0 -:0 -:0 -:0|True'
  $r = Invoke-OffCase $casePurposeName -Reads @((New-ReadResult $P1 'on'), (New-ReadResult $P1 'unknown'), (New-ReadResult $P1 'unknown'), (New-ReadResult $P1 'unknown'), (New-ReadResult $P1 'off')) -Clicks @('sent')
  Check-Equal "$tag C9 전송 뒤 네 번째 유효 판독에서 off → 끔 (900ms 4 · 전송 1)" ('{0}|{1}|{2}|{3}' -f $r.Outcome, $r.Sent, $r.Sleep900, ($r.Log -like '*토글 끔*')) 'return|1|4|True'
  $r = Invoke-OffCase $casePurposeName -Reads @((New-ReadResult $P1 'on'), (New-ReadResult $P1 'on'), (New-ReadResult $P1 'on'), (New-ReadResult $P1 'on'), (New-ReadResult $P1 'on')) -Clicks @('sent')
  Check-Equal "$tag C10 전송 뒤에도 켜짐 → 파티장 정지 / 파티 찾기 throw" ('{0}|{1}' -f $r.Outcome, $r.Sent) $(if ($casePurposeName -eq 'find') { "'우연한 만남' 토글을 끄지 못해 파티찾기를 진행할 수 없습니다 (토글이 켜진 상태에서는 파티 찾기 버튼이 없음)|1" } else { 'EXIT4|1' })
  Check-Equal "$tag C10 마지막 기록: 파티장만 '끄지 못했습니다' 정지 문구 (파티 찾기는 throw 라 기록 없음)" $r.Log $(if ($casePurposeName -eq 'find') { '' } else { "[완료] '우연한 만남' 토글을 끄지 못했습니다 - 모르는 사람이 빈자리를 채우지 않게 정지합니다. 화면을 확인하고 다시 시작해 주세요." })
  $r = Invoke-OffCase $casePurposeName -Reads @((New-ReadResult $P1 'on'), (New-ReadResult $P1 'unknown'), (New-ReadResult $P1 'unknown'), (New-ReadResult $P1 'unknown'), (New-ReadResult $P1 'unknown')) -Clicks @('sent')
  Check-Equal "$tag C11 전송 뒤 판별 못 함(앵커 있음) → 정지" ('{0}|{1}' -f $r.Outcome, ($r.Log -like ("*토글을 끈 뒤 상태를 확인하지 못했습니다" + $stopTail))) 'EXIT4|True'
  $r = Invoke-OffCase $casePurposeName -Reads @((New-ReadResult $null 'unknown'))
  Check-Equal "$tag C12 처음 미검출 → 정지 (라벨 미검출)" ('{0}|{1}' -f $r.Outcome, ($r.Log -like ("*위치를 찾지 못했습니다(라벨 미검출)" + $stopTail))) 'EXIT4|True'
  $r = Invoke-OffCase $casePurposeName -Reads @((New-ReadResult $P1 'unknown'))
  Check-Equal "$tag C13 처음 판별 못 함(앵커 있음) → 정지" ('{0}|{1}' -f $r.Outcome, ($r.Log -like ("*토글 상태를 확인하지 못했습니다" + $stopTail))) 'EXIT4|True'
  $r = Invoke-OffCase $casePurposeName -Reads @((New-ReadResult $P1 'on'), (New-ReadResult $P1 'unknown')) -Active @($true)
  Check-Equal "$tag C14 양보 뒤 판별 못 함(앵커 있음) → 정지" ('{0}|{1}' -f $r.Outcome, ($r.Log -like ("*양보 후 다시 확인하지 못했습니다" + $stopTail))) 'EXIT4|True'
  Check-Equal "$tag C15 읽기 사유가 목적별" $r.Reason $(if ($casePurposeName -eq 'find') { '오입장을 막기 위해' } else { '모르는 사람이 빈자리를 채우지 않게' })
}
# find 문구 · 모양은 옛 원문 그대로 (test_audit_fixes 89 · 91 · test_yield_batch 376 ~ 392 가 소스에서 세는 리터럴 · 모양)
Check-Equal 'C-find 원문: 판별 실패 문구 리터럴 1곳' ([regex]::Matches($offCode, [regex]::Escape('토글 상태를 확인하지 못했습니다 - 오입장을 막기 위해 정지')).Count) 1
Check-Equal "C-find 원문: `$toggleAfterOff -ne 'off' 2곳 (확인 반복 조건 · 판별 실패 정지)" ([regex]::Matches($offCode, [regex]::Escape("`$toggleAfterOff -ne 'off'")).Count) 2
Check-Equal 'C-find 원문: 양보 중 꺼짐 문구' ($offCode.Contains("[어비스] '우연한 만남' 토글 꺼짐 확인 (양보 중 전환됨 - 파티찾기 준비)")) $true
Check-Equal 'C-find 원문: 한 줄 user-active elseif 1곳' ([regex]::Matches($offCode, "elseif \(\`$script:lastClickSkipReason -eq 'user-active'\) \{ \`$abyssToggleRecheck = \`$true \}").Count) 1

# ── M. 파티장 이동 앞의 토글 끄기 (구현 명세 ⑥d 17절 - LM1 ~ LM5) ──
# 켜진 토글은 먼 자리여도 넓은 '입장하기' 한 버튼이라 이동 갈래가 알아보지 못합니다(2026-09-16 그림 · 2026-12-12 2인 판). 본류의 두 if 문을 원문 그대로 이어 돌려
# 켜져 있을 때만 이동 갈래 판독 앞에서 끄는지 봅니다. 이동 갈래 판독은 모의('move' 아님)라 그 본문(이동 클릭)은 돌지 않고, 끄기 함수는 호출을 적은 뒤 위 C 에서 본 원문을 부릅니다
Invoke-Expression (Get-WorkerFunctionText 'Test-AbyssPartyLeaderRun')
Invoke-Expression $offSource.Replace('function Invoke-AbyssChanceToggleOff', 'function Invoke-SourceToggleOff').Replace('exit 4', "throw 'EXIT4'")
$moveToggleBlock = [scriptblock]::Create($moveToggleIf.Extent.Text)
$moveBranchBlock = [scriptblock]::Create($moveBranchIf.Extent.Text)
function Invoke-MoveToggleCase {
  # -ThenEntry: 이동 갈래를 지나간 판의 파티장 첫 입장(Invoke-AbyssPartyLeaderEntry 원문)까지 작은 가상 시계로 이어 돌립니다 - 버튼은 끝까지 '이동하기'.
  #   첫 입장 루프의 행 전부는 test_abyss_party_leader 몫이고, 여기서는 '이동하기' 앞에서 아무것도 누르지 않고 안내 뒤 멈추는지만 봅니다
  param([string]$MatchingValue, [object[]]$Reads, [object[]]$Clicks = @(), [string]$BranchKind = '', [switch]$ThenEntry)
  # 이 함수 안에서 정의한 것은 이 호출에서만 보입니다 (부른 함수들은 부모 스코프로 찾아 씀) - 바깥 대역은 그대로 남음
  function Invoke-AbyssChanceToggleOff { param($Game, [string]$Purpose) Note-Game 'off' $Game; $script:order += 'off'; $script:offPurposes += , $Purpose; Invoke-SourceToggleOff -Game $Game -Purpose $Purpose }
  function Read-AbyssMoveBranchKind { param($Game) Note-Game 'branch' $Game; $script:order += 'branch'; return $BranchKind }
  $dungeonMode = 'party'; $abyssMatching = $MatchingValue; $game = $script:caseGame
  $script:readQueue = @($Reads); $script:clickQueue = @($Clicks); $script:activeQueue = @()
  $script:readCalls = @(); $script:readReasons = @(); $script:clickTries = @(); $script:clicksSent = 0; $script:offPurposes = @()
  $script:logs = @(); $script:order = @(); $script:entryDiags = @(); $script:entryTurns = 0; $script:entrySeconds = [double]0
  $outcome = 'pass'
  try {
    [void]@(. $moveToggleBlock)
    [void]@(. $moveBranchBlock)
    if ($ThenEntry) {
      foreach ($functionName in @('Invoke-AbyssPartyLeaderEntry', 'Invoke-AbyssPartyEnterClick', 'Get-AbyssPartyEnterButtonState', 'New-AbyssMemberClock', 'Set-AbyssMemberClock', 'Update-AbyssMemberClockFreeze',
          'Test-AbyssMemberClockExpired', 'Get-FreezeAdjustedDeadline', 'Get-YieldAdjustedDeadline', 'Get-CaptureFailTotalMs', 'Resolve-AbyssHandoffStartScreen', 'Test-AbyssPartyNeededPopupText',
          'Test-AbyssFewMembersPopupText', 'Test-AbyssEntryWaitingText', 'Test-AbyssRewardText')) {
        Invoke-Expression ((Get-WorkerFunctionText $functionName) -replace '(?m)^(\s*)exit 4\s*$', '$1throw ''EXIT4''')
      }
      $refocusEverySeconds = 0
      $script:userYieldTotalMs = [double]0; $script:userTouchTotalMs = [double]0; $script:captureFailTotalMs = [double]0; $script:captureFailingSince = $null
      $script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:captureFailCause = ''
      $entryStart = [datetime]'2026-12-20T12:00:00'
      function Get-Date { return $entryStart.AddSeconds($script:entrySeconds) }
      function Start-Sleep { param([int]$Milliseconds = 0, [double]$Seconds = 0) $script:entrySeconds += ($Milliseconds / 1000.0) + $Seconds }
      function Invoke-PurchasePopupSweep { param($Game) $script:entryTurns++; if ($script:entryTurns -gt 1000) { throw '모의 회전 1000회 초과 (끝나지 않는 고리)' }; return $false }
      function Get-GameRegionOcrText {
        # 1908 · 150% 창의 2버튼 - 파티 영역은 깨지고(2026-12-18 ~ 19 실측문) 표지를 피한 영역은 '이동하기'
        param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale, $Engine)
        if ($ReferenceX -eq $rgPartyEnterBtn[0]) { return 'Space0`동6\기' }
        return '이동하기'
      }
      function Get-GameOcrText { param($Game) return '파티 찾기 Space 이동하기' }
      function Test-HomeEndEscHud { param($Game) return $false }
      function Get-AbyssPanelKind { param($Game) return 'none' }
      function Write-LifeDiagnostics { param($Game, [string]$Context, [switch]$CaptureOnly) $script:entryDiags += , ('{0}/{1}' -f $Context, [bool]$CaptureOnly) }
      [void]@(Invoke-AbyssPartyLeaderEntry -Game $script:caseGame)
    }
  } catch { $outcome = [string]$_.Exception.Message }
  return [pscustomobject]@{
    Outcome = $outcome; Order = ($script:order -join ' '); Purposes = ($script:offPurposes -join ','); Tries = ($script:clickTries -join ' ')
    Reasons = (@($script:readReasons | Select-Object -Unique) -join ','); Left = ($script:readQueue.Count + $script:clickQueue.Count)
    Log = $(if ($script:logs.Count) { $script:logs[-1] } else { '' }); Diags = ($script:entryDiags -join ','); Seconds = $script:entrySeconds
  }
}
$leaderToggleReason = '모르는 사람이 빈자리를 채우지 않게'
$r = Invoke-MoveToggleCase '파티장' -Reads @((New-ReadResult $P1 'on'), (New-ReadResult $P1 'on'), (New-ReadResult $P1 'off')) -Clicks @('sent')
Check-Equal 'M LM1 파티장 · 토글 켜짐 → 끄기 함수(leader) 1 → 그다음 이동 갈래 판독 (읽기 사유 = 파티장 사유)' ('{0}|{1}|{2}|{3}|{4}|{5}' -f $r.Outcome, $r.Order, $r.Purposes, $r.Tries, $r.Reasons, $r.Left) `
  "pass|read off read focus click sleep900 read branch|leader|1197,342|$leaderToggleReason|0"
$r = Invoke-MoveToggleCase '파티장' -Reads @((New-ReadResult $P1 'on'), (New-ReadResult $P1 'on')) -Clicks @('cursor')
Check-Equal 'M LM1 (끄지 못함) 끄기 함수의 정지가 이동 갈래 앞에서 남 - 이동 갈래 판독 0' ('{0}|{1}|{2}' -f $r.Outcome, $r.Order, $r.Purposes) 'EXIT4|read off read focus click|leader'
$r = Invoke-MoveToggleCase '파티장' -Reads @('target-stop')
Check-Equal 'M LM1 (목표 미확인) 읽기 함수의 정지가 이동 갈래 앞에서 남 - 끄기 0 · 이동 갈래 판독 0' ('{0}|{1}|{2}' -f $r.Outcome, $r.Order, $r.Purposes) 'EXIT4:target|read|'
$r = Invoke-MoveToggleCase '파티장' -Reads @((New-ReadResult $P1 'off'))
Check-Equal 'M LM2 파티장 · 토글 꺼짐 → 끄기 0 → 이동 갈래 판독' ('{0}|{1}|{2}|{3}' -f $r.Outcome, $r.Order, $r.Purposes, $r.Reasons) "pass|read branch||$leaderToggleReason"
foreach ($unknownCase in @(@{ Name = '라벨 미검출'; Point = $null }, @{ Name = '앵커 있음'; Point = $P1 })) {
  $r = Invoke-MoveToggleCase '파티장' -Reads @((New-ReadResult $unknownCase.Point 'unknown'))
  Check-Equal "M LM3 파티장 · 토글 못 알아봄($($unknownCase.Name)) → 끄기 0 · 정지 0 → 이동 갈래 판독 (난이도 뒤의 끄기 함수가 확정)" ('{0}|{1}|{2}' -f $r.Outcome, $r.Order, $r.Purposes) 'pass|read branch|'
}
foreach ($otherMatching in '우연한 만남', '파티찾기') {
  $r = Invoke-MoveToggleCase $otherMatching -Reads @((New-ReadResult $P1 'on'))
  Check-Equal "M LM4 $otherMatching · 토글 켜짐 → 이 자리의 토글 읽기 0 · 끄기 0" ('{0}|{1}|{2}' -f $r.Outcome, $r.Order, $r.Purposes) 'pass|branch|'
}
$r = Invoke-MoveToggleCase '파티장' -Reads @((New-ReadResult $P1 'on'), (New-ReadResult $P1 'on'), (New-ReadResult $P1 'off')) -Clicks @('sent') -BranchKind 'enter' -ThenEntry
Check-Equal "M LM5 끈 직후 이동 갈래가 옛 배치를 읽어 지나감 → 버튼 '이동하기' → 첫 입장 루프 클릭 0(누른 것은 토글뿐) · 진단 1 · 60초 안내 · 코드 4" `
  ('{0}|{1}|{2}|{3}|{4}' -f $r.Outcome, $r.Order, $r.Tries, $r.Diags, $r.Log) `
  ("EXIT4|read off read focus click sleep900 read branch|1197,342|파티장 첫 입장 준비 화면 미확인/True|[완료] ${abyssPartyEnterLimitSeconds}초 안에 '입장하기' 를 눌러도 되는 화면을 확인하지 못해 누르지 않고 정지합니다 - 화면을 확인하고 던전 앞에서 다시 시작해 주세요")
Check-Equal "M LM5 끝난 때 = 첫 입장 한도(가상 초) - 실제 $($r.Seconds)" (($r.Seconds -ge $abyssPartyEnterLimitSeconds) -and ($r.Seconds -lt ($abyssPartyEnterLimitSeconds + 1))) $true

# 게임 객체 전달 (A' ~ M 의 모든 행): 대역마다 시험이 넘긴 그 객체를 받음 (구현 리뷰 P3)
Check-Equal '인자: 대역이 받은 게임 객체가 모두 시험이 넘긴 것 (틀린 대역)' (@($script:wrongGameCallers | Select-Object -Unique) -join ',') ''
Check-Equal '인자: 확인한 대역 종류' (@($script:gameArgSeen.Keys | Sort-Object) -join ',') 'branch,capture,click,find,focus,off,park,probe,read,state,title,titletext,words,yield'

# ── A. 그림 재생 (개발 PC) ──
# 정답 = 렌더별 토글 상자 안 토글 초록(13,179,118 ±25) 비율 0.3 초과를 on 으로 잰 값(판정 함수와 다른 방법 - 2026-12-12 23:45 측정).
# 렌더 상자(기준 좌표 x0, x1, y0, y1): dev = 개발 PC 1272 · small = 타 PC 작은 렌더 · big144 = 1908/1914 창 DPI 144 · big96 = 1908 창 DPI 96
$replayBoxes = @{ dev = @(1188, 1228, 330, 352); small = @(1203, 1235, 406, 423); big144 = @(1196, 1232, 367, 388); big96 = @(1197, 1233, 364, 384) }
$replayRows = @(
  @('on', 'dev', '어비스\20260916_어비스상세_제목판독_탭별\2_함께하기_토글켬.png'),
  @('on', 'small', '어비스\20260915_타PC_어비스_입장미감지_트래커상단잘림\error_20260915_h02m48s43.png'),
  @('on', 'big144', '어비스\20261008_메뉴아이콘_실기3_2차\frames\cap_091223_321_1914x1079.png'),
  @('on', 'big144', '어비스\20261008_메뉴아이콘_실기3_2차\frames\cap_091225_539_1914x1079.png'),
  @('on', 'big144', '어비스\20261008_메뉴아이콘_실기3_2차\frames\cap_091227_757_1914x1079.png'),
  @('on', 'big144', '어비스\20261001_⑥e_실기\frames\cap_105437_521_1908x1076.png'),
  @('on', 'big144', '어비스\20261001_⑥e_실기\frames\cap_110656_490_1908x1076.png'),
  @('on', 'big144', '어비스\20261001_⑥e_실기\frames2\cap_133623_989_1908x1076.png'),
  @('on', 'big144', '어비스\20261001_⑥e_실기\frames2\cap_134620_019_1908x1076.png'),
  @('on', 'big144', '어비스\20261001_⑥e_실기\frames2\cap_135405_924_1908x1076.png'),
  @('on', 'big96', '어비스\20261123_필드표본분류기_관측기표본\obs_20261103_102453_cap_102453_876_00001_start.png'),
  @('off', 'dev', '어비스\20260916_어비스상세_제목판독_탭별\1_함께하기_토글끔.png'),
  @('off', 'dev', '어비스\20261212_v2113_⑥b실기2_파티GUI통합\live2\a_error_20261212_h03m39s04.png'),
  @('off', 'dev', '어비스\20260921_파티장4인_토글ON풀파티_다시하기_팝업없음_보상화면대기_준비패널_실측\cap_211416_549_1272x717.png'),
  @('off', 'dev', '어비스\20260921_파티장4인_토글OFF_입장하기_파티패널준비취소_다른던전가기2회_실측\cap_204026_923_1272x717.png'),
  # 2026-12-18 함께하기 2버튼 판독 사고의 오류 그림 5장: 하단이 '파티 찾기' + '입장하기/이동하기' 2버튼(토글이 꺼졌을 때만 나오는 배치)이라 'off'
  @('off', 'big96', '어비스\20261218_토글앵커실기\1908_error_20261218_h15m35s09.png'),
  @('off', 'big96', '어비스\20261218_토글앵커실기\1908_error_20261218_h15m36s58.png'),
  @('off', 'big144', '어비스\20261218_토글앵커실기\150pct_error_20261218_h16m24s41.png'),
  @('off', 'big144', '어비스\20261218_토글앵커실기\150pct_판2_error_20261218_h16m47s34.png'),
  @('off', 'big144', '어비스\20261218_토글앵커실기\150pct_판3_error_20261218_h16m59s13.png'),
  @('anchor', 'dev', '어비스\20260918_다른던전가기_01b_카드클릭후_상세화면_광기의동굴_함께하기_1272x717.png'),
  @('null', '', '어비스\20260918_다른던전가기_02_카드클릭직후_광기의동굴_우연한만남_00_1272x717.png'),
  @('null', '', '어비스\20260915_타PC_어비스_입장미감지_트래커상단잘림\error_20260915_h03m24s43.png'),
  @('null', '', '어비스\20261127_v2113_입장조건미달_입장하기비활성\error_20261127_h04m15s44.png'),
  @('null', '', '어비스\20261128_v2113_입장조건미달_재발\error_20261128_h06m06s25.png'),
  @('null', '', '어비스\20260918_다시하기_01_클릭직후_우연한만남패널_1of4_1272x717.png'),
  @('null', '', '어비스\20260918_다시하기_02_4명모임_1272x717.png'),
  @('null', '', '어비스\20260918_다른던전가기_01_어비스선택오버레이_3카드_X_1272x717.png'),
  @('null', '', '어비스\20260918_다른던전가기_03_매칭중_3of4_1272x717.png'),
  @('null', '', '어비스\20260918_다시하기_00_보상화면_3버튼_1272x717.png'),
  # 혼자하기 탭 - '우연한 만남' 토글이 없음. 파티장 첫 입장의 누르기 전 재확정(Confirm-AbyssPartyEnterTarget)이 이것으로 탭을 거릅니다 (구현 명세 ⑥d 5.1)
  @('null', '', '어비스\20260916_어비스상세_제목판독_탭별\3_혼자하기.png'),
  @('null', '', '어비스\20261026_⑤_다시하기\1차\frames\cap_182128_584_1272x717.png')
)
Check-Equal 'A 목록: 32장 = on 11 · off 9 · 앵커만 1 · 음성 11' `
  ('{0} = {1} · {2} · {3} · {4}' -f $replayRows.Count, @($replayRows | Where-Object { $_[0] -eq 'on' }).Count, @($replayRows | Where-Object { $_[0] -eq 'off' }).Count,
    @($replayRows | Where-Object { $_[0] -eq 'anchor' }).Count, @($replayRows | Where-Object { $_[0] -eq 'null' }).Count) '32 = 11 · 9 · 1 · 11'
$imageRoot = Join-Path $root '던전이미지'
if (-not (Test-Path -LiteralPath $imageRoot)) {
  "SKIP A 그림 재생: 던전이미지 폴더가 없어 건너뜁니다 (로컬 전용 - 개발 PC 외): $imageRoot"
} else {
  # 루트가 있는데 목록 파일이 없으면 SKIP 이 아니라 FAIL - 파일 하나 이동이 핵심 재현을 조용히 끄지 않게 (러너 머리 2026-10-07 SKIP 규칙)
  $missingReplay = 0
  foreach ($listedRow in $replayRows) {
    if (-not (Test-Path -LiteralPath (Join-Path $imageRoot $listedRow[2]))) {
      "FAIL A 목록 파일 없음: 던전이미지\$($listedRow[2]) - 폴더를 옮겼다면 이 테스트의 경로도 함께 고칠 것"
      $fails++; $missingReplay++
    }
  }
  $ocrKoreanEngine = $null; $ocrEnglishEngine = $null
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
    $ocrEnglishEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('en-US')))
  } catch {
    $ocrUnavailableReason = $_.Exception.Message
  }
  if ((-not $ocrKoreanEngine) -or (-not $ocrEnglishEngine)) {
    "SKIP A 그림 재생: en-US · ko OCR 엔진을 만들 수 없어 건너뜁니다 (언어 팩 없음) $ocrUnavailableReason"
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
      # 1:1 복사 - 크기를 바꾸지 않고 보간 · 합성이 섞이지 않게 둡니다 (선례 test_abyss_esc_point_offline). 워커에서 이 Graphics 는 화면 취득에만 쓰입니다
      param($Graphics, [int]$Left, [int]$Top, [int]$Width, [int]$Height)
      $Graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
      $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
      $Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
      $Graphics.DrawImage($script:replayWindow, (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)), (New-Object System.Drawing.Rectangle($Left, $Top, $Width, $Height)), [System.Drawing.GraphicsUnit]::Pixel)
    }
    # 워커 캡처 본문 그대로 - 화면 취득 한 줄만 그림의 같은 자리를 옮기는 것으로 바꿉니다. 좌표 반올림 · HighQualityBicubic 축소를 베끼면 워커가 바뀌어도
    # 재생은 옛 동작으로 통과하므로 본문을 씁니다 (1908 · 1914 의 상태 캡처는 약 38x8 을 25x5 로 줄여 축소 방식이 경계색을 바꿈 - 설계 리뷰 3차 P3)
    $captureSource = Get-WorkerFunctionText 'Get-GameRegionCapture'
    $screenCopyLine = '$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)'
    $pixelSource = Get-WorkerFunctionText 'Get-GamePixel'
    $pixelCopyLine = '$graphics.CopyFromScreen($point.X, $point.Y, 0, 0, $bitmap.Size)'
    $ocrWordsSource = Get-WorkerFunctionText 'Get-GameRegionOcrWords'
    $ocrWordsHead = 'function Get-GameRegionOcrWords {'
    Check-Equal 'A 재생 전제: 캡처 본문의 화면 취득 줄 · 픽셀 판독의 화면 취득 줄 · 단어 판독 함수 머리가 각각 1곳' `
      ('{0}/{1}/{2}' -f [regex]::Matches($captureSource, [regex]::Escape($screenCopyLine)).Count, [regex]::Matches($pixelSource, [regex]::Escape($pixelCopyLine)).Count,
        [regex]::Matches($ocrWordsSource, [regex]::Escape($ocrWordsHead)).Count) '1/1/1'
    Invoke-Expression ($captureSource.Replace($screenCopyLine, 'Copy-ReplayRegion -Graphics $sourceGraphics -Left $cropLeft -Top $cropTop -Width $cropWidth -Height $cropHeight'))
    Invoke-Expression ($pixelSource.Replace($pixelCopyLine, 'Copy-ReplayRegion -Graphics $graphics -Left $point.X -Top $point.Y -Width 1 -Height 1'))
    # 단어 판독은 워커 본문 그대로 부르고 앞에서 배율 · 엔진만 기록합니다 (넘겨받은 엔진이 실제로 쓰이므로 영어 엔진 변이도 판독 결과로 드러남)
    Invoke-Expression ($ocrWordsSource.Replace($ocrWordsHead, 'function Invoke-WorkerOcrWords {'))
    function Get-GameRegionOcrWords {
      param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale = 3, $Engine = $ocrKoreanEngine)
      $script:replayReads += , ("$Scale")
      if (-not [object]::ReferenceEquals($Engine, $ocrKoreanEngine)) { $script:replayNonKoreanReads++ }
      Invoke-WorkerOcrWords -Game $Game -ReferenceX $ReferenceX -ReferenceY $ReferenceY -RegionWidth $RegionWidth -RegionHeight $RegionHeight -Scale $Scale -Engine $Engine
    }
    foreach ($functionName in @('Invoke-OcrOnBitmap', 'Await-WinRt', 'Select-DgChanceToggleAnchor', 'Find-AbyssChanceTogglePoint', 'Get-AbyssChanceToggleState', 'Get-ChanceToggleState', 'Get-ScaledScreenPoint')) {
      Invoke-Expression (Get-WorkerFunctionText $functionName)
    }
    $script:replayCaptureFailures = 0; $script:replayNonKoreanReads = 0
    $script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0
    $oldFixedPoint = @(1208, 339)   # 옛 $ptAbyssChanceToggle 기본값 - 오판 재현용 (워커에서는 지움)
    $replayStopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    foreach ($replayRow in $replayRows) {
      $expect = $replayRow[0]; $render = $replayRow[1]; $relative = $replayRow[2]
      $replayPath = Join-Path $imageRoot $relative
      if (-not (Test-Path -LiteralPath $replayPath)) { continue }   # 위에서 FAIL 로 셈
      $shortName = Split-Path -Leaf $relative
      $script:replayWindow = [System.Drawing.Bitmap]::FromFile($replayPath)
      try {
        [HoneyNogiInput]::WindowLeft = 0; [HoneyNogiInput]::WindowTop = 0
        [HoneyNogiInput]::WindowWidth = $script:replayWindow.Width; [HoneyNogiInput]::WindowHeight = $script:replayWindow.Height
        $script:replayReads = @()
        $anchor = Find-AbyssChanceTogglePoint -Game $fakeGame
        $readsText = ($script:replayReads -join ',')
        if ($expect -eq 'null') {
          $anchorText = $(if ($anchor) { '{0},{1}' -f $anchor.X, $anchor.Y } else { 'null' })
          Check-Equal "A 음성 → 미검출 (배율 3 · 2 · 4 모두): $shortName" ('{0}|{1}' -f $anchorText, $readsText) 'null|3,2,4'
          continue
        }
        if (-not $anchor) {
          Check-Equal "A 양성($expect · $render) → 라벨 앵커 검출: $shortName" "null|$readsText" '앵커 있음'
          continue
        }
        $box = $replayBoxes[$render]
        $inBox = ([int]$anchor.X -ge $box[0]) -and ([int]$anchor.X -le $box[1]) -and ([int]$anchor.Y -ge $box[2]) -and ([int]$anchor.Y -le $box[3])
        Check-Equal ("A 양성($expect · $render) 사다리의 첫 반환점이 토글 상자 안 [{0}..{1} x {2}..{3}] - 앵커 ({4},{5}) 배율 판독 {6}: {7}" -f $box[0], $box[1], $box[2], $box[3], $anchor.X, $anchor.Y, $readsText, $shortName) $inBox $true
        if ($expect -ne 'anchor') {
          $state = Get-AbyssChanceToggleState -Game $fakeGame -Point $anchor
          Check-Equal "A 양성($expect · $render) 앵커 자리 상태(작은 캡처) = 정답: $shortName" $state $expect
        }
        if (($expect -eq 'on') -and ($render -ne 'dev')) {
          # 사고 재현: 옛 고정점의 픽셀 판정은 켜진 토글을 'on' 으로 읽지 못함 (토글 밖 배경 - 고치기 전 오판)
          $oldState = Get-ChanceToggleState -Game $fakeGame -Point $oldFixedPoint
          Check-Equal "A 사고 재현($render): 옛 고정점 (1208,339) 의 판정이 'on' 이 아님: $shortName" ($oldState -ne 'on') $true
        }
      } finally {
        $script:replayWindow.Dispose(); $script:replayWindow = $null
      }
    }
    Check-Equal 'A 재생 중 캡처 실패 등록 0 · 한국어 아닌 엔진 판독 0' ('{0}/{1}' -f $script:replayCaptureFailures, $script:replayNonKoreanReads) '0/0'
    "INFO A 그림 재생 소요: $([int]$replayStopwatch.Elapsed.TotalSeconds)초"
  }
}

exit $fails
