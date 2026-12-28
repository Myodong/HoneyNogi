# 2026-08-01 전수 점검(교차 리뷰) 수정 배선 가드 - 워커/GUI/빌드/런처 일괄
# 각 수정의 근거·경위는 이슈_개선점_목록.md '2026-08-01 - 전수 점검 결함 일괄 수정' 참고
$ErrorActionPreference = 'Stop'
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
$workerSource = [IO.File]::ReadAllText($workerPath)
# 함수 본문만 AST 로 떼어내는 공용 헬퍼 (주석 앵커를 코드 앵커로 바꾸는 데 필요 - 8차 점검)
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$guiSource = [IO.File]::ReadAllText((Join-Path $projectRoot 'mabinogi_gui.ps1'))
$buildSource = [IO.File]::ReadAllText((Join-Path $projectRoot 'build\build_exe.ps1'))
$launcherSource = [IO.File]::ReadAllText((Join-Path $projectRoot 'build\launcher.cs'))

function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -eq "$Expect") { "OK   {0}" -f $Name }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $Actual, $Expect; $script:fails++ }
}

# ── 워커 ──────────────────────────────────────────────────────────────────────
# ① 선택 화면 복귀 성공 3경로에서 화면 플래그 확정 (미갱신 시 '던전 화면이 아닙니다' 헛 오류)
Assert-Case '워커: 복귀 성공 후 onSelectionScreen 확정 3곳' `
  ([regex]::Matches($workerSource, '\$onSelectionScreen = \$true\s+#?\s*').Count -ge 3) $true

# ② 클리어 대기 - 마감/연장 판정이 본문 최상단 (continue 가 건너뛰지 못함)
# ★ 8차 점검: 아래 두 단언은 **주석에만** 걸려 있었습니다. 앵커가 '# 마감/전투 연장 판정
#   (본문 최상단' / '# 연장 판독(Test-InDungeonQuest) 도중' 이라는 설명 주석이었고, 정작
#   계약인 `if ((Get-Date) -ge $deadline)` 조건과 '이 분기에서는 던지지 않는다'는 본문은
#   패턴 어디에도 없었습니다. 그래서 시간 상한을 통째로 죽이거나 그 분기에 throw 를 넣어도
#   52종이 전부 통과했습니다(변이 실측). 주석은 언제든 정리되므로 계약을 걸어 둘 자리가
#   아닙니다 - **주석을 뺀 코드 사본**으로 실제 구조를 확인합니다.
$clearBody = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Wait-ForDungeonClearScreen'))
$clearCode = (($clearBody -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
Assert-Case '워커: 클리어 대기 while($true) + 최상단 마감 판정' `
  ([bool]($clearCode -match 'while \(\$true\) \{\s*\r?\n\s*\$captureFailDelta = \(Get-CaptureFailTotalMs\) - \$seenCaptureFailMs\s*\r?\n\s*if \(\$captureFailDelta -gt 0\) \{[^\r\n]*\}\s*\r?\n\s*\$yieldTotalNow = \[double\]\$script:userYieldTotalMs\s*\r?\n\s*\$deadline = \$deadline\.AddMilliseconds\([^\r\n]*\); \$deadlineYieldMs = \$yieldTotalNow\s*\r?\n\s*\$extendLimit = \$extendLimit\.AddMilliseconds\([^\r\n]*\); \$extendYieldMs = \$yieldTotalNow\s*\r?\n\s*\$deadlineSerial = \$script:captureFailSerial\s*\r?\n\s*if \(\(Get-Date\) -ge \$deadline\) \{')) $true   # 09-25: 서두의 캡처 실패 누적 차분 2줄(규칙 15) + 마감 탐침 일련번호 기록(구현 리뷰 2차) 뒤 곧바로 마감 판정 · 2026-12-27: 그 사이에 기다린 시간만큼 두 한도를 늦추는 3줄('다른 창' 설계 나2)
Assert-Case '워커: 마감 도달의 최종 결말은 throw (무한 대기 금지)' `
  ([bool]($clearCode -match '(?s)if \(\(Get-Date\) -ge \$deadline\) \{.*throw ''던전 클리어 화면 감지 대기 시간이 초과됐습니다\.''')) $true
Assert-Case '워커: 마감 판정이 폴링 카운터보다 앞(continue 가 건너뛰지 못함)' `
  ([bool]($clearCode.IndexOf('if ((Get-Date) -ge $deadline) {') -lt $clearCode.IndexOf('$pollCounter++') -and
          $clearCode.IndexOf('$pollCounter++') -ge 0)) $true
# 캡처 실패 분기는 **던지지 않는 것**이 계약입니다 (죽은 화면에 워커를 재투입하지 않기 위함).
# 마감 처리 안에는 이런 분기가 3개 있습니다: 진입부 `if (…) {` 1개 + `} elseif (…) {` 2개.
# ★ 변이 실측: 처음엔 elseif 2개만 검사해서, **진입부 if 분기에 throw 를 넣어도 통과**했습니다.
#   세 개를 모두 세고 각 본문에 throw 가 없음을 확인합니다.
# 닫는 중괄호는 `} elseif` 뿐 아니라 `} else` 로도 이어지므로 **같은 들여쓰기의 닫는
# 중괄호**까지만 봅니다 (앞 형태만 앵커로 쓰면 마지막 분기가 else 블록까지 삼켜 그 안의
# throw 를 자기 것으로 착각합니다 - 첫 작성 때 실제로 그렇게 빗나갔음).
$deadlineBlock = [regex]::Match($clearCode, '(?s)if \(\(Get-Date\) -ge \$deadline\) \{(.*?)\r?\n    \}')
Assert-Case '워커: 마감 처리 블록을 찾음' ([bool]$deadlineBlock.Success) $true
$captureFailBranches = @([regex]::Matches($deadlineBlock.Groups[1].Value,
  '(?s)(?:if|\} elseif) \(\$script:screenCaptureFailing(?: -or \(\$script:captureFailSerial -ne \$deadlineSerial\))?\) \{(.*?)\r?\n      \}'))
# 2026-09-21 +1: 보상 전체 화면 닫기(Close-QuestRewardScreen) 판독 뒤 캡처 실패 가드 - 어비스 불명 종료 코드 4 분기 앞 (구현 리뷰 P2)
# 2026-09-25 +1: 사망 표본 탐침(Test-DeathScreenValid) 뒤 플래그∨일련번호 가드 - 뒤 탐침의 캡처 성공이 플래그를 풀어 마감을 확정하던 경로 (구현 리뷰 2차 P2).
#   elseif 4곳은 전부 일련번호($deadlineSerial)도 대조합니다 - 진입부 if 는 탐침 전이라 플래그만.
# 2026-09-30 +1 (⑥e 설계 3절 4): 파티원(-MemberMode) 마감 탐침(Test-AbyssMemberClearWaitProbe) 뒤 플래그∨일련번호 가드 - 그 탐침 도중 같은 회전
#   실패 → 복구가 나면 종료를 확정하지 않고 동결에 맡깁니다(규칙 15, 기존 분기와 같은 모양). 비파티원에게는 탐침이 단락돼 무동작.
#   elseif 5곳 전부 일련번호 대조·throw/exit 없음은 그대로입니다.
Assert-Case '워커: 마감 처리의 캡처 실패 분기 6곳' $captureFailBranches.Count 6
Assert-Case '워커: 마감 처리의 elseif 동결 분기는 전부 일련번호 대조' (@($captureFailBranches | Where-Object { $_.Value -like '} elseif*' -and $_.Value -notlike '*-ne $deadlineSerial*' })).Count 0
$throwInCaptureFail = 0
foreach ($m in $captureFailBranches) { if ($m.Groups[1].Value -match '\b(?:throw|exit)\b') { $throwInCaptureFail++ } }   # 09-25: exit 도 (구현 리뷰 2차 보강)
Assert-Case '워커: 캡처 실패 분기에서는 던지지도 끝내지도 않는다 (throw·exit 없음)' $throwInCaptureFail 0
# ★ 연장 판정은 **콘텐츠별**이어야 합니다. 어비스 전용 Test-InDungeonQuest 하나만 쓰면
#   퀘스트 추적기 문구가 다른 던전·심층·사냥터에서는 절대 매칭되지 않아, 2026-07-17 에 넣은
#   '전투 중이면 60초씩 연장' 안전망이 4개 콘텐츠 중 1개에서만 살아 있게 됩니다
#   (2026-08-10 8차 점검에서 발견 - 조용히 죽어 있어 로그에도 흔적이 없었음).
Assert-Case '워커: 연장 판정은 콘텐츠별 판정을 쓴다' `
  ([bool]($clearCode -match '-lt \$extendLimit -and \(Test-CombatStillRunning -Game \$Game\)')) $true
$combatBody = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Test-CombatStillRunning'))
Assert-Case '워커: 연장 판정이 던전/심층/사냥터 키워드를 덮는다' `
  ([bool](($combatBody -match "'\[던전\]'") -and ($combatBody -match "'\[심층\]'") -and
          ($combatBody -match "'\[사냥터\]'") -and ($combatBody -match "Contains\('구역'\)") -and
          ($combatBody -match "Contains\('소탕'\)") -and ($combatBody -match "Contains\('정찰'\)"))) $true
Assert-Case '워커: 어비스는 기존 판정을 그대로 위임' `
  ([bool]($combatBody -match 'return \[bool\]\(Test-InDungeonQuest -Game \$Game\)')) $true
Assert-Case '워커: 클리어 대기 바닥 연장 블록 제거(연장 판정 1곳뿐)' `
  ([regex]::Matches($workerSource, '클리어 대기 한도\(\$\{TimeoutSeconds\}초\)를 넘겼지만').Count) 1

# ③ 준비/정리 실행의 안전 중지는 회차로 계상하지 않음
Assert-Case '워커: Return-ToAbyssSelection SafeStopExitCode 파라미터' `
  (($workerSource -match '\[int\]\$SafeStopExitCode = 0') -and
   ($workerSource -match 'exit \$SafeStopExitCode')) $true
Assert-Case '워커: 준비 실행 호출부가 코드 10 전달(2곳 이상)' `
  ([regex]::Matches($workerSource, '-SafeStopExitCode 10').Count -ge 1 -and
   [regex]::Matches($workerSource, '-SafeStopExitCode \$\(if').Count -ge 3) $true

# ④ 파티찾기 토글 fail-closed (던전+어비스: unknown 재판독 → 정지 / 끄기 후 off 확정)
Assert-Case '워커: 파티찾기 토글 unknown 정지 2곳(던전/어비스)' `
  ([regex]::Matches($workerSource, "토글 상태를 확인하지 못했습니다 - 오입장을 막기 위해 정지").Count) 2
Assert-Case '워커: 끄기 후 off 확정 요구 2곳' `
  ([regex]::Matches($workerSource, '\$toggleAfterOff -ne ''off''').Count -ge 4) $true

# ⑤ 커스텀: 카드 설정 실패 + 소모량 null → 정지 (반대 설정 입장 방지)
# 2026-08-09 리뷰: '확인'의 기준을 Ok(설정 반영)에서 Rechecked(실제 재판독)로 격상.
# Ok 만 보면 클릭 후 글자를 못 읽어 '재확인 생략'으로 받은 $true 까지 확인으로 세어,
# 아무 증거 없이 반대 설정으로 입장할 수 있었습니다.
Assert-Case '워커: 커스텀 카드 미확인+소모량 null 정지' `
  ($workerSource -match 'customMode -and \(-not \$coinConfirmed -or -not \$lootConfirmed\)[\s\S]{0,300}?exit 4') $true
Assert-Case '워커: 확인 판정이 Rechecked 를 포함' `
  ($workerSource -match '\$coinConfirmed = \(\$coinToggleOk -and \$coinToggleRechecked\)') $true

# ⑦ 사냥터 재시도 경로도 continueSweepOnly 존중 (10~19개면 더블 루팅만 끄고 재입장)
Assert-Case '워커: 사냥터 재시도 소탕만 계속 폴백' `
  ($workerSource -match '\$htLootFallback -and\s+-not \$lootFallbackDone[\s\S]{0,600}?더블 루팅을 끄고 소탕만 계속') $true

# ⑧ '가루 부족' 해석은 R키 가루 부활 직후에만 (여신상/전멸 후 팝업 오인 방지)
Assert-Case '워커: 가루 부족 해석은 가루 부활 한정' `
  ($workerSource -match "reviveState\.Pending -and \`$reviveState\.PendingKind -eq '가루 부활'") $true   # 2026-09-25 상태 머신 (Register-RevivePurchasePopup)

# ⑨ Wait-ForScreen: 캡처 실패 중에는 Condition 성공을 인정하지 않음 (실행은 유지)
Assert-Case '워커: Wait-ForScreen 캡처 실패 게이트' `
  ($workerSource -match 'if \(\(& \$Condition\) -and -not \$script:screenCaptureFailing\)') $true

# ⑩ 어비스 커스텀 난이도 격상 (던전 -Strict 계약과 통일)
Assert-Case '워커: 어비스 커스텀 난이도 확인 실패 정지' `
  ([regex]::Matches($workerSource, '오난이도 판 방지를 위해 정지합니다').Count) 9   # 08-11 ③ 6곳 + 08-13 사냥터 미탐색 격상 1곳

# ⑪ 파티원 준비 버튼은 '준비' 조각까지 요구 (2026-09-26 ⑥a: 조건이 순수 판정 Get-AbyssReadyButtonState 로 옮겨감 - 판정은
#    소스에서 추출해 값으로 확인하고, 파티원 두 루프(입장 대기·필드 복귀)가 이 판정의 'ready-available' 만 클릭하는지 배선으로 확인)
Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-AbyssReadyButtonState')))
Assert-Case "워커: 파티원 버튼 '준비'+'완료' 요구 - '완료' 만 있는 문구('협동미션완료')는 클릭 대상 아님" `
  ((@('준비완료', '협동미션완료', '준비취소', '') | ForEach-Object { Get-AbyssReadyButtonState -Text $_ }) -join ',') 'ready-available,none,ready-done,none'
# 2026-09-30 ⑥e: 옛 두 루프(입장 대기·필드 복귀)는 관측 루프 D·퇴장 절차 P 로 바뀌었습니다. 버튼 판독은 D·P 각 1곳(화면 분류의 입력)이고,
#   '준비 완료' 클릭(버튼 자리 $ptPartyEnter)은 D 한 곳(START·CLEAR 경계 공용)에서 화면 분류가 'ready-available' 인 분기 안에서만 합니다 -
#   P 는 누르지 않습니다(퇴장 절차). 주석 뺀 D·P 본문으로 셉니다 (파일 전체에는 파티장 입장하기의 같은 좌표 클릭이 따로 있음)
$memberDpCode = Remove-SourceComments -Text ((Get-SourceFunctionDefinitions -Path $workerPath -Names @('Invoke-AbyssPartyMemberCycle', 'Invoke-AbyssMemberLeave')) -join "`n")
Assert-Case "워커: 파티원 D·P 가 준비 버튼을 Get-AbyssReadyButtonState 로 판독 (2곳)" `
  ([regex]::Matches($memberDpCode, '\$buttonState = Get-AbyssReadyButtonState -Text \$memberBtnText').Count) 2
Assert-Case "워커: 파티원 '준비 완료' 클릭은 D·P 전체에 1곳이고 화면 분류 'ready-available' 분기 안에서만" `
  (([regex]::Matches($memberDpCode, 'Click-GamePoint -Game \$Game -ReferenceX \$ptPartyEnter\[0\]').Count -eq 1) -and
   ([bool]($memberDpCode -match "if \(\`$screen -eq 'ready-available' -and [^{]*\{\s*Focus-Game -Game \`$Game\s*Click-GamePoint -Game \`$Game -ReferenceX \`$ptPartyEnter\[0\]"))) $true

