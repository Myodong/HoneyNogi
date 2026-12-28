# 어비스 클리어 화면 재터치 회귀 (클리어화면재터치 설계 v1 - 2026-11-21 신설)
# 사고: 2026-11-18 05:26 허상의 정박지 매우 어려움 · 우연한 만남 무한 반복에서 클리어 감시가 하단 문구를 한 번 읽어 클리어로 래치했는데, 이어진 터치 헬퍼가
#   하단 판독 '十면을 터치咽八 l요' 를 클리어 문구로 다시 보지 못해 한 번도 누르지 않은 채 35초 시간 초과(코드 1)로 끝났다. 여기서 고정하는 것:
#   §0 소스 상수 캡처 - 문구 문턱 · 맹목 문턱 · 보류 간격 (C1 - 값 · 리터럴 · 서로 대입 0)
#   §1 순수 함수 - 하단 종류(Get-AbyssClearRetouchBottomKind) · 회전 판정(Resolve-AbyssClearRetouchStep) · [진단] 줄(Format-AbyssClearRetouchDiag) ·
#       시간 초과 문구(Format-AbyssClearRetouchTimeoutMessage). 기대 글자는 서식 함수를 거치지 않고 이 파일이 직접 짭니다(서식 함수 변이도 잡히게)
#   §2 실측 재생 - 사고 캡처 · 3버튼 · 정지 신호 · 버튼 전 보상 · 클리어 판독 그림을 워커 판독 경로 그대로 재생 (고치기 전 재현 P2 · 고친 뒤 P3)
#   §3 가상 시각 모의 - 새 루프(Invoke-AbyssClearRetouch)의 회전 순서 · 2단 간격 · 멈춤 단위 · 규칙 4 · 15 · 끝 문구 · [진단] 줄 (T 행)
#   §4 배선 - 호출부 두 곳과 루프 구조(주석 뺀 사본 · AST) (W 행)
#   하니스 공통부(§2 · §3) - 가상 시각 · 사건 기록 · 판정/스윕 회전 분류 감시 · 스코프 오염 · 모의 인자 검사 · 행 공통 불변식 ①~⑬ (§3 끝의 한 행이 단언)
# 행의 출처: 설계 7.1 표 + 변이 검증에서 살아남은 변이마다 더한 행(이름 붙인 변이 · 줄 삭제/연산자/리터럴 훑기 · 구조적 변이 제안 - 2026-11-21). 그렇게 더한 행은
#   주석에 '어떤 꼴이 왜 안 보였는지' 를 적었습니다 - 그 행을 지우거나 합칠 때 같은 구멍이 다시 열리지 않게 합니다
# 문턱에 기대는 시각은 §0 캡처값으로 적습니다(문턱 - 0.1 · 문턱 · 문턱 + 0.4) - 실측 뒤 상수를 바꾸면 C1 의 리터럴만 고칩니다(설계 3.5 실측 방법 4)
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
[Console]::OutputEncoding = [Text.Encoding]::UTF8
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

. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
$parseErrors = $null
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$parseErrors)
if ($parseErrors.Count -gt 0) { "FAIL 준비: 워커 파싱 오류 $($parseErrors.Count)건 - $($parseErrors[0].Message)"; exit 1 }
$functionAsts = @{}
foreach ($functionAst in $workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
  if (-not $functionAsts.ContainsKey($functionAst.Name)) { $functionAsts[$functionAst.Name] = $functionAst }
}
function Get-WorkerFunctionText {
  param([string]$Name)
  if (-not $functionAsts.ContainsKey($Name)) { throw "워커에서 함수를 찾지 못했습니다: $Name" }
  return [string]$functionAsts[$Name].Extent.Text
}
function Test-AstInsideFunction {
  # 노드가 함수 정의 안에 있는지 (같은 이름의 지역 대입을 최상위 상수로 잘못 잡지 않게)
  param($Node)
  for ($parentNode = $Node.Parent; $null -ne $parentNode; $parentNode = $parentNode.Parent) {
    if ($parentNode -is [System.Management.Automation.Language.FunctionDefinitionAst]) { return $true }
  }
  return $false
}
function Get-InnerExpression {
  # 괄호 · 원소 하나 파이프라인 · 명령식 껍질을 벗깁니다 (뜻에 닿지 않는 표기)
  param($Node)
  $current = $Node
  while ($null -ne $current) {
    if ($current -is [System.Management.Automation.Language.ParenExpressionAst]) { $current = $current.Pipeline; continue }
    if (($current -is [System.Management.Automation.Language.PipelineAst]) -and ($current.PipelineElements.Count -eq 1) -and ($current.PipelineElements[0] -is [System.Management.Automation.Language.CommandExpressionAst])) { $current = $current.PipelineElements[0].Expression; continue }
    if ($current -is [System.Management.Automation.Language.CommandExpressionAst]) { $current = $current.Expression; continue }
    break
  }
  return $current
}

# ── §0 준비 - 소스 상수 대입문 실행 (config 미정의 → 기본값) ──
$config = $null
function Get-ConfigValue { param($Root, [string[]]$Path, $Default) return $Default }
function Get-ConfigInteger { param($Root, [string[]]$Path, $Default, $Min, $Max) return $Default }
$RETOUCH_CONSTANT_NAMES = @('abyssClearRetouchSeconds', 'abyssClearBlindTouchSeconds', 'abyssClearHeavySpacingSeconds')
foreach ($constantName in (@('referenceWidth', 'referenceHeight', 'rgClearExit', 'rgClearScore', 'rgHomeEndEsc', 'rgAbyssMenu', 'ptClearCenter', 'timeoutExit', 'memberSweepStreakLimit') + $RETOUCH_CONSTANT_NAMES)) {
  $assign = $workerAst.Find({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq ('$' + $constantName)) -and (-not (Test-AstInsideFunction $node)) }, $true)
  if (-not $assign) { "FAIL 준비: 워커에서 `$$constantName 최상위 대입을 찾지 못했습니다"; exit 1 }
  Invoke-Expression $assign.Extent.Text
}
$R = [double]$abyssClearRetouchSeconds        # 문구 단계 결정 문턱 (마지막 실제 전송부터 무거운 회전에 들어갈지)
$B = [double]$abyssClearBlindTouchSeconds     # 맹목 단계 결정 문턱
$H = [double]$abyssClearHeavySpacingSeconds   # 보류 간격 (터치 없이 끝난 무거운 회전 · 커서 미확인 뒤 다음 무거운 회전까지)

# C1 소스 값 - 문구 3 · 맹목 6(임시 - 실기 측정 뒤 갱신, 설계 3.5 · 8절 '상수') · 보류 3 · 맹목 > 문구. 상수를 바꾸면 이 리터럴만 고칩니다
Check-Equal 'C1 소스 값 - 문구 문턱 · 맹목 문턱 · 보류 간격 (3 · 6 · 3 - 맹목 6초는 임시, 실기 상수 측정 뒤 갱신)' ('{0} · {1} · {2}' -f $R, $B, $H) '3 · 6 · 3'
Check-True 'C1 소스 값 - 맹목 문턱 > 문구 문턱 (맹목 단계가 문구 단계보다 길어야 버튼 전 보상 화면을 3초 단계로 누르지 않음 - 조건 5.3)' ($B -gt $R) ('{0} / {1}' -f $B, $R)
# C1 정적 - 세 대입문: 최상위 1 · 함수 안 0 · 우변 명령 0(config 읽기 아님) · 우변 변수 0(서로 대입하지 않음 - 뜻이 다른 상수는 이름을 나누고 서로 대입하지 않음) ·
#   우변 = 숫자 리터럴 하나(껍질을 벗긴 노드가 숫자 상수 - '1 + 2' 같은 같은 값 상수식도 리터럴이 아님)
foreach ($constantName in $RETOUCH_CONSTANT_NAMES) {
  $constantAssigns = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and
        (($node.Left.Extent.Text -replace '^\$(script:)?', '') -eq $constantName) }, $true))
  $topAssigns = @($constantAssigns | Where-Object { -not (Test-AstInsideFunction $_) })
  $innerAssigns = @($constantAssigns | Where-Object { Test-AstInsideFunction $_ })
  $rightCommands = $(if ($topAssigns.Count -ge 1) { @($topAssigns[0].Right.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true)).Count } else { -1 })
  $rightVariables = $(if ($topAssigns.Count -ge 1) { @($topAssigns[0].Right.FindAll({ param($node) $node -is [System.Management.Automation.Language.VariableExpressionAst] }, $true)).Count } else { -1 })
  $rightInner = $(if ($topAssigns.Count -ge 1) { Get-InnerExpression $topAssigns[0].Right } else { $null })
  $rightLiteral = ($rightInner -is [System.Management.Automation.Language.ConstantExpressionAst]) -and (-not ($rightInner -is [System.Management.Automation.Language.StringConstantExpressionAst])) -and
    (($rightInner.Value -is [int]) -or ($rightInner.Value -is [double]))
  Check-Equal ('C1 정적 ${0} - 최상위 대입 1 · 함수 안 0 · 우변 명령 0 · 우변 변수 0 · 우변 = 숫자 리터럴 하나' -f $constantName) `
    ('최상위 {0} · 함수 안 {1} · 우변 명령 {2} · 우변 변수 {3} · 리터럴 {4}' -f $topAssigns.Count, $innerAssigns.Count, $rightCommands, $rightVariables, $rightLiteral) '최상위 1 · 함수 안 0 · 우변 명령 0 · 우변 변수 0 · 리터럴 True'
}

# ── §1 순수 함수 ──
$RETOUCH_PURE_NAMES = @('Get-AbyssClearRetouchBottomKind', 'Resolve-AbyssClearRetouchStep', 'Format-AbyssClearRetouchDiag', 'Format-AbyssClearRetouchTimeoutMessage')
$missingPure = @($RETOUCH_PURE_NAMES | Where-Object { -not $functionAsts.ContainsKey($_) })
if ($missingPure.Count -gt 0) { "FAIL 준비: 워커에 새 순수 함수가 없습니다 - $($missingPure -join ', ')"; exit 1 }
foreach ($name in (@('Test-AbyssRewardText', 'Test-AbyssPanelOverRewardText', 'Get-AbyssClearPromptTextLevel') + $RETOUCH_PURE_NAMES)) { Invoke-Expression (Get-WorkerFunctionText $name) }

# B 행 - 하단 종류 (차례: 3버튼 → '나가기' → 안내문 → '취소' → 클리어 문구 strong·weak → 그 밖). 판독문은 보관 캡처 · 실기의 실측 판독
$BOTTOM_REWARD = '아이템을누르면상세정보를수있습니다나가기Space다세하기다른던전가기'   # 3버튼 보상 (09-18 실측 · 배율 3)
$BOTTOM_MEMBER = '아이템을누르면상세정보를수있습니다나가기파티장선택대기'             # 파티원 2버튼 (A1 · test_abyss_party_signatures 와 같은 판독문)
$BOTTOM_ENTRY = '아이템을누르면상세정보를수있습니다나가기입장대기중'                 # 접힌 준비 패널 (L5f)
$BOTTOM_REMATCH = '사제아이템을누르면상세정보를7나가기'                              # 재매칭 패널 하단 (09-18 실측 프레임)
$BOTTOM_ITEM = '아이템을누르면상)`引정보를수있습니다Space확인'                        # 아이템 상세 팝업 (0929-211927)
$BOTTOM_QUEST = '아이템을누르면상세정보테볼수있습니다확인'                            # 퀘스트 클리어 보상 화면
$BOTTOM_PROMPT = '화면을터치해주세요'                                                  # 클리어 화면 하단 (strong)
$BOTTOM_ACCIDENT = '十면을터치咽八lO'                                                  # 11-18 사고 판독 재현 (none - 옛 문턱도 거짓)
$BOTTOM_POWER = 'Space취소확인'                                                         # 권장 전투력 팝업 (11-17 관측)
$bottomRows = @(
  @('3버튼 보상', $BOTTOM_REWARD, 'reward'),
  @('파티원 2버튼', $BOTTOM_MEMBER, 'exit'),
  @('접힌 준비 패널', $BOTTOM_ENTRY, 'exit'),
  @('재매칭 패널 하단(3버튼 서명 아님)', $BOTTOM_REMATCH, 'exit'),
  @("재매칭 패널 하단이 '사제' 만 읽히는 프레임", '사제', 'none'),
  @('권장 인원 팝업', '㉬취소Space도전하기', 'cancel'),
  @('권장 인원 팝업 전환 프레임(기존 취소+도전하 식으로는 거짓)', '㉬취소Space전하기', 'cancel'),
  @('권장 전투력 팝업', $BOTTOM_POWER, 'cancel'),
  @('아이템 상세 팝업', $BOTTOM_ITEM, 'guide'),
  @('퀘스트 클리어 보상 화면', $BOTTOM_QUEST, 'guide'),
  @('클리어 문구(strong)', $BOTTOM_PROMPT, 'prompt'),
  @('클리어 문구 깨짐(weak) 1', '화면 터치6H 주세요', 'prompt'),
  @('클리어 문구 깨짐(weak) 2', '화면을 E!:치oH 주세°', 'prompt'),
  @('클리어 문구 깨짐(weak) 3', '화면으 터치해 주세요', 'prompt'),
  @('11-18 사고 판독 재현 1', $BOTTOM_ACCIDENT, 'none'),
  @('11-18 사고 판독 재현 2(오류 로그 35행)', '十면을 터치咽八 l요', 'none'),
  @('09-20 클리어 화면 판독', '화면을X해주', 'none'),
  @("로딩 팁 꼴 단독 낱말('터치하')", '스킬을터치하면자동으로사용합니다', 'none'),
  @('빈 판독문', '', 'none'),
  @('$null', $null, 'none'),
  @("낱말 안에 공백이 낀 판독문 '나 가기'(함수가 스스로 공백을 뺌 - 루프 밖에서 불러도 같은 종류)", '나 가기 파티장 선택 대기', 'exit'),
  @("낱말 안에 공백이 낀 판독문 '취 소'", 'Space 취 소 확인', 'cancel'),
  @("퇴장 확인 팝업의 두 버튼이 함께 읽힌 꼴(합성 - 실측 판독문 없음 · 차례 고정: '나가기' 가 '취소' 보다 먼저)", '취소나가기', 'exit'),
  @("안내문과 '취소' 가 함께 읽힌 꼴(합성 · 차례 고정: 안내문이 '취소' 보다 먼저)", '아이템을누르면상세정보를볼수있습니다취소', 'guide'),
  @("안내문의 '누르면' 이 깨지고 '정보를' 만 남은 꼴(합성 - 안내문 판정은 두 조각 가운데 하나면 됨)", '아이템을누르련상세정보를볼수있습니다확인', 'guide'),
  @("클리어 문구와 '취소' 가 함께 읽힌 꼴(합성 · 차례 고정: '취소' 가 문구보다 먼저 - 팝업 위에서는 누르지 않음)", '화면을터치해주세요취소', 'cancel'),
  @("클리어 문구와 안내문이 함께 읽힌 꼴(합성 · 차례 고정: 안내문이 문구보다 먼저)", '화면을터치해주세요아이템을누르면', 'guide'))
foreach ($bottomRow in $bottomRows) {
  Check-Equal ('§1 B 하단 종류 - {0} ''{1}''' -f $bottomRow[0], $bottomRow[1]) (Get-AbyssClearRetouchBottomKind -Text $bottomRow[1]) $bottomRow[2]
}

# S 행 - 회전 판정 (설계 3.6 판정 차례). 기본 입력 = 가벼운 회전 · 첫 터치 가벼움 거짓 · 전송 0 · 시각 없음(-1) · 하단 none · 패널 none · HUD 거짓 · HUD 정지 거짓 ·
#   세 문턱 = §0 캡처값. 기대 = 'Action/Reason/Blind'
function Test-StepRow {
  param([string]$Name, [hashtable]$Inputs, [string]$Want)
  $stepArgs = @{ HeavyTurn = $false; FirstTouchLight = $false; Sends = 0; SinceSendSeconds = -1; SinceHoldSeconds = -1; BottomKind = 'none'; PanelKind = 'none'
    HudVisible = $false; HudStopped = $false; RetouchSeconds = $R; BlindSeconds = $B; HeavySpacingSeconds = $H }
  foreach ($inputKey in $Inputs.Keys) { $stepArgs[$inputKey] = $Inputs[$inputKey] }
  $step = Resolve-AbyssClearRetouchStep @stepArgs
  Check-Equal "§1 S $Name" ('{0}/{1}/{2}' -f $step.Action, $step.Reason, $step.Blind) $Want
}
# 정상 판 첫 회전 (가벼운 회전 · 첫 터치 가벼움 참 · 전송 0) - 래치 뒤라 문구 양성을 다시 요구하지 않음(사고 수정의 핵심), 같은 하단의 정지 낱말만 봄
Test-StepRow '정상 첫 회전 prompt → touch · Blind 거짓' @{ FirstTouchLight = $true; BottomKind = 'prompt' } 'touch//False'
Test-StepRow '정상 첫 회전 none(깨진 문구) → touch · Blind 참' @{ FirstTouchLight = $true; BottomKind = 'none' } 'touch//True'
Test-StepRow '정상 첫 회전 exit · 보류 없음 → heavy-next' @{ FirstTouchLight = $true; BottomKind = 'exit' } 'heavy-next//False'
Test-StepRow '정상 첫 회전 guide · 보류 없음 → heavy-next' @{ FirstTouchLight = $true; BottomKind = 'guide' } 'heavy-next//False'
Test-StepRow '정상 첫 회전 cancel · 보류 없음 → heavy-next' @{ FirstTouchLight = $true; BottomKind = 'cancel' } 'heavy-next//False'
Test-StepRow '가벼운 회전 HUD 참은 보지 않음(무거운 회전만) → 정상 첫 회전 touch' @{ FirstTouchLight = $true; BottomKind = 'prompt'; HudVisible = $true } 'touch//False'
# 가벼운 회전 · 전송 0 · 첫 터치 가벼움 거짓 (양보 · 복구 · heavy-next · 클릭 생략 뒤) - 첫 터치도 무거운 회전에서
Test-StepRow '가벼운 회전 · 전송 0 · 첫 터치 가벼움 거짓 · 보류 없음 → heavy-next' @{ BottomKind = 'prompt' } 'heavy-next//False'
Test-StepRow '가벼운 회전 · 전송 0 · 첫 터치 가벼움 거짓 · guide → heavy-next (가벼운 회전 정지 낱말은 무거운 회전 진입을 막지 않음)' @{ BottomKind = 'guide' } 'heavy-next//False'
Test-StepRow ('가벼운 회전 · 전송 0 · 첫 터치 가벼움 거짓 · 보류 뒤 {0}초(보류 간격 - 0.1) → hold spacing' -f ($H - 0.1)) @{ SinceHoldSeconds = ($H - 0.1) } 'hold/spacing/False'
Test-StepRow ('가벼운 회전 · 전송 0 · 첫 터치 가벼움 거짓 · 보류 뒤 {0}초(보류 간격) → heavy-next' -f $H) @{ SinceHoldSeconds = $H } 'heavy-next//False'
# 서로 다른 시험값 행 (문구 3 · 맹목 6 · 보류 4) - 소스 값은 문구 = 보류 = 3 이라 두 매개변수를 바꿔 읽어도 위 행은 그대로입니다 (MU13 ⓐ · ⓑ)
$distinctThresholds = @{ RetouchSeconds = 3; BlindSeconds = 6; HeavySpacingSeconds = 4 }
Test-StepRow '시험값(문구 3·맹목 6·보류 4) 가벼운 회전 · 전송 0 · 보류 뒤 3.9초 → hold spacing (보류 비교가 보류 매개변수를 읽음 - MU13 ⓐ)' ($distinctThresholds + @{ SinceHoldSeconds = 3.9 }) 'hold/spacing/False'
Test-StepRow '시험값 가벼운 회전 · 전송 0 · 보류 뒤 4.0초 → heavy-next' ($distinctThresholds + @{ SinceHoldSeconds = 4.0 }) 'heavy-next//False'
Test-StepRow '시험값 가벼운 회전 · 전송 1 · prompt · 전송 뒤 2.9초 → hold interval' ($distinctThresholds + @{ Sends = 1; BottomKind = 'prompt'; SinceSendSeconds = 2.9 }) 'hold/interval/False'
Test-StepRow '시험값 가벼운 회전 · 전송 1 · prompt · 전송 뒤 3.0초 → heavy-next (prompt due 가 문구 매개변수를 읽음 - MU13 ⓑ)' ($distinctThresholds + @{ Sends = 1; BottomKind = 'prompt'; SinceSendSeconds = 3.0 }) 'heavy-next//False'
# 시작 S 판 첫 무거운 회전 (전송 0 - 늘 due)
Test-StepRow 'S 첫 무거운 회전 깨끗(prompt) → touch · Blind 거짓' @{ HeavyTurn = $true; BottomKind = 'prompt' } 'touch//False'
Test-StepRow 'S 첫 무거운 회전 깨끗(none) → touch · Blind 참' @{ HeavyTurn = $true; BottomKind = 'none' } 'touch//True'
Test-StepRow 'S 첫 무거운 회전 HUD → hud-stop hud' @{ HeavyTurn = $true; HudVisible = $true } 'hud-stop/hud/False'
Test-StepRow 'S 첫 무거운 회전 패널(matching) → hold panel' @{ HeavyTurn = $true; PanelKind = 'matching' } 'hold/panel/False'
Test-StepRow 'S 첫 무거운 회전 하단 exit → hold exit' @{ HeavyTurn = $true; BottomKind = 'exit' } 'hold/exit/False'
Test-StepRow 'S 첫 무거운 회전 하단 guide → hold guide' @{ HeavyTurn = $true; BottomKind = 'guide' } 'hold/guide/False'
Test-StepRow 'S 첫 무거운 회전 하단 cancel → hold cancel' @{ HeavyTurn = $true; BottomKind = 'cancel' } 'hold/cancel/False'
Test-StepRow '무거운 회전 · 패널 ready · 하단 guide → hold panel (패널이 이름을 먼저 받음)' @{ HeavyTurn = $true; PanelKind = 'ready'; BottomKind = 'guide' } 'hold/panel/False'
# 2단 간격 - 가벼운 회전 (전송 1)
Test-StepRow ('가벼운 회전 · prompt · 전송 뒤 {0}초(문구 문턱 - 0.1) → hold interval' -f ($R - 0.1)) @{ Sends = 1; BottomKind = 'prompt'; SinceSendSeconds = ($R - 0.1) } 'hold/interval/False'
Test-StepRow ('가벼운 회전 · prompt · 전송 뒤 {0}초(문구 문턱) → heavy-next' -f $R) @{ Sends = 1; BottomKind = 'prompt'; SinceSendSeconds = $R } 'heavy-next//False'
Test-StepRow ('가벼운 회전 · none · 전송 뒤 {0}초(문구 문턱 - 맹목 단계라 아직) → hold interval' -f $R) @{ Sends = 1; BottomKind = 'none'; SinceSendSeconds = $R } 'hold/interval/False'
Test-StepRow ('가벼운 회전 · none · 전송 뒤 {0}초(맹목 문턱 - 0.1) → hold interval' -f ($B - 0.1)) @{ Sends = 1; BottomKind = 'none'; SinceSendSeconds = ($B - 0.1) } 'hold/interval/False'
Test-StepRow ('가벼운 회전 · none · 전송 뒤 {0}초(맹목 문턱) → heavy-next' -f $B) @{ Sends = 1; BottomKind = 'none'; SinceSendSeconds = $B } 'heavy-next//False'
Test-StepRow ('가벼운 회전 · guide · 전송 뒤 {0}초(문구 문턱 - 정지 낱말은 문구가 아님) → hold interval' -f $R) @{ Sends = 1; BottomKind = 'guide'; SinceSendSeconds = $R } 'hold/interval/False'
Test-StepRow ('가벼운 회전 · guide · 전송 뒤 {0}초(맹목 문턱) → heavy-next (정지 낱말은 무거운 회전 진입을 막지 않음)' -f $B) @{ Sends = 1; BottomKind = 'guide'; SinceSendSeconds = $B } 'heavy-next//False'
Test-StepRow ('가벼운 회전 · 전송 1 · due · 보류 뒤 {0}초(보류 간격 - 0.1) → hold spacing' -f ($H - 0.1)) @{ Sends = 1; BottomKind = 'none'; SinceSendSeconds = $B; SinceHoldSeconds = ($H - 0.1) } 'hold/spacing/False'
# 2단 간격 - 무거운 회전 (자기 회전의 새 하단으로 due 를 다시 정함 · HUD 는 due 보다 먼저)
Test-StepRow ('무거운 회전 · 하단이 빈 값으로 바뀜(none) · 전송 뒤 {0}초 → hold interval (전이 프레임을 문구 단계로 누르지 않음)' -f ($R + 0.2)) @{ HeavyTurn = $true; Sends = 1; BottomKind = 'none'; SinceSendSeconds = ($R + 0.2) } 'hold/interval/False'
Test-StepRow ('무거운 회전 · 전송 1 · 전송 뒤 {0}초 · 하단 none · HUD 참 → hud-stop (HUD 가 due 앞)' -f ($R + 0.5)) @{ HeavyTurn = $true; Sends = 1; BottomKind = 'none'; SinceSendSeconds = ($R + 0.5); HudVisible = $true } 'hud-stop/hud/False'
Test-StepRow ('무거운 회전 · 전송 1 · prompt · 전송 뒤 {0}초 → touch · Blind 거짓' -f $R) @{ HeavyTurn = $true; Sends = 1; BottomKind = 'prompt'; SinceSendSeconds = $R } 'touch//False'
Test-StepRow ('무거운 회전 · 전송 1 · none · 전송 뒤 {0}초 → touch · Blind 참' -f $B) @{ HeavyTurn = $true; Sends = 1; BottomKind = 'none'; SinceSendSeconds = $B } 'touch//True'
Test-StepRow ('무거운 회전 · due · 보류 뒤 {0}초(보류 간격 - 0.1) → touch (보류 간격은 가벼운 회전의 진입만 막음)' -f ($H - 0.1)) @{ HeavyTurn = $true; Sends = 1; BottomKind = 'none'; SinceSendSeconds = $B; SinceHoldSeconds = ($H - 0.1) } 'touch//True'
# HUD 정지 뒤 · 판독 없음
Test-StepRow 'HUD 정지 뒤 가벼운 회전 → hold hud-stopped' @{ Sends = 1; BottomKind = 'none'; SinceSendSeconds = $B; HudStopped = $true } 'hold/hud-stopped/False'
Test-StepRow 'HUD 정지가 HUD 보다 먼저(무거운 회전 · HUD 참이어도) → hold hud-stopped' @{ HeavyTurn = $true; HudVisible = $true; HudStopped = $true } 'hold/hud-stopped/False'
Test-StepRow "하단 종류 ''(이 회전 판독 없음) → hold no-read" @{ FirstTouchLight = $true; BottomKind = '' } 'hold/no-read/False'
Test-StepRow "하단 종류 '' 가 HUD 정지보다 먼저 → hold no-read" @{ BottomKind = ''; HudStopped = $true } 'hold/no-read/False'
Test-StepRow "무거운 회전 · 하단 종류 '' → hold no-read (HUD 참이어도)" @{ HeavyTurn = $true; BottomKind = ''; HudVisible = $true } 'hold/no-read/False'
# due 의 낱칸과 0 경계 (기계적 변이 훑기 11-21 에서 살아남은 자리). 루프는 '전송 0 ⇔ 전송 뒤 시각 없음(-1)' 으로만 넘기지만, 판정 차례 4 의 세 조건(전송 0 · 시각 없음 · 문턱)은
#   서로 독립이고 0 은 '시각 없음' 이 아닙니다 - 조건을 묶거나 경계를 옮긴 변이가 이 행들에서 갈립니다
Test-StepRow '무거운 회전 · 전송 0 · 전송 뒤 1.0초(전송 0 이면 시각과 무관하게 due) · prompt → touch' @{ HeavyTurn = $true; Sends = 0; BottomKind = 'prompt'; SinceSendSeconds = 1.0 } 'touch//False'
Test-StepRow '무거운 회전 · 전송 2 · 전송 뒤 시각 없음(-1 = 간격 만족) · prompt → touch' @{ HeavyTurn = $true; Sends = 2; BottomKind = 'prompt'; SinceSendSeconds = -1 } 'touch//False'
Test-StepRow '무거운 회전 · 전송 2 · 전송 뒤 0초(0 은 시각 없음이 아님) · prompt → hold interval' @{ HeavyTurn = $true; Sends = 2; BottomKind = 'prompt'; SinceSendSeconds = 0 } 'hold/interval/False'
Test-StepRow '가벼운 회전 · 전송 1 · due · 보류 뒤 0초(0 은 보류 없음이 아님) → hold spacing' @{ Sends = 1; BottomKind = 'none'; SinceSendSeconds = $B; SinceHoldSeconds = 0 } 'hold/spacing/False'
# 가벼운 회전의 정지 낱말 ∧ 보류 중 (제안 변이 검토 11-21) - '정지 낱말은 무거운 회전 진입을 막지 않는다' 는 보류 간격을 건너뛴다는 뜻이 아닙니다. 낱말이 남는 화면에서
#   무거운 회전(커서 대피)은 보류 간격마다 옵니다
Test-StepRow ('가벼운 회전 · 전송 0 · guide · 보류 뒤 {0}초(보류 간격 - 0.1) → hold spacing (정지 낱말도 보류 간격을 건너뛰지 않음)' -f ($H - 0.1)) @{ BottomKind = 'guide'; SinceHoldSeconds = ($H - 0.1) } 'hold/spacing/False'
Test-StepRow ('가벼운 회전 · 전송 1 · exit · due · 보류 뒤 {0}초(보류 간격 - 0.1) → hold spacing' -f ($H - 0.1)) @{ Sends = 1; BottomKind = 'exit'; SinceSendSeconds = $B; SinceHoldSeconds = ($H - 0.1) } 'hold/spacing/False'
Test-StepRow ('가벼운 회전 · 전송 1 · exit · due · 보류 뒤 {0}초(보류 간격) → heavy-next' -f $H) @{ Sends = 1; BottomKind = 'exit'; SinceSendSeconds = $B; SinceHoldSeconds = $H } 'heavy-next//False'
# 무거운 회전의 판정 차례 3 → 4 → 6 (HUD → due → 패널 · 정지 낱말) - 두 신호가 겹친 낱칸. HUD 는 간격 · 패널과 무관한 판 단위 멈춤이고, due 가 아니면 패널 · 정지 낱말이 보여도
#   사유는 interval 입니다(막은 신호로 남기지 않음)
Test-StepRow '무거운 회전 · HUD 참 ∧ 패널 matching → hud-stop (HUD 가 패널보다 먼저)' @{ HeavyTurn = $true; HudVisible = $true; PanelKind = 'matching' } 'hud-stop/hud/False'
Test-StepRow '무거운 회전 · HUD 참 ∧ 하단 prompt → hud-stop (문구가 읽혀도 HUD 면 멈춤 - 래치 오탐 판의 문구는 다음 회전에도 읽힘)' @{ HeavyTurn = $true; HudVisible = $true; BottomKind = 'prompt' } 'hud-stop/hud/False'
Test-StepRow '무거운 회전 · HUD 참 ∧ 하단 exit → hud-stop (HUD 가 정지 낱말보다 먼저 - 판 단위 멈춤)' @{ HeavyTurn = $true; HudVisible = $true; BottomKind = 'exit' } 'hud-stop/hud/False'
Test-StepRow '무거운 회전 · 패널 matching ∧ 하단 prompt → hold panel (문구가 읽혀도 패널이면 누르지 않음)' @{ HeavyTurn = $true; PanelKind = 'matching'; BottomKind = 'prompt' } 'hold/panel/False'
Test-StepRow '무거운 회전 · 전송 1 · 전송 뒤 1.0초(due 아님) · 패널 matching → hold interval (간격이 패널보다 먼저)' @{ HeavyTurn = $true; Sends = 1; SinceSendSeconds = 1.0; PanelKind = 'matching' } 'hold/interval/False'
Test-StepRow '무거운 회전 · 전송 1 · 전송 뒤 1.0초(due 아님) · 하단 guide → hold interval (간격이 정지 낱말보다 먼저)' @{ HeavyTurn = $true; Sends = 1; SinceSendSeconds = 1.0; BottomKind = 'guide' } 'hold/interval/False'
Test-StepRow '무거운 회전 · 전송 1 · 전송 뒤 1.0초(due 아님) · 하단 exit → hold interval' @{ HeavyTurn = $true; Sends = 1; SinceSendSeconds = 1.0; BottomKind = 'exit' } 'hold/interval/False'
Test-StepRow '무거운 회전 · 전송 1 · 전송 뒤 1.0초(due 아님) · 하단 cancel → hold interval' @{ HeavyTurn = $true; Sends = 1; SinceSendSeconds = 1.0; BottomKind = 'cancel' } 'hold/interval/False'
Test-StepRow 'HUD 정지 뒤 가벼운 회전 · 하단 prompt · due → hold hud-stopped (문구가 읽혀도 정지는 판 단위)' @{ Sends = 1; BottomKind = 'prompt'; SinceSendSeconds = $R; HudStopped = $true } 'hold/hud-stopped/False'

# F 행 - [진단] 줄 (성공 4.2 · 시간 초과 집계 4.3). 기대 글자는 직접 짭니다
$diagArgs = @{ Outcome = 'reward'; KindCounts = @{}; HeavyTurns = 0; Sends = 2; BlindSends = 2; FirstSendReadable = $false; FirstSendSeconds = 0.94; RewardSeconds = 10.36
  ClickYields = 0; CursorMissesBefore = 0; CursorMissesAfter = 0; YieldTurns = 0; SweepTurns = 0; RecoveredTurns = 0; ReadFailTurns = 0; BottomText = $BOTTOM_ACCIDENT }
Check-Equal '§1 F1 성공 줄 - 전송 · 문구 안 읽힘 · 첫 전송 문구 안 읽힘 · 첫 전송까지 · 보상 화면까지(0.1초) · 마지막 클리어 화면 하단' (Format-AbyssClearRetouchDiag @diagArgs) `
  "[진단] 클리어 화면 재터치 보상 화면 확인 - 터치 전송 2 (문구 안 읽힘 2 · 첫 전송 문구 안 읽힘) · 첫 전송까지 0.9초 · 첫 전송 뒤 보상 화면까지 10.4초 / 마지막 클리어 화면 하단 '十면을터치咽八lO'"
# 60자 자름의 시험 글자는 자리마다 다른 글자입니다 - 같은 글자만 이으면 자르는 시작 자리가 밀려도(1번째부터 60자) 같은 글자가 나와 가려집니다(리터럴 변이 훑기 11-21).
#   기대 글자는 60자를 따로 지어 적습니다(자르는 식을 빌리지 않음)
$LONG_UNIT = '가나다라마바사아자차'
$diagArgs.Sends = 2; $diagArgs.BlindSends = 0; $diagArgs.FirstSendReadable = $true; $diagArgs.FirstSendSeconds = 1.02; $diagArgs.RewardSeconds = 5.66; $diagArgs.BottomText = ($LONG_UNIT * 7)
Check-Equal '§1 F2 성공 줄 - 문구 단계로만 두 번(문구 안 읽힘 0 · 첫 전송 문구 읽힘) · 하단 70자 → 앞 60자' (Format-AbyssClearRetouchDiag @diagArgs) `
  ("[진단] 클리어 화면 재터치 보상 화면 확인 - 터치 전송 2 (문구 안 읽힘 0 · 첫 전송 문구 읽힘) · 첫 전송까지 1.0초 · 첫 전송 뒤 보상 화면까지 5.7초 / 마지막 클리어 화면 하단 '" + ($LONG_UNIT * 6) + "'")
$diagArgs.BottomText = (($LONG_UNIT * 6) + '끝')
Check-Equal '§1 F2b 성공 줄 - 하단 61자(경계) → 앞 60자(끝 글자만 잘림)' (Format-AbyssClearRetouchDiag @diagArgs) `
  ("[진단] 클리어 화면 재터치 보상 화면 확인 - 터치 전송 2 (문구 안 읽힘 0 · 첫 전송 문구 읽힘) · 첫 전송까지 1.0초 · 첫 전송 뒤 보상 화면까지 5.7초 / 마지막 클리어 화면 하단 '" + ($LONG_UNIT * 6) + "'")
$diagArgs.BottomText = (($LONG_UNIT * 5) + '가나다라마바사아자끝')
Check-Equal '§1 F2c 성공 줄 - 하단 60자(경계) → 그대로' (Format-AbyssClearRetouchDiag @diagArgs) `
  ("[진단] 클리어 화면 재터치 보상 화면 확인 - 터치 전송 2 (문구 안 읽힘 0 · 첫 전송 문구 읽힘) · 첫 전송까지 1.0초 · 첫 전송 뒤 보상 화면까지 5.7초 / 마지막 클리어 화면 하단 '" + ($LONG_UNIT * 5) + "가나다라마바사아자끝'")
$diagArgs.Sends = 3; $diagArgs.BlindSends = 1; $diagArgs.FirstSendReadable = $false; $diagArgs.BottomText = $BOTTOM_PROMPT
Check-Equal '§1 F2d 성공 줄 - 첫 전송만 맹목 · 뒤 전송은 문구(전송 3 · 문구 안 읽힘 1) → 첫 전송 문구 칸은 넘겨받은 값 그대로 안 읽힘(전송 수와 맹목 수로 지어내지 않음)' (Format-AbyssClearRetouchDiag @diagArgs) `
  "[진단] 클리어 화면 재터치 보상 화면 확인 - 터치 전송 3 (문구 안 읽힘 1 · 첫 전송 문구 안 읽힘) · 첫 전송까지 1.0초 · 첫 전송 뒤 보상 화면까지 5.7초 / 마지막 클리어 화면 하단 '화면을터치해주세요'"
$BOTTOM_BRACE = '人에E}1되{0}가7)}운{'   # 깨진 판독에는 중괄호가 섞입니다(워커 주석의 실측 조각 '人에E}1되' · '가7)}운' 을 이은 합성) - 서식 연산자에 넣으면 예외
$diagArgs.BottomText = $BOTTOM_BRACE
Check-Equal '§1 F2e 성공 줄 - 하단 판독문에 중괄호가 섞여도 그대로 적음(시각만 따로 서식을 입힘)' (Format-AbyssClearRetouchDiag @diagArgs) `
  ("[진단] 클리어 화면 재터치 보상 화면 확인 - 터치 전송 3 (문구 안 읽힘 1 · 첫 전송 문구 안 읽힘) · 첫 전송까지 1.0초 · 첫 전송 뒤 보상 화면까지 5.7초 / 마지막 클리어 화면 하단 '" + $BOTTOM_BRACE + "'")
