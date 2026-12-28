# 어비스 던전을 이름으로 찾아 고르기 - 실제 그림 재생 (시즌3 - 2026-12-23 신설)
#
# 그림: 던전이미지\어비스\20261223_시즌3_*.png (12-23 밤 개발 PC 1272 창 - 고르는 화면 4장 · 상세 화면 16장)과 옛 그림 다섯 장(1908 · 1914 창, 옛 세 칸 목록).
# 워커의 진짜 함수로 읽습니다 - 화면을 뜨는 두 줄만 그림에서 오려 오게 바꿉니다.
#   ① 고치기 전 재현 : 옛 고정 자리(956,157 · 272 · 387)에 이제 다른 던전 카드가 있음 / '매우 어려움2' 를 글자로 찾으면 '매우 어려움' 자리를 줌 / 두 탭이 모두 켜져 보임
#   ② 고친 뒤 통과 : 여섯 이름과 높이 · 제목으로 던전 가리기 · 난이도 자리 네 가지 · 고른 난이도 · 고른 탭
#   ③ 큰 창 · 옛 그림에서도 같은 함수가 맞음
#   ④ 옆 사람의 길드 이름 · 별명과 로딩 글을 던전 이름으로 읽지 않음 (2026-12-24 실기에서 필드를 고르는 화면으로 보고 멈춘 일)
# 가짜 화면으로 보는 회전 · 멈춤은 tests\test_abyss_dungeon_pick.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -ceq "$Expected") { "OK   $Name" }
  else { "FAIL $Name : 실제 [$Actual] 기대 [$Expected]"; $script:fails++ }
}
$pictureDir = Join-Path $root '던전이미지\어비스'
$seasonPictures = @()
if (Test-Path -LiteralPath $pictureDir) { $seasonPictures = @(Get-ChildItem -LiteralPath $pictureDir -Filter '20261223_시즌3_*.png' | Sort-Object Name) }
if ($seasonPictures.Count -eq 0) { "SKIP 시즌3 그림이 없어 건너뜁니다: $pictureDir\20261223_시즌3_*.png"; exit 0 }
$OLD_PICTURES = [ordered]@{
  '1908 정박지 네 난이도'            = '20261219_이동하기실기\판2_1908_error_20261219_h21m36s50.png'
  '1908 150% 정박지 네 난이도'       = '20261218_토글앵커실기\150pct_error_20261218_h16m24s41.png'
  '1908 정박지 두 탭이 켜져 보이던 것' = '20261218_토글앵커실기\1908_error_20261218_h15m35s09.png'
  '1914 옛 세 칸 목록'               = '20261116_⑤d_S분리_실기\worker_logs\error_20261116_h09m01s34.png'
  '1272 옛 세 칸 목록(월요일 팝업)'   = '20261116_⑤d_S분리_실기\주간전리품팝업_밤샘무한반복_error_20261116_h06m02s53.png'
}

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Runtime.WindowsRuntime
[Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType = WindowsRuntime] | Out-Null
[Windows.Graphics.Imaging.BitmapPixelFormat, Windows.Graphics.Imaging, ContentType = WindowsRuntime] | Out-Null
[Windows.Globalization.Language, Windows.Globalization, ContentType = WindowsRuntime] | Out-Null
[Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime] | Out-Null
$asTaskMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 } | Select-Object -First 1
$ocrKoreanEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('ko')))
if (-not $ocrKoreanEngine) { 'SKIP 한국어 OCR 엔진이 없어 건너뜁니다 (ko 언어 팩 없음)'; exit 0 }
Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static int WindowWidth, WindowHeight;
  public static bool GetWindowRect(IntPtr hWnd, out RECT rect) { rect = new RECT(); rect.Right = WindowWidth; rect.Bottom = WindowHeight; return true; }
  public static bool IsIconic(IntPtr hWnd) { return false; }
}
'@

