# 재화 줄 읽기와 사냥터 첫 화면의 색 - 실제 그림 재생 (2026-12-25 신설)
#
# 게임이 결과 화면의 재화를 '가진 수/최대 수'로 적게 바뀌어 은동전 5개를 150개로 읽은 실사고의 그림과, 하트토큰이 다섯 자리라 공물 2개를 0개로 읽은 그림입니다.
#   §1 고치기 전 재현 : 그때 식으로 읽으면 150 · 0 (그때 식을 이 시험 안에 그대로 옮겨 적음)
#   §2 재화 줄       : 지금 소스의 함수로 읽은 수 - 옵션 · 선택 화면용(Get-DgCoinBalance)과 결과 화면용(Get-DgResultCoinBalance - 쌍만 · 모자라면 두 번)
#   §3 첫 화면의 색   : 10개 미만 / 10 ~ 19개 / 넉넉함 (작은 창 · 1788 · 1908)
#   §4 흉내          : 큰 창의 모자란 첫 화면은 본 적이 없어, 넉넉한 그림의 흰 '10' 을 빨갛게 · 단추를 흐리게 칠하고 다른 창 모양으로도 옮겨 그린 것.
#                      진짜 화면이 아니고 재는 자리만 봅니다
# 워커의 진짜 함수로 읽습니다 - 바꾸는 곳은 화면을 뜨는 한 줄. 누른 것 · 종료 코드 · 글은 tests\test_ht_coin_stop.ps1
# 던전이미지 폴더가 없으면 SKIP, 폴더가 있는데 목록 그림이 없으면 FAIL, 한국어 엔진이 없으면 SKIP.
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  $actualText = $(if ($null -eq $Actual) { '모름' } else { "$Actual" })
  if ($actualText -ceq "$Expect") { "OK   {0}: {1}" -f $Name, $actualText }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $actualText, $Expect; $script:fails++ }
}

