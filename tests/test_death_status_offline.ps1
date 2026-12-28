# 쓰러진 화면 '남은 부활 횟수' 그림 재생 (2026-12-23 - coordsVersion 18)
# 10월쯤 게임 화면이 바뀌어 쓰러진 화면의 글자가 약 12픽셀 아래로 내려왔습니다. 1272 창에서는 횟수 줄(세로 270 ~ 281)이 읽는 칸의 아래 끝(280)에 걸려
# 그전에는 모두 읽던 1 · 3 ~ 6 도 24번 중 11번을 못 읽고 R키부터 눌렀습니다. 그전부터 1272 창에서는 '2/3' 이 '기3' 으로 읽혔습니다. 여기서 고정하는 것:
#   §1 고치기 전 재현 - 바뀐 화면 그림을 옛 칸(높이 120)으로 읽으면 쓰러진 것은 알아도 횟수를 못 읽음
#   §2 실제 그림 - 지금 소스의 칸과 판정으로 읽은 횟수와 '부활할 수 없습니다' 안내가 그림과 같음 (바뀐 화면 두 장 · 9월 화면 · 파티 · 큰 창 · 횟수 줄이 없는 화면)
#   §3 흉내 - 9월 그림을 가운데 글자가 12픽셀 내려온 것처럼 읽음. 바뀐 뒤의 1272 창 그림이 두 장(같은 죽음, 0/3)뿐이라 둔 것이고 실제 그림이 아닙니다
# 판독은 워커의 Get-DeathScreenInfo 를 통째로 돌립니다 (바꾸는 곳은 화면 취득 한 줄). 판정 규칙의 글자 진리표는 test_wipe_revive 입니다.
# 던전이미지 폴더가 없으면 SKIP, 폴더가 있는데 목록 그림이 없으면 FAIL, 한국어 엔진이 없으면 SKIP.
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -eq "$Expect") { "OK   {0}: {1}" -f $Name, $Actual }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $Actual, $Expect; $script:fails++ }
}

