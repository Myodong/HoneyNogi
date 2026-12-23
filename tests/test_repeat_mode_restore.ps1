# 반복 모드 저장/복원이 [커스텀 반복] 선택을 깨지 않는지 (2026-08-10 11차 점검에서 신설).
#
# 왜 필요한가: 무한 / 횟수 / 시간 / **커스텀 반복** 네 라디오가 **같은 GroupBox** 소속이라
# WinForms 자동 배타가 걸립니다. 10차에서 '반복 모드 복원'을 넣으면서 그 사실을 놓쳐,
# 컨트롤 패널을 켤 때마다 커스텀 선택이 조용히 풀리고 리스트가 통째로 무시됐습니다
# (배포 차단급). 게다가 그 CheckedChanged 가 customEnabledWish 까지 지워 복구도 막혔습니다.
#
# 이 테스트는 **실제 WinForms 라디오**로 그 배타 관계를 재현해 계약을 못 박습니다.
# 소스 문자열만 보면 '순서'를 놓치기 쉬워, 여기서는 동작으로 확인합니다.
$ErrorActionPreference = 'Stop'
$fails = 0
$projectRoot = Split-Path -Parent $PSScriptRoot
$guiPath = Join-Path $projectRoot 'mabinogi_gui.ps1'
$guiSource = [IO.File]::ReadAllText($guiPath)

function Assert-Case {
  param([string]$Name, $Actual, $Expect)
  if ("$Actual" -eq "$Expect") { "OK   {0}: {1}" -f $Name, $Actual }
  else { "FAIL {0}: 실제 [{1}] 기대 [{2}]" -f $Name, $Actual, $Expect; $script:fails++ }
}

Add-Type -AssemblyName System.Windows.Forms

# ── ① 실제 라디오 그룹으로 배타 관계와 복원 순서를 재현 ─────────────────────
function Test-RestoreKeepsCustom {
  # 반환: 복원이 끝난 뒤 '커스텀이 여전히 선택돼 있는가 / wish 가 살아 있는가'
  param([string]$SavedMode, [bool]$CustomEnabled, [bool]$GuardEnabled)
  $grp = New-Object System.Windows.Forms.GroupBox
  $rbInfinite = New-Object System.Windows.Forms.RadioButton
  $rbCount = New-Object System.Windows.Forms.RadioButton
  $rbTime = New-Object System.Windows.Forms.RadioButton
  $rbCustom = New-Object System.Windows.Forms.RadioButton
  foreach ($rb in @($rbInfinite, $rbCount, $rbTime, $rbCustom)) { $grp.Controls.Add($rb) }
  $script:wish = $false
  $script:crSwitching = $false
  # ★ 여기서 .GetNewClosure() 를 쓰면 **이 프로젝트가 문서화한 PS 5.1 함정**을 그대로 밟습니다:
  #   함수 안에서 만든 클로저는 새 동적 모듈을 만들고 **지역 변수만** 복사하므로 $script: 대입이
  #   테스트의 스크립트 스코프에 닿지 않습니다(작성 중 실제로 밟아 wish 단언 4건이 헛돌았습니다).
  #   센더는 $this 로 받고 클로저는 만들지 않습니다.
  $rbCustom.Add_CheckedChanged({
      if (-not $script:crSwitching) { $script:wish = [bool]$this.Checked }
    })
  try {
    # (1) 먼저 커스텀 선택 의도를 복원 (본체 Load-SettingsToUi 앞부분과 같은 순서)
    $script:wish = $CustomEnabled
    if ($CustomEnabled) { $rbCustom.Checked = $true }
    # (2) 그다음 상단 모드 복원 - 가드가 있으면 커스텀일 때 건너뜀
    if ((-not $GuardEnabled) -or (-not $rbCustom.Checked)) {
      switch ($SavedMode) {
        'count' { $rbCount.Checked = $true }
        'time' { $rbTime.Checked = $true }
        default { $rbInfinite.Checked = $true }
      }
    }
    return @{ CustomChecked = [bool]$rbCustom.Checked; Wish = [bool]$script:wish }
  } finally {
    foreach ($rb in @($rbInfinite, $rbCount, $rbTime, $rbCustom)) { $rb.Dispose() }
    $grp.Dispose()
  }
}