# ── 그림 목록 (던전이미지 아래 경로) ──
$huntFrames = '사냥터\20261225_v2113_거인의무덤_실기\프레임'; $paleFrames = '사냥터\20261225_v2113_창백한산_실기\프레임'; $readFrames = '사냥터\20261225_은동전_판독'
$bigFrames = '공통\20261220_큰창_어시스트_실기\2차\그림_1908'
$dungeonFrames = '던전\20261225_v2113_서리계곡_실기\프레임_옵션_결과'; $deepFrames = '심층던전\20261225_v2113_페론고분_실기\프레임_옵션_결과'
$balanceRows = @(
  # Deep, 옛 식, 지금 옵션 · 선택 화면용, 지금 결과 화면용, 읽은 배율(결과 화면용)
  [pscustomobject]@{ Rel = "$huntFrames\n_012628_565.png"; Deep = $false; Old = '150'; Now = '5'; Result = '5'; Scales = '4 5'; Note = '사냥터 결과 5/150' }
  [pscustomobject]@{ Rel = "$huntFrames\n_012630_591.png"; Deep = $false; Old = '150'; Now = '5'; Result = '5'; Scales = '4 5'; Note = '사냥터 결과 5/150 (다음 판을 누르는 순간)' }
  [pscustomobject]@{ Rel = "$huntFrames\n_012626_534.png"; Deep = $false; Old = '50'; Now = '50'; Result = '모름'; Scales = '4'; Note = '사냥터 결과 - 게임 커서가 5/1 을 덮음' }
  [pscustomobject]@{ Rel = "$dungeonFrames\n_005726_509.png"; Deep = $false; Old = '150'; Now = '14'; Result = '14'; Scales = '4 5'; Note = '던전 결과 14/150' }
  [pscustomobject]@{ Rel = "$dungeonFrames\n_010149_438.png"; Deep = $false; Old = '150'; Now = '14'; Result = '14'; Scales = '4 5'; Note = '던전 결과 14/150 - 금화 앞에 괄호가 붙어 읽힘' }
  [pscustomobject]@{ Rel = "$deepFrames\n_004225_205.png"; Deep = $true; Old = '모름'; Now = '2'; Result = '2'; Scales = '4'; Note = '심층 결과 2/15' }
  [pscustomobject]@{ Rel = "$deepFrames\n_005115_209.png"; Deep = $true; Old = '모름'; Now = '2'; Result = '2'; Scales = '4'; Note = '심층 결과 2/15' }
  [pscustomobject]@{ Rel = "$deepFrames\n_004613_869.png"; Deep = $true; Old = '모름'; Now = '모름'; Result = '모름'; Scales = '4'; Note = '심층 결과 - 공물 쌍이 잘려 읽힘' }
  [pscustomobject]@{ Rel = "$deepFrames\n_004044_016.png"; Deep = $true; Old = '0'; Now = '2'; Result = '모름'; Scales = '4'; Note = '심층 옵션 - 하트토큰 다섯 자리' }
  [pscustomobject]@{ Rel = "$deepFrames\n_004923_040.png"; Deep = $true; Old = '0'; Now = '2'; Result = '모름'; Scales = '4'; Note = '심층 옵션 - 하트토큰 다섯 자리' }
  [pscustomobject]@{ Rel = "$deepFrames\n_004024_816.png"; Deep = $true; Old = '0'; Now = '2'; Result = '모름'; Scales = '4'; Note = '심층 구역 선택 2개' }
  [pscustomobject]@{ Rel = '심층던전\남쪽폐허_심층_선택_2층포커스.png'; Deep = $true; Old = '모름'; Now = '3'; Result = '모름'; Scales = '4'; Note = '심층 구역 선택 3개' }
  [pscustomobject]@{ Rel = '심층던전\페카고분_심층_선택_1층포커스.png'; Deep = $true; Old = '0'; Now = '3'; Result = '모름'; Scales = '4'; Note = '심층 구역 선택 3개' }
  [pscustomobject]@{ Rel = '심층던전\20261223_시즌3_페론고분_심층_선택_어려움_목록맨위_1272.png'; Deep = $true; Old = '모름'; Now = '1'; Result = '모름'; Scales = '4'; Note = '심층 구역 선택 1개' }
  [pscustomobject]@{ Rel = '심층던전\20260911_심층결과화면_다시하기_미탐지_1908\error_20260911_h12m27s46.png'; Deep = $true; Old = '모름'; Now = '3'; Result = '모름'; Scales = '4'; Note = '1908 심층 결과 (9월 - 수만 나오던 때)' }
  [pscustomobject]@{ Rel = '어시스트\커스텀_미사용버튼_상태.png'; Deep = $true; Old = '0'; Now = '0'; Result = '모름'; Scales = '4'; Note = '심층 옵션 - 공물이 진짜로 0개' }
  # 1908 창(배율 100%)은 숫자가 더 위에 있어 예전 칸(위 52)이 위쪽을 잘랐습니다 - 결과 화면도 옵션 화면도 하나도 못 읽던 것
  [pscustomobject]@{ Rel = "$bigFrames\full_181656_649.png"; Deep = $false; Old = '모름'; Now = '6'; Result = '6'; Scales = '4 5'; Note = '1908 던전 결과 6/150' }
  [pscustomobject]@{ Rel = "$bigFrames\full_181456_998.png"; Deep = $false; Old = '모름'; Now = '6'; Result = '모름'; Scales = '4'; Note = '1908 던전 옵션 6개' }
  [pscustomobject]@{ Rel = '던전\20260811_제목판독오판_1908창_옵션화면.png'; Deep = $false; Old = '모름'; Now = '10'; Result = '모름'; Scales = '4'; Note = '1908 던전 옵션 10개' }
  [pscustomobject]@{ Rel = '던전\20260813_제목꼬리소실_네이티브1908_옵션2층2구역.png'; Deep = $false; Old = '모름'; Now = '37'; Result = '모름'; Scales = '4'; Note = '1908 던전 옵션 37개' }
  [pscustomobject]@{ Rel = '공통\20261208_점검이벤트_타이틀시험\Log폴더_사본\carddiag_20261207_h09m06s41_set-fail.png'; Deep = $false; Old = '모름'; Now = '35'; Result = '모름'; Scales = '4'; Note = '1908x1015 던전 옵션 35개' }
  [pscustomobject]@{ Rel = '던전\20261002_시간지정_실기\frames_실기2\cap_202417_571_1272x717.png'; Deep = $false; Old = '100'; Now = '110'; Result = '110'; Scales = '4'; Note = '던전 결과 110/100 (최대 수가 100 이던 때)' }
  [pscustomobject]@{ Rel = '던전\20261225_v2113_피오드_매우어려움_실기\프레임_옵션_결과\n_011157_140.png'; Deep = $false; Old = '150'; Now = '15'; Result = '15'; Scales = '4 5'; Note = '던전 결과 15/150' }
)
$lookRows = @(
  [pscustomobject]@{ Rel = "$huntFrames\n_012633_621.png"; Expect = 'short'; Note = '거인의 무덤 5개 · 임무 선택됨' }
  [pscustomobject]@{ Rel = "$paleFrames\n_013006_089.png"; Expect = 'short'; Note = '창백한 산 5개 · 임무 선택됨' }
  [pscustomobject]@{ Rel = "$paleFrames\n_012930_691.png"; Expect = 'short'; Note = '창백한 산 5개 · 임무 꺼 둠 ([입장하기]는 밝음)' }
  [pscustomobject]@{ Rel = "$paleFrames\n_013016_209.png"; Expect = 'short'; Note = '창백한 산 5개 · 임무 꺼 둠' }
  [pscustomobject]@{ Rel = "$readFrames\n_011854_514.png"; Expect = 'doubleShort'; Note = '15개 (수가 함께 보인 그림)' }
  [pscustomobject]@{ Rel = "$readFrames\n_011855_523.png"; Expect = 'doubleShort'; Note = '15개 (수가 함께 보인 그림)' }
  [pscustomobject]@{ Rel = "$readFrames\n_012041_793.png"; Expect = 'doubleShort'; Note = '15개' }
  [pscustomobject]@{ Rel = '사냥터\20261223_시즌3_거인의무덤_첫화면_일반_소탕선택_은동전부족_1272.png'; Expect = 'doubleShort'; Note = '10 ~ 19개 (파일 이름의 은동전부족은 더블 루팅 몫)' }
  [pscustomobject]@{ Rel = '사냥터\20261223_시즌3_거인의무덤_첫화면_일반_소탕선택_추천글자뜸_1272.png'; Expect = 'doubleShort'; Note = '10 ~ 19개 · 추천 글자가 떠 있음' }
  [pscustomobject]@{ Rel = '사냥터\20261223_시즌3_거인의무덤_첫화면_일반_소탕안함_1272.png'; Expect = 'doubleShort'; Note = '10 ~ 19개 · 임무 꺼 둠' }
  [pscustomobject]@{ Rel = '사냥터\20261223_시즌3_거인의무덤_첫화면_어려움_소탕선택_추천글자뜸_1272.png'; Expect = 'doubleShort'; Note = '10 ~ 19개 · 어려움 · 추천 글자가 떠 있음' }
  [pscustomobject]@{ Rel = '사냥터\20261223_시즌3_거인의무덤_첫화면_어려움_소탕안함_1272.png'; Expect = 'doubleShort'; Note = '10 ~ 19개 · 어려움 · 임무 꺼 둠' }
  [pscustomobject]@{ Rel = '사냥터\20261223_시즌3_거인의무덤_첫화면_일반_은동전부족안내창_1272.png'; Expect = 'doubleShort'; Note = '10 ~ 19개 · 흐린 더블 루팅을 눌러 안내 창이 뜬 화면' }
)
# 사냥터 폴더 바로 아래의 '*첫화면*.png' 가운데 위 목록에 없는 것은 모두 넉넉한 화면으로 봅니다. 새 첫 화면 그림이 모자란 화면이면 위 목록에 적거나 하위 폴더에 두고,
# 넉넉한 화면이면 이 수를 올려 주세요
$PLENTY_COUNT = 25
$imageRoot = Join-Path $projectRoot '던전이미지'
if (-not (Test-Path -LiteralPath $imageRoot)) { "SKIP 그림 재생: 던전이미지 폴더가 없어 건너뜁니다 (로컬 전용 - 개발 PC 외): $imageRoot"; exit $fails }
$shortNames = @($lookRows | ForEach-Object { Split-Path -Leaf $_.Rel })
$plentyFiles = @(Get-ChildItem -LiteralPath (Join-Path $imageRoot '사냥터') -Filter '*첫화면*.png' -File | Where-Object { $shortNames -notcontains $_.Name } | Sort-Object Name)
Assert-Case '준비: 넉넉한 첫 화면 그림 수' $plentyFiles.Count $PLENTY_COUNT
foreach ($listedRow in $balanceRows + $lookRows) {
  if (-not (Test-Path -LiteralPath (Join-Path $imageRoot $listedRow.Rel))) {
    "FAIL 목록 그림 없음 ($($listedRow.Note)): 던전이미지\$($listedRow.Rel) - 폴더를 옮겼다면 이 시험의 경로도 함께 고칠 것"
    $fails++
  }
}
if ($fails -gt 0) { exit $fails }

