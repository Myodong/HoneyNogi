# 판 도중 게임이 꺼졌을 때 멈추는 법 (2026-12-31 '게임꺼짐' 설계 6.1)
#
# 관측: 판 도중 게임이 꺼지면 대기가 창 좌표 예외를 던지고 최상위 catch 가 코드 1 로 끝나, 커스텀 반복이 꺼진 게임에 두 번 더 시작했습니다 (여덟 번)
#
# 원문(공통 확인 함수 · 최상위 catch 본문 · 클리어 기다리기)을 꺼내 돌립니다. 시계와 게임은 가짜이고 exit 는 '멈춤 N' 으로 바꿉니다.
# 가짜 게임의 값은 진짜 창으로 잰 것과 같게 둡니다: 강제 종료 바로 뒤에는 '끝남' 인데 창 값이 아직 남고, 다 끝난 뒤의 창 값은 0 이 아니라 빈 값입니다
param([string]$WorkerPath = '')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
[Console]::OutputEncoding = [Text.Encoding]::UTF8
if (-not $WorkerPath) { $WorkerPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'mabinogi_run_once.ps1' }
$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -ceq "$Expected") { "OK   $Name" }
  else { "FAIL $Name : 실제 [$Actual] 기대 [$Expected]"; $script:fails++ }
}

# ── 원문 꺼내기 ──
$parseErrors = $null
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($WorkerPath, [ref]$null, [ref]$parseErrors)
$workerFunctions = @{}
foreach ($node in $workerAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) { $workerFunctions[$node.Name] = $node }
# exit 자리에서 멈춘 것을 적고 던집니다. 어느 catch 가 그것을 받아 이어 가면 그 뒤의 로그 줄에 '(멈춘 뒤)' 가 붙어 행이 떨어집니다
function Convert-ExitToMark { param([string]$Text) return [regex]::Replace($Text, '(?m)^(\s*)exit (\d+)\s*$', '$1$script:stoppedAs = "멈춤 $2"; throw $script:stoppedAs') }
$checkText = Convert-ExitToMark $workerFunctions['Test-SafeStopDuringCaptureFail'].Extent.Text
Check-Equal '준비: 공통 확인 함수의 exit 셋을 표시로 바꿈' ([regex]::Matches($checkText, '= "멈춤 \d"; throw').Count) 3
$mainTry = @($workerAst.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.TryStatementAst] })[-1]
$bottomText = $mainTry.CatchClauses[0].Body.Extent.Text
$bottomText = (Convert-ExitToMark $bottomText.Substring(1, $bottomText.Length - 2)).Replace('$diagGfx.CopyFromScreen(', '$null = @(').Replace('$diagBmp.Save(', '$null = @(')
Check-Equal '준비: 최상위 catch 의 exit 하나를 표시로 바꿈' ([regex]::Matches($bottomText, '= "멈춤 \d"; throw').Count) 1
# 하나라도 남으면 이 시험이 그 자리에서 끝나 뒤의 행이 돌지 않고, exit 0 이면 종료 코드까지 통과와 같아집니다. 그래서 남아 있으면 돌리지 않습니다
$leftExits = [regex]::Matches((Remove-SourceComments -Text ($checkText + "`n" + $bottomText)), '(?i)\bexit\b').Count
Check-Equal '준비: 바꾸지 못한 exit 가 없음' $leftExits 0
if ($leftExits) { 'FAIL: 바꾸지 못한 exit 가 남아 돌리지 않고 멈춤'; exit 1 }