# 가드가 없으면(10차 상태) 저장값이 무엇이든 커스텀이 풀립니다 - 그것이 그 회귀의 정체입니다
foreach ($mode in @('', 'infinite', 'count', 'time')) {
  $broken = Test-RestoreKeepsCustom -SavedMode $mode -CustomEnabled $true -GuardEnabled $false
  Assert-Case "가드 없음(회귀 재현): mode='$mode' 이면 커스텀이 풀린다" $broken.CustomChecked $false
  Assert-Case "가드 없음(회귀 재현): wish 까지 지워진다 mode='$mode'" $broken.Wish $false
}
# 가드가 있으면 네 경우 모두 커스텀이 유지돼야 합니다
foreach ($mode in @('', 'infinite', 'count', 'time')) {
  $fixed = Test-RestoreKeepsCustom -SavedMode $mode -CustomEnabled $true -GuardEnabled $true
  Assert-Case "가드 있음: mode='$mode' 여도 커스텀 유지" $fixed.CustomChecked $true
  Assert-Case "가드 있음: wish 보존 mode='$mode'" $fixed.Wish $true
}
# 커스텀이 꺼져 있으면 저장된 모드가 정상 복원돼야 합니다 (가드가 과잉 차단하지 않는지)
$plain = Test-RestoreKeepsCustom -SavedMode 'count' -CustomEnabled $false -GuardEnabled $true
Assert-Case '커스텀 아님: 상단 모드 복원이 막히지 않는다' $plain.CustomChecked $false

# ── ② 배선 가드: 본체에 그 가드가 실제로 있는가 ─────────────────────────────
Assert-Case '배선: 커스텀이면 상단 모드 복원을 건너뛴다' `
  ([bool]($guiSource -match '(?s)if \(-not \$rbCustomRepeat\.Checked\) \{\s*\r?\n\s*try \{\s*\r?\n\s*switch \(\[string\]\$cfg\.repeat\.mode\)')) 'True'
# 저장 쪽도 같은 계약이어야 합니다 - 커스텀 중에 'infinite' 로 덮으면 사용자가 커스텀을 껐을 때
# 원래 쓰던 '횟수 N' 이 사라집니다
Assert-Case '배선: 커스텀 중에는 상단 모드를 덮어쓰지 않는다' `
  ([bool]($guiSource -match '(?s)if \(-not \$rbCustomRepeat\.Checked\) \{\s*\r?\n\s*\$repeatMode = ')) 'True'
# 네 라디오가 같은 그룹이라는 사실 자체도 고정합니다 (누가 그룹을 나누면 이 계약의 전제가 바뀜)
Assert-Case '전제: 네 라디오가 같은 GroupBox 소속' `
  ([regex]::Matches($guiSource, '\$grpRepeat\.Controls\.Add\(\$rb(Infinite|Count|Time|CustomRepeat)\)').Count) 4

# ── ③ '시간 지정'을 고르면 시각 칸이 지금 시각으로 채워지는가 (2026-12-23) ─────────────
# 사용자 요청: 반복을 '시간 지정'으로 고르면 지난번에 쓰던 시각 대신 지금 시각이 들어가게. 지키는 약속 다섯 가지:
#   (1) 무한 · 횟수 · 커스텀에서 '시간 지정'으로 바꾸면 지금 시각      (2) 이미 '시간 지정'인데 다시 누르면 맞춰 둔 시각 그대로
#   (3) 창을 열 때 되살아난 '시간 지정'은 저장된 시각 그대로            (4) 대분류 · 콘텐츠 전환은 시각을 건드리지 않음
#   (5) 실행 중에는 반복 묶음이 잠겨 바꿀 수 없음
# 반복 묶음은 패널 소스의 최상위 문장(컨트롤 생성 · 배치 · 이벤트 처리기)을 그대로 떼어 만듭니다 - 사본으로 만들면 소스가 바뀌어도 시험이 안 움직입니다.
# '지금'은 Get-Date 를 함수로 바꿔 고정합니다 - 초까지 정확히 같은지 보고, 시간이 흐른 뒤 다시 고르면 새 시각인지도 가릴 수 있습니다.
Add-Type -AssemblyName System.Drawing
$guiTokens = $null; $guiErrors = $null
$guiAst = [System.Management.Automation.Language.Parser]::ParseFile($guiPath, [ref]$guiTokens, [ref]$guiErrors)
$repeatStatements = @($guiAst.EndBlock.Statements | Where-Object { $_.Extent.Text -match '^\$(grpRepeat|rbInfinite|rbCount|numCount|rbTime|dtpUntil|rbCustomRepeat)\b' })
$repeatGroupBlock = [scriptblock]::Create((@($repeatStatements | ForEach-Object { $_.Extent.Text }) -join "`n"))