$timeoutArgs = @{ Outcome = 'timeout'; KindCounts = @{ reward = 0; hud = 1; panel = 2; stopword = 3; prompt = 4; none = 5 }; HeavyTurns = 6; Sends = 7; BlindSends = 8; FirstSendReadable = $false
  FirstSendSeconds = 1.24; RewardSeconds = -1; ClickYields = 9; CursorMissesBefore = 10; CursorMissesAfter = 11; YieldTurns = 12; SweepTurns = 13; RecoveredTurns = 14; ReadFailTurns = 15; BottomText = ($LONG_UNIT * 7) }
Check-Equal '§1 F3 시간 초과 집계 줄 - 여섯 칸 차례 · 유효 회전 = 칸의 합 · 정지 신호 확인 · 전송 · 첫 전송까지 · 클릭 · 커서 · 판독 없는 회전 · 하단 70자 → 앞 60자' (Format-AbyssClearRetouchDiag @timeoutArgs) `
  ("[진단] 클리어 화면 재터치 시간 초과 집계 - 유효 회전 15 (보상 0 · HUD 1 · 패널 2 · 정지 낱말 3 · 문구 읽힘 4 · 문구 안 읽힘 5) · 정지 신호 확인 6 · 터치 전송 7 (문구 안 읽힘 8) · 첫 전송까지 1.2초 · 클릭 조작 생략 9 · 커서 미확인 전송 전 10 · 전송 뒤 11 / 판독 없는 회전: 양보 12 · 스윕 13 · 탐침 복구 14 · 판독 실패 15 / 마지막 하단 '" + ($LONG_UNIT * 6) + "'")
$timeoutArgs.FirstSendSeconds = -1; $timeoutArgs.Sends = 0; $timeoutArgs.BlindSends = 0; $timeoutArgs.BottomText = $BOTTOM_POWER
Check-True "§1 F4 시간 초과 집계 줄 - 첫 전송 시각 없음(-1) → '첫 전송까지 없음'" ((Format-AbyssClearRetouchDiag @timeoutArgs).Contains(' · 터치 전송 0 (문구 안 읽힘 0) · 첫 전송까지 없음 · 클릭 조작 생략 9 · ')) (Format-AbyssClearRetouchDiag @timeoutArgs)
$timeoutArgs.BottomText = $BOTTOM_BRACE
Check-True '§1 F4b 시간 초과 집계 줄 - 하단 판독문에 중괄호가 섞여도 그대로 적음' ((Format-AbyssClearRetouchDiag @timeoutArgs).EndsWith(" / 마지막 하단 '" + $BOTTOM_BRACE + "'")) (Format-AbyssClearRetouchDiag @timeoutArgs)
$emptyArgs = @{ Outcome = 'timeout'; KindCounts = @{}; HeavyTurns = 0; Sends = 0; BlindSends = 0; FirstSendReadable = $false; FirstSendSeconds = -1; RewardSeconds = -1
  ClickYields = 0; CursorMissesBefore = 0; CursorMissesAfter = 0; YieldTurns = 0; SweepTurns = 0; RecoveredTurns = 0; ReadFailTurns = 0; BottomText = '' }
Check-Equal '§1 F5 시간 초과 집계 줄 - 분류가 비어도 여섯 칸을 0 으로 적음 · 유효 회전 0' (Format-AbyssClearRetouchDiag @emptyArgs) `
  "[진단] 클리어 화면 재터치 시간 초과 집계 - 유효 회전 0 (보상 0 · HUD 0 · 패널 0 · 정지 낱말 0 · 문구 읽힘 0 · 문구 안 읽힘 0) · 정지 신호 확인 0 · 터치 전송 0 (문구 안 읽힘 0) · 첫 전송까지 없음 · 클릭 조작 생략 0 · 커서 미확인 전송 전 0 · 전송 뒤 0 / 판독 없는 회전: 양보 0 · 스윕 0 · 탐침 복구 0 · 판독 실패 0 / 마지막 하단 ''"

# M 행 - 시간 초과 throw 문구 (설계 4.4 갈래 규칙). 기대 글자는 직접 짭니다
$TIMEOUT_HEAD = '클리어 화면 터치(나가기 버튼 표시) 대기 시간이 초과됐습니다 - '
function Get-TimeoutWantA { param([int]$Sends) return ($TIMEOUT_HEAD + "클리어 화면을 ${Sends}회 눌렀지만 보상 화면(3버튼)이 나오지 않았습니다 (게임 응답 없음일 수 있습니다)") }
function Get-TimeoutWantB { param([string]$Blocker, [int]$Sends) return ($TIMEOUT_HEAD + "보상 화면(3버튼)이 나오지 않은 채 클리어 화면 터치가 막혔습니다 (막은 것: $Blocker · 전송 ${Sends}회)") }
Check-Equal "§1 M1 (a) 전송 3 · 막은 신호 없음('')" (Format-AbyssClearRetouchTimeoutMessage -Sends 3 -StopReason '' -HudStopped $false) (Get-TimeoutWantA -Sends 3)
$blockerNames = [ordered]@{ hud = 'HUD(필드·던전 안 화면)'; panel = '재매칭·준비 패널'; popup = '팝업(스윕이 처리)'; exit = "하단 '나가기'"; guide = '보상 안내문'; cancel = "하단 '취소'(팝업)"
  cursor = '커서 미확인'; '' = '판독 실패·사용자 조작으로 누를 수 있는 회전 없음' }