# ── 가짜 시계 · 게임 · 로그 ──
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static bool Readable = true;
  public static bool GetWindowRect(IntPtr handle, out RECT rect) { rect = new RECT(); rect.Right = 1272; rect.Bottom = 717; return Readable; }
  public static bool IsIconic(IntPtr handle) { return false; }
}
'@
$folder = Join-Path ([IO.Path]::GetTempPath()) ('honeynogi_gone_' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $folder)
$startTime = [datetime]'2026-12-31T12:00:00'
function Get-Date { param([string]$Format = '') if ($Format) { return $script:now.ToString($Format) } return $script:now }
function Start-Sleep {
  # 4000초를 넘기면 끝없이 도는 것으로 보고 던집니다 - 없으면 끝없이 기다리게 만드는 잘못이 떨어진 행이 아니라 '시험이 안 끝남' 으로 나옵니다 (sim_cover_world 와 같은 한도)
  param([double]$Milliseconds = 0, [double]$Seconds = 0)
  $script:now = $script:now.AddMilliseconds($Milliseconds + 1000 * $Seconds)
  if ((Get-Elapsed) -gt 4000) { throw '끝없이 돎' }
}
function Write-RunLog { param([string]$Message) [void]$script:logs.Add($(if ($script:stoppedAs) { "(멈춘 뒤) $Message" } else { $Message })) }
function Get-Elapsed { return ($script:now - $startTime).TotalSeconds }
function Set-World {
  # LostAt 창이 사라지는 때 · BackAt 돌아오는 때 · ExitAt 프로그램이 끝나는 때 (초). KeepHandle 끝난 뒤에도 창 값이 남음 · BetweenReads 첫 값을 읽은 바로 뒤에 끝남
  # Cached 는 워커의 다른 코드가 앞서 읽어 둔 창 값입니다 - 진짜 게임 개체처럼 새로 읽기(Refresh) 앞에서는 옛 값이 그대로 나옵니다
  param([double]$LostAt = 1e6, [double]$BackAt = 1e6, [double]$ExitAt = 1e6, [switch]$KeepHandle, [switch]$BetweenReads, [switch]$RefreshThrows, [switch]$NoAccess, [switch]$NoGame,
    [switch]$ResultSeen, [double]$CaptureFailingFor = -1, [switch]$SafeStop)
  $script:now = $startTime
  $script:stoppedAs = ''
  $script:logs = New-Object System.Collections.ArrayList
  $script:world = @{ LostAt = $LostAt; BackAt = $BackAt; ExitAt = $ExitAt; KeepHandle = [bool]$KeepHandle; BetweenReads = [bool]$BetweenReads; RefreshThrows = [bool]$RefreshThrows; NoAccess = [bool]$NoAccess; Reads = 0; Refreshed = 0; Cached = [IntPtr]77 }
  $script:gameWindowMissingSince = $null
  $script:cycleResultSeen = [bool]$ResultSeen
  $script:captureFailingSince = $(if ($CaptureFailingFor -ge 0) { $startTime.AddSeconds(-$CaptureFailingFor) } else { $null })
  $script:screenCaptureFailing = [bool]$script:captureFailingSince
  $script:staleCoordsIgnored = $false
  Get-ChildItem -LiteralPath $folder | ForEach-Object { [IO.File]::Delete($_.FullName) }
  $script:safeStopFlagPath = Join-Path $folder 'safestop.flag'
  if ($SafeStop) { [IO.File]::WriteAllText($script:safeStopFlagPath, '1') }
  $script:runLogTargetPath = Join-Path $folder 'run.log'
  [IO.File]::WriteAllText($script:runLogTargetPath, '')
  $script:gameProcess = $(if ($NoGame) { $null } else { $fakeGame })
}
$fakeGame = [pscustomobject]@{}
$fakeGame | Add-Member ScriptMethod Refresh { $script:world.Refreshed++; $script:world.Cached = $null; if ($script:world.RefreshThrows) { throw '핸들이 잘못되었습니다' } }
$readLive = {
  # 지금 끝났는지. BetweenReads 면 첫 판독까지는 살아 있고 그 뒤로 끝남
  $script:world.Reads++
  if ($script:world.BetweenReads) { return ($script:world.Reads -gt 1) }
  return ((Get-Elapsed) -ge $script:world.ExitAt)
}
$fakeGame | Add-Member ScriptProperty HasExited { $ended = & $readLive; if ($script:world.NoAccess) { return $null } return $ended }
$fakeGame | Add-Member ScriptProperty MainWindowHandle {
  if ($null -ne $script:world.Cached) { return $script:world.Cached }
  $ended = & $readLive
  if ($ended -and -not $script:world.KeepHandle) { return $null }
  $elapsed = Get-Elapsed
  if ($elapsed -ge $script:world.LostAt -and $elapsed -lt $script:world.BackAt) { return [IntPtr]::Zero }
  $script:world.Cached = [IntPtr]77
  return $script:world.Cached
}
# 두 값을 읽을 때마다 예외를 던지는 진짜 .NET 개체 (권한 없는 프로그램). 5.1 은 이 예외를 던지지 않고 빈 값을 줍니다 - 가짜로 흉내 내지 않고 그대로 씁니다
Add-Type -TypeDefinition @'
public class HoneyNogiDeniedGame {
  public bool HasExited { get { throw new System.InvalidOperationException("access denied"); } }
  public System.IntPtr MainWindowHandle { get { throw new System.InvalidOperationException("access denied"); } }
  public void Refresh() { }
}
'@
$logDir = $folder; $config = $null; $contentCategory = 'dungeon'; $deepMode = $false; $rgEnterButton = $rgHomeEndEsc = @(1, 2, 3, 4)
function Get-ConfigInteger { return 10 }
function Get-GameOcrText { return '' }
function Get-DgStageEnterButtonText { return '' }
. ([scriptblock]::Create($checkText))

