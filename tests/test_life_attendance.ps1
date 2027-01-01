# 캐러 간 곳의 출석체크 화면 · 채집 진단 그림의 이름 (2026-12-30 신설)
#
# 아침 6시가 지나 마을에 처음 들어서면 마을 사람 인사 → 출석부 → 출석 완료가 차례로 뜨고, 스텔라 픽과 이벤트 안내가 따라 뜨기도 합니다. 채집이 이것을 넘기지 못해 10분 뒤 멈출 판이었습니다 (2026-12-29 글란).
#   §1 마을 사람 대화 : 이름표의 길이와 말풍선 색의 진리표 (창 모양 아홉 · 문턱 · 조건을 하나씩 어긴 것)
#   §2 고르기        : 읽힌 글마다 어느 화면으로 보고 무엇을 누르려 하는지
#   §3 한 걸음       : 언제 세고 · 찍고 · 누르고 · 횟수를 쓰는지
#   §4 진단 그림     : 이름을 따로 준 그림은 그 이름끼리만 지움 (소멸 판정 근거가 오류 그림을 밀어내던 것)
#   §5 저장 그림     : 화면마다 워커의 진짜 함수로 읽어 무엇을 누르는지. 큰 창은 그림이 두 장뿐이라 1272 그림을 다른 창 모양으로 옮긴 흉내도 봄
# 한 판 전체의 흐름(누른 뒤 끝까지 캐는지 · 수를 못 보고 사라지면 다시 캐는지)은 tests\test_life_gather.ps1 의 'daily-*' 장면입니다.
# 던전이미지 폴더나 글자 읽는 엔진이 없으면 §5 만 SKIP, 폴더가 있는데 목록 그림이 없으면 FAIL.
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  $actualText = $(if ($null -eq $Actual) { '$null' } else { "$Actual" })
  if ($actualText -ceq "$Expect") { "OK   {0}: {1}" -f $Name, $actualText }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $actualText, $Expect; $script:fails++ }
}
Add-Type -AssemblyName System.Drawing
# 가짜 창. 커서와 누르기 함수는 아예 없어, 그쪽으로 새면 오류로 끝납니다
Add-Type -TypeDefinition @"
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static int WindowWidth = 1272, WindowHeight = 717;
  public static bool GetWindowRect(IntPtr windowHandle, out RECT rect) { rect = new RECT(); rect.Right = WindowWidth; rect.Bottom = WindowHeight; return true; }
  public static bool IsIconic(IntPtr windowHandle) { return false; }
}
"@
$fakeGame = [System.Diagnostics.Process]::GetCurrentProcess()   # 함수의 형식이 Process 라 이 프로세스를 넘깁니다 - 창은 위 가짜 클래스가 답합니다
$config = $null
function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }
$script:keepScreenshots = 10      # 그림 보관 수만 §4 가 바꿉니다
function Get-ConfigInteger { param([object]$Root, [string[]]$Path, $Default, $Minimum, $Maximum) return $(if ($Path[-1] -eq 'keepScreenshots') { $script:keepScreenshots } else { $Default }) }
$script:logLines = New-Object System.Collections.Generic.List[string]
function Write-RunLog { param([string]$Message) $script:logLines.Add($Message) }
function Start-Sleep { param([double]$Seconds, [int]$Milliseconds) }
foreach ($name in @('$referenceWidth', '$referenceHeight', '$ptClearCenter', '$rgHomeEndEsc', '$rgEventSkip', '$rgClearExit', '$rgEventReward', '$rgStellaTitle', '$rgStellaPickBtn', '$ptStellaCard', '$ptStellaClose',
    '$rgDgTitle', '$lifeStellaWord', '$rgLifeStellaGuide', '$ptLifeStellaPick', '$rgEventCloseBtn', '$rgLifeCloseGlyph', '$lifeHiddenReadsLong', '$lifeAttendancePressLimit')) { Invoke-Expression (Get-SourceAssignmentText -Path $workerPath -Name $name) }
$sourceDefinitions = @{}
$loadNames = @('Get-BitmapBgraBytes', 'Resolve-NpcGreeting', 'Test-NpcGreetingScreen', 'Test-AttendanceDoneScreen', 'Get-LifeStellaCloseStep', 'Get-LifeAttendanceStep', 'Step-LifeHiddenScreen', 'Test-HomeEndEscHud', 'Get-GameRegionCapture',
  'Get-ScaledScreenPoint', 'Get-GameRegionOcrText', 'Get-GameRegionOcrWords', 'Invoke-OcrOnBitmap', 'Await-WinRt', 'Find-GameTextPoint', 'Get-GameOcrText', 'Close-QuestRewardScreen', 'Get-InputSkipText', 'Write-LifeDiagnostics',
  'Get-LifeCloseGlyphHit', 'Find-LifeCloseGlyph')
$loadedTexts = @(Get-SourceFunctionDefinitions -Path $workerPath -Names $loadNames)
for ($i = 0; $i -lt $loadNames.Count; $i++) { $sourceDefinitions[$loadNames[$i]] = $loadedTexts[$i] }
foreach ($name in @('Get-BitmapBgraBytes', 'Resolve-NpcGreeting')) { Invoke-Expression $sourceDefinitions[$name] }

# ── §1. 마을 사람 대화 ──
function New-TalkPixels {
  # 판독이 뜨는 칸(기준 (400,78) 345x92)의 그림. 네모는 기준 좌표 @(왼쪽, 오른쪽, 위, 아래) - 판독이 창 크기에 맞춰 이 크기로 줄여 오므로 그대로 그립니다
  param($Label, $Bubble, [int[]]$Ground = @(90, 90, 90))
  $bitmap = New-Object System.Drawing.Bitmap(345, 92, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
  try {
    $graphics.Clear([System.Drawing.Color]::FromArgb($Ground[0], $Ground[1], $Ground[2]))
    foreach ($part in @(@($Bubble, 255, 255, 255), @($Label, 168, 204, 0))) {      # 이름표가 말풍선의 위쪽 테두리를 덮습니다
      if ($null -eq $part[0]) { continue }
      $brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb($part[1], $part[2], $part[3]))
      $graphics.FillRectangle($brush, ($part[0][0] - 400), ($part[0][2] - 78), ($part[0][1] - $part[0][0]), ($part[0][3] - $part[0][2]))
      $brush.Dispose()
    }
    return (Get-BitmapBgraBytes -Bitmap $bitmap)
  } finally { $graphics.Dispose(); $bitmap.Dispose() }
}
# 말풍선은 화면 위쪽 가운데에 붙어 배율로만 커집니다. 1272x717(100%)과 1914x1079(150%)에서 잰 자리로 나머지 창 모양을 셈한 것 (이름표 · 말풍선의 기준 좌표).
# 고양이 상인과 고스트 등록 안내는 말풍선이 같고 이름표만 두 배쯤 깁니다
foreach ($shape in @(
    @{ N = '1272x717 (100%)'; L = @(506, 559, 98, 122); B = @(477, 795, 108, 209) }, @{ N = '1276x719 (150%)'; L = @(509, 561, 110, 134); B = @(481, 791, 120, 218) },
    @{ N = '1272x717 (150%)'; L = @(509, 561, 110, 134); B = @(481, 791, 120, 218) }, @{ N = '1914x1079 (150%)'; L = @(519, 566, 90, 112); B = @(492, 780, 99, 190) },
    @{ N = '1908x1076 (150%)'; L = @(519, 566, 90, 112); B = @(492, 780, 100, 191) }, @{ N = '1908x1076 (100%)'; L = @(517, 565, 82, 104); B = @(490, 782, 91, 184) },
    @{ N = '1908x1076 (작은 배치)'; L = @(503, 558, 89, 113); B = @(474, 798, 99, 202) }, @{ N = '1788x1008 (100%)'; L = @(517, 566, 83, 105); B = @(490, 782, 92, 185) },
    @{ N = '1810x1020 (작은 배치)'; L = @(504, 558, 90, 114); B = @(474, 798, 100, 203) })) {
  $longLabel = @($shape.L[0], (2 * $shape.L[1] - $shape.L[0]), $shape.L[2], $shape.L[3])
  Assert-Case "§1 창 모양 $($shape.N): 이름표와 말풍선 / 이름표가 두 배로 김 / 이름표만 / 말풍선만" ((@((New-TalkPixels -Label $shape.L -Bubble $shape.B), (New-TalkPixels -Label $longLabel -Bubble $shape.B),
        (New-TalkPixels -Label $shape.L), (New-TalkPixels -Bubble $shape.B)) | ForEach-Object { Resolve-NpcGreeting -Pixels $_ }) -join '/') 'True/False/False/False'
}
Assert-Case '§1 말이 길어 이름표가 왼쪽으로 감 (본 것 가운데 가장 왼쪽 x 430) / 뒤가 눈밭인데 이름표가 없음 / 뒤가 이름표와 같은 색의 풀밭' ((@((New-TalkPixels -Label @(430, 483, 98, 122) -Bubble @(401, 870, 108, 209)),
      (New-TalkPixels -Ground @(255, 255, 255)), (New-TalkPixels -Bubble @(477, 795, 108, 209) -Ground @(168, 204, 0))) | ForEach-Object { Resolve-NpcGreeting -Pixels $_ }) -join '/') 'True/False/False'