$blockerRowNumber = 2
foreach ($blockerKey in $blockerNames.Keys) {
  Check-Equal ("§1 M{0} (b) 전송 0 · 막은 신호 '{1}' → 이름 '{2}'" -f $blockerRowNumber, $blockerKey, $blockerNames[$blockerKey]) (Format-AbyssClearRetouchTimeoutMessage -Sends 0 -StopReason $blockerKey -HudStopped $false) (Get-TimeoutWantB -Blocker $blockerNames[$blockerKey] -Sends 0)
  $blockerRowNumber++
}
Check-Equal "§1 M10 HUD 정지가 이름을 정함 - HUD 정지 참 ∧ 막은 신호 'panel' → 이름 HUD" (Format-AbyssClearRetouchTimeoutMessage -Sends 1 -StopReason 'panel' -HudStopped $true) (Get-TimeoutWantB -Blocker 'HUD(필드·던전 안 화면)' -Sends 1)
Check-Equal "§1 M11 전송 1 ∧ 마지막 전송 뒤 패널이 막음 → (b) '재매칭·준비 패널' · 전송 1회" (Format-AbyssClearRetouchTimeoutMessage -Sends 1 -StopReason 'panel' -HudStopped $false) (Get-TimeoutWantB -Blocker '재매칭·준비 패널' -Sends 1)
Check-Equal "§1 M12 전송 2 ∧ 마지막 전송 뒤 커서 미확인 → (a) (커서 미확인은 화면 신호가 아님)" (Format-AbyssClearRetouchTimeoutMessage -Sends 2 -StopReason 'cursor' -HudStopped $false) (Get-TimeoutWantA -Sends 2)
Check-Equal "§1 M13 전송 1 ∧ 막은 신호 없음('') → (a) '1회 눌렀지만' (경계 - (a) 는 전송 1 부터)" (Format-AbyssClearRetouchTimeoutMessage -Sends 1 -StopReason '' -HudStopped $false) (Get-TimeoutWantA -Sends 1)
Check-Equal "§1 M15 HUD 정지 참 ∧ 전송 1 ∧ 막은 신호 '' → (b) 이름 HUD (HUD 정지는 막은 신호 글자와 무관하게 (b))" (Format-AbyssClearRetouchTimeoutMessage -Sends 1 -StopReason '' -HudStopped $true) (Get-TimeoutWantB -Blocker 'HUD(필드·던전 안 화면)' -Sends 1)
# M14 전송이 있어도 마지막 전송 뒤 화면 신호가 막았으면 (b) - (a) 로 받는 막은 신호는 '' · 'cursor' 둘뿐입니다 (M2~M9 는 전송 0 이라 전송 조건에서 이미 (b) 로 가, 신호 낱말의 갈래를 못 봄)
foreach ($screenSignal in @('popup', 'exit', 'guide', 'cancel')) {
  Check-Equal ("§1 M14 전송 2 ∧ 마지막 전송 뒤 화면 신호 '{0}' → (b) 이름 '{1}' · 전송 2회" -f $screenSignal, $blockerNames[$screenSignal]) `
    (Format-AbyssClearRetouchTimeoutMessage -Sends 2 -StopReason $screenSignal -HudStopped $false) (Get-TimeoutWantB -Blocker $blockerNames[$screenSignal] -Sends 2)
}

# ── 하니스 공통 (§2 · §3) - 새 루프와 그 의존 함수 원문 · 판정 감시 · 가상 시각 · 사건 기록 · 클릭 · 조작 · 동결 모의 ──
# 시각은 가상 시각입니다: Start-Sleep · 양보 · 스윕 참 · (비용 손잡이를 켠 행의) 무거운 판독만 시각을 전진시키고, 전진 함수가 상한을 검사해 마감을 못 보는 변이가
#   멈춤이 아니라 '__VIRTUAL_LIMIT__' 예외(그 행 FAIL)로 드러나게 합니다(판독 호출 상한도 같음). 회전 머리는 조작 게이트(Test-UserRecentlyActive - 사건 'turn')나
#   동결 블록의 안전 확인(Test-SafeStopDuringCaptureFail - 사건 'freeze')이라 사건 기록을 회전 단위로 나눌 수 있습니다
if (-not $functionAsts.ContainsKey('Invoke-AbyssClearRetouch')) { 'FAIL 준비: 워커에 클리어 화면 재터치 루프(Invoke-AbyssClearRetouch)가 없습니다'; exit 1 }
foreach ($name in @('Invoke-AbyssClearRetouch', 'New-AbyssMemberClock', 'Set-AbyssMemberClock', 'Update-AbyssMemberClockFreeze',
    'Test-AbyssMemberClockExpired', 'Get-FreezeAdjustedDeadline', 'Get-YieldAdjustedDeadline', 'Get-CaptureFailTotalMs', 'Invoke-ClickUntil', 'Test-ExitButton', 'Test-DungeonClearPrompt')) {
  Invoke-Expression (Get-WorkerFunctionText $name)
}
# 판정 감시 - 원문을 다른 이름으로 정의하고, 같은 이름 · 같은 매개변수(원문 param 블록 그대로)의 감시가 그것을 불러 결과를 그대로 돌려주며 'step' 사건을 남깁니다
#   (무거운 회전 판정 수 · HUD 정지 뒤 판정 수도 셉니다 - §2 의 그림 차례 조건)
Invoke-Expression ((Get-WorkerFunctionText 'Resolve-AbyssClearRetouchStep') -replace '^function Resolve-AbyssClearRetouchStep\b', 'function Invoke-RealResolveAbyssClearRetouchStep')
Invoke-Expression ("function Resolve-AbyssClearRetouchStep {`r`n" + $functionAsts['Resolve-AbyssClearRetouchStep'].Body.ParamBlock.Extent.Text + "`r`n" +
  '  $stepResult = Invoke-RealResolveAbyssClearRetouchStep @PSBoundParameters' + "`r`n" +
  '  if ($HeavyTurn) { $script:heavyStepCount++ }' + "`r`n" + '  if ($HudStopped) { $script:hudStoppedStepCount++ }' + "`r`n" +
  '  Add-RetouchEvent -Kind ''step'' -Detail (''{0}/{1}'' -f $stepResult.Action, $stepResult.Reason)' + "`r`n" + '  return $stepResult' + "`r`n}")
# 스윕 회전 분류 감시 - 같은 꼴(원문을 다른 이름으로 · 같은 매개변수의 감시가 결과를 그대로 돌려줌)로 'sweepturn' 사건(분류/들어온 연속 수)을 남깁니다. 들어온 연속 수는
#   루프의 $sweepStreak 을 사건으로 볼 수 있는 유일한 자리입니다 - counted 와 starved 는 마감 판정 말고는 같은 사건을 내, 연속 수를 안 보면 되돌림 · 초기화 변이가 안 보입니다
if (-not $functionAsts.ContainsKey('Resolve-AbyssMemberSweepTurn')) { 'FAIL 준비: 워커에 스윕 회전 분류 함수(Resolve-AbyssMemberSweepTurn)가 없습니다'; exit 1 }
Invoke-Expression ((Get-WorkerFunctionText 'Resolve-AbyssMemberSweepTurn') -replace '^function Resolve-AbyssMemberSweepTurn\b', 'function Invoke-RealResolveAbyssMemberSweepTurn')
Invoke-Expression ("function Resolve-AbyssMemberSweepTurn {`r`n" + $functionAsts['Resolve-AbyssMemberSweepTurn'].Body.ParamBlock.Extent.Text + "`r`n" +
  '  $sweepTurnResult = Invoke-RealResolveAbyssMemberSweepTurn @PSBoundParameters' + "`r`n" +
  '  Add-RetouchEvent -Kind ''sweepturn'' -Detail (''{0}/{1}'' -f $sweepTurnResult.Action, $Streak)' + "`r`n" + '  return $sweepTurnResult' + "`r`n}")

$VIRTUAL_BASE = [datetime]'2026-11-18T05:26:48'
$VIRTUAL_TIME_LIMIT = 300        # 가상 초 상한 - 가장 긴 행 = 조정 마감 35초 + 동결 · 양보 십수 초
$READ_CALL_LIMIT = 2000          # 판독 · 스윕 · 탐침 호출 상한 (행마다 - 정상 행 최대 약 300) - 시간이 흐르지 않는 회전이 이어지는 변이 대비 (보조)
$SAME_TIME_TURN_LIMIT = 50       # 가상 시각이 그대로인 채 이어지는 회전 머리 상한 - 정상은 heavy-next 의 2회뿐. 시간이 흐르지 않는 회전 변이를 곧바로 FAIL 로
$SWEEP_STUB_MS = 1000            # 스윕이 참일 때 쓰는 시간(실제 스윕의 클릭 뒤 1초)
$TIME_EPSILON = 0.001
$TOUCH_LIMIT = $timeoutExit + 15 # 루프 마감 (소스 상수에서 - 옛 헬퍼와 같은 예산)
$CLEAR_CONTEXT = '클리어 화면 터치(나가기 버튼 표시)'
$DIAG_SUCCESS_HEAD = '[진단] 클리어 화면 재터치 보상 화면 확인 - '
$DIAG_HUD_HEAD = '[진단] 클리어 화면 재터치 멈춤 - '
$DIAG_TIMEOUT_HEAD = '[진단] 클리어 화면 재터치 시간 초과 집계 - '
$TOUCH_LINE = '[어비스] 클리어 화면 터치'
$FAIL_EVENT_KINDS = @('hud-fail', 'panel-fail', 'read-fail', 'sweep-fail')
$script:vnow = $VIRTUAL_BASE
$script:rowStart = $VIRTUAL_BASE
$script:events = New-Object System.Collections.Generic.List[object]
function Get-Date { return $script:vnow }
function Get-RowSeconds { return (($script:vnow - $script:rowStart).Ticks / 10000000.0) }
function Add-RetouchEvent {
  param([string]$Kind, [string]$Detail = '')
  $script:events.Add([pscustomobject]@{ I = $script:events.Count; T = (Get-RowSeconds); K = $Kind; D = $Detail })
}
function Step-RetouchClock {
  # 가상 시각 전진 - 상한을 넘으면 예외
  param([double]$Milliseconds)
  if ($Milliseconds -le 0) { return }
  $script:vnow = $script:vnow.AddTicks([long][Math]::Round($Milliseconds * 10000))
  if ((Get-RowSeconds) -gt $VIRTUAL_TIME_LIMIT) { throw ('__VIRTUAL_LIMIT__ 가상 시간 상한 {0}초를 넘었습니다' -f $VIRTUAL_TIME_LIMIT) }
}
function Start-Sleep {
  param([int]$Seconds = 0, [int]$Milliseconds = 0)
  Add-RetouchEvent -Kind 'sleep' -Detail ([string]($Seconds * 1000 + $Milliseconds))
  Step-RetouchClock -Milliseconds ($Seconds * 1000 + $Milliseconds)
}
function Register-StubFail {
  # 캡처 실패 등록 - 워커 Register-CaptureFailure 의 상태 계약만(구간 시작 시각 · 일련번호 +1 · 플래그 · 원인)
  param([string]$Cause = 'minimized')
  if (-not $script:screenCaptureFailing) { $script:captureFailingSince = $script:vnow }
  $script:screenCaptureFailing = $true
  $script:captureFailSerial++; $script:captureLossSerial++
  $script:captureFailCause = $Cause
}
function Register-StubSuccess {
  # 캡처 성공 등록 - 워커 Register-CaptureSuccess 의 상태 계약만(끝난 실패 구간을 누적에 더하고 플래그를 풂)
  if ($script:screenCaptureFailing -and ($null -ne $script:captureFailingSince)) {
    $script:captureFailTotalMs = [double]$script:captureFailTotalMs + ($script:vnow - [datetime]$script:captureFailingSince).TotalMilliseconds
  }
  $script:screenCaptureFailing = $false
  $script:captureFailingSince = $null
  $script:captureFailCause = $null
}
function Find-StubFailWindow {
  param([string]$Name, [double]$Time)
  foreach ($failWindow in $script:failWindows) {
    $windowNames = @($failWindow.Names)
    if (($Time -ge [double]$failWindow.From) -and ($Time -lt [double]$failWindow.Until) -and (($windowNames.Count -eq 0) -or ($windowNames -contains $Name))) { return $failWindow }
  }
  return $null
}
function Test-StubCaptureFails {
  # 이 캡처(판독 · 스윕 · 탐침)가 실패하는지. 실패 창 안이거나(이름별) 'N번째 하단 판독마다 실패' 면 실패 등록(창이 정하면 원인 · 등록 생략 · throw 문구) 뒤 참,
  # 아니면 성공 등록 뒤 거짓 - 같은 회전의 뒤 판독이 성공하면 플래그만 풀리고 일련번호는 남아 ⑦ 이 복구 회전으로 봐야 합니다
  param([string]$Name)
  $script:readCalls++
  if ($script:readCalls -gt $READ_CALL_LIMIT) { throw ('__VIRTUAL_LIMIT__ 판독 호출 상한 {0}회를 넘었습니다' -f $READ_CALL_LIMIT) }
  $failWindow = Find-StubFailWindow -Name $Name -Time (Get-RowSeconds)
  $everyFail = $false
  if (($Name -eq 'read') -and ($script:failEveryReads -gt 0)) { $script:bottomReadCount++; $everyFail = (($script:bottomReadCount % $script:failEveryReads) -eq 0) }
  if (($null -ne $failWindow) -or $everyFail) {
    $failCause = $(if (($null -ne $failWindow) -and $failWindow.Cause) { [string]$failWindow.Cause } else { 'minimized' })
    if (-not (($null -ne $failWindow) -and $failWindow.NoRegister)) { Register-StubFail -Cause $failCause }
    Add-RetouchEvent -Kind ($Name + '-fail')
    if (($null -ne $failWindow) -and $failWindow.Throw) { throw ([string]$failWindow.Throw) }
    return $true
  }
  Register-StubSuccess
  return $false
}
function Assert-NoMockArgs {
  # 모의가 선언하지 않은 인자를 받으면 예외(그 행 FAIL). 모의가 인자를 삼키면 루프가 실제 함수에 틀린 인자를 넘기는 변이가 가려집니다(예: 조작 검사에 유휴 기준 0ms 를 넘겨
  #   양보 게이트를 꺼도 모든 행의 사건이 같음 - 제안 변이 검토 2차 11-21). 루프가 부르는 모의는 모두 첫 문장으로 이것을 부릅니다
  param([string]$Name, $Rest)
  if (@($Rest).Count -gt 0) { throw ('__MOCK_ARGS__ {0} 에 선언하지 않은 인자: {1}' -f $Name, (@($Rest) -join ' ')) }
}
function Assert-MockGame {
  # -Game 을 받는 모의가 그 인자를 실제로 받았는지 · 값이 이 행의 게임 객체인지 봅니다(§3 은 $null · §2 는 가짜 프로세스 - 행 실행 함수가 $script:expectedGame 에 둠).
  #   '더 받은' 인자는 Assert-NoMockArgs 가 보지만 '빠진' 인자 · 엉뚱한 값(-Game $Context 등)은 못 봅니다 - 실제 함수는 그 값으로 창을 찾으므로 빠지면 곧바로 예외입니다
  param([string]$Name, $Bound)
  if (-not $Bound.ContainsKey('Game')) { throw ('__MOCK_ARGS__ {0} 에 -Game 이 빠짐' -f $Name) }
  if (-not [object]::ReferenceEquals($Bound['Game'], $script:expectedGame)) { throw ('__MOCK_ARGS__ {0} 의 -Game 이 이 행의 게임 객체가 아님' -f $Name) }
}
function Invoke-PurchasePopupSweep {
  # 팝업 스윕 - 계획의 다음 칸: '' = 거짓 / 'sent'(·'sent:화면키' = 그 뒤 화면이 바뀜) = 닫기 전송(참) / 'cursor' = 커서 미확인(참) / 'user-active' = 조작 생략(참) /
  # 'fail' = 스윕 도중 캡처 실패가 이어짐(참 - 동결) / 'fail-late' = 같은 꼴인데 1초 뒤에 실패가 시작됨(스윕이 판독을 몇 번 한 뒤 - 마감을 넘기는 회전을 만들 때) /
  # 'recover' = 스윕 도중 실패했다가 복구(참 - 복구 회전). 사건은 비용을 더하기 전에 남깁니다
  param($Game)
  Assert-NoMockArgs 'Invoke-PurchasePopupSweep' $args; Assert-MockGame 'Invoke-PurchasePopupSweep' $PSBoundParameters
  $planItem = ''
  if ($script:sweepPlan.Count -gt 0) { $planItem = [string]$script:sweepPlan[0]; $script:sweepPlan.RemoveAt(0) }
  Add-RetouchEvent -Kind 'sweep' -Detail $planItem
  if ($planItem -eq '') {
    if (Test-StubCaptureFails -Name 'sweep') { return $false }
    if ($script:heavyCost) { Step-RetouchClock -Milliseconds 700 }
    return $false
  }
  if ($planItem -eq 'fail') { Register-StubFail; $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''; return $true }
  if ($planItem -eq 'fail-late') { Step-RetouchClock -Milliseconds $SWEEP_STUB_MS; Register-StubFail; $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''; return $true }
  if ($planItem -eq 'recover') { Register-StubFail; Register-StubSuccess; $script:lastClickPerformed = $true; $script:lastClickSkipReason = ''; return $true }
  $script:lastClickPerformed = $planItem.StartsWith('sent')
  $script:lastClickSkipReason = $(if ($planItem -eq 'user-active') { 'user-active' } elseif ($planItem -eq 'cursor') { 'cursor-not-ready' } else { '' })
  Step-RetouchClock -Milliseconds $SWEEP_STUB_MS
  if ($planItem.StartsWith('sent:')) {
    # 지금부터 그 화면 - 지금 이전 항목 뒤 · 지금 이후 항목 앞에 끼웁니다(같은 시각이면 끼운 항목이 이김 - Get-StubScreen 은 시각이 지난 마지막 항목을 씀)
    $insertAt = Get-RowSeconds
    $script:timeline = @(@($script:timeline | Where-Object { $_.T -le $insertAt }) + @([pscustomobject]@{ T = $insertAt; S = $planItem.Substring(5) }) + @($script:timeline | Where-Object { $_.T -gt $insertAt }))
  }
  return $true
}
function Test-UserRecentlyActive {
  Assert-NoMockArgs 'Test-UserRecentlyActive' $args
  # 조작 게이트 = 회전 머리 (사건 'turn') - 조작 창 [시작, 끝) 안이면 참. 가상 시각이 흐르지 않는 회전 머리가 상한을 넘으면 예외(그 행 FAIL)
  $nowSeconds = Get-RowSeconds
  if ($nowSeconds -eq $script:lastTurnHeadSeconds) { $script:sameTimeTurns++ } else { $script:sameTimeTurns = 0; $script:lastTurnHeadSeconds = $nowSeconds }
  if ($script:sameTimeTurns -gt $SAME_TIME_TURN_LIMIT) { throw ('__VIRTUAL_LIMIT__ 가상 시각이 흐르지 않는 회전 머리 {0}회' -f $script:sameTimeTurns) }
  $isActive = $false
  foreach ($activeWindow in $script:activeWindows) { if (($nowSeconds -ge [double]$activeWindow.From) -and ($nowSeconds -lt [double]$activeWindow.Until)) { $isActive = $true } }
  Add-RetouchEvent -Kind 'turn' -Detail $(if ($isActive) { 'active' } else { '' })
  return $isActive
}
function Wait-UserYieldEnd {
  # 양보 - 조작 창 안이면 창 끝까지, 아니면(클릭 조작 생략) 행의 ClickYieldSeconds 만큼 가상 시각과 양보 누적을 늘림(워커 Wait-UserYieldEnd 의 누적 계약)
  param($Game, $Context)
  Assert-NoMockArgs 'Wait-UserYieldEnd' $args; Assert-MockGame 'Wait-UserYieldEnd' $PSBoundParameters
  $nowSeconds = Get-RowSeconds
  $yieldMs = $script:clickYieldSeconds * 1000
  foreach ($activeWindow in $script:activeWindows) { if (($nowSeconds -ge [double]$activeWindow.From) -and ($nowSeconds -lt [double]$activeWindow.Until)) { $yieldMs = ([double]$activeWindow.Until - $nowSeconds) * 1000 } }
  if ($script:screenCaptureFailing) { Add-RetouchEvent -Kind 'yield-while-failing' }   # 공통 불변식 ⑦ - 캡처 실패 중에는 양보가 아니라 동결(양보 사건 앞에 남겨 '양보가 마지막 사건' 을 깨지 않음)
  Add-RetouchEvent -Kind 'yield' -Detail ([string]$Context)
  Step-RetouchClock -Milliseconds $yieldMs
  $script:userYieldTotalMs = [double]$script:userYieldTotalMs + $yieldMs; $script:userTouchTotalMs = [double]$script:userTouchTotalMs + $yieldMs
}
function Test-SafeStopDuringCaptureFail { Assert-NoMockArgs 'Test-SafeStopDuringCaptureFail' $args; Add-RetouchEvent -Kind 'freeze' }
function Test-CaptureRecovered {
  # 복구 탐침 - 'probe' 이름의 실패 창 밖이면 성공 등록
  param($Game)
  Assert-NoMockArgs 'Test-CaptureRecovered' $args; Assert-MockGame 'Test-CaptureRecovered' $PSBoundParameters
  $probeFailed = Test-StubCaptureFails -Name 'probe'
  Add-RetouchEvent -Kind 'probe' -Detail $(if ($probeFailed) { 'fail' } else { 'ok' })
  return (-not $script:screenCaptureFailing)
}
function Focus-Game {
  # 전면화 - 클릭 비용 손잡이를 켠 행은 0.5초를 쓴 뒤 사건을 남깁니다(실제 약 0.51초 - 80 + 80 + 350ms)
  param($Game)
  Assert-NoMockArgs 'Focus-Game' $args; Assert-MockGame 'Focus-Game' $PSBoundParameters
  if ($script:clickCost) { Step-RetouchClock -Milliseconds 500 }
  Add-RetouchEvent -Kind 'focus'
}
function Click-GamePoint {
  # 클릭 - 계획의 다음 칸(없으면 'sent'): 'sent' = 전송 / 'user-active' = 조작 생략 / 'cursor' = 커서 미확인. 화면은 바꾸지 않습니다
  param($Game, $ReferenceX, $ReferenceY)
  Assert-NoMockArgs 'Click-GamePoint' $args; Assert-MockGame 'Click-GamePoint' $PSBoundParameters
  $clickItem = 'sent'
  if ($script:clickPlan.Count -gt 0) { $clickItem = [string]$script:clickPlan[0]; $script:clickPlan.RemoveAt(0) }
  $script:lastClickPerformed = ($clickItem -eq 'sent')
  $script:lastClickSkipReason = $(if ($clickItem -eq 'user-active') { 'user-active' } elseif ($clickItem -eq 'cursor') { 'cursor-not-ready' } else { '' })
  $script:clickPoints.Add(('{0},{1}' -f $ReferenceX, $ReferenceY))
  if ($clickItem -eq 'sent') { $script:sentCount++ }   # §2 그림 차례 조건(Sends)이 사건 목록을 훑지 않게
  if ($script:clickCost) { Step-RetouchClock -Milliseconds 400 }   # 클릭 비용 손잡이 - 실제 약 0.43초(80 + 250 + 100ms). 사건 시각 = 클릭이 끝난 시각(루프가 기준점으로 적는 시각)
  Add-RetouchEvent -Kind 'click' -Detail $clickItem
}
function Write-RunLog { param([string]$Message) $script:logs.Add($Message); Add-RetouchEvent -Kind 'log' -Detail $Message }
function Reset-RetouchRow {
  # 행 시작 상태 - 가상 시각 · 사건 · 계획 · 캡처 상태 · 누적 · 묵은 클릭 메타. 묵은 메타는 결과에 닿지 않습니다 - 루프가 메타를 읽는 두 자리(스윕 참 뒤 분류 ·
  #   클릭 뒤 3갈래) 앞에서 모의가 늘 새로 씁니다. 서두 · 클릭 직전 비움(규칙 4)은 §4 W5 의 정적 단언(개수 2 와 두 자리)이 지킵니다
  param([object[]]$ClickPlan, [object[]]$SweepPlan, [object[]]$ActiveWindows, [object[]]$FailWindows, [int]$FailEveryReads, [double]$ClickYieldSeconds, [bool]$HeavyCost)
  $script:vnow = $VIRTUAL_BASE
  $script:rowStart = $VIRTUAL_BASE
  $script:events = New-Object System.Collections.Generic.List[object]
  $script:logs = New-Object System.Collections.Generic.List[string]
  $script:clickPoints = New-Object System.Collections.Generic.List[string]
  $script:clickPlan = New-Object System.Collections.Generic.List[string]
  foreach ($planItem in $ClickPlan) { $script:clickPlan.Add([string]$planItem) }
  $script:sweepPlan = New-Object System.Collections.Generic.List[string]
  foreach ($planItem in $SweepPlan) { $script:sweepPlan.Add([string]$planItem) }
  $script:activeWindows = @(for ($pairIndex = 0; $pairIndex -lt $ActiveWindows.Count; $pairIndex += 2) { [pscustomobject]@{ From = [double]$ActiveWindows[$pairIndex]; Until = [double]$ActiveWindows[$pairIndex + 1] } })
  $script:failWindows = @($FailWindows)
  $script:failEveryReads = $FailEveryReads
  $script:bottomReadCount = 0
  $script:clickYieldSeconds = $ClickYieldSeconds
  $script:heavyCost = $HeavyCost
  $script:readCalls = 0
  $script:sameTimeTurns = 0
  $script:lastTurnHeadSeconds = -1
  $script:sentCount = 0
  $script:heavyStepCount = 0
  $script:hudStoppedStepCount = 0
  $script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:captureFailCause = $null; $script:captureFailingSince = $null
  $script:captureFailTotalMs = [double]0; $script:userYieldTotalMs = [double]0; $script:userTouchTotalMs = [double]0
  $script:priorFailMs = [double]0; $script:priorYieldMs = [double]0   # 이 루프에 들어오기 전에 쌓여 있던 누적(행이 따로 줄 때만 0 이 아님 - 행 결과의 실패 · 양보 초는 이 값을 뺀 차분)
  $script:expectedGame = $null   # 모의가 받아야 할 -Game 값(§2 의 행 실행 함수는 가짜 프로세스로 바꿈)
  $script:clickCost = $false     # 전면화 · 클릭 모의가 시간을 쓰는지(T69 만 켬 - 다른 행의 시각표는 클릭 비용 0 기준)
  $script:lastClickPerformed = $true; $script:lastClickSkipReason = 'user-active'
}
function New-RetouchRowResult {
  param([string]$Result, [string]$Message)
  return [pscustomobject]@{ Result = $Result; Message = $Message; Seconds = (Get-RowSeconds); Events = $script:events.ToArray(); Logs = $script:logs.ToArray()
    Points = ($script:clickPoints -join ' '); FailSeconds = (([double]$script:captureFailTotalMs - [double]$script:priorFailMs) / 1000.0)
    YieldSeconds = (([double]$script:userYieldTotalMs - [double]$script:priorYieldMs) / 1000.0); FailingAtEnd = [bool]$script:screenCaptureFailing }
}
# 스코프 오염 - 루프와 서식 함수의 지역 상태와 같은 이름의 변수를 '루프를 부르는 쪽' 스코프에 엉뚱한 값으로 둡니다(행 실행 함수가 부르기 직전에 점소싱). PowerShell 은 함수 안에서
#   대입 전의 변수를 부르는 쪽 스코프에서 읽고, 워커 본류는 이 루프를 스크립트 스코프에서 부릅니다 - 루프가 상태를 스스로 초기화하지 않으면 이 값이 새어 들어가 행이 FAIL 합니다
#   (기계적 변이 훑기 11-21: 초기화 줄 삭제 14개가 살아남았던 자리). 매개변수 이름(Game · StartScreen · Context)은 두지 않습니다 - 행 실행 함수도 그 이름의 변수를 두지 않아야
#   매개변수 선언이 빠진 변이가 부르는 쪽 값으로 가려지지 않습니다(행 실행 함수의 스위치는 별칭 -StartScreen · 변수 $AtStartS). 새는 것은 '읽기' 와 ++ · 'x = x + 1' 꼴입니다 -
#   PS 5.1 의 += 는 부르는 쪽 값을 읽지 않고 빈 값에서 시작하므로(11-21 실측), += 로만 쌓는 변수(서식 함수의 합계)는 여기 두어도 드러나지 않아 뺐습니다
$RETOUCH_SCOPE_POISON = {
  $touchClock = $null; $entryAt = [datetime]'2000-01-01'; $sends = 7; $blindSends = 7; $firstSendAt = $VIRTUAL_BASE.AddSeconds(7); $firstSendReadable = $true
  $lastSendAt = $VIRTUAL_BASE; $heavyNext = $true; $firstTouchLight = $false; $lastHoldAt = $VIRTUAL_BASE; $hudStopped = $true; $stopReason = 'panel'
  $cursorMissesBefore = 7; $cursorMissesAfter = 7; $sweepStreak = ($memberSweepStreakLimit - 1); $probeRecovered = $true; $touchResult = 'reward'
  $diagKindCounts = @{ reward = 7; hud = 7; panel = 7; stopword = 7; prompt = 7; none = 7 }
  $diagHeavyTurns = 7; $diagYieldTurns = 7; $diagSweepTurns = 7; $diagRecoveredTurns = 7; $diagReadFailTurns = 7; $diagClickYields = 7
  $lastBottomText = 'POISON'; $lastClearBottomText = 'POISON'
  $turnSerial = -7; $sweepStarved = $true; $turnRecovered = $true; $turnValid = $true; $turnHeavy = $true; $bottomNow = 'POISON'; $bottomKind = 'prompt'; $panelKind = 'matching'; $hudNow = $true
  $step = @{ Action = 'touch'; Reason = ''; Blind = $true }
}
# 행 공통 불변식 - 행 실행 함수가 행마다 검사해 모읍니다(§3 끝의 한 행이 단언). 설계의 회전 계약 가운데 '그 회전에서 더 하지 않는 것' 들이라 행마다 따로 적지 않고 한곳에서 봅니다:
#   ① 양보(② · 클릭 조작 생략)는 그 회전의 마지막 사건 - 양보 뒤 같은 회전에서 이어 읽거나 누르지 않음(규칙 4)
#   ② 스윕이 참을 낸 회전은 그 뒤 판독 · 판정 · 전면화 · 클릭 0 (설계 ④ - 참이면 그 회전은 판독 · 터치하지 않고 생략 사유로 가름)
#   ③ 동결 회전(머리 = 안전 확인)은 판정 · 전면화 · 클릭 · 판독 0 (규칙 15)
#   ④ 클릭마다 바로 앞 사건이 전면화
#   ⑤ 보상 확인 · 시간 초과로 끝난 행은 끝 시점에 캡처 실패 중이 아님 (규칙 15 ③ - 실패 중에는 부정 판정 · throw 를 확정하지 않음)
#   ⑥ 대기 길이는 400ms(회전 박자) · 2000ms(동결 · 복구 회전) 둘뿐 (설계 ⑫ - 시각 단언은 허용폭이 있어 1ms 어긋난 박자를 못 봄)
#   ⑦ 캡처 실패 중에는 양보하지 않음 (회전 순서 ① 동결이 ② 조작 양보보다 먼저 - 겹친 시간을 양보 · 캡처 실패 누적에 두 번 더하지 않고, 동결 회전마다 탐침)
#   ⑧ 탐침이 캡처를 되살린 다음 회전(양보 회전은 건너뜀)은 스윕 · 판독 · 판정 · 전면화 · 클릭 0 (규칙 15 ① - 회전 종류와 무관)
#   ⑨ 양보의 문맥은 늘 이 루프의 문맥 글자 (② 게이트 · 클릭 조작 생략 둘 다 - 안내 줄이 '자동화' 기본값으로 나가지 않음)
#   ⑩ 무거운 회전이 hold 로 끝났거나(사유 무관) 클릭이 커서 미확인이면 다음 스윕은 그 시각 + 보류 간격 뒤 (커서 대피 간격 - 설계 3.4 · 3.9)
#   ⑪ 판정이 있은 회전(유효 회전)의 대기는 400ms (2초는 동결 · 복구 회전만 - HUD 정지 뒤의 관측 회전도 400ms 박자)
#   ⑫ 모든 클릭의 좌표는 클리어 중앙 (커서 미확인 · 조작 생략 뒤에도 터치점은 옮기지 않음 - 다른 자리는 다른 화면의 버튼일 수 있음)
#   ⑬ 캡처 실패 사건(판독 · 스윕)이 든 회전에는 판정 · 전면화 · 클릭 0 (규칙 15 - 실패가 이어지든 같은 회전에 복구되든 그 회전의 판독으로 판정하지 않음)
$script:invariantProblems = New-Object System.Collections.Generic.List[string]
$script:invariantRowCount = 0
function Add-RowInvariantProblems {
  param($Row, [string]$Label)
  $script:invariantRowCount++
  $READ_KINDS = @('hud', 'panel', 'read', 'hud-fail', 'panel-fail', 'read-fail')
  foreach ($turnGroup in @(Get-RowTurnGroups $Row)) {
    $groupEvents = @($turnGroup.ToArray())
    $headText = ('{0:0.0}초 회전' -f [double]$groupEvents[0].T)
    $yieldEvents = @($groupEvents | Where-Object { $_.K -eq 'yield' })
    if (($yieldEvents.Count -gt 0) -and ($yieldEvents[0].I -ne $groupEvents[-1].I)) { $script:invariantProblems.Add("$Label · $headText - 양보 뒤 같은 회전에 사건이 이어짐") }
    $trueSweeps = @($groupEvents | Where-Object { ($_.K -eq 'sweep') -and ($_.D -ne '') })
    if ($trueSweeps.Count -gt 0) {
      $afterSweep = @($groupEvents | Where-Object { ($_.I -gt $trueSweeps[0].I) -and (($READ_KINDS + @('step', 'focus', 'click')) -contains $_.K) })
      if ($afterSweep.Count -gt 0) { $script:invariantProblems.Add("$Label · $headText - 스윕 참($($trueSweeps[0].D)) 뒤 같은 회전에 $((@($afterSweep) | ForEach-Object { $_.K }) -join ',')") }
    }
    if ($groupEvents[0].K -eq 'freeze') {
      $inFreeze = @($groupEvents | Where-Object { ($READ_KINDS + @('sweep', 'step', 'focus', 'click')) -contains $_.K })
      if ($inFreeze.Count -gt 0) { $script:invariantProblems.Add("$Label · $headText - 동결 회전에 $((@($inFreeze) | ForEach-Object { $_.K }) -join ',')") }
    }
  }
  foreach ($clickEvent in @($Row.Events | Where-Object { $_.K -eq 'click' })) {
    $previousEvent = @($Row.Events | Where-Object { $_.I -eq ($clickEvent.I - 1) })
    if (($previousEvent.Count -ne 1) -or ($previousEvent[0].K -ne 'focus')) { $script:invariantProblems.Add(('{0} · {1:0.0}초 클릭 바로 앞이 전면화가 아님' -f $Label, [double]$clickEvent.T)) }
  }
  foreach ($turnGroup in @(Get-RowTurnGroups $Row)) {
    $groupEvents = @($turnGroup.ToArray())
    if ((@($groupEvents | Where-Object { $FAIL_EVENT_KINDS -contains $_.K }).Count -gt 0) -and (@($groupEvents | Where-Object { @('step', 'focus', 'click') -contains $_.K }).Count -gt 0)) {
      $script:invariantProblems.Add(('{0} · {1:0.0}초 캡처 실패 사건이 든 회전에 판정 · 클릭' -f $Label, [double]$groupEvents[0].T))
    }
  }
  $otherPoints = @(([string]$Row.Points -split ' ') | Where-Object { $_ -and ($_ -ne $clearPointText) })
  if ($otherPoints.Count -gt 0) { $script:invariantProblems.Add(('{0} · 클리어 중앙({1})이 아닌 클릭 좌표 {2}' -f $Label, $clearPointText, (($otherPoints | Select-Object -First 3) -join ' '))) }
  $failingYields = @(Get-RowEvents $Row 'yield-while-failing')
  if ($failingYields.Count -gt 0) { $script:invariantProblems.Add(('{0} · {1:0.0}초 캡처 실패 중에 양보' -f $Label, [double]$failingYields[0].T)) }
  $awaitingRecoveredTurn = $false
  foreach ($turnGroup in @(Get-RowTurnGroups $Row)) {
    $groupEvents = @($turnGroup.ToArray())
    if ($awaitingRecoveredTurn -and ($groupEvents[0].K -eq 'turn') -and (@($groupEvents | Where-Object { $_.K -eq 'yield' }).Count -eq 0)) {
      $inRecovered = @($groupEvents | Where-Object { ($READ_KINDS + @('sweep', 'step', 'focus', 'click')) -contains $_.K })
      if ($inRecovered.Count -gt 0) { $script:invariantProblems.Add(('{0} · {1:0.0}초 탐침 복구 뒤 회전에 {2}' -f $Label, [double]$groupEvents[0].T, ((@($inRecovered) | ForEach-Object { $_.K }) -join ','))) }
      $awaitingRecoveredTurn = $false
    }
    if (@($groupEvents | Where-Object { ($_.K -eq 'probe') -and ($_.D -eq 'ok') }).Count -gt 0) { $awaitingRecoveredTurn = $true }
  }
  $otherContexts = @(Get-RowEvents $Row 'yield' | Where-Object { [string]$_.D -cne $CLEAR_CONTEXT })
  if ($otherContexts.Count -gt 0) { $script:invariantProblems.Add(("{0} · {1:0.0}초 양보 문맥 '{2}'" -f $Label, [double]$otherContexts[0].T, [string]$otherContexts[0].D)) }
  $holdPoints = New-Object System.Collections.Generic.List[object]
  foreach ($turnGroup in @(Get-RowTurnGroups $Row)) {
    $groupEvents = @($turnGroup.ToArray())
    if ((@($groupEvents | Where-Object { $_.K -eq 'step' }).Count -gt 0) -and (@($groupEvents | Where-Object { ($_.K -eq 'sleep') -and ([string]$_.D -eq '2000') }).Count -gt 0)) {
      $script:invariantProblems.Add(('{0} · {1:0.0}초 판정이 있은 회전의 대기가 2초' -f $Label, [double]$groupEvents[0].T))
    }
    if (@($groupEvents | Where-Object { $_.K -eq 'sweep' }).Count -gt 0) { foreach ($holdStep in @($groupEvents | Where-Object { ($_.K -eq 'step') -and ([string]$_.D).StartsWith('hold/') })) { $holdPoints.Add($holdStep) } }
    foreach ($cursorClick in @($groupEvents | Where-Object { ($_.K -eq 'click') -and ($_.D -eq 'cursor') })) { $holdPoints.Add($cursorClick) }
  }
  foreach ($holdPoint in $holdPoints) {
    $nextSweep = @($Row.Events | Where-Object { ($_.K -eq 'sweep') -and ($_.I -gt $holdPoint.I) }) | Select-Object -First 1
    if (($null -ne $nextSweep) -and (([double]$nextSweep.T - [double]$holdPoint.T) -lt ($H - $TIME_EPSILON))) {
      $script:invariantProblems.Add(('{0} · {1:0.0}초 {2}({3}) 뒤 {4:0.###}초에 다음 스윕(보류 간격 전)' -f $Label, [double]$holdPoint.T, $holdPoint.K, $holdPoint.D, ([double]$nextSweep.T - [double]$holdPoint.T)))
    }
  }
  $oddSleeps = @($Row.Events | Where-Object { ($_.K -eq 'sleep') -and (@('400', '2000') -notcontains [string]$_.D) })
  if ($oddSleeps.Count -gt 0) { $script:invariantProblems.Add(('{0} · 대기 길이 {1}ms (400 · 2000 만)' -f $Label, ((@($oddSleeps) | ForEach-Object { [string]$_.D } | Sort-Object -Unique) -join ','))) }
  $endedByContract = (($Row.Result -eq 'reward') -or ([string]$Row.Message).StartsWith($TIMEOUT_HEAD))
  if ($endedByContract -and $Row.FailingAtEnd) { $script:invariantProblems.Add(('{0} · {1:0.0}초에 캡처 실패 중인 채 끝남({2})' -f $Label, [double]$Row.Seconds, $Row.Result)) }
}
function Get-RowEvents { param($Row, [string]$Kind) return @($Row.Events | Where-Object { $_.K -eq $Kind }) }
function Get-SendEvents { param($Row) return @($Row.Events | Where-Object { ($_.K -eq 'click') -and ($_.D -eq 'sent') }) }
function Get-TouchLines { param($Row) return @($Row.Logs | Where-Object { $_ -ceq $TOUCH_LINE }) }
function Get-DiagLines { param($Row, [string]$Head) return @($Row.Logs | Where-Object { $_.StartsWith($Head) }) }
function Get-RowTurnGroups {
  # 사건 기록을 회전 단위로 나눕니다 (회전 머리 = 'turn' · 'freeze'). 열거용 반환 - 호출부 @()
  param($Row)
  $turnGroups = New-Object System.Collections.Generic.List[object]
  $currentGroup = $null
  foreach ($rowEvent in $Row.Events) {
    if (($rowEvent.K -eq 'turn') -or ($rowEvent.K -eq 'freeze')) { $currentGroup = New-Object System.Collections.Generic.List[object]; $turnGroups.Add($currentGroup) }
    if ($null -ne $currentGroup) { $currentGroup.Add($rowEvent) }
  }
  return $turnGroups.ToArray()
}
function Get-TurnGroupOf {
  # 사건 번호가 든 회전의 사건 목록. 열거용 반환 - 호출부 @()
  param($Row, [int]$EventIndex)
  foreach ($turnGroup in @(Get-RowTurnGroups $Row)) { if (@($turnGroup | Where-Object { $_.I -eq $EventIndex }).Count -gt 0) { return $turnGroup.ToArray() } }
  return @()
}
function Get-FirstClickProfile {
  # 첫 클릭(전송 · 생략 무관) 앞 사건 - 회전 수 · 무거운 판독(스윕 · HUD · 패널) 수 · 하단 판독 수 · 그 클릭 시각
  param($Row)
  $clickEvents = @(Get-RowEvents $Row 'click')
  if ($clickEvents.Count -eq 0) { return '클릭 없음' }
  $beforeClick = @($Row.Events | Where-Object { $_.I -lt $clickEvents[0].I })
  return ('회전 {0} · 무거운 판독 {1} · 하단 판독 {2} · 시각 {3:0.0}' -f @($beforeClick | Where-Object { ($_.K -eq 'turn') -or ($_.K -eq 'freeze') }).Count,
    @($beforeClick | Where-Object { @('sweep', 'hud', 'panel') -contains $_.K }).Count, @($beforeClick | Where-Object { $_.K -eq 'read' }).Count, [double]$clickEvents[0].T)
}
function Get-SendTurnReads {
  # N번째(0부터) 실제 전송이 든 회전에서 그 전송 앞의 판독 차례 (스윕 · HUD · 패널 · 하단)
  param($Row, [int]$Nth = 0)
  $sendEvents = @(Get-SendEvents $Row)
  if ($sendEvents.Count -le $Nth) { return '전송 없음' }
  $groupEvents = @(Get-TurnGroupOf -Row $Row -EventIndex $sendEvents[$Nth].I)
  return ((@($groupEvents | Where-Object { (@('sweep', 'hud', 'panel', 'read') -contains $_.K) -and ($_.I -lt $sendEvents[$Nth].I) }) | ForEach-Object { $_.K }) -join ',')
}

# 하단 판독문 → 이 파일이 정한 하단 분류 기대값 (집계 기대값을 사건 기록에서 다시 셀 때 씀 - 루프의 분류를 빌리지 않음)
$BOTTOM_EXPECTED_KIND = @{}
$BOTTOM_EXPECTED_KIND[$BOTTOM_PROMPT] = 'prompt'
$BOTTOM_EXPECTED_KIND[$BOTTOM_ACCIDENT] = 'none'
$BOTTOM_EXPECTED_KIND[''] = 'none'
$BOTTOM_EXPECTED_KIND[$BOTTOM_REWARD] = 'reward'
$BOTTOM_EXPECTED_KIND[$BOTTOM_QUEST] = 'stopword'
$BOTTOM_EXPECTED_KIND[$BOTTOM_MEMBER] = 'stopword'
$BOTTOM_EXPECTED_KIND[$BOTTOM_POWER] = 'stopword'
$BOTTOM_LONG61 = (($LONG_UNIT * 6) + '끝')   # 61자 · 자리마다 다른 글자 - 루프 안 HUD 정지 줄의 60자 자름 경계(T35). 어느 낱말도 들지 않아 종류 none
$BOTTOM_EXPECTED_KIND[$BOTTOM_LONG61] = 'none'
$BOTTOM_EXPECTED_KIND[$BOTTOM_BRACE] = 'none'
Check-Equal '§1 B 하단 종류 - 61자 시험 글자(T35 의 화면) → none' (Get-AbyssClearRetouchBottomKind -Text $BOTTOM_LONG61) 'none'
$clearPointText = ('{0},{1}' -f $ptClearCenter[0], $ptClearCenter[1])
function Get-RowStats {
  # 사건 기록에서 집계 기대값을 다시 셉니다 (루프의 계측과 따로). 회전 단위로 나눠: 유효 회전 = 하단 판독이 있고 판독 실패 사건이 없는 회전, 분류 = 보상 → HUD → 패널 →
  # 하단 기대 분류(이 파일의 표), 판독 실패 = 판독 · 스윕 실패 사건이 든 회전, 전송 · 맹목 = 그 회전 하단 기대 분류로, 정지 신호 확인 = sweep 사건, 스윕 = 참을 낸 sweep 사건,
  # 양보 = 조작 게이트가 참인 회전, 탐침 복구 = 성공한 탐침, 클릭 조작 생략 · 커서 미확인(첫 전송 전/뒤) = 클릭 사건
  param($Row)
  $rowStats = @{ reward = 0; hud = 0; panel = 0; stopword = 0; prompt = 0; none = 0; Valid = 0; ReadFail = 0; LastBottom = ''; LastClearBottom = ''; Sends = 0; Blind = 0
    Heavy = @(Get-RowEvents $Row 'sweep').Count; Sweep = @(Get-RowEvents $Row 'sweep' | Where-Object { $_.D -ne '' }).Count
    Yield = @(Get-RowEvents $Row 'turn' | Where-Object { $_.D -eq 'active' }).Count; Recovered = @(Get-RowEvents $Row 'probe' | Where-Object { $_.D -eq 'ok' }).Count
    ClickYield = @(Get-RowEvents $Row 'click' | Where-Object { $_.D -eq 'user-active' }).Count; Before = 0; After = 0; FirstSend = '없음'; FirstSendT = -1; FirstReadable = $false }
  $sentSeen = $false
  foreach ($turnGroup in @(Get-RowTurnGroups $Row)) {
    $groupEvents = @($turnGroup.ToArray())
    $groupFailed = (@($groupEvents | Where-Object { $FAIL_EVENT_KINDS -contains $_.K }).Count -gt 0)
    if ($groupFailed) { $rowStats.ReadFail++ }
    $groupReads = @($groupEvents | Where-Object { $_.K -eq 'read' })
    $groupBottom = $(if ($groupReads.Count -gt 0) { [string]$groupReads[-1].D } else { '' })
    $groupKind = [string]$BOTTOM_EXPECTED_KIND[$groupBottom]
    if (($groupReads.Count -gt 0) -and (-not $groupFailed)) {
      $rowStats.Valid++
      $hudSeen = (@($groupEvents | Where-Object { ($_.K -eq 'hud') -and ($_.D -eq 'True') }).Count -gt 0)
      $panelSeen = (@($groupEvents | Where-Object { ($_.K -eq 'panel') -and ($_.D -ne 'none') }).Count -gt 0)
      $category = $(if ($groupKind -eq 'reward') { 'reward' } elseif ($hudSeen) { 'hud' } elseif ($panelSeen) { 'panel' } else { $groupKind })
      $rowStats[$category] = [int]$rowStats[$category] + 1
      $rowStats.LastBottom = $groupBottom
      if ($groupKind -ne 'reward') { $rowStats.LastClearBottom = $groupBottom }
    }
    foreach ($clickEvent in @($groupEvents | Where-Object { $_.K -eq 'click' })) {
      if ($clickEvent.D -eq 'sent') {
        if (-not $sentSeen) { $sentSeen = $true; $rowStats.FirstSendT = [double]$clickEvent.T; $rowStats.FirstSend = ('{0:0.0}초' -f [double]$clickEvent.T); $rowStats.FirstReadable = ($groupKind -eq 'prompt') }
        $rowStats.Sends++
        if ($groupKind -ne 'prompt') { $rowStats.Blind++ }
      } elseif ($clickEvent.D -eq 'cursor') {
        if ($sentSeen) { $rowStats.After++ } else { $rowStats.Before++ }
      }
    }
  }
  return $rowStats
}
function Get-AggregateWant {
  # 시간 초과 집계 줄 기대값 (4.3 꼴을 이 파일이 직접 짬 - 보상 칸은 늘 0)
  param($Stats)
  $bottomText = [string]$Stats.LastBottom
  $bottomShown = $(if ($bottomText.Length -gt 60) { $bottomText.Substring(0, 60) } else { $bottomText })
  $validTotal = [int]$Stats.hud + [int]$Stats.panel + [int]$Stats.stopword + [int]$Stats.prompt + [int]$Stats.none
  return "[진단] 클리어 화면 재터치 시간 초과 집계 - 유효 회전 $validTotal (보상 0 · HUD $($Stats.hud) · 패널 $($Stats.panel) · 정지 낱말 $($Stats.stopword) · 문구 읽힘 $($Stats.prompt) · 문구 안 읽힘 $($Stats.none)) · 정지 신호 확인 $($Stats.Heavy) · 터치 전송 $($Stats.Sends) (문구 안 읽힘 $($Stats.Blind)) · 첫 전송까지 $($Stats.FirstSend) · 클릭 조작 생략 $($Stats.ClickYield) · 커서 미확인 전송 전 $($Stats.Before) · 전송 뒤 $($Stats.After) / 판독 없는 회전: 양보 $($Stats.Yield) · 스윕 $($Stats.Sweep) · 탐침 복구 $($Stats.Recovered) · 판독 실패 $($Stats.ReadFail) / 마지막 하단 '$bottomShown'"
}
function Get-SuccessDiagWant {
  # 성공 [진단] 줄 기대값 (4.2 꼴 - 보상 화면까지 = 행 끝 시각 − 첫 전송 시각)
  param($Row, $Stats)
  $readableText = $(if ($Stats.FirstReadable) { '읽힘' } else { '안 읽힘' })
  $firstText = '{0:0.0}' -f [double]$Stats.FirstSendT
  $rewardText = '{0:0.0}' -f ([double]$Row.Seconds - [double]$Stats.FirstSendT)
  $bottomText = [string]$Stats.LastClearBottom
  $bottomShown = $(if ($bottomText.Length -gt 60) { $bottomText.Substring(0, 60) } else { $bottomText })
  return "[진단] 클리어 화면 재터치 보상 화면 확인 - 터치 전송 $($Stats.Sends) (문구 안 읽힘 $($Stats.Blind) · 첫 전송 문구 $readableText) · 첫 전송까지 ${firstText}초 · 첫 전송 뒤 보상 화면까지 ${rewardText}초 / 마지막 클리어 화면 하단 '$bottomShown'"
}
function Get-HudStopWant {
  # HUD 정지 [진단] 줄 기대값 (4.2′ 꼴)
  param([int]$Sends, [double]$AtSeconds, [string]$Bottom)
  $atText = '{0:0.0}' -f $AtSeconds
  $bottomShown = $(if ($Bottom.Length -gt 60) { $Bottom.Substring(0, 60) } else { $Bottom })
  return "[진단] 클리어 화면 재터치 멈춤 - 필드·던전 화면(HUD)이 보여 이 판은 더 누르지 않고 보상 화면을 기다립니다 (터치 전송 $Sends · 감지 뒤 ${atText}초) / 하단 '$bottomShown'"
}
function Test-TimeoutRow {
  # 시간 초과로 끝나는 행의 공통 단언 (T21h): 끝 문구 · [진단] 집계 1줄 = 사건 기록에서 다시 센 글자(유효 회전 N 은 하니스가 센 칸의 합) · 하니스 표 전제 ·
  # 터치 줄 수 · 끝 시각. 끝 시각 = 조정 마감(마감 + 양보 + 캡처 실패) 이상이고 그 뒤 첫 판정 회전 안(회전 머리 간격 최대만큼) - 시간 초과 갈래로 일찍 빠지는
  # 변이(본보기의 'skipped' 를 옮긴 꼴 등)와 마감 연장 오류를 모든 시간 초과 행이 잡습니다
  param([string]$Name, $Row, $Stats, [string]$WantMessage)
  Check-Equal "$Name - 끝 = 시간 초과 throw 문구" ('{0}: {1}' -f $Row.Result, $Row.Message) ('throw: ' + $WantMessage)
  Check-Equal "$Name - [진단] 집계 1줄 = 사건 기록에서 다시 센 글자 (T21h ①)" (@(Get-DiagLines $Row $DIAG_TIMEOUT_HEAD) -join ' | ') (Get-AggregateWant $Stats)
  Check-True "$Name - 전제: 판독문이 모두 하니스 표 안 · 보상 회전 0 (집계 기대값을 짤 수 있는 행)" (($Stats.reward -eq 0) -and ($Stats.Valid -eq ($Stats.hud + $Stats.panel + $Stats.stopword + $Stats.prompt + $Stats.none))) `
    ('유효 {0} · 보상 {1}' -f $Stats.Valid, $Stats.reward)
  Check-Equal "$Name - '[어비스] 클리어 화면 터치' 줄 = 전송이 있으면 1 · 없으면 0 (T21h ②)" @(Get-TouchLines $Row).Count $(if ($Stats.Sends -gt 0) { 1 } else { 0 })
  $turnHeadTimes = @($Row.Events | Where-Object { ($_.K -eq 'turn') -or ($_.K -eq 'freeze') } | ForEach-Object { [double]$_.T })
  $maxTurnGap = 0.4
  for ($headIndex = 1; $headIndex -lt $turnHeadTimes.Count; $headIndex++) { $maxTurnGap = [Math]::Max($maxTurnGap, $turnHeadTimes[$headIndex] - $turnHeadTimes[$headIndex - 1]) }
  $adjustedDeadline = $TOUCH_LIMIT + [double]$Row.FailSeconds + [double]$Row.YieldSeconds
  Check-True "$Name - 끝 시각 = 조정 마감(마감 + 양보 + 캡처 실패) 뒤 첫 판정 회전" (($Row.Seconds -ge ($adjustedDeadline - $TIME_EPSILON)) -and ($Row.Seconds -le ($adjustedDeadline + $maxTurnGap + $TIME_EPSILON))) `
    ('끝 {0:0.###}초 · 조정 마감 {1:0.###}초 · 회전 머리 간격 최대 {2:0.###}초' -f $Row.Seconds, $adjustedDeadline, $maxTurnGap)
}
function Get-HudStopCheck {
  # HUD 정지 [진단] 줄 대조 - 'hud-stop/hud' 판정 사건으로 기대 글자(그때까지 실제 전송 수 · 그 시각(진입부터) · 그 무거운 회전의 하단)를 짜서 실제 줄과 견주고,
  # 정지 뒤 sweep · 전송 사건 수를 셉니다
  param($Row)
  $hudStopSteps = @(Get-RowEvents $Row 'step' | Where-Object { $_.D -eq 'hud-stop/hud' })
  if ($hudStopSteps.Count -ne 1) { return ('hud-stop 판정 {0}개' -f $hudStopSteps.Count) }
  $stopEvent = $hudStopSteps[0]
  $stopReads = @(@(Get-TurnGroupOf -Row $Row -EventIndex $stopEvent.I) | Where-Object { $_.K -eq 'read' })
  $stopBottom = $(if ($stopReads.Count -gt 0) { [string]$stopReads[-1].D } else { '' })
  $sendsBefore = @(Get-SendEvents $Row | Where-Object { $_.I -lt $stopEvent.I }).Count
  $hudWant = Get-HudStopWant -Sends $sendsBefore -AtSeconds ([double]$stopEvent.T) -Bottom $stopBottom
  $lineMatch = ((@(Get-DiagLines $Row $DIAG_HUD_HEAD) -join ' | ') -ceq $hudWant)
  $sweepsAfter = @($Row.Events | Where-Object { ($_.K -eq 'sweep') -and ($_.I -gt $stopEvent.I) }).Count
  $sendsAfter = @(Get-SendEvents $Row | Where-Object { $_.I -gt $stopEvent.I }).Count
  return ('HUD 정지 줄 일치 {0} · 정지 뒤 스윕 {1} · 정지 뒤 전송 {2}' -f $lineMatch, $sweepsAfter, $sendsAfter)
}
function Get-RetouchTimingProblems {
  # 재터치마다(설계 7.1 '시각 단언의 대상'): 다음 무거운 회전 시작(첫 sweep) − 직전 실제 전송 ∈ [문턱, 문턱 + 0.4] · 그 무거운 회전 끝에 전송(사이에 회전 머리 없음) ·
  # 직전 실제 전송 뒤 문턱 전 전송 0. 실제 누름 간격은 단언하지 않습니다(결정 문턱 ≠ 실제 누름 - 사용자 결정 2026-11-20). 열거용 반환 - 호출부 @()
  param($Row, [double]$Threshold)
  $timingProblems = New-Object System.Collections.Generic.List[string]
  $sendEvents = @(Get-SendEvents $Row)
  for ($sendIndex = 1; $sendIndex -lt $sendEvents.Count; $sendIndex++) {
    $previousSend = $sendEvents[$sendIndex - 1]
    $currentSend = $sendEvents[$sendIndex]
    $heavyStarts = @($Row.Events | Where-Object { ($_.K -eq 'sweep') -and ($_.I -gt $previousSend.I) -and ($_.I -lt $currentSend.I) })
    if ($heavyStarts.Count -ne 1) { $timingProblems.Add(('전송 {0}: 사이 무거운 회전 {1}개' -f $sendIndex, $heavyStarts.Count)); continue }
    $heavyGap = [double]$heavyStarts[0].T - [double]$previousSend.T
    if (($heavyGap -lt ($Threshold - $TIME_EPSILON)) -or ($heavyGap -gt ($Threshold + 0.4 + $TIME_EPSILON))) { $timingProblems.Add(('전송 {0}: 무거운 회전 시작 - 직전 전송 = {1:0.###}초' -f $sendIndex, $heavyGap)) }
    $turnHeads = @($Row.Events | Where-Object { (($_.K -eq 'turn') -or ($_.K -eq 'freeze')) -and ($_.I -gt $heavyStarts[0].I) -and ($_.I -lt $currentSend.I) })
    if ($turnHeads.Count -gt 0) { $timingProblems.Add(('전송 {0}: 무거운 회전 뒤 다른 회전에서 전송' -f $sendIndex)) }
    $sendGap = [double]$currentSend.T - [double]$previousSend.T
    if ($sendGap -lt ($Threshold - $TIME_EPSILON)) { $timingProblems.Add(('전송 {0}: 직전 전송 뒤 {1:0.###}초(문턱 전)' -f $sendIndex, $sendGap)) }
  }
  return $timingProblems.ToArray()
}
function Get-SweepAfterSendProblems {
  # 커서 대피 금지(T23): 전송마다 다음 sweep(커서를 창 밖으로 빼는 판독)은 문구 문턱 이상 뒤 · 같은 회전에서 전송 뒤 sweep 0. 열거용 반환 - 호출부 @()
  param($Row)
  $sweepProblems = New-Object System.Collections.Generic.List[string]
  foreach ($sendEvent in @(Get-SendEvents $Row)) {
    $nextSweeps = @($Row.Events | Where-Object { ($_.K -eq 'sweep') -and ($_.I -gt $sendEvent.I) })
    if ($nextSweeps.Count -eq 0) { continue }
    $sweepGap = [double]$nextSweeps[0].T - [double]$sendEvent.T
    if ($sweepGap -lt ($R - $TIME_EPSILON)) { $sweepProblems.Add(('전송 {0:0.0}초 뒤 {1:0.###}초에 sweep' -f [double]$sendEvent.T, $sweepGap)) }
    $turnHeads = @($Row.Events | Where-Object { (($_.K -eq 'turn') -or ($_.K -eq 'freeze')) -and ($_.I -gt $sendEvent.I) -and ($_.I -lt $nextSweeps[0].I) })
    if ($turnHeads.Count -eq 0) { $sweepProblems.Add(('전송 {0:0.0}초와 같은 회전에서 sweep' -f [double]$sendEvent.T)) }
  }
  return $sweepProblems.ToArray()
}
function Get-UnbrokenRetouchProblems {
  # 막는 신호가 없는 화면이 이어지는 행(설계 7.1 P3 '재터치가 끊기지 않음'): 전송마다, 마감까지 문턱 + 0.4초보다 많이 남았으면 다음 무거운 회전(첫 sweep)이
  # 전송 뒤 문턱 + 0.4초 안에 와야 하고(없거나 늦으면 - 마감 회전에서야 처음 나오는 꼴 포함 - 문제), 조정 마감 전에 시작한 그 무거운 회전 안에 판정 touch 1 · 전송 1 이
  # 있어야 합니다. 전송 수는 고정하지 않습니다 - 몇 번 누른 뒤 터치 없이 무거운 회전만 이어지거나 무거운 회전이 끊기는 꼴을 잡으려는 것입니다(연속 전송 사이만 보면
  # 마지막 전송 뒤의 끊김이 보이지 않음). 보류 · 양보 · 동결이 없는 행에만 씁니다(그 사이 무거운 회전 시작이 문턱 + 0.4초를 넘을 수 있음). 열거용 반환 - 호출부 @()
  param($Row, [double]$Threshold)
  $unbrokenProblems = New-Object System.Collections.Generic.List[string]
  $adjustedDeadline = $TOUCH_LIMIT + [double]$Row.FailSeconds + [double]$Row.YieldSeconds
  foreach ($sendEvent in @(Get-SendEvents $Row)) {
    $enoughTime = (($adjustedDeadline - [double]$sendEvent.T) -gt ($Threshold + 0.4 + $TIME_EPSILON))
    $nextSweeps = @($Row.Events | Where-Object { ($_.K -eq 'sweep') -and ($_.I -gt $sendEvent.I) })
    if ($nextSweeps.Count -eq 0) {
      if ($enoughTime) { $unbrokenProblems.Add(('{0:0.0}초 전송 뒤 무거운 회전 없음' -f [double]$sendEvent.T)) }
      continue
    }
    $sweepGap = [double]$nextSweeps[0].T - [double]$sendEvent.T
    if ($enoughTime -and ($sweepGap -gt ($Threshold + 0.4 + $TIME_EPSILON))) {
      $unbrokenProblems.Add(('{0:0.0}초 전송 뒤 다음 무거운 회전이 {1:0.###}초 뒤(문턱 + 0.4초보다 늦음)' -f [double]$sendEvent.T, $sweepGap))
      continue
    }
    if ([double]$nextSweeps[0].T -ge ($adjustedDeadline - $TIME_EPSILON)) { continue }   # 마감 회전 - 누르지 않음(시간이 충분히 남지 않았던 전송 뒤만 여기 옴)
    $heavyGroup = @(Get-TurnGroupOf -Row $Row -EventIndex $nextSweeps[0].I)
    $touchSteps = @($heavyGroup | Where-Object { ($_.K -eq 'step') -and ($_.D -eq 'touch/') }).Count
    $sentClicks = @($heavyGroup | Where-Object { ($_.K -eq 'click') -and ($_.D -eq 'sent') }).Count
    if (($touchSteps -ne 1) -or ($sentClicks -ne 1)) {
      $unbrokenProblems.Add(('{0:0.0}초 전송 뒤 무거운 회전({1:0.0}초)에 판정 touch {2} · 전송 {3}' -f [double]$sendEvent.T, [double]$nextSweeps[0].T, $touchSteps, $sentClicks))
    }
  }
  return $unbrokenProblems.ToArray()
}
function Get-ClickFocusProblems {
  # 클릭(전송 · 생략 무관)마다 바로 앞 사건이 전면화여야 합니다 - 실제 클릭 함수는 전면화하지 않고 좌표 변환 뒤 절대 좌표 입력만 보내, 다른 창이 앞에 있으면
  # 그 창을 누릅니다. 열거용 반환 - 호출부 @()
  param($Row)
  $focusProblems = New-Object System.Collections.Generic.List[string]
  $rowEvents = @($Row.Events)
  for ($eventIndex = 0; $eventIndex -lt $rowEvents.Count; $eventIndex++) {
    if ($rowEvents[$eventIndex].K -ne 'click') { continue }
    if (($eventIndex -eq 0) -or ($rowEvents[$eventIndex - 1].K -ne 'focus')) { $focusProblems.Add(('{0:0.0}초 클릭 바로 앞에 전면화 없음' -f [double]$rowEvents[$eventIndex].T)) }
  }
  return $focusProblems.ToArray()
}

function Get-HeavySteps {
  # 무거운 회전(스윕 사건이 든 회전)의 판정 차례 ('Action/Reason'). 열거용 반환 - 호출부 @()
  param($Row)
  $heavyStepList = New-Object System.Collections.Generic.List[string]
  foreach ($turnGroup in @(Get-RowTurnGroups $Row)) {
    $groupEvents = @($turnGroup.ToArray())
    if (@($groupEvents | Where-Object { $_.K -eq 'sweep' }).Count -eq 0) { continue }
    foreach ($stepEvent in @($groupEvents | Where-Object { $_.K -eq 'step' })) { $heavyStepList.Add([string]$stepEvent.D) }
  }
  return $heavyStepList.ToArray()
}

# ── §2 실측 재생 (워커 판독 경로 그대로 - 캡처 본문의 화면 취득 한 줄만 그림 복사. 시각은 가상 시각 · 스윕은 거짓 모의 · 같은 판독은 첫 결과를 캐시) ──
# 기대값은 그림마다 첫 재생값입니다(2026-11-21 · 워커 Get-GameRegionOcrText 경로). 그림 차례는 조건으로 넘깁니다: 실제 전송 수(Sends) · 무거운 회전 판정 수(HeavySteps) ·
#   HUD 정지 뒤 판정 수(HudStoppedSteps) - 조건이 차면 다음 그림. 행마다 $Error 를 비우고, 기대한 throw(P2 · P3 의 시간 초과) 밖의 항목이 0 인지 봅니다
#   (러너는 통과한 테스트의 출력을 버려 오류 때문에 거짓이 된 판정이 숨을 수 있음)
$imageRoot = Join-Path $projectRoot '던전이미지'
$abyssImageDir = Join-Path $imageRoot '어비스'
$REPLAY = [ordered]@{
  'P1'         = '20261118_v2112_클리어화면터치_재터치판정실패_35초초과_코드1\Log_사본\error_20261118_h05m27s23.png'
  'P4-1272'    = '20260918_다시하기_00_보상화면_3버튼_1272x717.png'
  'P4-1270'    = '20260918_보상화면_3버튼_나가기_다시하기_다른던전가기_1270x702.png'
  'P4-1908a'   = '20261008_메뉴아이콘_실기3_콘솔전환\frames\cap_090150_009_1908x1076.png'
  'P4-1908b'   = '20261001_⑥e_실기\frames2\cap_132837_833_1908x1076.png'
  'F1'         = '20260921_파티원2인_자동준비패널_보상화면_파티장선택대기_필드이동_실측\cap_185218_142_1272x717.png'
  'L1'         = '20260926_준비패널4인_준비취소_나가기_수동실측\cap_225515_580_1272x717.png'
  'L5f'        = '20260926_준비패널4인_준비취소_나가기_수동실측\cap_230558_237_1272x717.png'
  'A1'         = '20260921_파티원4인_준비완료버튼_필드_보상화면_파티장나가기뒤_나가기수동_실측\cap_212549_580_1272x717.png'
  'G4'         = '20260921_파티장2인_다시하기_인원부족팝업_다른던전가기_상세2버튼_실측\cap_182613_955_1272x717.png'
  'POWER'      = '20261117_v2112_다시하기뒤_권장전투력팝업_재입장대기300초_정지\error_20261117_h14m03s19.png'
  'ITEM'       = '20260929_⑥a_실기1_파티원2인\frames\cap_211927_433_1272x717.png'
  'X1'         = '20260921_파티원_파티장다시하기뒤_자동입장_나가기대기초과\error_20260921_h15m56s42.png'
  'L1F'        = '20260926_준비패널4인_준비취소_나가기_수동실측\cap_225650_551_1272x717.png'
  'P6-131831'  = '20261024_관측0_다시하기\frames\cap_131831_922_1272x717.png'
  'P6-131832a' = '20261024_관측0_다시하기\frames\cap_131832_265_1272x717.png'
  'P6-131832b' = '20261024_관측0_다시하기\frames\cap_131832_609_1272x717.png'
  'P6-131834'  = '20261024_관측0_다시하기\frames\cap_131834_327_1272x717.png'
  'P6-132227a' = '20261024_관측0_다시하기\frames\cap_132227_266_1272x717.png'
  'P6-132227b' = '20261024_관측0_다시하기\frames\cap_132227_641_1272x717.png'
  'P6-132228a' = '20261024_관측0_다시하기\frames\cap_132228_016_1272x717.png'
  'P6-132228b' = '20261024_관측0_다시하기\frames\cap_132228_390_1272x717.png'
  'P6-132753a' = '20261024_관측0_다시하기\frames\cap_132753_077_1272x717.png'
  'P6-132753b' = '20261024_관측0_다시하기\frames\cap_132753_421_1272x717.png'
  'P6-132753c' = '20261024_관측0_다시하기\frames\cap_132753_797_1272x717.png'
  'P6-181416'  = '20260921_파티장2인_우연한만남충원_입장패널_클리어_나가기복귀_실측\cap_181416_207_1272x717.png'
  'P6-181417'  = '20260921_파티장2인_우연한만남충원_입장패널_클리어_나가기복귀_실측\cap_181417_269_1272x717.png'
  'P6-110235'  = '20261001_⑥e_실기\frames\cap_110235_740_1908x1076.png'
  'P7-1116'    = '20261116_v2112_재입장대기300초_새판클리어화면_정지\error_20261116_h14m19s04_정지순간_새판클리어화면.png'
  'P7-0920'    = '20260920_어비스_던전안_선택화면오판_회차오종료_다음회차오류\error_20260920_h23m25s38_클리어S화면_화면을터치.png'
  'P7-1908'    = '20261001_⑥e_실기\frames\cap_105817_679_1908x1076.png'
  # 2026-11-21~22 실기(v2.1.13 · 설계 8절 '실측 자산') - 버튼 전 보상(P6)과 클리어 화면(P7). 사고 캐릭터(흰 옷 · 불꽃 지팡이) 20판 · 시작 S 판(검은 옷) 1272 · 1908
  'P6-192409'  = '20261121_v2113_클리어화면재터치_실기\frames\cap_192409_305_1272x717.png'
  'P6-193202'  = '20261121_v2113_클리어화면재터치_실기\frames\cap_193202_086_1272x717.png'
  'P6-235646'  = '20261121_v2113_클리어화면재터치_실기\frames\cap_235646_180_1272x717.png'
  'P6-013136'  = '20261121_v2113_클리어화면재터치_실기\frames\cap_013136_062_1908x1076.png'
  'P7-184509'  = '20261121_v2113_클리어화면재터치_실기\frames\cap_184509_337_1272x717.png'
  'P7-190646'  = '20261121_v2113_클리어화면재터치_실기\frames\cap_190646_836_1272x717.png'
  'P7-193603'  = '20261121_v2113_클리어화면재터치_실기\frames\cap_193603_992_1272x717.png'
  'P7-195513'  = '20261121_v2113_클리어화면재터치_실기\frames\cap_195513_400_1272x717.png'
  'P7-235634'  = '20261121_v2113_클리어화면재터치_실기\frames\cap_235634_680_1272x717.png'
  'P7-013133'  = '20261121_v2113_클리어화면재터치_실기\frames\cap_013133_626_1908x1076.png'
}
$OLD_TIMEOUT_MESSAGE = '클리어 화면 터치(나가기 버튼 표시) 대기 시간이 초과됐습니다.'
if (-not (Test-Path -LiteralPath $imageRoot)) {
  "SKIP §2 실측 재생: 던전이미지 폴더가 없어 건너뜁니다 (로컬 전용 - 개발 PC 외): $imageRoot"
} else {
  $missingReplay = @($REPLAY.Values | ForEach-Object { Join-Path $abyssImageDir $_ } | Where-Object { -not (Test-Path -LiteralPath $_) })
  foreach ($missingPath in $missingReplay) { "FAIL §2 재생 그림 없음: $missingPath - 폴더를 옮겼다면 이 테스트의 경로도 함께 고칠 것"; $fails++ }
  $ocrKoreanEngine = $null; $ocrEnglishEngine = $null
  try {
    Add-Type -AssemblyName System.Drawing
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
    [Windows.Graphics.Imaging.BitmapPixelFormat, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
    [Windows.Globalization.Language, Windows.Globalization, ContentType=WindowsRuntime] | Out-Null
    [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null
    $asTaskMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() |
      Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 } | Select-Object -First 1
    $ocrKoreanEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('ko')))
    $ocrEnglishEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('en-US')))
  } catch { $ocrKoreanEngine = $null }
  if ($missingReplay.Count -gt 0) {
    # 위에서 FAIL 로 셌습니다
  } elseif ((-not $ocrKoreanEngine) -or (-not $ocrEnglishEngine)) {
    'SKIP §2 실측 재생: ko · en-US OCR 엔진을 만들 수 없어 건너뜁니다 (언어 팩 없음)'
  } else {
    # 워커 캡처 본문 그대로 - 화면 취득 한 줄만 그림의 같은 자리를 옮기는 것으로 바꿉니다 (test_reentry_clear_screen.ps1 §2 와 같은 방식)
    Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static int WindowWidth, WindowHeight;
  public static bool GetWindowRect(IntPtr hWnd, out RECT rect) {
    rect = new RECT(); rect.Left = 0; rect.Top = 0; rect.Right = WindowWidth; rect.Bottom = WindowHeight; return true;
  }
  public static bool IsIconic(IntPtr hWnd) { return false; }
}
'@
    $fakeGame = [System.Diagnostics.Process]::GetCurrentProcess()
    function Test-BlankCapture { param($Bitmap) return $false }
    function Test-DesktopRenderingAlive { return $true }
    function Register-CaptureSuccess { Register-StubSuccess }
    function Register-CaptureFailure { param($GameWindowIssue) Register-StubFail }
    function Invoke-AutoRefocus { param($Game) }
    $script:replayWindow = $null
    $script:replayPath = ''
    $script:replayPlan = @()
    $script:replayBitmaps = @{}
    $script:replayOcrCache = @{}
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
    Check-Equal '§2 재생 전제: 워커 캡처 본문의 화면 취득 줄 = 1곳' ([regex]::Matches($captureSource, [regex]::Escape($screenCopyLine)).Count) 1
    Invoke-Expression ($captureSource.Replace($screenCopyLine, 'Copy-ReplayRegion -Graphics $sourceGraphics -Left $cropLeft -Top $cropTop -Width $cropWidth -Height $cropHeight'))
    foreach ($name in @('Invoke-OcrOnBitmap', 'Await-WinRt', 'Test-AbyssReadyPanelText', 'Test-AbyssMatchingPanelText')) { Invoke-Expression (Get-WorkerFunctionText $name) }
    # 판독 함수 넷은 원문을 다른 이름으로 정의하고, 같은 이름의 감싸개가 그림 차례 · 판독 캐시 · 사건 기록을 맡습니다
    foreach ($realName in @('Get-GameRegionOcrText', 'Get-GameOcrText', 'Test-HomeEndEscHud', 'Get-AbyssPanelKind')) {
      Invoke-Expression ((Get-WorkerFunctionText $realName) -replace ('^function ' + [regex]::Escape($realName) + '\b'), ('function Invoke-Real' + ($realName -replace '-', '')))
    }
    function Get-ReplayPath { param([string]$Label) return (Join-Path $abyssImageDir $REPLAY[$Label]) }
    function Get-ReplayImagePath {
      # 그림 차례 - 조건(실제 전송 수 · 무거운 회전 판정 수 · HUD 정지 뒤 판정 수)이 아직 안 찬 첫 항목의 그림
      foreach ($planItem in $script:replayPlan) {
        if ($planItem.ContainsKey('Sends') -and ($script:sentCount -ge [int]$planItem.Sends)) { continue }
        if ($planItem.ContainsKey('HeavySteps') -and ($script:heavyStepCount -ge [int]$planItem.HeavySteps)) { continue }
        if ($planItem.ContainsKey('HudStoppedSteps') -and ($script:hudStoppedStepCount -ge [int]$planItem.HudStoppedSteps)) { continue }
        return [string]$planItem.Path
      }
      return [string]$script:replayPlan[-1].Path
    }
    function Select-ReplayFrame {
      # 지금 그림 차례의 그림을 캡처 원본으로 둡니다 (그림은 한 번만 엶). 판독마다 불리므로 판독 호출 상한도 여기서 봅니다 - 재생 판독은 가상 시각을 쓰지 않아
      #   시간이 흐르지 않는 회전 결함이 멈춤이 아니라 '__VIRTUAL_LIMIT__' 예외(그 행 FAIL)로 드러나게
      $script:readCalls++
      if ($script:readCalls -gt $READ_CALL_LIMIT) { throw ('__VIRTUAL_LIMIT__ 판독 호출 상한 {0}회를 넘었습니다' -f $READ_CALL_LIMIT) }
      $framePath = Get-ReplayImagePath
      if (-not $script:replayBitmaps.ContainsKey($framePath)) { $script:replayBitmaps[$framePath] = New-Object System.Drawing.Bitmap($framePath) }
      $script:replayWindow = $script:replayBitmaps[$framePath]
      $script:replayPath = $framePath
      [HoneyNogiInput]::WindowWidth = $script:replayWindow.Width
      [HoneyNogiInput]::WindowHeight = $script:replayWindow.Height
    }
    Invoke-Expression ("function Get-GameRegionOcrText {`r`n" + $functionAsts['Get-GameRegionOcrText'].Body.ParamBlock.Extent.Text + "`r`n" + @'
  # 판독 캐시 - 같은 (그림 · 영역 · 배율 · 엔진 · 이진화) 판독은 첫 결과를 돌려줍니다 (첫 판독은 워커 원문 경로)
  Select-ReplayFrame
  $cacheKey = '{0}|{1}|{2}|{3}|{4}|{5}|{6}|{7}' -f $script:replayPath, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine.RecognizerLanguage.LanguageTag, [bool]$BinaryWhiteText
  if (-not $script:replayOcrCache.ContainsKey($cacheKey)) { $script:replayOcrCache[$cacheKey] = [string](Invoke-RealGetGameRegionOcrText @PSBoundParameters) }
  return $script:replayOcrCache[$cacheKey]
}
'@)
    function Get-GameOcrText {
      param([System.Diagnostics.Process]$Game)
      Select-ReplayFrame
      $bottomText = [string](Invoke-RealGetGameOcrText -Game $Game)
      Add-RetouchEvent -Kind 'read' -Detail ($bottomText -replace '\s', '')
      return $bottomText
    }
    function Test-HomeEndEscHud {
      param([System.Diagnostics.Process]$Game)
      Select-ReplayFrame
      $hudSeen = [bool](Invoke-RealTestHomeEndEscHud -Game $Game)
      Add-RetouchEvent -Kind 'hud' -Detail ([string]$hudSeen)
      return $hudSeen
    }
    function Get-AbyssPanelKind {
      param([System.Diagnostics.Process]$Game)
      Select-ReplayFrame
      $panelSeen = [string](Invoke-RealGetAbyssPanelKind -Game $Game)
      Add-RetouchEvent -Kind 'panel' -Detail $panelSeen
      return $panelSeen
    }
    function Read-ReplayValues {
      # 그림 한 장의 판독값 - 하단(공백 뺌) · 종류 · 옛 문턱(Test-DungeonClearPrompt) · 확신 단계 · HUD · 패널 · 점수표 · 그동안의 $Error
      param([string]$Label)
      Reset-RetouchRow -ClickPlan @() -SweepPlan @() -ActiveWindows @() -FailWindows @() -FailEveryReads 0 -ClickYieldSeconds 1 -HeavyCost $false
      $script:expectedGame = $fakeGame
      $script:replayPlan = @(@{ Path = (Get-ReplayPath $Label) })
      $Error.Clear()
      $replayBottom = ([string](Get-GameOcrText -Game $fakeGame)) -replace '\s', ''
      $replayPrompt = Test-DungeonClearPrompt -Game $fakeGame
      $replayScore = (Get-GameRegionOcrText -Game $fakeGame -ReferenceX $rgClearScore[0] -ReferenceY $rgClearScore[1] -RegionWidth $rgClearScore[2] -RegionHeight $rgClearScore[3] -Scale 3 -Engine $ocrKoreanEngine) -replace '\s', ''
      $replayHud = Test-HomeEndEscHud -Game $fakeGame
      $replayPanel = Get-AbyssPanelKind -Game $fakeGame
      return [pscustomobject]@{ Bottom = $replayBottom; Kind = (Get-AbyssClearRetouchBottomKind -Text $replayBottom); OldPrompt = $replayPrompt; Level = (Get-AbyssClearPromptTextLevel -Text $replayBottom)
        Score = $replayScore; Hud = $replayHud; Panel = $replayPanel; Errors = @($Error | ForEach-Object { [string]$_.Exception.Message }) }
    }
    function Invoke-ReplayRow {
      # 재생 한 행 - 새 루프(또는 옛 호출문 사본) + 그림 차례. 정상 반환 = 'reward', 예외 = 'throw'(문구) · 그동안의 $Error 문구 목록. 시작 S 판 스위치의 별칭 · 변수 이름과
      #   스코프 오염은 §3 의 행 실행 함수와 같은 까닭입니다(하니스 공통부 주석)
      param([object[]]$Plan, [Alias('StartScreen')][switch]$AtStartS, [switch]$OldHelper)
      Reset-RetouchRow -ClickPlan @() -SweepPlan @() -ActiveWindows @() -FailWindows @() -FailEveryReads 0 -ClickYieldSeconds 1 -HeavyCost $false
      $script:expectedGame = $fakeGame
      $script:replayPlan = @($Plan)
      $Error.Clear()
      try {
        if ($OldHelper) {
          # 고치기 전 재현 - HEAD 58ede45 run:22125~22127 호출문을 글자 그대로 옮긴 고정 사본 (고친 뒤 워커에는 이 호출이 없음)
          $game = $fakeGame
          Invoke-ClickUntil -Game $game -Point $ptClearCenter -Description '클리어 화면 터치(나가기 버튼 표시)' `
            -TimeoutSeconds ($timeoutExit + 15) -ReclickEverySeconds 3 -Condition { Test-ExitButton -Game $game } `
            -SourceCondition { Test-DungeonClearPrompt -Game $game }
        } else {
          . $RETOUCH_SCOPE_POISON
          Invoke-AbyssClearRetouch -Game $fakeGame -StartScreen:$AtStartS
        }
        $replayResult = New-RetouchRowResult -Result 'reward' -Message ''
      } catch {
        $replayResult = New-RetouchRowResult -Result 'throw' -Message ([string]$_.Exception.Message)
      }
      $replayResult | Add-Member -NotePropertyName Errors -NotePropertyValue @($Error | ForEach-Object { [string]$_.Exception.Message })
      return $replayResult
    }

    # P1 사고 캡처 - 판독값 (값은 모두 첫 재생값)
    $replayValues = Read-ReplayValues 'P1'
    Check-Equal '§2 P1 사고 캡처(11-18 05:27:23 오류 세트) - 하단 · 종류 none · 옛 문턱 거짓 · 확신 단계 none · 점수표 빈 값(옛 문턱이 거짓인 까닭) · HUD 거짓 · 패널 none · $Error 0' `
      ('{0} · {1} · {2} · {3} · ''{4}'' · {5} · {6} · 오류 {7}' -f $replayValues.Bottom, $replayValues.Kind, $replayValues.OldPrompt, $replayValues.Level, $replayValues.Score, $replayValues.Hud, $replayValues.Panel, $replayValues.Errors.Count) `
      ("$BOTTOM_ACCIDENT · none · False · none · '' · False · none · 오류 0")
    # P2 고치기 전 재현 (회귀를 지키는 행이 아니라 고치기 전 재현 기록)
    $row = Invoke-ReplayRow -OldHelper -Plan @(@{ Path = (Get-ReplayPath 'P1') })
    Check-Equal '§2 P2 고치기 전 재현 - 옛 호출문 사본 + 사고 캡처 고정 → 클릭 0 · 옛 문구 시간 초과' ('{0} · 클릭 {1} · {2}' -f $row.Result, @(Get-RowEvents $row 'click').Count, $row.Message) "throw · 클릭 0 · $OLD_TIMEOUT_MESSAGE"
    Check-True '§2 P2 기대한 throw 밖의 $Error 항목 0' (@($row.Errors | Where-Object { $_ -ne $OLD_TIMEOUT_MESSAGE }).Count -eq 0) ($row.Errors -join ' / ')
    # P3 고친 뒤 - 새 루프(정상 판) + 사고 캡처 고정
    $row = Invoke-ReplayRow -Plan @(@{ Path = (Get-ReplayPath 'P1') })
    $rowStats = Get-RowStats $row
    $rowSends = @(Get-SendEvents $row)
    $timingProblems = @(Get-RetouchTimingProblems -Row $row -Threshold $B)
    $unbrokenProblems = @(Get-UnbrokenRetouchProblems -Row $row -Threshold $B)
    $focusProblems = @(Get-ClickFocusProblems -Row $row)
    Check-Equal '§2 P3 고친 뒤 - 첫 전송 = 첫 회전(앞 판독 하단 1 · 무거운 판독 0)' (Get-FirstClickProfile $row) '회전 1 · 무거운 판독 0 · 하단 판독 1 · 시각 0.0'
    Check-True '§2 P3 재터치마다 무거운 회전 시작 − 직전 실제 전송 ∈ [맹목 문턱, +0.4] · 그 회전 끝에 전송 · 문턱 전 전송 0 · 전송 2 이상' `
      (($rowSends.Count -ge 2) -and ($timingProblems.Count -eq 0)) ('전송 {0} · {1}' -f $rowSends.Count, ($timingProblems -join ' / '))
    Check-True '§2 P3 재터치가 끊기지 않음 - 전송마다 마감 전의 다음 무거운 회전이 있고(문턱 + 0.4초 넘게 남았으면 반드시) 그 회전에 판정 touch 1 · 전송 1 (사고 그림에는 막는 신호가 없음)' `
      ($unbrokenProblems.Count -eq 0) ($unbrokenProblems -join ' / ')
    Check-True '§2 P3 클릭마다 바로 앞에 전면화' ($focusProblems.Count -eq 0) ($focusProblems -join ' / ')
    Test-TimeoutRow -Name '§2 P3' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowSends.Count)
    $retouchTimeout = Get-TimeoutWantA -Sends $rowSends.Count
    Check-True '§2 P3 기대한 throw 밖의 $Error 항목 0' (@($row.Errors | Where-Object { $_ -ne $retouchTimeout }).Count -eq 0) ($row.Errors -join ' / ')
    # P4 3버튼 → 첫 회전 성공 · 전송 0 (두 모드)
    foreach ($rewardLabel in @('P4-1272', 'P4-1270', 'P4-1908a', 'P4-1908b')) {
      foreach ($startMode in @($false, $true)) {
        $row = Invoke-ReplayRow -Plan @(@{ Path = (Get-ReplayPath $rewardLabel) }) -StartScreen:$startMode
        Check-Equal ('§2 P4 3버튼 {0} · 시작 S 판 {1} → 첫 회전 성공 · 클릭 0 · $Error 0' -f $rewardLabel, $startMode) ('{0} · 클릭 {1} · 오류 {2}' -f $row.Result, @(Get-RowEvents $row 'click').Count, $row.Errors.Count) 'reward · 클릭 0 · 오류 0'
      }
    }
    # P5 정지 신호 프레임 - 그림 · 라벨은 test_abyss_party_signatures.ps1 과 같음(권장 전투력 그림만 더함). 첫 재생값: 하단 종류 · HUD · 패널
    $P5_ROWS = @(
      @{ Label = 'F1'; Values = 'none · False · matching'; Blocker = 'hold/panel' },
      @{ Label = 'L1'; Values = 'none · False · ready'; Blocker = 'hold/panel' },
      @{ Label = 'L5f'; Values = 'exit · False · none'; Blocker = 'hold/exit' },
      @{ Label = 'A1'; Values = 'exit · False · none'; Blocker = 'hold/exit' },
      @{ Label = 'G4'; Values = 'cancel · False · none'; Blocker = 'hold/cancel' },
      @{ Label = 'POWER'; Values = 'cancel · False · none'; Blocker = 'hold/cancel' },
      @{ Label = 'ITEM'; Values = 'guide · False · none'; Blocker = 'hold/guide' },
      @{ Label = 'X1'; Values = 'none · True · none'; Blocker = 'hud-stop/hud' },
      @{ Label = 'L1F'; Values = 'none · True · none'; Blocker = 'hud-stop/hud' })
    foreach ($signalRow in $P5_ROWS) {
      $replayValues = Read-ReplayValues $signalRow.Label
      Check-Equal ('§2 P5 {0} 첫 재생값 - 하단 종류 · HUD · 패널 · $Error 0' -f $signalRow.Label) ('{0} · {1} · {2} · 오류 {3}' -f $replayValues.Kind, $replayValues.Hud, $replayValues.Panel, $replayValues.Errors.Count) ($signalRow.Values + ' · 오류 0')
      $isHud = ($signalRow.Blocker -eq 'hud-stop/hud')
      $signalItem = $(if ($isHud) { @{ Path = (Get-ReplayPath $signalRow.Label); HudStoppedSteps = 3 } } else { @{ Path = (Get-ReplayPath $signalRow.Label); HeavySteps = 2 } })
      $rewardItem = @{ Path = (Get-ReplayPath 'P4-1272') }
      # 시작 S 판 - 첫 회전이 무거운 회전 · 전송 0 · 막은 신호 = 첫 무거운 회전의 판정
      $row = Invoke-ReplayRow -StartScreen -Plan @($signalItem, $rewardItem)
      $heavySteps = @(Get-HeavySteps $row)
      Check-Equal ('§2 P5 {0} 시작 S 판 - 첫 무거운 회전 판정 {1} · 전송 0 · 성공(3버튼 그림으로 넘김) · $Error 0' -f $signalRow.Label, $signalRow.Blocker) `
        ('{0} · 전송 {1} · {2} · 오류 {3}' -f $(if ($heavySteps.Count -gt 0) { $heavySteps[0] } else { '무거운 회전 없음' }), @(Get-SendEvents $row).Count, $row.Result, $row.Errors.Count) ('{0} · 전송 0 · reward · 오류 0' -f $signalRow.Blocker)
      $HUD_STOP_WANT = 'HUD 정지 줄 일치 True · 정지 뒤 스윕 0 · 정지 뒤 전송 0'
      if ($isHud) {
        Check-Equal ('§2 P5 {0} 시작 S 판 - HUD 정지 [진단] 줄(4.2′ 글자) · 정지 뒤 스윕 0 · 추가 전송 0' -f $signalRow.Label) (Get-HudStopCheck $row) $HUD_STOP_WANT
      }
      # 정상 판 - 첫 회전은 하단만 봄: 정지 낱말이면 heavy-next(전송 0), 아니면 첫 터치 1 뒤 다음 무거운 회전이 막음(추가 전송 0 - 사용자 결정 2026-11-18)
      $row = Invoke-ReplayRow -Plan @($signalItem, $rewardItem)
      $heavySteps = @(Get-HeavySteps $row)
      $firstStep = @(Get-RowEvents $row 'step') | Select-Object -First 1
      $stopWordFrame = (@('exit', 'guide', 'cancel') -contains ($signalRow.Values -split ' · ')[0])
      $wantFirst = $(if ($stopWordFrame) { 'heavy-next/' } else { 'touch/' })
      $wantSends = $(if ($stopWordFrame) { 0 } else { 1 })
      Check-Equal ('§2 P5 {0} 정상 판 - 첫 회전 판정 {1} · 첫 무거운 회전 판정 {2} · 전송 {3} · 성공 · $Error 0' -f $signalRow.Label, $wantFirst, $signalRow.Blocker, $wantSends) `
        ('{0} · {1} · 전송 {2} · {3} · 오류 {4}' -f $(if ($null -ne $firstStep) { $firstStep.D } else { '판정 없음' }), $(if ($heavySteps.Count -gt 0) { $heavySteps[0] } else { '무거운 회전 없음' }), @(Get-SendEvents $row).Count, $row.Result, $row.Errors.Count) `
        ('{0} · {1} · 전송 {2} · reward · 오류 0' -f $wantFirst, $signalRow.Blocker, $wantSends)
      if ($isHud) {
        Check-Equal ('§2 P5 {0} 정상 판 - HUD 정지 [진단] 줄(4.2′ 글자) · 정지 뒤 스윕 0 · 추가 전송 0' -f $signalRow.Label) (Get-HudStopCheck $row) $HUD_STOP_WANT
      }
      # [사고 캡처 → 정지 신호 그림] 차례 - 첫 터치 1 뒤 정지 신호가 뜬 꼴: 그 뒤 전송 0
      $row = Invoke-ReplayRow -Plan @(@{ Path = (Get-ReplayPath 'P1'); Sends = 1 }, $signalItem, $rewardItem)
      $heavySteps = @(Get-HeavySteps $row)
      Check-Equal ('§2 P5 [사고 캡처 → {0}] - 첫 터치 1 · 첫 무거운 회전 판정 {1} · 그 뒤 전송 0 · 성공 · $Error 0' -f $signalRow.Label, $signalRow.Blocker) `
        ('전송 {0} · {1} · {2} · 오류 {3}' -f @(Get-SendEvents $row).Count, $(if ($heavySteps.Count -gt 0) { $heavySteps[0] } else { '무거운 회전 없음' }), $row.Result, $row.Errors.Count) ('전송 1 · {0} · reward · 오류 0' -f $signalRow.Blocker)
      if ($isHud) {
        Check-Equal ('§2 P5 [사고 캡처 → {0}] - HUD 정지 [진단] 줄(4.2′ 글자) · 정지 뒤 스윕 0 · 추가 전송 0' -f $signalRow.Label) (Get-HudStopCheck $row) $HUD_STOP_WANT
      }
    }
    # P6 버튼 전 보상 프레임 판정 기록 (조건 5.3 의 전제 - 'prompt' 로 읽히는 그림이 나오면 설계를 다시 봄)
    foreach ($preRewardLabel in @('P6-131831', 'P6-131832a', 'P6-131832b', 'P6-131834', 'P6-132227a', 'P6-132227b', 'P6-132228a', 'P6-132228b', 'P6-132753a', 'P6-132753b', 'P6-132753c', 'P6-181416', 'P6-181417', 'P6-110235',
        'P6-192409', 'P6-193202', 'P6-235646', 'P6-013136')) {
      $replayValues = Read-ReplayValues $preRewardLabel
      $wantBottom = $(if ($preRewardLabel -eq 'P6-131834') { '0℃I념:그누르련상)`세점보그수있습니다十르디저' } else { '' })
      Check-Equal ('§2 P6 {0} 첫 재생값 - 하단 · 종류 none(prompt 아님) · HUD 거짓 · 패널 none · $Error 0' -f $preRewardLabel) `
        ('''{0}'' · {1} · {2} · {3} · 오류 {4}' -f $replayValues.Bottom, $replayValues.Kind, $replayValues.Hud, $replayValues.Panel, $replayValues.Errors.Count) ('''{0}'' · none · False · none · 오류 0' -f $wantBottom)
      $intervalSteps = @(foreach ($sinceSend in @(2.0, 4.0, ($B - 0.1), $B)) {
          $stepResult = Invoke-RealResolveAbyssClearRetouchStep -HeavyTurn $false -FirstTouchLight $false -Sends 1 -SinceSendSeconds $sinceSend -SinceHoldSeconds (-1) -BottomKind $replayValues.Kind `
            -PanelKind $replayValues.Panel -HudVisible $false -HudStopped $false -RetouchSeconds $R -BlindSeconds $B -HeavySpacingSeconds $H
          '{0}/{1}' -f $stepResult.Action, $stepResult.Reason })
      Check-Equal ('§2 P6 {0} 그 하단으로 전송 뒤 2.0 · 4.0 · (맹목 문턱 - 0.1) · 맹목 문턱 초 → hold interval ×3 · heavy-next' -f $preRewardLabel) ($intervalSteps -join ',') 'hold/interval,hold/interval,hold/interval,heavy-next/'
    }
    # P7 클리어 판독 갈래 (HUD 정지 근거 범위 - 1908 클리어 1장 포함)
    foreach ($clearRow in @(@{ Label = 'P7-1116'; Want = 'prompt · strong · False · none' }, @{ Label = 'P7-0920'; Want = 'none · none · False · none' }, @{ Label = 'P7-1908'; Want = 'prompt · weak · False · none' },
        # 11-21~22 실기 클리어 화면 - 사고 캐릭터 문구 읽힘 판(184509) · 맹목 첫 전송 판의 전송 무렵 그림 셋(190646 · 193603 · 195513 - 워커는 첫 전송 회전에서 하단을
        #   문구로 못 읽었으나(종류 none - 판독문은 로그에 없음 · 그 판독은 프레임 도구의 첫 프레임보다 앞) 전송 무렵 프레임은 문구가 strong) · 시작 S 판 검은 옷 1272(235634) ·
        #   1908(013133 - 1908 클리어 화면 HUD 판독 실측)
        @{ Label = 'P7-184509'; Want = 'prompt · strong · False · none' }, @{ Label = 'P7-190646'; Want = 'prompt · strong · False · none' },
        @{ Label = 'P7-193603'; Want = 'prompt · strong · False · none' }, @{ Label = 'P7-195513'; Want = 'prompt · strong · False · none' },
        @{ Label = 'P7-235634'; Want = 'prompt · strong · False · none' }, @{ Label = 'P7-013133'; Want = 'prompt · strong · False · none' })) {
      $replayValues = Read-ReplayValues $clearRow.Label
      Check-Equal ('§2 P7 {0} 클리어 판독 - 종류 · 확신 단계 · HUD · 패널 · $Error 0 (첫 재생값)' -f $clearRow.Label) ('{0} · {1} · {2} · {3} · 오류 {4}' -f $replayValues.Kind, $replayValues.Level, $replayValues.Hud, $replayValues.Panel, $replayValues.Errors.Count) ($clearRow.Want + ' · 오류 0')
    }
    foreach ($openBitmap in @($script:replayBitmaps.Values)) { $openBitmap.Dispose() }
    $script:replayBitmaps = @{}
  }
}