# ── 그림 목록 (던전이미지 아래 경로). Expect = 쓰러짐/횟수/전멸/오른쪽 아래 읽는 칸 안에 '부활할 수 없습니다' 안내가 있는지 - 그림을 눈으로 보고 적은 값 ──
$newLayoutDir = '사망부활\20261128_v2113_사망퇴장NPC_실기'
$firstReviveDir = '사망부활\20260925_v2112_부활상태머신_실기1_솔로어비스_상한10뒤코드4'
$blankReadDir5 = '사망부활\20260925_v2112_GUI거점퇴장3판연속_실기5_통과\프레임_남은횟수OCR공백'
$blankReadDir6 = '사망부활\20260926_v2112_구현리뷰2차반영_실기6_통과_거점퇴장5회\프레임_남은횟수OCR공백_6건'
$newLayoutRow = [pscustomobject]@{ Rel = "$newLayoutDir\frames\cap_060218_989_1272x717.png"; Expect = 'True/0/False/True'; Note = '바뀐 화면 1272 0/3 - 글자가 멈춘 뒤 (퇴장 창이 떠 있음)' }
$realRows = @(
  $newLayoutRow
  [pscustomobject]@{ Rel = "$newLayoutDir\관측기_obs_20261128_055146\cap_060213_564_00015_dead.png"; Expect = 'True/0/False/False'; Note = '바뀐 화면 1272 0/3 - 글자가 내려오는 중 (버튼이 뜨기 전)' }
  [pscustomobject]@{ Rel = "$blankReadDir5\cap_214728_711_1272x717.png"; Expect = 'True/2/False/False'; Note = "9월 1272 2/3 - '기3' 으로 읽힘" }
  [pscustomobject]@{ Rel = "$blankReadDir6\cap_011217_368_1272x717.png"; Expect = 'True/2/False/False'; Note = "9월 1272 2/3 - '기3' 으로 읽힘" }
  [pscustomobject]@{ Rel = "$firstReviveDir\cap_190244_055_1272x717.png"; Expect = 'True/2/False/False'; Note = "9월 1272 2/3 - '기3' 으로 읽힘" }
  [pscustomobject]@{ Rel = "$blankReadDir6\cap_011642_211_1272x717.png"; Expect = 'True/2/False/False'; Note = "9월 1272 2/3 막 떠오르는 순간 - '기3' 으로 읽힘" }
  [pscustomobject]@{ Rel = "$blankReadDir6\cap_010345_213_1272x717.png"; Expect = 'True/2/False/False'; Note = "9월 1272 2/3 - 옛 칸은 '2/3', 늘린 칸은 '기3' 으로 읽힘" }
  [pscustomobject]@{ Rel = "$blankReadDir6\cap_010803_620_1272x717.png"; Expect = 'True/2/False/False'; Note = '9월 1272 2/3 막 떠오르는 순간 - 옛 칸은 쓰러진 것도 놓침' }
  [pscustomobject]@{ Rel = "$blankReadDir5\cap_214850_993_1272x717.png"; Expect = 'True/0/False/True'; Note = '9월 1272 0/3 - 버튼이 한 줄' }
  [pscustomobject]@{ Rel = "$firstReviveDir\cap_190107_368_1272x717.png"; Expect = 'True/0/False/False'; Note = '9월 1272 0/3 - 버튼이 두 줄이라 안내가 읽는 칸 밖 (횟수로만 앎)' }
  [pscustomobject]@{ Rel = '사망부활\20260926_v2112_파티우연한만남_거점앵커미탐_예산소진_코드4\error_20260926_h03m13s21.png'; Expect = 'True/0/False/True'; Note = '9월 1272 파티 0/6 - 거점 버튼이 없는 화면' }
  [pscustomobject]@{ Rel = '어비스\20260921_파티장4인_토글OFF_입장하기_파티패널준비취소_다른던전가기2회_실측\cap_203959_300_1272x717.png'; Expect = 'True/5/False/False'; Note = '9월 1272 파티 5/6' }
  [pscustomobject]@{ Rel = '사망부활\1_제한형_개인_남은부활3-3_여신상+여기서.png'; Expect = 'True/3/False/False'; Note = '1315 3/3' }
  [pscustomobject]@{ Rel = '사망부활\2_제한형_파티_남은부활4-6_여기서만.png'; Expect = 'True/4/False/False'; Note = '1315 파티 4/6' }
  [pscustomobject]@{ Rel = '어비스\20261001_⑥e_실기\frames2\cap_151019_053_1908x1076.png'; Expect = 'True/6/False/False'; Note = '1908 6/6' }
  [pscustomobject]@{ Rel = '사망부활\3_무제한형_심층_중앙전파괴_제보건.png'; Expect = 'True/null/False/False'; Note = '심층 - 횟수 줄이 없는 화면' }
  [pscustomobject]@{ Rel = '사망부활\6_전멸_여신상버튼.png'; Expect = 'False/null/True/False'; Note = '전멸 화면' }
)
# 흉내에는 11 · 12 · 13픽셀 어디서나 읽힌 그림만 둡니다 (글자가 멈추는 자리가 그림마다 1픽셀쯤 다름)
$shiftedRows = @(
  [pscustomobject]@{ Rel = "$blankReadDir5\cap_214850_993_1272x717.png"; Expect = 'True/0/False/True'; Note = '0/3' }
  [pscustomobject]@{ Rel = "$blankReadDir6\cap_011217_368_1272x717.png"; Expect = 'True/2/False/False'; Note = '2/3' }
  [pscustomobject]@{ Rel = "$firstReviveDir\cap_190244_055_1272x717.png"; Expect = 'True/2/False/False'; Note = '2/3' }
  [pscustomobject]@{ Rel = '어비스\20260921_파티장4인_토글OFF_입장하기_파티패널준비취소_다른던전가기2회_실측\cap_203959_300_1272x717.png'; Expect = 'True/5/False/False'; Note = '파티 5/6' }
)
$imageRoot = Join-Path $projectRoot '던전이미지'
if (-not (Test-Path -LiteralPath $imageRoot)) { "SKIP 그림 재생: 던전이미지 폴더가 없어 건너뜁니다 (로컬 전용 - 개발 PC 외): $imageRoot"; exit $fails }
foreach ($listedRow in $realRows + $shiftedRows) {
  if (-not (Test-Path -LiteralPath (Join-Path $imageRoot $listedRow.Rel))) {
    "FAIL 목록 그림 없음 ($($listedRow.Note)): 던전이미지\$($listedRow.Rel) - 폴더를 옮겼다면 이 시험의 경로도 함께 고칠 것"
    $fails++
  }
}
if ($fails -gt 0) { exit $fails }