function Get-PointVerdict {
  # 재는 점을 정확히 이만큼만 칠한 그림의 판정. 이름표 = 세로줄 번호(0 ~ 119)마다 28점 가운데 $Rows 점, 말풍선 = 75x23점 가운데 $BubblePoints 점. 왼쪽 위부터 칠하고 -FromEnd 면 오른쪽 아래부터. 색은 @(빨강, 초록, 파랑)
  param([int[]]$Columns = (40..66), [int]$Rows = 28, [int]$BubblePoints = 1725, [int[]]$LabelColor = @(168, 204, 0), [int[]]$BubbleColor = @(255, 255, 255), [switch]$FromEnd)
  $bytes = New-Object byte[] (1380 * 92)
  $paint = { param([int]$X, [int]$Y, $Color) $at = $Y * 1380 + $X * 4; $bytes[$at] = $Color[2]; $bytes[$at + 1] = $Color[1]; $bytes[$at + 2] = $Color[0] }
  foreach ($column in $Columns) { for ($i = 0; $i -lt $Rows; $i++) { & $paint (2 * $column) $(if ($FromEnd) { 56 - 2 * $i } else { 2 + 2 * $i }) $LabelColor } }
  for ($i = 0; $i -lt $BubblePoints; $i++) { $point = $(if ($FromEnd) { 1724 - $i } else { $i }); & $paint (190 + 2 * ($point % 75)) (44 + 2 * [Math]::Floor($point / 75)) $BubbleColor }
  return (Resolve-NpcGreeting -Pixels ([pscustomobject]@{ Bytes = $bytes; Stride = 1380; Width = 345; Height = 92 }))
}
foreach ($pointCase in @(
    @{ N = '이름표 길이 30 / 28'; In = @{ Columns = 40..54 }; Out = @{ Columns = 40..53 } }, @{ N = '이름표 길이 80 / 82'; In = @{ Columns = 30..69 }; Out = @{ Columns = 30..70 } },
    @{ N = '세로줄마다 4점 / 3점'; In = @{ Rows = 4 }; Out = @{ Rows = 3 } }, @{ N = '〃 띠의 아래쪽 끝부터'; In = @{ Rows = 4; FromEnd = $true }; Out = @{ Rows = 3; FromEnd = $true } },
    @{ N = '글자 틈 세 줄은 이어짐(길이 36) / 네 줄은 끊김(14와 16)'; In = @{ Columns = @(40..46) + @(50..57) }; Out = @{ Columns = @(40..46) + @(51..58) } },
    @{ N = '떨어진 연두가 함께 있으면 가장 긴 것으로: 이름표가 김 / 그 연두가 김'; In = @{ Columns = @(0..5) + @(40..66) + @(80..90) }; Out = @{ Columns = @(0..45) + @(60..86) } },
    @{ N = '띠의 왼쪽 끝에 놓임 / 오른쪽 끝에서 잘려 짧음'; In = @{ Columns = 0..26 }; Out = @{ Columns = 106..119 } }, @{ N = '띠의 오른쪽 끝에 놓임 / 오른쪽 끝까지 이어진 긴 것'; In = @{ Columns = 93..119 }; Out = @{ Columns = 79..119 } },
    @{ N = '말풍선 860점 / 859점'; In = @{ BubblePoints = 860 }; Out = @{ BubblePoints = 859 } }, @{ N = '〃 재는 칸의 오른쪽 아래 끝부터'; In = @{ BubblePoints = 860; FromEnd = $true }; Out = @{ BubblePoints = 859; FromEnd = $true } },
    @{ N = '이름표 색: 초록 150 / 149'; In = @{ LabelColor = @(120, 150, 0) }; Out = @{ LabelColor = @(120, 149, 0) } }, @{ N = '〃 초록 - 파랑 90 / 89'; In = @{ LabelColor = @(168, 204, 114) }; Out = @{ LabelColor = @(168, 204, 115) } },
    @{ N = '〃 초록 - 빨강 15 / 14'; In = @{ LabelColor = @(189, 204, 0) }; Out = @{ LabelColor = @(190, 204, 0) } }, @{ N = '〃 빨강 110 / 109'; In = @{ LabelColor = @(110, 204, 0) }; Out = @{ LabelColor = @(109, 204, 0) } })) {
  $inArgs = $pointCase.In; $outArgs = $pointCase.Out
  Assert-Case "§1 $($pointCase.N)" ('{0}/{1}' -f (Get-PointVerdict @inArgs), (Get-PointVerdict @outArgs)) 'True/False'
}
Assert-Case '§1 말풍선 색: 셋 다 235 / 빨강 · 초록 · 파랑이 하나씩 234' ((@(@(235, 235, 235), @(234, 255, 255), @(255, 234, 255), @(255, 255, 234)) | ForEach-Object { Get-PointVerdict -BubbleColor $_ }) -join '/') 'True/False/False/False'
# 위 그림들은 이 칸을 떴다고 치고 그린 것입니다. 화면을 못 떴으면 거짓 - 오류로 끝나면 채집이 멈춥니다. 뜬 그림은 치웁니다 (3초마다 하나씩이라 안 치우면 쌓임)
Invoke-Expression $sourceDefinitions['Test-NpcGreetingScreen']
function Get-GameRegionCapture { param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale) $script:captureArea = "$ReferenceX,$ReferenceY ${RegionWidth}x$RegionHeight x$Scale"; return $script:captureResult }
$script:captureResult = $null; $noCapture = Test-NpcGreetingScreen -Game $fakeGame
$script:captureResult = @{ Bitmap = (New-Object System.Drawing.Bitmap(345, 92, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)) }; $blankCapture = Test-NpcGreetingScreen -Game $fakeGame
function Get-BitmapFate {
  # 뜬 그림을 치웠는지. 속성(Width)을 읽으면 치운 그림에서도 오류가 안 나 늘 '남음' 이 됩니다 - 화소를 읽어 봅니다. 그림이 아예 없으면 화소 읽기도 오류라 따로 가립니다
  param($Bitmap)
  if ($Bitmap -isnot [System.Drawing.Bitmap]) { return '그림 없음' }
  try { [void]$Bitmap.GetPixel(0, 0); return '남음' } catch { return '치움' }
}
Assert-Case '§1 뜨는 칸 · 못 떴을 때 / 빈 그림 · 뜬 그림을 치움' "$script:captureArea · $noCapture/$blankCapture · $(Get-BitmapFate $script:captureResult.Bitmap)" '400,78 345x92 x1 · False/False · 치움'