function Get-SourceNodes {
  # 패널 AST 에서 조건에 맞는 노드 전부 (노드의 종류로 고르므로 주석이나 문자열에 든 같은 글자는 섞이지 않습니다)
  param($Root, [scriptblock]$Predicate)
  return $Root.FindAll($Predicate, $true)
}
function Get-OwnerFunctionName {
  # 노드를 감싼 함수 이름 ('' = 함수 밖)
  param($Node)
  for ($parent = $Node.Parent; $null -ne $parent; $parent = $parent.Parent) {
    if ($parent -is [System.Management.Automation.Language.FunctionDefinitionAst]) { return $parent.Name }
  }
  return ''
}
# 창을 열 때의 복원 - Load-SettingsToUi 안의 두 문장 (저장된 시각 되살리기 · 저장된 방식 켜기)
$loadFunctionAst = @(Get-SourceNodes $guiAst { param($node) ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and ($node.Name -eq 'Load-SettingsToUi') })[0]
$restoreStatements = @($loadFunctionAst.Body.EndBlock.Statements | Where-Object {
    (($_ -is [System.Management.Automation.Language.TryStatementAst]) -and $_.Extent.Text.Contains('$cfg.repeat.untilTime')) -or
    (($_ -is [System.Management.Automation.Language.IfStatementAst]) -and $_.Extent.Text.Contains('$cfg.repeat.mode')) })
$restoreBlock = [scriptblock]::Create((@($restoreStatements | ForEach-Object { $_.Extent.Text }) -join "`n"))
# 콘텐츠 전환이 반복 라디오를 다루는 문장 - $updateCategoryPanels 안의 if ($supportsCustom …) 하나
$switchStatements = @(Get-SourceNodes $guiAst { param($node) ($node -is [System.Management.Automation.Language.IfStatementAst]) -and ($node.Clauses[0].Item1.Extent.Text -eq '-not $supportsCustom') })
$switchBlock = [scriptblock]::Create((@($switchStatements | ForEach-Object { $_.Extent.Text }) -join "`n"))
Assert-Case '③ 추출: 복원 문장 2 · 콘텐츠 전환 문장 1' ('{0}/{1}' -f $restoreStatements.Count, $switchStatements.Count) '2/1'

