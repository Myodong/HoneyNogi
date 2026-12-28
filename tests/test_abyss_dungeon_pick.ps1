# 어비스 던전을 이름으로 찾아 고르기 진리표 (시즌3 - 2026-12-23 신설)
#
# 관측(2026-12-23 개발 PC 그림 20장 - 던전이미지\어비스\20261223_시즌3_*): 시즌3에서 고르는 화면의 목록 맨 위에 새 던전 셋이 들어왔습니다. 던전마다 정해 둔 자리
# (956,157 · 272 · 387)를 누르던 옛 방식은 이제 고르지 않은 던전(신전 · 닻 · 요람)을 열고, 상세 화면 확인은 [입장하기] 만 보이면 통과해 그대로 들어갔습니다.
# 새 방식은 목록에서 이름을 찾아 누르고, 안 보이면 목록을 끌어 찾고, 다른 던전이 열리면 들어가지 않습니다.
# 이 파일은 판정과 회전을 가짜 화면 · 가짜 시계로 보고, 실제 그림은 tests\test_abyss_dungeon_pick_offline.ps1 이 봅니다.
#   ① 던전 표 : 워커 표 = 패널 표(이름 · 차례) · 조각은 자기 이름에만 있음 · 패널이 고르게 하는 것은 워커가 모두 받음
#   ② 순수 판정 : 이름 알아보기 · 목록 낱말 → 카드 · 끌 자리(목록이 움직인 거리 0 ~ 193 전부) · 난이도 낱말 → 알약
#   ③ Open-AbyssDungeonDetail 회전 : 찾기 · 멎기 기다림 · 끌기 · 다시 누르기 · 다른 던전 · 이름 못 읽음 · 조작 양보 · 캡처 실패 · 월요일 팝업
#   ④ Invoke-AbyssListDrag 입력 : 누름 1 · 뗌 1(무슨 일이 있어도) · 전송 조건
#   ⑤ Find-AbyssDifficultyPoint 회전 : 배율 차례 · 다시 읽기 5번 · 화면이 바뀌었으면 던전 확인
#   ⑥ 부르는 쪽 : 결과별 멈춤 · 월요일 팝업이 먼저 · 들어가기 전(첫머리 · 난이도를 못 찾은 뒤)의 다른 던전 정지 · 난이도를 못 찾았을 때 커스텀은 멈춤 / 그 밖은 진행 ·
#      탭 네 자리의 이름표 · 입장 단추 세 곳의 재클릭 조건
#   ⑦ 패널 : 시즌 표기 왕복 · 던전별 난이도 · 옛 난이도(지옥) 바꿈 · 고르는 이벤트 연결 · 단일 설정 저장 → 불러오기 · 커스텀 [추가]
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$root = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $root 'mabinogi_run_once.ps1'
$guiPath = Join-Path $root 'mabinogi_gui.ps1'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -ceq "$Expected") { "OK   $Name" }
  else { "FAIL $Name : 실제 [$Actual] 기대 [$Expected]"; $script:fails++ }
}

