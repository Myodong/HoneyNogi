# 생활(채집) 판정 상수의 오프라인 OCR 재현 검증 - 흐름캡처 9장 전수 (2026-08-05 실측)
# 캡처가 기준 좌표계(1272x717)와 1:1 이라 워커의 크롭→확대→OCR 을 그대로 재현합니다.
# 검증: ① 내정보 신호 '생활력'은 1번 캡처에서만 (오탐 0건) ② 스킬 시그니처/대상 행 탐색
#       ③ 상세 팝업 '채집물' ④ 퀘스트 present 5장 / 소멸 1장 ⑤ 카운트 추출(보조)
#       ⑥ 시즌3 새 대상 (2026-12-24 사진 - 줄 찾기와 작은 창 제목)
#       ⑦ 도중에 끊긴 채집 (2026-12-25 실기 그림 네 판을 채집 사이클 함수에 그대로 흘림)
# 캡처 폴더가 없는 PC(부분 클론 등)에서는 건너뜁니다 (스킵 = 실패 아님).
$ErrorActionPreference = 'Stop'
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
$captureDir = Join-Path $projectRoot '던전이미지\생활\흐름캡처'
if (-not (Test-Path -LiteralPath $captureDir)) {
  "SKIP 흐름캡처 폴더가 없어 오프라인 OCR 재현을 건너뜁니다: $captureDir"
  exit 0
}

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Runtime.WindowsRuntime
[Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
[Windows.Graphics.Imaging.BitmapPixelFormat, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
[Windows.Globalization.Language, Windows.Globalization, ContentType=WindowsRuntime] | Out-Null
[Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null
[Windows.Media.Ocr.OcrResult, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null
$asTaskMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() |
  Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 } |
  Select-Object -First 1
$ocrKoreanEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('ko')))
if (-not $ocrKoreanEngine) {
  'SKIP 한국어 OCR 엔진을 만들 수 없어 건너뜁니다 (ko 언어 팩 없음)'
  exit 0
}

# ── 워커에서 함수/데이터 추출 (배포될 코드 그대로 검증) ──
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath `
    -Names @('Invoke-OcrOnBitmap', 'Await-WinRt', 'Get-LifeNormalizedName', 'Test-LifeNameMatches', 'Test-LifeBodyNameAmbiguous', 'Get-LifeDetailLabelIndex', 'Test-LifeDetailHasLabel', 'Get-LifeDetailVerdict', 'Get-LifeDetailTitleFromWords', 'Test-LifeTitleNameMatches', 'Get-LifeTitleVerdict', 'Test-LifeWindowClosePixels', 'Get-LifeTargetRows', 'Get-LifeTargetRowByOrder', 'Find-LifeTargetScan')) {
  Invoke-Expression $definition
}
function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }
$config = $null
$sourceAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
foreach ($varName in @('lifeSkillMenuTable', 'lifeTargetVariants', 'lifeTitleVariants', 'lifeNameRepairPairs', 'lifeDetailLabelFragments', 'lifeDetailLabelMaxIndex', 'lifeDetailDescSignatures', 'rgLifeStats', 'rgLifeTargetList', 'rgLifeDetail', 'rgLifeFindLink', 'rgLifeQuestTracker', 'lifeListFirstRowY', 'lifeListRowGap')) {
  $assign = $sourceAst.Find({
      param($node)
      ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and
      ($node.Left.Extent.Text -eq ('$' + $varName))
    }, $true)
  if (-not $assign) { "FAIL 본체에서 `$$varName 정의를 찾지 못했습니다"; exit 1 }
  Invoke-Expression $assign.Extent.Text
}