# ── §2. 고르기 ── (읽는 함수와 X 찾기는 대역, 출석 완료 판별과 닫는 걸음은 본체. 읽은 칸을 이름으로 적어 어디를 읽었는지도 봄)
foreach ($name in @('Test-AttendanceDoneScreen', 'Get-LifeStellaCloseStep', 'Get-LifeAttendanceStep')) { Invoke-Expression $sourceDefinitions[$name] }
$ocrKoreanEngine = $null
$script:pick = $null
$readAreas = @{ corner = $rgEventSkip; reward = $rgEventReward; title = $rgStellaTitle; title2 = $rgDgTitle; button = $rgStellaPickBtn; guide = $rgLifeStellaGuide; close = $rgEventCloseBtn }
function Get-ReadName {
  param([int]$X, [int]$Y, [int]$Width, [int]$Height)
  foreach ($key in $readAreas.Keys) { if (($readAreas[$key] -join ',') -eq "$X,$Y,$Width,$Height") { return $key } }
  return "모르는칸($X,$Y,$Width,$Height)"
}
function Test-NpcGreetingScreen { param($Game) $script:pick.Reads += 'talk'; return [bool]$script:pick.talk }
function Get-GameOcrText { param($Game) $script:pick.Reads += 'bottom'; return [string]$script:pick.bottom }
function Get-GameRegionOcrText { param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale, $Engine) $area = Get-ReadName $ReferenceX $ReferenceY $RegionWidth $RegionHeight; $script:pick.Reads += $area; return [string]$script:pick[$area] }
function Get-GameRegionOcrWords {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight)
  $area = Get-ReadName $ReferenceX $ReferenceY $RegionWidth $RegionHeight; $script:pick.Reads += $area
  $x, $y = $(switch ($area) { 'button' { 940, 657 } 'close' { 300, 640 } default { 1150, 67 } })
  foreach ($word in @($script:pick[$area] | Where-Object { $_ })) { @{ Text = $word; X = $x; Y = $y }; $x += 60 }
}
function Get-LifeCloseGlyphHit { param($Game) $script:pick.Reads += 'x'; $at = $script:pick.x; return $(if ($at) { @{ Found = $true; ReferenceX = $at[0]; ReferenceY = $at[1] } } else { @{ Found = $false; ReferenceX = 0; ReferenceY = 0 } }) }
function Get-GameRegionCapture {
  # 단추의 색: 뜬 칸의 가운데 한 점만 그 색이고 둘레는 검정입니다. 화면을 못 떴으면 진짜처럼 판독 번호를 올리고 빈 값을 줍니다
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale)
  $script:pick.Reads += "color($ReferenceX,$ReferenceY ${RegionWidth}x$RegionHeight x$Scale)"
  if ($script:pick.color -isnot [array]) { $script:captureFailSerial = 1 + [int]$script:captureFailSerial; return $null }
  $patch = New-Object System.Drawing.Bitmap(($RegionWidth * $Scale), ($RegionHeight * $Scale), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $patch.SetPixel([Math]::Floor($patch.Width / 2), [Math]::Floor($patch.Height / 2), [System.Drawing.Color]::FromArgb($script:pick.color[0], $script:pick.color[1], $script:pick.color[2]))
  $script:pick.Patch = $patch
  return @{ Bitmap = $patch }
}
function Get-StateText { param([hashtable]$State) return ('{0}|{1}|{2}|{3}|{4}' -f (($State.Seen.Keys | Sort-Object | ForEach-Object { "$_=$($State.Seen[$_])" }) -join ' '), $State.Last, $State.HiddenReads, $State.CountUnseen, $State.Count) }
function Invoke-Pick {
  # 돌려주는 글 = '이름 · 누르는 말 · 누를 자리(또는 키)'. 못 알아보면 '없음'. $Screen = 화면마다 읽히는 것, $Seen = 이 시도에서 화면마다 누른 수, $Last = 방금 넘긴 화면,
  # $HiddenReads = 앞에서 이어서 못 넘긴 판독 수, $CountUnseen = 넘긴 뒤 아직 캔 수를 못 봤는지
  param([hashtable]$Screen, [hashtable]$Seen = @{}, [string]$Last = '', [int]$HiddenReads = 0, [bool]$CountUnseen = $false)
  $script:pick = @{ Reads = @(); color = @(15, 181, 116) }      # 단추의 초록 (10-02 그림)
  foreach ($key in $Screen.Keys) { $script:pick[$key] = $Screen[$key] }
  $pickState = @{ Seen = $Seen; Last = $Last; HiddenReads = $HiddenReads; CountUnseen = $CountUnseen }; $stateBefore = Get-StateText $pickState
  $output = @(Get-LifeAttendanceStep -Game $fakeGame -State $pickState)
  if ($output.Count -ne 1) { return "값을 $($output.Count)개 내보냄" }
  if ((Get-StateText $pickState) -cne $stateBefore) { return '셈을 바꿈' }
  if ($null -eq $output[0]) { return '없음' }
  return "$($output[0].Name) · $($output[0].How) · $(if ($output[0].Key) { "키 $($output[0].Key)" } else { $output[0].Point -join ',' })"
}
$talkName = '마을 사람 대화'; $talkPick = '마을 사람 대화 · 가운데를 누름 · 636,358'; $bookPick = "출석부 · '건너뛰기' 를 누름 · "; $donePick = '출석 완료 · Space 를 누름 · 키 32'
$cardPick = '스텔라 픽 카드 · 가운데 카드를 누름 · 640,420'; $confirmPick = "스텔라 픽 확정 · '스텔라 픽' 단추를 누름 · "; $closePick = '스텔라 픽 닫기 · 닫기(X)를 누름 · 1229,67'
$seenX = @(1233, 53); $closeSeen = '스텔라 픽 닫기 · 닫기(X)를 누름 · 1233,53'; $eventPick = "이벤트 안내 · '닫기' 를 누름 · "      # 보이는 X 는 정해 둔 자리와 다른 곳에 둠 (1908 창에서 잰 자리)
$bottomText = '아이템을 누르면 상세 정보를 볼 수 있습니다 확인'; $guideText = '아래 세 장의 카드 중에서 오늘의 스텔라 픽을 골라주세요!'
$readToEnd = 'talk corner bottom title title2 button guide'; $rewardToEnd = 'talk corner bottom reward title title2 button guide'
foreach ($pickCase in @(
    @{ N = '마을 사람 대화 (다른 칸은 안 읽음)'; S = @{ talk = $true; corner = @('출석부', '건너뛰기') }; X = $talkPick; R = 'talk' },
    @{ N = "출석부면 '건너뛰기' 글자의 자리"; S = @{ corner = @('출석부', '건너뛰기') }; X = "${bookPick}1210,67"; R = 'talk corner' },
    @{ N = '〃 두 낱말이 붙어 읽혀도'; S = @{ corner = @('출석부건너뛰기') }; X = "${bookPick}1150,67" },
    @{ N = "〃 '건너' 가 둘이면 '출석' 뒤의 것"; S = @{ corner = @('건너', '출석부', '건너뛰기') }; X = "${bookPick}1270,67" },
    @{ N = "'건너' 만 읽히면 출석부로 보지 않음 (다른 장면의 건너뛰기)"; S = @{ corner = @('건너뛰기') }; X = '없음'; R = $readToEnd },
    @{ N = '〃 방금 넘긴 것이 마을 사람 대화면 출석부'; S = @{ corner = @('건너뛰기') }; Seen = @{ $talkName = 1 }; Last = $talkName; X = "${bookPick}1150,67" },
    @{ N = '〃 방금 누른 것이 출석부 자신이어도 (한 번에 안 먹힘)'; S = @{ corner = @('건너뛰기') }; Seen = @{ $talkName = 1; '출석부' = 1 }; Last = '출석부'; X = "${bookPick}1150,67" },
    @{ N = '〃 대화를 넘겼어도 그 뒤 캐는 화면이 돌아왔으면 (방금 넘긴 것이 비었으면) 아님'; S = @{ corner = @('건너뛰기') }; Seen = @{ $talkName = 1; '출석부' = 1 }; X = '없음' },
    @{ N = '〃 방금 넘긴 것이 다른 화면이면 아님'; S = @{ corner = @('건너뛰기') }; Seen = @{ $talkName = 1; '출석부' = 1; '출석 완료' = 1 }; Last = '출석 완료'; X = '없음' },
    @{ N = "'건너' 가 '출석' 앞에만 있으면 아님"; S = @{ corner = @('건너뛰기', '출석부') }; X = '없음' },
    @{ N = "'건너' 가 두 낱말로 갈라지면 누를 자리를 몰라 아님"; S = @{ corner = @('출석부', '건', '너뛰기') }; Seen = @{ $talkName = 1 }; Last = $talkName; X = '없음' },
    @{ N = "'출석' 만 읽히면 아님"; S = @{ corner = @('출석부', '보기') }; Seen = @{ $talkName = 1 }; Last = $talkName; X = '없음' },
    @{ N = '출석 완료 (위아래 글이 모두 읽힘)'; S = @{ bottom = $bottomText; reward = '출석 완료 우편으로 지원품이 지급되었습니다.' }; X = $donePick; R = 'talk corner bottom reward' },
    @{ N = "〃 아래는 '아이템을 누르' 만, 위는 '출석' 만"; S = @{ bottom = '아이템을 누르면'; reward = '출석 완' }; X = $donePick },
    @{ N = "〃 아래는 '상세 정보' 만, 위는 '지원' 만 (큰 창에서 읽힌 기록이 있는 낱말은 이것뿐)"; S = @{ bottom = '상세 정보'; reward = '으로 지원품' }; X = $donePick },
    @{ N = "〃 '지원' 이 깨져 위는 '우편 · 지급' 만"; S = @{ bottom = $bottomText; reward = '우편으로 지윈품이 지급되었습니다.' }; X = $donePick },
    @{ N = "〃 다른 보상 화면에 '지원' 이 있어도 (그 '확인' 의 키도 Space 라 하는 일이 같음)"; S = @{ bottom = $bottomText; reward = '모험가 지원 상자' }; X = $donePick },
    @{ N = '다른 보상 화면은 아님 (정리가 닫음)'; S = @{ bottom = $bottomText; reward = '퀘스트 클리어!!! [주간 목표] 모험가 길드의 정기 의뢰' }; X = '없음'; R = $rewardToEnd },
    @{ N = "위 글이 '우편' 하나뿐이면 아님"; S = @{ bottom = $bottomText; reward = '우편으로 보냈습니다' }; X = '없음' },
    @{ N = "위 글이 '지급' 하나뿐이면 아님"; S = @{ bottom = $bottomText; reward = '보상이 지급되었습니다' }; X = '없음' },
    @{ N = '아래 글이 없으면 위 글은 읽지도 않음'; S = @{ reward = '출석 완료 우편으로 지원품이 지급되었습니다.' }; X = '없음'; R = $readToEnd },
    @{ N = '스텔라 픽 카드 (왼쪽 위 제목)'; S = @{ title = '오늘의 스텔라 픽' }; X = $cardPick; R = 'talk corner bottom title' }, @{ N = "〃 '픽' 이 깨져도"; S = @{ title = '오늘의스텔라픅' }; X = $cardPick },
    @{ N = '〃 첫 칸에서 잘려 안 읽히면 위로 넓은 칸 (큰 창)'; S = @{ title2 = '오늘의스텔라:' }; X = $cardPick; R = 'talk corner bottom title title2' }, @{ N = '〃 첫 칸에 깨진 조각만 읽혔어도'; S = @{ title = '으느이스데긔'; title2 = '오늘의스텔라•' }; X = $cardPick },
    @{ N = "〃 '스밀라' 로 읽혀도 (저장 그림 11장 중 2장)"; S = @{ title = '스밀라,' }; X = $cardPick },
    @{ N = '제목 칸의 다른 글은 아님'; S = @{ title = '스밀대미지출가'; title2 = '오늘의 미션' }; X = '없음' },
    @{ N = "제목이 '오늘의 스텔라그램' 이어도 아님 (첫 칸에서도 넓은 칸에서도)"; S = @{ title = '오늘의스텔라그램'; title2 = '오늘의 스밀라그램' }; X = '없음'; R = $readToEnd },
    @{ N = "메뉴의 '스텔라그램' 창은 아님"; S = @{ title = '스텔라그램'; title2 = '스밀라그램'; button = @('스텔라그램'); guide = '스텔라그램에서 친구를 골라 보세요' }; X = '없음'; R = $readToEnd },
    @{ N = '스텔라 픽 확정 (단추의 글자 자리)'; S = @{ button = @('Space', '스텔라', '픽'); guide = $guideText }; X = "${confirmPick}1000,657"; R = $readToEnd },
    @{ N = '〃 위쪽 글을 못 읽어도'; S = @{ button = @('스텔라') }; X = "${confirmPick}940,657" }, @{ N = "〃 단추가 '스밀라' 로 읽혀도"; S = @{ button = @('스밀라') }; X = "${confirmPick}940,657" },
    @{ N = "〃 위쪽 글이 '스밀라' 로 읽혀도"; S = @{ guide = '아래세장의카드중에서오늘의스밀라픽을골라주세요' }; X = "${confirmPick}880,657" },
    @{ N = '〃 단추의 글자를 못 읽었으면 위쪽 글로 알아보고, 단추의 초록이 보이는 자리'; S = @{ guide = $guideText }; X = "${confirmPick}880,657"; R = "$readToEnd color(878,655 5x5 x1)" },
    @{ N = '〃 그 자리가 단추의 초록이 아니면 닫기 - 보이는 X 의 자리'; S = @{ guide = $guideText; color = @(12, 14, 30); x = $seenX }; X = $closeSeen; R = "$readToEnd color(878,655 5x5 x1) x" },
    @{ N = '〃 〃 X 를 못 찾으면 정해 둔 자리'; S = @{ guide = $guideText; color = @(12, 14, 30) }; X = $closePick },
    @{ N = '〃 그 자리를 못 떴으면 닫지 않고 아무것도 안 고름 (이 회전은 한 걸음이 버림)'; S = @{ guide = $guideText; color = '못 뜸' }; X = '없음' },
    @{ N = "위쪽 글에 '골라' 가 없으면 아님"; S = @{ guide = '오늘의 스텔라 픽' }; X = '없음' },
    @{ N = '카드를 한 번 눌렀는데 그대로면 다시 카드 (X 는 안 봄)'; S = @{ title = '오늘의 스텔라 픽'; x = $seenX }; Seen = @{ '스텔라 픽 카드' = 1 }; X = $cardPick; R = 'talk corner bottom title' },
    @{ N = '카드를 두 번 눌러도 그대로면 닫기 - 보이는 X 의 자리'; S = @{ title = '오늘의 스텔라 픽'; x = $seenX }; Seen = @{ '스텔라 픽 카드' = 2 }; X = $closeSeen; R = 'talk corner bottom title x' },
    @{ N = '〃 X 를 못 찾으면 정해 둔 자리'; S = @{ title = '오늘의 스텔라 픽' }; Seen = @{ '스텔라 픽 카드' = 2 }; X = $closePick },
    @{ N = '카드가 두 번째에 먹혀 넘어갔으면 확정부터'; S = @{ button = @('스텔라') }; Seen = @{ '스텔라 픽 카드' = 2 }; X = "${confirmPick}940,657" },
    @{ N = '확정을 한 번 눌렀는데 그대로면 다시 확정'; S = @{ button = @('스텔라') }; Seen = @{ '스텔라 픽 카드' = 1; '스텔라 픽 확정' = 1 }; X = "${confirmPick}940,657" },
    @{ N = '확정을 두 번 눌러도 그대로면 닫기'; S = @{ button = @('스텔라') }; Seen = @{ '스텔라 픽 카드' = 1; '스텔라 픽 확정' = 2 }; X = $closePick },
    @{ N = '닫기를 누른 뒤 카드 화면으로 돌아가면 다시 고르지 않고 닫기'; S = @{ title = '오늘의 스텔라 픽' }; Seen = @{ '스텔라 픽 카드' = 1; '스텔라 픽 확정' = 2; '스텔라 픽 닫기' = 1 }; X = $closePick },
    @{ N = '〃 확정 화면이 그대로여도 닫기'; S = @{ button = @('스텔라') }; Seen = @{ '스텔라 픽 닫기' = 1 }; X = $closePick },
    @{ N = '닫기를 보기만 하고 아직 안 눌렀으면 확정'; S = @{ button = @('스텔라') }; Seen = @{ '스텔라 픽 카드' = 1; '스텔라 픽 닫기' = 0 }; X = "${confirmPick}940,657" },
    # 아는 글이 하나도 없는 화면. 넘긴 뒤 아직 캔 수를 못 봤을 때(Unseen)만 둘을 더 봅니다. Hidden = 앞에서 이어서 못 넘긴 판독 수
    @{ N = "넘긴 뒤 아직 수를 못 봤고 '닫기' 가 읽히면 이벤트 안내 (그 글자의 자리)"; S = @{ close = @('자세히', '닫기') }; Unseen = $true; X = "${eventPick}360,640"; R = "$readToEnd close" },
    @{ N = '〃 넘긴 것이 없으면 읽지도 않음 (사용자가 연 창일 수 있음)'; S = @{ close = @('닫기'); x = $seenX }; Hidden = 5; X = '없음'; R = $readToEnd },
    @{ N = "〃 '닫기' 가 없으면 아님 ('오늘 그만 보기' 만 있는 창)"; S = @{ close = @('오늘', '그만', '보기') }; Unseen = $true; X = '없음'; R = "$readToEnd close" },
    @{ N = '〃 스텔라 픽 단추가 읽히면 그것이 먼저'; S = @{ button = @('스텔라'); close = @('닫기') }; Unseen = $true; X = "${confirmPick}940,657"; R = $readToEnd },
    @{ N = '방금 넘긴 것이 스텔라 픽 카드인데 모르는 화면이 이어지면 (앞의 못 넘긴 판독 둘) 보이는 X 로 닫음'; S = @{ x = $seenX }; Last = '스텔라 픽 카드'; Hidden = 2; Unseen = $true; X = $closeSeen; R = "$readToEnd close x" },
    @{ N = '〃 앞의 못 넘긴 판독이 하나뿐이면 더 기다림'; S = @{ x = $seenX }; Last = '스텔라 픽 카드'; Hidden = 1; Unseen = $true; X = '없음'; R = "$readToEnd close" },
    @{ N = '〃 X 가 안 보이면 정해 둔 자리를 누르지 않음'; S = @{}; Last = '스텔라 픽 카드'; Hidden = 2; Unseen = $true; X = '없음'; R = "$readToEnd close x" },
    @{ N = '〃 방금 넘긴 것이 확정이어도 닫음'; S = @{ x = $seenX }; Last = '스텔라 픽 확정'; Hidden = 2; Unseen = $true; X = $closeSeen }, @{ N = '〃 방금 넘긴 것이 닫기 자신이어도 닫음'; S = @{ x = $seenX }; Last = '스텔라 픽 닫기'; Hidden = 2; Unseen = $true; X = $closeSeen },
    @{ N = '〃 그 뒤 캐는 화면이 돌아왔으면 (방금 넘긴 것이 비었으면) 아님'; S = @{ x = $seenX }; Seen = @{ '스텔라 픽 카드' = 1 }; Hidden = 5; Unseen = $true; X = '없음'; R = "$readToEnd close" },
    @{ N = '〃 방금 넘긴 것이 출석 완료면 아님'; S = @{ x = $seenX }; Last = '출석 완료'; Hidden = 5; Unseen = $true; X = '없음'; R = "$readToEnd close" },
    @{ N = "〃 '닫기' 도 읽히면 이벤트 안내가 먼저"; S = @{ close = @('닫기'); x = $seenX }; Last = '스텔라 픽 닫기'; Hidden = 2; Unseen = $true; X = "${eventPick}300,640"; R = "$readToEnd close" })) {
  $pickSeen = $(if ($pickCase.Seen) { $pickCase.Seen } else { @{} })
  $pickText = Invoke-Pick -Screen $pickCase.S -Seen $pickSeen -Last ([string]$pickCase.Last) -HiddenReads ([int]$pickCase.Hidden) -CountUnseen ([bool]$pickCase.Unseen)
  Assert-Case "§2 $($pickCase.N)" $(if ($pickCase.R) { "$pickText · 읽음 $($script:pick.Reads -join ' ')" } else { $pickText }) $(if ($pickCase.R) { "$($pickCase.X) · 읽음 $($pickCase.R)" } else { $pickCase.X })
}
foreach ($greenCase in @(@{ N = '초록 150 / 149'; In = @(60, 150, 60); Out = @(60, 149, 60) }, @{ N = '초록 - 빨강 50 / 49'; In = @(100, 150, 60); Out = @(101, 150, 60) }, @{ N = '초록 - 파랑 40 / 39'; In = @(60, 150, 110); Out = @(60, 150, 111) })) {
  Assert-Case "§2 단추의 초록: $($greenCase.N)" ((@($greenCase.In, $greenCase.Out) | ForEach-Object { (Invoke-Pick -Screen @{ guide = $guideText; color = $_ }) -replace ' · .*$', '' }) -join ' / ') '스텔라 픽 확정 / 스텔라 픽 닫기'
}
[void](Invoke-Pick -Screen @{ guide = $guideText }); $patchFate = Get-BitmapFate $script:pick.Patch
$serialBefore = [int]$script:captureFailSerial; [void](Invoke-Pick -Screen @{ guide = $guideText; color = '못 뜸' })
Assert-Case '§2 단추의 색을 뜬 그림을 치움 · 못 떴으면 판독 번호가 올라 있음 (한 걸음이 그것으로 버림)' "$patchFate · $([int]$script:captureFailSerial - $serialBefore)" '치움 · 1'
# 팝업 정리의 보상 화면 줄(원문 그대로 함수로): 출석 완료만, 그것도 남겨 두라고 했을 때만 남깁니다. 나머지는 예전 그대로 닫습니다 (정리의 다른 확인은 test_popup_chain)
$sweepAst = [System.Management.Automation.Language.Parser]::ParseInput([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Invoke-PurchasePopupSweep')), [ref]$null, [ref]$null)
$rewardStatements = @($sweepAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.IfStatementAst] -and $node.Clauses[0].Item1.Extent.Text -match 'Test-AttendanceDoneScreen' }, $true))
Assert-Case '§2 준비: 정리의 보상 화면 줄은 한 곳' $rewardStatements.Count 1
if ($fails -gt 0) { exit $fails }
Invoke-Expression "function Invoke-SweepReward { param(`$Game, [switch]`$LeaveAttendance) `$bottomText = (Get-GameOcrText -Game `$Game) -replace '\s', ''; $($rewardStatements[0].Extent.Text); return `$false }"
function Close-QuestRewardScreen { param($Game, [string]$BottomText) $script:pick.Reads += 'close'; return ($BottomText -match '아이템을누르|상세정보') }
$doneScreen = @{ bottom = $bottomText; reward = '출석 완료 우편으로 지원품이 지급되었습니다.' }
foreach ($sweepCase in @(
    @{ N = '남겨 두라고 했으면 출석 완료를 안 닫음'; S = $doneScreen; Leave = $true; X = 'False · 읽음 bottom reward' },
    @{ N = '〃 다른 보상 화면은 닫음'; S = @{ bottom = $bottomText; reward = '퀘스트 클리어!!!' }; Leave = $true; X = 'True · 읽음 bottom reward close' },
    @{ N = '〃 보상 화면이 아니면 지나감'; S = @{}; Leave = $true; X = 'False · 읽음 bottom close' },
    @{ N = '남겨 두라고 하지 않았으면 출석 완료도 예전처럼 닫음'; S = $doneScreen; Leave = $false; X = 'True · 읽음 bottom close' })) {
  $script:pick = @{ Reads = @() }; foreach ($key in $sweepCase.S.Keys) { $script:pick[$key] = $sweepCase.S[$key] }
  $swept = @(Invoke-SweepReward -Game $fakeGame -LeaveAttendance:$sweepCase.Leave)
  Assert-Case "§2 정리: $($sweepCase.N)" "$($swept -join ',') · 읽음 $($script:pick.Reads -join ' ')" $sweepCase.X
}