$goneLine = '[완료] 게임이 꺼졌습니다 - 자동화를 멈춥니다. 게임을 다시 켠 뒤 시작해 주세요'
$lostLine = '[완료] 게임 창이 1분 넘게 보이지 않습니다 - 자동화를 멈춥니다. 게임을 확인한 뒤 다시 시작해 주세요'

# ── A. 공통 확인 함수 ──
function Invoke-Check {
  # 한 번 부르고 한 줄로: 나온 값(개수 · 형 · 값) · 멈춤 · 창 시계 · 로그
  param([switch]$Plain)
  $values = @(); $ended = '-'
  try { $values = @(if ($Plain) { Test-SafeStopDuringCaptureFail } else { Test-SafeStopDuringCaptureFail -GameOnly }) } catch { $ended = $_.Exception.Message }
  $valueText = $(if ($values.Count) { ($values | ForEach-Object { "$($_.GetType().Name):$_" }) -join ',' } else { '없음' })
  return "값 $valueText · $ended · 창 시계 $(if ($script:gameWindowMissingSince) { ($script:gameWindowMissingSince - $startTime).TotalSeconds } else { '-' }) · 로그 [$($script:logs -join ' ⏎ ')]"
}
Set-World -NoGame
Check-Equal 'A1 게임을 찾은 적 없음 → 거짓' (Invoke-Check) '값 Boolean:False · - · 창 시계 - · 로그 []'
Set-World
$script:gameWindowMissingSince = $startTime
Check-Equal 'A2 살아 있음 · 창 있음 → 거짓 · 창 시계를 비움' (Invoke-Check) '값 Boolean:False · - · 창 시계 - · 로그 []'
Check-Equal 'A2 새로 읽기(Refresh)를 거침' $script:world.Refreshed 1
Set-World -ExitAt 0 -KeepHandle
Check-Equal 'A3 끝남 · 창 값이 아직 남음(강제 종료 바로 뒤) → 코드 4' (Invoke-Check) "값 없음 · 멈춤 4 · 창 시계 - · 로그 [$goneLine]"
Set-World -ExitAt 0
Check-Equal 'A4 끝남 · 창 값이 빈 값 → 코드 4' (Invoke-Check) "값 없음 · 멈춤 4 · 창 시계 - · 로그 [$goneLine]"
Set-World -LostAt 0
Check-Equal 'A5 안 끝남 · 창 값 0 → 참 · 창 시계 시작' (Invoke-Check) '값 Boolean:True · - · 창 시계 0 · 로그 []'
Set-World -BetweenReads
Check-Equal 'A6 첫 값을 읽은 바로 뒤에 끝남 → 코드 4 (끝났는지를 뒤에 읽음)' (Invoke-Check) "값 없음 · 멈춤 4 · 창 시계 - · 로그 [$goneLine]"
Set-World -RefreshThrows
Check-Equal 'A7 새로 읽기(Refresh)가 예외를 던짐 → 코드 4' (Invoke-Check) "값 없음 · 멈춤 4 · 창 시계 - · 로그 [$goneLine]"
Set-World -NoAccess
Check-Equal 'A8 끝났는지를 못 읽음(빈 값) · 창 있음 → 거짓' (Invoke-Check) '값 Boolean:False · - · 창 시계 - · 로그 []'
Set-World
$script:gameProcess = New-Object HoneyNogiDeniedGame
Check-Equal 'A8 두 값을 다 못 읽음(읽을 때마다 예외) → 거짓 (못 읽은 것을 꺼짐으로도 창 없음으로도 보지 않음)' (Invoke-Check) '값 Boolean:False · - · 창 시계 - · 로그 []'
Set-World -LostAt 0
[void](Invoke-Check); $script:now = $startTime.AddSeconds(59.9)
Check-Equal 'A9 창 없이 59.9초 → 참' (Invoke-Check) '값 Boolean:True · - · 창 시계 0 · 로그 []'
$script:now = $startTime.AddSeconds(60)
Check-Equal 'A9 창 없이 60초 → 코드 4' (Invoke-Check) "값 없음 · 멈춤 4 · 창 시계 0 · 로그 [$lostLine]"
Set-World -LostAt 0 -BackAt 40
[void](Invoke-Check); $script:now = $startTime.AddSeconds(40); [void](Invoke-Check)
$script:world.LostAt = 41; $script:world.BackAt = 1e6; $script:now = $startTime.AddSeconds(41); [void](Invoke-Check); $script:now = $startTime.AddSeconds(100)
Check-Equal 'A10 창이 돌아왔다 다시 사라지면 60초를 처음부터' (Invoke-Check) '값 Boolean:True · - · 창 시계 41 · 로그 []'
$script:now = $startTime.AddSeconds(101)
Check-Equal 'A10 다시 사라진 때부터 60초 → 코드 4' (Invoke-Check) "값 없음 · 멈춤 4 · 창 시계 41 · 로그 [$lostLine]"
Set-World -LostAt 0 -CaptureFailingFor 130
Check-Equal 'A15 화면이 130초째 끊긴 뒤 창이 막 사라짐 → 참 (60초는 창이 사라진 때부터)' (Invoke-Check) '값 Boolean:True · - · 창 시계 0 · 로그 []'
Set-World -ExitAt 0 -ResultSeen
Check-Equal 'A11 결과 화면 뒤 꺼짐 → 꼬리' (Invoke-Check) "값 없음 · 멈춤 4 · 창 시계 - · 로그 [$goneLine (cycle-done)]"
Set-World -LostAt 0 -ResultSeen
[void](Invoke-Check); $script:now = $startTime.AddSeconds(60)
Check-Equal 'A11 결과 화면 뒤 창만 1분 없음 → 꼬리' (Invoke-Check) "값 없음 · 멈춤 4 · 창 시계 0 · 로그 [$lostLine (cycle-done)]"
Set-World -SafeStop -CaptureFailingFor 130
Check-Equal 'A12 F9 예약 + 화면 끊김 130초여도 게임만 봄 → 거짓' "$(Invoke-Check) · 예약 $(Test-Path -LiteralPath $script:safeStopFlagPath)" '값 Boolean:False · - · 창 시계 - · 로그 [] · 예약 True'
Check-Equal 'A13 스위치 없이 부르면 F9 예약으로 코드 4 · 예약 지움' "$(Invoke-Check -Plain) · 예약 $(Test-Path -LiteralPath $script:safeStopFlagPath)" `
  '값 없음 · 멈춤 4 · 창 시계 - · 로그 [[완료] 화면 캡처 실패가 2분 이상 지속 - 안전 중지 예약을 확인해 자동화를 마칩니다] · 예약 False'
Set-World
Check-Equal 'A14 스위치 없이 · 살아 있음 → 나온 값 없음' (Invoke-Check -Plain) '값 없음 · - · 창 시계 - · 로그 []'
Set-World -LostAt 0
Check-Equal 'A14 스위치 없이 · 창만 없음 → 나온 값 없음' (Invoke-Check -Plain) '값 없음 · - · 창 시계 0 · 로그 []'
Set-World -ExitAt 0
Check-Equal 'A14 스위치 없이 · 꺼짐 → 코드 4' (Invoke-Check -Plain) "값 없음 · 멈춤 4 · 창 시계 - · 로그 [$goneLine]"
# 결과 화면 뒤의 꺼짐을 최상위 catch 가 아니라 대기 고리가 먼저 볼 때가 있습니다 (예: 결과 화면을 보고 손으로 끔 → 손 조작을 기다리던 고리가 부름)
Set-World -ExitAt 0 -ResultSeen -CaptureFailingFor 0
Check-Equal 'A16 스위치 없이 · 화면이 막 끊김 · 결과 화면 뒤 꺼짐 → 꼬리' (Invoke-Check -Plain) "값 없음 · 멈춤 4 · 창 시계 - · 로그 [$goneLine (cycle-done)]"

# ── B. 최상위 catch 원문 ──
$rectError = 'OCR용 게임 창 좌표를 읽지 못했습니다.'
$runBottom = [scriptblock]::Create("try { & `$script:mainBody } catch {`n$bottomText`n}")
function Invoke-Bottom {
  # 본류가 예외를 던진 뒤 최상위 catch 까지: 멈춤 · 걸린 시간 · 로그 앞 세 줄 · 로그 사본 수
  param([string]$Message = $rectError, [scriptblock]$Main = $null)
  $game = $script:gameProcess
  $script:mainBody = $(if ($Main) { $Main } else { [scriptblock]::Create("throw '$Message'") })
  $ended = '-'
  try { . $runBottom } catch { $ended = $_.Exception.Message }
  $lines = @($script:logs | Where-Object { $_ -match '^\[(완료|오류)\]|끝까지 올라온|멈춘 뒤' })
  return "$ended · $(Get-Elapsed)초 · 사본 $(@(Get-ChildItem -LiteralPath $folder -Filter 'error_*.log').Count) · $($lines -join ' ⏎ ')"
}
[HoneyNogiInput]::Readable = $false
Set-World -ExitAt 0 -KeepHandle
Check-Equal 'B1 꺼짐 → 코드 4 · 오류 줄과 사본 없음' (Invoke-Bottom) "멈춤 4 · 0초 · 사본 0 · [진단] 끝까지 올라온 오류: $rectError ⏎ $goneLine"
Set-World -LostAt 0 -ExitAt 3
Check-Equal 'B2 창만 3초 없다가 꺼짐 → 기다렸다가 코드 4' (Invoke-Bottom) "멈춤 4 · 3초 · 사본 0 · [진단] 끝까지 올라온 오류: $rectError ⏎ $goneLine"
Set-World -LostAt 0
Check-Equal 'B3 창만 없는 채 → 60초에 코드 4' (Invoke-Bottom) "멈춤 4 · 60초 · 사본 0 · [진단] 끝까지 올라온 오류: $rectError ⏎ $lostLine"
Set-World -LostAt 0 -BackAt 2
Check-Equal 'B4 창이 2초 뒤 돌아옴 → 원래 오류 그대로 코드 1' (Invoke-Bottom) "멈춤 1 · 2초 · 사본 1 · [진단] 끝까지 올라온 오류: $rectError ⏎ [오류] $rectError"
Set-World -LostAt -30
$script:gameWindowMissingSince = $startTime.AddSeconds(-30)
Check-Equal 'B3 이미 30초째 창이 없었으면 남은 30초만' (Invoke-Bottom) "멈춤 4 · 30초 · 사본 0 · [진단] 끝까지 올라온 오류: $rectError ⏎ $lostLine"
[HoneyNogiInput]::Readable = $true
Set-World
Check-Equal 'B5 게임이 살아 있는 다른 오류 → 그대로 코드 1' (Invoke-Bottom 'HUD 대기 시간이 초과됐습니다.') '멈춤 1 · 0초 · 사본 1 · [진단] 끝까지 올라온 오류: HUD 대기 시간이 초과됐습니다. ⏎ [오류] HUD 대기 시간이 초과됐습니다.'
Set-World
Check-Equal 'B5 게임이 살아 있는데 창 좌표 오류 → 글이 아니라 상태로 정함' (Invoke-Bottom) "멈춤 1 · 0초 · 사본 1 · [진단] 끝까지 올라온 오류: $rectError ⏎ [오류] $rectError"
Set-World -NoGame
Check-Equal 'B6 시작할 때 게임을 못 찾음 → 그대로 코드 1' (Invoke-Bottom '창을 찾지 못했습니다.') '멈춤 1 · 0초 · 사본 1 · [진단] 끝까지 올라온 오류: 창을 찾지 못했습니다. ⏎ [오류] 창을 찾지 못했습니다.'
Set-World -SafeStop -CaptureFailingFor 130
Check-Equal 'B7 살아 있음 · F9 예약 + 화면 끊김 130초 → 그대로 코드 1 · 예약 그대로' "$(Invoke-Bottom 'HUD 대기 시간이 초과됐습니다.') · 예약 $(Test-Path -LiteralPath $script:safeStopFlagPath)" `
  '멈춤 1 · 0초 · 사본 1 · [진단] 끝까지 올라온 오류: HUD 대기 시간이 초과됐습니다. ⏎ [오류] HUD 대기 시간이 초과됐습니다. · 예약 True'
[HoneyNogiInput]::Readable = $false
Set-World -ExitAt 0 -ResultSeen
Check-Equal 'B8 결과 화면 뒤 꺼짐 → 꼬리' (Invoke-Bottom) "멈춤 4 · 0초 · 사본 0 · [진단] 끝까지 올라온 오류: $rectError ⏎ $goneLine (cycle-done)"
Set-World -ExitAt 0
Check-Equal 'B9 꺼진 순간 다른 오류가 났어도 → 코드 4 · 그 오류는 진단 줄에' (Invoke-Bottom '클릭 위치 계산 실패') "멈춤 4 · 0초 · 사본 0 · [진단] 끝까지 올라온 오류: 클릭 위치 계산 실패 ⏎ $goneLine"
# 이 절에서 게임이 꺼진 위 행은 모두 던전 · 커스텀 아님 · 화면 끊김 표시 없음입니다. 실제로는 읽는 길이 끊김을 등록한 뒤 던지고, 꺼짐은 콘텐츠 · 커스텀 · F9 예약과 상관없이 봐야 합니다
$script:customMode = $true; $contentCategory = 'deepdungeon'; $deepMode = $true
Set-World -ExitAt 0 -ResultSeen -CaptureFailingFor 130 -SafeStop
Check-Equal 'B10 커스텀 · 심층 · 화면이 130초째 끊긴 채 · F9 예약 · 결과 화면 뒤 꺼짐 → 코드 4 · 꼬리 · 예약 그대로' "$(Invoke-Bottom) · 예약 $(Test-Path -LiteralPath $script:safeStopFlagPath)" `
  "멈춤 4 · 0초 · 사본 0 · [진단] 끝까지 올라온 오류: $rectError ⏎ $goneLine (cycle-done) · 예약 True"
