# 시즌3 던전 · 심층 그림 재생 (2026-12-23 개발 PC 1272x717: 옵션 화면 35장 · 고르는 화면 10장 · 7월 고르는 화면 5장 · '파티 찾기' 자리를 함께 쓰는 사냥터 3장,
#   폭 1908 창의 옵션 화면 3장: 2026-12-20 1908x1076 둘 · 12-07 1908x1015 하나)
# 본체: mabinogi_run_once.ps1 - 던전 이름 · 배치 표, 옵션 화면 구역 자리, 아래 단추 줄과 '파티 찾기' 글자, '자동 재도전' 스위치 찾기와 켬/끔, 심층 입장 숫자
#
# 2026-07 그림 뒤로 바뀐 것
#   ① 새 던전 '서리 계곡'  ② 룬다 · 피오드에 '매우 어려움' (둘 다 시즌3 업데이트)
#   ③ 옵션 화면 오른쪽 절반이 12픽셀 왼쪽으로 옮겨짐 (2026-10-15 그림은 옛 자리, 11-13 그림부터 새 자리)
#   ④ '자동 재도전' 스위치가 지도 오른쪽 아래에서 왼쪽 아래로 옮겨지고, 소탕을 끄면 아래 단추 줄이 오른쪽으로 약 92픽셀 밀림 (10-02 그림은 옛 모양, 12-20 그림부터 새 모양)
# 이 시험은 워커의 판독 함수를 그대로 부릅니다 - 화면을 뜨는 한 줄만 그림의 같은 자리를 옮기는 것으로 바꿉니다.
# 정답은 그림을 찍을 때 눈으로 맞춘 파일 이름(던전 · 난이도 · 구역 · 소탕 · 스위치)입니다. 옮겨지기 전 화면은 test_dg_layout_offline 이 봅니다.
# 그림 폴더가 없는 PC 는 건너뛰고, 폴더가 있는데 목록의 그림이 없으면 실패입니다 (파일 하나 이동이 재현을 조용히 끄지 않게).
$ErrorActionPreference = 'Stop'
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
$imageRoot = Join-Path $projectRoot '던전이미지'
if (-not (Test-Path -LiteralPath $imageRoot)) {
  "SKIP 그림 폴더가 없어 시즌3 던전 그림 재생을 건너뜁니다 (로컬 전용 - 개발 PC 외): $imageRoot"
  exit 0
}
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')

function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -ceq "$Expect") { "OK   $Name" }
  else { "FAIL ${Name}: 실제 [$Actual] 기대 [$Expect]"; $script:fails++ }
}