# ── 운영 코드 추출 (사본 재구현 금지) ──
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
$guiAst = [System.Management.Automation.Language.Parser]::ParseFile($guiPath, [ref]$null, [ref]$null)
$workerFunctions = @{}
foreach ($functionNode in $workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
  if (-not $workerFunctions.ContainsKey($functionNode.Name)) { $workerFunctions[$functionNode.Name] = $functionNode }
}
$guiFunctions = @{}
foreach ($functionNode in $guiAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
  if (-not $guiFunctions.ContainsKey($functionNode.Name)) { $guiFunctions[$functionNode.Name] = $functionNode }
}
function Get-AssignText {
  # 그 이름에 처음 값을 넣는 문장의 글 (상수를 시험에 다시 박지 않음)
  param($Ast, [string]$Left)
  $assign = $Ast.Find({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq $Left) }, $true)
  if (-not $assign) { throw "소스에서 $Left 대입을 찾지 못했습니다" }
  return [string]$assign.Extent.Text
}
function Get-ExitTexts { param($Node) @($Node.FindAll({ param($inner) $inner -is [System.Management.Automation.Language.ExitStatementAst] }, $true) | ForEach-Object { $_.Extent.Text }) -join ',' }
function Get-ExitCount { param($Node) @($Node.FindAll({ param($inner) $inner -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count }

foreach ($constantName in @('$abyssDungeonTable', '$rgAbyssDungeonList', '$abyssListCardX', '$abyssListDragDistance', '$allDungeonKeywords')) {
  Invoke-Expression (Get-AssignText $workerAst $constantName)
}
$rgDifficultyTabs = @(30, 120, 500, 90)
$PICK_FUNCTIONS = @('Resolve-AbyssDungeonName', 'Resolve-AbyssDungeonCards', 'Resolve-AbyssListDragStart', 'Resolve-AbyssDifficultyPills', 'Find-AbyssDifficultyPoint',
  'Open-AbyssDungeonDetail', 'Get-AbyssOtherDetailName', 'ConvertFrom-AbyssCustomItemSpec',
  'New-AbyssMemberClock', 'Update-AbyssMemberClockFreeze', 'Set-AbyssMemberClock', 'Test-AbyssMemberClockExpired', 'Get-FreezeAdjustedDeadline', 'Get-YieldAdjustedDeadline', 'Get-CaptureFailTotalMs')
# 같은 프로세스에서 부르므로 exit 가 들면 단언 없이 끝나 통과로 보입니다 - 정의하기 전에 셉니다
$pickExits = @($PICK_FUNCTIONS | Where-Object { Get-ExitCount $workerFunctions[$_] })
Check-Equal '추출: 회전 · 판정 함수 안 exit 0' ($pickExits -join ', ') ''
if ($pickExits.Count -gt 0) { exit 1 }
foreach ($pickName in $PICK_FUNCTIONS) { Invoke-Expression $workerFunctions[$pickName].Extent.Text }

# ── ① 던전 표 ──
$workerTable = $abyssDungeonTable
$tableNames = @($workerTable.Keys)
Check-Equal '① 던전 여섯 - 게임 글자 그대로 · 목록에 보이는 차례' ($tableNames -join ' / ') '해저에 버려진 신전 / 환영의 닻 / 진홍의 요람 / 허상의 정박지 / 광기의 동굴 / 흩어진 물길'
$crossHits = @(foreach ($pieceOwner in $tableNames) { foreach ($otherName in $tableNames) {
      if (($otherName -replace '\s', '').Contains([string]$workerTable[$pieceOwner]) -ne ($otherName -eq $pieceOwner)) { "$pieceOwner → $otherName" } } })
Check-Equal '① 조각은 자기 이름에만 있음 (빈칸 뺀 이름 6 x 조각 6)' ($crossHits -join ', ') ''
# 고른 던전의 조각을 정하는 문장의 원문: 표에 없는 이름은 이름 전체라 화면의 다른 글에 걸리지 않음
$matchText = Get-AssignText $workerAst '$dungeonMatch'
foreach ($matchRow in @(@('해저에 버려진 신전', '신전'), @('환영의 닻', '환영의'), @('허상의 정박지', '정박'), @('미등록 던전', '미등록던전'), @('신전', '신전'))) {
  $selectedDungeon = $matchRow[0]; Invoke-Expression $matchText
  Check-Equal "① 고른 던전 '$($matchRow[0])' 의 조각 = '$($matchRow[1])'" $dungeonMatch $matchRow[1]
}
Check-Equal '① 던전 안 추적기 · 화면 판정이 쓰는 조각 목록 = 표의 조각' ($allDungeonKeywords -join ',') (@($workerTable.Values) -join ',')
# 던전 안 판정: '신전' · '요람' 은 보통 낱말이라 이름의 앞 글자나 '클리어' 에 붙어 읽힌 것만 셉니다 (2026-12-24). 글은 저장된 그림에서 읽힌 그대로입니다
# (다른 것 셋: '<신전>' 은 바로 옆 카드 칸의 글 · '진홍으 요람' 은 만든 글 · '요람이…' 는 별명의 뒤를 줄임)
Invoke-Expression $workerFunctions['Test-InDungeonQuest'].Extent.Text
$rgQuestTracker = @(0, 0, 0, 0); $ocrKoreanEngine = $null; $script:lastQuestTrackerText = ''
function Get-GameRegionOcrText { return $script:trackerRead }
foreach ($trackerRow in @(
    @('뮈스트 十 十 해저에 H{려진 신전 클리어 • 부활 3회', 'True', '새 던전 안'), @('뮈스트 十 수 해저에 H{려즈! 신전 클리어 • 부활 3회', 'True', "앞 글자 '진' 이 깨짐"),
    @('뮈스트 十 수 해저에 H{려진 신전 리어 • 부활3회', 'True', "뒤 글자 '클' 이 깨짐"), @('뮈스트 十 수 진홍의 요람 클리어 • 부활3회', 'True', '새 던전 안'),
    @('十 十 진홍의 요람 들리 • 부활3회', 'True', "뒤 글자 '클' 이 깨짐"), @('수 진홍으 요람 클리어 • 부활3회', 'True', "앞 글자 '의' 가 깨짐 - 정박지에서 읽힌 '허상으 정박지' 를 옮겨 만든 글"),
    @('뮈스트 十 수 환영의 클리어 • 부활 3회', 'True', "새 던전 안 - '닻' 은 안 읽힘"),
    @('수 허상의 정박지 클리어 • 부활 6회 이내로 클리어 [주간 목표] 모험가 길드의', 'True', '옛 던전 안'), @('01029뮈스트十수허상의경박자클리어부활6회이내로클i', 'False', '던전 안인데 이름이 깨짐'),
    @("<떠리= 『뢰리 .단후* '요람이… ^추천 스트 十 트목표] 드험가 길드의 정기 의뢰", 'False', "필드 - 옆 사람의 별명이 '요람이…' 로 읽힘"), @('-자니<신전s수[주간토들꽃보다뜨거운!', 'False', "필드 - 옆 사람 길드 '<신전>'"),
    @('[주간 목표] 모험가 길드의 정기 의뢰', 'False', '필드'), @('', 'False', '빈 판독'))) {
  $script:trackerRead = $trackerRow[0]
  Check-Equal "① 던전 안 판정 '$($trackerRow[0])' ($($trackerRow[2]))" (Test-InDungeonQuest -Game $null) $trackerRow[1]
}

# ── ② 순수 판정 ──
foreach ($nameRow in @(
    @('해저에버려진신전', '해저에 버려진 신전'), @('해저에 버려진 신전', '해저에 버려진 신전'), @('환영의닻', '환영의 닻'), @('환영의', '환영의 닻'), @('진홍의요람', '진홍의 요람'),
    @('허상의정박지', '허상의 정박지'), @('광기의동굴', '광기의 동굴'), @('흩어진물길', '흩어진 물길'), @('허상의 정 박지', '허상의 정박지'), @('61상의징박지', ''), @('어비스', ''), @('닻', ''), @('동굴', ''), @('', ''))) {
  Check-Equal "② 이름 '$($nameRow[0])' → '$($nameRow[1])'" (Resolve-AbyssDungeonName -Text $nameRow[0]) $nameRow[1]
}
function New-Words { param([string]$Text) @($Text -split ' ' | Where-Object { $_ } | ForEach-Object { if ($_ -match '^(.*)@(\d+),(\d+)$') { @{ Text = $Matches[1]; X = [int]$Matches[2]; Y = [int]$Matches[3] } } }) }
function Format-Cards { param($Cards) (@($Cards) | ForEach-Object { "$($_.Name)@$($_.Y)" }) -join ' / ' }
# 실제 판독 낱말 (2026-12-23 그림 · 배율 3 · 기준좌표)
$wordsTop = New-Words '신전@858,178 환영의@743,292 요람@796,406 정박@805,568 광기@743,682'
$wordsBottom = New-Words '요람@796,214 정박@805,375 광기@743,489 물길@796,604'
Check-Equal '② 목록 맨 위 그림 → 다섯 던전과 높이' (Format-Cards (Resolve-AbyssDungeonCards -Words $wordsTop)) '해저에 버려진 신전@178 / 환영의 닻@292 / 진홍의 요람@406 / 허상의 정박지@568 / 광기의 동굴@682'
Check-Equal '② 목록 맨 아래 그림 → 네 던전과 높이' (Format-Cards (Resolve-AbyssDungeonCards -Words $wordsBottom)) '진홍의 요람@214 / 허상의 정박지@375 / 광기의 동굴@489 / 흩어진 물길@604'
Check-Equal '② 낱말 차례가 뒤섞여도 위에서 아래로 · 같은 던전은 처음 것만 · 모르는 낱말 · 빈 낱말은 뺌' `
  (Format-Cards (Resolve-AbyssDungeonCards -Words (@(New-Words '물길@796,604 시즌2@700,150 정박@805,375 정박@806,376 광기@743,489') + @($null)))) '허상의 정박지@375 / 광기의 동굴@489 / 흩어진 물길@604'
Check-Equal '② 낱말 없음 → 카드 0' (@(Resolve-AbyssDungeonCards -Words @()).Count) 0

$LIST_Y = [ordered]@{ '해저에 버려진 신전' = 178; '환영의 닻' = 292; '진홍의 요람' = 406; '허상의 정박지' = 568; '광기의 동굴' = 682; '흩어진 물길' = 797 }   # 맨 위에 있을 때의 이름 높이 (그림으로 잼)
$LIST_TRAVEL = 193                                                                                                                                              # 목록 전체가 움직이는 거리 (그림으로 잼)
$LIST_VIEW = @(120, 692)                                                                                                                                        # 이름이 다 보이는 높이
function Get-ListCards {
  param([int]$Offset)
  $visible = @()
  foreach ($listName in $LIST_Y.Keys) {
    $nameY = [int]$LIST_Y[$listName] - $Offset
    if ($nameY -ge $LIST_VIEW[0] -and $nameY -le $LIST_VIEW[1]) { $visible += , @{ Name = [string]$listName; Y = $nameY } }
  }
  return $visible
}
$dragMisses = @(foreach ($listOffset in 0..$LIST_TRAVEL) {
    $sweepCards = @(Get-ListCards $listOffset)
    foreach ($sweepDown in @($true, $false)) {
      $grabAt = Resolve-AbyssListDragStart -Cards $sweepCards -Down $sweepDown
      $endAt = $(if ($null -eq $grabAt) { $null } elseif ($sweepDown) { $grabAt - $abyssListDragDistance } else { $grabAt + $abyssListDragDistance })
      # 잡을 이름이 있고, 끝 자리가 목록 안이고, 한 번에 목록 끝까지 갈 만큼 긴지
      if ($null -eq $grabAt -or @($sweepCards | Where-Object { $_.Y -eq $grabAt }).Count -ne 1 -or $endAt -lt 110 -or $endAt -gt 700) { "$listOffset/$sweepDown/$grabAt" }
    }
  })
Check-Equal '② 끌 자리: 이름이 모두 읽히면 목록이 움직인 거리 0 ~ 193 모두에서 두 방향 다 잡을 이름이 있고 끝 자리가 목록 안' ($dragMisses -join ' ') ''
# 실제로 끄는 것은 찾는 던전의 이름이 안 보일 때뿐입니다. 그 이름을 빼고 세면 정박지를 찾을 때만 27 ~ 41 에서 아래로 잡을 이름이 없습니다 - 그때는 끌지 않고 다시 읽습니다
$dragGaps = @(foreach ($gapTarget in $LIST_Y.Keys) { foreach ($gapDown in @($true, $false)) {
      $gapOffsets = @(foreach ($listOffset in 0..$LIST_TRAVEL) {
          if ($null -eq (Resolve-AbyssListDragStart -Cards @(Get-ListCards $listOffset | Where-Object { $_.Name -ne $gapTarget }) -Down $gapDown)) { $listOffset } })
      if ($gapOffsets.Count -gt 0) { "$gapTarget $(if ($gapDown) { '아래로' } else { '위로' }) $($gapOffsets[0])~$($gapOffsets[-1]) $($gapOffsets.Count)곳" } } })
Check-Equal '② 끌 자리: 찾는 던전의 이름을 빼고 세었을 때 잡을 이름이 없는 거리' ($dragGaps -join ' / ') '허상의 정박지 아래로 27~41 15곳'
Check-Equal '② 한 번 끄는 거리가 목록이 움직이는 거리보다 긺 (한 번이면 끝까지)' ($abyssListDragDistance -gt $LIST_TRAVEL) 'True'
Check-Equal '② 끌 자리: 맨 위 그림에서 아래로 = 정박지 568 / 맨 아래 그림에서 위로 = 요람 214' `
  ("$(Resolve-AbyssListDragStart -Cards (Resolve-AbyssDungeonCards -Words $wordsTop) -Down $true)/$(Resolve-AbyssListDragStart -Cards (Resolve-AbyssDungeonCards -Words $wordsBottom) -Down $false)") '568/214'
Check-Equal '② 끌 자리: 이름이 하나도 없으면 $null (빈 자리를 잡지 않음)' ($null -eq (Resolve-AbyssListDragStart -Cards @() -Down $true)) 'True'
# 이름이 하나만 읽힌 회전: 끝 자리가 목록 밖으로 나가면 잡지 않고 기다립니다
foreach ($singleRow in @(@(320, '없음', '320'), @(400, '400', '400'), @(500, '500', '없음'), @(660, '없음', '없음'), @(120, '없음', '없음'))) {
  $singleCards = @(@{ Name = '허상의 정박지'; Y = $singleRow[0] })
  $singleDown = Resolve-AbyssListDragStart -Cards $singleCards -Down $true; $singleUp = Resolve-AbyssListDragStart -Cards $singleCards -Down $false
  Check-Equal "② 끌 자리: 이름이 $($singleRow[0]) 에 하나뿐 → 아래로 $($singleRow[1]) · 위로 $($singleRow[2])" "$(if ($null -eq $singleDown) { '없음' } else { $singleDown })/$(if ($null -eq $singleUp) { '없음' } else { $singleUp })" "$($singleRow[1])/$($singleRow[2])"
}

function Format-Pills { param($Words) (@(Resolve-AbyssDifficultyPills -Words $Words) | ForEach-Object { "$($_.Name)@$($_.X)" }) -join ' / ' }
# 실제 판독 낱말 (저장된 상세 화면 162장에서 고른 꼴 - 창 크기 · 던전 · 입장 방식이 다름)
foreach ($pillRow in @(
    @('새 던전 1272', '입문@78,174 어려움@150,176', '입문@78 / 어려움@150'),
    @('1272 네 난이도', '입문@78,179 어려움@150,179 매우@222,179 어려움@259,179 매우@331,179 어려움2@373,179', '입문@78 / 어려움@150 / 매우 어려움@259 / 매우 어려움2@373'),
    @('1908 네 난이도 + 지옥1', '입문@71,164 어려움@136,164 매우@200,164 어려움@234,164 매우@299,164 어려움2@337,164 지옥1@409,164', '입문@71 / 어려움@136 / 매우 어려움@234 / 매우 어려움2@337'),
    @('지옥만 있던 때(함께하기)', '입문@78,179 어려움@150,179 매우@222,179 어려움@259,179 지목1@334,179', '입문@78 / 어려움@150 / 매우 어려움@259'),
    @('다른 PC 의 세로 배치 + 지옥1 (제보 그림 - 매우 어려움의 두 낱말이 나뉘어 읽힘)', '입문@64,149 어려움@121,149 매우@179,149 어려움@209,149 지옥1@269,149', '입문@64 / 어려움@121 / 매우 어려움@209'),
    @('배율 2 의 잡음 섞임', '0@58,136 0-@98,140 입문@78,179 어려움@150,179', '입문@78 / 어려움@150'),
    @("'입문' 을 놓친 회전", '어려움@136,156 매우@202,157 어려움@236,156', '어려움@136 / 매우 어려움@236'),
    @("'2' 가 떨어진 매우 어려움2", '입문@78,179 어려움@150,179 매우@222,179 어려움@259,179 매우@331,179 어려움@366,179 2@395,179', '입문@78 / 어려움@150 / 매우 어려움@259 / 매우 어려움2@366'),
    @("'입문' 이 제자리 밖", '입문@200,179 어려움@150,179', '어려움@150'),
    @('같은 난이도가 두 번 읽힘 - 처음 것만', '어려움@150,179 어려움@160,140', '어려움@150'),
    @('낱말 없음', '', ''))) {
  Check-Equal "② 난이도 $($pillRow[0])" (Format-Pills (New-Words $pillRow[1])) $pillRow[2]
}

# ── ③ 회전: 가짜 화면 · 가짜 시계 ──
$game = $null; $ocrKoreanEngine = 'ko'; $timeoutDetail = 15
$script:startTime = [datetime]'2026-12-23T22:00:00'
function Get-Date { return $script:vclock }
function Step-Clock {
  param([double]$Milliseconds)
  $script:vclock = $script:vclock.AddMilliseconds($Milliseconds)
  if (($script:vclock - $script:startTime).TotalSeconds -gt 900) { throw '__끝나지 않음__' }
  $world = $script:world
  if ($world -and $world.OpenAt -and $script:vclock -ge $world.OpenAt) { $world.Detail = $world.OpenName; $world.OpenAt = $null }
}
function Start-Sleep { param([int]$Milliseconds = 0, [int]$Seconds = 0) Step-Clock ($Milliseconds + $Seconds * 1000) }
function Register-Fail {
  param([string]$Cause = 'copyFailed')
  $script:captureFailSerial++; $script:captureLossSerial++; $script:captureFailCause = $Cause
  if (-not $script:screenCaptureFailing) { $script:screenCaptureFailing = $true; $script:captureFailingSince = $script:vclock }
}
function Register-Back {
  if ($script:screenCaptureFailing) { $script:captureFailTotalMs += ($script:vclock - $script:captureFailingSince).TotalMilliseconds; $script:screenCaptureFailing = $false; $script:captureFailingSince = $null }
}
function Register-CoverWait {
  # 다른 창이 걷히기를 기다림 (2026-12-27 '다른 창' 설계 4.1): 시계 · 총 장부 · 판독 번호만 오르고 손댐 장부 · 끊김 번호는 그대로. 그 뒤의 첫 누르기는 한 번 물립니다(진짜 읽는 입구와 같음)
  param([double]$Milliseconds)
  Step-Clock $Milliseconds; $script:userYieldTotalMs += $Milliseconds; $script:captureFailSerial++; $script:clickHoldAfterWait = $true
}
function New-World {
  # 고르는 화면 하나. Offset = 목록이 내려간 거리 · Detail = 열린 상세 화면의 제목 글('' = 고르는 화면 · '?' = 이름이 안 읽히는 상세 화면) · Hidden = 안 읽히는 이름 ·
  # WaitReads = 다음 판독 N번이 다른 창이 걷히기를 기다렸다 읽음 · WaitTouchMs = 그때 사람이 게임을 눌러 걷은 만큼(손댐 장부도 오름) · CoverUntil = 누르려다 가려져 물러난 뒤 걷히는 때 ·
  # ListOff = 고르는 화면도 상세 화면도 아님 · OnTurn = 그 회전의 판독 직전에 부르는 조각(회전 번호) · ShowFocus = 게임을 앞으로 가져온 일도 적음
  @{ Offset = 0; Detail = ''; OpenAt = $null; OpenName = ''; OpenDelayMs = 1200; OpenAs = $null; Hidden = @(); ListOff = $false; Popup = $false; LostClicks = 0
    ClickResults = @(); DragResults = @(); UserUntil = $null; UserHoldSeconds = 4; CoverUntil = $null; WaitReads = 0; WaitTouchMs = 0; ParkYieldMs = 0; FailReads = 0; FailUntil = $null; BlinkReads = 0; ThrowText = ''; OnTurn = $null; ShowFocus = $false }
}
function Read-World {
  # 판독 한 번: 시간이 흐르고, 화면이 끊겼으면 빈 글이 되게 $false 를 돌려줌
  param([int]$Milliseconds)
  Step-Clock $Milliseconds
  $world = $script:world
  if ($world.ThrowText) { $throwText = $world.ThrowText; $world.ThrowText = ''; Register-Fail 'gameWindowGone'; throw $throwText }
  if ($world.WaitReads -gt 0) { $world.WaitReads--; Register-CoverWait 5000; $script:userTouchTotalMs += $world.WaitTouchMs }   # 기다린 뒤 이어서 정상으로 읽음
  if ($world.BlinkReads -gt 0) { $world.BlinkReads--; Register-Fail; Step-Clock 300; Register-Back; return $false }   # 실패했다가 같은 회전에 되살아남
  if ($world.FailUntil -and $script:vclock -lt $world.FailUntil) { Register-Fail; return $false }
  if ($script:screenCaptureFailing) { Register-Back }
  return $true
}
function Move-CursorOutsideGame {
  param($Game)
  $script:turn++
  if ($script:backAt) { $script:readAfterBack += ($script:vclock - $script:backAt).TotalSeconds; $script:backAt = $null }
  if ($script:world.OnTurn) { & $script:world.OnTurn $script:turn }
  if ($script:world.ParkYieldMs -gt 0) { Step-Clock $script:world.ParkYieldMs; $script:userYieldTotalMs += $script:world.ParkYieldMs; $script:userTouchTotalMs += $script:world.ParkYieldMs; $script:world.ParkYieldMs = 0 }
}
function Get-DetailTitleText {
  param($Game)
  if (-not (Read-World 150)) { return '' }
  if ($script:world.Detail -eq '?') { return '' }
  return ($script:world.Detail -replace '\s', '')
}
function Test-AbyssSelectionScreen { param($Game) if (-not (Read-World 250)) { return $false }; return ((-not $script:world.Detail) -and (-not $script:world.ListOff)) }
function Test-DetailScreen { param($Game) if (-not (Read-World 200)) { return $false }; return [bool]$script:world.Detail }
function Test-AbyssWeeklyLootPopup { param($Game) $script:popupReads++; if (-not (Read-World 150)) { return $false }; return [bool]$script:world.Popup }
function Get-GameRegionOcrWords {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale = 3, $Engine)
  $script:listRegions["$ReferenceX,$ReferenceY,$RegionWidth,$RegionHeight/$Scale"] = $true
  if (-not (Read-World 250)) { return @() }
  if ($script:world.Detail -or $script:world.ListOff) { return @() }
  return @(Get-ListCards $script:world.Offset | Where-Object { $script:world.Hidden -notcontains $_.Name } | ForEach-Object { @{ Text = [string]$workerTable[$_.Name]; X = 800; Y = $_.Y } })
}
function Focus-Game { param($Game) if ($script:world.ShowFocus) { $script:events.Add('앞으로 가져옴') } }
function Click-GamePoint {
  param($Game, [int]$ReferenceX, [int]$ReferenceY)
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''; $script:lastClickSkipDetail = ''
  if ($script:clickHoldAfterWait) {
    # 읽다가 기다린 뒤의 첫 누르기 - 진짜 누르기처럼 한 번 건너뜀
    $script:clickHoldAfterWait = $false; $script:lastClickSkipReason = 'user-active'; $script:lastClickSkipDetail = 'stale-read'; $script:events.Add('생략(새로 읽음)')
    return
  }
  $world = $script:world
  $clickResult = 'ok'
  if (@($world.ClickResults).Count -gt 0) { $clickResult = $world.ClickResults[0]; $world.ClickResults = @($world.ClickResults | Select-Object -Skip 1) }
  if ($clickResult -eq 'covered') {
    # 누르려는 순간 다른 창이 가려 물러남 - 까닭은 조작과 같은 'user-active' 이고 이어지는 양보가 걷힐 때까지 기다림 (손댐 장부는 그대로)
    $script:lastClickSkipReason = 'user-active'; $script:lastClickSkipDetail = 'covered'; $world.CoverUntil = $script:vclock.AddSeconds(5); $script:events.Add('생략(가려짐)')
    return
  }
  if ($clickResult -ne 'ok') {
    $script:lastClickSkipReason = $clickResult
    if ($clickResult -eq 'user-active') { $script:lastClickSkipDetail = 'touching'; $world.UserUntil = $script:vclock.AddSeconds($world.UserHoldSeconds) }
    $script:events.Add("생략($clickResult)")
    return
  }
  $script:lastClickPerformed = $true
  $script:events.Add("누름 $ReferenceX,$ReferenceY")
  $script:clickTimes += ($script:vclock - $script:startTime).TotalSeconds; $script:clickTurns += $script:turn
  if ($world.LostClicks -gt 0) { $world.LostClicks--; return }
  $hitCard = @(Get-ListCards $world.Offset | Where-Object { [Math]::Abs($_.Y - $ReferenceY) -le 40 })[0]
  if ($hitCard) { $world.OpenAt = $script:vclock.AddMilliseconds($world.OpenDelayMs); $world.OpenName = $(if ($null -ne $world.OpenAs) { $world.OpenAs } else { $hitCard.Name }) }
}
function Invoke-AbyssListDrag {
  param($Game, [int]$FromY, [int]$ToY)
  $world = $script:world
  $dragResult = 'done'
  if (@($world.DragResults).Count -gt 0) { $dragResult = $world.DragResults[0]; $world.DragResults = @($world.DragResults | Select-Object -Skip 1) }
  $script:events.Add($(if ($dragResult -eq 'done') { "끌기 $FromY→$ToY" } else { "끌기 안 됨($dragResult)" }))
  if ($dragResult -eq 'done') { Step-Clock 2100; $world.Offset = [Math]::Max(0, [Math]::Min($LIST_TRAVEL, $world.Offset + ($FromY - $ToY))) }
  elseif ($dragResult -eq 'user-active') { $world.UserUntil = $script:vclock.AddSeconds($world.UserHoldSeconds) }
  else { Step-Clock 500 }
  return $dragResult
}
function Test-UserRecentlyActive { return ([bool]$script:world.UserUntil -and $script:vclock -lt $script:world.UserUntil) }
function Wait-UserYieldEnd {
  param($Game, [string]$Context)
  if ($script:world.CoverUntil -and $script:vclock -lt $script:world.CoverUntil) {
    $script:events.Add('걷히기 기다림'); $script:userYieldTotalMs += ($script:world.CoverUntil - $script:vclock).TotalMilliseconds; $script:vclock = $script:world.CoverUntil; $script:world.CoverUntil = $null
    return
  }
  if (-not (Test-UserRecentlyActive)) { return }
  $yieldStart = $script:vclock
  $script:events.Add('양보')
  $script:vclock = $script:world.UserUntil
  $script:userYieldTotalMs += ($script:vclock - $yieldStart).TotalMilliseconds; $script:userTouchTotalMs += ($script:vclock - $yieldStart).TotalMilliseconds
}
function Test-SafeStopDuringCaptureFail { $script:safeStops++ }
function Test-CaptureRecovered {
  param($Game)
  if ($script:world.FailUntil -and $script:vclock -lt $script:world.FailUntil) { return $false }
  Register-Back
  $script:backAt = $script:vclock
  return $true
}
function Write-RunLog { param([string]$Message) $script:logs.Add($Message) }
function Reset-World {
  param($World)
  $script:world = $World; $script:vclock = $script:startTime; $script:turn = 0
  $script:events = New-Object System.Collections.Generic.List[string]; $script:logs = New-Object System.Collections.Generic.List[string]
  $script:clickTimes = @(); $script:clickTurns = @(); $script:backAt = $null; $script:readAfterBack = @(); $script:popupReads = 0; $script:safeStops = 0; $script:listRegions = @{}
  $script:userYieldTotalMs = [double]0; $script:userTouchTotalMs = [double]7000; $script:captureFailTotalMs = [double]0; $script:captureFailSerial = 0; $script:captureLossSerial = 1; $script:captureFailCause = ''   # 두 장부 · 두 번호를 다르게 시작 - 섞어 견주는 잘못이 드러나게
  $script:screenCaptureFailing = $false; $script:captureFailingSince = $null
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''; $script:lastClickSkipDetail = ''; $script:clickHoldAfterWait = $false
}
function Invoke-OpenRow {
  # 한 줄 = 던전 하나를 찾는 실행 하나 → '결과 · 이름 | 일어난 일' (던지면 '던짐 문구')
  param([string]$Dungeon, [scriptblock]$Setup)
  $selectedDungeon = $Dungeon; $dungeonMatch = [string]$workerTable[$Dungeon]
  Reset-World (New-World)
  if ($Setup) { & $Setup $script:world }
  try {
    $opened = @(Open-AbyssDungeonDetail -Game $null)
    $script:lastOpened = $opened[-1]
    $head = $(if ($opened.Count -ne 1) { "출력 $($opened.Count)개 " } else { '' }) + "$($opened[-1].Result) · $($opened[-1].Name)"
  } catch { $script:lastOpened = $null; $head = "던짐 $($_.Exception.Message)" }
  return "$head | $(@($script:events) -join ' ')"
}
function Get-Elapsed { [Math]::Round(($script:vclock - $script:startTime).TotalSeconds, 1) }
$TIMEOUT_LINE = '던짐 {0} 상세 화면 대기 시간이 초과됐습니다.'

Check-Equal '③ 이미 열려 있으면 누르지 않고 통과' (Invoke-OpenRow '허상의 정박지' { param($w) $w.Detail = '허상의 정박지' }) 'opened · 허상의 정박지 | '
# 맨 위에서 바로 보이는 다섯: 끌지 않고 이름 높이를 한 번 누름
foreach ($visibleRow in @(@('해저에 버려진 신전', 178), @('환영의 닻', 292), @('진홍의 요람', 406), @('허상의 정박지', 568), @('광기의 동굴', 682))) {
  Check-Equal "③ 맨 위 목록에서 바로: $($visibleRow[0])" (Invoke-OpenRow $visibleRow[0] $null) "opened · $($visibleRow[0]) | 누름 956,$($visibleRow[1])"
}
Check-Equal '③ 읽은 자리 = 목록 칸 하나 · 배율 3' (@($script:listRegions.Keys) -join ' ') "$($rgAbyssDungeonList -join ',')/3"
Check-Equal '③ 누르기 바로 앞에 게임을 앞으로 가져옴' (Invoke-OpenRow '광기의 동굴' { param($w) $w.ShowFocus = $true }) 'opened · 광기의 동굴 | 앞으로 가져옴 누름 956,682'
Check-Equal '③ 누른 줄 로그 (이름 · 기준좌표)' (@($script:logs) -join ' | ') '[어비스] 광기의 동굴 카드 클릭 - 글자 탐색 기준좌표 (956,682)'
Check-Equal '③ 아래에 있는 물길: 한 번 끌어 찾음' (Invoke-OpenRow '흩어진 물길' $null) 'opened · 흩어진 물길 | 끌기 568→318 누름 956,604'
Check-Equal '③ 끈 줄 로그' (@($script:logs)[0]) '[어비스] 흩어진 물길 이(가) 안 보여 던전 목록을 아래로 넘겼습니다 (1/4)'
Check-Equal '③ 맨 아래에 있던 목록에서 신전: 아래로 두 번(더 안 감) 뒤 위로' (Invoke-OpenRow '해저에 버려진 신전' { param($w) $w.Offset = 193 }) `
  'opened · 해저에 버려진 신전 | 끌기 604→354 끌기 604→354 끌기 213→463 누름 956,178'
Check-Equal '③ 목록이 아직 움직이는 중이면 멎을 때까지 누르지 않음' (Invoke-OpenRow '허상의 정박지' { param($w)
    $w.Offset = 150; $w.OnTurn = { param($n) if ($n -eq 2) { $script:world.Offset = 90 } elseif ($n -eq 3) { $script:world.Offset = 30 } elseif ($n -eq 4) { $script:world.Offset = 0 } } }) `
  'opened · 허상의 정박지 | 누름 956,568'
Check-Equal '③ 읽은 높이가 4픽셀 흔들린 것은 멎은 것으로 보고 새 높이를 누름 (둘째 회전)' ("$(Invoke-OpenRow '허상의 정박지' { param($w)
    $w.OnTurn = { param($n) if ($n -eq 2) { $script:world.Offset = 4 } } }) / $($script:clickTurns -join ',')") 'opened · 허상의 정박지 | 누름 956,564 / 2'
Check-Equal '③ 회전마다 5 ~ 8픽셀씩 움직이는 동안은 누르지 않고 멎은 회전에 누름 (여섯째)' ("$(Invoke-OpenRow '허상의 정박지' { param($w)
    $w.OnTurn = { param($n) $script:world.Offset = @(30, 25, 17, 12, 4, 4)[[Math]::Min([int]$n, 6) - 1] } }) / $($script:clickTurns -join ',')") 'opened · 허상의 정박지 | 누름 956,564 / 6'
