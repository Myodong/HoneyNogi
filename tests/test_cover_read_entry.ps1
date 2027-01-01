# 다른 창이 게임을 가릴 때 - 물러난 누르기를 화면부터 다시 보고 누르기 · 화면을 읽다가 기다렸다 다시 찍기 (2026-12-27 신설 - '다른 창' 설계의 시험 R행)
#
# 관측: 누르려는 때 손을 대고 있으면 누르기가 물러나는데(규칙 4), 네 자리는 한 번 물러나면 다시 누르지 않았습니다. 그대로 두면 가려진 때도 똑같이 물러납니다.
#   나22 던전 더블 루팅 정정 : 커스텀은 멈춤(코드 4), 일반은 틀린 설정 그대로 입장
#   나23 사냥터 더블 루팅 정정 : 틀린 설정 그대로 입장
#   나24 입장 확인 팝업 : 안 눌렸는데 '체크' · '클릭' 이라고 적고 끝 → 매칭 한도까지 기다리다 오류
#   나25 혼자하기 탭 : 1908 창에서 10초 뒤 오류
#
# 네 자리의 블록을 워커에서 그대로 잘라 돌립니다. 화면 · 커서 · 창은 가짜이고, 한 일을 차례대로 한 줄로 이어 견줍니다.
#   앞으로 / 누름 x,y / 물러남 x,y / 커서미확인 x,y / 기다림(까닭) / 치움 / 읽음N / 찾음 · 없음 / 쉼N / 목표확인 · 목표아님 / 화면대기
# 화면을 읽는 입구의 기다림(R1 ~ R7)과 그것을 쓰는 흐름은 뒤쪽 '시간이 흐르는 가짜 세계' 에 있습니다.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$workerPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'mabinogi_run_once.ps1'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -ceq "$Expected") { "OK   $Name" }
  else { "FAIL $Name : 실제 [$Actual] 기대 [$Expected]"; $script:fails++ }
}