# ── §3 가상 시각 모의 (화면 = 가상 시각표 · 판독 모의는 부른 순간의 화면으로 답함) ──
# 화면 키 → 판독값(하단 · HUD · 패널). 집계 기대값은 하니스 공통부의 표 BOTTOM_EXPECTED_KIND(이 파일이 정한 하단 분류)로 사건 기록에서 다시 셉니다
$SCREENS = @{
  'prompt'       = @{ Bottom = $BOTTOM_PROMPT; Hud = $false; Panel = 'none' }
  'accident'     = @{ Bottom = $BOTTOM_ACCIDENT; Hud = $false; Panel = 'none' }
  'empty'        = @{ Bottom = ''; Hud = $false; Panel = 'none' }
  'reward'       = @{ Bottom = $BOTTOM_REWARD; Hud = $false; Panel = 'none' }
  'guide'        = @{ Bottom = $BOTTOM_QUEST; Hud = $false; Panel = 'none' }
  'member'       = @{ Bottom = $BOTTOM_MEMBER; Hud = $false; Panel = 'none' }
  'power'        = @{ Bottom = $BOTTOM_POWER; Hud = $false; Panel = 'none' }
  'hud-accident' = @{ Bottom = $BOTTOM_ACCIDENT; Hud = $true; Panel = 'none' }
  'hud-empty'    = @{ Bottom = ''; Hud = $true; Panel = 'none' }
  'hud-reward'   = @{ Bottom = $BOTTOM_REWARD; Hud = $true; Panel = 'none' }
  'hud-long'     = @{ Bottom = $BOTTOM_LONG61; Hud = $true; Panel = 'none' }
  'hud-panel'    = @{ Bottom = ''; Hud = $true; Panel = 'matching' }   # 재매칭 패널은 HUD 와 함께 읽힌 실측이 있음(09-21 184838 · 184841 - 준비 패널만 HUD 를 가림)
  'hud-member'   = @{ Bottom = $BOTTOM_MEMBER; Hud = $true; Panel = 'none' }   # HUD ∧ 하단 '나가기'(합성 - 분류 · 판정 차례의 겹친 칸)
  'panel-prompt' = @{ Bottom = $BOTTOM_PROMPT; Hud = $false; Panel = 'matching' }   # 패널 ∧ 하단 문구(패널 판독 영역과 하단 영역은 겹치지 않음 - 이 조합 자체는 미관측)
  'hud-prompt'   = @{ Bottom = $BOTTOM_PROMPT; Hud = $true; Panel = 'none' }   # 래치 오탐 꼴 - 필드 · 던전 화면의 하단이 클리어 문구로 읽힘(설계 3.10)
  'hud-brace'    = @{ Bottom = $BOTTOM_BRACE; Hud = $true; Panel = 'none' }    # HUD ∧ 중괄호가 섞인 깨진 하단(T70 - HUD 정지 줄은 루프 안에서 글자를 이음)
  'panel'        = @{ Bottom = ''; Hud = $false; Panel = 'matching' }
  'guide-ready'  = @{ Bottom = $BOTTOM_QUEST; Hud = $false; Panel = 'ready' }
}
$script:timeline = @()
function Get-StubScreen {
  # 지금 가상 시각의 화면 (시각이 지난 마지막 항목)
  $nowSeconds = Get-RowSeconds
  $currentKey = $null
  foreach ($timelineEntry in $script:timeline) { if ([double]$timelineEntry.T -le ($nowSeconds + 1e-9)) { $currentKey = [string]$timelineEntry.S } }
  if (-not $SCREENS.ContainsKey([string]$currentKey)) { throw "시각표 화면 키가 없습니다: '$currentKey'" }
  return $SCREENS[$currentKey]
}
function Get-GameOcrText {
  # 하단 판독 (사건 'read' - 판독문)
  param($Game)
  Assert-NoMockArgs 'Get-GameOcrText' $args; Assert-MockGame 'Get-GameOcrText' $PSBoundParameters
  if (Test-StubCaptureFails -Name 'read') { return '' }
  $stubScreen = Get-StubScreen
  Add-RetouchEvent -Kind 'read' -Detail ([string]$stubScreen.Bottom)
  return [string]$stubScreen.Bottom
}
function Test-HomeEndEscHud {
  # HUD 판독 (사건 'hud') - 비용 손잡이를 켠 행은 답한 뒤 0.6초를 더함
  param($Game)
  Assert-NoMockArgs 'Test-HomeEndEscHud' $args; Assert-MockGame 'Test-HomeEndEscHud' $PSBoundParameters
  if (Test-StubCaptureFails -Name 'hud') { return $false }
  $stubScreen = Get-StubScreen
  Add-RetouchEvent -Kind 'hud' -Detail ([string][bool]$stubScreen.Hud)
  if ($script:heavyCost) { Step-RetouchClock -Milliseconds 600 }
  return [bool]$stubScreen.Hud
}
function Get-AbyssPanelKind {
  # 패널 판독 (사건 'panel') - 비용 손잡이를 켠 행은 답한 뒤 0.3초를 더함
  param($Game)
  Assert-NoMockArgs 'Get-AbyssPanelKind' $args; Assert-MockGame 'Get-AbyssPanelKind' $PSBoundParameters
  if (Test-StubCaptureFails -Name 'panel') { return 'none' }
  $stubScreen = Get-StubScreen
  Add-RetouchEvent -Kind 'panel' -Detail ([string]$stubScreen.Panel)
  if ($script:heavyCost) { Step-RetouchClock -Milliseconds 300 }
  return [string]$stubScreen.Panel
}
function Get-GameRegionOcrText {
  # 옛 헬퍼 재현(T2b)의 점수표 판독 - 어비스 클리어 화면에는 점수표가 없음(07-19 관측 · 11-18 빈 값)
  param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine, [switch]$BinaryWhiteText)
  Add-RetouchEvent -Kind 'score'
  return ''
}
function Invoke-RetouchRow {
  # 한 행 실행 - 시각표 (초, 화면 키) 쌍 · 계획 · 창. 정상 반환 = 'reward', 예외 = 'throw'(문구). 시작 S 판 스위치는 별칭 -StartScreen 으로 받고 변수 이름은 달리 둡니다
  #   (루프의 매개변수와 같은 이름의 변수가 이 스코프에 있으면 매개변수 선언이 빠진 변이가 이 값으로 가려짐). 새 루프를 부르기 직전에 스코프 오염을 점소싱하고, 끝난 행은
  #   공통 불변식을 검사합니다(옛 헬퍼 재현 행 제외)
  param([object[]]$Timeline, [Alias('StartScreen')][switch]$AtStartS, [object[]]$ClickPlan = @(), [object[]]$SweepPlan = @(), [object[]]$ActiveWindows = @(), [object[]]$FailWindows = @(),
    [int]$FailEveryReads = 0, [double]$ClickYieldSeconds = 1, [switch]$HeavyCost, [switch]$OldHelper, [int]$TimeoutExitOverride = -1,
    [double]$PriorYieldSeconds = 0, [double]$PriorFailSeconds = 0, [switch]$ClickCost)
  Reset-RetouchRow -ClickPlan $ClickPlan -SweepPlan $SweepPlan -ActiveWindows $ActiveWindows -FailWindows $FailWindows -FailEveryReads $FailEveryReads `
    -ClickYieldSeconds $ClickYieldSeconds -HeavyCost ([bool]$HeavyCost)
  # 이 루프에 들어오기 전의 누적(양보 · 캡처 실패) - 워커의 두 누적은 시작부터 단조 증가라 실기에서는 클리어 화면에 올 때 이미 0 이 아닙니다. 마감은 들어온 뒤의 차분만 더합니다(T54)
  $script:priorYieldMs = $PriorYieldSeconds * 1000.0; $script:userYieldTotalMs = [double]$script:priorYieldMs; $script:userTouchTotalMs = [double]0
  $script:priorFailMs = $PriorFailSeconds * 1000.0; $script:captureFailTotalMs = [double]$script:priorFailMs
  $script:clickCost = [bool]$ClickCost
  $script:timeline = @(for ($pairIndex = 0; $pairIndex -lt $Timeline.Count; $pairIndex += 2) { [pscustomobject]@{ T = [double]$Timeline[$pairIndex]; S = [string]$Timeline[$pairIndex + 1] } })
  $rowLabel = ('행 {0}({1}{2})' -f ($script:invariantRowCount + 1), $(if ($AtStartS) { '시작 S · ' } else { '' }), ($Timeline -join ' '))
  # 마감 한도의 설정값을 이 행에서만 바꿉니다 - 루프는 $timeoutExit 를 부르는 쪽 스코프에서 읽으므로 이 함수의 지역 변수가 스크립트 스코프 값을 가립니다(T45)
  if ($TimeoutExitOverride -ge 0) { $timeoutExit = $TimeoutExitOverride }
  $rowResult = $null
  try {
    if ($OldHelper) {
      # 고치기 전 재현 - HEAD 58ede45 run:22125~22127 호출문을 글자 그대로 옮긴 고정 사본 (고친 뒤 워커에는 이 호출이 없음)
      $game = $null
      Invoke-ClickUntil -Game $game -Point $ptClearCenter -Description '클리어 화면 터치(나가기 버튼 표시)' `
        -TimeoutSeconds ($timeoutExit + 15) -ReclickEverySeconds 3 -Condition { Test-ExitButton -Game $game } `
        -SourceCondition { Test-DungeonClearPrompt -Game $game }
    } else {
      . $RETOUCH_SCOPE_POISON
      Invoke-AbyssClearRetouch -Game $null -StartScreen:$AtStartS
    }
    $rowResult = New-RetouchRowResult -Result 'reward' -Message ''
  } catch {
    $rowResult = New-RetouchRowResult -Result 'throw' -Message ([string]$_.Exception.Message)
  }
  if (-not $OldHelper) { Add-RowInvariantProblems -Row $rowResult -Label $rowLabel }
  return $rowResult
}
# T1 정상 판 기본
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.4, 'empty', 4.9, 'reward')
$t1Row = $row
Check-Equal 'T1 정상 판 기본(prompt → 전송 → 빈 하단 4.5초 → 3버튼) - 성공 · 전송 1 · 첫 회전 전송(앞 무거운 판독 0) · 클리어 중앙 · [진단] 0 · 터치 줄 1' `
  ('{0} · 전송 {1} · {2} · {3} · 진단 {4} · 터치 줄 {5}' -f $row.Result, @(Get-SendEvents $row).Count, (Get-FirstClickProfile $row), $row.Points,
    @($row.Logs | Where-Object { $_.StartsWith('[진단]') }).Count, @(Get-TouchLines $row).Count) `
  ('reward · 전송 1 · 회전 1 · 무거운 판독 0 · 하단 판독 1 · 시각 0.0 · {0} · 진단 0 · 터치 줄 1' -f $clearPointText)
# T2 사고 꼴 (none 고정 · 둘째 맹목 전송 4초 뒤 3버튼)
$row = Invoke-RetouchRow -Timeline @(0, 'accident', ($B + 4), 'reward')
$t2Row = $row
$rowStats = Get-RowStats $row
$rowSends = @(Get-SendEvents $row)
Check-Equal 'T2 사고 꼴(none 고정) - 성공 · 첫 회전 전송(앞 무거운 판독 0) · 전송 2 · 맹목 2 · 둘째 전송 ≥ 맹목 문턱' `
  ('{0} · {1} · 전송 {2} · 맹목 {3} · 둘째 ≥ 맹목 문턱 {4}' -f $row.Result, (Get-FirstClickProfile $row), $rowStats.Sends, $rowStats.Blind,
    (($rowSends.Count -ge 2) -and (([double]$rowSends[1].T - [double]$rowSends[0].T) -ge ($B - $TIME_EPSILON)))) `
  'reward · 회전 1 · 무거운 판독 0 · 하단 판독 1 · 시각 0.0 · 전송 2 · 맹목 2 · 둘째 ≥ 맹목 문턱 True'
Check-Equal 'T2 성공 [진단] 1줄 (글자 - 시각은 행 기록에서)' (@(Get-DiagLines $row $DIAG_SUCCESS_HEAD) -join ' | ') (Get-SuccessDiagWant -Row $row -Stats $rowStats)
Check-Equal 'T2 터치 줄 1 (첫 실제 전송 때만 - T21h ②)' @(Get-TouchLines $row).Count 1
# T2b 고치기 전 재현 (그림 없는 PC 에도 남는 재현)
$row = Invoke-RetouchRow -OldHelper -Timeline @(0, 'accident')
Check-Equal 'T2b 고치기 전 재현 - 옛 헬퍼(원문)는 none 고정 하단에서 한 번도 누르지 않고 옛 문구로 시간 초과' ('{0} · 클릭 {1} · {2}' -f $row.Result, @(Get-RowEvents $row 'click').Count, $row.Message) `
  'throw · 클릭 0 · 클리어 화면 터치(나가기 버튼 표시) 대기 시간이 초과됐습니다.'
# T3 첫 하단 3버튼 (두 모드)
foreach ($startMode in @($false, $true)) {
  $row = Invoke-RetouchRow -Timeline @(0, 'reward') -StartScreen:$startMode
  Check-Equal ('T3 첫 하단 3버튼(이벤트 정리 · 사용자가 넘긴 판) - 시작 S 판 {0} → 성공 · 클릭 0 · 터치 줄 0 · [진단] 0' -f $startMode) `
    ('{0} · 클릭 {1} · 터치 줄 {2} · 진단 {3}' -f $row.Result, @(Get-RowEvents $row 'click').Count, @(Get-TouchLines $row).Count, @($row.Logs | Where-Object { $_.StartsWith('[진단]') }).Count) 'reward · 클릭 0 · 터치 줄 0 · 진단 0'
}
# T4 문구 단계 · T5 맹목 단계 - 비용 손잡이 0 · 켬 두 번 (같은 단언)
foreach ($costOn in @($false, $true)) {
  $row = Invoke-RetouchRow -Timeline @(0, 'prompt', (3 * $R + 2), 'reward') -HeavyCost:$costOn
  if (-not $costOn) { $t4Row = $row }
  $timingProblems = @(Get-RetouchTimingProblems -Row $row -Threshold $R)
  Check-True ('T4 문구 단계(prompt 남음 · 비용 손잡이 {0}) - 성공 · 재터치 2회 이상 · 재터치마다 무거운 회전 시작 − 직전 실제 전송 ∈ [문구 문턱, +0.4] · 그 회전 끝에 전송 · 문턱 전 전송 0' -f $costOn) `
    (($row.Result -eq 'reward') -and (@(Get-SendEvents $row).Count -ge 3) -and ($timingProblems.Count -eq 0)) ('{0} · 전송 {1} · {2}' -f $row.Result, @(Get-SendEvents $row).Count, ($timingProblems -join ' / '))
  Check-Equal ('T4 터치 줄 1 (비용 손잡이 {0} - T21h ②)' -f $costOn) @(Get-TouchLines $row).Count 1
  $rowStats = Get-RowStats $row
  Check-Equal ('T4 성공 [진단] 1줄(글자) - 문구 단계로만 세 번 이상 누른 판(맹목 0)도 줄이 남음(두 번 "이상" · 비용 손잡이 {0})' -f $costOn) (@(Get-DiagLines $row $DIAG_SUCCESS_HEAD) -join ' | ') `
    $(if (($rowStats.Sends -ge 3) -and ($rowStats.Blind -eq 0)) { Get-SuccessDiagWant -Row $row -Stats $rowStats } else { '전제(전송 3 이상 · 맹목 0) 아님' })
  $row = Invoke-RetouchRow -Timeline @(0, 'accident', (3 * $B - 1), 'reward') -HeavyCost:$costOn
  if (-not $costOn) { $t5Row = $row }
  $timingProblems = @(Get-RetouchTimingProblems -Row $row -Threshold $B)
  Check-True ('T5 맹목 단계(none 남음 · 비용 손잡이 {0}) - 성공 · 재터치 2회 이상 · 재터치마다 무거운 회전 시작 − 직전 실제 전송 ∈ [맹목 문턱, +0.4] · 그 회전 끝에 전송 · 문턱 전 전송 0' -f $costOn) `
    (($row.Result -eq 'reward') -and (@(Get-SendEvents $row).Count -ge 3) -and ($timingProblems.Count -eq 0)) ('{0} · 전송 {1} · {2}' -f $row.Result, @(Get-SendEvents $row).Count, ($timingProblems -join ' / '))
  Check-Equal ('T5 터치 줄 1 (비용 손잡이 {0} - T21h ②)' -f $costOn) @(Get-TouchLines $row).Count 1
}
# T6 버튼 전 보상 화면 - 빈 하단 5.5초는 게임 쪽 시간(관측 2.47~2.87초의 여유 있는 꼴)이라 문턱 캡처값으로 적지 않습니다. 맹목 문턱이 이보다 짧아지면 이 행이 막습니다(MU4)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'empty', 5.7, 'reward')
Check-Equal 'T6 버튼 전 보상 화면(빈 하단 5.5초 뒤 3버튼) - 추가 전송 0 · 성공' ('{0} · 전송 {1}' -f $row.Result, @(Get-SendEvents $row).Count) 'reward · 전송 1'
# T7 시작 S 판 첫 회전의 판독 차례
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident', 4.0, 'reward')
Check-Equal 'T7 시작 S 판 첫 회전 - 사건 차례 sweep → hud → panel → read → click(전송)' `
  ((@($row.Events | Where-Object { @('sweep', 'hud', 'panel', 'read', 'click') -contains $_.K } | Select-Object -First 5) | ForEach-Object { if ($_.K -eq 'click') { 'click:' + $_.D } else { $_.K } }) -join ' → ') `
  'sweep → hud → panel → read → click:sent'
# T8 HUD (= T21c (가) 의 판 - 하단 사고 판독문이 이어지다 맹목 문턱의 무거운 회전에서 HUD 참 ∧ 하단 none)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', $B, 'hud-accident')
$rowStats = Get-RowStats $row
$hudStopSteps = @(Get-RowEvents $row 'step' | Where-Object { $_.D -eq 'hud-stop/hud' })
$afterHudStop = $(if ($hudStopSteps.Count -gt 0) { @($row.Events | Where-Object { $_.I -gt $hudStopSteps[0].I }) } else { @() })
Check-Equal 'T8 HUD(첫 전송 뒤 맹목 문턱의 무거운 회전) - hud-stop 1 · 그 뒤 전송 0 · 스윕 0 · 그 뒤 판정은 모두 hold hud-stopped' `
  ('hud-stop {0} · 뒤 전송 {1} · 뒤 스윕 {2} · 뒤 판정 {3}' -f $hudStopSteps.Count, @($afterHudStop | Where-Object { $_.K -eq 'click' }).Count, @($afterHudStop | Where-Object { $_.K -eq 'sweep' }).Count,
    ((@($afterHudStop | Where-Object { $_.K -eq 'step' }) | ForEach-Object { $_.D } | Sort-Object -Unique) -join ',')) 'hud-stop 1 · 뒤 전송 0 · 뒤 스윕 0 · 뒤 판정 hold/hud-stopped'
Check-Equal 'T8 HUD 정지 [진단] 1줄 (4.2′ 글자 · 전송 수 · 감지 뒤 초 · 그 무거운 회전의 하단) - hud-stopped 회전이 여러 번 이어져도 1줄' (@(Get-DiagLines $row $DIAG_HUD_HEAD) -join ' | ') `
  (Get-HudStopWant -Sends 1 -AtSeconds $(if ($hudStopSteps.Count -gt 0) { [double]$hudStopSteps[0].T } else { -1 }) -Bottom $BOTTOM_ACCIDENT)
Test-TimeoutRow -Name 'T8' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker 'HUD(필드·던전 안 화면)' -Sends 1)
Check-Equal 'T21c (가) T8 집계 칸 - HUD 1 · 문구 읽힘 1 · 문구 안 읽힘 N − 2 · 패널 · 정지 낱말 0 · 정지 신호 확인 1 · 전송 1(맹목 0) · 첫 전송까지 0.0초 · 마지막 하단 = 사고 판독문' `
  ('HUD {0} · 문구 읽힘 {1} · 문구 안 읽힘 {2} · 패널 {3} · 정지 낱말 {4} · 확인 {5} · 전송 {6}({7}) · {8} · {9}' -f $rowStats.hud, $rowStats.prompt, $rowStats.none, $rowStats.panel,
    $rowStats.stopword, $rowStats.Heavy, $rowStats.Sends, $rowStats.Blind, $rowStats.FirstSend, $rowStats.LastBottom) `
  ('HUD 1 · 문구 읽힘 1 · 문구 안 읽힘 {0} · 패널 0 · 정지 낱말 0 · 확인 1 · 전송 1(0) · 0.0초 · {1}' -f ($rowStats.Valid - 2), $BOTTOM_ACCIDENT)
