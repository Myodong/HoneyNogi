# 던전 구역 지도 4유형 좌표 체계 진리표 (2026-07-24 확정 실측 40장 기반)
# 본체: mabinogi_run_once.ps1 - 던전 ID 판별 / 유형 매핑 / 선택·옵션 템플릿 / 카드 색 판별
# 데이터 표는 AST로 본체에서 직접 추출해 사본 불일치를 방지합니다.
$ErrorActionPreference = 'Stop'
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$workerPath = Join-Path $projectRoot 'mabinogi_run_once.ps1'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
foreach ($definition in Get-SourceFunctionDefinitions -Path $workerPath `
    -Names @('Get-DgDungeonIdFromTitle', 'Test-DgCardColor', 'Get-DgSelStagePoint', 'Get-DgOptStageFallbackPoint',
             'Select-DgDifficultyWord', 'Resolve-DgObservedStage', 'Test-DgSelectionTitle', 'Select-DgChanceToggleAnchor',
             'Resolve-DgDungeonId')) {
  Invoke-Expression $definition
}
# 본체의 데이터 표를 AST 로 추출 (변수 사본을 수작업으로 복제하지 않음 - 값 자체가 진리표)
$sourceAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
foreach ($varName in @('dgFocusShiftY', 'dgLayoutTable', 'dgTwoTierDungeons', 'dgNamePatterns', 'dgSelStagePoints', 'dgOptStagePoints', 'ddNamePatterns', 'ddLayoutTable')) {
  $assign = $sourceAst.Find({
      param($node)
      ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and
      ($node.Left.Extent.Text -eq ('$' + $varName))
    }, $true)
  if (-not $assign) { "FAIL 본체에서 `$$varName 정의를 찾지 못했습니다"; exit 1 }
  Invoke-Expression $assign.Extent.Text
}

function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -eq "$Expect") { "OK   {0}: {1}" -f $Name, $Actual }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $Actual, $Expect; $script:fails++ }
}

