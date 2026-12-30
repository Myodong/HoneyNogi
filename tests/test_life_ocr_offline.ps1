# 생활(채집) 판정 상수의 오프라인 OCR 재현 검증 - 흐름캡처 9장 전수 (2026-08-05 실측)
# 캡처가 기준 좌표계(1272x717)와 1:1 이라 워커의 크롭→확대→OCR 을 그대로 재현합니다.
# 검증: ① 내정보 신호 '생활력'은 1번 캡처에서만 (오탐 0건) ② 스킬 시그니처/대상 행 탐색
#       ③ 상세 팝업 '채집물' ④ 퀘스트 present 5장 / 소멸 1장 ⑤ 카운트 추출(보조)
#       ⑥ 시즌3 새 대상 (2026-12-24 사진 - 줄 찾기와 작은 창 제목)
#       ⑦ 도중에 끊긴 채집 (2026-12-25 실기 그림 네 판을 채집 사이클 함수에 그대로 흘림)
#       ⑦-나 퀘스트 줄에 3초마다 지나가는 빛 (2026-12-29 실기 그림 47초를 〃 - 3초마다 읽으면 이어서 걸리던 것)
#       ⑧ 큰 창 (2026-12-29 그림 1788 · 1908 - '내 정보' 알아보기와 '가까운 위치 찾기' 까지의 메뉴 순서. 창 크기를 맞추는 셈까지 워커 함수로)
#       ⑧-라 채집 퀘스트가 있는지 (2026-12-29 그림 - 캐는 중인데 '사라졌다' 로 읽히던 것과 정말 사라진 것)
#       ⑧-마 누구의 채집인지 (2026-12-29 그림 - '노을 양' 을 캐던 중에 시작했더니 '양' 으로 본 것과 나무의 이름표가 함께 읽힌 것)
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

  # 그림을 화면 대신 읽히며 채집 사이클 함수를 본체 그대로 돌리는 프로세스를 띄우고(⑦ · ⑦-나), 끝나기를 기다려 끝 코드와 글을 받습니다
  function Start-LifeReplay {
    param([string]$Scenario, [string]$FrameDir, [string]$FrameFrom)
    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = 'powershell.exe'
    $startInfo.Arguments = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Scenario {1} -FrameDir "{2}" -FrameFrom {3}' -f `
      (Join-Path $PSScriptRoot 'sim_life_cycle.ps1'), $Scenario, $FrameDir, $FrameFrom
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $process = [System.Diagnostics.Process]::Start($startInfo)
    return @{ Process = $process; Out = $process.StandardOutput.ReadToEndAsync(); Err = $process.StandardError.ReadToEndAsync() }
  }
  function Wait-LifeReplay {
    param([hashtable]$Replay)
    $Replay.Process.WaitForExit()
    $exitCode = $Replay.Process.ExitCode
    $Replay.Process.Dispose()
    return @{ Exit = $exitCode; Lines = @(($Replay.Out.Result + $Replay.Err.Result) -split "`r?`n") }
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
        @{ Case = $case; Run = (Start-LifeReplay -Scenario 'replay' -FrameDir (Join-Path $replayRoot $case[0]) -FrameFrom $case[1]) }
      })
    foreach ($replay in $replays) {
      $case = $replay.Case
      $ended = Wait-LifeReplay $replay.Run
      $replayExit = $ended.Exit
      $verdictLine = [string]($ended.Lines | Where-Object { $_ -match '종료 판정' } | Select-Object -Last 1)
      $verdictMatch = [regex]::Match($verdictLine, "목표 100개 · $($case[3]) · 못 본 시간 (\d+\.\d)초 → $($case[4])$")
      $unseen = $(if ($verdictMatch.Success) { [double]$verdictMatch.Groups[1].Value } else { -1 })
      Assert ($replayExit -eq $case[2] -and $unseen -ge 9 -and $unseen -le 14) `
        "실기 그림 [$($case[0])] $($case[4]) (끝 = $replayExit, $($verdictLine -replace '^LOG \[진단\] ', ''))"
    }
  }

  # ── ⑦-나 퀘스트 줄에 3초마다 지나가는 빛 (2026-12-29) ──
  # 빛이 지나는 순간에는 글이 깨져 '없음' 으로 읽히기 쉽습니다. 세 고리도 3초마다 읽어 21:48:45 ~ 57 의 다섯 번(3초 간격)에 이어서 걸렸습니다: 캐는 고리는 끊긴 것으로 보고
  # 다시 시작했고(77), 이미 캐고 있을 때 시작하면 메뉴를 열었습니다(76). '없음' 뒤에 쉬는 가운데 한 번 더 읽으면 비껴가 그림이 끝날 때까지 이어집니다(78 - 끝까지 읽은 수도 봄)
  $lightRoot = Join-Path $projectRoot '던전이미지\생활\20261229_이미캐던중_시작_노을양\프레임_3초빛'
  if (-not (Test-Path -LiteralPath $lightRoot)) {
    'SKIP 12-29 실기 그림이 없어 ⑦-나 를 건너뜁니다 (로컬 전용 - 개발 PC 외)'
  } else {
    $lightReplays = @(foreach ($case in @(
          @('캐는 고리', 'replay', '214838', '채집 진행: 74/100'), @('다른 대상이 끝나기를 기다리는 고리', 'replay-resume', '214842', '고른 대상이라 이어서 대기합니다'),
          @('시작 확인', 'replay-resume', '214852', '이전 채집 진행 중: 73/100'))) {
        @{ Case = $case; Run = (Start-LifeReplay -Scenario $case[1] -FrameDir $lightRoot -FrameFrom $case[2]) }
      })
    foreach ($replay in $lightReplays) {
      $case = $replay.Case
      $ended = Wait-LifeReplay $replay.Run
      $lastLine = [string]($ended.Lines | Where-Object { $_ -match '^LOG ' } | Select-Object -Last 1)
      Assert ($ended.Exit -eq 78 -and @($ended.Lines -match [regex]::Escape($case[3])).Count -eq 1) `
        "3초마다 지나가는 빛 [$($case[0])] 이어서 걸려도 사라진 것으로 보지 않음 (끝 = $($ended.Exit), 마지막 글 '$($lastLine -replace '^LOG ', '')')"
    }
  }

  # ── ⑧ 큰 창 (2026-12-29) ──
  # 게임이 '내 정보' 화면의 배치를 바꿔 '생활력' 이 위로 올라갔습니다. 1272 창에서는 아직 읽는 칸 안이지만 큰 창(1788 · 1908)에서는 칸의 위 끝을 벗어나,
  # 화면이 열려 있는데도 '내 정보 화면이 열리지 않았습니다' 를 세 번 되풀이하고 멈췄습니다 (12-29 00:26 · 09:10).
  # 위의 ① ~ ⑥ 은 그림을 화소 그대로 잘라 1272 그림만 볼 수 있습니다. 여기서는 워커의 함수를 그대로 돌려 창 크기와 창 자리를 맞추는 셈까지 봅니다
  # (바꾸는 곳은 화면을 뜨는 두 줄과 프로그램을 끝내는 한 줄). 네모는 모두 그림에서 화소로 잰 값입니다 (왼쪽 · 위 · 오른쪽 · 아래)
  $lifeImageRoot = Join-Path $projectRoot '던전이미지\생활'
  $stuckDir = '20261229_큰창_내정보_못알아봄'      # 멈춘 두 번의 그림 (1788 · 1908)
  $bigWindowDir = '20261229_큰창_생활창_1908'      # 같은 창에서 '운철 광맥' 까지 차례로 열며 찍은 그림
  $infoPhotos = @('흐름캡처\1_내정보_C키.jpg', '20261224_시즌3_생활창_내정보_1272.png',
    "$stuckDir\1788_내정보_h00m26s04.png", "$stuckDir\1788_내정보_h00m26s14.png", "$stuckDir\1788_내정보_h00m26s25.png",
    "$stuckDir\1908_내정보_h09m10s00.png", "$stuckDir\1908_내정보_h09m10s11.png", "$stuckDir\1908_내정보_h09m10s21.png", "$bigWindowDir\1_내정보_1908.png",
    '..\던전\20261002_시간지정_실기\frames_실기2\cap_203009_541_1272x717.png')   # 길드에 든 캐릭터 - 글자가 아래로 밀려 '매력' 이 칸 밖입니다
  $otherPhotos = @("$stuckDir\1788_필드_h00m26s30.png", "$stuckDir\1908_필드_h09m10s30.png", "$bigWindowDir\0_필드_1908.png",
    "$bigWindowDir\2_스킬판_1908.png", "$bigWindowDir\3_광석캐기_목록_맨위_1908.png", "$bigWindowDir\4_광석캐기_목록_도중_1908.png",
    "$bigWindowDir\5_창_운철광맥_1908.png", "$bigWindowDir\6_광석캐기_창닫은뒤목록_1908.png", "$bigWindowDir\7_광석캐기_목록_맨아래_1908.png",
    '1908캡처\report_1908_error_20260808_h18m58s52.png', '20261224_시즌3_생활창_스킬판_1272.png', '20261224_시즌3_광석캐기_목록1_맨위_1272.png', '20261224_시즌3_광석캐기_창_흑철광맥_1272.png')
  # 다른 사람 머리 위의 칭호 '생활력 만렙' 이 읽는 칸에 들어온 그림 (필드 둘 · 던전 안 둘. 셋째는 옛 칸에서도 읽히던 것)
  $titlePhotos = @('..\어비스\20261001_⑥e_실기\frames2\cap_151747_834_1908x1076.png', '..\어비스\20261001_⑥e_실기\frames_2인_실기5_19_8\cap_221226_510_1272x717.png',
    '..\어비스\20261001_⑥e_실기\frames2\cap_134829_366_1908x1076.png', '..\어비스\20261008_메뉴아이콘_실기3_2차\frames\cap_092646_225_1914x1079.png')
  $listPhotos = @("$bigWindowDir\10_나무베기_목록_도중_1908.png", "$bigWindowDir\11_나무베기_목록_맨아래_1908.png", "$bigWindowDir\12_창_비늘나무_1908.png", "$bigWindowDir\14_양털깎기_목록_맨아래_1908.png",
    "$bigWindowDir\15_창_구름털양_1908.png", "$bigWindowDir\16_창_노을양_1908.png", "$bigWindowDir\18_광석캐기_목록_도중1_1908.png", "$bigWindowDir\21_창_백금광맥_1908.png", "$bigWindowDir\22_창_흑철광맥_1908.png")
  $questDir = '20261229_퀘스트글_못읽음'      # 캐는 동안 '없음' 으로 읽힌 때와, 퀘스트가 정말 사라진 때의 그림
  $questPhotos = @(
    @('1908_비늘나무_있음_h13m13s52.png', 'present'),   # 글자는 모두 깨지고 수만 읽힘 ('73/100')
    @('1908_비늘나무_있음_h13m03s31.png', 'present'),   # 캔 수까지 깨지고 목표만 읽힘 ('…/100')
    @('1908_비늘나무_있음_h13m20s55.png', 'present'),   # 빗금까지 숫자로 읽힘 ('채집24100' = 24/100)
    @('1908_비늘나무_있음_h13m14s28.png', 'present'),   # 좁은 칸은 못 읽고 넓은 칸에서만 읽힘 ('76/100')
    @('1908_노을양_있음_h14m13s38.png', 'present'),   # 세 번 이어져 '도중에 끊김' 으로 정해진 때의 첫 번째 (69/100)
    @('1272_거미줄_있음_h19m47s41.png', 'present'),   # 1272 창 (34/100)
    @('1908_요일던전_없음_h14m27s02.png', 'absent'),   # 다 캔 뒤 - '요일 던전 소탕' 으로 바뀜
    @('1272_요일던전_없음_h10m30s27.png', 'absent'),   # 다 캔 뒤 - 1272 창
    @('1908_길드의뢰_없음_h02m33s56.png', 'absent')   # 다 캔 뒤 - 다른 퀘스트의 수 '0/5' · '4/5' 가 남음
  )
  $ownerDir = '20261229_이미캐던중_시작_노을양'      # '노을 양' 을 캐는 중의 1272 창
  # 그림, 고른 대상, 정해지는 이름 ('' = 못 정함 - 다음 판독을 기다림), 고른 대상을 안 알려 줄 때의 이름 (= 그 그림에서 그 이름이나 이름표가 정말 읽혔다는 것)
  $ownerPhotos = @(
    @("$ownerDir\1272_노을양_온전_h21m41s13.png", '노을 양', '노을 양', '노을 양'), @("$ownerDir\1272_노을양_온전_h21m41s13.png", '양', '노을 양', '노을 양'),
    @("$ownerDir\1272_노을양_양만_h21m41s26.png", '노을 양', '', '양'), @("$ownerDir\1272_노을양_양만_h21m41s26.png", '뾰족 나무', '양', '양'),      # 이름의 앞이 깨져 '양' 만 읽힘
    @("$ownerDir\1272_노을양_이름표붙음_h21m44s50.png", '노을 양', '노을 양', '뾰족 나무'), @("$ownerDir\1272_노을양_이름표붙음_h21m44s50.png", '뾰족 나무', '노을 양', '뾰족 나무'),      # 나무의 이름표 '뾰족 나무' 가 이름 앞에 붙음
    @("$ownerDir\1272_노을양_이름표만_h21m46s29.png", '노을 양', '', '나무'), @("$ownerDir\1272_노을양_이름표만_h21m46s29.png", '나무', '', '나무'),      # 이름은 못 읽고 이름표만 읽힘
    @("$ownerDir\1272_노을양_이름표앞_h21m46s04.png", '노을 양', '', '나무'), @("$ownerDir\1272_노을양_이름표앞_h21m46s04.png", '나무', '', '나무'),      # 〃 이름표가 제목줄 앞에 있음
    @('20261225_v2113_채집넷_실기\프레임\4_순무\n_030335_883.png', '순무', '순무', '순무')      # '순부' 로 읽힘
  )
  $missingPhotos = @($infoPhotos + $otherPhotos + $titlePhotos + $listPhotos + @($questPhotos | ForEach-Object { "$questDir\$($_[0])" }) + @($ownerPhotos | ForEach-Object { $_[0] }) | Where-Object { -not (Test-Path -LiteralPath (Join-Path $lifeImageRoot $_)) })
  if (@(Get-ChildItem -LiteralPath $lifeImageRoot -Directory -Filter '20261229_큰창_*').Count -eq 0) {
    'SKIP 큰 창 그림이 없어 ⑧ 을 건너뜁니다 (로컬 전용 - 개발 PC 외)'
  } elseif ($missingPhotos.Count -gt 0) {
    Assert $false "큰 창 그림이 빠짐: $($missingPhotos -join ' · ') - 폴더를 옮겼다면 이 시험의 경로도 함께 고칠 것"
  } else {
    Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public const int WindowLeft = 972, WindowTop = 5;   // 12-29 09:09 로그의 창 자리
  public static int WindowWidth, WindowHeight;
  public static bool GetWindowRect(IntPtr windowHandle, out RECT rect) {
    rect = new RECT(); rect.Left = WindowLeft; rect.Top = WindowTop; rect.Right = WindowLeft + WindowWidth; rect.Bottom = WindowTop + WindowHeight; return true;
  }
  public static bool IsIconic(IntPtr windowHandle) { return false; }
}
'@
    & {
      # 이 중괄호 안에서만 쓰는 정의들입니다 - ⑥ 의 '단어 읽기' 대역 대신 워커의 진짜 함수가 불립니다
      $screenCopies = @{
        'Get-GameRegionCapture' = @('$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)', 'Copy-ReplayRegion -Graphics $sourceGraphics -Left $cropLeft -Top $cropTop -Width $cropWidth -Height $cropHeight')
        'Get-GamePixel'         = @('$graphics.CopyFromScreen($point.X, $point.Y, 0, 0, $bitmap.Size)', 'Copy-ReplayRegion -Graphics $graphics -Left $point.X -Top $point.Y -Width 1 -Height 1')
      }
      $replayReady = $true
      $replaySources = @(foreach ($functionName in $screenCopies.Keys) {
          $sourceText = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @($functionName))
          $replayText = $sourceText.Replace($screenCopies[$functionName][0], $screenCopies[$functionName][1])
          if ($replayText -eq $sourceText -or $replayText.Contains('CopyFromScreen')) { $replayReady = $false }
          $replayText
        })
      Assert $replayReady '큰 창 재생 전제: 두 함수 모두 화면을 뜨는 줄이 그림으로 바뀜 (실제 화면을 읽는 줄이 남지 않음)'
      if (-not $replayReady) { return }   # 이어 가면 그림 대신 이 PC 의 실제 화면을 읽습니다
      foreach ($definition in $replaySources + @(Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-GameRegionOcrText', 'Get-GameRegionOcrWords', 'Get-ScaledScreenPoint',
            'Test-LifeInfoScreen', 'Test-LifeWindowOpen', 'Get-LifeCloseGlyphHit', 'Find-LifeCloseGlyph', 'Invoke-LifeWindowCloseClick', 'Test-LifeListAtTop', 'Get-LifeRequiredLevel', 'Get-LifeConsensusVerdict',
            'Get-LifeTitleVerdictFromDetail', 'Get-LifeTitleFromDetailText', 'Get-LifeTitleStripRegion', 'Test-LifeTitleExplicitVariant', 'Select-LifeFindNearestWord', 'Test-LifeYieldBeforeInput', 'Invoke-LifeMenuSequence'))) {
        Invoke-Expression ($definition -replace '(?m)^(\s*)exit 4[ \t\r]*$', '$1throw "멈춤 4"')   # 대상을 못 찾으면 프로그램을 끝내는 줄 - 시험은 이어지고 그 행만 떨어지게
      }
      foreach ($constantName in @('$ptLifeSkillMenu', '$ptLifeListCenter', '$ptLifeDetailConfirm', '$ptLifeWindowClose', '$rgLifeCloseGlyph')) {
        Invoke-Expression (Get-SourceAssignmentText -Path $workerPath -Name $constantName)
      }
      $referenceWidth = 1272; $referenceHeight = 717
      $script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:lifeScrollYielded = $false
      function Test-BlankCapture { param($Bitmap) return $false }
      function Register-CaptureSuccess { }
      function Register-CaptureFailure { param([string]$GameWindowIssue) throw "큰 창 그림을 뜨지 못했습니다 ($GameWindowIssue)" }   # 못 뜬 그림이 '내 정보가 아님' 으로 통과하지 않게
      function Wait-GameUncoveredForRead { param($Game) return $false }   # 여기서는 안 가려진 게임만 - 가려진 때는 test_cover_read_entry
      function Copy-ReplayRegion {
        param($Graphics, [int]$Left, [int]$Top, [int]$Width, [int]$Height)
        $Graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
        $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
        $Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
        $Graphics.DrawImage($script:lifeWindowPhoto, (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)),
          (New-Object System.Drawing.Rectangle(($Left - [HoneyNogiInput]::WindowLeft), ($Top - [HoneyNogiInput]::WindowTop), $Width, $Height)), [System.Drawing.GraphicsUnit]::Pixel)
      }
      function Open-LifePhoto {
        # 그림 한 장을 게임 창 대신 올립니다 (창 크기 = 그림 크기). HideBox 는 가릴 네모, HideColor 는 그 자리를 칠할 색을 따올 점
        param([string]$RelativePath, [int[]]$HideBox, [int[]]$HideColor)
        if ($script:lifeWindowPhoto) { $script:lifeWindowPhoto.Dispose() }
        $script:lifeShown = $RelativePath
        $script:lifeWindowPhoto = New-Object System.Drawing.Bitmap((Join-Path $lifeImageRoot $RelativePath))
        [HoneyNogiInput]::WindowWidth = $script:lifeWindowPhoto.Width; [HoneyNogiInput]::WindowHeight = $script:lifeWindowPhoto.Height
        if ($HideBox) {
          $hideGraphics = [System.Drawing.Graphics]::FromImage($script:lifeWindowPhoto)
          $hideBrush = New-Object System.Drawing.SolidBrush($script:lifeWindowPhoto.GetPixel($HideColor[0], $HideColor[1]))
          $hideGraphics.FillRectangle($hideBrush, $HideBox[0], $HideBox[1], ($HideBox[2] - $HideBox[0]), ($HideBox[3] - $HideBox[1]))
          $hideBrush.Dispose(); $hideGraphics.Dispose()
        }
      }
      function Test-ClickInBox {
        # 워커의 자리 셈으로 구한 누르는 자리가 네모 안인지 (그림에서 잰 네모와 견주게 창의 왼쪽 위를 뺍니다)
        param([int]$ReferenceX, [int]$ReferenceY, $Box)
        $screenPoint = Get-ScaledScreenPoint -Game $Game -ReferenceX $ReferenceX -ReferenceY $ReferenceY
        $clickX, $clickY = ($screenPoint.X - [HoneyNogiInput]::WindowLeft), ($screenPoint.Y - [HoneyNogiInput]::WindowTop)
        $script:lifeClickPoint = "$clickX, $clickY"
        return ($clickX -ge $Box[0] -and $clickY -ge $Box[1] -and $clickX -le $Box[2] -and $clickY -le $Box[3])
      }
      $Game = [System.Diagnostics.Process]::GetCurrentProcess()   # 함수의 형식이 Process 라 이 프로세스를 넘깁니다 - 창은 위 가짜 클래스가 답합니다

      # ⑧-가 내 정보 열 장은 알아보고, 다른 화면 열일곱 장은 내 정보로 보지 않아야 합니다. 그 가운데 넷에는 칭호 '생활력 만렙' 이 읽힙니다 -
      # '생활력' 만 보면 필드에서 내 정보가 열린 줄 알고 C 를 누르지 않은 채 필드를 누르게 됩니다
      $judgedCounts = @{ $true = 0; $false = 0 }; $titleReads = 0
      foreach ($photo in $infoPhotos + $otherPhotos + $titlePhotos) {
        Open-LifePhoto $photo
        $expected = $infoPhotos -contains $photo
        $seen = Test-LifeInfoScreen -Game $Game
        $readText = (Get-GameRegionOcrText -Game $Game -ReferenceX $rgLifeStats[0] -ReferenceY $rgLifeStats[1] -RegionWidth $rgLifeStats[2] -RegionHeight $rgLifeStats[3]) -replace '\s', ''
        Assert ($seen -eq $expected) "내정보 판정 - 창 크기 셈까지 [$photo] 기대=$expected (판독='$readText')"
        $judgedCounts[$expected]++
        if ($titlePhotos -contains $photo -and $readText.Contains('생활력')) { $titleReads++ }
      }
      Assert ($judgedCounts[$true] -eq 10 -and $judgedCounts[$false] -eq 17 -and $titleReads -eq 4) "내정보 판정을 본 그림: 내 정보 $($judgedCounts[$true])장 · 다른 화면 $($judgedCounts[$false])장, 그 가운데 칭호 '생활력' 이 읽힌 그림 $titleReads 장 (기대 10 · 17 · 4)"
      # 고치기 전 재현: 옛 칸(위 끝 330)으로는 1272 창만 읽히고 큰 창 둘은 못 읽습니다
      $oldAreaVerdicts = @(foreach ($photo in @($infoPhotos[1], $infoPhotos[2], $infoPhotos[8])) {
          Open-LifePhoto $photo
          & { $rgLifeStats = @(150, 330, 300, 180); Test-LifeInfoScreen -Game $Game }
        }) -join '/'
      Assert ($oldAreaVerdicts -eq 'True/False/False') "옛 칸으로 읽으면 1272 = 알아봄, 1788 · 1908 = 못 알아봄 (판정=$oldAreaVerdicts)"
      # 바뀌기 전 자리(① 의 8월 그림)도 그대로 읽히게 옛 칸을 모두 품습니다
      Assert ($rgLifeStats[0] -le 150 -and $rgLifeStats[1] -le 330 -and ($rgLifeStats[0] + $rgLifeStats[2]) -ge 450 -and ($rgLifeStats[1] + $rgLifeStats[3]) -ge 510) "내정보를 읽는 칸($($rgLifeStats -join ', '))이 옛 칸을 모두 품음"
      # 이름표 하나를 가려 봅니다: '생활력' 이 없으면 아니고, '전투력' 만 없으면 '매력' 으로 알아봅니다 (같은 그림을 한두 화소만 옮겨 읽어도 '전두력' 으로 깨집니다. '매력' 이 없는 것은 위의 길드 그림)
      foreach ($case in @(@('생활력', 460, $false, '전투력'), @('전투력', 377, $true, '매력'))) {
        Open-LifePhoto $infoPhotos[8] -HideBox @(284, $case[1], 352, ($case[1] + 32)) -HideColor @(278, ($case[1] + 16))
        $hiddenText = (Get-GameRegionOcrText -Game $Game -ReferenceX $rgLifeStats[0] -ReferenceY $rgLifeStats[1] -RegionWidth $rgLifeStats[2] -RegionHeight $rgLifeStats[3]) -replace '\s', ''
        Assert (-not $hiddenText.Contains($case[0]) -and $hiddenText.Contains($case[3]) -and (Test-LifeInfoScreen -Game $Game) -eq $case[2]) "큰 창 내 정보에서 '$($case[0])' 만 가리면 내 정보$(if ($case[2]) { '로 봄' } else { '가 아님' }) (판독='$hiddenText')"
      }

      # ⑧-나 메뉴 순서 함수를 그림 위에서 끝까지 돌립니다. 키 · 누르기 · 끌기는 맞는 자리일 때만 다음 그림으로 넘기는 대역이고, 읽기 · 판정 · 자리 셈 · 기다린 뒤의 확인은 모두 워커의 것입니다
      $keySteps = @{ "$bigWindowDir\0_필드_1908.png" = "$bigWindowDir\1_내정보_1908.png"; "$stuckDir\1788_필드_h00m26s30.png" = "$stuckDir\1788_내정보_h00m26s04.png" }
      $clickSteps = @{   # 그림 = 눌러야 할 네모 · 다음 그림 (없으면 그 그림에 머묾)
        "$bigWindowDir\1_내정보_1908.png"             = @(44, 518, 136, 591, "$bigWindowDir\2_스킬판_1908.png")
        "$bigWindowDir\2_스킬판_1908.png"             = @(680, 152, 842, 404, "$bigWindowDir\3_광석캐기_목록_맨위_1908.png")
        "$bigWindowDir\4_광석캐기_목록_도중_1908.png" = @(1162, 946, 1807, 1059, "$bigWindowDir\5_창_운철광맥_1908.png")
        "$bigWindowDir\5_창_운철광맥_1908.png"        = @(715, 597, 881, 621)
        "$bigWindowDir\7_광석캐기_목록_맨아래_1908.png" = @(1162, 795, 1807, 909, "$bigWindowDir\21_창_백금광맥_1908.png")
        "$bigWindowDir\21_창_백금광맥_1908.png"       = @(715, 597, 881, 621)
        "$stuckDir\1788_내정보_h00m26s04.png"         = @(42, 486, 128, 555)
      }
      function Add-LifeStep { param([string]$Action) $script:lifeTrace += ((([IO.Path]::GetFileName($script:lifeShown) -split '_')[0..1] -join '_') + " $Action") }
      function Press-LifeMenuKey { param($Game) Add-LifeStep 'C'; if ($keySteps.ContainsKey($script:lifeShown)) { Open-LifePhoto $keySteps[$script:lifeShown] }; return $true }
      function Click-GamePoint {
        param($Game, [int]$ReferenceX, [int]$ReferenceY)
        $script:lastClickPerformed = $true
        $step = @($clickSteps[$script:lifeShown])
        if ($step.Count -lt 4 -or -not (Test-ClickInBox -ReferenceX $ReferenceX -ReferenceY $ReferenceY -Box $step)) { Add-LifeStep "빗나감($ReferenceX, $ReferenceY)"; return }
        Add-LifeStep '누름'
        if ($step.Count -gt 4) { Open-LifePhoto $step[4] }
      }
      function Invoke-LifeListScroll {
        param($Game, [int]$Steps)   # 진짜도 방향만 봅니다 (끄는 거리는 늘 두 줄)
        Add-LifeStep $(if ($Steps -lt 0) { '끌기' } else { '위로 끌기' })
        if ($Steps -lt 0 -and $script:lifeShown -like '*\3_광석캐기_*') { Open-LifePhoto "$bigWindowDir\4_광석캐기_목록_도중_1908.png" }
        elseif ($Steps -lt 0 -and $script:lifeShown -like '*\4_광석캐기_*') { Open-LifePhoto "$bigWindowDir\7_광석캐기_목록_맨아래_1908.png" }
        return $true
      }
      function Write-RunLog { param([string]$Message) $script:lifeReplayLog += $Message }
      function Write-LifeDiagnostics { param($Game, [string]$Context) }
      function Start-Sleep { param([int]$Milliseconds, [double]$Seconds) }
      function Get-LifeCycleDeadline { return [datetime]::MaxValue }
      function Focus-Game { param($Game) }
      function Move-CursorOutsideGame { param($Game) }
      function Confirm-LifeGameFront { param($Game) return $true }
      function Wait-LifeCaptureAlive { param($Game, $Deadline, [string]$Context) return $true }
      function Test-CaptureRecovered { param($Game) return $true }
      function Test-UserRecentlyActive { return ($null -ne $script:lifeHandsOn) }
      function Wait-UserYieldEnd {
        param($Game, [string]$Context)
        Add-LifeStep '기다림'
        if ($script:lifeHandsOn -and $Context -like '*스킬 셀*') { Open-LifePhoto $script:lifeHandsOn }
      }
      # 시작 그림 · 끝 · 한 일 · 뜻 · 손을 댄 판(누르기 앞마다 기다림. 빈 글 = 그사이 화면이 그대로, 그림 = 스킬 칸을 누르기 앞에서 그 화면으로 바뀜) · 대상(없으면 '운철 광맥')
      foreach ($case in @(
          @("$bigWindowDir\0_필드_1908.png", $true, '0_필드 C → 1_내정보 누름 → 2_스킬판 누름 → 3_광석캐기 끌기 → 4_광석캐기 누름 → 5_창 누름', "'가까운 위치 찾기' 까지 감"),
          @("$bigWindowDir\1_내정보_1908.png", $true, '1_내정보 누름 → 2_스킬판 누름 → 3_광석캐기 끌기 → 4_광석캐기 누름 → 5_창 누름', '이미 열려 있으면 C 도 닫기도 누르지 않음'),
          @("$bigWindowDir\1_내정보_1908.png", $true, '1_내정보 누름 → 2_스킬판 누름 → 3_광석캐기 끌기 → 4_광석캐기 끌기 → 7_광석캐기 누름 → 21_창 누름', "이름이 깨진 '백금 광맥' 도 이웃 줄로 찾아 제 작은 창까지 감", $null, '백금 광맥'),
          @("$stuckDir\1788_필드_h00m26s30.png", $false, '1788_필드 C → 1788_내정보 누름', "'생활 스킬' 을 누른 뒤에도 내 정보가 그대로면 스킬 칸을 누르지 않음"),
          @("$bigWindowDir\1_내정보_1908.png", $true, '1_내정보 기다림 → 1_내정보 누름 → 2_스킬판 기다림 → 2_스킬판 누름 → 3_광석캐기 끌기 → 4_광석캐기 기다림 → 4_광석캐기 누름 → 5_창 기다림 → 5_창 누름', '손을 대도 화면이 그대로면 이어 감', ''),
          @("$bigWindowDir\1_내정보_1908.png", $false, '1_내정보 기다림 → 1_내정보 누름 → 2_스킬판 기다림', '기다리는 사이 내 정보로 돌아가 있으면 스킬 칸을 누르지 않음', "$bigWindowDir\1_내정보_1908.png"))) {
        Open-LifePhoto $case[0]
        $script:lifeTrace = @(); $script:lifeReplayLog = @(); $script:lifeHandsOn = $case[4]
        $menuResult = $(try { Invoke-LifeMenuSequence -Game $Game -SkillEntry $lifeSkillMenuTable['mining'] -TargetName $(if ($case[5]) { $case[5] } else { '운철 광맥' }) } catch { "$_" })
        $traceText = $script:lifeTrace -join ' → '
        Assert (($menuResult -eq $case[1]) -and ($traceText -eq $case[2])) "큰 창 메뉴 순서 [$($case[0])] $($case[3]) (끝=$menuResult, 한 일=$traceText, 마지막 로그='$($script:lifeReplayLog[-1])')"
      }

      # ⑧-다 위 순서가 지나가지 않은 자리: 여덟 채집 칸, 다른 대상의 줄, 옆 대상의 작은 창, 작은 창 [확인]
      Open-LifePhoto "$bigWindowDir\2_스킬판_1908.png"
      $missedCells = @(foreach ($cell in @(@('daily', 323), @('wood', 501), @('mining', 680), @('herb', 858), @('wool', 1036), @('harvest', 1215), @('hoe', 1393), @('insect', 1571))) {
          $cellPoint = $lifeSkillMenuTable[$cell[0]].Cell
          if (-not (Test-ClickInBox -ReferenceX $cellPoint[0] -ReferenceY $cellPoint[1] -Box @($cell[1], 152, ($cell[1] + 162), 404))) { "$($cell[0]) $($script:lifeClickPoint)" }
        })
      Assert ($missedCells.Count -eq 0) "큰 창 스킬판에서 여덟 채집 칸을 누르는 자리가 모두 자기 카드 안 $($missedCells -join ' · ')"
      # 그림 · 대상 · 카드의 위아래 끝 · 찾은 길. 높이가 없는 줄은 그 화면에 없는 대상이라 아무 줄도 고르면 안 됩니다. 이름이 깨진 대상(은 · 백금 광맥, 노을 양)은 이웃 줄로 셈합니다 -
      # 큰 창은 줄 간격이 83 이라 90 으로만 세면 한 줄 건너 이웃에서 포기합니다. 끝의 둘은 이름을 가려(가릴 네모 · 칠할 색을 딸 점) 셈만 남긴 것입니다
      foreach ($case in @(
          @('3_광석캐기_목록_맨위', '석탄 광맥', 950, 1059, 'text'), @('3_광석캐기_목록_맨위', '운철 광맥'), @('4_광석캐기_목록_도중', '백금 광맥'),
          @('4_광석캐기_목록_도중', '은 광맥', 821, 936, 'order-strong'), @('18_광석캐기_목록_도중1', '은 광맥', 788, 903, 'order-strong'), @('6_광석캐기_창닫은뒤목록', '운철 광맥', 841, 955, 'text'),
          @('7_광석캐기_목록_맨아래', '백금 광맥', 795, 909, 'order-strong'), @('7_광석캐기_목록_맨아래', '흑철 광맥', 919, 1033, 'text'),
          @('11_나무베기_목록_맨아래', '비늘 나무', 919, 1033, 'text'), @('14_양털깎기_목록_맨아래', '노을 양', 919, 1033, 'order'),
          @('3_광석캐기_목록_맨위', '석탄 광맥', 950, 1059, 'index', @(1280, 988, 1402, 1027), @(1450, 1007)),
          @('10_나무베기_목록_도중', '어스름 나무', 694, 808, 'order-strong', @(1280, 730, 1470, 772), @(1500, 751)))) {
        Open-LifePhoto "$bigWindowDir\$($case[0])_1908.png" -HideBox $case[5] -HideColor $case[6]
        $skillOrder = @($lifeSkillMenuTable[$(switch -Wildcard ($case[0]) { '*나무베기*' { 'wood' } '*양털깎기*' { 'wool' } default { 'mining' } })].Order)
        $scan = Find-LifeTargetScan -Game $Game -TargetName $case[1] -Order $skillOrder -FreshList:($case[0] -like '*_맨위')
        $rowOk = $(if ($case.Count -eq 2) { $null -eq $scan.Y } else {
            $null -ne $scan.Y -and $scan.Source -eq $case[4] -and (Test-ClickInBox -ReferenceX $ptLifeListCenter[0] -ReferenceY $scan.Y -Box @(1162, $case[2], 1807, $case[3]))
          })
        Assert $rowOk "큰 창 목록 [$($case[0])] '$($case[1])'$(if ($case.Count -gt 5) { ' 이름을 가림' }) = $(if ($case.Count -eq 2) { '이 화면에 없음' } else { "자기 카드를 누름($($case[4]))" }) (찾은 높이=$($scan.Y), 근거=$($scan.Source))"
      }
      # 작은 창 여섯: 주인을 고른 때는 '다른 대상' 이라고 하지 않고(글자가 깨진 둘은 '모름' 이라 목록에서 고른 근거로 갑니다), 같은 스킬의 다른 대상을 고른 때는 설명으로도 제목으로도 맞다고 보지 않습니다
      foreach ($case in @(@('5_창_운철광맥', 'mining', '운철 광맥', 'unreadable'), @('21_창_백금광맥', 'mining', '백금 광맥', 'match'), @('22_창_흑철광맥', 'mining', '흑철 광맥', 'match'),
          @('12_창_비늘나무', 'wood', '비늘 나무', 'match'), @('15_창_구름털양', 'wool', '구름털 양', 'unreadable'), @('16_창_노을양', 'wool', '노을 양', 'match'))) {
        Open-LifePhoto "$bigWindowDir\$($case[0])_1908.png"
        $skillEntry = $lifeSkillMenuTable[$case[1]]
        $popupText = (Get-GameRegionOcrText -Game $Game -ReferenceX $rgLifeDetail[0] -ReferenceY $rgLifeDetail[1] -RegionWidth $rgLifeDetail[2] -RegionHeight $rgLifeDetail[3]) -replace '\s', ''
        $popupTitle = Get-LifeDetailTitleFromWords -Words @(Get-GameRegionOcrWords -Game $Game -ReferenceX $rgLifeFindLink[0] -ReferenceY $rgLifeFindLink[1] -RegionWidth $rgLifeFindLink[2] -RegionHeight $rgLifeFindLink[3])
        $popupVerdicts = @{}
        foreach ($name in $skillEntry.Order) { $popupVerdicts[$name] = Get-LifeDetailVerdict -DetailText $popupText -TargetName $name -Order @($skillEntry.Order) -SkillName $skillEntry.Name }
        $wrongOwners = @($skillEntry.Order | Where-Object { $_ -ne $case[2] -and ($popupVerdicts[$_] -eq 'match' -or (Get-LifeTitleVerdict -Title $popupTitle -TargetName $_ -Order @($skillEntry.Order)) -eq 'mine') })
        Assert ($popupVerdicts[$case[2]] -eq $case[3] -and $wrongOwners.Count -eq 0) "큰 창 작은 창 [$($case[0])] 주인 = $($popupVerdicts[$case[2]]) (기대 $($case[3])), 맞다고 본 남 = $($wrongOwners.Count) $($wrongOwners -join ' · ') (제목='$popupTitle')"
      }
      Open-LifePhoto "$bigWindowDir\5_창_운철광맥_1908.png"
      Assert (Test-ClickInBox -ReferenceX $ptLifeDetailConfirm[0] -ReferenceY $ptLifeDetailConfirm[1] -Box @(903, 944, 1004, 1008)) "큰 창 작은 창 [확인] 을 누르는 자리가 단추 안 ($($script:lifeClickPoint))"

      # ⑧-라 채집 퀘스트가 있는지 (2026-12-29): 퀘스트 줄에 번지는 밝은 띠나 눈밭 때문에 '채집 · 장소 · 탐색' 이 깨져도 목표 수('/100')나 '집' 뒤의 숫자가 읽히면 '있음' 입니다 (판정식의 진리표는 test_life_gather).
      # 정말 사라진 그림(요일 던전 소탕 · 길드 의뢰만 남음)은 '없음' 그대로여야 합니다. 상태를 읽는 함수를 통째로 돌려 창 크기 셈 · 좁은 칸 → 넓은 칸 차례 · HUD 확인까지 봅니다
      foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-LifeQuestState', 'Test-LifeQuestFragments', 'Get-LifeQuestCompactMatch', 'Get-LifeQuestConceptHits', 'Test-HomeEndEscHud')) { Invoke-Expression $definition }
      foreach ($constantName in @('$rgLifeQuestTracker', '$rgLifeQuestWide', '$rgHomeEndEsc')) { Invoke-Expression (Get-SourceAssignmentText -Path $workerPath -Name $constantName) }
      $ocrEnglishEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('en-US')))
      if (-not $ocrEnglishEngine) { $ocrEnglishEngine = $ocrKoreanEngine }   # 워커와 같은 대신
      function Test-GameForeground { param($Game) return $true }
      foreach ($questPhoto in $questPhotos) {
        Open-LifePhoto "$questDir\$($questPhoto[0])"
        $script:lifeEmptyWideStreak = 0
        $questState = Get-LifeQuestState -Game $Game
        Assert ($questState -eq $questPhoto[1]) "채집 퀘스트가 있는지 [$($questPhoto[0])] 기대=$($questPhoto[1]) (읽은 것=$questState, 좁은 칸='$($script:lifeQuestStateEvidence.Narrow)', 넓은 칸='$($script:lifeQuestStateEvidence.Wide)')"
      }

      # ⑧-마 누구의 채집인지 (2026-12-29): 위의 상태 판독이 남긴 좁은 칸의 글로, 캐던 중에 시작했을 때와 똑같이 이름을 정합니다 (판정식의 진리표는 test_life_gather)
      foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-LifeQuestOwnerText', 'Get-LifeQuestOwner', 'Get-LifeAllTargetNames', 'Get-LifeRepairedTexts')) { Invoke-Expression $definition }
      foreach ($ownerPhoto in $ownerPhotos) {
        Open-LifePhoto $ownerPhoto[0]
        $script:lifeEmptyWideStreak = 0
        $questState = Get-LifeQuestState -Game $Game
        $ownerText = Get-LifeQuestOwnerText -QuestText $script:lifeQuestStateEvidence.Narrow
        $questOwner = Get-LifeQuestOwner -QuestText $ownerText -Order (Get-LifeAllTargetNames) -TargetName $ownerPhoto[1]
        $plainOwner = Get-LifeQuestOwner -QuestText $ownerText -Order (Get-LifeAllTargetNames)
        Assert ($questState -eq 'present' -and $questOwner -ceq $ownerPhoto[2] -and $plainOwner -ceq $ownerPhoto[3]) "누구의 채집인지 [$(Split-Path -Leaf $ownerPhoto[0])] 고른 대상 '$($ownerPhoto[1])' → '$($ownerPhoto[2])', 안 알려 주면 '$($ownerPhoto[3])' (읽은 것='$questOwner' · '$plainOwner' · $questState, 좁은 칸='$($script:lifeQuestStateEvidence.Narrow)')"
      }
      $script:lifeWindowPhoto.Dispose(); $script:lifeWindowPhoto = $null
    }
  }
} finally {
  foreach ($bmp in $bitmaps.Values) { $bmp.Dispose() }
}

exit $fails