# ── 준비: 한국어 엔진 · 워커의 칸과 판독 함수 ──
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
foreach ($constantName in @('$referenceWidth', '$referenceHeight')) {
  $assignment = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq $constantName) })
  if ($assignment.Count -ne 1) { "FAIL 워커 최상위의 $constantName 대입문이 1곳이 아닙니다 ($($assignment.Count)곳)"; exit 1 }
  Invoke-Expression $assignment[0].Extent.Text
}
# 재화 줄 칸은 두 곳 - 은동전용(최상위)과 심층 덮어쓰기(if ($deepMode) 안). 이 차례가 바뀌면 심층 값이 지워집니다
$regionAssignments = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$rgDgCoinBalance') }, $true) | Sort-Object { $_.Extent.StartOffset })
Assert-Case '준비: 재화 줄 칸 대입문은 은동전용 다음 심층 덮어쓰기, 두 곳' $regionAssignments.Count 2
if ($fails -gt 0) { exit $fails }
$coinRegion = @(Invoke-Expression $regionAssignments[0].Right.Extent.Text); $tributeRegion = @(Invoke-Expression $regionAssignments[1].Right.Extent.Text)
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
$script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:userYieldTotalMs = [double]0; $script:userTouchTotalMs = [double]0
$script:contentTag = '[시험]'; $dgCurrencyName = '재화'; $script:windowImage = $null; $script:readScales = @(); $script:parkCount = 0
function Test-BlankCapture { param($Bitmap) return $false }
function Register-CaptureSuccess { $script:screenCaptureFailing = $false }
function Move-CursorOutsideGame { param($Game) $script:parkCount++ }
function Start-Sleep { param([double]$Seconds, [int]$Milliseconds) }
function Write-RunLog { param([string]$Message) }
function Copy-ReplayRegion {
  # 화면 취득 자리: 그림의 같은 칸을 1:1 로 옮깁니다
  param($Graphics, [int]$Left, [int]$Top, [int]$Width, [int]$Height)
  $Graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
  $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $Graphics.DrawImage($script:windowImage, (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)),
    (New-Object System.Drawing.Rectangle($Left, $Top, $Width, $Height)), [System.Drawing.GraphicsUnit]::Pixel)
}
function Wait-GameUncoveredForRead { param($Game) return $false }   # 여기서는 안 가려진 게임만 - 가려진 때는 test_cover_read_entry
$captureSource = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-GameRegionCapture'))
$screenCopyLine = '$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)'
$replaySource = $captureSource.Replace($screenCopyLine, 'Copy-ReplayRegion -Graphics $sourceGraphics -Left $cropLeft -Top $cropTop -Width $cropWidth -Height $cropHeight')
Assert-Case '준비: 화면을 뜨는 한 줄을 그림으로 바꿨고, 실제 화면을 읽는 줄이 남지 않음' ('{0}/{1}' -f [regex]::Matches($captureSource, [regex]::Escape($screenCopyLine)).Count, [regex]::Matches($replaySource, 'CopyFromScreen').Count) '1/0'
if ($fails -gt 0) { exit $fails }   # 남은 채로 이어 가면 그림 대신 이 PC 의 실제 화면을 읽습니다
Invoke-Expression $replaySource
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Invoke-OcrOnBitmap', 'Await-WinRt', 'Get-GameRegionOcrText', 'Get-GameRegionOcrWords', 'Get-BitmapBgraBytes',
    'Resolve-DgBalanceText', 'Get-DgCoinBalance', 'Read-DgBalancePair', 'Get-DgResultCoinBalance', 'Get-PixelAreaMean', 'Test-ColorNear', 'Get-HtCostCard', 'Resolve-HtCoinShortage', 'Read-HtCoinShortage')) {
  Invoke-Expression $definition
}
$readWords = ${function:Get-GameRegionOcrWords}
function Get-GameRegionOcrWords { $script:readScales += [int]$args[[array]::IndexOf([object[]]$args, '-Scale') + 1]; & $readWords @args }
function Use-Image {
  param([System.Drawing.Bitmap]$Bitmap)
  if ($script:windowImage) { $script:windowImage.Dispose() }
  $script:windowImage = $Bitmap
  [HoneyNogiInput]::WindowWidth = $Bitmap.Width; [HoneyNogiInput]::WindowHeight = $Bitmap.Height
}
function Read-OldBalance {
  # 고치기 전 식 (2026-12-25 까지의 Get-DgCoinBalance. 칸과 자리는 그때 값이라 숫자로 적음)
  param([bool]$Deep, [int]$PlainMax)
  if ($Deep) {
    foreach ($scale in @(4, 5, 3)) {
      foreach ($word in @(& $readWords -Game $fakeGame -ReferenceX 960 -ReferenceY 45 -RegionWidth 175 -RegionHeight 44 -Scale $scale -Engine $ocrKoreanEngine)) {
        $wordText = ([string]$word.Text) -replace '[,\.]', ''
        if ([int]$word.X -ge 1080 -and [int]$word.X -le 1110 -and $wordText -match '(\d{1,3})$' -and [int]$Matches[1] -le $PlainMax) { return [int]$Matches[1] }
      }
    }
  }
  $oldRegion = $(if ($Deep) { @(1056, 45, 64, 44) } else { @(1040, 52, 225, 34) })
  $text = Get-GameRegionOcrText -Game $fakeGame -ReferenceX $oldRegion[0] -ReferenceY $oldRegion[1] -RegionWidth $oldRegion[2] -RegionHeight $oldRegion[3] -Scale 4 -Engine $ocrKoreanEngine
  $groups = [regex]::Matches(($text -replace '[,\.]', ''), '\d+')
  if ($groups.Count -eq 0) { return $null }
  $last = $groups[$groups.Count - 1].Value
  if ($last.Length -gt 6 -or [int]$last -gt $PlainMax) { return $null }
  return [int]$last
}

