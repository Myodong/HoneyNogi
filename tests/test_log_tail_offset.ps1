# GUI 로그 증분 읽기가 한글 경계·미완성 줄·파일 재생성을 안전하게 처리하는지 검사합니다.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$root = Split-Path -Parent $PSScriptRoot
$guiPath = Join-Path $root 'mabinogi_gui.ps1'
Invoke-Expression ((Get-SourceFunctionDefinitions -Path $guiPath -Names @('Read-NewLogLines', 'Convert-WorkerLogLineForGui', 'Remove-WorkerDoneMarkerTails')) -join "`n")

$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ($Actual -eq $Expected) { "OK   $Name" }
  else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }
}

$temp = Join-Path ([IO.Path]::GetTempPath()) ("honeynogi_log_tail_{0}.log" -f [guid]::NewGuid().ToString('N'))
$utf8Bom = New-Object System.Text.UTF8Encoding($true)
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
try {
  $complete = $utf8Bom.GetBytes("첫 줄`r`n")
  $second = $utf8NoBom.GetBytes("둘째 줄`r`n")
  $partialLength = [Math]::Max(1, $second.Length - 2)
  $initial = New-Object byte[] ($complete.Length + $partialLength)
  [Array]::Copy($complete, 0, $initial, 0, $complete.Length)
  [Array]::Copy($second, 0, $initial, $complete.Length, $partialLength)
  [IO.File]::WriteAllBytes($temp, $initial)

  [long]$offset = 0
  $first = @(Read-NewLogLines -Path $temp -Offset ([ref]$offset))
  Check-Equal '완성된 첫 한글 줄만 반환' ($first -join '|') '첫 줄'
  Check-Equal '미완성 줄 앞까지만 오프셋 이동' $offset $complete.Length

  $stream = [IO.File]::Open($temp, [IO.FileMode]::Append, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite)
  try { $stream.Write($second, $partialLength, ($second.Length - $partialLength)) }
  finally { $stream.Dispose() }
  $secondRead = @(Read-NewLogLines -Path $temp -Offset ([ref]$offset))
  Check-Equal '한글 바이트가 완성된 뒤 둘째 줄 반환' ($secondRead -join '|') '둘째 줄'
  $none = @(Read-NewLogLines -Path $temp -Offset ([ref]$offset))
  Check-Equal '이미 읽은 줄을 중복 반환하지 않음' $none.Count 0

  [IO.File]::WriteAllText($temp, "새 파일`r`n", $utf8Bom)
  $resetRead = @(Read-NewLogLines -Path $temp -Offset ([ref]$offset))
  Check-Equal '파일이 짧아지면 처음부터 다시 읽음' ($resetRead -join '|') '새 파일'
} finally {
  Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue
}

# ── 배열 풀림 계약 (2026-08-09 감사) ────────────────────────────────────────
# 위 케이스들은 전부 테스트가 **스스로 @() 로 감싸** 호출하고 있어, 호출부가 감싸지 않는
# 계약 위반을 원리상 검출할 수 없었습니다. 실제로 GUI 타이머의 두 호출부가 감싸지 않아
# 새 줄이 1줄뿐인 틱마다 그 줄이 통째로 사라지고 [완료] 사유 수집도 실패했습니다.
# 여기서는 (a) 감싸지 않으면 정말 문자열로 풀린다는 것과 (b) GUI 호출부가 감쌌다는 것을
# 각각 못 박습니다.
$temp2 = Join-Path ([IO.Path]::GetTempPath()) ("honeynogi_log_unroll_{0}.log" -f [guid]::NewGuid().ToString('N'))
try {
  # (1) 1줄 - PS 5.1 파이프라인에서 문자열로 풀립니다 (실사고 지점)
  [IO.File]::WriteAllText($temp2, "10:00:00 [던전] 한 줄`r`n", $utf8Bom)
  [long]$off2 = 0
  $rawOne = Read-NewLogLines -Path $temp2 -Offset ([ref]$off2)
  Check-Equal '풀림 계약: 1줄 반환은 감싸지 않으면 string' ($rawOne -is [string]) $true
  Check-Equal '풀림 계약: 감싸지 않은 인덱스는 첫 글자(사고 증상)' ([string]$rawOne[0]) '1'
  Check-Equal '풀림 계약: @() 로 감싸면 줄 1개' (@($rawOne).Count) 1
  Check-Equal '풀림 계약: @() 로 감싼 인덱스는 줄 전체' (@($rawOne)[0]) '10:00:00 [던전] 한 줄'

  # (2) 2줄 - 감싸지 않아도 배열 (그래서 이 사고가 1줄 틱에서만 조용히 났습니다)
  [IO.File]::WriteAllText($temp2, "10:00:00 첫 줄`r`n10:00:01 둘째 줄`r`n", $utf8Bom)
  [long]$off3 = 0
  $rawTwo = Read-NewLogLines -Path $temp2 -Offset ([ref]$off3)
  Check-Equal '풀림 계약: 2줄이면 감싸지 않아도 배열' ($rawTwo -is [object[]]) $true

  # (3) 0줄 - 호출을 직접 감싸면 0개 (변수에 담은 뒤 감싸면 @($null)=1 이 되므로 주의)
  [long]$off4 = 0
  Check-Equal '풀림 계약: 새 줄 없으면 감싼 결과 0개' `
    (@(Read-NewLogLines -Path $temp2 -Offset ([ref]$off3)).Count) 0
} finally {
  Remove-Item -LiteralPath $temp2 -Force -ErrorAction SilentlyContinue
}

$guiRaw = Get-Content -LiteralPath $guiPath -Raw -Encoding UTF8
# 호출부 계약: 4곳(타이머 통상 tail 의 기본/복구 로그 + 종료 처리 공통 최종 수집 Invoke-ExitLogFinalCollect 의 기본/복구 로그) 전부
# @() 로 감싸야 합니다. 감사 당시 종료 마무리 2곳은 이미 감싸져 있었고 타이머 2곳만 빠져 있었습니다. 원문(주석 포함)을 세므로 GUI 의
# 새 주석에는 그 호출 조각을 쓰지 않습니다 (구현 명세 ① 2.0 체크리스트 11).
Check-Equal 'GUI: Read-NewLogLines 호출 4곳 모두 @() 로 감쌈 (2026-09-25 코드 10 분기의 잔여 수집 추가로 4→5, 복구 로그 수집 추가로 6, 2026-10-09 코드 10·코드 4 사본을 공통 최종 수집의 출처별 2곳으로 합쳐 4)' `
  ([regex]::Matches($guiRaw, '@\(Read-NewLogLines ').Count) 4
Check-Equal 'GUI: 감싸지 않은 Read-NewLogLines 대입 없음' `
  ([regex]::Matches($guiRaw, '=\s*Read-NewLogLines ').Count) 0
if ($guiRaw.Contains('\[설정\]|\[준비\]\s*게임 확인:\s*PID')) {
  'OK   회차별 게임 PID는 파일에만 남기고 GUI에서 숨김'
} else {
  'FAIL 회차별 게임 PID GUI 필터가 없습니다'
  $fails++
}
if ($guiRaw.Contains('^\[\d{4}-\d{2}-\d{2}\]\s*자동화 로그\s*\(시작')) {
  'OK   자동화 로그 날짜/시작 시각 머리글은 파일에만 남기고 GUI에서 숨김'
} else {
  'FAIL 자동화 로그 날짜/시작 시각 머리글 GUI 필터가 없습니다'
  $fails++
}
Check-Equal 'GUI: 숫자 단독 노이즈 줄 숨김' `
  (Convert-WorkerLogLineForGui '1' $false) $null
# [진단] 줄은 전체 화면 숨김·파일 보존 (2026-08-15 사용자 피드백 2회 - 소멸 판정 한정에서
# 확대. 화면에는 [오류]/[경고]/[완료] 요약이 남는다)
Check-Equal 'GUI: 소멸 판정 계측 줄 숨김' `
  (Convert-WorkerLogLineForGui "12:00:00 [진단] 소멸 판정 1/3 - 좁은 'x' / 넓은 'y' / HUD 보임" $false) $null
Check-Equal 'GUI: 소멸 판정 근거 캡처 줄 숨김' `
  (Convert-WorkerLogLineForGui '12:00:00 [진단] 소멸 판정 근거 - 화면 캡처 저장: C:\x.png' $false) $null
Check-Equal 'GUI: 오류 경로 [진단] 줄도 숨김 (2026-08-15 계약 반전)' `
  (Convert-WorkerLogLineForGui '12:00:00 [진단] 채집 대상 미발견 - 상세 영역 판독: ''x''' $false) $null
Check-Equal 'GUI: 메시지 중간에 인용된 [진단] 문자열은 숨기지 않음 (태그 앵커링)' `
  ([bool](Convert-WorkerLogLineForGui '12:00:00 [오류] 어떤 문제 - 자세한 내용은 [진단] 줄 참고' $false)) $true
Check-Equal 'GUI: 오류/완료 요약 줄은 계속 표시' `
  ([bool](Convert-WorkerLogLineForGui '12:00:00 [완료] 채집 대상 미발견 - 조건부 정지' $false)) $true

$workerPath = Join-Path $root 'mabinogi_run_once.ps1'
$workerRaw = Get-Content -LiteralPath $workerPath -Raw -Encoding UTF8
Check-Equal '오류 이미지·로그가 동일한 시각 기본 이름 공유' `
  ($workerRaw.Contains('$diagBaseName = "error_$diagStamp"') -and
   $workerRaw.Contains('Join-Path $logDir "$diagBaseName.png"') -and
   $workerRaw.Contains('Join-Path $logDir "$diagBaseName.log"')) $true
$matchingNotice = "[안내] '커스텀 반복'은 설정과 무관하게 '우연한 만남'으로 진행합니다."
# 2026-07-28 심층던전 추가: 던전/심층 커스텀 시작 분기가 각각 1회씩 기록 (소스 2곳,
# 실행 시에는 카테고리별로 한 번만 출력됨)
Check-Equal '커스텀 매칭 안내는 GUI 시작 시 한 번만 기록' `
  ([regex]::Matches($guiRaw, [regex]::Escape($matchingNotice)).Count) 2
Check-Equal '커스텀 시작 안내에서 불필요한 던전 구분 설명 제거' `
  ($guiRaw.Contains("Add-GuiLog '[안내] 커스텀 반복: 시작 시 열어 둔 던전 하나에서 리스트 순서대로 동작합니다.'")) $true
Check-Equal '커스텀 시작 안내의 이전 괄호 문구 제거' `
  ($guiRaw.Contains('리스트 순서대로 동작합니다 (리스트에 던전 구분 없음).')) $false
Check-Equal '불필요한 커스텀 은동전 소모 시작 안내 제거' `
  ($guiRaw.Contains("Add-GuiLog '[안내] 커스텀 반복: 은동전 항목은 실제로 은동전이 소모됩니다.'")) $false
Check-Equal 'GUI 커스텀 시작 로그를 회차와 항목 번호 한 줄로 통합' `
  ($guiRaw.Contains('Add-GuiLog "=== ${cycleNumber}회차 시작($($customContext.Index + 1)/$($customContext.Total)) ==="')) $true
Check-Equal '이전 커스텀 항목 시작 별도 로그 제거' `
  ($guiRaw.Contains('Add-GuiLog "[커스텀] $($customContext.Position) 항목 시작"')) $false
Check-Equal '워커의 중복 커스텀 항목 시작 로그 제거' `
  ($workerRaw.Contains('Write-RunLog "[커스텀] $customPosLabel 항목 시작 -')) $false
Check-Equal '워커의 회차별 커스텀 매칭 안내 제거' `
  ($workerRaw.Contains('Write-RunLog "[커스텀] 매칭은 설정과 무관하게 ''우연한 만남''으로 진행합니다')) $false
# 2026-07-28 심층던전 추가: 시작 태그가 모드 변수([던전]/[심층] = $script:contentTag)로 바뀜
Check-Equal '던전 시작 로그는 간결한 항목 라벨과 매칭만 표시' `
  ($workerRaw.Contains('Write-RunLog "$($script:contentTag) 자동화 시작: $(Format-CustomItemLabel -Item $dungeonRunItem), 매칭 ''$ndMatching''"')) $true
# v2.1.6 태그 동적화 전수 가드: Write-RunLog 의 '[던전]' 리터럴 태그는 0곳이어야 한다
# (공용 흐름 76곳 일괄 전환 - 새 로그가 리터럴로 들어오면 심층 회차에 [던전]으로 찍히는
# 회귀. LogTag 기본값·태그 판정식·contentTag 대입은 Write-RunLog 가 아니라 안 걸림)
Check-Equal '워커: Write-RunLog [던전] 리터럴 잔존 0곳' `
  ([regex]::Matches($workerRaw, 'Write-RunLog\s+["'']\[던전\]').Count) 0
# LogTag/LogPrefix 파라미터로 리터럴이 재유입되는 변이도 차단 (Codex 지적 - 위 가드의 사각)
Check-Equal '워커: -LogTag/-LogPrefix [던전] 리터럴 잔존 0곳' `
  ([regex]::Matches($workerRaw, "-Log(Tag|Prefix)\s+'\[던전\]").Count) 0
# v2.1.6 태그 동적화: 아래 3곳도 [던전] 리터럴 → $script:contentTag (심층 [심층] 교정)
Check-Equal '던전 선택 로그는 스테이지 대신 구역으로 표시' `
  ($workerRaw.Contains('Write-RunLog "$($script:contentTag) 구역 $ndStage 선택 확인 (진입 버튼: ${stageFloor}층 ${stageArea}구역 진입)"')) $true
Check-Equal '던전 공물 소모량 확인 로그 간소화' `
  ($workerRaw.Contains('Write-RunLog "$($script:contentTag) 공물 소모량 ${actualCost}개 확인"')) $true
Check-Equal '던전 우연한 만남 토글 끔 로그 간소화' `
  ($workerRaw.Contains('Write-RunLog "$($script:contentTag) ''우연한 만남'' 토글 끔"')) $true
Check-Equal '원본 로그에서도 콘텐츠 단계 번호 제거' `
  ([regex]::Matches($workerRaw, '\[(?:던전|사냥터|어비스|파티원)\]\s*\d+\.').Count) 0

# 원본 파일 로그는 유지하면서 GUI에서만 숨기거나 요약하는 규칙을 실제 운영 함수로 검증합니다.
Check-Equal 'GUI: 우연한 만남 적용 성공 로그 숨김' `
  (Convert-WorkerLogLineForGui "10:00:00 [던전] '우연한 만남' 토글 켜짐 확인" $true) $null
Check-Equal 'GUI: 우연한 만남 실패 경고는 유지' `
  (Convert-WorkerLogLineForGui "10:00:00 [경고] '우연한 만남' 토글이 켜진 것을 확인하지 못했습니다" $true) `
  "10:00:00 [경고] '우연한 만남' 토글이 켜진 것을 확인하지 못했습니다"
Check-Equal 'GUI: 난이도 클릭 세부 로그 숨김' `
  (Convert-WorkerLogLineForGui "10:00:00 [던전] 난이도 '어려움' 클릭" $true) $null
Check-Equal 'GUI: 구역 선택 확인은 유지' `
  (Convert-WorkerLogLineForGui '10:00:00 [던전] 구역 1-2 선택 확인' $true) `
  '10:00:00 [던전] 구역 1-2 선택 확인'
Check-Equal 'GUI: 카드별 설정 성공 로그 숨김' `
  (Convert-WorkerLogLineForGui '10:00:00 [던전] 은동전(소탕) = 사용(선택됨) 확인' $true) $null
Check-Equal 'GUI: 최종 공물 소모량 확인은 유지' `
  (Convert-WorkerLogLineForGui '10:00:00 [던전] 공물 소모량 20개 확인' $true) `
  '10:00:00 [던전] 공물 소모량 20개 확인'
Check-Equal 'GUI: 입장하기 클릭만 숨김' `
  (Convert-WorkerLogLineForGui '10:00:00 [던전] 입장하기 클릭' $true) $null
Check-Equal 'GUI: 입장 완료는 유지' `
  (Convert-WorkerLogLineForGui '10:00:00 [던전] 던전 입장 완료 감지' $true) `
  '10:00:00 [던전] 던전 입장 완료 감지'
Check-Equal 'GUI: 클리어 대기 세부 로그 숨김' `
  (Convert-WorkerLogLineForGui '10:00:00 [던전] 던전 클리어 화면 감지 대기 시작' $true) $null
Check-Equal 'GUI: 클리어 동작을 완료 요약으로 변환' `
  (Convert-WorkerLogLineForGui '10:00:00 [던전] 던전 클리어 - 화면 터치' $true) `
  '10:00:00 [던전] 클리어 완료'
Check-Equal 'GUI: 결과 화면 상세를 확인 요약으로 변환' `
  (Convert-WorkerLogLineForGui '10:00:00 [던전] 결과 화면 확인 (나가기 / 다시 하기)' $true) `
  '10:00:00 [던전] 결과 화면 확인'
Check-Equal 'GUI: 커스텀 완료 마커 내부 로그 숨김' `
  (Convert-WorkerLogLineForGui '10:00:00 [커스텀] 완료 마커 기록 (결과 화면 도달)' $true) $null
Check-Equal 'GUI: 비커스텀 워커 회차 완료 내용 유지' `
  (Convert-WorkerLogLineForGui '10:00:00 [던전] 다시 하기 → 옵션 화면 복귀 - 회차 완료' $false) `
  '10:00:00 [던전] 다시 하기 → 옵션 화면 복귀 - 회차 완료'
Check-Equal 'GUI: 커스텀 복구 세부 로그 숨김' `
  (Convert-WorkerLogLineForGui '10:00:00 [커스텀] 1바퀴째 1/5번 완료 항목 마무리 복구 - 어려움 1-2' $true) $null

# ── v2.1.6 태그 동적화 (2026-09-07): 심층 회차가 공용 흐름에서 [심층] 태그로 찍히게 되어
# GUI 생략/요약 필터도 두 태그를 받는다 - 요약 반환은 매치된 태그를 그대로 따라야 한다 ──
Check-Equal 'GUI: 심층 - 클리어 동작을 완료 요약으로 변환(태그 보존)' `
  (Convert-WorkerLogLineForGui '10:00:00 [심층] 던전 클리어 - 화면 터치' $true) `
  '10:00:00 [심층] 클리어 완료'
Check-Equal 'GUI: 심층 - 결과 화면 상세를 확인 요약으로 변환(태그 보존)' `
  (Convert-WorkerLogLineForGui '10:00:00 [심층] 결과 화면 확인 (나가기 / 다시 하기)' $true) `
  '10:00:00 [심층] 결과 화면 확인'
Check-Equal 'GUI: 심층 - 마족공물 카드 설정 성공 로그 숨김' `
  (Convert-WorkerLogLineForGui '10:00:00 [심층] 마족공물(소탕) = 미사용(도전) 확인' $true) $null
Check-Equal 'GUI: 심층 - 입장하기 클릭 숨김' `
  (Convert-WorkerLogLineForGui '10:00:00 [심층] 입장하기 클릭' $true) $null
Check-Equal 'GUI: 심층 - 비커스텀 회차 완료 내용 유지' `
  (Convert-WorkerLogLineForGui '10:00:00 [심층] 다시 하기 → 옵션 화면 복귀 - 회차 완료' $false) `
  '10:00:00 [심층] 다시 하기 → 옵션 화면 복귀 - 회차 완료'

# ── 진단 꼬리 제거 (2026-08-11 사용자 요청) - 파일 원본은 그대로, 화면 표시에서만 지움 ──
# 아래는 전부 당일 실사용/실측 로그의 원문입니다 (재현 가능한 자산)
Check-Equal 'GUI: Y= 꼬리 제거' `
  (Convert-WorkerLogLineForGui "15:52:51 [생활] '굵은 나무' 이 현재 화면에 있어 스크롤 없이 선택합니다 (Y=575, 근거 text)" $false) `
  "15:52:51 [생활] '굵은 나무' 이 현재 화면에 있어 스크롤 없이 선택합니다"
Check-Equal 'GUI: 링크 탐색 꼬리 제거 - 중간 괄호(제목)는 보존' `
  (Convert-WorkerLogLineForGui "15:52:53 [생활] 대상 '굵은 나무' 상세 확인 (제목 '굵은나무') - '가까운 위치 찾기' 클릭 (링크 탐색 530,390)" $false) `
  "15:52:53 [생활] 대상 '굵은 나무' 상세 확인 (제목 '굵은나무') - '가까운 위치 찾기' 클릭"
Check-Equal 'GUI: 판독 꼬리 제거' `
  (Convert-WorkerLogLineForGui '15:52:40 [생활] 목록이 이미 최상단입니다 - 정렬 생략 (판독: 나무베기|벌목도끼로나무를베어)' $false) `
  '15:52:40 [생활] 목록이 이미 최상단입니다 - 정렬 생략'
Check-Equal 'GUI: 표본 꼬리 제거 (경고 문구에도 적용)' `
  (Convert-WorkerLogLineForGui "15:41:54 [경고] 난이도 '어려움' 선택 강조를 확인하지 못했습니다 (표본: 기준(721,121) 0/27 [-18:56/7])" $false) `
  "15:41:54 [경고] 난이도 '어려움' 선택 강조를 확인하지 못했습니다"
Check-Equal 'GUI: 화면좌표 꼬리 제거' `
  (Convert-WorkerLogLineForGui '15:00:00 [어비스] 어비스 메뉴 클릭 (글자 탐색 화면좌표 971,531)' $false) `
  '15:00:00 [어비스] 어비스 메뉴 클릭'
# ESC 메뉴 '어비스' 아이콘 폴백 (2026-10-07 설계 v2 6.1 - 워커 문구 그대로, 수치는 설계 부록 V-2 의 P1 표본·실기 전이라 실로그 원문이 아님).
# 클릭 줄의 탐색 출처가 '아이콘 탐색' 이 되고, 찾음·미발견 줄은 ' (판독: ' 꼬리를 붙입니다 - 미발견 줄은 첫 ' (' 가 ' (3)' 이라
# 키워드가 아니므로 다음 ' (판독: ' 부터 지워져 '재시도 (3)' 이 남아야 합니다 (GUI 키워드 '아이콘 탐색 ' 을 지우면 첫 예시가 실패 - 변이 V16)
Check-Equal 'GUI: 아이콘 탐색 화면좌표 꼬리 제거' `
  (Convert-WorkerLogLineForGui '15:00:00 [어비스] 어비스 메뉴 클릭 (아이콘 탐색 화면좌표 1621,392)' $false) `
  '15:00:00 [어비스] 어비스 메뉴 클릭'
Check-Equal 'GUI: 아이콘 찾음 줄의 판독 꼬리 제거 (필드 확정 때 추적기·메뉴 판정 신호 포함)' `
  (Convert-WorkerLogLineForGui "15:00:00 [어비스] 메뉴의 '어비스' 글자가 읽히지 않아 아이콘으로 찾았습니다 (판독: 일치도 0.913, 2등 0.500, 크기 30, 아이콘 중심 975,363, 창 1272x717·DPI 96, 0.60초 - 첫 사용 준비 포함, 필드 확정 때 추적기 '[주간목표]모험가길드의정기의뢰(2)', 메뉴 판정 신호 exit-label)" $false) `
  "15:00:00 [어비스] 메뉴의 '어비스' 글자가 읽히지 않아 아이콘으로 찾았습니다"
Check-Equal 'GUI: 미발견 줄의 아이콘 판독 꼬리 제거 - 재시도 횟수 괄호는 보존' `
  (Convert-WorkerLogLineForGui "15:00:00 [어비스] 메뉴에서 '어비스' 글자를 찾지 못했습니다 - 재시도 (3) (판독: 아이콘 일치도 0.612, 2등 0.590, 크기 28 - 기준 미달, 창 1272x717·DPI 96)" $false) `
  "15:00:00 [어비스] 메뉴에서 '어비스' 글자를 찾지 못했습니다 - 재시도 (3)"
Check-Equal "GUI: 미발견 줄의 '아이콘 탐색 안 함' 꼬리 제거 (1차 신호 회전 - 재시도 횟수 괄호는 보존)" `
  (Convert-WorkerLogLineForGui "15:00:00 [어비스] 메뉴에서 '어비스' 글자를 찾지 못했습니다 - 재시도 (3) (판독: 아이콘 탐색 안 함 - 메뉴 판정에서 '어비스' 글자 조각이 읽힌 회전)" $false) `
  "15:00:00 [어비스] 메뉴에서 '어비스' 글자를 찾지 못했습니다 - 재시도 (3)"
# 공지 게시판 '(HUD 가려짐)' (복귀 연장 U-R-8): 어느 블록에서 닫았는지 가리는 표지라 파일에만 남깁니다. 줄 끝이 아니면 지우지 않습니다
Check-Equal "GUI: 공지 '(HUD 가려짐)' 꼬리 제거" `
  (Convert-WorkerLogLineForGui '15:00:00 [어비스] 공지 게시판 팝업 감지 - X로 닫기 (HUD 가려짐)' $false) `
  '15:00:00 [어비스] 공지 게시판 팝업 감지 - X로 닫기'
Check-Equal "GUI: '(HUD 가려짐)' 이 줄 끝이 아니면 그대로" `
  (Convert-WorkerLogLineForGui '15:00:00 [어비스] 공지 (HUD 가려짐) 뒤에 글자' $false) `
  '15:00:00 [어비스] 공지 (HUD 가려짐) 뒤에 글자'
Check-Equal 'GUI: 순서 추정(Y=) 꼬리 제거' `
  (Convert-WorkerLogLineForGui "12:00:13 [생활] '거미줄 뭉치' 행을 목록 순서로 추정했습니다 (Y=680 - 이름 판독 실패 보완)" $false) `
  "12:00:13 [생활] '거미줄 뭉치' 행을 목록 순서로 추정했습니다"

# ── 클릭 지점 '기준좌표 (x,y)' 꼬리 제거 (2026-10-02 사용자 요청) - 파일 원본은 그대로, 화면에서만 지움 ──
# 실사용/실기 로그 원문 (첫 줄 = 사용자 제보 원문)
Check-Equal 'GUI: 글자 탐색 기준좌표 꼬리 제거 (어비스 나가기 - 사용자 제보 원문)' `
  (Convert-WorkerLogLineForGui '09:24:25 [어비스] 나가기 클릭 - 글자 탐색 기준좌표 (491,662)' $false) `
  '09:24:25 [어비스] 나가기 클릭'
Check-Equal 'GUI: 글자 탐색 기준좌표 꼬리 제거 (파티원 나가기)' `
  (Convert-WorkerLogLineForGui '21:05:20 [파티원] 나가기 클릭 - 글자 탐색 기준좌표 (515,654)' $false) `
  '21:05:20 [파티원] 나가기 클릭'
Check-Equal "GUI: 괄호 안 기준좌표만 제거하고 횟수는 보존 ('입장 대기 중' 다시 펼침)" `
  (Convert-WorkerLogLineForGui "20:47:30 [파티원] 접힌 준비 패널 다시 펼침 - '입장 대기 중' 클릭 (1/2, 기준좌표 (743,654))" $false) `
  "20:47:30 [파티원] 접힌 준비 패널 다시 펼침 - '입장 대기 중' 클릭 (1/2)"
# 과잉 제거 방지: 좌표 숫자가 없는 '예비 좌표' 안내(실로그 원문)는 그대로, 줄 끝이 아닌 기준좌표(근접 변형 -
# 끝 앵커·괄호 닫힘 조건을 지키는지)도 그대로
Check-Equal 'GUI: 예비 좌표 안내는 보존' `
  (Convert-WorkerLogLineForGui '15:08:27 [커스텀] 구역 1-1 카드 클릭 - 예비 좌표 (시도 1/3)' $false) `
  '15:08:27 [커스텀] 구역 1-1 카드 클릭 - 예비 좌표 (시도 1/3)'
Check-Equal 'GUI: 줄 끝이 아닌 기준좌표 꼬리는 보존 (근접 변형)' `
  (Convert-WorkerLogLineForGui '12:00:00 [어비스] 나가기 클릭 - 글자 탐색 기준좌표 (1,2) 후속문구' $false) `
  '12:00:00 [어비스] 나가기 클릭 - 글자 탐색 기준좌표 (1,2) 후속문구'
Check-Equal 'GUI: 괄호가 줄 끝에서 닫히지 않는 기준좌표는 보존 (근접 변형)' `
  (Convert-WorkerLogLineForGui '12:00:00 [파티원] 다시 펼침 (1/2, 기준좌표 (1,2)) 후속문구' $false) `
  '12:00:00 [파티원] 다시 펼침 (1/2, 기준좌표 (1,2)) 후속문구'

# 워커 소스 전수 가드: '기준좌표' 를 담은 워커 문자열을 AST 로 모두 찾아 정확히 아래 9곳의 Write-RunLog 첫 인자인지,
# 소속 함수와 템플릿이 그대로인지 고정하고, 표본 값으로 펼친 원문(필터 전)과 화면 표시(필터 뒤)를 둘 다 정확
# 일치로 단언합니다 - 실측이 없는 모양(퇴장 절차의 패널 다시 펼침)도 소스에서 잡고, 새 정적 '기준좌표' 문자열이
# 생기거나 문구·따옴표·변수 이름이 바뀌면 여기서 실패합니다 (그때는 화면 표시를 다시 확인한 뒤 기대값을 갱신할 것).
# 철자를 바꾸거나('기준 좌표') 문자열을 나눠 조립한 새 좌표 꼬리는 못 잡으니, 그런 문구를 새로 찍으면 이 목록과
# GUI 필터를 함께 손볼 것.
$workerParseErrors = $null
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$workerParseErrors)
Check-Equal '워커: 파서 오류 0건 (기준좌표 가드 전제)' (@($workerParseErrors).Count) 0
$coordExpected = @(
  @{ Function = 'Invoke-AbyssExitClick'
     Template = '$LogPrefix $Context - 글자 탐색 기준좌표 ($($read.Point.X),$($read.Point.Y))' }
  @{ Function = 'Invoke-AbyssMemberLeave'
     Template = '[파티원] 나가기 클릭 - 글자 탐색 기준좌표 ($($leaveWord.X),$($leaveWord.Y))' }
  @{ Function = 'Invoke-AbyssMemberLeave'
     Template = '[파티원] 접힌 준비 패널 다시 펼침(퇴장 절차 - 준비 상태 확인, ${probeSends}/2) - 기준좌표 ($($probeAnchor.X),$($probeAnchor.Y))' }
  @{ Function = 'Invoke-AbyssPartyMemberCycle'
     Template = '[파티원] 접힌 준비 패널 다시 펼침 - ''입장 대기 중'' 클릭 (${reexpandSends}/2, 기준좌표 ($($reexpandAnchor.X),$($reexpandAnchor.Y)))' }
  # 2026-10-23 구현 명세 ⑤b3 3.4: '다른 던전 가기' 대기의 클릭 줄 (본류 배선은 5b-5 - 그 뒤 화면에 보임 · 꼬리는 GUI 가 지움)
  @{ Function = 'Wait-AbyssOtherSelection'
     Template = '[어비스] ''다른 던전 가기'' 클릭 - 글자 탐색 기준좌표 ($($pairRead.Other.X),$($pairRead.Other.Y))' }
  # 2026-10-24 구현 명세 ⑤b4 3.4: '다시 하기' 클릭 루프의 클릭 줄 (본류 배선은 5b-5 - 그 뒤 화면에 보임 · 꼬리는 GUI 가 지움)
  @{ Function = 'Invoke-AbyssRetryClick'
     Template = '[어비스] ''다시 하기'' 클릭 - 글자 탐색 기준좌표 ($($pairRead.Retry.X),$($pairRead.Retry.Y))' }
  # 2026-12-21 구현 명세 ⑥d 9절 M10 · M13: 파티장의 권장 인원 팝업 '도전하기'(재입장 대기 ⑪) · 준비 패널 '준비 취소'(클릭 루프) 클릭 줄 - 꼬리는 파일에만 남고 창에서는 지움
  @{ Function = 'Wait-AbyssReentry'
     Template = '[어비스] 권장 인원 팝업 ''도전하기'' 클릭 - 글자 탐색 기준좌표 ($($challengeRead.Point.X),$($challengeRead.Point.Y))' }
  @{ Function = 'Invoke-AbyssReadyCancelClick'
     Template = '[어비스] ''준비 취소'' 클릭 - 글자 탐색 기준좌표 ($($cancelRead.Point.X),$($cancelRead.Point.Y))' }
  # 2026-12-23 시즌3: 던전 목록에서 이름으로 찾은 카드를 누르는 줄 - 꼬리는 파일에만 남고 창에서는 지움
  @{ Function = 'Open-AbyssDungeonDetail'
     Template = '[어비스] $selectedDungeon 카드 클릭 - 글자 탐색 기준좌표 ($abyssListCardX,$([int]$targetCard.Y))' }
)
$coordNodes = @($workerAst.FindAll({ param($node)
      ($node -is [System.Management.Automation.Language.StringConstantExpressionAst] -or
       $node -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) -and
      $node.Value.Contains('기준좌표') }, $true))
