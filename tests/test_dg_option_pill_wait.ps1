# 옵션 화면의 난이도 글자를 30초까지 다시 읽는 고리 (2026-12-31 신설)
#
# 관측: 정기 점검 전 1시간 동안 화면을 가로지르는 안내 띠가 난이도 글자(일반 · 어려움 · 매우 어려움)를 덮습니다. 12-31 새벽에 19번을 재어 보니 한 번에 18초 이상 · 20초 미만입니다.
#   예전에는 3번(약 4초) 만에 포기해서 그 사이에 들어온 판이 멈췄습니다(3회). 이제 Wait-DgOptionDifficultyPoint 가 $dgOptPillWaitSeconds 초까지 다시 읽습니다.
#
# 고리 · 상수 · 글을 모두 워커 소스에서 뽑아 돌립니다. 기대값은 손으로 센 것입니다 - 달라졌으면 나온 값을 옮겨 적지 말고 다시 세어 주세요.
#   1 고리를 가상 시계로 (W1 ~ W26)   2 부르는 쪽의 글과 누르기 · 던전 본체가 부르는 두 곳   3 배율별 판독문   4 가려짐 · 최소화 · 손이 끼는 가짜 세계 (G0 ~ G5)   5 진단 그림   6 패널에 보이는 글
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -ceq "$Expected") { "OK   ${Name}: $Actual" }
  else { "FAIL ${Name}: 실제 [$Actual] 기대 [$Expected]"; $script:fails++ }
}

