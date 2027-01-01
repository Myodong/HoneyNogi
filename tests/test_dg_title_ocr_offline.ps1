# 던전 옵션 제목 배율 사다리(s3→s4→s5)의 오프라인 OCR 재현 검증 (2026-08-11/12 실사고 2건)
# 본체: mabinogi_run_once.ps1 Read-DgTitleText - 좁은 s3 → 넓은 s3→s4→s5, '구역' 채택 게이트.
# 사고: 타 PC 1908x1076 창에서 구역 2-1 전환이 실제 성공했는데(캡처 제목 '룬다 2층 1구역')
#   확인 재판독 8회 전부 실패('훈다0') → exit 4. 캡처 재현: 좁은 s3 '훈다0' / 넓은 s3
#   '로다2증1구°'('역' 깨짐) / 넓은 s4 '로다2증1구역'(정상) → s4 사다리가 수정.
# 이 테스트는 그 오류 캡처를 워커와 같은 경로(비율 크롭 → 기준크기×배율 확대 → ko OCR)로
# 재생해 "사다리 끝(s4)이 목표 스테이지 매치까지 통과"를 고정합니다. 중간 판독(s3)의 정확한
# 깨짐 문자열은 OCR 엔진 업데이트로 변할 수 있어 단언하지 않고 출력만 남깁니다.
# 캡처 폴더가 없는 PC(부분 클론 등)에서는 건너뜁니다 (스킵 = 실패 아님).
$ErrorActionPreference = 'Stop'
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
$capturePath = Join-Path $projectRoot '던전이미지\던전\20260811_구역전환확인실패_1908창_옵션화면.png'
if (-not (Test-Path -LiteralPath $capturePath)) {
  "SKIP 실측 캡처가 없어 오프라인 OCR 재현을 건너뜁니다: $capturePath"
  exit 0
}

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
if (-not $ocrKoreanEngine) {
  'SKIP 한국어 OCR 엔진을 만들 수 없어 건너뜁니다 (ko 언어 팩 없음)'
  exit 0
}

. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath `
    -Names @('Invoke-OcrOnBitmap', 'Await-WinRt', 'Test-CustomTitleStageMatch', 'Read-DgTitleText', 'Get-DgStageEnterButtonText', 'Get-DgDungeonIdFromTitle')) {
  Invoke-Expression $definition
}
# 영역 변수는 사본을 박지 않고 소스 대입식을 그대로 실행해 캡처합니다 (배선 원칙)
function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }
$config = $null
$sourceAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
foreach ($regionName in @('rgDgTitle', 'rgDgEnterBtn', 'dgNamePatterns')) {   # dgNamePatterns = 제목 조각 → 던전 ID 표 (2026-11-27 '문다' 캡처 블록이 씀)
  $regionAssign = $sourceAst.Find({
      param($node)
      ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and
      ($node.Left.Extent.Text -eq ('$' + $regionName))
    }, $true)
  if (-not $regionAssign) { "FAIL 본체에서 `$$regionName 정의를 찾지 못했습니다"; exit 1 }
  Invoke-Expression $regionAssign.Extent.Text
}

function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -eq "$Expect") { "OK   {0}: {1}" -f $Name, $Actual }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $Actual, $Expect; $script:fails++ }
}