# ── §3. 한 걸음 ── (고르기는 대역 - 무엇을 골랐든 언제 세고 찍고 누르는지)
Invoke-Expression $sourceDefinitions['Step-LifeHiddenScreen']
$script:step = $null
function Add-StepWork {
  # 한 일을 차례대로 적습니다. $Loss 로 정한 일을 하는 사이에 화면이 안 찍혔거나 걷히기를 기다린 것으로 칩니다 (판독 번호가 오름)
  param([string]$Work)
  $script:step.Order += $Work
  if ($script:step.Loss -eq $Work) { $script:captureFailSerial = 1 + [int]$script:captureFailSerial }
}
function Test-HomeEndEscHud { param($Game) Add-StepWork 'hud'; return $script:step.Hud }
function Get-LifeAttendanceStep { param($Game, [hashtable]$State) Add-StepWork 'pick'; $script:step.SameState = [object]::ReferenceEquals($State, $script:step.State); $script:step.HiddenAtPick = $State.HiddenReads; return $script:step.Pick }
function Test-GameForeground { param($Game) return [bool]$script:step.Front }
function Focus-Game { param($Game) Add-StepWork 'focus'; $script:step.Front = $true; if ($script:step.Send -eq 'touch') { $script:step.Touching = $true } }
function Test-UserRecentlyActive { if ($script:step.Send -eq 'lose') { $script:step.Front = $false }; return [bool]$script:step.Touching }
function Write-LifeDiagnostics { param($Game, [string]$Context, [switch]$CaptureOnly, [switch]$WithLogCopy, [string]$FilePrefix = 'error') Add-StepWork 'shot'; $script:step.Shots += "${FilePrefix}·${Context}·$([bool]$CaptureOnly)" }
function Wait-UserYieldEnd { param($Game, [string]$Context) Add-StepWork 'wait' }
function Click-GamePoint {
  param($Game, [int]$ReferenceX, [int]$ReferenceY)
  Add-StepWork "click $ReferenceX,$ReferenceY"; $script:lastClickPerformed = ($script:step.Send -eq 'sent'); $script:lastClickSkipReason = $(switch ($script:step.Send) { 'sent' { '' } 'fail' { 'cursor-not-ready' } default { 'user-active' } })
}
function Press-KeyOnce {
  param([byte]$VirtualKey)
  Add-StepWork "key $VirtualKey"; $script:lastKeyPerformed = ($script:step.Send -eq 'sent'); $script:lastKeySkipReason = $(switch ($script:step.Send) { 'sent' { '' } 'fail' { 'not-foreground' } default { 'user-active' } })
}
function New-HiddenState { param([int]$HiddenReads = 0, [int]$Presses = 0, [bool]$CountUnseen = $false, [hashtable]$Seen = @{}, [string]$Last = '') return @{ HiddenReads = $HiddenReads; Seen = $Seen; Presses = $Presses; Last = $Last; CountUnseen = $CountUnseen; LineMax = 3 } }
function Invoke-HiddenStep {
  # 한 회전. 돌려주는 글 = '이어서 안 보임/누르려 한 수/수를 못 봄 [화면=누른 수] 방금 넘긴 화면 · 한 일 · 로그 줄 수'
  # $Send: sent 나감 · user 누르기 · 키 함수가 물러남 · fail 커서를 못 잡았거나 앞 창이 안 됨 · touch 앞으로 가져오는 사이 손을 댐 · using 처음부터 손을 대고 있음 ·
  # lose 손을 대는지 보는 사이(0.7초까지) 게임이 뒤로 감. $Behind = 처음부터 게임이 앞 창이 아님
  param([hashtable]$State, [bool]$Hud = $false, $Pick = $null, [string]$Send = 'sent', [string]$Loss = '', [switch]$Behind)
  $script:step = @{ Hud = $Hud; Pick = $Pick; Send = $Send; Loss = $Loss; State = $State; SameState = $true; Touching = ($Send -eq 'using'); Front = (-not $Behind); Order = @(); Shots = @() }
  $script:logLines.Clear()
  # 앞 누르기의 옛 결과를 남겨 둡니다 - 이번에 부르지 않은 쪽의 값을 읽으면 셈이 어긋나 드러납니다
  $script:lastClickPerformed = $true; $script:lastClickSkipReason = 'cursor-not-ready'; $script:lastKeyPerformed = $true; $script:lastKeySkipReason = 'not-foreground'
  $output = @(Step-LifeHiddenScreen -Game $fakeGame -State $State)
  if ($output.Count -gt 0) { return "값을 내보냄: $($output -join ' ')" }
  if (-not $script:step.SameState) { return '고르기에 다른 셈을 넘김' }
  if ($State.LineMax -ne 3 -or $State.Count -ne 6) { return '셈에 없던 것을 건드림' }
  $seenText = ($State.Seen.Keys | Sort-Object | ForEach-Object { "$_=$($State.Seen[$_])" }) -join ' '
  return ('{0}/{1}/{2} [{3}] {4} · {5} · 로그 {6}' -f $State.HiddenReads, $State.Presses, $State.CountUnseen, $seenText, $(if ($State.Last) { $State.Last } else { '-' }), ($script:step.Order -join ' '), $script:logLines.Count)
}
$script:captureFailSerial = 5; $script:screenCaptureFailing = $false
$talkStep = @{ Name = '대화'; How = '가운데를 누름'; Point = @(636, 358) }; $doneStep = @{ Name = '완료'; How = 'Space 를 누름'; Key = [byte]32 }
foreach ($stepCase in @(
    @{ N = '화면 표시가 보이면 세던 것과 방금 넘긴 화면만 비우고 아무것도 읽지 않음'; S = @(5, 3, $true, @{ '대화' = 1 }, '대화'); A = @{ Hud = $true; Pick = $talkStep; Behind = $true }; X = '0/3/True [대화=1] - · hud · 로그 0' },
    @{ N = '아는 화면이 아니면 세기만 함 (로딩 - 게임이 뒤에 있어도 앞으로 안 가져옴)'; S = @(3, 1, $true, @{ '대화' = 1 }, '대화'); A = @{ Behind = $true }; X = '4/1/True [대화=1] 대화 · hud pick · 로그 0' },
    @{ N = '처음 본 화면은 찍기만 함'; S = @(0); A = @{ Pick = $talkStep }; X = '1/0/False [대화=0] - · hud pick shot · 로그 0' },
    @{ N = '〃 게임이 뒤에 있으면 찍은 다음 미리 앞으로 가져오고 돌아감 (다음 회전이 진행 불가 확인부터 새로 함)'; S = @(0); A = @{ Pick = $doneStep; Behind = $true }; X = '1/0/False [완료=0] - · hud pick shot focus · 로그 0' },
    @{ N = '〃 그사이 손을 댔어도 여기서는 기다리지 않음'; S = @(0); A = @{ Pick = $talkStep; Behind = $true; Send = 'touch' }; X = '1/0/False [대화=0] - · hud pick shot focus · 로그 0' },
    @{ N = '다음 회전에는 읽은 뒤 바로 누르고 (이미 앞 창), 이어서 안 보인 셈을 비우고 넘긴 화면을 적어 둠'; S = @(1, 0, $false, @{ '대화' = 0 }); A = @{ Pick = $talkStep }; X = '0/1/True [대화=1] 대화 · hud pick click 636,358 · 로그 1' },
    @{ N = '키로 넘기는 화면은 키를 보냄'; S = @(1, 2, $false, @{ '대화' = 1; '완료' = 0 }, '대화'); A = @{ Pick = $doneStep }; X = '0/3/True [대화=1 완료=1] 완료 · hud pick key 32 · 로그 1' },
    @{ N = '그사이 게임이 뒤로 갔으면 앞으로 가져온 뒤 누름'; S = @(1, 0, $false, @{ '대화' = 0 }); A = @{ Pick = $talkStep; Behind = $true }; X = '0/1/True [대화=1] 대화 · hud pick focus click 636,358 · 로그 1' },
    @{ N = '〃 키는 그 회전에 안 보내고 미룸 (가져오는 사이 연결 끊김 창이 떴으면 Space 가 그 창의 확인이 됨)'; S = @(1, 4, $false, @{ '완료' = 0 }); A = @{ Pick = $doneStep; Behind = $true }; X = '2/4/False [완료=0] - · hud pick focus · 로그 0' },
    @{ N = '〃 앞 창이었는데 손을 대는지 보는 사이 뒤로 갔어도 안 보냄 (키 함수가 앞으로 가져와 바로 보냄)'; S = @(1, 4, $false, @{ '완료' = 0 }); A = @{ Pick = $doneStep; Send = 'lose' }; X = '2/4/False [완료=0] - · hud pick · 로그 0' },
    @{ N = '앞으로 가져오는 사이 손을 댔으면 안 누르고 기다림 (횟수는 그대로)'; S = @(1, 4, $false, @{ '대화' = 1 }); A = @{ Pick = $talkStep; Behind = $true; Send = 'touch' }; X = '2/4/False [대화=1] - · hud pick focus wait · 로그 0' },
    @{ N = '〃 키도 안 보냄'; S = @(1, 4, $false, @{ '완료' = 0 }); A = @{ Pick = $doneStep; Behind = $true; Send = 'touch' }; X = '2/4/False [완료=0] - · hud pick focus wait · 로그 0' },
    @{ N = '게임이 앞 창이고 손을 대고 있으면 키를 안 보내고 기다림'; S = @(1, 4, $false, @{ '완료' = 0 }); A = @{ Pick = $doneStep; Send = 'using' }; X = '2/4/False [완료=0] - · hud pick wait · 로그 0' },
    @{ N = '누르기 함수가 물러났으면 기다리고 횟수는 그대로'; S = @(1, 4, $false, @{ '대화' = 0 }); A = @{ Pick = $talkStep; Send = 'user' }; X = '2/4/False [대화=0] - · hud pick click 636,358 wait · 로그 0' },
    @{ N = '〃 키 함수가 물러났을 때도'; S = @(1, 4, $false, @{ '완료' = 0 }); A = @{ Pick = $doneStep; Send = 'user' }; X = '2/4/False [완료=0] - · hud pick key 32 wait · 로그 0' },
    @{ N = '커서가 안 잡혀 못 눌렀으면 횟수만 씀 (눌렀다고 적지도 세지도 않음)'; S = @(1, 4, $false, @{ '대화' = 1 }); A = @{ Pick = $talkStep; Send = 'fail' }; X = '2/5/False [대화=1] - · hud pick click 636,358 · 로그 0' },
    @{ N = '〃 앞 창이 안 돼 키를 못 보냈을 때도 (앞에서 넘긴 표시와 화면은 그대로)'; S = @(1, 4, $true, @{ '출석부' = 1; '완료' = 0 }, '출석부'); A = @{ Pick = $doneStep; Send = 'fail' }; X = '2/5/True [완료=0 출석부=1] 출석부 · hud pick key 32 · 로그 0' },
    @{ N = '열두 번째까지 누름'; S = @(0, 11, $true, @{ '대화' = 11 }, '대화'); A = @{ Pick = $talkStep }; X = '0/12/True [대화=12] 대화 · hud pick click 636,358 · 로그 1' },
    @{ N = '열두 번 눌렀으면 고르지도 않고 세기만 함'; S = @(0, 12, $true, @{ '대화' = 12 }, '대화'); A = @{ Pick = $talkStep; Behind = $true }; X = '1/12/True [대화=12] 대화 · hud · 로그 0' },
    @{ N = '화면 표시를 읽다가 화면이 안 찍혔거나 기다렸으면 이 회전은 버림'; S = @(3); A = @{ Pick = $talkStep; Loss = 'hud' }; X = '3/0/False [] - · hud · 로그 0' },
    @{ N = '〃 화면 표시가 보였어도 비우지 않음'; S = @(3, 1, $true, @{ '대화' = 1 }, '대화'); A = @{ Hud = $true; Loss = 'hud' }; X = '3/1/True [대화=1] 대화 · hud · 로그 0' },
    @{ N = '고르다가 그랬으면 누르지도 세지도 않음'; S = @(3, 0, $false, @{ '대화' = 0 }); A = @{ Pick = $talkStep; Loss = 'pick'; Behind = $true }; X = '3/0/False [대화=0] - · hud pick · 로그 0' },
    @{ N = '〃 처음 본 것으로도 치지 않음'; S = @(3); A = @{ Pick = $talkStep; Loss = 'pick' }; X = '3/0/False [] - · hud pick · 로그 0' },
    @{ N = '〃 여덟 번째였어도 찍지 않음 (단추의 색을 못 뜬 회전이 이것)'; S = @(7); A = @{ Loss = 'pick' }; X = '7/0/False [] - · hud pick · 로그 0' },
    @{ N = '일곱 번째는 안 찍음'; S = @(6); A = @{}; X = '7/0/False [] - · hud pick · 로그 0' }, @{ N = '여덟 번째에 찍음 (모르는 화면이라 게임은 앞으로 안 가져옴)'; S = @(7); A = @{ Behind = $true }; X = '8/0/False [] - · hud pick shot · 로그 0' },
    @{ N = '아홉 번째는 안 찍음'; S = @(8); A = @{}; X = '9/0/False [] - · hud pick · 로그 0' },
    @{ N = '여덟 번째가 넘길 화면이어도 찍기만 함'; S = @(7, 3, $true, @{ '대화' = 1 }, '대화'); A = @{ Pick = $talkStep }; X = '8/3/True [대화=1] 대화 · hud pick shot · 로그 0' },
    @{ N = '여덟 번째에 처음 봤으면 한 장만'; S = @(7); A = @{ Pick = $talkStep }; X = '8/0/False [대화=0] - · hud pick shot · 로그 0' },
    @{ N = '열두 번 다 누른 뒤에도 여덟 번째는 찍음'; S = @(7, 12, $true, @{ '대화' = 12 }, '대화'); A = @{ Pick = $talkStep }; X = '8/12/True [대화=12] 대화 · hud shot · 로그 0' })) {
  $stateArgs = $stepCase.S; $state = New-HiddenState @stateArgs; $stepArgs = $stepCase.A
  Assert-Case "§3 $($stepCase.N)" (Invoke-HiddenStep -State $state @stepArgs) $stepCase.X
}
[void](Invoke-HiddenStep -State (New-HiddenState 2))
Assert-Case "§3 고를 때 보는 셈은 이번 회전을 세기 앞의 값 (§2 의 '앞의 못 넘긴 판독' 이 이것)" $script:step.HiddenAtPick 2
$script:screenCaptureFailing = $true
Assert-Case '§3 화면이 끊긴 동안은 읽지도 세지도 않음' (Invoke-HiddenStep -State (New-HiddenState 3) -Pick $talkStep) '3/0/False [] - ·  · 로그 0'
$script:screenCaptureFailing = $false
[void](Invoke-HiddenStep -State (New-HiddenState -Seen @{ '대화' = 0 }) -Pick $talkStep); $clickLog = $script:logLines -join ' '
[void](Invoke-HiddenStep -State (New-HiddenState -Seen @{ '완료' = 0 }) -Pick $doneStep)
Assert-Case '§3 로그는 어느 화면을 어떻게 넘겼는지 적음' "$clickLog | $($script:logLines -join ' ')" '[생활] 캐러 간 곳에 뜬 화면을 넘깁니다: 대화 - 가운데를 누름 | [생활] 캐러 간 곳에 뜬 화면을 넘깁니다: 완료 - Space 를 누름'
# 처음 본 때부터 물러나기만 이어지다 열네 번째에 눌린 판: 횟수가 줄지 않고, 그림은 '처음 봄' 과 '이어서 안 보임' 두 장뿐입니다
$state = New-HiddenState; $allShots = @(); $tries = 0
for ($i = 1; $i -le 13; $i++) { [void](Invoke-HiddenStep -State $state -Pick $talkStep -Send $(if ($i % 2) { 'touch' } else { 'user' }) -Behind:([bool]($i % 2))); $allShots += $script:step.Shots; $tries += @($script:step.Order | Where-Object { $_ -eq 'wait' }).Count }
Assert-Case '§3 물러나기가 이어져도 횟수가 줄지 않아 다음에 누름' ('물러남 {0} · {1} · 그림 [{2}] → {3}' -f $tries, $state.Presses, ($allShots -join ' | '), (Invoke-HiddenStep -State $state -Pick $talkStep)) `
  '물러남 11 · 0 · 그림 [lifewait·캐러 간 곳에 뜬 화면(대화)·True | lifewait·캐는 화면이 이어서 안 보임·True] → 0/1/True [대화=1] 대화 · hud pick click 636,358 · 로그 1'

# ── §4. 진단 그림의 이름과 보관 ── (화면을 뜨는 한 줄만 대역으로 바꾼 워커의 함수)
$diagSource = $sourceDefinitions['Write-LifeDiagnostics']
$diagCopyLine = '$diagGfx.CopyFromScreen($diagRect.Left, $diagRect.Top, 0, 0, $diagBmp.Size)'
$diagReplay = $diagSource.Replace($diagCopyLine, '$diagGfx.Clear([System.Drawing.Color]::SlateGray)')
Assert-Case '§4 준비: 화면을 뜨는 줄 하나를 바꿨고 남은 것이 없음' ('{0}/{1}' -f [regex]::Matches($diagSource, [regex]::Escape($diagCopyLine)).Count, [regex]::Matches($diagReplay, 'CopyFromScreen').Count) '1/0'
if ($fails -gt 0) { exit $fails }   # 남은 채로 이어 가면 이 PC 의 실제 화면을 찍습니다
Invoke-Expression $diagReplay
function Invoke-DiagnosticCase {
  # 이름마다 옛 그림 12장이 있는 새 폴더에서 한 번 찍고, 이름마다 '남은 옛 그림 번호 + 새 그림 수' 를 돌려줌
  param([hashtable]$Arguments)
  $logDir = Join-Path ([IO.Path]::GetTempPath()) ('hn_lifediag_' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $logDir | Out-Null
  try {
    foreach ($prefix in @('error', 'questgone', 'lifewait')) {
      for ($i = 0; $i -lt 12; $i++) {
        $path = Join-Path $logDir ('{0}_20261201_h00m00s{1:00}.png' -f $prefix, $i)
        [IO.File]::WriteAllBytes($path, [byte[]](1, 2, 3)); (Get-Item -LiteralPath $path).LastWriteTime = ([datetime]'2026-12-01').AddMinutes($i)
      }
    }
    $script:logLines.Clear()
    $output = @(Write-LifeDiagnostics -Game $fakeGame -Context '시험' @Arguments)
    $parts = foreach ($prefix in @('error', 'questgone', 'lifewait')) {
      $names = @(Get-ChildItem -LiteralPath $logDir -Filter "${prefix}_*.png" -File | Sort-Object Name | ForEach-Object { $_.Name })
      $old = @($names | Where-Object { $_ -match '_20261201_' } | ForEach-Object { [int]($_ -replace '^.*s(\d\d)\.png$', '$1') })
      $new = @($names | Where-Object { $_ -notmatch '_20261201_' })
      $valid = @($new | Where-Object { $_ -match "^${prefix}_\d{8}_h\d\dm\d\ds\d\d\.png$" -and ($script:logLines -join "`n").Contains($_) }).Count
      '{0} {1}~{2}({3})+{4}' -f $prefix, $old[0], $old[-1], $old.Count, $valid
    }
    return ('{0} · 내보낸 값 {1} · 로그 {2}' -f ($parts -join ' '), $output.Count, $script:logLines.Count)
  } finally { Remove-Item -LiteralPath $logDir -Recurse -Force }
}
Assert-Case '§4 이름을 따로 주면 그 이름만 최신 10장 (오류 그림은 그대로)' (Invoke-DiagnosticCase @{ CaptureOnly = $true; FilePrefix = 'questgone' }) 'error 0~11(12)+0 questgone 3~11(9)+1 lifewait 0~11(12)+0 · 내보낸 값 0 · 로그 1'
Assert-Case '§4 〃 캐는 화면이 안 보일 때의 그림' (Invoke-DiagnosticCase @{ CaptureOnly = $true; FilePrefix = 'lifewait' }) 'error 0~11(12)+0 questgone 0~11(12)+0 lifewait 3~11(9)+1 · 내보낸 값 0 · 로그 1'
Assert-Case '§4 이름을 안 주면 예전처럼 오류 그림' (Invoke-DiagnosticCase @{ CaptureOnly = $true }) 'error 3~11(9)+1 questgone 0~11(12)+0 lifewait 0~11(12)+0 · 내보낸 값 0 · 로그 1'
$script:keepScreenshots = 0
Assert-Case '§4 보관 수 0 이면 지우지 않음' (Invoke-DiagnosticCase @{ CaptureOnly = $true; FilePrefix = 'questgone' }) 'error 0~11(12)+0 questgone 0~11(12)+1 lifewait 0~11(12)+0 · 내보낸 값 0 · 로그 1'