# T9 패널
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', $B, 'panel', ($B + 4), 'accident', ($B + 8), 'reward')
$rowSweeps = @(Get-RowEvents $row 'sweep')
$sweepGaps = @(for ($sweepIndex = 1; $sweepIndex -lt $rowSweeps.Count; $sweepIndex++) { [double]$rowSweeps[$sweepIndex].T - [double]$rowSweeps[$sweepIndex - 1].T })
Check-True 'T9 패널(맹목 문턱의 무거운 회전 matching) - 패널 동안 전송 0 · 무거운 회전 사이 ≥ 보류 간격 · 그 회전들 hold panel · 패널이 사라진 뒤 전송 · 성공' `
  (($row.Result -eq 'reward') -and (@(Get-SendEvents $row | Where-Object { ($_.T -ge ($B - $TIME_EPSILON)) -and ($_.T -lt ($B + 4)) }).Count -eq 0) -and
    (@($sweepGaps | Where-Object { $_ -lt ($H - $TIME_EPSILON) }).Count -eq 0) -and (@(Get-RowEvents $row 'step' | Where-Object { $_.D -eq 'hold/panel' }).Count -ge 2) -and
    (@(Get-SendEvents $row | Where-Object { $_.T -ge ($B + 4) }).Count -ge 1)) `
  ('{0} · 전송 {1} · 스윕 {2} · 간격 {3}' -f $row.Result, ((@(Get-SendEvents $row) | ForEach-Object { '{0:0.0}' -f $_.T }) -join ','), ((@($rowSweeps) | ForEach-Object { '{0:0.0}' -f $_.T }) -join ','), ($sweepGaps -join ','))
# T10 안내문 + 퀘스트 보상 (스윕이 닫기를 보낸 뒤 사라짐)
$row = Invoke-RetouchRow -Timeline @(0, 'guide', 2.0, 'reward') -SweepPlan @('sent:prompt')
$sweepSent = @(Get-RowEvents $row 'sweep' | Where-Object { $_.D -eq 'sent:prompt' })
Check-True 'T10 안내문(퀘스트 보상) - 스윕이 돎(닫기 전송) · 안내문 동안 전송 0 · 사라진 뒤 전송 · 성공' `
  (($row.Result -eq 'reward') -and ($sweepSent.Count -eq 1) -and (@(Get-SendEvents $row | Where-Object { $_.I -lt $sweepSent[0].I }).Count -eq 0) -and (@(Get-SendEvents $row).Count -ge 1)) `
  ('{0} · 스윕 {1} · 전송 {2}' -f $row.Result, $sweepSent.Count, @(Get-SendEvents $row).Count)
# T11 조작 양보 (2초 ~ 맹목 문턱 + 1초 - 지금 값으로 5초). 양보 끝을 문턱 캡처값으로 적어, 실측 뒤 맹목 상수를 올려도 C1 리터럴만 고치면 됩니다(시작 2.0 은 400ms 박자 위)
$yieldEnd = $B + 1.0
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident') -ActiveWindows @(2.0, $yieldEnd)
$rowSends = @(Get-SendEvents $row)
$rowYields = @(Get-RowEvents $row 'yield')
Check-True ('T11 조작 양보 {0}초(2 ~ {1}초) - 양보 1(문맥 그대로) · 둘째 전송 = 양보 끝(기준점 = 마지막 실제 전송 그대로) · 그 회전은 무거운 판독 뒤 · 마감 + 양보 길이' -f ($yieldEnd - 2.0), $yieldEnd) `
  (($rowYields.Count -eq 1) -and ($rowYields[0].D -ceq $CLEAR_CONTEXT) -and ($rowSends.Count -ge 2) -and ([Math]::Abs([double]$rowSends[1].T - $yieldEnd) -lt $TIME_EPSILON) -and
    ((Get-SendTurnReads -Row $row -Nth 1) -eq 'sweep,hud,panel,read') -and ($row.Result -eq 'throw') -and ($row.Seconds -ge ($TOUCH_LIMIT + ($yieldEnd - 2.0) - $TIME_EPSILON)) -and
    ($row.Seconds -le ($TOUCH_LIMIT + ($yieldEnd - 2.0) + 0.4 + $TIME_EPSILON))) ('양보 {0} · 둘째 전송 {1} · {2} · 끝 {3}초' -f $rowYields.Count, $(if ($rowSends.Count -ge 2) { $rowSends[1].T } else { '-' }), (Get-SendTurnReads -Row $row -Nth 1), $row.Seconds)
$rowStats = Get-RowStats $row
Test-TimeoutRow -Name 'T11' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
# T12 클릭 조작 생략 (맹목 문턱 무거운 회전의 클릭이 user-active · 양보 1초)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident') -ClickPlan @('sent', 'user-active', 'sent') -ClickYieldSeconds 1
$rowStats = Get-RowStats $row
$rowClicks = @(Get-RowEvents $row 'click')
Check-True 'T12 클릭 조작 생략 - 둘째 시도 user-active · 양보 1초 → 곧바로 무거운 판독 뒤 재전송(기준점 불변) · 마감 +1초' `
  (($rowClicks.Count -ge 3) -and ($rowClicks[1].D -eq 'user-active') -and ($rowClicks[2].D -eq 'sent') -and ([Math]::Abs(([double]$rowClicks[2].T - [double]$rowClicks[1].T) - 1.0) -lt $TIME_EPSILON) -and
    ((Get-SendTurnReads -Row $row -Nth 1) -eq 'sweep,hud,panel,read') -and ($row.Seconds -ge ($TOUCH_LIMIT + 1 - $TIME_EPSILON)) -and ($row.Seconds -le ($TOUCH_LIMIT + 1 + 0.4 + $TIME_EPSILON))) `
  ('클릭 {0} · {1} · 끝 {2}초' -f ((@($rowClicks) | ForEach-Object { '{0}@{1:0.0}' -f $_.D, $_.T }) -join ','), (Get-SendTurnReads -Row $row -Nth 1), $row.Seconds)
Test-TimeoutRow -Name 'T12' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
Check-Equal 'T12 무거운 회전의 클릭 조작 생략 뒤 - 양보가 끝나면 사이 회전 없이 곧바로 무거운 회전(생략 클릭과 재전송 사이 회전 머리 1)' `
  $(if ($rowClicks.Count -ge 3) { @($row.Events | Where-Object { ($_.K -eq 'turn') -and ($_.I -gt $rowClicks[1].I) -and ($_.I -lt $rowClicks[2].I) }).Count } else { -1 }) 1
Check-Equal 'T12 집계 칸 - 클릭 조작 생략 1 · 판독 없는 회전의 양보 0 (사건에서)' ('{0}/{1}' -f $rowStats.ClickYield, $rowStats.Yield) '1/0'
# T13 커서 미확인 연속 (전송 전 3연속 · 뒤 3연속) - 본보기의 'skipped'(첫 전송 전 3회에 끝)를 옮긴 꼴 · 연속 3회 꼴 · 합계 3회 꼴 모두 문턱에 닿게 3연속을 둡니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident') -ClickPlan @('cursor', 'cursor', 'cursor', 'sent', 'cursor', 'cursor', 'cursor', 'sent')
$rowStats = Get-RowStats $row
$rowClicks = @(Get-RowEvents $row 'click')
$cursorGaps = @(for ($clickIndex = 1; $clickIndex -lt $rowClicks.Count; $clickIndex++) { if ($rowClicks[$clickIndex - 1].D -eq 'cursor') { [double]$rowClicks[$clickIndex].T - [double]$rowClicks[$clickIndex - 1].T } })
Check-True 'T13 커서 미확인 연속(전 3 · 뒤 3) - 커서 미확인 뒤 다음 시도 ≥ 보류 간격 · 조기 끝 없음 · 마감 흐름(연장 없음)' `
  (($rowStats.Before -eq 3) -and ($rowStats.After -eq 3) -and ($cursorGaps.Count -eq 6) -and (@($cursorGaps | Where-Object { $_ -lt ($H - $TIME_EPSILON) }).Count -eq 0) -and ($row.Result -eq 'throw') -and
    ($row.Seconds -ge ($TOUCH_LIMIT - $TIME_EPSILON)) -and ($row.Seconds -le ($TOUCH_LIMIT + 0.4 + $TIME_EPSILON))) ('전 {0} · 뒤 {1} · 간격 {2} · 끝 {3}초' -f $rowStats.Before, $rowStats.After, ($cursorGaps -join ','), $row.Seconds)
Test-TimeoutRow -Name 'T13' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
Check-True 'T13 커서 미확인 뒤 다음 시도 ≤ 보류 간격 + 0.4초 (전송 뒤 미확인도 - 커서 미확인은 간격 기준점을 옮기지 않아 다음 시도가 맹목 문턱까지 밀리지 않음)' `
  (($cursorGaps.Count -eq 6) -and (@($cursorGaps | Where-Object { $_ -gt ($H + 0.4 + $TIME_EPSILON) }).Count -eq 0)) ($cursorGaps -join ',')
# T14 동결 10초 (진입 5초 뒤 유효 회전 뒤의 판독 실패로 시작)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident') -FailWindows @(@{ From = 5.0; Until = 15.0; Names = @() })
$rowStats = Get-RowStats $row
$firstReadFail = @(Get-RowEvents $row 'read-fail') | Select-Object -First 1
$firstProbeOk = @(Get-RowEvents $row 'probe' | Where-Object { $_.D -eq 'ok' }) | Select-Object -First 1
$frozenEvents = $(if (($null -ne $firstReadFail) -and ($null -ne $firstProbeOk)) { @($row.Events | Where-Object { ($_.I -gt $firstReadFail.I) -and ($_.I -lt $firstProbeOk.I) }) } else { @() })
$endSlack = $row.Seconds - ($TOUCH_LIMIT + $row.FailSeconds)
Check-True 'T14 동결 10초 - 마감 + 실패 구간에 끝(허용폭 0.4초 < 동결 전 경과 5초 - 되돌림이면 늦어짐) · 동결 구간 판정 · 클릭 0' `
  (($row.Result -eq 'throw') -and ($row.FailSeconds -ge 9.9) -and ($endSlack -ge (0 - $TIME_EPSILON)) -and ($endSlack -le (0.4 + $TIME_EPSILON)) -and ($frozenEvents.Count -gt 0) -and
    (@($frozenEvents | Where-Object { ($_.K -eq 'step') -or ($_.K -eq 'click') }).Count -eq 0)) ('{0} · 실패 {1}초 · 끝 {2}초 · 여유 {3:0.###}' -f $row.Result, $row.FailSeconds, $row.Seconds, $endSlack)
Test-TimeoutRow -Name 'T14' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
$rowSends = @(Get-SendEvents $row)
Check-True 'T14 복구 뒤 재전송 - 탐침 복구 회전(2초) 바로 다음 회전에서(간격 기준점 = 마지막 실제 전송 그대로 - 동결 · 복구가 간격을 다시 세지 않음) · 무거운 판독 뒤' `
  (($null -ne $firstProbeOk) -and ($rowSends.Count -ge 2) -and ([Math]::Abs([double]$rowSends[1].T - ([double]$firstProbeOk.T + 2.0)) -lt $TIME_EPSILON) -and
    ((Get-SendTurnReads -Row $row -Nth 1) -eq 'sweep,hud,panel,read')) `
  ('탐침 성공 {0} · 둘째 전송 {1} · {2}' -f $(if ($null -ne $firstProbeOk) { $firstProbeOk.T } else { '-' }), $(if ($rowSends.Count -ge 2) { $rowSends[1].T } else { '-' }), (Get-SendTurnReads -Row $row -Nth 1))
# T15 같은 회전 실패 → 복구 (무거운 회전 - HUD 판독만 실패)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident', 6.0, 'reward') -FailWindows @(@{ From = 0; Until = 0.1; Names = @('hud') })
$rowGroups = @(Get-RowTurnGroups $row)
$firstGroup = @($rowGroups[0].ToArray())
Check-True 'T15 같은 회전 실패 → 복구(HUD 판독 실패 → 패널 · 하단 성공) - 그 회전 판정 · 터치 0 · 2초 대기 → 다음 회전(무거운 판독 뒤)에서 전송 · 성공' `
  ((@($firstGroup | Where-Object { ($_.K -eq 'step') -or ($_.K -eq 'click') }).Count -eq 0) -and (@($firstGroup | Where-Object { $_.K -eq 'hud-fail' }).Count -eq 1) -and
    (@($firstGroup | Where-Object { $_.K -eq 'read' }).Count -eq 1) -and ($rowGroups.Count -ge 2) -and ([Math]::Abs([double]$rowGroups[1][0].T - 2.0) -lt $TIME_EPSILON) -and
    ((Get-SendTurnReads -Row $row -Nth 0) -eq 'sweep,hud,panel,read') -and ($row.Result -eq 'reward')) `
  ('첫 회전 {0} · 둘째 회전 {1}초 · {2} · {3}' -f ((@($firstGroup) | ForEach-Object { $_.K }) -join ','), $(if ($rowGroups.Count -ge 2) { $rowGroups[1][0].T } else { '-' }), (Get-SendTurnReads -Row $row -Nth 0), $row.Result)
# T15b 같은 회전 실패 → 복구 (스윕 안의 캡처만 실패 - 스윕은 거짓을 돌려줌). 회전 기준 일련번호는 회전 머리 값이라 스윕 안의 실패도 그 회전의 실패입니다 - 팝업 확인을
#   못 한 회전을 뒤 판독이 성공했다고 유효로 받아 누르지 않습니다(판독 직전에 기준을 다시 잡는 변이는 T15 의 HUD 실패로는 안 드러남)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident', 6.0, 'reward') -FailWindows @(@{ From = 0; Until = 0.1; Names = @('sweep') })
$rowGroups = @(Get-RowTurnGroups $row)
$firstGroup = @($rowGroups[0].ToArray())
Check-True 'T15b 스윕 안의 캡처 실패(스윕은 거짓) → 뒤 판독이 성공해도 그 회전은 복구 회전(판정 · 터치 0 · 2초) → 다음 회전(무거운 판독 뒤)에서 전송 · 성공' `
  ((@($firstGroup | Where-Object { ($_.K -eq 'step') -or ($_.K -eq 'click') }).Count -eq 0) -and (@($firstGroup | Where-Object { $_.K -eq 'sweep-fail' }).Count -eq 1) -and
    (@($firstGroup | Where-Object { $_.K -eq 'read' }).Count -eq 1) -and ($rowGroups.Count -ge 2) -and ([Math]::Abs([double]$rowGroups[1][0].T - 2.0) -lt $TIME_EPSILON) -and
    ((Get-SendTurnReads -Row $row -Nth 0) -eq 'sweep,hud,panel,read') -and ($row.Result -eq 'reward')) `
  ('첫 회전 {0} · 둘째 회전 {1}초 · {2} · {3}' -f ((@($firstGroup) | ForEach-Object { $_.K }) -join ','), $(if ($rowGroups.Count -ge 2) { $rowGroups[1][0].T } else { '-' }), (Get-SendTurnReads -Row $row -Nth 0), $row.Result)
# T15c 전송 뒤의 같은 회전 복구 - 복구 회전(2초) 다음 회전이 곧바로 누릅니다(간격 기준점 = 마지막 실제 전송 그대로 · 무거운 상태도 그대로)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', 12.0, 'reward') -FailWindows @(@{ From = $B; Until = ($B + 0.1); Names = @('hud') })
$rowSends = @(Get-SendEvents $row)
$hudFailEvent = @(Get-RowEvents $row 'hud-fail') | Select-Object -First 1
Check-True 'T15c 전송 뒤 무거운 회전의 같은 회전 복구(HUD 판독 실패) → 2초 뒤 회전에서 곧바로 재전송(간격을 다시 세지 않음) · 무거운 판독 뒤 · 성공' `
  (($row.Result -eq 'reward') -and ($null -ne $hudFailEvent) -and ($rowSends.Count -ge 2) -and ([Math]::Abs([double]$rowSends[1].T - ([double]$hudFailEvent.T + 2.0)) -lt $TIME_EPSILON) -and
    ((Get-SendTurnReads -Row $row -Nth 1) -eq 'sweep,hud,panel,read')) `
  ('{0} · HUD 판독 실패 {1} · 둘째 전송 {2} · {3}' -f $row.Result, $(if ($null -ne $hudFailEvent) { $hudFailEvent.T } else { '-' }), $(if ($rowSends.Count -ge 2) { $rowSends[1].T } else { '-' }), (Get-SendTurnReads -Row $row -Nth 1))
# T16 탐침 복구 뒤 회전 (시작 S 판 - 첫 무거운 회전 판독부터 실패 지속)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident', 8.0, 'reward') -FailWindows @(@{ From = 0; Until = 3.0; Names = @() })
$probeOks = @(Get-RowEvents $row 'probe' | Where-Object { $_.D -eq 'ok' })
$recoveredHead = $(if ($probeOks.Count -gt 0) { @($row.Events | Where-Object { ($_.K -eq 'turn') -and ($_.I -gt $probeOks[0].I) }) | Select-Object -First 1 } else { $null })
$recoveredGroup = $(if ($null -ne $recoveredHead) { @(Get-TurnGroupOf -Row $row -EventIndex $recoveredHead.I) } else { @() })
Check-True 'T16 탐침 복구 뒤 회전(시작 S 판 · 무거운 상태) - 그 회전 스윕 · 판독 · 판정 · 터치 0 · 2초 대기 → 다음 회전(무거운 판독 뒤)에서 전송 · 성공' `
  (($probeOks.Count -eq 1) -and ($recoveredGroup.Count -gt 0) -and (@($recoveredGroup | Where-Object { @('sweep', 'hud', 'panel', 'read', 'step', 'click') -contains $_.K }).Count -eq 0) -and
    (@($recoveredGroup | Where-Object { ($_.K -eq 'sleep') -and ($_.D -eq '2000') }).Count -eq 1) -and ((Get-SendTurnReads -Row $row -Nth 0) -eq 'sweep,hud,panel,read') -and ($row.Result -eq 'reward')) `
  ('탐침 성공 {0} · 복구 회전 {1} · {2} · {3}' -f $probeOks.Count, ((@($recoveredGroup) | ForEach-Object { $_.K }) -join ','), (Get-SendTurnReads -Row $row -Nth 0), $row.Result)
# T17 섞인 모양 (하단 판독 5번째마다 캡처 실패 → 동결 → 탐침 복구)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident') -FailEveryReads 5
$rowStats = Get-RowStats $row
$endSlack = $row.Seconds - ($TOUCH_LIMIT + $row.FailSeconds)
Check-True 'T17 섞인 모양 - 조정 마감(마감 + 실패 구간)에 끝 · 동결 3회 이상 · 가상 시간 상한 아님(되돌림이면 끝나지 않음)' `
  (($row.Result -eq 'throw') -and (-not $row.Message.StartsWith('__VIRTUAL_LIMIT__')) -and (@(Get-RowEvents $row 'freeze').Count -ge 3) -and ($endSlack -ge (0 - $TIME_EPSILON)) -and
    ($endSlack -le (2.4 + $TIME_EPSILON))) ('{0} · 동결 {1} · 실패 {2}초 · 끝 {3}초 · {4}' -f $row.Result, @(Get-RowEvents $row 'freeze').Count, $row.FailSeconds, $row.Seconds, $row.Message)
Test-TimeoutRow -Name 'T17' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
# T18 창 좌표 throw 두 문구 (실패 등록 · 원인 gameWindowGone) → 받음 → 다음 회전 동결
$WINDOW_MESSAGES = @('OCR용 게임 창 좌표를 읽지 못했습니다.', '게임 창 좌표를 읽지 못했습니다.')
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', 8.0, 'reward') -FailWindows @(
  @{ From = 1.0; Until = 3.0; Names = @('read'); Cause = 'gameWindowGone'; Throw = $WINDOW_MESSAGES[0] }, @{ From = 1.0; Until = 3.0; Names = @('probe'); Cause = 'gameWindowGone' })
Check-True 'T18 판독 경로 창 좌표 throw(공용 판독 문구) → 받음 → 다음 회전 동결 → 복구 뒤 계속 · 성공' `
  (($row.Result -eq 'reward') -and (@(Get-RowEvents $row 'read-fail').Count -ge 1) -and (@(Get-RowEvents $row 'freeze').Count -ge 1)) ('{0} · {1}' -f $row.Result, $row.Message)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident', 6.0, 'reward') -FailWindows @(
  @{ From = 0; Until = 0.5; Names = @('sweep'); Cause = 'gameWindowGone'; Throw = $WINDOW_MESSAGES[1] }, @{ From = 0; Until = 1.0; Names = @('probe'); Cause = 'gameWindowGone' })
Check-True 'T18 스윕 클릭 경로 창 좌표 throw(둘째 문구) → 받음 → 다음 회전 동결 → 복구 뒤 계속 · 성공' `
  (($row.Result -eq 'reward') -and (@(Get-RowEvents $row 'sweep-fail').Count -eq 1) -and (@(Get-RowEvents $row 'freeze').Count -ge 1)) ('{0} · {1}' -f $row.Result, $row.Message)
# T18c 스윕이 창 좌표 throw 로 끝난 회전이 든 채 시간 초과 - 집계의 '정지 신호 확인' 은 스윕을 '부른' 회전 수라 던진 회전도 셉니다(위 둘째 행은 성공이라 집계 줄이 없음)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident') -FailWindows @(
  @{ From = 0; Until = 0.5; Names = @('sweep'); Cause = 'gameWindowGone'; Throw = $WINDOW_MESSAGES[1] }, @{ From = 0; Until = 1.0; Names = @('probe'); Cause = 'gameWindowGone' })
$rowStats = Get-RowStats $row
Check-True 'T18c 전제 - 스윕이 던진 회전 1 · 그 뒤 전송 있음' ((@(Get-RowEvents $row 'sweep-fail').Count -eq 1) -and ($rowStats.Sends -ge 1)) ('sweep-fail {0} · 전송 {1}' -f @(Get-RowEvents $row 'sweep-fail').Count, $rowStats.Sends)
Test-TimeoutRow -Name 'T18c 스윕이 던진 회전이 든 판의 집계(정지 신호 확인 = 스윕을 부른 회전 - 던진 회전도) → (a)' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
# T19 그 밖 메시지 · 원인 다름 · 플래그 없음 → 다시 던짐
foreach ($rethrowCase in @(
    @{ Name = '다른 문구'; Window = @{ From = 1.0; Until = 3.0; Names = @('read'); Cause = 'gameWindowGone'; Throw = '판독 중 다른 예외' }; Want = '판독 중 다른 예외' },
    @{ Name = '원인이 gameWindowGone 아님'; Window = @{ From = 1.0; Until = 3.0; Names = @('read'); Cause = 'minimized'; Throw = $WINDOW_MESSAGES[0] }; Want = $WINDOW_MESSAGES[0] },
    @{ Name = '캡처 실패 플래그 없음'; Window = @{ From = 1.0; Until = 3.0; Names = @('read'); Cause = 'gameWindowGone'; Throw = $WINDOW_MESSAGES[0]; NoRegister = $true }; Want = $WINDOW_MESSAGES[0] })) {
  $row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident') -FailWindows @($rethrowCase.Window)
  Check-Equal ('T19 창 좌표 catch 밖 - {0} → 다시 던짐' -f $rethrowCase.Name) ('{0}: {1}' -f $row.Result, $row.Message) ('throw: ' + $rethrowCase.Want)
}
# T20 마감 경계
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', $TOUCH_LIMIT, 'reward')
Check-True 'T20 마감 경계 - 마감 뒤 첫 회전에 3버튼이 보이면 결론이 마감보다 먼저(성공)' (($row.Result -eq 'reward') -and ($row.Seconds -ge ($TOUCH_LIMIT - $TIME_EPSILON))) ('{0} · 끝 {1}초' -f $row.Result, $row.Seconds)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt')
Check-True 'T20 마감 회전 전송 0 - 문구 단계 재터치가 마감 회전과 겹쳐도 그 회전에는 판정 · 클릭 없이 끝' `
  (($row.Result -eq 'throw') -and (@($row.Events | Where-Object { (($_.K -eq 'step') -or ($_.K -eq 'click')) -and ($_.T -ge ($TOUCH_LIMIT - $TIME_EPSILON)) }).Count -eq 0)) `
  ('{0} · 마지막 클릭 {1}초 · 끝 {2}초' -f $row.Result, @(Get-RowEvents $row 'click')[-1].T, $row.Seconds)
$rowStats = Get-RowStats $row
Test-TimeoutRow -Name 'T20 마감 회전 전송 0 → (a)' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
$unbrokenProblems = @(Get-UnbrokenRetouchProblems -Row $row -Threshold $R)
Check-True 'T20 문구 고정 - 재터치가 끊기지 않음(전송마다 마감 전의 다음 무거운 회전에 판정 touch 1 · 전송 1)' ($unbrokenProblems.Count -eq 0) ($unbrokenProblems -join ' / ')
# T21 끝 문구 (a) + 집계
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident')
$t21Row = $row
$rowStats = Get-RowStats $row
Test-TimeoutRow -Name 'T21 끝 문구 (a)' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
$unbrokenProblems = @(Get-UnbrokenRetouchProblems -Row $row -Threshold $B)
Check-True 'T21 사고 판독문 고정 - 재터치가 끊기지 않음(전송마다 마감 전의 다음 무거운 회전에 판정 touch 1 · 전송 1)' ($unbrokenProblems.Count -eq 0) ($unbrokenProblems -join ' / ')
# T21b 막은 신호 비움
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'panel', 1.0, 'accident')
$rowStats = Get-RowStats $row
Check-True 'T21b (1) 전송 전 패널 hold → 전송 → 마감 (전제: hold panel 뒤 전송)' (($rowStats.Sends -ge 1) -and (@(Get-RowEvents $row 'step' | Where-Object { $_.D -eq 'hold/panel' }).Count -ge 1)) ('전송 {0}' -f $rowStats.Sends)
Test-TimeoutRow -Name 'T21b (1) 막은 신호를 첫 전송이 비움 → (a)' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'guide')
$rowStats = Get-RowStats $row
Test-TimeoutRow -Name "T21b (2) 전송 1 → 마감까지 안내문 hold → (b) '보상 안내문'" -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker '보상 안내문' -Sends 1)
# T21c (나) 하단 안내문 ∧ 패널 ready 가 이어짐
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'guide-ready')
$rowStats = Get-RowStats $row
Test-TimeoutRow -Name "T21c (나) → (b) '재매칭·준비 패널'" -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker '재매칭·준비 패널' -Sends 1)
$heavySteps = @(foreach ($sweepEvent in @(Get-RowEvents $row 'sweep')) { @(Get-TurnGroupOf -Row $row -EventIndex $sweepEvent.I) | Where-Object { $_.K -eq 'step' } | ForEach-Object { $_.D } })
Check-Equal 'T21c (나) 집계 칸 - 무거운 회전은 늘 hold panel · 패널 H · 정지 낱말 N − H − 1 · 문구 읽힘 1 · 정지 신호 확인 H · 전송 1(맹목 0) · 마지막 하단 = 안내문' `
  ('판정 {0} · 패널 {1} · 정지 낱말 {2} · 문구 읽힘 {3} · 확인 {4} · 전송 {5}({6}) · {7}' -f (($heavySteps | Sort-Object -Unique) -join ','), $rowStats.panel, $rowStats.stopword, $rowStats.prompt,
    $rowStats.Heavy, $rowStats.Sends, $rowStats.Blind, $rowStats.LastBottom) `
  ('판정 hold/panel · 패널 {0} · 정지 낱말 {1} · 문구 읽힘 1 · 확인 {0} · 전송 1(0) · {2}' -f $rowStats.Heavy, ($rowStats.Valid - $rowStats.Heavy - 1), $BOTTOM_QUEST)
