# 게임의 '자동 재도전' 스위치 끄기 진리표 (2026-12-23 시즌3 던전 - 사용자 지시 '체크되어 있으면 체크 해제')
# 본체: mabinogi_run_once.ps1 Select-DgAutoRetryToggleAnchor · Find-DgAutoRetryTogglePoint · Invoke-DgAutoRetryToggleOff 와
#       Invoke-NormalDungeonCycle 안에서 그것을 부르는 세 자리 (던전 · 심층 공용)
#
# 배경: 이 스위치는 소탕을 끈 옵션 화면에만 나옵니다. 켜져 있으면 입장마다 날개 3개를 쓰고, '파티 찾기'가 흐려져 눌리지 않으며, 입장 버튼의 숫자가
#   은동전이 아니라 날개 수(3)가 됩니다 - 심층은 그 3 을 1 로 읽어 소탕이 켜진 것으로 봅니다 (12-23 그림 8장).
#   그래서 ① 소탕을 끈 길에서 소모량을 읽기 앞에 끄고 ② 끄지 못하면 멈추지 않고 그대로 들어가되(사용자 결정) 그 숫자는 보지 않으며
#   ③ '파티 찾기'만은 누를 수 없어 까닭을 적고 정지합니다.
#
# 단: A 자리 고르기(순수) · B 찾기(배율 차례 · 캡처 실패) · C 끄기 고리 · D 소모량 확인 구간 · E 파티 찾기와 우연한 만남 · F 부르는 자리
# 실제 글자와 색은 test_dg_season3_offline 이 그림으로 봅니다. 루프와 구간은 소스에서 그대로 잘라 실행합니다 (사본 재구현 금지).
$ErrorActionPreference = 'Stop'
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath `
    -Names @('Select-DgAutoRetryToggleAnchor', 'Find-DgAutoRetryTogglePoint', 'Invoke-DgAutoRetryToggleOff',
             'Get-DgOffAnchorFallbackDecision', 'Test-DgOffClearedBySequence')) {
  Invoke-Expression $definition
}
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
$labelAssign = $workerAst.Find({
    param($node)
    ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$rgDgAutoRetryLabel')
  }, $true)
if (-not $labelAssign) { 'FAIL 본체에서 $rgDgAutoRetryLabel 정의를 찾지 못했습니다'; exit 1 }
Invoke-Expression $labelAssign.Extent.Text
$labelText = $rgDgAutoRetryLabel -join ','

function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -ceq "$Expect") { "OK   $Name" }
  else { "FAIL ${Name}: 실제 [$Actual] 기대 [$Expect]"; $script:fails++ }
}

# 아래는 워커의 함수와 구간을 이 프로세스 안에서 그대로 돌립니다. 그 안에 exit 가 있으면 시험이 거기서 끝나고, exit 0 이면 통과로 세므로 돌리기 전에 먼저 봅니다
function Get-ExitCount { param($Ast) return @($Ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count }
$offFunction = $workerAst.Find({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Invoke-DgAutoRetryToggleOff' }, $true)
Assert-Case '끄기 함수에는 정지(exit)가 없음 - 끄지 못해도 그대로 진행 (사용자 결정)' (Get-ExitCount $offFunction) 0
if ($fails -gt 0) { exit $fails }

# ── A. 자리 고르기: 글자 → 스위치 가운데 ──
# 실측 (2026-12-23, 1272 그림 18장): '자동'(646,654) · '재도전'(691,654) → 스위치 가운데 (602,653)
function New-Word { param([string]$Text, [int]$X, [int]$Y) return @{ Text = $Text; X = $X; Y = $Y } }
function Get-AnchorText { param($Anchor) if ($null -eq $Anchor) { return '없음' } return ('{0},{1}' -f $Anchor.X, $Anchor.Y) }
$wordAuto = New-Word '자동' 646 654
$wordRetry = New-Word '재도전' 691 654
foreach ($case in @(
    @{ N = "'자동' → 왼쪽 44 · 위 1"; W = @($wordAuto, $wordRetry); E = '602,653' },
    @{ N = "'재도전'이 먼저 와도 '자동'이 우선"; W = @((New-Word '재도전' 720 670), $wordAuto); E = '602,653' },
    @{ N = "'자동'을 못 읽으면 '재도전' → 왼쪽 89 · 위 1"; W = @($wordRetry); E = '602,653' },
    @{ N = '두 글자가 붙어 읽히면 받지 않음 (글자마다 거리가 달라 정확 일치만)'; W = @((New-Word '자동재도전' 668 654)); E = '없음' },
    @{ N = "다른 글자에 섞인 '자동'은 받지 않음"; W = @((New-Word '자동사냥' 646 654)); E = '없음' },
    @{ N = '빈 판독'; W = @(); E = '없음' },
    @{ N = '판독 없음($null)'; W = $null; E = '없음' })) {
  Assert-Case "A 자리: $($case.N)" (Get-AnchorText (Select-DgAutoRetryToggleAnchor -Words $case.W)) $case.E
}

# ── B. 찾기: 배율 3 → 2 → 4, 캡처가 끊기면 남은 배율로 넘어가지 않음 ──
$ocrKoreanEngine = 'ko-engine'
$fakeGame = [System.Diagnostics.Process]::GetCurrentProcess()
$script:badGame = 0
function Note-Game { param($Game) if (-not [object]::ReferenceEquals($Game, $fakeGame)) { $script:badGame++ } }
function Get-GameRegionOcrWords {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale = 3, $Engine)
  Note-Game $Game
  $script:findReads += , ("$ReferenceX,$ReferenceY,$RegionWidth,$RegionHeight/$Scale/$Engine")
  $i = $script:findReads.Count - 1
  if ($i -ge $script:findQueue.Count) { return }
  $next = $script:findQueue[$i]
  if ($next -is [string]) { $script:captureFailSerial++; $script:captureLossSerial++; return }   # 'fail' = 이 판독에서 캡처 실패
  return $next
}
foreach ($case in @(
    @{ N = '첫 배율에서 찾으면 거기서 끝'; Q = @(, @($wordAuto)); E = '602,653 | 3' },
    @{ N = '배율 3 이 비면 2'; Q = @(@(), @($wordRetry)); E = '602,653 | 3 2' },
    @{ N = '배율 3 · 2 가 비면 4'; Q = @(@(), @(), @($wordAuto)); E = '602,653 | 3 2 4' },
    @{ N = '세 배율 모두 없으면 없음'; Q = @(@(), @(), @()); E = '없음 | 3 2 4' },
    @{ N = '첫 판독에서 캡처 실패 → 곧바로 없음'; Q = @('fail', @($wordAuto)); E = '없음 | 3' },
    @{ N = '둘째 판독에서 캡처 실패 → 곧바로 없음'; Q = @(@(), 'fail', @($wordAuto)); E = '없음 | 3 2' })) {
  $script:findReads = @(); $script:findQueue = $case.Q; $script:captureFailSerial = 5   # 예전 실패가 쌓여 있어도 이번 판독만 봄
  $found = Find-DgAutoRetryTogglePoint -Game $fakeGame
  $scales = @($script:findReads | ForEach-Object { ($_ -split '/')[1] }) -join ' '
  Assert-Case "B 찾기: $($case.N)" ('{0} | {1}' -f (Get-AnchorText $found), $scales) $case.E
  Assert-Case "B 찾기: $($case.N) - 읽는 칸 · 엔진" (@($script:findReads | Where-Object { $_ -notmatch ('^' + [regex]::Escape($labelText) + '/\d/ko-engine$') }).Count) 0
}

# ── C. 끄기 고리 ──
# 판독 하나를 글자로 적습니다: on 켬 · off 끔 · unknown 색을 못 가림 · none 글자 없음 · fail 찾는 중 캡처 실패 · statefail 색을 읽는 중 캡처 실패
$script:mockPoint = @{ X = 602; Y = 653 }   # 이름을 달리합니다 - 워커 함수 안의 $togglePoint 와 같으면 대역이 그쪽 값(없음)을 읽음
function Test-UserRecentlyActive {
  param([int]$IdleMs = 2500)
  $i = $script:activeCalls; $script:activeCalls++
  if ($script:activeReadAt -gt 0 -and $script:readCalls -eq $script:activeReadAt -and $script:order[-1] -notlike 'sleep*') { return $true }   # 그 판독 도중에만 조작하고 쉬는 사이에 손을 뗌
  return [bool]($i -lt $script:activeQueue.Count -and $script:activeQueue[$i])
}
function Wait-UserYieldEnd { param($Game, [string]$Context) Note-Game $Game; $script:order += 'yield'; $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 1000; $script:userTouchTotalMs = [double]$script:userTouchTotalMs + 1000 }
function Move-CursorOutsideGame {
  param($Game)
  Note-Game $Game; $script:order += 'park'; $script:parkCalls++
  if ($script:parkCalls -eq $script:parkYieldAt) { $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 3000; $script:userTouchTotalMs = [double]$script:userTouchTotalMs + 3000 }   # 커서를 빼다 조작이 끝나길 기다린 회전
}
function Test-SafeStopDuringCaptureFail {
  $script:order += 'safe'; $script:safeCalls++
  if ($script:safeStopAt -gt 0 -and $script:safeCalls -ge $script:safeStopAt) { throw 'SAFESTOP' }
  if ($script:safeCalls -gt 200) { throw 'LOOP' }
}
function Test-CaptureRecovered {
  param($Game)
  Note-Game $Game; $script:order += 'probe'; $script:probeCalls++
  if ($script:probeCalls -eq $script:probeWaitAt) { Add-MockCoverWait }   # 화면이 돌아왔는지 보다가 다른 창이 걷히기를 기다림
  $script:failingRounds--
  if ($script:failingRounds -le 0) { $script:screenCaptureFailing = $false; return $true }
  return $false
}
function Register-MockFailure { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; $script:failingRounds = 1 }
function Add-MockCoverWait { $script:captureFailSerial++; $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 60000 }   # 읽는 자리에서 다른 창이 걷히기를 1분 기다림 (2026-12-27 '다른 창' 설계 나45)
function Get-AbyssChanceToggleState {
  param($Game, $Point)
  Note-Game $Game
  $script:order += "state($($Point.X),$($Point.Y))"
  if ($script:lastRead -eq 'statefail') { Register-MockFailure; return 'unknown' }
  return $script:lastRead
}
function Focus-Game { param($Game) Note-Game $Game; $script:order += 'focus' }
function Click-GamePoint {
  param($Game, $ReferenceX, $ReferenceY)
  Note-Game $Game
  $i = $script:clickCalls; $script:clickCalls++
  $script:order += "click($ReferenceX,$ReferenceY)"
  $kind = $(if ($i -lt $script:clickQueue.Count) { $script:clickQueue[$i] } else { 'ok' })
  $script:lastClickPerformed = ($kind -eq 'ok')
  $script:lastClickSkipReason = $(switch ($kind) { 'user' { 'user-active' } 'cursor' { 'cursor-not-ready' } default { '' } })
}
function Start-Sleep { param([int]$Seconds, [int]$Milliseconds) $script:order += "sleep$Milliseconds"; $script:sleeps++; if ($script:sleeps -gt 200) { throw 'LOOP' } }
function Write-RunLog { param([string]$Message) $script:logs += $Message }
function Save-DgCardDiagnostics { param($Game, [string]$Tag, $Region, $AltRegion, [string]$Label) Note-Game $Game; $script:order += "diag:$Tag" }

function Invoke-OffCase {
  param([string[]]$Reads = @(), [bool[]]$Active = @(), [string[]]$Clicks = @(), [int]$FailingRounds = 0, [int]$SafeStopAt = 0, [string]$Tag = '[던전]', [int]$ParkYieldAt = 0, [int]$ActiveReadAt = 0, [int]$ProbeWaitAt = 0)
  # 이 함수 안의 대역: 찾기는 위 B 에서 따로 보았으므로 여기서는 판독 차례만 돌려줍니다
  function Find-DgAutoRetryTogglePoint {
    param($Game)
    Note-Game $Game
    $i = $script:readCalls; $script:readCalls++
    if ($script:readCalls -gt 200) { throw 'LOOP' }
    $script:lastRead = $(if ($i -lt $script:readQueue.Count) { $script:readQueue[$i] } else { 'EMPTY' })
    $script:order += 'find'
    if ($script:lastRead -eq 'EMPTY') { throw '판독 차례가 모자랍니다' }
    if ($script:lastRead -eq 'fail') { Register-MockFailure; return $null }
    if ($script:lastRead -eq 'wait') { Add-MockCoverWait; return $null }
    if ($script:lastRead -eq 'none') { return $null }
    return $script:mockPoint
  }
  $script:readQueue = $Reads; $script:readCalls = 0; $script:lastRead = ''
  $script:activeQueue = $Active; $script:activeCalls = 0; $script:activeReadAt = $ActiveReadAt
  $script:clickQueue = $Clicks; $script:clickCalls = 0
  $script:order = @(); $script:logs = @(); $script:sleeps = 0
  $script:failingRounds = $FailingRounds; $script:screenCaptureFailing = ($FailingRounds -gt 0); $script:captureFailSerial = 7
  $script:safeStopAt = $SafeStopAt; $script:safeCalls = 0; $script:probeWaitAt = $ProbeWaitAt; $script:probeCalls = 0
  $script:parkYieldAt = $ParkYieldAt; $script:parkCalls = 0; $script:userYieldTotalMs = [double]4000; $script:userTouchTotalMs = [double]0   # 앞에서 기다린 시간이 이미 쌓여 있어도 이번 것만 봄
  $script:contentTag = $Tag
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = 'user-active'   # 앞 단계가 남긴 값 - 이 고리에 새어 들면 안 됨
  $result = $(try { [string](Invoke-DgAutoRetryToggleOff -Game $fakeGame) } catch { 'THROW ' + $_.Exception.Message })
  return @{ Result = $result; Order = ($script:order -join ' '); Logs = ($script:logs -join ' | '); Reads = $script:readCalls; Clicks = $script:clickCalls }
}
$readRound = 'park find state(602,653)'
$clickRound = "$readRound focus click(602,653) sleep900"
$warnLog = "[경고] 게임의 '자동 재도전' 스위치를 끄지 못해 켜진 채입니다 - 그대로 들어가면 판마다 날개를 더 쓰고, 게임이 스스로 다시 도전할 수 있습니다"

$r = Invoke-OffCase -Reads 'off'
Assert-Case 'C 꺼져 있으면 누르지 않음' "$($r.Result) / $($r.Order) / $($r.Logs)" "True / $readRound / [던전] '자동 재도전' 꺼짐 확인"
$r = Invoke-OffCase -Reads 'on', 'off'
Assert-Case 'C 켜져 있으면 그 자리를 한 번 누르고, 쉬었다가 커서를 치우고 다시 읽음' "$($r.Result) / $($r.Order)" "True / $clickRound $readRound"
Assert-Case 'C 켜져 있어 끈 기록' $r.Logs "[던전] '자동 재도전'이 켜져 있어 눌러 끕니다 (1/3) | [던전] '자동 재도전' 끔"
$r = Invoke-OffCase -Reads 'on', 'off' -Tag '[심층]'
Assert-Case 'C 심층은 심층 이름표로 기록' $r.Logs "[심층] '자동 재도전'이 켜져 있어 눌러 끕니다 (1/3) | [심층] '자동 재도전' 끔"
$r = Invoke-OffCase -Reads 'on', 'on', 'on', 'on', 'off'
Assert-Case 'C 누른 뒤 표시가 늦으면 다시 누르지 않고 기다림 (꺼짐 아닌 판독 3번까지)' "$($r.Result) / 누름 $($r.Clicks)" 'True / 누름 1'
$r = Invoke-OffCase -Reads 'on', 'on', 'on', 'on', 'on', 'off'
Assert-Case 'C 네 번째 판독도 켜짐이면 한 번 더 누름' "$($r.Result) / 누름 $($r.Clicks) / $($r.Logs)" ("True / 누름 2 / [던전] '자동 재도전'이 켜져 있어 눌러 끕니다 (1/3) | " +
  "[던전] '자동 재도전'이 켜져 있어 눌러 끕니다 (2/3) | [던전] '자동 재도전' 끔")
$r = Invoke-OffCase -Reads 'on', 'unknown', 'unknown', 'unknown', 'unknown'
Assert-Case 'C 누른 뒤 색을 못 가리면 다시 누르지 않음 (켜짐을 읽은 그 회전에만 누름)' "$($r.Result) / 누름 $($r.Clicks)" 'False / 누름 1'
$r = Invoke-OffCase -Reads (@('on') * 13)
Assert-Case 'C 끝내 안 꺼지면 세 번 누르고(판독 13번) 거짓 - 정지하지 않음' "$($r.Result) / 누름 $($r.Clicks) / 판독 $($r.Reads)" 'False / 누름 3 / 판독 13'
Assert-Case 'C 끝내 안 꺼지면 그림 한 장과 경고' "$(@($r.Order -split ' ' | Where-Object { $_ -like 'diag:*' }) -join ',') / $($r.Logs -like "*(3/3) | $([Management.Automation.WildcardPattern]::Escape($warnLog))")" 'diag:auto-retry / True'
$r = Invoke-OffCase -Reads 'none', 'none', 'none', 'none'
Assert-Case 'C 글자가 네 번 안 보이면 스위치 없는 화면으로 보고 그대로 진행' "$($r.Result) / $($r.Order) / $($r.Logs)" `
  "True / park find sleep900 park find sleep900 park find sleep900 park find / [던전] '자동 재도전' 스위치가 보이지 않습니다 - 그대로 진행합니다"