# ── 자르기 ─────────────────────────────────────────────────────────────────
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
function Find-Blocks {
  # 조건에 맞는 문장을 바로 가진 블록들 (안쪽 블록에 든 것은 세지 않음)
  param([scriptblock]$Match)
  return @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.StatementBlockAst] }, $true) |
    Where-Object { @($_.Statements | Where-Object $Match).Count -gt 0 })
}
function ConvertTo-RunBlock {
  # 그대로 돌리되 exit 4 만 '멈춤4' 로 적고 돌아갑니다. 다른 exit 가 남아 있으면 시험 프로세스가 끝나 버리므로 돌리기 전에 막습니다
  param([string]$Text)
  $block = [scriptblock]::Create(($Text -replace '(?m)^(\s*)exit 4[ \t\r]*$', "`$1`$script:exitCode = '멈춤4'; return"))
  $left = @($block.Ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count
  if ($left -gt 0) { Write-Host "FAIL 잘라 낸 구간에 exit 4 가 아닌 멈춤이 ${left}곳 있습니다"; exit 1 }
  return $block
}
$fixBlocks = @(Find-Blocks -Match { $_.Extent.Text -like '$recheck = Get-DgTributeCost *' } | Where-Object { $_.Extent.Text.Contains("-Context '더블 루팅 정정'") })
$dungeonFix = @($fixBlocks | Where-Object { $_.Extent.Text.Contains('$lootWordPoint') })
$huntFix = @($fixBlocks | Where-Object { $_.Extent.Text.Contains('$htLootNeedsFix') })
$soloBlocks = @(Find-Blocks -Match { $_.Extent.Text -like "Wait-ForScreen *'혼자하기 화면(입장하기/이동하기 버튼)'*" })
Check-Equal '자르기: 던전 정정 1 · 사냥터 정정 1 · 혼자하기 탭 1' ('{0} · {1} · {2}' -f $dungeonFix.Count, $huntFix.Count, $soloBlocks.Count) '1 · 1 · 1'
if ($fails -gt 0) { exit $fails }
function Get-InnerText { param($BlockAst) $text = $BlockAst.Extent.Text; return $text.Substring(1, $text.Length - 2) }
$dungeonFixBlock = ConvertTo-RunBlock (Get-InnerText $dungeonFix[0])
$huntFixBlock = ConvertTo-RunBlock (Get-InnerText $huntFix[0])
$soloWait = @($soloBlocks[0].Statements | Where-Object { $_.Extent.Text -like "Wait-ForScreen *'혼자하기 화면(입장하기/이동하기 버튼)'*" })[0]
$soloStart = $soloBlocks[0].Extent.StartOffset + 1
$soloTabBlock = ConvertTo-RunBlock ($workerAst.Extent.Text.Substring($soloStart - $workerAst.Extent.StartOffset, $soloWait.Extent.EndOffset - $soloStart))
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Resolve-DgEnterConfirmPopup')) { . ([scriptblock]::Create($definition)) }
# 까닭을 말로 바꾸는 함수는 있으면 원문을 씁니다 (없던 때의 워커로 돌리면 아래 동작으로 떨어지게)
try { foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-InputSkipText')) { . ([scriptblock]::Create($definition)) } } catch { }

# ── 가짜 ───────────────────────────────────────────────────────────────────
# 창과 커서의 가짜 형은 뒤쪽과 함께 쓰므로 여기서 먼저 불러옵니다 (형은 한 번만 만들 수 있음). 나머지 가짜는 아래에서 이 부분의 것으로 덮습니다
. (Join-Path $PSScriptRoot 'sim_cover_world.ps1')
$wideWindow = New-Object HoneyNogiInput+RECT
$wideWindow.Left = 100; $wideWindow.Top = 50; $wideWindow.Right = 2008; $wideWindow.Bottom = 1126
[HoneyNogiInput]::Window = $wideWindow
$script:badGame = 0
function Note { param([string]$Text, $Game = $fakeGame) if (-not [object]::ReferenceEquals($Game, $fakeGame)) { $script:badGame++ }; $script:events += $Text }
function Take {
  # 차례표에서 하나를 꺼냅니다. 다 쓰면 던집니다 - 끝없이 도는 고리가 시험을 붙잡지 않게
  param([string]$Kind)
  $queue = $script:queues[$Kind]
  $index = [int]$script:taken[$Kind]
  if ($index -ge $queue.Count) { throw "차례를 다 씀($Kind)" }
  $script:taken[$Kind] = $index + 1
  return $queue[$index]
}
function Write-RunLog { param([string]$Message) $script:logs += $Message }
function Start-Sleep { param([int]$Seconds, [int]$Milliseconds) Note ('쉼{0}' -f ($Seconds * 1000 + $Milliseconds)) }
function Focus-Game { param($Game) Note '앞으로' $Game }
function Move-CursorOutsideGame { param($Game) Note '치움' $Game }
function Test-UserRecentlyActive { param([int]$IdleMs = 2500) return [bool]$script:touching }
function Wait-UserYieldEnd {
  param($Game, [string]$Context)
  Note "기다림($Context)" $Game
  $script:touching = $false   # 손을 뗄 때까지 기다리는 함수라, 돌아오면 손을 뗀 상태
}
function Send-FakeClick {
  # 누르기 하나의 결과: sent 눌림 · user-active 물러남(손을 대고 있음) · cursor-not-ready 커서 미확인
  param([string]$At)
  $kind = Take 'click'
  $script:lastClickPerformed = ($kind -eq 'sent')
  $script:lastClickSkipReason = $(if ($kind -eq 'sent') { '' } else { $kind })
  Note ('{0} {1}' -f $(switch ($kind) { 'sent' { '누름' } 'user-active' { '물러남' } default { '커서미확인' } }), $At)
}
function Click-GamePoint { param($Game, $ReferenceX, $ReferenceY) if (-not [object]::ReferenceEquals($Game, $fakeGame)) { $script:badGame++ }; Send-FakeClick "$ReferenceX,$ReferenceY" }
function Click-ScreenPoint { param($X, $Y) Send-FakeClick "$X,$Y" }
function Get-DgTributeCost { param($Game, $ValidCosts) $cost = Take 'cost'; Note ('읽음{0}' -f $(if ($null -eq $cost) { '없음' } else { $cost })) $Game; return $cost }
function Save-DgCardDiagnostics { param($Game, [string]$Tag, [string]$Label) Note "진단($Tag)" $Game }
function Find-GameTextPoint { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $SearchText, $ExactText) $point = Take 'find'; Note $(if ($point) { '찾음' } else { '없음' }) $Game; return $point }
function Test-AbyssDetailTargetConfirmed { param($Game) $ok = Take 'target'; Note $(if ($ok) { '목표확인' } else { '목표아님' }) $Game; return $ok }
function Wait-ForScreen { param($Game, $TimeoutSeconds, $Description, $Condition) Note "화면대기$TimeoutSeconds" $Game }
function Get-EnterButtonText { param($Game) return '' }
function Reset-World {
  param([string[]]$Click = @(), [object[]]$Cost = @(), [object[]]$Find = @(), [bool[]]$Target = @(), [bool]$Touching = $false)
  $script:queues = @{ click = $Click; cost = $Cost; find = $Find; target = $Target }
  $script:taken = @{ click = 0; cost = 0; find = 0; target = 0 }
  $script:events = @(); $script:logs = @(); $script:touching = $Touching; $script:exitCode = '이어감'
  $script:lastClickPerformed = $true; $script:lastClickSkipReason = 'POISON'   # 앞 누르기의 값이 남아 있어도 이번 결과만 보는지
}
function Get-LogCount { param([string]$Text) return @($script:logs | Where-Object { $_.Contains($Text) }).Count }
function Get-EventText { return ($script:events -join ' → ') }

# ── R17-가. 더블 루팅 정정 (나22 던전 · 나23 사냥터) ──────────────────────────
# 소모량은 20 이어야 하는데 10 으로 읽힌 상태에서 시작합니다. 던전은 글자를 읽은 자리(448,519), 사냥터는 정해진 자리(452,530)를 누릅니다
function Invoke-FixCase {
  param([string]$Where, [string[]]$Click = @(), [object[]]$Cost = @(), [bool]$Touching = $false, [bool]$Custom = $true, [bool]$HasPoint = $true)
  Reset-World -Click $Click -Cost $Cost -Touching $Touching
  $Game = $fakeGame; $expectedCost = 20; $actualCost = 10; $dgValidCosts = @(10, 20); $dgCurrencyName = '은동전'
  $script:customMode = $Custom; $script:contentTag = '[던전]'
  $lootWordPoint = $(if ($HasPoint) { @{ X = 448.4; Y = 519.2 } } else { $null })
  $ptHtLootButton = @(452, 530)
  try { if ($Where -eq '던전') { . $dungeonFixBlock } else { . $huntFixBlock } } catch { $script:exitCode = "던짐: $($_.Exception.Message)" }
  return ('{0} | {1}' -f (Get-EventText), $script:exitCode)
}
$fixLogs = @('소모량 불일치 (예상 20, 실제 10) - 더블 루팅 버튼을 눌러 정정합니다', '정정 확인', '전송되지 않았습니다', '정정 클릭 생략', '이번 정정 클릭은 보류', '버튼 위치 판독이 없어')
function Get-FixLogText { return (@($fixLogs | ForEach-Object { Get-LogCount $_ }) -join '/') }
foreach ($where in '던전', '사냥터') {
  $at = $(if ($where -eq '던전') { '448,519' } else { '452,530' })
  $noPoint = $(if ($where -eq '던전') { 1 } else { 0 })   # '버튼 위치 판독이 없어' 줄은 던전에만 있습니다 (사냥터는 정해진 자리라 늘 있음)
  Check-Equal "R17 $where 정정: 그냥 눌리면 한 번 누르고 다시 읽음" (Invoke-FixCase $where -Click 'sent' -Cost 20) "앞으로 → 누름 $at → 쉼1100 → 읽음20 | 이어감"
  Check-Equal "R17 $where 정정: 그때의 줄 (경고 1 · 확인 1)" (Get-FixLogText) '1/1/0/0/0/0'
  Check-Equal "R17 $where 정정: 물러나면 기다린 뒤 소모량부터 다시 읽고 누름" (Invoke-FixCase $where -Click 'user-active', 'sent' -Cost 10, 20) `
    "앞으로 → 물러남 $at → 기다림(더블 루팅 정정) → 치움 → 읽음10 → 앞으로 → 누름 $at → 쉼1100 → 읽음20 | 이어감"
  Check-Equal "R17 $where 정정: 그때의 줄 (경고 한 번 · 안 눌렸다는 줄 없음)" (Get-FixLogText) '1/1/0/0/0/0'
  Check-Equal "R17 $where 정정: 세 번 물러나도 눌릴 때까지" (Invoke-FixCase $where -Click 'user-active', 'user-active', 'user-active', 'sent' -Cost 10, 10, 10, 20) `
    ("앞으로 → 물러남 $at → " + ("기다림(더블 루팅 정정) → 치움 → 읽음10 → 앞으로 → 물러남 $at → " * 2) + "기다림(더블 루팅 정정) → 치움 → 읽음10 → 앞으로 → 누름 $at → 쉼1100 → 읽음20 | 이어감")
  Check-Equal "R17 $where 정정: 그때도 경고는 한 번" (Get-FixLogText) '1/1/0/0/0/0'
  Check-Equal "R17 $where 정정: 기다리는 사이 사용자가 맞춰 두었으면 누르지 않음" (Invoke-FixCase $where -Click 'user-active' -Cost 20, 20) `
    "앞으로 → 물러남 $at → 기다림(더블 루팅 정정) → 치움 → 읽음20 → 읽음20 | 이어감"
  Check-Equal "R17 $where 정정: 그때의 줄" (Get-FixLogText) "1/1/0/1/0/$noPoint"
  Check-Equal "R17 $where 정정: 기다린 뒤 소모량을 못 읽으면 누르지 않고 지금의 끝으로" (Invoke-FixCase $where -Click 'user-active' -Cost $null, 10) `
    ("앞으로 → 물러남 $at → 기다림(더블 루팅 정정) → 치움 → 읽음없음 → 읽음10" + $(if ($where -eq '던전') { ' → 진단(stop) | 멈춤4' } else { ' | 이어감' }))
  Check-Equal "R17 $where 정정: 그때의 줄" (Get-FixLogText) "1/0/0/0/1/$noPoint"
  # 어긋남은 '10 이어야 하는데 20'(또는 반대)로 읽힌 것입니다. 기다린 뒤 다른 수가 읽히면 화면이 바뀌었거나 잘못 읽은 것이라 어긋났다는 근거가 없습니다 (2026-12-27 구현 리뷰)
  Check-Equal "R17 $where 정정: 기다린 뒤 10 도 20 도 아닌 수가 읽혀도 누르지 않고 지금의 끝으로" (Invoke-FixCase $where -Click 'user-active' -Cost 6, 10) `
    ("앞으로 → 물러남 $at → 기다림(더블 루팅 정정) → 치움 → 읽음6 → 읽음10" + $(if ($where -eq '던전') { ' → 진단(stop) | 멈춤4' } else { ' | 이어감' }))
  Check-Equal "R17 $where 정정: 그때의 줄 (읽은 수를 적음)" ('{0} · {1}' -f (Get-FixLogText), (Get-LogCount "확인하지 못했습니다 (읽은 값 '6')")) "1/0/0/0/1/$noPoint · 1"
  Check-Equal "R17 $where 정정: 커서 미확인은 지금처럼 한 번으로 끝 (기다리지 않음)" (Invoke-FixCase $where -Click 'cursor-not-ready' -Cost 20) "앞으로 → 커서미확인 $at → 읽음20 | 이어감"
  Check-Equal "R17 $where 정정: 그때의 줄" ('{0} · {1}' -f (Get-FixLogText), (Get-LogCount '(커서 미확인) - 재확인만 진행합니다')) '1/1/1/0/0/0 · 1'
  Check-Equal "R17 $where 정정: 들어올 때 손을 대고 있으면 먼저 기다림" (Invoke-FixCase $where -Click 'sent' -Cost 10, 20 -Touching $true) `
    "기다림(더블 루팅 정정) → 치움 → 읽음10 → 앞으로 → 누름 $at → 쉼1100 → 읽음20 | 이어감"
  Check-Equal "R17 $where 정정: 먼저 기다리고도 물러나면 또 기다림" (Invoke-FixCase $where -Click 'user-active', 'sent' -Cost 10, 10, 20 -Touching $true) `
    "기다림(더블 루팅 정정) → 치움 → 읽음10 → 앞으로 → 물러남 $at → 기다림(더블 루팅 정정) → 치움 → 읽음10 → 앞으로 → 누름 $at → 쉼1100 → 읽음20 | 이어감"
}
Check-Equal 'R17 던전 정정: 누를 자리가 처음부터 없으면 지금처럼 다시 읽기만' (Invoke-FixCase '던전' -Cost 20 -HasPoint $false) '읽음20 | 이어감'
Check-Equal 'R17 던전 정정: 그때의 줄' (Get-FixLogText) '0/1/0/0/0/1'
Check-Equal 'R17 던전 정정: 누를 자리가 없으면 손을 대고 있어도 기다리지 않음 (지금과 같음)' (Invoke-FixCase '던전' -Cost 10 -HasPoint $false -Touching $true -Custom $false) '읽음10 | 이어감'

# ── R17-나. 입장 확인 팝업 (나24) ────────────────────────────────────────────
# 창 너비 1908 → '일주일' 글자의 왼쪽 60 자리가 체크 상자, '입장하기' 는 정해진 자리(742,618)
$referenceWidth = 1272
$rgDgWeekPopup = @(1, 2, 3, 4); $ptDgConfirmEnter = @(742, 618)
$week = @{ X = 900; Y = 700 }
function Invoke-PopupCase {
  param([string[]]$Click = @(), [object[]]$Find = @())
  Reset-World -Click $Click -Find $Find
  $script:contentTag = '[던전]'
  $output = @()
  try { $output = @(Resolve-DgEnterConfirmPopup -Game $fakeGame) } catch { $output = @("던짐: $($_.Exception.Message)") }
  return ('{0} | {1} · 체크 줄 {2} · 클릭 줄 {3}' -f (Get-EventText), ($output -join ','), (Get-LogCount "'일주일 동안 보지 않기' 체크"), (Get-LogCount '입장하기 클릭'))
}
Check-Equal 'R17 확인 팝업: 처음부터 없으면 거짓 · 아무것도 안 누름' (Invoke-PopupCase -Find @($null)) '없음 | False · 체크 줄 0 · 클릭 줄 0'
Check-Equal 'R17 확인 팝업: 그냥 눌리면 지금과 같음' (Invoke-PopupCase -Click 'sent', 'sent' -Find $week) `
  '찾음 → 앞으로 → 누름 840,700 → 쉼600 → 앞으로 → 누름 742,618 → 쉼1000 | True · 체크 줄 1 · 클릭 줄 1'
Check-Equal "R17 확인 팝업: 체크는 눌리고 '입장하기' 에서 물러나면 체크는 다시 안 누름" (Invoke-PopupCase -Click 'sent', 'user-active', 'sent' -Find $week, $week) `
  '찾음 → 앞으로 → 누름 840,700 → 쉼600 → 앞으로 → 물러남 742,618 → 기다림(입장 확인 팝업) → 치움 → 찾음 → 앞으로 → 누름 742,618 → 쉼1000 | True · 체크 줄 1 · 클릭 줄 1'
Check-Equal 'R17 확인 팝업: 체크에서 물러나면 글자부터 다시 찾아 체크부터' (Invoke-PopupCase -Click 'user-active', 'sent', 'sent' -Find $week, @{ X = 910; Y = 705 }) `
  '찾음 → 앞으로 → 물러남 840,700 → 기다림(입장 확인 팝업) → 치움 → 찾음 → 앞으로 → 누름 850,705 → 쉼600 → 앞으로 → 누름 742,618 → 쉼1000 | True · 체크 줄 1 · 클릭 줄 1'
Check-Equal "R17 확인 팝업: 기다리는 사이 팝업이 사라지면 참 · '클릭' 이라고 적지 않음" (Invoke-PopupCase -Click 'sent', 'user-active' -Find $week, $null) `
  '찾음 → 앞으로 → 누름 840,700 → 쉼600 → 앞으로 → 물러남 742,618 → 기다림(입장 확인 팝업) → 치움 → 없음 | True · 체크 줄 1 · 클릭 줄 0'
Check-Equal "R17 확인 팝업: 체크가 커서 미확인이면 지금처럼 '입장하기' 로 넘어감 (안 눌린 체크는 안 적음)" (Invoke-PopupCase -Click 'cursor-not-ready', 'sent' -Find $week) `
  '찾음 → 앞으로 → 커서미확인 840,700 → 누름 742,618 → 쉼1000 | True · 체크 줄 0 · 클릭 줄 1'
Check-Equal "R17 확인 팝업: '입장하기' 가 커서 미확인이면 지금처럼 그대로 끝 (안 눌린 것은 안 적음)" (Invoke-PopupCase -Click 'sent', 'cursor-not-ready' -Find $week) `
  '찾음 → 앞으로 → 누름 840,700 → 쉼600 → 앞으로 → 커서미확인 742,618 | True · 체크 줄 1 · 클릭 줄 0'
Check-Equal "R17 확인 팝업: 체크가 커서 미확인인 채 '입장하기' 에서 물러나면 체크부터 다시" (Invoke-PopupCase -Click 'cursor-not-ready', 'user-active', 'sent', 'sent' -Find $week, $week) `
  '찾음 → 앞으로 → 커서미확인 840,700 → 물러남 742,618 → 기다림(입장 확인 팝업) → 치움 → 찾음 → 앞으로 → 누름 840,700 → 쉼600 → 앞으로 → 누름 742,618 → 쉼1000 | True · 체크 줄 1 · 클릭 줄 1'

# ── R17-다. 혼자하기 탭 (나25) ──────────────────────────────────────────────
$ptSoloTab = @(300, 120)
function Invoke-SoloCase {
  param([string[]]$Click = @(), [bool[]]$Target = @(), [bool]$Touching = $false)
  Reset-World -Click $Click -Target $Target -Touching $Touching
  $game = $fakeGame
  try { . $soloTabBlock } catch { $script:exitCode = "던짐: $($_.Exception.Message)" }
  return ('{0} | {1}' -f (Get-EventText), $script:exitCode)
}
function Get-SoloLogText { return ('{0}/{1}/{2}' -f (Get-LogCount '[어비스] 혼자하기 탭 클릭 건너뜀'), @($script:logs | Where-Object { $_ -ceq '[어비스] 혼자하기 탭 클릭' }).Count, (Get-LogCount '아래 탭 확인이 재클릭합니다')) }
Check-Equal 'R17 혼자하기 탭: 그냥 눌리면 지금과 같음' (Invoke-SoloCase -Click 'sent') '누름 300,120 → 화면대기10 | 이어감'
Check-Equal 'R17 혼자하기 탭: 그때의 줄 (건너뜀/클릭/아래 확인)' (Get-SoloLogText) '0/1/0'
Check-Equal 'R17 혼자하기 탭: 물러나면 목표 화면을 확인하고 다시 누른 뒤에 10초를 셈' (Invoke-SoloCase -Click 'user-active', 'sent' -Target $true) `
  '물러남 300,120 → 기다림(혼자하기 탭) → 치움 → 목표확인 → 앞으로 → 누름 300,120 → 화면대기10 | 이어감'
Check-Equal 'R17 혼자하기 탭: 그때의 줄' ('{0} · {1}' -f (Get-SoloLogText), (Get-LogCount '(사용자 조작) - 기다린 뒤 화면을 새로 읽고 다시 누릅니다')) '1/1/0 · 1'
Check-Equal 'R17 혼자하기 탭: 두 번 물러나도 눌릴 때까지' (Invoke-SoloCase -Click 'user-active', 'user-active', 'sent' -Target $true, $true) `
  ('물러남 300,120 → ' + '기다림(혼자하기 탭) → 치움 → 목표확인 → 앞으로 → 물러남 300,120 → ' + '기다림(혼자하기 탭) → 치움 → 목표확인 → 앞으로 → 누름 300,120 → 화면대기10 | 이어감')
Check-Equal 'R17 혼자하기 탭: 기다린 뒤 목표 상세 화면이 아니면 누르지 않고 지금 길로' (Invoke-SoloCase -Click 'user-active' -Target $false) `
  '물러남 300,120 → 기다림(혼자하기 탭) → 치움 → 목표아님 → 화면대기10 | 이어감'
Check-Equal 'R17 혼자하기 탭: 커서 미확인은 지금처럼 한 번으로 끝 (아래 탭 확인이 다시 누름)' (Invoke-SoloCase -Click 'cursor-not-ready') '커서미확인 300,120 → 화면대기10 | 이어감'
Check-Equal 'R17 혼자하기 탭: 그때의 줄은 지금 글 그대로' ('{0} · {1}' -f (Get-SoloLogText), (Get-LogCount '[어비스] 혼자하기 탭 클릭 건너뜀 (커서 미확인) - 아래 탭 확인이 재클릭합니다')) '1/0/1 · 1'
Check-Equal 'R17 혼자하기 탭: 들어올 때 손을 대고 있으면 먼저 기다리고 화면을 확인' (Invoke-SoloCase -Click 'sent' -Target $true -Touching $true) `
  '기다림(혼자하기 탭) → 치움 → 목표확인 → 앞으로 → 누름 300,120 → 화면대기10 | 이어감'

# ── R17-라. 입장하기 고리 (나24를 부르는 쪽) ──────────────────────────────────
# 제목(던전)이나 입장 단추(사냥터)가 안 보이는 것은 로딩으로 넘어간 때뿐 아니라 사용자가 필드로 나간 때도 같습니다. 그래서 누른 뒤에 사용자가 게임을 만졌을 수 있으면 그것만으로 입장으로
# 보지 않고, 누르기 앞에서 기다린 때와 똑같이 추적기로만 정합니다. 확인 팝업이 기다리게 된 뒤로는 그사이 필드로 나간 것을 입장으로 보고 필드에서 클리어를 기다렸습니다 (2026-12-27 구현 리뷰).
# 손을 안 댄 채 다른 창에 가려지기만 한 것은 지금 판정 그대로입니다 - 그사이 화면은 게임이 정한 대로만 바뀌고, 필드로 나가는 것은 사용자가 한 일뿐입니다
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Resolve-DgEntryAfterYield', 'Resolve-HtEntryAfterYield', 'Get-YieldAdjustedDeadline', 'Test-HtMissionQuestText')) { . ([scriptblock]::Create($definition)) }
function Test-RunEndedMeanwhile { param($Game, [string]$Kind) return $false }   # 가려진 사이 판이 끝난 때는 test_run_ended_meanwhile 이 봅니다
$enterLoops = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.ForStatementAst] -and $node.Initializer -and $node.Initializer.Extent.Text -ceq '$enterTry = 1' }, $true))
$enterLoopBlocks = @{}
foreach ($where in '던전', '사냥터') {
  $mark = $(if ($where -eq '던전') { 'Resolve-DgEntryAfterYield' } else { 'Resolve-HtEntryAfterYield' })
  $found = @($enterLoops | Where-Object { $_.Body.Extent.Text.Contains($mark) })
  Check-Equal "자르기: $where 입장하기 고리 1곳" $found.Count 1
  if ($found.Count -ne 1) { exit $fails }
  $enterLoopBlocks[$where] = ConvertTo-RunBlock $found[0].Extent.Text
}
function Invoke-EnterCase {
  # 화면: options 옵션(첫) 화면 · popup 그 위의 확인 팝업 · ime 입력기 팝업이 입장 단추를 덮은 첫 화면 · loading 아무것도 안 보임 · inside 안 · field 필드
  #   Click      누르기 결과의 차례 (입장하기 · 체크 · 팝업의 입장하기를 함께 셈)
  #   AfterEnter '입장하기' 가 눌린 뒤의 화면 차례 (마지막 것을 되풀이). enter = 넘어가기 시작 - LeaveSeconds 동안 옵션 화면이 남고 LoadingSeconds 동안 로딩, 그 뒤 안
  #   AfterWait  손을 뗄 때까지 YieldSeconds 초 기다린 뒤의 화면 (빈 값 = 그대로)
  #   ReadWait   '읽기 이름 + 차례' → 그 읽기 안에서 다른 창이 걷히기를 60초 기다린 뒤의 화면 (시계 · 총 장부 · 판독 번호가 오름). lost = 기다리지 않고 그 읽기에서 화면이 끊김.
  #              '손:' 이 붙으면 사용자가 게임을 눌러 걷은 것이라 손댐 장부도 오름 (field 는 늘 사용자가 나간 것이라 안 붙여도 오름)
  #              '키:' 가 붙으면 게임이 다시 보인 바로 뒤 글쇠 하나를 누른 것 - 장부에는 안 남고 읽는 입구가 '만졌을 수 있음' 표시만 세움 (표시를 세우는 쪽은 아래 R23)
  # 값 = 결과 · 눌린 '입장하기' 수 · 걸린 초 · 추적기를 본 수. 가짜는 이 함수 안에만 있습니다
  param([string]$Where, [string[]]$Click, [string[]]$AfterEnter = @('enter'), [string]$AfterWait = '', [hashtable]$ReadWait = @{}, [double]$LeaveSeconds = 0, [double]$LoadingSeconds = 30, [bool]$Touching = $false, [int]$YieldSeconds = 5)
  function Get-Date { return $script:now }
  function Start-Sleep {
    param([int]$Seconds, [int]$Milliseconds)
    $script:now = $script:now.AddMilliseconds($Seconds * 1000 + $Milliseconds)
    if ($script:now -gt $script:enterStart.AddHours(1)) { throw '한 시간이 지나도 안 끝남' }
  }
  function Set-EnterScreen {
    param([string]$Name)
    $script:enterPlan = @()
    if ($Name -ne 'enter') { $script:enterScreen = $Name; return }
    $script:enterScreen = 'options'
    $script:enterPlan = @(@{ At = $script:now.AddSeconds($LeaveSeconds); Screen = 'loading' }, @{ At = $script:now.AddSeconds($LeaveSeconds + $LoadingSeconds); Screen = 'inside' })
  }
  function Get-EnterScreen {
    foreach ($step in $script:enterPlan) { if ($script:now -ge $step.At) { $script:enterScreen = $step.Screen } }
    return $script:enterScreen
  }
  function Invoke-EnterRead {
    param([string]$Name)
    $script:enterReads[$Name] = 1 + [int]$script:enterReads[$Name]
    $after = $ReadWait["$Name$($script:enterReads[$Name])"]
    if ($after -eq 'lost') { $script:screenCaptureFailing = $true; $script:captureFailSerial++; $script:captureLossSerial++; return 'lost' }
    if ($after) {
      $script:now = $script:now.AddSeconds(60); $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 60000; $script:captureFailSerial++
      if ($after -eq 'field' -or $after.StartsWith('손:')) { $script:userTouchTotalMs = [double]$script:userTouchTotalMs + 60000 }
      if ($after.StartsWith('키:')) { $script:enterSentTouchMs = [double]-1 }
      Set-EnterScreen ($after -replace '^(손|키):', '')
    }
    return (Get-EnterScreen)
  }
  # '첫' = 옵션(첫) 화면인지 보는 읽기 - 던전은 제목, 사냥터는 입장 단추
  function Read-DgTitleText { param($Game) if ((Invoke-EnterRead '첫') -in @('options', 'popup')) { return '<룬다 1층 1구역' }; return '' }
  function Find-HtEntryButtonPoint { param($Game) if ((Invoke-EnterRead '첫') -in @('options', 'popup')) { return @{ X = 1; Y = 1 } }; return $null }
  function Test-DgImePopupVisible { param($Game) return ((Invoke-EnterRead '입력기') -eq 'ime') }
  function Find-GameTextPoint { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $SearchText, $ExactText) if ((Invoke-EnterRead '팝업') -eq 'popup') { return @{ X = 900; Y = 700 } }; return $null }
  function Get-GameRegionOcrText {
    param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine)
    switch (Invoke-EnterRead '추적기') {
      'inside' { return $(if ($Where -eq '던전') { '룬다 1층 1구역 클리어' } else { '몬스터 소탕 45회' }) }
      'field' { return '주간 목표 모험가 길드의 정기 의뢰' }
    }
    return ''
  }
  function Test-HomeEndEscHud { param($Game) return ((Invoke-EnterRead 'HUD') -in @('inside', 'field')) }
  function Wait-UserYieldEnd {
    param($Game, [string]$Context)
    $script:touching = $false; $script:now = $script:now.AddSeconds($YieldSeconds)
    $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 1000 * $YieldSeconds; $script:userTouchTotalMs = [double]$script:userTouchTotalMs + 1000 * $YieldSeconds
    if ($AfterWait) { Set-EnterScreen $AfterWait }
  }
  function Click-ScreenPoint { param($X, $Y) Send-FakeClick "$X,$Y" }   # 체크 상자 - 화면은 그대로
  function Click-GamePoint {
    param($Game, $ReferenceX, $ReferenceY)
    Send-FakeClick "$ReferenceX,$ReferenceY"
    if (-not $script:lastClickPerformed) { return }
    $script:enterPressed++
    if ($ReferenceX -eq $ptDgConfirmEnter[0]) { if ((Get-EnterScreen) -eq 'popup') { Set-EnterScreen 'enter' }; return }
    if ((Get-EnterScreen) -in @('options', 'ime')) { $index = [Math]::Min($script:enterCount, $AfterEnter.Count - 1); $script:enterCount++; Set-EnterScreen $AfterEnter[$index] }
  }
  Reset-World -Click $Click -Touching $Touching
  $script:enterStart = [datetime]'2026-12-27T09:00:00'; $script:now = $script:enterStart
  $script:enterPlan = @(); $script:enterScreen = 'options'; $script:enterReads = @{}; $script:enterCount = 0; $script:enterPressed = 0
  # 두 장부와 두 번호는 0 이 아닌 값에서 시작 - 이 판에서 앞서 기다린 적이 있어도 이번 누르기 뒤만 보는지
  $script:userYieldTotalMs = [double]7000; $script:userTouchTotalMs = [double]3000; $script:captureFailSerial = 5; $script:captureLossSerial = 2; $script:screenCaptureFailing = $false
  $script:contentTag = "[$Where]"
  $Game = $fakeGame; $entered = $false; $imePopupWaitTotal = 0; $coinFallbackDone = $false; $lootFallbackDone = $false
  $ndUseCoin = $false; $htUseCoin = $false; $effectiveCoin = $false; $effectiveLoot = $false; $htLootFallback = $false
  $ptDgEnterFinal = @(1100, 655); $rgDgTitle = @(1, 2, 3, 4); $rgQuestTracker = @(1, 2, 3, 4); $ocrKoreanEngine = $null
  try { . $enterLoopBlocks[$Where] } catch { $script:exitCode = "던짐: $($_.Exception.Message)" }
  $result = $(if ($script:exitCode -ne '이어감') { $script:exitCode } elseif ($entered) { '입장' } else { '시도를 다 씀' })
  return ('{0} · 눌림 {1} · {2}초 · 추적기 {3}번' -f $result, $script:enterPressed, ($script:now - $script:enterStart).TotalSeconds, [int]$script:enterReads['추적기'])
}
$popupHeld = @('sent', 'sent', 'user-active')   # 입장하기 눌림 → 팝업의 체크 눌림 → 팝업의 '입장하기' 에서 물러남
foreach ($where in '던전', '사냥터') {
  $limit = $(if ($where -eq '던전') { 5 } else { 4 })
  # 가. 기다린 적이 없으면 지금과 같음
  Check-Equal "R17 $where 입장: 기다린 적이 없으면 지금처럼 '안 보임 = 입장' (30초 로딩을 기다려 보지 않음)" (Invoke-EnterCase $where -Click 'sent') '입장 · 눌림 1 · 1.2초 · 추적기 0번'
  Check-Equal "R17 $where 입장: 늦게 넘어가면 지금처럼 2초 뒤 다시 읽고 입장" (Invoke-EnterCase $where -Click 'sent' -LeaveSeconds 2) '입장 · 눌림 1 · 3.2초 · 추적기 0번'
  Check-Equal "R17 $where 입장: 기다린 적 없이 안 먹히면 지금처럼 시도를 씀" (Invoke-EnterCase $where -Click (@('sent') * $limit) -AfterEnter 'options') "시도를 다 씀 · 눌림 $limit · $(3.2 * $limit)초 · 추적기 0번"
  Check-Equal "R17 $where 입장: 누르기 앞에서 기다린 것은 안 셈 (들어올 때 손을 대고 있음)" (Invoke-EnterCase $where -Click 'sent' -Touching $true) '입장 · 눌림 1 · 6.2초 · 추적기 0번'
  Check-Equal "R17 $where 입장: 물러난 뒤 다시 누른 때도 그 앞의 기다림은 안 셈" (Invoke-EnterCase $where -Click 'user-active', 'sent') '입장 · 눌림 1 · 6.2초 · 추적기 0번'
  # 나. 확인 팝업에서 손을 뗄 때까지 기다린 사이 팝업이 사라짐
  Check-Equal "R17 $where 입장: 확인 팝업에서 기다리는 사이 필드로 나감 → 입장으로 안 보고 멈춤" (Invoke-EnterCase $where -Click $popupHeld -AfterEnter 'popup' -AfterWait 'field') '멈춤4 · 눌림 1 · 22.8초 · 추적기 9번'
  Check-Equal "R17 $where 입장: 그때의 줄은 누르기 앞에서 기다린 때와 같은 한 줄" (Get-LogCount '확인되지 않습니다 - 입장하기를 다시 누르지 않고 정지합니다') 1
  Check-Equal "R17 $where 입장: 체크에서 물러나 기다리는 사이 필드로 나가도 멈춤" (Invoke-EnterCase $where -Click 'sent', 'user-active' -AfterEnter 'popup' -AfterWait 'field') '멈춤4 · 눌림 1 · 22.2초 · 추적기 9번'
  Check-Equal "R17 $where 입장: 곧바로 손을 떼 기다린 시간이 0 이어도 팝업이 사라졌으면 새로 봄 ('입장하기' 에서 물러남)" (Invoke-EnterCase $where -Click $popupHeld -AfterEnter 'popup' -AfterWait 'field' -YieldSeconds 0) '멈춤4 · 눌림 1 · 17.8초 · 추적기 9번'
  Check-Equal "R17 $where 입장: 곧바로 손을 떼 기다린 시간이 0 이어도 팝업이 사라졌으면 새로 봄 (체크에서 물러남)" (Invoke-EnterCase $where -Click 'sent', 'user-active' -AfterEnter 'popup' -AfterWait 'field' -YieldSeconds 0) '멈춤4 · 눌림 1 · 17.2초 · 추적기 9번'
  Check-Equal "R17 $where 입장: 그사이 사용자가 들어갔으면 추적기로 확인하고 입장" (Invoke-EnterCase $where -Click $popupHeld -AfterEnter 'popup' -AfterWait 'inside') '입장 · 눌림 1 · 6.8초 · 추적기 1번'
  Check-Equal "R17 $where 입장: 그사이 사용자가 눌러 로딩 중이면 안이 보일 때까지 보고 입장" (Invoke-EnterCase $where -Click $popupHeld -AfterEnter 'popup' -AfterWait 'enter' -LoadingSeconds 6) '입장 · 눌림 1 · 12.8초 · 추적기 4번'
  Check-Equal "R17 $where 입장: 팝업만 닫혀 옵션 화면이 그대로면 여섯 번 이어져도 시도를 안 쓰고 다시 누름" `
    (Invoke-EnterCase $where -Click ($popupHeld * 6 + @('sent', 'sent', 'sent')) -AfterEnter 'popup' -AfterWait 'options') '입장 · 눌림 8 · 55.6초 · 추적기 0번'
  # 다. 기다린 뒤 우리가 팝업의 '입장하기' 를 눌렀으면 그때부터 다시 셈 → 지금 판정 그대로
  Check-Equal "R17 $where 입장: 기다린 뒤 팝업의 '입장하기' 를 눌렀으면 지금 판정 (30초 로딩에도 안 멈춤)" (Invoke-EnterCase $where -Click ($popupHeld + 'sent') -AfterEnter 'popup') '입장 · 눌림 2 · 7.8초 · 추적기 0번'
  Check-Equal "R17 $where 입장: 그때도 늦게 넘어가면 2초 뒤 다시 읽음" (Invoke-EnterCase $where -Click ($popupHeld + 'sent') -AfterEnter 'popup' -LeaveSeconds 2) '입장 · 눌림 2 · 9.8초 · 추적기 0번'
  # 라. 누른 뒤의 읽기 안에서 다른 창이 걷히기를 기다림
  Check-Equal "R17 $where 입장: 확인 팝업을 찾다 가려진 동안 필드로 나감 → 멈춤" (Invoke-EnterCase $where -Click 'sent' -ReadWait @{ '팝업1' = 'field' }) '멈춤4 · 눌림 1 · 77.2초 · 추적기 9번'
  Check-Equal "R17 $where 입장: 옵션 화면이 남았는지 읽다 가려진 동안 필드로 나감 → 멈춤" (Invoke-EnterCase $where -Click 'sent' -ReadWait @{ '첫1' = 'field' }) '멈춤4 · 눌림 1 · 77.2초 · 추적기 9번'
  Check-Equal "R17 $where 입장: 2초 뒤의 둘째 읽기에서 가려진 동안 필드로 나가도 멈춤" (Invoke-EnterCase $where -Click 'sent' -LeaveSeconds 2 -ReadWait @{ '첫2' = 'field' }) '멈춤4 · 눌림 1 · 79.2초 · 추적기 9번'
  Check-Equal "R17 $where 입장: 그사이 사용자가 게임을 눌러 들어갔으면 추적기로 확인하고 입장" (Invoke-EnterCase $where -Click 'sent' -ReadWait @{ '첫1' = '손:inside' }) '입장 · 눌림 1 · 61.2초 · 추적기 1번'
  Check-Equal "R17 $where 입장: 손을 안 댄 채 가려졌다 걷히면 지금 판정 그대로 (추적기를 안 봄)" (Invoke-EnterCase $where -Click 'sent' -ReadWait @{ '첫1' = 'inside' }) '입장 · 눌림 1 · 61.2초 · 추적기 0번'
  Check-Equal "R17 $where 입장: 게임이 다시 보인 바로 뒤 글쇠 하나로 필드로 나감 (장부에는 안 남음) → 멈춤" (Invoke-EnterCase $where -Click 'sent' -ReadWait @{ '첫1' = '키:field' }) '멈춤4 · 눌림 1 · 77.2초 · 추적기 9번'
  Check-Equal "R17 $where 입장: 그 글쇠가 아무 일도 안 했으면 추적기로 확인하고 입장" (Invoke-EnterCase $where -Click 'sent' -ReadWait @{ '첫1' = '키:inside' }) '입장 · 눌림 1 · 61.2초 · 추적기 1번'
  # 한 번 누를 때마다 첫 화면을 읽는 수: 던전은 셋(제목 둘 + 다시 정할 때 하나), 사냥터는 다섯(단추 둘 + 읽는 사이 기다려 다시 읽은 둘 + 다시 정할 때 하나). 다시 정하지 않으면 하나씩 적음
  $touchTurn = $(if ($where -eq '던전') { 3 } else { 5 }); $touchedWaits = @{}; foreach ($press in 0..5) { $touchedWaits["첫$(1 + $press * $touchTurn)"] = '손:options' }
  Check-Equal "R17 $where 입장: 사용자가 게임을 눌러 걷은 뒤에도 옵션 화면이면 여섯 번 이어져도 시도를 안 씀" (Invoke-EnterCase $where -Click (@('sent') * 7) -AfterEnter (@('options') * 6 + 'enter') -ReadWait $touchedWaits) `
    "입장 · 눌림 7 · $(if ($where -eq '던전') { '380.4' } else { '392.4' })초 · 추적기 0번"
  $quietWaits = @{}; foreach ($press in 0..5) { $quietWaits["첫$(1 + $press * ($touchTurn - 1))"] = 'options' }
  Check-Equal "R17 $where 입장: 손을 안 댄 채 걷힌 뒤에도 옵션 화면이면 누르기가 안 먹힌 것이라 지금처럼 시도를 씀" (Invoke-EnterCase $where -Click (@('sent') * 7) -AfterEnter 'options' -ReadWait $quietWaits) `
    "시도를 다 씀 · 눌림 $limit · $(if ($where -eq '던전') { '316' } else { '260.8' })초 · 추적기 0번"
  # 다시 정하러 간 읽기에서 옵션 화면이 보이면 그 앞에 읽은 '안 보임' 으로 되돌아가지 않고 다시 누름
  Check-Equal "R17 $where 입장: 안 보임을 읽은 뒤 다시 정하는 사이 옵션 화면이 돌아오면 다시 누름" (Invoke-EnterCase $where -Click 'sent', 'sent' -ReadWait @{ '팝업1' = '손:loading'; '첫2' = 'options' }) '입장 · 눌림 2 · 124.4초 · 추적기 1번'
}
# 사냥터는 단추가 안 보이면 입력기 팝업이 덮은 것인지도 봅니다. 그 팝업을 읽다 기다렸으면 '팝업 없음' 은 새 화면의 것이고 '단추 없음' 은 옛 화면의 것이라 섞으면 안 됨 → 단추부터 다시 읽음
Check-Equal "R17 사냥터 입장: 입력기 팝업이 단추를 덮은 때, 손을 안 댄 채 그 팝업을 읽다 가려졌다 걷히니 단추가 보임 → 입장으로 안 보고 다시 누름" (Invoke-EnterCase '사냥터' -Click 'sent', 'sent' -AfterEnter 'ime', 'enter' -ReadWait @{ '입력기2' = 'options' }) '입장 · 눌림 2 · 64.4초 · 추적기 0번'
Check-Equal "R17 사냥터 입장: 입력기 팝업이 단추를 덮은 때, 그 팝업을 읽다 가려진 동안 필드로 나감 → 멈춤" (Invoke-EnterCase '사냥터' -Click 'sent' -AfterEnter 'ime' -ReadWait @{ '입력기2' = 'field' }) '멈춤4 · 눌림 1 · 77.2초 · 추적기 9번'
Check-Equal "R17 사냥터 입장: 단추가 사라진 것을 본 뒤 입력기 팝업을 읽다 화면이 끊기면 지금처럼 입장으로 보고 뒤의 대기(추적기)에 맡김" (Invoke-EnterCase '사냥터' -Click 'sent' -ReadWait @{ '입력기2' = 'lost' }) '입장 · 눌림 1 · 1.2초 · 추적기 0번'

# ── R17-마. 사냥터 난이도 정정 (2026-12-27 구현 리뷰) ─────────────────────────
# 누르기가 물러나면 기다린 뒤 첫 화면 단추 → 난이도 글자 → 고른 색을 차례로 읽어, 이미 골라져 있으면 누르지 않고 고른 것으로 칩니다. 글자와 색은 던전 화면에도 있습니다. 단추를 본 뒤
# 가려졌다 걷힌 화면의 글자와 색을 섞으면 다른 화면을 보고 '골라졌다' 고 하므로, 셋을 읽는 사이 기다렸으면 단추부터 다시 읽습니다. 그 고리를 그대로 잘라 돌립니다
$huntDiffBlocks = @(Find-Blocks -Match { $_ -is [System.Management.Automation.Language.WhileStatementAst] -and $_.Condition.Extent.Text.Contains('$htDiffRecheck') })
Check-Equal '자르기: 사냥터 난이도 정정 1곳' $huntDiffBlocks.Count 1
if ($huntDiffBlocks.Count -ne 1) { exit $fails }
$huntDiffBlock = ConvertTo-RunBlock (Get-InnerText $huntDiffBlocks[0])
function Invoke-HuntDiffCase {
  # 화면: first 첫 화면 · 아직 안 골라짐 / picked 첫 화면 · 골라짐 / dungeon 난이도 글자와 고른 색이 있는 다른 화면
  #   AfterHands 물러난 뒤 손을 뗄 때까지 기다린 뒤의 화면 · ReadWait '읽기 이름 + 차례' → 그 읽기 안에서 다른 창이 걷히기를 기다린 뒤의 화면 (판독 번호가 오름)
  param([string[]]$Click, [string]$AfterHands = 'first', [hashtable]$ReadWait = @{})
  function Read-DiffScreen {
    param([string]$Name, $Game)
    $script:diffReads[$Name] = 1 + [int]$script:diffReads[$Name]
    $after = $ReadWait["$Name$($script:diffReads[$Name])"]
    if ($after) { $script:captureFailSerial++; $script:diffScreen = $after }
    Note "$Name$(if ($after) { '(가려졌다 걷힘)' })" $Game
    return $script:diffScreen
  }
  function Find-HtEntryButtonPoint { param($Game) if ((Read-DiffScreen '단추' $Game) -ne 'dungeon') { return @{ X = 1; Y = 1 } }; return $null }
  function Find-GameTextPoint { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $SearchText, $ExactText) [void](Read-DiffScreen '글자' $Game); return @{ X = 510; Y = 120 } }
  function Test-DifficultySelectedAt { param($Game, $ScreenPoint) return ((Read-DiffScreen '색' $Game) -ne 'first') }
  function Confirm-DifficultySelected { param($Game, $ClickPoint, $Label, $RefindPoint) Note '눌린 뒤 확인' $Game; return $true }
  function Wait-UserYieldEnd {
    # 물러난 바로 뒤의 첫 부름만 정말 기다림. 그 뒤의 것은 손을 뗀 채라 바로 돌아오고 화면도 그대로
    param($Game, [string]$Context)
    Note "기다림($Context)" $Game
    $script:diffWaits++
    if ($script:diffWaits -eq 1) { $script:touching = $false; $script:diffScreen = $AfterHands }
  }
  Reset-World -Click $Click
  $script:diffReads = @{}; $script:diffScreen = 'first'; $script:diffWaits = 0; $script:captureFailSerial = 5
  $Game = $fakeGame; $htDifficulty = '어려움'; $difficultyKey = '어려움'; $difficultySearch = '어려'; $rgHtDifficulty = @(1, 2, 3, 4)
  $difficultyPoint = @{ X = 500; Y = 110 }; $htDiffConfirmed = $false
  try { . $huntDiffBlock } catch { $script:exitCode = "던짐: $($_.Exception.Message)" }
  return ('{0} | {1}' -f (Get-EventText), $(if ($script:exitCode -ne '이어감') { $script:exitCode } elseif ($htDiffConfirmed) { '골라짐' } else { '못 고름' }))
}
$diffHeld = "단추 → 앞으로 → 물러남 500,110 → 기다림(난이도 '어려움' 정정) → 치움"
$diffAgain = "기다림(난이도 '어려움' 정정) → 치움"
Check-Equal 'R17 사냥터 난이도 정정: 물러난 뒤 아직 안 골라져 있으면 새로 읽은 자리를 누름' (Invoke-HuntDiffCase -Click 'user-active', 'sent') `
  "$diffHeld → 단추 → 글자 → 색 → 단추 → 앞으로 → 누름 510,120 → 쉼900 → 눌린 뒤 확인 | 골라짐"
Check-Equal 'R17 사냥터 난이도 정정: 기다리는 사이 사용자가 골라 두었으면 누르지 않음' (Invoke-HuntDiffCase -Click 'user-active' -AfterHands 'picked') "$diffHeld → 단추 → 글자 → 색 | 골라짐"
Check-Equal 'R17 사냥터 난이도 정정: 단추를 읽는 사이 가려졌다 걷힌 것은 셋 다 걷힌 뒤에 읽은 것이라 그대로 이어 감' (Invoke-HuntDiffCase -Click 'user-active' -ReadWait @{ '단추2' = 'picked' }) `
  "$diffHeld → 단추(가려졌다 걷힘) → 글자 → 색 | 골라짐"
foreach ($read in '글자', '색') {
  $first = $(if ($read -eq '글자') { '글자(가려졌다 걷힘) → 색' } else { '글자 → 색(가려졌다 걷힘)' })
  $what = $(if ($read -eq '글자') { '글자를' } else { '색을' })
  Check-Equal "R17 사냥터 난이도 정정: 단추를 본 뒤 $what 읽다 가려졌다 걷히니 다른 화면 → 골라진 것으로 치지 않음" (Invoke-HuntDiffCase -Click 'user-active' -ReadWait @{ "${read}1" = 'dungeon' }) `
    "$diffHeld → 단추 → $first → $diffAgain → 단추 | 못 고름"
  Check-Equal "R17 사냥터 난이도 정정: $what 읽다 가려졌다 걷혔는데 첫 화면 그대로 골라져 있음 → 셋을 새로 읽고 골라짐" (Invoke-HuntDiffCase -Click 'user-active' -AfterHands 'picked' -ReadWait @{ "${read}1" = 'picked' }) `
    "$diffHeld → 단추 → $first → $diffAgain → 단추 → 글자 → 색 | 골라짐"
}

Check-Equal '모든 판독 · 누르기 · 기다림이 같은 게임 창을 봄' $script:badGame 0

# ══ 여기부터는 시간이 흐르는 가짜 세계 ═════════════════════════════════════════
# 위의 가짜들을 가짜 세계의 것으로 되돌리고, 읽는 입구와 그것을 쓰는 함수를 원문으로 돌립니다. 그림을 뜨는 줄 하나만 바꿔, 몇 번째로 찍었고 그때 덮여 있었는지를 색으로 남깁니다
. (Join-Path $PSScriptRoot 'sim_cover_world.ps1')
Add-Type -AssemblyName System.Drawing
$textCopyLine = '$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)'
$colorCopyLine = '$graphics.CopyFromScreen($point.X, $point.Y, 0, 0, $bitmap.Size)'
$copyLines = 0; $copyLeft = 0
foreach ($text in Import-WorkerFunctions -Names ($coverWorldFunctions + @('Focus-Game', 'Invoke-AutoRefocus', 'Get-GameRegionCapture', 'Get-GamePixel', 'Get-ScaledScreenPoint', 'Find-DgDifficultyPoint', 'Register-CaptureFailure', 'Register-CaptureSuccess', 'Invoke-GameWindowFit'))) {
  $copyLines += [regex]::Matches($text, [regex]::Escape($textCopyLine)).Count + [regex]::Matches($text, [regex]::Escape($colorCopyLine)).Count
  $text = $text.Replace($textCopyLine, 'Copy-WorldScreen $sourceGraphics').Replace($colorCopyLine, 'Copy-WorldScreen $graphics')
  $copyLeft += [regex]::Matches($text, 'CopyFromScreen\(').Count
  . ([scriptblock]::Create($text))
}
. $wrapFocus
Check-Equal '준비: 가짜 시계 1 · 멈춤 3 · 그림을 뜨는 줄 2 (진짜 화면을 읽는 줄 0)' ('{0} · {1} · {2} · {3}' -f $script:swappedClocks, $script:swappedExits, $copyLines, $copyLeft) '1 · 3 · 2 · 0'
if ($fails -gt 0) { exit $fails }   # 남은 채로 이어 가면 이 PC 의 진짜 화면을 읽습니다
$referenceWidth = 1272; $referenceHeight = 717; $ocrKoreanEngine = 'ko'
function Test-BlankCapture { param($Bitmap) return $false }
function Test-DesktopRenderingAlive { return $true }
function Get-SessionStationName { return '' }
function Get-CaptureFailInfo { param([string]$GameWindowIssue) return @{ Cause = 'copyFailed'; Message = "모의 실패($GameWindowIssue)" } }
function Get-CaptureRecoveryMessage { param([string]$FailCause) return '모의 복구' }
function Copy-WorldScreen {
  # 빨강 = 몇 번째로 찍었나 · 초록 200 = 그때 덮여 있었음. 찍은 때 살아 있던 그림들을 모아 두었다가 돌려준 것 말고는 모두 치웠는지 봅니다
  param($Graphics)
  $script:shots++
  Sync-World
  foreach ($name in 'sourceCapture', 'scaledCapture', 'bitmap') { $picture = Get-Variable -Name $name -ValueOnly -ErrorAction SilentlyContinue; if ($picture -is [System.Drawing.Bitmap]) { $script:pictures += $picture } }
  if ($script:shotFails -contains $script:shots) { throw '모의: 찍기 실패' }
  $Graphics.Clear([System.Drawing.Color]::FromArgb(255, $script:shots, $(if (@($script:world.Covers).Count -gt 0) { 200 } else { 0 }), 40))
}
function Get-ColorText { param($Color) return ('{0}번째 {1}' -f $Color.R, $(if ($Color.G -gt 100) { '덮인 화면' } else { '맨 화면' })) }
function Get-SerialText { return ('판독 +{0} · 끊김 +{1}' -f ($script:captureFailSerial - 7), ($script:captureLossSerial - 3)) }
function Invoke-Read {
  # 읽기를 한 번 돌리고 무엇을 돌려줬는지 · 몇 번 찍었는지 · 번호와 장부 · 물림 · 올린 때를 한 줄로
  param([scriptblock]$Do, [int[]]$Fails = @())
  $script:shots = 0; $script:pictures = @(); $script:shotFails = $Fails
  try { $output = @(. $Do) } catch { $output = @("던짐 '$($_.Exception.Message)'") }
  $got = $(if ($output.Count -ne 1) { "$($output.Count)개" } elseif ($null -eq $output[0]) { '빈 값' } elseif ($output[0] -is [System.Drawing.Color]) { Get-ColorText $output[0] }
    elseif ($output[0].PSObject.Properties['Bitmap']) { Get-ColorText $output[0].Bitmap.GetPixel([int]($output[0].ScaledWidth / 2), [int]($output[0].ScaledHeight / 2)) } else { "$($output[0])" })
  $left = @($script:pictures | Where-Object { try { [void]$_.GetPixel(0, 0); $true } catch { $false } })   # 치운 그림은 메서드가 던짐 (속성은 5.1 이 조용히 빈 값을 줌)
  $leftText = $(if ($left.Count -eq 0) { '0' } elseif ($left.Count -eq 1 -and $output[0].PSObject.Properties['Bitmap'] -and [object]::ReferenceEquals($left[0], $output[0].Bitmap)) { '돌려준 것만' } else { "$($left.Count)장" })
  foreach ($picture in $left) { $picture.Dispose() }
  return ('{0} · 찍기 {1} · 남은 그림 {2} · {3} · {4} · 물림 {5} · {6}' -f $got, $script:shots, $leftText, (Get-SerialText), (Get-LedgerText), $script:clickHoldAfterWait, (Get-RaiseText))
}
function Set-Minimized { param([bool]$On) $script:world.State = [int]$On; [HoneyNogiInput]::Minimized = $On }
$readText = { Get-GameRegionCapture -Game $fakeGame -ReferenceX 100 -ReferenceY 60 -RegionWidth 40 -RegionHeight 20 -Scale 2 }
$readColor = { Get-GamePixel -Game $fakeGame -ReferenceX 640 -ReferenceY 360 }

# ── R1 ~ R6. 글자 읽기 ──
Reset-World -Front
Check-Equal 'R1 안 가려짐: 한 번 찍고 끝' (Invoke-Read $readText) '1번째 맨 화면 · 찍기 1 · 남은 그림 돌려준 것만 · 판독 +0 · 끊김 +0 · 총 0 · 손댐 0 · 물림 False · 올림 []'
Reset-World -Front -Covers 'top14:chrome'
Check-Equal 'R1 작은 남는 창: 기다리지 않고 그대로 읽음' (Invoke-Read $readText) '1번째 덮인 화면 · 찍기 1 · 남은 그림 돌려준 것만 · 판독 +0 · 끊김 +0 · 총 0 · 손댐 0 · 물림 False · 올림 []'
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
Add-WorldEvent -At 5.2 -Do { Close-Covers }
Check-Equal 'R2 찍고 보니 가려짐 → 5.2초에 걷힘: 다시 찍은 것을 돌려주고 첫 그림은 치움 · 끊김으로는 안 셈' (Invoke-Read $readText) '2번째 맨 화면 · 찍기 2 · 남은 그림 돌려준 것만 · 판독 +1 · 끊김 +0 · 총 6 · 손댐 0 · 물림 True · 올림 []'
Check-Equal 'R2 걷힌 뒤 0.35초를 쉬고 커서를 치운 다음 찍음' ('{0}초 · 치움 {1}' -f (Get-WorldSeconds), $script:parks) '6.35초 · 치움 1'
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
Check-Equal 'R2 아무도 안 걷으면 손을 뗀 지 60초에 올린 뒤 다시 찍음' ((Invoke-Read $readText) -replace ' · 총.*물림', ' · 물림') '2번째 맨 화면 · 찍기 2 · 남은 그림 돌려준 것만 · 판독 +1 · 끊김 +0 · 물림 True · 올림 [50]'
Reset-World -IdleSeconds 10 -State 1
Add-WorldEvent -At 5.2 -Do { Set-Minimized $false }
Check-Equal 'R3 최소화 → 5.2초에 되살아남: 찍기 전에 기다렸다가 되살아난 화면을 찍음' (Invoke-Read $readText) '1번째 맨 화면 · 찍기 1 · 남은 그림 돌려준 것만 · 판독 +1 · 끊김 +0 · 총 6 · 손댐 0 · 물림 True · 올림 []'
Check-Equal 'R3 화면 끊김으로 적지 않음' ('{0} · {1}' -f $script:screenCaptureFailing, @($script:worldLogs | Where-Object { $_ -like '모의*' }).Count) 'False · 0'
Reset-World -IdleSeconds 10 -State 1
Check-Equal 'R3 아무도 안 되살리면 손을 뗀 지 60초에 올린 뒤 찍음' ((Invoke-Read $readText) -replace ' · 총.*물림', ' · 물림') '1번째 맨 화면 · 찍기 1 · 남은 그림 돌려준 것만 · 판독 +1 · 끊김 +0 · 물림 True · 올림 [50]'
Reset-World -IdleSeconds 100 -Covers 'plain100:chrome'
$script:coverWaitSuspended = $true
Check-Equal 'R4 진단을 모으는 중 가려짐: 안 기다리고 가려진 그대로' (Invoke-Read $readText) '1번째 덮인 화면 · 찍기 1 · 남은 그림 돌려준 것만 · 판독 +0 · 끊김 +0 · 총 0 · 손댐 0 · 물림 False · 올림 []'
Reset-World -IdleSeconds 100 -State 1
$script:coverWaitSuspended = $true
Check-Equal 'R4 진단을 모으는 중 최소화: 안 기다리고 지금처럼 끊김으로 적고 빈 값' (Invoke-Read $readText) '빈 값 · 찍기 0 · 남은 그림 0 · 판독 +1 · 끊김 +1 · 총 0 · 손댐 0 · 물림 False · 올림 []'
Check-Equal 'R4 최소화는 게임 창 문제로 적음' ('{0} · {1}' -f $script:screenCaptureFailing, $script:worldLogs[-1]) 'True · 모의 실패(minimized)'
Reset-World -IdleSeconds 100 -Covers 'plain100:chrome'
Check-Equal 'R5 찍기 실패: 가려져 있어도 기다리지 않고 지금의 화면 끊김 규칙대로' (Invoke-Read $readText -Fails 1) '빈 값 · 찍기 1 · 남은 그림 0 · 판독 +1 · 끊김 +1 · 총 0 · 손댐 0 · 물림 False · 올림 []'
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
Add-WorldEvent -At 5.2 -Do { Close-Covers }
$script:onPark = @({ Open-UserWindow 'plain100:chrome'; Add-WorldEvent -At ((Get-WorldSeconds) + 3.1) -Do { Close-Covers } })
Check-Equal 'R6 기다린 뒤 커서를 치우는 사이 또 가려짐: 한 번 더 기다린 뒤 찍음 (번호는 한 번만)' (Invoke-Read $readText) '2번째 맨 화면 · 찍기 2 · 남은 그림 돌려준 것만 · 판독 +1 · 끊김 +0 · 총 10 · 손댐 0 · 물림 True · 올림 []'
Check-Equal 'R6 커서도 다시 치움' $script:parks 2
# 걷힌 것을 본 뒤 다시 찍기 전에 게임이 꺼지거나 창이 사라짐: 기다리던 중과 똑같이 봅니다 - 그냥 찍으면 창 좌표를 못 읽어 최상위 catch 까지 갑니다 (2026-12-27 구현 리뷰)
$gameDies = { $script:world.State = 2; $script:world.Gone = $true }
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
Add-WorldEvent -At 5.2 -Do { Close-Covers }
Add-WorldEvent -At 6.2 -Do $gameDies
Check-Equal 'R6 걷힌 뒤 0.35초를 쉬는 사이 게임이 꺼짐: 바로 정상 정지(코드 4)' (Invoke-Read $readText) "던짐 '멈춤 4' · 찍기 1 · 남은 그림 0 · 판독 +0 · 끊김 +0 · 총 6 · 손댐 0 · 물림 False · 올림 []"
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
Add-Hands -From 5.2 -To 20
Add-WorldEvent -At 5.2 -Do { Set-GameFront }
Add-WorldEvent -At 15 -Do $gameDies
Check-Equal 'R6 게임을 눌러 걷고 계속 만지다 게임을 끔 (커서 치우기가 손이 멈추기를 기다리는 사이): 바로 정상 정지(코드 4)' ((Invoke-Read $readText) -split ' · ')[0] "던짐 '멈춤 4'"
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
Add-WorldEvent -At 5.2 -Do { Close-Covers }
Add-WorldEvent -At 6.2 -Do { $script:world.State = 2 }
Add-WorldEvent -At 16.2 -Do { $script:world.State = 0 }
Check-Equal 'R6 걷힌 뒤 창만 10초 없다가 돌아옴: 이어서 기다렸다가 찍음' ((Invoke-Read $readText) + " · $(Get-WorldSeconds)초") `
  '2번째 맨 화면 · 찍기 2 · 남은 그림 돌려준 것만 · 판독 +1 · 끊김 +0 · 총 16 · 손댐 0 · 물림 True · 올림 [] · 16.7초'
Reset-World -IdleSeconds 0.1 -Front
Check-Equal 'R1 나란히 두고 조작 중: 읽기는 안 기다림 (커서가 게임 위면 커서 치우기가 기다림)' (Invoke-Read $readText) '1번째 맨 화면 · 찍기 1 · 남은 그림 돌려준 것만 · 판독 +0 · 끊김 +0 · 총 0 · 손댐 0 · 물림 False · 올림 []'

# ── R23. 게임이 다시 보인 때부터 다시 찍기까지의 손 (2026-12-27 구현 리뷰) ──
# 걷힌 것을 본 뒤 0.35초(올렸으면 그 앞의 0.65초도)를 쉬고 찍습니다. 그사이 글쇠 하나로 옵션 화면을 닫고 필드로 나가면 손댐 장부에는 안 남습니다 - 올린 바로 뒤의 짧은 입력은 우리 입력의 여파로 보고
# 버리고, 커서가 게임 밖이면 커서 치우기도 안 기다립니다. 그대로 두면 옵션 화면이 안 보이는 것을 입장으로 치므로, '입장하기' 를 누른 뒤에 만졌을 수 있다는 표시(-1)를 세웁니다.
# 장부에는 더하지 않습니다 - 여파를 손으로 세면 파티원의 나가기 확인이 끊깁니다
function Get-EnterTouch {
  # 방금 '입장하기' 를 눌렀다고 두고 글자를 한 번 읽음. 값 = 만졌을 수 있다고 표시됐나 · 장부 · 올린 때
  [void](Invoke-Read $readText)
  return ('{0} · {1} · {2}' -f $(if ($script:enterSentTouchMs -eq -1) { '만졌을 수 있음' } elseif ($script:enterSentTouchMs -eq 2000) { '안 만짐' } else { "모르는 값($($script:enterSentTouchMs))" }), (Get-LedgerText), (Get-RaiseText))
}
$touchAfterRaise = { param([double]$Seconds) $script:touchDelay = $Seconds; $script:world.AfterFocus = @({ Add-WorldEvent -At ((Get-WorldSeconds) + $script:touchDelay) -Touch }) }   # 올리기가 돌아온 뒤 이만큼에 글쇠 하나
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
Check-Equal 'R23 1분 뒤 올림 · 아무도 안 만짐' (Get-EnterTouch) '안 만짐 · 총 51.16 · 손댐 0 · 올림 [50]'
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
. $touchAfterRaise 0.3
Check-Equal 'R23 올린 뒤 0.65초를 쉬는 사이 글쇠 하나' (Get-EnterTouch) '만졌을 수 있음 · 총 51.16 · 손댐 0 · 올림 [50]'
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
. $touchAfterRaise 0.85
Check-Equal 'R23 올려서 걷힌 것을 본 뒤 0.35초를 쉬는 사이 글쇠 하나' (Get-EnterTouch) '만졌을 수 있음 · 총 51.16 · 손댐 0 · 올림 [50]'
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
Add-Hands -From 0 -To 20
Check-Equal 'R23 가려진 동안 덮은 창에 글을 쓴 것은 게임을 만진 것이 아님 · 손을 뗀 지 1분에 올림' (Get-EnterTouch) '안 만짐 · 총 81.16 · 손댐 0 · 올림 [80]'
Reset-World -Covers 'top70:recorder'
. $touchAfterRaise 0.3
Add-WorldEvent -At 4.5 -Do { Close-Covers }
Check-Equal "R23 올려서 게임이 앞 창인데 '늘 위' 큰 창이 남은 때의 글쇠는 게임으로 들어감" (Get-EnterTouch) '만졌을 수 있음 · 총 4.86 · 손댐 0 · 올림 [0]'
Reset-World -Covers 'top70:recorder'
Add-WorldEvent -At 4.5 -Do { Close-Covers }
Check-Equal 'R23 〃 · 아무도 안 만짐' (Get-EnterTouch) '안 만짐 · 총 5.16 · 손댐 0 · 올림 [0]'
Reset-World -IdleSeconds 10 -Front -Covers 'top70:recorder'
Add-WorldEvent -At 4.5 -Do { Close-Covers }
Check-Equal "R23 게임이 처음부터 앞 창인 채 '늘 위' 큰 창이 떴다 사라짐 · 아무도 안 만짐" (Get-EnterTouch) '안 만짐 · 총 5 · 손댐 0 · 올림 []'
# 아래는 창이 저절로 사라지는 때 (손으로 걷으면 손댐 장부에 남음 - W6)
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
Add-WorldEvent -At 3 -Touch; Add-WorldEvent -At 5.2 -Do { Close-Covers }
Check-Equal 'R23 덮은 창에 글쇠 하나를 누른 뒤 창이 저절로 사라짐' (Get-EnterTouch) '안 만짐 · 총 6 · 손댐 0 · 올림 []'
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
$script:world.CursorAway = $true
Add-WorldEvent -At 5.2 -Do { Close-Covers }; Add-WorldEvent -At 6.2 -Touch
Check-Equal 'R23 저절로 사라진 것을 본 뒤 0.35초를 쉬는 사이 글쇠 하나 (커서는 게임 밖)' (Get-EnterTouch) '만졌을 수 있음 · 총 6 · 손댐 0 · 올림 []'
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
$script:world.CursorAway = $true
Add-WorldEvent -At 5.2 -Do { Close-Covers }; Add-WorldEvent -At 6.2 -Touch; Add-WorldEvent -At 6.3 -Do { Open-UserWindow 'plain100:chrome' }; Add-WorldEvent -At 9.4 -Do { Close-Covers }
Check-Equal 'R23 그 글쇠 바로 뒤 또 가려졌다 걷혀도 표시가 남음' (Get-EnterTouch) '만졌을 수 있음 · 총 10 · 손댐 0 · 올림 []'
Reset-World -IdleSeconds 10 -Front
[HoneyNogiInput]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Register-SelfInput
Open-UserWindow 'plain100:chrome'
Add-WorldEvent -At 0.6 -Do { Close-Covers }; Add-WorldEvent -At 0.8 -Touch
Check-Equal "R23 '입장하기' 를 누른 바로 뒤 떴다 사라진 창 · 사라진 뒤 1초 안의 글쇠 하나 (우리 입력의 여파로 버려짐)" (Get-EnterTouch) '만졌을 수 있음 · 총 1.7 · 손댐 0 · 올림 []'
Reset-World -IdleSeconds 100 -Front
$script:world.CursorAway = $true
Send-UserTouch
Check-Equal 'R23 안 가려져 기다리지 않은 읽기는 표시를 안 세움 (그 손은 고리의 양보가 맡음)' (Get-EnterTouch) '안 만짐 · 총 0 · 손댐 0 · 올림 []'

# ── R7. 색 읽기 · 난이도 자리 찾기 ──
Reset-World -Front
Check-Equal 'R7 색: 안 가려짐' (Invoke-Read $readColor) '1번째 맨 화면 · 찍기 1 · 남은 그림 0 · 판독 +0 · 끊김 +0 · 총 0 · 손댐 0 · 물림 False · 올림 []'
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
Add-WorldEvent -At 5.2 -Do { Close-Covers }
Check-Equal 'R7 색: 찍고 보니 가려짐 → 걷힌 뒤 다시 찍은 색' (Invoke-Read $readColor) '2번째 맨 화면 · 찍기 2 · 남은 그림 0 · 판독 +1 · 끊김 +0 · 총 6 · 손댐 0 · 물림 True · 올림 []'
Reset-World -IdleSeconds 10 -State 1
Add-WorldEvent -At 5.2 -Do { Set-Minimized $false }
Check-Equal 'R7 색: 최소화 → 되살아난 뒤 찍음 (던지지 않음)' (Invoke-Read $readColor) '1번째 맨 화면 · 찍기 1 · 남은 그림 0 · 판독 +1 · 끊김 +0 · 총 6 · 손댐 0 · 물림 True · 올림 []'
Reset-World -State 1
$script:coverWaitSuspended = $true
Check-Equal 'R7 색: 진단을 모으는 중 최소화면 지금처럼 던짐' (Invoke-Read $readColor) "던짐 '게임 창이 최소화되어 있습니다.' · 찍기 0 · 남은 그림 0 · 판독 +0 · 끊김 +0 · 총 0 · 손댐 0 · 물림 False · 올림 []"
Reset-World -Covers 'plain100:chrome'
Check-Equal 'R7 색: 찍기 실패는 지금처럼 던짐 · 안 기다림' (Invoke-Read $readColor -Fails 1) "던짐 '모의: 찍기 실패' · 찍기 1 · 남은 그림 0 · 판독 +0 · 끊김 +0 · 총 0 · 손댐 0 · 물림 False · 올림 []"
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
Add-WorldEvent -At 5.2 -Do { Close-Covers }
Check-Equal 'R7 색: 한 판정이 63번 읽어도 기다림은 가려진 한 번뿐' ((Invoke-Read { $covered = 0; foreach ($sample in 1..63) { if ((Get-GamePixel -Game $fakeGame -ReferenceX (600 + $sample) -ReferenceY 360).G -gt 100) { $covered++ } }; "덮인 색 $covered" }) + " · $(Get-WorldSeconds)초") `
  '덮인 색 0 · 찍기 64 · 남은 그림 0 · 판독 +1 · 끊김 +0 · 총 6 · 손댐 0 · 물림 True · 올림 [] · 6.35초'
function Get-GameRegionOcrWords { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine) $script:wordReads++; return @(@{ X = 540 + 100 * $script:wordReads; Y = 120 }) }   # 읽을 때마다 자리가 다름
function Select-DgDifficultyWord { param($Words, $Key, $HardX) $script:askedPills += "$Key $HardX"; foreach ($moment in @($script:onFound)) { . $moment }; $script:onFound = @(); return $Words[0] }
$findDifficulty = { $point = Find-DgDifficultyPoint -Game $fakeGame -Region @(30, 165, 200, 50) -Label '어려움' -HardX 140; "$($point.X),$($point.Y)" }
foreach ($case in @(@{ Name = '안 가려짐'; Moment = @(); Want = '740,170 · 글자 읽기 1 · 판독 +0 · 총 0 · 손댐 0'; Asked = '어려움 140' },
    @{ Name = '글자를 찾은 뒤 가려졌다 걷힘 → 처음부터 다시 찾은 자리'; Moment = @({ Open-UserWindow 'plain100:chrome'; Add-WorldEvent -At 3.1 -Do { Close-Covers } }); Want = '840,170 · 글자 읽기 2 · 판독 +1 · 총 4 · 손댐 0'; Asked = '어려움 140 → 어려움 140' },
    @{ Name = '글자를 찾은 뒤 최소화됐다 되살아남 → 던지지 않고 처음부터 다시 찾은 자리'; Moment = @({ Set-Minimized $true; Add-WorldEvent -At 3.1 -Do { Set-Minimized $false } }); Want = '840,170 · 글자 읽기 2 · 판독 +1 · 총 4 · 손댐 0'; Asked = '어려움 140 → 어려움 140' })) {
  Reset-World -IdleSeconds 10
  $script:wordReads = 0; $script:askedPills = @(); $script:onFound = $case.Moment
  $found = . $findDifficulty
  Check-Equal "R7 난이도: $($case.Name)" ('{0} · 글자 읽기 {1} · {2} · {3}' -f $found, $script:wordReads, ((Get-SerialText) -replace ' · 끊김.*$', ''), (Get-LedgerText)) $case.Want
  Check-Equal "R7 난이도: $($case.Name) - 찾을 때마다 처음에 받은 이름과 '어려움' 의 표준 자리를 씀" ($script:askedPills -join ' → ') $case.Asked
}

# ── R4 이어서. 진단을 모으는 함수 둘과 맨 끝 catch 는 가려져 있어도 기다리지 않는가 ──
# 멈추기로 정한 뒤 까닭을 모으는 자리입니다. 여기서 기다리면 사용자가 창을 치울 때까지 멈추지도 끝나지도 않습니다. 읽는 대역은 진짜 입구처럼 가려졌으면 기다립니다
function ConvertTo-NoCapture { param([string]$Text) return $Text.Replace('$diagGfx.CopyFromScreen(', '$null = @(').Replace('$diagBmp.Save(', '$null = @(') }   # 진단 그림은 뜨지도 저장하지도 않음
foreach ($name in 'Write-DgStageDiagnostics', 'Write-LifeDiagnostics') { . ([scriptblock]::Create((ConvertTo-NoCapture (Get-WorkerFunctionText -Name $name)))) }
$finalCatch = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.CatchClauseAst] -and $node.Parent.Parent.Parent -eq $workerAst }, $false))[-1]
$finalDiag = @($finalCatch.Body.Statements | Where-Object { $_.Extent.Text.Contains('$diagHud = Get-GameRegionOcrText') -or $_.Extent.Text.Contains('coverWaitSuspended') })
$finalDiagBlock = [scriptblock]::Create((ConvertTo-NoCapture (@($finalDiag | ForEach-Object { $_.Extent.Text }) -join "`n")))
Check-Equal '준비: 맨 끝 catch 의 진단 덩어리에 멈춤 · 진짜 화면을 뜨는 줄 없음' ('{0}/{1}' -f [regex]::Matches($finalDiagBlock.ToString(), '\bexit\b').Count, [regex]::Matches($finalDiagBlock.ToString(), 'CopyFromScreen\(').Count) '0/0'
$logDir = [IO.Path]::GetTempPath()
$config = $null; $diagBaseName = 'error_test'; $contentCategory = 'abyss'; $deepMode = $false
$rgNdStageMap = $rgDgOptStageMap = $rgLifeDetail = $rgEnterButton = $rgHomeEndEsc = @(1, 2, 3, 4)
function Get-ConfigInteger { return 0 }
function Read-AsEntry { param([string]$Name) $script:diagReads += $Name; if (Wait-GameUncoveredForRead -Game $fakeGame) { return (Read-AsEntry "$Name(다시)") }; return "읽음:$Name" }
function Get-GameRegionOcrWords { param($Game) [void](Read-AsEntry '낱말'); return @() }
function Get-GameRegionOcrText { param($Game) return (Read-AsEntry '글자') }
function Get-GameOcrText { param($Game) return (Read-AsEntry '하단') }
function Get-DgStageEnterButtonText { param($Game) return (Read-AsEntry '단추') }
function Get-LifeTargetRows { param($Game, $Scale) [void](Read-AsEntry '목록'); if ($script:diagThrows) { throw '모의: 읽다가 오류' }; return @() }
function Test-LifeWindowOpen { param($Game) [void](Read-AsEntry '창'); return $true }
function Test-LifeInfoScreen { param($Game) [void](Read-AsEntry '정보'); return $true }
$game = $fakeGame
foreach ($case in @(
    @{ Name = '구역 진단'; Do = { Write-DgStageDiagnostics -Game $fakeGame -Context '시험' }; Want = '낱말 단추' },
    @{ Name = '생활 진단'; Do = { Write-LifeDiagnostics -Game $fakeGame -Context '시험' }; Want = '목록 창 정보 글자' },
    @{ Name = '생활 진단 · 읽다가 오류'; Do = { $script:diagThrows = $true; Write-LifeDiagnostics -Game $fakeGame -Context '시험' }; Want = '목록' },
    @{ Name = '생활 진단 · 그림만'; Do = { Write-LifeDiagnostics -Game $fakeGame -Context '시험' -CaptureOnly }; Want = '' },
    @{ Name = '맨 끝 catch'; Do = { . $finalDiagBlock }; Want = '글자 글자 하단' })) {
  Reset-World -IdleSeconds 100 -Covers 'plain100:chrome'
  $script:diagReads = @(); $script:diagThrows = $false
  . $case.Do
  Check-Equal "R4 $($case.Name): 가려져 있어도 안 기다리고, 끝나면 기다림을 다시 켬" ('{0} · {1} · {2} · 끔 {3}' -f ($script:diagReads -join ' '), (Get-LedgerText), (Get-RaiseText), $script:coverWaitSuspended) "$($case.Want) · 총 0 · 손댐 0 · 올림 [] · 끔 False"
}

# ── R8 ~ R11. 판 시작 ──
# 워커 본문의 세 문장(가려졌으면 기다리고 올리기 · 접속 이름 적기 · 창 크기 맞추기)을 그대로 잘라 돌립니다. HONEYNOGI_FIRST_RUN 은 패널이 넘기는 표시입니다: '1' = [시작]을 눌러 띄운 판 · '0' = 저절로 이어진 판
$startRaise = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.IfStatementAst] -and $node.Clauses[0].Item1.Extent.Text.Contains('HONEYNOGI_FIRST_RUN') }, $false))
$startStatements = @()
if ($startRaise.Count -eq 1) {
  $siblings = @($startRaise[0].Parent.Statements)
  $startStatements = @($siblings | Select-Object -Skip ($siblings.IndexOf($startRaise[0])) -First 3)
}
$startShape = ($startStatements.Count -eq 3 -and $startStatements[1].Extent.Text.StartsWith('$script:windowStationName = ') -and $startStatements[2].Extent.Text -ceq '[void](Invoke-GameWindowFit -Game $game)')
Check-Equal '자르기: 판 시작 세 문장이 이 차례로 붙어 있음' ('{0} · {1}' -f $startRaise.Count, $startShape) '1 · True'
if (-not $startShape) { exit [Math]::Max($fails, 1) }
$startBlock = [scriptblock]::Create((@($startStatements | ForEach-Object { $_.Extent.Text }) -join "`n"))
$game = $fakeGame; $windowNormalize = $true; $windowMode = 'nearest'
function Invoke-Start {
  # 판 시작을 돌리고: 올린 때 · 기다린 시간 · 창 맞춤 · 끝난 때. FirstRun 이 $null 이면 표시 없음
  param($FirstRun)
  $env:HONEYNOGI_FIRST_RUN = $FirstRun
  try { $output = @(. $startBlock) } catch { $output = @("던짐 '$($_.Exception.Message)'") } finally { $env:HONEYNOGI_FIRST_RUN = $null }
  $moves = @([HoneyNogiInput]::Sent | Where-Object { $_ -like '창맞춤 *' } | ForEach-Object { $_.Substring(4) })
  return ('{0} · 총 {1} · 창맞춤 [{2}]{3}' -f (Get-RaiseText), (Format-Seconds ($script:userYieldTotalMs - 5000)), ($moves -join ', '), $(if ($output.Count) { " · 내보냄 $output" } else { '' }))
}
$firstRunBefore = $env:HONEYNOGI_FIRST_RUN
foreach ($case in @(@{ Name = "표시 '1'"; Run = '1' }, @{ Name = '표시 없음 (패널 없이 직접 켬)'; Run = $null })) {
  Reset-World -IdleSeconds 0.1 -Covers 'plain100:chrome'
  Check-Equal "R8 첫 판 · $($case.Name): 손을 대고 있어도 덮인 게임을 바로 올림" (Invoke-Start $case.Run) '올림 [0] · 총 0 · 창맞춤 []'
}
Reset-World -IdleSeconds 0.1 -Covers 'plain100:chrome' -RaiseWorks $false
Add-WorldEvent -At 15 -Do { $script:world.RaiseWorks = $true }
Check-Equal 'R8 첫 판 · 첫 올리기가 안 됨: 손을 뗀 지 2.5초면 다시, 그 뒤 8초마다' (Invoke-Start '1') '올림 [0, 3.02, 12.69, 22.36] · 총 22.5 · 창맞춤 []'
Check-Equal 'R8 첫 판 · 첫 올리기가 안 됨: 시작 줄은 손을 뗄 때까지로 적음' @($script:worldLogs | Where-Object { $_ -like '*기다립니다' })[0] '[안내] 다른 창(chrome)이 게임을 가리고 있습니다 - 걷히거나 손을 뗄 때까지 기다립니다'
# 아래 셋은 게임이 한 번이라도 앞 창이 된 것을 본 뒤입니다 - 그 뒤로는 서두르지 않고 정한 초(60)를 지킵니다
Reset-World -Covers 'plain100:chrome', 'top70:recorder' -RaiseWorks $false
$script:world.AfterFocus = @({ $script:world.RaiseWorks = $true })
Add-WorldEvent -At 10 -Touch -Do { Open-UserWindow 'plain100:notepad' }
Add-WorldEvent -At 12 -Touch -Do { $script:world.Covers = @($script:world.Covers | Where-Object { $_.Kind -ne 'top' }) }
Check-Equal "R8 첫 판 · 다시 올려 앞 창이 됐는데 '늘 위' 큰 창이 남음 → 사용자가 12초에 다른 창으로 덮고 그 창을 치움: 60초 뒤" (Invoke-Start '1') '올림 [0, 1.02, 72.18] · 총 72.32 · 창맞춤 []'
Reset-World -Covers 'plain100:chrome' -RaiseWorks $false
$script:world.AfterFocus = @({ $script:world.RaiseWorks = $true; $script:world.AfterFocus = @({ Add-WorldEvent -At ((Get-WorldSeconds) + 0.3) -Touch -Do { Open-UserWindow 'plain100:notepad' } }) })
Check-Equal 'R8 첫 판 · 다시 올려 앞 창이 된 바로 뒤(1.83초) 다시 덮고 손을 뗌: 60초 뒤' (Invoke-Start '1') '올림 [0, 1.02, 61.88] · 총 62.02 · 창맞춤 []'
Reset-World -IdleSeconds 0.1 -Covers 'plain100:chrome', 'top70:recorder' -RaiseWorks $false
Add-Hands -From 0 -To 2
Add-WorldEvent -At 2 -Touch -Do { Set-GameFront; $script:world.RaiseWorks = $true }
Add-WorldEvent -At 64 -Do { Close-Covers }
Check-Equal "R8 첫 판 · 첫 올리기가 안 됨 → 사용자가 2초에 게임을 눌러 앞 창이 됐는데 '늘 위' 큰 창이 남음: 다음 올리기는 60초 뒤" (Invoke-Start '1') '올림 [0, 62.02] · 총 63.16 · 창맞춤 []'
Reset-World
$script:world.AfterFocus = @({ Open-UserWindow 'plain100:chrome'; Send-UserTouch })
Check-Equal 'R8 첫 판 · 첫 올리기가 됨 → 돌아온 바로 뒤(0.51초) 보통 창이 덮고 손을 뗌: 60초 뒤' (Invoke-Start '1') '올림 [0, 61.21] · 총 61.16 · 창맞춤 []'
Reset-World -RaiseWorks $false
Check-Equal 'R8 첫 판 · 첫 올리기가 안 됐지만 안 가려짐: 기다리지 않고 이어 감' (Invoke-Start '1') '올림 [0] · 총 0 · 창맞춤 []'
$script:world.RaiseWorks = $true
Open-UserWindow 'plain100:chrome'; Send-UserTouch
[void](Wait-GameUncoveredForRead -Game $fakeGame)
Check-Equal 'R8 〃 · 나중에(1.02초) 가려지면 그때는 60초 뒤' (Get-RaiseText) '올림 [0, 61.72]'

