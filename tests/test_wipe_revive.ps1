# 파티 전멸('전멸하였습니다') 자동 재도전 진리표 (2026-07-28 실기 오류 기반)
# 본체: mabinogi_run_once.ps1 Get-DeathInfoFromText (Get-DeathScreenInfo 의 순수 판정부)
# 근거 캡처: error_20260728_h03m27s19.png - 어비스 매우 어려움 파티 전멸 화면.
# 실측 판독(동일 영역·배율 재현): 중앙 '전별하였습LI다 … 재도전하시겠습니)가? …',
# 우하단 '여신상에서'(986,670). 클릭은 워커가 '여신' 버튼을 실제로 찾은 뒤에만 수행.
$ErrorActionPreference = 'Stop'
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
foreach ($definition in Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') `
    -Names @('Get-DeathInfoFromText')) {
  Invoke-Expression $definition
}

function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -eq "$Expect") { "OK   {0}: {1}" -f $Name, $Actual }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $Actual, $Expect; $script:fails++ }
}

function Format-DeathInfo {
  param($Info)
  $remainingText = if ($null -eq $Info.Remaining) { 'null' } else { [string]$Info.Remaining }
  return ('{0}/{1}/{2}' -f [bool]$Info.Dead, $remainingText, [bool]$Info.Wiped)
}

# ── 1. 전멸 화면 (Wiped) - 실측 깨짐 포함 ───────────────────────────────────
$info = Get-DeathInfoFromText -Text '전별하였습LI다 마지막 객프가이어이1서부Ed 재도전하시겠습니)가? 재도전 부함 가능 횟수가 초기한됩니다.'
Assert-Case '전멸: 2026-07-28 실측 전문(전멸→전별 깨짐)' (Format-DeathInfo $info) 'False/null/True'
$info = Get-DeathInfoFromText -Text '전멸하였습니다 마지막 캠프파이어에서부터 재도전하시겠습니까? 재도전 시 부활 가능 횟수가 초기화됩니다.'
Assert-Case '전멸: 온전 판독' (Format-DeathInfo $info) 'False/null/True'
Assert-Case '전멸: 전멸하 조각 단독' ([bool](Get-DeathInfoFromText -Text '전멸하').Wiped) $true
Assert-Case '전멸: 전별하 오독 조각 단독' ([bool](Get-DeathInfoFromText -Text '전별하였').Wiped) $true
Assert-Case '전멸: 재도전하 조각 (질문 문구)' ([bool](Get-DeathInfoFromText -Text '재도전하시겠습니까?').Wiped) $true
Assert-Case '전멸: 공백 섞인 판독도 정규화 후 매칭' ([bool](Get-DeathInfoFromText -Text '재도전 하시겠습니까').Wiped) $true

