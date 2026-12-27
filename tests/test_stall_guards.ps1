# 무인 운용 '영구 정지' 차단 계약 (2026-08-09 3차 점검).
#
# 배경 두 가지:
# ① 캡처 실패 대기 루프가 **7곳**이고 전부 `while ($script:screenCaptureFailing)` 인데,
#    그 플래그는 캡처가 성공해야만 풀립니다. 게임 프로세스가 죽으면 화면은 영영 돌아오지
#    않으므로 7곳 전부 무한 대기가 됩니다. 안전 중지는 사용자가 F9 를 눌러야 발동하므로
#    무인 상태에서는 밤새 조용히 멈춰 있게 됩니다.
#    → 7곳이 공통으로 거치는 Test-SafeStopDuringCaptureFail 한 곳에서 막습니다.
# ② Get-ScaledScreenPoint 의 최소화 throw 는 Click-GamePoint(호출부 80여 곳)와 Get-GamePixel 이
#    잡지 않아 최상위 catch → exit 1 로 갑니다. 판독 성공 직후 클릭 직전에 창이 내려가는
#    짧은 경합만으로 회차가 오류로 끝납니다. → 복원을 기다렸다 재확인하고 그때 던집니다.
$ErrorActionPreference = 'Stop'
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
$workerSource = [IO.File]::ReadAllText($workerPath)
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')

function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -eq "$Expect") { "OK   {0}: {1}" -f $Name, $Actual }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $Actual, $Expect; $script:fails++ }
}

# 주석에 같은 문자열이 있으면 개수 계약이 어긋나므로 주석을 뺀 사본으로 셉니다.
# 2026-11-25 (09-20 사후 리뷰의 테스트 지적): 예전에는 줄 머리가 '#' 인 줄만 버려서 줄 끝 주석과 블록 주석이 사본에 그대로 남았습니다.
#   호출을 지우고 그 이름을 줄 끝 주석으로만 남긴 블록이 '공통 진입점을 호출' 로 통과하던 구멍입니다(아래 분류기 표본 P04 · P05).
#   주석 토큰을 같은 길이의 공백으로 바꾸는 공용 Remove-SourceComments 로 통일합니다 - 줄 수와 문자 위치가 원문과 같아
#   AST 범위(오프셋)로 같은 사본을 잘라 쓸 수 있습니다. 이 파일의 주석 제거 사본은 모두 이 방식이고, 맨 끝 행이 사본에 주석이 남지 않았는지 봅니다.
$workerCode = Remove-SourceComments -Text $workerSource

# ── ① 동결 지점은 전부 공통 진입점을 거쳐야 한다 ─────────────────────────────
# ★ 7차 점검: 예전에는 `while ($script:screenCaptureFailing)` 형태 **7곳만** 셌습니다.
#   그런데 생활(채집)에는 같은 일을 하는 `if ($script:screenCaptureFailing) { … continue }`
#   형태가 2곳 더 있었고, 거기엔 공통 진입점이 없어 F9 안전 중지도 게임 사망도 감지되지
#   않은 채 채집 한도(권장 1200초)까지 조용히 돌았습니다. 정규식 모양이 아니라
#   **'캡처 실패로 제자리 회전하는 지점'** 이라는 뜻으로 세도록 AST 로 바꿉니다.
# ★ 2026-11-25 (09-21 구현 리뷰 P3): if 절의 continue 를 정규식 `(?m)^\s*continue\b`(줄 머리의 continue) 로 찾아서, 한 줄로 쓴
#   `if ($script:screenCaptureFailing) { …; continue }` 는 회전형으로 잡히지 않았습니다. 본문에 Start-Sleep 이나 AddSeconds 가 있으면
#   대기형 · 되돌림형으로 잘못 분류돼 탐침을 찾는 구간이 달라졌고(같은 블록을 한 줄로 바꾸기만 해도 행 셋 - 개수 둘 · 탐침 검사 하나 - 이 틀어짐,
#   변이로 확인), 둘 다 없으면(`{ $x = 0; continue }` · `{ continue }`) 개수에도 아래 두 검사(공통 진입점 · 복구 탐침)에도 아예 걸리지 않았습니다.
#   워커에 보이지 않던 모양이 9곳 있었고, 9곳 모두 본문이 `continue` 하나뿐인 가드였습니다.
#   continue 는 AST 의 ContinueStatementAst 로 찾고, 본문이 continue 하나뿐인 가드는 동결 지점과 계약이 달라 따로 분류합니다
#   (아래 '맨 continue 가드'). 분류를 함수로 빼서 본체와 합성 표본(이 절 끝의 분류기 진리표)에 같은 구현을 씁니다 -
#   분류 규칙의 가지마다 표본 행을 두어, 워커에 그 모양이 없어도 규칙이 틀어지면 표본 행이 잡습니다.
$STALL_FLAG_PATTERN = '^\(?\$script:screenCaptureFailing\)?$'   # 조건식이 캡처 실패 플래그 단독 (괄호 한 겹까지)

function Get-StallEnclosingLoop {
  # 노드에서 continue 가 돌아가는 곳 - 감싼 가장 안쪽 반복문 (없으면 $null).
  # switch 를 먼저 만나면 $null 입니다: switch 가지 안의 continue 는 switch 에 묶여(다음 입력값으로 넘어가 switch 뒤 문장이 그대로 실행)
  # 감싼 반복문으로 돌아가지 않으므로, 그 안의 블록은 반복문 밖과 같이 다룹니다(가드는 고아 · 회전형은 같은 회전 구간 없음 - 보수적).
  param($Node)
  $parent = $Node.Parent
  while ($null -ne $parent) {
    if ($parent -is [System.Management.Automation.Language.SwitchStatementAst]) { return $null }
    if ($parent -is [System.Management.Automation.Language.LoopStatementAst]) { return $parent }
    $parent = $parent.Parent
  }
  return $null
}

function Get-StallOwnerName {
  # 노드가 든 함수 이름 (함수 밖이면 '(본류)') - 실패 줄과 표본 행이 자리를 이름으로 가리키게
  param($Node)
  $parent = $Node.Parent
  while ($null -ne $parent) {
    if ($parent -is [System.Management.Automation.Language.FunctionDefinitionAst]) { return [string]$parent.Name }
    $parent = $parent.Parent
  }
  return '(본류)'
}

function Test-StallAstContains {
  # 노드 Inner 가 노드 Outer 안에 있는가 (같은 AST 의 오프셋 비교 - 같으면 참)
  param($Outer, $Inner)
  return ($Outer.Extent.StartOffset -le $Inner.Extent.StartOffset) -and ($Inner.Extent.EndOffset -le $Outer.Extent.EndOffset)
}

function Test-StallOwnContinue {
  # 이 블록에 속한 continue 가 있는가. 조건 가지(if · else · try) 안의 continue 도 이 블록의 것이고,
  # 안쪽 반복문이나 switch 에 든 continue 는 그쪽에 묶이므로 세지 않습니다(이 블록을 감싼 반복문으로 돌아가지 않음).
  param($Block)
  foreach ($continueAst in $Block.FindAll({ param($n) $n -is [System.Management.Automation.Language.ContinueStatementAst] }, $true)) {
    $parent = $continueAst.Parent
    $inInnerLoop = $false
    while ($null -ne $parent -and -not [object]::ReferenceEquals($parent, $Block)) {
      if (($parent -is [System.Management.Automation.Language.LoopStatementAst]) -or
          ($parent -is [System.Management.Automation.Language.SwitchStatementAst])) { $inInnerLoop = $true; break }
      $parent = $parent.Parent
    }
    if (-not $inInnerLoop) { return $true }
  }
  return $false
}

function Test-StallSpotEntry {
  # 공통 진입점 이름(Test-SafeStopDuringCaptureFail)이 이 지점 본문의 코드 글(주석 제외)에 있는가 - 글자 일치라
  # 문자열 안의 이름도 치고, 조건 가지 안인지 · 그 회전에 실제로 실행되는지는 보지 않습니다
  param($Spot)
  return [bool](([string]$Spot.Body) -match 'Test-SafeStopDuringCaptureFail')
}