# ── 1. 던전 ID 판별 (오독 이형 = 실측 문자열) ────────────────────────────────
$idCases = @(
  @{ N = '선택 화면 정상';        T = '룬다 던전';        E = '룬다' }
  @{ N = '룬다 오독(로다)';       T = '로다1층3구역';     E = '룬다' }
  @{ N = '룬다 오독(른다, 실기)'; T = '|른다2층2구역';    E = '룬다' }
  @{ N = '룬다 오독(분다, 실기)'; T = '분다던전';         E = '룬다' }
  @{ N = '룬다 오독(닡다, 실기)'; T = '닡다1층2구역';     E = '룬다' }
  @{ N = '피오드 오독(사고 원문)'; T = '피오듸층3구역';    E = '피오드' }
  @{ N = '페론 오독(페로)';       T = '페로고분1층3구역'; E = '페론고분' }
  @{ N = '페카 옵션 제목';        T = '페카고분1층3구역'; E = '페카고분' }
  @{ N = '바리 1광구';            T = '바리1광구';        E = '바리1광구' }
  @{ N = '바리 2광구 옵션';       T = '바리2광구1층1구역'; E = '바리2광구' }
  @{ N = '바리 광구 숫자 소실 = 불명'; T = '바리광구';    E = '' }
  @{ N = '마스';                  T = '마스1층1구역';     E = '마스던전' }
  @{ N = '라비';                  T = '라비 던전';        E = '라비던전' }
  @{ N = '알비';                  T = '알비 던전';        E = '알비던전' }
  @{ N = '키아';                  T = '키아1층1구역';     E = '키아던전' }
  @{ N = '미등록 던전';           T = '글라스기브넨던전'; E = '' }
  @{ N = '빈 제목';               T = '';                 E = '' }
  @{ N = '다중 매칭 = 불명';      T = '라비알비';         E = '' }
  @{ N = '룬다 오독(눛나, 실기)'; T = '눛나던전';         E = '룬다' }
  @{ N = '피오드 오독(깨오, 실기)'; T = '깨오드1층1구역'; E = '피오드' }
  @{ N = '피오드 오독(오드만 생존)'; T = '오드1층3구역';  E = '피오드' }
  @{ N = '페카 오독(패가, 실기)'; T = '패가고분';         E = '페카고분' }
  @{ N = '페론 오독(페혼, 실기)'; T = '페혼고분1층1구역'; E = '페론고분' }
  @{ N = '페론 오독(페붇, 실기)'; T = '페붇고분1층2구역'; E = '페론고분' }
  @{ N = '바리오드 = 오드+바리 다중 매칭 불명'; T = '바리오드'; E = '' }
  @{ N = '마스 오독(마싀 = 마스+1층 합침, 실기)'; T = '〈마싀층2구역'; E = '마스던전' }
  @{ N = '라비 오독(라바, 실기)'; T = '라바2층1구역'; E = '라비던전' }
  @{ N = '키아 오독(기아, 실기)'; T = '기아2츰1구역'; E = '키아던전' }
  @{ N = '룬다 오독(실다, 실기 08-12)'; T = '실다2층3구역'; E = '룬다' }
  @{ N = '실다+오드 다중 매칭 불명'; T = '실다오드'; E = '' }
  # 2026-11-27 실사용(1908x1076 · 창 DPI 144 · 150%): 게임을 다시 켠 뒤 15:55 ~ 17:19 의 11판이 모두 옵션 제목을 '문다던전2층N구역' 으로 읽어 ID 불명 → 예비 좌표 경로 차단.
  # 구역 2-1 라벨까지 못 읽은 16:09 · 16:28 · 16:41 · 17:19 에 커스텀 구역 전환이 조건 정지했다 (근거 던전이미지\던전\20261127_v2113_제목오독문다_구역2-1카드미발견 - 08-12 '실다' 와 같은 사슬)
  @{ N = '룬다 오독(문다, 실사용 11-27 옵션 2-3)'; T = '문다던전2층3구역'; E = '룬다' }
  @{ N = '룬다 오독(문다, 실사용 11-27 옵션 2-1)'; T = '문다던전2층1구역'; E = '룬다' }
  @{ N = '룬다 오독(문다, 실사용 11-27 옵션 2-2)'; T = '문다던전2층2구역'; E = '룬다' }
  # 같은 오독의 앞선 관측 - 2026-09-17 룬다 어려움 1층 실기(관측기 사본 로그 · 11-27 로그 전수 대조에서 찾음): 제목 줄이 남은 15판 중 7판이 '문다1층N구역'
  # ('던전' 까지 빠진 꼴)으로 ID 불명이었다. 그날은 지도 라벨 판독이 받쳐 줘 정지 없이 지나갔다 (근거 폴더 README '같은 오독의 앞선 관측')
  @{ N = '룬다 오독(문다, 실기 09-17 옵션 1-2)'; T = '문다1층2구역'; E = '룬다' }
  @{ N = '룬다 오독(문다, 실기 09-17 옵션 1-3)'; T = '문다1층3구역'; E = '룬다' }
  @{ N = '룬다 오독(문다, 실기 09-17 전환 확인 1-1)'; T = '문다1층1구역'; E = '룬다' }
  @{ N = '문다+오드 다중 매칭 불명'; T = '문다오드'; E = '' }
  # 같은 꼴의 다른 이형 '푼다' - 2026-11-12 05:58 실사용(1272x717 · 창 DPI 96 · v2.1.12): 판 시작(ID 판별 시점) 제목 '푼다던전2층2구역' 이 ID 불명이었고
  # (그때는 구역 2-1 라벨이 읽혀 전환됨), 1분 뒤 전환 확인 제목에서 '푼다던전2층3구역' 이 한 번 더 나왔다. 로그 전수 대조(11-27)에서 다른 던전 · 화면의 '푼다' 판독은 0.
  # 근거: 던전이미지\공통\20261113_다크모드\Log폴더_실기전\error_20261112_h05m58s16.log · error_20261112_h06m00s50.log (사용자 11-27 '등록')
  @{ N = '룬다 오독(푼다, 실사용 11-12 옵션 2-2 · ID 판별 시점)'; T = '푼다던전2층2구역'; E = '룬다' }
  @{ N = '룬다 오독(푼다, 실사용 11-12 전환 확인 2-3)'; T = '푼다던전2층3구역'; E = '룬다' }
  @{ N = '푼다+오드 다중 매칭 불명'; T = '푼다오드'; E = '' }
  # v9 (2026-08-13 네이티브 1908 실측 - 제목 영역 상단 확장 스윕에서 관측된 이형 등록)
  @{ N = '페카 오독(메카고분, 네이티브 1908 실측 3회)'; T = '메카고분0°°=='; E = '페카고분' }
  @{ N = '페카 오독(涎분 뭉개짐, 실측)'; T = '〈페,涎분2층1구역'; E = '페카고분' }
  @{ N = '메카 단독은 미등록(관측 전부 메카고분 형태 - 확장 안 함)'; T = '메카'; E = '' }
  @{ N = '페론 오독(페붙고분, 실측)'; T = '〈페붙고분1층1구역'; E = '페론고분' }
  # 2026-12-23 시즌3 그림의 판독 원문 (고르는 화면 · 옵션 화면). '표1' 은 페카 고분의 '표119涎분' 과 겹쳐 조각으로 쓰지 않습니다
  @{ N = '페론 고르는 화면(표1尾고분, 12-23 그림)'; T = '표1尾고분'; E = '페론고분' }
  @{ N = '페론 고르는 화면(표1`쿺고분, 7월 그림 2장)'; T = '표1`쿺고분'; E = '페론고분' }
  @{ N = '페론 옵션 화면(페른고분, 심층 그림 3장 - 제목 글자가 같음)'; T = '〈페른고분2층1구역'; E = '페론고분' }
  @{ N = '페카는 페론 조각이 늘어도 페카(표1`,涎분)'; T = '표1`,涎분2층3구역'; E = '페카고분' }
  # 2026-12-27 등록 - 심층 입장 화면에서 이름을 못 정한 판들의 판독 원문입니다. 제목 글자가 같아 일반 표에도 둡니다 (심층 표는 아래 'ID(심층)' 에서 같은 글로 봄).
  # 앞의 셋은 화면 배율이 달라져 1276x719 로 바뀐 창에서 구역마다 늘 같은 꼴로 읽혔고(1-1 '페,口분' · 1-2 '체,口분' · 1-3 '께고분'), 11-13 17:43 은 그 때문에 멈췄습니다
  @{ N = '페카 오독(께고분, 11-13 · 12-10)'; T = '께고분심층1층3구역'; E = '페카고분' }
  @{ N = '페카 오독(체,口분, 11-13 · 12-10)'; T = '체,口분심층1층2구역'; E = '페카고분' }
  @{ N = '페카 오독(페,口분, 11-13)'; T = '페,口분심층1층1구역'; E = '페카고분' }
  @{ N = '페카 오독(께카고분, 09-07 ~ 09-16)'; T = '께카고분심층2층3구역'; E = '페카고분' }
  @{ N = '페카 오독(”l고분, 09-13)'; T = '”l고분심층2층1구역'; E = '페카고분' }
  # 페론 고분의 깨진 꼴은 페카로 가지 않습니다. 두 글은 12-23 페론 그림을 그 창 크기로 줄여 읽었을 때 나온 것이고 로그에는 아직 없어 페론 조각으로도 넣지 않았습니다(모름)
  @{ N = '페론이 깨진 꼴은 페카가 아님(제로고분)'; T = '제로고분심층1층1구역'; E = '' }
  @{ N = '페론이 깨진 꼴은 페카가 아님(께된고분)'; T = '께된고분심층2층1구역'; E = '' }
  # 시즌3 새 던전 '서리 계곡' - 그림 17장은 모두 '서리계곡' 이고, 나머지 넷은 같은 그림을 다른 배율로 읽었을 때 나온 글자입니다
  @{ N = '서리 계곡 고르는 화면'; T = '서리계곡'; E = '서리계곡' }
  @{ N = '서리 계곡 옵션 화면'; T = '〈서리계곡1층1구역'; E = '서리계곡' }
  @{ N = '서리 계곡 오독(H21계곡, 다른 배율)'; T = 'H21계곡'; E = '서리계곡' }
  @{ N = '서리 계곡 오독(셔리계곡, 다른 배율)'; T = '셔리계곡'; E = '서리계곡' }
  @{ N = '서리 계곡 오독(새리계곡, 다른 배율)'; T = '새리계곡'; E = '서리계곡' }
  @{ N = '서리 계곡 오독(서리계콕, 다른 배율)'; T = '서리계콕'; E = '서리계곡' }
)
foreach ($case in $idCases) {
  Assert-Case "ID: $($case.N)" ([string](Get-DgDungeonIdFromTitle -TitleText $case.T)) $case.E
}

