# 어비스 파티 준비 패널·파티원 화면 서명 진리표 (⑥a 판정 핫픽스 - 2026-09-26 설계 합의 8절 ①, 실기 -1 + 09-21 실측)
#
# 배경: v2.1.12 보상 화면 3버튼 서명 교체 뒤 파티원 보상 화면('[ESC] 나가기' + '파티장 선택 대기' 2버튼)을 아무 판정도 알아보지 못해
# 옛 파티원 사이클이 매 판 코드 1 이었고(설계 0.3), 파티 준비 패널은 카드 영역이 '…허상의정박지/입문' 으로 읽혀 선택 화면으로 오판됐다
# (실기 -1 2/4 준비 패널 29/29 + 09-21 4/4 6/6). 패널 밖을 누르면 패널이 접혀 '나가기 / 입장 대기 중' 이 남는데, 그 '나가기' 는 던전 퇴장이다.
# 여기서 고정하는 계약:
#   ① 순수 판정 진리표 (판독문 = 오프라인 판독문표의 실측 문자열 그대로 - 캡처 없이도 항상 실행)
#      준비 패널 '완료되면'+'바로입장' / 버튼 상태 ready-available·ready-done·none / 파티원 보상 '나가기'+'파티장'+'선택' /
#      접힌 준비 패널 '나가기'+'대기중' ('대기' 단독 금지) / 권장 인원 팝업 '취소'+'도전하' ('도' 탈락 프레임은 거짓)
#      하단 서명 넷(3버튼·파티원 보상·접힌 패널·팝업)은 실측 판독문 전부에서 동시에 둘 이상 참이 되지 않는다
#   ② 캡처 재생 (보존 캡처·OCR 엔진이 없으면 SKIP): 운영 판독 함수를 그대로 써서
#      준비 패널 23프레임 → 패널 종류 ready · 선택 화면 거짓(고치기 전 판정은 참 = 오판 재현) · 알려진 화면 참 · 헬퍼 ready-panel 클릭 0
#      접힌 패널 10프레임 → entry-waiting · 헬퍼 클릭 0 / 파티원 보상 8프레임 → 헬퍼가 '나가기'@(515,654) 클릭
#      권장 인원 팝업 5프레임 → 알려진 화면 참 (등록 전 판정은 거짓 = 이벤트 정리 헛클릭 재현) / 기존 화면(3버튼·재매칭·선택 오버레이·
#      던전 안·필드·클리어 S) 판정 불변
#   ③ ⑥e (2026-09-30 설계 5.3): 파티원 분류(Resolve-AbyssMemberScreen)·보상 위 판별·재펼침 앵커·나가기 단어·퇴장 전이 표를 09-29 실기 1 프레임과
#      09-21 프레임으로 재생 - 퇴장 로딩·필드 도착·입장 로딩·던전 도착·컷신은 unknown, 던전 안 추적기 오독·입장 과도는 field(필드의 증거가 아님 - 2026-12-01
#      필드 표본 분류기 C 호출부 단계 5 부터 D · P 와 같은 꼴로 위치 표본을 넣어 미정이면 hud-undecided, 남은 오판만 field - 범주 기대는 2절의 프레임별 표),
#      재매칭은 HUD 가 보여도 matching. 전이 열 재생(가~자)은 '끊김 없이 관측된 퇴장 전이' 로만 'left' 가 나옴을 실제 판독문으로 확인하고,
#      선택 화면 오버레이 두 장에서 나가기 헬퍼는 'selection'(누르지 않음 - 워커가 연 화면인지는 복귀 루프의 출처가 판정)
#   ④ ③ 짝 찾기(2026-10 구현 단위 ③): 전 프레임에서 Find-AbyssRewardButtonPair 의 짝 판독문 = 하단 판독문(같은 영역·배율·엔진), 짝은 라벨 표
#      $pairExpect 와 한 키로 대조 - 3버튼 보상 7장(D2·L4+1·O00·D1·L2-pre 짝 둘 / L4 Retry 만 / G3 Other 만)과 1908 렌더 2장(창 DPI 96·144)은 라벨별 짝,
#      그 밖 전 범주는 짝 0(오탐 0). 갈래에는 서명 단언만 둡니다 - 선택 화면 오버레이 2장·네트워크 불안정 팝업 1장은 3버튼 서명 거짓,
#      1908 렌더 2장은 서명 참·패널 none (순수 진리표·화면 함수 계약은 tests\test_abyss_reward_pair_finder.ps1)
#   ⑤ ⑤b4 관측 0 전이 표 대조(구현 명세 ⑤b4 B-13 · 명세 리뷰 2 P3 - 3절): tests\test_abyss_party_leader.ps1 §10 이 OCR 없이 재생하는 관측 0 전이 표를
#      3-1 표와 따로 둔 manifest(재생 행 이름 · 묶음 · 첫 · 끝 프레임 · 정확한 줄 수)로 완전성 대조 - 누락 · 군더더기 · 차례 · 중복 · 줄 수 차이 FAIL (OCR · 보관 프레임 없이 늘 돎, 1절 뒤)
#      3-2 보관 프레임 → 원문 판독 → 표 값으로 대조 (하단 판독문 · 두 점 · S · 패널 종류 · HUD · 추적기 · 스윕 참 · 재입장 대기 ⑧ 분류 - 보관 프레임 · OCR 엔진이 없을 때만 SKIP)
#      ⑧ 분류는 2026-11-28 필드 표본 분류기 C 호출부 단계 2 부터 위치 표본(추적기 판독 바로 뒤 지역값 → Resolve-AbyssLocationSample)이 HUD 보임 미정이면 새 인자
#      -LocationUndecided 를 넘기는 꼴입니다. 3-1b 가 그 거울의 인자를 워커 재입장 대기 ⑧ 원문과 대조합니다(OCR · 보관 프레임 없이 늘 - 2절의 SKIP 앞)
#      파티원 분류의 거울(2절 Get-MemberSample)도 2026-12-01 분류기 C 호출부 단계 5 부터 같은 꼴(D 의 ④ 복사 줄 · ⑦ 앞 위치 표본 · -LocationUndecided)이고 3-1c 가 워커 D 원문과
#      대조합니다. 3-1b 는 그때부터 시험 파일의 3-2 블록 안만 셉니다(파일 전체를 세면 두 거울이 부딪침)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -eq "$Expected") { "OK   $Name" }
  else { "FAIL $Name (actual=$Actual expected=$Expected)"; $script:fails++ }
}

# ── 1. 순수 판정 진리표 ─────────────────────────────────────────────────────────
foreach ($name in @('Test-AbyssReadyPanelText', 'Test-AbyssMatchingPanelText', 'Get-AbyssReadyButtonState', 'Get-AbyssPartyEnterButtonState', 'Test-AbyssMemberRewardText',
    'Test-AbyssEntryWaitingText', 'Test-AbyssFewMembersPopupText', 'Test-AbyssRewardText')) {
  Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @($name)))
}
# abyssMenu 영역 (850,180,350,520) 배율 4 판독
$menuLeaderL1 = '박지/입문파티홍보패널100요동•X104,4385044화염술klülEl원이준비완료되면바로입장합니다.준비취소'   # 실기 -1 L1 (파티장 2/4, 필드 위)
$menuMemberM2 = '!t지/입문100부꼼/`97,8554,428사제파EI원이준비완료되면바로입장합LI다.준비완료'                    # 실기 -1 M2 (파티원, 보상 위 - '니'→'LI')
$menuMemberB1 = '25@5,268빙결술kl빙꿈•/`115,079@7,508빙결술人l표IE|원이준비완료되면바로입장합니다.준비완료'        # 09-21 B1 (4/4 파티원)
$menuMatching = '빻지/입문근든플레이어가모이면자동입장합니다.00:00'                                                  # 09-18 재매칭 패널
$menuOverlay = '4'                                                                                                  # 09-18 선택 화면 오버레이
$menuField = '추천주말에는兮1일6.법황청의특별수신중하게H4린[•目랫[CI人1간1[긴급의'                                   # 실기 -1 L6+1 필드
Check-Equal '준비 패널: 파티장 L1 → 참' (Test-AbyssReadyPanelText -Text $menuLeaderL1) $true
Check-Equal "준비 패널: 파티원 M2('입장합LI다' 깨짐) → 참" (Test-AbyssReadyPanelText -Text $menuMemberM2) $true
Check-Equal '준비 패널: 09-21 B1 → 참' (Test-AbyssReadyPanelText -Text $menuMemberB1) $true
Check-Equal '준비 패널: 재매칭 패널 → 거짓 (두 패널 상호 배타)' (Test-AbyssReadyPanelText -Text $menuMatching) $false
Check-Equal '재매칭 패널: 준비 패널 판독 → 거짓 (상호 배타 반대 방향)' ((@($menuLeaderL1, $menuMemberM2) | ForEach-Object { Test-AbyssMatchingPanelText -Text $_ }) -join '/') 'False/False'
Check-Equal '준비 패널: 선택 화면 오버레이·필드·빈 판독 → 거짓' ((@($menuOverlay, $menuField, '', $null) | ForEach-Object { Test-AbyssReadyPanelText -Text $_ }) -join '/') 'False/False/False/False'
Check-Equal "준비 패널: '완료되면' 만 / '바로입장' 만 → 거짓 (두 조각 요구)" ((@('준비완료되면', '바로입장합니다') | ForEach-Object { Test-AbyssReadyPanelText -Text $_ }) -join '/') 'False/False'
# partyEnterButton (900,630,260,48) 배율 4 판독
Check-Equal "버튼: '준비완료'(파티원 17/17) → ready-available" (Get-AbyssReadyButtonState -Text '준비완료') 'ready-available'
Check-Equal "버튼: '준비취소'(파티장·누른 뒤 12/12) → ready-done (누르면 준비가 풀림 - 클릭 금지)" (Get-AbyssReadyButtonState -Text '준비취소') 'ready-done'
Check-Equal "버튼: '준비 완료 취소' 같이 둘 다 → ready-done ('취소' 가 이김)" (Get-AbyssReadyButtonState -Text '준비완료취소') 'ready-done'
Check-Equal "버튼: 상세 'space입장하기'·재매칭 '피어가모이면자동입장합니다.'·'(표가'(B3')·'' → none" ((@('space입장하기', '피어가모이면자동입장합니다.', '(표가', '') | ForEach-Object { Get-AbyssReadyButtonState -Text $_ }) -join '/') 'none/none/none/none'
Check-Equal "버튼: '완료' 만('협동미션완료') → none ('준비' 조각 요구 - 2026-08-01 전수 점검)" (Get-AbyssReadyButtonState -Text '협동미션완료') 'none'
# 파티장 첫 입장 버튼 (같은 영역 - 설계 4.1 C-F7, 배선은 첫 입장 루프 Invoke-AbyssPartyEnterClick - 행은 test_abyss_party_leader §7e WA-E): 순서 고정 ①준비+취소 → ready-done ②준비+완료 → ready-available ③그 외 취소 → cancel ④입장하기·장하기 → enter ⑤ none
Check-Equal "첫 입장 버튼: 상세 'space입장하기'(E2x)·'입장하기'(E3x) → enter / '입장취소'(07-17 실사고) → cancel / '' → none" ((@('space입장하기', '입장하기', '입장취소', '') | ForEach-Object { Get-AbyssPartyEnterButtonState -Text $_ }) -join '/') 'enter/enter/cancel/none'
Check-Equal "첫 입장 버튼: 패널 버튼 '준비취소' → ready-done (cancel 아님 - 순서 ①) / '준비완료' → ready-available / '장하기' 깨짐 → enter" ((@('준비취소', '준비완료', '장하기') | ForEach-Object { Get-AbyssPartyEnterButtonState -Text $_ }) -join '/') 'ready-done/ready-available/enter'
Check-Equal "첫 입장 버튼: '입장하기'+'취소' 가 함께 → cancel (취소가 이김 - 이미 누른 입장을 다시 누르지 않음)" (Get-AbyssPartyEnterButtonState -Text '입장하기취소') 'cancel'
# clearAndExitText (430,570,420,125) 배율 3 판독
$bottom = [ordered]@{
  member   = '아이템을누르면상세정보를수있습니다나가기파티장선택대기'             # A1·A2·F3·M5·M5r
  entry    = '아이템을누르면상세정보를수있습니다나가기입장대기중'               # L5f·M3 계열
  entryCur = '아이템을누르면상세정보를수있습니다나가기자대기중'                 # M4-pre (커서가 '입장' 을 가림)
  popup    = '㉬취소Space도전하기'                                             # G4·G5·L2
  popupL5  = '(3이취소Space도전하기'                                           # L5
  popupOut = '아이템을누르면상세저曰曇한수있습니다3다취소나가기도전하기'       # L5+1 (소멸 중)
  popupDrop = '㉬취소Space전하기'                                              # L2+1 ('도' 탈락)
  reward3  = '아이템을누르면상세정보를수있습니다나가기Space다세하기다른던전가기' # L4+1·D2 계열
  reward3b = '나가기아이템을누르면상세정보를수있습니다Space다세하기던전가기'   # L4 ('다른' 탈락 첫 프레임)
  readyB1  = '아이템을누르면상세정보를7Space나가기'                           # B1 (보상 위 준비 패널)
  readyM5x = '아이템을누르면상세정보를긴나가기모든Space'                      # M5-1 (패널 소멸 혼합 1초)
  readyD1b = '아이템을누르면상세정보를모든나가기'                              # D1b
  prompt   = '화면을터치해주세요'                                              # S4
  field    = '골든리트년1'                                                     # L1'
  # ⑥e 설계 5.3: 09-29 실기 1 판독문 7종 (서명 조각 '나가기'·'대기'·'확인' 이 든 새 변형 - 한 판독이 둘 이상의 서명에 걸리지 않아야 알려진 화면·분류가 성립)
  ready29x  = '아이템을누르면상세정보를모든Space나가기'                          # 0929-211944·211945 (보상 위 준비 패널, 패널 밖 '나가기'@492)
  ready29y  = '아이템을누르면상세정보를나가기모든Space(0'                        # 0929-212032
  entry29   = '아이템을누르면상세정보를를수있습니다나가기입장대기중'             # 0929-212005·212937 ('를' 이 끼는 접힌 패널)
  member29  = '아이템을누르면상세정보를를수있습니다나가기파티장선택대기'         # 0929-212401·211928·212031
  entryCur29a = '아이템을누르면상세정보를수있습니다나가기입장대가축'           # 0929-211946 (커서가 가린 접힘 - 서명 거짓)
  entryCur29b = '아이템을누르면상세정보를수있습니다나가기입장[중'               # 0929-212938 (커서가 가린 접힘 - 서명 거짓)
  itemPopup29 = '아이템을누르면상)`引정보를수있습니다Space확인'                  # 0929-211927 (아이템 확인 팝업 - 서명 거짓)
}
Check-Equal '파티원 보상: 실측 판독 → 참' (Test-AbyssMemberRewardText -Text $bottom.member) $true
Check-Equal '파티원 보상: 3버튼·접힌 패널·준비 패널(B1·M5-1)·팝업·S·필드 → 전부 거짓' ((@('reward3', 'entry', 'readyB1', 'readyM5x', 'popup', 'prompt', 'field') | ForEach-Object { Test-AbyssMemberRewardText -Text $bottom[$_] }) -join ',') 'False,False,False,False,False,False,False'
Check-Equal "파티원 보상: '나가기'+'파티장' 만('선택' 없음) → 거짓 (세 조각 요구)" (Test-AbyssMemberRewardText -Text '나가기파티장') $false
Check-Equal '3버튼 보상: 파티원 보상 판독 → 거짓 (옛 파티원 사이클이 매 판 코드 1 이던 원인 - 0.3)' (Test-AbyssRewardText -Text $bottom.member) $false
Check-Equal '접힌 패널: L5f·M3 → 참 / 커서 가림 M4-pre → 참' ((@($bottom.entry, $bottom.entryCur) | ForEach-Object { Test-AbyssEntryWaitingText -Text $_ }) -join '/') 'True/True'
Check-Equal "접힌 패널: 파티원 보상('…선택대기' - '대기' 는 있지만 '대기중' 없음) → 거짓 ('대기' 단독 금지)" (Test-AbyssEntryWaitingText -Text $bottom.member) $false
Check-Equal "접힌 패널: '입장대기중' 만('나가기' 없음) → 거짓 (두 조각 요구)" (Test-AbyssEntryWaitingText -Text '입장대기중') $false
Check-Equal '접힌 패널: 3버튼·준비 패널·팝업(소멸 중 포함)·S·빈 판독 → 전부 거짓' ((@('reward3', 'readyB1', 'readyD1b', 'popup', 'popupOut', 'prompt') | ForEach-Object { Test-AbyssEntryWaitingText -Text $bottom[$_] }) -join ',') 'False,False,False,False,False,False'
Check-Equal '권장 인원 팝업: G4·L5·소멸 중 L5+1 → 참' ((@($bottom.popup, $bottom.popupL5, $bottom.popupOut) | ForEach-Object { Test-AbyssFewMembersPopupText -Text $_ }) -join '/') 'True/True/True'
Check-Equal "권장 인원 팝업: '도' 탈락 전환 프레임(L2+1) → 거짓 (다음 판독에 맡김)" (Test-AbyssFewMembersPopupText -Text $bottom.popupDrop) $false
Check-Equal '권장 인원 팝업: 3버튼·파티원 보상·접힌 패널·S·빈 판독 → 전부 거짓' ((@('reward3', 'member', 'entry', 'prompt') | ForEach-Object { Test-AbyssFewMembersPopupText -Text $bottom[$_] }) -join ',') 'False,False,False,False'
#    1-x. 하단 서명 넷의 상호 배타: 실측 판독문 전부에서 동시에 둘 이상 참이 아님 (알려진 화면 등록이 한 판독으로 넷을 함께 보는 전제)
$multiHits = @()
foreach ($key in $bottom.Keys) {
  $hits = @((Test-AbyssRewardText -Text $bottom[$key]), (Test-AbyssMemberRewardText -Text $bottom[$key]), (Test-AbyssEntryWaitingText -Text $bottom[$key]), (Test-AbyssFewMembersPopupText -Text $bottom[$key])) | Where-Object { $_ }
  if (@($hits).Count -gt 1) { $multiHits += $key }
}
Check-Equal "하단 서명 넷 상호 배타 (실측 판독문 $($bottom.Count)종 - 09-29 7종 포함)" ($multiHits -join ',') ''

