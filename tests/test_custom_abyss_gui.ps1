# 어비스 커스텀 반복 GUI의 레이아웃·설정 저장·진행 연결 계약을 검사합니다.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$guiPath = Join-Path $root 'mabinogi_gui.ps1'
$gui = Get-Content -LiteralPath $guiPath -Raw -Encoding UTF8

$fails = 0
function Check-Pattern {
  param([string]$Name, [string]$Pattern)
  if ($gui -match $Pattern) { "OK   $Name" }
  else { "FAIL $Name"; $script:fails++ }
}
function Check-Absent {
  param([string]$Name, [string]$Pattern)
  if ($gui -notmatch $Pattern) { "OK   $Name" }
  else { "FAIL $Name"; $script:fails++ }
}

Check-Pattern '어비스에서도 커스텀 반복 선택 가능' `
  '\$supportsCustom\s*=\s*\(-not \$isEtc\) -and \(-not \$isHunting\) -and \(\(-not \$isLife\) -or \$isLifeGather\)[\s\S]{0,120}\$rbCustomRepeat\.Enabled\s*=\s*\$supportsCustom'   # 사냥터·생활 가공·기타 제외 (2026-08-15 기타 신설)
Check-Pattern '어비스 커스텀 GUI와 던전 커스텀 실행 상태 분리' `
  '\$isDungeonCustom\s*=\s*\$isDungeon\s+-and\s+\$isCustom[\s\S]{0,120}\$isAbyssCustom\s*=\s*\$isAbyss\s+-and\s+\$isCustom'
Check-Pattern '어비스 커스텀 혼자하기·함께하기 입력' `
  '\$rbAcrSolo\.Text\s*=\s*''혼자하기''[\s\S]{0,500}\$rbAcrParty\.Text\s*=\s*''함께하기'''
# 난이도 · 던전 목록은 패널의 던전 표 하나에서 나옵니다 (시즌3 - 2026-12-23). 그 표와 함수의 값은 test_abyss_dungeon_pick ⑦ 이 봅니다
Check-Pattern '어비스 커스텀 난이도 드롭다운 = 고른 던전에 있는 난이도만' `
  '\$updateAcrDifficultyItems = \{[\s\S]{0,400}\$cboAcrDifficulty\.Items\.Clear\(\)[\s\S]{0,120}Get-AbyssDifficultyOptions -Dungeon \$pickedAcrDungeon -Party \(\[bool\]\$rbAcrParty\.Checked\)'
Check-Pattern '어비스 던전 드롭다운 = 던전 표의 이름 앞에 시즌' `
  '\$cboAcrDungeon\s*=\s*New-Object System\.Windows\.Forms\.ComboBox[\s\S]{0,700}\$script:abyssDungeonTable\.Keys[\s\S]{0,80}Get-AbyssDungeonLabel'
Check-Absent '난이도 · 던전 이름을 목록 자리에 따로 적은 곳 없음' `
  'foreach \(\$acr(Dungeon|Difficulty)Name in @\(\s*'''
Check-Pattern '함께하기 매칭 3종' `
  '\$rbAcrChance\.Text\s*=\s*''우연한 만남''[\s\S]{0,600}\$rbAcrFindParty\.Text\s*=\s*''파티 찾기''[\s\S]{0,600}\$rbAcrPartyLead\.Text\s*=\s*''파티장'''
Check-Pattern '함께하기일 때만 매칭 줄 표시' `
  '\$acrPartyOn\s*=\s*\$isAbyssCustom\s+-and\s+\$rbAcrParty\.Checked[\s\S]{0,120}\$pnlAcrMatching\.Visible\s*=\s*\$acrPartyOn'
Check-Pattern '어비스 커스텀 리스트 열 구성' `
  "Columns\.Add\('방식'[\s\S]{0,300}Columns\.Add\('난이도'[\s\S]{0,300}Columns\.Add\('어비스 던전'[\s\S]{0,300}Columns\.Add\('매칭'"
Check-Pattern '목록 추가·삭제·이동 시 config 즉시 저장' `
  '\$btnAcrAdd\.Add_Click[\s\S]{0,1200}Save-CustomRepeatToConfig[\s\S]{0,1200}\$btnAcrDelete\.Add_Click[\s\S]{0,1000}Save-CustomRepeatToConfig[\s\S]{0,500}\$btnAcrUp\.Add_Click\(\{ Move-AbyssCustomListRow'
