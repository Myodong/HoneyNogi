# 어시스트 스위치 · 자동사냥 버튼 알아보기 진리표 (2026-07-28 만듦 · 2026-12-20 다시 씀)
#
# 제보 12-20: 1908 창 어비스에서 '어시스트 자동 켜기' 를 켜 두었는데 게임에서는 어시스트가 안 된 것 같다고 했고, 그 판 로그에는 두 감시의 줄이 하나도 없었습니다.
# 두 감시가 1272 창에서 잰 점을 창 크기 비율로 늘려 봐서, 큰 창에서는 스위치보다 30px 넘게 위를 보고 늘 '모름' 이었습니다. 게임은 이 묶음을 안쪽 화면의
# 오른쪽 아래 모서리에 붙이고 배율로만 키웁니다. 이제 배율을 훑어 모양으로 찾습니다.
# 그 전 시험은 색 세 개의 진리표와 1272 그림만 봐서 큰 창에서 늘 '모름' 인 것을 잡지 못했습니다.
#
#   §1 그려 만든 창 - 늘 실행. 모양의 크기 · 자리는 실제 그림에서 잰 값을 리터럴로 적었습니다 (소스 상수로 그리면 상수가 틀려도 함께 틀림)
#   §2 점 하나씩 어긋난 모양 - 늘 실행. 색 문턱과 '몇 곳이 맞아야 하는지'
#   §3 꺼짐 · 켜짐 합치기, 훑는 배율 목록
#   §4 저장된 그림 재생 - 개발 PC. 워커의 공용 캡처 원문에서 화면을 뜨는 한 줄만 그림 읽기로 바꿔, 실제 GDI+ 확대를 거친 그림으로 판정합니다. 폴더가 없으면 SKIP, 폴더가 있는데 그림이 없으면 FAIL
#   §5 던전 · 심층 폴더 그림 훑기 - '꺼짐' 은 키를 누르는 조건이라 알고 있는 진짜 꺼짐 말고는 0 이어야 합니다
#   §6 화면을 못 뜬 때 - 'unknown' + 공용 실패 등록 (규칙 15). 던지지 않고 비트맵을 남기지 않습니다
#   §7 '어시스트 스위치를 1분쯤 찾지 못함' 안내 - 선언 줄과 감시 덩어리를 소스 그대로 돌립니다
#   §8 [진단] 한 줄 / §9 배선
# 클리어 대기 루프 안에서 감시의 판독이 실패한 회전은 test_unplayable_screen_stop 의 C9 행이 봅니다.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
Add-Type -AssemblyName System.Drawing
$fails = 0
function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -ceq "$Expect") { "OK   {0}: {1}" -f $Name, $Actual }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $Actual, $Expect; $script:fails++ }
}

# ── 준비: 창 API 대역. 이름과 모양은 워커의 시작 Add-Type 과 같습니다 ──
Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public struct POINT { public int X; public int Y; }
  public static RECT WindowRect;
  public static RECT ClientRect;
  public static POINT ClientOrigin;
  public static bool WindowRectOk = true;
  public static bool ClientRectOk = true;
  public static bool ClientOriginOk = true;
  public static bool Iconic = false;
  public static uint Dpi = 96;
  public static bool IsIconic(IntPtr handle) { return Iconic; }
  public static bool GetWindowRect(IntPtr handle, out RECT rect) { rect = WindowRect; return WindowRectOk; }
  public static bool GetClientRect(IntPtr handle, out RECT rect) { rect = ClientRect; return ClientRectOk; }
  public static bool ClientToScreen(IntPtr handle, ref POINT point) { point.X += ClientOrigin.X; point.Y += ClientOrigin.Y; return ClientOriginOk; }   // 실제 API 처럼 넘겨받은 점에 더합니다
  public static uint GetDpiForWindow(IntPtr handle) { return Dpi; }
}
'@

# ── 준비: 워커 원문에서 상수와 함수를 뽑습니다 (사본 금지) ──
$workerText = [IO.File]::ReadAllText($workerPath)
$workerTokens = $null; $workerParseErrors = $null
$workerAst = [System.Management.Automation.Language.Parser]::ParseInput($workerText, [ref]$workerTokens, [ref]$workerParseErrors)
if ($workerParseErrors.Count -gt 0) { "FAIL 워커 파싱 오류 $($workerParseErrors.Count)건 - 첫 오류: $($workerParseErrors[0].Message)"; exit 1 }
$functionAsts = @{}
foreach ($statement in $workerAst.EndBlock.Statements) {
  if ($statement -is [System.Management.Automation.Language.FunctionDefinitionAst]) { $functionAsts[$statement.Name] = $statement }
}
function Get-WorkerFunctionText {
  param([string]$Name)
  if (-not $functionAsts.ContainsKey($Name)) { throw "워커 함수를 찾지 못했습니다: $Name" }
  return [string]$functionAsts[$Name].Extent.Text
}
$config = $null
function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }
function Get-ConfigInteger { param([object]$Root, [string[]]$Path, $Default, $Minimum, $Maximum) return $Default }
$hudConstantCount = 0
foreach ($statement in $workerAst.EndBlock.Statements) {
  if ($statement -isnot [System.Management.Automation.Language.AssignmentStatementAst]) { continue }
  if ($statement.Left.Extent.Text -cnotmatch '^\$(referenceWidth|referenceHeight|rgHudCorner|hud[A-Z]\w*|script:hudShapeLogged)$') { continue }
  $hudConstantCount++
  . ([scriptblock]::Create($statement.Extent.Text))
}
Assert-Case '준비: 워커 최상위에서 뽑은 상수 수 (기준 크기 2 + 판독 영역 1 + hud 15 + 로그 표 1)' $hudConstantCount 19

function Wait-GameUncoveredForRead { param($Game) return $false }   # 여기서는 안 가려진 게임만 - 가려진 때는 test_cover_read_entry
$captureText = Get-WorkerFunctionText 'Get-GameRegionCapture'
$captureHead = 'function Get-GameRegionCapture {'
$screenCopyText = '$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)'
function Get-ScreenCopyCalls {
  # 글 속에서 화면을 뜨는 실제 호출들 (주석에 적힌 이름은 세지 않고, 이름을 따옴표로 적은 호출은 셉니다)
  param([string]$Text)
  $copyTokens = $null; $copyErrors = $null
  $copyAst = [System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$copyTokens, [ref]$copyErrors)
  return $copyAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.InvokeMemberExpressionAst]) -and ($node.Member.Value -eq 'CopyFromScreen') }, $true)
}
$screenCopyCalls = @(Get-ScreenCopyCalls $captureText)
$captureShape = '{0}/{1}/{2}' -f [regex]::Matches($captureText, [regex]::Escape($captureHead)).Count, $screenCopyCalls.Count, @($screenCopyCalls | Where-Object { $_.Extent.Text -ceq $screenCopyText }).Count
Assert-Case '준비: 공용 캡처 원문에서 바꾸는 자리는 함수 머리 1곳 · 화면을 뜨는 호출 1곳 · 그 글이 아는 그대로' $captureShape '1/1/1'
if ($captureShape -cne '1/1/1') { exit 1 }   # 그대로 돌리면 시험이 실제 화면을 뜹니다
$copyExtent = $screenCopyCalls[0].Extent
$captureText = $captureText.Remove($copyExtent.StartOffset, $copyExtent.EndOffset - $copyExtent.StartOffset).Insert($copyExtent.StartOffset,
  'Copy-ReplayRegion -Graphics $sourceGraphics -Left $cropLeft -Top $cropTop -Width $cropWidth -Height $cropHeight')
$loadedTexts = @($captureText.Replace($captureHead, 'function Invoke-WorkerRegionCapture {'))
foreach ($functionName in @('Test-BlankCapture', 'Get-BitmapBgraBytes', 'Get-GameWindowShapeText', 'Get-HudCornerFrame', 'Get-HudScaleSteps', 'Test-HudPoints', 'Get-HudShapeResult',
    'Resolve-AssistSwitch', 'Resolve-AutoHuntButton', 'Write-HudShapeOnce', 'Get-AutoHuntState', 'Get-AssistState')) {
  $loadedTexts += Get-WorkerFunctionText $functionName
}
$screenCopyLeft = @(Get-ScreenCopyCalls ($loadedTexts -join "`n")).Count
Assert-Case '준비: 불러올 함수들에 화면을 뜨는 호출이 남지 않음' $screenCopyLeft 0
if ($screenCopyLeft -gt 0) { exit 1 }
foreach ($loadedText in $loadedTexts) { Invoke-Expression $loadedText }