# ── §5. 저장 그림 ──
$imageRoot = Join-Path $projectRoot '던전이미지'
if (-not (Test-Path -LiteralPath $imageRoot)) { "SKIP 그림 재생: 던전이미지 폴더가 없어 건너뜁니다 (로컬 전용 - 개발 PC 외): $imageRoot"; exit $fails }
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
if (-not $ocrKoreanEngine -or -not $ocrEnglishEngine) { 'SKIP 그림 재생: 글자 읽는 엔진(ko · en-US)을 만들 수 없어 건너뜁니다'; exit $fails }
function Copy-ReplayRegion {
  # 화면 취득 자리: 그림의 같은 칸을 1:1 로 옮깁니다
  param($Graphics, [int]$Left, [int]$Top, [int]$Width, [int]$Height)
  $Graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
  $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $Graphics.DrawImage($script:windowImage, (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)), (New-Object System.Drawing.Rectangle($Left, $Top, $Width, $Height)), [System.Drawing.GraphicsUnit]::Pixel)
}
$replayLines = @{
  'Get-GameRegionCapture' = @('$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)', 'Copy-ReplayRegion -Graphics $sourceGraphics -Left $cropLeft -Top $cropTop -Width $cropWidth -Height $cropHeight')
}
foreach ($name in $replayLines.Keys) {
  $replaySource = $sourceDefinitions[$name].Replace($replayLines[$name][0], $replayLines[$name][1])
  Assert-Case "§5 준비: 화면을 뜨는 줄 하나를 바꿨고 남은 것이 없음 ($name)" ('{0}/{1}' -f [regex]::Matches($sourceDefinitions[$name], [regex]::Escape($replayLines[$name][0])).Count, [regex]::Matches($replaySource, 'CopyFromScreen').Count) '1/0'
  if ($fails -gt 0) { exit $fails }   # 남은 채로 이어 가면 그림 대신 이 PC 의 실제 화면을 읽습니다
  Invoke-Expression $replaySource
}
foreach ($name in @('Test-HomeEndEscHud', 'Test-NpcGreetingScreen', 'Get-LifeAttendanceStep', 'Get-ScaledScreenPoint', 'Get-GameRegionOcrText', 'Get-GameRegionOcrWords', 'Invoke-OcrOnBitmap', 'Await-WinRt', 'Find-GameTextPoint', 'Get-GameOcrText', 'Close-QuestRewardScreen', 'Get-InputSkipText',
    'Get-LifeCloseGlyphHit', 'Find-LifeCloseGlyph')) {
  Invoke-Expression $sourceDefinitions[$name]
}
function Test-BlankCapture { param($Bitmap) return $false }
function Register-CaptureSuccess { }
function Wait-GameUncoveredForRead { param($Game) return $false }      # 여기서는 안 가려진 게임만 - 가려진 때는 test_cover_read_entry
function Click-ScreenPoint { param([int]$X, [int]$Y) $script:lastClickPerformed = $true; $script:lastClickSkipReason = ''; $script:rewardClick = @([int]($X * 1272 / [HoneyNogiInput]::WindowWidth), [int]($Y * 717 / [HoneyNogiInput]::WindowHeight)) }
$script:windowImage = $null
function Use-Image {
  param([System.Drawing.Bitmap]$Bitmap)
  if ($script:windowImage) { $script:windowImage.Dispose() }
  $script:windowImage = $Bitmap
  [HoneyNogiInput]::WindowWidth = $Bitmap.Width; [HoneyNogiInput]::WindowHeight = $Bitmap.Height
}
function Get-ScreenAction {
  # 채집 고리의 차례대로: 정리의 보상 화면 줄 → (안 눌렀으면) 한 걸음. 돌려주는 글 = 넘긴 화면의 이름. 누른 자리가 그 단추 안($Boxes, 기준 좌표)이 아니면 자리를 함께 적음. $Last = 방금 넘긴 화면 ·
  # $Waited = 넘긴 뒤 수를 못 본 채 못 넘긴 판독이 둘 이어진 때 · $Closing = 스텔라 픽을 닫기 시작한 뒤
  param([hashtable]$Boxes, [bool]$LeaveAttendance = $true, [string]$Last = '', [bool]$Waited = $false, [bool]$Closing = $false)
  $script:step = @{ Send = 'sent'; Order = @(); Shots = @(); Touching = $false; Front = $true }; $script:rewardClick = $null; $script:logLines.Clear()
  $nameIfInside = { param([string]$Name, $Point) $box = $Boxes[$Name]; if ($box -and $Point[0] -ge $box[0] -and $Point[0] -le $box[1] -and $Point[1] -ge $box[2] -and $Point[1] -le $box[3]) { $Name } else { "$Name 이 단추 밖 ($($Point -join ','))" } }
  if (Invoke-SweepReward -Game $fakeGame -LeaveAttendance:$LeaveAttendance) { return (& $nameIfInside '정리의 확인' $script:rewardClick) }
  # 화면마다 이미 한 번 본 뒤입니다 - 처음 본 회전에는 찍기만 합니다 (§3)
  $state = New-HiddenState -HiddenReads $(if ($Waited) { 2 } else { 0 }) -CountUnseen $Waited -Last $Last -Seen @{ '마을 사람 대화' = 0; '출석부' = 0; '출석 완료' = 0; '스텔라 픽 카드' = 0; '스텔라 픽 확정' = 0; '스텔라 픽 닫기' = [int]$Closing; '이벤트 안내' = 0 }
  Step-LifeHiddenScreen -Game $fakeGame -State $state
  $sent = @($script:step.Order | Where-Object { $_ -match '^(click|key) ' })
  if ($sent.Count -eq 0) { return $(if ($state.HiddenReads) { '안 보임' } else { '캐는 화면' }) }
  $name = ($script:logLines -join ' ') -replace '^.*넘깁니다: (.*?) - .*$', '$1'
  if ($sent[0] -eq 'key 32') { return "$name (Space)" }
  return (& $nameIfInside $name @($sent[0].Substring(6) -split ',' | ForEach-Object { [int]$_ }))
}
# 눈으로 잰 단추 (기준 좌표 @(왼쪽, 오른쪽, 위, 아래)). 대화는 말풍선 아래의 아무 데나라 화면 가운데 하나로 둡니다
$smallBoxes = @{ '마을 사람 대화' = @(636, 636, 358, 358); '출석부' = @(1135, 1252, 55, 79); '정리의 확인' = @(394, 865, 628, 686); '스텔라 픽 카드' = @(524, 748, 272, 582); '스텔라 픽 확정' = @(733, 1203, 626, 686); '스텔라 픽 닫기' = @(1215, 1241, 55, 80) }
$largeBoxes = @{ '마을 사람 대화' = @(636, 636, 358, 358); '정리의 확인' = @(419, 841, 638, 690) }      # 1914x1079 그림에는 출석부와 스텔라 픽이 없음
$exitFrames = '사망부활\20261128_v2113_사망퇴장NPC_실기\frames\cap_{0}_1272x717.png'; $arriveFrames = '공통\20261029_이멘마하도착_NPC인사_출석완료_관측기\cap_{0}.png'
$stellaFrames = '던전\20261002_시간지정_실기\frames_실기2\cap_{0}_1272x717.png'; $talkFrames = '어비스\20261026_⑤_다시하기\1차\cli\obs_20261026_181653\cap_{0}.png'
# 덮는 칸 @(왼쪽, 위, 너비, 높이, 빨강, 초록, 파랑) - 고른 카드 화면의 두 글(단추 · 위쪽)만 그 자리의 바탕색으로 덮습니다. 1914 창에서 둘 다 못 알아본 기록이 있음 (2026-11-16)
$hideWord = @(905, 636, 130, 42, 60, 200, 100); $hideGuide = @($rgLifeStellaGuide) + @(2, 2, 17)
$pictures = @(
  @{ P = ($exitFrames -f '060224_738'); X = '안 보임'; N = '지역 이름만 뜬 로딩' }, @{ P = ($exitFrames -f '060225_548'); X = '안 보임'; N = '인사가 떠오르는 순간 (아직 어두움)' },
  @{ P = ($exitFrames -f '060226_361'); X = '마을 사람 대화'; N = '라사의 인사' }, @{ P = ($exitFrames -f '060253_742'); X = '마을 사람 대화'; N = '라사의 인사 (27초 뒤)' }, @{ P = ($exitFrames -f '060254_549'); X = '마을 사람 대화'; N = '인사가 사라지기 시작하는 순간' },
  @{ P = '사망부활\20261117_v2112_사망퇴장대기_NPC도입대화_90초초과_코드1\error_20261117_h07m04s08.png'; X = '마을 사람 대화'; N = '11-17 의 인사' },
  @{ P = '공통\20261208_점검이벤트_타이틀시험\Log폴더_사본\deathexit_20261125_h06m48s40.png'; X = '마을 사람 대화'; N = '11-25 의 인사 (배율 150% 의 작은 창)' },
  @{ P = ($exitFrames -f '060255_395'); X = '출석부'; N = '출석부가 막 뜸' }, @{ P = ($exitFrames -f '060258_271'); X = '출석부'; N = '출석부' }, @{ P = ($exitFrames -f '060259_891'); X = '안 보임'; N = '출석부 뒤의 검은 화면' },
  @{ P = ($exitFrames -f '060301_490'); X = '출석 완료 (Space)'; N = '출석 완료' }, @{ P = ($exitFrames -f '060303_113'); X = '출석 완료 (Space)'; N = '출석 완료 (1.6초 뒤)' },
  @{ P = ($exitFrames -f '060301_490'); X = '정리의 확인'; N = "출석 완료 - 정리에 '남겨 둠' 을 안 주면 예전 그대로"; Leave = $false }, @{ P = ($exitFrames -f '060304_768'); X = '캐는 화면'; N = '넘긴 뒤의 필드' },
  @{ P = ($arriveFrames -f '091545_205_00003_space'); B = $largeBoxes; X = '안 보임'; N = '큰 창의 로딩' }, @{ P = ($arriveFrames -f '091549_573_00004_dialog'); B = $largeBoxes; X = '마을 사람 대화'; N = '큰 창의 인사 (알리사)' },
  @{ P = ($arriveFrames -f '091555_657_00005_dialog'); B = $largeBoxes; X = '출석 완료 (Space)'; N = '큰 창의 출석 완료' },
  @{ P = '공통\20260827_주간목표보상_클리어대기_1272.png'; X = '정리의 확인'; N = '다른 보상 화면 (주간 목표) 은 정리가 닫음' },
  @{ P = ($stellaFrames -f '200908_572'); X = '스텔라 픽 카드'; N = '스텔라 픽이 막 뜸' }, @{ P = ($stellaFrames -f '200910_697'); X = '스텔라 픽 카드'; N = '〃 2초 뒤 (다른 칸에서 온전히 읽힌 그림)' }, @{ P = ($stellaFrames -f '200917_104'); X = '스텔라 픽 카드'; N = '스텔라 픽 카드 석 장' }, @{ P = ($stellaFrames -f '200918_166'); X = '스텔라 픽 닫기'; N = '카드가 커지는 순간 (글은 있고 단추는 아직)' },
  @{ P = ($stellaFrames -f '200919_229'); X = '스텔라 픽 확정'; N = '고른 카드' }, @{ P = ($stellaFrames -f '200921_355'); X = '스텔라 픽 확정'; N = '고른 카드 (다른 카드로 넘긴 뒤)' },
  @{ P = ($stellaFrames -f '200919_229'); X = '스텔라 픽 확정'; N = '고른 카드 - 단추의 글자를 못 읽을 때'; Hide = @(, $hideWord) },
  @{ P = ($stellaFrames -f '200919_229'); X = '스텔라 픽 닫기'; N = '〃 위쪽 글까지 못 읽었고 모르는 화면이 이어졌을 때 (보이는 X)'; Hide = @($hideWord, $hideGuide); Passed = '스텔라 픽 카드' },
  @{ P = ($exitFrames -f '060259_891'); X = '안 보임'; N = '〃 그것이 검은 화면이면 (X 가 없음)'; Passed = '스텔라 픽 카드' }, @{ P = ($stellaFrames -f '200922_416'); X = '캐는 화면'; N = '스텔라 픽 뒤의 필드' },
  @{ P = ($talkFrames -f '181716_102_00004_sel'); X = '마을 사람 대화'; N = '보통 마을 사람 대화 (인사와 같은 모양 - 넘겨도 됨)' }, @{ P = ($talkFrames -f '181715_070_00003_sel'); X = '마을 사람 대화'; N = '〃 말이 길어 이름표가 왼쪽 끝' },
  # 말풍선과 연두 이름표를 갖췄지만 넘기면 안 되는 화면 (이름표가 두 배로 긺)
  @{ P = '고양이상인\20260815_뽑기화면_1908_가격표7개.png'; X = '안 누름'; N = '고양이 상인' }, @{ P = '고양이상인\20260815_구매중_1908.png'; X = '안 누름'; N = '〃 사는 중' }, @{ P = '고양이상인\20260815_판종료_1908_도둑고양이검거_현상금.png'; X = '안 누름'; N = '〃 판 끝' },
  @{ P = '고양이상인\20260815_뽑기화면_1272_다시뽑기상태.png'; X = '안 누름'; N = '〃 작은 창' }, @{ P = '고양이상인\20260913_냥코인_수동뽑기_리듬\새판_ROI와_가격표_표시.png'; X = '안 누름'; N = '〃 작은 창의 새 판' },
  @{ P = '공통\20260813_고스트등록안내_신규화면.png'; X = '안 누름'; N = '고스트 등록 안내' }, @{ P = '공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260813_h22m19s51.png'; X = '안 누름'; N = '〃 둘째' },
  @{ P = '공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260813_h22m21s23.png'; X = '안 누름'; N = '〃 셋째' })