# ── §1 · §2. 재화 줄 ──
foreach ($row in $balanceRows) {
  Use-Image (New-Object System.Drawing.Bitmap((Join-Path $imageRoot $row.Rel)))
  $deepMode = $row.Deep; $dgBalanceMax = $(if ($deepMode) { 15 } else { 150 }); $dgFullCost = $(if ($deepMode) { 2 } else { 20 })
  $rgDgCoinBalance = $(if ($deepMode) { $tributeRegion } else { $coinRegion })
  Assert-Case "§1 고치기 전 식: $($row.Note)" (Read-OldBalance -Deep $deepMode -PlainMax $dgBalanceMax) $row.Old
  Assert-Case "§2 옵션 · 선택 화면용: $($row.Note)" (Get-DgCoinBalance -Game $fakeGame) $row.Now
  $script:readScales = @(); $script:parkCount = 0
  Assert-Case "§2 결과 화면용: $($row.Note)" (Get-DgResultCoinBalance -Game $fakeGame) $row.Result
  Assert-Case "§2 결과 화면용: $($row.Note) - 읽은 배율 · 커서 빼기" "$($script:readScales -join ' ') · $($script:parkCount)" "$($row.Scales) · $(@($row.Scales -split ' ').Count)"
}

# ── §3. 첫 화면의 색 ──
foreach ($row in $lookRows) {
  Use-Image (New-Object System.Drawing.Bitmap((Join-Path $imageRoot $row.Rel)))
  Assert-Case "§3 첫 화면: $($row.Note)" (Read-HtCoinShortage -Game $fakeGame) $row.Expect
}
foreach ($file in $plentyFiles) {
  Use-Image (New-Object System.Drawing.Bitmap($file.FullName))
  Assert-Case "§3 넉넉한 첫 화면: $($file.BaseName)" (Read-HtCoinShortage -Game $fakeGame) 'none'
}