# ── 3-1. ⑤b4 관측 0 전이 표 · manifest 대조 (구현 명세 ⑤b4 3.4 끝 행 · B-13 · 명세 리뷰 2 P3 - OCR · 보관 프레임 없이 늘 돎: 2절의 SKIP 앞) ─────────
# tests\test_abyss_party_leader.ps1 §10 의 관측 0 전이 표와 그 manifest(재생 행 이름 · 프레임 묶음 · 첫 · 끝 프레임 · 정확한 F 줄 수 - 표와 따로 둔 글자)를 ④ 소스에서 AST 로
# 그대로 읽어(사본 없음) 표의 완전성을 봅니다 - 묶음 누락 · 군더더기 · 행 이름 → 묶음 · 묶음마다 줄 수 · 첫 · 끝 프레임 · 묶음 안 시각 차례(중복 · 역순) · 묶음 덩어리 차례(끼어든 줄) ·
# F 줄 합. ④ 의 'RP 완전성(manifest)' 과 같은 대조를 따로 짠 코드입니다. 이 절은 건너뛰지 않습니다 - 보관 프레임 · OCR 엔진이 없을 때 건너뛰는 것은 2절과 3-2(보관 프레임 →
# 원문 판독 → 표 값)뿐입니다
$replayTableColumns = 'F,set,time,file,bottom,retry,other,prompt,panel,hud,quest,sweep,class'
$leaderTestPath = Join-Path $PSScriptRoot 'test_abyss_party_leader.ps1'
$leaderParseErrors = $null
$leaderAst = [System.Management.Automation.Language.Parser]::ParseFile($leaderTestPath, [ref]$null, [ref]$leaderParseErrors)
function Get-LeaderHereString {
  # ④ 소스 최상위 대입 '$<이름> = @'…'@' 의 글자 (없으면 '')
  param([string]$Name)
  $hereAssign = $leaderAst.Find({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq ('$' + $Name)) }, $true)
  if (-not $hereAssign) { return '' }
  $hereConstant = $hereAssign.Right.Find({ param($node) $node -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true)
  if ($hereConstant) { return [string]$hereConstant.Value }
  return ''
}
$replayTableText = Get-LeaderHereString 'RETRY_REPLAY_TABLE'
$replayManifestText = Get-LeaderHereString 'RETRY_REPLAY_MANIFEST'
$replayTableHeader = ''
$replayTableRows = New-Object System.Collections.Generic.List[object]
$replayTableNames = New-Object System.Collections.Generic.List[string]
foreach ($replayTableLine in @($replayTableText -split "`r?`n")) {
  if ($replayTableLine -match "^[TUQ]`t") { $nameCells = $replayTableLine.Split("`t"); if ($nameCells.Count -ge 3) { $replayTableNames.Add(('{0}={1}' -f $nameCells[1], $nameCells[2])) }; continue }
  if (-not $replayTableLine.StartsWith("F`t")) { continue }
  $replayCells = $replayTableLine.Split("`t")
  if ($replayCells[1] -ceq 'set') { $replayTableHeader = $replayCells -join ','; continue }
  if ($replayCells.Count -ne 13) { $replayTableHeader = "칸 수 $($replayCells.Count): $replayTableLine"; break }
  $replayTableRows.Add(@{ set = $replayCells[1]; time = $replayCells[2]; file = $replayCells[3]; bottom = $replayCells[4]; retry = $replayCells[5]; other = $replayCells[6]
      prompt = $replayCells[7]; panel = $replayCells[8]; hud = $replayCells[9]; quest = $replayCells[10]; sweep = $replayCells[11]; class = $replayCells[12] })
}
Check-Equal '⑤b4 표 대조 준비: ④ 소스(파서 오류 0)의 관측 0 전이 표 here-string 을 읽음 · 프레임 줄 머리 = 표 열' ('{0}|{1}|{2}' -f @($leaderParseErrors).Count, [int]($replayTableRows.Count -gt 0), $replayTableHeader) ('0|1|' + $replayTableColumns)
$replayManifest = New-Object System.Collections.Generic.List[object]
$replayManifestBad = New-Object System.Collections.Generic.List[string]
foreach ($manifestLine in @($replayManifestText -split "`r?`n" | Where-Object { $_ -ne '' })) {
  $manifestCells = $manifestLine.Split("`t")
  if (($manifestCells.Count -ne 5) -or (-not ($manifestCells[4] -match '^\d+$')) -or (-not ($manifestCells[2] -match '^\d{2}:\d{2}:\d{2}\.\d{3}$')) -or (-not ($manifestCells[3] -match '^\d{2}:\d{2}:\d{2}\.\d{3}$'))) { $replayManifestBad.Add($manifestLine); continue }
  $replayManifest.Add(@{ name = $manifestCells[0]; set = $manifestCells[1]; first = $manifestCells[2]; last = $manifestCells[3]; rows = [int]$manifestCells[4] })
}
Check-Equal '⑤b4 표 manifest 대조 준비: ④ 소스의 manifest here-string 을 읽음 · 줄 꼴(칸 5 · 시각 둘 · 줄 수 정수) 어긋남 0' ('{0}|{1}' -f [int]($replayManifest.Count -gt 0), $replayManifestBad.Count) '1|0'
$manifestSets = @($replayManifest | ForEach-Object { $_.set })
$tableSets = @($replayTableRows | ForEach-Object { $_.set } | Select-Object -Unique)
$setsOnlyTable = @($tableSets | Where-Object { $manifestSets -cnotcontains $_ })
$setsOnlyManifest = @($manifestSets | Where-Object { $tableSets -cnotcontains $_ })
Check-Equal "⑤b4 표 manifest 대조 - 묶음 누락 · 군더더기 0 (표에만 있는 묶음 / manifest 에만 있는 묶음)" ('[{0}] / [{1}]' -f ($setsOnlyTable -join ','), ($setsOnlyManifest -join ',')) '[] / []'
Check-Equal "⑤b4 표 manifest 대조 - 행 이름 → 묶음 = 표의 T · U · Q 줄 (재생 행 $($replayManifest.Count))" ((@($replayTableNames) | Sort-Object) -join ',') ((@($replayManifest | ForEach-Object { '{0}={1}' -f $_.name, $_.set }) | Sort-Object) -join ',')
$manifestRowMismatches = @(foreach ($manifestEntry in $replayManifest) {
    $setRows = @($replayTableRows | Where-Object { $_.set -ceq $manifestEntry.set })
    $haveFirst = $(if ($setRows.Count -gt 0) { $setRows[0].time } else { '-' })
    $haveLast = $(if ($setRows.Count -gt 0) { $setRows[$setRows.Count - 1].time } else { '-' })
    if (($setRows.Count -ne $manifestEntry.rows) -or ($haveFirst -cne $manifestEntry.first) -or ($haveLast -cne $manifestEntry.last)) {
      '{0}:{1}줄 {2}~{3} ≠ manifest {4}줄 {5}~{6}' -f $manifestEntry.set, $setRows.Count, $haveFirst, $haveLast, $manifestEntry.rows, $manifestEntry.first, $manifestEntry.last
    }
  })
Check-Equal "⑤b4 표 manifest 대조 - 묶음마다 F 줄 수 · 첫 · 끝 프레임 = manifest (행수 차이 0)" ($manifestRowMismatches -join ' · ') ''
$replayOrderBad = New-Object System.Collections.Generic.List[string]
foreach ($orderSet in $tableSets) {
  $orderRows = @($replayTableRows | Where-Object { $_.set -ceq $orderSet })
  for ($orderIndex = 1; $orderIndex -lt $orderRows.Count; $orderIndex++) {
    if ([string]::CompareOrdinal([string]$orderRows[$orderIndex].time, [string]$orderRows[$orderIndex - 1].time) -le 0) { $replayOrderBad.Add(('{0}@{1}≤{2}' -f $orderSet, $orderRows[$orderIndex].time, $orderRows[$orderIndex - 1].time)) }
  }
}
Check-Equal "⑤b4 표 manifest 대조 - 묶음 안 프레임 시각이 엄격히 늘어남 (중복 · 역순 0)" ($replayOrderBad -join ' · ') ''
$replayBlocks = New-Object System.Collections.Generic.List[string]
foreach ($blockRow in $replayTableRows) { if (($replayBlocks.Count -eq 0) -or ($replayBlocks[$replayBlocks.Count - 1] -cne $blockRow.set)) { $replayBlocks.Add($blockRow.set) } }
Check-Equal "⑤b4 표 manifest 대조 - 묶음 덩어리 차례 = manifest 차례 (묶음마다 한 덩어리 - 끼어든 줄 0)" ($replayBlocks.ToArray() -join ',') ($manifestSets -join ',')
Check-Equal "⑤b4 표 manifest 대조 - 표 F 줄 합 = manifest 줄 수 합" $replayTableRows.Count (@($replayManifest | ForEach-Object { $_.rows } | Measure-Object -Sum).Sum)