# ── 워커 Get-GameRegionCapture 의 오프라인 등가: 창 비율 크롭 → 기준크기×배율 확대 → OCR ──
# (캡처는 1908x1076 창 전체 = GetWindowRect 영역. 기준 좌표계 1272x717 비율 환산 동일)
$referenceWidth = 1272; $referenceHeight = 717
$sourceBitmap = [System.Drawing.Bitmap]::FromFile($capturePath)
function Get-CaptureRegionText {
  param([int]$RefX, [int]$RefY, [int]$RefW, [int]$RefH, [int]$Scale, [bool]$Binary = $false)
  $imageW = $script:sourceBitmap.Width; $imageH = $script:sourceBitmap.Height
  $cropLeft = [int][Math]::Round($RefX * $imageW / $script:referenceWidth)
  $cropTop = [int][Math]::Round($RefY * $imageH / $script:referenceHeight)
  $cropW = [Math]::Max(1, [int][Math]::Round($RefW * $imageW / $script:referenceWidth))
  $cropH = [Math]::Max(1, [int][Math]::Round($RefH * $imageH / $script:referenceHeight))
  $crop = New-Object System.Drawing.Bitmap $cropW, $cropH
  $scaled = New-Object System.Drawing.Bitmap ($RefW * $Scale), ($RefH * $Scale)
  try {
    $cropGraphics = [System.Drawing.Graphics]::FromImage($crop)
    try {
      $cropGraphics.DrawImage($script:sourceBitmap, (New-Object System.Drawing.Rectangle(0, 0, $cropW, $cropH)),
        (New-Object System.Drawing.Rectangle($cropLeft, $cropTop, $cropW, $cropH)), [System.Drawing.GraphicsUnit]::Pixel)
    } finally { $cropGraphics.Dispose() }
    if ($Binary) {
      # 워커 Get-GameRegionCapture 의 -BinaryWhiteText 등가 (임계 175 + NearestNeighbor)
      for ($binY = 0; $binY -lt $cropH; $binY++) {
        for ($binX = 0; $binX -lt $cropW; $binX++) {
          $binColor = $crop.GetPixel($binX, $binY)
          if ($binColor.R -gt 175 -and $binColor.G -gt 175 -and $binColor.B -gt 175) {
            $crop.SetPixel($binX, $binY, [System.Drawing.Color]::Black)
          } else {
            $crop.SetPixel($binX, $binY, [System.Drawing.Color]::White)
          }
        }
      }
    }
    $scaledGraphics = [System.Drawing.Graphics]::FromImage($scaled)
    try {
      $scaledGraphics.InterpolationMode = $(if ($Binary) { [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor }
        else { [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic })
      $scaledGraphics.DrawImage($crop, (New-Object System.Drawing.Rectangle(0, 0, ($RefW * $Scale), ($RefH * $Scale))),
        (New-Object System.Drawing.Rectangle(0, 0, $cropW, $cropH)), [System.Drawing.GraphicsUnit]::Pixel)
    } finally { $scaledGraphics.Dispose() }
    return (([string](Invoke-OcrOnBitmap -Bitmap $scaled -Engine $ocrKoreanEngine).Text) -replace '\s', '')
  } finally {
    $crop.Dispose(); $scaled.Dispose()
  }
}

# 워커 Get-GameRegionOcrText 를 캡처 판독으로 대체 - **실제 Read-DgTitleText 를 그대로 실행**해
# 사다리 재구현 사본이 아니라 배포될 함수의 영역/배율/채택 순서를 검증합니다 (교차 리뷰 반영:
# 사본 사다리는 워커의 -Scale 배선이 고정값으로 퇴행해도 통과해 버림)
$script:binReadCount = 0      # 이진화 판독 호출 계수 (게이트 계약 검증용)
$script:forceTitleBlank = $false   # 일반(비이진화) '제목 영역' 판독만 강제 실패시키는 스위치
function Get-GameRegionOcrText {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale, $Engine, [switch]$BinaryWhiteText)
  if ($BinaryWhiteText) { $script:binReadCount++ }
  # 이진화-단 동적 가드용: 제목 영역(좁/넓 모두 원점이 rgDgTitle)의 비이진화 판독만 비웁니다.
  # 진입 버튼 판독(게이트)은 실제 OCR 유지 - 전부 비우면 '입장하기' 게이트가 닫혀
  # 이진화 단 자체가 실행되지 않습니다 (교차 리뷰 지적).
  if ($script:forceTitleBlank -and -not $BinaryWhiteText -and
      $ReferenceX -eq $rgDgTitle[0] -and $ReferenceY -eq $rgDgTitle[1]) {
    return ''
  }
  return (Get-CaptureRegionText -RefX $ReferenceX -RefY $ReferenceY -RefW $RegionWidth -RefH $RegionHeight -Scale $Scale -Binary ([bool]$BinaryWhiteText))
}

try {
  # 제목 영역은 config ocrRegions.dgTitle(30,45,250,55) + 확장 폭 420 (워커 Read-DgTitleText 동일)
  $narrowS3 = Get-CaptureRegionText -RefX $rgDgTitle[0] -RefY $rgDgTitle[1] -RefW $rgDgTitle[2] -RefH $rgDgTitle[3] -Scale 3
  $wideS3 = Get-CaptureRegionText -RefX $rgDgTitle[0] -RefY $rgDgTitle[1] -RefW 420 -RefH $rgDgTitle[3] -Scale 3
  $wideS4 = Get-CaptureRegionText -RefX $rgDgTitle[0] -RefY $rgDgTitle[1] -RefW 420 -RefH $rgDgTitle[3] -Scale 4
  "정보: 좁은 s3='$narrowS3' / 넓은 s3='$wideS3' / 넓은 s4='$wideS4' (실측 당시 '훈다0'/'로다2증1구°'/'로다2증1구역')"

  # 배포될 함수 본체를 캡처 위에서 실행 (사다리 순서·배율 배선 그대로)
  $ladderText = Read-DgTitleText -Game $null
  Assert-Case '사다리 결과에 구역 생존(수정 전에는 8회 전부 소실)' ($ladderText.Contains('구역')) $true
  Assert-Case '사다리 결과가 목표 2-1 과 매치(전환 확인 통과)' `
    (Test-CustomTitleStageMatch -TitleText $ladderText -Stage '2-1') 'match'
  # 사다리 마지막 단(s4)은 단독으로도 매치해야 합니다 - s3 판독이 엔진 업데이트로 살아나
  # 앞 단에서 채택되더라도, 이 사고를 실제로 고친 s4 단의 효력은 따로 고정합니다.
  Assert-Case '넓은 s4 단독 매치(이 사고를 고친 단)' `
    (Test-CustomTitleStageMatch -TitleText $wideS4 -Stage '2-1') 'match'
} finally {
  $sourceBitmap.Dispose()
}

# ── 2026-08-12 23:55 실사고 캡처 (심층 페카고분 - '다시 하기' 복귀 대기 40초 초과 → 오류 →
#    재시작 회차 선택 화면 오판 정지): 옵션 화면이 열려 있는데 제목이 '패가고분=石'.
#    재현: 좁 s3 '패가고분=石' / 넓 s3·s4 '구역' 소실 / **넓 s5 '제고분심증2증1구역' 복구**.
#    어제 룬다 캡처는 s4 성공·s5 실패로 반대 - 사다리 순회(3→4→5)가 두 캡처를 모두 살린다.
$deepCapturePath = Join-Path $projectRoot '던전이미지\심층던전\20260812_페카고분심층_다시하기복귀실패_1908창.png'
if (-not (Test-Path -LiteralPath $deepCapturePath)) {
  "SKIP 심층 실측 캡처가 없어 두 번째 재현을 건너뜁니다: $deepCapturePath"
} else {
  $sourceBitmap = [System.Drawing.Bitmap]::FromFile($deepCapturePath)
  try {
    $deepNarrow3 = Get-CaptureRegionText -RefX $rgDgTitle[0] -RefY $rgDgTitle[1] -RefW $rgDgTitle[2] -RefH $rgDgTitle[3] -Scale 3
    $deepWide4 = Get-CaptureRegionText -RefX $rgDgTitle[0] -RefY $rgDgTitle[1] -RefW 420 -RefH $rgDgTitle[3] -Scale 4
    $deepWide5 = Get-CaptureRegionText -RefX $rgDgTitle[0] -RefY $rgDgTitle[1] -RefW 420 -RefH $rgDgTitle[3] -Scale 5
    "정보(심층): 좁 s3='$deepNarrow3' / 넓 s4='$deepWide4' / 넓 s5='$deepWide5' (실측 당시 '패가고분=石'/'패가고분=石石丁曰'/'제고분심증2증1구역')"
    $script:binReadCount = 0
    $deepLadderText = Read-DgTitleText -Game $null
    Assert-Case '심층 캡처: 사다리 결과에 구역 생존(수정 전에는 40초 전멸)' ($deepLadderText.Contains('구역')) $true
    Assert-Case '심층 캡처: 목표 2-1 과 매치(복귀 확인 통과)' `
      (Test-CustomTitleStageMatch -TitleText $deepLadderText -Stage '2-1') 'match'
    Assert-Case '심층 캡처: 일반 사다리가 채택하면 이진화 비용 0회 (게이트/순서 계약)' $script:binReadCount 0
  } finally {
    $sourceBitmap.Dispose()
  }
}

# ── 2026-08-13 02시 실사고 캡처 (당시: 제목이 일반 판독 전 배율 사망 - 이진화 단이 유일한
#    생환 경로였음). v9 제목 영역 상단 확장(45→34) 후에는 **일반 단이 곧장 살린다**
#    ('페카고분심층2층2구역' - 상단 45가 구역 숫자 윗부분을 잘라 온 것이 전 배율 사망의
#    기여 원인이었다는 방증). 그래서 이 캡처로 두 계약을 나눠 고정한다:
#    ③-1 새 영역에서 일반 사다리가 살림 + 조기 종료라 이진화 비용 0회
#    ③-2 일반 판독 전멸 상황(제목 영역 비이진화 판독 강제 '')에서 이진화 단이 홀로 생환 -
#        '입장하기' 게이트와 이진화 배선의 동적 가드 (단을 빼면 이 단언이 실패)
$binCapturePath = Join-Path $projectRoot '던전이미지\심층던전\20260813_제목전배율사망_1908창_심층옵션.png'
if (-not (Test-Path -LiteralPath $binCapturePath)) {
  "SKIP 전배율 사망 캡처가 없어 이진화 단 재현을 건너뜁니다: $binCapturePath"
} else {
  $sourceBitmap = [System.Drawing.Bitmap]::FromFile($binCapturePath)
  try {
    $script:binReadCount = 0
    $binLadderText = Read-DgTitleText -Game $null
    "정보(이진화 ③-1): 사다리 결과='$binLadderText' (구영역 실측 당시 binS5 '페,江분심증2증2구역')"
    Assert-Case '전배율 사망 캡처: v9 영역에서 일반 사다리가 구역을 생환시킴' ($binLadderText.Contains('구역')) $true
    Assert-Case '전배율 사망 캡처: 화면 스테이지 2-2 매치' `
      (Test-CustomTitleStageMatch -TitleText $binLadderText -Stage '2-2') 'match'
    Assert-Case '전배율 사망 캡처: 일반 단 채택 시 이진화 비용 0회 (조기 종료 계약)' $script:binReadCount 0
    # ③-2 강제 전멸 → 이진화 단독 생환
    $script:forceTitleBlank = $true
    try {
      $script:binReadCount = 0
      $forcedLadderText = Read-DgTitleText -Game $null
      "정보(이진화 ③-2): 강제 전멸 사다리 결과='$forcedLadderText' (binReads=$script:binReadCount)"
      Assert-Case '강제 전멸: 이진화 단이 구역을 생환시킴 (단 제거 시 실패)' ($forcedLadderText.Contains('구역')) $true
      Assert-Case '강제 전멸: 화면 스테이지 2-2 매치' `
        (Test-CustomTitleStageMatch -TitleText $forcedLadderText -Stage '2-2') 'match'
      Assert-Case '강제 전멸: 이진화 판독이 실제로 발생 (게이트 통과 배선)' ($script:binReadCount -ge 1) $true
    } finally {
      $script:forceTitleBlank = $false
    }
  } finally {
    $sourceBitmap.Dispose()
  }
}

# ── 2026-08-13 11:00 실사고 캡처 (네이티브 1908 창의 선택 화면 난이도 알약 이탈):
#    모니터 배율 100% PC에서 창을 물리 1908x1076으로 리사이즈하면(제목줄 31px) 선택 화면
#    상단 UI가 순비율 위치보다 위에 놓여 알약 행이 y163에 옴 - 구영역(30,165,200,50)은
#    전 배율(4/3/5/2) 단어 0개로 3연속 정지. v8에서 위로 20 확장(30,145,200,70).
#    실제 Find-DgDifficultyPoint 사다리를 캡처 위에서 실행해 "구영역 REJECT / 신영역 PICK"
#    양쪽을 고정합니다 (신영역은 소스 대입식 캡처 - 영역을 되돌리면 이 단언이 실패).
$pillCapturePath = Join-Path $projectRoot '던전이미지\던전\20260813_난이도알약이탈_네이티브1908_선택화면.png'
if (-not (Test-Path -LiteralPath $pillCapturePath)) {
  "SKIP 난이도 알약 이탈 캡처가 없어 네 번째 재현을 건너뜁니다: $pillCapturePath"
} else {
  foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath `
      -Names @('Select-DgDifficultyWord', 'Find-DgDifficultyPoint')) {
    Invoke-Expression $definition
  }
  $regionAssign = $sourceAst.Find({
      param($node)
      ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and
      ($node.Left.Extent.Text -eq '$rgDgDifficulty')
    }, $true)
  if (-not $regionAssign) { 'FAIL 본체에서 $rgDgDifficulty 정의를 찾지 못했습니다'; $fails++ }
  else {
    Invoke-Expression $regionAssign.Extent.Text
    # Find-DgDifficultyPoint 의 게임 의존 3함수를 캡처 재생/항등으로 대체
    function Get-GameRegionOcrWords {
      param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale, $Engine)
      $imageW = $script:sourceBitmap.Width; $imageH = $script:sourceBitmap.Height
      $cropLeft = [int][Math]::Round($ReferenceX * $imageW / $script:referenceWidth)
      $cropTop = [int][Math]::Round($ReferenceY * $imageH / $script:referenceHeight)
      $cropW = [Math]::Max(1, [int][Math]::Round($RegionWidth * $imageW / $script:referenceWidth))
      $cropH = [Math]::Max(1, [int][Math]::Round($RegionHeight * $imageH / $script:referenceHeight))
      $crop = New-Object System.Drawing.Bitmap $cropW, $cropH
      $scaled = New-Object System.Drawing.Bitmap ($RegionWidth * $Scale), ($RegionHeight * $Scale)
      try {
        $cropGraphics = [System.Drawing.Graphics]::FromImage($crop)
        try {
          $cropGraphics.DrawImage($script:sourceBitmap, (New-Object System.Drawing.Rectangle(0, 0, $cropW, $cropH)),
            (New-Object System.Drawing.Rectangle($cropLeft, $cropTop, $cropW, $cropH)), [System.Drawing.GraphicsUnit]::Pixel)
        } finally { $cropGraphics.Dispose() }
        $scaledGraphics = [System.Drawing.Graphics]::FromImage($scaled)
        try {
          $scaledGraphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
          $scaledGraphics.DrawImage($crop, (New-Object System.Drawing.Rectangle(0, 0, ($RegionWidth * $Scale), ($RegionHeight * $Scale))),
            (New-Object System.Drawing.Rectangle(0, 0, $cropW, $cropH)), [System.Drawing.GraphicsUnit]::Pixel)
        } finally { $scaledGraphics.Dispose() }
        $ocrResult = Invoke-OcrOnBitmap -Bitmap $scaled -Engine $ocrKoreanEngine
        $regionWords = @()
        foreach ($ocrLine in $ocrResult.Lines) {
          foreach ($ocrWord in $ocrLine.Words) {
            $regionWords += , @{
              Text = ($ocrWord.Text -replace '\s', '')
              X = $ReferenceX + [int][Math]::Round(($ocrWord.BoundingRect.X + $ocrWord.BoundingRect.Width / 2) / $Scale)
              Y = $ReferenceY + [int][Math]::Round(($ocrWord.BoundingRect.Y + $ocrWord.BoundingRect.Height / 2) / $Scale)
            }
          }
        }
        return $regionWords
      } finally { $crop.Dispose(); $scaled.Dispose() }
    }
    function Wait-GameUncoveredForRead { param($Game) return $false }   # 여기서는 안 가려진 게임만 - 가려진 때는 test_cover_read_entry
    function Get-ScaledScreenPoint { param($Game, [int]$ReferenceX, [int]$ReferenceY) return @{ X = $ReferenceX; Y = $ReferenceY } }
    $sourceBitmap = [System.Drawing.Bitmap]::FromFile($pillCapturePath)
    try {
      $oldRegionPick = Find-DgDifficultyPoint -Game $null -Region @(30, 165, 200, 50) -Label '어려움' -HardX 140
      Assert-Case '알약 이탈 캡처: 구영역(165~215)은 전 배율 판독 실패 (사고 재현)' ($null -eq $oldRegionPick) $true
      $newRegionPick = Find-DgDifficultyPoint -Game $null -Region $rgDgDifficulty -Label '어려움' -HardX 140
      Assert-Case '알약 이탈 캡처: 소스 영역(v8 확장)이 어려움을 채택' ($null -ne $newRegionPick) $true
      if ($newRegionPick) {
        # 실측 채택 좌표 (127,163) - OCR 흔들림 허용 폭은 알약 크기(폭 ~55, 높이 ~40) 이내
        Assert-Case '알약 이탈 캡처: 채택 x가 알약 위 (127±10)' ([Math]::Abs([int]$newRegionPick.X - 127) -le 10) $true
        Assert-Case '알약 이탈 캡처: 채택 y가 알약 위 (163±8)' ([Math]::Abs([int]$newRegionPick.Y - 163) -le 8) $true
      }
    } finally {
      $sourceBitmap.Dispose()
    }
  }
}

# ── 2026-08-13 11:53 실사고 캡처 (네이티브 1908 옵션 화면 - 구역 2-2 전환이 실제 성공했는데
#    구영역(상단 45)이 크게 그려지는 구역 숫자 윗부분(글자 상단 ref 42)을 잘라 확인 8회 전멸
#    → fail-closed 정지). v9 영역(상단 34)의 존재 이유 - 영역을 되돌리면 아래 단언이 실패.
$tailCapturePath = Join-Path $projectRoot '던전이미지\던전\20260813_제목꼬리소실_네이티브1908_옵션2층2구역.png'
if (-not (Test-Path -LiteralPath $tailCapturePath)) {
  "SKIP 제목 꼬리 소실 캡처가 없어 다섯 번째 재현을 건너뜁니다: $tailCapturePath"
} else {
  foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-DgDungeonIdFromTitle')) {
    Invoke-Expression $definition
  }
  $patternsAssign = $sourceAst.FindAll({
      param($node)
      ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and
      ($node.Left.Extent.Text -eq '$dgNamePatterns')
    }, $true) | Select-Object -First 1
  if (-not $patternsAssign) { 'FAIL 본체에서 $dgNamePatterns 정의를 찾지 못했습니다'; $fails++ }
  else {
    Invoke-Expression $patternsAssign.Extent.Text
    $sourceBitmap = [System.Drawing.Bitmap]::FromFile($tailCapturePath)
    try {
      $tailLadderText = Read-DgTitleText -Game $null
      "정보(꼬리 소실): 사다리 결과='$tailLadderText' (구영역 실측 당시 전 단 '메카고분' - 구역 없음)"
      Assert-Case '꼬리 소실 캡처: v9 영역에서 구역 꼬리 생환 (구영역은 8회 전멸)' ($tailLadderText.Contains('구역')) $true
      Assert-Case '꼬리 소실 캡처: 화면 스테이지 2-2 매치 (전환 확인 통과)' `
        (Test-CustomTitleStageMatch -TitleText $tailLadderText -Stage '2-2') 'match'
      Assert-Case '꼬리 소실 캡처: 던전 ID 페카고분 확정 (실측 이형 등록 포함)' `
        ([string](Get-DgDungeonIdFromTitle -TitleText $tailLadderText)) '페카고분'
    } finally {
      $sourceBitmap.Dispose()
    }
  }
}

