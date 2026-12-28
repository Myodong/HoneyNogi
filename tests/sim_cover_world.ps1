# 시험용 가짜 세계 - 다른 창이 게임을 덮고 걷히는 일과 사용자의 손을 시간에 맞춰 흉내 냅니다 (2026-12-27 신설 - '다른 창이 게임을 가릴 때 기다리기' 시험들이 함께 씀)
#
# 시계는 하나([HoneyNogiInput]::Now, ms)이고 Start-Sleep 이 앞으로 보냅니다. 정해 둔 일(Add-WorldEvent)은 그 시각을 지날 때 일어납니다.
# 워커의 입력 관측 · 기다리기 · 올리기 · 누르기 함수는 소스를 그대로 돌리고, 여기서는 그 함수들이 묻는 것만 답합니다: Windows 입력 시각 · 커서 · 앞 창 · 덮은 창 · 게임 프로세스.
# 올리기의 모형은 2026-12-27 에 진짜 창으로 본 것입니다:
#   앞 창이 아닐 때 SetForegroundWindow 를 부르면 앞 창이 되고 보통 창이 걷힘 / 이미 앞 창이면 그것으로는 안 올라오고 SetWindowPos 로 올라옴 / '늘 위' 창은 그대로 남음
# 게임 창은 옮기라는 대로 옮겨집니다. WindowLimited 를 켜면 화면보다 큰 크기를 다 안 받습니다 (저장 로그의 납작한 창: 작업 영역 1920x1008 에서 1908x1015)
# 창 함수는 진짜처럼 빈 창(0)을 물으면 거짓이고 옮기지도 않습니다. 화면 크기는 작업 영역(0x30)을 물을 때만 답합니다 - 워커가 엉뚱한 것을 물으면 드러나게 (2026-12-28)
#
# 쓰는 법: $workerPath 를 정하고 이 파일을 점소싱 → Import-WorkerFunctions 로 소스 함수를 올림 → 행마다 Reset-World.
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
public static class HoneyNogiInput {
  public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
  public struct POINT { public int X; public int Y; }
  public struct LASTINPUTINFO { public uint cbSize; public uint dwTime; }
  public static long Now = 0;                                // 지금 (ms)
  public static long TickCost = 0;                           // 시각을 한 번 물을 때 흐르는 시간 (보통 0)
  public static long LastInput = 0;                          // Windows 마지막 입력 시각 - 사람 것과 꿀비노기 것을 가리지 않음
  public static List<long[]> Hands = new List<long[]>();     // 손을 대고 있는 구간 { 처음, 끝, 간격 }
  public static List<string> Asked = new List<string>();     // 창에 부탁한 것 (restore / front / top) - PowerShell 쪽 Sync-World 가 들어줌
  public static List<string> Sent = new List<string>();      // 보낸 누르기 · 키 · 커서 · 창 맞춤
  public static List<long> MovedAt = new List<long>();       // 게임 창을 옮긴 때 (ms)
  public static int CursorX = 0;
  public static int CursorY = 0;
  public static int CursorSlip = 0;                          // 커서가 목표에서 벗어나는 만큼 (커서 미확인)
  public static bool CursorIsInput = false;                  // SetCursorPos 가 Windows 입력 시각을 바꾸는가 (원격 접속에서 관측 2026-09-25)
  public static bool Minimized = false;
  public static RECT Window;
  public static bool WindowReadable = true;                  // 창 좌표가 읽히는가
  public static bool WindowLimited = false;                  // 화면보다 큰 창을 다 안 받는가 (너비는 작업 영역 + 14, 높이는 + 7 까지)
  public static RECT Work = new RECT { Left = 0, Top = 0, Right = 1920, Bottom = 1040 };   // 작업 표시줄을 뺀 화면
  public static bool WorkReadable = true;                    // 그 크기가 읽히는가 (못 읽으면 화면 전체를 물음)
  public static int ScreenWidth = 1920;
  public static int ScreenHeight = 1080;
  public static uint GetTickCount() { Now += TickCost; return (uint)Now; }
  public static bool GetLastInputInfo(ref LASTINPUTINFO info) {
    long last = LastInput;
    foreach (long[] hand in Hands) {
      if (Now < hand[0]) { continue; }
      long at = Math.Min(Now, hand[1]);
      at = hand[0] + ((at - hand[0]) / hand[2]) * hand[2];
      if (at > last) { last = at; }
    }
    info.dwTime = (uint)last;
    return true;
  }
  public static bool GetCursorPos(ref POINT point) { point.X = CursorX; point.Y = CursorY; return true; }
  public static bool SetCursorPos(int x, int y) {
    CursorX = x + CursorSlip; CursorY = y;
    if (CursorIsInput) { LastInput = Now; }
    Sent.Add("커서 " + x + "," + y);
    return true;
  }
  public static void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extra) { LastInput = Now; Sent.Add(flags == 2 ? "누름" : "뗌"); }
  public static void keybd_event(byte key, byte scan, uint flags, UIntPtr extra) {
    LastInput = Now;
    if (key != 0x12) { Sent.Add((flags == 0 ? "키누름 " : "키뗌 ") + key); }   // ALT(0x12)는 올리기의 일부라 따로 적지 않음
  }
  public static bool IsIconic(IntPtr window) { return window != IntPtr.Zero && Minimized; }
  public static bool GetWindowRect(IntPtr window, ref RECT rect) {
    if (window == IntPtr.Zero || !WindowReadable) { return false; }
    rect = Window;
    if (Minimized) { rect.Left = -32000; rect.Top = -32000; rect.Right = -31840; rect.Bottom = -31972; }   // 최소화된 창은 실패 없이 화면 밖 160x28 로 나옴
    return true;
  }
  public static bool SystemParametersInfo(uint action, uint param, ref RECT rect, uint flags) { if (action != 0x30 || !WorkReadable) { return false; } rect = Work; return true; }
  public static int GetSystemMetrics(int index) { return index == 0 ? ScreenWidth : ScreenHeight; }
  public static bool MoveWindow(IntPtr window, int x, int y, int width, int height, bool repaint) {
    if (window == IntPtr.Zero) { return false; }
    int wide = WindowLimited ? Math.Min(width, Work.Right - Work.Left + 14) : width;
    int tall = WindowLimited ? Math.Min(height, Work.Bottom - Work.Top + 7) : height;
    Window.Left = x; Window.Top = y; Window.Right = x + wide; Window.Bottom = y + tall;
    Sent.Add("창맞춤 " + width + "x" + height + "@" + x + "," + y);
    MovedAt.Add(Now);
    return true;
  }
  public static bool ShowWindowAsync(IntPtr window, int command) { Asked.Add("restore"); return true; }
  public static bool SetForegroundWindow(IntPtr window) { Asked.Add("front"); return true; }
  public static bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int width, int height, uint flags) { Asked.Add("top " + after.ToInt64() + "/" + x + "," + y + "," + width + "," + height + "/0x" + flags.ToString("X")); return true; }
}
public class FakeStopwatch {
  private long start = 0;
  private long stopped = -1;
  public static FakeStopwatch StartNew() { FakeStopwatch clock = new FakeStopwatch(); clock.start = HoneyNogiInput.Now; return clock; }
  public void Stop() { if (stopped < 0) { stopped = HoneyNogiInput.Now; } }
  public TimeSpan Elapsed { get { return TimeSpan.FromMilliseconds((stopped < 0 ? HoneyNogiInput.Now : stopped) - start); } }
}
'@

