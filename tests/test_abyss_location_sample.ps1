# 어비스 위치 표본 분류(필드 표본 분류기 C) 진리표 (설계 .claude\설계\필드표본분류기\설계_v1.1.md 1.1 · 4.1 - 2026-11-23 신설 · 1단계: 호출부 0곳)
# 문제: 'HUD 보임 + 추적기에 던전명 없음' 을 곧바로 필드로 세어, 던전 안(보스 이펙트 · 입장 과도 · '정박' 이 깨진 판독)을 필드로 오판 - 이슈 목록 1절 C 카드.
# 여기서 고정하는 것:
#   §0 소스 - 표지 · 조각 · 시계 상수 일곱(워커 최상위 대입 1곳씩 · 값) · 분류 함수 넷(있음 · 함수 안 exit 0건 - 같은 프로세스에서 부르기 전에 단언:
#      exit 는 행이 아니라 시험을 끝내 FAIL 줄 없이 통과로 보일 수 있음) · 1단계 호출부 0곳(분류기만 넣어 동작 변화 0 - 호출부 단계에서 이 행을 갱신)
#   §1 순수 분류 행 - 다섯 상태 차례(무효 > HUD 없음 > 던전명 > 빈 판독 · 조각 · 시계 > 필드 후보) · 표지 앞부분만 · '클리' 제외(앞말 '…전' · '냥터' ·
#      진행 분수) · 던전 시계 · '부활' 만 · '이내' 만 · 객체 반환
#   §2 기록 판독문 103개 · §3 그림 재생 266장(개발 PC - 던전이미지\어비스\20261123_필드표본분류기_진리표\location_corpus.json · 던전이미지 가 없으면
#      SKIP · 있는데 자료나 목록 그림이 없으면 FAIL). 기대 상태는 11-23 측정 때 기준 구현(파이썬)이 낸 값이고, 이 시험은 워커 구현이 실제 판독 경로
#      (§2 는 실물 Test-InDungeonQuest 에 판독문을 넣음 · §3 은 캡처의 화면 취득 한 줄만 그림 복사)로 같은 결과를 내는지 대조합니다
# 판독문 원문에는 캐릭터 이름이 들 수 있어 출력하지 않습니다(행 번호 · 상태만).
param([string]$WorkerPath = '')   # 변이 검증처럼 다른 워커 사본으로 돌릴 때만 (진리표 자료는 늘 이 저장소의 던전이미지)
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
[Console]::OutputEncoding = [Text.Encoding]::UTF8
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -eq "$Expected") { "OK   $Name" } else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }
}

$workerPath = $(if ($WorkerPath) { $WorkerPath } else { Join-Path $projectRoot 'mabinogi_run_once.ps1' })
$parseErrors = $null
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$parseErrors)
if ($parseErrors.Count -gt 0) { "FAIL 준비: 워커 파싱 오류 $($parseErrors.Count)건 - $($parseErrors[0].Message)"; exit 1 }
$functionAsts = @{}
foreach ($functionAst in $workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
  if (-not $functionAsts.ContainsKey($functionAst.Name)) { $functionAsts[$functionAst.Name] = $functionAst }
}

# ── §0 소스 ──
$CLASSIFIER_FUNCTIONS = @('Get-AbyssLocationFragmentScope', 'Test-AbyssLocationClearFragment', 'Test-AbyssLocationFragment', 'Resolve-AbyssLocationSample')
$CLASSIFIER_CONSTANTS = @('abyssLocationMarkers', 'abyssLocationNameFragments', 'abyssLocationClearToken', 'abyssLocationClearSkipPrefixes',
  'abyssLocationClearProgressPattern', 'abyssLocationRevivePair', 'abyssLocationTimerPattern')