function Get-CaptureFreezeSpots {
  # 조건식이 캡처 실패 플래그 단독인 while 과 if 절(elseif 포함)을 찾아 분류합니다 - 본체와 합성 표본 공용.
  #   while       = `while ($script:screenCaptureFailing) { … }` 복구 대기
  #   if-continue = 이 절에 속한 continue 가 있는 블록(제자리 회전) - 한 줄로 써도 같습니다
  #   if-renew    = continue 없이 AddSeconds 로 마감만 미루는 블록
  #   if-wait     = continue · AddSeconds 없이 Start-Sleep 으로 기다린 뒤 뒤 코드로 떨어지는 블록
  #   if-guard    = 본문이 `continue` 하나뿐인 가드 (동결 지점이 아님 - GuardClass 로 위임 · 한정 · 고아를 가름)
  # 형태를 가르는 글자(AddSeconds · Start-Sleep)와 Body · PreCheck 는 모두 주석을 뺀 코드입니다. 반환은 지점마다 해시 하나 - 호출부가 @() 로 받습니다.
  param([string]$Source)
  $parseTokens = $null; $parseErrors = $null
  $sourceAst = [System.Management.Automation.Language.Parser]::ParseInput($Source, [ref]$parseTokens, [ref]$parseErrors)
  if ($parseErrors.Count -gt 0) { throw "분류 대상 소스 파서 오류: $($parseErrors[0].Message)" }
  $code = Remove-SourceComments -Text $Source
  $spots = @()
  foreach ($node in $sourceAst.FindAll({
        param($n)
        ($n -is [System.Management.Automation.Language.WhileStatementAst] -or
         $n -is [System.Management.Automation.Language.IfStatementAst])
      }, $true)) {
    if ($node -is [System.Management.Automation.Language.WhileStatementAst]) {
      if ($node.Condition.Extent.Text -notmatch $STALL_FLAG_PATTERN) { continue }
      $whileBody = $node.Body.Extent
      $whileCode = $code.Substring($whileBody.StartOffset, $whileBody.EndOffset - $whileBody.StartOffset)
      $whileEntry = [regex]::Match($whileCode, 'Test-SafeStopDuringCaptureFail', 'IgnoreCase')
      $spots += , @{ Kind = 'while'; Line = $node.Extent.StartLineNumber; Owner = (Get-StallOwnerName -Node $node)
        Node = $node; Loop = (Get-StallEnclosingLoop -Node $node); Start = $node.Extent.StartOffset; End = $node.Extent.EndOffset
        Body = $whileCode; PreCheck = ''
        EntryAt = $(if ($whileEntry.Success) { $whileBody.StartOffset + $whileEntry.Index } else { -1 }) }
      continue
    }
    # PS 5.1 의 IfStatementAst.Clauses 는 Tuple 컬렉션입니다 - 인덱스가 아니라 Item1/Item2 로
    # 꺼내야 합니다(인덱스로 접근하면 조용히 $null 이 되어 이 검사가 통째로 무력해집니다).
    foreach ($clause in $node.Clauses) {
      if ($clause.Item1.Extent.Text -notmatch $STALL_FLAG_PATTERN) { continue }
      $block = $clause.Item2
      $blockCode = $code.Substring($block.Extent.StartOffset, $block.Extent.EndOffset - $block.Extent.StartOffset)
      # '동결 지점' = 캡처 실패 때문에 **시간이 흐르지 않게 만드는** 자리입니다. 세 형태가 있습니다:
      #   ① 제자리 회전(continue)  ② 한도 되돌림(AddSeconds) - continue 없이 마감만 미루는 형태
      #   ③ 대기(if-wait) - continue·AddSeconds 없이 본문(주석 제외)에서 Start-Sleep 으로 기다린 뒤 뒤 코드로 떨어지는 형태
      # ★ 11차 점검: ①만 세는 바람에 ②(클리어 대기 본문의 마감 되돌림)가 감시망 밖이었고,
      #   그 자리의 공통 진입점을 지워도 52종이 전부 통과했습니다. 거긴 클리어 대기의 유일한
      #   게임 사망 감지 지점이라, 빠지면 무인 운용이 캡처 실패 중 영원히 돕니다.
      # ★ 2026-09-30 ⑥e 설계 2.13(리뷰 4차·5차): 마감 되돌림을 지운 동결 블록은 ①·② 어디에도 들지 않아 같은 이유로 감시망
      #   밖이 됩니다 - 계수를 지키려고 되돌림 코드를 남기지 않고 정의를 코드에 맞춰 ③ 을 더합니다(리뷰 5차 P1-1). 지금 ③ 은
      #   Clear-EventOverlay 의 서두 동결 한 곳입니다 (복귀 루프 동결 블록은 09-30 리뷰5 P2-1 로 ① continue 형).
      #   `return $false` 같은 즉시 이탈은 시간을 멈추지 않으므로 동결 지점이 아닙니다 (공용 스윕의 첫 판독 가드 한 줄도 그래서 계수 밖).
      # 2026-11-25: ① 은 이 절에 속한 continue 로 봅니다(Test-StallOwnContinue) - 줄 바꿈과 무관하고 조건 가지 안의 continue 도 듭니다.
      #   본문이 `continue` 하나뿐이면 ① 이 아니라 가드('if-guard')입니다 - 시간을 멈추는 일(안전 확인 · 탐침 · 대기)을 스스로 하지 않고
      #   다음 회전으로 넘기기만 하므로, 공통 진입점 · 탐침 대신 '넘겨받을 곳이 있는가' 를 봅니다. 형태는 가드 → ① → ② → ③ 순서로 정합니다
      #   (continue 와 AddSeconds 가 함께 있으면 ①, AddSeconds 와 Start-Sleep 이 함께 있으면 ② - 분류기 표본 P18 · P19).
      $bareContinue = ($block.Statements.Count -eq 1) -and
        ($block.Statements[0] -is [System.Management.Automation.Language.ContinueStatementAst])
      $kind = ''
      if ($bareContinue) { $kind = 'if-guard' }
      elseif (Test-StallOwnContinue -Block $block) { $kind = 'if-continue' }
      elseif ($blockCode -match 'AddSeconds') { $kind = 'if-renew' }
      elseif ($blockCode -match 'Start-Sleep') { $kind = 'if-wait' }
      if (-not $kind) { continue }
      # 이 회전에서 캡처를 한 번이라도 시도하는지 보려면 **감싼 반복문의 검사 이전 구간**도
      # 함께 봐야 합니다. 어떤 자리는 반복 첫 줄이 판독이라(Wait-ForScreen · 클리어 대기 본문) 그것이 복구 탐침이 되고,
      # 어떤 자리는 첫 줄이 Start-Sleep 이라 continue 하면 캡처 시도가 0이 됩니다(자기 잠금).
      $loop = Get-StallEnclosingLoop -Node $node
      $preCheck = ''
      if ($null -ne $loop -and $kind -ne 'if-guard') {
        $loopBody = $loop.Body.Extent
        # 이 if 문(모든 절 포함)의 앞 · 뒤 구간 - 형태마다 같은 회전에 실행되는 쪽만 씁니다
        $beforeIf = $code.Substring($loopBody.StartOffset, $node.Extent.StartOffset - $loopBody.StartOffset)
        $afterIf = $code.Substring($node.Extent.EndOffset, $loopBody.EndOffset - $node.Extent.EndOffset)
        if ($kind -eq 'if-continue') {
          # continue 형은 블록 뒤가 **실행되지 않으므로** 검사 이전 구간만 봅니다
          $preCheck = $beforeIf
        } elseif ($kind -eq 'if-renew') {
          # 한도 되돌림 형은 블록을 지나 **반복 본문 나머지가 그대로 실행**되므로, 블록 앞 · 뒤 어디서든
          # 캡처를 시도하면 복구를 감지할 수 있습니다 (예: 클리어 감시 본문은 되돌림 뒤 같은 회전의 화면 판정).
          # 2026-11-25: 다만 이 if 문 자신의 elseif · else 가지는 뺍니다 - 캡처 실패 회전은 그 가지를 타지 않으므로(아래 대기형과 같은 이유)
          #   그 안의 판독은 탐침이 아닙니다(분류기 표본 P20 - 옛 '반복 본문 전체' 는 그 가지의 판독으로도 통과했음).
          $preCheck = $beforeIf + "`n" + $afterIf
        } else {
          # 대기형은 블록을 담은 **if 문 전체(elseif·else 포함)가 끝난 뒤부터** 반복 본문 끝까지만 봅니다 (⑥e 설계 2.13 - 반영본 검증,
          # 09-30 리뷰4). 캡처 실패 회전은 같은 if 문의 elseif·else 가지를 실행하지 않으므로, '반복 본문 전체' 로 보면 Clear-EventOverlay 의
          # else 가지 판독에 걸려 이 검사가 늘 참이었습니다. 그 블록의 실제 탐침은 루프 끝 Test-KnownScreen 입니다 (아래 탐침 패턴에 포함)
          $preCheck = $afterIf
        }
      }
      $entryMatch = [regex]::Match($blockCode, 'Test-SafeStopDuringCaptureFail', 'IgnoreCase')
      $spots += , @{ Kind = $kind; Line = $clause.Item1.Extent.StartLineNumber; Owner = (Get-StallOwnerName -Node $node)
        Node = $node; Loop = $loop; Start = $node.Extent.StartOffset; End = $node.Extent.EndOffset
        Body = $blockCode; PreCheck = $preCheck
        EntryAt = $(if ($entryMatch.Success) { $block.Extent.StartOffset + $entryMatch.Index } else { -1 }) }
    }
  }
  # 가드 분류 - 아래 '맨 continue 가드' 절의 계약 그대로 (위임 → 한정 → 고아 순서로 정함):
  #   delegated(위임) = continue 한 다음 회전이 공통 진입점을 부르는 동결 지점을 지남 - ㉠ 같은 반복문에서 가드보다 앞에 끝나고 그 지점을
  #                     담은 블록이 가드도 담음 ㉡ 가드를 품은 지점이고, continue 가 그 지점을 다시 지나며 그 지점의 공통 진입점이 가드보다 앞
  #   bounded(한정)   = 위임처는 없지만 감싼 반복문이 foreach 문(정해진 목록을 한 번씩만 돎)
  #   orphan(고아)    = 둘 다 아님 (반복문 밖 · switch 안 포함)
  foreach ($guard in $spots) {
    if ($guard.Kind -ne 'if-guard') { continue }
    $guard.GuardClass = 'orphan'
    if ($null -eq $guard.Loop) { continue }
    $delegated = $false
    foreach ($spot in $spots) {
      if ($spot.Kind -eq 'if-guard') { continue }
      if (-not (Test-StallSpotEntry -Spot $spot)) { continue }
      if (Test-StallAstContains -Outer $spot.Node -Inner $guard.Node) {
        # ㉡ 가드를 품은 지점: if 형은 그 지점의 반복문, while 형은 그 while 자신으로 continue 가 돌아가야 그 지점을 다시 지나고,
        #    공통 진입점이 가드보다 앞이어야 합니다(가드가 먼저면 회전마다 진입점 앞에서 끊김 - 분류기 표본 G14)
        $target = $(if ($spot.Kind -eq 'while') { $spot.Node } else { $spot.Loop })
        if (-not [object]::ReferenceEquals($guard.Loop, $target)) { continue }
        if ($spot.EntryAt -lt 0 -or $spot.EntryAt -gt $guard.Start) { continue }
      } else {
        # ㉠ 가드보다 앞에 끝나는 지점: 같은 반복문으로 돌아가고, 그 지점을 담은 블록이 가드도 담아야 합니다
        #    (다른 조건 가지 안의 지점은 다음 회전에 안 탈 수 있음 - 분류기 표본 G10)
        if (-not [object]::ReferenceEquals($spot.Loop, $guard.Loop)) { continue }
        if ($spot.End -gt $guard.Start) { continue }
        if (-not (Test-StallAstContains -Outer $spot.Node.Parent -Inner $guard.Node)) { continue }
      }
      $delegated = $true
      break
    }
    if ($delegated) { $guard.GuardClass = 'delegated' }
    elseif ($guard.Loop -is [System.Management.Automation.Language.ForEachStatementAst]) { $guard.GuardClass = 'bounded' }
  }
  return $spots
}

function Get-StallUnmodeledShapes {
  # 위 분류기가 모형화하지 않는 모양 (2026-11-25 신설 파수) - 있으면 개수 행이 그대로여도 검사가 그 자리를 못 봅니다.
  #   ① 조건식이 캡처 실패 플래그를 담은 반복문 가운데 '조건이 플래그 단독인 while' 이 아닌 것 (do-while · do-until · for · 조건이 복합인 while)
  #   ② 조건이 플래그 단독인 if 절 안의 이름표 continue (가장 안쪽 반복문이 아닌 곳으로 돌아갈 수 있어 위임 판정의 전제가 깨짐)
  # 반환: '함수@줄:모양' 목록 (원문 순서 - 반복문 먼저, 이름표 continue 다음)
  param([string]$Source)
  $parseTokens = $null; $parseErrors = $null
  $sourceAst = [System.Management.Automation.Language.Parser]::ParseInput($Source, [ref]$parseTokens, [ref]$parseErrors)
  if ($parseErrors.Count -gt 0) { throw "분류 대상 소스 파서 오류: $($parseErrors[0].Message)" }
  $shapeNames = @{ WhileStatementAst = 'while(복합 조건)'; DoWhileStatementAst = 'do-while'; DoUntilStatementAst = 'do-until'
    ForStatementAst = 'for'; ForEachStatementAst = 'foreach' }
  $found = @()
  foreach ($loopAst in $sourceAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.LoopStatementAst] }, $true)) {
    $conditionText = $(if ($null -ne $loopAst.Condition) { [string]$loopAst.Condition.Extent.Text } else { '' })
    if ($conditionText -notmatch 'screenCaptureFailing') { continue }
    if (($loopAst -is [System.Management.Automation.Language.WhileStatementAst]) -and ($conditionText -match $STALL_FLAG_PATTERN)) { continue }
    $found += ('{0}@{1}:{2}' -f (Get-StallOwnerName -Node $loopAst), $loopAst.Extent.StartLineNumber, $shapeNames[$loopAst.GetType().Name])
  }
  foreach ($ifAst in $sourceAst.FindAll({ param($n) $n -is [System.Management.Automation.Language.IfStatementAst] }, $true)) {
    foreach ($clause in $ifAst.Clauses) {
      if ($clause.Item1.Extent.Text -notmatch $STALL_FLAG_PATTERN) { continue }
      $labeledContinues = @($clause.Item2.FindAll({ param($n)
            ($n -is [System.Management.Automation.Language.ContinueStatementAst]) -and ($null -ne $n.Label) }, $true)).Count
      if ($labeledContinues -gt 0) { $found += ('{0}@{1}:이름표 continue' -f (Get-StallOwnerName -Node $ifAst), $clause.Item1.Extent.StartLineNumber) }
    }
  }
  return $found
}

