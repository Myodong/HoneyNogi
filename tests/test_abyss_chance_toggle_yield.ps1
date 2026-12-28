# 어비스 '우연한 만남' 스위치 켜기의 사용자 조작 양보 계약 + "같이 할 동료가 필요합니다" 팝업 복구 (v2.1.10 - 2026-09-16)
#
# 실기 관측(2026-09-16 01:15, 보관 던전이미지\어비스\20260916_어비스_토글클릭취소_경고후진행_재현\): 스위치 켜기 클릭이
# 조작으로 취소됐는데 전송 여부를 읽지 않고 '켜진 것을 확인하지 못했습니다 - 현재 상태로 진행' → 스위치 꺼진 채 입장하기 →
# 게임의 "같이 할 동료가 필요합니다" 팝업을 모른 채 매칭 대기 300초 초과 오류. 여기서 고정하는 계약 (2026-09-10 합의 ①~④ + 설계 리뷰):
#   ① 조작 취소 → 기다림 → 커서 대피 → 목표 던전 제목 확인 → 토글 재판독 → 사용자가 켰으면 재클릭 0 / 여전히 꺼짐이면 재클릭
#   ② 커서 미확인(전송 0회) → 다시 읽어 on 진행 / unknown 경고 진행 / 여전히 off 만 조건부 정지(exit 4).
#      다시 읽기 앞의 커서 대피가 안에서 조작을 기다렸으면(간접 양보) 목표 던전부터 다시 확인 (2026-12-18 구현 리뷰 P1)
#   ③ unknown → 정지로 확대 금지 (경고 진행)   ④ 전송된 클릭의 미확인 → 기존 경고 진행
#   캡처 실패 중에는 정지를 확정하지 않고 재판독 (규칙 15)
#   팝업: 판정은 하단 문구 '만남'+'입장' 두 조각, 복구는 글자 앵커 '만남'→'우연한' 클릭(Space 금지), 입장하기 클릭 확인은 팝업을 종료 조건으로
# 2026-12-13 라벨 자기앵커 전환: 토글은 읽기 함수 Read-AbyssChanceToggle(목표 확인 · 라벨 앵커 · 상태 · 동결 · 양보)로만 읽습니다.
#   제목 확인 · 동결 · 미확인 정지는 그 함수 안으로 옮겨, 여기서는 **소스의 진짜 읽기 함수**를 함께 잘라 실행하고 그 아래 판독
#   (Find-AbyssChanceTogglePoint · Get-AbyssChanceToggleState · Test-AbyssDetailTargetConfirmed)만 모의합니다. 라벨 미검출은 경고 진행
#   (사용자 결정 1-나 - 우연한 만남만) · 옛 좌표 재사용 금지 · 클릭은 앵커 점. 읽기 함수 자체의 진리표는 test_abyss_chance_toggle_anchor B.
# 2026-12-18 함께하기 2버튼 판독: 입장하기 클릭 확인(종료 · 재클릭 조건)은 하단 버튼 판정 함수 Get-AbyssPartyButtonKind(-First party)를
#   **소스 그대로** 부르고 그 아래 판독(파티 영역 · 기존 영역 · 오른쪽 버튼 글자 영역)만 대역입니다. 종료 조건은 팝업 판독 앞에서 캡처 실패
#   일련번호를 떠 두어 팝업 판독이 실패를 등록한 회전은 거짓입니다. 진짜 Invoke-ClickUntil 과의 결합(캡처 실패 회전)은 test_abyss_party_button_kind C.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$root = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $root 'mabinogi_run_once.ps1'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -eq "$Expected") { "OK   $Name" }
  else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }
}
# 순수 함수·복구 함수·하단 버튼 판정 함수는 소스에서 그대로 (판정 함수는 2026-12-18 - 그 아래 판독만 대역)
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Test-AbyssPartyNeededPopupText', 'Invoke-AbyssPartyNeededPopupEnter', 'Get-AbyssPartyButtonKind', 'Get-InputSkipText')) {
  Invoke-Expression $definition
}
# 읽기 함수도 소스에서 그대로 - exit 4 는 테스트 프로세스를 죽이므로 'EXIT4' 예외로 바꿔 Run-Clause 가 종료 코드로 받습니다
$readDefinition = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Read-AbyssChanceToggle'))
Check-Equal '추출: 읽기 함수 안 exit 4 는 정확히 1곳 (목표 미확인 정지)' ([regex]::Matches($readDefinition, '(?m)^\s*exit 4\s*$').Count) 1
Invoke-Expression ($readDefinition -replace '(?m)^(\s*)exit 4\s*$', "`$1throw 'EXIT4'")

# ── 운영 코드 추출: 함께하기 분기 if 문의 `elseif ($abyssMatching -eq '우연한 만남')` 절 본문 (사본 재구현 금지) ──
$ast = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
$chanceClause = $null
$chanceIfAst = $null   # 같은 if 문 - else 절(파티 찾기)의 클릭 확인 원문을 그 절 안에서 찾을 때 씀
foreach ($ifAst in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.IfStatementAst] }, $true)) {
  foreach ($clause in $ifAst.Clauses) {
    if ($clause.Item1.Extent.Text -eq "`$abyssMatching -eq '우연한 만남'") { $chanceClause = $clause.Item2; $chanceIfAst = $ifAst; break }
  }
  if ($chanceClause) { break }
}
if (-not $chanceClause) { "FAIL '우연한 만남' 절을 찾지 못했습니다"; exit 1 }
# StatementBlockAst 의 Extent 는 중괄호를 포함 - 그대로 스크립트블록을 만들면 '중첩 블록 리터럴'이 되어 실행되지 않으므로 벗겨냅니다
$clauseText = $chanceClause.Extent.Text.Trim()
$clauseText = $clauseText.Substring(1, $clauseText.Length - 2)
Check-Equal '추출: 절 안 exit 4 는 정확히 1곳 (커서 미확인 전송 실패 - 목표 미확인 정지는 2026-12 읽기 함수로 옮김)' ([regex]::Matches($clauseText, '(?m)^\s*exit 4\s*$').Count) 1
# exit 4 는 테스트 프로세스를 죽이므로 '기록 뒤 즉시 중단'으로 치환 (return = 점소싱된 블록 종료)
$clauseText = $clauseText -replace '(?m)^(\s*)exit 4\s*$', '$1$script:exitCode = 4; return'
$chanceBlock = [scriptblock]::Create($clauseText)

# 매칭 대기(Wait-ForScreen '파티 매칭 완료 후 던전 입장')의 -Condition 블록 - 어비스 쪽(Test-InDungeonQuest 사용)만
$matchCondition = $null
foreach ($cmd in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Wait-ForScreen' }, $true)) {
  $text = $cmd.Extent.Text
  if ($text.Contains("'파티 매칭 완료 후 던전 입장'") -and $text.Contains('Test-InDungeonQuest')) {
    $sb = $cmd.CommandElements | Where-Object { $_ -is [System.Management.Automation.Language.ScriptBlockExpressionAst] } | Select-Object -First 1
    $matchCondition = [scriptblock]::Create($sb.ScriptBlock.EndBlock.Extent.Text)
  }
}
if (-not $matchCondition) { "FAIL 어비스 매칭 대기 -Condition 블록을 찾지 못했습니다"; exit 1 }

