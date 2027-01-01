# 생활(채집) 워커 판정 진리표 + 사이클 시뮬레이션 + 배선 가드 (v2.0.0 - 2026-08-05)
# 실측 근거: 던전이미지\생활\흐름캡처 9장 오프라인 OCR 재현(전체 통과)에서 얻은
# 실제 판독 문자열을 진리표 입력으로 사용합니다 (깨짐 사례 포함).
$fails = 0

$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')

function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -eq "$Expect") { "OK   {0}: {1}" -f $Name, $Actual }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $Actual, $Expect; $script:fails++ }
}

# ── 본체에서 순수 판정 함수/데이터 추출 ──
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath `
    -Names @('Wait-LifeNextRead', 'Confirm-LifeGameFront', 'Get-InputSkipText', 'Get-LifeNormalizedName', 'Test-LifeNameMatches', 'Get-LifeRepairedTexts', 'Get-LifeQuestOwner', 'Get-LifeAllTargetNames', 'Test-LifeBodyNameAmbiguous', 'Get-LifeDetailVerdict', 'Get-LifeDetailTitleFromWords', 'Get-LifeDetailLabelIndex', 'Test-LifeDetailHasLabel', 'Get-LifeTitleFromDetailText', 'Get-LifeTitleVerdictFromDetail', 'Get-LifeConsensusVerdict', 'Get-LifeProgressValue', 'Get-LifeQuestGoalValue', 'Get-LifeQuestGoalConsensus', 'Test-LifeGatherCutShort', 'Get-LifeTitleStripRegion', 'Test-LifeTitleNameMatches', 'Get-LifeTitleVerdict', 'Get-LifeRequiredLevel', 'Test-CaptureRecovered', 'Format-LifeMissingItemNotice', 'Get-LifeMissingItemName', 'Get-LifeMissingItemGuide', 'Get-KoreanObjectParticle', 'Select-LifeFindNearestWord', 'Test-LifeQuestFragments', 'Get-LifeQuestConceptHits', 'Get-LifeQuestCompactMatch', 'Get-LifeQuestOwnerText', 'Get-LifeQuestState', 'Get-LifeQuestCountText', 'Get-LifeTargetRows', 'Get-LifeTargetRowByOrder', 'Find-LifeTargetScan', 'Test-LifeListAtTop', 'Test-LifeTitleExplicitVariant', 'Test-LifeWindowClosePixels')) {
  Invoke-Expression $definition
}
function Get-ConfigValue { param([object]$Root, [string[]]$Path, $Default) return $Default }
$config = $null
$sourceTokens = $null; $sourceAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$sourceTokens, [ref]$null)
foreach ($varName in @('lifeSkillMenuTable', 'lifeTargetVariants', 'lifeTitleVariants', 'lifeNameRepairPairs', 'lifeDetailLabelFragments', 'lifeDetailLabelMaxIndex', 'lifeDetailDescSignatures', 'rgLifeStats', 'rgLifeTargetList', 'rgLifeDetail', 'rgLifeQuestTracker', 'rgLifeQuestWide', 'lifeListRowGap', 'lifeListFirstRowY')) {
  $assign = $sourceAst.Find({
      param($node)
      ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and
      ($node.Left.Extent.Text -eq ('$' + $varName))
    }, $true)
  if (-not $assign) { "FAIL 본체에서 `$$varName 정의를 찾지 못했습니다"; $fails++; continue }
  Invoke-Expression $assign.Extent.Text
}
$ocrKoreanEngine = $null

# ── ① 대상 이름 매칭 진리표 (공백 제거 정확 일치 + 실측 이형) ──
Assert-Case '이름: 정확 일치' (Test-LifeNameMatches -RowText '사과나무' -TargetName '사과나무') 'True'
Assert-Case '이름: 공백 정규화 (설정 쪽 공백)' (Test-LifeNameMatches -RowText '사과나무' -TargetName '사과 나무') 'True'
Assert-Case '이름: 실측 이형 읽힌거미줄→얽힌 거미줄' (Test-LifeNameMatches -RowText '읽힌거미줄' -TargetName '얽힌 거미줄') 'True'
Assert-Case '이름: 실측 이형 읽힌거미좋 (s5)' (Test-LifeNameMatches -RowText '읽힌거미좋' -TargetName '얽힌거미줄') 'True'
Assert-Case '이름: 실측 이형 ÅI과나무 (s3)' (Test-LifeNameMatches -RowText 'ÅI과나무' -TargetName '사과나무') 'True'
Assert-Case '이름: 다른 대상 거부' (Test-LifeNameMatches -RowText '차나무' -TargetName '사과나무') 'False'
Assert-Case '이름: 부분 일치 거부 (정확 일치 요구)' (Test-LifeNameMatches -RowText '사과나무숲' -TargetName '사과나무') 'False'
Assert-Case '이름: 빈 행 거부' (Test-LifeNameMatches -RowText '' -TargetName '사과나무') 'False'

# ── ①a 퀘스트 트래커 소유 판정 (2026-08-07 감사) ──
# 단순 부분 문자열 비교는 형제 대상을 자기 것으로 인수합니다. 실제 피해가 양방향이라 위험합니다:
#  '우물' 퀘스트를 목표 '물' 이 인수 → 빈 사이클을 완료로 계상
#  자기 퀘스트를 못 알아보면 → 3분 대기 후 exit 4 로 무인 반복 전체 정지
$dailyOrderQ = @('둥지', '거미줄', '물', '우물', '젖소', '사과 나무', '차나무', '거미줄 뭉치', '헤이즐넛', '얽힌 거미줄')
$woodOrderQ = @('나무', '뾰족 나무', '굵은 나무', '쓸 만한 나무', '갑옷 나무', '어스름 나무', '벼락 나무', '흰 껍질 나무')
$insectOrderQ = @('빛 무리', '설원 빛 무리', '곤충 무리', '고요한 빛 무리', '따스한 빛 무리', '차가운 빛 무리', '삭막한 곤충 무리', '황폐한 곤충 무리', '일렁이는 빛 무리')
Assert-Case '소유: 우물 퀘스트는 우물 (목표 물이 가로채면 안 됨)' `
  (Get-LifeQuestOwner -QuestText '채집 장소 탐색 우물 채집 0/1' -Order $dailyOrderQ) '우물'
Assert-Case '소유: 물 퀘스트는 물' (Get-LifeQuestOwner -QuestText '채집 장소 탐색 물 채집 0/1' -Order $dailyOrderQ) '물'
Assert-Case '소유: 얽힌 거미줄은 거미줄이 아님 (긴 이름 우선)' `
  (Get-LifeQuestOwner -QuestText '채집 장소 탐색 얽힌 거미줄 채집 2/10' -Order $dailyOrderQ) '얽힌 거미줄'
Assert-Case '소유: 거미줄 뭉치도 거미줄이 아님' `
  (Get-LifeQuestOwner -QuestText '채집 장소 탐색 거미줄 뭉치 채집 2/10' -Order $dailyOrderQ) '거미줄 뭉치'
Assert-Case '소유: 뾰족 나무는 나무가 아님' `
  (Get-LifeQuestOwner -QuestText '채집 장소 탐색 뾰족 나무 채집 1/10' -Order $woodOrderQ) '뾰족 나무'
Assert-Case '소유: 깨진 이름도 공통 치환으로 인식 (빛부리 → 빛 무리)' `
  (Get-LifeQuestOwner -QuestText '채집 장소 탐색 빛부리 채집 4/10' -Order $insectOrderQ) '빛 무리'
Assert-Case '소유: 복합 깨짐 (황폐한곤춤부리)' `
  (Get-LifeQuestOwner -QuestText '채집 장소 탐색 황폐한곤춤부리 채집 4/10' -Order $insectOrderQ) '황폐한 곤충 무리'
Assert-Case '소유: 등록된 이형 (등지 → 둥지)' `
  (Get-LifeQuestOwner -QuestText '채집 장소 탐색 등지 채집 0/10' -Order $dailyOrderQ) '둥지'
Assert-Case '소유: 이름이 통째로 깨지면 미확정 (빈 문자열)' `
  (Get-LifeQuestOwner -QuestText '채집 장소 탐색 丁亞 채집 0/10' -Order $dailyOrderQ) ''
Assert-Case '소유: 빈 판독은 미확정' (Get-LifeQuestOwner -QuestText '' -Order $dailyOrderQ) ''
Assert-Case '치환사본: 원문 + 규칙별 + 전부적용' `
  ((Get-LifeRepairedTexts -Text '황폐한곤춤부리') -join '|') '황폐한곤춤부리|황폐한곤춤무리|황폐한곤충부리|황폐한곤충무리'

# ── ①b 상세 팝업 판정 진리표 (2차 실기 22:51 실측: '채집물' → '자|집물' 깨짐) ──
Assert-Case '상세: 시연 정상 판독 → match' (Get-LifeDetailVerdict -DetailText '사과나무채집물일상채집레벨1이상달콤한' -TargetName '사과 나무') 'match'
Assert-Case "상세: 실기 깨짐 '자|집물' → match (잔여 2자 흡수)" (Get-LifeDetailVerdict -DetailText '사과나무자|집물일상채집레벨1이상' -TargetName '사과나무') 'match'
Assert-Case "상세: 깨짐 '재집물' → match (잔여 1자 흡수)" (Get-LifeDetailVerdict -DetailText '사과나무재집물일상재집' -TargetName '사과나무') 'match'
Assert-Case '상세: 다른 대상 팝업 → wrong-target' (Get-LifeDetailVerdict -DetailText '차나무채집물일상채집레벨10이상' -TargetName '사과나무') 'wrong-target'
Assert-Case '상세: 긴 이름 다른 대상은 접두로 오인 금지 (2자 제한)' (Get-LifeDetailVerdict -DetailText '거미줄뭉치채집물일상채집' -TargetName '거미줄') 'wrong-target'
# 목록 대조 판정 (2026-08-06 라운드 3: '화살꽃'→'호b살꽃' 이 한글비율 0.8 경계에 걸려
# 오클릭 오판 → 목록에 실제로 있는 다른 대상과 일치할 때만 wrong-target)
$herbOrder = @('허브', '블러디 허브', '화살꽃', '마나 허브', '새록 버섯')
Assert-Case "상세: 깨진 제목 '호b살꽃' + 목록 대조 → match (이형 등록분)" `
  (Get-LifeDetailVerdict -DetailText '호b살꽃채집물약초채집레벨1이상화살것모양의노란꽃.' -TargetName '화살꽃' -Order $herbOrder) 'match'
# 리뷰 블로커 반례: 라벨 '집물' 때문에 1글자 대상 '물'이 모든 팝업과 일치하던 사고
$dailyOrder = @('둥지', '거미줄', '물', '우물', '젖소', '사과 나무', '차나무', '거미줄 뭉치', '헤이즐넛', '얽힌 거미줄')
Assert-Case "상세: 목표 '물' + 젖소 팝업 → wrong-target (본문 구제 오작동 방지)" `
  (Get-LifeDetailVerdict -DetailText '젖소채집물일상채집레벨1이상얼룩덜룩한무늬가특징인젖소.' -TargetName '물' -Order $dailyOrder) 'wrong-target'
Assert-Case "상세: 목표 '물' + 우물 팝업 → wrong-target" `
  (Get-LifeDetailVerdict -DetailText '우물채집물일상채집레벨1이상깨끗한지하수를모아둔곳.' -TargetName '물' -Order $dailyOrder) 'wrong-target'
Assert-Case "상세: 목표 '거미줄' + 거미줄 뭉치 팝업 → wrong-target (접두 축소 오인 방지)" `
  (Get-LifeDetailVerdict -DetailText '거미줄뭉치채집물일상채집레벨1이상' -TargetName '거미줄' -Order $dailyOrder) 'wrong-target'
Assert-Case "상세: 목표 '물' + 물 팝업 → match" `
  (Get-LifeDetailVerdict -DetailText '물채집물일상채집레벨1이상깨끗한물.' -TargetName '물' -Order $dailyOrder) 'match'
# ②.5 설명문 시그니처 (2026-08-14 네이티브 1908 실사고 - 물 3회전 소진): 제목이 통째로
# 소실된 물 팝업을 설명문 고유 조각('마실수있는맑은물')으로 확정한다. 실측 판독 원문 그대로.
Assert-Case "상세: 실측 제목 소실 물 팝업 → match (설명문 시그니처)" `
  (Get-LifeDetailVerdict -DetailText '0채집물일상채집레벨1이상마실수있는맑은물.빈병으로물을뜰수있다.가까운위치찾기0' -TargetName '물' -Order $dailyOrder) 'match'
# 오탐 가드: '빈병으로물을뜰수있다'는 우물 실측 설명에도 있어 시그니처로 등록하면 안 된다.
# 등록 조각을 그쪽으로 바꾸면 이 케이스가 잡는다 (우물 팝업이 목표 '물'에 match 가 됨).
Assert-Case "상세: 제목 깨진 우물 팝업 + 목표 '물' → unreadable (빈병 조각 미등록 가드)" `
  (Get-LifeDetailVerdict -DetailText '丁亞치|집물일상채집레벨1이상깨끗한지하수를모아둔곳.빈병으로물을뜰수있다.' -TargetName '물' -Order $dailyOrder) 'unreadable'
# ── text 행 근거 한정 제목 전용 이형 조기 확정 (2026-08-22 - s4 재판독 생략 ~2초/사이클.
#    실측: 개발 PC 1908 광석 캐기 6사이클 전부 s3 상세가 '도과口H자|집물…'로 동일 -
#    Codex 설계: -AllowTitleVariants 스위치는 text 행 근거 호출부만 켬, order 계열 금지) ──
$miningOrder = @('광맥', '철 광맥', '은 광맥', '석탄 광맥', '동 광맥', '백동 광맥', '백금 광맥')
$dongDetail = '도과口H자|집물광석개기레벨10이상동이섞인단단한돌무더기.곡괭이로동광석을갤수있다.[사냥터]여신의뜰,구름황야가까운위치찾기0'
Assert-Case "상세: 실측 '도과口H' + 스위치 켬 → match (제목 전용 이형 조기 확정)" `
  (Get-LifeDetailVerdict -DetailText $dongDetail -TargetName '동 광맥' -Order $miningOrder -AllowTitleVariants) 'match'
Assert-Case "상세: 같은 판독 + 스위치 끔 → unreadable (order 계열 기존 계약 불변)" `
  (Get-LifeDetailVerdict -DetailText $dongDetail -TargetName '동 광맥' -Order $miningOrder) 'unreadable'
Assert-Case "상세: 같은 판독 + 목표 '철 광맥' + 스위치 켬 → match 아님 (이형 대상 오인 금지)" `
  ((Get-LifeDetailVerdict -DetailText $dongDetail -TargetName '철 광맥' -Order $miningOrder -AllowTitleVariants) -eq 'match') 'False'
Assert-Case "제목 이형: '도과口H' → '동 광맥' 일치 (등록·정규화 무결)" `
  (Test-LifeTitleNameMatches -Title '도과口H' -TargetName '동 광맥') 'True'
# 배선: 스위치는 text 행 근거 호출부만 켠다 (order 계열이 켜면 링크 게이트 우회 - 금지)
$titleVariantWiringText = [IO.File]::ReadAllText((Join-Path $projectRoot 'mabinogi_run_once.ps1'))   # $workerText 는 이 지점보다 아래(1199행)에서 정의됨
Assert-Case '배선: -AllowTitleVariants 는 text 행 근거 조건부 전달 1곳 (무조건 켬 없음)' `
  (('{0}/{1}' -f [regex]::Matches($titleVariantWiringText, "-AllowTitleVariants:\(\`$targetRowSource -eq 'text'\)").Count,
    [regex]::Matches($titleVariantWiringText, '-AllowTitleVariants:\(').Count)) '1/1'

# ── 사이클 오버헤드 절감 배선 (2026-08-22 - Codex 상호 검토 5건. 경계 원칙: 양성 신호의
#    조기 확인·이미 얻은 증거의 재사용만 허용, '없음' 부정 증거의 확인 간격은 불변) ──
Assert-Case '배선: 전면 게이트 5곳 (기존 2 + 2026-08-22 무조건 전면화 교체 3 - 생활 스킬/셀/행 클릭)' `
  ([regex]::Matches($titleVariantWiringText, 'if \(-not \(Confirm-LifeGameFront -Game \$Game\)\) \{ return \$false \}').Count) 5
$infoDelayMatch = [regex]::Match($titleVariantWiringText, 'foreach \(\$infoDelayMs in @\(([^)]+)\)\)')
$infoDelays = @($infoDelayMatch.Groups[1].Value -split ',' | ForEach-Object { [int]$_.Trim() })
Assert-Case '배선: 내 정보 폴 재배분 - 5회·총 4500ms 예산 보존 + 첫 확인 450ms 전진' `
  (('{0}/{1}/{2}' -f $infoDelays.Count, ($infoDelays | Measure-Object -Sum).Sum, $infoDelays[0])) '5/4500/450'
Assert-Case '배선: 알려진 화면 판정은 HUD 최우선 (필드 시작의 어비스 OCR 생략)' `
  ([bool]($titleVariantWiringText -match 'Test-HomeEndEscHud -Game \$Game\) \{ return \$true \}\r?\n\s*if \(Test-AbyssSelectionScreen -Game \$Game\)')) 'True'
Assert-Case '배선: 잔존 창 후조건은 클릭 경로만 재판독 (정상 경로 중복 제거)' `
  ([bool]($titleVariantWiringText -match 'if \(\$lifeWindowStillOpen\) \{\r?\n\s*\$lifeWindowStillOpen = \(\(Test-LifeWindowOpen')) 'True'
Assert-Case '배선: 수량 파싱은 저장 원문 우선 + 실패 시 재판독 폴백' `
  (($titleVariantWiringText -match '\$savedNarrow = \[string\]\$\(if \(\$script:lifeQuestStateEvidence\)') -and
   ($titleVariantWiringText -match '\$savedMatches\.Count -gt 0[\s\S]{0,220}\$questText = \(Get-GameRegionOcrText')) 'True'
Assert-Case '배선: 초기 소유자 판독도 저장 원문 우선 + 공백 시 재판독 폴백' `
  (($titleVariantWiringText -match '\$initialQuestText = \[string\]\$\(if \(\$script:lifeQuestStateEvidence\)') -and
   ($titleVariantWiringText -match 'if \(-not \$initialQuestText\) \{')) 'True'

# ① 우선순위 가드: 또렷한 다른 제목은 시그니처보다 먼저 차단돼야 한다 (합성 문자열 -
# 시그니처 검사가 ① 앞으로 이동하는 변이를 잡기 위한 순서 계약)
Assert-Case "상세: 또렷한 우물 제목 + 본문에 물 시그니처 → wrong-target (① 우선)" `
  (Get-LifeDetailVerdict -DetailText '우물채집물일상채집레벨1이상마실수있는맑은물.' -TargetName '물' -Order $dailyOrder) 'wrong-target'
# 교차 가드: 시그니처는 등록 대상('물')에만 효력 - 물 팝업이 목표 '우물'을 통과시키지 않는다
Assert-Case "상세: 제목 소실 물 팝업 + 목표 '우물' → unreadable (시그니처 교차 오염 없음)" `
  (Get-LifeDetailVerdict -DetailText '0채집물일상채집레벨1이상마실수있는맑은물.빈병으로물을뜰수있다.가까운위치찾기0' -TargetName '우물' -Order $dailyOrder) 'unreadable'
# 우물 시그니처 (2026-08-14 18:26 실사고 - 근거 index + 제목 소실 + 스킬명 '일상치1집' 깨짐
# 으로 3회전 소진). 판독 원문 그대로 - 시그니처('깨끗한지하수를모아둔곳')가 우물을 확정한다.
Assert-Case "상세: 실측 제목 소실 우물 팝업 → match (설명문 시그니처)" `
  (Get-LifeDetailVerdict -DetailText '채집물일상치1집레벨1이상깨끗한지하수를모아둔곳.빈병으로물을뜰수있다.가까운위치찾기' -TargetName '우물' -Order $dailyOrder) 'match'
Assert-Case "상세: 같은 우물 팝업 + 목표 '물' → unreadable (교차 오염 없음)" `
  (Get-LifeDetailVerdict -DetailText '채집물일상치1집레벨1이상깨끗한지하수를모아둔곳.빈병으로물을뜰수있다.가까운위치찾기' -TargetName '물' -Order $dailyOrder) 'unreadable'
Assert-Case "상세: 목표 '거미줄' + 거미줄 팝업 → match" `
  (Get-LifeDetailVerdict -DetailText '거미줄채집물일상채집레벨1이상' -TargetName '거미줄' -Order $dailyOrder) 'match'
Assert-Case '상세: 목록의 다른 대상과 일치 → wrong-target' `
  (Get-LifeDetailVerdict -DetailText '마나허브채집물약초채집레벨1이상' -TargetName '화살꽃' -Order $herbOrder) 'wrong-target'
Assert-Case '상세: 목록 밖 깨짐 제목 → unreadable (확정 보류)' `
  (Get-LifeDetailVerdict -DetailText '샤OO초채집물약초채집' -TargetName '화살꽃' -Order $herbOrder) 'unreadable'
# 제목 깨짐 vs 오클릭 구분 (전수 배치 01:04 실측 - 깨진 제목을 오클릭으로 확정하던 사고)
# 2026-08-14 계약 변화: 아래 문자열은 진짜 우물 팝업 판독이라 시그니처 등록 후 match 가
# 정답이 됐다 (원래 목적 = 깨진 제목을 오클릭으로 '확정'하지 않는 것 - wrong-target 만
# 아니면 지켜짐. unreadable 시절보다 강한 판정)
Assert-Case "상세: 실기 깨짐 '丁亞'(한글 0자) → match (시그니처, 오클릭 확정 아님)" `
  (Get-LifeDetailVerdict -DetailText '丁亞치|집물일상채집레벨1이상깨끗한지하수를모아둔곳.빈병으로물을뜰수있다.' -TargetName '우물') 'match'
Assert-Case "상세: 실기 깨짐 'C0자' 이지만 본문에 '젖소' → match (본문 구제)" `
  (Get-LifeDetailVerdict -DetailText 'C0자|집물일상새집레벨1이상얼룩덜룩한무늬)특징인젖소.빈병으로신선한우유를' -TargetName '젖소') 'match'
Assert-Case '상세: 한 글자 제목 → unreadable (오클릭 확정 보류)' (Get-LifeDetailVerdict -DetailText '亞집물일상채집' -TargetName '우물') 'unreadable'
Assert-Case '상세: 또렷한 한글 제목 + 본문 무관 → wrong-target 유지' `
  (Get-LifeDetailVerdict -DetailText '얼음채집물광석캐기레벨1이상차가운얼음덩어리.' -TargetName '석탄 광맥') 'wrong-target'
Assert-Case '상세: 긴 이름 + 깨짐도 자기 대상은 match' (Get-LifeDetailVerdict -DetailText '거미줄뭉치자|집물일상채집' -TargetName '거미줄 뭉치') 'match'
Assert-Case "상세: 실기 깨짐 '혼!껍질나무' (흰→혼! + 자| 잔여) → match" (Get-LifeDetailVerdict -DetailText '혼!껍질나무자|집물나무베기레벨32이상' -TargetName '흰 껍질 나무') 'match'
Assert-Case '상세: 라벨 없음(팝업 미표시) → no-label' (Get-LifeDetailVerdict -DetailText '' -TargetName '사과나무') 'no-label'

# ── ①b-1 본문 근거의 모호성 (2026-08-07 감사 high) ──
# 팝업 본문은 '이름 → 채집물 → 스킬명 레벨 N 이상 → 설명' 이라 **항상 스킬 이름**이 들어갑니다.
# 목표가 스킬명의 일부이거나 다른 대상이 목표를 통째로 품으면 본문 포함은 아무것도 증명 못 함.
$woodOrder = @('나무', '뾰족 나무', '굵은 나무', '쓸 만한 나무', '갑옷 나무', '어스름 나무', '벼락 나무', '흰 껍질 나무')
$miningOrder = @('광맥', '철 광맥', '얼음', '석탄 광맥', '동 광맥', '백동 광맥', '은 광맥', '운철 광맥', '백금 광맥')
$insectOrder = @('빛 무리', '설원 빛 무리', '곤충 무리', '고요한 빛 무리', '따스한 빛 무리', '차가운 빛 무리', '삭막한 곤충 무리', '황폐한 곤충 무리', '일렁이는 빛 무리')
Assert-Case "모호성: '나무'는 스킬명 '나무 베기'에 포함 → 모호" `
  (Test-LifeBodyNameAmbiguous -Name '나무' -Order $woodOrder -SkillName '나무 베기') 'True'
Assert-Case "모호성: '광맥'은 다른 대상('철 광맥')이 품음 → 모호" `
  (Test-LifeBodyNameAmbiguous -Name '광맥' -Order $miningOrder -SkillName '광석 캐기') 'True'
Assert-Case "모호성: '빛 무리'는 '설원 빛 무리'가 품음 → 모호" `
  (Test-LifeBodyNameAmbiguous -Name '빛 무리' -Order $insectOrder -SkillName '곤충 채집') 'True'
Assert-Case "모호성: '거미줄'은 '거미줄 뭉치'가 품음 → 모호" `
  (Test-LifeBodyNameAmbiguous -Name '거미줄' -Order $dailyOrder -SkillName '일상 채집') 'True'
Assert-Case "모호성: '젖소'는 누구도 품지 않음 → 본문 근거 사용 가능" `
  (Test-LifeBodyNameAmbiguous -Name '젖소' -Order $dailyOrder -SkillName '일상 채집') 'False'
Assert-Case "모호성: '흰 껍질 나무'는 고유 → 사용 가능" `
  (Test-LifeBodyNameAmbiguous -Name '흰 껍질 나무' -Order $woodOrder -SkillName '나무 베기') 'False'
Assert-Case "모호성: 1글자('물')는 항상 모호" (Test-LifeBodyNameAmbiguous -Name '물' -Order $dailyOrder) 'True'
Assert-Case "모호성: 수식어 '백동'은 다른 대상에 없음 → 사용 가능 (SelfName 로 자기 제외)" `
  (Test-LifeBodyNameAmbiguous -Name '백동' -Order $miningOrder -SkillName '광석 캐기' -SelfName '백동 광맥') 'False'
# 실제 판정에 반영됐는지 (본문에 스킬명이 있어도 '나무'로는 통과하면 안 됨)
Assert-Case "상세: 목표 '나무' + 깨진 제목 + 본문 스킬명 → unreadable (본문 구제 금지)" `
  (Get-LifeDetailVerdict -DetailText '뾰@족나무자|집물나무베기레벨1이상뾰족한가시가있는나무.' -TargetName '나무' `
    -Order $woodOrder -SkillName '나무 베기') 'unreadable'
Assert-Case "상세: 목표 '나무' + 또렷한 다른 대상 제목 → wrong-target" `
  (Get-LifeDetailVerdict -DetailText '뾰족나무채집물나무베기레벨1이상' -TargetName '나무' `
    -Order $woodOrder -SkillName '나무 베기') 'wrong-target'
# 자기 팝업이 2자 깎여 다른 대상으로 확정되던 반례 ('채' 가 사라져 제목이 정확히 '거미줄뭉치')
Assert-Case "상세: '거미줄뭉치' 제목 + 목표 '거미줄 뭉치' → match (깎지 않은 일치 우선)" `
  (Get-LifeDetailVerdict -DetailText '거미줄뭉치집물일상채집레벨1이상' -TargetName '거미줄 뭉치' -Order $dailyOrder) 'match'
Assert-Case '상세: 무관 화면 판독 → no-label' (Get-LifeDetailVerdict -DetailText '양털깎기추수호미질' -TargetName '사과나무') 'no-label'

# ── ①b-2 요구 스킬 레벨 추출 (퀘스트 미생성 원인 안내 - 2026-08-07 곤충 실사고) ──
# 링크를 눌러도 퀘스트가 안 생기는 원인이 화면에만 남던 문제. 상세 팝업의 '레벨 N 이상'을
# 실패 안내에 붙입니다. '이상'은 OCR 이 자주 깨져('이실h1') 숫자까지만 신뢰합니다.
Assert-Case '요구레벨: 실기 판독(일렁이는 빛 무리, 이상 깨짐) → 27' `
  (Get-LifeRequiredLevel -DetailText '일렁이는빛무리자|집물(곤충채집레벨27이실h1창백한산깊은곳에서발견되는곤충무리.') 27
Assert-Case '요구레벨: 정상 판독 → 1' (Get-LifeRequiredLevel -DetailText '감자자|집물호미질레벨1이상채소밭에서쑥쑥자라는작물') 1
Assert-Case '요구레벨: 두 자리 → 32' (Get-LifeRequiredLevel -DetailText '혼!껍질나무자|집물나무베기레벨32이상') 32
Assert-Case '요구레벨: 공백 포함 원문 → 30' (Get-LifeRequiredLevel -DetailText '얽힌 거미줄 채집물 일상 채집 레벨 30 이상') 30
Assert-Case '요구레벨: 레벨 표기 없음 → 0 (안내 생략)' (Get-LifeRequiredLevel -DetailText '거미줄채집물일상채집깨끗한물.') 0
Assert-Case '요구레벨: 빈 문자열 → 0' (Get-LifeRequiredLevel -DetailText '') 0
Assert-Case '요구레벨: 숫자 없는 깨짐 → 0' (Get-LifeRequiredLevel -DetailText '감자자|집물호미질레벨l이상') 0
Assert-Case '요구레벨: 비상식적 값(판독 합성 251) → 0' `
  (Get-LifeRequiredLevel -DetailText '일렁이는빛무리채집물곤충채집레벨2512이상') 0
# 라벨('집물') 뒤에서만 찾습니다 - 라벨이 없으면 상세 팝업이 아니거나 판독이 깨진 것
Assert-Case '요구레벨: 라벨 없음 → 0 (상세 팝업 근거 없음)' (Get-LifeRequiredLevel -DetailText '곤충채집레벨27이상') 0
Assert-Case '요구레벨: 라벨 앞의 숫자는 무시' (Get-LifeRequiredLevel -DetailText '레벨99채집물호미질레벨1이상') 1
Assert-Case '요구레벨: 서로 다른 값 2개 → 0 (확신 불가)' `
  (Get-LifeRequiredLevel -DetailText '감자채집물호미질레벨1이상밭레벨5이상에서자란다') 0
Assert-Case '요구레벨: 같은 값 반복 → 그 값' `
  (Get-LifeRequiredLevel -DetailText '감자채집물호미질레벨1이상호미질레벨1이상') 1
# 긴 숫자의 앞 세 자리만 잘라 읽지 않아야 합니다 (상한 검사만으로는 1000→100 을 못 막음)
Assert-Case '요구레벨: 레벨1000 → 0 (접두부 절단 금지)' (Get-LifeRequiredLevel -DetailText '감자채집물호미질레벨1000이상') 0
Assert-Case '요구레벨: 레벨0999 → 0 (접두부 절단 금지)' (Get-LifeRequiredLevel -DetailText '감자채집물호미질레벨0999이상') 0

# ── ①b-3 캡처 복구 탐침 (2026-08-07 실사고의 근본 원인 - 리뷰 지적) ──
# Get-GameRegionCapture 는 Bitmap 이 아니라 'Bitmap 속성을 가진 래퍼'를 돌려줍니다.
# 래퍼에 Dispose 를 부르면 복구되는 순간에만 예외가 터져 실기에서 늦게 드러납니다.
$script:probeDisposed = $false
$script:probeReturnsNull = $false
function Get-GameRegionCapture {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight,
    [int]$Scale, [switch]$BinaryWhiteText, [switch]$ThrowOnWindowRectFailure)
  if ($script:probeReturnsNull) { return $null }        # 캡처 실패 = null 반환 + 플래그 유지
  $script:screenCaptureFailing = $false                 # 운영 함수의 Register-CaptureSuccess 대응
  $fakeBitmap = New-Object psobject
  $fakeBitmap | Add-Member -MemberType ScriptMethod -Name Dispose -Value { $script:probeDisposed = $true }
  return [pscustomobject]@{ Bitmap = $fakeBitmap; Scale = $Scale }
}
$script:screenCaptureFailing = $true
$probeVerdict = Test-CaptureRecovered -Game $null
Assert-Case '탐침: 캡처 성공 → 복구됨(True)' $probeVerdict 'True'
Assert-Case '탐침: 래퍼의 Bitmap 을 Dispose (래퍼 자체 아님)' $script:probeDisposed 'True'
$script:probeReturnsNull = $true
$script:probeDisposed = $false
$script:screenCaptureFailing = $true
$probeVerdict = Test-CaptureRecovered -Game $null
Assert-Case '탐침: 캡처 실패(null) → 미복구(False), 예외 없음' $probeVerdict 'False'
Assert-Case '탐침: null 이면 Dispose 시도 안 함' $script:probeDisposed 'False'
# GetWindowRect 실패 경로는 $null 만 돌려주고 플래그를 세우지 않습니다 - 플래그만 보면
# '정상'으로 통과해 클릭 직전 게이트가 뚫립니다 (2026-08-07 리뷰 지적)
$script:screenCaptureFailing = $false
$probeVerdict = Test-CaptureRecovered -Game $null
Assert-Case '탐침: 캡처 null + 플래그 정상 → False (창 좌표 실패 경로)' $probeVerdict 'False'
$script:probeReturnsNull = $false
$script:screenCaptureFailing = $false

# ── ①b-4 준비물 부족 품목 안내 (2026-08-07 실측: 곤충 채집망 소진) ──
# 고정 문구 '(빈 병 등)' 로는 무엇을 사야 할지 알 수 없어 팝업의 품목 줄을 그대로 옮깁니다.
Assert-Case '품목: 실측 판독(곤충 채집망 소진)' `
  (Format-LifeMissingItemNotice -ItemText '입문용 곤충 채집망 0 / 1') ' (필요: 입문용 곤충 채집망)'
Assert-Case '품목: 빈 병 (수량 붙임 표기)' (Format-LifeMissingItemNotice -ItemText '빈 병 0/1') ' (필요: 빈 병)'
Assert-Case '품목: 수량만 판독 → 조각 없음' (Format-LifeMissingItemNotice -ItemText '0 / 1') ''
Assert-Case '품목: 빈 판독 → 조각 없음' (Format-LifeMissingItemNotice -ItemText '') ''
Assert-Case '품목: 공백만 → 조각 없음' (Format-LifeMissingItemNotice -ItemText '   ') ''
Assert-Case '품목: 한 글자 판독 → 조각 없음 (틀린 이름 방지)' (Format-LifeMissingItemNotice -ItemText '병 0/1') ''
# 멈출 때의 안내 (2026-12-25 사용자 지시: "빈 병이 부족합니다. 빈 병을 구매해 주세요"). 이름은 게임 창이 적어 준 대로, 조사는 받침에 맞춥니다
foreach ($guideCase in @(
    @{ D = '빈 병 (실측 10-07)'; T = '빈 병 0/1'; X = '빈 병이 부족합니다. 빈 병을 구매해 주세요' },
    @{ D = '곤충 채집망 (실측 08-07)'; T = '입문용 곤충 채집망 0 / 1'; X = '입문용 곤충 채집망이 부족합니다. 입문용 곤충 채집망을 구매해 주세요' },
    @{ D = '받침 없는 이름'; T = '나무 도끼 0/1'; X = '나무 도끼가 부족합니다. 나무 도끼를 구매해 주세요' },
    @{ D = '끝 글자가 한글이 아님(깨진 판독)'; T = '빈 bg 0/1'; X = '빈 bg이(가) 부족합니다. 빈 bg을(를) 구매해 주세요' },
    @{ D = '수량만 판독 → 이름 없이'; T = '0 / 1'; X = '채집에 필요한 준비물이 부족합니다. 준비물을 구매해 주세요' },
    @{ D = '판독 없음 → 이름 없이'; T = ''; X = '채집에 필요한 준비물이 부족합니다. 준비물을 구매해 주세요' },
    @{ D = '한 글자 판독 → 이름 없이 (틀린 이름 방지)'; T = '병 0/1'; X = '채집에 필요한 준비물이 부족합니다. 준비물을 구매해 주세요' })) {
  Assert-Case "준비물 안내: $($guideCase.D)" (Get-LifeMissingItemGuide -ItemText $guideCase.T) $guideCase.X
}

# ── ①b-5 클릭 직전 같은 프레임 제목 재확인 (2026-08-07 사용자 제안) ──
# 링크를 찾은 판독에는 팝업 제목도 들어 있습니다. 제목 검증과 클릭이 다른 캡처면
# 그 사이에 팝업이 바뀌어도 못 막습니다. 실측 배치: 제목 y191 / 링크 y350~411.
$linkFrameWords = @(
  @{ Text = '뾰족'; X = 470; Y = 191 }, @{ Text = '나무'; X = 520; Y = 191 },
  @{ Text = '채집물'; X = 462; Y = 218 },
  @{ Text = '가까운'; X = 490; Y = 411 }, @{ Text = '위치'; X = 528; Y = 411 }, @{ Text = '찾기'; X = 560; Y = 411 }
)
Assert-Case '클릭직전: 최상단 행만 제목으로 추출' (Get-LifeDetailTitleFromWords -Words $linkFrameWords) '뾰족나무'
Assert-Case '클릭직전: 빈 판독 → 빈 제목 (재확인 생략)' (Get-LifeDetailTitleFromWords -Words @()) ''
# 이름 줄이 통째로 안 읽히면 최상단 행이 라벨이 됩니다 (실측 전수: 물·우물·젖소·추수 4건)
Assert-Case '클릭직전: 최상단이 라벨 채집물 → 빈 제목' `
  (Get-LifeDetailTitleFromWords -Words @(@{ Text = '채집물'; X = 462; Y = 218 }, @{ Text = '가까운'; X = 490; Y = 411 })) ''
Assert-Case "클릭직전: 라벨 깨짐 '자|집물' 도 빈 제목" `
  (Get-LifeDetailTitleFromWords -Words @(@{ Text = '자|집물'; X = 462; Y = 218 }, @{ Text = '위치찾기'; X = 530; Y = 411 })) ''
Assert-Case "클릭직전: 라벨이 제목으로 잡혀도 차단하지 않음 (unknown)" `
  (Get-LifeTitleVerdict -Title (Get-LifeDetailTitleFromWords -Words @(@{ Text = '채집물'; X = 462; Y = 218 })) -TargetName '물' -Order $dailyOrder) 'unknown'
Assert-Case '클릭직전: 같은 행 오차 ±14px 까지 묶음' `
  (Get-LifeDetailTitleFromWords -Words @(@{ Text = '설원'; X = 460; Y = 190 }, @{ Text = '빛무리'; X = 520; Y = 203 }, @{ Text = '채집물'; X = 462; Y = 230 })) '설원빛무리'
# 판정은 전용 함수로 - 상세 판정식의 '꼬리 2자 trim'을 그대로 쓰면 정상 팝업을 오차단합니다
# (리뷰 재현: '거미줄XX' → 2자 깎여 '거미줄' → 목표 '거미줄 뭉치' 차단)
Assert-Case '클릭직전: 다른 대상 제목 → other (클릭 차단)' `
  (Get-LifeTitleVerdict -Title '뾰족나무' -TargetName '굵은 나무' -Order $woodOrder) 'other'
Assert-Case '클릭직전: 자기 대상 제목 → mine (통과)' `
  (Get-LifeTitleVerdict -Title '뾰족나무' -TargetName '뾰족 나무' -Order $woodOrder) 'mine'
Assert-Case '클릭직전: 깨진 제목 → unknown (막지 않음)' `
  (Get-LifeTitleVerdict -Title '뾰@족나+' -TargetName '뾰족 나무' -Order $woodOrder) 'unknown'
Assert-Case '클릭직전: 빈 제목 → unknown' (Get-LifeTitleVerdict -Title '' -TargetName '뾰족 나무' -Order $woodOrder) 'unknown'
# 복합 이름의 앞 낱말이 누락돼 일부만 읽힌 경우는 오차단 금지 (fail-open)
Assert-Case "클릭직전: '뾰족 나무' 목표에 제목 '나무' → unknown (일부 판독 가능성)" `
  (Get-LifeTitleVerdict -Title '나무' -TargetName '뾰족 나무' -Order $woodOrder) 'unknown'
Assert-Case "클릭직전: '철 광맥' 목표에 제목 '광맥' → unknown" `
  (Get-LifeTitleVerdict -Title '광맥' -TargetName '철 광맥' -Order $miningOrder) 'unknown'
Assert-Case "클릭직전: '거미줄 뭉치' 목표에 제목 '거미줄' → unknown (trim 오차단 방지)" `
  (Get-LifeTitleVerdict -Title '거미줄' -TargetName '거미줄 뭉치' -Order $dailyOrder) 'unknown'
# 반대 방향은 확정 차단 - 짧은 목표인데 긴 형제 이름이 읽혔으면 오클릭이 맞습니다
Assert-Case "클릭직전: '거미줄' 목표에 제목 '거미줄뭉치' → other (오클릭 확정)" `
  (Get-LifeTitleVerdict -Title '거미줄뭉치' -TargetName '거미줄' -Order $dailyOrder) 'other'
Assert-Case "클릭직전: '나무' 목표에 제목 '뾰족나무' → other" `
  (Get-LifeTitleVerdict -Title '뾰족나무' -TargetName '나무' -Order $woodOrder) 'other'
# 이형·공통 치환도 자기 것으로 인정 (실측 깨짐)
Assert-Case "클릭직전: 이형 '혼!껍질나무' → mine" `
  (Get-LifeTitleVerdict -Title '혼!껍질나무' -TargetName '흰 껍질 나무' -Order $woodOrder) 'mine'
Assert-Case "클릭직전: 공통 치환 '설원빛부리' → mine" `
  (Get-LifeTitleVerdict -Title '설원빛부리' -TargetName '설원 빛 무리' -Order $insectOrder) 'mine'

# 링크 판독으로 못 정하면 상세 영역 s3→s4, 그래도 안 되면 제목 띠 s4/s5/s6 (2026-08-08 실측:
# 넓은 영역 저배율로는 아예 안 읽히는 이름이 좁은 띠 고배율에서 읽힘)
Assert-Case '클릭직전: 상세 판독에서 제목부 절단 (라벨 잔여 포함)' (Get-LifeTitleFromDetailText -DetailText '으광맥채집물광석캐기레벨1이상') '으광맥채'
# 라벨 잔여('채'/'자|')를 깎으며 판정 - 임의 축약이 아니라 근거 있는 절단
Assert-Case "클릭직전(상세): '으광맥채' → mine (이형 + 잔여 1자)" `
  (Get-LifeTitleVerdictFromDetail -DetailText '으광맥채집물광석캐기레벨1이상' -TargetName '은 광맥' -Order $miningOrder) 'mine'
Assert-Case "클릭직전(상세): '헤이즐넛자|' → mine (잔여 2자)" `
  (Get-LifeTitleVerdictFromDetail -DetailText '헤이즐넛자|집물일상채집' -TargetName '헤이즐넛' -Order $dailyOrder) 'mine'
Assert-Case "클릭직전(상세): 다른 대상 → other (차단)" `
  (Get-LifeTitleVerdictFromDetail -DetailText '거미줄뭉치채집물일상채집' -TargetName '거미줄' -Order $dailyOrder) 'other'
Assert-Case "클릭직전(상세): 자기 대상 긴 이름 → mine" `
  (Get-LifeTitleVerdictFromDetail -DetailText '거미줄뭉치채집물일상채집' -TargetName '거미줄 뭉치' -Order $dailyOrder) 'mine'
Assert-Case "클릭직전(상세): 일부만 읽힘('나무채') + 목표 '뾰족 나무' → unknown (오차단 금지)" `
  (Get-LifeTitleVerdictFromDetail -DetailText '나무채집물나무베기레벨1이상' -TargetName '뾰족 나무' -Order $woodOrder) 'unknown'
Assert-Case '클릭직전(상세): 라벨 없음 → unknown' `
  (Get-LifeTitleVerdictFromDetail -DetailText '알수없는화면' -TargetName '감자' -Order @('감자')) 'unknown'
Assert-Case "클릭직전: 라벨 깨짐 '자|집물' 도 절단" (Get-LifeTitleFromDetailText -DetailText '헤이즐넛자|집물일상채집') '헤이즐넛자|'
Assert-Case '클릭직전: 라벨 없으면 빈 값 (재확인 생략)' (Get-LifeTitleFromDetailText -DetailText '알수없는화면') ''
Assert-Case '클릭직전: 라벨이 맨 앞이면 빈 값 (제목 없음)' (Get-LifeTitleFromDetailText -DetailText '집물광석캐기') ''
Assert-Case "클릭직전: 제목 '으광맥'(이형) → mine" `
  (Get-LifeTitleVerdict -Title '으광맥' -TargetName '은 광맥' -Order $miningOrder) 'mine'
# 두 배율 합의 (한 배율의 깨짐이 곧 오차단이 되지 않도록)
Assert-Case '합의: 둘 다 other → other (차단)' (Get-LifeConsensusVerdict -Verdicts @('other', 'other')) 'other'
Assert-Case '합의: other + mine 엇갈림 → unknown' (Get-LifeConsensusVerdict -Verdicts @('other', 'mine')) 'unknown'
Assert-Case '합의: mine + unknown → mine' (Get-LifeConsensusVerdict -Verdicts @('mine', 'unknown')) 'mine'
Assert-Case '합의: other 단독 → unknown (차단 보류)' (Get-LifeConsensusVerdict -Verdicts @('other', 'unknown')) 'unknown'
Assert-Case '합의: 전부 unknown → unknown' (Get-LifeConsensusVerdict -Verdicts @('unknown', 'unknown')) 'unknown'
Assert-Case '합의: 빈 입력 → unknown' (Get-LifeConsensusVerdict -Verdicts @()) 'unknown'
# 제목 띠 영역 = 라벨 행 기준 역산 (팝업이 세로 중앙 정렬이라 제목 Y 가 고정이 아님)
Assert-Case '제목띠: 라벨 y218 → 띠 (440,174,300,36)' `
  ((Get-LifeTitleStripRegion -Words @(@{ Text = '채집물'; X = 462; Y = 218 })) -join ',') '440,174,300,36'
Assert-Case '제목띠: 라벨 y240(제목 y213) 도 따라 이동' `
  ((Get-LifeTitleStripRegion -Words @(@{ Text = '자|집물'; X = 462; Y = 240 })) -join ',') '440,196,300,36'
Assert-Case '제목띠: 라벨 없으면 null (재확인 생략)' `
  ([bool]($null -eq (Get-LifeTitleStripRegion -Words @(@{ Text = '가까운'; X = 490; Y = 411 })))) 'True'
# ── 진행 값 추출 (2026-08-08 설계 변경: 한도를 '총 시간'이 아니라 '진행이 멈춘 시간'으로) ──
# 분모는 목표값으로 **곧바로 믿지 않습니다**('0/0','2/1' 실측) - 목표는 아래 합의로 정합니다.
# 다만 양수로 읽힌 분모는 **그 프레임 자체의 모순**('분자 > 분모')을 걸러내는 데 씁니다.
#
# ★ 2026-08-10 실기 실사고 (나무 베기, 목표 10): 두 번째 판독이 '41/10' 으로 나왔는데
#   교차 검사가 없어 41이 $progressMaxCount 에 박혔습니다. 그 하나로 ①진행 없음 타이머가
#   영영 리셋되지 않고(느린 대상이면 조건부 정지) ②완료 로그가 '(마지막 판독 41개)' 로
#   나갔습니다(목표 합의값 10은 정확했지만 `10 -ge 41` 이 거짓이라 폴백으로 떨어짐).
Assert-Case '진행값: 6/10 → 6' (Get-LifeProgressValue -CountText '6/10') 6
Assert-Case '진행값: 공백 포함 표기' (Get-LifeProgressValue -CountText ' 3 / 10 ') 3
Assert-Case '진행값: 10/10 (경계 - 같으면 유효)' (Get-LifeProgressValue -CountText '10/10') 10
Assert-Case '진행값: 0/0 (분모 0 - 검사 불가) 도 분자 사용' (Get-LifeProgressValue -CountText '0/0') 0
Assert-Case '진행값: 3/0 (분모만 깨짐) 도 분자 사용 - 실측' (Get-LifeProgressValue -CountText '3/0') 3
# ↓ 2026-08-10 이전에는 '2/1 → 2' 였습니다. 분자만 보면 맞는 값이지만, 같은 규칙이
#   '41/10' 도 통과시켜 실사고가 났습니다. 모순 프레임은 방향을 가리지 않고 버립니다
#   (실측에서 2/1 직후 2/10 이 오므로 잃는 것이 없었습니다).
Assert-Case '진행값: 2/1 (분자>분모 모순) → -1' (Get-LifeProgressValue -CountText '2/1') -1
Assert-Case '진행값: 41/10 (실사고 원문) → -1' (Get-LifeProgressValue -CountText '41/10') -1
Assert-Case '진행값: 6/1 (실측 모순) → -1' (Get-LifeProgressValue -CountText '6/1') -1
Assert-Case '진행값: 판독 없음 → -1' (Get-LifeProgressValue -CountText '') -1
Assert-Case '진행값: 수량 아님 → -1' (Get-LifeProgressValue -CountText '채집 장소 탐색') -1

# ── 실측 시퀀스 전체를 흘려 보기 (2026-08-10 20:51~20:54 로그 원문 20건, 목표 10) ──
# 개별 진리표만으로는 '오염된 최댓값이 타이머를 얼려 버린다'는 사고를 재현하지 못합니다.
# 호출부(mabinogi_run_once.ps1 10099~)의 최댓값·리셋 규칙을 그대로 흉내 내 단언합니다.
$measuredReads = @('1/10', '41/10', '1/10', '2/10', '2/1', '2/10', '2/1', '3/10', '3/0', '3/10',
                   '3/1', '3/10', '4/10', '5/10', '6/1', '6/10', '4/10', '7/10', '8/10', '9/10')
$simMax = -1
$simResets = 0
$simGoalCounts = @{}
foreach ($read in $measuredReads) {
  $v = Get-LifeProgressValue -CountText $read
  if ($v -gt $simMax) { $simMax = $v; $simResets++ }      # 호출부: 최댓값 갱신 시에만 deadline 재설정
  $g = Get-LifeQuestGoalValue -CountText $read
  if ($g -gt 0) {
    if (-not $simGoalCounts.ContainsKey($g)) { $simGoalCounts[$g] = 0 }
    $simGoalCounts[$g] = [int]$simGoalCounts[$g] + 1
  }
}
Assert-Case '실측 시퀀스: 최종 최댓값이 9 (41에 오염되지 않음)' $simMax 9
Assert-Case '실측 시퀀스: 진행으로 인한 타이머 리셋 9회' $simResets 9
Assert-Case '실측 시퀀스: 목표 합의는 10' (Get-LifeQuestGoalConsensus -GoalCounts $simGoalCounts) 10
# 완료 로그 게이트(본체 10141~)를 그대로 재현 - 이 게이트 자체는 옳고, 분자 오염만 문제였습니다
$simGoal = Get-LifeQuestGoalConsensus -GoalCounts $simGoalCounts
$simDone = $(if ($simGoal -gt 0 -and $simGoal -ge $simMax) { "${simGoal}개" } else { "(마지막 판독 ${simMax}개)" })
Assert-Case '실측 시퀀스: 완료 로그가 목표 개수를 쓴다' $simDone '10개'
# 수정 전 재현 - 분자 교차 검사가 없으면 41이 박혀 완료 로그가 뒤집힙니다
$brokenMax = -1
foreach ($read in $measuredReads) {
  if ($read -match '(\d{1,3})/(\d{1,3})') { $n = [int]$Matches[1]; if ($n -gt $brokenMax) { $brokenMax = $n } }
}
Assert-Case '수정 전 재현: 교차 검사가 없으면 최댓값이 41' $brokenMax 41
Assert-Case '수정 전 재현: 그때 완료 로그는 41개로 나갔다' `
  ($(if ($simGoal -gt 0 -and $simGoal -ge $brokenMax) { "${simGoal}개" } else { "(마지막 판독 ${brokenMax}개)" })) '(마지막 판독 41개)'

# ── 도중에 끊긴 판 가르기 (2026-12-25) ──────────────────────────────────────
# 캐릭터가 멈춘 채 30초쯤 지나면 게임이 채집 퀘스트를 스스로 지웁니다. 워커는 퀘스트가 사라진 것만 보고 '100개 완료'로 적고 한 번으로 셌습니다.
# 기준: 모자란 수 x 3초 > 못 본 시간 이면 끊긴 것 (그사이 다 캤을 수가 없음). 3초에 1개는 지난 로그에서 잰 가장 빠른 속도입니다.
# 못 본 시간은 가장 큰 수를 마지막으로 본 때부터 세 번째 '없음'까지라 평소에도 10초쯤입니다 (12-25 그림 네 판 모두 10.5초).
# 다 캔 판은 늘 하나만 모자랐습니다 - 마지막 하나를 채우는 순간 퀘스트가 사라져 '100/100' 은 화면에 나오지 않습니다
foreach ($cutCase in @(
    @{ D = '다 캠 99/100 (12-25 세 판)'; M = 99; G = 100; S = 10; X = $false },
    @{ D = '다 캠 9/10 (8 ~ 9월)'; M = 9; G = 10; S = 10; X = $false },
    @{ D = '다 캠 9/10 · 마지막 진행 줄부터 51초 (08-15 차가운 빛 무리)'; M = 9; G = 10; S = 51; X = $false },
    @{ D = '끊김 3/100 (12-25 설원 빛 무리)'; M = 3; G = 100; S = 10; X = $true },
    @{ D = '끊김 3/100 · 마지막 진행 줄부터 45초'; M = 3; G = 100; S = 45; X = $true },
    @{ D = '끊김 20/100 (10-07 물) · 38초'; M = 20; G = 100; S = 38; X = $true },
    @{ D = '끊김 6/10 (08-14 사과나무)'; M = 6; G = 10; S = 10; X = $true },
    @{ D = '끊김 0/10 (08-14 헤이즐넛)'; M = 0; G = 10; S = 10; X = $true },
    @{ D = '경계: 3개 모자람 = 9초 필요 · 9초 못 봄 → 다 캠'; M = 97; G = 100; S = 9; X = $false },
    @{ D = '경계: 3개 모자람 · 8.9초 못 봄 → 끊김'; M = 97; G = 100; S = 8.9; X = $true },
    @{ D = '경계: 4개 모자람 = 12초 필요 · 11.9초 못 봄 → 끊김'; M = 96; G = 100; S = 11.9; X = $true },
    @{ D = '사용자 조작 54초(09-11 시작할 때 잼 · 캐는 도중은 7초까지)가 낀 63초 · 21개 모자람 → 다 캠'; M = 79; G = 100; S = 63; X = $false },
    @{ D = '사용자 조작 54초가 낀 63초 · 22개 모자람 → 끊김'; M = 78; G = 100; S = 63; X = $true },
    @{ D = '화면이 16분 안 그려짐(실측 08-07) → 다 캠'; M = 3; G = 100; S = 960; X = $false },
    @{ D = '목표를 못 읽음 → 예전처럼 다 캠'; M = 3; G = 0; S = 10; X = $false },
    @{ D = '수를 한 번도 못 읽음 → 예전처럼 다 캠'; M = -1; G = 100; S = 10; X = $false },
    @{ D = '목표가 읽은 수보다 작게 정해짐(오독) → 다 캠'; M = 41; G = 10; S = 10; X = $false })) {
  Assert-Case "끊김 판정: $($cutCase.D)" (Test-LifeGatherCutShort -MaxCount $cutCase.M -GoalCount $cutCase.G -UnseenSeconds $cutCase.S) $cutCase.X
}

# ── 수량 추출: **마지막** 매치를 취한다 (2026-08-10 실기) ──────────────────────
# 제목 '채집 장소 탐색' 이 깨지면서 판독문 **앞부분**에 숫자 조각이 생깁니다. 첫 매치를
# 취하면 그 노이즈가 진짜 수량을 밀어냅니다 - 실기에서 41/10(실제 1), 40/10(실제 0),
# 1146/10(실제 5)이 나왔습니다. 진짜 수량은 제목 뒤라 **항상 맨 뒤**입니다.
# 본체는 OCR 을 타므로 여기서는 같은 규칙을 순수 함수로 재현해 진리표를 고정합니다.
function Get-CountTextFromRead {
  param([string]$QuestText)
  $m = [regex]::Matches([string]$QuestText, '(\d+)\s*/\s*(\d+)')
  if ($m.Count -gt 0) {
    $last = $m[$m.Count - 1]
    return ('{0}/{1}' -f $last.Groups[1].Value, $last.Groups[2].Value)
  }
  return ''
}
# 오늘 실측한 배율별 판독 원문 (같은 캡처, 실제 4/10) - 앞 조각이 매번 다르게 생깁니다
Assert-Case '추출 s2 실측: 앞의 41/ 을 넘기고 4/10' `
  (Get-CountTextFromRead -QuestText "채집장소타색•f41/:;:')•로!결결§치재테4/10") '4/10'
Assert-Case '추출 s3 실측: 앞의 11/ 을 넘기고 4/10' `
  (Get-CountTextFromRead -QuestText "수해집장소다색쥐T11/``,Qb'')•기구!람전믕치채寸4/10") '4/10'
Assert-Case '추출 s5 실측: 4/10' `
  (Get-CountTextFromRead -QuestText '+해집장소타색4d국t」蜃최처寸4/10') '4/10'
Assert-Case '추출 s6 실측: 4/10' `
  (Get-CountTextFromRead -QuestText '채집장소타색?한曇긔卍빈4/10') '4/10'
# 실사고 원문 형태 - 노이즈가 온전한 N/N 이면 첫 매치는 그걸 잡습니다
Assert-Case '추출: 앞 노이즈가 41/10 이어도 뒤의 1/10 채택' `
  (Get-CountTextFromRead -QuestText '채집장소탐색41/10거미줄뭉치채집1/10') '1/10'
Assert-Case '추출: 1146/10 노이즈도 뒤의 5/10 채택' `
  (Get-CountTextFromRead -QuestText '채집장소탐색1146/10나무채집5/10') '5/10'
# 정상 화면은 매치가 하나뿐이라 첫/마지막이 같습니다 (저장소 흐름 캡처 12건 전수 확인)
Assert-Case '추출: 매치 1개면 그대로' (Get-CountTextFromRead -QuestText '채집장소탐색나무채집7/10') '7/10'
Assert-Case '추출: 공백 포함' (Get-CountTextFromRead -QuestText '나무 채집 3 / 10') '3/10'
Assert-Case '추출: 수량 없으면 빈 문자열' (Get-CountTextFromRead -QuestText '채집장소탐색') ''
# 수량 뒤에 시간 표기가 붙어도 N/N 이 아니면 영향 없음
Assert-Case '추출: 뒤에 시간 문구가 붙어도 안전' `
  (Get-CountTextFromRead -QuestText '나무채집4/10ⓒ7시간남음') '4/10'

# ── 진행 로그 게이트: 최댓값 갱신 시에만 남긴다 (2026-08-10 사용자 요청) ───────
# "9/10 이면 1번만 제대로 나왔으면 좋겠다" - 예전에는 판독 문자열 전체를 비교해서
# 분모만 흔들려도('9/10'→'9/1'→'9/10') 세 줄이 찍혔습니다. 분자가 아래로 흔들리는
# 경우('6/10'→'4/10'→'6/10')도 마찬가지였습니다.
function Get-ProgressLogLines {
  param([string[]]$Reads)
  $max = -1
  $lines = @()
  foreach ($r in $Reads) {
    $v = Get-LifeProgressValue -CountText $r
    if ($v -gt $max) { $max = $v; if ($r) { $lines += $r } }
  }
  if ($lines.Count -eq 0) { return '(로그 없음)' }
  return ($lines -join ' | ')
}
Assert-Case '로그: 9/10 → 9/1 → 9/10 은 한 줄 (사용자 요청 그 케이스)' `
  (Get-ProgressLogLines -Reads @('9/10', '9/1', '9/10')) '9/10'
Assert-Case '로그: 3/10 → 3/0 → 3/10 도 한 줄' `
  (Get-ProgressLogLines -Reads @('3/10', '3/0', '3/10')) '3/10'
Assert-Case '로그: 분자 하락 노이즈도 한 줄로 흡수' `
  (Get-ProgressLogLines -Reads @('6/10', '4/10', '6/10', '7/10')) '6/10 | 7/10'
Assert-Case '로그: 모순 프레임은 아예 안 찍힌다' `
  (Get-ProgressLogLines -Reads @('41/10', '1/10')) '1/10'
Assert-Case '로그: 진행 한 개당 정확히 한 줄' `
  (Get-ProgressLogLines -Reads @('0/10', '0/1', '1/10', '1/10', '2/10')) '0/10 | 1/10 | 2/10'
# 오늘 실측 20건을 그대로 흘리면 0~9 열 줄만 남아야 합니다(41 은 걸러짐)
Assert-Case '로그: 실측 20건 → 진행 값이 바뀐 만큼만' `
  ((Get-ProgressLogLines -Reads $measuredReads) -split ' \| ').Count 9

# ── 배선 가드: 위 진리표는 **사본 함수**라 본체를 안 봅니다 ────────────────────
# ★ 2026-08-10 변이 검증에서 이 구멍이 드러났습니다. 본체를 '첫 매치'로 되돌리고 로그
#   게이트를 -ne 로 바꿔도 위 단언들은 전부 초록이었습니다(사본만 검사하므로).
#   `Get-LifeQuestCountText` 는 OCR 을 타서 단독 실행이 안 되므로 소스로 못 박습니다.
$countBody = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-LifeQuestCountText'))
$countCode = (($countBody -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
Assert-Case '배선: 추출이 Matches(전체)를 쓴다' `
  ([bool]($countCode -match '\[regex\]::Matches\(\[string\]\$questText')) 'True'
Assert-Case '배선: 추출이 **마지막** 매치를 취한다' `
  ([bool]($countCode -match '\$countMatches\[\$countMatches\.Count - 1\]')) 'True'
Assert-Case '배선: 첫 매치(Match/인덱스 0)로 되돌아가지 않는다' `
  ([bool](($countCode -match '\[regex\]::Match\(\[string\]\$questText') -or
          ($countCode -match '\$countMatches\[0\]'))) 'False'
# 로그 두 곳이 '최댓값 갱신' 게이트 안에 있는지 (문자열 비교로 되돌아가면 실사고 재발)
$workerRaw = [IO.File]::ReadAllText($workerPath)
Assert-Case '배선: 내 채집 로그가 최댓값 갱신 블록 안' `
  ([bool]($workerRaw -match '(?s)if \(\$countValue -gt \$progressMaxCount\) \{[^}]{0,400}Write-RunLog "\[생활\] 채집 진행: \$countText"')) 'True'
Assert-Case '배선: 이전 채집 로그도 최댓값 갱신 블록 안' `
  ([bool]($workerRaw -match '(?s)if \(\$otherCountValue -gt \$otherProgressMax\) \{[^}]{0,300}Write-RunLog "\[생활\] 이전 채집 진행 중: \$otherCount"')) 'True'
# 옛 '마지막 판독 문자열' 비교 방식으로 되돌아가지 않는지
Assert-Case '배선: 문자열 비교 중복 제거를 되살리지 않는다' `
  ([bool](($workerRaw -match '\$countText -ne \$lastCountText') -or
          ($workerRaw -match '\$otherCount -ne \$otherLastCount'))) 'False'
# 초기값이 -1 이어야 첫 판독(0개)도 한 줄 남습니다 - 0 으로 두면 '0/10' 이 사라집니다
Assert-Case '배선: 진행 최댓값 초기값 -1' `
  ([bool]($workerRaw -match '(?m)^\s*\$progressMaxCount = -1\s*$')) 'True'
Assert-Case '배선: 이전 채집 최댓값 초기값 -1' `
  ([bool]($workerRaw -match '(?m)^\s*\$otherProgressMax = -1\s*$')) 'True'

# ── 시간 지정 모드: 생활 워커는 지정 시각을 보지 않는다 (2026-10-02 사용자 지시 - 생활 확장 설계 v3) ──
# 진행 중인 사이클은 지정 시각이 지나도 끝까지 하고, 다음 사이클을 띄울지는 GUI 가 사이클이 끝난 뒤에만
# '지금 < 지정 시각' 으로 정합니다 - 2026-08-11 실측 ① 대응(워커가 사이클 중에 exit 4)은 이 지시로 폐기했고
# GUI 는 생활에 HONEYNOGI_UNTIL_TIME 을 넘기지 않습니다. GUI 판단 진리표는 tests\test_time_until_mode.ps1.
# 아래 (a) 공유 파서는 던전·파티원·기타가 계속 쓰고, (b) 는 생활 워커에 지정 시각 경로가 되살아나지 않게 지킵니다.

# (a) 파싱 진리표 - Get-LifeUntilDeadline 은 순수(경고 로그 제외)
if (-not (Get-Command Write-RunLog -ErrorAction SilentlyContinue)) { function Write-RunLog { param($m) } }
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-LifeUntilDeadline')) {
  . ([scriptblock]::Create($definition))
}
Assert-Case '지정시간 파싱: 정상 전체 타임스탬프' `
  ((Get-LifeUntilDeadline -Raw '2026-08-11 10:46').ToString('yyyy-MM-dd HH:mm')) '2026-08-11 10:46'
Assert-Case '지정시간 파싱: 자정 넘김(다음날 날짜)도 그대로' `
  ((Get-LifeUntilDeadline -Raw '2026-08-12 00:30').ToString('yyyy-MM-dd HH:mm')) '2026-08-12 00:30'
Assert-Case '지정시간 파싱: 빈 값은 제한 없음' ($null -eq (Get-LifeUntilDeadline -Raw '')) $true
Assert-Case '지정시간 파싱: 공백만도 제한 없음' ($null -eq (Get-LifeUntilDeadline -Raw '   ')) $true
Assert-Case '지정시간 파싱: HH:mm 만은 형식 오류 - fail-open' `
  ($null -eq (Get-LifeUntilDeadline -Raw '10:46')) $true
Assert-Case '지정시간 파싱: 쓰레기 값도 fail-open' `
  ($null -eq (Get-LifeUntilDeadline -Raw 'abc')) $true
Assert-Case '지정시간 파싱: 앞뒤 공백 허용' `
  ((Get-LifeUntilDeadline -Raw ' 2026-08-11 10:46 ').ToString('HH:mm')) '10:46'

# (b) 워커 배선 - 생활 워커는 지정 시각을 보지 않습니다 (2026-10-02 사용자 지시 - 시간 지정 생활 확장 설계 v3).
#     지정 시각 전에 시작한 사이클은 끝까지 하고, 다음 사이클은 GUI 가 사이클이 끝난 뒤(코드 0) '지금 < 지정 시각' 으로 정합니다.
#     2026-08-11 실측 ①로 넣었던 사이클 중 정지(정지 함수·호출 10곳·마감 합류·UNTIL 읽기)는 사용자 지시로 폐기했습니다 - 다시 넣지 않습니다.
#     주석·문자열에 남은 옛 이름은 세지 않습니다 (AST). 행동은 아래 ⑤ 시뮬레이터 until-* 4 시나리오가 봅니다.
$lifeUntilFunctions = @($sourceAst.FindAll({ param($n) ($n -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and ($n.Name -eq 'Test-LifeUntilReached') }, $true)).Count
$lifeUntilCalls = @($sourceAst.FindAll({ param($n) ($n -is [System.Management.Automation.Language.CommandAst]) -and ($n.GetCommandName() -eq 'Test-LifeUntilReached') }, $true)).Count
$lifeUntilVariables = @($sourceAst.FindAll({ param($n) ($n -is [System.Management.Automation.Language.VariableExpressionAst]) -and ($n.VariablePath.UserPath -eq 'script:lifeUntilDeadline') }, $true)).Count
Assert-Case '배선(지정시간): 생활 사이클 중 정지 없음 - 정지 함수 정의·호출·생활 지정 시각 변수 0' ('{0}/{1}/{2}' -f $lifeUntilFunctions, $lifeUntilCalls, $lifeUntilVariables) '0/0/0'
# 읽는 쪽 고정 (워커 전체): 지정 시각(UNTIL)을 읽고 해석하는 곳은 던전·어비스(본류 - Get-AbyssUntilTime)·어비스 파티원·기타 넷뿐입니다. 생활의 어느 함수(새 도우미 포함)나
# 스크립트 최상위에서 다시 읽으면 소유자가 달라집니다. 셋째 값은 주석이 아닌 토큰 가운데 이름이 든 것의 수 - [Environment] 호출·문자열로
# 읽는 꼴도 셉니다 (생활 확장 검토 반영 - 사이클 함수 안만 보던 가드는 다른 함수에서 다시 읽는 것을 못 잡았음)
function Get-LifeTestOwnerName {
  # AST 노드를 감싼 함수 이름 ('(최상위)' = 함수 밖)
  param($Node)
  $parent = $Node.Parent
  while ($null -ne $parent) {
    if ($parent -is [System.Management.Automation.Language.FunctionDefinitionAst]) { return $parent.Name }
    $parent = $parent.Parent
  }
  return '(최상위)'
}
[string[]]$untilEnvOwners = @($sourceAst.FindAll({ param($n) ($n -is [System.Management.Automation.Language.VariableExpressionAst]) -and ($n.VariablePath.UserPath -eq 'env:HONEYNOGI_UNTIL_TIME') }, $true) | ForEach-Object { Get-LifeTestOwnerName $_ })
[string[]]$untilParseOwners = @($sourceAst.FindAll({ param($n) ($n -is [System.Management.Automation.Language.CommandAst]) -and ($n.GetCommandName() -eq 'Get-LifeUntilDeadline') }, $true) | ForEach-Object { Get-LifeTestOwnerName $_ })
[Array]::Sort($untilEnvOwners, [StringComparer]::Ordinal)
[Array]::Sort($untilParseOwners, [StringComparer]::Ordinal)
$untilTokenCount = @($sourceTokens | Where-Object { ($_.Kind -ne [System.Management.Automation.Language.TokenKind]::Comment) -and ($_.Text -match 'HONEYNOGI_UNTIL_TIME') }).Count
Assert-Case '배선(지정시간): UNTIL 을 읽는 곳 = 던전·어비스(본류)·어비스 파티원·기타 4곳 (env 참조 소유자 | 해석 호출 소유자 | 주석 밖 토큰 수)' `
  ('{0} | {1} | {2}' -f ($untilEnvOwners -join ','), ($untilParseOwners -join ','), $untilTokenCount) `
  'Get-AbyssUntilTime,Invoke-AbyssPartyMemberCycle,Invoke-NormalDungeonCycle,Invoke-NyanMerchantRun | Get-AbyssUntilTime,Invoke-AbyssPartyMemberCycle,Invoke-NormalDungeonCycle,Invoke-NyanMerchantRun | 4'
# 메뉴 시퀀스도 사이클 한도(양보 반영)를 Get-LifeCycleDeadline 으로 직접 봅니다 - 스냅숏은 시퀀스 안의 양보를 못 받음 (2026-09-09)
Assert-Case '배선(사이클 한도): 메뉴 시퀀스 내부 검사가 헬퍼를 직접 호출' `
  ([bool]($workerRaw -match 'function Invoke-LifeMenuSequence \{[\s\S]{0,1500}?\(Get-Date\) -gt \(Get-LifeCycleDeadline\)')) 'True'
Assert-Case '배선(사이클 한도): 한도 스냅숏 전달이 남아 있지 않다 (시퀀스 안의 양보 누락 원인)' `
  ([bool]($workerRaw -match 'Invoke-LifeMenuSequence[^\r\n]+-Deadline')) 'False'
# 메뉴 시퀀스 입력 직전 가드 (교차 리뷰 - C 입력/스킬 셀 클릭 앞)
# v2.1.7: 한도 재검사와 입력 사이에 사용자 양보 게이트(Test-LifeYieldBeforeInput)가 들어감 - 둘 다 필수
Assert-Case '배선(사이클 한도): C 입력 직전 한도 재검사' `
  ([bool]($workerRaw -match '(?s)-gt \(Get-LifeCycleDeadline\)\) \{ Write-RunLog[^\r\n]+메뉴 진행 중단[^\r\n]+\}\r?\n(?:\s*#[^\r\n]*\r?\n)*\s*if \(Test-LifeYieldBeforeInput[\s\S]{0,300}?if \(-not \(Press-LifeMenuKey')) 'True'
# 2026-08-22 개정: 무조건 전면화가 Confirm-LifeGameFront 게이트로 교체됨 (전면이면 즉시
# 통과 - 오버헤드 절감. 실패 시 클릭 차단이라 안전 강화)
Assert-Case '배선(사이클 한도): 스킬 셀 클릭 직전 한도 재검사 + 양보 게이트 + 전면 게이트' `
  ([bool]($workerRaw -match '(?s)-gt \(Get-LifeCycleDeadline\)\) \{ Write-RunLog[^\r\n]+메뉴 진행 중단[^\r\n]+\}\r?\n(?:\s*#[^\r\n]*\r?\n)*\s*if \(Test-LifeYieldBeforeInput[\s\S]{0,300}?if \(-not \(Confirm-LifeGameFront -Game \$Game\)\) \{ return \$false \}\r?\n\s*Click-GamePoint -Game \$Game -ReferenceX \(\[int\]\$SkillEntry\.Cell\[0\]\)')) 'True'

# (c) GUI 배선 - UNTIL 비움·생활 미전달과 초 정규화
$guiRaw = [IO.File]::ReadAllText((Join-Path $projectRoot 'mabinogi_gui.ps1'))
Assert-Case '배선(지정시간 GUI): 매 회차 env 먼저 초기화' `
  ([bool]($guiRaw -match "(?m)^\s*\`$env:HONEYNOGI_UNTIL_TIME = ''")) 'True'
# 생활에는 UNTIL 을 넘기지 않습니다 (2026-10-02 생활 확장 A안 - GUI 가 사이클이 끝난 뒤 판단). 주석 뺀 Start-NextCycle 사본으로 셉니다 -
# 옛 줄이 주석에만 남아도 걸리지 않게. UNTIL 대입은 비움·전투 분기 두 곳이고, 현재 문화권 생산식(옛 생활 분기 꼴)은 없어야 합니다
$nextCycleGuiCode = Remove-SourceComments ([string](Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_gui.ps1') -Names @('Start-NextCycle')))
Assert-Case '배선(지정시간 GUI): 생활에는 UNTIL 을 넘기지 않음 (Start-NextCycle 주석 뺀 사본 - UNTIL 대입 2곳 · 현재 문화권 생산식 0)' `
  ('{0}/{1}' -f ([regex]::Matches($nextCycleGuiCode, '\$env:HONEYNOGI_UNTIL_TIME =')).Count, ([regex]::Matches($nextCycleGuiCode, "ToString\('yyyy-MM-dd HH:mm'\)")).Count) '2/0'
Assert-Case '배선(지정시간 GUI): DateTimePicker 숨은 초 정규화' `
  ([bool]($guiRaw -match 'AddHours\(\$untilTod\.Hours\)\.AddMinutes\(\$untilTod\.Minutes\)')) 'True'
Assert-Case '배선(지정시간 GUI): 옛 TimeOfDay 직접 덧셈이 남아 있지 않다' `
  ([bool]($guiRaw -match '\(Get-Date\)\.Date\.Add\(\$dtpUntil\.Value\.TimeOfDay\)')) 'False'
# 시간 지정과 커스텀은 상호 배타 - 이 불변식이 깨지면 커스텀 완료 마커 계상 경로와 충돌 (리뷰)
Assert-Case '배선(지정시간 GUI): 커스텀 활성 시 targetTime 강제 해제 유지' `
  ([bool]($guiRaw -match 'customActive\) \{ \$script:targetCycles = 0; \$script:targetTime = \$null \}')) 'True'
# ── 목표 개수(분모) 추출/합의 (2026-08-08 사용자 제보: 완료 로그가 '9개' 로 나옴) ──
# 마지막 개를 채우는 순간 트래커가 사라져 3초 폴링이 그 프레임을 놓칩니다. 그래서 완료
# 로그에는 '마지막으로 본 수량'이 아니라 '목표 개수'를 적습니다.
Assert-Case '목표: 6/10 → 10' (Get-LifeQuestGoalValue -CountText '6/10') 10
Assert-Case '목표: 공백 포함' (Get-LifeQuestGoalValue -CountText ' 9 / 10 ') 10
Assert-Case '목표: 분모가 분자보다 작으면 버림 (2/1 실측 깨짐)' (Get-LifeQuestGoalValue -CountText '2/1') 0
Assert-Case '목표: 0/0 깨짐 → 0' (Get-LifeQuestGoalValue -CountText '0/0') 0
Assert-Case '목표: 0/1 은 유효 (분자 0 이하 아님)' (Get-LifeQuestGoalValue -CountText '0/1') 1
Assert-Case '목표: 판독 없음 → 0' (Get-LifeQuestGoalValue -CountText '') 0
# 한 회차 판독은 못 믿으므로 가장 많이 본 분모를 채택 (동률이면 큰 값 - 깨짐은 작게 나옴)
Assert-Case '목표합의: 10 을 5회, 1 을 1회 → 10' (Get-LifeQuestGoalConsensus -GoalCounts @{ 10 = 5; 1 = 1 }) 10
Assert-Case '목표합의: 동률이면 큰 값' (Get-LifeQuestGoalConsensus -GoalCounts @{ 10 = 2; 1 = 2 }) 10
Assert-Case '목표합의: 비어 있으면 0' (Get-LifeQuestGoalConsensus -GoalCounts @{}) 0
Assert-Case '목표합의: null 이면 0' (Get-LifeQuestGoalConsensus -GoalCounts $null) 0
# ── ①c '가까운 위치 찾기' 링크 단어 선택 (본문 '가까운' 오클릭 방지 - 리뷰 조건) ──
# 실측 배치: 링크 y 는 대상별로 다름 (둥지 ~350 / 사과나무 411) → 좌표 아닌 글자 탐색
$linkRow = @(
  @{ Text = '가까운'; X = 490; Y = 350 },
  @{ Text = '위치'; X = 528; Y = 351 },
  @{ Text = '찾기'; X = 560; Y = 350 }
)
$picked = Select-LifeFindNearestWord -Words $linkRow
Assert-Case '링크: 단일 링크 행 → 행 가로 중앙 선택' ('{0},{1}' -f $picked.X, $picked.Y) '525,350'
# 실기 깨짐: '가까운'이 '가7)}운'으로 읽혀도 '위치찾기' 조각으로 링크 행을 찾아야 함 (라운드 5)
$brokenLink = @(
  @{ Text = '가7)}운'; X = 486; Y = 411 },
  @{ Text = '위치찾기'; X = 546; Y = 411 }
)
$picked = Select-LifeFindNearestWord -Words $brokenLink
Assert-Case "링크: '가까운' 깨짐도 '위치찾기'로 검출" ('{0},{1}' -f $picked.X, $picked.Y) '516,411'
# 설명 본문에 '가까운'이 있어도 링크 행만 채택 (같은 행 결합 문구로 판별)
$linkWithBody = @(
  @{ Text = '가까운'; X = 470; Y = 300 },
  @{ Text = '숲에서'; X = 520; Y = 301 },
  @{ Text = '가까운'; X = 490; Y = 411 },
  @{ Text = '위치'; X = 528; Y = 411 },
  @{ Text = '찾기'; X = 560; Y = 412 }
)
$picked = Select-LifeFindNearestWord -Words $linkWithBody
Assert-Case '링크: 본문 가까운 무시하고 링크 행 선택' ('{0},{1}' -f $picked.X, $picked.Y) '525,411'
# 격자 추론 대상의 본문 구제: 이름 전체가 없어도 고유 수식어로 확인 (백동 광맥 실측)
$miningOrder = @('광맥', '철 광맥', '얼음', '석탄 광맥', '동 광맥', '백동 광맥', '은 광맥')
Assert-Case "상세: 깨진 제목 + 본문 '백동' 수식어 → match" `
  (Get-LifeDetailVerdict -DetailText 'BHE고十臼H자|집물광석개기레벨20이상백동이섞인단단한돌무더기.곡괭이로백동광석을갤수있다.' -TargetName '백동 광맥' -Order $miningOrder) 'match'
Assert-Case "상세: 수식어가 다른 대상에도 들어가면 인정 안 함 ('동' → 백동/동 모호)" `
  (Get-LifeDetailVerdict -DetailText 'X자|집물광석개기레벨1이상동이섞인돌무더기.' -TargetName '동 광맥' -Order $miningOrder) 'unreadable'
# ── 2026-08-12 실사고 (타 PC 1908 창, 동 광맥) 진리표 ──
# 그 창의 상세 판독은 제목을 통째로 놓쳐 '채집물…'로 시작 (관측 5회 전부) → 상세 단독으로는
# 구조적으로 unreadable 이 정답 (아래 고정 - 본문 '동이섞인/동광석'은 백동 본문에도 부분
# 문자열로 들어가 판별력 없음). 구제는 클릭 프레임 링크 제목의 명시 이형 게이트가 담당.
Assert-Case '상세: 실사고 전문(제목 소실) → unreadable (상세 단독 판단 불가 고정)' `
  (Get-LifeDetailVerdict -DetailText '채집물광석개기레벨10이상동이섞인단단한돌무더기.곡괭이로동광석을갤수있다.[사냥터]여신의뜰,구름황야가까운위치찾기0' -TargetName '동 광맥' -Order $miningOrder) 'unreadable'
# 명시 이형 게이트 (약한 order 회전 전용): 제목 전용 이형 표와 정확 일치할 때만 진행 허용.
# 넓은 mine(정식 이름 포함)을 금지하는 이유 - 백동 광맥 팝업이 '백' 손실로 '동광맥'으로
# 읽히면 목표 '동 광맥'에 mine 이 되는 손실 오독 충돌 (교차 리뷰 반례).
Assert-Case "명시 이형: 실측 '도과DH' → 동 광맥 진행 허용" (Test-LifeTitleExplicitVariant -Title '도과DH' -TargetName '동 광맥') 'True'
Assert-Case "명시 이형: 정식 이름 '동광맥'은 불허 (손실 오독 충돌 배제)" `
  (Test-LifeTitleExplicitVariant -Title '동광맥' -TargetName '동 광맥') 'False'
Assert-Case "명시 이형: 타 대상 이형 'BHE고十DH'(백동)는 불허" (Test-LifeTitleExplicitVariant -Title 'BHE고十DH' -TargetName '동 광맥') 'False'
Assert-Case "명시 이형: '도과DH'를 은 광맥 목표로는 불허" (Test-LifeTitleExplicitVariant -Title '도과DH' -TargetName '은 광맥') 'False'
Assert-Case '명시 이형: 이형 미등록 대상은 항상 불허' (Test-LifeTitleExplicitVariant -Title '둥지' -TargetName '둥지') 'False'
Assert-Case '링크: 후보 없음 → null' ($null -eq (Select-LifeFindNearestWord -Words @(@{ Text = '설명'; X = 500; Y = 300 }))) 'True'
# 링크처럼 보이는 행이 2개면 판단 보류 (오클릭 방지 - 재시도)
$linkTwice = @(
  @{ Text = '가까운'; X = 490; Y = 350 }, @{ Text = '위치'; X = 528; Y = 350 }, @{ Text = '찾기'; X = 560; Y = 350 },
  @{ Text = '가까운'; X = 490; Y = 411 }, @{ Text = '위치'; X = 528; Y = 411 }, @{ Text = '찾기'; X = 560; Y = 411 }
)
Assert-Case '링크: 후보 2개 → null (단일 후보만 클릭)' ($null -eq (Select-LifeFindNearestWord -Words $linkTwice)) 'True'
Assert-Case '링크: 빈 판독 → null' ($null -eq (Select-LifeFindNearestWord -Words @())) 'True'

# ── ② 퀘스트 상태 진리표 (실측 판독 문자열 - 트래커 OCR/HUD 스텁) ──
# 스텁은 **영역 인지형**입니다 (2026-08-09 감사). 예전 스텁은 ROI 인자를 버리고 항상 같은
# 문자열을 돌려줘서, 좁은 판독 → 넓은 판독 2단 구조와 전면화 후 재판독이 통째로 삭제되거나
# 인자가 뒤바뀌어도 회귀가 전부 초록이었습니다. 예상 밖 ROI 는 조용한 기본값 대신 FAIL 을
# 냅니다 - 배선이 바뀌면 테스트가 먼저 알아야 합니다.
function Get-GameRegionOcrText {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale, $Engine)
  # ROI 는 **4튜플 전체**를 비교합니다. X/Y 만 보면 폭·높이가 잘못 넘어가도 통과합니다.
  $roi = ('{0},{1},{2},{3}' -f $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight)
  $roiTag = ''
  if ($roi -eq (($rgLifeQuestTracker -join ','))) { $roiTag = 'narrow' }
  elseif ($roi -eq (($rgLifeQuestWide -join ','))) { $roiTag = 'wide' }
  else {
    "FAIL 퀘스트 OCR 스텁: 예상 밖 ROI ($roi) - 좁은/넓은 판독 배선 확인 필요"
    $script:fails++
    return ''
  }
  if ($Scale -ne 3) {
    "FAIL 퀘스트 OCR 스텁: 예상 밖 배율 ($Scale) - 퀘스트 판독은 스케일 3 계약"
    $script:fails++
  }
  $script:questOcrCalls += $roiTag
  # 게임이 뒤에 있으면 화면에 보이는 건 남의 창입니다 - 어느 영역을 읽어도 그 창 글자가 나옵니다
  if ((-not $script:mockGameFront) -and -not [string]::IsNullOrEmpty($script:mockCoveredText)) {
    return [string]$script:mockCoveredText
  }
  if ($roiTag -eq 'narrow') { return [string]$script:mockQuestTextNarrow }
  return [string]$script:mockQuestTextWide
}
$script:questOcrCalls = @()
$script:mockCoveredText = ''
function Set-MockQuestText {
  # Wide 를 생략하면 두 영역이 같은 글자를 돌려줍니다 (기존 진리표와 동일한 조건).
  # '가려짐' 글자는 매번 초기화합니다 (앞 케이스가 뒤 케이스에 새지 않도록).
  param([string]$Narrow, $Wide = $null)
  $script:mockQuestTextNarrow = $Narrow
  $script:mockQuestTextWide = $(if ($null -eq $Wide) { $Narrow } else { [string]$Wide })
  $script:mockCoveredText = ''
}
function Test-HomeEndEscHud { param($Game) return [bool]$script:mockHudVisible }
# 판독 전 전면 확인/전면화 계약용 스텁 (2026-08-07 - 실기에서는 다른 창이 게임을 덮었는지 확인)
function Test-GameForeground { param($Game) return [bool]$script:mockGameFront }
function Focus-Game { param($Game) }   # 전면화 성공 여부는 mockGameFront 로 제어
# 퀘스트 칸이 덮였는지: 여기서는 '뒤에 있는 게임에서 남의 창 글자가 읽힘' = 덮임. 보는 자리와 창 조회는 test_cover_read_entry 의 R15 가 원문으로 봄
function Test-LifeQuestAreaCovered { param($Game) return ((-not $script:mockGameFront) -and -not [string]::IsNullOrEmpty($script:mockCoveredText)) }
function Wait-UserYieldEnd { param($Game, [string]$Context) }   # 손을 뗀 지 오래 - 손을 대고 있는 때와 올리는 횟수는 test_cover_read_entry 의 R15 가 시간이 흐르는 세계에서 봄
$script:mockGameFront = $true
$script:screenCaptureFailing = $false

function Invoke-QuestStateCase {
  param([string]$Text, [bool]$Hud, [bool]$CaptureFailing = $false, $WideText = $null)
  Set-MockQuestText -Narrow $Text -Wide $WideText
  $script:mockHudVisible = $Hud
  $script:screenCaptureFailing = $CaptureFailing
  $script:questOcrCalls = @()
  $script:lifeEmptyWideStreak = 0   # 유예 카운터는 케이스 간 독립 (연속 시퀀스 케이스만 직접 관리)
  $result = Get-LifeQuestState -Game $null
  $script:screenCaptureFailing = $false
  return $result
}
Assert-Case '퀘스트: 생성 직후 실측 (4번 캡처)' (Invoke-QuestStateCase '•채집 장소 탐색 •사과 나부 채집 0/10' $true) 'present'
Assert-Case "퀘스트: '탐색' 누락 실측 (5b)" (Invoke-QuestStateCase '채집 장소 •사과 나구 채집 4/10' $false) 'present'
Assert-Case '퀘스트: 종료 후 실측 (6번) + HUD → absent' (Invoke-QuestStateCase '표] 모험가 길드의 정기 의뢰 (기 •심층 던전 들리어 0/3' $true) 'absent'
Assert-Case '퀘스트: 종료 텍스트 + HUD 없음 → unknown (부재 오판 방지)' (Invoke-QuestStateCase '표] 모험가 길드의 정기 의뢰' $false) 'unknown'
# 2026-08-15 계약 변경(양파 8/10 오완료 실측): 넓은 판독까지 (거의) 빈 것은 트래커 UI 의
# 일시 소멸(연출/페이드)일 수 있어 연속 2회까지 unknown 으로 유예. 3회째부터 기존 HUD 기반
# absent 허용 - 추적 항목이 정말 없는 계정 상태도 유예 뒤 완료 (Codex 합의)
Assert-Case '퀘스트: 빈 판독 + HUD 1회차 → unknown (공백 유예)' (Invoke-QuestStateCase '' $true) 'unknown'
$script:lifeEmptyWideStreak = 0
Set-MockQuestText -Narrow ''; $script:mockHudVisible = $true; $script:screenCaptureFailing = $false; $script:questOcrCalls = @()
$emptySeq = @((Get-LifeQuestState -Game $null), (Get-LifeQuestState -Game $null), (Get-LifeQuestState -Game $null))
Assert-Case '퀘스트: 빈 판독 3연속 → unknown,unknown,absent (유예 2회 소진 후 완료 보장)' (($emptySeq -join ',')) 'unknown,unknown,absent'
Assert-Case '퀘스트: 빈 판독 + HUD 없음 → unknown' (Invoke-QuestStateCase '' $false) 'unknown'
# 양파 오완료의 소멸 확정 판독 실측 - 1번(길드 줄 읽힘)은 absent 유지, 2번(넓은 4자)은 유예
Assert-Case '퀘스트: 실측 1/3 (길드 줄 읽힘 + 재집10) → absent 유지 (단발은 리셋됨)' `
  (Invoke-QuestStateCase '`《•코`협11.:니탈프재집10[주간목표]모험가길드의전기이근' $true -WideText '도시취0들표J.[주간목표]모험가길드의정기의뢰(2)달걀을지켜라!서원한여름을보내는법마음을전합니다&19일') 'absent'
Assert-Case '퀘스트: 실측 2/3 (넓은 판독 4자) → unknown (공백 유예)' `
  (Invoke-QuestStateCase '간표]모험가닐트의정)i의己' $true -WideText '』`夕才') 'unknown'
Assert-Case '퀘스트: 캡처 실패 중 → unknown (텍스트 무관)' (Invoke-QuestStateCase '•채집 장소 탐색' $true $true) 'unknown'
# 2026-08-14 계약 반전: '채집 N/M'은 채집(정지) 단계 트래커의 콤팩트 목표줄 그 자체다
# (계측 실측 19:18:44 '채집0/10:즤뇨…' - 이름이 통째로 깨진 채 퀘스트 생존 중). 구 계약
# (2조각 요구)은 이 줄을 absent 로 봐서 진행 중 오완료를 만들었다 - present 가 정답.
Assert-Case "퀘스트: 콤팩트 목표줄('채집 N/M') → present (2026-08-14 반전)" (Invoke-QuestStateCase '채집 0/10' $true) 'present'
# 3조각(채집/장소/탐색) 중 2개면 present - 한 조각이 깨져도 놓치지 않음 (2026-08-07 사용자 지적)
Assert-Case '퀘스트: 탐색 깨짐 실측 (채집+장소만) → present' (Invoke-QuestStateCase '채집 장소 탐 •백금 광맥 채집 010' $true) 'present'
Assert-Case "퀘스트: '채집' 깨짐 + 장소/탐색 → present" (Invoke-QuestStateCase '차||집 장소 탐색' $true) 'present'
Assert-Case "퀘스트: '장소' 깨짐 + 채집/탐색 → present" (Invoke-QuestStateCase '채집 잠소 탐색 사과나무' $true) 'present'
# 2026-08-15 ⑥ 파급: 조각 1개는 여전히 present 가 아니고, 판독이 짧아(6자) 공백 유예를
# 타 unknown (부재로 안 셈 - 더 보수적. 3연속이면 absent 로 완료됨은 위 시퀀스 케이스가 고정)
Assert-Case "퀘스트: '탐색' 한 조각만 → present 아님 (짧은 판독 유예 unknown)" (Invoke-QuestStateCase '탐색 0/3' $true) 'unknown'
# 순수 판정 단독 진리표
Assert-Case '조각: 채집+장소 → true' (Test-LifeQuestFragments -QuestText '•채집 장소 •사과 나부 채집 0/10') 'True'
Assert-Case '조각: 주간 목표 문구 → false' (Test-LifeQuestFragments -QuestText '표] 모험가 길드의 정기 의뢰 •심층 던전 클리어 0/3') 'False'
Assert-Case '조각: 빈 문자열 → false' (Test-LifeQuestFragments -QuestText '') 'False'
# 2026-08-14 네이티브 계측 실측: 채집(정지) 단계 트래커는 제목줄 없이 '{대상}채집 N/M' 만
# 남는다 - 조각 2-of-3 이 구조적으로 불가능해 진행 중 오완료(사과나무 6/10·헤이즐넛 0/10).
# 아래 present 4건은 실사고 판독 원문 그대로
Assert-Case '조각: 콤팩트 목표줄(분모 소실) → true' (Test-LifeQuestFragments -QuestText '7•둥지채집0/[주간목표]모험가길두의정기의뢰(2)') 'True'
Assert-Case '조각: 콤팩트 목표줄(이름 깨짐) → true' (Test-LifeQuestFragments -QuestText '들자채집0/10[주간목표]모험가길드의정기의뢰(2)') 'True'
Assert-Case "조각: '집→칩' 깨짐 + 분자/분모 → true" (Test-LifeQuestFragments -QuestText "연')辱나阜자|칩9/10/*晷넣츄보冒가길4의정기호로(2,") 'True'
Assert-Case '조각: 이동 안내 → true' (Test-LifeQuestFragments -QuestText '목적지로이동•길을찾는중••。卜소탐색+목喜1구험)결-」정기의뢰') 'True'
# 오탐 가드: 진성 부재 판독(퀘스트가 정말 없는 트래커 - 길드/이벤트 줄만)은 absent 유지
Assert-Case '조각: 진성 부재(길드 하위 N/M) → false' (Test-LifeQuestFragments -QuestText '[주간목표]모험가길드의정기의뢰(2)던전클리어0/5사냥터클리어4/5') 'False'
Assert-Case '조각: 진성 부재(이벤트 줄) → false' (Test-LifeQuestFragments -QuestText '달걀을지켜라!12일남음시원한여름을보내는법C33일남음마음을전합니다19회=') 'False'
Assert-Case "조각: 같은 개념 이형 중복은 1점 ('채집해집') → false" (Test-LifeQuestFragments -QuestText '채집해집') 'False'
# '재집' 이형 (실측 2회: '둥지재집0/10', '니탈프재집10')
Assert-Case "조각: 재집+장소 → true ('재집' 이형)" (Test-LifeQuestFragments -QuestText '재집 장소 •감자') 'True'
Assert-Case "조각: 채집재집 도 1점 → false (개념별 1점 유지)" (Test-LifeQuestFragments -QuestText '채집재집') 'False'
# ④ 분모 10 카운트 + ⑤ '집→魯' 깨짐 (2026-08-14 깔끔 버섯 7/10 오완료의 소멸 확정 판독)
Assert-Case "조각: 이벤트 끼어듦 + 카운트 소실 → false (absent 유지 - 스트릭은 다음 판독이 리셋)" `
  (Test-LifeQuestFragments -QuestText 'H해섯채집검은구멍출현') 'False'
Assert-Case "조각: '집→魯' 깨짐 훼魯7/10 → true" (Test-LifeQuestFragments -QuestText '훼魯7/10') 'True'
Assert-Case "조각: 전멸 판독이지만 N/10 생존 → true (④)" (Test-LifeQuestFragments -QuestText '4타세터서7/10레0OI') 'True'
# 2026-12-29 눈밭의 '비늘 나무' 73/100: 퀘스트 줄에 번지는 밝은 띠의 끝이 글자에 걸리거나 흰 글이 눈밭에 묻혀 ①~③이 깨지는데, ④는 목표가 100개로 바뀐 뒤(2026-10)로 한 번도 맞지 않았습니다.
# 캐는 중인데 세 번 이어 '없음' 으로 보고 끊긴 것으로 정했습니다. 아래는 모두 그날 1908 창에서 캐는 중에 읽힌 글입니다
foreach ($snowCase in @(
    @('•비늘나무炯寸60/100검은구명출현', '채집 글자가 깨지고 수가 남음'), @('73/100', '수만 남음'), @('•비늘나무채집경/100검은구명출현', '캔 수가 깨지고 목표만 남음'),
    @('•백금광맥채집7200검은구명출현', '빗금이 숫자로 읽힘 (72/100)'), @('제집7100-!생결육구명좋현|', '빗금이 숫자로 읽히고 이름도 깨짐 (73/100)'),
    @('XI나무채집十새/1004`1표]모함1모험가정령44|二0으O-I大6혜돌아가기11뢰(2)|츠고己들이l간님卜음국卜필요해兮15일', '목표 뒤에 옆 글이 숫자로 붙음'))) {
  Assert-Case "조각: 깨진 목표줄 - $($snowCase[1]) → true" (Test-LifeQuestFragments -QuestText $snowCase[0]) 'True'
}
# 미니맵 아래의 게임 시계 '10:21' 이 목표 수처럼 읽힌 글 (2026-10-26 어비스 그림). 둘째는 '/' 앞의 시계 그림까지 숫자로 읽혔다고 친 것(지어낸 글)
foreach ($clockText in @('豊g쎥/1021뮈스트十허상의정박지클리부활6회이내로글리수*', '0/1021뮈스트十허상의정박지클리부활6회이내로글리수*')) {
  Assert-Case "조각: 게임 시계는 목표 수가 아님 → false - $clockText" (Test-LifeQuestFragments -QuestText $clockText) 'False'
}
Assert-Case "조각: '집' 이 없는 …00 은 false (어비스 준비 화면에서 읽힌 글)" (Test-LifeQuestFragments -QuestText '(추천킨스트十<회람>81일남음#000000') 'False'
foreach ($snowOwnerText in @('나무채집8100-104六64', '•비늘나무炯寸60/100검은구명출현')) {
  Assert-Case "소유 범위: 목표 수로만 '있음' 이 된 글은 이름 근거가 아님 (첫째는 '비늘 나무' 를 캐는데 '나무' 만 남은 글) → 미확정 - $snowOwnerText" (Get-LifeQuestOwnerText -QuestText $snowOwnerText) ''
}
Assert-Case "소유 범위: 魯 깨짐도 콤팩트 절단 (헬퍼 공유)" `
  (Get-LifeQuestOwnerText -QuestText '훼魯7/10[주간목표]모험가길드') '훼魯7/10'
Assert-Case "소유 범위: ④ 단독(N/10만) 판독은 미확정 (owner 승격 금지)" `
  (Get-LifeQuestOwnerText -QuestText '4타세터서7/10레0OI') ''
# 소유자 증거 분리 (Codex 반례): 콤팩트 줄 뒤 주간 목표 줄의 긴 이름을 소유자로 집으면 안 됨
Assert-Case '소유 범위: 콤팩트 목표줄까지만 → 나무' `
  (Get-LifeQuestOwner -QuestText (Get-LifeQuestOwnerText -QuestText '•나무채집0/10[주간목표]뾰족나무') -Order @('나무', '뾰족 나무')) '나무'
Assert-Case '소유 범위: 이동 안내만으로는 미확정 (이름 근거 없음)' `
  (Get-LifeQuestOwnerText -QuestText '목적지로이동[주간목표]뾰족나무') ''
Assert-Case '소유 범위: 제목줄 형태는 전체 유지 (기존 계약)' `
  (Get-LifeQuestOwner -QuestText (Get-LifeQuestOwnerText -QuestText '채집 장소 탐색 우물 채집 3/10') -Order @('물', '우물')) '우물'
# 2026-12-29 눈밭에서 '노을 양' 을 캐던 중에 시작: 이름의 앞이 깨져 '양' 만 읽힌 글을 정말 있는 대상 '양' 으로 정해 3분을 기다리다 멈췄습니다. 같은 판에서는 퀘스트 글 뒤로 비친
# 나무의 초록 이름표('뾰족 나무')가 이름으로 잡히기도 했습니다. 고른 대상을 알려 주면 ① 이름은 '채집' 바로 앞에 붙은 것만 보고 ② 고른 이름 안에 든 짧은 이름으로는 정하지 않습니다.
# 차례 = 읽힌 글, 고른 대상('' = 안 알려 줌 - 예전 그대로), 정해지는 이름, 무엇을 보는지. 글은 모두 워커가 읽은 그대로이고, 지어낸 것은 그렇게 적었습니다
foreach ($cutNameCase in @(
    @('수채집장소탐색양채집33/100', '노을 양', '', "끝만 남은 '노을 양' (멈춘 판의 글)"), @('수채집장소탐색양채집33/100', '양', '양', '고른 대상이 바로 그 이름'),
    @('수채집장소탐색양채집33/100', '뾰족 나무', '양', '고른 이름에 안 든 이름은 다른 대상'), @('수채집장소탐색양채집33/100', '', '양', '고른 대상을 안 알려 줌'),
    @('광맥채집31/100검은구멍출현', '백금 광맥', '', "끝만 남은 '백금 광맥' (제목줄이 없는 글)"), @('至나무채집67/100검=구명출현', '비늘 나무', '', "끝만 남은 '비늘 나무'"),
    @('수채집장소탐색•결원빛무리채집3/100', '설원 빛 무리', '', "끝만 남은 '설원 빛 무리'"),
    @('수채집장소탐색양채집33/100', '양파', '', "앞에 든 이름이어도 같음 ('양파' 의 '양')"),
    @('수채집장소탐색•노을양채집62/100', '노을 양', '노을 양', '온전한 이름'), @('수채집장소탐색•노을양채집62/100', '양', '노을 양', "'양' 을 골랐어도 긴 이름이 이김"),
    @('수채집장소탐택/노을양재십14/130', '양', '노을 양', "'채집' 이 '재십' 으로 깨짐 - 이 글을 버리면 다음에 읽힌 '양' 을 고른 대상으로 봄"),
    @('부세轡황자탐스4노을양집25/100', '노을 양', '노을 양', "'채' 가 빠짐"),
    @('•둥지채칩9/10', '둥지', '둥지', "'집' 이 '칩' 으로 깨짐 (읽힌 적 있는 '칩9/10' 앞에 이름을 붙인 글)"), @('깔끔버섯훼魯7/10', '깔끔 버섯', '깔끔 버섯', "'채집' 이 '훼魯' 로 깨짐 (읽힌 적 있는 '훼魯7/10' 앞에 이름을 붙인 글)"),
    @('수채집장소탐색뾰족나무노을양채집41/100', '노을 양', '노을 양', '이름표가 이름 앞에 붙음'), @('수채집장소탐색뾰족나무노을양채집41/100', '뾰족 나무', '노을 양', '〃 이름표와 같은 대상을 고름'),
    @('수채집장소탐색뾰족나무노을양채집41/100', '', '뾰족 나무', '〃 고른 대상을 안 알려 줌'),
    @('•재집장쇠탐색뾰족.나무2色집53/100', '노을 양', '', '이름표만 읽힘'), @('•재집장쇠탐색뾰족.나무2色집53/100', '나무', '', '〃 이름표와 같은 대상을 고름'),
    @('들나무수채집장소탐색•므향채집50/100', '노을 양', '', '이름표가 제목줄 앞에 있음'), @('들나무수채집장소탐색•므향채집50/100', '나무', '', '〃 이름표와 같은 대상을 고름'),
    @('수채집장소탐색갑옷나부채집5/100', '갑옷 나무', '갑옷 나무', '깨진 글자를 고쳐 읽은 글에서 맞음'), @('수채집장소탐색나부채집25/100', '갑옷 나무', '', "〃 끝만 남은 '갑옷 나무'"),
    @('채집장소탐색*40고十맥채집3/10', '철 광맥', '철 광맥', "깨진 이름에 식의 기호 '*' 가 들어 있음 (목록에서 읽힌 깨짐을 퀘스트 글에 넣은 글)"),
    @('채집장소탐색고十맥채집3/10', '은 광맥', '', "깨진 이름으로 맞은 '광맥' 도 끝만 남은 것으로 봄 (목록에서 읽힌 깨짐을 퀘스트 글에 넣은 글)"),
    @('수채집장소탐색•순부채집98/100', '순무', '순무', "작은 창의 '순무' (2026-12-25)"), @('수채집장소탐색•순부채집98/100', '', '순무', "〃 고른 대상을 안 알려 줌 ('남은 퀘스트' 확인이 부르는 꼴)"))) {
  Assert-Case "소유: $($cutNameCase[3]) - 고른 대상 '$($cutNameCase[1])' · 글 '$($cutNameCase[0])'" `
    $(try { Get-LifeQuestOwner -QuestText (Get-LifeQuestOwnerText -QuestText $cutNameCase[0]) -Order (Get-LifeAllTargetNames) -TargetName $cutNameCase[1] } catch { "오류: $_" }) $cutNameCase[2]
}
# ── ②a 좁은 판독 → 넓은 판독 2단 구조 (2026-08-09 감사 - 이전 스텁으로는 검증 불가였음) ──
# 실사고: 획득 경험치 배지가 첫 줄(좁은 ROI)을 덮고 퀘스트는 아래로 밀렸는데, 좁은 판독만
# 보고 '없음'으로 확정해 진행 중인 채집을 완료로 처리했습니다.
Assert-Case '2단: 좁은 판독은 배지, 넓은 판독에 퀘스트 → present' `
  (Invoke-QuestStateCase '획득 경험치 +1,250' $true -WideText '•채집 장소 탐색 •사과 나무 채집 3/10') 'present'
Assert-Case '2단: 넓은 판독까지 없고 HUD 있으면 absent' `
  (Invoke-QuestStateCase '획득 경험치 +1,250' $true -WideText '표] 모험가 길드의 정기 의뢰') 'absent'
Assert-Case '2단: 위 present 케이스는 두 영역을 모두 읽었음' `
  (($script:questOcrCalls -join ',')) 'narrow,wide'
# 좁은 판독에서 이미 보이면 넓은 판독은 부르지 않습니다 (불필요한 캡처 비용 방지)
Invoke-QuestStateCase '•채집 장소 탐색 0/10' $true | Out-Null
Assert-Case '2단: 좁은 판독 성공이면 넓은 판독 생략' (($script:questOcrCalls -join ',')) 'narrow'
# 눈밭 사고의 세 판독(2026-12-29 13:13:52 · 56 · 59)을 차례로 - '없음' 이 이어지지 않아야 합니다. 마지막 행은 같은 판을 다 캔 뒤의 판독입니다
$snowStates = @(foreach ($reading in @(@('', 'XIXF들하자i칩\100•二0-구로.•스-0'), @('73/100', 'XIÄF타세73/100•二0-구로.'),
      @('제집7100-!생결육구명좋현|', 'EW•.H匐m7100가검은구명출현도아가기[주간목표]모험가길드의정기의뢰(기모험)卜길드의고난도심층공략016시간남음기가필요해'))) {
    Invoke-QuestStateCase $reading[0] $true -WideText $reading[1]
  })
Assert-Case '2단: 눈밭 사고의 세 판독 → 첫째만 absent' ($snowStates -join ',') 'absent,present,present'
Assert-Case '2단: 눈밭 - 좁은 판독은 알림만, 넓은 판독에 수가 남음 → present' `
  (Invoke-QuestStateCase '검은구명출현' $true -WideText '타세47/100검은구멍출현골란으로돌아가기[주간목표]모험가길드의정기의뢰(2)모험)卜길드의고난도심층공략17人l간남음') 'present'
Assert-Case '2단: 눈밭 - 다 캔 뒤 → absent' (Invoke-QuestStateCase '요일던전으로이동오늘은안할래' $true -WideText '수요일던전소탕요일던전으로이동오늘은안할래백색골') 'absent'

# 다른 창이 게임을 덮은 상태: 판독이 남의 창 글자여도 '없음'으로 확정하면 안 됨 (2026-08-07 실사고)
$script:mockGameFront = $false
# 게임 안에는 퀘스트가 멀쩡히 있는데(narrow) 화면은 다른 창이 덮은 상태 - 여기서 absent 로
# 확정하면 남의 채집을 망칩니다 (present 우선 비대칭 계약)
Set-MockQuestText -Narrow '•채집 장소 탐색 •사과 나무 채집 3/10'
$script:mockCoveredText = 'mabinogi_gui.ps1 GroupBox Label CheckBox RadioButton commit origin/main'
$script:mockHudVisible = $true
Assert-Case '퀘스트: 게임이 뒤에 있고 전면화도 실패 → unknown (완료로 안 셈)' (Get-LifeQuestState -Game $null) 'unknown'

# ②b 전면화 성공 후 재판독 (Focus-Game 이 실제로 전면화에 성공한 경우).
# 예전 스텁은 이 경로를 한 번도 밟지 않아, 재판독 두 줄을 지워도 회귀가 초록이었습니다.
function Focus-Game { param($Game) $script:mockGameFront = $true }
$script:mockGameFront = $false
Set-MockQuestText -Narrow '' -Wide '•채집 장소 탐색 •백금 광맥 채집 2/10'
$script:mockCoveredText = '설정 저장 빌드 로그 커밋'
$script:questOcrCalls = @()
Assert-Case '전면화: 성공 후 재판독에서 퀘스트 발견 → present' (Get-LifeQuestState -Game $null) 'present'
Assert-Case '전면화: 재판독도 좁은→넓은 순서 (총 4회 판독)' `
  (($script:questOcrCalls -join ',')) 'narrow,wide,narrow,wide'
$script:mockGameFront = $false
Set-MockQuestText -Narrow '' -Wide ''
$script:mockCoveredText = '설정 저장 빌드 로그 커밋'
$script:mockHudVisible = $true
# 2026-08-15 ⑥ 파급: 전면화 후 재판독까지 비면 이제 첫 회는 공백 유예 unknown (3연속이면
# absent 로 완료됨은 유예 시퀀스 케이스가 고정 - 부재로 안 세는 보수적 방향)
$script:lifeEmptyWideStreak = 0
Assert-Case '전면화: 성공했는데 재판독도 비면 유예 unknown (구 계약 absent)' (Get-LifeQuestState -Game $null) 'unknown'
# 옆에 둔 창을 쓰는 중이어도 퀘스트 칸이 보이면 그 글로 정합니다 (2026-12-27 '다른 창' 점검 - '없음' 마다 손을 뗄 때까지 기다리면 그사이 캔 수를 못 봄)
$script:mockGameFront = $false
Set-MockQuestText -Narrow '' -Wide '표] 모험가 길드의 정기 의뢰'
$script:questOcrCalls = @()
Assert-Case '전면화: 앞 창이 아니어도 퀘스트 칸이 보이면 올리지 않고 정함 (두 번만 읽음)' `
  ('{0} · {1} · 앞 창 {2}' -f (Get-LifeQuestState -Game $null), ($script:questOcrCalls -join ','), $script:mockGameFront) 'absent · narrow,wide · 앞 창 False'
function Focus-Game { param($Game) }   # 원래 계약(전면화 성공 여부는 mockGameFront 로 제어)으로 복구
$script:mockGameFront = $true
$script:mockCoveredText = ''

# ── ②c 다음 판독까지의 3초 (2026-12-29) ──
# 게임은 진행 중인 퀘스트 줄에 3초마다 빛을 지나가게 하고 그 순간에는 글이 깨집니다. 우리도 3초마다 읽어서 이어서 걸리므로, '없음' 을 읽은 뒤에는 가운데서 한 번 더 읽습니다.
# 값 = 돌려준 것 · 읽은 때(초) · 모두 걸린 초 · 이어 센 '없음' · 남은 글(앞 = 바로 앞 판독의 것) · 넓은 칸 공백을 센 수 (앞에서 1, 못 본 판독은 2 로 올림)
function Invoke-NextReadCase {
  param([int]$Streak, [string]$State = 'absent', [double]$ReadSeconds = 0.4, [switch]$CaptureLost)
  $clock = @{ Now = 0.0; ReadAt = @() }
  function Get-Date { return ([datetime]'2026-12-29T00:00:00').AddSeconds($clock.Now) }
  function Start-Sleep { param([double]$Seconds, [int]$Milliseconds) $clock.Now += $Seconds + $Milliseconds / 1000 }
  function Get-LifeQuestState {
    param($Game)
    $clock.ReadAt += $clock.Now
    $clock.Now += $ReadSeconds
    $script:lifeQuestStateEvidence = @{ Narrow = '가운데' }
    $script:lifeEmptyWideStreak = $(if ($State -eq 'present') { 0 } else { 2 })
    if ($CaptureLost) { $script:screenCaptureFailing = $true }
    return $State
  }
  $script:lifeEmptyWideStreak = 1
  $script:lifeQuestStateEvidence = @{ Narrow = '앞' }
  $answer = @(Wait-LifeNextRead -Game $null -AbsentStreak ([ref]$Streak)) -join ','
  $script:screenCaptureFailing = $false
  return ('{0} · 읽은 때 [{1}] · {2:0.0#}초 · 없음 {3} · 글 {4} · 공백 {5}' -f $answer, ($clock.ReadAt -join ','), $clock.Now, $Streak, $script:lifeQuestStateEvidence.Narrow, $script:lifeEmptyWideStreak)
}
Assert-Case "3초 쉬기: 이어 센 '없음' 이 없으면 읽지 않고 그냥 쉼" (Invoke-NextReadCase -Streak 0 -State 'present') 'False · 읽은 때 [] · 3.0초 · 없음 0 · 글 앞 · 공백 1'
Assert-Case "3초 쉬기: '없음' 뒤에는 1.5초에 한 번 더 읽고, 보이면 센 것을 비우고 바로 참 (남은 1.5초는 안 쉼)" (Invoke-NextReadCase -Streak 2 -State 'present') 'True · 읽은 때 [1.5] · 1.9초 · 없음 0 · 글 가운데 · 공백 0'
Assert-Case "3초 쉬기: 〃 또 '없음' 이면 세지도 비우지도 않고 모두 3초 (읽는 데 든 시간은 남은 기다림에서 뺌)" (Invoke-NextReadCase -Streak 1) 'False · 읽은 때 [1.5] · 3.0초 · 없음 1 · 글 앞 · 공백 1'
Assert-Case "3초 쉬기: 〃 '모름' 도 같음" (Invoke-NextReadCase -Streak 1 -State 'unknown') 'False · 읽은 때 [1.5] · 3.0초 · 없음 1 · 글 앞 · 공백 1'
Assert-Case "3초 쉬기: 〃 화면이 안 그려졌으면 센 것을 비움 (끊김 앞뒤의 '없음' 은 이어진 것이 아님)" (Invoke-NextReadCase -Streak 2 -State 'unknown' -CaptureLost) 'False · 읽은 때 [1.5] · 3.0초 · 없음 0 · 글 앞 · 공백 1'
Assert-Case '3초 쉬기: 〃 읽는 데 1.5초를 넘기면 더 쉬지 않음' (Invoke-NextReadCase -Streak 1 -ReadSeconds 2) 'False · 읽은 때 [1.5] · 3.5초 · 없음 1 · 글 앞 · 공백 1'
Assert-Case '3초 쉬기: 〃 읽는 자리에서 가려진 것이 걷히기를 1분 기다린 때도' (Invoke-NextReadCase -Streak 1 -ReadSeconds 60) 'False · 읽은 때 [1.5] · 61.5초 · 없음 1 · 글 앞 · 공백 1'
$script:lifeEmptyWideStreak = 0; $script:lifeQuestStateEvidence = $null

# ── ③ 카운트 추출 (로그 보조) ──
Set-MockQuestText -Narrow '채집 장소 • 사과 나구 채집 4/10'
Assert-Case '카운트: 실측 4/10' (Get-LifeQuestCountText -Game $null) '4/10'
Set-MockQuestText -Narrow '모험가 길드의 정기 의뢰'
Assert-Case '카운트: 숫자 없음 → 빈 문자열' (Get-LifeQuestCountText -Game $null) ''

# ── ④ 대상 목록 행 조합 / 다중 스케일 탐색 (단어 OCR 스텁) ──
$script:wordsByScale = @{}
function Get-GameRegionOcrWords {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale, $Engine)
  if ($script:wordsByScale.ContainsKey([int]$Scale)) { return $script:wordsByScale[[int]$Scale] }
  return @()
}
# 행 조합: 같은 행(Y ±14)의 조각을 순서대로 붙이고, Lv 열(x>=1100)은 제외
$script:wordsByScale = @{
  4 = @(
    @{ Text = '사과'; X = 900; Y = 280 },
    @{ Text = '나무'; X = 958; Y = 281 },
    @{ Text = 'Lv.1'; X = 1150; Y = 280 },
    @{ Text = '차나무'; X = 930; Y = 371 }
  )
}
$rows = @(Get-LifeTargetRows -Game $null -Scale 4)
Assert-Case '행 조합: 행 수 (Lv 열 제외 후 2행)' $rows.Count '2'
Assert-Case '행 조합: 조각 결합 + Lv 미포함' ([string]$rows[0].Text) '사과나무'
Assert-Case '행 조합: 두 번째 행 분리 (Y 간격 90)' ('{0}@{1}' -f $rows[1].Text, $rows[1].Y) '차나무@371'
# GUI 실기 23:24 실사고: '뾰족 나무'의 두 단어가 Y 중심 1~2px 차이로 전역 정렬에서 뒤집혀
# '나무뾰족'으로 조합 → 정확 일치 전부 실패. 행 내 X 재정렬 계약 진리표
$script:wordsByScale = @{ 4 = @(
    @{ Text = '나무'; X = 880; Y = 304 },
    @{ Text = '뾰족'; X = 840; Y = 306 }
  ) }
$rows = @(Get-LifeTargetRows -Game $null -Scale 4)
Assert-Case '행 조합: Y 어긋난 두 단어도 행 내 X 순서로 결합 (실사고 재현)' ([string]$rows[0].Text) '뾰족나무'
Assert-Case "이름: 실측 이형 흰껍질나부 (나무→나부 깨짐)" (Test-LifeNameMatches -RowText '흰껍질나부' -TargetName '흰 껍질 나무') 'True'
# '나무→나부' 공통 규칙: 이형 미등록 대상도 판독 치환 사본으로 매칭 (리뷰 - 일부 등록의 빈틈)
Assert-Case "이름: 공통 규칙 뾰족나부 → 뾰족 나무" (Test-LifeNameMatches -RowText '뾰족나부' -TargetName '뾰족 나무') 'True'
Assert-Case "이름: 공통 규칙 나부 → 나무" (Test-LifeNameMatches -RowText '나부' -TargetName '나무') 'True'
Assert-Case "이름: 공통 규칙 오탐 방지 (차나부 ≠ 사과나무)" (Test-LifeNameMatches -RowText '차나부' -TargetName '사과나무') 'False'
Assert-Case "이름: 공통 규칙 + 이형 조합 (ÅI과나부 → 사과나무 이형)" (Test-LifeNameMatches -RowText 'ÅI과나부' -TargetName '사과 나무') 'True'
# 광석 계열 실측 깨짐 (2026-08-07 라운드 18: '운철'→'문철' 로 미발견)
Assert-Case "이름: 실측 이형 문철광맥 → 운철 광맥" (Test-LifeNameMatches -RowText '문철광맥' -TargetName '운철 광맥') 'True'
Assert-Case "이름: 실측 이형 으광맥 → 은 광맥" (Test-LifeNameMatches -RowText '으광맥' -TargetName '은 광맥') 'True'
Assert-Case "이름: 광석 이형이 다른 대상으로 번지지 않음" (Test-LifeNameMatches -RowText '문철광맥' -TargetName '은 광맥') 'False'
# 아래 탐색 케이스들이 쓰는 원래 모의 데이터 복원
$script:wordsByScale = @{
  4 = @(
    @{ Text = '사과'; X = 900; Y = 280 },
    @{ Text = '나무'; X = 958; Y = 281 },
    @{ Text = 'Lv.1'; X = 1150; Y = 280 },
    @{ Text = '차나무'; X = 930; Y = 371 }
  )
}
# 탐색 스캔 계약 (2026-08-06 속도 개선): s4→s5 판독 1벌로 찾기+행 증거(Rows) 동시 반환
$scan = Find-LifeTargetScan -Game $null -TargetName '사과나무'
Assert-Case '탐색: s4 에서 사과나무 → Y=280 + Rows 공유(2행)' ('{0}/r{1}' -f $scan.Y, @($scan.Rows).Count) '280/r2'
# 다중 스케일 폴백: s4 판독 실패(빈) → s5 에서 발견, Rows 는 첫 성공 스케일(s5) 결과
$script:wordsByScale = @{ 5 = @(@{ Text = '사과나무'; X = 930; Y = 282 }) }
$scan = Find-LifeTargetScan -Game $null -TargetName '사과나무'
Assert-Case '탐색: s4 실패 → s5 폴백' ('{0}/r{1}' -f $scan.Y, @($scan.Rows).Count) '282/r1'
# 이형 행도 탐색 성공
$script:wordsByScale = @{ 4 = @(@{ Text = '읽힌거미줄'; X = 930; Y = 642 }) }
Assert-Case '탐색: 이형 행(읽힌거미줄) → 얽힌 거미줄 매칭' ((Find-LifeTargetScan -Game $null -TargetName '얽힌 거미줄').Y) '642'
# 미발견 → Y=$null + 행 증거는 유지 (호출부가 끝 판정/스크롤에 사용)
$script:wordsByScale = @{ 4 = @(@{ Text = '차나무'; X = 930; Y = 371 }) }
$scan = Find-LifeTargetScan -Game $null -TargetName '사과나무'
Assert-Case '탐색: 미발견 → Y null + 행 증거 유지' ('{0}/r{1}' -f ($null -eq $scan.Y), @($scan.Rows).Count) 'True/r1'
# 전 스케일 빈 판독 → Rows 0 (호출부 탐색 중단 근거)
$script:wordsByScale = @{}
$scan = Find-LifeTargetScan -Game $null -TargetName '사과나무'
Assert-Case '탐색: 판독 전멸 → Rows 0' (@($scan.Rows).Count) '0'
# 순서 기반 위치 계산 (추수 밀/콩/쌀처럼 이름이 전혀 안 읽히는 대상 - 2026-08-07 실측)
$harvestOrder = @('밀', '옥수수', '콩', '쌀', '귀리')
$scan = Find-LifeTargetScan -Game $null -TargetName '밀' -Order $harvestOrder -FreshList
Assert-Case '탐색: 최상단 직후 순서 계산 - 밀(1번째) → y394' ('{0}/{1}' -f $scan.Y, $scan.Source) '394/index'
$scan = Find-LifeTargetScan -Game $null -TargetName '쌀' -Order $harvestOrder -FreshList
Assert-Case '탐색: 순서 계산 - 쌀(4번째) → y664' ('{0}/{1}' -f $scan.Y, $scan.Source) '664/index'
# FreshList 가 아니면(스크롤 뒤) 순서 계산 금지 - 첫 행 기준이 맞지 않음
$scan = Find-LifeTargetScan -Game $null -TargetName '밀' -Order $harvestOrder
Assert-Case '탐색: 스크롤 후에는 순서 계산 금지 → null' ($null -eq $scan.Y) 'True'
# 화면 밖(6번째 이상)은 계산해도 클릭 불가 → null
$scan = Find-LifeTargetScan -Game $null -TargetName '귀리' -Order $harvestOrder -FreshList
Assert-Case '탐색: 5번째(귀리) → y754 는 목록 밖이라 null' ($null -eq $scan.Y) 'True'

# ── ④b 목록 순서 격자 추론 (2026-08-06: WinRT OCR 이 1글자 '물'을 전 스케일에서 놓침) ──
$daily = @('둥지', '거미줄', '물', '우물', '젖소', '사과 나무', '차나무', '거미줄 뭉치', '헤이즐넛', '얽힌 거미줄')
# 실측 판독(01_초기 캡처): 둥지@394, 거미줄@484, 우물@665 - 물@574 만 누락
$realRows = @(@{ Text = '둥지'; Y = 394 }, @{ Text = '거미줄'; Y = 484 }, @{ Text = '우물'; Y = 665 })
$waterEstimate = Get-LifeTargetRowByOrder -Rows $realRows -Order $daily -TargetName '물'
Assert-Case '격자: 실측 누락 행(물) 추론 → 574 + 앵커 3개(강한 신뢰도)' ('{0}/a{1}' -f $waterEstimate.Y, $waterEstimate.AnchorCount) '574/a3'
Assert-Case '격자: 판독된 대상은 그대로 (우물)' ((Get-LifeTargetRowByOrder -Rows $realRows -Order $daily -TargetName '우물').Y) '665'
# 앵커 2개면 약한 추론 (상세 제목 확인 없이는 진행 금지 계약)
$twoAnchors = @(@{ Text = '둥지'; Y = 394 }, @{ Text = '거미줄'; Y = 484 })
Assert-Case '격자: 앵커 2개 → 약한 추론 표시' ((Get-LifeTargetRowByOrder -Rows $twoAnchors -Order $daily -TargetName '물').AnchorCount) '2'
# 아이콘 조각이 붙은 행('4거미줄')도 앵커로 인정해야 신뢰도가 확보됨 (라운드 7 실측)
$noisyRows = @(@{ Text = '등지'; Y = 394 }, @{ Text = '4거미줄'; Y = 484 }, @{ Text = '우물'; Y = 665 })
$noisyEstimate = Get-LifeTargetRowByOrder -Rows $noisyRows -Order $daily -TargetName '물'
Assert-Case '격자: 잡음 섞인 행도 앵커 인정 → 앵커 3개' ('{0}/a{1}' -f $noisyEstimate.Y, $noisyEstimate.AnchorCount) '574/a3'
# ── 최상단 판정 (Test-LifeListAtTop - 2026-08-12 실사고: 첫 항목 '광맥'이 '과D테'로
#    깨지는 창에서 이름 근거가 죽어 매 회전 헛드래그 → 앵커 기하 근거 추가) ──
$miningOrderFull = @('광맥', '철 광맥', '얼음', '석탄 광맥', '동 광맥', '백동 광맥', '은 광맥', '운철 광맥', '백금 광맥')
$topSceneRows = @(
  @{ Text = '광석캐기'; Y = 178 }, @{ Text = '곡괭이로광맥을개서쓸만한광석을찾습니다.'; Y = 212 },
  @{ Text = 'Lv.3730,342'; Y = 316 },
  @{ Text = '과D테'; Y = 394 }, @{ Text = '철광맥'; Y = 484 }, @{ Text = '어므'; Y = 574 }, @{ Text = '석탄광맥'; Y = 664 })
Assert-Case '최상단: 실사고 배치(헤더 3행 포함, 첫 항목 오독) → 앵커 기하로 인정' `
  (Test-LifeListAtTop -Rows $topSceneRows -Order $miningOrderFull) 'True'
# ↑ 이 케이스가 헤더 필터 회귀를 잡는다: 설명 행 '…광맥을…'(Y212)을 안 거르면 포함 매칭
#   앵커(idx0@212)가 간격 사슬을 깨 추론 전체가 null → false 가 된다 (교차 리뷰 반례).
Assert-Case '최상단: 한 행 스크롤 화면 → 거짓 (역산 원점 304)' `
  (Test-LifeListAtTop -Rows @(@{ Text = '철광맥'; Y = 394 }, @{ Text = '석탄광맥'; Y = 574 }) -Order $miningOrderFull) 'False'
Assert-Case '최상단: 첫 항목이 정상 판독되면 이름 근거로 참' `
  (Test-LifeListAtTop -Rows @(@{ Text = '광맥'; Y = 394 }) -Order $miningOrderFull) 'True'
Assert-Case '최상단: 경계 - 역산 원점 382(-12)는 참' `
  (Test-LifeListAtTop -Rows @(@{ Text = '철광맥'; Y = 472 }, @{ Text = '석탄광맥'; Y = 652 }) -Order $miningOrderFull) 'True'
Assert-Case '최상단: 경계 - 역산 원점 381(-13)은 거짓' `
  (Test-LifeListAtTop -Rows @(@{ Text = '철광맥'; Y = 471 }, @{ Text = '석탄광맥'; Y = 651 }) -Order $miningOrderFull) 'False'
# 큰 배치의 줄 간격(83)은 대상을 찾을 때만 씁니다 - 최상단 판정까지 쓰면 조금 내려온 큰 창 목록을 맨 위로 봅니다 (83 으로 역산하면 394)
Assert-Case '최상단: 큰 배치에서 조금 내려온 화면(철 477 · 석탄 643) → 거짓' `
  (Test-LifeListAtTop -Rows @(@{ Text = '철광맥'; Y = 477 }, @{ Text = '석탄광맥'; Y = 643 }) -Order $miningOrderFull) 'False'
Assert-Case '최상단: Order 없음 → 거짓' (Test-LifeListAtTop -Rows $topSceneRows -Order @()) 'False'

# 포함 매칭이 긴 이름 우선이어야 '거미줄 뭉치'가 '거미줄'로 잡히지 않음
$bundleRows = @(@{ Text = '거미줄뭉치'; Y = 461 }, @{ Text = '헤이즐넛'; Y = 551 })
Assert-Case '격자: 거미줄 뭉치 행은 뭉치로 인식 (앞 항목 추론 정확)' `
  ((Get-LifeTargetRowByOrder -Rows $bundleRows -Order $daily -TargetName '차나무').Y) '371'
# 앵커 1개면 추론 금지 (오클릭 방지)
Assert-Case '격자: 앵커 1개 → null' ($null -eq (Get-LifeTargetRowByOrder -Rows @(@{ Text = '둥지'; Y = 394 }) -Order $daily -TargetName '물')) 'True'
# 간격 불일치(스크롤 중 판독 등) → 추론 금지
$badRows = @(@{ Text = '둥지'; Y = 394 }, @{ Text = '거미줄'; Y = 520 })
Assert-Case '격자: 간격 불일치 → null' ($null -eq (Get-LifeTargetRowByOrder -Rows $badRows -Order $daily -TargetName '물')) 'True'
# 화면 밖 추론 → null (스크롤 필요)
$topRows = @(@{ Text = '둥지'; Y = 200 }, @{ Text = '거미줄'; Y = 290 })
Assert-Case '격자: 화면 밖(위) 추론 → null' ($null -eq (Get-LifeTargetRowByOrder -Rows $topRows -Order $daily -TargetName '얽힌 거미줄')) 'True'
# 이형 판독 앵커도 인정 (읽힌거미줄 → 얽힌 거미줄)
$variantRows = @(@{ Text = '헤이즐넛'; Y = 460 }, @{ Text = '읽힌거미줄'; Y = 550 })
Assert-Case '격자: 이형 앵커로 앞 항목 추론 (거미줄 뭉치)' ((Get-LifeTargetRowByOrder -Rows $variantRows -Order $daily -TargetName '거미줄 뭉치').Y) '370'
Assert-Case '격자: 목록에 없는 대상 → null' ($null -eq (Get-LifeTargetRowByOrder -Rows $realRows -Order $daily -TargetName '광맥')) 'True'
# 큰 배치(창 너비 1788 부터)는 줄 간격이 90 이 아니라 83 입니다. 한 줄만 건너도 90 으로는 14 가 어긋나 셈을 통째로 포기했고, 이름이 깨진 '백금 광맥' ·
# '은 광맥' 을 목록 끝까지 가서도 못 찾았습니다 (2026-12-29 1908 창). 앞의 두 묶음은 그 그림의 판독 그대로이고, 높이는 그림에서 잰 카드 가운데(568 · 402 · 236 · 564)입니다.
# '석탄 광맥' 은 이미 위로 지나가 셈이 153 이 나옵니다 - 큰 배치의 목록은 173 에서 시작하므로 그 자리는 목록 밖입니다
$largeBottomRows = @(@{ Text = '兮`'; X = 930; Y = 158 }, @{ Text = '0도0고十口H'; X = 930; Y = 232 }, @{ Text = '백동광맥'; X = 930; Y = 319 }, @{ Text = '으고十回H'; X = 930; Y = 398 },
  @{ Text = '문철광맥'; X = 930; Y = 485 }, @{ Text = '•금광액'; X = 930; Y = 568 }, @{ Text = '흑철광맥'; X = 930; Y = 651 })
$largeMiddleRows = @(@{ Text = '석탄광맥'; X = 930; Y = 315 }, @{ Text = '도고十臼H'; X = 930; Y = 394 }, @{ Text = '백동광맥'; X = 930; Y = 481 }, @{ Text = '문철광맥'; X = 930; Y = 646 })
# 한 화면의 줄 간격은 하나입니다 - 이웃마다 90 과 83 가운데 맞는 쪽을 골라 쓰면 안 됩니다 (석탄 → 백동은 83 두 줄, 백동 → 운철은 90 두 줄)
$mixedGapRows = @(@{ Text = '석탄광맥'; X = 930; Y = 315 }, @{ Text = '백동광맥'; X = 930; Y = 481 }, @{ Text = '운철광맥'; X = 930; Y = 661 })
# 바로 붙은 이웃 둘뿐이면 큰 배치에서도 90 에 맞습니다(어긋남 5) - 그때의 답은 전과 같아야 합니다 (같은 날 양털 깎기 맨 아래 그림의 판독)
$largeWoolRows = @(@{ Text = '晷)고스0'; X = 930; Y = 304 }, @{ Text = '그르OE'; X = 930; Y = 397 }, @{ Text = '구름털양'; X = 930; Y = 482 }, @{ Text = '=三0'; X = 930; Y = 653 })
# 위 끝 173 은 큰 배치의 것입니다 - 90 으로 맞은 작은 배치의 목록은 더 위에서 시작하므로 150 부터 그대로 받습니다
$smallTopRows = @(@{ Text = '거미줄'; X = 930; Y = 250 }, @{ Text = '물'; X = 930; Y = 340 })
foreach ($case in @(@('큰 배치 맨 아래', 'mining', $largeBottomRows, '백금 광맥', '568/order-strong'), @('큰 배치 맨 아래', 'mining', $largeBottomRows, '은 광맥', '402/order-strong'),
    @('큰 배치 맨 아래', 'mining', $largeBottomRows, '동 광맥', '236/order-strong'), @('큰 배치 가운데', 'mining', $largeMiddleRows, '은 광맥', '564/order-strong'),
    @('큰 배치에서 위로 지나간 대상', 'mining', $largeBottomRows, '석탄 광맥', '/none'), @('이웃마다 간격이 다름(83 · 90)', 'mining', $mixedGapRows, '은 광맥', '/none'),
    @('큰 배치의 바로 붙은 이웃 둘 = 전처럼 90', 'wool', $largeWoolRows, '노을 양', '662/order'), @('작은 배치의 위 끝은 그대로', 'daily', $smallTopRows, '둥지', '160/order'))) {
  $script:wordsByScale = @{ 4 = @($case[2]) }
  $scan = Find-LifeTargetScan -Game $null -TargetName $case[3] -Order $lifeSkillMenuTable[$case[1]].Order
  Assert-Case "탐색: 이웃 줄로 셈 - $($case[0]) '$($case[3])'" ('{0}/{1}' -f $scan.Y, $scan.Source) $case[4]
}

# ── ④c 생활 창 X 픽셀 판별 진리표 (흐름캡처 6장 실측 색상) ──
function New-PixelColor { param([int]$R, [int]$G, [int]$B) return [System.Drawing.Color]::FromArgb($R, $G, $B) }
Add-Type -AssemblyName System.Drawing
# 캡처 1 (내정보): 교차점 흰색 + 여백 남색 → 열림
Assert-Case '창판별: 내정보(캡처1) → 열림' (Test-LifeWindowClosePixels `
  -CrossA (New-PixelColor 250 249 254) -CrossB (New-PixelColor 255 255 251) `
  -SideA (New-PixelColor 12 23 45) -SideB (New-PixelColor 13 24 44)) 'True'
# 캡처 2 (생활 스킬창): 교차점 흰색 + 여백 검정 → 열림
Assert-Case '창판별: 스킬창(캡처2) → 열림' (Test-LifeWindowClosePixels `
  -CrossA (New-PixelColor 255 255 255) -CrossB (New-PixelColor 255 255 255) `
  -SideA (New-PixelColor 1 2 6) -SideB (New-PixelColor 1 2 6)) 'True'
# 캡처 4 (필드 - 미니맵): 교차점 한 점 어두움 + 여백 밝음 → 닫힘 (이중 탈락)
Assert-Case '창판별: 필드(캡처4) → 닫힘' (Test-LifeWindowClosePixels `
  -CrossA (New-PixelColor 35 44 43) -CrossB (New-PixelColor 252 255 255) `
  -SideA (New-PixelColor 135 141 77) -SideB (New-PixelColor 40 48 51)) 'False'
# 캡처 5 (필드 - 초록 지형): 전부 초록 → 닫힘
Assert-Case '창판별: 필드(캡처5) → 닫힘' (Test-LifeWindowClosePixels `
  -CrossA (New-PixelColor 171 209 96) -CrossB (New-PixelColor 168 206 95) `
  -SideA (New-PixelColor 170 209 100) -SideB (New-PixelColor 19 42 34)) 'False'
# 2차 실기 22:51:46 (미선택 스킬창 - 반투명 배경에 필드 비침, 여백 G103): 상대 대비로 열림
Assert-Case '창판별: 미선택 스킬창(실기 s46 - 비침 배경) → 열림' (Test-LifeWindowClosePixels `
  -CrossA (New-PixelColor 255 255 255) -CrossB (New-PixelColor 255 255 255) `
  -SideA (New-PixelColor 49 96 62) -SideB (New-PixelColor 52 103 67)) 'True'
# 2차 실기 22:51:19 (필드 - 창 닫힌 직후): 교차점부터 어긋남 → 닫힘
Assert-Case '창판별: 필드(실기 s19) → 닫힘' (Test-LifeWindowClosePixels `
  -CrossA (New-PixelColor 65 118 46) -CrossB (New-PixelColor 49 118 49) `
  -SideA (New-PixelColor 158 200 84) -SideB (New-PixelColor 45 52 57)) 'False'
# 경계: 교차점만 밝고 여백도 밝음 (흰 화면 전체) → 닫힘 (상대 대비 요구)
Assert-Case '창판별: 전체 흰 화면 → 닫힘' (Test-LifeWindowClosePixels `
  -CrossA (New-PixelColor 255 255 255) -CrossB (New-PixelColor 255 255 255) `
  -SideA (New-PixelColor 255 255 255) -SideB (New-PixelColor 255 255 255)) 'False'

# ── ⑤ 사이클 시뮬레이션 (자식 프로세스 - 종료 코드 x 호출 궤적 매트릭스) ──
$simPath = Join-Path $PSScriptRoot 'sim_life_cycle.ps1'
function Invoke-CycleSim {
  param([string]$Scenario)
  $simOut = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $simPath -Scenario $Scenario 2>&1
  return @{
    Exit = $LASTEXITCODE
    Menu = @($simOut | Where-Object { "$_" -match '^MENU#' }).Count
    State = @($simOut | Where-Object { "$_" -match '^STATE#' }).Count
    Out = $simOut
  }
}
$sim = Invoke-CycleSim 'unsupported-skill'
Assert-Case '사이클: 미지원 스킬(낚시) → exit 4, 메뉴 미진입' ('{0}/m{1}' -f $sim.Exit, $sim.Menu) '4/m0'
$sim = Invoke-CycleSim 'process-content'
Assert-Case '사이클: 가공 콘텐츠 → exit 4' $sim.Exit '4'
$sim = Invoke-CycleSim 'menu-fail'
Assert-Case '사이클: 메뉴 3회 실패 → exit 4 (재시도 3회 소진)' ('{0}/m{1}' -f $sim.Exit, $sim.Menu) '4/m3'
# 2026-09-09 Codex 사후 리뷰 P1: 메뉴 시퀀스 안에서 양보하고 '화면 그대로라 이어서 진행'한
# 회전($script:lifeMenuYielded 미설정)의 양보가 사이클 한도에서 빠지지 않아, 사용자가 PC 를
# 쓰기만 해도 조건부 정지했습니다. 한도 60초 + 양보 120초 - 연장되면 3회전(m3), 안 되면 m1.
# 2026-09-09 Codex 구현 리뷰 P2 가드: 조작으로 접은 회전은 재시도 미계상(MENU 4회) +
# **재진입 전 대기**(YIELDWAIT 1회). 대기가 빠지면 다음 회전 서두의 잔존 창 X 닫기가
# 조작 중에 취소돼 양보 표시 없이 재시도만 소모됩니다 (Codex 모의: 명시적 양보 0회, 3회 소진)
# ── 2026-09-10 B1: 시작 팝업 가드가 '미전송 클릭'에 소진되던 문제 ──
# 공지 게시판 X 클릭이 사용자 조작으로 취소돼도 $initialPopupRounds 가 올라, 조작 20~30초면
# 10라운드가 소진되고 팝업 처리가 **꺼진 채** 판독으로 넘어갔습니다. 공지는 가장자리 HUD 가
# 그대로 보여 'absent' 로 확정되고 → 메뉴를 열어 **진행 중이던 남의 채집을 끊습니다**
# (이 가드 자체가 2026-08-07 감사가 그 사고 때문에 넣은 것).
$sim = Invoke-CycleSim 'notice-yield-budget'
$noticeCovered = @($sim.Out | Where-Object { "$_" -match '공지가림' }).Count
$noticeYields  = @($sim.Out | Where-Object { "$_" -match '^YIELDWAIT' }).Count
$noticeClicks  = @($sim.Out | Where-Object { "$_" -match '^CLICK#' }).Count
Assert-Case '시작 팝업: 조작 취소는 가드 예산을 쓰지 않는다 (취소 11회 + 전송 1회 = 시도 12회, 양보 11회)' `
  ('{0}/c{1}/y{2}' -f $sim.Exit, $noticeClicks, $noticeYields) '0/c12/y11'
Assert-Case '시작 팝업: 공지가 덮인 채로는 퀘스트를 판독하지 않는다 (남의 채집을 끊지 않음)' `
  $noticeCovered 0
# 커서 미확인은 **자동화의 실패 시도**라 기존대로 라운드를 소모합니다 (사용자 양보와 구별).
# 10회 연속 실패하면 가드 소진 경계가 그대로 남는데, 이번 범위 밖으로 확인된 사항입니다.
$sim = Invoke-CycleSim 'notice-cursor-budget'
# ★ YIELDWAIT=0 만으로는 부족합니다 (2026-09-10 Codex 구현 리뷰 P2): '커서 실패를 대기 없이
#   면제'하는 변이를 넣으면 첫 판독 전 클릭이 10→16회로 늘어나는데도 그 단언은 통과합니다.
#   **첫 STATE# 이전의 CLICK# 이 정확히 10회**인지를 세야 라운드 상한이 지켜졌음이 증명됩니다.
#   (전체 클릭 수로 세면 안 됩니다 - 이후 메뉴 회전에서도 공지 클릭이 나가 총 13회입니다)
$cursorTrace = @($sim.Out | Where-Object { "$_" -match '^(CLICK#|STATE#)' })
$firstStateAt = [array]::IndexOf(@($cursorTrace | ForEach-Object { [bool]("$_" -match '^STATE#') }), $true)
$clicksBeforeFirstState = $(if ($firstStateAt -lt 0) { @($cursorTrace).Count } else { $firstStateAt })
Assert-Case '시작 팝업: 커서 미확인은 양보하지 않고 라운드 상한(10)만 소모한다 (계약)' `
  ('{0}/y{1}/c{2}' -f $sim.Exit, (@($sim.Out | Where-Object { "$_" -match '^YIELDWAIT' }).Count), $clicksBeforeFirstState) '4/y0/c10'
# 공통 처리부가 **공지 분기 전용이 아님**을 잡습니다 - 구매 스윕·주간 리셋도 같은 계약
foreach ($popupCase in @('purchase-yield-budget', 'weekly-yield-budget')) {
  $sim = Invoke-CycleSim $popupCase
  Assert-Case "시작 팝업($popupCase): 조작 취소는 가드 예산을 쓰지 않는다 (시도 12·양보 11·메뉴 0)" `
    ('{0}/c{1}/y{2}/m{3}' -f $sim.Exit, (@($sim.Out | Where-Object { "$_" -match '^CLICK#' }).Count), (@($sim.Out | Where-Object { "$_" -match '^YIELDWAIT' }).Count), $sim.Menu) '0/c12/y11/m0'
}
# ── 구현 단위 ④′ (2026-10-18): 주간 리셋 캡처 실패 게이트 회전의 시작 확인 - 행 GL1~GL5 ──
# 주간 리셋 닫기는 두 번째 판독(닫기 탐색)이 캡처 실패를 등록하면 포커스·클릭·클릭 메타 쓰기 없이 $true 를 돌려줍니다(게이트 - sim 의 주간 모의가
# 그 모형이고, 게이트 자체는 test_popup_helper_yield 섹션 6 이 원문으로 지킴). 시작 확인 루프는 그 회전에서 옛 클릭 메타를 읽지 않고 팝업 가드
# 라운드도 쓰지 않은 채 다음 회전 서두의 동결 블록으로 가야 합니다(한 줄 갈래 - 규칙 4 · 규칙 15 ②).
#   경로 둘 - 직접 호출(스윕이 거짓일 때의 elseif: GL1·GL2·GL5) · 스윕 안 주간 처리(월요일 실제 경로: GL3·GL4)
#   옛 메타 셋 - 미전송 user-active(GL1·GL3) · 미전송 cursor-not-ready(GL2·GL4) · 전송 True/''(GL5 - 갈래 조건에 옛 메타 항을 더한 꼴은 이 행만 잡음)
#   갈래가 없으면 GL1·GL3 은 옛 user-active 로 양보하고(y1), GL2·GL4·GL5 는 게이트 회전마다 라운드를 써 10회째 가드가 꺼진 채 첫 판독으로 갑니다(x1 · cb0).
#   'cb' 는 첫 STATE# 앞 CLICK# 수(위 커서 미확인 행과 같은 셈) - 갈래 본문에서 라운드를 로그 없이 쓰는 꼴은 소진 줄 0 · 전체 클릭 1 이라 'cb' 로만 갈립니다
foreach ($gateCase in @(
    @{ Row = 'GL1'; Scenario = 'weekly-capture-gate-stale-yield'; Rounds = $false; Label = '직접 호출 · 옛 메타 user-active' },
    @{ Row = 'GL2'; Scenario = 'weekly-capture-gate-rounds'; Rounds = $true; Label = '직접 호출 · 옛 메타 cursor-not-ready' },
    @{ Row = 'GL3'; Scenario = 'weekly-capture-gate-stale-yield-sweep'; Rounds = $false; Label = '스윕 경로 · 옛 메타 user-active' },
    @{ Row = 'GL4'; Scenario = 'weekly-capture-gate-rounds-sweep'; Rounds = $true; Label = '스윕 경로 · 옛 메타 cursor-not-ready' },
    @{ Row = 'GL5'; Scenario = 'weekly-capture-gate-rounds-sent'; Rounds = $true; Label = '직접 호출 · 옛 메타 전송' })) {
  $sim = Invoke-CycleSim $gateCase.Scenario
  $gateTurns = @($sim.Out | Where-Object { "$_" -match '^WEEKLYGATE' }).Count
  if ($gateCase.Rounds) {
    $gateTrace = @($sim.Out | Where-Object { "$_" -match '^(CLICK#|STATE#)' })
    $gateFirstStateAt = [array]::IndexOf(@($gateTrace | ForEach-Object { [bool]("$_" -match '^STATE#') }), $true)
    $gateClicksBeforeFirstState = $(if ($gateFirstStateAt -lt 0) { @($gateTrace).Count } else { $gateFirstStateAt })
    Assert-Case "$($gateCase.Row) 시작 팝업(주간 캡처 실패 게이트 10회 · $($gateCase.Label)): 팝업 가드 라운드를 쓰지 않음 - 소진 줄 0 · 첫 판독 앞 닫기 1" `
      ('{0}/g{1}/x{2}/cb{3}' -f $sim.Exit, $gateTurns, (@($sim.Out | Where-Object { "$_" -match '시작 확인 팝업 가드 소진' }).Count), $gateClicksBeforeFirstState) '0/g10/x0/cb1'
  } else {
    Assert-Case "$($gateCase.Row) 시작 팝업(주간 캡처 실패 게이트 1회 · $($gateCase.Label)): 옛 메타를 읽지 않음 - 양보 0 · 동결 탐침 1 · 복구 뒤 닫기 1" `
      ('{0}/g{1}/y{2}/p{3}/c{4}' -f $sim.Exit, $gateTurns, (@($sim.Out | Where-Object { "$_" -match '^YIELDWAIT' }).Count), (@($sim.Out | Where-Object { "$_" -match '^PROBE#' }).Count), (@($sim.Out | Where-Object { "$_" -match '^CLICK#' }).Count)) '0/g1/y0/p1/c1'
  }
}
# 양보한 시간이 사이클 마감에 반영되는가 - 반영 안 되면 한도 60초가 양보 100초에 끊깁니다
$sim = Invoke-CycleSim 'notice-yield-deadline'
Assert-Case '시작 팝업: 양보 100초가 사이클 한도(60초)에 반영돼 끊기지 않는다' `
  ('{0}/{1}' -f $sim.Exit, (@($sim.Out | Where-Object { "$_" -match '사이클 한도 초과' }).Count)) '0/0'

# 메뉴를 열기 전에 뜬 공지의 닫기가 물러나면 메뉴를 열지 않고 기다린 뒤 다시 봄 (2026-12-27 '다른 창' 설계 나28)
$sim = Invoke-CycleSim 'menu-notice-yield'
Assert-Case '사이클: 공지 닫기가 물러난 회전은 메뉴를 열지 않고 재시도도 안 씀 (누르기 4 · 기다림 3 · 메뉴 1 · 공지가 덮인 채 연 메뉴 0)' `
  ('{0}/c{1}/y{2}/m{3}/{4}' -f $sim.Exit, (@($sim.Out | Where-Object { "$_" -match '^CLICK#' }).Count), (@($sim.Out | Where-Object { "$_" -match '^YIELDWAIT' }).Count), $sim.Menu,
    (@($sim.Out | Where-Object { "$_" -match '^MENUCOVERED' }).Count)) '0/c4/y3/m1/0'
$sim = Invoke-CycleSim 'menu-yield-folded'
Assert-Case '사이클: 조작으로 접은 회전은 재시도 미계상 (MENU 4회 = 미계상 1 + 정상 3)' `
  ('{0}/m{1}' -f $sim.Exit, $sim.Menu) '4/m4'
Assert-Case '사이클: 접은 회전은 재진입 전에 조작이 끝나기를 기다림' `
  (@($sim.Out | Where-Object { "$_" -match '^YIELDWAIT 채집 메뉴 재시도' }).Count) 1
$sim = Invoke-CycleSim 'menu-yield-continues'
Assert-Case '사이클: 이어서 진행한 회전의 양보도 사이클 한도에서 빠짐 (한도 60초 + 양보 120초 → 3회전)' `
  ('{0}/m{1}' -f $sim.Exit, $sim.Menu) '4/m3'
# STATE 수 = 초기 확인분 + 생성 확인분 + 대기 판독분 (완료 판정 전 전면화 재확인은 제거됨)
$sim = Invoke-CycleSim 'happy'
Assert-Case '사이클: 정상 (초기 3회 + 생성 확인 2회 + absent 3연속) → exit 0' ('{0}/m{1}/s{2}' -f $sim.Exit, $sim.Menu, $sim.State) '0/m1/s8'
$sim = Invoke-CycleSim 'confirm-retry'
Assert-Case '사이클: 생성 미확인 → 메뉴 재시도 후 성공 → exit 0' ('{0}/m{1}/s{2}' -f $sim.Exit, $sim.Menu, $sim.State) '0/m2/s16'
$sim = Invoke-CycleSim 'resume'
Assert-Case '사이클: 기존 퀘스트 이어가기 (메뉴 생략) → exit 0' ('{0}/m{1}/s{2}' -f $sim.Exit, $sim.Menu, $sim.State) '0/m0/s4'
# 형제 대상 퀘스트를 자기 것으로 인수하면 안 됨 (빈 사이클을 완료로 계상 - 2026-08-07 감사)
# 2026-08-08 실사고: 마지막 개를 채우는 순간 트래커가 사라져 폴링이 '10/10' 을 못 봅니다.
# 마지막 판독이 '9/10' 이어도 완료 로그에는 목표 개수 10 이 찍혀야 합니다.
$sim = Invoke-CycleSim 'goal-count'
Assert-Case '사이클: 마지막 판독 9/10 이어도 완료 로그는 목표 10개' `
  ([bool](@($sim.Out | Where-Object { "$_" -match '1사이클 완료 - 일상 채집 / 사과나무 10개' }).Count -ge 1)) 'True'
Assert-Case '사이클: 처음과 끝이 분모 오독(0/1)이어도 가장 많이 본 10 으로 끝을 정함' `
  ('{0} · {1}' -f $sim.Exit, @($sim.Out | Where-Object { "$_" -match '종료 판정: 목표 10개 · 읽은 수 9개 · 못 본 시간 12\.0초 → 다 캠$' }).Count) '0 · 1'
# 분모를 한 번도 못 읽으면 목표를 단정하지 않고 '마지막 판독'임을 밝힙니다
$sim = Invoke-CycleSim 'goal-unknown'
Assert-Case '사이클: 목표를 못 읽으면 마지막 판독으로 표기' `
  ([bool](@($sim.Out | Where-Object { "$_" -match '마지막 판독 2개' }).Count -ge 1)) 'True'
$sim = Invoke-CycleSim 'resume-sibling'
Assert-Case "사이클: '우물' 퀘스트를 목표 '물' 이 인수하지 않음 (대기 후 메뉴 진행)" ('{0}/m{1}' -f $sim.Exit, $sim.Menu) '0/m1'
Assert-Case '사이클: 다른 대상 대기 로그' `
  ([bool](@($sim.Out | Where-Object { "$_" -match '다른 대상의 채집이 진행 중' }).Count -ge 1)) 'True'
# 2026-08-14 실사고 (계약 반전): 이름 미확정 잔존 퀘스트를 '내 것'으로 인수해 그 소멸만으로
# 빈 사이클 3건을 완료로 계상. 이제 끝까지 미확정이면 '다른 대상'과 동일 - 대기 후 메뉴로 새로 시작 (기다리는 동안 이름을 다시 읽는 것은 아래 '이어받기' · '끝만 읽힘')
$sim = Invoke-CycleSim 'resume-unreadable'
Assert-Case '사이클: 이름 미확정 잔존은 인수하지 않음 - 대기 후 메뉴로 새로 시작 → exit 0' ('{0}/m{1}' -f $sim.Exit, $sim.Menu) '0/m1'
Assert-Case '사이클: 미확정 잔존 안내 로그 (다시 읽으면서 기다린다는 것과 그 다음을 알림)' `
  (@($sim.Out | Where-Object { "$_" -match '대상 이름을 확정하지 못했습니다 .* - 다시 읽으면서 기다립니다 \(고른 대상이면 이어서 대기, 아니면 끝난 뒤 새로 시작\)$' }).Count) 1
# 게임플레이 화면을 확정 못 하면 입력하지 않고 정지 (로딩/다른 화면에서 메뉴를 열면 사고)
$sim = Invoke-CycleSim 'start-unknown'
Assert-Case '사이클: 초기 확인이 전부 unknown → exit 4, 메뉴 미진입' ('{0}/m{1}' -f $sim.Exit, $sim.Menu) '4/m0'
$sim = Invoke-CycleSim 'unknown-reset'
Assert-Case '사이클: unknown 이 absent 연속 카운트를 리셋' ('{0}/s{1}' -f $sim.Exit, $sim.State) '0/s7'
$sim = Invoke-CycleSim 'deadline'
Assert-Case '사이클: 한도 초과 → exit 4' $sim.Exit '4'
Assert-Case '사이클: 한도 초과 안내는 진행 없음을 밝힘' `
  ([bool](@($sim.Out | Where-Object { "$_" -match '채집 진행이 .*초 동안 없었습니다' }).Count -ge 1)) 'True'
# 늘리라고 한 칸은 패널에 그 이름으로 있어야 합니다 - 08-08 에 칸 이름이 바뀐 뒤에도 '채집 대기'를 늘리라고 했습니다 (2026-12-25 점검). 기대값은 패널에서 읽습니다
$panelSource = [IO.File]::ReadAllText((Join-Path $projectRoot 'mabinogi_gui.ps1'))
$settingsTabName = [regex]::Match($panelSource, '(?m)^\$chkTabSettings\.Text = ''([^'']+)''').Groups[1].Value
$gatherWaitName = [regex]::Match($panelSource, '(?m)^\$lblGatherWait\.Text = ''([^'']+):''').Groups[1].Value
Assert-Case '사이클: 한도 초과 안내가 가리키는 탭 · 칸 이름 = 패널의 이름' `
  ([regex]::Match(($sim.Out -join "`n"), '이동이 아주 먼 대상이면 (.+?)를 늘려 주세요').Groups[1].Value) "'$settingsTabName' 탭의 '$gatherWaitName'"
# 2026-08-07 실사고: 채집 3/10 진행 중 RDP 창 최소화로 16분간 캡처 실패 → 한도 초과.
# 로그에는 '채집 대기를 늘려 주세요'만 남아 원인을 오인했습니다 (실제로는 화면 미표시)
# 진행이 있으면 총 시간이 한도를 넘어도 자르지 않습니다 (2026-08-08 사용자 지적: "잘 캐고
# 있는데 왜 잘리나"). 진행 인정이 빠지면 아래는 exit 4 로 떨어집니다.
$sim = Invoke-CycleSim 'progress-extends'
Assert-Case '사이클: 수량이 늘면 한도를 다시 재고 완료 → exit 0' $sim.Exit '0'
# 판독 노이즈('6→0→6')는 진행이 아님 - 본 적 있는 최댓값만 기준
$sim = Invoke-CycleSim 'progress-noise-not-extends'
Assert-Case '사이클: 수량 노이즈는 한도를 되살리지 않음 → exit 4' $sim.Exit '4'
Assert-Case '사이클: 정지 안내에 마지막 진행 수량 표기' `
  ([bool](@($sim.Out | Where-Object { "$_" -match '마지막 진행 6개' }).Count -ge 1)) 'True'
# 절대 상한(무인 백스톱) - 수량이 계속 올라도 결국 멈춥니다
$sim = Invoke-CycleSim 'hard-cap'
Assert-Case '사이클: 절대 상한 초과 → exit 4' $sim.Exit '4'
Assert-Case '사이클: 절대 상한 안내는 진행이 있었음을 밝힘' `
  ([bool](@($sim.Out | Where-Object { "$_" -match '절대 상한' }).Count -ge 1)) 'True'
# 2026-12-27 '다른 창' 설계 나6: 기다린 시간(조작 양보 · 가려짐)은 진행 없음 600초와 상한 3,600초에서 뺍니다. 예전에는 다 캔 뒤에도 한 시간 넘게 가려져 있었으면 걷히자마자 멈췄습니다
$sim = Invoke-CycleSim 'wait-in-read'
Assert-Case '사이클: 판독 안에서 3,700초를 기다려도 두 한도에 안 걸리고 끝까지 → exit 0' ('{0}/s{1}' -f $sim.Exit, $sim.State) '0/s7'
$sim = Invoke-CycleSim 'wait-then-no-progress'
Assert-Case '사이클: 기다린 회전에서 수가 늘고 그 뒤 600초 동안 안 늚 → 진행 없음으로 정지 (그 기다림을 또 더해 상한까지 가지 않음)' `
  ('{0}/{1}/{2}' -f $sim.Exit, @($sim.Out | Where-Object { "$_" -match '채집 진행이 600초 동안 없었습니다 \(마지막 진행 2개\)' }).Count, @($sim.Out | Where-Object { "$_" -match '채집이 절대 상한' }).Count) '4/1/0'
$sim = Invoke-CycleSim 'waited-before-no-progress'
Assert-Case '사이클: 채집 앞에서 이미 기다린 시간은 진행 없음 600초에 더하지 않음' ('{0}/s{1}/{2}' -f $sim.Exit, $sim.State, @($sim.Out | Where-Object { "$_" -match '채집 진행이 600초 동안 없었습니다' }).Count) '4/s202/1'
$sim = Invoke-CycleSim 'waited-before-hard-cap'
Assert-Case '사이클: 채집 앞에서 이미 기다린 시간은 절대 상한에 더하지 않음' ('{0}/s{1}/{2}' -f $sim.Exit, $sim.State, @($sim.Out | Where-Object { "$_" -match '절대 상한\(20초\)' }).Count) '4/s8/1'
$sim = Invoke-CycleSim 'deadline-capture-fail'
Assert-Case '사이클: 캡처 실패 중 한도 초과 → exit 4' $sim.Exit '4'
Assert-Case '사이클: 캡처 실패 중 한도 초과는 화면 원인으로 안내' `
  ([bool](@($sim.Out | Where-Object { "$_" -match '화면이 그려지지 않는' }).Count -ge 1)) 'True'
Assert-Case '사이클: 캡처 실패 중 한도 초과에 채집 대기 안내 금지 (원인 오인 방지)' `
  ([bool](@($sim.Out | Where-Object { "$_" -match '채집 진행이 .*초 동안 없었습니다' }).Count -eq 0)) 'True'
# 2026-08-07 실사고: 곤충 채집 '일렁이는 빛 무리'(레벨 27 이상, 캐릭터 25)가 링크를 눌러도
# 퀘스트가 안 생겨 3회 소진 - 원인이 화면에만 남아 로그로는 알 수 없었습니다
$sim = Invoke-CycleSim 'menu-fail-level'
# s26 = 초기 확인 2회 + (생성 확인 8회 x 3회차) - 확인 회수가 줄면 여기서 잡힙니다
Assert-Case '사이클: 링크까지 성공했는데 퀘스트 미생성 3회 → exit 4' ('{0}/m{1}/s{2}' -f $sim.Exit, $sim.Menu, $sim.State) '4/m3/s26'
Assert-Case '사이클: 레벨 미달 추정 시 안내에 요구 레벨 포함' `
  ([bool](@($sim.Out | Where-Object { "$_" -match "곤충 채집 레벨 27 이상" }).Count -ge 1)) 'True'
# 캡처 실패 복구 탐침 (2026-08-07 실사고의 근본 원인 - 리뷰 지적):
# 대기 지점들이 캡처를 아예 시도하지 않아 화면이 돌아와도 플래그가 안 풀렸습니다.
# 탐침이 빠지면 아래는 exit 0 이 아니라 exit 4(한도 초과)가 됩니다.
$sim = Invoke-CycleSim 'capture-recover'
Assert-Case '사이클: 캡처 실패 후 복구되면 이어서 완료 → exit 0' $sim.Exit '0'
Assert-Case '사이클: 복구까지 캡처 탐침 정확히 2회 (일회성 장애)' `
  (@($sim.Out | Where-Object { "$_" -match '^PROBE#' }).Count) '2'
# 시간 지정 '그 사이클까지' (2026-10-02 생활 확장): 워커는 지정 시각을 모릅니다 - env 에 지난 시각을 넣어도 사이클을 끝까지 합니다.
# 시작·다른 대상 대기·메뉴·채집 대기의 네 단계에서 지정 시각이 이미 지났거나 지나는 경우입니다. 종료 코드만 보지 않습니다
# (진행 마감의 exit 4 와 구별) - 완료 줄과 '지정 시간' 줄 수를 함께 봅니다. 목록 스크롤 양보 복귀·'가까운 위치 찾기' 클릭 직전·
# 메뉴 회전의 캡처 실패 대기 세 자리는 시뮬레이터 밖(추출 안 함·스텁·캡처 실패 미주입)이라 위 (b) 의 워커 가드가 지킵니다
foreach ($untilCase in @(
    @{ S = 'until-past-start'; X = '0/m1/s8'; D = '시작 때 이미 지남' },
    @{ S = 'until-past-other'; X = '0/m1/s9'; D = '다른 대상 대기 중 이미 지남' },
    @{ S = 'until-pass-menu'; X = '0/m2/s7'; D = '메뉴 단계에서 지남' },
    @{ S = 'until-pass-wait'; X = '0/m0/s29'; D = '채집 대기 중 지남' })) {
  $sim = Invoke-CycleSim $untilCase.S
  $doneLines = @($sim.Out | Where-Object { "$_" -match '\[완료\] 채집 1사이클 완료' }).Count
  $untilLines = @($sim.Out | Where-Object { "$_" -match '지정 시간' }).Count
  Assert-Case "사이클(시간 지정 - $($untilCase.D)): 사이클을 끝까지 → exit 0 · 완료 줄 1 · 지정 시간 줄 0" `
    ('{0}/m{1}/s{2} · 완료 {3} · 지정 {4}' -f $sim.Exit, $sim.Menu, $sim.State, $doneLines, $untilLines) ('{0} · 완료 1 · 지정 0' -f $untilCase.X)
}

# ── 도중에 끊긴 채집 (2026-12-25) ──
# 하나에 몇 초씩 걸려 차례로 돌리면 이 시험이 1분 넘게 길어지므로 한꺼번에 띄웁니다 (시나리오마다 자기 프로세스 - 서로 상관없음)
function Invoke-CycleSimBatch {
  param([string[]]$Scenarios)
  $running = [ordered]@{}
  foreach ($scenarioName in $Scenarios) {
    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = 'powershell.exe'
    $startInfo.Arguments = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Scenario {1}' -f $simPath, $scenarioName
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $simProcess = [System.Diagnostics.Process]::Start($startInfo)
    # 두 출력을 함께 비동기로 읽습니다 - 하나씩 끝까지 읽으면 다른 쪽이 가득 차 서로 기다릴 수 있습니다
    $running[$scenarioName] = @{ Process = $simProcess; Out = $simProcess.StandardOutput.ReadToEndAsync(); Err = $simProcess.StandardError.ReadToEndAsync() }
  }
  $results = @{}
  foreach ($scenarioName in $Scenarios) {
    $entry = $running[$scenarioName]
    $entry.Process.WaitForExit()
    $lines = @(($entry.Out.Result + $entry.Err.Result) -split "\r?\n" | Where-Object { $_ })
    $results[$scenarioName] = @{
      Exit = $entry.Process.ExitCode
      Menu = @($lines | Where-Object { $_ -match '^MENU#' }).Count
      State = @($lines | Where-Object { $_ -match '^STATE#' }).Count
      Out = $lines
    }
    $entry.Process.Dispose()
  }
  return $results
}
function Get-SimLineCount { param($Sim, [string]$Pattern) return @($Sim.Out | Where-Object { "$_" -match $Pattern }).Count }
function Get-SimStatesBefore {
  # 그 글이 처음 나오기 전까지 퀘스트를 몇 번 읽었는지 (안 나왔으면 -1)
  param($Sim, [string]$Pattern)
  $stateCount = 0
  foreach ($line in $Sim.Out) {
    if ("$line" -match $Pattern) { return $stateCount }
    if ("$line" -match '^STATE#') { $stateCount++ }
  }
  return -1
}
function Get-SimLastLog {
  # 멈추거나 끝난 까닭 = 마지막 '[완료]' 줄 (GUI 상태 줄에 그대로 보이는 글). '[완료]' 뒤만 돌려줍니다
  param($Sim)
  $doneLines = @($Sim.Out | Where-Object { "$_" -match '^LOG \[완료\] ' })
  if ($doneLines.Count -eq 0) { return '' }
  return ([string]$doneLines[$doneLines.Count - 1]).Substring('LOG [완료] '.Length)
}
$cutSims = Invoke-CycleSimBatch -Scenarios @('cut-then-done', 'cut-four-times', 'cut-safe-stop', 'done-safe-stop', 'cut-then-material',
  'material-before-menu', 'material-while-waiting', 'material-left-at-start', 'cut-still-there', 'cut-still-there-unread', 'cut-then-other', 'cut-fresh-limits', 'unseen-allowed', 'unseen-over',
  'unseen-same-count', 'unseen-low-misread', 'unseen-wait-after-read', 'unseen-wait-after-gone',
  'gone-typing-cut', 'gone-typing-done', 'gone-misread-100', 'gone-misread-10', 'gone-side-done', 'gone-side-slip', 'gone-slip-retry', 'gone-slip-stuck', 'gone-covered',
  'gone-snow', 'gone-snow-start', 'light-start', 'light-other', 'light-gather', 'light-gather-gone', 'light-recount', 'light-name', 'light-wait', 'light-wait-gone', 'light-lost', 'mid-unknown', 'mid-capture-fail', 'mid-popup', 'resume-reread-mine', 'resume-reread-other', 'resume-reread-never',
  'resume-cut-mine', 'resume-cut-first', 'resume-cut-other', 'resume-cut-reverse', 'resume-other-stuck', 'resume-unreadable-stuck', 'cut-still-there-cut', 'leftover-other',
  'daily-pass', 'daily-stella', 'daily-stella-stuck', 'daily-pick-unread', 'daily-done-first', 'daily-touch', 'daily-big', 'daily-other-skip', 'daily-window', 'daily-popup-between', 'daily-other-reward', 'daily-cutoff', 'daily-cut-raise', 'daily-cut-again', 'daily-raise-again', 'daily-long-loading', 'daily-hud', 'daily-lost', 'daily-idle', 'daily-foreign', 'daily-gone-unread', 'daily-gone-nogoal', 'daily-gone-coins', 'daily-gone-same', 'daily-gone-zero', 'daily-gone-low', 'daily-gone-wide', 'daily-gone-reread', 'daily-stuck', 'daily-dark', 'daily-no-count')

$sim = $cutSims['cut-then-done']
Assert-Case '끊김: 3/100 에서 끊기면 다시 캐서 다 캔 뒤 한 번으로 셈 → exit 0 · 메뉴 2 · 완료 줄 1' `
  ('{0}/m{1}/s{2} · 완료 {3}' -f $sim.Exit, $sim.Menu, $sim.State, (Get-SimLineCount $sim '\[완료\] 채집 1사이클 완료')) '0/m2/s20 · 완료 1'
Assert-Case '끊김: 다시 캐러 갈 때의 글 - 무엇을 몇 개까지 캤는지 · 세지 않음 · 몇 번째인지' `
  (Get-SimLineCount $sim "^LOG \[생활\] 채집이 도중에 끊겼습니다 - '사과나무' 100개 중 3개 \(완료로 세지 않음\)\. 같은 것을 다시 캐러 갑니다 \(다시 하기 1/3\)$") 1
Assert-Case '끊김: 판정 근거를 파일 로그에 남김 (끊긴 판 1줄 · 다 캔 판 1줄)' `
  ('{0}/{1}' -f (Get-SimLineCount $sim '^LOG \[진단\] 종료 판정: 목표 100개 · 읽은 수 3개 · 못 본 시간 9\.0초 → 도중에 끊김$'),
    (Get-SimLineCount $sim '^LOG \[진단\] 종료 판정: 목표 100개 · 읽은 수 99개 · 못 본 시간 9\.0초 → 다 캠$')) '1/1'

# 한 번도 못 읽은 값은 '-1개' · '0개' 가 아니라 '못 읽음' 으로 적습니다 (위 'goal-unknown' 은 목표만, 'happy' 는 둘 다 못 읽은 판). 못 본 시간은 수를 읽은 적이 있어야 잴 수 있습니다
Assert-Case '끝 판정 줄: 못 읽은 목표와 수는 글로 적음' `
  ('{0}/{1}' -f (Get-SimLineCount (Invoke-CycleSim 'goal-unknown') '종료 판정: 목표 못 읽음 · 읽은 수 2개 · 못 본 시간 \d+\.\d초 → 다 캠$'),
    (Get-SimLineCount (Invoke-CycleSim 'happy') '종료 판정: 목표 못 읽음 · 읽은 수 못 읽음 · 못 본 시간 못 잼 → 다 캠$')) '1/1'

$sim = $cutSims['cut-four-times']
Assert-Case '끊김: 네 번 모두 끊기면 멈춤 → exit 4 · 메뉴 4 · 완료 줄 0 · 다시 하기 1/3 · 2/3 · 3/3 한 줄씩' `
  ('{0}/m{1}/s{2} · 완료 {3} · {4}{5}{6}' -f $sim.Exit, $sim.Menu, $sim.State, (Get-SimLineCount $sim '1사이클 완료'),
    (Get-SimLineCount $sim '다시 하기 1/3'), (Get-SimLineCount $sim '다시 하기 2/3'), (Get-SimLineCount $sim '다시 하기 3/3')) '4/m4/s32 · 완료 0 · 111'
Assert-Case '끊김: 네 번 모두 끊겨 멈출 때의 글' (Get-SimLastLog $sim) `
  "채집이 4번 모두 끊겼습니다. 길과 가방을 확인해 주세요 - '사과나무' 마지막 100개 중 3개. 길이 막혔으면 캐릭터를 옮기고, 가방이 찼으면 비운 뒤 다시 시작해 주세요 (조건부 정지)"

# 안전 중지를 걸어 둔 채 끊기면 다시 캐러 가지 않습니다. 다 캤으면 예전처럼 한 번으로 세고 끝내며, 그때 신호 파일은 GUI 몫입니다
foreach ($stopCase in @(
    @{ S = 'cut-safe-stop'; X = '4/m1 · 완료 0 · 신호 남음 False'; D = '끊긴 판 - 다시 캐지 않고 멈춤, 신호 파일은 워커가 지움' },
    @{ S = 'done-safe-stop'; X = '0/m1 · 완료 1 · 신호 남음 True'; D = '다 캔 판 - 한 번으로 세고 신호 파일은 그대로' })) {
  $sim = $cutSims[$stopCase.S]
  $flagLine = [string]($sim.Out | Where-Object { "$_" -match '^FLAGPATH ' } | Select-Object -First 1)
  $flagPath = $(if ($flagLine) { $flagLine.Substring('FLAGPATH '.Length).Trim() } else { '' })
  $flagLeft = [bool]($flagPath -and (Test-Path -LiteralPath $flagPath))
  if ($flagLeft) { [System.IO.File]::Delete($flagPath) }
  Assert-Case "안전 중지: $($stopCase.D)" `
    ('{0}/m{1} · 완료 {2} · 신호 남음 {3}' -f $sim.Exit, $sim.Menu, (Get-SimLineCount $sim '1사이클 완료'), $flagLeft) $stopCase.X
}
Assert-Case '안전 중지: 끊긴 판에서 멈출 때의 글' (Get-SimLastLog $cutSims['cut-safe-stop']) `
  "안전 중지 - 채집이 도중에 끊겨 다시 캐지 않고 멈춥니다 ('사과나무' 100개 중 3개, 회차로 세지 않음)"

# 준비물 부족 창 - 세 자리 모두 무엇을 사야 하는지가 맨 앞에 와야 합니다 (GUI 상태 줄은 앞부분만 보임)
foreach ($materialCase in @(
    @{ S = 'cut-then-material'; X = '4/m2 · 완료 0'; L = "빈 병이 부족합니다. 빈 병을 구매해 주세요 - '물' 채집을 멈춥니다 (조건부 정지)"; D = '끊긴 뒤 다시 하다 빈 병 창 (10-07 물)' },
    @{ S = 'material-before-menu'; X = '4/m0 · 완료 0'; L = "입문용 곤충 채집망이 부족합니다. 입문용 곤충 채집망을 구매해 주세요 - '사과나무' 채집을 멈춥니다 (조건부 정지)"; D = '메뉴를 열기 전' },
    @{ S = 'material-while-waiting'; X = '4/m1 · 완료 0'; L = "채집에 필요한 준비물이 부족합니다. 준비물을 구매해 주세요 - '사과나무' 채집을 멈춥니다 (조건부 정지)"; D = '캐는 도중 · 이름을 못 읽음' })) {
  $sim = $cutSims[$materialCase.S]
  Assert-Case "준비물 부족: $($materialCase.D) → 멈춤" ('{0}/m{1} · 완료 {2}' -f $sim.Exit, $sim.Menu, (Get-SimLineCount $sim '1사이클 완료')) $materialCase.X
  Assert-Case "준비물 부족: $($materialCase.D) - 멈출 때의 글" (Get-SimLastLog $sim) $materialCase.L
}
# 시작할 때의 첫 확인이 준비물 부족이라고 답한 것으로는 멈추지 않습니다 - 다른 대상 때 뜬 창일 수 있고, 지금 것도 모자라면 메뉴 뒤에 다시 떠서 위 자리들이 멈춥니다
$sim = $cutSims['material-left-at-start']
Assert-Case '준비물 부족: 시작할 때의 첫 확인이 준비물 부족이어도 멈추지 않고 캠' ('{0}/m{1} · 완료 {2}' -f $sim.Exit, $sim.Menu, (Get-SimLineCount $sim '1사이클 완료')) '0/m1 · 완료 1'

# 퀘스트가 사실은 남아 있었으면 다시 시작할 때 이어서 기다립니다. 이름을 못 읽어도 같습니다 - 방금까지 이 워커가 지켜보던 퀘스트입니다.
# (처음 시작할 때 이름을 못 읽은 것은 예전대로 내 것으로 보지 않음 - 위 'resume-unreadable')
foreach ($stillCase in @(
    @{ S = 'cut-still-there'; D = '이름을 읽음'; U = 0 },
    @{ S = 'cut-still-there-unread'; D = '이름을 못 읽음 (12-25 순무)'; U = 1 },
    @{ S = 'cut-still-there-cut'; D = "이름의 끝만 읽음 (12-29 '노을 양' 의 '양')"; U = 1 })) {
  $sim = $cutSims[$stillCase.S]
  Assert-Case "끊김: 퀘스트가 사실은 남아 있었으면 메뉴를 다시 열지 않고 이어서 기다림 - $($stillCase.D) → exit 0 · 메뉴 1 · 완료 줄 1" `
    ('{0}/m{1}/s{2} · 완료 {3} · 이름 못 정함 {4}' -f $sim.Exit, $sim.Menu, $sim.State, (Get-SimLineCount $sim '1사이클 완료'),
      (Get-SimLineCount $sim '대상 이름을 확정하지 못했습니다')) "0/m1/s14 · 완료 1 · 이름 못 정함 $($stillCase.U)"
}
foreach ($stillText in @(@('cut-still-there-unread', '수채집장소탐색무채집0/100'), @('cut-still-there-cut', '수채집장소탐색양채집33/100'))) {
  Assert-Case "끊김: 이름을 못 정한 채 이어서 기다릴 때의 글 - 읽힌 글자와 까닭 ($($stillText[0]))" `
    (Get-SimLineCount $cutSims[$stillText[0]] "^LOG \[생활\] 진행 중인 퀘스트의 대상 이름을 확정하지 못했습니다 \(판독 '$($stillText[1])'\) - 방금까지 캐던 것이라 이어서 기다립니다$") 1
}
Assert-Case "끊김: 위에서 쓴 글자(12-25 순무 그림)는 진짜 이름표로도 대상을 못 정함" `
  ('{0}/{1}' -f (Test-LifeQuestFragments -QuestText '수채집장소탐색무채집0/100'),
    (Get-LifeQuestOwner -QuestText (Get-LifeQuestOwnerText -QuestText '수채집장소탐색무채집0/100') -Order (Get-LifeAllTargetNames))) 'True/'

$sim = $cutSims['cut-then-other']
Assert-Case "끊김: 다시 시작할 때 다른 대상의 이름이 읽히면 예전처럼 끝나기를 기다린 뒤 새로 캠 → exit 0 · 메뉴 2 · 완료 줄 1" `
  ('{0}/m{1} · 다른 대상 {2} · 완료 {3}' -f $sim.Exit, $sim.Menu, (Get-SimLineCount $sim '다른 대상의 채집이 진행 중입니다'), (Get-SimLineCount $sim '1사이클 완료')) '0/m2 · 다른 대상 1 · 완료 1'
# 첫 시도의 판독 8번 + 다시 시작할 때의 확인 1번 + 다른 대상이 사라진 것 3번 = 12번을 읽은 뒤에만 메뉴를 다시 열어야 합니다
Assert-Case '끊김: 다른 대상이 사라진 것을 세 번 확인하기 전에는 메뉴를 열지 않음' (Get-SimStatesBefore $sim '^MENU#2$') 12

$sim = $cutSims['cut-fresh-limits']
Assert-Case '끊김: 다시 할 때마다 수와 한도 셋을 새로 잼 → exit 0 · 메뉴 3 · 끊긴 수 60개 다음 3개' `
  ('{0}/m{1} · {2}{3} · 완료 {4}' -f $sim.Exit, $sim.Menu, (Get-SimLineCount $sim '100개 중 60개 .*다시 하기 1/3'), (Get-SimLineCount $sim '100개 중 3개 .*다시 하기 2/3'),
    (Get-SimLineCount $sim '1사이클 완료')) '0/m3 · 11 · 완료 1'

# 못 본 시간 = 가장 큰 수를 마지막으로 본 때부터 세 번째 '없음'을 읽은 때까지. 모자란 수 x 3초가 이보다 길면 끊긴 것입니다 (가상 시계 - 초까지 같아야 함).
# 끊긴 것으로 본 판은 다시 하기의 메뉴가 세 번 모두 실패하게 해 두어 exit 4 · 메뉴 4 로 끝납니다 - 완료 줄은 0 이어야 합니다
foreach ($unseenCase in @(
    @{ S = 'unseen-allowed'; X = '0/m1 · 1 · 완료 1'; L = '읽은 수 86개 · 못 본 시간 42.0초 → 다 캠'; D = '화면이 30초 안 그려짐 · 14개 모자람 → 그사이 다 캤을 수 있음' },
    @{ S = 'unseen-over'; X = '4/m4 · 1 · 완료 0'; L = '읽은 수 85개 · 못 본 시간 42.0초 → 도중에 끊김'; D = '화면이 30초 안 그려짐 · 15개 모자람 → 끊긴 것' },
    @{ S = 'unseen-same-count'; X = '4/m4 · 1 · 완료 0'; L = '읽은 수 90개 · 못 본 시간 9.0초 → 도중에 끊김'; D = '같은 수만 1분 보이다 사라짐 → 수가 늘어난 때가 아니라 마지막으로 본 때부터' },
    @{ S = 'unseen-low-misread'; X = '0/m1 · 1 · 완료 1'; L = '읽은 수 90개 · 못 본 시간 39.0초 → 다 캠'; D = '가장 큰 수보다 작게 읽힌 것은 본 것으로 치지 않음' },
    @{ S = 'unseen-wait-after-read'; X = '0/m1 · 1 · 완료 1'; L = '읽은 수 79개 · 못 본 시간 63.0초 → 다 캠'; D = '수를 읽은 뒤 사용자 조작을 기다린 54초도 못 본 시간' },
    @{ S = 'unseen-wait-after-gone'; X = '4/m4 · 1 · 완료 0'; L = '읽은 수 90개 · 못 본 시간 9.0초 → 도중에 끊김'; D = '세 번째 없음을 읽은 뒤에 기다린 54초는 못 본 시간이 아님' })) {
  $sim = $cutSims[$unseenCase.S]
  Assert-Case "못 본 시간: $($unseenCase.D)" `
    ('{0}/m{1} · {2} · 완료 {3}' -f $sim.Exit, $sim.Menu, (Get-SimLineCount $sim ([regex]::Escape($unseenCase.L))), (Get-SimLineCount $sim '1사이클 완료')) $unseenCase.X
}
# 옆에 둔 창에서 60초까지 글을 쓰는 동안 (2026-12-27 '다른 창' 점검 - 상태 판독과 앞 창 확인은 본체 그대로, 화면은 시간이 흐르면 바뀜). 퀘스트 칸이 보이면 앞 창일 때처럼 3초마다 읽어 정하고,
# 게임은 다 정해진 뒤에 한 번만 올립니다. '없음' 마다 손을 뗄 때까지 기다리면 잘못 읽은 '없음' 하나에도 그사이 캔 수를 못 봐서, 그 시간을 세면 끊긴 판이 '다 캠' 이 되고 빼면 다 캔 판이 '끊김' 이 됩니다
foreach ($goneCase in @(
    @{ S = 'gone-typing-cut'; X = '4/m4 · 목표 10개 · 읽은 수 3개 · 못 본 시간 9.0초 → 도중에 끊김 · 완료 0 · 올린 때 60.0'; D = '3개에서 끊김 → 끊긴 것 (그 뒤 손을 뗄 때까지 기다린 48초는 못 본 시간이 아님)' },
    @{ S = 'gone-typing-done'; X = '0/m1 · 목표 10개 · 읽은 수 9개 · 못 본 시간 9.0초 → 다 캠 · 완료 1 · 올린 때 60.0'; D = '9개까지 보고 사라짐 → 다 캠' },
    @{ S = 'gone-misread-100'; X = '0/m1 · 목표 100개 · 읽은 수 99개 · 못 본 시간 9.0초 → 다 캠 · 완료 1 · 올린 때 60.0'; D = '100개짜리 93개에서 한 번 없다고 잘못 읽힘 → 이어서 읽어 99개까지 봄' },
    @{ S = 'gone-misread-10'; X = '0/m1 · 목표 10개 · 읽은 수 9개 · 못 본 시간 9.0초 → 다 캠 · 완료 1 · 올린 때 60.0'; D = '10개짜리 3개에서 한 번 없다고 잘못 읽힘 → 이어서 읽어 9개까지 봄' },
    @{ S = 'gone-side-done'; X = '0/m1 · 목표 10개 · 읽은 수 3개 · 못 본 시간 63.7초 → 다 캠 · 완료 1 · 올린 때 60.0'; D = '옆 창이 퀘스트 칸을 덮은 동안 다 캠 → 손을 뗀 뒤 올려 읽고, 그동안은 정말 못 본 시간' },
    @{ S = 'gone-side-slip'; X = '0/m1 · 목표 10개 · 읽은 수 9개 · 못 본 시간 9.0초 → 다 캠 · 완료 1 · 올린 때 30.0'; D = '옆 창이 보는 점을 모두 비껴 글만 가림 → 세 번 없음 뒤에 올려 보고 이어서 기다림' },
    @{ S = 'gone-slip-retry'; X = '0/m1 · 목표 10개 · 읽은 수 9개 · 못 본 시간 9.0초 → 다 캠 · 완료 1 · 올린 때 30.0, 30.7, 31.4, 41.1'; D = '〃 8개까지 캤는데 게임이 앞으로 안 나옴 → 정하지 않고 다시 세 번 봄 · 올라온 뒤 9개까지 봄' },
    @{ S = 'gone-covered'; X = '0/m1 · 목표 10개 · 읽은 수 3개 · 못 본 시간 63.0초 → 다 캠 · 완료 1 · 올린 때 66.0'; D = '게임이 통째로 가려진 동안은 못 본 시간 (오래 가려 두면 끊긴 판도 다 캔 것으로 셀 수 있음 - 정한 것)' })) {
  $sim = $cutSims[$goneCase.S]
  $verdicts = @($sim.Out | Where-Object { "$_" -match '종료 판정: ' } | ForEach-Object { ("$_" -split '종료 판정: ')[1] })
  $raisedAt = @($sim.Out | Where-Object { "$_" -like 'RAISE@*' } | ForEach-Object { "$_".Substring(6) })
  Assert-Case "옆 창에 글을 쓰는 동안: $($goneCase.D)" `
    ('{0}/m{1} · {2} · 완료 {3} · 올린 때 {4}' -f $sim.Exit, $sim.Menu, ($verdicts -join ' / '), (Get-SimLineCount $sim '1사이클 완료'), ($raisedAt -join ', ')) $goneCase.X
}
Assert-Case '옆 창에 글을 쓰는 동안: 올려 보고 남아 있으면 완료를 취소했다고 적음' (Get-SimLineCount $cutSims['gone-side-slip'] '완료 판정 취소') 1
# 끝내 못 올리면 그 칸의 글을 믿을 수 없습니다 - 다 캔 것으로 세지 않고, 수가 안 늘어난 지 600초가 되면 멈춥니다 (2026-12-27 구현 리뷰)
$sim = $cutSims['gone-slip-stuck']
Assert-Case '옆 창에 글을 쓰는 동안: 〃 끝내 앞으로 안 나옴 → 다 캔 것으로 세지 않고 한도에서 멈춤 (끝 판정 줄 0)' `
  ('{0}/m{1} · 끝 판정 {2} · 완료 {3}' -f $sim.Exit, $sim.Menu, (Get-SimLineCount $sim '종료 판정: '), (Get-SimLineCount $sim '1사이클 완료')) '4/m1 · 끝 판정 0 · 완료 0'
Assert-Case '옆 창에 글을 쓰는 동안: 다시 보지 못한 때의 글 (정하지 않은 만큼)' (Get-SimLineCount $cutSims['gone-slip-retry'] '다시 확인하지 못했습니다 - 완료 판정을 미룹니다$') 1

# 눈밭 (2026-12-29): 퀘스트가 그대로 있는데 세 번 이어 못 읽어 73개에서 끊긴 것으로 정했던 판을, 그때 읽힌 글로 다시 돌립니다 (상태 · 수 판독은 본체 그대로)
$sim = $cutSims['gone-snow']
Assert-Case '눈밭: 글이 깨진 세 판독을 지나도 끊긴 것으로 보지 않고 끝까지 캠 → 끝 판정은 다 캔 뒤 한 번' `
  ('{0}/m{1} · 깨진 세 판독 {2} · {3} · 완료 {4}' -f $sim.Exit, $sim.Menu, (@($sim.Out | Where-Object { "$_" -match '^STATE#[678]=' } | ForEach-Object { ("$_" -split '=')[1] }) -join ','),
    (@($sim.Out | Where-Object { "$_" -match '종료 판정: ' } | ForEach-Object { ("$_" -split '종료 판정: ')[1] }) -join ' / '), (Get-SimLineCount $sim '1사이클 완료')) `
  '0/m1 · 깨진 세 판독 absent,present,present · 목표 100개 · 읽은 수 99개 · 못 본 시간 9.0초 → 다 캠 · 완료 1'
# 수도 그 글에서 읽습니다: 둘째 글의 73 은 읽고, 셋째 글('제집7100…')에서는 수를 뽑지 않아 다음에 읽힌 76 이 셋째 줄이 됩니다
Assert-Case '눈밭: 〃 처음 세 진행 줄' (@($sim.Out | Where-Object { "$_" -match '채집 진행: ' } | Select-Object -First 3 | ForEach-Object { ("$_" -split '채집 진행: ')[1] }) -join ',') '72/100,73/100,76/100'
# 캐던 중에 시작한 때: 첫 판독에 목표 수만 읽히면 '있음' 이지만 이름을 모릅니다. 이름을 다시 읽지 않으면 270초를 캐는 동안 3분을 기다리다 멈춥니다 (수를 못 알아보던 때는
# '없음' 으로 읽고 3초 뒤에 다시 봐서 이어졌음)
$sim = $cutSims['gone-snow-start']
Assert-Case '눈밭: 캐던 중에 시작 - 첫 판독에 수만 읽혀도 다음 판독의 이름으로 이어서 캠 → exit 0 · 메뉴 0' `
  ('{0}/m{1} · 완료 {2}' -f $sim.Exit, $sim.Menu, (Get-SimLineCount $sim '1사이클 완료')) '0/m0 · 완료 1'
Assert-Case "눈밭: 〃 첫 판독은 '있음'(이름 모름) · 이름은 두 번 읽은 뒤에 정함" `
  ('{0} · {1}' -f (@($sim.Out | Where-Object { "$_" -match '^STATE#1=' }) -join ','), (Get-SimStatesBefore $sim '이름을 다시 읽었습니다')) 'STATE#1=present · 2'
# 〃 처음 읽힌 이름으로 정합니다. '정할 때까지' = 이름으로 정한 로그가 나오기 전까지 읽은 횟수, '메뉴까지' = 메뉴를 열기 전까지 읽은 횟수 (-1 = 그런 일 없음).
# '끊긴 화면' = 화면이 끊긴 동안 돌아왔는지 본 횟수 / 그 첫 번과 마지막 번까지 읽은 횟수
foreach ($rereadCase in @(
    @{ S = 'resume-reread-mine'; X = '0/m0 · 고른 대상 1 · 다른 대상 0 · 이전 채집 끝 0 · 정할 때까지 6 · 메뉴까지 -1 · 끊긴 화면 70/2~2'; D = "고른 대상이면 곧바로 이어서 대기 - '모름' 의 글로는 정하지 않음 · 화면이 끊긴 210초는 기다리는 한도(60번)에 안 셈 · 앞으로 올려 다시 읽은 글도 봄" },
    @{ S = 'resume-reread-other'; X = '0/m1 · 고른 대상 0 · 다른 대상 1 · 이전 채집 끝 1 · 정할 때까지 3 · 메뉴까지 7 · 끊긴 화면 0/-1~-1'; D = "다른 대상이면 끝나기를 기다림 - 이름 앞이 빠져 고른 대상('나무')처럼 읽히는 글이 앞뒤에 있어도" },
    @{ S = 'resume-reread-never'; X = '0/m1 · 고른 대상 0 · 다른 대상 0 · 이전 채집 끝 1 · 정할 때까지 -1 · 메뉴까지 6 · 끊긴 화면 0/-1~-1'; D = '끝까지 수만 읽히다 사라지면 내 것으로 세지 않고 새로 캠' })) {
  $sim = $cutSims[$rereadCase.S]
  Assert-Case "눈밭: 캐던 중에 시작 - $($rereadCase.D) → 완료 한 번" `
    ('{0}/m{1} · 고른 대상 {2} · 다른 대상 {3} · 이전 채집 끝 {4} · 정할 때까지 {5} · 메뉴까지 {6} · 끊긴 화면 {7}/{8}~{9} · 완료 {10} · {11}' -f $sim.Exit, $sim.Menu, (Get-SimLineCount $sim '이름을 다시 읽었습니다 .*고른 대상이라'),
      (Get-SimLineCount $sim '이름을 다시 읽었습니다 .*다른 대상이라'), (Get-SimLineCount $sim '이전 채집이 끝났습니다'), (Get-SimStatesBefore $sim '이름을 다시 읽었습니다'), (Get-SimStatesBefore $sim '^MENU#1$'),
      (Get-SimLineCount $sim '^PROBE#'), (Get-SimStatesBefore $sim '^PROBE#1$'), (Get-SimStatesBefore $sim '^PROBE#70$'),
      (Get-SimLineCount $sim '1사이클 완료'), (@($sim.Out | Where-Object { "$_" -match '종료 판정: ' } | ForEach-Object { ("$_" -split '종료 판정: ')[1] }) -join ' / ')) `
    "$($rereadCase.X) · 완료 1 · 목표 100개 · 읽은 수 99개 · 못 본 시간 9.0초 → 다 캠"
}

# 3초마다 지나가는 빛 (2026-12-29 '노을 양' 실기 그림 - 장면은 흉내의 'light-*'). 한 번 걸리면 여덟 번까지 이어서 걸리던 것을, '없음' 뒤에 가운데서 한 번 더 읽어 비껴갑니다.
# 값 = 끝 코드/메뉴 · '없음' 을 읽은 때 · 가운데서 본 때 · 가운데서도 못 본 때 (초 - 판독 0.06초 + 3초로 손으로 센 것). 끝 판정(또는 메뉴) 앞까지만 봅니다
function Get-SimUntil { param($Sim, [string]$Pattern) $upTo = @(); foreach ($line in $Sim.Out) { $upTo += "$line"; if ("$line" -match $Pattern) { break } }; return @{ Out = $upTo } }
function Get-SimReads { param($Sim, [string]$Kind) return (@($Sim.Out | Where-Object { "$_" -match "^$Kind@" } | ForEach-Object { ("$_" -split '@')[1] }) -join ',') }
foreach ($lightCase in @(
    @{ S = 'light-start'; X = '0/m0 · 없음 0.0,32.2,35.2,38.3 · 가운데 있음 1.6 · 가운데 없음 33.7,36.8 · 읽은 수 9개 · 못 본 시간 9.2초 → 다 캠'; D = '시작 확인의 첫 판독부터 걸려도 메뉴를 열지 않고 이어서 캠' },
    @{ S = 'light-gather'; X = '0/m0 · 없음 6.1,32.2,35.2,38.3 · 가운데 있음 7.7 · 가운데 없음 33.7,36.8 · 읽은 수 9개 · 못 본 시간 9.2초 → 다 캠'; D = "캐는 중에 걸려도 끊긴 것으로 보지 않음 · 정말 사라진 것은 '없음' 셋(9.2초)으로 앎" },
    @{ S = 'light-gather-gone'; X = '4/m3 · 없음 7.1,12.7,16.3,19.9 · 가운데 있음 8.7 · 가운데 없음 14.3,17.9 · 읽은 수 2개 · 못 본 시간 11.2초 → 도중에 끊김'; D = '가운데서 본 바로 뒤에 사라짐 - 수도 못 본 시간도 그 판독부터 셈 (바로 뒤의 팝업 확인 0.5초도 못 본 시간)' },
    @{ S = 'light-recount'; X = '4/m3 · 없음 7.1,12.7,16.3,19.9 · 가운데 있음 8.7 · 가운데 없음 14.3,17.9 · 읽은 수 3개 · 못 본 시간 11.2초 → 도중에 끊김'; D = '가운데서 본 글에 수가 없으면 바로 다시 읽은 수를 씀 (본 때는 상태를 읽은 때)' },
    @{ S = 'light-name'; X = '0/m0 · 없음 6.1,32.2,35.2,38.3 · 가운데 있음 7.7 · 가운데 없음 33.7,36.8 · 이어서 대기 1 · 읽은 수 9개 · 못 본 시간 9.2초 → 다 캠'; D = '이미 캐던 중에 시작 - 가운데서 읽은 글로도 이름을 정함 (정기 판독에서는 늘 깨짐)' },
    @{ S = 'light-wait'; X = '4/m3 · 없음 6.1,30.8,33.9,36.9 · 가운데 있음 7.7 · 가운데 없음 32.4,35.4 · 읽은 수 5개 · 못 본 시간 9.2초 → 도중에 끊김'; D = '가운데서 본 바로 뒤의 팝업 확인이 조작을 20초 기다렸으면 다시 읽고 그때부터 셈 - 곧이어 끊긴 판을 다 캔 것으로 세지 않음' },
    @{ S = 'light-wait-gone'; X = '0/m0 · 없음 6.1,27.7,30.8,33.9 · 가운데 있음 7.7 · 가운데 없음 29.3,32.4 · 읽은 수 3개 · 못 본 시간 30.8초 → 다 캠'; D = "〃 다른 창에 가려져 기다리는 사이에 사라졌으면 다시 읽은 '없음' 부터 셈 (그동안은 정말 못 본 시간)" },
    @{ S = 'light-lost'; X = '4/m3 · 없음 6.1,13.7,16.8,19.9 · 가운데 있음 7.7 · 가운데 없음 15.3,18.4 · 안 찍힘 1 · 읽은 수 5개 · 못 본 시간 12.2초 → 도중에 끊김'; D = "〃 화면이 잠깐 안 찍히기만 했으면(번호만 오르고 장부는 그대로) 다시 읽지 않고 가운데서 본 때를 지킴 - 다시 읽으면 '모름' 이라 16.8초 '다 캠' 이 됨" },
    @{ S = 'light-other'; X = '0/m1 · 없음 6.1,41.3,44.4,47.5 · 가운데 있음 7.7 · 가운데 없음 42.9,46.0 · 완료 1'; D = '다른 대상이 끝나기를 기다리다 걸려도, 메뉴는 그 채집이 정말 끝난 뒤에 엶' })) {
  $sim = $cutSims[$lightCase.S]
  $seen = Get-SimUntil $sim $(if ($lightCase.S -eq 'light-other') { '^MENU#1$' } else { '종료 판정: ' })
  Assert-Case "빛: $($lightCase.D)" ('{0}/m{1} · 없음 {2} · 가운데 있음 {3} · 가운데 없음 {4} · {5}' -f $sim.Exit, $sim.Menu, (Get-SimReads $seen 'STATE#\d+=absent'), (Get-SimReads $seen 'MID#\d+=present'),
    (Get-SimReads $seen 'MID#\d+=absent'), $(if ($lightCase.S -eq 'light-other') { "완료 $(Get-SimLineCount $sim '1사이클 완료')" } else {
        $(if ($lightCase.S -eq 'light-name') { "이어서 대기 $(Get-SimLineCount $seen '고른 대상이라 이어서 대기합니다') · " }) + $(if ($lightCase.S -eq 'light-lost') { "안 찍힘 $(Get-SimLineCount $seen '^LOST 번호 1 · 끊김 1 · 장부 0$') · " }) + ($seen.Out[-1] -split '목표 10개 · ')[1] })) $lightCase.X
}
# 가운데 판독이 '있음' 이 아닌 때와, 본 바로 뒤에 회전을 되돌리는 때. s = 정기 판독 수 (시작 확인 2 · 생성 확인 2 · 캐는 중 1 · 없음 3 = 8. 'mid-unknown' 은 맨 앞에 로딩 화면 하나 더)
foreach ($midCase in @(
    @{ S = 'mid-unknown'; X = '0/m1/s9 · 가운데 unknown,unknown,unknown · 돌아왔는지 봄 0 · 누름 0 · 9.0초'; D = "'모름' 은 버림 - 정기 판독의 '없음' 셋(9.0초)으로 정함 · '없음' 이 아니라 로딩 화면 뒤면 가운데서 안 읽음" },
    @{ S = 'mid-capture-fail'; X = '0/m1/s9 · 가운데 absent,capture-fail,absent,absent · 돌아왔는지 봄 1 · 누름 0 · 15.0초'; D = "화면이 안 그려졌으면 돌아온 뒤 '없음' 셋을 처음부터" },
    @{ S = 'mid-popup'; X = '0/m1/s9 · 가운데 absent,present+popup,absent,absent · 돌아왔는지 봄 0 · 누름 1 · 13.5초'; D = "본 바로 뒤에 뜬 팝업을 닫느라 회전을 되돌려도 '없음' 셋을 처음부터" })) {
  $sim = $cutSims[$midCase.S]
  Assert-Case "쉬는 가운데의 판독: $($midCase.D)" ('{0}/m{1}/s{2} · 가운데 {3} · 돌아왔는지 봄 {4} · 누름 {5} · {6}' -f $sim.Exit, $sim.Menu, $sim.State, (@($sim.Out | Where-Object { "$_" -match '^MID#' } | ForEach-Object { ("$_" -split '=')[1] }) -join ','),
    (Get-SimLineCount $sim '^PROBE#'), (Get-SimLineCount $sim '^CLICK#'), ([regex]::Match(($sim.Out -join "`n"), '못 본 시간 ([\d.]+초)').Groups[1].Value)) $midCase.X
}

# 이름의 끝만 읽히거나 나무의 이름표가 이름으로 읽힘 (2026-12-29 '노을 양' 을 캐던 중에 시작). '정할 때까지' · '메뉴까지' 는 위와 같습니다.
# R = 차례로 들어간 글 (글머리 점 '•' 은 흉내 프로세스의 출력 부호에 없어 뺌)
foreach ($cutNameSim in @(
    @{ S = 'resume-cut-mine'; X = '0/m0 · 고른 대상 1 · 다른 대상 0 · 이전 채집 끝 0 · 정할 때까지 4 · 메뉴까지 -1'; D = "'양' 만 읽힌 글과 이름표만 읽힌 글로는 정하지 않고, 이름이 온전히 읽힌 넷째 판독에서 이어서 대기";
       R = '수재수장소탐색노그채집31서00 | 수채집장소탐색양채집33/100 | 재집장쇠탐색뾰족.나무2色집53/100 | 수채집장소탐색뾰족나무노을양채집41/100' },
    @{ S = 'resume-cut-first'; X = '0/m0 · 고른 대상 1 · 다른 대상 0 · 이전 채집 끝 0 · 정할 때까지 2 · 메뉴까지 -1'; D = "첫 판독부터 '양' 이어도 다시 읽어 이어서 대기";
       R = '수채집장소탐색양채집33/100 | 수채집장소탐색노을양채집62/100' },
    @{ S = 'resume-cut-other'; X = '0/m1 · 고른 대상 0 · 다른 대상 0 · 이전 채집 끝 1 · 정할 때까지 -1 · 메뉴까지 6'; D = "정말 '양' 을 캐는 중이면 이어받지 않음 - 끝난 뒤 새로 캠";
       R = '수채집장소탐색양채집33/100 | 수채집장소탐색양채집33/100 | 수채집장소탐색양채집33/100' },
    @{ S = 'resume-cut-reverse'; X = '0/m1 · 고른 대상 0 · 다른 대상 1 · 이전 채집 끝 1 · 정할 때까지 -1 · 메뉴까지 6'; D = "거꾸로 '양' 을 골랐는데 '노을 양' 을 캐는 중이면 이어받지 않음 - 첫 판독의 '노을양재십' 에서 다른 대상으로 정함";
       R = '수채집장소탐택/노을양재십14/130 | 수채집장소탐색노을는들쬐집15/100 | +째집장소탐색양期집15/100' })) {
  $sim = $cutSims[$cutNameSim.S]
  Assert-Case "끝만 읽힘: $($cutNameSim.D) → 완료 한 번" `
    ('{0}/m{1} · 고른 대상 {2} · 다른 대상 {3} · 이전 채집 끝 {4} · 정할 때까지 {5} · 메뉴까지 {6} · 완료 {7}' -f $sim.Exit, $sim.Menu, (Get-SimLineCount $sim '이름을 다시 읽었습니다 .*고른 대상이라'),
      (Get-SimLineCount $sim '다른 대상이라 끝나기를|다른 대상의 채집이 진행 중입니다'), (Get-SimLineCount $sim '이전 채집이 끝났습니다'), (Get-SimStatesBefore $sim '이름을 다시 읽었습니다'),
      (Get-SimStatesBefore $sim '^MENU#1$'), (Get-SimLineCount $sim '1사이클 완료')) "$($cutNameSim.X) · 완료 1"
  Assert-Case "끝만 읽힘: 〃 들어간 글 ($($cutNameSim.S))" (@($sim.Out | Where-Object { "$_" -match '^NARROW#' } | ForEach-Object { ("$_" -split '=', 2)[1] -replace '[•?]', '' }) -join ' | ') $cutNameSim.R
}
# 3분이 지나도 안 끝나 멈출 때의 글은 둘입니다: 다른 대상의 이름이 읽혔는가, 끝내 이름을 못 정했는가 (고른 대상이었을 수도 있어 '다른 채집' 이라고 하지 않음)
foreach ($stuckCase in @(
    @{ S = 'resume-other-stuck'; X = "진행 중이던 다른 채집이 끝나지 않아 '노을 양' 을 시작할 수 없습니다 - 조건부 정지"; D = "'갑옷 나무' 를 캐는 중" },
    @{ S = 'resume-unreadable-stuck'; X = "진행 중인 채집이 '사과나무' 인지 끝내 읽지 못했습니다. 그 채집이 끝난 뒤 다시 시작해 주세요 (마지막 판독 '채집장소탐색ㅇX2채집9/10') - 조건부 정지"; D = '이름이 끝까지 깨짐' })) {
  $sim = $cutSims[$stuckCase.S]
  Assert-Case "이어받기: $($stuckCase.D) - 안 끝나면 메뉴를 열지 않고 멈춤 → exit 4 · 메뉴 0 · 멈출 때의 글" ('{0}/m{1} · {2}' -f $sim.Exit, $sim.Menu, (Get-SimLastLog $sim)) "4/m0 · $($stuckCase.X)"
}
# 메뉴를 열었는데 퀘스트가 안 생긴 뒤의 '남은 퀘스트' 확인에는 고른 대상을 알려 주지 않습니다 (여기서 끝만 읽힌 이름 때문에 잘못 멈춘 적은 없음)
$sim = $cutSims['leftover-other']
Assert-Case "남은 퀘스트: 글이 '양' 이면 예전처럼 다른 대상으로 보고 멈춤 → exit 4 · 메뉴 1" ('{0}/m{1} · {2}' -f $sim.Exit, $sim.Menu, (Get-SimLastLog $sim)) `
  "4/m1 · 다른 채집 퀘스트가 진행 중이라 '노을 양' 을 시작할 수 없습니다 (판독 '수채집장소탐색양채집33/100') - 조건부 정지"

# ── 캐러 간 곳의 출석체크 화면 (2026-12-30) ──
# 아침 6시가 지나 마을에 처음 들어서면 인사 → 출석부 → 출석 완료가 뜨고, 스텔라 픽이 따라 뜨거나 혼자 뜹니다. 넘기지 못해 10분 뒤 멈출 판이었던 것(2026-12-29 글란)을 한 화면씩 알아보고 넘깁니다.
# 화면은 그 화면을 정말 넘기는 누르기나 키에만 넘어갑니다. 넘긴 차례(이어서 누른 수) · 헛누름(화면에 맞지 않는 누르기나 키) · 그림은 '화면이 뜸' + '이어서 안 보임' + '멈춤' · 끊김 줄 · 완료 줄을 셉니다
function Get-DailySummary {
  param($Sim)
  $presses = @()
  foreach ($line in @($Sim.Out | Where-Object { "$_" -match '^PRESS ' })) {
    $name = "$line".Substring(6)
    if ($presses.Count -gt 0 -and $presses[-1].Name -ceq $name) { $presses[-1].Count++ } else { $presses += @{ Name = $name; Count = 1 } }
  }
  return ('{0}/m{1} · 누름 {2} · 헛누름 {3} · 넘긴 줄 {4} · 그림 {5}+{6}+{7} · 끊김 {8} · 완료 {9}' -f $Sim.Exit, $Sim.Menu, ((@($presses | ForEach-Object { "$($_.Name)$($_.Count)" })) -join '>'),
    (Get-SimLineCount $Sim '^WRONG '), (Get-SimLineCount $Sim '^LOG \[생활\] 캐러 간 곳에 뜬 화면을 넘깁니다: '),
    (Get-SimLineCount $Sim '^DIAG lifewait 캐러 간 곳에 뜬 화면\('), (Get-SimLineCount $Sim '^DIAG lifewait 캐는 화면이 이어서 안 보임$'), (Get-SimLineCount $Sim '^DIAG lifewait 채집 진행 없음$'),
    (Get-SimLineCount $Sim '^LOG \[생활\] 채집이 도중에 끊겼습니다 '), (Get-SimLineCount $Sim '\[완료\] 채집 1사이클 완료'))
}
foreach ($dailyCase in @(
    @{ S = 'daily-pass'; X = '0/m1 · 누름 greeting1>book1>reward1 · 헛누름 0 · 넘긴 줄 3 · 그림 3+0+0 · 끊김 0 · 완료 1'; D = '인사 · 출석부 · 출석 완료를 차례로 넘기고 끝까지 캠' },
    @{ S = 'daily-stella'; X = '0/m1 · 누름 greeting1>book1>reward1>card2>pick1 · 헛누름 0 · 넘긴 줄 6 · 그림 5+0+0 · 끊김 0 · 완료 1'; D = '따라 뜬 스텔라 픽도 넘김 (카드가 두 번째에 먹혀도 확정까지 누름)' },
    @{ S = 'daily-stella-stuck'; X = '0/m1 · 누름 card1>pick2>close2 · 헛누름 0 · 넘긴 줄 5 · 그림 3+0+0 · 끊김 0 · 완료 1'; D = '확정이 두 번 안 먹히면 X 로 닫고, 카드로 돌아가도 다시 고르지 않음' },
    @{ S = 'daily-pick-unread'; X = '0/m1 · 누름 greeting1>book1>reward1>card1>close2>event1 · 헛누름 0 · 넘긴 줄 7 · 그림 6+0+0 · 끊김 0 · 완료 1'; D = '고른 카드의 글이 하나도 안 읽히면 보이는 X 로 빠져나오고, 이어서 뜬 이벤트 안내도 닫음' },
    @{ S = 'daily-done-first'; X = '0/m1 · 누름 reward1 · 헛누름 0 · 넘긴 줄 1 · 그림 1+0+0 · 끊김 0 · 완료 1'; D = '처음부터 출석 완료여도 마우스로 누르지 않고 Space 로 넘김' },
    @{ S = 'daily-touch'; X = '0/m1 · 누름 greeting1>book1>reward1 · 헛누름 0 · 넘긴 줄 3 · 그림 3+0+0 · 끊김 0 · 완료 1'; D = '앞으로 가져오는 사이 손을 대고 있으면 기다렸다가 넘김' },
    @{ S = 'daily-big'; X = '0/m1 · 누름 greeting1>book2>reward1>card1>pick1 · 헛누름 0 · 넘긴 줄 6 · 그림 5+0+0 · 끊김 0 · 완료 1'; D = "큰 창처럼 '건너뛰기' 만 읽히고 스텔라 픽의 제목은 넓은 칸에서만, 단추의 글자는 안 읽혀도 끝까지 넘김" },
    @{ S = 'daily-other-skip'; X = '0/m1 · 누름 greeting1 · 헛누름 0 · 넘긴 줄 1 · 그림 1+0+0 · 끊김 0 · 완료 1'; D = "인사를 넘기고 캐는 화면이 돌아온 뒤에 뜬 다른 '건너뛰기' 는 누르지 않음" },
    @{ S = 'daily-window'; X = '0/m1 · 누름 greeting1 · 헛누름 0 · 넘긴 줄 1 · 그림 1+0+0 · 끊김 0 · 완료 1'; D = "인사를 넘기고 캔 수를 다시 본 뒤에 사용자가 연 창은 '닫기' 와 X 가 보여도 누르지 않음" },
    @{ S = 'daily-popup-between'; X = '0/m1 · 누름 greeting1>quest1 · 헛누름 0 · 넘긴 줄 1 · 그림 1+0+0 · 끊김 0 · 완료 1'; D = "인사를 넘긴 뒤 정리가 다른 창을 닫았으면, 그 뒤의 '건너뛰기' 는 누르지 않음" },
    @{ S = 'daily-other-reward'; X = '0/m1 · 누름 greeting12>quest1 · 헛누름 0 · 넘긴 줄 12 · 그림 1+0+0 · 끊김 0 · 완료 1'; D = '열두 번을 다 쓴 뒤에도 다른 보상 화면은 정리가 닫음' },
    @{ S = 'daily-cutoff'; X = '4/m1 · 누름 greeting1>book1 · 헛누름 0 · 넘긴 줄 2 · 그림 2+0+0 · 끊김 0 · 완료 0'; D = '출석 완료 위에 연결 끊김 창이 떴으면 Space 를 보내지 않고 멈춤' },
    @{ S = 'daily-cut-raise'; X = '4/m1 · 누름  · 헛누름 0 · 넘긴 줄 0 · 그림 1+0+0 · 끊김 0 · 완료 0'; D = '게임을 앞으로 가져오는 사이 연결 끊김 창이 떴으면 Space 를 보내지 않고 멈춤' },
    @{ S = 'daily-cut-again'; X = '4/m1 · 누름  · 헛누름 0 · 넘긴 줄 0 · 그림 1+0+0 · 끊김 0 · 완료 0'; D = '누르는 회전에 게임이 또 뒤에 있어 다시 가져오는 사이 연결 끊김 창이 떴어도 Space 를 보내지 않고 멈춤' },
    @{ S = 'daily-raise-again'; X = '0/m1 · 누름 reward1 · 헛누름 0 · 넘긴 줄 1 · 그림 1+0+0 · 끊김 0 · 완료 1'; D = '〃 그런 창이 없었으면 다음 회전에 Space 로 넘김' },
    @{ S = 'daily-long-loading'; X = '0/m1 · 누름  · 헛누름 0 · 넘긴 줄 0 · 그림 0+1+0 · 끊김 0 · 완료 1'; D = '로딩이 45초여도 누르지 않고 그림만 한 장' },
    @{ S = 'daily-hud'; X = '0/m1 · 누름  · 헛누름 0 · 넘긴 줄 0 · 그림 0+0+0 · 끊김 0 · 완료 1'; D = '캐는 화면이 보이면 색이 인사와 맞아도 누르지 않음' },
    @{ S = 'daily-lost'; X = '0/m1 · 누름 greeting1>book1>reward1 · 헛누름 0 · 넘긴 줄 3 · 그림 3+0+0 · 끊김 0 · 완료 1'; D = '인사를 읽는 순간 화면이 끊겼다 돌아와도 넘김' },
    @{ S = 'daily-idle'; X = '4/m1 · 누름  · 헛누름 0 · 넘긴 줄 0 · 그림 0+1+1 · 끊김 0 · 완료 0'; D = '긴 로딩 뒤 캐는 화면은 보이는데 수가 멈추면 예전처럼 진행 없음 한도에서 멈춤' },
    @{ S = 'daily-foreign'; X = '0/m1 · 누름 greeting1>book1>reward1 · 헛누름 0 · 넘긴 줄 3 · 그림 3+0+0 · 끊김 0 · 완료 1'; D = '넘긴 뒤 다른 퀘스트의 더 큰 수(12/20)를 읽었어도, 채집 수를 다시 봤으면 다 캔 판을 다시 캐지 않음' },
    @{ S = 'daily-gone-unread'; X = '0/m2 · 누름 greeting1>book1>reward1 · 헛누름 0 · 넘긴 줄 3 · 그림 3+0+0 · 끊김 1 · 완료 1'; D = '넘긴 뒤 퀘스트는 봤어도 수를 못 읽고 사라지면 세지 않고 다시 캠' },
    @{ S = 'daily-gone-nogoal'; X = '0/m2 · 누름 greeting1>book1>reward1 · 헛누름 0 · 넘긴 줄 3 · 그림 3+0+0 · 끊김 1 · 완료 1'; D = "넘긴 뒤 '0/0' 만 읽히고 사라져도 세지 않고 다시 캠" },
    @{ S = 'daily-gone-coins'; X = '0/m2 · 누름 greeting1>book1>reward1 · 헛누름 0 · 넘긴 줄 3 · 그림 3+0+0 · 끊김 1 · 완료 1'; D = "넘긴 뒤 채집 줄이 아닌 '100/100'('보유한 재화' 화면)만 읽히고 사라지면 세지 않고 다시 캠" },
    @{ S = 'daily-gone-same'; X = '0/m2 · 누름 greeting1>book1>reward1 · 헛누름 0 · 넘긴 줄 3 · 그림 3+0+0 · 끊김 1 · 완료 1'; D = '넘긴 뒤 앞과 같은 수를 다시 봤으면 예전 셈으로 가름' },
    @{ S = 'daily-gone-zero'; X = '0/m2 · 누름 greeting1>book1>reward1 · 헛누름 0 · 넘긴 줄 3 · 그림 3+1+0 · 끊김 1 · 완료 1'; D = '0개를 본 뒤 넘겼고 30초 넘게 못 본 채 사라져도 다시 캠' },
    @{ S = 'daily-gone-low'; X = '0/m2 · 누름 greeting1>book1>reward1 · 헛누름 0 · 넘긴 줄 3 · 그림 3+1+0 · 끊김 1 · 완료 1'; D = '6개를 본 뒤 넘겼고 0개로 잘못 읽힌 채 사라져도 다시 캠' },
    @{ S = 'daily-gone-wide'; X = '0/m2 · 누름 greeting1>book1>reward1 · 헛누름 0 · 넘긴 줄 3 · 그림 3+0+0 · 끊김 1 · 완료 1'; D = '9개를 본 뒤 넘겼고 첫 줄에 다른 퀘스트의 12/20 만 보인 채 사라져도 다시 캠' },
    @{ S = 'daily-gone-reread'; X = '0/m2 · 누름 greeting1>book1>reward1 · 헛누름 0 · 넘긴 줄 3 · 그림 3+0+0 · 끊김 1 · 완료 1'; D = '9개를 본 뒤 넘겼고, 수만 따로 다시 떴더니 다른 퀘스트의 12/20 이었던 채 사라져도 다시 캠' },
    @{ S = 'daily-stuck'; X = '4/m1 · 누름 greeting12 · 헛누름 0 · 넘긴 줄 12 · 그림 1+1+1 · 끊김 0 · 완료 0'; D = '눌러도 안 넘어가면 열두 번까지만 누르고 진행 없음 한도에서 멈춤' },
    @{ S = 'daily-dark'; X = '4/m1 · 누름  · 헛누름 0 · 넘긴 줄 0 · 그림 0+1+1 · 끊김 0 · 완료 0'; D = '모르는 화면이 끝내 안 걷히면 누르지 않고 진행 없음 한도에서 멈춤' },
    @{ S = 'daily-no-count'; X = '4/m1 · 누름 greeting1 · 헛누름 0 · 넘긴 줄 1 · 그림 1+0+1 · 끊김 0 · 완료 0'; D = '넘긴 뒤 캐는 화면은 보이는데 수를 끝내 못 읽으면 진행 없음 한도에서 멈춤' })) {
  Assert-Case "출석체크: $($dailyCase.D) ($($dailyCase.S))" (Get-DailySummary $cutSims[$dailyCase.S]) $dailyCase.X
}
# 그 판이 정말 밟은 차례 (마지막으로 넘길 때까지. 멈춘 판은 끝까지, $Until 을 주면 그 줄이 처음 나올 때까지): 상태를 읽을 때 떠 있던 화면 · 넘김 · 그림 · 게임을 앞으로 가져옴 · 손댐 · 끊김과 탐침 · 진행 줄. 이어서 같은 것은 하나로 적습니다.
# 찍은 회전에는 누르지 않고 다음 회전이 다시 읽어 누르는 것, 끊겼으면 탐침이 먼저인 것이 여기서 보입니다
function Get-DailyTrace {
  param($Sim, [string]$Until = '')
  $lines = @($Sim.Out | ForEach-Object { "$_" }); $marks = @(); $last = $lines.Count - 1
  if ($Until) { for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match $Until) { $last = $i - 1; break } } }
  elseif ($Sim.Exit -eq 0) { for ($i = $lines.Count - 1; $i -ge 0; $i--) { if ($lines[$i] -match '^PRESS ') { $last = $i; break } } }
  for ($i = 0; $i -le $last; $i++) {
    $mark = $(switch -Regex ($lines[$i]) {
        '^SEES (\w+)$' { $Matches[1] } '^PRESS (\w+)$' { "넘김 $($Matches[1])" } '^DIAG lifewait 캐러 간 곳에 뜬 화면\((.+)\)$' { "찍음($($Matches[1]))" } '^DIAG lifewait 캐는 화면이 이어서 안 보임$' { '오래 안 보여 찍음' }
        '^FOCUS$' { '앞으로' } '^TOUCH$' { '손댐' } '^LOG \[완료\] 게임 서버 연결이 끊어졌습니다 ' { '연결 끊김으로 멈춤' } '^LOST$' { '끊김' } '^PROBE#' { '탐침' } '^LOG \[생활\] 채집 진행: (.+)$' { "진행 $($Matches[1])" }
      })
    if ($mark -and ($marks.Count -eq 0 -or $marks[-1] -cne $mark)) { $marks += $mark }
  }
  return ($marks -join ' > ')
}
$traceBook = 'book > 찍음(출석부) > book > 넘김 book > black > reward > 찍음(출석 완료) > reward > 넘김 reward'
$traceAll = "greeting > 찍음(마을 사람 대화) > greeting > 넘김 greeting > $traceBook"
foreach ($traceCase in @(
    @('daily-pass', "field > loading > $traceAll"), @('daily-lost', "field > loading > greeting > 끊김 > 탐침 > $traceAll"), @('daily-done-first', 'field > loading > reward > 찍음(출석 완료) > reward > 넘김 reward'),
    @('daily-touch', "field > loading > greeting > 찍음(마을 사람 대화) > 앞으로 > greeting > 손댐 > greeting > 앞으로 > 손댐 > greeting > 앞으로 > 넘김 greeting > $traceBook"),
    @('daily-big', (("field > loading > $traceAll" -replace '넘김 book', '넘김 book > book > 넘김 book') + ' > card > 찍음(스텔라 픽 카드) > card > 넘김 card > pick > 찍음(스텔라 픽 확정) > pick > 넘김 pick')), @('daily-foreign', "field > loading > $traceAll"),
    @('daily-cutoff', 'field > loading > greeting > 찍음(마을 사람 대화) > greeting > 넘김 greeting > book > 찍음(출석부) > book > 넘김 book > 연결 끊김으로 멈춤'),
    @('daily-cut-raise', 'field > loading > reward > 찍음(출석 완료) > 앞으로 > 연결 끊김으로 멈춤'),
    @('daily-cut-again', 'field > loading > reward > 찍음(출석 완료) > 앞으로 > reward > 앞으로 > 연결 끊김으로 멈춤'), @('daily-raise-again', 'field > loading > reward > 찍음(출석 완료) > 앞으로 > reward > 앞으로 > reward > 넘김 reward'),
    @('daily-stella', "field > loading > $traceAll > card > 찍음(스텔라 픽 카드) > card > 넘김 card > card > 넘김 card > pick > 찍음(스텔라 픽 확정) > pick > 넘김 pick"),
    @('daily-stella-stuck', ('field > loading > card > 찍음(스텔라 픽 카드) > card > 넘김 card > pick > 찍음(스텔라 픽 확정) > pick > 넘김 pick > pick > 넘김 pick > pick > 찍음(스텔라 픽 닫기) > pick > 넘김 close > card > 넘김 close')),
    @('daily-pick-unread', "field > loading > $traceAll > card > 찍음(스텔라 픽 카드) > card > 넘김 card > pick > 찍음(스텔라 픽 닫기) > pick > 넘김 close > card > 넘김 close > event > 찍음(이벤트 안내) > event > 넘김 event"),
    @('daily-gone-unread', "field > loading > $traceAll"), @('daily-gone-nogoal', "field > loading > $traceAll"), @('daily-gone-coins', "field > loading > $traceAll"), @('daily-gone-same', "field > 진행 0/10 > loading > $traceAll"), @('daily-gone-wide', "field > 진행 9/10 > field > loading > $traceAll"), @('daily-gone-reread', "field > 진행 9/10 > field > loading > $traceAll"),
    @('daily-gone-zero', "field > 진행 0/10 > loading > 오래 안 보여 찍음 > loading > $traceAll"), @('daily-gone-low', "field > 진행 6/10 > loading > 오래 안 보여 찍음 > loading > $traceAll"))) {
  Assert-Case "출석체크: 밟은 차례 ($($traceCase[0]))" (Get-DailyTrace $cutSims[$traceCase[0]]) $traceCase[1]
}
Assert-Case '출석체크: 손을 대고 있으면 손을 뗄 때까지 기다림' (Get-SimLineCount $cutSims['daily-touch'] '^YIELDWAIT 캐러 간 곳에 뜬 화면 넘기기$') 2
# 다른 장면의 '건너뛰기' 를 안 누르는 두 판: 인사를 넘긴 뒤 무엇이 끼었는지와, 그 장면에서 '건너뛰기' 가 정말 읽혔는지 (출석부가 없는 판이라 CORNER 줄은 그 장면에서만 나옴)
foreach ($sceneCase in @(@('daily-other-skip', '넘김 greeting > field > 진행 0/10 > scene', '캐는 화면이 돌아온 뒤'), @('daily-popup-between', '넘김 greeting > 앞으로 > 넘김 quest > scene', '정리가 다른 창을 닫은 뒤'))) {
  Assert-Case "출석체크: 다른 '건너뛰기' 가 뜬 때 - $($sceneCase[2]) ($($sceneCase[0]))" ("{0} · 읽힘 {1}" -f (Get-DailyTrace $cutSims[$sceneCase[0]] -Until '^SEES gather$'), ((Get-SimLineCount $cutSims[$sceneCase[0]] '^CORNER 건너뛰기$') -ge 1)) `
    "field > loading > greeting > 찍음(마을 사람 대화) > greeting > $($sceneCase[1]) · 읽힘 True"
}
Assert-Case "출석체크: 오른쪽 위에서 읽힌 낱말 - '건너뛰기' 만 읽힌 두 판과 '출석부' 까지 읽힌 판" ((@('daily-other-skip', 'daily-big', 'daily-pass') | ForEach-Object { @($cutSims[$_].Out | Where-Object { "$_" -match '^CORNER ' } | ForEach-Object { "$_".Substring(7) } | Select-Object -Unique) -join '|' }) -join ' / ') '건너뛰기 / 건너뛰기 / 출석부 건너뛰기'
Assert-Case '출석체크: 스텔라 픽 단추는 글자를 못 읽은 두 판에서만 색을 보고, 보는 칸은 한 곳' ((@('daily-stella-stuck', 'daily-big', 'daily-stella') | ForEach-Object { @($cutSims[$_].Out | Where-Object { "$_" -match '^COLOR ' } | Select-Object -Unique) -join ' ' }) -join ' / ') 'COLOR 878,655 / COLOR 878,655 / '
Assert-Case '출석체크: 스텔라 픽의 제목을 읽은 칸 - 첫 칸에서 읽힌 판과 넓은 칸에서만 읽힌 판' ((@('daily-stella', 'daily-big') | ForEach-Object { @($cutSims[$_].Out | Where-Object { "$_" -match '^TITLE ' } | ForEach-Object { "$_".Substring(6) } | Select-Object -Unique) -join '|' }) -join ' / ') '첫 칸 읽힘 / 첫 칸 안 읽힘|넓은 칸 읽힘'
# 고른 카드를 못 알아본 판: 모르는 화면으로 두 번 읽고, 셋째에 X 를 처음 보고 찍고, 넷째에 누름
Assert-Case '출석체크: 고른 카드를 못 알아보면 넷째 판독에 X 를 누름' (Get-SimLineCount $cutSims['daily-pick-unread'] '^SEES pick$') 4
Assert-Case '출석체크: 스텔라 픽을 닫을 때 오른쪽 위의 X 를 찾은 판과 못 찾은 판 (못 찾으면 정해 둔 자리)' ((@('daily-pick-unread', 'daily-stella-stuck') | ForEach-Object { @($cutSims[$_].Out | Where-Object { "$_" -match '^XMARK ' } | ForEach-Object { "$_".Substring(6) } | Select-Object -Unique) -join '|' }) -join ' / ') 'pick 보임|card 보임 / pick 안 보임|card 안 보임'
# 넘긴 뒤 퀘스트가 사라지기까지 읽힌 수 (둘째 시도의 앞까지. - 는 퀘스트만 보이고 수를 못 읽음, 빈 것은 퀘스트를 못 봄)
foreach ($shownCase in @(@('daily-gone-unread', '-'), @('daily-gone-nogoal', '0/0'), @('daily-gone-coins', '100/100'), @('daily-gone-same', '0/10'), @('daily-gone-zero', ''), @('daily-gone-low', '0/10'), @('daily-gone-wide', '12/20 (넓은 칸)'), @('daily-gone-reread', '-'))) {
  $dailyOut = @($cutSims[$shownCase[0]].Out | ForEach-Object { "$_" }); $from = [array]::IndexOf($dailyOut, 'PRESS reward'); $to = [array]::IndexOf($dailyOut, 'MENU#2')
  Assert-Case "출석체크: 넘긴 뒤 읽힌 수 ($($shownCase[0]))" $(if ($from -lt 0 -or $to -lt $from) { '넘기지 못했거나 다시 캐지 않음' } else { @($dailyOut[$from..$to] | Where-Object { $_ -match '^SHOWN ' } | ForEach-Object { $_.Substring(6) } | Select-Object -Unique) -join ' ' }) $shownCase[1]
}
Assert-Case "출석체크: 'daily-hud' 는 캐는 화면에서 퀘스트를 '모름' 으로 읽은 판" ((Get-SimLineCount $cutSims['daily-hud'] '^STATE#\d+=unknown$') -ge 1) 'True'
foreach ($dailyLine in @(
    @('daily-gone-unread', '^LOG \[진단\] 종료 판정: 목표 못 읽음 · 읽은 수 못 읽음 · 못 본 시간 못 잼 · 뜬 화면을 넘긴 뒤 수를 못 봄 → 도중에 끊김$', '판정 근거 - 수를 못 읽음'),
    @('daily-gone-unread', "^LOG \[생활\] 채집이 도중에 끊겼습니다 - '사과나무' 캔 수를 못 읽음 \(완료로 세지 않음\)\. 같은 것을 다시 캐러 갑니다 \(다시 하기 1/3\)$", '다시 캐러 갈 때의 글 - 수를 못 읽음'),
    @('daily-gone-nogoal', '^LOG \[진단\] 종료 판정: 목표 못 읽음 · 읽은 수 0개 · 못 본 시간 \d+\.\d초 · 뜬 화면을 넘긴 뒤 수를 못 봄 → 도중에 끊김$', "판정 근거 - '0/0' 만 읽힘"),
    @('daily-gone-coins', '^LOG \[진단\] 종료 판정: 목표 100개 · 읽은 수 100개 · 못 본 시간 \d+\.\d초 · 뜬 화면을 넘긴 뒤 수를 못 봄 → 도중에 끊김$', '판정 근거 - 채집 줄이 아닌 수만 읽힘'),
    @('daily-gone-same', '^LOG \[진단\] 종료 판정: 목표 10개 · 읽은 수 0개 · 못 본 시간 \d+\.\d초 → 도중에 끊김$', '판정 근거 - 같은 수를 다시 봤으면 예전 셈'),
    @('daily-gone-zero', '^LOG \[진단\] 종료 판정: 목표 10개 · 읽은 수 0개 · 못 본 시간 \d+\.\d초 · 뜬 화면을 넘긴 뒤 수를 못 봄 → 도중에 끊김$', '판정 근거 - 0개를 본 뒤'),
    @('daily-gone-low', '^LOG \[진단\] 종료 판정: 목표 10개 · 읽은 수 6개 · 못 본 시간 \d+\.\d초 · 뜬 화면을 넘긴 뒤 수를 못 봄 → 도중에 끊김$', '판정 근거 - 6개를 본 뒤'),
    @('daily-gone-wide', '^LOG \[진단\] 종료 판정: 목표 10개 · 읽은 수 12개 · 못 본 시간 \d+\.\d초 · 뜬 화면을 넘긴 뒤 수를 못 봄 → 도중에 끊김$', '판정 근거 - 채집 줄이 넓은 칸에서만 보임'),
    @('daily-gone-reread', '^LOG \[진단\] 종료 판정: 목표 10개 · 읽은 수 12개 · 못 본 시간 \d+\.\d초 · 뜬 화면을 넘긴 뒤 수를 못 봄 → 도중에 끊김$', '판정 근거 - 수만 따로 다시 뜬 것이 다른 퀘스트의 수'),
    @('daily-foreign', '^LOG \[진단\] 종료 판정: 목표 10개 · 읽은 수 12개 · 못 본 시간 \d+\.\d초 → 다 캠$', '판정 근거 - 다른 퀘스트의 수보다 작아도 채집 수를 다시 봤으면 예전 셈'),
    @('daily-pass', '^LOG \[진단\] 종료 판정: 목표 10개 · 읽은 수 9개 · 못 본 시간 \d+\.\d초 → 다 캠$', '판정 근거 - 넘긴 뒤 수를 다시 봤으면 예전 그대로'))) {
  Assert-Case "출석체크: $($dailyLine[2]) ($($dailyLine[0]))" (Get-SimLineCount $cutSims[$dailyLine[0]] $dailyLine[1]) 1
}
# 예전 셈((목표 - 읽은 수) x 3초보다 오래 못 봤으면 다 캠)으로는 다 캔 것이 되는 판이어야 위의 다섯 행이 새 규칙을 봅니다
foreach ($dailyName in @('daily-gone-coins', 'daily-gone-zero', 'daily-gone-low', 'daily-gone-wide', 'daily-gone-reread')) {
  $judgeLine = [string]($cutSims[$dailyName].Out | Where-Object { "$_" -match '뜬 화면을 넘긴 뒤 수를 못 봄 → 도중에 끊김$' } | Select-Object -First 1)
  Assert-Case "출석체크: 예전 셈이면 다 캔 것으로 세는 판 ($dailyName)" $(if ($judgeLine -match '목표 (\d+)개 · 읽은 수 (\d+)개 · 못 본 시간 ([\d.]+)초') { Test-LifeGatherCutShort -MaxCount $Matches[2] -GoalCount $Matches[1] -UnseenSeconds $Matches[3] } else { '판정 줄 없음' }) 'False'
}
foreach ($passCase in @(
    @('daily-stella', "스텔라 픽 카드 - 가운데 카드를 누름 / 스텔라 픽 카드 - 가운데 카드를 누름 / 스텔라 픽 확정 - '스텔라 픽' 단추를 누름"),
    @('daily-pick-unread', "스텔라 픽 카드 - 가운데 카드를 누름 / 스텔라 픽 닫기 - 닫기(X)를 누름 / 스텔라 픽 닫기 - 닫기(X)를 누름 / 이벤트 안내 - '닫기' 를 누름"))) {
  Assert-Case "출석체크: 넘긴 줄은 무슨 화면을 어떻게 넘겼는지 적음 - 차례대로 ($($passCase[0]))" ((@($cutSims[$passCase[0]].Out | Where-Object { $_ -match '^LOG \[생활\] 캐러 간 곳에 뜬 화면을 넘깁니다: ' } | ForEach-Object { $_ -replace '^.*넘깁니다: ', '' })) -join ' / ') `
    "마을 사람 대화 - 가운데를 누름 / 출석부 - '건너뛰기' 를 누름 / 출석 완료 - Space 를 누름 / $($passCase[1])"
}
foreach ($stopCase in @(@('daily-stuck', '눌러도 안 넘어감'), @('daily-dark', '모르는 화면이 안 걷힘 - 이어서 안 보인 것만 참'), @('daily-no-count', '캐는 화면은 보임 - 넘긴 뒤 수를 못 본 것만 참'))) {
  Assert-Case "출석체크: 다른 화면에 막힌 채 멈출 때의 글 - 진행 없음 한도를 늘리라고 하지 않음 ($($stopCase[1]))" (Get-SimLastLog $cutSims[$stopCase[0]]) `
    '채집 진행이 600초 동안 없었습니다 (수량 판독 없음) - 조건부 정지 (게임에 대화나 다른 창이 떠 있으면 넘긴 뒤 다시 시작해 주세요)'
}
Assert-Case '출석체크: 〃 그 뒤 캐는 화면이 다시 보였으면 예전 글' (Get-SimLastLog $cutSims['daily-idle']) `
  "채집 진행이 600초 동안 없었습니다 (마지막 진행 2개) - 조건부 정지 (이동이 아주 먼 대상이면 '설정' 탭의 '진행 없음(초)'를 늘려 주세요)"
$deadlineSim = Invoke-CycleSim 'deadline'
Assert-Case '출석체크: 캐는 화면이 보이는 채 멈출 때의 글은 예전 그대로이고, 그때도 그림을 남김' ('{0} · 그림 {1}' -f (Get-SimLastLog $deadlineSim), (Get-SimLineCount $deadlineSim '^DIAG lifewait 채집 진행 없음$')) `
  "채집 진행이 1초 동안 없었습니다 (수량 판독 없음(이동 중 추정)) - 조건부 정지 (이동이 아주 먼 대상이면 '설정' 탭의 '진행 없음(초)'를 늘려 주세요) · 그림 1"
Assert-Case '채집 진단 그림: 소멸 판정 근거는 오류 그림과 다른 이름 (판마다 한 장)' ('{0}/{1}' -f (Get-SimLineCount $cutSims['daily-pass'] '^DIAG questgone 소멸 판정 근거$'), (Get-SimLineCount $cutSims['daily-pass'] '^DIAG error ')) '1/0'
# 채집 줄로 확인된 수 (Get-LifeLineProgressValue) - 저장해 둔 판독문 그대로. 숫자만 맞은 글과 다른 퀘스트의 수는 -1
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-LifeLineProgressValue')) { Invoke-Expression $definition }
foreach ($lineCase in @(
    @{ N = "'집' 바로 뒤의 수"; T = '수채집장소탐색•方이줄채집36/100'; X = 36 }, @{ N = '〃 옆 글이 붙어도'; T = '.백금광맥채집7/100검은구명출현'; X = 7 }, @{ N = '〃 띄어 읽혀도'; T = '사과나무 채집 0 / 10'; X = 0 },
    @{ N = "'집' 뒤의 수가 있으면 그 뒤에 붙은 다른 퀘스트의 수는 안 봄"; T = '사과나무채집7/10•던전클리어12/20'; X = 7 }, @{ N = "'집' 뒤에 캔 수가 비었으면 앞의 조각도 안 씀"; T = '채집장소탐색4/7사과나무채집/10'; X = -1 },
    @{ N = '제목 두 조각이 읽힌 글의 수'; T = '(거0+飜집장소탐색33/100'; X = 33 }, @{ N = '〃 수가 둘이면 뒤의 것'; T = '채집장소탐색41/7•3/10사과나무5/10'; X = 5 }, @{ N = "〃 '/100' 뒤에 옆 글이 숫자로 붙어도"; T = '채집장소탐색•비늘나무2/10074'; X = 2 },
    @{ N = "〃 '/10' 뒤에 숫자가 붙었으면 아님 (게임 시계)"; T = '채집장소탐색10/1024'; X = -1 }, @{ N = '〃 앞에 붙은 숫자까지 한 수로 봄 (08-10 실기의 1146/10)'; T = '채집장소타색1146/10'; X = -1 },
    @{ N = '제목은 맞는데 앞에 붙은 다른 글의 수 (저장 그림의 판독문)'; T = '•의3/4비상탈을수채집장소탐색테옐′m(갑옷나무에최顳00'; X = -1 },
    @{ N = '제목만 읽히고 캔 수가 비었을 때 뒤에 붙은 다른 퀘스트의 수'; T = '채집장소탐색•사과나무[주간목표]•던전클리어12/20'; X = -1 }, @{ N = '〃 캔 수가 있으면 그것'; T = '채집장소탐색•사과나무5/10[주간목표]•던전클리어12/20'; X = 5 },
    @{ N = '〃 주간 목표 표지가 깨져도 목표가 10 · 100 이 아니라 안 봄'; T = '채집장소탐색•사과나무들간목표]•던전클리어12/20'; X = -1 }, @{ N = '〃 목표가 10 이어도 표지 뒤면 안 봄'; T = '채집장소탐색•사과나무[주간목됴]•던전클리어2/10'; X = -1 },
    @{ N = "〃 표지가 '주간목표' 만"; T = '채집장소탐색•사과나무주간목표]•던전클리어2/10'; X = -1 }, @{ N = "〃 표지가 '모험가' 만"; T = '채집장소탐색•사과나무목표]모험가길드의정기의뢰2/10'; X = -1 },
    @{ N = "이름도 제목도 깨지고 '/100' 만 남은 글"; T = '수집자소탐색2켜핗å.즫32/100'; X = -1 }, @{ N = "〃 '보유한 재화' 의 은동전"; T = '100/100'; X = -1 }, @{ N = '다른 퀘스트만 보이는 글 (08-15 채집이 사라진 뒤)'; T = '•던전클리어0/5•사냥터클리어4/5'; X = -1 },
    @{ N = '목표가 1'; T = '사과나무채집0/1'; X = 0 }, @{ N = '목표가 0'; T = '채집장소탐색사과나무채집0/0'; X = -1 }, @{ N = '수가 목표보다 큼 (08-10 실기의 41/10)'; T = '나무채집41/10'; X = -1 }, @{ N = '수가 깨짐'; T = '사과나무채집/10'; X = -1 },
    @{ N = '채집 줄은 맞는데 수가 없음'; T = '채집장소탐색•노을양채집61서00'; X = -1 }, @{ N = '빈 글'; T = ''; X = -1 })) {
  Assert-Case "채집 줄로 확인된 수: $($lineCase.N)" (Get-LifeLineProgressValue -QuestText $lineCase.T) $lineCase.X
}

# ── ⑥ 스킬 테이블/이형 데이터 가드 ──
$expectedSkillKeys = @('daily', 'wood', 'mining', 'herb', 'wool', 'harvest', 'hoe', 'insect')
Assert-Case '테이블: 지원 8종 (2026-08-07 양털·추수·호미질·곤충 추가)' (($lifeSkillMenuTable.Keys | Sort-Object) -join ',') (($expectedSkillKeys | Sort-Object) -join ',')
Assert-Case '테이블: 8열 그리드 5~8번째 셀 (실측 755/884/1014/1143)' `
  ('{0},{1},{2},{3}' -f $lifeSkillMenuTable['wool'].Cell[0], $lifeSkillMenuTable['harvest'].Cell[0], `
    $lifeSkillMenuTable['hoe'].Cell[0], $lifeSkillMenuTable['insect'].Cell[0]) '755,884,1014,1143'
# '무리'→'부리' 공통 깨짐 (곤충 채집 실측 - 설원빛부리/고요한빛부리)
Assert-Case "이름: 공통 규칙 설원빛부리 → 설원 빛 무리" (Test-LifeNameMatches -RowText '설원빛부리' -TargetName '설원 빛 무리') 'True'
Assert-Case "이름: 공통 규칙 고요한빛부리 → 고요한 빛 무리" (Test-LifeNameMatches -RowText '고요한빛부리' -TargetName '고요한 빛 무리') 'True'
# 한 행에 깨짐이 둘 겹치는 실측 (황폐한곤춤부리 = 곤춤 + 부리) - 개별 치환만으로는 못 잡음
Assert-Case "이름: 복합 깨짐 황폐한곤춤부리 → 황폐한 곤충 무리" (Test-LifeNameMatches -RowText '황폐한곤춤부리' -TargetName '황폐한 곤충 무리') 'True'
Assert-Case "이름: 단일 깨짐 삭막한곤충부리 → 삭막한 곤충 무리" (Test-LifeNameMatches -RowText '삭막한곤충부리' -TargetName '삭막한 곤충 무리') 'True'
Assert-Case "이름: 복합 치환이 다른 대상까지 통과시키지 않음" (Test-LifeNameMatches -RowText '황폐한곤춤부리' -TargetName '삭막한 곤충 무리') 'False'
# '광'→'고十' 분해 계열 (2026-08-14 네이티브 1908 - 은 광맥 미발견 정지 진단에서 6건 동시 실측)
Assert-Case "이름: 이형 으고十맥 → 은 광맥" (Test-LifeNameMatches -RowText '으고十맥' -TargetName '은 광맥') 'True'
Assert-Case "이름: 이형 도고十臼H → 동 광맥" (Test-LifeNameMatches -RowText '도고十臼H' -TargetName '동 광맥') 'True'
Assert-Case "이름: 이형 BH금광맥 → 백금 광맥" (Test-LifeNameMatches -RowText 'BH금광맥' -TargetName '백금 광맥') 'True'
Assert-Case "이름: 이형 고十맥 → 광맥" (Test-LifeNameMatches -RowText '고十맥' -TargetName '광맥') 'True'
Assert-Case "이름: 이형 *40고十맥 → 철 광맥" (Test-LifeNameMatches -RowText '*40고十맥' -TargetName '철 광맥') 'True'
Assert-Case "이름: 이형 어으 → 얼음" (Test-LifeNameMatches -RowText '어으' -TargetName '얼음') 'True'
Assert-Case "이름: 으고十맥이 광맥(기저)을 통과시키지 않음" (Test-LifeNameMatches -RowText '으고十맥' -TargetName '광맥') 'False'
# 소유자 긴 이름 우선 (Codex 조건): '고十맥'이 부분 문자열이어도 긴 이형이 이긴다
$miningOrderQ = @('광맥', '철 광맥', '얼음', '석탄 광맥', '동 광맥', '백동 광맥', '은 광맥', '운철 광맥', '백금 광맥')
Assert-Case "소유: 으고十맥 퀘스트 → 은 광맥 (광맥 축소 금지)" `
  (Get-LifeQuestOwner -QuestText '채집 장소 탐색 으고十맥 채집 0/10' -Order $miningOrderQ) '은 광맥'
Assert-Case "소유: *40고十맥 퀘스트 → 철 광맥 (광맥 축소 금지)" `
  (Get-LifeQuestOwner -QuestText '채집 장소 탐색 *40고十맥 채집 3/10' -Order $miningOrderQ) '철 광맥'
Assert-Case "소유: BH금광맥 퀘스트 → 백금 광맥 (광맥 축소 금지)" `
  (Get-LifeQuestOwner -QuestText '채집 장소 탐색 BH금광맥 채집 9/10' -Order $miningOrderQ) '백금 광맥'
# '버섯'→'Hd섯'/'H{섯' 공통 치환 (2026-08-14 네이티브 1908 - 쑥쑥 버섯 미발견 정지 진단에서
# 3행 동시 실측. 쑥쑥H{섯 케이스는 치환 일반성 배선 검증 - 실제 쑥쑥 깨짐형은 궤적 계측 대기)
Assert-Case "이름: 치환 증폭Hd섯 → 증폭 버섯" (Test-LifeNameMatches -RowText '증폭Hd섯' -TargetName '증폭 버섯') 'True'
Assert-Case "이름: 치환 솔솔H{섯 → 솔솔 버섯" (Test-LifeNameMatches -RowText '솔솔H{섯' -TargetName '솔솔 버섯') 'True'
Assert-Case "이름: 치환 산뜻H{섯 → 산뜻 버섯" (Test-LifeNameMatches -RowText '산뜻H{섯' -TargetName '산뜻 버섯') 'True'
Assert-Case "이름: 치환 일반성 쑥쑥H{섯 → 쑥쑥 버섯" (Test-LifeNameMatches -RowText '쑥쑥H{섯' -TargetName '쑥쑥 버섯') 'True'
Assert-Case "이름: 솔솔H{섯이 산뜻 버섯을 통과시키지 않음" (Test-LifeNameMatches -RowText '솔솔H{섯' -TargetName '산뜻 버섯') 'False'
# 양털 깎기 행 깨짐 (2026-08-15 복슬 양 미발견 - 복슬은 이름 통째 소실이라 격자 추론이
# 유일한 경로. 아래 이형들이 그 앵커를 살린다)
Assert-Case "이름: 이형 -고스0 → 곱슬 양" (Test-LifeNameMatches -RowText '-고스0' -TargetName '곱슬 양') 'True'
Assert-Case "이름: 이형 丁-터00 → 구름털 양" (Test-LifeNameMatches -RowText '丁-터00' -TargetName '구름털 양') 'True'
Assert-Case "이름: 이형 머그르OE → 먹구름 양" (Test-LifeNameMatches -RowText '머그르OE' -TargetName '먹구름 양') 'True'
Assert-Case "이름: 이형 그르OE → 먹구름 양 ('머' 소실형)" (Test-LifeNameMatches -RowText '그르OE' -TargetName '먹구름 양') 'True'
Assert-Case "이름: 丁-터00이 먹구름 양을 통과시키지 않음" (Test-LifeNameMatches -RowText '丁-터00' -TargetName '먹구름 양') 'False'
# 격자: 진단 s4 실측 행 배열 그대로 - 앵커 3개(order-strong)로 복슬 양 y 산출 (Codex 조건:
# 동일 화면·동일 배율 배열로 운영 경로 재현. 실측 복슬 행 y~645, 허용 오차 ±19)
$woolRows = @(@{ Text = 'Lv.34'; Y = 247 }, @{ Text = '-고스0'; Y = 398 }, @{ Text = '먹구름양'; Y = 485 }, @{ Text = '丁-터00'; Y = 564 })
$woolOrder = @('양', '곱슬 양', '먹구름 양', '구름털 양', '복슬 양')
$woolResult = Get-LifeTargetRowByOrder -Rows $woolRows -Order $woolOrder -TargetName '복슬 양' -RowGap $lifeListRowGap
Assert-Case '격자: 실측 s4 배열로 복슬 양 order-strong 산출 (앵커 3+, y 630~664)' `
  (($null -ne $woolResult) -and ([int]$woolResult.AnchorCount -ge 3) -and ([int]$woolResult.Y -ge 630) -and ([int]$woolResult.Y -le 664)) 'True'
# '벼'→'斟'(한자) 실측 (2026-08-14 네이티브 1908 - 나무 베기 스크롤 탐색이 목록 끝까지 미발견)
Assert-Case "이름: 이형 斟락나무 → 벼락 나무" (Test-LifeNameMatches -RowText '斟락나무' -TargetName '벼락 나무') 'True'
Assert-Case "이름: 斟락나무가 다른 나무를 통과시키지 않음" (Test-LifeNameMatches -RowText '斟락나무' -TargetName '어스름 나무') 'False'
# '일렁'→'일럼' 실측 (2026-08-08 레벨 해금 후 첫 시도에서 발견 - s3~s6 전 배율에서 일관)
Assert-Case "이름: 공통 규칙 일럼이는빛무리 → 일렁이는 빛 무리" (Test-LifeNameMatches -RowText '일럼이는빛무리' -TargetName '일렁이는 빛 무리') 'True'
Assert-Case "이름: 복합(일럼+부리) → 일렁이는 빛 무리" (Test-LifeNameMatches -RowText '일럼이는빛부리' -TargetName '일렁이는 빛 무리') 'True'
Assert-Case "이름: '일럼' 치환이 다른 대상을 통과시키지 않음" (Test-LifeNameMatches -RowText '일럼이는빛무리' -TargetName '빛 무리') 'False'
# 약초 Sig 의 '버섯'은 호미질 '개암 버섯' 추가로 더는 고유 조각이 아님 (오확정 위험)
Assert-Case '테이블: 약초 Sig 에 버섯 없음 (호미질과 겹침)' `
  ([bool](@($lifeSkillMenuTable['herb'].Sig) -contains '버섯')) 'False'
# 각 스킬의 Sig 조각이 다른 스킬의 대상 이름에 들어 있으면 오확정 위험 - 전 조합 대조
$sigCollisions = @()
foreach ($skillKey in $lifeSkillMenuTable.Keys) {
  foreach ($sigPiece in @($lifeSkillMenuTable[$skillKey].Sig)) {
    foreach ($otherKey in $lifeSkillMenuTable.Keys) {
      if ($otherKey -eq $skillKey) { continue }
      foreach ($otherTarget in @($lifeSkillMenuTable[$otherKey].Order)) {
        if ((Get-LifeNormalizedName $otherTarget).Contains($sigPiece)) { $sigCollisions += "$skillKey/$sigPiece↔$otherKey/$otherTarget" }
      }
    }
  }
}
Assert-Case '테이블: Sig 조각이 다른 스킬 대상과 겹치지 않음' ($sigCollisions -join ' | ') ''
# 이형 표 충돌 대조 (2026-08-08 실측 제목 이형 13건은 별도 표로 분리 - 깨짐 문자열을 그대로 등록했으므로
# 하나의 이형이 두 대상을 가리키거나, 다른 대상의 정식 이름과 겹치면 오채집으로 직결)
$variantOwners = @{}
$variantCollisions = @()
$allTargetNames = @()
foreach ($skillKey in $lifeSkillMenuTable.Keys) {
  foreach ($targetName in @($lifeSkillMenuTable[$skillKey].Order)) { $allTargetNames += , (Get-LifeNormalizedName $targetName) }
}
foreach ($canonical in $lifeTargetVariants.Keys) {
  foreach ($variant in @($lifeTargetVariants[$canonical])) {
    if ($variantOwners.ContainsKey($variant)) { $variantCollisions += "$variant → $($variantOwners[$variant]) / $canonical" }
    else { $variantOwners[$variant] = $canonical }
    if ($allTargetNames -contains $variant) { $variantCollisions += "$variant 는 다른 대상의 정식 이름" }
  }
}
Assert-Case '테이블: 이형 하나가 두 대상을 가리키지 않음' ($variantCollisions -join ' | ') ''
# 제목 전용 이형은 공용 표를 오염시키면 안 됩니다 - 목록 행 선택과 퀘스트 소유 판정이
# 공용 표를 쓰는데, 퀘스트 쪽은 Contains 비교라 깨짐 문자열이 섞이면 오클릭/오인수가 됩니다
$titleOnlyLeak = @()
foreach ($canonical in $lifeTitleVariants.Keys) {
  foreach ($variant in @($lifeTitleVariants[$canonical])) {
    # 자기 대상과도, 다른 어떤 대상과도 공용 매칭에 걸리면 안 됩니다 (공용 표 오염 = 오클릭)
    foreach ($anyTarget in $allTargetNames) {
      if (Test-LifeNameMatches -RowText $variant -TargetName $anyTarget) { $titleOnlyLeak += "$variant ↔ $anyTarget" }
    }
    # 제목 매칭에서는 반드시 자기 대상 하나만 걸려야 합니다
    $titleHits = @()
    foreach ($anyTarget in $allTargetNames) {
      if (Test-LifeTitleNameMatches -Title $variant -TargetName $anyTarget) { $titleHits += $anyTarget }
    }
    if (($titleHits -join ',') -ne $canonical) { $titleOnlyLeak += "$variant → [$($titleHits -join ',')] 기대 [$canonical]" }
  }
}
Assert-Case '분리: 제목 이형이 공용 매칭에 새지 않고, 제목 매칭에서 자기 대상만 걸림' ($titleOnlyLeak -join ' | ') ''
$titleVariantCollisions = @()
$titleVariantOwners = @{}
foreach ($canonical in $lifeTitleVariants.Keys) {
  foreach ($variant in @($lifeTitleVariants[$canonical])) {
    if ($titleVariantOwners.ContainsKey($variant)) { $titleVariantCollisions += "$variant → $($titleVariantOwners[$variant]) / $canonical" }
    else { $titleVariantOwners[$variant] = $canonical }
    if ($allTargetNames -contains $variant) { $titleVariantCollisions += "$variant 는 다른 대상의 정식 이름" }
  }
}
Assert-Case '테이블: 제목 이형 하나가 두 대상을 가리키지 않음' ($titleVariantCollisions -join ' | ') ''
# 실측 이형이 실제로 자기 대상으로 매칭되는지 (등록만 하고 규칙에 안 걸리면 무의미)
foreach ($variantCase in @(
    @('헤OI즐넛', '헤이즐넛'), @('H*락나무', '벼락 나무'), @('호발꽃', '화살꽃'),
    @('고十OH', '광맥'), @('으과DH', '은 광맥'), @('A-IEY광DH', '석탄 광맥'),
    @('도과DH', '동 광맥'), @('BHE고十DH', '백동 광맥'), @('BHZ고十DH', '백금 광맥'),
    @('고스0', '곱슬 양'), @('04기르0', '먹구름 양'), @('=츹', '끈기 풀'), @('0홀', '양'),
    @('^口', '순무'), @('-크0', '노을 양'))) {   # 이 줄은 2026-12-24 시즌3 사진
  Assert-Case "제목이형(실측): '$($variantCase[0])' → $($variantCase[1])" `
    (Test-LifeTitleNameMatches -Title $variantCase[0] -TargetName $variantCase[1]) 'True'
}
Assert-Case "이름: 무리 규칙이 다른 대상으로 번지지 않음" (Test-LifeNameMatches -RowText '설원빛부리' -TargetName '곤충 무리') 'False'
Assert-Case "이름: 실측 이형 파스님 → 파스닙" (Test-LifeNameMatches -RowText '파스님' -TargetName '파스닙') 'True'
# ── 시즌3(2026-12-17 업데이트) 새 대상 열 개 (2026-12-24) ──
# 이름이 안 읽히는 줄(추수의 밀·콩·쌀, 일상의 물)은 '목록에서 몇 번째인지'로 찾으므로 차례가 게임 목록과 똑같아야 합니다.
# 아래 차례는 게임 화면 사진에서 눈으로 옮겨 적은 것입니다 (던전이미지\생활\20261224_시즌3_*)
foreach ($orderCase in @(
    @('wood', '나무,뾰족 나무,굵은 나무,쓸 만한 나무,갑옷 나무,어스름 나무,벼락 나무,흰 껍질 나무,비늘 나무'),
    @('mining', '광맥,철 광맥,얼음,석탄 광맥,동 광맥,백동 광맥,은 광맥,운철 광맥,백금 광맥,흑철 광맥'),
    @('herb', '허브,블러디 허브,화살꽃,마나 허브,새록 버섯,튼튼 버섯,끈기 풀,쑥쑥 버섯,숨숨꽃,깔끔 버섯,생채기꽃,증폭 버섯,진정초,끈적 풀,솔솔 버섯,선라이트 허브,산뜻 버섯,겹겹 버섯'),
    @('wool', '양,곱슬 양,먹구름 양,구름털 양,복슬 양,노을 양'),
    @('harvest', '밀,옥수수,콩,쌀,귀리,보리'),
    @('hoe', '감자,양파,조개,파스닙,양배추,호박,개암 버섯,마늘,순무'),
    @('insect', '빛 무리,설원 빛 무리,곤충 무리,설원 곤충 무리,고요한 빛 무리,따스한 빛 무리,차가운 빛 무리,삭막한 곤충 무리,황폐한 곤충 무리,일렁이는 빛 무리,메마른 곤충 무리'))) {
  Assert-Case "시즌3: '$($orderCase[0])' 목록 차례 = 게임 목록 (사진)" ((@($lifeSkillMenuTable[$orderCase[0]].Order) -join ',')) $orderCase[1]
}
# 새 이름이 옛 이름을 품고 있어(흑철 광맥 ⊃ 철 광맥 ⊃ 광맥), 표에 없던 때에는 새 대상의 퀘스트를 옛 대상의 것으로 보았습니다
$season3Targets = @($lifeSkillMenuTable.Keys | ForEach-Object { $lifeSkillMenuTable[$_].Order })
foreach ($newTarget in @('비늘 나무', '흑철 광맥', '선라이트 허브', '겹겹 버섯', '노을 양', '보리', '마늘', '순무', '설원 곤충 무리', '메마른 곤충 무리')) {
  Assert-Case "시즌3: '$newTarget' 퀘스트의 주인은 그 대상" `
    (Get-LifeQuestOwner -QuestText "채집 장소 탐색 $newTarget 채집 3/100" -Order $season3Targets) $newTarget
}
# 곤충 목록의 넷째 줄이 '고요한 빛 무리' 에서 '설원 곤충 무리' 로 바뀌었습니다. 옛 차례로 세면 '고요한 빛 무리' 를 골랐는데
# 맨 위 화면의 넷째 줄(Y=663, 앵커 3개)을 누르고 끝까지 진행했습니다 (사진 위에서 재현). 아래 줄은 그 사진의 판독 그대로입니다
$insectTopRows = @(@{ Text = '곤충채집'; Y = 178 }, @{ Text = '곤충채집망으로작은곤충을잡습니다.'; Y = 212 }, @{ Text = 'LⅥ377,816'; Y = 315 },
  @{ Text = '•국빛무리'; Y = 393 }, @{ Text = '설원빛부리'; Y = 484 }, @{ Text = '들곤충무리'; Y = 573 }, @{ Text = '설원곤춤무리'; Y = 664 })
Assert-Case "시즌3: 맨 위 화면에 없는 '고요한 빛 무리' 를 넷째 줄로 짐작하지 않음" `
  ($null -eq (Get-LifeTargetRowByOrder -Rows $insectTopRows -Order $lifeSkillMenuTable['insect'].Order -TargetName '고요한 빛 무리' -RowGap $lifeListRowGap)) 'True'
# 목록에서 이름이 안 읽히는 새 대상 둘은 이웃 줄로 찾습니다 (맨 아래 화면의 판독 그대로)
$turnipRows = @(@{ Text = '파스님'; Y = 188 }, @{ Text = '호박'; Y = 368 }, @{ Text = '개맘出섯'; Y = 459 }, @{ Text = '마늘'; Y = 549 })
$turnipRow = Get-LifeTargetRowByOrder -Rows $turnipRows -Order $lifeSkillMenuTable['hoe'].Order -TargetName '순무' -RowGap $lifeListRowGap
Assert-Case "시즌3: 안 읽히는 '순무' 줄을 이웃 줄로 찾음 (사진 642)" ('{0}/a{1}' -f $turnipRow.Y, $turnipRow.AnchorCount) '639/a3'
$sunsetRows = @(@{ Text = '고스0'; Y = 276 }, @{ Text = '먹구름양'; Y = 371 }, @{ Text = '구름털양'; Y = 461 }, @{ Text = '보스0'; Y = 547 })
$sunsetRow = Get-LifeTargetRowByOrder -Rows $sunsetRows -Order $lifeSkillMenuTable['wool'].Order -TargetName '노을 양' -RowGap $lifeListRowGap
Assert-Case "시즌3: 안 읽히는 '노을 양' 줄을 이웃 줄로 찾음 (사진 642)" ('{0}/a{1}' -f $sunsetRow.Y, $sunsetRow.AnchorCount) '641/a2'
# 두 대상의 작은 창 제목은 '^口' · '-크0' 로만 읽힙니다('노을 양' 은 배율 4 에서는 제목이 아예 빠짐). 등록해 두어야 자기 창은 지나가고
# 남의 창에서는 멈춥니다. 첫 행은 이웃 줄이 2개뿐일 때 링크를 누르기 바로 앞에서 쓰는 확인입니다 (등록한 글자와 똑같을 때만 참)
Assert-Case "시즌3: 등록한 제목과 똑같으면 '순무' · '노을 양' 의 창으로 봄" `
  ('{0}/{1}' -f (Test-LifeTitleExplicitVariant -Title '^口' -TargetName '순무'), (Test-LifeTitleExplicitVariant -Title '-크0' -TargetName '노을 양')) 'True/True'
Assert-Case "시즌3: '마늘' 을 고른 때 순무 창이 열리면 멈춤" `
  (Get-LifeTitleVerdict -Title '^口' -TargetName '마늘' -Order $lifeSkillMenuTable['hoe'].Order) 'other'
Assert-Case "시즌3: '복슬 양' 을 고른 때 노을 양 창이 열리면 멈춤" `
  (Get-LifeTitleVerdict -Title '-크0' -TargetName '복슬 양' -Order $lifeSkillMenuTable['wool'].Order) 'other'
# 패널은 이름을 넘기고 워커는 그 이름을 자기 표에서 찾습니다. 두 표가 같아야 패널에서 고른 것을 워커가 알고, 패널에 보이는 차례도 게임과 같습니다
# (다른 줄을 누르게 되는 것은 워커 표의 차례가 게임 목록과 다를 때입니다 - 그것은 위의 '목록 차례 = 게임 목록' 행이 봅니다)
$guiSkillAssign = ([System.Management.Automation.Language.Parser]::ParseFile((Join-Path $projectRoot 'mabinogi_gui.ps1'), [ref]$null, [ref]$null)).Find({
    param($node)
    ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$script:lifeSkills')
  }, $true)
if ($guiSkillAssign) { Invoke-Expression $guiSkillAssign.Extent.Text } else { 'FAIL 패널에서 $script:lifeSkills 정의를 찾지 못했습니다'; $fails++ }
foreach ($skillKey in $expectedSkillKeys) {
  $guiSkill = @($script:lifeSkills | Where-Object { $_.Id -eq $skillKey })
  Assert-Case "표: 패널과 워커의 '$skillKey' 이름 · 대상 차례가 같음" ('{0}/{1}/{2}' -f $guiSkill.Count, $guiSkill[0].Name, (@($guiSkill[0].Targets) -join ',')) `
    ('1/{0}/{1}' -f $lifeSkillMenuTable[$skillKey].Name, (@($lifeSkillMenuTable[$skillKey].Order) -join ','))
}
foreach ($skillKey in $expectedSkillKeys) {
  $entry = $lifeSkillMenuTable[$skillKey]
  $cellOk = (@($entry.Cell).Count -eq 2 -and [int]$entry.Cell[0] -gt 0 -and [int]$entry.Cell[0] -lt 1272 -and
             [int]$entry.Cell[1] -gt 0 -and [int]$entry.Cell[1] -lt 717)
  Assert-Case "테이블: $skillKey 셀 좌표/시그니처 유효" ('{0}/{1}' -f $cellOk, (@($entry.Sig).Count -ge 2)) 'True/True'
}
foreach ($variantKey in $lifeTargetVariants.Keys) {
  Assert-Case "이형: '$variantKey' 정규화(공백 없음) + 배열" ('{0}/{1}' -f ($variantKey -notmatch '\s'), (@($lifeTargetVariants[$variantKey]).Count -ge 1)) 'True/True'
}

# ── ⑦ 배선/설정 가드 (소스 텍스트 + config + GUI) ──
$workerText = [IO.File]::ReadAllText($workerPath)
Assert-Case '배선: 메인 흐름 life 분기 존재 (끊기면 같은 대상을 다시 부름)' `
  ($workerText -match "if \(\`$mainCategory -eq 'life'\) \{\s*\r?\n\s*for \([^\r\n]*\) \{ Invoke-LifeGatherCycle -Game \`$game -CutCount \`$lifeCutCount \}") 'True'
# 생활 분기는 Clear-EventOverlay(생활 창을 알 수 없는 화면으로 오판 가능)보다 앞이어야 함 - 리뷰 조건
$lifeBranchIndex = $workerText.IndexOf('Invoke-LifeGatherCycle -Game $game')
$eventOverlayIndex = $workerText.IndexOf('if ((-not $skipEventOverlay) -and (Clear-EventOverlay -Game $game))')   # 2026-11-16 재입장대기_클리어화면 8.6 - 이벤트 정리 if 조건에 추론 재입장 건너뜀
Assert-Case '배선: 생활 분기가 메인 이벤트 정리보다 앞' (($lifeBranchIndex -ge 0) -and ($eventOverlayIndex -gt $lifeBranchIndex)) 'True'
Assert-Case '배선: 사이클 초입 생활 창 정리 → 이벤트 정리 순서' ($workerText -match '\[void\]\(Close-LifeOpenWindows -Game \$Game\)\s*\r?\n\s*\[void\]\(Clear-EventOverlay -Game \$Game\)') 'True'
# 초기 확인 루프에도 팝업 방어를 넣었습니다 - 공지 게시판이 트래커를 가리면 진행 중인 채집을
# absent 로 확정해 메뉴를 열어 버렸습니다 (2026-08-07 감사)
Assert-Case '배선: 생활 공지 게시판 팝업 처리 3곳(초기 확인+메뉴 루프+대기 루프)' ([regex]::Matches($workerText, "\[생활\] 공지 게시판 팝업 감지").Count) '3'
# 채집 대기 갈래의 'X로 닫기' 로그는 클릭이 실제로 전송됐을 때만 남깁니다 (2026-10-02 설계 검토 - 조작으로 취소돼도 닫았다고 적던 거짓 로그).
# 주석을 뺀 사본으로 셉니다: 조건부 형태 1곳, 조건 없는 옛 형태 0곳 (조건을 지우면 1/0 → 0/1 로 실패)
$lifeNoticeWorkerCode = ($workerText -split "\r?\n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n"
$lifeNoticeConditional = 'Write-RunLog $(if ($script:lastClickPerformed) { ''[생활] 공지 게시판 팝업 감지 - X로 닫기 (채집 대기 중)'' }'
$lifeNoticeUnconditional = 'Write-RunLog ''[생활] 공지 게시판 팝업 감지 - X로 닫기 (채집 대기 중)'''
Assert-Case '배선: 채집 대기 공지 X 로그는 전송된 클릭에만 (조건부 1 / 무조건 0)' ("{0}/{1}" -f [regex]::Matches($lifeNoticeWorkerCode, [regex]::Escape($lifeNoticeConditional)).Count, [regex]::Matches($lifeNoticeWorkerCode, [regex]::Escape($lifeNoticeUnconditional)).Count) '1/0'
# 완료 로그에 무엇을 캤는지 남깁니다 (2026-08-08 사용자 요청 - 여러 대상을 번갈아 돌리면
# 로그만 봐서는 구분이 안 됨). 수량은 '본 적 있는 최댓값'이라 마지막 판독 노이즈에 안 흔들림
Assert-Case '배선: 완료 로그에 스킬·대상·수량 표기' `
  ([bool]($workerText -match "\[완료\] 채집 1사이클 완료 - \`$\(\[string\]\`$skillEntry\.Name\) / \`$lifeTargetName\`$\{doneCount\}")) 'True'
# 완료 수량은 '마지막으로 본 수량'이 아니라 '목표 개수'입니다 - 마지막 개를 채우는 순간
# 트래커가 사라져 폴링이 그 프레임을 놓치기 때문 (2026-08-08 사용자 제보: '9개' 로 표기)
Assert-Case '배선: 완료 수량은 목표 개수(분모) 합의 기준' `
  ([bool]($workerText -match '\$goalCount = Get-LifeQuestGoalConsensus -GoalCounts \$progressGoalCounts')) 'True'
Assert-Case '배선: 목표를 못 읽으면 마지막 판독임을 밝힘' `
  ([bool]($workerText -match '마지막 판독 \$\{progressMaxCount\}개')) 'True'
# 한도는 '진행이 멈춘 시간' - 수량이 늘면 다시 잽니다 + 절대 상한 백스톱
Assert-Case '배선: 수량 최댓값 갱신 시 한도 재설정' `
  ([bool]($workerText -match "\`$progressMaxCount = \`$countValue\s*\r?\n\s*\`$progressDeadline = \(Get-Date\)\.AddSeconds\(\`$lifeGatherWait\)")) 'True'
Assert-Case '배선: 절대 상한 3600초 백스톱' ([bool]($workerText -match '\$lifeGatherHardCapSeconds = 3600')) 'True'
Assert-Case '배선: 캡처 실패 대기에도 사이클 한도 적용' ($workerText.Contains('화면 캡처 실패가 지속돼 사이클 한도')) 'True'
# 캡처 실패 중 대기하는 지점은 전부 복구 탐침을 돌려야 합니다 (초기 확인 / 이전 퀘스트 대기 /
# 메뉴 캡처 대기 / 채집 대기 4곳). 하나라도 빠지면 그 경로는 복구를 영영 감지 못 합니다
# 9곳 = 생활 5곳(사이클 4 + Wait-LifeCaptureAlive 1) + 던전·사냥터 4곳.
# ★ 뒤의 4곳은 2026-08-09 7차 점검에서 발견한 **기존 자기 잠금**입니다. 전부 회전을
#   Start-Sleep 으로 시작해 캡처 실패 시 continue 하는데, 그러면 그 회전에 캡처 시도가 0이라
#   플래그가 영영 안 풀리고 바로 다음 줄이 한도를 40초로 되돌려 무한 회전이었습니다
#   (채집에서 2026-08-07 에 고친 것과 같은 형태가 던전/사냥터에 남아 있었음).
# 2026-08-15 +1: 냥코인 REROLL_WAIT 캡처 실패 동결 블록(시계 정지+복구 탐침) 신설로 13곳
# 2026-09-09 +2: Resolve-DgEntryAfterYield / Resolve-HtEntryAfterYield 의 캡처 실패 동결 분기.
#   두 함수는 판독을 건너뛰기만 해서 캡처 시도가 0이었고, 플래그가 안 풀려 무조건 'unknown'
#   → 호출부 exit 4 였습니다 (리뷰 P1: 모의에서 추가 캡처 0회, 16초 뒤 unknown) → 15곳
# 2026-09-21 +1: 어비스 파티원 필드 복귀 루프(HUD + 추적기 없음 2연속·보상 화면 재클릭)의 동결 분기 → 17곳.
#   같은 날의 시작 재매칭 입장 대기 루프도 복구 탐침을 부르지만 본문 변수 `$game`(소문자)이라 이 패턴에는 안 잡힘.
# 2026-09-25 +1: 사망 화면 던전 퇴장 헬퍼(Invoke-AbyssDeathExit - 거점 부활 상한 뒤 재입장)의 동결 분기 → 18곳.
# 2026-09-26 +2: ⑥a 파티원 클리어 S 터치 루프(Invoke-AbyssMemberClearTouch - 실제 전송 1회)의 동결 분기 + 파티원 시작 판정 유효 표본 루프(구현 리뷰 1차 P1) → 20곳.
#   같은 날의 시작 패널 판정 유효 표본 루프도 복구 탐침을 부르지만 본문 변수 `$game`(소문자)이라 이 패턴에는 안 잡힘.
# 2026-09-30 ⑥e: 옛 파티원 −4, D·P +2, 어비스 복귀 루프 동결 블록(양보 게이트 앞 탐침) +1 → 19곳.
#   옛 파티원 사이클(두 출구의 S 터치·필드 복귀·시작 판정·입장 대기)이 관측 루프 D·퇴장 절차 P 로 바뀌며 각 서두 동결 블록 1곳씩 탐침을 부릅니다.
#   어비스 복귀 루프의 동결 블록은 옛 대기형(뒤 판독이 탐침)에서 continue 형으로 바뀌어 블록 안 탐침이 생겼습니다(설계 2.13 - 09-30 리뷰5 P2-1:
#   캡처 실패 + 조작이면 조작이 끝날 때까지 캡처 시도가 0 이던 자리). 그 탐침을 지우거나 블록을 대기형으로 되돌리는 변이는 이 개수가 22 가 됩니다.
# 2026-10-13 구현 명세 ② 2.5 +1: 어비스 이어받기 시작 선분기 루프(Invoke-AbyssHandoffStart - 함수 매개변수 $Game)의 서두 동결 블록이 이번 회전 탐침
#   [void](Test-CaptureRecovered -Game $Game) 를 부릅니다(명세 2.0-2 · 3.4 - 같은 루프의 B2 단계·탐침 복구 뒤 회전은 탐침을 따로 부르지 않음) → 20곳.
#   그 탐침을 지우거나 판독만 건너뛰는 동결로 바꾸는 변이는 이 개수가 22 가 됩니다.
# 2026-10-18 구현 명세 ④ 2.1 +1: 어비스 재입장 대기(Wait-AbyssReentry - 함수 매개변수 $Game · 첫 호출 = 선분기 B2 단계(⑤a))의 서두 동결 블록이 이번 회전 탐침
#   [void](Test-CaptureRecovered -Game $Game) 를 부릅니다(명세 2.0-6 - 주석 포함 원문을 세어 호출 0 이어도 듦) → 21곳. 그 탐침을 지우는 변이는 이 개수가 22 가 됩니다.
# 2026-10-18 구현 단위 ④′ +2: 던전·사냥터 시작부 팝업 정리 루프(함수 매개변수 $Game)의 게이트 회전 동결 while 이 이번 회전 탐침
#   [void](Test-CaptureRecovered -Game $Game) 를 부릅니다 → 23곳(그 탐침을 지우는 변이는 22). 본류(최상위 `$game`)의 같은 블록은 이 패턴에 안 잡힘 - 그 탐침을 지우는 변이는 test_stall_guards 의 탐침 검사가 잡음.
# 2026-10-23 구현 명세 ⑤b3 2.3 +1: 어비스 '다른 던전 가기' 대기(Wait-AbyssOtherSelection - 함수 매개변수 $Game · 워커 안 호출은 끝 함수 Complete-AbyssOtherSelection 안 1,
#   본류 배선은 5b-5)의 서두 동결 블록이 이번 회전 탐침 [void](Test-CaptureRecovered -Game $Game) 를 부릅니다(주석 포함 원문을 세어 본류 호출 0 이어도 듦) → 24곳.
#   그 탐침을 지우는 변이는 이 개수가 23 이 됩니다. 같은 대기의 확인 창 한 줄 동결 if 는 탐침을 부르지 않습니다(안전 확인·탐침은 바깥 ① - 명세 1.7 ①).
# 2026-10-24 구현 명세 ⑤b4 3.4 +1: 어비스 '다시 하기' 클릭 루프(Invoke-AbyssRetryClick - 함수 매개변수 $Game · 워커 안 호출은 끝 함수 Complete-AbyssRetrySelection 안 1,
#   본류 배선은 5b-5)의 서두 동결 블록이 이번 회전 탐침 [void](Test-CaptureRecovered -Game $Game) 를 부릅니다(주석 포함 원문을 세어 본류 호출 0 이어도 듦) → 25곳.
#   그 탐침을 지우는 변이는 이 개수가 24 가 됩니다.
# 2026-11-16 재입장대기_클리어화면 7.3′ +1: 추론 재입장 클리어 화면 터치 루프(Invoke-AbyssPromptTimeoutClearTouch - 함수 매개변수 $Game · 워커 안 호출은 끝 함수
#   Complete-AbyssPromptTimeoutClearTouch 안 1, 본류 S 갈래가 표지 'prompt-timeout' 일 때만 그 끝 함수를 부름)의 서두 동결 블록이 이번 회전 탐침
#   [void](Test-CaptureRecovered -Game $Game) 를 부릅니다 → 26곳. 그 탐침을 지우는 변이는 이 개수가 25 가 됩니다.
# 2026-11-21 클리어화면재터치 설계 v1 +1: 어비스 클리어 화면 재터치 루프(Invoke-AbyssClearRetouch - 함수 매개변수 $Game · 본류 호출은 정상 판 · 시작 S 판 두 곳)의
#   서두 동결 블록이 이번 회전 탐침 [void](Test-CaptureRecovered -Game $Game) 를 부릅니다 → 27곳. 그 탐침을 지우는 변이는 이 개수가 26 이 됩니다.
# 2026-12-13 어비스 토글 라벨 자기앵커 +1: 토글 읽기 공용 함수(Read-AbyssChanceToggle - 함수 매개변수 $Game)의 서두 동결 블록이 이번 회전 탐침
#   [void](Test-CaptureRecovered -Game $Game) 를 부릅니다 → 28곳. 옛 켜기 루프의 동결 탐침은 본류 변수 $game(소문자) 이라 이 개수에 들지 않았습니다.
#   그 탐침을 지우는 변이는 이 개수가 27 이 됩니다.
# 2026-12-18 이동하기 설계 +1: 함께하기 이동 갈래 판독 함수(Read-AbyssMoveBranchKind - 함수 매개변수 $Game · 본류 호출은 함께하기 절 ② 한 곳)의 서두 동결 블록이
#   이번 회전 탐침 [void](Test-CaptureRecovered -Game $Game) 를 부릅니다 → 29곳. 그 탐침을 지우는 변이는 이 개수가 28 이 됩니다.
# 2026-12-21 구현 명세 ⑥d 13절 +3: 파티장 새 루프 셋(첫 입장 Invoke-AbyssPartyEnterClick · 준비 취소 Invoke-AbyssReadyCancelClick · 시작 화면 판독
#   Read-AbyssLeaderStartScreen - 모두 함수 매개변수 $Game)의 서두 동결 블록이 이번 회전 탐침 [void](Test-CaptureRecovered -Game $Game) 를 부릅니다 → 32곳.
#   그 탐침을 지우는 변이는 이 개수가 31 이 됩니다.
# 2026-12-23 시즌3 +2: 던전 목록에서 카드 찾기(Open-AbyssDungeonDetail)와 난이도 찾기(Find-AbyssDifficultyPoint - 둘 다 함수 매개변수 $Game)의 서두 동결 블록이
#   이번 회전 탐침을 부릅니다
# 2026-12-24 시즌3 던전 +1: 던전 '자동 재도전' 스위치 끄기(Invoke-DgAutoRetryToggleOff - 함수 매개변수 $Game)의 서두 동결 블록이 이번 회전 탐침
#   [void](Test-CaptureRecovered -Game $Game) 를 부릅니다 → 35곳. 그 탐침을 지우는 변이는 이 개수가 34 가 됩니다.
# 2026-12-31 점검 예고 띠 +1: 옵션 화면 난이도 글자를 다시 읽는 고리(Wait-DgOptionDifficultyPoint - 함수 매개변수 $Game)의 서두 동결 블록이 이번 회전 탐침
#   [void](Test-CaptureRecovered -Game $Game) 를 부릅니다 → 36곳. 그 탐침을 지우는 변이는 이 개수가 35 가 됩니다.
Assert-Case '배선: 캡처 실패 대기 복구 탐침 36곳 (생활 5 + 던전·사냥터 4 + 어비스 파티원 D·P 2 + 어비스 복귀 루프 동결 1 + 어비스 이어받기 시작 선분기 1 + 어비스 재입장 대기 1 + 어비스 다른 던전 가기 대기 1 + 어비스 다시 하기 클릭 루프 1 + 어비스 추론 재입장 클리어 터치 1 + 어비스 클리어 화면 재터치 1 + 어비스 우연한 만남 토글 읽기 1 + 어비스 함께하기 이동 갈래 판독 1 + 어비스 던전 고르기 · 난이도 찾기 2 + 어비스 파티장 첫 입장 · 준비 취소 · 시작 화면 판독 3 + 사망 화면 퇴장 1 + 검증 종료 루프 1 + 냥코인 뽑기 3 + 양보 후 판정 2 + 시작부 팝업 정리(던전·사냥터) 2 + 던전 자동 재도전 스위치 끄기 1 + 던전 옵션 화면 난이도 글자 다시 읽기 1)' `
  ([regex]::Matches($workerText, '\[void\]\(Test-CaptureRecovered -Game \$Game\)').Count) '36'   # 2026-12-31 점검 예고 띠 35 → 36 (위 주석) / 2026-12-24 시즌3 던전 34 → 35 (위 주석) / 2026-12-21 ⑥d 29 → 32 (위 주석) / 2026-12-18 이동하기 설계 28 → 29 (위 주석) / 2026-12-13 어비스 토글 라벨 자기앵커 27 → 28 (위 주석) / 2026-11-21 클리어화면재터치 26 → 27 (위 주석) / 2026-11-16 재입장대기_클리어화면 25 → 26 (위 주석) / 2026-10-24 ⑤b4 24 → 25 (위 주석) / 2026-10-23 ⑤b3 23 → 24 (위 주석) / 2026-10-18 ④′ 21 → 23 (위 주석) / 2026-10-18 ④ 2.1 20 → 21 (위 주석) / 2026-10-13 ② 2.5 19 → 20 (위 주석) / 2026-09-30 ⑥e 20 → 19 / 2026-09-26 ⑥a 파티원 클리어 S 터치 루프·파티원 시작 판정 동결 +2 / 2026-09-13 냥코인 PURCHASE_WAIT 동결 +1
# 메뉴 시퀀스의 판독+입력 구간(목록 정렬 / 대상 탐색)도 캡처가 살아 있을 때만 진행해야 합니다.
# 없으면 0행 판독을 '목록 소멸'로 오인해 미발견 정지(exit 4)로 직행합니다 (2026-08-07 감사 high)
Assert-Case '배선: 판독 앞 캡처 생존 대기 3곳(빠른 확인/정렬/탐색)' `
  ([regex]::Matches($workerText, 'Wait-LifeCaptureAlive -Game \$Game -Deadline \(Get-LifeCycleDeadline\)').Count) '3'
# 클릭 직전에는 플래그를 믿지 말고 새로 캡처해야 합니다 - 판독 후 화면이 멈추면 플래그는
# 정상으로 남아 있어 안 보이는 곳을 누르게 됩니다 (2026-08-07 리뷰 지적)
# 깊은 재확인이 돌았으면 '마지막 프레임'에서 링크·제목을 다시 얻고 첫 프레임과 같은 팝업인지
# 확인해야 합니다 - 좌표만 갱신하면 'A 팝업 판정으로 B 팝업 클릭' 이 됩니다 (리뷰 지적)
Assert-Case '배선: 깊은 재확인 후 마지막 프레임에서 링크 재취득' `
  ([bool]($workerText -match 'if \(\$deepRecheckDone\) \{[\s\S]{0,900}Select-LifeFindNearestWord -Words \$linkWords')) 'True'
Assert-Case '배선: 마지막 프레임이 첫 프레임과 같은 팝업인지 확인 (제목 + 링크 Y)' `
  ([bool]($workerText -match "\`$finalFrameTitle -ne \`$firstFrameTitle[\s\S]{0,120}\`$firstFrameLinkY\) -gt 6")) 'True'
Assert-Case '배선: 클릭 직전 재확인 루프에도 사이클 한도 검사' `
  ([regex]::Matches($workerText, '사이클 한도 초과 - (클릭 직전 재확인|제목 띠 재확인) 중단').Count) '2'
Assert-Case '배선: 대상 행 클릭 직전 능동 캡처 확인 (플래그 신뢰 금지)' `
  ([bool]($workerText -match "if \(-not \(Test-CaptureRecovered -Game \`$Game\)\) \{[\s\S]{0,200}대상 행 클릭 직전에 화면이 멈췄습니다")) 'True'
# 소유 판정은 '그 판독이 채집 퀘스트 줄일 때만' 돕니다 - 좁은 영역에 다른 퀘스트 줄이
# 들어와 있으면 그 이름을 소유자로 집어 남의 퀘스트로 오판합니다
Assert-Case '배선: 소유 판정 전 퀘스트 줄 확인 2곳(초기/잔여)' `
  ([regex]::Matches($workerText, 'Test-LifeQuestFragments -QuestText \$\w+QuestText').Count) '2'
Assert-Case '배선: 대상 미발견 확정 전에 캡처 실패 여부 확인 (exit 4 오발동 방지)' `
  ([bool]($workerText -match "if \(\`$script:screenCaptureFailing\) \{\s*\r?\n\s*Write-RunLog '\[생활\] 화면이 그려지지 않아 대상 목록을")) 'True'
# ── '대상 미발견' 으로 정하기 앞에 기다린 적이 있는지 봄 (2026-12-27 '다른 창' 설계 나37) ──
# 목록을 읽는 사이나 끌기 앞에서 기다렸으면 그사이 창이 닫히거나 목록이 움직였을 수 있어 '없음' 의 근거가 아님 → 멈추지 않고 메뉴부터 다시 봄(횟수도 안 씀).
# 화면이 잠깐 안 찍힌 것만으로는 지금처럼 정함(그 표본은 이미 버리고 다시 읽음 - 그것까지 되돌리면 메뉴를 사이클 한도까지 되풀이함).
# 대상 찾기 문장들('빠른 확인' ~ 미발견 if)을 문법 나무에서 그대로 잘라 돌림. exit 4 한 곳만 돌려주는 글로 바꿈
& {
  $menuFunction = $sourceAst.Find({ param($node) ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and ($node.Name -eq 'Invoke-LifeMenuSequence') }, $true)
  $menuStatements = @($menuFunction.Body.EndBlock.Statements)
  $searchFirst = @($menuStatements | Where-Object { $_.Extent.Text -eq '$targetRowY = $null' })
  $searchLast = @($menuStatements | Where-Object { ($_ -is [System.Management.Automation.Language.IfStatementAst]) -and ($_.Clauses[0].Item1.Extent.Text -eq '$null -eq $targetRowY') -and ($_.Extent.Text -match '(?m)^\s*exit 4[ \t\r]*$') })
  $searchText = ''
  if (($searchFirst.Count -eq 1) -and ($searchLast.Count -eq 1)) { $searchText = $sourceAst.Extent.Text.Substring($searchFirst[0].Extent.StartOffset, $searchLast[0].Extent.EndOffset - $searchFirst[0].Extent.StartOffset) }
  $searchExits = [regex]::Matches($searchText, '(?m)^\s*exit 4[ \t\r]*$').Count
  Assert-Case '대상 찾기: 잘라 낸 조각의 처음 · 끝 1곳씩, exit 4 는 미발견 한 곳' ('{0}/{1}/{2}' -f $searchFirst.Count, $searchLast.Count, $searchExits) '1/1/1'
  if ($searchExits -eq 1) {
    $searchBlock = [scriptblock]::Create("param(`$Game, `$TargetName, `$SkillEntry)`n" + ($searchText -replace '(?m)^(\s*)exit 4[ \t\r]*$', "`$1return 'EXIT4'") + "`nreturn ('찾음 {0}' -f `$targetRowY)")
    function Read-SearchRows {
      # 목록 판독 하나. 항목: '줄|줄' 읽힌 줄들(빈 글 = 한 줄도 안 읽힘) / 'wait:줄|줄' 다른 창이 걷히기를 기다린 뒤 읽음(판독 번호와 총 장부만 오름) / 'lost' 화면이 안 찍힘(두 번호 · 표시 · 줄 0)
      if ($script:searchReads.Count -eq 0) { throw '판독 차례를 다 씀' }
      $item = [string]$script:searchReads.Dequeue()
      $script:screenCaptureFailing = $false
      if ($item.StartsWith('wait:')) { $script:captureFailSerial++; $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 20000; $item = $item.Substring(5) }
      if ($item -eq 'lost') { $script:captureFailSerial++; $script:captureLossSerial++; $script:screenCaptureFailing = $true; $item = '' }
      return @($item -split '\|' | Where-Object { $_ } | ForEach-Object { @{ Text = $_; Y = 100 } })
    }
    function Find-LifeTargetScan {
      param($Game, [string]$TargetName, $Order, [switch]$FreshList)
      $rows = @(Read-SearchRows)
      $found = @($rows | Where-Object { $_.Text -eq $TargetName }).Count -gt 0
      return @{ Y = $(if ($found) { 100 } else { $null }); Source = 'name'; Rows = $rows }
    }
    function Get-LifeTargetRows { param($Game, $Scale) return @(Read-SearchRows) }
    function Test-LifeListAtTop { param($Rows, $Order) return ((@($Rows).Count -gt 0) -and ([string]@($Rows)[0].Text -eq '첫 줄')) }
    function Invoke-LifeListScroll {
      # 끌기. $script:searchYieldDrag 번째는 앞에서 사용자를 기다리느라 못 보냄(총 장부 · 손댐 장부만 오름 - 판독 번호는 그대로)
      param($Game, [int]$Steps)
      $script:searchDrags++
      $script:lifeScrollYielded = ($script:searchDrags -eq $script:searchYieldDrag)
      if ($script:lifeScrollYielded) { $script:userYieldTotalMs = [double]$script:userYieldTotalMs + 5000; $script:userTouchTotalMs = [double]$script:userTouchTotalMs + 5000; return $false }
      return $true
    }
    function Wait-LifeCaptureAlive { param($Game, $Deadline, [string]$Context) $script:screenCaptureFailing = $false; return $true }   # 화면이 돌아올 때까지 기다림
    function Get-LifeCycleDeadline { return (Get-Date).AddHours(1) }
    function Write-LifeDiagnostics { param($Game, [string]$Context) }
    function Write-RunLog { param([string]$Message) $script:searchLogs += $Message }
    function Start-Sleep { param([int]$Seconds, [int]$Milliseconds) }
    function Invoke-SearchCase {
      # 돌려주는 글: 결과 / 메뉴부터 다시 보는 표시 / [오류] 줄 수 / '없다고 정하지 않음' 안내 줄 수 / 남은 판독
      param([string[]]$Reads, [int]$YieldDrag = 0)
      $script:searchReads = New-Object System.Collections.Queue
      foreach ($read in $Reads) { $script:searchReads.Enqueue($read) }
      $script:searchDrags = 0; $script:searchYieldDrag = $YieldDrag; $script:searchLogs = @()
      $script:lifeMenuYielded = $false; $script:lifeScrollYielded = $false; $script:screenCaptureFailing = $false
      $script:captureFailSerial = 7; $script:captureLossSerial = 3; $script:userYieldTotalMs = [double]5000; $script:userTouchTotalMs = [double]2000
      try { $searchResult = & $searchBlock -Game $null -TargetName '대상 줄' -SkillEntry @{ Order = @('첫 줄', '대상 줄') } } catch { $searchResult = "던짐: $($_.Exception.Message)" }
      return ('{0}/{1}/{2}/{3}/{4}' -f $searchResult, $script:lifeMenuYielded, @($script:searchLogs | Where-Object { $_.StartsWith('[오류] 채집 대상') }).Count,
        @($script:searchLogs | Where-Object { $_.Contains('목록에 없다고 정하지 않습니다') }).Count, $script:searchReads.Count)
    }
    Assert-Case '대상 찾기: 끝까지 훑어 없음 → 지금처럼 미발견 정지' (Invoke-SearchCase -Reads '첫 줄|둘째', '첫 줄|둘째', '셋째', '셋째') 'EXIT4/False/1/0/0'
    Assert-Case '대상 찾기: 화면이 잠깐 안 찍힌 것만 있고 끝까지 없음 → 지금처럼 미발견 정지' (Invoke-SearchCase -Reads '첫 줄|둘째', '첫 줄|둘째', 'lost', '셋째', '셋째') 'EXIT4/False/1/0/0'
    Assert-Case '대상 찾기: 목록을 읽는 사이 가려졌다 걷힌 뒤 못 찾음 → 정하지 않고 메뉴부터 다시' (Invoke-SearchCase -Reads '첫 줄|둘째', '첫 줄|둘째', 'wait:셋째', '셋째') 'False/True/0/1/0'
    Assert-Case "대상 찾기: '빠른 확인' 을 읽는 사이 가려졌다 걷힌 뒤 못 찾음 → 정하지 않고 메뉴부터 다시" (Invoke-SearchCase -Reads 'wait:첫 줄|둘째', '첫 줄|둘째', '셋째', '셋째') 'False/True/0/1/0'
    Assert-Case '대상 찾기: 내려가는 끌기 앞에서 기다린 뒤 줄이 하나도 안 읽힘 → 정하지 않고 메뉴부터 다시' (Invoke-SearchCase -Reads '첫 줄|둘째', '첫 줄|둘째', '' -YieldDrag 1) 'False/True/0/1/0'
    Assert-Case '대상 찾기: 맨 위로 올리는 끌기 앞에서 기다린 뒤 줄이 하나도 안 읽힘 → 정하지 않고 메뉴부터 다시' (Invoke-SearchCase -Reads '가운데', '가운데', '첫 줄', '' -YieldDrag 1) 'False/True/0/1/0'
    Assert-Case '대상 찾기: 끌기 앞에서 기다렸지만 목록이 이어서 읽혀 끝까지 훑음 → 지금처럼 미발견 정지' (Invoke-SearchCase -Reads '첫 줄|둘째', '첫 줄|둘째', '첫 줄|둘째', '셋째', '셋째' -YieldDrag 1) 'EXIT4/False/1/0/0'
    Assert-Case '대상 찾기: 기다린 적 없이 줄이 하나도 안 읽힘 → 지금처럼 미발견 정지' (Invoke-SearchCase -Reads '첫 줄|둘째', '첫 줄|둘째', '') 'EXIT4/False/1/0/0'
    Assert-Case '대상 찾기: 기다렸어도 찾았으면 그대로 누르러 감' (Invoke-SearchCase -Reads '첫 줄|둘째', 'wait:첫 줄|대상 줄') '찾음 100/False/0/0/0'
  }
}
# 요구 레벨은 '이 대상의 상세로 확정된 뒤'에만 저장하고, 안내 시점에 대상을 다시 대조합니다
Assert-Case '배선: 요구 레벨 저장은 상세 확정 이후' `
  ([bool]($workerText -match "상세 팝업을 확인하지 못했습니다[\s\S]{0,600}?\`$script:lifeLastDetail = @\{")) 'True'
Assert-Case '배선: 요구 레벨 안내 전 대상 재대조' `
  ([bool]($workerText -match "\`$detailRecord.Target\) -eq \(\[string\]\`$lifeTargetName\)")) 'True'
Assert-Case '배선: 상세 팝업 판정이 순수 함수 경유(깨짐 대응 + 제목 대조)' ($workerText -match 'Get-LifeDetailVerdict -DetailText \$detailText -TargetName \$TargetName') 'True'
Assert-Case '배선: 상세 판독 s3→s4 사다리 (한 스케일 깨짐으로 wrong 확정 금지)' ($workerText -match 'foreach \(\$detailScale in @\(3, 4\)\)') 'True'
# 라벨 앵커는 2026-08-09 제보('채집물'->'채집묻')로 단일 진입점으로 모았습니다.
# 이 앵커 하나가 제목부 절단·요구 레벨·팝업 인식을 전부 좌우하므로, 리터럴이 다시
# 흩어지지 않게 '직접 참조 0건 + 진입점 경유'를 함께 못 박습니다.
# 2026-09-13: 시작 정리가 양보 재판독 루프가 되면서 라벨 검사가 부정형(`if (-not (…)) { break }`)이 됐다.
# 계약(팝업 검출은 라벨 진입점 Test-LifeDetailHasLabel 경유)은 그대로라 두 모양을 모두 허용한다.
Assert-Case '배선: 시작 정리 팝업 검출이 라벨 진입점 경유' `
  ($workerText -match "if \((-not \()?Test-LifeDetailHasLabel -Text \`$detailText\)") 'True'
# 주석에는 설명용으로 '집물' 이 여러 번 나오므로 주석 줄을 걷어내고 **실제 코드만** 셉니다
$workerCodeOnly = (@($workerText -split "`n") | Where-Object { $_.TrimStart() -notlike '#*' }) -join "`n"
Assert-Case "배선: 라벨 리터럴 직접 참조 없음 (조각 배열 선언 1곳만)" `
  ([regex]::Matches($workerCodeOnly, "'집물'").Count) '1'
Assert-Case '배선: 라벨 조각에 실측 깨짐 포함' `
  ($workerText.Contains("`$lifeDetailLabelFragments = @('집물', '집묻')")) 'True'
Assert-Case '배선: 라벨 탐색이 가장 앞 조각 채택' `
  ($workerText -match "function Get-LifeDetailLabelIndex[\s\S]{0,600}?\`$found -lt \`$best") 'True'
# 판정: 깨진 라벨에서도 제목부가 잘리고 대상이 확정돼야 한다 (제보 원문)
$reportDetail = '문철광맥채집묻광석개기레豊30이상문철이섞인단단한드무더기.곡생OI로문철광석을수있다.[人}는,;테센마이평원가까운위치찾기41수'
Assert-Case "라벨: '채집묻' 깨짐에서도 제목부 절단" `
  (Get-LifeTitleFromDetailText -DetailText $reportDetail) '문철광맥채'
Assert-Case "라벨: '채집묻' 깨짐에서도 대상 확정 (제보 재현)" `
  (Get-LifeTitleVerdictFromDetail -DetailText $reportDetail -TargetName '운철 광맥') 'mine'
Assert-Case "라벨: '레벨'이 '레豊'로 깨져도 요구 레벨 판독" `
  (Get-LifeRequiredLevel -DetailText $reportDetail) '30'
Assert-Case '라벨: 라벨이 아예 없으면 -1 (팝업 아님)' `
  (Get-LifeDetailLabelIndex -Text '아무의미없는문자열') '-1'
# 아래 3건은 2026-08-09 교차 리뷰가 제시한 반례입니다. 전부 '조용히 엉뚱한 값을 확정'하는
# 종류라 로그만 보고는 못 잡습니다.
# ① 진짜 라벨을 놓친 뒤 설명 본문의 같은 조각을 라벨로 인정하면 제목이 통째로 잘못 잘립니다
Assert-Case '라벨: 위치 상한 밖의 조각은 라벨로 보지 않음 (오클릭 확정 방지)' `
  (Get-LifeDetailLabelIndex -Text '운철광맥채집들광석캐기레벨30이상설명집묻뒤') '-1'
Assert-Case '라벨: 상한 밖이면 제목부도 빈 값' `
  (Get-LifeTitleFromDetailText -DetailText '운철광맥채집들광석캐기레벨30이상설명집묻뒤') ''
# ② 요구 레벨은 라벨 바로 뒤만 봐야 합니다 - 설명 속 숫자를 요구치로 오독하면 사용자가 오판
Assert-Case '레벨: 진짜 요구치가 깨졌으면 설명 속 숫자를 쓰지 않음' `
  (Get-LifeRequiredLevel -DetailText '감자채집물호미질레X1이상설명설명설명설명설명설명설명설명레豊30') '0'
# ③ 제목 띠는 라벨 후보 중 가장 위를 써야 합니다 (단어 열거 순서는 보장되지 않음)
$stripWords = @(
  [pscustomobject]@{ Text = '설명집물비슷'; Y = 330 }
  [pscustomobject]@{ Text = '채집물';       Y = 218 }
)
Assert-Case '제목 띠: 라벨 후보 중 최소 Y 채택' `
  ((Get-LifeTitleStripRegion -Words $stripWords) -join ',') '440,174,300,36'
Assert-Case "배선: '생활 스킬' 클릭 후 화면 전환 확인 게이트" ($workerText.Contains("'생활 스킬' 화면 전환을 확인하지 못했습니다")) 'True'
# 2026-08-16 범위 확장: v2.1.1 사용자 조작 취소 게이트가 함수 도입부에 끼어 700자 초과
# 2026-09-09 재확장: 그 게이트가 '건너뛰기'에서 '대기 + 양보 표시'로 바뀌며 근거 주석이 늘어남
#   (실기 실측 - 건너뛰기만 하면 호출부가 예산을 소모해 '대상 미발견' 정지)
Assert-Case '배선: 휠 전 게임 전면 확인' ($workerText -match 'function Invoke-LifeListScroll[\s\S]{0,2600}Test-GameForeground -Game \$Game') 'True'
# 2차 리뷰 반영 계약 (리뷰): deadline 하드 상한 + 캡처 실패 판독 무효 + 휠 증거
Assert-Case '배선: deadline 은 준비 정리(이벤트 스킵) 뒤에 생성' ($workerText -match '\[void\]\(Clear-EventOverlay -Game \$Game\)[\s\S]{0,500}\$script:lifeCycleDeadline = \(Get-Date\)\.AddSeconds') 'True'
Assert-Case '배선: 생성 확인 루프에도 deadline 우선' ($workerText -match 'foreach \(\$confirmTry in 1\.\.8\) \{\s*\r?\n\s*if \(\(Get-Date\) -gt \(Get-LifeCycleDeadline\)\) \{ break \}') 'True'
Assert-Case '배선: C 입력 전 판독 후 캡처 플래그 재확인' ($workerText -match '\$infoAlreadyOpen = Test-LifeInfoScreen -Game \$Game\s*\r?\n\s*if \(\$script:screenCaptureFailing\) \{ return \$false \}') 'True'
Assert-Case '배선: 전환 확인 판독 후 캡처 플래그 재확인' ($workerText -match '\$infoStillVisible = Test-LifeInfoScreen -Game \$Game[\s\S]{0,400}if \(\$script:screenCaptureFailing\) \{ continue \}') 'True'
Assert-Case '배선: 훑기 판독 1벌 공유(찾기+행 증거) + 목록 순서 전달' `
  (($workerText -match '\$scanResult = Find-LifeTargetScan -Game \$Game -TargetName \$TargetName -Order @\(\$SkillEntry\.Order\)') -and
   ($workerText -match '\$visibleRows = @\(\$scanResult\.Rows\)')) 'True'
# 드래그 전환 (2026-08-06 실험: 휠은 이 목록에서 위 방향 무효 - 양 끝 대상 미발견 원인)
Assert-Case '배선: 목록 스크롤은 드래그 (휠 mouse_event 0x0800 미사용)' `
  (($workerText -match 'function Invoke-LifeListScroll[\s\S]{0,4000}mouse_event\(0x0002[\s\S]{0,1500}mouse_event\(0x0004') -and
   (-not ($workerText -match 'function Invoke-LifeListScroll[\s\S]{0,4000}mouse_event\(0x0800'))) 'True'
# ★ 8차 점검: 두 번째 조건 '플링(관성) 방지'는 소스의 **줄 끝 주석에만** 있었습니다.
#   즉 '정지 후 떼기'(mouse-up 전 250ms 정지) 절반은 어떤 테스트도 지키지 않았고, 그게
#   빠지면 관성 스크롤이나 같은 자리 down-up 이 되어 대상 목록에서 **항목 클릭 오인**이
#   납니다(그 주석이 명시한 위험). 주석이 아니라 **코드 순서**로 못 박습니다.
$dragBody = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Invoke-LifeListScroll'))
$dragCode = (($dragBody -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
Assert-Case '배선: 드래그는 중간 단계 이동 + 정지 후 떼기 (클릭 오인/관성 방지)' `
  ([bool]($dragCode -match '(?s)foreach \(\$moveStep in 1\.\.16\)[\s\S]{0,400}SetCursorPos\(\$stepX, \$stepY\)[\s\S]{0,200}\}\s*\r?\n\s*Start-Sleep -Milliseconds 250')) 'True'
Assert-Case '배선: 정지 후에 버튼을 뗀다(mouse-up 이 정지보다 뒤)' `
  ([bool]($dragCode.IndexOf('Start-Sleep -Milliseconds 250') -ge 0 -and
          $dragCode.IndexOf('mouse_event(0x0004') -gt $dragCode.IndexOf('Start-Sleep -Milliseconds 250'))) 'True'
# 4종 전부 목록 순서 데이터 보유 (격자 추론 전제)
foreach ($orderKey in @('daily', 'wood', 'mining', 'herb')) {
  Assert-Case "테이블: $orderKey Order 목록 보유" (@($lifeSkillMenuTable[$orderKey].Order).Count -ge 8) 'True'
}
Assert-Case '테이블: daily Order 가 실제 목록 순서(물 3번째)' ([string]$lifeSkillMenuTable['daily'].Order[2]) '물'
# 진행 차단 모달 처리 (준비물 부족 = 조건부 정지 / 오류 팝업 = 닫고 계속)
Assert-Case '배선: 차단 모달 소함수 + 메뉴 루프 배선' `
  (($workerText -match 'function Close-LifeBlockingDialog') -and
   ($workerText -match '\$dialogState = Close-LifeBlockingDialog -Game \$Game') -and
   ($workerText -match "if \(\`$dialogState -eq 'material'\)[\s\S]{0,300}exit 4")) 'True'
# 서버 연결 끊김 (2026-08-06 라운드 4: 끊긴 채 3회차가 각 600초 소진 → 가방 가득 오인)
Assert-Case '배선: 서버 연결 끊김 감지 → 메뉴/대기 양쪽에서 즉시 정지' `
  (([regex]::Matches($workerText, "-eq 'disconnected'\) \{").Count -ge 2) -and
   ($workerText -match "게임 서버 연결이 끊어졌습니다 - 재접속 후 다시 시작")) 'True'
Assert-Case '배선: 대기 루프는 퀘스트 미표시 또는 5회차마다 모달 확인 (모달 뒤 트래커 대비)' `
  ($workerText -match "if \(\`$questState -ne 'present' -or \(\`$waitPollCount % 5\) -eq 0\)") 'True'
# 리뷰 4차 리뷰 반영 계약
Assert-Case '배선: 초기 퀘스트 판정 전에 연결 끊김 확인' `
  ($workerText -match "if \(\(Close-LifeBlockingDialog -Game \`$Game\) -eq 'disconnected'\)[\s\S]{0,900}\`$initialState = 'unknown'") 'True'
Assert-Case '배선: 퀘스트 생성 실패 직후에도 disconnected 처리' `
  ($workerText -match "\`$questFailDialog = Close-LifeBlockingDialog[\s\S]{0,300}-eq 'disconnected'") 'True'
Assert-Case '배선: 드래그 mouse-up 은 finally + 이동 검증' `
  (($workerText -match 'finally \{\s*\r?\n\s*\[HoneyNogiInput\]::mouse_event\(0x0004') -and
   ($workerText -match '\$dragMoved = \$true')) 'True'
Assert-Case '배선: 모달 닫기 버튼은 하단 밴드 우선 + 예비 좌표는 팝업 확정 후에만' `
  (($workerText -match '\$buttonBand = @\(400, 560, 480, 120\)') -and
   ($workerText -match 'if \(\$closePoint\) \{\s*\r?\n\s*Click-ScreenPoint')) 'True'
Assert-Case '배선: 최상단 정렬/탐색 스크롤 직전 deadline 재검사' `
  ([regex]::Matches($workerText, '\(Get-Date\) -gt \(Get-LifeCycleDeadline\)').Count -ge 6) 'True'
# 화면에 이미 보이면 스크롤 0회로 즉시 클릭 (2026-08-06 사용자 관찰 - 상단 대상도 매번 정렬)
Assert-Case '배선: 현재 화면 우선 탐색 → 못 찾을 때만 최상단 정렬' `
  (($workerText -match '\$quickScan = Find-LifeTargetScan -Game \$Game -TargetName \$TargetName -Order @\(\$SkillEntry\.Order\)') -and
   ($workerText -match '스크롤 없이 선택합니다') -and
   ($workerText -match 'if \(\$null -eq \$targetRowY\) \{[\s\S]{0,400}\$topRows = @\(\$quickScan\.Rows\)')) 'True'
# 이미 최상단이면 정렬 드래그 0회 (사용자 지적: 최상단에서도 확인 목적으로 2번씩 끌던 낭비.
# 2026-08-12: 이름 단독 근거 → Test-LifeListAtTop(이름+앵커 기하)으로 교체 - 첫 항목이
# '과D테'로 깨지는 창에서 매 회전 헛드래그 1회(~2초)가 나던 실사고 대응)
Assert-Case '배선: 최상단 판정(이름+기하)이 정렬 생략과 도달 조기 종료 양쪽에 배선' `
  (($workerText -match '\$alreadyAtTop = Test-LifeListAtTop -Rows \$topRows -Order @\(\$SkillEntry\.Order\)') -and
   ($workerText -match '목록이 이미 최상단입니다 - 정렬 생략') -and
   ($workerText -match 'if \(Test-LifeListAtTop -Rows \$topRows -Order @\(\$SkillEntry\.Order\)\) \{ \$topRowsKey = \$currentTopKey; break \}')) 'True'
Assert-Case '배선: 탐색은 목록 끝 도달 판정 + 안전 상한 12회 (고정 회수 아님)' `
  (($workerText -match 'while \(\$scrollStep -lt 11\)') -and
   ($workerText -match 'if \(\$lastScrollSent -and \(\$rowsKey -eq \$previousRowsKey\)\)')) 'True'
# 2차 교차 리뷰 반영 계약
Assert-Case '배선: 스크롤 수행 여부 반환 + 끝 판정에 반영' `
  (($workerText -match 'function Invoke-LifeListScroll[\s\S]{0,6000}return \$true') -and
   ($workerText -match '\$lastScrollSent = \[bool\]\(Invoke-LifeListScroll -Game \$Game -Steps -1\)')) 'True'
Assert-Case '배선: 탐색 마지막 회차 휠 생략' ($workerText -match 'if \(\$scrollStep -eq 11\) \{ break \}') 'True'
Assert-Case '배선: 상세 wrong 확정은 두 스케일 합의 (wrongCount 2)' ($workerText -match 'if \(\$detailWrongCount -ge 2\)') 'True'
# 메뉴 시퀀스 내부 한도 (3차 교차 리뷰: 한도 초과 후 클릭 진행 금지 - 특히 찾기 입력).
# 2026-09-09: 스냅숏 파라미터를 없애고 헬퍼 직접 호출로 바꿨습니다 (시퀀스 안의 양보 반영)
Assert-Case '배선: 메뉴 시퀀스 내부 한도 검사 4곳+ (헬퍼 경유)' `
  ((-not ($workerText -match 'Invoke-LifeMenuSequence[^\r\n]+-Deadline')) -and
   (([regex]::Matches($workerText, '\(Get-Date\) -gt \(Get-LifeCycleDeadline\)')).Count -ge 4)) 'True'
Assert-Case "배선: '가까운 위치 찾기' 링크는 글자 탐색으로만 클릭 (고정 좌표 폴백 금지)" `
  (($workerText -match 'Select-LifeFindNearestWord -Words \$linkWords') -and
   ($workerText -match "링크를 찾지 못했습니다 - 이번 회전 중단") -and
   (-not $workerText.Contains('ptLifeFindNearest'))) 'True'
Assert-Case '배선: 링크 클릭 직전 deadline 재검사 (OCR/전면화 시간 반영)' `
  ($workerText -match 'Select-LifeFindNearestWord[\s\S]{0,6000}\(Get-Date\) -gt \(Get-LifeCycleDeadline\)[\s\S]{0,2600}Click-GamePoint -Game \$Game -ReferenceX \(\[int\]\$linkWord\.X\)') 'True'
# 2026-09-09: 그 사이에 양보 게이트가 들어가므로, **양보 뒤 갱신된 좌표**로 클릭하는지를 따로 못 박습니다
# (리뷰 P2 - 공통 라벨 게이트가 다른 대상 팝업도 통과시켜 옛 좌표로 눌렀음)
Assert-Case '배선: 양보 후 링크 좌표 갱신 뒤 그 좌표로 클릭' `
  (($workerText -match 'if \(\$null -ne \$script:lifeYieldLinkPoint\) \{ \$linkWord = \$script:lifeYieldLinkPoint \}[\s\S]{0,400}Click-GamePoint -Game \$Game -ReferenceX \(\[int\]\$linkWord\.X\)') -and
   ($workerText -match '\$script:lifeYieldLinkPoint = \$yieldLinkWord')) 'True'
# 링크 클릭 후 고정 1500ms 는 제거 (2026-08-12): 생성 확인 루프가 첫 판독 전에 또 1500ms 를
# 자는 이중 대기였음 - present 2회 계약과 판독 간격은 루프 쪽이 그대로 담당
# v2.1.7: 링크 클릭 뒤에 전송 확인 분기(생략이면 사이클 실패)가 들어감 - 고정 대기(Start-Sleep)는 여전히 없음
Assert-Case '배선: 링크 클릭 후 고정 대기 없음 (생성 확인 루프 선행 대기가 담당)' `
  ($workerText -match 'Click-GamePoint -Game \$Game -ReferenceX \(\[int\]\$linkWord\.X\) -ReferenceY \(\[int\]\$linkWord\.Y\)\r?\n(?:[^\r\n]*\r?\n)*?\s*return \$true') 'True'
# 클릭 ~ return $true 구간에 고정 대기가 없어야 함 (구간을 잘라내 검사 - 함수 밖 Start-Sleep 오탐 방지)
$lifeLinkSegment = [regex]::Match($workerText, 'Click-GamePoint -Game \$Game -ReferenceX \(\[int\]\$linkWord\.X\)[\s\S]{0,900}?return \$true').Value
Assert-Case '배선: 링크 클릭 후 Start-Sleep 없음 (이중 대기 제거 계약)' `
  (($lifeLinkSegment.Length -gt 0) -and (-not $lifeLinkSegment.Contains('Start-Sleep'))) 'True'
# 문자열 존재만 보면 조건을 $false 로 바꾸는 변이를 놓칩니다 (2026-09-09 변이 검증 적발) - 조건까지 단언
Assert-Case '배선: 링크 클릭이 전송되지 않으면 퀘스트 확인으로 넘어가지 않음' `
  ([bool]($workerText -match 'if \(-not \$script:lastClickPerformed\) \{(?:\s*#[^\r\n]*)*\s*if \(\$script:lastClickSkipReason -eq ''user-active''\) \{ \$script:lifeMenuYielded = \$true \}\s*\r?\n\s*Write-RunLog "\[생활\] ''가까운 위치 찾기'' 클릭이 전송되지 않았습니다[\s\S]{0,200}?return \$false')) 'True'
Assert-Case '배선: 상세 unreadable 2회는 행 매칭 근거로 진행 (오클릭 확정 아님)' `
  ($workerText -match 'if \(\$detailUnreadableCount -ge 2\)') 'True'
# 격자 신뢰도 계약 (라운드 6 + 2026-08-12 개정): order-strong 만 즉시 통과. 약한 order 는
# 즉시 거부 대신 '클릭 프레임의 링크 제목 = 목표의 제목 전용 이형 정확 일치' 게이트로 이관
# (동 광맥 실사고: 상세 판독이 제목을 통째로 놓치는 창에서 order 회전 전패 → 조건부 정지.
# 링크 판독의 '도과DH'는 성공 회전 3회 전부 관측된 작동 증거)
Assert-Case '배선: 약한 추론(order)은 링크 제목 게이트로 이관 (즉시 수용 금지)' `
  (($workerText -match "if \(\`$targetRowSource -eq 'order'\) \{[\s\S]{0,1800}\`$requireLinkTitleMine = \`$true") -and
   ($workerText -match "if \(\`$targetRowSource -eq 'order-strong'\)[\s\S]{0,400}\`$detailOk = \`$true")) 'True'
Assert-Case '배선: 링크 제목 게이트 - 명시 이형 판정으로만, 불일치 시 회전 중단' `
  (($workerText -match 'if \(\$requireLinkTitleMine\) \{\s*\r?\n\s*if \(-not \(Test-LifeTitleExplicitVariant -Title \$linkTitle -TargetName \$TargetName\)\)[\s\S]{0,400}return \$false') -and
   ($workerText -match '등록 이형과 일치하지 않습니다')) 'True'
Assert-Case '배선: 게이트 플래그는 상세 검증 시작 시 항상 초기화' `
  ($workerText -match '\$requireLinkTitleMine = \$false') 'True'
Assert-Case '배선: 모달 닫기 실패 시 예비 좌표 2곳 시도 + 닫힘 재확인' `
  (($workerText -match '닫기 버튼 글자를 못 읽어 실측 좌표로') -and
   ($workerText -match 'Click-GamePoint -Game \$Game -ReferenceX 636 -ReferenceY 453')) 'True'
# 다른 대상 퀘스트가 남아 새 퀘스트 생성이 막히는 게임 제약 (라운드 7 실측)
# ★ 10차: 8차에서 고친 '채집 **도중** 준비물 소진 → 즉시 exit 4' 계약에 테스트가 없어
#   되돌려도 전부 통과했습니다. 되돌리면 수량이 안 늘어나는 채로 진행 없음 한도(기본 600초)를
#   태운 뒤 "'진행 없음(초)'를 늘려 주세요"라는 **정반대 안내**로 끝납니다.
Assert-Case '배선: 채집 대기 중 준비물 소진은 즉시 조건 정지(품목 안내 포함)' `
  ([bool]($workerText -match "(?s)\`$waitDialogState -eq 'material'[\s\S]{0,120}?\[완료\] \`$\(Get-LifeMissingItemGuide[\s\S]{0,160}?exit 4")) 'True'
Assert-Case '배선: 준비물 소진을 continue 로 흘려보내지 않는다' `
  ([bool]($workerText -match "(?s)\`$waitDialogState -eq 'material'[\s\S]{0,400}?exit 4[\s\S]{0,200}?\`$waitDialogState -ne 'none'")) 'True'
Assert-Case '배선: 잔여 타 대상 퀘스트면 재시도 대신 안내 정지' `
  ($workerText -match '\$leftoverIsOther[\s\S]{0,300}다른 채집 퀘스트가 진행 중이라[\s\S]{0,120}exit 4') 'True'
# 시작 시점에 다른 대상 채집이 진행 중이면 메뉴를 아예 열지 않는다 (사용자 실기 관찰:
# 이동 중인데 다른 대상을 눌러 진행 중인 채집을 방해)
# 트래커가 잠깐 가려져 '없음'으로 오판하면 남의 채집을 방해 (2026-08-07 사용자 지적)
# 2026-08-22 개정: 전면화+0.7초는 '이미 전면이 아닐 때만' (연속 사이클 정상 상태는 항상
# 전면이라 매번 낭비였음 - 실제 전환 시에만 안정 대기 유지). 2026-12-27: 다른 창을 쓰는 중이면 손을 뗀 뒤에 올림 (Confirm-LifeGameFront)
Assert-Case '배선: 초기 퀘스트 확인은 앞 창 확인 + 확정될 때까지 판독 (present 우선, 로딩 대기)' `
  (($workerText -match '\r?\n\s*\[void\]\(Confirm-LifeGameFront -Game \$Game\)\s*\r?\n\s*\$initialState = ''unknown''') -and
   # 거리 상한 대신 **순서**로 봅니다. 주석이 늘 때마다 숫자를 올려야 하는 단언은 결국
   # 느슨해지고(7차에 실제로 터짐), 여기서 지키려는 계약은 '같은 루프 안에서 present 를
   # 확정한다' 이지 '몇 글자 안에' 가 아닙니다.
   ($workerText.IndexOf('while ($initialProbes -lt 20)') -ge 0 -and
    $workerText.IndexOf("if (`$probeState -eq 'present') { `$initialState = 'present'; break }") -gt
      $workerText.IndexOf('while ($initialProbes -lt 20)')) -and
   ($workerText -match '맵 이동/로딩 추정')) 'True'
# 캡처 실패·팝업 정리 회차는 판독 예산(20회)을 소모하면 안 됩니다 - 소모하면 잠깐의 화면 정지가
# 예산을 다 태우고 'unknown' 인 채 메뉴를 열어 진행 중인 채집을 방해합니다 (2026-08-07 감사)
Assert-Case '배선: 초기 확인 예산은 실제 판독에서만 소모' `
  ([bool]($workerText -match '\$initialProbes\+\+\s*\r?\n\s*\$probeState = Get-LifeQuestState')) 'True'
Assert-Case '배선: 이전 채집 대기 예산도 실제 판독에서만 소모' `
  ([bool]($workerText -match 'while \(\$otherWaitProbes -lt 60\)')) 'True'
# 로딩 화면(unknown)을 '없음'으로 세면 이동 중 다른 대상을 누름 (2026-08-07 사용자 지적)
Assert-Case '배선: 소멸 판정은 absent 일 때만 카운트 (로딩 unknown 은 보류)' `
  (($workerText -match "if \(\`$otherProbe -ne 'absent'\) \{") -and
   ($workerText -match '소멸 판정 보류')) 'True'
# 판독 전 전면화 검증 (다른 창이 트래커를 가리면 완료 오판 - 2026-08-07 사용자 지적)
# 다른 창이 게임을 덮으면 판독은 남의 창 글자를, 클릭은 엉뚱한 곳을 향함 (2026-08-07 실사고)
# 전면화는 '퀘스트가 안 읽혔을 때만' (읽히면 게임 화면이라는 증거 - 사용자 지시)
Assert-Case '배선: 판독 먼저 → 안 읽혔고 퀘스트 칸이 덮였을 때만 전면화 후 재판독 → 그래도 안 되면 unknown' `
  ($workerText -match 'function Get-LifeQuestState[\s\S]{0,2200}Test-LifeQuestFragments[\s\S]{0,1400}if \(-not \(Test-GameForeground -Game \$Game\) -and \(Test-LifeQuestAreaCovered -Game \$Game\)\) \{\s*\r?\n\s*if \(-not \(Confirm-LifeGameFront -Game \$Game\)\) \{ return ''unknown'' \}[\s\S]{0,2200}if \(Test-HomeEndEscHud -Game \$Game\) \{ \$script:lifeQuestStateEvidence\.Hud = ''HUD 보임''; return ''absent'' \}') 'True'
# 2026-08-14 실사고 대응: 소멸 판정에 실제 쓰인 판독 원문을 보존·기록한다 (재발 시 원인 확정용)
Assert-Case '배선: 소멸 판정 근거 보존 (판정 원문 로그 + 1회차 캡처)' `
  (($workerText -match '\$script:lifeQuestStateEvidence = @\{ Narrow') -and
   ($workerText -match '소멸 판정 \{0\}/3') -and
   ($workerText -match "if \(\`$absentStreak -eq 1\) \{ Write-LifeDiagnostics -Game \`$Game -Context '소멸 판정 근거' -CaptureOnly -FilePrefix 'questgone' \}")) 'True'
Assert-Case '배선: 있음 · 없음을 읽으면 이어서 안 보인 셈을 비움' `
  ('{0}/{1}' -f [regex]::Matches($workerText, '\$absentStreak = 0\r?\n\s*\$hiddenScreen\.HiddenReads = 0\r?\n').Count, [regex]::Matches($workerText, '\$absentStreak\+\+\r?\n\s*\$hiddenScreen\.HiddenReads = 0\r?\n').Count) '1/1'
# 정리 네 가지(팝업 · 주간 창 · 공지 · 막는 창)와 퀘스트를 읽은 회전이 모두 그 사이라, 어느 것이 끼어도 '방금 넘긴 화면' 이 비어 있습니다
Assert-Case "배선: 방금 넘긴 화면은 팝업 정리 바로 앞에서 떼어 두고, '모름' 까지 온 회전에만 되돌림" `
  ('{0}/{1}/{2}' -f [regex]::Matches($workerText, '\$passedScreen = \$hiddenScreen\.Last; \$hiddenScreen\.Last = ''''\r?\n\s*if \(Invoke-PurchasePopupSweep -Game \$Game -LeaveAttendance\) \{ continue \}\r?\n').Count,
    [regex]::Matches($workerText, '\$hiddenScreen\.Last = \$passedScreen\r?\n\s*Step-LifeHiddenScreen -Game \$Game -State \$hiddenScreen\r?\n').Count, [regex]::Matches($workerText, '\$hiddenScreen\.Last\b').Count) '1/1/3'
Assert-Case '배선: 출석 완료 화면을 남겨 두라는 정리 호출은 캐는 고리 한 곳 (다른 곳에는 그 화면을 넘겨 줄 것이 없음 · 스윕이 스스로를 다시 부르며 받은 값을 넘기는 줄은 뺌)' `
  ([regex]::Matches($workerText, 'Invoke-PurchasePopupSweep -Game \$[Gg]ame -LeaveAttendance(?!:\$LeaveAttendance\b)').Count) 1
# 부르는 곳 9: 메뉴 시작 1 · 누르기 앞 5(위의 '{ return $false }' 꼴) · 퀘스트 판독 1 · 채집 시작 1 · '없음' 확인 함수 1. 그 함수를 부르는 곳 3: 시작 확인 · 다른 대상 · 완료 (2026-12-27 '다른 창' 설계 나36 · 나38)
Assert-Case "배선: 누르기 앞 · 퀘스트 판독 · 채집 시작 · '없음' 확인의 앞 창 확인은 소함수 하나 (앞 창 확인의 정의/부르는 곳 · '없음' 확인의 정의/부르는 곳)" `
  ('{0}/{1} · {2}/{3}' -f [regex]::Matches($workerText, '(?m)^function Confirm-LifeGameFront \{').Count, [regex]::Matches($workerText, 'Confirm-LifeGameFront -Game \$Game').Count,
    [regex]::Matches($workerText, '(?m)^function Confirm-LifeQuestAbsent \{').Count, [regex]::Matches($workerText, 'Confirm-LifeQuestAbsent -Game \$Game').Count) '1/9 · 1/3'
# 판독 중에는 전면화하지 않되(가려지지도 않았는데 게임이 튀어나옴), '완료를 확정하는
# 순간'에만 전면 여부를 확인합니다 - 이미 전면이면 아무 동작 없음 (2026-08-07 사용자 지적)
# 셋 다 그 확인의 답을 씁니다 - 못 올린 것을 버리고 정하면 작은 창이 퀘스트 글만 덮은 판을 다 캔 것으로 셉니다 (2026-12-27 구현 리뷰)
Assert-Case '배선: 완료 · 다른 대상 · 시작 확인은 정하기 직전에만 앞 창 확인 + 재판독 (그 답으로 정함)' `
  (($workerText -match "if \(\`$absentStreak -ge 3\) \{\s*\r?\n[\s\S]{0,500}\`$confirmedState = Confirm-LifeQuestAbsent -Game \`$Game\s*\r?\n\s*if \(\`$confirmedState -ne 'absent'\) \{[\s\S]{0,400}완료 판정 취소") -and
   ($workerText -match "if \(\`$otherProbe -eq 'absent' -and \`$otherGoneStreak -ge 2\) \{ \`$otherProbe = Confirm-LifeQuestAbsent -Game \`$Game \}") -and
   ($workerText -match "if \(\`$probeState -eq 'absent' -and \`$initialAbsentProbe -ge 1\) \{ \`$probeState = Confirm-LifeQuestAbsent -Game \`$Game \}")) 'True'
Assert-Case "배선: 시작할 때 다른 대상이면 '끝나기를 기다립니다' 안내 로그가 있음 (안 끝나면 멈추는 것은 위 흉내 resume-other-stuck 이 봄)" `
  ($workerText -match '다른 대상의 채집이 진행 중입니다[\s\S]{0,200}끝나기를 기다립니다') 'True'
# 소멸 확정도 연속 3회 (1회 판독 확정은 트래커 가림에 그대로 당함 - 2026-08-07 실기)
Assert-Case '배선: 타 대상 채집 소멸 판정은 연속 3회 확인' `
  (($workerText -match '\$otherGoneStreak = 0') -and
   ($workerText -match 'if \(\$otherGoneStreak -ge 3\) \{ \$otherQuestGone = \$true; break \}')) 'True'
# 대기 중 남은 수량 표시 + 확인 간격 3초 (사용자 요청: 9/10 이면 곧 끝나는 걸 알 수 있게)
Assert-Case '배선: 이전 채집 대기 중 수량 로그 + 3초 간격' `
  (($workerText -match '이전 채집 진행 중: \$otherCount') -and
   ($workerText -match 'while \(\$otherWaitProbes -lt 60\)[\s\S]{0,200}\$seenMidway = Wait-LifeNextRead -Game \$Game -AbsentStreak \(\[ref\]\$otherGoneStreak\)')) 'True'
Assert-Case '배선: gatherWaitSeconds 계약 600(60~3600)' ($workerText.Contains("@('life', 'gatherWaitSeconds') 600 60 3600")) 'True'
Assert-Case "배선: [설정] 스냅샷에 'life' 섹션 포함" ($workerText.Contains("'huntingGround', 'life', 'etc', 'timeoutsSeconds'")) 'True'
# 2026-12-27 '다른 창' 설계 다7: 가려졌을 때 게임을 올리기까지의 초도 그 줄에 남음 (제보 로그만으로 60인지 바꾼 값인지 봄). 줄을 적는 고리를 워커에서 그대로 잘라 돌립니다
$settingsLineLoops = @([System.Management.Automation.Language.Parser]::ParseInput($workerText, [ref]$null, [ref]$null).FindAll({ param($node)
      ($node -is [System.Management.Automation.Language.ForEachStatementAst]) -and ($node.Variable.Extent.Text -ceq '$sectionName') -and $node.Body.Extent.Text.Contains('[설정] ${sectionName}: ') }, $true))
Assert-Case '배선: [설정] 섹션 줄을 적는 고리 1곳' $settingsLineLoops.Count '1'
if ($settingsLineLoops.Count -eq 1) {
  & {
    $settingsLineLog = New-Object System.Collections.Generic.List[string]
    function Write-RunLog { param([string]$Message) $settingsLineLog.Add($Message) }
    $config = [pscustomobject]@{ life = [pscustomobject]@{ skill = 'daily' }; focus = [pscustomobject]@{ '_설명' = '설명 글'; refocusEverySeconds = 8; '_onlyWhenUserIdleSeconds' = '설명 글'; onlyWhenUserIdleSeconds = 60 } }
    . ([scriptblock]::Create($settingsLineLoops[0].Extent.Text))
    Assert-Case '[설정] 줄: 있는 섹션만 차례대로 · focus 는 맨 끝 · 설명 글은 뺌' ($settingsLineLog -join ' / ') '[설정] life: {"skill":"daily"} / [설정] focus: {"refocusEverySeconds":8,"onlyWhenUserIdleSeconds":60}'
  }
}
Assert-Case '배선: 생성 확인 present 2회 요구' ($workerText.Contains('$presentCount -ge 2')) 'True'
Assert-Case '배선: 소멸 확정 absent 3연속 요구' ($workerText.Contains('$absentStreak -ge 3')) 'True'
$configJson = Get-Content (Join-Path $projectRoot 'config.json') -Raw -Encoding UTF8 | ConvertFrom-Json
Assert-Case 'config: mainCategory 기본 battle' ([string]$configJson.mainCategory) 'battle'
Assert-Case 'config: life.gatherWaitSeconds 600' ([int]$configJson.life.gatherWaitSeconds) '600'
$guiText = [IO.File]::ReadAllText((Join-Path $projectRoot 'mabinogi_gui.ps1'))
# '채집 대기'는 의미가 바뀐 설정이라 이전 시 보존하지 않고 기본값으로 되돌립니다 (schema 6)
# '가방 가득 시' / '도구 내구도 소진 시' 옵션 제거 (2026-08-08 사용자 판단):
# 두 상황 모두 게임이 스스로 채집을 멈추므로 '계속 진행'이라는 선택지가 성립하지 않고,
# 워커는 이 값을 읽은 적조차 없었습니다 - 고를 수 있게 두면 동작하는 것처럼 오해만 됩니다.
Assert-Case 'GUI: 가방/도구 옵션 컨트롤 없음' `
  ([regex]::Matches($guiText, 'rbLifeBag|rbLifeTool|pnlLifeBag|pnlLifeTool').Count) '0'
Assert-Case 'GUI: config 저장에도 bagFull/toolWorn 없음' `
  ([regex]::Matches($guiText, 'bagFull|toolWorn').Count) '0'
Assert-Case '워커: bagFull/toolWorn 참조 없음 (원래도 안 읽었음)' `
  ([regex]::Matches($workerText, 'bagFull|toolWorn').Count) '0'
Assert-Case '워커: 시작 안내에서 미감지 문구 제거' `
  ([bool]($workerText -match '가방/도구 소진은 아직 감지하지 않습니다')) 'False'
# 준비물 부족 '감지'는 옵션이 아니라 안내이므로 그대로 둡니다 (필요 아이템 이름을 로그에 남김)
# 2026-12-25: 멈추는 글 세 자리(메뉴 앞 · 퀘스트가 안 만들어진 뒤 · 채집 대기 중) 모두 무엇을 사야 하는지를 맨 앞에 둡니다
Assert-Case '워커: 준비물 부족으로 멈추는 글은 세 자리 모두 구매 안내로 시작' `
  ([regex]::Matches($workerText, "Write-RunLog `"\[완료\] \`$\(Get-LifeMissingItemGuide -ItemText \(\[string\]\`$script:lifeMissingItemText\)\) - '\`$lifeTargetName' 채집을 멈춥니다 \(조건부 정지\)`"").Count) 3
Assert-Case 'GUI: 이전 특례로 gatherWaitSeconds 를 600 으로 복귀' `
  ([bool]($guiText -match "\`$usrSchema -lt 6[\s\S]{0,400}\`$def\.life\.gatherWaitSeconds = 600")) 'True'
Assert-Case 'GUI: 되돌림 안내 로그 존재' ([bool]($guiText -match "기본값 600초로 되돌렸습니다")) 'True'
Assert-Case 'GUI: 진행 없음 라벨 (총 시간 아님을 드러냄)' ([bool]($guiText -match "'진행 없음\(초\):'")) 'True'
Assert-Case 'GUI: numGatherWait 기본 600' ($guiText.Contains('$numGatherWait.Value = 600')) 'True'
Assert-Case 'GUI: numGatherWait 최소 60 (워커 계약 일치)' ($guiText.Contains('$numGatherWait.Minimum = 60')) 'True'
# 생활 시작 시 전투 하위 상태(숨겨진 라디오/커스텀 체크) 누출 방지 (2026-08-06 00:06 실기
# 제보: 생활 시작인데 혼합 리스트 안내 표시 - 커스텀 시작 경로도 함께 타던 구멍)
# 2026-08-08 생활 채집 커스텀 신설: 전투 경로는 여전히 생활에서 배제하고, 생활은 '채집 +
# 커스텀' 조합일 때만 별도 플래그로 켭니다 (가공은 리스트가 없어 제외)
Assert-Case 'GUI: 커스텀 시작 판정에 생활 게이트(전투 경로는 여전히 배제)' `
  ([bool]($guiText -match '\$isCustomStart = \(\$isLifeCustomStart -or\s+\(\$rbCustomRepeat\.Checked -and -not \$rbCatHunting\.Checked -and -not \$isLifeStart -and -not \$isEtcStart\)\)')) 'True'
Assert-Case 'GUI: 생활 커스텀은 채집일 때만' `
  ($guiText.Contains('$isLifeCustomStart = ($isLifeStart -and $rbCustomRepeat.Checked -and $rbLifeGather.Checked)')) 'True'
Assert-Case 'GUI: 던전/심층 시작 안내에 생활 게이트 2곳' `
  ((([regex]::Matches($guiText, '\$rbCatDungeon\.Checked -and -not \$isLifeStart')).Count -ge 1) -and
   (([regex]::Matches($guiText, '\$rbCatDeep\.Checked -and -not \$isLifeStart')).Count -ge 1)) 'True'
Assert-Case 'GUI: 혼합 잠금 안내는 생활에서 억제 2곳(잠금/해제)' `
  ([regex]::Matches($guiText, "if \(\`$script:mainCategory -ne 'life'\) \{\s*\r?\n\s*Add-GuiLog").Count) '2'
Assert-Case 'GUI: 생활 시작 전용 안내 존재' ($guiText.Contains('[안내] 채집 자동화: 캐릭터가 필드에 있으면')) 'True'
# 시간 지정 추정치는 기타 전용 클리어 대기입니다 (2026-10-02 생활 확장 - 생활은 진행 없음 한도로 미리 멈추거나 시작을 거부하지 않음).
# 세 값 모두 주석 뺀 함수 사본에서 셉니다 - 옛 줄을 코드에서 지우고 주석에만 남겨도 통과하는 것을 막음 (생활 확장 검토 반영)
$estimateGuiCode = Remove-SourceComments ([string](Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_gui.ps1') -Names @('Get-CycleWaitSecondsForEstimate')))
$timeAllowsGuiCode = Remove-SourceComments ([string](Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_gui.ps1') -Names @('Test-TimeAllowsNextCycle')))
Assert-Case 'GUI: 시간 지정 추정치는 기타 전용 클리어 대기 (진행 없음 한도 참조 0 · 클리어 대기 반환 1 · 기타 옛 식 1)' `
  ('{0}/{1}/{2}' -f ([regex]::Matches($estimateGuiCode, 'numGatherWait')).Count, ([regex]::Matches($estimateGuiCode, 'return \[int\]\$numClearWait\.Value')).Count,
    ([regex]::Matches($timeAllowsGuiCode, '\(Get-Date\)\.AddSeconds\(\(Get-CycleWaitSecondsForEstimate\)\)')).Count) '0/1/1'
Assert-Case 'GUI: 코드 4 사유 폴백에 생활 분기 (숨겨진 전투 라디오 미참조)' `
  ($guiText.Contains('조건 충족으로 정지 - 채집 시간 초과/미지원 항목 등')) 'True'
# 안전 중지 안내가 생활에서도 '던전에서 나오면'이라고 떴습니다 (2026-08-08 사용자 지적).
# 전투는 워커가 결과 화면에서 나가기를 눌러 조기 종료하지만, 생활은 진행 중인 채집을 끝까지 마친 뒤
# GUI 가 다음 사이클을 시작하지 않는 방식입니다(채집을 중간에 버리면 퀘스트만 날아감) - 안내 문구가 그 차이를
# 그대로 말해야 합니다. 단 그 채집이 도중에 끊기면 워커가 다시 캐지 않고 멈춥니다 (2026-12-25 - 위 'cut-safe-stop').
# 2026-08-15 개정: '기타'(냥코인 뽑기) 안전 중지 배선 신설로 elseif etc 분기가 끼었습니다
# (판 종료가 안전 경계 - 상세 가드는 test_nyan_merchant.ps1). 3분기 순서 전체를 단언합니다.
Assert-Case 'GUI: 안전 중지 안내가 대분류별로 갈림 (life/etc/전투 3분기)' `
  ([bool]($guiText -match "if \(\`$script:mainCategory -eq 'life'\) \{[\s\S]{0,300}?이번 채집을 마치면 멈춥니다[\s\S]{0,700}?elseif \(\`$script:mainCategory -eq 'etc'\) \{[\s\S]{0,400}?이번 판을 마치면 멈춥니다[\s\S]{0,400}?\} else \{[\s\S]{0,300}?던전에서 나오는 대로 멈춥니다")) 'True'
Assert-Case 'GUI: 생활 안전 중지 로그가 소요 시간까지 안내' `
  ($guiText.Contains('진행 중인 채집을 끝까지 마친 뒤 다음 사이클을 시작하지 않습니다')) 'True'
Assert-Case 'GUI: 전투 안전 중지 문구는 그대로 유지' `
  ($guiText.Contains('안전 중지 예약: 던전에서 나와 밖이 확인되면 멈춥니다. (버튼을 다시 누르면 취소)')) 'True'
# 설정 그룹 공용 버튼 3개는 양 대분류 모두 아래 가로 1줄 (2026-08-13 시안 확정 - 전투는
# 체크 4개를 가로 2줄로 압축하고 클리어 대기 줄을 자동부활 오른쪽으로 옮김. 크기는 선언부에서 158x28 단일)
# 2026-12-27: 단추 줄 바로 위에 '다른 창에 가려지면, 손을 뗀 지 [60] 초 뒤에 …' 줄이 들어가 단추 줄과 상자 높이가 28씩 내려감 (전투 y 138 · 높이 178 / 생활 84 · 122 / 기타 72 · 110)
Assert-Case 'GUI: 전투도 아래 가로 한 줄(y138, 15/183/351 - 2026-08-13 시안)' `
  ([bool]($guiText -match "else \{\s*\r?\n\s*\`$btnRecommendedWindow\.Location = New-Object System\.Drawing\.Point\(15, 138\)\s*\r?\n\s*\`$btnAlwaysOn\.Location = New-Object System\.Drawing\.Point\(183, 138\)\s*\r?\n\s*\`$btnSave\.Location = New-Object System\.Drawing\.Point\(351, 138\)")) 'True'
Assert-Case 'GUI: 생활 전환 시 아래 가로 한 줄(y84, 15/183/351)' `
  ([bool]($guiText -match "if \(\`$isLife\) \{\s*\r?\n\s*\`$btnRecommendedWindow\.Location = New-Object System\.Drawing\.Point\(15, 84\)\s*\r?\n\s*\`$btnAlwaysOn\.Location = New-Object System\.Drawing\.Point\(183, 84\)\s*\r?\n\s*\`$btnSave\.Location = New-Object System\.Drawing\.Point\(351, 84\)")) 'True'
Assert-Case 'GUI: 버튼 크기 158x28 단일 (구 108x30 잔존 없음)' `
  (($guiText.Contains('$btnSave.Size = New-Object System.Drawing.Size(158, 28)')) -and
   (-not $guiText.Contains('System.Drawing.Size(108, 30)'))) 'True'
Assert-Case 'GUI: 전투 체크 가로 배치 (음식 183,25 / 어시스트 351,25 / 부활 15,52)' `
  (($guiText.Contains('$chkFood.Location = New-Object System.Drawing.Point(183, 25)')) -and
   ($guiText.Contains('$chkAssist.Location = New-Object System.Drawing.Point(351, 25)')) -and
   ($guiText.Contains('$chkRevive.Location = New-Object System.Drawing.Point(15, 52)'))) 'True'
Assert-Case 'GUI: 클리어 대기 줄이 자동부활 오른쪽 (숫자 333,50)' `
  ($guiText.Contains('$numClearWait.Location = New-Object System.Drawing.Point(333, 50)')) 'True'
# 세 대분류의 자리는 패널의 문장(if 기타 / elseif 생활 / else 전투)을 그대로 돌려 봅니다 - 기타의 자리를 보는 시험은 그전에 하나도 없었습니다
$settingsLayoutIfs = @([System.Management.Automation.Language.Parser]::ParseInput($guiText, [ref]$null, [ref]$null).FindAll({ param($node)
      ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ($node.Clauses[0].Item1.Extent.Text -ceq '$isEtc') -and $node.Extent.Text.Contains('$grpSettings.Height = ') }, $true))
Assert-Case 'GUI: 설정 상자의 자리를 정하는 문장 1곳' $settingsLayoutIfs.Count '1'
if ($settingsLayoutIfs.Count -eq 1) {
  Add-Type -AssemblyName System.Drawing
  $settingsLayoutBlock = [scriptblock]::Create($settingsLayoutIfs[0].Extent.Text)
  foreach ($settingsLayoutRow in @(@{ Name = '전투'; Etc = $false; Life = $false; Want = '단추 15,138 183,138 351,138 · 높이 178 · 새 줄 15,110 203,107 265,110 · 저장 안내 353,88' },
      @{ Name = '생활'; Etc = $false; Life = $true; Want = '단추 15,84 183,84 351,84 · 높이 122 · 새 줄 15,56 203,53 265,56 · 저장 안내 350,28' },
      @{ Name = '기타'; Etc = $true; Life = $false; Want = '단추 15,72 183,72 351,72 · 높이 110 · 새 줄 15,44 203,41 265,44 · 저장 안내 350,20' })) {
    $isEtc = $settingsLayoutRow.Etc; $isLife = $settingsLayoutRow.Life
    foreach ($layoutName in 'btnRecommendedWindow', 'btnAlwaysOn', 'btnSave', 'lblSaveInfo', 'lblRaiseIdle', 'numRaiseIdle', 'lblRaiseIdleTail') { Set-Variable -Name $layoutName -Value ([pscustomobject]@{ Location = $null; Size = $null }) }
    $grpSettings = [pscustomobject]@{ Height = 0 }
    . $settingsLayoutBlock
    $layoutSpots = foreach ($layoutControl in $btnRecommendedWindow, $btnAlwaysOn, $btnSave, $lblRaiseIdle, $numRaiseIdle, $lblRaiseIdleTail, $lblSaveInfo) { $(if ($layoutControl.Location) { '{0},{1}' -f $layoutControl.Location.X, $layoutControl.Location.Y } else { '없음' }) }
    Assert-Case "GUI: 설정 상자의 자리 - $($settingsLayoutRow.Name)" ('단추 {0} {1} {2} · 높이 {3} · 새 줄 {4} {5} {6} · 저장 안내 {7}' -f $layoutSpots[0], $layoutSpots[1], $layoutSpots[2], $grpSettings.Height, $layoutSpots[3], $layoutSpots[4], $layoutSpots[5], $layoutSpots[6]) $settingsLayoutRow.Want
  }
}
Assert-Case 'GUI: 저장 안내 라벨도 함께 이동 (버튼 줄과 겹침 방지 - 2026-08-13: 전투는 353,88)' `
  (($guiText.Contains('$lblSaveInfo.Location = New-Object System.Drawing.Point(350, 28)')) -and
   ([regex]::Matches($guiText, '\$lblSaveInfo\.Location = New-Object System\.Drawing\.Point\(353, 88\)').Count -eq 2)) 'True'
# '적용된 설정' 팝업이 시작 게이트와 같은 지원 목록을 보게 (함수 지역 변수였을 때 못 읽어
# 낚시도 지원되는 것처럼 보였습니다 - 2026-08-08)
Assert-Case 'GUI: 지원 스킬 목록이 script 스코프 단일 선언' `
  ([regex]::Matches($guiText, '\$script:lifeSupportedSkillIds = @\(').Count) '1'
Assert-Case 'GUI: 시작 게이트와 팝업이 같은 목록 참조 (+커스텀 추가/시작 게이트)' `
  ([regex]::Matches($guiText, '\$script:lifeSupportedSkillIds -(not)?contains').Count) '4'
Assert-Case 'GUI: 준비 중 안내는 미지원 항목에만' `
  (($guiText.Contains(' - 콘텐츠: 가공 (아직 지원하지 않습니다 - 시작할 수 없음)')) -and
   ([bool]($guiText -match "\`$lifeLines\.Add\('\[생활 설정\]'\)"))) 'True'

exit $fails