$clockFirst = [datetime]::new(2026, 12, 23, 14, 5, 37)    # '시간 지정'을 처음 고르는 때
$clockLater = [datetime]::new(2026, 12, 23, 16, 40, 12)   # 시간이 흐른 뒤
$lastTimeUntil = [datetime]::new(2026, 12, 20, 7, 0, 0)   # 지난번에 쓰던 시각이 칸에 남아 있는 상태
$pickedUntil = [datetime]::new(2026, 12, 23, 23, 30, 0)   # 사용자가 손으로 맞춘 끝낼 시각
function Get-Date { return $script:repeatNow }
function Add-GuiLog { param([string]$Message) $script:repeatLogs += $Message }
function Save-CustomRepeatToConfig { }   # 커스텀 라디오 처리기가 부르는 저장 - 이 시험은 설정 파일을 쓰지 않습니다
$radioOnClick = [System.Windows.Forms.RadioButton].GetMethod('OnClick', [System.Reflection.BindingFlags]'Instance, NonPublic')
function Invoke-RadioPress {
  # 라디오를 누른 것과 같은 길 - 실제로 눌렀을 때 WinForms 가 부르는 OnClick 을 직접 부릅니다 (Checked 를 켜고 Click 을 냄).
  # PerformClick 은 보이지 않는 창에서 아무 일도 하지 않아 누른 것을 흉내 낼 수 없습니다
  param($Radio)
  [void]$radioOnClick.Invoke($Radio, @([System.EventArgs]::Empty))
}
function Invoke-RepeatRow {
  # 반복 묶음을 새로 만들고 단계를 실행한 뒤 '고른 방식 | 시각 칸 | 시각 칸이 켜져 있는가' 를 돌려줍니다.
  # 단계는 점소싱이라 $rbTime · $dtpUntil 같은 제품 변수를 그대로 씁니다
  param([scriptblock]$Steps)
  $script:repeatNow = $clockFirst
  $script:repeatLogs = @()
  $script:uiReady = $true
  $script:crSwitching = $false
  $script:crLoading = $false
  $script:customEnabledWish = $false
  $updateCategoryPanels = $null   # 커스텀 라디오 처리기가 부르는 화면 배치 - 없으면 건너뜀(제품의 창 만들기 도중과 같음)
  $grpRepeat = $null
  try {
    . $repeatGroupBlock
    $rbCustomRepeat.Enabled = $true
    $dtpUntil.Value = $lastTimeUntil
    . $Steps
    $picked = @(@($rbInfinite, $rbCount, $rbTime, $rbCustomRepeat) | Where-Object { $_.Checked } | ForEach-Object { $_.Text.TrimEnd(':') }) -join '+'
    return ('{0} | {1} | {2}' -f $picked, $dtpUntil.Value.ToString('MM-dd HH:mm:ss'), $dtpUntil.Enabled)
  } catch {
    return ('예외: ' + $_.Exception.Message)
  } finally {
    if ($null -ne $grpRepeat) { $grpRepeat.Dispose() }
  }
}

# (1) 다른 방식에서 고르면 지금 시각
Assert-Case '③ (1) 무한 → 시간 지정: 지금 시각' (Invoke-RepeatRow { Invoke-RadioPress $rbTime }) '시간 지정 | 12-23 14:05:37 | True'
Assert-Case '③ (1) 횟수 → 시간 지정: 지금 시각' (Invoke-RepeatRow { Invoke-RadioPress $rbCount; Invoke-RadioPress $rbTime }) '시간 지정 | 12-23 14:05:37 | True'
Assert-Case '③ (1) 커스텀 → 시간 지정: 지금 시각 · 커스텀 동안 잠겼던 시각 칸이 다시 켜짐' (Invoke-RepeatRow {
    Invoke-RadioPress $rbCustomRepeat; if ($dtpUntil.Enabled) { throw '커스텀인데 시각 칸이 잠기지 않음' }; Invoke-RadioPress $rbTime }) '시간 지정 | 12-23 14:05:37 | True'
Assert-Case '③ (1) 나갔다가 시간이 흐른 뒤 돌아오면 그때의 지금 시각' (Invoke-RepeatRow {
    Invoke-RadioPress $rbTime; $dtpUntil.Value = $pickedUntil; Invoke-RadioPress $rbInfinite; $script:repeatNow = $clockLater; Invoke-RadioPress $rbTime }) '시간 지정 | 12-23 16:40:12 | True'
# (2) 이미 켜져 있는데 다시 누르거나, 다른 방식으로 나갈 때는 맞춰 둔 시각 그대로
Assert-Case '③ (2) 이미 시간 지정인데 다시 누름: 맞춰 둔 시각 그대로' (Invoke-RepeatRow {
    Invoke-RadioPress $rbTime; $dtpUntil.Value = $pickedUntil; $script:repeatNow = $clockLater; Invoke-RadioPress $rbTime }) '시간 지정 | 12-23 23:30:00 | True'
Assert-Case '③ (2) 시간 지정 → 무한: 시각 그대로' (Invoke-RepeatRow {
    Invoke-RadioPress $rbTime; $dtpUntil.Value = $pickedUntil; $script:repeatNow = $clockLater; Invoke-RadioPress $rbInfinite }) '무한 반복 | 12-23 23:30:00 | True'
Assert-Case '③ (2) 시간 지정 → 횟수: 시각 그대로' (Invoke-RepeatRow {
    Invoke-RadioPress $rbTime; $dtpUntil.Value = $pickedUntil; $script:repeatNow = $clockLater; Invoke-RadioPress $rbCount }) '횟수 지정 | 12-23 23:30:00 | True'