# ── 모의 ─────────────────────────────────────────────────────────────────────
# 게임 객체: 비어 있지 않은 것을 넘겨 대역마다 같은 객체를 받는지 봅니다 (구현 리뷰 P3 - $null 이면 인자가 빠져도 통과).
# 대역의 매개변수 $Game 은 $game 과 같은 이름(대소문자 구분 없음)이라 비교 기준은 다른 이름으로 둡니다
$caseGame = [System.Diagnostics.Process]::GetCurrentProcess()
$game = $caseGame
$script:wrongGameCallers = @(); $script:gameArgSeen = @{}
function Note-Game { param([string]$Caller, $Value)
  $script:gameArgSeen[$Caller] = 1 + [int]$script:gameArgSeen[$Caller]
  if (-not [object]::ReferenceEquals($Value, $script:caseGame)) { $script:wrongGameCallers += $Caller }
}
$ptPartyEnter = @(1077, 655); $rgClearExit = @(430, 570, 420, 125)
# 하단 버튼 판정 함수가 읽는 오른쪽 버튼 글자 영역은 소스 최상위 대입에서 그대로 (2026-12-18). 엔진은 자리 값 - 대역이 같은 객체를 받는지만 봄
$rightBtnAssigns = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$rgPartyRightBtnText' }, $true))
Check-Equal '추출: 오른쪽 버튼 글자 영역($rgPartyRightBtnText) 대입 1곳' $rightBtnAssigns.Count 1
$rgPartyRightBtnText = @(Invoke-Expression $rightBtnAssigns[0].Right.Extent.Text)
$ocrKoreanEngine = New-Object System.Text.StringBuilder 'ko-engine-placeholder'
function Focus-Game { param($Game) Note-Game 'focus' $Game; $script:focusCalls++ }
function Start-Sleep { param([int]$Milliseconds, [int]$Seconds) }
# 커서 대피: 실제 함수는 커서가 게임 위인데 조작 중이면 그 안에서 기다리고 그 시간을 양보 누적에 더합니다 (간접 양보) - parkYield 차례가 0 보다 크면 그만큼
function Move-CursorOutsideGame { param($Game)
  Note-Game 'park' $Game
  $script:parkCalls++
  $parkYieldMs = [double](Next-Seq 'parkYield' 0)
  $script:userYieldTotalMs = [double]$script:userYieldTotalMs + $parkYieldMs; $script:userTouchTotalMs = [double]$script:userTouchTotalMs + $parkYieldMs
}
function Test-SafeStopDuringCaptureFail { $script:safeStopCalls++ }
function Test-CaptureRecovered { param($Game) Note-Game 'probe' $Game; $script:probeCalls++; $script:screenCaptureFailing = $false; return $true }   # 복구 탐침 - 실제 계약대로 캡처 성공이 플래그를 풂
function Write-RunLog { param([string]$Message) $script:logs += $Message }
function Next-Seq { param([string]$Name, $Default)
  $seq = Get-Variable -Name ($Name + 'Seq') -Scope Script -ValueOnly
  $idx = Get-Variable -Name ($Name + 'Idx') -Scope Script -ValueOnly
  if ($idx -lt $seq.Count) { Set-Variable -Name ($Name + 'Idx') -Scope Script -Value ($idx + 1); return $seq[$idx] }
  return $Default
}
# 라벨 앵커 탐색: 'P1' = 개발 PC 1272 자리, 'P2' = 1908 창 자리(토글이 옮겨진 화면), 'none' = 미검출, 'capfail' = 탐색 중 캡처 실패 등록
function Find-AbyssChanceTogglePoint { param($Game)
  Note-Game 'find' $Game
  $script:findCalls++
  $p = Next-Seq 'point' 'P1'
  if ("$p" -eq 'none') { return $null }
  if ("$p" -eq 'capfail') { $script:screenCaptureFailing = $true; $script:captureFailSerial++; $script:captureLossSerial++; return $null }
  if ("$p" -eq 'P2') { return @{ X = 1212; Y = 378 } }
  return @{ X = 1201; Y = 342 }
}
# 앵커 자리 상태: 'on' / 'off' / 'unknown', 'capfail' = 상태 캡처 실패 등록(공용 캡처가 실패를 등록하는 계약)
function Get-AbyssChanceToggleState { param($Game, $Point)
  Note-Game 'state' $Game
  $script:toggleReads++
  $script:statePoints += "$($Point.X),$($Point.Y)"
  $s = Next-Seq 'toggle' 'off'
  if ("$s" -eq 'capfail') { $script:screenCaptureFailing = $true; $script:captureFailSerial++; $script:captureLossSerial++; return 'unknown' }
  return $s
}
function Test-UserRecentlyActive { return [bool](Next-Seq 'active' $false) }
function Wait-UserYieldEnd { param($Game, $Context) Note-Game 'yield' $Game; $script:yieldWaits++; $script:yieldContexts += $Context; $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 1000; $script:userTouchTotalMs = [double]$script:userTouchTotalMs + 1000 }   # 실제 함수처럼 누적
function Test-AbyssDetailTargetConfirmed { param($Game, [switch]$StopOnCaptureFailure)
  Note-Game 'title' $Game
  $script:titleCalls++
  if ($StopOnCaptureFailure) { $script:titleSwitchCalls++ }
  $r = Next-Seq 'title' $true
  # 주의: `$true -eq 'capfail'` 은 PS 형 변환으로 참이 되므로 문자열로 비교 (모의 결함으로 무한 대기했던 자리)
  if ("$r" -eq 'capfail') { $script:screenCaptureFailing = $true; $script:captureFailSerial++; $script:captureLossSerial++; $script:captureFailOnce++; return $false }
  if ("$r" -eq 'throwfail') {
    # 창 좌표 실패: 공용 판독이 실패를 등록(원인 gameWindowGone)한 뒤 그 문구로 던짐
    $script:screenCaptureFailing = $true; $script:captureFailSerial++; $script:captureLossSerial++; $script:captureFailCause = 'gameWindowGone'; $script:captureFailOnce++
    throw 'OCR용 게임 창 좌표를 읽지 못했습니다.'
  }
  if ("$r" -eq 'throwother') {
    # 플래그는 섰지만 문구가 다른 예외 - 동결로 받지 않고 다시 던져야 함 (설계 리뷰 3차 P2)
    $script:screenCaptureFailing = $true; $script:captureFailSerial++; $script:captureLossSerial++; $script:captureFailCause = 'gameWindowGone'
    throw '다른 오류 (모의 - 플래그가 선 채)'
  }
  return [bool]$r
}
function Click-GamePoint { param($Game, $ReferenceX, $ReferenceY)
  Note-Game 'click' $Game
  $script:clickXY += "$ReferenceX,$ReferenceY"
  if ($script:clickXY.Count -gt 20) { throw '모의 토글 클릭 20회 초과 (끝나지 않는 고리)' }   # 시험이 멈춰 서지 않고 실패로 드러나게
  $r = Next-Seq 'send' 'sent'
  $script:lastClickPerformed = ($r -eq 'sent'); $script:lastClickSkipReason = $(if ($r -eq 'sent') { '' } else { $r }); $script:lastClickSkipDetail = $(if ($r -eq 'user-active') { $script:skipDetail } else { '' })
  if ($r -eq 'sent') { $script:clicksSent++ }
}
function Click-ScreenPoint { param($X, $Y)
  $r = Next-Seq 'send' 'sent'
  $script:lastClickPerformed = ($r -eq 'sent'); $script:lastClickSkipReason = $(if ($r -eq 'sent') { '' } else { $r }); $script:lastClickSkipDetail = $(if ($r -eq 'user-active') { $script:skipDetail } else { '' })
  if ($r -eq 'sent') { $script:clicksSent++ }
}
# 파티 영역 판독(하단 버튼 판정 함수의 첫 판독 -First party) - 부른 수 · 사건 차례를 셈 (2026-12-18)
# 다른 던전이 열렸는지(시즌3 - 2026-12-23): 여기서는 고른 던전 화면이라 빈 글입니다(이름 판정은 test_abyss_dungeon_pick). otherFail = 이름을 찍다 캡처가 끊겼다가 뒤 판독이 되살린 회전 -
#   일련번호만 오르고 플래그는 풀려 있음
function Get-AbyssOtherDetailName { param($Game) Note-Game 'other' $Game; if ($script:otherFail) { $script:captureFailSerial++; $script:captureLossSerial++ }; return '' }
function Test-PartyDetailScreen { param($Game) $script:partyReads++; $script:events += 'party'; return $script:detailVisible }
function Test-AbyssPartyNeededPopup { param($Game)
  $script:events += 'popup'
  # popupFail = 하단 판독이 캡처 실패를 등록(일련번호 +1 · 플래그 참)하고 거짓 - 공용 판독 계약 (2026-12-18)
  if ($script:popupFail) { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; return $false }
  return $script:popupVisible
}
# 하단 버튼 판정 함수의 나머지 판독 대역 (2026-12-18): 기존 영역은 입장하기 클릭 확인이 -First party 라 불리면 안 됨(부른 수 셈),
#   오른쪽 버튼 글자 영역은 사례마다 둘째 판독 글자(secondText) · 영역 인자 기록
function Get-EnterButtonText { param($Game) $script:baseReads++; $script:events += 'base'; return '' }
function Get-GameRegionOcrText { param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale = 3, $Engine, [switch]$BinaryWhiteText)
  $script:secondReads++; $script:events += 'second'
  $script:secondArgs += ('{0},{1},{2},{3},{4},{5}' -f $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, [object]::ReferenceEquals($Engine, $ocrKoreanEngine))
  return $script:secondText
}
function Test-InDungeonQuest { param($Game) return $script:inDungeon }
function Invoke-PurchasePopupSweep { param($Game) return $false }
function Test-RunEndedMeanwhile { param($Game, [string]$Kind) return $false }   # 가려진 사이 판이 끝난 때는 test_run_ended_meanwhile 이 봅니다
function Find-GameTextPoint { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $SearchText, $ExactText, $Scale, $Engine, [switch]$BinaryWhiteText)
  $script:findRegion = "$ReferenceX,$ReferenceY,$RegionWidth,$RegionHeight"
  $script:findWords += $SearchText
  if ($script:anchorWords -contains $SearchText) { return [pscustomobject]@{ X = $(if ($SearchText -eq '만남') { 732 } else { 660 }); Y = 617 } } else { return $null }
}
function Invoke-ClickUntil { param($Game, $Point, $Condition, $SourceCondition, $Description, $TimeoutSeconds, $ReclickEverySeconds, $FallbackPoint, $FallbackCondition)
  # 실제 헬퍼 대신 조건 블록만 평가해 배선을 검사합니다 (입장하기 클릭 확인 단계) - 사건 'cond' · 'source' 로 판독이 어느 조건 안인지 가름 (2026-12-18)
  $script:clickUntilCalls++
  $script:events += 'cond'
  $script:clickUntilCondition = [bool](& $Condition)
  $script:events += 'source'
  $script:clickUntilSource = [bool](& $SourceCondition)
}
function Reset-Case {
  param($ToggleSeq = @(), $ActiveSeq = @(), $SendSeq = @(), $TitleSeq = @(), $PointSeq = @(), $ParkYieldSeq = @())
  $script:toggleSeq = @($ToggleSeq); $script:toggleIdx = 0
  $script:activeSeq = @($ActiveSeq); $script:activeIdx = 0
  $script:sendSeq = @($SendSeq); $script:sendIdx = 0
  $script:titleSeq = @($TitleSeq); $script:titleIdx = 0
  $script:pointSeq = @($PointSeq); $script:pointIdx = 0
  $script:parkYieldSeq = @($ParkYieldSeq); $script:parkYieldIdx = 0
  $script:userYieldTotalMs = [double]12000; $script:userTouchTotalMs = [double]7000   # 이 회차에서 앞서 쌓인 양보 - 0 에서 시작하면 '누적이 0 이 아님' 만 보는 꼴이 통과함
  $script:logs = @(); $script:yieldWaits = 0; $script:yieldContexts = @(); $script:clicksSent = 0; $script:toggleReads = 0
  $script:parkCalls = 0; $script:safeStopCalls = 0; $script:captureFailOnce = 0; $script:probeCalls = 0; $script:exitCode = $null
  $script:findCalls = 0; $script:statePoints = @(); $script:clickXY = @(); $script:titleCalls = 0; $script:titleSwitchCalls = 0; $script:focusCalls = 0
  $script:lastClickPerformed = $false; $script:lastClickSkipReason = 'user-active'; $script:skipDetail = 'touching'   # 잔존 메타 - 오발동 없어야 함 · 물러난 까닭의 자세한 값
  $script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:captureFailCause = $null
  $script:detailVisible = $true; $script:popupVisible = $false; $script:inDungeon = $false; $script:anchorWords = @('만남', '우연한'); $script:findWords = @()
  $script:abyssPartyPopupAnchorMissLogged = $false
  $script:clickUntilCalls = 0; $script:clickUntilCondition = $null; $script:clickUntilSource = $null
  $script:abyssPartyButtonSecondHitKey = ''; $script:secondText = ''; $script:secondReads = 0; $script:secondArgs = @()   # 2026-12-18 하단 버튼 판정
  $script:partyReads = 0; $script:baseReads = 0; $script:events = @(); $script:popupFail = $false; $script:otherFail = $false
}
function Count-Log { param([string]$Pattern) @($script:logs | Where-Object { $_ -match $Pattern }).Count }
function Run-Clause {
  # 점소싱 - 블록 안 대입이 이 스코프에 닿아야 함 (규칙 3). 읽기 함수의 정지(exit 4 → 'EXIT4' 예외)는 종료 코드로 받음
  try { . $chanceBlock }
  catch { if ($_.Exception.Message -eq 'EXIT4') { $script:exitCode = 4 } else { throw } }
}