# ── 2026-08-13 13:03 실사고 (네이티브 1908 카드 버튼 이탈): 소탕 해제가 필요한데 카드 버튼이
#    구영역(상단 292/493) 밖(실측 소탕 (427,280)/루팅 (415,466))이라 6회전 '(판독 없음)' 정지.
#    v10 = 4영역 상단 확장 + 클릭 자기앵커. 같은 11:53 캡처(두 카드 '선택됨')로
#    "신영역 × Set-DgToggleCard 배율 사다리(5,3,4) → 선택됨 단어 + 실측 위치" 를 고정합니다.
#    단어 y가 구 고정 클릭점(313/517)과 20px 이상 떨어져 있음까지 단언 - 고정점 클릭이
#    버튼을 빗나가는 기하라는 사고 근거의 회귀 가드 (영역/사다리를 되돌리면 실패).
if (-not (Test-Path -LiteralPath $tailCapturePath)) {
  "SKIP 제목 꼬리 소실 캡처가 없어 카드 버튼 재현을 건너뜁니다: $tailCapturePath"
} elseif (-not (Get-Command Get-GameRegionOcrWords -ErrorAction SilentlyContinue)) {
  # 단어 판독 스텁은 네 번째 케이스(알약 이탈) 블록에서 정의됩니다 - 그 캡처가 없어 스킵된
  # 부분 클론 환경에서는 이 케이스도 함께 건너뜁니다 (스킵 = 실패 아님)
  'SKIP 단어 판독 스텁이 없어(네 번째 케이스 스킵) 카드 버튼 재현을 건너뜁니다'
} else {
  foreach ($regionName in @('rgDgCoinButton', 'rgDgCoinButtonAlt', 'rgDgLootButton', 'rgDgLootButtonAlt')) {
    $regionAssign = $sourceAst.FindAll({
        param($node)
        ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and
        ($node.Left.Extent.Text -eq ('$' + $regionName))
      }, $true) | Select-Object -First 1
    if (-not $regionAssign) { "FAIL 본체에서 `$$regionName 정의를 찾지 못했습니다"; $fails++ }
    else { Invoke-Expression $regionAssign.Extent.Text }
  }
  function Get-CardWordFromCapture {
    # Set-DgToggleCard 1회전 등가: 배율 5,3,4 × (주 → 보조) 순회, 선택됨 계열 단어 첫 매치
    param([int[][]]$Regions)
    foreach ($cardScale in 5, 3, 4) {
      foreach ($cardRegion in $Regions) {
        $cardWords = @(Get-GameRegionOcrWords -Game $null -ReferenceX $cardRegion[0] -ReferenceY $cardRegion[1] `
          -RegionWidth $cardRegion[2] -RegionHeight $cardRegion[3] -Scale $cardScale -Engine $ocrKoreanEngine)
        foreach ($cardWord in $cardWords) {
          $wordText = [string]$cardWord.Text
          if ($wordText.Contains('됨') -or $wordText.Contains('선택') -or $wordText.Contains('선태')) {
            return $cardWord
          }
        }
      }
    }
    return $null
  }
  $sourceBitmap = [System.Drawing.Bitmap]::FromFile($tailCapturePath)
  try {
    $coinWord = Get-CardWordFromCapture -Regions @($rgDgCoinButton, $rgDgCoinButtonAlt)
    Assert-Case '카드 버튼 캡처: 소탕 선택됨 단어 검출 (구영역은 판독 없음)' ($null -ne $coinWord) $true
    if ($coinWord) {
      Assert-Case '카드 버튼 캡처: 소탕 단어 위치 (427,280)±12' `
        (([Math]::Abs([int]$coinWord.X - 427) -le 12) -and ([Math]::Abs([int]$coinWord.Y - 280) -le 12)) $true
      Assert-Case '카드 버튼 캡처: 소탕 단어가 구 고정 클릭점(y313)과 다른 행' `
        ([Math]::Abs([int]$coinWord.Y - 313) -gt 20) $true
    }
    $lootWord = Get-CardWordFromCapture -Regions @($rgDgLootButton, $rgDgLootButtonAlt)
    Assert-Case '카드 버튼 캡처: 루팅 선택됨 단어 검출 (구영역은 판독 없음)' ($null -ne $lootWord) $true
    if ($lootWord) {
      Assert-Case '카드 버튼 캡처: 루팅 단어 위치 (415,466)±12' `
        (([Math]::Abs([int]$lootWord.X - 415) -le 12) -and ([Math]::Abs([int]$lootWord.Y - 466) -le 12)) $true
      Assert-Case '카드 버튼 캡처: 루팅 단어가 구 고정 클릭점(y517)과 다른 행' `
        ([Math]::Abs([int]$lootWord.Y - 517) -gt 20) $true
    }
  } finally {
    $sourceBitmap.Dispose()
  }
}

# ── 2026-08-13 19:15 실사고 (우연한 만남 토글 자기앵커): 고정점 (1183,415)가 네이티브
#    1908에서 토글 밖(실측 초록 중심 (1136,443)). 같은 11:53 옵션 캡처(토글 켜짐)로
#    "라벨 판독 → Select-DgChanceToggleAnchor → 유도 좌표가 실측 초록 상자 안"을 고정합니다.
if (-not (Test-Path -LiteralPath $tailCapturePath)) {
  "SKIP 캡처가 없어 토글 앵커 재현을 건너뜁니다: $tailCapturePath"
} elseif (-not (Get-Command Get-GameRegionOcrWords -ErrorAction SilentlyContinue)) {
  'SKIP 단어 판독 스텁이 없어(네 번째 케이스 스킵) 토글 앵커 재현을 건너뜁니다'
} else {
  foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Select-DgChanceToggleAnchor', 'Find-DgChanceTogglePoint')) {
    Invoke-Expression $definition
  }
  $sourceBitmap = [System.Drawing.Bitmap]::FromFile($tailCapturePath)
  try {
    $togglePoint = Find-DgChanceTogglePoint -Game $null
    Assert-Case '토글 앵커 캡처: 라벨에서 좌표 유도 성공' ($null -ne $togglePoint) $true
    if ($togglePoint) {
      # 실측 초록 상자 (x 1117..1155, y 433..453) 안이어야 프로브/클릭이 토글 위에 꽂힘.
      # 구 고정점 (1183,415)는 이 상자 밖 - 앵커가 고정점으로 퇴행하면 실패.
      Assert-Case '토글 앵커 캡처: 유도 좌표가 실측 초록 상자 안 (1117..1155, 433..453)' `
        (([int]$togglePoint.X -ge 1117) -and ([int]$togglePoint.X -le 1155) -and
         ([int]$togglePoint.Y -ge 433) -and ([int]$togglePoint.Y -le 453)) $true
    }
  } finally {
    $sourceBitmap.Dispose()
  }
}

# ── 2026-08-13 23:31 실사고 (사냥터 첫 화면 - 네이티브 1908): 난이도 알약 글자가 판독 영역
#    상단(100)에 잘려 탐색 3배율 전멸 → 기존 '현재 난이도로 진행' 계약이 **어려움 요청을
#    일반 판으로** 돌림(사용자 확인). 같은 화면에서 더블 루팅 '도전'도 상단(490) 잘림으로
#    '(판독 없음)'. v13 = 두 영역 위로 확장 + 난이도 미탐색을 fail-closed 정지로 격상.
#    은동전 카드는 같은 캡처에서 판독 성공 → 무변경(규칙 8)이며 그 사실도 함께 고정합니다.
$huntCapturePath = Join-Path $projectRoot '던전이미지\사냥터\20260813_사냥터첫화면_네이티브1908_창백한산.png'
if (-not (Test-Path -LiteralPath $huntCapturePath)) {
  "SKIP 사냥터 첫 화면 캡처가 없어 재현을 건너뜁니다: $huntCapturePath"
} elseif (-not (Get-Command Get-GameRegionOcrWords -ErrorAction SilentlyContinue)) {
  'SKIP 단어 판독 스텁이 없어 사냥터 재현을 건너뜁니다'
} else {
  foreach ($regionName in @('rgHtDifficulty', 'rgHtLootButton', 'rgHtLootButtonAlt', 'rgHtCardButton', 'rgHtCardButtonAlt')) {
    $regionAssign = $sourceAst.FindAll({
        param($node)
        ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and
        ($node.Left.Extent.Text -eq ('$' + $regionName))
      }, $true) | Select-Object -First 1
    if (-not $regionAssign) { "FAIL 본체에서 `$$regionName 정의를 찾지 못했습니다"; $fails++ }
    else { Invoke-Expression $regionAssign.Extent.Text }
  }
  function Find-HuntWord {
    # 영역 목록 × 배율 사다리에서 조건에 맞는 첫 단어 (호출부 계약 등가)
    param([int[][]]$Regions, [int[]]$Scales, [scriptblock]$Match)
    foreach ($huntScale in $Scales) {
      foreach ($huntRegion in $Regions) {
        $huntWords = @(Get-GameRegionOcrWords -Game $null -ReferenceX $huntRegion[0] -ReferenceY $huntRegion[1] `
          -RegionWidth $huntRegion[2] -RegionHeight $huntRegion[3] -Scale $huntScale -Engine $ocrKoreanEngine)
        foreach ($huntWord in $huntWords) {
          if (& $Match ([string]$huntWord.Text)) { return $huntWord }
        }
      }
    }
    return $null
  }
  $sourceBitmap = [System.Drawing.Bitmap]::FromFile($huntCapturePath)
  try {
    $isHard = { param($t) $t -eq '어려움' }
    $isCard = { param($t) $t.Contains('됨') -or $t.Contains('선택') -or $t.Contains('선태') -or $t -eq '도전' }
    # 난이도: 구영역 실패(사고 재현) → 소스 영역 성공
    $oldDiff = Find-HuntWord -Regions @(, @(560, 100, 330, 45)) -Scales @(4) -Match $isHard
    Assert-Case '사냥터 캡처: 구 난이도 영역은 어려움 탐색 실패 (오난이도 판 사고 재현)' ($null -eq $oldDiff) $true
    $newDiff = Find-HuntWord -Regions @(, $rgHtDifficulty) -Scales @(4) -Match $isHard
    Assert-Case '사냥터 캡처: v13 난이도 영역이 어려움 탐색 성공' ($null -ne $newDiff) $true
    if ($newDiff) {
      Assert-Case '사냥터 캡처: 어려움 위치 (713,102)±10' `
        (([Math]::Abs([int]$newDiff.X - 713) -le 10) -and ([Math]::Abs([int]$newDiff.Y - 102) -le 10)) $true
    }
    # 더블 루팅: 구영역 '(판독 없음)' → 소스 영역 '도전'
    $oldLoot = Find-HuntWord -Regions @(@(388, 490, 130, 82), @(388, 489, 205, 86)) -Scales @(5, 3, 4) -Match $isCard
    Assert-Case '사냥터 캡처: 구 루팅 영역은 판독 없음 (사고 재현)' ($null -eq $oldLoot) $true
    $newLoot = Find-HuntWord -Regions @($rgHtLootButton, $rgHtLootButtonAlt) -Scales @(5, 3, 4) -Match $isCard
    Assert-Case '사냥터 캡처: v13 루팅 영역이 도전 판독' (($null -ne $newLoot) -and ([string]$newLoot.Text -eq '도전')) $true
    # 은동전 카드는 무변경으로 계속 판독돼야 함 (규칙 8 - 관측된 것만 고침)
    $coinCard = Find-HuntWord -Regions @($rgHtCardButton, $rgHtCardButtonAlt) -Scales @(5, 3, 4) -Match $isCard
    Assert-Case '사냥터 캡처: 은동전 카드는 현행 영역으로 계속 판독 (무변경 근거)' ($null -ne $coinCard) $true
  } finally {
    $sourceBitmap.Dispose()
  }
}

# ── 2026-12-23 시즌3 사냥터 첫 화면 그림 18장 (개발 PC 1272x717 · 배율 150%): 새 사냥터 '거인의 무덤' 11장 · '매우 어려움' 이 새로 생긴 '창백한 산' 7장.
#    고친 것은 없고, 지금 코드로 되던 것을 지키는 행입니다. 사냥터 흐름(Invoke-HuntingGroundCycle)의 판독 문장을 원문 그대로 꺼내 그림 위에서 돌립니다 -
#    첫 화면 → 난이도 글자와 골라진 색 → 은동전 · 더블 루팅 카드 → 입장 단추 숫자 → 입장 뒤 기다리는 조건(첫 화면에서는 거짓이어야 함).
#    누르는 문장도 그대로 돌려, 누르려 한 자리가 그림에서 잰 그 단추 안인지 봅니다 (자리 값만 보면 두 단추가 뒤바뀌거나 문장이 다른 값을 넘겨도 지나감 - 12-24 리뷰에서 확인).
#    카드 · 숫자 판독과 '파티 찾기' 자리는 던전과 함께 씁니다. 던전 쪽을 고치다 사냥터가 달라지면 여기서 걸립니다.
#    '-' 는 보지 않는 칸입니다: 안내 글이 난이도를 덮은 그림의 난이도 · 임무 목록을 내려 다른 임무 카드가 그 자리에 온 그림의 카드 둘
$huntSeasonDir = Join-Path $projectRoot '던전이미지\사냥터'
if (-not (Test-Path -LiteralPath $huntSeasonDir)) {
  "SKIP 사냥터 그림 폴더가 없어 시즌3 첫 화면 재생을 건너뜁니다: $huntSeasonDir"
} else {
  # 자식 스코프에서 돌립니다 - 여기서 정의하는 판독 함수와 대역이 아래 블록에 남지 않습니다
  & {
    $huntTwo = '일반/어려움'; $huntThree = '일반/어려움/매우 어려움'
    $huntRows = @(
      @{ Name = '거인의무덤_첫화면_일반_소탕안함';                    Has = $huntTwo;   Picked = '일반';        Coin = '도전';   Loot = '도전';   Cost = '없음' }
      @{ Name = '거인의무덤_첫화면_어려움_소탕안함';                  Has = $huntTwo;   Picked = '어려움';      Coin = '도전';   Loot = '도전';   Cost = '없음' }
      @{ Name = '거인의무덤_첫화면_일반_소탕선택_은동전부족';         Has = $huntTwo;   Picked = '일반';        Coin = '선택됨'; Loot = '도전';   Cost = '10' }
      @{ Name = '거인의무덤_첫화면_일반_소탕선택_추천글자뜸';         Has = $huntTwo;   Picked = '일반';        Coin = '선택됨'; Loot = '도전';   Cost = '10' }
      @{ Name = '거인의무덤_첫화면_어려움_소탕선택_추천글자뜸';       Has = $huntTwo;   Picked = '어려움';      Coin = '선택됨'; Loot = '도전';   Cost = '10' }
      @{ Name = '거인의무덤_첫화면_일반_은동전부족안내창';            Has = '-';        Picked = '-';           Coin = '선택됨'; Loot = '도전';   Cost = '10' }
      @{ Name = '거인의무덤_첫화면_일반_임무목록내림';                Has = $huntTwo;   Picked = '일반';        Coin = '-';      Loot = '-';      Cost = '10' }
      @{ Name = '거인의무덤_첫화면_일반_소탕선택_더블루팅가능';       Has = $huntTwo;   Picked = '일반';        Coin = '선택됨'; Loot = '도전';   Cost = '10' }
      @{ Name = '거인의무덤_첫화면_일반_더블루팅선택';                Has = $huntTwo;   Picked = '일반';        Coin = '선택됨'; Loot = '선택됨'; Cost = '20' }
      @{ Name = '거인의무덤_첫화면_어려움_소탕선택_더블루팅가능';     Has = $huntTwo;   Picked = '어려움';      Coin = '선택됨'; Loot = '도전';   Cost = '10' }
      @{ Name = '거인의무덤_첫화면_어려움_더블루팅선택';              Has = $huntTwo;   Picked = '어려움';      Coin = '선택됨'; Loot = '선택됨'; Cost = '20' }
      @{ Name = '창백한산_첫화면_일반_소탕선택_더블루팅가능';         Has = $huntThree; Picked = '일반';        Coin = '선택됨'; Loot = '도전';   Cost = '10' }
      @{ Name = '창백한산_첫화면_일반_더블루팅선택';                  Has = $huntThree; Picked = '일반';        Coin = '선택됨'; Loot = '선택됨'; Cost = '20' }
      @{ Name = '창백한산_첫화면_어려움_소탕선택_더블루팅가능';       Has = $huntThree; Picked = '어려움';      Coin = '선택됨'; Loot = '도전';   Cost = '10' }
      @{ Name = '창백한산_첫화면_어려움_더블루팅선택';                Has = $huntThree; Picked = '어려움';      Coin = '선택됨'; Loot = '선택됨'; Cost = '20' }
      @{ Name = '창백한산_첫화면_매우어려움_소탕선택_더블루팅가능';   Has = $huntThree; Picked = '매우 어려움'; Coin = '선택됨'; Loot = '도전';   Cost = '10' }
      @{ Name = '창백한산_첫화면_매우어려움_더블루팅선택';            Has = $huntThree; Picked = '매우 어려움'; Coin = '선택됨'; Loot = '선택됨'; Cost = '20' }
      @{ Name = '창백한산_첫화면_매우어려움_더블루팅선택_추천글자뜸'; Has = $huntThree; Picked = '매우 어려움'; Coin = '선택됨'; Loot = '선택됨'; Cost = '20' }
    )
    # 단추 자리는 그림에서 화소로 잰 값입니다: 왼쪽 · 오른쪽 · 위 · 아래. 임무 목록을 내린 그림의 카드 둘만 빼고 모두 같습니다
    $huntButtons = @{
      '일반' = @(622, 675, 104, 137); '어려움' = @(685, 754, 104, 137); '매우 어려움' = @(765, 869, 104, 137)
      '은동전' = @(400, 525, 321, 367); '더블 루팅' = @(388, 513, 523, 569); '파티 찾기' = @(685, 863, 625, 683); '입장하기' = @(878, 1153, 625, 683)
    }

    # 본체에서 꺼내는 것: 자리 값(최상위 대입문) · 흐름의 판독 문장 · 판독 함수. 바꾸는 곳은 화면을 뜨는 두 줄뿐입니다
    foreach ($huntValueName in @('rgHtDifficulty', 'rgHtCardButton', 'rgHtCardButtonAlt', 'rgHtLootButton', 'rgHtLootButtonAlt', 'rgHtEnterBtn', 'ptHtCardButton', 'ptHtLootButton',
        'ptDgPartyFind', 'ptDgEnterFinal', 'rgDgTributeCost', 'rgDgTributeCostAlt', 'dgValidCosts', 'rgImePopup', 'rgQuestTracker')) {
      $huntAssign = @($sourceAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq ('$' + $huntValueName)) }) | Select-Object -First 1
      if (-not $huntAssign) { "FAIL 본체에서 `$$huntValueName 정의를 찾지 못했습니다"; $script:fails++; return }
      Invoke-Expression $huntAssign.Extent.Text
    }
    $huntCycleAst = $sourceAst.Find({ param($node) ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and ($node.Name -eq 'Invoke-HuntingGroundCycle') }, $true)
    $huntStatements = @{}
    foreach ($huntStatementName in @('onEntryScreen', 'difficultyKey', 'difficultySearch', 'difficultyPoint', 'coinToggleOk', 'lootToggleOk', 'actualCost')) {
      $huntStatement = $huntCycleAst.Find({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq ('$' + $huntStatementName)) }, $true)
      if (-not $huntStatement) { "FAIL 사냥터 흐름에서 `$$huntStatementName 문장을 찾지 못했습니다"; $script:fails++; return }
      $huntStatements[$huntStatementName] = [scriptblock]::Create($huntStatement.Extent.Text)
    }
    # 누르는 문장 셋도 원문 그대로 꺼냅니다. 카드 둘은 위의 판독 문장이 스스로 누릅니다
    foreach ($huntClickRow in @(@('난이도', 'Click-ScreenPoint', '$difficultyPoint'), @('파티 찾기', 'Click-GamePoint', '$ptDgPartyFind'), @('입장하기', 'Click-GamePoint', '$ptDgEnterFinal'))) {
      $huntClickAst = $huntCycleAst.Find({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq $huntClickRow[1]) -and $node.Extent.Text.Contains($huntClickRow[2]) }, $true)
      if (-not $huntClickAst) { "FAIL 사냥터 흐름에서 '$($huntClickRow[0])' 을(를) 누르는 문장을 찾지 못했습니다"; $script:fails++; return }
      $huntStatements[$huntClickRow[0]] = [scriptblock]::Create($huntClickAst.Extent.Text)
    }
    # '입장하기' 를 누른 뒤 들어갔는지 보는 조건 블록 (목표 글자의 '소탕' · '정찰'). 낱말을 여기 베껴 적지 않고 원문을 돌립니다
    $huntEnterWait = $huntCycleAst.Find({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Wait-ForScreen') -and $node.Extent.Text.Contains("'사냥터 입장 완료'") }, $true)
    $huntEnterCondition = $(if ($huntEnterWait) { @($huntEnterWait.CommandElements | Where-Object { $_ -is [System.Management.Automation.Language.ScriptBlockExpressionAst] }) | Select-Object -First 1 })
    if (-not $huntEnterCondition) { "FAIL 사냥터 흐름에서 입장을 기다리는 조건을 찾지 못했습니다"; $script:fails++; return }
    $huntEntered = $huntEnterCondition.ScriptBlock.GetScriptBlock()
    $huntSource = (@(Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-GameRegionCapture', 'Get-GamePixel', 'Get-ScaledScreenPoint', 'Get-GameRegionOcrText', 'Get-GameRegionOcrWords',
          'Find-GameTextPoint', 'Find-HtEntryButtonPoint', 'Test-DifficultySelectedAt', 'Set-DgToggleCard', 'Get-DgTributeCost', 'Test-DgImePopupVisible', 'Test-ImeOverlayText', 'Test-HtMissionQuestText')) -join "`n").
      Replace('$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)', 'Copy-HuntImage $sourceGraphics $cropLeft $cropTop $cropWidth $cropHeight').
      Replace('$graphics.CopyFromScreen($point.X, $point.Y, 0, 0, $bitmap.Size)', 'Copy-HuntImage $graphics $point.X $point.Y 1 1')
    $huntReplaced = '{0}/{1}' -f [regex]::Matches($huntSource, 'Copy-HuntImage').Count, [regex]::Matches($huntSource, 'CopyFromScreen\(').Count
    Assert-Case '시즌3 사냥터 전제: 화면을 뜨는 두 줄을 그림으로 바꿨고 실제 화면을 읽는 줄이 남지 않음' $huntReplaced '2/0'
    if ($huntReplaced -ne '2/0') { return }   # 남은 채로 이어 가면 그림 대신 이 PC 의 실제 화면을 읽습니다
    Invoke-Expression $huntSource
    if (-not ('HoneyNogiInput' -as [type])) {
      Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static int WindowWidth, WindowHeight;
  public static bool GetWindowRect(IntPtr windowHandle, out RECT rect) { rect = new RECT(); rect.Right = WindowWidth; rect.Bottom = WindowHeight; return true; }
  public static bool IsIconic(IntPtr windowHandle) { return false; }
}
'@
    }
    function Copy-HuntImage {
      param($Graphics, [int]$Left, [int]$Top, [int]$Width, [int]$Height)
      $Graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
      $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
      $Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
      $Graphics.DrawImage($huntImage, (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)), (New-Object System.Drawing.Rectangle($Left, $Top, $Width, $Height)), [System.Drawing.GraphicsUnit]::Pixel)
    }
    function Test-BlankCapture { param($Bitmap) return $false }
    function Wait-GameUncoveredForRead { param($Game) return $false }   # 여기서는 안 가려진 게임만 - 가려진 때는 test_cover_read_entry
    function Test-RunEndedMeanwhile { param($Game, $Kind, [switch]$NoResult) return $false }   # 〃 가려진 사이 판이 끝나 있던 때는 test_run_ended_meanwhile
    function Register-CaptureSuccess { }
    function Move-CursorOutsideGame { param($Game) }
    function Test-UserRecentlyActive { return $false }
    function Save-DgCardDiagnostics { }
    function Invoke-PurchasePopupSweep { param($Game) return $false }
    function Write-RunLog { param([string]$Message) }
    function Start-Sleep { }
    function Focus-Game { param($Game) }
    # 누르기 대역: 누르려 한 자리만 적고 빠져나옵니다. 그림의 창이 (0,0) 에 기준 크기라 화면 좌표와 기준 좌표가 같습니다
    $huntClick = @{ At = $null }
    function Click-GamePoint { param($Game, [int]$ReferenceX, [int]$ReferenceY) $huntClick.At = @($ReferenceX, $ReferenceY); throw '누르려 함' }
    function Click-ScreenPoint { param([int]$X, [int]$Y) $huntClick.At = @($X, $Y); throw '누르려 함' }
    function Read-HuntCard {
      # 그림과 같은 상태를 바라고 부릅니다 - 누르지 않고 '확인' 까지 끝나야 그 상태로 읽은 것입니다
      param([scriptblock]$Statement, [string]$State)
      if ($State -eq '-') { return '-' }
      $coinToggleOk = $lootToggleOk = $script:dgToggleRechecked = $false   # 앞 그림의 결과가 남아 맞은 것으로 보이지 않게
      $huntClick.At = $null
      try { . $Statement } catch { return $(if ($huntClick.At) { "반대로 읽고 ($($huntClick.At -join ',')) 를 누르려 함" } else { $_.Exception.Message }) }
      return $(if (($coinToggleOk -or $lootToggleOk) -and $script:dgToggleRechecked) { $State } else { '모름' })
    }
    function Get-HuntMissedClick {
      # 누르는 문장을 그대로 돌립니다. 누르려 한 자리가 그 단추 안이면 아무것도 돌려주지 않고, 아니면 단추 이름과 까닭을 돌려줍니다.
      # 테두리에서 5 안쪽이어야 합니다 - 창 크기에 맞춰 옮기며 1 ~ 2 는 어긋나므로 딱 걸친 자리는 밖으로 봅니다 (지금 가장 빠듯한 더블 루팅 위쪽이 7)
      param([string]$Button, [scriptblock]$Statement)
      $huntClick.At = $null
      try { . $Statement } catch { if (-not $huntClick.At) { return "$Button($($_.Exception.Message))" } }
      if (-not $huntClick.At) { return "$Button(누르지 않음)" }
      $huntX, $huntY = $huntClick.At; $huntLeft, $huntRight, $huntTop, $huntBottom = $huntButtons[$Button]
      if (($huntX -lt $huntLeft + 5) -or ($huntX -gt $huntRight - 5) -or ($huntY -lt $huntTop + 5) -or ($huntY -gt $huntBottom - 5)) { return "$Button($huntX,$huntY)" }
    }
    $script:screenCaptureFailing = $false
    $ocrEnglishEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('en-US')))
    if (-not $ocrEnglishEngine) { $ocrEnglishEngine = $ocrKoreanEngine }   # 본체와 같은 대체
    $Game = [System.Diagnostics.Process]::GetCurrentProcess()   # 판독 함수의 형식이 Process 라 이 프로세스를 넘깁니다 - 창은 위 가짜 클래스가 답합니다

    foreach ($huntRow in $huntRows) {
      $huntImagePath = Join-Path $huntSeasonDir "20261223_시즌3_$($huntRow.Name)_1272.png"
      if (-not (Test-Path -LiteralPath $huntImagePath)) { "FAIL 시즌3 사냥터 그림이 없습니다: $huntImagePath"; $script:fails++; continue }
      $huntImage = [System.Drawing.Bitmap]::FromFile($huntImagePath)
      try {
        [HoneyNogiInput]::WindowWidth = $huntImage.Width; [HoneyNogiInput]::WindowHeight = $huntImage.Height
        . $huntStatements['onEntryScreen']
        $huntHas = @(); $huntPicked = @()
        if ($huntRow.Has -eq '-') { $huntHas = $huntPicked = @('-') }
        else {
          foreach ($htDifficulty in @('일반', '어려움', '매우 어려움')) {
            . $huntStatements['difficultyKey']; . $huntStatements['difficultySearch']; . $huntStatements['difficultyPoint']
            if (-not $difficultyPoint) { continue }
            $huntMissed = Get-HuntMissedClick -Button $htDifficulty -Statement $huntStatements['난이도']
            $huntHas += $(if ($huntMissed) { "단추 밖 $huntMissed" } else { $htDifficulty })
            if (Test-DifficultySelectedAt -Game $Game -ScreenPoint $difficultyPoint) { $huntPicked += $htDifficulty }
          }
        }
        $effectiveCoin = ($huntRow.Coin -eq '선택됨'); $effectiveLoot = ($huntRow.Loot -eq '선택됨')   # 바라는 값 둘을 그림대로 따로 넣습니다
        $huntCoin = Read-HuntCard -Statement $huntStatements['coinToggleOk'] -State $huntRow.Coin
        $huntLoot = Read-HuntCard -Statement $huntStatements['lootToggleOk'] -State $huntRow.Loot
        . $huntStatements['actualCost']
        # 카드는 그 카드의 바라는 값만 뒤집어 다시 부릅니다 - 이번에는 그 카드의 단추를 누르려 해야 합니다
        $huntOutside = @(
          if ($huntRow.Coin -ne '-') { & { $effectiveCoin = -not $effectiveCoin; Get-HuntMissedClick -Button '은동전' -Statement $huntStatements['coinToggleOk'] } }
          if ($huntRow.Loot -ne '-') { & { $effectiveLoot = -not $effectiveLoot; Get-HuntMissedClick -Button '더블 루팅' -Statement $huntStatements['lootToggleOk'] } }
          foreach ($huntButtonName in @('파티 찾기', '입장하기')) { Get-HuntMissedClick -Button $huntButtonName -Statement $huntStatements[$huntButtonName] }
        )
        $huntActual = '첫 화면 {0} · 난이도 {1} 중 {2} · 은동전 {3} · 더블 루팅 {4} · 숫자 {5} · 단추 밖을 누름 {6} · 들어간 것으로 봄 {7}' -f $onEntryScreen, ($huntHas -join '/'), ($huntPicked -join '/'), $huntCoin, $huntLoot,
          $(if ($null -eq $actualCost) { '없음' } else { $actualCost }), $(if ($huntOutside.Count) { $huntOutside -join '/' } else { '없음' }), [bool](& $huntEntered)
        $huntExpected = '첫 화면 True · 난이도 {0} 중 {1} · 은동전 {2} · 더블 루팅 {3} · 숫자 {4} · 단추 밖을 누름 없음 · 들어간 것으로 봄 False' -f $huntRow.Has, $huntRow.Picked, $huntRow.Coin, $huntRow.Loot, $huntRow.Cost
        Assert-Case "시즌3 사냥터 [$($huntRow.Name)]" $huntActual $huntExpected
      } finally {
        $huntImage.Dispose()
      }
    }
  }
}

