# 게임이 다른 창에 가려졌는지 답하는 함수 진리표 (2026-12-27 신설 - '다른 창이 게임을 가릴 때 기다리기' 2절 · 시험 S1 ~ S16)
#
# 관측: 다른 창이 게임을 덮은 채 화면을 읽어 멈춘 일이 여섯 번 있었습니다(2026-09-04 터미널 61% · 09-17 크롬 89% · 10-08 · 11-12 폴더 46% · 11-13 최대화한 창 · 12-03 제목줄 없는 창 79%).
# 여섯 번 모두 지금 보는 네 점에 걸렸습니다. 읽는 입구 · 올리기 · 누르기가 이 답 하나를 함께 씁니다 - 둘이 다르게 답하면 읽기는 지나가는데 누르기만 물러나 끝없이 돕니다.
#
# 화면은 보지 않습니다. 창을 조회하는 C# 형 HoneyNogiCover 만 같은 이름의 가짜로 바꾸고, 사실 모으기(Get-GameCoverFacts) · 판정(Resolve-GameCoverState) · 기억은 소스를 그대로 돌립니다.
# 진짜 C# 은 창 없이 볼 수 있는 것(핸들 0)과 글로만 봅니다. 실제 창으로 보는 것은 실기 몫입니다.
#   ① 판정 : 최소화 · 좌표 못 읽음 · 점에 창 없음 · 보통 창 · '늘 위' 작은 창 / 큰 창 · 올려 봤는데 남은 창
#   ② 기억 : 네 점에서 사라지면 잊음 · 최소화된 동안은 안 잊음
#   ③ 사실 모으기 : 네 점 · 꺼진 게임의 빈 핸들 · 넓이는 필요할 때만 · 돌려주는 칸
#   ④ 진짜 C# : 핸들 0 이면 '창 좌표를 못 읽음' · 게임이 띄운 창을 게임으로 보는 글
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

# ── 가짜 창 조회: 이름과 모양은 워커의 시작 Add-Type 과 같습니다 ──
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
public static class HoneyNogiCover {
  public static long[] Answer = new long[18];
  public static Dictionary<long, double> ShareByWindow = new Dictionary<long, double>();
  public static int ShareCalls = 0;
  public static string LastProbe = "";
  public static string LastShare = "";
  public static long[] Probe(IntPtr game, uint gamePid, double[] fx, double[] fy) {
    List<string> points = new List<string>();
    for (int i = 0; i < fx.Length; i++) { points.Add(fx[i].ToString("0.00") + "," + fy[i].ToString("0.00")); }
    LastProbe = "창 " + game.ToInt64() + " · 프로세스 " + gamePid + " · 점 " + string.Join(" / ", points.ToArray());
    return (long[])Answer.Clone();
  }
  // 넘겨받은 창들이 덮은 넓이의 합 - 같은 창이 여러 점에 있어도 한 번만 셈
  public static double CoveredShare(IntPtr game, long[] windows, int cols, int rows) {
    ShareCalls++;
    LastShare = cols + "x" + rows;
    double sum = 0.0;
    List<long> seen = new List<long>();
    foreach (long window in windows) {
      if (seen.Contains(window)) { continue; }
      seen.Add(window);
      double share;
      if (ShareByWindow.TryGetValue(window, out share)) { sum += share; }
    }
    return sum;
  }
}
'@

foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Test-CoverWindowStays', 'Get-GameCoverFacts', 'Resolve-GameCoverState', 'Get-GameCoverState', 'Test-GameCovered')) {
  . ([scriptblock]::Create($definition))
}
$fakeGame = [System.Diagnostics.Process]::GetCurrentProcess()   # 함수의 형식이 Process 라 이 프로세스를 넘깁니다 - 창은 위 가짜 클래스가 답합니다
$script:coverSurvivors = @{}