# ── 1. 기준: 꺼짐 → 클릭 전송 → 켬 확인 ──
Reset-Case -ToggleSeq @('off', 'on')
Run-Clause
Check-Equal '기준: 클릭 1회 전송 → 토글 켬' ("$($script:clicksSent)/$((Count-Log "토글 켬$"))/$($script:exitCode)") '1/1/'
Check-Equal '기준: 양보·정지 없음, 입장하기 확인 단계 진입' ("$($script:yieldWaits)/$($script:clickUntilCalls)") '0/1'
Check-Equal '기준: 첫 판독은 목표 확인 없이 (제목 판독 0회 - 평시 흐름 불변)' $script:titleCalls 0
Check-Equal '기준: 토글 클릭 직전 전면화 1회' $script:focusCalls 1

# ── 2. ★ 관측 사고: 클릭이 조작으로 취소 → 기다림 → 제목 확인 → 재판독 ──
#    2a. 사용자가 양보 중 직접 켰음 → 재클릭 0
Reset-Case -ToggleSeq @('off', 'on') -SendSeq @('user-active')
Run-Clause
Check-Equal '취소→사용자가 켬: 양보 1회, 재클릭 0, 클릭 없이 확인 로그' ("$($script:yieldWaits)/$($script:clicksSent)/$((Count-Log '클릭 없이 재판독으로 확인'))") '1/0/1'
Check-Equal '취소→사용자가 켬: 옛 경고(확인하지 못했습니다) 없음 + 진행' ("$((Count-Log '켜진 것을 확인하지 못했습니다'))/$($script:exitCode)/$($script:clickUntilCalls)") '0//1'
Check-Equal '취소→사용자가 켬: 양보 뒤 커서 대피 1회 + 목표 확인(끊기 스위치 켬) 1회' ("$($script:parkCalls)/$($script:titleCalls)/$($script:titleSwitchCalls)") '1/1/1'
#    2a-2. 취소 2회 연속 → 양보 2회 → 재클릭 전송 (루프 제거 변이는 이 케이스가 잡음)
Reset-Case -ToggleSeq @('off', 'off', 'off', 'on') -SendSeq @('user-active', 'user-active', 'sent')
Run-Clause
Check-Equal '취소 2회 연속: 양보 2회, 전송 1회, 토글 켬' ("$($script:yieldWaits)/$($script:clicksSent)/$((Count-Log "토글 켬$"))") '2/1/1'
#    2b. 여전히 꺼짐 → 재클릭 전송 → 켬
Reset-Case -ToggleSeq @('off', 'off', 'on') -SendSeq @('user-active', 'sent')
Run-Clause
Check-Equal '취소→여전히 꺼짐: 재클릭 1회 전송 → 토글 켬' ("$($script:yieldWaits)/$($script:clicksSent)/$((Count-Log "토글 켬$"))/$($script:exitCode)") '1/1/1/'
Check-Equal '취소→여전히 꺼짐: 상태 판독 3회(첫 판독·양보 후·전송 후)' $script:toggleReads 3
#    2c. 양보 뒤 목표 던전 제목 미확인 → 조건부 정지 (읽기 함수 안 - 문구는 옛 원문과 같은 바이트)
Reset-Case -ToggleSeq @('off') -SendSeq @('user-active') -TitleSeq @($false)
Run-Clause
Check-Equal '취소→제목 미확인: exit 4 + 사유 로그, 입장하기로 내려가지 않음' ("$($script:exitCode)/$((Count-Log '양보 후 목표 던전 상세 화면을 확인하지 못했습니다'))/$($script:clickUntilCalls)") '4/1/0'
Check-Equal '취소→제목 미확인: 정지 문구가 옛 원문과 같은 바이트 · 토글 탐색 0회(확인 실패 뒤 판독 없음)' `
  ("$(@($script:logs | Where-Object { $_ -ceq '[완료] 양보 후 목표 던전 상세 화면을 확인하지 못했습니다 - 오입장을 막기 위해 정지합니다. 화면을 확인하고 다시 시작해 주세요.' }).Count)/$($script:findCalls)") '1/1'
#    2d. 양보 뒤 unknown → 경고 진행 (합의 ③ - 정지 확대 금지). 읽기 함수가 unknown 을 처음 + 재시도 3번 읽은 뒤 돌려줌
Reset-Case -ToggleSeq @('off', 'unknown', 'unknown', 'unknown', 'unknown') -SendSeq @('user-active')
Run-Clause
Check-Equal '취소→unknown: 경고 진행 (exit 없음, 입장하기 확인 단계 진입)' ("$($script:exitCode)/$((Count-Log '양보 후 .우연한 만남. 토글 상태를 판별하지 못했습니다'))/$($script:clickUntilCalls)") '/1/1'
Check-Equal '취소→unknown: 다시 누르지 않음 (시도는 취소된 1회뿐 · 전송 0 · 경고 1줄)' ("$($script:clickXY.Count)/$($script:clicksSent)/$((Count-Log '^\[경고\]'))") '1/0/1'
#    2e. 제목 확인 중 캡처 실패 → 정지 확정 없이 읽기 함수 안에서 동결 → 복구 뒤 목표 재확인 (규칙 15)
Reset-Case -ToggleSeq @('off', 'on') -SendSeq @('user-active') -TitleSeq @('capfail', $true)
Run-Clause
Check-Equal '캡처 실패(빈 제목): 안전 검사 1회 + 복구 탐침 1회 뒤 목표 재확인으로 복구, exit 없음 (양보는 처음 1회뿐)' ("$($script:safeStopCalls)/$($script:probeCalls)/$($script:yieldWaits)/$($script:exitCode)/$((Count-Log '클릭 없이 재판독으로 확인'))/$($script:titleCalls)") '1/1/1//1/2'
#    2f. 제목 판독이 창 좌표 실패로 플래그를 세운 뒤 **예외**를 던지는 경로 (구현 리뷰 P2: 받지 않으면 최상위 catch 의 exit 1 로 동결 우회)
Reset-Case -ToggleSeq @('off', 'on') -SendSeq @('user-active') -TitleSeq @('throwfail', $true)
$thrown = $false
try { Run-Clause } catch { $thrown = $true }
Check-Equal '캡처 실패(예외): 예외가 밖으로 새지 않고 동결 분기로 - 안전 검사 1·탐침 1·복구 후 확인' ("$thrown/$($script:safeStopCalls)/$($script:probeCalls)/$($script:exitCode)/$((Count-Log '클릭 없이 재판독으로 확인'))") 'False/1/1//1'
#    2g. 플래그 없는 예외(다른 오류)는 그대로 올라감
Reset-Case -ToggleSeq @('off') -SendSeq @('user-active')
function Test-AbyssDetailTargetConfirmed { param($Game, [switch]$StopOnCaptureFailure) throw '다른 오류 (모의)' }
$thrown = $false
try { Run-Clause } catch { $thrown = $true }
Check-Equal '다른 예외: 삼키지 않고 그대로 전파' $thrown $true
function Test-AbyssDetailTargetConfirmed { param($Game, [switch]$StopOnCaptureFailure)
  Note-Game 'title' $Game
  $script:titleCalls++
  if ($StopOnCaptureFailure) { $script:titleSwitchCalls++ }
  $r = Next-Seq 'title' $true
  if ("$r" -eq 'capfail') { $script:screenCaptureFailing = $true; $script:captureFailSerial++; $script:captureLossSerial++; $script:captureFailOnce++; return $false }
  if ("$r" -eq 'throwfail') {
    $script:screenCaptureFailing = $true; $script:captureFailSerial++; $script:captureLossSerial++; $script:captureFailCause = 'gameWindowGone'; $script:captureFailOnce++
    throw 'OCR용 게임 창 좌표를 읽지 못했습니다.'
  }
  if ("$r" -eq 'throwother') {
    $script:screenCaptureFailing = $true; $script:captureFailSerial++; $script:captureLossSerial++; $script:captureFailCause = 'gameWindowGone'
    throw '다른 오류 (모의 - 플래그가 선 채)'
  }
  return [bool]$r
}
#    2g-2. 플래그가 선 채라도 창 좌표 문구가 아닌 예외는 그대로 올라감 (설계 리뷰 3차 P2 - 옛 catch 는 플래그만 보고 삼켰음)
Reset-Case -ToggleSeq @('off') -SendSeq @('user-active') -TitleSeq @('throwother')
$thrown = $false
try { Run-Clause } catch { $thrown = ($_.Exception.Message -eq '다른 오류 (모의 - 플래그가 선 채)') }
Check-Equal '플래그 선 채 다른 예외: 삼키지 않고 그대로 전파 · 안전 검사 0' "$thrown/$($script:safeStopCalls)" 'True/0'

# ── 3. 커서 미확인 (합의 ②): 다시 읽어 갈래 ──
Reset-Case -ToggleSeq @('off', 'off') -SendSeq @('cursor-not-ready')
Run-Clause
Check-Equal '커서 미확인→여전히 꺼짐: exit 4 (전송하지 못했습니다)' ("$($script:exitCode)/$((Count-Log '켜기 클릭을 전송하지 못했습니다 \(커서 미확인\)'))") '4/1'
Reset-Case -ToggleSeq @('off', 'on') -SendSeq @('cursor-not-ready')
Run-Clause
Check-Equal '커서 미확인→재판독 on: 정지 없이 진행' ("$($script:exitCode)/$((Count-Log '클릭 없이 재판독으로 확인'))/$($script:clickUntilCalls)") '/1/1'
Check-Equal '커서 미확인→재판독 on: 전송 뒤 확인을 부르지 않음 (탐색 · 상태 판독 각 2회 - 첫 판독 · 재판독)' "$($script:findCalls)/$($script:toggleReads)" '2/2'
Reset-Case -ToggleSeq @('off', 'unknown') -SendSeq @('cursor-not-ready')
Run-Clause
Check-Equal '커서 미확인→재판독 unknown: 경고 진행' ("$($script:exitCode)/$((Count-Log '상태도 판별하지 못했습니다'))/$($script:clickUntilCalls)") '/1/1'
Check-Equal '커서 미확인→재판독 unknown: 다시 누르지 않음 (시도 1 · 전송 0 · 경고 1줄)' ("$($script:clickXY.Count)/$($script:clicksSent)/$((Count-Log '^\[경고\]'))") '1/0/1'
#    커서를 치우는 동안 조작을 기다렸으면(간접 양보) 그사이 다른 던전 상세로 옮겨졌을 수 있음 - 목표부터 다시 확인 (2026-12-18 구현 리뷰 P1)
Reset-Case -ToggleSeq @('off', 'on') -SendSeq @('cursor-not-ready') -TitleSeq @($false) -ParkYieldSeq @(1500)
Run-Clause
Check-Equal '커서 미확인→대피 중 양보→다른 던전의 on: 정지 (켜짐 확정 0 · 입장하기 0 · 제목 1회)' `
  ("$($script:exitCode)/$((Count-Log '양보 후 목표 던전 상세 화면을 확인하지 못했습니다'))/$((Count-Log '켜짐 확인'))/$($script:clickUntilCalls)/$($script:titleCalls)") '4/1/0/0/1'