# ── 준비: 한국어 엔진 · 워커의 읽는 칸(기본값)과 판독 함수 ──
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Runtime.WindowsRuntime
[Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
[Windows.Graphics.Imaging.BitmapPixelFormat, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
[Windows.Globalization.Language, Windows.Globalization, ContentType=WindowsRuntime] | Out-Null
[Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null
$asTaskMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() |
  Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 } |
  Select-Object -First 1
$ocrKoreanEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('ko')))
if (-not $ocrKoreanEngine) { 'SKIP 그림 재생: 한국어 OCR 엔진을 만들 수 없어 건너뜁니다 (ko 언어 팩 없음)'; exit $fails }
$config = $null
function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }   # config.json 값이 기본값과 같은지는 test_audit_fixes 가 봅니다
function Get-ConfigInteger { param([object]$Root, [string[]]$Path, [int]$Default, [int]$Minimum, [int]$Maximum) return $Default }
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
foreach ($constantName in @('$referenceWidth', '$referenceHeight', '$rgDeathStatus', '$rgReviveBlockedNote')) {
  $assignment = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq $constantName) })
  if ($assignment.Count -ne 1) { "FAIL 워커 최상위의 $constantName 대입문이 1곳이 아닙니다 ($($assignment.Count)곳)"; exit 1 }
  Invoke-Expression $assignment[0].Extent.Text
}
Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static int WindowWidth, WindowHeight;
  public static bool GetWindowRect(IntPtr windowHandle, out RECT rect) { rect = new RECT(); rect.Right = WindowWidth; rect.Bottom = WindowHeight; return true; }
  public static bool IsIconic(IntPtr windowHandle) { return false; }
}
'@
$fakeGame = [System.Diagnostics.Process]::GetCurrentProcess()   # 판독 함수의 형식이 Process 라 이 프로세스를 넘깁니다 - 창은 위 가짜 클래스가 답합니다
$script:screenCaptureFailing = $false
function Test-BlankCapture { param($Bitmap) return $false }
function Register-CaptureSuccess { $script:screenCaptureFailing = $false }
function Wait-GameUncoveredForRead { param($Game) return $false }   # 여기서는 안 가려진 게임만 - 가려진 때는 test_cover_read_entry
$script:windowImage = $null; $script:shiftPixels = 0; $script:copiedTops = @()
function Copy-ReplayRegion {
  # 화면 취득 자리: 그림의 같은 칸을 1:1 로 옮깁니다. shiftPixels 만큼 위에서 뜨면 글자가 그만큼 아래로 내려온 것과 같습니다.
  # 바뀐 화면에서 내려온 것은 가운데 글자뿐이라(오른쪽 아래 버튼과 안내는 6픽셀쯤 올라감) 창 아래쪽 절반은 옮기지 않습니다
  param($Graphics, [int]$Left, [int]$Top, [int]$Width, [int]$Height)
  $shift = $(if ($Top -lt $script:windowImage.Height / 2) { $script:shiftPixels } else { 0 })
  $sourceTop = $Top - $shift
  $script:copiedTops += "$Top→$sourceTop"
  $Graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
  $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $Graphics.DrawImage($script:windowImage, (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)),
    (New-Object System.Drawing.Rectangle($Left, $sourceTop, $Width, $Height)), [System.Drawing.GraphicsUnit]::Pixel)
}
$captureSource = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-GameRegionCapture'))
$screenCopyLine = '$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)'
$replaySource = $captureSource.Replace($screenCopyLine, 'Copy-ReplayRegion -Graphics $sourceGraphics -Left $cropLeft -Top $cropTop -Width $cropWidth -Height $cropHeight')
Assert-Case '재생 전제: 화면 취득 한 줄을 그림으로 바꿨고, 실제 화면을 읽는 줄이 남지 않음' ('{0}/{1}' -f [regex]::Matches($captureSource, [regex]::Escape($screenCopyLine)).Count, [regex]::Matches($replaySource, 'CopyFromScreen').Count) '1/0'
if ($fails -gt 0) { exit $fails }   # 남은 채로 이어 가면 그림 대신 이 PC 의 실제 화면을 읽습니다
Invoke-Expression $replaySource
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Invoke-OcrOnBitmap', 'Await-WinRt', 'Get-GameRegionOcrText', 'Get-DeathInfoFromText', 'Test-ReviveBlockedNoteText', 'Get-DeathScreenInfo')) {
  Invoke-Expression $definition
}
function Read-DeathImage {
  # 그림을 게임 창 대신 올리고(창 크기 = 그림 크기) 워커 판독을 통째로 돌려 '쓰러짐/횟수/전멸/안내' 로 적습니다
  param([string]$Rel, [int]$ShiftPixels = 0)
  $script:windowImage = New-Object System.Drawing.Bitmap((Join-Path $imageRoot $Rel))
  try {
    [HoneyNogiInput]::WindowWidth = $script:windowImage.Width; [HoneyNogiInput]::WindowHeight = $script:windowImage.Height
    $script:shiftPixels = $ShiftPixels; $script:copiedTops = @()
    $info = Get-DeathScreenInfo -Game $fakeGame
  } finally { $script:windowImage.Dispose(); $script:windowImage = $null; $script:shiftPixels = 0 }
  return ('{0}/{1}/{2}/{3}' -f [bool]$info.Dead, $(if ($null -eq $info.Remaining) { 'null' } else { $info.Remaining }), [bool]$info.Wiped, [bool]$info.Blocked)
}