# ── 워커 원문: 부르는 함수와 그 함수가 쓰는 자리만 ──
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root 'mabinogi_run_once.ps1'), [ref]$null, [ref]$null)
$workerFunctions = @{}
foreach ($functionNode in $workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $false)) {
  if (-not $workerFunctions.ContainsKey($functionNode.Name)) { $workerFunctions[$functionNode.Name] = [string]$functionNode.Extent.Text }
}
$screenCopies = [ordered]@{
  'Get-GameRegionCapture' = @('$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)', 'Copy-ReplayRegion -Graphics $sourceGraphics -Left $cropLeft -Top $cropTop -Width $cropWidth -Height $cropHeight')
  'Get-GamePixel'         = @('$graphics.CopyFromScreen($point.X, $point.Y, 0, 0, $bitmap.Size)', 'Copy-ReplayRegion -Graphics $graphics -Left $point.X -Top $point.Y -Width 1 -Height 1')
}
foreach ($copyOwner in $screenCopies.Keys) {
  $copyLine = $screenCopies[$copyOwner]
  if (-not $workerFunctions[$copyOwner].Contains($copyLine[0])) { "FAIL 준비: $copyOwner 에서 화면을 뜨는 줄을 찾지 못했습니다"; exit 1 }
  $workerFunctions[$copyOwner] = $workerFunctions[$copyOwner].Replace($copyLine[0], $copyLine[1])
}
foreach ($functionName in $workerFunctions.Keys) { Invoke-Expression $workerFunctions[$functionName] }
$config = [IO.File]::ReadAllText((Join-Path $root 'config.json')) | ConvertFrom-Json
$script:configValidationWarnings = @(); $script:configCoordinateWidth = 1272; $script:configCoordinateHeight = 717
function Add-ConfigValidationWarning { param([string]$Message) }
foreach ($assignNode in $workerAst.EndBlock.Statements) {
  # 최상위 대입 가운데 자리 · 영역 · 던전 표만 (설정 파일의 좌표를 워커와 같은 길로 읽음)
  if (($assignNode -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($assignNode.Left.Extent.Text -cmatch '^\$(script:)?(rg[A-Z]|pt[A-Z]|reference|abyssDungeonTable$|abyssList|abyssLocation|allDungeonKeywords$)')) {
    Invoke-Expression ([string]$assignNode.Extent.Text)
  }
}
# 화면 상태 · 입력은 대역 (입력이 불리면 바로 실패)
function Test-BlankCapture { param($Bitmap) return $false }
function Test-DesktopRenderingAlive { return $true }
function Invoke-AutoRefocus { param($Game) return $false }
function Register-CaptureSuccess { }
function Register-CaptureFailure { param([string]$GameWindowIssue) throw "그림 읽기에서 캡처 실패 ($GameWindowIssue)" }
function Move-CursorOutsideGame { param($Game) }
function Click-ScreenPoint { throw '입력 금지' }
function Click-GamePoint { throw '입력 금지' }
function Focus-Game { param($Game) throw '입력 금지' }
function Test-UserRecentlyActive { return $false }
function Write-RunLog { param([string]$Message) }
function Start-Sleep { param([int]$Milliseconds, [double]$Seconds) }
function Wait-GameUncoveredForRead { param($Game) return $false }   # 여기서는 안 가려진 게임만 - 가려진 때는 test_cover_read_entry
function Copy-ReplayRegion {
  param($Graphics, [int]$Left, [int]$Top, [int]$Width, [int]$Height)
  $Graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
  $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $Graphics.DrawImage($script:replayWindow, (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)), (New-Object System.Drawing.Rectangle($Left, $Top, $Width, $Height)), [System.Drawing.GraphicsUnit]::Pixel)
}
$game = [System.Diagnostics.Process]::GetCurrentProcess()
$script:userYieldTotalMs = [double]0; $script:userTouchTotalMs = [double]0; $script:captureFailTotalMs = [double]0; $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:screenCaptureFailing = $false; $script:captureFailingSince = $null
function Use-Picture {
  param([string]$Path)
  if ($script:replayWindow) { $script:replayWindow.Dispose() }
  $script:replayWindow = [System.Drawing.Bitmap]::FromFile($Path)
  [HoneyNogiInput]::WindowWidth = $script:replayWindow.Width; [HoneyNogiInput]::WindowHeight = $script:replayWindow.Height
}