Reset-Case -ToggleSeq @('off', 'on') -SendSeq @('cursor-not-ready') -ParkYieldSeq @(1500)
Run-Clause
Check-Equal '커서 미확인→대피 중 양보→목표 던전 그대로 on: 제목 1회 확인 뒤 진행' ("$($script:exitCode)/$($script:titleCalls)/$($script:titleSwitchCalls)/$((Count-Log '클릭 없이 재판독으로 확인'))/$($script:clickUntilCalls)") '/1/1/1/1'
Reset-Case -ToggleSeq @('off', 'on') -SendSeq @('cursor-not-ready')
Run-Clause
Check-Equal '커서 미확인→대피 중 조작 없음: 제목을 읽지 않음 (기존 흐름 불변 · 앞서 쌓인 양보는 세지 않음)' ("$($script:exitCode)/$($script:titleCalls)/$((Count-Log '클릭 없이 재판독으로 확인'))") '/0/1'
Reset-Case -ToggleSeq @('off', 'off', 'on') -SendSeq @('user-active', 'cursor-not-ready')
Run-Clause
Check-Equal '양보 뒤 재클릭이 커서 미확인→대피 중 조작 없음: 제목은 양보 때 1회뿐 (기준값은 대피 직전)' ("$($script:exitCode)/$($script:yieldWaits)/$($script:titleCalls)/$((Count-Log '클릭 없이 재판독으로 확인'))") '/1/1/1'