# ── §1. 고치기 전 재현 ──
$currentRegion = $rgDeathStatus
$rgDeathStatus = @(500, 160, 290, 120)   # 고치기 전 칸 (그때 값이라 숫자로 적음)
Assert-Case "§1 고치기 전 재현: 옛 칸으로 읽으면 횟수를 못 읽음 ($($newLayoutRow.Note))" (Read-DeathImage -Rel $newLayoutRow.Rel) 'True/null/False/True'
$rgDeathStatus = $currentRegion

# ── §2. 실제 그림 ──
foreach ($realRow in $realRows) { Assert-Case "§2 $($realRow.Note)" (Read-DeathImage -Rel $realRow.Rel) $realRow.Expect }

# ── §3. 흉내 (글자가 12픽셀 내려온 것처럼) ──
# 아래 네 그림은 §2 에도 있어, 옮기지 않아도 값이 같습니다 - 실제로 옮겨 떴는지부터 봅니다
[void](Read-DeathImage -Rel $shiftedRows[0].Rel -ShiftPixels 12)
Assert-Case '§3 흉내 전제: 가운데 글자 칸만 12픽셀 위에서 뜨고 오른쪽 아래 안내 칸은 그대로' ($script:copiedTops -join ' ') '160→148 585→585'
foreach ($shiftedRow in $shiftedRows) { Assert-Case "§3 흉내 12픽셀 아래 - 9월 1272 $($shiftedRow.Note)" (Read-DeathImage -Rel $shiftedRow.Rel -ShiftPixels 12) $shiftedRow.Expect }

exit $fails