# ── 3-1b. 3-2 분류 거울 = 워커 재입장 대기 ⑧ 원문 (필드 표본 분류기 C 호출부 단계 2 - 2026-11-28 · 설계 v1.2 2절 '재입장 대기' 행 · 1.3 · 4.2 - OCR · 보관 프레임 없이 늘 돎: 2절의 SKIP 앞) ─────────
# 3-2 는 표의 분류 칸을 워커 재입장 대기(Wait-AbyssReentry) ⑧ 의 전체 분류와 같은 꼴로 다시 냅니다. 그 거울이 워커와 어긋나면(새 인자 -LocationUndecided 를 빠뜨림 · 분류 입력
# 판독문을 다른 자리에서 뜸) 표의 분류 칸과 함께 옛 'field' 를 조용히 단언합니다(설계 리뷰 2/2-나 점검 party-tests-3). 그래서 거울의 세 자리를 워커 원문과 글자로 맞추고(①~③)
# 거울이 넘기는 이름이 워커 함수의 param 에 실제로 있는지 봅니다(④ - 넘김 수를 함께 적어 호출을 못 찾은 빈 목록이 통과하지 않게) -
#   ① 분류 입력 판독문 대입($trackerTextNow - ⑤ 의 추적기 판독 바로 뒤 지역값 · HUD 거짓이면 빈 글) 원문
#   ② 위치 표본 호출(Resolve-AbyssLocationSample)의 인자 이름 · 무효 · HUD · 판독문 인자 값
#   ③ 전체 분류 호출(Resolve-AbyssHandoffStartScreen 가운데 선택 화면 인자가 있는 ⑧ 호출)의 인자 이름(선택 화면 · 메뉴 둘은 뺌 - 이 재생에서 늘 거짓)과 미정 인자 값
#   ④ 거울이 넘기는 인자 이름이 워커 두 분류 함수의 param 에 모두 있음 - 두 함수는 CmdletBinding 없는 단순 함수라 모르는 이름을 예외 없이 $args 로 흘립니다
#      (2026-11-28 RED 실행: 단계 2 전 워커의 분류 함수가 -LocationUndecided 를 조용히 버려 옛 'field' 를 돌려줬고, 표도 옛 값이라 분류 칸 대조가 통과했음)
# 던전 안 인자는 값을 보지 않습니다 - 워커는 HUD 가 참일 때만 추적기를 읽어 $questNow 가 이미 HUD 조건이고, 3-2 는 표의 추적기 칸(HUD 와 무관한 판독)을 채우느라
# ($hudNow -and $questNow) 로 넘깁니다(값은 같음). 하단 판독문 · 패널 인자도 변수 이름만 다릅니다(3-2 의 스태시 · 패널 지역값)
$mirrorWorkerAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
$mirrorSelfAst = [System.Management.Automation.Language.Parser]::ParseFile($PSCommandPath, [ref]$null, [ref]$null)
function Get-MirrorCallText {
  # 호출 하나의 인자 이름(정렬 · -SkipNames 뺌)과 -ValueNames 인자의 값 글자 - 호출이 정확히 1개가 아니면 그 개수
  param([object[]]$Calls, [string[]]$SkipNames = @(), [string[]]$ValueNames = @())
  if (@($Calls).Count -ne 1) { return ('(호출 {0}개)' -f @($Calls).Count) }
  $argNames = New-Object System.Collections.Generic.List[string]
  $argValues = @{}
  $callElements = @($Calls[0].CommandElements)
  for ($callIndex = 1; $callIndex -lt $callElements.Count; $callIndex++) {
    $callElement = $callElements[$callIndex]
    if (-not ($callElement -is [System.Management.Automation.Language.CommandParameterAst])) { continue }
    $valueText = '(스위치)'
    if ($null -ne $callElement.Argument) { $valueText = $callElement.Argument.Extent.Text }
    elseif (($callIndex + 1 -lt $callElements.Count) -and (-not ($callElements[$callIndex + 1] -is [System.Management.Automation.Language.CommandParameterAst]))) {
      $valueText = $callElements[$callIndex + 1].Extent.Text
      $callIndex++
    }
    if ($SkipNames -notcontains $callElement.ParameterName) { $argNames.Add($callElement.ParameterName) }
    $argValues[$callElement.ParameterName] = $valueText
  }
  $valueTexts = foreach ($valueName in $ValueNames) { '{0}={1}' -f $valueName, $(if ($argValues.ContainsKey($valueName)) { $argValues[$valueName] } else { '(없음)' }) }
  return ('[{0}] {1}' -f ((@($argNames) | Sort-Object -CaseSensitive) -join ','), (@($valueTexts) -join ' '))
}
function Get-MirrorSiteTexts {
  # 한 AST(워커의 재입장 대기 함수 / 이 시험 파일)에서 거울 세 자리의 글자 - 대입 · 호출이 정확히 1개가 아니면 그 개수. -FullCallNeedsSelection = ⑧ 호출을 선택 화면 인자로 고름(워커 쪽 -
  # 앞 분류 호출은 그 인자가 없음). 시험 쪽은 분류 호출이 3-2 의 하나뿐입니다
  param($Root, [switch]$FullCallNeedsSelection)
  if ($null -eq $Root) { return @('(함수 없음)', '(함수 없음)', '(함수 없음)') }
  $trackerAssigns = @($Root.FindAll({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$trackerTextNow') }, $true))
  $locationCalls = @($Root.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Resolve-AbyssLocationSample') }, $true))
  $fullCalls = @($Root.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Resolve-AbyssHandoffStartScreen') }, $true) | Where-Object {
      (-not $FullCallNeedsSelection) -or (@($_.CommandElements | Where-Object { ($_ -is [System.Management.Automation.Language.CommandParameterAst]) -and ($_.ParameterName -eq 'SelectionVisible') }).Count -gt 0) })
  $trackerText = $(if ($trackerAssigns.Count -eq 1) { [string]$trackerAssigns[0].Extent.Text } else { '(대입 {0}개)' -f $trackerAssigns.Count })
  return @($trackerText, (Get-MirrorCallText -Calls $locationCalls -ValueNames @('Valid', 'HudVisible', 'TrackerText')),
    (Get-MirrorCallText -Calls $fullCalls -SkipNames @('SelectionVisible', 'MenuVisible') -ValueNames @('LocationUndecided')))
}
$mirrorWaiterAst = $mirrorWorkerAst.Find({ param($node) ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and ($node.Name -eq 'Wait-AbyssReentry') }, $true)
$mirrorWorkerSites = @(Get-MirrorSiteTexts -Root $mirrorWaiterAst -FullCallNeedsSelection)
# 시험 쪽 범위 = 3-2 블록(조건이 표 행 · 머리 검사인 최상위 if) - 2026-12-01 분류기 C 단계 5 부터 2절 거울(Get-MemberSample)도 Resolve-AbyssLocationSample 을 불러, 파일 전체를 세면
#   '(호출 2개)' 로 갈림. 블록을 못 찾으면 '(함수 없음)' 셋이 되어 아래 세 행이 FAIL 합니다
$mirrorReplayBlock = $mirrorSelfAst.Find({ param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and
    ($node.Clauses[0].Item1.Extent.Text -eq '($replayTableRows.Count -gt 0) -and ($replayTableHeader -ceq $replayTableColumns)') }, $true)
$mirrorSelfSites = @(Get-MirrorSiteTexts -Root $mirrorReplayBlock)
Check-Equal '3-1b ① 분류 입력 판독문 대입 원문 = 워커 재입장 대기 ⑤ (추적기 판독 바로 뒤 지역값 · HUD 거짓이면 빈 글 - 분류기 C 단계 2)' $mirrorSelfSites[0] $mirrorWorkerSites[0]
Check-Equal '3-1b ② 위치 표본 호출 인자 이름 · 무효 · HUD · 판독문 값 = 워커 재입장 대기 ⑧ (분류기 C 단계 2)' $mirrorSelfSites[1] $mirrorWorkerSites[1]
Check-Equal '3-1b ③ 전체 분류 호출 인자 이름(선택 화면 · 메뉴 뺌) · 미정 인자 값 = 워커 재입장 대기 ⑧ (새 인자 -LocationUndecided 를 넘김 - 분류기 C 단계 2)' $mirrorSelfSites[2] $mirrorWorkerSites[2]
function Get-MirrorParamGaps {
  # 거울 범위($Root)에서 분류 함수마다 넘기는 인자 이름 가운데 워커 그 함수의 param 에 없는 것 (넘김 수를 함께 적어 호출을 못 찾은 빈 목록이 통과하지 않게)
  param($Root, [string[]]$FunctionNames)
  foreach ($mirrorFunctionName in $FunctionNames) {
    $mirrorFunctionAst = $mirrorWorkerAst.Find({ param($node) ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and ($node.Name -eq $mirrorFunctionName) }, $true)
    $declaredNames = @(if (($null -ne $mirrorFunctionAst) -and ($null -ne $mirrorFunctionAst.Body.ParamBlock)) { $mirrorFunctionAst.Body.ParamBlock.Parameters | ForEach-Object { [string]$_.Name.VariablePath.UserPath } })
    $passedNames = @(if ($null -ne $Root) { $Root.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq $mirrorFunctionName) }, $true) |
        ForEach-Object { $_.CommandElements } | Where-Object { $_ -is [System.Management.Automation.Language.CommandParameterAst] } | ForEach-Object { [string]$_.ParameterName } })
    '{0}: 넘김 {1} · param 에 없음 [{2}]' -f $mirrorFunctionName, $passedNames.Count, ((@($passedNames | Where-Object { $declaredNames -notcontains $_ }) | Sort-Object -CaseSensitive) -join ',')
  }
}
$mirrorParamGaps = @(Get-MirrorParamGaps -Root $mirrorReplayBlock -FunctionNames @('Resolve-AbyssLocationSample', 'Resolve-AbyssHandoffStartScreen'))
Check-Equal '3-1b ④ 거울이 넘기는 인자 이름이 워커 두 분류 함수의 param 에 모두 있음 (단순 함수는 모르는 이름을 오류 없이 버림 - 위치 표본 넷 · 전체 분류 여섯)' ($mirrorParamGaps -join ' / ') `
  'Resolve-AbyssLocationSample: 넘김 4 · param 에 없음 [] / Resolve-AbyssHandoffStartScreen: 넘김 6 · param 에 없음 []'

# ── 3-1c. 2절 파티원 분류 거울 = 워커 D 원문 (필드 표본 분류기 C 호출부 단계 5 - 2026-12-01 · 설계 v1.2 2절 P · D 행 · 1.3 - OCR · 보관 프레임 없이 늘 돎) ─────────
# 2절 Get-MemberSample 은 D(Invoke-AbyssPartyMemberCycle) ④ ~ ⑦ 의 판독 · 분류와 같은 꼴입니다(P 는 이름 접두만 다른 같은 꼴 - test_abyss_party_member §3 이 두 호출부 글자를
# 고정). 거울이 워커와 어긋나면(새 인자를 빠뜨림 · 판독문을 다른 자리에서 뜸) 오독 · 입장 과도 프레임의 범주 기대가 옛 'field' 로 조용히 통과하므로 3-1b 와 같은 세 자리와
# param 을 봅니다 - ① 판독문 복사 대입 원문 ② 위치 표본 호출 인자 이름 · 무효 · HUD · 판독문 값 ③ 파티원 분류 호출 인자 이름 · 미정 인자 값 ④ 넘기는 이름이 param 에 있음
function Get-MemberMirrorSiteTexts {
  param($Root)
  if ($null -eq $Root) { return @('(함수 없음)', '(함수 없음)', '(함수 없음)') }
  $memberTrackerAssigns = @($Root.FindAll({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$memberTrackerText') }, $true))
  $memberLocationCalls = @($Root.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Resolve-AbyssLocationSample') }, $true))
  $memberScreenCalls = @($Root.FindAll({ param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Resolve-AbyssMemberScreen') }, $true))
  $memberTrackerTextSite = $(if ($memberTrackerAssigns.Count -eq 1) { [string]$memberTrackerAssigns[0].Extent.Text } else { '(대입 {0}개)' -f $memberTrackerAssigns.Count })
  return @($memberTrackerTextSite, (Get-MirrorCallText -Calls $memberLocationCalls -ValueNames @('Valid', 'HudVisible', 'TrackerText')),
    (Get-MirrorCallText -Calls $memberScreenCalls -ValueNames @('LocationUndecided')))
}
$mirrorMemberWorkerAst = $mirrorWorkerAst.Find({ param($node) ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and ($node.Name -eq 'Invoke-AbyssPartyMemberCycle') }, $true)
$mirrorMemberSelfAst = $mirrorSelfAst.Find({ param($node) ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and ($node.Name -eq 'Get-MemberSample') }, $true)
$mirrorMemberWorkerSites = @(Get-MemberMirrorSiteTexts -Root $mirrorMemberWorkerAst)
$mirrorMemberSelfSites = @(Get-MemberMirrorSiteTexts -Root $mirrorMemberSelfAst)
Check-Equal '3-1c ① 파티원 분류 입력 판독문 대입 원문 = 워커 D ④ (추적기 판독 바로 뒤 지역값 · HUD 거짓이면 빈 글 - 분류기 C 단계 5)' $mirrorMemberSelfSites[0] $mirrorMemberWorkerSites[0]
Check-Equal '3-1c ② 위치 표본 호출 인자 이름 · 무효 · HUD · 판독문 값 = 워커 D ⑦ 앞 (분류기 C 단계 5)' $mirrorMemberSelfSites[1] $mirrorMemberWorkerSites[1]
Check-Equal '3-1c ③ 파티원 분류 호출 인자 이름 · 미정 인자 값 = 워커 D ⑦ (새 인자 -LocationUndecided 를 넘김 - 분류기 C 단계 5)' $mirrorMemberSelfSites[2] $mirrorMemberWorkerSites[2]
$mirrorMemberParamGaps = @(Get-MirrorParamGaps -Root $mirrorMemberSelfAst -FunctionNames @('Resolve-AbyssLocationSample', 'Resolve-AbyssMemberScreen'))
Check-Equal '3-1c ④ 파티원 거울이 넘기는 인자 이름이 워커 두 분류 함수의 param 에 모두 있음 (위치 표본 넷 · 파티원 분류 일곱)' ($mirrorMemberParamGaps -join ' / ') `
  'Resolve-AbyssLocationSample: 넘김 4 · param 에 없음 [] / Resolve-AbyssMemberScreen: 넘김 7 · param 에 없음 []'