$stallSpots = @(Get-CaptureFreezeSpots -Source $workerSource)
$freezeSpots = @($stallSpots | Where-Object { $_.Kind -ne 'if-guard' })
$guardSpots = @($stallSpots | Where-Object { $_.Kind -eq 'if-guard' })
# 2026-11-25: 아래 다섯 개수는 검출을 바꾼 뒤에도 그대로입니다(그때 51 = while 12 + if-continue 36 + if-renew 2 + if-wait 1 - 2026-12-18 이동 갈래 판독 함수
#   +1 로 52 · 2026-12-21 파티장 '다시 하기'(⑥d)의 새 루프 셋으로 지금 55 = while 12 + if-continue 40 + if-renew 2 + if-wait 1). 새로 보이게 된
#   한 줄 `{ continue }` 9곳은 본문이 continue 하나뿐인 가드라 동결 지점 수에 넣지 않고 이 절 뒤쪽의 '맨 continue 가드' 행이 따로 셉니다 -
#   가드에 공통 진입점이 없다고 가드를 지우거나, 숫자를 맞추려고 블록 모양을 바꾸지 않습니다. 아래 행들의 옛 메모에 남은 '한 줄로 쓰면 계수를
#   조용히 빠져나감' 은 줄 머리 정규식 시절의 한계이고, 지금은 한 줄로 쓴 동결 블록도 같은 계수 · 같은 검사에 듭니다(분류기 표본 P02 · P03).
# 2026-12-23 +2 (시즌3 어비스 고르기): 던전 찾기(Open-AbyssDungeonDetail) · 난이도 찾기(Find-AbyssDifficultyPoint) 회전 서두의 동결 블록 (여러 줄 continue 형 - 공통 진입점 · 이번 회전 복구 탐침 · 마감 되돌림 없음)
Assert-Case '동결 지점 개수 (늘리면 이 숫자도 함께 올릴 것)' $freezeSpots.Count 60   # 2026-12-25 사냥터 첫 화면의 은동전 확인(Get-HtCoinShortage) 59 → 60: 두 번 보는 사이의 복구 대기 while +1 (같은 판독이 탐침 · 끊긴 시간을 세지 않는 10초 마감으로 끝) / 2026-12-24 시즌3 던전 57 → 59: 던전 '자동 재도전' 스위치 끄기(Invoke-DgAutoRetryToggleOff)의 서두 동결 블록 +1 · 던전 '파티 찾기' 글자 확인 뒤 동결 블록 +1 (둘 다 여러 줄 continue 형 - 같은 회전 복구 탐침 · 마감 없음) / 2026-12-21 구현 명세 ⑥d 13절 52 → 55: 파티장 새 루프 셋(첫 입장 Invoke-AbyssPartyEnterClick · 준비 취소 Invoke-AbyssReadyCancelClick · 시작 화면 판독 Read-AbyssLeaderStartScreen)의 서두 동결 블록 +3 (여러 줄 continue 형 - 같은 회전 복구 탐침 · 마감 되돌림 없음) / 2026-12-18 이동하기 설계 ② 51 → 52: 함께하기 이동 갈래 판독 함수(Read-AbyssMoveBranchKind)의 서두 동결 블록 +1 (여러 줄 continue 형 - 같은 회전 복구 탐침 · 마감 되돌림 없음(조정 마감이 캡처 실패 차분을 더함)) / 2026-11-21 클리어화면재터치 설계 v1 50 → 51: 어비스 클리어 화면 재터치 루프(Invoke-AbyssClearRetouch)의 서두 동결 블록 +1 (여러 줄 continue 형 - 추론 재입장 터치 루프와 같은 골격) / 2026-11-16 재입장대기_클리어화면 설계 7.3′ 49 → 50: 추론 재입장 클리어 화면 터치 루프(Invoke-AbyssPromptTimeoutClearTouch)의 서두 동결 블록 +1 (여러 줄 continue 형 - Invoke-AbyssRetryClick 과 같은 골격) / 2026-10-24 구현 명세 ⑤b4 3.4 48 → 49: 어비스 '다시 하기' 클릭 루프(Invoke-AbyssRetryClick)의 서두 동결 블록 +1 (여러 줄 continue 형 - 본류 호출 0 이어도 계수에 듦) / 2026-10-23 구현 명세 ⑤b3 2.3 47 → 48: 어비스 '다른 던전 가기' 대기(Wait-AbyssOtherSelection)의 서두 동결 블록 +1 (여러 줄 continue 형 - 호출 0 이어도 계수에 듦 · 확인 창의 한 줄 동결 if 는 본문 continue 가 줄 머리가 아니라 계수 밖) / 2026-10-18 구현 단위 ④′ 44 → 47: 시작부 팝업 정리 루프 셋(던전·사냥터·본류)의 게이트 회전 동결 while +3 (복구까지 동결 · 시도 되돌림 if 는 조건이 지역 변수라 계수 밖, 구현 명세 ④′ 1.7 ④) / 2026-10-18 구현 명세 ④ 2.1 43 → 44: 어비스 재입장 대기(Wait-AbyssReentry)의 서두 동결 블록 +1 (여러 줄 continue 형 - 호출 0 이어도 계수에 듦) / 2026-10-13 구현 명세 ② 2.5 42 → 43: 어비스 이어받기 시작 선분기 루프(Invoke-AbyssHandoffStart)의 서두 동결 블록 +1 (여러 줄 continue 형 - 같은 루프의 B2 단계는 따로 두지 않음, 명세 3.4) / 2026-10-01 ⑥e 43 → 42: 옛 파티원 사이클 동결 4곳 삭제(-4), 파티원 관측 루프 D·퇴장 절차 P 동결 +2, 대기형 정의로 Clear-EventOverlay 서두 동결 +1 (어비스 복귀 루프 동결 블록은 되돌림 삭제로 한도 되돌림 형 → continue 형 - 개수 불변) / 2026-09-26 +3: ⑥a 파티원 클리어 S 터치 루프(Invoke-AbyssMemberClearTouch) 서두 동결 + 구현 리뷰 1차 P1 - 파티원 시작 판정·시작 패널 판정의 유효 표본 루프 동결 2 / 2026-09-25 +1: Invoke-AbyssDeathExit(거점 부활 상한 뒤 던전 퇴장) 서두 동결 / 2026-09-21 던전 안 선택 화면 오판 핫픽스(설계 합의 A5 예상치 그대로): 시작 재매칭 입장 대기 루프 +1, 파티원 필드 복귀 루프 +1 (복귀 루프의 추적기 판독 뒤 if-continue 는 조건식이 플래그 단독이라 함께 계수 - 아래 if-continue 참고) / 2026-09-18 어비스 보상 화면 '나가기' 글자 클릭 헬퍼(Invoke-AbyssExitClick) 동결 +1 / 2026-09-16 어비스 '우연한 만남' 켜기 양보 후 제목 판독 동결 +1 / 2026-08-11 ⑤ +1 / 2026-08-15 냥코인 뽑기 캡처 실패 루프 +1, REROLL_WAIT 동결 블록 +1 / 2026-09-08 어비스 이동하기 루프 +1 / 2026-09-13 냥코인 규칙 15: PURCHASE_WAIT 동결(if + 내부 while) +2, 냥코인·골드 판독 직후 가드 +2, REROLL_WAIT 판독 직후 가드 +1 / 2026-09-14 REROLL_WAIT 동결 블록 내부 복구 대기 while +1
Assert-Case '동결 지점: while 형' (@($freezeSpots | Where-Object { $_.Kind -eq 'while' }).Count) 13   # 2026-12-25 사냥터 첫 화면의 은동전 확인 +1 / 2026-09-13 PURCHASE_WAIT 내부 복구 대기 +1 / 2026-09-14 REROLL_WAIT 내부 복구 대기 +1 / 2026-10-18 ④′ 시작부 동결 while +3
# 한도 되돌림 형 2곳 (Wait-ForScreen / 클리어 대기 본문). 11차에서 감시망에
# 새로 들어온 형태입니다 - 이 자리들이 캡처 실패 중 유일한 게임 사망 감지 지점입니다.
# 2026-10-01 ⑥e 3 → 2: 어비스 선택 화면 복귀 루프의 동결 블록이 마감 되돌림을 지우고(설계 2.13 - 되돌리면 실패 회전이 사이에 한 번씩 낄 때
#   마감이 영영 오지 않음, 09-30 리뷰4 P1-1) 양보 게이트 앞 복구 탐침 + 단독 줄 continue 형이 됐습니다(09-30 리뷰5 P2-1) - 아래 if-continue 로 셈.
#   되돌림을 되살리는 변이는 continue 가 있어 if-continue 로 남아 개수로는 못 잡습니다 - test_abyss_screen_signatures 의 '동결 블록 안
#   $deadline 대입 0건' 과 test_abyss_return_loop RL2 가 잡습니다.
Assert-Case '동결 지점: if-renew 형(한도 되돌림)' (@($freezeSpots | Where-Object { $_.Kind -eq 'if-renew' }).Count) 2
# if-continue 형이 3차 점검 때 9곳이었습니다(지금 수는 아래 if-continue 행) - 3차 점검이 while 7곳만 세는 바람에 이 9곳은 계약 밖에
# 있었습니다(공통 진입점 호출 여부는 우연히 전부 지키고 있었지만, 복구 탐침은 4곳이
# 빠져 무한 회전이었습니다 - 7차 점검에서 발견·수정).
# 2026-08-15 +1: 냥코인 REROLL_WAIT 동결 블록 (Stopwatch 정지+복구 탐침+continue) → 13곳
# 2026-09-09 +3: Resolve-DgEntryAfterYield / Resolve-HtEntryAfterYield 의 캡처 실패 동결(신설,
#   리뷰 P1 - 판독만 건너뛰어 캡처 시도 0회 → 무조건 unknown → exit 4 였음) +
#   어비스 **혼자하기** 이동하기 루프(함께하기 쪽과 비대칭이라 마감 되돌림·안전 중지가 빠져 있었음)
# 2026-09-10 +2: 던전·사냥터 '파티 찾기'의 양보 후 재판독 앞 캡처 실패 동결
Assert-Case '동결 지점: if-continue 형' (@($freezeSpots | Where-Object { $_.Kind -eq 'if-continue' }).Count) 44   # 2026-12-24 시즌3 던전 42 → 44: 던전 '자동 재도전' 스위치 끄기의 서두 동결 블록 +1 · 던전 '파티 찾기' 글자 확인 뒤 동결 블록 +1 (공통 진입점 · 이번 회전 복구 탐침 · 판독 수와 누르기 수를 쓰지 않음) / 2026-12-21 구현 명세 ⑥d 13절 37 → 40: 파티장 새 루프 셋(첫 입장 · 준비 취소 · 시작 화면 판독)의 서두 동결 블록 +3 (여러 줄 블록 - 공통 진입점 · 이번 회전 복구 탐침 · 마감 되돌림 없음(조정 마감 · 시계가 캡처 실패 차분을 더함)) / 2026-12-18 이동하기 설계 ② 36 → 37: 함께하기 이동 갈래 판독 함수(Read-AbyssMoveBranchKind)의 서두 동결 블록 +1 (여러 줄 블록 - 공통 진입점 · 이번 회전 복구 탐침 · 마감 되돌림 없음(조정 마감이 캡처 실패 차분을 더함)) / 2026-11-21 클리어화면재터치 설계 v1 35 → 36: 어비스 클리어 화면 재터치 루프(Invoke-AbyssClearRetouch)의 서두 동결 블록 +1 (여러 줄 블록 - 공통 진입점 · 이번 회전 복구 탐침 · 마감 되돌림 없음(시계가 캡처 실패 차분을 더함)) / 2026-11-16 재입장대기_클리어화면 설계 7.3′ 34 → 35: 추론 재입장 클리어 화면 터치 루프(Invoke-AbyssPromptTimeoutClearTouch)의 서두 동결 블록 +1 (여러 줄 블록 - 공통 진입점 · 이번 회전 복구 탐침 · 마감 되돌림 없음(시계가 캡처 실패 차분을 더함)) / 2026-10-24 구현 명세 ⑤b4 3.4 33 → 34: 어비스 '다시 하기' 클릭 루프(Invoke-AbyssRetryClick)의 서두 동결 블록 +1 (여러 줄 블록 - 공통 진입점 · 이번 회전 복구 탐침 · 마감 되돌림 없음(시계가 캡처 실패 차분을 더함) · 본류 호출 0 이어도 계수에 듦) / 2026-10-23 구현 명세 ⑤b3 2.3 32 → 33: 어비스 '다른 던전 가기' 대기(Wait-AbyssOtherSelection)의 서두 동결 블록 +1 (여러 줄 블록 - 공통 진입점 · 이번 회전 복구 탐침 · 마감 되돌림 없음 · 호출 0 이어도 계수에 듦) / 2026-10-18 구현 명세 ④ 2.1 31 → 32: 어비스 재입장 대기(Wait-AbyssReentry)의 서두 동결 블록 +1 (여러 줄 블록 - 공통 진입점 · 이번 회전 복구 탐침 · 마감 되돌림 없음, 명세 2.0-2 · 호출 0 이어도 계수에 듦) / 2026-10-13 구현 명세 ② 2.5 30 → 31: 이어받기 시작 선분기 루프 서두 동결 +1 (여러 줄 블록 - 공통 진입점 · 이번 회전 복구 탐침 · 마감 되돌림 없음, 명세 2.0-2. 한 줄 `if (...) { …; continue }` 로 쓰면 이 계수를 조용히 빠져나감) / 2026-10-01 ⑥e 31 → 30: 옛 파티원 사이클 -4, D·P 서두 동결 +2 (여러 줄 블록 - 한 줄 `if (...) { continue }` 로 쓰면 본문 continue 가 줄 머리가 아니라 계수를 조용히 빠져나감, 설계 §3 단언이 막음), 어비스 복귀 루프 동결 블록 +1 (한도 되돌림 형에서 옮겨 옴) / 2026-09-26 +3 (⑥a 파티원 클리어 S 터치 루프 + 파티원 시작 판정·시작 패널 판정 유효 표본 루프) / 2026-09-25 +1 (사망 화면 퇴장 헬퍼) / 2026-09-21 핫픽스 +2 (시작 재매칭 대기·파티원 필드 복귀 루프의 서두 동결) / 2026-09-18 어비스 나가기 글자 클릭 헬퍼 +1 / 2026-09-16 어비스 우연한 만남 켜기 제목 판독 뒤 +1 / 2026-09-08 어비스 이동하기 +1 / 2026-09-13 냥코인 규칙 15 +4 (PURCHASE_WAIT·냥코인·골드·REROLL_WAIT 판독 직후)
# 대기형 1곳 (2026-10-01 ⑥e 설계 2.13 - 09-30 리뷰4 정의, 09-30 리뷰5 로 1곳): Clear-EventOverlay 의 서두 동결(안전 확인 + 2초 대기 뒤 같은
# 회전의 루프 끝 Test-KnownScreen 이 복구 탐침). 어비스 복귀 루프 동결 블록을 옛 대기형으로 되돌리는 변이는 이 값이 2·if-continue 31 이 되어 잡힙니다
Assert-Case '동결 지점: if-wait 형(대기)' (@($freezeSpots | Where-Object { $_.Kind -eq 'if-wait' }).Count) 1
$loopMissing = @()
foreach ($spot in $freezeSpots) {
  if (-not (Test-StallSpotEntry -Spot $spot)) { $loopMissing += "$($spot.Kind)@$($spot.Line)" }
}
if ($loopMissing.Count -gt 0) { "     └ 누락: $($loopMissing -join ', ')" }
Assert-Case '동결 지점 전부가 공통 진입점을 호출' $loopMissing.Count 0
# 복구 탐침도 필수입니다 - 플래그는 캡처가 성공해야만 풀리므로 판독을 건너뛰기만 하면
# 화면이 돌아와도 영영 감지하지 못합니다 (2026-08-07 실사고)
# ★ 7차 점검이 이 검사를 넣자마자 **던전/사냥터 4곳(fieldDeadline·floorDeadline·
#   optionsDeadline·returnDeadline)** 이 걸렸습니다. 전부 `Start-Sleep` 으로 회전을 시작해
#   continue 하면 그 회전에 캡처 시도가 0이고, 바로 다음 줄이 한도를 40초로 되돌려
#   **무한 회전**이 되던 자리입니다 (채집에서 2026-08-07 에 고친 자기 잠금과 같은 형태).
#   판독 함수 이름은 자리마다 달라 '캡처를 여는 호출' 전체를 후보로 둡니다.
$probePattern = 'Test-CaptureRecovered|Get-GameRegionCapture|Get-GameRegionOcrText|Get-GameOcrText|' +
  'Find-GameTextPoint|Get-GamePixel|Test-ExitButton|Get-DgTributeCost|Find-HtEntryButtonPoint|Get-EnterButtonText|' +
  # 2026-09-10: Read-DgTitleText 는 내부에서 Get-GameRegionOcrText 를 부르는 판독 래퍼라
  # 캡처를 엽니다 (던전 '파티 찾기' 동결 분기의 복구 탐침)
  # 2026-09-18: Find-AbyssExitButtonPoint 는 Get-GameRegionOcrWords 로 캡처를 엽니다 (어비스 나가기 글자 클릭 헬퍼의 복구 탐침)
  # 2026-10-01 ⑥e 설계 2.13(반영본 검증, 09-30 리뷰4): Test-KnownScreen 은 여러 판독으로 캡처를 엽니다 (대기형 Clear-EventOverlay 의 루프 끝 복구 탐침 -
  #   그 호출을 지우면 대기형 블록의 '이 if 문 뒤' 창에 탐침이 없어 아래 검사가 잡습니다)
  # 2026-12-18 이동하기 설계: Get-AbyssPartyButtonKind 는 첫 판독(파티 · 기존 영역)으로 캡처를 엽니다 (함께하기 이동 루프 동결 지점의 복구 탐침 -
  #   그 루프가 하단 버튼 판정을 이 함수로 부름. 옛 탐침 Get-EnterButtonText 는 이 함수 안으로 들어감)
  # 2026-12-25: Read-HtCoinShortage 는 Get-GameRegionCapture 로 화면 한 장을 뜹니다 (사냥터 첫 화면 은동전 확인의 복구 탐침)
  'Read-DgTitleText|Find-AbyssExitButtonPoint|Get-GameRegionOcrWords|Test-KnownScreen|Get-AbyssPartyButtonKind|Read-HtCoinShortage|& \$Condition'