foreach ($picture in $pictures) {
  if (-not (Test-Path -LiteralPath (Join-Path $imageRoot $picture.P))) { "FAIL 목록 그림 없음 ($($picture.N)): 던전이미지\$($picture.P) - 폴더를 옮겼다면 이 시험의 경로도 함께 고칠 것"; $fails++; continue }
  Use-Image (New-Object System.Drawing.Bitmap((Join-Path $imageRoot $picture.P)))
  if ($picture.Hide) {
    $graphics = [System.Drawing.Graphics]::FromImage($script:windowImage)
    foreach ($box in $picture.Hide) { $brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb($box[4], $box[5], $box[6])); $graphics.FillRectangle($brush, $box[0], $box[1], $box[2], $box[3]); $brush.Dispose() }
    $graphics.Dispose()
  }
  $action = Get-ScreenAction -Boxes $(if ($picture.B) { $picture.B } else { $smallBoxes }) -LeaveAttendance $(-not ($picture.ContainsKey('Leave'))) -Last ([string]$picture.Passed) -Waited ([bool]$picture.Passed)
  Assert-Case "§5 $($picture.N) ($($script:windowImage.Width)x$($script:windowImage.Height))" $(if ($picture.X -eq '안 누름' -and $action -in @('안 보임', '캐는 화면')) { '안 누름' } else { $action }) $picture.X
}
if ($fails -gt 0) { exit $fails }