# ── 1a. 시작 화면의 던전 ID: 읽은 제목으로 먼저, 못 정했을 때만 넓은 칸으로 다시 (2026-12-23) ──
# 룬다 고르는 화면은 평소 칸에서 '던전' 두 글자만 읽혀(12-23 그림 3장 · 7월 1장) 배치 표를 쓰지 못했습니다. 넓은 칸은 '로다던전' 입니다.
$ocrKoreanEngine = 'ko-engine'
$script:wideReads = @(); $script:wideTexts = @(); $script:wideGames = 0
function Get-GameRegionOcrText {
  param($Game, [int]$ReferenceX, [int]$ReferenceY, [int]$RegionWidth, [int]$RegionHeight, [int]$Scale, $Engine)
  if (-not [object]::ReferenceEquals($Game, $wideGame)) { $script:wideGames++ }
  $script:wideReads += , ("$ReferenceX,$ReferenceY,$RegionWidth,$RegionHeight/$Scale/$Engine")
  $i = $script:wideReads.Count - 1
  if ($i -lt $script:wideTexts.Count) { return [string]$script:wideTexts[$i] }
  return ''
}
$wideGame = [System.Diagnostics.Process]::GetCurrentProcess()
foreach ($case in @(
    @{ N = '제목으로 정해지면 다시 읽지 않음'; T = '서리계곡'; W = @('로다던전'); E = '서리계곡 / ' },
    @{ N = '룬다 고르는 화면 (던전 → 넓은 칸 로다던전)'; T = '던전'; W = @('로다던전'); E = '룬다 / 30,34,420,66/3/ko-engine' },
    @{ N = '첫 배율이 못 정하면 배율 4 (마스 7월 그림 꼴)'; T = '파스던전'; W = @('파스던전', '마스던전'); E = '마스던전 / 30,34,420,66/3/ko-engine 30,34,420,66/4/ko-engine' },
    @{ N = '둘 다 못 정하면 모름'; T = ''; W = @('', '글라스기브넨던전'); E = ' / 30,34,420,66/3/ko-engine 30,34,420,66/4/ko-engine' })) {
  $script:wideReads = @(); $script:wideTexts = @($case.W)
  $wideId = Resolve-DgDungeonId -Game $wideGame -TitleText $case.T
  Assert-Case "ID 다시 읽기: $($case.N)" ('{0} / {1}' -f $wideId, ($script:wideReads -join ' ')) $case.E
}
Assert-Case 'ID 다시 읽기: 같은 게임 창을 읽음' $script:wideGames 0
# 던전 ID 를 정하는 자리 둘이 모두 이 함수를 씁니다 (제목만 보는 옛 대입이 남으면 그 길에서는 룬다를 모릅니다)
$idSource = Remove-SourceComments -Text ([IO.File]::ReadAllText($workerPath))
Assert-Case '배선: 던전 ID 를 정하는 자리 = 다시 읽기 2곳 · 제목만 0곳' `
  ('{0} · {1}' -f [regex]::Matches($idSource, '\$script:dgDungeonId = Resolve-DgDungeonId -Game \$Game -TitleText \$titleText').Count,
    [regex]::Matches($idSource, '\$script:dgDungeonId = Get-DgDungeonIdFromTitle').Count) '2 · 0'
# 심층 모드 ID 판별 (본체의 deep 치환과 동일하게 테이블을 바꿔 판정)
$savedNamePatterns = $dgNamePatterns
$dgNamePatterns = $ddNamePatterns
Assert-Case 'ID(심층): 마스 오독(파스, 실기 21:52)' ([string](Get-DgDungeonIdFromTitle -TitleText '파스던전')) '마스던전'
Assert-Case 'ID(심층): 파스 + 층구역 제목' ([string](Get-DgDungeonIdFromTitle -TitleText '파스1층2구역')) '마스던전'
Assert-Case 'ID(심층): 페카 涎분 뭉개짐 (01:41 실사고 원문)' ([string](Get-DgDungeonIdFromTitle -TitleText '표119涎분긬증2증3구역')) '페카고분'
# 시즌3에 새로 생긴 심층 '페론 고분' (2026-12-23 그림 9장의 판독 원문 - 표에 없던 때는 셋 다 던전 모름이었음).
# 고르는 화면의 '표1尾고분' 은 페카의 '표1`,涎분…' 과 앞 두 글자가 같아, '표1' 로 가르면 둘 다 맞아 모름이 됩니다 - 두 던전을 나란히 단언합니다
Assert-Case 'ID(심층): 페론 고르는 화면 (표1尾고분, 12-23 그림 5장 모두)' ([string](Get-DgDungeonIdFromTitle -TitleText '표1尾고분')) '페론고분'
Assert-Case 'ID(심층): 페론 옵션 화면 (페른, 12-23 그림 3장)' ([string](Get-DgDungeonIdFromTitle -TitleText '〈페른고분심층2층1구역')) '페론고분'
Assert-Case 'ID(심층): 페론 옵션 화면 (페로, 12-23 그림 1장)' ([string](Get-DgDungeonIdFromTitle -TitleText '〈페로고분심층1층1구역')) '페론고분'
Assert-Case 'ID(심층): 페론 고르는 화면의 다른 이형 (표1`쿺고분, 일반 던전 그림 2장 - 제목 글자가 같음)' ([string](Get-DgDungeonIdFromTitle -TitleText '표1`쿺고분')) '페론고분'
Assert-Case 'ID(심층): 일반 던전 표의 페론 조각이 심층 표에도 모두 있음 (제목 글자가 같아 오독도 같음)' (@(@($savedNamePatterns | Where-Object { $_.Id -eq '페론고분' })[0].Any | Where-Object { @($ddNamePatterns | Where-Object { $_.Id -eq '페론고분' } | ForEach-Object { $_.Any }) -notcontains $_ }) -join ',') ''
Assert-Case 'ID(심층): 페카는 페론이 늘어도 페카 (표1`,涎분, 실사고 원문)' ([string](Get-DgDungeonIdFromTitle -TitleText '표1`,涎분긬증2증3구역')) '페카고분'
# 2026-12-27 등록: 위 일반 표의 행과 같은 글을 심층 표로 봅니다 (실제로 나온 자리는 모두 심층입니다)
foreach ($case in @(
    @{ T = '께고분심층1층3구역'; E = '페카고분' }, @{ T = '체,口분심층1층2구역'; E = '페카고분' }, @{ T = '페,口분심층1층1구역'; E = '페카고분' },
    @{ T = '께카고분심층2층3구역'; E = '페카고분' }, @{ T = '”l고분심층2층1구역'; E = '페카고분' },
    @{ T = '제로고분심층1층1구역'; E = '' }, @{ T = '께된고분심층2층1구역'; E = '' })) {
  Assert-Case ('ID(심층): {0} = {1}' -f $case.T, $(if ($case.E) { '페카 고분' } else { '모름 - 페론이 깨진 꼴' })) ([string](Get-DgDungeonIdFromTitle -TitleText $case.T)) $case.E
}
$pecaFragments = foreach ($table in @($savedNamePatterns, $ddNamePatterns)) { , @(@($table | Where-Object { $_.Id -eq '페카고분' })[0].Any) }
Assert-Case 'ID(심층): 12-27 에 더한 네 조각이 두 표에 모두 있음' `
  ((@('카고분', '께고분', ',口분', 'l고분') | ForEach-Object { '{0}{1}' -f [int]($pecaFragments[0] -ccontains $_), [int]($pecaFragments[1] -ccontains $_) }) -join ' ') '11 11 11 11'
# 심층 표 두 개의 짝: 이름만 있고 배치가 없으면 이름표를 못 읽는 순간 자리를 못 만들고 멈춥니다 (시즌3 페론 고분은 둘 다 없어 같은 자리에서 멈췄음)
Assert-Case '심층 매핑 던전 수' $ddLayoutTable.Keys.Count 10
Assert-Case '심층: 배치가 없는 이름 = 없음 (바리 1 · 2광구는 이름 표가 아니라 판별 함수가 가름)' (@(@($ddNamePatterns | ForEach-Object { [string]$_.Id }) + @('바리1광구', '바리2광구') | Where-Object { -not $ddLayoutTable.ContainsKey($_) }) -join ',') ''
Assert-Case '심층 매핑 페론고분 1층/2층 (일반 던전의 페론 고분과 같은 지도)' ($ddLayoutTable['페론고분'] -join '/') 'CR/A'
$dgNamePatterns = $savedNamePatterns

# ── '우연한 만남' 토글 라벨 앵커 (2026-08-13 19:15 실사고 - 고정점 폐기, 자기앵커) ──
# 실측: 1272 '만남'(1137,416)→토글(1180,416) / 네이티브1908 '만남'(1095,441)→토글(1136,443)
$anchorMannam = Select-DgChanceToggleAnchor -Words @(@{ Text = '우연한'; X = 1095; Y = 441 }, @{ Text = '만남'; X = 1137; Y = 416 })
Assert-Case '토글 앵커: 만남 1순위 +(42,1)' ('{0},{1}' -f $anchorMannam.X, $anchorMannam.Y) '1179,417'
$anchorUyeon = Select-DgChanceToggleAnchor -Words @(@{ Text = '우연한'; X = 1095; Y = 441 })
Assert-Case '토글 앵커: 만남 없으면 우연한 2순위 +(82,2)' ('{0},{1}' -f $anchorUyeon.X, $anchorUyeon.Y) '1177,443'
# 합쳐진 단어 3순위 (키아던전_옵션1층 실측 - 중심 (1112,416)→토글 (1180,416), 오프셋 64)
$anchorMerged = Select-DgChanceToggleAnchor -Words @(@{ Text = '우연한만남'; X = 1112; Y = 416 })
Assert-Case '토글 앵커: 합쳐진 단어(우연한만남) 3순위 +(64,1)' ('{0},{1}' -f $anchorMerged.X, $anchorMerged.Y) '1176,417'
Assert-Case '토글 앵커: 분리 단어가 있으면 만남 우선 (합침보다 정밀)' `
  ('{0}' -f ([string](Select-DgChanceToggleAnchor -Words @(@{ Text = '우연한만남'; X = 1112; Y = 416 }, @{ Text = '만남'; X = 1137; Y = 416 })).X)) '1179'
