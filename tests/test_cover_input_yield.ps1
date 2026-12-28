# 다른 창이 게임을 가릴 때 - 누르기 · 키가 물러난 까닭 (2026-12-27 신설 - '다른 창' 설계의 시험 I행)
#
# 관측: 누르기와 키가 못 나간 까닭이 로그마다 '사용자 조작' 과 '커서 미확인' 둘로만 적혀, 앞으로 못 올린 키까지 커서 탓으로 적혔습니다. 까닭을 말로 바꾸는 곳을
# 하나로 모읍니다(Get-InputSkipText).
#
# 가려졌거나 최소화된 게임에는 누르기 · 키 · 끌기를 하지 않고 물러납니다. 까닭은 손을 댄 때와 같은 'user-active' 라 부른 고리가 횟수를 쓰지 않습니다(규칙 4).
#
# 단: I1 ~ I5 누르기 셋(가려짐 · 최소화 · 물림 · 조작 · 커서) / I18 · I20 · W25 누르기 바로 앞의 둘째 확인과 커서 되돌리기 / I6 ~ I10 · I21 키 둘 / I11 ~ I14 올리기 /
#     I15 채집 목록 끌기 / I16 까닭을 말로 바꾸기. 내보내는 값(I17)은 행마다 앞에 함께 적습니다. 이벤트 넘기기의 Space(I19)는 화면 모형이 이미 있는 test_event_overlay_yield 10절에,
#     어비스 목록 끌기는 test_abyss_dungeon_pick ④ 에 있습니다.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$workerPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'mabinogi_run_once.ps1'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -ceq "$Expected") { "OK   $Name" }
  else { "FAIL $Name : 실제 [$Actual] 기대 [$Expected]"; $script:fails++ }
}