$r = Invoke-OffCase -Reads 'none', 'none', 'on', 'off'
Assert-Case 'C 글자가 늦게 보여도 켜짐이면 누름' "$($r.Result) / 누름 $($r.Clicks)" 'True / 누름 1'
$r = Invoke-OffCase -Reads 'on', 'none', 'none', 'none', 'none'
Assert-Case 'C 누른 뒤 글자가 사라지면 꺼졌다고 보지 않음' "$($r.Result) / 누름 $($r.Clicks) / $($r.Logs -like "*$([Management.Automation.WildcardPattern]::Escape($warnLog))")" 'False / 누름 1 / True'
$r = Invoke-OffCase -Reads 'unknown', 'unknown', 'unknown', 'unknown'
Assert-Case 'C 색을 못 가리면 누르지 않고 거짓' "$($r.Result) / 누름 $($r.Clicks) / $($r.Logs)" "False / 누름 0 / $warnLog"

# 캡처 실패 = 판정이 아니라 동결 (규칙 15)
$r = Invoke-OffCase -Reads 'off' -FailingRounds 3
Assert-Case 'C 시작부터 캡처가 끊기면 안전 검사 · 복구 탐침만 돌고, 되살아난 뒤 읽음' "$($r.Result) / $($r.Order)" "True / safe probe sleep700 safe probe sleep700 safe probe sleep700 $readRound"
$r = Invoke-OffCase -Reads 'none', 'none', 'none', 'fail', 'on', 'off'
Assert-Case 'C 찾는 중 캡처 실패는 판독 수에 들지 않음 (네 번째 유효 판독의 켜짐을 누름)' "$($r.Result) / 누름 $($r.Clicks) / 판독 $($r.Reads)" 'True / 누름 1 / 판독 6'
$r = Invoke-OffCase -Reads 'none', 'fail', 'none', 'fail', 'none', 'fail', 'none'
Assert-Case 'C 글자 없음과 캡처 실패가 번갈아 와도 유효 판독 4번에서 끝남 (실패 뒤에 처음부터 세면 끝나지 않음)' "$($r.Result) / 판독 $($r.Reads) / $($r.Logs)" `
  "True / 판독 7 / [던전] '자동 재도전' 스위치가 보이지 않습니다 - 그대로 진행합니다"
$r = Invoke-OffCase -Reads 'statefail', 'none', 'none', 'none', 'none'
Assert-Case "C 색을 읽는 중 캡처 실패한 회전은 통째로 버림 (누르지 않고 '보였다' 로도 세지 않음)" "$($r.Result) / 누름 $($r.Clicks) / $($r.Logs)" "True / 누름 0 / [던전] '자동 재도전' 스위치가 보이지 않습니다 - 그대로 진행합니다"
$r = Invoke-OffCase -Reads 'unknown', 'fail', 'none', 'none', 'none'
Assert-Case "C 판독 도중 캡처가 끊겨도 앞에서 본 스위치는 잊지 않음 (끊긴 그 판독만 버림)" "$($r.Result) / 판독 $($r.Reads) / $($r.Logs)" "False / 판독 5 / $warnLog"
$r = Invoke-OffCase -Reads 'off' -FailingRounds 99 -SafeStopAt 2
Assert-Case 'C 캡처가 끊긴 동안 안전 정지가 먹힘' "$($r.Result) / $($r.Order)" 'THROW SAFESTOP / safe probe sleep700 safe'

# 사용자 조작 = 양보 (규칙 4)
$r = Invoke-OffCase -Reads 'off' -Active $true
Assert-Case 'C 조작 중이면 끝날 때까지 기다린 뒤 읽음' "$($r.Result) / $($r.Order)" "True / yield $readRound"
$r = Invoke-OffCase -Reads 'on', 'off' -Active $false, $true, $true
Assert-Case 'C 판독 도중 조작이면 그 판독으로 누르지 않고 새로 읽음' "$($r.Result) / $($r.Order)" "True / $readRound yield $readRound"
$r = Invoke-OffCase -Reads 'none', 'none', 'none', 'none', 'none' -Active $false, $true
Assert-Case 'C 판독 도중 조작한 회전은 판독 수에 들지 않음' "$($r.Result) / 판독 $($r.Reads)" 'True / 판독 5'
$r = Invoke-OffCase -Reads (@('on') * 6 + 'off') -Clicks 'user', 'user', 'user', 'user', 'user', 'ok'
Assert-Case 'C 조작으로 생략된 누르기는 세지 않고, 곧바로 새로 읽어 다시 누름' "$($r.Result) / 누름 시도 $($r.Clicks) / $($r.Logs)" "True / 누름 시도 6 / [던전] '자동 재도전'이 켜져 있어 눌러 끕니다 (1/3) | [던전] '자동 재도전' 끔"
Assert-Case 'C 생략된 뒤에도 옛 자리를 다시 누르지 않음 (누르기마다 앞에 새 판독)' ([regex]::Matches($r.Order, [regex]::Escape("$readRound focus click(602,653)")).Count) 6
# 조작을 기다린 뒤에는 앞에서 센 판독과 '보였다'를 버리고 처음부터 셉니다. 그대로 두면 ① 기다리는 동안 사용자가 소탕을 켜서 스위치가 없어진 화면을 '끄지 못했다' 로 끝내
# 소모량 확인을 건너뛰고 ② 켜짐을 읽고도 조작으로 세 번 못 누른 뒤에는 색을 한 번만 못 가려도 한 번도 못 누르고 끝납니다
$r = Invoke-OffCase -Reads 'on', 'none', 'none', 'none', 'none' -Clicks 'user' -Active $false, $false, $true
Assert-Case "C 조작을 기다리는 동안 스위치가 없어졌으면 '끄지 못했다' 가 아니라 '보이지 않습니다'" "$($r.Result) / 누름 시도 $($r.Clicks) / 판독 $($r.Reads) / $($r.Logs)" `
  "True / 누름 시도 1 / 판독 5 / [던전] '자동 재도전' 스위치가 보이지 않습니다 - 그대로 진행합니다"