Assert-Case '토글 앵커: 단어 없음 = null (호출부 fail-closed)' `
  ($null -eq (Select-DgChanceToggleAnchor -Words @())) $true
Assert-Case '토글 앵커: 오독 합침(후연한만남)은 미등록 - 다른 배율이 구제 (s2 실측)' `
  ($null -eq (Select-DgChanceToggleAnchor -Words @(@{ Text = '후연한만남'; X = 1113; Y = 415 }))) $true

# ── 1b. 선택 화면 제목 판정 (2026-07-25 실기: '페카 고분' 제목에 '던전'이 없어
#        시작 전 정리가 선택 화면을 알 수 없는 화면으로 오인 - 고분·광구·ID 매칭 추가) ──
$selTitleCases = @(
  @{ N = '일반 던전 선택';        T = '글라스기브넨던전'; E = $true }
  @{ N = '피오드 계열(오드)';     T = '바리오드';         E = $true }
  @{ N = '페카 고분 (사고 재현)'; T = '페카 고분';        E = $true }
  @{ N = '페론 고분';             T = '페론고분';         E = $true }
  @{ N = '바리 1광구';            T = '바리 1광구';       E = $true }
  @{ N = '던전 글자 깨짐 + ID 매칭'; T = '키아';          E = $true }
  @{ N = '룬다 오독(눛나) 던전 조각'; T = '눛나던전';     E = $true }
  @{ N = '옵션 화면은 선택 아님'; T = '1층3구역';         E = $false }
  @{ N = '오드 포함 옵션도 선택 아님'; T = '피오드1층1구역'; E = $false }
  @{ N = '구역 깨진 옵션도 층으로 제외 (리뷰 지적)'; T = '페카고분1층3구멱'; E = $false }
  @{ N = '광구 옵션 구역 깨짐도 제외'; T = '바리1광구2층3구멱'; E = $false }
  @{ N = '필드 오독';             T = '.크협크집';        E = $false }
  @{ N = '빈 제목';               T = '';                 E = $false }
  # 2026-07-28 21:58 실기: 심층 전용 던전은 던전 모드 이름 테이블에 없어 미인식 →
  # 탭 자동 전환 게이트 도달 불가 → 심층 이름 조각을 모드 무관 인정
  @{ N = '심층 전용: 북쪽 폐허';   T = '북쪽폐허';         E = $true }
  @{ N = '심층 전용: 북쪽 오독(폐하, 실기)'; T = '북쪽폐하'; E = $true }
  @{ N = '심층 전용: 남쪽 폐허';   T = '남쪽폐허';         E = $true }
  @{ N = '심층 옵션 제목은 여전히 선택 아님'; T = '북쪽폐하심층2층3구역'; E = $false }
  @{ N = '실다 옵션 제목도 선택 아님 (08-12 실측 문자열)'; T = '실다2층3구역'; E = $false }
  @{ N = '문다 옵션 제목도 선택 아님 (11-27 실사용 문자열)'; T = '문다던전2층3구역'; E = $false }
  # '문다' 등록이 이 판정에서 바꾸는 유일한 꼴 (파생 행 - 관측 없음, 2026-11-27 검토 반영): 층 · 구역 · 던전이 통째로 죽고 '문다' 만 남은 제목은 등록 전 False →
  # 등록 뒤 True 다. 다른 등록 조각의 '로다0'(08-11 23:29 실사고 - 좁은 판독에서 구역/층 소실)과 같은 등급이고, 옵션 화면이면 넓은 판독 사다리와 진입 버튼
  # ('입장하기') probe 무효화가 받는다(아래 08-13 행의 근거와 같음). 관측된 '문다' 판독(11-27 '문다던전2층N구역' · 09-17 '문다1층N구역')은 모두 '구역' 이 살아
  # 위 행처럼 선제외에서 끝난다 - 이 행이 거짓이 되면 등록이 빠졌거나 ID 매칭 가지가 사라진 것
  @{ N = "파생(관측 없음): 층·구역이 죽은 '문다0' 은 선택으로 판정됨 - 등록의 부작용 문서화 (probe 무효화가 받음)"; T = '문다0'; E = $true }
  # 08-13 00:51 실사고 문서화: 구역이 통째로 죽은 옵션 제목은 '고분' 조각 때문에 선택
  # 화면으로 **오판된다** - 이게 참이라서 시작 판정의 진입 버튼('입장하기') probe 무효화가
  # 필요하다 (워커 $optionsByProbe). 이 단언이 거짓이 되면 그 무효화의 근거가 사라진 것.
  @{ N = '죽은 옵션 제목(메카고분0°°==)은 선택으로 오판됨 (probe 무효화 근거)'; T = '메카고분0°°=='; E = $true }
  # 2026-12-27 이름 조각 넷이 이 판정에 주는 것: '카고분' · '께고분' · 'l고분' 은 '고분' 이 이미 걸려 달라지는 것이 없고, 달라지는 꼴은 ',口분' 하나입니다(파생 행 - 관측 없음).
  # 쉼표를 뺀 '口분' 으로 넣으면 '30분' 이 '3口분' 으로 깨진 글까지 고르는 화면이 됩니다
  @{ N = "시간 글(3口분)은 선택 아님 - 쉼표까지 넣은 까닭"; T = '3口분'; E = $false }
  @{ N = "파생(관측 없음): 층·구역이 죽은 '체,口분' 은 선택으로 판정됨"; T = '체,口분'; E = $true }
  @{ N = '깨진 옵션 제목도 층 · 구역이 있으면 선택 아님(체,口분, 11-13)'; T = '체,口분심층1층2구역'; E = $false }
)
foreach ($case in $selTitleCases) {
  Assert-Case "선택제목: $($case.N)" (Test-DgSelectionTitle -TitleText $case.T) $case.E
}