$script:customMode = $false; $contentCategory = 'dungeon'; $deepMode = $false
# 누르는 길은 읽는 길과 다른 글을 던집니다. 넣는 글은 워커에서 꺼내고 기대값은 손으로 적었습니다
$clickErrors = @($workerFunctions['Get-ScaledScreenPoint'].FindAll({ param($n) $n -is [System.Management.Automation.Language.ThrowStatementAst] -and $n.Extent.Text -match '창 좌표' }, $true) | ForEach-Object { $_.Pipeline.Extent.Text.Trim("'") })
Set-World -LostAt 0 -ExitAt 3
Check-Equal 'B11 누르는 길의 글 · 창만 3초 없다가 꺼짐 → 기다렸다가 코드 4' (Invoke-Bottom ($clickErrors -join ' / ')) "멈춤 4 · 3초 · 사본 0 · [진단] 끝까지 올라온 오류: 게임 창 좌표를 읽지 못했습니다. ⏎ $goneLine"

# ── C. 클리어 기다리기 원문에서 최상위 catch 까지 ──
$script:fakedNames = @('Get-Date', 'Start-Sleep', 'Write-RunLog', 'Get-ConfigInteger', 'Test-SafeStopDuringCaptureFail', 'Get-SessionStationName')
foreach ($name in $workerFunctions.Keys) { if ($script:fakedNames -notcontains $name) { . ([scriptblock]::Create($workerFunctions[$name].Extent.Text)) } }
function Get-SessionStationName { return 'RDP-Tcp#0' }
# 판독 영역은 워커의 선언을 그대로 올립니다 (비면 창을 읽기도 전에 다른 오류로 끝나 이 시험이 엉뚱한 까닭으로 맞을 수 있음 - 아래 행이 오류 글까지 견줌)
foreach ($statement in $workerAst.EndBlock.Statements) {
  if ($statement -is [System.Management.Automation.Language.AssignmentStatementAst] -and $statement.Left.Extent.Text -cmatch '^\$rg[A-Z]') { . ([scriptblock]::Create($statement.Extent.Text)) }
}
$realProcess = [Diagnostics.Process]::GetCurrentProcess()
$referenceWidth = 1272; $referenceHeight = 717
$script:userYieldTotalMs = 0.0; $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:captureFailTotalMs = 0.0; $script:contentTag = '[던전]'
foreach ($case in @(@{ Name = 'C1 싸우는 중 꺼짐'; World = @{ ExitAt = 0; KeepHandle = $true }; Seconds = 0 }, @{ Name = 'C2 창이 먼저 사라지고 3초 뒤 꺼짐'; World = @{ LostAt = 0; ExitAt = 3 }; Seconds = 3 })) {
  $worldArguments = $case.World
  Set-World @worldArguments
  $result = Invoke-Bottom -Main { [void](Wait-ForDungeonClearScreen -Game $realProcess -TimeoutSeconds 300 -DungeonMode) }
  Check-Equal "$($case.Name): 기다리기 → 최상위 catch → 코드 4" $result "멈춤 4 · $($case.Seconds)초 · 사본 0 · [진단] 끝까지 올라온 오류: $rectError ⏎ $goneLine"
  Check-Equal "$($case.Name): 화면 끊김 줄이 먼저 남음" ([string]$script:logs[0]).StartsWith('[경고] 화면 캡처 실패 - 게임 창 좌표를 읽지 못했습니다') 'True'
}