$coordActual = @(foreach ($coordNode in $coordNodes) {
    $owner = $coordNode.Parent
    $isFirstArg = ($owner -is [System.Management.Automation.Language.CommandAst] -and
                   $owner.GetCommandName() -eq 'Write-RunLog' -and $owner.CommandElements.Count -ge 2 -and
                   [object]::ReferenceEquals($owner.CommandElements[1], $coordNode))
    $ownerFunction = $coordNode.Parent
    while ($ownerFunction -and -not ($ownerFunction -is [System.Management.Automation.Language.FunctionDefinitionAst])) {
      $ownerFunction = $ownerFunction.Parent
    }
    $ownerName = $(if ($ownerFunction) { $ownerFunction.Name } else { '(최상위)' })
    '{0}|{1}|{2}' -f $isFirstArg, $ownerName, $coordNode.Extent.Text
  })
# 소스 토큰 원문(Extent.Text)으로 비교합니다 - .Value 는 바깥 따옴표("…"/'…')나 `$ 이스케이프가 달라도 같게 나와
# 확장 여부가 바뀐 변이를 놓칩니다 (구현 리뷰 P2). 모두 큰따옴표 확장 문자열입니다.
$coordWant = @(foreach ($coordItem in $coordExpected) { 'True|{0}|"{1}"' -f $coordItem.Function, $coordItem.Template })
Check-Equal "워커: '기준좌표' 문자열 = Write-RunLog 첫 인자 9곳 (소속 함수·템플릿 그대로)" `
  ((@($coordActual) | Sort-Object) -join "`n") ((@($coordWant) | Sort-Object) -join "`n")
$read = @{ Point = @{ X = 491; Y = 662 } }
$leaveWord = @{ X = 515; Y = 654 }
$probeSends = 1
$probeAnchor = @{ X = 743; Y = 654 }
$reexpandSends = 2
$reexpandAnchor = @{ X = 0; Y = 0 }   # 좌표는 0 이상 정수 - (0,0) 도 지워져야 함
$pairRead = @{ Other = @{ X = 778; Y = 654 }; Retry = @{ X = 636; Y = 654 } }   # '다른 던전 가기' 점 - 09-18 보관 프레임의 3버튼 점 (구현 명세 ⑤b3 3.4 펼침 표본) · '다시 하기' 점 - 관측 0 3버튼 점 (구현 명세 ⑤b4 3.4)
$challengeRead = @{ Point = @{ X = 742; Y = 620 } }   # '도전하기' 점 - 09-26 준비패널4인 · 09-21 파티장2인 보관 프레임의 팝업 점 (구현 명세 ⑥d 12절)
$cancelRead = @{ Point = @{ X = 990; Y = 656 } }      # '준비 취소' 점 - 같은 두 세트의 준비 패널 점
$selectedDungeon = '진홍의 요람'; $abyssListCardX = 956; $targetCard = @{ Name = '진홍의 요람'; Y = 387.4 }   # 던전 카드 - 2026-12-23 고르는 화면의 셋째 자리
$coordRenderCases = @(
  @{ Index = 0; LogPrefix = '[어비스]'; Context = '나가기 클릭'
     Raw = '[어비스] 나가기 클릭 - 글자 탐색 기준좌표 (491,662)'
     Shown = '[어비스] 나가기 클릭' }
  @{ Index = 0; LogPrefix = '[어비스]'; Context = '나가기 클릭 (복구 재시도)'
     Raw = '[어비스] 나가기 클릭 (복구 재시도) - 글자 탐색 기준좌표 (491,662)'
     Shown = '[어비스] 나가기 클릭 (복구 재시도)' }
  @{ Index = 1; LogPrefix = ''; Context = ''
     Raw = '[파티원] 나가기 클릭 - 글자 탐색 기준좌표 (515,654)'
     Shown = '[파티원] 나가기 클릭' }
  @{ Index = 2; LogPrefix = ''; Context = ''
     Raw = '[파티원] 접힌 준비 패널 다시 펼침(퇴장 절차 - 준비 상태 확인, 1/2) - 기준좌표 (743,654)'
     Shown = '[파티원] 접힌 준비 패널 다시 펼침(퇴장 절차 - 준비 상태 확인, 1/2)' }
  @{ Index = 3; LogPrefix = ''; Context = ''
     Raw = '[파티원] 접힌 준비 패널 다시 펼침 - ''입장 대기 중'' 클릭 (2/2, 기준좌표 (0,0))'
     Shown = '[파티원] 접힌 준비 패널 다시 펼침 - ''입장 대기 중'' 클릭 (2/2)' }
  @{ Index = 4; LogPrefix = ''; Context = ''
     Raw = '[어비스] ''다른 던전 가기'' 클릭 - 글자 탐색 기준좌표 (778,654)'
     Shown = '[어비스] ''다른 던전 가기'' 클릭' }
  @{ Index = 5; LogPrefix = ''; Context = ''
     Raw = '[어비스] ''다시 하기'' 클릭 - 글자 탐색 기준좌표 (636,654)'
     Shown = '[어비스] ''다시 하기'' 클릭' }
  @{ Index = 6; LogPrefix = ''; Context = ''
     Raw = '[어비스] 권장 인원 팝업 ''도전하기'' 클릭 - 글자 탐색 기준좌표 (742,620)'
     Shown = '[어비스] 권장 인원 팝업 ''도전하기'' 클릭' }
  @{ Index = 7; LogPrefix = ''; Context = ''
     Raw = '[어비스] ''준비 취소'' 클릭 - 글자 탐색 기준좌표 (990,656)'
     Shown = '[어비스] ''준비 취소'' 클릭' }
  @{ Index = 8; LogPrefix = ''; Context = ''
     Raw = '[어비스] 진홍의 요람 카드 클릭 - 글자 탐색 기준좌표 (956,387)'
     Shown = '[어비스] 진홍의 요람 카드 클릭' }
)
foreach ($coordCase in $coordRenderCases) {
  $LogPrefix = $coordCase.LogPrefix
  $Context = $coordCase.Context
  $coordRendered = $ExecutionContext.InvokeCommand.ExpandString($coordExpected[$coordCase.Index].Template)
  Check-Equal ('워커 템플릿 펼침: {0}' -f $coordCase.Raw) $coordRendered $coordCase.Raw
  Check-Equal ('GUI: 기준좌표 꼬리 제거 (소스 템플릿): {0}' -f $coordCase.Shown) `
    (Convert-WorkerLogLineForGui ('12:00:00 ' + $coordRendered) $false) ('12:00:00 ' + $coordCase.Shown)
}

# 어비스 복귀 'ESC 클릭' 줄의 꼬리 (2026-11-04 구현 명세 ESC탐색 1절 로그 · 3.3): 접두 '[어비스] ESC 클릭' 은 그대로이고 꼬리는 ' (글자 탐색 …)' 로 시작해 GUI 의 진단 꼬리 규칙이 화면에서 지웁니다
# ('기준좌표' 낱말을 쓰지 않아 위 전수 9곳과 무관). 꼬리 글자가 $escClickTail 대입 둘과 FoundBy 문자열 둘에 나뉘어 있어 표본 줄을 손으로 적으면 소스가 바뀌어도 안 움직입니다 - 워커 AST 에서
# Write-RunLog 인자 · 대입 둘의 우변 · FoundBy 문자열 둘을 캡처해, 표본 값으로 펼친 원문(필터 전)과 화면 표시(필터 뒤)를 정확 일치로 단언합니다. 꼬리를 다른 말로 시작하게 바꾸면 화면에 좌표가 남습니다
$escFinderAst = $workerAst.Find({ param($node) ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and ($node.Name -eq 'Find-AbyssEscButtonPoint') }, $true)
$escLoopAst = $workerAst.Find({ param($node) ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and ($node.Name -eq 'Return-ToAbyssSelection') }, $true)
$escFoundByNames = @(@($escFinderAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.HashtableAst] }, $true)) |
    ForEach-Object { $_.KeyValuePairs } | Where-Object { $_.Item1.Extent.Text -eq 'FoundBy' } |
    ForEach-Object { $_.Item2.Find({ param($node) $node -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true).Value } | Where-Object { $_ })
Check-Equal "워커: 탐색 헬퍼의 FoundBy 문자열 = '글자 탐색' · '글자 탐색 이진화' 둘 (빈 값은 캡처 실패 반환)" ($escFoundByNames -join ' | ') '글자 탐색 | 글자 탐색 이진화'
$escTailTemplates = @(@($escLoopAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$escClickTail') }, $true)) |
    ForEach-Object { $_.Right.Find({ param($node) $node -is [System.Management.Automation.Language.ExpandableStringExpressionAst] }, $true).Value })
Check-Equal '워커: $escClickTail 대입 = 복귀 루프 2곳 (글자 찾음 · 고정점)' $escTailTemplates.Count 2
$escLogNodes = @($escLoopAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) -and $node.Value.Contains('$escClickTail') }, $true))
$escLogIsFirstArg = ($escLogNodes.Count -eq 1 -and $escLogNodes[0].Parent -is [System.Management.Automation.Language.CommandAst] -and $escLogNodes[0].Parent.GetCommandName() -eq 'Write-RunLog' -and
                     [object]::ReferenceEquals($escLogNodes[0].Parent.CommandElements[1], $escLogNodes[0]))