Assert-Case '③ (2) 시간 지정 → 커스텀: 시각 그대로 (칸은 잠김)' (Invoke-RepeatRow {
    Invoke-RadioPress $rbTime; $dtpUntil.Value = $pickedUntil; $script:repeatNow = $clockLater; Invoke-RadioPress $rbCustomRepeat }) '커스텀 반복 | 12-23 23:30:00 | False'
# (3) 창을 열 때의 복원 - 창 준비가 끝나기 전(uiReady 거짓)에 제품의 복원 문장을 그대로 실행
$savedTimeConfig = [pscustomobject]@{ repeat = [pscustomobject]@{ mode = 'time'; untilTime = '23:30' } }
$pastTimeConfig = [pscustomobject]@{ repeat = [pscustomobject]@{ mode = 'time'; untilTime = '07:00' } }
Assert-Case '③ (3) 창을 열 때 되살아난 시간 지정: 저장된 시각 그대로' (Invoke-RepeatRow {
    $script:uiReady = $false; $cfg = $savedTimeConfig; . $restoreBlock }) '시간 지정 | 12-23 23:30:00 | True'
Assert-Case '③ (3) 그 뒤 창이 준비되고 시간 지정을 다시 눌러도 그대로' (Invoke-RepeatRow {
    $script:uiReady = $false; $cfg = $savedTimeConfig; . $restoreBlock; $script:uiReady = $true; Invoke-RadioPress $rbTime }) '시간 지정 | 12-23 23:30:00 | True'
Assert-Case '③ (3) 저장된 시각이 이미 지나 무한으로 열린 뒤 시간 지정을 고르면 지금 시각' (Invoke-RepeatRow {
    $script:uiReady = $false; $cfg = $pastTimeConfig; . $restoreBlock; if (-not $rbInfinite.Checked) { throw '무한으로 열리지 않음' }
    $script:uiReady = $true; Invoke-RadioPress $rbTime }) '시간 지정 | 12-23 14:05:37 | True'
# (4) 콘텐츠 전환 - 커스텀을 못 쓰는 콘텐츠(사냥터 · 생활 가공)로 갔다가 돌아와도 시간 지정과 그 시각은 그대로
Assert-Case '③ (4) 시간 지정에서 콘텐츠 전환 왕복: 방식 · 시각 그대로' (Invoke-RepeatRow {
    Invoke-RadioPress $rbTime; $dtpUntil.Value = $pickedUntil; $script:repeatNow = $clockLater
    $supportsCustom = $false; . $switchBlock; $supportsCustom = $true; . $switchBlock }) '시간 지정 | 12-23 23:30:00 | True'
Assert-Case '③ (4) 커스텀에서 콘텐츠 전환 왕복: 커스텀 없는 콘텐츠에서는 무한 · 돌아오면 커스텀 · 시각 그대로' (Invoke-RepeatRow {
    Invoke-RadioPress $rbCustomRepeat; $script:repeatNow = $clockLater
    $supportsCustom = $false; . $switchBlock; if (-not $rbInfinite.Checked) { throw '커스텀 없는 콘텐츠인데 무한으로 바뀌지 않음' }
    $supportsCustom = $true; . $switchBlock }) '커스텀 반복 | 12-20 07:00:00 | False'
# 커스텀을 고른 의도(customEnabledWish)는 콘텐츠를 옮겨도 남습니다 - 커스텀을 못 쓰는 콘텐츠에서 시간 지정을 골라도 돌아오면 커스텀이 되살아납니다(이 기능 전부터의 규칙)
Assert-Case '③ (4) 커스텀 → 커스텀 없는 콘텐츠에서 시간 지정을 고르고 돌아옴: 커스텀으로 돌아오고 채운 시각은 그대로' (Invoke-RepeatRow {
    Invoke-RadioPress $rbCustomRepeat; $supportsCustom = $false; . $switchBlock; Invoke-RadioPress $rbTime; $script:repeatNow = $clockLater
    $supportsCustom = $true; . $switchBlock }) '커스텀 반복 | 12-23 14:05:37 | False'