function Read-ListCards {
  return @(Resolve-AbyssDungeonCards -Words @(Get-GameRegionOcrWords -Game $game -ReferenceX $rgAbyssDungeonList[0] -ReferenceY $rgAbyssDungeonList[1] `
        -RegionWidth $rgAbyssDungeonList[2] -RegionHeight $rgAbyssDungeonList[3] -Scale 3 -Engine $ocrKoreanEngine))
}
function Test-NearCards {
  # 읽힌 던전과 차례가 같고 높이가 3픽셀 안이면 'True', 아니면 읽힌 그대로
  param($Cards, [string]$Expected)
  $expectedCards = @($Expected -split ' / ')
  $cardList = @($Cards)
  $same = $cardList.Count -eq $expectedCards.Count
  for ($cardAt = 0; $same -and $cardAt -lt $cardList.Count; $cardAt++) {
    $expectedName, $expectedY = $expectedCards[$cardAt] -split '@'
    if ($cardList[$cardAt].Name -cne $expectedName -or [Math]::Abs($cardList[$cardAt].Y - [int]$expectedY) -gt 3) { $same = $false }
  }
  if ($same) { return 'True' }
  return (@($cardList | ForEach-Object { "$($_.Name)@$($_.Y)" }) -join ' / ')
}

# ── 고르는 화면 ──
$TOP_LIST = '해저에 버려진 신전@178 / 환영의 닻@292 / 진홍의 요람@406 / 허상의 정박지@568 / 광기의 동굴@682'
$BOTTOM_LIST = '진홍의 요람@214 / 허상의 정박지@375 / 광기의 동굴@489 / 흩어진 물길@604'
$listPictures = @($seasonPictures | Where-Object { $_.Name.Contains('어비스선택') })
Check-Equal '그림: 고르는 화면 4장 · 상세 화면 16장' ("$($listPictures.Count)/$($seasonPictures.Count - $listPictures.Count)") '4/16'
$oldPicks = @{ '허상의 정박지' = 157; '광기의 동굴' = 272; '흩어진 물길' = 387 }   # 고치기 전 고정 자리 (재현용 - 그때 값이라 여기 적음)
foreach ($listPicture in $listPictures) {
  Use-Picture $listPicture.FullName
  $isBottom = $listPicture.Name.Contains('맨아래')
  $listCards = @(Read-ListCards)
  $shortName = $listPicture.BaseName -replace '^20261223_시즌3_', ''
  Check-Equal "$shortName : 고르는 화면으로 앎" (Test-AbyssSelectionScreen -Game $game) 'True'
  Check-Equal "$shortName : 던전 이름과 높이" (Test-NearCards $listCards $(if ($isBottom) { $BOTTOM_LIST } else { $TOP_LIST })) 'True'
  Check-Equal "$shortName : 상세 화면 제목으로 잘못 읽지 않음" (Resolve-AbyssDungeonName -Text (Get-DetailTitleText -Game $game)) ''
  if (-not $isBottom) {
    # 고치기 전 재현: 옛 고정 자리에서 가장 가까운 카드가 그 던전이 아님
    $oldHits = @(foreach ($oldTarget in @('허상의 정박지', '광기의 동굴', '흩어진 물길')) { $nearest = @($listCards | Sort-Object { [Math]::Abs($_.Y - $oldPicks[$oldTarget]) })[0]; "$oldTarget → $($nearest.Name)" })
    Check-Equal "$shortName : (고치기 전) 옛 자리를 누르면 다른 던전" ($oldHits -join ' / ') '허상의 정박지 → 해저에 버려진 신전 / 광기의 동굴 → 환영의 닻 / 흩어진 물길 → 진홍의 요람'
  }
}

# ── 상세 화면 ──
function Test-OldTabRule {
  # 고치기 전 탭 판정 (색을 가리지 않음 - 재현용)
  param([int[]]$Point)
  $oldHits = 0
  foreach ($dx in @(-35, -15, 15, 35)) { foreach ($dy in @(-6, 6)) {
      $pixel = Get-GamePixel -Game $game -ReferenceX ($Point[0] + $dx) -ReferenceY ($Point[1] + $dy)
      $most = [Math]::Max([int]$pixel.R, [Math]::Max([int]$pixel.G, [int]$pixel.B)); $least = [Math]::Min([int]$pixel.R, [Math]::Min([int]$pixel.G, [int]$pixel.B))
      if ($most -gt 150 -and ($most - $least) -gt 60) { $oldHits++ } } }
  return ($oldHits -ge 2)
}
function Read-Pills {
  # 네 난이도를 워커의 찾기 함수로 하나씩 → '이름@x' 와 고른 표시(*)
  $pillParts = @(foreach ($pillName in @('입문', '어려움', '매우 어려움', '매우 어려움2')) {
      $pillFound = Find-AbyssDifficultyPoint -Game $game -Difficulty $pillName
      if ($pillFound.Point) { "$pillName$(if (Test-DifficultySelectedAt -Game $game -ScreenPoint $pillFound.Point) { '*' })" } })
  return ($pillParts -join ' ')
}
function Read-Tabs { "$(if (Test-TabSelectedAt -Game $game -Point $ptSoloTab -Label '혼자하기') { '혼자' })$(if (Test-TabSelectedAt -Game $game -Point $ptPartyTab -Label '함께하기') { '함께' })" }
$NAME_BY_FILE = @{ '해저에버려진신전' = '해저에 버려진 신전'; '환영의닻' = '환영의 닻'; '진홍의요람' = '진홍의 요람'; '허상의정박지' = '허상의 정박지' }
$DIFFICULTY_BY_FILE = @{ '입문' = '입문'; '어려움' = '어려움'; '매우어려움' = '매우 어려움'; '매우어려움2' = '매우 어려움2' }
$bothTabs = @()
foreach ($detailPicture in @($seasonPictures | Where-Object { -not $_.Name.Contains('어비스선택') })) {
  $shortName = $detailPicture.BaseName -replace '^20261223_시즌3_', '' -replace '_1272$', ''
  $fileParts = $shortName -split '_'
  $dungeonName = [string]$NAME_BY_FILE[$fileParts[0]]; $tabName = $fileParts[1].Substring(0, 2); $pickedDifficulty = [string]$DIFFICULTY_BY_FILE[$fileParts[2]]
  Use-Picture $detailPicture.FullName
  Check-Equal "$shortName : 제목으로 앎" (Resolve-AbyssDungeonName -Text (Get-DetailTitleText -Game $game)) $dungeonName
  # 정박지를 골랐을 때: 정박지면 '' (들어가도 됨), 아니면 그 던전 이름 (들어가지 않음)
  $selectedDungeon = '허상의 정박지'; $dungeonMatch = '정박'
  Check-Equal "$shortName : 정박지를 골랐을 때 다른 던전인지" (Get-AbyssOtherDetailName -Game $game) $(if ($dungeonName -eq '허상의 정박지') { '' } else { $dungeonName })
  $expectedPills = @(foreach ($pillName in $(if ($dungeonName -eq '허상의 정박지') { @('입문', '어려움', '매우 어려움', '매우 어려움2') } else { @('입문', '어려움') })) { "$pillName$(if ($pillName -eq $pickedDifficulty) { '*' })" }) -join ' '
  Check-Equal "$shortName : 있는 난이도만 찾고 고른 것(*)을 앎" (Read-Pills) $expectedPills
  Check-Equal "$shortName : 고른 탭 하나만" (Read-Tabs) $tabName
  if ((Test-OldTabRule $ptSoloTab) -and (Test-OldTabRule $ptPartyTab)) { $bothTabs += $shortName }
  if ($dungeonName -eq '허상의 정박지') {
    # 고치기 전 재현: '매우 어려움2' 를 글자로 찾으면(전체 일치 → 앞 두 글자) '매우 어려움' 알약 안의 점을 줌
    $oldPoint = Find-GameTextPoint -Game $game -ReferenceX $rgDifficultyTabs[0] -ReferenceY $rgDifficultyTabs[1] -RegionWidth $rgDifficultyTabs[2] -RegionHeight $rgDifficultyTabs[3] -SearchText '매우' -ExactText '매우어려움2'
    $newPoint = (Find-AbyssDifficultyPoint -Game $game -Difficulty '매우 어려움2').Point
    Check-Equal "$shortName : (고치기 전) '매우 어려움2' 를 찾는데 '매우 어려움' 자리 · 지금은 제자리" ("$([bool]($oldPoint -and $oldPoint.X -lt 280))/$([bool]($newPoint -and $newPoint.X -gt 300 -and $newPoint.X -lt 420))") 'True/True'
  }
}
Check-Equal '(고치기 전) 안 고른 탭까지 켜져 보이던 시즌3 그림' ($bothTabs -join ' / ') '진홍의요람_함께하기_어려움_우연한만남끔 / 진홍의요람_함께하기_입문_우연한만남끔 / 해저에버려진신전_혼자하기_입문'

# ── 큰 창 · 옛 그림 ──
foreach ($oldKey in $OLD_PICTURES.Keys) {
  $oldPath = Join-Path $pictureDir $OLD_PICTURES[$oldKey]
  if (-not (Test-Path -LiteralPath $oldPath)) { "SKIP $oldKey : 그림 없음 $oldPath"; continue }
  Use-Picture $oldPath
  if ($oldKey.Contains('목록')) {
    $oldCards = @(Read-ListCards)
    Check-Equal "$oldKey : 고르는 화면 · 세 던전을 위에서 아래 차례로" ("$(Test-AbyssSelectionScreen -Game $game) $(@($oldCards | ForEach-Object { $_.Name }) -join ' / ')") 'True 허상의 정박지 / 광기의 동굴 / 흩어진 물길'
  } else {
    Check-Equal "$oldKey : 제목 · 난이도 넷 · 고른 탭 하나" ("$(Resolve-AbyssDungeonName -Text (Get-DetailTitleText -Game $game)) | $((Read-Pills) -replace '\*', '') | $(Read-Tabs)") '허상의 정박지 | 입문 어려움 매우 어려움 매우 어려움2 | 함께'
  }
}

# ── ④ 옆 사람 이름 · 로딩 글 ──
# 고치기 전 판정(재현용)은 지금 함수에서 그 조건만 되돌려 만듭니다 : 고르는 화면은 이름 하나로 참, 던전 안은 조각만으로 참
$selectionBefore = $workerFunctions['Test-AbyssSelectionScreen'].Replace('function Test-AbyssSelectionScreen', 'function Test-AbyssSelectionScreenBefore').Replace('$cardNames.Count -lt 2', '$cardNames.Count -lt 1')
$insideBefore = $workerFunctions['Test-InDungeonQuest'].Replace('function Test-InDungeonQuest', 'function Test-InDungeonQuestBefore').Replace("'신전' { '진신전|신전클' } '요람' { '의요람|요람클' } ", '')
Check-Equal '④ 준비 : 고치기 전 판정 둘을 만들었음' "$($selectionBefore.Contains('$cardNames.Count -lt 1')) $($insideBefore.Contains('default { $titleKeyword }')) $($insideBefore.Contains('진신전'))" 'True True False'
Invoke-Expression $selectionBefore
Invoke-Expression $insideBefore
$TAG_ROWS = @(
  @{ Name = "필드 - 옆 사람 길드 '<신전>'"; Dir = '20261224_v2113_실기\프레임_필드_신전길드'; Count = 42; Expect = '고르는 화면 17 → 0 · 던전 안 0 → 0' },
  @{ Name = "필드 - 옆 사람의 별명이 '요람이…' 로 읽힘"; Dir = '20261001_⑥e_실기\frames_2인_실기5_19_8'; Count = 8; Expect = '고르는 화면 0 → 0 · 던전 안 8 → 0'
    Files = 'cap_223225_322 cap_223245_510 cap_223312_073 cap_223326_948 cap_223333_322 cap_223345_010 cap_223351_384 cap_223404_135' },
  @{ Name = "필드 - 옆 사람 칭호 '환영의 대적자' (1908)"; Dir = '20261001_⑥e_실기\frames'; Count = 2; Expect = '고르는 화면 2 → 0 · 던전 안 0 → 0'; Files = 'cap_105058_988 cap_105100_113' },
  @{ Name = "던전 안 - 파티원 길드 '<광기의>' (1908)"; Dir = '20261001_⑥e_실기\frames2'; Count = 3; Expect = '고르는 화면 3 → 0 · 던전 안 3 → 3'; Files = 'cap_134746_711 cap_134759_023 cap_134830_521' },
  @{ Name = '새 던전 넷을 도는 동안 - 고르는 화면 20장 · 던전 안 93장은 그대로, 로딩 글 2장만 빠짐'; Dir = '20261224_v2113_실기\프레임_새던전'; Count = 182; Expect = '고르는 화면 22 → 20 · 던전 안 93 → 93'; Dropped = 'n_224614_855 n_225504_378' })
foreach ($tagRow in $TAG_ROWS) {
  $tagDir = Join-Path $pictureDir $tagRow.Dir
  if (-not (Test-Path -LiteralPath $tagDir)) { "SKIP ④ $($tagRow.Name) : 그림 폴더 없음 $tagDir"; continue }
  $tagFiles = @(Get-ChildItem -LiteralPath $tagDir -Filter '*.png' | Where-Object { (-not $tagRow.Files) -or (($tagRow.Files -split ' ') -contains ($_.BaseName -replace '_\d+x\d+$', '')) })
  Check-Equal "④ $($tagRow.Name) : 그림 수" $tagFiles.Count $tagRow.Count
  $pickBefore = 0; $pickNow = 0; $insideBefore = 0; $insideNow = 0; $newlyTrue = 0; $fieldSamples = 0; $dropped = @()
  foreach ($tagFile in $tagFiles) {
    Use-Picture $tagFile.FullName
    $pickOld = Test-AbyssSelectionScreenBefore -Game $game; $pickHere = Test-AbyssSelectionScreen -Game $game
    $insideOld = Test-InDungeonQuestBefore -Game $game; $insideHere = Test-InDungeonQuest -Game $game
    $pickBefore += [int]$pickOld; $pickNow += [int]$pickHere; $insideBefore += [int]$insideOld; $insideNow += [int]$insideHere
    if ($pickOld -and -not $pickHere) { $dropped += $tagFile.BaseName }
    if (($pickHere -and -not $pickOld) -or ($insideHere -and -not $insideOld)) { $newlyTrue++ }   # 그림마다 견줌 - 수만 보면 서로 다른 그림의 오판이 상쇄될 수 있음
    if ((Resolve-AbyssLocationSample -Valid $true -HudVisible $true -InDungeonQuest $insideHere -TrackerText $script:lastQuestTrackerText).State -eq 'field-candidate') { $fieldSamples++ }
  }
  Check-Equal "④ $($tagRow.Name) (고치기 전 → 지금)" "고르는 화면 $pickBefore → $pickNow · 던전 안 $insideBefore → $insideNow · 새로 참 $newlyTrue" "$($tagRow.Expect) · 새로 참 0"
  if ($tagRow.Dropped) { Check-Equal "④ $($tagRow.Name) : 고르는 화면에서 빠진 그림의 이름" (@($dropped | Sort-Object) -join ' ') $tagRow.Dropped }
  if ($tagRow.Name.Contains('별명')) { Check-Equal "④ $($tagRow.Name) : 이제 필드 표본으로 셈" $fieldSamples $tagRow.Count }
}
if ($script:replayWindow) { $script:replayWindow.Dispose(); $script:replayWindow = $null }
exit $fails