Check-Equal '§0 분류 함수 넷이 워커에 있음' (@($CLASSIFIER_FUNCTIONS | Where-Object { $functionAsts.ContainsKey($_) }).Count) 4
$exitCounts = foreach ($functionName in $CLASSIFIER_FUNCTIONS) {
  if ($functionAsts.ContainsKey($functionName)) { @($functionAsts[$functionName].FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count } else { '없음' }
}
Check-Equal '§0 정적: 분류 함수 넷 안 exit 0건 (같은 프로세스 실행 - exit 는 시험을 FAIL 줄 없이 끝냄)' (@($exitCounts) -join ' · ') '0 · 0 · 0 · 0'
if ((@($exitCounts) -join ' · ') -ne '0 · 0 · 0 · 0') { exit $fails }
$constantStatements = @{}
foreach ($constantName in $CLASSIFIER_CONSTANTS) {
  $constantStatements[$constantName] = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq ('$' + $constantName)) })
}
Check-Equal '§0 상수 일곱: 워커 최상위 대입 1곳씩' (@($CLASSIFIER_CONSTANTS | ForEach-Object { $constantStatements[$_].Count }) -join ' · ') '1 · 1 · 1 · 1 · 1 · 1 · 1'
foreach ($constantName in $CLASSIFIER_CONSTANTS) {
  if ($constantStatements[$constantName].Count -ge 1) { Invoke-Expression ([string]$constantStatements[$constantName][0].Extent.Text) }
}
Check-Equal '§0 캡처: 표지 | 던전명 조각 | 클리 | 앞말 | 진행 분수 | 짝 | 시계 (바꾸면 진리표 자료도 다시 만듦)' `
  ('{0} | {1} | {2} | {3} | {4} | {5} | {6}' -f ($abyssLocationMarkers -join ','), ($abyssLocationNameFragments -join ','), $abyssLocationClearToken,
    ($abyssLocationClearSkipPrefixes -join ','), $abyssLocationClearProgressPattern, ($abyssLocationRevivePair -join ','), $abyssLocationTimerPattern) `
  '[주간,주간목표,모험가 | 허상 | 클리 | 전,냥터 | ^클리.{0,2}\d/ | 부활,이내 | \d{1,2}[:;.•]\d{2}'
$classifierCalls = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($CLASSIFIER_FUNCTIONS -contains $node.GetCommandName()) }, $true))
$outsideCalls = @($classifierCalls | Where-Object {
    $owner = $_.Parent
    while (($null -ne $owner) -and ($owner -isnot [System.Management.Automation.Language.FunctionDefinitionAst])) { $owner = $owner.Parent }
    -not (($null -ne $owner) -and ($CLASSIFIER_FUNCTIONS -contains $owner.Name))
  })
Check-Equal '§0 1단계: 분류 함수를 분류 함수 밖에서 부르는 곳 0 (동작 변화 0 - 호출부 단계에서 이 행을 갱신)' $outsideCalls.Count 0
foreach ($functionName in $CLASSIFIER_FUNCTIONS) { if ($functionAsts.ContainsKey($functionName)) { Invoke-Expression ([string]$functionAsts[$functionName].Extent.Text) } }