function Test-StallSpotProbe {
  # 이 지점이 도는 회전 구간에 캡처를 여는 호출 이름이 있는가 - 본문 + 분류기가 잘라 둔 '같은 회전에 실행되는 구간'. 둘 다 주석을 뺀 코드 글입니다
  # (2026-11-25: 원문으로 찾던 때는 감싼 반복문 구간의 설명 주석에 든 판독 함수 이름만으로도 통과할 수 있었습니다 - 분류기 표본 P06).
  # 글자 일치라 문자열 안의 이름도 치고, 구간 안의 판독이 캡처 실패 회전에 실제로 실행되는지(앞선 조건 · 단락 평가)는 보지 않습니다.
  param($Spot)
  return [bool]((([string]$Spot.Body) + "`n" + ([string]$Spot.PreCheck)) -match $probePattern)
}
$probeMissing = @()
foreach ($spot in $freezeSpots) {
  if (-not (Test-StallSpotProbe -Spot $spot)) { $probeMissing += "$($spot.Kind)@$($spot.Line)" }
}
if ($probeMissing.Count -gt 0) { "     └ 복구 탐침 누락: $($probeMissing -join ', ')" }
Assert-Case '동결 지점 전부가 이번 회전에 캡처를 시도한다(자기 잠금 방지)' $probeMissing.Count 0
# ※ '한도를 되돌리는 블록은 그 안에 탐침이 있어야 한다'는 더 엄한 규칙도 시험해 봤지만
#   두 되돌림형 자리(Wait-ForScreen · 클리어 대기 본문)는 **반복 첫 줄이 판독**이라(각각 `& $Condition`, 컷신 '넘기' 탐색) 회전마다
#   캡처를 시도합니다. 한도를 되돌려도 플래그가 풀리므로 무한이 아닙니다. 위 검사가 이미
#   '이번 회전 구간에 캡처를 여는 호출이 있는가' 를 보므로 중복 규칙은 두지 않습니다.

# ── 맨 continue 가드 (2026-11-25 신설) ───────────────────────────────────────
# 본문이 `continue` 하나뿐인 `if ($script:screenCaptureFailing) { continue }` 는 캡처 실패면 이 회전의 남은 판정을 버리고 다음 회전으로 넘기는
# 가드입니다 - 판독 뒤에 두면 '판독 도중 끊긴 캡처의 음성을 믿지 않음', 판독 앞(대기 바로 뒤)에 두면 '이미 실패 중이면 이 회전의 판독을 건너뜀'.
# 안전 확인도 복구 탐침도 스스로 하지 않으므로 넘겨받는 곳을 봅니다:
#   위임 = continue 한 다음 회전이 공통 진입점을 부르는 동결 지점을 지난다 - 그 지점의 안전 확인 · 복구 탐침은 위 두 검사가 봅니다. 두 모양을 받습니다:
#          ㉠ 같은 반복문에서 가드보다 앞에 끝나는 지점이고, 그 지점을 담은 블록이 가드도 담는다(다른 조건 가지 안의 지점은 다음 회전에 안 탈 수 있음)
#          ㉡ 가드를 품은 지점(동결 블록 안 · 그 if 문의 else 가지 · while 형 본문)이고, continue 가 그 지점을 다시 지나며(if 형은 같은 반복문,
#             while 형은 그 while 자신으로 돌아감) 그 지점의 공통 진입점이 가드보다 앞이다.
#          정적 근사입니다 - 같은 블록 안이라도 다음 회전이 그 지점 앞에서 끊기는지(앞선 break · return · 조건 변수)는 보지 않습니다. 던전 · 사냥터
#          '파티 찾기' 처럼 동결 블록이 조건 가지 안이면 다음 회전도 그 가지를 타는지는 그 루프의 재확인 표시가 정하고, 그것은 실행 진리표
#          tests\test_party_find_yield.ps1 이 봅니다.
#   한정 = 위임처는 없지만 감싼 반복문이 foreach 문이다 - 정해진 목록을 한 번씩만 돌므로, 안전 확인 없이 도는 회전이 목록 길이만큼으로 끝납니다.
#          그 뒤를 받는 곳 · 회전을 써 버리는 것(규칙 15 ②③) · 남은 회전에 캡처를 시도하는지(⑤)는 이 검사 밖이라, 지금 자리를 목록(든 함수:목록 식)으로
#          못 박습니다 - 목록을 늘리거나 새 한정 가드를 두면 그 행이 바뀌어 사람이 봅니다. for 문은 본문에서 셈 변수를 되돌릴 수 있어(던전 입장
#          루프의 `$enterTry--` 뒤 continue 같은 꼴) 끝을 정적으로 보장하지 못하므로 한정으로 치지 않습니다.
# 어느 쪽도 아니면 '고아' 입니다 - 규칙 15 의 안전 확인(④)을 거치지 않는 회전이라, 가드를 지워 숫자를 맞추지 말고 그 반복문에 가드보다 앞선
# 동결 블록을 두거나 가드 자리를 동결 블록으로 바꿉니다. 반복문 서두에서 동결을 맡는 헬퍼(생활 메뉴의 Wait-LifeCaptureAlive)는 이 정적 검사가
# 보지 못해 고아로 나오고, switch 가지 안의 가드도 continue 가 switch 에 묶여 고아입니다.
# 세는 범위: 조건이 플래그 단독인 가드만입니다 - `플래그 -or 일련번호 불일치` 처럼 조건이 복합인 continue 가드는 이 표 밖입니다.
# 지금 9곳: 위임 5 = 클릭 뒤 목표 화면 대기(원래 화면 판독 뒤) 1 · 던전 '파티 찾기' 양보 뒤 재판독 2(제목 · 토글 자리) · 사냥터 '파티 찾기'
#   양보 뒤 재판독 1 · 생활 시작 확인의 팝업 처리 뒤 1 / 한정 4 = 어비스 복귀의 '어비스' 클릭 확인 고리 1 · '다른 던전 가기' 클릭 확인 고리 1 ·
#   생활 '생활 스킬' 전환 확인 고리 2 (넷 다 클릭 뒤 4~6회만 보는 짧은 확인 고리이고, 가드가 대기 바로 뒤 · 판독 앞입니다. 앞의 둘은 고리가 끝나면
#   continue 로 바깥 반복문 서두의 동결 블록에 닿고, 생활 둘은 받는 반복문 없이 '전환을 확인하지 못했습니다' 로 이번 메뉴 회전을 접습니다).
# 2026-12-23 +1(위임): 어비스 던전 찾기가 목록을 읽은 뒤 - 읽는 도중 캡처가 끊기면 그 회전의 빈 목록을 '없음' 으로 치지 않고 서두의 동결 블록으로 돌아갑니다
Assert-Case '맨 continue 가드 개수 (늘리면 이 숫자도 함께 올릴 것)' $guardSpots.Count 10
Assert-Case '맨 continue 가드: 위임 - 든 함수 (원문 순서)' `
  ((@($guardSpots | Where-Object { $_.GuardClass -eq 'delegated' } | Sort-Object { $_.Start } | ForEach-Object { $_.Owner })) -join ' · ') `
  'Open-AbyssDungeonDetail · Invoke-ClickUntil · Invoke-NormalDungeonCycle · Invoke-NormalDungeonCycle · Invoke-HuntingGroundCycle · Invoke-LifeGatherCycle'