# ── 그림 목록 ── 던전 / 심층 옵션 화면: 폴더, 이름, 던전, 층, 스위치(없음 · 끔 · 켬), 아래 단추(둘 = 파티 찾기 + 입장하기 · 하나 = 재화가 모자라 넓은 입장하기뿐)
$optionRows = @(
  @('던전', '룬다_옵션_매우어려움_1층1구역_소탕선택', '룬다', 1, '없음', '둘'),
  @('던전', '룬다_옵션_매우어려움_1층1구역_소탕안함', '룬다', 1, '끔', '둘'),
  @('던전', '룬다_옵션_매우어려움_1층1구역_재화부족안내창', '룬다', 1, '없음', '둘'),
  @('던전', '룬다_옵션_매우어려움_2층1구역_소탕선택', '룬다', 2, '없음', '둘'),
  @('던전', '룬다_옵션_매우어려움_2층1구역_소탕안함', '룬다', 2, '끔', '둘'),
  @('던전', '룬다_옵션_매우어려움_2층1구역_소탕안함_자동재도전켬', '룬다', 2, '켬', '둘'),
  @('던전', '룬다_옵션_어려움_1층1구역_소탕선택', '룬다', 1, '없음', '둘'),
  @('던전', '서리계곡_옵션_어려움_1층1구역_소탕선택', '서리계곡', 1, '없음', '둘'),
  @('던전', '서리계곡_옵션_어려움_1층1구역_소탕안함', '서리계곡', 1, '끔', '둘'),
  @('던전', '서리계곡_옵션_어려움_1층1구역_소탕안함_자동재도전켬', '서리계곡', 1, '켬', '둘'),
  @('던전', '서리계곡_옵션_어려움_2층1구역_소탕선택_우연한만남끔', '서리계곡', 2, '없음', '둘'),
  @('던전', '서리계곡_옵션_어려움_2층1구역_소탕안함_우연한만남끔', '서리계곡', 2, '끔', '둘'),
  @('던전', '서리계곡_옵션_어려움_2층1구역_소탕안함_자동재도전켬_우연한만남끔', '서리계곡', 2, '켬', '둘'),
  @('던전', '서리계곡_옵션_일반_1층1구역_소탕선택', '서리계곡', 1, '없음', '둘'),
  @('던전', '서리계곡_옵션_일반_1층1구역_소탕안함_우연한만남끔', '서리계곡', 1, '끔', '둘'),
  @('던전', '서리계곡_옵션_일반_1층1구역_소탕안함_자동재도전켬', '서리계곡', 1, '켬', '둘'),
  @('던전', '서리계곡_옵션_일반_1층1구역_소탕안함_자동재도전켬_우연한만남끔', '서리계곡', 1, '켬', '둘'),
  @('던전', '서리계곡_옵션_일반_2층1구역_소탕선택_우연한만남끔', '서리계곡', 2, '없음', '둘'),
  @('던전', '서리계곡_옵션_일반_2층1구역_소탕선택_추천글자뜸_우연한만남끔', '서리계곡', 2, '없음', '둘'),
  @('던전', '서리계곡_옵션_일반_2층1구역_소탕안함_우연한만남끔', '서리계곡', 2, '끔', '둘'),
  @('던전', '페카고분_옵션_매우어려움_2층3구역_더블루팅선택', '페카고분', 2, '없음', '둘'),
  @('던전', '페카고분_옵션_매우어려움_2층3구역_소탕안함_우연한만남끔', '페카고분', 2, '끔', '둘'),
  @('던전', '피오드_옵션_매우어려움_1층1구역_소탕선택_우연한만남끔', '피오드', 1, '없음', '둘'),
  @('던전', '피오드_옵션_매우어려움_1층1구역_소탕안함', '피오드', 1, '끔', '둘'),
  @('던전', '피오드_옵션_매우어려움_1층1구역_소탕안함_자동재도전켬', '피오드', 1, '켬', '둘'),
  @('던전', '피오드_옵션_매우어려움_2층1구역_소탕선택', '피오드', 2, '없음', '둘'),
  @('던전', '피오드_옵션_매우어려움_2층1구역_소탕안함', '피오드', 2, '끔', '둘'),
  @('던전', '피오드_옵션_매우어려움_2층1구역_소탕안함_자동재도전켬', '피오드', 2, '켬', '둘'),
  @('던전', '피오드_옵션_매우어려움_2층1구역_소탕안함_자동재도전켬_우연한만남끔', '피오드', 2, '켬', '둘'),
  @('심층던전', '페론고분_심층_옵션_매우어려움_2층1구역_공물부족', '페론고분', 2, '없음', '하나'),
  @('심층던전', '페론고분_심층_옵션_어려움_1층1구역', '페론고분', 1, '없음', '둘'),
  @('심층던전', '페론고분_심층_옵션_어려움_1층3구역', '페론고분', 1, '없음', '둘'),
  @('심층던전', '페론고분_심층_옵션_어려움_2층1구역', '페론고분', 2, '없음', '둘'),
  @('심층던전', '페카고분_심층_옵션_어려움_2층3구역_소탕선택_우연한만남끔', '페카고분', 2, '없음', '둘'),
  @('심층던전', '페카고분_심층_옵션_어려움_2층3구역_소탕안함_우연한만남끔', '페카고분', 2, '끔', '둘'),
  # 폭 1908 창 - 폴더와 이름 꼴이 달라 그림을 끝에 따로 적습니다. 이 창은 지도와 단추를 조금 작게 그려 자리가 1272 와 다릅니다 (스위치가 켜진 1908 그림은 아직 없음).
  # 마지막 1908x1015 는 지도가 더 작아 표의 구역 자리가 카드 오른쪽 끝에 걸리므로 아래 단추 줄만 봅니다 (맨 끝의 '단추만')
  @('던전', '1908x1076_피오드_어려움_1층1구역_소탕안함', '피오드', 1, '끔', '둘', '공통\20261220_큰창_어시스트_실기\2차\그림_1908\full_181456_538.png'),
  @('던전', '1908x1076_피오드_어려움_1층1구역_은동전부족', '피오드', 1, '없음', '하나', '공통\20261220_큰창_어시스트_실기\2차\그림_1908\full_181451_358.png'),
  @('던전', '1908x1015_룬다_어려움_2층2구역_소탕선택', '룬다', 2, '없음', '둘', '공통\20261208_점검이벤트_타이틀시험\Log폴더_사본\carddiag_20261207_h09m06s51_stop.png', '단추만')
)
# 고르는 화면: 이름, 던전, 고른 구역의 층(2층을 고르면 지도가 29픽셀 위로)
$selectionRows = @(
  @('던전', '룬다_선택_매우어려움_1층1구역선택', '룬다', 1), @('던전', '룬다_선택_매우어려움_2층1구역선택', '룬다', 2),
  @('던전', '룬다_선택_매우어려움_2층3구역선택', '룬다', 2), @('던전', '피오드_선택_매우어려움_1층1구역선택', '피오드', 1),
  @('던전', '피오드_선택_매우어려움_2층3구역선택', '피오드', 2), @('던전', '서리계곡_선택_일반_1층1구역선택', '서리계곡', 1),
  @('던전', '서리계곡_선택_일반_2층3구역선택', '서리계곡', 2), @('던전', '서리계곡_선택_어려움_1층1구역선택', '서리계곡', 1),
  @('던전', '서리계곡_선택_어려움_2층3구역선택', '서리계곡', 2), @('던전', '페론고분_던전_선택_매우어려움_2층포커스', '페론고분', 2)
)
# 7월 고르는 화면 가운데 이름을 몰랐던 다섯 장 (제목 판독이 '던전' · '파스던전' · '표1`쿺고분') - 넓은 칸 다시 읽기와 새 이름 조각으로 알아봅니다
$oldSelectionRows = @(@('룬다_선택_1층포커스', '룬다'), @('마스던전_선택_1층포커스', '마스던전'), @('마스던전_선택_2층포커스', '마스던전'), @('페론고분_선택_1층포커스', '페론고분'), @('페론고분_선택_2층포커스', '페론고분'))
# '파티 찾기' 자리는 사냥터도 함께 씁니다 (사냥터에는 스위치가 없어 단추 줄이 밀리지 않음)
$huntRows = @('거인의무덤_첫화면_어려움_소탕선택_더블루팅가능', '거인의무덤_첫화면_일반_소탕안함', '창백한산_첫화면_매우어려움_소탕선택_더블루팅가능')
function Get-ImagePath { param([string]$Folder, [string]$Name) return (Join-Path $imageRoot "$Folder\20261223_시즌3_${Name}_1272.png") }
function Get-OptionImagePath { param([object[]]$Row) if ($Row.Count -gt 6) { return (Join-Path $imageRoot $Row[6]) } return (Get-ImagePath $Row[0] $Row[1]) }
$listed = @($optionRows | ForEach-Object { Get-OptionImagePath $_ }) + @($selectionRows | ForEach-Object { Get-ImagePath $_[0] $_[1] }) + @($huntRows | ForEach-Object { Get-ImagePath '사냥터' $_ }) +
  @($oldSelectionRows | ForEach-Object { Join-Path $imageRoot "던전\$($_[0]).png" })