# ── 1c. 2026-08-12 실사고의 ID→배치→예비 좌표 연결 계약 (실측 진리표) ─────────
# 사슬: '실다2층3구역' 오독으로 ID 불명 → 배치표 차단 → 라벨 탐색 전멸(s4/6/8) →
# fail-closed 정지. '실다' 등록으로 ID=룬다가 서면 아래 연결이 좌표까지 이어져야 한다.
# 기대값은 소스 사본이 아니라 **캡처 실측**이다: 2026-12-23 시즌3 룬다 2층 옵션 그림 3장에서 2-2 라벨
# 중심 (862,238~239) - 예비 좌표 (862,238)와 일치 확인. 배치·좌표를 바꾸면 이 실측과 어긋난다.
# (옛 화면에서는 875,239 였다 - 08-12 오류 캡처 s10. 그 뒤 옵션 지도가 12픽셀 왼쪽으로 옮겨짐 - 2026-10-15 와 11-13 사이)
Assert-Case '연결: 룬다 2층 배치 = CR (실측 배치표)' ([string]$dgLayoutTable['룬다'][1]) 'CR'
$crFallback = Get-DgOptStageFallbackPoint -Stage '2-2' -LayoutType 'CR'
Assert-Case '연결: CR 2-2 예비 좌표 = 862,238 (12-23 시즌3 그림 실측 862,238~239와 일치)' `
  ('{0},{1}' -f $crFallback.X, $crFallback.Y) '862,238'
# 2026-11-27 실사용의 같은 사슬('문다'): 제목 → ID 룬다 → 2층 배치 CR → 2-1 예비 좌표. 기대 좌표의 근거는 같은 창(1908x1076 · 창 DPI 144)의 실사용 로그입니다 -
# 15:53:26 ID 가 섰을 때(제목 '른다…') '구역 2-1 카드 클릭 - 예비 좌표' → 15:53:27 '옵션 화면에서 구역 2-1 전환 확인'. '문다' 로 읽힌 판은 ID 가 비어 이 경로에 닿지 못했다
# (그때 표의 자리는 874,326 이었고 지도는 이미 12픽셀 왼쪽으로 옮겨져 있어 카드 오른쪽 끝 가까이를 눌렀습니다. 지금 표는 862,326 -
#  그 자리가 그 11-27 그림에서 2-1 카드 위인지는 test_dg_title_ocr_offline 이 봅니다)
$mundaDungeonId = [string](Get-DgDungeonIdFromTitle -TitleText '문다던전2층3구역')
Assert-Case "연결: '문다던전2층3구역' → ID 룬다 → 2층 배치 CR (ID 가 비면 배치표에 닿지 못함)" `
  ('{0}/{1}' -f $mundaDungeonId, $(if ($mundaDungeonId -and $dgLayoutTable.ContainsKey($mundaDungeonId)) { [string]$dgLayoutTable[$mundaDungeonId][1] } else { '(배치 없음)' })) '룬다/CR'
$crFallback21 = Get-DgOptStageFallbackPoint -Stage '2-1' -LayoutType 'CR'
Assert-Case '연결: CR 2-1 예비 좌표 = 862,326 (옛 874,326 에서 옮겨진 12 를 뺌)' `
  ('{0},{1}' -f $crFallback21.X, $crFallback21.Y) '862,326'

# ── 1d. 옵션 라벨 탐색 배율 배선 (2026-08-12 - s4/6/8 전멸 프레임 실측으로 s10 추가) ──
# s10은 일반 던전 한정: 심층은 라벨 발견 시 카드 픽셀 검증을 생략하는 계약이라 오탐이
# 곧 오클릭 - 픽셀 게이트 없는 경로는 실측 없이 넓히지 않는다 (교차 리뷰 합의).
$cardCode = ((([string](Get-SourceFunctionDefinitions -Path $workerPath -Names @('Get-DgOptStageCardPoint'))) `
    -split "`r?`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n")