# 가짜 게임: 함수들의 형식이 Process 라 이 프로세스에 창 핸들 · 꺼짐 · 새로 고침만 바꿔 끼웁니다. 창에 대한 나머지 답은 모두 아래 가짜가 합니다
$fakeGame = [System.Diagnostics.Process]::GetCurrentProcess()
$fakeGame | Add-Member -Force -MemberType ScriptMethod -Name Refresh -Value { }
$fakeGame | Add-Member -Force -MemberType ScriptProperty -Name HasExited -Value { [bool]$script:world.Gone }
$fakeGame | Add-Member -Force -MemberType ScriptProperty -Name MainWindowHandle -Value { if ($script:world.State -eq 2) { [IntPtr]::Zero } else { [IntPtr]4242 } }
$safeStopFlagPath = Join-Path ([IO.Path]::GetTempPath()) ('honeynogi_no_such_flag_{0}' -f $PID)

$script:workerFunctionTexts = $null   # 함수 이름 → 원문. 소스를 한 번만 훑어 둡니다 (이름마다 훑으면 이름 서른 개에 30초)
function Get-WorkerFunctionText {
  param([string]$Name)
  if ($null -eq $script:workerFunctionTexts) {
    $script:workerFunctionTexts = @{}
    $parseErrors = $null
    $tree = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$parseErrors)
    if (@($parseErrors).Count -gt 0) { throw "소스 파서 오류: $($parseErrors[0].Message)" }
    foreach ($node in $tree.FindAll({ param($item) $item -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
      if (-not $script:workerFunctionTexts.ContainsKey($node.Name)) { $script:workerFunctionTexts[$node.Name] = $node.Extent.Text }
    }
  }
  if (-not $script:workerFunctionTexts.ContainsKey($Name)) { throw "소스 함수를 찾지 못했습니다: $Name ($workerPath)" }
  return $script:workerFunctionTexts[$Name]
}
function Import-WorkerFunctions {
  # 소스 함수를 원문 그대로 올립니다. 바꾸는 것은 둘뿐입니다: 시계(Stopwatch)를 가짜로, exit 4 를 '멈춤 4' 라는 예외로. 바꾼 수를 돌려줘 부르는 쪽이 단언합니다
  # (안 바뀐 채 돌면 진짜 시계가 섞여 엉뚱하게 맞거나 시험이 통째로 끝나 버립니다). 부르는 쪽 스코프에 올려야 하므로 글을 돌려주고 부르는 쪽이 점소싱합니다
  param([string[]]$Names)
  $script:swappedClocks = 0
  $script:swappedExits = 0
  foreach ($name in $Names) {
    $text = Get-WorkerFunctionText -Name $name
    $script:swappedClocks += [regex]::Matches($text, '\[System\.Diagnostics\.Stopwatch\]::StartNew\(\)').Count
    $script:swappedExits += [regex]::Matches($text, '(?m)^\s*exit 4[ \t\r]*$').Count
    $text.Replace('[System.Diagnostics.Stopwatch]::StartNew()', '[FakeStopwatch]::StartNew()') -replace '(?m)^(\s*)exit 4[ \t\r]*$', '$1throw "멈춤 4"'
  }
}

# ── 세계의 상태 ──
$script:world = @{}
$script:agenda = @()
$script:worldLogs = @()
$script:worldEvents = @()     # 한 일을 차례대로 (올리기 등)
$script:raises = @()          # 게임을 올려 본 때 (초) - 물러난 부름은 안 셈
$script:worldStart = [long]100000000
$script:worldLimitSeconds = 4000   # 이보다 오래 돌면 끝없이 도는 것으로 보고 던짐

function Get-WorldSeconds { return [Math]::Round(([HoneyNogiInput]::Now - $script:worldStart) / 1000.0, 2) }
function New-WorldCover {
  # 덮은 창의 이름표 '종류넓이:프로그램' → 창. 종류 plain 보통 창(올리면 걷힘) / top '늘 위' 창 / sticky 늘 위는 아닌데 올려도 남는 창
  param([string]$Spec)
  if ($Spec -notmatch '^(plain|top|sticky)(\d+):(.*)$') { throw "모르는 창 이름표: $Spec" }
  return @{ Kind = $Matches[1]; Share = [double]$Matches[2] / 100.0; Program = $Matches[3]; Handle = [long]($script:world.NextHandle++); Topmost = ($Matches[1] -eq 'top') }
}
function Set-WorldCovers { param([string[]]$Specs = @()) $script:world.Covers = @($Specs | ForEach-Object { New-WorldCover $_ }) }
function Reset-World {
  # IdleSeconds 손을 뗀 지 몇 초인가 / NewWorker 이 워커가 입력을 아직 한 번도 안 봄 / State 0 보임 1 최소화 2 창 좌표 못 읽음 / Refocus 설정한 초 / RaiseWorks 올리기가 먹는가
  param([double]$IdleSeconds = 61, [switch]$NewWorker, [string[]]$Covers = @(), [switch]$Front, [int]$State = 0, [int]$Refocus = 60, [bool]$RaiseWorks = $true)
  [HoneyNogiInput]::Now = $script:worldStart
  [HoneyNogiInput]::TickCost = 0
  [HoneyNogiInput]::LastInput = $script:worldStart - [long]($IdleSeconds * 1000)
  [HoneyNogiInput]::Hands.Clear(); [HoneyNogiInput]::Asked.Clear(); [HoneyNogiInput]::Sent.Clear(); [HoneyNogiInput]::MovedAt.Clear()
  [HoneyNogiInput]::CursorX = 5; [HoneyNogiInput]::CursorY = 5; [HoneyNogiInput]::CursorSlip = 0; [HoneyNogiInput]::CursorIsInput = $false
  [HoneyNogiInput]::Minimized = ($State -eq 1)
  $windowRect = New-Object HoneyNogiInput+RECT
  $windowRect.Left = 100; $windowRect.Top = 50; $windowRect.Right = 1372; $windowRect.Bottom = 767   # 1272x717 창
  [HoneyNogiInput]::Window = $windowRect
  $workRect = New-Object HoneyNogiInput+RECT
  $workRect.Right = 1920; $workRect.Bottom = 1040
  [HoneyNogiInput]::Work = $workRect
  [HoneyNogiInput]::WindowReadable = $true; [HoneyNogiInput]::WorkReadable = $true; [HoneyNogiInput]::WindowLimited = $false
  [HoneyNogiInput]::ScreenWidth = 1920; [HoneyNogiInput]::ScreenHeight = 1080
  $script:world = @{ State = $State; Front = [bool]$Front; Covers = @(); NextHandle = [long]700; RaiseWorks = $RaiseWorks; Gone = $false; BeforeFocus = @(); AfterFocus = @(); CursorAway = $false }
  Set-WorldCovers $Covers
  $script:agenda = @(); $script:worldLogs = @(); $script:worldEvents = @(); $script:raises = @(); $script:parks = 0; $script:onPark = @()
  # 워커의 변수 - 장부와 번호는 0 이 아닌 서로 다른 값에서 시작합니다 (0 을 기준으로 잡거나 둘을 섞어 견준 잘못이 드러나게)
  $script:userYieldTotalMs = [double]5000; $script:userTouchTotalMs = [double]2000; $script:windowFitTotalMs = [double]700
  $script:captureFailSerial = 7; $script:captureLossSerial = 3
  $script:enterSentTouchMs = [double]2000   # 방금 '입장하기' 를 누른 것으로 둠 (손댐 장부의 처음 값과 같음)
  $script:coveredInputTick = [uint32]12345   # 앞의 기다림이 남긴 값 - 이번 기다림이 새로 적어야 함
  $script:windowStationName = $null; $script:windowFitPending = $false   # 본체로 넘어온 뒤의 창 맞춤 - 접속 이름이 없음이면 늘 꺼져 있음 (켜는 것은 부르는 시험이)
  $script:entryWaitBaseMs = [double]-1; $script:runEndedBeforeEntry = $false   # 이번 입장에서 아직 안 누름 · 입장을 못 본 채 판이 끝난 것이 아님
  $script:lastClearPromptText = ''; $script:lastClearPromptSerial = -1
  $script:screenCaptureFailing = $false; $script:captureFailingSince = $null; $script:gameWindowMissingSince = $null
  $script:coverSurvivors = @{}; $script:coverSmallNoticed = $false; $script:coverWaitSuspended = $false; $script:coverConfirmWindow = $false; $script:clickHoldAfterWait = $false
  $script:lastFocusOutcome = 'POISON'; $script:focusWarnActive = $false; $script:focusWarnSuppressed = 0; $script:keyVerifyWarnActive = $false; $script:cursorFailureStreak = 0
  $script:lastClickPerformed = $true; $script:lastClickSkipReason = 'POISON'; $script:lastClickSkipDetail = 'POISON'
  $script:lastKeyPerformed = $true; $script:lastKeySkipReason = 'POISON'; $script:lastKeySkipDetail = 'POISON'
  $script:lastYieldClickNoticeTick = [uint32]0; $script:lastAbsorbedInputTick = [uint32]0; $script:lastUserInputKind = ''; $script:lastObservedCursor = @{ X = 5; Y = 5 }
  $script:refocusIdleSeconds = $Refocus
  $script:lastSelfInputTick = [uint32]0; $script:lastUserInputTick = [uint32]0; $script:lastSeenInputTick = [uint32]0; $script:userInputConfirmedTick = [uint32]0; $script:startInputTick = [uint32]0
  if (-not $NewWorker) {
    # 한참 돌던 워커: 마지막 사용자 입력을 이미 보고 확정해 둔 상태 (우리 입력은 그보다 훨씬 전)
    $script:lastSelfInputTick = [uint32]([HoneyNogiInput]::LastInput - 600000)
    foreach ($name in 'lastUserInputTick', 'lastSeenInputTick', 'userInputConfirmedTick') { Set-Variable -Scope Script -Name $name -Value ([uint32][HoneyNogiInput]::LastInput) }
  }
  $script:gameProcess = $fakeGame
}

function Add-WorldEvent {
  # 시작한 때부터 At 초에 일어날 일. -Touch 는 그때 사용자가 한 번 손을 댄 것 (글쇠 · 누르기)
  param([double]$At, [scriptblock]$Do = { }, [switch]$Touch)
  $script:agenda = @($script:agenda + @{ At = $script:worldStart + [long][Math]::Round($At * 1000); Do = $Do; Touch = [bool]$Touch } | Sort-Object { $_.At })
}
function Add-Hands { param([double]$From, [double]$To, [int]$StepMs = 200) [HoneyNogiInput]::Hands.Add([long[]]@(($script:worldStart + [long]($From * 1000)), ($script:worldStart + [long]($To * 1000)), $StepMs)) }   # 그동안 줄곧 손을 댐
function Send-UserTouch { [HoneyNogiInput]::LastInput = [HoneyNogiInput]::Now }
function Open-UserWindow { param([string]$Spec = 'plain100:chrome') $script:world.Covers = @($script:world.Covers) + (New-WorldCover $Spec); $script:world.Front = $false }   # 사용자가 다른 창을 게임 위에 띄움
function Close-Covers { $script:world.Covers = @() }
function Set-GameFront { $script:world.Front = $true; $script:world.Covers = @($script:world.Covers | Where-Object { $_.Kind -ne 'plain' }) }   # 사용자가 게임을 눌러 앞으로 가져옴

function Sync-World {
  # 창에 부탁한 것을 들어줍니다 (머리의 '올리기의 모형')
  if ([HoneyNogiInput]::Asked.Count -eq 0) { return }
  $asked = @([HoneyNogiInput]::Asked)
  [HoneyNogiInput]::Asked.Clear()
  foreach ($ask in $asked) {
    if ($ask -like 'top*') { $script:worldEvents += $ask }
    if (-not $script:world.RaiseWorks -or $script:world.State -ge 2) { continue }
    if ($ask -eq 'restore') { if ($script:world.State -eq 1) { $script:world.State = 0; [HoneyNogiInput]::Minimized = $false } }
    elseif ($ask -eq 'front') { if (-not $script:world.Front) { Set-GameFront } }
    elseif ($script:world.Front) { Set-GameFront }
  }
}
function Start-Sleep {
  param([int]$Seconds, [int]$Milliseconds)
  Sync-World
  $until = [HoneyNogiInput]::Now + [long]$Seconds * 1000 + $Milliseconds
  while ($script:agenda.Count -gt 0 -and $script:agenda[0].At -le $until) {
    $item = $script:agenda[0]
    $script:agenda = @($script:agenda | Select-Object -Skip 1)
    [HoneyNogiInput]::Now = [Math]::Max([HoneyNogiInput]::Now, $item.At)
    if ($item.Touch) { Send-UserTouch }
    . $item.Do
  }
  [HoneyNogiInput]::Now = $until
  if ($until - $script:worldStart -gt $script:worldLimitSeconds * 1000) { throw '끝없이 돎' }
}

# ── 소스 함수들이 묻는 것 ──
function Get-Date { return ([datetime]'2026-01-01').AddMilliseconds([HoneyNogiInput]::Now - $script:worldStart) }
function Write-RunLog { param([string]$Message) $script:worldLogs += $Message }
function Write-UserInputDiag { param($Branch, $Now, $Candidate, $RecheckDw1, $RecheckDw2) }
function Test-GameForeground { param($Game) Sync-World; return ([bool]$script:world.Front -and $script:world.State -eq 0) }
function Get-Process { param([int]$Id) if ($Id -lt 900 -or -not $script:worldPrograms.ContainsKey($Id)) { throw "프로세스 없음: $Id" }; return [pscustomobject]@{ ProcessName = $script:worldPrograms[$Id] } }
$script:worldPrograms = @{}
function Get-GameCoverFacts {
  # 진짜와 같은 칸을 돌려줍니다. 넓이는 덮은 창이 모두 '남는 창' 일 때만 셉니다 (아니면 빈 값)
  param($Game)
  Sync-World
  if ($script:world.State -ne 0) { return @{ State = [int]$script:world.State; GameIsForeground = $false; Others = @(); Share = $null } }
  $others = @(foreach ($cover in @($script:world.Covers)) {
      $programId = 900 + [int]($cover.Handle % 100)
      if ($cover.Program) { $script:worldPrograms[$programId] = [string]$cover.Program } else { $script:worldPrograms.Remove($programId) }
      @{ Handle = [long]$cover.Handle; Topmost = [bool]$cover.Topmost; ProcessId = $programId }
    })
  $share = $null
  if ($others.Count -gt 0 -and @($others | Where-Object { -not (Test-CoverWindowStays -Window $_) }).Count -eq 0) {
    $share = [double](@($script:world.Covers | ForEach-Object { $_.Share }) | Measure-Object -Sum).Sum
  }
  return @{ State = 0; GameIsForeground = [bool]$script:world.Front; Others = $others; Share = $share }
}

$script:parks = 0; $script:onPark = @()   # 커서를 치운 수 · 치우는 바로 그때 한 번 일어날 일
function Move-CursorOutsideGame {
  # 커서 치우기: 진짜처럼 커서가 게임 위에 있고 손을 대고 있으면 멈출 때까지 기다립니다 (world.CursorAway = 커서가 게임 밖). 기다렸으면 장부에도 진짜처럼 둘 다 적습니다
  param($Game)
  $script:parks++
  $moments = @($script:onPark); $script:onPark = @()
  foreach ($moment in $moments) { . $moment }
  $yieldFrom = $null
  while (-not $script:world.CursorAway -and (Test-UserRecentlyActive)) { if ($null -eq $yieldFrom) { $yieldFrom = [HoneyNogiInput]::Now }; Start-Sleep -Milliseconds 500 }
  if ($null -ne $yieldFrom) { $script:userYieldTotalMs += [HoneyNogiInput]::Now - $yieldFrom; $script:userTouchTotalMs += [HoneyNogiInput]::Now - $yieldFrom }
}

# 화면은 이름 하나로 봅니다. 읽는 함수의 가짜는 Read-World 로 지금 화면의 이름을 받아 그 화면에서 읽힐 글을 돌려줍니다 ($Game 은 부른 쪽의 것)
function Read-World {
  # 화면 한 번 읽기 (진짜 읽는 입구처럼): 그 읽기에서 정해 둔 일이 있으면 일어나고, 가려졌으면 걷힌 뒤 다시 읽은 화면의 이름을 돌려줌. 'lost' = 그 읽기에서 화면이 안 찍힘
  # (진짜처럼 두 번호가 오르고 '안 찍히는 중' 표시가 섬. 표시는 다음 읽기가 찍히면 풀림)
  param([string]$Name)
  $script:readCounts[$Name] = 1 + [int]$script:readCounts[$Name]
  $moment = $script:readMoments["$Name$($script:readCounts[$Name])"]
  if ($moment -is [scriptblock]) { . $moment }
  if ($moment -eq 'lost') {
    $script:captureFailSerial++; $script:captureLossSerial++
    if (-not $script:screenCaptureFailing) { $script:captureFailingSince = Get-Date }
    $script:screenCaptureFailing = $true
    return 'lost'
  }
  if ($script:captureFailingSince) { $script:screenCaptureFailing = $false; $script:captureFailingSince = $null }
  $seen = $(if (@($script:world.Covers).Count -gt 0) { '덮은 창' } else { $script:screenName })
  if (Wait-GameUncoveredForRead -Game $Game) { return $script:screenName }
  return $seen
}
function Test-CaptureRecovered { param($Game) [void](Read-World '탐침'); return (-not $script:screenCaptureFailing) }   # 복구 탐침도 읽기 한 번
function Set-Reads { param([string]$Screen, [hashtable]$Moments = @{}) $script:screenName = $Screen; $script:readCounts = @{}; $script:readMoments = $Moments }
function Add-Cover {
  # 지금 창 하나가 게임을 덮고, Seconds 뒤 걷히면서 화면이 After 로 바뀌어 있음 (사람의 손은 없음)
  param([double]$Seconds, [string]$After)
  Open-UserWindow 'plain100:chrome'
  $script:afterCover = $After
  Add-WorldEvent -At ((Get-WorldSeconds) + $Seconds) -Do { Close-Covers; $script:screenName = $script:afterCover }
}

# 올린 때를 적으려고 소스의 올리기(Focus-Game)를 한 겹 감쌉니다 - 소스 함수를 올린 뒤 부르는 쪽에서 점소싱(. $wrapFocus). 부르기 바로 앞과 돌아온 바로 뒤에 한 번 일어날 일도 여기서
$wrapFocus = {
  ${function:Invoke-RealFocus} = ${function:Focus-Game}
  function Focus-Game {
    param($Game, [switch]$Force)
    $moments = @($script:world.BeforeFocus); $script:world.BeforeFocus = @()   # 먼저 비움 - 그때 일어난 일이 다음 부름에 일어날 일을 새로 정할 수 있게
    foreach ($moment in $moments) { . $moment }
    $raisedAt = Get-WorldSeconds
    Invoke-RealFocus -Game $Game -Force:$Force
    if (@('ok', 'failed') -contains $script:lastFocusOutcome) { $script:raises += $raisedAt }
    $moments = @($script:world.AfterFocus); $script:world.AfterFocus = @()
    foreach ($moment in $moments) { . $moment }
  }
}

# 함께 쓰는 소스 함수 (입력 관측 · 판정 · 기다리기 · 올리기). 시험마다 여기에 자기 것을 더합니다
$coverWorldFunctions = @('Get-TickElapsedMilliseconds', 'Get-TickDeltaMilliseconds', 'Get-LastInputTick', 'Update-UserInputObservation', 'Update-ObservedCursor', 'Register-SelfInput',
  'Test-UserInputContinuing', 'Test-UserInputBurstEnded', 'Test-UserInputNearSelfInput', 'Test-UserRecentlyActive',
  'Test-CoverWindowStays', 'Resolve-GameCoverState', 'Get-GameCoverState', 'Test-GameCovered', 'Get-RepeatWarnAction', 'Get-KoreanObjectParticle', 'Test-SafeStopDuringCaptureFail',
  'Get-UserHandsOffSeconds', 'Get-CoverHandsOffSeconds', 'Get-RaiseIdleSeconds', 'Test-CoverUnseen', 'Get-CoverProgramName', 'Get-CoverSubject', 'Get-WaitTimeText', 'Wait-GameUsable', 'Wait-UserYieldEnd', 'Wait-GameUncoveredForRead')

function Format-Seconds { param([double]$Ms) return [Math]::Round($Ms / 1000.0, 2) }
function Get-RaiseText { return ('올림 [{0}]' -f ($script:raises -join ', ')) }
function Get-LedgerText { return ('총 {0} · 손댐 {1}' -f (Format-Seconds ($script:userYieldTotalMs - 5000)), (Format-Seconds ($script:userTouchTotalMs - 2000))) }
function Get-LogText { if ($script:worldLogs.Count -eq 0) { return '(로그 없음)' }; return ($script:worldLogs -join ' ⏎ ') }