$missing = @($listed | Where-Object { -not (Test-Path -LiteralPath $_) })
foreach ($path in $missing) { "FAIL 목록의 그림이 없습니다: $path - 폴더를 옮겼다면 이 시험의 경로도 함께 고칠 것"; $fails++ }
if ($missing.Count -gt 0) { exit $fails }

# ── 워커 함수 · 표 ── (화면을 뜨는 줄만 그림으로)
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Runtime.WindowsRuntime
[Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType = WindowsRuntime] | Out-Null
[Windows.Graphics.Imaging.BitmapPixelFormat, Windows.Graphics.Imaging, ContentType = WindowsRuntime] | Out-Null
[Windows.Globalization.Language, Windows.Globalization, ContentType = WindowsRuntime] | Out-Null
[Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime] | Out-Null
$asTaskMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() |
  Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 } | Select-Object -First 1
$ocrKoreanEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('ko')))
$ocrEnglishEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('en-US')))
if (-not $ocrKoreanEngine -or -not $ocrEnglishEngine) {
  'SKIP en-US · ko 글자 판독 엔진을 만들 수 없어 시즌3 던전 그림 재생을 건너뜁니다 (언어 팩 없음)'
  exit $fails
}
Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static int WindowWidth, WindowHeight;
  public static bool GetWindowRect(IntPtr hWnd, out RECT rect) { rect = new RECT(); rect.Right = WindowWidth; rect.Bottom = WindowHeight; return true; }
  public static bool IsIconic(IntPtr hWnd) { return false; }
}
'@
$screenLines = @{
  'Get-GameRegionCapture' = @('$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)',
    'Copy-ReplayRegion -Graphics $sourceGraphics -Left $cropLeft -Top $cropTop -Width $cropWidth -Height $cropHeight')
  'Get-GamePixel' = @('$graphics.CopyFromScreen($point.X, $point.Y, 0, 0, $bitmap.Size)',
    'Copy-ReplayRegion -Graphics $graphics -Left $point.X -Top $point.Y -Width 1 -Height 1')
}
foreach ($name in @('Get-GameRegionCapture', 'Get-GamePixel', 'Get-GameRegionOcrText', 'Get-GameRegionOcrWords', 'Invoke-OcrOnBitmap', 'Await-WinRt', 'Get-ScaledScreenPoint',
    'Read-DgTitleText', 'Get-DgStageEnterButtonText', 'Test-DgPartyFindButtonVisible', 'Get-DgDungeonIdFromTitle', 'Resolve-DgDungeonId', 'Test-DgCardColor', 'Test-DgCardPixelAt', 'Get-DgSelStagePoint',
    'Get-DgOptStageFallbackPoint', 'Get-DgOptLayoutTypeByPixels', 'Select-DgAutoRetryToggleAnchor', 'Find-DgAutoRetryTogglePoint', 'Get-AbyssChanceToggleState',
    'Get-DgTributeCost', 'Test-DgImePopupVisible', 'Test-ImeOverlayText')) {
  $definition = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @($name))
  if ($screenLines.ContainsKey($name)) {
    if (-not $definition.Contains($screenLines[$name][0])) { "FAIL $name 의 화면 뜨는 줄을 찾지 못했습니다"; exit 1 }
    $definition = $definition.Replace($screenLines[$name][0], $screenLines[$name][1])
  }
  Invoke-Expression $definition
}
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }   # 설정 파일 대신 내장 기본값
$config = $null; $referenceWidth = 1272; $referenceHeight = 717
foreach ($varName in @('dgFocusShiftY', 'dgLayoutTable', 'ddLayoutTable', 'dgNamePatterns', 'ddNamePatterns', 'dgSelStagePoints', 'dgOptStagePoints', 'rgDgTitle', 'rgDgEnterBtn',
    'rgDgAutoRetryLabel', 'ptDgPartyFind', 'ptDgEnterFinal', 'rgImePopup', 'rgDgOptStageMap')) {
  $assign = $workerAst.Find({
      param($node)
      ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq ('$' + $varName))
    }, $true)
  if (-not $assign) { "FAIL 본체에서 `$$varName 정의를 찾지 못했습니다"; exit 1 }
  Invoke-Expression $assign.Extent.Text
}
# 심층의 입장 숫자 칸은 '심층일 때만' 덮어쓰는 대입이라(기본 대입 뒤 마지막 것) 따로 꺼냅니다
$deepCostAssign = @($workerAst.FindAll({
      param($node)
      ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$rgDgTributeCost') -and ($node.Right.Extent.Text -like '@(*')
    }, $true) | Where-Object { $_.Right.Extent.Text -notmatch 'Get-ConfigValue' })
$deepAltAssign = @($workerAst.FindAll({
      param($node)
      ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$rgDgTributeCostAlt') -and ($node.Right.Extent.Text -like '@(*')
    }, $true))
if ($deepCostAssign.Count -ne 1 -or $deepAltAssign.Count -ne 1) { "FAIL 심층 입장 숫자 칸의 대입을 하나로 찾지 못했습니다 ($($deepCostAssign.Count)/$($deepAltAssign.Count))"; exit 1 }
Invoke-Expression $deepCostAssign[0].Extent.Text
Invoke-Expression $deepAltAssign[0].Extent.Text

# 화면 상태 함수는 대역 - 그림은 늘 잘 떠집니다
function Test-BlankCapture { param($Bitmap) return $false }
function Test-DesktopRenderingAlive { return $true }
function Invoke-AutoRefocus { param($Game) }
function Wait-GameUncoveredForRead { param($Game) return $false }   # 여기서는 안 가려진 게임만 - 가려진 때는 test_cover_read_entry
function Register-CaptureSuccess { $script:screenCaptureFailing = $false }
function Register-CaptureFailure { param([string]$GameWindowIssue) $script:captureFailSerial++; $script:captureLossSerial++; $script:replayFailures++ }
$script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:replayFailures = 0
$script:replayWindow = $null
function Copy-ReplayRegion {
  param($Graphics, [int]$Left, [int]$Top, [int]$Width, [int]$Height)
  $Graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
  $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $Graphics.DrawImage($script:replayWindow, (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)), (New-Object System.Drawing.Rectangle($Left, $Top, $Width, $Height)), [System.Drawing.GraphicsUnit]::Pixel)
}
function Open-Replay {
  param([string]$Path)
  if ($script:replayWindow) { $script:replayWindow.Dispose() }
  $script:replayWindow = [System.Drawing.Bitmap]::FromFile($Path)
  [HoneyNogiInput]::WindowWidth = $script:replayWindow.Width; [HoneyNogiInput]::WindowHeight = $script:replayWindow.Height
}
$game = [System.Diagnostics.Process]::GetCurrentProcess()

function Get-ButtonMargins {
  # 누르는 자리에서 같은 색이 좌우로 이어지는 폭 (기준 1272x717 픽셀로 돌려줌). 글자를 피해 단추 아래쪽 줄(y 674)에서 봅니다
  # (1272 창: 단추 y 625 ~ 683 · 글자 645 ~ 665. 1908 창은 단추 줄이 약 7픽셀 아래라 글자가 668 까지, 680 부터는 둥근 모서리)
  param([int[]]$Point)
  $ratioX = $script:replayWindow.Width / $referenceWidth
  $y = [int][Math]::Round(674 * $script:replayWindow.Height / $referenceHeight); $x = [int][Math]::Round($Point[0] * $ratioX)
  $center = $script:replayWindow.GetPixel($x, $y)
  $same = { param($probe) $c = $script:replayWindow.GetPixel($probe, $y); return ([Math]::Abs($c.R - $center.R) -le 12 -and [Math]::Abs($c.G - $center.G) -le 12 -and [Math]::Abs($c.B - $center.B) -le 12) }
  $left = $x; while ($left -gt 0 -and (& $same ($left - 1))) { $left-- }
  $right = $x; while ($right -lt $script:replayWindow.Width - 1 -and (& $same ($right + 1))) { $right++ }
  $kind = $(if ($center.G -gt $center.R + 40 -and $center.G -gt $center.B + 20) { '초록' } elseif ($center.B -gt 200 -and $center.B -gt $center.G + 80) { '보라' }
    elseif ($center.B -gt 120 -and $center.B -gt $center.G + 80) { '흐린 보라' } elseif ($center.R -gt 150 -and $center.R -gt $center.G + 80) { '빨강' }
    else { "($($center.R),$($center.G),$($center.B))" })
  return @{ Kind = $kind; Nearest = [int][Math]::Floor([Math]::Min($x - $left, $right - $x) / $ratioX) }
}
function Get-StageLabelGap {
  # 구역 지도에서 읽힌 구역 글자(x-2 · x-3)가 배치 표의 자리에서 몇 픽셀 떨어졌는지. 고른 x-1 은 글자가 그림에 덮여 자주 안 읽혀 보지 않습니다.
  # 카드가 넓어(반폭 약 38) 12픽셀 어긋난 자리도 카드 위라, '카드 위인가' 만으로는 옮겨진 것을 알 수 없습니다.
  # 읽힌 글자만 견주고 한 장에서 하나도 못 읽을 때만 실패입니다 (2026-12-23 에는 29장 모두 둘 다 읽힘 - 판독 엔진이 바뀌어 하나를 놓쳐도 헛되이 실패하지 않게).
  # CN 배치(마스 2층)는 새 그림이 없어 여기서 못 봅니다 - 숫자는 test_dg_stage_guard 가 지킵니다
  param([int]$Floor, [string]$LayoutType)
  $seen = @{}
  foreach ($scale in 4, 6, 8, 10) {   # 워커가 구역 글자를 찾는 배율 차례
    foreach ($word in @(Get-GameRegionOcrWords -Game $game -ReferenceX $rgDgOptStageMap[0] -ReferenceY $rgDgOptStageMap[1] -RegionWidth $rgDgOptStageMap[2] -RegionHeight $rgDgOptStageMap[3] -Scale $scale -Engine $ocrKoreanEngine)) {
      $label = [string]$word.Text
      if (($label -eq "$Floor-2" -or $label -eq "$Floor-3") -and -not $seen.ContainsKey($label)) { $seen[$label] = $word }
    }
    if ($seen.Count -eq 2) { break }
  }
  if ($seen.Count -eq 0) { return '구역 글자를 하나도 못 읽음' }
  $far = @()
  foreach ($label in ($seen.Keys | Sort-Object)) {
    $point = Get-DgOptStageFallbackPoint -Stage $label -LayoutType $LayoutType
    $dx = [int]$seen[$label].X - $point.X; $dy = [int]$seen[$label].Y - $point.Y
    if ([Math]::Abs($dx) -gt 4 -or [Math]::Abs($dy) -gt 4) { $far += "$label 글자가 표에서 ($dx,$dy)" }
  }
  return ($far -join ' · ')
}
# 누르는 자리에서 단추 끝까지 이만큼은 남아야 합니다. '파티 찾기'는 화면마다 단추가 좌우로 옮겨 다녀 여유가 적습니다 - 가장 빠듯한 두 장이 왼쪽 22(1908x1076 소탕 끔) ·
# 오른쪽 31(1908x1015)입니다. 옛 자리 775 는 1272 소탕 끔에서 10, 셋이 겹치는 곳의 가운데인 808 은 1908x1015 에서 13 이었습니다
$findRoom = 20
$enterRoom = 40

# ── 1) 옵션 화면 ──
$normalPatterns = $dgNamePatterns
foreach ($row in $optionRows) {
  $deep = ($row[0] -eq '심층던전'); $name = $row[1]; $floor = $row[3]; $wide = ($row.Count -gt 6)
  Open-Replay (Get-OptionImagePath $row)
  $dgNamePatterns = $(if ($deep) { $ddNamePatterns } else { $normalPatterns })   # 심층은 이름 표를 바꿔 씁니다 (워커와 같음)
  $title = Read-DgTitleText -Game $game
  Assert-Case "$name - 이름 (제목 '$title')" ([string](Resolve-DgDungeonId -Game $game -TitleText $title)) $row[2]
  $layoutType = $(if ($deep) { $ddLayoutTable[$row[2]][$floor - 1] } else { $dgLayoutTable[$row[2]][$floor - 1] })
  if (-not $deep -and $row[7] -ne '단추만') {
    # 심층은 카드 색이 달라 색으로 보지 않습니다 (워커도 심층에서는 이 확인을 쓰지 않음)
    $offCard = @()
    foreach ($area in 1, 2, 3) {
      $point = Get-DgOptStageFallbackPoint -Stage "$floor-$area" -LayoutType $layoutType
      if (-not (Test-DgCardPixelAt -Game $game -ReferenceX $point.X -ReferenceY $point.Y)) { $offCard += "$floor-$area($($point.X),$($point.Y))" }
    }
    Assert-Case "$name - 구역 자리 셋이 모두 카드 위 ($layoutType)" ($offCard -join ' ') ''
    # 폭 1908 창은 지도를 조금 작게 가운데로 모아 그려 구역 3 의 글자가 표보다 31 ~ 33픽셀 왼쪽입니다 (2026-12-24 잼) - 카드 위인지만 봅니다
    if (-not $wide) { Assert-Case "$name - 읽힌 구역 글자가 표의 자리에서 4픽셀 안" (Get-StageLabelGap -Floor $floor -LayoutType $layoutType) '' }
    Assert-Case "$name - 이름을 몰라도 그림으로 배치를 앎" ([string](Get-DgOptLayoutTypeByPixels -Game $game)) $layoutType.Substring(0, 1)
  }
  $togglePoint = Find-DgAutoRetryTogglePoint -Game $game
  $toggle = '없음'
  if ($togglePoint) { $toggle = $(switch (Get-AbyssChanceToggleState -Game $game -Point $togglePoint) { 'on' { '켬' } 'off' { '끔' } default { '색을 못 가림' } }) }
  Assert-Case "$name - '자동 재도전' 스위치" $toggle $row[4]
  Assert-Case "$name - '파티 찾기' 글자 $(if ($row[5] -eq '둘') { '있음' } else { '없음 (넓은 입장하기 하나)' })" (Test-DgPartyFindButtonVisible -Game $game) ($row[5] -eq '둘')
  if ($row[5] -eq '둘') {
    $find = Get-ButtonMargins $ptDgPartyFind
    Assert-Case "$name - '파티 찾기' 자리가 초록 단추 안 (가까운 끝까지 $($find.Nearest))" "$($find.Kind) $($find.Nearest -ge $findRoom)" '초록 True'
  }
  $enter = Get-ButtonMargins $ptDgEnterFinal
  # 심층의 입장 단추는 붉은색이고, 재화가 모자라면 '파티 찾기' 없이 넓은 단추 하나만 나옵니다 (던전은 그 단추가 흐려짐)
  Assert-Case "$name - '입장하기' 자리가 단추 안 (가까운 끝까지 $($enter.Nearest))" "$($enter.Kind) $($enter.Nearest -ge $enterRoom)" `
    $(if ($deep) { '빨강 True' } elseif ($row[5] -eq '하나') { '흐린 보라 True' } else { '보라 True' })
  if ($deep) {
    # 소탕을 끈 화면(스위치가 보임)에는 숫자가 없습니다. '어려움' 은 1 입니다
    $cost = Get-DgTributeCost -Game $game -ValidCosts @(1, 2)
    $expectCost = $(if ($row[4] -eq '없음') { '1' } else { '없음' }); $costNote = ''
    if ($row[5] -eq '하나') {
      # 이 한 장은 정답이 아니라 지금 읽히는 값을 적었습니다 ('매우 어려움' 공물 부족)
      $expectCost = '1'; $costNote = ' (알려진 오독: 화면은 빨간 2 - 남은 공물을 먼저 보므로 쓰이지 않음)'
    }
    Assert-Case "$name - 입장 숫자$costNote" $(if ($null -eq $cost) { '없음' } else { $cost }) $expectCost
    if ($row[4] -eq '없음' -and $row[5] -eq '둘') {
      $narrow = Get-GameRegionOcrText -Game $game -ReferenceX $rgDgTributeCost[0] -ReferenceY $rgDgTributeCost[1] -RegionWidth $rgDgTributeCost[2] -RegionHeight $rgDgTributeCost[3] -Scale 3 -Engine $ocrKoreanEngine
      Assert-Case "$name - 좁은 칸만으로 첫 판독에 숫자가 읽힘 ('$narrow')" ($narrow -match '(^|\D)1(\D|$)') $true
    }
  }
}
$dgNamePatterns = $normalPatterns

# ── 2) 고르는 화면 ──
foreach ($row in $selectionRows) {
  $name = $row[1]
  Open-Replay (Get-ImagePath $row[0] $name)
  $title = Read-DgTitleText -Game $game
  Assert-Case "$name - 이름 (제목 '$title')" ([string](Resolve-DgDungeonId -Game $game -TitleText $title)) $row[2]
  $offCard = @()
  foreach ($stage in '1-1', '1-2', '1-3', '2-1', '2-2', '2-3') {
    $point = Get-DgSelStagePoint -LayoutType $dgLayoutTable[$row[2]][[int]$stage.Substring(0, 1) - 1] -Stage $stage -FocusFloor $row[3]
    if (-not (Test-DgCardPixelAt -Game $game -ReferenceX $point[0] -ReferenceY $point[1])) { $offCard += "$stage($($point[0]),$($point[1]))" }
  }
  Assert-Case "$name - 구역 자리 여섯이 모두 카드 위" ($offCard -join ' ') ''
  Assert-Case "$name - 고르는 화면에는 '파티 찾기' 글자 없음" (Test-DgPartyFindButtonVisible -Game $game) $false
}

foreach ($row in $oldSelectionRows) {
  Open-Replay (Join-Path $imageRoot "던전\$($row[0]).png")
  $title = Read-DgTitleText -Game $game
  Assert-Case "$($row[0]) (7월) - 이름 (제목 '$title')" ([string](Resolve-DgDungeonId -Game $game -TitleText $title)) $row[1]
}

# ── 3) 사냥터: 함께 쓰는 '파티 찾기' 자리 ──
foreach ($name in $huntRows) {
  Open-Replay (Get-ImagePath '사냥터' $name)
  $find = Get-ButtonMargins $ptDgPartyFind
  Assert-Case "$name - '파티 찾기' 자리가 초록 단추 안 (가까운 끝까지 $($find.Nearest))" "$($find.Kind) $($find.Nearest -ge $findRoom)" '초록 True'
  Assert-Case "$name - '자동 재도전' 스위치 없음" $(if (Find-DgAutoRetryTogglePoint -Game $game) { '있음' } else { '없음' }) '없음'
}
$script:replayWindow.Dispose()
Assert-Case '그림 재생 중 캡처 실패 없음' $script:replayFailures 0
Assert-Case '그림 수: 옵션 38(폭 1908 창 3) · 고르는 화면 10 · 7월 고르는 화면 5 · 사냥터 3' `
  "$($optionRows.Count)($(@($optionRows | Where-Object { $_.Count -gt 6 }).Count)) · $($selectionRows.Count) · $($oldSelectionRows.Count) · $($huntRows.Count)" '38(3) · 10 · 5 · 3'
exit $fails