# ── I16. 까닭 → 말 ──────────────────────────────────────────────────────────
$skipTextSource = ''
try { $skipTextSource = [string](@(Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-InputSkipText'))[0]) } catch { $skipTextSource = '' }
Check-Equal 'I16 까닭을 말로 바꾸는 함수가 워커에 있음' ($skipTextSource.Length -gt 0) $true
if (-not $skipTextSource) { exit 1 }
. ([scriptblock]::Create($skipTextSource))

# 누르기와 키의 까닭은 변수가 따로입니다. 어느 쪽을 넣었는지는 부르는 쪽이 정하므로, 함수가 변수를 스스로 읽으면 다른 쪽의 말이 나옵니다 → 두 쪽 모두 엉뚱한 값을 넣어 둡니다
$script:lastClickPerformed = $true; $script:lastClickSkipReason = 'POISON'; $script:lastClickSkipDetail = 'minimized'
$script:lastKeyPerformed = $true; $script:lastKeySkipReason = 'POISON'; $script:lastKeySkipDetail = 'covered'
foreach ($case in @(
    @{ K = '누르기'; R = 'user-active'; D = ''; E = '사용자 조작' },
    @{ K = '누르기'; R = 'user-active'; D = 'touching'; E = '사용자 조작' },
    @{ K = '누르기'; R = 'user-active'; D = 'covered'; E = '다른 창에 가려짐' },
    @{ K = '누르기'; R = 'user-active'; D = 'minimized'; E = '게임 창 최소화' },
    @{ K = '누르기'; R = 'user-active'; D = 'stale-read'; E = '화면을 새로 읽은 뒤 누름' },
    @{ K = '누르기'; R = 'cursor-not-ready'; D = ''; E = '커서 미확인' },
    @{ K = '누르기'; R = 'cursor-not-ready'; D = 'covered'; E = '커서 미확인' },   # 자세한 값은 'user-active' 에만 붙습니다 - 앞 회전의 값이 남아 있어도 안 봄
    @{ K = '키'; R = 'user-active'; D = 'touching'; E = '사용자 조작' },
    @{ K = '키'; R = 'user-active'; D = 'covered'; E = '다른 창에 가려짐' },
    @{ K = '키'; R = 'user-active'; D = 'minimized'; E = '게임 창 최소화' },
    @{ K = '키'; R = 'not-foreground'; D = ''; E = '게임 창을 앞으로 못 올림' },
    @{ K = '키'; R = 'not-foreground'; D = 'covered'; E = '게임 창을 앞으로 못 올림' })) {
  Check-Equal ("I16 {0} '{1}' · 자세한 값 '{2}'" -f $case.K, $case.R, $case.D) (Get-InputSkipText -Reason $case.R -Detail $case.D) $case.E
}
Check-Equal 'I16 자세한 값을 안 넘기면 손댐으로 적음' (Get-InputSkipText -Reason 'user-active') '사용자 조작'
Check-Equal 'I16 부르는 것만으로 두 까닭의 변수가 바뀌지 않음' `
  ('{0}/{1}/{2} · {3}/{4}/{5}' -f $script:lastClickPerformed, $script:lastClickSkipReason, $script:lastClickSkipDetail, $script:lastKeyPerformed, $script:lastKeySkipReason, $script:lastKeySkipDetail) `
  'True/POISON/minimized · True/POISON/covered'
# 부르는 자리는 모두 문법 나무로 봅니다 (2026-12-27 점검 - 자세한 값을 빼거나 키의 까닭을 누르기 줄에 넣어도 떨어지는 시험이 없던 자리가 스물하나).
# 까닭을 가려져 물러난 때와 손댄 때로 가르는 것이 자세한 값이라, 빼면 가려진 때에도 '사용자 조작' 으로 적힙니다. 새 자리를 더하면 아래 수를 고칩니다
$callerTree = [System.Management.Automation.Language.Parser]::ParseFile((Resolve-Path -LiteralPath $workerPath).Path, [ref]$null, [ref]$null)
$callerNodes = @($callerTree.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true))
$argumentKinds = @{
  '-Reason $script:lastClickSkipReason -Detail $script:lastClickSkipDetail' = '누르기'; '-Reason $script:lastKeySkipReason -Detail $script:lastKeySkipDetail' = '키'
  '-Reason $dispatchSkipReason -Detail $dispatchSkipDetail' = '부활 · 자세히'; '-Reason $dispatchSkipReason' = '부활'; "-Reason 'not-foreground'" = '앞 창 아님'
}
$kindCounts = @{}; $strangeCalls = @()
foreach ($call in @($callerNodes | Where-Object { $_.GetCommandName() -eq 'Get-InputSkipText' })) {
  $argumentText = ($call.Extent.Text -replace '\s+', ' ') -replace '^Get-InputSkipText ', ''
  $kind = $argumentKinds[$argumentText]
  if (-not $kind) { $strangeCalls += "$($call.Extent.StartLineNumber)줄 $argumentText"; continue }
  $kindCounts[$kind] = 1 + [int]$kindCounts[$kind]
  if ($kind -notin @('누르기', '키')) { continue }
  # 같은 함수 안에서 바로 앞에 부른 입력 함수가 그 까닭의 주인이어야 합니다
  $owner = $call.Parent
  while ($owner -and $owner -isnot [System.Management.Automation.Language.FunctionDefinitionAst]) { $owner = $owner.Parent }
  $ownerStart = $(if ($owner) { $owner.Extent.StartOffset } else { 0 })
  $sender = @($callerNodes | Where-Object { $_.GetCommandName() -match '^(Click-\w+|Invoke-LifeWindowCloseClick|Press-Key\w*)$' -and $_.Extent.StartOffset -gt $ownerStart -and $_.Extent.StartOffset -lt $call.Extent.StartOffset } |
      Sort-Object { $_.Extent.StartOffset })[-1]
  $senderKind = $(if (-not $sender) { '없음' } elseif ($sender.GetCommandName() -like 'Press-Key*') { '키' } else { '누르기' })
  if ($senderKind -ne $kind) { $strangeCalls += "$($call.Extent.StartLineNumber)줄 까닭은 $kind · 바로 앞 입력은 $senderKind" }
}
Check-Equal 'I16 못 누른 까닭을 적는 자리: 까닭과 자세한 값이 같은 쪽 · 바로 앞 입력의 것' ($strangeCalls -join ' / ') ''
Check-Equal 'I16 못 누른 까닭을 적는 자리의 수' ((@($kindCounts.Keys | Sort-Object) | ForEach-Object { "$_ $($kindCounts[$_])" }) -join ' · ') '누르기 42 · 부활 2 · 부활 · 자세히 1 · 앞 창 아님 2 · 키 2'


# ── 여기부터는 다른 창 · 손 · 시간을 흉내 내는 가짜 세계(sim_cover_world.ps1) 위에서 소스 함수를 그대로 돌립니다 ──
. (Join-Path $PSScriptRoot 'sim_cover_world.ps1')
$inputFunctions = @('Focus-Game', 'Invoke-AutoRefocus', 'Get-CoverSkipDetail', 'Get-FocusWithdrawDetail', 'Test-InputBlockedByCover', 'Undo-ClickApproach', 'Get-CursorClickWarnAction', 'Click-ScreenPoint',
  'Click-GamePoint', 'Click-NoticeBoardClose', 'Press-KeyOnce', 'Press-KeyVerified', 'Invoke-LifeListScroll')
foreach ($text in Import-WorkerFunctions ($coverWorldFunctions + $inputFunctions)) { . ([scriptblock]::Create($text)) }
Check-Equal '준비: 시계 하나와 멈춤 셋을 가짜로 바꿈' ('{0} · {1}' -f $script:swappedClocks, $script:swappedExits) '1 · 3'
. $wrapFocus
$script:placeCalls = 0
function Get-ScaledScreenPoint { param($Game, $ReferenceX, $ReferenceY) $script:placeCalls++; return [System.Drawing.Point]::new(640, 400) }
function Get-NoticeCloseReferencePoint { param($Game) $script:placeCalls++; return @(600, 300) }
Add-Type -AssemblyName System.Drawing
$ptLifeListCenter = @(1000, 520); $lifeListRowGap = 90

function Invoke-Input {
  # 누르기나 키를 한 번 부르고 한 줄로: 내보낸 값 · 누름 · 커서 옮김 · 키 · 자리 계산 · 올린 때
  param([scriptblock]$Do)
  $script:placeCalls = 0
  $sentBefore = [HoneyNogiInput]::Sent.Count
  $output = @(. $Do)
  $sent = @([HoneyNogiInput]::Sent | Select-Object -Skip $sentBefore)
  return ('값 [{0}] · 누름 {1} · 커서 {2} · 키 {3} · 자리 {4} · {5}' -f ($output -join ','), @($sent | Where-Object { $_ -eq '누름' }).Count, @($sent | Where-Object { $_ -like '커서*' }).Count,
    @($sent | Where-Object { $_ -like '키누름*' }).Count, $script:placeCalls, (Get-RaiseText))
}
function Get-ClickMeta { return ('{0}/{1}/{2}' -f $script:lastClickPerformed, $script:lastClickSkipReason, $script:lastClickSkipDetail) }
function Get-KeyMeta { return ('{0}/{1}/{2}' -f $script:lastKeyPerformed, $script:lastKeySkipReason, $script:lastKeySkipDetail) }
$clickCalls = [ordered]@{
  'Click-ScreenPoint'      = @{ Do = { Click-ScreenPoint -X 640 -Y 400 }; Places = 0 }
  'Click-GamePoint'        = @{ Do = { Click-GamePoint -Game $fakeGame -ReferenceX 10 -ReferenceY 20 }; Places = 1 }
  'Click-NoticeBoardClose' = @{ Do = { Click-NoticeBoardClose -Game $fakeGame }; Places = 2 }
}
$keyCalls = [ordered]@{
  'Press-KeyOnce'     = @{ Do = { Press-KeyOnce -VirtualKey 0x52 }; Sent = ''; Held = '' }
  'Press-KeyVerified' = @{ Do = { Press-KeyVerified -Game $fakeGame -VirtualKey 0x52 -Label 'R' }; Sent = 'True'; Held = 'False' }
}
$coverSkipLine = '[안내] 다른 창(chrome)이 게임을 가려 이번 클릭은 건너뜁니다 (걷히면 다음 감지에서 다시 시도)'
$minimizedSkipLine = '[안내] 게임 창이 최소화되어 있어 이번 클릭은 건너뜁니다 (걷히면 다음 감지에서 다시 시도)'
$holdLine = '[안내] 기다리기 전에 읽은 화면이라 이번 클릭은 건너뜁니다 (화면을 새로 읽고 다시 시도)'
$touchSkipLine = '[안내] 사용자 입력 감지(키/버튼 입력) - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도)'

# ── 누르기 ──
foreach ($name in $clickCalls.Keys) {
  $call = $clickCalls[$name]
  Reset-World -Covers 'plain100:chrome'
  Check-Equal "I1 ${name}: 가려짐 → 안 누르고 커서도 자리 계산도 없음" ((Invoke-Input $call.Do) + ' · ' + (Get-ClickMeta) + ' · ' + (Get-LogText)) `
    "값 [] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [] · False/user-active/covered · $coverSkipLine"
  Reset-World -Covers 'top70:chrome' -Front
  Check-Equal "I1 ${name}: '늘 위' 큰 창에 가려진 채 게임이 앞 창이어도 안 누름" ((Invoke-Input $call.Do) + ' · ' + (Get-ClickMeta)) '값 [] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [] · False/user-active/covered'
  Reset-World -State 1
  Check-Equal "I1 ${name}: 최소화 → 안 누름 (전에는 25초 기다리다 오류)" ((Invoke-Input $call.Do) + ' · ' + (Get-ClickMeta) + ' · ' + (Get-LogText)) `
    "값 [] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [] · False/user-active/minimized · $minimizedSkipLine"
  Reset-World -Covers 'top14:chrome' -Front
  Check-Equal "I2 ${name}: 작은 남는 창이면 누름 (올리지 않음)" ((Invoke-Input $call.Do) + ' · ' + (Get-ClickMeta) + ' · ' + (Get-LogText)) `
    "값 [] · 누름 1 · 커서 1 · 키 0 · 자리 $($call.Places) · 올림 [] · True// · (로그 없음)"
  Reset-World -Front
  $script:clickHoldAfterWait = $true
  $firstLine = (Invoke-Input $call.Do) + ' · ' + (Get-ClickMeta) + ' · 물림 ' + $script:clickHoldAfterWait + ' · ' + (Get-LogText)
  Check-Equal "I3 ${name}: 기다린 뒤 첫 누르기는 한 번 물러나고 다음에는 누름" ($firstLine + ' → ' + (Invoke-Input $call.Do) + ' · ' + (Get-ClickMeta)) `
    ("값 [] · 누름 0 · 커서 0 · 키 0 · 자리 $($call.Places) · 올림 [] · False/user-active/stale-read · 물림 False · $holdLine → " +
    "값 [] · 누름 1 · 커서 1 · 키 0 · 자리 $($call.Places) · 올림 [] · True//")
}
Reset-World -Covers 'plain100:chrome'
$script:clickHoldAfterWait = $true
$firstLine = (Invoke-Input $clickCalls['Click-ScreenPoint'].Do) + ' · ' + (Get-ClickMeta) + ' · 물림 ' + $script:clickHoldAfterWait
Close-Covers
Check-Equal 'I4 물림이 선 채 가려짐: 물러나고 물림도 지워짐 → 걷히면 바로 누름' ($firstLine + ' → ' + (Invoke-Input $clickCalls['Click-ScreenPoint'].Do) + ' · ' + (Get-ClickMeta)) `
  '값 [] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [] · False/user-active/covered · 물림 False → 값 [] · 누름 1 · 커서 1 · 키 0 · 자리 0 · 올림 [] · True//'
Reset-World -Front -IdleSeconds 0.1
Check-Equal 'I5 조작 중: 지금과 같음' ((Invoke-Input $clickCalls['Click-ScreenPoint'].Do) + ' · ' + (Get-ClickMeta) + ' · ' + (Get-LogText)) `
  "값 [] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [] · False/user-active/touching · $touchSkipLine"
Reset-World -Front
[HoneyNogiInput]::CursorSlip = 50
Check-Equal 'I5 커서 미확인: 지금과 같음 (자세한 값은 빈 값)' ((Invoke-Input $clickCalls['Click-ScreenPoint'].Do) + ' · ' + (Get-ClickMeta)) '값 [] · 누름 0 · 커서 2 · 키 0 · 자리 0 · 올림 [] · False/cursor-not-ready/'
Reset-World -Covers 'plain100:chrome'
[void](Invoke-Input $clickCalls['Click-ScreenPoint'].Do); [void](Invoke-Input $clickCalls['Click-ScreenPoint'].Do)
$linesSoon = $script:worldLogs.Count
Start-Sleep -Seconds 6
[void](Invoke-Input $clickCalls['Click-ScreenPoint'].Do)
Check-Equal '3.4 건너뜀 줄은 5초에 한 번' ('{0} → {1}' -f $linesSoon, $script:worldLogs.Count) '1 → 2'
Reset-World -Covers 'plain100:chrome'
$script:gameProcess = $null
Check-Equal 'I1 게임을 아직 못 찾은 때(변수가 빈 값)는 가려짐을 묻지 않음' ((Invoke-Input $clickCalls['Click-ScreenPoint'].Do) + ' · ' + (Get-ClickMeta)) '값 [] · 누름 1 · 커서 1 · 키 0 · 자리 0 · 올림 [] · True//'

# ── 누르기 바로 앞의 둘째 확인 ──
Reset-World -Front
[HoneyNogiInput]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Register-SelfInput
Add-WorldEvent 0.3 -Touch
Start-Sleep -Milliseconds 400
Add-WorldEvent 0.6 { Open-UserWindow }   # 손댐을 다시 보는 0.7초 사이에 다른 창이 덮음
Check-Equal 'I18 들어올 때는 안 가려짐 → 손댐을 보는 사이 가려짐: 안 누름' ((Invoke-Input $clickCalls['Click-ScreenPoint'].Do) + ' · ' + (Get-ClickMeta) + ' · ' + (Get-LogText)) `
  "값 [] · 누름 0 · 커서 2 · 키 0 · 자리 0 · 올림 [] · False/user-active/covered · $coverSkipLine"
Reset-World -Front
Add-WorldEvent 0.04 -Touch { Open-UserWindow }   # 글쇠 한 번으로 뜬 창 - 커서를 옮기는 사이라 우리 입력에 가려 손댐으로 안 보임
$refused = (Invoke-Input $clickCalls['Click-ScreenPoint'].Do) + ' · ' + (Get-ClickMeta)
Check-Equal 'I20 물러난 바로 뒤 커서가 옮기기 전 자리에 있음 (글자를 덮은 채 두면 걷힌 뒤에도 못 읽음)' ($refused + ' · 커서 자리 ' + [HoneyNogiInput]::CursorX + ',' + [HoneyNogiInput]::CursorY) `
  '값 [] · 누름 0 · 커서 2 · 키 0 · 자리 0 · 올림 [] · False/user-active/covered · 커서 자리 5,5'
Wait-UserYieldEnd -Game $fakeGame -Context '시험'
Check-Equal 'W25 그때부터 60초 뒤에 올림 (곧바로가 아님)' (Get-RaiseText) '올림 [60.33]'
Reset-World -Front
Add-WorldEvent 0.04 -Touch { Open-UserWindow }
Add-WorldEvent 20.1 -Touch { Close-Covers; [HoneyNogiInput]::CursorX = 5; [HoneyNogiInput]::CursorY = 5 }
$turns = 0
while (-not $script:lastClickPerformed -or $turns -eq 0) {
  # 워커의 누르기 고리 그대로의 꼴: 글자를 읽음(커서가 글자를 덮고 있으면 안 읽힘) → 누름 → 물러났으면 기다렸다가 다시 읽음
  if (++$turns -gt 6) { break }
  $wordHidden = [Math]::Abs([HoneyNogiInput]::CursorX - 640) -le 30 -and [Math]::Abs([HoneyNogiInput]::CursorY - 400) -le 20
  if ($wordHidden) { Start-Sleep -Milliseconds 700; continue }
  Click-ScreenPoint -X 640 -Y 400
  if ($script:lastClickSkipReason -eq 'user-active') { Wait-UserYieldEnd -Game $fakeGame -Context '시험' }
}
Check-Equal 'I20 창이 걷히면 같은 글자를 다시 읽고 한 번 누름 · 그사이 올린 것 0' ('회전 {0} · 누름 {1} · {2}' -f $turns, @([HoneyNogiInput]::Sent | Where-Object { $_ -eq '누름' }).Count, (Get-RaiseText)) '회전 2 · 누름 1 · 올림 []'
Reset-World -Front
Add-WorldEvent 0.2 -Touch { Open-UserWindow; [HoneyNogiInput]::CursorX = 900; [HoneyNogiInput]::CursorY = 300 }   # 자리를 확인한 뒤 250ms 를 쉬는 사이
$refused = (Invoke-Input $clickCalls['Click-ScreenPoint'].Do) + ' · ' + (Get-ClickMeta)
Check-Equal 'I20 그사이 사용자가 커서를 옮겼으면 건드리지 않음' ($refused + ' · 커서 자리 ' + [HoneyNogiInput]::CursorX + ',' + [HoneyNogiInput]::CursorY) `
  '값 [] · 누름 0 · 커서 1 · 키 0 · 자리 0 · 올림 [] · False/user-active/covered · 커서 자리 900,300'
Reset-World -Front
[HoneyNogiInput]::CursorIsInput = $true   # 커서를 옮기면 Windows 입력 시각도 바뀌는 PC (원격 접속)
Add-WorldEvent 0.2 { Open-UserWindow }   # 저절로 뜬 창 - 손은 안 댐
[void](Invoke-Input $clickCalls['Click-ScreenPoint'].Do)
$refused = Get-ClickMeta
Close-Covers
$againFrom = Get-WorldSeconds
Check-Equal 'I20 되돌린 커서를 사용자의 손으로 의심하지 않음: 걷히면 바로 누름 (손댐인지 보느라 0.7초를 쉬지 않음)' `
  ($refused + ' → ' + (Invoke-Input $clickCalls['Click-ScreenPoint'].Do) + ' · ' + (Get-ClickMeta) + ' · ' + [Math]::Round((Get-WorldSeconds) - $againFrom, 2) + '초') `
  'False/user-active/covered → 값 [] · 누름 1 · 커서 1 · 키 0 · 자리 0 · 올림 [] · True// · 0.43초'
Reset-World -Front
$undoOutput = @(Undo-ClickApproach -CursorBefore $null -X 5 -Y 5)
Check-Equal 'I20 옮기기 전 자리를 못 읽었으면 커서는 두고 1분만 다시 셈 (값은 안 내보냄)' ('값 {0}개 · 보낸 것 {1} · 1분 시계 {2}' -f $undoOutput.Count, [HoneyNogiInput]::Sent.Count, ($script:lastSeenInputTick -eq [uint32][HoneyNogiInput]::Now)) '값 0개 · 보낸 것 0 · 1분 시계 True'

# ── 키 ──
foreach ($name in $keyCalls.Keys) {
  $call = $keyCalls[$name]
  foreach ($case in @(@{ Label = '가려짐'; World = @{ Covers = 'plain100:chrome' }; Detail = 'covered' }, @{ Label = "앞 창이지만 '늘 위' 큰 창에 가려짐"; World = @{ Covers = 'top70:chrome'; Front = $true }; Detail = 'covered' },
      @{ Label = '최소화'; World = @{ State = 1 }; Detail = 'minimized' })) {
    $worldArguments = $case.World
    Reset-World @worldArguments
    Check-Equal "I6 ${name}: $($case.Label) → 안 보내고 올려 보지도 않음" ((Invoke-Input $call.Do) + ' · ' + (Get-KeyMeta)) "값 [$($call.Held)] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [] · False/user-active/$($case.Detail)"
  }
  Reset-World -IdleSeconds 0.1
  Check-Equal "I7 ${name}: 앞 창이 아니고 손을 대고 있음 → 안 보내고 안 올림" ((Invoke-Input $call.Do) + ' · ' + (Get-KeyMeta)) "값 [$($call.Held)] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [] · False/user-active/touching"
  Reset-World -IdleSeconds 3
  Check-Equal "I8 ${name}: 앞 창이 아니고 손을 뗌 → 올린 뒤 보냄" ((Invoke-Input $call.Do) + ' · ' + (Get-KeyMeta)) "값 [$($call.Sent)] · 누름 0 · 커서 0 · 키 1 · 자리 0 · 올림 [0] · True//"
  Reset-World -IdleSeconds 3 -RaiseWorks $false
  Check-Equal "I9 ${name}: 올려도 앞 창이 안 됨 → 안 보냄 · 까닭은 'not-foreground'" ((Invoke-Input $call.Do) + ' · ' + (Get-KeyMeta)) `
    "값 [$($call.Held)] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [$(if ($name -eq 'Press-KeyOnce') { '0' } else { '0, 1.92, 3.84' })] · False/not-foreground/"
  Reset-World -Front -IdleSeconds 0.1
  Check-Equal "I10 ${name}: 앞 창이고 손을 대고 있음 → 보냄 (지금과 같음)" ((Invoke-Input $call.Do) + ' · ' + (Get-KeyMeta)) "값 [$($call.Sent)] · 누름 0 · 커서 0 · 키 1 · 자리 0 · 올림 [] · True//"
  # 들어올 때는 안 가려지고 손도 뗐는데, 안에서 부른 올리기가 물러나고 바로 손을 떼거나 걷힘 - 뒤에 다시 재서 'not-foreground' 로 적으면 부른 쪽이 횟수를 씀
  Reset-World -IdleSeconds 3
  $script:world.BeforeFocus = @({ Send-UserTouch }); $script:world.AfterFocus = @({ [HoneyNogiInput]::Now += 3000 })
  Check-Equal "I21 ${name}: 올리기가 물러남(그사이 손을 댐) → 바로 손을 뗌" ((Invoke-Input $call.Do) + ' · ' + (Get-KeyMeta)) "값 [$($call.Held)] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [] · False/user-active/touching"
  Reset-World -IdleSeconds 3
  $script:world.BeforeFocus = @({ Open-UserWindow }); $script:world.AfterFocus = @({ Close-Covers })
  Check-Equal "I21 ${name}: 올리기가 물러남(그사이 가려짐) → 바로 걷힘" ((Invoke-Input $call.Do) + ' · ' + (Get-KeyMeta)) "값 [$($call.Held)] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [] · False/user-active/covered"
  Reset-World -IdleSeconds 3
  $script:world.BeforeFocus = @({ Open-UserWindow 'top70:chrome' }); $script:world.AfterFocus = @({ $script:world.Front = $true })
  Check-Equal "I21 ${name}: 올리기가 물러난 바로 뒤 게임이 앞 창이 됐지만 큰 창에 가려진 채 → 안 보냄" ((Invoke-Input $call.Do) + ' · ' + (Get-KeyMeta)) "값 [$($call.Held)] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [] · False/user-active/covered"
  # 올리는 0.51초 사이에 덮임 - 올리기는 됐거나 안 됐거나 끝났으므로, 키를 보내기 바로 앞에서 한 번 더 봅니다 (2026-12-27 구현 리뷰)
  Reset-World -IdleSeconds 3
  $script:world.AfterFocus = @({ Open-UserWindow 'top70:chrome'; $script:world.Front = $true })
  Check-Equal "I21 ${name}: 올려서 앞 창이 됐는데 그사이 '늘 위' 큰 창이 덮음 → 안 보냄" ((Invoke-Input $call.Do) + ' · ' + (Get-KeyMeta)) "값 [$($call.Held)] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [0] · False/user-active/covered"
  Reset-World -IdleSeconds 3 -RaiseWorks $false
  $script:world.AfterFocus = @({ Open-UserWindow })
  Check-Equal "I21 ${name}: 올려도 앞 창이 안 됐는데 그사이 다른 창이 덮음 → 까닭은 가려짐 (횟수를 안 씀)" ((Invoke-Input $call.Do) + ' · ' + (Get-KeyMeta)) "값 [$($call.Held)] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [0] · False/user-active/covered"
}
foreach ($name in $keyCalls.Keys) {
  Reset-World -Front
  $script:clickHoldAfterWait = $true
  Check-Equal "I3 ${name}: 키에는 물림을 걸지 않음 (물림은 다음 누르기 것으로 남음)" ((Invoke-Input $keyCalls[$name].Do) + ' · ' + (Get-KeyMeta) + ' · 물림 ' + $script:clickHoldAfterWait) `
    "값 [$($keyCalls[$name].Sent)] · 누름 0 · 커서 0 · 키 1 · 자리 0 · 올림 [] · True// · 물림 True"
}
# 세 번째 올리기까지 안 된 바로 뒤에 가려짐 (손은 안 댐) - 까닭은 가려짐
Reset-World -IdleSeconds 3 -RaiseWorks $false
Add-WorldEvent 5.5 { Open-UserWindow }
Check-Equal 'I9 Press-KeyVerified: 세 번 올려 본 끝에 가려짐 → 횟수를 안 쓰는 까닭으로 적음' ((Invoke-Input $keyCalls['Press-KeyVerified'].Do) + ' · ' + (Get-KeyMeta)) `
  '값 [False] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [0, 1.92, 3.84] · False/user-active/covered'
Reset-World -Front
$script:keyVerifyWarnActive = $true
$script:world.RaiseWorks = $true
$heldThenSent = @()
Set-WorldCovers 'top70:chrome'; $heldThenSent += (Press-KeyVerified -Game $fakeGame -VirtualKey 0x52); $heldThenSent += $script:worldLogs.Count
Close-Covers; $heldThenSent += (Press-KeyVerified -Game $fakeGame -VirtualKey 0x52); $heldThenSent += (Get-LogText)
Check-Equal "Press-KeyVerified: '재개했습니다' 줄은 정말 보냈을 때만" ($heldThenSent -join ' / ') 'False / 0 / True / [안내] 게임 전면 확인이 정상으로 돌아와 키 입력을 재개했습니다'
# 앞 창으로 확인한 뒤 보내기 바로 앞에서 가려진 때: 보냈다고 하지 않음
Reset-World -Front
${function:Test-RealForeground} = ${function:Test-GameForeground}
function Test-GameForeground { param($Game) $answer = Test-RealForeground -Game $Game; if ($script:coverAfterCheck) { $script:coverAfterCheck = $false; Open-UserWindow 'top70:chrome'; $script:world.Front = $true }; return $answer }
$script:coverAfterCheck = $true
Check-Equal 'Press-KeyVerified: 앞 창으로 확인한 바로 뒤 가려져 키가 물러나면 거짓' ((Invoke-Input $keyCalls['Press-KeyVerified'].Do) + ' · ' + (Get-KeyMeta)) '값 [False] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [] · False/user-active/covered'
${function:Test-GameForeground} = ${function:Test-RealForeground}

# ── 올리기 ──
foreach ($case in @(
    @{ Id = 'I11 나란히 · 손을 뗀 지 2초 → 안 올림'; World = @{ IdleSeconds = 2 }; Want = '올림 [] · user-active' }, @{ Id = 'I11 나란히 · 3초 → 올림'; World = @{ IdleSeconds = 3 }; Want = '올림 [0] · ok' },
    @{ Id = 'I12 가려짐 · 30초 → 안 올림'; World = @{ IdleSeconds = 30; Covers = 'plain100:chrome' }; Want = '올림 [] · covered' }, @{ Id = 'I12 가려짐 · 61초 → 올림'; World = @{ IdleSeconds = 61; Covers = 'plain100:chrome' }; Want = '올림 [0] · ok' },
    @{ Id = 'I12 최소화 · 30초 → 안 올림'; World = @{ IdleSeconds = 30; State = 1 }; Want = '올림 [] · covered' },
    @{ Id = 'I12 가려짐 · 3초로 둠 · 4초 → 올림'; World = @{ IdleSeconds = 4; Refocus = 3; Covers = 'plain100:chrome' }; Want = '올림 [0] · ok' },
    @{ Id = 'I13 -Force: 손을 대고 있어도 올림'; World = @{ IdleSeconds = 0.1; Covers = 'plain100:chrome' }; Force = $true; Want = '올림 [0] · ok' },
    @{ Id = 'I13 -Force: 올리기가 안 되면 failed'; World = @{ IdleSeconds = 0.1; RaiseWorks = $false }; Force = $true; Want = '올림 [0] · failed' })) {
  $worldArguments = $case.World
  Reset-World @worldArguments
  $output = @(Focus-Game -Game $fakeGame -Force:([bool]$case.Force))
  Check-Equal "$($case.Id) (값은 안 내보냄)" ('{0}개 · {1} · {2}' -f $output.Count, (Get-RaiseText), $script:lastFocusOutcome) "0개 · $($case.Want)"
}
foreach ($case in @(
    @{ Id = '안 가려짐'; World = @{}; Want = 'False · 올림 []' }, @{ Id = '작은 남는 창 · 앞 창'; World = @{ Covers = 'top14:chrome'; Front = $true }; Want = 'False · 올림 []' },
    @{ Id = '작은 남는 창 · 앞 창이 아님'; World = @{ Covers = 'top14:chrome' }; Want = 'True · 올림 [0]' },
    @{ Id = '작은 남는 창 · 앞 창이 아님 · 30초 (다른 창을 쓰다 잠깐 멈춘 때)'; World = @{ IdleSeconds = 30; Covers = 'top14:chrome' }; Want = 'False · 올림 []' },
    @{ Id = '가려짐 · 61초 · 올리기 바로 앞에서 손을 댐 → 올려 본 것이 아님'; World = @{ Covers = 'plain100:chrome' }; Before = { Send-UserTouch }; Want = 'False · 올림 []' },
    @{ Id = '가려짐 · 30초'; World = @{ IdleSeconds = 30; Covers = 'plain100:chrome' }; Want = 'False · 올림 []' },
    @{ Id = '가려짐 · 61초'; World = @{ Covers = 'plain100:chrome' }; Want = 'True · 올림 [0]' }, @{ Id = '가려짐 · 61초 · 올리기 실패'; World = @{ Covers = 'plain100:chrome'; RaiseWorks = $false }; Want = 'True · 올림 [0]' })) {
  $worldArguments = $case.World
  Reset-World @worldArguments
  if ($case.Before) { $script:world.BeforeFocus = @($case.Before) }
  $output = @(Invoke-AutoRefocus -Game $fakeGame)
  Check-Equal "I14 Invoke-AutoRefocus: $($case.Id)" ('{0} · {1}' -f ($output -join ','), (Get-RaiseText)) $case.Want
}

# ── 채집 목록 끌기 (나35) ──
$scrollDo = { Invoke-LifeListScroll -Game $fakeGame -Steps -1 }
Reset-World -Covers 'plain100:chrome' -IdleSeconds 0.1
Check-Equal 'I15 끌기: 가려짐 → 걷힐 때까지 기다리고 이번에는 안 끎' ((Invoke-Input $scrollDo) + ' · 양보 ' + $script:lifeScrollYielded) '값 [False] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [60] · 양보 True'
Reset-World -IdleSeconds 3
$script:world.BeforeFocus = @({ Open-UserWindow 'top70:chrome' }); $script:world.AfterFocus = @({ $script:world.Front = $true })
Check-Equal 'I15 끌기: 부른 올리기가 물러난 바로 뒤 게임이 앞 창이 됨 → 안 끎 · 끌기 시도로 안 셈' ((Invoke-Input $scrollDo) + ' · 양보 ' + $script:lifeScrollYielded) '값 [False] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [] · 양보 True'
Reset-World -IdleSeconds 3 -RaiseWorks $false
$script:world.AfterFocus = @({ Add-Hands -From (Get-WorldSeconds) -To ((Get-WorldSeconds) + 5) })   # 이어서 만짐 - 우리 입력 바로 뒤의 짧은 입력 하나는 지금 규칙이 자기 입력 여파로 봅니다
Check-Equal 'I15 끌기: 올려도 앞 창이 안 되고 그사이 손을 댐 → 끌기 시도로 안 셈' ((Invoke-Input $scrollDo) + ' · 양보 ' + $script:lifeScrollYielded) '값 [False] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [0] · 양보 True'
Reset-World -IdleSeconds 3 -RaiseWorks $false
$script:world.AfterFocus = @({ Open-UserWindow })   # 저절로 뜬 창 - 손은 안 댐
Check-Equal 'I15 끌기: 올려도 앞 창이 안 되고 그사이 가려짐 → 끌기 시도로 안 셈' ((Invoke-Input $scrollDo) + ' · 양보 ' + $script:lifeScrollYielded) '값 [False] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [0] · 양보 True'
Reset-World -IdleSeconds 3 -RaiseWorks $false
Check-Equal 'I15 끌기: 올려도 앞 창이 안 됨 (손 안 댐) → 지금처럼 전면화 실패로 건너뜀' ((Invoke-Input $scrollDo) + ' · 양보 ' + $script:lifeScrollYielded + ' · ' + $script:worldLogs[-1]) `
  '값 [False] · 누름 0 · 커서 0 · 키 0 · 자리 0 · 올림 [0] · 양보 False · [생활] 목록 스크롤: 게임 창을 앞으로 못 올림 - 건너뜀'
Reset-World -Front
Check-Equal 'I15 끌기: 안 가려지고 앞 창 → 지금처럼 끎' ((Invoke-Input $scrollDo) -replace ' · 자리.*$', '') '값 [False] · 누름 1 · 커서 17 · 키 0'
Reset-World -Front
$script:clickHoldAfterWait = $true
Check-Equal 'I15 끌기: 물림이 서 있어도 끎 (물림은 다음 누르기 것으로 남음)' (((Invoke-Input $scrollDo) -replace ' · 자리.*$', '') + ' · 물림 ' + $script:clickHoldAfterWait) '값 [False] · 누름 1 · 커서 17 · 키 0 · 물림 True'

if ($fails -eq 0) { '전부 통과' } else { "FAIL: $fails 건" }
exit $fails