$oddWindow = New-Object HoneyNogiInput+RECT
$oddWindow.Left = 100; $oddWindow.Top = 50; $oddWindow.Right = 1400; $oddWindow.Bottom = 767   # 1300x717 - 비율이 틀어진 창
Reset-World -IdleSeconds 10 -Covers 'plain100:chrome'
[HoneyNogiInput]::Window = $oddWindow
Check-Equal 'R9 이어진 판 · 가려짐: 기다린 뒤 올리고, 창 크기는 그 뒤에 맞춤' (Invoke-Start '0') '올림 [50, 51.16] · 총 51.16 · 창맞춤 [1300x733@100,50]'
Reset-World -IdleSeconds 0.1
Check-Equal 'R10 이어진 판 · 나란히 두고 조작 중: 안 기다리고 안 올림' (Invoke-Start '0') '올림 [] · 총 0 · 창맞춤 []'
Reset-World -IdleSeconds 5
Check-Equal 'R10 이어진 판 · 나란히 · 손을 뗌: 지금처럼 바로 올림' (Invoke-Start '0') '올림 [0] · 총 0 · 창맞춤 []'
Reset-World -IdleSeconds 10 -State 1
Check-Equal 'R11 이어진 판 · 최소화된 채: 60초 뒤 되살아나 이어 감 · 크기는 되살린 뒤에 재서 안 바뀜' (Invoke-Start '0') '올림 [50, 51.16] · 총 51.16 · 창맞춤 []'
$env:HONEYNOGI_FIRST_RUN = $firstRunBefore