# 창 이름 = 종류 + 덮은 넓이(%) + 구분 글자. 'top14' 는 게임의 14%를 덮은 '늘 위' 창, 'plain46' 은 46%를 덮은 보통 창
$script:windowHandles = @{}
function Get-CoverHandle {
  param([string]$Name)
  if (-not $script:windowHandles.ContainsKey($Name)) { $script:windowHandles[$Name] = [long](200 + $script:windowHandles.Count) }
  return [long]$script:windowHandles[$Name]
}
function Set-CoverScreen {
  # 네 점의 자리: 한가운데 · 오른쪽 위 · 아래 가운데 · 왼쪽 가운데. 'game' 게임 / 'owned' 게임이 띄운 딸린 창(진짜 C# 이 게임으로 답함) / 'none' 창 없음 / 그 밖은 위 이름의 창
  param([int]$State = 0, [switch]$Front, [string[]]$Points = @('game', 'game', 'game', 'game'))
  $answer = New-Object 'long[]' 18
  $answer[0] = $State
  $answer[1] = $(if ($Front) { 1 } else { 0 })
  [HoneyNogiCover]::ShareByWindow.Clear()
  if ($State -eq 0) {
    for ($i = 0; $i -lt 4; $i++) {
      $at = 2 + 4 * $i
      $pointName = $Points[$i]
      if ($pointName -eq 'game') { $answer[$at] = 100; $answer[$at + 3] = 10 }
      elseif ($pointName -eq 'owned') { $answer[$at] = 101; $answer[$at + 3] = 10 }
      elseif ($pointName -eq 'none') { $answer[$at + 1] = 1 }
      elseif ($pointName -match '^(top|plain)([\d.]+)[a-z]?$') {
        $answer[$at] = Get-CoverHandle $pointName
        $answer[$at + 1] = 2
        $answer[$at + 2] = $(if ($Matches[1] -eq 'top') { 1 } else { 0 })
        $answer[$at + 3] = 77
        [HoneyNogiCover]::ShareByWindow[(Get-CoverHandle $pointName)] = [double]$Matches[2] / 100.0
      } else { throw "모르는 점 이름: $pointName" }
    }
  }
  [HoneyNogiCover]::Answer = $answer
}
$script:coveredAsked = 0; $script:coveredTrue = 0; $script:coveredWrong = 0
function Get-CoverAnswer {
  param([switch]$NoGame)
  [HoneyNogiCover]::ShareCalls = 0
  $askedGame = $(if ($NoGame) { $null } else { $fakeGame })
  $cover = Get-GameCoverState -Game $askedGame
  $answerText = '{0} · {1} · 상태 {2} · 넓이 {3}번' -f $cover.Kind, $(if ($cover.Blocks) { '막음' } else { '안 막음' }), $cover.State, [HoneyNogiCover]::ShareCalls
  # 올리기 · 누르기 · 키가 묻는 함수(Test-GameCovered)도 같은 화면에서 물어 봅니다 - 둘이 다르게 답하면 읽기는 지나가는데 누르기만 물러납니다 (S16)
  $covered = @(Test-GameCovered -Game $askedGame)
  $script:coveredAsked++
  if ($covered[0] -eq $true) { $script:coveredTrue++ }
  if ($covered.Count -ne 1 -or $covered[0] -isnot [bool] -or $covered[0] -ne [bool]$cover.Blocks) { $script:coveredWrong++ }
  return $answerText
}
function Get-RememberedText { return ((@($script:coverSurvivors.Keys) | Sort-Object) -join ',') }