# ── 2. 캡처 재생 (운영 판독 함수 그대로 - 오프라인) ─────────────────────────────
$abyssDir = Join-Path $projectRoot '던전이미지\어비스'
$live = '20260926_준비패널4인_준비취소_나가기_수동실측'
$p4m = '20260921_파티원4인_준비완료버튼_필드_보상화면_파티장나가기뒤_나가기수동_실측'
$p4l = '20260921_파티장4인_토글ON풀파티_다시하기_팝업없음_보상화면대기_준비패널_실측'
$p4o = '20260921_파티장4인_토글OFF_입장하기_파티패널준비취소_다른던전가기2회_실측'
$p2m = '20260921_파티원2인_자동준비패널_보상화면_파티장선택대기_필드이동_실측'
$p2l = '20260921_파티장2인_다시하기_인원부족팝업_다른던전가기_상세2버튼_실측'
$inc = '20260921_파티원_파티장다시하기뒤_자동입장_나가기대기초과'
$f29 = '20260929_⑥a_실기1_파티원2인\frames'        # ⑥a 실기 1 (09-29 파티원 2인) 1초 간격 프레임
$w29 = '20260929_⑥a_실기1_파티원2인\worker_logs'   # 같은 실기의 워커 오류 캡처 (던전 안 추적기 오독)
# 라벨|종류|경로 (라벨은 설계 4.3·실기 -1 판독문표의 라벨 그대로, 09-29 프레임은 '0929-시각'). 한 줄에 범주 하나 (⑥e 설계 5.3).
# 종류: ready / ready-field / entry / member / entry-occluded / item-popup / popup / popup-drop / reward3 / matching / member-matching / overlay /
#       inside / inside-misread / inside-cutscene / field / field-arrival / leave-loading / entry-loading / dungeon-arrival / entry-misread / prompt /
#       net-popup / reward3-render (구현 단위 ③ 짝 찾기 - 네트워크 불안정 팝업 '다시 시도하기' · 1908 창 두 렌더의 3버튼 보상)
$frames = @(
  "L1|ready|$live\cap_225515_580_1272x717.png", "L3|ready|$live\cap_230059_611_1272x717.png", "L3c|ready|$live\cap_230435_362_1272x717.png",
  "L5p|ready|$live\cap_230533_423_1272x717.png", "M1|ready|$live\cap_230954_767_1272x717.png", "M2|ready|$live\cap_231452_829_1272x717.png",
  "M2+1|ready|$live\cap_231453_893_1272x717.png", "M4-pre2|ready|$live\cap_231727_206_1272x717.png", "M5-1|ready|$live\cap_231827_080_1272x717.png",
  "B1|ready|$p4m\cap_212550_642_1272x717.png", "B2|ready|$p4m\cap_212556_892_1272x717.png", "B3|ready|$p4m\cap_212249_924_1272x717.png",
  "C1|ready|$p4l\cap_211722_423_1272x717.png", "D1b|ready|$p4l\cap_211721_362_1272x717.png", "E1|ready|$p4o\cap_203551_455_1272x717.png",
  "0929-211602|ready|$f29\cap_211602_650_1272x717.png", "0929-212407|ready|$f29\cap_212407_087_1272x717.png", "0929-212408|ready|$f29\cap_212408_150_1272x717.png", "0929-211944|ready|$f29\cap_211944_558_1272x717.png", "0929-211945|ready|$f29\cap_211945_619_1272x717.png", "0929-211947|ready|$f29\cap_211947_743_1272x717.png", "0929-212032|ready|$f29\cap_212032_275_1272x717.png", "0929-212939|ready|$f29\cap_212939_493_1272x717.png",
  "M1|ready-field|$live\cap_230954_767_1272x717.png", "B3|ready-field|$p4m\cap_212249_924_1272x717.png", "0929-210545|ready-field|$f29\cap_210545_900_1272x717.png", "0929-210547|ready-field|$f29\cap_210547_992_1272x717.png",
  "L5f|entry|$live\cap_230558_237_1272x717.png", "M3|entry|$live\cap_231636_456_1272x717.png", "M4-pre|entry|$live\cap_231726_143_1272x717.png",
  "0929-212409|entry|$f29\cap_212409_212_1272x717.png", "0929-211959|entry|$f29\cap_211959_307_1272x717.png", "0929-212005|entry|$f29\cap_212005_683_1272x717.png", "0929-212937|entry|$f29\cap_212937_369_1272x717.png", "0929-212410|entry|$f29\cap_212410_275_1272x717.png", "0929-212411|entry|$f29\cap_212411_338_1272x717.png", "0929-212414|entry|$f29\cap_212414_464_1272x717.png",
  "A1|member|$p4m\cap_212549_580_1272x717.png", "A2|member|$p4m\cap_212906_581_1272x717.png", "F3|member|$p2m\cap_185738_142_1272x717.png",
  "M5|member|$live\cap_231828_143_1272x717.png", "M5r|member|$live\cap_231856_237_1272x717.png",
  "0929-212401|member|$f29\cap_212401_776_1272x717.png", "0929-211928|member|$f29\cap_211928_495_1272x717.png", "0929-212031|member|$f29\cap_212031_213_1272x717.png",
  "0929-211946|entry-occluded|$f29\cap_211946_682_1272x717.png", "0929-212938|entry-occluded|$f29\cap_212938_431_1272x717.png",
  "0929-211927|item-popup|$f29\cap_211927_433_1272x717.png",
  "G4|popup|$p2l\cap_182613_955_1272x717.png", "G5|popup|$p2l\cap_182623_331_1272x717.png", "L2|popup|$live\cap_230057_487_1272x717.png",
  "L5|popup|$live\cap_230531_299_1272x717.png", "L5+1|popup|$live\cap_230532_362_1272x717.png",
  "L2+1|popup-drop|$live\cap_230058_549_1272x717.png",
  "D2|reward3|$p4l\cap_211713_987_1272x717.png", "L4|reward3|$live\cap_230444_675_1272x717.png", "L4+1|reward3|$live\cap_230445_737_1272x717.png",
  "O00|reward3|20260918_다른던전가기_00_보상화면_클릭직전_1272x717.png", "D1|reward3|$p4l\cap_211718_175_1272x717.png", "G3|reward3|$p2l\cap_182611_831_1272x717.png", "L2-pre|reward3|$live\cap_230054_361_1272x717.png",
  "F1|matching|$p2m\cap_185218_142_1272x717.png", "F2|matching|$p2m\cap_184351_237_1272x717.png",
  "0921-184830|member-matching|$p2m\cap_184830_364_1272x717.png", "0921-184832|member-matching|$p2m\cap_184832_455_1272x717.png", "0921-184833|member-matching|$p2m\cap_184833_518_1272x717.png", "0921-184835|member-matching|$p2m\cap_184835_642_1272x717.png", "0921-184837|member-matching|$p2m\cap_184837_767_1272x717.png", "0921-184838|member-matching|$p2m\cap_184838_830_1272x717.png", "0921-184841|member-matching|$p2m\cap_184841_956_1272x717.png", "0921-185218|member-matching|$p2m\cap_185218_142_1272x717.png", "0921-185219|member-matching|$p2m\cap_185219_205_1272x717.png", "0921-185220|member-matching|$p2m\cap_185220_267_1272x717.png", "0921-185221|member-matching|$p2m\cap_185221_331_1272x717.png", "0921-185222|member-matching|$p2m\cap_185222_392_1272x717.png", "0921-185223|member-matching|$p2m\cap_185223_456_1272x717.png", "0921-185224|member-matching|$p2m\cap_185224_519_1272x717.png", "0921-185225|member-matching|$p2m\cap_185225_581_1272x717.png", "0921-185226|member-matching|$p2m\cap_185226_643_1272x717.png", "0921-185227|member-matching|$p2m\cap_185227_706_1272x717.png", "0921-185230|member-matching|$p2m\cap_185230_831_1272x717.png", "0921-185231|member-matching|$p2m\cap_185231_893_1272x717.png", "0921-185232|member-matching|$p2m\cap_185232_956_1272x717.png", "0921-185234|member-matching|$p2m\cap_185234_018_1272x717.png", "0921-185235|member-matching|$p2m\cap_185235_081_1272x717.png",
  "S1|overlay|20260918_다른던전가기_01_어비스선택오버레이_3카드_X_1272x717.png", "O3|overlay|$p2l\cap_183211_892_1272x717.png",
  "X1|inside|$inc\error_20260921_h15m56s42.png", "X2|inside|$inc\error_20260921_h16m09s49.png",
  "0929-h21m06s37|inside-misread|$w29\error_20260929_h21m06s37.png", "0929-h21m17s34|inside-misread|$w29\error_20260929_h21m17s34.png", "0929-210634|inside-misread|$f29\cap_210634_932_1272x717.png", "0929-210637|inside-misread|$f29\cap_210637_089_1272x717.png", "0929-211732|inside-misread|$f29\cap_211732_557_1272x717.png",
  "0929-210853|inside-cutscene|$f29\cap_210853_776_1272x717.png", "0929-210854|inside-cutscene|$f29\cap_210854_839_1272x717.png", "0929-210855|inside-cutscene|$f29\cap_210855_902_1272x717.png", "0929-210856|inside-cutscene|$f29\cap_210856_963_1272x717.png", "0929-210858|inside-cutscene|$f29\cap_210858_026_1272x717.png",
  "L1'|field|$live\cap_225650_551_1272x717.png", "L6+1|field|$live\cap_230715_862_1272x717.png", "M6|field|$live\cap_232213_486_1272x717.png",
  "0929-210525|field|$f29\cap_210525_840_1272x717.png", "0929-211010|field|$f29\cap_211010_963_1272x717.png", "0929-213317|field|$f29\cap_213317_997_1272x717.png",
  "0929-211009|field-arrival|$f29\cap_211009_900_1272x717.png", "0929-213316|field-arrival|$f29\cap_213316_932_1272x717.png",
  "0929-210521|leave-loading|$f29\cap_210521_682_1272x717.png", "0929-210522|leave-loading|$f29\cap_210522_744_1272x717.png", "0929-210523|leave-loading|$f29\cap_210523_776_1272x717.png", "0929-211005|leave-loading|$f29\cap_211005_652_1272x717.png", "0929-211006|leave-loading|$f29\cap_211006_743_1272x717.png", "0929-211008|leave-loading|$f29\cap_211008_838_1272x717.png", "0929-213312|leave-loading|$f29\cap_213312_745_1272x717.png", "0929-213313|leave-loading|$f29\cap_213313_806_1272x717.png",
  "0929-210549|entry-loading|$f29\cap_210549_055_1272x717.png", "0929-210550|entry-loading|$f29\cap_210550_087_1272x717.png", "0929-210551|entry-loading|$f29\cap_210551_119_1272x717.png", "0929-211239|entry-loading|$f29\cap_211239_838_1272x717.png", "0929-211240|entry-loading|$f29\cap_211240_867_1272x717.png", "0929-211241|entry-loading|$f29\cap_211241_933_1272x717.png", "0929-211605|entry-loading|$f29\cap_211605_774_1272x717.png", "0929-211606|entry-loading|$f29\cap_211606_805_1272x717.png", "0929-211607|entry-loading|$f29\cap_211607_838_1272x717.png", "0929-212038|entry-loading|$f29\cap_212038_525_1272x717.png", "0929-212039|entry-loading|$f29\cap_212039_588_1272x717.png", "0929-212040|entry-loading|$f29\cap_212040_618_1272x717.png", "0929-212947|entry-loading|$f29\cap_212947_775_1272x717.png", "0929-212948|entry-loading|$f29\cap_212948_806_1272x717.png", "0929-212949|entry-loading|$f29\cap_212949_839_1272x717.png", "0921-184843|entry-loading|$p2m\cap_184843_018_1272x717.png", "0921-185237|entry-loading|$p2m\cap_185237_205_1272x717.png",
  "0929-210552|dungeon-arrival|$f29\cap_210552_151_1272x717.png", "0929-211608|dungeon-arrival|$f29\cap_211608_902_1272x717.png", "0929-212950|dungeon-arrival|$f29\cap_212950_869_1272x717.png",
  "0921-185241|entry-misread|$p2m\cap_185241_363_1272x717.png", "0921-185242|entry-misread|$p2m\cap_185242_423_1272x717.png", "0921-185243|entry-misread|$p2m\cap_185243_493_1272x717.png", "0929-211242|entry-misread|$f29\cap_211242_966_1272x717.png",
  "S4|prompt|$p2m\cap_185217_080_1272x717.png", "S7|prompt|$p4m\cap_212537_925_1272x717.png",
  "NET1|net-popup|..\공통\20260917_Log폴더_덮어쓰기_보존_원본사본\error_20260902_h02m53s39.png",
  "1008-090150|reward3-render|20261008_메뉴아이콘_실기3_콘솔전환\frames\cap_090150_009_1908x1076.png", "1001-132837|reward3-render|20261001_⑥e_실기\frames2\cap_132837_833_1908x1076.png"
)
# 전이 열 재생(아래 2b)이 쓰는 프레임 중 범주 목록 밖의 것 - 보존 캡처가 모두 있어야 재생합니다
$transitionOnly = @("$f29\cap_210519_527_1272x717.png", "$f29\cap_210526_902_1272x717.png", "$f29\cap_210635_996_1272x717.png", "$f29\cap_210638_152_1272x717.png",
  "$f29\cap_211244_025_1272x717.png", "$f29\cap_213319_058_1272x717.png", "$p2m\cap_185245_580_1272x717.png")
foreach ($relPath in @(@($frames | ForEach-Object { $_.Split('|')[2] }) + $transitionOnly)) {
  $framePath = Join-Path $abyssDir $relPath
  if (-not (Test-Path -LiteralPath $framePath)) { "SKIP 보존 캡처가 없어 캡처 재생을 건너뜁니다: $framePath"; if ($fails -gt 0) { exit 1 }; exit 0 }
}
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Runtime.WindowsRuntime
[Windows.Graphics.Imaging.SoftwareBitmap, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
[Windows.Graphics.Imaging.BitmapPixelFormat, Windows.Graphics.Imaging, ContentType=WindowsRuntime] | Out-Null
[Windows.Globalization.Language, Windows.Globalization, ContentType=WindowsRuntime] | Out-Null
[Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType=WindowsRuntime] | Out-Null
$asTaskMethod = [System.WindowsRuntimeSystemExtensions].GetMethods() |
  Where-Object { $_.Name -eq 'AsTask' -and $_.IsGenericMethod -and $_.GetParameters().Count -eq 1 } | Select-Object -First 1
$ocrKoreanEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('ko')))
$ocrEnglishEngine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage((New-Object Windows.Globalization.Language('en-US')))
if (-not $ocrKoreanEngine -or -not $ocrEnglishEngine) { 'SKIP ko/en-US OCR 엔진을 만들 수 없어 캡처 재생을 건너뜁니다'; if ($fails -gt 0) { exit 1 }; exit 0 }