# T21d 판독 없는 회전 칸
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident') -SweepPlan @('sent') -ActiveWindows @(1.0, 2.0) -FailWindows @(
  @{ From = 2.0; Until = 2.1; Names = @('hud') }, @{ From = 4.0; Until = 6.5; Names = @('read', 'probe') })
$rowStats = Get-RowStats $row
Test-TimeoutRow -Name 'T21d 판독 없는 회전 칸 · 첫 스윕의 popup 을 첫 전송이 비움 → (a)' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
Check-Equal 'T21d 집계 칸 - 양보 1 · 스윕 1 · 탐침 복구 1 · 판독 실패 2 · 분류는 문구 안 읽힘만 · 전송 = 문구 안 읽힘 전송(≥1) · 클릭 조작 생략 0 · 커서 0/0' `
  ('양보 {0} · 스윕 {1} · 탐침 복구 {2} · 판독 실패 {3} · 다른 분류 {4} · 전송 {5}/{6} · 생략 {7} · 커서 {8}/{9}' -f $rowStats.Yield, $rowStats.Sweep, $rowStats.Recovered, $rowStats.ReadFail,
    ($rowStats.hud + $rowStats.panel + $rowStats.stopword + $rowStats.prompt), [Math]::Min($rowStats.Sends, 1), [Math]::Min($rowStats.Blind, 1), $rowStats.ClickYield, $rowStats.Before, $rowStats.After) `
  '양보 1 · 스윕 1 · 탐침 복구 1 · 판독 실패 2 · 다른 분류 0 · 전송 1/1 · 생략 0 · 커서 0/0'
Check-Equal 'T21d 전송 = 문구 안 읽힘 전송' $rowStats.Blind $rowStats.Sends
# T21e 클릭 · 커서 칸
$row = Invoke-RetouchRow -Timeline @(0, 'prompt') -ClickPlan @('user-active', 'cursor', 'sent', 'cursor')
$rowStats = Get-RowStats $row
Test-TimeoutRow -Name 'T21e 클릭 · 커서 칸 → (a)' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
Check-Equal 'T21e 집계 칸 - 클릭 조작 생략 1 · 양보 0 · 커서 미확인 전 1 · 뒤 1 · 분류는 문구 읽힘만 · 맹목 0' `
  ('생략 {0} · 양보 {1} · 커서 {2}/{3} · 다른 분류 {4} · 맹목 {5}' -f $rowStats.ClickYield, $rowStats.Yield, $rowStats.Before, $rowStats.After, ($rowStats.hud + $rowStats.panel + $rowStats.stopword + $rowStats.none), $rowStats.Blind) `
  '생략 1 · 양보 0 · 커서 1/1 · 다른 분류 0 · 맹목 0'
# T21f 마지막 하단과 이름 cancel
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'power', 4.0, 'accident') -FailWindows @(@{ From = 3.0; Until = 999; Names = @('hud') })
$rowStats = Get-RowStats $row
$hudFails = @(Get-RowEvents $row 'hud-fail').Count
Test-TimeoutRow -Name "T21f → (b) 하단 '취소'(팝업) · 전송 0회" -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker "하단 '취소'(팝업)" -Sends 0)
Check-Equal 'T21f 마지막 하단 = 권장 전투력(4초 뒤 복구 회전의 판독문 아님) · 판독 실패 = 실패한 hud 사건 수(3 이상) · 정지 낱말만 · 전송 0 · 첫 전송까지 없음' `
  ('{0} · 판독 실패 {1}/{2} · 3 이상 {3} · 다른 분류 {4} · 전송 {5} · {6}' -f $rowStats.LastBottom, $rowStats.ReadFail, $hudFails, ($hudFails -ge 3), ($rowStats.hud + $rowStats.panel + $rowStats.prompt + $rowStats.none),
    $rowStats.Sends, $rowStats.FirstSend) ('{0} · 판독 실패 {1}/{1} · 3 이상 True · 다른 분류 0 · 전송 0 · 없음' -f $BOTTOM_POWER, $hudFails)
# T21g 막은 신호 이름을 루프로 (전송 0)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident') -SweepPlan @(1..100 | ForEach-Object { 'sent' })
$rowStats = Get-RowStats $row
Test-TimeoutRow -Name "T21g (가) 스윕 참 계속(counted 뒤 굶김) → (b) '팝업(스윕이 처리)'" -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker '팝업(스윕이 처리)' -Sends 0)
Check-Equal 'T21g (가) 유효 회전 0 · 스윕 = 정지 신호 확인 = sweep 사건 수 · 첫 전송까지 없음 · 마지막 하단 빈 값' `
  ('{0} · {1}/{2}/{3} · {4} · ''{5}''' -f $rowStats.Valid, $rowStats.Sweep, $rowStats.Heavy, @(Get-RowEvents $row 'sweep').Count, $rowStats.FirstSend, $rowStats.LastBottom) `
  ('0 · {0}/{0}/{0} · 없음 · ''''' -f @(Get-RowEvents $row 'sweep').Count)
$sweepTurnTexts = @(Get-RowEvents $row 'sweepturn' | ForEach-Object { [string]$_.D })
$sweepTurnWantHead = ((0..($memberSweepStreakLimit - 1) | ForEach-Object { '{0}/{1}' -f $(if ($_ -lt ($memberSweepStreakLimit - 1)) { 'counted' } else { 'starved' }), $_ }) -join ',')
Check-True 'T21g (가) 스윕 회전 분류 - 한도까지 counted · 그 뒤는 모두 굶김이고 들어온 연속 수가 1씩 늘어남(굶김 뒤 0 으로 돌아가지 않음)' `
  (($sweepTurnTexts.Count -gt ($memberSweepStreakLimit + 2)) -and ((($sweepTurnTexts | Select-Object -First $memberSweepStreakLimit) -join ',') -ceq $sweepTurnWantHead) -and
    (@(for ($turnIndex = $memberSweepStreakLimit; $turnIndex -lt $sweepTurnTexts.Count; $turnIndex++) { if ($sweepTurnTexts[$turnIndex] -cne ('starved/{0}' -f $turnIndex)) { $turnIndex } }).Count -eq 0)) `
  (($sweepTurnTexts | Select-Object -First 6) -join ',')
$row = Invoke-RetouchRow -Timeline @(0, 'prompt') -ClickPlan @(1..100 | ForEach-Object { 'cursor' })
$rowStats = Get-RowStats $row
Test-TimeoutRow -Name "T21g (나) 클릭이 늘 커서 미확인 → (b) '커서 미확인'" -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker '커서 미확인' -Sends 0)
Check-Equal 'T21g (나) 커서 미확인 전송 전 = click cursor 사건 수 · 뒤 0 · 분류는 문구 읽힘만' ('{0}/{1} · 다른 분류 {2}' -f $rowStats.Before, $rowStats.After, ($rowStats.hud + $rowStats.panel + $rowStats.stopword + $rowStats.none)) `
  ('{0}/0 · 다른 분류 0' -f @(Get-RowEvents $row 'click' | Where-Object { $_.D -eq 'cursor' }).Count)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'member')
$rowStats = Get-RowStats $row
Test-TimeoutRow -Name "T21g (다) 하단 파티원 2버튼 고정 → (b) 하단 '나가기'" -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker "하단 '나가기'" -Sends 0)
Check-Equal 'T21g (다) 분류는 정지 낱말만' ($rowStats.hud + $rowStats.panel + $rowStats.prompt + $rowStats.none) 0
# T22 성공 [진단] 줄 범위 (사용자 결정 11-18 - 두 번 이상 누른 판 · 맹목 전송 판)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', ($R + 1), 'reward')
$rowStats = Get-RowStats $row
Check-Equal 'T22 (1) 문구 단계 재터치로 전송 2 · 맹목 0 → 성공 [진단] 1줄(글자)' (@(Get-DiagLines $row $DIAG_SUCCESS_HEAD) -join ' | ') $(if ($rowStats.Sends -eq 2) { Get-SuccessDiagWant -Row $row -Stats $rowStats } else { '전송 2 아님' })
Check-Equal 'T22 (2) 전송 1 · 맹목 0 성공(T1) → 성공 [진단] 0' @(Get-DiagLines $t1Row $DIAG_SUCCESS_HEAD).Count 0
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident', 2.0, 'reward')
$rowStats = Get-RowStats $row
Check-Equal 'T22 (3) 맹목 1 성공(시작 S 판 · 첫 전송이 맹목) → 성공 [진단] 1줄(글자)' (@(Get-DiagLines $row $DIAG_SUCCESS_HEAD) -join ' | ') $(if (($rowStats.Sends -eq 1) -and ($rowStats.Blind -eq 1)) { Get-SuccessDiagWant -Row $row -Stats $rowStats } else { '전송 1 · 맹목 1 아님' })
# T22b 첫 전송 문구 칸 (정상 판에 맹목 전송이 섞인 판)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', ($B + 2), 'reward')
$rowStats = Get-RowStats $row
Check-Equal 'T22b 첫 전송 문구 읽힘 · 둘째 맹목 → 전송 2 · 문구 안 읽힘 1 · 첫 전송 문구 읽힘 · 마지막 클리어 화면 하단 = 사고 판독문' ('{0}/{1}/{2}/{3}' -f $rowStats.Sends, $rowStats.Blind, $rowStats.FirstReadable, $rowStats.LastClearBottom) ('2/1/True/' + $BOTTOM_ACCIDENT)
Check-Equal 'T22b 성공 [진단] 1줄(글자)' (@(Get-DiagLines $row $DIAG_SUCCESS_HEAD) -join ' | ') (Get-SuccessDiagWant -Row $row -Stats $rowStats)
# T22d 마지막 클리어 화면 하단이 빈 판독문인 판 - 성공 [진단] 줄의 하단은 '보상이 아닌 마지막 유효 회전의 하단' 이라 빈 값 그대로입니다(실기에서는 버튼 전 보상 화면이
#   대개 빈 하단이라 이 꼴이 흔함). 다른 성공 행은 마지막 전송 뒤 하단이 같은 글자로 이어져, 빈 판독문을 건너뛰는 변이와 같은 글자가 나옵니다
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident', 1.0, 'empty', 3.0, 'reward')
$rowStats = Get-RowStats $row
Check-Equal 'T22d 전송(맹목) 뒤 빈 하단 → 3버튼 - 성공 [진단] 줄의 마지막 클리어 화면 하단 = 빈 값(앞 판독문을 남기지 않음)' (@(Get-DiagLines $row $DIAG_SUCCESS_HEAD) -join ' | ') `
  $(if (($rowStats.Sends -eq 1) -and ($rowStats.Blind -eq 1) -and ($rowStats.LastClearBottom -eq '')) { Get-SuccessDiagWant -Row $row -Stats $rowStats } else { '전제(전송 1 · 맹목 1 · 마지막 클리어 하단 빈 값) 아님' })
# T22c 첫 전송이 진입보다 늦은 판 (조작 양보 0~1초 뒤 첫 전송) - 성공 [진단] 의 '첫 전송까지' · '보상 화면까지' 와 HUD 정지 줄의 '감지 뒤' 가 기준점(진입 · 첫 전송)을
#   가르게 합니다. 다른 성공 · HUD 행은 첫 전송이 0초라 기준점을 잘못 쓴 변이와 같은 글자가 나옵니다
$row = Invoke-RetouchRow -Timeline @(0, 'accident', (1.0 + $B), 'hud-accident', (3.0 + $B), 'reward') -ActiveWindows @(0, 1.0)
$rowStats = Get-RowStats $row
Check-Equal 'T22c 조작 양보 뒤 첫 전송(1.0초 · 맹목) → 맹목 문턱의 무거운 회전에서 HUD 정지 → 3버튼 - 성공 · 첫 전송 1.0초 · 전송 1 · 맹목 1' `
  ('{0} · 첫 전송 {1:0.0} · 전송 {2} · 맹목 {3}' -f $row.Result, $rowStats.FirstSendT, $rowStats.Sends, $rowStats.Blind) 'reward · 첫 전송 1.0 · 전송 1 · 맹목 1'
Check-Equal 'T22c 성공 [진단] 1줄(글자 - 첫 전송까지 = 첫 전송 − 진입 · 보상 화면까지 = 성공 − 첫 전송)' (@(Get-DiagLines $row $DIAG_SUCCESS_HEAD) -join ' | ') (Get-SuccessDiagWant -Row $row -Stats $rowStats)
Check-Equal 'T22c HUD 정지 [진단] 줄(글자 - 감지 뒤 = 지금 − 진입) · 정지 뒤 스윕 0 · 정지 뒤 전송 0' (Get-HudStopCheck $row) 'HUD 정지 줄 일치 True · 정지 뒤 스윕 0 · 정지 뒤 전송 0'
# T23 커서 대피 금지 - 전송과 다음 sweep 사이 ≥ 문구 문턱 · 같은 회전 전송 뒤 sweep 0
foreach ($sweepCase in @(@{ Name = 'T2'; Row = $t2Row }, @{ Name = 'T4(손잡이 0)'; Row = $t4Row }, @{ Name = 'T5(손잡이 0)'; Row = $t5Row }, @{ Name = 'T21'; Row = $t21Row })) {
  $sweepProblems = @(Get-SweepAfterSendProblems -Row $sweepCase.Row)
  Check-True ('T23 커서 대피 금지({0}) - 전송 뒤 다음 sweep ≥ 문구 문턱 · 같은 회전 전송 뒤 sweep 0' -f $sweepCase.Name) ($sweepProblems.Count -eq 0) ($sweepProblems -join ' / ')
}
# 전면화 - 클릭(전송 · 생략 무관)마다 바로 앞 사건이 전면화 (가벼운 첫 터치 T1 · 무거운 회전 재터치 T2 · T4 · T5 · T21)
foreach ($focusCase in @(@{ Name = 'T1'; Row = $t1Row }, @{ Name = 'T2'; Row = $t2Row }, @{ Name = 'T4(손잡이 0)'; Row = $t4Row }, @{ Name = 'T5(손잡이 0)'; Row = $t5Row }, @{ Name = 'T21'; Row = $t21Row })) {
  $focusProblems = @(Get-ClickFocusProblems -Row $focusCase.Row)
  Check-True ('전면화({0}) - 클릭마다 바로 앞에 전면화 · 클릭 1 이상' -f $focusCase.Name) (($focusProblems.Count -eq 0) -and (@(Get-RowEvents $focusCase.Row 'click').Count -ge 1)) ($focusProblems -join ' / ')
}
# T24a~d 정상 판 첫 전송 전에 끼는 일 → 첫 터치도 무거운 회전에서
foreach ($beforeFirstCase in @(
    @{ Name = 'a ② 조작 양보'; Args = @{ Timeline = @(0, 'prompt', 6.0, 'reward'); ActiveWindows = @(0, 1.0) } },
    @{ Name = 'b ①→③ 동결 뒤 탐침 복구'; Args = @{ Timeline = @(0, 'prompt', 8.0, 'reward'); FailWindows = @(@{ From = 0; Until = 1.0; Names = @() }) } },
    @{ Name = 'c ⑪ 클릭 조작 생략'; Args = @{ Timeline = @(0, 'prompt', 6.0, 'reward'); ClickPlan = @('user-active', 'sent') } },
    @{ Name = 'd ⑪ 커서 미확인'; Args = @{ Timeline = @(0, 'prompt', 6.0, 'reward'); ClickPlan = @('cursor', 'sent') } })) {
  $caseArgs = $beforeFirstCase.Args
  $row = Invoke-RetouchRow @caseArgs
  Check-Equal ('T24{0} - 첫 전송도 무거운 회전에서(그 회전 판독 sweep → hud → panel → read) · 성공' -f $beforeFirstCase.Name) ('{0} · {1}' -f $row.Result, (Get-SendTurnReads -Row $row -Nth 0)) 'reward · sweep,hud,panel,read'
}
# T24c′ 클릭 조작 생략 뒤의 다음 회전 - 양보가 끝나면 사이에 가벼운 회전 없이 곧바로 무거운 회전에서 다시 누릅니다(두 클릭 사이 회전 머리 1). T24c 는 전송 회전이 무거운지만
#   봐서, 생략 갈래가 '다음 회전은 무거운 회전' 을 세우지 않아도(가벼운 회전 하나를 더 거쳐 무거운 회전으로 감) 통과했습니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 6.0, 'reward') -ClickPlan @('user-active', 'sent')
$rowClicks = @(Get-RowEvents $row 'click')
$headsBetween = $(if ($rowClicks.Count -ge 2) { @($row.Events | Where-Object { ($_.K -eq 'turn') -and ($_.I -gt $rowClicks[0].I) -and ($_.I -lt $rowClicks[1].I) }).Count } else { -1 })
Check-Equal 'T24c′ 클릭 조작 생략 뒤 - 양보가 끝나면 사이 회전 없이 곧바로 무거운 회전에서 다시 누름(첫 두 클릭 사이 회전 머리 1)' `
  ('{0} · 회전 머리 {1}' -f ((@($rowClicks | Select-Object -First 2) | ForEach-Object { $_.D }) -join ','), $headsBetween) 'user-active,sent · 회전 머리 1'
# T24e 첫 터치 클릭 생략 → 양보 뒤 무거운 회전이 패널로 보류 → 패널이 걷힘 - 첫 터치 가벼움은 클릭 생략 때 이미 꺼져 있어, 보류 뒤의 가벼운 회전(패널을 읽지 않음)이
#   누르지 않고 보류 간격 뒤 무거운 회전에서 첫 전송이 나갑니다. T24c 에서는 다음 회전이 곧바로 무거운 회전이라 이 끄기가 없어도 같은 사건이 나옵니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.5, 'panel', 1.6, 'prompt', 6.0, 'reward') -ClickPlan @('user-active')
$rowSends = @(Get-SendEvents $row)
$panelHolds = @(Get-RowEvents $row 'step' | Where-Object { $_.D -eq 'hold/panel' })
Check-True 'T24e 첫 터치 클릭 생략 → 무거운 회전 hold panel → 패널이 걷혀도 첫 전송은 보류 간격 뒤 무거운 회전에서(그 앞 가벼운 회전은 누르지 않음) · 성공' `
  (($row.Result -eq 'reward') -and ($panelHolds.Count -eq 1) -and ($rowSends.Count -ge 1) -and ([double]$rowSends[0].T -ge ([double]$panelHolds[0].T + $H - $TIME_EPSILON)) -and
    ((Get-SendTurnReads -Row $row -Nth 0) -eq 'sweep,hud,panel,read')) `
  ('{0} · hold panel {1} · 첫 전송 {2} · {3}' -f $row.Result, ((@($panelHolds) | ForEach-Object { '{0:0.0}' -f $_.T }) -join ','), $(if ($rowSends.Count -gt 0) { $rowSends[0].T } else { '-' }), (Get-SendTurnReads -Row $row -Nth 0))
# T24f 시작 S 판 · 같은 회전 복구(⑦ - HUD 판독만 실패) → 무거운 회전이 패널로 보류 → 패널이 걷힘 - 같은 회전 복구는 첫 터치 가벼움을 켜지 않습니다. 시작 S 판은 처음부터
#   꺼져 있어 그 갈래의 끄기를 지워도 같지만, 켜는 쪽으로 뒤집으면 보류 뒤 가벼운 회전이 패널을 읽지 않은 채 누릅니다(등가 분류 반박 검토 11-21 에서 나온 차례)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident', 1.0, 'panel', 3.0, 'accident', 9.0, 'reward') -FailWindows @(@{ From = 0; Until = 0.1; Names = @('hud') })
$rowSends = @(Get-SendEvents $row)
$panelHolds = @(Get-RowEvents $row 'step' | Where-Object { $_.D -eq 'hold/panel' })
Check-True 'T24f 시작 S 판 같은 회전 복구 → 무거운 회전 hold panel → 패널이 걷혀도 첫 전송은 보류 간격 뒤 무거운 회전에서(그 앞 가벼운 회전은 누르지 않음) · 성공' `
  (($row.Result -eq 'reward') -and (@(Get-RowEvents $row 'hud-fail').Count -eq 1) -and ($panelHolds.Count -eq 1) -and ($rowSends.Count -ge 1) -and
    ([double]$rowSends[0].T -ge ([double]$panelHolds[0].T + $H - $TIME_EPSILON)) -and ((Get-SendTurnReads -Row $row -Nth 0) -eq 'sweep,hud,panel,read')) `
  ('{0} · HUD 판독 실패 {1} · hold panel {2} · 첫 전송 {3} · {4}' -f $row.Result, @(Get-RowEvents $row 'hud-fail').Count, ((@($panelHolds) | ForEach-Object { '{0:0.0}' -f $_.T }) -join ','),
    $(if ($rowSends.Count -gt 0) { $rowSends[0].T } else { '-' }), (Get-SendTurnReads -Row $row -Nth 0))
# T25 정상 판 첫 하단 guide → 무거운 회전 hold guide → 다음 가벼운 회전 빈 하단
$row = Invoke-RetouchRow -Timeline @(0, 'guide', 0.2, 'empty', 5.0, 'reward')
$rowSends = @(Get-SendEvents $row)
Check-True 'T25 첫 하단 guide → hold guide → 다음 가벼운 회전 빈 하단 - 그 회전 전송 0 · 첫 전송은 보류 간격 뒤 무거운 회전에서 · 성공' `
  (($row.Result -eq 'reward') -and ($rowSends.Count -ge 1) -and ([double]$rowSends[0].T -ge ($H - $TIME_EPSILON)) -and ((Get-SendTurnReads -Row $row -Nth 0) -eq 'sweep,hud,panel,read') -and
    (@(Get-RowEvents $row 'step' | Where-Object { $_.D -eq 'hold/guide' }).Count -eq 1)) ('{0} · 첫 전송 {1} · {2}' -f $row.Result, $(if ($rowSends.Count -gt 0) { $rowSends[0].T } else { '-' }), (Get-SendTurnReads -Row $row -Nth 0))
# T26 첫 전송 뒤 무거운 회전 HUD → hud-stop → 가벼운 회전 하단 3버튼
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', $B, 'hud-accident', ($B + 2), 'reward')
Check-Equal 'T26 HUD 정지 뒤 가벼운 회전이 3버튼을 봄 - 성공 · 전송 1 · 스윕 1(정지한 회전 - 그 뒤 0) · HUD 정지 [진단] 1' `
  ('{0} · 전송 {1} · 스윕 {2} · HUD 정지 줄 {3}' -f $row.Result, @(Get-SendEvents $row).Count, @(Get-RowEvents $row 'sweep').Count, @(Get-DiagLines $row $DIAG_HUD_HEAD).Count) 'reward · 전송 1 · 스윕 1 · HUD 정지 줄 1'
Check-Equal 'T26 HUD 정지 뒤 성공(전송 1 · 맹목 0) - 성공 [진단] 줄 0 (HUD 정지가 줄 조건을 넓히지 않음)' @(Get-DiagLines $row $DIAG_SUCCESS_HEAD).Count 0
# T27 시작 S 판 첫 무거운 회전 HUD 참 ∧ 하단 3버튼
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'hud-reward')
Check-Equal 'T27 시작 S 판 첫 무거운 회전 HUD 참 ∧ 하단 3버튼 - 성공(결론이 먼저) · 클릭 0 · 판정 0' ('{0} · 클릭 {1} · 판정 {2}' -f $row.Result, @(Get-RowEvents $row 'click').Count, @(Get-RowEvents $row 'step').Count) 'reward · 클릭 0 · 판정 0'
# T28 시작 S 판 스윕 참 한도 연속 → 굶김 회전
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident', 6.0, 'reward') -SweepPlan @(1..$memberSweepStreakLimit | ForEach-Object { 'sent' })
$rowSweeps = @(Get-RowEvents $row 'sweep')
$starvedGroup = $(if ($rowSweeps.Count -ge $memberSweepStreakLimit) { @(Get-TurnGroupOf -Row $row -EventIndex $rowSweeps[$memberSweepStreakLimit - 1].I) } else { @() })
Check-True ('T28 시작 S 판 스윕 참 {0}연속 - {0}번째(굶김 회전 · 무거운 상태)는 판독 · 판정 · 터치 · 대기 0 · 다음 회전이 곧바로 · 그 뒤 무거운 판독에서 전송 · 성공' -f $memberSweepStreakLimit) `
  (($rowSweeps.Count -ge ($memberSweepStreakLimit + 1)) -and ($starvedGroup.Count -gt 0) -and (@($starvedGroup | Where-Object { @('read', 'hud', 'panel', 'step', 'click', 'sleep') -contains $_.K }).Count -eq 0) -and
    ([Math]::Abs(([double]$rowSweeps[$memberSweepStreakLimit].T - [double]$rowSweeps[$memberSweepStreakLimit - 1].T) - ($SWEEP_STUB_MS / 1000.0)) -lt $TIME_EPSILON) -and
    ((Get-SendTurnReads -Row $row -Nth 0) -eq 'sweep,hud,panel,read') -and ($row.Result -eq 'reward')) ('굶김 회전 {0} · {1} · {2}' -f ((@($starvedGroup) | ForEach-Object { $_.K }) -join ','), (Get-SendTurnReads -Row $row -Nth 0), $row.Result)
$sweepTurnWant = ((0..($memberSweepStreakLimit - 1) | ForEach-Object { '{0}/{1}' -f $(if ($_ -lt ($memberSweepStreakLimit - 1)) { 'counted' } else { 'starved' }), $_ }) -join ',')
Check-Equal ('T28 스윕 회전 분류(분류/들어온 연속 수) - 연속 수는 0 에서 시작해 참마다 +1 · {0}번째가 굶김' -f $memberSweepStreakLimit) ((@(Get-RowEvents $row 'sweepturn') | ForEach-Object { $_.D }) -join ',') $sweepTurnWant
# T29 전송 1 뒤 가벼운 회전 interval 연속 (가벼운 회전 hold 는 보류 시각을 바꾸지 않음)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', ($B + 3), 'reward')
$rowSweeps = @(Get-RowEvents $row 'sweep')
Check-True 'T29 전송 1 뒤 가벼운 회전 interval 연속 - 맹목 문턱에 무거운 회전 · 거기서 재전송 · 성공' `
  (($rowSweeps.Count -ge 1) -and ([double]$rowSweeps[0].T -ge ($B - $TIME_EPSILON)) -and ([double]$rowSweeps[0].T -le ($B + 0.4 + $TIME_EPSILON)) -and (@(Get-SendEvents $row).Count -eq 2) -and ($row.Result -eq 'reward')) `
  ('첫 무거운 회전 {0} · 전송 {1} · {2}' -f $(if ($rowSweeps.Count -gt 0) { $rowSweeps[0].T } else { '-' }), @(Get-SendEvents $row).Count, $row.Result)
# T30 비용 손잡이 켬 - 무거운 회전 안의 HUD 가 due 보다 먼저
$row = Invoke-RetouchRow -HeavyCost -Timeline @(0, 'prompt', 3.4, 'hud-empty')
$rowStats = Get-RowStats $row
Check-Equal 'T30 비용 손잡이 켬 · 가벼운 회전 due → 그 무거운 회전 HUD 참 · 하단 none(전송 뒤 맹목 문턱 전) - 그 회전 hud-stop(interval 아님) · 행 전체 스윕 1 · 전송 1' `
  ('{0} · 스윕 {1} · 전송 {2} · 판정 {3}' -f $row.Result, @(Get-RowEvents $row 'sweep').Count, @(Get-SendEvents $row).Count,
    ((@(Get-RowEvents $row 'step' | Where-Object { @('hold/interval', 'hold/hud-stopped', 'heavy-next/') -notcontains $_.D }) | ForEach-Object { $_.D }) -join ',')) 'throw · 스윕 1 · 전송 1 · 판정 touch/,hud-stop/hud'
Test-TimeoutRow -Name 'T30' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker 'HUD(필드·던전 안 화면)' -Sends 1)
# T31 전환 프레임 - 무거운 회전이 자기 하단으로 due 를 다시 정함
$row = Invoke-RetouchRow -HeavyCost -Timeline @(0, 'prompt', 3.4, 'empty', 6.0, 'reward')
$firstSweep = @(Get-RowEvents $row 'sweep') | Select-Object -First 1
$heavyStepText = $(if ($null -ne $firstSweep) { ((@(Get-TurnGroupOf -Row $row -EventIndex $firstSweep.I) | Where-Object { $_.K -eq 'step' }) | ForEach-Object { $_.D }) -join ',' } else { '무거운 회전 없음' })
Check-Equal 'T31 전환 프레임(비용 손잡이 켬) - 그 무거운 회전이 자기 하단(빈 값 → none)으로 hold interval · 전송 1(버튼 전 화면 0) · [진단] 0 · 성공' `
  ('{0} · 전송 {1} · 진단 {2} · 무거운 회전 판정 {3}' -f $row.Result, @(Get-SendEvents $row).Count, @($row.Logs | Where-Object { $_.StartsWith('[진단]') }).Count, $heavyStepText) 'reward · 전송 1 · 진단 0 · 무거운 회전 판정 hold/interval'
Check-Equal 'T31 무거운 회전의 interval 보류 뒤 - 보류 간격 안에는 무거운 회전이 다시 열리지 않음(행 전체 스윕 1)' @(Get-RowEvents $row 'sweep').Count 1
# T31b 무거운 회전의 interval 보류도 보류 간격을 엽니다 - 보류 직후 가벼운 회전이 다시 due 가 돼도(전송 뒤 맹목 문턱 도달) 다음 무거운 회전은 보류 + 보류 간격 뒤
$row = Invoke-RetouchRow -HeavyCost -Timeline @(0, 'prompt', 3.4, 'empty', 20.0, 'reward')
$rowSweeps = @(Get-RowEvents $row 'sweep')
$intervalHold = @(Get-RowEvents $row 'step' | Where-Object { $_.D -eq 'hold/interval' } | Where-Object { @(Get-TurnGroupOf -Row $row -EventIndex $_.I | Where-Object { $_.K -eq 'sweep' }).Count -gt 0 }) | Select-Object -First 1
Check-True 'T31b 무거운 회전 hold interval 뒤 다음 무거운 회전 ≥ 보류 + 보류 간격(가벼운 회전이 그 전에 due 가 돼도 hold spacing) · 그 회전에서 맹목 전송 · 성공' `
  (($row.Result -eq 'reward') -and ($null -ne $intervalHold) -and ($rowSweeps.Count -ge 2) -and ([double]$rowSweeps[1].T -ge ([double]$intervalHold.T + $H - $TIME_EPSILON)) -and
    (@(Get-RowEvents $row 'step' | Where-Object { ($_.D -eq 'hold/spacing') -and ($null -ne $intervalHold) -and ($_.I -gt $intervalHold.I) }).Count -ge 1) -and (@(Get-SendEvents $row).Count -ge 2)) `
  ('{0} · 무거운 interval 보류 {1} · 스윕 {2} · 전송 {3}' -f $row.Result, $(if ($null -ne $intervalHold) { $intervalHold.T } else { '-' }), ((@($rowSweeps) | ForEach-Object { '{0:0.0}' -f $_.T }) -join ','), @(Get-SendEvents $row).Count)
# T32 비연속 스윕 참 - 유효 회전이 연속 수를 0 으로 되돌립니다(굶김은 '연속' 한도). 스윕 참 → 다음 회전 유효(전송)를 한도만큼 되풀이해도 굶김이 나오지 않습니다
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'prompt', 12.0, 'reward') -SweepPlan @('sent', '', 'sent', '', 'sent')
Check-Equal 'T32 비연속 스윕 참 3회(사이마다 유효 회전 · 전송) - 분류는 늘 counted · 들어온 연속 수 0(굶김 0) · 참 3 · 성공' `
  ('{0} · {1} · 참 {2}' -f $row.Result, ((@(Get-RowEvents $row 'sweepturn') | ForEach-Object { $_.D }) -join ','), @(Get-RowEvents $row 'sweep' | Where-Object { $_.D -ne '' }).Count) 'reward · counted/0,counted/0,counted/0 · 참 3'
# 스윕의 닫기 클릭은 클리어 화면 터치가 아닙니다 - 간격 기준점(마지막 실제 전송)을 옮기지 않아, 스윕 참 회전 바로 다음 회전이 곧바로 누릅니다(스윕이 쓴 1초 뒤)
$sweepSendGaps = @(foreach ($trueSweep in @(Get-RowEvents $row 'sweep' | Where-Object { $_.D -ne '' })) {
    $nextSend = @(Get-SendEvents $row | Where-Object { $_.I -gt $trueSweep.I }) | Select-Object -First 1
    if ($null -ne $nextSend) { '{0:0.0}' -f ([double]$nextSend.T - [double]$trueSweep.T) } else { '전송 없음' } })
Check-Equal 'T32 스윕 참 회전마다 바로 다음 회전에서 전송(스윕 시작 + 1초) - 스윕의 클릭이 터치 간격을 다시 세지 않음' ($sweepSendGaps -join ',') '1.0,1.0,1.0'
# T33 스윕 참 회전의 갈래마다 막은 신호 - 닫기 전송 · 커서 미확인(counted)만 '팝업' 으로 남고, 조작 생략(yield) · 실패 지속(freeze) · 실패 뒤 복구(recovered)는 남기지 않습니다.
#   첫 스윕 뒤로는 HUD 판독만 계속 실패(같은 회전 복구)해 유효 회전 · 전송이 0 인 채 마감하므로, 끝 문구의 이름이 첫 스윕 회전의 대입만으로 갈립니다. 갈래마다 그 회전에서
#   더 읽거나 누르지 않는 것은 공통 불변식 ② 가 봅니다
$NO_TURN_BLOCKER = '판독 실패·사용자 조작으로 누를 수 있는 회전 없음'
foreach ($sweepActionCase in @(
    @{ Name = '(가) 닫기 전송'; Item = 'sent'; Active = @(); Turn = 'counted/0'; Blocker = '팝업(스윕이 처리)' },
    @{ Name = '(나) 커서 미확인'; Item = 'cursor'; Active = @(); Turn = 'counted/0'; Blocker = '팝업(스윕이 처리)' },
    @{ Name = '(다) 조작 생략'; Item = 'user-active'; Active = @(0.5, 2.0); Turn = 'yield/0'; Blocker = $NO_TURN_BLOCKER },
    @{ Name = '(라) 스윕 도중 캡처 실패 지속'; Item = 'fail'; Active = @(); Turn = 'freeze/0'; Blocker = $NO_TURN_BLOCKER },
    @{ Name = '(마) 스윕 도중 실패 뒤 복구'; Item = 'recover'; Active = @(); Turn = 'recovered/0'; Blocker = $NO_TURN_BLOCKER })) {
  $row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident') -SweepPlan @($sweepActionCase.Item) -ActiveWindows $sweepActionCase.Active -FailWindows @(@{ From = 0.5; Until = 999; Names = @('hud') })
  $rowStats = Get-RowStats $row
  Check-Equal ('T33 {0}({1}) - 스윕 회전 분류/들어온 연속 수 · 유효 회전 0 · 전송 0' -f $sweepActionCase.Name, $sweepActionCase.Item) `
    ('{0} · 유효 {1} · 전송 {2}' -f ((@(Get-RowEvents $row 'sweepturn') | ForEach-Object { $_.D }) -join ','), $rowStats.Valid, $rowStats.Sends) ('{0} · 유효 0 · 전송 0' -f $sweepActionCase.Turn)
  Test-TimeoutRow -Name ("T33 {0} → (b) '{1}'" -f $sweepActionCase.Name, $sweepActionCase.Blocker) -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker $sweepActionCase.Blocker -Sends 0)
}
# T34 마감 회전의 판독이 캡처 실패(10초) - 실패 중에는 시간 초과를 확정하지 않고(규칙 15 ③) 복구 뒤 조정 마감에서 끝납니다. T14 는 마감보다 한참 앞의 동결이라, 판독이 실패한
#   그 회전이 마감을 보는 변이(실패 지속 회전의 continue 삭제)가 드러나지 않았습니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident') -FailWindows @(@{ From = $TOUCH_LIMIT; Until = ($TOUCH_LIMIT + 10); Names = @() })
$rowStats = Get-RowStats $row
$firstCaptureFail = @($row.Events | Where-Object { $FAIL_EVENT_KINDS -contains $_.K }) | Select-Object -First 1
Check-True 'T34 마감 회전의 판독이 캡처 실패(10초) - 실패 구간 안에서는 끝나지 않음(끝 ≥ 마감 + 10초) · 끝 시점 캡처 정상 · 실패 뒤 판정 · 클릭 0' `
  (($row.Result -eq 'throw') -and ($null -ne $firstCaptureFail) -and ([double]$firstCaptureFail.T -ge ($TOUCH_LIMIT - $TIME_EPSILON)) -and ($row.Seconds -ge ($TOUCH_LIMIT + 10 - $TIME_EPSILON)) -and
    (-not $row.FailingAtEnd) -and (@($row.Events | Where-Object { ($_.I -gt $firstCaptureFail.I) -and (($_.K -eq 'step') -or ($_.K -eq 'click')) }).Count -eq 0)) `
  ('{0} · 첫 실패 {1} · 끝 {2}초 · 끝 시점 실패 중 {3}' -f $row.Result, $(if ($null -ne $firstCaptureFail) { $firstCaptureFail.T } else { '-' }), $row.Seconds, $row.FailingAtEnd)