# ── §1 순수 분류 행 (손으로 쓴 판독문 - 관측된 꼴을 본뜸) ──
function Get-SampleText {
  param([bool]$Valid = $true, [bool]$Hud = $true, [bool]$Quest = $false, [string]$Text = '')
  $result = Resolve-AbyssLocationSample -Valid $Valid -HudVisible $Hud -InDungeonQuest $Quest -TrackerText $Text
  return ('{0}/{1}' -f $result.State, $result.Reason)
}
Check-Equal '§1 무효가 가장 먼저' (Get-SampleText -Valid $false -Quest $true -Text '허상의정박지클리어') 'invalid/'
Check-Equal '§1 무효는 HUD 없음보다 먼저(호출부가 캡처 실패는 회전 가드로, HUD 없음은 HUD 없음 갈래로 가름)' (Get-SampleText -Valid $false -Hud $false) 'invalid/'
Check-Equal '§1 HUD 없음은 던전명보다 먼저' (Get-SampleText -Hud $false -Quest $true -Text '허상의정박지클리어') 'no-hud/'
Check-Equal '§1 던전명(Test-InDungeonQuest 참)' (Get-SampleText -Quest $true -Text '허상의정박지클리어•부활6회이내로클리어') 'inside/keyword'
Check-Equal '§1 던전명이 조각 · 시계보다 먼저' (Get-SampleText -Quest $true -Text '06:14퀘스트十부활6회이내로클리어') 'inside/keyword'
Check-Equal '§1 던전명 판정은 Test-InDungeonQuest 값을 따름(키워드 식을 두 벌로 두지 않음)' ('{0} · {1}' -f (Get-SampleText -Quest $true -Text '추천'), (Get-SampleText -Quest $false -Text '추천정박지')) 'inside/keyword · field-candidate/'
Check-Equal '§1 빈 판독 → 미정' (Get-SampleText -Text '') 'hud-undecided/empty'
Check-Equal '§1 던전명 조각 허상' (Get-SampleText -Text '퀘스트十61상으뉴허상지') 'hud-undecided/fragment'
Check-Equal "§1 '클리'(던전 목표)" (Get-SampleText -Text '퀘스트十바지클리어') 'hud-undecided/fragment'
Check-Equal "§1 앞말 '던전' 의 '클리' 는 뺌" (Get-SampleText -Text '추천던전클리어') 'field-candidate/'
Check-Equal "§1 앞말 '심층던전' 의 '클리' 는 뺌" (Get-SampleText -Text '추천심층던전클리어') 'field-candidate/'
Check-Equal "§1 앞말 '사냥터' 의 '클리' 는 뺌" (Get-SampleText -Text '추천사냥터클리어') 'field-candidate/'
Check-Equal "§1 진행 분수가 붙은 '클리' 는 뺌(공지가 앞말을 가린 꼴)" (Get-SampleText -Text '사길드의정기의뢰--클리어3/5') 'field-candidate/'
Check-Equal "§1 분수가 아닌 숫자가 붙은 '클리' 는 조각" (Get-SampleText -Text '--클리어3회') 'hud-undecided/fragment'
Check-Equal "§1 앞 '클리' 는 빠지고 뒤 '클리' 가 남음" (Get-SampleText -Text '던전클리어0/5•바지클리') 'hud-undecided/fragment'
Check-Equal '§1 표지 뒤 조각은 보지 않음' (Get-SampleText -Text '추천[주간목표]모험가길드의정기의뢰허상') 'field-candidate/'
Check-Equal '§1 표지 앞 조각은 봄' (Get-SampleText -Text '허상[주간목표]모험가길드') 'hud-undecided/fragment'
Check-Equal "§1 '[주간' 이 깨져도 '모험가' 가 표지" (Get-SampleText -Text '목표]모험가길드의정기의뢰(2)•바지클리어') 'field-candidate/'
Check-Equal "§1 '부활' 만은 조각 아님" (Get-SampleText -Text '추천부활의서') 'field-candidate/'
Check-Equal "§1 '이내' 만은 조각 아님" (Get-SampleText -Text '추천3일이내') 'field-candidate/'
Check-Equal "§1 '부활' 과 '이내' 둘 다" (Get-SampleText -Text '추천부활6회이내') 'hud-undecided/fragment'
Check-Equal '§1 던전 시계(콜론)' (Get-SampleText -Text '06:14퀘스트十') 'hud-undecided/timer'
Check-Equal '§1 던전 시계(점)' (Get-SampleText -Text '11.00퀘스트十') 'hud-undecided/timer'
Check-Equal '§1 던전 시계(가운뎃점)' (Get-SampleText -Text '008•36M퀘스트') 'hud-undecided/timer'
Check-Equal '§1 진행 분수는 시계가 아님' (Get-SampleText -Text '추천요일던전소탕1/3') 'field-candidate/'
Check-Equal '§1 시계도 표지 앞에서만' (Get-SampleText -Text '[주간목표]모험가06:14') 'field-candidate/'
Check-Equal '§1 그 밖 → 필드 후보' (Get-SampleText -Text '추천요일던전소탕•요일던전으로이동') 'field-candidate/'
$sampleObject = Resolve-AbyssLocationSample -Valid $true -HudVisible $true -InDungeonQuest $false -TrackerText '추천'
Check-Equal '§1 객체 반환(문자열 아님 · State · Reason · Text)' ('{0} · {1} · {2}' -f ($sampleObject -is [System.Management.Automation.PSCustomObject]), ($sampleObject -is [string]),
  (@('State', 'Reason', 'Text') | Where-Object { $sampleObject.PSObject.Properties[$_] }).Count) 'True · False · 3'