# ── 준비: 모의는 화면 뜨기 · 실패 등록 · 로그 · 창 되살리기뿐입니다 ──
$fakeGame = [System.Diagnostics.Process]::GetCurrentProcess()
$script:replayWindow = $null          # 화면 대신 올린 창 그림
$script:screenCopyThrows = $false
$script:captureCalls = 0
$script:captureBitmaps = @()          # 마지막 캡처가 안에서 만든 그림들 (화면 조각 · 확대본)
$script:desktopAlive = $true          # 바탕화면이 그려지고 있는지 (거짓 = RDP 최소화처럼 렌더링이 멈춤)
$script:screenCaptureFailing = $false
$script:captureFailures = New-Object 'System.Collections.Generic.List[string]'
$script:captureSuccesses = 0
$script:logs = New-Object 'System.Collections.Generic.List[string]'
function Register-CaptureFailure { param([string]$GameWindowIssue = '') $script:captureFailures.Add($(if ($GameWindowIssue) { $GameWindowIssue } else { '화면' })); $script:screenCaptureFailing = $true }
function Register-CaptureSuccess { $script:captureSuccesses++; $script:screenCaptureFailing = $false }
function Test-DesktopRenderingAlive { return $script:desktopAlive }
function Invoke-AutoRefocus { param($Game) return $false }
function Write-RunLog { param([string]$Message) $script:logs.Add($Message) }
function Copy-ReplayRegion {
  # 화면 좌표를 창 그림의 자리로 옮겨 1:1 로 복사합니다 (보간 · 합성 없음)
  param($Graphics, [int]$Left, [int]$Top, [int]$Width, [int]$Height)
  # 부른 함수(공용 캡처)가 만든 그림 둘을 적어 둡니다 - 실패한 길에서도 남기지 않는지 봅니다
  $script:captureBitmaps = @(foreach ($bitmapName in 'sourceCapture', 'scaledCapture') { Get-Variable -Name $bitmapName -Scope 1 -ValueOnly -ErrorAction SilentlyContinue })
  if ($script:screenCopyThrows) { throw '화면을 뜨지 못함 (흉내)' }
  $Graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
  $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $sourceRectangle = New-Object System.Drawing.Rectangle(($Left - [HoneyNogiInput]::WindowRect.Left), ($Top - [HoneyNogiInput]::WindowRect.Top), $Width, $Height)
  $Graphics.DrawImage($script:replayWindow, (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)), $sourceRectangle, [System.Drawing.GraphicsUnit]::Pixel)
}
function Get-GameRegionCapture {
  # 워커 원문을 그대로 부르고 부른 횟수만 적어 둡니다
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale = 3, [switch]$BinaryWhiteText, [switch]$ThrowOnWindowRectFailure)
  $script:captureCalls++
  return (Invoke-WorkerRegionCapture -Game $Game -ReferenceX $ReferenceX -ReferenceY $ReferenceY -RegionWidth $RegionWidth -RegionHeight $RegionHeight -Scale $Scale `
      -BinaryWhiteText:$BinaryWhiteText -ThrowOnWindowRectFailure:$ThrowOnWindowRectFailure)
}
function Get-WindowBorder {
  # 실측 테두리: 100% 화면은 좌우 · 아래 8, 위 31 / 150% 화면은 좌우 · 아래 11, 위 45 (창 정보 로그).
  # 120 은 실제 창에 없는 모양입니다 - 네 쪽이 모두 달라, 왼쪽 두께를 오른쪽이나 아래 계산에 잘못 쓴 것이 여기서만 드러납니다
  param([int]$Dpi)
  if ($Dpi -eq 144) { return @{ Left = 11; Right = 11; Bottom = 11; Top = 45 } }
  if ($Dpi -eq 120) { return @{ Left = 3; Right = 19; Bottom = 12; Top = 31 } }
  return @{ Left = 8; Right = 8; Bottom = 8; Top = 31 }
}
function Set-ReplayWindow {
  # 창 원점을 0 이 아닌 곳에 둡니다 - 화면 좌표와 창 안 좌표를 섞어 쓰면 여기서 어긋납니다
  param([int]$Width, [int]$Height, [int]$Dpi = 96, [int]$Left = 310, [int]$Top = 45)
  $border = Get-WindowBorder -Dpi $Dpi
  $windowRect = New-Object HoneyNogiInput+RECT
  $windowRect.Left = $Left; $windowRect.Top = $Top; $windowRect.Right = $Left + $Width; $windowRect.Bottom = $Top + $Height
  $clientRect = New-Object HoneyNogiInput+RECT
  $clientRect.Right = $Width - $border.Left - $border.Right; $clientRect.Bottom = $Height - $border.Top - $border.Bottom
  $clientOrigin = New-Object HoneyNogiInput+POINT
  $clientOrigin.X = $Left + $border.Left; $clientOrigin.Y = $Top + $border.Top
  [HoneyNogiInput]::WindowRect = $windowRect; [HoneyNogiInput]::ClientRect = $clientRect; [HoneyNogiInput]::ClientOrigin = $clientOrigin
  [HoneyNogiInput]::Dpi = [uint32]$Dpi
  [HoneyNogiInput]::WindowRectOk = $true; [HoneyNogiInput]::ClientRectOk = $true; [HoneyNogiInput]::ClientOriginOk = $true; [HoneyNogiInput]::Iconic = $false
}
function Reset-ReplayState {
  $script:captureCalls = 0; $script:captureBitmaps = @(); $script:desktopAlive = $true; $script:screenCaptureFailing = $false; $script:captureFailures.Clear(); $script:captureSuccesses = 0
  $script:screenCopyThrows = $false; $script:logs.Clear()
}

# ── §1. 그려 만든 창 ──
function Add-DrawnCircle {
  param($Graphics, [double]$CenterX, [double]$CenterY, [double]$Radius, [int[]]$Color)
  $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($Color[0], $Color[1], $Color[2]))
  try { $Graphics.FillEllipse($brush, [float]($CenterX - $Radius), [float]($CenterY - $Radius), [float](2 * $Radius), [float](2 * $Radius)) } finally { $brush.Dispose() }
}
function New-DrawnWindow {
  # 창 한 장을 그립니다. 거리와 크기는 1272 창(100%)의 실제 그림에서 잰 px 이고 $Scale 배로 키웁니다. $Corner 는 묶음이 붙는 모서리를 옮겨 어긋난 창을 만듭니다
  param([int]$Width, [int]$Height, [int]$Dpi, [double]$Scale, [string]$Assist = '', [string]$Hunt = '', [double]$CornerShift = 0)
  $border = Get-WindowBorder -Dpi $Dpi
  $cornerX = $Width - $border.Right + $CornerShift; $cornerY = $Height - $border.Bottom + $CornerShift
  $bitmap = New-Object System.Drawing.Bitmap($Width, $Height)
  $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
  try {
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $graphics.Clear([System.Drawing.Color]::FromArgb(41, 35, 72))
    if ($Assist) {
      # 스위치: 막대 26x14(양 끝 둥글게), 흰 점 지름 9.6, 흰 점은 가운데에서 5.9 벗어남
      $barColor = @{ '꺼짐' = @(85, 93, 100); '분홍' = @(206, 64, 96); '초록' = @(13, 179, 118) }[$Assist]
      $side = $(if ($Assist -eq '꺼짐') { -1 } else { 1 })
      $centerX = $cornerX - 47.6 * $Scale; $centerY = $cornerY - 194.5 * $Scale
      $barPath = New-Object System.Drawing.Drawing2D.GraphicsPath
      $barBrush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($barColor[0], $barColor[1], $barColor[2]))
      try {
        $barHeight = [float](14 * $Scale); $barLeft = [float]($centerX - 13 * $Scale); $barTop = [float]($centerY - 7 * $Scale)
        $barPath.AddArc($barLeft, $barTop, $barHeight, $barHeight, 90, 180)
        $barPath.AddArc([float]($centerX + 13 * $Scale - $barHeight), $barTop, $barHeight, $barHeight, 270, 180)
        $barPath.CloseFigure()
        $graphics.FillPath($barBrush, $barPath)
      } finally { $barBrush.Dispose(); $barPath.Dispose() }
      Add-DrawnCircle -Graphics $graphics -CenterX ($centerX + $side * 5.9 * $Scale) -CenterY $centerY -Radius (4.8 * $Scale) -Color @(255, 255, 255)
    }
    if ($Hunt) {
      $centerX = $cornerX - 72.9 * $Scale; $centerY = $cornerY - 72.9 * $Scale
      if ($Hunt -ne '네모') {
        # 보라 나침반은 테두리와 속판의 색만 다릅니다 (2026-12-20 그림 112장의 가운데값)
        $rimColor = @(92, 184, 100); $plateColor = @(47, 39, 77)
        if ($Hunt -eq '보라 나침반') { $rimColor = @(243, 185, 255); $plateColor = @(113, 73, 169) }
        Add-DrawnCircle -Graphics $graphics -CenterX $centerX -CenterY $centerY -Radius (47.7 * $Scale) -Color $rimColor
        Add-DrawnCircle -Graphics $graphics -CenterX $centerX -CenterY $centerY -Radius (40.2 * $Scale) -Color $plateColor
        Add-DrawnCircle -Graphics $graphics -CenterX $centerX -CenterY $centerY -Radius (13.3 * $Scale) -Color @(255, 255, 255)
        Add-DrawnCircle -Graphics $graphics -CenterX $centerX -CenterY $centerY -Radius (5.3 * $Scale) -Color @(0, 0, 0)
      } else {
        Add-DrawnCircle -Graphics $graphics -CenterX $centerX -CenterY $centerY -Radius (47.7 * $Scale) -Color @(120, 218, 150)
        $stopBrush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(250, 250, 247))
        try { $graphics.FillRectangle($stopBrush, [float]($centerX - 19 * $Scale), [float]($centerY - 19 * $Scale), [float](38 * $Scale), [float](38 * $Scale)) } finally { $stopBrush.Dispose() }
      }
    }
  } finally { $graphics.Dispose() }
  return $bitmap
}
function Get-DrawnResult {
  # 그린 창을 화면 대신 올리고 두 상태 함수(끝까지)와 찾은 배율을 한 줄로 - 배율은 실제 값과 0.05 안이면 '맞음'
  param([int]$Width, [int]$Height, [int]$Dpi, [double]$Scale, [string]$Assist = '', [string]$Hunt = '', [double]$CornerShift = 0)
  $script:replayWindow = New-DrawnWindow -Width $Width -Height $Height -Dpi $Dpi -Scale $Scale -Assist $Assist -Hunt $Hunt -CornerShift $CornerShift
  try {
    Reset-ReplayState
    Set-ReplayWindow -Width $Width -Height $Height -Dpi $Dpi
    $assistState = Get-AssistState -Game $fakeGame
    $huntState = Get-AutoHuntState -Game $fakeGame
    $frame = Get-HudCornerFrame -Game $fakeGame
    $scaleNotes = foreach ($found in @((Resolve-AssistSwitch -Frame $frame), (Resolve-AutoHuntButton -Frame $frame))) {
      if ($found.State -eq 'unknown') { '-' } elseif ([Math]::Abs($found.Scale - $Scale) -le 0.05) { '맞음' } else { '어긋남 {0:0.000}' -f $found.Scale }
    }
    return ('스위치 {0} · 버튼 {1} · 배율 {2}' -f $assistState, $huntState, ($scaleNotes -join ','))
  } finally { $script:replayWindow.Dispose(); $script:replayWindow = $null }
}
# 창 크기 · 배율은 실측입니다 (1272 의 0.797 은 다른 PC 의 창 · 1908 의 1.524 는 1272 창을 늘려 그리는 배치). 1024 창만 계산값입니다 - 그 크기로 저장된 그림은 모두 스위치가 없는 화면입니다
foreach ($windowRow in @(
    @{ Width = 1272; Height = 717; Dpi = 96; Scale = 0.797 }, @{ Width = 1272; Height = 717; Dpi = 144; Scale = 0.975 }, @{ Width = 1272; Height = 717; Dpi = 96; Scale = 1.0 }, @{ Width = 1024; Height = 577; Dpi = 96; Scale = 0.797 },
    @{ Width = 1908; Height = 1076; Dpi = 144; Scale = 1.352 }, @{ Width = 1908; Height = 1076; Dpi = 96; Scale = 1.373 }, @{ Width = 1908; Height = 1076; Dpi = 96; Scale = 1.524 })) {
  $windowText = '{0}x{1} · DPI {2} · 배율 {3}{4}' -f $windowRow.Width, $windowRow.Height, $windowRow.Dpi, $windowRow.Scale, $(if ($windowRow.Width -eq 1024) { '(계산값)' })
  Assert-Case "§1 $windowText 꺼진 스위치 · 나침반" (Get-DrawnResult @windowRow -Assist '꺼짐' -Hunt '나침반') '스위치 off · 버튼 off · 배율 맞음,맞음'
  Assert-Case "§1 $windowText 분홍 스위치 · 보라 나침반" (Get-DrawnResult @windowRow -Assist '분홍' -Hunt '보라 나침반') '스위치 on · 버튼 off · 배율 맞음,맞음'
  Assert-Case "§1 $windowText 분홍 스위치 · 정지 네모" (Get-DrawnResult @windowRow -Assist '분홍' -Hunt '네모') '스위치 on · 버튼 on · 배율 맞음,맞음'
  Assert-Case "§1 $windowText 초록 스위치 · 버튼 없음" (Get-DrawnResult @windowRow -Assist '초록') '스위치 on · 버튼 unknown · 배율 맞음,-'
}
$bigWindow = @{ Width = 1908; Height = 1076; Dpi = 96; Scale = 1.373 }
$smallWindow = @{ Width = 1272; Height = 717; Dpi = 96; Scale = 1.0 }
Assert-Case '§1 아무것도 없는 창 → 둘 다 모름' (Get-DrawnResult @bigWindow) '스위치 unknown · 버튼 unknown · 배율 -,-'
Assert-Case '§1 네 테두리의 두께가 모두 다른 창 (모서리를 오른쪽 · 아래에서 재는지)' (Get-DrawnResult -Width 1908 -Height 1076 -Dpi 120 -Scale 1.373 -Assist '꺼짐' -Hunt '나침반') '스위치 off · 버튼 off · 배율 맞음,맞음'
foreach ($shiftedWindow in @($bigWindow, $smallWindow)) {
  # 버튼은 가로 · 세로 거리가 같아(72.9) 대각선으로 어긋나면 배율이 그만큼 흡수합니다. 그래서 어긋남은 스위치로 봅니다
  Assert-Case ('§1 {0} 창: 묶음이 모서리에서 8px 안쪽 (테두리를 빼지 않고 잰 꼴) → 스위치 모름' -f $shiftedWindow.Width) `
    (Get-DrawnResult @shiftedWindow -Assist '꺼짐' -CornerShift -8) '스위치 unknown · 버튼 unknown · 배율 -,-'
  Assert-Case ('§1 {0} 창: 1px 어긋난 것은 견딤' -f $shiftedWindow.Width) `
    (Get-DrawnResult @shiftedWindow -Assist '꺼짐' -Hunt '나침반' -CornerShift -1) '스위치 off · 버튼 off · 배율 맞음,맞음'
}
$tooSmall = $bigWindow.Clone(); $tooSmall.Scale = 0.95
$tooLarge = $bigWindow.Clone(); $tooLarge.Scale = 1.85
Assert-Case '§1 훑는 범위보다 작은 배율 0.95 → 모름' (Get-DrawnResult @tooSmall -Assist '꺼짐' -Hunt '나침반') '스위치 unknown · 버튼 unknown · 배율 -,-'
Assert-Case '§1 훑는 범위보다 큰 배율 1.85 → 모름' (Get-DrawnResult @tooLarge -Assist '꺼짐' -Hunt '나침반') '스위치 unknown · 버튼 unknown · 배율 -,-'
# 900x500 보다 작은 창은 화면을 뜨지도 실패로 세지도 않습니다 (픽셀 판독 Get-ScaledScreenPoint 와 같은 한도). 852x480 · 848x478 은 클리어 대기 도중 RDP 가
# 끊겨 본체 화면으로 넘어가며 실제로 준 크기입니다 (2026-12-02 · 12-04). 좁은 창에서는 버튼 왼쪽이 판독 영역 밖이라 스위치만 봅니다
foreach ($limitRow in @(
    @{ Width = 900; Height = 717; Scale = 1.0; Expect = 'off · 캡처 1' }, @{ Width = 899; Height = 717; Scale = 1.0; Expect = 'unknown · 캡처 0' },
    @{ Width = 1272; Height = 500; Scale = 0.65; Expect = 'off · 캡처 1' }, @{ Width = 1272; Height = 499; Scale = 0.65; Expect = 'unknown · 캡처 0' },
    @{ Width = 852; Height = 480; Scale = 0.65; Expect = 'unknown · 캡처 0' }, @{ Width = 848; Height = 478; Scale = 0.65; Expect = 'unknown · 캡처 0' })) {
  $script:replayWindow = New-DrawnWindow -Width $limitRow.Width -Height $limitRow.Height -Dpi 96 -Scale $limitRow.Scale -Assist '꺼짐'
  try {
    Reset-ReplayState
    Set-ReplayWindow -Width $limitRow.Width -Height $limitRow.Height -Dpi 96
    $limitState = Get-AssistState -Game $fakeGame
    Assert-Case ('§1 꺼진 스위치가 있는 {0}x{1} 창 (900x500 부터 봄)' -f $limitRow.Width, $limitRow.Height) ('{0} · 캡처 {1} · 실패 등록 {2}' -f $limitState, $script:captureCalls, $script:captureFailures.Count) ('{0} · 실패 등록 0' -f $limitRow.Expect)
  } finally { $script:replayWindow.Dispose(); $script:replayWindow = $null }
}

# ── §2. 점 하나씩 어긋난 모양 ──
# 확대 그림을 손으로 칠합니다. 점의 자리는 소스 상수를 씁니다 - 자리가 맞는지는 §1 과 §4 가 보고, 여기는 색 문턱과 '몇 곳' 만 봅니다
$pointScale = @(Get-HudScaleSteps -ClientHeight 678)[64]   # 실제로 훑는 배율 가운데 하나 (0.998)
$pointBackground = New-Object byte[] (300 * 4 * 500)
for ($byteIndex = 0; $byteIndex -lt $pointBackground.Length; $byteIndex += 4) {
  $pointBackground[$byteIndex] = 110; $pointBackground[$byteIndex + 1] = 90; $pointBackground[$byteIndex + 2] = 30; $pointBackground[$byteIndex + 3] = 255   # 어느 색 조건에도 안 드는 파랑 - 밝음(120 넘음)도 검은색(100 아래)도 아님
}
function New-PointFrame {
  return [pscustomobject]@{ Bytes = [byte[]]$pointBackground.Clone(); Stride = 1200; Width = 300; Height = 500; CornerX = 140.0; CornerY = 240.0; RatioX = 2.0; RatioY = 2.0; ClientHeight = 678 }
}
function Set-FramePoints {
  # 점마다 3x3 칸을 칠합니다. $Odd 는 '몇 번째 점 = 다른 색' (0 부터)
  param($Frame, [double]$CenterX, [double]$CenterY, $Points, [int[]]$Color, [hashtable]$Odd = @{})
  for ($pointIndex = 0; $pointIndex -lt $Points.Count; $pointIndex++) {
    $paint = $(if ($Odd.ContainsKey($pointIndex)) { $Odd[$pointIndex] } else { $Color })
    $cellX = [int][Math]::Round(($CenterX + $Points[$pointIndex][0] * $pointScale) * 2); $cellY = [int][Math]::Round(($CenterY + $Points[$pointIndex][1] * $pointScale) * 2)
    foreach ($offsetY in -1, 0, 1) {
      foreach ($offsetX in -1, 0, 1) {
        $byteIndex = ($cellY + $offsetY) * 1200 + ($cellX + $offsetX) * 4
        $Frame.Bytes[$byteIndex] = $paint[2]; $Frame.Bytes[$byteIndex + 1] = $paint[1]; $Frame.Bytes[$byteIndex + 2] = $paint[0]
      }
    }
  }
}
function Get-AssistPointState {
  # 흰 점 다섯 곳과 막대 여덟 곳을 칠하고 스위치 상태를 봅니다
  param([string]$Side = '왼쪽', [int[]]$Knob = @(255, 255, 255), [int[]]$Bar = @(85, 93, 100), [hashtable]$OddKnob = @{}, [hashtable]$OddBar = @{})
  $frame = New-PointFrame
  $centerX = 140 - $hudAssistOffset[0] * $pointScale; $centerY = 240 - $hudAssistOffset[1] * $pointScale
  $knobSide = $(if ($Side -eq '왼쪽') { -1 } else { 1 })
  Set-FramePoints -Frame $frame -CenterX ($centerX + $knobSide * $hudKnobShift * $pointScale) -CenterY $centerY -Points $hudKnobPoints -Color $Knob -Odd $OddKnob
  Set-FramePoints -Frame $frame -CenterX $centerX -CenterY $centerY -Points $(if ($Side -eq '왼쪽') { $hudBarRightPoints } else { $hudBarLeftPoints }) -Color $Bar -Odd $OddBar
  return (Resolve-AssistSwitch -Frame $frame).State
}
function Get-HuntPointState {
  # 나침반 또는 정지 네모의 점을 칠하고 버튼 상태를 봅니다
  param([string]$Shape = '나침반', [int[]]$Rim = @(92, 184, 100), [hashtable]$OddDot = @{}, [hashtable]$OddRing = @{}, [hashtable]$OddStop = @{}, [hashtable]$OddStopRim = @{}, [hashtable]$OddOuter = @{})
  $frame = New-PointFrame
  $centerX = 140 - $hudHuntOffset[0] * $pointScale; $centerY = 240 - $hudHuntOffset[1] * $pointScale
  Set-FramePoints -Frame $frame -CenterX $centerX -CenterY $centerY -Points $hudOuterRimPoints -Color $Rim -Odd $OddOuter
  if ($Shape -eq '나침반') {
    Set-FramePoints -Frame $frame -CenterX $centerX -CenterY $centerY -Points $hudDotRingPoints -Color @(255, 255, 255) -Odd $OddRing
    Set-FramePoints -Frame $frame -CenterX $centerX -CenterY $centerY -Points $hudDotPoints -Color @(0, 0, 0) -Odd $OddDot
  } else {
    Set-FramePoints -Frame $frame -CenterX $centerX -CenterY $centerY -Points $hudStopPoints -Color @(250, 250, 247) -Odd $OddStop
    Set-FramePoints -Frame $frame -CenterX $centerX -CenterY $centerY -Points $hudStopRimPoints -Color $Rim -Odd $OddStopRim
  }
  return (Resolve-AutoHuntButton -Frame $frame).State
}
$white = @(255, 255, 255); $other = @(30, 90, 110)   # 바탕과 같은 색
Assert-Case '§2 스위치 꺼짐: 실측색 (85,93,100)' (Get-AssistPointState) 'off'
Assert-Case '§2 스위치 켜짐: 분홍 실측색 (206,64,96)' (Get-AssistPointState -Side '오른쪽' -Bar @(206, 64, 96)) 'on'
Assert-Case '§2 스위치 켜짐: 초록 실측색 (13,179,118)' (Get-AssistPointState -Side '오른쪽' -Bar @(13, 179, 118)) 'on'
Assert-Case '§2 흰 점이 오른쪽인데 막대가 회색 → 모름' (Get-AssistPointState -Side '오른쪽') 'unknown'
Assert-Case '§2 흰 점이 왼쪽인데 막대가 분홍 → 모름' (Get-AssistPointState -Bar @(206, 64, 96)) 'unknown'
foreach ($knobIndex in 0..4) {
  Assert-Case "§2 흰 점 $($knobIndex + 1)번째 자리만 흰색 아님 → 모름" (Get-AssistPointState -OddKnob @{ $knobIndex = $other }) 'unknown'
}
foreach ($barIndex in 0..7) {
  Assert-Case "§2 막대 $($barIndex + 1)번째 자리만 다른 색 → 꺼짐 아님" (Get-AssistPointState -OddBar @{ $barIndex = $other }) 'unknown'
  Assert-Case "§2 막대 $($barIndex + 1)번째 자리만 다른 색 → 켜짐 아님" (Get-AssistPointState -Side '오른쪽' -Bar @(206, 64, 96) -OddBar @{ $barIndex = $other }) 'unknown'
}
Assert-Case '§2 흰 점 문턱: 201 은 흰색' (Get-AssistPointState -Knob @(201, 201, 201)) 'off'
foreach ($channel in 0..2) {
  $channelName = @('빨강', '초록', '파랑')[$channel]
  $dimWhite = @(255, 255, 255); $dimWhite[$channel] = 200
  Assert-Case "§2 흰 점 문턱: $channelName 200 은 흰색 아님" (Get-AssistPointState -Knob $dimWhite) 'unknown'
  $near = @(85, 93, 100); $near[$channel] += 10
  $far = @(85, 93, 100); $far[$channel] += 11
  $farBelow = @(85, 93, 100); $farBelow[$channel] -= 11
  Assert-Case "§2 막대 고른 색: $channelName 이 10 다름 → 꺼짐" (Get-AssistPointState -OddBar @{ 3 = $near }) 'off'
  Assert-Case "§2 막대 고른 색: $channelName 이 11 큼 → 모름 (실측 오탐 26 · 30)" (Get-AssistPointState -OddBar @{ 3 = $far }) 'unknown'
  Assert-Case "§2 막대 고른 색: $channelName 이 11 작음 → 모름" (Get-AssistPointState -OddBar @{ 3 = $farBelow }) 'unknown'
  $upper = @(85, 93, 100); $upper[$channel] += 10; $lower = @(85, 93, 100); $lower[$channel] -= 10
  $upperHalf = @(85, 93, 100); $upperHalf[$channel] += 5; $lowerHalf = @(85, 93, 100); $lowerHalf[$channel] -= 5
  Assert-Case "§2 막대 고른 색: $channelName 이 첫 점에서 위로 10 · 아래로 10 (서로 20) → 모름 (첫 점이 아니라 서로 비교)" (Get-AssistPointState -OddBar @{ 3 = $upper; 5 = $lower }) 'unknown'
  Assert-Case "§2 막대 고른 색: $channelName 이 위로 5 · 아래로 5 (서로 10) → 꺼짐" (Get-AssistPointState -OddBar @{ 3 = $upperHalf; 5 = $lowerHalf }) 'off'
  $low = @(95, 95, 95); $low[$channel] = 50; $tooLow = @(95, 95, 95); $tooLow[$channel] = 49
  $high = @(95, 95, 95); $high[$channel] = 140; $tooHigh = @(95, 95, 95); $tooHigh[$channel] = 141
  Assert-Case "§2 막대 회색 범위: $channelName 50 · 140 은 안, 49 · 141 은 밖" ((@($low, $high, $tooLow, $tooHigh) | ForEach-Object { Get-AssistPointState -Bar $_ }) -join ' ') 'off off unknown unknown'
}
Assert-Case '§2 분홍 문턱: (161,109,139) 안 / 빨강 160 · 초록 110 · 파랑 140 밖' `
  ((@(@(161, 109, 139), @(160, 64, 96), @(206, 110, 96), @(206, 64, 140)) | ForEach-Object { Get-AssistPointState -Side '오른쪽' -Bar $_ }) -join ' ') 'on unknown unknown unknown'
Assert-Case '§2 초록 문턱: (79,141,60) · (79,141,160) 안 / 초록 140 · 빨강 80 · 파랑 59 · 161 밖' `
  ((@(@(79, 141, 60), @(79, 141, 160), @(13, 140, 118), @(80, 179, 118), @(13, 179, 59), @(13, 179, 161)) | ForEach-Object { Get-AssistPointState -Side '오른쪽' -Bar $_ }) -join ' ') 'on on unknown unknown unknown unknown'
Assert-Case '§2 막대가 분홍 반 · 초록 반 → 모름' (Get-AssistPointState -Side '오른쪽' -Bar @(206, 64, 96) -OddBar @{ 4 = @(13, 179, 118); 5 = @(13, 179, 118); 6 = @(13, 179, 118); 7 = @(13, 179, 118) }) 'unknown'

Assert-Case '§2 버튼 꺼짐: 나침반' (Get-HuntPointState) 'off'
Assert-Case '§2 버튼 켜짐: 정지 네모' (Get-HuntPointState -Shape '네모') 'on'
foreach ($dotIndex in 0..4) { Assert-Case "§2 나침반 검은 점 $($dotIndex + 1)번째 자리만 검은색 아님 → 모름" (Get-HuntPointState -OddDot @{ $dotIndex = $other }) 'unknown' }
foreach ($ringIndex in 0..3) { Assert-Case "§2 나침반 흰 원 $($ringIndex + 1)번째 자리만 어두움 → 모름" (Get-HuntPointState -OddRing @{ $ringIndex = @(47, 39, 77) }) 'unknown' }
foreach ($stopIndex in 0..8) { Assert-Case "§2 정지 네모 $($stopIndex + 1)번째 자리만 초록 → 모름" (Get-HuntPointState -Shape '네모' -OddStop @{ $stopIndex = @(92, 184, 100) }) 'unknown' }
foreach ($stopRimIndex in 0..3) { Assert-Case "§2 정지 네모 바깥 $($stopRimIndex + 1)번째 자리만 흰색 → 모름 (말풍선 · 줍기 단추)" (Get-HuntPointState -Shape '네모' -OddStopRim @{ $stopRimIndex = $white }) 'unknown' }
Assert-Case '§2 검은 점 문턱: 99 는 안, 어느 색이든 100 은 밖' `
  ((@(@(99, 99, 99), @(100, 0, 0), @(0, 100, 0), @(0, 0, 100)) | ForEach-Object { Get-HuntPointState -OddDot @{ 2 = $_ } }) -join ' ') 'off unknown unknown unknown'
foreach ($shape in '나침반', '네모') {
  $expected = $(if ($shape -eq '나침반') { 'off' } else { 'on' })
  foreach ($outerIndex in 0..4) {
    Assert-Case "§2 $shape · 테두리 $($outerIndex + 1)번째 자리만 가림 → 알아봄 (네 곳이면 됨)" (Get-HuntPointState -Shape $shape -OddOuter @{ $outerIndex = $other }) $expected
  }
  Assert-Case "§2 $shape · 테두리 두 곳 가림 → 모름" (Get-HuntPointState -Shape $shape -OddOuter @{ 1 = $other; 3 = $other }) 'unknown'
}
# 나침반의 테두리는 초록도 보라도 있어 밝은지만 봅니다 (2026-12-20 16:42 판 - 초록일 때만 받아 보라 나침반 앞에서 아무것도 안 누름). 켜짐은 그대로 초록만 받습니다
$purple = @(243, 185, 255)
Assert-Case '§2 나침반 테두리 실측색: 보라 가운데값 · 가장 밝을 때(흰색) · 가장 어두운 점 (99,92,207)' ((@($purple, $white, @(99, 92, 207)) | ForEach-Object { Get-HuntPointState -Rim $_ }) -join ' ') 'off off off'
Assert-Case '§2 나침반 테두리 밝기 문턱: 빨강 · 초록 · 파랑 하나만 121 이어도 안 / 셋 다 120 은 밖' `
  ((@(@(121, 0, 0), @(0, 121, 0), @(0, 0, 121), @(120, 120, 120)) | ForEach-Object { Get-HuntPointState -Rim $_ }) -join ' ') 'off off off unknown'
Assert-Case '§2 정지 네모: 바깥 테두리 두 곳이 보라 → 모름 / 네모 바로 바깥 한 곳이 보라 → 모름' `
  ('{0} {1}' -f (Get-HuntPointState -Shape '네모' -OddOuter @{ 1 = $purple; 3 = $purple }), (Get-HuntPointState -Shape '네모' -OddStopRim @{ 0 = $purple })) 'unknown unknown'
Assert-Case '§2 정지 네모의 초록 문턱: 초록 121 · 빨강과 차 26 · 파랑과 차 21 은 안 / 초록 120 · 차 25 · 차 20 은 밖' `
  ((@(@(60, 121, 60), @(95, 121, 60), @(60, 121, 100), @(60, 120, 60), @(96, 121, 60), @(60, 121, 101)) | ForEach-Object { Get-HuntPointState -Shape '네모' -Rim $_ }) -join ' ') 'on on on unknown unknown unknown'
$outsideFrame = New-PointFrame; $outsideFrame.CornerX = 20.0; $outsideFrame.CornerY = 20.0
Assert-Case '§2 점이 그림 밖으로 나가면 모름 (예외 없음)' ('{0}/{1}' -f (Resolve-AssistSwitch -Frame $outsideFrame).State, (Resolve-AutoHuntButton -Frame $outsideFrame).State) 'unknown/unknown'
# 스위치 · 버튼까지 가면 밖의 점을 모두 '맞음' 으로 세어도 꺼짐과 켜짐이 함께 맞아 '모름' 이 됩니다. 그래서 점 하나가 밖인 때를 직접 봅니다 (온통 흰 300x500 칸)
$whiteFrame = New-PointFrame
$whiteFrame.Bytes = [byte[]]((, 255) * $whiteFrame.Bytes.Length)
foreach ($edgeRow in @(
    @{ Name = '왼쪽'; Inside = @(0, 100); Outside = @(-0.5, 100) }, @{ Name = '오른쪽'; Inside = @(149.5, 100); Outside = @(150, 100) },
    @{ Name = '위'; Inside = @(50, 0); Outside = @(50, -0.5) }, @{ Name = '아래'; Inside = @(50, 249.5); Outside = @(50, 250) })) {
  $insidePoints = @(@(10, 10), $edgeRow.Inside); $outsidePoints = @(@(10, 10), $edgeRow.Outside)
  Assert-Case "§2 $($edgeRow.Name) 끝 칸은 맞음 · 한 칸 밖은 아님 / 두 점 가운데 한 점이면 되는 검사는 맞음" `
    ('{0} {1} {2}' -f (Test-HudPoints $whiteFrame 0 0 1.0 $insidePoints 'white'), (Test-HudPoints $whiteFrame 0 0 1.0 $outsidePoints 'white'), (Test-HudPoints $whiteFrame 0 0 1.0 $outsidePoints 'white' 1)) 'True False True'
}