# ── 2026-09-16 19:43 실사고 캡처 3장 (개발 PC 1273x718 심층 옵션 페카 2-1): 난이도 '어려움' 알약이
#    배율 4·3·2 에서 빈 판독, 배율 5 만 '이己1움'@(662,129) 로 깨져 이형 목록에 없어 3회 미탐 → 코드 1 × 3
#    (커스텀 자동 재시작 포함) 정지. 19:44 수동 재시작 뒤엔 같은 화면 정상 판독 = 프레임 특이 깨짐.
#    보관 심층 옵션 22장은 전부 정상 PICK(배율 5 18·배율 4 4). 이형 '이己1움' 추가(07-29 선례)로 3장 전부
#    PICK 이 계약 - 이형을 빼면 아래 단언이 실패. 위치 게이트(HardX 660±35)·짝 제외는 test_dg_layout_system.
$pillBrokenDir = Join-Path $projectRoot '던전이미지/심층던전/20260916_심층옵션_어려움알약_이己1움_3연속미탐'
$pillBrokenFrames = @('error_20260916_h19m43s32.png', 'error_20260916_h19m43s40.png', 'error_20260916_h19m43s47.png') |
  ForEach-Object { Join-Path $pillBrokenDir $_ }
if (@($pillBrokenFrames | Where-Object { -not (Test-Path -LiteralPath $_) }).Count -gt 0) {
  "SKIP 09-16 알약 이형 캡처가 없어 재현을 건너뜁니다: $pillBrokenDir"
} elseif (-not (Get-Command Find-DgDifficultyPoint -ErrorAction SilentlyContinue)) {
  'SKIP 알약 탐색 함수/스텁이 없어(네 번째 케이스 스킵) 09-16 알약 이형 재현을 건너뜁니다'
} else {
  $optRegionAssign = $sourceAst.Find({
      param($node)
      ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and
      ($node.Left.Extent.Text -eq '$rgDgOptDifficulty')
    }, $true)
  if (-not $optRegionAssign) { 'FAIL 본체에서 $rgDgOptDifficulty 정의를 찾지 못했습니다'; $fails++ }
  else {
    Invoke-Expression $optRegionAssign.Extent.Text
    foreach ($pillBrokenPath in $pillBrokenFrames) {
      $pillBrokenName = Split-Path -Leaf $pillBrokenPath
      $sourceBitmap = [System.Drawing.Bitmap]::FromFile($pillBrokenPath)
      try {
        $s5Words = @(Get-GameRegionOcrWords -Game $null -ReferenceX $rgDgOptDifficulty[0] -ReferenceY $rgDgOptDifficulty[1] `
          -RegionWidth $rgDgOptDifficulty[2] -RegionHeight $rgDgOptDifficulty[3] -Scale 5 -Engine $ocrKoreanEngine)
        "정보($pillBrokenName): 배율 5 단어 = $((@($s5Words | ForEach-Object { "'$([string]$_.Text)'@($([int]$_.X),$([int]$_.Y))" })) -join ' ')"
        $brokenPick = Find-DgDifficultyPoint -Game $null -Region $rgDgOptDifficulty -Label '어려움' -HardX 660
        Assert-Case "알약 이형 [$pillBrokenName]: 심층 옵션 사다리(4,3,5,2)가 어려움을 채택" ($null -ne $brokenPick) $true
        if ($brokenPick) {
          Assert-Case "알약 이형 [$pillBrokenName]: 채택 좌표가 알약 위 (662±10, 129±8)" `
            (([Math]::Abs([int]$brokenPick.X - 662) -le 10) -and ([Math]::Abs([int]$brokenPick.Y - 129) -le 8)) $true
        }
      } finally { $sourceBitmap.Dispose() }
    }
  }
}