# 흉내: 1272 그림을 조각으로 잘라 그 창의 배율로 키우고 제자리에 붙인 것 (진짜 화면이 아니고 재는 자리만 봅니다).
# 붙는 자리: 인사와 출석 완료는 위 절반이 위 · 아래 절반이 아래의 가운데(1914 창의 출석 완료 그림에서 잰 규칙), 출석부의 단추는 오른쪽 위. 스텔라 픽은 카드가 한가운데 · 제목이 왼쪽 위 · X 가 오른쪽 위 (큰 창 그림이 없어 셈. X 는 1908 창의 생활 창에서 잰 자리와 같음)
$halves = { param([double]$X) return @(@(8, 31, 1256, 339, $X, 0), @(8, 370, 1256, 339, $X, 1)) }      # 조각 = 1272 그림의 왼쪽, 위, 너비, 높이, 붙는 자리 가로, 세로 (0 왼쪽 · 위, 0.5 가운데, 1 오른쪽 · 아래)
$stellaParts = @(@(8, 31, 1256, 678, 0.5, 0.5), @(8, 31, 322, 110, 0, 0), @(1186, 31, 78, 74, 1, 0))
$shapeScenes = @(
  @{ P = ($exitFrames -f '060226_361'); Parts = (& $halves 0.5) }, @{ P = ($exitFrames -f '060258_271'); Parts = (& $halves 1); Last = '마을 사람 대화' }, @{ P = ($exitFrames -f '060301_490'); Parts = (& $halves 0.5) },
  @{ P = ($stellaFrames -f '200917_104'); Parts = $stellaParts }, @{ P = ($stellaFrames -f '200917_104'); Parts = $stellaParts; Closing = $true })