# ── 준비: 워커 소스를 한 번만 훑어 함수 원문을 모읍니다 ──
$parseErrors = $null
$workerTree = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$parseErrors)
if (@($parseErrors).Count -gt 0) { throw "소스 파서 오류: $($parseErrors[0].Message)" }
$workerFunctions = @{}   # 함수 이름 → 원문
foreach ($node in $workerTree.FindAll({ param($item) $item -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
  if (-not $workerFunctions.ContainsKey($node.Name)) { $workerFunctions[$node.Name] = [string]$node.Extent.Text }
}
$haveLoop = $workerFunctions.ContainsKey('Wait-DgOptionDifficultyPoint')
$haveShot = $workerFunctions.ContainsKey('Save-DgPillMissDiagnostics')
Check-Equal '준비: 다시 읽는 고리 · 그림 함수가 워커에 있음' "$haveLoop · $haveShot" 'True · True'
function Get-AssignmentNodes { param([string]$Name) return @($workerTree.FindAll({ param($item) $item -is [System.Management.Automation.Language.AssignmentStatementAst] -and $item.Left.Extent.Text -match "^\`$(script:)?$Name`$" }, $true)) }
$dgOptPillWaitSeconds = 0
$limitLines = @(Get-AssignmentNodes 'dgOptPillWaitSeconds')
if ($limitLines.Count -gt 0) { Invoke-Expression ([string]$limitLines[0].Extent.Text) }
# 띠가 한 번에 덮는 시간(20초 미만)보다 넉넉해야 합니다. 바꾸면 아래 표의 횟수 · 초도 다시 세어야 합니다. 심층 값을 뒤의 if 안에서 덮어쓰는 것이 이 파일의 관례라 워커 전체에서 셉니다
Check-Equal '상한: 다시 읽는 시간은 30초 (값을 적는 곳은 워커 전체에서 1곳)' "$dgOptPillWaitSeconds · $($limitLines.Count)" '30 · 1'
if ($dgOptPillWaitSeconds -le 0) { $dgOptPillWaitSeconds = 30 }   # 상수가 없던 때의 워커로 돌려도 나머지 행을 볼 수 있게

$tempRoot = Join-Path ([IO.Path]::GetTempPath()) ('hn_pillwait_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tempRoot | Out-Null
$panelLines = @{}            # 6절이 쓸 진짜 로그 글 (앞 절들이 돌면서 채움)
$script:bodyCompleted = $false   # 끝까지 돌았는가 - 새어 나온 break · continue · exit 는 오류 없이 시험을 끝내 버립니다
try {

# ── 1. 고리를 가상 시계로 ──────────────────────────────────────────────────
# 한 바퀴 = 판독 0.2초(따로 적은 것 빼고) + 쉼 1.2초. 탐침 · 그림 · 조작 확인 · 커서 대피는 0초, 양보는 부를 때마다 60초입니다
foreach ($name in 'Get-FreezeAdjustedDeadline', 'Get-YieldAdjustedDeadline', 'Get-CaptureFailTotalMs', 'Register-CaptureFailure', 'Register-CaptureSuccess') { Invoke-Expression $workerFunctions[$name] }
if ($haveLoop) { Invoke-Expression $workerFunctions['Wait-DgOptionDifficultyPoint'] }
Invoke-Expression (Get-SourceAssignmentText -Path $workerPath -Name '$rgDgOptDifficulty')
# '어려움' 이 홀로 읽혔을 때 견주는 자리: 앞이 던전, 뒤가 심층(if ($deepMode) 안에서 덮어씀)입니다. 옵션 화면 그림에서 잰 자리와 같아야 하고, 심층은 4절의 G5 가 돌려 봅니다
$hardPlaces = @(Get-AssignmentNodes 'dgOptHardX' | ForEach-Object { [string]$_.Right.Extent.Text })
Check-Equal "자리: '어려움' 의 표준 자리 - 던전 · 심층" ($hardPlaces -join ' · ') '724 · 660'
$dgOptHardX = [int]$hardPlaces[0]
$script:contentTag = '[던전]'
$script:wantedLabel = '어려움'
$loopGame = [System.Diagnostics.Process]::GetCurrentProcess()
$startTime = [datetime]'2026-01-01 00:00:00'
$script:events = New-Object System.Collections.Generic.List[string]
$script:logs = New-Object System.Collections.Generic.List[string]
function Add-Trouble { param([string]$Text) if ($script:troubles -notcontains $Text) { $script:troubles += $Text } }
function Assert-LoopGame { param($Game, [string]$Where) if (-not [object]::ReferenceEquals($Game, $loopGame)) { Add-Trouble "$Where 에 게임을 안 넘김" } }
function Get-Date { return $script:clock }
function Step-Clock {
  param([double]$Milliseconds)
  $script:clock = $script:clock.AddMilliseconds($Milliseconds)
  if (($script:clock - $startTime).TotalHours -gt 1) { throw '끝나지 않음(가상 시계 1시간)' }
}
function Start-Sleep { param([int]$Milliseconds, [int]$Seconds) if ($Seconds) { $Milliseconds = $Seconds * 1000 }; Step-Clock $Milliseconds; $script:events.Add("쉼 $Milliseconds") }
function Set-CaptureFailed { $script:captureFailSerial++; $script:captureLossSerial++; if (-not $script:screenCaptureFailing) { $script:screenCaptureFailing = $true; $script:captureFailingSince = $script:clock } }
function Set-CaptureRestored { if ($script:screenCaptureFailing) { $script:captureFailTotalMs += ($script:clock - $script:captureFailingSince).TotalMilliseconds; $script:screenCaptureFailing = $false; $script:captureFailingSince = $null } }
function Step-ReadWait {
  # 읽는 함수 안의 기다림(가려짐 · 최소화 · 창 맞춤): 기다린 시간은 총 장부에 들고 판독 번호만 오릅니다(끊김 번호는 그대로). 걷힌 뒤 쉬는 0.4초는 장부에 안 듭니다
  param([int]$Seconds)
  $script:events.Add('기다림')
  Step-Clock ($Seconds * 1000)
  $script:userYieldTotalMs += $Seconds * 1000
  $script:captureFailSerial++
  $script:clickHoldAfterWait = $true
  Step-Clock 400
}
function Write-RunLog {
  param([string]$Message)
  $script:logs.Add($Message)
  $script:events.Add($(switch -Regex ($Message) { '다시 읽습니다$' { '시작 줄'; break } '미탐 \d+회째' { '미탐 줄'; break } '글자를 찾았습니다' { '회복 줄'; break } default { '다른 줄' } }))
}
# 고리가 부르면 안 되는 것: 누르기 · 키 · 올리기 · 가려짐 확인. 기다리고 올리는 일은 화면을 읽는 함수가 합니다 - 고리에 또 넣으면 사용자가 쓰는 창 위로 게임이 올라옵니다
$forbiddenNames = 'Click-ScreenPoint', 'Click-GamePoint', 'Press-KeyOnce', 'Press-KeyVerified', 'Focus-Game', 'Invoke-AutoRefocus', 'Test-GameCovered', 'Get-GameCoverState', 'Wait-GameUsable', 'Wait-GameUncoveredForRead'
Check-Equal '준비: 고리가 부르면 안 되는 이름 가운데 워커에 없는 것 (있으면 헛 지킴)' (@($forbiddenNames | Where-Object { -not $workerFunctions.ContainsKey($_) }) -join ' ') ''
foreach ($forbidden in $forbiddenNames) {
  Set-Item -Path "function:script:$forbidden" -Value ([scriptblock]::Create("Add-Trouble '부르면 안 되는 $forbidden'; return `$false"))
}
# 그림 · 탐침 대역은 일부러 값을 뱉습니다 - 고리의 [void] 가 빠지면 돌려준 값이 둘 이상이 되어 드러납니다
function Save-DgPillMissDiagnostics { param($Game, [string]$Context) Assert-LoopGame $Game '그림'; $script:shots++; $script:contexts += $Context; $script:events.Add('그림'); return '뱉은 값' }
function Test-CaptureRecovered {
  param($Game)
  Assert-LoopGame $Game '탐침'
  $script:probes++
  $isRestored = $(if ($script:probeQueue.Count) { $script:probeQueue.Dequeue() } else { $script:probeDefault })
  if ($isRestored -and $script:probeWaitBefore) { Step-ReadWait $script:probeWaitBefore; $script:probeWaitBefore = 0 }   # 최소화: 되살아나기를 기다린 뒤에야 찍음 (실패 구간에도 드는 기다림)
  $script:events.Add($(if ($isRestored) { '탐침 성공' } else { '탐침 실패' }))
  if ($isRestored) { Set-CaptureRestored } else { Set-CaptureFailed }
  if ($isRestored -and $script:probeWait) { Step-ReadWait $script:probeWait; $script:probeWait = 0 }   # 되살린 화면이 가려져 있던 때
  return $isRestored
}
function Test-SafeStopDuringCaptureFail { $script:safeChecks++; $script:events.Add('안전'); if ($script:safeExitAt -and $script:safeChecks -ge $script:safeExitAt) { throw '종료' } }
function Test-UserRecentlyActive { $script:activeChecks++; if ($script:activeQueue.Count) { return [bool]$script:activeQueue.Dequeue() }; return $false }
function Wait-UserYieldEnd { param($Game, [string]$Context) Assert-LoopGame $Game '양보'; $script:yields++; $script:contexts += $Context; $script:events.Add('양보'); Step-Clock 60000; $script:userYieldTotalMs += 60000; $script:userTouchTotalMs += 60000 }
function Move-CursorOutsideGame { param($Game) Assert-LoopGame $Game '대피'; $script:parks++; $script:events.Add('대피') }
function Find-DgDifficultyPoint {
  # 판독 종류: 찾음 / 못 찾음 / 통째 실패(처음부터 끝까지 화면이 안 찍힘) / 앞 실패+찾음 · 앞 실패+못 찾음(앞 절반만 안 찍히고 같은 판독 안에서 복구) /
  #            뒤 실패(뒤 절반부터 안 찍힘) / 예외 / 기다림 N초+찾음 · 기다림 N초+못 찾음(한가운데에서 N초). 'N초 종류' 로 걸린 시간을 바꿉니다(기본 0.2초)
  param($Game, [int[]]$Region, [string]$Label, [int]$HardX = -1)
  Assert-LoopGame $Game '판독'
  $script:reads++
  if ("$($Region -join ',')/$HardX/$Label" -cne "$($rgDgOptDifficulty -join ',')/$dgOptHardX/$($script:wantedLabel)") { Add-Trouble "판독 인자 $($Region -join ',')/$HardX/$Label" }
  $kind = $(if ($script:readQueue.Count) { $script:readQueue.Dequeue() } else { $script:readDefault })
  $duration = 200; if ($kind -match '^(\d+)초 (.+)$') { $duration = [int]$Matches[1] * 1000; $kind = $Matches[2] }
  $waitSeconds = 0; if ($kind -match '^기다림 (\d+)초\+(.+)$') { $waitSeconds = [int]$Matches[1]; $kind = $Matches[2] }
  $script:events.Add('판독')
  $script:lastPillWords = "s4 '$kind'"
  $foundPoint = [System.Drawing.Point]::new(700 + $script:reads, 120)   # 몇 번째 판독의 점인지 알 수 있게 부를 때마다 다른 자리
  if ($kind -in '통째 실패', '앞 실패+찾음', '앞 실패+못 찾음') { Set-CaptureFailed }
  Step-Clock ($duration / 2)
  if ($kind -like '앞 실패*') { Set-CaptureRestored }
  if ($waitSeconds) { Step-ReadWait $waitSeconds }
  if ($kind -eq '뒤 실패') { Set-CaptureFailed }
  Step-Clock ($duration / 2)
  if ($kind -eq '예외') { throw '예외' }
  if ($kind -in '찾음', '앞 실패+찾음') { return $foundPoint }
  return $null
}
function Reset-Loop {
  param([string[]]$Reads = @(), [string]$ReadDefault = '못 찾음', [bool[]]$Probes = @(), [bool]$ProbeDefault = $true, [bool[]]$Active = @(), [int]$SafeExitAt = 0, [int]$ProbeWait = 0, [int]$ProbeWaitBefore = 0)
  $script:clock = $startTime
  $script:events.Clear(); $script:logs.Clear()
  $script:readQueue = New-Object System.Collections.Queue; foreach ($item in $Reads) { $script:readQueue.Enqueue($item) }
  $script:probeQueue = New-Object System.Collections.Queue; foreach ($item in $Probes) { $script:probeQueue.Enqueue($item) }
  $script:activeQueue = New-Object System.Collections.Queue; foreach ($item in $Active) { $script:activeQueue.Enqueue($item) }
  $script:readDefault = $ReadDefault; $script:probeDefault = $ProbeDefault; $script:safeExitAt = $SafeExitAt; $script:probeWait = $ProbeWait; $script:probeWaitBefore = $ProbeWaitBefore
  $script:reads = 0; $script:probes = 0; $script:safeChecks = 0; $script:yields = 0; $script:parks = 0; $script:shots = 0; $script:activeChecks = 0
  $script:troubles = @(); $script:contexts = @(); $script:clickHoldAfterWait = $false; $script:lastPillWords = '옛 판독문'
  # 앞서 쌓인 양보 · 실패 시간이 있어도 영향이 없어야 하므로 0 이 아닌 값에서 시작합니다
  $script:userYieldTotalMs = 7000.0; $script:userTouchTotalMs = 2000.0; $script:captureFailTotalMs = 9000.0; $script:captureFailSerial = 3; $script:captureLossSerial = 1
  $script:screenCaptureFailing = $false; $script:captureFailingSince = $null
}
function Get-LogCount { param([string]$Pattern) return @($script:logs | Where-Object { $_ -match $Pattern }).Count }
function Invoke-LoopRow {
  # 고리를 한 번 돌려 표의 한 줄로: 결과 | 판독 | 시작 줄 · 그림 | 미탐 줄 | 회복 줄 | 안전 · 탐침 | 양보 · 대피 | 끝(초)
  # -EnterFailing 화면이 안 찍히는 중에 들어옴 / -PastLimit 마감을 넘기려고 만든 행 (정말 넘겼는지 함께 봄)
  param([hashtable]$World = @{}, [switch]$EnterFailing, [switch]$PastLimit)
  Reset-Loop @World
  if ($EnterFailing) { Set-CaptureFailed }
  try {
    $returned = @(Wait-DgOptionDifficultyPoint -Game $loopGame -Label '어려움')
    $result = $(if ($returned.Count -ne 1) { "값 $($returned.Count)개" } elseif ($null -eq $returned[0]) { '없음' } elseif ($returned[0] -is [System.Drawing.Point]) { "$($returned[0].X - 700)번째 점" } else { "모르는 값 $($returned[0])" })
  } catch { $result = "$($_.Exception.Message)가 그대로 나감" }
  $missLines = Get-LogCount '미탐 \d+회째'
  if ($script:activeChecks -ne $missLines) { Add-Trouble "조작 확인 $($script:activeChecks)번(미탐 줄 수와 다름)" }   # 첫 판독에 찾는 보통 판은 조작 확인을 거치지 않음
  $seconds = ($script:clock - $startTime).TotalSeconds
  if ($PastLimit -and ($seconds - ($script:userYieldTotalMs - 7000.0 + (Get-CaptureFailTotalMs) - 9000.0) / 1000) -lt $dgOptPillWaitSeconds) { Add-Trouble '마감을 안 넘김' }
  if ($script:troubles.Count) { $result += " ($($script:troubles -join ', '))" }
  return (@($result, $script:reads, "$(Get-LogCount '다시 읽습니다$') · $($script:shots)", $missLines, (Get-LogCount '글자를 찾았습니다'), "$($script:safeChecks) · $($script:probes)",
      "$($script:yields) · $($script:parks)", $seconds.ToString('0.0', [Globalization.CultureInfo]::InvariantCulture)) -join ' | ')
}

# 위의 '안 찍힘 · 되살아남' 흉내가 워커의 등록 함수와 같은 것을 바꾸는지 (덜 바꾸면 그 표시를 보는 잘못이 표에서 안 보임)
function Get-CaptureFailInfo { param([string]$GameWindowIssue) return @{ Cause = 'copyFailed'; Message = '모의 실패' } }
function Get-CaptureRecoveryMessage { param([string]$FailCause) return '모의 복구' }
function Get-SessionStationName { return '' }
$markTexts = foreach ($pair in @(@('Set-CaptureFailed', 'Set-CaptureRestored'), @('Register-CaptureFailure', 'Register-CaptureSuccess'))) {
  Reset-Loop
  $marks = foreach ($call in $pair[0], $pair[0], $pair[1], $pair[1], $pair[0]) {
    & $call
    '{0}/{1}/{2}/{3}/{4}' -f $script:captureFailSerial, $script:captureLossSerial, $script:screenCaptureFailing, $(if ($script:captureFailingSince) { ($script:captureFailingSince - $startTime).TotalSeconds } else { '-' }), $script:captureFailTotalMs
    Step-Clock 5000
  }
  $marks -join ' '
}
Check-Equal '흉내: 안 찍힘 · 되살아남이 바꾸는 값이 워커의 등록 함수와 같음' $markTexts[0] $markTexts[1]
Check-Equal '흉내: 그 값 (판독 번호/끊김 번호/표시/시작 초/누적)' $markTexts[1] '4/2/True/0/9000 5/3/True/0/9000 5/3/False/-/19000 5/3/False/-/19000 6/4/True/20/19000'

# 마감 직전까지 못 찾는 횟수: 한 바퀴 1.4초일 때 상한 바로 앞에서 마지막 판독이 시작되는 수 (30초면 21 - 스물두 번째 판독이 29.4초에 시작)
$missesBeforeLimit = [int][Math]::Ceiling($dgOptPillWaitSeconds * 1000 / 1400) - 1
$missRun = @('못 찾음') * $missesBeforeLimit
$loopRows = @(
  @{ Name = 'W1 첫 판독에 찾음'; World = @{ Reads = @('찾음') }
    Want = '1번째 점 | 1 | 0 · 0 | 0 | 0 | 0 · 0 | 0 · 0 | 0.2' }
  @{ Name = 'W2 못 찾음 → 찾음'; World = @{ Reads = @('못 찾음', '찾음') }
    Want = '2번째 점 | 2 | 1 · 1 | 1 | 1 | 0 · 0 | 0 · 0 | 1.6'; Order = '판독 → 그림 → 시작 줄 → 미탐 줄 → 쉼 1200 → 판독 → 회복 줄'; Recover = '미탐 1회 뒤, 2초' }
  @{ Name = 'W3 끝까지 못 찾음'
    Want = '없음 | 22 | 1 · 1 | 22 | 0 | 0 · 0 | 0 · 0 | 30.8' }
  @{ Name = 'W4 마감 직전에 시작한 2초 판독이 찾음 → 버리지 않음'; World = @{ Reads = ($missRun + '2초 찾음') }; PastLimit = $true
    Want = '22번째 점 | 22 | 1 · 1 | 21 | 1 | 0 · 0 | 0 · 0 | 31.4'; Recover = '미탐 21회 뒤, 31초' }
  @{ Name = 'W5 안 찍히는 중에 들어옴 → 탐침 실패 2 · 성공 1 → 찾음'; World = @{ Reads = @('찾음'); Probes = @($false, $false, $true) }; EnterFailing = $true
    Want = '1번째 점 | 1 | 0 · 0 | 0 | 0 | 3 · 3 | 0 · 0 | 1.8'; Order = '안전 → 쉼 400 → 탐침 실패 → 안전 → 쉼 400 → 탐침 실패 → 안전 → 쉼 400 → 탐침 성공 → 쉼 400 → 판독' }
  @{ Name = 'W6 첫 판독이 통째로 안 찍힘 → 탐침 성공 → 찾음'; World = @{ Reads = @('통째 실패', '찾음') }
    Want = '2번째 점 | 2 | 0 · 0 | 0 | 0 | 1 · 1 | 0 · 0 | 1.6'; Order = '판독 → 쉼 400 → 안전 → 쉼 400 → 탐침 성공 → 쉼 400 → 판독' }
  @{ Name = 'W7 앞 배율이 안 찍히고 뒤 배율에서 찾음 → 버리고 다음 판독이 찾음'; World = @{ Reads = @('앞 실패+찾음', '찾음') }
    Want = '2번째 점 | 2 | 0 · 0 | 0 | 0 | 0 · 0 | 0 · 0 | 0.8' }
  @{ Name = 'W8 앞 배율이 안 찍히고 나머지는 못 찾음 → 세지 않고 다음 판독이 찾음'; World = @{ Reads = @('앞 실패+못 찾음', '찾음') }
    Want = '2번째 점 | 2 | 0 · 0 | 0 | 0 | 0 · 0 | 0 · 0 | 0.8' }
  @{ Name = 'W9 앞 배율이 안 찍히는 판독만 이어짐 → 끝남'; World = @{ ReadDefault = '앞 실패+못 찾음' }
    Want = '없음 | 60 | 0 · 0 | 0 | 0 | 0 · 0 | 0 · 0 | 36.0' }
  @{ Name = 'W10 통째로 안 찍힘 ↔ 탐침 성공이 번갈아 이어짐 → 끝남'; World = @{ ReadDefault = '통째 실패' }
    Want = '없음 | 75 | 0 · 0 | 0 | 0 | 75 · 75 | 0 · 0 | 105.0' }
  @{ Name = 'W11 5번 못 찾음 → 60초쯤 안 찍힘 → 끝까지 못 찾음: 안 찍힌 시간만큼 마감이 늦음'; World = @{ Reads = (@('못 찾음') * 5 + '통째 실패'); Probes = (@($false) * 149 + $true) }
    Want = '없음 | 23 | 1 · 1 | 22 | 0 | 150 · 150 | 0 · 0 | 91.8' }
  @{ Name = 'W12 못 찾음 + 조작 60초 → 커서를 치우고 새로 읽어 찾음'; World = @{ Reads = @('못 찾음', '찾음'); Active = @($true) }
    Want = '2번째 점 | 2 | 1 · 1 | 1 | 1 | 0 · 0 | 1 · 1 | 60.4'; Order = '판독 → 그림 → 시작 줄 → 미탐 줄 → 양보 → 대피 → 판독 → 회복 줄'; Recover = '미탐 1회 뒤, 60초' }
  @{ Name = 'W13 못 찾음 + 조작 60초 → 끝까지 못 찾음: 양보한 시간만큼 마감이 늦음'; World = @{ Active = @($true) }
    Want = '없음 | 23 | 1 · 1 | 23 | 0 | 0 · 0 | 1 · 1 | 91.0' }
  @{ Name = 'W14 조작 중이지만 첫 판독이 찾음 → 기다리지 않음'; World = @{ Reads = @('찾음'); Active = @($true) }
    Want = '1번째 점 | 1 | 0 · 0 | 0 | 0 | 0 · 0 | 0 · 0 | 0.2' }
  @{ Name = 'W15 계속 안 찍힘 → 안전 확인이 끝냄'; World = @{ Reads = @('통째 실패'); ProbeDefault = $false; SafeExitAt = 5 }
    Want = '종료가 그대로 나감 | 1 | 0 · 0 | 0 | 0 | 5 · 4 | 0 · 0 | 2.2' }
  @{ Name = 'W16 못 찾음 → 판독이 던짐'; World = @{ Reads = @('못 찾음', '예외') }
    Want = '예외가 그대로 나감 | 2 | 1 · 1 | 1 | 0 | 0 · 0 | 0 · 0 | 1.6' }
  @{ Name = 'W17 마감 직전에 시작한 3초 판독의 뒤 절반이 안 찍힘 → 되살린 뒤에야 끝남'; World = @{ Reads = ($missRun + '3초 뒤 실패'); Probes = @($false, $true) }; PastLimit = $true
    Want = '없음 | 22 | 1 · 1 | 21 | 0 | 2 · 2 | 0 · 0 | 33.6' }
  @{ Name = 'W18 마감 직전에 시작한 2초 판독도 못 찾음 + 조작 60초 → 기다린 뒤 끝남'; World = @{ Reads = ($missRun + '2초 못 찾음'); Active = (@($false) * $missesBeforeLimit + $true) }; PastLimit = $true
    Want = '없음 | 22 | 1 · 1 | 22 | 0 | 0 · 0 | 1 · 1 | 91.4' }
  # W19: 판독 0.2 + 60 + 0.4 → 버리고 쉼 0.4 → 61.0 → 판독 0.2
  @{ Name = 'W19 읽다가 60초 기다린 뒤 찾음 → 버리고 다음 판독이 찾음'; World = @{ Reads = @('기다림 60초+찾음', '찾음') }
    Want = '2번째 점 | 2 | 0 · 0 | 0 | 0 | 0 · 0 | 0 · 0 | 61.2'; Order = '판독 → 기다림 → 쉼 400 → 판독' }
  # W20: 다섯 바퀴 7.0 → 판독 60.6 · 쉼 0.4 → 68.0, 마감 90 → 16바퀴
  @{ Name = 'W20 5번 못 찾음 → 읽다가 60초 기다림 → 끝까지 못 찾음'; World = @{ Reads = (@('못 찾음') * 5 + '기다림 60초+못 찾음') }
    Want = '없음 | 22 | 1 · 1 | 21 | 0 | 0 · 0 | 0 · 0 | 90.4' }
  # W21: 한 바퀴 6.0초 가운데 마감 쪽으로 흐르는 것은 1.0초 → 30바퀴째에 30 + 5×30 을 만남
  @{ Name = 'W21 판독마다 5초씩 기다림이 되풀이됨 → 끝남'; World = @{ ReadDefault = '기다림 5초+못 찾음' }
    Want = '없음 | 30 | 0 · 0 | 0 | 0 | 0 · 0 | 0 · 0 | 180.0' }
  # W22: 쉼 0.4 → 탐침(되살림 + 60 + 0.4) → 60.8 → 쉼 0.4 → 판독 0.2
  @{ Name = 'W22 안 찍히는 중에 들어옴 → 탐침이 되살린 뒤 그 안에서 60초 기다림 → 찾음'; World = @{ Reads = @('찾음'); Probes = @($true); ProbeWait = 60 }; EnterFailing = $true
    Want = '1번째 점 | 1 | 0 · 0 | 0 | 0 | 1 · 1 | 0 · 0 | 61.4'; Order = '안전 → 쉼 400 → 탐침 성공 → 기다림 → 쉼 400 → 판독' }
  # W23: 61.2 까지 W22 와 같음 → 첫 판독 1초 · 쉼 1.2 → 63.4 → 19바퀴 90.0. 마감이 30 + 60 + 0.4 = 90.4 라 한 번 더 읽음 (안 찍힌 0.4초를 빠뜨리면 20번 · 90.0 에 끝남)
  @{ Name = 'W23 W22 와 같은데 끝까지 못 찾음: 안 찍힌 0.4초와 탐침 안에서 기다린 60초가 한 번씩만 빠짐'; World = @{ Reads = @('1초 못 찾음'); Probes = @($true); ProbeWait = 60 }; EnterFailing = $true
    Want = '없음 | 21 | 1 · 1 | 21 | 0 | 1 · 1 | 0 · 0 | 91.4' }
  # W24: 기다린 50초가 총 장부와 실패 누적(50.8초)에 함께 들어 마감이 130.8 이 됨 - 공용 장부의 알려진 겹침이고 이 고리의 셈이 아닙니다(이슈 보관함). 거기가 고쳐지면 22 · 82.0 이 됩니다
  @{ Name = 'W24 안 찍히는 중에 최소화가 풀리기를 50초 기다림 → 끝까지 못 찾음: 겹친 시간이 두 번 빠짐(알고 둠)'; World = @{ Probes = @($true); ProbeWaitBefore = 50 }; EnterFailing = $true
    Want = '없음 | 57 | 1 · 1 | 57 | 0 | 1 · 1 | 0 · 0 | 131.0' }
  # W25: 21바퀴 29.4 → 판독 0.2 + 5 + 0.4 → 35.0 = 마감 → 버리고 쉼 0.4
  @{ Name = 'W25 마감 직전에 시작한 판독이 5초 기다린 뒤 찾음 → 옛 화면이라 버리고 끝남'; World = @{ Reads = ($missRun + '기다림 5초+찾음') }; PastLimit = $true
    Want = '없음 | 22 | 1 · 1 | 21 | 0 | 0 · 0 | 0 · 0 | 35.4' }
  # W26: 판독 0.2 + 400 + 0.4 → 버리고 쉼 0.4 → 401.0 → 판독 0.2
  @{ Name = 'W26 읽다가 400초 기다린 뒤 찾음 → 기다림에는 상한이 없음: 버리고 다음 판독이 찾음'; World = @{ Reads = @('기다림 400초+찾음', '찾음') }
    Want = '2번째 점 | 2 | 0 · 0 | 0 | 0 | 0 · 0 | 0 · 0 | 401.2' }
)
if (-not $haveLoop) { Check-Equal '1절: 고리 함수가 없어 W1 ~ W26 을 못 돌림' '없음' '있음' }
else {
  foreach ($row in $loopRows) {
    $world = $(if ($row.World) { $row.World } else { @{} })
    Check-Equal $row.Name (Invoke-LoopRow -World $world -EnterFailing:([bool]$row.EnterFailing) -PastLimit:([bool]$row.PastLimit)) $row.Want
    if ($row.Order) { Check-Equal "$($row.Name.Split(' ')[0]) 차례" ($script:events -join ' → ') $row.Order }
    if ($row.Recover) { Check-Equal "$($row.Name.Split(' ')[0]) 회복 줄" (@($script:logs | Where-Object { $_ -match '글자를 찾았습니다' }) -join ' ¶ ') "[진단] 난이도 '어려움' 글자를 찾았습니다 - $($row.Recover) (판독: s4 '찾음')" }
    if ($row.Name -like 'W2 *') {
      Check-Equal 'W2 시작 줄 ¶ 미탐 줄' (@($script:logs | Select-Object -First 2) -join ' ¶ ') "[던전] 옵션 화면에서 난이도 '어려움' 글자를 찾지 못했습니다 - 최대 30초 동안 다시 읽습니다 ¶ [진단] 난이도 '어려움' 글자 미탐 1회째 (판독: s4 '못 찾음')"
      $panelLines['시작 줄'] = $script:logs[0]; $panelLines['미탐 줄'] = $script:logs[1]; $panelLines['회복 줄'] = $script:logs[2]
    }
    if ($row.Name -like 'W12 *') { Check-Equal 'W12 그림 · 양보에 붙인 말' ($script:contexts -join ' ¶ ') "옵션 화면 난이도 '어려움' 글자 미탐 ¶ 난이도 '어려움' 찾기" }
  }
}

# ── 2. 부르는 쪽 ─────────────────────────────────────────────────────────
# 함수 전체를 돌립니다. 자리를 찾는 고리도 진짜이고(1절의 가상 시계), 고른 표시는 그 자리를 눌러야 켜집니다(-SelectedAt N = 안 눌러도 N번째 확인부터 켜져 있음)
foreach ($name in 'Set-DgOptionDifficulty', 'Confirm-DifficultySelected', 'Confirm-TabSelected') { Invoke-Expression $workerFunctions[$name] }
function Focus-Game { param($Game, [switch]$Force) $script:raises++; if ($Force) { Add-Trouble '게임을 억지로 올림' } }   # -Force 는 [시작]으로 띄운 첫 판과 Wait-GameUsable 안에서만 씁니다 (사용자 결정 2026-12-23)
function Read-DgTitleText { param($Game) return '페카고분 1층 1구역' }
function Click-ScreenPoint { param($X, $Y) $script:clicks += "$X,$Y"; $script:lastClickPerformed = $true; $script:lastClickSkipReason = '' }
function Click-GamePoint { param($Game, $ReferenceX, $ReferenceY) Click-ScreenPoint $ReferenceX $ReferenceY }
function Test-DifficultySelectedAt {
  param($Game, $ScreenPoint)
  $script:lastPillProbe = '표본 글'; $script:selectChecks++
  if ($script:selectedAt -gt 0 -and $script:selectChecks -ge $script:selectedAt) { return $true }
  return ($script:selectable -and ($script:clicks -contains "$($ScreenPoint.X),$($ScreenPoint.Y)"))
}
function Test-TabSelectedAt { param($Game, $Point, $Label) return $false }
function Reset-Caller {
  param([string[]]$Reads = @(), [bool]$Selectable = $true, [int]$SelectedAt = 0)
  Reset-Loop -Reads $Reads
  $script:clicks = @(); $script:raises = 0; $script:selectChecks = 0; $script:selectable = $Selectable; $script:selectedAt = $SelectedAt; $script:lastClickPerformed = $true; $script:lastClickSkipReason = ''
}
function Get-CallerText { return ('누름 [{0}] · {1}{2}' -f ($script:clicks -join ' '), (@($script:logs | Where-Object { $_ -like '`[경고`]*' }) -join ' ¶ '), $(if ($script:troubles.Count) { " · 말썽 [$($script:troubles -join ', ')]" })) }
function Invoke-CallerRow {
  # 결과 · 누른 자리 · [경고] 줄 (여러 줄이면 이어 적음) · 말썽(있을 때만)
  param([scriptblock]$Call, [string[]]$Reads = @(), [bool]$Selectable = $true, [int]$SelectedAt = 0, [switch]$EnterFailing)
  Reset-Caller -Reads $Reads -Selectable $Selectable -SelectedAt $SelectedAt
  if ($EnterFailing) { Set-CaptureFailed }
  try { $output = @(& $Call) } catch { return "던짐 '$($_.Exception.Message)' · $(Get-CallerText)" }
  # 실제로 부르는 곳은 if 로만 봅니다 - 글자 'False' 나 값 둘은 참이 되어 실패한 판이 그대로 입장하므로, 참 · 거짓 하나인지까지 봅니다
  $answer = $(if ($output.Count -eq 1 -and $output[0] -is [bool]) { "$($output[0])" } else { "참 · 거짓 하나가 아님 [$($output -join ',')]" })
  return "$answer · $(Get-CallerText)"
}
$callPlain = { Set-DgOptionDifficulty -Game $loopGame -Label '어려움' }
$callStrict = { Set-DgOptionDifficulty -Game $loopGame -Label '어려움' -Strict }
$notFoundText = "[경고] 옵션 화면에서 난이도 '어려움' 글자를 30초 동안 찾지 못했습니다"
$notSelectedText = "[경고] 난이도 '어려움' 선택 강조를 확인하지 못했습니다"
Check-Equal '부르는 쪽: 끝까지 못 찾음(일반 방식) → 안 누르고 실패' (Invoke-CallerRow $callPlain) "False · 누름 [] · $notFoundText - 입장하지 않고 정지합니다"
$panelLines['못 찾음 - 일반 방식'] = $script:logs[$script:logs.Count - 1]
Check-Equal '부르는 쪽: 끝까지 못 찾음(커스텀) → 안 누르고 실패' (Invoke-CallerRow $callStrict) "False · 누름 [] · $notFoundText (호출부가 오류 처리)"
$panelLines['못 찾음 - 커스텀'] = $script:logs[$script:logs.Count - 1]
# 띠가 19초 동안 덮음: 1.4초마다 읽어 14번 못 찾고, 19.6초에 시작한 열다섯 번째가 찾음 → 그 자리를 한 번 누름
Check-Equal '부르는 쪽: 띠가 19초 덮고 지나감 → 새로 읽은 자리를 눌러 고름' (Invoke-CallerRow $callPlain -Reads (@('못 찾음') * 14 + '찾음')) 'True · 누름 [715,120] · '
Check-Equal '부르는 쪽: 띠가 19초 덮고 지나감(커스텀)도 같음' (Invoke-CallerRow $callStrict -Reads (@('못 찾음') * 14 + '찾음')) 'True · 누름 [715,120] · '
# 이미 골라져 있는 화면 - 보통 판은 모두 이 길입니다(저장 로그 633판). 고른 표시가 몇 초 늦게 그려지기도 해 1초 간격으로 다섯 번까지 봅니다: 판독 0.2 + 쉼 1초 두 번 = 2.2
Check-Equal '부르는 쪽: 처음부터 골라져 있음 → 올리지도 누르지도 않고 바로 끝남' "$(Invoke-CallerRow $callPlain -Reads @('찾음') -SelectedAt 1)올림 $($script:raises) · $(($script:clock - $startTime).TotalSeconds)초" 'True · 누름 [] · 올림 0 · 0.2초'
Check-Equal '부르는 쪽: 고른 표시가 세 번째 확인에야 그려짐 → 기다렸다가 안 누르고 끝남' "$(Invoke-CallerRow $callPlain -Reads @('찾음') -SelectedAt 3)올림 $($script:raises) · $(($script:clock - $startTime).TotalSeconds)초" 'True · 누름 [] · 올림 0 · 2.2초'
Check-Equal '부르는 쪽: 화면이 안 찍히는 중에 들어옴 → 실패로 정하지 않고 되살아난 뒤 찾아 고름' (Invoke-CallerRow $callPlain -Reads @('찾음') -EnterFailing) 'True · 누름 [701,120] · '
# 난이도 이름은 판독에도 글에도 그대로 넘어감 (위 행들은 모두 '어려움' 이라 이름을 못 박아도 안 보임)
$script:wantedLabel = '매우 어려움'
Check-Equal "부르는 쪽: '매우 어려움' 도 그 이름으로 찾음" (Invoke-CallerRow { Set-DgOptionDifficulty -Game $loopGame -Label '매우 어려움' -Strict } -Reads @('못 찾음', '찾음')) 'True · 누름 [702,120] · '
Check-Equal "부르는 쪽: '매우 어려움' - 시작 · 미탐 · 회복 줄과 그림에 붙인 말" "$(Get-LogCount "난이도 '매우 어려움' 글자") · $($script:contexts -join ',') · $($script:troubles -join ',')" "3 · 옵션 화면 난이도 '매우 어려움' 글자 미탐 · "
$script:wantedLabel = '어려움'
$sourceLimit = $dgOptPillWaitSeconds
$dgOptPillWaitSeconds = 7
Check-Equal '부르는 쪽: 글의 초는 상한을 따라감 (7초로 바꿔 봄)' (Invoke-CallerRow $callPlain) "False · 누름 [] · $($notFoundText.Replace('30초', '7초')) - 입장하지 않고 정지합니다"
Check-Equal '부르는 쪽: 글의 초는 상한을 따라감 - 시작 줄 · 커스텀 글' "$(Get-LogCount '최대 7초 동안 다시 읽습니다$') · $(Invoke-CallerRow $callStrict)" "1 · False · 누름 [] · $($notFoundText.Replace('30초', '7초')) (호출부가 오류 처리)"
$dgOptPillWaitSeconds = $sourceLimit
# 찾았지만 고른 표시를 확인하지 못함: 한 번 누르고, 마지막에 같은 자리를 한 번 더 누른 뒤 실패
Check-Equal '부르는 쪽: 고른 것을 확인 못 함(일반 방식) - 멈추는 판에 맞는 글' (Invoke-CallerRow $callPlain -Reads @('찾음') -Selectable $false) "False · 누름 [701,120 701,120] · $notSelectedText - 입장하지 않고 정지합니다 (표본: 표본 글)"
$panelLines['확인 못 함 - 옵션 화면'] = $script:logs[$script:logs.Count - 1]
Check-Equal '부르는 쪽: 고른 것을 확인 못 함(커스텀) - 글 그대로' (Invoke-CallerRow $callStrict -Reads @('찾음') -Selectable $false) "False · 누름 [701,120 701,120] · $notSelectedText (호출부가 오류 처리, 표본: 표본 글)"
# 옆 함수(선택 화면 · 사냥터 · 어비스): 사냥터는 멈추기 전에 한 번 더 눌러 보므로 뒷말을 붙이지 않음
$confirmPoint = [System.Drawing.Point]::new(80, 195)
Check-Equal '옆 함수: 고른 것을 확인 못 함(일반 방식) - 진행한다고 적지 않음' (Invoke-CallerRow { Confirm-DifficultySelected -Game $loopGame -ClickPoint $confirmPoint -Label '어려움' } -Selectable $false) "False · 누름 [80,195 80,195] · $notSelectedText (표본: 표본 글)"
$panelLines['확인 못 함 - 옆 함수'] = $script:logs[$script:logs.Count - 1]
Check-Equal '옆 함수: 고른 것을 확인 못 함(커스텀) - 글 그대로' (Invoke-CallerRow { Confirm-DifficultySelected -Game $loopGame -ClickPoint $confirmPoint -Label '어려움' -Strict } -Selectable $false) "False · 누름 [80,195 80,195] · $notSelectedText (호출부가 오류 처리, 표본: 표본 글)"
# 어비스의 입장 방식 탭도 확인하지 못하면 부르는 네 곳이 모두 멈춥니다
Check-Equal '옆 함수(탭): 고른 것을 확인 못 함 - 진행한다고 적지 않음' (Invoke-CallerRow { Confirm-TabSelected -Game $loopGame -Point @(1060, 640) -Label '함께하기' }) 'False · 누름 [1060,640] · [경고] 함께하기 탭 선택 상태를 확인하지 못했습니다'
$callerCode = Remove-SourceComments -Text $workerFunctions['Set-DgOptionDifficulty']
Check-Equal '배선: 고리를 부르는 곳은 워커 전체에서 하나이고 난이도 고르기 안 · 옛 세 번 고리는 없음' ('{0} · {1} · {2}' -f [regex]::Matches($workerTree.Extent.Text, 'Wait-DgOptionDifficultyPoint -Game').Count,
  [regex]::Matches($callerCode, '\$point = Wait-DgOptionDifficultyPoint -Game \$Game -Label \$Label').Count, [regex]::Matches($callerCode, '\$findTry').Count) '1 · 1 · 0'
Check-Equal "배선: 멈추는 세 함수에 '진행합니다' 라는 글 없음" (@('Set-DgOptionDifficulty', 'Confirm-DifficultySelected', 'Confirm-TabSelected' | ForEach-Object { [regex]::Matches($workerFunctions[$_], '로 진행합니다').Count }) -join ' · ') '0 · 0 · 0'

# 던전 본체가 부르는 두 곳도 원문을 잘라 그대로 돌립니다: ① 커스텀 반복이 옵션 화면에서 시작한 판 ② 그 밖의 모든 판. ①이 맞췄으면 ②를 건너뛰므로 그 표시의 처음 값부터 함께 돌립니다
# 실패를 받고도 이어 가면 다른 난이도로 들어가 재화를 씁니다(던전은 소모량이 난이도와 상관없어 뒤의 확인에도 안 걸림). 자리는 조건 글이 아니라 부르는 줄로 찾습니다 - 조건이 바뀌어도 돌려 볼 수 있게
$entryCalls = @($workerTree.FindAll({ param($item) $item -is [System.Management.Automation.Language.CommandAst] -and $item.GetCommandName() -eq 'Set-DgOptionDifficulty' }, $true))
$adjustedLines = @(Get-AssignmentNodes 'customOptDiffAdjusted')
$entryText = ''
if ($entryCalls.Count -eq 2 -and $adjustedLines.Count -gt 0) {
  $customStage = $entryCalls[0]; while ($customStage.Parent -and -not [object]::ReferenceEquals($customStage.Parent, $adjustedLines[0].Parent)) { $customStage = $customStage.Parent }   # 처음 값과 나란한 바깥 if
  $commonStage = $entryCalls[1]; while ($commonStage.Parent -and $commonStage -isnot [System.Management.Automation.Language.IfStatementAst]) { $commonStage = $commonStage.Parent }   # 부르는 줄을 담은 가장 가까운 if
  # exit 는 시험까지 끝내므로 던지는 것으로 바꿉니다
  $entryText = [regex]::Replace((@($adjustedLines[0], $customStage, $commonStage | ForEach-Object { $_.Extent.Text }) -join "`r`n"), '(?<![\w-])exit (\d+)', "throw '종료 코드 `$1'")
}
$entryStages = [scriptblock]::Create($entryText)
$entryShape = '{0} · {1}줄 · {2}' -f $entryCalls.Count, ($entryText -split "`n").Count, @($entryStages.Ast.FindAll({ param($item) $item -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count
foreach ($name in 'Test-CustomTitleStageMatch', 'Get-CustomOptionStartAction') { Invoke-Expression $workerFunctions[$name] }
function Invoke-EntryRow {
  # 이어 감 / 던진 글(종료 코드 포함) · 판독 수 · 누른 자리 · [경고] 줄
  param([hashtable]$Run, [string[]]$Reads = @())
  Reset-Caller -Reads $Reads
  $Game = $loopGame; $ndStage = '1-1'; $titleText = '페카고분1층1구역'; $onOptionsScreen = [bool]$Run.OnOptions
  $ndDifficulty = $Run.Label; $ndVeryHardTarget = ($Run.Label -eq '매우 어려움'); $script:wantedLabel = $Run.Label
  $script:customMode = [bool]$Run.Custom; $script:customSameAsPrev = [bool]$Run.SameAsPrev
  try { $leaked = @(. $entryStages); $answer = $(if ($leaked.Count) { "값 $($leaked.Count)개를 뱉음" } else { '이어 감' }) } catch { $answer = "$($_.Exception.Message)" }
  return "$answer · 판독 $($script:reads) · $(Get-CallerText)"
}
$stopPlain = '종료 코드 4'; $stopVeryHard = "옵션 화면에서 '매우 어려움' 선택을 확정하지 못했습니다 - 오난이도 입장을 막기 위해 중단합니다."
$stopCustom = "옵션 화면에서 난이도 '{0}' 선택을 확정하지 못했습니다 - 화면 인식 실패로 중단합니다 (오난이도 판 방지)."
$tailPlain = ' - 입장하지 않고 정지합니다'; $tailStrict = ' (호출부가 오류 처리)'
$entryRows = @(
  @{ Name = "일반 방식 '일반' · 선택 화면에서 옴"; Label = '일반'; Stop = $stopPlain; Tail = $tailPlain }
  @{ Name = "일반 방식 '어려움' · 옵션 화면에서 시작"; Label = '어려움'; OnOptions = $true; Stop = $stopPlain; Tail = $tailPlain }
  @{ Name = "일반 방식 '매우 어려움' · 선택 화면에서 옴"; Label = '매우 어려움'; Stop = $stopVeryHard; Tail = $tailStrict }
  @{ Name = "커스텀 '일반' · 선택 화면에서 옴"; Label = '일반'; Custom = $true; Stop = $stopCustom; Tail = $tailStrict }
  @{ Name = "커스텀 '일반' · 옵션 화면에서 시작"; Label = '일반'; Custom = $true; OnOptions = $true; Stop = $stopCustom; Tail = $tailStrict }
  @{ Name = "커스텀 '매우 어려움' · 옵션 화면에서 시작"; Label = '매우 어려움'; Custom = $true; OnOptions = $true; Stop = $stopCustom; Tail = $tailStrict }
  @{ Name = "커스텀 '어려움' · 앞 항목과 같아 옵션 화면으로 돌아옴"; Label = '어려움'; Custom = $true; OnOptions = $true; SameAsPrev = $true; Stop = $stopCustom; Tail = $tailStrict }
)
if ($entryCalls.Count -ne 2 -or -not $entryText -or $entryShape -notlike '* · 0') { Check-Equal '부르는 곳: 둘을 잘라 내지 못했거나 exit 가 남아 안 돌림' $entryShape '돌림' }
else {
  foreach ($row in $entryRows) {
    Check-Equal "부르는 곳: $($row.Name) · 찾음 → 한 번 맞추고 이어 감" (Invoke-EntryRow $row -Reads @('찾음')) '이어 감 · 판독 1 · 누름 [701,120] · '
    Check-Equal "부르는 곳: $($row.Name) · 끝까지 못 찾음 → 안 들어감" (Invoke-EntryRow $row) "$($row.Stop -f $row.Label) · 판독 22 · 누름 [] · $($notFoundText.Replace("'어려움'", "'$($row.Label)'"))$($row.Tail)"
  }
}
$script:wantedLabel = '어려움'

# ── 3. 배율별 판독문 ──────────────────────────────────────────────────────
# 못 찾은 까닭을 로그만 보고 가르려는 글입니다 (띠의 주황 글자가 지나는 중이면 그 글이 남음). 돌려주는 자리와 읽는 차례는 예전 그대로여야 합니다
foreach ($name in 'Select-DgDifficultyWord', 'Find-DgDifficultyPoint') { Invoke-Expression $workerFunctions[$name] }
$ocrKoreanEngine = 'ko'; $ocrEnglishEngine = 'en'; $script:engines = @()
function Wait-GameUncoveredForRead { param($Game) return $false }
function Get-ScaledScreenPoint { param($Game, [int]$ReferenceX, [int]$ReferenceY) return @{ X = $ReferenceX + 1000; Y = $ReferenceY + 1000 } }
function Get-GameRegionOcrWords { param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale, $Engine) $script:scales += $Scale; $script:engines += "$Engine"; if ($script:wordsAt.ContainsKey($Scale)) { return $script:wordsAt[$Scale] }; return @() }
function Invoke-WordRow {
  # 자리 · 읽은 배율 차례 · 판독문
  param([string]$Label, [hashtable]$WordsAt = @{})
  $script:scales = @(); $script:wordsAt = $WordsAt
  $found = Find-DgDifficultyPoint -Game $loopGame -Region $rgDgOptDifficulty -Label $Label -HardX $dgOptHardX
  return ('{0} · {1} · {2}' -f $(if ($found) { "$($found.X),$($found.Y)" } else { '없음' }), ($script:scales -join ' '), $script:lastPillWords)
}
$easyWord = @{ Text = '일반'; X = 661; Y = 121 }; $hardWord = @{ Text = '어려움'; X = 724; Y = 121 }; $brokenWord = @{ Text = '7177'; X = 723; Y = 120 }; $veryWord = @{ Text = '매우'; X = 796; Y = 122 }
Check-Equal '판독문: 어려움 - 아무것도 안 읽힘' (Invoke-WordRow '어려움') '없음 · 4 3 5 2 · s4 없음 / s3 없음 / s5 없음 / s2 없음'
Check-Equal '판독문: 일반 - 아무것도 안 읽힘 (배율 셋)' (Invoke-WordRow '일반') '없음 · 4 3 5 · s4 없음 / s3 없음 / s5 없음'
Check-Equal '판독문: 어려움 - 깨진 글자와 여러 낱말' (Invoke-WordRow '어려움' @{ 4 = @($brokenWord); 5 = @($easyWord, $brokenWord, $veryWord) }) "없음 · 4 3 5 2 · s4 '7177'@723,120 / s3 없음 / s5 '일반'@661,121 '7177'@723,120 '매우'@796,122 / s2 없음"
Check-Equal '판독문: 어려움 - 첫 배율에서 찾음 (거기까지만)' (Invoke-WordRow '어려움' @{ 4 = @($easyWord, $hardWord) }) "1724,1121 · 4 · s4 '일반'@661,121 '어려움'@724,121"
Check-Equal '판독문: 어려움 - 둘째 배율에서 찾음' (Invoke-WordRow '어려움' @{ 4 = @($brokenWord); 3 = @($hardWord) }) "1724,1121 · 4 3 · s4 '7177'@723,120 / s3 '어려움'@724,121"
Check-Equal '판독문: 어려움 - 마지막 배율에서만 찾음' (Invoke-WordRow '어려움' @{ 2 = @($hardWord) }) "1724,1121 · 4 3 5 2 · s4 없음 / s3 없음 / s5 없음 / s2 '어려움'@724,121"
Check-Equal '판독문: 매우 어려움 - 셋째 배율에서 찾음' (Invoke-WordRow '매우 어려움' @{ 5 = @($veryWord) }) "1796,1122 · 4 3 5 · s4 없음 / s3 없음 / s5 '매우'@796,122"
Check-Equal '판독문: 모든 배율을 한국어 엔진으로 읽음' (($script:engines | Select-Object -Unique) -join ' ') 'ko'

# ── 4. 가려짐 · 최소화 · 손이 끼는 가짜 세계 ─────────────────────────────────────
# 1절은 기다림을 흉내로 대신합니다. 여기서는 기다리고 올리는 함수까지 워커 원문을 돌려, 고리가 그 기다림과 맞물리는지 봅니다. 글자 판독만 화면 이름으로 답합니다
. (Join-Path $PSScriptRoot 'sim_cover_world.ps1')
$script:workerFunctionTexts = $workerFunctions   # 소스를 다시 훑지 않게
$copyLine = '$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)'
$copyLines = 0; $copyLeft = 0
foreach ($text in Import-WorkerFunctions -Names ($coverWorldFunctions + @('Focus-Game', 'Get-GameRegionCapture', 'Get-GameRegionOcrWords', 'Get-ScaledScreenPoint', 'Find-DgDifficultyPoint'))) {
  $copyLines += [regex]::Matches($text, [regex]::Escape($copyLine)).Count
  $text = $text.Replace($copyLine, 'Copy-WorldScreen $sourceGraphics $cropLeft $cropTop $sourceCapture.Size')
  $copyLeft += [regex]::Matches($text, 'CopyFromScreen\(').Count
  . ([scriptblock]::Create($text))
}
. $wrapFocus
Check-Equal '가짜 세계 준비: 화면을 뜨는 줄 1 · 진짜 화면을 읽는 줄 0' "$copyLines · $copyLeft" '1 · 0'
$referenceWidth = 1272; $referenceHeight = 717
function Test-BlankCapture { param($Bitmap) return $false }
function Test-DesktopRenderingAlive { return $true }
function Copy-WorldScreen {
  # 찍은 화면을 색으로 남김: 초록 200 = 그때 덮여 있었음 · 파랑 200 = 글자가 보이는 맑은 화면(아니면 띠가 덮은 화면). 어디를 찍었는지도 남김
  param($Graphics, [int]$Left, [int]$Top, [System.Drawing.Size]$Size)
  Sync-World
  $script:shotArea = [System.Drawing.Rectangle]::new($Left, $Top, $Size.Width, $Size.Height)
  $Graphics.Clear([System.Drawing.Color]::FromArgb(255, 10, $(if (@($script:world.Covers).Count -gt 0) { 200 } else { 0 }), $(if ($script:screenName -eq '맑음') { 200 } else { 0 })))
}
function Invoke-OcrOnBitmap {
  # 배율 하나에 0.05초. 맑은 화면이면 '어려움', 띠가 덮었거나 가려진 화면이면 배율 4 에서만 깨진 글자. 글자는 화면의 제자리(창 왼쪽 위 100,50 에서 $hardTextX,121)에 있고 찍은 칸 안에 다 든 것만 읽힘
  param($Bitmap, $Engine)
  $color = $Bitmap.GetPixel([int]($Bitmap.Width / 2), [int]($Bitmap.Height / 2)); $scale = [int]($Bitmap.Width / $script:shotArea.Width)
  Start-Sleep -Milliseconds 50
  $seen = $(if ($color.B -gt 100 -and $color.G -lt 100) { '어려움' } elseif ($scale -eq 4) { '7177' } else { '' })
  $place = [System.Drawing.Rectangle]::new(100 + $script:hardTextX - 20, 50 + 121 - 8, 40, 16)
  $words = @(if ($seen -and $script:shotArea.Contains($place)) { [pscustomobject]@{ Text = $seen; BoundingRect = [pscustomobject]@{ X = ($place.X - $script:shotArea.X) * $scale; Y = ($place.Y - $script:shotArea.Y) * $scale; Width = $place.Width * $scale; Height = $place.Height * $scale } } })
  return [pscustomobject]@{ Lines = @([pscustomobject]@{ Words = $words }) }
}
function Save-DgPillMissDiagnostics { param($Game, [string]$Context) $script:missShots++; return '뱉은 값' }
${function:Invoke-RealFind} = ${function:Find-DgDifficultyPoint}
function Find-DgDifficultyPoint { $script:finds++; return (Invoke-RealFind @args) }   # 고리가 부른 수를 셈 (소스가 자기 자신을 다시 부르는 것은 찾은 뒤 가려졌을 때뿐)
function Set-Minimized { param([bool]$On) $script:world.State = [int]$On; [HoneyNogiInput]::Minimized = $On }
$script:sentCount = 0; $script:clicks = @(); $script:troubles = @()   # 누르기 대역(2절)은 clicks 에, 부르면 안 되는 것(1절)은 troubles 에 남음
$script:hardTextX = 724
function Invoke-WorldRow {
  $script:finds = 0; $script:missShots = 0; $script:lastPillWords = ''; $script:captureFailTotalMs = 9000.0
  try { $output = @(Wait-DgOptionDifficultyPoint -Game $fakeGame -Label '어려움') } catch { $output = @("던짐 '$($_.Exception.Message)'") }
  $got = $(if ($output.Count -ne 1) { "값 $($output.Count)개" } elseif ($null -eq $output[0]) { '없음' } elseif ($output[0] -is [System.Drawing.Point]) { "$($output[0].X),$($output[0].Y)" } else { "$($output[0])" })
  $count = { param($Pattern) @($script:worldLogs | Where-Object { $_ -match $Pattern }).Count }
  $script:sentCount += @([HoneyNogiInput]::Sent | Where-Object { $_ -notlike '커서*' }).Count
  return ('{0} · {1}초 · 찾기 {2} · 시작 줄 {3} · 그림 {4} · 미탐 줄 {5} · 회복 줄 {6} · {7} · {8} · 물림 {9}' -f $got, (Get-WorldSeconds), $script:finds, (& $count '다시 읽습니다$'), $script:missShots,
    (& $count '미탐 \d+회째'), (& $count '글자를 찾았습니다'), (Get-RaiseText), (Get-LedgerText), $script:clickHoldAfterWait)
}
if (-not $haveLoop -or $copyLines -ne 1 -or $copyLeft -ne 0) { Check-Equal '4절: 고리가 없거나 진짜 화면을 읽게 되어 G0 ~ G5 를 안 돌림' '안 돌림' '돌림' }
else {
  Reset-World -Front; $script:screenName = '맑음'
  Check-Equal 'G0 맑은 화면: 첫 판독에 찾음 · 줄 0' (Invoke-WorldRow) '824,171 · 0.05초 · 찾기 1 · 시작 줄 0 · 그림 0 · 미탐 줄 0 · 회복 줄 0 · 올림 [] · 총 0 · 손댐 0 · 물림 False'
  Check-Equal 'G0 판독문' $script:lastPillWords "s4 '어려움'@724,121"

  # G1: 0.05 에 둘째 배율을 찍다가 가려진 것을 봄 → 1초씩 40번 → 40.05 → 쉼 0.35 → 다시 찍어 찾음 40.45 → 기다린 회전이라 버리고 쉼 0.4 → 40.85 → 찾음 40.90
  Reset-World -IdleSeconds 10; $script:screenName = '띠'
  Add-Hands -From 0 -To 30
  Add-WorldEvent -At 0.02 -Do { Open-UserWindow 'plain100:chrome' }
  Add-WorldEvent -At 40.02 -Do { Close-Covers; $script:screenName = '맑음' }
  Check-Equal 'G1 첫 판독 도중 다른 창이 덮음(손은 30초까지) → 40초에 걷힘: 게임을 올리지 않고, 걷힌 뒤 새로 읽은 자리' (Invoke-WorldRow) `
    '824,171 · 40.9초 · 찾기 2 · 시작 줄 0 · 그림 0 · 미탐 줄 0 · 회복 줄 0 · 올림 [] · 총 40 · 손댐 0 · 물림 True'

  # G2: 손을 뗀 지 60초가 되는 첫 확인이 50.05 → 올리기 0.51 + 쉼 0.65 → 51.21 → 쉼 0.35 → 찾음 51.61 → 버리고 쉼 0.4 → 찾음 52.06. 올리는 것은 고리가 아니라 읽는 함수입니다
  Reset-World -IdleSeconds 10; $script:screenName = '띠'
  Add-WorldEvent -At 0.02 -Do { Open-UserWindow 'plain100:chrome' }
  Add-WorldEvent -At 20 -Do { $script:screenName = '맑음' }
  Check-Equal 'G2 첫 판독 도중 덮이고 손을 안 댐: 손을 뗀 지 60초에 읽는 함수가 한 번 올리고 이어서 찾음' (Invoke-WorldRow) `
    '824,171 · 52.06초 · 찾기 2 · 시작 줄 0 · 그림 0 · 미탐 줄 0 · 회복 줄 0 · 올림 [50.05] · 총 51.16 · 손댐 0 · 물림 True'

  # G3: 두 바퀴 2.8 → 1초씩 30번 → 32.80 → 쉼 0.35 → 네 배율 0.2 → 33.35 → 쉼 0.4 → 33.75, 마감 30 + 30 = 60 → 1.4초씩 19바퀴 → 60.35
  Reset-World -IdleSeconds 10; $script:screenName = '띠'
  Add-WorldEvent -At 2 -Do { Set-Minimized $true }
  Add-WorldEvent -At 32 -Do { Set-Minimized $false }
  Check-Equal 'G3 두 번 못 찾은 뒤 최소화 30초 → 되살아나도 끝까지 못 찾음: 예외 없이 끝나고 마감은 기다린 30초만큼 늦음' (Invoke-WorldRow) `
    '없음 · 60.35초 · 찾기 22 · 시작 줄 1 · 그림 1 · 미탐 줄 21 · 회복 줄 0 · 올림 [] · 총 30 · 손댐 0 · 물림 True'
  Check-Equal 'G3 판독문' $script:lastPillWords "s4 '7177'@724,121 / s3 없음 / s5 없음 / s2 없음"

  # G4: 0.2 에 못 찾음 → 쉼 1.2 → 1.6 에 또 못 찾고 손을 봄 → 1초마다 봄 → 손을 뗀 지 2.5초가 지난 첫 확인이 8.6(두 장부에 7초씩) → 새로 읽어 8.8 · 10.2 · 11.6 에 못 찾음 → 12.85 에 찾음
  Reset-World -IdleSeconds 100 -Front; $script:screenName = '띠'
  Add-Hands -From 1 -To 6
  Add-WorldEvent -At 12 -Do { $script:screenName = '맑음' }
  Check-Equal 'G4 못 찾는 사이 손을 5초 댐: 손을 뗀 뒤 새로 읽고 이어서 찾음 · 양보한 시간은 총 장부와 손댐 장부에 같이' (Invoke-WorldRow) `
    '824,171 · 12.85초 · 찾기 6 · 시작 줄 1 · 그림 1 · 미탐 줄 5 · 회복 줄 1 · 올림 [] · 총 7 · 손댐 7 · 물림 False'

  # G5: 심층은 '어려움' 자리가 660 입니다 - 그 자리를 넘기지 않으면 홀로 읽힌 글자를 버려 끝까지 못 찾습니다. 네 배율 0.2 → 쉼 1.2 → 1.4 → 찾음 1.45
  Reset-World -Front; $script:screenName = '띠'
  $dgOptHardX = [int]$hardPlaces[-1]; $script:hardTextX = 660; $script:contentTag = '[심층]'   # 앞은 워커의 값, 뒤는 그림에서 잰 자리
  Add-WorldEvent -At 1 -Do { $script:screenName = '맑음' }
  Check-Equal 'G5 심층: 한 번 못 찾은 뒤 그 던전의 자리(660)에서 찾음' (Invoke-WorldRow) `
    '760,171 · 1.45초 · 찾기 2 · 시작 줄 1 · 그림 1 · 미탐 줄 1 · 회복 줄 1 · 올림 [] · 총 0 · 손댐 0 · 물림 False'
  $panelLines['시작 줄 - 심층'] = @($script:worldLogs | Where-Object { $_ -match '다시 읽습니다$' })[0]
  $dgOptHardX = [int]$hardPlaces[0]; $script:hardTextX = 724; $script:contentTag = '[던전]'
  Check-Equal 'G0 ~ G5: 직접 보낸 입력 · 누르기 함수로 누른 자리 · 부르면 안 되는 것' "$($script:sentCount) · [$($script:clicks -join ' ')] · [$($script:troubles -join ', ')]" '0 · [] · []'
}

# ── 5. 진단 그림 ─────────────────────────────────────────────────────────
# 처음 못 찾은 순간의 그림 1장입니다. 같은 모양의 함수가 셋(사망 퇴장 · 진행 불가 화면 · 이것)이라, 먼저 앞 함수와 견주어 앞글자와 실패 글 말고는 같은지 봅니다
$shotReady = ''
if (-not $haveShot) { Check-Equal '5절: 그림 함수가 없어 못 돌림' '없음' '있음' }
else {
  function Get-CodeText { param([string]$Text) return ((Remove-SourceComments -Text $Text) -replace '\s+', ' ').Trim() }
  $siblingText = (Get-CodeText $workerFunctions['Save-UnplayableScreenDiagnostics']).Replace('Save-UnplayableScreenDiagnostics', 'Save-DgPillMissDiagnostics').Replace('unplayable_', 'pillmiss_').Replace('진행 불가 화면 진단 저장 실패', '난이도 글자 미탐 진단 저장 실패')
  $shotText = Get-CodeText $workerFunctions['Save-DgPillMissDiagnostics']
  Check-Equal '그림: 진행 불가 화면 함수와 앞글자 · 실패 글만 다름 (한쪽을 고치면 함께 고칠 것)' ([string]::Equals($shotText, $siblingText, [StringComparison]::Ordinal)) 'True'
  Check-Equal '그림: 앞글자 두 곳 · 실패 글 한 곳' ('{0} · {1}' -f [regex]::Matches($shotText, 'pillmiss_').Count, [regex]::Matches($shotText, '난이도 글자 미탐 진단 저장 실패').Count) '2 · 1'

  # 화면을 뜨는 줄만 대역으로 바꿔 돌립니다. 시각 · 설정 함수는 진짜, 로그는 여기서 모읍니다
  $shotStamp = [datetime]'2027-01-07T05:01:03'
  function Get-Date { param([string]$Format) if ($Format) { return $shotStamp.ToString($Format) } return $shotStamp }
  function Write-RunLog { param([string]$Message) $script:logs.Add($Message) }
  function Copy-FakeScreen { param($Graphics, [object[]]$CopyArgs) $script:copyArguments = ('{0},{1},{2},{3},{4}x{5}' -f $CopyArgs[0], $CopyArgs[1], $CopyArgs[2], $CopyArgs[3], $CopyArgs[4].Width, $CopyArgs[4].Height); $Graphics.Clear([System.Drawing.Color]::DarkSlateGray) }
  foreach ($name in 'Get-ConfigValue', 'Resolve-ConfigInteger', 'Get-ConfigInteger') { Invoke-Expression $workerFunctions[$name] }
  $copyCalls = [regex]::Matches($workerFunctions['Save-DgPillMissDiagnostics'], '\$\w+\.CopyFromScreen\(').Count
  Invoke-Expression ([regex]::Replace($workerFunctions['Save-DgPillMissDiagnostics'], '(\$\w+)\.CopyFromScreen\(([^\r\n]*?)\) \}', 'Copy-FakeScreen $1 @($2) }'))
  $shotReady = '{0} · {1}' -f $copyCalls, [regex]::Matches([string]${function:Save-DgPillMissDiagnostics}, 'CopyFromScreen').Count
  Check-Equal '그림 준비: 화면을 뜨는 줄 1 · 진짜 화면을 읽는 줄 0 (아니면 아래 행을 안 돌림)' $shotReady '1 · 0'
}
if ($shotReady -ceq '1 · 0') {
  $shotContext = "옵션 화면 난이도 '어려움' 글자 미탐"
  $oldBase = [datetime]'2026-11-01T00:00:00'
  function New-OldShots {
    # 옛 그림 12장을 둔 폴더를 만듭니다. 이름 차례와 쓴 시각 차례를 엇갈려 둡니다: 가장 오래된 것부터 0 · 5 · 10 · 3 · 8 · 1 · 6 · 11 · 4 · 9 · 2 · 7번
    param([string]$Name)
    $folder = Join-Path $tempRoot $Name
    New-Item -ItemType Directory -Path $folder | Out-Null
    for ($index = 0; $index -lt 12; $index++) {
      $path = Join-Path $folder ('pillmiss_20261101_h00m00s{0:00}.png' -f $index)
      [IO.File]::WriteAllBytes($path, [byte[]](1, 2, 3))
      (Get-Item -LiteralPath $path).LastWriteTime = $oldBase.AddMinutes(($index * 5) % 12)
    }
    return $folder
  }
  function Invoke-ShotRow {
    # 옛 그림 12장이 있는 새 폴더에서 한 번 찍음: 남은 옛 그림의 번호 · 새 그림 이름 · 돌려준 값 수 · 로그
    param([string]$Name, [string]$ConfigJson = '', [scriptblock]$Before = { }, $Game = $fakeGame)
    $logDir = New-OldShots $Name
    $config = $(if ($ConfigJson) { $ConfigJson | ConvertFrom-Json } else { $null })
    Reset-World -Front
    $script:logs.Clear(); $script:copyArguments = ''
    . $Before
    try { $output = @(Save-DgPillMissDiagnostics -Game $Game -Context $shotContext) } catch { $output = @(); $script:logs.Add("밖으로 샌 예외 $($_.Exception.Message)") }
    $script:lastShotFolder = $logDir
    $names = @(Get-ChildItem -LiteralPath $logDir -Filter 'pillmiss_*.png' -File | ForEach-Object { $_.Name } | Sort-Object)
    $oldNumbers = @(foreach ($name in $names) { if ($name -match '^pillmiss_20261101_h00m00s(\d\d)\.png$') { [int]$Matches[1] } })
    return ('옛것 {0} · [{1}] · 값 {2} · {3}' -f ($oldNumbers -join ' '), (@($names | Where-Object { $_ -notlike 'pillmiss_20261101_*' }) -join ','), $output.Count, (($script:logs -join ' ¶ ').Replace($logDir + '\', '')))
  }
  $newShot = 'pillmiss_20270107_h05m01s03.png'
  $savedText = "[진단] $shotContext - 화면 캡처 저장: $newShot"
  $keptNine = '옛것 1 2 3 4 6 7 8 9 11'   # 새 그림까지 10장: 가장 오래된 셋(0 · 5 · 10번)이 지워짐
  $keptAll = '옛것 0 1 2 3 4 5 6 7 8 9 10 11'
  Check-Equal '그림: 한 장 저장 · 이름 · 최신 10장만 남김 · 글' (Invoke-ShotRow 'plain' -Before {
      foreach ($prefix in 'error', 'carddiag', 'deathexit', 'unplayable') { foreach ($number in 1, 2) { [IO.File]::WriteAllBytes((Join-Path $logDir "${prefix}_20261001_h01m00s0$number.png"), [byte[]](1, 2, 3)); (Get-Item -LiteralPath (Join-Path $logDir "${prefix}_20261001_h01m00s0$number.png")).LastWriteTime = $oldBase.AddDays(-30) } }
    }) "$keptNine · [$newShot] · 값 0 · $savedText"
  $panelLines['그림 저장'] = $script:logs[0]
  Check-Equal '그림: 다른 앞글자의 그림은 하나도 안 지움 (오류 · 카드 · 사망 퇴장 · 진행 불가)' (@(foreach ($prefix in 'error', 'carddiag', 'deathexit', 'unplayable') { @(Get-ChildItem -LiteralPath $script:lastShotFolder -Filter "${prefix}_*.png" -File).Count }) -join ' · ') '2 · 2 · 2 · 2'
  $imageText = '그림 없음'
  if (Test-Path -LiteralPath (Join-Path $script:lastShotFolder $newShot)) {
    $savedImage = New-Object System.Drawing.Bitmap (Join-Path $script:lastShotFolder $newShot)
    try { $imageText = "$($savedImage.Width)x$($savedImage.Height)" } finally { $savedImage.Dispose() }
  }
  Check-Equal '그림: 게임 창 전체를 그 크기로 뜸' "$($script:copyArguments) · $imageText" '100,50,0,0,1272x717 · 1272x717'
  Check-Equal '그림: 보관 수를 3으로 정함' (Invoke-ShotRow 'keep3' -ConfigJson '{"diagnostics":{"keepScreenshots":3}}') "옛것 2 7 · [$newShot] · 값 0 · $savedText"
  Check-Equal '그림: 보관 수 0 = 안 지움' (Invoke-ShotRow 'keep0' -ConfigJson '{"diagnostics":{"keepScreenshots":0}}') "$keptAll · [$newShot] · 값 0 · $savedText"
  Check-Equal '그림: 창 좌표를 못 읽으면 조용히 지나감' (Invoke-ShotRow 'norect' -Before { [HoneyNogiInput]::WindowReadable = $false }) "$keptAll · [] · 값 0 · "
  Check-Equal '그림: 게임이 없으면 조용히 지나감' (Invoke-ShotRow 'nogame' -Game $null) "$keptAll · [] · 값 0 · "
  # 저장할 이름이 이미 폴더라 저장만 실패함 - 예외가 새면 멀쩡한 판이 그림 때문에 멈춥니다 (윈도우의 오류 글만 가리고 견줌 - 뒤에 '밖으로 샌 예외' 가 붙으면 보여야 함)
  $failedShot = Invoke-ShotRow 'savefail' -Before { New-Item -ItemType Directory -Path (Join-Path $logDir $newShot) | Out-Null }
  Check-Equal '그림: 저장이 실패해도 예외가 새지 않고 한 줄만 남김 · 옛 그림은 그대로' ($failedShot -replace '(저장 실패: )[^¶]+', '$1…') "$keptAll · [] · 값 0 · [진단] 난이도 글자 미탐 진단 저장 실패: …"
  $panelLines['그림 실패'] = $script:logs[0]
  $lockHolder = @{ Stream = $null }
  try {
    Check-Equal '그림: 지울 옛 그림이 잠겨 있어도 저장은 성공 · 그것만 남음' (Invoke-ShotRow 'locked' -Before { $lockHolder.Stream = [IO.File]::Open((Join-Path $logDir 'pillmiss_20261101_h00m00s00.png'), [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None) }) "옛것 0 1 2 3 4 6 7 8 9 11 · [$newShot] · 값 0 · $savedText"
  } finally { if ($lockHolder.Stream) { $lockHolder.Stream.Dispose() } }
  # 화면이 안 찍히는 중에 불러도 그 표시와 번호를 건드리지 않음 (건드리면 고리가 되살아난 것으로 봄)
  Check-Equal '그림: 캡처 실패 표시 · 판독 번호 · 끊김 번호를 안 바꿈' "$(Invoke-ShotRow 'failing' -Before { $script:screenCaptureFailing = $true }) · $($script:screenCaptureFailing) $($script:captureFailSerial) $($script:captureLossSerial)" "$keptNine · [$newShot] · 값 0 · $savedText · True 7 3"
  $script:screenCaptureFailing = $false
}

# ── 6. 패널에 보이는 글 ──────────────────────────────────────────────────────
# 앞 절들이 실제로 찍은 글을 패널의 변환 함수에 넣습니다. 던전 · 심층, 어려움 · 매우 어려움, 커스텀 여부를 바꿔도 같아야 합니다
foreach ($definition in Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_gui.ps1') -Names @('Remove-WorkerDoneMarkerTails', 'Convert-WorkerLogLineForGui')) { Invoke-Expression $definition }
$panelRows = @(
  @('그림 저장', '(숨김)'),
  @('시작 줄', "05:01:03 [던전] 옵션 화면에서 난이도 '어려움' 글자를 찾지 못했습니다 - 최대 30초 동안 다시 읽습니다"),   # 기다리는 동안 패널에 남는 한 줄
  @('시작 줄 - 심층', "05:01:03 [심층] 옵션 화면에서 난이도 '어려움' 글자를 찾지 못했습니다 - 최대 30초 동안 다시 읽습니다"),
  @('미탐 줄', '(숨김)'),
  @('회복 줄', '(숨김)'),
  @('못 찾음 - 커스텀', "05:01:03 $notFoundText"),
  @('못 찾음 - 일반 방식', "05:01:03 $notFoundText - 입장하지 않고 정지합니다"),
  @('확인 못 함 - 옵션 화면', "05:01:03 $notSelectedText - 입장하지 않고 정지합니다"),
  @('확인 못 함 - 옆 함수', "05:01:03 $notSelectedText"),
  @('그림 실패', '(숨김)')
)
foreach ($panelRow in $panelRows) {
  $rawLine = [string]$panelLines[$panelRow[0]]
  $differences = @(foreach ($tag in '[던전]', '[심층]') { foreach ($label in '어려움', '매우 어려움') { foreach ($custom in $false, $true) {
        # 넣는 글과 기대하는 글을 같이 바꿔, 보이는 글은 손대지 않고 견줍니다
        $given, $wanted = @($rawLine, $panelRow[1]) | ForEach-Object { $_.Replace('[던전]', $tag).Replace("'어려움'", "'$label'") }
        $shown = Convert-WorkerLogLineForGui "05:01:03 $given" $custom
        if (-not $shown) { $shown = '(숨김)' }
        if ($shown -cne $wanted) { "$tag '$label' 커스텀 $custom → $shown" }
      } } })
  Check-Equal "패널: $($panelRow[0])" $(if (-not $rawLine) { '(찍힌 글이 없음)' } elseif ($differences.Count) { $differences -join ' ¶ ' } else { $panelRow[1] }) $panelRow[1]
}
$script:bodyCompleted = $true
} finally {
  Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
  if (-not $script:bodyCompleted) { 'FAIL 시험이 끝까지 돌지 않았습니다 (오류가 났거나 break · continue · exit 가 새어 나옴)'; $script:fails++ }
}
''
if ($fails -eq 0) { '전부 통과' } else { "FAIL 합계: $fails" }
exit $fails