Check-Pattern '어비스 목록을 별도 config 섹션에 저장' `
  'function Set-AbyssCustomRepeatOnConfig[\s\S]{0,1800}abyssCustomRepeat'
Check-Pattern '어비스 진행 초기화 활성·전용 섹션 연결' `
  '\$btnAcrReset\.Enabled\s*=\s*\$true[\s\S]{0,900}Reset-CustomProgress\s+-SectionName\s+''abyssCustomRepeat'''
# 2026-07-28 심층던전 추가로 3분기(abyss/deep/기본)가 됐습니다 - 어비스가 abyssCustomRepeat 를
# 고르고 기본이 customRepeat 인 계약만 고정합니다 (중간 elseif 는 허용)
# 2026-08-08 생활 커스텀이 앞에 붙어 첫 분기가 lifeCustomRepeat 로 바뀌었습니다
Check-Pattern '시작 시 어비스 진행 섹션 선택' `
  '\$script:customConfigSection\s*=\s*\$\(if\s*\(\$isLifeCustomStart\)\s*\{\s*''lifeCustomRepeat''\s*\}[\s\S]{0,160}elseif\s*\(\$rbCatAbyss\.Checked\)\s*\{\s*''abyssCustomRepeat''\s*\}[\s\S]{0,160}else\s*\{\s*''customRepeat''\s*\}\)'
# 2026-08-09 감사: 섹션→마커 매핑을 Get-CustomMarkerFileForSection 단일 함수로 통합
# (초기화·랜덤 토글이 전역 $customMarkerFile 을 써서 다른 콘텐츠 마커를 지우던 결함)
Check-Pattern '던전·어비스 완료 마커 파일 분리' `
  '\$customAbyssMarkerFile\s*=\s*Join-Path[^\r\n]*abyss_custom_done\.marker[\s\S]+''abyssCustomRepeat''\s*\{\s*return\s*\$customAbyssMarkerFile\s*\}'
Check-Absent '자동화 실행 미지원 표기 제거' '자동화 실행 미지원'
Check-Absent '어비스 커스텀 시작 차단 제거' '어비스 커스텀 반복은 현재 자동화 실행을 지원하지 않습니다'
Check-Pattern '상세 설정 제목 통일' '\$grpContentDetail\.Text\s*=\s*''콘텐츠 상세 설정'''
Check-Pattern '커스텀 반복 중 사냥터 미지원 표기' `
  '\$rbCatHunting\.Text\s*=\s*\$\(if \(\$isCustom\) \{ ''사냥터\(미지원\)'' \} else \{ ''사냥터'' \}\)'

# 혼합 리스트 자동 잠금 (2026-07-30): 바퀴 순환 불가(Wrap) 리스트면 반복을 '횟수 1바퀴'로
# 강제하고 무한을 비활성 - 던전/심층 저장 서두 + 로드 직후 4곳, 여기에 저장 실패 롤백 경로
# 2곳을 더해 총 6곳에서 갱신 (2026-07-31 점검: 저장 함수가 먼저 잠금을 바꾼 뒤 행만 되돌리면
# 잠금 상태가 실제 리스트와 어긋남 - 리뷰 지적)
Check-Pattern '혼합 잠금: Wrap 이슈만 필터해 판정' `
  'function Update-CustomRepeatMixLock[\s\S]{0,1400}Where-Object \{ \[bool\]\$_\.Wrap \}'
Check-Pattern '혼합 잠금: 무한 비활성 + 바퀴 수 1 고정' `
  '\$RbInfinite\.Enabled = \$false\s*\r?\n\s*\$NumLaps\.Enabled = \$false'
if (@([regex]::Matches($gui, 'Update-CustomRepeatMixLock -Items')).Count -eq 6) { 'OK   혼합 잠금: 호출 6곳(던전/심층 저장 + 로드 + 롤백)' }
else { 'FAIL 혼합 잠금: 호출 6곳(던전/심층 저장 + 로드 + 롤백)'; $fails++ }
# 롤백 경로: 행 원복 → 합계 갱신 → 잠금 재계산 순서여야 실제 리스트 기준으로 계산됨
Check-Pattern '혼합 잠금: 던전 저장 실패 롤백 후 재계산' `
  'Update-CustomCoinTotalLabel[\s\S]{0,220}Update-CustomRepeatMixLock -Items @\(Get-CustomItemsFromList\)'
Check-Pattern '혼합 잠금: 심층 저장 실패 롤백 후 재계산' `
  'Update-DeepTributeTotalLabel[\s\S]{0,220}Update-CustomRepeatMixLock -Items @\(Get-DeepCustomItemsFromList\)'

exit $fails