# 큰 창의 진짜 모자란 화면은 던전 옵션 화면뿐입니다(1908). 카드 자리와 색은 사냥터와 같지만 [입장하기]가 더 넓어, 단추는 그 화면에서 글자가 없는 칸(기준 1088, 648)을 봅니다
$resolveShortage = ${function:Resolve-HtCoinShortage}
function Resolve-HtCoinShortage {
  param($MissionButton, $DoubleButton, $EnterButton)
  $area = Get-GameRegionCapture -Game $fakeGame -ReferenceX 1088 -ReferenceY 648 -RegionWidth 12 -RegionHeight 24 -Scale 1
  try { $pixels = Get-BitmapBgraBytes -Bitmap $area.Bitmap } finally { $area.Bitmap.Dispose() }
  $script:wideEnter = Get-PixelAreaMean -Pixels $pixels -Left 0 -Top 0 -Width $pixels.Width -Height $pixels.Height
  return (& $resolveShortage -MissionButton $MissionButton -DoubleButton $DoubleButton -EnterButton $script:wideEnter)
}
Use-Image (New-Object System.Drawing.Bitmap((Join-Path $imageRoot '던전\20260811_제목판독오판_1908창_옵션화면.png')))
Assert-Case '§3 1908 던전 옵션 10개: 더블 루팅의 빨간 10 과 회색 단추' (Read-HtCoinShortage -Game $fakeGame) 'doubleShort'
Use-Image (New-Object System.Drawing.Bitmap((Join-Path $imageRoot "$bigFrames\full_181451_358.png")))
[void](Read-HtCoinShortage -Game $fakeGame)
Assert-Case '§3 1908 던전 옵션 6개: 흐린 [입장하기]의 색이 작은 창과 같음 (임무의 빨간 10 은 말풍선이 덮어 카드로는 못 봄)' (& $resolveShortage -MissionButton $script:wideEnter -EnterButton $script:wideEnter) 'short'
${function:Resolve-HtCoinShortage} = $resolveShortage