# ── §3. 합치기 · 배율 목록 ──
# 저장된 그림 전체(38,558장)로 정한 값입니다. 조금 바뀌어도 이 시험의 다른 행은 통과하는 것이 있어(흰 점 거리 · 판독 배율 · 판독 영역) 글자로 고정합니다 - 바꾸려면 그림 전체를 다시 재야 합니다
Assert-Case '§3 잰 값: 판독 영역 | 판독 배율 | 훑는 범위와 간격 | 모서리에서 스위치 | 버튼 | 흰 점까지' `
  ('{0} | {1} | {2} {3} {4} | {5} | {6} | {7}' -f ($rgHudCorner -join ','), $hudCornerScale, $hudScaleRatioMin, $hudScaleRatioMax, $hudScaleStep, ($hudAssistOffset -join ','), ($hudHuntOffset -join ','), $hudKnobShift) `
  '1122,467,150,250 | 2 | 0.001 0.0017 0.005 | 47.6,194.5 | 72.9,72.9 | 5.9'
function Format-ShapeResult { param($Found) return ('{0} {1:0.000}' -f $Found.State, $Found.Scale) }
Assert-Case '§3 꺼짐만 → 맞은 배율들의 가운데' (Format-ShapeResult (Get-HudShapeResult -OffScales @(1.36, 1.365, 1.37, 1.375) -OnScales @())) 'off 1.370'
Assert-Case '§3 켜짐만 (하나)' (Format-ShapeResult (Get-HudShapeResult -OffScales @() -OnScales @(0.975))) 'on 0.975'
Assert-Case '§3 둘 다 → 모름 (키를 누르지 않음)' (Format-ShapeResult (Get-HudShapeResult -OffScales @(1.0, 1.005, 1.01) -OnScales @(1.2))) 'unknown 0.000'
Assert-Case '§3 둘 다 없음 → 모름' (Format-ShapeResult (Get-HudShapeResult -OffScales @() -OnScales @())) 'unknown 0.000'
foreach ($stepRow in @(@{ Height = 678; Expect = '95 · 0.6780 ~ 1.1480' }, @{ Height = 1037; Expect = '146 · 1.0370 ~ 1.7620' })) {
  $steps = @(Get-HudScaleSteps -ClientHeight $stepRow.Height)
  Assert-Case "§3 안쪽 높이 $($stepRow.Height) 에서 훑는 배율 (수 · 처음 ~ 끝)" ('{0} · {1:0.0000} ~ {2:0.0000}' -f $steps.Count, $steps[0], $steps[-1]) $stepRow.Expect
}