# ── §2 · §3 진리표 자료 (개발 PC) ──
$imageRoot = Join-Path $projectRoot '던전이미지'
$corpusPath = Join-Path $imageRoot '어비스\20261123_필드표본분류기_진리표\location_corpus.json'
if (-not (Test-Path -LiteralPath $imageRoot)) {
  "SKIP §2 · §3 진리표 자료: 던전이미지 폴더가 없어 건너뜁니다 (로컬 전용 - 개발 PC 외): $imageRoot"
  exit $fails
}
if (-not (Test-Path -LiteralPath $corpusPath)) { "FAIL §2 · §3 준비: 진리표 자료가 없습니다 (던전이미지 는 있음 - 파일 이동이 진리표를 조용히 끄지 않게): $corpusPath"; $fails++; exit $fails }
$corpus = Get-Content -LiteralPath $corpusPath -Raw -Encoding UTF8 | ConvertFrom-Json

# §2 기록 판독문 - 실물 Test-InDungeonQuest 에 판독문을 넣어(판독 함수만 대역) 던전명 판정 · 정규화까지 실물로
$allDungeonKeywordsStatement = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq '$allDungeonKeywords') }) | Select-Object -First 1
if ($allDungeonKeywordsStatement) { Invoke-Expression ([string]$allDungeonKeywordsStatement.Extent.Text) }
$rgQuestTracker = @(980, 150, 285, 117)
$ocrKoreanEngine = $null
Invoke-Expression ([string]$functionAsts['Test-InDungeonQuest'].Extent.Text)
$script:corpusText = ''
function Get-GameRegionOcrText { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine, [switch]$BinaryWhiteText, [switch]$ThrowOnWindowRectFailure) return $script:corpusText }
$stringMismatch = @()
$stringStates = @{}
foreach ($stringRow in @($corpus.strings)) {
  $script:corpusText = [string]$stringRow.text
  $questVisible = [bool](Test-InDungeonQuest -Game $null)
  $result = Resolve-AbyssLocationSample -Valid $true -HudVisible $true -InDungeonQuest $questVisible -TrackerText $script:lastQuestTrackerText
  $stringStates[$stringRow.id] = $result.State
  if (('{0}/{1}' -f $result.State, $result.Reason) -ne ('{0}/{1}' -f $stringRow.expect_state, $stringRow.expect_reason)) { $stringMismatch += [string]$stringRow.id }
}
Check-Equal '§2 기록 판독문 103개: 기준 구현과 같은 상태 · 사유 (다른 행 번호)' $(if ($stringMismatch.Count -eq 0) { '0' } else { $stringMismatch -join ',' }) '0'
Check-Equal '§2 개수' @($corpus.strings).Count 103
$fieldStrings = @($corpus.strings | Where-Object { $_.truth -eq 'field' })
$insideStrings = @($corpus.strings | Where-Object { $_.truth -eq 'inside' })
Check-Equal '§2 필드 판독문 14개 → 모두 필드 후보' ('{0}/{1}' -f @($fieldStrings | Where-Object { $stringStates[$_.id] -eq 'field-candidate' }).Count, $fieldStrings.Count) '14/14'
Check-Equal '§2 던전 안 판독문 89개 → 필드 후보 5개 (지금 규칙이면 64)' ('{0}/{1}' -f @($insideStrings | Where-Object { $stringStates[$_.id] -eq 'field-candidate' }).Count, $insideStrings.Count) '5/89'