# ── 시작할 때의 '던전 안' 판정 (던전 · 심층 / 사냥터) ──
# 추적기와 HUD 를 이어서 읽어 정합니다. 둘 사이에 가려져 기다리는 동안 밖으로 나가면 옛 추적기와 새 HUD 가 섞여, 필드에서 클리어를 기다리다 오류로 끝납니다. 워커의 그 if 문을 그대로 잘라 돌립니다
function Get-StartJudge {
  param([string]$Condition, [string]$Log)
  $found = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.IfStatementAst] -and $node.Clauses[0].Item1.Extent.Text -ceq $Condition -and $node.Extent.Text.Contains($Log) }, $true))
  if ($found.Count -ne 1) { throw "시작 판정을 못 찾음($($found.Count)곳): $Log" }
  return [scriptblock]::Create($found[0].Extent.Text)
}
$startJudges = @{
  '던전' = Get-StartJudge '-not $onOptionsScreen -and -not $onSelectionScreen' '시작: 던전 안 상태 감지'
  '사냥터' = Get-StartJudge '-not $onEntryScreen' '시작: 사냥 진행 중 감지'
}
$trackerTexts = @{ '던전' = '룬다 1층 1구역 클리어'; '사냥터' = '몬스터 소탕 45회' }
$rgQuestTracker = @(1, 2, 3, 4); $ptClearCenter = @(636, 358)
function Invoke-StartJudge {
  param([string]$Where, [string]$Screen, [hashtable]$Moments = @{})
  function Get-GameRegionOcrText { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine) switch (Read-World '추적기') { 'inside' { return $trackerTexts[$Where] } 'field' { return '주간 목표 모험가 길드의 정기 의뢰' } }; return '' }
  function Test-HomeEndEscHud { param($Game) return ((Read-World 'HUD') -in @('inside', 'field')) }
  function Find-DgRetryButtonPoint { param($Game) return $null }
  function Find-HtNewMissionPoint { param($Game) return $null }
  function Test-DungeonClearPrompt { param($Game) return $false }
  Reset-World -IdleSeconds 10 -Front
  Set-Reads $Screen $Moments
  $Game = $fakeGame; $script:contentTag = "[$Where]"; $titleText = '제목'
  $onOptionsScreen = $false; $onSelectionScreen = $false; $onEntryScreen = $false; $insideAlready = $false; $onResultScreen = $false
  try { . $startJudges[$Where]; $end = $(if ($insideAlready) { '던전 안' } else { '아님' }) } catch { $end = "던짐 '$(($_.Exception.Message -split '\.')[0])'" }
  return ('{0} · 추적기 {1} · HUD {2}' -f $end, [int]$script:readCounts['추적기'], [int]$script:readCounts['HUD'])
}
foreach ($where in '던전', '사냥터') {
  Check-Equal "시작 판정 ${where}: 안에서 시작" (Invoke-StartJudge $where 'inside') '던전 안 · 추적기 1 · HUD 1'
  Check-Equal "시작 판정 ${where}: HUD 를 읽다 가려진 동안 필드로 나감 → 옛 추적기로 '던전 안' 이라 하지 않음" (Invoke-StartJudge $where 'inside' @{ HUD1 = { Add-Cover 5.1 'field' } }) "던짐 '$where 화면이 아닙니다' · 추적기 2 · HUD 2"
  Check-Equal "시작 판정 ${where}: HUD 를 읽다 가려졌지만 그대로 안 → 둘 다 다시 읽고 이어 감 (오류로 안 끝남)" (Invoke-StartJudge $where 'inside' @{ HUD1 = { Add-Cover 5.1 'inside' } }) '던전 안 · 추적기 2 · HUD 2'
  Check-Equal "시작 판정 ${where}: 추적기를 읽다 가려진 동안 안으로 들어감" (Invoke-StartJudge $where 'field' @{ 추적기1 = { Add-Cover 5.1 'inside' } }) '던전 안 · 추적기 2 · HUD 2'
  Check-Equal "시작 판정 ${where}: 두 번 이어서 가려지면 걷힌 뒤까지 다시" (Invoke-StartJudge $where 'inside' @{ HUD1 = { Add-Cover 5.1 'inside' }; HUD2 = { Add-Cover 5.1 'field' } }) "던짐 '$where 화면이 아닙니다' · 추적기 3 · HUD 3"
  Check-Equal "시작 판정 ${where}: 화면이 안 찍힌 것은 지금처럼 그대로 정함 (다시 읽지 않음)" (Invoke-StartJudge $where 'inside' @{ HUD1 = 'lost' }) "던짐 '$where 화면이 아닙니다' · 추적기 1 · HUD 1"
}