# 운영 함수는 소스에서 그대로 (OCR 브리지 + 영역 판독 + 판정 + 알려진 화면 + 나가기 헬퍼 + 글자 좌표 탐색 + 퀘스트 보상 닫기 + 보상 화면 짝 찾기(구현 단위 ③))
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Invoke-OcrOnBitmap', 'Await-WinRt', 'Get-GameRegionOcrText',
    'Get-GameOcrText', 'Get-GameRegionOcrWords', 'Test-HomeEndEscHud', 'Test-InDungeonQuest', 'Test-DungeonClearPrompt', 'Get-AbyssPanelKind',
    'Test-AbyssEntryWaiting', 'Test-AbyssMemberReward', 'Test-AbyssSelectionScreen', 'Test-KnownScreen', 'Select-AbyssExitWord',
    'Find-AbyssExitButtonPoint', 'Invoke-AbyssExitClick', 'Find-GameTextPoint', 'Close-QuestRewardScreen',
    'Select-AbyssRewardButtonPair', 'Find-AbyssRewardButtonPair')) {
  Invoke-Expression $definition
}
# 구현 단위 ⑤b1 - '다른 던전 가기' 대기 분류(설계 v11 R6 2.6) - 운영 함수 그대로
Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Resolve-AbyssOtherWaitScreen')))
# ⑥e 파티원 순수 판정 (분류·보상 위 판별·재펼침 앵커·나가기 단어·퇴장 전이 표 - 설계 2.1) - 운영 함수 그대로
# + 위치 표본 분류기 넷(필드 표본 분류기 C 호출부 단계 5 - 2절 Get-MemberSample 이 D 와 같은 꼴로 부름 · 3-2 의 재입장 대기 ⑧ 거울도 이 적재를 씀. 상수 여섯은 아래 대입 캡처)
foreach ($name in @('Resolve-AbyssMemberScreen', 'Test-AbyssPanelOverRewardText', 'Select-AbyssEntryWaitingAnchor', 'Select-AbyssMemberLeaveWord',
    'New-AbyssMemberLeaveTransition', 'Update-AbyssMemberLeaveTransition',
    'Get-AbyssLocationFragmentScope', 'Test-AbyssLocationClearFragment', 'Test-AbyssLocationFragment', 'Resolve-AbyssLocationSample')) {
  Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @($name)))
}
# 영역·키워드·좌표·상수는 소스 대입식에서 캡처 (config 미정의 → 기본값). 위치 표본 분류기 상수 여섯(표지 · 추적기 조각 · '클리' · '들리어' 토큰 · 앞말 제외 · 진행 분수 · 던전 시계)도
# 여기서 - 못 찾으면 FAIL 로 멈춥니다(토큰 목록이 비면 고리가 0회 돌아 조각이 예외 없이 조용히 꺼지므로 캡처 실패가 안전망 - 2026-12-01 3-2 블록에서 옮김)
$config = $null
function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }
$sourceAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
foreach ($sourceVar in @('rgClearExit', 'rgAbyssMenu', 'rgPartyEnterBtn', 'rgHomeEndEsc', 'rgQuestTracker', 'rgAbyssCards', 'rgAbyssSelect',
    'rgClearScore', 'rgDgEnterBtn', 'allDungeonKeywords', 'ptMemberPanelCollapse', 'memberFieldSettleSeconds',
    'abyssRetryPairBandX', 'abyssOtherPairBandX', 'abyssPairMaxDy',
    'abyssLocationMarkers', 'abyssLocationNameFragments', 'abyssLocationClearTokens', 'abyssLocationClearSkipPrefixes', 'abyssLocationClearProgressPattern', 'abyssLocationTimerPattern')) {
  $assign = $sourceAst.Find({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq ('$' + $sourceVar)) }, $true)
  if (-not $assign) { "FAIL 본체에서 `$$sourceVar 정의를 찾지 못했습니다"; exit 1 }
  Invoke-Expression $assign.Extent.Text
}
# 게임 창 캡처를 PNG 재생으로 대체 (워커 Get-GameRegionCapture 와 같은 수식 - 창 = 이미지 전체(원점 0,0 = 이미지 픽셀), 확대 HighQualityBicubic).
# ⑥e 설계 5.3 (리뷰 C8): 워커와 같은 모양의 결과(CropLeft/CropTop/CropWidth/CropHeight/ScaledWidth/ScaledHeight/Scale)를 돌려줍니다 - 없으면 Find-GameTextPoint 가
# 좌표 환산에서 NaN 변환 예외. -BinaryWhiteText 도 워커와 같은 이진화(세 채널 모두 175 초과 = 검정, 그 외 흰색 → NearestNeighbor 확대)로 재현합니다 - HUD 판정의
# 두 번째 판독이 이 경로입니다. 이진화는 워커의 GetPixel/SetPixel 루프와 같은 결과를 LockBits 로 빠르게 만듭니다(픽셀 값 판정은 동일)
$script:referenceWidth = 1272; $script:referenceHeight = 717
function Get-GameRegionCapture {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale = 3,
    [switch]$BinaryWhiteText, [switch]$ThrowOnWindowRectFailure)
  $imageW = $script:sourceBitmap.Width; $imageH = $script:sourceBitmap.Height
  $cropLeft = [int][Math]::Round($ReferenceX * $imageW / $script:referenceWidth)
  $cropTop = [int][Math]::Round($ReferenceY * $imageH / $script:referenceHeight)
  $cropW = [Math]::Max(1, [int][Math]::Round($RegionWidth * $imageW / $script:referenceWidth))
  $cropH = [Math]::Max(1, [int][Math]::Round($RegionHeight * $imageH / $script:referenceHeight))
  $crop = New-Object System.Drawing.Bitmap $cropW, $cropH
  $cropGraphics = [System.Drawing.Graphics]::FromImage($crop)
  try {
    $cropGraphics.DrawImage($script:sourceBitmap, (New-Object System.Drawing.Rectangle(0, 0, $cropW, $cropH)),
      (New-Object System.Drawing.Rectangle($cropLeft, $cropTop, $cropW, $cropH)), [System.Drawing.GraphicsUnit]::Pixel)
  } finally { $cropGraphics.Dispose() }
  if ($BinaryWhiteText) {
    $lockRect = New-Object System.Drawing.Rectangle(0, 0, $cropW, $cropH)
    $lockData = $crop.LockBits($lockRect, [System.Drawing.Imaging.ImageLockMode]::ReadWrite, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    try {
      $pixelBytes = New-Object byte[] ($lockData.Stride * $cropH)
      [System.Runtime.InteropServices.Marshal]::Copy($lockData.Scan0, $pixelBytes, 0, $pixelBytes.Length)
      for ($y = 0; $y -lt $cropH; $y++) {
        $rowStart = $y * $lockData.Stride
        for ($x = 0; $x -lt $cropW; $x++) {
          $i = $rowStart + $x * 4   # BGRA
          $value = $(if ($pixelBytes[$i + 2] -gt 175 -and $pixelBytes[$i + 1] -gt 175 -and $pixelBytes[$i] -gt 175) { 0 } else { 255 })
          $pixelBytes[$i] = $value; $pixelBytes[$i + 1] = $value; $pixelBytes[$i + 2] = $value; $pixelBytes[$i + 3] = 255
        }
      }
      [System.Runtime.InteropServices.Marshal]::Copy($pixelBytes, 0, $lockData.Scan0, $pixelBytes.Length)
    } finally { $crop.UnlockBits($lockData) }
  }
  $scaled = New-Object System.Drawing.Bitmap ($RegionWidth * $Scale), ($RegionHeight * $Scale)
  $scaledGraphics = [System.Drawing.Graphics]::FromImage($scaled)
  try {
    $scaledGraphics.InterpolationMode = $(if ($BinaryWhiteText) { [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor } else { [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic })
    $scaledGraphics.DrawImage($crop, (New-Object System.Drawing.Rectangle(0, 0, ($RegionWidth * $Scale), ($RegionHeight * $Scale))),
      (New-Object System.Drawing.Rectangle(0, 0, $cropW, $cropH)), [System.Drawing.GraphicsUnit]::Pixel)
  } finally { $scaledGraphics.Dispose(); $crop.Dispose() }
  return [pscustomobject]@{ Bitmap = $scaled; CropLeft = $cropLeft; CropTop = $cropTop; CropWidth = $cropW; CropHeight = $cropH
    ScaledWidth = ($RegionWidth * $Scale); ScaledHeight = ($RegionHeight * $Scale); Scale = $Scale }
}
# 알려진 화면의 나머지 판정(ESC 메뉴·던전 상세/선택·사냥터)은 이 캡처들과 무관 - 거짓으로 격리해 어비스 등록 줄만 판정하게 함
function Test-AbyssMenu { param($Game) return $false }
function Get-DetailTitleText { param($Game) return '' }
function Read-DgTitleText { param($Game) return '' }
function Test-DgSelectionTitle { param($TitleText) return $false }
function Find-DgRetryButtonPoint { param($Game) return $null }
function Find-HtEntryButtonPoint { param($Game) return $null }
function Find-HtNewMissionPoint { param($Game) return $null }
# 나가기 헬퍼·퀘스트 보상 닫기 주변 모의 (첫 회전에서 끝나는 프레임만 재생 - 클릭은 기록만, 대기는 흘리지 않음)
function Write-RunLog { param($Message) $script:logs += $Message }
function Write-LifeDiagnostics { param($Game, $Context, [switch]$CaptureOnly) $script:diagCalls++ }
function Test-UserRecentlyActive { return $false }
function Focus-Game { param($Game) }
function Test-SafeStopDuringCaptureFail { }
function Start-Sleep { param([int]$Milliseconds, [int]$Seconds) }
function Click-GamePoint { param($Game, $ReferenceX, $ReferenceY) $script:clicks += "$ReferenceX,$ReferenceY"; $script:lastClickPerformed = $true; $script:lastClickSkipReason = '' }
function Click-ScreenPoint { param($X, $Y) $script:clicks += "screen:$X,$Y"; $script:lastClickPerformed = $true; $script:lastClickSkipReason = '' }
$script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:userYieldTotalMs = [double]0; $script:diagCalls = 0
# '고치기 전' 판정 (재현용): 선택 화면 배제는 재매칭 패널만, 알려진 화면은 3버튼 + 재매칭 패널만 - 운영 소스를 텍스트 치환해 만듭니다
$selectionBefore = ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Test-AbyssSelectionScreen'))) -replace 'function Test-AbyssSelectionScreen', 'function Test-AbyssSelectionScreenBefore' `
  -replace "if \(\`$panelKindNow -ne 'none'\) \{ return \`$false \}", "if (`$panelKindNow -eq 'matching') { return `$false }" -replace 'if \(\$entryWaitingNow\) \{ return \$false \}', '' `
  -replace '\$cardNames\.Count -lt 2', '$cardNames.Count -lt 1'   # 그때는 카드 칸에 이름이 하나만 있어도 참 (2026-12-24 부터 둘 이상 - 하나면 제목까지)
$knownBefore = ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Test-KnownScreen'))) -replace 'function Test-KnownScreen', 'function Test-KnownScreenBefore' `
  -replace 'Test-AbyssSelectionScreen -Game', 'Test-AbyssSelectionScreenBefore -Game' `
  -replace '\(Test-AbyssMemberRewardText -Text \$bottomText\) -or', '' -replace '\(Test-AbyssEntryWaitingText -Text \$bottomText\) -or \(Test-AbyssFewMembersPopupText -Text \$bottomText\)', '$false' `
  -replace "\(Get-AbyssPanelKind -Game \`$Game\) -ne 'none'", "(Get-AbyssPanelKind -Game `$Game) -eq 'matching'"
Check-Equal '재현 준비: 고치기 전 판정 두 개를 소스 치환으로 만들었음 (치환이 빠지면 재현이 무의미)' (($selectionBefore -match "-eq 'matching'\) \{ return") -and ($selectionBefore -match 'Count -lt 1\)') -and ($knownBefore -notmatch 'Test-AbyssMemberRewardText') -and ($knownBefore -match "-eq 'matching'\) \{ return")) $true
Invoke-Expression $selectionBefore
Invoke-Expression $knownBefore

# 한 프레임의 파티원 분류 입력 (D·P 의 ④ 판독 순서 그대로: S → 하단(스태시) → 패널 → HUD → 추적기(HUD 참일 때만) → 버튼(준비 패널일 때만)) → Resolve-AbyssMemberScreen
#   필드 표본 분류기 C 호출부 단계 5 (2026-12-01): D 와 같은 꼴 - 추적기 판독 바로 뒤 판독문 복사(HUD 거짓이면 빈 글) · 분류 바로 앞 위치 표본(원문 Resolve-AbyssLocationSample,
#   회전 가드 뒤라 Valid 참) · 미정이면 -LocationUndecided 참. 세 자리의 글자는 3-1c 가 워커 D 원문과 맞춥니다. 위치 표본(상태/사유)과 판독문은 범주 불일치 꼬리에 씁니다
function Get-MemberSample {
  $promptNow = Test-DungeonClearPrompt -Game $null
  $bottomText = ([string]$script:lastClearPromptText) -replace '\s', ''
  $panelNow = Get-AbyssPanelKind -Game $null
  $hudNow = Test-HomeEndEscHud -Game $null
  $questNow = $(if ($hudNow) { Test-InDungeonQuest -Game $null } else { $false })
  $memberTrackerText = $(if ($hudNow) { [string]$script:lastQuestTrackerText } else { '' })
  $buttonNow = 'none'
  if ($panelNow -eq 'ready') {
    $buttonText = (Get-GameRegionOcrText -Game $null -ReferenceX $rgPartyEnterBtn[0] -ReferenceY $rgPartyEnterBtn[1] -RegionWidth $rgPartyEnterBtn[2] -RegionHeight $rgPartyEnterBtn[3] -Scale 4 -Engine $ocrKoreanEngine) -replace '\s', ''
    $buttonNow = Get-AbyssReadyButtonState -Text $buttonText
  }
  $memberLocationSample = Resolve-AbyssLocationSample -Valid $true -HudVisible $hudNow -InDungeonQuest $questNow -TrackerText $memberTrackerText
  $screenNow = Resolve-AbyssMemberScreen -PromptVisible $promptNow -BottomText $bottomText -PanelKind $panelNow -HudVisible $hudNow -InDungeonQuest $questNow -ButtonState $buttonNow `
    -LocationUndecided ($memberLocationSample.State -eq 'hud-undecided')
  return @{ Prompt = $promptNow; Bottom = $bottomText; Panel = $panelNow; Hud = $hudNow; Quest = $questNow; Button = $buttonNow; Screen = $screenNow
    Location = ('{0}/{1}' -f $memberLocationSample.State, $memberLocationSample.Reason); Tracker = $memberTrackerText }
}
function Load-Frame { param([string]$RelPath)
  if ($script:sourceBitmap) { $script:sourceBitmap.Dispose() }
  $script:sourceBitmap = [System.Drawing.Bitmap]::FromFile((Join-Path $abyssDir $RelPath))
}
$sampleCache = @{}
$stats = @{}
$kindCounts = @{}
function Add-Stat { param([string]$Key, [bool]$Ok) if (-not $stats.ContainsKey($Key)) { $stats[$Key] = @{ Ok = 0; All = 0; Bad = @() } }; $stats[$Key].All++; if ($Ok) { $stats[$Key].Ok++ } else { $stats[$Key].Bad += $script:frameLabel } }
# 기존 범주(⑥a)와 헬퍼·알려진 화면을 보는 범주만 무거운 판정 묶음(접힌 패널·파티원 보상 게임 상태·선택 화면·알려진 화면)을 돌립니다 (재생 시간)
$legacyKinds = @('ready', 'entry', 'member', 'popup', 'popup-drop', 'reward3', 'matching', 'overlay', 'inside', 'field', 'prompt', 'entry-occluded', 'item-popup')
$fieldOverReward = @('L1', 'M1', 'B3', 'E1')   # 기존 준비 패널 15장 중 필드·상세 위 4장 (나머지 11장은 보상 위 - ⑥e 설계 5.3)
# 구현 단위 ③ 짝 찾기 (명세 3.3): 라벨별 기대 'Retry / Other' (점 = 기준 좌표 'X,Y', 없음 = 'null'). 표에 없는 라벨은 'null / null' 이 기대입니다 -
# 새 프레임을 목록에 더해도 짝이 생기면 바로 드러납니다. 짝 단언은 루프 안 한 키($pairExpectKey)뿐이고 갈래에는 서명 단언만 둡니다
# (같은 키로 갈래에 또 넣으면 Add-Stat 이 그 프레임의 All 을 두 번 세고, 다른 키면 같은 단언이 둘이 됨)
$pairExpect = @{
  'D2' = '636,654 / 778,654'; 'L4+1' = '636,654 / 778,654'; 'O00' = '636,654 / 778,654'; 'D1' = '636,654 / 778,654'; 'L2-pre' = '636,654 / 778,654'
  'L4' = '636,654 / null'                 # '다른' 탈락 프레임 (커서가 '다른' 위)
  'G3' = 'null / 778,654'                 # '다시' 탈락 프레임 (커서가 '다시' 위 - 09-26 판독문표 Note '다시 하기 직후')
  '1008-090150' = '636,662 / 767,662'     # 1908 창 DPI 96 · 150% 모니터 (10-08 콘솔 전환 전)
  '1001-132837' = '636,660 / 765,660'     # 1908 창 DPI 144 (10-01 ⑥e 실기)
}
# 구현 단위 ⑤b1 (구현 명세 ⑤b1 3.4 · 설계 v11 R6 7.0 OC9): '다른 던전 가기' 대기 분류의 범주별 기대 - 보상 3버튼(7장 · 1908 렌더 2장)은 reward3
# (선택 화면 거짓 - selection 이 reward3 보다 앞 순위여도 실제 보상 화면의 클릭이 열림), 선택 화면 오버레이는 selection(OC9), 준비·재매칭·접힌 패널은 panel
$otherWaitExpect = @{ 'reward3' = 'reward3'; 'reward3-render' = 'reward3'; 'overlay' = 'selection'; 'ready' = 'panel'; 'matching' = 'panel'; 'entry' = 'panel' }
$pairTextKey = '③ 짝 판독문 = 하단 판독문 (Find-AbyssRewardButtonPair - 같은 영역·배율·엔진의 한 판독, 공백 제거)'
$pairExpectKey = '③ 짝 → 라벨별 기대 (3버튼 보상 7장·1908 렌더 2장은 표 · 그 밖 전 프레임 null / null)'
$pairOverlayKey = '③ 선택 화면 오버레이 → 3버튼 서명 거짓 (짝 null 은 짝 키)'
$pairNetKey = '③ 네트워크 불안정 팝업 → 3버튼 서명 거짓 (짝 null 은 짝 키)'
$pairRenderKey = '③ 1908 렌더 3버튼 보상 → 3버튼 서명 참, 패널 none (짝은 짝 키의 표)'
function Format-PairPoint { param($Point) if ($null -eq $Point) { 'null' } else { "$($Point.X),$($Point.Y)" } }
$pairMismatchNotes = @()
# 필드 표본 분류기 C 호출부 단계 5 (2026-12-01): 던전 안 오독 · 입장 과도 프레임 가운데 위치 표본이 필드 후보로 남는 남은 오판(키워드 · 조각 · 시계가 모두 없음 - 분류 field)의
#   라벨. 그 밖의 오독 · 과도 프레임은 미정(hud-undecided)이 기대입니다. 값은 재생으로 잰 것입니다(규칙 9 - 2026-12-01 17:1x 첫 재생 실행의 '참고 위치 표본' 줄):
#   오독 5장 모두 미정/조각('허상' - 자료 S068 · S069 와 자료에 없는 210634 · 210637 · 211732), 과도 4장 모두 미정(185241 · 211242 시계 / 185242 · 185243 조각 - 자료 S062 ~ S064 · S066),
#   필드 6장 모두 필드 후보(L1' '추천쾸스트十<회皐八예#00000081일남음' · L6+1 · M6 '71스트十81일…' · 210525 · 211010 · 213317 '추천…목표]모험가…') - 남은 오판 0장이라 빈 목록.
#   재생 판독이 바뀌면(엔진 · 프레임) 아래 '참고 위치 표본' 줄이 오독 · 과도 · 필드 프레임마다 분류 · 위치 표본 상태/사유 · 판독문을 남기니 그 줄로 목록을 다시 채웁니다
$memberRemainField = @()
$memberLocationNotes = @()
foreach ($entryLine in $frames) {
  $parts = $entryLine.Split('|'); $script:frameLabel = $parts[0]; $kind = $parts[1]
  $kindCounts[$kind] = [int]$kindCounts[$kind] + 1
  Load-Frame $parts[2]
  $sample = Get-MemberSample
  $sampleCache[$parts[2]] = $sample
  $panelKind = $sample.Panel
  $bottomNow = $sample.Bottom
  $sigHits = @((Test-AbyssRewardText -Text $bottomNow), (Test-AbyssMemberRewardText -Text $bottomNow), (Test-AbyssEntryWaitingText -Text $bottomNow), (Test-AbyssFewMembersPopupText -Text $bottomNow)) | Where-Object { $_ }
  $sigNone = (@($sigHits).Count -eq 0)
  $overNow = Test-AbyssPanelOverRewardText -Text $bottomNow
  # 구현 단위 ③: 보상 화면 짝 찾기 - 전 프레임 (판독문 동일 · 라벨별 짝, 표에 없는 라벨은 짝 0 = 오탐 0)
  $pairNow = Find-AbyssRewardButtonPair -Game $null
  Add-Stat $pairTextKey ([string]$pairNow.Text -ceq $bottomNow)
  $pairActual = '{0} / {1}' -f (Format-PairPoint $pairNow.Retry), (Format-PairPoint $pairNow.Other)
  $pairExpected = $(if ($pairExpect.ContainsKey($script:frameLabel)) { $pairExpect[$script:frameLabel] } else { 'null / null' })
  Add-Stat $pairExpectKey ($pairActual -eq $pairExpected)
  if ($pairActual -ne $pairExpected) { $pairMismatchNotes += ('{0}={1} (기대 {2})' -f $script:frameLabel, $pairActual, $pairExpected) }
  if ($legacyKinds -contains $kind) {
    $entryNow = Test-AbyssEntryWaiting -Game $null
    $memberNow = Test-AbyssMemberRewardText -Text $bottomNow   # 하단 서명만 (알려진 화면 등록과 같은 판정)
    $memberScreenNow = Test-AbyssMemberReward -Game $null     # 게임 상태 판정 (서명 + 패널 없음 + HUD 없음 - 파티원 분류의 member-reward 조건, 설계 4.1)
    $popupNow = Test-AbyssFewMembersPopupText -Text $bottomNow
    $selectionNow = Test-AbyssSelectionScreen -Game $null
    $knownNow = Test-KnownScreen -Game $null
  }
  switch ($kind) {
    'ready' {
      Add-Stat '준비 패널 → 패널 종류 ready' ($panelKind -eq 'ready')
      Add-Stat '준비 패널 → 선택 화면 거짓 (배제)' (-not $selectionNow)
      Add-Stat '준비 패널 → 고치기 전 선택 화면 참 (오판 재현)' (Test-AbyssSelectionScreenBefore -Game $null)
      Add-Stat '준비 패널 → 알려진 화면 참' $knownNow
      Add-Stat '준비 패널 → 접힌 패널·파티원 보상(서명·게임 상태)·팝업 거짓' (-not ($entryNow -or $memberNow -or $memberScreenNow -or $popupNow))
      $btnExpect = $(if (@('M1', 'M2', 'M2+1', 'M4-pre2', 'M5-1', 'B1', 'B3', '0929-211602', '0929-212407', '0929-212408', '0929-211944', '0929-211945', '0929-211947', '0929-212032', '0929-212939') -contains $script:frameLabel) { 'ready-available' } else { 'ready-done' })   # 파티원 미준비 = 준비 완료 / 파티장·누른 뒤 = 준비 취소
      Add-Stat '준비 패널 → 버튼 상태 (파티원 미준비 ready-available / 파티장·누른 뒤 ready-done)' ($sample.Button -eq $btnExpect)
      # ⑥e 설계 ㉵: 보상 위 판별(하단 안내문 '누르면'·'정보를') - P 의 접기 클릭은 참일 때만. 보상 위 19장 참, 필드·상세 위 4장 거짓
      Add-Stat '준비 패널 → 보상 위 판별 (보상 위 참 · 필드·상세 위 거짓)' ($overNow -eq (-not ($fieldOverReward -contains $script:frameLabel)))
      if (@('0929-211944', '0929-211945', '0929-212032', '0929-212939') -contains $script:frameLabel) {
        # 보상 위 펼친 패널의 패널 밖 '나가기'@(492,654) = P 의 접기 좌표 ($ptMemberPanelCollapse - 소스 값)
        $collapseWord = Select-AbyssExitWord -Words @(Get-GameRegionOcrWords -Game $null -ReferenceX $rgClearExit[0] -ReferenceY $rgClearExit[1] -RegionWidth $rgClearExit[2] -RegionHeight $rgClearExit[3] -Scale 3 -Engine $ocrKoreanEngine)
        Add-Stat "준비 패널(09-29 '나가기' 공존 4장) → '나가기' 위치 = 접기 좌표 ptMemberPanelCollapse" (($null -ne $collapseWord) -and ("$($collapseWord.X),$($collapseWord.Y)" -eq ($ptMemberPanelCollapse -join ',')))
      }
      $script:clicks = @(); $script:logs = @()
      $helper = Invoke-AbyssExitClick -Game $null -LogPrefix '[재생]' -Context '나가기 클릭'
      Add-Stat "준비 패널 → 나가기 헬퍼 ready-panel, 클릭 0" (($helper.Result -eq 'ready-panel') -and ($script:clicks.Count -eq 0))
    }
    'ready-field' {
      # 필드 위 준비 패널 (⑥e 설계 5.3): 보상 위 판별 거짓이라 P 는 접지 않음(필드 위 그 자리 클릭은 미관측 - 규칙 8). 210545 는 버튼 '주년`완료' 로 준비 상태 미확인
      Add-Stat '필드 위 준비 패널 → 패널 ready, HUD 거짓, 보상 위 거짓' (($panelKind -eq 'ready') -and (-not $sample.Hud) -and (-not $overNow))
      $classExpect = $(if ($script:frameLabel -eq '0929-210545') { 'ready-other' } else { 'ready-available' })
      Add-Stat '필드 위 준비 패널 → 분류 ready-available 3 · ready-other 1(0929-210545)' ($sample.Screen -eq $classExpect)
    }
    'entry' {
      Add-Stat '접힌 패널 → 판정 참, 패널 종류 none' ($entryNow -and $panelKind -eq 'none')
      Add-Stat '접힌 패널 → 선택 화면 거짓·알려진 화면 참' ((-not $selectionNow) -and $knownNow)
      Add-Stat '접힌 패널 → 고치기 전 알려진 화면 거짓 (이벤트 정리 헛클릭 재현)' (-not (Test-KnownScreenBefore -Game $null))
      Add-Stat '접힌 패널 → 분류 entry-waiting' ($sample.Screen -eq 'entry-waiting')
      if ($script:frameLabel -like '0929-*') {
        # 재펼침 앵커 (⑥e 설계 2.7 - 결정 ⑵): '입장 대기 중' 의 '대기' 단어 (743,654) 7/7 - 고정 좌표 폴백 없음
        $anchorNow = Select-AbyssEntryWaitingAnchor -Words @(Get-GameRegionOcrWords -Game $null -ReferenceX $rgClearExit[0] -ReferenceY $rgClearExit[1] -RegionWidth $rgClearExit[2] -RegionHeight $rgClearExit[3] -Scale 3 -Engine $ocrKoreanEngine)
        Add-Stat '접힌 패널(09-29) → 재펼침 앵커 (743,654)' (($null -ne $anchorNow) -and ("$($anchorNow.X),$($anchorNow.Y)" -eq '743,654'))
      }
      $script:clicks = @(); $script:logs = @()
      $helper = Invoke-AbyssExitClick -Game $null -LogPrefix '[재생]' -Context '나가기 클릭'
      Add-Stat "접힌 패널 → 나가기 헬퍼 entry-waiting, 클릭 0 ('나가기' = 던전 퇴장)" (($helper.Result -eq 'entry-waiting') -and ($script:clicks.Count -eq 0))
    }
    'member' {
      Add-Stat '파티원 보상 → 판정 참, 3버튼 거짓, 패널 none, 접힌 패널 거짓' ($memberNow -and (-not (Test-AbyssRewardText -Text $bottomNow)) -and $panelKind -eq 'none' -and (-not $entryNow))
      Add-Stat '파티원 보상 → 게임 상태 판정(서명+패널 없음+HUD 없음) 참, 분류 member-reward' ($memberScreenNow -and $sample.Screen -eq 'member-reward')
      Add-Stat '파티원 보상 → 알려진 화면 참 / 고치기 전 거짓 (재현)' ($knownNow -and (-not (Test-KnownScreenBefore -Game $null)))
      # 재펼침 앵커 선택자는 보상 '파티장 선택 대기' 의 '대기'@808 를 고르지 않음 (파티원 보상 서명이면 null - 설계 2.7)
      $anchorNow = Select-AbyssEntryWaitingAnchor -Words @(Get-GameRegionOcrWords -Game $null -ReferenceX $rgClearExit[0] -ReferenceY $rgClearExit[1] -RegionWidth $rgClearExit[2] -RegionHeight $rgClearExit[3] -Scale 3 -Engine $ocrKoreanEngine)
      Add-Stat '파티원 보상 → 재펼침 앵커 선택자 null' ($null -eq $anchorNow)
      $script:clicks = @(); $script:logs = @()
      $helper = Invoke-AbyssExitClick -Game $null -LogPrefix '[재생]' -Context '나가기 클릭'
      Add-Stat "파티원 보상 → 나가기 헬퍼 clicked @(515,654)" (($helper.Result -eq 'clicked') -and (($script:clicks -join ';') -eq '515,654'))
    }
    'entry-occluded' {
      # 커서가 '입장' 을 가린 접힌 패널 (09-29 '…입장대가축' / '…입장[중'): 서명 넷 거짓 → 분류 unknown, 앵커·나가기 선택자 null. 현행 나가기 헬퍼는
      # 이 프레임에서 (492,654) = 던전 퇴장을 누릅니다(기록 단언 - D·P 가 그 헬퍼를 쓰지 않는 이유, 설계 2.7)
      $wordsNow = @(Get-GameRegionOcrWords -Game $null -ReferenceX $rgClearExit[0] -ReferenceY $rgClearExit[1] -RegionWidth $rgClearExit[2] -RegionHeight $rgClearExit[3] -Scale 3 -Engine $ocrKoreanEngine)
      Add-Stat '가린 접힌 패널 → 서명 넷 거짓, 알려진 화면 거짓, 분류 unknown' ($sigNone -and (-not $knownNow) -and $sample.Screen -eq 'unknown')
      Add-Stat '가린 접힌 패널 → 재펼침 앵커·나가기 단어(보상·접힘 기대) 선택자 모두 null' (($null -eq (Select-AbyssEntryWaitingAnchor -Words $wordsNow)) -and ($null -eq (Select-AbyssMemberLeaveWord -Words $wordsNow -Expect 'member-reward')) -and ($null -eq (Select-AbyssMemberLeaveWord -Words $wordsNow -Expect 'entry-waiting')))
      $script:clicks = @(); $script:logs = @()
      $helper = Invoke-AbyssExitClick -Game $null -LogPrefix '[재생]' -Context '나가기 클릭'
      Add-Stat "가린 접힌 패널 → (기록) 현행 나가기 헬퍼는 (492,654) 던전 퇴장을 누름" (($helper.Result -eq 'clicked') -and (($script:clicks -join ';') -eq '492,654'))
    }
    'item-popup' {
      # 아이템 획득 확인 팝업 (09-29 '…Space확인'): 서명 넷 거짓, 퀘스트 보상 닫기가 '확인'(634,642) 클릭. 나가기 헬퍼는 돌리지 않음(미검출 20초 exit 4)
      $script:clicks = @(); $script:logs = @()
      $rewardClosed = Close-QuestRewardScreen -Game $null -LogPrefix '[재생] '
      Add-Stat "아이템 확인 팝업 → 서명 넷 거짓, 퀘스트 보상 닫기 참 → '확인' (634,642)" ($sigNone -and $rewardClosed -and (($script:clicks -join ';') -eq 'screen:634,642'))
    }
    'popup' {
      Add-Stat '권장 인원 팝업 → 판정 참, 3버튼 거짓' ($popupNow -and (-not (Test-AbyssRewardText -Text $bottomNow)))
      Add-Stat '권장 인원 팝업 → 알려진 화면 참 / 고치기 전 거짓 (재현 - V4-P2-3)' ($knownNow -and (-not (Test-KnownScreenBefore -Game $null)))
    }
    'popup-drop' { Add-Stat "팝업 '도' 탈락 프레임 → 팝업 판정 거짓 (설계 대로 - 다음 판독에 맡김)" (-not $popupNow) }
    'reward3' {
      Add-Stat '3버튼 보상 → 3버튼 참, 파티원·접힌·팝업 거짓, 패널 none (불변)' ((Test-AbyssRewardText -Text $bottomNow) -and (-not ($memberNow -or $entryNow -or $popupNow)) -and $panelKind -eq 'none')
      $script:clicks = @(); $script:logs = @()
      $helper = Invoke-AbyssExitClick -Game $null -LogPrefix '[재생]' -Context '나가기 클릭'
      Add-Stat "3버튼 보상 → 나가기 헬퍼 clicked @(475,654) (불변)" (($helper.Result -eq 'clicked') -and (($script:clicks -join ';') -eq '475,654'))
    }
    'matching' {
      Add-Stat '재매칭 패널 → 패널 종류 matching (불변), 선택 화면 거짓' ($panelKind -eq 'matching' -and (-not $selectionNow))
      $script:clicks = @(); $script:logs = @()
      $helper = Invoke-AbyssExitClick -Game $null -LogPrefix '[재생]' -Context '나가기 클릭'
      Add-Stat '재매칭 패널 → 나가기 헬퍼 matching, 클릭 0 (불변)' (($helper.Result -eq 'matching') -and ($script:clicks.Count -eq 0))
    }
    'member-matching' {
      # 파티원 쪽 재매칭 패널 (09-21 22장): 토글 ON 자동 입장은 커밋 화면(재매칭)을 드러낸다는 연속 조건 전제의 근거 - HUD 가 보여도 순위 3 이 field 보다 먼저
      Add-Stat '파티원 재매칭 패널 → 패널 matching, 분류 matching (HUD 참 184838·184841 포함)' (($panelKind -eq 'matching') -and $sample.Screen -eq 'matching')
    }
    'overlay' {
      Add-Stat '선택 화면 오버레이 → 선택 화면 참 (배제 확장 뒤에도 불변), 패널 none' ($selectionNow -and $panelKind -eq 'none' -and (-not $entryNow))
      # ⑥e 설계 2.14 (09-30 리뷰5 P1-1): 던전 안 오버레이 두 장에서 헬퍼는 'selection' - 선택 화면 양성은 던전 밖의 증명이 아니라 누르지 않고 넘김
      # (고치기 전 헬퍼는 두 장 모두 하단 '' · 선택 화면 참 · HUD 거짓으로 'gone' = 복귀 완료 쪽으로 넘겼음)
      $script:clicks = @(); $script:logs = @()
      $helper = Invoke-AbyssExitClick -Game $null -LogPrefix '[재생]' -Context '나가기 클릭'
      $selectionLogs = @($script:logs | Where-Object { $_ -match '워커가 연 화면인지 알 수 없어' }).Count
      Add-Stat "선택 화면 오버레이 → 나가기 헬퍼 selection, 클릭 0, 안내 로그 1 (gone 아님)" (($helper.Result -eq 'selection') -and ($script:clicks.Count -eq 0) -and ($selectionLogs -eq 1))
      # 구현 단위 ③ (명세 3.3 PR3): 두 장 모두 하단 판독 '' - 3버튼 서명 거짓을 자기 키로 (짝 null 은 위 짝 키가 봄)
      Add-Stat $pairOverlayKey (-not (Test-AbyssRewardText -Text $bottomNow))
    }
    'inside' { Add-Stat '던전 안(실사고 X1·X2) → HUD 참 + 추적기 참, 패널·보상 서명 거짓' ((Test-HomeEndEscHud -Game $null) -and (Test-InDungeonQuest -Game $null) -and $panelKind -eq 'none' -and (-not ($memberNow -or $entryNow))) }
    'inside-misread' {
      # 던전 안인데 추적기가 '정박' 을 놓친 오독(09-29 - 보스 이펙트): HUD 참·추적기 거짓 (관측 5 재현 - 'left' 근거가 되면 안 되는 입력). 분류는 위치 표본대로 -
      # 미정(조각 · 시계 · 빈 판독)이면 hud-undecided, 남은 오판이면 field (분류기 C 단계 5 - 프레임별 기대 $memberRemainField · 재생으로 잰 값).
      # 이 단언이 깨지면(엔진이 '정박' 을 읽게 됨) 재현이 사라진 것이므로 기록만 고칩니다 - 퇴장 전이의 방어는 모의 판독문으로 계속 지킵니다
      $misreadExpect = $(if ($memberRemainField -contains $script:frameLabel) { 'field' } else { 'hud-undecided' })
      Add-Stat '던전 안 추적기 오독 → HUD 참, 추적기 거짓, 분류 = 위치 표본대로(미정 hud-undecided · 남은 오판 field - 분류기 C 단계 5)' ($sample.Hud -and (-not $sample.Quest) -and $sample.Screen -eq $misreadExpect)
      $memberLocationNotes += ('{0}={1} ({2} · [{3}])' -f $script:frameLabel, $sample.Screen, $sample.Location, $sample.Tracker)
    }
    'inside-cutscene' { Add-Stat '던전 안 컷신 → 하단 ""·패널 none·HUD 거짓, 분류 unknown' (($bottomNow -eq '') -and $panelKind -eq 'none' -and (-not $sample.Hud) -and $sample.Screen -eq 'unknown') }
    'field' {
      Add-Stat '필드 → HUD 참 + 추적기 거짓, 패널·보상 서명·파티원 보상 게임 상태 거짓' ((Test-HomeEndEscHud -Game $null) -and (-not (Test-InDungeonQuest -Game $null)) -and $panelKind -eq 'none' -and (-not ($memberNow -or $memberScreenNow -or $entryNow -or $popupNow)))
      # 필드 프레임은 위치 표본이 필드 후보여야 분류 field 입니다 - 미정이 되면(빈 판독 등) P 의 도착 2연속 · 'stayed-field' 가 늦어짐 (분류기 C 단계 5)
      Add-Stat '필드 → 분류 field (위치 표본 필드 후보 - 분류기 C 단계 5)' ($sample.Screen -eq 'field')
      $memberLocationNotes += ('{0}={1} ({2} · [{3}])' -f $script:frameLabel, $sample.Screen, $sample.Location, $sample.Tracker)
    }
    'field-arrival' { Add-Stat '필드 도착 직후(HUD 글자 미표시) → HUD 거짓, 분류 unknown (도착 프레임은 떠남 쪽)' ((-not $sample.Hud) -and $sample.Screen -eq 'unknown') }
    'leave-loading' { Add-Stat '퇴장 로딩 → HUD 거짓, 하단 "", 패널 none, 서명 넷 거짓, 분류 unknown (떠남 표본)' ((-not $sample.Hud) -and ($bottomNow -eq '') -and $panelKind -eq 'none' -and $sigNone -and $sample.Screen -eq 'unknown') }
    'entry-loading' { Add-Stat '입장 로딩 → HUD 거짓, 패널 none, 분류 unknown (무장 없이는 떠남이 아님)' ((-not $sample.Hud) -and $panelKind -eq 'none' -and $sample.Screen -eq 'unknown') }
    'dungeon-arrival' { Add-Stat '던전 도착 → HUD 거짓, 분류 unknown' ((-not $sample.Hud) -and $sample.Screen -eq 'unknown') }
    'entry-misread' {
      # 입장 직후 추적기 제목 반짝임(09-21 3프레임·09-29 1프레임): HUD 참·추적기 거짓 (입장 과도 - W 안에 'stayed-field' 가 나오면 안 되는 입력.
      # 복귀 루프 필드 확정(W)의 판독 근거이기도 함 - test_abyss_return_loop RLP8 의 'fieldMisread'). 분류는 위치 표본대로 - 미정이면 hud-undecided, 남은 오판이면 field
      # (분류기 C 단계 5 - 프레임별 기대 $memberRemainField · 재생으로 잰 값)
      $misreadExpect = $(if ($memberRemainField -contains $script:frameLabel) { 'field' } else { 'hud-undecided' })
      Add-Stat '입장 과도 추적기 오독 → HUD 참, 추적기 거짓, 분류 = 위치 표본대로(미정 hud-undecided · 남은 오판 field - 분류기 C 단계 5)' ($sample.Hud -and (-not $sample.Quest) -and $sample.Screen -eq $misreadExpect)
      $memberLocationNotes += ('{0}={1} ({2} · [{3}])' -f $script:frameLabel, $sample.Screen, $sample.Location, $sample.Tracker)
    }
    'prompt' { Add-Stat "클리어 S → 클리어 판정 참, HUD·추적기 '' (거짓), 알려진 화면 참" ((Test-DungeonClearPrompt -Game $null) -and (-not (Test-HomeEndEscHud -Game $null)) -and (-not (Test-InDungeonQuest -Game $null)) -and $knownNow) }
    'net-popup' {
      # 구현 단위 ③ (명세 3.3 PR4′): 네트워크 불안정 팝업('시작 화면으로' / '다시 시도하기') - '다세'@702 는 retry 대역 안이지만 '시도하기'@763 이
      # 대역 밖이라 짝 0 (위 짝 키). 이 갈래는 3버튼 서명 거짓만 자기 키로 봅니다 (무거운 판정 묶음 밖 - $legacyKinds 아님)
      Add-Stat $pairNetKey (-not (Test-AbyssRewardText -Text $bottomNow))
    }
    'reward3-render' {
      # 구현 단위 ③ (명세 3.3 PR5): 1908 창 두 렌더(DPI 96 · 144)의 3버튼 보상 - 서명 참 · 패널 none (짝 좌표는 위 짝 키의 표 $pairExpect)
      Add-Stat $pairRenderKey ((Test-AbyssRewardText -Text $bottomNow) -and $panelKind -eq 'none')
    }
  }
  # 구현 단위 ⑤b1: '다른 던전 가기' 대기 분류 - 짝 찾기 판독문(= 하단)·패널·선택 화면·HUD·추적기를 운영 판독 그대로 넘깁니다(메뉴는 이 재생에서 늘 거짓)
  if ($otherWaitExpect.ContainsKey($kind)) {
    $otherSelection = $(if ($legacyKinds -contains $kind) { $selectionNow } else { Test-AbyssSelectionScreen -Game $null })
    $otherNow = Resolve-AbyssOtherWaitScreen -BottomText $bottomNow -PanelKind $panelKind -SelectionVisible $otherSelection -HudVisible $sample.Hud -InDungeonQuest $sample.Quest
    Add-Stat ("⑤b1 other 대기 분류: {0} → {1}" -f $kind, $otherWaitExpect[$kind]) ($otherNow -eq $otherWaitExpect[$kind])
  }
}