Check-Equal '③ 한 번 안 읽힌 것은 세었다가 보이면 지움 (안 보임 → 보임 → 안 보임 = 끌지 않음)' (Invoke-OpenRow '허상의 정박지' { param($w)
    $w.OnTurn = { param($n) $script:world.Hidden = $(if ($n -eq 1 -or $n -eq 3) { @('허상의 정박지') } else { @() }) } }) 'opened · 허상의 정박지 | 누름 956,568'
Check-Equal '③ 사이에 안 보인 회전이 끼면 높이를 새로 두 번 봄 (다섯째 회전에 누름)' ($script:clickTurns -join ',') '5'
Check-Equal '③ 이름이 하나도 안 읽히면 끌지도 누르지도 않고 시간 초과' (Invoke-OpenRow '허상의 정박지' { param($w) $w.Hidden = @($LIST_Y.Keys) }) `
  ("$($TIMEOUT_LINE -f '허상의 정박지') | ")
Check-Equal '③ 끝까지 없으면 네 번 끌어 본 뒤 누르지 않고 없음' (Invoke-OpenRow '허상의 정박지' { param($w) $w.Hidden = @('허상의 정박지') }) `
  'missing ·  | 끌기 406→156 끌기 604→354 끌기 213→463 끌기 178→428'
Check-Equal '③ 끌기마다 두 회전을 보고 끔 (2 x 4 + 마지막 2 = 10회전) · 팝업은 첫 끌기 앞에서만 읽음' "$($script:turn)/$($script:popupReads)" '10/2'
Check-Equal '③ 없음일 때 그동안 읽힌 이름' (@($script:lastOpened.Seen) -join ' · ') '해저에 버려진 신전 · 환영의 닻 · 진홍의 요람 · 광기의 동굴 · 흩어진 물길'
Check-Equal '③ 없음일 때 누른 적 없음' ([bool]$script:lastOpened.Pressed) 'False'
Check-Equal '③ 누른 뒤 사람이 만져 처음부터 다시 찾다가 끝까지 없으면 없음' (Invoke-OpenRow '허상의 정박지' { param($w)
    $w.LostClicks = 9; $w.OnTurn = { param($n) if ($n -eq 3) { $script:world.UserUntil = $script:vclock.AddSeconds(3) } elseif ($n -ge 4) { $script:world.Hidden = @('허상의 정박지') } } }) `
  'missing ·  | 누름 956,568 양보 끌기 406→156 끌기 604→354 끌기 213→463 끌기 178→428'
Check-Equal '③ 그때는 누른 적 있음 (부르는 쪽이 "누르지 않았습니다" 를 뺌)' ([bool]$script:lastOpened.Pressed) 'True'
Check-Equal '③ 누른 뒤 이름이 가려져도 끌지 않고 시간 초과 (월요일 팝업 문구는 부르는 쪽이 가림)' (Invoke-OpenRow '허상의 정박지' { param($w)
    $w.LostClicks = 9; $w.OnTurn = { param($n) if ($script:clickTimes.Count -gt 0) { $script:world.Hidden = @('허상의 정박지') } } }) `
  ("$($TIMEOUT_LINE -f '허상의 정박지') | 누름 956,568")
Check-Equal '③ 누른 뒤에는 팝업을 읽지 않음 (판독 수 그대로)' $script:popupReads 0
Check-Equal '③ 눌렀는데 그대로면 5초마다 다시 누름 (한도는 첫 누름부터 15초)' (Invoke-OpenRow '허상의 정박지' { param($w) $w.LostClicks = 9 }) `
  ("$($TIMEOUT_LINE -f '허상의 정박지') | 누름 956,568 누름 956,568 누름 956,568")
$clickGaps = @(for ($gapAt = 1; $gapAt -lt $script:clickTimes.Count; $gapAt++) { $script:clickTimes[$gapAt] - $script:clickTimes[$gapAt - 1] })
Check-Equal '③ 다시 누르는 사이가 모두 5초 이상' (@($clickGaps | Where-Object { $_ -lt 5 }).Count) 0
Check-Equal '③ 첫 누름부터 15초 뒤에 끝남' ([bool]((Get-Elapsed) -ge ($script:clickTimes[0] + 15) -and (Get-Elapsed) -lt ($script:clickTimes[0] + 17))) 'True'

# 다른 던전 · 이름 못 읽음
Check-Equal '③ 다른 던전이 열렸으면(두 번 이어) 멈춤' (Invoke-OpenRow '허상의 정박지' { param($w) $w.OpenAs = '환영의 닻' }) 'other · 환영의 닻 | 누름 956,568'
Check-Equal '③ 처음부터 다른 던전이 열려 있음' (Invoke-OpenRow '허상의 정박지' { param($w) $w.Detail = '광기의 동굴' }) 'other · 광기의 동굴 | '
Check-Equal '③ 두 번째 회전에 바로 멈춤' $script:turn 2
Check-Equal '③ 다른 이름이 한 번만 보였다 사라지면 그대로 진행' (Invoke-OpenRow '허상의 정박지' { param($w)
    $w.OnTurn = { param($n) $script:world.Detail = $(if ($n -eq 1) { '광기의 동굴' } elseif ($n -eq 2) { '' } else { $script:world.Detail }) } }) 'opened · 허상의 정박지 | 누름 956,568'
Check-Equal '③ 서로 다른 이름이 한 번씩이면 확정하지 않음' (Invoke-OpenRow '허상의 정박지' { param($w)
    $w.OnTurn = { param($n) $script:world.Detail = $(if ($n -eq 1) { '광기의 동굴' } elseif ($n -eq 2) { '환영의 닻' } elseif ($n -eq 3) { '' } else { $script:world.Detail }) } }) 'opened · 허상의 정박지 | 누름 956,568'
Check-Equal '③ 누른 뒤 열린 상세 화면의 이름을 못 읽음(두 번 이어) → 진행하게 알림' (Invoke-OpenRow '환영의 닻' { param($w) $w.OpenAs = '?'; $script:untitledSeen = 0; $w.OnTurn = { param($n) if ($script:world.Detail -eq '?') { $script:untitledSeen++ } } }) 'untitled ·  | 누름 956,292'
Check-Equal '③ 이름 없는 상세 화면을 두 번 보면 바로 알림' $script:untitledSeen 2
Check-Equal '③ 누른 적이 없는데 이름 없는 상세 화면이면 받지 않음 (시간 초과)' (Invoke-OpenRow '환영의 닻' { param($w) $w.Detail = '?' }) "$($TIMEOUT_LINE -f '환영의 닻') | "
Check-Equal '③ 이름이 한 번 안 읽혔다가 읽히면 열림' (Invoke-OpenRow '환영의 닻' { param($w)
    $w.OpenAs = '?'; $w.OnTurn = { param($n) if ($script:world.Detail -eq '?') { $script:untitledTurns++; if ($script:untitledTurns -ge 2) { $script:world.Detail = '환영의 닻' } } }; $script:untitledTurns = 0 }) 'opened · 환영의 닻 | 누름 956,292'

# 조작 양보 (규칙 4)
Check-Equal '③ 누르려는데 조작 중: 끝날 때까지 기다린 뒤 새로 두 번 읽고 누름' (Invoke-OpenRow '허상의 정박지' { param($w) $w.ClickResults = @('user-active') }) 'opened · 허상의 정박지 | 생략(user-active) 양보 누름 956,568'
Check-Equal '③ 그때 누른 회전 = 4 (앞의 높이를 버리고 새로 두 번 읽음)' ($script:clickTurns -join ',') '4'
Check-Equal '③ 조작이 금방 끝나도 같음' ("$(Invoke-OpenRow '허상의 정박지' { param($w) $w.ClickResults = @('user-active'); $w.UserHoldSeconds = 0.3 }) / $($script:clickTurns -join ',')") 'opened · 허상의 정박지 | 생략(user-active) 양보 누름 956,568 / 4'
Check-Equal '③ 조작이 끝난 뒤의 누름은 옛 높이가 아니라 새로 읽은 높이' (Invoke-OpenRow '허상의 정박지' { param($w)
    $w.ClickResults = @('user-active'); $w.OnTurn = { param($n) if ($n -eq 3) { $script:world.Offset = 193 } } }) 'opened · 허상의 정박지 | 생략(user-active) 양보 누름 956,375'
Check-Equal '③ 첫 회전을 읽는 사이 조작이 시작됐으면 그 높이를 버림 (끝난 뒤 새로 두 번 읽고 셋째 회전에 누름)' ("$(Invoke-OpenRow '허상의 정박지' { param($w)
    $w.OnTurn = { param($n) if ($n -eq 1) { $script:world.UserUntil = $script:vclock.AddSeconds(3) } } }) / $($script:clickTurns -join ',')") 'opened · 허상의 정박지 | 양보 누름 956,568 / 3'
Check-Equal '③ 둘째 회전에 커서를 빼다 조작을 기다렸으면 첫 회전의 높이를 버림 (셋째 회전에 누름)' ("$(Invoke-OpenRow '허상의 정박지' { param($w)
    $w.OnTurn = { param($n) if ($n -eq 2) { $script:world.ParkYieldMs = 3000 } } }) / $($script:clickTurns -join ',')") 'opened · 허상의 정박지 | 누름 956,568 / 3'
Check-Equal '③ 누른 뒤 사람이 만졌으면 이름 없는 상세 화면을 우리가 연 것으로 치지 않음' (Invoke-OpenRow '환영의 닻' { param($w)
    $w.LostClicks = 9; $w.OnTurn = { param($n) if ($n -eq 3) { $script:world.UserUntil = $script:vclock.AddSeconds(3) } elseif ($n -ge 4) { $script:world.Detail = '?' } } }) "$($TIMEOUT_LINE -f '환영의 닻') | 누름 956,292 양보"
Check-Equal '③ 커서를 빼다 조작을 기다린 회전도 같음' (Invoke-OpenRow '환영의 닻' { param($w)
    $w.LostClicks = 9; $w.OnTurn = { param($n) if ($n -eq 4) { $script:world.ParkYieldMs = 3000 }; if ($n -ge 4) { $script:world.Detail = '?' } } }) "$($TIMEOUT_LINE -f '환영의 닻') | 누름 956,292"
Check-Equal '③ 조작 양보 시간은 한도에서 빠짐 (40초 조작 뒤에도 찾아 누름)' (Invoke-OpenRow '허상의 정박지' { param($w) $w.UserUntil = $script:vclock.AddSeconds(40) }) 'opened · 허상의 정박지 | 양보 누름 956,568'
Check-Equal '③ 커서가 안 잡혀 못 눌렀으면 다음 회전에 새로 읽고 다시' (Invoke-OpenRow '허상의 정박지' { param($w) $w.ClickResults = @('cursor-not-ready', 'cursor-not-ready') }) `
  'opened · 허상의 정박지 | 생략(cursor-not-ready) 생략(cursor-not-ready) 누름 956,568'