# ── 2026-12-31 점검 예고 띠 (2026-10-15 05:00 등 3회 정지): 화면을 가로지르는 안내 띠의 글자가 난이도 글자 위를 지나는 동안에는 모든 배율이 못 읽습니다. 그래서 30초까지 다시 읽습니다
#    (그 고리는 test_dg_option_pill_wait). 여기서는 까닭이 되는 판독을 그림으로 고정합니다 - 띠가 덮으면 못 읽고, 띠가 없으면 같은 칸에서 읽힙니다.
#    ① 실제로 멈춘 판의 그림  ② 띠 없는 1272 창  ③ 12-31 새벽에 찍은 띠를 1908 창의 옵션 화면에 얹은 그림(주황 글자가 꺼진 '매우 어려움' 위를 지나는 순간)  ④ 얹기 전의 그 그림
#    '어려움' 자리(HardX)는 던전이라 724 입니다 - 위 심층 행의 660 과 다릅니다. 깨진 글자는 엔진에 따라 달라질 수 있어 정보로만 찍습니다
$bandCases = @(
  @{ Name = '띠에 덮여 멈춘 판'; Path = '어비스\20261014_②_이어받기\신버전_②\08_D-1\error_20261015_h05m00s55.png'; Labels = @('어려움'); Found = $false },
  @{ Name = '띠 없는 1272 창'; Path = '던전\20261002_시간지정_실기\frames_실기2\cap_200728_167_1272x717.png'; Labels = @('어려움'); Found = $true },
  @{ Name = '띠를 얹은 1908 창'; Path = '던전\20261231_점검띠얹음_네이티브1908_옵션2층2구역.png'; Labels = @('일반', '어려움', '매우 어려움'); Found = $false },
  @{ Name = '띠를 얹기 전 1908 창'; Path = '던전\20260813_제목꼬리소실_네이티브1908_옵션2층2구역.png'; Labels = @('일반', '어려움', '매우 어려움'); Found = $true }
)
if (-not (Get-Command Find-DgDifficultyPoint -ErrorAction SilentlyContinue)) { 'SKIP 난이도 글자를 찾는 함수가 없어(네 번째 케이스 스킵) 점검 예고 띠 재현을 건너뜁니다' }
else {
  Invoke-Expression (Get-SourceAssignmentText -Path $workerPath -Name '$rgDgOptDifficulty')
  foreach ($bandCase in $bandCases) {
    $bandPath = Join-Path $projectRoot ('던전이미지\' + $bandCase.Path)
    if (-not (Test-Path -LiteralPath $bandPath)) { "FAIL 점검 예고 띠 그림이 없습니다: $bandPath"; $fails++; continue }
    $sourceBitmap = [System.Drawing.Bitmap]::FromFile($bandPath)
    try {
      foreach ($bandLabel in $bandCase.Labels) {
        $bandPick = Find-DgDifficultyPoint -Game $null -Region $rgDgOptDifficulty -Label $bandLabel -HardX 724
        "정보($($bandCase.Name) - $bandLabel): $($script:lastPillWords)"
        Assert-Case "점검 예고 띠 [$($bandCase.Name)]: '$bandLabel' 글자를 찾음" ($null -ne $bandPick) $bandCase.Found
      }
    } finally { $sourceBitmap.Dispose() }
  }
}

# ── 2026-11-27 16:09 실사용 캡처 (1908x1076 · 창 DPI 144 · 150%): 옵션 제목 '룬다 던전 2층 3구역' 이 '문다던전2층3구역' 으로 읽혀 던전 ID 불명 →
#    배치표(예비 좌표) 경로가 막힌 채 구역 2-1 라벨까지 못 읽어 커스텀 구역 전환이 조건 정지했다(같은 창 15:55 ~ 17:19 의 11판이 모두 '문다' · 그중 넷이 정지).
#    같은 창 15:53:26 에는 ID 가 섰을 때('른다') 예비 좌표 클릭으로 2-1 전환이 됐다 → '문다' 를 룬다의 오독 이형으로 등록.
#    이 블록은 그 캡처를 배포될 판독 경로(Read-DgTitleText)로 다시 읽어 ① 제목이 구역까지 읽히고 ② 그 제목에서 던전 ID 가 '룬다' 로 서는지 봅니다.
#    판독 글자 자체는 엔진에 따라 달라질 수 있어 정보로만 찍고 끝 결과(ID)를 단언합니다 - 등록 전에는 ② 가 빈 값이었습니다.
#    ③ 사슬의 끝(2026-11-27 검토 반영) - 그 ID 로 닿는 구역 2-1 예비 좌표의 클릭 픽셀이 이 캡처에서 카드 색인지 봅니다. 그때 표의 자리(874,326)는 2-1 카드 오른쪽 끝
#    가까이에 떨어졌다(그 줄의 카드 색 구간 1279..1313 · 클릭 x 1311 · 오른쪽 여유 2px). 까닭은 둘이다: 지도가 이미 12픽셀 왼쪽으로 옮겨져 있었는데 표가 옛 자리였고, 폭 1908 창은
#    지도를 조금 작게 가운데로 모아 그린다(16:09 로그의 라벨 2-2(841,249) · 2-3(934,302)). 2026-12-23 에 표를 옮긴 뒤에는 클릭 x 1293 · 여유 20px 이다 (정보 줄로 찍음).
#    5점 표본(Test-DgCardPixelAt)은 옆 2-3 카드에 걸쳐 이 점이
#    2-1 카드 위인지 틈인지 가르지 못하므로 클릭 픽셀 한 점을 봅니다. 실제 클릭이 먹은 근거는 같은 창의 15:53:26 로그(근거 폴더의 발췌)이고,
#    이 단언은 배치표나 환산이 바뀌어 그 점이 카드 밖(틈)으로 나가면 알립니다
$mundaCapturePath = Join-Path $projectRoot '던전이미지\던전\20261127_v2113_제목오독문다_구역2-1카드미발견\error_20261127_h16m09s37.png'
if (-not (Test-Path -LiteralPath $mundaCapturePath)) {
  "SKIP 11-27 실사용 캡처가 없어 '문다' 재현을 건너뜁니다: $mundaCapturePath"
} else {
  $sourceBitmap = [System.Drawing.Bitmap]::FromFile($mundaCapturePath)
  try {
    $mundaTitle = Read-DgTitleText -Game $null
    "정보(11-27): 제목 사다리 결과='$mundaTitle' (실사용 로그의 판독 '문다던전2층3구역')"
    Assert-Case '11-27 캡처: 제목 사다리가 구역까지 읽고 2-3 과 매치' (Test-CustomTitleStageMatch -TitleText $mundaTitle -Stage '2-3') 'match'
    Assert-Case "11-27 캡처: 그 제목에서 던전 ID = 룬다 ('문다' 등록 전에는 불명)" ([string](Get-DgDungeonIdFromTitle -TitleText $mundaTitle)) '룬다'
    foreach ($mundaDefinition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Test-DgCardColor', 'Get-DgOptStageFallbackPoint')) { Invoke-Expression $mundaDefinition }
    foreach ($mundaTableName in @('dgLayoutTable', 'dgOptStagePoints')) {
      $mundaTableAssign = $sourceAst.Find({
          param($node)
          ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and
          ($node.Left.Extent.Text -eq ('$' + $mundaTableName))
        }, $true)
      if (-not $mundaTableAssign) { "FAIL 본체에서 `$$mundaTableName 정의를 찾지 못했습니다"; exit 1 }
      Invoke-Expression $mundaTableAssign.Extent.Text
    }
    $mundaId = [string](Get-DgDungeonIdFromTitle -TitleText $mundaTitle)
    $mundaLayoutType = $(if ($mundaId -and $dgLayoutTable.ContainsKey($mundaId)) { [string]$dgLayoutTable[$mundaId][1] } else { '' })
    $mundaFallback = $(if ($mundaLayoutType) { Get-DgOptStageFallbackPoint -Stage '2-1' -LayoutType $mundaLayoutType } else { $null })
    $mundaClickOnCard = '(예비 좌표 없음 - ID 또는 배치 유형 불명)'
    if ($mundaFallback) {
      # 워커 Get-ScaledScreenPoint 와 같은 환산(창 왼쪽 위 = 캡처 원점)
      $mundaClickX = [int][Math]::Round($mundaFallback.X * $sourceBitmap.Width / $referenceWidth)
      $mundaClickY = [int][Math]::Round($mundaFallback.Y * $sourceBitmap.Height / $referenceHeight)
      $mundaIsCardAt = {
        param([int]$PixelX)
        if ($PixelX -lt 0 -or $PixelX -ge $sourceBitmap.Width) { return $false }
        $mundaPixel = $sourceBitmap.GetPixel($PixelX, $mundaClickY)
        return [bool](Test-DgCardColor -R $mundaPixel.R -G $mundaPixel.G -B $mundaPixel.B)
      }
      $mundaClickOnCard = [bool](& $mundaIsCardAt $mundaClickX)
      $mundaRunStart = $mundaClickX; $mundaRunEnd = $mundaClickX
      if ($mundaClickOnCard) {
        while (& $mundaIsCardAt ($mundaRunStart - 1)) { $mundaRunStart-- }
        while (& $mundaIsCardAt ($mundaRunEnd + 1)) { $mundaRunEnd++ }
      }
      "정보(11-27): 구역 2-1 예비 좌표 ($($mundaFallback.X),$($mundaFallback.Y) · 배치 $mundaLayoutType) → 캡처 픽셀 ($mundaClickX,$mundaClickY) · 그 줄의 카드 색 구간 $mundaRunStart..$mundaRunEnd · 오른쪽 끝까지 $($mundaRunEnd - $mundaClickX)px (11-27 실측 1279..1313 · 2px)"
    }
    Assert-Case '11-27 캡처: 제목 → ID → 2층 배치 → 구역 2-1 예비 좌표의 클릭 픽셀이 카드 색' $mundaClickOnCard $true
  } finally {
    $sourceBitmap.Dispose()
  }
}

# ── 2026-11-13 17:43 멈춘 판의 그림 (심층 페카 고분 1층 3구역 · 1276x719 - 150% 에서 켠 게임이 배율 100% 화면으로 넘어가 줄어든 창): 제목이 '께고분심층1층3구역' 으로 읽혀 던전을
#    몰랐고, 가려던 구역 1-2 의 이름표까지 안 읽혀 갈 자리를 못 찾고 멈췄다. 그 창으로 돈 심층 13판이 모두 이름을 못 정했다(나머지는 구역 이름표를 읽어 넘어감).
#    ① 배포될 제목 판독 → 심층 이름 표로 '페카고분' (네 조각을 넣기 전에는 모름)  ② 그 이름의 1층 배치(B) → 구역 1-2 의 정해 둔 자리  ③ 그 자리가 이 그림에서 카드 위인지
$pecaCapturePath = Join-Path $projectRoot '던전이미지\심층던전\20261113_구역라벨_오독_조건정지\error_20261113_h17m43s02.png'
if (-not (Test-Path -LiteralPath $pecaCapturePath)) {
  "SKIP 11-13 멈춘 판의 그림이 없어 '페카 고분' 재현을 건너뜁니다: $pecaCapturePath"
} else {
  foreach ($pecaDefinition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-DgOptStageFallbackPoint')) { Invoke-Expression $pecaDefinition }
  foreach ($pecaTableName in @('ddNamePatterns', 'ddLayoutTable', 'dgOptStagePoints')) {
    $pecaAssign = $sourceAst.Find({
        param($node)
        ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and
        ($node.Left.Extent.Text -eq ('$' + $pecaTableName))
      }, $true)
    if (-not $pecaAssign) { "FAIL 본체에서 `$$pecaTableName 정의를 찾지 못했습니다"; exit 1 }
    Invoke-Expression $pecaAssign.Extent.Text
  }
  $pecaSavedPatterns = $dgNamePatterns
  $dgNamePatterns = $ddNamePatterns   # 심층 모드의 표 바꿔 넣기 (본체 최상위의 if ($deepMode) 와 같음)
  $sourceBitmap = [System.Drawing.Bitmap]::FromFile($pecaCapturePath)
  try {
    $pecaTitle = [string](Read-DgTitleText -Game $null)
    "정보(11-13): 제목 '$pecaTitle' (그때 로그의 판독 '께고분심층1층3구역')"
    Assert-Case '11-13 그림: 제목이 1층 3구역까지 읽힘' (Test-CustomTitleStageMatch -TitleText $pecaTitle -Stage '1-3') 'match'
    $pecaId = [string](Get-DgDungeonIdFromTitle -TitleText $pecaTitle)
    Assert-Case '11-13 그림: 제목에서 던전 = 페카고분 (네 조각을 넣기 전에는 모름)' $pecaId '페카고분'
    $pecaLayoutType = $(if ($pecaId -and $ddLayoutTable.ContainsKey($pecaId)) { [string]$ddLayoutTable[$pecaId][0] } else { '' })
    $pecaPoint = $(if ($pecaLayoutType) { Get-DgOptStageFallbackPoint -Stage '1-2' -LayoutType $pecaLayoutType } else { $null })
    Assert-Case '11-13 그림: 1층 배치 · 가려던 구역 1-2 의 정해 둔 자리' `
      $(if ($pecaPoint) { '{0} {1},{2}' -f $pecaLayoutType, $pecaPoint.X, $pecaPoint.Y } else { '자리 없음' }) 'B 906,238'
    # 1-2 카드의 네모는 이 그림에서 화소로 잰 것입니다 (가로 864 ~ 940 · 세로 193 ~ 269, 옆 카드는 779 ~ 854 와 950 ~ 1058). 심층 카드는 짙은 빨강이라 남색을 보는 Test-DgCardColor 로는 못 봅니다
    $pecaPlace = '자리 없음'
    if ($pecaPoint) {
      $pecaX = [int][Math]::Round($pecaPoint.X * $sourceBitmap.Width / $referenceWidth)   # 워커 Get-ScaledScreenPoint 와 같은 환산
      $pecaY = [int][Math]::Round($pecaPoint.Y * $sourceBitmap.Height / $referenceHeight)
      $pecaPlace = '{0},{1} · 카드 안 {2}' -f $pecaX, $pecaY, ($pecaX -ge 864 -and $pecaX -le 940 -and $pecaY -ge 193 -and $pecaY -le 269)
    }
    Assert-Case '11-13 그림: 그 자리가 이 그림의 1-2 카드 안' $pecaPlace '909,239 · 카드 안 True'
  } finally {
    $sourceBitmap.Dispose()
    $dgNamePatterns = $pecaSavedPatterns
  }
}

# ── 2026-12-23 시즌3에 새로 생긴 심층 '페론 고분' (개발 PC 1272x717 그림 9장): 이름 표 · 배치 표에 없어 던전을 몰랐고, 1층 3구역을 고른 화면에서는
#    1층 이름표(D1-1 ~ D1-3)가 배율 3 · 5 모두에서 하나도 안 읽혀 1층 구역으로 가는 길이 끊겼다. 다른 심층의 같은 배치(남쪽 폐허 1층)는 이름표가 읽힌다.
#    ① 9장 모두 배포될 제목 판독 → 심층 이름 표로 '페론고분'  ② 고르는 화면 2장에서 구역마다 그 칸의 이름표 자리를 누름(실제 판독)
#    ③ 이름표가 하나도 안 읽힌 것으로 쳐도 배치 표로 같은 칸을 누르고(배치가 맞다는 근거), 던전까지 모르면 자리 없음(고치기 전 재현)
#    이름표가 안 읽히는 상황은 판독 단어를 비워 만듭니다 - 판독 엔진이 바뀌어 이 그림의 이름표가 읽히게 돼도 검사가 그대로 남습니다. 판독 글자는 정보로만 찍습니다
$peronDir = Join-Path $projectRoot '던전이미지\심층던전'
$peronFrames = @('선택_어려움_목록맨위', '선택_어려움_2층포커스', '선택_어려움_2층1구역선택', '선택_어려움_1층3구역선택', '선택_매우어려움_주간D2-1',
  '옵션_어려움_1층1구역', '옵션_어려움_1층3구역', '옵션_어려움_2층1구역', '옵션_매우어려움_2층1구역_공물부족')
$peronPathOf = { param([string]$Frame) Join-Path $peronDir "20261223_시즌3_페론고분_심층_${Frame}_1272.png" }
if (@($peronFrames | Where-Object { -not (Test-Path -LiteralPath (& $peronPathOf $_)) }).Count -gt 0) {
  "SKIP 12-23 심층 '페론 고분' 그림이 없어 재현을 건너뜁니다: $peronDir"
} elseif (-not (Get-Command Get-GameRegionOcrWords -ErrorAction SilentlyContinue)) {
  "SKIP 단어 판독 스텁이 없어(네 번째 케이스 스킵) 12-23 '페론 고분' 재현을 건너뜁니다"
} else {
  foreach ($peronDefinition in Get-SourceFunctionDefinitions -Path $workerPath `
      -Names @('Test-DgCardColor', 'Test-DgCardPixelAt', 'Get-DgMapLabelText', 'Get-DgSelStagePoint', 'Get-DgSelectionFocusFloor', 'Get-NdStageClickPoint')) {
    Invoke-Expression $peronDefinition
  }
  foreach ($peronTableName in @('ddNamePatterns', 'ddLayoutTable', 'dgFocusShiftY', 'dgSelStagePoints', 'rgNdStageMap')) {
    $peronAssign = $sourceAst.Find({
        param($node)
        ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and
        ($node.Left.Extent.Text -eq ('$' + $peronTableName))
      }, $true)
    if (-not $peronAssign) { "FAIL 본체에서 `$$peronTableName 정의를 찾지 못했습니다"; exit 1 }
    Invoke-Expression $peronAssign.Extent.Text
  }
  # 화면 한 점 읽기만 그림으로 바꿉니다 (구역 자리 함수 자체는 배포될 원문)
  function Get-GamePixel {
    param($Game, [int]$ReferenceX, [int]$ReferenceY)
    return $script:sourceBitmap.GetPixel([int][Math]::Round($ReferenceX * $script:sourceBitmap.Width / $script:referenceWidth), [int][Math]::Round($ReferenceY * $script:sourceBitmap.Height / $script:referenceHeight))
  }
  function Write-RunLog { param([string]$Message) }
  # 심층 모드의 표 바꿔 넣기 (본체 최상위의 if ($deepMode) 와 같음) - 이 블록이 파일의 마지막이라 되돌리지 않습니다
  $deepMode = $true
  $dgNamePatterns = $ddNamePatterns
  $dgLayoutTable = $ddLayoutTable
  $peronShowPlan = { param($Plan) if ($Plan) { '{0},{1} {2}' -f $Plan.Point[0], $Plan.Point[1], $Plan.Source } else { '자리 없음' } }
  # 칸마다 이름표가 읽힌 자리 (12-23 그림 실측 - 2층을 고르면 지도가 29픽셀 위로 밀림 · 1층 3구역을 고른 그림은 밀리지 않은 '목록맨위' 에서 읽힌 값).
  # 작은 칸의 반폭이 약 38 이라 10 안이면 그 칸 한가운데입니다
  $peronCells = @{
    '선택_어려움_2층포커스'    = @(@('1-1', 250, 397), @('1-2', 250, 309), @('1-3', 354, 366), @('2-1', 206, 639), @('2-2', 293, 639), @('2-3', 397, 612))
    '선택_어려움_1층3구역선택' = @(@('1-1', 250, 425), @('1-2', 250, 338), @('1-3', 354, 394))
  }
  $peronOnCell = { param($Plan, [int]$X, [int]$Y) [bool]($Plan -and [Math]::Abs($Plan.Point[0] - $X) -le 10 -and [Math]::Abs($Plan.Point[1] - $Y) -le 10) }
  $peronRealWords = ${function:Get-GameRegionOcrWords}
  function Start-Sleep { }   # 층 확인의 0.35초 간격 - 그림은 멈춰 있어 기다릴 것이 없습니다
  foreach ($peronFrame in $peronFrames) {
    $sourceBitmap = [System.Drawing.Bitmap]::FromFile((& $peronPathOf $peronFrame))
    try {
      $peronTitle = [string](Read-DgTitleText -Game $null)
      "정보(페론 $peronFrame): 제목 '$peronTitle'"
      $peronId = [string](Get-DgDungeonIdFromTitle -TitleText $peronTitle)
      Assert-Case "페론 [$peronFrame]: 제목에서 던전 = 페론고분" $peronId '페론고분'
      $script:dgDungeonId = $peronId
      foreach ($peronCell in $peronCells[$peronFrame]) {
        $peronStage, $peronX, $peronY = $peronCell
        $script:dgDungeonId = $peronId
        $peronPlan = Get-NdStageClickPoint -Game $null -Stage $peronStage
        "정보(페론 $peronFrame ${peronStage}): 실제 판독으로 $(& $peronShowPlan $peronPlan)"
        Assert-Case "페론 [$peronFrame] ${peronStage}: 그 칸의 이름표 자리를 누름" (& $peronOnCell $peronPlan $peronX $peronY) $true
        ${function:Get-GameRegionOcrWords} = { @() }
        try {
          $peronTablePlan = Get-NdStageClickPoint -Game $null -Stage $peronStage
          $script:dgDungeonId = $null
          $peronUnknownPlan = Get-NdStageClickPoint -Game $null -Stage $peronStage
        } finally { ${function:Get-GameRegionOcrWords} = $peronRealWords }
        "정보(페론 $peronFrame ${peronStage}): 이름표를 비우면 $(& $peronShowPlan $peronTablePlan)"
        Assert-Case "페론 [$peronFrame] ${peronStage}: 이름표가 안 읽혀도 배치 표로 그 칸을 누름" (& $peronOnCell $peronTablePlan $peronX $peronY) $true
        Assert-Case "페론 [$peronFrame] ${peronStage}: 이름표도 던전도 모르면 자리 없음 (고치기 전 재현)" (& $peronShowPlan $peronUnknownPlan) '자리 없음'
      }
    } finally {
      $sourceBitmap.Dispose()
    }
  }
}

exit $fails