# ── R23 이어서. '입장하기' 를 누른 뒤 가려졌다 올린 판을 처음부터 끝까지 ──
# R17-라는 표시가 선 뒤만, 위의 R23 은 표시를 세우는 것만 봅니다. 여기서는 입장하기 고리 · 읽는 입구 · 올리기를 모두 원문으로 이어 돌립니다
function Invoke-WorldEnter {
  # 누른 바로 뒤 창 하나가 저절로 떠서 게임을 덮고, 그 뒤에서 게임은 안으로 들어감. 손을 뗀 지 1분에 게임을 올리고, KeyTo 가 있으면 그 0.3초 뒤 글쇠 하나로 그 화면으로 나감
  param([string]$Where, [string]$KeyTo = '')
  function Read-DgTitleText { param($Game) if ((Read-World '첫') -eq 'options') { return '<룬다 1층 1구역' }; return '' }
  function Find-HtEntryButtonPoint { param($Game) if ((Read-World '첫') -eq 'options') { return @{ X = 1; Y = 1 } }; return $null }
  function Test-DgImePopupVisible { param($Game) [void](Read-World '입력기'); return $false }
  function Resolve-DgEnterConfirmPopup { param($Game) return $false }
  function Get-GameRegionOcrText { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine) switch (Read-World '추적기') { 'inside' { return $trackerTexts[$Where] } 'field' { return '주간 목표 모험가 길드의 정기 의뢰' } }; return '' }
  function Test-HomeEndEscHud { param($Game) return ((Read-World 'HUD') -in @('inside', 'field')) }
  function Click-GamePoint {
    param($Game, $ReferenceX, $ReferenceY)
    $script:enterPressed++; $script:lastClickPerformed = $true; $script:lastClickSkipReason = ''
    [HoneyNogiInput]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Register-SelfInput
    $script:screenName = 'inside'; Open-UserWindow 'plain100:chrome'
    if ($KeyTo) { $script:keyTo = $KeyTo; $script:world.AfterFocus = @({ Add-WorldEvent -At ((Get-WorldSeconds) + 0.3) -Touch -Do { $script:screenName = $script:keyTo } }) }
  }
  Reset-World -IdleSeconds 10 -Front
  Set-Reads 'options'
  $script:exitCode = '이어감'; $script:enterPressed = 0; $script:contentTag = "[$Where]"
  $Game = $fakeGame; $entered = $false; $imePopupWaitTotal = 0; $coinFallbackDone = $false; $lootFallbackDone = $false
  $ndUseCoin = $false; $htUseCoin = $false; $effectiveCoin = $false; $effectiveLoot = $false; $htLootFallback = $false
  $ptDgEnterFinal = @(1100, 655); $rgDgTitle = @(1, 2, 3, 4); $rgQuestTracker = @(1, 2, 3, 4); $ocrKoreanEngine = $null
  try { . $enterLoopBlocks[$Where] } catch { $script:exitCode = "던짐: $($_.Exception.Message)" }
  $result = $(if ($script:exitCode -ne '이어감') { $script:exitCode } elseif ($entered) { '입장' } else { '시도를 다 씀' })
  return ('{0} · 눌림 {1} · {2}초 · 추적기 {3}번 · {4}' -f $result, $script:enterPressed, (Get-WorldSeconds), [int]$script:readCounts['추적기'], (Get-RaiseText))
}
# 시각: 누르기 앞의 올리기 0.51 + 쉼 1.2 = 1.71초에 첫 읽기 → 1초마다 보다가 손을 뗀 지 60초를 넘긴 50.71초에 올림 0.51 + 쉼 0.65 + 0.35 = 52.22초에 다시 찍음.
#   글쇠가 있으면 커서를 치우며 그 글쇠를 두 번 다시 보는 0.7초(우리 입력의 여파로 버림)와 추적기를 2초마다 보는 16초(한도 15초)가 더해짐
foreach ($where in '던전', '사냥터') {
  Check-Equal "R23 $where 입장: 누른 바로 뒤 가려졌다가 1분 뒤 올림 · 아무도 안 만짐 → 지금처럼 바로 입장" (Invoke-WorldEnter $where) '입장 · 눌림 1 · 52.22초 · 추적기 0번 · 올림 [0, 50.71]'
  Check-Equal "R23 $where 입장: 올린 0.3초 뒤 글쇠 하나로 필드로 나감 → 입장으로 치지 않고 멈춤 (필드에서 클리어를 기다리지 않음)" (Invoke-WorldEnter $where -KeyTo 'field') '멈춤4 · 눌림 1 · 68.92초 · 추적기 9번 · 올림 [0, 50.71]'
}

# ── R12 · R13 · R19 ~ R22. '어비스' 와 '다른 던전 가기' 를 누른 뒤의 확인 고리 ──
# 워커의 문장(누른 증거를 남기는 줄 ~ 2초 쉼 ~ 확인 고리)을 그대로 잘라, 방금 그 단추를 누른 때부터 돌립니다. 증거를 견주는 함수와 1분 시계도 원문입니다
foreach ($text in Import-WorkerFunctions -Names 'Test-AbyssSelectionProvenance', 'Set-AbyssMemberClock', 'Get-CaptureFailTotalMs') { . ([scriptblock]::Create($text)) }
function Get-ConfirmBlock {
  param([string]$Function, [string]$Evidence, [string]$Loop)
  $body = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $Function }, $true))[0].Body
  $first = @($body.FindAll({ param($node) $node -is [System.Management.Automation.Language.AssignmentStatementAst] -and $node.Extent.Text -ceq $Evidence }, $true))
  if ($first.Count -ne 1) { throw "증거 줄을 못 찾음($($first.Count)): $Evidence" }
  $statements = @($first[0].Parent.Statements)
  $from = $statements.IndexOf($first[0])
  $to = -1
  for ($index = $from; $index -lt $statements.Count; $index++) { if ($statements[$index].Extent.Text.Contains($Loop)) { $to = $index; break } }
  if ($to -lt 0) { throw "확인 고리를 못 찾음: $Loop" }
  return [scriptblock]::Create((@($statements[$from..$to] | ForEach-Object { $_.Extent.Text }) -join "`n"))
}
$confirmBlocks = @{
  '어비스' = Get-ConfirmBlock 'Return-ToAbyssSelection' '$selectionExpected = $true' 'foreach ($abyssOpenTry in 1..6)'
  '다른 던전 가기' = Get-ConfirmBlock 'Wait-AbyssOtherSelection' '$otherExpected = $true' 'foreach ($confirmTry in 1..6)'
}
function Invoke-ConfirmCase {
  # Before = 단추를 누르기 앞서 사람이 만진 지 몇 초인가 · Scene = 누른 뒤 일어날 일 · OpensAt = 선택 화면이 열리는 때
  # 값 = 확인됨 / 버림(선택 화면을 봤는데 증거가 깨짐) / 못 봄 · 꿀비노기가 올린 때 · 끝난 때 · 확인 고리 표시
  param([string]$Where, [double]$Before = 10, [scriptblock]$Scene = { }, [double]$OpensAt = 1.5)
  function Test-AbyssSelectionScreen { param($Game) $name = Read-World '선택'; if ($script:confirmThrows) { throw '모의: 읽다가 오류' }; if ($name -eq 'selection') { $script:selectionSeen = $true; return $true }; return $false }
  function Test-AbyssMenu { param($Game) return ((Read-World '메뉴') -eq 'menu') }
  Reset-World -IdleSeconds $Before -Front
  Set-Reads 'opening'
  $script:selectionSeen = $false
  [HoneyNogiInput]::LastInput = [HoneyNogiInput]::Now; Register-SelfInput   # 방금 누른 것은 꿀비노기
  Add-WorldEvent -At $OpensAt -Do { $script:screenName = 'selection' }
  . $Scene
  $Game = $fakeGame; $selectionConfirmed = $false; $selectionExpected = $false; $otherExpected = $false; $otherSends = 1
  $selectClock = @{ LimitSeconds = 180 }
  try { $output = @(. $confirmBlocks[$Where]) } catch { return "던짐 · 표시 $($script:coverConfirmWindow)" }
  $confirmed = $selectionConfirmed -or ($output.Count -eq 1 -and $output[0].Result -eq 'confirmed')
  $script:evidenceAlive = Test-AbyssSelectionProvenance -Expected ($selectionExpected -or $otherExpected) -ExpectedSerial $(if ($Where -eq '어비스') { $selectionExpectedSerial } else { $otherExpectedSerial }) `
    -ExpectedYieldMs $(if ($Where -eq '어비스') { $selectionExpectedYieldMs } else { $otherExpectedYieldMs }) -ReferenceSerial $script:captureLossSerial -YieldMs ([double]$script:userTouchTotalMs)
  return ('{0} · {1} · {2}초 · 표시 {3}' -f $(if ($confirmed) { '확인됨' } elseif ($script:selectionSeen) { '버림' } else { '못 봄' }), (Get-RaiseText), (Get-WorldSeconds), $script:coverConfirmWindow)
}
# 때를 세는 법: 단추를 누른 0초 → 2초 쉼 → 1초 쉬고 3초에 읽음 → 1초의 손이 '우리가 누른 여파' 인지 0.7초 보고 3.7초부터 1초마다 봄 → 걷힌 것을 본 뒤 0.35초.
#   올리면 0.51초(80 + 80 + 350ms) + 0.65초 뒤에 걷힌 것을 봄
$coverAt1 = { Add-WorldEvent -At 1 -Touch -Do { Open-UserWindow 'plain100:chrome' } }   # 사용자가 1초에 다른 창을 게임 위에 띄움 (그 누르기도 사람의 입력)
foreach ($where in '어비스', '다른 던전 가기') {
  $number = $(if ($where -eq '어비스') { 'R12' } else { 'R13' })
  Check-Equal "$number '$where' 뒤: 안 가려짐 (앞서 가려진 적이 있어 판독 번호와 끊김 번호가 다른 워커)" (Invoke-ConfirmCase $where) '확인됨 · 올림 [] · 3초 · 표시 False'
  Check-Equal "$number '$where' 뒤: 1분 가려진 채 두면 올린 뒤 확인됨" (Invoke-ConfirmCase $where -Scene $coverAt1) '확인됨 · 올림 [61.7] · 63.21초 · 표시 False'
  Check-Equal "$number '$where' 뒤: 가렸다가 20초에 게임을 눌러 돌아와도 확인됨" (Invoke-ConfirmCase $where -Scene { . $coverAt1; Add-WorldEvent -At 20.4 -Touch -Do { Set-GameFront } }) '확인됨 · 올림 [] · 21.05초 · 표시 False'
  foreach ($before in 10, 600) {
    Check-Equal "R19 '$where' 뒤: 1초에 가렸다가 4초에 게임을 눌러 돌아옴 · 그 앞에 만진 지 ${before}초" (Invoke-ConfirmCase $where -Before $before -Scene { . $coverAt1; Add-WorldEvent -At 3.9 -Touch -Do { Set-GameFront } }) '확인됨 · 올림 [] · 5.05초 · 표시 False'
  }
  Check-Equal "R20 '$where' 뒤: 돌아온 뒤 40초를 계속 만져도 커서 치우기를 기다리지 않고 곧바로 확인" (Invoke-ConfirmCase $where -Scene { . $coverAt1; Add-WorldEvent -At 3.9 -Touch -Do { Set-GameFront }; Add-Hands -From 3.9 -To 44 }) '확인됨 · 올림 [] · 5.05초 · 표시 False'
  Check-Equal "R21 '$where' 뒤: 게임이 앞 창인데 '늘 위' 창이 가린 채, 올린 지 2.5초가 지나 게임을 5초 만짐 → 버림" `
    (Invoke-ConfirmCase $where -Scene { Add-WorldEvent -At 1 -Touch -Do { Open-UserWindow 'top70:recorder' }; Add-Hands -From 70 -To 75; Add-WorldEvent -At 75.2 -Do { Close-Covers } }) '버림 · 올림 [61.7] · 76.21초 · 표시 False'
  [void](Invoke-ConfirmCase $where -OpensAt 100)
  $aliveAtEnd = $script:evidenceAlive
  $touchFrom = Get-WorldSeconds
  Add-Hands -From $touchFrom -To ($touchFrom + 3)
  Wait-UserYieldEnd -Game $fakeGame -Context '시험'
  Check-Equal "R22 '$where' 뒤: 확인 고리가 끝난 뒤 손을 대면 지금처럼 손댐으로 셈 (증거가 깨짐) · 표시도 내려가 있음" ('{0} · {1} · 표시 {2}' -f $aliveAtEnd, ([double]$script:userTouchTotalMs -gt 2000), $script:coverConfirmWindow) 'True · True · 표시 False'
}
$script:confirmThrows = $true
Check-Equal "R22 '어비스' 뒤: 읽다가 오류로 나가도 표시가 내려감" (Invoke-ConfirmCase '어비스') '던짐 · 표시 False'
$script:confirmThrows = $false