Check-Equal '③ 못 누른 것은 눌렀다고 적지 않음 · 다시 누르기 간격(5초)도 기다리지 않음' "$(@($script:logs | Where-Object { $_.Contains('카드 클릭') }).Count)/$($script:clickTurns -join ',')" '1/4'

# 끌기 결과 셋
Check-Equal '③ 끌기 실패는 세지 않고 다시 (끈 횟수 1)' (Invoke-OpenRow '흩어진 물길' { param($w) $w.DragResults = @('failed') }) 'opened · 흩어진 물길 | 끌기 안 됨(failed) 끌기 568→318 누름 956,604'
Check-Equal '③ 끌기 실패가 이어지면 시간 초과로 끝남 (한도를 다시 재지 않음)' ((Invoke-OpenRow '흩어진 물길' { param($w) $w.DragResults = @('failed') * 60 }) -replace '(끌기 안 됨\(failed\) ?)+', '끌기 안 됨 여럿') "$($TIMEOUT_LINE -f '흩어진 물길') | 끌기 안 됨 여럿"
Check-Equal '③ 끌려는데 조작 중: 기다린 뒤 새로 읽고 끔' (Invoke-OpenRow '흩어진 물길' { param($w) $w.DragResults = @('user-active') }) 'opened · 흩어진 물길 | 끌기 안 됨(user-active) 양보 끌기 568→318 누름 956,604'

# 화면을 못 찍음 (규칙 15)
Check-Equal '③ 화면이 40초 끊겨도 판정 · 누름 없이 기다렸다 이어 감' (Invoke-OpenRow '허상의 정박지' { param($w) $w.OnTurn = { param($n) if ($n -eq 2) { $script:world.FailUntil = $script:vclock.AddSeconds(40) } } }) 'opened · 허상의 정박지 | 누름 956,568'
Check-Equal '③ 되살아난 바로 다음 회전은 읽지 않고 마감만 봄 (2초 뒤부터 읽음)' (@($script:readAfterBack | Where-Object { $_ -lt 2 }).Count) 0
Check-Equal '③ 되살아난 적이 있음' ($script:readAfterBack.Count -ge 1) 'True'
Check-Equal '③ 끊긴 동안 안전 확인을 거침' ($script:safeStops -ge 15) 'True'
Check-Equal '③ 끊기기 전에 본 높이는 버림 (둘째 회전에 끊김 → 되살아난 뒤 두 번 새로 읽고 넷째 회전에 누름)' ($script:clickTurns -join ',') '4'
Check-Equal '③ 누른 뒤 끊겼다 돌아오면 이름 없는 상세 화면을 우리가 연 것으로 치지 않음' (Invoke-OpenRow '환영의 닻' { param($w)
    $w.LostClicks = 9; $w.OnTurn = { param($n) if ($n -eq 4) { $script:world.FailUntil = $script:vclock.AddSeconds(6) }; if ($n -ge 4) { $script:world.Detail = '?' } } }) "$($TIMEOUT_LINE -f '환영의 닻') | 누름 956,292"
Check-Equal '③ 읽는 중 끊겼다 같은 회전에 돌아온 판독으로는 판정하지 않음 (다른 던전 두 번째가 그 회전)' (Invoke-OpenRow '허상의 정박지' { param($w)
    $w.Detail = '광기의 동굴'; $w.OnTurn = { param($n) if ($n -eq 2) { $script:world.BlinkReads = 1 } elseif ($n -ge 3) { $script:world.Detail = '허상의 정박지' } } }) 'opened · 허상의 정박지 | '
Check-Equal '③ 그 회전 앞의 셈도 버림 (다른 던전 → 끊김 → 다른 던전 → 다른 던전 = 넷째 회전에 멈춤)' ("$(Invoke-OpenRow '허상의 정박지' { param($w)
    $w.Detail = '광기의 동굴'; $w.OnTurn = { param($n) if ($n -eq 2) { $script:world.BlinkReads = 1 } } }) / $($script:turn)") 'other · 광기의 동굴 |  / 4'
Check-Equal '③ 창 좌표를 못 읽은 판독 오류(캡처 실패 중)는 동결로 보냄' (Invoke-OpenRow '허상의 정박지' { param($w)
    $w.OnTurn = { param($n) if ($n -eq 2) { $script:world.FailUntil = $script:vclock.AddSeconds(5); $script:world.ThrowText = 'OCR용 게임 창 좌표를 읽지 못했습니다.' } } }) 'opened · 허상의 정박지 | 누름 956,568'
Check-Equal '③ 그 밖의 오류는 그대로 던짐' (Invoke-OpenRow '허상의 정박지' { param($w) $w.OnTurn = { param($n) if ($n -eq 2) { $script:world.ThrowText = '다른 오류' } } }) '던짐 다른 오류 | '
Check-Equal '③ 판독이 회전마다 끊겼다 돌아와도 한도에서 끝남' (Invoke-OpenRow '허상의 정박지' { param($w) $w.OnTurn = { param($n) $script:world.BlinkReads = 1 } }) "$($TIMEOUT_LINE -f '허상의 정박지') | "

# 다른 창이 걷히기를 기다리기만 한 것 (2026-12-27 '다른 창' 설계 7.4 - 나44): 손을 댄 것도 화면이 끊긴 것도 아니라 '우리가 눌렀다' 는 남기고, 그 회전의 판독만 버림
Check-Equal '③ 누른 뒤 읽다가 다른 창을 기다리기만 했으면 이름 없는 상세 화면을 우리가 연 것으로 침' (Invoke-OpenRow '환영의 닻' { param($w)
    $w.LostClicks = 9; $w.OnTurn = { param($n) if ($n -eq 4) { $script:world.WaitReads = 1 }; if ($n -ge 4) { $script:world.Detail = '?' } } }) 'untitled ·  | 누름 956,292'
Check-Equal '③ 기다린 회전의 판독은 세지 않음 (이름 없는 상세 화면을 그 뒤로 두 번 새로 봄 - 여섯째 회전에 알림)' $script:turn 6
Check-Equal '③ 그때 누르기 물림은 풀림 (그 뒤로 두 번 새로 읽은 화면이라 다음 누르기를 물릴 까닭이 없음)' $script:clickHoldAfterWait 'False'
Check-Equal '③ 기다린 그 읽기에서 고른 던전의 이름이 보이면 바로 통과 · 누르기 물림은 풀림' ("$(Invoke-OpenRow '환영의 닻' { param($w) $w.Detail = '환영의 닻'; $w.WaitReads = 1 }) / $($script:clickHoldAfterWait)") 'opened · 환영의 닻 |  / False'
Check-Equal '③ 누른 뒤 읽다가 기다리는 사이 사람이 게임을 눌러 걷었으면 우리가 연 것으로 치지 않음' (Invoke-OpenRow '환영의 닻' { param($w)
    $w.LostClicks = 9; $w.OnTurn = { param($n) if ($n -eq 4) { $script:world.WaitReads = 1; $script:world.WaitTouchMs = 900 }; if ($n -ge 4) { $script:world.Detail = '?' } } }) "$($TIMEOUT_LINE -f '환영의 닻') | 누름 956,292"
Check-Equal '③ 누른 뒤 읽는 중 화면이 끊겼다 같은 회전에 돌아와도 우리가 연 것으로 치지 않음' (Invoke-OpenRow '환영의 닻' { param($w)
    $w.LostClicks = 9; $w.OnTurn = { param($n) if ($n -eq 4) { $script:world.BlinkReads = 1 }; if ($n -ge 4) { $script:world.Detail = '?' } } }) "$($TIMEOUT_LINE -f '환영의 닻') | 누름 956,292"
Check-Equal '③ 기다린 회전에 읽은 높이는 버림 (둘째 회전에 기다림 → 새로 두 번 읽고 넷째 회전에 누르려다 한 번 물림 → 또 두 번 읽고 여섯째 회전에 누름)' ("$(Invoke-OpenRow '허상의 정박지' { param($w)
    $w.OnTurn = { param($n) if ($n -eq 2) { $script:world.WaitReads = 1 } } }) / $($script:clickTurns -join ',')") 'opened · 허상의 정박지 | 생략(새로 읽음) 누름 956,568 / 6'
Check-Equal '③ 다시 누르려다 가려져 물러났으면 걷힌 뒤에도 우리가 연 것으로 침 (눌린 것은 첫 한 번)' (Invoke-OpenRow '환영의 닻' { param($w)
    $w.LostClicks = 9; $w.ClickResults = @('ok', 'covered'); $w.OnTurn = { param($n) if ($script:events -contains '걷히기 기다림') { $script:world.Detail = '?' } } }) 'untitled ·  | 누름 956,292 생략(가려짐) 걷히기 기다림'
Check-Equal '③ 다시 누르려다 손을 대서 물러났으면 우리가 연 것으로 치지 않음' (Invoke-OpenRow '환영의 닻' { param($w)
    $w.LostClicks = 9; $w.ClickResults = @('ok', 'user-active'); $w.OnTurn = { param($n) if ($script:events -contains '양보') { $script:world.Detail = '?' } } }) "$($TIMEOUT_LINE -f '환영의 닻') | 누름 956,292 생략(user-active) 양보"
Check-Equal '③ 다시 누르려다 손을 대서 물러났는데 곧바로 손을 떼 기다린 시간이 0 이어도 우리가 연 것으로 치지 않음' (Invoke-OpenRow '환영의 닻' { param($w)
    $w.LostClicks = 9; $w.ClickResults = @('ok', 'user-active'); $w.UserHoldSeconds = 0; $w.OnTurn = { param($n) if ($script:events -contains '생략(user-active)') { $script:world.Detail = '?' } } }) "$($TIMEOUT_LINE -f '환영의 닻') | 누름 956,292 생략(user-active)"
Check-Equal '③ 누른 적이 없으면 기다린 뒤 보인 이름 없는 상세 화면을 받지 않음' (Invoke-OpenRow '환영의 닻' { param($w) $w.Detail = '?'; $w.WaitReads = 1 }) "$($TIMEOUT_LINE -f '환영의 닻') | "

# 월요일 '입장 불가' 팝업이 먼저 떠 있음: 정박지 이름을 가림
Check-Equal '③ 월요일 팝업이 이름을 가리면 끌지 않고 없음 (부르는 쪽이 팝업 안내)' (Invoke-OpenRow '허상의 정박지' { param($w) $w.Popup = $true; $w.Hidden = @('허상의 정박지') }) 'missing ·  | '
Check-Equal '③ 이름이 보이는 길에서는 팝업을 읽지 않음 (판독 수 그대로)' ("$(Invoke-OpenRow '허상의 정박지' { param($w) $w.Popup = $true }) / $($script:popupReads)") 'opened · 허상의 정박지 | 누름 956,568 / 0'
Check-Equal '③ 표에 없는 던전 이름 → 목록에서 못 찾아 없음 (아무 카드도 누르지 않음)' $(
  $selectedDungeon = '미등록 던전'; $dungeonMatch = '미등록던전'; Reset-World (New-World)
  $unknownOpened = Open-AbyssDungeonDetail -Game $null
  "$($unknownOpened.Result) | $(@($script:events) -join ' ')") 'missing | 끌기 568→318 끌기 604→354 끌기 213→463 끌기 178→428'

# 들어가기 전에 한 번 더 보는 함수의 원문: 고른 던전이거나 못 읽었으면 '' · 아는 다른 던전일 때만 이름
foreach ($otherRow in @(@('허상의 정박지', '허상의 정박지', ''), @('허상의 정박지', '환영의 닻', '환영의 닻'), @('허상의 정박지', '?', ''), @('허상의 정박지', '알 수 없는 글', ''), @('환영의 닻', '환영의 닻', ''), @('환영의 닻', '허상의 정박지', '허상의 정박지'))) {
  Reset-World (New-World); $script:world.Detail = $otherRow[1]; $selectedDungeon = $otherRow[0]; $dungeonMatch = [string]$workerTable[$otherRow[0]]
  Check-Equal "③ 다른 던전 확인: 고른 것 '$($otherRow[0])' · 화면 '$($otherRow[1])' → '$($otherRow[2])'" (Get-AbyssOtherDetailName -Game $null) $otherRow[2]
}