# ── 2. Wiped 음성 케이스 (오탐 방어 - 리뷰 지적: 클리어 점수표의 '재도전 보너스') ──
$info = Get-DeathInfoFromText -Text '처치완벽한전주권장전투력재도전보너스협동보너스11050201010'
Assert-Case '음성: 클리어 점수표 실측(타 PC) - 재도전 보너스는 비대상' (Format-DeathInfo $info) 'False/null/False'
$info = Get-DeathInfoFromText -Text '처치완벽한전루재도전보너스협동보너스110501010'
Assert-Case '음성: 클리어 점수표 실측(User) - 재도전 보너스는 비대상' (Format-DeathInfo $info) 'False/null/False'
Assert-Case '음성: 재도전 단독(하 없음)은 비대상' ([bool](Get-DeathInfoFromText -Text '재도전').Wiped) $false
Assert-Case '음성: 클리어 문구' ([bool](Get-DeathInfoFromText -Text '화면을 터치해 주세요').Wiped) $false
Assert-Case '음성: 빈 문자열' (Format-DeathInfo (Get-DeathInfoFromText -Text '')) 'False/null/False'
Assert-Case '음성: 부활 가능 횟수 초기화 문구만으로는 Dead 아님(부활[가능]횟수)' `
  ([bool](Get-DeathInfoFromText -Text '재도전 시 부활 가능 횟수가 초기화됩니다').Dead) $false

# ── 3. 개인 행동불능 (Dead - 기존 규칙 회귀 가드) ───────────────────────────
$info = Get-DeathInfoFromText -Text '남은 부활 횟수 3/3'
Assert-Case '행동불능: 남은 부활 횟수 3/3' (Format-DeathInfo $info) 'True/3/False'
$info = Get-DeathInfoFromText -Text '행동불능 부활 제한 구역입니다 남은 부활 횟수 0/6'
Assert-Case '행동불능: 남은 횟수 0 (여신상 전환 조건)' (Format-DeathInfo $info) 'True/0/False'
$info = Get-DeathInfoFromText -Text '남은 부활'
Assert-Case '행동불능: 숫자 소실 시 Remaining null' (Format-DeathInfo $info) 'True/null/False'
Assert-Case '행동불능: 부활횟수 조각' ([bool](Get-DeathInfoFromText -Text '부활횟수 2/6').Dead) $true

# ── 3a. 남은 횟수가 '기3' 으로 읽히면 2 (2026-12-23) ─────────────────────────
# 1272 창에서 '2/3' 이 '기3' 으로 읽힙니다(또렷한 그림 11장 가운데 10장). 저장 그림 6,949장에서 이 꼴로 읽힌 것은 14장이고 모두 실제 2/3 이었습니다.
# 0 으로 읽는 조건은 넓히지 않습니다 - 살아날 수 있는데 거점으로 돌아가는 쪽이 가장 나쁩니다. '지어낸 글' · '오려 붙인 그림' 이라고 적지 않은 것은 실제 그림에서 읽힌 그대로입니다.
foreach ($countRow in @(
    @{ Text = '6H 도-느 0 0 百 0 부학 제한 구역입니다. 남은 부활 횟수 기3'; Expect = 'True/2/False'; Note = "'기3' 은 2" },
    @{ Text = '6H -느356 0 0 百 0 부할 제한 구역입니다. 남은 부활 것수 기3'; Expect = 'True/2/False'; Note = "'횟' 이 '것' 으로 깨져도 2" },
    @{ Text = '도 남은부활헛수기3 !!'; Expect = 'True/2/False'; Note = '막 떠오르는 순간의 2/3' },
    @{ Text = '6H 도-느 부할 제한 구역입니다. 남은 부활 횟수 기2'; Expect = 'True/2/False'; Note = '2/2 (2 를 오려 붙인 그림에서 읽힌 글)' },
    @{ Text = '0 0 百 0 4 부할 체한 구역입니다. 교}E|의 남은 부활 횟수 기6'; Expect = 'True/2/False'; Note = '파티 2/6 (2 를 오려 붙인 그림에서 읽힌 글)' },
    @{ Text = '남은 부활 횟수 기3. 0/3'; Expect = 'True/0/False'; Note = '숫자/숫자 가 있으면 그것이 먼저 (지어낸 글)' },
    @{ Text = '여기3 남은 부활 횟수'; Expect = 'True/null/False'; Note = "횟수 자리가 아닌 '기3' 은 보지 않음 (지어낸 글)" },
    @{ Text = '남은 부활 횟수 기'; Expect = 'True/null/False'; Note = "뒤에 숫자가 없는 '기' 는 보지 않음 (지어낸 글)" },
    @{ Text = '남은 부활 횟수 0 0'; Expect = 'True/null/False'; Note = '막 떠오르는 순간의 0/3 - 0 으로 넘겨짚지 않음' },
    @{ Text = '남은 부활 횟수 06'; Expect = 'True/null/False'; Note = '막 떠오르는 순간의 0/3 - 붙어 읽힌 꼴' },
    @{ Text = '행동불능 나으 曰'; Expect = 'True/null/False'; Note = '바뀐 화면에서 횟수 줄이 잘린 글 - 쓰러진 것만 앎' })) {
  Assert-Case "횟수: $($countRow.Note)" (Format-DeathInfo (Get-DeathInfoFromText -Text $countRow.Text)) $countRow.Expect
}

# ── 3b. 무제한형 사망 (2026-08-11 타 PC 제보 + 사용자 전수 캡처) ─────────────
# 부활 제한이 **없는** 구역(심층던전·일반 던전 실측)에는 '남은 부활 횟수' 줄이 아예 없고
# '당신은 이 세계에서 죽지 않습니다 / 다만 지금은 움직일 수 없을 뿐입니다' 로 나옵니다.
# 기존 조각이 하나도 없어 Dead 로 안 잡혔고, 자동 부활이 통째로 죽어 클리어 대기 600초를
# 그대로 태운 뒤 회차가 실패했습니다(제보 03:23 입장 → 03:33 초과, 부활 시도 로그 0건).
# 아래는 **실측 판독 원문**입니다 (그때 읽던 칸 (500,160,290,120)·s3·ko - 2026-12-23 부터 높이 140).
$info = Get-DeathInfoFromText -Text '6H도-느당신은미세기ICⅡ서죽지않습니다.다만天l금은딥식일수없을뿐입니다.'
Assert-Case '무제한형: 실측 던전 00:09 (죽지+않습니다)' (Format-DeathInfo $info) 'True/null/False'
$info = Get-DeathInfoFromText -Text '6H도-느00百0당신은미세계에서죽지않습니다.다만치금은딥식일수없을뿐입니다.'
Assert-Case '무제한형: 실측 던전 00:13 (캠프파이어 버튼 화면)' (Format-DeathInfo $info) 'True/null/False'
# ★ 제보 캡처는 중앙 문구가 **통째로 깨져** 의미 조각이 하나도 안 남았습니다.
#   '행동불능'의 실측 깨짐 별칭 '6H도-느' 로만 잡힙니다 (7장 × 배율 2~6 공통).
$info = Get-DeathInfoFromText -Text "6H도-느「팀&크미국지뇨'亡LI다.다인치二'"
Assert-Case '무제한형: 실측 심층 03:33 (중앙 전파괴 - 별칭으로만 잡힘)' (Format-DeathInfo $info) 'True/null/False'
# 제한형 실측도 그대로 통과해야 합니다 (회귀 가드)
$info = Get-DeathInfoFromText -Text '6H도-느00百0부할제한구역입니다.남은부활횟수3/3'
Assert-Case '제한형: 실측 어비스 23:52 (개인 3/3)' (Format-DeathInfo $info) 'True/3/False'
$info = Get-DeathInfoFromText -Text '6H도~느00百0부활제한구역입니다.üEl의남은부활횟수4/6'
Assert-Case '제한형: 실측 어비스 23:58 (파티 4/6)' (Format-DeathInfo $info) 'True/4/False'
$info = Get-DeathInfoFromText -Text '전별하였百LI다01지막객프파이어에서부터재도전하人l겠습니까?재도전가능횟수가초기호}팀LI다.'
Assert-Case '전멸: 실측 00:06 (캠프파이어 버튼 화면)' (Format-DeathInfo $info) 'False/null/True'

# ★ 위 세 실측은 전부 '6H도-느' 로 시작해서 **별칭만으로도** 잡힙니다. 그래서 의미 조합을
#   지워도 통과합니다(2026-08-11 변이 검증에서 이 구멍이 드러남). 두 신호가 각각 제 몫을
#   하는지 보려면 **한쪽만 있는 입력**이 필요합니다.
#   '행동불능'이 다른 형태로 깨지거나 아예 안 읽히는 화면은 의미 조합만 남습니다.
$info = Get-DeathInfoFromText -Text '당신은이세계에서죽지않습니다.다만지금은움직일수없을뿐입니다.'
Assert-Case '무제한형: 별칭 없이 의미 조합만으로 잡힌다' (Format-DeathInfo $info) 'True/null/False'
$info = Get-DeathInfoFromText -Text '헤도느당신은이세계에서죽지않습니다.'
Assert-Case '무제한형: 별칭이 다르게 깨져도 죽지+않습니다로 잡힘' (Format-DeathInfo $info) 'True/null/False'
$info = Get-DeathInfoFromText -Text '다만지금은움직일수없을뿐입니다.'
Assert-Case '무제한형: 둘째 줄만 남아도 수없+뿐입니다로 잡힘' (Format-DeathInfo $info) 'True/null/False'
# 반대로 별칭만 남고 의미 문구가 통째로 깨진 경우(제보 03:33)도 잡혀야 합니다 - 위 3b 참고

# 음성: 낱말 하나만으로는 Dead 가 아니어야 합니다 (조합 요구 - 오탐 방어)
Assert-Case '음성: 죽지 단독' ([bool](Get-DeathInfoFromText -Text '죽지').Dead) $false
Assert-Case '음성: 않습니다 단독' ([bool](Get-DeathInfoFromText -Text '않습니다').Dead) $false
Assert-Case '음성: 수없 단독' ([bool](Get-DeathInfoFromText -Text '수없').Dead) $false
Assert-Case '음성: 뿐입니다 단독' ([bool](Get-DeathInfoFromText -Text '뿐입니다').Dead) $false
# 별칭을 짧게 줄이면 오탐 여지가 커집니다 - 정확한 형태만 인정 (리뷰 조건)
Assert-Case '음성: 별칭 축약형(6H도)은 비대상' ([bool](Get-DeathInfoFromText -Text '6H도').Dead) $false
Assert-Case '음성: 별칭 일부(도-느)는 비대상' ([bool](Get-DeathInfoFromText -Text '도-느').Dead) $false
# 버튼 어휘는 판정에 쓰지 않습니다 ('나가기'는 다른 화면 판정과 겹침 - 리뷰 지적)
foreach ($btnWord in @('도움요청그만두기', '나가기', '동행부르기', '성장가이드')) {
  Assert-Case "음성: 버튼 어휘 '$btnWord' 는 판정 근거가 아니다" `
    ([bool](Get-DeathInfoFromText -Text $btnWord).Dead) $false
}