# §3 그림 재생 - 워커 판독 경로 그대로(사망 퇴장 시험 §2 꼴): 워커 함수 · 안전한 최상위 대입을 올리고 캡처의 화면 취득 한 줄만 그림 복사
$ocrUnavailable = ''
try {
  Add-Type -AssemblyName System.Drawing
  Add-Type -AssemblyName System.Runtime.WindowsRuntime
  [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
  [Windows.Graphics.Imaging.BitmapPixelFormat, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
  [Windows.Globalization.Language, Windows.Globalization, ContentType=WindowsRuntime] | Out-Null
  [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null
  $asTaskMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 } | Select-Object -First 1
  $replayKoreanEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('ko')))
  $replayEnglishEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('en-US')))
} catch { $ocrUnavailable = $_.Exception.Message }
if ((-not $replayKoreanEngine) -or (-not $replayEnglishEngine)) {
  "SKIP §3 그림 재생: ko · en-US OCR 엔진을 만들 수 없어 건너뜁니다 (언어 팩 없음) $ocrUnavailable"
  exit $fails
}
foreach ($functionName in @($functionAsts.Keys)) { Invoke-Expression ([string]$functionAsts[$functionName].Extent.Text) }
$config = $null
function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }
function Get-ConfigInteger { param([object]$Root, [string[]]$Path, $Default, $Minimum, $Maximum) return $Default }
function Get-ConfigBoolean { param([object]$Root, [string[]]$Path, $Default) return $Default }
$UNSAFE_RIGHT = 'Mutex|Start-Process|Add-Type|New-Item|Set-Content|Out-File|Add-Content|Remove-Item|Register-|Start-Job|WriteAll|Copy-Item|Move-Item|Invoke-|\bexit\b|\[HoneyNogi|Get-Process|Stop-Process|ComObject|\.Open\(|ReadAllText|Get-Content|ConvertFrom-Json|New-Object\s+System\.IO'
foreach ($statement in $workerAst.EndBlock.Statements) {
  if ($statement -isnot [System.Management.Automation.Language.AssignmentStatementAst]) { continue }
  if ($statement.Left.Extent.Text -eq '$null') { continue }
  if ($statement.Right.Extent.Text -match $UNSAFE_RIGHT) { continue }
  try { Invoke-Expression $statement.Extent.Text } catch { }
}
$ErrorActionPreference = 'Continue'
$ocrKoreanEngine = $replayKoreanEngine
$ocrEnglishEngine = $replayEnglishEngine
Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static int WindowWidth, WindowHeight;
  public static bool GetWindowRect(IntPtr hWnd, out RECT rect) { rect = new RECT(); rect.Right = WindowWidth; rect.Bottom = WindowHeight; return true; }
  public static bool IsIconic(IntPtr hWnd) { return false; }
}
'@
$fakeGame = [System.Diagnostics.Process]::GetCurrentProcess()
$captureSource = [string]$functionAsts['Get-GameRegionCapture'].Extent.Text
$screenCopyLine = '$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)'
Check-Equal '§3 재생 전제: 워커 캡처 본문의 화면 취득 줄 1곳 (그 줄만 그림 복사로 바꿈)' ([regex]::Matches($captureSource, [regex]::Escape($screenCopyLine))).Count 1
$script:replayWindow = $null
function Copy-ReplayRegion {
  param($Graphics, [int]$Left, [int]$Top, [int]$Width, [int]$Height)
  $Graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
  $Graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $Graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $Graphics.DrawImage($script:replayWindow, (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)), (New-Object System.Drawing.Rectangle($Left, $Top, $Width, $Height)), [System.Drawing.GraphicsUnit]::Pixel)
}
Invoke-Expression ($captureSource.Replace($screenCopyLine, 'Copy-ReplayRegion -Graphics $sourceGraphics -Left $cropLeft -Top $cropTop -Width $cropWidth -Height $cropHeight'))
function Test-BlankCapture { param($Bitmap) return $false }
function Register-CaptureSuccess { $script:screenCaptureFailing = $false }
function Register-CaptureFailure { param($GameWindowIssue) $script:captureFailSerial++; $script:screenCaptureFailing = $true }
function Write-RunLog { param([string]$Message) }
$script:captureFailSerial = 0