# ── §4. 저장된 그림 재생 ──
# 한 줄 = 던전이미지 아래 경로 | 그 창의 DPI | 스위치 | 버튼 | 무엇이 보이는 그림인지. 상태는 그림을 보고 정했습니다
$replayText = @'
어비스\20261103_필드ESC미감지_재현\원본\cap_194850_190_00001_start.png|96|unknown|off|나침반
공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260822_h22m12s06.png|96|on|off|나침반
사망부활\20260925_v2112_거점상한퇴장_실기3_사용자config좁은영역잔존_coordsVersion미상승_코드1\cap_202709_619_1272x717.png|96|unknown|off|나침반
어비스\20260918_다시하기_다른던전가기_실측\session_232038\frame_232140_187_chg.png|96|unknown|off|나침반
어비스\20260921_파티장2인_우연한만남충원_입장패널_클리어_나가기복귀_실측\cap_180905_767_1272x717.png|96|unknown|off|나침반
어비스\20260929_⑥a_실기1_파티원2인\frames\cap_215354_431_1272x717.png|96|unknown|off|나침반
어비스\20261014_②_이어받기\신버전_②\29_D-3\error_20261016_h03m37s25.png|96|unknown|off|나침반
어비스\20261104_복귀연장_실기\실기A_공지닫힘_커서자리.png|144|unknown|off|나침반
어비스\20261001_⑥e_실기\frames_2인_실기1\cap_202502_104_1272x717.png|96|unknown|off|도는 나침반
어비스\20261001_⑥e_실기\frames_2인_실기1\cap_214005_103_1272x717.png|96|unknown|off|도는 나침반
어비스\20261026_⑤_다시하기\1차\frames\cap_184506_988_1272x717.png|96|unknown|off|도는 나침반
어비스\20261026_⑤_다시하기\1차\cli\obs_20261026_181653\cap_181806_689_00010_dialog-sel.png|96|unknown|off|도는 나침반
어비스\20261001_⑥e_실기\frames_2인_실기1\cap_205906_073_1272x717.png|96|unknown|off|켜지기 직전의 작은 나침반
어비스\20261002_시간지정_실기\frames_실기6\cap_210223_666_1272x717.png|96|unknown|off|켜지기 직전의 작은 나침반
어비스\20261026_⑤_다시하기\1차\frames\cap_182155_487_1272x717.png|96|unknown|off|켜지기 직전의 작은 나침반
생활\1273캡처\report_1273_field_error_20260809_h02m32s16.png|144|off|off|나침반 / 스위치 꺼짐
공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260815_h02m40s34.png|96|on|off|나침반
던전\20260813_ESC버튼이탈_네이티브1908_필드HUD.png|96|on|off|나침반
어비스\20261001_⑥e_실기\frames2\cap_143424_490_1908x1076.png|144|unknown|off|나침반
어비스\20261001_⑥e_실기\frames_실기20\cap_133018_832_1908x1076.png|144|unknown|off|나침반
어비스\20261026_⑤_다시하기\2차\1-D\esc_121538.png|96|unknown|off|나침반
어비스\20261103_필드ESC미감지_재현\원본\cap_133531_764_00001_start.png|96|unknown|off|나침반
어비스\20261008_메뉴아이콘_실기3_2차\frames\cap_092811_414_1914x1079.png|144|unknown|off|나침반
어비스\20261026_⑤_다시하기\3차_③-3_20261029\error_20261029_h09m33s45.png|144|unknown|off|나침반
어비스\20261123_필드표본분류기_관측기표본\obs_20261029_091402_cap_091403_596_00001_start.png|144|on|off|나침반 / 스위치 분홍
어비스\20261008_메뉴아이콘_실기3_2차\frames\cap_091153_287_1914x1093.png|144|unknown|off|나침반
공통\20261220_큰창_어시스트_실기\실기_1908_보라나침반\그림\full_164309_919.png|96|on|off|보라 나침반 - 말풍선 꼬리가 테두리 한 곳을 덮음
공통\20261220_큰창_어시스트_실기\실기_1908_보라나침반\그림\full_164315_189.png|96|unknown|off|보라 나침반 - 테두리가 온통 흰색
공통\20261220_큰창_어시스트_실기\실기_1908_보라나침반\그림\full_164316_080.png|96|unknown|off|보라 나침반 - 테두리에 흰색이 없음
공통\20261220_큰창_어시스트_실기\실기_1908_보라나침반\그림\full_164316_492.png|96|unknown|off|보라 나침반
공통\20261220_큰창_어시스트_실기\실기_1908_보라나침반\그림\full_164325_895.png|96|unknown|off|보라 나침반 - 손 모양 커서가 테두리 한 곳을 덮음
공통\20261220_큰창_어시스트_실기\실기_1908_보라나침반\그림\full_164326_312.png|96|unknown|off|보라 나침반 - 흰 원 옆을 누르는 순간
공통\20261220_큰창_어시스트_실기\실기_1908_보라나침반\그림\full_164356_753.png|96|on|off|보라 나침반 - 말풍선 없이 떠 있던 때 (워커가 눌렀어야 하는 17초)
공통\20261220_큰창_어시스트_실기\실기_1908_보라나침반\그림\full_164418_795.png|96|on|off|보라 나침반 - 말풍선 없이 떠 있던 때
공통\20261220_큰창_어시스트_실기\2차\그림_1272\full_181022_336.png|96|on|off|보라 나침반 - 1272 창
공통\20261220_큰창_어시스트_실기\2차\그림_1272\full_181031_256.png|96|on|off|보라 나침반 - 1272 창, 막 제자리에 온 순간
공통\20261220_큰창_어시스트_실기\실기_1908_보라나침반\그림\full_164310_789.png|96|on|on|정지 네모 - 바뀌는 순간이라 둘레에 보라가 남음
공통\20261220_큰창_어시스트_실기\실기_1908_보라나침반\그림\full_164326_769.png|96|on|on|정지 네모
공통\20260817_파티재입장_던전내부_1272.png|96|on|on|정지 네모 / 스위치 분홍
사망부활\20260925_v2112_부활상태머신_실기1_솔로어비스_상한10뒤코드4\cap_190125_273_1272x717.png|96|on|on|정지 네모
어비스\20260918_다시하기_06_던전내부_HUD_1272x717.png|96|on|on|정지 네모
어비스\20260921_파티장2인_우연한만남충원_입장패널_클리어_나가기복귀_실측\cap_181013_112_1272x717.png|96|on|on|정지 네모
어비스\20261001_⑥e_실기\frames_2인_실기1\cap_204617_635_1272x717.png|96|on|on|정지 네모
어비스\20261014_②_이어받기\기준선_①\06_B-1f_R6-1\error_20261015_h00m01s00.png|96|unknown|on|정지 네모
공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260815_h02m44s15.png|96|on|on|정지 네모 / 스위치 분홍
어비스\20261001_⑥e_실기\frames2\cap_144753_836_1908x1076.png|144|on|on|정지 네모
어비스\20261001_⑥e_실기\frames\cap_110509_020_1908x1076.png|144|on|on|정지 네모
어비스\20261001_⑥e_실기\frames_실기20\cap_133357_020_1908x1076.png|144|on|on|정지 네모
어비스\20261008_메뉴아이콘_실기3_콘솔전환\cli\obs_20261008_085754\cap_085754_867_00001_start.png|96|on|on|정지 네모
어비스\20261008_메뉴아이콘_실기3_콘솔전환\frames\cap_085936_885_1908x1076.png|96|on|on|정지 네모
어비스\20261008_메뉴아이콘_실기3_2차\frames\cap_092620_852_1914x1079.png|144|on|on|정지 네모
어비스\20261123_v2113_클리어대기필드판정_진단\error_20261123_h14m31s35.png|144|on|on|정지 네모
사망부활\20260925_v2112_GUI거점퇴장3판연속_실기5_통과\프레임_남은횟수OCR공백\cap_214725_429_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260925_v2112_GUI거점퇴장3판연속_실기5_통과\프레임_남은횟수OCR공백\cap_214726_524_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260925_v2112_GUI거점퇴장3판연속_실기5_통과\프레임_남은횟수OCR공백\cap_214729_773_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260925_v2112_GUI거점퇴장3판연속_실기5_통과\프레임_남은횟수OCR공백\cap_214730_836_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260925_v2112_GUI거점퇴장3판연속_실기5_통과\프레임_남은횟수OCR공백\cap_214732_962_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260925_v2112_GUI거점퇴장3판연속_실기5_통과\프레임_남은횟수OCR공백\cap_214734_024_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260925_v2112_GUI거점퇴장3판연속_실기5_통과\프레임_남은횟수OCR공백\cap_214735_087_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260925_v2112_GUI거점퇴장3판연속_실기5_통과\프레임_남은횟수OCR공백\cap_214736_179_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260925_v2112_GUI거점퇴장3판연속_실기5_통과\프레임_남은횟수OCR공백\cap_214737_242_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\error_20260926_h01m02s27.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\error_20260926_h01m20s03.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_010343_055_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_010344_117_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_010346_273_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_010347_368_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_010348_429_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_010802_556_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_010804_680_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_010805_743_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_011215_182_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_011218_430_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_011219_492_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_011641_150_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_011644_368_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_011645_430_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_011646_492_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_012056_213_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_012057_273_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_012058_336_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_012432_776_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_012434_899_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_012435_993_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건\cap_012437_055_1272x717.png|96|off|unknown|스위치 꺼짐
사망부활\20260926_v2112_파티우연한만남_거점앵커미탐_예산소진_코드4\error_20260926_h03m10s32.png|96|off|unknown|스위치 꺼짐
어시스트\assist_상태1.png|96|off|off|스위치 꺼짐
어시스트\assist_상태2.png|96|off|off|스위치 꺼짐
생활\20260812_동광맥_정지시점_필드화면.png|96|off|off|스위치 꺼짐
어비스\20260915_타PC_어비스_입장미감지_트래커상단잘림\error_20260915_h03m24s43.png|96|on|on|다른 PC - 실측 가운데 가장 작은 배율(0.797)
심층던전\20260814_추적기이탈_네이티브1908_심층전투중.png|96|off|unknown|스위치 꺼짐
사망부활\20260925_v2112_거점상한퇴장_실기2_솔로어비스_팝업제목영역좁아_나가기미클릭_코드1\cap_200409_868_1272x717.png|96|on|on|스위치 분홍
사망부활\20261128_v2113_사망퇴장NPC_실기\error_20261128_h05m58s02.png|96|on|unknown|스위치 분홍
어비스\20260921_파티장4인_토글OFF_입장하기_파티패널준비취소_다른던전가기2회_실측\cap_203249_238_1272x717.png|96|on|unknown|스위치 분홍
어비스\20261001_⑥e_실기\frames_2인_실기1\cap_204743_073_1272x717.png|96|on|on|스위치 분홍
어비스\20261103_⑤b8_재매칭ESC\error_20261103_h20m01s07.png|96|on|unknown|스위치 분홍
어비스\20261008_메뉴아이콘_실기3_2차\worker_logs\error_20261008_h09m22s17.png|144|on|unknown|스위치 분홍
어비스\20261116_v2112_재입장대기300초_새판클리어화면_정지\error_20261116_h13m54s48_클리어대기필드판정_추적기깨짐.png|144|on|unknown|스위치 분홍
어비스\20261001_⑥e_실기\frames2\cap_144935_492_1908x1076.png|144|on|unknown|스위치 분홍
어비스\20261001_⑥e_실기\frames_실기20\cap_133529_396_1908x1076.png|144|on|unknown|스위치 분홍
어비스\20261008_메뉴아이콘_실기2_1272\worker_logs\error_20261008_h08m57s32.png|96|on|unknown|스위치 분홍
어비스\20261008_메뉴아이콘_실기3_콘솔전환\frames\cap_085939_073_1908x1076.png|96|on|on|스위치 분홍
어비스\20261103_필드ESC미감지_재현\변형그림\v2_name_cursor_on_esc.png|96|on|on|스위치 분홍
사망부활\20261126_v2113_물약구매팝업_가루부족오판_사망퇴장_파티클리어겹침\error_20261126_h16m59s58.png|144|on|unknown|스위치 분홍
어비스\20261008_메뉴아이콘_실기3_2차\frames\cap_092638_510_1914x1079.png|144|on|on|스위치 분홍
어비스\20261026_⑤_다시하기\3차_③-3_20261029\error_20261029_h09m44s20.png|144|on|unknown|스위치 분홍
어비스\20261123_v2113_클리어대기필드판정_진단\error_20261123_h14m27s04.png|144|on|unknown|스위치 분홍
어시스트\assist_켜짐.png|96|on|off|스위치 분홍
어시스트\assist_켜짐_초록.png|96|on|unknown|스위치 초록
어비스\20261026_⑤_다시하기\1차\frames\cap_181711_799_1272x717.png|96|unknown|unknown|막대 색이 고르지 않음 / 말풍선 · 줍기 · 섬광
어비스\20261026_⑤_다시하기\1차\frames\cap_181727_768_1272x717.png|96|unknown|unknown|막대 색이 고르지 않음
던전\20261002_시간지정_실기\frames_실기2\cap_202205_510_1272x717.png|96|unknown|unknown|말풍선 · 줍기 · 섬광
던전\20261002_시간지정_실기\frames_실기2\cap_202206_573_1272x717.png|96|unknown|unknown|말풍선 · 줍기 · 섬광
어비스\20261026_⑤_다시하기\1차\frames\cap_181711_050_1272x717.png|96|unknown|unknown|말풍선 · 줍기 · 섬광
어비스\20261026_⑤_다시하기\1차\frames\cap_181711_424_1272x717.png|96|unknown|unknown|말풍선 · 줍기 · 섬광
어비스\20261026_⑤_다시하기\1차\frames\cap_181728_143_1272x717.png|96|unknown|unknown|말풍선 · 줍기 · 섬광
어비스\20261026_⑤_다시하기\1차\frames\cap_181728_517_1272x717.png|96|unknown|unknown|말풍선 · 줍기 · 섬광
공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260815_h04m04s57.png|96|unknown|unknown|말풍선 · 줍기 · 섬광
어비스\20260921_파티장4인_토글OFF_입장하기_파티패널준비취소_다른던전가기2회_실측\cap_203512_301_1272x717.png|96|unknown|unknown|말풍선 · 줍기 · 섬광
어비스\20260921_파티장4인_토글OFF_입장하기_파티패널준비취소_다른던전가기2회_실측\cap_203513_361_1272x717.png|96|unknown|unknown|말풍선 · 줍기 · 섬광
어비스\20260921_파티장4인_토글OFF_입장하기_파티패널준비취소_다른던전가기2회_실측\cap_203514_425_1272x717.png|96|unknown|unknown|말풍선 · 줍기 · 섬광
어비스\20261026_⑤_다시하기\1차\frames\cap_181943_112_1272x717.png|96|unknown|unknown|말풍선 · 줍기 · 섬광
어비스\20261001_⑥e_실기\frames_2인_실기1\cap_210132_542_1272x717.png|96|unknown|unknown|말풍선 · 줍기 · 섬광
던전\20261002_시간지정_실기\frames_실기2\cap_202445_167_1272x717.png|96|on|unknown|커지며 나타나는 정지 버튼
던전\20261002_시간지정_실기\frames_실기2\cap_203327_854_1272x717.png|96|unknown|unknown|커지며 나타나는 정지 버튼
생활\20261002_시간지정_실기\frames_실기5\cap_203756_042_1272x717.png|96|unknown|unknown|커지며 나타나는 정지 버튼
어비스\20261001_⑥e_실기\frames2\cap_140320_991_1908x1076.png|144|on|unknown|커지며 나타나는 정지 버튼
어비스\20261001_⑥e_실기\frames2\cap_151509_211_1908x1076.png|144|on|unknown|커지며 나타나는 정지 버튼
어비스\20261001_⑥e_실기\frames\cap_110432_085_1908x1076.png|144|on|unknown|커지며 나타나는 정지 버튼
공통\20261220_큰창_어시스트_실기\2차\그림_1272\full_181031_712.png|96|on|unknown|커지며 나타나는 정지 버튼 - 보라 나침반 안 (여기서 누르면 도로 꺼짐)
어비스\20261024_관측0_다시하기\frames\cap_134826_204_1272x717.png|96|on|unknown|말풍선에 일부 가린 켜진 스위치
어비스\20261024_관측0_다시하기\frames\cap_135534_047_1272x717.png|96|unknown|unknown|말풍선에 일부 가린 켜진 스위치
어비스\20261001_⑥e_실기\frames2\cap_135512_679_1908x1076.png|144|on|unknown|이펙트 - 옛 코드는 스위치 위쪽의 붉은 이펙트를 켜진 스위치로 읽음
어비스\20261001_⑥e_실기\frames2\cap_151055_583_1908x1076.png|144|on|unknown|붉은 바닥 - 옛 코드는 스위치 위쪽의 붉은 바닥을 켜진 스위치로 읽음
어비스\20261001_⑥e_실기\frames\cap_105949_277_1908x1076.png|144|on|unknown|적 체력 막대 - 옛 코드는 스위치 위쪽의 적 체력 막대를 켜진 스위치로 읽음
'@
$replayRows = @($replayText -split "`r?`n" | Where-Object { $_ } | ForEach-Object {
    $cells = $_.Split('|')
    [pscustomobject]@{ Rel = $cells[0]; Dpi = [int]$cells[1]; Assist = $cells[2]; Hunt = $cells[3]; Note = $cells[4] }
  })