# ── ④ 끌기 입력 ──
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
public static class HoneyNogiInput {
  public struct POINT { public int X; public int Y; }
  public static int CursorX, CursorY, MoveCalls, IgnoreAfter = -1, ThrowAt = -1;
  public static List<string> Events = new List<string>();
  public static void Reset() { CursorX = 5; CursorY = 5; MoveCalls = 0; IgnoreAfter = -1; ThrowAt = -1; Events.Clear(); }
  public static bool SetCursorPos(int x, int y) {
    MoveCalls++;
    if (MoveCalls == ThrowAt) throw new InvalidOperationException("옮기다 난 오류");
    if (IgnoreAfter >= 0 && MoveCalls > IgnoreAfter) return true;
    CursorX = x; CursorY = y; return true;
  }
  public static bool GetCursorPos(out POINT point) { point.X = CursorX; point.Y = CursorY; return true; }
  public static void mouse_event(uint flags, uint x, uint y, uint data, UIntPtr extra) {
    Events.Add((flags == 2 ? "누름" : flags == 4 ? "뗌" : "기타") + " " + CursorX + "," + CursorY);
  }
}
'@
Invoke-Expression $workerFunctions['Invoke-AbyssListDrag'].Extent.Text   # 위 회전의 모의를 원문으로 되돌림
Check-Equal '④ 끌기 함수 안 exit 0' (Get-ExitCount $workerFunctions['Invoke-AbyssListDrag']) 0
Add-Type -AssemblyName System.Drawing
function Get-ScaledScreenPoint { param($Game, [int]$ReferenceX, [int]$ReferenceY) return New-Object System.Drawing.Point ([int]($ReferenceX * 1.5) + 10), ([int]($ReferenceY * 1.5) + 20) }   # 1.5배 창 · 창 위치 (10,20)
function Test-GameForeground { param($Game) return $script:foreground }
function Test-GameCovered { param($Game) return [bool]$script:dragCovered }
function Focus-Game {
  # 결과를 먼저 세우고, 그 바로 뒤에 일어날 일($script:focusMoment)을 부릅니다 - 앞 행의 결과가 남아 있으면 뒤 행이 잘못 물러납니다
  param($Game)
  $script:focusCalls++
  if ($script:focusWorks) { $script:foreground = $true }
  $script:lastFocusOutcome = $(if ($script:focusWorks) { 'ok' } else { 'failed' })
  if ($script:focusMoment) { . $script:focusMoment }
}
function Register-SelfInput { $script:inputNotes += '자기' }
function Update-UserInputObservation { $script:inputNotes += '관측' }
function Invoke-DragRow {
  param([int]$FromY, [int]$ToY, [scriptblock]$Setup)
  Reset-World (New-World); [HoneyNogiInput]::Reset(); $script:foreground = $true; $script:focusWorks = $true; $script:focusCalls = 0; $script:inputNotes = @(); $script:dragCovered = $false; $script:focusMoment = $null
  if ($Setup) { & $Setup }
  try { $dragOutput = @(Invoke-AbyssListDrag -Game $null -FromY $FromY -ToY $ToY) -join ',' } catch { $dragOutput = '던짐 ' + $_.Exception.GetBaseException().Message }
  return "$dragOutput | $(@([HoneyNogiInput]::Events) -join ' · ')"
}
# 기준 (956,568) → 화면 (1444,872) · (956,318) → (1444,497)
Check-Equal '④ 아래로 끌기: 시작 자리에서 한 번 누르고 끝 자리에서 한 번 뗌' (Invoke-DragRow 568 318 $null) 'done | 누름 1444,872 · 뗌 1444,497'
Check-Equal '④ 잘게 나눠 옮김 (자리 잡기 1 + 옮김 16)' ([HoneyNogiInput]::MoveCalls) 17
Check-Equal '④ 커서를 시작 자리로 옮긴 것을 먼저 자기 입력으로 적고 → 사용자 입력 살피기 → 뗀 뒤 다시 자기 입력으로 (안 적으면 원격 접속에서 우리 커서를 사용자 조작으로 보고 양보함)' ($script:inputNotes -join ' ') '자기 관측 자기'
Check-Equal '④ 위로 끌기' (Invoke-DragRow 214 464 $null) 'done | 누름 1444,341 · 뗌 1444,716'
Check-Equal '④ 조작 중이면 아무 입력도 없음' (Invoke-DragRow 568 318 { $script:world.UserUntil = $script:vclock.AddSeconds(3) }) 'user-active | '
Check-Equal '④ 게임이 앞에 없으면 앞으로 가져온 뒤 끔' ("$(Invoke-DragRow 568 318 { $script:foreground = $false }) / $($script:focusCalls)") 'done | 누름 1444,872 · 뗌 1444,497 / 1'
Check-Equal '④ 앞으로 못 가져오면 누르지 않음' (Invoke-DragRow 568 318 { $script:foreground = $false; $script:focusWorks = $false }) 'failed | '
# 가려졌거나(2026-12-27) 그사이 손을 댄 것은 끌기 실패가 아니라 사용자 시간입니다 - 부르는 쪽이 끌기 네 번에서 안 빼고, 기다린 뒤 목록을 새로 읽습니다
Check-Equal '④ 게임이 가려져 있으면 아무 입력도 없음 (앞으로 가져오기도 안 함)' ("$(Invoke-DragRow 568 318 { $script:dragCovered = $true }) / $($script:focusCalls)") 'user-active |  / 0'
Check-Equal '④ 가려져 있고 앞 창도 아니어도 앞으로 가져오지 않음' ("$(Invoke-DragRow 568 318 { $script:dragCovered = $true; $script:foreground = $false }) / $($script:focusCalls)") 'user-active |  / 0'
Check-Equal '④ 앞으로 못 가져온 사이 가려짐' ("$(Invoke-DragRow 568 318 { $script:foreground = $false; $script:focusWorks = $false; $script:focusMoment = { $script:dragCovered = $true } }) / $($script:focusCalls)") 'user-active |  / 1'
Check-Equal '④ 앞으로 못 가져온 사이 손을 댐' ("$(Invoke-DragRow 568 318 { $script:foreground = $false; $script:focusWorks = $false; $script:focusMoment = { $script:world.UserUntil = $script:vclock.AddSeconds(3) } }) / $($script:focusCalls)") 'user-active |  / 1'
Check-Equal '④ 앞으로 가져오기가 물러난 바로 뒤 게임이 앞 창이 됨 (큰 창은 남아 있을 수 있음)' ("$(Invoke-DragRow 568 318 { $script:foreground = $false; $script:focusMoment = { $script:lastFocusOutcome = 'covered' } }) / $($script:focusCalls)") 'user-active |  / 1'
Check-Equal '④ 앞으로 가져오기가 손을 대고 있어 물러남' ("$(Invoke-DragRow 568 318 { $script:foreground = $false; $script:focusMoment = { $script:lastFocusOutcome = 'user-active' } }) / $($script:focusCalls)") 'user-active |  / 1'
Check-Equal '④ 커서가 시작 자리에 안 가면 누르지 않음' (Invoke-DragRow 568 318 { [HoneyNogiInput]::IgnoreAfter = 0 }) 'failed | '
Check-Equal '④ 옮기다 커서가 멈추면 떼고 실패 (끌린 것으로 세지 않음)' (Invoke-DragRow 568 318 { [HoneyNogiInput]::IgnoreAfter = 9 }) 'failed | 누름 1444,872 · 뗌 1444,684'
Check-Equal '④ 옮기다 오류가 나도 반드시 뗌' (Invoke-DragRow 568 318 { [HoneyNogiInput]::ThrowAt = 6 }) '던짐 옮기다 난 오류 | 누름 1444,872 · 뗌 1444,778'

# ── ⑤ 난이도 찾기 회전 ──
function Get-GameRegionOcrWords {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale = 3, $Engine)
  $script:scaleReads += $Scale
  if (-not (Read-World 200)) { return @() }
  return New-Words ([string](& $script:pillText $script:turn $Scale))
}
function Get-ScaledScreenPoint { param($Game, [int]$ReferenceX, [int]$ReferenceY) return New-Object System.Drawing.Point $ReferenceX, $ReferenceY }
function Find-GameTextPoint { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, [string]$SearchText, [string]$ExactText) $script:textFinds += "$SearchText/$ExactText"; if (-not (Read-World 200)) { return $null }; return $script:textPoint }
function Test-AbyssDetailTargetConfirmed {
  param($Game, [switch]$StopOnCaptureFailure)
  $script:targetChecks += [int][bool]$StopOnCaptureFailure
  if (-not (Read-World 150)) { return $false }
  return [bool]$script:targetOk
}
$FOUR_PILLS = '입문@78,179 어려움@150,179 매우@222,179 어려움@259,179 매우@331,179 어려움2@373,179'
$THREE_PILLS = '입문@78,179 어려움@150,179 매우@222,179 어려움@259,179'
function Invoke-FindRow {
  param([string]$Difficulty, [scriptblock]$PillText, [scriptblock]$Setup)
  Reset-World (New-World); $script:scaleReads = @(); $script:targetChecks = @(); $script:targetOk = $true; $script:textFinds = @(); $script:textPoint = $null; $script:pillText = $PillText
  if ($Setup) { & $Setup $script:world }
  $found = @(Find-AbyssDifficultyPoint -Game $null -Difficulty $Difficulty)
  $script:lastFound = $found[-1]
  return "$(if ($found.Count -ne 1) { "출력 $($found.Count)개 " })$(if ($found[-1].Point) { "$($found[-1].Point.X),$($found[-1].Point.Y)" } else { '없음' })$(if ($found[-1].Lost) { ' 확인 못 함' }) | $($script:scaleReads -join ' ')"
}
Check-Equal '⑤ 배율 3 에서 바로' (Invoke-FindRow '매우 어려움2' { $FOUR_PILLS }) '373,179 | 3'
Check-Equal '⑤ 배율 3 이 놓치면 2, 그다음 4' (Invoke-FindRow '입문' { param($turnNow, $scaleNow) if ($scaleNow -eq 4) { $FOUR_PILLS } else { '어려움@150,179' } }) '78,179 | 3 2 4'
Check-Equal '⑤ 첫 회전에 모두 놓치면 다음 회전에 다시' (Invoke-FindRow '입문' { param($turnNow, $scaleNow) if ($turnNow -ge 2) { $FOUR_PILLS } else { '' } }) '78,179 | 3 2 4 3'
Check-Equal '⑤ 끝까지 없으면 다섯 회전 (배율 셋씩) 뒤 없음' (Invoke-FindRow '매우 어려움2' { $THREE_PILLS }) '없음 | 3 2 4 3 2 4 3 2 4 3 2 4 3 2 4'
Check-Equal '⑤ 없을 때 보인 난이도 (다른 난이도 자리를 대신 주지 않음)' (@($script:lastFound.Seen) -join ' · ') '입문 · 어려움 · 매우 어려움'
Check-Equal '⑤ 바로 찾은 회전은 던전을 다시 확인하지 않음' ("$(Invoke-FindRow '어려움' { $FOUR_PILLS }) / $($script:targetChecks.Count)") '150,179 | 3 / 0'
Check-Equal '⑤ 찾는 사이 조작을 기다렸으면 고른 던전인지 확인한 뒤 돌려줌' ("$(Invoke-FindRow '어려움' { $FOUR_PILLS } { param($w) $w.ParkYieldMs = 3000 }) / $($script:targetChecks -join ',')") '150,179 | 3 / 1'
Check-Equal '⑤ 그때 고른 던전이 아니면 자리를 주지 않고 확인 못 함' (Invoke-FindRow '어려움' { $FOUR_PILLS } { param($w) $w.ParkYieldMs = 3000; $script:targetOk = $false }) '없음 확인 못 함 | 3'
Check-Equal '⑤ 찾는 사이 다른 창을 기다리기만 했으면 던전을 다시 확인하지 않고 그 자리를 줌 (그 뒤에 새로 읽은 자리라 누르기 물림도 풀림)' `
  ("$(Invoke-FindRow '어려움' { $FOUR_PILLS } { param($w) $w.WaitReads = 1 }) / $($script:targetChecks.Count) / $($script:clickHoldAfterWait)") '150,179 | 3 / 0 / False'
Check-Equal '⑤ 기다리는 사이 사람이 게임을 눌러 걷었으면 고른 던전인지 확인한 뒤 돌려주고 누르기는 한 번 물림' `
  ("$(Invoke-FindRow '어려움' { $FOUR_PILLS } { param($w) $w.WaitReads = 1; $w.WaitTouchMs = 900 }) / $($script:targetChecks -join ',') / $($script:clickHoldAfterWait)") '150,179 | 3 / 1 / True'
Check-Equal '⑤ 읽는 중 화면이 끊겼다 같은 회전에 돌아왔으면 고른 던전인지 확인한 뒤 돌려줌' ("$(Invoke-FindRow '입문' { param($turnNow, $scaleNow) if ($scaleNow -eq 2) { $FOUR_PILLS } else { '' } } { param($w) $w.BlinkReads = 1 }) / $($script:targetChecks -join ',')") '78,179 | 3 2 / 1'
Check-Equal '⑤ 화면이 끊긴 회전은 세지 않음 (되살아난 뒤에도 다섯 회전)' (Invoke-FindRow '매우 어려움2' { $THREE_PILLS } { param($w) $w.OnTurn = { param($n) if ($n -eq 2) { $script:world.FailUntil = $script:vclock.AddSeconds(20) } } }) `
  '없음 | 3 2 4 3 3 2 4 3 2 4 3 2 4 3 2 4'
Check-Equal '⑤ 끊긴 동안 안전 확인을 거침' ($script:safeStops -ge 8) 'True'
Check-Equal '⑤ 끊겼다 돌아온 뒤 찾으면 던전 확인을 거침' ("$(Invoke-FindRow '어려움' { $FOUR_PILLS } { param($w) $w.FailUntil = $script:vclock.AddSeconds(5) }) / $($script:targetChecks -join ',')") '150,179 | 3 3 / 1'
Check-Equal '⑤ 확인하다 다시 끊기면 멈추지 않고 돌아온 뒤 다시' (Invoke-FindRow '어려움' { $FOUR_PILLS } { param($w) $w.ParkYieldMs = 3000
    $script:targetFailOnce = $true
    function script:Test-AbyssDetailTargetConfirmed { param($Game, [switch]$StopOnCaptureFailure)
      if ($script:targetFailOnce) { $script:targetFailOnce = $false; Register-Fail; $script:world.FailUntil = $script:vclock.AddSeconds(4); return $false }; return $true } }) '150,179 | 3 3'
Check-Equal '⑤ 자리를 재지 않은 난이도(지옥)는 글자로 - 앞 두 글자와 전체' ("$(Invoke-FindRow '지옥3' { '' } { $script:textPoint = New-Object System.Drawing.Point 334, 179 }) / $($script:textFinds -join ' ')") '334,179 |  / 지옥/지옥3'
Check-Equal '⑤ 화면이 회전마다 끊겨도 언젠가 끝남' ((Invoke-FindRow '어려움' { $FOUR_PILLS } { param($w) $w.OnTurn = { param($n) $script:world.FailUntil = $script:vclock.AddMilliseconds(900) } }) -replace '\| .*', '|') '없음 |'

# ── ⑥ 부르는 쪽 ──
$stopNode = $workerFunctions['Stop-AbyssDungeonPick']
$stopExits = Get-ExitTexts $stopNode
Check-Equal '⑥ 정지 함수: exit 하나 · 값 4' $stopExits 'exit 4'
if ($stopExits -cne 'exit 4') { exit 1 }   # 다른 번호면 아래에서 시험이 그 번호로 끝나 버림 - 0 이면 통과로 보임
Invoke-Expression ($stopNode.Extent.Text -replace '(?m)^(\s*)exit 4\s*$', '$1throw ''__코드4__''')
$script:diagnostics = @()
function Write-LifeDiagnostics { param($Game, [string]$Context, [switch]$CaptureOnly, [switch]$WithLogCopy) $script:diagnostics += "$Context/$([bool]$CaptureOnly)/$([bool]$WithLogCopy)" }
Reset-World (New-World)
$stopThrown = ''; try { Stop-AbyssDungeonPick -Game $null -Reason '까닭' } catch { $stopThrown = $_.Exception.Message }
Check-Equal '⑥ 정지 함수: 그림 1장 → [완료] 까닭 → 코드 4 (입력 0)' ("$stopThrown | $($script:diagnostics -join ' ') | $(@($script:logs) -join ' ')") '__코드4__ | 어비스 던전 고르기/True/False | [완료] 까닭'
Check-Equal '⑥ 정지 함수가 부르는 것 = 진단 그림 · 로그 둘뿐' (@($stopNode.Body.FindAll({ param($inner) $inner -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() }) -join ',') 'Write-LifeDiagnostics,Write-RunLog'

$cardIfNodes = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ($node.Clauses[0].Item1.Extent.Text -eq '$needCardClick') }, $true))
Check-Equal '⑥ 카드를 누르는 자리 = 한 곳' $cardIfNodes.Count 1
$cardBlock = [scriptblock]::Create($cardIfNodes[0].Extent.Text)
Check-Equal '⑥ 그 자리에 exit 0 (멈춤은 정지 함수가)' (Get-ExitCount $cardIfNodes[0]) 0
function Open-AbyssDungeonDetail { param($Game, [string]$Context) if ($script:openThrow) { throw $script:openThrow }; return $script:openResult }
function Test-AbyssWeeklyLootPopup { param($Game) $script:popupReads++; return [bool]$script:popupShown }
function Stop-AbyssWeeklyLootPopup { param($Game) throw '__월요일 안내__' }
function Stop-AbyssDungeonPick { param($Game, [string]$Reason) throw "__정지__ $Reason" }
function Invoke-CardRow {
  param([string]$Result, [string]$Name = '', [string[]]$Seen = @(), [bool]$Popup = $false, [string]$Throw = '', [bool]$Pressed = $false)
  $needCardClick = $true; $selectedDungeon = '허상의 정박지'
  Reset-World (New-World); $script:openResult = @{ Result = $Result; Name = $Name; Seen = $Seen; Pressed = $Pressed }; $script:popupShown = $Popup; $script:openThrow = $Throw
  $cardOutcome = '이어 감'
  try { . $cardBlock } catch { $cardOutcome = $_.Exception.Message }
  return "$cardOutcome | $(@($script:logs | Select-Object -Skip 1) -join ' ')"
}
Check-Equal '⑥ 열림 → 그대로 이어 감' (Invoke-CardRow 'opened' '허상의 정박지') '이어 감 | '
Check-Equal '⑥ 이름을 못 읽음 → 한 줄 알리고 이어 감' (Invoke-CardRow 'untitled') "이어 감 | [안내] 상세 화면의 던전 이름을 읽지 못했습니다 - '허상의 정박지' 카드를 누른 뒤 열린 화면이라 그대로 진행합니다"
Check-Equal '⑥ 다른 던전 → 두 이름을 적고 정지' (Invoke-CardRow 'other' '환영의 닻') "__정지__ 고른 던전은 '허상의 정박지' 인데 '환영의 닻' 이(가) 열려 정지합니다 - 들어가지 않았습니다. 화면을 확인하고 다시 시작해 주세요 | "
Check-Equal '⑥ 목록에 없음 → 보이는 어비스를 적고 정지' (Invoke-CardRow 'missing' '' @('해저에 버려진 신전', '환영의 닻')) `
  "__정지__ 어비스 목록에서 '허상의 정박지' 을(를) 찾지 못해 정지합니다 - 아무 던전도 누르지 않았습니다 (보이는 어비스: 해저에 버려진 신전 · 환영의 닻) | "