# ── 4. 배선 가드 (워커 소스 - 전멸 분기 구조 유지 확인) ─────────────────────
$workerSource = Get-Content -LiteralPath (Join-Path $projectRoot 'mabinogi_run_once.ps1') -Raw -Encoding UTF8
$workerCode = Remove-SourceComments -Text $workerSource   # 주석 뺀 사본 (2026-09-25 - 주석에 인용된 문구가 개수 단언을 흔들지 않게)
Assert-Case '배선: Wiped 를 Dead 보다 먼저 분기' `
  ($workerSource -match 'if \(\$death\.Wiped\) \{[\s\S]{100,6000}\} elseif \(\$death\.Dead\) \{') $true   # 09-25 전멸 분기가 길어져 창 6000
# ★ 2026-08-11: 거점 부활 버튼은 화면에 따라 '여신상에서 부활' 또는 '캠프파이어에서 부활'
#   하나만 있습니다(실측 전멸 2장이 각각). '여신'만 찾으면 캠프파이어 화면에서 못 찾습니다.
#   손실 순서상 **캠프파이어가 여신상보다 유리**하므로(중간 세이브 vs 처음부터) 캠프 우선입니다.
Assert-Case '배선: 거점 부활 탐색이 공용 함수 경유' `
  ([bool]($workerSource -match 'function Find-ReviveAnchorPoint')) $true
$anchorBody = [string](Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') `
  -Names @('Find-ReviveAnchorPoint'))