Assert-Case '§4 목록: 그림 수 · 꺼진 스위치 · 나침반' ('{0} · {1} · {2}' -f $replayRows.Count, @($replayRows | Where-Object { $_.Assist -eq 'off' }).Count, @($replayRows | Where-Object { $_.Hunt -eq 'off' }).Count) '135 · 39 · 40'
$imageRoot = Join-Path $projectRoot '던전이미지'
function Invoke-WithImage {
  # 그림을 화면 대신 올리고 $Action 을 돌립니다
  param([string]$Path, [int]$Dpi, [scriptblock]$Action)
  $script:replayWindow = New-Object System.Drawing.Bitmap($Path)
  try {
    Reset-ReplayState
    Set-ReplayWindow -Width $script:replayWindow.Width -Height $script:replayWindow.Height -Dpi $Dpi
    . $Action
  } finally { $script:replayWindow.Dispose(); $script:replayWindow = $null }
}
if (-not (Test-Path -LiteralPath $imageRoot)) {
  "SKIP §4 · §5 그림 재생: 던전이미지 폴더가 없어 건너뜁니다 (로컬 전용 - 개발 PC 외): $imageRoot"
} else {
  # 재생 전제: 화면을 뜨는 자리의 1:1 복사가 그림을 바꾸지 않습니다 (판독 영역 전체를 픽셀로 대조)
  $fidelityPath = Join-Path $imageRoot '심층던전\20260814_추적기이탈_네이티브1908_심층전투중.png'
  if (Test-Path -LiteralPath $fidelityPath) {
    Invoke-WithImage -Path $fidelityPath -Dpi 96 -Action {
      $copiedRegion = New-Object System.Drawing.Bitmap 225, 375
      $copiedGraphics = [System.Drawing.Graphics]::FromImage($copiedRegion)
      try {
        Copy-ReplayRegion -Graphics $copiedGraphics -Left (310 + 1683) -Top (45 + 701) -Width 225 -Height 375
        $differentPixels = 0
        for ($pixelY = 0; $pixelY -lt 375; $pixelY += 3) {
          for ($pixelX = 0; $pixelX -lt 225; $pixelX += 2) {
            if ($copiedRegion.GetPixel($pixelX, $pixelY).ToArgb() -ne $script:replayWindow.GetPixel(1683 + $pixelX, 701 + $pixelY).ToArgb()) { $differentPixels++ }
          }
        }
        Assert-Case '§4 재생 전제: 화면을 뜨는 자리의 복사 = 그림 픽셀 그대로 (다른 픽셀 수)' $differentPixels 0
      } finally { $copiedGraphics.Dispose(); $copiedRegion.Dispose() }
    }
  }
  $replayWatch = [System.Diagnostics.Stopwatch]::StartNew()
  $judgeWatch = New-Object System.Diagnostics.Stopwatch
  $script:judgeCount = 0        # 그림마다 돌리는 덩어리는 함수 안에서 돌아, $script: 로 적어야 여기까지 셉니다
  foreach ($replayRow in $replayRows) {
    $replayPath = Join-Path $imageRoot $replayRow.Rel
    if (-not (Test-Path -LiteralPath $replayPath)) {
      "FAIL §4 목록 파일 없음: 던전이미지\$($replayRow.Rel) - 폴더를 옮겼다면 이 시험의 경로도 함께 고칠 것"
      $fails++
      continue
    }
    Invoke-WithImage -Path $replayPath -Dpi $replayRow.Dpi -Action {
      $judgeWatch.Start()
      $replayAssist = Get-AssistState -Game $fakeGame
      $replayHunt = Get-AutoHuntState -Game $fakeGame
      $judgeWatch.Stop()
      $script:judgeCount += 2
      Assert-Case ('§4 {0} ({1}x{2} · DPI {3}) …{4}' -f $replayRow.Note, $script:replayWindow.Width, $script:replayWindow.Height, $replayRow.Dpi, (Split-Path -Leaf $replayRow.Rel)) `
        ('스위치 {0} · 버튼 {1}' -f $replayAssist, $replayHunt) ('스위치 {0} · 버튼 {1}' -f $replayRow.Assist, $replayRow.Hunt)
    }
  }
  if ($judgeCount -gt 0) { 'INFO §4 재생 {0:0.0}초 · 감시 하나(캡처 + 판정) 평균 {1:0}ms' -f $replayWatch.Elapsed.TotalSeconds, ($judgeWatch.Elapsed.TotalMilliseconds / $judgeCount) }

  # ── §5. 던전 · 심층 폴더 훑기 ──
  # 대부분 선택 · 옵션 화면입니다. 전투 화면 두 장은 실제로 꺼져 있는 그림이라 이름으로 뺍니다 (위 §4 목록에도 있음)
  $sweepKnownOff = @('스위치 20260814_추적기이탈_네이티브1908_심층전투중.png', '버튼 20260813_ESC버튼이탈_네이티브1908_필드HUD.png')
  $sweepOff = New-Object 'System.Collections.Generic.List[string]'
  $script:sweepTotal = 0
  foreach ($sweepFolder in '던전', '심층던전') {
    $sweepPath = Join-Path $imageRoot $sweepFolder
    if (-not (Test-Path -LiteralPath $sweepPath)) { continue }
    foreach ($sweepFile in (Get-ChildItem -LiteralPath $sweepPath -Filter '*.png')) {
      Invoke-WithImage -Path $sweepFile.FullName -Dpi 96 -Action {
        if ($script:replayWindow.Width -ge 900 -and $script:replayWindow.Height -ge 500) {
          $script:sweepTotal++
          if ((Get-AssistState -Game $fakeGame) -eq 'off') { $sweepOff.Add("스위치 $($sweepFile.Name)") }
          if ((Get-AutoHuntState -Game $fakeGame) -eq 'off') { $sweepOff.Add("버튼 $($sweepFile.Name)") }
        }
      }
    }
  }
  Assert-Case "§5 던전 · 심층 그림 ${sweepTotal}장: 알고 있는 진짜 꺼짐 말고 '꺼짐'" (@($sweepOff | Where-Object { $sweepKnownOff -notcontains $_ }) -join ', ') ''
  Assert-Case '§5 알고 있는 진짜 꺼짐은 그대로 읽힘 (훑기가 실제로 도는지)' (@($sweepKnownOff | Where-Object { $sweepOff -contains $_ }).Count) 2
}

# ── §6. 화면을 못 뜬 때 ──
function Test-BitmapDisposed {
  param($Bitmap)
  try { [void]$Bitmap.GetPixel(0, 0); return $false } catch { return $true }
}
function Get-FailureResult {
  # 화면에 올린 창에서 $Break 로 한 가지를 망가뜨리고 상태 함수를 돌립니다. 망가진 판독이 '꺼짐' 이 되면 키가 나갑니다.
  # '실패 표시' 는 함수가 돌아온 순간의 값입니다 - 클리어 대기가 이 값을 보고 그 회전의 나머지 판독을 건너뛰고 시간을 멈춥니다
  param([string]$StateFunction, [scriptblock]$Break)
  Reset-ReplayState
  Set-ReplayWindow -Width 1908 -Height 1076 -Dpi 96
  . $Break
  $stateText = '예외'
  try { $stateText = & $StateFunction -Game $fakeGame } catch { $stateText = '예외 ' + $_.Exception.Message }
  $failingText = [string]$script:screenCaptureFailing
  $leftBitmaps = @($script:captureBitmaps | Where-Object { -not (Test-BitmapDisposed $_) }).Count
  return ('{0} · 실패 등록 {1}({2}) · 성공 등록 {3} · 실패 표시 {4} · 만든 그림 {5} 남은 그림 {6}' -f `
      $stateText, $script:captureFailures.Count, ($script:captureFailures -join ','), $script:captureSuccesses, $failingText, $script:captureBitmaps.Count, $leftBitmaps)
}
$unreadableShot = 'unknown · 실패 등록 0() · 성공 등록 1 · 실패 표시 False · 만든 그림 2 남은 그림 0'   # 화면은 떴지만 알아볼 수 없음
$script:replayWindow = New-DrawnWindow -Width 1908 -Height 1076 -Dpi 96 -Scale 1.373 -Assist '꺼짐' -Hunt '나침반'
try {
  foreach ($stateFunction in 'Get-AssistState', 'Get-AutoHuntState') {
    Assert-Case "§6 $stateFunction 대조: 멀쩡한 창" (Get-FailureResult $stateFunction { }) 'off · 실패 등록 0() · 성공 등록 1 · 실패 표시 False · 만든 그림 2 남은 그림 0'
    Assert-Case "§6 $stateFunction 화면을 못 뜸" (Get-FailureResult $stateFunction { $script:screenCopyThrows = $true }) 'unknown · 실패 등록 1(화면) · 성공 등록 0 · 실패 표시 True · 만든 그림 2 남은 그림 0'
    Assert-Case "§6 $stateFunction 최소화 (창 크기가 160x28 로 나와도 작은 창이 아니라 실패로 등록)" (Get-FailureResult $stateFunction {
        $minimizedRect = New-Object HoneyNogiInput+RECT
        $minimizedRect.Left = -32000; $minimizedRect.Top = -32000; $minimizedRect.Right = -31840; $minimizedRect.Bottom = -31972
        [HoneyNogiInput]::WindowRect = $minimizedRect; [HoneyNogiInput]::Iconic = $true
      }) 'unknown · 실패 등록 1(minimized) · 성공 등록 0 · 실패 표시 True · 만든 그림 0 남은 그림 0'
    Assert-Case "§6 $stateFunction 창 좌표를 못 읽음 (던지지 않음)" (Get-FailureResult $stateFunction { [HoneyNogiInput]::WindowRectOk = $false }) 'unknown · 실패 등록 1(rect-failed) · 성공 등록 0 · 실패 표시 True · 만든 그림 0 남은 그림 0'
    Assert-Case "§6 $stateFunction 안쪽 화면 크기를 못 읽음 (화면은 떴으므로 실패로 세지 않음)" (Get-FailureResult $stateFunction { [HoneyNogiInput]::ClientRectOk = $false }) $unreadableShot
    Assert-Case "§6 $stateFunction 안쪽 화면 자리를 못 읽음" (Get-FailureResult $stateFunction { [HoneyNogiInput]::ClientOriginOk = $false }) $unreadableShot
  }
} finally { $script:replayWindow.Dispose(); $script:replayWindow = $null }
# 예외 없이 온통 검은 화면이 오는 때 - 바탕화면도 검으면 화면이 멈춘 것(RDP 최소화)이라 실패, 바탕화면이 그려지고 있으면 진짜 검은 장면(로딩)이라 '모름' 일 뿐입니다
$script:replayWindow = New-Object System.Drawing.Bitmap 1908, 1076
try {
  foreach ($stateFunction in 'Get-AssistState', 'Get-AutoHuntState') {
    Assert-Case "§6 $stateFunction 검은 화면 · 바탕화면은 그려지는 중 (로딩)" (Get-FailureResult $stateFunction { }) $unreadableShot
    Assert-Case "§6 $stateFunction 검은 화면 · 바탕화면도 검음 (RDP 최소화)" (Get-FailureResult $stateFunction { $script:desktopAlive = $false }) 'unknown · 실패 등록 1(화면) · 성공 등록 0 · 실패 표시 True · 만든 그림 2 남은 그림 0'
  }
} finally { $script:replayWindow.Dispose(); $script:replayWindow = $null }
# 예외를 삼키지 않습니다 - 이 함수들에서만 삼키면 감시가 멈춰도 알 길이 없습니다 (큰 창에서 다섯 달 가까이 늘 '모름' 이었는데 아무 줄도 안 남아 몰랐습니다)
$swallowCount = 0
foreach ($functionName in 'Get-HudCornerFrame', 'Get-HudScaleSteps', 'Test-HudPoints', 'Get-HudShapeResult', 'Resolve-AssistSwitch', 'Resolve-AutoHuntButton', 'Write-HudShapeOnce', 'Get-AutoHuntState', 'Get-AssistState') {
  $swallowCount += @($functionAsts[$functionName].FindAll({ param($node) $node -is [System.Management.Automation.Language.CatchClauseAst] }, $true)).Count
}
Assert-Case '§6 모양 찾기 함수 아홉 개의 catch 절' $swallowCount 0

# ── §7. 못 찾음 안내 ──
$clearFunction = $functionAsts['Wait-ForDungeonClearScreen']
$clearStatements = @($clearFunction.Body.EndBlock.Statements)
$missDeclarations = @($clearStatements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -ceq '$assistMissCount') })
$assistWatches = @($clearFunction.FindAll({ param($node)
      ($node -is [System.Management.Automation.Language.IfStatementAst]) -and $node.Clauses[0].Item1.Extent.Text.StartsWith('$assistAutoOn ') }, $true))