# 설정부: 좌표 int 범위 검사 + 기준 좌표계 1272x717 고정
Assert-Case '워커: 좌표 int 범위 검사' `
  ($workerSource -match '\$number -lt \[int\]::MinValue -or \$number -gt \[int\]::MaxValue') $true
Assert-Case '워커: referenceResolution 1272x717 강제' `
  ($workerSource -match 'referenceWidth -ne 1272 -or \$referenceHeight -ne 717[\s\S]{0,400}?\$referenceWidth = 1272') $true

# ── GUI ──────────────────────────────────────────────────────────────────────
# 2026-09-25 사용자 확정: 거점 부활 상한 퇴장(코드 10, [완료] 사유 '거점 부활 상한으로 던전을 나왔')은 '준비 실행 3회 연속' 상한을 소모하지 않음
Invoke-Expression ([string](Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_gui.ps1') -Names @('Test-CheckpointLeaveReason')))
Assert-Case 'GUI: 거점 퇴장 사유 판정 - 워커 실제 문구' (Test-CheckpointLeaveReason -Reason '거점 부활 상한으로 던전을 나왔습니다 - 선택 화면 복귀 완료 (준비 실행 - 회차로 세지 않음, 다음 회차에서 새 파티로 재입장)') $true
Assert-Case 'GUI: 거점 퇴장 사유 판정 - 다른 코드 10 사유 3종·빈 값은 거짓' ((@('어비스 선택 화면 복귀 완료 (준비 실행 - 회차로 세지 않음)', '안전 중지 예약 확인 - 수동 진행분 정리 중이라 판으로 계상하지 않고 마칩니다 (준비 실행)', '파티원: 거점 부활 상한으로 던전을 나왔습니다 - 파티원은 퇴장 뒤 자동 재입장 흐름이 없어 정지합니다', '') | ForEach-Object { Test-CheckpointLeaveReason -Reason $_ }) -join ',') 'False,False,True,False'
# 2026-10-25 구현 명세 ⑤b5 W3: 원인 대입과 준비 실행 [완료] 줄 사이에 마무리 실행(finish-only) 갈래 if 블록(같은 원인 조각의 코드 4 [완료] 줄 + exit 4 -
#   설계 v11 R2 M4)이 들어갈 수 있습니다 - 그 블록은 정확한 글자로만 허용합니다(다른 문장이 끼면 FAIL)
Assert-Case 'GUI: 워커의 퇴장 [완료] 문구가 원인 조각(기본 거점 부활 상한으로)으로 조합돼 판정 조각을 포함 (09-26 부활 불가 대기 초과 추가)' (($workerSource -match "\`$leaveCause = \`$\(if \(\`$script:abyssLeaveCause\) \{ \`$script:abyssLeaveCause \} else \{ '거점 부활 상한으로' \}\)\s*\r?\n(?:\s*if \(\`$script:finishOnly\) \{\s*\r?\n\s*Write-RunLog `"\[완료\] \`$\{leaveCause\} 던전을 나왔습니다 - 마무리 실행이라 다시 입장하지 않고 멈춥니다`"\s*\r?\n\s*exit 4\s*\r?\n\s*\}\s*\r?\n)?\s*Write-RunLog `"\[완료\] \`$\{leaveCause\} 던전을 나왔습니다 - 선택 화면 복귀 완료") -and (Test-CheckpointLeaveReason -Reason '부활 불가 화면 대기 초과로 던전을 나왔습니다 - 선택 화면 복귀 완료 (준비 실행 - 회차로 세지 않음, 다음 회차에서 새 파티로 재입장)')) $true
# 2026-09-26 거점 부활 상한 GUI 노출 (사용자 요청, 설계 리뷰 조건부 승인: 0~1000·기본 3·체크 해제 시 비활성이지만 값 유지·항상 저장·객체 교체 금지)
Assert-Case 'GUI: 거점 부활 상한 NumericUpDown 0~1000·기본 3 + 라벨·힌트 (설정 그룹 y=80 줄)' ($guiSource -match '(?s)\$numCheckpointLimit = New-Object System\.Windows\.Forms\.NumericUpDown\s*\r?\n\s*\$numCheckpointLimit\.Location = New-Object System\.Drawing\.Point\(135, 79\)[\s\S]{0,200}?\$numCheckpointLimit\.Minimum = 0\s*\r?\n\s*\$numCheckpointLimit\.Maximum = 1000\s*\r?\n\s*\$numCheckpointLimit\.Value = 3\s*\r?\n\s*\$grpSettings\.Controls\.Add\(\$numCheckpointLimit\)') $true
Assert-Case 'GUI: 자동부활 체크 해제 시 상한 숫자만 비활성 (값 유지)' ($guiSource -match '\$chkRevive\.Add_CheckedChanged\(\{ \$numCheckpointLimit\.Enabled = \$chkRevive\.Checked \}\)') $true
Assert-Case 'GUI: 상한 로드는 키 존재 + TryParse + 0~1000 만 인정, 그 외 3, 그리고 체크 상태로 활성화' ($guiSource -match '(?s)\$checkpointLimitParsed = 0\s*\r?\n\s*if \(\$cfg\.PSObject\.Properties\[''revive''\] -and \$cfg\.revive\.PSObject\.Properties\[''checkpointReviveLimit''\] -and\s*\r?\n\s*\[int\]::TryParse\(\[string\]\$cfg\.revive\.checkpointReviveLimit, \[ref\]\$checkpointLimitParsed\) -and \$checkpointLimitParsed -ge 0 -and \$checkpointLimitParsed -le 1000\) \{\s*\r?\n\s*\$numCheckpointLimit\.Value = \$checkpointLimitParsed\s*\r?\n\s*\} else \{\s*\r?\n\s*\$numCheckpointLimit\.Value = 3\s*\r?\n\s*\}\s*\r?\n\s*\$numCheckpointLimit\.Enabled = \$chkRevive\.Checked') $true
Assert-Case 'GUI: 상한 저장은 revive 객체의 속성만 갱신·추가 (객체 교체 없음), revive 없던 config 도 UI 값' (($guiSource -match '(?s)if \(\$cfg\.revive\.PSObject\.Properties\[''checkpointReviveLimit''\]\) \{ \$cfg\.revive\.checkpointReviveLimit = \[int\]\$numCheckpointLimit\.Value \}\s*\r?\n\s*else \{ \$cfg\.revive \| Add-Member -NotePropertyName ''checkpointReviveLimit'' -NotePropertyValue \(\[int\]\$numCheckpointLimit\.Value\) \}') -and ($guiSource -match 'checkpointReviveLimit = \[int\]\$numCheckpointLimit\.Value')) $true
# 2026-09-26 사용자 요청: 상한 3종은 어비스 콘텐츠에서만 표시 (자동부활 체크 자체는 전투 전체). 주석 줄 1개를 사이에 허용
Assert-Case 'GUI: 상한 라벨·숫자·힌트는 어비스 콘텐츠에서만 보임 (자동부활 체크는 전투 전체)' ($guiSource -match '\$chkRevive\.Visible = \$isBattle\s*\r?\n(?:\s*#[^\r\n]*\r?\n)?\s*\$lblCheckpointLimit\.Visible = \$isAbyss\s*\r?\n\s*\$numCheckpointLimit\.Visible = \$isAbyss\s*\r?\n\s*\$lblCheckpointHint\.Visible = \$isAbyss') $true
# $isAbyss 는 전투 ∧ (던전·심층·사냥터 아님) 으로 계산되고, 콘텐츠 라디오 4개가 모두 $updateCategoryPanels 를 다시 돌린다 -
# 어느 한쪽이 빠지면 라디오를 바꿔도 컨트롤이 숨겨지지/나타나지 않는다
Assert-Case 'GUI: $isAbyss 는 전투 대분류 안에서 던전·심층·사냥터를 뺀 나머지' ($guiSource -match '\$isAbyss = \$isBattle -and \(-not \$isDungeon -and -not \$isDeep -and -not \$isHunting\)') $true
Assert-Case 'GUI: 콘텐츠 라디오 4개 모두 가시성 갱신 블록에 배선' (@('rbCatAbyss', 'rbCatDungeon', 'rbCatDeep', 'rbCatHunting') | Where-Object { $guiSource -notmatch ('\$' + $_ + '\.Add_CheckedChanged\(\$updateCategoryPanels\)') }).Count 0
Assert-Case 'GUI: 적용 설정 요약에 거점 부활 상한 표기' ($guiSource -match '거점 부활 상한 \$\(\[int\]\$numCheckpointLimit\.Value\)회') $true
# 2026-12-27 '다른 창' 설계 다1 · 다5 · 다11: 다른 창에 가려졌을 때 게임을 올리기까지의 초(focus.onlyWhenUserIdleSeconds)를 설정 상자에서 바꿈. 불러오기 · 저장은 패널의 문장을 그대로 돌립니다
$raiseIdleStatements = @([System.Management.Automation.Language.Parser]::ParseInput($guiSource, [ref]$null, [ref]$null).FindAll({ param($node)
      ($node -is [System.Management.Automation.Language.IfStatementAst] -or $node -is [System.Management.Automation.Language.AssignmentStatementAst]) }, $true))
$raiseIdleControls = @($raiseIdleStatements | Where-Object { $_.Extent.Text -cmatch '^\$(?:lblRaiseIdle|numRaiseIdle|lblRaiseIdleTail)\.(?:Text|Minimum|Maximum|Value) = ' -and $_.Extent.StartColumnNumber -eq 1 } | ForEach-Object { $_.Extent.Text })
Assert-Case "GUI: 게임 올리는 때 - 왼쪽 글 · 0 ~ 3600 · 처음 60 · 오른쪽 글" ($raiseIdleControls -join ' / ') `
  "`$lblRaiseIdle.Text = '다른 창에 가려지면, 손을 뗀 지' / `$numRaiseIdle.Minimum = 0 / `$numRaiseIdle.Maximum = 3600 / `$numRaiseIdle.Value = 60 / `$lblRaiseIdleTail.Text = '초 뒤에 게임을 앞으로 올림  (0 = 바로)'"
Assert-Case 'GUI: 게임 올리는 때 - 셋 다 설정 상자 안 · 숨기는 문장 없음 (세 대분류에서 모두 보임)' ('{0}/{1}' -f `
    [regex]::Matches($guiSource, '(?m)^\$grpSettings\.Controls\.Add\(\$(?:lblRaiseIdle|numRaiseIdle|lblRaiseIdleTail)\)').Count, [regex]::Matches($guiSource, '\$(?:lblRaiseIdle|numRaiseIdle|lblRaiseIdleTail)\.Visible').Count) '3/0'
$raiseIdleLoad = @($raiseIdleStatements | Where-Object { $_ -is [System.Management.Automation.Language.IfStatementAst] -and $_.Clauses[0].Item1.Extent.Text.Contains('onlyWhenUserIdleSeconds') -and $_.Extent.Text.Contains('$numRaiseIdle.Value = ') })
Assert-Case 'GUI: 게임 올리는 때 - 불러오는 문장 1곳' $raiseIdleLoad.Count 1
if ($raiseIdleLoad.Count -eq 1) {
  $raiseIdleLoadBlock = [scriptblock]::Create($raiseIdleLoad[0].Extent.Text)
  $raiseIdleRows = @(
    @{ Name = '저장된 45'; Focus = @{ onlyWhenUserIdleSeconds = 45 }; Want = 45 }, @{ Name = '0 (바로)'; Focus = @{ onlyWhenUserIdleSeconds = 0 }; Want = 0 }, @{ Name = '3600'; Focus = @{ onlyWhenUserIdleSeconds = 3600 }; Want = 3600 },
    @{ Name = '글자로 적힌 90'; Focus = @{ onlyWhenUserIdleSeconds = '90' }; Want = 90 }, @{ Name = '3601 (범위 밖)'; Focus = @{ onlyWhenUserIdleSeconds = 3601 }; Want = 60 }, @{ Name = '-1 (범위 밖)'; Focus = @{ onlyWhenUserIdleSeconds = -1 }; Want = 60 },
    @{ Name = '글'; Focus = @{ onlyWhenUserIdleSeconds = '일 분' }; Want = 60 }, @{ Name = '키 없음'; Focus = @{ refocusEverySeconds = 8 }; Want = 60 }, @{ Name = '섹션 없음'; Focus = $null; Want = 60 })
  foreach ($raiseIdleRow in $raiseIdleRows) {
    $cfg = [pscustomobject]@{ repeat = [pscustomobject]@{} }
    if ($null -ne $raiseIdleRow.Focus) { $cfg | Add-Member -NotePropertyName 'focus' -NotePropertyValue ([pscustomobject]$raiseIdleRow.Focus) }
    $numRaiseIdle = [pscustomobject]@{ Value = -999 }; $raiseIdleParsed = 0
    . $raiseIdleLoadBlock
    Assert-Case "GUI: 게임 올리는 때 불러오기 - $($raiseIdleRow.Name)" $numRaiseIdle.Value $raiseIdleRow.Want
  }
}
$raiseIdleSave = @($raiseIdleStatements | Where-Object { $_ -is [System.Management.Automation.Language.IfStatementAst] -and $_.Extent.Text.Contains('$cfg.focus.onlyWhenUserIdleSeconds = [int]$numRaiseIdle.Value') })
Assert-Case 'GUI: 게임 올리는 때 - 저장하는 문장 1곳 (섹션을 통째로 갈아 끼우는 문장 없음)' ('{0}/{1}' -f $raiseIdleSave.Count, [regex]::Matches($guiSource, '\$cfg\.focus = ').Count) '1/0'
if ($raiseIdleSave.Count -eq 1) {
  $raiseIdleSaveBlock = [scriptblock]::Create($raiseIdleSave[0].Extent.Text)
  $numRaiseIdle = [pscustomobject]@{ Value = [decimal]25 }
  $cfg = [pscustomobject]@{ focus = [pscustomobject]@{ '_설명' = '설명 글'; refocusEverySeconds = 8; '_onlyWhenUserIdleSeconds' = '이 키의 설명'; onlyWhenUserIdleSeconds = 60 } }
  . $raiseIdleSaveBlock
  Assert-Case 'GUI: 게임 올리는 때 저장 - 그 키만 바뀌고 설명 글과 다른 키는 그대로 (정수로)' (ConvertTo-Json $cfg.focus -Compress) '{"_설명":"설명 글","refocusEverySeconds":8,"_onlyWhenUserIdleSeconds":"이 키의 설명","onlyWhenUserIdleSeconds":25}'
  $cfg = [pscustomobject]@{ focus = [pscustomobject]@{ refocusEverySeconds = 8 } }
  . $raiseIdleSaveBlock
  Assert-Case 'GUI: 게임 올리는 때 저장 - 키가 없던 설정이면 더함' (ConvertTo-Json $cfg.focus -Compress) '{"refocusEverySeconds":8,"onlyWhenUserIdleSeconds":25}'
}
# [적용된 설정]의 한 줄 - 생활은 '진행 없음 한도' 바로 뒤, 전투는 '게임 창이 가려지면 자동 복구' 가 있던 자리
$raiseIdleNotice = @(Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_gui.ps1') -Names @('Get-RaiseIdleNotice'))
foreach ($definition in $raiseIdleNotice) { Invoke-Expression $definition }
Assert-Case '[적용된 설정]: 60초 · 3초 · 2초(2.5초에야 손을 뗀 것을 알아 바로와 같음) · 0초(바로)의 글' (((60, 3, 2, 0) | ForEach-Object { (Get-RaiseIdleNotice -Seconds $_) -replace '^ - 다른 창에 가려지면 기다렸다가, ', '' }) -join ' / ') `
  '손을 뗀 지 60초 뒤 게임을 올림 / 손을 뗀 지 3초 뒤 게임을 올림 / 손을 떼면 바로 게임을 올림 / 손을 떼면 바로 게임을 올림'
Assert-Case '[적용된 설정]: 생활 · 전투에 한 줄씩 - 생활은 진행 없음 한도 바로 뒤, 전투는 창 정렬과 캡처 실패 줄 사이 · 옛 줄 없음' ('{0}/{1}/{2}' -f
    [regex]::Matches($guiSource, '(?m)^\s*\$lifeLines\.Add\(" - 진행 없음 한도: [^\r\n]*\r?\n\s*\$lifeLines\.Add\(\(Get-RaiseIdleNotice -Seconds \(\[int\]\$numRaiseIdle\.Value\)\)\)\s*$').Count,
    [regex]::Matches($guiSource, "(?m)^\s*\`$lines\.Add\(' - 게임 창 자동 정렬 [^\r\n]*\r?\n\s*\`$lines\.Add\(\(Get-RaiseIdleNotice -Seconds \(\[int\]\`$numRaiseIdle\.Value\)\)\)\r?\n\s*\`$lines\.Add\(' - 화면 캡처 실패 시 일시정지").Count,
    [regex]::Matches($guiSource, '게임 창이 가려지면 자동 복구').Count) '1/1/0'
Assert-Case 'GUI: 워커가 두 원인 조각을 실제로 둔다 (거점 상한 leave / 부활 불가 대기 초과)' ('{0}/{1}' -f ([regex]::Matches($workerSource, "\`$script:abyssLeaveCause = '거점 부활 상한으로'").Count), ([regex]::Matches($workerSource, "\`$script:abyssLeaveCause = '부활 불가 화면 대기 초과로'").Count)) '1/1'
# 2026-10-09 (구현 명세 ① 2.4): 코드 10·코드 4 갈래의 잔여 수집 사본을 종료 처리 첫머리의 공통 최종 수집(Invoke-ExitLogFinalCollect - 모든
#   종료 코드에 한 번, 갈래 앞 한 줄)으로 합쳤습니다. 코드 10 의 퇴장 판별은 그 수집이 끝낸 사유를 읽습니다(행동 = test_abyss_handoff_gui
#   C3·C9, 호출 자리 = test_time_until_mode T4-e 1b). 종료 처리 if 사슬(코드 0·11 갈래 ~ 그 밖 코드)만 AST 로 잘라 주석 뺀 사본으로 봅니다
#   (갈래 머리는 대소문자까지 같은 것만 - 단계 2.6 의 종료 처리 함수들이 매개변수 $ExitCode 로 비슷한 조건을 쓸 수 있어서입니다)
# 2026-10-09 (구현 명세 ① 2.6 · 설계 v11 R2 3.7·3.9 ③): 코드 10 갈래의 첫 문장 = 완료 기록 끝 처리(이번 기동 nonce done - 다음 기동 앞), 바로 다음 =
#   마무리 실행 판별. 퇴장 판별 창은 그 두 문장 뒤부터 잽니다(창에는 주석 자리의 공백도 듦 - 지금 626자)
$guiParsedForExit = [System.Management.Automation.Language.Parser]::ParseInput($guiSource, [ref]$null, [ref]$null)
$exitChainIfs = @($guiParsedForExit.FindAll({ param($node)
      $node -is [System.Management.Automation.Language.IfStatementAst] -and
      $node.Clauses[0].Item1.Extent.Text -ceq '($exitCode -eq 0) -or ($exitCode -eq 11)' }, $true))
Assert-Case 'GUI: 종료 처리 if 사슬(코드 0·11 갈래부터) 1개' $exitChainIfs.Count 1
$exitChainCode = $(if ($exitChainIfs.Count -eq 1) { Remove-SourceComments -Text $exitChainIfs[0].Extent.Text } else { '' })
Assert-Case 'GUI: 코드 10 분기 = 첫 문장 완료 기록 끝 처리 → 마무리 실행 판별 → 퇴장 사유면 streak 0 + 재입장 안내, 아니면 streak++ + 준비 실행 안내 (사유는 갈래 앞 공통 최종 수집이 끝낸 값)' ($exitChainCode -match '(?s)elseif \(\$exitCode -eq 10\) \{\s*if \(-not \(Complete-AbyssExitJournal -ExitCode \$exitCode\)\) \{ return \}\s*if \(\$script:lastLaunchKind -eq ''finish-only''\) \{ Complete-FinishOnlyCycle -ExitCode \$exitCode; return \}[\s\S]{0,1200}?if \(Test-CheckpointLeaveReason -Reason \$script:lastWorkerDoneReason\) \{\s*\r?\n\s*\$script:preparedStreak = 0\s*\r?\n\s*Add-GuiLog ''\[안내\] 사망 화면에서 던전을 나왔[^\r\n]*''\s*\r?\n\s*\} else \{\s*\r?\n\s*\$script:preparedStreak\+\+') $true
$finalCollectCode = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path (Join-Path $projectRoot 'mabinogi_gui.ps1') -Names @('Invoke-ExitLogFinalCollect')))
Assert-Case 'GUI: 종료 처리 갈래 안 Read-NewLogLines 0 (코드 10·코드 4 사본 제거) · 공통 최종 수집이 기본 로그 + 복구 로그를 출처별로 @() 로 읽음 (복구 로그도 - 구현 리뷰 2차 P2 계약)' `
  ('{0}/{1}/{2}' -f [regex]::Matches($exitChainCode, 'Read-NewLogLines').Count,
    [regex]::Matches($finalCollectCode, [regex]::Escape('@(Read-NewLogLines -Path $workerLog -Offset ([ref]$script:logOffset))')).Count,
    [regex]::Matches($finalCollectCode, [regex]::Escape('@(Read-NewLogLines -Path $workerRecoveryLog -Offset ([ref]$script:recoveryLogOffset))')).Count) '0/1/1'
Assert-Case 'GUI: preparedStreak 은 코드 10 외 전부 초기화' `
  ($guiSource -match 'if \(\$exitCode -ne 10\) \{ \$script:preparedStreak = 0 \}') $true
# v2.1.4: 워커 스폰이 임베디드 호스트/기존 powershell 2분기가 되어 try 와 스폰 사이에
# if 분기·주석이 들어옴 - 계약(스폰 실패 → catch null → 복원)은 그대로, 거리만 확장
Assert-Case 'GUI: Start-Process 실패 시 실행 상태 복원' `
  ($guiSource -match 'try \{[\s\S]{0,400}?\$script:worker = Start-Process[\s\S]{0,1200}?워커 시작 실패') $true
Assert-Case 'GUI: Kill 실패 재시도 + 잔존 경고' `
  ($guiSource -match '자동화 프로세스를 종료하지 못했습니다') $true
Assert-Case 'GUI: 임시/백업 청소 실패는 저장 실패 아님' `
  ($guiSource -match 'try \{ if \(\[System\.IO\.File\]::Exists\(\$backupPath\)\) \{ \[System\.IO\.File\]::Delete\(\$backupPath\) \} \} catch \{ \}') $true
Assert-Case 'GUI: 일반 던전 커스텀 로드 stage 형식 검증' `
  ($guiSource -match '\(\[string\]\$crSavedItem\.stage\) -notmatch ''\^?\[12\]-\[123\]\$''') $true
Assert-Case 'GUI: 새 버전 팝업 승인 조회 중 생략' `
  ($guiSource -match '-not \$script:running -and -not \$script:approvalPendingStart') $true
Assert-Case 'GUI: 종료 확인은 UserClosing 만' `
  ($guiSource -match 'CloseReason\]::UserClosing') $true
Assert-Case 'GUI: 프로세스 열거 실패를 실패로 보고' `
  ($guiSource -match '열거 자체가 실패하면[\s\S]{0,200}?\$failed\+\+') $true

# ── 빌드/런처 ─────────────────────────────────────────────────────────────────
Assert-Case '빌드: 해시 대장 없으면 차단(fail-closed)' `
  ($buildSource -match 'release_hashes\.json 이 없습니다') $true
Assert-Case '빌드: released 잠금이 중복 항목도 검사' `
  ($buildSource -match '\$currentReleased\.Count -gt 0') $true
Assert-Case '빌드: PS 문법 검사 내장' `
  ($buildSource -match '\[System\.Management\.Automation\.Language\.Parser\]::ParseFile') $true
Assert-Case '빌드: coordsVersion 타입 검사' `
  ($buildSource -match 'coordsVersion 이 정수') $true
Assert-Case '빌드: 대장 쓰기 직전 재조회' `
  ($buildSource -match '\$freshLedger = Get-Content -LiteralPath \$hashLedgerPath') $true
Assert-Case '런처: LOCALAPPDATA 빈 값 가드' `
  ($launcherSource -match 'IsNullOrEmpty\(localAppData\)') $true
Assert-Case '런처: config 이전은 임시 파일 경유' `
  ($launcherSource -match 'cfgPath \+ "\.migrate\."') $true
Assert-Case '런처: 시스템 PowerShell 절대 경로 우선' `
  ($launcherSource -match 'System32\\WindowsPowerShell\\v1\.0\\powershell\.exe') $true

# ── 3차 전수 검사 반영 (2026-08-01 - 리뷰 조건 포함) ─────────────────────────
# 회귀: 복구 회차가 복귀로 확정된 선택 화면 플래그를 신뢰 (2026-08-13 개정: 진입 버튼으로
# 옵션 화면이 확정된 회차는 죽은 제목의 '고분' 조각이 만드는 선택 화면 오판을 제외)
Assert-Case '3차: 복구 판정이 onSelectionScreen 플래그 신뢰 (+probe 옵션 제외)' `
  ($workerSource -match '\$recoveryOnSelection = \(-not \$optionsByProbe\) -and \(\$onSelectionScreen -or \(Test-DgSelectionTitle') $true
# 회귀: 마감 throw 직전 성공 화면(클리어/결과/보상) 최종 탐침 + 탐침 중 캡처 실패 동결
# 2026-09-21: 선택 화면은 성공 화면에서 제외 - 오버레이는 전투 중에도 열려 완료 증거가 못 되고, 탐침에 남기면 불명 오버레이가
# 마감을 영영 넘깁니다 (test_abyss_screen_signatures 가 부재를 단언). 3상태 + HUD 부재만 남음.
Assert-Case '3차: 마감 직전 성공 화면 최종 탐침(3상태+HUD 부재 - 선택 화면 제외)' `
  ($workerSource -match 'elseif \(\(Test-DungeonClearPrompt -Game \$Game\) -or\s+\(\$FindResultButton[\s\S]{0,120}Test-HomeEndEscHud[\s\S]{0,200}Test-ExitButton -Game \$Game\) -and -not \(Test-HomeEndEscHud -Game \$Game\)\)\) \{') $true
Assert-Case '3차: 최종 탐침 중 캡처 실패도 동결' `
  ([regex]::Matches($workerSource, '\} elseif \(\$script:screenCaptureFailing(?: -or \(\$script:captureFailSerial -ne \$deadlineSerial\))?\) \{').Count -ge 2) $true   # 09-25: 마감 블록의 동결 분기는 일련번호도 대조 (구현 리뷰 2차)
# 과소 게이트 보강: 사용 경로 재판독 null + 미사용 경로 유효 밖 값
Assert-Case '3차: 사용 경로 재판독 null 커스텀 정지' `
  ($workerSource -match '소모량 재판독도 실패했습니다[\s\S]{0,120}exit 4') $true
Assert-Case '3차: 미사용 게이트가 유효 밖 값도 차단' `
  ($workerSource -match '\(\$null -eq \$offCost -or -not \(\$dgValidCosts -contains \$offCost\)\)') $true
# 잔상 가드: 방금 카드 클릭 직후의 유효값 불일치는 정정 클릭 금지
# ※ 존재 여부가 아니라 **개수**로 셉니다. 같은 소모량 교차 검증이 던전 정방향/사냥터 정방향
#   두 곳에 복제돼 있는데, 2026-07-29 잔상 가드가 던전에만 들어가고 사냥터는 1년 가까이
#   빠진 채였습니다(08-09 감사 적발 - 회차마다 은동전 10개 손실). 존재 검사는 한 곳만
#   고쳐도 초록이라 비대칭을 오히려 조장합니다. 복제된 판정은 가드도 개수로 고정합니다.
Assert-Case '3차: 정정 클릭 잔상 가드(coin/loot 클릭 공통) - 던전+사냥터 2곳' `
  ([regex]::Matches($workerSource, '\(\$coinToggleClicked -or \$lootToggleClicked\) -and \$coinToggleOk -and \$lootToggleOk').Count) 2
Assert-Case '3차: 클릭했으나 확인 실패 시 무클릭 재판독 - 던전+사냥터 2곳' `
  ([regex]::Matches($workerSource, '\} elseif \(\$coinToggleClicked -or \$lootToggleClicked\) \{').Count) 2

# ── 반환값 의미 분리 (2026-08-09 감사) ──────────────────────────────────────
# Set-DgToggleCard 의 $true 는 '설정 반영'까지만 뜻합니다. 클릭 후 글자를 못 읽어도
# '재확인 생략'으로 $true 를 돌려주기 때문입니다. 그런데 호출부의 교차 검증 생략 게이트는
# 주석상 '재판독으로 확인했으니 생략'이라 적혀 있어, 재판독 없이도 안전장치가 꺼졌습니다.
# → '상태를 실제로 확인함'을 $script:dgToggleRechecked 로 분리하고 4개 게이트가 요구합니다.
Assert-Case '분리: dgToggleRechecked 초기화 1곳' `
  ([regex]::Matches($workerSource, '\$script:dgToggleRechecked = \$false').Count) 1
Assert-Case '분리: dgToggleRechecked 참 설정은 상태 확인 경로 1곳뿐' `
  ([regex]::Matches($workerSource, '\$script:dgToggleRechecked = \$true').Count) 1
Assert-Case '분리: 참 설정이 상태 일치 분기 안에 있음' `
  ($workerSource -match 'if \(\$isSelected -eq \$WantSelected\) \{[\s\S]{0,300}\$script:dgToggleRechecked = \$true') $true
Assert-Case '분리: 재확인 생략 경로는 참으로 만들지 않음' `
  ($workerSource -match '재확인 생략[\s\S]{0,80}return \$true') $true
Assert-Case '분리: 정방향 잔상 게이트가 rechecked 요구 - 던전+사냥터 2곳' `
  ([regex]::Matches($workerSource, '\$coinToggleRechecked -and \$lootToggleRechecked').Count) 2
Assert-Case '분리: 역방향 생략 게이트가 rechecked 요구 - 던전+사냥터 2곳' `
  ([regex]::Matches($workerSource, '\$coinToggleClicked -and \$coinToggleOk -and \$coinToggleRechecked').Count) 2
Assert-Case '분리: rechecked 없는 옛 역방향 게이트 잔존 없음' `
  ([regex]::Matches($workerSource, '\$coinToggleClicked -and \$coinToggleOk\)').Count) 0
Assert-Case '분리: 심층은 더블 루팅 카드가 없어 rechecked 기본 참' `
  ($workerSource -match '\$lootToggleRechecked = \$true[\s\S]{0,120}if \(-not \$deepMode\)') $true

# 게이트 진리표: '클릭했다'만으로는 교차 검증을 생략할 수 없습니다.
function Test-SkipCrossCheck {
  param([bool]$Clicked, [bool]$Ok, [bool]$Rechecked)
  return [bool]($Clicked -and $Ok -and $Rechecked)
}
Assert-Case '진리표: 클릭+반영+재판독 = 생략 허용' (Test-SkipCrossCheck $true $true $true) $true
Assert-Case '진리표: 클릭+반영이지만 재판독 실패 = 생략 금지' (Test-SkipCrossCheck $true $true $false) $false
Assert-Case '진리표: 클릭 안 함 = 생략 금지' (Test-SkipCrossCheck $false $true $true) $false
Assert-Case '진리표: 설정 미반영 = 생략 금지' (Test-SkipCrossCheck $true $false $true) $false

# ── 재화 부족 폴백도 같은 기준 (2026-08-09 리뷰 2차 적발) ────────────────────
# 잔량 부족으로 카드를 끄는 폴백 4곳이 Set-DgToggleCard 결과를 **버리거나**(| Out-Null)
# 반환값만 보고 $effectiveLoot/$effectiveCoin 을 내리고 있었습니다. 실제로는 카드가 켜진
# 채인데 자동화만 '껐다'고 믿으면, 이후 필요량이 10 으로 내려가 20 이 드는 판에 그대로
# 입장해 재화를 더 씁니다. 앞의 게이트들만 고치고 폴백을 빠뜨린 것이 이번 적발입니다.
Assert-Case '폴백: 토글 결과를 버리는 호출 없음(| Out-Null 금지)' `
  ([regex]::Matches($workerSource, 'Set-DgToggleCard[^\r\n]*\| Out-Null').Count) 0
Assert-Case '폴백: 해제 확인은 Ok + Rechecked 동시 요구 4곳(던전3 + 사냥터1)' `
  ([regex]::Matches($workerSource, '\$(?:lootOffOk|coinOffOk|htLootOffOk) -and \$script:dgToggleRechecked').Count) 4
Assert-Case '폴백: 미확인이면 필요량을 낮추지 않는다는 안내 4곳' `
  ([regex]::Matches($workerSource, '해제를 확인하지 못했습니다[^\r\n]*켜진 것으로 간주').Count) 4
# latch 는 성공/실패 무관 (Set-DgToggleCard 는 내부 재클릭이 있어 루프 반복 호출 금지 계약)
Assert-Case '폴백: lootFallbackDone latch 가 확인 분기 밖에 있음' `
  ([regex]::Matches($workerSource, '(?m)^\s*\$lootFallbackDone = \$true\s*$').Count) 2
Assert-Case '폴백: 사냥터 공짜 재시도는 확인된 경우에만' `
  ($workerSource -match '\$htLootOffOk -and \$script:dgToggleRechecked\) \{\s*\r?\n\s*\$effectiveLoot = \$false\s*\r?\n\s*\$enterTry--') $true
# 다중 스케일 1~2회전 (첫 회전 화면 전환 대비)
Assert-Case '3차: 카드 다중 스케일 1~2회전' `
  ($workerSource -match 'if \(\$setTry -le 2\) \{ \$cardScales = @\(5, 3, 4\) \}') $true
# 복귀 함수: 선택 화면 return 직전 안전 중지 소비
# ★ 8차 점검: 이 단언도 주석 앵커였습니다. 계약의 핵심은 '**예약 파일을 실제로 소비(삭제)한
#   뒤** 종료한다' 인데, 소비 게이트(`Test-Path $safeStopFlagPath`)와 삭제가 패턴에 없어서
#   게이트를 항상 거짓으로 만들어도 통과했습니다. 그러면 예약이 다음 실행으로 새어 나가
#   헛 조기 종료가 됩니다(3차 점검이 고친 회귀 그대로). 코드 사본으로 3요소를 함께 봅니다.
# 2026-09-30 ⑥e 설계 2.14(09-30 리뷰5 P1-1): 복귀 완료는 선택 화면 판독 자리가 아니라 회전 서두의 완료 블록 `if ($selectionConfirmed) {` 한 곳으로
#   옮겼습니다(워커 자신의 '어비스' 클릭 출처가 살아 있는 판독이 예약 → 다음 회전 서두에서 소비·종료·완료 로그). 앵커만 그 블록으로 바꾸고 3요소는 그대로
$abyssBackBody = [string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Return-ToAbyssSelection'))
$abyssBackCode = (($abyssBackBody -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
# 2026-10-25 구현 명세 ⑤b5 명세 리뷰 2 RV-9: 삭제와 종료 사이에 마무리 실행 'left'(거점 퇴장 - 코드 4)의 문구 갈래(elseif)가 들어가 그 거리가 266 → 418자 -
#   삭제 → 종료 창만 400 → 600 (다음 'exit $SafeStopExitCode' 는 1만 자 넘게 떨어진 W 확정 뒤 블록이라 이 블록의 종료를 지운 변이는 그대로 잡힘)
Assert-Case '3차: 선택 화면 복귀 직전 안전 중지 소비(게이트+삭제+종료)' `
  ([bool]($abyssBackCode -match '(?s)if \(\$selectionConfirmed\) \{.{0,600}?Test-Path -LiteralPath \$safeStopFlagPath.{0,400}?Remove-Item -LiteralPath \$safeStopFlagPath.{0,600}?exit \$SafeStopExitCode')) $true
# GUI: 혼합 잠금 이전 상태 저장/복원 왕복
Assert-Case '3차: 혼합 잠금 진입 시 이전 상태 저장' `
  ($guiSource -match '\$mixState\.PrevInfinite = -not \[bool\]\$RbCount\.Checked[\s\S]{0,60}\$mixState\.PrevLaps') $true
Assert-Case '3차: 혼합 잠금 해제 시 복원(+범위 보정)' `
  ($guiSource -match 'if \(\[bool\]\$mixState\.PrevInfinite\) \{ \$RbInfinite\.Checked = \$true \}[\s\S]{0,400}\$NumLaps\.Minimum') $true
# GUI: Kill 대기 타임아웃화 (무기한 WaitForExit 제거, timeout=false 를 재시도로 연결)
Assert-Case '3차: 무기한 WaitForExit() 제거' `
  ([regex]::Matches($guiSource, '\.WaitForExit\(\)').Count) 0
Assert-Case '3차: WaitForExit(10000) false → 재시도 연결 2곳' `
  ([regex]::Matches($guiSource, 'WaitForExit\(10000\)\) \{ \$\w+ = \$true \} else \{ \$\w+ = \$true \}').Count) 2
# 빌드: releases null 거부(초기+재조회), coordsVersion 범위
Assert-Case '3차: 대장 releases null 거부 2곳' `
  ([regex]::Matches($buildSource, '-and \$null -ne \$(ledger|freshLedger)\.releases').Count -ge 2) $true
Assert-Case '3차: coordsVersion 범위 0~100000' `
  ($buildSource -match '\$configVerNumber -lt 0 -or \$configVerNumber -gt 100000') $true
# 런처: PID 임시 파일명 + powershell fail-closed
Assert-Case '3차: 런처 임시 파일명 PID 포함' `
  ($launcherSource -match '\.migrate\." \+ Process\.GetCurrentProcess\(\)\.Id \+ "\.tmp') $true
Assert-Case '3차: 런처 powershell 이름 검색 fallback 제거' `
  ($launcherSource -notmatch 'psExe = "powershell\.exe"') $true

# ── v1.2.1: 코드 4 상태줄에 실제 [완료] 사유 표시 (2026-08-02 오해 실사례) ──────────
Assert-Case 'GUI: [완료] 사유 수집 3곳(타이머 기본/복구 + 공통 최종 수집의 줄 처리 1곳) - 2026-09-25 거점 퇴장 판별용 잔여 수집 추가로 4, 2026-10-09 코드 10·코드 4 사본을 공통 최종 수집으로 합쳐 3' `
  ([regex]::Matches($guiSource, "match '\\\[완료\\\]\\s\*\(\.\+\)'").Count) 3
Assert-Case 'GUI: 코드 4 상태줄이 실제 사유 우선 + 범용 폴백(생활 분기 선행)' `
  ($guiSource -match '\$code4Reason = "조건 정지: \$code4Reason"[\s\S]{0,400}elseif \(\$script:mainCategory -eq ''life''\)[\s\S]{0,400}elseif \(\$rbCatDeep\.Checked\)') $true
# v2.1.4: 계약은 '사유 초기화가 워커 스폰보다 앞' - 스폰 앵커를 powershell 고정 문자열에서
# 첫 스폰($script:worker = Start-Process)으로 바꿈 (임베디드 분기가 먼저 와도 성립)
Assert-Case 'GUI: 회차 시작 시 사유 초기화' `
  ($guiSource -match '\$script:lastWorkerDoneReason = ''''[\s\S]{0,900}?\$script:worker = Start-Process') $true

# ── v1.2.1: 오클릭 사고(08-02 22:02 - 커서 간섭 클릭이 재화줄을 눌러 화면 가림) ──
# ★ 앵커를 **로그 문구에서 코드 구조로** 격상했습니다 (2026-08-10). 원래는 경고 문구
#   '오클릭 방지를 위해 이번 클릭을 건너뜁니다' 를 앵커로 삼았는데, 문구를 [안내]/[경고]
#   2단계로 바꾸자 이 단언이 깨졌습니다. 이 단언이 지키려는 것은 문구가 아니라 **안전 게이트**
#   (커서를 확인 못 하면 클릭을 쏘지 않는다)이므로, 문구가 어떻게 바뀌든 살아남게 고칩니다.
#   판정 → 게이트 → mouse_event 순서가 유지되는지를 봅니다.
# v2.1.6 양보 확장: 반환 직전에 생략 원인 메타('cursor-not-ready') 기록이 계약에 추가됨
Assert-Case '워커: 커서 미확인 시 클릭 건너뜀(강행 제거)' `
  ($workerSource -match "Get-CursorClickWarnAction[\s\S]{0,1500}if \(-not \`$cursorReady\) \{ \`$script:lastClickSkipReason = 'cursor-not-ready'; return \}[\s\S]{0,900}mouse_event\(0x0002") $true
Assert-Case '워커: 보유한 재화 화면 감지 조각(유한/보유+재화)' `
  ($workerSource -match "Contains\('보유'\) -or \`$ccTitle\.Contains\('유한'\)\) -and \`$ccTitle\.Contains\('재화'\)") $true
Assert-Case '워커: 재화 화면 닫기 배선 2곳(클리어 대기+결과 대기)' `
  ([regex]::Matches($workerSource, 'if \(Close-CurrencyOverviewScreen -Game \$Game\) \{ continue \}').Count) 2

# ── v1.2.1: 월요일 6시 주간 리셋 팝업이 복귀 대기를 막던 사고(08-03 06:02) ─────────
Assert-Case '워커: 주간 리셋 팝업 소함수 추출' `
  ($workerSource -match 'function Close-WeeklyCoopResetPopup[\s\S]{0,900}협동[\s\S]{0,300}참여') $true
# v2.1.6 태그 동적화: 던전/심층 공용 흐름의 배선 2곳(복귀 대기·다음 층 대기)이 리터럴
# '[던전] '에서 동적 태그로 바뀌어 아래 두 카운트로 분해 (합계 = 기존 6곳 계약과 동일 +
# 클리어/결과 대기 2곳은 별도 단언). 리터럴 잔존 = 사냥터 1 + 생활 사이클 3.
Assert-Case '워커: 주간 리셋 팝업 배선 - 리터럴 태그 4곳(사냥터1+생활3)' `
  ([regex]::Matches($workerSource, "if \(Close-WeeklyCoopResetPopup -Game \`$Game -LogPrefix '\[").Count) 4
Assert-Case '워커: 복귀 대기 공지 팝업 닫기 2곳' `
  ([regex]::Matches($workerSource, '공지 게시판 팝업 감지 - X로 닫기 \(복귀 대기 중\)').Count) 2
Assert-Case '워커: 이벤트 스킵이 소함수 호출로 치환' `
  ($workerSource -match 'if \(Close-WeeklyCoopResetPopup -Game \$Game -LogPrefix \$LogPrefix\) \{ return \$true \}') $true

# ── v1.2.1: 게임 프리즈 제보(08-02 타 PC) 반영 ─────────────────────────────────
Assert-Case '워커: Test-KnownScreen 에 클리어/결과 화면 포함(이벤트 오인 방지)' `
  ($workerSource -match 'if \(Test-DungeonClearPrompt -Game \$Game\) \{ return \$true \}\s+if \(Find-DgRetryButtonPoint -Game \$Game\) \{ return \$true \}') $true
Assert-Case '워커: 결과 대기 타임아웃 시 클리어 잔존 재판정 + 무응답 안내' `
  ($workerSource -match 'Test-DungeonClearPrompt -Game \$Game\)\) \{\s+throw ''클리어 화면이 터치에 반응하지 않습니다[\s\S]{0,120}throw \$MissingMessage') $true

# ── v1.2.1: 08-03 실사고 2건 (06:02 협동 미션 전체 창 / 08:50 1908 창 알약 판독 전멸) ──
# 협동 미션 전체 창: 순수 판정 소함수('협동' AND ('미션' OR '미선')) - 진리표는 test_weekly_coop_popup
Assert-Case '워커: 협동 창 제목 판정 소함수(미선 이형 포함)' `
  ($workerSource -match "function Test-CoopMissionBoardTitle[\s\S]{0,900}Contains\('협동'\) -and \(\`$t\.Contains\('미션'\) -or \`$t\.Contains\('미선'\)\)") $true
# 제목 ROI 판독은 s3→s4 사다리 - '판정 참'만 조기 종료 (1810 창 s3 '미선' 깨짐 실사고, 타 PC 1810 창)
Assert-Case '워커: 협동 창 판독 사다리 @(3,4)' `
  ($workerSource -match 'foreach \(\$boardScale in @\(3, 4\)\)') $true
# 닫기 함수: 감지 + Focus 후 재확인(스테일 방지) 두 번 모두 같은 판독 함수 사용
Assert-Case '워커: 협동 창 닫기 - Focus 전후 이중 확인' `
  ([regex]::Matches($workerSource, 'if \(-not \(Test-CoopMissionBoardVisible -Game \$Game\)\) \{ return \$false \}').Count) 2
# X(1228,67) 클릭 = 보유한 재화 창과 동일 위치 - 두 함수 각각 1곳씩
Assert-Case '워커: 우상단 X(1228,67) 클릭 2곳(재화 창+협동 창)' `
  ([regex]::Matches($workerSource, 'Click-GamePoint -Game \$Game -ReferenceX 1228 -ReferenceY 67').Count) 2
# 배선 ①: 입장/매칭 스윕 (스윕을 쓰는 입장 대기·복귀 대기·시작 판정 일괄 커버)
Assert-Case '워커: 협동 창 닫기 - 스윕 배선' `
  ([regex]::Matches($workerSource, 'if \(Close-CoopMissionBoardScreen -Game \$Game\) \{ return \$true \}').Count) 1
# 배선 ②: 이벤트 스킵 - 범용 '건너'/'지원'/'확인' 탐색보다 먼저 (리뷰 순서 조건)
Assert-Case '워커: 협동 창 닫기 - 이벤트 스킵 선두 배선' `
  ($workerSource -match 'if \(Close-CoopMissionBoardScreen -Game \$Game -LogPrefix \$LogPrefix\) \{ return \$true \}[\s\S]{0,300}\$skipPoint = Find-GameTextPoint') $true
# 배선 ③④: 클리어 대기 + 결과 대기 (주간 리셋 팝업과 협동 창 각 2곳)
Assert-Case '워커: 협동 창 닫기 - 클리어/결과 대기 배선 2곳' `
  ([regex]::Matches($workerSource, 'if \(Close-CoopMissionBoardScreen -Game \$Game -LogPrefix "\$\(\$script:contentTag\) "\) \{ continue \}').Count) 2
# v2.1.6 태그 동적화로 4곳 = 클리어/결과 대기 2 + 복귀 대기 1 + 다음 층 대기 1
Assert-Case '워커: 주간 리셋 팝업 - 동적 태그 배선 4곳(클리어·결과2+복귀+다음층)' `
  ([regex]::Matches($workerSource, 'if \(Close-WeeklyCoopResetPopup -Game \$Game -LogPrefix "\$\(\$script:contentTag\) "\) \{ continue \}').Count) 4
# 배선 ⑤: '다음 층으로' 전환 대기 - 복귀 대기와 같은 블로커 계약 (스윕+주간 리셋)
Assert-Case '워커: 다음 층 대기 - 스윕+주간 리셋 배선(재클릭 판정 앞)' `
  ($workerSource -match ('if \(Invoke-PurchasePopupSweep -Game \$Game\) \{ continue \}\s+' +
    'if \(Close-WeeklyCoopResetPopup -Game \$Game -LogPrefix "\$\(\$script:contentTag\) "\) \{ continue \}\s+' +
    '\$floorAgainPoint = Find-DgNextFloorButtonPoint')) $true

# ── v2.0.0: 대분류(전투/생활) GUI 단계 (2026-08-05 시안 확정, 리뷰 조건 A~G) ─────────
# 시작 이중 차단 (조건 D): 버튼 핸들러 서두 + 승인 비동기 콜백 경유(Invoke-StartAutomation) 서두
Assert-Case 'GUI: 생활 시작 차단 - btnStart 핸들러 서두' `
  ($guiSource -match '\$btnStart\.Add_Click\(\{\s+#[^\r\n]*\r?\n    if \(Test-LifeStartBlocked\) \{ return \}') $true
Assert-Case 'GUI: 생활 시작 차단 - Invoke-StartAutomation 서두(비동기 우회 차단)' `
  ($guiSource -match 'function Invoke-StartAutomation \{[\s\S]{0,900}?if \(Test-LifeStartBlocked\) \{ return \}') $true
# 대분류 전환 단일 진입점 (조건 B) + 실행 중 전환 금지 (조건 C)
Assert-Case 'GUI: Set-MainCategory 단일 진입점(실행 중 금지 포함)' `
  ($guiSource -match 'function Set-MainCategory \{[\s\S]{0,700}?if \(\$script:running\) \{ return \}') $true
Assert-Case 'GUI: 실행 중 대분류 버튼 잠금(Set-UiRunning)' `
  (($guiSource -match '\$btnCatBattle\.Enabled = \(-not \$IsRunning\)') -and
   ($guiSource -match '\$btnCatLife\.Enabled = \(-not \$IsRunning\)')) $true
# 테마 일괄 적용 후 상태 스타일 재적용 (조건 E)
Assert-Case 'GUI: 테마 후 대분류/슬라이더 스타일 재적용' `
  ($guiSource -match 'Apply-HoneyTheme -Root \$form[\s\S]{0,1200}?Update-MainCategoryVisual\s+Update-LifeSliders') $true
# updateCategoryPanels 생활 게이트 (조건 B): 전투 플래그 전부 (-not isLife) 게이트.
# 2026-08-08 생활 채집에 커스텀 반복이 생기면서 커스텀 게이트만 '사냥터 제외 + 생활은
# 채집만'으로 바뀌었습니다 (가공은 리스트 자체가 없어 여전히 제외)
# 2026-08-15 기타 신설: 전투 플래그는 $isBattle(생활·기타 아님)로, 커스텀 게이트는 기타 제외
Assert-Case 'GUI: 카테고리 패널 갱신에 3상태 게이트 (battle/life/etc)' `
  (($guiSource -match '\$isDungeon = \$isBattle -and \$rbCatDungeon\.Checked') -and
   ($guiSource -match '\$supportsCustom = \(-not \$isEtc\) -and \(-not \$isHunting\) -and \(\(-not \$isLife\) -or \$isLifeGather\)')) $true
# 승인 오버레이 확장 (조건 A): (15,42) 유지 + 높이 158 + 미승인 시 대분류 잠금
Assert-Case 'GUI: 승인 오버레이 514x158 + 대분류 승인 잠금' `
  (($guiSource -match '\$grpApproval\.Size = New-Object System\.Drawing\.Size\(514, 158\)') -and
   ($guiSource -match '\$btnCatBattle\.Enabled = \$approved')) $true
# config 스키마 5 (조건 F): mainCategory 최상위 이전 + life 섹션 allowlist
Assert-Case 'GUI: 마이그레이션 - mainCategory 이전 + life/etc allowlist' `
  (($guiSource -match "if \(\`$usr\.PSObject\.Properties\['mainCategory'\]\) \{ \`$def\.mainCategory = \`$usr\.mainCategory \}") -and
   ($guiSource -match "'deepCustomRepeat', 'lifeCustomRepeat', 'assist', 'life', 'etc'\)")) $true
$auditConfigJson = Get-Content (Join-Path $projectRoot 'config.json') -Raw -Encoding UTF8 | ConvertFrom-Json
# 스키마 9 (2026-08-15): etc(기타 - 고양이 상인) 섹션 신설 → 10 (09-25 거점 부활 상한) → 11 (10-08 커스텀 진행 세대 progressGeneration) → 12 (ui.theme) → 13 (12-10 ⑥b 어비스 partyRole)
#   → 14 (12-13 어비스 '우연한 만남' 토글 라벨 자기앵커 - clickPoints.abyssChanceToggle 키 삭제)
#   → 15 (12-20 어시스트 스위치 · 자동사냥 버튼을 모양으로 찾음 - clickPoints.autoHuntIcon · assistToggle 키 삭제)
#   → 16 (12-23 어비스 카드를 이름으로 찾음 - dungeons.profiles · clickPoints.abyssCard 키 삭제)
#   → 17 (12-27 다른 창에 가려졌을 때 게임을 올리기까지의 초 - focus.onlyWhenUserIdleSeconds 의 처음 값 15 → 60)
Assert-Case 'config: 스키마 17 + mainCategory 기본 battle + life/etc 섹션' `
  (([int]$auditConfigJson.configSchemaVersion -eq 17) -and ([string]$auditConfigJson.mainCategory -eq 'battle') -and
   ($null -ne $auditConfigJson.life) -and ([string]$auditConfigJson.life.skill -eq 'daily') -and
   ($null -ne $auditConfigJson.etc) -and ([string]$auditConfigJson.etc.content -eq 'catMerchant')) $true
# 다른 창에 가려졌을 때 게임을 올리기까지의 초: 설정 파일 · 워커의 기본값(키가 없을 때) · 패널 칸의 처음 값이 같아야, 파일을 지우거나 키가 없던 사람도 같은 60초입니다
$raiseIdleDefault = [regex]::Matches($workerSource, "(?m)^\`$refocusIdleSeconds\s+= Get-ConfigInteger \`$config @\('focus', 'onlyWhenUserIdleSeconds'\) (\d+) 0 3600\s*$")
Assert-Case "config: 게임을 올리기까지의 초 - 설정 파일 · 워커 기본값 · 패널 칸이 모두 60" ('{0}/{1}/{2}' -f [int]$auditConfigJson.focus.onlyWhenUserIdleSeconds,
    $(if ($raiseIdleDefault.Count -eq 1) { $raiseIdleDefault[0].Groups[1].Value } else { "대입 $($raiseIdleDefault.Count)곳" }), [regex]::Matches($guiSource, '(?m)^\$numRaiseIdle\.Value = 60\s*$').Count) '60/60/1'
Assert-Case "config: 다시 올리는 주기(refocusEverySeconds) 8 은 그대로 · 설명 글 셋이 새 동작을 말함 (0 = 손을 떼면 바로)" ('{0}/{1}/{2}/{3}' -f [int]$auditConfigJson.focus.refocusEverySeconds,
    [int]([string]$auditConfigJson.focus.'_설명').Contains('기다린 시간은 제한 시간에 넣지 않습니다'), [int]([string]$auditConfigJson.focus.'_refocusEverySeconds').Contains('다른 창이 게임을 가려 기다리는 일에는 쓰지 않습니다'),
    [int]([string]$auditConfigJson.focus.'_onlyWhenUserIdleSeconds').Contains('0 = 손을 떼면 바로')) '8/1/1/1'
# 버전 번호를 고정값으로 박으면 올릴 때마다 이 테스트가 깨집니다 (2026-08-09 v2.0.1 에서 발생).
# 여기서 지켜야 할 계약은 '어떤 번호인가'가 아니라 **$appVersion 이 GUI 에 단일 선언으로
# 존재하고 형식이 유효한가**(빌드가 이 값을 exe 버전으로 삼음) 입니다.
Assert-Case 'GUI: $appVersion 단일 선언 + 형식 유효' `
  ([regex]::Matches($guiSource, "(?m)^\`$appVersion = '\d+\.\d+\.\d+'").Count) 1
# 생활 스킬 아이콘: 내장 base64 9종을 실제 .NET 디코드로 검증 (2026-08-05 - 손 전사 손상으로
# herb 등 5종이 조용히 깨졌던 사고. 회귀 가드가 실디코드를 안 해서 못 잡았음 - 리뷰 권고)
Add-Type -AssemblyName System.Drawing
$iconDecodeOk = 0
$iconIds = @('daily', 'wood', 'mining', 'herb', 'wool', 'harvest', 'hoe', 'insect', 'fishing')
foreach ($iconId in $iconIds) {
  $iconMatch = [regex]::Match($guiSource, "(?m)^  $iconId = '([A-Za-z0-9+/=]+)'")
  if (-not $iconMatch.Success) { continue }
  try {
    $iconStream = New-Object System.IO.MemoryStream(, [Convert]::FromBase64String($iconMatch.Groups[1].Value))
    $iconTmp = [System.Drawing.Image]::FromStream($iconStream)
    $iconBmp = New-Object System.Drawing.Bitmap($iconTmp)
    $iconTmp.Dispose(); $iconStream.Dispose()
    # 스트림 해제 후에도 픽셀 접근 가능해야 함 (Bitmap 사본 분리 계약)
    # 24px = 카드 높이 56 에서 글자와 안 겹치는 실측 크기 (2026-08-05 배치 비교로 확정)
    if ($iconBmp.Width -eq 24 -and $iconBmp.Height -eq 24 -and $null -ne $iconBmp.GetPixel(12, 12)) { $iconDecodeOk++ }
    $iconBmp.Dispose()
  } catch { }
}
Assert-Case 'GUI: 생활 아이콘 base64 9종 실디코드(24x24 + 사본 분리)' $iconDecodeOk 9
# 대분류 버튼 아이콘 3종 (공격력=전투/생활력=생활, 20px - 2026-08-05 사용자 제공.
# 2026-08-15 +1: catEtc = 기타(work1.png 64px → 20px 축소 내장, 사용자 제공))
$catIconOk = 0
foreach ($catIconId in @('catBattle', 'catLife', 'catEtc')) {
  $catIconMatch = [regex]::Match($guiSource, "(?m)^  $catIconId = '([A-Za-z0-9+/=]+)'")
  if (-not $catIconMatch.Success) { continue }
  try {
    $catIconStream = New-Object System.IO.MemoryStream(, [Convert]::FromBase64String($catIconMatch.Groups[1].Value))
    $catIconTmp = [System.Drawing.Image]::FromStream($catIconStream)
    $catIconBmp = New-Object System.Drawing.Bitmap($catIconTmp)
    $catIconTmp.Dispose(); $catIconStream.Dispose()
    if ($catIconBmp.Width -eq 20 -and $catIconBmp.Height -eq 20 -and $null -ne $catIconBmp.GetPixel(10, 10)) { $catIconOk++ }
    $catIconBmp.Dispose()
  } catch { }
}
Assert-Case 'GUI: 대분류 버튼 아이콘 3종 실디코드(20x20)' $catIconOk 3
# 글자 정중앙 + 아이콘이 글자 바로 왼쪽 (2026-08-05 정렬 수렴: 묶음 중앙 = 글자 밀림 /
# 독립 정렬 = 아이콘이 구석 - Button.Image 로는 불가 → Paint 로 글자 폭 기준 직접 그리기)
Assert-Case 'GUI: 대분류 아이콘 - Paint 직접 그리기(글자 폭 기준 인접 좌표)' `
  ($guiSource -match 'MeasureText\(\$Sender\.Text, \$Sender\.Font\)[\s\S]{0,300}?- \$paintIcon\.Width - 6') $true
# 2026-08-15 개정: 기타 버튼도 아이콘 포함 - Paint 배선 3곳
Assert-Case 'GUI: 대분류 Paint 배선 3곳 + 상태 변경 시 Invalidate' `
  (([regex]::Matches($guiSource, 'Add_Paint\(\{ Invoke-MainCatButtonPaint -Sender \$this -PaintArgs \$_ \}\)').Count -eq 3) -and
   ($guiSource -match '\$catButton\.Invalidate\(\)')) $true
# 흰 원본 아이콘은 크림 비활성 버튼에서 안 보임 → 진갈색 틴트 사본을 상태별 사용 (스모크 실측)
# 2026-08-15: 틴트 대상 목록에 catEtc 포함 필수 - 빠지면 비활성 기타 버튼에서 아이콘이
# 안 보임 (흰 원본이 크림 배경에 그려짐. 변이 검증에서 미적발로 드러나 가드 추가)
Assert-Case 'GUI: 대분류 아이콘 비활성용 틴트 사본 생성+상태별 사용 (3종 전부)' `
  (($guiSource -match "\`$script:lifeSkillIcons\[\`$catIconId \+ 'Dark'\] = \`$catDarkIcon") -and
   ($guiSource -match "ContainsKey\(\`$paintIconKey \+ 'Dark'\)") -and
   ($guiSource.Contains("foreach (`$catIconId in @('catBattle', 'catLife', 'catEtc'))"))) $true
# 카드 정렬 회귀 가드 (2026-08-05 실기 제보: TopCenter/BottomCenter 분리 정렬은 카드 높이
# 56 에서 아이콘·글자가 겹침 - '중앙 쌓기' 조합을 고정. 크기 134×56 은 스킬/대상 카드 2곳)
Assert-Case 'GUI: 생활 카드 아이콘 중앙 쌓기 정렬(겹침 회귀 방지)' `
  ($guiSource -match '\$lifeCard\.TextImageRelation = \[System\.Windows\.Forms\.TextImageRelation\]::ImageAboveText\s+\$lifeCard\.ImageAlign = \[System\.Drawing\.ContentAlignment\]::MiddleCenter\s+\$lifeCard\.TextAlign = \[System\.Drawing\.ContentAlignment\]::MiddleCenter') $true
Assert-Case 'GUI: 생활 카드 크기 134×56 (스킬+대상 2곳)' `
  ([regex]::Matches($guiSource, '\$lifeCard\.Size = New-Object System\.Drawing\.Size\(134, 56\)').Count) 2
# 슬라이더 애니메이션 (2026-08-05 사용자 확정 320ms - 리뷰 조건: 잠금 게이트/Stop 계약/종료 정리)
Assert-Case 'GUI: 슬라이드 320ms 상수' `
  ($guiSource -match '\$script:lifeSlideDurationMs = 320') $true
# 계약의 뜻은 '틱 본문을 인라인 클로저로 쓰지 말고 **명명 함수 한 줄 호출**로 두라'입니다.
# 10차에서 예외 가드(try/catch)를 두르면서 형태가 한 줄에서 여러 줄로 바뀌었으므로,
# '한 줄 리터럴' 대신 **명명 함수 호출 + 다른 로직 없음**으로 확인합니다.
$slideTickBlock = [regex]::Match($guiSource, '(?s)\$script:lifeSlideTimer\.Add_Tick\(\{(.*?)\r?\n  \}\)')
Assert-Case 'GUI: 슬라이드 틱 블록을 찾음' ([bool]$slideTickBlock.Success) $true
$slideTickCode = (($slideTickBlock.Groups[1].Value -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
Assert-Case 'GUI: 슬라이드 틱 = 명명 함수(클로저 금지 계약)' `
  ([bool]($slideTickCode -match '(?m)^\s*Invoke-LifeSlideTick\s*$')) $true
Assert-Case 'GUI: 슬라이드 틱 본문에 다른 로직 없음(가드 + 호출뿐)' `
  ([bool]($slideTickCode -notmatch 'lifeSlide(Active|From|To|Start)')) $true
# 무인 운용 보호: 틱 예외가 밖으로 나가면 모달 오류 창이 떠 메시지 루프가 멈춥니다 (10차 실측)
Assert-Case 'GUI: 슬라이드 틱도 예외 가드' `
  ([bool]($slideTickCode -match '(?s)try \{.*\} catch \{')) $true
Assert-Case 'GUI: 화살표 4곳 Start-LifeSlide 경유' `
  ([regex]::Matches($guiSource, 'Start-LifeSlide -Slider ''(skill|target)'' -Direction -?1').Count) 4
Assert-Case 'GUI: 슬라이드 잠금 가드(카드 2곳+Start 서두)' `
  ([regex]::Matches($guiSource, 'if \(\$script:lifeSlideActive -or \$script:running\) \{ return \}').Count) 3
Assert-Case 'GUI: 화살표 Enabled 에 canNavigate 게이트' `
  ($guiSource -match '\$canNavigate = \(-not \$script:lifeSlideActive\) -and \(-not \$script:running\)') $true
# Stop 배선: 패널 갱신/폼 종료 = SkipUiRefresh 2곳. 실행 시작(Set-UiRunning)은 일반 Stop -
# SkipUiRefresh 면 화살표 false 가 실행 스냅샷에 저장돼 종료 후 영구 비활성 (리뷰 지적)
Assert-Case 'GUI: Stop-LifeSlideNow -SkipUiRefresh 2곳(패널 갱신/종료)' `
  ([regex]::Matches($guiSource, 'Stop-LifeSlideNow -SkipUiRefresh').Count) 2
Assert-Case 'GUI: 실행 시작 시 일반 Stop(스냅샷 오염 방지)' `
  ($guiSource -match 'if \(\$IsRunning -and \$script:lifeSlideActive\) \{ Stop-LifeSlideNow \}') $true
Assert-Case 'GUI: 종료 타이머 정리 목록에 슬라이드 타이머 포함 (2026-08-13: 리사이즈 결과 타이머 추가)' `
  ($guiSource -match '\$script:approvalTimer, \$script:lifeSlideTimer, \$script:timerResizeResult\)') $true
Assert-Case 'GUI: 폼 Dispose 전 슬라이드 정리' `
  ($guiSource -match 'Stop-LifeSlideNow -SkipUiRefresh \} catch \{ \}\s+try \{ \$form\.Dispose\(\)') $true

# ── v1.2.1: 08-01 타 PC(1810 창) 네트워크 불안정 팝업 실사고 (클리어 대기 600초 소진 + 3연속 정지) ──
# 순수 선택 소함수: '도하기' 조각 + 위치 게이트 (진리표는 test_weekly_coop_popup)
Assert-Case '워커: 네트워크 재시도 버튼 선택 게이트(X>=640, Y 585~655)' `
  ($workerSource -match 'if \(\$wordX -ge 640 -and \$wordY -ge 585 -and \$wordY -le 655\)') $true
# 제목 엄격 판정('네트워크'+'불안정') - 감지 + Focus 후 재확인 2곳 (예비 좌표 오클릭 방지)
Assert-Case '워커: 네트워크 팝업 제목 이중 확인(감지+클릭 직전)' `
  ([regex]::Matches($workerSource, "Contains\('네트워크'\) -and \`$netTitle\.Contains\('불안정'\)").Count) 2
# 예비 좌표 (743,620) = '다시 시도하기' 중심 실측 - 제목 재확정 전제 1곳
Assert-Case '워커: 네트워크 재시도 예비 좌표(743,620) 1곳' `
  ([regex]::Matches($workerSource, 'Click-GamePoint -Game \$Game -ReferenceX 743 -ReferenceY 620').Count) 1
# 배선 ①: 입장/매칭 스윕 끝
Assert-Case '워커: 네트워크 팝업 - 스윕 배선' `
  ([regex]::Matches($workerSource, 'if \(Close-NetworkUnstablePopup -Game \$Game\) \{ return \$true \}').Count) 1
# 배선 ②: 이벤트 스킵 선두 (알 수 없는 화면 루프의 정식 출구)
Assert-Case '워커: 네트워크 팝업 - 이벤트 스킵 배선' `
  ([regex]::Matches($workerSource, 'if \(Close-NetworkUnstablePopup -Game \$Game -LogPrefix \$LogPrefix\) \{ return \$true \}').Count) 1
# 배선 ③: 클리어 대기 - 결과 화면 감지(FindResultButton)보다 먼저 (어휘 충돌 방지 - 리뷰)
Assert-Case '워커: 네트워크 팝업 - 클리어 대기 배선(결과 감지 앞)' `
  ($workerSource -match 'Close-NetworkUnstablePopup -Game \$Game -LogPrefix "\$\(\$script:contentTag\) "\)\) \{ continue \}[\s\S]{0,600}if \(\$FindResultButton -and \(\$pollCounter % 2\)') $true
# 배선 ④: 결과 대기 - 반복 버튼 탐색보다 먼저
Assert-Case '워커: 네트워크 팝업 - 결과 대기 배선(버튼 탐색 앞)' `
  ($workerSource -match 'if \(Close-NetworkUnstablePopup -Game \$Game -LogPrefix "\$\(\$script:contentTag\) "\) \{ continue \}\s+\$retryPoint = & \$FindRetryButton') $true

# ── v2.0.0: 로그/신호 폴더 %LOCALAPPDATA%\HoneyNogi\Log 통일 (2026-08-05 사용자 결정) ──
# 워커·GUI 가 같은 규칙이어야 안전 중지 신호/마커/로그 폴링이 만난다 (exe 는 경로 불변)
Assert-Case '워커: 로그 폴더 LOCALAPPDATA 통일 + 빈 값 스크립트 옆 폴백' `
  ($workerSource -match "GetFolderPath\('LocalApplicationData'\)[\s\S]{0,400}Join-Path \`$honeyLogBase 'HoneyNogi\\Log'") $true
Assert-Case 'GUI: 로그 폴더 워커와 같은 규칙 + 폴더 생성' `
  (($guiSource -match "GetFolderPath\('LocalApplicationData'\)[\s\S]{0,500}Join-Path \`$honeyLogBase 'HoneyNogi\\Log'") -and
   ($guiSource -match 'New-Item -ItemType Directory -Path \$honeyLogDir -Force')) $true
Assert-Case "GUI: scriptRoot 기준 'Log' 는 honeyLogDir 폴백 정의 1곳만 (신호/마커 어긋남 방지)" `
  (([regex]::Matches($guiSource, "Join-Path \`$scriptRoot 'Log").Count -eq 1) -and
   ([regex]::Matches($guiSource, 'Join-Path \$scriptRoot \("Log').Count -eq 0)) $true
# 워커 부트스트랩 trap 도 같은 규칙 (초기화 오류가 옛 폴더로 가면 GUI 폴링이 못 봄 - 리뷰)
Assert-Case '워커: 부트스트랩 trap 로그도 LOCALAPPDATA 규칙' `
  ($workerSource -match '\$bootLogBase = \[string\]\[Environment\]::GetFolderPath\(''LocalApplicationData''\)[\s\S]{0,300}HoneyNogi\\Log') $true
# 회차 보관도 통일 폴더 기준 (scriptRoot 로 남아 있으면 저장소 실행에서 보관 실패 - 리뷰)
Assert-Case 'GUI: 회차 로그 보관(run_*.log)이 honeyLogDir 기준' `
  ($guiSource -match '\$archivePath = Join-Path \$honeyLogDir \("run_') $true


# ── 어비스 메뉴: 고정 좌표 → 글자 탐색 (2026-08-08 실사고) ──
# 상단 광고 배너('NEXON ESSENTIAL')가 뜨면서 타일 그리드가 아래로 밀려, 옛 좌표 (971,387)
# 이 '아르바이트' 아이콘이 됐습니다 (실측: 어비스는 (971,531)). 새 고정 좌표로 바꾸면
# 다음 배너에서 또 깨지므로 글자를 찾아 누릅니다.
Assert-Case '어비스 메뉴: 고정 좌표 대신 글자 탐색으로 클릭' `
  ($workerSource -match "Find-GameTextPoint[^\r\n]*\`$rgAbyssMenu\[0\][\s\S]{0,200}-SearchText '어비스' -ExactText '어비스'") $true
Assert-Case '어비스 메뉴: 글자를 못 찾으면 클릭하지 않고 재시도' `
  ($workerSource -match "메뉴에서 '어비스' 글자를 찾지 못했습니다") $true
# v2.1.7: ESC 주입 앞에 사용자 양보 게이트가 들어가 거리 한도를 300 → 900 으로 넓힘 (계약 동일)
Assert-Case '어비스 메뉴: 클릭 후 검증 - 다른 화면이면 ESC 복귀' `
  ($workerSource -match '어비스가 아닌 화면이 열렸습니다[\s\S]{0,900}Press-KeyOnce -VirtualKey 0x1B') $true
Assert-Case '어비스 메뉴: 판독 영역이 타일 그리드 전체 (한 줄 아님)' `
  ($workerSource -match "\`$rgAbyssMenu\s*=\s*@\(Get-ConfigValue \`$config @\('ocrRegions', 'abyssMenu'\) @\(850, 180, 350, 520\)\)") $true
Assert-Case '어비스 메뉴: 좌표 영역 변경이라 coordsVersion 인상 (v8~v14 네이티브 1908 계열, v15 트래커 재확장, v16 난이도 알약 상단 확장, v17 퇴장 팝업 제목 영역, v18 쓰러진 화면 안내 영역, v19 은동전 잔량 영역, v20 메뉴 게임 종료 영역)' `
  ($workerSource -match '\$coordsVersionCurrent = 20') $true
$abyssMenuRegion = $auditConfigJson.ocrRegions.abyssMenu
Assert-Case 'config: abyssMenu 영역이 워커 기본값과 일치' (($abyssMenuRegion -join ',')) '850,180,350,520'
Assert-Case 'config: coordsVersion 20' ([int]$auditConfigJson.coordsVersion) 20
# v20 (2026-12-27): 배율 150% 의 1272 창은 오른쪽 11픽셀에 뒤에 있는 창이 비쳐 '게임 종료' 가 깨짐 - 너비를 100 으로 줄여 그 자리를 뺌. 판독 재현은 test_abyss_menu_icon C6
Assert-Case 'v20: menuExitLabel 워커 기본값 (1160,600,100,90)' `
  ($workerSource -match "\`$rgMenuExitLabel = @\(Get-ConfigValue \`$config @\('ocrRegions', 'menuExitLabel'\) @\(1160, 600, 100, 90\)\)") $true
Assert-Case 'config: menuExitLabel 영역이 워커 기본값과 일치' (($auditConfigJson.ocrRegions.menuExitLabel -join ',')) '1160,600,100,90'
# v19 (2026-12-25): 1908 창(배율 100%)은 은동전 숫자가 더 위에 있어 위쪽이 잘려 하나도 못 읽음 - 위로 7 · 아래로 3 넓힘. 판독 재현은 test_ht_coin_offline
Assert-Case 'v19: dgCoinBalance 워커 기본값 (1040,45,225,44)' `
  ($workerSource -match "\`$rgDgCoinBalance = @\(Get-ConfigValue \`$config @\('ocrRegions', 'dgCoinBalance'\) @\(1040, 45, 225, 44\)\)") $true
Assert-Case 'config: dgCoinBalance 영역이 워커 기본값과 일치' (($auditConfigJson.ocrRegions.dgCoinBalance -join ',')) '1040,45,225,44'
# v18 (2026-12-23): 게임 화면이 바뀌어 쓰러진 화면의 글자가 약 12픽셀 아래로 내려옴 - 1272 창에서 횟수 줄이 잘려 아래로 20 늘림. 판독 재현은 test_death_status_offline
Assert-Case 'v18: deathStatus 워커 기본값 (500,160,290,140)' `
  ($workerSource -match "\`$rgDeathStatus\s+= @\(Get-ConfigValue \`$config @\('ocrRegions', 'deathStatus'\) @\(500, 160, 290, 140\)\)") $true
Assert-Case 'config: deathStatus 영역이 워커 기본값과 일치' (($auditConfigJson.ocrRegions.deathStatus -join ',')) '500,160,290,140'
# v14 (2026-08-14 15:49 실사고): 네이티브 1908 추적기 첫 줄('…1층 2구역 소탕')이 ref y204 -
# 구영역 상단 212에 잘려 '구역' 소실 → 클리어 대기 연장 안전망 불발 → 60초 하드 타임아웃.
# 상단 190 확장 (하단 267 유지 - 구 범위가 신 범위의 부분집합이라 기존 소비처 보존).
# v15 (2026-09-15 타 PC 제보): 같은 1272 창인데 HUD 배치가 달라 제목 줄이 y≈190 - 상단 190 에서 잘려 어비스 파티
# 입장 감지 300초 초과. 상단 150 으로 재확장 (하단 267 유지). 판독 재현은 test_quest_tracker_offline.
Assert-Case 'v15: questTracker 워커 기본값 (980,150,285,117)' `
  ($workerSource -match "'questTracker'\) @\(980, 150, 285, 117\)") $true
$trackerRegion = $auditConfigJson.ocrRegions.questTracker
Assert-Case 'config: questTracker 영역이 워커 기본값과 일치' (($trackerRegion -join ',')) '980,150,285,117'
$trackerTop = [int]$trackerRegion[1]; $trackerBottom = $trackerTop + [int]$trackerRegion[3]
Assert-Case 'v14: 네이티브 1908 첫 줄(y204)을 덮음' (($trackerTop -le 204) -and ($trackerBottom -ge 204)) $true
Assert-Case 'v14: 구 하단 경계(267) 유지 (소비처 보존)' $trackerBottom 267
Assert-Case 'v15: 타 PC 배치의 제목 줄(y≈183~198)을 여유 있게 덮음 (상단 ≤ 175)' ($trackerTop -le 175) $true
# v14 분리 (교차 리뷰): 생활(채집)은 확장 영역을 쓰면 카운트('N/M') 계약이 깨져(5b 실측)
# 구 영역을 전용 하드코딩 변수로 보존. 전투 소비처는 조각 매칭이라 확장 무해.
Assert-Case 'v14: 생활 전용 추적기 영역 = 구 영역 보존 (980,212,285,55)' `
  ($workerSource -match '\$rgLifeQuestTracker = @\(980, 212, 285, 55\)') $true
Assert-Case 'v14: 생활 소비처 5곳이 전용 영역 사용' `
  ([regex]::Matches($workerSource, '\$rgLifeQuestTracker\[0\]').Count) 5
Assert-Case 'v14: 카운트 함수는 생활 영역만 사용 (마지막 매치 계약)' `
  ($workerSource -match 'function Get-LifeQuestCountText[\s\S]{0,3500}?\$rgLifeQuestTracker\[0\]') $true
# v12 (2026-08-13 21:35·21:38 실사고 ×2): 네이티브 1908에서 어비스 상세 하단 버튼 '이동하기'가
# 우측 경계(1080)에 걸려 '하7'로 반토막 - 이동 클릭 루프 조기 탈출 + 도착 대기 180초 헛대기.
# 오른쪽 +80 (왼쪽/상하 불변 - 구 범위가 신 범위의 부분집합).
Assert-Case 'v12: enterButton 워커 기본값 (880,630,280,48)' `
  ($workerSource -match "'enterButton'\) @\(880, 630, 280, 48\)") $true
$enterBtnRegion = $auditConfigJson.ocrRegions.enterButton
Assert-Case 'config: enterButton 영역이 워커 기본값과 일치' (($enterBtnRegion -join ',')) '880,630,280,48'
# 이동 클릭 루프 정직성 (2026-08-09 계약 배선 - 실제 전송된 클릭만 계수 + 0회면 도착 대기 금지)
Assert-Case 'v12: 이동 클릭 루프 2곳이 lastClickPerformed 검사' `
  ([regex]::Matches($workerSource, "이동 클릭을 건너뜀 \(커서 미확인\)").Count) 2   # v2.1.7 문구: '확인 실패' → '미확인'
Assert-Case 'v12: 실제 클릭 0회면 도착 대기 진입 금지 (throw) 2곳' `
  ([regex]::Matches($workerSource, "'이동하기' 클릭을 한 번도 보내지 못했습니다").Count) 2
# 지역 제한 거부 토스트 (2026-08-13 21:51 진단 클릭 실측: '일반 필드에서만 입장 신청할 수
# 있습니다.' - 특수 지역이면 클릭을 받고도 거부만 하고 ~2초 표시. 같은 위치 재시작도
# 재실패 확정이라 조건부 정지(코드 4)로 사용자 조치 안내)
Assert-Case 'v12: 거부 토스트 판정 함수 존재 (조각 필드에서만/일반+신청)' `
  (($workerSource -match "function Test-AbyssFieldOnlyToast") -and
   ($workerSource -match "Contains\('필드에서만'\)")) $true
Assert-Case 'v12: 이동 클릭 직후 토스트 확인 → 조건부 정지 2곳 (혼자/함께)' `
  ([regex]::Matches($workerSource, "게임이 입장 신청을 거부했습니다").Count) 2
# '고스트 등록' 안내 (2026-08-13 22:18 실측 - 신규 화면, 사용자 확정: '나중에'만 클릭):
# '고스트'+'나중에' 이중 게이트, '나중에' 단어 자기앵커, 초록 버튼 좌표 미보유.
# 배선 2곳: 시작 복구 이벤트 ladder + 어비스 ESC-복귀 루프(X 순환보다 앞, 즉시).
Assert-Case '고스트: 판정 함수 존재 (이중 게이트)' `
  (($workerSource -match 'function Close-GhostRegisterPrompt') -and
   ($workerSource -match "Contains\('고스트'\)") -and
   ($workerSource -match "-eq '나중에'")) $true
Assert-Case '고스트: 배선 2곳 (시작 복구 ladder + 어비스 복귀 루프)' `
  ([regex]::Matches($workerSource, 'Close-GhostRegisterPrompt -Game \$Game').Count) 2
Assert-Case '고스트: 클릭은 자기앵커만 (지금 고스트 등록 좌표 미보유)' `
  ($workerSource -notmatch "'지금 고스트 등록'[^\r\n]*@\(") $true
# v13 (2026-08-13 23:31 실사고): 네이티브 1908 사냥터 첫 화면의 난이도 알약(글자 y102)과
# 더블 루팅 '도전'(y493)이 영역 상단(100/490)에 잘려 탐색 실패 → **어려움 요청이 일반 판으로
# 입장**(사용자 확인). 두 영역 위로 확장 + 난이도 미탐색을 fail-closed 정지로 격상
# (던전 2026-08-11 ③·어비스 08-01 과 계약 통일). 은동전 카드는 같은 캡처에서 판독 성공이라
# 무변경(규칙 8).
Assert-Case 'v13: htDifficulty 워커 기본값 (560,85,330,60)' `
  ($workerSource -match "'htDifficulty'\) @\(560, 85, 330, 60\)") $true
Assert-Case 'v13: htLootButton 워커 기본값 (388,470,130,102)' `
  ($workerSource -match "'htLootButton'\) @\(388, 470, 130, 102\)") $true
Assert-Case 'v13: htLootButtonAlt 워커 기본값 (388,469,205,106)' `
  ($workerSource -match "'htLootButtonAlt'\) @\(388, 469, 205, 106\)") $true
foreach ($htCase in @(
    @{ Key = 'htDifficulty';   E = '560,85,330,60';   Row = 102 }
    @{ Key = 'htLootButton';   E = '388,470,130,102'; Row = 493 }
    @{ Key = 'htLootButtonAlt'; E = '388,469,205,106'; Row = 493 })) {
  $htRegion = $auditConfigJson.ocrRegions.($htCase.Key)
  Assert-Case ('v13: config {0} = ({1})' -f $htCase.Key, $htCase.E) (($htRegion -join ',')) $htCase.E
  $htTop = [int]$htRegion[1]; $htBottom = $htTop + [int]$htRegion[3]
  Assert-Case ('v13: {0}이 네이티브 1908 글자 행 y{1}을 덮음' -f $htCase.Key, $htCase.Row) `
    (($htTop -le $htCase.Row) -and ($htBottom -ge $htCase.Row)) $true
}
Assert-Case 'v13: 사냥터 난이도 미탐색은 경고 진행이 아니라 정지 (오난이도 판 방지)' `
  (($workerSource -match "글자를 찾지 못했습니다 \(이 사냥터에 없는 난이도이거나 화면 판독 실패\)[\s\S]{0,200}?exit 4") -and
   ($workerSource -notmatch '이 사냥터에 없는 난이도일 수 있음')) $true
Assert-Case 'v13: 은동전 카드 영역은 무변경 (관측된 것만 수정 - 규칙 8)' `
  (($auditConfigJson.ocrRegions.htCardButton -join ',')) '400,288,130,80'
# v11 (2026-08-13 20:30 실사고): 네이티브 1908 창의 '발견한 전리품' 라벨이 ref (614~658,277)
# - 구영역 상단 293을 16px 이탈해 전리품 화면 진행 클릭이 안 나가 결과 대기 정체.
# 상단 265 확장 (하단 333·x 불변 - 구 범위가 신 범위의 부분집합이라 1272 회귀 면 0).
Assert-Case 'v11: dgLootReveal 워커 기본값 (520,265,240,68)' `
  ($workerSource -match "'dgLootReveal'\) @\(520, 265, 240, 68\)") $true
$lootRevealRegion = $auditConfigJson.ocrRegions.dgLootReveal
Assert-Case 'config: dgLootReveal 영역이 워커 기본값과 일치' (($lootRevealRegion -join ',')) '520,265,240,68'
$lootRevealTop = [int]$auditConfigJson.ocrRegions.dgLootReveal[1]
$lootRevealBottom = $lootRevealTop + [int]$auditConfigJson.ocrRegions.dgLootReveal[3]
Assert-Case 'v11: 네이티브 1908 라벨(y277)을 덮음' (($lootRevealTop -le 277) -and ($lootRevealBottom -ge 277)) $true
Assert-Case 'v11: 구 하단 경계(333) 유지 (1272 커버 불변)' $lootRevealBottom 333
# 옵션 난이도 알약 (2026-08-13 20:48 실사고 - 하드코딩 영역이라 coordsVersion 무관):
# 네이티브 1908 심층 다시하기-복귀 옵션의 '어려움' 글자 상단(~95)이 구 상단 95에 걸려
# 토큰째 사망. 상단 85 확장 (하단 145 유지 - 구 범위가 신 범위의 부분집합).
# 리터럴 (600,85,320,60) = 네이티브 y103·1272 y121 모두 커버 (85≤103,121≤145 - 산술 자명)
Assert-Case '옵션 알약: 워커 하드코딩 (600,85,320,60)' `
  ($workerSource -match '\$rgDgOptDifficulty = @\(600, 85, 320, 60\)') $true
# 어비스 ESC 자기앵커 (2026-08-13 21:25 실사고): 고정점 (1083,89)가 네이티브 1908에서 버튼
# 밖(실측 (1102,74)) - 17회 무반응. 읽힌 'ESC' 글자 위치를 클릭합니다.
# 2026-11-04 (구현 명세 ESC탐색 3.3 - 10-28 실기 1-D′a): 글자 탐색이 헬퍼로 옮겨가고 '미발견 시 고정점 폴백' 은 새 계약이 됐습니다 - 두 판독이 모두 못 찾은 첫 회전은 누르지 않고 커서를 치운 뒤
# 다시 읽고(continue), 다음 실패에 창 크기로 고른 고정점을 누릅니다. 둘 다 주석 뺀 사본으로 봅니다 (행동은 test_abyss_return_loop RLE 사례)
$escFinderBody = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Find-AbyssEscButtonPoint')))
$escLoopBody = Remove-SourceComments -Text ([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Return-ToAbyssSelection')))
Assert-Case '어비스 ESC: 글자 탐색 클릭 배선 (탐색 헬퍼 본문의 rgHomeEndEsc + ESC, 복귀 루프가 그 헬퍼를 부름)' `
  (($escFinderBody -match "Find-GameTextPoint[^\r\n]*\`$rgHomeEndEsc\[0\][\s\S]{0,220}?-SearchText 'ESC' -ExactText 'ESC'") -and
   ($escLoopBody -match "\`$escRead = Find-AbyssEscButtonPoint -Game \`$Game")) $true
Assert-Case '어비스 ESC: 찾으면 글자 클릭, 미발견 첫 실패는 대피 뒤 누르지 않고 다시 읽고, 다음 실패에 창 크기 고정점' `
  ($escLoopBody -match "if \(\`$escPoint\) \{[\s\S]{0,200}?Click-ScreenPoint -X \`$escPoint\.X -Y \`$escPoint\.Y\s*\} else \{\s*\`$escMissCount\+\+\s*if \(\`$escMissCount % 2 -eq 1\) \{[\s\S]{0,600}?Move-CursorOutsideGame -Game \`$Game[\s\S]{0,300}?continue\s*\}\s*\`$escFallback = Get-AbyssEscFallbackPoint -Game \`$Game -LargeTurn \`$escLargeTurn[\s\S]{0,200}?Click-GamePoint -Game \`$Game -ReferenceX \`$escFallback\.X -ReferenceY \`$escFallback\.Y") $true
Assert-Case '어비스 ESC: 복귀 루프가 고정점 변수를 직접 쓰지 않음 (창 크기로 고른 점만 - 옛 고정점 직접 클릭 0)' `
  ($escLoopBody -match 'ptEscButton') $false
# v8 (2026-08-13 실사고): 네이티브 1908 창(모니터 100% + 물리 1908 리사이즈, 제목줄 31px)은
# 선택 화면 알약 행이 y163 - 구영역(30,165,200,50)을 1px 차로 이탈해 3연속 정지.
# 위로 20 확장. 두 실측 기하(1272 네이티브 y187 / 1908 네이티브 y163)를 모두 덮고,
# 탭 행(1272 y128)과 층 패널 '1층 매우 어려움'(1908 y232)은 계속 배제해야 합니다.
Assert-Case 'v8: dgDifficulty 워커 기본값 (30,145,200,70)' `
  ($workerSource -match "\`$rgDgDifficulty = @\(Get-ConfigValue \`$config @\('ocrRegions', 'dgDifficulty'\) @\(30, 145, 200, 70\)\)") $true
$dgDiffRegion = $auditConfigJson.ocrRegions.dgDifficulty
Assert-Case 'config: dgDifficulty 영역이 워커 기본값과 일치' (($dgDiffRegion -join ',')) '30,145,200,70'
$dgDiffTop = [int]$auditConfigJson.ocrRegions.dgDifficulty[1]
$dgDiffBottom = $dgDiffTop + [int]$auditConfigJson.ocrRegions.dgDifficulty[3]
Assert-Case 'v8: 네이티브 1908 알약(y163)을 덮음' (($dgDiffTop -le 163) -and ($dgDiffBottom -ge 163)) $true
Assert-Case 'v8: 네이티브 1272 알약(y187)을 덮음' (($dgDiffTop -le 187) -and ($dgDiffBottom -ge 187)) $true
Assert-Case 'v8: 탭 행(y128)은 배제' ($dgDiffTop -gt 128) $true
Assert-Case 'v8: 층 패널 라벨(y232)은 배제' ($dgDiffBottom -lt 232) $true
# v9 (2026-08-13 11:53 실사고): 네이티브 1908 창의 제목 글자 상단이 ref 42(사용자 PC)~44.6
# (타 PC 5장 실측) - 구영역 상단 45가 구역 숫자 윗부분을 잘라 '2층 2구역' 꼬리가 전 단에서
# 사망. 상단 34로 확장(하단 100 유지). 제목줄 밴드(DWM 스트레치 하단 ref 31.3)는 계속 배제.
Assert-Case 'v9: dgTitle 워커 기본값 (30,34,250,66)' `
  ($workerSource -match "\`$rgDgTitle\s+=\s+@\(Get-ConfigValue \`$config @\('ocrRegions', 'dgTitle'\) @\(30, 34, 250, 66\)\)") $true
$dgTitleRegion = $auditConfigJson.ocrRegions.dgTitle
Assert-Case 'config: dgTitle 영역이 워커 기본값과 일치' (($dgTitleRegion -join ',')) '30,34,250,66'
$dgTitleTop = [int]$auditConfigJson.ocrRegions.dgTitle[1]
$dgTitleBottom = $dgTitleTop + [int]$auditConfigJson.ocrRegions.dgTitle[3]
Assert-Case 'v9: 네이티브 1908 제목 글자 상단(y42)을 덮음' ($dgTitleTop -le 42) $true
Assert-Case 'v9: 창 제목줄 밴드(y31)는 배제' ($dgTitleTop -gt 31) $true
Assert-Case 'v9: 하단 경계 100 유지 (아래 요소 오탐 면 불변)' $dgTitleBottom 100
# v10 (2026-08-13 13:03 실사고): 네이티브 1908 창의 카드 버튼 글자가 소탕 (427,280) /
# 루팅 (415,466) - 기존 영역(상단 292/493)을 이탈해 6회전 '(판독 없음)' 정지. 4영역 상단
# 확장 + Set-DgToggleCard 클릭 자기앵커(-AnchorClickToText, 던전 호출부 한정 - 사냥터는
# 실측 캡처가 없어 기존 고정점 유지).
foreach ($cardCase in @(
    @{ Key = 'dgCoinButton';    E = '388,264,205,86'; Rows = @(280, 314) }
    @{ Key = 'dgCoinButtonAlt'; E = '400,262,130,74'; Rows = @(280, 314) }
    @{ Key = 'dgLootButton';    E = '388,452,130,90'; Rows = @(466, 516) }
    @{ Key = 'dgLootButtonAlt'; E = '388,448,205,95'; Rows = @(466, 516) })) {
  $cardRegion = $auditConfigJson.ocrRegions.($cardCase.Key)
  Assert-Case ('v10: config {0} = ({1})' -f $cardCase.Key, $cardCase.E) (($cardRegion -join ',')) $cardCase.E
  $cardTop = [int]$cardRegion[1]; $cardBottom = $cardTop + [int]$cardRegion[3]
  foreach ($rowY in $cardCase.Rows) {
    Assert-Case ('v10: {0}이 글자 행 y{1}을 덮음 (네이티브 1908/1272 실측)' -f $cardCase.Key, $rowY) `
      (($cardTop -le $rowY) -and ($cardBottom -ge $rowY)) $true
  }
}
# 워커 기본값이 config와 일치 (사본 방지 - 소스 대입식 문자열 검증)
Assert-Case 'v10: dgCoinButton 워커 기본값 일치' `
  ($workerSource -match "'dgCoinButton'\) @\(388, 264, 205, 86\)") $true
Assert-Case 'v10: dgLootButton 워커 기본값 일치' `
  ($workerSource -match "'dgLootButton'\) @\(388, 452, 130, 90\)") $true
Assert-Case 'v10: dgCoinButtonAlt 워커 기본값 일치' `
  ($workerSource -match "'dgCoinButtonAlt'\) @\(400, 262, 130, 74\)") $true
Assert-Case 'v10: dgLootButtonAlt 워커 기본값 일치' `
  ($workerSource -match "'dgLootButtonAlt'\) @\(388, 448, 205, 95\)") $true
# 자기앵커 배선: 던전 호출부 6곳만 스위치 사용, 사냥터 4곳은 기존 고정점 동작 유지
# v2.1.6 +1: 소탕 해제 폴백의 양보 후 증거 재확보 재호출 (2026-09-07)
Assert-Case 'v10: -AnchorClickToText 던전 호출부 7곳' `
  ([regex]::Matches($workerSource, 'Set-DgToggleCard[^\r\n]*-AnchorClickToText').Count) 7
Assert-Case 'v10: 사냥터 호출부는 자기앵커 미사용 (Ht 영역 + 스위치 없음)' `
  ([regex]::Matches($workerSource, 'Set-DgToggleCard[^\r\n]*rgHt[^\r\n]*-AnchorClickToText').Count) 0
# 소모량 정정 1회 클릭: 고정점 블라인드 클릭 제거, 스냅샷 좌표만 사용
Assert-Case 'v10: 정정 클릭이 고정 ptDgLootButton 을 직접 쓰지 않음' `
  ([regex]::Matches($workerSource, 'Click-GamePoint[^\r\n]*ptDgLootButton').Count) 0
Assert-Case 'v10: 정정 클릭이 스냅샷 좌표(lootWordPoint) 사용' `
  ($workerSource -match 'Click-GamePoint[^\r\n]*lootWordPoint') $true
# '우연한 만남' 토글 자기앵커 (2026-08-13 19:15·19:26 실사고 ×2): 고정점 (1183,415)가
# 네이티브 1908에서 토글 밖 회색 - 'off' 오판 + 빈 자리 클릭. 던전 두 분기(켜기/끄기)를
# 라벨 앵커로 개편, 고정점($ptDgChanceToggle) 사용 0곳, 미확인은 fail-closed.
Assert-Case '토글: 던전 흐름에서 고정점 사용 0곳 (자기앵커 전환)' `
  ([regex]::Matches($workerSource, '\$ptDgChanceToggle\[').Count) 0
Assert-Case '토글: 켜기/끄기 분기가 앵커 헬퍼 사용 (2곳 이상)' `
  ([regex]::Matches($workerSource, 'Find-DgChanceTogglePoint -Game \$Game').Count -ge 2) $true
Assert-Case '토글: 켬 확인 실패는 경고 진행이 아니라 정지 (오입장 방지)' `
  ($workerSource -match "토글을 켠 것을 확인하지 못했습니다[^\r\n]*정지") $true
# 2026-12-13: 어비스도 라벨 자기앵커로 전환 (옛 고정점 (1208,339)이 1908 · 1914 창과 타 PC 작은 UI 에서 토글 밖 배경을 읽어 'off' 오판 -
#   2026-12 측정 26장). 고정점 변수 · config 키는 남기지 않고, 세 매칭 갈래는 읽기 함수 · 공용 끄기 함수로만 토글을 다룹니다.
Assert-Case '토글: 어비스 고정점 사용 0곳 (라벨 자기앵커 전환 - 2026-12)' `
  ([regex]::Matches($workerSource, '\$ptAbyssChanceToggle').Count) 0
# 2026-12-21 구현 명세 ⑥d 17절: 파티장이 이동 갈래 앞에서 켜진 토글을 끄는 한 곳(읽기 1 · 끄기 1)이 늘어 2/4 → 3/5. 첫 입장 루프의 누르기 전 재확정(5.1)은 두 함수를 부르지 않습니다
Assert-Case '토글: 어비스 세 갈래 배선 - 파티장(이동 앞 · 입장 앞) · 파티 찾기는 공용 끄기 함수, 우연한 만남은 읽기 함수 (4곳 + 이동 앞 확인 1)' `
  ("$([regex]::Matches($workerSource, 'Invoke-AbyssChanceToggleOff -Game \$game -Purpose (leader|find)').Count)/$([regex]::Matches($workerSource, "Read-AbyssChanceToggle -Game \`$game ").Count)") '3/5'
Assert-Case 'config: 어비스 토글 고정점 키 없음 (스키마 14 에서 삭제)' `
  ($null -eq $auditConfigJson.clickPoints.PSObject.Properties['abyssChanceToggle'] -and $null -eq $auditConfigJson.clickPoints.PSObject.Properties['_abyssChanceToggle']) $true
# 판독 영역은 '광고 없음(어비스 y387)' 과 '광고 있음(y531)' 을 모두 덮어야 합니다.
# 실측: 광고 없을 때 y387(2026-07-16 옛 ptAbyssMenu) / 광고 있을 때 y531(2026-08-08).
$abyssTop = [int]$auditConfigJson.ocrRegions.abyssMenu[1]
$abyssBottom = $abyssTop + [int]$auditConfigJson.ocrRegions.abyssMenu[3]
Assert-Case '어비스 메뉴: 광고 없을 때 위치(y387)를 덮음' (($abyssTop -le 387) -and ($abyssBottom -ge 387)) $true
Assert-Case '어비스 메뉴: 광고 있을 때 위치(y531)를 덮음' (($abyssTop -le 531) -and ($abyssBottom -ge 531)) $true
# 배너 영역(y33~175)은 **일부러 제외**합니다 - 포함하면 광고 문구의 '어비스'를 누릅니다
Assert-Case '어비스 메뉴: 상단 광고 배너 영역은 제외 (광고 문구 오클릭 방지)' ($abyssTop -ge 176) $true

# v16 (2026-09-20, 09-15 타 PC 제보 ①): 어비스 상세 난이도 알약 영역 difficultyTabs 상단 150→120·높이 60→90 (하단 210 유지).
# 제보 캡처(1272 창)의 알약이 y136~162 라 옛 상단 150 이 글자 한가운데를 지나 '매우 어려움' 미탐 → 일반 반복은 '현재 선택된
# 난이도로 진행' 경고(제보 로그 9회차 중 3회차 관측), 커스텀은 코드 4 정지(코드 확정, 관측 아님). 개발 PC 배치는 y163~195.
# 판독 재현(고치기 전 재현 → 고친 후 통과)은 test_difficulty_tabs_offline.
Assert-Case 'v16: difficultyTabs 워커 기본값 (30,120,500,90)' `
  ($workerSource -match "'difficultyTabs'\) @\(30, 120, 500, 90\)") $true
$difficultyRegion = $auditConfigJson.ocrRegions.difficultyTabs
Assert-Case 'config: difficultyTabs 영역이 워커 기본값과 일치' (($difficultyRegion -join ',')) '30,120,500,90'
$difficultyTop = [int]$difficultyRegion[1]; $difficultyBottom = $difficultyTop + [int]$difficultyRegion[3]
Assert-Case 'v16: 제보 배치 알약(y136~162)을 통째로 덮음' (($difficultyTop -le 136) -and ($difficultyBottom -ge 162)) $true
Assert-Case 'v16: 개발 PC 배치 알약(y163~195)도 통째로 덮음' (($difficultyTop -le 163) -and ($difficultyBottom -ge 195)) $true
Assert-Case 'v16: 하단 경계 210 유지 (옛 영역이 새 영역의 부분집합 - 소비처 보존)' $difficultyBottom 210

# 2026-09-20 계측 2줄 (판정 미사용 - 존재·가드만 고정): 창 정보 1줄은 값마다 try/catch 로 '측정 불가' 처리, 가드 소진 1줄은
# $initialPopupRounds++ 직후 10 도달 시. 둘 다 제보 로그 grep 의 앵커라 문구가 바뀌면 분석 grep 이 깨집니다.
Assert-Case '계측: 창 정보 1줄이 창 정렬 블록 뒤에 있고 DPI 조회가 try 안 (구 OS 진입점 없음 → 측정 불가)' `
  ($workerSource -match "try \{\r?\n\s+\`$windowDpi = \[HoneyNogiInput\]::GetDpiForWindow\([^\r\n]*\r?\n[\s\S]{0,200}\} catch \{ \}[\s\S]{0,1200}Write-RunLog `"\[준비\] 게임 창 정보: \`${infoW}x\`${infoH}@") $true
Assert-Case '계측: 창 정보 블록 전체가 try/catch 로 감싸여 실패해도 회차를 끝내지 않음' `
  ($workerSource -match "try \{\r?\n\s+\`$infoRect = New-Object HoneyNogiInput\+RECT[\s\S]{0,2600}\} catch \{\r?\n\s+Write-RunLog `"\[준비\] 게임 창 정보: 측정 불가") $true
Assert-Case '계측: 생활 시작 팝업 가드 소진 1줄은 라운드 증가 직후 10 도달 시' `
  ($workerSource -match "\`$initialPopupRounds\+\+\r?\n\s+if \(\`$initialPopupRounds -ge 10\) \{[\s\S]{0,700}\[생활\] 시작 확인 팝업 가드 소진 \(10라운드") $true
# 2026-09-20 동승 ⑤: '다음 층으로' 완료 판정의 현행 조건 고정 - 4절 '층 검증 없음' 항목의 표류 감지용 (본체 착수 때 교체)
Assert-Case "'다음 층으로' 완료 판정: 현행 조건은 제목 '구역' 조각 또는 선택 화면 제목 (층 검증 없음 - 알려진 한계)" `
  ($workerSource -match "if \(\`$floorTitleNow\.Contains\('구역'\) -or \(Test-DgSelectionTitle -TitleText \`$floorTitleNow\)\) \{\r?\n\s+\`$movedToNextFloor = \`$true") $true

# 2026-10-09 PS 5.1 함정 가드(규칙 문서 절대 규칙 3 'try 하나에 catch 절은 2개까지'): 함수가 수십 번 호출돼 컴파일된 뒤에는
# catch 절이 3개 이상인 try 에서 세 번째 절부터 예외가 한 칸 앞 절로 갑니다. 2026-10-08 journal 저장소 실측 - '파일 사용 중'
# IOException 이 DirectoryNotFound 절로 들어가 '파일 없음 → 빈 기록' 으로 분류됐고 이어진 저장이 기록을 지웠습니다(재현).
# 컴파일 전에는 정상이라 짧은 진리표로는 안 보이므로, 저장소 .ps1 전부(루트·tests·있으면 build)를 AST 로 훑어 0개를 고정합니다.
$catchGuardFiles = @(Get-ChildItem -LiteralPath $projectRoot -Filter '*.ps1' -File) + @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*.ps1' -File)
$catchGuardBuildDir = Join-Path $projectRoot 'build'
if (Test-Path -LiteralPath $catchGuardBuildDir) { $catchGuardFiles += @(Get-ChildItem -LiteralPath $catchGuardBuildDir -Filter '*.ps1' -File) }
$catchGuardTryTotal = 0
$catchGuardHits = @()
foreach ($catchGuardFile in $catchGuardFiles) {
  $catchGuardErrors = $null
  $catchGuardAst = [System.Management.Automation.Language.Parser]::ParseFile($catchGuardFile.FullName, [ref]$null, [ref]$catchGuardErrors)
  $catchGuardTries = @($catchGuardAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.TryStatementAst] }, $true))
  $catchGuardTryTotal += $catchGuardTries.Count
  foreach ($catchGuardTry in $catchGuardTries) {
    if ($catchGuardTry.CatchClauses.Count -ge 3) { $catchGuardHits += ('{0}:{1}' -f $catchGuardFile.Name, $catchGuardTry.Extent.StartLineNumber) }
  }
}
Assert-Case 'PS 5.1 함정 가드: 검사 대상이 비어 있지 않음 (워커·GUI 포함, try 가 실제로 세어짐)' `
  ((@($catchGuardFiles | Where-Object { $_.Name -in @('mabinogi_run_once.ps1', 'mabinogi_gui.ps1') }).Count -eq 2) -and ($catchGuardTryTotal -gt 0)) $true
Assert-Case "PS 5.1 함정 가드: catch 절 3개 이상인 try 0개 (파일 $($catchGuardFiles.Count)개 · try $catchGuardTryTotal 개)" ($catchGuardHits -join ', ') ''
exit $fails