# ── ① 판정 ──
Set-CoverScreen -State 1
Check-Equal 'S1 최소화' (Get-CoverAnswer) 'minimized · 막음 · 상태 1 · 넓이 0번'
Set-CoverScreen -State 2
Check-Equal 'S2 창 좌표를 못 읽음 (화면 끊김 규칙이 받음)' (Get-CoverAnswer) 'clear · 안 막음 · 상태 2 · 넓이 0번'
Set-CoverScreen -State 3
Check-Equal 'S2 창 크기가 0' (Get-CoverAnswer) 'clear · 안 막음 · 상태 3 · 넓이 0번'
Set-CoverScreen
Check-Equal 'S2 게임을 안 넘김' (Get-CoverAnswer -NoGame) 'clear · 안 막음 · 상태 3 · 넓이 0번'
Set-CoverScreen -Points @('game', 'game', 'game', 'game')
Check-Equal 'S3 네 점이 모두 게임' (Get-CoverAnswer) 'clear · 안 막음 · 상태 0 · 넓이 0번'
Set-CoverScreen -Points @('owned', 'game', 'owned', 'owned')
Check-Equal 'S3 게임이 띄운 딸린 창' (Get-CoverAnswer) 'clear · 안 막음 · 상태 0 · 넓이 0번'
Set-CoverScreen -Points @('game', 'game', 'none', 'game')
Check-Equal 'S4 한 점에 창이 없음 (게임이 화면 밖에 걸친 때)' (Get-CoverAnswer) 'clear · 안 막음 · 상태 0 · 넓이 0번'
Set-CoverScreen -Points @('none', 'none', 'none', 'none')
Check-Equal 'S4 네 점 모두 창이 없음' (Get-CoverAnswer) 'clear · 안 막음 · 상태 0 · 넓이 0번'
foreach ($pointIndex in 0..3) {
  $onePoint = @('game', 'game', 'game', 'game'); $onePoint[$pointIndex] = 'plain5'
  Set-CoverScreen -Points $onePoint
  Check-Equal "S5 보통 창이 한 점만 ($($pointIndex + 1)번째 점)" (Get-CoverAnswer) 'window · 막음 · 상태 0 · 넓이 0번'
}
Set-CoverScreen -Points @('plain100', 'plain100', 'plain100', 'plain100')
Check-Equal 'S5 보통 창이 네 점 모두 (11-13 최대화한 창)' (Get-CoverAnswer) 'window · 막음 · 상태 0 · 넓이 0번'
Set-CoverScreen -Front -Points @('plain100', 'plain100', 'plain100', 'plain100')
Check-Equal 'S6 보통 창이 네 점 모두인데 앞 창은 게임' (Get-CoverAnswer) 'window · 막음 · 상태 0 · 넓이 0번'
Set-CoverScreen -Points @('game', 'top14', 'game', 'game')
Check-Equal 'S7 늘 위 작은 영상 창이 한 점' (Get-CoverAnswer) 'stays-small · 안 막음 · 상태 0 · 넓이 1번'
Set-CoverScreen -Points @('top14', 'game', 'top14', 'top14')
Check-Equal 'S8 늘 위 작은 영상 창이 세 점 - 점 수가 아니라 넓이로 봄' (Get-CoverAnswer) 'stays-small · 안 막음 · 상태 0 · 넓이 1번'
Set-CoverScreen -Front -Points @('top89', 'top89', 'top89', 'game')
Check-Equal 'S9 늘 위 큰 창이고 앞 창은 게임 - 올려도 남음' (Get-CoverAnswer) 'stays-big · 막음 · 상태 0 · 넓이 1번'
Set-CoverScreen -Points @('top89', 'top89', 'top89', 'game')
Check-Equal 'S9 늘 위 큰 창이고 앞 창은 게임이 아님 - 한 번 올려 봄' (Get-CoverAnswer) 'window · 막음 · 상태 0 · 넓이 1번'
Set-CoverScreen -Points @('top14', 'game', 'plain5', 'game')
Check-Equal 'S10 늘 위 작은 창 + 보통 창 (보통 창이 하나라도 있으면 넓이를 안 셈)' (Get-CoverAnswer) 'window · 막음 · 상태 0 · 넓이 0번'
Set-CoverScreen -Front -Points @('top30a', 'top30b', 'game', 'game')
Check-Equal 'S11 늘 위 둘이 30%씩 - 덮은 넓이의 합으로 봄' (Get-CoverAnswer) 'stays-big · 막음 · 상태 0 · 넓이 1번'
$script:coverSurvivors = @{ (Get-CoverHandle 'plain30') = $true }
Set-CoverScreen -Front -Points @('plain30', 'game', 'game', 'plain30')
Check-Equal 'S12 올려 봤는데 남은 창 30%' (Get-CoverAnswer) 'stays-small · 안 막음 · 상태 0 · 넓이 1번'
$script:coverSurvivors = @{ (Get-CoverHandle 'plain70') = $true }
Set-CoverScreen -Front -Points @('plain70', 'game', 'game', 'plain70')
Check-Equal 'S12 올려 봤는데 남은 창 70%' (Get-CoverAnswer) 'stays-big · 막음 · 상태 0 · 넓이 1번'
$script:coverSurvivors = @{}
Set-CoverScreen -Front -Points @('top50', 'top50', 'game', 'game')
Check-Equal 'S13 넓이 50.0% 는 큰 창' (Get-CoverAnswer) 'stays-big · 막음 · 상태 0 · 넓이 1번'
Set-CoverScreen -Front -Points @('top49.9', 'top49.9', 'game', 'game')
Check-Equal 'S13 넓이 49.9% 는 작은 창' (Get-CoverAnswer) 'stays-small · 안 막음 · 상태 0 · 넓이 1번'