# 아래 행들은 선언을 한 번 돌리고 감시만 되풀이합니다. 실제 루프가 회전마다 다시 0 으로 만들면 30번에 닿지 못하는데 행들은 통과하므로, 자리를 따로 봅니다
$watchLoops = @($clearStatements | Where-Object { ($_ -is [System.Management.Automation.Language.LoopStatementAst]) -and $assistWatches.Count -gt 0 -and
    $_.Extent.StartOffset -le $assistWatches[0].Extent.StartOffset -and $_.Extent.EndOffset -ge $assistWatches[0].Extent.EndOffset })
$declaredBeforeLoop = $missDeclarations.Count -eq 1 -and $watchLoops.Count -eq 1 -and $missDeclarations[0].Extent.EndOffset -le $watchLoops[0].Extent.StartOffset
$strayUses = @($clearFunction.FindAll({ param($node) ($node -is [System.Management.Automation.Language.VariableExpressionAst]) -and (($node.VariablePath.UserPath -replace '^\w+:') -eq 'assistMissCount') }, $true) | Where-Object {
    $useOffset = $_.Extent.StartOffset
    -not @(@($missDeclarations) + @($assistWatches) | Where-Object { $useOffset -ge $_.Extent.StartOffset -and $useOffset -lt $_.Extent.EndOffset }).Count
  })