Assert-Case '맨 continue 가드: 한정 - 든 함수:foreach 목록 (원문 순서)' `
  ((@($guardSpots | Where-Object { $_.GuardClass -eq 'bounded' } | Sort-Object { $_.Start } |
      ForEach-Object { '{0}:{1}' -f $_.Owner, $_.Loop.Condition.Extent.Text })) -join ' · ') `
  'Return-ToAbyssSelection:1..6 · Wait-AbyssOtherSelection:1..6 · Invoke-LifeMenuSequence:1..4 · Invoke-LifeMenuSequence:1..4'
$guardOrphans = @($guardSpots | Where-Object { $_.GuardClass -eq 'orphan' } | ForEach-Object { '{0}@{1}' -f $_.Owner, $_.Line })
if ($guardOrphans.Count -gt 0) { "     └ 고아 가드: $($guardOrphans -join ', ')" }
Assert-Case '맨 continue 가드에 고아 없음(위임도 한정도 아닌 가드 0)' $guardOrphans.Count 0

# ── 분류기 밖 모양 (2026-11-25 신설 파수) ───────────────────────────────────
# 위 분류기는 조건이 플래그 단독인 while 과 if 절만 봅니다. 아래 두 모양은 개수 행을 건드리지 않고 들어올 수 있어 워커에 0 이어야 합니다:
#   ① 조건이 캡처 실패 플래그를 담은 반복문 가운데 '조건이 플래그 단독인 while' 이 아닌 것(do-while · do-until · for · 조건이 복합인 while) -
#      안전 확인도 복구 탐침도 없는 대기 고리를 이 꼴로 넣어도 위 행들은 그대로입니다
#   ② 조건이 플래그 단독인 if 절 안의 이름표 continue - 가장 안쪽 반복문이 아닌 곳으로 돌아가 위 위임 판정의 전제가 깨집니다
# 생기면 그 자리를 위 꼴(조건이 플래그 단독인 while · if)로 쓰거나, 분류기를 그 꼴까지 넓히고 표본 행을 더합니다.
$unmodeledShapes = @(Get-StallUnmodeledShapes -Source $workerSource)
if ($unmodeledShapes.Count -gt 0) { "     └ 분류기 밖 모양: $($unmodeledShapes -join ', ')" }
Assert-Case '분류기 밖 모양 0 (플래그를 담은 do · for · 복합 조건 반복문 · 플래그 절 안의 이름표 continue)' $unmodeledShapes.Count 0