# ── 2b. 전이 열 재생 (⑥e 설계 5.3 - 리뷰 의견 '캡처·배선 통합 테스트 병행 필수') ─────────────────────────────
# 운영 판독 → Resolve-AbyssMemberScreen → P 본문과 같은 거름(⑨ 커밋 화면 ready-done·matching·inside 면 'committed', ⑩ 즉시 반환 prompt·reward3 면 그 결과) →
# Update-AbyssMemberLeaveTransition. -Now 는 파일 이름의 시각(09-21·09-29 날짜). 'left'(필드 확인)는 끊김 없이 관측된 퇴장 전이로만 나와야 합니다 -
# 던전 안 추적기 오독·입장 과도도 HUD + 추적기 없음이라 필드의 증거가 못 됩니다 (리뷰1 P1-1)
function Get-FrameTime { param([string]$RelPath)
  $day = $(if ($RelPath -like '20260921*') { '2026-09-21' } else { '2026-09-29' })
  $m = [regex]::Match($RelPath, 'cap_(\d{2})(\d{2})(\d{2})_(\d{3})')
  return [datetime]::ParseExact(('{0} {1}:{2}:{3}.{4}' -f $day, $m.Groups[1].Value, $m.Groups[2].Value, $m.Groups[3].Value, $m.Groups[4].Value), 'yyyy-MM-dd HH:mm:ss.fff', [Globalization.CultureInfo]::InvariantCulture)
}
function Invoke-TransitionReplay { param([object[]]$Steps)
  $transition = New-AbyssMemberLeaveTransition
  $verdicts = @(); $result = ''; $now = Get-FrameTime ([string]@($Steps | Where-Object { $_ -notlike 'event:*' })[0])
  foreach ($step in $Steps) {
    if ($step -like 'event:*') {
      [void](Update-AbyssMemberLeaveTransition -Transition $transition -Event $step.Substring(6) -Now $now -SettleSeconds $memberFieldSettleSeconds)
      continue
    }
    if (-not $sampleCache.ContainsKey($step)) { Load-Frame $step; $sampleCache[$step] = Get-MemberSample }
    $screen = [string]$sampleCache[$step].Screen; $now = Get-FrameTime $step
    if ($screen -eq 'ready-done' -or $screen -eq 'matching' -or $screen -eq 'inside') { $result = 'committed'; break }   # P ⑨ 커밋
    if ($screen -eq 'prompt' -or $screen -eq 'reward3') { $result = $screen; break }                                       # P ⑩ 즉시 반환
    $verdict = Update-AbyssMemberLeaveTransition -Transition $transition -Event 'sample' -Screen $screen -Now $now -SettleSeconds $memberFieldSettleSeconds
    $verdicts += $(if ($verdict) { $verdict } else { '-' })
    if ($verdict -eq 'left' -or $verdict -eq 'stayed-field') { $result = $verdict; break }                                  # P ⑪ 성공 판정
  }
  return @{ Result = $result; Verdicts = ($verdicts -join ','); Stage = [string]$transition.Stage; DepartSamples = [int]$transition.DepartSamples }
}
function F29 { param([string]$Id) "$f29\cap_${Id}_1272x717.png" }
function F21 { param([string]$Id) "$p2m\cap_${Id}_1272x717.png" }
$entry0921 = @((F21 '185237_205'), (F21 '185241_363'), (F21 '185242_423'), (F21 '185243_493'), (F21 '185245_580'))   # 09-21 입장: 로딩 → 입장 과도(필드 오독 3) → 던전 안
# (가) 1판: 보상 → 나가기 전송 → 퇴장 로딩 3장 → 필드 2장 = 'left' (떠남 표본 3)
$rA = Invoke-TransitionReplay @((F29 '210519_527'), 'event:leave-sent', (F29 '210521_682'), (F29 '210522_744'), (F29 '210523_776'), (F29 '210525_840'), (F29 '210526_902'))
Check-Equal "전이 재생(가) 1판: 보상 → 나가기 → 로딩 3 → 필드 2 = left, 떠남 표본 3" ("$($rA.Result)/$($rA.DepartSamples)") 'left/3'
# (나) 전송 없이 던전 안 오독 교대: 필드 모양 → 던전 안 = committed ('stayed-field'·'left' 아님 - W 미달에서 inside), 같은 모양 두 번
$rB1 = Invoke-TransitionReplay @((F29 '210634_932'), (F29 '210635_996'))
$rB2 = Invoke-TransitionReplay @((F29 '210637_089'), (F29 '210638_152'))
Check-Equal "전이 재생(나) 전송 없는 던전 안 오독 교대 ×2: committed, 판정 표본에 left·stayed-field 없음" ("$($rB1.Result)/$($rB2.Result)/$([int](($rB1.Verdicts + $rB2.Verdicts) -match 'left|stayed'))") 'committed/committed/0'
# (다) 나가기 전송 → 오독 2장(로딩 없음): 판정 없음, 무장 유지(Stage sent) - 떠남 없는 필드 모양은 세지 않음
$rC = Invoke-TransitionReplay @('event:leave-sent', (F29 '210634_932'), (F29 '210637_089'))
Check-Equal "전이 재생(다) 나가기 → 오독 2장(로딩 없음): 판정 없음, Stage sent" ("$($rC.Result)|$($rC.Stage)") '|sent'
# (라) 6판: 나가기 → 로딩 2장 → 필드 도착(HUD 미표시 - 떠남 쪽) → 필드 2장 = 'left' (떠남 표본 3)
$rD = Invoke-TransitionReplay @('event:leave-sent', (F29 '213312_745'), (F29 '213313_806'), (F29 '213316_932'), (F29 '213317_997'), (F29 '213319_058'))
Check-Equal "전이 재생(라) 6판: 나가기 → 로딩 2 → 도착 → 필드 2 = left, 떠남 표본 3" ("$($rD.Result)/$($rD.DepartSamples)") 'left/3'
# (마)(아)(자) 무장·떠남 뒤 끊김(양보·동결 'interrupt' / 스윕 참 회전 'sweep' / 재펼침 탐침 전송 'probe-sent')이 무장을 풀어, 그 사이의 입장(로딩 → 입장 과도 →
# 던전 안)은 'left' 가 되지 않고 committed (리뷰1 P1-1 반례 · 리뷰2 P1-1 · 리뷰3 P1-1 - 과도 3프레임이라 옛 계약이면 185242_423 에서 left).
# 분류기 C 단계 5 (2026-12-01) 부터 09-21 과도 3프레임은 위치 표본이 미정(자료 S062 시계 · S063 · S064 조각)이라 무장 해제가 없어도 떠남 뒤 필드 2연속이 없어 left 가 나지 않습니다 -
# 이 세 재생은 '끊김 뒤 입장이 committed' 결과는 그대로 재지만 무장 해제의 미끼는 잃었고, 그 미끼는 행동 하니스(test_abyss_party_member X-M4 · B20 · X-M10(a′) · X-M11(a′))의
# 남은 오판(T008) 과도 변형이 지킵니다
$rE = Invoke-TransitionReplay (@('event:leave-sent', (F29 '210521_682'), 'event:interrupt') + $entry0921)
$rH = Invoke-TransitionReplay (@('event:leave-sent', (F29 '210521_682'), 'event:sweep') + $entry0921)
$rI = Invoke-TransitionReplay (@('event:leave-sent', (F29 '212409_212'), 'event:probe-sent') + $entry0921)
Check-Equal "전이 재생(마) 나가기 → 로딩 → 끊김(interrupt) → 09-21 입장: committed, 그 사이 left 0" ("$($rE.Result)/$([int]($rE.Verdicts -match 'left'))") 'committed/0'
Check-Equal "전이 재생(아) 나가기 → 로딩 → 스윕 참 회전(sweep) → 09-21 입장: committed, 그 사이 left 0" ("$($rH.Result)/$([int]($rH.Verdicts -match 'left'))") 'committed/0'
Check-Equal "전이 재생(자) 나가기 → 접힌 패널(무장 유지) → 재펼침 탐침 전송(probe-sent) → 09-21 입장: committed, 그 사이 left 0" ("$($rI.Result)/$([int]($rI.Verdicts -match 'left'))") 'committed/0'
# (바)(사) 전송 없이 입장 (09-21 · 09-29 3판): 입장 과도 2.1초 < W - 'stayed-field' 없이 committed
$rF = Invoke-TransitionReplay $entry0921
$rG = Invoke-TransitionReplay @((F29 '211239_838'), (F29 '211240_867'), (F29 '211241_933'), (F29 '211242_966'), (F29 '211244_025'))
Check-Equal "전이 재생(바)(사) 전송 없는 입장 09-21·09-29: committed, stayed-field 0" ("$($rF.Result)/$($rG.Result)/$([int](($rF.Verdicts + $rG.Verdicts) -match 'stayed'))") 'committed/committed/0'
if ($script:sourceBitmap) { $script:sourceBitmap.Dispose() }