# ── ② 기억 ──
$script:coverSurvivors = @{ (Get-CoverHandle 'plain30') = $true }
Set-CoverScreen -Front -Points @('plain30', 'game', 'game', 'game')
$remembered = @(Get-CoverAnswer)
Set-CoverScreen -Front
$remembered += Get-CoverAnswer
$remembered += "기억 [$(Get-RememberedText)]"
Set-CoverScreen -Front -Points @('plain30', 'game', 'game', 'game')
$remembered += Get-CoverAnswer
Check-Equal 'S14 네 점에서 사라진 창은 잊음 - 다시 덮으면 처음 보는 창' ($remembered -join ' → ') `
  'stays-small · 안 막음 · 상태 0 · 넓이 1번 → clear · 안 막음 · 상태 0 · 넓이 0번 → 기억 [] → window · 막음 · 상태 0 · 넓이 0번'
$script:coverSurvivors = @{ (Get-CoverHandle 'plain30') = $true; (Get-CoverHandle 'plain70') = $true }
Set-CoverScreen -Front -Points @('plain30', 'game', 'game', 'game')
[void](Get-CoverAnswer)
Check-Equal 'S14 둘 가운데 사라진 것만 잊음' (Get-RememberedText) "$(Get-CoverHandle 'plain30')"
foreach ($hiddenState in 1, 2, 3) {
  $script:coverSurvivors = @{ (Get-CoverHandle 'plain30') = $true }
  Set-CoverScreen -State $hiddenState
  [void](Get-CoverAnswer)
  Check-Equal "S15 점을 못 보는 동안(상태 $hiddenState)은 안 잊음" (Get-RememberedText) "$(Get-CoverHandle 'plain30')"
}
$script:coverSurvivors = @{}
Check-Equal 'S16 참 · 거짓만 답하는 함수가 위 모든 화면에서 판정의 막음과 같음' ('물음 {0} · 참 {1} · 다름 {2}' -f $script:coveredAsked, $script:coveredTrue, $script:coveredWrong) '물음 31 · 참 15 · 다름 0'

# ── ③ 사실 모으기 ──
Set-CoverScreen
[void](Get-GameCoverFacts -Game $fakeGame)
Check-Equal '③ 네 점과 게임 프로세스 번호를 넘김' ([HoneyNogiCover]::LastProbe -replace '^창 -?\d+', '창 N') `
  "창 N · 프로세스 $PID · 점 0.50,0.50 / 0.78,0.12 / 0.50,0.85 / 0.25,0.50"