Assert-Case '§7 준비: 선언 줄 1곳 · ASSIST 감시 1곳 · 선언은 감시가 든 반복문보다 앞 · 그 둘 밖에서 세는 값을 쓰는 곳 0' `
  ('{0}/{1}/{2}/{3}' -f $missDeclarations.Count, $assistWatches.Count, $declaredBeforeLoop, $strayUses.Count) '1/1/True/0'
$script:missDeclaration = [scriptblock]::Create($missDeclarations[0].Extent.Text)
$script:assistWatch = [scriptblock]::Create($assistWatches[0].Extent.Text)
$script:assistKeys = New-Object 'System.Collections.Generic.List[int]'
$script:watchEvents = New-Object 'System.Collections.Generic.List[string]'
function Invoke-AssistWatch {
  # 선언 줄 → 감시 덩어리를 판독 수만큼. 판독 결과만 모의입니다 ('실패' = 화면을 못 뜬 판독: 모름 + 실패 표시). 회전 서두의 판독이 실패 표시를 되살리는 것은 회전마다 지우는 것으로 대신합니다.
  # $KeyFailures = 처음 몇 번의 키가 게임에 안 간 것으로 할지 (다른 창이 앞)
  param([string[]]$States, [string]$ContentTag = '[어비스]', [bool]$AutoOn = $true, [int]$KeyFailures = 0)
  function Get-AssistState {
    param($Game)
    $script:assistReads++; $script:watchEvents.Add('판독')
    if ($script:nextAssistState -eq '실패') { $script:screenCaptureFailing = $true; return 'unknown' }
    return $script:nextAssistState
  }
  function Press-KeyVerified {
    param($Game, $VirtualKey, $Label)
    $script:assistKeys.Add([int]$VirtualKey); $script:watchEvents.Add('키')
    if ($script:keyFailures -gt 0) { $script:keyFailures--; return $false }
    return $true
  }
  function Start-Sleep { param($Seconds, $Milliseconds) $script:watchEvents.Add($(if ($Milliseconds) { "${Milliseconds}ms" } else { "${Seconds}초" })) }
  $script:contentTag = $ContentTag
  $assistAutoOn = $AutoOn; $assistKey = 72; $assistPresses = 0; $unplayableReadFailed = $false; $Game = $fakeGame
  $script:assistReads = 0; $script:assistKeys.Clear(); $script:watchEvents.Clear(); $script:keyFailures = $KeyFailures; $script:logs.Clear()
  . $script:missDeclaration
  foreach ($stateItem in $States) {
    $script:nextAssistState = $stateItem
    $script:screenCaptureFailing = $false
    . $script:assistWatch
  }
  $script:watchMarker = [string]$watchReadFailed
  $noticeCount = @($script:logs | Where-Object { $_.StartsWith('[안내] 어시스트 스위치를 1분쯤 찾지 못했습니다') }).Count
  return ('판독 {0} · 키 {1} · 안내 {2} · 그 밖의 줄 {3}' -f $script:assistReads, $script:assistKeys.Count, $noticeCount, ($script:logs.Count - $noticeCount))
}
Assert-Case '§7 못 찾은 판독 29번 → 안내 없음' (Invoke-AssistWatch (@('unknown') * 29)) '판독 29 · 키 0 · 안내 0 · 그 밖의 줄 0'
Assert-Case '§7 30번째에 한 줄' (Invoke-AssistWatch (@('unknown') * 30)) '판독 30 · 키 0 · 안내 1 · 그 밖의 줄 0'
Assert-Case '§7 계속 못 찾아도 한 번의 대기에서 한 줄' (Invoke-AssistWatch (@('unknown') * 90)) '판독 90 · 키 0 · 안내 1 · 그 밖의 줄 0'
Assert-Case '§7 한 번 알아본 뒤에는 세지 않음 (컷신 · 쓰러짐으로 안 보이는 동안)' (Invoke-AssistWatch (@('on') + @('unknown') * 60)) '판독 61 · 키 0 · 안내 0 · 그 밖의 줄 0'
Assert-Case '§7 20번 못 찾다가 알아보면 처음부터 다시 세지 않음' (Invoke-AssistWatch (@('unknown') * 20 + @('on') + @('unknown') * 60)) '판독 81 · 키 0 · 안내 0 · 그 밖의 줄 0'
Assert-Case '§7 못 찾다가 꺼짐을 알아본 뒤에도 세지 않음' (Invoke-AssistWatch (@('unknown') * 29 + @('off') + @('unknown') * 60)) '판독 90 · 키 1 · 안내 0 · 그 밖의 줄 1'
Assert-Case '§7 화면을 못 뜬 판독은 세지 않음' (Invoke-AssistWatch (@('실패') * 60)) '판독 60 · 키 0 · 안내 0 · 그 밖의 줄 0'
Assert-Case '§7 29번 + 화면 실패 10번 → 아직 없음' (Invoke-AssistWatch (@('unknown') * 29 + @('실패') * 10)) '판독 39 · 키 0 · 안내 0 · 그 밖의 줄 0'
Assert-Case '§7 29번 + 화면 실패 10번 + 1번 → 한 줄' (Invoke-AssistWatch (@('unknown') * 29 + @('실패') * 10 + @('unknown'))) '판독 40 · 키 0 · 안내 1 · 그 밖의 줄 0'
Assert-Case '§7 사냥터는 안내하지 않음 (전투 그림이 없어 스위치가 늘 보이는지 모름)' (Invoke-AssistWatch (@('unknown') * 90) -ContentTag '[사냥터]') '판독 90 · 키 0 · 안내 0 · 그 밖의 줄 0'
Assert-Case '§7 사냥터도 꺼짐이면 누름 (감시 자체는 그대로)' (Invoke-AssistWatch @('off', 'on') -ContentTag '[사냥터]') '판독 2 · 키 1 · 안내 0 · 그 밖의 줄 2'
foreach ($countedTag in '[던전]', '[심층]') { Assert-Case "§7 $countedTag 은 어비스와 같이 셈" (Invoke-AssistWatch (@('unknown') * 30) -ContentTag $countedTag) '판독 30 · 키 0 · 안내 1 · 그 밖의 줄 0' }
Assert-Case "§7 '어시스트 자동 켜기' 를 끄면 판독도 안내도 없음" (Invoke-AssistWatch (@('unknown') * 60) -AutoOn $false) '판독 0 · 키 0 · 안내 0 · 그 밖의 줄 0'
[void](Invoke-AssistWatch @('on', '실패'))
$markerAfterFailure = $script:watchMarker
[void](Invoke-AssistWatch @('실패', 'on'))
Assert-Case '§7 감시에서 시작된 실패 표식: 판독이 화면을 못 뜸 → 참 / 화면을 뜸 → 거짓 (바닥 동결이 마감을 그대로 둘지 가름)' "$markerAfterFailure/$($script:watchMarker)" 'True/False'
[void](Invoke-AssistWatch @('off', 'on'))
Assert-Case '§7 꺼짐 → H → 켜짐 확인 (지금 줄 그대로)' ($script:logs -join ' / ') '[어비스] ASSIST 꺼짐 감지 - H키로 켬 / [어비스] ASSIST 켜짐 확인 (H 1회 입력)'
Assert-Case '§7 누른 키는 설정한 키 하나' ($script:assistKeys -join ',') '72'
[void](Invoke-AssistWatch @('off', 'on', 'unknown', '실패'))
Assert-Case '§7 키를 보내 본 회전만 2초 쉼 (화면이 바뀌기를 기다림)' ($script:watchEvents -join ' ') '판독 키 2초 판독 판독 판독'
[void](Invoke-AssistWatch @('off', 'off', 'on') -KeyFailures 1)
Assert-Case '§7 첫 키가 게임에 안 갔으면 세지 않고 다음 회전에 다시 누름' ('{0} | {1}' -f ($script:watchEvents -join ' '), ($script:logs -join ' / ')) `
  '판독 키 2초 판독 키 2초 판독 | [어비스] ASSIST 꺼짐 감지 - H키로 켬 / [어비스] ASSIST 켜짐 확인 (H 1회 입력)'