# ── R14. 파티원 '나가기' 뒤에 가려짐 (손은 안 댐) ──
# 퇴장 절차 함수를 통째로 원문으로 돌립니다. 화면은 이름 하나이고, 다섯 판독이 저마다 그때의 화면을 읽습니다
$leaveValues = @('memberFieldSettleSeconds', 'memberLeaveLimitSeconds', 'memberSweepStreakLimit', 'ptMemberPanelCollapse', 'abyssLocationMarkers', 'abyssLocationNameFragments', 'abyssLocationClearTokens', 'abyssLocationClearSkipPrefixes',
  'abyssLocationClearProgressPattern', 'abyssLocationTimerPattern', 'allDungeonKeywords')
$leaveAssignments = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($leaveValues -contains $_.Left.Extent.Text.TrimStart('$')) })
if ($leaveAssignments.Count -ne $leaveValues.Count) { throw "소스의 값 $($leaveValues.Count)개 가운데 $($leaveAssignments.Count)개만 찾음" }
foreach ($assignment in $leaveAssignments) { . ([scriptblock]::Create($assignment.Extent.Text)) }
foreach ($text in Import-WorkerFunctions -Names 'Invoke-AbyssMemberLeave', 'New-AbyssMemberLeaveTransition', 'Update-AbyssMemberLeaveTransition', 'New-AbyssMemberClock', 'Update-AbyssMemberClockFreeze', 'Test-AbyssMemberClockExpired',
    'Get-FreezeAdjustedDeadline', 'Get-YieldAdjustedDeadline', 'Resolve-AbyssMemberScreen', 'Resolve-AbyssLocationSample', 'Get-AbyssLocationFragmentScope', 'Test-AbyssLocationFragment', 'Test-AbyssLocationClearFragment', 'Test-InDungeonQuest',
    'Get-AbyssReadyButtonState', 'Test-AbyssPanelOverRewardText', 'Test-AbyssMemberReward', 'Test-AbyssMemberRewardText', 'Test-AbyssEntryWaitingText', 'Test-AbyssRewardText', 'Select-AbyssMemberLeaveWord', 'Select-AbyssEntryWaitingAnchor', 'Select-AbyssExitWord') { . ([scriptblock]::Create($text)) }
Check-Equal '준비: 확정 폭 12초 · 확인 한도 60초 (소스의 값)' "$memberFieldSettleSeconds · $memberLeaveLimitSeconds" '12 · 60'
$rgClearExit = @(1, 2, 3, 4); $rgPartyEnterBtn = @(1, 2, 3, 4)
$bottomWords = @{   # 화면 이름 → 하단에서 읽히는 낱말
  'reward' = @(@{ Text = '나가기'; X = 515; Y = 654 }, @{ Text = '파티장이'; X = 640; Y = 654 }, @{ Text = '선택'; X = 700; Y = 654 })
  'panel' = @(@{ Text = '화면을'; X = 600; Y = 690 }, @{ Text = '누르면'; X = 650; Y = 690 })
  'folded' = @(@{ Text = '나가기'; X = 515; Y = 654 }, @{ Text = '입장'; X = 700; Y = 654 }, @{ Text = '대기'; X = 743; Y = 654 }, @{ Text = '중'; X = 760; Y = 654 })
}
function Invoke-LeaveCase {
  # Clicks = 누르면 바뀌는 화면 ('화면:점X' → 장면 조각). 값 = 결과 · 화면 · 누른 것(때) · 끝난 때 · 끝 로그의 종류
  param([string]$Start, [hashtable]$OnClick, [scriptblock]$Scene = { }, [int]$Limit = 60)
  function Invoke-PurchasePopupSweep { param($Game) return $false }
  function Get-BottomWords { param([string]$Screen) return @($bottomWords[$Screen] | Where-Object { $_ }) }
  function Test-DungeonClearPrompt { param($Game) $script:lastClearPromptText = (@(Get-BottomWords (Read-World '하단') | ForEach-Object { $_.Text }) -join ''); return $false }
  function Get-AbyssPanelKind { param($Game) if ((Read-World '패널') -eq 'panel') { return 'ready' }; return 'none' }
  function Test-HomeEndEscHud { param($Game) return ((Read-World 'HUD') -in @('field', 'inside')) }
  function Get-GameRegionOcrText {
    param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine)
    switch (Read-World '글자') { 'inside' { return '허상의 정박지 클리어' } 'field' { return '[주간 목표] 모험가 길드의 정기 의뢰' } 'panel' { return '준비 완료' } }
    return ''
  }
  function Get-GameRegionOcrWords { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine) return (Get-BottomWords (Read-World '낱말')) }
  function Click-GamePoint {
    param($Game, $ReferenceX, $ReferenceY)
    $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''
    if ((Test-GameCovered -Game $Game) -or (Test-UserRecentlyActive)) { $script:lastClickSkipReason = 'user-active'; return }
    $script:lastClickPerformed = $true
    [HoneyNogiInput]::LastInput = [HoneyNogiInput]::Now; Register-SelfInput
    $what = "$($script:screenName):$ReferenceX"
    $script:leaveClicks += ('{0}@{1}' -f $what, (Get-WorldSeconds))
    if ($OnClick[$what]) { . $OnClick[$what] }
  }
  $memberLeaveLimitSeconds = $Limit
  Reset-World -IdleSeconds 100 -Front
  Set-Reads $Start
  $script:leaveClicks = @()
  $script:captureFailTotalMs = 0
  . $Scene
  $result = Invoke-AbyssMemberLeave -Game $fakeGame -Reason 'last-run'
  $kinds = @(foreach ($line in $script:worldLogs) {
      if ($line -like '*필드 확인 (*가려졌다 걷힌 뒤*') { '가려진 뒤 필드 줄' } elseif ($line -like '*필드 확인 (*') { '보통 필드 줄' }
      elseif ($line -like '*로딩 화면 없이 필드로 보입니다*') { '로딩 없음 줄' } elseif ($line -match '필드 모양 (\d+)표본 뒤 던전 안') { "필드 모양 $($Matches[1])번 뒤" }
      elseif ($line -match '끊겼습니다\(([^)]+)\)') { "끊김 줄($($Matches[1]))" }
    })
  return ((@($result.Result, $result.Screen, "누름 [$($script:leaveClicks -join ', ')]", "$(Get-WorldSeconds)초") + $kinds) -join ' · ')
}
# 나가기를 누르면 로딩(보통 3초) 뒤 필드. 때를 세는 법: 0초에 읽음 → 올리기 0.51초 → 누름 → 0.7초마다 읽음. 창이 열리는 순간의 손은 게임을 만진 것이 아님(글쇠와 함께 곧바로 뜬 창)
$script:loadingSeconds = 3
$leaveToField = @{ 'reward:515' = { $script:screenName = 'loading'; Add-WorldEvent -At ((Get-WorldSeconds) + $script:loadingSeconds) -Do { if ($script:screenName -eq 'loading') { $script:screenName = 'field' } } } }
$openWithKey = { param([double]$At) Add-WorldEvent -At $At -Touch -Do { Open-UserWindow 'plain100:notepad' } }
$closeItself = { param([double]$At) Add-WorldEvent -At $At -Do { Close-Covers } }

Check-Equal 'R14 안 가려짐: 지금처럼 필드 두 번이면 나간 것' (Invoke-LeaveCase 'reward' $leaveToField) 'left · field · 누름 [reward:515@0.51] · 4.71초 · 보통 필드 줄'
Check-Equal 'R14 ① 로딩을 본 뒤 1분 가려짐 → 걷힌 뒤 필드가 12초 이어지면 나간 것' (Invoke-LeaveCase 'reward' $leaveToField -Scene { . $openWithKey 1.5 }) `
  'left · field · 누름 [reward:515@0.51] · 76.42초 · 가려진 뒤 필드 줄'
Check-Equal "R14 ① 누르자마자 1분 가려져 로딩을 못 봄 → 같음 ('로딩 화면 없이' 줄은 안 적음)" (Invoke-LeaveCase 'reward' $leaveToField -Scene { . $openWithKey 1 }) `
  'left · field · 누름 [reward:515@0.51] · 76.72초 · 가려진 뒤 필드 줄'
Check-Equal 'R14 ② 1분 가려진 사이 다음 판에 들어감 → 다음 판' (Invoke-LeaveCase 'reward' $leaveToField -Scene { . $openWithKey 1.5; Add-WorldEvent -At 30 -Do { $script:screenName = 'inside' } }) `
  'committed · inside · 누름 [reward:515@0.51] · 63.82초'
$script:loadingSeconds = 5
Check-Equal 'R14 ③ 확인 시계가 0.3초 남았을 때 읽는 중에 저절로 뜬 창이 가림 → 필드 12초를 볼 시간을 줌' (Invoke-LeaveCase 'reward' $leaveToField -Limit 5 -Scene { Add-WorldEvent -At 4.5 -Do { Open-UserWindow 'plain100:notepad' } }) `
  'left · field · 누름 [reward:515@0.51] · 19.52초 · 가려진 뒤 필드 줄'
$script:loadingSeconds = 3
$writeNote = { . $openWithKey 2; Add-Hands -From 2 -To 12 }
Check-Equal 'R14 ④ 7초 남았을 때 창을 띄워 10초 글을 씀(회전 머리에서 기다림) → 필드 12초를 볼 시간을 줌' (Invoke-LeaveCase 'reward' $leaveToField -Limit 10 -Scene $writeNote) `
  'left · field · 누름 [reward:515@0.51] · 86.07초 · 가려진 뒤 필드 줄'
Check-Equal 'R14 ⑤ ④ 와 같은데 필드 모양 두 번 뒤 던전 안 → 다음 판 (나간 것이 아님)' (Invoke-LeaveCase 'reward' $leaveToField -Limit 10 -Scene { . $writeNote; Add-WorldEvent -At 74.5 -Do { $script:screenName = 'inside' } }) `
  'committed · inside · 누름 [reward:515@0.51] · 74.87초 · 필드 모양 2번 뒤'
$foldPanel = @{ "panel:$($ptMemberPanelCollapse[0])" = { $script:screenName = 'folded' }; 'folded:743' = { $script:screenName = 'panel' }; 'folded:515' = $leaveToField['reward:515'] }
Check-Equal 'R14 ⑥ 패널을 접은 뒤 안 가려짐 → 곧바로 나가기' (Invoke-LeaveCase 'panel' $foldPanel) 'left · field · 누름 [panel:492@0.51, folded:515@1.72] · 5.92초 · 보통 필드 줄'
Check-Equal 'R14 ⑥ 패널을 접은 뒤 가려짐 → 나가기 전에 다시 펼쳐 준비 전인지 확인' (Invoke-LeaveCase 'panel' $foldPanel -Scene { Add-WorldEvent -At 1 -Do { Open-UserWindow 'plain100:notepad' } }) `
  'left · field · 누름 [panel:492@0.51, folded:743@3.93, panel:492@5.44, folded:515@6.65] · 10.85초 · 끊김 줄(접힌 패널 다시 펼침) · 보통 필드 줄'
Check-Equal 'R14 ⑦ 45초를 쓴 뒤 나가기 · 2초 뒤 8초 가려짐 · 걷히고 9초 뒤 또 8초 → 가려질 때마다 시간을 줌' `
  (Invoke-LeaveCase 'loading' $leaveToField -Scene { Add-WorldEvent -At 45 -Do { $script:screenName = 'reward' }; . $openWithKey 48; . $closeItself 56; . $openWithKey 65; . $closeItself 73 }) `
  'left · field · 누름 [reward:515@46.01] · 86.16초 · 가려진 뒤 필드 줄'
Check-Equal 'R14 곁: 게임을 눌러 걷으면 지금처럼 끊김 → 나간 것으로 치지 않음' (Invoke-LeaveCase 'reward' $leaveToField -Scene { . $openWithKey 1.5; Add-WorldEvent -At 20.4 -Touch -Do { Set-GameFront } }) `
  'unconfirmed · field · 누름 [reward:515@0.51] · 36.26초 · 끊김 줄(조작·캡처 실패)'

# ── R18. 입장 직후 키 (나30) ──
# 키 함수 · 올리기 · 기다리기는 원문입니다. 팝업은 화면 이름 하나로 봅니다('popup' = 구매 팝업이 떠 있음). 한 일을 때와 함께 차례대로 견줍니다: 확인 = 팝업이 떴는지 읽음
foreach ($text in Import-WorkerFunctions -Names 'Invoke-AfterEntryKeys', 'Close-AfterEntryPurchasePopup', 'Press-KeyVerified', 'Press-KeyOnce', 'Get-CoverSkipDetail', 'Get-FocusWithdrawDetail', 'Get-InputSkipText', 'Get-KeyDisplayName') { . ([scriptblock]::Create($text)) }
$rgPopupClose = @(1, 2, 3, 4)
$afterEntryActions = @(@{ Key = 32; Label = '자동출발' }, @{ Key = 66; Label = '음식 먹기' })
$afterEntryDelayMs = 300
$coverNow = { Send-UserTouch; Open-UserWindow 'plain100:chrome' }   # 바로 지금 사용자가 다른 창을 게임 위에 띄움
function Invoke-KeysCase {
  # AfterCheck '차례' → 그 팝업 확인이 끝난 바로 뒤(키를 보내기 바로 앞)에 일어날 일 · OnIndex 첫 번호를 적은 바로 뒤에 일어날 일 · Beside 게임이 앞 창이 아님
  # Contract = 어비스 본류처럼 키마다 몇 번째까지 보냈는지 적음 · SeenWaitMs 던전 안을 본 때의 총 장부를 넘김(안 적으면 안 넘김 - 지금의 총 장부는 5000)
  # 값 = 보낸 키 · 한 일과 때 · 올린 때 (· 적은 번호) (· 돌려준 값이나 던진 것)
  param([hashtable]$AfterCheck = @{}, [scriptblock]$Scene = { }, [switch]$Beside, [bool]$RaiseWorks = $true, [switch]$Contract, [scriptblock]$OnIndex = { }, [double]$SeenWaitMs = -1)
  function Add-KeyStep { param([string]$What) $script:keySteps += ('{0}@{1}' -f $What, (Get-WorldSeconds)) }
  function Find-GameTextPoint {
    param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $SearchText)
    Add-KeyStep '확인'
    $seen = Read-World '닫기'
    $moment = $AfterCheck[[string]$script:readCounts['닫기']]
    if ($moment) { . $moment }
    if ($seen -eq 'popup') { return @{ X = 700; Y = 500 } }
    return $null
  }
  function Click-ScreenPoint {
    param($X, $Y)
    $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''
    if ((Test-GameCovered -Game $fakeGame) -or (Test-UserRecentlyActive)) { $script:lastClickSkipReason = 'user-active'; return }
    $script:lastClickPerformed = $true
    [HoneyNogiInput]::LastInput = [HoneyNogiInput]::Now; Register-SelfInput
    Add-KeyStep '닫기 누름'
    if ($script:screenName -eq 'popup') { $script:screenName = 'inside' }
  }
  function Test-HomeEndEscHud { param($Game) return ((Read-World 'HUD') -in @('inside', 'field')) }
  function Test-ReconnectDialogVisible { param($Game) return $false }   # '서버 접속 종료' 창 없음 - 떠 있는 때는 test_reconnect_dialog_wait 4절
  function Set-AbyssAfterEntryIndex { param($Nonce, $Index, $Keys, $Total) $script:keyIndexes += ($Index + 1); if ($script:keyIndexes.Count -eq 1) { . $OnIndex }; return 'changed' }
  function Write-RunLog {
    param([string]$Message)
    $script:worldLogs += $Message
    if ($Message -match '\((.+) 키 입력완료\)') { Add-KeyStep "보냄 $($Matches[1])" } elseif ($Message.Contains('건너뜀')) { Add-KeyStep '건너뜀' } elseif ($Message.Contains('남은 키를 보내지 않습니다')) { Add-KeyStep '안 보냄' }
  }
  Reset-World -IdleSeconds 100 -Front:(-not $Beside) -RaiseWorks $RaiseWorks
  Set-Reads 'inside'
  $script:keySteps = @(); $script:keyIndexes = @()
  . $Scene
  $keyContract = $(if ($Contract) { @{ Nonce = 'n'; AfterEntry = @{ Index = 0; Keys = $null } } } else { $null })
  $seenArgument = $(if ($SeenWaitMs -ge 0) { @{ SeenWaitMs = $SeenWaitMs } } else { @{} })
  try { $output = @(Invoke-AfterEntryKeys -Game $fakeGame -LogPrefix '[시험]' -KeyContract $keyContract @seenArgument) } catch { $output = @("던짐 '$($_.Exception.Message)'") }
  $sent = @([HoneyNogiInput]::Sent | Where-Object { $_ -like '키누름*' } | ForEach-Object { $_.Substring(4) })
  return ('보낸 키 [{0}] · {1} · {2}{3}{4}' -f ($sent -join ','), ($script:keySteps -join ' → '), (Get-RaiseText), $(if ($Contract) { " · 적은 번호 [$($script:keyIndexes -join ',')]" }), $(if ($output.Count) { " · $($output -join ',')" }))
}
# 때를 세는 법: 키 하나 0.12초 · 키 사이 0.3초 · 손을 뗀 지 60초에 올림(0.51초) + 0.65초. 앞 창이 아니면 키 함수가 올리고(0.51초) 0.4초 뒤에 누름.
#   둘째 키 앞의 가리는 손(0.3초)은 우리 키(0.12초) 바로 뒤라 0.7초 보고 버리므로, 기다림은 1.12초부터 1초마다
$coverAtGap = { Add-WorldEvent -At 0.3 -Do $coverNow }   # 두 키 사이(0.12 ~ 0.42초)에 가려짐
Check-Equal 'R18 입장 뒤 키: 안 가려짐' (Invoke-KeysCase) '보낸 키 [32,66] · 확인@0 → 보냄 Space@0.12 → 보냄 B@0.54 · 올림 []'
Check-Equal 'R18 입장 뒤 키: 기다린 적이 없으면 HUD 를 안 읽음' ([int]$script:readCounts['HUD']) 0
Check-Equal 'R18 입장 뒤 키: 첫 키 앞에서 1분 가려짐 → 걷힌 뒤 팝업 확인부터 다시 · 키는 한 번씩' (Invoke-KeysCase -AfterCheck @{ '1' = $coverNow }) `
  '보낸 키 [32,66] · 확인@0 → 확인@61.16 → 보냄 Space@61.28 → 보냄 B@61.7 · 올림 [60]'
Check-Equal 'R18 입장 뒤 키: 둘째 키 앞에서 1분 가려짐 → 첫 키는 다시 안 보냄' (Invoke-KeysCase -Scene $coverAtGap) `
  '보낸 키 [32,66] · 확인@0 → 보냄 Space@0.12 → 확인@62.28 → 보냄 B@62.4 · 올림 [61.12]'