Check-Equal '⑥ 카드를 누른 적이 있으면 "누르지 않았습니다" 를 적지 않음' (Invoke-CardRow 'missing' '' @('해저에 버려진 신전', '환영의 닻') $false '' $true) `
  "__정지__ 어비스 목록에서 '허상의 정박지' 을(를) 찾지 못해 정지합니다 (보이는 어비스: 해저에 버려진 신전 · 환영의 닻) | "
Check-Equal '⑥ 목록에 없음 + 읽힌 이름 없음' ([bool]((Invoke-CardRow 'missing').Contains('(보이는 어비스: 읽힌 이름 없음)'))) 'True'
Check-Equal '⑥ 목록에 없음인데 월요일 팝업이 떠 있으면 팝업 안내가 먼저' (Invoke-CardRow 'missing' '' @('광기의 동굴') $true) '__월요일 안내__ | '
Check-Equal '⑥ 상세 화면 시간 초과 + 월요일 팝업 → 팝업 안내' (Invoke-CardRow '' '' @() $true '허상의 정박지 상세 화면 대기 시간이 초과됐습니다.') '__월요일 안내__ | '
Check-Equal '⑥ 시간 초과인데 팝업이 아니면 그 오류 그대로' (Invoke-CardRow '' '' @() $false '허상의 정박지 상세 화면 대기 시간이 초과됐습니다.') '허상의 정박지 상세 화면 대기 시간이 초과됐습니다. | '

# 입장 방식 탭: 어느 탭의 색을 볼지는 받은 이름표로 정합니다(혼자하기 = 청록 · 함께하기 = 보라). 이름표가 빠지거나 바뀌면 고른 탭을 '안 고름' 으로 보고 매번 멈춥니다
$tabCalls = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Confirm-TabSelected') }, $true) | ForEach-Object { $_.Extent.Text })
Check-Equal '⑥ 탭을 확인하는 네 자리: 자리와 이름표가 짝' (@($tabCalls | ForEach-Object { if ($_ -match "-Point (\`$pt\w+) -Label '([^']+)'") { "$($Matches[1]) = $($Matches[2])" } else { $_ } }) -join ' · ') `
  '$ptPartyTab = 함께하기 · $ptPartyTab = 함께하기 · $ptSoloTab = 혼자하기 · $ptSoloTab = 혼자하기'
Check-Equal '⑥ 탭 확인 함수 안 exit 0' (Get-ExitCount $workerFunctions['Confirm-TabSelected']) 0
Invoke-Expression $workerFunctions['Confirm-TabSelected'].Extent.Text
function Test-TabSelectedAt { param($Game, [int[]]$Point, [string]$Label) $script:tabReads += "$($Point -join ',') $Label"; return ($script:tabReads.Count -ge $script:tabSelectedAt) }
foreach ($tabRow in @(@('혼자하기', 1, 'True | 11,22 혼자하기'), @('함께하기', 1, 'True | 11,22 함께하기'), @('혼자하기', 2, 'True | 11,22 혼자하기 / 11,22 혼자하기'), @('함께하기', 9, 'False | 11,22 함께하기 / 11,22 함께하기'))) {
  Reset-World (New-World); $script:tabReads = @(); $script:tabSelectedAt = $tabRow[1]
  $tabOutcome = Confirm-TabSelected -Game $null -Point @(11, 22) -Label $tabRow[0]
  Check-Equal "⑥ 탭 확인 '$($tabRow[0])' ($($tabRow[1])번째 판독에 선택): 읽을 때마다 받은 자리와 이름표를 넘김" "$tabOutcome | $($script:tabReads -join ' / ')" $tabRow[2]
}