[void](Invoke-AssistWatch (@('unknown') * 30))
$missNotice = $script:logs -join ' / '

# ── §8. [진단] 한 줄 ──
Set-ReplayWindow -Width 1908 -Height 1076 -Dpi 96
$script:hudShapeLogged = @{}
$script:logs.Clear()
Write-HudShapeOnce -Game $fakeGame -Name '어시스트 스위치' -Found ([pscustomobject]@{ State = 'unknown'; Scale = 0.0 })
Assert-Case '§8 모르면 줄 없음' $script:logs.Count 0
Write-HudShapeOnce -Game $fakeGame -Name '어시스트 스위치' -Found ([pscustomobject]@{ State = 'off'; Scale = 1.3726 })
Assert-Case '§8 처음 알아본 순간 한 줄' ($script:logs -join ' / ') '[진단] 어시스트 스위치 알아봄: 꺼짐 · 배율 1.373 · 창 1908x1076·DPI 96'
Write-HudShapeOnce -Game $fakeGame -Name '어시스트 스위치' -Found ([pscustomobject]@{ State = 'on'; Scale = 1.37 })
Assert-Case '§8 같은 모양은 다시 적지 않음' $script:logs.Count 1
Write-HudShapeOnce -Game $fakeGame -Name '자동사냥 버튼' -Found ([pscustomobject]@{ State = 'on'; Scale = 1.36 })
Assert-Case '§8 다른 모양은 따로 한 줄' $script:logs[1] '[진단] 자동사냥 버튼 알아봄: 켜짐 · 배율 1.360 · 창 1908x1076·DPI 96'
$script:replayWindow = New-DrawnWindow -Width 1908 -Height 1076 -Dpi 96 -Scale 1.373 -Assist '꺼짐' -Hunt '네모'
try {
  Reset-ReplayState
  $script:hudShapeLogged = @{}
  foreach ($readCount in 1..2) { [void](Get-AssistState -Game $fakeGame); [void](Get-AutoHuntState -Game $fakeGame) }
  Assert-Case '§8 두 상태 함수가 실제로 이 줄을 남김 (두 번씩 판독해도 한 줄씩)' (($script:logs | ForEach-Object { $_ -replace '배율 1\.3\d\d', '배율 1.3대' }) -join ' / ') `
    '[진단] 어시스트 스위치 알아봄: 꺼짐 · 배율 1.3대 · 창 1908x1076·DPI 96 / [진단] 자동사냥 버튼 알아봄: 켜짐 · 배율 1.3대 · 창 1908x1076·DPI 96'
} finally { $script:replayWindow.Dispose(); $script:replayWindow = $null }

# ── §9. 배선 ──
$workerSource = Remove-SourceComments $workerText
Assert-Case '§9 워커: 클리어 대기 루프에 ASSIST 감시' `
  ($workerSource -match 'if \(\$assistAutoOn -and -not \$script:screenCaptureFailing -and -not \$unplayableReadFailed\)[\s\S]{0,200}Get-AssistState -Game') $true
Assert-Case '§9 워커: 자동사냥 감시의 조건 글' `
  ($workerSource -match 'if \(\$reviveResumeKey -gt 0 -and -not \$script:screenCaptureFailing -and -not \$unplayableReadFailed\)[\s\S]{0,200}Get-AutoHuntState -Game') $true
Assert-Case '§9 워커: off 일 때만 키 입력 (2026-08-11 ④ 검증 입력 격상)' `
  ($workerSource -match "assistState -eq 'off'[\s\S]{0,700}Press-KeyVerified -Game \`$Game -VirtualKey \(\[byte\]\`$assistKey\)") $true
Assert-Case '§9 워커: 두 상태 함수의 이름은 정의와 감시 한 곳씩 (다른 데서 부르지 않음 · 대소문자 안 가림)' `
  ('{0}/{1}' -f [regex]::Matches($workerSource, '(?i)Get-AssistState\b').Count, [regex]::Matches($workerSource, '(?i)Get-AutoHuntState\b').Count) '2/2'
Assert-Case '§9 워커: assist 설정 로드(기본 켬/H키)' `
  ($workerSource -match "@\('assist', 'autoEnable'\) \`$true" -and $workerSource -match "@\('assist', 'key'\) 72") $true
$configText = [IO.File]::ReadAllText((Join-Path $projectRoot 'config.json'))
Assert-Case '§9 옛 좌표 이름이 워커와 설정에 남지 않음 (창 크기 비율로 늘려 보던 점)' `
  ([regex]::Matches($workerText + $configText, '(?i)autoHuntIcon|assistToggle|Get-AssistStateFromColors').Count) 0
$guiSource = Remove-SourceComments ([IO.File]::ReadAllText((Join-Path $projectRoot 'mabinogi_gui.ps1')))
Assert-Case '§9 GUI: 체크박스 저장/로드' `
  (($guiSource -match '\$cfg\.assist\.autoEnable = \[bool\]\$chkAssist\.Checked') -and
   ($guiSource -match '\$chkAssist\.Checked = ConvertTo-StrictBoolean \$cfg\.assist\.autoEnable')) $true
Assert-Case '§9 GUI: 마이그레이션 섹션 목록에 assist' ($guiSource -match "'deepCustomRepeat', 'lifeCustomRepeat', 'assist', 'life', 'etc'\)") $true   # v2.0.0 life + 2026-08-15 etc(기타) 섹션 추가
$noticeName = [regex]::Match($missNotice, "쓰지 않으면 '([^']+)'를 꺼 두세요").Groups[1].Value
Assert-Case '§9 안내가 끄라고 가리키는 이름 = 화면의 체크박스 글' ('{0} | {1}' -f $noticeName, [regex]::Match($guiSource, '\$chkAssist\.Text = ''([^'']+)''').Groups[1].Value) '어시스트 자동 켜기 | 어시스트 자동 켜기 (H)'

exit $fails