# 꺼진 게임: 창 핸들 · 번호가 던지지 않고 빈 값이 됩니다(5.1). 프로세스에 안 묶인 Process 개체가 같은 길을 탑니다
$goneGame = New-Object System.Diagnostics.Process
$goneError = ''
try { [void](Get-GameCoverFacts -Game $goneGame) } catch { $goneError = $_.Exception.Message }
Check-Equal '③ 꺼진 게임의 빈 핸들은 0 으로 바꿔 넘김 (안 던짐)' ("{0} | {1}" -f $goneError, ([HoneyNogiCover]::LastProbe -replace ' · 점.*$', '')) ' | 창 0 · 프로세스 0'
Set-CoverScreen -Points @('top14', 'top14', 'game', 'game')
$smallFacts = Get-GameCoverFacts -Game $fakeGame
Check-Equal '③ 넓이는 16x9 격자로 셈' ([HoneyNogiCover]::LastShare) '16x9'
Check-Equal '③ 덮은 창은 점마다 하나 (핸들 · 늘 위 · 프로세스 번호)' ((@($smallFacts.Others) | ForEach-Object { '{0}/{1}/{2}' -f $_.Handle, $_.Topmost, $_.ProcessId }) -join ' ') `
  ('{0}/True/77 {0}/True/77' -f (Get-CoverHandle 'top14'))
Set-CoverScreen -Points @('plain46', 'game', 'game', 'game')
Check-Equal '③ 넓이를 안 셌으면 빈 값' ($null -eq (Get-GameCoverFacts -Game $fakeGame).Share) 'True'
Set-CoverScreen -Front -Points @('plain46', 'game', 'plain5', 'game')
$coverAnswer = @(Get-GameCoverState -Game $fakeGame)
Check-Equal '③ 답은 하나이고 앞 창 · 덮은 창이 함께 옴' ('{0}개 · 앞 창 게임 {1} · 창 {2}' -f $coverAnswer.Count, $coverAnswer[0].GameIsForeground, ((@($coverAnswer[0].Windows) | ForEach-Object { $_.Handle }) -join ',')) `
  ('1개 · 앞 창 게임 True · 창 {0},{1}' -f (Get-CoverHandle 'plain46'), (Get-CoverHandle 'plain5'))
Set-CoverScreen
$clearAnswer = Get-GameCoverState -Game $fakeGame
Check-Equal '③ 안 가려졌으면 덮은 창 0개' (@($clearAnswer.Windows).Count) 0

# ── ④ 진짜 C# ── 시작 Add-Type 원문을 이름만 바꿔 컴파일합니다(위 가짜와 이름이 겹치지 않게). 창 없이 볼 수 있는 핸들 0 만 부릅니다
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
$startAddTypes = @($workerAst.EndBlock.Statements | Where-Object {
    ($_ -is [System.Management.Automation.Language.PipelineAst]) -and ($_.PipelineElements[0] -is [System.Management.Automation.Language.CommandAst]) -and
    ($_.PipelineElements[0].GetCommandName() -eq 'Add-Type') -and ($_.Extent.Text -match 'public static class HoneyNogiCover\b') })
Check-Equal '④ 시작 Add-Type 안에 HoneyNogiCover 가 한 번' ($startAddTypes.Count) 1
if ($startAddTypes.Count -eq 1) {
  $realSource = [string]($startAddTypes[0].PipelineElements[0].CommandElements | Where-Object { $_ -is [System.Management.Automation.Language.StringConstantExpressionAst] -and $_.Value -match 'HoneyNogiCover' }).Value
  Add-Type -TypeDefinition ($realSource -replace '\bHoneyNogi(Input|IconMatch|Cover)\b', 'RealHoneyNogi$1')
  $zeroAnswer = [RealHoneyNogiCover]::Probe([IntPtr]::Zero, [uint32]1, [double[]]@(0.5, 0.78, 0.5, 0.25), [double[]]@(0.5, 0.12, 0.85, 0.5))
  Check-Equal '④ 핸들 0 은 창 좌표를 못 읽음 - 앞 창도 게임 아님' ('{0}칸 · 상태 {1} · 앞 창 {2}' -f $zeroAnswer.Count, $zeroAnswer[0], $zeroAnswer[1]) '18칸 · 상태 2 · 앞 창 0'
  Check-Equal '④ 핸들 0 의 넓이는 0' ([RealHoneyNogiCover]::CoveredShare([IntPtr]::Zero, [long[]]@(1), 16, 9)) 0
  $coverClass = $realSource.Substring($realSource.IndexOf('public static class HoneyNogiCover'))
  Check-Equal '④ 게임으로 보는 창 = 맨 위 임자가 게임이거나 게임과 같은 프로세스' ([regex]::Matches($coverClass, 'GetAncestor\(window, 3\) == game \|\| \(gamePid != 0 && windowPid == gamePid\)').Count) 1
  Check-Equal '④ 늘 위 = 확장 속성(-20)의 0x8' ([regex]::Matches($coverClass, '\(GetWindowLong\(window, -20\) & 0x8\) != 0').Count) 1
}

if ($fails -eq 0) { '전부 통과' } else { "FAIL: $fails 건" }
exit $fails