$missingImages = @()
$imageMismatch = @()
$imageStates = @{}
$sha1 = [System.Security.Cryptography.SHA1]::Create()
foreach ($imageRow in @($corpus.images)) {
  $imagePath = Join-Path $imageRoot ([string]$imageRow.rel)
  if (-not (Test-Path -LiteralPath $imagePath)) { $missingImages += [string]$imageRow.id; continue }
  if ($script:replayWindow) { $script:replayWindow.Dispose(); $script:replayWindow = $null }
  $script:replayWindow = New-Object System.Drawing.Bitmap($imagePath)
  [HoneyNogiInput]::WindowWidth = $script:replayWindow.Width; [HoneyNogiInput]::WindowHeight = $script:replayWindow.Height
  $script:screenCaptureFailing = $false
  $serialBefore = $script:captureFailSerial
  $hudVisible = [bool](Test-HomeEndEscHud -Game $fakeGame)
  $questVisible = [bool](Test-InDungeonQuest -Game $fakeGame)
  $trackerText = [string]$script:lastQuestTrackerText
  $sampleValid = (-not $script:screenCaptureFailing) -and ($script:captureFailSerial -eq $serialBefore)
  $result = Resolve-AbyssLocationSample -Valid $sampleValid -HudVisible $hudVisible -InDungeonQuest $questVisible -TrackerText $trackerText
  $imageStates[$imageRow.id] = $result.State
  if (('{0}/{1}' -f $result.State, $result.Reason) -ne ('{0}/{1}' -f $imageRow.expect_state, $imageRow.expect_reason)) {
    $textHash = (($sha1.ComputeHash([Text.Encoding]::UTF8.GetBytes($trackerText)) | ForEach-Object { $_.ToString('x2') }) -join '')
    $imageMismatch += ('{0}({1})' -f $imageRow.id, $(if ($textHash -eq [string]$imageRow.text_sha1) { '판독문 같음 - 분류 차이' } else { '판독문이 측정 때와 다름' }))
  }
}
if ($script:replayWindow) { $script:replayWindow.Dispose() }
Check-Equal '§3 목록 그림이 모두 있음 (없는 행 번호)' $(if ($missingImages.Count -eq 0) { '0' } else { $missingImages -join ',' }) '0'
Check-Equal '§3 그림 재생: 기준 구현과 같은 상태 · 사유 (다른 행)' $(if ($imageMismatch.Count -eq 0) { '0' } else { $imageMismatch -join ',' }) '0'
Check-Equal '§3 개수' @($corpus.images).Count 266
$fieldHudImages = @($corpus.images | Where-Object { ($_.truth -eq 'field') -and $_.hud })
Check-Equal '§3 필드 HUD 보임 136장 → 필드 후보 134 (빈 판독 2장은 미정)' ('{0}/{1}' -f @($fieldHudImages | Where-Object { $imageStates[$_.id] -eq 'field-candidate' }).Count, $fieldHudImages.Count) '134/136'
$insideCandidates = @($corpus.images | Where-Object { ($_.truth -eq 'inside') -and ($imageStates[$_.id] -eq 'field-candidate') } | ForEach-Object { [string]$_.id } | Sort-Object)
Check-Equal '§3 던전 안 → 필드 후보(남은 오판 - 누적 규칙이 막음) 목록' ($insideCandidates -join ',') 'Nh14m27s04,Nh14m31s35,S006,S071,S106,X138'

exit $fails