Assert-Case '배선: 옵션 라벨 탐색 기본 배율 4·6·8' ($cardCode -match '\$labelScales = @\(4, 6, 8\)') $true
Assert-Case '배선: s10은 일반 던전 한정 (심층 제외 - 픽셀 게이트 없음)' `
  ($cardCode -match 'if \(-not \$deepMode\) \{ \$labelScales \+= 10 \}') $true

# ── 2. 던전·층 → 유형 매핑 (40장 3중 교차 검증 결과 그대로) ─────────────────
$layoutCases = @(
  @{ D = '룬다';      F = @('A', 'CR') }
  @{ D = '피오드';    F = @('B', 'A') }
  @{ D = '페카고분';  F = @('B', 'A') }
  @{ D = '페론고분';  F = @('CR', 'A') }
  @{ D = '바리1광구'; F = @('A', 'B') }
  @{ D = '바리2광구'; F = @('B', 'A') }
  @{ D = '마스던전';  F = @('B', 'CN') }
  @{ D = '라비던전';  F = @('A', 'A') }
  @{ D = '알비던전';  F = @('A', 'B') }
  @{ D = '키아던전';  F = @('CR', 'A') }
  @{ D = '서리계곡';  F = @('CR', 'B') }   # 시즌3 새 던전 (2026-12-23 그림 17장 - 자리는 test_dg_season3_offline)
)
Assert-Case '매핑 던전 수' $dgLayoutTable.Keys.Count 11
# '매우 어려움'이 없는 던전 = 시작 전에 까닭을 적고 멈추는 표. 시즌3 업데이트로 룬다 · 피오드에는 생겼고 서리 계곡에는 없습니다 (2026-12-23 그림)
Assert-Case "'매우 어려움' 없는 던전 = 서리 계곡 하나 (룬다 · 피오드는 시즌3에 생김)" ($dgTwoTierDungeons -join ',') '서리계곡'
foreach ($case in $layoutCases) {
  Assert-Case "매핑 $($case.D) 1층" ($dgLayoutTable[$case.D][0]) $case.F[0]
  Assert-Case "매핑 $($case.D) 2층" ($dgLayoutTable[$case.D][1]) $case.F[1]
}

# ── 3. 선택 화면 템플릿 + 포커스 밀림 (1층 포커스 기준, 2층 포커스 = -29) ────
Assert-Case '포커스 밀림 상수' $dgFocusShiftY 29
$selCases = @(
  @{ N = 'A형 1-1 (1층 포커스)';  T = 'A';  S = '1-1'; F = 1; X = 206; Y = 425 }
  @{ N = 'A형 1-1 (2층 포커스)';  T = 'A';  S = '1-1'; F = 2; X = 206; Y = 396 }
  @{ N = 'A형 2-2 (사고 라벨 위치)'; T = 'A'; S = '2-2'; F = 1; X = 293; Y = 668 }
  @{ N = 'B형 1-2';               T = 'B';  S = '1-2'; F = 1; X = 293; Y = 338 }
  @{ N = 'CR형 1-2 = 위 카드';    T = 'CR'; S = '1-2'; F = 1; X = 249; Y = 337 }
  @{ N = 'CR형 1-1 = 아래 카드';  T = 'CR'; S = '1-1'; F = 1; X = 249; Y = 425 }
  @{ N = 'CN형 2-1 = 위 카드 (마스)'; T = 'CN'; S = '2-1'; F = 1; X = 249; Y = 580 }
  @{ N = 'CN형 2-2 = 아래 카드 (2층 포커스)'; T = 'CN'; S = '2-2'; F = 2; X = 249; Y = 638 }
  @{ N = 'CR형 2-3 대카드';       T = 'CR'; S = '2-3'; F = 1; X = 353; Y = 637 }
)
foreach ($case in $selCases) {
  $point = Get-DgSelStagePoint -LayoutType $case.T -Stage $case.S -FocusFloor $case.F
  Assert-Case "$($case.N): X" $point[0] $case.X
  Assert-Case "$($case.N): Y" $point[1] $case.Y
}
Assert-Case '선택: 유형 없음 = 좌표 없음' ($null -eq (Get-DgSelStagePoint -LayoutType '' -Stage '1-1' -FocusFloor 1)) $true
Assert-Case '선택: 모르는 구역 = 좌표 없음' ($null -eq (Get-DgSelStagePoint -LayoutType 'A' -Stage '3-1' -FocusFloor 1)) $true

# ── 4. 카드 색 판별식 (40장 픽셀 실측: 포커스 카드 300/300 + 딤 카드 300/300 통과,
#       빈 공간·패널 배경 오탐 0/120 - 비포커스 패널 딤 카드까지 포함해 보정) ─────
$colorCases = @(
  @{ N = '카드 남색 평균';        R = 57;  G = 62;  B = 111; E = $true }
  @{ N = '카드 남색 최저 경계';   R = 42;  G = 39;  B = 69;  E = $true }
  @{ N = '선택 카드 밝은 내부';   R = 85;  G = 93;  B = 147; E = $true }
  @{ N = '비포커스 딤 카드 최저 (룬다 2-1)'; R = 30; G = 30; B = 52; E = $true }
  @{ N = '비포커스 딤 대카드 (피오드 2-3)';  R = 34; G = 35; B = 56; E = $true }
  @{ N = '어두운 배경(장면)';     R = 29;  G = 29;  B = 33;  E = $false }
  @{ N = '밝은 회색(장면)';       R = 147; G = 147; B = 147; E = $false }
  @{ N = '보라 포커스 패널 배경'; R = 39;  G = 11;  B = 87;  E = $false }
  @{ N = '보라 패널 배경 밝은 쪽 (알비)'; R = 54; G = 6; B = 128; E = $false }
  @{ N = '금색 선택 브래킷';      R = 239; G = 174; B = 66;  E = $false }
  @{ N = '완전 검정';             R = 0;   G = 0;   B = 0;   E = $false }
)
foreach ($case in $colorCases) {
  Assert-Case "색: $($case.N)" (Test-DgCardColor -R $case.R -G $case.G -B $case.B) $case.E
}

# ── 4b. 난이도 알약 단어 선택 (오채택 방지 - 좌표는 옵션/선택 화면 실측값) ────
$pillOpt3 = @(
  @{ Text = '일반'; X = 652; Y = 120 }, @{ Text = '어려움'; X = 724; Y = 120 },
  @{ Text = '매우'; X = 796; Y = 120 }, @{ Text = '어려움'; X = 841; Y = 120 }
)
$pillBrokenSolo = @(
  @{ Text = '일반'; X = 652; Y = 120 },
  @{ Text = '매우'; X = 796; Y = 120 }, @{ Text = '어려움'; X = 841; Y = 120 }
)
$pillTwoTier = @(@{ Text = '일반'; X = 652; Y = 120 }, @{ Text = '어려움'; X = 724; Y = 120 })
$pillSel3 = @(
  @{ Text = '일반'; X = 69; Y = 186 }, @{ Text = '어려움'; X = 140; Y = 186 },
  @{ Text = '매우'; X = 206; Y = 186 }, @{ Text = '어려움'; X = 252; Y = 186 }
)
$w = Select-DgDifficultyWord -Words $pillOpt3 -Key '어려움'
Assert-Case '알약: 3단계에서 어려움 = 단독 알약' "$($w.X)" '724'
$w = Select-DgDifficultyWord -Words $pillOpt3 -Key '매우어려움'
Assert-Case "알약: 매우어려움 = '매우' 단어" "$($w.X)" '796'
$w = Select-DgDifficultyWord -Words $pillOpt3 -Key '일반'
Assert-Case '알약: 일반 정확 일치' "$($w.X)" '652'
Assert-Case '알약: 단독 어려움 깨짐 → 매우 뒷단어 오채택 금지' `
  ($null -eq (Select-DgDifficultyWord -Words $pillBrokenSolo -Key '어려움')) $true