# ── 캡처(기준 좌표계 1:1) 크롭 → 확대 → OCR (워커 Get-GameRegionCapture 의 오프라인 등가) ──
function Get-BitmapRegionOcr {
  param([System.Drawing.Bitmap]$Source, [int[]]$Region, [int]$Scale)
  $crop = New-Object System.Drawing.Bitmap($Region[2], $Region[3])
  $scaled = $null
  try {
    $g = [System.Drawing.Graphics]::FromImage($crop)
    try {
      $g.DrawImage($Source, (New-Object System.Drawing.Rectangle(0, 0, $Region[2], $Region[3])),
        $Region[0], $Region[1], $Region[2], $Region[3], [System.Drawing.GraphicsUnit]::Pixel)
    } finally { $g.Dispose() }
    $scaled = New-Object System.Drawing.Bitmap(($Region[2] * $Scale), ($Region[3] * $Scale))
    $g2 = [System.Drawing.Graphics]::FromImage($scaled)
    try {
      # 워커와 같은 그리기: 빈 그림에 화소 단위 사각형으로 한 번 (2026-12-24 에 맞춤 - 전에는 이미 키운 그림 위에 다시 그렸음)
      $g2.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
      $g2.DrawImage($crop, (New-Object System.Drawing.Rectangle(0, 0, ($Region[2] * $Scale), ($Region[3] * $Scale))),
        (New-Object System.Drawing.Rectangle(0, 0, $Region[2], $Region[3])), [System.Drawing.GraphicsUnit]::Pixel)
    } finally { $g2.Dispose() }
    return (Invoke-OcrOnBitmap -Bitmap $scaled -Engine $ocrKoreanEngine)
  } finally {
    $crop.Dispose()
    if ($scaled) { $scaled.Dispose() }
  }
}

function Get-RegionText {
  param([System.Drawing.Bitmap]$Source, [int[]]$Region, [int]$Scale = 3)
  return ((Get-BitmapRegionOcr -Source $Source -Region $Region -Scale $Scale).Text -replace '\s', '')
}

# 워커 Get-LifeTargetRows 와 같은 행 조합 규칙 (기준 좌표 환산 + Lv 열 제외 + Y ±14 그룹)
function Get-RegionRows {
  param([System.Drawing.Bitmap]$Source, [int[]]$Region, [int]$Scale)
  $result = Get-BitmapRegionOcr -Source $Source -Region $Region -Scale $Scale
  $words = @()
  foreach ($line in $result.Lines) {
    foreach ($word in $line.Words) {
      $words += , @{
        Text = ($word.Text -replace '\s', '')
        X = $Region[0] + [int][Math]::Round(($word.BoundingRect.X + $word.BoundingRect.Width / 2) / $Scale)
        Y = $Region[1] + [int][Math]::Round(($word.BoundingRect.Y + $word.BoundingRect.Height / 2) / $Scale)
      }
    }
  }
  $rows = @()
  foreach ($listWord in ($words | Where-Object { [int]$_.X -lt 1100 } | Sort-Object { [int]$_.Y }, { [int]$_.X })) {
    $matched = $false
    foreach ($row in $rows) {
      if ([Math]::Abs([int]$listWord.Y - [int]$row.Y) -le 14) {
        $row.Words += , $listWord
        $matched = $true
        break
      }
    }
    if (-not $matched) { $rows += , @{ Words = @(, $listWord); Y = [int]$listWord.Y } }
  }
  # 행 내 X 재정렬 결합 (워커 Get-LifeTargetRows 와 같은 규칙 - Y 어긋남 순서 뒤집힘 방지)
  foreach ($row in $rows) {
    $row.Text = (($row.Words | Sort-Object { [int]$_.X } | ForEach-Object { [string]$_.Text }) -join '')
  }
  return $rows
}

function Assert {
  param([bool]$Condition, [string]$Label)
  if ($Condition) { "OK   $Label" } else { "FAIL $Label"; $script:fails++ }
}