# ── 4. 합의 ④: 전송됐는데 900ms 뒤 미확인 → 기존 경고 진행 ──
Reset-Case -ToggleSeq @('off', 'off')
Run-Clause
Check-Equal '전송 후 미확인: 기존 경고 + 진행 (정지 아님)' ("$((Count-Log '켜진 것을 확인하지 못했습니다 - 현재 상태로 진행합니다'))/$($script:exitCode)/$($script:clickUntilCalls)") '1//1'
#    첫 판독 unknown → 기존 경고 진행 (변경 없음 - 읽기 함수가 처음 + 재시도 3번 읽은 뒤 unknown)
Reset-Case -ToggleSeq @('unknown', 'unknown', 'unknown', 'unknown')
Run-Clause
Check-Equal '첫 판독 unknown: 클릭 없이 경고 진행 (불변)' ("$($script:clicksSent)/$((Count-Log '판별하지 못했습니다\(화면 확인 불가\) - 클릭 없이'))/$($script:exitCode)") '0/1/'
#    이미 켜짐 → 클릭 없이 확인 (불변)
Reset-Case -ToggleSeq @('on')
Run-Clause
Check-Equal '이미 켜짐: 클릭 0, 켜짐 확인 로그' ("$($script:clicksSent)/$((Count-Log "토글 켜짐 확인$"))") '0/1'