foreach ($key in ($stats.Keys | Sort-Object)) {
  $s = $stats[$key]
  $badNote = $(if ($s.Bad.Count -gt 0) { ' / 불일치: ' + ($s.Bad -join ',') } else { '' })
  Check-Equal ("$key ($($s.Ok)/$($s.All)$badNote)") $s.Ok $s.All
}
# 구현 단위 ③: 짝이 기대와 다른 프레임의 실제 값 (불일치가 있을 때만 - 위 FAIL 줄의 라벨에 값을 붙여 보여 줌)
if ($pairMismatchNotes.Count -gt 0) { '참고 ③ 짝 불일치: ' + ($pairMismatchNotes -join ' | ') }
# 분류기 C 단계 5: 오독 · 입장 과도 · 필드 프레임의 분류 · 위치 표본 · 판독문 (늘 - 남은 오판 목록 $memberRemainField 의 근거)
'참고 위치 표본(분류기 C 단계 5): ' + ($memberLocationNotes -join ' | ')
$coverage = @('준비 패널 → 패널 종류 ready', '접힌 패널 → 판정 참, 패널 종류 none', '파티원 보상 → 판정 참, 3버튼 거짓, 패널 none, 접힌 패널 거짓', '권장 인원 팝업 → 판정 참, 3버튼 거짓') |
  ForEach-Object { if ($stats.ContainsKey($_)) { $stats[$_].All } else { 0 } }