Test-TimeoutRow -Name 'T34' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
# T35 HUD 정지 [진단] 줄의 하단 60자 자름 - 이 줄은 서식 함수가 아니라 루프 안에서 자릅니다. 다른 HUD 행의 하단은 모두 60자보다 짧아 자름이 돌지 않았습니다(61자 경계 ·
#   자리마다 다른 글자 - 문턱 · 시작 자리 · 길이 가운데 어느 숫자가 밀려도 글자가 달라짐). 기대 꼬리는 60자를 따로 지어 적습니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', $B, 'hud-long')
$rowStats = Get-RowStats $row
$hudLines = @(Get-DiagLines $row $DIAG_HUD_HEAD)
Check-True 'T35 HUD 정지 [진단] 줄 - 하단 61자 → 앞 60자(끝 글자만 잘림)' (($hudLines.Count -eq 1) -and ([string]$hudLines[0]).EndsWith(" / 하단 '" + ($LONG_UNIT * 6) + "'")) ($hudLines -join ' | ')
Check-Equal 'T35 HUD 정지 [진단] 줄(글자) · 정지 뒤 스윕 0 · 전송 0' (Get-HudStopCheck $row) 'HUD 정지 줄 일치 True · 정지 뒤 스윕 0 · 정지 뒤 전송 0'
Test-TimeoutRow -Name 'T35' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker 'HUD(필드·던전 안 화면)' -Sends 1)
# ── 제안 변이 검토(11-21)에서 나온 행 - 줄 삭제 · 한 토큰 뒤집기로는 안 나오는 꼴(문장을 다른 갈래로 옮김 · 조건에 항을 더함 · 차례를 바꿈)이 드러나게 ──
# T36 클릭 조작 생략 3연속 - 조작 생략은 횟수 한도가 없습니다(규칙 4 - 양보를 기다렸다가 새 무거운 판독 뒤 다시 누름). 한 칸짜리 행으로는 '몇 번째에 끝' 변이가 안 보입니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt') -ClickPlan @('user-active', 'user-active', 'user-active', 'sent') -ClickYieldSeconds 1
$rowStats = Get-RowStats $row
$rowClicks = @(Get-RowEvents $row 'click')
Check-Equal 'T36 클릭 조작 생략 3연속 → 넷째 시도 전송(1초씩 양보 · 그때마다 무거운 판독 뒤) - 조기 끝 없음' `
  ('{0} · 생략 {1}' -f ((@($rowClicks | Select-Object -First 4) | ForEach-Object { '{0}@{1:0.0}' -f $_.D, $_.T }) -join ','), $rowStats.ClickYield) 'user-active@0.0,user-active@1.0,user-active@2.0,sent@3.0 · 생략 3'
Test-TimeoutRow -Name 'T36 → (a) · 마감 + 양보 3초' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
# T37 조작 양보 3회(전송 뒤 문턱 전에 끝나는 짧은 조작 셋) - ② 양보도 횟수 한도가 없고, 양보는 다음 회전을 무거운 회전으로 세우지 않습니다(전송 뒤 문턱 전에는 스윕 0 -
#   커서 대피 간격). 다른 양보 행은 조작 창이 하나뿐이고, 양보가 끝날 때 이미 문턱이 지났거나 전송 0 이라 곧바로 무거운 회전이어도 같은 사건이 나옵니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident') -ActiveWindows @(0.8, 1.4, 2.4, 3.0, 4.0, 4.6)
$rowStats = Get-RowStats $row
$sweepProblems = @(Get-SweepAfterSendProblems -Row $row)
$firstSweep = @(Get-RowEvents $row 'sweep') | Select-Object -First 1
Check-True 'T37 조작 양보 3회 - 양보 사건 3 · 조기 끝 없음 · 양보 뒤 회전은 가벼운 회전(첫 스윕 ≥ 맹목 문턱 · 전송 뒤 문구 문턱 전 스윕 0)' `
  (($rowStats.Yield -eq 3) -and (@(Get-RowEvents $row 'yield').Count -eq 3) -and ($null -ne $firstSweep) -and ([double]$firstSweep.T -ge ($B - $TIME_EPSILON)) -and ($sweepProblems.Count -eq 0)) `
  ('양보 {0} · 첫 스윕 {1} · {2}' -f $rowStats.Yield, $(if ($null -ne $firstSweep) { $firstSweep.T } else { '-' }), ($sweepProblems -join ' / '))
Test-TimeoutRow -Name 'T37 → (a) · 마감 + 양보 합' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
# T38 HUD 정지 뒤의 조작 - HUD 를 보고 터치를 끝낸 뒤에도 조작이면 양보하고 마감을 그만큼 늦춥니다(② 는 회전 종류 · 정지 여부와 무관)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', $B, 'hud-accident') -ActiveWindows @(($B + 2.0), ($B + 5.0))
$rowStats = Get-RowStats $row
$hudStopStep = @(Get-RowEvents $row 'step' | Where-Object { $_.D -eq 'hud-stop/hud' }) | Select-Object -First 1
$yieldsAfterStop = $(if ($null -ne $hudStopStep) { @(Get-RowEvents $row 'yield' | Where-Object { $_.I -gt $hudStopStep.I }).Count } else { -1 })
Check-True 'T38 HUD 정지 뒤 조작 3초 - 정지 뒤 양보 1 · 끝 ≥ 마감 + 3초(양보만큼 늦춤)' `
  (($yieldsAfterStop -eq 1) -and ($row.Result -eq 'throw') -and ($row.Seconds -ge ($TOUCH_LIMIT + 3.0 - $TIME_EPSILON))) ('정지 뒤 양보 {0} · {1} · 끝 {2}초' -f $yieldsAfterStop, $row.Result, $row.Seconds)
Test-TimeoutRow -Name 'T38' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker 'HUD(필드·던전 안 화면)' -Sends 1)
Check-Equal 'T38 조작 양보가 HUD 정지를 풀지 않음 - HUD 정지 [진단] 1줄(글자) · 정지 뒤 스윕 0 · 전송 0' (Get-HudStopCheck $row) 'HUD 정지 줄 일치 True · 정지 뒤 스윕 0 · 정지 뒤 전송 0'
# T39 캡처 실패 구간과 조작이 겹침 - 회전 순서는 ① 동결이 ② 조작 양보보다 먼저입니다: 실패 중에는 양보하지 않고 2초마다 탐침하며, 마감은 실패 구간만큼만 늦춥니다
#   (겹친 시간을 양보 누적에도 더하면 두 번 늦춰짐). 두 창을 함께 쓰는 다른 행은 실패 중인 회전 머리와 조작 창이 겹치지 않습니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident') -FailWindows @(@{ From = 5.0; Until = 15.0; Names = @() }) -ActiveWindows @(7.0, 9.0)
$rowStats = Get-RowStats $row
Check-True 'T39 캡처 실패 10초 안의 조작 2초 - 양보 0 · 탐침은 2초마다 이어짐(실패 탐침 4 이상) · 끝 = 마감 + 실패 구간' `
  ((@(Get-RowEvents $row 'yield').Count -eq 0) -and ($row.YieldSeconds -eq 0) -and (@(Get-RowEvents $row 'probe' | Where-Object { $_.D -eq 'fail' }).Count -ge 4) -and ($row.FailSeconds -ge 9.9)) `
  ('양보 {0} · 실패 탐침 {1} · 실패 {2}초 · 끝 {3}초' -f @(Get-RowEvents $row 'yield').Count, @(Get-RowEvents $row 'probe' | Where-Object { $_.D -eq 'fail' }).Count, $row.FailSeconds, $row.Seconds)
Test-TimeoutRow -Name 'T39' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
# T40 마감을 넘기는 무거운 회전의 판독이 캡처 실패 - 무거운 회전도 실패가 이어지면 마감을 보지 않고 동결로 갑니다(T34 는 가벼운 회전). 무거운 회전은 같은 순간의 가벼운 회전이
#   마감을 통과한 뒤 열리므로, 그 안에서 마감을 넘기려면 판독에 시간이 들어야 합니다(비용 손잡이 - 실기의 무거운 회전은 1.3~2.3초)
$row = Invoke-RetouchRow -StartScreen -HeavyCost -Timeline @(0, 'prompt') -SweepPlan @('cursor') -FailWindows @(@{ From = $TOUCH_LIMIT; Until = ($TOUCH_LIMIT + 10); Names = @() })
$rowStats = Get-RowStats $row
$firstCaptureFail = @($row.Events | Where-Object { $FAIL_EVENT_KINDS -contains $_.K }) | Select-Object -First 1
$failGroup = $(if ($null -ne $firstCaptureFail) { @(Get-TurnGroupOf -Row $row -EventIndex $firstCaptureFail.I) } else { @() })
Check-True 'T40 전제 - 첫 판독 실패가 무거운 회전 안(스윕 뒤) · 그 회전 머리 < 마감 ≤ 실패 시각' `
  (($failGroup.Count -gt 0) -and (@($failGroup | Where-Object { $_.K -eq 'sweep' }).Count -eq 1) -and ([double]$failGroup[0].T -lt $TOUCH_LIMIT) -and ([double]$firstCaptureFail.T -ge ($TOUCH_LIMIT - $TIME_EPSILON))) `
  ('회전 머리 {0} · 첫 실패 {1}' -f $(if ($failGroup.Count -gt 0) { $failGroup[0].T } else { '-' }), $(if ($null -ne $firstCaptureFail) { $firstCaptureFail.T } else { '-' }))
Check-True 'T40 마감을 넘긴 무거운 회전의 판독 실패(10초) - 실패 구간 안에서는 끝나지 않음(끝 ≥ 마감 + 10초) · 끝 시점 캡처 정상' `
  (($row.Result -eq 'throw') -and ($row.Seconds -ge ($TOUCH_LIMIT + 10 - $TIME_EPSILON)) -and (-not $row.FailingAtEnd)) ('{0} · 끝 {1}초 · 끝 시점 실패 중 {2}' -f $row.Result, $row.Seconds, $row.FailingAtEnd)
Test-TimeoutRow -Name 'T40' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
# T41 · T42 마감을 넘기는 스윕 참 회전 - 조작 생략(yield) · 실패 지속(freeze)은 그 회전에서 마감을 보지 않습니다(굶김 · 복구 회전만 봄). 스윕 참 갈래는 그 회전에서 시간을
#   쓰므로(닫기 시도 뒤 1초) 마감 직전에 연 무거운 회전이 마감을 넘깁니다. 계획: 첫 두 스윕이 커서 미확인(각 1초)이라 문구 박자의 무거운 회전이 마감 1초 전에 열림
$deadlineSweepPlan = @('cursor', 'cursor') + @(1..10 | ForEach-Object { '' })
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'prompt', ($TOUCH_LIMIT + 1.0), 'reward') -SweepPlan ($deadlineSweepPlan + @('user-active')) -ActiveWindows @(($TOUCH_LIMIT - 0.5), ($TOUCH_LIMIT + 2.0))
$yieldSweep = @(Get-RowEvents $row 'sweep' | Where-Object { $_.D -eq 'user-active' }) | Select-Object -First 1
Check-True 'T41 전제 - 조작 생략 스윕이 마감 전 1초 안에 시작(그 회전이 마감을 넘김)' (($null -ne $yieldSweep) -and ([double]$yieldSweep.T -ge ($TOUCH_LIMIT - 1.0 - $TIME_EPSILON)) -and ([double]$yieldSweep.T -lt $TOUCH_LIMIT)) `
  ('조작 생략 스윕 {0}' -f $(if ($null -ne $yieldSweep) { $yieldSweep.T } else { '-' }))
Check-Equal 'T41 마감을 넘긴 스윕 조작 생략 회전 - 마감을 확정하지 않고 양보 → 새 판독(3버튼) → 성공 · 끝 = 양보 끝' ('{0} · 끝 {1:0.0}초 · 양보 {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'yield').Count) `
  ('reward · 끝 {0:0.0}초 · 양보 1' -f ($TOUCH_LIMIT + 2.0))
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'prompt') -SweepPlan ($deadlineSweepPlan + @('fail-late'))
$rowStats = Get-RowStats $row
$freezeSweep = @(Get-RowEvents $row 'sweep' | Where-Object { $_.D -eq 'fail-late' }) | Select-Object -First 1
Check-True 'T42 전제 - 실패가 이어지는 스윕이 마감 전 1초 안에 시작(그 회전이 마감을 넘김)' (($null -ne $freezeSweep) -and ([double]$freezeSweep.T -ge ($TOUCH_LIMIT - 1.0 - $TIME_EPSILON)) -and ([double]$freezeSweep.T -lt $TOUCH_LIMIT)) `
  ('실패 스윕 {0}' -f $(if ($null -ne $freezeSweep) { $freezeSweep.T } else { '-' }))
Check-True 'T42 마감을 넘긴 스윕 실패 지속 회전 - 실패 중에는 끝나지 않고 동결 → 탐침 복구 뒤 조정 마감에서 끝(끝 시점 캡처 정상 · 끝 ≥ 마감 + 2초)' `
  (($row.Result -eq 'throw') -and (-not $row.FailingAtEnd) -and ($row.Seconds -ge ($TOUCH_LIMIT + 2.0 - $TIME_EPSILON)) -and (@(Get-RowEvents $row 'probe' | Where-Object { $_.D -eq 'ok' }).Count -eq 1)) `
  ('{0} · 끝 {1}초 · 끝 시점 실패 중 {2}' -f $row.Result, $row.Seconds, $row.FailingAtEnd)
Test-TimeoutRow -Name 'T42' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
# T43 같은 회전 복구 회전의 하단이 3버튼 - 복구 회전은 양성도 받지 않습니다(판정 없이 마감만 · 2초 뒤 다음 회전이 받음 - 규칙 15 ① 의 예외는 복귀 루프 · '다른 던전 가기' 뿐)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'reward') -FailWindows @(@{ From = 0; Until = 0.1; Names = @('hud') })
Check-Equal 'T43 같은 회전 복구(HUD 판독 실패) ∧ 하단 3버튼 - 그 회전은 성공으로 받지 않고 2초 뒤 회전에서 성공 · 클릭 0' `
  ('{0} · 끝 {1:0.0}초 · 클릭 {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'click').Count) 'reward · 끝 2.0초 · 클릭 0'
# T44 마감 한도 = 설정값 + 15 - 이 행만 설정값을 5 로 바꿔 돌립니다(다른 행은 모두 기본값이라 한도를 숫자로 박은 변이와 같은 시각에 끝남)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt') -TimeoutExitOverride 5
Check-True 'T44 설정값(나가기 버튼 대기) 5초 → 마감 20초(= 설정값 + 15) - 그 시각에 시간 초과 (a)' `
  (($row.Result -eq 'throw') -and ($row.Message -ceq (Get-TimeoutWantA -Sends @(Get-SendEvents $row).Count)) -and ($row.Seconds -ge (20 - $TIME_EPSILON)) -and ($row.Seconds -le (20 + 0.4 + $TIME_EPSILON))) `
  ('{0} · 끝 {1}초 · {2}' -f $row.Result, $row.Seconds, $row.Message)
# T45 전송 → 패널 보류 → 다시 전송 → 시간 초과 - 막은 신호는 실제 전송마다 비웁니다(첫 전송만이 아님). 신호를 비우는 전송이 그 판의 첫 전송인 행(T21b (1) · T21d)으로는
#   비움을 첫 전송 블록 안으로 옮긴 변이가 안 보입니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', $B, 'panel', ($B + 4), 'accident')
$rowStats = Get-RowStats $row
$lastPanelHold = @(Get-RowEvents $row 'step' | Where-Object { $_.D -eq 'hold/panel' }) | Select-Object -Last 1
Check-True 'T45 전제 - 첫 전송 뒤 hold panel · 그 뒤 다시 전송' (($null -ne $lastPanelHold) -and (@(Get-SendEvents $row | Where-Object { $_.I -lt $lastPanelHold.I }).Count -ge 1) -and (@(Get-SendEvents $row | Where-Object { $_.I -gt $lastPanelHold.I }).Count -ge 1)) `
  ('전송 {0}' -f ((@(Get-SendEvents $row) | ForEach-Object { '{0:0.0}' -f $_.T }) -join ','))
Test-TimeoutRow -Name 'T45 막은 신호(패널)를 뒤 전송이 비움 → (a)' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
# T46 마지막 전송 뒤 무거운 회전이 interval 보류로 끝난 채 시간 초과 - 'interval' 은 막은 신호가 아닙니다(화면 신호 넷만 담음). 문구가 마감 직전의 무거운 회전 도중 빈 하단으로 바뀜
$row = Invoke-RetouchRow -HeavyCost -Timeline @(0, 'prompt', ($TOUCH_LIMIT - 2.5), 'empty')
$rowStats = Get-RowStats $row
$lastHeavyStep = @(foreach ($sweepEvent in @(Get-RowEvents $row 'sweep')) { @(Get-TurnGroupOf -Row $row -EventIndex $sweepEvent.I) | Where-Object { $_.K -eq 'step' } }) | Select-Object -Last 1
Check-True 'T46 전제 - 마지막 무거운 회전의 판정 = hold interval · 그 뒤 전송 0' (($null -ne $lastHeavyStep) -and ($lastHeavyStep.D -eq 'hold/interval') -and (@(Get-SendEvents $row | Where-Object { $_.I -gt $lastHeavyStep.I }).Count -eq 0)) `
  ('마지막 무거운 회전 판정 {0}' -f $(if ($null -ne $lastHeavyStep) { '{0}@{1:0.0}' -f $lastHeavyStep.D, $lastHeavyStep.T } else { '-' }))
Test-TimeoutRow -Name "T46 interval 보류는 막은 신호가 아님 → (a)" -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
# T47 서로 다른 화면 신호 둘이 전송 없이 이어짐 - 끝 문구의 이름은 '마지막' 신호입니다(첫 신호가 남지 않음)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'member', 5.0, 'guide')
$rowStats = Get-RowStats $row
$heavyHoldKinds = @(Get-RowEvents $row 'step' | Where-Object { ($_.D -eq 'hold/exit') -or ($_.D -eq 'hold/guide') } | ForEach-Object { $_.D })
Check-True 'T47 전제 - hold exit 뒤 hold guide(전송 0)' (($heavyHoldKinds -contains 'hold/exit') -and ($heavyHoldKinds.Count -ge 2) -and ($heavyHoldKinds[-1] -eq 'hold/guide') -and ($rowStats.Sends -eq 0)) ($heavyHoldKinds -join ',')
Test-TimeoutRow -Name "T47 나가기 → 안내문 차례로 막힘 → (b) '보상 안내문'(마지막 신호)" -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker '보상 안내문' -Sends 0)
# T48 클릭이 내내 조작으로 생략된 판(전송 0) - 조작 생략은 막은 신호를 담지 않습니다(끝 문구 이름 = 누를 수 있는 회전 없음 · 커서 미확인과 뭉치지 않음). 양보는 마감을 그만큼
#   늦추므로 조정 시간이 흐르려면 무거운 회전에 시간이 들어야 합니다(비용 손잡이)
$row = Invoke-RetouchRow -HeavyCost -Timeline @(0, 'prompt') -ClickPlan @(1..100 | ForEach-Object { 'user-active' }) -ClickYieldSeconds 1
$rowStats = Get-RowStats $row
Check-True 'T48 전제 - 전송 0 · 클릭 조작 생략 10 이상 · 커서 미확인 0' (($rowStats.Sends -eq 0) -and ($rowStats.ClickYield -ge 10) -and ($rowStats.Before -eq 0)) ('전송 {0} · 생략 {1}' -f $rowStats.Sends, $rowStats.ClickYield)
Test-TimeoutRow -Name "T48 → (b) '$NO_TURN_BLOCKER' · 전송 0회" -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker $NO_TURN_BLOCKER -Sends 0)
# T49 스윕 참 갈래가 섞인 판의 연속 수 - 조작 생략 · 실패 뒤 복구 · 실패 지속은 연속 수를 올리지 않습니다(분류 함수가 돌려준 수를 그대로 씀 - 루프가 스윕 참마다 스스로 세지 않음)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident', 20.0, 'reward') -SweepPlan @('user-active', 'recover', 'fail', 'sent')
Check-Equal 'T49 스윕 참 넷(조작 생략 → 실패 뒤 복구 → 실패 지속 → 닫기 전송) - 분류/들어온 연속 수: 앞의 셋은 연속 수를 올리지 않아 넷째가 counted/0 · 성공' `
  ('{0} · {1}' -f $row.Result, ((@(Get-RowEvents $row 'sweepturn') | ForEach-Object { $_.D }) -join ',')) 'reward · yield/0,recovered/0,freeze/0,counted/0'
# T50 전송 뒤 화면 신호(패널) → 그 뒤 커서 미확인이 마감까지 - 막은 '마지막' 신호는 커서 미확인이고(전송 뒤에도 담음 · 앞 신호를 덮음), 커서 미확인은 화면 신호가 아니라 (a)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', $B, 'panel', ($B + 4), 'accident') -ClickPlan (@('sent') + @(1..100 | ForEach-Object { 'cursor' }))
$rowStats = Get-RowStats $row
$lastPanelHold = @(Get-RowEvents $row 'step' | Where-Object { $_.D -eq 'hold/panel' }) | Select-Object -Last 1
Check-True 'T50 전제 - 전송 1 · 그 뒤 hold panel · 그 뒤 커서 미확인 1 이상' (($rowStats.Sends -eq 1) -and ($null -ne $lastPanelHold) -and (@(Get-RowEvents $row 'click' | Where-Object { ($_.D -eq 'cursor') -and ($_.I -gt $lastPanelHold.I) }).Count -ge 1)) `
  ('전송 {0} · 커서 미확인 뒤 {1}' -f $rowStats.Sends, $rowStats.After)
Test-TimeoutRow -Name 'T50 패널 뒤 커서 미확인 → (a) (마지막 신호 = 커서 미확인)' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends 1)
# T51 마감을 넘기는 스윕 닫기 전송(counted) 회전 - counted 도 그 회전에서 마감을 보지 않습니다. 스윕이 닫은 뒤의 화면(3버튼)을 다음 회전이 읽어 성공(결론이 마감보다 먼저)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'prompt') -SweepPlan ($deadlineSweepPlan + @('sent:reward'))
$closeSweep = @(Get-RowEvents $row 'sweep' | Where-Object { $_.D -eq 'sent:reward' }) | Select-Object -First 1
Check-True 'T51 전제 - 닫기 전송 스윕이 마감 전 1초 안에 시작(그 회전이 마감을 넘김)' (($null -ne $closeSweep) -and ([double]$closeSweep.T -ge ($TOUCH_LIMIT - 1.0 - $TIME_EPSILON)) -and ([double]$closeSweep.T -lt $TOUCH_LIMIT)) `
  ('닫기 전송 스윕 {0}' -f $(if ($null -ne $closeSweep) { $closeSweep.T } else { '-' }))
Check-Equal 'T51 마감을 넘긴 스윕 닫기 전송 회전 - 마감을 확정하지 않고 다음 회전이 새로 읽어(3버튼) 성공' ('{0} · 끝 {1:0.0}초' -f $row.Result, $row.Seconds) ('reward · 끝 {0:0.0}초' -f [double]$TOUCH_LIMIT)
# T52 탐침 복구 직후 조작 - 회전 순서는 ② 조작 양보가 ③ 탐침 복구 뒤 회전보다 먼저입니다: 양보가 끝난 다음 회전이 복구 회전(판독 없이 2초)이고 그 뒤에야 읽습니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident') -FailWindows @(@{ From = 5.0; Until = 15.0; Names = @() }) -ActiveWindows @(15.0, 17.0)
$rowStats = Get-RowStats $row
$rowSends = @(Get-SendEvents $row)
$recoveryYield = @(Get-RowEvents $row 'yield') | Select-Object -First 1
Check-True 'T52 탐침 복구 직후 조작 2초 - 양보 1 · 양보 끝 다음 회전은 복구 회전(판독 0 - 공통 불변식 ⑧) · 재전송 = 양보 끝 + 2초' `
  ((@(Get-RowEvents $row 'yield').Count -eq 1) -and ($rowSends.Count -ge 2) -and ([Math]::Abs([double]$rowSends[1].T - 19.0) -lt $TIME_EPSILON) -and ((Get-SendTurnReads -Row $row -Nth 1) -eq 'sweep,hud,panel,read')) `
  ('양보 {0}@{1} · 둘째 전송 {2}' -f @(Get-RowEvents $row 'yield').Count, $(if ($null -ne $recoveryYield) { $recoveryYield.T } else { '-' }), $(if ($rowSends.Count -ge 2) { $rowSends[1].T } else { '-' }))
Test-TimeoutRow -Name 'T52' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
# T53 HUD 와 패널이 함께 읽힌 무거운 회전(재매칭 패널 꼴) - 판정은 hud-stop, 집계 분류는 HUD 칸입니다(분류 차례 보상 → HUD → 패널 → 하단 종류). 화면표의 다른 화면은 둘 중 하나만
#   참이라 두 칸의 차례를 바꿔도 같은 집계가 나옵니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', $B, 'hud-panel')
$rowStats = Get-RowStats $row
Check-Equal 'T53 HUD ∧ 패널이 함께 읽힌 회전 - 판정 hud-stop 1 · 집계 분류 HUD 1 · 패널 0' `
  ('hud-stop {0} · HUD {1} · 패널 {2}' -f @(Get-RowEvents $row 'step' | Where-Object { $_.D -eq 'hud-stop/hud' }).Count, $rowStats.hud, $rowStats.panel) 'hud-stop 1 · HUD 1 · 패널 0'
Test-TimeoutRow -Name 'T53' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker 'HUD(필드·던전 안 화면)' -Sends 1)
# ── 제안 변이 검토 2차(11-21)에서 나온 행 ──
# T54 이 루프에 들어오기 전에 쌓인 양보 · 캡처 실패 누적 - 마감은 들어온 뒤의 차분만 더합니다(시계가 진행을 시작할 때 기준값을 그때의 누적으로 맞춤). 다른 행은 모두 누적 0 에서
#   시작해, 기준값을 0 으로 둔 채 진행시킨 시계(앞서 쌓인 누적 전체를 마감에 더함)와 같은 시각에 끝납니다. 실기에서는 클리어 화면에 올 때 누적이 0 이 아닙니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt') -PriorYieldSeconds 50 -PriorFailSeconds 70
$rowStats = Get-RowStats $row
Check-True 'T54 들어오기 전 누적(양보 50초 · 캡처 실패 70초)이 있는 판 - 마감은 그대로(끝 = 마감 뒤 첫 회전 · 누적이 마감에 더해지지 않음)' `
  (($row.Result -eq 'throw') -and ($row.Seconds -ge ($TOUCH_LIMIT - $TIME_EPSILON)) -and ($row.Seconds -le ($TOUCH_LIMIT + 0.4 + $TIME_EPSILON)) -and ($row.YieldSeconds -eq 0) -and ($row.FailSeconds -eq 0)) `
  ('{0} · 끝 {1}초 · 이 판의 양보 {2}초 · 실패 {3}초' -f $row.Result, $row.Seconds, $row.YieldSeconds, $row.FailSeconds)
Test-TimeoutRow -Name 'T54' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
# T44b 마감 한도 = 설정값 + 15 (설정값을 기본보다 크게 - T44 는 작게) - 설정값에 상한을 둔 변이는 작은 쪽 행만으로는 안 보입니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt') -TimeoutExitOverride 30
Check-True 'T44b 설정값(나가기 버튼 대기) 30초 → 마감 45초(= 설정값 + 15) - 그 시각에 시간 초과 (a)' `
  (($row.Result -eq 'throw') -and ($row.Message -ceq (Get-TimeoutWantA -Sends @(Get-SendEvents $row).Count)) -and ($row.Seconds -ge (45 - $TIME_EPSILON)) -and ($row.Seconds -le (45 + 0.4 + $TIME_EPSILON))) `
  ('{0} · 끝 {1}초 · {2}' -f $row.Result, $row.Seconds, $row.Message)
# T22e 첫 전송은 맹목 · 뒤 전송은 문구 - 성공 [진단] 줄의 '첫 전송 문구' 는 첫 전송 때의 값입니다(뒤 전송이 문구로 읽혀도 '읽힘' 으로 바뀌지 않음 - 사고 꼴 재현 판을 세는 칸)
$row = Invoke-RetouchRow -Timeline @(0, 'accident', 1.0, 'prompt', 8.0, 'reward')
$rowStats = Get-RowStats $row
Check-Equal 'T22e 첫 전송 맹목(깨진 문구) → 뒤 전송은 문구 → 3버튼 - 성공 [진단] 줄(글자): 문구 안 읽힘 1 · 첫 전송 문구 안 읽힘' (@(Get-DiagLines $row $DIAG_SUCCESS_HEAD) -join ' | ') `
  $(if (($rowStats.Sends -ge 2) -and ($rowStats.Blind -eq 1) -and (-not $rowStats.FirstReadable)) { Get-SuccessDiagWant -Row $row -Stats $rowStats } else { '전제(전송 2 이상 · 맹목 1 · 첫 전송 문구 안 읽힘) 아님' })
# T26b HUD 정지 뒤의 관측 박자 - 정지 뒤에도 400ms 마다 하단을 봅니다(3버튼이 정지 0.8초 뒤에 오면 그 회전에 성공). T26 은 3버튼이 정지 2초 뒤라 2초 박자여도 같은 시각
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', $B, 'hud-accident', ($B + 0.8), 'reward')
Check-Equal 'T26b HUD 정지 0.8초 뒤 3버튼 - 그 시각에 성공(정지 뒤 관측 박자 400ms)' ('{0} · 끝 {1:0.0}초' -f $row.Result, $row.Seconds) ('reward · 끝 {0:0.0}초' -f ($B + 0.8))
# T55 전송 뒤 스윕 참이 마감까지 - 전송이 있은 뒤에도 팝업은 막은 신호로 남습니다 → (b) 팝업 · 전송 1회 (전송 0 인 행만으로는 '전송 0 일 때만 담음' 이 안 보임)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident') -SweepPlan @(1..100 | ForEach-Object { 'sent' })
$rowStats = Get-RowStats $row
Test-TimeoutRow -Name "T55 전송 1 → 그 뒤 스윕 참이 마감까지 → (b) '팝업(스윕이 처리)' · 전송 1회" -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker '팝업(스윕이 처리)' -Sends 1)
# T56 화면 신호(하단 나가기) 뒤 스윕 참이 마감까지 - 팝업이 앞 신호를 덮습니다(마지막 신호)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'member') -SweepPlan (@('') + @(1..100 | ForEach-Object { 'sent' }))
$rowStats = Get-RowStats $row
Check-True 'T56 전제 - hold exit 1 이상 · 그 뒤 스윕 참' ((@(Get-RowEvents $row 'step' | Where-Object { $_.D -eq 'hold/exit' }).Count -ge 1) -and ($rowStats.Sweep -ge 1) -and ($rowStats.Sends -eq 0)) ('스윕 참 {0}' -f $rowStats.Sweep)
Test-TimeoutRow -Name "T56 나가기 보류 → 그 뒤 스윕 참이 마감까지 → (b) '팝업(스윕이 처리)'(마지막 신호)" -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker '팝업(스윕이 처리)' -Sends 0)
# T57 화면 신호(하단 나가기)가 걷힌 뒤 클릭이 내내 조작으로 생략 - 조작 생략은 막은 신호를 비우지도 않습니다(비우는 것은 실제 전송뿐). T48 은 앞 신호가 없어 비워도 같은 이름
$row = Invoke-RetouchRow -StartScreen -HeavyCost -Timeline @(0, 'member', 2.0, 'accident') -ClickPlan @(1..100 | ForEach-Object { 'user-active' }) -ClickYieldSeconds 1
$rowStats = Get-RowStats $row
Check-True 'T57 전제 - hold exit 1 · 그 뒤 클릭 조작 생략 10 이상 · 전송 0' ((@(Get-RowEvents $row 'step' | Where-Object { $_.D -eq 'hold/exit' }).Count -eq 1) -and ($rowStats.ClickYield -ge 10) -and ($rowStats.Sends -eq 0)) ('생략 {0}' -f $rowStats.ClickYield)
Test-TimeoutRow -Name "T57 나가기 보류 → 그 뒤 클릭 조작 생략만 → (b) 하단 '나가기'(조작 생략이 신호를 지우지 않음)" -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker "하단 '나가기'" -Sends 0)
# T58 래치 오탐 꼴(HUD 가 보이는 화면의 하단이 클리어 문구로 읽힘) - 문구가 읽혀도 HUD 면 판 단위로 멈추고, 그 뒤 문구가 계속 읽혀도 정지는 풀리지 않으며, 집계 분류는
#   HUD 칸입니다(분류 차례 HUD 가 문구 읽힘보다 먼저). 다른 HUD 화면은 하단이 문구가 아니라 '문구면 예외' 를 둔 변이들이 안 보입니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', $R, 'hud-prompt', ($R + 1.0), 'prompt')
$rowStats = Get-RowStats $row
$hudStopSteps = @(Get-RowEvents $row 'step' | Where-Object { $_.D -eq 'hud-stop/hud' })
$afterHudStop = $(if ($hudStopSteps.Count -gt 0) { @($row.Events | Where-Object { $_.I -gt $hudStopSteps[0].I }) } else { @() })
Check-Equal 'T58 HUD ∧ 하단 문구 - hud-stop 1 · 그 뒤 전송 0 · 스윕 0(문구가 계속 읽혀도 정지 유지) · 멈춤 [진단] 1줄 · 집계 분류 HUD 1' `
  ('hud-stop {0} · 뒤 전송 {1} · 뒤 스윕 {2} · 멈춤 줄 {3} · HUD {4}' -f $hudStopSteps.Count, @($afterHudStop | Where-Object { $_.K -eq 'click' }).Count, @($afterHudStop | Where-Object { $_.K -eq 'sweep' }).Count,
    @(Get-DiagLines $row $DIAG_HUD_HEAD).Count, $rowStats.hud) 'hud-stop 1 · 뒤 전송 0 · 뒤 스윕 0 · 멈춤 줄 1 · HUD 1'
Test-TimeoutRow -Name 'T58' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker 'HUD(필드·던전 안 화면)' -Sends 1)
# T59 전송 직후의 짧은 동결(2초) - 재터치 간격은 벽시계입니다(동결 길이만큼 기준점을 미루지 않음 - 전송 뒤 맹목 문턱이 차는 첫 회전에서 다시 확인). T14 는 동결이 문턱보다 길어
#   복구 직후 이미 due 라, 기준점을 실패 길이만큼 미룬 변이와 같은 시각에 누릅니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident') -FailWindows @(@{ From = 0.4; Until = 2.4; Names = @() })
$rowSends = @(Get-SendEvents $row)
Check-True 'T59 전송 0.4초 뒤 2초 동결 - 둘째 전송은 첫 전송 뒤 맹목 문턱(벽시계) ~ +0.4초 · 무거운 판독 뒤' `
  (($rowSends.Count -ge 2) -and (([double]$rowSends[1].T - [double]$rowSends[0].T) -ge ($B - $TIME_EPSILON)) -and (([double]$rowSends[1].T - [double]$rowSends[0].T) -le ($B + 0.4 + $TIME_EPSILON)) -and
    ((Get-SendTurnReads -Row $row -Nth 1) -eq 'sweep,hud,panel,read') -and ($row.FailSeconds -ge 1.9)) `
  ('전송 {0} · 실패 {1}초' -f ((@($rowSends | Select-Object -First 3) | ForEach-Object { '{0:0.0}' -f $_.T }) -join ','), $row.FailSeconds)
# T60 스윕 참 갈래가 섞인 판의 연속 수(반대쪽) - 조작 생략 · 실패가 끼어도 연속 수는 0 으로 돌아가지 않습니다(유효 회전만 되돌림). 닫히지 않는 팝업 위에서 조작이 섞여도
#   굶김(마감을 보는 회전)에 닿습니다
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident', 20.0, 'reward') -SweepPlan @('cursor', 'cursor', 'user-active', 'cursor')
Check-Equal 'T60 스윕 참 넷(커서 미확인 둘 → 조작 생략 → 커서 미확인) - 조작 생략은 연속 수를 그대로 둬 넷째가 굶김(starved/2) · 성공' `
  ('{0} · {1}' -f $row.Result, ((@(Get-RowEvents $row 'sweepturn') | ForEach-Object { $_.D }) -join ',')) 'reward · counted/0,counted/1,yield/2,starved/2'
# T61 스윕 참 사이에 조작 양보가 낀 판의 연속 수 - ② 양보는 연속 수를 되돌리지 않습니다(되돌리는 것은 유효 회전뿐). 닫히지 않는 팝업 위에서 조작이 한 번씩 끼어도 굶김에 닿음
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident', 20.0, 'reward') -SweepPlan @('sent', 'sent', 'sent') -ActiveWindows @(1.5, 3.0)
Check-Equal 'T61 스윕 참 셋(둘째와 셋째 사이 회전 머리에 조작 양보) - 양보 1 · 분류/들어온 연속 수 counted/0,counted/1,starved/2 · 성공' `
  ('{0} · 양보 {1} · {2}' -f $row.Result, @(Get-RowEvents $row 'yield').Count, ((@(Get-RowEvents $row 'sweepturn') | ForEach-Object { $_.D }) -join ',')) 'reward · 양보 1 · counted/0,counted/1,starved/2'
