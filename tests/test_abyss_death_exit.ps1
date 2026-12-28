# 사망 퇴장 대기 '나가기' 뒤 알 수 없는 화면 → 이벤트 정리 회귀 (설계 .claude\설계\사망퇴장NPC\설계안_v1.6.md 5.3 · 14.3 - 2026-11-22 신설)
# 사고: 2026-11-17 07:04 - 06시 리셋 뒤 첫 마을 도착의 전체 화면 NPC 인사(HUD 없음)에서 사망 퇴장 대기(Invoke-AbyssDeathExit)가 아무것도 누르지 않고
#   90초 뒤 throw(코드 1). 고친 뒤: '나가기' 뒤 알 수 없음 30초 → 이벤트 정리(연속마다 정상 반환 1회 · 진단 1장 - 창 좌표로 끊기면 그 연속에서 쓴 시도 수부터 다시),
#   90초 마감은 파티원 시계로 정리 동안 멈춤, 동결 되돌림 삭제 · 탐침 복구 다음 회전은 마감만, 판독 · 입력 구간의 창 좌표 throw 는 제한 catch 로 다음 회전 동결.
# 여기서 고정하는 것:
#   §0 상수 캡처 - 마감 90 · 알 수 없음 30 · 회전 대기 다섯(동결 2 · 표식 0.7 · 팝업 2 · 아이콘 1.5 · 회전 끝 1초 - AST)을 소스에서 읽어 고정하고, 쓰는 상수의
#      최상위 대입문이 1곳인지 셋업에서 확인 · 같은 프로세스에서 부르는 함수 열일곱 안 exit 0건(정적 - 실물을 같은 프로세스에서 부르기 전에 단언: exit 는 행이 아니라 시험을
#      끝냄 - 12-08 카드 ④ 부터는 끝의 본문 완주 표지도 FAIL 줄을 남기지만 열일곱 안이면 어느 함수인지는 이 행이 먼저 알림) · (12-08 형제 시험 점검) 워커 함수 정의가
#      이름마다 하나(이름별 첫 정의를 올려 돌리므로 같은 이름의 둘째 정의가 생기면 운영과 다른 함수를 시험함) · (12-08 카드 ④) 시험이 부르는 실물과 그 실물이 닿는 워커
#      함수 안 함수 밖으로 빠져나가는 break · continue 0건(정적 - 시험 반복문이 받으면 본문 완주 표지가 못 봄 · 닿는 범위 가드 칸 포함) + 그 계수기 · 폐포 · 보고의
#      합성 표본 2행(같은 날 검토 - 지금 워커는 그런 문장이 0건이라 실물 행만으로는 계수기 · 폐포가 고장 나도 통과). 행의 경계 창 · 기대 시각 · 가상 상한은 이 캡처값으로 계산합니다
#      (11-23 구현 리뷰 2 P2 - §3 머리 '행 시각 계산의 기준')
#   §1 전용 진단 함수(Save-AbyssDeathExitDiagnostics) - deathexit_*.png 이름 · 별도 보관 · 창 좌표 실패 · 저장 예외 · 출력 0 · 캡처 상태 무변화 +
#      (11-22 변이 검증 보강) 보관 설정 · 범위 · 정렬 키 · 잠긴 파일 · 창 크기 가드 · Game 없음 · 화면 취득 인자/그림 모서리 · 24시간제 이름 · 실패 때 성공 줄 0 · 준비 정적 2행 +
#      (12-08 형제 시험 점검 - test_unplayable_screen_stop §5 와 같은 틈 둘) 창 핸들 인자 정적 1행 · 정렬 고정물의 이름 · 크기 · 만든 시각 · 접근 시각 · 쓴 시각 차례 엇갈림 +
#      (12-08 같은 점검 둘째) 캡처 실패 중에 시작한 상태 무변화 1행(플래그 · 일련번호 · 그림 · 샘 · 이 호출의 로그 줄)
#   §2 그림 재생(개발 PC) - 사망 퇴장 판독 순서의 분류와 이벤트 정리의 첫 입력 · 갈래 · 20시도 전체(전제 재현 - 정리 함수는 이번에 바뀌었지만 §2 는 기본 인자
#      (-StartAttempt 0) · 캡처 실패 없는 재생이라 시작 값 · 셋째 되돌림이 닿지 않아 옛 함수와 같은 동작 → 고치기 전에도 통과)
#      12-04 분류기 C 단계 6: 각 그림에 워커와 같은 위치 표본 분류(팝업 · 사망 회전은 워커가 분류하지 않아 '-') 열 + 11-28 'left' 의 두 표본 창 필드 프레임 R15 · R16 (설계 6절 ⓒ)
#      12-05 사망퇴장_파티클리어(설계 .claude\설계\사망퇴장_파티클리어\설계_v1.md 6.1): 알 수 없음 그림 R1 ~ R6 · 퇴장 팝업 그림 R7 · R8 의 하단 새 판정 none 열
#   §1b 퇴장 대기 하단 판정 Get-AbyssDeathExitClearKind (12-05 - 설계 2.1): 실측 판독문 무리별 진리표 + 기대값 = 기존 두 판정(종류 · 단계)의 합성 전제 1행 (12-05 실로그 대조 실측 6행 포함 - 보관 오류 세트의 하단 진단 줄 5 · 재입장 대기 분류 집계의 마지막 하단 1)
#   §2b 하단 판정 그림 재생 (12-05): 사고 그림(11-26 09:28 · 17:02) · 클리어 화면 S · 3버튼 보상 W · 경계 B 를 워커 하단 판독 그대로 읽어 종류/단계 → 새 판정
#   §3 가상 시각 모의 D1 ~ D93 · POI(81 + 단계 6 열아홉 + 12-05 파티 클리어 스물여덟 = 128행) + 행 공통 불변식 ①~⑯ + 정적 2행(조작 확인 호출 1곳 · 오염 ⊇ while 앞 대입) +
#      D16 전제 1행(팝업 회전 격자) + 판독문 전제 · 출처 2행(단계 6) + 하단 판독문 전제 · 정리 모의 일관성 전제 2행(12-05 P1 · P2) + 하니스 자기 점검 3행(H1a ~ c):
#      D1 ~ D26b 게이트 · 다시 무장 · 마감 멈춤 · 동결 · 창 좌표 catch (설계 5.3 표) /
#      D27 ~ D50 (11-22 변이 검증 1차 보강) 옛 갈래(첫 표본 HUD · 글자 못 찾음 · 아이콘 반복 · 연속 수 교차 · X → Y → X) · 생략된 클릭 · 전멸 · 실패 회전 · 정리 뒤 실패 /
#      D51 ~ D68 · 불변식 ⑪ ⑫ (구조적 변이 2차) / D69 · D70 (설계 v1.4 · v1.5 - 끊긴 정리를 쓴 시도 수부터 다시) /
#      D71 · 불변식 ⑬ ⑭ · ⑤ 키 모의 (11-23 사전 리뷰 - 사망 판독 가드 실행 · throw 문구 · 기대하지 않은 결과 · 본문 키 입력) /
#      D72 ~ D77 (12-04 분류기 C 호출부 단계 6 - 'left' 는 그 두 표본이 필드 후보일 때만: 전송 전 미정 stay 그대로 · 전송 뒤 미정 끼임 · 미정 지속 90초 throw ·
#      양보 · 팝업 · 사망 화면을 사이에 둔 1 + 1 · 음수 오염 · 추적기 판독 실패 · 남은 오판 T008 - 설계 v1.2 2절 · 4.2 · 구현 메모 구현_호출부6_사망퇴장.md) /
#      D78a ~ d (12-04 시험 검증 변이 제안 - 팝업 제목 · 사망 판독 가드 실패 회전 · 판독 중 창 좌표 catch 를 사이에 둔 1 + 1 · '나가기' 2회 뒤 미정 지속 90초 throw) /
#      D79a ~ D93 · POI (12-05 퇴장 대기 중 파티 클리어 - HUD 없는 회전의 하단 판독이 클리어 문구 엄격이면 'clear' · 3버튼 보상이면 'reward': '나가기' 전송 전후 · 게이트 앞 ·
#      정리 뒤 · 판독 가드 · 창 좌표 catch · 마감 회전 · 판독 사이 마감 · 오염 · 약한 문구 · 파티원 두 버튼 보상) + 불변식 ⑮(하단 판독은 HUD 판독 바로 뒤 · 추적기 판독 회전엔 없음 ·
#      HUD 없는 유효 회전마다 정확히 한 번) ⑯(감지 줄은 'clear' · 'reward' 반환 바로 앞 한 줄 · 횟수 = 실제 전송) + H1a ~ c(하니스 자기 점검 - 실물 정리가 아는 화면
#      (클리어 문구 · 보상)에 시간 · 반환 참 · 화면 전환을 계획한 정리 모의는 하니스 오류 · ⑭ 집계 밖)
#      모의 추적기 판독은 운영처럼 판독마다 판독문을 $script:lastQuestTrackerText 에 남김(화면 키별 실측 판독문 · 캡처 실패 회전은 빈 글 · throw 는 옛 값 · 행 시작에 비움 ·
#      표에 없는 키(사망 화면 셋 포함)는 하니스 오류)
#      (변이 검증 자료: .claude\설계\사망퇴장NPC\변이검증_20261122\README.md - 이름 37 · 훑기 250 · 구조적 변이 차수별 · v1.4 ~ v1.6 이름 17)
# 그 밖의 정적 배선(동결 블록 모양 · 정리 호출 꼴 · 명령 허용 목록 등)은 tests\test_revive_state_machine.ps1 ⑩ ⑫ ⑬ 이 맡습니다.
# 고치기 전 재현(설계 5.5): -WorkerPath 로 옛 워커 사본을 넘기면 같은 §3 을 옛 함수로 돌립니다(D2 · D10 · D23a 등이 FAIL 해야 함).
#   단 12-04 분류기 C 단계 6(20e1d81)부터 이 시험은 워커 최상위 $abyssLocationMarkers 를 요구해, 11-22 설계 전 워커(ff2d016^)를 그대로 넘기면 §0 준비에서
#   'FAIL 준비: … $abyssLocationMarkers 대입문이 1곳이 아닙니다 (0곳)' · exit 1 로 끝나 §3 까지 가지 못합니다(12-08 카드 ④ 검증 O2 - 옛 시험도 같음)
#   12-05 사망퇴장_파티클리어(설계 6.4): 하단 판정이 없는 워커로는 D79a ~ D92 의 새 동작 열(결과 · 시각 등 - D86c · D89 · D89b 는 결과가 같아 시각 · 하단 판독 실패 열만, D81b · D82 · D84 · D87a · D87b 는 하단 판독 집계 열만) ·
#   §1b · §2 · §2b 새 판정 열 · P1 · exit 0건 목록 · 불변식 ⑮ · ⑬(D86c 한 건 - 다시 던질 문구 대신 90초 마감 throw)이 FAIL 하고, POI · D93 · H1a ~ c · P2 · 그 밖의 기존 행은 통과합니다
# 말풍선 · 사망 · 팝업 영역 판독문에는 캐릭터 이름이 들 수 있어 출력하지 않습니다(불리언 · 갈래 · 개수만).
# 끝 확인 (2026-12-08 카드 ④ - test_unplayable_screen_stop 의 trap · 본문 완주 표지를 옮김): 행 밖으로 샌 오류는 trap 이 FAIL 한 줄로 세고, 본문 try(§1 ~ §3)를
#   끝까지 돌지 못하면(행 밖으로 샌 break · continue · exit · 오류) finally 가 FAIL 한 줄을 남깁니다(본문 완주 표지). 시험 반복문 안에서 부른 실물이 낸 break · continue 는
#   그 반복문이 받아 본문이 끝까지 돌므로 표지가 못 받습니다 - §0 정적 행(시험이 부르는 실물 · 그 실물이 닿는 워커 함수 안 빠져나가는 break · continue 0건)이 막음.
param([string]$WorkerPath = '', [switch]$SkipReplay)   # -SkipReplay: 변이 검증처럼 같은 그림을 되풀이할 필요가 없을 때 §2 를 건너뜀(러너는 넘기지 않음)
$fails = 0
# 행 밖으로 샌 오류는 FAIL 로 셉니다 (2026-12-08 카드 ④ - test_unplayable_screen_stop 의 trap 을 옮김). trap 이 없을 때 행 밖으로 샌 .NET 예외 · null 호출 같은
#   문장 종료 오류는 그 오류를 감싼(호출 사슬 포함) 가장 바깥 try 문을 끝내고(어느 try 안도 아니면 오류가 난 문장만) 다음 문장으로 갔습니다 - §1 처럼 catch 없는
#   try/finally 안이면 그 절의 남은 행이 FAIL 줄 없이 사라지고, 그때까지 FAIL 이 없으면 'exit $fails' 가 0 으로 끝나 러너가 통과로 쳤음(PowerShell throw 는 시험을
#   코드 1 로 끝내 러너가 잡지만 FAIL 줄이 없었음 - 같은 날 PS 5.1 탐침). trap 은 FAIL 한 줄을 남기고 다음 최상위 문장으로 이어 갑니다: 본문 try 안에서 났으면
#   finally 뒤 'exit $fails' 라 오류 뒤의 행은 돌지 않고 본문 완주 표지 줄이 함께 남습니다. 함수 밖으로 빠져나간 break · continue 와 같은 프로세스의 exit 는 오류가
#   아니라 trap 이 보지 못합니다 - 본문 완주 표지(본문 try 의 finally)와 §0 정적 행이 받음.
#   FAIL 줄의 자리(같은 날 검토 반영 - 형제는 줄 번호만 찍음): 오류가 난 자리의 ScriptStackTrace 첫 줄(함수 이름 · 파일 · 줄)을 찍고, 그 줄이 이 시험 파일이 아니면
#   이 시험 파일 쪽 첫 줄(부른 자리)을 ' ← ' 뒤에 함께 찍습니다. 워커 함수와 here-string 모의는 Invoke-Expression 으로 올려 그 함수 안 줄이 이 파일이 아니라 함수
#   글 안의 줄이기 때문(변이 M2 · M3 의 옛 표기 '줄 8' 은 진단 함수 글의 8째 줄 - 이 파일에 function 문으로 직접 정의한 모의는 첫 줄부터 이 파일이라 ' ← ' 없이
#   한 줄). 자리를 못 읽으면 예전처럼 줄 번호만
trap {
  $trapError = $_
  $trapWhere = "줄 $($trapError.InvocationInfo.ScriptLineNumber)"
  try {
    $trapFrames = @(([string]$trapError.ScriptStackTrace) -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if ($trapFrames.Count -gt 0) {
      $trapWhere = $trapFrames[0]
      $trapTestFileName = [System.IO.Path]::GetFileName([string]$PSCommandPath)
      $trapTestFrames = @($trapFrames | Where-Object { $trapTestFileName -and $_.Contains($trapTestFileName) })
      if (($trapTestFrames.Count -gt 0) -and ($trapTestFrames[0] -ne $trapFrames[0])) { $trapWhere = '{0} ← {1}' -f $trapFrames[0], $trapTestFrames[0] }
    }
  } catch { }
  "FAIL 행 밖으로 오류가 샜습니다 ($trapWhere): $($trapError.Exception.Message)"
  $script:fails++
  continue
}
$projectRoot = Split-Path -Parent $PSScriptRoot
[Console]::OutputEncoding = [Text.Encoding]::UTF8
Add-Type -AssemblyName System.Drawing
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -ceq "$Expected") { "OK   $Name" }
  else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }
}
function Check-True {
  param([string]$Name, [bool]$Condition, [string]$Detail = '')
  if ($Condition) { "OK   $Name" }
  else { "FAIL $Name ($Detail)"; $script:fails++ }
}
function Check-Within {
  # 가상 시각 값이 [아래, 위) 안인지 - 회전 박자(1초 · 0.7초) 때문에 정확값 대신 한 박자 폭을 허용하는 행에 씁니다
  param([string]$Name, [double]$Actual, [double]$Low, [double]$High)
  if (($Actual -ge ($Low - 0.0005)) -and ($Actual -lt ($High - 0.0005))) { "OK   $Name" }
  else { "FAIL $Name (actual=$([Math]::Round($Actual, 3)) expected=[$Low, $High))"; $script:fails++ }
}

. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
if (-not $WorkerPath) { $WorkerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1' }
$parseErrors = $null
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($WorkerPath, [ref]$null, [ref]$parseErrors)
if ($parseErrors.Count -gt 0) { "FAIL 준비: 워커 파싱 오류 $($parseErrors.Count)건 - $($parseErrors[0].Message)"; exit 1 }
$functionAsts = @{}
$functionDefinitionCounts = @{}   # 이름별 정의 수 - §0 '워커 함수 정의가 이름마다 하나' 행이 씀 (2026-12-08 형제 시험 점검)
foreach ($functionAst in $workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
  if (-not $functionAsts.ContainsKey($functionAst.Name)) { $functionAsts[$functionAst.Name] = $functionAst; $functionDefinitionCounts[$functionAst.Name] = 0 }
  $functionDefinitionCounts[$functionAst.Name] = $functionDefinitionCounts[$functionAst.Name] + 1
}
function Get-WorkerFunctionText {
  param([string]$Name)
  if (-not $functionAsts.ContainsKey($Name)) { throw "워커에서 함수를 찾지 못했습니다: $Name" }
  return [string]$functionAsts[$Name].Extent.Text
}
function Get-WorkerParamBlock {
  # 모의를 실제 서명으로 만들기 위한 원문 param 블록(없으면 대체 블록)
  param([string]$Name, [string]$Fallback)
  if ($functionAsts.ContainsKey($Name) -and $functionAsts[$Name].Body.ParamBlock) { return [string]$functionAsts[$Name].Body.ParamBlock.Extent.Text }
  return $Fallback
}

# ── §0 준비 - 워커 함수 전부(이름별 첫 정의)와 안전한 최상위 대입문(config 미정의 → 기본값) ──
# §2 그림 재생은 이벤트 정리 · 화면 판정의 실물 의존 함수 · 영역 상수가 많아 전부 올립니다(정찰 스크립트와 같은 꼴). §3 은 필요한 것만 모의로 다시 정의합니다.
# 대입문은 부작용 낱말(뮤텍스 · 프로세스 · 파일 쓰기 · 형 추가 등)이 든 우변을 건너뜁니다 - 실패한 대입은 무시하고, 이 테스트가 쓰는 상수는 아래에서 따로 확인합니다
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
# 이 시험이 쓰는 상수: 워커 최상위 대입문이 정확히 1곳이고(설계 5.3 §0 - test_abyss_esc_point_offline 꼴. 조건문 · 함수 안의 재대입은 기본 경로가 아님) 실행 뒤 값이 있어야 함
#   (11-23 사전 리뷰: 'null 아님' 만 보던 틈 - 같은 이름의 둘째 최상위 대입이 생기면 위 일괄 실행이 마지막 값을 남겨 행이 엉뚱한 값으로 돎)
# 12-04 분류기 C 단계 6: 분류기 상수 여섯과 던전명 키워드 목록(판독문 전제 행)도 - 위 일괄 실행의 catch 가 대입 실패를 조용히 넘기지 않게(구현 메모 '설계와 다른 점')
# 12-05 사망퇴장_파티클리어: 하단 영역(rgClearExit - 퇴장 대기 하단 판독 · §2b) · 점수 영역(rgClearScore - 정리 모의 일관성 전제 P2 의 클리어 판정)도
$REQUIRED_CONSTANTS = @('referenceWidth', 'referenceHeight', 'memberUnknownOverlaySeconds', 'ptAbyssDeathExit', 'rgAbyssExitPopupTitle', 'rgAbyssExitPopupButtons', 'rgNpcDialogue', 'ptClearCenter',
  'abyssLocationMarkers', 'abyssLocationNameFragments', 'abyssLocationClearTokens', 'abyssLocationClearSkipPrefixes', 'abyssLocationClearProgressPattern', 'abyssLocationTimerPattern', 'allDungeonKeywords',
  'rgClearExit', 'rgClearScore')
foreach ($requiredName in $REQUIRED_CONSTANTS) {
  $sourceAssignments = @($workerAst.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq ('$' + $requiredName)) })
  if ($sourceAssignments.Count -ne 1) { "FAIL 준비: 워커 최상위의 `$$requiredName 대입문이 1곳이 아닙니다 ($($sourceAssignments.Count)곳)"; exit 1 }
  if ($null -eq (Get-Variable -Name $requiredName -ValueOnly -ErrorAction SilentlyContinue)) { "FAIL 준비: 상수 `$$requiredName 이 대입되지 않았습니다"; exit 1 }
}
$deathExitAst = $functionAsts['Invoke-AbyssDeathExit']
if (-not $deathExitAst) { 'FAIL 준비: 워커에 Invoke-AbyssDeathExit 가 없습니다'; exit 1 }
$timeoutParameter = @($deathExitAst.Body.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq 'TimeoutSeconds' })
$EXIT_LIMIT = $(if (($timeoutParameter.Count -eq 1) -and $timeoutParameter[0].DefaultValue) { [double]$timeoutParameter[0].DefaultValue.Value } else { -1 })
$UNKNOWN_LIMIT = [double]$memberUnknownOverlaySeconds
Check-Equal '§0 캡처: 사망 퇴장 마감 기본값 · 알 수 없음 문턱 (90 · 30)' ('{0} · {1}' -f $EXIT_LIMIT, $UNKNOWN_LIMIT) '90 · 30'
# 회전 대기 캡처 - 사망 퇴장 본문의 Start-Sleep 다섯 자리(동결 블록 · 탐침 복구 표식 · 팝업 갈래 · 문 아이콘 갈래 · 회전 끝)를 AST 로 찾아 초로 바꿉니다.
#   아래 행의 경계 창 · 기대 시각 · 가상 상한은 이 다섯과 위 두 값으로 계산합니다(설계 5.3 §0 '기대 시각은 모두 캡처값으로 계산' · 11-23 구현 리뷰 2 P2:
#   리터럴이면 문턱이 바뀐 뒤 경계 행(D15 등)이 FAIL 없이 목적을 잃음). 자리를 못 찾으면(옛 워커 등) 설계값으로 이어 돌리되 아래 고정 단언이 FAIL 합니다
function Get-SleepAstSeconds {
  param($SleepAst)
  if ($null -eq $SleepAst) { return $null }
  $sleepElements = @($SleepAst.CommandElements)
  for ($elementIndex = 1; $elementIndex -lt ($sleepElements.Count - 1); $elementIndex++) {
    if (($sleepElements[$elementIndex] -is [System.Management.Automation.Language.CommandParameterAst]) -and ($sleepElements[$elementIndex + 1] -is [System.Management.Automation.Language.ConstantExpressionAst])) {
      if ($sleepElements[$elementIndex].ParameterName -eq 'Seconds') { return [double]$sleepElements[$elementIndex + 1].Value }
      if ($sleepElements[$elementIndex].ParameterName -eq 'Milliseconds') { return [double]$sleepElements[$elementIndex + 1].Value / 1000 }
    }
  }
  return $null
}
function Get-ExitClauseSleepSeconds {
  # 사망 퇴장 본문에서 조건 글자가 정확히 $Condition 인 if 의 첫 절 본문 직속 Start-Sleep
  param([string]$Condition)
  $clauseIf = $deathExitAst.Find({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ((($node.Clauses[0].Item1.Extent.Text) -replace '\s+', ' ').Trim() -eq $Condition) }, $true)
  if ($null -eq $clauseIf) { return $null }
  $clauseSleep = @($clauseIf.Clauses[0].Item2.Statements | ForEach-Object { if ($_ -is [System.Management.Automation.Language.PipelineAst]) { $_.PipelineElements[0] } } |
    Where-Object { ($_ -is [System.Management.Automation.Language.CommandAst]) -and ($_.GetCommandName() -eq 'Start-Sleep') }) | Select-Object -First 1
  return (Get-SleepAstSeconds $clauseSleep)
}
$exitWhileAst = @($deathExitAst.Body.EndBlock.Statements | Where-Object { ($_ -is [System.Management.Automation.Language.WhileStatementAst]) -and ($_.Condition.Extent.Text -eq '$true') }) | Select-Object -First 1
$turnEndSleep = $(if (($null -ne $exitWhileAst) -and ($exitWhileAst.Body.Statements.Count -gt 0) -and ($exitWhileAst.Body.Statements[-1] -is [System.Management.Automation.Language.PipelineAst])) { $exitWhileAst.Body.Statements[-1].PipelineElements[0] } else { $null })
$capturedWaits = [ordered]@{
  Freeze = Get-ExitClauseSleepSeconds '$script:screenCaptureFailing'
  Mark   = Get-ExitClauseSleepSeconds '$freezeRecovered'
  Popup  = Get-ExitClauseSleepSeconds 'Test-AbyssExitPopupText -Text $popupTitle'
  Icon   = Get-ExitClauseSleepSeconds '$death.Dead -or $death.Wiped'
  Turn   = $(if (($null -ne $turnEndSleep) -and ($turnEndSleep -is [System.Management.Automation.Language.CommandAst]) -and ($turnEndSleep.GetCommandName() -eq 'Start-Sleep')) { Get-SleepAstSeconds $turnEndSleep } else { $null })
}
Check-Equal '§0 캡처: 회전 대기(동결 · 탐침 복구 표식 · 팝업 · 문 아이콘 · 회전 끝 - 초)' (@($capturedWaits.Values | ForEach-Object { if ($null -eq $_) { '없음' } else { [string]$_ } }) -join ' · ') '2 · 0.7 · 2 · 1.5 · 1'
$W_FREEZE = $(if ($null -ne $capturedWaits.Freeze) { [double]$capturedWaits.Freeze } else { 2.0 })
$W_MARK = $(if ($null -ne $capturedWaits.Mark) { [double]$capturedWaits.Mark } else { 0.7 })
$W_POPUP = $(if ($null -ne $capturedWaits.Popup) { [double]$capturedWaits.Popup } else { 2.0 })
$W_ICON = $(if ($null -ne $capturedWaits.Icon) { [double]$capturedWaits.Icon } else { 1.5 })
$W_TURN = $(if ($null -ne $capturedWaits.Turn) { [double]$capturedWaits.Turn } else { 1.0 })
# 정적: 이번에 바뀐 세 함수 안 exit 0건 (설계 5.3 '모든 행: exit 0건' - §1 · §2 · §3 은 실물을 이 프로세스에서 부르므로 exit 는 catch 로 못 받고 시험을 그 코드로 끝냄.
#   FAIL 줄 없이 코드 0 으로 끝나면 러너가 통과로 칩니다 → 실물을 부르기 전인 여기서 먼저 단언. 11-23 사전 리뷰)
#   12-04 분류기 C 단계 6: 사망 퇴장이 부르는 분류 함수 넷도(같은 프로세스에서 실물을 부름)
#   12-05 사망퇴장_파티클리어: 하단 판독 · 판정 함수와 정리 모의 일관성 전제(P2)가 부르는 판정 열 - §1b · §2b · §3 이 같은 프로세스에서 실물을 부름(없으면 '없음')
#   12-08 카드 ④: 이제는 실물 안 exit 를 끝의 본문 완주 표지도 FAIL 한 줄로 받지만(이 행이 없어도 조용히 통과하지 않음) 어느 함수인지는 이 행이 실물을 부르기 전에 알립니다.
#     이 행은 손 목록 그대로입니다 - 아래 break · continue 행처럼 닿는 범위(폐포)로 넓히면 운영 exit 4 를 가진 Test-SafeStopDuringCaptureFail(§2 · §3 이 모의로 덮음)이
#     들어와 늘 FAIL 하기 때문(같은 날 검토). 같은 프로세스에서 새 실물을 부르면 이 목록에 더합니다(목록 밖 함수의 exit 는 본문 완주 표지만 받고 함수 이름은 알리지 않음)
$exitStatementCounts = foreach ($exitCheckName in @('Invoke-AbyssDeathExit', 'Save-AbyssDeathExitDiagnostics', 'Clear-EventOverlay',
    'Get-AbyssLocationFragmentScope', 'Test-AbyssLocationClearFragment', 'Test-AbyssLocationFragment', 'Resolve-AbyssLocationSample',
    'Get-GameOcrText', 'Get-AbyssDeathExitClearKind', 'Get-AbyssClearRetouchBottomKind', 'Get-AbyssClearPromptTextLevel', 'Test-AbyssRewardText',
    'Test-AbyssPanelOverRewardText', 'Test-AbyssMemberRewardText', 'Test-AbyssEntryWaitingText', 'Test-AbyssFewMembersPopupText', 'Test-DungeonClearPrompt')) {
  if ($functionAsts.ContainsKey($exitCheckName)) { @($functionAsts[$exitCheckName].FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count } else { '없음' }
}
Check-Equal '§0 정적: 사망 퇴장 · 전용 진단 · 이벤트 정리 · 분류 함수 넷 · 하단 판독 · 판정 함수 열 안 exit 0건 (같은 프로세스 실행 - exit 는 행이 아니라 시험을 끝냄)' (@($exitStatementCounts) -join ' · ') `
  '0 · 0 · 0 · 0 · 0 · 0 · 0 · 0 · 0 · 0 · 0 · 0 · 0 · 0 · 0 · 0 · 0'
# 워커 함수 정의가 이름마다 하나 (2026-12-08 형제 시험 점검 - test_unplayable_screen_stop §0 '새 함수 넷이 워커에 하나씩' 과 같은 꼴. 처음엔 위 열일곱만 셌으나
#   같은 날 검토가 위험은 첫 정의로 올려 돌리는 함수 전부에 있다고 짚어 전체로 넓힘): 이 시험은 워커 함수를 전부 이름별 첫 정의로 올려 돌립니다(§0 준비 - §1 의 설정 함수 ·
#   §2 의 판독 · 판정 실물 · §3 의 시계 함수와 모의 서명). 같은 이름의 둘째 정의가 생기면 운영은 나중 정의를 쓰는데 이 시험은 첫 정의를 시험해 그대로 통과합니다
$duplicateDefinitionNames = @($functionDefinitionCounts.GetEnumerator() | Where-Object { $_.Value -gt 1 } | ForEach-Object { '{0}({1})' -f $_.Key, $_.Value } | Sort-Object)
Check-Equal '§0 정적: 워커 함수 정의가 이름마다 하나 (이름별 첫 정의를 올려 돌리므로 둘째 정의가 생기면 운영과 다른 함수를 시험함 - 둘 이상인 이름 목록)' `
  ($duplicateDefinitionNames -join ', ') ''
# 정적: 시험이 부르는 실물과 그 실물이 닿는 워커 함수 안 break · continue 가운데 그 함수 안에 감싸는 반복문 · switch · trap 이 없는 것 0건
#   (2026-12-08 카드 ④ - test_unplayable_screen_stop §0 의 같은 행을 옮기며 범위를 넓힘). 그런 문장은 함수 밖으로 빠져나가 부른 쪽의 반복문(§2 그림 반복 · §3 사례 반복 ·
#   운영 함수의 반복문)을 끊고, 반복문이 없으면 시험을 끝냅니다 - trap · catch 는 보지 못하고 finally 만 돕니다. 시험 반복문이 받으면 continue 는 그 회전의 남은 행을,
#   break 는 그 반복문의 남은 회전 전부를 FAIL 줄 없이 지우고 본문은 끝까지 돌아 본문 완주 표지로는 못 잡으므로 이 행이 막습니다. 범위 = 이 시험 파일이 명령 이름으로
#   부르는 워커 함수(시작점)와 거기서 명령 이름으로 닿는 워커 함수 전부 - §2 · §3 이 모의로 덮는 함수도 실물 정의를 셉니다(덮인 함수의 결함도 운영 경로에서는 같은 결함 -
#   그중 일부는 §1 · §2 가 실물로 부름). '& $변수' · Invoke-Expression 처럼 이름이 글에 상수로 없는 호출은 따라가지 않습니다('& 이름' · '. 이름' 은 상수라 따라감 -
#   같은 날 확인 검토 탐침: GetCommandName 이 그 이름을 돌려줌). 형제 시험은 목록을 손으로 적어 '새 실물을 부르면 목록에 더할 것' 이었는데,
#   여기서는 시작점을 이 파일의 명령 이름 호출에서 읽어 따로 더할 일이 없습니다(단 워커 원문 조각을 글로 돌리거나 here-string 모의 안에서 워커 함수를 부르게 되면 그 호출은
#   시작점에 들지 않으니 그 이름을 시작점에 더할 것). 이름표가 있으면 같은 이름표의 반복문 · switch 가 함수 안에 있어야 하고, 이름표가 상수가 아니면 빠져나가는 것으로
#   셉니다. 함수 안 반복문 안의 정상 continue 는 셈에 들지 않음.
#   한계(같은 날 검토 - 관측 0 이라 셈을 넓히지 않고 적어 둠 · 규칙 8): ① 반복문 머리 식(while · do 조건, for 초기 · 조건 · 반복식, foreach 모음 식, switch 조건) 안의
#   break · continue 는 그 반복문이 받지 않고 빠져나가는데 감싸인 것으로 셉니다(워커 반복문 · switch 348곳의 머리 식에 0건 - 아래 합성 표본 Sample-HeaderLimit 이
#   while 조건 한 꼴로 지금 셈을 고정 · 나머지 머리 식 자리는 표본 없음)
#   ② 글 위치로만 판정 - 반복문 안에서 만든 스크립트 블록을 반복문 밖에서 부르는 꼴은 셈 밖(지금 닿는 범위 안 동적 호출은 Write-UserInputDiag 의 '& $rel' 하나 · jump 없음)
function Get-EscapingJumpCount {
  param($FunctionAst)
  $escapingCount = 0
  foreach ($jumpAst in $FunctionAst.Body.FindAll({ param($node) ($node -is [System.Management.Automation.Language.BreakStatementAst]) -or ($node -is [System.Management.Automation.Language.ContinueStatementAst]) }, $true)) {
    $jumpLabel = $null
    if ($jumpAst.Label) {
      if (-not ($jumpAst.Label -is [System.Management.Automation.Language.StringConstantExpressionAst])) { $escapingCount++; continue }
      $jumpLabel = [string]$jumpAst.Label.Value
    }
    $jumpEnclosed = $false
    $cursorAst = $jumpAst.Parent
    # 가장 가까운 함수 경계까지 올라가며 감싸는 반복문 · switch(LabeledStatementAst) · trap 을 찾음 - 스크립트 블록(ForEach-Object { } 등)은 경계가 아니라 지나감
    while ($cursorAst -and -not ($cursorAst -is [System.Management.Automation.Language.FunctionDefinitionAst])) {
      if ($cursorAst -is [System.Management.Automation.Language.TrapStatementAst]) { $jumpEnclosed = $true; break }
      if (($cursorAst -is [System.Management.Automation.Language.LabeledStatementAst]) -and ((-not $jumpLabel) -or ([string]$cursorAst.Label -eq $jumpLabel))) { $jumpEnclosed = $true; break }
      $cursorAst = $cursorAst.Parent
    }
    if (-not $jumpEnclosed) { $escapingCount++ }
  }
  return $escapingCount
}
# 명령 이름 호출 폐포: 시작점에서 함수 본문의 명령 이름 호출(CommandAst)을 따라 표에 있는 함수 전부(아래 보고 함수가 부름)
function Get-CommandCallClosure {
  param([hashtable]$FunctionAstTable, $StartNames)
  $reachTable = @{}
  $pendingNames = New-Object System.Collections.Generic.Queue[string]
  foreach ($startName in @($StartNames)) { if ($startName -and $FunctionAstTable.ContainsKey($startName)) { $pendingNames.Enqueue($startName) } }
  while ($pendingNames.Count -gt 0) {
    $reachName = $pendingNames.Dequeue()
    if ($reachTable.ContainsKey($reachName)) { continue }
    $reachTable[$reachName] = $true
    foreach ($calleeAst in $FunctionAstTable[$reachName].Body.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true)) {
      $calleeName = $calleeAst.GetCommandName()
      if ($calleeName -and $FunctionAstTable.ContainsKey($calleeName) -and (-not $reachTable.ContainsKey($calleeName))) { $pendingNames.Enqueue($calleeName) }
    }
  }
  return $reachTable
}
# 빠져나가는 break · continue 보고: 시작점에서 닿는 범위(폐포)와 그 안에서 빠져나가는 문장을 가진 함수 목록('이름(개수)', 이름 차례). 합성 표본 행과 실물 행이 이 함수
#   하나를 거칩니다(같은 날 확인 검토 반영 - 처음엔 두 행이 목록 만들기를 따로 적어, 실물 행의 목록 만들기(반복 대상 · 거르기)가 고장 나도 합성 표본 행은 통과했음)
function Get-EscapingJumpReport {
  param([hashtable]$FunctionAstTable, $StartNames)
  $reportReach = Get-CommandCallClosure $FunctionAstTable $StartNames
  $reportNames = @($reportReach.Keys | Sort-Object | ForEach-Object { $reportJumpCount = Get-EscapingJumpCount $FunctionAstTable[$_]; if ($reportJumpCount -gt 0) { '{0}({1})' -f $_, $reportJumpCount } })
  return [pscustomobject]@{ Reach = $reportReach; Names = $reportNames }
}
# 합성 표본 (같은 날 검토 반영 - 지금 워커는 닿는 120개뿐 아니라 워커 함수 407개 전체에 빠져나가는 break · continue 가 0건이라, 실물 행의 목록 칸이 빈 것만으로는
#   '계수기가 늘 0' · '폐포가 시작점만 남김' 과 구별되지 않음: 시작값 = 막으려는 결과 꼴). 계수기 갈래(맨 문장 · 이름표 · 변수 이름표 · 자기 반복문 · switch · trap ·
#   바깥 이름표 · 감싸인 문장 뒤 맨 문장)마다 작은 함수 글 하나와, 간선으로만 닿는 함수가 있는 작은 호출 그래프 하나(같은 날 확인 검토 반영 - 서로 닿지 않는 시작점 둘:
#   첫 시작점만 따라가는 고장도 FAIL)로 감도를 고정합니다. 함수마다 첫 문장 · 첫 호출만 보는 고장(FindAll → Find)은 Sample-LaterEscape 와 Sample-GraphStart 의 첫 명령
#   (표 밖 cmdlet)이 잡습니다(12-09 확인 라운드 - 폐포 쪽 고장은 지금 워커에서 닿는 범위를 120 → 23 으로 조용히 줄였음). Sample-HeaderLimit 은 위 한계 ① 가운데
#   while 조건 한 꼴이 지금 셈 밖이라는 것을 0 으로 고정 - 셈을 고치면 기대값도 함께 고칩니다.
#   표본이 없는 갈래(같은 날 확인 검토 - 지금 워커에서는 고장 나도 결과가 같아 규칙 8 로 더하지 않음): 계수기의 함수 경계 멈춤(반복문 · switch · trap 안에 정의된
#   워커 함수 0개) · 스크립트 블록 지나감(멈추게 고장 나면 셈이 늘기만 해 조용히 통과하지는 않음) · 폐포의 스크립트 블록 안 호출(그 길로만 닿는 함수 0) · 이름
#   대소문자(다른 간선 0) · '& 이름' 호출(닿는 범위 0)
$jumpSampleAst = [System.Management.Automation.Language.Parser]::ParseInput(@'
function Sample-BareBreak { break }
function Sample-BareContinue { if ($true) { continue } }
function Sample-PipelineContinue { 1..2 | ForEach-Object { continue } }
function Sample-UnknownLabel { foreach ($item in 1..2) { break missingLabel } }
function Sample-VariableLabel { foreach ($item in 1..2) { break $labelName } }
function Sample-LaterEscape { foreach ($item in 1..2) { break }; continue }
function Sample-OwnLoop { foreach ($item in 1..2) { if ($item) { break }; continue } }
function Sample-Switch { switch (1) { 1 { break } } }
function Sample-Trap { trap { continue }; [void]1 }
function Sample-OuterLabel { :outerLoop foreach ($item in 1..2) { foreach ($inner in 1..2) { break OUTERLOOP } } }
function Sample-HeaderLimit { while ($(break)) { } }
function Sample-GraphStart { Write-Output 1; Sample-GraphMiddle }
function Sample-GraphMiddle { Sample-GraphLeaf }
function Sample-GraphLeaf { break }
function Sample-GraphSecondStart { Sample-GraphSecondLeaf }
function Sample-GraphSecondLeaf { continue }
function Sample-GraphUnreached { continue }
'@, [ref]$null, [ref]$null)
$jumpSampleTable = @{}
foreach ($sampleDefinition in $jumpSampleAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true)) { $jumpSampleTable[$sampleDefinition.Name] = $sampleDefinition }
$jumpCounterSamples = [ordered]@{ 'Sample-BareBreak' = 1; 'Sample-BareContinue' = 1; 'Sample-PipelineContinue' = 1; 'Sample-UnknownLabel' = 1; 'Sample-VariableLabel' = 1; 'Sample-LaterEscape' = 1
  'Sample-OwnLoop' = 0; 'Sample-Switch' = 0; 'Sample-Trap' = 0; 'Sample-OuterLabel' = 0; 'Sample-HeaderLimit' = 0 }
Check-Equal '§0 정적 합성 표본: break · continue 계수기 (맨 break · if 안 continue · 파이프라인 블록 안 continue · 없는 이름표 · 변수 이름표 · 감싸인 break 뒤 맨 continue = 1 / 자기 반복문 · switch · trap · 대소문자 다른 바깥 이름표 = 0 / 한계: while 머리 식 안 break = 0)' `
  (@($jumpCounterSamples.Keys | ForEach-Object { '{0}={1}' -f $_, (Get-EscapingJumpCount $jumpSampleTable[$_]) }) -join ', ') (@($jumpCounterSamples.Keys | ForEach-Object { '{0}={1}' -f $_, $jumpCounterSamples[$_] }) -join ', ')
$jumpSampleReport = Get-EscapingJumpReport $jumpSampleTable @('Sample-GraphStart', 'Sample-GraphSecondStart')
Check-Equal '§0 정적 합성 표본: 명령 이름 호출 폐포 · 보고 (서로 닿지 않는 시작점 둘 · 시작점 → 가운데 → 잎은 간선으로만 닿음(시작점의 첫 명령은 표 밖 cmdlet) · 닿지 않는 함수의 break · continue 는 셈 밖 | 닿는 함수 목록 | 있는 함수 목록)' `
  ('{0}|{1}' -f (@($jumpSampleReport.Reach.Keys | Sort-Object) -join ', '), ($jumpSampleReport.Names -join ', ')) `
  'Sample-GraphLeaf, Sample-GraphMiddle, Sample-GraphSecondLeaf, Sample-GraphSecondStart, Sample-GraphStart|Sample-GraphLeaf(1), Sample-GraphSecondLeaf(1)'
$testFileAst = [System.Management.Automation.Language.Parser]::ParseFile($PSCommandPath, [ref]$null, [ref]$null)
$jumpStartNames = @($testFileAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true) | ForEach-Object { $_.GetCommandName() } |
  Where-Object { $_ -and $functionAsts.ContainsKey($_) } | Sort-Object -Unique)
$jumpReport = Get-EscapingJumpReport $functionAsts $jumpStartNames
$jumpMissingStartCount = @($jumpStartNames | Where-Object { -not $jumpReport.Reach.ContainsKey($_) }).Count
$jumpEdgeOnlyCount = @($jumpReport.Reach.Keys | Where-Object { $jumpStartNames -notcontains $_ }).Count
"  (§0 정적 break · continue 범위: 이 파일이 부르는 워커 함수 $($jumpStartNames.Count)개 → 닿는 워커 함수 $($jumpReport.Reach.Count)개(간선으로만 ${jumpEdgeOnlyCount}개))"
# 가드 칸 세 값: ① 이 시험이 명령 이름으로 직접 부르는 두 실물(§3 의 사망 퇴장 · §2 의 이벤트 정리)이 시작점에 있음 - 시험 파일 읽기 · 시작점 거르기가 고장 나면 False
#   ② 닿는 범위에 빠진 시작점 수 0 ③ 간선으로만 닿는 함수가 있음 - 바로 위 실물 호출 자리의 배선(인자 빠짐 · 다른 표 · 시작점 일부만)이 고장 나 닿는 범위가 비거나
#   줄면 ② 나 ③ 이 어긋남(같은 날 확인 검토 반영: 2차 판은 ① 만 봐 닿는 범위가 비어도 목록 칸이 비어 통과했음. 1차 판은 닿는 범위에서 두 이름을 봐 행 이름과 달랐고
#   사망 퇴장이 이벤트 정리를 부르므로 둘째 조건이 늘 따라 나왔음). 폐포의 간선 추적(간선 없음 · 첫 호출만 · 첫 시작점만) · 목록 만들기는 위 합성 표본 행이 고정합니다.
#   목록 칸의 마지막 접착(아래 '.Names' · '{3}' - 이 행에만 있음)은 기대값이 빈 칸이라 어느 행도 지키지 못합니다(12-09 확인 라운드 - 수용).
Check-Equal '§0 정적: 시험이 부르는 실물 · 그 실물이 닿는 워커 함수 안 함수 밖으로 빠져나가는 break · continue 0건 (감싸는 반복문 · switch · trap 없음 - 시험 반복문을 끊거나 시험을 끝냄 | 시작점에 사망 퇴장 · 이벤트 정리 · 닿는 범위에 빠진 시작점 수 · 간선으로만 닿는 함수 있음 | 있는 함수 목록)' `
  ('{0} · {1} · {2}|{3}' -f (($jumpStartNames -contains 'Invoke-AbyssDeathExit') -and ($jumpStartNames -contains 'Clear-EventOverlay')), $jumpMissingStartCount, ($jumpEdgeOnlyCount -gt 0), ($jumpReport.Names -join ', ')) 'True · 0 · True|'
$script:contentTag = '[어비스]'

# 창 좌표를 읽는 함수들을 돌리는 가짜 형 - 시작 Add-Type 은 user32 를 부르므로 같은 이름 · 같은 멤버의 형을 씁니다(test_abyss_esc_point_offline 꼴)
Add-Type -TypeDefinition @'
using System;
public static class HoneyNogiInput {
  public struct RECT { public int Left, Top, Right, Bottom; }
  public static bool RectReadable = true;
  public static int WindowLeft, WindowTop, WindowWidth, WindowHeight;
  public static IntPtr LastHandle;
  public static bool GetWindowRect(IntPtr hWnd, out RECT rect) {
    LastHandle = hWnd;
    rect = new RECT();
    if (!RectReadable) { return false; }
    rect.Left = WindowLeft; rect.Top = WindowTop; rect.Right = WindowLeft + WindowWidth; rect.Bottom = WindowTop + WindowHeight;
    return true;
  }
  public static bool IsIconic(IntPtr hWnd) { return false; }
}
'@
$fakeGame = [System.Diagnostics.Process]::GetCurrentProcess()
function Set-FakeWindow {
  param([int]$Width, [int]$Height)
  [HoneyNogiInput]::WindowLeft = 0; [HoneyNogiInput]::WindowTop = 0; [HoneyNogiInput]::WindowWidth = $Width; [HoneyNogiInput]::WindowHeight = $Height; [HoneyNogiInput]::RectReadable = $true
}

# 본문 완주 표지 (2026-12-08 카드 ④ - test_unplayable_screen_stop 과 같은 꼴): 본문 try(§1 ~ §3)의 마지막 문장에서만 참. finally 가 거짓을 보면 FAIL 한 줄 -
#   같은 프로세스의 exit 와 시험 반복문 밖에서 빠져나간 break · continue 는 trap · catch 를 거치지 않고 시험을 끝내(종료 코드 0 일 수 있음) 그 뒤 행이 FAIL 줄 없이
#   사라집니다. finally 만 돌아 여기서 잡음. 행 밖으로 샌 오류도 본문을 끝내므로(trap 은 본문 try 다음 문장으로 이어 감) 이 줄과 trap 줄이 함께 납니다.
#   한계: 시험 반복문(foreach) 안에서 부른 실물이 낸 break · continue 는 그 반복문이 받아 continue 면 그 회전의 남은 행을, break 면 그 반복문의 남은 회전 전부를
#   FAIL 줄 없이 지우고 본문은 끝까지 돌아 이 표지로는 못 잡습니다 - §0 정적 행이 막음(시험 도우미 · 모의 안의 break · continue 는 그 행의 범위 밖 - 같은 날 확인
#   검토 탐침 0건). 새 행은 표지 줄(본문 try 의 마지막 문장) 앞에 둡니다 - 표지 뒤 · finally 뒤의 행은 이 표지가 지키지 않음. 본문은 들여쓰지 않았습니다(본문 안
#   here-string 의 닫는 '@ 는 0열이어야 하고 (12-08 14개 - 들여쓰면 파싱 실패), 2,300줄의 공백만 바뀌는 diff 도 피함) - 경계는 이 try 와 'exit $fails' 바로 앞의 finally
$script:bodyCompleted = $false
try {

# ── §1 전용 진단 함수 (설계 2.5) ──
# 실물 함수의 화면 취득 한 줄(CopyFromScreen)만 대역 Copy-FakeScreen 으로 바꿉니다 - 이름 · 보관 · 로그 · 예외 처리는 실물 그대로.
# 대역은 인자를 그대로 받아 적고 '대상 원점 · 크기' 사각형만 단색으로 칠합니다(11-22 등가 반박 검증: 옛 치환은 줄을 인자째 지워 대상 원점을 1 로
# 바꾼 변이가 저장 그림만 1px 밀고 통과했음 - 그 그림이 이 함수의 유일한 산출물이고 재생 자료로 쓰임)
$script:diagLogs = New-Object System.Collections.Generic.List[string]
function Write-RunLog { param([string]$Message) $script:diagLogs.Add($Message) }
if (-not $functionAsts.ContainsKey('Save-AbyssDeathExitDiagnostics')) {
  'FAIL §1 준비: 워커에 전용 진단 함수 Save-AbyssDeathExitDiagnostics 가 없습니다 (설계 2.5)'; $fails++
} else {
  $saveSource = Get-WorkerFunctionText 'Save-AbyssDeathExitDiagnostics'
  $copyMatches = [regex]::Matches($saveSource, '\$\w+\.CopyFromScreen\([^\r\n]*\)')
  Check-Equal '§1 준비: 화면 취득(CopyFromScreen) 줄 1곳 (그 줄만 바꿔 재생)' $copyMatches.Count 1
  # 그림 · 그래픽 해제가 finally 안 (11-22 변이 훑기 보강 - 해제를 지워도 관측값이 없어 글자로 지킴. 밤샘 프로세스의 GDI 자원)
  #   주석 뺀 사본으로 봅니다(11-23 사전 리뷰: 원문은 주석 속 '$diagGraphics.Dispose()' 같은 글자에도 걸림 - test_revive_state_machine ⑬ 과 같은 규약)
  $saveCode = Remove-SourceComments -Text $saveSource
  Check-True '§1 준비: 그래픽 · 그림 해제가 각각 finally 안' (($saveCode -match 'finally\s*\{\s*\$diagGraphics\.Dispose\(\)\s*\}') -and ($saveCode -match '\}\s*finally\s*\{\s*[\r\n]+\s*\$diagBitmap\.Dispose\(\)')) ''
  $script:fakeCopyArgs = ''
  function Copy-FakeScreen {
    # 화면 취득 대역: 인자 다섯(원본 X · Y · 대상 X · Y · 크기)을 적고 대상 사각형만 칠함 - 원점이나 크기가 바뀌면 그림 모서리가 비거나 적힌 인자가 다름
    param($Graphics, [object[]]$CopyArgs)
    # 인자 개수도 적음 - 여섯째 인자(래스터 연산 · 예: 색 반전)를 붙인 오버로드로 바꾸면 개수가 달라짐 (11-22 구조적 변이 2차)
    $script:fakeCopyArgs = '{6}:{0},{1},{2},{3},{4}x{5}' -f $CopyArgs[0], $CopyArgs[1], $CopyArgs[2], $CopyArgs[3], $CopyArgs[4].Width, $CopyArgs[4].Height, $CopyArgs.Count
    $fakeBrush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::DarkSlateGray)
    try { $Graphics.FillRectangle($fakeBrush, [int]$CopyArgs[2], [int]$CopyArgs[3], [int]$CopyArgs[4].Width, [int]$CopyArgs[4].Height) } finally { $fakeBrush.Dispose() }
  }
  Invoke-Expression ([regex]::Replace($saveSource, '(\$\w+)\.CopyFromScreen\(([^\r\n]*)\)', 'Copy-FakeScreen $1 @($2)'))
  $diagRoot = Join-Path ([IO.Path]::GetTempPath()) ('hn_deathexit_' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $diagRoot | Out-Null
  try {
    $logDir = $diagRoot
    $oldBase = [datetime]'2026-11-01T00:00:00'
    for ($oldIndex = 0; $oldIndex -lt 12; $oldIndex++) {
      $oldPath = Join-Path $diagRoot ('deathexit_20261101_h00m00s{0:00}.png' -f $oldIndex)
      [IO.File]::WriteAllBytes($oldPath, [byte[]](1, 2, 3))
      (Get-Item -LiteralPath $oldPath).LastWriteTime = $oldBase.AddMinutes($oldIndex)
    }
    foreach ($otherName in @('error_20261101_h01m00s00.png', 'error_20261101_h01m00s01.png', 'carddiag_20261101_h01m00s00_x.png', 'carddiag_20261101_h01m00s01_x.png')) {
      $otherPath = Join-Path $diagRoot $otherName
      [IO.File]::WriteAllBytes($otherPath, [byte[]](1, 2, 3))
      (Get-Item -LiteralPath $otherPath).LastWriteTime = $oldBase.AddMinutes(-30)
    }
    Set-FakeWindow -Width 1272 -Height 717
    $script:screenCaptureFailing = $false; $script:captureFailSerial = 5
    $script:diagLogs.Clear()
    $saveOutput = @(Save-AbyssDeathExitDiagnostics -Game $fakeGame -Context '던전 퇴장 이벤트 정리 전')
    $deathFiles = @(Get-ChildItem -LiteralPath $diagRoot -Filter 'deathexit_*.png' -File)
    $newFiles = @($deathFiles | Where-Object { $_.Name -notlike 'deathexit_20261101_*' })
    Check-Equal '§1 저장: 파이프라인 출력 0개 (호출부 반환 계약 - 확인 라운드 1 P2)' $saveOutput.Count 0
    Check-Equal '§1 저장: 새 그림 1장 · 이름 deathexit_yyyyMMdd_hHHmmmsss.png' ('{0} / {1}' -f $newFiles.Count, (@($newFiles | Where-Object { $_.Name -match '^deathexit_\d{8}_h\d{2}m\d{2}s\d{2}\.png$' }).Count)) '1 / 1'
    Check-Equal '§1 보관: deathexit_* 최신 keepScreenshots(10)장만 남고 새 그림 포함' ('{0} / {1}' -f $deathFiles.Count, [bool]($newFiles.Count -eq 1)) '10 / True'
    Check-Equal '§1 보관: error_* · carddiag_* 는 그대로 (공용 풀과 분리)' ('{0} / {1}' -f @(Get-ChildItem -LiteralPath $diagRoot -Filter 'error_*.png' -File).Count, @(Get-ChildItem -LiteralPath $diagRoot -Filter 'carddiag_*.png' -File).Count) '2 / 2'
    Check-True '§1 로그: [진단] 문맥 - 화면 캡처 저장: …deathexit_….png 한 줄' (@($script:diagLogs | Where-Object { $_ -match '^\[진단\] 던전 퇴장 이벤트 정리 전 - 화면 캡처 저장: .*deathexit_\d{8}_h\d{2}m\d{2}s\d{2}\.png$' }).Count -eq 1) ($script:diagLogs -join ' | ')
    Check-Equal '§1 캡처 상태 무변화 (캡처 계층 밖 - 탐침 구실을 하지 않음)' ('{0} / {1}' -f $script:screenCaptureFailing, $script:captureFailSerial) 'False / 5'
    # 시작값을 '캡처 실패 중' 으로도 봅니다 (2026-12-08 형제 시험 점검): 위 행은 플래그 거짓에서 시작해, 이 함수가 플래그를 푸는 탐침(Test-CaptureRecovered 호출 ·
    #   거짓 대입)이 되어도 같은 'False / 5' 였음 - 핸들 0 = 0 과 같은 '시작값 = 막으려는 결과' 꼴.
    #   잡는 길 (같은 날 검토 F-1 로 고침): 이 절은 캡처 계층(Test-CaptureRecovered · Get-GameRegionCapture · Register-Capture*)을 실물로 돌리는데 가짜 형 HoneyNogiInput 에
    #   GetSystemMetrics 가 없어, 실물 탐침은 어느 갈래든(캡처 성공 → 플래그를 푼 뒤 · 검은 그림 · 캡처 예외 → 일련번호 6 뒤) 예외로 끝납니다. 함수 try 안의 탐침은
    #   함수 catch 가 받아 '저장 실패' 줄(그 밖 줄 열)로, try 앞(param 과 try 사이)의 탐침은 예외가 함수 밖으로 나와 '샘' 열로 FAIL 합니다. 행 밖으로 샌 예외는
    #   trap 이 FAIL 줄로 남기지만 본문을 거기서 끝내므로(12-08 카드 ④ - 그 전에는 trap 이 없어 §1 의 남은 행이 FAIL 줄 없이 사라졌음) 호출을 행 안의 try 로 받아 이 행에서 가릅니다.
    #   그림 1장 · 성공 줄 1 은 현행 동작 고정입니다(계약 아님 - 워커 머리 주석 · 설계는 '캡처 계층 밖 · 무변화' 만 적고, 운영 호출부는 판독 가드 뒤라 실패 중에 부르지 않음).
    #   실패 중 저장을 바꾸면 이 행도 함께 고칩니다. 하위 폴더에 저장해 위 · 아래 행의 개수 셈과 섞이지 않게 하고, 끝나면 플래그를 거짓으로 되돌립니다
    $logDir = Join-Path $diagRoot 'capturefailing'
    New-Item -ItemType Directory -Path $logDir | Out-Null
    $script:screenCaptureFailing = $true; $script:captureFailSerial = 5
    $script:diagLogs.Clear()
    $failingStartThrew = $false
    try { [void](Save-AbyssDeathExitDiagnostics -Game $fakeGame -Context '던전 퇴장 이벤트 정리 전') } catch { $failingStartThrew = $true }
    $failingStartSuccessLines = @($script:diagLogs | Where-Object { $_ -match '^\[진단\] 던전 퇴장 이벤트 정리 전 - 화면 캡처 저장: .*deathexit_\d{8}_h\d{2}m\d{2}s\d{2}\.png$' }).Count
    $failingStartState = '{0} / {1} / {2} / {3} / {4} / {5}' -f $script:screenCaptureFailing, $script:captureFailSerial, @(Get-ChildItem -LiteralPath $logDir -Filter 'deathexit_*.png' -File).Count,
      $failingStartThrew, $failingStartSuccessLines, ($script:diagLogs.Count - $failingStartSuccessLines)
    $script:screenCaptureFailing = $false
    $logDir = $diagRoot
    Check-Equal '§1 캡처 상태 무변화 - 캡처 실패 중에 시작 (플래그 / 일련번호 / 그림 / 샘 / 성공 줄 / 그 밖 줄 - 플래그를 풀지 않고 일련번호를 올리지 않음)' $failingStartState 'True / 5 / 1 / False / 1 / 0'
    [HoneyNogiInput]::RectReadable = $false
    $script:diagLogs.Clear()
    $rectOutput = @(Save-AbyssDeathExitDiagnostics -Game $fakeGame -Context '던전 퇴장 이벤트 정리 전')
    Check-Equal '§1 창 좌표 실패: 새 그림 0 · 로그 0 · 출력 0' ('{0} / {1} / {2}' -f (@(Get-ChildItem -LiteralPath $diagRoot -Filter 'deathexit_*.png' -File).Count - 10), $script:diagLogs.Count, $rectOutput.Count) '0 / 0 / 0'
    [HoneyNogiInput]::RectReadable = $true
    $logDir = Join-Path $diagRoot 'none\deeper'
    $script:diagLogs.Clear()
    $failOutput = @(Save-AbyssDeathExitDiagnostics -Game $fakeGame -Context '던전 퇴장 이벤트 정리 전')
    Check-True '§1 저장 예외: 삼키고 [진단] 던전 퇴장 진단 저장 실패 줄 · 출력 0' (($failOutput.Count -eq 0) -and (@($script:diagLogs | Where-Object { $_ -like '`[진단`] 던전 퇴장 진단 저장 실패*' }).Count -eq 1)) ($script:diagLogs -join ' | ')
    # 저장 줄은 성공에서만 (11-22 구조적 변이 보강 - 저장 줄을 저장 앞 · finally 로 옮겨 없는 그림을 가리키는 거짓 성공 줄이 나도 통과하던 틈)
    Check-Equal '§1 저장 예외: 성공(화면 캡처 저장) 줄 없음' (@($script:diagLogs | Where-Object { $_ -like '*화면 캡처 저장:*' }).Count) 0
    # 보관 설정 · 가드 경계 (11-22 변이 훑기 보강 - 위 행들은 config 없음(기본 10) · 정상 창 크기만 봐서 설정 경로 · '0 = 자동 삭제 안 함'(config.json 설명) ·
    # 최소값 · 창 크기 가드 · Game 없음 가드를 바꿔도 통과했습니다). 사례마다 새 하위 폴더(옛 그림 12장)에서 저장 한 번 → '남은 장수 / 새 그림 / 로그 줄 / 출력'.
    # $logDir · $config 는 사례 함수의 지역 변수로 두어(동적 범위로 저장 함수가 읽음) 이 스크립트의 값을 바꾸지 않습니다
    function New-DeathDiagFixture {
      param([string]$Name)
      $fixtureDir = Join-Path $diagRoot $Name
      New-Item -ItemType Directory -Path $fixtureDir | Out-Null
      for ($fixtureIndex = 0; $fixtureIndex -lt 12; $fixtureIndex++) {
        $fixturePath = Join-Path $fixtureDir ('deathexit_20261101_h00m00s{0:00}.png' -f $fixtureIndex)
        [IO.File]::WriteAllBytes($fixturePath, [byte[]](1, 2, 3))
        (Get-Item -LiteralPath $fixturePath).LastWriteTime = $oldBase.AddMinutes($fixtureIndex)
      }
      return $fixtureDir
    }
    function Invoke-DeathDiagCase {
      param([string]$Name, [string]$ConfigJson = '', [int]$Width = 1272, [int]$Height = 717, [switch]$NoGame)
      # §0 은 최상위 대입문을 기본값으로 만들려고 설정 함수를 '늘 기본값' 대역으로 덮었습니다 - 이 사례 함수 안에서만 워커 실물 셋을 지역으로 다시 정의합니다
      # (Invoke-Expression 은 지금 스코프에 정의 - 저장 함수는 동적 범위로 이 정의를 먼저 찾음)
      foreach ($configFunctionName in @('Get-ConfigValue', 'Get-ConfigInteger', 'Resolve-ConfigInteger')) { Invoke-Expression (Get-WorkerFunctionText $configFunctionName) }
      $logDir = New-DeathDiagFixture -Name $Name
      $config = $(if ($ConfigJson) { $ConfigJson | ConvertFrom-Json } else { $null })
      Set-FakeWindow -Width $Width -Height $Height
      $script:diagLogs.Clear()
      $caseGame = $(if ($NoGame) { $null } else { $fakeGame })
      $caseOutput = @(Save-AbyssDeathExitDiagnostics -Game $caseGame -Context '던전 퇴장 이벤트 정리 전')
      $caseFiles = @(Get-ChildItem -LiteralPath $logDir -Filter 'deathexit_*.png' -File)
      $caseNew = @($caseFiles | Where-Object { $_.Name -notlike 'deathexit_20261101_*' })
      return ('{0} / {1} / {2} / {3}' -f $caseFiles.Count, $caseNew.Count, $script:diagLogs.Count, $caseOutput.Count)
    }
    Check-Equal '§1 보관 설정 3: 최신 3장(새 그림 포함) · 로그 1 · 출력 0' (Invoke-DeathDiagCase -Name 'keep3' -ConfigJson '{"diagnostics":{"keepScreenshots":3}}') '3 / 1 / 1 / 0'
    Check-Equal '§1 보관 설정 1: 새 그림 1장만' (Invoke-DeathDiagCase -Name 'keep1' -ConfigJson '{"diagnostics":{"keepScreenshots":1}}') '1 / 1 / 1 / 0'
    Check-Equal '§1 보관 설정 0: 자동 삭제 안 함(옛 12 + 새 1)' (Invoke-DeathDiagCase -Name 'keep0' -ConfigJson '{"diagnostics":{"keepScreenshots":0}}') '13 / 1 / 1 / 0'
    Check-Equal '§1 보관 설정 키 없음: 기본 10장' (Invoke-DeathDiagCase -Name 'keepdefault' -ConfigJson '{"other":{"value":1}}') '10 / 1 / 1 / 0'
    Check-Equal '§1 보관 설정 1001(허용 범위 0~1000 밖): 기본 10장' (Invoke-DeathDiagCase -Name 'keep1001' -ConfigJson '{"diagnostics":{"keepScreenshots":1001}}') '10 / 1 / 1 / 0'
    Check-Equal '§1 Game 없음: 저장 0 · 로그 0 · 출력 0 (예외 줄도 없음)' (Invoke-DeathDiagCase -Name 'nogame' -NoGame) '12 / 0 / 0 / 0'
    Check-Equal '§1 창 너비 0: 저장 0 · 로그 0 · 출력 0' (Invoke-DeathDiagCase -Name 'width0' -Width 0) '12 / 0 / 0 / 0'
    Check-Equal '§1 창 높이 0: 저장 0 · 로그 0 · 출력 0' (Invoke-DeathDiagCase -Name 'height0' -Height 0) '12 / 0 / 0 / 0'
    Check-Equal '§1 창 1x1: 저장 1 · 기본 보관 10장' (Invoke-DeathDiagCase -Name 'onepixel' -Width 1 -Height 1) '10 / 1 / 1 / 0'
    # 화면 취득 인자 · 저장 그림 모서리 (11-22 등가 반박 검증 보강): 창 원점(37,11) → 그림 원점(0,0) · 그림 크기 = 창 크기. 두 모서리가 대역의 색이어야 함
    $geometryDir = Join-Path $diagRoot 'geometry'
    New-Item -ItemType Directory -Path $geometryDir | Out-Null
    $logDir = $geometryDir
    Set-FakeWindow -Width 1272 -Height 717
    [HoneyNogiInput]::WindowLeft = 37; [HoneyNogiInput]::WindowTop = 11
    $script:fakeCopyArgs = ''
    [void](Save-AbyssDeathExitDiagnostics -Game $fakeGame -Context '던전 퇴장 이벤트 정리 전')
    $geometryShot = @(Get-ChildItem -LiteralPath $geometryDir -Filter 'deathexit_*.png' -File) | Select-Object -First 1
    $cornerText = '그림 없음'
    if ($geometryShot) {
      $geometryImage = New-Object System.Drawing.Bitmap $geometryShot.FullName
      try {
        # 형식은 PNG(이름과 같음 · 무손실 · 작음) - 손실 JPEG 는 모서리 색이, 무손실 BMP 는 형식이 갈림 (11-22 구조적 변이 2차)
        $cornerText = '{0}x{1} · {2} · {3} · {4}' -f $geometryImage.Width, $geometryImage.Height, $geometryImage.GetPixel(0, 0).ToArgb(), $geometryImage.GetPixel($geometryImage.Width - 1, $geometryImage.Height - 1).ToArgb(),
          $(if ($geometryImage.RawFormat.Guid -eq [System.Drawing.Imaging.ImageFormat]::Png.Guid) { 'png' } else { 'png 아님' })
      } finally { $geometryImage.Dispose() }
    }
    Check-Equal '§1 화면 취득: 인자(개수: 창 원점 → 그림 원점 · 크기) · 그림 크기 · 두 모서리 칠해짐 · 형식' ('{0} · {1}' -f $script:fakeCopyArgs, $cornerText) ('5:37,11,0,0,1272x717 · 1272x717 · {0} · {0} · png' -f [System.Drawing.Color]::DarkSlateGray.ToArgb())
    # 창 좌표는 게임 창 핸들(MainWindowHandle)로 읽음 - 프로세스 핸들(Handle)은 HWND 가 아니라 실물에서 늘 실패(11-22 구조적 변이 2차 - 가짜 창이 핸들을 안 봐서 통과)
    Check-True '§1 창 좌표: 게임 창 핸들(MainWindowHandle)로 읽음' ([HoneyNogiInput]::LastHandle -eq $fakeGame.MainWindowHandle) ('{0} vs {1}' -f [HoneyNogiInput]::LastHandle, $fakeGame.MainWindowHandle)
    # 위 행은 실행으로 보지만 이 시험 프로세스는 창이 없어 MainWindowHandle 이 0 이라 0 = 0 비교가 됩니다 - 첫 인자를 [IntPtr]::Zero 로 바꿔도 통과
    #   (2026-12-08 형제 시험 점검 - test_unplayable_screen_stop §5 와 같은 틈). 인자 글을 정적으로도 고정합니다(실행으로 가르려면 창이 있는 다른 실제 프로세스를
    #   넘겨야 하는데 러너 환경에 그런 프로세스가 늘 있다는 보장이 없음 - 매개변수 형이 Process 라 가짜 핸들을 지어 넣을 수도 없음). 글 대조는 주석 뺀 사본 + 공백 한 칸
    $rectCalls = @($functionAsts['Save-AbyssDeathExitDiagnostics'].Body.FindAll({ param($node) ($node -is [System.Management.Automation.Language.InvokeMemberExpressionAst]) -and ($node.Member.Extent.Text -ceq 'GetWindowRect') }, $true))
    $rectArgument = '(없음)'
    if (($rectCalls.Count -eq 1) -and (@($rectCalls[0].Arguments).Count -ge 1)) { $rectArgument = ((Remove-SourceComments -Text ([string]$rectCalls[0].Arguments[0].Extent.Text)) -replace '\s+', ' ').Trim() }
    Check-Equal '§1 창 좌표 (정적): GetWindowRect 호출 1곳 | 첫 인자 글 = $Game.MainWindowHandle' ('{0}|{1}' -f $rectCalls.Count, $rectArgument) '1|$Game.MainWindowHandle'
    Set-FakeWindow -Width 1272 -Height 717
    # ── 11-22 구조적 변이 보강 (진단 함수) ──
    # 보관 정렬 키 = 마지막으로 쓴 시각 내림차순. 고정물 12장의 이름 · 크기 · 만든 시각 · 접근 시각 · 쓴 시각 차례를 서로 엇갈리게 둡니다 - 11-22 고정물은 쓴 시각 차례가
    #   이름 차례와 같아 이름 정렬로 바꿔도 같은 두 장이 남아 통과했고, 접근 시각 정렬도 가르지 못했음(2026-12-08 형제 시험 점검 - test_unplayable_screen_stop
    #   §5 와 같은 고정물). 이름의 날짜 2099 는 새 그림(오늘 날짜)보다 뒤라 이름 내림차순이면 새 그림이 지워짐.
    #   쓴 시각 분 = (5 × 번호) mod 12 → 가장 늦은 둘은 07(11분) · 02(10분), 접근 시각 분 = (7 × 번호) mod 12 → 05 · 10, 크기 · 만든 시각은 번호가 클수록 작고 이름은
    #   번호가 클수록 큼. 다른 키로 바꾸면 남는 세 장이 모두 다름: 이름 내림차순 s11 · s10 · s09(새 그림 지워짐) · 크기 s00 · s01 · s02(새 그림은 단색이라 작음) ·
    #   만든 시각 new · s00 · s01 · 접근 시각 new · s05 · s10 · 쓴 시각 오름차순 s00 · s05 · s10
    $sortDir = Join-Path $diagRoot 'sortkey'
    New-Item -ItemType Directory -Path $sortDir | Out-Null
    for ($sortIndex = 0; $sortIndex -lt 12; $sortIndex++) {
      $sortPath = Join-Path $sortDir ('deathexit_20991231_h00m00s{0:00}.png' -f $sortIndex)
      [IO.File]::WriteAllBytes($sortPath, (New-Object byte[] ((12 - $sortIndex) * 20000)))
      $sortItem = Get-Item -LiteralPath $sortPath
      $sortItem.CreationTime = $oldBase.AddMinutes(-$sortIndex)
      $sortItem.LastWriteTime = $oldBase.AddMinutes((5 * $sortIndex) % 12)
      $sortItem.LastAccessTime = $oldBase.AddMinutes((7 * $sortIndex) % 12)
    }
    $sortKept = & {
      foreach ($configFunctionName in @('Get-ConfigValue', 'Get-ConfigInteger', 'Resolve-ConfigInteger')) { Invoke-Expression (Get-WorkerFunctionText $configFunctionName) }
      $logDir = $sortDir
      $config = '{"diagnostics":{"keepScreenshots":3}}' | ConvertFrom-Json
      [void](Save-AbyssDeathExitDiagnostics -Game $fakeGame -Context '던전 퇴장 이벤트 정리 전')
      (@(Get-ChildItem -LiteralPath $sortDir -Filter 'deathexit_*.png' -File | ForEach-Object { if ($_.Name -like 'deathexit_20991231_*') { $_.Name } else { 'new' } }) | Sort-Object) -join ','
    }
    # 표시는 이름 정렬이라 'new' 가 'deathexit_…' 보다 뒤 (d < n)
    Check-Equal '§1 보관 정렬 키: 마지막 쓴 시각 내림차순 (이름 · 크기 · 만든 시각 · 접근 시각 · 오름차순 아님)' $sortKept 'deathexit_20991231_h00m00s02.png,deathexit_20991231_h00m00s07.png,new'
    # 지울 옛 그림 하나가 잠겨 있어도(이미지 뷰어 · 미리보기) 저장 성공 줄 그대로 · 실패 줄 없음 · 나머지는 지움 - 워커 첫 줄의 오류 기본값 'Stop' 아래에서
    #   지우기 줄이 스스로 -ErrorAction SilentlyContinue 를 둔다(그 인자를 지우면 잠김 하나가 함수 catch 로 가 실패 줄 - 테스트 기본값 Continue 로는 안 보이던 틈)
    $lockResult = & {
      $ErrorActionPreference = 'Stop'
      $logDir = Join-Path $diagRoot 'locked'
      New-Item -ItemType Directory -Path $logDir | Out-Null
      for ($lockIndex = 0; $lockIndex -lt 12; $lockIndex++) {
        $lockPath = Join-Path $logDir ('deathexit_20261101_h00m00s{0:00}.png' -f $lockIndex)
        [IO.File]::WriteAllBytes($lockPath, [byte[]](1, 2, 3))
        (Get-Item -LiteralPath $lockPath).LastWriteTime = $oldBase.AddMinutes($lockIndex)
      }
      $lockedPath = Join-Path $logDir 'deathexit_20261101_h00m00s00.png'
      $lockStream = [IO.File]::Open($lockedPath, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
      try {
        $script:diagLogs.Clear()
        [void](Save-AbyssDeathExitDiagnostics -Game $fakeGame -Context '던전 퇴장 이벤트 정리 전')
      } finally { $lockStream.Dispose() }
      '{0} / {1} / {2} / {3}' -f @(Get-ChildItem -LiteralPath $logDir -Filter 'deathexit_*.png' -File).Count, [bool](Test-Path -LiteralPath $lockedPath),
        @($script:diagLogs | Where-Object { $_ -like '*화면 캡처 저장:*' }).Count, @($script:diagLogs | Where-Object { $_ -like '*저장 실패*' }).Count
    }
    Check-Equal '§1 지우기 실패(잠긴 옛 그림) · 오류 기본값 Stop: 남은 장수 · 잠긴 그림 남음 · 성공 줄 · 실패 줄' $lockResult '11 / True / 1 / 0'
    # 이름의 시각은 24시간제(같은 Log 폴더의 error_* · run 로그와 맞춤) - 오후 19:04:05 를 돌려주는 Get-Date 대역으로 이름을 대조(이름 정규식은 두 자리만 봐서 12시간제로 바꿔도 통과했음)
    #   오전 06:04:05 도 함께 - 이 게이트의 주 시각(06시 리셋 직후)이고, 시 0 채움을 지운 변이(h6)는 오후 시각으로는 안 보임 (11-22 구조적 변이 2차)
    $stampNames = foreach ($stampTime in @('2026-11-22T19:04:05', '2026-11-22T06:04:05')) {
      & {
        $fixedStamp = [datetime]$stampTime
        function Get-Date { param([string]$Format) if ($Format) { return $fixedStamp.ToString($Format) } return $fixedStamp }
        $logDir = Join-Path $diagRoot ('stamp_' + $fixedStamp.ToString('HHmmss'))
        New-Item -ItemType Directory -Path $logDir | Out-Null
        [void](Save-AbyssDeathExitDiagnostics -Game $fakeGame -Context '던전 퇴장 이벤트 정리 전')
        (@(Get-ChildItem -LiteralPath $logDir -Filter 'deathexit_*.png' -File) | ForEach-Object { $_.Name }) -join ','
      }
    }
    Check-Equal '§1 이름 시각: 24시간제 · 두 자리 (19:04:05 → h19m04s05 · 06:04:05 → h06m04s05)' ($stampNames -join ' | ') 'deathexit_20261122_h19m04s05.png | deathexit_20261122_h06m04s05.png'
    # 저장이 실패하면 보관 정리도 하지 않음(정리는 저장 성공 뒤 - 새 그림 없이 옛 그림만 줄이지 않게). 저장 대상 이름의 폴더를 미리 두어 저장만 실패시킴
    #   (11-22 구조적 변이 2차: 정리를 try 밖으로 옮겨도 옛 '저장 예외' 행은 폴더가 없어 정리할 것이 없었음)
    $saveFailResult = & {
      $fixedStamp = [datetime]'2026-11-22T06:04:05'
      function Get-Date { param([string]$Format) if ($Format) { return $fixedStamp.ToString($Format) } return $fixedStamp }
      $logDir = Join-Path $diagRoot 'savefail'
      New-Item -ItemType Directory -Path $logDir | Out-Null
      for ($failIndex = 0; $failIndex -lt 12; $failIndex++) {
        $failPath = Join-Path $logDir ('deathexit_20261101_h00m00s{0:00}.png' -f $failIndex)
        [IO.File]::WriteAllBytes($failPath, [byte[]](1, 2, 3))
        (Get-Item -LiteralPath $failPath).LastWriteTime = $oldBase.AddMinutes($failIndex)
      }
      New-Item -ItemType Directory -Path (Join-Path $logDir 'deathexit_20261122_h06m04s05.png') | Out-Null
      $script:diagLogs.Clear()
      $saveFailOutput = @(Save-AbyssDeathExitDiagnostics -Game $fakeGame -Context '던전 퇴장 이벤트 정리 전')
      '{0} / {1} / {2} / {3}' -f @(Get-ChildItem -LiteralPath $logDir -Filter 'deathexit_*.png' -File).Count, @($script:diagLogs | Where-Object { $_ -like '*화면 캡처 저장:*' }).Count,
        @($script:diagLogs | Where-Object { $_ -like '*저장 실패*' }).Count, $saveFailOutput.Count
    }
    Check-Equal '§1 저장 실패(대상 이름이 폴더) · 옛 그림 12: 남은 장수(정리 안 함) · 성공 줄 · 실패 줄 · 출력' $saveFailResult '12 / 0 / 1 / 0'
  } finally {
    Remove-Item -LiteralPath $diagRoot -Recurse -Force -ErrorAction SilentlyContinue
  }
}

# ── §1b 퇴장 대기 하단 판정 (사망퇴장_파티클리어 설계 v1 2.1 · 6.1 - 2026-12-05) ──
# 퇴장 대기(Invoke-AbyssDeathExit)가 HUD 없는 회전마다 하단(clearAndExitText · 배율 3 · 한국어)을 한 번 더 읽어 가르는 순수 판정입니다:
#   'reward' = 보상 서명(재터치 하단 종류 reward - 어비스 3버튼 보상 · '나가기 · 다시 하기' 2버튼 결과 화면) / 'clear' = 클리어 문구 엄격(종류 prompt + 단계 strong) / 그 밖 'none'(약한 문구 · 문구 아님 · 파티원 두 버튼 보상(나가기 · 파티장 선택 대기) · 취소 · 안내 · 빈 글).
# 판독문은 실측(그림 재생 12-04 · 클리어 문구 진리표 자료 · test_abyss_clear_retouch · 12-05 실로그 대조 - 보관 오류 세트의 하단 진단 줄 · 재입장 대기 분류 집계의 마지막 하단) 그대로이고 무리별로 어긋난 이름만 출력합니다(판독문은 출력하지 않음).
# 전제 행은 기대값이 기존 두 판정(Get-AbyssClearRetouchBottomKind · Get-AbyssClearPromptTextLevel)의 합성과 같은지 봅니다 - 새 함수 없이 돌아 고치기 전에도 통과합니다
$deathExitBottomJudgeRows = @(
  # 클리어 문구 엄격 → clear (11-26 17:04 사고 그림 I5 · 클리어 화면 재생 S2 · S5 ~ S10 · 클리어 문구 진리표 07-16 ~ 08-13 · 띄어 쓴 문구 · 12-04 진단 줄(던전 · 창 848x478) · 11-30 재입장 대기 집계 줄)
  @{ G = 'clear'; N = 'I5'; T = '화면을터치희뵈주I요'; E = 'clear' }
  @{ G = 'clear'; N = 'S2·S10'; T = '화면을터치해주세요'; E = 'clear' }
  @{ G = 'clear'; N = 'S5'; T = '4화면을터치해주세요'; E = 'clear' }
  @{ G = 'clear'; N = 'S6'; T = '화면을터치*까주세요'; E = 'clear' }
  @{ G = 'clear'; N = 'S7'; T = '화면을터치6테16'; E = 'clear' }
  @{ G = 'clear'; N = 'S8'; T = '화면을터치행주세요'; E = 'clear' }
  @{ G = 'clear'; N = 'S9'; T = '화면을터치6H주세요'; E = 'clear' }
  @{ G = 'clear'; N = '07-16'; T = '화면을터夫6주'; E = 'clear' }
  @{ G = 'clear'; N = '07-18'; T = '화면을치해주세요'; E = 'clear' }
  @{ G = 'clear'; N = '08-13 s3'; T = '화D을1치ö주세요'; E = 'clear' }
  @{ G = 'clear'; N = '08-13 s2'; T = '호을4치6주세요'; E = 'clear' }
  @{ G = 'clear'; N = '08-13 s4'; T = '호十D을터치ö주세요'; E = 'clear' }
  @{ G = 'clear'; N = '07-17'; T = '화n을터치해주l요'; E = 'clear' }
  @{ G = 'clear'; N = '띄어 씀'; T = '화면을 터치해 주세요'; E = 'clear' }
  @{ G = 'clear'; N = '12-04 진단'; T = '화면을 터치6H주 요'; E = 'clear' }
  @{ G = 'clear'; N = '11-30 재입장 대기'; T = '화면을터치해주서II요'; E = 'clear' }
  # 보상 서명 → reward (어비스 3버튼 보상 - 11-26 09:29 사고 그림 I2 · I3 · 보상 재생 W1 ~ W4 / '나가기 · 다시 하기' 2버튼 결과 화면 - 09-11 심층 진단 줄: 어비스 퇴장 대기에는 없는 화면이지만 서명이 다시 하기 짝만으로 참)
  @{ G = 'reward'; N = 'I2·I3·W4'; T = '아이템을누르면상세정보를볼수있습니다SC나가기Space다셔하기다른던전가기'; E = 'reward' }
  @{ G = 'reward'; N = 'W1'; T = '아이템을누르면상세정보를수있습니다나가기Space다세하기다른던전가기'; E = 'reward' }
  @{ G = 'reward'; N = 'W2'; T = '아이템을누르면상세정보테볼수있습니다나가기Space다세하기다른던전가기'; E = 'reward' }
  @{ G = 'reward'; N = 'W3'; T = '아이템을누르면상세정보를볼수있습니다iC나가기Space다시하기다른던전가기'; E = 'reward' }
  @{ G = 'reward'; N = '심층 2버튼 다세'; T = '아이템을 누르면 상세 정보를 目 수 있습니다 나가기 다세 하기'; E = 'reward' }
  @{ G = 'reward'; N = '심층 2버튼 다셔'; T = '아이템을 누르면 상세 정보를 目 수 있습니다 나가기 다셔 하기'; E = 'reward' }
  # 섞인 글(합성 - 하단 종류 판정의 차례 고정: 보상 서명이 정지 낱말 '나가기'(exit)보다 먼저 · 클리어는 종류 prompt 일 때만 - '나가기' · 취소 · 안내 낱말이 섞인 클리어 문구는 none. 보상 서명이 든 글은 '나가기' 가 있어 클리어 문구 단계가 늘 none 이라, 래퍼의 reward · clear 두 if 차례는 결과를 바꾸지 않음 - 설계 6.5 행동 등가)
  @{ G = 'mixed'; N = 'mixR'; T = '화면을터치해주세요나가기Space다시하기'; E = 'reward' }
  @{ G = 'mixed'; N = 'mixX'; T = '화면을터치해주세요나가기'; E = 'none' }
  @{ G = 'mixed'; N = 'mixC'; T = '화면을터치해주세요취소'; E = 'none' }
  @{ G = 'mixed'; N = 'mixG'; T = '화면을터치해주세요아이템을누르면'; E = 'none' }
  # none - 약한 문구(I1 11-26 09:28:42 · S4 · 클리어 문구 진리표 07-19 · 재터치 약한 행)
  @{ G = 'none'; N = 'I1'; T = '화면百터치6까주세요'; E = 'none' }
  @{ G = 'none'; N = 'S4'; T = '화면으터치해주세요'; E = 'none' }
  @{ G = 'none'; N = '07-19a'; T = '면百치해'; E = 'none' }
  @{ G = 'none'; N = '07-19b'; T = '화면치6H天서j“'; E = 'none' }
  @{ G = 'none'; N = '재터치 약함 1'; T = '화면 터치6H 주세요'; E = 'none' }
  @{ G = 'none'; N = '재터치 약함 2'; T = '화면을 E!:치oH 주세°'; E = 'none' }
  @{ G = 'none'; N = '재터치 약함 3'; T = '화면으 터치해 주세요'; E = 'none' }
  # none - 문구 아님(깨진 클리어 화면 I6 · S1 · S3 · 11-26 17:04 판독 · 12-02 진단 줄(던전 · 창 852x480)) · 경계(버튼 전 보상 프레임 B2) · 빈 글
  @{ G = 'none'; N = 'I6'; T = '아면을터치뻐주ÅI요'; E = 'none' }
  @{ G = 'none'; N = 'S1'; T = '十면을터치咽八lO'; E = 'none' }
  @{ G = 'none'; N = 'S3'; T = '화면을X해주'; E = 'none' }
  @{ G = 'none'; N = '17:04 판독'; T = '아면들 터치회주 l요'; E = 'none' }
  @{ G = 'none'; N = '12-02 진단'; T = '화면 터자6H 주세요'; E = 'none' }
  @{ G = 'none'; N = 'B2'; T = '0℃I념:그누르련상)`세점보그수있습니다十르디저'; E = 'none' }
  @{ G = 'none'; N = '빈 글'; T = ''; E = 'none' }
  # none - 파티원 두 버튼 보상 · 입장 대기 · 재매칭(종류 exit) · '사제' 단독 · 취소 · 안내(test_abyss_clear_retouch 실측 판독) · 퇴장 팝업(09-25 실기2 · 3 진단 줄 - 팝업 제목을 못 읽은 회전은 퇴장 대기가 그 하단을 읽음 · 그때는 제목 영역이 좁아 퇴장 대기 내내 못 읽음)
  @{ G = 'none'; N = '파티원 보상'; T = '아이템을누르면상세정보를수있습니다나가기파티장선택대기'; E = 'none' }
  @{ G = 'none'; N = '입장 대기'; T = '아이템을누르면상세정보를수있습니다나가기입장대기중'; E = 'none' }
  @{ G = 'none'; N = '재매칭'; T = '사제아이템을누르면상세정보를7나가기'; E = 'none' }
  @{ G = 'none'; N = '퇴장 팝업'; T = '㉬ 취소 Space 나가기'; E = 'none' }
  @{ G = 'none'; N = '사제'; T = '사제'; E = 'none' }
  @{ G = 'none'; N = '취소 1'; T = '㉬취소Space도전하기'; E = 'none' }
  @{ G = 'none'; N = '취소 2'; T = '㉬취소Space전하기'; E = 'none' }
  @{ G = 'none'; N = '취소 3'; T = 'Space취소확인'; E = 'none' }
  @{ G = 'none'; N = '안내 아이템'; T = '아이템을누르면상)`引정보를수있습니다Space확인'; E = 'none' }
  @{ G = 'none'; N = '안내 퀘스트'; T = '아이템을누르면상세정보테볼수있습니다확인'; E = 'none' }
)
# 전제: 기대값 = 기존 두 판정의 합성(종류 reward → reward / 종류 prompt + 단계 strong → clear / 그 밖 none) - 고치기 전에도 통과
$bottomJudgePremiseBad = @(foreach ($judgeRow in $deathExitBottomJudgeRows) {
    $premiseKind = [string](Get-AbyssClearRetouchBottomKind -Text $judgeRow.T)
    $premiseLevel = [string](Get-AbyssClearPromptTextLevel -Text $judgeRow.T)
    $premiseNew = $(if ($premiseKind -eq 'reward') { 'reward' } elseif (($premiseKind -eq 'prompt') -and ($premiseLevel -eq 'strong')) { 'clear' } else { 'none' })
    if ($premiseNew -cne [string]$judgeRow.E) { '{0}({1}/{2})' -f $judgeRow.N, $premiseKind, $premiseLevel }
  })
Check-Equal ('§1b 전제: 기대값 = 기존 두 판정(종류 · 단계)의 합성 - {0}행 어긋난 이름' -f $deathExitBottomJudgeRows.Count) ($bottomJudgePremiseBad -join ', ') ''
if (-not $functionAsts.ContainsKey('Get-AbyssDeathExitClearKind')) {
  'FAIL §1b 하단 판정: 워커에 Get-AbyssDeathExitClearKind 가 없습니다 (사망퇴장_파티클리어 설계 v1 2.1)'; $fails++
} else {
  foreach ($judgeGroup in @('clear', 'reward', 'mixed', 'none')) {
    $judgeGroupRows = @($deathExitBottomJudgeRows | Where-Object { $_.G -eq $judgeGroup })
    $judgeGroupBad = @(foreach ($judgeRow in $judgeGroupRows) {
        $judged = 'threw'
        try { $judged = [string](Get-AbyssDeathExitClearKind -Text $judgeRow.T) } catch { $judged = 'threw' }
        if ($judged -cne [string]$judgeRow.E) { '{0}={1}' -f $judgeRow.N, $judged }
      })
    Check-Equal ('§1b 하단 판정 {0} 무리 {1}행: 어긋난 이름' -f $judgeGroup, $judgeGroupRows.Count) ($judgeGroupBad -join ', ') ''
  }
  # $null(판독 실패 회전은 가드가 먼저 끊지만 판정 자체도 none)
  $nullJudged = 'threw'
  try { $nullJudged = [string](Get-AbyssDeathExitClearKind -Text $null) } catch { $nullJudged = 'threw' }
  Check-Equal '§1b 하단 판정 $null: none' $nullJudged 'none'
}

# ── §2 그림 재생 (개발 PC - 워커 판독 경로 그대로, 캡처의 화면 취득 한 줄만 그림 복사) ──
# 사망 퇴장의 판독 순서(팝업 제목 → 사망 → HUD → 추적기)로 분류하고, 이벤트 정리 실물을 첫 입력에서 멈추거나(첫 입력 모드) 20시도 끝까지(전체 모드) 돌립니다.
# 이 행들은 '이 화면 = 알 수 없음 / 정리가 이렇게 반응' 이라는 전제 재현입니다(고치기 전에도 통과) - 행동 근거는 §3 D2 를 옛 함수로 돌린 결과(설계 5.5)
$imageRoot = Join-Path $projectRoot '던전이미지'
$replayRows = @(
  @{ Id = 'R1'; Rel = '사망부활\20261117_v2112_사망퇴장대기_NPC도입대화_90초초과_코드1\error_20261117_h07m04s08.png'; Class = 'unknown'; Hud = $false; Loc = 'no-hud'; First = 'center'; Bubble = $true; Note = '07:04 NPC 인사 1272 (사고 그림)' }
  @{ Id = 'R2'; Rel = '공통\20261029_이멘마하도착_NPC인사_출석완료_관측기\cap_091549_573_00004_dialog.png'; Class = 'unknown'; Hud = $false; Loc = 'no-hud'; First = 'center'; Bubble = $true; Note = '10-29 NPC 인사 1914' }
  @{ Id = 'R3'; Rel = '공통\20261029_이멘마하도착_NPC인사_출석완료_관측기\cap_091555_657_00005_dialog.png'; Class = 'unknown'; Hud = $false; Loc = 'no-hud'; First = 'space'; Bubble = $false; Note = '10-29 출석 완료 1914 (지원 → Space)' }
  @{ Id = 'R4'; Rel = '어비스\20260925_사망화면_던전퇴장_수동조작_흐름\02_나가기뒤_로딩_이멘마하.png'; Class = 'unknown'; Hud = $false; Loc = 'no-hud'; First = 'center'; Bubble = $false; Note = '09-25 나가기 뒤 로딩 1272' }
  @{ Id = 'R5'; Rel = '공통\20261029_이멘마하도착_NPC인사_출석완료_관측기\cap_091545_205_00003_space.png'; Class = 'unknown'; Hud = $false; Loc = 'no-hud'; First = 'center'; Bubble = $false; Note = '10-29 로딩 1914' }
  @{ Id = 'R6'; Rel = '공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260903_h06m09s05.png'; Class = 'unknown'; Hud = $false; Loc = 'no-hud'; First = 'center'; Bubble = $false; Full = '5/15/0'; Note = '09-03 서버 끊김 모달 1272 (20시도: 중앙 5 + X 15 - 09-03 실측과 같음)' }
  @{ Id = 'R7'; Rel = '어비스\20260925_사망화면_던전퇴장_수동조작_흐름\01_사망화면_문아이콘클릭_퇴장확인팝업_취소ESC_나가기Space.png'; Class = 'popup'; Hud = $false; Loc = '-'; First = 'center'; Bubble = $false; Full = '5/15/0'; Note = '09-25 퇴장 팝업 1272 (HUD 판독 거짓 - 보호는 분류)' }
  @{ Id = 'R8'; Rel = '어비스\20260925_사망화면_던전퇴장_수동조작_흐름\cap_191835_554_1272x717.png'; Class = 'popup'; Hud = $false; Loc = '-'; First = 'center'; Bubble = $false; Note = '09-25 퇴장 팝업 프레임 1272' }
  @{ Id = 'R9'; Rel = '사망부활\1_제한형_개인_남은부활3-3_여신상+여기서.png'; Class = 'death'; Hud = $true; Loc = '-'; First = 'none'; Bubble = $null; Note = '개인 사망 1315' }
  @{ Id = 'R10'; Rel = '어비스\20260925_사망화면_던전퇴장_수동조작_흐름\cap_191819_899_1272x717.png'; Class = 'death'; Hud = $true; Loc = '-'; First = 'none'; Bubble = $null; Note = '개인 사망 1272' }
  @{ Id = 'R11'; Rel = '사망부활\6_전멸_여신상버튼.png'; Class = 'death'; Hud = $true; Loc = '-'; First = 'none'; Bubble = $null; Note = '전멸 여신상 1315' }
  @{ Id = 'R12'; Rel = '사망부활\7_전멸_캠프파이어버튼.png'; Class = 'death'; Hud = $true; Loc = '-'; First = 'none'; Bubble = $null; Note = '전멸 캠프파이어 1315' }
  @{ Id = 'R13'; Rel = '어비스\20260925_사망화면_던전퇴장_수동조작_흐름\03_필드_이멘마하_HUD_추적기주간목표.png'; Class = 'field'; Hud = $true; Loc = 'field-candidate'; First = 'none'; Bubble = $null; Note = '필드 1272' }
  @{ Id = 'R14'; Rel = '어비스\20260925_사망화면_던전퇴장_수동조작_흐름\cap_191844_836_1272x717.png'; Class = 'field'; Hud = $true; Loc = 'field-candidate'; First = 'none'; Bubble = $null; Note = '필드 프레임 1272' }
  # 12-04 분류기 C 단계 6: 11-28 06시 실기의 'left'(06:03:06) 를 세운 두 표본 창의 필드 프레임 두 장 - 이벤트 정리(06:02:51 ~)가 06:03:05 에 돌아온 뒤의 첫 판독
  #   (06:03:05 대 → R15 05.6)과 다음 회전의 판독(06:03:06 대 → R16 06.4)이 'left' 의 두 표본입니다(로그가 초 단위라 각 창 안의 프레임 하나씩). HUD 가 처음 보인
  #   06:03:03.9 부터 07.6 까지 프레임이 모두 필드 후보이고 앞 06:03:03.1 · .5 는 HUD 없음(같은 측정 12-04 - 앞서 R15 로 둔 04.4 는 정리 도중이라 표본 창 밖이었음).
  #   새 'left' 조건(필드 모양 2연속 + 두 표본 필드 후보)이 이 실기 판에서도 섰을 것이라는 재생 근거
  @{ Id = 'R15'; Rel = '사망부활\20261128_v2113_사망퇴장NPC_실기\frames\cap_060305_581_1272x717.png'; Class = 'field'; Hud = $true; Loc = 'field-candidate'; First = 'none'; Bubble = $null; Note = '11-28 left 첫 표본 창 필드 1272 (06:03:05.6)' }
  @{ Id = 'R16'; Rel = '사망부활\20261128_v2113_사망퇴장NPC_실기\frames\cap_060306_393_1272x717.png'; Class = 'field'; Hud = $true; Loc = 'field-candidate'; First = 'none'; Bubble = $null; Note = '11-28 left 둘째 표본 창 필드 1272 (06:03:06.4)' }
)
# 12-05 사망퇴장_파티클리어 §2b: 퇴장 대기 하단 판정 그림 - 사고 그림 I(11-26 09:28 · 17:02 - 1914 150%) · 클리어 화면 S(재터치 시험 P7 · P1) · 3버튼 보상 W(재터치 시험 P4) ·
#   경계 B(버튼 전 보상 프레임 - 재터치 시험 P6). Premise = 기존 두 판정의 종류/단계(고치기 전에도 같음), New = 새 판정
#   (재생 자료 .claude\설계\사망퇴장_파티클리어\그림재생_20261204\ - 판독문은 그 재생결과에 있고 여기서는 출력하지 않음)
$bottomIncidentDir = '사망부활\20261126_v2113_물약구매팝업_가루부족오판_사망퇴장_파티클리어겹침'
$bottomRetouchFrames = '어비스\20261121_v2113_클리어화면재터치_실기\frames'
$bottomReplayRows = @(
  @{ Id = 'I1'; Rel = "$bottomIncidentDir\deathexit_20261126_h09m28s42.png"; Premise = 'prompt/weak'; New = 'none'; Note = '11-26 09:28:42 정리 직전 클리어 화면(약한 판독) 1914' }
  @{ Id = 'I2'; Rel = "$bottomIncidentDir\error_20261126_h09m29s45.png"; Premise = 'reward/none'; New = 'reward'; Note = '11-26 09:29:45 마감 진단 3버튼 보상 1914' }
  @{ Id = 'I3'; Rel = "$bottomIncidentDir\error_20261126_h09m29s46.png"; Premise = 'reward/none'; New = 'reward'; Note = '11-26 09:29:46 마감 오류 세트 3버튼 보상 1914' }
  @{ Id = 'I5'; Rel = "$bottomIncidentDir\error_20261126_h17m04s21.png"; Premise = 'prompt/strong'; New = 'clear'; Note = '11-26 17:04:21 마감 오류 세트 클리어 화면 1914' }
  @{ Id = 'I6'; Rel = "$bottomIncidentDir\clear_still_20261126_h17m12s24.png"; Premise = 'none/none'; New = 'none'; Note = '11-26 17:12:24 클리어 화면 그대로(문구 깨짐) 1914' }
  @{ Id = 'S1'; Rel = '어비스\20261118_v2112_클리어화면터치_재터치판정실패_35초초과_코드1\Log_사본\error_20261118_h05m27s23.png'; Premise = 'none/none'; New = 'none'; Note = '11-18 클리어 화면(문구 깨짐) 1272' }
  @{ Id = 'S2'; Rel = '어비스\20261116_v2112_재입장대기300초_새판클리어화면_정지\error_20261116_h14m19s04_정지순간_새판클리어화면.png'; Premise = 'prompt/strong'; New = 'clear'; Note = '11-16 새 판 클리어 화면 1276' }
  @{ Id = 'S3'; Rel = '어비스\20260920_어비스_던전안_선택화면오판_회차오종료_다음회차오류\error_20260920_h23m25s38_클리어S화면_화면을터치.png'; Premise = 'none/none'; New = 'none'; Note = '09-20 클리어 화면(문구 깨짐) 1272' }
  @{ Id = 'S4'; Rel = '어비스\20261001_⑥e_실기\frames\cap_105817_679_1908x1076.png'; Premise = 'prompt/weak'; New = 'none'; Note = '10-01 클리어 화면(약한 판독) 1908' }
  @{ Id = 'S5'; Rel = "$bottomRetouchFrames\cap_184509_337_1272x717.png"; Premise = 'prompt/strong'; New = 'clear'; Note = '11-21 실기 클리어 화면 1272 (18:45)' }
  @{ Id = 'S6'; Rel = "$bottomRetouchFrames\cap_190646_836_1272x717.png"; Premise = 'prompt/strong'; New = 'clear'; Note = '11-21 실기 클리어 화면 1272 (19:06)' }
  @{ Id = 'S7'; Rel = "$bottomRetouchFrames\cap_193603_992_1272x717.png"; Premise = 'prompt/strong'; New = 'clear'; Note = '11-21 실기 클리어 화면 1272 (19:36)' }
  @{ Id = 'S8'; Rel = "$bottomRetouchFrames\cap_195513_400_1272x717.png"; Premise = 'prompt/strong'; New = 'clear'; Note = '11-21 실기 클리어 화면 1272 (19:55)' }
  @{ Id = 'S9'; Rel = "$bottomRetouchFrames\cap_235634_680_1272x717.png"; Premise = 'prompt/strong'; New = 'clear'; Note = '11-21 실기 클리어 화면 1272 (23:56)' }
  @{ Id = 'S10'; Rel = "$bottomRetouchFrames\cap_013133_626_1908x1076.png"; Premise = 'prompt/strong'; New = 'clear'; Note = '11-21 실기 클리어 화면 1908 (01:31)' }
  @{ Id = 'W1'; Rel = '어비스\20260918_다시하기_00_보상화면_3버튼_1272x717.png'; Premise = 'reward/none'; New = 'reward'; Note = '09-18 3버튼 보상 1272' }
  @{ Id = 'W2'; Rel = '어비스\20260918_보상화면_3버튼_나가기_다시하기_다른던전가기_1270x702.png'; Premise = 'reward/none'; New = 'reward'; Note = '09-18 3버튼 보상 1270' }
  @{ Id = 'W3'; Rel = '어비스\20261008_메뉴아이콘_실기3_콘솔전환\frames\cap_090150_009_1908x1076.png'; Premise = 'reward/none'; New = 'reward'; Note = '10-08 3버튼 보상 1908' }
  @{ Id = 'W4'; Rel = '어비스\20261001_⑥e_실기\frames2\cap_132837_833_1908x1076.png'; Premise = 'reward/none'; New = 'reward'; Note = '10-01 3버튼 보상 1908' }
  @{ Id = 'B1'; Rel = '어비스\20261024_관측0_다시하기\frames\cap_131831_922_1272x717.png'; Premise = 'none/none'; New = 'none'; Note = '10-24 버튼 전 보상 프레임 1272' }
  @{ Id = 'B2'; Rel = '어비스\20261024_관측0_다시하기\frames\cap_131834_327_1272x717.png'; Premise = 'none/none'; New = 'none'; Note = '10-24 버튼 전 보상 프레임(깨진 안내 글) 1272' }
  @{ Id = 'B3'; Rel = '어비스\20261001_⑥e_실기\frames\cap_110235_740_1908x1076.png'; Premise = 'none/none'; New = 'none'; Note = '10-01 버튼 전 보상 프레임 1908' }
  @{ Id = 'B4'; Rel = "$bottomRetouchFrames\cap_013136_062_1908x1076.png"; Premise = 'none/none'; New = 'none'; Note = '11-21 실기 버튼 전 보상 프레임 1908 (01:31)' }
)
if ($SkipReplay) {
  'SKIP §2 그림 재생: -SkipReplay'
} elseif (-not (Test-Path -LiteralPath $imageRoot)) {
  "SKIP §2 그림 재생: 던전이미지 폴더가 없어 건너뜁니다 (로컬 전용 - 개발 PC 외): $imageRoot"
} else {
  # 루트가 있는데 목록 그림이 없으면 SKIP 이 아니라 FAIL - 파일 이동이 핵심 재현을 조용히 끄지 않게(러너 머리 2026-10-07 SKIP 규칙)
  foreach ($listedRow in $replayRows) {
    if (-not (Test-Path -LiteralPath (Join-Path $imageRoot $listedRow.Rel))) { "FAIL §2 목록 그림 없음 ($($listedRow.Id)): 던전이미지\$($listedRow.Rel)"; $fails++ }
  }
  foreach ($listedRow in $bottomReplayRows) {
    if (-not (Test-Path -LiteralPath (Join-Path $imageRoot $listedRow.Rel))) { "FAIL §2b 목록 그림 없음 ($($listedRow.Id)): 던전이미지\$($listedRow.Rel)"; $fails++ }
  }
  $ocrUnavailable = ''
  try {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    [Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
    [Windows.Graphics.Imaging.BitmapPixelFormat, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
    [Windows.Globalization.Language, Windows.Globalization, ContentType=WindowsRuntime] | Out-Null
    [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null
    $asTaskMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 } | Select-Object -First 1
    $ocrKoreanEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('ko')))
    $ocrEnglishEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('en-US')))
  } catch { $ocrUnavailable = $_.Exception.Message }
  if ((-not $ocrKoreanEngine) -or (-not $ocrEnglishEngine)) {
    "SKIP §2 그림 재생: ko · en-US OCR 엔진을 만들 수 없어 건너뜁니다 (언어 팩 없음) $ocrUnavailable"
  } else {
    $captureSource = Get-WorkerFunctionText 'Get-GameRegionCapture'
    $screenCopyLine = '$sourceGraphics.CopyFromScreen($cropLeft, $cropTop, 0, 0, $sourceCapture.Size)'
    Check-Equal '§2 재생 전제: 워커 캡처 본문의 화면 취득 줄 1곳 (그 줄만 그림 복사로 바꿈)' ([regex]::Matches($captureSource, [regex]::Escape($screenCopyLine))).Count 1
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
    function Register-CaptureFailure { param($GameWindowIssue) $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true }
    $script:replayInputs = New-Object System.Collections.Generic.List[string]
    $script:replayStopAtFirst = $true
    function Write-RunLog { param([string]$Message) }
    function Write-LifeDiagnostics { param([System.Diagnostics.Process]$Game, [string]$Context, [switch]$CaptureOnly, [switch]$WithLogCopy) }
    function Test-UserRecentlyActive { param([int]$IdleMs = 2500) return $false }
    function Wait-UserYieldEnd { param([System.Diagnostics.Process]$Game, [string]$Context = '자동화') }
    function Test-SafeStopDuringCaptureFail { }
    function Start-Sleep { param([int]$Seconds = 0, [int]$Milliseconds = 0) }
    function Focus-Game { param([System.Diagnostics.Process]$Game) }
    function Move-CursorOutsideGame { param($Game) }
    function Test-CursorOverGame { param($Game) return $false }
    function Wait-GameUncoveredForRead { param($Game) return $false }   # 여기서는 안 가려진 게임만 - 가려진 때는 test_cover_read_entry
    function Click-ScreenPoint {
      param([int]$X, [int]$Y)
      $referenceX = [int][Math]::Round($X * $referenceWidth / [HoneyNogiInput]::WindowWidth)
      $referenceY = [int][Math]::Round($Y * $referenceHeight / [HoneyNogiInput]::WindowHeight)
      $script:replayInputs.Add(('click:{0},{1}' -f $referenceX, $referenceY))
      $script:lastClickPerformed = $true; $script:lastClickSkipReason = ''
      if ($script:replayStopAtFirst) { throw '__FIRST_INPUT__' }
    }
    function Press-KeyOnce { param([byte]$VirtualKey) $script:replayInputs.Add(('key:{0}' -f $VirtualKey)); if ($script:replayStopAtFirst) { throw '__FIRST_INPUT__' } }
    function Click-NoticeBoardClose { param($Game) $script:replayInputs.Add('notice-close'); $script:lastClickPerformed = $true; if ($script:replayStopAtFirst) { throw '__FIRST_INPUT__' } }
    $centerText = 'click:{0},{1}' -f $ptClearCenter[0], $ptClearCenter[1]
    $xCandidateTexts = @('click:1229,67', 'click:1090,137', 'click:959,180')
    foreach ($replayRow in $replayRows) {
      $replayPath = Join-Path $imageRoot $replayRow.Rel
      if (-not (Test-Path -LiteralPath $replayPath)) { continue }
      if ($script:replayWindow) { $script:replayWindow.Dispose() }
      $script:replayWindow = New-Object System.Drawing.Bitmap($replayPath)
      Set-FakeWindow -Width $script:replayWindow.Width -Height $script:replayWindow.Height
      $script:screenCaptureFailing = $false
      $script:lastQuestTrackerText = ''   # 12-04 단계 6 - 앞 그림의 추적기 판독문이 이 그림의 위치 표본에 새지 않게
      # ① 사망 퇴장 판독 순서
      $popupTitleText = Get-GameRegionOcrText -Game $fakeGame -ReferenceX $rgAbyssExitPopupTitle[0] -ReferenceY $rgAbyssExitPopupTitle[1] `
        -RegionWidth $rgAbyssExitPopupTitle[2] -RegionHeight $rgAbyssExitPopupTitle[3] -Scale 3 -Engine $ocrKoreanEngine
      $isPopup = Test-AbyssExitPopupText -Text $popupTitleText
      $deathInfo = Get-DeathScreenInfo -Game $fakeGame
      $hudVisible = Test-HomeEndEscHud -Game $fakeGame
      $questVisible = $(if ($hudVisible) { Test-InDungeonQuest -Game $fakeGame } else { $false })
      # 12-04 분류기 C 단계 6: 워커처럼 추적기 판독 바로 뒤의 판독문을 지역값으로 떠(HUD 거짓이면 빈 글) 위치 표본을 분류합니다 -
      #   팝업 · 사망 회전은 워커가 분류 전에 그 갈래로 끝나므로 '-'(설계 v1.2 6절 ⓒ '그림 재생에 분류기 경로'). 이 열에서 필드 후보가 나오는 그림은 HUD 가 보이는
      #   R13 ~ R16 뿐이고(나머지는 HUD 없음 · '-') 던전 안 · 미정 판독문의 그림은 이 표에 없음 - 그 갈래는 §3 D72 ~ D77 과 test_abyss_location_sample 이 맡습니다
      $replayTrackerText = $(if ($hudVisible) { [string]$script:lastQuestTrackerText } else { '' })
      $replayLocation = $(if ($isPopup -or $deathInfo.Dead -or $deathInfo.Wiped) { '-' } else { [string](Resolve-AbyssLocationSample -Valid $true -HudVisible $hudVisible -InDungeonQuest $questVisible -TrackerText $replayTrackerText).State })
      $replayClass = $(if ($isPopup) { 'popup' } elseif ($deathInfo.Dead -or $deathInfo.Wiped) { 'death' } elseif ($hudVisible -and -not $questVisible) { 'field' } elseif ($hudVisible) { 'inside' } else { 'unknown' })
      $bubbleLength = ((Get-GameRegionOcrText -Game $fakeGame -ReferenceX $rgNpcDialogue[0] -ReferenceY $rgNpcDialogue[1] -RegionWidth $rgNpcDialogue[2] -RegionHeight $rgNpcDialogue[3] -Scale 3 -Engine $ocrKoreanEngine) -replace '\s', '').Length
      # ② 이벤트 정리 첫 입력
      $script:replayInputs.Clear(); $script:replayStopAtFirst = $true
      $overlayEnd = ''
      try { $overlayEnd = [string](Clear-EventOverlay -Game $fakeGame) } catch { $overlayEnd = $(if ($_.Exception.Message -eq '__FIRST_INPUT__') { 'first-input' } else { 'error' }) }
      $firstInput = $(if ($script:replayInputs.Count -eq 0) { 'none' } elseif ($script:replayInputs[0] -eq $centerText) { 'center' } elseif ($script:replayInputs[0] -eq 'key:32') { 'space' } else { 'other' })
      $bubbleBranch = $(if ($null -eq $replayRow.Bubble) { '' } elseif ($bubbleLength -ge 2) { ' · 말풍선 2자 이상(NPC 대화 갈래)' } else { ' · 말풍선 2자 미만(알 수 없는 화면 갈래)' })
      $expectedBranch = $(if ($null -eq $replayRow.Bubble) { '' } elseif ($replayRow.Bubble) { ' · 말풍선 2자 이상(NPC 대화 갈래)' } else { ' · 말풍선 2자 미만(알 수 없는 화면 갈래)' })
      Check-Equal ('§2 {0} {1}: 분류 · HUD · 위치 표본 · 정리 첫 입력 · 갈래' -f $replayRow.Id, $replayRow.Note) ('{0} · HUD {1} · {2} · {3}{4}' -f $replayClass, $hudVisible, $replayLocation, $firstInput, $bubbleBranch) `
        ('{0} · HUD {1} · {2} · {3}{4}' -f $replayRow.Class, $replayRow.Hud, $replayRow.Loc, $replayRow.First, $expectedBranch)
      # 12-05 사망퇴장_파티클리어: 알 수 없음 그림(퇴장 대기가 HUD 없는 회전으로 읽는 화면 - NPC 인사 · 출석 완료 · 로딩 · 서버 끊김 모달)의 하단 새 판정은 none -
      #   퇴장 대기가 이 화면들을 클리어 · 보상으로 끝내지 않음(재생 12-04: 하단 빈 글, 출석 완료는 안내 종류)
      #   퇴장 팝업 그림(R7 · R8)도 같음 - 팝업 제목을 못 읽은 회전은 HUD 없는 회전이라 퇴장 대기가 팝업 하단을 읽음(09-25 실기2 · 3 관측 - 제목 영역이 좁아 퇴장 대기 내내 못 읽음 · 마감 진단 HUD '' · 하단 '㉬ 취소 Space 나가기' / 재생 12-04: 종류 exit)
      if (($replayRow.Class -eq 'unknown') -or ($replayRow.Class -eq 'popup')) {
        $script:screenCaptureFailing = $false
        $replayBottomText = Get-GameOcrText -Game $fakeGame
        $replayBottomNew = $(if (-not $functionAsts.ContainsKey('Get-AbyssDeathExitClearKind')) { '없음' } else { try { [string](Get-AbyssDeathExitClearKind -Text $replayBottomText) } catch { 'threw' } })
        Check-Equal ('§2 {0} 하단 새 판정 (HUD 없는 그림 - 퇴장 대기가 읽음)' -f $replayRow.Id) $replayBottomNew 'none'
      }
      if ($replayRow.Full) {
        # 전체 모드 - 정지 그림이라 화면이 그대로인 채 20시도를 다 씁니다(중앙 · X 후보 · 키 개수)
        $script:replayInputs.Clear(); $script:replayStopAtFirst = $false
        try { [void](Clear-EventOverlay -Game $fakeGame) } catch { }
        $centerCount = @($script:replayInputs | Where-Object { $_ -eq $centerText }).Count
        $xCount = @($script:replayInputs | Where-Object { $xCandidateTexts -contains $_ }).Count
        $keyCount = @($script:replayInputs | Where-Object { $_ -like 'key:*' }).Count
        Check-Equal ('§2 {0} 20시도 전체: 중앙/X 후보/키' -f $replayRow.Id) ('{0}/{1}/{2}' -f $centerCount, $xCount, $keyCount) $replayRow.Full
        $script:replayStopAtFirst = $true
      }
    }
    # ── §2b 퇴장 대기 하단 판정 그림 재생 (사망퇴장_파티클리어 설계 v1 6.1 - 2026-12-05) ──
    # 워커 하단 판독(Get-GameOcrText - clearAndExitText · 배율 3 · 한국어) 그대로 읽어 기존 두 판정의 종류/단계(전제)와 새 판정을 단언합니다(판독문은 출력하지 않음)
    foreach ($bottomRow in $bottomReplayRows) {
      $bottomPath = Join-Path $imageRoot $bottomRow.Rel
      if (-not (Test-Path -LiteralPath $bottomPath)) { continue }
      if ($script:replayWindow) { $script:replayWindow.Dispose() }
      $script:replayWindow = New-Object System.Drawing.Bitmap($bottomPath)
      Set-FakeWindow -Width $script:replayWindow.Width -Height $script:replayWindow.Height
      $script:screenCaptureFailing = $false
      $bottomText = Get-GameOcrText -Game $fakeGame
      $bottomKind = [string](Get-AbyssClearRetouchBottomKind -Text $bottomText)
      $bottomLevel = [string](Get-AbyssClearPromptTextLevel -Text $bottomText)
      $bottomNew = $(if (-not $functionAsts.ContainsKey('Get-AbyssDeathExitClearKind')) { '없음' } else { try { [string](Get-AbyssDeathExitClearKind -Text $bottomText) } catch { 'threw' } })
      Check-Equal ('§2b {0} {1}: 하단 종류/단계 → 새 판정' -f $bottomRow.Id, $bottomRow.Note) ('{0}/{1} → {2}' -f $bottomKind, $bottomLevel, $bottomNew) ('{0} → {1}' -f $bottomRow.Premise, $bottomRow.New)
    }
    if ($script:replayWindow) { $script:replayWindow.Dispose(); $script:replayWindow = $null }
  }
}

# ── §3 가상 시각 모의 (설계 5.3 §3) ──
# 시각은 가상 시각입니다: Start-Sleep · 양보 · 정리 모의 · (행이 켠) 판독 비용만 시각을 전진시키고, 전진 함수가 상한을 검사해 마감을 못 보는 변이가
#   멈춤이 아니라 '__VIRTUAL_LIMIT__' 예외(그 행 FAIL)로 드러나게 합니다. 회전 머리는 조작 게이트(Test-UserRecentlyActive - 사건 'turn')나
#   동결 블록의 안전 확인(Test-SafeStopDuringCaptureFail - 사건 'freeze')이라 사건 기록을 회전 단위로 나눌 수 있습니다.
# 화면 키: death(개인 사망 · HUD 보임) · death-blocked(부활 불가 안내가 뜬 사망 - Blocked · D65) · wiped(전멸) · popup(퇴장 팝업 + '나가기' 글자) ·
#   popup-noword(제목만) · popup-body(제목이 깨지고 본문만 읽힌 팝업 + '나가기' 글자 · D66) · loading · npc · unread(아무것도 못 읽음) ·
#   field(HUD · 던전명 없음) · inside(HUD · 던전명) · inside-nohud(던전 안이지만 HUD 없음) - 모의 분기에 없는 키(loading · npc · inside-nohud)는 unread 와 같게 답함
# 행은 null 이 아닌 게임 객체로 돌리고(모의마다 -Game 이 이 객체인지 참조로 봄), 판독 엔진은 표지 객체로 둡니다 - 모의가 한국어 엔진인지 참조로 봄
#   (11-22 구조적 변이 보강: -Game $null 로 돌리면 '-Game $Game → -Game $null' 바꿔치기가, 엔진이 둘 다 비어 있으면 '한국어 → 영어 엔진' 이 통과했음)
$ROW_GAME = [System.Diagnostics.Process]::GetCurrentProcess()
# 정적: 조작 확인(Test-UserRecentlyActive)은 회전 머리 양보 게이트 한 곳에서만 - 클릭 생략은 메타(lastClickSkipReason)로 받음(규칙 4 · 설계 2.2).
#   모의 조작 창은 회전 머리 시각으로만 열려서, 회전 중간 확인을 더하는 변이(필드 확정 · 게이트 · 정리 뒤 · 팝업 다시 무장에서)가 통과했음 (11-22 구조적 변이 2차)
$exitFunctionAstForCalls = [System.Management.Automation.Language.Parser]::ParseInput((Get-WorkerFunctionText 'Invoke-AbyssDeathExit'), [ref]$null, [ref]$null)
$activityCallCount = @($exitFunctionAstForCalls.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Test-UserRecentlyActive') }, $true)).Count
Check-Equal '§3 정적: 조작 확인(Test-UserRecentlyActive) 호출은 함수에 한 곳(회전 머리 양보 게이트)' $activityCallCount 1
# 행은 이 함수에 들어오기 전에 쌓인 양보 · 캡처 실패 누적이 있는 상태로 시작합니다(밤샘 워커의 실제 모습 - 11-22 구조적 변이 2차: 누적 0 에서만 시작하면
#   시계 기준값을 0 으로 두거나 전역 누적을 0 으로 되돌리는 변이가 통과). 행의 FailSeconds · YieldSeconds 는 이 기준을 뺀 값
$ROW_FAIL_BASE_MS = [double]555000
$ROW_YIELD_BASE_MS = [double]777000
$ocrKoreanEngine = [pscustomobject]@{ Name = 'ko 표지' }
$ocrEnglishEngine = [pscustomobject]@{ Name = 'en 표지' }
foreach ($name in @('Invoke-AbyssDeathExit', 'Test-AbyssExitPopupText', 'New-AbyssMemberClock', 'Set-AbyssMemberClock', 'Update-AbyssMemberClockFreeze',
    'Test-AbyssMemberClockExpired', 'Get-FreezeAdjustedDeadline', 'Get-YieldAdjustedDeadline', 'Get-CaptureFailTotalMs',
    'Get-AbyssLocationFragmentScope', 'Test-AbyssLocationClearFragment', 'Test-AbyssLocationFragment', 'Resolve-AbyssLocationSample')) {   # 분류 함수 넷 - 12-04 분류기 C 단계 6
  Invoke-Expression (Get-WorkerFunctionText $name)
}
# ── 12-04 분류기 C 단계 6: 모의 추적기 판독문 (설계 v1.2 4.2 '모의 판독문을 실측 꼴로' - test_abyss_exit_button 2-0a · test_abyss_return_loop 의 모의 판독문과 같은 글) ──
#   진리표 자료 던전이미지\어비스\20261123_필드표본분류기_진리표\location_corpus.json 의 strings 에서 글자 그대로 옮겼습니다(아래 출처 행이 그 파일과 대조 - 개발 PC 전용 자료라
#   없으면 SKIP). 화면 키 hud-fragment · hud-timer · hud-empty 는 HUD 보임 + 위치 미정, hud-misread 는 던전 안인데 필드 후보로 남는 오독(설계 9절 끝의 알려진 한계).
#   사망 화면(death · wiped · death-blocked)은 HUD 를 보지만 사망 갈래가 먼저라 추적기 판독에 닿지 않아 표에 두지 않습니다 - 닿으면 아래 모의가 하니스 오류(불변식 ⑭)로
#   드러냅니다(12-04 시험 검증 지적: 빈 글로 두면 단계 6 뒤에는 미정 → 후보 연속 0 으로 행동이 바뀌는데도 조용히 통과. 판독 차례는 불변식 ⑫ 가 봄)
$DEATH_TRACKER_FIELD = '[주간목표]모험가길드의정기의뢰|口회길=이고난도심査곹럌'     # T100 필드 - 표지 '[주간' 이 맨 앞이라 조각을 볼 범위가 비어 필드 후보
$DEATH_TRACKER_INSIDE = 'C1031뮈스트十수허상의정박灾r클리어부활6회이내로글리어'       # T004 던전 안 - 던전명('정박')이 읽혀 던전 안 (조각 '허상' · '클리' 도 함께)
$DEATH_TRACKER_FRAGMENT = '01029뮈스트十수허상의경박자클리어부활6회이내로클i'        # T003 던전 안 - '정박' 이 깨져 던전명 없음 · 조각 '허상' 으로 미정(fragment)
$DEATH_TRACKER_TIMER = ',兮10:33뮈스트十'                                           # T045 던전 안 - 던전 시계 '10:33' 으로 미정(timer)
$DEATH_TRACKER_MISREAD = '꾸`따표0\l-\\로글己\'                                    # T008 던전 안인데 필드 후보로 남는 오독(설계 9절 끝의 알려진 한계)
$DEATH_TRACKER_TEXTS = [ordered]@{
  'field' = $DEATH_TRACKER_FIELD; 'inside' = $DEATH_TRACKER_INSIDE; 'hud-fragment' = $DEATH_TRACKER_FRAGMENT; 'hud-timer' = $DEATH_TRACKER_TIMER; 'hud-empty' = ''
  'hud-misread' = $DEATH_TRACKER_MISREAD }
# ── 12-05 사망퇴장_파티클리어: 모의 하단 판독문 (설계 .claude\설계\사망퇴장_파티클리어\설계_v1.md 6.1) ──
#   퇴장 대기가 HUD 없는 회전마다 하단(clearAndExitText · 배율 3 · 한국어)을 읽는 화면 키의 판독문입니다. 기존 네 키(loading · npc · unread · inside-nohud)는 그림 재생의
#   하단이 0자라 빈 글, 새 키 다섯은 실측 판독문 그대로 - s-strong · s-weak · s-none = 11-26 사고 그림 I5 · I1 · I6(클리어 화면의 엄격 · 약한 · 문구 아님 판독),
#   reward3 = I2(3버튼 보상), reward2-member = test_abyss_clear_retouch 의 파티원 두 버튼 보상 판독. 새 키는 팝업 · '나가기' 탐색 · 사망 · HUD · 추적기 표에 넣지 않습니다
#   (unread 처럼 '팝업 아님 · 사망 아님 · HUD 없음'). 표 밖 키의 하단 판독은 하니스 오류 - HUD 회전에서 하단을 읽는 바꿈이 드러납니다
$DEATH_BOTTOM_STRONG = '화면을터치희뵈주I요'      # I5 (11-26 17:04:21 마감 오류 세트)
$DEATH_BOTTOM_WEAK = '화면百터치6까주세요'        # I1 (11-26 09:28:42 정리 직전)
$DEATH_BOTTOM_NONE = '아면을터치뻐주ÅI요'         # I6 (11-26 17:12:24 - 문구 깨짐)
$DEATH_BOTTOM_REWARD3 = '아이템을누르면상세정보를볼수있습니다SC나가기Space다셔하기다른던전가기'   # I2 (11-26 09:29:45 3버튼 보상)
$DEATH_BOTTOM_MEMBER = '아이템을누르면상세정보를수있습니다나가기파티장선택대기'                  # test_abyss_clear_retouch 파티원 두 버튼 보상
$DEATH_BOTTOM_TEXTS = [ordered]@{
  'loading' = ''; 'npc' = ''; 'unread' = ''; 'inside-nohud' = ''
  's-strong' = $DEATH_BOTTOM_STRONG; 's-weak' = $DEATH_BOTTOM_WEAK; 's-none' = $DEATH_BOTTOM_NONE; 'reward3' = $DEATH_BOTTOM_REWARD3; 'reward2-member' = $DEATH_BOTTOM_MEMBER }
# 정리 모의 일관성(설계 6.1): 실물 이벤트 정리는 첫 판정(Test-KnownScreen)이 아는 화면이면 입력 없이 곧바로 거짓입니다. 아래 키(하단만으로 아는 화면 - 전제 P2 가 실물 판정으로
#   고정)에서 정리를 부를 때 계획 칸이 시간 · 반환 참 · 화면 전환을 두면 하니스 오류 - 실물에 없는 'S 약한 문구 → 정리 → 보상' 길이 헛통과하지 않게(H1a ~ c 가 검사 자체를 고정)
$OVERLAY_KNOWN_KEYS = @('s-strong', 's-weak', 'reward3', 'reward2-member')
$OVERLAY_CONSISTENCY_MSG = '__UNEXPECTED_OVERLAY__ 정리가 아는 화면({0})에 실물에 없는 정리 계획 - 실물 정리는 첫 판정에서 입력 없이 곧바로 거짓'
# 판독문 전제: 키마다 던전명 유무(소스 키워드 목록 - 운영 Test-InDungeonQuest 의 포함 검사) / 분류 상태 / 사유(운영 Resolve-AbyssLocationSample - 던전명은 모의처럼 inside 만 참).
#   판독문과 던전명 판정이 어긋나면(던전명이 든 오독을 필드로 넣는 등) 아래 행들이 다른 길을 잽니다. 시험 입력의 전제라 바꾸기 전 워커에서도 통과합니다(분류기는 1단계부터 있음)
$deathPremiseRows = @(foreach ($premiseKey in @('field', 'inside', 'hud-fragment', 'hud-timer', 'hud-empty', 'hud-misread')) {
    $premiseText = [string]$DEATH_TRACKER_TEXTS[$premiseKey]
    $premiseKeyword = [int](@($allDungeonKeywords | Where-Object { $premiseText.Contains([string]$_) }).Count -gt 0)
    $premiseState = 'threw'
    try { $premiseSample = Resolve-AbyssLocationSample -Valid $true -HudVisible $true -InDungeonQuest ($premiseKey -eq 'inside') -TrackerText $premiseText; $premiseState = '{0}/{1}' -f $premiseSample.State, $premiseSample.Reason } catch { $premiseState = 'threw' }
    '{0}={1}/{2}' -f $premiseKey, $premiseKeyword, $premiseState
  })
Check-Equal '§3 판독문 전제(단계 6): 모의 판독문 = 던전명 유무 / 분류 상태 / 사유 (필드 · 남은 오판 = 필드 후보, 던전 안 = 던전명, 미정 셋 = 조각 · 시계 · 빈 판독)' ($deathPremiseRows -join ' · ') `
  'field=0/field-candidate/ · inside=1/inside/keyword · hud-fragment=0/hud-undecided/fragment · hud-timer=0/hud-undecided/timer · hud-empty=0/hud-undecided/empty · hud-misread=0/field-candidate/'
# 판독문 출처: 모의 판독문 다섯이 진리표 자료 strings 와 글자 그대로 같음 (개발 PC 전용 자료 - 던전이미지 폴더가 없으면 SKIP, 폴더는 있는데 자료 · 항목이 없으면 FAIL)
$deathCorpusRoot = Join-Path $projectRoot '던전이미지'
$deathCorpusPath = [IO.Path]::Combine($deathCorpusRoot, '어비스', '20261123_필드표본분류기_진리표', 'location_corpus.json')
if (-not [IO.Directory]::Exists($deathCorpusRoot)) {
  "SKIP §3 판독문 출처(단계 6): 던전이미지 폴더가 없어 건너뜁니다 (로컬 전용 - 개발 PC 외): $deathCorpusRoot"
} else {
  $deathCorpusWant = [ordered]@{ 'T100' = $DEATH_TRACKER_FIELD; 'T004' = $DEATH_TRACKER_INSIDE; 'T003' = $DEATH_TRACKER_FRAGMENT; 'T045' = $DEATH_TRACKER_TIMER; 'T008' = $DEATH_TRACKER_MISREAD }
  $deathCorpusBad = @()
  if (-not [IO.File]::Exists($deathCorpusPath)) { $deathCorpusBad += "자료 없음 $deathCorpusPath" }
  else {
    $deathCorpusStrings = @(([IO.File]::ReadAllText($deathCorpusPath, [Text.Encoding]::UTF8) | ConvertFrom-Json).strings)
    foreach ($corpusId in @($deathCorpusWant.Keys)) {
      $corpusEntry = @($deathCorpusStrings | Where-Object { [string]$_.id -ceq $corpusId })
      if ($corpusEntry.Count -ne 1) { $deathCorpusBad += "$corpusId 항목 $($corpusEntry.Count)개" }
      elseif (-not ([string]$corpusEntry[0].text).Equals([string]$deathCorpusWant[$corpusId], [StringComparison]::Ordinal)) { $deathCorpusBad += "$corpusId 다름" }
    }
  }
  Check-Equal '§3 판독문 출처(단계 6): 모의 판독문 다섯 = 진리표 자료 strings T100 · T004 · T003 · T045 · T008 글자 그대로' ($deathCorpusBad -join ', ') ''
}
# 하단 판독문 전제 P1(12-05): 키마다 재터치 하단 종류 / 클리어 문구 단계 / 새 판정(함수가 없으면 '없음') - 엄격 문구만 clear · 3버튼 보상만 reward.
#   앞 두 열은 기존 판정이라 고치기 전에도 같고, 새 판정 열만 고치기 전에 어긋납니다
$deathBottomPremiseRows = @(foreach ($bottomKey in @($DEATH_BOTTOM_TEXTS.Keys)) {
    $bottomPremiseText = [string]$DEATH_BOTTOM_TEXTS[$bottomKey]
    $bottomPremiseNew = $(if (-not $functionAsts.ContainsKey('Get-AbyssDeathExitClearKind')) { '없음' } else { try { [string](Get-AbyssDeathExitClearKind -Text $bottomPremiseText) } catch { 'threw' } })
    '{0}={1}/{2}/{3}' -f $bottomKey, [string](Get-AbyssClearRetouchBottomKind -Text $bottomPremiseText), [string](Get-AbyssClearPromptTextLevel -Text $bottomPremiseText), $bottomPremiseNew
  })
Check-Equal '§3 하단 판독문 전제(12-05 P1): 키 = 재터치 하단 종류 / 클리어 문구 단계 / 새 판정' ($deathBottomPremiseRows -join ' · ') `
  'loading=none/none/none · npc=none/none/none · unread=none/none/none · inside-nohud=none/none/none · s-strong=prompt/strong/clear · s-weak=prompt/weak/none · s-none=none/none/none · reward3=reward/none/reward · reward2-member=exit/none/none'
# 정리 모의 일관성 전제 P2(12-05): 키마다 실물 이벤트 정리의 첫 판정(Test-KnownScreen)이 하단 판독문만으로 아는 화면으로 보는지 - 그 하단 판정(3버튼 보상 · 파티원 보상 ·
#   접힌 준비 패널 · 권장 인원 팝업 서명)과 넓은 클리어 문구 식(Test-DungeonClearPrompt - 점수표 영역은 빈 글)을 실물로 부릅니다. 참인 키 = $OVERLAY_KNOWN_KEYS.
#   시험 입력의 전제라 고치기 전에도 통과합니다
$overlayKnownBad = @(foreach ($knownKey in @($DEATH_BOTTOM_TEXTS.Keys)) {
    $knownText = [string]$DEATH_BOTTOM_TEXTS[$knownKey]
    $knownByOverlay = & {
      function Get-GameOcrText { param([System.Diagnostics.Process]$Game) return $knownText }
      function Get-GameRegionOcrText { param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine, [switch]$BinaryWhiteText) return '' }
      [bool]((Test-AbyssRewardText -Text $knownText) -or (Test-AbyssMemberRewardText -Text $knownText) -or (Test-AbyssEntryWaitingText -Text $knownText) -or
        (Test-AbyssFewMembersPopupText -Text $knownText) -or (Test-DungeonClearPrompt -Game $null))
    }
    if ($knownByOverlay -ne ($OVERLAY_KNOWN_KEYS -contains $knownKey)) { '{0}={1}' -f $knownKey, $knownByOverlay }
  })
Check-Equal ('§3 정리 모의 일관성 전제(12-05 P2): 실물 정리의 첫 판정이 아는 하단 = 아는 화면 키 [{0}] - 어긋난 키' -f ($OVERLAY_KNOWN_KEYS -join ' · ')) ($overlayKnownBad -join ', ') ''
# 시계 정지 · 재개 감시 - 원문을 다른 이름으로 올리고 같은 매개변수의 감시가 사건을 남긴 뒤 원문을 부릅니다
foreach ($clockName in @('Suspend-AbyssMemberClock', 'Resume-AbyssMemberClock')) {
  $realName = 'Invoke-Real' + ($clockName -replace '-', '')
  Invoke-Expression ((Get-WorkerFunctionText $clockName) -replace ('^function ' + [regex]::Escape($clockName) + '\b'), ('function ' + $realName))
  Invoke-Expression ("function $clockName {`r`n" + (Get-WorkerParamBlock $clockName '') + "`r`n" +
    "  Add-Ev '" + $(if ($clockName -like 'Suspend*') { 'suspend' } else { 'resume' }) + "'`r`n" + "  $realName @PSBoundParameters`r`n}")
}

$VIRTUAL_BASE = [datetime]'2026-11-17T07:02:37'
$READ_CALL_LIMIT = 6000
$SAME_TIME_TURN_LIMIT = 50
$POPUP_TITLE_TEXT = '던전에서 퇴장하시겠습니까?'
$POPUP_BODY_TEXT = '완료하지못한도전이있습니다.'   # 제목이 깨지고 본문만 읽힌 회전(실기 2 오프라인 재현 판독 3장 가운데 1장 꼴) - 팝업 판정의 둘째 경로('완료하' + '도전이')
$READ_TEXT_MSG = 'OCR용 게임 창 좌표를 읽지 못했습니다.'
$CLICK_RECT_MSG = '게임 창 좌표를 읽지 못했습니다.'
$GATE_LOG_HEAD = "[안내] 던전 퇴장: '나가기' 뒤 알 수 없는 화면이 "
$RETRY_LOG = '[안내] 던전 퇴장: 화면 캡처가 돌아와 멈췄던 이벤트 화면 정리를 다시 시도합니다'
$GATE_DIAG_CONTEXT = '던전 퇴장 이벤트 정리 전'
$TIMEOUT_MESSAGE_HEAD = '사망 화면에서 던전 퇴장을'   # 마감 throw 문구 머리 - 불변식 ⑬ 이 실제로 보낸 클릭 수(사건)와 캡처한 마감 초로 문구 전체를 계산
$script:vnow = $VIRTUAL_BASE
$script:rowStart = $VIRTUAL_BASE
$script:events = New-Object System.Collections.Generic.List[object]
function Get-Date { return $script:vnow }
function Get-RowSeconds { return (($script:vnow - $script:rowStart).Ticks / 10000000.0) }
function Add-Ev {
  param([string]$Kind, [string]$Detail = '')
  $script:events.Add([pscustomobject]@{ I = $script:events.Count; T = (Get-RowSeconds); K = $Kind; D = $Detail })
}
function Step-Clock {
  param([double]$Milliseconds)
  if ($Milliseconds -le 0) { return }
  $script:vnow = $script:vnow.AddTicks([long][Math]::Round($Milliseconds * 10000))
  if ((Get-RowSeconds) -gt $script:virtualLimit) { throw ('__VIRTUAL_LIMIT__ 가상 시간 상한 {0}초를 넘었습니다' -f $script:virtualLimit) }
}
function Start-Sleep {
  param([int]$Seconds = 0, [int]$Milliseconds = 0)
  Add-Ev 'sleep' ([string]($Seconds * 1000 + $Milliseconds))
  Step-Clock -Milliseconds ($Seconds * 1000 + $Milliseconds)
}
function Register-StubFail {
  param([string]$Cause = 'minimized')
  if (-not $script:screenCaptureFailing) { $script:captureFailingSince = $script:vnow }
  $script:screenCaptureFailing = $true
  $script:captureFailSerial++; $script:captureLossSerial++
  $script:captureFailCause = $Cause
}
function Register-StubSuccess {
  if ($script:screenCaptureFailing -and ($null -ne $script:captureFailingSince)) {
    $script:captureFailTotalMs = [double]$script:captureFailTotalMs + ($script:vnow - [datetime]$script:captureFailingSince).TotalMilliseconds
  }
  $script:screenCaptureFailing = $false
  $script:captureFailingSince = $null
  $script:captureFailCause = $null
}
function Find-StubFailWindow {
  # 실패 창 - [From, Until) 시각 · 이름 목록(비면 모든 이름) · 선택: Count(그 창에서 실패하는 캡처 수)
  param([string]$Name)
  $nowSeconds = Get-RowSeconds
  foreach ($failWindow in $script:failWindows) {
    $windowNames = @($failWindow.Names)
    if (($nowSeconds -ge [double]$failWindow.From) -and ($nowSeconds -lt [double]$failWindow.Until) -and (($windowNames.Count -eq 0) -or ($windowNames -contains $Name))) {
      if ($failWindow.ContainsKey('Count')) {
        if ([int]$failWindow.Used -ge [int]$failWindow.Count) { continue }
        $failWindow.Used = [int]$failWindow.Used + 1
      }
      return $failWindow
    }
  }
  return $null
}
function Test-StubCaptureFails {
  # 캡처 한 번 - 실패 창 · 주기 실패면 실패 등록(창이 정하면 원인 · 등록 생략 · throw 문구) 뒤 참, 아니면 성공 등록 뒤 거짓
  param([string]$Name)
  $script:readCalls++
  if ($script:readCalls -gt $READ_CALL_LIMIT) { throw ('__VIRTUAL_LIMIT__ 판독 호출 상한 {0}회' -f $READ_CALL_LIMIT) }
  foreach ($costWindow in $script:readCosts) {
    $nowSeconds = Get-RowSeconds
    if (($costWindow.Name -eq $Name) -and ($nowSeconds -ge [double]$costWindow.From) -and ($nowSeconds -lt [double]$costWindow.Until)) { Step-Clock -Milliseconds ([double]$costWindow.Ms) }
  }
  $failWindow = Find-StubFailWindow -Name $Name
  $everyFail = $false
  if (($null -ne $script:failEvery) -and ($script:failEvery.Name -eq $Name)) {
    $script:failEvery.Counter = [int]$script:failEvery.Counter + 1
    $everyFail = (([int]$script:failEvery.Counter % [int]$script:failEvery.Every) -eq 0)
  }
  if (($null -ne $failWindow) -or $everyFail) {
    $failCause = $(if (($null -ne $failWindow) -and $failWindow.Cause) { [string]$failWindow.Cause } else { 'minimized' })
    if (-not (($null -ne $failWindow) -and $failWindow.NoRegister)) { Register-StubFail -Cause $failCause }
    Add-Ev ($Name + '-fail')
    if (($null -ne $failWindow) -and $failWindow.Throw) { throw ([string]$failWindow.Throw) }
    # 12-05 사망퇴장_파티클리어(D92 - 합성): RecoverInRead = 실패를 등록한 뒤 같은 판독 안에서 성공으로 되돌려(일련번호는 바뀌고 플래그는 거짓) 판독문을 그대로 돌려줌.
    #   실물 하단 판독은 캡처 한 번이라 이 꼴이 없고(HUD 판독의 일반 → 이진화 두 캡처에는 있음), 가드의 일련번호 몫(팝업 · HUD 가드와 같은 꼴 - 설계 2.2)을 행동으로 고정하는 합성입니다
    if (($null -ne $failWindow) -and $failWindow.RecoverInRead) { Register-StubSuccess; return $false }
    return $true
  }
  Register-StubSuccess
  return $false
}
function Get-StubScreen {
  $nowSeconds = Get-RowSeconds
  $screenKey = 'unread'
  foreach ($entry in $script:timeline) { if ([double]$entry.T -le ($nowSeconds + 0.000001)) { $screenKey = [string]$entry.S } }
  return $screenKey
}
function Set-StubTimelineFrom {
  # 지금부터의 화면을 바꿉니다 - 지금 이전 항목은 남기고 지금 이후 항목은 버린 뒤 새 순서(D = 지금부터의 초)를 붙입니다
  param([double]$From, [object[]]$Sequence)
  $keptEntries = @($script:timeline | Where-Object { [double]$_.T -lt $From })
  $addedEntries = @($Sequence | ForEach-Object { [pscustomobject]@{ T = ($From + [double]$_.D); S = [string]$_.S } })
  $script:timeline = @($keptEntries + $addedEntries)
}
function Assert-NoMockArgs {
  param([string]$Name, $Rest)
  if (@($Rest).Count -gt 0) { throw ('__MOCK_ARGS__ {0} 에 선언하지 않은 인자: {1}' -f $Name, (@($Rest) -join ' ')) }
}
function Assert-MockGame {
  param([string]$Name, $Bound)
  if (-not $Bound.ContainsKey('Game')) { throw ('__MOCK_ARGS__ {0} 에 -Game 이 빠짐' -f $Name) }
  if (-not [object]::ReferenceEquals($Bound['Game'], $script:expectedGame)) { throw ('__MOCK_ARGS__ {0} 의 -Game 이 이 행의 게임 객체가 아님' -f $Name) }
}
function Pop-StubPlan {
  param([System.Collections.Generic.List[string]]$Plan)
  if ($Plan.Count -eq 0) { return 'sent' }
  $planItem = $Plan[0]; $Plan.RemoveAt(0)
  return $planItem
}
function Set-StubClickMeta {
  param([string]$PlanItem)
  $script:lastClickPerformed = ($PlanItem -eq 'sent')
  $script:lastClickSkipReason = $(if ($PlanItem -eq 'user-active') { 'user-active' } elseif ($PlanItem -eq 'cursor') { 'cursor-not-ready' } else { '' })
}

# 판독 · 클릭 · 양보 · 동결 · 진단 · 정리 모의 - 원문 param 블록으로 만들어 호출이 실제 서명에 묶이는지까지 봅니다
Invoke-Expression ("function Get-GameRegionOcrText {`r`n" + (Get-WorkerParamBlock 'Get-GameRegionOcrText' '') + @'

  Assert-NoMockArgs 'Get-GameRegionOcrText' $args; Assert-MockGame 'Get-GameRegionOcrText' $PSBoundParameters
  # 12-05 사망퇴장_파티클리어: 하단 문구 영역(clearAndExitText - 퇴장 대기 3b 의 Get-GameOcrText) - 기준점 · 크기 · 배율 3 · 한국어 표지 · 이진화 없음이 호출부 그대로인지 본 뒤
  #   사건 'read-bottom' → 캡처 한 번(실패 창 · 판독 비용 · Throw · Cause 를 그대로 받음) → 하단 판독문 표(표 밖 화면 키면 하니스 오류)
  if (($ReferenceX -eq $rgClearExit[0]) -and ($ReferenceY -eq $rgClearExit[1])) {
    if (($RegionWidth -ne $rgClearExit[2]) -or ($RegionHeight -ne $rgClearExit[3]) -or ($Scale -ne 3)) { throw ('__UNEXPECTED_READ__ 하단 문구 영역 크기 · 배율 {0}x{1} · {2}' -f $RegionWidth, $RegionHeight, $Scale) }
    if (-not [object]::ReferenceEquals($Engine, $ocrKoreanEngine)) { throw '__UNEXPECTED_READ__ 하단 문구를 한국어 엔진이 아닌 엔진으로 판독' }
    if ($BinaryWhiteText) { throw '__UNEXPECTED_READ__ 하단 문구를 이진화로 판독' }
    Add-Ev 'read-bottom'
    if (Test-StubCaptureFails -Name 'bottom') { return '' }
    $bottomScreen = Get-StubScreen
    if (-not $DEATH_BOTTOM_TEXTS.Contains($bottomScreen)) { throw ('__UNEXPECTED_READ__ 하단 판독문 표에 없는 화면의 하단 판독: {0}' -f $bottomScreen) }
    return [string]$DEATH_BOTTOM_TEXTS[$bottomScreen]
  }
  if (($ReferenceX -ne $rgAbyssExitPopupTitle[0]) -or ($ReferenceY -ne $rgAbyssExitPopupTitle[1])) { throw '__UNEXPECTED_READ__ 팝업 제목 밖 영역 판독' }
  # 영역 크기 · 배율도 호출부 그대로인지 (11-22 변이 훑기 보강 - 기준점만 보던 틈: 영역 인덱스 · 배율 리터럴을 바꿔도 통과). 배율 3 은 09-25 실측 판독 때부터의 호출부 값
  if (($RegionWidth -ne $rgAbyssExitPopupTitle[2]) -or ($RegionHeight -ne $rgAbyssExitPopupTitle[3]) -or ($Scale -ne 3)) {
    throw ('__UNEXPECTED_READ__ 팝업 제목 영역 크기 · 배율 {0}x{1} · {2}' -f $RegionWidth, $RegionHeight, $Scale)
  }
  if (-not [object]::ReferenceEquals($Engine, $ocrKoreanEngine)) { throw '__UNEXPECTED_READ__ 팝업 제목을 한국어 엔진이 아닌 엔진으로 판독' }
  Add-Ev 'read-popup'
  if (Test-StubCaptureFails -Name 'popup') { return '' }
  if (@('popup', 'popup-noword') -contains (Get-StubScreen)) { return $POPUP_TITLE_TEXT }
  if ((Get-StubScreen) -eq 'popup-body') { return $POPUP_BODY_TEXT }
  return ''
}
'@)
Invoke-Expression ("function Find-GameTextPoint {`r`n" + (Get-WorkerParamBlock 'Find-GameTextPoint' '') + @'

  Assert-NoMockArgs 'Find-GameTextPoint' $args; Assert-MockGame 'Find-GameTextPoint' $PSBoundParameters
  if ($SearchText -ne '나가기') { throw '__UNEXPECTED_READ__ 나가기 밖 글자 탐색' }
  # 팝업 버튼 영역 네 값 (11-22 변이 훑기 보강 - 영역 인덱스를 바꿔도 통과하던 틈)
  if (($ReferenceX -ne $rgAbyssExitPopupButtons[0]) -or ($ReferenceY -ne $rgAbyssExitPopupButtons[1]) -or
      ($RegionWidth -ne $rgAbyssExitPopupButtons[2]) -or ($RegionHeight -ne $rgAbyssExitPopupButtons[3])) {
    throw ('__UNEXPECTED_READ__ 나가기 탐색 영역 {0},{1},{2},{3}' -f $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight)
  }
  if (-not [object]::ReferenceEquals($Engine, $ocrKoreanEngine)) { throw '__UNEXPECTED_READ__ 나가기 글자를 한국어 엔진이 아닌 엔진으로 탐색' }
  if ($Scale -ne 3) { throw ('__UNEXPECTED_READ__ 나가기 탐색 배율 {0}' -f $Scale) }
  Add-Ev 'find-exit'
  # 찾을 때마다 좌표를 조금씩 바꾸고 '이번 회전에 새로 찾은 좌표' 를 적어 둡니다 - 클릭 모의가 그 좌표를 누르는지 봄
  #   (11-22 구조적 변이 2차: 늘 같은 좌표를 돌려줘서 옛 좌표 재사용 · 못 찾은 회전의 옛 좌표 클릭 변이가 통과)
  $script:lastFoundExitPoint = $null
  if (Test-StubCaptureFails -Name 'exitword') { return $null }
  if (@('popup', 'popup-body') -contains (Get-StubScreen)) {
    $script:exitFindCount++
    $script:lastFoundExitPoint = [pscustomobject]@{ X = 742 + $script:exitFindCount; Y = 634 }
    return $script:lastFoundExitPoint
  }
  return $null
}
'@)
Invoke-Expression ("function Get-DeathScreenInfo {`r`n" + (Get-WorkerParamBlock 'Get-DeathScreenInfo' '') + @'

  Assert-NoMockArgs 'Get-DeathScreenInfo' $args; Assert-MockGame 'Get-DeathScreenInfo' $PSBoundParameters
  Add-Ev 'read-death'
  $stubInfo = @{ Dead = $false; Remaining = $null; Wiped = $false; Blocked = $false }
  if (Test-StubCaptureFails -Name 'death') { return $stubInfo }
  $deathScreen = Get-StubScreen
  if (@('death', 'popup', 'popup-noword', 'popup-body', 'death-blocked') -contains $deathScreen) { $stubInfo.Dead = $true }
  if ($deathScreen -eq 'wiped') { $stubInfo.Wiped = $true }
  # 'death-blocked' = 우하단 '남은 부활 횟수가 없어서 부활할 수 없습니다' 가 뜬 사망 화면(② 남은 0회 개인 사망에도 뜸 - CLAUDE.md 사망 화면 3종).
  #   blocked-timeout 퇴장 · 거점 상한 퇴장이 이 화면에서 이 함수를 부릅니다 (11-22 구조적 변이 2차: Blocked 가 늘 거짓이라 'Blocked 면 아이콘 안 누름' 변이가 통과)
  if ($deathScreen -eq 'death-blocked') { $stubInfo.Blocked = $true }
  return $stubInfo
}
'@)
Invoke-Expression ("function Test-HomeEndEscHud {`r`n" + (Get-WorkerParamBlock 'Test-HomeEndEscHud' '') + @'

  # 실물처럼 일반 판독 → (못 찾으면) 이진화 판독 두 캡처 - 일반 캡처만 실패하고 이진화가 성공하면 같은 회전 복구(일련번호 +1 · 플래그 거짓)
  Assert-NoMockArgs 'Test-HomeEndEscHud' $args; Assert-MockGame 'Test-HomeEndEscHud' $PSBoundParameters
  Add-Ev 'read-hud'
  $hudOnScreen = (@('field', 'inside', 'death', 'wiped', 'death-blocked', 'hud-fragment', 'hud-timer', 'hud-empty', 'hud-misread') -contains (Get-StubScreen))   # hud-* 넷 - 12-04 단계 6
  if (-not (Test-StubCaptureFails -Name 'hud')) { if ($hudOnScreen) { return $true } }
  if (Test-StubCaptureFails -Name 'hudbin') { return $false }
  return $hudOnScreen
}
'@)
Invoke-Expression ("function Test-InDungeonQuest {`r`n" + (Get-WorkerParamBlock 'Test-InDungeonQuest' '') + @'

  Assert-NoMockArgs 'Test-InDungeonQuest' $args; Assert-MockGame 'Test-InDungeonQuest' $PSBoundParameters
  Add-Ev 'read-quest' (Get-StubScreen)
  # 12-04 분류기 C 단계 6: 운영처럼 판독마다 판독문을 $script:lastQuestTrackerText 에 남깁니다(사망 퇴장이 판독 가드 뒤 지역값으로 떠 분류기에 넘김). 캡처 실패
  #   회전은 빈 글(운영은 빈 판독문을 그대로 대입), 판독 도중 throw 는 옛 값 그대로(운영은 대입 전에 끊김 - 12-04 검증 지적: 비우기를 실패 갈래 안으로)
  #   화면 키별 실측 판독문은 위 $DEATH_TRACKER_TEXTS - 표에 없는 키면 하니스 오류(그 행이 엉뚱한 길을 잼)
  if (Test-StubCaptureFails -Name 'quest') { $script:lastQuestTrackerText = ''; return $false }
  $questScreen = Get-StubScreen
  if (-not $DEATH_TRACKER_TEXTS.Contains($questScreen)) { throw ('__UNEXPECTED_READ__ 판독문 표에 없는 화면의 추적기 판독: {0}' -f $questScreen) }
  $script:lastQuestTrackerText = [string]$DEATH_TRACKER_TEXTS[$questScreen]
  return ($questScreen -eq 'inside')
}
'@)
Invoke-Expression ("function Focus-Game {`r`n" + (Get-WorkerParamBlock 'Focus-Game' '') + @'

  Assert-NoMockArgs 'Focus-Game' $args; Assert-MockGame 'Focus-Game' $PSBoundParameters
  Add-Ev 'focus'
}
'@)
# 키 입력 모의 - 본문이 부를 수 있는 키 함수 셋(원문 param 블록)이 'key' 사건을 남기게 합니다 → 불변식 ⑤ 가 본문 키 입력을 실제로 봄
#   (11-23 사전 리뷰: 정리 모의의 Space 만 사건으로 남아 ⑤ 가 늘 참이었고, 본문 키는 §0 실물이 가짜 형에서 던지는 우연에 기댔음)
$KEY_MOCK_TEMPLATE = @'
function {0} {{
{1}
  Assert-NoMockArgs '{0}' $args
  Add-Ev 'key' '{0}'
{2}}}
'@
foreach ($keyFunctionName in @('Press-KeyOnce', 'Press-KeyVerified', 'Press-LifeMenuKey')) {
  $keyMockReturn = $(if ($keyFunctionName -eq 'Press-KeyOnce') { '' } else { "  return `$true`r`n" })
  Invoke-Expression ($KEY_MOCK_TEMPLATE -f $keyFunctionName, (Get-WorkerParamBlock $keyFunctionName ''), $keyMockReturn)
}
Invoke-Expression ("function Click-ScreenPoint {`r`n" + (Get-WorkerParamBlock 'Click-ScreenPoint' '') + @'

  # '나가기' 글자 클릭 - 계획의 다음 칸(없으면 sent). 보낸 n번째 클릭이면 행의 ExitAfter[n] 순서로 화면을 바꿉니다
  Assert-NoMockArgs 'Click-ScreenPoint' $args
  if (($null -eq $script:lastFoundExitPoint) -or ($X -ne $script:lastFoundExitPoint.X) -or ($Y -ne $script:lastFoundExitPoint.Y)) {
    throw ('__UNEXPECTED_CLICK__ 나가기 클릭 좌표 {0},{1} - 이번 회전에 새로 찾은 좌표가 아님' -f $X, $Y)
  }
  $exitItem = Pop-StubPlan $script:exitPlan
  Set-StubClickMeta $exitItem
  Add-Ev 'click-exit' $exitItem
  if ($exitItem -eq 'sent') {
    $script:exitSent++
    if ($script:exitAfter.ContainsKey($script:exitSent)) { Set-StubTimelineFrom -From (Get-RowSeconds) -Sequence $script:exitAfter[$script:exitSent] }
  }
}
'@)
Invoke-Expression ("function Click-GamePoint {`r`n" + (Get-WorkerParamBlock 'Click-GamePoint' '') + @'

  # 문 아이콘 클릭 - 실패 창 'icon' 에 Throw 가 있으면 실물 클릭 경로(Get-ScaledScreenPoint 의 창 좌표 실패)처럼 **등록 없이** 문구를 던집니다.
  #   등록이 필요한 합성 행만 창에 Register = $true(원인은 Cause, 없으면 gameWindowGone) - 11-23 사전 리뷰: 옛 기본값은 등록이라 실물과 반대였음.
  #   보낸 n번째 클릭이면 IconAfter[n]
  Assert-NoMockArgs 'Click-GamePoint' $args; Assert-MockGame 'Click-GamePoint' $PSBoundParameters
  if (($ReferenceX -ne $ptAbyssDeathExit[0]) -or ($ReferenceY -ne $ptAbyssDeathExit[1])) { throw ('__UNEXPECTED_CLICK__ {0},{1}' -f $ReferenceX, $ReferenceY) }
  $iconFail = Find-StubFailWindow -Name 'icon'
  if (($null -ne $iconFail) -and $iconFail.Throw) {
    if ($iconFail.Register) { Register-StubFail -Cause $(if ($iconFail.Cause) { [string]$iconFail.Cause } else { 'gameWindowGone' }) }
    Add-Ev 'icon-fail'
    throw ([string]$iconFail.Throw)
  }
  $iconItem = Pop-StubPlan $script:iconPlan
  Set-StubClickMeta $iconItem
  Add-Ev 'click-icon' $iconItem
  if ($iconItem -eq 'sent') {
    $script:iconSent++
    if ($script:iconAfter.ContainsKey($script:iconSent)) { Set-StubTimelineFrom -From (Get-RowSeconds) -Sequence $script:iconAfter[$script:iconSent] }
  }
}
'@)
function Test-UserRecentlyActive {
  param([int]$IdleMs = 2500)
  Assert-NoMockArgs 'Test-UserRecentlyActive' $args
  $nowSeconds = Get-RowSeconds
  if ($nowSeconds -eq $script:lastTurnHeadSeconds) { $script:sameTimeTurns++ } else { $script:sameTimeTurns = 0; $script:lastTurnHeadSeconds = $nowSeconds }
  if ($script:sameTimeTurns -gt $SAME_TIME_TURN_LIMIT) { throw ('__VIRTUAL_LIMIT__ 가상 시각이 흐르지 않는 회전 머리 {0}회' -f $script:sameTimeTurns) }
  $isActive = $false
  foreach ($activeWindow in $script:activeWindows) { if (($nowSeconds -ge [double]$activeWindow.From) -and ($nowSeconds -lt [double]$activeWindow.Until)) { $isActive = $true } }
  Add-Ev 'turn' $(if ($isActive) { 'active' } else { '' })
  return $isActive
}
Invoke-Expression ("function Wait-UserYieldEnd {`r`n" + (Get-WorkerParamBlock 'Wait-UserYieldEnd' '') + @'

  # 양보 - 조작 창 안이면 창 끝까지, 아니면(클릭 조작 생략) 행의 ClickYieldSeconds 만큼 가상 시각과 양보 누적을 늘림(워커 누적 계약)
  Assert-NoMockArgs 'Wait-UserYieldEnd' $args; Assert-MockGame 'Wait-UserYieldEnd' $PSBoundParameters
  $nowSeconds = Get-RowSeconds
  $yieldMs = $script:clickYieldSeconds * 1000
  foreach ($activeWindow in $script:activeWindows) { if (($nowSeconds -ge [double]$activeWindow.From) -and ($nowSeconds -lt [double]$activeWindow.Until)) { $yieldMs = ([double]$activeWindow.Until - $nowSeconds) * 1000 } }
  Add-Ev 'yield' ([string]$Context)
  Step-Clock -Milliseconds $yieldMs
  $script:userYieldTotalMs = [double]$script:userYieldTotalMs + $yieldMs; $script:userTouchTotalMs = [double]$script:userTouchTotalMs + $yieldMs
}
'@)
function Test-SafeStopDuringCaptureFail {
  Assert-NoMockArgs 'Test-SafeStopDuringCaptureFail' $args
  Add-Ev 'freeze'
  if ($script:gameExitOnFreeze) { throw '__EXIT__4' }
}
Invoke-Expression ("function Test-CaptureRecovered {`r`n" + (Get-WorkerParamBlock 'Test-CaptureRecovered' '') + @'

  Assert-NoMockArgs 'Test-CaptureRecovered' $args; Assert-MockGame 'Test-CaptureRecovered' $PSBoundParameters
  $probeFailed = Test-StubCaptureFails -Name 'probe'
  Add-Ev 'probe' $(if ($probeFailed) { 'fail' } else { 'ok' })
  return (-not $script:screenCaptureFailing)
}
'@)
function Write-RunLog { param([string]$Message) $script:logs.Add($Message); Add-Ev 'log' $Message }
Invoke-Expression ("function Write-LifeDiagnostics {`r`n" + (Get-WorkerParamBlock 'Write-LifeDiagnostics' '') + @'

  Assert-NoMockArgs 'Write-LifeDiagnostics' $args; Assert-MockGame 'Write-LifeDiagnostics' $PSBoundParameters
  Add-Ev 'diag-timeout' ([string]$Context)
}
'@)
Invoke-Expression ("function Save-AbyssDeathExitDiagnostics {`r`n" + (Get-WorkerParamBlock 'Save-AbyssDeathExitDiagnostics' 'param([System.Diagnostics.Process]$Game, [string]$Context)') + @'

  Assert-NoMockArgs 'Save-AbyssDeathExitDiagnostics' $args; Assert-MockGame 'Save-AbyssDeathExitDiagnostics' $PSBoundParameters
  Add-Ev 'diag-gate' ([string]$Context)
}
'@)
Invoke-Expression ("function Clear-EventOverlay {`r`n" + (Get-WorkerParamBlock 'Clear-EventOverlay' '') + @'

  # 이벤트 정리 - 행의 계획 다음 칸: C(벽시계 초 - 아래 셋 포함) · Yin(안쪽 양보) · Fin(안쪽 캡처 실패 - 끝나기 전에 복구) · Tail(끝날 때까지 이어지는 실패) ·
  #   Space(출석 완료 Space) · Throw(문구 - 끝에 던짐) · ThrowRegister(던지기 전 원인 gameWindowGone 실패 등록) · After(끝난 뒤 화면 순서) · Return(반환값)
  Assert-NoMockArgs 'Clear-EventOverlay' $args; Assert-MockGame 'Clear-EventOverlay' $PSBoundParameters
  $overlayItem = $(if ($script:overlayPlan.Count -gt 0) { $script:overlayPlan[0] } else { @{ C = 0; Return = $false } })
  if ($script:overlayPlan.Count -gt 0) { $script:overlayPlan.RemoveAt(0) }
  # 12-05 정리 모의 일관성(설계 6.1): 부른 시점 화면이 실물 정리가 아는 화면($OVERLAY_KNOWN_KEYS - 전제 P2)이면 계획 칸은 시간 0 · 반환 거짓 · 화면 전환 없음만 - 그 밖은 하니스 오류
  $overlayScreenKey = Get-StubScreen
  if (($OVERLAY_KNOWN_KEYS -contains $overlayScreenKey) -and (([double]$overlayItem.C -ne 0) -or [bool]$overlayItem.Return -or $overlayItem.After)) { throw ($OVERLAY_CONSISTENCY_MSG -f $overlayScreenKey) }
  # 시작 시도 수(-StartAttempt - 설계 v1.4/1.5)를 사건에 남기고, 실물처럼 첫 판독 앞에서 시작 값을 공개 · 끝날 때(반환이든 throw 든) 계획 칸 Attempts(이 호출이
  #   입력과 함께 쓴 시도 수)만큼 더해 공개합니다(옛 워커처럼 매개변수가 없으면 0)
  $overlayStart = [int]$StartAttempt
  $script:eventOverlayAttempt = $overlayStart
  Add-Ev 'overlay-call' ([string]$overlayStart)
  $overlayEndAttempt = [Math]::Min($overlayStart + [int]$overlayItem.Attempts, 20)
  $innerYield = [double]$overlayItem.Yin; $innerFail = [double]$overlayItem.Fin; $tailFail = [double]$overlayItem.Tail
  $plainSeconds = [double]$overlayItem.C - $innerYield - $innerFail - $tailFail
  if ($plainSeconds -gt 0) { Step-Clock -Milliseconds ($plainSeconds * 1000) }
  if ($innerYield -gt 0) { Add-Ev 'overlay-yield'; Step-Clock -Milliseconds ($innerYield * 1000); $script:userYieldTotalMs = [double]$script:userYieldTotalMs + $innerYield * 1000; $script:userTouchTotalMs = [double]$script:userTouchTotalMs + $innerYield * 1000 }
  if ($innerFail -gt 0) { Register-StubFail -Cause 'minimized'; Add-Ev 'overlay-fail'; Step-Clock -Milliseconds ($innerFail * 1000); Register-StubSuccess }
  if ($overlayItem.Space) { Add-Ev 'key' 'space' }
  if ($tailFail -gt 0) { Register-StubFail -Cause 'minimized'; Add-Ev 'overlay-fail-tail'; Step-Clock -Milliseconds ($tailFail * 1000) }
  if ($overlayItem.After) { Set-StubTimelineFrom -From (Get-RowSeconds) -Sequence $overlayItem.After }
  # LastClick: 정리 안 마지막 클릭이 남긴 메타(sent · cursor · user-active) - 실물 정리는 Click-ScreenPoint 메타를 그대로 남김 (11-22 구조적 변이 2차)
  if ($overlayItem.LastClick) { Set-StubClickMeta ([string]$overlayItem.LastClick) }
  $script:eventOverlayAttempt = $overlayEndAttempt
  if ($overlayItem.Throw) {
    if ($overlayItem.ThrowRegister) { Register-StubFail -Cause 'gameWindowGone' }
    Add-Ev 'overlay-throw'
    throw ([string]$overlayItem.Throw)
  }
  Add-Ev 'overlay-return'
  return [bool]$overlayItem.Return
}
'@)

# 스코프 오염 - 사망 퇴장의 지역 상태와 같은 이름의 변수를 부르는 쪽 스코프에 엉뚱한 값으로 둡니다(행 실행 함수가 부르기 직전에 점소싱 - 규칙 3).
#   파티원 경로는 D 의 같은 이름 지역 변수가 동적 범위로 보이는 자리라(설계 3.2) 함수가 스스로 초기화하지 않으면 이 값이 새어 들어가 행이 FAIL 합니다
$DEATH_SCOPE_POISON = {
  $exitClock = @{ LimitSeconds = 1; Deadline = $VIRTUAL_BASE.AddSeconds(-100); SeenYieldMs = [double]0; SeenFailMs = [double]0; RemainingMs = [double]0; Paused = $false }
  $unknownClock = @{ LimitSeconds = 1; Deadline = $VIRTUAL_BASE.AddSeconds(-100); SeenYieldMs = [double]0; SeenFailMs = [double]0; RemainingMs = [double]0; Paused = $false }
  $overlayTried = $true; $overlayStarted = $true; $overlayFirst = $false; $freezeRecovered = $true; $overlayAttemptsUsed = 7
  $fieldStreak = 1; $insideStreak = 1; $iconClicks = 7; $exitClicks = 7; $popupMisses = 7; $insideAfterExitLogged = $true; $lastExitClickAt = $VIRTUAL_BASE
  # 12-04 분류기 C 단계 6: 필드 후보 연속은 반드시 음수 - 'left' 가 함수 안에서 초기화되는 $fieldStreak ≥ 2 를 함께 요구해 0 이상 누출은 결과가 같습니다(D75 가 드러냄)
  $deathExitCandidateStreak = -7; $deathExitTrackerText = $DEATH_TRACKER_FIELD; $deathExitLocationSample = [pscustomobject]@{ State = 'field-candidate'; Reason = '' }
  $deadline = $VIRTUAL_BASE.AddSeconds(-100); $seenYieldMs = [double]-999999; $turnSerial = -7; $deathSerial = -7; $popupTitle = $POPUP_TITLE_TEXT; $hud = $true; $quest = $true
  # 12-05 사망퇴장_파티클리어: 3b 의 지역 변수 둘(하단 판독문 · 판정). 판정 값은 행 명세 PoisonClearKind(비면 'clear') - 판정 if 를 '-not $hud' 밖으로 옮겨 HUD 회전에서
  #   대입 없이 읽으면 이 값이 새어 첫 HUD 표본에서 clear · reward 로 끝납니다(POI 네 행). while 앞 초기화가 아니라서 아래 정적 행의 '14개' 는 그대로
  $deathExitBottomText = $DEATH_BOTTOM_REWARD3; $deathExitClearKind = $(if ($Spec.PoisonClearKind) { [string]$Spec.PoisonClearKind } else { 'clear' })
}
# 정적(12-04 분류기 C 단계 6): 오염 블록의 대입 이름 ⊇ 사망 퇴장 while 앞 대입 이름 - 새 지역 상태가 생겼는데 오염에 없으면 위 오염이 그 누출을 재지 못하고 헛통과합니다
$poisonAssignedNames = @($DEATH_SCOPE_POISON.Ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.AssignmentStatementAst] }, $true) | ForEach-Object { $_.Left.Extent.Text }) | Sort-Object -Unique
$deathExitWhileIndex = [array]::IndexOf(@($deathExitAst.Body.EndBlock.Statements), $exitWhileAst)   # $exitWhileAst - §0 회전 대기 캡처의 'while ($true)' (없으면 -1 → 첫 문장만 보고 개수에서 FAIL)
$deathExitInitNames = @(@($deathExitAst.Body.EndBlock.Statements)[0..([Math]::Max(0, $deathExitWhileIndex - 1))] | Where-Object { $_ -is [System.Management.Automation.Language.AssignmentStatementAst] } | ForEach-Object { $_.Left.Extent.Text }) | Sort-Object -Unique
Check-Equal '§3 정적: 오염 블록 대입 이름 ⊇ 사망 퇴장 while 앞 대입 이름 (빠진 이름 없음 · while 앞 대입 14개 - 단계 6 의 필드 후보 연속 포함)' `
  ('빠짐 [{0}] · while 앞 {1}개' -f ((@($deathExitInitNames | Where-Object { $poisonAssignedNames -notcontains $_ })) -join ', '), @($deathExitInitNames).Count) '빠짐 [] · while 앞 14개'
function New-RowSpec {
  # 기본 시작: 사망 화면 → 문 아이콘(보냄) → 1초 뒤 퇴장 팝업 → '나가기'(보냄) → 로딩 4초 → 행 지정 화면(기본 npc)
  param([string]$Id)
  return @{
    Id = $Id
    Timeline = @(@{ D = 0; S = 'death' })
    IconPlan = @(); IconAfter = @{ 1 = @(@{ D = 1.0; S = 'popup' }) }
    ExitPlan = @(); ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'npc' }) }
    OverlayPlan = @()
    ActiveWindows = @(); ClickYieldSeconds = 1.0
    FailWindows = @(); FailEvery = $null; ReadCosts = @()
    GameExitOnFreeze = $false
    Limit = ($EXIT_LIMIT + 210)   # 가상 시각 상한(기본 300) - 마감 뒤 가장 늦게 끝나는 행(약 마감 + 25초)보다 넉넉히
    ExpectedThrow = ''   # 마감 아닌 문구를 다시 던지길 기대하는 행만(불변식 ⑬ - 비면 마감 문구를 사건으로 계산)
    PoisonClearKind = ''   # 오염 블록의 하단 판정 값(12-05 POI - 비면 'clear')
  }
}
function Invoke-DeathExitRow {
  param([hashtable]$Spec)
  $script:vnow = $VIRTUAL_BASE; $script:rowStart = $VIRTUAL_BASE
  $script:events = New-Object System.Collections.Generic.List[object]
  $script:logs = New-Object System.Collections.Generic.List[string]
  $script:timeline = @($Spec.Timeline | ForEach-Object { [pscustomobject]@{ T = [double]$_.D; S = [string]$_.S } })
  $script:iconPlan = New-Object System.Collections.Generic.List[string]; foreach ($planItem in @($Spec.IconPlan)) { $script:iconPlan.Add([string]$planItem) }
  $script:exitPlan = New-Object System.Collections.Generic.List[string]; foreach ($planItem in @($Spec.ExitPlan)) { $script:exitPlan.Add([string]$planItem) }
  $script:iconAfter = $Spec.IconAfter; $script:exitAfter = $Spec.ExitAfter; $script:iconSent = 0; $script:exitSent = 0
  $script:overlayPlan = New-Object System.Collections.Generic.List[object]; foreach ($planItem in @($Spec.OverlayPlan)) { $script:overlayPlan.Add($planItem) }
  $script:activeWindows = @($Spec.ActiveWindows); $script:clickYieldSeconds = [double]$Spec.ClickYieldSeconds
  $script:failWindows = @($Spec.FailWindows | ForEach-Object { $_.Clone() })
  foreach ($failWindow in $script:failWindows) { if ($failWindow.ContainsKey('Count')) { $failWindow.Used = 0 } }
  $script:failEvery = $(if ($Spec.FailEvery) { @{ Name = $Spec.FailEvery.Name; Every = $Spec.FailEvery.Every; Counter = 0 } } else { $null })
  $script:readCosts = @($Spec.ReadCosts)
  $script:gameExitOnFreeze = [bool]$Spec.GameExitOnFreeze
  $script:virtualLimit = [double]$Spec.Limit
  $script:readCalls = 0; $script:sameTimeTurns = 0; $script:lastTurnHeadSeconds = -1
  $script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:captureFailCause = $null; $script:captureFailingSince = $null
  $script:captureFailTotalMs = $ROW_FAIL_BASE_MS; $script:userYieldTotalMs = $ROW_YIELD_BASE_MS; $script:userTouchTotalMs = [double]0
  $script:exitFindCount = 0; $script:lastFoundExitPoint = $null
  $script:expectedGame = $ROW_GAME
  $script:lastClickPerformed = $true; $script:lastClickSkipReason = 'user-active'
  # 12-04 분류기 C 단계 6: 전역 판독문은 행마다 비움 - 앞 행의 글이 남으면 '복사를 추적기 판독 앞으로' 옮긴 바꿈이 남은 글을 분류해 가려짐(test_abyss_exit_button Reset-Case 꼴)
  $script:lastQuestTrackerText = ''
  . $DEATH_SCOPE_POISON
  $rowOutput = @(); $rowException = ''
  try { $rowOutput = @(Invoke-AbyssDeathExit -Game $ROW_GAME) } catch { $rowException = [string]$_.Exception.Message }
  $rowResult = $(if ($rowException -like '__EXIT__4*') { 'exit4' } elseif ($rowException -like '__VIRTUAL_LIMIT__*') { 'limit' } elseif ($rowException -like '__MOCK_ARGS__*' -or $rowException -like '__UNEXPECTED*') { 'harness' }
    elseif ($rowException) { 'throw' } elseif ($rowOutput.Count -eq 1) { [string]$rowOutput[0] } else { 'output:' + $rowOutput.Count })
  return [pscustomobject]@{ Id = $Spec.Id; Result = $rowResult; Message = $rowException; OutputCount = $rowOutput.Count; Seconds = (Get-RowSeconds)
    Events = $script:events.ToArray(); Logs = $script:logs.ToArray(); FailSeconds = (([double]$script:captureFailTotalMs - $ROW_FAIL_BASE_MS) / 1000.0); YieldSeconds = (([double]$script:userYieldTotalMs - $ROW_YIELD_BASE_MS) / 1000.0)
    FailingAtEnd = [bool]$script:screenCaptureFailing; ExpectedThrow = [string]$Spec.ExpectedThrow; GameExitOnFreeze = [bool]$Spec.GameExitOnFreeze }
}
function Get-RowEvents { param($Row, [string]$Kind) return @($Row.Events | Where-Object { $_.K -eq $Kind }) }
function Get-RowTimes { param($Row, [string]$Kind) return ((@(Get-RowEvents $Row $Kind) | ForEach-Object { '{0:0.0}' -f [double]$_.T }) -join ',') }
function Get-RowLogCount { param($Row, [string]$Pattern) return @($Row.Logs | Where-Object { $_ -like $Pattern }).Count }
function Get-RowLogPrefixCount {
  # 줄 머리 글자 그대로(서수) - '[안내]' 같은 대괄호를 -like 가 문자 집합으로 읽지 않게
  param($Row, [string]$Prefix)
  return @($Row.Logs | Where-Object { ([string]$_).StartsWith($Prefix, [StringComparison]::Ordinal) }).Count
}
function Get-RowTurnGroups {
  param($Row)
  $groups = New-Object System.Collections.Generic.List[object]
  $current = $null
  foreach ($rowEvent in $Row.Events) {
    if (($rowEvent.K -eq 'turn') -or ($rowEvent.K -eq 'freeze')) { $current = New-Object System.Collections.Generic.List[object]; $groups.Add($current) }
    if ($null -ne $current) { $current.Add($rowEvent) }
  }
  return $groups
}
function Get-OverlayCountAt { param($Row, [double]$Seconds) return @(Get-RowEvents $Row 'overlay-call' | Where-Object { [double]$_.T -le ($Seconds + 0.0005) }).Count }
function Get-RowLogTimes {
  # 그 문구와 글자 그대로 같은 로그 줄이 찍힌 가상 시각들(쉼표) - 줄 문구 · 찍힌 회전을 함께 단언 (11-22 변이 훑기 보강)
  param($Row, [string]$Message)
  return ((@($Row.Events | Where-Object { ($_.K -eq 'log') -and ([string]$_.D -ceq $Message) }) | ForEach-Object { '{0:0.0}' -f [double]$_.T }) -join ',')
}
$ICON_FIRST_LOG = $script:contentTag + ' 던전 나가기(미니맵 옆 문 아이콘) 클릭'
$LEFT_LOG = $script:contentTag + ' 던전 퇴장 확인 - 필드 (HUD, 던전 목표 없음 2연속)'
# 12-05 사망퇴장_파티클리어: 퇴장 대기 중 파티 클리어 감지 줄 머리 · 서식(꼬리 = 실제로 보낸 문 아이콘 · '나가기' 수 - 불변식 ⑯ · 행 단언)
$CLEAR_DETECT_LOG_HEAD = $script:contentTag + ' 던전 퇴장 대기 중 클리어 화면 감지'
$REWARD_DETECT_LOG_HEAD = $script:contentTag + ' 던전 퇴장 대기 중 보상 화면 감지'
$CLEAR_DETECT_LOG_FORMAT = $CLEAR_DETECT_LOG_HEAD + " - 파티가 클리어해 퇴장하지 않고 클리어 화면부터 마무리합니다 (문 아이콘 {0}회, '나가기' {1}회)"
$REWARD_DETECT_LOG_FORMAT = $REWARD_DETECT_LOG_HEAD + " - 파티가 클리어해 퇴장하지 않고 보상 화면부터 마무리합니다 (문 아이콘 {0}회, '나가기' {1}회)"
# 하단 판독 앞 판독 가드의 실패 사건(팝업 제목 · '나가기' 탐색 · 사망 · HUD 일반 · 이진화 · 추적기) - 이 가운데 하나라도 있는 회전은 하단 판독에 닿지 않습니다(불변식 ⑮ · 집계 도우미)
$BOTTOM_GUARD_FAIL_KINDS = @('popup-fail', 'exitword-fail', 'death-fail', 'hud-fail', 'hudbin-fail', 'quest-fail')

# 행 공통 불변식 - 행 실행 뒤 모아 §3 끝에서 한 번에 단언합니다(설계 5.3 '행 공통 불변식'):
#   ① 동결 회전(머리 freeze) · 탐침 복구 다음 회전(양보 없는 첫 turn)에 판독 · 클릭 · 정리 0
#   ② 정리 호출은 '나가기' 를 1회 이상 보낸 뒤이고, 같은 회전 안 그 앞에 캡처 실패 사건이 없음(유효 회전)
#   ③ 정리 호출 바로 앞은 게이트 진단(그 연속의 첫 호출) 또는 시계 정지(다시 시작) · 진단 바로 뒤는 정리 호출
#   ④ 정리가 끝난 뒤(반환 · throw)부터 다음 회전 머리까지 시계 재개 말고 사건 0 (판독 · 대기 없이 새 회전 - 규칙 4)
#   ⑤ 키 입력은 정리 호출 안에서만(본문이 부를 수 있는 키 함수 셋은 'key' 사건을 남기는 모의 - 11-23 사전 리뷰: 옛 모의는 정리 안 Space 만 사건으로 남겨 늘 참) ·
#     클릭마다 바로 앞이 전면화
#   ⑥ 시계 정지 수 = 재개 수 (가상 시각 상한 행 제외)
#   ⑦ 반환은 출력 정확히 1개 - 여러 개면 결과가 'output:N' 으로 잡혀 FAIL(결과를 직접 단언하지 않는 행까지 덮음). throw 앞 출력은 호출부 괄호식이 버려 관측 대상 아님
#     (11-23 사전 리뷰: 옛 ⑦ 은 결과 분류 구조상 늘 참)
#   ⑧ 마감 throw 는 캡처 실패 중이 아닐 때만
#   ⑨ 전면화 바로 뒤는 클릭(클릭 없는 전면화 0) · ⑩ '나가기 뒤 던전 안' 안내 줄의 횟수 · 경과 초가 사건과 일치 (11-22 구조적 변이 보강)
#   ⑪ 클릭 줄은 실제 전송 바로 뒤 · 횟수 일치 · ⑫ 한 회전의 판독 차례(팝업 제목 → '나가기' → 사망 → HUD → 추적기, 많아야 한 번씩) (11-22 구조적 변이 2차)
#   ⑬ throw 행의 문구: 행이 정한 기대 문구(ExpectedThrow) 그대로, 없으면 마감 문구 = 캡처한 마감 초 + 실제로 보낸 문 아이콘 · '나가기' 수
#     (11-23 사전 리뷰 - 설계 5.3 'throw 행: 기대한 예외 정확히 1개(문구 단언)'. 마감 throw 13행이 문구를 보지 않았고, 문구를 보던 행은 모두 '나가기' 0회라 횟수 칸이 비어 있었음)
#   ⑭ 기대하지 않은 결과 0: 하니스 오류(harness - 모의 인자 · 엉뚱한 판독 · 클릭) · 가상 시각 상한(limit)은 어느 행도 기대하지 않고, 코드 4 센티널(exit4)은 게임 종료를 켠
#     행만 (11-23 사전 리뷰 - 결과를 직접 단언하지 않는 행(D5a · D5b · D7 등)에서 이런 결과가 조용히 지나갔음. 설계 5.3 '모든 행')
#   ⑮ 하단 판독(12-05 사망퇴장_파티클리어 설계 6.1): 'read-bottom' 바로 앞 사건은 'read-hud' 이고 그 회전에 추적기 판독이 없음 · HUD 판독이 있고 추적기 판독이 없으며
#     판독 가드 실패(하단 판독 자신의 실패는 뺌)가 없는 회전은 'read-bottom' 정확히 1
#   ⑯ 감지 줄(12-05): 결과가 clear · reward 인 행은 마지막 사건이 그 감지 줄(꼬리 두 횟수 = 실제로 보낸 문 아이콘 · '나가기' 수)이고 바로 앞 사건이 'read-bottom' · 감지 줄 1개,
#     그 밖의 행은 감지 줄 0
$script:invariantProblems = New-Object System.Collections.Generic.List[string]
$script:invariantRowCount = 0
function Add-RowInvariantProblems {
  param($Row)
  $script:invariantRowCount++
  $label = $Row.Id
  $READ_KINDS = @('read-popup', 'find-exit', 'read-death', 'read-hud', 'read-quest', 'read-bottom')
  $ACTION_KINDS = @('click-exit', 'click-icon', 'focus', 'overlay-call')
  $groups = @(Get-RowTurnGroups $Row)
  $awaitRecovered = $false
  foreach ($group in $groups) {
    $groupEvents = @($group.ToArray())
    $headText = ('{0:0.0}초 회전' -f [double]$groupEvents[0].T)
    if ($groupEvents[0].K -eq 'freeze') {
      $inFreeze = @($groupEvents | Where-Object { ($READ_KINDS + $ACTION_KINDS) -contains $_.K })
      if ($inFreeze.Count -gt 0) { $script:invariantProblems.Add("$label · $headText - 동결 회전에 $((@($inFreeze) | ForEach-Object { $_.K }) -join ',')") }
    } elseif ($awaitRecovered -and (@($groupEvents | Where-Object { $_.K -eq 'yield' }).Count -eq 0)) {
      $inRecovered = @($groupEvents | Where-Object { ($READ_KINDS + $ACTION_KINDS) -contains $_.K })
      if ($inRecovered.Count -gt 0) { $script:invariantProblems.Add("$label · $headText - 탐침 복구 다음 회전에 $((@($inRecovered) | ForEach-Object { $_.K }) -join ',')") }
      $awaitRecovered = $false
    }
    if (($groupEvents[0].K -eq 'freeze') -and (@($groupEvents | Where-Object { ($_.K -eq 'probe') -and ($_.D -eq 'ok') }).Count -gt 0)) { $awaitRecovered = $true }
    foreach ($callEvent in @($groupEvents | Where-Object { $_.K -eq 'overlay-call' })) {
      $failsBefore = @($groupEvents | Where-Object { ($_.I -lt $callEvent.I) -and ($_.K -like '*-fail') })
      if ($failsBefore.Count -gt 0) { $script:invariantProblems.Add("$label · $headText - 캡처 실패 사건 뒤 같은 회전에 정리 호출") }
    }
  }
  $sentExitBefore = 0
  foreach ($rowEvent in $Row.Events) {
    if (($rowEvent.K -eq 'click-exit') -and ($rowEvent.D -eq 'sent')) { $sentExitBefore++ }
    if (($rowEvent.K -eq 'overlay-call') -and ($sentExitBefore -lt 1)) { $script:invariantProblems.Add(('{0} · {1:0.0}초 나가기 전송 전에 정리 호출' -f $label, [double]$rowEvent.T)) }
  }
  $allEvents = @($Row.Events)
  for ($eventIndex = 0; $eventIndex -lt $allEvents.Count; $eventIndex++) {
    $rowEvent = $allEvents[$eventIndex]
    $previousKind = $(if ($eventIndex -gt 0) { $allEvents[$eventIndex - 1].K } else { '' })
    $nextKind = $(if ($eventIndex -lt ($allEvents.Count - 1)) { $allEvents[$eventIndex + 1].K } else { '' })
    if (($rowEvent.K -eq 'overlay-call') -and (@('diag-gate', 'suspend') -notcontains $previousKind)) { $script:invariantProblems.Add(('{0} · {1:0.0}초 정리 호출 바로 앞이 {2}' -f $label, [double]$rowEvent.T, $previousKind)) }
    if (($rowEvent.K -eq 'diag-gate') -and ($nextKind -ne 'overlay-call')) { $script:invariantProblems.Add(('{0} · {1:0.0}초 게이트 진단 바로 뒤가 {2}' -f $label, [double]$rowEvent.T, $nextKind)) }
    if (@('click-exit', 'click-icon') -contains $rowEvent.K) { if ($previousKind -ne 'focus') { $script:invariantProblems.Add(('{0} · {1:0.0}초 클릭 바로 앞이 전면화가 아님' -f $label, [double]$rowEvent.T)) } }
    # ⑨ 전면화 바로 뒤는 클릭(또는 클릭 경로의 창 좌표 실패) - 클릭 없는 전면화(못 찾은 회전 · 실패 회전의 포커스 빼앗기)는 0 (11-22 구조적 변이 보강)
    if (($rowEvent.K -eq 'focus') -and (@('click-exit', 'click-icon', 'icon-fail') -notcontains $nextKind)) { $script:invariantProblems.Add(('{0} · {1:0.0}초 전면화 바로 뒤가 {2}' -f $label, [double]$rowEvent.T, $nextKind)) }
    if (@('overlay-return', 'overlay-throw') -contains $rowEvent.K) {
      for ($afterIndex = $eventIndex + 1; $afterIndex -lt $allEvents.Count; $afterIndex++) {
        $afterKind = $allEvents[$afterIndex].K
        if (@('turn', 'freeze') -contains $afterKind) { break }
        if ($afterKind -ne 'resume') { $script:invariantProblems.Add(('{0} · {1:0.0}초 정리 뒤 다음 회전 전에 {2}' -f $label, [double]$rowEvent.T, $afterKind)); break }
      }
    }
  }
  # ⑪ 클릭 줄은 실제 전송 바로 뒤 · 횟수 = 그때까지의 전송 수: "퇴장 확인 팝업 - '나가기' 클릭 (N회)" · 문 아이콘 첫 클릭 줄 · "아이콘 N회째 클릭" 경고
  #    (11-22 구조적 변이 2차 - 클릭 줄을 전면화 앞 · 전송 갈래 밖으로 옮겨 생략된 클릭에도 남는 거짓 로그)
  $sentExitCount = 0; $sentIconCount = 0
  for ($logIndex = 0; $logIndex -lt $allEvents.Count; $logIndex++) {
    $logEvent = $allEvents[$logIndex]
    if (($logEvent.K -eq 'click-exit') -and ($logEvent.D -eq 'sent')) { $sentExitCount++ }
    if (($logEvent.K -eq 'click-icon') -and ($logEvent.D -eq 'sent')) { $sentIconCount++ }
    if ($logEvent.K -ne 'log') { continue }
    $beforeLog = $(if ($logIndex -gt 0) { $allEvents[$logIndex - 1] } else { $null })
    $logText = [string]$logEvent.D
    if ($logText -match "퇴장 확인 팝업 - '나가기' 클릭 \((\d+)회\)$") {
      if (($null -eq $beforeLog) -or ($beforeLog.K -ne 'click-exit') -or ($beforeLog.D -ne 'sent') -or ([int]$Matches[1] -ne $sentExitCount)) {
        $script:invariantProblems.Add(('{0} · {1:0.0}초 나가기 클릭 줄({2}회)이 실제 전송 바로 뒤가 아님(전송 {3})' -f $label, [double]$logEvent.T, $Matches[1], $sentExitCount))
      }
    } elseif ($logText -ceq $ICON_FIRST_LOG) {
      if (($null -eq $beforeLog) -or ($beforeLog.K -ne 'click-icon') -or ($beforeLog.D -ne 'sent') -or ($sentIconCount -ne 1)) {
        $script:invariantProblems.Add(('{0} · {1:0.0}초 문 아이콘 첫 클릭 줄이 첫 실제 전송 바로 뒤가 아님' -f $label, [double]$logEvent.T))
      }
    } elseif ($logText -match '^\[경고\] 던전 나가기 아이콘 (\d+)회째 클릭') {
      if (($null -eq $beforeLog) -or ($beforeLog.K -ne 'click-icon') -or ($beforeLog.D -ne 'sent') -or ([int]$Matches[1] -ne $sentIconCount)) {
        $script:invariantProblems.Add(('{0} · {1:0.0}초 아이콘 경고({2}회째)가 실제 전송 바로 뒤가 아님(전송 {3})' -f $label, [double]$logEvent.T, $Matches[1], $sentIconCount))
      }
    }
  }
  # ⑫ 한 회전의 판독은 팝업 제목 → '나가기' 탐색 → 사망 → HUD → 추적기 → 하단(12-05) 차례로 많아야 한 번씩 (11-22 구조적 변이 2차 - HUD 판독을 팝업 가드 뒤에 한 번 더 두는 복제 변이)
  $READ_ORDER = @('read-popup', 'find-exit', 'read-death', 'read-hud', 'read-quest', 'read-bottom')
  foreach ($group in $groups) {
    $lastReadRank = -1
    foreach ($groupEvent in @($group.ToArray())) {
      $readRank = [Array]::IndexOf($READ_ORDER, [string]$groupEvent.K)
      if ($readRank -lt 0) { continue }
      if ($readRank -le $lastReadRank) { $script:invariantProblems.Add(('{0} · {1:0.0}초 판독 차례 어긋남({2})' -f $label, [double]$groupEvent.T, $groupEvent.K)); break }
      $lastReadRank = $readRank
    }
  }
  # ⑩ '나가기 뒤 던전 안' 안내 줄의 전송 횟수 = 그때까지 실제로 보낸 '나가기' 수 · 경과 초 = [int](줄 시각 - 마지막 전송 시각) (11-22 구조적 변이 보강 -
  #    D14 의 정확히 5초 한 점만 보던 틈: 버림 · 60초 되감김 · 생략된 클릭을 전송으로 세는 변이)
  $sentExitTimes = New-Object System.Collections.Generic.List[double]
  foreach ($rowEvent in $allEvents) {
    if (($rowEvent.K -eq 'click-exit') -and ($rowEvent.D -eq 'sent')) { $sentExitTimes.Add([double]$rowEvent.T) }
    if (($rowEvent.K -eq 'log') -and ([string]$rowEvent.D -match "^\[안내\] '나가기' 전송\((\d+)회, 마지막 (-?\d+)초 전\)")) {
      $expectedSince = $(if ($sentExitTimes.Count -gt 0) { [int]([double]$rowEvent.T - $sentExitTimes[$sentExitTimes.Count - 1]) } else { -1 })
      if (([int]$Matches[1] -ne $sentExitTimes.Count) -or ([int]$Matches[2] -ne $expectedSince)) {
        $script:invariantProblems.Add(('{0} · {1:0.0}초 던전 안 안내 줄 {2}회 · {3}초 (사건: 전송 {4} · 경과 {5})' -f $label, [double]$rowEvent.T, $Matches[1], $Matches[2], $sentExitTimes.Count, $expectedSince))
      }
    }
  }
  $insideOverlay = $false
  foreach ($rowEvent in $allEvents) {
    if ($rowEvent.K -eq 'overlay-call') { $insideOverlay = $true }
    if (@('overlay-return', 'overlay-throw') -contains $rowEvent.K) { $insideOverlay = $false }
    if (($rowEvent.K -eq 'key') -and (-not $insideOverlay)) { $script:invariantProblems.Add(('{0} · {1:0.0}초 정리 밖 키 입력' -f $label, [double]$rowEvent.T)) }
  }
  if (($Row.Result -ne 'limit') -and (@(Get-RowEvents $Row 'suspend').Count -ne @(Get-RowEvents $Row 'resume').Count)) {
    $script:invariantProblems.Add(('{0} · 시계 정지 {1} · 재개 {2}' -f $label, @(Get-RowEvents $Row 'suspend').Count, @(Get-RowEvents $Row 'resume').Count))
  }
  if ($Row.Result -like 'output:*') { $script:invariantProblems.Add(('{0} · 반환 출력 {1}개(정확히 1개여야 함)' -f $label, $Row.OutputCount)) }
  if (($Row.Result -eq 'throw') -and ([string]$Row.Message).StartsWith($TIMEOUT_MESSAGE_HEAD, [StringComparison]::Ordinal) -and $Row.FailingAtEnd) { $script:invariantProblems.Add(('{0} · 캡처 실패 중 마감 throw' -f $label)) }
  # ⑬ throw 행의 문구 - 다시 던지는 행은 명세의 기대 문구 그대로, 그 밖의 throw 는 마감 문구를 사건(실제로 보낸 클릭)과 캡처한 마감 초로 계산해 글자 그대로 비교
  if ($Row.Result -eq 'throw') {
    $sentIconTotal = @($allEvents | Where-Object { ($_.K -eq 'click-icon') -and ($_.D -eq 'sent') }).Count
    $sentExitTotal = @($allEvents | Where-Object { ($_.K -eq 'click-exit') -and ($_.D -eq 'sent') }).Count
    $expectedThrow = $(if ($Row.ExpectedThrow) { [string]$Row.ExpectedThrow } else { "{0} {1}초 안에 확인하지 못했습니다 (문 아이콘 클릭 {2}회, '나가기' 클릭 {3}회)." -f $TIMEOUT_MESSAGE_HEAD, $EXIT_LIMIT, $sentIconTotal, $sentExitTotal })
    if ([string]$Row.Message -cne $expectedThrow) { $script:invariantProblems.Add(('{0} · throw 문구 [{1}] (기대 [{2}])' -f $label, $Row.Message, $expectedThrow)) }
  } elseif ($Row.ExpectedThrow) { $script:invariantProblems.Add(('{0} · 다시 던질 문구를 기대했는데 결과 {1}' -f $label, $Row.Result)) }
  # ⑭ 기대하지 않은 결과
  if (@('harness', 'limit') -contains $Row.Result) { $script:invariantProblems.Add(('{0} · 기대하지 않은 결과 {1} ({2})' -f $label, $Row.Result, $Row.Message)) }
  if (($Row.Result -eq 'exit4') -and (-not $Row.GameExitOnFreeze)) { $script:invariantProblems.Add(('{0} · 게임 종료를 켜지 않은 행의 코드 4 센티널' -f $label)) }
  # ⑮ 하단 판독 자리(12-05): 바로 앞 사건 = HUD 판독 · 추적기 판독 회전에는 없음 · HUD 없는 유효 회전마다 정확히 1
  for ($bottomIndex = 0; $bottomIndex -lt $allEvents.Count; $bottomIndex++) {
    if ($allEvents[$bottomIndex].K -ne 'read-bottom') { continue }
    $beforeBottomKind = $(if ($bottomIndex -gt 0) { [string]$allEvents[$bottomIndex - 1].K } else { '(없음)' })
    if ($beforeBottomKind -ne 'read-hud') { $script:invariantProblems.Add(('{0} · ⑮ {1:0.0}초 하단 판독 바로 앞이 {2}' -f $label, [double]$allEvents[$bottomIndex].T, $beforeBottomKind)) }
  }
  foreach ($group in $groups) {
    $groupKinds = @($group.ToArray() | ForEach-Object { [string]$_.K })
    $groupBottomCount = @($groupKinds | Where-Object { $_ -eq 'read-bottom' }).Count
    $groupHeadSeconds = [double]$group[0].T
    if (($groupKinds -contains 'read-quest') -and ($groupBottomCount -gt 0)) {
      $script:invariantProblems.Add(('{0} · ⑮ {1:0.0}초 회전 - 추적기 판독 회전에 하단 판독 {2}회' -f $label, $groupHeadSeconds, $groupBottomCount))
    }
    $groupGuardFails = @($groupKinds | Where-Object { $BOTTOM_GUARD_FAIL_KINDS -contains $_ })
    if (($groupKinds -contains 'read-hud') -and (-not ($groupKinds -contains 'read-quest')) -and ($groupGuardFails.Count -eq 0) -and ($groupBottomCount -ne 1)) {
      $script:invariantProblems.Add(('{0} · ⑮ {1:0.0}초 회전 - HUD 없는 유효 회전의 하단 판독 {2}회' -f $label, $groupHeadSeconds, $groupBottomCount))
    }
  }
  # ⑯ 감지 줄(12-05): clear · reward 행은 마지막 사건 = 그 감지 줄(꼬리 = 실제 전송 수) · 바로 앞 = 하단 판독 · 1개, 그 밖의 행은 0
  $detectLogs = @($allEvents | Where-Object { ($_.K -eq 'log') -and (([string]$_.D).StartsWith($CLEAR_DETECT_LOG_HEAD, [StringComparison]::Ordinal) -or ([string]$_.D).StartsWith($REWARD_DETECT_LOG_HEAD, [StringComparison]::Ordinal)) })
  if (@('clear', 'reward') -contains $Row.Result) {
    $detectIconSent = @($allEvents | Where-Object { ($_.K -eq 'click-icon') -and ($_.D -eq 'sent') }).Count
    $detectExitSent = @($allEvents | Where-Object { ($_.K -eq 'click-exit') -and ($_.D -eq 'sent') }).Count
    $detectFormat = $(if ($Row.Result -eq 'clear') { $CLEAR_DETECT_LOG_FORMAT } else { $REWARD_DETECT_LOG_FORMAT })
    $detectExpected = $detectFormat -f $detectIconSent, $detectExitSent
    $lastEvent = $(if ($allEvents.Count -gt 0) { $allEvents[$allEvents.Count - 1] } else { $null })
    $beforeLastKind = $(if ($allEvents.Count -gt 1) { [string]$allEvents[$allEvents.Count - 2].K } else { '(없음)' })
    if (($detectLogs.Count -ne 1) -or ($null -eq $lastEvent) -or ($lastEvent.K -ne 'log') -or ([string]$lastEvent.D -cne $detectExpected) -or ($beforeLastKind -ne 'read-bottom')) {
      $script:invariantProblems.Add(('{0} · ⑯ 감지 줄 {1}개 · 마지막 사건 {2} · 그 앞 {3} (기대 [{4}])' -f $label, $detectLogs.Count, $(if ($null -ne $lastEvent) { $lastEvent.K } else { '(없음)' }), $beforeLastKind, $detectExpected))
    }
  } elseif ($detectLogs.Count -ne 0) {
    $script:invariantProblems.Add(('{0} · ⑯ 결과 {1} 인데 감지 줄 {2}개' -f $label, $Row.Result, $detectLogs.Count))
  }
}
function Invoke-CheckedRow {
  param([hashtable]$Spec)
  $checkedRow = Invoke-DeathExitRow -Spec $Spec
  Add-RowInvariantProblems $checkedRow
  return $checkedRow
}

# ── 행 시각 계산의 기준 (11-23 구현 리뷰 2 P2 - 경계 창 · 기대 시각 · 가상 상한을 캡처값으로) ──
# 캡처값: $EXIT_LIMIT(90) · $UNKNOWN_LIMIT(30) · 회전 대기 $W_FREEZE(2) · $W_MARK(0.7) · $W_POPUP(2) · $W_ICON(1.5) · $W_TURN(1). 행의 화면 전환 간격(로딩 4초 ·
#   정리 길이 C · 양보 · 실패 창 길이 등)은 시나리오 값이라 그대로 적고, 그 값과 캡처값을 더해 시각을 냅니다. 경계에 놓인 입력(게이트 · 마감 직전 회전 · 셋째 게이트)도 이 식으로 둡니다.
#   변성 검증(11-23 - 워커 사본에서 값을 바꿔 이 진리표를 돌림): 문턱 30 → 31 · 32 · 35 · 마감 90 → 91 · 100 · 문턱과 마감 둘 다(32 · 100 / 34 · 96 / 35 · 91) · 표식 0.7 → 0.5 ·
#   동결 2 → 3 · 표식과 동결 둘 다, 열한 가지 모두 §0 고정 단언만 FAIL 하고 나머지 행은 통과(경계가 값을 따라감 - 처음에 D22 · D9b, '마감 - 문턱' 홀수에서 D16b 가 걸려
#   식을 고침). 팝업 · 아이콘 · 회전 끝 대기는 시나리오의 화면 전환 시각(로딩 4초 · 양보 창 등)이 그 회전 격자에 맞물려 있어 바꾸면 고정 단언과 함께 해당 행들이 FAIL 로
#   드러납니다(측정 - 고정 단언을 뺀 FAIL 줄: 팝업 2 → 2.5 = 29 · 아이콘 1.5 → 1.2 = 5 · 회전 끝 1 → 0.8 = 44 · 1.2 = 23 · 2 = 17 · 조용히 통과하지 않음). 그 값에서 통과한
#   나머지 행이 목적을 지키는지는 재지 않았습니다 - 행을 다시 짜야 하는 값입니다
# 기본 시작(New-RowSpec): 0 사망 → 문 아이콘(보냄) → 1.0 팝업 → $W_ICON 회전에 '나가기'(보냄) → 로딩 → $W_POPUP 뒤 첫 알 수 없음 표본에서 알 수 없음 시계 생성
$T_EXIT = $W_ICON                        # 기본 '나가기' 전송 시각 (1.5)
$T_U0 = $T_EXIT + $W_POPUP               # 기본 알 수 없음 시계 생성 (3.5)
$T_GATE = $T_U0 + $UNKNOWN_LIMIT         # 기본 첫 게이트 (33.5)
$T_RECOVER = $W_FREEZE + $W_MARK         # 판독 실패 · 끊긴 정리 뒤 동결 + 탐침 복구 표식 (2.7)
function F1 { param([double]$Value) return ('{0:0.0}' -f $Value) }
function Get-GridAtOrAfter {
  # 시작 $Origin 에서 $Step 간격으로 도는 회전 머리 가운데 $Target 이상인 첫 시각 (마감 · 문턱 뒤 첫 회전)
  param([double]$Origin, [double]$Step, [double]$Target)
  return ($Origin + [Math]::Ceiling((($Target - $Origin) / $Step) - 0.000001) * $Step)
}

# D1 정상 퇴장: 로딩 4초 → 필드 2연속 → left · 정리 0 · 진단 0 (나가기 1.5초 → 로딩 3.5~5.5 → 필드 5.5 · 6.5)
$spec = New-RowSpec 'D1'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D1 정상: left · 시각 · 정리 · 게이트 진단 · 안내 줄' ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'overlay-call').Count, @(Get-RowEvents $row 'diag-gate').Count, (Get-RowLogPrefixCount $row $GATE_LOG_HEAD)) `
  ('left · {0} · 0 · 0 · 0' -f (F1 ($T_EXIT + 4 + $W_TURN)))
Check-Equal 'D1 로그: 문 아이콘 첫 클릭 줄 시각 · 필드 확인 줄 시각 (11-22 변이 훑기 보강)' ('{0} · {1}' -f (Get-RowLogTimes $row $ICON_FIRST_LOG), (Get-RowLogTimes $row $LEFT_LOG)) ('0.0 · {0}' -f (F1 ($T_EXIT + 4 + $W_TURN)))

# D2 사고 재연: '나가기' 뒤 npc 지속 → 시계 생성(3.5) + 30 = 33.5 에 안내 · 진단 · 정리 1 → 정리 20초 뒤 필드 → 다음 회전 머리(53.5) 필드 1 → 54.5 필드 2 = left
$spec = New-RowSpec 'D2'
$spec.OverlayPlan = @(@{ C = 20; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
$gateExpected = $T_GATE
Check-Equal 'D2 사고 재연: left · left 시각(정리 반환 + 1초 - 정리 뒤 곧바로 새 회전) · 정리 시각 · 진단 시각 · 안내 줄 · 정지/재개' `
  ('{0} · {1:0.0} · {2} · {3} · {4} · {5}/{6}' -f $row.Result, $row.Seconds, (Get-RowTimes $row 'overlay-call'), (Get-RowTimes $row 'diag-gate'), (Get-RowLogPrefixCount $row $GATE_LOG_HEAD), @(Get-RowEvents $row 'suspend').Count, @(Get-RowEvents $row 'resume').Count) `
  ('left · {0:0.0} · {1:0.0} · {1:0.0} · 1 · 1/1' -f ($gateExpected + 20 + $W_TURN), $gateExpected)
Check-Equal 'D2 진단 문맥 · 안내 줄 초(상수 변수)' ('{0} · {1}' -f (@(Get-RowEvents $row 'diag-gate') | ForEach-Object { $_.D }), (@($row.Logs | Where-Object { ([string]$_).StartsWith($GATE_LOG_HEAD, [StringComparison]::Ordinal) }) -join '')) ('{0} · {1}{2}초 이어져 이벤트 화면 정리를 한 번 시도합니다' -f $GATE_DIAG_CONTEXT, $GATE_LOG_HEAD, $UNKNOWN_LIMIT)

# D3 '나가기' 0회: 사망 → 문 아이콘(보냄) → 팝업 · 사망 · HUD 모두 못 읽는 화면 → 정리 0 · 90초 마감 throw (아이콘 1 · 나가기 0)
$spec = New-RowSpec 'D3'
$spec.IconAfter = @{ 1 = @(@{ D = 0.5; S = 'unread' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D3 나가기 0회: throw · 시각 · 정리 · 마감 진단 · 문구 계수' ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'overlay-call').Count, @(Get-RowEvents $row 'diag-timeout').Count, ($row.Message -replace '^.*\(', '(')) `
  ("throw · {0} · 0 · 1 · (문 아이콘 클릭 1회, '나가기' 클릭 0회)." -f (F1 (Get-GridAtOrAfter $W_ICON $W_TURN $EXIT_LIMIT)))
# 마감 문구 머리의 초는 90초 마감(30초 게이트가 아님 - 11-22 구조적 변이 2차: 문구가 게이트 초로 바뀌어도 꼬리만 보던 틈)
Check-Equal 'D3 마감 문구 머리(마감 초)' ($row.Message -replace ' \(.*$', '') ('사망 화면에서 던전 퇴장을 {0}초 안에 확인하지 못했습니다' -f $EXIT_LIMIT)

# D4 다시 무장(필드 표본): 알 수 없음 29초(3.5~31.5) → 필드 1표본(32.5) → 알 수 없음(33.5 생성) → 63.5 정리. 누적 33.5 → 0 · 62.5 → 0 · 63.5 → 1
#   (필드 표본은 첫 게이트 바로 앞 회전 = $T_GATE - $W_TURN 에 오도록 '나가기' 기준 간격을 계산)
$d4FieldAfterExit = $T_GATE - $W_TURN - $T_EXIT
$spec = New-RowSpec 'D4'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'npc' }, @{ D = $d4FieldAfterExit; S = 'field' }, @{ D = ($d4FieldAfterExit + $W_TURN); S = 'npc' }) }
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D4 필드 표본 다시 무장: 경계 시각별 정리 누적(첫 게이트 · 새 게이트 직전 · 새 게이트) · 결과' ('{0}/{1}/{2} · {3}' -f (Get-OverlayCountAt $row $T_GATE), (Get-OverlayCountAt $row ($T_GATE + $UNKNOWN_LIMIT - $W_TURN)),
    (Get-OverlayCountAt $row ($T_GATE + $UNKNOWN_LIMIT)), $row.Result) '0/0/1 · left'

# D5a 팝업 표본 다시 무장: npc 20초 뒤 팝업 1표본(21.5 - 나가기 재전송 · 2초) → 로딩(23.5 생성) → 53.5 정리
$spec = New-RowSpec 'D5a'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'npc' }, @{ D = 20; S = 'popup' }); 2 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'npc' }) }
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D5a 팝업 표본 다시 무장: 정리 시각 = 팝업 뒤 첫 알 수 없음 회전 생성(23.5) + 30 · 나가기 전송 2' ('{0} · {1}' -f (Get-RowTimes $row 'overlay-call'), @(Get-RowEvents $row 'click-exit' | Where-Object { $_.D -eq 'sent' }).Count) `
  ('{0} · 2' -f (F1 ($T_EXIT + 20 + $W_POPUP + $UNKNOWN_LIMIT)))

# D5b 사망 표본만 다시 무장: npc 20초 뒤 사망 1표본(21.5 - 문 아이콘 보냄 · 화면은 그대로 npc · 1.5초) → 23.0 생성 → 53.0 정리
$spec = New-RowSpec 'D5b'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'npc' }, @{ D = 20; S = 'death' }) }
$spec.IconAfter = @{ 1 = @(@{ D = 1.0; S = 'popup' }); 2 = @(@{ D = 0; S = 'npc' }) }
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D5b 사망 표본 다시 무장: 정리 시각 = 사망 표본 + 1.5 + 30 · 문 아이콘 2' ('{0} · {1}' -f (Get-RowTimes $row 'overlay-call'), @(Get-RowEvents $row 'click-icon').Count) `
  ('{0} · 2' -f (F1 ($T_EXIT + 20 + $W_ICON + $UNKNOWN_LIMIT)))

# D6 정리가 못 넘김(npc 그대로): 같은 연속 추가 정리 0 → 마감 = 90 + C(정리 동안 멈춤) → 그 뒤 첫 회전 머리에서 throw
$spec = New-RowSpec 'D6'
$spec.OverlayPlan = @(@{ C = 20; Return = $true; After = @(@{ D = 0; S = 'npc' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D6 못 넘김: throw · 정리 1' ('{0} · {1}' -f $row.Result, @(Get-RowEvents $row 'overlay-call').Count) 'throw · 1'
Check-Within 'D6 못 넘김: throw 시각 ∈ [90 + C, 90 + C + 1)' $row.Seconds ($EXIT_LIMIT + 20) ($EXIT_LIMIT + 20 + $W_TURN)

# D7 연속 중 양보 Y(10.5~15.0 - 생성 회전 다음 회전 이후): 알 수 없음 시계가 양보를 빼 정리 = 생성 + 30 + 4.5 = 38.0
$spec = New-RowSpec 'D7'
$spec.ActiveWindows = @(@{ From = 10.5; Until = 15.0 })
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D7 연속 중 양보: 정리 시각 = 생성 + 30 + 양보 4.5' (Get-RowTimes $row 'overlay-call') (F1 ($T_U0 + $UNKNOWN_LIMIT + (15.0 - 10.5)))

# D8 연속 중 캡처 실패(10.0~16.0 모든 캡처): 동결 회전 · 탐침 복구 다음 회전은 판독 · 정리 0, 정리 시각 = 생성 + 30 + 실패 누적(+ 회전 박자 1)
$spec = New-RowSpec 'D8'
$spec.FailWindows = @(@{ From = 10.0; Until = 16.0; Names = @() })
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
$overlayAt = $(if (@(Get-RowEvents $row 'overlay-call').Count -gt 0) { [double](Get-RowEvents $row 'overlay-call')[0].T } else { -1 })
Check-Equal 'D8 연속 중 캡처 실패: left · 정리 1 · 실패 누적 > 0' ('{0} · {1} · {2}' -f $row.Result, @(Get-RowEvents $row 'overlay-call').Count, ($row.FailSeconds -gt 0)) 'left · 1 · True'
Check-Within 'D8 정리 시각 ∈ [생성 + 30 + 실패 누적, + 1)' $overlayAt ($T_U0 + $UNKNOWN_LIMIT + $row.FailSeconds) ($T_U0 + $UNKNOWN_LIMIT + $row.FailSeconds + $W_TURN)

# D9 마감 멈춤(이중 가산 · 누락 없음): 게이트 전 양보 4.5 · 정리 C 20(안쪽 양보 6 · 안쪽 실패 4) · npc 그대로 → throw ∈ [90 + 4.5 + 20, +1)
#   (이중 가산 변이 = + 10 · 멈춤 누락 변이 = C 대신 10 - C > Yin + Fin · 90 + Ypre + Yin + Fin > 게이트 + C 라 세 값이 갈림)
$spec = New-RowSpec 'D9'
$spec.ActiveWindows = @(@{ From = 10.5; Until = 15.0 })
$spec.OverlayPlan = @(@{ C = 20; Yin = 6; Fin = 4; Return = $true; After = @(@{ D = 0; S = 'npc' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D9 마감 멈춤: throw · 정리 1' ('{0} · {1}' -f $row.Result, @(Get-RowEvents $row 'overlay-call').Count) 'throw · 1'
Check-Within 'D9 throw 시각 ∈ [90 + Ypre + C, + 1)' $row.Seconds ($EXIT_LIMIT + (15.0 - 10.5) + 20) ($EXIT_LIMIT + (15.0 - 10.5) + 20 + $W_TURN)

# D9b 정리가 캡처 실패 중에 반환(끝 3초 실패 · 원인 minimized) → 재개 → 동결 → 탐침 실패 창(53.5~57.5) 뒤 복구 → throw ∈ [90 + C + f2, +1) (f2 = 재개 뒤 실패 4초)
$spec = New-RowSpec 'D9b'
$spec.OverlayPlan = @(@{ C = 20; Tail = 3; Return = $true; After = @(@{ D = 0; S = 'npc' }) })
$spec.FailWindows = @(@{ From = ($T_GATE + 20); Until = ($T_GATE + 20 + 4); Names = @('probe') })   # 정리 반환(게이트 + C) 뒤 4초
$row = Invoke-CheckedRow $spec
Check-Equal 'D9b 실패 중 반환: throw · 정리 1' ('{0} · {1}' -f $row.Result, @(Get-RowEvents $row 'overlay-call').Count) 'throw · 1'
$d9bFail2 = [Math]::Ceiling(4 / $W_FREEZE) * $W_FREEZE   # 재개 뒤 실패 = 실패 창 4초를 덮는 동결 수 × 동결 대기 (변성 검증: 동결 3초면 6초)
Check-Within 'D9b throw 시각 ∈ [90 + C + f2(4), + 1)' $row.Seconds ($EXIT_LIMIT + 20 + $d9bFail2) ($EXIT_LIMIT + 20 + $d9bFail2 + $W_TURN)

# D10 섞인 모양(게이트가 열리지 않는 화면 - '나가기' 전 알 수 없음): 동결 되돌림이 있으면 만료가 오지 않음(가상 시각 상한)
# (가) 복구 → 곧 실패(판독 비용 0 - 팝업 제목 판독마다 실패): 회전 셋(실패 0초 · 동결 2초 · 복구 0.7초)마다 예산 0.7초 → 약 347초
$spec = New-RowSpec 'D10a'
$spec.Timeline = @(@{ D = 0; S = 'unread' })
$spec.FailEvery = @{ Name = 'popup'; Every = 1 }
$spec.Limit = [Math]::Ceiling($EXIT_LIMIT / $W_MARK * ($W_FREEZE + $W_MARK)) + 100   # 기대 벽시계(90 ÷ 0.7 × 2.7 ≈ 347) + 여유
$row = Invoke-CheckedRow $spec
Check-Equal 'D10a 복구 → 곧 실패: throw(유한 종료 - 옛 되돌림이면 상한)' $row.Result 'throw'
Check-Within 'D10a 실패를 뺀 시각 ∈ [90, 90 + 1)' ($row.Seconds - $row.FailSeconds) $EXIT_LIMIT ($EXIT_LIMIT + $W_TURN)
# (나) 실패 회전 · 유효 회전 교대(팝업 제목 판독 2번에 1번 실패): 주기 예산 1.7초 · 벽시계 3.7초 → 약 196초
$spec = New-RowSpec 'D10b'
$spec.Timeline = @(@{ D = 0; S = 'unread' })
$spec.FailEvery = @{ Name = 'popup'; Every = 2 }
$spec.Limit = [Math]::Ceiling($EXIT_LIMIT / ($W_MARK + $W_TURN) * ($W_FREEZE + $W_MARK + $W_TURN)) + 100   # 기대 벽시계(90 ÷ 1.7 × 3.7 ≈ 196) + 여유
$row = Invoke-CheckedRow $spec
Check-Equal 'D10b 실패 · 유효 교대: throw' $row.Result 'throw'
Check-Within 'D10b 실패를 뺀 시각 ∈ [90, 90 + 2)' ($row.Seconds - $row.FailSeconds) $EXIT_LIMIT ($EXIT_LIMIT + 2 * $W_TURN)

# D11 만료 판정의 탐침이 실패 → 동결 → 복구한 다음 회전의 만료 판정이 곧바로 탐침 → 진단 → throw (옛 되돌림이면 새 90초를 받음)
$spec = New-RowSpec 'D11'
$spec.Timeline = @(@{ D = 0; S = 'unread' })
$spec.FailWindows = @(@{ From = $EXIT_LIMIT; Until = ($EXIT_LIMIT + 5); Names = @('probe') })   # 마감 회전부터 5초
$row = Invoke-CheckedRow $spec
#   (화면이 처음부터 unread 라 회전 머리는 $W_TURN 격자 - 90.0 만료 → 탐침 실패 90 · 92 · 94 → 96.0 복구 → 그 회전 만료 판정에서 throw = 마감 + 실패 창을 덮는 동결 수 × 2초)
Check-Equal 'D11 만료 탐침 실패: throw · 시각(복구 회전에서 곧바로) · 복구 뒤 판독 0' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, @($row.Events | Where-Object { ([double]$_.T -gt ($EXIT_LIMIT + 5)) -and ($_.K -like 'read-*') }).Count) `
  ('throw · {0} · 0' -f (F1 ($EXIT_LIMIT + [Math]::Ceiling(5 / $W_FREEZE) * $W_FREEZE)))

# D12 정리 모의가 Space 를 보냄 → 허용(정리 안) · 사망 퇴장 본문 키 0 (불변식 ⑤)
$spec = New-RowSpec 'D12'
$spec.OverlayPlan = @(@{ C = 20; Space = $true; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D12 정리 안 Space: left · 키 1 (정리 호출 안)' ('{0} · {1}' -f $row.Result, @(Get-RowEvents $row 'key').Count) 'left · 1'

# D13 stay 두 갈래 보존: 나가기 전 필드 2연속 · 던전 안 2연속 → stay · 정리 0
$spec = New-RowSpec 'D13a'
$spec.IconAfter = @{ 1 = @(@{ D = 0.5; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D13a 나가기 전 필드 2연속: stay · 시각 · 정리' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'overlay-call').Count) ('stay · {0} · 0' -f (F1 ($W_ICON + $W_TURN)))
$spec = New-RowSpec 'D13b'
$spec.IconAfter = @{ 1 = @(@{ D = 0.5; S = 'inside' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D13b 나가기 전 던전 안 2연속: stay · 시각 · 정리' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'overlay-call').Count) ('stay · {0} · 0' -f (F1 ($W_ICON + $W_TURN)))

# D14 '나가기' 뒤 던전 안 지속: 안내 1회 · 정리 0(HUD 표본은 알 수 없음이 아님) · 90초 throw
$spec = New-RowSpec 'D14'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'inside' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D14 나가기 뒤 던전 안: throw · 정리 · 던전 안 안내' ('{0} · {1} · {2}' -f $row.Result, @(Get-RowEvents $row 'overlay-call').Count, (Get-RowLogCount $row "[[]안내] '나가기' 전송*")) 'throw · 0 · 1'
# 안내 줄 문구 · 시각 (11-22 변이 훑기 보강 - 경과 초 계산을 바꿔도 통과하던 틈): '나가기' 1.5 → 로딩 → 던전 안 5.5 · 6.5(둘째 표본) = 마지막 전송 5초 전
$d14LogAt = (Get-GridAtOrAfter $T_U0 $W_TURN ($T_EXIT + 4)) + $W_TURN   # 던전 안 둘째 표본(6.5)
Check-Equal 'D14 던전 안 안내 줄 문구 · 시각' (Get-RowLogTimes $row ("[안내] '나가기' 전송(1회, 마지막 {0}초 전) 뒤에도 던전 안 화면(HUD + 던전 목표 2연속) - 전환 대기를 계속합니다 (관측용)" -f [int]($d14LogAt - $T_EXIT))) (F1 $d14LogAt)

# D15 같은 회전 복구(HUD 가드에서만): 시계가 이미 만료된 회전(33.5)에 HUD 일반 캡처 실패 → 이진화 성공 → 그 회전 정리 0 → 다음 회전(같은 시각)에서 1
$spec = New-RowSpec 'D15'
$spec.FailWindows = @(@{ From = $T_GATE; Until = ($T_GATE + 0.1); Names = @('hud'); Count = 1 })   # 알 수 없음 시계가 만료된 바로 그 회전
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
$hudFail = @(Get-RowEvents $row 'hud-fail')
$overlayCall = @(Get-RowEvents $row 'overlay-call')
$sameGroup = $false
foreach ($group in @(Get-RowTurnGroups $row)) { $groupIds = @($group | ForEach-Object { $_.I }); if (($hudFail.Count -gt 0) -and ($overlayCall.Count -gt 0) -and ($groupIds -contains $hudFail[0].I) -and ($groupIds -contains $overlayCall[0].I)) { $sameGroup = $true } }
Check-Equal 'D15 HUD 가드 같은 회전 복구: hud 실패 1 · 정리 1 · 같은 회전 아님 · left' ('{0} · {1} · {2} · {3}' -f $hudFail.Count, $overlayCall.Count, $sameGroup, $row.Result) '1 · 1 · False · left'
# 실패 회전은 알 수 없음 시계를 건드리지 않음 - 정리는 같은 시각 다음 회전(33.5) 그대로 (11-22 구조적 변이 보강: 실패 가드에서 시계를 지우면 63.5 로 밀리고도 left)
Check-Equal 'D15 정리 시각(실패 회전이 알 수 없음 시계를 지우지 않음)' (Get-RowTimes $row 'overlay-call') (F1 $T_GATE)

# D16a 판독 중 만료(R ≤ 0): 팝업 '나가기' 를 늦게 찾음(57.5) → 59.5 생성 → 89.5 회전의 HUD 판독에 1초 → 90.5 에 시계 만료지만 90초도 만료 → 정리 0 → 91.5 throw
#   (게이트가 마감 0.5초 앞에 오도록 '나가기' 를 '마감 - 0.5 - 문턱 - 팝업 대기' 에 둠 - 글자는 그 회전 0.5초 앞에 나타남. '나가기' 는 팝업 회전(아이콘 대기 뒤 팝업 대기
#    간격 = $W_ICON + k × $W_POPUP)에만 보내므로, 그 시각이 격자에 안 놓이면(지금 대기에서 '마감 - 문턱' 이 홀수) 팝업 앞에 알 수 없음(npc) 한 회전($W_TURN -
#    아직 '나가기' 전이라 시계 없음)을 끼워 격자를 옮김. 둘 다 안 놓이면 전제 FAIL (11-23 보내기 전 점검: 옛 행은 문턱 31 · 35 · 마감 91 에서 D16b 만 FAIL 했음 -
#    '나가기' 가 다음 팝업 회전으로 밀려 게이트가 마감 뒤로 감)
$d16ExitAt = $EXIT_LIMIT - 0.5 - $UNKNOWN_LIMIT - $W_POPUP     # '나가기' 전송(57.5)
$d16GateAt = $d16ExitAt + $W_POPUP + $UNKNOWN_LIMIT            # 게이트 회전(89.5 = 마감 - 0.5)
$d16Lead = $null                                               # 팝업 앞에 끼울 알 수 없음 회전 길이(0 또는 $W_TURN)
foreach ($lead in @(0.0, $W_TURN)) {
  $popupSteps = ($d16ExitAt - $W_ICON - $lead) / $W_POPUP
  if (($null -eq $d16Lead) -and ($popupSteps -ge 1) -and ([Math]::Abs($popupSteps - [Math]::Round($popupSteps)) -lt 0.000001)) { $d16Lead = $lead }
}
Check-Equal "D16 전제: '나가기' 시각이 팝업 회전 격자 위(그대로, 또는 알 수 없음 한 회전으로 옮겨)" ($null -ne $d16Lead) $true
function New-D16IconScreens {
  # D16a · D16b 가 함께 쓰는 문 아이콘 뒤 화면 일정(행마다 새 배열)
  $screens = @(@{ D = 1.0; S = 'popup-noword' })
  if ($d16Lead -gt 0) { $screens = @(@{ D = 1.0; S = 'npc' }, @{ D = ($W_ICON + $d16Lead - 0.5); S = 'popup-noword' }) }
  return @($screens + @(@{ D = ($d16ExitAt - 0.5); S = 'popup' }))
}
$spec = New-RowSpec 'D16a'
$spec.IconAfter = @{ 1 = @(New-D16IconScreens) }
$spec.ReadCosts = @(@{ Name = 'hud'; From = ($d16GateAt - 0.5); Until = ($d16GateAt + 0.5); Ms = 1000 })
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D16a 판독 중 만료: throw · 정리 0 · 마감 진단 1 · 시각' ('{0} · {1} · {2} · {3:0.0}' -f $row.Result, @(Get-RowEvents $row 'overlay-call').Count, @(Get-RowEvents $row 'diag-timeout').Count, $row.Seconds) `
  ('throw · 0 · 1 · {0}' -f (F1 ($d16GateAt + 1.0 + $W_TURN)))
# D16b 남은 0.5초(R > 0): 89.5 정리(C 10) → 99.5 재개(마감 100.0) → 필드 1표본 → 100.5 throw · left 0 (경계에서 정리는 성공을 보장하지 않음)
#   설계 5.3 의 'R = 1~2초' 는 실기(판독 1회전 + 1초)의 값입니다 - 판독 비용 0 인 이 하니스에서는 R ≤ 1 이면 throw(만료 판정 -ge), R ∈ (1, 2] 이면 left 라
#   같은 경계('남은 시간 < 필드 확인 2표본')를 R 0.5 로 잡습니다 (11-23 사전 리뷰)
$spec = New-RowSpec 'D16b'
$spec.IconAfter = @{ 1 = @(New-D16IconScreens) }
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D16b 남은 0.5초: throw · 정리 1 · 정리 시각 · throw 시각' ('{0} · {1} · {2} · {3:0.0}' -f $row.Result, @(Get-RowEvents $row 'overlay-call').Count, (Get-RowTimes $row 'overlay-call'), $row.Seconds) `
  ('throw · 1 · {0} · {1}' -f (F1 $d16GateAt), (F1 ($d16GateAt + 10 + $W_TURN)))

# D17 '나가기' user-active 생략: 사망 → 아이콘(보냄) → 팝업 → '나가기' 생략(양보 1초) → 사용자가 직접 닫아 npc → 전송 0 이라 시계 0 · 정리 0 · 90초 throw
$spec = New-RowSpec 'D17'
$spec.IconAfter = @{ 1 = @(@{ D = 1.0; S = 'popup' }, @{ D = 2.0; S = 'npc' }) }
$spec.ExitPlan = @('user-active')
$row = Invoke-CheckedRow $spec
Check-Equal 'D17 나가기 생략: throw · 정리 0 · 문구 계수' ('{0} · {1} · {2}' -f $row.Result, @(Get-RowEvents $row 'overlay-call').Count, ($row.Message -replace '^.*\(', '(')) "throw · 0 · (문 아이콘 클릭 1회, '나가기' 클릭 0회)."

# D18 두 번째 정리(다시 무장 뒤): 33.5 정리 1(C 10 · npc 그대로) → 48.5 필드 1표본 → 49.5 생성 → 79.5 정리 2 → 필드 → left. 누적 44/78.5/79.5 = 1/1/2 · 안내 · 진단 각 2
$spec = New-RowSpec 'D18'
$spec.OverlayPlan = @(
  @{ C = 10; Attempts = 12; Return = $true; After = @(@{ D = 0; S = 'npc' }, @{ D = 5; S = 'field' }, @{ D = (5 + $W_TURN); S = 'npc' }) }
  @{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
$d18Gate2 = $T_GATE + 10 + 5 + $W_TURN + $UNKNOWN_LIMIT   # 첫 정리 반환 + 필드 표본 5초 뒤 다음 회전에 생성 + 30 (79.5)
Check-Equal 'D18 두 번째 정리: 누적(첫 정리 뒤 · 둘째 게이트 직전 · 둘째 게이트) · 결과 · 안내 · 진단 · 다시 시도 줄' ('{0}/{1}/{2} · {3} · {4} · {5} · {6}' -f (Get-OverlayCountAt $row ($T_GATE + 10.5)), (Get-OverlayCountAt $row ($d18Gate2 - $W_TURN)),
    (Get-OverlayCountAt $row $d18Gate2), $row.Result, (Get-RowLogPrefixCount $row $GATE_LOG_HEAD), @(Get-RowEvents $row 'diag-gate').Count, (Get-RowLogPrefixCount $row $RETRY_LOG)) '1/1/2 · left · 2 · 2 · 0'
# 다시 무장한 새 연속의 정리는 0 부터(첫 연속이 12회를 썼어도) - 설계 v1.4 14.2
Check-Equal 'D18 정리 시작 시도 수(연속마다 0 부터)' ((@(Get-RowEvents $row 'overlay-call') | ForEach-Object { $_.D }) -join ',') '0,0'

# D19 정리가 HUD 1표본 뒤 반환했지만 사망 퇴장은 그 깜빡임을 못 봄 → 같은 연속 → 추가 정리 0 → throw ∈ [90 + C, +1)
$spec = New-RowSpec 'D19'
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'npc' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D19 정리 반환 뒤 시도 소진: throw · 정리 1' ('{0} · {1}' -f $row.Result, @(Get-RowEvents $row 'overlay-call').Count) 'throw · 1'
Check-Within 'D19 throw 시각 ∈ [90 + C, +1)' $row.Seconds ($EXIT_LIMIT + 10) ($EXIT_LIMIT + 10 + $W_TURN)

# D20 정리가 진입 판정 참으로 곧바로 반환(C 0 · $false) → 다음 표본부터 알 수 없음 → 정리 1 · 진단 1 · throw 90.5
$spec = New-RowSpec 'D20'
$spec.OverlayPlan = @(@{ C = 0; Return = $false })
$row = Invoke-CheckedRow $spec
Check-Equal 'D20 곧바로 반환: throw · 정리 1 · 진단 1 · 시각' ('{0} · {1} · {2} · {3:0.0}' -f $row.Result, @(Get-RowEvents $row 'overlay-call').Count, @(Get-RowEvents $row 'diag-gate').Count, $row.Seconds) `
  ('throw · 1 · 1 · {0}' -f (F1 (Get-GridAtOrAfter $T_U0 $W_TURN $EXIT_LIMIT)))

# D21 던전 안 다시 무장 정확 경계: 알 수 없음 28초(3.5~30.5) → 던전 안 1표본(31.5) → HUD 없는 던전 안(32.5 생성) → 62.5 정리 (1초 만에 정리 = 변이)
#   (던전 안 표본은 첫 게이트 두 회전 앞(31.5) · 바로 다음 회전(32.5)부터 HUD 없는 던전 안 = 생성)
$d21InsideAfterExit = $T_GATE - 2 * $W_TURN - $T_EXIT
$spec = New-RowSpec 'D21'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'npc' }, @{ D = $d21InsideAfterExit; S = 'inside' }, @{ D = ($d21InsideAfterExit + $W_TURN); S = 'inside-nohud' }) }
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D21 던전 안 표본 다시 무장: 정리 시각 = 32.5 + 30 · 진단 1 · 결과' ('{0} · {1} · {2}' -f (Get-RowTimes $row 'overlay-call'), @(Get-RowEvents $row 'diag-gate').Count, $row.Result) `
  ('{0} · 1 · left' -f (F1 ($T_GATE - $W_TURN + $UNKNOWN_LIMIT)))

# D22 셋째 연속: 정리 2회(33.5 · 71.5) 뒤 다시 무장 → 알 수 없음 → 주 마감이 먼저(정리 2 · throw 100.5)
$d22Gate2 = $T_GATE + 5 + 2 + $W_TURN + $UNKNOWN_LIMIT   # 첫 정리 반환 + 필드 표본 2초 뒤 다음 회전에 생성 + 30 (71.5)
#   둘째 정리 뒤 필드 표본까지의 간격: 셋째 게이트가 '멈춘 10초를 더한 마감' 보다 9.5초 늦게 오도록(주 마감이 먼저 - 이 행의 경계). 지금 값에서는 2
#   (변성 검증에서 마감만 100 으로 늘리자 셋째 게이트 109.5 가 마감 110 보다 먼저 와 정리가 한 번 더 났음 - 경계를 마감 · 문턱 식으로)
$d22FieldAfter2 = [Math]::Max(2, ($EXIT_LIMIT + 10 + 9.5) - ($d22Gate2 + 5 + $W_TURN + $UNKNOWN_LIMIT))
$spec = New-RowSpec 'D22'
$spec.OverlayPlan = @(
  @{ C = 5; Return = $true; After = @(@{ D = 0; S = 'npc' }, @{ D = 2; S = 'field' }, @{ D = (2 + $W_TURN); S = 'npc' }) }
  @{ C = 5; Return = $true; After = @(@{ D = 0; S = 'npc' }, @{ D = $d22FieldAfter2; S = 'field' }, @{ D = ($d22FieldAfter2 + $W_TURN); S = 'npc' }) })
$row = Invoke-CheckedRow $spec
$d22Throw = Get-GridAtOrAfter ($d22Gate2 + 5) $W_TURN ($EXIT_LIMIT + 5 + 5)   # 둘째 정리 반환 뒤 회전 가운데 멈춘 10초를 더한 마감 이상 첫 회전 (100.5)
Check-Equal 'D22 셋째 연속: throw · 정리 시각 · throw 시각' ('{0} · {1} · {2:0.0}' -f $row.Result, (Get-RowTimes $row 'overlay-call'), $row.Seconds) ('throw · {0},{1} · {2}' -f (F1 $T_GATE), (F1 $d22Gate2), (F1 $d22Throw))

# D23a 판독 경로 창 좌표(분류 전 - 팝업 제목 판독에서 실패 등록 · gameWindowGone · 공용 판독 문구) → catch → 다음 회전 동결
#   (가) 게임 종료면 Test-SafeStopDuringCaptureFail 코드 4 센티널 (나) 창이 돌아오면 탐침 복구 → 표식 회전 → 이어서 정리 · left
$d23FailAt = $T_U0 + 17 * $W_TURN   # 알 수 없음 연속 가운데 회전(20.5)
$spec = New-RowSpec 'D23a-가'
$spec.FailWindows = @(@{ From = $d23FailAt; Until = ($d23FailAt + 0.1); Names = @('popup'); Count = 1; Cause = 'gameWindowGone'; Throw = $READ_TEXT_MSG })
$spec.GameExitOnFreeze = $true
$row = Invoke-CheckedRow $spec
Check-Equal 'D23a(가) 판독 경로 → 게임 종료: 코드 4 센티널 · 정리 0 · 시각' ('{0} · {1} · {2:0.0}' -f $row.Result, @(Get-RowEvents $row 'overlay-call').Count, $row.Seconds) ('exit4 · 0 · {0}' -f (F1 $d23FailAt))
$spec = New-RowSpec 'D23a-나'
$spec.FailWindows = @(@{ From = $d23FailAt; Until = ($d23FailAt + 0.1); Names = @('popup'); Count = 1; Cause = 'gameWindowGone'; Throw = $READ_TEXT_MSG })
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
$overlayAt = $(if (@(Get-RowEvents $row 'overlay-call').Count -gt 0) { [double](Get-RowEvents $row 'overlay-call')[0].T } else { -1 })
Check-Equal 'D23a(나) 판독 경로 → 복구: left · 정리 1' ('{0} · {1}' -f $row.Result, @(Get-RowEvents $row 'overlay-call').Count) 'left · 1'
Check-Within 'D23a(나) 정리 시각 ∈ [생성 + 30 + 실패 누적, +1) (알 수 없음 시계는 catch · 동결을 넘어 유지)' $overlayAt ($T_U0 + $UNKNOWN_LIMIT + $row.FailSeconds) ($T_U0 + $UNKNOWN_LIMIT + $row.FailSeconds + $W_TURN)

# D23b 클릭 경로 플래그 거짓(기록 행 - 규칙 15 밖, 1절 카드 · 선례 N4-L3″): 유효한 사망 표본 뒤 문 아이콘 클릭이 등록 없이 클릭 경로 문구 → 재throw
#   (등록 없음은 클릭 모의의 기본 - 실물 클릭 경로와 같음)
$spec = New-RowSpec 'D23b'
$spec.FailWindows = @(@{ From = 0; Until = 1; Names = @('icon'); Throw = $CLICK_RECT_MSG })
$spec.ExpectedThrow = $CLICK_RECT_MSG
$row = Invoke-CheckedRow $spec
Check-Equal 'D23b 클릭 경로 플래그 거짓: throw · 문구 그대로' ('{0} · {1}' -f $row.Result, $row.Message) ('throw · {0}' -f $CLICK_RECT_MSG)

# D23c 클릭 경로 수용(정리 안): 정리 1회째가 안쪽 판독에서 실패 등록(gameWindowGone) 뒤 클릭 경로 문구 → 재개 → catch → 동결 → 복구 → 다시 시도(진단 추가 0) → left
$spec = New-RowSpec 'D23c'
$spec.OverlayPlan = @(
  @{ C = 5; Throw = $CLICK_RECT_MSG; ThrowRegister = $true }
  @{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D23c 정리 안 클릭 경로 수용: left · 정리 호출/반환 · 진단 · 안내 · 다시 시도 · 정지/재개' ('{0} · {1}/{2} · {3} · {4} · {5} · {6}/{7}' -f $row.Result, @(Get-RowEvents $row 'overlay-call').Count, @(Get-RowEvents $row 'overlay-return').Count,
    @(Get-RowEvents $row 'diag-gate').Count, (Get-RowLogPrefixCount $row $GATE_LOG_HEAD), (Get-RowLogPrefixCount $row $RETRY_LOG), @(Get-RowEvents $row 'suspend').Count, @(Get-RowEvents $row 'resume').Count) 'left · 2/1 · 1 · 1 · 1 · 2/2'

# D24 조건 불일치 재throw: 같은 문구인데 (가) 실패 등록 없음(플래그 거짓) (나) 등록했지만 원인 minimized
$spec = New-RowSpec 'D24-가'
$spec.FailWindows = @(@{ From = $d23FailAt; Until = ($d23FailAt + 0.1); Names = @('popup'); Count = 1; NoRegister = $true; Throw = $READ_TEXT_MSG })
$spec.ExpectedThrow = $READ_TEXT_MSG
$row = Invoke-CheckedRow $spec
Check-Equal 'D24(가) 플래그 거짓: throw · 문구' ('{0} · {1}' -f $row.Result, $row.Message) ('throw · {0}' -f $READ_TEXT_MSG)
$spec = New-RowSpec 'D24-나'
$spec.FailWindows = @(@{ From = $d23FailAt; Until = ($d23FailAt + 0.1); Names = @('popup'); Count = 1; Cause = 'minimized'; Throw = $READ_TEXT_MSG })
$spec.ExpectedThrow = $READ_TEXT_MSG
$row = Invoke-CheckedRow $spec
Check-Equal 'D24(나) 원인 불일치: throw · 문구' ('{0} · {1}' -f $row.Result, $row.Message) ('throw · {0}' -f $READ_TEXT_MSG)

# D25 다른 예외 재throw: 사망 판독에서 다른 문구(실패 중 · gameWindowGone 이어도)
$spec = New-RowSpec 'D25'
$spec.FailWindows = @(@{ From = 0; Until = 0.1; Names = @('death'); Count = 1; Cause = 'gameWindowGone'; Throw = '게임 창이 최소화되어 있습니다.' })
$spec.ExpectedThrow = '게임 창이 최소화되어 있습니다.'
$row = Invoke-CheckedRow $spec
Check-Equal 'D25 다른 문구: throw · 문구' ('{0} · {1}' -f $row.Result, $row.Message) 'throw · 게임 창이 최소화되어 있습니다.'

# D26 정리 안 창 좌표 throw → 다시 시작(확인 라운드 1 P1): 1회째 33.5~38.5 에 공용 판독 문구 → 재개 → catch → 동결 2초 → 복구 → 표식 0.7초 → 41.2 다시 시도 → 51.2 반환(필드) → 52.2 left
$spec = New-RowSpec 'D26'
$spec.OverlayPlan = @(
  @{ C = 5; Throw = $READ_TEXT_MSG; ThrowRegister = $true }
  @{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D26 정리 안 판독 경로 → 다시 시작: left · left 시각 · 정리 시각 · 반환 · 진단 · 안내 · 다시 시도 · 정지/재개' ('{0} · {1:0.0} · {2} · {3} · {4} · {5} · {6} · {7}/{8}' -f $row.Result, $row.Seconds, (Get-RowTimes $row 'overlay-call'),
    @(Get-RowEvents $row 'overlay-return').Count, (Get-RowTimes $row 'diag-gate'), (Get-RowLogPrefixCount $row $GATE_LOG_HEAD), (Get-RowLogPrefixCount $row $RETRY_LOG), @(Get-RowEvents $row 'suspend').Count, @(Get-RowEvents $row 'resume').Count) `
  ('left · {0} · {1},{2} · 1 · {1} · 1 · 1 · 2/2' -f (F1 ($T_GATE + 5 + $T_RECOVER + 10 + $W_TURN)), (F1 $T_GATE), (F1 ($T_GATE + 5 + $T_RECOVER)))
# D26b 정리가 throw 한 뒤 던전 안이 이어짐(다시 시작 없음) - 재개가 finally 에 없으면 시계가 멈춘 채 마감이 오지 않음(가상 시각 상한). 정상: throw ∈ [90 + C + 동결 2, +1)
$spec = New-RowSpec 'D26b'
$spec.OverlayPlan = @(@{ C = 5; Throw = $READ_TEXT_MSG; ThrowRegister = $true; After = @(@{ D = 0; S = 'inside' }) })
$spec.Limit = ($EXIT_LIMIT + 160)   # 재개가 빠지면 마감이 오지 않아 이 상한에 걸림(250)
$row = Invoke-CheckedRow $spec
Check-Equal 'D26b 정리 throw 뒤 다시 시작 없음: throw · 정리 1 · 재개 1' ('{0} · {1} · {2}' -f $row.Result, @(Get-RowEvents $row 'overlay-call').Count, @(Get-RowEvents $row 'resume').Count) 'throw · 1 · 1'
Check-Within 'D26b throw 시각 ∈ [90 + C + 동결, +1)' $row.Seconds ($EXIT_LIMIT + 5 + $row.FailSeconds) ($EXIT_LIMIT + 5 + $row.FailSeconds + $W_TURN)

# ── 11-22 변이 훑기 보강 행 (설계 5.3 표 밖 - 옛 함수부터의 갈래인데 위 행들이 모두 사망 화면으로 시작하고 '나가기' 글자를 늘 찾아서 덮지 못하던 틈) ──
# D27 첫 표본이 던전 안(사망 화면이 이미 사라짐 - 사용자 직접 부활 등): 2연속 = 'stay' · 클릭 0. 함수 첫머리 연속 수 초기화가 없으면 부르는 쪽 값(오염 1)이 새어 첫 표본에서 'stay'
$spec = New-RowSpec 'D27'
$spec.Timeline = @(@{ D = 0; S = 'inside' })
$row = Invoke-CheckedRow $spec
Check-Equal 'D27 첫 표본 던전 안: stay · 시각(두 번째 표본) · 아이콘 · 나가기 · 정리' ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'click-icon').Count, @(Get-RowEvents $row 'click-exit').Count, @(Get-RowEvents $row 'overlay-call').Count) ('stay · {0} · 0 · 0 · 0' -f (F1 $W_TURN))
# D28 첫 표본이 필드('나가기' 전 - 보스 이펙트가 추적기를 덮은 오판 등): 2연속이어도 퇴장 확정이 아니라 'stay'
$spec = New-RowSpec 'D28'
$spec.Timeline = @(@{ D = 0; S = 'field' })
$row = Invoke-CheckedRow $spec
Check-Equal 'D28 첫 표본 필드(나가기 전): stay · 시각 · 아이콘 · 나가기 · 정리' ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'click-icon').Count, @(Get-RowEvents $row 'click-exit').Count, @(Get-RowEvents $row 'overlay-call').Count) `
  ('stay · {0} · 0 · 0 · 0' -f (F1 $W_TURN))
# D29 퇴장 팝업에서 '나가기' 글자를 5회 못 찾음 → 3회째에만 경고 1줄 · 그동안 문 아이콘을 다시 누르지 않음(팝업 회전은 곧바로 다음 회전) → 글자 찾음 → 필드 = left
#   (아이콘 0 → 1.5 · 3.5 · 5.5(경고) · 7.5 · 9.5 못 찾음 → 11.5 '나가기' → 로딩 → 15.5 · 16.5 필드 = left)
$POPUP_MISS_WARNING = "[경고] 퇴장 확인 팝업에서 '나가기' 글자를 3회 찾지 못했습니다 - 계속 시도합니다"
$spec = New-RowSpec 'D29'
$spec.IconAfter = @{ 1 = @(@{ D = 1.0; S = 'popup-noword' }, @{ D = 10.0; S = 'popup' }) }
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
$d29ExitAt = Get-GridAtOrAfter $T_EXIT $W_POPUP 10.0   # 글자가 나타난(10.0) 뒤 첫 팝업 회전(11.5)
Check-Equal 'D29 글자 못 찾음 5회: left · 시각 · 나가기 시각 · 아이콘 · 탐색 수 · 경고 줄' ('{0} · {1:0.0} · {2} · {3} · {4} · {5}' -f $row.Result, $row.Seconds, (Get-RowTimes $row 'click-exit'), @(Get-RowEvents $row 'click-icon').Count, @(Get-RowEvents $row 'find-exit').Count,
    (@($row.Logs | Where-Object { ([string]$_).StartsWith('[경고] 퇴장 확인 팝업에서', [StringComparison]::Ordinal) }) -join ' | ')) `
  ("left · {0} · {1} · 1 · {2} · {3}" -f (F1 ($d29ExitAt + 4 + $W_TURN)), (F1 $d29ExitAt), ((($d29ExitAt - $T_EXIT) / $W_POPUP) + 1), $POPUP_MISS_WARNING)
# D30 '나가기' 글자 탐색의 캡처가 실패(등록)한 회전: 못 찾음으로 세지 않고 2초도 쉬지 않고 곧바로 다음 회전 동결 → 탐침 복구 → 표식 회전 700ms → 다시 읽어 '나가기'
#   (1.5 팝업 · 탐색 실패 → 1.5 동결(2초) → 3.5 탐침 복구 · 표식 회전 → 4.2 '나가기' → 로딩 → 8.2 · 9.2 필드 = left)
$spec = New-RowSpec 'D30'
$spec.FailWindows = @(@{ From = $T_EXIT; Until = ($T_EXIT + 0.1); Names = @('exitword'); Count = 1 })
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D30 글자 탐색 캡처 실패: left · 시각 · 나가기 시각 · 탐색 실패 · 동결 회전 시각 · 경고 줄' ('{0} · {1:0.0} · {2} · {3} · {4} · {5}' -f $row.Result, $row.Seconds, (Get-RowTimes $row 'click-exit'), @(Get-RowEvents $row 'exitword-fail').Count, (Get-RowTimes $row 'freeze'),
    @($row.Logs | Where-Object { ([string]$_).StartsWith('[경고] 퇴장 확인 팝업에서', [StringComparison]::Ordinal) }).Count) `
  ('left · {0} · {1} · 1 · {2} · 0' -f (F1 ($T_EXIT + $T_RECOVER + 4 + $W_TURN)), (F1 ($T_EXIT + $T_RECOVER)), (F1 $T_EXIT))
# D31 문 아이콘을 눌러도 퇴장 팝업이 안 뜸(1908 문 아이콘 좌표 미실측 꼴 - 실기 절차의 '수정이 적용되지 않는 갈래' 줄) → 1.5초마다 다시 누름 · 첫 클릭 줄 1 · 3회마다 경고 →
#   7번째 클릭 뒤 팝업 → '나가기' → 필드 = left (아이콘 0 · 1.5 · 3.0(경고 3) · 4.5 · 6.0 · 7.5(경고 6) · 9.0 → 10.0 팝업 → 10.5 '나가기' → 로딩 → 14.5 · 15.5 필드)
$spec = New-RowSpec 'D31'
$spec.IconAfter = @{ 7 = @(@{ D = 1.0; S = 'popup' }) }
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D31 아이콘 7회: left · 시각 · 아이콘 시각 · 첫 클릭 줄 · 경고 줄(시각:문구)' ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds, (Get-RowTimes $row 'click-icon'), (Get-RowLogTimes $row $ICON_FIRST_LOG),
    ((@($row.Events | Where-Object { ($_.K -eq 'log') -and ([string]$_.D).StartsWith('[경고] 던전 나가기 아이콘', [StringComparison]::Ordinal) }) | ForEach-Object { '{0:0.0}:{1}' -f [double]$_.T, $_.D }) -join ' | ')) `
  ('left · {0} · {1} · 0.0 · {2}:[경고] 던전 나가기 아이콘 3회째 클릭 - 퇴장 확인 팝업이 아직 보이지 않습니다 | {3}:[경고] 던전 나가기 아이콘 6회째 클릭 - 퇴장 확인 팝업이 아직 보이지 않습니다' -f
    (F1 (7 * $W_ICON + 4 + $W_TURN)), ((0..6 | ForEach-Object { F1 ($_ * $W_ICON) }) -join ','), (F1 (2 * $W_ICON)), (F1 (5 * $W_ICON)))   # 아이콘 k × 1.5 · 7번째 뒤 팝업 → '나가기' 7 × 1.5
# D32 ~ D34 HUD 표본의 연속 수 교차 초기화('나가기' 전 - 결과는 모두 'stay'): 한쪽 표본이 다른 쪽 연속을 0 으로 · 알 수 없음 표본이 둘 다 0 으로 되돌려야 2연속이 늦게 참
# D32 필드 1표본 → 던전 안 2표본 = 둘째 던전 안(2.0)에서 stay (필드 갈래가 던전 안 연속을 0 으로)
$spec = New-RowSpec 'D32'
$spec.Timeline = @(@{ D = 0; S = 'field' }, @{ D = 0.5; S = 'inside' })
$row = Invoke-CheckedRow $spec
Check-Equal 'D32 필드 → 던전 안 2: stay · 시각' ('{0} · {1:0.0}' -f $row.Result, $row.Seconds) ('stay · {0}' -f (F1 (2 * $W_TURN)))
# D33 던전 안 1표본 → 필드 2표본 = 둘째 필드(2.0)에서 stay (던전 안 갈래가 필드 연속을 0 으로)
$spec = New-RowSpec 'D33'
$spec.Timeline = @(@{ D = 0; S = 'inside' }, @{ D = 0.5; S = 'field' })
$row = Invoke-CheckedRow $spec
Check-Equal 'D33 던전 안 → 필드 2: stay · 시각' ('{0} · {1:0.0}' -f $row.Result, $row.Seconds) ('stay · {0}' -f (F1 (2 * $W_TURN)))
# D34 던전 안 1표본 → 못 읽는 화면 1표본 → 던전 안 2표본 = 3.0 에서 stay (알 수 없음 표본이 두 연속을 0 으로)
$spec = New-RowSpec 'D34'
$spec.Timeline = @(@{ D = 0; S = 'inside' }, @{ D = 0.5; S = 'unread' }, @{ D = 1.5; S = 'inside' })
$row = Invoke-CheckedRow $spec
Check-Equal 'D34 던전 안 → 못 읽음 → 던전 안 2: stay · 시각' ('{0} · {1:0.0}' -f $row.Result, $row.Seconds) ('stay · {0}' -f (F1 (3 * $W_TURN)))

# ── 11-22 구조적 변이 보강 행 (관점 셋이 낸 36개 가운데 34개가 살아남은 틈 - 드문 조합을 실행하는 행) ──
# D35 ~ D38 X → Y → X 연속: 사이에 낀 표본이 앞 연속을 끊어야 둘째 X 가 1 부터 (모두 '나가기' 전이라 stay)
# D35 필드 → 사망(문 아이콘 · 화면 그대로) → 필드 2 = 3.5 (0 필드 → 1.0 사망 · 아이콘 1.5초 → 2.5 · 3.5 필드) - 사망 갈래가 연속을 0 으로
$spec = New-RowSpec 'D35'
$spec.Timeline = @(@{ D = 0; S = 'field' }, @{ D = 0.5; S = 'death' }, @{ D = 1.5; S = 'field' })
$spec.IconAfter = @{}
$row = Invoke-CheckedRow $spec
Check-Equal 'D35 필드 → 사망 → 필드 2: stay · 시각 · 아이콘' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'click-icon').Count) ('stay · {0} · 1' -f (F1 ($W_TURN + $W_ICON + $W_TURN)))
# D36 필드 → 던전 안 → 필드 2 = 3.0 (던전 안 갈래가 필드 연속을 0 으로)
$spec = New-RowSpec 'D36'
$spec.Timeline = @(@{ D = 0; S = 'field' }, @{ D = 0.5; S = 'inside' }, @{ D = 1.5; S = 'field' })
$row = Invoke-CheckedRow $spec
Check-Equal 'D36 필드 → 던전 안 → 필드 2: stay · 시각' ('{0} · {1:0.0}' -f $row.Result, $row.Seconds) ('stay · {0}' -f (F1 (3 * $W_TURN)))
# D37 필드 → 못 읽음 → 필드 2 = 3.0 (알 수 없음 표본이 필드 연속을 0 으로)
$spec = New-RowSpec 'D37'
$spec.Timeline = @(@{ D = 0; S = 'field' }, @{ D = 0.5; S = 'unread' }, @{ D = 1.5; S = 'field' })
$row = Invoke-CheckedRow $spec
Check-Equal 'D37 필드 → 못 읽음 → 필드 2: stay · 시각' ('{0} · {1:0.0}' -f $row.Result, $row.Seconds) ('stay · {0}' -f (F1 (3 * $W_TURN)))
# D38 던전 안 → 필드 → 던전 안 2 = 3.0 (필드 갈래가 던전 안 연속을 0 으로)
$spec = New-RowSpec 'D38'
$spec.Timeline = @(@{ D = 0; S = 'inside' }, @{ D = 0.5; S = 'field' }, @{ D = 1.5; S = 'inside' })
$row = Invoke-CheckedRow $spec
Check-Equal 'D38 던전 안 → 필드 → 던전 안 2: stay · 시각' ('{0} · {1:0.0}' -f $row.Result, $row.Seconds) ('stay · {0}' -f (F1 (3 * $W_TURN)))
# D39 필드 1 → 팝업 제목 판독 캡처 실패(1.0) → 동결 2초 → 3.0 탐침 복구 · 표식 회전 0.7 → 3.7 필드 = 연속 2 (실패 · 동결은 연속을 지우지도 더하지도 않음 - 설계 3.4)
$spec = New-RowSpec 'D39'
$spec.Timeline = @(@{ D = 0; S = 'field' })
$spec.FailWindows = @(@{ From = $W_TURN; Until = ($W_TURN + 0.1); Names = @('popup'); Count = 1 })
$row = Invoke-CheckedRow $spec
Check-Equal 'D39 필드 → 판독 실패 → 필드: stay · 시각(실패가 연속을 지우지 않음)' ('{0} · {1:0.0}' -f $row.Result, $row.Seconds) ('stay · {0}' -f (F1 ($W_TURN + $T_RECOVER)))
# D40 던전 안 1 → 추적기 판독만 캡처 실패(1.0 - HUD 는 읽힘) → 동결 → 3.7 던전 안 = 연속 2 (실패 회전은 필드로 세지 않고 연속도 그대로)
$spec = New-RowSpec 'D40'
$spec.Timeline = @(@{ D = 0; S = 'inside' })
$spec.FailWindows = @(@{ From = $W_TURN; Until = ($W_TURN + 0.1); Names = @('quest'); Count = 1 })
$row = Invoke-CheckedRow $spec
Check-Equal 'D40 던전 안 → 추적기 실패 → 던전 안: stay · 시각 · 추적기 실패' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'quest-fail').Count) ('stay · {0} · 1' -f (F1 ($W_TURN + $T_RECOVER)))
# D41 정리가 정상 반환한 뒤에도 NPC 가 남은 같은 연속에서 판독이 실패(60.5 팝업 제목 · 65.2 HUD 일반 캡처 - 같은 회전 복구)해도 다시 정리하지 않음 → 68.5 필드 → 70.2 left
#   (정리 33.5~53.5 → 53.5 ~ 60.5 npc → 60.5 실패 · 동결 → 62.5 복구 · 표식 → 63.2 ~ 69.2 · 70.2 필드 2)
$d41ReturnAt = $T_GATE + 20                                  # 정리 반환(53.5)
$d41PopupFailAt = $d41ReturnAt + 7 * $W_TURN                 # 팝업 제목 판독 실패 회전(60.5)
$d41HudFailAt = $d41PopupFailAt + $T_RECOVER + 2 * $W_TURN   # 복구 · 표식 뒤 둘째 회전의 HUD 일반 캡처 실패(65.2)
$spec = New-RowSpec 'D41'
$spec.OverlayPlan = @(@{ C = 20; Return = $true; After = @(@{ D = 0; S = 'npc' }, @{ D = 15; S = 'field' }) })
$spec.FailWindows = @(@{ From = ($d41PopupFailAt - 0.1); Until = ($d41PopupFailAt + 0.1); Names = @('popup'); Count = 1 }, @{ From = ($d41HudFailAt - 0.1); Until = ($d41HudFailAt + 0.1); Names = @('hud'); Count = 1 })
$row = Invoke-CheckedRow $spec
$d41LeftAt = (Get-GridAtOrAfter ($d41PopupFailAt + $T_RECOVER) $W_TURN ($d41ReturnAt + 15)) + $W_TURN   # 필드(반환 + 15) 뒤 첫 회전 + 한 회전(70.2)
Check-Equal 'D41 정리 뒤 판독 실패: left · 시각 · 정리 시각 · 다시 시도 줄 · 실패(팝업 · HUD)' ('{0} · {1:0.0} · {2} · {3} · {4}/{5}' -f $row.Result, $row.Seconds, (Get-RowTimes $row 'overlay-call'), (Get-RowLogPrefixCount $row $RETRY_LOG),
    @(Get-RowEvents $row 'popup-fail').Count, @(Get-RowEvents $row 'hud-fail').Count) ('left · {0} · {1} · 0 · 1/1' -f (F1 $d41LeftAt), (F1 $T_GATE))
# D42 '나가기' 뒤 팝업이 다시 떠 '나가기' 글자를 못 찾은 표본(21.5)도 다시 무장 → 23.5 생성 → 53.5 정리 (D5a 의 글자 못 찾음 꼴)
$spec = New-RowSpec 'D42'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'npc' }, @{ D = 20; S = 'popup-noword' }, @{ D = (20 + $W_TURN); S = 'npc' }) }
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D42 나가기 뒤 글자 못 찾는 팝업 표본 다시 무장: 정리 시각 · 나가기 전송 · 결과' ('{0} · {1} · {2}' -f (Get-RowTimes $row 'overlay-call'), @(Get-RowEvents $row 'click-exit' | Where-Object { $_.D -eq 'sent' }).Count, $row.Result) `
  ('{0} · 1 · left' -f (F1 ($T_EXIT + 20 + $W_POPUP + $UNKNOWN_LIMIT)))
# D43 '나가기' 뒤 팝업 표본(21.5)의 글자 탐색 캡처가 실패해도 그 표본에서 이미 다시 무장 → 동결 2초 → 23.5 복구 · 표식 → 24.2 생성 → 54.2 정리
$spec = New-RowSpec 'D43'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'npc' }, @{ D = 20; S = 'popup' }, @{ D = (20 + $W_TURN); S = 'npc' }) }
$spec.FailWindows = @(@{ From = ($T_EXIT + 20); Until = ($T_EXIT + 20 + 0.1); Names = @('exitword'); Count = 1 })
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D43 나가기 뒤 팝업 표본의 글자 탐색 실패: 정리 시각 · 나가기 전송 · 결과' ('{0} · {1} · {2}' -f (Get-RowTimes $row 'overlay-call'), @(Get-RowEvents $row 'click-exit' | Where-Object { $_.D -eq 'sent' }).Count, $row.Result) `
  ('{0} · 1 · left' -f (F1 ($T_EXIT + 20 + $T_RECOVER + $UNKNOWN_LIMIT)))
# D44 '나가기' 뒤 사망 표본(21.5)의 문 아이콘 클릭이 커서 미확인으로 생략돼도 그 표본에서 다시 무장 → 23.0 생성 → 53.0 정리 (D5b 의 생략 꼴)
$spec = New-RowSpec 'D44'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'npc' }, @{ D = 20; S = 'death' }, @{ D = (20 + $W_TURN); S = 'npc' }) }
$spec.IconPlan = @('sent', 'cursor')
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D44 사망 표본 아이콘 생략(커서): 정리 시각 · 아이콘 시도 · 결과' ('{0} · {1} · {2}' -f (Get-RowTimes $row 'overlay-call'), ((@(Get-RowEvents $row 'click-icon') | ForEach-Object { '{0:0.0}:{1}' -f [double]$_.T, $_.D }) -join ','), $row.Result) `
  ('{0} · 0.0:sent,{1}:cursor · left' -f (F1 ($T_EXIT + 20 + $W_ICON + $UNKNOWN_LIMIT)), (F1 ($T_EXIT + 20)))
# D45 '나가기' 뒤 전멸 화면 표본(21.5 - Wiped)도 사망 표본처럼 다시 무장 → 23.0 생성 → 53.0 정리
$spec = New-RowSpec 'D45'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'npc' }, @{ D = 20; S = 'wiped' }, @{ D = (20 + $W_TURN); S = 'npc' }) }
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D45 나가기 뒤 전멸 표본 다시 무장: 정리 시각 · 아이콘 전송 · 결과' ('{0} · {1} · {2}' -f (Get-RowTimes $row 'overlay-call'), @(Get-RowEvents $row 'click-icon' | Where-Object { $_.D -eq 'sent' }).Count, $row.Result) `
  ('{0} · 2 · left' -f (F1 ($T_EXIT + 20 + $W_ICON + $UNKNOWN_LIMIT)))
# D46 첫 문 아이콘 클릭이 커서 미확인으로 생략(0) → 1.5 실제 전송 = 그때 첫 클릭 줄 → 2.5 팝업 → 3.0 '나가기' → 로딩 → 7.0 · 8.0 필드 = left
$spec = New-RowSpec 'D46'
$spec.IconPlan = @('cursor')
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D46 아이콘 생략 뒤 첫 전송: left · 시각 · 아이콘 시도 · 첫 클릭 줄 시각' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, ((@(Get-RowEvents $row 'click-icon') | ForEach-Object { '{0:0.0}:{1}' -f [double]$_.T, $_.D }) -join ','), (Get-RowLogTimes $row $ICON_FIRST_LOG)) `
  ('left · {0} · 0.0:cursor,{1}:sent · {1}' -f (F1 (2 * $W_ICON + 4 + $W_TURN)), (F1 $W_ICON))   # 첫 전송 1.5 → 팝업 → '나가기' 3.0 → 로딩 4초 → 필드 2
# D47 '나가기' 를 찾아 보낸 뒤(1.5) 팝업이 남아 글자를 2회 못 찾음(3.5 · 5.5) → 7.5 다시 찾아 보냄 → 로딩 → 11.5 · 12.5 필드 = left. 찾은 회전은 못 찾음으로 세지 않아 경고 0
$spec = New-RowSpec 'D47'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'popup-noword' }, @{ D = 5; S = 'popup' }); 2 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D47 찾음 → 못 찾음 2 → 찾음: left · 시각 · 나가기 전송 시각 · 경고 줄' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, ((@(Get-RowEvents $row 'click-exit' | Where-Object { $_.D -eq 'sent' }) | ForEach-Object { '{0:0.0}' -f [double]$_.T }) -join ','),
    @($row.Logs | Where-Object { ([string]$_).StartsWith('[경고] 퇴장 확인 팝업에서', [StringComparison]::Ordinal) }).Count) `
  ('left · {0} · {1},{2} · 0' -f (F1 ((Get-GridAtOrAfter $T_EXIT $W_POPUP ($T_EXIT + 5)) + 4 + $W_TURN)), (F1 $T_EXIT), (F1 (Get-GridAtOrAfter $T_EXIT $W_POPUP ($T_EXIT + 5))))   # 글자가 다시 보인(+5) 뒤 첫 팝업 회전(7.5)
# D48 '나가기' 클릭이 커서 미확인으로 생략(1.5)된 뒤 팝업이 걷히고 NPC(3.5~) - 보내지 않은 '나가기' 는 퇴장 증거가 아님 → 게이트 없음 · 정리 0 → 90.5 마감 throw
$spec = New-RowSpec 'D48'
$spec.IconAfter = @{ 1 = @(@{ D = 1.0; S = 'popup' }, @{ D = 3.0; S = 'npc' }) }
$spec.ExitPlan = @('cursor')
$row = Invoke-CheckedRow $spec
Check-Equal 'D48 나가기 커서 생략: throw · 시각 · 정리 · 나가기 시도 · 문구 계수' ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'overlay-call').Count,
    ((@(Get-RowEvents $row 'click-exit') | ForEach-Object { '{0:0.0}:{1}' -f [double]$_.T, $_.D }) -join ','), ($row.Message -replace '^.*\(', '(')) `
  ("throw · {0} · 0 · {1}:cursor · (문 아이콘 클릭 1회, '나가기' 클릭 0회)." -f (F1 (Get-GridAtOrAfter $T_U0 $W_TURN $EXIT_LIMIT)), (F1 $T_EXIT))
# D49 팝업의 '나가기' 글자 탐색 캡처가 3회 실패(1.5 · 4.2 · 6.9 - 실패마다 동결 2초 + 표식 0.7초) → 9.6 찾아 보냄 → 로딩 → 13.6 · 14.6 필드 = left. 실패는 못 찾음 계수를 소모하지 않아 경고 0
$spec = New-RowSpec 'D49'
$spec.FailWindows = @(@{ From = $T_EXIT; Until = 20; Names = @('exitword'); Count = 3 })
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
$d49ExitAt = $T_EXIT + 3 * $T_RECOVER   # 실패 셋(1.5 · 4.2 · 6.9) 뒤 찾음(9.6)
Check-Equal 'D49 글자 탐색 실패 3회: left · 시각 · 나가기 시각 · 탐색 실패 · 경고 줄' ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds, (Get-RowTimes $row 'click-exit'), @(Get-RowEvents $row 'exitword-fail').Count,
    @($row.Logs | Where-Object { ([string]$_).StartsWith('[경고] 퇴장 확인 팝업에서', [StringComparison]::Ordinal) }).Count) ('left · {0} · {1} · 3 · 0' -f (F1 ($d49ExitAt + 4 + $W_TURN)), (F1 $d49ExitAt))
# D50 글자 탐색 캡처 실패 2회(1.5 · 4.2) 뒤 실제로 못 찾음 1회(6.9 - 제목만 보이는 팝업) → 8.9 찾아 보냄 → 로딩 → 12.9 · 13.9 필드 = left.
#   못 찾음 계수는 실제로 못 찾은 회전만 세므로 1 → 경고 0 (실패를 계수에 넣으면 3 이 되어 그 회전에 '3회' 경고 - D49 는 실패 뒤 곧바로 찾아서 경고 분기에 안 닿음)
$d50MissAt = $T_EXIT + 2 * $T_RECOVER   # 실패 둘(1.5 · 4.2) 뒤 제목만 보이는 팝업 회전(6.9)
$spec = New-RowSpec 'D50'
$spec.IconAfter = @{ 1 = @(@{ D = 1.0; S = 'popup' }, @{ D = ($d50MissAt - 0.4); S = 'popup-noword' }, @{ D = ($d50MissAt + 0.6); S = 'popup' }) }
$spec.FailWindows = @(@{ From = $T_EXIT; Until = 20; Names = @('exitword'); Count = 2 })
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D50 탐색 실패 2 → 못 찾음 1 → 찾음: left · 시각 · 나가기 시각 · 탐색 실패 · 경고 줄' ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds, (Get-RowTimes $row 'click-exit'), @(Get-RowEvents $row 'exitword-fail').Count,
    @($row.Logs | Where-Object { ([string]$_).StartsWith('[경고] 퇴장 확인 팝업에서', [StringComparison]::Ordinal) }).Count) `
  ('left · {0} · {1} · 2 · 0' -f (F1 ($d50MissAt + $W_POPUP + 4 + $W_TURN)), (F1 ($d50MissAt + $W_POPUP)))

# ── 11-22 구조적 변이 2차 보강 행 (관점 넷이 낸 39개가 모두 살아남은 틈 - 클릭 생략 뒤 화면 유지 · 정리 안 메타 · 정리 뒤 양보 · 마감을 걸친 판독 · 드문 화면) ──
$EXIT_TRIES_TEXT = { param($Row) (@(Get-RowEvents $Row 'click-exit') | ForEach-Object { '{0:0.0}:{1}' -f [double]$_.T, $_.D }) -join ',' }
$ICON_TRIES_TEXT = { param($Row) (@(Get-RowEvents $Row 'click-icon') | ForEach-Object { '{0:0.0}:{1}' -f [double]$_.T, $_.D }) -join ',' }
# D51 '나가기' 클릭이 커서 미확인으로 생략(1.5) → 팝업 · 글자 그대로 → 3.5 다시 찾아 보냄 → 로딩 → 7.5 · 8.5 필드 = left. 생략 뒤에도 같은 회전에서 사망 판독 · 아이콘으로 떨어지지 않음
$spec = New-RowSpec 'D51'
$spec.ExitPlan = @('cursor')
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D51 나가기 커서 생략 뒤 팝업 그대로: left · 시각 · 나가기 시도 · 아이콘 시도' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, (& $EXIT_TRIES_TEXT $row), (& $ICON_TRIES_TEXT $row)) `
  ('left · {0} · {1}:cursor,{2}:sent · 0.0:sent' -f (F1 ($T_EXIT + $W_POPUP + 4 + $W_TURN)), (F1 $T_EXIT), (F1 ($T_EXIT + $W_POPUP)))
# D52 '나가기' 클릭이 조작으로 생략(1.5 - 양보 1초) → 팝업 그대로 → 2.5 다시 찾아 보냄 → 로딩 → 6.5 · 7.5 필드 = left
$spec = New-RowSpec 'D52'
$spec.ExitPlan = @('user-active')
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D52 나가기 조작 생략 뒤 팝업 그대로: left · 시각 · 나가기 시도 · 양보' ('{0} · {1:0.0} · {2} · {3:0.0}' -f $row.Result, $row.Seconds, (& $EXIT_TRIES_TEXT $row), $row.YieldSeconds) `
  ('left · {0} · {1}:user-active,{2}:sent · 1.0' -f (F1 ($T_EXIT + 1.0 + 4 + $W_TURN)), (F1 $T_EXIT), (F1 ($T_EXIT + 1.0)))   # 클릭 생략 양보 1초(행 기본 ClickYieldSeconds)
# D53 문 아이콘 클릭이 커서 미확인으로 10회 생략(0 ~ 13.5) → 15.0 부터 실제 전송(팝업은 끝내 안 뜸) → 90.0 마감 throw. 커서 미확인 대기는 마감을 소모하고(규칙 4) 마감 기점은 함수 진입
$spec = New-RowSpec 'D53'
$spec.IconPlan = @('cursor', 'cursor', 'cursor', 'cursor', 'cursor', 'cursor', 'cursor', 'cursor', 'cursor', 'cursor')
$spec.IconAfter = @{}
$row = Invoke-CheckedRow $spec
$d53ThrowAt = Get-GridAtOrAfter 0 $W_ICON $EXIT_LIMIT   # 아이콘 격자(1.5초) 위 마감 이상 첫 회전(90.0)
Check-Equal 'D53 아이콘 커서 생략 10 → 전송: throw · 시각 · 첫 클릭 줄 · 문구 계수' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, (Get-RowLogTimes $row $ICON_FIRST_LOG), ($row.Message -replace '^.*\(', '(')) `
  ("throw · {0} · {1} · (문 아이콘 클릭 {2}회, '나가기' 클릭 0회)." -f (F1 $d53ThrowAt), (F1 (10 * $W_ICON)), ([Math]::Round($d53ThrowAt / $W_ICON) - 10))
# D54 '나가기' 뒤 사망 표본(21.5)의 문 아이콘 클릭이 조작으로 생략(양보 1초)돼도 그 표본에서 다시 무장 → 22.5 생성 → 52.5 정리
$spec = New-RowSpec 'D54'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'npc' }, @{ D = 20; S = 'death' }, @{ D = (20 + $W_TURN); S = 'npc' }) }
$spec.IconPlan = @('sent', 'user-active')
$spec.OverlayPlan = @(@{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D54 사망 표본 아이콘 조작 생략: 정리 시각 · 아이콘 시도 · 결과' ('{0} · {1} · {2}' -f (Get-RowTimes $row 'overlay-call'), (& $ICON_TRIES_TEXT $row), $row.Result) `
  ('{0} · 0.0:sent,{1}:user-active · left' -f (F1 ($T_EXIT + 20 + 1.0 + $UNKNOWN_LIMIT)), (F1 ($T_EXIT + 20)))   # 생략 양보 1초 뒤 회전에 생성
# D55 필드 → 사망(아이콘 커서 생략) → 필드 2 = 3.5 (사망 표본은 아이콘이 생략돼도 연속을 0 으로)
$spec = New-RowSpec 'D55'
$spec.Timeline = @(@{ D = 0; S = 'field' }, @{ D = 0.5; S = 'death' }, @{ D = 1.5; S = 'field' })
$spec.IconAfter = @{}
$spec.IconPlan = @('cursor')
$row = Invoke-CheckedRow $spec
Check-Equal 'D55 필드 → 사망(아이콘 생략) → 필드 2: stay · 시각 · 아이콘 시도' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, (& $ICON_TRIES_TEXT $row)) `
  ('stay · {0} · {1}:cursor' -f (F1 ($W_TURN + $W_ICON + $W_TURN)), (F1 $W_TURN))
# D56 '나가기' 커서 생략(1.5) → 3.5 제목만 보이는 팝업(못 찾음 - 옛 좌표를 누르지 않음) → 5.5 다시 찾아 보냄 → 로딩 → 9.5 · 10.5 필드 = left
$spec = New-RowSpec 'D56'
$spec.IconAfter = @{ 1 = @(@{ D = 1.0; S = 'popup' }, @{ D = ($T_EXIT + $W_POPUP - 0.5); S = 'popup-noword' }, @{ D = ($T_EXIT + $W_POPUP + 0.5); S = 'popup' }) }   # 둘째 팝업 회전(3.5)만 글자 없음
$spec.ExitPlan = @('cursor')
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D56 생략 → 못 찾음 → 찾음: left · 시각 · 나가기 시도' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, (& $EXIT_TRIES_TEXT $row)) `
  ('left · {0} · {1}:cursor,{2}:sent' -f (F1 ($T_EXIT + 2 * $W_POPUP + 4 + $W_TURN)), (F1 $T_EXIT), (F1 ($T_EXIT + 2 * $W_POPUP)))
# D57 '나가기' 뒤 필드 1표본(5.5) → 알 수 없음(6.5 ~ - 짧은 인사 · 깜빡임) → 9.5 · 10.5 필드 = left ('나가기' 뒤에도 알 수 없음 표본이 연속을 0 으로)
$spec = New-RowSpec 'D57'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }, @{ D = 5; S = 'npc' }, @{ D = 8; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D57 나가기 뒤 필드 → 알 수 없음 → 필드 2: left · 시각 · 정리' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'overlay-call').Count) ('left · {0} · 0' -f (F1 ($T_EXIT + 8 + $W_TURN)))
# D58 '나가기' 전 못 읽는 표본(1.5 - 아이콘 뒤 페이드) → 2.5 '나가기' → 로딩 · 양보(6.5 ~ 7.0) → 던전 안 7.0 · 8.0 = 관측 안내 1줄(마지막 6초 전) → 10.0 · 11.0 필드 = left
$d58ExitAt = $W_ICON + $W_TURN                       # 못 읽는 표본(1.5) 다음 회전의 '나가기'(2.5)
$d58YieldAt = $d58ExitAt + $W_POPUP + 2 * $W_TURN      # 로딩 둘째 회전 머리의 조작(6.5 - 0.5초 양보)
$d58LogAt = $d58YieldAt + 0.5 + $W_TURN                # 던전 안 둘째 표본(8.0)
$spec = New-RowSpec 'D58'
$spec.IconAfter = @{ 1 = @(@{ D = 0; S = 'unread' }, @{ D = ($W_ICON + 0.5); S = 'popup' }) }
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'inside' }, @{ D = 7; S = 'field' }) }
$spec.ActiveWindows = @(@{ From = ($d58YieldAt - 0.1); Until = ($d58YieldAt + 0.5) })
$row = Invoke-CheckedRow $spec
Check-Equal "D58 나가기 전 알 수 없음 뒤 던전 안 안내: left · 시각 · 안내 줄(시각) · 양보" ('{0} · {1:0.0} · {2} · {3:0.0}' -f $row.Result, $row.Seconds,
    (Get-RowLogTimes $row ("[안내] '나가기' 전송(1회, 마지막 {0}초 전) 뒤에도 던전 안 화면(HUD + 던전 목표 2연속) - 전환 대기를 계속합니다 (관측용)" -f [int]($d58LogAt - $d58ExitAt))), $row.YieldSeconds) `
  ('left · {0} · {1} · 0.5' -f (F1 ((Get-GridAtOrAfter ($d58YieldAt + 0.5) $W_TURN ($d58ExitAt + 7)) + $W_TURN)), (F1 $d58LogAt))
# D59 '나가기' 뒤 필드 2연속을 확정하는 회전(89.5 - 머리에서는 마감 전)의 HUD 판독이 1초 걸려 90.5 에 끝나도 그 회전 판독으로 left (확정 뒤 마감을 다시 보지 않음)
$d59ConfirmAt = (Get-GridAtOrAfter $T_U0 $W_TURN $EXIT_LIMIT) - $W_TURN   # 마감 바로 앞 회전(89.5) = 필드 둘째 표본
$spec = New-RowSpec 'D59'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'inside' }, @{ D = ($d59ConfirmAt - $W_TURN - 0.5 - $T_EXIT); S = 'field' }) }   # 필드는 그 앞 회전(88.5) 0.5초 전부터
$spec.ReadCosts = @(@{ Name = 'hud'; From = $d59ConfirmAt; Until = ($d59ConfirmAt + 0.1); Ms = 1000 })
$row = Invoke-CheckedRow $spec
Check-Equal 'D59 확정 회전 판독 중 마감: left · 시각' ('{0} · {1:0.0}' -f $row.Result, $row.Seconds) ('left · {0}' -f (F1 ($d59ConfirmAt + 1.0)))
# D60 '나가기' 가 먹지 않아 팝업 · 글자가 그대로(1.5 보냄) → 다음 팝업 회전 3.5 에 다시 보냄 → 로딩 → 7.5 · 8.5 필드 = left
$spec = New-RowSpec 'D60'
$spec.ExitAfter = @{ 2 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D60 나가기 미반영 → 2초 뒤 재전송: left · 시각 · 나가기 시도 · 경고 줄' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, (& $EXIT_TRIES_TEXT $row),
    @($row.Logs | Where-Object { ([string]$_).StartsWith('[경고] 퇴장 확인 팝업에서', [StringComparison]::Ordinal) }).Count) `
  ('left · {0} · {1}:sent,{2}:sent · 0' -f (F1 ($T_EXIT + $W_POPUP + 4 + $W_TURN)), (F1 $T_EXIT), (F1 ($T_EXIT + $W_POPUP)))
# D61 정리(33.5 ~ 73.5 · 40초)가 끼어 관측 안내 줄이 '나가기' 73초 뒤(74.5)에 찍힘 → 경과 초 73(되감김 없음) → 76.5 · 77.5 필드 = left
$spec = New-RowSpec 'D61'
$spec.OverlayPlan = @(@{ C = 40; Return = $true; After = @(@{ D = 0; S = 'inside' }, @{ D = 3; S = 'field' }) })
$row = Invoke-CheckedRow $spec
$d61ReturnAt = $T_GATE + 40                            # 정리 반환(73.5)
Check-Equal 'D61 60초 넘는 안내 줄: left · 시각 · 안내 줄 시각' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds,
    (Get-RowLogTimes $row ("[안내] '나가기' 전송(1회, 마지막 {0}초 전) 뒤에도 던전 안 화면(HUD + 던전 목표 2연속) - 전환 대기를 계속합니다 (관측용)" -f [int]($d61ReturnAt + $W_TURN - $T_EXIT)))) `
  ('left · {0} · {1}' -f (F1 ($d61ReturnAt + 3 + $W_TURN)), (F1 ($d61ReturnAt + $W_TURN)))
# D62 안쪽 양보(2초)가 있던 정리가 창 좌표 throw 로 끊김 → 복구 뒤 다시 시작 (D26 + 안쪽 양보 - 양보가 낀 끊긴 정리도 시도로 세지 않음)
$spec = New-RowSpec 'D62'
$spec.OverlayPlan = @(
  @{ C = 5; Yin = 2; Throw = $READ_TEXT_MSG; ThrowRegister = $true }
  @{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D62 안쪽 양보 + 끊긴 정리 → 다시 시작: left · 시각 · 정리 시각 · 다시 시도 줄' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, (Get-RowTimes $row 'overlay-call'), (Get-RowLogPrefixCount $row $RETRY_LOG)) `
  ('left · {0} · {1},{2} · 1' -f (F1 ($T_GATE + 5 + $T_RECOVER + 10 + $W_TURN)), (F1 $T_GATE), (F1 ($T_GATE + 5 + $T_RECOVER)))
# D63 '나가기' 글자 7회 못 찾음 → 3 · 6회째 경고 → 15.5 찾아 보냄 → 로딩 → 19.5 · 20.5 필드 = left
$spec = New-RowSpec 'D63'
$spec.IconAfter = @{ 1 = @(@{ D = 1.0; S = 'popup-noword' }, @{ D = 14.0; S = 'popup' }) }
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D63 글자 못 찾음 7회: left · 시각 · 경고 줄(시각:횟수)' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds,
    ((@($row.Events | Where-Object { ($_.K -eq 'log') -and ([string]$_.D -match "^\[경고\] 퇴장 확인 팝업에서 '나가기' 글자를 (\d+)회") }) | ForEach-Object { $null = ([string]$_.D -match '(\d+)회'); '{0:0.0}:{1}' -f [double]$_.T, $Matches[1] }) -join ',')) `
  ('left · {0} · {1}:3,{2}:6' -f (F1 ((Get-GridAtOrAfter $T_EXIT $W_POPUP 14.0) + 4 + $W_TURN)), (F1 ($T_EXIT + 2 * $W_POPUP)), (F1 ($T_EXIT + 5 * $W_POPUP)))   # 못 찾음 3 · 6회째 = 팝업 회전 셋째 · 여섯째
# D64 정리가 두 번 연달아 창 좌표 throw 로 끊김(33.5 · 41.2) → 세 번째(48.9) 정상 반환 → 58.9 · 59.9 필드 = left (끊긴 정리는 매번 시도로 세지 않음)
$spec = New-RowSpec 'D64'
$spec.OverlayPlan = @(
  @{ C = 5; Throw = $READ_TEXT_MSG; ThrowRegister = $true }
  @{ C = 5; Throw = $READ_TEXT_MSG; ThrowRegister = $true }
  @{ C = 10; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D64 끊긴 정리 두 번 → 세 번째: left · 시각 · 정리 시각 · 다시 시도 줄 · 진단' ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds, (Get-RowTimes $row 'overlay-call'), (Get-RowLogPrefixCount $row $RETRY_LOG), @(Get-RowEvents $row 'diag-gate').Count) `
  ('left · {0} · {1},{2},{3} · 2 · 1' -f (F1 ($T_GATE + 2 * (5 + $T_RECOVER) + 10 + $W_TURN)), (F1 $T_GATE), (F1 ($T_GATE + (5 + $T_RECOVER))), (F1 ($T_GATE + 2 * (5 + $T_RECOVER))))
# D65 부활 불가 안내가 함께 뜬 사망 화면(Blocked - ② 남은 0회 개인 사망에도 뜸)에서도 문 아이콘을 누름 → 1.5 '나가기' → 로딩 → 5.5 · 6.5 필드 = left
$spec = New-RowSpec 'D65'
$spec.Timeline = @(@{ D = 0; S = 'death-blocked' })
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D65 부활 불가 안내 사망 화면: left · 시각 · 아이콘 시도 · 나가기 시도' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, (& $ICON_TRIES_TEXT $row), (& $EXIT_TRIES_TEXT $row)) `
  ('left · {0} · 0.0:sent · {1}:sent' -f (F1 ($T_EXIT + 4 + $W_TURN)), (F1 $T_EXIT))
# D66 팝업 제목이 깨지고 본문만 읽힘('완료하지못한도전이있습니다.') → 둘째 경로로 팝업 인정 → 1.5 '나가기' → 로딩 → 5.5 · 6.5 필드 = left
$spec = New-RowSpec 'D66'
$spec.IconAfter = @{ 1 = @(@{ D = 1.0; S = 'popup-body' }) }
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D66 본문만 읽힌 팝업: left · 시각 · 아이콘 시도 · 나가기 시도' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, (& $ICON_TRIES_TEXT $row), (& $EXIT_TRIES_TEXT $row)) `
  ('left · {0} · 0.0:sent · {1}:sent' -f (F1 ($T_EXIT + 4 + $W_TURN)), (F1 $T_EXIT))
# D67 정리 안 마지막 클릭이 커서 미확인 메타를 남기고 정상 반환(33.5 ~ 53.5) · NPC 가 남음 → 같은 연속에서 다시 정리하지 않음 → 68.5 · 69.5 필드 = left
$spec = New-RowSpec 'D67'
$spec.OverlayPlan = @(@{ C = 20; Return = $true; LastClick = 'cursor'; After = @(@{ D = 0; S = 'npc' }, @{ D = 15; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D67 정리가 남긴 클릭 메타: left · 시각 · 정리 시각 · 다시 시도 줄' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, (Get-RowTimes $row 'overlay-call'), (Get-RowLogPrefixCount $row $RETRY_LOG)) `
  ('left · {0} · {1} · 0' -f (F1 ($T_GATE + 20 + 15 + $W_TURN)), (F1 $T_GATE))
# D68 정리 정상 반환(53.5) 직후 조작(양보 53.5 ~ 55.0) · NPC 가 남음 → 같은 연속에서 다시 정리하지 않음 → 69.0 · 70.0 필드 = left
$d68ReturnAt = $T_GATE + 20                            # 정리 반환(53.5) - 바로 그 회전 머리에서 조작 1.5초
$spec = New-RowSpec 'D68'
$spec.OverlayPlan = @(@{ C = 20; Return = $true; After = @(@{ D = 0; S = 'npc' }, @{ D = 15; S = 'field' }) })
$spec.ActiveWindows = @(@{ From = ($d68ReturnAt - 0.1); Until = ($d68ReturnAt + 1.5) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D68 정리 뒤 양보: left · 시각 · 정리 시각 · 다시 시도 줄 · 양보' ('{0} · {1:0.0} · {2} · {3} · {4:0.0}' -f $row.Result, $row.Seconds, (Get-RowTimes $row 'overlay-call'), (Get-RowLogPrefixCount $row $RETRY_LOG), $row.YieldSeconds) `
  ('left · {0} · {1} · 0 · 1.5' -f (F1 ((Get-GridAtOrAfter ($d68ReturnAt + 1.5) $W_TURN ($d68ReturnAt + 15)) + $W_TURN)), (F1 $T_GATE))

# ── 11-22 설계 v1.4 · v1.5 (확인 라운드 2 · 3 - 끊긴 정리를 다시 부를 때 쓴 시도 수를 이어 줌) ──
# D69 정리 1회째가 19회 쓴 뒤 창 좌표 throw(33.5 ~ 38.5) → 동결 · 복구 · 표식 → 41.2 다시 시작은 -StartAttempt 19 → 1회 쓰고 반환(46.2) → 46.2 · 47.2 필드 = left
$spec = New-RowSpec 'D69'
$spec.OverlayPlan = @(
  @{ C = 5; Attempts = 19; Throw = $READ_TEXT_MSG; ThrowRegister = $true }
  @{ C = 5; Attempts = 1; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D69 19회 뒤 끊김 → 이어 시작: left · 시각 · 정리 시각 · 시작 시도 수 · 다시 시도 줄' ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds, (Get-RowTimes $row 'overlay-call'),
    ((@(Get-RowEvents $row 'overlay-call') | ForEach-Object { $_.D }) -join ','), (Get-RowLogPrefixCount $row $RETRY_LOG)) `
  ('left · {0} · {1},{2} · 0,19 · 1' -f (F1 ($T_GATE + 5 + $T_RECOVER + 5 + $W_TURN)), (F1 $T_GATE), (F1 ($T_GATE + 5 + $T_RECOVER)))
# D70 정리 1회째가 20회를 다 쓴 뒤(마지막 회전 꼬리 판독에서) 끊김 → 41.2 다시 시작은 -StartAttempt 20 → 실물처럼 입력 0 으로 곧바로 반환 · 시도 표식 참 →
#   NPC 가 남아도 같은 연속에서 더 부르지 않음 → 46.2 · 47.2 필드 = left
$spec = New-RowSpec 'D70'
$spec.OverlayPlan = @(
  @{ C = 5; Attempts = 20; Throw = $READ_TEXT_MSG; ThrowRegister = $true }
  @{ C = 0; Return = $true; After = @(@{ D = 0; S = 'npc' }, @{ D = 5; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D70 20회 다 쓴 뒤 끊김: left · 시각 · 정리 시각 · 시작 시도 수 · 다시 시도 줄' ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds, (Get-RowTimes $row 'overlay-call'),
    ((@(Get-RowEvents $row 'overlay-call') | ForEach-Object { $_.D }) -join ','), (Get-RowLogPrefixCount $row $RETRY_LOG)) `
  ('left · {0} · {1},{2} · 0,20 · 1' -f (F1 ($T_GATE + 5 + $T_RECOVER + 5 + $W_TURN)), (F1 $T_GATE), (F1 ($T_GATE + 5 + $T_RECOVER)))

# ── 11-23 사전 리뷰 보강 (설계 5.3 D15 - '팝업 · 사망 가드는 실패 → 동결 → 탐침 → 표식 회전으로 시험': 팝업 가드는 D39 · D41 이 실행하고 사망 가드는 정적 ⑩ 만 지켰음) ──
# D71 필드 1(0.0) → 1.0 회전의 사망 판독만 캡처 실패 → 그 회전 판정 0(HUD 판독 0) → 동결 2초 → 3.0 탐침 복구 · 표식 0.7 → 3.7 필드 = 연속 2 → stay
#   (D39 의 사망 판독 판. 가드를 지우면 같은 회전 HUD 판독 성공이 플래그를 풀어 동결 없이 1.0 에 다시 돌고 1.0 stay)
$spec = New-RowSpec 'D71'
$spec.Timeline = @(@{ D = 0; S = 'field' })
$spec.FailWindows = @(@{ From = $W_TURN; Until = ($W_TURN + 0.1); Names = @('death'); Count = 1 })
$row = Invoke-CheckedRow $spec
Check-Equal 'D71 필드 → 사망 판독 실패 → 필드: stay · 시각 · 사망 판독 실패 · 1.0 회전 HUD 판독' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'death-fail').Count,
    @(Get-RowEvents $row 'read-hud' | Where-Object { [Math]::Abs([double]$_.T - $W_TURN) -lt 0.0005 }).Count) ('stay · {0} · 1 · 0' -f (F1 ($W_TURN + $T_RECOVER)))

# ── 12-04 분류기 C 호출부 단계 6 (설계 v1.2 2절 '사망 퇴장' 행 · 4.2 · 구현 메모 구현_호출부6_사망퇴장.md) ──
# 'left' = '나가기' 전송 뒤 필드 모양(HUD + 던전명 없음) 2연속이면서 그 두 표본이 필드 후보 - 화면 키 hud-fragment · hud-timer · hud-empty 는 HUD 보임 + 위치 미정(조각 T003 ·
#   시계 T045 · 빈 판독), hud-misread 는 남은 오판 T008(필드 후보). 전송 전 'stay' 는 그대로. 후보가 모자라면 결론 없이 관측을 이어 감(새 대기 0)
#   가르는 바꿈: D72 'stay 에도 후보 요구'(90초 throw) · D73a '-ge 1'(8.5) · D73b '미정을 중립'(7.5) · D73c ~ e '전송 뒤 후보 모자라면 stay'(6.5 stay) ·
#   D74 '후보 연속만 봄'(7.0 · 8.5 · 8.0) · D75 '초기화 삭제'(11.5) · D76 '분류를 가드 앞으로 · 동결에서 후보 0'(10.2). '정리' 를 사이에 둔 판은 만들 수 없음(게이트가 HUD 없는
#   표본 30초를 요구하고 그 표본들이 후보를 이미 0 으로 만듦 - 구현 메모 '설계와 다른 점')
# D72a · b · c 전송 전 미정 2연속 → stay 그대로(필드 모양 2연속 - 'stay' 는 필드 결론이 아니라 바깥 루프의 재판정)
foreach ($d72Case in @(@{ Id = 'D72a'; S = 'hud-fragment' }, @{ Id = 'D72b'; S = 'hud-timer' }, @{ Id = 'D72c'; S = 'hud-empty' })) {
  $spec = New-RowSpec $d72Case.Id
  $spec.Timeline = @(@{ D = 0; S = $d72Case.S })
  $row = Invoke-CheckedRow $spec
  Check-Equal ('{0} 전송 전 {1} 2연속: stay · 시각 · 문 아이콘 · 나가기 · 정리' -f $d72Case.Id, $d72Case.S) ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'click-icon').Count,
      @(Get-RowEvents $row 'click-exit').Count, @(Get-RowEvents $row 'overlay-call').Count) ('stay · {0} · 0 · 0 · 0' -f (F1 $W_TURN))
}
# D72d 문 아이콘(보냄) 뒤 팝업 대신 시계 미정 화면 → 2연속 stay ('나가기' 0)
$spec = New-RowSpec 'D72d'
$spec.IconAfter = @{ 1 = @(@{ D = 0.5; S = 'hud-timer' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D72d 아이콘 뒤 시계 미정 2연속: stay · 시각 · 문 아이콘 · 나가기' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'click-icon').Count, @(Get-RowEvents $row 'click-exit').Count) `
  ('stay · {0} · 1 · 0' -f (F1 ($W_ICON + $W_TURN)))
# D73a '나가기' 뒤 로딩 → 조각 미정 3표본 → 필드 2표본 = left (필드 모양 2연속은 6.5 에 서지만 후보가 0 이라 관측을 이어 감 - 고치기 전 워커는 6.5 left)
$spec = New-RowSpec 'D73a'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'hud-fragment' }, @{ D = 7; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D73a 나가기 뒤 조각 미정 3 → 필드 2: left · 시각 · 필드 확인 줄 시각 · 정리' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, (Get-RowLogTimes $row $LEFT_LOG), @(Get-RowEvents $row 'overlay-call').Count) `
  ('left · {0} · {0} · 0' -f (F1 ($T_EXIT + 7 + $W_TURN)))
# D73b 필드 1 → 시계 미정 1 → 필드 2 = left (미정이 후보 연속을 끊음 - 중립으로 두면 7.5)
$spec = New-RowSpec 'D73b'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }, @{ D = 5; S = 'hud-timer' }, @{ D = 6; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D73b 나가기 뒤 필드 → 시계 미정 → 필드 2: left · 시각 · 필드 확인 줄 시각' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, (Get-RowLogTimes $row $LEFT_LOG)) `
  ('left · {0} · {0}' -f (F1 ($T_EXIT + 6 + $W_TURN)))
# D73c · d · e '나가기' 뒤 미정 지속 → 'left' 없이 90초 마감 throw (설계 9절 '사망 퇴장' 한계 - 관측 0 · 방어 없음 · 정리 0: HUD 표본마다 알 수 없음 연속을 다시 무장)
foreach ($d73Case in @(@{ Id = 'D73c'; S = 'hud-fragment' }, @{ Id = 'D73d'; S = 'hud-timer' }, @{ Id = 'D73e'; S = 'hud-empty' })) {
  $spec = New-RowSpec $d73Case.Id
  $spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = $d73Case.S }) }
  $row = Invoke-CheckedRow $spec
  # 끝 열 '[진단] 줄' = 본문이 마감에 [진단] 미정 줄을 쓰지 않음(설계 9절 끝 - 규칙 8 · 12-04 검증 지적). 마감 진단 캡처 함수는 모의라 그 안의 저장 줄은 세지 않음
  Check-Equal ('{0} 나가기 뒤 {1} 지속: throw · 시각 · 정리 · 마감 진단 · 필드 확인 줄 · 던전 안 안내 줄 · [진단] 줄' -f $d73Case.Id, $d73Case.S) ('{0} · {1:0.0} · {2} · {3} · [{4}] · {5} · {6}' -f $row.Result, $row.Seconds,
      @(Get-RowEvents $row 'overlay-call').Count, @(Get-RowEvents $row 'diag-timeout').Count, (Get-RowLogTimes $row $LEFT_LOG), (Get-RowLogPrefixCount $row "[안내] '나가기' 전송("),
      (Get-RowLogPrefixCount $row '[진단]')) `
    ('throw · {0} · 0 · 1 · [] · 0 · 0' -f (F1 (Get-GridAtOrAfter $T_U0 $W_TURN $EXIT_LIMIT)))
}
# D74a 필드 1 → 조작 양보(0.5초) → 필드 2 = left (양보가 필드 모양 연속을 끊음 - 후보 연속만 보면 7.0 · 12-01 2인 실기의 '나가기' 뒤 양보 꼴)
$spec = New-RowSpec 'D74a'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$spec.ActiveWindows = @(@{ From = ($T_EXIT + 4 + $W_TURN - 0.1); Until = ($T_EXIT + 4 + $W_TURN + 0.5) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D74a 나가기 뒤 필드 1 → 양보 → 필드 2: left · 시각 · 양보' ('{0} · {1:0.0} · {2:0.0}' -f $row.Result, $row.Seconds, $row.YieldSeconds) ('left · {0} · 0.5' -f (F1 ($T_EXIT + 4 + $W_TURN + 0.5 + $W_TURN)))
# D74b 필드 1 → 퇴장 팝업(나가기 다시 보냄) → 필드 2 = left (팝업 회전이 필드 모양 연속을 끊음 - 후보 연속만 보면 8.5)
$spec = New-RowSpec 'D74b'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }, @{ D = 4.5; S = 'popup' }); 2 = @(@{ D = 0; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D74b 나가기 뒤 필드 1 → 팝업 → 필드 2: left · 시각 · 나가기 전송' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'click-exit' | Where-Object { $_.D -eq 'sent' }).Count) `
  ('left · {0} · 2' -f (F1 ($T_EXIT + 4 + $W_TURN + $W_POPUP + $W_TURN)))
# D74c 필드 1 → 사망 화면(문 아이콘 다시 보냄) → 필드 2 = left (사망 회전이 필드 모양 연속을 끊음 - 후보 연속만 보면 8.0)
$spec = New-RowSpec 'D74c'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }, @{ D = 4.5; S = 'death' }) }
$spec.IconAfter = @{ 1 = @(@{ D = 1.0; S = 'popup' }); 2 = @(@{ D = 0; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D74c 나가기 뒤 필드 1 → 사망 화면 → 필드 2: left · 시각 · 문 아이콘 전송' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'click-icon' | Where-Object { $_.D -eq 'sent' }).Count) `
  ('left · {0} · 2' -f (F1 ($T_EXIT + 4 + $W_TURN + $W_ICON + $W_TURN)))
# D75 '나가기' 직후 로딩 없이 필드 2 = left (오염 블록의 후보 연속 -7 이 새면 아홉 회전 뒤 11.5 - while 앞 초기화가 막음)
$spec = New-RowSpec 'D75'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D75 나가기 직후 필드 2 (오염 -7): left · 시각' ('{0} · {1:0.0}' -f $row.Result, $row.Seconds) ('left · {0}' -f (F1 ($T_EXIT + $W_POPUP + $W_TURN)))
# D76 필드 1 → 추적기 판독 실패(가드 · 동결 · 탐침 복구 표식) → 필드 = left (실패 회전은 분류 · 연속 갱신 없이 끝남 - 분류를 가드 앞으로 옮기거나 동결에서 후보를 0 으로 두면 10.2)
$spec = New-RowSpec 'D76'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$spec.FailWindows = @(@{ From = ($T_EXIT + 4 + $W_TURN); Until = ($T_EXIT + 4 + $W_TURN + 0.1); Names = @('quest'); Count = 1 })
$row = Invoke-CheckedRow $spec
Check-Equal 'D76 나가기 뒤 필드 1 → 추적기 판독 실패 → 필드: left · 시각 · 추적기 판독 실패' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'quest-fail').Count) `
  ('left · {0} · 1' -f (F1 ($T_EXIT + 4 + $W_TURN + $T_RECOVER)))
# D77 '나가기' 뒤 남은 오판 T008(필드 후보) 2연속 = left (설계 9절 끝의 알려진 한계 그대로 - 던전 안 오독이 필드 후보로 남는 꼴은 분류기가 막지 못함)
$spec = New-RowSpec 'D77'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'hud-misread' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D77 나가기 뒤 남은 오판 T008 2연속: left · 시각 (알려진 한계)' ('{0} · {1:0.0}' -f $row.Result, $row.Seconds) ('left · {0}' -f (F1 ($T_EXIT + 4 + $W_TURN)))
# ── 12-04 시험 검증 변이 제안(읽기 전용 워크플로 P-01 ~ P-07): 실패 회전 · '나가기' 2회를 사이에 둔 행 ──
#   보강 전에 정적 행만 잡던 바꿈(P-01 · P-05 ~ P-07)과 어떤 행도 잡지 못하던 이름 꼴(P-02 ~ P-04 - 보강 전 시험의 변이에서 생존 · revive ⑬ '후보 연속 언급 전부' 행과 함께)을 행동으로도 잼
#   후보 연속은 판독 갈래에서만 갱신하고 분류 전에 가드나 catch 로 끝난 회전에서는 그대로(설계 v1.2 1.3 · 2절). 그래서 필드 1 → 실패 회전 → 필드 = left 는 D76 과 같은 9.2 이고,
#   실패 회전에서 후보를 0 으로 돌리거나 1 줄이면(이름 꼴 $ · ${} · $local: · -- 무관) 한 회전 늦은 10.2 입니다
# D78a 필드 1 → 팝업 제목 판독 실패(회전 첫 판독의 가드) → 필드 = left (가르는 바꿈: P-01 ~ P-04 팝업 가드에서 후보 0 · ${} · $local: · --)
$spec = New-RowSpec 'D78a'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$spec.FailWindows = @(@{ From = ($T_EXIT + 4 + $W_TURN); Until = ($T_EXIT + 4 + $W_TURN + 0.1); Names = @('popup'); Count = 1 })
$row = Invoke-CheckedRow $spec
Check-Equal 'D78a 나가기 뒤 필드 1 → 팝업 제목 판독 실패 → 필드: left · 시각 · 팝업 판독 실패' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'popup-fail').Count) `
  ('left · {0} · 1' -f (F1 ($T_EXIT + 4 + $W_TURN + $T_RECOVER)))
# D78b 필드 1 → 사망 화면 판독 실패(사망 판독 가드) → 필드 = left (가르는 바꿈: P-06 사망 가드에서 후보 0)
$spec = New-RowSpec 'D78b'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$spec.FailWindows = @(@{ From = ($T_EXIT + 4 + $W_TURN); Until = ($T_EXIT + 4 + $W_TURN + 0.1); Names = @('death'); Count = 1 })
$row = Invoke-CheckedRow $spec
Check-Equal 'D78b 나가기 뒤 필드 1 → 사망 화면 판독 실패 → 필드: left · 시각 · 사망 판독 실패' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'death-fail').Count) `
  ('left · {0} · 1' -f (F1 ($T_EXIT + 4 + $W_TURN + $T_RECOVER)))
# D78c 필드 1 → 팝업 제목 판독 중 창 좌표 throw(gameWindowGone · 공용 판독 문구 → catch → 동결) → 필드 = left (가르는 바꿈: P-05 catch 에서 후보 0)
$spec = New-RowSpec 'D78c'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$spec.FailWindows = @(@{ From = ($T_EXIT + 4 + $W_TURN); Until = ($T_EXIT + 4 + $W_TURN + 0.1); Names = @('popup'); Count = 1; Cause = 'gameWindowGone'; Throw = $READ_TEXT_MSG })
$row = Invoke-CheckedRow $spec
Check-Equal 'D78c 나가기 뒤 필드 1 → 판독 중 창 좌표 throw(catch) → 필드: left · 시각 · 팝업 판독 실패' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'popup-fail').Count) `
  ('left · {0} · 1' -f (F1 ($T_EXIT + 4 + $W_TURN + $T_RECOVER)))
# D78d '나가기' 2회(로딩 뒤 퇴장 팝업이 다시 떠 다시 보냄) 뒤 조각 미정 지속 → 'left' 없이 90초 throw (가르는 바꿈: P-07 '나가기' 2회면 후보 없이 left - 8.5).
#   두 번째 전송(5.5 = 팝업 재표시 5.0 뒤 첫 회전 머리 - 아래 식으로 계산) 뒤 팝업 회전 대기 → 7.5 부터 미정 회전 격자 · 정리 0(HUD 표본마다 알 수 없음 연속을 다시 무장)
$d78dPopupAgain = 3.5                                                                              # 첫 '나가기' 뒤 퇴장 팝업이 다시 뜨는 간격(시나리오 값)
$d78dSecondExit = Get-GridAtOrAfter ($T_EXIT + $W_POPUP) $W_TURN ($T_EXIT + $d78dPopupAgain)   # 둘째 '나가기' = 팝업 재표시 뒤 첫 회전 머리(지금 5.5)
$spec = New-RowSpec 'D78d'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = $d78dPopupAgain; S = 'popup' }); 2 = @(@{ D = 0; S = 'hud-fragment' }) }
$row = Invoke-CheckedRow $spec
Check-Equal "D78d 나가기 2회 뒤 hud-fragment 지속: throw · 시각 · 정리 · 필드 확인 줄 · '나가기' 전송 · [진단] 줄" ('{0} · {1:0.0} · {2} · [{3}] · {4} · {5}' -f $row.Result, $row.Seconds,
    @(Get-RowEvents $row 'overlay-call').Count, (Get-RowLogTimes $row $LEFT_LOG), @(Get-RowEvents $row 'click-exit' | Where-Object { $_.D -eq 'sent' }).Count, (Get-RowLogPrefixCount $row '[진단]')) `
  ('throw · {0} · 0 · [] · 2 · 0' -f (F1 (Get-GridAtOrAfter ($d78dSecondExit + $W_POPUP) $W_TURN $EXIT_LIMIT)))

# ── 12-05 사망퇴장_파티클리어 (설계 .claude\설계\사망퇴장_파티클리어\설계_v1.md 6.1 · 6.5) ──
# 퇴장 대기가 HUD 없는 회전마다 하단(clearAndExitText)을 한 번 더 읽어 클리어 문구 엄격이면 'clear', 3버튼 보상이면 'reward' 를 돌려줍니다('나가기' 전송 전후 모두).
#   화면 키 s-strong · s-weak · s-none = 클리어 화면(S)의 엄격 · 약한 · 문구 아님 판독(I5 · I1 · I6), reward3 = 3버튼 보상(I2), reward2-member = 파티원 두 버튼 보상(범위 밖)
#   가르는 바꿈(6.5): D88 '3b 를 게이트 뒤로'(정리 1) · D89 '3b 를 분류 앞으로'(9.2 - 고치기 전 워커는 8.5) · D89b '3b 를 분류 · 후보 갱신과 연속 갱신 사이로'(5.2 - 고치기 전 워커는 4.5) · D85 '가드 삭제'(9.2) · D92 '플래그만 보는 가드'(하단 판독 한 번 적음) ·
#   D90 '마감 재확인'(throw) · D93 '마감 회전의 최종 하단 판독'(clear) · POI 'if 를 -not $hud 밖으로'(첫 HUD 표본에 오염 값) · H1 '정리 모의 일관성 검사 끄기'(하니스)
function Get-RowDetectLogCount { param($Row) return ((Get-RowLogPrefixCount $Row $CLEAR_DETECT_LOG_HEAD) + (Get-RowLogPrefixCount $Row $REWARD_DETECT_LOG_HEAD)) }
function Get-RowBottomTally {
  # 하단 판독 수 · HUD 없는 유효 회전 수(HUD 판독이 있고 추적기 판독이 없으며 판독 가드 실패가 없는 회전 - 불변식 ⑮ 와 같은 정의)
  param($Row)
  $validNoHudTurns = 0
  foreach ($group in @(Get-RowTurnGroups $Row)) {
    $groupKinds = @($group.ToArray() | ForEach-Object { [string]$_.K })
    if (($groupKinds -contains 'read-hud') -and (-not ($groupKinds -contains 'read-quest')) -and (@($groupKinds | Where-Object { $BOTTOM_GUARD_FAIL_KINDS -contains $_ }).Count -eq 0)) { $validNoHudTurns++ }
  }
  return ('{0} · {1}' -f @(Get-RowEvents $Row 'read-bottom').Count, $validNoHudTurns)
}
function Get-RowBottomByTurnKind {
  # 회전 종류별 하단 판독 수: 팝업('나가기' 탐색) · 사망(문 아이콘) · HUD(추적기 판독) · HUD 없음(유효 회전 - 하단 판독 수/회전 수)
  param($Row)
  $popupBottom = 0; $deathBottom = 0; $hudBottom = 0; $noHudBottom = 0; $noHudTurns = 0
  foreach ($group in @(Get-RowTurnGroups $Row)) {
    $groupKinds = @($group.ToArray() | ForEach-Object { [string]$_.K })
    $groupBottom = @($groupKinds | Where-Object { $_ -eq 'read-bottom' }).Count
    if ($groupKinds -contains 'find-exit') { $popupBottom += $groupBottom }
    elseif (($groupKinds -contains 'click-icon') -or ($groupKinds -contains 'icon-fail')) { $deathBottom += $groupBottom }
    elseif ($groupKinds -contains 'read-quest') { $hudBottom += $groupBottom }
    elseif (($groupKinds -contains 'read-hud') -and (@($groupKinds | Where-Object { $BOTTOM_GUARD_FAIL_KINDS -contains $_ }).Count -eq 0)) { $noHudBottom += $groupBottom; $noHudTurns++ }
  }
  return ('팝업 {0} · 사망 {1} · HUD {2} · HUD 없음 {3}/{4}' -f $popupBottom, $deathBottom, $hudBottom, $noHudBottom, $noHudTurns)
}
# D79a 17:02 꼴 - '나가기' 전송 0: 문 아이콘(보냄) 뒤 S 문구 아님 → 엄격 1회전 → 다시 문구 아님. 엄격 회전에서 clear · 정리 0 · 감지 줄 꼬리 (문 아이콘 1회, '나가기' 0회)
#   (가르는 바꿈: 조건에 '나가기' 전송 요구를 더하면 90초 throw · 반환값 맞바꿈 · 오타)
$d79aNoneTurns = 3                                                             # 엄격 회전 앞의 문구 아님 회전 수(시나리오 값)
$d79aClearAt = $W_ICON + $d79aNoneTurns * $W_TURN                              # 엄격 회전 = 아이콘 회전 대기 뒤 넷째 회전(4.5)
$spec = New-RowSpec 'D79a'
$spec.IconAfter = @{ 1 = @(@{ D = 0.5; S = 's-none' }, @{ D = ($d79aClearAt - 0.5); S = 's-strong' }, @{ D = ($d79aClearAt + 0.5); S = 's-none' }) }
$row = Invoke-CheckedRow $spec
Check-Equal "D79a 전송 0 · S 엄격 1회전: clear · 시각 · 정리 · 감지 줄 (문 아이콘 1회, '나가기' 0회) 시각 · 하단 판독" ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds,
    @(Get-RowEvents $row 'overlay-call').Count, (Get-RowLogTimes $row ($CLEAR_DETECT_LOG_FORMAT -f 1, 0)), @(Get-RowEvents $row 'read-bottom').Count) `
  ('clear · {0} · 0 · {0} · {1}' -f (F1 $d79aClearAt), ($d79aNoneTurns + 1))
# D79b-가 문 아이콘(보냄) 뒤 첫 HUD 없음 회전에 S 엄격 → clear (꼬리 문 아이콘 1회) / D79b-나 처음부터 S 엄격(아이콘 0) → 첫 회전 clear (꼬리 문 아이콘 0회)
$spec = New-RowSpec 'D79b-가'
$spec.IconAfter = @{ 1 = @(@{ D = 0.5; S = 's-strong' }) }
$row = Invoke-CheckedRow $spec
Check-Equal "D79b-가 아이콘 뒤 첫 HUD 없음 회전 S 엄격: clear · 시각 · 감지 줄 (문 아이콘 1회, '나가기' 0회) 시각" ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, (Get-RowLogTimes $row ($CLEAR_DETECT_LOG_FORMAT -f 1, 0))) `
  ('clear · {0} · {0}' -f (F1 $W_ICON))
$spec = New-RowSpec 'D79b-나'
$spec.Timeline = @(@{ D = 0; S = 's-strong' })
$row = Invoke-CheckedRow $spec
Check-Equal "D79b-나 처음부터 S 엄격: clear · 시각 · 감지 줄 (문 아이콘 0회, '나가기' 0회) 시각 · 문 아이콘" ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, (Get-RowLogTimes $row ($CLEAR_DETECT_LOG_FORMAT -f 0, 0)),
    @(Get-RowEvents $row 'click-icon').Count) 'clear · 0.0 · 0.0 · 0'
# D80 '나가기' 전송 1 → 로딩 → S 엄격 1회전 → 문구 아님: 엄격 회전에서 clear · 정리 0 · 게이트 진단 · 안내 0 (꼬리 문 아이콘 1회, '나가기' 1회)
$d80At = Get-GridAtOrAfter $T_U0 $W_TURN ($T_EXIT + 4)                        # 로딩 4초 뒤 첫 회전(5.5)
$spec = New-RowSpec 'D80'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 's-strong' }, @{ D = 4.5; S = 's-none' }) }
$row = Invoke-CheckedRow $spec
Check-Equal "D80 전송 1 · 로딩 뒤 S 엄격 1회전: clear · 시각 · 정리 · 게이트 진단 · 안내 줄 · 감지 줄 (문 아이콘 1회, '나가기' 1회) 시각" ('{0} · {1:0.0} · {2} · {3} · {4} · {5}' -f $row.Result, $row.Seconds,
    @(Get-RowEvents $row 'overlay-call').Count, @(Get-RowEvents $row 'diag-gate').Count, (Get-RowLogPrefixCount $row $GATE_LOG_HEAD), (Get-RowLogTimes $row ($CLEAR_DETECT_LOG_FORMAT -f 1, 1))) `
  ('clear · {0} · 0 · 0 · 0 · {0}' -f (F1 $d80At))
# D81a 09:28 꼴 - 전송 1 · S 약한 문구 지속(3b 는 none) · 게이트 0.5초 앞에 화면이 문구 아님(정리가 아는 화면이 아님) → 정리 중앙 클릭이 보상으로 넘김 → 다음 회전 reward
#   (정리 1 · 진단 1 · 안내 1 - 고치기 전 워커는 보상 화면도 알 수 없음이라 정리 동안 멈춘 마감까지 throw)
$d81aOverlaySeconds = 5                                                        # 정리 길이(시나리오 값)
$spec = New-RowSpec 'D81a'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 's-weak' }, @{ D = ($T_GATE - $T_EXIT - 0.5); S = 's-none' }) }
$spec.OverlayPlan = @(@{ C = $d81aOverlaySeconds; Return = $true; After = @(@{ D = 0; S = 'reward3' }) })
$row = Invoke-CheckedRow $spec
Check-Equal "D81a 전송 1 · S 약한 문구 지속 → 게이트 정리 → 보상: reward · 시각 · 정리 · 게이트 진단 · 안내 줄 · 감지 줄 (문 아이콘 1회, '나가기' 1회) 시각" ('{0} · {1:0.0} · {2} · {3} · {4} · {5}' -f $row.Result, $row.Seconds,
    @(Get-RowEvents $row 'overlay-call').Count, @(Get-RowEvents $row 'diag-gate').Count, (Get-RowLogPrefixCount $row $GATE_LOG_HEAD), (Get-RowLogTimes $row ($REWARD_DETECT_LOG_FORMAT -f 1, 1))) `
  ('reward · {0} · 1 · 1 · 1 · {0}' -f (F1 ($T_GATE + $d81aOverlaySeconds)))
# D81b 남는 틈(설계 R2) - 전송 1 · S 약한 문구 지속(게이트 회전도 약한 문구 - 실물 정리는 첫 판정에서 아는 화면으로 보고 입력 없이 거짓) → 90초 throw (지금과 같음).
#   하단 판독은 HUD 없는 유효 회전마다: 시계 생성부터 마감 앞 마지막 회전까지 + 게이트 정리 뒤 같은 시각 회전 1
$d81bTurns = ((Get-GridAtOrAfter $T_U0 $W_TURN $EXIT_LIMIT) - $W_TURN - $T_U0) / $W_TURN + 1 + 1
$spec = New-RowSpec 'D81b'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 's-weak' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D81b 전송 1 · S 약한 문구 지속: throw · 시각 · 정리 · 감지 줄' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'overlay-call').Count, (Get-RowDetectLogCount $row)) `
  ('throw · {0} · 1 · 0' -f (F1 (Get-GridAtOrAfter $T_U0 $W_TURN $EXIT_LIMIT)))
Check-Equal 'D81b 하단 판독 · HUD 없는 유효 회전' (Get-RowBottomTally $row) ('{0} · {0}' -f $d81bTurns)
# D82a · b '나가기' 전송 0 · 문 아이콘 뒤 S 문구 아님 / 약한 문구 지속 → 90초 throw · 감지 줄 0 (약한 문구 · 넓은 식을 받는 바꿈이면 b 가 clear)
$d82Turns = ((Get-GridAtOrAfter $W_ICON $W_TURN $EXIT_LIMIT) - $W_ICON) / $W_TURN   # 아이콘 회전 대기 뒤 마감 앞 마지막 회전까지(전송 0 이라 정리 없음)
foreach ($d82Case in @(@{ Id = 'D82a'; S = 's-none' }, @{ Id = 'D82b'; S = 's-weak' })) {
  $spec = New-RowSpec $d82Case.Id
  $spec.IconAfter = @{ 1 = @(@{ D = 0.5; S = $d82Case.S }) }
  $row = Invoke-CheckedRow $spec
  Check-Equal ('{0} 전송 0 · {1} 지속: throw · 시각 · 정리 · 감지 줄' -f $d82Case.Id, $d82Case.S) ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'overlay-call').Count, (Get-RowDetectLogCount $row)) `
    ('throw · {0} · 0 · 0' -f (F1 (Get-GridAtOrAfter $W_ICON $W_TURN $EXIT_LIMIT)))
  Check-Equal ('{0} 하단 판독 · HUD 없는 유효 회전' -f $d82Case.Id) (Get-RowBottomTally $row) ('{0} · {0}' -f $d82Turns)
}
# D83a · b 3버튼 보상 - 전송 전(문 아이콘 뒤) / 전송 뒤(로딩 뒤): reward · 정리 0 (꼬리 횟수 = 실제 전송)
$spec = New-RowSpec 'D83a'
$spec.IconAfter = @{ 1 = @(@{ D = 0.5; S = 'reward3' }) }
$row = Invoke-CheckedRow $spec
Check-Equal "D83a 전송 전 3버튼 보상: reward · 시각 · 정리 · 감지 줄 (문 아이콘 1회, '나가기' 0회) 시각" ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'overlay-call').Count,
    (Get-RowLogTimes $row ($REWARD_DETECT_LOG_FORMAT -f 1, 0))) ('reward · {0} · 0 · {0}' -f (F1 $W_ICON))
$spec = New-RowSpec 'D83b'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'reward3' }) }
$row = Invoke-CheckedRow $spec
Check-Equal "D83b 전송 뒤 3버튼 보상: reward · 시각 · 정리 · 감지 줄 (문 아이콘 1회, '나가기' 1회) 시각" ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'overlay-call').Count,
    (Get-RowLogTimes $row ($REWARD_DETECT_LOG_FORMAT -f 1, 1))) ('reward · {0} · 0 · {0}' -f (F1 (Get-GridAtOrAfter $T_U0 $W_TURN ($T_EXIT + 4))))
# D84 파티원 두 버튼 보상(범위 밖 - 설계 2.5 · 이 맥락 관측 0): 지금과 같음(게이트 정리 - 실물 정리는 아는 화면이라 입력 없이 거짓 → 90초 throw) · 감지 줄 0
$spec = New-RowSpec 'D84'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'reward2-member' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D84 전송 1 · 파티원 두 버튼 보상 지속: throw · 시각 · 정리 · 감지 줄' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'overlay-call').Count, (Get-RowDetectLogCount $row)) `
  ('throw · {0} · 1 · 0' -f (F1 (Get-GridAtOrAfter $T_U0 $W_TURN $EXIT_LIMIT)))
Check-Equal 'D84 하단 판독 · HUD 없는 유효 회전' (Get-RowBottomTally $row) ('{0} · {0}' -f $d81bTurns)
# D85 S 엄격 회전의 하단 판독만 캡처 실패 → 그 회전 결론 없음 → 동결 → 탐침 복구 표식 → clear (가르는 바꿈: 가드 삭제 - 빈 글로 none 뒤 회전 끝 대기라 9.2)
$d85FailAt = Get-GridAtOrAfter $T_U0 $W_TURN ($T_EXIT + 4)                    # S 엄격 첫 회전(5.5)
$spec = New-RowSpec 'D85'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 's-strong' }) }
$spec.FailWindows = @(@{ From = $d85FailAt; Until = ($d85FailAt + 0.1); Names = @('bottom'); Count = 1 })
$row = Invoke-CheckedRow $spec
Check-Equal "D85 S 엄격 회전의 하단 판독 실패: clear · 시각 · 하단 판독 실패 · 정리 · 감지 줄 (문 아이콘 1회, '나가기' 1회) 시각" ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds,
    @(Get-RowEvents $row 'bottom-fail').Count, @(Get-RowEvents $row 'overlay-call').Count, (Get-RowLogTimes $row ($CLEAR_DETECT_LOG_FORMAT -f 1, 1))) `
  ('clear · {0} · 1 · 0 · {0}' -f (F1 ($d85FailAt + $T_RECOVER)))
# D86a · b · c 하단 판독 중 창 좌표 throw(공용 판독 문구) - a 원인 gameWindowGone → catch → 동결 → clear / b 같은 꼴에 동결 중 게임 종료 → 코드 4 / c 원인 불일치(최소화) → 다시 던짐
foreach ($d86Case in @(
    @{ Id = 'D86a'; Cause = 'gameWindowGone'; Exit = $false; Expected = ('clear · {0} · 1' -f (F1 ($d85FailAt + $T_RECOVER))) }
    @{ Id = 'D86b'; Cause = 'gameWindowGone'; Exit = $true; Expected = ('exit4 · {0} · 1' -f (F1 $d85FailAt)) }
    @{ Id = 'D86c'; Cause = 'minimized'; Exit = $false; Expected = ('throw · {0} · 1' -f (F1 $d85FailAt)) })) {
  $spec = New-RowSpec $d86Case.Id
  $spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 's-strong' }) }
  $spec.FailWindows = @(@{ From = $d85FailAt; Until = ($d85FailAt + 0.1); Names = @('bottom'); Count = 1; Cause = $d86Case.Cause; Throw = $READ_TEXT_MSG })
  $spec.GameExitOnFreeze = [bool]$d86Case.Exit
  if ($d86Case.Cause -eq 'minimized') { $spec.ExpectedThrow = $READ_TEXT_MSG }
  $row = Invoke-CheckedRow $spec
  Check-Equal ('{0} 하단 판독 중 창 좌표 throw (원인 {1}{2}): 결과 · 시각 · 하단 판독 실패' -f $d86Case.Id, $d86Case.Cause, $(if ($d86Case.Exit) { ' · 동결 중 게임 종료' } else { '' })) `
    ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'bottom-fail').Count) $d86Case.Expected
}
# D87a · b 하단 판독 자리(D1 · D2 꼴): HUD 없는 유효 회전마다 1회 · 팝업 · 사망 · HUD 회전 0 (가르는 바꿈: '-not $hud' 삭제 - HUD 회전의 하단 판독은 표 밖 화면이라 하니스 오류)
$spec = New-RowSpec 'D87a'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D87a D1 꼴: left · 회전 종류별 하단 판독 (HUD 없음 = 시계 생성부터 로딩 끝까지)' ('{0} · {1}' -f $row.Result, (Get-RowBottomByTurnKind $row)) `
  ('left · 팝업 0 · 사망 0 · HUD 0 · HUD 없음 {0}/{0}' -f ((($T_EXIT + 4) - $T_U0) / $W_TURN))
$spec = New-RowSpec 'D87b'
$spec.OverlayPlan = @(@{ C = 20; Return = $true; After = @(@{ D = 0; S = 'field' }) })
$row = Invoke-CheckedRow $spec
Check-Equal 'D87b D2 꼴: left · 회전 종류별 하단 판독 (HUD 없음 = 시계 생성부터 게이트 회전까지)' ('{0} · {1}' -f $row.Result, (Get-RowBottomByTurnKind $row)) `
  ('left · 팝업 0 · 사망 0 · HUD 0 · HUD 없음 {0}/{0}' -f (($T_GATE - $T_U0) / $W_TURN + 1))
# D88 게이트 회전에 처음 S 엄격(게이트 0.5초 앞에 화면이 바뀜): clear · 정리 0 · 게이트 진단 0 · 안내 0 (가르는 바꿈: 3b 를 게이트 뒤로 - 정리 1)
$spec = New-RowSpec 'D88'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'npc' }, @{ D = ($T_GATE - $T_EXIT - 0.5); S = 's-strong' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D88 게이트 회전에 처음 S 엄격: clear · 시각 · 정리 · 게이트 진단 · 안내 줄' ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'overlay-call').Count,
    @(Get-RowEvents $row 'diag-gate').Count, (Get-RowLogPrefixCount $row $GATE_LOG_HEAD)) ('clear · {0} · 0 · 0 · 0' -f (F1 $T_GATE))
# D89 필드 1표본 → npc 회전의 하단 판독 실패 → 동결 · 복구 → 필드 2표본 = left (그 실패 회전은 연속 갱신 뒤라 필드 연속이 이미 0 - left 가 한 회전 늦어짐.
#   가르는 바꿈: 3b 를 분류 · 연속 갱신 앞으로 옮기면 연속 1 이 남아 9.2, 고치기 전 워커는 실패 없이 8.5)
$spec = New-RowSpec 'D89'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 'field' }, @{ D = 5; S = 'npc' }, @{ D = 6; S = 'field' }) }
$spec.FailWindows = @(@{ From = ($T_EXIT + 5); Until = ($T_EXIT + 5 + 0.1); Names = @('bottom'); Count = 1 })
$row = Invoke-CheckedRow $spec
Check-Equal 'D89 필드 1 → npc 회전 하단 판독 실패 → 필드 2: left · 시각 · 하단 판독 실패' ('{0} · {1:0.0} · {2}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'bottom-fail').Count) `
  ('left · {0} · 1' -f (F1 ($T_EXIT + 5 + $T_RECOVER + $W_TURN)))
# D89b '나가기' 전(전송 0) 필드 1표본 → npc 회전의 하단 판독 실패 → 동결 · 복구 → 필드 2표본 = stay (그 실패 회전도 연속 갱신 뒤라 필드 연속이 이미 0 - stay 가 한 회전 늦어짐).
#   D89 의 'left' 는 분류 바로 뒤에 갱신되는 필드 후보 연속도 보므로 3b 가 '분류 · 후보 갱신' 과 '필드 · 던전 안 연속 갱신' 사이로 옮겨 가도 통과합니다 - 그 자리는 후보 연속을
#   보지 않는 전송 전 stay 가 가릅니다(12-05 구현 단계 변이 R03). 가르는 바꿈: 3b 를 연속 갱신 앞으로 옮기면 실패 회전이 필드 연속 1 을 남겨 5.2, 고치기 전 워커는 실패 없이 4.5
$spec = New-RowSpec 'D89b'
$spec.IconAfter = @{ 1 = @(@{ D = 0.5; S = 'field' }, @{ D = ($W_ICON + 0.5); S = 'npc' }, @{ D = ($W_ICON + $W_TURN + 0.5); S = 'field' }) }
$spec.FailWindows = @(@{ From = ($W_ICON + $W_TURN); Until = ($W_ICON + $W_TURN + 0.1); Names = @('bottom'); Count = 1 })
$row = Invoke-CheckedRow $spec
Check-Equal 'D89b 나가기 전 필드 1 → npc 회전 하단 판독 실패 → 필드 2: stay · 시각 · 하단 판독 실패 · 정리' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'bottom-fail').Count, @(Get-RowEvents $row 'overlay-call').Count) `
  ('stay · {0} · 1 · 0' -f (F1 ($W_ICON + $W_TURN + $T_RECOVER + $W_TURN)))
# D90 마감 앞 마지막 회전의 하단 판독이 마감을 넘겨 끝났는데(판독 비용) 그 글이 S 엄격 → clear (마감 재확인 없음 - 설계 2.2 · 'left' 선례). 고치기 전 워커는 90초 throw
$d90LastTurn = (Get-GridAtOrAfter $W_ICON $W_TURN $EXIT_LIMIT) - $W_TURN      # 마감 앞 마지막 회전(89.5)
$d90ReadEnd = $EXIT_LIMIT + 0.5                                                # 그 회전의 하단 판독이 끝나는 시각(마감 뒤 - 시나리오 값)
$spec = New-RowSpec 'D90'
$spec.IconAfter = @{ 1 = @(@{ D = 0.5; S = 'npc' }, @{ D = $EXIT_LIMIT; S = 's-strong' }) }
$spec.ReadCosts = @(@{ Name = 'bottom'; From = ($d90LastTurn - 0.1); Until = ($d90LastTurn + 0.1); Ms = (($d90ReadEnd - $d90LastTurn) * 1000) })
$row = Invoke-CheckedRow $spec
Check-Equal "D90 마감 직전 회전 하단 판독이 마감을 넘김 · S 엄격: clear · 시각 · 감지 줄 (문 아이콘 1회, '나가기' 0회) 시각 · 마감 진단" ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds,
    (Get-RowLogTimes $row ($CLEAR_DETECT_LOG_FORMAT -f 1, 0)), @(Get-RowEvents $row 'diag-timeout').Count) ('clear · {0} · {0} · 0' -f (F1 $d90ReadEnd))
# D91 게이트 정리가 화면을 S 엄격으로 바꿈 → 다음 회전 clear · 정리 1 (고치기 전 워커는 그 화면도 알 수 없음이라 정리 동안 멈춘 마감까지 throw)
$d91OverlaySeconds = 10                                                        # 정리 길이(시나리오 값)
$spec = New-RowSpec 'D91'
$spec.OverlayPlan = @(@{ C = $d91OverlaySeconds; Return = $true; After = @(@{ D = 0; S = 's-strong' }) })
$row = Invoke-CheckedRow $spec
Check-Equal "D91 게이트 정리 → S 엄격: clear · 시각 · 정리 · 감지 줄 (문 아이콘 1회, '나가기' 1회) 시각" ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'overlay-call').Count,
    (Get-RowLogTimes $row ($CLEAR_DETECT_LOG_FORMAT -f 1, 1))) ('clear · {0} · 1 · {0}' -f (F1 ($T_GATE + $d91OverlaySeconds)))
# D92 하단 판독 안에서 실패 등록 뒤 같은 판독 안 복구(플래그 거짓 · 일련번호 바뀜 - 합성) + S 엄격 글 → 그 회전 결론 없음 → 같은 시각 다음 회전 clear
#   (가드의 일련번호 몫 - 가르는 바꿈: 플래그만 보는 가드는 그 회전의 글로 clear 해 하단 판독이 한 번 적음)
$spec = New-RowSpec 'D92'
$spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 's-strong' }) }
$spec.FailWindows = @(@{ From = $d85FailAt; Until = ($d85FailAt + 0.1); Names = @('bottom'); Count = 1; RecoverInRead = $true })
$row = Invoke-CheckedRow $spec
$d92BottomTimes = @(for ($bottomTurn = $T_U0; $bottomTurn -le ($d85FailAt + 0.000001); $bottomTurn += $W_TURN) { F1 $bottomTurn }) + @(F1 $d85FailAt)
Check-Equal 'D92 하단 판독 안 실패 · 복구 + S 엄격: clear · 시각 · 하단 판독 실패 · 하단 판독 시각' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds, @(Get-RowEvents $row 'bottom-fail').Count, (Get-RowTimes $row 'read-bottom')) `
  ('clear · {0} · 1 · {1}' -f (F1 $d85FailAt), ($d92BottomTimes -join ','))
# D93 남는 틈 R2 마감 경계(설계 2.5 · 리뷰 1/2 합의): 마감 앞 마지막 회전까지 하단 문구 아님, 마감(90초)에 화면이 S 엄격으로 바뀜 → 마감 회전은 판독 없이 90초 throw ·
#   마감 이후 하단 판독 0 · 감지 줄 0 (지금과 같음. 가르는 바꿈: 마감 throw 앞에 최종 하단 판독을 더하면 clear - D11 '복구 뒤 판독 0' 과 함께)
$spec = New-RowSpec 'D93'
$spec.IconAfter = @{ 1 = @(@{ D = 0.5; S = 's-none' }, @{ D = $EXIT_LIMIT; S = 's-strong' }) }
$row = Invoke-CheckedRow $spec
Check-Equal 'D93 마감 회전에 처음 S 엄격: throw · 시각 · 마감 이후 하단 판독 · 감지 줄' ('{0} · {1:0.0} · {2} · {3}' -f $row.Result, $row.Seconds,
    @(Get-RowEvents $row 'read-bottom' | Where-Object { [double]$_.T -ge $EXIT_LIMIT }).Count, (Get-RowDetectLogCount $row)) ('throw · {0} · 0 · 0' -f (F1 (Get-GridAtOrAfter $W_ICON $W_TURN $EXIT_LIMIT)))
# POI 오염 쌍둥이(설계 6.1): 첫 표본이 HUD 인 D27 · D28 꼴을 오염 블록의 하단 판정 값 'clear' · 'reward' 로 두 번씩 - D27 · D28 과 같음(stay · 하단 판독 0).
#   가르는 바꿈: 하단 판정 if 를 '-not $hud' 밖으로 옮기면 HUD 회전에서 대입 없이 읽어 부르는 쪽 오염 값으로 첫 표본에 clear · reward
foreach ($poiCase in @(
    @{ Id = 'POI-inside-clear'; S = 'inside'; Kind = 'clear' }, @{ Id = 'POI-inside-reward'; S = 'inside'; Kind = 'reward' },
    @{ Id = 'POI-field-clear'; S = 'field'; Kind = 'clear' }, @{ Id = 'POI-field-reward'; S = 'field'; Kind = 'reward' })) {
  $spec = New-RowSpec $poiCase.Id
  $spec.Timeline = @(@{ D = 0; S = $poiCase.S })
  $spec.PoisonClearKind = $poiCase.Kind
  $row = Invoke-CheckedRow $spec
  Check-Equal ('{0} 첫 표본 {1} · 오염 하단 판정 {2}: stay · 시각 · 하단 판독 · 감지 줄 · 정리' -f $poiCase.Id, $poiCase.S, $poiCase.Kind) ('{0} · {1:0.0} · {2} · {3} · {4}' -f $row.Result, $row.Seconds,
      @(Get-RowEvents $row 'read-bottom').Count, (Get-RowDetectLogCount $row), @(Get-RowEvents $row 'overlay-call').Count) ('stay · {0} · 0 · 0 · 0' -f (F1 $W_TURN))
}
# H1a · b · c 하니스 자기 점검(리뷰 2/2 P1 - 음성 고정): D81b 꼴(전송 1 · 게이트 회전 화면 s-weak = 실물 정리가 아는 화면)에 실물과 어긋난 정리 계획을 일부러 줌 -
#   (a) 화면 전환(After 보상) (b) 시간(C > 0) (c) 반환 참. 세 행 모두 하니스 오류 · 정리 모의 일관성 문구 그대로. Invoke-DeathExitRow 로 따로 불러 ⑭ 집계 밖
#   (D81b 는 일관된 계획이라 일관성 검사를 지워도 통과 - 검사 자체를 이 세 행이 고정)
foreach ($h1Case in @(
    @{ Id = 'H1a'; Plan = @{ C = 0; Return = $false; After = @(@{ D = 0; S = 'reward3' }) } }
    @{ Id = 'H1b'; Plan = @{ C = 5; Return = $false } }
    @{ Id = 'H1c'; Plan = @{ C = 0; Return = $true } })) {
  $spec = New-RowSpec $h1Case.Id
  $spec.ExitAfter = @{ 1 = @(@{ D = 0; S = 'loading' }, @{ D = 4; S = 's-weak' }) }
  $spec.OverlayPlan = @($h1Case.Plan)
  $row = Invoke-DeathExitRow -Spec $spec
  Check-Equal ('{0} 하니스 자기 점검 - 아는 화면(s-weak)에 어긋난 정리 계획: 결과 · 일관성 문구 그대로' -f $h1Case.Id) ('{0} · {1}' -f $row.Result, ([string]$row.Message -ceq ($OVERLAY_CONSISTENCY_MSG -f 's-weak'))) 'harness · True'
}

Check-True ('§3 행 공통 불변식 ①~⑯ - {0}행' -f $script:invariantRowCount) ($script:invariantProblems.Count -eq 0) ((@($script:invariantProblems) | Select-Object -First 8) -join ' | ')
$script:bodyCompleted = $true
} finally {
  # 본문 완주 표지(§1 앞 주석) - 본문 try 를 끝까지 돌지 못했으면 FAIL 한 줄
  if (-not $script:bodyCompleted) {
    'FAIL 본문이 끝까지 돌지 않았습니다 (break · continue · exit 가 행 밖으로 샜거나 오류가 본문을 끊음 - 오류면 아래에 trap 줄이 이어짐)'
    $script:fails++
  }
}

exit $fails