# ── 4b. 라벨 자기앵커 (2026-12-13 - 설계 3.2 C′) ──
#    첫 판독 미검출 → 경고 · 토글 클릭 0 → 입장하기 확인의 종료 조건(팝업) → 매칭 대기 복구가 팝업 글자를 누름까지 한 행 (사용자 결정 1-나)
Reset-Case -PointSeq @('none', 'none', 'none', 'none')
$script:popupVisible = $true; $script:detailVisible = $true
Run-Clause
$firstMissToggleClicks = $script:clicksSent
$abyssMatching = '우연한 만남'; $script:inDungeon = $false
$firstMissMatch = [bool](& $matchCondition)
Check-Equal '첫 미검출: 경고 1 · 탐색 4회 · 토글 클릭 0 · exit 없음 · 종료 조건 참/재클릭 거짓 · 매칭 대기에서 팝업 복구 클릭 1' `
  ("$((Count-Log "토글 위치를 찾지 못했습니다\(라벨 미검출\) - 클릭 없이 현재 상태로 진행합니다"))/$($script:findCalls)/$firstMissToggleClicks/$($script:exitCode)/$($script:clickUntilCondition)/$($script:clickUntilSource)/$firstMissMatch/$($script:clicksSent)/$((Count-Log "우연한 만남으로 입장' 클릭"))") '1/4/0//True/False/False/1/1'
#    클릭은 앵커 점으로 (옛 고정점 아님)
Reset-Case -PointSeq @('P2') -ToggleSeq @('off', 'on')
Run-Clause
Check-Equal '클릭 자리: 앵커 점(1908 자리)으로 1회 · 상태 판독도 그 점' ("$($script:clickXY -join '|')/$($script:statePoints[0])/$((Count-Log "토글 켬$"))") '1212,378/1212,378/1'
#    양보 뒤 토글이 옮겨졌으면 새 점을 누름
Reset-Case -PointSeq @('P1', 'P2', 'P2') -ToggleSeq @('off', 'off', 'on') -SendSeq @('user-active', 'sent')
Run-Clause
Check-Equal '양보 뒤 점 이동: 생략된 클릭은 옛 점 · 전송된 클릭은 새 점 · 토글 켬' ("$($script:clickXY -join '|')/$($script:clicksSent)/$((Count-Log "토글 켬$"))") '1201,342|1212,378/1/1'
#    양보 뒤 재탐색 미검출 → 경고 · 옛 점 재클릭 0 (exit 아님 - 우연한 만남은 경고 진행)
Reset-Case -PointSeq @('P1', 'none', 'none', 'none', 'none') -ToggleSeq @('off') -SendSeq @('user-active')
Run-Clause
Check-Equal '양보 뒤 미검출: 경고 · 전송 0 · exit 없음 · 입장하기 확인 진입' ("$((Count-Log '양보 후 .우연한 만남. 토글 위치를 다시 찾지 못했습니다'))/$($script:clicksSent)/$($script:exitCode)/$($script:clickUntilCalls)/$($script:findCalls)") '1/0//1/5'
Check-Equal '양보 뒤 미검출: 경고는 한 줄 (상태 판별 경고가 겹치지 않음)' (Count-Log '^\[경고\]') 1
#    커서 미확인 뒤 재탐색 미검출 → 경고 진행 · 전송 뒤 확인 판독 없음
Reset-Case -PointSeq @('P1', 'none') -ToggleSeq @('off') -SendSeq @('cursor-not-ready')
Run-Clause
Check-Equal '커서 미확인 뒤 미검출: 경고 · exit 없음 · 탐색 2회(확인 판독 없음)' ("$((Count-Log '위치도 다시 찾지 못했습니다'))/$($script:exitCode)/$($script:findCalls)/$($script:clickUntilCalls)") '1//2/1'
Check-Equal '커서 미확인 뒤 미검출: 다시 누르지 않음 (시도 1 · 전송 0 · 경고 1줄)' ("$($script:clickXY.Count)/$($script:clicksSent)/$((Count-Log '^\[경고\]'))") '1/0/1'
#    전송 뒤 라벨 소실 → 기존 경고 진행 (옛 점으로 '켬' 확정 없음)
Reset-Case -PointSeq @('P1', 'none') -ToggleSeq @('off')
Run-Clause
Check-Equal "전송 뒤 라벨 소실: '토글 켬' 없음 · 기존 경고 · exit 없음" ("$((Count-Log "토글 켬$"))/$((Count-Log '켜진 것을 확인하지 못했습니다 - 현재 상태로 진행합니다'))/$($script:exitCode)/$($script:clicksSent)") '0/1//1'

#    게임 객체 전달 (위 1 ~ 4b 의 모든 행): 대역마다 시험이 넘긴 그 객체를 받음
Check-Equal '게임 객체: 갈래 · 읽기 함수가 부른 대역이 모두 같은 객체를 받음 (틀린 대역)' (@($script:wrongGameCallers | Select-Object -Unique) -join ',') ''
Check-Equal '게임 객체: 확인한 대역 종류' (@($script:gameArgSeen.Keys | Sort-Object) -join ',') 'click,find,focus,other,park,probe,state,title,yield'

# ── 5. 입장하기 클릭 확인 배선: 팝업이 뜨면 종료 조건 + 재클릭 금지 ──
# 판독이 어느 조건 안인지는 사건 차례로 셉니다: 'cond' 뒤 ~ 'source' 앞 = 종료 조건, 'source' 뒤 = 재클릭 조건 (2026-12-18)
function Get-PhaseReads { param([string]$Phase, [string]$Name)
  $start = [Array]::LastIndexOf([string[]]@($script:events), $Phase)
  if ($start -lt 0) { return -1 }
  $count = 0
  for ($i = $start + 1; $i -lt $script:events.Count; $i++) {
    if (@('cond', 'source') -contains $script:events[$i]) { break }
    if ($script:events[$i] -eq $Name) { $count++ }
  }
  return $count
}
# 출력 꼴: 종료/재클릭|파티 영역 판독(종료+재클릭)|둘째 판독(종료+재클릭)|기존 영역 판독|[진단] 줄
function Get-EnterWiring {
  '{0}/{1}|파티 {2}+{3}|둘째 {4}+{5}|기존 {6}|진단 {7}' -f $script:clickUntilCondition, $script:clickUntilSource, (Get-PhaseReads 'cond' 'party'), (Get-PhaseReads 'source' 'party'),
    (Get-PhaseReads 'cond' 'second'), (Get-PhaseReads 'source' 'second'), $script:baseReads, (Count-Log '^\[진단\]')
}
Reset-Case -ToggleSeq @('on')
$script:popupVisible = $true; $script:detailVisible = $true
Run-Clause
Check-Equal '팝업+상세 글자 동시 참: 종료 조건 참(복구로 이관), 원래 버튼 재클릭 조건 거짓' ("$($script:clickUntilCondition)/$($script:clickUntilSource)") 'True/False'
Check-Equal '팝업+상세 글자 동시 참: 판독 수 (종료 조건은 팝업에서 단락 · 재클릭 조건은 파티 영역 첫 판독 적중 뒤 팝업)' (Get-EnterWiring) 'True/False|파티 0+1|둘째 0+0|기존 0|진단 0'
Reset-Case -ToggleSeq @('on')
$script:popupVisible = $false; $script:detailVisible = $true
Run-Clause
Check-Equal '팝업 없음+상세 남음: 종료 조건 거짓, 재클릭 조건 참 (기존 계약)' ("$($script:clickUntilCondition)/$($script:clickUntilSource)") 'False/True'
Check-Equal '팝업 없음+상세 남음: 판독 수 (두 조건 모두 파티 영역 첫 판독 적중 - 둘째 판독 0)' (Get-EnterWiring) 'False/True|파티 1+1|둘째 0+0|기존 0|진단 0'
Reset-Case -ToggleSeq @('on')
$script:popupVisible = $false; $script:detailVisible = $false
Run-Clause
Check-Equal '상세 사라짐: 종료 조건 참' $script:clickUntilCondition $true
Check-Equal "상세 사라짐: 판독 수 (두 조건 모두 파티 영역 거짓 → 둘째 판독 '' → 'enter' 아님)" (Get-EnterWiring) 'True/False|파티 1+1|둘째 1+1|기존 0|진단 0'
#    150% 창 2버튼 '입장하기' (2026-12-18 오류 그림 - 파티 영역 첫 판독이 'Space' 표지에 깨져 거짓): 둘째 판독이 받아 재클릭 조건 참 · [진단] 1줄
Reset-Case -ToggleSeq @('on')
$script:popupVisible = $false; $script:detailVisible = $false; $script:secondText = '입장하기'
Run-Clause
Check-Equal "2버튼 '입장하기': 종료 조건 거짓 · 재클릭 조건 참(클릭 1) · [진단] 1줄" (Get-EnterWiring) 'False/True|파티 1+1|둘째 1+1|기존 0|진단 1'
Check-Equal "2버튼 '입장하기': [진단] 문구 (자리 · 종류 · 둘째 판독 글자)" (@($script:logs | Where-Object { $_ -match '^\[진단\]' }) -join ' / ') "[진단] 함께하기 하단 버튼 둘째 판독 적중 - 우연한 만남 입장 클릭 '입장' (둘째 판독 '입장하기')"
Check-Equal '2버튼 입장하기: 둘째 판독 영역 인자 (소스 상수 · 배율 4 · 한국어 엔진 자리 값)' (@($script:secondArgs | Select-Object -Unique) -join ' / ') ('{0},{1},{2},{3},4,True' -f $rgPartyRightBtnText[0], $rgPartyRightBtnText[1], $rgPartyRightBtnText[2], $rgPartyRightBtnText[3])
#    우연한 만남 매칭 패널: 파티 영역 첫 판독 거짓 · 둘째 판독이 매칭 문구 → 좁은 꼴이라 '입장' 아님 → 종료 조건 참 · 재클릭 0.
#    파티 영역 첫 판독이 매칭 문구를 '입장' 으로 읽는 그림은 지금(고치기 전)처럼 재클릭이 날 수 있어 이 꼴로만 둡니다 (좁은 꼴의 보장은 test_abyss_party_button_kind P5)
Reset-Case -ToggleSeq @('on')
$script:popupVisible = $false; $script:detailVisible = $false; $script:secondText = '입장합LI다•'
Run-Clause
Check-Equal '매칭 패널(파티 영역 첫 판독 거짓 + 둘째 판독 매칭 문구): 종료 조건 참 · 재클릭 0 · [진단] 0' (Get-EnterWiring) 'True/False|파티 1+1|둘째 1+1|기존 0|진단 0'
#    팝업 판독 실패 (2버튼 - 파티 영역 거짓 · 둘째 판독 '입장하기'): 팝업 판독이 실패를 등록한 회전은 종료 조건 거짓(버튼 판독 없음),
#    재클릭 조건은 플래그가 남아 판정 함수 게이트가 '' → 거짓 (지금은 뒤의 버튼 판독 성공이 플래그를 풀어 그 회전에 종료 · 클릭할 수 있었음)
Reset-Case -ToggleSeq @('on')
$script:popupVisible = $false; $script:detailVisible = $false; $script:secondText = '입장하기'; $script:popupFail = $true
Run-Clause
Check-Equal '팝업 판독 실패: 종료 조건 거짓 · 종료 조건 안 파티 영역 판독 0 · 재클릭 조건 거짓(둘째 판독 0)' (Get-EnterWiring) 'False/False|파티 0+1|둘째 0+0|기존 0|진단 0'
#    이름만 못 찍은 회전 (구현 리뷰 2026-12-24): 고른 던전 화면이 그대로 있어도 누르지 않음 - 못 찍은 이름은 빈 글이라 '이름을 못 읽음' 과 같고, 뒤의 단추 판독이 캡처를 되살려
#    플래그가 풀리므로 재클릭 조건이 일련번호를 앞뒤로 견줍니다
Reset-Case -ToggleSeq @('on')
$script:popupVisible = $false; $script:detailVisible = $true; $script:otherFail = $true
Run-Clause
Check-Equal '이름만 못 찍은 회전: 종료 조건 거짓 · 재클릭 조건 거짓 (단추 글자는 그대로 읽힘)' (Get-EnterWiring) 'False/False|파티 1+1|둘째 0+0|기존 0|진단 0'

# ── 6. 팝업 판정 순수 함수 진리표 ──
Check-Equal "팝업 판정: 실측 원문 '취소 Space 우연한 만남으로 입장' → 참" (Test-AbyssPartyNeededPopupText -Text '취소 Space 우연한 만남으로 입장') $true
Check-Equal "팝업 판정: 상세 하단 'Space 입장하기' → 거짓 (조각 하나)" (Test-AbyssPartyNeededPopupText -Text 'Space 입장하기') $false
Check-Equal "팝업 판정: '우연한 만남'만 → 거짓" (Test-AbyssPartyNeededPopupText -Text '우연한 만남') $false
Check-Equal "팝업 판정: 상세 하단(스위치 끔) '파티 찾기 이동하기' → 거짓" (Test-AbyssPartyNeededPopupText -Text '파티 찾기 이동하기') $false
Check-Equal '팝업 판정: 빈 문자열 → 거짓' (Test-AbyssPartyNeededPopupText -Text '') $false
Check-Equal "팝업 판정: 결과 화면 하단 '나가기 다시 하기' → 거짓" (Test-AbyssPartyNeededPopupText -Text '나가기 다시 하기') $false

# ── 7. 복구 함수 (소스 그대로): 글자 앵커 클릭 계약 ──
Reset-Case
Check-Equal '복구: 앵커 있음 + 전송 → 처리 참, 클릭 1, 로그' ("$((Invoke-AbyssPartyNeededPopupEnter -Game $null))/$($script:clicksSent)/$((Count-Log "우연한 만남으로 입장' 클릭 \(설정이 우연한 만남\)"))") 'True/1/1'
Check-Equal '복구: 앵커 탐색은 하단 문구 영역으로 한정' $script:findRegion '430,570,420,125'
# 이 단추만 누른 판도, 그 뒤 가려진 사이 끝났으면 알아보게 누른 때의 총 장부를 적습니다 (2026-12-27 '다른 창' 단위 5-2 구현 리뷰). 안 눌렀으면 안 적습니다
foreach ($pressRow in @(@('누름', @(), '12000'), @('물러남', @('user-active'), '-1'), @('커서 미확인', @('cursor-not-ready'), '-1'))) {
  Reset-Case -SendSeq $pressRow[1]; $script:entryWaitBaseMs = [double]-1
  [void](Invoke-AbyssPartyNeededPopupEnter -Game $null)
  Check-Equal "복구: 누른 때를 적음 - $($pressRow[0])" $script:entryWaitBaseMs $pressRow[2]
}
Reset-Case -SendSeq @('user-active')
Check-Equal '복구: 취소 → 기다린 뒤 처리 참 (호출부 재판독)' ("$((Invoke-AbyssPartyNeededPopupEnter -Game $null))/$($script:yieldWaits)/$($script:clicksSent)") 'True/1/0'
Check-Equal '복구: 취소의 까닭 = 사용자 조작' (Count-Log "'우연한 만남으로 입장' 클릭을 건너뜀 \(사용자 조작\) - 기다린 뒤 재확인$") 1
Reset-Case -SendSeq @('user-active'); $script:skipDetail = 'covered'
Check-Equal "복구: 가려져 물러남 → 까닭은 다른 창에 가려짐 · 기다린 뒤 처리 참 (2026-12-27 '다른 창' 설계 나40)" ("$((Invoke-AbyssPartyNeededPopupEnter -Game $null))/$((Count-Log "'우연한 만남으로 입장' 클릭을 건너뜀 \(다른 창에 가려짐\)"))/$($script:yieldWaits)") 'True/1/1'
Reset-Case -SendSeq @('cursor-not-ready')
Check-Equal '복구: 커서 미확인 → 처리 참, 양보 없음 (호출부 대기 예산 소모)' ("$((Invoke-AbyssPartyNeededPopupEnter -Game $null))/$($script:yieldWaits)/$((Count-Log '커서 확인 실패로 클릭을 건너뜀'))") 'True/0/1'
Check-Equal "복구: 1차 앵커 '만남'(버튼 중앙) 사용" ($script:findWords[0]) '만남'
Reset-Case; $script:anchorWords = @('우연한')
Check-Equal "복구: '만남' 없고 '우연한'만 있으면 2차 앵커로 클릭 1" ("$((Invoke-AbyssPartyNeededPopupEnter -Game $null))/$($script:clicksSent)/$($script:findWords -join ',')") 'True/1/만남,우연한'
Reset-Case; $script:anchorWords = @()
Check-Equal '복구: 앵커 둘 다 없음(팝업 사라짐/단어 분할 다름) → 거짓, 클릭 0, 경고 1회' ("$((Invoke-AbyssPartyNeededPopupEnter -Game $null))/$($script:clicksSent)/$((Count-Log '버튼 글자를 찾지 못했습니다'))") 'False/0/1'
Check-Equal '복구: 앵커 미발견 로그는 회차당 1회만' ("$((Invoke-AbyssPartyNeededPopupEnter -Game $null))/$((Count-Log '버튼 글자를 찾지 못했습니다'))") 'False/1'

# ── 8. 매칭 대기 조건 배선 (운영 -Condition 블록 실행) ──
function Invoke-AbyssPartyNeededPopupEnter { param($Game) $script:recoverCalls++; return $true }
Reset-Case; $script:recoverCalls = 0
$abyssMatching = '우연한 만남'; $script:popupVisible = $true; $script:inDungeon = $false
Check-Equal '매칭 대기: 우연한 만남 + 팝업 → 복구 1회, 조건 거짓(재판독)' ("$((& $matchCondition))/$($script:recoverCalls)") 'False/1'
$script:popupVisible = $false; $script:inDungeon = $true
Check-Equal '매칭 대기: 팝업 없음 + 던전 안 → 참' ([bool](& $matchCondition)) $true
# 파티장은 2026-12-21 ⑥d 부터 이 대기에 오지 않습니다(첫 입장 함수가 입장 확인까지 맡음) - 우연한 만남이 아닌 매칭은 파티 찾기뿐입니다
$abyssMatching = '파티찾기'; $script:popupVisible = $true; $script:inDungeon = $false; $script:recoverCalls = 0
Check-Equal '매칭 대기: 다른 매칭 모드에서는 팝업 복구를 부르지 않음' ("$((& $matchCondition))/$($script:recoverCalls)") 'False/0'

# ── 9. 구조 (주석 제거본) ──
$code = (($clauseText -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
Check-Equal '구조: 클릭 전송 여부를 읽음 (lastClickPerformed / user-active)' (($code -match 'lastClickPerformed') -and ($code -match "lastClickSkipReason -eq 'user-active'")) $true
$lines = @($code -split "`r?`n")
$idxWait = [Array]::FindIndex($lines, [Predicate[string]]{ param($l) $l -match "Wait-UserYieldEnd -Game \`$game -Context `"'우연한 만남' 토글 켜기`"" })
$idxPark = [Array]::FindIndex($lines, [Predicate[string]]{ param($l) $l -match 'Move-CursorOutsideGame -Game \$game' })
$idxConfirm = [Array]::FindIndex($lines, [Predicate[string]]{ param($l) $l -match 'Read-AbyssChanceToggle -Game \$game -ConfirmTarget' })
Check-Equal '구조: 양보 → 커서 대피 → 목표 확인 읽기(Read-AbyssChanceToggle -ConfirmTarget) 순서 (줄 순서)' (($idxWait -ge 0) -and ($idxWait -lt $idxPark) -and ($idxPark -lt $idxConfirm)) $true
Check-Equal '구조: 절 안 캡처 실패 동결 블록 0곳 - 읽기 함수 서두가 받음 (2026-12)' ([regex]::Matches($code, 'if \(\$script:screenCaptureFailing\) \{').Count) 0
Check-Equal '구조: 켜기 루프 회전 서두에서 생략 사유 초기화 (규칙 4 - 클릭 함수도 초기화해 동작 행으로는 안 잡힘)' ($code -match "(?s)while \(-not \`$chanceOnSent -and \`$toggleState -ne 'on'\) \{\s*\`$script:lastClickSkipReason = ''") $true
Check-Equal '구조: 전송 뒤 확인은 elseif ($chanceOnSent) 아래 (else 와 결과가 같아 동작 행으로는 안 잡힘 - 설계 리뷰 3차 P3)' ($code -match "(?s)\} elseif \(\`$chanceOnSent\) \{\s*Start-Sleep -Milliseconds 900\s*\`$chanceRead = Read-AbyssChanceToggle -Game \`$game -Retries 0") $true
Check-Equal '구조: 절 안 토글 읽기는 모두 Read-AbyssChanceToggle(-Game · -StopReason) 4곳 · 고정점 · 픽셀 판독 0' ("$([regex]::Matches($code, "Read-AbyssChanceToggle -Game \`$game [^\r\n]*-StopReason '오입장을 막기 위해'").Count)/$([regex]::Matches($code, 'Get-ChanceToggleState|Get-GamePixel|ptAbyssChanceToggle').Count)") '4/0'
Check-Equal '구조: 토글 클릭은 앵커 점 (Click-GamePoint ... $chancePoint.X / .Y)' ($code -match 'Click-GamePoint -Game \$game -ReferenceX \$chancePoint\.X -ReferenceY \$chancePoint\.Y') $true
# 입장하기 · 파티 찾기 클릭 확인 원문 (2026-12-18 - 주석 · 줄 이음을 뺀 정규화 글): 종료 조건은 팝업 판독 앞 일련번호 → 팝업 → 실패 등록이면 거짓 →
#   팝업 -or 버튼 'enter' 아님, 재클릭 조건은 버튼 먼저. 파티 찾기는 버튼만 (팝업 없음). 버튼 판정은 모두 하단 버튼 판정 함수 -First party
function Get-NormalizedCommandText { param($CommandAst)
  $text = Remove-SourceComments -Text $CommandAst.Extent.Text
  return (($text -replace '`\r?\n', ' ') -replace '\s+', ' ').Trim()
}
$enterClickCalls = @($chanceClause.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Invoke-ClickUntil' -and $n.Extent.Text.Contains('-Point $ptPartyEnter') }, $true))
# 파티 찾기 클릭 확인은 같은 if 문의 else 절(파티 찾기) 안에서만 찾습니다 - 파일 전체에서 찾으면 절 밖으로 옮겨진 호출도 원문 일치로 통과 (구현 리뷰 1차 반영)
$findClause = $(if ($chanceIfAst) { $chanceIfAst.ElseClause } else { $null })
$findClickCalls = @(if ($findClause) { $findClause.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Invoke-ClickUntil' -and $n.Extent.Text.Contains('-Point $ptPartyFind') }, $true) })
$expectedEnterCall = @'
Invoke-ClickUntil -Game $game -Point $ptPartyEnter -Description '입장하기 클릭 확인(상세 화면 종료)' -TimeoutSeconds 30 -Condition { $popupSerial = $script:captureFailSerial $popupShown = Test-AbyssPartyNeededPopup -Game $game if ($script:captureFailSerial -ne $popupSerial) { return $false } $popupShown -or ((Get-AbyssPartyButtonKind -Game $game -First party -Site '우연한 만남 입장 클릭') -ne 'enter') } -SourceCondition { $enterSerial = $script:captureFailSerial (-not (Get-AbyssOtherDetailName -Game $game)) -and ((Get-AbyssPartyButtonKind -Game $game -First party -Site '우연한 만남 입장 클릭') -eq 'enter') -and -not (Test-AbyssPartyNeededPopup -Game $game) -and ($script:captureFailSerial -eq $enterSerial) }
'@
$expectedFindCall = @'
Invoke-ClickUntil -Game $game -Point $ptPartyFind -Description '파티 찾기 클릭 확인(상세 화면 종료)' -TimeoutSeconds 30 -Condition { (Get-AbyssPartyButtonKind -Game $game -First party -Site '파티 찾기 클릭') -ne 'enter' } -SourceCondition { $enterSerial = $script:captureFailSerial (-not (Get-AbyssOtherDetailName -Game $game)) -and ((Get-AbyssPartyButtonKind -Game $game -First party -Site '파티 찾기 클릭') -eq 'enter') -and ($script:captureFailSerial -eq $enterSerial) }
'@
Check-Equal '구조: 입장하기 클릭 확인(우연한 만남 절 안 1곳) 원문 - 종료 조건 일련번호 → 팝업 → 실패 거짓 → 팝업 -or 버튼, 재클릭 조건 버튼 먼저' `
  ('{0}|{1}' -f $enterClickCalls.Count, $(if ($enterClickCalls.Count -eq 1) { Get-NormalizedCommandText $enterClickCalls[0] } else { '' })) ('1|' + $expectedEnterCall)
Check-Equal '구조: 파티 찾기 클릭 확인(파티 찾기 절 안 1곳) 원문 - 종료 · 재클릭 조건 모두 하단 버튼 판정 -First party' `
  ('{0}|{1}' -f $findClickCalls.Count, $(if ($findClickCalls.Count -eq 1) { Get-NormalizedCommandText $findClickCalls[0] } else { '' })) ('1|' + $expectedFindCall)

exit $fails