$anchorCode = (($anchorBody -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
Assert-Case '배선: 캠프파이어를 여신상보다 **먼저** 찾는다' `
  ([bool]($anchorCode -match "@\{ Text = '캠프'[^\r\n]*\}, @\{ Text = '여신'")) $true
Assert-Case "배선: 공통 조각 '부활'로 찾지 않는다(여기서 부활 오클릭 방지)" `
  ([bool]($anchorCode -match "SearchText '부활'")) $false
Assert-Case '배선: 전멸 분기가 공용 탐색을 쓴다' `
  ([bool]($workerSource -match '\$wipeAnchorHit = Find-ReviveAnchorPoint -Game \$Game')) $true
Assert-Case '배선: 개인 거점 부활도 공용 탐색을 쓴다' `
  ([bool]($workerSource -match '\$anchorHit = Find-ReviveAnchorPoint -Game \$Game')) $true
Assert-Case "배선: '여신' 단독 검색이 남아 있지 않다" `
  ([bool]($workerSource -match "-SearchText '여신'")) $false
Assert-Case '배선: 예비 좌표는 전멸 재확인 후에만' `
  ($workerSource -match '\$wipeRecheck = Get-DeathScreenInfo[\s\S]{0,300}if \(\$recheckValid -and \$wipeRecheck\.Wiped\)') $true   # 09-25 재확인도 캡처 유효성 게이트
Assert-Case '배선: 전멸 해제 시 미발견 누적 초기화 (유효 표본에서만 - 2026-09-25)' `
  ($workerCode -match 'if \(\$deathValid -and -not \$death\.Wiped\) \{ \$wipeButtonMisses = 0 \}') $true
# 2026-09-25 부활 상태 머신: 상한·예산 판정은 Resolve-ReviveSample 이 Wiped/Dead 분기보다 **앞에서** 끝냅니다 (진리표는
# test_revive_state_machine). 여기서는 분기 배선만 - 전멸 분기에 자체 상한 비교가 남아 있으면 안 됩니다.
Assert-Case '배선: 상한·예산 판정(Resolve-ReviveSample)이 Wiped/Dead 분기 앞' `
  ($workerCode -match '(?s)\$reviveAction = Resolve-ReviveSample -State \$reviveState[\s\S]{0,2500}if \(\$death\.Wiped\) \{') $true
Assert-Case '배선: 전멸 분기에 옛 상한 비교(reviveCount -ge)가 남아 있지 않다' `
  ([bool]($workerCode -match '\$reviveCount -ge \$reviveMaxPerCycle')) $false
Assert-Case '배선: 전멸 예비 좌표 config 키' `
  ($workerSource -match "wipeStatueRevive'\) @\(986, 670\)") $true

# ── 2026-08-11 ② → 2026-09-25 전송 확인 게이트 (클릭/키가 실제로 나갔을 때만 '보냈다' = Register-ReviveDispatch) ──
# 실측 근거: 13:33 사냥터 실기에서 클릭 생략 + 거짓 로그 기전 확정 (같은 클릭 함수). 계상 자체는 성공 확인 시점(상태 머신).
Assert-Case '배선(②): 전멸 앵커 클릭은 lastClickPerformed 일 때만 전송 종류 기록, 아니면 생략 사유 기록' `
  ([bool]($workerCode -match "(?s)Click-ScreenPoint -X \`$wipeAnchorHit\.Point\.X[\s\S]{0,400}if \(\`$script:lastClickPerformed\) \{ \`$dispatchKind = '전멸 재도전' \} else \{ \`$dispatchSkipReason = \`$script:lastClickSkipReason; \`$dispatchSkipDetail = \`$script:lastClickSkipDetail \}")) $true
Assert-Case '배선(②): 전멸 예비 좌표도 같은 판정' `
  ([bool]($workerCode -match "(?s)ptWipeStatueRevive\[0\][\s\S]{0,300}if \(\`$script:lastClickPerformed\) \{ \`$dispatchKind = '전멸 재도전' \} else \{ \`$dispatchSkipReason = \`$script:lastClickSkipReason; \`$dispatchSkipDetail = \`$script:lastClickSkipDetail \}")) $true
Assert-Case '배선(②): 개인 예비 좌표도 같은 판정' `
  ([bool]($workerCode -match "(?s)ptStatueRevive\[0\][\s\S]{0,300}if \(\`$script:lastClickPerformed\) \{ \`$dispatchKind = '여신상 부활' \} else \{ \`$dispatchSkipReason = \`$script:lastClickSkipReason; \`$dispatchSkipDetail = \`$script:lastClickSkipDetail \}")) $true
Assert-Case '배선(②): 거점 성공 로그·종류 기록은 전송 확인 뒤 (클릭 앞 선기록 제거)' `
  ([bool]($workerCode -match '(?s)Click-ScreenPoint -X \$anchorHit\.Point\.X[\s\S]{0,200}if \(\$script:lastClickPerformed\) \{[\s\S]{0,200}에서 부활 클릭[\s\S]{0,120}\$dispatchKind = "\$\(\$anchorHit\.Name\) 부활"')) $true
Assert-Case '배선(②): R키는 검증 입력 + 성공 시에만 전송 종류 기록' `
  ([bool]($workerCode -match "(?s)if \(Press-KeyVerified -Game \`$Game -VirtualKey \(\[byte\]\`$reviveKey\)[\s\S]{0,200}\`$dispatchKind = '가루 부활'")) $true
Assert-Case '배선(②): 전송 종류 기록은 5곳 (전멸 앵커·전멸 예비·개인 앵커·개인 예비·R) - 위 다섯 단언이 전부' `
  (@([regex]::Matches($workerCode, "\`$dispatchKind = (?:'[^']|`")")).Count) 5
Assert-Case '배선(②): 상태 머신 전송 등록은 dispatchKind 게이트 안 1곳 + 3초 대기 + continue' `
  ([bool]($workerCode -match '(?s)if \(\$dispatchKind\) \{\s*\r?\n\s*Register-ReviveDispatch -State \$reviveState -Kind \$dispatchKind -Now \(Get-Date\) -SettleSeconds \$reviveSettleSeconds[^\r\n]*\r?\n\s*Start-Sleep -Seconds 3\s*\r?\n\s*continue')) $true
Assert-Case '배선(②): Register-ReviveDispatch 호출은 1곳' `
  (@([regex]::Matches($workerCode, 'Register-ReviveDispatch -State \$reviveState')).Count) 1
# 20초 상한 (2026-09-25 - 목록 '조작 생략이 20초 상한을 소모'·'전멸 재도전 커서 미확인 상한 없음' 두 건 통합): 세 경로(전멸/거점/R)가
# Resolve-ReviveDispatchSkip 하나를 공유하고, user-active 는 상한을 세우지 않습니다 (진리표는 test_revive_state_machine).
Assert-Case '배선(②): 20초 초과 throw 는 공용 헬퍼 timeout 판정 뒤 1곳' `
  (@([regex]::Matches($workerCode, '20초 동안 한 번도 전송하지 못했습니다')).Count) 1
Assert-Case '배선(②): throw 직전이 Resolve-ReviveDispatchSkip 의 timeout' `
  ([bool]($workerCode -match "(?s)\`$skipOutcome = Resolve-ReviveDispatchSkip -State \`$reviveState -Reason \`$dispatchSkipReason -Now \(Get-Date\)[^\r\n]*\r?\n\s*if \(\`$skipOutcome -eq 'timeout'\) \{\s*\r?\n\s*throw")) $true
Assert-Case '배선(②): 20초 상한은 헬퍼 안 연속 생략 누적(-ge 20000) 1곳, 호출부에 자체 시계(AddSeconds 20) 없음' `
  ('{0}/{1}' -f (@([regex]::Matches($workerCode, '\$State\.SkipElapsedMs -ge 20000')).Count), (@([regex]::Matches($workerCode, 'AddSeconds\(20\)')).Count)) '1/0'
$skipHelper = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') -Names @('Resolve-ReviveDispatchSkip')))
Assert-Case '배선(②): 헬퍼는 user-active 분기가 경과 누적 앞 (상한 미설정·미전진)' `
  (($skipHelper.IndexOf("-eq 'user-active'") -ge 0) -and ($skipHelper.IndexOf("-eq 'user-active'") -lt $skipHelper.IndexOf('SkipElapsedMs = [double]$State.SkipElapsedMs +'))) $true
Assert-Case '배선(②): 생략 상한은 시도가 있었을 때만 (앵커 미탐 회전은 시계를 돌리지 않음)' `
  ([bool]($workerCode -match '(?s)if \(\$dispatchAttempted\) \{[\s\S]{0,900}Resolve-ReviveDispatchSkip')) $true
Assert-Case '배선(②): 시도 없는 회전은 Register-ReviveNoAttempt 로 연속을 끊는다 (구현 리뷰 P1)' `
  ([bool]($workerCode -match '(?s)\} else \{\s*\r?\n\s*Register-ReviveNoAttempt -State \$reviveState\s*\r?\n\s*\}\s*\r?\n\s*Start-Sleep -Milliseconds 800')) $true
Assert-Case '배선(②): 전멸 예비 좌표 격상 문턱은 클릭이 실제로 나갔을 때만 소모 (생략은 user-active·cursor-not-ready 모두 준비 완료 유지 - 구현 리뷰 2차 병행 검토 P2)' `
  ([bool]($workerCode -match '(?s)Click-GamePoint -Game \$Game -ReferenceX \$ptWipeStatueRevive\[0\] -ReferenceY \$ptWipeStatueRevive\[1\]\s*\r?\n\s*if \(\$script:lastClickPerformed\) \{ \$dispatchKind = ''전멸 재도전'' \} else \{ \$dispatchSkipReason = \$script:lastClickSkipReason; \$dispatchSkipDetail = \$script:lastClickSkipDetail \}\s*\r?\n\s*if \(\$script:lastClickPerformed\) \{ \$wipeButtonMisses = 0 \}')) $true
Assert-Case '배선(②): cursor-not-ready 가 문턱을 되감던 옛 배선 없음 (시도 사이 미탐 2회가 생략 연속을 끊어 20초 상한이 영영 차지 않았음)' `
  ([bool]($workerCode -match "-or \`$dispatchSkipReason -ne 'user-active'\) \{ \`$wipeButtonMisses = 0 \}")) $false
Assert-Case '배선(②): 전멸 미탐 누적을 재확인 앞에서 무조건 0 으로 되돌리지 않는다' `
  ([bool]($workerCode -match '(?s)if \(\$wipeButtonMisses -ge 3\) \{\s*\r?\n\s*\$wipeButtonMisses = 0')) $false
Assert-Case '배선(②): 전멸 재확인도 캡처 유효성(일련번호) 게이트' `
  ([bool]($workerCode -match '(?s)\$recheckSerial = \$script:captureFailSerial\s*\r?\n\s*\$wipeRecheck = Get-DeathScreenInfo -Game \$Game\s*\r?\n\s*\$recheckValid = \(-not \$script:screenCaptureFailing\) -and \(\$script:captureFailSerial -eq \$recheckSerial\)\s*\r?\n\s*if \(\$recheckValid -and \$wipeRecheck\.Wiped\)')) $true

# ── 5. 부활 구간을 소스 그대로 한 회전 돌림 (2026-12-23) ──
# 바뀐 화면에서 못 읽던 0 이 이제 바로 읽힙니다 - 그 0 이 어느 길로 가는지, 못 읽은 채 R키를 보냈으면 읽은 글이 [진단] 줄로 남는지 봅니다.
# 클리어 대기의 부활 구간(if ($reviveEnabled))과 판독 · 상태 함수는 소스에서 꺼내 그대로 쓰고, 화면 글자 · 버튼 찾기 · 입력 · 로그만 모의합니다.
foreach ($definition in Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_run_once.ps1') -Names @('Get-DeathScreenInfo', 'Test-ReviveBlockedNoteText',
    'New-ReviveState', 'Get-ReviveEpisodeAgeMs', 'Resolve-ReviveSample', 'Register-ReviveDispatch', 'Register-ReviveNoAttempt', 'Resolve-ReviveDispatchSkip', 'Reset-ReviveUnseenDeath', 'Get-InputSkipText')) {
  Invoke-Expression $definition
}
$workerAst = [System.Management.Automation.Language.Parser]::ParseInput($workerSource, [ref]$null, [ref]$null)
$reviveSections = @($workerAst.FindAll({
      param($node)
      ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ($node.Clauses[0].Item1.Extent.Text -eq '$reviveEnabled')
    }, $true))
Assert-Case '한 회전: 부활 구간은 1곳' $reviveSections.Count 1
# 구간 안의 exit 는 결과로 돌려주게 바꿉니다 - 그대로 두면 시험이 그 자리에서 끝나고, exit 0 이면 러너가 통과로 셉니다
$reviveSectionText = $reviveSections[0].Extent.Text -replace '(?m)^(\s*)exit (\d+)\s*$', '$1return "exit $2"'
$sectionAst = [System.Management.Automation.Language.Parser]::ParseInput($reviveSectionText, [ref]$null, [ref]$null)
Assert-Case '한 회전: 구간 안에 exit 가 남지 않음' @($sectionAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count 0

$ocrKoreanEngine = $null; $rgDeathStatus = @(1, 2, 3, 4); $rgReviveBlockedNote = @(5, 6, 7, 8)
function Get-GameRegionOcrText {
  param($Game, $ReferenceX, $ReferenceY, $RegionWidth, $RegionHeight, $Scale, $Engine)
  return $(if ($ReferenceX -eq $rgDeathStatus[0]) { $script:centerText } else { $script:noteText })
}
function Find-ReviveAnchorPoint { param($Game) if ($script:buttonShown) { return @{ Name = '캠프파이어'; Point = @{ X = 11; Y = 22 } } } }
function Click-ScreenPoint {
  # 물러나는 행(clickHeld = '까닭:자세한 값')은 원문처럼 까닭만 적음
  param($X, $Y)
  $script:lastClickPerformed = -not $script:clickHeld
  $script:lastClickSkipReason, $script:lastClickSkipDetail = $(if ($script:clickHeld) { $script:clickHeld -split ':' } else { '', '' })
  if ($script:lastClickPerformed) { $script:sentInputs += "거점 버튼 $X,$Y" }
}
function Click-GamePoint { param($Game, $ReferenceX, $ReferenceY) $script:sentInputs += "예비 좌표 $ReferenceX,$ReferenceY"; $script:lastClickPerformed = $true }
function Press-KeyVerified {
  # 원문처럼 못 보낸 까닭을 적음 (보냈으면 빈 값) - 2026-12-27 '다른 창' 설계 가8
  param($Game, [byte]$VirtualKey, [string]$Label)
  $script:lastKeyPerformed = $script:keySent; $script:lastKeySkipReason = $(if ($script:keySent) { '' } else { $script:keySkipReason })
  $script:lastKeySkipDetail = $(if ($script:keySent) { '' } else { $script:keySkipDetail })
  if ($script:keySent) { $script:sentInputs += "키 $VirtualKey" }
  return $script:keySent
}
function Invoke-AbyssDeathExit { param($Game) $script:sentInputs += '던전 나가기'; return 'left' }
function Write-RunLog { param([string]$Message) $script:logLines += $Message }
function Test-UserRecentlyActive { return $false }
function Get-CaptureFailTotalMs { return [double]0 }
function Focus-Game { param($Game) }
function Start-Sleep { param($Seconds, $Milliseconds) }
function Write-LifeDiagnostics { param($Game, [string]$Context, [switch]$CaptureOnly) }
function Write-AbyssClearFieldMetrics { param($Metrics) }

function Invoke-ReviveTurn {
  # 쓰러진 화면 한 장으로 부활 구간을 한 회전 돌리고 '한 일|남긴 것|[진단] 줄' 로 적습니다
  # (한 일 = 나간 입력, 없으면 기다림 · 없음 / 남긴 것 = 돌려준 값과 보낸 입력의 기록)
  # Sent = 앞서 보낸 부활이 남긴 상태(바꿀 칸만) · Covered/Touched/Watched = 그 뒤 가려져/만져서 기다린 초 / 본체로 넘어와 창 크기만 살펴본 초 · Turns = 잇따라 돌 회전 수(회전 사이마다 Covered 초 가려지고
  # Watched 초 살펴봄) · Settle = 보낸 뒤 기다려 보는 초
  param([string]$CenterText, [string]$NoteText = '', [bool]$ButtonShown = $true, [int]$CheckpointDone = 0, [bool]$KeySent = $true, [string]$KeySkipReason = 'not-foreground', [string]$KeySkipDetail = '', [string]$ClickHeld = '', [double]$SkippedMs = 0,
    [hashtable]$Sent = $null, [double]$Covered = 0, [double]$Touched = 0, [double]$Watched = 0, [int]$Turns = 1, [int]$Settle = 5)
  $script:centerText = $CenterText; $script:noteText = $NoteText; $script:buttonShown = $ButtonShown; $script:keySent = $KeySent; $script:keySkipReason = $KeySkipReason
  $script:keySkipDetail = $KeySkipDetail; $script:clickHeld = $ClickHeld
  # 이번에 안 쓴 입력의 까닭이 섞이지 않게 앞 회전의 값은 독으로 둠 (키 · 클릭의 까닭은 따로 적힘)
  $script:lastKeySkipReason = 'POISON'; $script:lastKeySkipDetail = 'POISON'; $script:lastClickSkipReason = 'POISON'; $script:lastClickSkipDetail = 'POISON'
  $script:sentInputs = @(); $script:logLines = @(); $script:lastClickPerformed = $false
  $script:screenCaptureFailing = $false; $script:captureFailSerial = 0; $script:captureLossSerial = 0; $script:userYieldTotalMs = [double]95000; $script:userTouchTotalMs = [double]2000
  $script:windowFitTotalMs = [double]90000   # 앞에서 창 크기만 살펴본 시간이 이미 있는 판 - 안 빼면 보낼 때의 3초가 93초로 셈되어 모든 행이 '가려졌음' 이 됨
  $Game = $null; $DungeonMode = $false; $TimeoutSeconds = 600; $deathSampleBlocked = $false; $deathSampleSerial = 0
  $reviveEnabled = $true; $reviveKey = 82; $reviveCheckpointLimit = 3; $reviveDispatchBudget = 3; $reviveSettleSeconds = $Settle; $reviveBlockedWaitSeconds = 600
  $reviveAnchorSettleMs = 0   # 버튼이 자리 잡기를 기다리지 않고 첫 회전에 누르게
  $ptStatueRevive = @(0, 0)
  $reviveState = New-ReviveState; $reviveState.CheckpointConfirmed = $CheckpointDone; $reviveState.SkipElapsedMs = $SkippedMs
  if ($Sent) {
    $reviveState.Episode = $true; $reviveState.EpisodeSince = Get-Date; $reviveState.Pending = $true; $reviveState.PendingNotBefore = (Get-Date).AddSeconds(-1); $reviveState.SentUnseenMs = [double]3000
    foreach ($key in $Sent.Keys) { $reviveState[$key] = $Sent[$key] }
    $script:userYieldTotalMs += 1000 * ($Covered + $Touched + $Watched); $script:userTouchTotalMs += 1000 * $Touched; $script:windowFitTotalMs += 1000 * $Watched
  }
  # foreach 는 구간 안의 continue 를 받을 고리
  $kept = @(. ([scriptblock]::Create("foreach (`$turn in 1..$Turns) { if (`$turn -gt 1) { `$script:userYieldTotalMs += 1000 * (`$Covered + `$Watched); `$script:windowFitTotalMs += 1000 * `$Watched }; $reviveSectionText }")))
  if ($reviveState.Dispatched) { $kept += "$($reviveState.PendingKind) $($reviveState.Dispatched)번" }
  $action = $(if ($script:sentInputs.Count) { $script:sentInputs -join '+' } elseif ("$($script:logLines)".Contains('입력 없이 파티 결과')) { '기다림' } else { '없음' })
  return ('{0}|{1}|{2}' -f $action, ($kept -join '+'), (@($script:logLines | Where-Object { $_.StartsWith('[진단]') }) -join ' / '))
}
$blockedNote = '남은 부활 횟수가 없어서 부활할 수 없습니다.'
foreach ($turnRow in @(
    @{ Given = @{ CenterText = '남은 부활 횟수 0/3' }; Expect = '거점 버튼 11,22|캠프파이어 부활 1번|'; Note = '0 이면 R키 없이 바로 거점 버튼 (버튼이 두 줄이라 안내를 못 읽는 화면)' },
    @{ Given = @{ CenterText = '남은 부활 횟수 0/3'; NoteText = $blockedNote }; Expect = '거점 버튼 11,22|캠프파이어 부활 1번|'; Note = '안내와 버튼이 함께 보여도 거점 버튼 (버튼이 한 줄인 화면)' },
    @{ Given = @{ CenterText = '남은 부활 횟수 0/3'; CheckpointDone = 3 }; Expect = '던전 나가기|left|'; Note = '0 이고 거점 부활을 다 썼으면 던전을 나감' },
    @{ Given = @{ CenterText = '남은 부활 횟수 0/6'; NoteText = $blockedNote; ButtonShown = $false }; Expect = '기다림||'; Note = '0 인데 부활할 수 없다는 안내만 있고 버튼이 없으면 기다림' },
    @{ Given = @{ CenterText = '남은 부활 횟수 0/6'; NoteText = $blockedNote; ButtonShown = $false; CheckpointDone = 3 }; Expect = '기다림||'; Note = '그때는 거점 부활을 다 썼어도 나가지 않고 기다림' },
    @{ Given = @{ CenterText = '남은 부활 횟수 2/3' }; Expect = '키 82|가루 부활 1번|'; Note = '횟수를 읽었으면 R키(82)만 보내고 [진단] 은 없음' },
    @{ Given = @{ CenterText = '행동불능 나으 曰'; NoteText = '오른쪽 아래 글' }; Expect = "키 82|가루 부활 1번|[진단] 남은 부활 횟수를 못 읽은 원문: '행동불능 나으 曰'"; Note = '못 읽었으면 R키를 보내고 가운데에서 읽은 글을 한 줄 남김' },
    @{ Given = @{ CenterText = '행동불능 나으 曰'; KeySent = $false }; Expect = '없음||'; Note = 'R키가 안 나갔으면 [진단] 도 없음 (0.8초마다 되풀이되는 자리)' })) {
  $given = $turnRow.Given
  Assert-Case "한 회전: $($turnRow.Note)" (Invoke-ReviveTurn @given) $turnRow.Expect
}
# 부활 줄의 글 (2027-01-02): 심층 · 일반 던전의 쓰러진 화면에는 횟수 줄이 원래 없어 늘 '남은 횟수 인식 불가' 로 적혔습니다 (01-02 06:59 심층). 그런 화면의 글이 읽혔으면 횟수 말을 빼고,
# 횟수 줄이 있는 화면에서 못 읽은 때와 글이 통째로 깨져 어느 쪽인지 모르는 때만 '인식 불가' 와 [진단] 줄을 남깁니다
foreach ($remainRow in @(
    @{ Text = '6H 도-느 0 0 百 0 당신은 이 세계에서 죽지 않습니다. 다만 지금은 움직일 수 없을 뿐입니다.'; Words = ''; Note = '심층 01-02 06:59 의 원문 - 횟수 줄이 없는 화면' },
    @{ Text = '다만지금은움직일수없을뿐입니다.'; Words = ''; Note = '둘째 줄만 읽혀도 횟수 줄이 없는 화면' },
    @{ Text = '헤도느당신은이세계에서죽지않습니다.'; Words = ''; Note = '첫 줄만 읽혀도 횟수 줄이 없는 화면' },
    @{ Text = '6H도-느00百0부할제한구역입니다.남은부활횟수3/3'; Words = '(남은 부활 횟수 3회)'; Note = '어비스에서 읽은 횟수 (지금과 같음)' },
    @{ Text = '6H 도-느 0 0 百 0 부할 제한 구역입니다. 남은 부활 횟수 0 0'; Words = '(남은 횟수 인식 불가)'; Note = '어비스에서 숫자만 못 읽음 (지금과 같음)' },
    @{ Text = "6H도-느「팀&크미국지뇨'亡LI다.다인치二'"; Words = '(남은 횟수 인식 불가)'; Note = '가운데 글이 통째로 깨져 어느 쪽인지 모름 (지금과 같음)' })) {
  $turn = Invoke-ReviveTurn -CenterText $remainRow.Text
  $diagnostic = $(if ($remainRow.Words -like '*인식 불가*') { "[진단] 남은 부활 횟수를 못 읽은 원문: '$($remainRow.Text)'" } else { '' })
  Assert-Case "부활 줄의 글: $($remainRow.Note) - R키는 똑같이 한 번" $turn "키 82|가루 부활 1번|$diagnostic"
  Assert-Case "부활 줄의 글: $($remainRow.Note)" (@($script:logLines | Where-Object { $_.Contains('여기서 부활') }) -join ' / ') "$($script:contentTag) 행동불능$($remainRow.Words) - 여기서 부활 (R키, 불사의 가루 소모)"
}
# R키가 못 나간 까닭 (2026-12-27 '다른 창' 설계 나31): 그 자리에서 손댐을 다시 재지 않고 키 함수가 적어 둔 까닭을 그대로 씁니다 - 사이에 손을 떼면 사용자 시간이 20초 상한에
# 들어갔고, 로그에는 안쪽 이름(foreground)이 그대로 적혔습니다. 위 가짜 손댐 검사는 늘 '안 댐' 이라, 다시 재면 두 줄이 갈립니다
foreach ($skipRow in @(
    @{ Reason = 'not-foreground'; Expect = '부활 입력을 건너뜀 (사유: 게임 창을 앞으로 못 올림) - 20초 안에 전송되지 않으면 오류로 정지합니다' },
    @{ Reason = 'user-active'; Detail = 'touching'; Expect = '부활 입력을 건너뜀 (사유: 사용자 조작) - 다음 감지에서 다시 시도합니다' },
    @{ Reason = 'user-active'; Detail = 'covered'; Expect = '부활 입력을 건너뜀 (사유: 다른 창에 가려짐) - 다음 감지에서 다시 시도합니다' })) {
  [void](Invoke-ReviveTurn -CenterText '남은 부활 횟수 2/3' -KeySent $false -KeySkipReason $skipRow.Reason -KeySkipDetail $skipRow.Detail)
  Assert-Case "한 회전: R키가 못 나간 까닭 '$($skipRow.Reason)' '$($skipRow.Detail)' 의 안내" (@($script:logLines | Where-Object { $_.Contains('부활 입력을') }) -join ' / ') "$($script:contentTag) $($skipRow.Expect)"
}
# 거점 버튼 클릭이 물러난 까닭도 그대로 (2026-12-27 '다른 창' 설계 나40 - 예전에는 가려져 물러나도 '사용자 조작으로 취소')
foreach ($heldRow in @(
    @{ Held = 'user-active:covered'; Expect = '부활 입력을 건너뜀 (사유: 다른 창에 가려짐) - 다음 감지에서 다시 시도합니다' },
    @{ Held = 'user-active:touching'; Expect = '부활 입력을 건너뜀 (사유: 사용자 조작) - 다음 감지에서 다시 시도합니다' },
    @{ Held = 'cursor-not-ready:'; Expect = '부활 입력을 건너뜀 (사유: 커서 미확인) - 20초 안에 전송되지 않으면 오류로 정지합니다' })) {
  Assert-Case "한 회전: 거점 버튼이 물러남 '$($heldRow.Held)' - 부활 등록 없음" (Invoke-ReviveTurn -CenterText '남은 부활 횟수 0/3' -ClickHeld $heldRow.Held) '없음||'
  Assert-Case "한 회전: 거점 버튼이 물러난 까닭 '$($heldRow.Held)' 의 안내" (@($script:logLines | Where-Object { $_.Contains('부활 입력을') }) -join ' / ') "$($script:contentTag) $($heldRow.Expect)"
}
# 부활을 보낸 뒤 가려진 사이 살아났다가 또 쓰러진 때 (2026-12-27 '다른 창' 점검): 살아난 모습을 못 읽었으므로 앞의 쓰러짐이 이어지는 것으로 보면 남은 횟수가 있는데도 R키를 안 쓰거나
# 세 번째에 멈춥니다. 앞서 보낸 것이 남긴 상태를 넣고 한 회전을 돌립니다 (보낼 때의 장부 = 총 95초 · 손댐 2초 · 창 확인 90초 → 못 본 시간 3초).
# 본체로 넘어와 창 크기만 살펴본 2초는 못 본 사이가 아닙니다: 게임은 보이는 채였고, 그것까지 세면 넘어올 때마다 앞의 쓰러짐을 잊습니다
$sentStatue = @{ PendingKind = '여신상 부활'; Dispatched = 1; CheckpointSeen = $true }
$sentPopup = @{ PendingKind = '가루 부활'; Dispatched = 1; PowderPopupSeen = $true }
$sentThree = @{ PendingKind = '가루 부활'; Dispatched = 3 }
$unseenLine = "$($script:contentTag) 부활을 보낸 뒤 게임 화면이 가려져 있었습니다 - 그사이 살아났다가 또 쓰러진 것으로 보고 새로 판단합니다"
foreach ($againRow in @(
    @{ Note = '거점에서 살아났다가 또 쓰러짐 → R키'; Given = @{ Sent = $sentStatue; Covered = 60 }; Expect = '키 82|가루 부활 1번|' },
    @{ Note = '거점 · 안 가려졌으면 지금처럼 거점 버튼을 다시'; Given = @{ Sent = $sentStatue }; Expect = '거점 버튼 11,22|캠프파이어 부활 2번|' },
    @{ Note = '거점 · 1분 만지기만 했으면 지금처럼 거점 버튼을 다시'; Given = @{ Sent = $sentStatue; Touched = 60 }; Expect = '거점 버튼 11,22|캠프파이어 부활 2번|' },
    @{ Note = '거점 · 본체로 넘어와 창 크기만 2초 살펴봤으면 지금처럼 거점 버튼을 다시'; Given = @{ Sent = $sentStatue; Watched = 2 }; Expect = '거점 버튼 11,22|캠프파이어 부활 2번|' },
    @{ Note = '구매 팝업을 본 뒤 가려짐 → 가루 부족으로 안 보고 R키'; Given = @{ Sent = $sentPopup; Covered = 60 }; Expect = '키 82|가루 부활 1번|' },
    @{ Note = '구매 팝업 · 안 가려졌으면 지금처럼 거점'; Given = @{ Sent = $sentPopup }; Expect = '거점 버튼 11,22|캠프파이어 부활 2번|' },
    @{ Note = '구매 팝업 · 창 크기만 살펴봤으면 지금처럼 거점'; Given = @{ Sent = $sentPopup; Watched = 2 }; Expect = '거점 버튼 11,22|캠프파이어 부활 2번|' },
    @{ Note = '세 번 보낸 뒤라도 가려졌으면 멈추지 않고 R키'; Given = @{ Sent = $sentThree; Covered = 60 }; Expect = '키 82|가루 부활 1번|' },
    @{ Note = '세 번 · 안 가려졌으면 지금처럼 멈춤'; Given = @{ Sent = $sentThree }; Expect = '없음|exit 4+가루 부활 3번|' },
    @{ Note = '세 번 · 창 크기만 살펴봤으면 지금처럼 멈춤'; Given = @{ Sent = $sentThree; Watched = 2 }; Expect = '없음|exit 4+가루 부활 3번|' },
    @{ Note = '세 번 보낸 뒤 가려지고 창 크기도 살펴봄 → 가려진 몫으로 R키'; Given = @{ Sent = $sentThree; Covered = 60; Watched = 2 }; Expect = '키 82|가루 부활 1번|' },
    @{ Note = '세 번 보낸 뒤 가려진 사이 파티가 전멸 → 거점 버튼'; Given = @{ Sent = $sentThree; Covered = 60; CenterText = '전멸하였습니다' }; Expect = '거점 버튼 11,22|전멸 재도전 1번|' },
    @{ Note = '부활 불가를 기다리던 뒤라도 남은 횟수가 있으면 기다리지 않고 R키'; Given = @{ Sent = ($sentStatue + @{ BlockedSince = (Get-Date) }); Covered = 60; ButtonShown = $false }; Expect = '키 82|가루 부활 1번|' },
    @{ Note = '새 쓰러짐도 부활할 수 없으면 기다린다는 줄을 다시 남김'; Given = @{ Sent = ($sentStatue + @{ BlockedSince = (Get-Date); BlockedLogged = $true }); Covered = 60; ButtonShown = $false; CenterText = '남은 부활 횟수 0/3'; NoteText = $blockedNote }; Expect = '기다림||' },
    @{ Note = '보낸 지 5초가 안 지났으면 아직 안 정함'; Given = @{ Sent = ($sentStatue + @{ PendingNotBefore = (Get-Date).AddMinutes(5) }); Covered = 60 }; Expect = '없음|여신상 부활 1번|' })) {
  $given = $againRow.Given
  if (-not $given.CenterText) { $given.CenterText = '남은 부활 횟수 2/3' }
  Assert-Case "가려진 사이: $($againRow.Note)" (Invoke-ReviveTurn @given) $againRow.Expect
  $wantLines = $(if ($given.Covered -and $againRow.Expect -ne '없음|여신상 부활 1번|') { $unseenLine } else { '' })
  Assert-Case "가려진 사이: $($againRow.Note) - 그때의 줄" (@($script:logLines | Where-Object { $_.Contains('가려져 있었습니다') }) -join ' / ') $wantLines
}
# 보내는 자리가 그때의 값을 적는지까지 잇따라 돌려 봅니다 (보낸 뒤 기다려 보는 초는 0)
Assert-Case '가려진 사이: R키를 보낼 때마다 가려지고 또 쓰러짐 - 네 번째도 R키 (멈추지 않음)' (Invoke-ReviveTurn -CenterText '남은 부활 횟수 2/3' -Turns 4 -Covered 60 -Settle 0) '키 82+키 82+키 82+키 82|가루 부활 1번|'
Assert-Case '가려진 사이: 안 가려졌으면 세 번 보낸 뒤 멈춤' (Invoke-ReviveTurn -CenterText '남은 부활 횟수 2/3' -Turns 4 -Settle 0) '키 82+키 82+키 82|exit 4+가루 부활 3번|'
Assert-Case '가려진 사이: 보낼 때마다 창 크기만 2초 살펴봤으면 세 번 보낸 뒤 멈춤' (Invoke-ReviveTurn -CenterText '남은 부활 횟수 2/3' -Turns 4 -Watched 2 -Settle 0) '키 82+키 82+키 82|exit 4+가루 부활 3번|'
$timeoutText = $(try { Invoke-ReviveTurn -CenterText '남은 부활 횟수 2/3' -KeySent $false -SkippedMs 20000 } catch { $_.Exception.Message })
Assert-Case '한 회전: 20초 동안 못 보냈으면 멈추는 글에도 쉬운 까닭' $timeoutText '부활 입력을 20초 동안 한 번도 전송하지 못했습니다 (사유: 게임 창을 앞으로 못 올림) - 커서/게임 전면 입력 계통을 확인해 주세요.'

exit $fails