Check-Equal '워커: 꼬리를 찍는 줄 = Write-RunLog 첫 인자 1곳' $escLogIsFirstArg $true
$escRenderCases = @(
  @{ Template = 0; FoundBy = $escFoundByNames[0]; Point = @{ X = 1653; Y = 111 }; Raw = '[어비스] ESC 클릭 (글자 탐색 화면좌표 1653,111)' }
  @{ Template = 0; FoundBy = $escFoundByNames[1]; Point = @{ X = 1653; Y = 112 }; Raw = '[어비스] ESC 클릭 (글자 탐색 이진화 화면좌표 1653,112)' }
  @{ Template = 1; FoundBy = ''; Point = @{ X = 1083; Y = 89 }; Raw = '[어비스] ESC 클릭 (글자 탐색 실패 고정점 1083,89)' }
  @{ Template = 1; FoundBy = ''; Point = @{ X = 1102; Y = 78 }; Raw = '[어비스] ESC 클릭 (글자 탐색 실패 고정점 1102,78)' }
)
foreach ($escCase in $escRenderCases) {
  $escRead = @{ FoundBy = $escCase.FoundBy }; $escPoint = $escCase.Point; $escFallback = $escCase.Point
  $escClickTail = $ExecutionContext.InvokeCommand.ExpandString($escTailTemplates[$escCase.Template])
  $escRendered = $ExecutionContext.InvokeCommand.ExpandString($escLogNodes[0].Value)
  Check-Equal ('워커 템플릿 펼침: {0}' -f $escCase.Raw) $escRendered $escCase.Raw
  Check-Equal ('GUI: ESC 클릭 꼬리 제거 (소스 템플릿): {0}' -f $escCase.Raw) `
    (Convert-WorkerLogLineForGui ('12:00:00 ' + $escRendered) $false) '12:00:00 [어비스] ESC 클릭'
}

# 컷신 '장면 넘기기 클릭' 줄의 좌표 꼬리 (2026-11-27 사용자 요청 - 누른 자리를 파일에만 남기고 화면에는 안 보이게): 11-27 15:25 컷신 넘기기 클릭 5초 뒤
# 게임이 꺼졌을 때(게임 쪽 충돌 기록) '창의 X 를 누른 것 아니냐' 를 로그만으로는 가릴 수 없었습니다. 꼬리는 어비스 메뉴 · ESC 클릭과 같은
# ' (글자 탐색 화면좌표 x,y)' 라 GUI 의 진단 꼬리 규칙이 화면에서 지웁니다. 워커 AST 에서 그 문구를 담은 문자열을 모두 찾아 = Write-RunLog 첫 인자 2곳
# (클리어 대기 · 결과 화면 대기)이고 둘 다 좌표 꼬리로 끝나는지 고정한 뒤, 표본 좌표로 펼친 원문(필터 전)과 화면 표시(필터 뒤)를 정확 일치로 단언합니다.
# 건너뜀 줄('… 장면 넘기기 클릭을 건너뜀 (까닭) - …')은 누르지 않은 것이라 좌표가 없어 뺍니다
$cutsceneClickNodes = @($workerAst.FindAll({ param($node)
      ($node -is [System.Management.Automation.Language.StringConstantExpressionAst] -or
       $node -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) -and
      $node.Value.Contains('컷신 - 장면 넘기기 클릭') -and -not $node.Value.Contains('장면 넘기기 클릭을 건너뜀 (') }, $true))
$cutsceneClickActual = @(foreach ($cutsceneNode in $cutsceneClickNodes) {
    $cutsceneOwner = $cutsceneNode.Parent
    $cutsceneIsFirstArg = ($cutsceneOwner -is [System.Management.Automation.Language.CommandAst] -and
                           $cutsceneOwner.GetCommandName() -eq 'Write-RunLog' -and $cutsceneOwner.CommandElements.Count -ge 2 -and
                           [object]::ReferenceEquals($cutsceneOwner.CommandElements[1], $cutsceneNode))
    $cutsceneFunction = $cutsceneNode.Parent
    while ($cutsceneFunction -and -not ($cutsceneFunction -is [System.Management.Automation.Language.FunctionDefinitionAst])) { $cutsceneFunction = $cutsceneFunction.Parent }
    '{0}|{1}|{2}' -f $cutsceneIsFirstArg, $(if ($cutsceneFunction) { $cutsceneFunction.Name } else { '(최상위)' }), $cutsceneNode.Extent.Text
  })
$cutsceneClickWant = @(
  'True|Wait-ForDungeonClearScreen|"$($script:contentTag) 컷신 - 장면 넘기기 클릭 (글자 탐색 화면좌표 $([int]$skipScenePoint.X),$([int]$skipScenePoint.Y))"'
  'True|Wait-ForResultScreen|"$($script:contentTag) 컷신 - 장면 넘기기 클릭 (글자 탐색 화면좌표 $([int]$skipScene.X),$([int]$skipScene.Y))"'
)
Check-Equal "워커: '컷신 - 장면 넘기기 클릭' 문자열 = Write-RunLog 첫 인자 2곳 · 둘 다 ' (글자 탐색 화면좌표 x,y)' 꼬리 (소속 함수 · 템플릿 그대로)" `
  ((@($cutsceneClickActual) | Sort-Object) -join "`n") ((@($cutsceneClickWant) | Sort-Object) -join "`n")
# 꼬리의 좌표가 '누른 자리' 라는 계약 (2026-11-27 검토 반영): 로그 줄 바로 앞의 Click-ScreenPoint 가 받은 -X · -Y 인자 원문이 로그 템플릿이 찍는 식과 같아야
# 합니다. 클릭 줄만 다른 점으로 바꾸고 로그를 그대로 두면 누르지 않은 자리가 '누른 자리' 로 남습니다(ESC 클릭 꼬리는 test_audit_fixes 가 같은 방식으로 고정).
# 기대값은 로그 템플릿에서 뽑습니다 - 템플릿에서 좌표 식을 못 찾거나 앞에 클릭이 없으면 그 사실이 값 자리에 찍혀 FAIL
$cutsceneClickArgRows = @(foreach ($cutsceneNode in $cutsceneClickNodes) {
    $cutsceneFunction = $cutsceneNode.Parent
    while ($cutsceneFunction -and -not ($cutsceneFunction -is [System.Management.Automation.Language.FunctionDefinitionAst])) { $cutsceneFunction = $cutsceneFunction.Parent }
    $cutscenePriorClicks = @()
    if ($cutsceneFunction) {
      $cutscenePriorClicks = @($cutsceneFunction.FindAll({ param($node)
            ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Click-ScreenPoint') }, $true) |
          Where-Object { $_.Extent.StartOffset -lt $cutsceneNode.Extent.StartOffset } | Sort-Object { $_.Extent.StartOffset })
    }
    $cutsceneClickArgs = @{ X = '(앞에 클릭 없음)'; Y = '(앞에 클릭 없음)' }
    if ($cutscenePriorClicks.Count -gt 0) {
      $cutsceneClickArgs = @{ X = '(-X 없음)'; Y = '(-Y 없음)' }
      $cutsceneElements = $cutscenePriorClicks[$cutscenePriorClicks.Count - 1].CommandElements
      for ($cutsceneIndex = 1; $cutsceneIndex -lt ($cutsceneElements.Count - 1); $cutsceneIndex++) {
        $cutsceneElement = $cutsceneElements[$cutsceneIndex]
        if (($cutsceneElement -is [System.Management.Automation.Language.CommandParameterAst]) -and ($cutsceneElement.ParameterName -in @('X', 'Y'))) {
          $cutsceneClickArgs[$cutsceneElement.ParameterName] = $cutsceneElements[$cutsceneIndex + 1].Extent.Text
        }
      }
    }
    $cutsceneTemplateMatch = [regex]::Match($cutsceneNode.Extent.Text, '화면좌표 \$\(\[int\](\$\w+\.X)\),\$\(\[int\](\$\w+\.Y)\)\)')
    [pscustomobject]@{
      Function = $(if ($cutsceneFunction) { $cutsceneFunction.Name } else { '(최상위)' })
      Clicked  = ('-X {0} -Y {1}' -f $cutsceneClickArgs.X, $cutsceneClickArgs.Y)
      Logged   = $(if ($cutsceneTemplateMatch.Success) { '-X {0} -Y {1}' -f $cutsceneTemplateMatch.Groups[1].Value, $cutsceneTemplateMatch.Groups[2].Value } else { '(로그 템플릿에서 좌표 식을 못 찾음)' })
    }
  })
Check-Equal '워커: 컷신 클릭 좌표 대조 대상 = 로그 줄 2곳' $cutsceneClickArgRows.Count 2
foreach ($cutsceneClickArgRow in $cutsceneClickArgRows) {
  Check-Equal ('워커: {0} 의 컷신 로그 좌표 식 = 바로 앞 Click-ScreenPoint 가 받은 -X · -Y (누른 자리)' -f $cutsceneClickArgRow.Function) $cutsceneClickArgRow.Clicked $cutsceneClickArgRow.Logged
}
$cutsceneSavedTag = $script:contentTag
$skipScenePoint = @{ X = 2731; Y = 98 }   # 1914x1079@(966,0) 창의 위쪽 띠 안 표본 점 (제목줄 아래)
$skipScene = @{ X = 2740; Y = 101 }
$cutsceneRenderCases = @(
  @{ Tag = '[던전]'; Node = 0; Raw = '[던전] 컷신 - 장면 넘기기 클릭 (글자 탐색 화면좌표 2731,98)' }
  @{ Tag = '[어비스]'; Node = 0; Raw = '[어비스] 컷신 - 장면 넘기기 클릭 (글자 탐색 화면좌표 2731,98)' }
  @{ Tag = '[심층]'; Node = 1; Raw = '[심층] 컷신 - 장면 넘기기 클릭 (글자 탐색 화면좌표 2740,101)' }
  @{ Tag = '[사냥터]'; Node = 1; Raw = '[사냥터] 컷신 - 장면 넘기기 클릭 (글자 탐색 화면좌표 2740,101)' }
)
foreach ($cutsceneCase in $cutsceneRenderCases) {
  $script:contentTag = $cutsceneCase.Tag
  $cutsceneRendered = $(if ($cutsceneClickNodes.Count -gt $cutsceneCase.Node) { $ExecutionContext.InvokeCommand.ExpandString($cutsceneClickNodes[$cutsceneCase.Node].Value) } else { '(문자열 노드 없음)' })
  Check-Equal ('워커 템플릿 펼침: {0}' -f $cutsceneCase.Raw) $cutsceneRendered $cutsceneCase.Raw
  # 화면에는 좌표가 붙기 전과 똑같이 보여야 합니다 - 꼬리 없는 옛 줄의 화면 표시와 견주고(변환 규칙이 이 줄을 다르게 다루게 바뀌어도 함께 움직임), 그 글자도 고정
  $cutsceneShown = Convert-WorkerLogLineForGui ('15:25:49 ' + $cutsceneRendered) $false
  $cutscenePlain = Convert-WorkerLogLineForGui ('15:25:49 {0} 컷신 - 장면 넘기기 클릭' -f $cutsceneCase.Tag) $false
  Check-Equal ('GUI: 컷신 클릭 좌표 꼬리 제거 - 화면 표시는 꼬리 없는 줄과 같고 좌표 글자 없음: {0}' -f $cutsceneCase.Raw) `
    ('{0}|{1}|{2}' -f ($cutsceneShown -eq $cutscenePlain), ([string]$cutsceneShown -match '화면좌표|\d{3},\d'), $cutsceneShown) `
    ('True|False|15:25:49 {0} 컷신 - 장면 넘기기 클릭' -f $cutsceneCase.Tag)
}
$script:contentTag = $cutsceneSavedTag

# ── 조건 정지의 '[중단] 중지:' 줄이 워커 [완료] 사유를 한 번 더 찍지 않음 (2026-11-27 사용자 요청) ──
# 실사례(11-27 16:09): '16:09:37 [완료] 옵션 화면에서 구역 2-1 카드를 찾지 못해 … 다시 시작해 주세요' 바로 아래에 '16:09:38 [중단] 중지: 조건 정지: <같은 사유>' 가
# 찍혀 같은 글이 두 줄로 겹쳐 보였습니다. 사유는 [완료] 줄로 창에 이미 있으므로 [중단] 줄은 '조건 정지' 까지만 남깁니다 - 상태줄('중지됨 - 조건 정지: <사유>')은 그대로.
# 순수부 Get-StopLogReason 의 진리표 + Stop-AllRun 배선(로그 줄만 이 함수를 거치고 상태줄 두 곳은 넘겨받은 사유 그대로).
# 함수가 아직 없어도 이 파일이 중간에 죽지 않게 따로 뽑습니다(없으면 아래 행들이 '(함수 없음)' 으로 FAIL)
$stopLogFunctionText = ''
try { $stopLogFunctionText = [string](Get-SourceFunctionDefinitions -Path $guiPath -Names @('Get-StopLogReason')) } catch { $stopLogFunctionText = '' }
Check-Equal 'GUI: 정지 로그 사유 함수 Get-StopLogReason 이 있음' ($stopLogFunctionText.Length -gt 0) $true
if ($stopLogFunctionText) { Invoke-Expression $stopLogFunctionText }
function Get-StopLogReasonForTest {
  param([string]$Reason, [string]$WorkerReason, [bool]$CustomActive = $false)
  if (-not (Get-Command -Name 'Get-StopLogReason' -CommandType Function -ErrorAction SilentlyContinue)) { return '(함수 없음)' }
  return (Get-StopLogReason -Reason $Reason -WorkerReason $WorkerReason -CustomActive $CustomActive)
}
$stopRealReason = '옵션 화면에서 구역 2-1 카드를 찾지 못해 진행하지 않습니다 (미해금이거나 화면 인식 실패) - 던전 구역 선택 화면을 열어 두고 다시 시작해 주세요'
$stopLongReason = '아주 긴 사유 ' + ('가나다라마바사아자차' * 12)   # 80자를 넘는 워커 사유 - 상태줄 사유는 80자 + '…' 로 잘림
$stopLongShown = $stopLongReason.Substring(0, 80) + '…'
$stopHoldTail = ' (마무리 실행 전 오류: 커스텀 진행 기록 저장 실패)'
$stopLogCases = @(
  # 코드 4 + 워커 [완료] 사유가 창에 보임 → '조건 정지' 까지만
  @{ N = '실사례 16:09 (사유 그대로)'; Reason = ('조건 정지: ' + $stopRealReason); Worker = $stopRealReason; Custom = $false; Want = '조건 정지' }
  @{ N = '80자에서 잘린 상태줄 사유'; Reason = ('조건 정지: ' + $stopLongShown); Worker = $stopLongReason; Custom = $false; Want = '조건 정지' }
  @{ N = '워커 사유 끝의 판별 표지는 상태줄 사유에 없음'; Reason = '조건 정지: 시작 화면을 확인하지 못했습니다'; Worker = '시작 화면을 확인하지 못했습니다 (selection-overlay)'; Custom = $true; Want = '조건 정지' }
  @{ N = '정지 계획이 붙인 마무리 실행 전 오류 꼬리는 그대로'; Reason = ('조건 정지: ' + $stopRealReason + $stopHoldTail); Worker = $stopRealReason; Custom = $true; Want = ('조건 정지' + $stopHoldTail) }
  @{ N = '그 꼬리는 줄 끝에 있을 때만 꼬리 (가운데 있는 같은 글은 사유의 일부)'; Reason = '조건 정지: 앞 글 (마무리 실행 전 오류: 가짜) 뒤 글'; Worker = '앞 글 (마무리 실행 전 오류: 가짜) 뒤 글'; Custom = $false; Want = '조건 정지' }
  # 사유를 그대로 두는 경우 - 창에 사유 줄이 없거나 조건 정지가 아님
  @{ N = '폴백 범용 문구(워커 사유 없음)'; Reason = '조건 충족으로 정지 - 은동전 소진 등 (자세한 내용은 로그 참고)'; Worker = ''; Custom = $false; Want = '조건 충족으로 정지 - 은동전 소진 등 (자세한 내용은 로그 참고)' }
  @{ N = '워커 사유를 모르면 그대로(창에 사유 줄이 없음)'; Reason = ('조건 정지: ' + $stopRealReason); Worker = ''; Custom = $false; Want = ('조건 정지: ' + $stopRealReason) }
  @{ N = '그 [완료] 줄이 화면에서 숨겨지는 줄이면 그대로'; Reason = '조건 정지: [설정] 처럼 보이는 사유'; Worker = '[설정] 처럼 보이는 사유'; Custom = $false; Want = '조건 정지: [설정] 처럼 보이는 사유' }
  @{ N = '커스텀에서만 숨겨지는 줄 - 커스텀이면 그대로'; Reason = '조건 정지: [커스텀] 완료 마커 기록 (가상)'; Worker = '[커스텀] 완료 마커 기록 (가상)'; Custom = $true; Want = '조건 정지: [커스텀] 완료 마커 기록 (가상)' }
  @{ N = '커스텀에서만 숨겨지는 줄 - 커스텀이 아니면 창에 보이므로 줄임'; Reason = '조건 정지: [커스텀] 완료 마커 기록 (가상)'; Worker = '[커스텀] 완료 마커 기록 (가상)'; Custom = $false; Want = '조건 정지' }
  @{ N = "머리가 '조건 정지: ' 가 아님(공백 없음)"; Reason = '조건 정지:사유'; Worker = '사유'; Custom = $false; Want = '조건 정지:사유' }
  @{ N = '조건 정지 판의 저장 실패(오류 정지 사유)'; Reason = '조건 정지 판의 커스텀 진행 기록 저장 실패 - 완료 마커를 보존하고 정지'; Worker = $stopRealReason; Custom = $true; Want = '조건 정지 판의 커스텀 진행 기록 저장 실패 - 완료 마커를 보존하고 정지' }
  @{ N = '안전 중지'; Reason = '안전 중지'; Worker = $stopRealReason; Custom = $false; Want = '안전 중지' }
  @{ N = '지정 횟수 완료'; Reason = '지정 횟수 완료'; Worker = $stopRealReason; Custom = $false; Want = '지정 횟수 완료' }
  @{ N = '즉시 중지'; Reason = '즉시 중지'; Worker = ''; Custom = $false; Want = '즉시 중지' }
  @{ N = '오류 종료'; Reason = '오류 종료(코드 1) - 로그 확인'; Worker = $stopRealReason; Custom = $false; Want = '오류 종료(코드 1) - 로그 확인' }
)
foreach ($stopLogCase in $stopLogCases) {
  Check-Equal ('GUI 정지 로그 사유: {0}' -f $stopLogCase.N) `
    (Get-StopLogReasonForTest -Reason $stopLogCase.Reason -WorkerReason $stopLogCase.Worker -CustomActive $stopLogCase.Custom) $stopLogCase.Want
}
# 실사례 두 줄을 화면 표시 그대로 다시 만들어 겹침이 없어졌는지 봅니다 - 윗줄은 변환을 거친 워커 줄, 아랫줄은 Stop-AllRun 이 만드는 줄의 사유 부분
$stopShownWorkerLine = Convert-WorkerLogLineForGui ('16:09:37 [완료] ' + $stopRealReason) $false
$stopShownGuiLine = '[중단] 중지: ' + (Get-StopLogReasonForTest -Reason ('조건 정지: ' + $stopRealReason) -WorkerReason $stopRealReason -CustomActive $false)
Check-Equal 'GUI 정지 로그: 실사례 두 줄 - [완료] 줄은 사유 그대로 · [중단] 줄은 사유를 되풀이하지 않음' `
  ('{0} || {1} || 겹침 {2}' -f $stopShownWorkerLine, $stopShownGuiLine, $stopShownGuiLine.Contains('옵션 화면에서')) `
  ('16:09:37 [완료] {0} || [중단] 중지: 조건 정지 || 겹침 False' -f $stopRealReason)
# 배선: 로그 줄만 순수부를 거칩니다(주석 뺀 사본). 상태줄 두 곳(커스텀 · 비커스텀)은 넘겨받은 사유 그대로 - 사유가 상태줄에서도 사라지면 멈춘 까닭을 한눈에 볼 곳이 없습니다
$stopGuiCode = Remove-SourceComments -Text (Get-Content -LiteralPath $guiPath -Raw -Encoding UTF8)
$stopAllRunText = ''
try { $stopAllRunText = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $guiPath -Names @('Stop-AllRun'))) } catch { $stopAllRunText = '' }
Check-Equal 'GUI 배선: Stop-AllRun 의 로그 줄 = 태그 + 중지: + Get-StopLogReason(사유 · 워커 [완료] 사유 원문 · 정지 전 커스텀 여부) 1곳 · 옛 줄(사유 그대로) 0' `
  ('{0}/{1}' -f ([regex]::Matches($stopAllRunText, [regex]::Escape('Add-GuiLog "$(if ($IsError) { ''[오류]'' } else { ''[중단]'' }) 중지: $(Get-StopLogReason -Reason $Reason -WorkerReason ([string]$script:lastWorkerDoneReason) -CustomActive $wasCustom)"')).Count),
    ([regex]::Matches($stopAllRunText, [regex]::Escape('중지: $Reason"')).Count)) '1/0'
Check-Equal 'GUI 배선: 상태줄 두 곳은 사유 그대로("중지됨 - $Reason (") · 순수부 호출은 GUI 전체에서 Stop-AllRun 한 곳' `
  ('{0}/{1}' -f ([regex]::Matches($stopAllRunText, [regex]::Escape('$lblStatus.Text = "중지됨 - $Reason (')).Count), ([regex]::Matches($stopGuiCode, 'Get-StopLogReason -Reason').Count)) '2/1'
# 만드는 쪽과 읽는 쪽을 잇습니다 (2026-11-27 검토 반영). 위 진리표는 사유를 손으로 조립하므로, 만드는 쪽 글자(타이머의 접두 '조건 정지: ' · 정지 계획이 붙이는
# ' (마무리 실행 전 오류: …)' 꼬리)만 바뀌면 읽는 쪽(Get-StopLogReason)이 못 알아봐도 진리표는 그대로 통과합니다 - 접두가 어긋나면 같은 글 두 줄이 되살아나고,
# 꼬리가 어긋나면 '[오류] 중지: 조건 정지' 에서 다른 줄에 없는 오류 꼬리가 빠집니다. 접두는 GUI 소스의 대입문에서, 꼬리는 실제 정지 계획이 돌려준 사유에서 가져옵니다
$stopProducerPrefixMatches = [regex]::Matches($stopGuiCode, '\$code4Reason = "([^"$]*)\$code4Reason"')
$stopProducerPrefix = $(if ($stopProducerPrefixMatches.Count -gt 0) { $stopProducerPrefixMatches[0].Groups[1].Value } else { '(대입문 없음)' })
$stopReaderPrefixMatch = [regex]::Match((Remove-SourceComments -Text $stopLogFunctionText), '\$conditionPrefix = ''([^'']*)''')
$stopReaderPrefix = $(if ($stopReaderPrefixMatch.Success) { $stopReaderPrefixMatch.Groups[1].Value } else { '(리터럴 없음)' })
Check-Equal 'GUI: 코드 4 사유의 접두 - 만드는 쪽(타이머 대입문 1곳) = 읽는 쪽(Get-StopLogReason 의 접두 리터럴)' `
  ('{0}|{1}|{2}' -f $stopProducerPrefixMatches.Count, $stopProducerPrefix, $stopReaderPrefix) '1|조건 정지: |조건 정지: '
$stopPlanFunctionText = ''
try { $stopPlanFunctionText = [string](Get-SourceFunctionDefinitions -Path $guiPath -Names @('Get-Code4StopPlan')) } catch { $stopPlanFunctionText = '' }
if ($stopPlanFunctionText) { Invoke-Expression $stopPlanFunctionText }
$stopPlanBody = $stopProducerPrefix + $stopRealReason
$stopPlanReason = '(Get-Code4StopPlan 없음)'
if (Get-Command -Name 'Get-Code4StopPlan' -CommandType Function -ErrorAction SilentlyContinue) {
  $stopPlanReason = [string](Get-Code4StopPlan -Code4Reason $stopPlanBody -LaunchKind 'finish-only' -Hold @{ IsError = $true; Reason = '커스텀 진행 기록 저장 실패' }).Reason
}
$stopPlanTail = $(if ($stopPlanReason.StartsWith($stopPlanBody, [System.StringComparison]::Ordinal)) { $stopPlanReason.Substring($stopPlanBody.Length) } else { '(정지 계획 사유가 코드 4 사유로 시작하지 않음)' })
Check-Equal 'GUI 정지 로그 사유: 실제 정지 계획(Get-Code4StopPlan · 마무리 실행 기동의 오류 보류)이 만든 사유 → 조건 정지 + 계획이 붙인 꼬리 그대로' `
  ('{0}|{1}' -f ($stopPlanTail.Length -gt 0), (Get-StopLogReasonForTest -Reason $stopPlanReason -WorkerReason $stopRealReason -CustomActive $true)) `
  ('True|조건 정지{0}' -f $stopPlanTail)

# ── 좌표·개발자 메모 정리 2차 (2026-10-02 사용자 확정) - 파일 원본은 그대로, 화면에서만 정리 ──
# ① 닫기(X) 후보 좌표 ② '(호출부가 오류 처리…)' ③ 커서 대피 실패의 좌표·반복 안내(+ 클릭 보류·목록 스크롤 좌표)
# ④ 게임 창 정보의 위치 ⑤ 게임 창 정렬 → 크기 조정/위치 조정. 전부 실사용·실기 로그 원문이고, 앞 11줄은 바뀌는 줄,
# 뒤 3줄은 같은 낱말('목표'·'연속 실패 중에는 …'·'호출부')이 든 다른 문구라 그대로여야 하는 줄입니다.
$tidyRealCases = @(
  @('22:19:26 [안내] 알 수 없는 화면 - 닫기(X) 후보(1229,67) 클릭 시도 (15/20)',
    '22:19:26 [안내] 알 수 없는 화면 - 닫기(X) 클릭 시도 (15/20)'),
  @('22:17:50 [안내] 복귀 중 알 수 없는 화면 20초 지속 - 닫기(X) 후보(1229,67) 클릭',
    '22:17:50 [안내] 복귀 중 알 수 없는 화면 20초 지속 - 닫기(X) 클릭'),
  @("09:06:35 [경고] 난이도 '어려움' 선택 강조를 확인하지 못했습니다 (호출부가 오류 처리, 표본: 기준(80,195) 2/27 [-18:66/44 -14:95/66 -10:112/79 -6:221/160 0:82/56 6:123/86 10:20/15 14:19/13 18:16/11])",
    "09:06:35 [경고] 난이도 '어려움' 선택 강조를 확인하지 못했습니다"),
  @("19:43:32 [경고] 옵션 화면에서 난이도 '어려움' 글자를 3회 모두 찾지 못했습니다 (호출부가 오류 처리)",
    "19:43:32 [경고] 옵션 화면에서 난이도 '어려움' 글자를 3회 모두 찾지 못했습니다"),
  @('22:13:29 [경고] 커서 대피 실패: SetCursorPos 가 먹지 않음 - 커서가 이동 전 자리(1153,954)에 그대로입니다 - 팝업 글자가 커서에 가려질 수 있습니다 (연속 실패 중에는 이 경고를 반복하지 않습니다)',
    '22:13:29 [경고] 커서 대피 실패: SetCursorPos 가 먹지 않음 - 커서가 이동 전 자리에 그대로입니다 - 팝업 글자가 커서에 가려질 수 있습니다'),
  @('11:19:29 [경고] 커서 대피 실패: GetCursorPos 실패 (커서 밑 창 확인 단계) - 팝업 글자가 커서에 가려질 수 있습니다 (연속 실패 중에는 이 경고를 반복하지 않습니다)',
    '11:19:29 [경고] 커서 대피 실패: GetCursorPos 실패 (커서 밑 창 확인 단계) - 팝업 글자가 커서에 가려질 수 있습니다'),
  @('17:43:00 [준비] 게임 창 정보: 1272x717@(645,7), 클라이언트 1256x678, 제목줄·테두리 39px, 창 DPI 96, 모니터 DPI 96 (100%)',
    '17:43:00 [준비] 게임 창 정보: 1272x717, 클라이언트 1256x678, 제목줄·테두리 39px, 창 DPI 96, 모니터 DPI 96 (100%)'),
  @('23:15:36 [준비] 게임 창 정렬(nearest): 1243x702@(1326,706) -> 1272x717@(1288,675)',
    '23:15:36 [준비] 게임 창 크기 조정: 1243x702 -> 1272x717'),
  @('23:42:54 [준비] 게임 창 정렬(nearest): 1038x717@(-7,10) -> 1024x577@(0,10)',
    '23:42:54 [준비] 게임 창 크기 조정: 1038x717 -> 1024x577'),
  @('02:45:47 [준비] 게임 창 정렬(nearest): 1272x717@(-11,2) -> 1272x717@(0,2)',
    '02:45:47 [준비] 게임 창 위치 조정: 1272x717'),
  @('01:00:34 [준비] 게임 창 정렬(nearest): 1273x718@(648,15) -> 1273x718@(647,15)',
    '01:00:34 [준비] 게임 창 위치 조정: 1273x718'),
  @('21:27:08 [기타] 고양이 상인 - 냥코인 뽑기 시작 (목표 99,999,998개 / 골드 상한 20,000)',
    '21:27:08 [기타] 고양이 상인 - 냥코인 뽑기 시작 (목표 99,999,998개 / 골드 상한 20,000)'),
  @('15:15:45 [완료] 목표 냥코인 도달 - 잔량 10,089,217개 (목표 10,000,000개, 구매 110회)',
    '15:15:45 [완료] 목표 냥코인 도달 - 잔량 10,089,217개 (목표 10,000,000개, 구매 110회)'),
  @('09:44:30 [경고] 게임 창 전면화를 두 번 시도했지만 실제 전면 루트 창으로 확인되지 않았습니다 - 입력 여부는 호출부가 결정합니다 (검증 입력은 건너뛰고, 그 외에는 기존대로 진행. 연속 실패 중에는 이 경고를 반복하지 않습니다)',
    '09:44:30 [경고] 게임 창 전면화를 두 번 시도했지만 실제 전면 루트 창으로 확인되지 않았습니다 - 입력 여부는 호출부가 결정합니다 (검증 입력은 건너뛰고, 그 외에는 기존대로 진행. 연속 실패 중에는 이 경고를 반복하지 않습니다)')
)
foreach ($tidyCase in $tidyRealCases) {
  Check-Equal ('GUI 정리(실로그): {0}' -f $tidyCase[1]) (Convert-WorkerLogLineForGui $tidyCase[0] $false) $tidyCase[1]
}
# 근접 변형 - 그대로여야 함: ③ 의 세 안쪽 패턴이 다 들어 있지만 커서 대피 줄이 아닌 줄(태그 위치 가드), 다른 줄 안에 인용된
# 커서 대피 문구, ③·② 의 끝 괄호 뒤에 글이 더 붙은 줄(끝 앵커)
$tidyKeepCases = @(
  '12:00:00 [경고] 다른 경고: 이동 전 자리(1,2)에 있음 - SetCursorPos 실패 (목표 3,4) (연속 실패 중에는 이 경고를 반복하지 않습니다)',
  '12:00:00 [안내] 인용: [경고] 커서 대피 실패: SetCursorPos 실패 (목표 3,4) (연속 실패 중에는 이 경고를 반복하지 않습니다)',
  '12:00:00 [경고] 커서 대피 실패: GetWindowRect 실패 - 팝업 글자가 커서에 가려질 수 있습니다 (연속 실패 중에는 이 경고를 반복하지 않습니다) 후속문구',
  "12:00:00 [경고] 옵션 화면에서 난이도 '어려움' 글자를 3회 모두 찾지 못했습니다 (호출부가 오류 처리) 후속문구"
)
foreach ($tidyKeep in $tidyKeepCases) {
  Check-Equal ('GUI 정리(보존 근접 변형): {0}' -f $tidyKeep) (Convert-WorkerLogLineForGui $tidyKeep $false) $tidyKeep
}

# 워커 소스 전수 가드 (기준좌표 가드와 같은 방식): 문구 열쇠별로 그 문구를 담은 워커 문자열 노드 집합 =
# '역할|소속 함수|소스 토큰 원문' 기대 집합. 역할 = log(Write-RunLog 첫 인자) / throw(throw 문) / other.
# 철자를 바꾸거나 나눠 조립한 새 문구는 못 잡으니, 그런 문구를 새로 찍으면 이 목록과 GUI 필터를 함께 손볼 것.
$tidyFingerprintText = @'
X1|닫기(X) 후보(|log|Clear-EventOverlay|"[안내] 알 수 없는 화면 - 닫기(X) 후보($($xPick[0]),$($xPick[1])) 클릭 시도 ($attempt/$maxAttempts)"
X2|닫기(X) 후보(|log|Return-ToAbyssSelection|"[안내] 복귀 중 알 수 없는 화면 20초 지속 - 닫기(X) 후보($($xPick[0]),$($xPick[1])) 클릭"
X3|닫기(X) 후보(|log|Return-ToAbyssSelection|"[안내] 복귀 중 닫기(X) 후보($($xPick[0]),$($xPick[1])) 클릭을 건너뜀 (커서 미확인) - 다음 후보로"
H1|호출부가 오류 처리|log|Confirm-DifficultySelected|"[경고] 난이도 '$Label' 선택 강조를 확인하지 못했습니다 (호출부가 오류 처리, 표본: $($script:lastPillProbe))"
H2|호출부가 오류 처리|log|Set-DgOptionDifficulty|"[경고] 옵션 화면에서 난이도 '$Label' 글자를 ${dgOptPillWaitSeconds}초 동안 찾지 못했습니다 (호출부가 오류 처리)"
H3|호출부가 오류 처리|log|Set-DgOptionDifficulty|"[경고] 난이도 '$Label' 선택 강조를 확인하지 못했습니다 (호출부가 오류 처리, 표본: $($script:lastPillProbe))"
C1|커서 대피 실패|log|Move-CursorOutsideGame|"[경고] 커서 대피 실패: $parkError - 팝업 글자가 커서에 가려질 수 있습니다 (연속 실패 중에는 이 경고를 반복하지 않습니다)"
C2|이동 전 자리(|throw|Move-CursorOutsideGame|"SetCursorPos 가 먹지 않음 - 커서가 이동 전 자리($($cursor.X),$($cursor.Y))에 그대로입니다"
C3|SetCursorPos 실패 (목표 |throw|Move-CursorOutsideGame|"SetCursorPos 실패 (목표 $($park.X),$($park.Y))"
C4|연속 실패해 목표(|log|Click-ScreenPoint|"[경고] 커서 위치 확인이 ${cursorStreakNow}회 연속 실패해 목표(${X},${Y}) 클릭을 계속 보류하고 있습니다 - 마우스를 조작 중이면 잠시 놓아 주세요 (이후 연속 실패는 기록을 생략합니다)"
C5|커서를 시작 지점(|log|Invoke-LifeListScroll|"[생활] 목록 스크롤: 커서를 시작 지점($([int]$fromPoint.X),$([int]$fromPoint.Y))으로 확인하지 못해 건너뜀"
C6|커서를 시작 지점(|log|Invoke-AbyssListDrag|"[어비스] 던전 목록 끌기: 커서를 시작 지점($($fromPoint.X),$($fromPoint.Y))으로 확인하지 못해 건너뜀"
W1|게임 창 정보: |log|(최상위)|"[준비] 게임 창 정보: ${infoW}x${infoH}@($($infoRect.Left),$($infoRect.Top)), 클라이언트 $infoClient, 제목줄·테두리 $infoTitleBar, 창 DPI $infoWindowDpi, 모니터 DPI $infoMonitorDpi"
W2|게임 창 정보: |log|(최상위)|'[준비] 게임 창 정보: 측정 불가 (GetWindowRect 실패)'
W3|게임 창 정보: |log|(최상위)|"[준비] 게임 창 정보: 측정 불가 ($($_.Exception.Message))"
W4|게임 창 정렬(|log|Invoke-GameWindowFit|"[준비] 게임 창 정렬($windowMode): ${currentWidth}x${currentHeight}@($currentX,$currentY) -> ${targetWidth}x${targetHeight}@($targetX,$targetY)"
A1|자동 입장)|log|(최상위)|'[어비스] 입장하기 클릭 - 파티원 대기 (모이면 자동 입장)'
A2|자동 입장)|log|Invoke-AbyssPartyLeaderEntry|'[어비스] 파티원 준비 대기 중... (전원 준비되면 자동 입장)'
A3|자동 입장)|log|(최상위)|'[어비스] 파티 매칭 대기 중... (끝나면 자동 입장)'
P1|(입장 대기 중|log|Invoke-PurchasePopupSweep|'[안내] 구매 팝업 감지 - 닫기 클릭 (입장 대기 중)'
P2|(입장 대기 중|log|Invoke-PurchasePopupSweep|'[안내] 구매 팝업 감지 - 커서 확인 실패로 닫기 클릭을 건너뜀 (입장 대기 중, 다음 감지에서 재시도)'
K1|클리어 문구(화면을 터치)|log|Wait-ForDungeonClearScreen|"$($script:contentTag) 클리어 문구(화면을 터치) 감지"
Y1|사용자 입력 감지(|log|Wait-GameUsable|"[안내] 사용자 입력 감지($($script:lastUserInputKind)) - 조작이 끝날 때까지 ${Context}${particle} 멈추고 기다립니다"
Y2|사용자 입력 감지(|log|Click-ScreenPoint|"[안내] 사용자 입력 감지($($script:lastUserInputKind)) - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도)"
Y3|사용자 입력 감지(|log|Move-CursorOutsideGame|"[안내] 사용자 입력 감지($($script:lastUserInputKind)) - 조작이 끝날 때까지 자동화를 잠시 양보합니다"
Y4|사용자 조작 종료 - |log|Wait-GameUsable|"[안내] 사용자 조작 종료 - ${Context}${particle} 다시 진행합니다 ($([int]$clock.Elapsed.TotalSeconds)초 양보)"
V1|이번 클릭은 건너뜁니다|log|Test-InputBlockedByCover|"[안내] $blockedText 이번 클릭은 건너뜁니다 (걷히면 다음 감지에서 다시 시도)"
V2|이번 클릭은 건너뜁니다|log|Click-ScreenPoint|'[안내] 기다리기 전에 읽은 화면이라 이번 클릭은 건너뜁니다 (화면을 새로 읽고 다시 시도)'
V3|이번 클릭은 건너뜁니다|log|Click-ScreenPoint|"[안내] 사용자 입력 감지($($script:lastUserInputKind)) - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도)"
V4|게임 일부를 가린 채|log|Wait-GameUsable|"[안내] $(Get-CoverSubject -Windows $cover.Windows -Noun '작은 창') 게임 일부를 가린 채 남아 있습니다 - 그대로 이어서 진행합니다"
'@
$tidyById = [ordered]@{}
foreach ($tidyRow in ($tidyFingerprintText -split "`r?`n" | Where-Object { $_ })) {
  $tidyParts = $tidyRow.Split([char[]]@('|'), 5)
  $tidyById[$tidyParts[0]] = @{ Phrase = $tidyParts[1]; Role = $tidyParts[2]; Function = $tidyParts[3]; Extent = $tidyParts[4] }
}
function Get-TidyNodeFingerprint {
  param($Node)
  $owner = $Node.Parent
  $role = 'other'
  if ($owner -is [System.Management.Automation.Language.CommandAst] -and $owner.GetCommandName() -eq 'Write-RunLog' -and
      $owner.CommandElements.Count -ge 2 -and [object]::ReferenceEquals($owner.CommandElements[1], $Node)) {
    $role = 'log'
  } elseif ($owner -is [System.Management.Automation.Language.CommandExpressionAst] -and
            $owner.Parent -is [System.Management.Automation.Language.PipelineAst] -and
            $owner.Parent.Parent -is [System.Management.Automation.Language.ThrowStatementAst]) {
    $role = 'throw'
  }
  $ownerFunction = $Node.Parent
  while ($ownerFunction -and -not ($ownerFunction -is [System.Management.Automation.Language.FunctionDefinitionAst])) {
    $ownerFunction = $ownerFunction.Parent
  }
  $ownerName = $(if ($ownerFunction) { $ownerFunction.Name } else { '(최상위)' })
  return ('{0}|{1}|{2}' -f $role, $ownerName, $Node.Extent.Text)
}
foreach ($tidyPhrase in @($tidyById.Values | ForEach-Object { $_.Phrase } | Select-Object -Unique)) {
  $tidyNodes = @($workerAst.FindAll({ param($node)
        ($node -is [System.Management.Automation.Language.StringConstantExpressionAst] -or
         $node -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) -and
        $node.Value.Contains($tidyPhrase) }, $true))
  $tidyActual = @(foreach ($tidyNode in $tidyNodes) { Get-TidyNodeFingerprint $tidyNode })
  $tidyWant = @($tidyById.Values | Where-Object { $_.Phrase -eq $tidyPhrase } | ForEach-Object { '{0}|{1}|{2}' -f $_.Role, $_.Function, $_.Extent })
  Check-Equal ("워커: '{0}' 문자열 = 역할·소속 함수·템플릿 그대로" -f $tidyPhrase) `
    ((@($tidyActual) | Sort-Object) -join "`n") ((@($tidyWant) | Sort-Object) -join "`n")
}

# 소스 템플릿을 표본 값으로 펼친 원문(필터 전)과 화면 표시(필터 뒤)를 정확 일치로 고정합니다 - 실로그에 아직 없는 모양,
# 화면 좌표 음수(보조 모니터), ⑤ 의 한 축만 바뀐 크기(크기/위치 판정이 '둘 다 같음' 인지)까지.
function Expand-TidyTemplate {
  param([string]$Id, [hashtable]$Vars)
  foreach ($varName in $Vars.Keys) { Set-Variable -Name $varName -Value $Vars[$varName] }
  $tidyExtent = [string]$tidyById[$Id].Extent
  return $ExecutionContext.InvokeCommand.ExpandString($tidyExtent.Substring(1, $tidyExtent.Length - 2))
}
$script:lastPillProbe = '기준(721,121) 0/27 [-18:56/7]'
$tidyParkTarget = Expand-TidyTemplate -Id 'C3' -Vars @{ park = @{ X = -20; Y = 300 } }
$tidyParkStuck = Expand-TidyTemplate -Id 'C2' -Vars @{ cursor = @{ X = -1153; Y = 954 } }
$tidyRenderCases = @(
  @{ Id = 'X3'; Vars = @{ xPick = @(1229, 67) }
     Raw = '[안내] 복귀 중 닫기(X) 후보(1229,67) 클릭을 건너뜀 (커서 미확인) - 다음 후보로'
     Shown = '[안내] 복귀 중 닫기(X) 클릭을 건너뜀 (커서 미확인) - 다음 후보로' }
  @{ Id = 'X1'; Vars = @{ xPick = @(959, 180); attempt = 8; maxAttempts = 20 }
     Raw = '[안내] 알 수 없는 화면 - 닫기(X) 후보(959,180) 클릭 시도 (8/20)'
     Shown = '[안내] 알 수 없는 화면 - 닫기(X) 클릭 시도 (8/20)' }
  @{ Id = 'H1'; Vars = @{ Label = '일반' }
     Raw = "[경고] 난이도 '일반' 선택 강조를 확인하지 못했습니다 (호출부가 오류 처리, 표본: 기준(721,121) 0/27 [-18:56/7])"
     Shown = "[경고] 난이도 '일반' 선택 강조를 확인하지 못했습니다" }
  @{ Id = 'H2'; Vars = @{ Label = '일반'; dgOptPillWaitSeconds = 30 }
     Raw = "[경고] 옵션 화면에서 난이도 '일반' 글자를 30초 동안 찾지 못했습니다 (호출부가 오류 처리)"
     Shown = "[경고] 옵션 화면에서 난이도 '일반' 글자를 30초 동안 찾지 못했습니다" }
  @{ Id = 'C1'; Vars = @{ parkError = $tidyParkTarget }
     Raw = '[경고] 커서 대피 실패: SetCursorPos 실패 (목표 -20,300) - 팝업 글자가 커서에 가려질 수 있습니다 (연속 실패 중에는 이 경고를 반복하지 않습니다)'
     Shown = '[경고] 커서 대피 실패: SetCursorPos 실패 - 팝업 글자가 커서에 가려질 수 있습니다' }
  @{ Id = 'C1'; Vars = @{ parkError = $tidyParkStuck }
     Raw = '[경고] 커서 대피 실패: SetCursorPos 가 먹지 않음 - 커서가 이동 전 자리(-1153,954)에 그대로입니다 - 팝업 글자가 커서에 가려질 수 있습니다 (연속 실패 중에는 이 경고를 반복하지 않습니다)'
     Shown = '[경고] 커서 대피 실패: SetCursorPos 가 먹지 않음 - 커서가 이동 전 자리에 그대로입니다 - 팝업 글자가 커서에 가려질 수 있습니다' }
  @{ Id = 'C4'; Vars = @{ cursorStreakNow = 3; X = -612; Y = 655 }
     Raw = '[경고] 커서 위치 확인이 3회 연속 실패해 목표(-612,655) 클릭을 계속 보류하고 있습니다 - 마우스를 조작 중이면 잠시 놓아 주세요 (이후 연속 실패는 기록을 생략합니다)'
     Shown = '[경고] 커서 위치 확인이 3회 연속 실패해 목표 클릭을 계속 보류하고 있습니다 - 마우스를 조작 중이면 잠시 놓아 주세요 (이후 연속 실패는 기록을 생략합니다)' }
  @{ Id = 'C5'; Vars = @{ fromPoint = @{ X = -900; Y = 420 } }
     Raw = '[생활] 목록 스크롤: 커서를 시작 지점(-900,420)으로 확인하지 못해 건너뜀'
     Shown = '[생활] 목록 스크롤: 커서를 시작 지점으로 확인하지 못해 건너뜀' }
  @{ Id = 'C6'; Vars = @{ fromPoint = @{ X = -324; Y = 458 } }
     Raw = '[어비스] 던전 목록 끌기: 커서를 시작 지점(-324,458)으로 확인하지 못해 건너뜀'
     Shown = '[어비스] 던전 목록 끌기: 커서를 시작 지점으로 확인하지 못해 건너뜀' }
  @{ Id = 'W1'; Vars = @{ infoW = 1038; infoH = 717; infoRect = @{ Left = -7; Top = 10 }; infoClient = '1022x678'; infoTitleBar = '39px'; infoWindowDpi = '96'; infoMonitorDpi = '96 (100%)' }
     Raw = '[준비] 게임 창 정보: 1038x717@(-7,10), 클라이언트 1022x678, 제목줄·테두리 39px, 창 DPI 96, 모니터 DPI 96 (100%)'
     Shown = '[준비] 게임 창 정보: 1038x717, 클라이언트 1022x678, 제목줄·테두리 39px, 창 DPI 96, 모니터 DPI 96 (100%)' }
  @{ Id = 'W2'; Vars = @{}
     Raw = '[준비] 게임 창 정보: 측정 불가 (GetWindowRect 실패)'
     Shown = '[준비] 게임 창 정보: 측정 불가 (GetWindowRect 실패)' }
  @{ Id = 'W4'; Vars = @{ windowMode = 'fixed'; currentWidth = 1272; currentHeight = 702; currentX = -11; currentY = 2; targetWidth = 1272; targetHeight = 717; targetX = 0; targetY = 2 }
     Raw = '[준비] 게임 창 정렬(fixed): 1272x702@(-11,2) -> 1272x717@(0,2)'
     Shown = '[준비] 게임 창 크기 조정: 1272x702 -> 1272x717' }
  @{ Id = 'W4'; Vars = @{ windowMode = 'nearest'; currentWidth = 1908; currentHeight = 1076; currentX = -5; currentY = -3; targetWidth = 1908; targetHeight = 1076; targetX = 0; targetY = 0 }
     Raw = '[준비] 게임 창 정렬(nearest): 1908x1076@(-5,-3) -> 1908x1076@(0,0)'
     Shown = '[준비] 게임 창 위치 조정: 1908x1076' }
  @{ Id = 'W4'; Vars = @{ windowMode = 'nearest'; currentWidth = 1270; currentHeight = 717; currentX = 644; currentY = 6; targetWidth = 1272; targetHeight = 717; targetX = 644; targetY = 6 }
     Raw = '[준비] 게임 창 정렬(nearest): 1270x717@(644,6) -> 1272x717@(644,6)'
     Shown = '[준비] 게임 창 크기 조정: 1270x717 -> 1272x717' }
)
foreach ($tidyRender in $tidyRenderCases) {
  $tidyRaw = Expand-TidyTemplate -Id $tidyRender.Id -Vars $tidyRender.Vars
  Check-Equal ('워커 템플릿 펼침({0}): {1}' -f $tidyRender.Id, $tidyRender.Raw) $tidyRaw $tidyRender.Raw
  Check-Equal ('GUI 정리(소스 템플릿 {0}): {1}' -f $tidyRender.Id, $tidyRender.Shown) `
    (Convert-WorkerLogLineForGui ('12:00:00 ' + $tidyRaw) $false) ('12:00:00 ' + $tidyRender.Shown)
}
# 측정 불가 예외문(W3)은 $_ 를 쓰는 템플릿이라 파이프라인 안에서 펼칩니다 - 그대로 보여야 함
$tidyW3Extent = [string]$tidyById['W3'].Extent
$tidyW3Raw = [pscustomobject]@{ Exception = [pscustomobject]@{ Message = 'GetDpiForWindow 진입점 없음' } } |
  ForEach-Object { $ExecutionContext.InvokeCommand.ExpandString($tidyW3Extent.Substring(1, $tidyW3Extent.Length - 2)) }
Check-Equal '워커 템플릿 펼침(W3): 측정 불가 예외문' $tidyW3Raw '[준비] 게임 창 정보: 측정 불가 (GetDpiForWindow 진입점 없음)'
Check-Equal 'GUI 정리(소스 템플릿 W3): 측정 불가 예외문은 그대로' `
  (Convert-WorkerLogLineForGui ('12:00:00 ' + $tidyW3Raw) $false) ('12:00:00 [준비] 게임 창 정보: 측정 불가 (GetDpiForWindow 진입점 없음)')

# ── 3차 정리 (2026-10-02 사용자 확정) - ⑥ 파티 입장 안내 '(… 자동 입장)' ⑦ 구매 팝업 '(입장 대기 중…)' ⑧ '클리어 문구(화면을 터치)' ──
# 실로그 원문 → 기대 표시 (정확 일치). 마지막 줄은 [던전] 이라 기존 규칙대로 화면에서 숨김($null)이어야 합니다(숨김이 먼저).
$tidy3RealCases = @(
  @('11:19:26 [어비스] 입장하기 클릭 - 파티원 대기 (모이면 자동 입장)', '11:19:26 [어비스] 입장하기 클릭 - 파티원 대기'),
  @('11:19:27 [어비스] 파티 매칭 대기 중... (끝나면 자동 입장)', '11:19:27 [어비스] 파티 매칭 대기 중...'),
  @('21:56:03 [어비스] 파티원 준비 대기 중... (전원 준비되면 자동 입장)', '21:56:03 [어비스] 파티원 준비 대기 중...'),
  @('11:19:42 [안내] 구매 팝업 감지 - 닫기 클릭 (입장 대기 중)', '11:19:42 [안내] 구매 팝업 감지 - 닫기 클릭'),
  @('11:22:48 [어비스] 클리어 문구(화면을 터치) 감지', '11:22:48 [어비스] 클리어 문구 감지'),
  @('15:08:11 [던전] 클리어 문구(화면을 터치) 감지', $null)
)
foreach ($tidy3Case in $tidy3RealCases) {
  Check-Equal ('GUI 3차(실로그): {0}' -f $tidy3Case[0]) (Convert-WorkerLogLineForGui $tidy3Case[0] $false) $tidy3Case[1]
}
# 보존 근접 변형 - 그대로여야 함: 끝 앵커(뒤에 글이 더 붙음), 목록 밖 앞말, 구매 팝업 줄이 아님(가드), 다른 줄 안에 인용(태그 위치
# 앵커), 쉼표형의 다른 안내
$tidy3KeepCases = @(
  '12:00:00 [어비스] 파티 매칭 대기 중... (끝나면 자동 입장) 후속문구',
  '12:00:00 [안내] 예시 안내 (곧 자동 입장)',
  '12:00:00 [안내] 다른 안내 (입장 대기 중)',
  '12:00:00 [경고] 인용: [안내] 구매 팝업 감지 - 닫기 클릭 (입장 대기 중)',
  '12:00:00 [안내] 구매 팝업 감지 - 닫기 클릭 (입장 대기 중) 후속문구',
  '12:00:00 [안내] 구매 팝업 감지 - 커서 확인 실패로 닫기 클릭을 건너뜀 (입장 대기 중, 다음 감지에서 재시도) 후속문구',
  '12:00:00 [안내] 구매 팝업 감지 - 커서 확인 실패로 닫기 클릭을 건너뜀 (입장 대기 중, 다른 안내)',
  '12:00:00 [어비스] 클리어 문구(화면을 터치) 감지 후속문구',
  '12:00:00 [안내] 인용: [어비스] 클리어 문구(화면을 터치) 감지'
)
foreach ($tidy3Keep in $tidy3KeepCases) {
  Check-Equal ('GUI 3차(보존 근접 변형): {0}' -f $tidy3Keep) (Convert-WorkerLogLineForGui $tidy3Keep $false) $tidy3Keep
}
# 소스 템플릿 펼침 - 실로그에 없는 모양(구매 팝업 건너뜀, [사냥터] 클리어 문구)과 리터럴 3줄. contentTag 는 스크립트 범위라
# 펼친 뒤 지웁니다(뒤 단언 오염 방지).
$tidy3RenderCases = @(
  @{ Id = 'A1'; Raw = '[어비스] 입장하기 클릭 - 파티원 대기 (모이면 자동 입장)'; Shown = '[어비스] 입장하기 클릭 - 파티원 대기' }
  @{ Id = 'A2'; Raw = '[어비스] 파티원 준비 대기 중... (전원 준비되면 자동 입장)'; Shown = '[어비스] 파티원 준비 대기 중...' }
  @{ Id = 'A3'; Raw = '[어비스] 파티 매칭 대기 중... (끝나면 자동 입장)'; Shown = '[어비스] 파티 매칭 대기 중...' }
  @{ Id = 'P1'; Raw = '[안내] 구매 팝업 감지 - 닫기 클릭 (입장 대기 중)'; Shown = '[안내] 구매 팝업 감지 - 닫기 클릭' }
  @{ Id = 'P2'; Raw = '[안내] 구매 팝업 감지 - 커서 확인 실패로 닫기 클릭을 건너뜀 (입장 대기 중, 다음 감지에서 재시도)'
     Shown = '[안내] 구매 팝업 감지 - 커서 확인 실패로 닫기 클릭을 건너뜀 (다음 감지에서 재시도)' }
  @{ Id = 'K1'; Tag = '[사냥터]'; Raw = '[사냥터] 클리어 문구(화면을 터치) 감지'; Shown = '[사냥터] 클리어 문구 감지' }
  @{ Id = 'K1'; Tag = '[어비스]'; Raw = '[어비스] 클리어 문구(화면을 터치) 감지'; Shown = '[어비스] 클리어 문구 감지' }
)
foreach ($tidy3Render in $tidy3RenderCases) {
  if ($tidy3Render.Tag) { $script:contentTag = $tidy3Render.Tag }
  $tidy3Raw = Expand-TidyTemplate -Id $tidy3Render.Id -Vars @{}
  Remove-Variable -Name contentTag -Scope Script -ErrorAction SilentlyContinue
  Check-Equal ('워커 템플릿 펼침({0}): {1}' -f $tidy3Render.Id, $tidy3Render.Raw) $tidy3Raw $tidy3Render.Raw
  Check-Equal ('GUI 3차(소스 템플릿 {0}): {1}' -f $tidy3Render.Id, $tidy3Render.Shown) `
    (Convert-WorkerLogLineForGui ('12:00:00 ' + $tidy3Raw) $false) ('12:00:00 ' + $tidy3Render.Shown)
}

# ── 4차 정리 (2026-10-02 사용자 확정) - ⑨ '사용자 입력 감지(입력 종류) - …' → '○○ 조작 감지 - …', 기다림 안내 2종 통일 ──
# 접두의 ○○ 는 6차(2026-10-06 사용자 확정)부터 입력 종류별입니다: 마우스 이동 → 마우스, 키/버튼 입력 → 키보드·버튼, 그 밖 → 사용자.
# 실로그 원문 → 기대 표시 (정확 일치). 뒤 3줄(조작 종료·재개·계속 중)은 그대로여야 하는 실로그입니다.
$tidy4RealCases = @(
  @('13:29:01 [안내] 사용자 입력 감지(키/버튼 입력) - 조작이 끝날 때까지 어비스 선택 화면 복귀를 멈추고 기다립니다',
    '13:29:01 [안내] 키보드·버튼 조작 감지 - 조작이 끝날 때까지 멈추고 기다립니다'),
  @('13:48:36 [안내] 사용자 입력 감지(마우스 이동) - 조작이 끝날 때까지 클리어 화면 터치(나가기 버튼 표시)을(를) 멈추고 기다립니다',
    '13:48:36 [안내] 마우스 조작 감지 - 조작이 끝날 때까지 멈추고 기다립니다'),
  @("13:25:27 [안내] 사용자 입력 감지(마우스 이동) - 조작이 끝날 때까지 난이도 '매우 어려움' 확인을 멈추고 기다립니다",
    '13:25:27 [안내] 마우스 조작 감지 - 조작이 끝날 때까지 멈추고 기다립니다'),
  @('15:09:46 [안내] 사용자 입력 감지(마우스 이동) - 조작이 끝날 때까지 자동화를 잠시 양보합니다',
    '15:09:46 [안내] 마우스 조작 감지 - 조작이 끝날 때까지 멈추고 기다립니다'),
  @('20:29:48 [안내] 사용자 입력 감지(키/버튼 입력) - 조작이 끝날 때까지 자동화를 잠시 양보합니다',
    '20:29:48 [안내] 키보드·버튼 조작 감지 - 조작이 끝날 때까지 멈추고 기다립니다'),
  # 클릭 공통 함수의 '이번 클릭은 건너뜁니다' 는 5차(아래)에서 화면 숨김으로 바뀜 - 접두 변환보다 숨김이 먼저
  @('13:27:57 [안내] 사용자 입력 감지(키/버튼 입력) - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도)',
    $null),
  @('13:29:05 [안내] 사용자 조작 종료 - 어비스 선택 화면 복귀를 다시 진행합니다 (4초 양보)',
    '13:29:05 [안내] 사용자 조작 종료 - 어비스 선택 화면 복귀를 다시 진행합니다 (4초 양보)'),
  @('15:09:46 [안내] 사용자 조작이 끝나 자동화를 재개합니다 (양보 1초)',
    '15:09:46 [안내] 사용자 조작이 끝나 자동화를 재개합니다 (양보 1초)'),
  @('20:23:08 [안내] 사용자 조작이 계속되고 있어 이벤트 화면 넘기기 대기 중입니다 (60초 경과)',
    '20:23:08 [안내] 사용자 조작이 계속되고 있어 이벤트 화면 넘기기 대기 중입니다 (60초 경과)')
)
foreach ($tidy4Case in $tidy4RealCases) {
  Check-Equal ('GUI 4차(실로그): {0}' -f $tidy4Case[0]) (Convert-WorkerLogLineForGui $tidy4Case[0] $false) $tidy4Case[1]
}
# 근접 변형: 앞 2줄은 그대로(다른 줄 안에 인용 - 태그 위치 / [경고] 태그 - [안내] 고정), 뒤 2줄은 기다림 안내 뒤에 글이 더 붙은 줄이라
# 접두만 바뀌고 본문은 그대로(두 통일식의 끝 앵커)
$tidy4NearCases = @(
  @('12:00:00 [경고] 인용: [안내] 사용자 입력 감지(마우스 이동) - 조작이 끝날 때까지 자동화를 잠시 양보합니다',
    '12:00:00 [경고] 인용: [안내] 사용자 입력 감지(마우스 이동) - 조작이 끝날 때까지 자동화를 잠시 양보합니다'),
  @('12:00:00 [경고] 사용자 입력 감지(마우스 이동) - 조작이 끝날 때까지 자동화를 잠시 양보합니다',
    '12:00:00 [경고] 사용자 입력 감지(마우스 이동) - 조작이 끝날 때까지 자동화를 잠시 양보합니다'),
  @('12:00:00 [안내] 사용자 입력 감지(마우스 이동) - 조작이 끝날 때까지 자동화를 잠시 양보합니다 후속문구',
    '12:00:00 [안내] 마우스 조작 감지 - 조작이 끝날 때까지 자동화를 잠시 양보합니다 후속문구'),
  @('12:00:00 [안내] 사용자 입력 감지(키/버튼 입력) - 조작이 끝날 때까지 던전 퇴장을 멈추고 기다립니다 후속문구',
    '12:00:00 [안내] 키보드·버튼 조작 감지 - 조작이 끝날 때까지 던전 퇴장을 멈추고 기다립니다 후속문구')
)
foreach ($tidy4Near in $tidy4NearCases) {
  Check-Equal ('GUI 4차(근접 변형): {0}' -f $tidy4Near[0]) (Convert-WorkerLogLineForGui $tidy4Near[0] $false) $tidy4Near[1]
}
# 소스 템플릿 펼침 - 입력 종류(마우스·키·빈 값·모르는 값)와 작업 이름·조사 표본. lastUserInputKind 는 스크립트 범위라 펼친 뒤 지웁니다.
$tidy4RenderCases = @(
  @{ Id = 'Y1'; Kind = '마우스 이동'; Vars = @{ Context = '던전 퇴장'; particle = '을' }
     Raw = '[안내] 사용자 입력 감지(마우스 이동) - 조작이 끝날 때까지 던전 퇴장을 멈추고 기다립니다'
     Shown = '[안내] 마우스 조작 감지 - 조작이 끝날 때까지 멈추고 기다립니다' }
  @{ Id = 'Y1'; Kind = '키/버튼 입력'; Vars = @{ Context = '입장하기 클릭 확인(상세 화면 종료)'; particle = '을(를)' }
     Raw = '[안내] 사용자 입력 감지(키/버튼 입력) - 조작이 끝날 때까지 입장하기 클릭 확인(상세 화면 종료)을(를) 멈추고 기다립니다'
     Shown = '[안내] 키보드·버튼 조작 감지 - 조작이 끝날 때까지 멈추고 기다립니다' }
  @{ Id = 'Y1'; Kind = ''; Vars = @{ Context = "난이도 '어려움' 확인"; particle = '을' }
     Raw = "[안내] 사용자 입력 감지() - 조작이 끝날 때까지 난이도 '어려움' 확인을 멈추고 기다립니다"
     Shown = '[안내] 사용자 조작 감지 - 조작이 끝날 때까지 멈추고 기다립니다' }
  @{ Id = 'Y2'; Kind = ''; Vars = @{}
     Raw = '[안내] 사용자 입력 감지() - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도)'
     Shown = $null }   # 5차: 화면 숨김 (빈 입력 종류도 숨겨야 함)
  @{ Id = 'Y2'; Kind = '키/버튼 입력'; Vars = @{}
     Raw = '[안내] 사용자 입력 감지(키/버튼 입력) - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도)'
     Shown = $null }
  @{ Id = 'Y2'; Kind = '터치'; Vars = @{}
     Raw = '[안내] 사용자 입력 감지(터치) - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도)'
     Shown = $null }   # 5차 숨김은 입력 종류를 가리지 않음 (모르는 값도 숨김)
  @{ Id = 'Y3'; Kind = '마우스 이동'; Vars = @{}
     Raw = '[안내] 사용자 입력 감지(마우스 이동) - 조작이 끝날 때까지 자동화를 잠시 양보합니다'
     Shown = '[안내] 마우스 조작 감지 - 조작이 끝날 때까지 멈추고 기다립니다' }
  @{ Id = 'Y3'; Kind = '키/버튼 입력'; Vars = @{}
     Raw = '[안내] 사용자 입력 감지(키/버튼 입력) - 조작이 끝날 때까지 자동화를 잠시 양보합니다'
     Shown = '[안내] 키보드·버튼 조작 감지 - 조작이 끝날 때까지 멈추고 기다립니다' }
  @{ Id = 'Y3'; Kind = ''; Vars = @{}
     Raw = '[안내] 사용자 입력 감지() - 조작이 끝날 때까지 자동화를 잠시 양보합니다'
     Shown = '[안내] 사용자 조작 감지 - 조작이 끝날 때까지 멈추고 기다립니다' }
  @{ Id = 'Y4'; Kind = '키/버튼 입력'; Vars = @{ Context = '어비스 선택 화면 복귀'; particle = '를'; clock = @{ Elapsed = @{ TotalSeconds = 4 } } }
     Raw = '[안내] 사용자 조작 종료 - 어비스 선택 화면 복귀를 다시 진행합니다 (4초 양보)'
     Shown = '[안내] 사용자 조작 종료 - 어비스 선택 화면 복귀를 다시 진행합니다 (4초 양보)' }
)
foreach ($tidy4Render in $tidy4RenderCases) {
  $script:lastUserInputKind = $tidy4Render.Kind
  $tidy4Raw = Expand-TidyTemplate -Id $tidy4Render.Id -Vars $tidy4Render.Vars
  Remove-Variable -Name lastUserInputKind -Scope Script -ErrorAction SilentlyContinue
  Check-Equal ('워커 템플릿 펼침({0}): {1}' -f $tidy4Render.Id, $tidy4Render.Raw) $tidy4Raw $tidy4Render.Raw
  $tidy4Want = $(if ($null -eq $tidy4Render.Shown) { $null } else { '12:00:00 ' + $tidy4Render.Shown })
  $tidy4ShownLabel = $(if ($null -eq $tidy4Render.Shown) { '(숨김)' } else { $tidy4Render.Shown })
  Check-Equal ("GUI 4차(소스 템플릿 {0}, 종류 '{1}'): {2}" -f $tidy4Render.Id, $tidy4Render.Kind, $tidy4ShownLabel) `
    (Convert-WorkerLogLineForGui ('12:00:00 ' + $tidy4Raw) $false) $tidy4Want
}

# ── 5차 (2026-10-02 사용자 확정) - 클릭 공통 함수의 '이번 클릭은 건너뜁니다' 안내를 화면에서 숨김 (파일엔 남김) ──
# 사용자 지적 원문 쌍(같은 초): 공통 줄은 숨기고, 부른 쪽 줄(무엇을 건너뛰었는지)은 그대로
Check-Equal 'GUI 5차: 공통 클릭 건너뜀 안내는 숨김 (사용자 지적 원문)' `
  (Convert-WorkerLogLineForGui '14:38:02 [안내] 사용자 입력 감지(마우스 이동) - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도)' $false) $null
Check-Equal 'GUI 5차: 부른 쪽 건너뜀 안내는 그대로 (사용자 지적 원문)' `
  (Convert-WorkerLogLineForGui '14:38:02 [어비스] 컷신 - 사용자 조작으로 장면 넘기기 클릭을 건너뜀 (다음 감지에서 재시도)' $false) `
  '14:38:02 [어비스] 컷신 - 사용자 조작으로 장면 넘기기 클릭을 건너뜀 (다음 감지에서 재시도)'
# 2026-12-27 '다른 창' 설계 나40 이 바꾼 꼴: 부른 쪽 줄은 까닭이 괄호 안 - 그대로 보임. 클리어 터치를 못 누른 줄은 앞부분이 같아 그 회차도 '클리어 완료' 로 보임
foreach ($skipWord in @('사용자 조작', '다른 창에 가려짐', '게임 창 최소화')) {
  $skipLine = "14:38:02 [어비스] 컷신 - 장면 넘기기 클릭을 건너뜀 ($skipWord) - 다음 감지에서 재시도"
  Check-Equal "GUI: 부른 쪽 건너뜀 줄은 까닭 그대로 ($skipWord)" (Convert-WorkerLogLineForGui $skipLine $false) $skipLine
}
foreach ($clearTag in @('던전', '심층')) {
  Check-Equal "GUI: 클리어 터치를 건너뛴 줄도 완료 요약 ($clearTag)" (Convert-WorkerLogLineForGui "10:00:00 [$clearTag] 던전 클리어 - 화면 터치를 건너뜀 (다른 창에 가려짐) - 결과 화면 대기 중 다시 누릅니다" $true) "10:00:00 [$clearTag] 클리어 완료"
}
# 근접 변형: 뒤에 글이 더 붙으면 숨기지 않고 4차 접두 변환만(끝 앵커), 다른 줄 안에 인용·[경고] 태그는 그대로(태그 위치·[안내] 고정)
Check-Equal 'GUI 5차: 끝에 글이 더 붙으면 숨기지 않음 (접두만 변환)' `
  (Convert-WorkerLogLineForGui '12:00:00 [안내] 사용자 입력 감지(마우스 이동) - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도) 후속문구' $false) `
  '12:00:00 [안내] 마우스 조작 감지 - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도) 후속문구'
Check-Equal 'GUI 5차: 인용된 공통 안내는 숨기지 않음' `
  (Convert-WorkerLogLineForGui '12:00:00 [경고] 인용: [안내] 사용자 입력 감지(마우스 이동) - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도)' $false) `
  '12:00:00 [경고] 인용: [안내] 사용자 입력 감지(마우스 이동) - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도)'
Check-Equal 'GUI 5차: [경고] 태그 줄은 숨기지 않음' `
  (Convert-WorkerLogLineForGui '12:00:00 [경고] 사용자 입력 감지(마우스 이동) - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도)' $false) `
  '12:00:00 [경고] 사용자 입력 감지(마우스 이동) - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도)'

# ── 2026-12-27 '다른 창' 설계 다9 - 게임이 가려졌을 때의 줄 가운데 넷만 숨김: 누르기 건너뜀 셋(가려짐 · 최소화 · 기다린 뒤 첫 클릭)은 5차와 같은 까닭이고, 작은 창을 두고 이어 간다는
#    줄은 사용자가 할 일이 없음. 워커 원문은 위 지문 표(V1 ~ V4)가 고정하고 여기서는 그 원문을 펼쳐 넣음 - 워커 글이 바뀌면 숨김도 함께 고칠 것
function Get-CoverSubject { param($Windows, [string]$Noun = '다른 창') return $(if ($coverProgram) { "${Noun}($coverProgram)이" } else { "${Noun}이" }) }
$coverHiddenCases = @(foreach ($coverProgram in @('chrome', '폴더 창 등', 'setup (1)', '')) {
    @{ Id = 'V1'; Raw = (Expand-TidyTemplate -Id 'V1' -Vars @{ blockedText = "$(Get-CoverSubject) 게임을 가려" }) }
    @{ Id = 'V4'; Raw = (Expand-TidyTemplate -Id 'V4' -Vars @{ cover = @{ Windows = @() }; coverProgram = $coverProgram }) }
  }
  @{ Id = 'V1'; Raw = (Expand-TidyTemplate -Id 'V1' -Vars @{ blockedText = '게임 창이 최소화되어 있어' }) }
  @{ Id = 'V2'; Raw = (Expand-TidyTemplate -Id 'V2' -Vars @{}) })
Check-Equal '다른 창: 펼친 원문 10줄 (프로그램 이름 넷 × 둘 + 최소화 + 물림)' (@($coverHiddenCases | ForEach-Object { $_.Raw }) -join "`n") (@(
    '[안내] 다른 창(chrome)이 게임을 가려 이번 클릭은 건너뜁니다 (걷히면 다음 감지에서 다시 시도)',
    '[안내] 작은 창(chrome)이 게임 일부를 가린 채 남아 있습니다 - 그대로 이어서 진행합니다',
    '[안내] 다른 창(폴더 창 등)이 게임을 가려 이번 클릭은 건너뜁니다 (걷히면 다음 감지에서 다시 시도)',
    '[안내] 작은 창(폴더 창 등)이 게임 일부를 가린 채 남아 있습니다 - 그대로 이어서 진행합니다',
    '[안내] 다른 창(setup (1))이 게임을 가려 이번 클릭은 건너뜁니다 (걷히면 다음 감지에서 다시 시도)',
    '[안내] 작은 창(setup (1))이 게임 일부를 가린 채 남아 있습니다 - 그대로 이어서 진행합니다',
    '[안내] 다른 창이 게임을 가려 이번 클릭은 건너뜁니다 (걷히면 다음 감지에서 다시 시도)',
    '[안내] 작은 창이 게임 일부를 가린 채 남아 있습니다 - 그대로 이어서 진행합니다',
    '[안내] 게임 창이 최소화되어 있어 이번 클릭은 건너뜁니다 (걷히면 다음 감지에서 다시 시도)',
    '[안내] 기다리기 전에 읽은 화면이라 이번 클릭은 건너뜁니다 (화면을 새로 읽고 다시 시도)') -join "`n")
foreach ($coverHidden in $coverHiddenCases) {
  Check-Equal ('GUI 다른 창: 숨김 ({0}) {1}' -f $coverHidden.Id, $coverHidden.Raw) (Convert-WorkerLogLineForGui ('12:00:00 ' + $coverHidden.Raw) $false) $null
}
# 그대로 보일 것: 기다리기 시작 · 10분마다 · 끝 · 올림 · [경고], 그리고 숨길 줄과 닮은 줄(뒤에 글이 더 붙음 · 인용 · 다른 태그). 부른 쪽 줄은 위 5차 행이 봄
$coverShownCases = @(
  '[안내] 다른 창(chrome)이 게임을 가리고 있습니다 - 걷히거나 손을 뗀 지 60초가 지날 때까지 기다립니다',
  '[안내] 게임 창이 최소화되어 있습니다 - 다시 열거나 손을 뗀 지 60초가 지날 때까지 기다립니다',
  '[안내] 게임이 아직 가려져 있어 기다리는 중입니다 (20분째)',
  '[안내] 게임을 앞으로 올렸습니다 - 이어서 진행합니다 (61초 기다림)',
  '[안내] 게임 화면이 다시 보입니다 - 이어서 진행합니다 (8분 12초 기다림)',
  '[안내] 다른 창(폴더 창 등)이 게임을 가려 게임을 앞으로 올렸습니다',
  '[안내] 게임 창이 최소화되어 있어 게임을 앞으로 올렸습니다',
  '[경고] chrome 창이 게임을 가리고 있습니다 - 닫거나 옮겨 주세요',
  '[안내] 다른 창(chrome)이 게임을 가려 이번 클릭은 건너뜁니다 (걷히면 다음 감지에서 다시 시도) 후속문구',
  '[안내] 기다리기 전에 읽은 화면이라 이번 클릭은 건너뜁니다 (화면을 새로 읽고 다시 시도) 후속문구',
  '[안내] 작은 창(chrome)이 게임 일부를 가린 채 남아 있습니다 - 그대로 이어서 진행합니다 후속문구',
  '[경고] 인용: [안내] 다른 창(chrome)이 게임을 가려 이번 클릭은 건너뜁니다 (걷히면 다음 감지에서 다시 시도)',
  '[경고] 작은 창(chrome)이 게임 일부를 가린 채 남아 있습니다 - 그대로 이어서 진행합니다')
foreach ($coverShown in $coverShownCases) {
  Check-Equal ('GUI 다른 창: 그대로 보임 {0}' -f $coverShown) (Convert-WorkerLogLineForGui ('12:00:00 ' + $coverShown) $false) ('12:00:00 ' + $coverShown)
}

# ── 6차 (2026-10-06 사용자 확정) - 4차에서 지운 입력 종류를 접두로 되살림: 마우스 이동 → '마우스 조작 감지',
#    키/버튼 입력 → '키보드·버튼 조작 감지', 그 밖 → '사용자 조작 감지' (키/버튼에는 제자리 클릭·휠·다른 장치 버튼도 들어가 '키보드'로 단정 안 함) ──
# 사용자 지적 원문 쌍(같은 초, run_20261006_h13m11s12.log): 공통 클릭 건너뜀은 5차대로 숨기고, 기다림 안내는 그 줄의 종류로
Check-Equal 'GUI 6차: 같은 초의 공통 클릭 건너뜀(키/버튼 입력)은 숨김 (사용자 지적 원문)' `
  (Convert-WorkerLogLineForGui '13:04:44 [안내] 사용자 입력 감지(키/버튼 입력) - 이번 클릭은 건너뜁니다 (조작이 끝나면 다음 감지에서 다시 시도)' $false) $null
Check-Equal 'GUI 6차: 기다림 안내는 그 줄의 입력 종류로 (사용자 지적 원문)' `
  (Convert-WorkerLogLineForGui '13:04:44 [안내] 사용자 입력 감지(마우스 이동) - 조작이 끝날 때까지 입장하기 클릭 확인(상세 화면 종료)을(를) 멈추고 기다립니다' $false) `
  '13:04:44 [안내] 마우스 조작 감지 - 조작이 끝날 때까지 멈추고 기다립니다'
# 워커 문자열과 정확히 같을 때만 라벨을 붙입니다 - 앞부분만 같음·앞뒤 공백·모르는 값은 '사용자'
foreach ($tidy6Kind in @('키/버튼', ' 마우스 이동', '마우스 이동 ', '마우스', '터치')) {
  Check-Equal ("GUI 6차: 워커와 다른 입력 종류 '{0}' 는 '사용자 조작 감지'" -f $tidy6Kind) `
    (Convert-WorkerLogLineForGui ('12:00:00 [안내] 사용자 입력 감지({0}) - 조작이 끝날 때까지 자동화를 잠시 양보합니다' -f $tidy6Kind) $false) `
    '12:00:00 [안내] 사용자 조작 감지 - 조작이 끝날 때까지 멈추고 기다립니다'
}
# 워커 입력 종류 전수 가드: lastUserInputKind 를 가리키는 변수 참조 전부를 '대입(= 연산, 오른쪽 상수 문자열)'·'읽기'로 나눠
# 고정합니다 - 대입은 초기값('')·'마우스 이동'·'키/버튼 입력' 3곳, 읽기는 안내 템플릿 3곳(Y1~Y3). 종류 문구를 바꾸거나 새 종류·
# 간접 대입(+=, [ref], Set-Variable 등)을 넣으면 실패하니, 그때 GUI ⑨ 의 라벨 매핑과 아래 라벨 표를 함께 손볼 것.
$tidy6KindRefs = @($workerAst.FindAll({ param($node)
      $node -is [System.Management.Automation.Language.VariableExpressionAst] -and
      $node.VariablePath.UserPath -match '^(?:\w+:)?lastUserInputKind$' }, $true))
$tidy6Assigned = New-Object System.Collections.Generic.List[string]
$tidy6Reads = 0
foreach ($tidy6Ref in $tidy6KindRefs) {
  $tidy6Owner = $tidy6Ref.Parent
  if ($tidy6Owner -is [System.Management.Automation.Language.AssignmentStatementAst] -and [object]::ReferenceEquals($tidy6Owner.Left, $tidy6Ref)) {
    if ($tidy6Owner.Operator -eq [System.Management.Automation.Language.TokenKind]::Equals -and
        $tidy6Owner.Right -is [System.Management.Automation.Language.CommandExpressionAst] -and
        $tidy6Owner.Right.Expression -is [System.Management.Automation.Language.StringConstantExpressionAst]) {
      $tidy6Assigned.Add($tidy6Owner.Right.Expression.Value)
    } else {
      $tidy6Assigned.Add('<상수 아닌 대입>')
    }
  } else {
    $tidy6Reads++
  }
}
Check-Equal '워커: 입력 종류 대입 = 초기값·마우스 이동·키/버튼 입력 3곳 (= 연산, 상수 문자열)' `
  ((@($tidy6Assigned) | Sort-Object) -join '|') ((@('', '마우스 이동', '키/버튼 입력') | Sort-Object) -join '|')
Check-Equal '워커: 입력 종류 읽기 = 안내 템플릿 3곳 (Y1~Y3)' $tidy6Reads 3
# 변수 이름을 문자열로 다루는 간접 대입(Set-Variable -Name lastUserInputKind 등)도 없어야 합니다
$tidy6NameStrings = @($workerAst.FindAll({ param($node)
      $node -is [System.Management.Automation.Language.StringConstantExpressionAst] -and
      $node.Value -match 'lastUserInputKind' }, $true))
Check-Equal '워커: 입력 종류 변수 이름을 문자열로 쓰는 곳 없음' $tidy6NameStrings.Count 0
# 워커에서 캡처한 종류마다 화면 라벨 = 사용자 확정 표 (워커가 새 종류를 넣으면 위 집합 단언과 이 표를 함께 손볼 것)
$tidy6Labels = @{ '마우스 이동' = '마우스'; '키/버튼 입력' = '키보드·버튼'; '' = '사용자' }
foreach ($tidy6Kind in @($tidy6Assigned | Select-Object -Unique)) {
  if (-not $tidy6Labels.ContainsKey($tidy6Kind)) {
    Check-Equal ("GUI 6차: 워커 입력 종류 '{0}' 의 화면 라벨이 정해져 있음" -f $tidy6Kind) $false $true
    continue
  }
  foreach ($tidy6Id in @('Y1', 'Y3')) {
    $script:lastUserInputKind = $tidy6Kind
    $tidy6Raw = Expand-TidyTemplate -Id $tidy6Id -Vars @{ Context = '던전 퇴장'; particle = '을' }
    Remove-Variable -Name lastUserInputKind -Scope Script -ErrorAction SilentlyContinue
    Check-Equal ("GUI 6차(워커 종류 '{0}', {1}): '{2} 조작 감지'" -f $tidy6Kind, $tidy6Id, $tidy6Labels[$tidy6Kind]) `
      (Convert-WorkerLogLineForGui ('12:00:00 ' + $tidy6Raw) $false) `
      ('12:00:00 [안내] {0} 조작 감지 - 조작이 끝날 때까지 멈추고 기다립니다' -f $tidy6Labels[$tidy6Kind])
  }
}

# ── InsideHandoff 꼬리 숨김 (2026-10-08 사용자 결정 Q9 · 구현 명세 ① 2.4 · v11 R1 3.1·6.2) - 파일 원본·판별은 원문, 화면에서만 지움 ──
# 워커 문구 그대로(2026-11-26 사용자 결정으로 설계 R1 2.2 순서 4 의 계상·이어받기 설명을 뺀 짧은 본문)이고 nonce 는 GUID 'D' 형식입니다 (워커가 이 줄을 내는 단위는 ⑤ - 실로그가 생기면 그 원문을 더할 것)
$ihBody = "[완료] '다시 하기' 재입장 확인"
$ihTail = ' [terminal=InsideHandoff nonce=0f8fad5b-d9cb-469f-a165-70867728950e]'
Check-Equal 'GUI Q9: InsideHandoff 완료 줄의 꼬리 0·본문 그대로' `
  (Convert-WorkerLogLineForGui "12:00:00 $ihBody$ihTail" $false) "12:00:00 $ihBody"
Check-Equal 'GUI Q9: 대문자 GUID nonce·커스텀 실행에서도 꼬리 0' `
  (Convert-WorkerLogLineForGui "12:00:00 $ihBody [terminal=InsideHandoff nonce=7C9E6679-7425-40DE-944B-E07FC1F90AE7]" $true) "12:00:00 $ihBody"
Check-Equal 'GUI Q9: 꼬리 없는 같은 줄은 그대로' (Convert-WorkerLogLineForGui "12:00:00 $ihBody" $false) "12:00:00 $ihBody"
# 근접 변형 - 그대로여야 함: 꼬리 뒤에 글이 더 붙음(끝 앵커) · 다른 terminal 값 · GUID 글자가 아닌 nonce · 꼬리 앞 공백 없음
$ihKeepCases = @(
  "12:00:00 $ihBody$ihTail 후속문구",
  "12:00:00 $ihBody [terminal=ReadySelection nonce=0f8fad5b-d9cb-469f-a165-70867728950e]",
  "12:00:00 $ihBody [terminal=InsideHandoff nonce=0f8fad5b-zzzz]",
  "12:00:00 $ihBody[terminal=InsideHandoff nonce=0f8fad5b-d9cb-469f-a165-70867728950e]"
)
foreach ($ihKeep in $ihKeepCases) {
  Check-Equal ('GUI Q9(보존 근접 변형): {0}' -f $ihKeep) (Convert-WorkerLogLineForGui $ihKeep $false) $ihKeep
}
# 수집 식(타이머 통상 tail 의 [완료] 사유 갱신 - 화면 변환 전 원문)을 소스 그대로 돌리면 사유에 꼬리가 남습니다(판별은 원문이라 숨김과
# 닿지 않음). 공통 최종 수집 경로의 같은 단언은 tests\test_abyss_handoff_gui.ps1 H1·H2 가 타이머 틱을 그대로 돌려서 합니다
$guiTailAst = [System.Management.Automation.Language.Parser]::ParseFile($guiPath, [ref]$null, [ref]$null)
$tailReasonIfs = @($guiTailAst.FindAll({ param($node)
      $node -is [System.Management.Automation.Language.IfStatementAst] -and
      $node.Clauses[0].Item1.Extent.Text -eq '$logLine -match ''\[완료\]\s*(.+)''' }, $true))
Check-Equal 'GUI Q9: 타이머 통상 tail 의 [완료] 사유 수집 식 1곳' $tailReasonIfs.Count 1
if ($tailReasonIfs.Count -eq 1) {
  $script:lastWorkerDoneReason = ''
  $logLine = "12:00:00 $ihBody$ihTail"
  . ([scriptblock]::Create($tailReasonIfs[0].Extent.Text))
  Check-Equal 'GUI Q9: 수집 식에는 꼬리가 남음 (화면 변환 전 원문)' $script:lastWorkerDoneReason ($ihBody.Substring('[완료] '.Length) + $ihTail)
}

# ── 어비스 클리어 완료 기록 성공 줄 숨김 (구현 명세 ① 2.10 W7 · 5절 B8 · 검토 P3-2) - 개발자 메모라 파일에만, 화면에서는 줄 전체를 숨김 ──
# 워커 문구는 소스에서 잡습니다(사본을 박지 않음): 기록 함수 Add-AbyssJournalClearedEntry 의 Write-RunLog 첫 인자 - 성공 줄([어비스] 문자열 1) ·
# 소유자 해석 실패 [경고] 문자열 1 · 저장 실패 [경고] 문자열(실패 낱말 변수 1개를 품은 확장 문자열 1 - 그 자리를 실패 낱말 3종(설계 R2 3.6)으로
# 채움. 단계 2.10 명세 대조 P3-1 로 -f 식에서 문자열로 바뀜 - 워커 로그 심각도 회귀가 문자열 인자만 분류). 성공 줄만 숨고(시각 접두 있음·없음 ·
# 커스텀·비커스텀 모두 - 워커가 모드와 무관하게 씀) 두 [경고] 줄은 그대로 보입니다(사용자가 알아야 하는 줄). 한쪽만 바뀌면(워커 문구·GUI 규칙)
# 개발자 메모 줄이 창에 뜹니다(명세 0.4 ⑦)
$clearedFunctionAst = $workerAst.Find({ param($node)
    $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Add-AbyssJournalClearedEntry' }, $true)
$clearedSuccessTexts = @()
$clearedWarningTexts = @()
$clearedFailFormats = @()
if ($null -ne $clearedFunctionAst) {
  foreach ($clearedLogCall in @($clearedFunctionAst.FindAll({ param($node)
          $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Write-RunLog' -and $node.CommandElements.Count -ge 2 }, $true))) {
    $clearedArgument = $clearedLogCall.CommandElements[1]
    if ($clearedArgument -is [System.Management.Automation.Language.StringConstantExpressionAst]) {
      if ($clearedArgument.Value.StartsWith('[어비스]')) { $clearedSuccessTexts += $clearedArgument.Value }
      elseif ($clearedArgument.Value.StartsWith('[경고]')) { $clearedWarningTexts += $clearedArgument.Value }
    } elseif ($clearedArgument -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) {
      # 저장 실패 줄 - 변수 1개(실패 낱말)를 품은 [경고] 문자열. 그 변수 자리를 {0} 으로 바꿔 아래에서 실패 낱말 3종으로 채웁니다
      $clearedNested = @($clearedArgument.NestedExpressions)
      if ($clearedArgument.Value.StartsWith('[경고]') -and ($clearedNested.Count -eq 1) -and
          ($clearedNested[0] -is [System.Management.Automation.Language.VariableExpressionAst])) {
        $clearedFailFormats += $clearedArgument.Value.Replace($clearedNested[0].Extent.Text, '{0}')
      }
    }
  }
}
Check-Equal 'GUI W7: 워커 기록 함수의 줄 원문 - 성공([어비스]) 1 · 소유자 [경고] 1 · 저장 실패 [경고](실패 낱말 변수 1개) 1' `
  ('{0}/{1}/{2}' -f $clearedSuccessTexts.Count, $clearedWarningTexts.Count, $clearedFailFormats.Count) '1/1/1'
if ($clearedSuccessTexts.Count -eq 1 -and $clearedWarningTexts.Count -eq 1 -and $clearedFailFormats.Count -eq 1) {
  $clearedSuccess = $clearedSuccessTexts[0]
  Check-Equal 'GUI W7: 성공 줄(시각 접두) → 숨김' (Convert-WorkerLogLineForGui "12:00:00 $clearedSuccess" $false) $null
  Check-Equal 'GUI W7: 성공 줄(접두 없음) → 숨김' (Convert-WorkerLogLineForGui $clearedSuccess $false) $null
  Check-Equal 'GUI W7: 성공 줄 · 커스텀 실행 → 숨김(모드 무관)' (Convert-WorkerLogLineForGui "12:00:00 $clearedSuccess" $true) $null
  Check-Equal 'GUI W7: 소유자 해석 실패 [경고] 줄은 그대로 보임' `
    (Convert-WorkerLogLineForGui "12:00:00 $($clearedWarningTexts[0])" $true) "12:00:00 $($clearedWarningTexts[0])"
  foreach ($clearedFailKind in @('파일 사용 중', '파일 손상', '기록 실패')) {
    $clearedFailLine = '12:00:00 ' + ($clearedFailFormats[0] -f $clearedFailKind)
    Check-Equal ('GUI W7: 저장 실패 [경고] 줄({0})은 그대로 보임' -f $clearedFailKind) (Convert-WorkerLogLineForGui $clearedFailLine $false) $clearedFailLine
  }
  # 근접 변형 - 그대로여야 함: 뒤에 글이 더 붙음(끝 앵커) · 다른 태그 · 다른 줄 안에 인용(머리 앵커)
  $clearedKeepCases = @(
    "12:00:00 $clearedSuccess 후속문구",
    ('12:00:00 ' + $clearedSuccess.Replace('[어비스]', '[커스텀]')),
    "12:00:00 [오류] 확인 필요 - $clearedSuccess"
  )
  foreach ($clearedKeep in $clearedKeepCases) {
    Check-Equal ('GUI W7(보존 근접 변형): {0}' -f $clearedKeep) (Convert-WorkerLogLineForGui $clearedKeep $false) $clearedKeep
  }
}

# ── 이어받기 정지 표지 꼬리 · 개발자 메모 줄 숨김 (구현 명세 ② 2.7 G3 · 3.4 · 명세 ① B8 · 설계 R2 M9 · R4 3.7·Q-R4-14 · 명세 ② J10·J11·J22) ──
# 워커 파일 원본과 판별(재전달·보류·코드 10 판별이 읽는 [완료] 사유)은 원문 그대로이고 창 줄에서만 정리합니다. 워커 문구는 사본을 박지 않고 전부 워커 AST 에서
# 캡처합니다(확장 문자열의 변수 자리는 표본 값으로 채움) - 한쪽만 바뀌면(워커 문구·GUI 규칙) 개발자 메모가 창에 뜨므로(명세 ② 0.4 ⑤) 두 소스를 함께 지나는 단언입니다.
#  ① 꼬리 7종 H1 ' (selection-overlay)' · H2 ' (menu-overlay)' · H3 ' (locked)' · H4 ' (start-unknown)' · H5 ' (ownFreshEntry)' · H12 ' (release)' (명세 ② 2.7 G3) ·
#     H14 ' (cycle-done)' (2026-12-25 - 사냥터 · 던전 · 심층이 결과 화면에서 재화가 모자라 멈춤, 또는 결과 화면을 본 뒤 게임이 꺼지거나 창이 사라지거나 '서버 접속 종료' 창이 10분 남음):
#     Remove-WorkerDoneMarkerTails 가 줄 끝 꼬리 하나만 지우고(앞 공백 + 괄호 + 정확한 낱말 + 줄 끝) 본문은 그대로, 창 줄 변환도 같은 결과. 꼬리 없는 같은 줄 ·
#     근접 변형(꼬리 뒤 글자 · 앞 공백 없음 · 비슷한 낱말 · 문장 중간 인용)은 그대로
#  ② 줄 전체 숨김 7규칙 H6 R2 닫기 성공 · H7 own 닫기 성공 · H8 [어비스] 입장 계측 · H9 [어비스] 이어받기 시작 계측 · H10 [파티원] 입장 계측 · H11 입장 기록 저장 ·
#     H13 [파티원] 퇴장 절차 계측: 시각 접두 있음·없음 모두 숨김, 근접 변형(뒤에 글이 더 붙음 · 다른 태그 · 다른 줄 안에 인용)은 그대로. H10 은 파티원 경로라 혼자
#     실기(G-H1)로 못 보는 줄이어서(명세 ② 4.3) 워커 -f 의 왼쪽 형식 문자열 원문을 표본 값으로 채워 실제 변환에 넣는 것으로 대신합니다. H13(파티원 P 계측 줄 -
#     명세 ② 5절 B12 (가) · 구현 리뷰 2.7 조건)도 같은 파티원 경로라 같은 방법으로 보고, 값 자리를 숫자로만 받는 규칙이라 -f 오른쪽 값 원문을 고정하고 근접 변형
#     ([어비스] 태그 · '(퇴장 절차)' 없음 · 다른 머리 낱말 · 문장 중간 인용)을 더 봅니다. H8 의 표본은 재입장 대기의 입장 계측 줄입니다 - 구현 단위 ⑤a 부터 선분기
#     B2 단계의 줄도 그 함수가 써서 옛 H8(선분기)·H8w(재입장 대기) 두 표본을 하나로 합쳤습니다
#  ③ 보존 줄(명세 ② 2.7 '보이는 그대로 둘 줄' · 3.4): [경고] 닫기 실패(R2·own) · cleared 저장 실패 · 필드 확정 결과 줄 · 키 '이미 보낸 키' 줄 · [안내] 복구 기동 ·
#     B2 단계 시작 줄 · 이벤트 정리 안내 줄 · 권장 인원 팝업 관측 안내(재입장 대기 - 구현 명세 ④) · [경고] 재입장 클릭·완료 기록 실패(구현 명세 ⑤b2) ·
#     재매칭 패널 확인 안내 · 필드 확정 결과 줄(재입장 대기) · 재매칭 ESC 취소 정지 줄(구현 단위 5b-8) · 재입장 재개 줄 넷(선분기 셋 - 시작 · 패널류·3버튼 감지 · 필드 정지 · 재개 끝의 재개 판단 줄 - 구현 단계 ⑤c) ·
#     필드 확정 결과 줄(복귀 루프 - 2026-11-28 필드 표본 분류기 C 호출부 단계 2: 미정 집계는 그 뒤 [진단] 줄로 따로 - 파일 끝의 숨김 행)
#  ④ 판별은 원문(명세 ② 2.7 · J11): 타이머 통상 tail 의 수집 식(기본·복구 로그)과 공통 최종 수집(Invoke-ExitLogFinalCollect)이 남기는 [완료] 사유에는 꼬리가
#     남고 창 줄에서만 빠집니다. 코드 4 상태줄($code4Reason)의 꼬리 0 은 tests\test_abyss_handoff_gui.ps1 가 실제 타이머 틱으로 봅니다
function Get-WorkerOwnerFunctionName {
  # 워커 AST 노드를 품은 함수 이름 (함수 밖이면 '(최상위)')
  param($Node)
  $ownerFunction = $Node.Parent
  while ($ownerFunction -and -not ($ownerFunction -is [System.Management.Automation.Language.FunctionDefinitionAst])) { $ownerFunction = $ownerFunction.Parent }
  if ($ownerFunction) { return $ownerFunction.Name }
  return '(최상위)'
}

function Get-EnclosingCommandName {
  # 워커 AST 노드를 품은 가장 가까운 명령의 이름 (없으면 '(명령 없음)') - -f 식이 Write-RunLog 의 인자인지 볼 때 씁니다
  param($Node)
  $commandNode = $Node.Parent
  while ($commandNode -and -not ($commandNode -is [System.Management.Automation.Language.CommandAst])) { $commandNode = $commandNode.Parent }
  if ($commandNode) { return [string]$commandNode.GetCommandName() }
  return '(명령 없음)'
}

function Get-SubExpressionVariableName {
  # 부분식 자리 $( … ) 가 변수 하나뿐($($이름) · $(${이름}))이면 그 이름, 아니면 $null. 그 꼴은 실행 결과가 ${이름} 과 같습니다 - 구현 명세 ④ N4-P9 가 재입장 대기
  #   S2 줄의 채움 표기로 ${x} · $($x) · $x 를 함께 허용하는데, 이 절이 $($x) 를 채우지 못하면 같은 뜻의 줄을 H8 이 '채울 수 없는 자리' 로 거부합니다(구현 리뷰 P3)
  param($Node)
  if (-not ($Node -is [System.Management.Automation.Language.SubExpressionAst])) { return $null }
  $innerBlock = $Node.SubExpression
  if (($null -ne $innerBlock.Traps) -and ($innerBlock.Traps.Count -gt 0)) { return $null }
  if ($innerBlock.Statements.Count -ne 1) { return $null }
  $innerPipeline = $innerBlock.Statements[0]
  if (-not ($innerPipeline -is [System.Management.Automation.Language.PipelineAst]) -or ($innerPipeline.PipelineElements.Count -ne 1)) { return $null }
  $innerElement = $innerPipeline.PipelineElements[0]
  if (-not ($innerElement -is [System.Management.Automation.Language.CommandExpressionAst])) { return $null }
  if (($null -ne $innerElement.Redirections) -and ($innerElement.Redirections.Count -gt 0)) { return $null }
  if (-not ($innerElement.Expression -is [System.Management.Automation.Language.VariableExpressionAst])) { return $null }
  return [string]$innerElement.Expression.VariablePath.UserPath
}

function Expand-WorkerStringSample {
  # 워커 문자열 노드(상수·확장) → 표본 값으로 채운 줄. 확장 문자열의 변수 자리(${이름} · $이름)와 변수 하나뿐인 부분식 자리($($이름) - 실행 결과가 같음)는
  # -Values 의 같은 이름 값으로, 그 밖의 부분식 자리 $(…)는 -SubValue 로 바꿉니다(변수 하나뿐인 부분식도 -Values 에 그 이름이 없으면 -SubValue).
  # 식을 평가하지 않고 소스 글자만 바꿉니다 - 이 파일의 다른 절이 스크립트 범위에 둔 같은 이름 변수($LogPrefix 등)와 섞이지 않게. 자리는 뒤에서부터
  # 소스 위치로 바꿔 이름이 겹쳐도 엇갈리지 않습니다. 채울 값이 없는 자리가 있거나 문자열 노드가 아니면 $null(호출부가 FAIL 로 찍음)
  param($Node, [hashtable]$Values = @{}, $SubValue = $null)
  if ($Node -is [System.Management.Automation.Language.StringConstantExpressionAst]) { return [string]$Node.Value }
  if (-not ($Node -is [System.Management.Automation.Language.ExpandableStringExpressionAst])) { return $null }
  $sampleText = [string]$Node.Extent.Text
  $baseOffset = $Node.Extent.StartOffset
  foreach ($nestedNode in @($Node.NestedExpressions | Sort-Object { $_.Extent.StartOffset } -Descending)) {
    $fillText = $null
    $subVariableName = Get-SubExpressionVariableName $nestedNode
    if (($nestedNode -is [System.Management.Automation.Language.VariableExpressionAst]) -and $Values.ContainsKey([string]$nestedNode.VariablePath.UserPath)) {
      $fillText = [string]$Values[[string]$nestedNode.VariablePath.UserPath]
    } elseif (($null -ne $subVariableName) -and $Values.ContainsKey($subVariableName)) {
      $fillText = [string]$Values[$subVariableName]
    } elseif (($nestedNode -is [System.Management.Automation.Language.SubExpressionAst]) -and ($null -ne $SubValue)) {
      $fillText = [string]$SubValue
    }
    if ($null -eq $fillText) { return $null }
    $relativeStart = $nestedNode.Extent.StartOffset - $baseOffset
    $nestedLength = $nestedNode.Extent.EndOffset - $nestedNode.Extent.StartOffset
    $sampleText = $sampleText.Substring(0, $relativeStart) + $fillText + $sampleText.Substring($relativeStart + $nestedLength)
  }
  # 바깥 큰따옴표를 뗍니다 - 이 절이 캡처하는 확장 문자열은 전부 한 줄 큰따옴표이고 이스케이프 글자가 없습니다
  return $sampleText.Substring(1, $sampleText.Length - 2)
}

function Get-WorkerStringSlotNames {
  # 워커 문자열 노드의 값 자리 이름 - 변수 자리(${이름} · $이름)와 변수 하나뿐인 부분식 자리($($이름))는 그 이름, 그 밖의 부분식은 '$(…)' (열거용 - 호출부 @()).
  # 상수 문자열은 자리가 없습니다. Expand-WorkerStringSample 이 -Values 로 채우는 자리와 같은 기준입니다(2026-11-28 분류기 C 단계 2 - 남는 표본 채움 검사)
  param($Node)
  if (-not ($Node -is [System.Management.Automation.Language.ExpandableStringExpressionAst])) { return }
  foreach ($nestedNode in @($Node.NestedExpressions)) {
    if ($nestedNode -is [System.Management.Automation.Language.VariableExpressionAst]) { [string]$nestedNode.VariablePath.UserPath; continue }
    $subVariableName = Get-SubExpressionVariableName $nestedNode
    if ($null -ne $subVariableName) { $subVariableName } else { '$(…)' }
  }
}

function Get-WorkerLogArgumentNodes {
  # 워커 함수 하나의 Write-RunLog 첫 인자 문자열(상수·확장) 중 머리(-Prefix)·조각(-Fragment)이 맞는 것 → 목록 (열거용 - 호출부 @()).
  # 함수 이름 '(최상위)' 는 함수 밖 본류의 줄만 봅니다 (2026-12-21 ⑥d - 같은 글이 함수와 본류 두 자리에 있는 M4)
  param([string]$FunctionName, [string]$Prefix = '', [string]$Fragment = '')
  if ($FunctionName -eq '(최상위)') {
    $functionAst = $workerAst
  } else {
    $functionAst = $workerAst.Find({ param($node)
        $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $FunctionName }, $true)
  }
  if ($null -eq $functionAst) { return @() }
  $foundNodes = @()
  foreach ($logCall in @($functionAst.FindAll({ param($node)
          $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'Write-RunLog' -and $node.CommandElements.Count -ge 2 }, $true))) {
    $logArgument = $logCall.CommandElements[1]
    if (-not (($logArgument -is [System.Management.Automation.Language.StringConstantExpressionAst]) -or
              ($logArgument -is [System.Management.Automation.Language.ExpandableStringExpressionAst]))) { continue }
    $argumentValue = [string]$logArgument.Value
    if ($Prefix -and -not $argumentValue.StartsWith($Prefix)) { continue }
    if ($Fragment -and -not $argumentValue.Contains($Fragment)) { continue }
    if (($FunctionName -eq '(최상위)') -and ((Get-WorkerOwnerFunctionName $logArgument) -ne '(최상위)')) { continue }
    $foundNodes += $logArgument
  }
  return $foundNodes
}

# 표본 값에 쓰는 워커 상수 - 소스 대입 그대로(필드 확정 폭 W · 알 수 없음 연속 초 - 명세 ② 5절 B20 '새 상수 0' 이라 선분기·파티원이 같은 값을 씀)
$hideConstants = @{}
foreach ($hideConstantName in @('memberFieldSettleSeconds', 'memberUnknownOverlaySeconds')) {
  $hideConstantAssign = @($workerAst.EndBlock.Statements | Where-Object {
      ($_ -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($_.Left.Extent.Text -eq ('$' + $hideConstantName)) }) | Select-Object -First 1
  if (($null -ne $hideConstantAssign) -and ($hideConstantAssign.Right -is [System.Management.Automation.Language.CommandExpressionAst]) -and
      ($hideConstantAssign.Right.Expression -is [System.Management.Automation.Language.ConstantExpressionAst])) {
    $hideConstants[$hideConstantName] = [string]$hideConstantAssign.Right.Expression.Value
  }
}
Check-Equal '워커: 표본 값에 쓰는 소스 상수 2개(필드 확정 폭 W · 알 수 없음 연속 초) 캡처' $hideConstants.Count 2
$hideSettleSeconds = [string]$hideConstants['memberFieldSettleSeconds']
$hideUnknownSeconds = [string]$hideConstants['memberUnknownOverlaySeconds']

# ① 꼬리 7종 - 워커에서 그 꼬리를 담은 문자열 노드 전부를 캡처합니다(명세 ② 2.7 G3 의 낱말 그대로)
$doneTailKinds = [ordered]@{ H1 = ' (selection-overlay)'; H2 = ' (menu-overlay)'; H3 = ' (locked)'; H4 = ' (start-unknown)'; H5 = ' (ownFreshEntry)'; H12 = ' (release)'; H14 = ' (cycle-done)' }
# 꼬리별 워커 문자열 수 = 명세 ② 2.5 선분기 로그 줄 표 · 2.1 Consume-Handoff 표 그대로: H1 S9·S10·S13·S14 / H2 S11·S12 / H3 Consume-Handoff ③·④ / H4 S15·S16 /
# H5 S6 / H12 S17 두 변형·S18·S20(본류 키 지점의 같은 생성 실패 줄은 꼬리 0 - 명세 ② P22) + 추론 재입장 터치 끝 함수 reward-before-click 커스텀·비커스텀 두 줄
# (2026-11-16 재입장대기_클리어화면 설계 8.8 - 선분기 next × 3버튼과 같은 사실이라 같은 놓아줌 표지). 뒤 단위가 표지 줄을 더하면 이 수를 함께 손볼 것
# H14 는 다섯뿐입니다: 사냥터에서 나가는 함수(-CycleDone 일 때) · 던전과 심층의 결과 화면 · 결과 화면을 본 뒤 게임이 꺼진 때 · 창이 1분 넘게 없는 때 · '서버 접속 종료' 창이 10분 넘게 남은 때. 다른 자리에 붙으면 끝나지 않은 판까지 1회로 세므로 이 수로 지킵니다
$doneTailWant = [ordered]@{ H1 = 4; H2 = 2; H3 = 2; H4 = 2; H5 = 1; H12 = 6; H14 = 5 }
# 비슷한 낱말 - 그대로여야 함(꼬리 낱말 뒤 덧붙임 · 앞부분만 · 대소문자만 다름. 앞 둘은 ⑯ W9·W12 의 근접 낱말 '(start-unknown-x)'·'(start)'·'(released)'·
# '(release-x)' 와 같은 모양, 셋째는 G3 의 '정확한 낱말' - 판별(Get-WorkerDoneMarkers 의 Contains)도 대소문자를 가립니다)
$doneTailNearWords = @{
  H1 = @(' (selection-overlay-x)', ' (selection)', ' (Selection-Overlay)'); H2 = @(' (menu-overlay-x)', ' (menu)', ' (Menu-Overlay)')
  H3 = @(' (locked-x)', ' (lock)', ' (Locked)'); H4 = @(' (start-unknown-x)', ' (start)', ' (Start-Unknown)')
  H5 = @(' (ownFreshEntry-x)', ' (ownFresh)', ' (ownfreshentry)'); H12 = @(' (released)', ' (release-x)', ' (Release)')
  H14 = @(' (cycle-done-x)', ' (cycle)', ' (Cycle-Done)')
}
# 확장 문자열 표본 값 - 조정 매칭 대기(기본 300초) · B2 라벨(워커가 고르는 넷 중 하나)
$doneTailFill = @{ timeoutPartyMatch = '300'; limitText = '10분'; b2Label = '준비 패널'; Reason = '은동전 잔량 5개 (소탕에 10개 필요) - 소진' }
$doneTailNodes = [ordered]@{}
foreach ($doneTailId in @($doneTailKinds.Keys)) {
  $doneTailText = $doneTailKinds[$doneTailId]
  $doneTailNodes[$doneTailId] = @($workerAst.FindAll({ param($node)
        ($node -is [System.Management.Automation.Language.StringConstantExpressionAst] -or
         $node -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) -and
        ([string]$node.Value).Contains($doneTailText) }, $true))
}
Check-Equal '워커: 꼬리 7종을 담은 문자열 수 = 명세 ② 표 (H14 사냥터 나가기 · 던전 14-1 · 게임이 꺼짐 둘 · ''서버 접속 종료'' 10분 · H1 S9·S10·S13·S14 · H2 S11·S12 · H3 Consume-Handoff ③④ · H4 S15·S16 · H5 S6 · H12 S17 두 변형·S18·S20 + 추론 재입장 터치 끝 reward-before-click 두 줄)' `
  ((@($doneTailKinds.Keys) | ForEach-Object { '{0}={1}' -f $_, @($doneTailNodes[$_]).Count }) -join ' ') `
  ((@($doneTailKinds.Keys) | ForEach-Object { '{0}={1}' -f $_, $doneTailWant[$_] }) -join ' ')
$doneTailShapeProblems = @(foreach ($doneTailId in @($doneTailKinds.Keys)) {
    foreach ($doneTailNode in @($doneTailNodes[$doneTailId])) {
      $doneTailRole = (Get-TidyNodeFingerprint $doneTailNode).Split('|')[0]
      if (($doneTailRole -ne 'log') -or -not ([string]$doneTailNode.Value).EndsWith($doneTailKinds[$doneTailId])) {
        '{0}@{1}:{2}' -f $doneTailId, (Get-WorkerOwnerFunctionName $doneTailNode), $doneTailNode.Extent.StartLineNumber
      }
    }
  })
Check-Equal '워커: 꼬리 7종 문자열은 전부 Write-RunLog 첫 인자이고 그 꼬리로 끝남 (줄 끝 꼬리만 지우는 규칙의 전제)' ($doneTailShapeProblems -join ', ') ''
# 문자열마다: 꼬리 제거 함수 = 본문 · 창 줄 = 시각 + 본문 · 꼬리 없는 같은 줄은 둘 다 그대로. 꼬리별 첫 문자열은 아래 근접 변형·판별 원문 단언의 표본입니다
$doneTailSamples = [ordered]@{}
foreach ($doneTailId in @($doneTailKinds.Keys)) {
  $doneTailText = $doneTailKinds[$doneTailId]
  foreach ($doneTailNode in @($doneTailNodes[$doneTailId])) {
    $doneTailWhere = '{0} {1}:{2}' -f $doneTailId, (Get-WorkerOwnerFunctionName $doneTailNode), $doneTailNode.Extent.StartLineNumber
    # H14 의 던전 줄은 사유 자리가 $($resultDecision.Reason) 이라 그 꼬리만 부분식 값을 줍니다 (다른 꼬리는 채울 값이 없는 자리를 지금처럼 실패로 봄)
    $doneTailRaw = Expand-WorkerStringSample -Node $doneTailNode -Values $doneTailFill -SubValue $(if ($doneTailId -eq 'H14') { $doneTailFill.Reason } else { $null })
    if (($null -eq $doneTailRaw) -or -not $doneTailRaw.EndsWith($doneTailText)) {
      Check-Equal ('워커 {0}: 표본 값으로 채운 줄이 꼬리로 끝남 (채울 값이 없는 자리 확인)' -f $doneTailWhere) $false $true
      continue
    }
    $doneTailBody = $doneTailRaw.Substring(0, $doneTailRaw.Length - $doneTailText.Length)
    if (-not $doneTailSamples.Contains($doneTailId)) { $doneTailSamples[$doneTailId] = @{ Raw = $doneTailRaw; Body = $doneTailBody } }
    Check-Equal ('GUI {0}: 꼬리 제거 함수 - 줄 끝 꼬리만 지우고 본문 그대로' -f $doneTailWhere) (Remove-WorkerDoneMarkerTails -Text $doneTailRaw) $doneTailBody
    Check-Equal ('GUI {0}: 창 줄(시각 접두 · 커스텀) - 꼬리 0 · 본문 그대로' -f $doneTailWhere) `
      (Convert-WorkerLogLineForGui ('12:00:00 ' + $doneTailRaw) $true) ('12:00:00 ' + $doneTailBody)
    Check-Equal ('GUI {0}: 꼬리 없는 같은 줄 - 꼬리 제거 함수 그대로' -f $doneTailWhere) (Remove-WorkerDoneMarkerTails -Text $doneTailBody) $doneTailBody
    Check-Equal ('GUI {0}: 꼬리 없는 같은 줄 - 창 줄 그대로' -f $doneTailWhere) `
      (Convert-WorkerLogLineForGui ('12:00:00 ' + $doneTailBody) $false) ('12:00:00 ' + $doneTailBody)
  }
}
# 근접 변형 - 그대로여야 함(꼬리별 첫 문자열로): 꼬리 뒤 글자(줄 끝 앵커) · 앞 공백 없음 · 비슷한 낱말 둘(정확한 낱말) · 문장 중간 인용(다른 줄 안에 인용된 표지 줄)
foreach ($doneTailId in @($doneTailSamples.Keys)) {
  $doneTailText = $doneTailKinds[$doneTailId]
  $doneTailRaw = [string]$doneTailSamples[$doneTailId].Raw
  $doneTailBody = [string]$doneTailSamples[$doneTailId].Body
  $doneTailNearCases = @(
    @{ Label = '꼬리 뒤 글자'; Line = ($doneTailRaw + ' 후속문구') },
    @{ Label = '앞 공백 없음'; Line = ($doneTailBody + $doneTailText.TrimStart()) },
    @{ Label = '문장 중간 인용'; Line = ("[안내] 인용: '" + $doneTailRaw + "' 줄을 확인했습니다") }
  )
  foreach ($doneTailNearWord in @($doneTailNearWords[$doneTailId])) {
    $doneTailNearCases += @{ Label = ("비슷한 낱말 '{0}'" -f $doneTailNearWord.Trim()); Line = ($doneTailBody + $doneTailNearWord) }
  }
  foreach ($doneTailNear in $doneTailNearCases) {
    Check-Equal ('GUI {0}(보존 근접 변형 - {1}): 꼬리 제거 함수 그대로' -f $doneTailId, $doneTailNear.Label) `
      (Remove-WorkerDoneMarkerTails -Text $doneTailNear.Line) $doneTailNear.Line
    Check-Equal ('GUI {0}(보존 근접 변형 - {1}): 창 줄 그대로' -f $doneTailId, $doneTailNear.Label) `
      (Convert-WorkerLogLineForGui ('12:00:00 ' + $doneTailNear.Line) $false) ('12:00:00 ' + $doneTailNear.Line)
  }
}
# 커스텀 창 줄에서도 목록 밖 낱말 꼬리는 그대로입니다(위 근접 변형의 창 줄 단언은 비커스텀으로 돎 - 꼬리 제거 호출은 모드와 무관)
$doneTailCustomRaw = '[완료] 표본 사유' + $doneTailNearWords['H3'][0]
Check-Equal 'GUI: 목록 밖 낱말 꼬리 줄은 커스텀 창 줄도 그대로' (Convert-WorkerLogLineForGui ('12:00:00 ' + $doneTailCustomRaw) $true) ('12:00:00 ' + $doneTailCustomRaw)

# ② 줄 전체 숨김 7규칙 - 계측 줄의 필드 모양 구간 꼬리는 워커 원문(선분기의 확장 문자열 · 파티원 관측 루프의 -f 형식)을 표본 1.4초로 채웁니다
$hideHandoffStartAst = $workerAst.Find({ param($node)
    $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Invoke-AbyssHandoffStart' }, $true)
$hideAbyssFieldPart = $null
if ($null -ne $hideHandoffStartAst) {
  $hideAbyssFieldPartNodes = @($hideHandoffStartAst.FindAll({ param($node)
        $node -is [System.Management.Automation.Language.ExpandableStringExpressionAst] -and ([string]$node.Value).StartsWith(', 첫 필드 모양 표본부터 던전 안 ') }, $true))
  if ($hideAbyssFieldPartNodes.Count -ge 1) { $hideAbyssFieldPart = Expand-WorkerStringSample -Node $hideAbyssFieldPartNodes[0] -SubValue '1.4' }
}
Check-Equal "워커: 선분기 계측 줄의 필드 모양 구간 꼬리(', 첫 필드 모양 표본부터 던전 안 …초') 캡처" ([bool]$hideAbyssFieldPart) $true
# H10 - 파티원 관측 루프의 '입장 계측' 줄은 -f 식입니다(Write-RunLog 의 괄호 인자). 왼쪽 형식 문자열 원문과 같은 함수의 필드 모양 구간 꼬리 형식을 캡처합니다
$hideMemberMeasureFormats = @($workerAst.FindAll({ param($node)
      ($node -is [System.Management.Automation.Language.BinaryExpressionAst]) -and ($node.Operator -eq [System.Management.Automation.Language.TokenKind]::Format) -and
      ($node.Left -is [System.Management.Automation.Language.StringConstantExpressionAst]) -and ([string]$node.Left.Value).StartsWith('[파티원] 입장 계측 - ') }, $true))
Check-Equal "워커 H10: '[파티원] 입장 계측 - ' -f 식 = Write-RunLog 인자 1곳" `
  ((@($hideMemberMeasureFormats) | ForEach-Object { Get-EnclosingCommandName $_ }) -join ',') 'Write-RunLog'
$hideMemberFieldPartFormat = $null
if ($hideMemberMeasureFormats.Count -eq 1) {
  $hideMemberOwnerName = Get-WorkerOwnerFunctionName $hideMemberMeasureFormats[0]
  $hideMemberOwnerAst = $workerAst.Find({ param($node)
      $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $hideMemberOwnerName }, $true)
  if ($null -ne $hideMemberOwnerAst) {
    $hideMemberFieldPartFormats = @($hideMemberOwnerAst.FindAll({ param($node)
          ($node -is [System.Management.Automation.Language.BinaryExpressionAst]) -and ($node.Operator -eq [System.Management.Automation.Language.TokenKind]::Format) -and
          ($node.Left -is [System.Management.Automation.Language.StringConstantExpressionAst]) -and ([string]$node.Left.Value).StartsWith(', 첫 필드 모양 표본부터 던전 안 ') }, $true))
    if ($hideMemberFieldPartFormats.Count -ge 1) { $hideMemberFieldPartFormat = [string]$hideMemberFieldPartFormats[0].Left.Value }
  }
}
Check-Equal "워커 H10: 같은 함수의 필드 모양 구간 꼬리 -f 형식(', 첫 필드 모양 표본부터 던전 안 {0}초') 캡처" ([bool]$hideMemberFieldPartFormat) $true
# H13 - 파티원 퇴장 절차(Invoke-AbyssMemberLeave)의 P 계측 줄도 -f 식입니다(구현 리뷰 2.7 조건 · 명세 ② 5절 B12 (가)). 같은 머리의 -f 식이 정확히 1곳인지 먼저
# 세고 왼쪽 형식 문자열 원문을 캡처합니다. GUI 규칙이 값 자리를 숫자로만 받으므로 표본 값의 근거인 오른쪽 값 3개 원문도 고정합니다 - 값의 모양이 바뀌면(예: 초
# 대신 TimeSpan) 실제 줄은 창에 뜨는데 표본 값으로 채운 이 절은 계속 통과하기 때문입니다(그때는 GUI 규칙의 값 자리를 다시 보고 이 기대를 함께 고칠 것)
$hideLeaveMeasureFormats = @($workerAst.FindAll({ param($node)
      ($node -is [System.Management.Automation.Language.BinaryExpressionAst]) -and ($node.Operator -eq [System.Management.Automation.Language.TokenKind]::Format) -and
      ($node.Left -is [System.Management.Automation.Language.StringConstantExpressionAst]) -and ([string]$node.Left.Value).StartsWith('[파티원] 필드 모양 ') }, $true))
Check-Equal "워커 H13: '[파티원] 필드 모양 ' 으로 시작하는 -f 식 = 1곳" $hideLeaveMeasureFormats.Count 1
$hideLeaveFormat = $null
if ($hideLeaveMeasureFormats.Count -eq 1) {
  $hideLeaveNode = $hideLeaveMeasureFormats[0]
  Check-Equal '워커 H13: 그 -f 식 = Invoke-AbyssMemberLeave 의 Write-RunLog 인자' `
    ('{0}/{1}' -f (Get-WorkerOwnerFunctionName $hideLeaveNode), (Get-EnclosingCommandName $hideLeaveNode)) 'Invoke-AbyssMemberLeave/Write-RunLog'
  $hideLeaveValueTexts = @()
  if ($hideLeaveNode.Right -is [System.Management.Automation.Language.ArrayLiteralAst]) { $hideLeaveValueTexts = @($hideLeaveNode.Right.Elements | ForEach-Object { $_.Extent.Text }) }
  Check-Equal '워커 H13: -f 오른쪽 값 3개 원문 = 표본 수([int]) · 첫 필드 모양 표본부터 초(벽시계 차의 Math.Round 한 자리) · 필드 모양 확정 폭 W (표본 값의 근거)' `
    ($hideLeaveValueTexts -join ' | ') '[int]$leaveTransition.FieldCount | [Math]::Round(((Get-Date) - [datetime]$leaveTransition.FieldSince).TotalSeconds, 1) | $memberFieldSettleSeconds'
  $hideLeaveFormat = [string]$hideLeaveNode.Left.Value
}
# 규칙별 워커 문자열(함수 · 머리)과 표본 값 - H6 사유 = 명세 ② 2.3 의 두 값 · H7 화면 = 명세 ② 2.5 의 own 닫기 자리(필드 확정 + 패널류 넷) · H8·H9 = 구간 꼬리 없음/있음
$hideSpecs = @(
  @{ Id = 'H6'; Label = 'R2 닫기 성공'; Function = 'Close-AbyssKeyEntryOnLeave'; Prefix = '[어비스]'
     Fills = @(@{ Reason = 'abandoned-death-exit' }, @{ Reason = 'cleanup-only' }) }
  @{ Id = 'H7'; Label = 'own 닫기 성공'; Function = 'Close-AbyssOwnEntryBeforeEntry'; Prefix = '[어비스]'
     Fills = @(@{ closeScreen = 'field' }, @{ closeScreen = 'popup' }, @{ closeScreen = 'ready' }, @{ closeScreen = 'matching' }, @{ closeScreen = 'entry-waiting' }) }
  # H8 · H9 의 미정 수(entryUndecided · startUndecided)는 2026-11-28 필드 표본 분류기 C 호출부 단계 2(설계 v1.2 3절 · 구현 메모 결정 9): 'hud-undecided' 는 구간을
  #   이어 가는 분류이고 수는 따로 셉니다 - '필드 모양 N표본[, 첫 필드 모양 …]' 뒤 · ', 관측 끊김' 앞이라 줄의 머리 · 끝(숨김 규칙의 앵커)은 그대로입니다
  @{ Id = 'H8'; Label = '[어비스] 입장 계측(재입장 대기 - 선분기 B2 단계 포함)'; Function = 'Wait-AbyssReentry'; Prefix = '[어비스] 입장 계측 - '
     Fills = @(@{ entryUnknown = '3'; entryField = '0'; entryFieldPart = ''; entryUndecided = '0'; entryBreaks = '0'; memberFieldSettleSeconds = $hideSettleSeconds },
               @{ entryUnknown = '0'; entryField = '2'; entryFieldPart = $hideAbyssFieldPart; entryUndecided = '2'; entryBreaks = '1'; memberFieldSettleSeconds = $hideSettleSeconds }) }
  @{ Id = 'H9'; Label = '[어비스] 이어받기 시작 계측'; Function = 'Invoke-AbyssHandoffStart'; Prefix = '[어비스] 이어받기 시작 계측 - '
     Fills = @(@{ startUnknown = '4'; startField = '0'; startFieldPart = ''; startUndecided = '0'; startBreaks = '0' },
               @{ startUnknown = '1'; startField = '3'; startFieldPart = $hideAbyssFieldPart; startUndecided = '1'; startBreaks = '2' }) }
  @{ Id = 'H11'; Label = '입장 기록 저장'; Function = 'Add-AbyssJournalEnteredEntry'; Prefix = '[어비스]'; Fills = @(@{}) }
)
# 표본 목록은 일반 배열입니다 - PS 5.1 은 해시테이블을 담은 List[object] 를 @() 로 감싸면 ArgumentException 을 냅니다(이 절 작성 때 실측)
$hideSamples = @()
foreach ($hideSpec in $hideSpecs) {
  $hideNodes = @(Get-WorkerLogArgumentNodes -FunctionName $hideSpec.Function -Prefix $hideSpec.Prefix)
  Check-Equal ("워커 {0}({1}): {2} 의 '{3}' Write-RunLog 첫 인자 1곳" -f $hideSpec.Id, $hideSpec.Label, $hideSpec.Function, $hideSpec.Prefix) $hideNodes.Count 1
  if ($hideNodes.Count -ne 1) { continue }
  # 표본 채움 이름 = 줄의 값 자리 이름 (2026-11-28 분류기 C 단계 2 - S1 · S2 의 미정 수 자리): 모자란 채움은 아래 '채울 수 없는 자리' 가 잡지만, 남는 채움(워커 줄에서
  #   자리를 지움)은 숨김이 그대로라 다른 행으로 드러나지 않습니다 - 표본이 워커 줄과 같은 자리를 채우는지 봅니다
  $hideSlotNames = @(Get-WorkerStringSlotNames $hideNodes[0] | Sort-Object -Unique)
  $hideFillProblems = @(foreach ($hideFill in @($hideSpec.Fills)) {
      $hideFillKeys = @($hideFill.Keys | ForEach-Object { [string]$_ } | Sort-Object)
      if (($hideFillKeys -join ',') -ne ($hideSlotNames -join ',')) { '채움[{0}] ≠ 자리[{1}]' -f ($hideFillKeys -join ','), ($hideSlotNames -join ',') }
    })
  Check-Equal ('워커 {0}({1}): 표본 채움 이름 = 줄의 값 자리 이름 (남는 채움 = 줄에서 빠진 자리)' -f $hideSpec.Id, $hideSpec.Label) $(if ($hideFillProblems.Count -eq 0) { '같음' } else { $hideFillProblems -join ' / ' }) '같음'
  $hideLines = New-Object System.Collections.Generic.List[string]
  foreach ($hideFill in @($hideSpec.Fills)) {
    $hideLine = Expand-WorkerStringSample -Node $hideNodes[0] -Values $hideFill
    if ($null -eq $hideLine) {
      Check-Equal ('워커 {0}: 표본 값으로 채울 수 없는 자리 (줄 {1})' -f $hideSpec.Id, $hideNodes[0].Extent.StartLineNumber) $false $true
      continue
    }
    $hideLines.Add($hideLine)
  }
  $hideSamples += @{ Id = $hideSpec.Id; Label = $hideSpec.Label; Lines = @($hideLines) }
}
if (($hideMemberMeasureFormats.Count -eq 1) -and $hideMemberFieldPartFormat) {
  $hideMemberFormat = [string]$hideMemberMeasureFormats[0].Left.Value
  $hideMemberFieldPart = $hideMemberFieldPartFormat -f '1.4'
  # H10 의 -f 는 위치 자리라 표본 값의 차례가 곧 계약입니다(2026-12-01 필드 표본 분류기 C 호출부 단계 5 - 미정 수 자리가 '필드 모양 N표본[, 첫 필드 모양 …]' 뒤 ·
  #   ', 관측 끊김' 앞에 들어와 자리가 다섯 → 여섯). 오른쪽 값 원문 여섯을 먼저 고정하고(H13 꼴 - 미정 수가 다른 자리에 들어가도 표본 줄은 통과하므로), 표본은 try 로 채웁니다
  #   (값이 모자라면 FormatException 이 이 파일 전체를 멈추던 꼴 - 실패를 단언 줄로 남김)
  $hideMemberValueTexts = @()
  if ($hideMemberMeasureFormats[0].Right -is [System.Management.Automation.Language.ArrayLiteralAst]) { $hideMemberValueTexts = @($hideMemberMeasureFormats[0].Right.Elements | ForEach-Object { $_.Extent.Text }) }
  Check-Equal '워커 H10: -f 오른쪽 값 6개 원문 = 알 수 없음 수 · 필드 모양 수 · 필드 모양 구간 꼬리 · 미정 수 · 관측 끊김 수 · 필드 모양 확정 폭 W (분류기 C 단계 5)' `
    ($hideMemberValueTexts -join ' | ') '$entryRunUnknown | $entryRunField | $entryFieldPart | $entryRunUndecided | $entryRunBreaks | $memberFieldSettleSeconds'
  $hideMemberLines = @()
  foreach ($hideMemberFill in @(@('3', '0', '', '0', '0', $hideSettleSeconds), @('0', '2', $hideMemberFieldPart, '2', '1', $hideSettleSeconds))) {
    try {
      $hideMemberLines += ($hideMemberFormat -f $hideMemberFill[0], $hideMemberFill[1], $hideMemberFill[2], $hideMemberFill[3], $hideMemberFill[4], $hideMemberFill[5])
    } catch {
      Check-Equal ('워커 H10: 형식 문자열을 표본 값 6개로 채움 ({0})' -f $_.Exception.Message) $false $true
    }
  }
  $hideSamples += @{ Id = 'H10'; Label = '[파티원] 입장 계측(-f 형식)'; Lines = $hideMemberLines }
}
if ($hideLeaveFormat) {
  # H13 표본 값({0} 표본 수 · {1} 초 · {2} = 워커 상수 W): 0초 · 소수 · 두 자리 표본 수 · 음수(벽시계 차 - 시계가 뒤로 맞춰진 경우) 넷. PS 5.1 의 -f 는 Math.Round
  # 결과를 '0' · '1.4' · '-0.4' 처럼 씁니다(정수 값은 소수점 없음 · '-0' 없음 - 5.1 실측)
  $hideLeaveLines = @()
  foreach ($hideLeaveFill in @(@('1', '0'), @('3', '1.4'), @('10', '5.9'), @('2', '-0.3'))) {
    try {
      $hideLeaveLines += ($hideLeaveFormat -f $hideLeaveFill[0], $hideLeaveFill[1], $hideSettleSeconds)
    } catch {
      Check-Equal ('워커 H13: 형식 문자열을 표본 값 3개로 채움 ({0})' -f $_.Exception.Message) $false $true
    }
  }
  $hideSamples += @{ Id = 'H13'; Label = '[파티원] 퇴장 절차 계측(-f 형식)'; Lines = $hideLeaveLines }
}
Check-Equal '워커: 줄 전체 숨김 7규칙의 표본 = H6·H7·H8·H9·H11·H10·H13' ((@($hideSamples) | ForEach-Object { $_.Id }) -join '·') 'H6·H7·H8·H9·H11·H10·H13'
foreach ($hideSample in $hideSamples) {
  for ($hideIndex = 0; $hideIndex -lt @($hideSample.Lines).Count; $hideIndex++) {
    $hideLine = [string]@($hideSample.Lines)[$hideIndex]
    Check-Equal ('GUI {0}({1}) 표본 {2}: 시각 접두 · 커스텀 → 숨김' -f $hideSample.Id, $hideSample.Label, ($hideIndex + 1)) `
      (Convert-WorkerLogLineForGui ('12:00:00 ' + $hideLine) $true) $null
    Check-Equal ('GUI {0}({1}) 표본 {2}: 접두 없음 · 비커스텀 → 숨김' -f $hideSample.Id, $hideSample.Label, ($hideIndex + 1)) `
      (Convert-WorkerLogLineForGui $hideLine $false) $null
  }
  # 근접 변형 - 그대로여야 함: 뒤에 글이 더 붙음(끝 앵커) · 다른 태그(머리 태그 고정) · 다른 줄 안에 인용(머리 앵커)
  $hideFirst = [string]@($hideSample.Lines)[0]
  $hideNearCases = @(
    @{ Label = '뒤에 글이 더 붙음'; Line = ($hideFirst + ' 후속문구') },
    @{ Label = '다른 태그'; Line = ('[커스텀]' + $hideFirst.Substring($hideFirst.IndexOf(']') + 1)) },
    @{ Label = '다른 줄 안에 인용'; Line = ('[오류] 확인 필요 - ' + $hideFirst) }
  )
  foreach ($hideNear in $hideNearCases) {
    Check-Equal ('GUI {0}(보존 근접 변형 - {1}): 창 줄 그대로' -f $hideSample.Id, $hideNear.Label) `
      (Convert-WorkerLogLineForGui ('12:00:00 ' + $hideNear.Line) $false) ('12:00:00 ' + $hideNear.Line)
  }
}
# H13 근접 변형 더 보기 - 값 자리만 숫자로 받는 규칙이라 머리·가운데·끝 글자가 하나라도 다르면 그대로여야 함: [어비스] 태그(파티원 태그 고정) · '(퇴장 절차)' 없음
# (가운데 고정) · 다른 머리 낱말(같은 함수의 퇴장 결과 줄 '[파티원] 필드 확인 (…' 과 같은 머리) · 문장 중간 인용(머리·끝 앵커 둘 다 - 위 '다른 줄 안에 인용' 은 끝이 같음).
# 바꾼 줄이 표본과 같으면(워커 문구가 바뀌어 바꿀 글자가 없음) 근접 변형이 아니므로 그것도 FAIL 로 드러냅니다
$hideLeaveSamples = @($hideSamples | Where-Object { $_.Id -eq 'H13' })
if ($hideLeaveSamples.Count -eq 1) {
  $hideLeaveFirst = [string]@($hideLeaveSamples[0].Lines)[0]
  $hideLeaveNearCases = @(
    @{ Label = '[어비스] 태그'; Line = $hideLeaveFirst.Replace('[파티원]', '[어비스]') },
    @{ Label = "'(퇴장 절차)' 없음"; Line = $hideLeaveFirst.Replace('(퇴장 절차)', '') },
    @{ Label = "다른 머리 낱말('필드 확인')"; Line = $hideLeaveFirst.Replace('[파티원] 필드 모양 ', '[파티원] 필드 확인 ') },
    @{ Label = '문장 중간 인용'; Line = ("[안내] 인용: '" + $hideLeaveFirst + "' 줄을 확인했습니다") }
  )
  foreach ($hideLeaveNear in $hideLeaveNearCases) {
    Check-Equal ('GUI H13(보존 근접 변형 - {0}): 바꾼 줄이 표본과 다름 · 창 줄 그대로' -f $hideLeaveNear.Label) `
      ('{0} · {1}' -f ([string]$hideLeaveNear.Line -cne $hideLeaveFirst), (Convert-WorkerLogLineForGui ('12:00:00 ' + $hideLeaveNear.Line) $false)) `
      ('True · 12:00:00 ' + $hideLeaveNear.Line)
  }
}

# 파티장 '준비 대기 시작 확인 (근거)' 줄의 근거 이름은 워커 함수의 반환 문자열을 그대로 씁니다 (2026-12-21 구현 명세 ⑥d 9절 M3 - 이름이 바뀌면 표본도 함께 바뀜)
$enterLabelAst = $workerAst.Find({ param($node)
    $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Get-AbyssPartyEnterEvidenceLabel' }, $true)
$enterLabels = @(@($enterLabelAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.ReturnStatementAst] }, $true)) |
    ForEach-Object { $_.Pipeline.Find({ param($node) $node -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true) } |
    Where-Object { $_ -and $_.Value } | ForEach-Object { [string]$_.Value } | Select-Object -Unique)
Check-Equal "워커: 준비 대기 시작 확인의 근거 이름 = 화면 다섯 + 버튼 '입장 취소' (구현 명세 ⑥d 5절 ⑨)" ($enterLabels -join ' | ') `
  "준비 패널 | 재매칭 패널 | 권장 인원 팝업 | 접힌 준비 패널 | 던전 안 | 버튼 '입장 취소'"
# 파티장 문구의 표본 값 (구현 명세 ⑥d 9절): 준비 대기 한도 · 첫 입장 확인 한도 · 준비 취소 확인 한도
$leaderFill = @{ timeoutPartyMatch = '300' }
$leaderEnterFill = @{ abyssPartyEnterLimitSeconds = '60' }
$leaderConfirmFill = @{ abyssReadyCancelConfirmSeconds = '21' }

# ③ 보존 줄 - 그대로 보여야 하는 워커 줄(함수 · 머리/조각 · 개수)과 표본 값. 실패 낱말 = 설계 R2 3.6 의 셋 · 키 라벨 = config.json afterEntry 의 두 키
$keepSpecs = @(
  @{ Label = '[경고] R2 닫기 실패'; Function = 'Close-AbyssKeyEntryOnLeave'; Prefix = '[경고]'; Want = 2
     Fills = @(@{ failureKind = '파일 사용 중' }, @{ failureKind = '기록 실패' }) }
  @{ Label = '[경고] own 닫기 실패'; Function = 'Close-AbyssOwnEntryBeforeEntry'; Prefix = '[경고]'; Want = 1
     Fills = @(@{ failureKind = '파일 사용 중' }, @{ failureKind = '파일 손상' }, @{ failureKind = '기록 실패' }) }
  @{ Label = 'cleared 저장 실패'; Function = 'Add-AbyssJournalClearedEntry'; Prefix = '[경고] 클리어 완료 기록을 저장하지 못했습니다'; Want = 1
     Fills = @(@{ failureKind = '파일 사용 중' }, @{ failureKind = '기록 실패' }) }
  @{ Label = '필드 확정 결과 줄(S3)'; Function = 'Invoke-AbyssHandoffStart'; Prefix = '[어비스] 이어받기 시작: 던전 밖(HUD) 확인 - '; Want = 1
     Fills = @(@{ memberFieldSettleSeconds = $hideSettleSeconds; settleSpan = '6.3'; settleCount = '9' }) }
  @{ Label = "키 '이미 보낸 키' 줄"; Function = 'Invoke-AfterEntryKeys'; Fragment = ' - 이전 실행이 이미 보낸 키라 다시 보내지 않습니다 ('; Want = 1
     Fills = @(@{ LogPrefix = '[어비스]'; actionLabel = '자동출발'; keyName = 'Space' }, @{ LogPrefix = '[어비스]'; actionLabel = '음식 자동 먹기'; keyName = 'B' }) }
  @{ Label = '[안내] 복구 기동'; Function = 'Consume-Handoff'; Prefix = '[안내] 복구 기동 - '; Want = 1; Fills = @(@{}) }
  @{ Label = 'B2 단계 시작 줄(S7)'; Function = 'Invoke-AbyssHandoffStart'; Fragment = ' 감지 - 입장을 기다립니다 (최대 '; Want = 1
     Fills = @(@{ b2Label = '준비 패널'; timeoutPartyMatch = '300' }, @{ b2Label = '권장 인원 팝업'; timeoutPartyMatch = '300' }) }
  @{ Label = '이벤트 정리 안내 줄(S8)'; Function = 'Invoke-AbyssHandoffStart'; Prefix = '[안내] 이어받기 시작: 알 수 없는 화면이 '; Want = 1
     Fills = @(@{ memberUnknownOverlaySeconds = $hideUnknownSeconds }) }
  @{ Label = '[경고] 재입장 클릭 기록 실패(구현 명세 ⑤b2)'; Function = 'Set-AbyssJournalRetryClicked'; Prefix = '[경고] 재입장 클릭 기록을 저장하지 못했습니다'; Want = 1
     Fills = @(@{ failureKind = '파일 사용 중' }, @{ failureKind = '파일 손상' }, @{ failureKind = '기록 실패' }) }
  @{ Label = '[경고] 재입장 완료 기록 실패(구현 명세 ⑤b2)'; Function = 'Set-AbyssJournalReentered'; Prefix = '[경고] 재입장 완료 기록을 저장하지 못했습니다'; Want = 1
     Fills = @(@{ failureKind = '파일 사용 중' }, @{ failureKind = '파일 손상' }, @{ failureKind = '기록 실패' }) }
  @{ Label = '권장 인원 팝업 관측 안내(재입장 대기)'; Function = 'Wait-AbyssReentry'; Prefix = '[안내] 권장 인원 팝업 관측'; Want = 1; Fills = @(@{}) }
  # 구현 단위 5b-8 - 재입장 대기의 재매칭 패널 확인 안내 · 필드 확정 결과 줄(선분기 S3 와 같은 꼴 - 표본 수는 지역 변수) · 재매칭 ESC 취소 정지 줄(공유 정지 함수 - 끝(retry) · 재개 끝이 부름, 구현 단계 ⑤c)
  @{ Label = '재매칭 패널 확인 안내(재입장 대기 - 구현 단위 5b-8)'; Function = 'Wait-AbyssReentry'; Prefix = '[어비스] 재매칭 패널 확인'; Want = 1; Fills = @(@{}) }
  @{ Label = "필드 확정 결과 줄(재입장 대기 'field-cancelled' - 구현 단위 5b-8)"; Function = 'Wait-AbyssReentry'; Prefix = '[어비스] 던전 밖(HUD) 확인 - '; Want = 1
     Fills = @(@{ memberFieldSettleSeconds = $hideSettleSeconds; settleSpan = '6.3'; settleCount = '9' }) }
  @{ Label = '재매칭 ESC 취소 정지 줄(구현 단위 5b-8)'; Function = 'Stop-AbyssReentryFieldCancelled'; Prefix = '[완료] 재매칭이 취소돼 필드로'; Want = 1; Fills = @(@{}) }
  # 구현 단계 ⑤c - 재입장 재개 줄 넷(선분기 셋 - 시작 · 패널류·3버튼 감지 · 필드 정지 · 재개 끝의 재개 판단 줄 - 구현 명세 ⑤c 3.6 M25): 새 줄이 꼬리 규칙에 깎이지 않음을 ⑤b8 선례대로 고정합니다
  @{ Label = '재입장 재개 시작 줄(구현 단계 ⑤c)'; Function = 'Invoke-AbyssHandoffStart'; Prefix = '[어비스] 재입장 재개 시작 - '; Want = 1
     Fills = @(@{ resumeBudget = '300'; resumeLeft = '12.5'; resumeStage = 'retry-clicked' }, @{ resumeBudget = '45'; resumeLeft = '0'; resumeStage = 'retry-attempt' }) }
  @{ Label = '재입장 재개 패널류·3버튼 감지 줄(구현 단계 ⑤c)'; Function = 'Invoke-AbyssHandoffStart'; Prefix = '[어비스] 재입장 재개: '; Want = 1
     Fills = @(@{ resumeLabel = '재매칭 패널' }, @{ resumeLabel = '3버튼 보상' }) }
  @{ Label = '재입장 재개 필드 정지 줄(구현 단계 ⑤c)'; Function = 'Invoke-AbyssHandoffStart'; Prefix = '[완료] 재입장 재개 - '; Want = 1; Fills = @(@{}) }
  @{ Label = '재개 판단 줄(구현 단계 ⑤c 5c-3)'; Function = 'Complete-AbyssResumeWait'; Prefix = '[어비스] 재개 판단: '; Want = 1
     Fills = @(@{ resumeCause = '안전 중지 예약 확인' }, @{ resumeCause = '마무리 실행' }, @{ resumeCause = '마지막 판' }, @{ resumeCause = '지정 시간 21:30 도달' }) }
  # 구현 단위 복귀 연장 1.5 - 마감 뒤 안전 중지 세 갈래: 코드 0 은 상태줄에 사유가 안 나와 화면을 확인하라는 안내가 창의 이 줄뿐입니다 - 꼬리 규칙에 깎이면 안 됩니다
  @{ Label = '마감 뒤 안전 중지 줄(구현 단위 복귀 연장)'; Function = 'Return-ToAbyssSelection'; Prefix = '[완료] 안전 중지 예약 확인 - 복귀 대기 시간 안에 화면 복귀를 확인하지 못'; Want = 3; Fills = @(@{}) }
  # 2026-11-28 분류기 C 호출부 단계 1: 클리어 감시 필드 증명 첫 확정 줄 - 패널 창에 그대로 보여야 함(값 자리는 지역 변수 - 이 틀이 $($x.y) 자리를 못 채우므로)
  @{ Label = '클리어 감시 필드 증명 첫 확정 줄(분류기 C 호출부 단계 1)'; Function = 'Wait-ForDungeonClearScreen'; Prefix = '[어비스] 클리어 대기 중 필드 상태 확인('; Want = 1
     Fills = @(@{ proofCount = '2'; proofSeconds = '6.1' }, @{ proofCount = '3'; proofSeconds = '12' }) }
  # 2026-11-28 분류기 C 호출부 단계 2(설계 v1.2 3절 '복귀 루프 · 선분기 · 재입장 대기 - W 확정 줄 문구는 바꾸지 않는다'): 복귀 루프의 W 확정 줄도 패널 창에 그대로 -
  #   미정 집계는 그 뒤 [진단] 한 줄로 따로 남습니다(아래 숨김 행). 선분기 · 재입장 대기의 W 확정 줄은 위 S3 · 'field-cancelled' 행이 봅니다
  @{ Label = '필드 확정 결과 줄(복귀 루프 - 분류기 C 호출부 단계 2)'; Function = 'Return-ToAbyssSelection'; Prefix = '[어비스] 던전 밖(HUD) 확인 - '; Want = 1
     Fills = @(@{ memberFieldSettleSeconds = $hideSettleSeconds }) }
  # 2026-12-21 구현 명세 ⑥d 9절 - 파티장 '다시 하기' 의 새 안내 · 정지 줄(M3 ~ M7 · M9 · M11 · M12 · M14 ~ M25): 앞 단위들과 같이 패널 창에 그대로 보여야 합니다
  #   (M8 은 위 '자동 입장)' 전수 A2 · M10 과 M13 은 위 좌표 꼬리 전수). M4 · M16 · M24 는 같은 글이 두 자리입니다
  @{ Label = '파티장 준비 대기 시작 확인(M3)'; Function = 'Invoke-AbyssPartyEnterClick'; Prefix = '[어비스] 준비 대기 시작 확인 ('; Want = 1
     Fills = @(@{}); SubValues = $enterLabels }
  @{ Label = '파티 없이 파티장으로 시작 - 첫 입장(M4)'; Function = 'Invoke-AbyssPartyLeaderEntry'; Prefix = '[완료] 파티 없이 파티장으로 시작했습니다'; Want = 1; Fills = @(@{}) }
  @{ Label = '파티 없이 파티장으로 시작 - 시작 판독(M4)'; Function = '(최상위)'; Prefix = '[완료] 파티 없이 파티장으로 시작했습니다'; Want = 1; Fills = @(@{}) }
  @{ Label = '입장하기를 눌렀지만 준비 화면 없음(M5)'; Function = 'Invoke-AbyssPartyLeaderEntry'; Prefix = "[완료] '입장하기' 를 눌렀지만 "; Want = 1; Fills = @($leaderEnterFill) }
  @{ Label = '눌러도 되는 화면을 확인하지 못함(M6)'; Function = 'Invoke-AbyssPartyLeaderEntry'; Fragment = "초 안에 '입장하기' 를 눌러도 되는 화면을 확인하지 못해"; Want = 1; Fills = @($leaderEnterFill) }
  @{ Label = '커서를 확인하지 못해 누르지 못함(M7)'; Function = 'Invoke-AbyssPartyLeaderEntry'; Prefix = '[완료] 커서를 확인하지 못해'; Want = 1; Fills = @(@{}) }
  @{ Label = '권장 인원보다 적음 안내(M9)'; Function = 'Wait-AbyssReentry'; Prefix = '[안내] 파티 인원이 권장 인원보다 적습니다'; Want = 1; Fills = @(@{}) }
  @{ Label = '파티 준비 패널 확인 안내(M11)'; Function = 'Wait-AbyssReentry'; Prefix = '[어비스] 파티 준비 패널 확인'; Want = 1; Fills = @(@{}) }
  @{ Label = '준비 취소를 누릅니다(M12)'; Function = 'Complete-AbyssLeaderNoResponse'; Prefix = '[어비스] 파티원 준비 응답이 '; Want = 1; Fills = @($leaderFill) }
  @{ Label = '보상 화면으로 돌아옴(M14)'; Function = 'Complete-AbyssLeaderNoResponse'; Prefix = '[어비스] 보상 화면으로 돌아왔습니다'; Want = 1; Fills = @(@{}) }
  @{ Label = '파티원 응답 없음 - 다시 하기 판(M15)'; Function = 'Complete-AbyssLeaderNoResponse'; Prefix = '[완료] 파티원 응답 없음 - 준비 응답이 '; Want = 1; Fills = @($leaderFill) }
  @{ Label = '파티원 응답 없음 - 첫 입장(M16 두 자리)'; Function = 'Complete-AbyssLeaderNoResponse'; Prefix = '[완료] 파티원 응답 없음 - 첫 입장 준비 응답이 '; Want = 2; Fills = @($leaderFill) }
  @{ Label = '준비 패널이 접혀 있음(M17)'; Function = 'Complete-AbyssLeaderNoResponse'; Prefix = '[완료] 파티원 응답 없음 - 준비 패널이 접혀 있어'; Want = 1; Fills = @(@{}) }
  @{ Label = '권장 인원 팝업을 넘기지 못함(M18)'; Function = 'Complete-AbyssLeaderNoResponse'; Prefix = '[완료] 권장 인원 팝업을 '; Want = 1; Fills = @($leaderFill) }
  @{ Label = '준비 취소를 누르지 못함(M19)'; Function = 'Complete-AbyssLeaderNoResponse'; Prefix = "[완료] 파티원 응답 없음 - '준비 취소' 를 누르지 못해"; Want = 1; Fills = @(@{}) }
  @{ Label = '준비 요청 취소를 확인하지 못함(M20)'; Function = 'Complete-AbyssLeaderNoResponse'; Prefix = '[완료] 파티원 응답 없음 - 준비 요청이 취소된 것을 '; Want = 1; Fills = @($leaderConfirmFill) }
  @{ Label = '파티장 첫 입장을 확인하지 못함(M21)'; Function = 'Complete-AbyssLeaderNoResponse'; Prefix = '[완료] 파티장 첫 입장을 '; Want = 1; Fills = @($leaderFill) }
  @{ Label = "파티장 '다시 하기' 뒤 시간 초과(M22)"; Function = 'Stop-AbyssReentryTimeout'; Fragment = '파티원이 모두 준비하면'; Want = 1; Fills = @($leaderFill) }
  @{ Label = "파티장 '다시 하기' 뒤 필드(M23)"; Function = 'Stop-AbyssReentryFieldCancelled'; Prefix = "[완료] '다시 하기' 뒤 던전 밖(필드)으로 나온 것이"; Want = 1; Fills = @(@{}) }
  @{ Label = '파티 준비 취소 뒤 선택 화면(M24 두 자리)'; Function = 'Complete-AbyssOtherSelection'; Prefix = '[완료] 파티 준비가 취소돼'; Want = 2; Fills = @(@{}) }
  @{ Label = '목표를 다시 확인하지 못함 안내(M25)'; Function = 'Invoke-AbyssPartyEnterClick'; Prefix = "[안내] 목표 던전의 '함께하기' 화면과"; Want = 1; Fills = @(@{}) }
)
foreach ($keepSpec in $keepSpecs) {
  $keepNodes = @(Get-WorkerLogArgumentNodes -FunctionName $keepSpec.Function -Prefix ([string]$keepSpec.Prefix) -Fragment ([string]$keepSpec.Fragment))
  Check-Equal ('워커 보존 줄({0}): {1} 의 Write-RunLog 첫 인자 {2}곳' -f $keepSpec.Label, $keepSpec.Function, $keepSpec.Want) $keepNodes.Count $keepSpec.Want
  foreach ($keepNode in $keepNodes) {
    $keepFills = @($keepSpec.Fills)
    if ($keepNode -is [System.Management.Automation.Language.StringConstantExpressionAst]) { $keepFills = @(@{}) }   # 상수 문자열은 한 번만
    $keepSubValues = @($keepSpec.SubValues)   # 변수 하나가 아닌 부분식 자리의 표본 (없으면 빈 값 하나 - 그런 자리가 있는 줄은 아래에서 FAIL)
    foreach ($keepFill in $keepFills) { foreach ($keepSubValue in $keepSubValues) {
      $keepLine = Expand-WorkerStringSample -Node $keepNode -Values $keepFill -SubValue $keepSubValue
      if ($null -eq $keepLine) {
        Check-Equal ('워커 보존 줄({0}): 표본 값으로 채울 수 없는 자리 (줄 {1})' -f $keepSpec.Label, $keepNode.Extent.StartLineNumber) $false $true
        continue
      }
      Check-Equal ('GUI 보존 줄({0}): 창 줄 그대로 - {1}' -f $keepSpec.Label, $keepLine) (Convert-WorkerLogLineForGui ('12:00:00 ' + $keepLine) $true) ('12:00:00 ' + $keepLine)
    } }
  }
}

# 복귀 마감 연장 줄 (구현 단위 복귀 연장 1.5): 연장 값은 분석용 꼬리라 파일에만 남고 창에서는 지워집니다 - 워커 원문을 표본 값으로 채워 봅니다 (꼬리 글자가 ' (판독: ' 로 시작하지 않게 바뀌면 창에 숫자가 드러남)
$extendNodes = @(Get-WorkerLogArgumentNodes -FunctionName 'Update-AbyssReturnDeadlineOnSend' -Prefix '[안내] 복귀 중 아는 창을 눌러 복귀 대기 시간을 늘립니다 (판독: ')
Check-Equal '워커 연장 줄(구현 단위 복귀 연장): Update-AbyssReturnDeadlineOnSend 의 Write-RunLog 첫 인자 1곳' $extendNodes.Count 1
if ($extendNodes.Count -eq 1) {
  $extendLine = Expand-WorkerStringSample -Node $extendNodes[0] -SubValue '34'
  Check-Equal 'GUI 연장 줄(구현 단위 복귀 연장): 판독 꼬리가 창에서 지워짐 · 파일 원문에는 연장 값' `
    ('{0} · {1}' -f (Convert-WorkerLogLineForGui ('12:00:00 ' + $extendLine) $false), $extendLine.EndsWith('(판독: 연장 34초, 남은 연장 34초)')) `
    '12:00:00 [안내] 복귀 중 아는 창을 눌러 복귀 대기 시간을 늘립니다 · True'
}

# ④ 판별은 원문 - [완료] 줄인 꼬리 표본(H5 는 [어비스] 줄이라 사유 수집 대상이 아님)으로 두 수집 경로를 돌립니다
#  (a) 타이머 통상 tail 의 [완료] 사유 수집 식 - 기본 로그(위 InsideHandoff 절이 고른 if 원문)와 복구 로그(같은 모양의 if 원문) 둘 다
$recoveryReasonIfs = @($guiTailAst.FindAll({ param($node)
      $node -is [System.Management.Automation.Language.IfStatementAst] -and
      $node.Clauses[0].Item1.Extent.Text -eq '$recoveryLine -match ''\[완료\]\s*(.+)''' }, $true))
Check-Equal 'GUI: 타이머 통상 tail 의 복구 로그 [완료] 사유 수집 식 1곳' $recoveryReasonIfs.Count 1
if (($tailReasonIfs.Count -eq 1) -and ($recoveryReasonIfs.Count -eq 1)) {
  foreach ($doneTailId in @($doneTailSamples.Keys)) {
    $doneTailRaw = [string]$doneTailSamples[$doneTailId].Raw
    if (-not $doneTailRaw.StartsWith('[완료] ')) { continue }
    $script:lastWorkerDoneReason = ''
    $logLine = '12:00:00 ' + $doneTailRaw
    . ([scriptblock]::Create($tailReasonIfs[0].Extent.Text))
    Check-Equal ('GUI {0}: 타이머 통상 tail(기본 로그)의 [완료] 사유에는 꼬리가 남음 (판별 원문)' -f $doneTailId) $script:lastWorkerDoneReason $doneTailRaw.Substring('[완료] '.Length)
    $script:lastWorkerDoneReason = ''
    $recoveryLine = '12:00:00 ' + $doneTailRaw
    . ([scriptblock]::Create($recoveryReasonIfs[0].Extent.Text))
    Check-Equal ('GUI {0}: 타이머 통상 tail(복구 로그)의 [완료] 사유에는 꼬리가 남음 (판별 원문)' -f $doneTailId) $script:lastWorkerDoneReason $doneTailRaw.Substring('[완료] '.Length)
  }
}
#  (b) 공통 최종 수집 - 실제 Invoke-ExitLogFinalCollect(실제 Read-NewLogLines · Convert-WorkerLogLineForGui). 창 출력 두 함수만 기록 모의이고, 복구 로그는 평소처럼
#      파일이 없어 새 줄 0 입니다
$finalCollectReady = $false
try {
  Invoke-Expression ((Get-SourceFunctionDefinitions -Path $guiPath -Names @('Invoke-ExitLogFinalCollect')) -join "`n")
  $finalCollectReady = $true
} catch {
  Check-Equal ('GUI: 공통 최종 수집 함수 추출 ({0})' -f $_.Exception.Message) $false $true
}
if ($finalCollectReady) {
  $script:finalCollectShown = New-Object System.Collections.Generic.List[string]
  $script:finalCollectGuiLogs = New-Object System.Collections.Generic.List[string]
  function Add-ColoredLogLine {
    # 창 줄 기록 모의 (실제 서명 param([string]$Text))
    param([string]$Text)
    $script:finalCollectShown.Add($Text)
  }
  function Add-GuiLog {
    # GUI 줄 기록 모의 (실제 서명 param([string]$Message)) - 수집 실패 [경고] 가 나오면 여기에 남습니다
    param([string]$Message)
    $script:finalCollectGuiLogs.Add($Message)
  }
  $workerLog = Join-Path ([IO.Path]::GetTempPath()) ("honeynogi_final_collect_{0}.log" -f [guid]::NewGuid().ToString('N'))
  $workerRecoveryLog = $workerLog + '.recovery'   # 만들지 않는 파일 - 워커가 기본 로그를 쓸 수 있는 평소 모양
  try {
    foreach ($doneTailId in @($doneTailSamples.Keys)) {
      $doneTailRaw = [string]$doneTailSamples[$doneTailId].Raw
      if (-not $doneTailRaw.StartsWith('[완료] ')) { continue }
      [IO.File]::WriteAllText($workerLog, ('12:00:05 ' + $doneTailRaw + "`r`n"), $utf8Bom)
      $script:logOffset = [long]0
      $script:recoveryLogOffset = [long]0
      $script:lastWorkerDoneReason = ''
      $script:customActive = $true
      $script:finalCollectShown.Clear()
      $script:finalCollectGuiLogs.Clear()
      Invoke-ExitLogFinalCollect
      Check-Equal ('GUI {0}: 공통 최종 수집의 [완료] 사유에는 꼬리가 남음 (판별 원문)' -f $doneTailId) $script:lastWorkerDoneReason $doneTailRaw.Substring('[완료] '.Length)
      Check-Equal ('GUI {0}: 공통 최종 수집의 창 줄은 꼬리 0 · 수집 실패 경고 0' -f $doneTailId) `
        ('{0} || 경고 {1}' -f (@($script:finalCollectShown) -join ' || '), $script:finalCollectGuiLogs.Count) `
        ('{0} || 경고 0' -f ('  12:00:05 ' + [string]$doneTailSamples[$doneTailId].Body))
    }
  } finally {
    Remove-Item -LiteralPath $workerLog -Force -ErrorAction SilentlyContinue
  }
}

# 2026-11-28 분류기 C 호출부 단계 1(설계 v1.2 3절): 클리어 감시의 새 [진단] 줄 셋(계측 줄 · 판독문 줄 · 첫 확정 판독 줄)은 창에서 숨고 로그 파일에만 남습니다 -
#   계측 줄 둘은 Format-AbyssClearFieldMetricsLines 의 -f 형식 원문, 첫 확정 판독 줄은 클리어 감시의 Write-RunLog 원문을 표본 값으로 채워 봅니다
$clearMetricFormats = @($workerAst.FindAll({ param($node)
      ($node -is [System.Management.Automation.Language.BinaryExpressionAst]) -and ($node.Operator -eq [System.Management.Automation.Language.TokenKind]::Format) -and
      ($node.Left -is [System.Management.Automation.Language.StringConstantExpressionAst]) -and ([string]$node.Left.Value).StartsWith('[진단] 클리어 대기 위치 표본: ') }, $true) | Sort-Object { $_.Extent.StartOffset })
Check-Equal "워커: '[진단] 클리어 대기 위치 표본: ' -f 식 2곳(계측 줄 · 판독문 줄) = Format-AbyssClearFieldMetricsLines" ((@($clearMetricFormats) | ForEach-Object { Get-WorkerOwnerFunctionName $_ }) -join ',') 'Format-AbyssClearFieldMetricsLines,Format-AbyssClearFieldMetricsLines'
foreach ($clearMetricFormat in $clearMetricFormats) {
  $clearMetricLine = [string]$clearMetricFormat.Left.Value -replace '\{\d+(:[^}]*)?\}', '3'
  Check-Equal ('GUI: 클리어 감시 계측 [진단] 줄 숨김 - {0}' -f $clearMetricLine) (Convert-WorkerLogLineForGui ('12:00:00 ' + $clearMetricLine) $false) $null
  Check-Equal ('GUI: 클리어 감시 계측 [진단] 줄 숨김(커스텀 창) - {0}' -f $clearMetricLine) (Convert-WorkerLogLineForGui ('12:00:00 ' + $clearMetricLine) $true) $null
}
$clearProofDiagNodes = @(Get-WorkerLogArgumentNodes -FunctionName 'Wait-ForDungeonClearScreen' -Prefix '[진단] 클리어 대기 필드 증명 추적기 판독')
Check-Equal '워커: 클리어 감시 첫 확정 [진단] 판독 줄 1곳' $clearProofDiagNodes.Count 1
if ($clearProofDiagNodes.Count -eq 1) {
  $clearProofDiagLine = Expand-WorkerStringSample -Node $clearProofDiagNodes[0] -Values @{ proofFirstText = '[주간목표]모험가'; clearTrackerText = '[주간목표]모험가의길' }
  Check-Equal ('GUI: 클리어 감시 첫 확정 [진단] 판독 줄 숨김 - {0}' -f $clearProofDiagLine) (Convert-WorkerLogLineForGui ('12:00:00 ' + $clearProofDiagLine) $false) $null
}

# 2026-12-27 본체로 넘어온 뒤의 창 확인 줄: 사용자가 할 일이 없는 줄이라 창에서 숨고 로그 파일에만 남습니다. 창을 옮긴 때의 '게임 창 정렬' 줄은 따로 남아 창에도 보입니다 (위 W4)
$handoverFitFormats = @($workerAst.FindAll({ param($node)
      ($node -is [System.Management.Automation.Language.BinaryExpressionAst]) -and ($node.Operator -eq [System.Management.Automation.Language.TokenKind]::Format) -and
      ($node.Left -is [System.Management.Automation.Language.StringConstantExpressionAst]) -and ([string]$node.Left.Value).StartsWith('[진단] 본체로 넘어온 뒤 창 확인: ') }, $true))
Check-Equal "워커: '[진단] 본체로 넘어온 뒤 창 확인: ' -f 식 1곳 = Invoke-WindowFitAfterHandover" ((@($handoverFitFormats) | ForEach-Object { Get-WorkerOwnerFunctionName $_ }) -join ',') 'Invoke-WindowFitAfterHandover'
foreach ($handoverFitFormat in $handoverFitFormats) {
  $handoverFitLine = [string]$handoverFitFormat.Left.Value -f '1908x1015@(19,0)', '바뀐 때 0.4초', 1, '1788x1008@(19,0)', 2.0
  Check-Equal ('GUI: 본체로 넘어온 뒤의 창 확인 [진단] 줄 숨김 - {0}' -f $handoverFitLine) (Convert-WorkerLogLineForGui ('12:00:00 ' + $handoverFitLine) $false) $null
  Check-Equal ('GUI: 본체로 넘어온 뒤의 창 확인 [진단] 줄 숨김(커스텀 창) - {0}' -f $handoverFitLine) (Convert-WorkerLogLineForGui ('12:00:00 ' + $handoverFitLine) $true) $null
}

# 2026-11-28 분류기 C 호출부 단계 2(설계 v1.2 3절 · 구현 메모 결정 2 · 10 · 11 · 12): 복귀 루프 · 이어받기 선분기 · 재입장 대기의 위치 표본 미정 [진단] 줄도 창에서 숨고
#   로그 파일에만 남습니다. 자리마다 한 문장(Write-AbyssLocationUndecidedLine -Site <자리> -Tally <집계>)이라 그 호출의 자리 글을 워커 AST 에서 캡처하고(재입장 대기 것은
#   ${Context} 를 워커가 Wait-AbyssReentry 에 넘기는 -Context 문자열로 채움), 워커 원문 집계 · 글 만들기 함수(New · Step · Format)로 표본 줄을 만들어 봅니다.
#   자리 글은 구현 메모 결정 2 의 다섯 글이고(재입장 대기는 문맥을 넣어 같은 워커의 선분기 줄과 섞이지 않게 - 결정 10), 줄에 다른 시험이 세는 글이 들지 않아야 합니다
function Get-CommandParameterArgument {
  # 명령의 -Name 인자 노드 (없으면 $null · '-Name:값' 꼴이면 그 값)
  param($CommandAst, [string]$Name)
  $commandElements = @($CommandAst.CommandElements)
  for ($elementIndex = 1; $elementIndex -lt $commandElements.Count; $elementIndex++) {
    $commandElement = $commandElements[$elementIndex]
    if (($commandElement -is [System.Management.Automation.Language.CommandParameterAst]) -and ($commandElement.ParameterName -eq $Name)) {
      if ($null -ne $commandElement.Argument) { return $commandElement.Argument }
      if (($elementIndex + 1) -lt $commandElements.Count) { return $commandElements[$elementIndex + 1] }
      return $null
    }
  }
  return $null
}
$undecidedWriteCalls = @($workerAst.FindAll({ param($node)
      ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Write-AbyssLocationUndecidedLine') }, $true) | Sort-Object { $_.Extent.StartOffset })
$undecidedSiteRows = [string[]]@($undecidedWriteCalls | ForEach-Object {
    $undecidedSiteNode = Get-CommandParameterArgument -CommandAst $_ -Name 'Site'
    '{0}:{1}' -f (Get-WorkerOwnerFunctionName $_), $(if (($undecidedSiteNode -is [System.Management.Automation.Language.StringConstantExpressionAst]) -or
        ($undecidedSiteNode -is [System.Management.Automation.Language.ExpandableStringExpressionAst])) { [string]$undecidedSiteNode.Value } else { '(문자열 아님)' })
  })
[Array]::Sort($undecidedSiteRows, [StringComparer]::Ordinal)
Check-Equal '워커: 위치 표본 미정 [진단] 줄 쓰기 5곳의 함수 · 자리 글 = 복귀 루프 2(필드 확정 · 마감) · 이어받기 선분기 2(필드 확정 · 미결 마감) · 재입장 대기 1(문맥을 넣은 필드 확정) (구현 메모 결정 2 · 10)' `
  ($undecidedSiteRows -join ' | ') `
  'Invoke-AbyssHandoffStart:이어받기 시작 미결 마감까지 | Invoke-AbyssHandoffStart:이어받기 시작 필드 확정까지 | Return-ToAbyssSelection:복귀 루프 마감까지 | Return-ToAbyssSelection:복귀 루프 필드 확정까지 | Wait-AbyssReentry:재입장 대기(${Context}) 필드 확정까지'
$undecidedLineAsts = @(@('New-AbyssLocationUndecidedTally', 'Step-AbyssLocationUndecidedTally', 'Format-AbyssLocationUndecidedLine') | ForEach-Object {
    $undecidedFunctionName = $_
    $workerAst.Find({ param($node) ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and ($node.Name -eq $undecidedFunctionName) }, $true)
  } | Where-Object { $null -ne $_ })
Check-Equal '워커: [진단] 미정 줄의 집계 · 글 만들기 함수 셋(New · Step · Format) 있음 - 표본 줄을 워커 원문으로 만듦' $undecidedLineAsts.Count 3
if ($undecidedLineAsts.Count -eq 3) {
  foreach ($undecidedLineAst in $undecidedLineAsts) { Invoke-Expression ([string]$undecidedLineAst.Extent.Text) }
  # 표본 집계 - 미정 셋(조각 · 빈 판독 · 시계)을 워커 원문 걸음으로 더함. 판독문은 진리표 자료 location_corpus.json 의 글자 그대로(T003 · T045)
  $undecidedTally = New-AbyssLocationUndecidedTally
  foreach ($undecidedSample in @(
      [pscustomobject]@{ State = 'hud-undecided'; Reason = 'fragment'; Text = '01029뮈스트十수허상의경박자클리어부활6회이내로클i' },
      [pscustomobject]@{ State = 'hud-undecided'; Reason = 'empty'; Text = '' },
      [pscustomobject]@{ State = 'hud-undecided'; Reason = 'timer'; Text = ',兮10:33뮈스트十' })) {
    $undecidedTally = Step-AbyssLocationUndecidedTally -Tally $undecidedTally -Sample $undecidedSample
  }
  # 재입장 대기 자리의 문맥 표본 = 워커가 Wait-AbyssReentry 에 넘기는 -Context 문자열(실제로 찍힐 자리 글)
  $undecidedContexts = @($workerAst.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Wait-AbyssReentry') }, $true) |
      ForEach-Object { Get-CommandParameterArgument -CommandAst $_ -Name 'Context' } | Where-Object { $_ -is [System.Management.Automation.Language.StringConstantExpressionAst] } |
      ForEach-Object { [string]$_.Value } | Sort-Object -Unique)
  # 다른 시험이 세는 글(구현 메모 결정 2) - 이 줄이 그 글을 담으면 그 시험들의 줄 수 · 개수 단언이 어긋납니다
  $undecidedForbidden = @('선택 화면 복귀 확인', '출처 없음', '복귀 대기 시간 안에 화면 복귀를 확인하지 못', '던전 밖(HUD)', '복귀 중 아는 창을 눌러', '입장 계측', '이어받기 시작 계측', '(start-unknown)', '(release)')
  foreach ($undecidedCall in $undecidedWriteCalls) {
    $undecidedSiteNode = Get-CommandParameterArgument -CommandAst $undecidedCall -Name 'Site'
    $undecidedSiteFills = @(if ($undecidedSiteNode -is [System.Management.Automation.Language.ExpandableStringExpressionAst]) { foreach ($undecidedContext in $undecidedContexts) { @{ Context = $undecidedContext } } } else { @{} })
    if ($undecidedSiteFills.Count -eq 0) { Check-Equal ('워커 [진단] 미정 줄({0}): 자리 글을 채울 문맥 표본(Wait-AbyssReentry -Context 문자열)이 있음' -f (Get-WorkerOwnerFunctionName $undecidedCall)) $false $true }
    foreach ($undecidedSiteFill in $undecidedSiteFills) {
      $undecidedSiteText = Expand-WorkerStringSample -Node $undecidedSiteNode -Values $undecidedSiteFill
      if ($null -eq $undecidedSiteText) {
        Check-Equal ('워커 [진단] 미정 줄: 자리 글을 표본 값으로 채울 수 없는 자리 (줄 {0})' -f $undecidedCall.Extent.StartLineNumber) $false $true
        continue
      }
      $undecidedLine = [string](Format-AbyssLocationUndecidedLine -Site $undecidedSiteText -Tally $undecidedTally)
      $undecidedForbiddenHits = @($undecidedForbidden | Where-Object { $undecidedLine.Contains($_) })
      Check-Equal ('GUI: 위치 표본 미정 [진단] 줄 숨김(시각 접두 · 커스텀 창 · 접두 없음) · 다른 시험이 세는 글 0 - {0}' -f $undecidedLine) `
        ('{0} | {1} | {2} | {3} | {4}' -f $undecidedLine.StartsWith('[진단] '), ($null -eq (Convert-WorkerLogLineForGui ('12:00:00 ' + $undecidedLine) $false)),
          ($null -eq (Convert-WorkerLogLineForGui ('12:00:00 ' + $undecidedLine) $true)), ($null -eq (Convert-WorkerLogLineForGui $undecidedLine $false)),
          $(if ($undecidedForbiddenHits.Count -eq 0) { '없음' } else { $undecidedForbiddenHits -join ',' })) `
        'True | True | True | True | 없음'
    }
  }
}

# 2026-11-28 분류기 C 호출부 단계 4(설계 v1.2 2절 '본류 시작' 행 · 3절): 본류 시작(Role none)의 첫 표본이 미정이라 재판독이 돌 때 남기는 [진단] 한 줄도 창에서 숨고
#   로그 파일에만 남습니다. 본류 시작은 워커 최상위 try 안(함수 밖 - 소속 '(최상위)')이라 함수 이름으로 찾는 Get-WorkerLogArgumentNodes 로는 찾지 못합니다 - Write-RunLog 첫 인자를
#   워커 전체에서 직접 찾고 소속이 '(최상위)' 1곳인지 봅니다. 머리('[진단]')가 아니라 본문 조각으로 찾아, 머리가 다른 태그로 바뀌면 이 줄을 찾은 채 아래 숨김 행이 FAIL 합니다.
#   표본 줄: 첫 표본 사유는 분류 함수의 미정 사유 셋(빈 판독 · 조각 · 시계 - 단계 2 표본과 같은 값), 재판독 State 목록 글 · 고른 갈래 글은 워커 최상위의 두 대입문 원문을
#   표본 입력(재판독 State 목록 · 고른 갈래 'inside' · 'field' · '')으로 실행해 만듭니다 - 갈래 글을 손으로 적으면 그 글이 다른 시험이 세는 글을 담게 바뀌어도 못 봅니다
$MAIN_REREAD_DIAG_FRAGMENT = '위치 표본 재판독(본류 시작)'
$mainRereadLogArgs = @($workerAst.FindAll({ param($node)
      ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Write-RunLog') -and ($node.CommandElements.Count -ge 2) -and
      (($node.CommandElements[1] -is [System.Management.Automation.Language.StringConstantExpressionAst]) -or
       ($node.CommandElements[1] -is [System.Management.Automation.Language.ExpandableStringExpressionAst])) -and
      ([string]$node.CommandElements[1].Value).Contains($MAIN_REREAD_DIAG_FRAGMENT) }, $true) | ForEach-Object { $_.CommandElements[1] })
Check-Equal "워커: 본류 시작 재판독 [진단] 줄(본문 조각 '위치 표본 재판독(본류 시작)') 쓰기 = 최상위(함수 밖) Write-RunLog 첫 인자 1곳" `
  ((@($mainRereadLogArgs) | ForEach-Object { Get-WorkerOwnerFunctionName $_ }) -join ',') '(최상위)'
# 갈래 글 · State 목록 글을 만드는 워커 대입문 - 함수 밖 1곳씩이고 오른쪽에 명령이 없어(식만) 원문을 그대로 실행해도 부작용이 없습니다
$MAIN_REREAD_FORMAT_VARIABLES = @('startRereadStatesText', 'startRereadChoiceLabel')
$mainRereadFormatAssigns = @{}
foreach ($mainRereadFormatName in $MAIN_REREAD_FORMAT_VARIABLES) {
  $mainRereadFormatAssigns[$mainRereadFormatName] = @($workerAst.FindAll({ param($node)
        ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left -is [System.Management.Automation.Language.VariableExpressionAst]) -and
        ([string]$node.Left.VariablePath.UserPath -eq $mainRereadFormatName) -and ((Get-WorkerOwnerFunctionName $node) -eq '(최상위)') }, $true))
}
$mainRereadAssignRows = foreach ($mainRereadFormatName in $MAIN_REREAD_FORMAT_VARIABLES) {
  $mainRereadAssignList = @($mainRereadFormatAssigns[$mainRereadFormatName])
  $mainRereadAssignCommands = @($mainRereadAssignList | ForEach-Object { $_.Right.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] }, $true) }).Count
  '{0} {1}곳 · 명령 {2}' -f $mainRereadFormatName, $mainRereadAssignList.Count, $mainRereadAssignCommands
}
Check-Equal '워커: 본류 시작 재판독 [진단] 줄의 State 목록 글 · 고른 갈래 글 대입 = 최상위 1곳씩 · 오른쪽 명령 0 (그 원문을 표본 입력으로 실행해 줄을 만듦)' `
  (@($mainRereadAssignRows) -join ' / ') ((@($MAIN_REREAD_FORMAT_VARIABLES) | ForEach-Object { '{0} 1곳 · 명령 0' -f $_ }) -join ' / ')
# 표본 입력 - 첫 표본 사유(분류 함수의 미정 사유 셋) · 재판독 State 목록(분류 함수의 State 다섯이 모두 한 번은 듦) · 고른 갈래(워커 고리의 값 셋: 던전 안 · 필드 · 결정 표본 없음)
$mainRereadCases = @(
  @{ Reason = 'fragment'; States = @('inside'); Choice = 'inside' },
  @{ Reason = 'empty'; States = @('no-hud', 'field-candidate'); Choice = 'field' },
  @{ Reason = 'timer'; States = @('hud-undecided', 'invalid'); Choice = '' }
)
# 표본 채움 이름 = 줄의 값 자리 이름 (남는 채움 = 줄에서 빠진 자리 · 모자란 채움은 아래 '표본 줄을 만들 수 없음' 행이 잡음)
$MAIN_REREAD_FILL_NAMES = @('startFirstReason', 'startRereadStatesText', 'startRereadChoiceLabel')
$mainRereadSlotNames = @(if ($mainRereadLogArgs.Count -eq 1) { Get-WorkerStringSlotNames $mainRereadLogArgs[0] | Sort-Object -Unique })
Check-Equal '워커: 본류 시작 재판독 [진단] 줄의 값 자리 = 표본 채움 이름(첫 표본 사유 · 재판독 State 목록 글 · 고른 갈래 글)' `
  ($mainRereadSlotNames -join ',') (@($MAIN_REREAD_FILL_NAMES | Sort-Object -Unique) -join ',')
# 다른 시험이 세는 글 - 단계 2 미정 줄의 목록에 본류 시작 줄 셈(필드 갈래 '필드 상태 감지' · '재판독에서 던전 안')과 미정 줄 머리 · [완료] 를 더함
$mainRereadForbidden = @('선택 화면 복귀 확인', '출처 없음', '복귀 대기 시간 안에 화면 복귀를 확인하지 못', '던전 밖(HUD)', '복귀 중 아는 창을 눌러', '입장 계측', '이어받기 시작 계측', '(start-unknown)', '(release)',
  '필드 상태 감지', '재판독에서 던전 안', '위치 표본 미정 - ', '[완료]')
$mainRereadReady = ($mainRereadLogArgs.Count -eq 1) -and (@($MAIN_REREAD_FORMAT_VARIABLES | Where-Object { @($mainRereadFormatAssigns[$_]).Count -ne 1 }).Count -eq 0)
$mainRereadLabels = New-Object System.Collections.Generic.List[string]
# 고른 갈래 → 줄 끝 갈래 글(설계 3절 줄 꼴의 마지막 '→ ' 뒤)의 뜻 - 워커 원문과 독립으로 고정합니다(구현 리뷰 2/2 P2: 아래 '갈래마다 다른 글' 행은 글이 셋인지만 봐서 'inside' ·
#   'field' 의 표시 글을 서로 바꿔도 통과했습니다). Must = 들어 있어야 할 말 · MustNot = 들어 있으면 안 되는 말(설계 3절의 줄 끝은 '고른 갈래' 라 결정 표본 없음도 지금 결론인
#   필드 갈래를 말함 - Must '필드' · '결정 표본 없음'. 반대 갈래를 가리키는 구('던전 안' · '던전 갈래' / '필드' · '밖')와 부정('아님')은 품지 않음 - 뜻을 뒤집은 '필드 아님 - 던전
#   갈래' 를 잡고, 낱말 '던전' 하나를 막아 맞는 글까지 막지는 않음)
$MAIN_REREAD_CHOICE_MEANINGS = @(
  @{ Choice = 'inside'; Must = @('던전 안'); MustNot = @('필드', '결정 표본 없음', '아님', '밖') },
  @{ Choice = 'field'; Must = @('필드'); MustNot = @('던전 안', '던전 갈래', '결정 표본 없음', '아님') },
  @{ Choice = ''; Must = @('필드', '결정 표본 없음'); MustNot = @('던전 안', '던전 갈래', '아님') })
function Get-MainRereadChoiceMeaningProblem {
  # 줄 끝 갈래 글이 고른 갈래(-Choice - 'inside' · 'field' · '' = 결정 표본 없음)의 뜻과 맞으면 빈 글, 아니면 문제 글
  param([string]$Line, [string]$Choice)
  $meaning = @($MAIN_REREAD_CHOICE_MEANINGS | Where-Object { [string]$_.Choice -ceq $Choice })
  if ($meaning.Count -ne 1) { return ("고른 갈래 '{0}' 의 뜻 표가 {1}개" -f $Choice, $meaning.Count) }
  $arrowAt = $Line.LastIndexOf('→ ', [StringComparison]::Ordinal)
  if ($arrowAt -lt 0) { return ("줄에 '→ ' 없음 - {0}" -f $Line) }
  $tail = $Line.Substring($arrowAt + 2)
  $missing = @($meaning[0].Must | Where-Object { -not $tail.Contains($_) })
  $forbidden = @($meaning[0].MustNot | Where-Object { $tail.Contains($_) })
  if (($missing.Count -eq 0) -and ($forbidden.Count -eq 0)) { return '' }
  return ("끝 갈래 글 '{0}' - 빠진 말 [{1}] · 없어야 할 말 [{2}]" -f $tail, ($missing -join ','), ($forbidden -join ','))
}
function Get-MainRereadDiagShapeProblem {
  # 줄의 짜임(설계 3절 '… - 첫 표본 미정(<사유>) · 재판독 <State 들> → <고른 갈래>')을 워커 원문과 독립으로 봅니다 - 화살표 '→' 하나 · State 자리('· 재판독 ' 뒤 ~ ' → ' 앞 =
  #   표본 State 들을 ' · ' 로 이은 글) · 그 바로 앞이 '첫 표본 미정(<사유>) ' · 끝 갈래 글의 뜻. 맞으면 빈 글 (빈틈 찾기 2026-11-29: 화살표를 하나 더 끼우기 · State 목록을 마지막
  #   하나로 줄이기는 원문 대입문을 실행해 만든 표본 줄과 함께 바뀌어 숨김 행이 통과했음. 사유는 위치까지 봄 - 독립 검토)
  param([string]$Line, [string]$Reason, [string[]]$States, [string]$Choice)
  $arrowCount = $Line.Length - $Line.Replace('→', '').Length
  if ($arrowCount -ne 1) { return ("화살표 '→' {0}개(1개여야 함) - {1}" -f $arrowCount, $Line) }
  $statesMark = '· 재판독 '
  $statesAt = $Line.IndexOf($statesMark, [StringComparison]::Ordinal)
  $arrowAt = $Line.IndexOf(' → ', [StringComparison]::Ordinal)
  if (($statesAt -lt 0) -or ($arrowAt -lt ($statesAt + $statesMark.Length))) { return ("State 자리('{0}' ~ ' → ')를 찾지 못함 - {1}" -f $statesMark, $Line) }
  $reasonPart = '첫 표본 미정(' + $Reason + ') '
  if (-not $Line.Substring(0, $statesAt).EndsWith($reasonPart, [StringComparison]::Ordinal)) { return ("첫 표본 사유 자리 '{0}' 가 State 자리 바로 앞에 없음 - {1}" -f $reasonPart.TrimEnd(), $Line) }
  $statesText = $Line.Substring($statesAt + $statesMark.Length, $arrowAt - ($statesAt + $statesMark.Length))
  $statesWant = (@($States) -join ' · ')
  if ($statesText -cne $statesWant) { return ("State 자리 '{0}' - 표본 State 들 '{1}' 와 다름" -f $statesText, $statesWant) }
  return (Get-MainRereadChoiceMeaningProblem -Line $Line -Choice $Choice)
}
$mainRereadMeanings = New-Object System.Collections.Generic.List[string]
foreach ($mainRereadCase in $mainRereadCases) {
  $mainRereadLine = $null
  if ($mainRereadReady) {
    try {
      # 워커 고리의 두 변수를 표본 입력으로 두고 두 대입문 원문을 이 범위에서 실행합니다(점소싱과 같은 범위 - 대입이 이 범위의 변수에 남음)
      $startRereadStates = @($mainRereadCase.States)
      $startRereadChoice = [string]$mainRereadCase.Choice
      foreach ($mainRereadFormatName in $MAIN_REREAD_FORMAT_VARIABLES) { Invoke-Expression ([string]$mainRereadFormatAssigns[$mainRereadFormatName][0].Extent.Text) }
      $mainRereadLabels.Add([string]$startRereadChoiceLabel)
      $mainRereadLine = Expand-WorkerStringSample -Node $mainRereadLogArgs[0] -Values @{
        startFirstReason = [string]$mainRereadCase.Reason; startRereadStatesText = [string]$startRereadStatesText; startRereadChoiceLabel = [string]$startRereadChoiceLabel }
    } catch { $mainRereadLine = $null }
  }
  if ($null -eq $mainRereadLine) {
    Check-Equal ("워커 [진단] 본류 시작 재판독 줄: 표본 줄을 만들 수 없음(고른 갈래 '{0}' - 줄 · 대입문이 없거나 채울 수 없는 자리)" -f $mainRereadCase.Choice) $false $true
    continue
  }
  $mainRereadMeaningProblem = Get-MainRereadDiagShapeProblem -Line $mainRereadLine -Reason ([string]$mainRereadCase.Reason) -States @($mainRereadCase.States) -Choice ([string]$mainRereadCase.Choice)
  $mainRereadMeanings.Add(('{0}: {1}' -f $(if ($mainRereadCase.Choice) { $mainRereadCase.Choice } else { '(빈 선택)' }), $(if ($mainRereadMeaningProblem) { $mainRereadMeaningProblem } else { '맞음' })))
  $mainRereadHits = @($mainRereadForbidden | Where-Object { $mainRereadLine.Contains($_) })
  Check-Equal ('GUI: 본류 시작 재판독 [진단] 줄 숨김(시각 접두 · 커스텀 창 · 접두 없음) · 다른 시험이 세는 글 0 - {0}' -f $mainRereadLine) `
    ('{0} | {1} | {2} | {3} | {4}' -f $mainRereadLine.StartsWith('[진단] '), ($null -eq (Convert-WorkerLogLineForGui ('12:00:00 ' + $mainRereadLine) $false)),
      ($null -eq (Convert-WorkerLogLineForGui ('12:00:00 ' + $mainRereadLine) $true)), ($null -eq (Convert-WorkerLogLineForGui $mainRereadLine $false)),
      $(if ($mainRereadHits.Count -eq 0) { '없음' } else { $mainRereadHits -join ',' })) `
    'True | True | True | True | 없음'
}
Check-Equal "워커: 본류 시작 재판독 고른 갈래 글 = 표본 갈래 셋('inside' · 'field' · '')마다 다른 글 (표본 입력이 워커 고리의 갈래 값과 맞음 - 안 맞으면 모두 같은 기본 글)" `
  (@($mainRereadLabels | Sort-Object -Unique).Count) 3
Check-Equal "워커: 본류 시작 재판독 [진단] 줄 짜임(화살표 하나 · 사유 · State 자리) · 끝 갈래 글의 뜻 - 'inside' → 던전 안 · 'field' → 필드(결정 표본 없음 아님) · 빈 선택 → 결정 표본 없음 (워커 원문과 독립)" `
  (@($mainRereadMeanings) -join ' · ') 'inside: 맞음 · field: 맞음 · (빈 선택): 맞음'
Check-Equal 'GUI: 진단 아닌 끝 괄호는 보존 (사용자 안내 문구)' `
  (Convert-WorkerLogLineForGui '15:00:00 [완료] 채집 1사이클 완료 - 나무 베기 / 굵은 나무 10개 (이번 사이클은 회차로 세지 않음)' $false) `
  '15:00:00 [완료] 채집 1사이클 완료 - 나무 베기 / 굵은 나무 10개 (이번 사이클은 회차로 세지 않음)'
Check-Equal 'GUI: 커스텀 완료는 위치 포함 한 줄' `
  ($guiRaw.Contains('Add-GuiLog "[커스텀] $($finishedContext.Position) 항목 완료"')) $true
Check-Equal 'GUI: 커스텀 복구 시작 문구 통일' `
  ([regex]::Matches($guiRaw, [regex]::Escape("Add-GuiLog '[커스텀] 이전 완료 항목의 마무리를 복구합니다.'")).Count) 2
Check-Equal 'GUI: 커스텀 복구 완료 문구 통일' `
  ($guiRaw.Contains("Add-GuiLog '[커스텀] 마무리 복구 완료 - 다음 항목으로 진행합니다.'")) $true
exit $fails