# ── 분류기 진리표 (합성 표본, 2026-11-25 신설) ─────────────────────────────────
# 위 개수 행들은 '워커가 지금 이 모양이다' 만 말합니다. 분류 규칙이 틀어져도 워커에 그 모양이 없으면 개수는 그대로라, 규칙의 가지마다 작은
# 표본 함수를 두고 같은 분류기(Get-CaptureFreezeSpots)의 결과를 고정합니다. 표본은 실행하지 않고 읽기만 합니다.
# 표기: 종류/진입점 유무/탐침 유무 (가드는 종류/위임 · 한정 · 고아), 한 함수에 둘이면 원문 순서로 ' + '.
$stallFixture = @'
function P01 {
  while ($true) {
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      Start-Sleep -Seconds 1
      continue
    }
    Step-Next
  }
}
function P02 {
  while ($true) {
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { Test-SafeStopDuringCaptureFail; Start-Sleep -Seconds 1; continue }
    Step-Next
  }
}
function P03 {
  while ($true) {
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { $missCount = 0; continue }
    Step-Next
  }
}
function P04 {
  while ($true) {
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) {
      Start-Sleep -Seconds 1   # Test-SafeStopDuringCaptureFail 은 반복문 서두가 부릅니다
      continue
    }
    Step-Next
  }
}
function P05 {
  while ($true) {
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) {
      <# Test-SafeStopDuringCaptureFail #>
      Start-Sleep -Seconds 1
      continue
    }
    Step-Next
  }
}
function P06 {
  while ($true) {
    Start-Sleep -Seconds 1   # 판독(Get-GameOcrText)은 동결 블록 뒤에서 합니다
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      continue
    }
    $text = Get-GameOcrText -Game $Game
  }
}
function P07 {
  while ($true) {
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      if (-not $recovered) {
        Start-Sleep -Seconds 1
        continue
      }
    }
    Step-Next
  }
}
function P08 {
  while ($true) {
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      foreach ($index in 1..3) { if ($index -eq 2) { continue } }
      Start-Sleep -Seconds 1
    }
    $text = Get-GameOcrText -Game $Game
  }
}
function P09 {
  while ($true) {
    $text = Get-GameOcrText -Game $Game
    if ($done) { break }
    elseif ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      Start-Sleep -Seconds 1
      continue
    }
  }
}
function P10 {
  while ((Get-Date) -lt $deadline) {
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      $deadline = (Get-Date).AddSeconds(40)
    }
    $text = Get-GameOcrText -Game $Game
  }
}
function P11 {
  while ($true) {
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      Start-Sleep -Seconds 2
    } else {
      Step-Next
    }
    if (Test-KnownScreen -Game $Game) { break }
  }
}
function P12 {
  while ($true) {
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      Start-Sleep -Seconds 2
    } else {
      $text = Get-GameOcrText -Game $Game
    }
    Step-Next
  }
}
function P13 {
  while ($script:screenCaptureFailing) {
    Test-SafeStopDuringCaptureFail
    Start-Sleep -Seconds 1
    [void](Test-CaptureRecovered -Game $Game)
  }
}
function P14 {
  $text = Get-GameOcrText -Game $Game
  while ($script:screenCaptureFailing) {
    Test-SafeStopDuringCaptureFail
    Start-Sleep -Seconds 1
  }
}
function P15 {
  while ($true) {
    if ($script:screenCaptureFailing) { return $false }
    if ($script:screenCaptureFailing) { break }
    if ($script:screenCaptureFailing) { $probeFailed = $true }
    Step-Next
  }
}
function P16 {
  while ($true) {
    if (-not $script:screenCaptureFailing) { continue }
    if ($script:screenCaptureFailing -or $other) { continue }
    while ($script:screenCaptureFailing -and $other) { Start-Sleep -Seconds 1 }
  }
}
function P17 {
  while ($true) {
    if (($script:screenCaptureFailing)) { Test-SafeStopDuringCaptureFail; [void](Test-CaptureRecovered -Game $Game); continue }
    Step-Next
  }
}
function G01 {
  while ($true) {
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      [void](Test-CaptureRecovered -Game $Game)
      Start-Sleep -Seconds 1
      continue
    }
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { continue }
    Step-Next
  }
}
function G02 {
  while ($true) {
    while ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      [void](Test-CaptureRecovered -Game $Game)
      Start-Sleep -Seconds 1
    }
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { continue }
    Step-Next
  }
}
function G03 {
  while ($true) {
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { continue }
    Step-Next
  }
}
function G04 {
  while ($true) {
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { continue }
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      [void](Test-CaptureRecovered -Game $Game)
      Start-Sleep -Seconds 1
      continue
    }
  }
}
function G05 {
  while ($true) {
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) {
      Start-Sleep -Seconds 1
      continue
    }
    $more = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { continue }
  }
}
function G06 {
  while ($true) {
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      [void](Test-CaptureRecovered -Game $Game)
      Start-Sleep -Seconds 1
      continue
    }
    while (-not $sent) {
      $text = Get-GameOcrText -Game $Game
      if ($script:screenCaptureFailing) { continue }
      $sent = $true
    }
  }
}
function G07 {
  foreach ($try in 1..4) {
    Start-Sleep -Milliseconds 900
    if ($script:screenCaptureFailing) { continue }
    Step-Next
  }
}
function G08 {
  for ($try = 0; $try -lt 4; $try++) {
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { continue }
    Step-Next
  }
}
function G09 {
  while ($true) {
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      [void](Test-CaptureRecovered -Game $Game)
      Start-Sleep -Seconds 1
      continue
    }
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) {
      # 판독 도중 끊긴 캡처 - 다음 회전 서두의 동결 블록이 받습니다
      continue
    }
    Step-Next
  }
}
function P18 {
  while ($true) {
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { Test-SafeStopDuringCaptureFail; $deadline = (Get-Date).AddSeconds(40); continue }
  }
}
function P19 {
  while ((Get-Date) -lt $deadline) {
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { Test-SafeStopDuringCaptureFail; $deadline = (Get-Date).AddSeconds(40); Start-Sleep -Seconds 1 }
  }
}
function P20 {
  while ((Get-Date) -lt $deadline) {
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      $deadline = (Get-Date).AddSeconds(40)
    } else {
      $text = Get-GameOcrText -Game $Game
    }
    Start-Sleep -Seconds 1
  }
}
function P21 {
  while ($true) {
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      Start-Sleep -Seconds 1   # AddSeconds 로 마감을 미루지는 않습니다
    }
    $text = Get-GameOcrText -Game $Game
  }
}
function P22 {
  while ($true) {
    if ($script:screenCaptureFailing) {
      $missCount = 0   # Start-Sleep 없이 다음 판정으로 넘어갑니다
    }
    Step-Next
  }
}
function P23 {
  $text = Get-GameOcrText -Game $Game
  if ($script:screenCaptureFailing) { Test-SafeStopDuringCaptureFail; Start-Sleep -Seconds 1; continue }
}
function P24 {
  while ($true) {
    Test-SafeStopDuringCaptureFail
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { Start-Sleep -Seconds 1; continue }
  }
}
function P25 {
  while ($true) {
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      for ($index = 0; $index -lt 3; $index++) { if ($index -eq 1) { continue } }
      Start-Sleep -Seconds 1
    }
    $text = Get-GameOcrText -Game $Game
  }
}
function P26 {
  while ($script:screenCaptureFailing) {
    Start-Sleep -Seconds 1   # Test-SafeStopDuringCaptureFail 은 호출부가 부릅니다
    [void](Test-CaptureRecovered -Game $Game)
  }
}
function P27 {
  while ($true) {
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      switch ($mode) { 'a' { continue } }
      Start-Sleep -Seconds 1
    }
    $text = Get-GameOcrText -Game $Game
  }
}
function G10 {
  while ($true) {
    if ($retry) {
      if ($script:screenCaptureFailing) { Test-SafeStopDuringCaptureFail; [void](Test-CaptureRecovered -Game $Game); Start-Sleep -Seconds 1; continue }
    }
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { continue }
  }
}
function G11 {
  while ($true) {
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      Start-Sleep -Seconds 1
      [void](Test-CaptureRecovered -Game $Game)
      if ($script:screenCaptureFailing) { continue }
      $recovered = $true
      continue
    }
    $text = Get-GameOcrText -Game $Game
  }
}
function G12 {
  while ($true) {
    while ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      [void](Test-CaptureRecovered -Game $Game)
      if ($script:screenCaptureFailing) { continue }
      Start-Sleep -Seconds 1
    }
    $text = Get-GameOcrText -Game $Game
  }
}
function G13 {
  while ($true) {
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      [void](Test-CaptureRecovered -Game $Game)
      Start-Sleep -Seconds 1
      continue
    } else {
      $text = Get-GameOcrText -Game $Game
      if ($script:screenCaptureFailing) { continue }
    }
  }
}
function G14 {
  while ($true) {
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) {
      if ($script:screenCaptureFailing) { continue }
      Test-SafeStopDuringCaptureFail
      Start-Sleep -Seconds 1
      continue
    }
  }
}
function G15 {
  while ($script:screenCaptureFailing) {
    Test-SafeStopDuringCaptureFail
    [void](Test-CaptureRecovered -Game $Game)
    Start-Sleep -Seconds 1
  }
  $text = Get-GameOcrText -Game $Game
  if ($script:screenCaptureFailing) { continue }
}
function G16 {
  while ((Get-Date) -lt $deadline) {
    if ($script:screenCaptureFailing) { Test-SafeStopDuringCaptureFail; $deadline = (Get-Date).AddSeconds(40) }
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { continue }
  }
}
function G17 {
  while ($true) {
    if ($script:screenCaptureFailing) { Test-SafeStopDuringCaptureFail; Start-Sleep -Seconds 2 }
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { continue }
  }
}
function G18 {
  foreach ($try in 1..4) {
    if ($script:screenCaptureFailing) { Test-SafeStopDuringCaptureFail; [void](Test-CaptureRecovered -Game $Game); Start-Sleep -Seconds 1; continue }
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { continue }
  }
}
function G19 {
  do {
    if ($script:screenCaptureFailing) { Test-SafeStopDuringCaptureFail; [void](Test-CaptureRecovered -Game $Game); Start-Sleep -Seconds 1; continue }
    $text = Get-GameOcrText -Game $Game
    if ($script:screenCaptureFailing) { continue }
  } until ($done)
}
function G20 {
  while ($true) {
    if ($script:screenCaptureFailing) { Test-SafeStopDuringCaptureFail; [void](Test-CaptureRecovered -Game $Game); Start-Sleep -Seconds 1; continue }
    $text = Get-GameOcrText -Game $Game
    switch ($mode) { 'a' { if ($script:screenCaptureFailing) { continue } } }
  }
}
function G21 {
  while ($true) {
    if ($script:screenCaptureFailing) { Test-SafeStopDuringCaptureFail; [void](Test-CaptureRecovered -Game $Game); Start-Sleep -Seconds 1; continue }
    for ($try = 0; $try -lt 3; $try++) {
      $text = Get-GameOcrText -Game $Game
      if ($script:screenCaptureFailing) { continue }
    }
  }
}
function G22 {
  while ($true) {
    if ($script:screenCaptureFailing) {
      Test-SafeStopDuringCaptureFail
      [void](Test-CaptureRecovered -Game $Game)
      while (-not $settled) { $text = Get-GameOcrText -Game $Game; if ($script:screenCaptureFailing) { continue }; $settled = $true }
      continue
    }
  }
}
'@
function Get-StallSpotSignature {
  param($Spot)
  if ($Spot.Kind -eq 'if-guard') {
    return ('if-guard/' + @{ delegated = '위임'; bounded = '한정'; orphan = '고아' }[[string]$Spot.GuardClass])
  }
  return ('{0}/{1}/{2}' -f $Spot.Kind,
    $(if (Test-StallSpotEntry -Spot $Spot) { '진입점' } else { '진입점없음' }),
    $(if (Test-StallSpotProbe -Spot $Spot) { '탐침' } else { '탐침없음' }))
}
$stallFixtureRows = @(
  # 동결 블록의 모양 - 줄 바꿈과 무관하게 같은 분류 (줄 머리 정규식 시절에 P02 는 대기형으로 잘못 분류되고 P03 은 아예 보이지 않던 모양)
  @('P01', '여러 줄 동결 블록', 'if-continue/진입점/탐침'),
  @('P02', '같은 블록을 한 줄로 써도 같음', 'if-continue/진입점/탐침'),
  @('P03', '한 줄 { 대입; continue } 는 동결 블록 - 진입점이 없으면 누락으로 잡힘', 'if-continue/진입점없음/탐침'),
  # 주석은 근거가 아님 - 줄 끝 주석 · 블록 주석 · 감싼 구간의 설명 주석 · 형태를 가르는 글자
  @('P04', '진입점 이름이 줄 끝 주석에만 있으면 없음', 'if-continue/진입점없음/탐침'),
  @('P05', '진입점 이름이 블록 주석에만 있으면 없음', 'if-continue/진입점없음/탐침'),
  @('P06', '탐침 이름이 주석에만 있으면 없음 (판독은 블록 뒤라 이 회전에 안 돎)', 'if-continue/진입점/탐침없음'),
  @('P21', 'AddSeconds 가 주석에만 있으면 되돌림형이 아님 - 대기형', 'if-wait/진입점/탐침'),
  @('P22', 'Start-Sleep 이 주석에만 있고 코드는 대입뿐이면 대상 아님', '(없음)'),
  @('P26', 'while 형 - 진입점 이름이 줄 끝 주석에만 있으면 없음', 'while/진입점없음/탐침'),
  # 어느 continue 가 이 절의 것인가
  @('P07', '조건 가지 안의 continue 도 이 절의 것', 'if-continue/진입점/탐침'),
  @('P08', '안쪽 foreach 의 continue 는 이 절의 것이 아님 - 대기형으로 분류', 'if-wait/진입점/탐침'),
  @('P25', '안쪽 for 의 continue 도 이 절의 것이 아님 - 대기형으로 분류', 'if-wait/진입점/탐침'),
  @('P27', '안쪽 switch 의 continue 는 switch 에 묶임 - 대기형으로 분류', 'if-wait/진입점/탐침'),
  @('P09', 'elseif 절도 같은 검사', 'if-continue/진입점/탐침'),
  # 형태를 정하는 순서 (가드 → 회전 → 되돌림 → 대기)
  @('P18', 'continue 와 AddSeconds 가 함께 있으면 회전형', 'if-continue/진입점/탐침'),
  @('P19', 'AddSeconds 와 Start-Sleep 이 함께 있으면 되돌림형 - 블록 앞의 판독도 탐침', 'if-renew/진입점/탐침'),
  # 나머지 형태와 그 형태가 보는 구간
  @('P10', '한도 되돌림 - 블록 뒤의 판독도 탐침', 'if-renew/진입점/탐침'),
  @('P20', '한도 되돌림 - 이 if 문의 else 가지에만 있는 판독은 캡처 실패 회전에 돌지 않으므로 탐침이 아님', 'if-renew/진입점/탐침없음'),
  @('P11', '대기형 - 이 if 문 뒤에서 탐침을 찾음', 'if-wait/진입점/탐침'),
  @('P12', '대기형 - else 가지에만 있는 판독은 캡처 실패 회전에 돌지 않으므로 탐침이 아님', 'if-wait/진입점/탐침없음'),
  @('P13', 'while 형 - 본문 안의 탐침', 'while/진입점/탐침'),
  @('P14', 'while 형 - 반복문 밖의 판독은 탐침이 아님', 'while/진입점/탐침없음'),
  @('P23', '반복문 밖의 회전형 - 같은 회전 구간이 없어 앞줄의 판독은 탐침이 아님', 'if-continue/진입점/탐침없음'),
  @('P24', '진입점은 블록 안에서만 봄 - 반복문 서두의 호출은 치지 않음', 'if-continue/진입점없음/탐침'),
  # 대상이 아닌 것
  @('P15', 'return · break · 대입만 있는 절은 시간을 멈추지 않으므로 대상 아님', '(없음)'),
  @('P16', '조건이 플래그 단독이 아니면 대상 아님', '(없음)'),
  @('P17', '괄호로 한 번 감싼 플래그 조건은 대상', 'if-continue/진입점/탐침'),
  # 맨 continue 가드 - 위임 ㉠ (가드보다 앞에 끝나는 지점)
  @('G01', '가드 - 같은 반복문의 앞선 동결 블록에 위임', 'if-continue/진입점/탐침 + if-guard/위임'),
  @('G02', '가드 - 같은 반복문의 앞선 while 형 동결에 위임', 'while/진입점/탐침 + if-guard/위임'),
  @('G09', '가드 - 여러 줄로 쓰고 주석을 달아도 같은 가드', 'if-continue/진입점/탐침 + if-guard/위임'),
  @('G16', '가드 - 앞선 되돌림형 동결도 위임처', 'if-renew/진입점/탐침 + if-guard/위임'),
  @('G17', '가드 - 앞선 대기형 동결도 위임처', 'if-wait/진입점/탐침 + if-guard/위임'),
  @('G18', '가드 - foreach 안이라도 위임처가 있으면 한정이 아니라 위임', 'if-continue/진입점/탐침 + if-guard/위임'),
  @('G19', '가드 - do-until 안의 앞선 동결 블록에 위임', 'if-continue/진입점/탐침 + if-guard/위임'),
  @('G10', '가드 - 앞선 동결 블록이 다른 조건 가지 안이면 고아 (다음 회전에 안 탈 수 있음)', 'if-continue/진입점/탐침 + if-guard/고아'),
  @('G04', '가드 - 동결 블록이 가드보다 뒤에 있으면 고아 (가드가 먼저 회전을 끊음)', 'if-guard/고아 + if-continue/진입점/탐침'),
  @('G05', '가드 - 앞선 블록이 공통 진입점을 부르지 않으면 고아', 'if-continue/진입점없음/탐침 + if-guard/고아'),
  @('G06', '가드 - 동결 블록이 바깥 반복문에만 있으면 고아 (continue 는 안쪽 while 로 돌아감)', 'if-continue/진입점/탐침 + if-guard/고아'),
  @('G21', '가드 - 동결 블록이 바깥 반복문에만 있으면 고아 (안쪽 for)', 'if-continue/진입점/탐침 + if-guard/고아'),
  # 맨 continue 가드 - 위임 ㉡ (가드를 품은 지점)
  @('G11', '가드 - 동결 블록 안, 진입점 뒤의 가드는 위임', 'if-continue/진입점/탐침 + if-guard/위임'),
  @('G12', '가드 - while 형 본문 안, 진입점 뒤의 가드는 위임 (그 while 로 돌아감)', 'while/진입점/탐침 + if-guard/위임'),
  @('G13', '가드 - 동결 if 문의 else 가지 안의 가드는 위임 (다음 회전이 동결 블록을 지남)', 'if-continue/진입점/탐침 + if-guard/위임'),
  @('G14', '가드 - 동결 블록 안이라도 진입점보다 앞이면 고아', 'if-continue/진입점/탐침 + if-guard/고아'),
  @('G22', '가드 - 동결 블록 안의 안쪽 반복문에 들면 고아 (continue 가 안쪽 반복문으로 돌아가 동결 블록을 다시 지나지 않음)', 'if-continue/진입점/탐침 + if-guard/고아'),
  # 맨 continue 가드 - 한정 · 그 밖의 고아
  @('G07', '가드 - 위임처 없는 foreach 문 안이면 한정', 'if-guard/한정'),
  @('G08', '가드 - for 문은 본문에서 셈 변수를 되돌릴 수 있어 끝을 정적으로 보장하지 못함 - 고아', 'if-guard/고아'),
  @('G03', '가드 - 동결 지점이 없는 반복문이면 고아', 'if-guard/고아'),
  @('G15', '가드 - 반복문 밖이면 앞선 while 형 동결이 있어도 고아', 'while/진입점/탐침 + if-guard/고아'),
  @('G20', '가드 - switch 가지 안이면 고아 (continue 가 switch 에 묶임)', 'if-continue/진입점/탐침 + if-guard/고아')
)
$stallFixtureSpots = @(Get-CaptureFreezeSpots -Source $stallFixture)
$stallFixtureNames = @([regex]::Matches($stallFixture, '(?m)^function ([PG]\d\d) \{') | ForEach-Object { $_.Groups[1].Value })
# 표본과 행이 하나씩 짝인지는 이름 목록으로 견줍니다 - 개수만 견주면 한 행을 다른 표본의 행으로 바꿔 써도 같은 수라 표본 하나가 행 없이 남습니다
$stallRowNames = @($stallFixtureRows | ForEach-Object { $_[0] })
Assert-Case '분류기 표본: 표본 함수 이름과 행 이름이 하나씩 짝 (정렬한 목록이 같음)' `
  ((@($stallFixtureNames | Sort-Object)) -join ',') ((@($stallRowNames | Sort-Object)) -join ',')
foreach ($row in $stallFixtureRows) {
  $actual = '(표본 없음)'
  if ($stallFixtureNames -contains $row[0]) {
    $parts = @($stallFixtureSpots | Where-Object { $_.Owner -eq $row[0] } | Sort-Object { $_.Start } | ForEach-Object { Get-StallSpotSignature -Spot $_ })
    $actual = $(if ($parts.Count -gt 0) { $parts -join ' + ' } else { '(없음)' })
  }
  Assert-Case ('분류기 {0}: {1}' -f $row[0], $row[1]) $actual $row[2]
}
# 분류기 밖 모양 파수의 표본 - 조건이 플래그 단독인 while(U06)은 넘기고 나머지를 알아봐야 합니다
$unmodeledFixture = @'
function U01 { do { Start-Sleep -Seconds 1 } while ($script:screenCaptureFailing) }
function U02 { do { Start-Sleep -Seconds 1 } until (-not $script:screenCaptureFailing) }
function U03 { for (; $script:screenCaptureFailing; ) { Start-Sleep -Seconds 1 } }
function U04 { while ($script:screenCaptureFailing -or $retry) { Start-Sleep -Seconds 1 } }
function U05 { :outer while ($true) { foreach ($index in 1..2) { if ($script:screenCaptureFailing) { continue outer } } } }
function U06 { while ($script:screenCaptureFailing) { Test-SafeStopDuringCaptureFail; Start-Sleep -Seconds 1 } }
'@
Assert-Case '분류기 밖 모양 표본: do-while · do-until · for · 복합 조건 while · 이름표 continue 를 알아보고 플래그 단독 while 은 넘김' `
  ((@(Get-StallUnmodeledShapes -Source $unmodeledFixture)) -join ' · ') 'U01@1:do-while · U02@2:do-until · U03@3:for · U04@4:while(복합 조건) · U05@5:이름표 continue'