Check-Equal 'R18 입장 뒤 키: 가려진 사이 구매 팝업이 떴으면 닫은 뒤에 둘째 키 (팝업이 음식 키를 먹지 않게)' (Invoke-KeysCase -Scene { . $coverAtGap; Add-WorldEvent -At 5.4 -Touch -Do { Set-GameFront; $script:screenName = 'popup' } }) `
  '보낸 키 [32,66] · 확인@0 → 보냄 Space@0.12 → 확인@8.12 → 닫기 누름@8.63 → 확인@9.63 → 확인@10.83 → 보냄 B@10.95 · 올림 [8.12]'
$fiveSecondsOfHands = { $from = Get-WorldSeconds; Add-Hands -From $from -To ($from + 5) }
Check-Equal 'R18 입장 뒤 키: 나란히 둔 다른 창에 글을 쓰는 중이면 손을 뗀 뒤에 게임을 올려 보냄' (Invoke-KeysCase -Beside -AfterCheck @{ '1' = $fiveSecondsOfHands }) `
  '보낸 키 [32,66] · 확인@0 → 확인@8 → 보냄 Space@9.03 → 보냄 B@9.45 · 올림 [8]'
Check-Equal 'R18 입장 뒤 키: 게임이 앞 창이면 손을 대고 있어도 지금처럼 바로 보냄' (Invoke-KeysCase -AfterCheck @{ '1' = $fiveSecondsOfHands }) `
  '보낸 키 [32,66] · 확인@0 → 보냄 Space@0.12 → 보냄 B@0.54 · 올림 []'
Check-Equal 'R18 입장 뒤 키: 게임을 올리려는 바로 그때 덮이면 한 번도 안 보낸 것 → 기다린 뒤 다시' (Invoke-KeysCase -Beside -Scene { $script:world.BeforeFocus = @($coverNow) }) `
  '보낸 키 [32,66] · 확인@0 → 확인@61.16 → 보냄 Space@61.28 → 보냄 B@61.7 · 올림 [60]'
Check-Equal 'R18 입장 뒤 키: 올리기가 정말 안 되면 지금처럼 키마다 세 번 올려 보고 건너뜀' (Invoke-KeysCase -Beside -RaiseWorks $false) `
  '보낸 키 [] · 확인@0 → 건너뜀@5.76 → 건너뜀@11.82 · 올림 [0, 1.92, 3.84, 6.06, 7.98, 9.9]'
Check-Equal 'R18 입장 뒤 키: 그때의 줄은 까닭과 함께' (@($script:worldLogs | Where-Object { $_.Contains('건너뜀') }) -join ' ⏎ ') `
  '[시험] 자동출발 - 게임 창을 앞으로 못 올림: 키 입력을 건너뜀 (Space) ⏎ [시험] 음식 먹기 - 게임 창을 앞으로 못 올림: 키 입력을 건너뜀 (B)'
Check-Equal 'R18 입장 뒤 키 · 번호를 적는 흐름: 가려졌다 이어 가도 키마다 한 번만 적음' (Invoke-KeysCase -Contract -Scene $coverAtGap) `
  '보낸 키 [32,66] · 확인@0 → 보냄 Space@0.12 → 확인@62.28 → 보냄 B@62.4 · 올림 [61.12] · 적은 번호 [1,2] · ok'
Check-Equal 'R18 입장 뒤 키 · 번호를 적는 흐름: 적은 바로 뒤에 덮이면 다시 적지 않고 그 키를 보냄' (Invoke-KeysCase -Contract -OnIndex $coverNow) `
  '보낸 키 [32,66] · 확인@0 → 확인@61.16 → 보냄 Space@61.28 → 보냄 B@61.7 · 올림 [60] · 적은 번호 [1,2] · ok'
Check-Equal 'R18 입장 뒤 키 · 번호를 적는 흐름: 가려져 기다리는 사이 게임이 꺼지면 안 보낸 키는 안 적힘' (Invoke-KeysCase -Contract -AfterCheck @{ '1' = $coverNow } -Scene { Add-WorldEvent -At 30 -Do { $script:world.Gone = $true } }) `
  "보낸 키 [] · 확인@0 · 올림 [] · 적은 번호 [] · 던짐 '멈춤 4'"
# K1 - 키를 보내기 앞에서 기다린 사이 판이 끝났을 수 있습니다. 클리어 화면이나 결과 화면에 Space · 음식 키를 보내면 다른 단추가 눌립니다 (2026-12-27 단위 5-2).
#   기다린 적이 있을 때만 HUD 를 한 번(안 보이면 0.7초 뒤 한 번 더) 보고, 안 보이면 남은 키를 보내지 않습니다
$endsBehind = { . $coverNow; Add-WorldEvent -At 30 -Do { $script:screenName = 'clear' } }   # 지금 덮이고, 그 뒤에서 판이 끝남
Check-Equal 'K1 첫 키 앞에서 1분 가려진 사이 판이 끝남 → 키를 안 보냄' (Invoke-KeysCase -AfterCheck @{ '1' = $endsBehind }) '보낸 키 [] · 확인@0 → 확인@61.16 → 안 보냄@61.86 · 올림 [60]'
Check-Equal 'K1 그때의 줄' (@($script:worldLogs | Where-Object { $_.Contains('남은 키') }) -join ' ⏎ ') `
  '[시험] 키를 보내기 전에 기다린 사이 게임플레이 화면(HUD)이 보이지 않습니다 - 판이 끝났을 수 있어 남은 키를 보내지 않습니다'
Check-Equal 'K1 둘째 키 앞에서 1분 가려진 사이 판이 끝남 → 첫 키만' (Invoke-KeysCase -Scene { . $coverAtGap; Add-WorldEvent -At 30 -Do { $script:screenName = 'clear' } }) `
  '보낸 키 [32] · 확인@0 → 보냄 Space@0.12 → 확인@62.28 → 안 보냄@62.98 · 올림 [61.12]'
Check-Equal 'K1 첫 팝업 확인을 읽다가 1분 기다린 것도 같음' (Invoke-KeysCase -Scene { $script:readMoments['닫기1'] = $endsBehind }) '보낸 키 [] · 확인@0 → 안 보냄@62.21 · 올림 [60]'
Check-Equal 'K1 게임을 올리려는 바로 그때 덮여 물러난 것도 같음' (Invoke-KeysCase -Beside -Scene { $script:world.BeforeFocus = @($endsBehind) }) '보낸 키 [] · 확인@0 → 확인@61.16 → 안 보냄@61.86 · 올림 [60]'
Check-Equal "K1 번호를 적는 흐름: 첫 키 앞 → 적지 않고 'skipped' (판은 이어 감)" (Invoke-KeysCase -Contract -AfterCheck @{ '1' = $endsBehind }) `
  '보낸 키 [] · 확인@0 → 확인@61.16 → 안 보냄@61.86 · 올림 [60] · 적은 번호 [] · skipped'
Check-Equal "K1 번호를 적는 흐름: 둘째 키 앞 → 첫 키의 번호만" (Invoke-KeysCase -Contract -Scene { . $coverAtGap; Add-WorldEvent -At 30 -Do { $script:screenName = 'clear' } }) `
  '보낸 키 [32] · 확인@0 → 보냄 Space@0.12 → 확인@62.28 → 안 보냄@62.98 · 올림 [61.12] · 적은 번호 [1] · skipped'
Check-Equal 'K1 HUD 가 한 번 안 읽혔다가 0.7초 뒤 보이면 지금처럼 보냄' (Invoke-KeysCase -AfterCheck @{ '1' = $coverNow } -Scene { $script:readMoments['HUD1'] = { $script:screenName = 'loading'; Add-WorldEvent -At ((Get-WorldSeconds) + 0.3) -Do { $script:screenName = 'inside' } } }) `
  '보낸 키 [32,66] · 확인@0 → 확인@61.16 → 보냄 Space@61.98 → 보냄 B@62.4 · 올림 [60]'
# 두 판독이 모두 안 찍힌 것은 '안 보임' 과 못 가립니다. 보내지 않는 쪽으로 둡니다 - 못 보낸 음식은 하나이고, 끝난 판의 화면에 보낸 키는 다른 단추를 누릅니다 (2026-12-27 설계에서 정함)
Check-Equal 'K1 기다린 뒤 HUD 를 두 번 읽는데 둘 다 안 찍힘 → 싸우는 중이었어도 남은 키를 안 보냄' (Invoke-KeysCase -SeenWaitMs 3000 -Scene { $script:readMoments['HUD1'] = 'lost'; $script:readMoments['HUD2'] = 'lost' }) `
  '보낸 키 [] · 확인@0 → 안 보냄@0.7 · 올림 []'
Check-Equal 'K1 그때의 화면 · HUD 를 읽은 수 · 끊긴 수' ('{0} · {1} · {2}' -f $script:screenName, [int]$script:readCounts['HUD'], ($script:captureLossSerial - 3)) 'inside · 2 · 2'
# 아래 시각: 올린 바로 뒤(2.5초 안)의 손은 0.35초씩 두 번 다시 보므로 61.86 부터 1초마다 봄 → 66.86 걷힌 것을 봄 → 67.21 다시 찍음 → 0.7초 뒤 한 번 더
Check-Equal 'K1 HUD 를 읽는 사이 사용자가 또 덮었다 걷고 그새 구매 팝업이 떠 있음 → 판이 끝난 것으로 넘겨짚지 않고 팝업부터 다시' (Invoke-KeysCase -AfterCheck @{ '1' = $coverNow } -Scene { $script:readMoments['HUD1'] = { Send-UserTouch; Add-Cover 5.1 'popup' } }) `
  '보낸 키 [32,66] · 확인@0 → 확인@61.16 → 확인@67.91 → 닫기 누름@68.42 → 확인@69.42 → 확인@70.62 → 보냄 Space@70.74 → 보냄 B@71.16 · 올림 [60, 67.91]'
# 던전 안을 본 때의 총 장부를 넘겨받으면(어비스 본류가 던전 안에서 시작할 때) 여기 들어오기 앞에서 기다린 것도 셉니다 (2026-12-27 점검 - 끝난 판의 보상 화면에 Space '다시 하기' 가 나갈 수 있었음)
Check-Equal 'K1 들어오기 앞에서 기다린 적이 있고 화면은 클리어 화면 → 키를 안 보냄' (Invoke-KeysCase -SeenWaitMs 3000 -Scene { $script:screenName = 'clear' }) '보낸 키 [] · 확인@0 → 안 보냄@0.7 · 올림 []'
Check-Equal "K1 번호를 적는 흐름도 같음 → 적지 않고 'skipped'" (Invoke-KeysCase -Contract -SeenWaitMs 3000 -Scene { $script:screenName = 'clear' }) '보낸 키 [] · 확인@0 → 안 보냄@0.7 · 올림 [] · 적은 번호 [] · skipped'
Check-Equal 'K1 들어오기 앞에서 기다렸지만 아직 싸우는 중 → 지금처럼 보냄' (Invoke-KeysCase -SeenWaitMs 3000) '보낸 키 [32,66] · 확인@0 → 보냄 Space@0.12 → 보냄 B@0.54 · 올림 []'
Check-Equal 'K1 그때 HUD 를 읽은 수' ([int]$script:readCounts['HUD']) 1
Check-Equal 'K1 넘겨받은 때부터 기다린 적이 없으면 지금과 같음' (Invoke-KeysCase -SeenWaitMs 5000) '보낸 키 [32,66] · 확인@0 → 보냄 Space@0.12 → 보냄 B@0.54 · 올림 []'
Check-Equal 'K1 그때는 HUD 를 안 읽음' ([int]$script:readCounts['HUD']) 0