Assert-Case '알약: 2단계 던전에서 매우어려움 없음' `
  ($null -eq (Select-DgDifficultyWord -Words $pillTwoTier -Key '매우어려움')) $true
$w = Select-DgDifficultyWord -Words $pillSel3 -Key '어려움'
Assert-Case '알약: 선택 화면 3단계에서 어려움 = 단독 알약' "$($w.X)" '140'
# 기준 토큰(앵커) 규칙: '일반'/'매우'가 하나도 안 읽히면 '어려움' 단독 채택 금지 (리뷰 2차 리뷰)
Assert-Case '알약: 일반+뒷단어만 읽힘 → 앵커 범위 밖이라 채택 금지' `
  ($null -eq (Select-DgDifficultyWord -Words @(@{ Text = '일반'; X = 652; Y = 120 }, @{ Text = '어려움'; X = 841; Y = 120 }) -Key '어려움')) $true
Assert-Case '알약: 어려움 한 단어만 읽힘 → 앵커 없어 채택 금지' `
  ($null -eq (Select-DgDifficultyWord -Words @(@{ Text = '어려움'; X = 724; Y = 120 }) -Key '어려움')) $true
$w = Select-DgDifficultyWord -Words @(@{ Text = '매우'; X = 796; Y = 120 }, @{ Text = '어려움'; X = 724; Y = 120 }) -Key '어려움'
Assert-Case '알약: 매우가 보이고 짝이 아니면 단독 알약으로 채택' "$($w.X)" '724'
# 표준 위치(HardX) 검증 - 어려움 선택 상태에서 '일반'이 흐릿해 안 읽히는 실사고 대응 (2026-07-25)
$w = Select-DgDifficultyWord -Words @(@{ Text = '어려움'; X = 724; Y = 120 }) -Key '어려움' -HardX 724
Assert-Case '알약: 앵커 없어도 표준 자리(옵션 724)면 채택 (피오드 실사고)' "$($w.X)" '724'
Assert-Case '알약: 표준 자리 밖(매우 뒷단어 841)은 HardX 로도 채택 금지' `
  ($null -eq (Select-DgDifficultyWord -Words @(@{ Text = '어려움'; X = 841; Y = 120 }) -Key '어려움' -HardX 724)) $true
$w = Select-DgDifficultyWord -Words @(@{ Text = '어려움'; X = 140; Y = 186 }) -Key '어려움' -HardX 140
Assert-Case '알약: 선택 화면 표준 자리(140)도 동일 규칙' "$($w.X)" '140'
Assert-Case '알약: HardX 있어도 매우 짝 제외가 우선' `
  ($null -eq (Select-DgDifficultyWord -Words @(@{ Text = '매우'; X = 700; Y = 120 }, @{ Text = '어려움'; X = 745; Y = 120 }) -Key '어려움' -HardX 724)) $true
# 깨짐 이형 '이려움' (2026-07-29 20:02 키아 심층 실기: 매우 어려움 미해금이라 알약 1개+앵커
# 없음 화면에서 스케일 3 OCR이 '이려움'으로 깨져 3회 전부 탈락 → 이형 허용, 가드는 동일 적용)
$w = Select-DgDifficultyWord -Words @(@{ Text = '이려움'; X = 662; Y = 120 }) -Key '어려움' -HardX 660
Assert-Case '알약: 이려움 깨짐도 표준 자리(심층 옵션 660)면 채택 (키아 실사고)' "$($w.X)" '662'
Assert-Case '알약: 이려움이 매우 짝이면 여전히 제외' `
  ($null -eq (Select-DgDifficultyWord -Words @(@{ Text = '매우'; X = 700; Y = 120 }, @{ Text = '이려움'; X = 745; Y = 120 }) -Key '어려움' -HardX 724)) $true
Assert-Case '알약: 이려움도 표준 자리 밖이면 채택 금지' `
  ($null -eq (Select-DgDifficultyWord -Words @(@{ Text = '이려움'; X = 841; Y = 120 }) -Key '어려움' -HardX 660)) $true
Assert-Case '알약: 이려움 이형은 어려움 Key 전용 (일반 Key 에는 불인정)' `
  ($null -eq (Select-DgDifficultyWord -Words @(@{ Text = '이려움'; X = 652; Y = 120 }) -Key '일반')) $true