# (3) · (4) · (5) 의 전제 - 소스에서 개수 · 자리 · 차례로 고정합니다 (AST 노드라 주석에 남은 글자는 세지 않음)
$timeHandlers = @($repeatStatements | Where-Object { $_.Extent.Text.StartsWith('$rbTime.Add_') })
Assert-Case '③ 배선: 시간 지정 라디오의 처리기는 CheckedChanged 하나' ('{0}/{1}' -f $timeHandlers.Count, @($timeHandlers | Where-Object { $_.Extent.Text.StartsWith('$rbTime.Add_CheckedChanged(') }).Count) '1/1'
$timeChecks = @(Get-SourceNodes $guiAst { param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$rbTime.Checked') })
Assert-Case '③ 배선: 프로그램이 시간 지정을 켜는 자리는 복원 한 곳' (@($timeChecks | ForEach-Object { '{0}:{1}' -f (Get-OwnerFunctionName $_), $_.Right.Extent.Text }) -join ' , ') 'Load-SettingsToUi:$true'
$untilWrites = @(Get-SourceNodes $guiAst { param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$dtpUntil.Value') })
Assert-Case '③ (4) 배선: 시각 칸에 값을 넣는 자리는 둘 - 고를 때의 처리기 · 창을 열 때의 복원 (대분류 · 콘텐츠 전환에는 없음)' (@($untilWrites | ForEach-Object {
      $writeAt = $_.Extent.StartOffset
      $inHandler = @($timeHandlers | Where-Object { ($_.Extent.StartOffset -lt $writeAt) -and ($writeAt -lt $_.Extent.EndOffset) }).Count -eq 1
      if ($inHandler) { '처리기' } else { '함수 ' + (Get-OwnerFunctionName $_) } }) -join ' , ') '처리기 , 함수 Load-SettingsToUi'
$readyAssigns = @(Get-SourceNodes $guiAst { param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$script:uiReady') })
$loadCalls = @(Get-SourceNodes $guiAst { param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Load-SettingsToUi') })
$startOrder = @(@($readyAssigns | ForEach-Object { [pscustomobject]@{ At = $_.Extent.StartOffset; What = '준비=' + $_.Right.Extent.Text } }) +
  @($loadCalls | ForEach-Object { [pscustomobject]@{ At = $_.Extent.StartOffset; What = '복원' + (Get-OwnerFunctionName $_) } }) | Sort-Object At | ForEach-Object { $_.What })
Assert-Case '③ 배선: 창을 열 때의 차례 - 준비 거짓 → 복원 → 준비 참 (각각 한 곳)' ($startOrder -join ' → ') '준비=$false → 복원 → 준비=$true'
$groupLocks = @(Get-SourceNodes $guiAst { param($node) ($node -is [System.Management.Automation.Language.AssignmentStatementAst]) -and ($node.Left.Extent.Text -eq '$grpRepeat.Enabled') })
Assert-Case '③ (5) 배선: 반복 묶음은 실행 중에 잠김' (@($groupLocks | ForEach-Object { '{0}:{1}' -f (Get-OwnerFunctionName $_), $_.Right.Extent.Text }) -join ' , ') 'Set-UiRunning:-not $IsRunning'
# 잠그는 함수만 보면 아무도 부르지 않게 되어도 통과하므로, 시작할 때 첫 워커를 띄우기 전에 부르는지도 봅니다
$startFunctionAst = @(Get-SourceNodes $guiAst { param($node) ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) -and ($node.Name -eq 'Invoke-StartAutomation') })[0]
$lockCalls = @(Get-SourceNodes $guiAst { param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.Extent.Text -eq 'Set-UiRunning $true') })
$firstWorkerCalls = @(Get-SourceNodes $startFunctionAst { param($node) ($node -is [System.Management.Automation.Language.CommandAst]) -and ($node.GetCommandName() -eq 'Start-NextCycle') })
Assert-Case '③ (5) 배선: 시작하면 첫 워커를 띄우기 전에 잠금 (부르는 자리 한 곳)' ('{0} · 잠근 뒤에 띄움 {1}/{2}' -f (@($lockCalls | ForEach-Object { Get-OwnerFunctionName $_ }) -join ' , '),
    @($firstWorkerCalls | Where-Object { ($lockCalls.Count -eq 1) -and ($_.Extent.StartOffset -gt $lockCalls[0].Extent.EndOffset) }).Count, $firstWorkerCalls.Count) 'Invoke-StartAutomation · 잠근 뒤에 띄움 2/2'

exit $fails