# ── §4. 흉내 (큰 창) ──
function Edit-ImageArea {
  # 그림의 한 칸(기준 좌표)의 색을 바꿉니다. White = 흰 글자를 그 색으로(밝은 만큼), 그 밖 = From 색(채널마다 40 안쪽)을 To 색으로
  param([System.Drawing.Bitmap]$Bitmap, [double[]]$Area, [int[]]$To, [int[]]$From, [switch]$White)
  $scaleX = $Bitmap.Width / 1272.0; $scaleY = $Bitmap.Height / 717.0
  $box = New-Object System.Drawing.Rectangle([int]($Area[0] * $scaleX), [int]($Area[1] * $scaleY), [int]($Area[2] * $scaleX), [int]($Area[3] * $scaleY))
  $data = $Bitmap.LockBits($box, [System.Drawing.Imaging.ImageLockMode]::ReadWrite, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bytes = New-Object byte[] ($data.Stride * $box.Height)
  [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $bytes, 0, $bytes.Length)
  $changed = 0
  for ($y = 0; $y -lt $box.Height; $y++) {
    for ($x = 0; $x -lt $box.Width; $x++) {
      $at = $y * $data.Stride + $x * 4
      if ($White) {
        $light = ([Math]::Min([Math]::Min($bytes[$at], $bytes[$at + 1]), $bytes[$at + 2]) - 60) / 195.0
        if ($light -le 0) { continue }
        for ($channel = 0; $channel -lt 3; $channel++) { $bytes[$at + $channel] = [byte]($bytes[$at + $channel] * (1 - $light) + $To[2 - $channel] * $light) }
      } else {
        if ([Math]::Abs($bytes[$at] - $From[2]) -gt 40 -or [Math]::Abs($bytes[$at + 1] - $From[1]) -gt 40 -or [Math]::Abs($bytes[$at + 2] - $From[0]) -gt 40) { continue }
        for ($channel = 0; $channel -lt 3; $channel++) { $bytes[$at + $channel] = [byte]$To[2 - $channel] }
      }
      $changed++
    }
  }
  [System.Runtime.InteropServices.Marshal]::Copy($bytes, 0, $data.Scan0, $bytes.Length); $Bitmap.UnlockBits($data)
  return $changed
}
function Convert-WindowShape {
  # 배율 100% 창의 그림(테두리 좌우 · 아래 8, 위 31)을 다른 크기 · 테두리의 창으로 옮겨 그립니다. 게임은 안쪽 화면의 높이에 맞춰 커지고 가로는 가운데에 놓입니다
  # (저장 그림의 단추 자리로 확인 - 1908 · 배율 150% 던전 옵션의 [입장하기]는 이 셈으로 1005 ~ 1636, 그림에서 1006 ~ 1636)
  param([System.Drawing.Bitmap]$Source, [int]$Width, [int]$Height, [int]$Side, [int]$Top)
  $sourceInner = New-Object System.Drawing.Rectangle(8, 31, ($Source.Width - 16), ($Source.Height - 39))
  $innerWidth = $Width - 2 * $Side; $innerHeight = $Height - $Top - $Side
  $drawWidth = [int]($sourceInner.Width * $innerHeight / $sourceInner.Height)
  $shaped = New-Object System.Drawing.Bitmap($Width, $Height)
  $graphics = [System.Drawing.Graphics]::FromImage($shaped)
  $graphics.Clear([System.Drawing.Color]::FromArgb(240, 240, 240))
  $graphics.SetClip((New-Object System.Drawing.Rectangle($Side, $Top, $innerWidth, $innerHeight)))
  $graphics.Clear([System.Drawing.Color]::FromArgb(20, 24, 34))
  $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $graphics.DrawImage($Source, (New-Object System.Drawing.Rectangle(($Side + [int](($innerWidth - $drawWidth) / 2)), $Top, $drawWidth, $innerHeight)), $sourceInner, [System.Drawing.GraphicsUnit]::Pixel)
  $graphics.Dispose()
  return $shaped
}
$redCost = @(234, 42, 46); $brightButton = @(129, 99, 255); $dimEnter = @(78, 64, 164); $greyButton = @(53, 59, 64)
# 창 모양마다 [입장하기]의 자리가 달라, 단추 오른쪽 빈 칸은 배율 150% 테두리나 낮은 창에서 단추 밖이 됩니다. 셋째는 2026-12-07 이 PC 에 남은 크기입니다
$windowShapes = @(
  [pscustomobject]@{ From = '1788x1008'; Name = '1788x1008 배율 150%'; Width = 1788; Height = 1008; Side = 11; Top = 45 }
  [pscustomobject]@{ From = '1908x1076'; Name = '1908x1076 배율 150%'; Width = 1908; Height = 1076; Side = 11; Top = 45 }
  [pscustomobject]@{ From = '1908x1076'; Name = '1908x1015'; Width = 1908; Height = 1015; Side = 8; Top = 31 }
  [pscustomobject]@{ From = '1908x1076'; Name = '1914x1079 배율 150%'; Width = 1914; Height = 1079; Side = 11; Top = 45 }
)
foreach ($size in @('1788x1008', '1908x1076')) {
  foreach ($kind in @('넉넉함', '10개 미만', '10 ~ 19개')) {
    $image = New-Object System.Drawing.Bitmap((Join-Path $imageRoot "사냥터\20261224_시즌3_거인의무덤_첫화면_일반_${size}_1.png")); $want = 'none'
    if ($kind -eq '10개 미만') {
      $painted = @((Edit-ImageArea -Bitmap $image -Area @(457, 248, 26, 21) -To $redCost -White), (Edit-ImageArea -Bitmap $image -Area @(850, 620, 310, 70) -From $brightButton -To $dimEnter)); $want = 'short'
    } elseif ($kind -eq '10 ~ 19개') {
      $painted = @((Edit-ImageArea -Bitmap $image -Area @(447, 433, 26, 21) -To $redCost -White), (Edit-ImageArea -Bitmap $image -Area @(345, 465, 175, 110) -From $brightButton -To $greyButton)); $want = 'doubleShort'
    }
    if ($want -ne 'none') { Assert-Case "§4 흉내 $size ${kind}: 숫자와 단추를 실제로 칠함" ($painted[0] -ge 100 -and $painted[1] -ge 2000) $true }
    foreach ($shape in @($windowShapes | Where-Object { $_.From -eq $size })) {
      Use-Image (Convert-WindowShape -Source $image -Width $shape.Width -Height $shape.Height -Side $shape.Side -Top $shape.Top)
      Assert-Case "§4 흉내 $($shape.Name) $kind" (Read-HtCoinShortage -Game $fakeGame) $want
    }
    Use-Image $image
    Assert-Case "§4 흉내 $size $kind" (Read-HtCoinShortage -Game $fakeGame) $want
  }
}
$script:windowImage.Dispose()

exit $fails