# ── D. 자리 ──
$resultMarks = @($workerAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$script:cycleResultSeen' }, $true))
$places = foreach ($mark in $resultMarks) {
  $owner = $mark.Parent
  while ($owner -and $owner -isnot [System.Management.Automation.Language.FunctionDefinitionAst]) { $owner = $owner.Parent }
  $siblings = @($mark.Parent.Statements); $index = [array]::IndexOf($siblings, $mark)
  # 앞 문장의 첫머리부터 견줍니다 - 대기를 예외를 삼키는 try 로 감싸면 결과 화면을 못 본 판에도 표시가 섭니다
  $before = $(if ($index -gt 0 -and $siblings[$index - 1].Extent.Text -match '^\$\w+ = Wait-ForResultScreen -Game ') { '결과 화면 대기 바로 뒤' } else { '-' })
  "$(if ($owner) { $owner.Name } else { '함수 밖' }) $($mark.Right.Extent.Text) $before"
}
Check-Equal 'D1 결과 화면 표시: 선언 하나 · 세우는 곳 둘(결과 화면 대기 바로 다음 문장)' ($places -join ' / ') `
  '함수 밖 $false - / Invoke-NormalDungeonCycle $true 결과 화면 대기 바로 뒤 / Invoke-HuntingGroundCycle $true 결과 화면 대기 바로 뒤'
$waitCalls = @($workerAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Wait-ForResultScreen' }, $true))
Check-Equal 'D2 결과 화면 대기를 부르는 곳도 둘 (늘면 표시도 함께)' $waitCalls.Count 2
# '-GameOnly' 라는 글자가 아니라 무엇이든 붙여 부르는 곳을 셉니다: 5.1 은 '-Game $Game' 도 -GameOnly 로 받아, 그 고리에서 F9 정지가 죽고 참 · 거짓이 반환값에 섞입니다
$gameOnlyCalls = @($workerAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Test-SafeStopDuringCaptureFail' -and $n.CommandElements.Count -gt 1 }, $true))
$bottomBody = $mainTry.CatchClauses[0].Body.Extent
Check-Equal 'D3 무엇이든 붙여 부르는 곳은 최상위 catch 하나' "$($gameOnlyCalls.Count) · $(@($gameOnlyCalls | Where-Object { $_.Extent.StartOffset -gt $bottomBody.StartOffset -and $_.Extent.EndOffset -lt $bottomBody.EndOffset }).Count)" '1 · 1'

Get-ChildItem -LiteralPath $folder | ForEach-Object { [IO.File]::Delete($_.FullName) }
[IO.Directory]::Delete($folder)
if ($fails -eq 0) { '전부 통과' } else { "FAIL: $fails 건" }
exit $fails