# 스케일별 추가 이형 (2026-07-29 20:17 페카 실기 - s4 '이컪움'/s5 '이컪울', 선택 화면 실측)
$w = Select-DgDifficultyWord -Words @(@{ Text = '이컪움'; X = 77; Y = 186 }) -Key '어려움' -HardX 78
Assert-Case '알약: 이컪움(s4) 깨짐도 표준 자리(심층 선택 78)면 채택 (페카 실사고)' "$($w.X)" '77'
$w = Select-DgDifficultyWord -Words @(@{ Text = '이컪울'; X = 77; Y = 186 }) -Key '어려움' -HardX 78
Assert-Case '알약: 이컪울(s5) 깨짐도 표준 자리면 채택' "$($w.X)" '77'
Assert-Case '알약: 이컪움도 표준 자리 밖이면 채택 금지' `
  ($null -eq (Select-DgDifficultyWord -Words @(@{ Text = '이컪움'; X = 841; Y = 120 }) -Key '어려움' -HardX 660)) $true
# 2026-09-16 19:43 실사고 (페카 심층 옵션 1273x718): 배율 4·3·2 빈 판독 + s5 '이己1움'@(662,129) 만 - 이형 목록에
# 없어 3회 미탐 → 코드 1 × 3 정지. 오류 캡처 3장 동일 (오프라인 재현은 test_dg_title_ocr_offline). 이형은 어려움
# 키 한정이고 짝 제외·앵커/HardX 게이트는 그대로 - 아래 4케이스가 그 계약을 고정 (설계 리뷰 조건: 짝 제외 케이스 필수).
$w = Select-DgDifficultyWord -Words @(@{ Text = '이己1움'; X = 662; Y = 129 }) -Key '어려움' -HardX 660
Assert-Case '알약: 이己1움(s5) 깨짐도 표준 자리(심층 옵션 660)면 채택 (09-16 실사고 좌표)' "$($w.X)" '662'
Assert-Case '알약: 이己1움이 표준 자리 안이라도 매우 짝(오른쪽 70px)이면 제외' `
  ($null -eq (Select-DgDifficultyWord -Words @(@{ Text = '매우'; X = 620; Y = 129 }, @{ Text = '이己1움'; X = 662; Y = 129 }) -Key '어려움' -HardX 660)) $true
Assert-Case '알약: 이己1움도 앵커 없이 표준 자리 밖이면 채택 금지' `
  ($null -eq (Select-DgDifficultyWord -Words @(@{ Text = '이己1움'; X = 841; Y = 120 }) -Key '어려움' -HardX 660)) $true
Assert-Case '알약: 이己1움 이형은 어려움 Key 전용 (일반 Key 에는 불인정)' `
  ($null -eq (Select-DgDifficultyWord -Words @(@{ Text = '이己1움'; X = 652; Y = 120 }) -Key '일반')) $true
# 다중 스케일 배선: Find-DgDifficultyPoint 가 4→3→5 순서 + '어려움' 한정 s2 최종 폴백
# (2026-08-03 08:50 실사고: 1908 창 실효 배율 저하로 s4/s3/s5 전멸 - s2만 정상 판독.
#  s2는 위치 게이트가 있는 '어려움' 키에만 추가 - 보수 조건)
$workerSource = [IO.File]::ReadAllText($workerPath)
Assert-Case '배선: 알약 탐색 다중 스케일(4,3,5) 사다리' `
  ($workerSource -match '\$pillScales = @\(4, 3, 5\)') $true
Assert-Case '배선: 어려움 키 한정 s2 최종 폴백 (1908 실사고)' `
  ($workerSource -match "if \(\`$key -eq '어려움'\) \{ \`$pillScales \+= 2 \}") $true
Assert-Case '배선: 사다리 변수로 재시도 순회' `
  ($workerSource -match 'foreach \(\$pillScale in \$pillScales\)') $true

# ── 4c. 옵션 제목 보조 판정 (피오듸층3구역 실사고 재현) ──────────────────────
Assert-Case '보조: 사고 원문 제목 + 1층 라벨 2개' `
  ([string](Resolve-DgObservedStage -MapTexts @('1-1', '1-2', '1-3') -TitleText '피오듸층3구역')) '1-3'
Assert-Case '보조: 라벨 1개뿐이면 층 확정 금지' `
  ($null -eq (Resolve-DgObservedStage -MapTexts @('2-3') -TitleText '2층3구역')) $true
Assert-Case '보조: 같은 라벨 두 배율 합의는 인정' `
  ([string](Resolve-DgObservedStage -MapTexts @('2-3', '2-3') -TitleText '피오드2층3구역')) '2-3'
Assert-Case '보조: 층 혼재는 불명' `
  ($null -eq (Resolve-DgObservedStage -MapTexts @('1-1', '2-3') -TitleText '1층3구역')) $true
Assert-Case '보조: 제목에 구역 숫자 없으면 불명' `
  ($null -eq (Resolve-DgObservedStage -MapTexts @('1-1', '1-2') -TitleText '피오드')) $true
Assert-Case '보조: 공물 숫자가 붙어도 마지막 구역 숫자 사용' `
  ([string](Resolve-DgObservedStage -MapTexts @('1-2', '1-1') -TitleText '11층3구역')) '1-3'

# ── 4d. 본체 소스 계약 확인 ──────────────────────────────────────────────────
$workerSource = Get-Content -LiteralPath $workerPath -Raw -Encoding UTF8
Assert-Case "2단계 던전의 '매우 어려움' 시작 차단 존재" `
  ($workerSource.Contains("난이도가 없습니다")) $true
Assert-Case '난이도 클릭 3개 사이트 모두 단어 판정 사용' `
  ([regex]::Matches($workerSource, 'Find-DgDifficultyPoint -Game').Count -ge 3) $true
Assert-Case '커스텀 시작 분기도 제목 불명확 시 보조 판정 사용 (피오듸층 실기 재발 방지)' `
  ($workerSource -match "elseif \(\`$titleMatch -eq 'unclear'\)[\s\S]{0,900}Get-DgOptObservedStage") $true
Assert-Case '미등록 세로형도 대카드(구역 3)는 진행 (페론 실기 과잉 정지 방지)' `
  ($workerSource.Contains('순서 무관 위치라 진행')) $true

# ── 5. 선택↔옵션 템플릿 정합성: 유형·구역 키 완비 ───────────────────────────
foreach ($layoutKey in @('A', 'B', 'CR', 'CN')) {
  Assert-Case "선택 템플릿 $layoutKey 구역 수" $dgSelStagePoints[$layoutKey].Keys.Count 6
  Assert-Case "옵션 템플릿 $layoutKey 구역 수" $dgOptStagePoints[$layoutKey].Keys.Count 3
}
# 매핑이 가리키는 유형이 템플릿에 모두 존재해야 합니다
$missingTypes = 0
foreach ($dungeonKey in $dgLayoutTable.Keys) {
  foreach ($layoutType in $dgLayoutTable[$dungeonKey]) {
    if (-not $dgSelStagePoints.ContainsKey($layoutType)) { $missingTypes++ }
    if (-not $dgOptStagePoints.ContainsKey($layoutType)) { $missingTypes++ }
  }
}
Assert-Case '매핑 유형이 템플릿에 전부 존재' $missingTypes 0

exit $fails