$r = Invoke-OffCase -Reads 'on', 'on', 'on', 'unknown', 'on', 'off' -Clicks 'user', 'user', 'user', 'ok' -Active $false, $false, $true, $false, $false, $true, $false, $false, $true
Assert-Case 'C 조작으로 세 번 못 누른 뒤 색을 한 번 못 가려도, 끝내지 않고 다시 읽어 누름' "$($r.Result) / 누름 시도 $($r.Clicks) / 판독 $($r.Reads) / $($r.Logs)" `
  "True / 누름 시도 4 / 판독 6 / [던전] '자동 재도전'이 켜져 있어 눌러 끕니다 (1/3) | [던전] '자동 재도전' 끔"
$r = Invoke-OffCase -Reads 'on', 'on', 'on', 'off' -Active $false, $false, $true
Assert-Case 'C 누른 뒤 조작이 끼어도 누른 횟수는 그대로 (켜짐이 한 번 더 읽혔다고 곧바로 다시 누르지 않음)' "$($r.Result) / 누름 시도 $($r.Clicks) / 판독 $($r.Reads)" 'True / 누름 시도 1 / 판독 4'
# 쉬는 사이에 시작된 조작은 서두에서만 보입니다 (판독 뒤에도 누르기 직전에도 안 잡힘)
$r = Invoke-OffCase -Reads 'unknown', 'none', 'none', 'none', 'none' -Active $false, $false, $true
Assert-Case "C 쉬는 사이에 시작된 조작을 서두에서 기다린 뒤에도 앞에서 센 것과 '보였다'를 버림" "$($r.Result) / 판독 $($r.Reads) / $($r.Logs)" "True / 판독 5 / [던전] '자동 재도전' 스위치가 보이지 않습니다 - 그대로 진행합니다"
# 판독 도중이나 누르기 직전에 조작을 봤는데 다음 서두에는 이미 손을 뗀 것으로 보이는 때 (차례: 서두 · 판독 뒤 · 서두 · 판독 뒤 …)
$r = Invoke-OffCase -Reads 'unknown', 'none', 'none', 'none', 'none', 'none' -Active $false, $false, $false, $true
Assert-Case "C 판독 도중 조작을 봤으면 곧 손을 떼도 앞에서 센 것과 '보였다'를 버림" "$($r.Result) / 판독 $($r.Reads) / $($r.Logs)" "True / 판독 6 / [던전] '자동 재도전' 스위치가 보이지 않습니다 - 그대로 진행합니다"
$r = Invoke-OffCase -Reads 'on', 'on', 'on', 'off' -Active $false, $false, $false, $true
Assert-Case 'C 그때도 누른 횟수는 그대로 (다음 켜짐에서 곧바로 다시 누르지 않음)' "$($r.Result) / 누름 시도 $($r.Clicks) / 판독 $($r.Reads)" 'True / 누름 시도 1 / 판독 4'
$r = Invoke-OffCase -Reads 'on', 'none', 'none', 'none', 'none' -Clicks 'user'
Assert-Case 'C 누르기 직전에 조작을 봤을 때도 같음' "$($r.Result) / 누름 시도 $($r.Clicks) / 판독 $($r.Reads) / $($r.Logs)" "True / 누름 시도 1 / 판독 5 / [던전] '자동 재도전' 스위치가 보이지 않습니다 - 그대로 진행합니다"
$r = Invoke-OffCase -Reads 'on', 'on', 'on', 'on', 'on', 'on', 'off' -Clicks 'ok', 'user'
Assert-Case 'C 두 번째 누르기 직전에 조작을 봤어도 첫 누른 횟수는 그대로' "$($r.Result) / 누름 시도 $($r.Clicks) / 판독 $($r.Reads)" 'True / 누름 시도 2 / 판독 7'
$r = Invoke-OffCase -Reads 'unknown', 'fail', 'none', 'none', 'none', 'none' -ActiveReadAt 2
Assert-Case "C 판독 도중 조작과 캡처 실패가 겹치고 화면이 돌아올 때 이미 손을 뗐어도 앞에서 센 것과 '보였다'를 버림" "$($r.Result) / 판독 $($r.Reads) / $($r.Logs)" "True / 판독 6 / [던전] '자동 재도전' 스위치가 보이지 않습니다 - 그대로 진행합니다"
# 다른 창이 걷히기를 기다린 뒤도 조작을 기다린 뒤와 같습니다 - 그사이 사용자가 소탕을 켰을 수 있습니다 (2026-12-27 '다른 창' 설계 나45). 기다린 일은 총 장부로만 보입니다(조작 확인은 이미 거짓)
$r = Invoke-OffCase -Reads 'unknown', 'wait', 'none', 'none', 'none', 'none'
Assert-Case "C 읽는 사이 다른 창이 걷히기를 기다린 뒤에도 앞에서 센 것과 '보였다'를 버림" "$($r.Result) / 판독 $($r.Reads) / $($r.Logs)" "True / 판독 6 / [던전] '자동 재도전' 스위치가 보이지 않습니다 - 그대로 진행합니다"
$r = Invoke-OffCase -Reads 'unknown', 'fail', 'none', 'none', 'none', 'none' -ProbeWaitAt 1
Assert-Case "C 화면이 돌아왔는지 보다가 기다린 뒤에도 앞에서 센 것과 '보였다'를 버림" "$($r.Result) / 판독 $($r.Reads) / $($r.Logs)" "True / 판독 6 / [던전] '자동 재도전' 스위치가 보이지 않습니다 - 그대로 진행합니다"
$r = Invoke-OffCase -Reads 'on', 'wait', 'on', 'on', 'off'
Assert-Case 'C 누른 뒤 기다림이 끼어도 누른 횟수는 그대로 (켜짐이 한 번 더 읽혔다고 곧바로 다시 누르지 않음)' "$($r.Result) / 누름 시도 $($r.Clicks) / 판독 $($r.Reads)" 'True / 누름 시도 1 / 판독 5'
# 커서를 창 밖으로 빼는 함수도 조작이 끝날 때까지 스스로 기다립니다 (손을 잠깐 멈췄다 다시 움직이면 서두가 아니라 거기서 기다림) - 그 뒤도 처음부터 셉니다
$r = Invoke-OffCase -Reads 'unknown', 'none', 'none', 'none', 'none' -ParkYieldAt 2
Assert-Case "C 커서를 빼다 조작이 끝나길 기다린 뒤에도 앞에서 센 것과 '보였다'를 버림" "$($r.Result) / 판독 $($r.Reads) / $($r.Logs)" "True / 판독 5 / [던전] '자동 재도전' 스위치가 보이지 않습니다 - 그대로 진행합니다"
$r = Invoke-OffCase -Reads 'on', 'on', 'on', 'off' -ParkYieldAt 3
Assert-Case 'C 커서를 빼다 기다렸어도 누른 횟수는 그대로 (곧바로 다시 누르지 않음)' "$($r.Result) / 누름 시도 $($r.Clicks) / 판독 $($r.Reads)" 'True / 누름 시도 1 / 판독 4'
$r = Invoke-OffCase -Reads 'off' -ParkYieldAt 1
Assert-Case 'C 그때 기다린 뒤의 판독은 새 판독이라 그대로 씀 (한 번 더 읽지 않음)' "$($r.Result) / $($r.Order)" "True / $readRound"
$r = Invoke-OffCase -Reads (@('on') * 13) -Clicks 'cursor', 'cursor', 'cursor'
Assert-Case 'C 커서 미확인으로 못 누른 것은 누르기 한도에 셈' "$($r.Result) / 누름 시도 $($r.Clicks) / $($r.Logs)" ("False / 누름 시도 3 / " +
  "[던전] '자동 재도전'이 켜져 있어 끄려 했으나 누르지 못했습니다 (커서 미확인) (1/3) | [던전] '자동 재도전'이 켜져 있어 끄려 했으나 누르지 못했습니다 (커서 미확인) (2/3) | " +
  "[던전] '자동 재도전'이 켜져 있어 끄려 했으나 누르지 못했습니다 (커서 미확인) (3/3) | $warnLog")
Assert-Case 'B · C 모든 판독 · 누르기가 같은 게임 창을 봄' $script:badGame 0

$offLoops = @($offFunction.FindAll({ param($node) $node -is [System.Management.Automation.Language.WhileStatementAst] }, $true))
Assert-Case 'C 회전 서두가 앞 누르기의 생략 사유를 비움 (규칙 4)' ('{0} / {1}' -f $offLoops.Count, $offLoops[0].Body.Statements[0].Extent.Text) "1 / `$script:lastClickSkipReason = ''"