# ── ② 공통 진입점이 게임 생존을 확인한다 ────────────────────────────────────
# 2026-11-25: 아래 본문 변수들은 모두 주석을 뺀 사본입니다($safeStopBody · $successBody · $scaledBody · $waitBody · $clickBody · $b) - 원문(Extent.Text)이면
#   코드를 바꾸고 그 글자를 주석에만 남겨도 단언이 통과합니다(예: `exit 4` 를 `return   # exit 4` 로). Remove-SourceComments 는 길이를 그대로 두므로
#   거리 창 `[\s\S]{0,N}` 도 원문과 같은 값이고, 지금 단언 결과는 원문일 때와 같습니다. 아래 $scaledCode · $waitCodeEarly · $waitCodeOnly 는 본문 변수가
#   원문이던 때 따로 만든 사본이라 이제 본문 변수와 같은 값입니다(옛 단언과 근거 주석을 그대로 두려고 이름을 남김).
$safeStopBody = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Test-SafeStopDuringCaptureFail')))
# 코드 1(오류)이 아니라 4(조건부 정상 정지). 게임 사망은 자동 복구 불가라 재시도할 이유가
# 없는데, 코드 1 이면 커스텀 모드가 죽은 게임에 워커를 2번 더 붙입니다. 게다가 함수 안의
# exit 는 최상위 catch 를 건너뛰어 오류 세트도 안 남습니다 (4차 점검).
Assert-Case '생존 확인: 프로세스 종료면 조건 정지(코드 4)로 마침' `
  ([bool]($safeStopBody -match '게임 프로세스가 종료되어[\s\S]{0,120}exit 4')) 'True'
Assert-Case '생존 확인: 죽은 게임에 오류 재시도를 유발하지 않음(exit 1 아님)' `
  ([bool]($safeStopBody -match '게임 프로세스가 종료되어[\s\S]{0,200}exit 1')) 'False'
# ★ 7차 점검 변이 실측: 아래 핸들 소실 분기의 `exit 4` 를 `exit 1` 로 바꿔도 52종이 전부
#   통과했습니다. 위 단언의 옛 패턴 `HasExited[\s\S]{0,600}exit 4` 가 **다른 분기(프로세스
#   종료)의 exit 4** 를 끌어다 쓰고, 아래 52-53행은 숫자 60만 봤기 때문입니다. 그래서 각
#   분기의 종료 코드를 **문구와 짝지어** 따로 못 박습니다 (양방향 - 있어야 할 것과 없어야 할 것).
Assert-Case '생존 확인: 창 핸들 소실도 조건 정지(코드 4)' `
  ([bool]($safeStopBody -match '게임 창을 찾을 수 없는 상태가 60초[\s\S]{0,160}exit 4')) 'True'
Assert-Case '생존 확인: 창 핸들 소실을 오류 코드로 마치지 않는다' `
  ([bool]($safeStopBody -match '게임 창을 찾을 수 없는 상태가 60초[\s\S]{0,160}exit 1')) 'False'
Assert-Case '생존 확인: 종료 판정 전에 Refresh (MainWindowHandle 캐시 방지)' `
  ([bool]($safeStopBody -match '\$script:gameProcess\.Refresh\(\)')) 'True'
Assert-Case '생존 확인: 핸들 접근 실패도 사라진 것으로 취급' `
  ([bool]($safeStopBody -match 'catch \{ \$gameGone = \$true \}')) 'True'
Assert-Case '생존 확인: 창 핸들 소실은 60초 이어질 때만 종료(전환 중 오탐 방지)' `
  ([bool]($safeStopBody -match 'MainWindowHandle -eq \[IntPtr\]::Zero[\s\S]{0,300}60')) 'True'
# ★ 그 60초는 **핸들이 사라진 시각**부터 재야 합니다. 처음엔 $script:captureFailingSince
#   (= 캡처 실패가 시작된 시각)를 썼는데, 그러면 RDP 단절 등으로 캡처 실패가 이미 60초를
#   넘긴 뒤 핸들이 **한 번만 깜빡여도** 즉시 종료합니다 (2026-08-09 4차 점검 - 잘못된 시계).
Assert-Case '생존 확인: 핸들 소실 전용 시계를 쓴다' `
  ([bool]($safeStopBody -match '\$script:gameWindowMissingSince')) 'True'
Assert-Case '생존 확인: 캡처 실패 시작 시각으로 핸들 유예를 재지 않는다' `
  ([bool]($safeStopBody -match 'MainWindowHandle -eq \[IntPtr\]::Zero[\s\S]{0,200}captureFailingSince')) 'False'
Assert-Case '생존 확인: 핸들이 돌아오면 유예 시계를 초기화(연속 60초 요구)' `
  ([bool]($safeStopBody -match '\$script:gameWindowMissingSince = \$null')) 'True'
# ★ 캡처가 **복구되면** 동결 루프를 더 이상 돌지 않으므로, 그 안에서만 초기화하면 옛 시각이
#   그대로 남습니다. 나중에 핸들이 잠깐 0이 되면 과거 시각 기준으로 '60초 지속'이 즉시 참이
#   되어 회차가 바로 정지합니다 (5차 점검 실행 확인: captureFailing=False 인데 age=300).
$successBody = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Register-CaptureSuccess')))
Assert-Case '생존 확인: 캡처 복구 시에도 핸들 시계를 푼다' `
  ([bool]($successBody -match '\$script:gameWindowMissingSince = \$null')) 'True'

# 시퀀스: 소실 30초 → **캡처 복구**(동결 루프 이탈) → 한참 뒤 핸들이 잠깐 0
# 복구에서 시계를 안 풀면 두 번째 소실이 즉시 정지가 된다
function Step-ClockWithRecovery {
  param([bool]$HandleZero, [bool]$CaptureOk, [double]$Now, $MissingSince, [bool]$ResetOnRecovery)
  # ★ 캡처가 복구되면 동결 루프를 빠져나가므로 Test-SafeStopDuringCaptureFail 이 **아예
  #   호출되지 않습니다**. 그 안에서만 초기화하는 옛 동작에서는 시계가 그대로 남습니다.
  #   (처음 이 시뮬레이션은 복구 회전에도 함수가 도는 것처럼 써서 결함을 가렸습니다.)
  if ($CaptureOk) {
    if ($ResetOnRecovery) { return @{ MissingSince = $null; Stop = $false } }
    return @{ MissingSince = $MissingSince; Stop = $false }
  }
  if (-not $HandleZero) { return @{ MissingSince = $null; Stop = $false } }
  if ($null -eq $MissingSince) { $MissingSince = $Now }
  return @{ MissingSince = $MissingSince; Stop = [bool](($Now - $MissingSince) -ge 60) }
}
foreach ($mode in @($true, $false)) {
  $clk = $null; $verdict = '계속'
  foreach ($st in @(
      @{ T = 0;   Zero = $true;  Ok = $false },
      @{ T = 30;  Zero = $true;  Ok = $false },
      @{ T = 35;  Zero = $false; Ok = $true  },   # 캡처 복구
      @{ T = 400; Zero = $true;  Ok = $false })) {
    $r = Step-ClockWithRecovery -HandleZero $st.Zero -CaptureOk $st.Ok -Now $st.T -MissingSince $clk -ResetOnRecovery:$mode
    $clk = $r.MissingSince
    if ($r.Stop) { $verdict = '즉시정지' }
  }
  Assert-Case "시퀀스: 복구 시 시계 초기화 $(if ($mode) { '있음' } else { '없음(옛 동작)' })" `
    $verdict $(if ($mode) { '계속' } else { '즉시정지' })
}

# 시퀀스 진리표: '정상 → 30초 소실 → 정상 복귀 → 오래된 캡처 실패 중 소실 재발' 에서
# 두 번째 소실이 즉시 종료되면 안 됩니다 (연속이 아니므로 시계가 처음부터 다시 시작).
function Step-WindowMissingClock {
  param([bool]$HandleZero, [double]$Now, $MissingSince)
  if (-not $HandleZero) { return @{ MissingSince = $null; Stop = $false } }
  if ($null -eq $MissingSince) { $MissingSince = $Now }
  return @{ MissingSince = $MissingSince; Stop = [bool](($Now - $MissingSince) -ge 60) }
}
$clock = $null
$seq = @()
foreach ($step in @(
    @{ T = 0;   Zero = $false }, @{ T = 10;  Zero = $true },  @{ T = 40;  Zero = $true },
    @{ T = 45;  Zero = $false }, @{ T = 300; Zero = $true },  @{ T = 330; Zero = $true },
    @{ T = 365; Zero = $true })) {
  $r = Step-WindowMissingClock -HandleZero $step.Zero -Now $step.T -MissingSince $clock
  $clock = $r.MissingSince
  $seq += $(if ($r.Stop) { "T$($step.T):정지" } else { "T$($step.T):계속" })
}
Assert-Case '시퀀스: 30초 소실 → 복귀 → 오래된 실패 중 재소실은 즉시 정지하지 않음' `
  ($seq -join ' ') 'T0:계속 T10:계속 T40:계속 T45:계속 T300:계속 T330:계속 T365:정지'
Assert-Case '생존 확인: 기존 안전 중지(F9) 계약은 유지' `
  ([bool]($safeStopBody -match 'safeStopFlagPath[\s\S]{0,400}120[\s\S]{0,600}exit 4')) 'True'