# 난이도 고르기 블록: 들어가기 전 던전 확인 → 난이도
$difficultyAssign = $workerAst.Find({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$selectDungeonDifficulty') }, $true)
# 블록 안의 멈춤은 모두 코드 4 여야 합니다. 아래에서 'exit 4' 만 예외로 바꾸므로, 다른 번호가 섞이면 시험이 그 번호로 끝나 버립니다(0 이면 통과로 보임) - 돌리기 전에 셉니다
$difficultyExits = Get-ExitTexts $difficultyAssign.Right
Check-Equal '⑥ 난이도 블록의 멈춤 = 코드 4 셋 (못 누름 · 확인 못 함 · 커스텀에서 못 찾음)' $difficultyExits 'exit 4,exit 4,exit 4'
if ($difficultyExits -cne 'exit 4,exit 4,exit 4') { exit 1 }
$difficultyText = $difficultyAssign.Right.Extent.Text -replace '(?m)^(\s*)exit 4\s*$', '$1throw ''__코드4__'''
$selectDungeonDifficulty = Invoke-Expression $difficultyText
function Get-AbyssOtherDetailName { param($Game) $script:otherReads++; $script:otherReadAt += $script:vclock; if (@($script:otherNames).Count -ge $script:otherReads) { return $script:otherNames[$script:otherReads - 1] }; return '' }
Check-Equal '⑥ 던전 확인 함수 안 exit 0 (멈춤은 정지 함수가)' (Get-ExitCount $workerFunctions['Assert-AbyssDetailDungeon']) 0
Invoke-Expression $workerFunctions['Assert-AbyssDetailDungeon'].Extent.Text
function Find-AbyssDifficultyPoint {
  # 정해 준 결과(배열이면 부를 때마다 하나씩)가 없으면 부를 때마다 10픽셀 옆 자리를 줌 - 새로 찾은 자리를 쓰는지 가리려고
  param($Game, [string]$Difficulty)
  $script:findCalls += $Difficulty
  $givenResult = $script:findResult
  if ($givenResult -is [array]) { $givenResult = $givenResult[$script:findCalls.Count - 1] }
  if ($givenResult) { return $givenResult }
  return @{ Point = (New-Object System.Drawing.Point (363 + 10 * $script:findCalls.Count), 179); Seen = @(); Lost = $false }
}
function Test-AbyssDetailTargetConfirmed { param($Game, [switch]$StopOnCaptureFailure) $script:targetReads++; return $script:targetOk }
function Click-ScreenPoint {
  param([int]$X, [int]$Y)
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''
  $pressResult = 'ok'; if (@($script:pressResults).Count -gt 0) { $pressResult = $script:pressResults[0]; $script:pressResults = @($script:pressResults | Select-Object -Skip 1) }
  if ($pressResult -eq 'ok') { $script:lastClickPerformed = $true; $script:events.Add("누름 $X,$Y") } else { $script:lastClickSkipReason = $pressResult; if ($pressResult -eq 'user-active') { $script:world.UserUntil = $script:vclock.AddSeconds(4) }; $script:events.Add("생략($pressResult)") }
}
function Confirm-DifficultySelected {
  # askRefind 면 확인하다 조작이 낀 것처럼 받은 블록으로 자리를 다시 찾아 적음
  param($Game, $ClickPoint, [string]$Label, [scriptblock]$RefindPoint)
  $script:confirmLabels += $Label
  if ($script:askRefind) { $refoundPoint = & $RefindPoint; $script:events.Add("다시 찾음 $(if ($refoundPoint) { "$($refoundPoint.X),$($refoundPoint.Y)" } else { '없음' })") }
  return $script:confirmOk
}
function Invoke-DifficultyRow {
  param([string]$Difficulty, [string[]]$OtherNames = @(), $Find = $null, [bool]$Custom = $false, [string[]]$Press = @(), [bool]$Confirm = $true, [bool]$Target = $true, [bool]$Refind = $false)
  $dungeonDifficulty = $Difficulty; $selectedDungeon = '허상의 정박지'; $script:customMode = $Custom
  Reset-World (New-World); $script:otherReads = 0; $script:otherReadAt = @(); $script:otherNames = $OtherNames; $script:findCalls = @(); $script:confirmLabels = @(); $script:pressResults = $Press; $script:confirmOk = $Confirm; $script:targetOk = $Target; $script:targetReads = 0; $script:askRefind = $Refind; $script:findResult = $Find
  $difficultyOutcome = '이어 감'
  try { & $selectDungeonDifficulty } catch { $difficultyOutcome = $_.Exception.Message }
  return "$difficultyOutcome | $(@($script:events) -join ' ')"
}
Check-Equal "⑥ '게임 그대로' 여도 던전 이름은 한 번 봄 · 난이도는 안 찾음" ("$(Invoke-DifficultyRow '') / $($script:otherReads)/$($script:findCalls.Count)") '이어 감 |  / 1/0'
Check-Equal '⑥ 들어가기 전 다른 던전이 두 번 이어 읽히면 정지' ((Invoke-DifficultyRow '' @('환영의 닻', '환영의 닻')) -replace '정지합니다.*', '정지') "__정지__ 고른 던전은 '허상의 정박지' 인데 '환영의 닻' 이(가) 열려 정지"
Check-Equal '⑥ 두 번째는 0.7초 뒤에 읽음 (화면이 바뀌는 사이의 글자를 두 번 세지 않게)' (@($script:otherReadAt).Count, [int]($script:otherReadAt[1] - $script:otherReadAt[0]).TotalMilliseconds -join '/') '2/700'
Check-Equal '⑥ 한 번만 다른 이름이면 그대로 (두 번째에 풀림)' (Invoke-DifficultyRow '' @('환영의 닻', '')) '이어 감 | '
Check-Equal '⑥ 난이도를 찾으면 그 자리를 누르고 확인' ("$(Invoke-DifficultyRow '매우 어려움2') / $($script:findCalls -join ',')/$($script:confirmLabels -join ',')") '이어 감 | 누름 373,179 / 매우 어려움2/매우 어려움2'
Check-Equal '⑥ 찾는 사이 화면이 바뀌어 확인 못 하면 정지 (누름 0)' ((Invoke-DifficultyRow '어려움' @() @{ Point = $null; Seen = @(); Lost = $true }) -replace '확인하지 못했습니다.*', '확인 못 함') "__정지__ 난이도 '어려움' 을(를) 찾는 사이 화면이 바뀌어 '허상의 정박지' 상세 화면을 확인 못 함"
$notFound = @{ Point = $null; Seen = @('입문', '어려움'); Lost = $false }
Check-Equal '⑥ 끝까지 못 찾으면: 일반 반복은 골라져 있는 난이도로 이어 감 (누름 0)' (Invoke-DifficultyRow '매우 어려움' @() $notFound) '이어 감 | '
Check-Equal '⑥ 그때의 경고 줄' (@($script:logs)[-1]) "[경고] 상세 화면에서 난이도 '매우 어려움' 글자를 여러 번 읽어도 찾지 못했습니다 (보이는 난이도: 입문 · 어려움) - 게임에 골라져 있는 난이도로 들어갑니다"
Check-Equal '⑥ 끝까지 못 찾으면: 커스텀은 코드 4 로 정지' (Invoke-DifficultyRow '매우 어려움' @() $notFound $true) '__코드4__ | '
Check-Equal '⑥ 그때의 완료 줄' (@($script:logs)[-1]) "[완료] 상세 화면에서 난이도 '매우 어려움' 글자를 여러 번 읽어도 찾지 못했습니다 (보이는 난이도: 입문 · 어려움) - 오난이도 판 방지를 위해 정지합니다"
# 못 찾는 동안(배율 셋 x 다섯 번 = 여러 초) 다른 던전이 열렸을 수 있습니다 - 골라져 있는 난이도로 이어 가기 전에 첫머리와 같은 확인을 한 번 더 합니다. 파티장은 이 뒤 제목을 다시 보지 않습니다
Check-Equal '⑥ 못 찾는 사이 다른 던전이 열려 두 번 이어 읽히면 정지 (누름 0)' ((Invoke-DifficultyRow '매우 어려움' @('', '환영의 닻', '환영의 닻') $notFound) -replace '정지합니다 - .*주세요', '정지') "__정지__ 고른 던전은 '허상의 정박지' 인데 '환영의 닻' 이(가) 열려 정지 | "
Check-Equal '⑥ 그때 "골라져 있는 난이도로 들어갑니다" 는 적지 않음' $script:logs.Count 0
Check-Equal '⑥ 한 번만 다른 이름이면(두 번째에 풀리거나 못 읽음) 경고하고 이어 감' ("$(Invoke-DifficultyRow '매우 어려움' @('', '환영의 닻', '') $notFound) / $($script:otherReads)/$(@($script:logs | Where-Object { $_.StartsWith('[경고]') }).Count)") '이어 감 |  / 3/1'
Check-Equal '⑥ 누르려는데 조작 중: 기다린 뒤 던전 확인 → 난이도 다시 찾기 → 새로 찾은 자리를 누름' ("$(Invoke-DifficultyRow '어려움' @() $null $false @('user-active')) / $($script:findCalls.Count)") '이어 감 | 생략(user-active) 양보 누름 383,179 / 2'
Check-Equal '⑥ 조작이 끝난 뒤 고른 던전이 아니면 정지' (Invoke-DifficultyRow '어려움' @() $null $false @('user-active') $true $false) '__코드4__ | 생략(user-active) 양보'
# 멈춘 까닭 = 정말 못 한 일: 다시 찾는 사이 고른 던전을 잃은 것(Lost)과 난이도 글자가 안 읽힌 것을 가려 적습니다
Check-Equal '⑥ 조작이 끝난 뒤 난이도를 다시 찾는 사이 고른 던전을 잃으면 정지' (Invoke-DifficultyRow '어려움' @() @($null, @{ Point = $null; Seen = @(); Lost = $true }) $false @('user-active')) '__코드4__ | 생략(user-active) 양보'
Check-Equal '⑥ 그때의 까닭 글 = 던전을 확인하지 못함' (@($script:logs)[-1]) "[완료] 난이도 '어려움' 클릭을 전송하지 못했습니다 (양보 후 목표 던전 상세 화면을 확인하지 못함) - 오난이도 판 방지를 위해 정지합니다"
Check-Equal '⑥ 조작이 끝난 뒤 난이도 글자가 안 읽히면 정지' (Invoke-DifficultyRow '어려움' @() @($null, $notFound) $false @('user-active')) '__코드4__ | 생략(user-active) 양보'
Check-Equal '⑥ 그때의 까닭 글 = 난이도 글자를 못 찾음' (@($script:logs)[-1]) "[완료] 난이도 '어려움' 클릭을 전송하지 못했습니다 (양보 후 난이도 글자 재탐색 실패) - 오난이도 판 방지를 위해 정지합니다"
Check-Equal '⑥ 커서가 세 번 안 잡히면 정지' (Invoke-DifficultyRow '어려움' @() $null $false @('cursor-not-ready', 'cursor-not-ready', 'cursor-not-ready')) '__코드4__ | 생략(cursor-not-ready) 생략(cursor-not-ready) 생략(cursor-not-ready)'
Check-Equal '⑥ 그때의 까닭 글 = 커서 · 던전은 다시 누르기 앞에서만 봄 (둘째 · 셋째 앞의 두 번)' "$($script:targetReads) / $(@($script:logs)[-1])" "2 / [완료] 난이도 '어려움' 클릭을 전송하지 못했습니다 (커서 확인 실패 지속) - 오난이도 판 방지를 위해 정지합니다"
Check-Equal '⑥ 커서가 안 잡힌 뒤 고른 던전이 아니면 다시 누르지 않고 정지' (Invoke-DifficultyRow '어려움' @() $null $false @('cursor-not-ready') $true $false) '__코드4__ | 생략(cursor-not-ready)'
Check-Equal '⑥ 그때의 까닭 글 (커서 탓으로 적지 않음)' (@($script:logs)[-1]) "[완료] 난이도 '어려움' 클릭을 전송하지 못했습니다 (다시 누르기 앞에서 목표 던전 상세 화면을 확인하지 못함) - 오난이도 판 방지를 위해 정지합니다"
Check-Equal '⑥ 고른 난이도를 확인하다 조작이 끼면 새로 찾은 자리를 줌' (Invoke-DifficultyRow '어려움' @() $null $false @() $true $true $true) '이어 감 | 누름 373,179 다시 찾음 383,179'
Check-Equal '⑥ 그때 찾는 난이도 = 고른 난이도' ($script:findCalls -join ',') '어려움,어려움'
Check-Equal '⑥ 그때 고른 던전이 아니면 자리를 주지 않음' (Invoke-DifficultyRow '어려움' @() $null $false @() $true $false $true) '이어 감 | 누름 373,179 다시 찾음 없음'
Check-Equal '⑥ 고른 난이도를 확인 못 하면 정지' (Invoke-DifficultyRow '어려움' @() $null $false @() $false) '__코드4__ | 누름 373,179'

# 입장 단추를 누르는 조건 셋(우연한 만남 · 파티 찾기 · 혼자하기)의 원문을 그대로 돌려 봄. 제목과 단추를 따로 찍으므로, 제목을 찍다 끊긴 화면이 단추를 찍을 때 돌아올 수 있음
$enterCalls = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Invoke-ClickUntil') -and $node.Extent.Text.Contains('Get-AbyssOtherDetailName') }, $true))
$enterConditions = @(); $enterPlaces = @()
foreach ($enterCall in $enterCalls) {
  $callParts = @($enterCall.CommandElements)
  for ($partAt = 0; $partAt -lt $callParts.Count - 1; $partAt++) {
    if (-not ($callParts[$partAt] -is [System.Management.Automation.Language.CommandParameterAst])) { continue }
    if ($callParts[$partAt].ParameterName -eq 'Point') { $enterPlaces += $callParts[$partAt + 1].Extent.Text }
    if ($callParts[$partAt].ParameterName -eq 'SourceCondition') { $enterConditions += [string]$callParts[$partAt + 1].Extent.Text }
  }
}
Check-Equal '⑥ 다른 던전인지 보는 입장 단추 = 우연한 만남 · 파티 찾기 · 혼자하기' ($enterPlaces -join ' ') '$ptPartyEnter $ptPartyFind $ptEnter'
# 이름을 맨 앞에서 읽습니다 - 뒤로 옮기면 팝업을 찍다 끊긴 것을 이름 판독이 되살려 가립니다. 판독이 하나라도 끊긴 회전은 앞뒤로 견준 일련번호가 거짓으로 끝냅니다
$enterShapes = @($enterConditions | ForEach-Object {
    $flatCondition = ((Remove-SourceComments -Text $_) -replace '\s+', ' ').Trim()
    if ($flatCondition.StartsWith('{ $enterSerial = $script:captureFailSerial (-not (Get-AbyssOtherDetailName -Game $game)) -and (') -and $flatCondition.EndsWith(' -and ($script:captureFailSerial -eq $enterSerial) }')) { '맞음' } else { $flatCondition } })
Check-Equal '⑥ 세 조건 모두: 일련번호를 뜨고 → 다른 던전인지 → 단추 → 일련번호가 그대로인지' ($enterShapes -join ' ') '맞음 맞음 맞음'
Invoke-Expression $workerFunctions['Get-AbyssOtherDetailName'].Extent.Text   # 위의 대역을 소스 원문으로 되돌림
function Get-AbyssPartyButtonKind { param($Game, [string]$First, [string]$Site) if ((Read-World 200) -and $script:world.Detail) { return 'enter' }; return '' }
function Test-AbyssPartyNeededPopup { param($Game) [void](Read-World 150); return $false }
function Invoke-EnterRow {
  # 화면 하나를 세 조건에 차례로 물음 → 조건마다 '누름' / '안 누름' (Invoke-ClickUntil 처럼 화면이 끊긴 채면 누르지 않음)
  param([string]$Detail, [int]$BlinkReads = 0)
  $selectedDungeon = '허상의 정박지'; $dungeonMatch = [string]$workerTable['허상의 정박지']; $game = $null
  $pressed = @(foreach ($conditionText in $enterConditions) {
      Reset-World (New-World); $script:world.Detail = $Detail; $script:world.BlinkReads = $BlinkReads
      $conditionBlock = [scriptblock]::Create($conditionText.Substring(1, $conditionText.Length - 2))
      if ((& $conditionBlock) -and -not $script:screenCaptureFailing) { '누름' } else { '안 누름' }
    })
  return ($pressed -join ' / ')
}
Check-Equal '⑥ 고른 던전이 열려 있으면 누름' (Invoke-EnterRow '허상의 정박지') '누름 / 누름 / 누름'
Check-Equal '⑥ 이름을 못 읽었을 뿐이면 누름' (Invoke-EnterRow '?') '누름 / 누름 / 누름'
Check-Equal '⑥ 다른 던전이 열려 있으면 안 누름' (Invoke-EnterRow '환영의 닻') '안 누름 / 안 누름 / 안 누름'
Check-Equal '⑥ 다른 던전인데 제목을 찍다 화면이 끊겼다 돌아온 회전에는 안 누름 (끊긴 판독을 이름을 못 읽음으로 치지 않음)' (Invoke-EnterRow '환영의 닻' 1) '안 누름 / 안 누름 / 안 누름'
Check-Equal '⑥ 고른 던전이어도 제목을 찍다 끊긴 회전에는 안 누름 (다음 회전에 새로 읽고 누름)' (Invoke-EnterRow '허상의 정박지' 1) '안 누름 / 안 누름 / 안 누름'
Check-Equal '⑥ 옛 방식의 자취 0 (고정 카드 자리 · 이름이 달라도 통과 · 미개발 종료)' `
  (@('Test-DetailTitleMatches', 'ptAbyssCard', 'builtinDungeonCards', 'dungeonStage', 'exit 3' | Where-Object { (Remove-SourceComments -Text $workerAst.Extent.Text).Contains($_) }) -join ', ') ''

# ── ⑦ 패널 ──
Invoke-Expression (Get-AssignText $guiAst '$script:abyssDungeonTable')
$panelTable = $script:abyssDungeonTable
Check-Equal '① 워커 표 = 패널 표 (이름 · 차례)' (@($panelTable.Keys) -join ' / ') ($tableNames -join ' / ')
foreach ($panelName in @('Get-AbyssDungeonLabel', 'ConvertFrom-AbyssDungeonLabel', 'Get-AbyssDifficultyOptions', 'Resolve-AbyssDifficulty')) { Invoke-Expression $guiFunctions[$panelName].Extent.Text }
Check-Equal '⑦ 보이는 글자: 이름 맨 앞에 시즌' (@($panelTable.Keys | ForEach-Object { Get-AbyssDungeonLabel -Dungeon $_ }) -join ' / ') `
  '(시즌3) 해저에 버려진 신전 / (시즌3) 환영의 닻 / (시즌3) 진홍의 요람 / (시즌2) 허상의 정박지 / (시즌2) 광기의 동굴 / (시즌2) 흩어진 물길'
Check-Equal '⑦ 보이는 글자 → 이름 (여섯 모두 되돌아옴)' (@($panelTable.Keys | ForEach-Object { ConvertFrom-AbyssDungeonLabel -Label (Get-AbyssDungeonLabel -Dungeon $_) }) -join ' / ') ($tableNames -join ' / ')
Check-Equal '⑦ 표에 없는 글자는 그대로 (양쪽)' ("$(Get-AbyssDungeonLabel -Dungeon '미등록') $(ConvertFrom-AbyssDungeonLabel -Label '미등록') [$(ConvertFrom-AbyssDungeonLabel -Label '')]") '미등록 미등록 []'
foreach ($optionRow in @(
    @('해저에 버려진 신전', '게임 그대로 · 입문 · 어려움'), @('환영의 닻', '게임 그대로 · 입문 · 어려움'), @('진홍의 요람', '게임 그대로 · 입문 · 어려움'),
    @('허상의 정박지', '게임 그대로 · 입문 · 어려움 · 매우 어려움 · 매우 어려움2'), @('광기의 동굴', '게임 그대로 · 입문 · 어려움 · 매우 어려움 · 매우 어려움2'),
    @('흩어진 물길', '게임 그대로 · 입문 · 어려움 · 매우 어려움 · 매우 어려움2'), @('미등록', '게임 그대로'))) {
  Check-Equal "⑦ 난이도 목록 $($optionRow[0]) (혼자하기 = 함께하기 - 지옥은 숨김)" `
    ("$(@(Get-AbyssDifficultyOptions -Dungeon $optionRow[0] -Party $false) -join ' · ') / $(@(Get-AbyssDifficultyOptions -Dungeon $optionRow[0] -Party $true) -join ' · ')") "$($optionRow[1]) / $($optionRow[1])"
}
$panelTable['허상의 정박지'].HellLevels = 3   # 지옥이 다시 나왔을 때: 숫자 하나로 함께하기에만 보임
Check-Equal '⑦ 지옥 단계 수를 3 으로 바꾸면 함께하기에만 지옥1 ~ 3' ("$(@(Get-AbyssDifficultyOptions -Dungeon '허상의 정박지' -Party $false).Count) / $(@(Get-AbyssDifficultyOptions -Dungeon '허상의 정박지' -Party $true)[5..7] -join ' · ')") '5 / 지옥1 · 지옥2 · 지옥3'
Check-Equal '⑦ 그때 저장된 지옥2 는 그대로 · 없는 지옥7 은 가장 높은 지옥3 · 혼자하기면 매우 어려움2' (@(@('지옥2', $true), @('지옥7', $true), @('지옥2', $false) | ForEach-Object { Resolve-AbyssDifficulty -Dungeon '허상의 정박지' -Difficulty $_[0] -Party $_[1] }) -join '/') '지옥2/지옥3/매우 어려움2'
$panelTable['허상의 정박지'].HellLevels = 0
# 고른 난이도가 그 던전에 없으면 그 던전의 가장 높은 난이도 (2026-12-23 결정). 빈 값 · 모르는 이름 · 표에 없는 던전만 '게임 그대로'
foreach ($resolveRow in @(
    @('허상의 정박지', '지옥3', $true, '매우 어려움2'), @('허상의 정박지', '지옥1', $false, '매우 어려움2'), @('광기의 동굴', '지옥10', $true, '매우 어려움2'), @('흩어진 물길', '지옥1', $true, '매우 어려움2'),
    @('해저에 버려진 신전', '지옥3', $true, '어려움'), @('환영의 닻', '매우 어려움', $true, '어려움'), @('진홍의 요람', '매우 어려움2', $false, '어려움'),
    @('환영의 닻', '어려움', $true, '어려움'), @('환영의 닻', '입문', $true, '입문'), @('허상의 정박지', '매우 어려움2', $false, '매우 어려움2'), @('환영의 닻', '게임 그대로', $false, '게임 그대로'),
    @('환영의 닻', '', $false, '게임 그대로'), @('허상의 정박지', '전설', $true, '게임 그대로'), @('미등록', '매우 어려움', $true, '게임 그대로'), @('미등록', '지옥3', $true, '게임 그대로'))) {
  Check-Equal "⑦ '$($resolveRow[1])' 인 채 $($resolveRow[0]) $(if ($resolveRow[2]) { '함께하기' } else { '혼자하기' }) → '$($resolveRow[3])'" (Resolve-AbyssDifficulty -Dungeon $resolveRow[0] -Difficulty $resolveRow[1] -Party $resolveRow[2]) $resolveRow[3]
}
# 던전을 바꾸면 난이도 칸이 따라가는지: 단일 설정과 커스텀 추가 줄의 블록을 진짜 펼침 목록에 돌려 봄 (창은 띄우지 않음)
Add-Type -AssemblyName System.Windows.Forms
foreach ($boxRow in @(@('단일 설정', '$updateDifficultyItems', 'cboDungeon', 'cboDifficulty', 'rbModeParty'), @('커스텀 추가 줄', '$updateAcrDifficultyItems', 'cboAcrDungeon', 'cboAcrDifficulty', 'rbAcrParty'))) {
  Invoke-Expression (Get-AssignText $guiAst $boxRow[1])
  $fillDifficulty = Get-Variable -Name $boxRow[1].Substring(1) -ValueOnly
  $dungeonBox = New-Object System.Windows.Forms.ComboBox; $difficultyBox = New-Object System.Windows.Forms.ComboBox
  foreach ($listBox in @($dungeonBox, $difficultyBox)) { $listBox.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList }
  foreach ($boxDungeon in $panelTable.Keys) { [void]$dungeonBox.Items.Add((Get-AbyssDungeonLabel -Dungeon $boxDungeon)) }
  Set-Variable -Name $boxRow[2] -Value $dungeonBox; Set-Variable -Name $boxRow[3] -Value $difficultyBox; Set-Variable -Name $boxRow[4] -Value ([pscustomobject]@{ Checked = $false })
  $boxSteps = @(foreach ($boxStep in @(@('허상의 정박지', ''), @('광기의 동굴', '매우 어려움2'), @('환영의 닻', ''), @('허상의 정박지', ''), @('진홍의 요람', '게임 그대로'), @('흩어진 물길', '입문'), @('해저에 버려진 신전', ''))) {
      # 한 걸음 = (먼저 난이도를 고르고) 던전을 바꾼 뒤 난이도 칸에 남은 글자와 목록의 수
      if ($boxStep[1]) { $difficultyBox.SelectedItem = $boxStep[1] }
      $dungeonBox.SelectedItem = (Get-AbyssDungeonLabel -Dungeon $boxStep[0])
      . $fillDifficulty
      "$([string]$difficultyBox.SelectedItem)($($difficultyBox.Items.Count))"
    })
  Check-Equal "⑦ $($boxRow[0]): 던전을 바꾸면 난이도 목록이 갈리고, 없는 난이도는 가장 높은 것으로" ($boxSteps -join ' → ') '게임 그대로(5) → 매우 어려움2(5) → 어려움(3) → 어려움(5) → 게임 그대로(3) → 입문(5) → 입문(3)'
  foreach ($listBox in @($dungeonBox, $difficultyBox)) { $listBox.Dispose() }
}
# 단일 설정의 저장 · 불러오기 · 이벤트 연결과 커스텀 [추가]: 패널 원문의 문장을 그대로 떼어 진짜 컨트롤에 돌려 봄 (창은 띄우지 않음).
# 보이는 글자(시즌 표기)와 저장하는 이름이 다르고, 지금 없는 난이도를 바꾸는 규칙이 단일 설정에서 지켜지는지는 여기서만 봅니다
$guiStatements = @($guiAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.StatementAst]) -and
      (($node.Parent -is [System.Management.Automation.Language.NamedBlockAst]) -or ($node.Parent -is [System.Management.Automation.Language.StatementBlockAst])) }, $true) | ForEach-Object {
    $statementText = [string]$_.Extent.Text
    @{ Head = ($statementText.Substring(0, [Math]::Min(300, $statementText.Length)) -replace '\s+', ' '); Text = $statementText } })
function Get-GuiStatement {
  # 그 글로 시작하는 패널 문장 하나의 원문 (빈칸은 하나로 보고 견줌. 하나가 아니면 던짐 - 옛 문장이 남았거나 자리가 갈린 것)
  param([string]$Start)
  $sameStart = @($guiStatements | Where-Object { $_.Head.StartsWith($Start) })
  if ($sameStart.Count -ne 1) { throw "패널 문장이 하나가 아닙니다 ($($sameStart.Count)곳): $Start" }
  return [string]$sameStart[0].Text
}
function Add-GuiLog { param([string]$Message) $script:guiLogs += $Message }
function New-PickControls {
  # 던전 · 난이도 펼침 목록과 입장 방식 라디오 한 벌을 그 이름의 변수로 만듦 (라디오는 한 상자에 - 하나를 켜면 다른 쪽이 꺼짐)
  param([string]$DungeonName, [string]$DifficultyName, [string]$SoloName, [string]$PartyName)
  $modeBox = New-Object System.Windows.Forms.Panel
  foreach ($boxName in @($DungeonName, $DifficultyName)) {
    $pickBox = New-Object System.Windows.Forms.ComboBox; $pickBox.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
    Set-Variable -Scope Script -Name $boxName -Value $pickBox
  }
  foreach ($radioName in @($SoloName, $PartyName)) {
    $modeRadio = New-Object System.Windows.Forms.RadioButton; $modeBox.Controls.Add($modeRadio)
    Set-Variable -Scope Script -Name $radioName -Value $modeRadio
  }
  foreach ($pickDungeon in $panelTable.Keys) { [void](Get-Variable -Scope Script -Name $DungeonName -ValueOnly).Items.Add((Get-AbyssDungeonLabel -Dungeon $pickDungeon)) }
  (Get-Variable -Scope Script -Name $SoloName -ValueOnly).Checked = $true
}
$updateCategoryPanels = { $script:panelRefreshes++ }
$panelTable['허상의 정박지'].HellLevels = 3   # 지금은 두 방식의 목록이 같아 갈리는지 안 보이므로, 함께하기에만 지옥이 있는 때로 두고 봄
foreach ($wireRow in @(
    @('단일 설정', 'cboDungeon', 'cboDifficulty', 'rbModeSolo', 'rbModeParty', '$updateDifficultyItems'),
    @('커스텀 추가 줄', 'cboAcrDungeon', 'cboAcrDifficulty', 'rbAcrSolo', 'rbAcrParty', '$updateAcrDifficultyItems'))) {
  New-PickControls $wireRow[1] $wireRow[2] $wireRow[3] $wireRow[4]
  Invoke-Expression (Get-AssignText $guiAst $wireRow[5])
  Invoke-Expression (Get-GuiStatement ('$' + $wireRow[1] + '.Add_SelectedIndexChanged('))
  Invoke-Expression (Get-GuiStatement ('$' + $wireRow[3] + '.Add_CheckedChanged('))
  Invoke-Expression (Get-GuiStatement ('$' + $wireRow[4] + '.Add_CheckedChanged('))
  $wiredDungeon = Get-Variable -Name $wireRow[1] -ValueOnly; $wiredDifficulty = Get-Variable -Name $wireRow[2] -ValueOnly
  $wiredSolo = Get-Variable -Name $wireRow[3] -ValueOnly; $wiredParty = Get-Variable -Name $wireRow[4] -ValueOnly
  $script:panelRefreshes = 0; $wireSteps = @()
  $wiredDungeon.SelectedItem = (Get-AbyssDungeonLabel -Dungeon '허상의 정박지'); $wireSteps += "$($wiredDifficulty.Items.Count)"
  $wiredParty.Checked = $true; $wireSteps += "$($wiredDifficulty.Items.Count)"
  $wiredDifficulty.SelectedItem = '지옥2'; $wiredDungeon.SelectedItem = (Get-AbyssDungeonLabel -Dungeon '환영의 닻'); $wireSteps += "$($wiredDifficulty.Items.Count) $($wiredDifficulty.SelectedItem)"
  $wiredDungeon.SelectedItem = (Get-AbyssDungeonLabel -Dungeon '허상의 정박지'); $wireSteps += "$($wiredDifficulty.Items.Count)"
  $wiredSolo.Checked = $true; $wireSteps += "$($wiredDifficulty.Items.Count)"
  Check-Equal "⑦ $($wireRow[0]): 던전 · 입장 방식을 고르기만 해도 난이도 목록이 갈림 (정박지 → 함께하기 → 지옥2 인 채 환영의 닻 → 정박지 → 혼자하기)" ($wireSteps -join ' → ') '5 → 8 → 3 어려움 → 8 → 5'
  Check-Equal "⑦ $($wireRow[0]): 입장 방식을 바꾸면 화면 배치도 다시 맞춤" ($script:panelRefreshes -ge 2) 'True'
}
$panelTable['허상의 정박지'].HellLevels = 0

# 단일 설정 저장 → 불러오기 (위에서 이벤트까지 이어 둔 그 컨트롤에)
$saveBlock = [scriptblock]::Create((@('$dungeonName = ConvertFrom-AbyssDungeonLabel', '$difficultyValue = ''''', 'if ($cboDifficulty.SelectedIndex -gt 0', 'if ($cfg.PSObject.Properties[''dungeons'']) { $cfg.dungeons.selected = ' |
      ForEach-Object { Get-GuiStatement $_ }) -join "`n"))
$loadBlock = [scriptblock]::Create((@('$savedDungeon = ''''', 'try { $savedDungeon = [string]$cfg.dungeons.selected', 'if (-not $script:abyssDungeonTable.Contains($savedDungeon))', '$cboDungeon.SelectedItem = (Get-AbyssDungeonLabel -Dungeon $savedDungeon)',
      'try { if ([string]$cfg.dungeons.mode -eq ''party'')', 'try { $savedDifficulty = [string]$cfg.dungeons.difficulty' | ForEach-Object { Get-GuiStatement $_ }) -join "`n"))
function Invoke-SingleLoad {
  # 설정 하나를 불러온 뒤 화면에 남은 것 → '던전 글자 | 난이도 | 알림 줄들' (그 앞에 화면을 다른 값으로 돌려 둠)
  param($Config)
  $cboDungeon.SelectedItem = (Get-AbyssDungeonLabel -Dungeon '진홍의 요람'); $cboDifficulty.SelectedItem = '입문'; $rbModeSolo.Checked = $true
  $script:guiLogs = @(); $cfg = $Config
  . $loadBlock
  return "$($cboDungeon.SelectedItem) | $($cboDifficulty.SelectedItem) | $($script:guiLogs -join ' ')"
}
function New-SingleConfig {
  param([string]$Dungeon, [string]$Difficulty, [string]$Mode = 'solo')
  return [pscustomobject]@{ dungeons = [pscustomobject]@{ selected = $Dungeon; mode = $Mode; difficulty = $Difficulty; matching = '우연한 만남'; partyRole = 'leader' } }
}
$modeValue = 'solo'; $abyssMatchingValue = '우연한 만남'; $abyssPartyRoleValue = 'leader'   # 저장 문장이 함께 쓰는 값 (여기서 보는 것이 아님)
$roundTrips = @(foreach ($tripDungeon in $panelTable.Keys) {
    $cboDungeon.SelectedItem = (Get-AbyssDungeonLabel -Dungeon $tripDungeon); $cboDifficulty.SelectedIndex = $cboDifficulty.Items.Count - 1
    $tripScreen = "$($cboDungeon.SelectedItem) | $($cboDifficulty.SelectedItem) | "
    $cfg = New-SingleConfig '옛 값' '옛 값'
    . $saveBlock
    $tripSaved = $cfg | ConvertTo-Json -Depth 5 | ConvertFrom-Json
    $tripLoaded = Invoke-SingleLoad $tripSaved
    "$($tripSaved.dungeons.selected)/$($tripSaved.dungeons.difficulty)$(if ($tripLoaded -cne $tripScreen) { " (되돌아온 화면이 다름: $tripLoaded)" })" })
Check-Equal '⑦ 단일 설정 저장 → 불러오기: 시즌을 뗀 이름이 저장되고, 다시 불러오면 화면이 그대로 (알림 없음)' ($roundTrips -join ' · ') `
  '해저에 버려진 신전/어려움 · 환영의 닻/어려움 · 진홍의 요람/어려움 · 허상의 정박지/매우 어려움2 · 광기의 동굴/매우 어려움2 · 흩어진 물길/매우 어려움2'
$cboDungeon.SelectedItem = (Get-AbyssDungeonLabel -Dungeon '환영의 닻'); $cboDifficulty.SelectedIndex = 0; $cfg = New-SingleConfig '옛 값' '옛 값'
. $saveBlock
Check-Equal "⑦ 단일 설정 저장: '게임 그대로' 는 빈 값" "$($cfg.dungeons.selected)/[$($cfg.dungeons.difficulty)]" '환영의 닻/[]'
foreach ($loadRow in @(
    @('사라진 지옥3 → 가장 높은 난이도 · 알림 한 줄', '허상의 정박지', '지옥3', 'party', "(시즌2) 허상의 정박지 | 매우 어려움2 | [안내] 저장된 어비스 난이도를 지금 고를 수 있는 것으로 바꿨습니다 ('지옥3' → '매우 어려움2')"),
    @('그 던전에 없는 매우 어려움 → 어려움 · 알림 한 줄', '환영의 닻', '매우 어려움', 'solo', "(시즌3) 환영의 닻 | 어려움 | [안내] 저장된 어비스 난이도를 지금 고를 수 있는 것으로 바꿨습니다 ('매우 어려움' → '어려움')"),
    @('빈 난이도 → 게임 그대로 · 알림 없음', '광기의 동굴', '', 'solo', '(시즌2) 광기의 동굴 | 게임 그대로 | '),
    @('있는 난이도는 그대로 · 알림 없음', '흩어진 물길', '매우 어려움', 'party', '(시즌2) 흩어진 물길 | 매우 어려움 | '),
    @('모르는 던전 이름 → 허상의 정박지', '없는 던전', '어려움', 'solo', '(시즌2) 허상의 정박지 | 어려움 | '))) {
  Check-Equal "⑦ 단일 설정 불러오기: $($loadRow[0])" (Invoke-SingleLoad (New-SingleConfig $loadRow[1] $loadRow[2] $loadRow[3])) $loadRow[4]
}
Check-Equal '⑦ 단일 설정 불러오기: dungeons 가 없는 옛 설정 → 허상의 정박지 · 게임 그대로' (Invoke-SingleLoad ([pscustomobject]@{ version = 1 })) '(시즌2) 허상의 정박지 | 게임 그대로 | '

# 커스텀 [추가]: 누르면 목록 줄에 넘기는 값
$addClick = $guiAst.Find({ param($node) ($node -is [System.Management.Automation.Language.InvokeMemberExpressionAst]) -and $node.Extent.Text.StartsWith('$btnAcrAdd.Add_Click(') }, $true)
$addBlock = [scriptblock]::Create([string]$addClick.Arguments[0].ScriptBlock.EndBlock.Extent.Text)
function Add-AbyssCustomListRow { param([string]$Mode, [string]$Difficulty, [string]$Dungeon, [string]$Matching) $script:addNotes += "$Mode/$Difficulty/$Dungeon/$Matching" }
function Update-AbyssCustomListNumbers { $script:addNotes += '번호' }
function Update-AbyssInputLock { $script:addNotes += '잠금' }
function Save-CustomRepeatToConfig { $script:addNotes += '저장' }
$script:uiReady = $true
$rbAcrFindParty = [pscustomobject]@{ Checked = $false }; $rbAcrPartyLead = [pscustomobject]@{ Checked = $false }
foreach ($addRow in @(@('해저에 버려진 신전', '어려움', $false, 'solo/어려움/해저에 버려진 신전/없음'), @('허상의 정박지', '매우 어려움2', $true, 'party/매우 어려움2/허상의 정박지/우연한 만남'))) {
  $rbAcrParty.Checked = $addRow[2]; $rbAcrSolo.Checked = (-not $addRow[2])
  $cboAcrDungeon.SelectedItem = (Get-AbyssDungeonLabel -Dungeon $addRow[0]); $cboAcrDifficulty.SelectedItem = $addRow[1]
  $script:addNotes = @()
  . $addBlock
  Check-Equal "⑦ 커스텀 [추가] '$($cboAcrDungeon.SelectedItem)': 시즌을 뗀 이름을 목록에 넘기고 저장" ($script:addNotes -join ' · ') "$($addRow[3]) · 번호 · 잠금 · 저장"
}

# 패널이 고르게 하는 것은 워커 커스텀 해석이 모두 받음 (워커 표로 되돌린 뒤)
$panelChoices = @(foreach ($choiceDungeon in $panelTable.Keys) { foreach ($choiceDifficulty in @(Get-AbyssDifficultyOptions -Dungeon $choiceDungeon -Party $false)) { , @($choiceDungeon, $choiceDifficulty) } })
$abyssDungeonTable = $workerTable
$refused = @(foreach ($choice in $panelChoices) {
    foreach ($choiceTail in @("A|solo|$($choice[1])|$($choice[0])|없음", "A|party|$($choice[1])|$($choice[0])|우연한 만남")) { if (-not (ConvertFrom-AbyssCustomItemSpec $choiceTail)) { $choiceTail } } })
Check-Equal "① 패널이 고르게 하는 던전 · 난이도 $($panelChoices.Count)가지를 워커가 혼자 · 함께 모두 받음" ($refused -join ', ') ''
Check-Equal '① 그 가지 수 = 새 셋 x 3 + 옛 셋 x 5' $panelChoices.Count 24

exit $fails