foreach ($shape in @(
    @{ N = '1276x719 (150%)'; W = @(1276, 719); C = @(11, 45, 1254, 663); K = 663 / 678 }, @{ N = '1272x717 (150%)'; W = @(1272, 717); C = @(11, 45, 1250, 661); K = 661 / 678 },
    @{ N = '1914x1079 (150%)'; W = @(1914, 1079); C = @(11, 45, 1892, 1023); K = 1023 / 678 * 0.9 }, @{ N = '1908x1076 (100%)'; W = @(1908, 1076); C = @(8, 31, 1892, 1037); K = 1037 / 678 * 0.9 },
    @{ N = '1908x1076 (작은 배치)'; W = @(1908, 1076); C = @(8, 31, 1892, 1037); K = 1037 / 678 }, @{ N = '1788x1008 (100%)'; W = @(1788, 1008); C = @(8, 31, 1772, 969); K = 969 / 678 * 0.9 })) {
  # 1272 그림의 화소 → 그 창의 화소. 그림을 놓을 때도 누를 칸을 옮길 때도 이것만 씁니다
  $toShape = { param([int]$Axis, [double]$Pixel, [double]$Anchor) return ($shape.C[$Axis] + $shape.C[$Axis + 2] * $Anchor + ($Pixel - @(8, 31)[$Axis] - @(1256, 678)[$Axis] * $Anchor) * $shape.K) }
  $moveBox = {
    param([double[]]$Box, [double]$X, [double]$Y)      # 1272 그림의 단추 칸 → 그 창의 화소 → 기준 좌표
    return @(((& $toShape 0 $Box[0] $X) * 1272 / $shape.W[0]), ((& $toShape 0 $Box[1] $X) * 1272 / $shape.W[0]), ((& $toShape 1 $Box[2] $Y) * 717 / $shape.W[1]), ((& $toShape 1 $Box[3] $Y) * 717 / $shape.W[1]))
  }
  $moved = @{ '마을 사람 대화' = $smallBoxes['마을 사람 대화']; '출석부' = (& $moveBox $smallBoxes['출석부'] 1 0); '스텔라 픽 카드' = (& $moveBox $smallBoxes['스텔라 픽 카드'] 0.5 0.5); '스텔라 픽 닫기' = (& $moveBox $smallBoxes['스텔라 픽 닫기'] 1 0) }
  $results = foreach ($scene in $shapeScenes) {
    $canvas = New-Object System.Drawing.Bitmap($shape.W[0], $shape.W[1])
    $graphics = [System.Drawing.Graphics]::FromImage($canvas)
    $graphics.Clear([System.Drawing.Color]::Black)
    $graphics.FillRectangle([System.Drawing.Brushes]::WhiteSmoke, 0, 0, $shape.W[0], $shape.C[1])      # 창 제목줄 - 제목을 읽는 넓은 칸에 걸리는 창이 있음
    $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.SetClip((New-Object System.Drawing.Rectangle($shape.C[0], $shape.C[1], $shape.C[2], $shape.C[3])))      # 안쪽 화면을 넘는 부분은 잘림
    $source = New-Object System.Drawing.Bitmap((Join-Path $imageRoot $scene.P))
    foreach ($part in $scene.Parts) {
      $graphics.DrawImage($source, (New-Object System.Drawing.RectangleF((& $toShape 0 $part[0] $part[4]), (& $toShape 1 $part[1] $part[5]), ($part[2] * $shape.K), ($part[3] * $shape.K))),
        (New-Object System.Drawing.RectangleF($part[0], $part[1], $part[2], $part[3])), [System.Drawing.GraphicsUnit]::Pixel)
    }
    $graphics.Dispose(); $source.Dispose()
    Use-Image $canvas
    # 출석부는 인사를 넘긴 바로 뒤에 뜹니다 - 큰 창에서는 '건너' 만 읽힐 수 있습니다
    Get-ScreenAction -Boxes $moved -Last ([string]$scene.Last) -Closing ([bool]$scene.Closing)
  }
  Assert-Case "§5 흉내 $($shape.N): 인사 · 출석부 · 출석 완료 · 스텔라 픽 카드 · 그 X" ($results -join ' / ') '마을 사람 대화 / 출석부 / 출석 완료 (Space) / 스텔라 픽 카드 / 스텔라 픽 닫기'
}
exit $fails