$bitmaps = @{}
foreach ($file in Get-ChildItem (Join-Path $captureDir '*.jpg')) {
  $bitmaps[$file.BaseName] = [System.Drawing.Bitmap]::FromFile($file.FullName)
}
if ($bitmaps.Count -lt 9) { "FAIL 흐름캡처가 9장이 아닙니다 ($($bitmaps.Count)장)"; $fails++ }
try {
  # ── ① 내 정보 판정: 1번 캡처만 true, 나머지 8장 전부 false (오탐 방지) ──
  foreach ($name in $bitmaps.Keys | Sort-Object) {
    $statsText = Get-RegionText -Source $bitmaps[$name] -Region $rgLifeStats
    $expected = ($name -eq '1_내정보_C키')
    Assert (($statsText.Contains('생활력')) -eq $expected) "내정보 판정 [$name] 기대=$expected (판독='$statsText')"
  }

  # ── ② 스킬창: daily 시그니처 + '사과나무' 행 탐색 - 워커 탐색 스케일(s4/s5) '각각 단독'
  #    으로 성공해야 함 (2026-08-06 속도 개선에서 s3 제거 - 합산 검증은 s3 의존을 숨김, 리뷰)
  $skillBmp = $bitmaps['2_생활스킬창_스킬그리드_대상목록']
  foreach ($listScale in @(4, 5)) {
    $rows = @(Get-RegionRows -Source $skillBmp -Region $rgLifeTargetList -Scale $listScale)
    $joined = (($rows | ForEach-Object { [string]$_.Text }) -join '')
    $sigHit = $false
    foreach ($sigPiece in @($lifeSkillMenuTable['daily'].Sig)) {
      if ($joined.Contains([string]$sigPiece)) { $sigHit = $true }
    }
    $foundY = $null
    foreach ($row in $rows) {
      if (Test-LifeNameMatches -RowText ([string]$row.Text) -TargetName '사과나무') { $foundY = [int]$row.Y; break }
    }
    Assert $sigHit "스킬창 daily 시그니처 검출 [s$listScale 단독]"
    Assert ($null -ne $foundY -and $foundY -ge 150 -and $foundY -le 660) "대상 '사과나무' 행 탐색 [s$listScale 단독] (Y=$foundY)"
  }

  # ── ③ 상세 팝업: Get-LifeDetailVerdict (워커와 같은 판정식) - 시연 JPG + 실기 PNG.
  #    실기 PNG 는 '채집물'이 '자|집물'로 깨지는 실측 사례 (2차 실기 22:51 - 조각 매칭 근거)
  $detailText = Get-RegionText -Source $bitmaps['3_대상상세_가까운위치찾기'] -Region $rgLifeDetail
  Assert ((Get-LifeDetailVerdict -DetailText $detailText -TargetName '사과 나무') -eq 'match') "상세 판정 [시연 JPG] match (판독='$detailText')"
  Assert ((Get-LifeDetailVerdict -DetailText $detailText -TargetName '차나무') -eq 'wrong-target') "상세 판정 [시연 JPG] 다른 대상 거부"
  $fieldPngPath = Join-Path $captureDir '3b_대상상세_실기PNG_채깨짐.png'
  if (Test-Path -LiteralPath $fieldPngPath) {
    $fieldBmp = [System.Drawing.Bitmap]::FromFile($fieldPngPath)
    try {
      $fieldDetailText = Get-RegionText -Source $fieldBmp -Region $rgLifeDetail
      Assert ((Get-LifeDetailVerdict -DetailText $fieldDetailText -TargetName '사과 나무') -eq 'match') "상세 판정 [실기 PNG - 깨짐] match (판독='$fieldDetailText')"
      Assert ((Get-LifeDetailVerdict -DetailText $fieldDetailText -TargetName '차나무') -eq 'wrong-target') "상세 판정 [실기 PNG] 다른 대상 거부"
    } finally { $fieldBmp.Dispose() }
  } else {
    "SKIP 실기 PNG 자산 없음: $fieldPngPath"
  }

  # ── ③c 클릭 직전 같은 프레임 제목 재확인 (2026-08-07 사용자 제안) ──
  # 링크를 찾는 판독($rgLifeFindLink)에서 제목 줄을 뽑아 대상을 다시 확인합니다.
  # 제목 Y 는 고정이 아닙니다 - 팝업이 세로 중앙 정렬이라 위치 줄 유무로 움직입니다
  # (실측: 사과 나무 y191 / 나무 y213). 그래서 '최상단 행' 규칙이 실제로 맞는지 확인합니다.
  function Get-RegionWordList {
    param([System.Drawing.Bitmap]$Source, [int[]]$Region, [int]$Scale)
    $result = Get-BitmapRegionOcr -Source $Source -Region $Region -Scale $Scale
    $words = @()
    foreach ($line in $result.Lines) {
      foreach ($word in $line.Words) {
        $words += , @{
          Text = ($word.Text -replace '\s', '')
          X    = $Region[0] + [int][Math]::Round(($word.BoundingRect.X + $word.BoundingRect.Width / 2) / $Scale)
          Y    = $Region[1] + [int][Math]::Round(($word.BoundingRect.Y + $word.BoundingRect.Height / 2) / $Scale)
        }
      }
    }
    return $words
  }
  $linkWordsDemo = @(Get-RegionWordList -Source $bitmaps['3_대상상세_가까운위치찾기'] -Region $rgLifeFindLink -Scale 3)
  $linkTitleDemo = Get-LifeDetailTitleFromWords -Words $linkWordsDemo
  Assert ((Get-LifeTitleVerdict -Title $linkTitleDemo -TargetName '사과 나무' -Order @($lifeSkillMenuTable['daily'].Order)) -eq 'mine') `
    "클릭직전 제목 재확인 [시연 JPG] mine (제목='$linkTitleDemo')"
  Assert ((Get-LifeTitleVerdict -Title $linkTitleDemo -TargetName '차나무' -Order @($lifeSkillMenuTable['daily'].Order)) -eq 'other') `
    "클릭직전 제목 재확인 [시연 JPG] 다른 대상 차단"
  if (Test-Path -LiteralPath $fieldPngPath) {
    $fieldBmp2 = [System.Drawing.Bitmap]::FromFile($fieldPngPath)
    try {
      $linkWordsField = @(Get-RegionWordList -Source $fieldBmp2 -Region $rgLifeFindLink -Scale 3)
      $linkTitleField = Get-LifeDetailTitleFromWords -Words $linkWordsField
      Assert ((Get-LifeTitleVerdict -Title $linkTitleField -TargetName '사과 나무' -Order @($lifeSkillMenuTable['daily'].Order)) -ne 'other') `
        "클릭직전 제목 재확인 [실기 PNG] 자기 대상을 막지 않음 (제목='$linkTitleField')"
    } finally { $fieldBmp2.Dispose() }
  }

  # ── ③b 생활 창 X 픽셀 판별: 창 화면 3장 = 열림, 필드 3장 = 닫힘 (실측 픽셀 직접 대조) ──
  $windowTruth = @{
    '1_내정보_C키' = $true
    '2_생활스킬창_스킬그리드_대상목록' = $true
    '3_대상상세_가까운위치찾기' = $true
    '4_자동이동_퀘스트트래커' = $false
    '5_채집중_게이지_획득' = $false
    '6_채집종료후_퀘스트소멸' = $false
  }
  foreach ($name in $windowTruth.Keys | Sort-Object) {
    $bmp = $bitmaps[$name]
    $verdict = Test-LifeWindowClosePixels `
      -CrossA $bmp.GetPixel(1227, 65) -CrossB $bmp.GetPixel(1228, 67) `
      -SideA $bmp.GetPixel(1210, 65) -SideB $bmp.GetPixel(1245, 65)
    Assert ($verdict -eq $windowTruth[$name]) "창 픽셀 판별 [$name] 기대=$($windowTruth[$name])"
  }
  # 실기 PNG 자산 (2차 실기 - 반투명 배경 오판/팝업 깨짐 사례): 둘 다 '창 열림'이어야 함
  foreach ($pngName in @('2b_생활스킬창_미선택_전체폭', '3b_대상상세_실기PNG_채깨짐')) {
    $pngPath = Join-Path $captureDir ($pngName + '.png')
    if (-not (Test-Path -LiteralPath $pngPath)) { "SKIP 실기 PNG 자산 없음: $pngPath"; continue }
    $pngBmp = [System.Drawing.Bitmap]::FromFile($pngPath)
    try {
      $verdict = Test-LifeWindowClosePixels `
        -CrossA $pngBmp.GetPixel(1227, 65) -CrossB $pngBmp.GetPixel(1228, 67) `
        -SideA $pngBmp.GetPixel(1210, 65) -SideB $pngBmp.GetPixel(1245, 65)
      Assert ($verdict -eq $true) "창 픽셀 판별 [실기 $pngName] 기대=True"
    } finally { $pngBmp.Dispose() }
  }

  # ── ④ 퀘스트 존재 판정: 채집 중 5장 = present 조각, 종료 후 = 조각 없음 ──
  foreach ($name in @('4_자동이동_퀘스트트래커', '4b_자동이동_몬스터지역통과', '5_채집중_게이지_획득', '5b_채집반복_카운트_경험치배지', '5c_채집_게이지낮음')) {
    $questText = Get-RegionText -Source $bitmaps[$name] -Region $rgLifeQuestTracker
    Assert ($questText.Contains('채집') -and $questText.Contains('장소')) "퀘스트 present [$name] (판독='$questText')"
  }
  $endText = Get-RegionText -Source $bitmaps['6_채집종료후_퀘스트소멸'] -Region $rgLifeQuestTracker
  Assert (-not ($endText.Contains('채집') -and $endText.Contains('장소'))) "퀘스트 소멸 [6_채집종료후] (판독='$endText')"

  # ── ⑤ 카운트(로그 보조): 5b 에서 N/M 추출 ──
  $countRaw = (Get-BitmapRegionOcr -Source $bitmaps['5b_채집반복_카운트_경험치배지'] -Region $rgLifeQuestTracker -Scale 3).Text
  Assert ([regex]::Match([string]$countRaw, '(\d+)\s*/\s*(\d+)').Success) "카운트 추출 [5b]"

  # ── ⑥ 시즌3(2026-12-17 업데이트) 새 대상: 2026-12-24 사진을 워커의 줄 찾기 · 제목 확인 함수로 읽습니다 ──
  # 줄 높이는 사진에서 카드 테두리를 화소로 잰 값입니다. $null 은 그 화면에 없는 대상이라 아무 줄도 고르면 안 됩니다
  # ('고요한 빛 무리' 는 넷째 줄에서 다섯째 줄로 밀렸는데, 옛 표로는 넷째 줄의 '설원 곤충 무리' 를 골랐습니다)
  # 맨 위 화면은 글자를 하나도 못 읽어도 차례로 셈해 높이가 맞으므로, 이름이 읽히는 두 줄은 이름으로 찾았는지(다섯째 칸)도 봅니다
  # 사진이 한 장도 없으면 건너뛰고, 있는데 목록의 사진이 빠졌으면 실패입니다 (폴더를 옮겼다면 이 경로도 함께 고칠 것)
  $season3PhotoCount = @(Get-ChildItem -LiteralPath (Join-Path $projectRoot '던전이미지\생활') -Filter '20261224_시즌3_*_1272.png').Count
  if ($season3PhotoCount -eq 0) { 'SKIP 시즌3 사진이 없어 ⑥ 을 건너뜁니다 (로컬 전용 - 개발 PC 외)' }
  function Get-Season3Photo {
    param([string]$Name)
    $key = '20261224_시즌3_' + $Name + '_1272'
    $path = Join-Path $projectRoot ('던전이미지\생활\' + $key + '.png')
    if (-not $bitmaps.ContainsKey($key) -and (Test-Path -LiteralPath $path)) { $bitmaps[$key] = [System.Drawing.Bitmap]::FromFile($path) }
    return $bitmaps[$key]
  }
  # 워커의 줄 찾기 함수가 화면 대신 이 사진을 읽게 하는 대역
  function Get-GameRegionOcrWords {
    param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale = 3, $Engine)
    return (Get-RegionWordList -Source $script:season3Photo -Region @($ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight) -Scale $Scale)
  }
  foreach ($case in @(
      @('나무베기_목록2_맨아래', 'wood', '비늘 나무', 642), @('광석캐기_목록4_맨아래', 'mining', '흑철 광맥', 642),
      @('광석캐기_목록4_맨아래', 'mining', '백금 광맥', 552), @('약초채집_목록5', 'herb', '선라이트 허브', 592),
      @('약초채집_목록6_맨아래', 'herb', '산뜻 버섯', 552), @('약초채집_목록6_맨아래', 'herb', '겹겹 버섯', 642),
      @('양털깎기_목록2_맨아래', 'wool', '노을 양', 642), @('추수_목록1_맨위', 'harvest', '밀', 394),
      @('추수_목록1_맨위', 'harvest', '쌀', 665), @('추수_목록2_맨아래', 'harvest', '보리', 642),
      @('호미질_목록2_맨아래', 'hoe', '마늘', 552), @('호미질_목록2_맨아래', 'hoe', '순무', 642),
      @('곤충채집_목록1_맨위', 'insect', '설원 빛 무리', 484, 'text'), @('곤충채집_목록1_맨위', 'insect', '설원 곤충 무리', 665, 'text'),
      @('곤충채집_목록1_맨위', 'insect', '고요한 빛 무리', $null), @('곤충채집_목록2', 'insect', '고요한 빛 무리', 413),
      @('곤충채집_목록3_맨아래', 'insect', '메마른 곤충 무리', 642))) {
    $script:season3Photo = Get-Season3Photo $case[0]
    if (-not $script:season3Photo) { if ($season3PhotoCount -gt 0) { Assert $false "시즌3 사진이 빠짐: $($case[0])" }; continue }
    $scan = Find-LifeTargetScan -Game $null -TargetName $case[2] -Order @($lifeSkillMenuTable[$case[1]].Order) -FreshList:($case[0] -like '*_맨위')
    $rowOk = $(if ($null -eq $case[3]) { $null -eq $scan.Y } else { $null -ne $scan.Y -and [Math]::Abs([int]$scan.Y - $case[3]) -le 12 })
    if ($case.Count -gt 4 -and $scan.Source -ne $case[4]) { $rowOk = $false }
    Assert $rowOk "시즌3 줄 [$($case[0])] '$($case[2])' 기대=$(if ($null -eq $case[3]) { '없음' } else { $case[3] }) (찾은 높이=$($scan.Y), 근거=$($scan.Source))"
  }
  # 작은 창: 자기 대상이면 '맞음', 바로 옆 줄을 고른 때 이 창이 열리면 '다른 대상' (넷째 칸 = 옆 줄)
  foreach ($case in @(
      @('나무베기_창_비늘나무', 'wood', '비늘 나무', '흰 껍질 나무'), @('광석캐기_창_흑철광맥', 'mining', '흑철 광맥', '백금 광맥'),
      @('약초채집_창_선라이트허브', 'herb', '선라이트 허브', '산뜻 버섯'), @('약초채집_창_겹겹버섯', 'herb', '겹겹 버섯', '산뜻 버섯'),
      @('양털깎기_창_노을양', 'wool', '노을 양', '복슬 양'), @('추수_창_보리', 'harvest', '보리', '귀리'),
      @('호미질_창_마늘', 'hoe', '마늘', '개암 버섯'), @('호미질_창_순무', 'hoe', '순무', '마늘'),
      @('곤충채집_창_설원곤충무리', 'insect', '설원 곤충 무리', '고요한 빛 무리'), @('곤충채집_창_메마른곤충무리', 'insect', '메마른 곤충 무리', '일렁이는 빛 무리'),
      @('곤충채집_창_설원빛무리', 'insect', '설원 빛 무리', '곤충 무리'))) {
    $script:season3Photo = Get-Season3Photo $case[0]
    if (-not $script:season3Photo) { if ($season3PhotoCount -gt 0) { Assert $false "시즌3 사진이 빠짐: $($case[0])" }; continue }
    $skillOrder = @($lifeSkillMenuTable[$case[1]].Order)
    $photoTitle = Get-LifeDetailTitleFromWords -Words (Get-RegionWordList -Source $script:season3Photo -Region $rgLifeFindLink -Scale 3)
    $verdicts = '{0}/{1}' -f (Get-LifeTitleVerdict -Title $photoTitle -TargetName $case[2] -Order $skillOrder), (Get-LifeTitleVerdict -Title $photoTitle -TargetName $case[3] -Order $skillOrder)
    Assert ($verdicts -eq 'mine/other') "시즌3 작은 창 [$($case[0])] 자기 = mine, '$($case[3])' 목표 = other (제목='$photoTitle', 판정=$verdicts)"
  }

  # ── ⑦ 도중에 끊긴 채집 (2026-12-25) ──
  # 1초마다 찍어 둔 실기 그림 네 판을 화면 대신 읽히며 채집 사이클 함수를 본체 그대로 돌립니다 (sim_life_cycle.ps1 의 'replay' - 프로세스 넷을 함께 띄움).
  # 둘째 판은 커다란 눈사람에 막혀 3/100 에서 사라진 판이고(배포본은 '100개 완료'로 셌음), 나머지는 모두 99/100 까지 읽힌 다 캔 판입니다.
  # 끊긴 판은 다시 하기로 넘어가 77(두 번째 시작), 다 캔 판은 0 으로 끝나야 합니다. 못 본 시간도 함께 봅니다 - 마지막 수에서 사라지기까지
  # 0~4초(판독 간격) + '없음' 세 번 약 10초라 네 판 모두 9~14초여야 합니다 (판정만 보면 시각을 잘못 적어도 네 판의 끝이 그대로임)
  $replayRoot = Join-Path $projectRoot '던전이미지\생활\20261225_v2113_채집넷_실기\프레임'
  if (-not (Test-Path -LiteralPath $replayRoot)) {
    'SKIP 12-25 실기 그림이 없어 ⑦ 을 건너뜁니다 (로컬 전용 - 개발 PC 외)'
  } else {
    $replays = @(foreach ($case in @(
          @('1_쌀', '021340', 0, '읽은 수 99개', '다 캠'), @('2_설원빛무리_3개에서끊김', '022732', 77, '읽은 수 3개', '도중에 끊김'),
          @('3_고요한빛무리', '022922', 0, '읽은 수 99개', '다 캠'), @('4_순무', '024703', 0, '읽은 수 99개', '다 캠'))) {
        $startInfo = New-Object System.Diagnostics.ProcessStartInfo
        $startInfo.FileName = 'powershell.exe'
        $startInfo.Arguments = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Scenario replay -FrameDir "{1}" -FrameFrom {2}' -f `
          (Join-Path $PSScriptRoot 'sim_life_cycle.ps1'), (Join-Path $replayRoot $case[0]), $case[1]
        $startInfo.UseShellExecute = $false
        $startInfo.RedirectStandardOutput = $true
        $startInfo.RedirectStandardError = $true
        $process = [System.Diagnostics.Process]::Start($startInfo)
        @{ Case = $case; Process = $process; Out = $process.StandardOutput.ReadToEndAsync(); Err = $process.StandardError.ReadToEndAsync() }
      })
    foreach ($replay in $replays) {
      $case = $replay.Case
      $replay.Process.WaitForExit()
      $replayExit = $replay.Process.ExitCode
      $replay.Process.Dispose()
      $verdictLine = [string](($replay.Out.Result + $replay.Err.Result) -split "`r?`n" | Where-Object { $_ -match '종료 판정' } | Select-Object -Last 1)
      $verdictMatch = [regex]::Match($verdictLine, "목표 100개 · $($case[3]) · 못 본 시간 (\d+\.\d)초 → $($case[4])$")
      $unseen = $(if ($verdictMatch.Success) { [double]$verdictMatch.Groups[1].Value } else { -1 })
      Assert ($replayExit -eq $case[2] -and $unseen -ge 9 -and $unseen -le 14) `
        "실기 그림 [$($case[0])] $($case[4]) (끝 = $replayExit, $($verdictLine -replace '^LOG \[진단\] ', ''))"
    }
  }
} finally {
  foreach ($bmp in $bitmaps.Values) { $bmp.Dispose() }
}

exit $fails