Assert-Case '배선: 게임 프로세스를 스크립트 스코프에 보관' `
  ([bool]($workerCode -match '\$script:gameProcess = \$game')) 'True'

# 진리표: 생존 판정식만 떼어내 확인 (실제 프로세스 없이 순수 판정)
function Test-ShouldStopForDeadGame {
  param([bool]$HasProcess, [bool]$Exited, [bool]$HandleZero, [int]$MissingSeconds)
  if (-not $HasProcess) { return 'continue' }
  if ($Exited) { return 'exit4-dead' }
  if ($HandleZero -and $MissingSeconds -ge 60) { return 'exit4-nowindow' }
  return 'continue'
}
Assert-Case '진리표: 프로세스 종료 → 즉시 조건 정지' (Test-ShouldStopForDeadGame $true $true $false 0) 'exit4-dead'
Assert-Case '진리표: 핸들 0 + 10초 → 계속 대기(전환 중일 수 있음)' (Test-ShouldStopForDeadGame $true $false $true 10) 'continue'
Assert-Case '진리표: 핸들 0 + 60초 → 조건 정지' (Test-ShouldStopForDeadGame $true $false $true 60) 'exit4-nowindow'
Assert-Case '진리표: 정상 생존 → 계속 대기' (Test-ShouldStopForDeadGame $true $false $false 300) 'continue'
Assert-Case '진리표: 프로세스 참조 없음 → 계속(초기화 전)' (Test-ShouldStopForDeadGame $false $false $false 300) 'continue'

# ── ③ 최소화는 복원을 기다린 뒤에만 던진다 ──────────────────────────────────
$scaledBody = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-ScaledScreenPoint')))
$waitBody = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Wait-GameRestoredIfMinimized')))
$clickBody = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Click-GamePoint')))
# ★ 대기는 **클릭 진입점에만** 둡니다. 공용 입구(Get-ScaledScreenPoint)에 두면 픽셀 판정의
#   표본 수(한 판정에 27회) × 재시도 횟수만큼 곱해져 수십 분을 무음으로 태웁니다
#   (4차 점검 실측: 27표본 × 25초 × 5회전 ≈ 56분, catch { continue } 가 예외를 삼킴).
Assert-Case '최소화: 공용 입구는 기다리지 않고 즉시 던진다(곱셈 방지)' `
  ([bool]($scaledBody -match 'IsIconic[\s\S]{0,120}throw')) 'True'
$scaledCode = Remove-SourceComments -Text $scaledBody
Assert-Case '최소화: 공용 입구에 대기 루프가 없다' `
  ([bool]($scaledCode -match 'Invoke-AutoRefocus|Start-Sleep')) 'False'
Assert-Case '최소화: 클릭 진입점에서만 복원을 기다린다' `
  ([bool]($clickBody -match 'Wait-GameRestoredIfMinimized -Game \$Game')) 'True'
Assert-Case '최소화: 대기 함수가 복원을 시도한다' `
  ([bool]($waitBody -match 'Invoke-AutoRefocus -Game \$Game')) 'True'
# ★ 7차 변이 실측: 루프 안 **복원 감지 4줄**을 통째로 지워도 이 파일의 단언이 전부 통과했습니다
#   (test_guard_constants 만 잡았음). 그러면 창이 곧 돌아와도 예산 25초를 끝까지 태우고
#   거짓 경고를 남기며, Click-GamePoint 는 호출부가 80여 곳이라 클릭 1회마다 25초가 붙습니다.
#   이 계약의 주인은 이 파일이므로 여기에도 앵커를 답니다 (아래 $waitCodeOnly 정의보다
#   앞이라 여기서 따로 만듭니다 - 주석에 걸리는 거짓 안심을 피하려면 코드 사본이어야 합니다).
$waitCodeEarly = Remove-SourceComments -Text $waitBody
Assert-Case '최소화: 복원되면 즉시 탈출한다(예산을 끝까지 태우지 않음)' `
  ([bool]($waitCodeEarly -match "IsIconic\(\`$Game\.MainWindowHandle\)\) \{\s*\r?\n\s*Write-RunLog '\[안내\] 최소화된 게임 창을 복원해 진행합니다\.'\s*\r?\n\s*return")) 'True'
Assert-Case '최소화: IsIconic 검사는 진입 1 + 루프 1 = 정확히 2곳' `
  ([regex]::Matches($waitCodeEarly, 'IsIconic\(\$Game\.MainWindowHandle\)').Count) 2
# ★ 캡처 경로의 스로틀($script:lastMinimizedRestoreAt)을 **공유하면 안 됩니다.** 캡처가 방금
#   복원을 시도해 시각을 찍어 둔 상태로 들어오면 '이미 기다린 실패'로 오해해 17ms 만에
#   복원 0회로 반환하고, 바로 뒤 Get-ScaledScreenPoint 가 throw 해 회차가 죽습니다
#   (5차 점검 실행 확인). 끝내 복원 안 되면 어차피 예외로 끝나므로 스로틀 자체가 불필요합니다.
$waitCodeOnly = Remove-SourceComments -Text $waitBody
Assert-Case '최소화: 캡처 경로 스로틀을 공유하지 않는다' `
  ([bool]($waitCodeOnly -match 'lastMinimizedRestoreAt')) 'False'
# 직접 좌표 변환을 쓰는 곳도 같은 복원 계약에 넣어야 합니다 (난이도 알약 탐색 / 생활 목록 드래그 / 공지 X - 창 크기로 자리를 재므로 복원 뒤에 재야 합니다)
Assert-Case '최소화: 복원 대기를 부르는 곳 5곳 (클릭 + 난이도 + 생활 스크롤 + 공지 X + 어비스 목록 끌기)' `
  ([regex]::Matches($workerCode, 'Wait-GameRestoredIfMinimized -Game \$Game').Count) 5
foreach ($direct in @('Find-DgDifficultyPoint', 'Invoke-LifeListScroll', 'Invoke-AbyssListDrag')) {
  $b = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @($direct)))
  Assert-Case "최소화: $direct 도 복원 계약에 포함" `
    ([bool]($b -match 'Wait-GameRestoredIfMinimized -Game \$Game')) 'True'
}
# ★ 이 두 단언은 7차 점검 전까지 **주석에만 걸려 있었습니다.** $waitBody 는 AST 의
#   Extent.Text 라 주석을 포함하는데, 6차에서 로그 문구를 바꾼 뒤에도 설명 주석에 옛 문구가
#   남아 계속 초록이었습니다. 즉 '문구 계약을 검증한다'는 착각만 준 거짓 안심이었고,
#   누군가 주석을 정리하면 동작은 그대로인데 2건이 FAIL 로 터지는 상태이기도 했습니다.
#   → 위에서 만들어 둔 주석 제거본($waitCodeOnly)으로 **실제 로그 문구**를 못 박습니다.
Assert-Case '최소화: 대기 종료를 실제 결과 표현으로 남긴다' `
  ([bool](($waitCodeOnly -match '복원 대기를 끝냅니다') -and
          ($waitCodeOnly -match '클릭 경로면 이어서 회차가 오류로 끝납니다'))) 'True'
Assert-Case '최소화: 대기 진입/종료를 로그로 남긴다(무음 금지)' `
  ([bool](($waitCodeOnly -match '복원을 기다립니다') -and ($waitCodeOnly -match '복원 대기를 끝냅니다'))) 'True'
# 호출부마다 뒷일이 다르므로(생활 스크롤은 Focus-Game 이 살려 진행) 결과를 단정하면 안 됩니다
Assert-Case '최소화: 옛 단정 문구를 코드에 되살리지 않는다' `
  ([bool]($waitCodeOnly -match '회차를 오류로 마칩니다')) 'False'
# ★ 대기 예산은 **횟수가 아니라 시간**이고, 유휴 기준(기본 15초)을 넘길 수 있어야 합니다.
#   '12회 x 1초'로 썼더니 우리 입력이 유휴를 0으로 리셋해 Invoke-AutoRefocus 가 12초 내내
#   막히고 **실제 복원 시도 0회**로 같은 예외를 던졌습니다 (4차 점검 실측).
Assert-Case '최소화: 대기 예산이 유휴 기준을 넘긴다(횟수 아닌 시간)' `
  ([bool]($waitBody -match '\$restoreBudget = \[Math\]::Max\(25, \[int\]\$refocusIdleSeconds \+ 10\)')) 'True'
Assert-Case '최소화: 고정 횟수 루프가 아니다' `
  ([bool]($waitBody -match 'for \(\$restoreTry = 1; \$restoreTry -le \d+;')) 'False'
Assert-Case '최소화: 복원 시도는 간격 제한(Focus-Game 이 ~2초라 매초 연타 금지)' `
  ([bool]($waitBody -match '\$lastRestoreTry[\s\S]{0,120}-ge 3')) 'True'

# 예산 계산 진리표: 유휴 설정이 커져도 최소 한 번은 시도할 수 있어야 합니다
function Get-RestoreBudget { param([int]$IdleSeconds) return [Math]::Max(25, $IdleSeconds + 10) }
Assert-Case '예산: 기본 유휴 15초 → 25초' (Get-RestoreBudget 15) 25
Assert-Case '예산: 유휴 0(검사 없음) → 최소 25초' (Get-RestoreBudget 0) 25
Assert-Case '예산: 유휴 60초 → 70초 (항상 유휴보다 큼)' (Get-RestoreBudget 60) 70
Assert-Case '예산: 어떤 유휴 설정에서도 예산 > 유휴' `
  ([bool](@(0, 5, 15, 30, 60, 120, 300) | ForEach-Object { (Get-RestoreBudget $_) -gt $_ } | Where-Object { -not $_ } | Measure-Object).Count -eq 0) 'True'
Assert-Case '최소화: 끝내 안 되면 대기한 시간을 밝히고 클릭을 건너뛴다' `
  ([bool]($waitBody -match '\$\{restoreBudget\}초를 기다렸지만')) 'True'
Assert-Case '최소화: 복원 시도는 유휴 계약을 지키는 경로(Focus-Game 직접 호출 아님)' `
  ([bool]($waitBody -notmatch 'Focus-Game -Game \$Game')) 'True'
Assert-Case '최소화: 기존 과소 창 throw 는 유지' `
  ([bool]($scaledBody -match '게임 창 크기가 너무 작습니다')) 'True'


# ── 주석 제거 사본 확인 (2026-11-25) ─────────────────────────────────────────
# 위 사본들이 정말 주석 없는 사본인지 봅니다 - 옛 방식(줄 머리 '#' 줄만 버림)이나 원문으로 되돌리면 줄 끝 주석이 남아 이 행이 잡습니다
# (줄 끝 주석이 없는 함수 사본은 옛 방식과 구별되지 않습니다 - 원문과는 구별됩니다).
function Get-CommentTokenCount {
  param([string]$Text)
  $commentTokens = $null; $commentErrors = $null
  [void][System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$commentTokens, [ref]$commentErrors)
  return @($commentTokens | Where-Object { $_.Kind -eq [System.Management.Automation.Language.TokenKind]::Comment }).Count
}
$strippedCopies = [ordered]@{ '$workerCode' = $workerCode; '$safeStopBody' = $safeStopBody; '$successBody' = $successBody
  '$scaledBody' = $scaledBody; '$waitBody' = $waitBody; '$clickBody' = $clickBody
  '$scaledCode' = $scaledCode; '$waitCodeEarly' = $waitCodeEarly; '$waitCodeOnly' = $waitCodeOnly }
$commentLeft = @($strippedCopies.Keys | Where-Object { (Get-CommentTokenCount -Text $strippedCopies[$_]) -gt 0 })
if ($commentLeft.Count -gt 0) { "     └ 주석이 남은 사본: $($commentLeft -join ', ')" }
Assert-Case "주석 제거 사본 $($strippedCopies.Count)개 모두 주석 토큰 0" $commentLeft.Count 0

exit $fails