# ── D. 소모량 확인 구간 (소탕을 끈 길) ──
$cycleAst = $workerAst.Find({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Invoke-NormalDungeonCycle' }, $true)
$callText = '$autoRetryCleared = [bool](Invoke-DgAutoRetryToggleOff -Game $Game)'
$sweepOffIfs = @($cycleAst.FindAll({
      param($node)
      $node -is [System.Management.Automation.Language.IfStatementAst] -and $node.ElseClause -and $node.ElseClause.Statements.Count -gt 0 -and
      $node.ElseClause.Statements[0].Extent.Text -eq $callText
    }, $true))
Assert-Case 'D 소탕을 끈 길은 한 곳이고, 첫 문장이 스위치 끄기 (소모량 판독보다 앞)' $sweepOffIfs.Count 1
function ConvertTo-TestBlock {
  # 구간을 그대로 실행하되 exit 만 예외로 바꿉니다 (시험 프로세스가 끝나지 않게)
  param([string]$Text)
  $inner = $Text.Trim()
  if ($inner.StartsWith('{')) { $inner = $inner.Substring(1, $inner.Length - 2) }
  $block = [scriptblock]::Create(($inner -replace '(?m)^(\s*)exit 4\s*$', "`$1throw 'EXIT4'"))
  $left = Get-ExitCount $block.Ast
  if ($left -gt 0) { Write-Host "FAIL 이 구간에 exit 4 가 아닌 정지가 ${left}곳 있습니다 - 시험이 다루는 정지는 exit 4 뿐입니다"; exit 1 }
  return $block
}
$sweepOffBlock = $(if ($sweepOffIfs.Count -eq 1) { ConvertTo-TestBlock $sweepOffIfs[0].ElseClause.Extent.Text } else { $null })
function Invoke-SweepOffCase {
  param([bool[]]$Toggle, [object[]]$Costs = @(), [bool]$Custom = $false, [bool]$CardOk = $true, [bool]$CardClicked = $false, [bool]$SetOk = $true, [int[]]$Valid = @(10, 20), [switch]$Deep, [string[]]$Clicks = @(), [object[]]$WordPoint = @($null))
  function Invoke-DgAutoRetryToggleOff { param($Game) $i = $script:toggleCalls; $script:toggleCalls++; $script:order += 'toggle'; return $script:toggleQueue[$i] }
  function Get-DgTributeCost {
    param($Game, $ValidCosts)
    $i = $script:costCalls; $script:costCalls++; $script:order += 'cost'
    if ($i -ge $script:costQueue.Count) { return $null }
    return $script:costQueue[$i]
  }
  function Set-DgToggleCard {
    param($Game, $Region, $AltRegion, $ClickPoint, [bool]$WantSelected, [string]$Label, [switch]$AnchorClickToText)
    $script:order += "set($WantSelected)"
    $script:dgToggleRechecked = $script:setOk; $script:dgToggleClicked = $script:setOk
    $script:dgToggleUnknownWordPoint = $script:mockWordPoint[[Math]::Min($script:setCalls, $script:mockWordPoint.Count - 1)]; $script:setCalls++   # 카드를 볼 때마다 읽힌 낱말의 자리 (마지막 것을 되풀이 · 빈 값 = 못 읽음)
    return $script:setOk
  }
  function Start-Sleep { param([int]$Seconds, [int]$Milliseconds) }
  $script:toggleQueue = $Toggle; $script:toggleCalls = 0; $script:costQueue = $Costs; $script:costCalls = 0; $script:setOk = $SetOk
  $script:order = @(); $script:logs = @(); $script:activeQueue = @(); $script:activeCalls = 0; $script:activeReadAt = 0
  $script:customMode = $Custom; $script:dgCostImeBlocked = $false; $script:screenCaptureFailing = $false; $script:contentTag = $(if ($Deep) { '[심층]' } else { '[던전]' })
  $script:clickQueue = $Clicks; $script:clickCalls = 0; $script:mockWordPoint = $WordPoint; $script:setCalls = 0
  # 워커가 이 구간에 들어올 때 이미 정해져 있는 값
  $Game = $fakeGame
  $coinToggleClicked = $CardClicked; $coinToggleOk = $CardOk; $coinToggleRechecked = $CardOk
  if ($Deep) { $Valid = @(1, 2) }   # 심층에서 받는 소모량
  $dgValidCosts = $Valid; $dgCurrencyName = $(if ($Deep) { '마족공물' } else { '은동전' }); $deepMode = [bool]$Deep; $autoRetryCleared = $true
  $rgDgCoinButton = @(1, 2, 3, 4); $rgDgCoinButtonAlt = $null; $ptDgCoinButton = @(5, 6)
  $result = '진행'
  try { . $sweepOffBlock } catch { $result = $_.Exception.Message }
  return @{ Result = $result; Order = ($script:order -join ' '); Logs = ($script:logs -join ' | '); Cleared = $autoRetryCleared }
}
$r = Invoke-SweepOffCase -Toggle $true -Costs @($null)
Assert-Case 'D 스위치가 꺼져 있으면 그다음 소모량을 읽고 진행' "$($r.Result) / $($r.Order) / $($r.Cleared)" '진행 / toggle cost / True'
$r = Invoke-SweepOffCase -Toggle $false -Costs @(1) -Deep
Assert-Case 'D 끄지 못하면 소모량을 읽지도 카드를 누르지도 않고 진행 (심층은 날개 3 을 1 로 읽음)' "$($r.Result) / $($r.Order) / $($r.Cleared)" '진행 / toggle / False'
Assert-Case 'D 끄지 못해 건너뛴 까닭을 적음' ($r.Logs -like '*입장 버튼의 숫자가 날개 수일 수 있어 마족공물 소모량 확인은 건너뜁니다*') $true
# 심층에서 소탕 카드 글자까지 못 읽은 채 날개 3 이 1 로 읽히면 카드를 한 번 눌러 소탕을 도로 켤 수 있습니다. 끄지 못한 스위치가 보였으면 그 길로 가지 않습니다
foreach ($custom in $false, $true) {
  $r = Invoke-SweepOffCase -Toggle $false -Costs @(1, 1, 1, 1, 1, 1) -Deep -CardOk $false -Custom $custom
  Assert-Case "D 심층$(if ($custom) { ' 커스텀' })에서 카드 글자까지 못 읽었어도 카드를 누르지 않고 진행" "$($r.Result) / $($r.Order) / $($r.Cleared)" '진행 / toggle / False'
}
# 위 두 줄이 헛통과가 아닌지: 스위치에 문제가 없을 때 같은 판독(카드 글자 못 읽음 · 숫자 1)이면 원래대로 카드를 누릅니다
$r = Invoke-SweepOffCase -Toggle $true, $true -Costs @(1, $null) -Deep -CardOk $false
Assert-Case 'D 스위치가 문제없으면 같은 판독에서 원래대로 소탕을 끔' "$($r.Result) / $($r.Order)" '진행 / toggle cost set(False) toggle cost'
Assert-Case 'D 심층의 그 기록은 마족공물 (은동전이라고 적지 않음)' ($r.Logs -like '*소모량 표시 사라짐 - 마족공물 미사용 확인') $true
$r = Invoke-SweepOffCase -Toggle $false -Costs @($null) -Custom $true -CardOk $false
Assert-Case 'D 커스텀에서 카드 글자를 못 읽었어도, 끄지 못한 스위치가 보였으면 멈추지 않음' "$($r.Result) / $($r.Order)" '진행 / toggle'
$r = Invoke-SweepOffCase -Toggle $true -Costs @($null) -Custom $true -CardOk $false
Assert-Case 'D 스위치가 문제없으면 커스텀의 원래 정지는 그대로' "$($r.Result) / $($r.Order)" 'EXIT4 / toggle cost diag:stop'
$r = Invoke-SweepOffCase -Toggle $true -Costs @($null) -CardClicked $true
Assert-Case 'D 방금 소탕을 끈 것을 확인했으면 스위치만 보고 소모량은 보지 않음 (원래 동작)' "$($r.Result) / $($r.Order)" '진행 / toggle'
$r = Invoke-SweepOffCase -Toggle $true, $true -Costs @(10, $null)
Assert-Case 'D 소탕이 켜진 채였으면 끈 뒤 새로 나온 스위치를 먼저 보고 소모량을 읽음' "$($r.Result) / $($r.Order) / $($r.Cleared)" '진행 / toggle cost set(False) toggle cost / True'
Assert-Case 'D 그때의 기록은 원래대로' ($r.Logs -like '*소모량 표시 사라짐 - 은동전 미사용 확인') $true
$r = Invoke-SweepOffCase -Toggle $true, $false -Costs @(10, 1) -Custom $true
Assert-Case 'D 새로 나온 스위치를 끄지 못하면 소탕이 꺼진 것으로 보고 소모량을 읽지 않음' "$($r.Result) / $($r.Order) / $($r.Cleared)" '진행 / toggle cost set(False) toggle / False'
Assert-Case 'D 그때의 기록' ($r.Logs -like "*'자동 재도전' 스위치가 나타나 소탕이 꺼진 화면입니다 - 은동전 미사용 확인") $true
$r = Invoke-SweepOffCase -Toggle $true, $true -Costs @(10, 10, 10, 10, 10, 10, 10) -Custom $true -SetOk $false
Assert-Case 'D 소탕이 끝내 안 꺼지면 커스텀은 원래대로 정지' "$($r.Result) / $($r.Logs -like '*미사용 항목인데 소탕 해제가 안 됩니다*')" 'EXIT4 / True'
# 심층 해제 폴백(카드 글자를 못 읽어, 읽힌 낱말의 자리를 한 번 누름)이 물러나면 손이 쉬고 있어도 기다린 뒤 카드부터 다시 봅니다. 예전에는 쉬지 않고 옛 자리를 되풀이해
# 눌렀습니다 (2026-12-27 '다른 창' 설계 나26). 다시 볼 때 낱말의 자리가 바뀌었으면 바뀐 자리를 누릅니다
$fallbackHead = 'toggle cost set(False) cost diag:fallback-before cost focus click(70,80)'
$r = Invoke-SweepOffCase -Toggle $true, $true -Costs @(1, 1, 1, $null, $null) -Deep -CardOk $false -SetOk $false -WordPoint @{ X = 70; Y = 80; Text = '人에E' } -Clicks 'ok'
Assert-Case 'D 폴백: 그냥 눌리면 지금과 같음' "$($r.Result) / $($r.Order)" "진행 / $fallbackHead toggle cost cost"
$r = Invoke-SweepOffCase -Toggle $true, $true -Costs @(1, 1, 1, 1, 1, $null, $null) -Deep -CardOk $false -SetOk $false -WordPoint @{ X = 70; Y = 80; Text = '人에E' } -Clicks 'user', 'ok'
Assert-Case 'D 폴백: 물러나면 기다린 뒤 카드 · 소모량부터 다시 보고 누름' "$($r.Result) / $($r.Order)" "진행 / $fallbackHead yield set(False) cost cost focus click(70,80) toggle cost cost"
$r = Invoke-SweepOffCase -Toggle $true, $true -Costs @(1, 1, 1, 1, 1, $null, $null) -Deep -CardOk $false -SetOk $false -WordPoint @{ X = 70; Y = 80; Text = '人에E' }, @{ X = 75; Y = 95; Text = '人에E' } -Clicks 'user', 'ok'
Assert-Case 'D 폴백: 다시 볼 때 낱말의 자리가 바뀌었으면 바뀐 자리를 누름' "$($r.Result) / $($r.Order)" "진행 / $fallbackHead yield set(False) cost cost focus click(75,95) toggle cost cost"
$r = Invoke-SweepOffCase -Toggle $true, $true -Costs @(1, 1, 1, 1, 1, $null, $null) -Deep -CardOk $false -SetOk $false -WordPoint @{ X = 70; Y = 80; Text = '人에E' }, $null -Clicks 'user', 'ok'
Assert-Case 'D 폴백: 다시 볼 때 낱말을 못 찾으면 옛 자리를 누르지 않고 소모량만 지켜봄' "$($r.Result) / $($r.Order)" "진행 / $fallbackHead yield set(False) cost toggle cost cost"
$r = Invoke-SweepOffCase -Toggle $true, $true -Costs @(1, 1, 1, $null, $null, $null) -Deep -CardOk $false -SetOk $false -WordPoint @{ X = 70; Y = 80; Text = '人에E' } -Clicks 'user'
Assert-Case 'D 폴백: 기다린 뒤 소모량이 사라졌으면 더 누르지 않음' "$($r.Result) / $($r.Order)" "진행 / $fallbackHead yield set(False) cost toggle cost"
$r = Invoke-SweepOffCase -Toggle $true, $true -Costs @(1, 1, 1, $null, $null) -Deep -CardOk $false -SetOk $false -WordPoint @{ X = 70; Y = 80; Text = '人에E' } -Clicks 'cursor'
Assert-Case 'D 폴백: 커서 미확인은 지금처럼 한 번으로 끝' "$($r.Result) / $($r.Order) / $($r.Logs -like '*폴백 클릭을 건너뜀 (커서 확인 실패)*')" "진행 / $fallbackHead toggle cost / True"

# ── E. 매칭: '파티 찾기'는 흐려져 눌리지 않으므로 정지, '우연한 만남'은 그대로 ──
$matchIfs = @($cycleAst.FindAll({
      param($node)
      $node -is [System.Management.Automation.Language.IfStatementAst] -and $node.Clauses[0].Item1.Extent.Text -eq '$ndMatching -eq ''우연한 만남''' -and
      $node.ElseClause -and $node.ElseClause.Statements.Count -gt 0 -and $node.ElseClause.Statements[0].Extent.Text -like 'if (-not $autoRetryCleared) {*'
    }, $true))
Assert-Case "E '파티 찾기' 갈래의 첫 문장이 스위치 확인 (토글 · 누르기보다 앞)" $matchIfs.Count 1
$partyGate = $(if ($matchIfs.Count -eq 1) { ConvertTo-TestBlock $matchIfs[0].ElseClause.Statements[0].Extent.Text } else { $null })
function Invoke-PartyGate {
  param([bool]$Cleared)
  $autoRetryCleared = $Cleared; $script:logs = @()
  $result = '진행'
  try { . $partyGate } catch { $result = $_.Exception.Message }
  return "$result / $($script:logs -join ' | ')"
}
Assert-Case "E 끄지 못했으면 '파티 찾기'를 누르지 않고 까닭을 적고 정지" (Invoke-PartyGate -Cleared $false) `
  "EXIT4 / [완료] '자동 재도전' 스위치가 켜져 있으면 '파티 찾기'가 눌리지 않아 정지합니다. 게임에서 스위치를 끈 뒤 다시 시작해 주세요."
Assert-Case "E 문제없으면 '파티 찾기'로 넘어감" (Invoke-PartyGate -Cleared $true) '진행 / '
if ($matchIfs.Count -eq 1) {
  Assert-Case "E '우연한 만남' 갈래는 스위치를 끄지 못했어도 막지 않음 (사용자 결정 '그대로 들어가기')" ($matchIfs[0].Clauses[0].Item2.Extent.Text -match '\$autoRetryCleared') $false
}

# ── F. 부르는 자리 ──
$workerCode = Remove-SourceComments -Text ([IO.File]::ReadAllText($workerPath))
$callPattern = 'Invoke-DgAutoRetryToggleOff -Game \$Game'
Assert-Case 'F 부르는 곳은 던전 한 판 함수 안 세 곳뿐 (사냥터에는 이 스위치가 없음)' `
  ('{0} / {1}' -f [regex]::Matches($workerCode, $callPattern).Count, [regex]::Matches((Remove-SourceComments -Text $cycleAst.Extent.Text), $callPattern).Count) '3 / 3'
$initAssigns = @($cycleAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.AssignmentStatementAst] -and $node.Extent.Text -eq '$autoRetryCleared = $true' }, $true))
Assert-Case 'F 첫 값은 참 (소탕을 켠 판에는 스위치가 없음) - 소탕 갈래보다 앞에서 한 번' `
  ('{0} / {1}' -f $initAssigns.Count, ($initAssigns.Count -eq 1 -and $sweepOffIfs.Count -eq 1 -and $initAssigns[0].Extent.StartOffset -lt $sweepOffIfs[0].Extent.StartOffset)) '1 / True'
# 입장이 거부돼 소탕을 끈 뒤에도 한 번: 끄기 → 스위치 → '이번 해제는 끝' 표시. 그대로 들어가기로 한 결정이라 결과는 버립니다
$voidCalls = @($cycleAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.PipelineAst] -and $node.Extent.Text -eq '[void](Invoke-DgAutoRetryToggleOff -Game $Game)' }, $true))
$entryOrder = '(없음)'
if ($voidCalls.Count -eq 1) {
  $siblings = @($voidCalls[0].Parent.Statements | ForEach-Object { $_.Extent.Text })
  $entryOrder = '{0} < {1} < {2}' -f [Array]::FindIndex([string[]]$siblings, [Predicate[string]] { param($text) $text -like '$coinOffOk = *Set-DgToggleCard*' }),
    [Array]::IndexOf($siblings, '[void](Invoke-DgAutoRetryToggleOff -Game $Game)'), [Array]::IndexOf($siblings, '$coinFallbackDone = $true')
}
Assert-Case 'F 입장이 거부돼 소탕을 끈 갈래: 소탕 끄기 → 스위치 끄기 → 해제 끝 표시' `
  ($entryOrder -match '^(\d+) < (\d+) < (\d+)$' -and [int]$Matches[1] -lt [int]$Matches[2] -and [int]$Matches[2] -lt [int]$Matches[3]) $true

exit $fails