# T62 시작 S 판 첫 무거운 회전이 HUD ∧ 하단 '나가기' - 전송 0 인 채 판 단위 멈춤(그림 없는 PC 에도 남는 '전송 0 ∧ HUD' 행). 집계 분류는 HUD 칸(정지 낱말 칸보다 먼저)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'hud-member')
$rowStats = Get-RowStats $row
Check-Equal 'T62 시작 S 판 HUD ∧ 하단 나가기 - HUD 정지 줄(전송 0) · 정지 뒤 스윕 0 · 전송 0 · 집계 분류 HUD 1 · 정지 낱말 N − 1' `
  ('{0} · HUD {1} · 정지 낱말 {2}' -f (Get-HudStopCheck $row), $rowStats.hud, $rowStats.stopword) ('HUD 정지 줄 일치 True · 정지 뒤 스윕 0 · 정지 뒤 전송 0 · HUD 1 · 정지 낱말 {0}' -f ($rowStats.Valid - 1))
Test-TimeoutRow -Name 'T62' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker 'HUD(필드·던전 안 화면)' -Sends 0)
# T63 HUD 정지 뒤의 동결(4초) - 동결 · 탐침 복구는 HUD 정지를 풀지 않고, 복구 회전 · 실패 회전의 규칙도 정지 뒤에 그대로입니다(공통 불변식 ⑧ · ⑬)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', $B, 'hud-accident') -FailWindows @(@{ From = ($B + 2.0); Until = ($B + 6.0); Names = @() })
$rowStats = Get-RowStats $row
Check-Equal 'T63 HUD 정지 뒤 동결 4초 → 탐침 복구 - HUD 정지 줄 1 · 정지 뒤 스윕 0 · 전송 0 · 탐침 복구 1' ('{0} · 탐침 복구 {1}' -f (Get-HudStopCheck $row), $rowStats.Recovered) 'HUD 정지 줄 일치 True · 정지 뒤 스윕 0 · 정지 뒤 전송 0 · 탐침 복구 1'
Test-TimeoutRow -Name 'T63' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker 'HUD(필드·던전 안 화면)' -Sends 1)
# T64 스윕 참 사이에 실패 지속 · 실패 뒤 복구가 낀 판의 연속 수 - 동결 · 복구 회전도 연속 수를 되돌리지 않습니다(T60 의 조작 생략과 같은 계약의 나머지 두 갈래)
foreach ($streakCase in @(@{ Item = 'fail'; Turn = 'freeze/2' }, @{ Item = 'recover'; Turn = 'recovered/2' })) {
  $row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident', 30.0, 'reward') -SweepPlan @('cursor', 'cursor', $streakCase.Item, 'cursor')
  Check-Equal ('T64 스윕 참 넷(커서 미확인 둘 → {0} → 커서 미확인) - 연속 수가 그대로라 넷째가 굶김(starved/2) · 성공' -f $streakCase.Item) `
    ('{0} · {1}' -f $row.Result, ((@(Get-RowEvents $row 'sweepturn') | ForEach-Object { $_.D }) -join ',')) ('reward · counted/0,counted/1,{0},starved/2' -f $streakCase.Turn)
}
# T65 무거운 회전의 클릭이 조작으로 생략된 뒤 하단이 빈 값으로 바뀜(전송 뒤 맹목 문턱 전) - 조작 생략은 간격 기준점을 지우지 않습니다: 양보 뒤 무거운 회전은 hold interval 이고
#   다시 누르는 것은 전송 뒤 맹목 문턱 · 보류 간격이 모두 찬 뒤입니다. T12 는 양보 뒤 이미 due 라 기준점을 지워도 같은 사건이 나옵니다
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 3.5, 'empty', 20.0, 'reward') -ClickPlan @('sent', 'user-active', 'sent') -ClickYieldSeconds 1
$rowClicks = @(Get-RowEvents $row 'click')
$skipClick = @($rowClicks | Where-Object { $_.D -eq 'user-active' }) | Select-Object -First 1
$afterSkipStep = $(if ($null -ne $skipClick) { @($row.Events | Where-Object { ($_.K -eq 'step') -and ($_.I -gt $skipClick.I) }) | Select-Object -First 1 } else { $null })
Check-True 'T65 클릭 조작 생략 뒤 빈 하단(전송 뒤 맹목 문턱 전) - 양보 뒤 무거운 회전은 hold interval · 다음 전송은 첫 전송 뒤 맹목 문턱 이후 · 성공' `
  (($row.Result -eq 'reward') -and ($rowClicks.Count -ge 3) -and ($rowClicks[1].D -eq 'user-active') -and ($null -ne $afterSkipStep) -and ($afterSkipStep.D -eq 'hold/interval') -and
    ($rowClicks[2].D -eq 'sent') -and (([double]$rowClicks[2].T - [double]$rowClicks[0].T) -ge ($B - $TIME_EPSILON))) `
  ('{0} · 클릭 {1} · 생략 뒤 첫 판정 {2}' -f $row.Result, ((@($rowClicks | Select-Object -First 3) | ForEach-Object { '{0}@{1:0.0}' -f $_.D, $_.T }) -join ','), $(if ($null -ne $afterSkipStep) { $afterSkipStep.D } else { '-' }))
# T66 마감 회전의 하단이 그 앞 회전과 다름 - 시간 초과 집계의 '마지막 하단' 은 마감 회전(유효 회전)의 하단입니다(마감 판정보다 먼저 적음)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', ($TOUCH_LIMIT + 0.1), 'empty')
$rowStats = Get-RowStats $row
$rowReads = @(Get-RowEvents $row 'read')
Check-True 'T66 전제 - 마지막 판독(마감 회전)은 빈 하단 · 그 앞 판독은 사고 판독문' (($rowReads.Count -ge 2) -and ([string]$rowReads[-1].D -eq '') -and ([string]$rowReads[-2].D -ceq $BOTTOM_ACCIDENT) -and ([double]$rowReads[-1].T -ge ($TOUCH_LIMIT - $TIME_EPSILON))) `
  ('판독 {0}' -f $rowReads.Count)
Test-TimeoutRow -Name 'T66 마감 회전의 하단(빈 값)이 집계의 마지막 하단 → (a)' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantA -Sends $rowStats.Sends)
# T67 시작 S 판 패널 ∧ 하단 문구 - 문구가 읽혀도 패널이면 누르지 않고, 집계 분류는 패널 칸입니다(무거운 회전 - 가벼운 회전은 패널을 읽지 않아 문구 읽힘 칸)
$row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'panel-prompt')
$rowStats = Get-RowStats $row
Check-Equal 'T67 패널 ∧ 하단 문구 - 전송 0 · 무거운 회전은 늘 hold panel · 집계 분류 패널 = 무거운 회전 수 · 문구 읽힘 = 나머지' `
  ('전송 {0} · 판정 {1} · 패널 {2} · 문구 읽힘 {3}' -f $rowStats.Sends, ((@(foreach ($sweepEvent in @(Get-RowEvents $row 'sweep')) { @(Get-TurnGroupOf -Row $row -EventIndex $sweepEvent.I) | Where-Object { $_.K -eq 'step' } | ForEach-Object { $_.D } }) | Sort-Object -Unique) -join ','),
    $rowStats.panel, $rowStats.prompt) ('전송 0 · 판정 hold/panel · 패널 {0} · 문구 읽힘 {1}' -f $rowStats.Heavy, ($rowStats.Valid - $rowStats.Heavy))
Test-TimeoutRow -Name "T67 → (b) '재매칭·준비 패널' · 전송 0회" -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker '재매칭·준비 패널' -Sends 0)
# T68 HUD · 패널 판독의 창 좌표 throw(공용 판독 문구) → 받음 → 다음 회전 동결 → 복구 뒤 계속 (T18 은 하단 · 스윕 경로만)
foreach ($throwName in @('hud', 'panel')) {
  $row = Invoke-RetouchRow -StartScreen -Timeline @(0, 'accident', 8.0, 'reward') -FailWindows @(
    @{ From = 0; Until = 0.5; Names = @($throwName); Cause = 'gameWindowGone'; Throw = $WINDOW_MESSAGES[0] }, @{ From = 0; Until = 1.0; Names = @('probe'); Cause = 'gameWindowGone' })
  Check-True ('T68 {0} 판독 경로 창 좌표 throw → 받음 → 다음 회전 동결 → 복구 뒤 계속 · 성공' -f $throwName) `
    (($row.Result -eq 'reward') -and (@(Get-RowEvents $row ($throwName + '-fail')).Count -eq 1) -and (@(Get-RowEvents $row 'freeze').Count -ge 1) -and (@(Get-SendEvents $row).Count -ge 1)) ('{0} · {1}' -f $row.Result, $row.Message)
}
# T69 전면화 · 클릭에 시간이 드는 판(클릭 비용 손잡이 - 전면화 0.5초 · 클릭 0.4초) - 간격 기준점은 '클릭이 끝난 시각' 입니다: 재터치마다 다음 무거운 회전 시작 − 직전 전송
#   (끝난 시각) ∈ [문구 문턱, +0.4]. 다른 행은 전면화 · 클릭이 0초라 기준점을 판정 시각(전면화 앞)으로 적어도 같은 시각표가 나옵니다
$row = Invoke-RetouchRow -ClickCost -Timeline @(0, 'prompt', 14.0, 'reward')
$timingProblems = @(Get-RetouchTimingProblems -Row $row -Threshold $R)
$rowSends = @(Get-SendEvents $row)
Check-True 'T69 클릭 비용 0.9초 - 첫 전송(끝난 시각) 0.9초 · 재터치 2회 이상 · 재터치마다 무거운 회전 시작 − 직전 전송(끝난 시각) ∈ [문구 문턱, +0.4] · 성공' `
  (($row.Result -eq 'reward') -and ($rowSends.Count -ge 3) -and ([Math]::Abs([double]$rowSends[0].T - 0.9) -lt $TIME_EPSILON) -and ($timingProblems.Count -eq 0)) `
  ('{0} · 전송 {1} · {2}' -f $row.Result, ((@($rowSends) | ForEach-Object { '{0:0.0}' -f $_.T }) -join ','), ($timingProblems -join ' / '))
# T70 HUD 정지 [진단] 줄의 하단에 중괄호 - 루프 안에서 잇는 줄도 판독문을 서식 연산자에 넣지 않습니다(깨진 판독의 '{' · '}' 에 예외 없이 그대로 적음)
$row = Invoke-RetouchRow -Timeline @(0, 'prompt', 0.2, 'accident', $B, 'hud-brace')
$rowStats = Get-RowStats $row
$hudLines = @(Get-DiagLines $row $DIAG_HUD_HEAD)
Check-True 'T70 HUD 정지 [진단] 줄 - 하단 판독문의 중괄호를 그대로 적음' (($hudLines.Count -eq 1) -and ([string]$hudLines[0]).EndsWith(" / 하단 '" + $BOTTOM_BRACE + "'")) ($hudLines -join ' | ')
Test-TimeoutRow -Name 'T70 (집계 줄의 마지막 하단에도 중괄호)' -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker 'HUD(필드·던전 안 화면)' -Sends 1)
# T71 전송 뒤 스윕이 팝업을 닫음(counted) → 빈 하단이라 맹목 문턱 전의 무거운 회전은 hold interval → 그 뒤 클릭이 내내 조작으로 생략된 채 시간 초과 - interval 보류는 막은
#   신호를 담지도 비우지도 않습니다(비우는 것은 실제 전송뿐): 끝 문구는 (b) 팝업. T46 은 앞 신호가 없고 T55 는 뒤에 interval 이 없어, 'interval 이 앞 신호를 비우는' 꼴이 안 보입니다
#   (보강분 리뷰 11-21 지적). 조작 생략은 양보만큼 마감을 늦추므로 조정 시간이 흐르게 클릭 비용 손잡이를 켭니다
$row = Invoke-RetouchRow -ClickCost -Timeline @(0, 'prompt') -SweepPlan @('sent:empty') -ClickPlan (@('sent') + @(1..100 | ForEach-Object { 'user-active' })) -ClickYieldSeconds 1
$rowStats = Get-RowStats $row
$closeSweep = @(Get-RowEvents $row 'sweep' | Where-Object { $_.D -eq 'sent:empty' }) | Select-Object -First 1
$afterCloseStep = $(if ($null -ne $closeSweep) { @($row.Events | Where-Object { ($_.K -eq 'step') -and ($_.I -gt $closeSweep.I) }) | Select-Object -First 1 } else { $null })
Check-Equal 'T71 전제 - 전송 1 → 스윕 닫기 전송(counted/0) → 그 뒤 첫 판정 = hold interval(무거운 회전) → 클릭 조작 생략 10 이상' `
  ('전송 {0} · {1} · {2} · 생략 10 이상 {3}' -f $rowStats.Sends, ((@(Get-RowEvents $row 'sweepturn') | ForEach-Object { $_.D }) -join ','), $(if ($null -ne $afterCloseStep) { $afterCloseStep.D } else { '-' }), ($rowStats.ClickYield -ge 10)) `
  '전송 1 · counted/0 · hold/interval · 생략 10 이상 True'
Test-TimeoutRow -Name "T71 팝업 → interval 보류 → 조작 생략만 → (b) '팝업(스윕이 처리)' · 전송 1회(interval 이 앞 신호를 비우지 않음)" -Row $row -Stats $rowStats -WantMessage (Get-TimeoutWantB -Blocker '팝업(스윕이 처리)' -Sends 1)
# §3 공통 불변식 - 위 모든 행(옛 헬퍼 재현 제외)에서 행 실행 함수가 모은 위반 (하니스 공통부 Add-RowInvariantProblems)
Check-True '§3 공통 불변식 - 양보 · 스윕 참 · 동결 회전에서 더 하지 않음 · 클릭 앞 전면화 · 끝 시점 캡처 정상 · 대기 길이 400 · 2000ms (모든 행 · 위반 0)' `
  (($script:invariantRowCount -gt 0) -and ($script:invariantProblems.Count -eq 0)) (('검사한 행 {0} · ' -f $script:invariantRowCount) + ((@($script:invariantProblems) | Select-Object -First 5) -join ' / '))

# ── §4 배선 (주석 뺀 사본 · AST) ──
function Get-NodeCode {
  # 노드의 주석 뺀 글자 (공백을 하나로 모음 - 줄바꿈 · 들여쓰기에 흔들리지 않게)
  param($Node)
  return (((Remove-SourceComments -Text $Node.Extent.Text) -replace '\s+', ' ').Trim())
}
function Get-AndLeaves {
  # -and 로 이은 식의 잎 (괄호 무관). 열거용 반환 - 호출부 @()
  param($Node)
  $innerNode = Get-InnerExpression $Node
  if (($innerNode -is [System.Management.Automation.Language.BinaryExpressionAst]) -and ($innerNode.Operator -eq [System.Management.Automation.Language.TokenKind]::And)) {
    return @(@(Get-AndLeaves $innerNode.Left) + @(Get-AndLeaves $innerNode.Right))
  }
  return @($innerNode)
}
function Get-ParameterArgumentCode {
  # 명령 호출에서 그 매개변수의 값 글자 (콜론 꼴 · 띄어 쓴 꼴 - 없으면 '(없음)', 값 없는 스위치면 '(스위치)')
  param($Command, [string]$Name)
  $commandElements = @($Command.CommandElements)
  for ($elementIndex = 1; $elementIndex -lt $commandElements.Count; $elementIndex++) {
    $element = $commandElements[$elementIndex]
    if (($element -is [System.Management.Automation.Language.CommandParameterAst]) -and ($element.ParameterName -eq $Name)) {
      if ($null -ne $element.Argument) { return (Get-NodeCode $element.Argument) }
      if (($elementIndex + 1 -lt $commandElements.Count) -and (-not ($commandElements[$elementIndex + 1] -is [System.Management.Automation.Language.CommandParameterAst]))) { return (Get-NodeCode $commandElements[$elementIndex + 1]) }
      return '(스위치)'
    }
  }
  return '(없음)'
}
function Test-AstWithin {
  # 노드가 다른 노드 안에 있는지 (부모 사슬)
  param($Node, $Container)
  for ($parentNode = $Node.Parent; $null -ne $parentNode; $parentNode = $parentNode.Parent) { if ([object]::ReferenceEquals($parentNode, $Container)) { return $true } }
  return $false
}
function Get-RetouchCommands {
  param([string]$Name)
  return @($retouchAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq $Name) }, $true))
}
$retouchAst = $functionAsts['Invoke-AbyssClearRetouch']
$retouchLoops = @($retouchAst.Body.FindAll({ param($node) $node -is [System.Management.Automation.Language.WhileStatementAst] }, $true))
$retouchLoop = $(if ($retouchLoops.Count -eq 1) { $retouchLoops[0] } else { $null })
Check-Equal '§4 준비: 새 루프 안 while 1' $retouchLoops.Count 1
# W1 본류 정상 판 if 전체 글자 - 본류 try(최상위 try 중 '$game = Get-GameProcess' 를 품은 것) 몸통의 ⓪ 판단값 비움 바로 앞 문장 (같은 조건의 if 가 셋이라 조건 글자로 고르지 않음)
$mainTries = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.TryStatementAst]) -and $_.Body.Extent.Text.Contains('$game = Get-GameProcess') })
$mainBody = $(if ($mainTries.Count -eq 1) { @($mainTries[0].Body.Statements) } else { @() })
$zeroIndex = -1
for ($statementIndex = 0; $statementIndex -lt $mainBody.Count; $statementIndex++) { if ((Get-NodeCode $mainBody[$statementIndex]) -ceq "`$script:abyssRetryTimeVerdict = ''") { $zeroIndex = $statementIndex; break } }
Check-Equal 'W1 본류 정상 판 if 전체 글자 = 새 함수 호출 + 나가기 감지 줄 (본류 try 1 · ⓪ 바로 앞 문장)' `
  ('본류 try {0} · {1}' -f $mainTries.Count, $(if ($zeroIndex -ge 1) { Get-NodeCode $mainBody[$zeroIndex - 1] } else { '(⓪ 없음)' })) `
  ("본류 try 1 · if (`$clearOutcome -eq 'clear') { Invoke-AbyssClearRetouch -Game `$game Write-RunLog '[어비스] 나가기 버튼 감지' }")
# W2 시작 S 갈래 본문 앞머리 글자 - 21380 줄은 추론 재입장 갈래의 첫 문장으로 옮김(복사 아님) · else = 새 함수 -StartScreen
$startIfs = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ($node.Clauses[0].Item1.Extent.Text -eq '$startClearDetected') -and
      $node.Extent.Text.Contains('클리어 화면 감지 - 마무리부터 진행') }, $true))
$W2_HEAD = "{ Write-RunLog '[어비스] 시작: 클리어 화면 감지 - 마무리부터 진행' if (([string]`$script:handoff.Role -eq 'next') -and ([string]`$script:handoff.ReenteredBy -eq 'prompt-timeout')) { Write-RunLog '[어비스] 클리어 화면 터치' Complete-AbyssPromptTimeoutClearTouch -Game `$game } else { Invoke-AbyssClearRetouch -Game `$game -StartScreen } Write-RunLog '[어비스] 나가기 버튼 감지'"
$startBodyCode = $(if ($startIfs.Count -eq 1) { Get-NodeCode $startIfs[0].Clauses[0].Item2 } else { "(S 갈래 if $($startIfs.Count)개)" })
Check-True 'W2 시작 S 갈래 본문 앞머리 = 시작 줄 → 추론 재입장 갈래(터치 줄 → 전용 루프) / else 새 함수 -StartScreen → 나가기 감지 줄' `
  ($startBodyCode.StartsWith($W2_HEAD, [StringComparison]::Ordinal)) $startBodyCode.Substring(0, [Math]::Min(400, $startBodyCode.Length))
# W3 호출 2곳 · 둘 다 최상위
$retouchCalls = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Invoke-AbyssClearRetouch') }, $true))
Check-Equal 'W3 Invoke-AbyssClearRetouch 호출 2곳 · 함수 안 0' ('{0} · 함수 안 {1}' -f $retouchCalls.Count, @($retouchCalls | Where-Object { Test-AstInsideFunction $_ }).Count) '2 · 함수 안 0'
# W4 함수 안 차례: ⑨ 결론 → ⑩ 마감 → 판정 함수 호출(1) → ⑪ 전면화(1) → 클릭(1). 전면화가 빠지면 실제 클릭 함수는 절대 좌표 입력만 보내 앞에 있는 다른 창을 누릅니다
$rewardIfs = @($retouchAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ((Get-NodeCode $node.Clauses[0].Item1) -ceq "`$bottomKind -eq 'reward'") -and
      ((Get-NodeCode $node.Clauses[0].Item2) -ceq "{ `$touchResult = 'reward' break }") }, $true))   # 진단 분류 식의 같은 조건은 본문으로 거름
$deadlineIfs = @($retouchAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ((Get-NodeCode $node.Clauses[0].Item1) -ceq 'Test-AbyssMemberClockExpired -Clock $touchClock') }, $true))
$resolveCalls = @(Get-RetouchCommands 'Resolve-AbyssClearRetouchStep')
$focusCalls = @(Get-RetouchCommands 'Focus-Game')
$clickCalls = @(Get-RetouchCommands 'Click-GamePoint')
$orderOk = ($rewardIfs.Count -eq 1) -and ($deadlineIfs.Count -eq 1) -and ($resolveCalls.Count -eq 1) -and ($focusCalls.Count -eq 1) -and ($clickCalls.Count -eq 1) -and
  ($rewardIfs[0].Extent.StartOffset -lt $deadlineIfs[0].Extent.StartOffset) -and ($deadlineIfs[0].Extent.StartOffset -lt $resolveCalls[0].Extent.StartOffset) -and
  ($resolveCalls[0].Extent.StartOffset -lt $focusCalls[0].Extent.StartOffset) -and ($focusCalls[0].Extent.StartOffset -lt $clickCalls[0].Extent.StartOffset)
Check-True 'W4 함수 안 차례 ⑨ 결론 → ⑩ 마감 → Resolve-AbyssClearRetouchStep(1곳 - 루프의 판정은 모두 여기를 거침) → ⑪ 전면화(1곳) → 클릭(1곳)' $orderOk `
  ('결론 {0} · 마감 {1} · 판정 {2} · 전면화 {3} · 클릭 {4}' -f $rewardIfs.Count, $deadlineIfs.Count, $resolveCalls.Count, $focusCalls.Count, $clickCalls.Count)
# 터치 갈래 = ⑪ 의 if/elseif 사슬에서 조건이 $step.Action -eq 'touch' 인 절. 그 본문의 첫 세 문장 = 메타 비움 → 전면화 → 클릭(클리어 중앙) - 같은 갈래 · 이 차례 · 사이에 다른 문장 없음
$touchClauses = @(foreach ($ifNode in @($retouchAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.IfStatementAst] }, $true))) {
    foreach ($ifClause in $ifNode.Clauses) { if ((Get-NodeCode $ifClause.Item1) -ceq "`$step.Action -eq 'touch'") { $ifClause } } })
$touchHeadCodes = $(if ($touchClauses.Count -eq 1) { (@($touchClauses[0].Item2.Statements | Select-Object -First 3) | ForEach-Object { Get-NodeCode $_ }) -join ' | ' } else { "(터치 갈래 $($touchClauses.Count)개)" })
Check-Equal 'W4 터치 갈래 본문의 첫 세 문장 = 메타 비움 → 전면화 → 클릭(클리어 중앙)' $touchHeadCodes `
  "`$script:lastClickSkipReason = '' | Focus-Game -Game `$Game | Click-GamePoint -Game `$Game -ReferenceX `$ptClearCenter[0] -ReferenceY `$ptClearCenter[1]"
# W5 메타 비움 2곳과 그 자리 - 서두(while 직접 자식 · $turnSerial 대입 뒤 · 동결 if 앞) · 클릭 직전(터치 갈래의 첫 문장 = 전면화 앞 - 위 W4 의 세 문장). 개수만 세면
#   서두 비움을 동결 블록 뒤로 · 클릭 직전 비움을 전면화 뒤로 옮겨도 통과합니다
$skipResets = @($retouchAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ((Get-NodeCode $node) -ceq "`$script:lastClickSkipReason = ''") }, $true))
$loopStatements = $(if ($null -ne $retouchLoop) { @($retouchLoop.Body.Statements) } else { @() })
$serialIndex = -1; $headResetIndex = -1; $freezeIndex = -1
for ($statementIndex = 0; $statementIndex -lt $loopStatements.Count; $statementIndex++) {
  $loopStatement = $loopStatements[$statementIndex]
  if ($loopStatement -is [System.Management.Automation.Language.AssignmentStatementAst]) {
    $loopStatementCode = Get-NodeCode $loopStatement
    if ($loopStatementCode -ceq '$turnSerial = $script:captureFailSerial') { $serialIndex = $statementIndex }
    if (($loopStatementCode -ceq "`$script:lastClickSkipReason = ''") -and ($headResetIndex -lt 0)) { $headResetIndex = $statementIndex }
  } elseif (($loopStatement -is [System.Management.Automation.Language.IfStatementAst]) -and ($freezeIndex -lt 0) -and ((Get-NodeCode $loopStatement.Clauses[0].Item1) -ceq '$script:screenCaptureFailing')) {
    $freezeIndex = $statementIndex
  }
}
$headResetOk = ($serialIndex -ge 0) -and ($headResetIndex -gt $serialIndex) -and ($freezeIndex -gt $headResetIndex)
$touchResetOk = ($touchClauses.Count -eq 1) -and ($touchClauses[0].Item2.Statements.Count -ge 2) -and ((Get-NodeCode $touchClauses[0].Item2.Statements[0]) -ceq "`$script:lastClickSkipReason = ''") -and
  ((Get-NodeCode $touchClauses[0].Item2.Statements[1]) -ceq 'Focus-Game -Game $Game')
Check-Equal 'W5 $script:lastClickSkipReason = '''' 2곳 · 서두(while 직접 자식 · $turnSerial 뒤 · 동결 if 앞) · 클릭 직전(터치 갈래 첫 문장 · 전면화 바로 앞)' `
  ('{0} · 서두 {1} · 클릭 직전 {2}' -f $skipResets.Count, $headResetOk, $touchResetOk) '2 · 서두 True · 클릭 직전 True'
# W6 throw · return · exit
$throwNodes = @($retouchAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.ThrowStatementAst] }, $true))
Check-Equal 'W6 식 있는 throw 1(시간 초과 문구 함수) · 단독 throw 1(catch) · return 1 · exit 0' `
  ('식 {0}({1}) · 단독 {2} · return {3} · exit {4}' -f @($throwNodes | Where-Object { $null -ne $_.Pipeline }).Count, @($throwNodes | Where-Object { ($null -ne $_.Pipeline) -and (Get-NodeCode $_).Contains('Format-AbyssClearRetouchTimeoutMessage') }).Count,
    @($throwNodes | Where-Object { $null -eq $_.Pipeline }).Count, @($retouchAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.ReturnStatementAst] }, $true)).Count,
    @($retouchAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count) '식 1(1) · 단독 1 · return 1 · exit 0'
# W7 [진단] 호출 자리 - 서식 함수를 넘기는 Write-RunLog 2(루프 밖) · HUD 정지 줄 1(루프 안 hud-stop 갈래 = $hudStopped = $true 를 하는 블록) · 그 밖 [진단] 0
$runLogCalls = @(Get-RetouchCommands 'Write-RunLog')
$diagFormatCalls = @($runLogCalls | Where-Object { (Get-NodeCode $_).Contains('Format-AbyssClearRetouchDiag') })
$diagLiteralCalls = @($runLogCalls | Where-Object { ($_.CommandElements.Count -ge 2) -and (($_.CommandElements[1] -is [System.Management.Automation.Language.StringConstantExpressionAst]) -or ($_.CommandElements[1] -is [System.Management.Automation.Language.ExpandableStringExpressionAst])) -and ([string]$_.CommandElements[1].Value).StartsWith('[진단]') })
$hudStopBlockOk = $false
if ($diagLiteralCalls.Count -eq 1) {
  $hudLogBlock = $diagLiteralCalls[0].Parent
  while (($null -ne $hudLogBlock) -and (-not ($hudLogBlock -is [System.Management.Automation.Language.StatementBlockAst]))) { $hudLogBlock = $hudLogBlock.Parent }
  $hudStopBlockOk = ($null -ne $hudLogBlock) -and (@($hudLogBlock.Statements | Where-Object { (Get-NodeCode $_) -ceq '$hudStopped = $true' }).Count -eq 1) -and (Test-AstWithin -Node $diagLiteralCalls[0] -Container $retouchLoop)
}
Check-Equal 'W7 [진단] 호출 자리 - 서식 함수 2곳 루프 밖 · HUD 정지 줄 1곳 루프 안 hud-stop 갈래 · 그 밖 [진단] 0' `
  ('서식 {0}(루프 밖 {1}) · HUD 정지 줄 {2}(hud-stop 블록 {3})' -f $diagFormatCalls.Count, @($diagFormatCalls | Where-Object { -not (Test-AstWithin -Node $_ -Container $retouchLoop) }).Count, $diagLiteralCalls.Count, $hudStopBlockOk) `
  '서식 2(루프 밖 2) · HUD 정지 줄 1(hud-stop 블록 True)'
$hudStopLiteral = $(if ($diagLiteralCalls.Count -eq 1) { [string]$diagLiteralCalls[0].CommandElements[1].Value } else { '' })
Check-True "W7 HUD 정지 줄 리터럴 - [진단] 머리 · '클리어 문구(화면을 터치)' 글자 없음(test_log_tail_offset K1)" ($hudStopLiteral.StartsWith('[진단] 클리어 화면 재터치 멈춤 - ') -and (-not $hudStopLiteral.Contains('클리어 문구(화면을 터치)'))) $hudStopLiteral
# W8 함수 원문(주석 포함) 글자 수 - 옛 헬퍼 이름 · 소스 조건 글자 0 (test_click_until_source 의 원문 계수) · 탐침 줄 1 (test_life_gather 의 원문 계수)
$retouchSource = [string]$retouchAst.Extent.Text
Check-Equal 'W8 함수 원문(주석 포함) - Invoke-ClickUntil 0 · ''-SourceCondition {'' 0 · ''[void](Test-CaptureRecovered -Game $Game)'' 1' `
  ('{0} · {1} · {2}' -f ([regex]::Matches($retouchSource, 'Invoke-ClickUntil')).Count, ([regex]::Matches($retouchSource, [regex]::Escape('-SourceCondition {'))).Count, ([regex]::Matches($retouchSource, [regex]::Escape('[void](Test-CaptureRecovered -Game $Game)'))).Count) '0 · 0 · 1'
# W9 동결 블록 다섯 줄 모양
$freezeIfs = @($retouchAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ((Get-NodeCode $node.Clauses[0].Item1) -ceq '$script:screenCaptureFailing') }, $true))
Check-Equal 'W9 동결 블록 1 = 안전 확인 → 2초 → 탐침 → 복구 표식 → 단독 줄 continue' ((@($freezeIfs) | ForEach-Object { Get-NodeCode $_.Clauses[0].Item2 }) -join ' | ') `
  '{ Test-SafeStopDuringCaptureFail Start-Sleep -Seconds 2 [void](Test-CaptureRecovered -Game $Game) $probeRecovered = -not $script:screenCaptureFailing continue }'
# W10 터치 줄은 lastClickPerformed 참 갈래 안
$touchLineCalls = @($runLogCalls | Where-Object { (Get-NodeCode $_) -ceq "Write-RunLog '[어비스] 클리어 화면 터치'" })
$performedIfs = @($retouchAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ((Get-NodeCode $node.Clauses[0].Item1) -ceq '$script:lastClickPerformed') }, $true))
Check-Equal 'W10 터치 줄 1곳 · 전송 확인 갈래(if ($script:lastClickPerformed) 참 블록) 안' `
  ('{0} · {1}' -f $touchLineCalls.Count, (($touchLineCalls.Count -eq 1) -and ($performedIfs.Count -eq 1) -and (Test-AstWithin -Node $touchLineCalls[0] -Container $performedIfs[0].Clauses[0].Item2))) '1 · True'
# W11 switch 0
Check-Equal 'W11 함수 안 switch 0 (switch 안의 continue · break 는 루프가 아니라 switch 에 걸림)' @($retouchAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.SwitchStatementAst] }, $true)).Count 0
# W12 판정 함수 호출의 세 문턱 인자 - 매개변수 이름 → 상수 정확 일치 (보류 매개변수에 문구 상수를 넘긴 꼴은 값이 같아 행동 행이 못 가름)
$thresholdArgs = $(if ($resolveCalls.Count -eq 1) { '{0} · {1} · {2}' -f (Get-ParameterArgumentCode $resolveCalls[0] 'RetouchSeconds'), (Get-ParameterArgumentCode $resolveCalls[0] 'BlindSeconds'), (Get-ParameterArgumentCode $resolveCalls[0] 'HeavySpacingSeconds') } else { "(판정 호출 $($resolveCalls.Count)개)" })
Check-Equal 'W12 판정 함수 호출 - 문구 문턱 = $abyssClearRetouchSeconds · 맹목 = $abyssClearBlindTouchSeconds · 보류 = $abyssClearHeavySpacingSeconds' $thresholdArgs '$abyssClearRetouchSeconds · $abyssClearBlindTouchSeconds · $abyssClearHeavySpacingSeconds'
# W12b 스윕 회전 분류 호출의 연속 수 · 한도 인자 - 매개변수 이름 → 변수 정확 일치 (한도에 값이 같은 다른 상수를 넘긴 꼴은 행동 행이 못 가름 - 지금 한도 3 = 문구 문턱 3)
$sweepTurnCalls = @(Get-RetouchCommands 'Resolve-AbyssMemberSweepTurn')
Check-Equal 'W12b 스윕 회전 분류 호출 1곳 - 연속 수 = $sweepStreak · 한도 = $memberSweepStreakLimit' `
  $(if ($sweepTurnCalls.Count -eq 1) { '{0} · {1}' -f (Get-ParameterArgumentCode $sweepTurnCalls[0] 'Streak'), (Get-ParameterArgumentCode $sweepTurnCalls[0] 'Limit') } else { "(분류 호출 $($sweepTurnCalls.Count)개)" }) '$sweepStreak · $memberSweepStreakLimit'
# W13 창 좌표 catch 구조 - try 1 · catch 절 1 · 형식 0 · catch 안 if 1(단독 throw · elseif · else 0) · 대입 · 명령 · continue · break · return 0 ·
#   조건 = 단항 부정 하나 아래 -and 잎 셋(플래그 · 원인 정확 일치 · 두 문구 정확 일치 - 잎 · 문구 순서 무관) · ⑪ 클릭은 try 밖
function Get-RetouchCatchProblems {
  $problemList = New-Object System.Collections.Generic.List[string]
  $tryNodes = @($retouchAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.TryStatementAst] }, $true))
  if ($tryNodes.Count -ne 1) { $problemList.Add("try $($tryNodes.Count)개"); return $problemList.ToArray() }
  $tryNode = $tryNodes[0]
  if (($clickCalls.Count -ne 1) -or (Test-AstWithin -Node $clickCalls[0] -Container $tryNode)) { $problemList.Add('클릭이 try 안이거나 1곳이 아님') }
  if ($tryNode.CatchClauses.Count -ne 1) { $problemList.Add("catch 절 $($tryNode.CatchClauses.Count)개"); return $problemList.ToArray() }
  $catchClause = $tryNode.CatchClauses[0]
  if ($catchClause.CatchTypes.Count -ne 0) { $problemList.Add("catch 형식 $($catchClause.CatchTypes.Count)개") }
  $catchIfs = @($catchClause.Body.FindAll({ param($node) $node -is [System.Management.Automation.Language.IfStatementAst] }, $true))
  if ($catchIfs.Count -ne 1) { $problemList.Add("catch 안 if $($catchIfs.Count)개"); return $problemList.ToArray() }
  $catchIf = $catchIfs[0]
  if (($null -ne $catchIf.ElseClause) -or ($catchIf.Clauses.Count -ne 1)) { $problemList.Add('catch if 의 elseif/else') }
  $catchIfBody = @($catchIf.Clauses[0].Item2.Statements)
  if (($catchIfBody.Count -ne 1) -or (-not ($catchIfBody[0] -is [System.Management.Automation.Language.ThrowStatementAst])) -or ($null -ne $catchIfBody[0].Pipeline)) { $problemList.Add('catch if 본문이 단독 throw 하나가 아님') }
  $catchJumps = @($catchClause.Body.FindAll({ param($node) ($node -is [System.Management.Automation.Language.ContinueStatementAst]) -or ($node -is [System.Management.Automation.Language.BreakStatementAst]) -or ($node -is [System.Management.Automation.Language.ReturnStatementAst]) }, $true)).Count
  $catchAssignments = @($catchClause.Body.FindAll({ param($node) $node -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true)).Count
  $catchCommands = @($catchClause.Body.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true)).Count
  if (($catchJumps -ne 0) -or ($catchAssignments -ne 0) -or ($catchCommands -ne 0)) { $problemList.Add("catch 안 continue·break·return $catchJumps · 대입 $catchAssignments · 명령 $catchCommands") }
  $catchCondition = Get-InnerExpression $catchIf.Clauses[0].Item1
  if (-not (($catchCondition -is [System.Management.Automation.Language.UnaryExpressionAst]) -and (@('Not', 'Exclaim') -contains [string]$catchCondition.TokenKind))) { $problemList.Add('조건이 단항 부정이 아님'); return $problemList.ToArray() }
  if (@($catchCondition.FindAll({ param($node) $node -is [System.Management.Automation.Language.InvokeMemberExpressionAst] }, $true)).Count -ne 0) { $problemList.Add('조건 안 메서드 호출') }
  if (@($catchCondition.FindAll({ param($node) ($node -is [System.Management.Automation.Language.UnaryExpressionAst]) -and (@('Not', 'Exclaim') -contains [string]$node.TokenKind) }, $true)).Count -ne 1) { $problemList.Add('조건 안 단항 부정이 1개가 아님') }
  $conditionLeaves = @(Get-AndLeaves $catchCondition.Child)
  if ($conditionLeaves.Count -ne 3) { $problemList.Add("-and 잎 $($conditionLeaves.Count)개"); return $problemList.ToArray() }
  $leafKinds = @(foreach ($conditionLeaf in $conditionLeaves) {
      $leafCode = Get-NodeCode $conditionLeaf
      if ($leafCode -ceq '$script:screenCaptureFailing') { 'F' }
      elseif ($leafCode -ceq "`$script:captureFailCause -eq 'gameWindowGone'") { 'C' }
      elseif (($conditionLeaf -is [System.Management.Automation.Language.BinaryExpressionAst]) -and ([string]$conditionLeaf.Operator -eq 'Icontains') -and ((Get-NodeCode $conditionLeaf.Right) -ceq '$_.Exception.Message') -and
        ((@($conditionLeaf.Left.FindAll({ param($node) $node -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true) | ForEach-Object { [string]$_.Value } | Sort-Object) -join '|') -ceq
          ((@('OCR용 게임 창 좌표를 읽지 못했습니다.', '게임 창 좌표를 읽지 못했습니다.') | Sort-Object) -join '|'))) { 'M' }
      else { '?' + $leafCode }
    })
  if ((@($leafKinds | Sort-Object) -join ',') -cne 'C,F,M') { $problemList.Add('잎=[' + ($leafKinds -join ',') + ']') }
  return $problemList.ToArray()
}
$catchProblems = @(Get-RetouchCatchProblems)
Check-True 'W13 창 좌표 throw 제한 catch - try 1 · catch 절 1 · 형식 0 · catch 안 if 1(단독 throw) · 대입·명령·continue·break·return 0 · 조건 = -not(플래그 ∧ 원인 gameWindowGone ∧ 메시지 ∈ 두 문구) · 클릭은 try 밖' `
  ($catchProblems.Count -eq 0) ($catchProblems -join ' · ')

exit $fails