# ── R15. 채집: 게임이 가려졌거나 앞 창이 아닐 때 (나34 · 나36 · 나38 · 가13) ──
# 퀘스트가 '없음' 으로 읽히면 다 캔 것으로 세므로, 덮은 창의 글을 읽고 정하면 안 됩니다. 판독 · 퀘스트 칸이 덮였는지 · 앞 창 확인 · 기다리기 · 올리기는 원문입니다
foreach ($text in Import-WorkerFunctions -Names 'Get-LifeQuestState', 'Test-LifeQuestAreaCovered', 'Confirm-LifeGameFront', 'Confirm-LifeQuestAbsent', 'Wait-LifeNextRead', 'Press-LifeMenuKey', 'Test-LifeQuestFragments', 'Get-LifeQuestConceptHits', 'Get-LifeQuestCompactMatch', 'Invoke-UserYieldWithDeadline', 'Get-YieldAdjustedDeadline') { . ([scriptblock]::Create($text)) }
foreach ($regionName in 'rgLifeQuestTracker', 'rgLifeQuestWide') {   # 읽는 칸의 자리는 소스의 값
  $regionLine = @($workerAst.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.AssignmentStatementAst] -and $_.Left.Extent.Text -ceq "`$$regionName" })
  Check-Equal "준비: `$$regionName 을 정하는 줄 1곳" $regionLine.Count 1
  if ($regionLine.Count -eq 1) { . ([scriptblock]::Create($regionLine[0].Extent.Text)) }
}
# 창을 조회하는 C# 형의 가짜: 게임 창을 1272x717 로 보고, 정해 둔 창의 네모에 든 점만 그 창의 것으로 답합니다
Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiCover {
  public static int State = 0;            // 0 볼 수 있음 / 1 최소화 / 2 창 좌표 못 읽음 / 3 볼 창 없음
  public static double[] Window = null;   // { 왼쪽, 위, 오른쪽, 아래, 종류 } - 종류 1 창이 없는 자리 / 2 다른 창
  public static string Asked = "";
  public static long[] Probe(IntPtr game, uint gamePid, double[] fx, double[] fy) {
    Asked = "창 " + game.ToInt64() + " · 프로세스 " + gamePid;
    long[] answer = new long[2 + fx.Length * 4];
    answer[0] = State;
    if (State != 0 || Window == null) { return answer; }
    for (int i = 0; i < fx.Length; i++) {
      double x = fx[i] * 1272, y = fy[i] * 717;
      if (x < Window[0] || x > Window[2] || y < Window[1] || y > Window[3]) { continue; }
      answer[2 + i * 4] = Window[4] == 2 ? 801 : 0;
      answer[3 + i * 4] = (long)Window[4];
    }
    return answer;
  }
}
'@
$questTexts = @{ 'quest' = '•채집 장소 탐색 •사과 나무 채집 3/10'; 'field' = '[주간 목표] 모험가 길드의 정기 의뢰 (2) 던전 클리어 0/5 사냥터 클리어 4/5'; '덮은 창' = 'mabinogi_gui.ps1 GroupBox Label CheckBox RadioButton commit' }
function Invoke-LifeCase {
  # 화면: quest 채집 퀘스트가 보임 · field 안 보임. Beside 게임이 앞 창이 아님(옆에 둔 창을 씀) · Side 그 창이 덮은 네모(기준 자리 · 네 점은 비낌 - 없으면 안 덮음) · Hands 0초부터 이만큼 줄곧 손을 댐
  # 값 = 한 일의 값 · 읽은 수(좁은 칸/넓은 칸) · 근거로 남긴 글이 누구의 것인가 · 올린 때 · 첫 누르기 물림 · 걸린 초
  param([scriptblock]$Do, [string]$Screen = 'field', [scriptblock]$Scene = { }, [switch]$Beside, [double[]]$Side = @(), [double]$Hands = 0, [double]$IdleSeconds = 10, [bool]$RaiseWorks = $true)
  function Get-GameRegionOcrText {
    param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine)
    $seen = Read-World $(if ($ReferenceX -eq $rgLifeQuestTracker[0]) { '좁은' } else { '넓은' })
    if ($Side.Count -gt 0 -and -not $script:world.Front) { $seen = '덮은 창' }   # 게임이 앞에 오면 옆 창은 뒤로 감
    return [string]$questTexts[$seen]
  }
  function Test-HomeEndEscHud { param($Game) return ((Read-World 'HUD') -in @('quest', 'field')) }
  Reset-World -IdleSeconds $IdleSeconds -Front:(-not $Beside) -RaiseWorks $RaiseWorks
  Set-Reads $Screen
  [HoneyNogiCover]::State = 0; [HoneyNogiCover]::Window = $(if ($Side.Count -gt 0) { [double[]]($Side + 2) } else { $null })
  if ($Hands) { Add-Hands -From 0 -To $Hands }
  $script:lifeQuestStateEvidence = $null; $script:lifeEmptyWideStreak = 0; $script:lifeMenuYielded = $false
  . $Scene
  $Game = $fakeGame
  $output = @(. $Do)
  $evidence = $(if (-not $script:lifeQuestStateEvidence) { '없음' } elseif ("$($script:lifeQuestStateEvidence.Narrow)$($script:lifeQuestStateEvidence.Wide)".Contains('GroupBox')) { '덮은 창' } else { '게임' })
  return ('{0} · 읽음 {1}/{2} · 근거 {3} · {4} · 물림 {5} · {6}초' -f ($output -join ','), [int]$script:readCounts['좁은'], [int]$script:readCounts['넓은'], $evidence, (Get-RaiseText), $script:clickHoldAfterWait, (Get-WorldSeconds))
}
# 때를 세는 법: 올리기 0.51초(안 되면 1.02초) + 0.7초 · 5초까지 만진 손은 8초에야 2.5초가 지난 것으로 보임 · 가려졌다 걷히면 1초마다 본 뒤 0.35초
$readQuest = { Get-LifeQuestState -Game $Game }
Check-Equal 'R15 채집 퀘스트: 보임' (Invoke-LifeCase $readQuest -Screen 'quest') 'present · 읽음 1/0 · 근거 게임 · 올림 [] · 물림 False · 0초'
Check-Equal 'R15 채집 퀘스트: 없음 (게임이 앞 창)' (Invoke-LifeCase $readQuest) 'absent · 읽음 1/1 · 근거 게임 · 올림 [] · 물림 False · 0초'
$coveredUntil5 = { Open-UserWindow 'plain100:chrome'; Add-WorldEvent -At 5.2 -Do { Close-Covers } }
Check-Equal "R15 채집 퀘스트: 가려진 채 퀘스트가 있음 → '없음' 이 안 나오고 걷힌 뒤 읽은 값" (Invoke-LifeCase $readQuest -Screen 'quest' -Scene $coveredUntil5) 'present · 읽음 1/0 · 근거 게임 · 올림 [] · 물림 True · 6.35초'
Check-Equal 'R15 채집 퀘스트: 가려졌다 걷혔는데 없음 → 보이니 올리지 않고 정함 · 덮은 창의 글은 근거로 안 남음' (Invoke-LifeCase $readQuest -Scene $coveredUntil5) 'absent · 읽음 1/1 · 근거 게임 · 올림 [] · 물림 True · 6.35초'
# 옆에 둔 창은 읽는 입구의 네 점을 비껴 모르고 읽습니다. 퀘스트 칸이 보이면 앞 창일 때처럼 읽은 글로 정합니다 - '없음' 마다 손을 뗄 때까지 기다리면 그사이 캔 수를 못 봐서 다 캔 판과 끊긴 판을 못 가립니다
Check-Equal '나36 채집 퀘스트: 옆 창에 글을 쓰는 중이고 퀘스트 칸은 보임 → 기다리지도 올리지도 않고 정함' (Invoke-LifeCase $readQuest -Beside -Hands 5) 'absent · 읽음 1/1 · 근거 게임 · 올림 [] · 물림 False · 0초'
$rightSide = 993, 40, 1600, 700   # 게임 오른쪽만 덮은 창
Check-Equal '나36 채집 퀘스트: 게임이 앞 창이면 덮였는지 따지지 않고 지금처럼 정함' (Invoke-LifeCase $readQuest -Side $rightSide) 'absent · 읽음 1/1 · 근거 게임 · 올림 [] · 물림 False · 0초'
Check-Equal '나36 채집 퀘스트: 그 창이 퀘스트 칸을 덮음 → 손을 뗀 뒤에 올려 다시 읽음 (첫 누르기는 물림)' (Invoke-LifeCase $readQuest -Beside -Side $rightSide -Hands 5) 'absent · 읽음 2/2 · 근거 게임 · 올림 [8] · 물림 True · 9.21초'
# 다시 읽은 첫 줄에서 바로 '있음' 이라 넓은 칸의 근거는 처음 것(덮은 창)이 남습니다 - 근거는 '없음' 일 때만 씁니다
Check-Equal '나36 채집 퀘스트: 덮여 있어 올리고 보니 퀘스트가 있음' (Invoke-LifeCase $readQuest -Beside -Side $rightSide -Hands 5 -Screen 'quest') 'present · 읽음 2/1 · 근거 덮은 창 · 올림 [8] · 물림 True · 9.21초'
Check-Equal '나36 채집 퀘스트: 덮였고 손을 뗀 지 오래면 바로 올림' (Invoke-LifeCase $readQuest -Beside -Side $rightSide) 'absent · 읽음 2/2 · 근거 게임 · 올림 [0] · 물림 False · 1.21초'
Check-Equal "나36 채집 퀘스트: 덮였는데 정말 못 올리면 세 번 해 보고 '모름' (다 캔 것으로 안 셈)" (Invoke-LifeCase $readQuest -Beside -Side $rightSide -RaiseWorks $false) 'unknown · 읽음 1/1 · 근거 덮은 창 · 올림 [0, 1.72, 3.44] · 물림 False · 5.16초'
Check-Equal '가13 그때의 줄' (@($script:worldLogs | Where-Object { $_.StartsWith('[생활]') }) -join ' ⏎ ') '[생활] 게임 창을 앞으로 못 올림 - 이번 판단을 보류합니다'
Check-Equal '가13 세 번째에 올라왔으면 참' (Invoke-LifeCase $readQuest -Beside -Side $rightSide -RaiseWorks $false -Scene { Add-WorldEvent -At 3.5 -Do { $script:world.RaiseWorks = $true } }) 'absent · 읽음 2/2 · 근거 게임 · 올림 [0, 1.72, 3.44] · 물림 False · 4.65초'
# 보는 점은 다섯: 넓은 칸의 네 귀 안쪽과 퀘스트 첫 줄 가운데. 그 하나만 덮은 작은 창(30x20)에도 올립니다
foreach ($spotCase in @(
    @{ Id = '왼쪽 위'; X = 986.5; Y = 219 }, @{ Id = '오른쪽 위'; X = 1238.5; Y = 219 }, @{ Id = '왼쪽 아래'; X = 986.5; Y = 411 }, @{ Id = '오른쪽 아래'; X = 1238.5; Y = 411 },
    @{ Id = '첫 줄 가운데'; X = 1122.5; Y = 239.5 })) {
  Check-Equal "나36 채집 퀘스트: 작은 창이 퀘스트 칸의 $($spotCase.Id)만 덮어도 올림" (Invoke-LifeCase $readQuest -Beside -Side ($spotCase.X - 15), ($spotCase.Y - 10), ($spotCase.X + 15), ($spotCase.Y + 10)) `
    'absent · 읽음 2/2 · 근거 게임 · 올림 [0] · 물림 False · 1.21초'
}
foreach ($areaCase in @(
    @{ Id = '덮은 창 없음'; Want = 'False' },
    @{ Id = '퀘스트 칸 아래만 덮은 창'; Window = 900, 440, 1400, 800, 2; Want = 'False' },
    @{ Id = '창이 없는 자리(화면 밖으로 나간 부분)는 올려도 안 보이니 덮인 것이 아님'; Window = 900, 40, 1400, 800, 1; Want = 'False' },
    @{ Id = '최소화됨'; State = 1; Want = 'True' },
    @{ Id = '창 좌표를 못 읽음'; State = 2; Want = 'True' },
    @{ Id = '볼 창이 없음'; State = 3; Want = 'True' })) {
  [HoneyNogiCover]::State = [int]$areaCase.State
  [HoneyNogiCover]::Window = $(if ($areaCase.Window) { [double[]]$areaCase.Window } else { $null })
  Check-Equal "나36 퀘스트 칸이 덮였나: $($areaCase.Id)" (@(Test-LifeQuestAreaCovered -Game $fakeGame) -join ',') $areaCase.Want
}
Check-Equal '나36 퀘스트 칸이 덮였나: 게임 창과 프로세스 번호를 넘김' ([HoneyNogiCover]::Asked) "창 4242 · 프로세스 $PID"
[void](Test-LifeQuestAreaCovered -Game (New-Object System.Diagnostics.Process))   # 꺼진 게임은 창 핸들 · 번호가 빈 값이 됨 (5.1)
Check-Equal '나36 퀘스트 칸이 덮였나: 꺼진 게임의 빈 핸들은 0 으로 넘김 (안 던짐)' ([HoneyNogiCover]::Asked) '창 0 · 프로세스 0'
$confirmFront = { Confirm-LifeGameFront -Game $Game }
Check-Equal '가13 게임이 앞 창이면 아무것도 안 함' (Invoke-LifeCase $confirmFront) 'True · 읽음 0/0 · 근거 없음 · 올림 [] · 물림 False · 0초'
Check-Equal '가13 다른 창이 1분 덮고 있으면 올라온 뒤에 참' (Invoke-LifeCase $confirmFront -Scene { Send-UserTouch; Open-UserWindow 'plain100:chrome' }) 'True · 읽음 0/0 · 근거 없음 · 올림 [60, 61.16] · 물림 True · 62.37초'
# '없음' 으로 정하기 바로 앞의 확인: 보는 점 다섯을 비껴 퀘스트 글만 덮은 작은 창은 위의 판독이 모릅니다. 앞 창이 아니면 올려서 다시 읽고, 끝내 못 올리면 '모름' 입니다 (2026-12-27 구현 리뷰)
$confirmAbsent = { Confirm-LifeQuestAbsent -Game $Game }
$questAfterRaise = { $script:world.AfterFocus = @({ $script:screenName = 'quest' }) }
$textOnlySide = 1000, 300, 1100, 310   # 보는 점 다섯을 모두 비낀 작은 창 (흉내에서는 이때도 읽는 글이 덮은 창의 것)
Check-Equal "나36 '없음' 확인: 게임이 앞 창이면 다시 읽지 않고 그대로" (Invoke-LifeCase $confirmAbsent) 'absent · 읽음 0/0 · 근거 없음 · 올림 [] · 물림 False · 0초'
Check-Equal "나36 '없음' 확인: 앞 창이 아니면 손을 뗀 뒤에 올려 다시 읽음 (정말 없음)" (Invoke-LifeCase $confirmAbsent -Beside -Hands 5) 'absent · 읽음 1/1 · 근거 게임 · 올림 [8] · 물림 True · 9.21초'
Check-Equal "나36 '없음' 확인: 올리고 보니 있음" (Invoke-LifeCase $confirmAbsent -Beside -Side $textOnlySide -Screen 'quest') 'present · 읽음 1/0 · 근거 게임 · 올림 [0] · 물림 False · 1.21초'
Check-Equal "나36 '없음' 확인: 끝내 못 올리면 '모름' (덮은 창의 글로 정하지 않게 다시 읽지도 않음)" (Invoke-LifeCase $confirmAbsent -Beside -Side $textOnlySide -RaiseWorks $false) 'unknown · 읽음 0/0 · 근거 없음 · 올림 [0, 1.72, 3.44] · 물림 False · 5.16초'

# 나38 - 앞 창인지 확인하고 정하는 네 자리의 문장을 잘라 돌림
$cycleBody = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Invoke-LifeGatherCycle' }, $true))[0].Body
$stateSeed = @($cycleBody.FindAll({ param($node) $node -is [System.Management.Automation.Language.AssignmentStatementAst] -and $node.Extent.Text -ceq "`$initialState = 'unknown'" }, $true))
Check-Equal '준비: 처음 판독의 시작 줄 1곳' $stateSeed.Count 1
$seedStatements = @($stateSeed[0].Parent.Statements)
$startFront = [scriptblock]::Create($seedStatements[$seedStatements.IndexOf($stateSeed[0]) - 1].Extent.Text)
function Get-LifeIf {
  # 조건이 이 글이고 안에 이 글이 든 if 문 가운데 가장 작은 것
  param([string]$Condition, [string]$Inside)
  $found = @($cycleBody.FindAll({ param($node) $node -is [System.Management.Automation.Language.IfStatementAst] -and $node.Clauses[0].Item1.Extent.Text -ceq $Condition -and $node.Extent.Text.Contains($Inside) }, $true) | Sort-Object { $_.Extent.Text.Length })
  if ($found.Count -eq 0) { throw "채집 고리의 문장을 못 찾음: $Condition" }
  return $found[0].Extent.Text
}
function Get-LifeStatements {
  # 이 글과 똑같은 문장이 채집 고리에 딱 하나일 때, 그 문장부터 $Count 개(0 = 그 블록의 끝까지)를 원문 그대로
  param([string]$Line, [int]$Count)
  $found = @($cycleBody.FindAll({ param($node) ($node -is [System.Management.Automation.Language.StatementAst]) -and ($node.Extent.Text -ceq $Line) -and ($node.Parent -is [System.Management.Automation.Language.StatementBlockAst]) }, $true))
  if ($found.Count -ne 1) { throw "채집 고리에서 이 문장이 $($found.Count)곳: $Line" }
  $statements = @($found[0].Parent.Statements)
  $from = $statements.IndexOf($found[0])
  $to = $(if ($Count) { $from + $Count - 1 } else { $statements.Count - 1 })
  return (@($statements[$from..$to] | ForEach-Object { $_.Extent.Text }) -join "`n")
}
$otherIf = Get-LifeIf "`$otherProbe -eq 'absent' -and `$otherGoneStreak -ge 2" 'Confirm-LifeQuestAbsent'
$otherFront = [scriptblock]::Create("`$otherProbe = 'absent'; `$otherGoneStreak = 2`n$otherIf`n`$otherProbe")
$otherSecond = [scriptblock]::Create("`$otherProbe = 'absent'; `$otherGoneStreak = 1`n$otherIf`n`$otherProbe")
$doneIf = Get-LifeStatements '$confirmedState = Confirm-LifeQuestAbsent -Game $Game' 2   # 확인과 그 답을 보는 if
$doneFront = [scriptblock]::Create("`$absentStreak = 3; `$doneText = '다시 돎'`nforeach (`$once in 1) {`n$doneIf`n`$doneText = '다 캠'`n}`n`"`$doneText(`$absentStreak)`"")
$startTurn = Get-LifeStatements '$initialProbes++' 0   # 시작 확인 한 바퀴: 판독부터 3초 쉬기까지 ('없음' 뒤에는 쉬는 가운데 한 번 더 읽음)
$startProbe = [scriptblock]::Create("`$initialProbes = 0; `$initialAbsentProbe = 0; `$loadingNoticed = `$false; `$initialState = 'unknown'`nwhile (`$initialProbes -lt 20) {`n$startTurn`n}`n`"`$initialState(`$initialProbes)`"")
Check-Equal '나38 채집 시작: 게임이 앞 창이면 안 기다림 · 값을 안 내보냄' (Invoke-LifeCase $startFront) ' · 읽음 0/0 · 근거 없음 · 올림 [] · 물림 False · 0초'
Check-Equal '나38 채집 시작: 다른 창을 쓰는 중이면 손을 뗀 뒤에 올림 · 값을 안 내보냄' (Invoke-LifeCase $startFront -Beside -Hands 5) ' · 읽음 0/0 · 근거 없음 · 올림 [8] · 물림 True · 9.21초'
Check-Equal '나38 다른 대상이 끝났는지: 손을 뗀 뒤에 올려 다시 읽음 (정말 없음)' (Invoke-LifeCase $otherFront -Beside -Hands 5) 'absent · 읽음 1/1 · 근거 게임 · 올림 [8] · 물림 True · 9.21초'
Check-Equal '나38 다른 대상이 끝났는지: 올리고 보니 남아 있음' (Invoke-LifeCase $otherFront -Beside -Hands 5 -Scene $questAfterRaise) 'present · 읽음 1/0 · 근거 게임 · 올림 [8] · 물림 True · 9.21초'
Check-Equal "나38 다른 대상이 끝났는지: 못 올리면 '모름' (끝난 것으로 안 셈)" (Invoke-LifeCase $otherFront -Beside -RaiseWorks $false) 'unknown · 읽음 0/0 · 근거 없음 · 올림 [0, 1.72, 3.44] · 물림 False · 5.16초'
Check-Equal "나38 다른 대상이 끝났는지: 두 번째 '없음' 까지는 올리지 않고 셈" (Invoke-LifeCase $otherSecond -Beside) 'absent · 읽음 0/0 · 근거 없음 · 올림 [] · 물림 False · 0초'
Check-Equal '나38 다 캤는지: 손을 뗀 뒤에 올려 다시 읽고 정함 (정말 없음)' (Invoke-LifeCase $doneFront -Beside -Hands 5) '다 캠(3) · 읽음 1/1 · 근거 게임 · 올림 [8] · 물림 True · 9.21초'
Check-Equal '나38 다 캤는지: 올리고 보니 남아 있으면 다 캔 것이 아님' (Invoke-LifeCase $doneFront -Beside -Hands 5 -Scene $questAfterRaise) '다시 돎(0) · 읽음 1/0 · 근거 게임 · 올림 [8] · 물림 True · 9.21초'
Check-Equal '나38 다 캤는지: 못 올리면 다 캔 것으로 정하지 않고 처음부터 다시 셈' (Invoke-LifeCase $doneFront -Beside -RaiseWorks $false) '다시 돎(0) · 읽음 0/0 · 근거 없음 · 올림 [0, 1.72, 3.44] · 물림 False · 5.16초'
Check-Equal '나38 다 캤는지: 그때의 줄' (@($script:worldLogs | Where-Object { $_.StartsWith('[생활]') }) -join ' ⏎ ') '[생활] 게임 창을 앞으로 못 올림 - 이번 판단을 보류합니다 ⏎ [생활] 퀘스트가 사라졌는지 다시 확인하지 못했습니다 - 완료 판정을 미룹니다'
Check-Equal "나38 시작 확인: 게임이 앞 창이면 '없음' 두 번으로 정함" (Invoke-LifeCase $startProbe) 'absent(2) · 읽음 3/3 · 근거 게임 · 올림 [] · 물림 False · 3초'
Check-Equal "나38 시작 확인: 작은 창이 진행 중인 퀘스트 글만 덮음 → 두 번째 '없음' 에서 올려 보고 있음으로 (메뉴를 열어 그 채집을 끊지 않게)" (Invoke-LifeCase $startProbe -Beside -Side $textOnlySide -Screen 'quest') 'present(2) · 읽음 4/3 · 근거 게임 · 올림 [3] · 물림 False · 4.21초'
Check-Equal '나38 시작 확인: 못 올리는 동안은 정하지 않음 (스무 번까지 - 그 뒤는 지금처럼 멈춤)' ((Invoke-LifeCase $startProbe -Beside -RaiseWorks $false) -split ' · ')[0] 'unknown(20)'
# '없음' 뒤의 3초를 쉬는 사이에 가려진 때 (2026-12-30 구현 리뷰). 가운데 판독(1.5초)이 먼저 기다리고 정기 판독이 바로 이어집니다. 값의 괄호 = 이어 센 '없음'
$nextRead = { $absentCount = 1; $seenMidway = Wait-LifeNextRead -Game $Game -AbsentStreak ([ref]$absentCount); "$(if ($seenMidway) { '가운데서 봄' } else { Get-LifeQuestState -Game $Game })($absentCount)" }
$coveredWhileResting = { Add-WorldEvent -At 1 -Do { Open-UserWindow 'plain100:chrome' }; Add-WorldEvent -At 5.2 -Do { Close-Covers } }
Check-Equal '나38 3초 쉬기: 쉬는 사이 가려졌다 걷힘 → 기다림은 한 번뿐이고, 걷히자마자 정기 판독까지 함' (Invoke-LifeCase $nextRead -Scene $coveredWhileResting) 'absent(1) · 읽음 2/2 · 근거 게임 · 올림 [] · 물림 True · 5.85초'
Check-Equal '나38 3초 쉬기: 옆 창이 퀘스트 칸을 덮음 → 손을 뗀 뒤 한 번만 올림 (정기 판독은 다시 안 올림)' (Invoke-LifeCase $nextRead -Beside -Side $rightSide -Hands 5) 'absent(1) · 읽음 3/3 · 근거 게임 · 올림 [7.5] · 물림 True · 8.71초'
Check-Equal "나38 3초 쉬기: 끝내 못 올리면 가운데와 정기 판독이 저마다 세 번씩 올려 봄 - 정기 판독만 하던 때(3 + 5.16초)보다 3.66초 늦고, 답은 '모름'" (Invoke-LifeCase $nextRead -Beside -Side $rightSide -RaiseWorks $false) 'unknown(1) · 읽음 2/2 · 근거 덮은 창 · 올림 [1.5, 3.22, 4.94, 6.66, 8.38, 10.1] · 물림 False · 11.82초'

# 나34 - 내 정보(C)를 여는 키가 사용자 때문에 못 나갔으면 메뉴 시도 세 번 가운데 하나를 쓰지 않음
$menuKeyIf = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.IfStatementAst] -and $node.Clauses[0].Item1.Extent.Text -ceq '-not (Press-LifeMenuKey -Game $Game)' }, $true))
Check-Equal '준비: 내 정보(C)를 누르는 자리 1곳' $menuKeyIf.Count 1
$menuKey = [scriptblock]::Create($menuKeyIf[0].Extent.Text)
function Get-MenuKeyText { param([string]$Result) return ('{0} · 누른 키 [{1}] · 시도 안 씀 {2}' -f ($Result -split ' · ')[0], (@([HoneyNogiInput]::Sent | Where-Object { $_ -like '키누름*' }) -join ','), $script:lifeMenuYielded) }
Check-Equal '나34 내 정보 키: 눌리면 이어 감' (Get-MenuKeyText (Invoke-LifeCase $menuKey)) ' · 누른 키 [키누름 67] · 시도 안 씀 False'
Check-Equal '나34 내 정보 키: 다른 창을 쓰는 중이라 못 나가면 접고 시도를 안 씀' (Get-MenuKeyText (Invoke-LifeCase $menuKey -Beside -Hands 5)) 'False · 누른 키 [] · 시도 안 씀 True'
Check-Equal '나34 내 정보 키: 가려져 못 나가도 시도를 안 씀' (Get-MenuKeyText (Invoke-LifeCase $menuKey -Scene { Open-UserWindow 'plain100:chrome' })) 'False · 누른 키 [] · 시도 안 씀 True'
Check-Equal '나34 내 정보 키: 정말 못 올린 때는 지금처럼 시도를 씀' (Get-MenuKeyText (Invoke-LifeCase $menuKey -Beside -RaiseWorks $false)) 'False · 누른 키 [] · 시도 안 씀 False'

# ── 어비스가 아닌 메뉴를 눌러 진단을 모은 뒤의 ESC ──
# 진단은 기다리지 않으므로(R4) 그사이 가려졌으면 바로 뒤의 ESC 가 덮은 창으로 들어갈 수 있는 자리입니다
$misclickIf = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.IfStatementAst] -and $node.Extent.Text.Contains("-Context '어비스 메뉴 오클릭'") }, $true) | Sort-Object { $_.Extent.Text.Length })[0]
$misclickBlock = [scriptblock]::Create("foreach (`$once in 1) {`n$($misclickIf.Extent.Text)`n}")
function Invoke-MisclickCase {
  # 화면은 어느 것도 아님(엉뚱한 창). DuringDiagnostics = 진단을 모으는 사이에 일어날 일
  param([scriptblock]$DuringDiagnostics = { })
  function Test-AbyssSelectionScreen { param($Game) [void](Read-World '선택'); return $false }
  function Test-AbyssMenu { param($Game) [void](Read-World '메뉴'); return $false }
  function Test-HomeEndEscHud { param($Game) [void](Read-World 'HUD'); return $false }
  function Get-GameRegionOcrText { param($Game) return (Read-AsEntry '글자') }
  function Get-LifeTargetRows { param($Game, $Scale) . $DuringDiagnostics; [void](Read-AsEntry '목록'); return @() }
  Reset-World -IdleSeconds 10 -Front
  Set-Reads 'other'
  $script:diagReads = @(); $script:diagThrows = $false
  $Game = $fakeGame; $misclickSerial = $script:captureFailSerial; $deadline = (Get-Date).AddSeconds(90); $seenYieldMs = [double]$script:userYieldTotalMs
  $fieldProven = $true; $insideStreak = 1; $insideSince = Get-Date; $selectionExpected = $true
  . $misclickBlock
  return ('ESC {0} · 진단 [{1}] · {2} · {3}초' -f @([HoneyNogiInput]::Sent | Where-Object { $_ -eq '키누름 27' }).Count, ($script:diagReads -join ' '), (Get-RaiseText), (Get-WorldSeconds))
}
Check-Equal '메뉴 오클릭: 안 가려졌으면 지금처럼 ESC 한 번' (Invoke-MisclickCase) 'ESC 1 · 진단 [목록 창 정보 글자] · 올림 [0] · 2.63초'
Check-Equal '메뉴 오클릭: 진단을 모으는 사이 창이 저절로 덮으면 진단은 안 기다리고 ESC 는 안 나감' (Invoke-MisclickCase { Open-UserWindow 'plain100:chrome' }) 'ESC 0 · 진단 [목록 창 정보 글자] · 올림 [] · 2초'
Check-Equal '메뉴 오클릭: 진단을 모으는 사이 사용자가 창을 띄우면 걷힐 때까지 기다린 뒤 ESC 없이 화면부터 다시 봄' (Invoke-MisclickCase { Send-UserTouch; Open-UserWindow 'plain100:chrome' }) 'ESC 0 · 진단 [목록 창 정보 글자] · 올림 [60] · 61.16초'

if ($fails -eq 0) { '전부 통과' } else { "FAIL: $fails 건" }
exit $fails