# ⑥e 설계 5.3: 준비 패널 15+8 · 접힌 패널 3+7 · 파티원 보상 5+3 · 팝업 5
Check-Equal '재생 범위: 준비 패널 23 · 접힌 패널 10 · 파티원 보상 8 · 팝업 5 프레임을 모두 거침' ($coverage -join '/') '23/10/8/5'
$newKinds = @('ready-field', 'entry-occluded', 'item-popup', 'leave-loading', 'field-arrival', 'inside-misread', 'field', 'entry-loading', 'dungeon-arrival', 'entry-misread', 'inside-cutscene', 'member-matching')
Check-Equal '재생 범위(⑥e 새 범주): 필드 위 준비 4 · 가린 접힘 2 · 아이템 확인 1 · 퇴장 로딩 8 · 필드 도착 2 · 던전 안 오독 5 · 필드 6 · 입장 로딩 17 · 던전 도착 3 · 입장 과도 4 · 컷신 5 · 파티원 재매칭 22' (($newKinds | ForEach-Object { [int]$kindCounts[$_] }) -join '/') '4/2/1/8/2/5/6/17/3/4/5/22'
# 구현 단위 ③ (명세 3.3 PR6): 짝 단언이 전 프레임을 돌았는지 - 판독문·짝 두 키의 All = 프레임 수, 범주 개수, 갈래 서명 키 All
# (짝 단언을 'reward3' 갈래 안에만 두는 변이면 짝 키 All 이 7, 갈래의 서명 단언을 지우는 변이면 그 키 All 이 0 이 됩니다)
$pairCoverage = @($pairTextKey, $pairExpectKey, $pairOverlayKey, $pairNetKey, $pairRenderKey) | ForEach-Object { if ($stats.ContainsKey($_)) { $stats[$_].All } else { 0 } }
Check-Equal "재생 범위(③ 짝): 판독문·짝 키 All = 프레임 수 $($frames.Count) · 오버레이 서명 키 2 · 네트워크 팝업 서명 키 1 · 1908 렌더 키 2" ($pairCoverage -join '/') "$($frames.Count)/$($frames.Count)/2/1/2"
Check-Equal '재생 범위(③ 범주): 3버튼 보상 7 · 선택 화면 오버레이 2 · 네트워크 불안정 팝업 1 · 1908 렌더 3버튼 보상 2' ((@('reward3', 'overlay', 'net-popup', 'reward3-render') | ForEach-Object { [int]$kindCounts[$_] }) -join '/') '7/2/1/2'
# 구현 단위 ⑤b1: '다른 던전 가기' 대기 분류 단언이 범주의 전 프레임을 돌았는지 (키 All = 범주 프레임 수)
$otherCoverage = @($otherWaitExpect.Keys | Sort-Object | ForEach-Object { $otherKey = ("⑤b1 other 대기 분류: {0} → {1}" -f $_, $otherWaitExpect[$_]); '{0}={1}' -f $_, $(if ($stats.ContainsKey($otherKey)) { $stats[$otherKey].All } else { 0 }) }) -join ' · '
Check-Equal '재생 범위(⑤b1 other 분류): 접힌 패널 10 · 재매칭 2 · 오버레이 2 · 준비 패널 23 · 3버튼 보상 7 · 1908 렌더 2' $otherCoverage 'entry=10 · matching=2 · overlay=2 · ready=23 · reward3=7 · reward3-render=2'
Check-Equal '재생 중 나가기 헬퍼 진단 캡처(미검출 정지) 0회' $script:diagCalls 0

# ── 3-2. ⑤b4 관측 0 전이 표 대조 - 보관 프레임 (구현 명세 ⑤b4 3.4 끝 행 · B-13) ─────────────────────────────
# tests\test_abyss_party_leader.ps1 §10 의 관측 0 전이 표(프레임마다 하단 판독문 · '다시 하기' · '다른 던전 가기' 점 · S · 패널 종류 · HUD · 추적기 · 스윕 참 · 재입장 대기
# 분류)는 그 테스트가 OCR 없이 원문 재입장 대기 · '다시 하기' 클릭 루프를 재생하는 입력입니다. 여기서는 표가 보관 프레임과 어긋나지 않는지를 '보관 프레임 → 원문 판독 →
# 표 값' 으로 지킵니다 - 표는 3-1 이 ④ 소스의 here-string 에서 읽은 그대로이고(사본 없음), 판독은 2절과 같은 PNG 대체 캡처 + 운영 함수입니다(짝 = Find-AbyssRewardButtonPair ·
# S 와 스태시 = Test-DungeonClearPrompt · 패널 = Get-AbyssPanelKind · HUD · 추적기(HUD 와 무관하게 한 번 - 표의 추적기 칸) · 스윕 = Invoke-PurchasePopupSweep 원문(클릭 ·
# 포커스 · 커서 · 대기 모의, exit 는 센티널) · 분류 = Resolve-AbyssHandoffStartScreen(추적기는 HUD 참일 때만 - 재입장 대기 ⑤ 판독과 같은 꼴 · 2026-11-28 분류기 C 호출부 단계 2 부터
# 재입장 대기 ⑧ 꼴: 추적기 판독 바로 뒤 지역값으로 원문 Resolve-AbyssLocationSample 을 돌려 HUD 보임 미정이면 -LocationUndecided 참 - 거울 글자는 3-1b)). 같은 파일을 여러 시각에
# 쓰는 줄(1908 다 올라온 무커서 프레임)은 한 번 읽어 그 줄 모두와 대조합니다. 보관 프레임이 하나라도 없으면 이 절만 SKIP (OCR 엔진이 없으면 2절이 먼저 SKIP 하고 끝남 -
# 표 · manifest 대조는 3-1 이 늘 돎. 판독문은 진리표 자산 - 규칙 문서 '실기 검증' 5)
if (($replayTableRows.Count -gt 0) -and ($replayTableHeader -ceq $replayTableColumns)) {
  $replayTableFiles = [ordered]@{}
  foreach ($replayRow in $replayTableRows) { if (-not $replayTableFiles.Contains($replayRow.file)) { $replayTableFiles[$replayRow.file] = $true } }
  $replayMissing = @(@($replayTableFiles.Keys) | Where-Object { -not (Test-Path -LiteralPath (Join-Path $abyssDir $_)) })
  if ($replayMissing.Count -gt 0) {
    "SKIP 보존 캡처가 없어 ⑤b4 관측 0 전이 표 대조를 건너뜁니다: $(Join-Path $abyssDir $replayMissing[0]) (없는 파일 $($replayMissing.Count)/$($replayTableFiles.Count))"
  } else {
    # 스윕 · 재입장 대기 분류 운영 함수 (스윕이 부르는 팝업 닫기 넷 · 재시작 안내 판정 · 협동 미션 보드 · 네트워크 재시도 단어 - 나머지 판독 함수는 2절에서 올림)
    # 위치 표본 분류기 넷과 상수 여섯(재입장 대기 ⑧ 이 부르는 Resolve-AbyssLocationSample 과 그 조각 · 범위 함수)은 2절 앞에서 올립니다(분류기 C 단계 5 - 2절 거울도 씀)
    # 진행 불가 화면 셋(순수 판정 · 화면 판정 · 정지 문구 - 2026-12-07)도 실물로 올립니다: 원문 스윕이 재시작 검사 뒤에 부르므로, 보관 프레임마다 실물 판정이 함께 돌아
    #   오탐이 나면 그 프레임의 '스윕 참' 칸이 'EXC:__EXIT__4' 로 드러납니다(자동 오탐 점검 - 무장은 아래 프레임마다 되돌림 줄이 맞춤)
    foreach ($name in @('Resolve-AbyssHandoffStartScreen', 'Test-GameRestartPopup', 'Close-CoopMissionScreen', 'Close-CoopMissionBoardScreen', 'Close-WeeklyCoopResetPopup',
        'Close-NetworkUnstablePopup', 'Test-CoopMissionBoardVisible', 'Test-CoopMissionBoardTitle', 'Select-NetworkRetryWord',
        'Resolve-UnplayableScreenKind', 'Get-UnplayableScreenKind', 'Get-UnplayableStopReason')) {
      Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @($name)))
    }
    # 스윕의 exit(게임 재시작 안내 = 코드 4)는 센티널 throw 로 - 줄 단독 exit 수 = exit 토큰 수 · 바꾼 뒤 exit 토큰 0 (안 바뀌면 테스트 프로세스가 끝남)
    function Get-ExitTokenCount { param([string]$Text) $exitTokens = $null; $exitErrors = $null; [void][System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$exitTokens, [ref]$exitErrors); return @($exitTokens | Where-Object { $_.Kind -eq [System.Management.Automation.Language.TokenKind]::Exit }).Count }
    $sweepSource = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Invoke-PurchasePopupSweep'))
    $sweepExitLines = ([regex]::Matches($sweepSource, '(?m)^\s*exit \d+\s*$')).Count
    $sweepSentinel = $sweepSource -replace '(?m)^(\s*)exit (\d+)\s*$', '$1throw "__EXIT__$2"'
    $sweepExitAfter = Get-ExitTokenCount $sweepSentinel
    Check-Equal '⑤b4 표 대조 준비: 스윕 원문의 exit 를 센티널로 바꿈 (줄 단독 exit 수 = exit 토큰 수 · 바꾼 뒤 exit 토큰 0)' ('{0}/{1}' -f $sweepExitLines, $sweepExitAfter) ('{0}/0' -f (Get-ExitTokenCount $sweepSource))
    if ($sweepExitAfter -eq 0) {
      Invoke-Expression $sweepSentinel
      function Move-CursorOutsideGame { param($Game) }
      function Wait-UserYieldEnd { param($Game, [string]$Context) }
      # 진행 불가 화면 정지 전 그림은 기록만 (오탐이면 이 뒤 정지 문구 · exit 센티널로 그 프레임의 스윕 칸이 'EXC:__EXIT__4')
      function Save-UnplayableScreenDiagnostics { param($Game, [string]$Context) $script:logs += ('[진단 그림 모의] ' + $Context) }
      # 영역 셋 (위치 표본 분류기 상수 여섯은 2절 앞 캡처로 옮김 - 분류기 C 단계 5 · 못 찾으면 거기서 FAIL: 토큰 목록이 비면 '클리' · '들리어' 조각이 조용히 꺼지므로)
      #   진행 불가 화면의 대화 상자 영역(2026-12-07)은 실물 판정이 읽습니다 - 없으면 판정이 $null 색인으로 throw 해 스윕 칸이 'EXC:'
      foreach ($sourceVar in @('rgPopupClose', 'rgRestartPopup', 'rgUnplayableDialog')) {
        $assign = $sourceAst.Find({ param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq ('$' + $sourceVar)) }, $true)
        if (-not $assign) { "FAIL 본체에서 `$$sourceVar 정의를 찾지 못했습니다"; exit 1 }
        Invoke-Expression $assign.Extent.Text
      }
      $script:contentTag = '[어비스]'
      # 보관 프레임마다 한 번 - 원문 판독 (재입장 대기 ⑤ 와 같은 차례: S → 패널 → HUD → 추적기, 그 앞에 짝 · 뒤에 스윕)
      $replayReads = @{}
      foreach ($replayFile in @($replayTableFiles.Keys)) {
        Load-Frame $replayFile
        $pairNow = Find-AbyssRewardButtonPair -Game $null
        $promptNow = [bool](Test-DungeonClearPrompt -Game $null)
        $stashNow = [string]$script:lastClearPromptText
        $panelNow = [string](Get-AbyssPanelKind -Game $null)
        $hudNow = [bool](Test-HomeEndEscHud -Game $null)
        $questNow = [bool](Test-InDungeonQuest -Game $null)
        # 재입장 대기 ⑧ 의 거울 (분류기 C 호출부 단계 2 - 설계 v1.2 2절 '재입장 대기' 행 · 1.3): 분류 입력 판독문은 ⑤ 와 같이 추적기 판독 바로 뒤 지역값입니다(HUD 거짓이면
        #   빈 글 - 위 판독은 표의 추적기 칸을 채우느라 HUD 와 무관하게 하지만 분류 입력은 워커 꼴 그대로). 위치 표본이 HUD 보임 미정(빈 판독 · 던전 조각 · 던전 시계)이면 새 인자로
        #   넘겨 'hud-undecided' 가 됩니다. 세 자리의 글자는 3-1b 가 워커 원문과 맞춥니다. 새 인자가 없는 워커(단계 2 전)의 분류 함수는 예외 없이 그 인자를 버리고
        #   옛 'field' 를 돌려줍니다(CmdletBinding 없는 단순 함수는 모르는 이름을 $args 로 흘림 - 2026-11-28 RED 실행에서 확인) - 그 어긋남은 3-1b ③ · ④ 가 글자로 잡습니다.
        #   분류기 안의 예외(상수 캡처가 어긋난 IndexOf(null) 등)는 'EXC:' 로 남겨 분류 칸 대조가 FAIL 로 드러나게 합니다(스윕 칸과 같은 꼴 - 시험은 끝까지 돎)
        $trackerTextNow = $(if ($hudNow) { [string]$script:lastQuestTrackerText } else { '' })
        $locationSample = $null
        $classNow = [string]$(try {
            $locationSample = Resolve-AbyssLocationSample -Valid $true -HudVisible $hudNow -InDungeonQuest ($hudNow -and $questNow) -TrackerText $trackerTextNow
            Resolve-AbyssHandoffStartScreen -PromptVisible $promptNow -BottomText $stashNow -PanelKind $panelNow -HudVisible $hudNow -InDungeonQuest ($hudNow -and $questNow) `
              -LocationUndecided ($locationSample.State -eq 'hud-undecided')
          } catch { 'EXC:' + $_.Exception.Message })
        $locationNow = $(if ($null -ne $locationSample) { '{0}/{1}' -f $locationSample.State, $locationSample.Reason } else { '(없음)' })
        # 무장 되돌림(2026-12-07): 진행 불가 판정을 프레임마다 무장 상태로 시작 - 없으면 재생 차례 · 앞 프레임의 실패 등록에 따라 판정이 무장만 하고 '' 라 오탐 점검이 빔
        $script:clicks = @(); $script:logs = @(); $script:lastClickPerformed = $false; $script:lastClickSkipReason = ''; $script:unplayableArmSerial = $script:captureFailSerial
        $sweepNow = [string]$(try { [bool](Invoke-PurchasePopupSweep -Game $null) } catch { 'EXC:' + $_.Exception.Message })
        # location · tracker 는 대조 칸이 아닙니다(표에 그 칸이 없음) - 분류 칸 불일치 꼬리에 붙여 바뀐 칸의 위치 표본 · 판독문을 보여 줌
        $replayReads[$replayFile] = @{ bottom = [string]$pairNow.Text; stash = $stashNow; retry = (Format-PairPoint $pairNow.Retry); other = (Format-PairPoint $pairNow.Other); prompt = [string]$promptNow
          panel = $panelNow; hud = [string]$hudNow; quest = [string]$questNow; sweep = $sweepNow; class = $classNow; location = $locationNow; tracker = $trackerTextNow }
      }
      if ($script:sourceBitmap) { $script:sourceBitmap.Dispose() }
      # 칸마다 대조 (스태시는 표의 하단 판독문 칸과 - 재생의 S 판독 스텁이 그 칸을 스태시로 씀)
      $replayColumnLabels = [ordered]@{ 'bottom' = '하단 판독문(짝 판독문)'; 'stash' = 'S 판독 스태시(공백 제거) = 하단 판독문'; 'retry' = "'다시 하기' 점"; 'other' = "'다른 던전 가기' 점"
        'prompt' = 'S(클리어 문구)'; 'panel' = '패널 종류'; 'hud' = 'HUD'; 'quest' = '추적기'; 'sweep' = '스윕 참'; 'class' = '재입장 대기 ⑧ 분류(위치 표본 미정 인자 포함 - 분류기 C 단계 2)' }
      foreach ($replayColumn in @($replayColumnLabels.Keys)) {
        $tableColumn = $(if ($replayColumn -eq 'stash') { 'bottom' } else { $replayColumn })
        $columnMismatches = @(foreach ($replayRow in $replayTableRows) {
            $readValue = [string]$replayReads[$replayRow.file][$replayColumn]
            # 분류 칸 불일치는 그 프레임의 위치 표본(상태/사유)과 분류 입력 판독문을 꼬리에 붙입니다 - 표를 다시 채울 때의 근거
            $classTail = $(if ($replayColumn -eq 'class') { ' (위치 표본 {0} · 판독문 [{1}])' -f $replayReads[$replayRow.file]['location'], $replayReads[$replayRow.file]['tracker'] } else { '' })
            if ($readValue -cne [string]$replayRow[$tableColumn]) { '{0}@{1}:[{2}]≠[{3}]{4}' -f $replayRow.set, $replayRow.time, $readValue, $replayRow[$tableColumn], $classTail }
          })
        $mismatchNote = $(if ($columnMismatches.Count -gt 0) { ' / 불일치: ' + (($columnMismatches | Select-Object -First 4) -join ' · ') } else { '' })
        Check-Equal ("⑤b4 관측 0 전이 표 대조 - {0}: 표 {1}줄(보관 프레임 {2}장) = 원문 판독{3}" -f $replayColumnLabels[$replayColumn], $replayTableRows.Count, $replayTableFiles.Count, $mismatchNote) $columnMismatches.Count 0
      }
    }
  }
}

if ($fails -gt 0) { "FAIL: $fails 건"; exit 1 }
"OK: 전부 통과"
exit 0
