# 원격 접속이 끊겨 본체 화면으로 넘어온 판에서 게임 창 크기를 다시 맞추기 (2026-12-27 신설 - '원격 끊김' 설계의 시험)
#
# 관측: 원격과 본체의 화면 배율이 다르면 넘어오는 순간 Windows 가 게임 창 크기를 바꿉니다. 창은 판을 시작할 때만 맞추고 판 도중에는 안 맞춰, 넘어온 그 판이 멈춘 일이 일곱 번 있었습니다. 바뀐 창으로 이어진 뒤의 판에서 탈이 난 것까지 열 번입니다(2026-10-01 ~ 12-07).
#
# 창 · 작업 영역 · 시계 · 손은 가짜 세계(sim_cover_world.ps1)이고, 창을 맞추는 함수와 읽는 입구 · 기다리기 · 올리기는 소스를 그대로 돌립니다.
# 기대값: '가' 는 설계 때 옛 코드를 돌려 얻은 표와 저장 로그의 줄, '나' 부터는 설계의 표에서 옮겨 적었습니다 (게임을 앞으로 올리는 행만 진짜 함수가 걸리는 0.51초를 더함).
#   가 창을 맞추는 함수 · 판 시작의 두 줄 / 나 접속 이름이 바뀐 것을 앎 / 다 살펴보다 맞추기 / 라 색 읽기 / 마 넘어왔나 · 창 모양 · 손을 엮은 72꼴 / 바 미뤄 둔 일 / 사 배선
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'source_test_helpers.ps1')
$workerPath = Join-Path (Split-Path -Parent $PSScriptRoot) 'mabinogi_run_once.ps1'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
. (Join-Path $PSScriptRoot 'sim_cover_world.ps1')
$fails = 0
function Check-Equal {
  param([string]$Name, $Actual, $Expected)
  if ("$Actual" -ceq "$Expected") { "OK   $Name" }
  else { "FAIL $Name : 실제 [$Actual] 기대 [$Expected]"; $script:fails++ }
}
$workerAst = [System.Management.Automation.Language.Parser]::ParseFile($workerPath, [ref]$null, [ref]$null)
foreach ($text in Import-WorkerFunctions @('Invoke-GameWindowFit')) { . ([scriptblock]::Create($text)) }

# ── 창 · 작업 영역 ──
function Set-GameWindow {
  # '1908x1015@(19,0)' 꼴로 적은 자리에 게임 창을 둠
  param([string]$Place)
  if ($Place -notmatch '^(\d+)x(\d+)@\((-?\d+),(-?\d+)\)$') { throw "모르는 창 자리: $Place" }
  $rect = New-Object HoneyNogiInput+RECT
  $rect.Left = [int]$Matches[3]; $rect.Top = [int]$Matches[4]; $rect.Right = $rect.Left + [int]$Matches[1]; $rect.Bottom = $rect.Top + [int]$Matches[2]
  [HoneyNogiInput]::Window = $rect
}
function Set-WorkArea {
  # '1920x1008' = 작업 표시줄을 뺀 화면. '0,48 1920x1032' 처럼 시작하는 자리도 적을 수 있음
  param([string]$Area)
  if ($Area -notmatch '^(?:(-?\d+),(-?\d+) )?(\d+)x(\d+)$') { throw "모르는 작업 영역: $Area" }
  $rect = New-Object HoneyNogiInput+RECT
  $rect.Left = [int]$Matches[1]; $rect.Top = [int]$Matches[2]; $rect.Right = $rect.Left + [int]$Matches[3]; $rect.Bottom = $rect.Top + [int]$Matches[4]
  [HoneyNogiInput]::Work = $rect
}
function Get-SentText { return (@([HoneyNogiInput]::Sent) -join ' → ') }

# ── 가. 창을 맞추는 함수 ───────────────────────────────────────────────────
# 부른 결과를 한 줄로: 답 · 보낸 것 · 흐른 시간 · 로그
function Invoke-Fit {
  param([scriptblock]$Do)
  try { $output = @(. $Do) } catch { return "던짐 '$($_.Exception.Message)'" }
  $answer = $(if ($output.Count -eq 1 -and $output[0] -is [bool]) { "$($output[0])" } else { "참 · 거짓 하나가 아님($($output.Count)개)" })
  return ('{0} · [{1}] · {2}초 · {3}' -f $answer, (Get-SentText), (Get-WorldSeconds), (Get-LogText))
}
function Invoke-FitFromNoisyCaller {
  # 이름이 같은 지역 변수를 가진 함수가 부를 때 (Get-NoticeCloseReferencePoint 에 $windowWidth · $windowHeight 가 있음)
  param($Game)
  $windowNormalize = $false; $windowMode = 'fixed'; $windowX = 7; $windowY = 7; $windowWidth = 7; $windowHeight = 7; $referenceWidth = 7; $referenceHeight = 7
  return (Invoke-GameWindowFit -Game $Game)
}
$referenceWidth = 1272; $referenceHeight = 717
$windowNormalize = $true; $windowX = 0; $windowY = 0; $windowWidth = 1908; $windowHeight = 1076   # 설정의 처음 값
$stays = 'False · [] · 0초 · (로그 없음)'
$fitRows = @'
nearest|1920x1008|1908x1015@(19,0)|1788x1008@(19,0)|저장 로그 12-09 · 12-10
nearest|1920x1008|1934x1015@(0,0)|1788x1008@(0,0)|납작한 창(셈)
nearest|1920x1008|1908x1076@(100,50)|1788x1008@(100,0)|원격 화면이 더 큼
nearest|1920x1008|1272x717@(100,50)||안 바뀐 창
nearest|1920x1008|1276x719@(100,50)||어긋남이 4 안
nearest|1920x1008|1788x1008@(19,0)||이미 맞춘 창
nearest|1920x1008|1192x672@(100,50)|1272x717@(100,50)|100% 원격으로 다시 이은 창(셈)
nearest|1920x1032|1908x1039@(0,0)|1831x1032@(0,0)|본체 100%(셈)
nearest|1920x1032|848x478@(100,50)|1272x717@(100,50)|12-04 창
nearest|1920x1032|852x480@(100,50)|1272x717@(100,50)|12-02 창
nearest|1920x1032|1276x719@(100,50)||10-08 창
nearest|1920x1032|1270x702@(100,50)|1272x717@(100,50)|10-15 22:52 창
nearest|1920x1032|1272x717@(-11,2)|1272x717@(0,2)|저장 로그
nearest|1920x1032|1272x717@(800,500)|1272x717@(648,315)|화면 밖으로 나감
nearest|1024x728|1038x717@(-7,10)|1024x577@(0,10)|저장 로그 09-16
nearest|1024x728|852x480@(100,50)|1024x577@(0,50)|12-03 아침 창
nearest|2560x1392|1243x702@(1326,706)|1272x717@(1288,675)|저장 로그
nearest|2560x1392|1908x1015@(19,0)|1908x1076@(19,0)|원격으로 돌아온 납작한 창
nearest|1920x1032|1272x721@(100,50)||높이가 4 어긋남
nearest|1920x1032|1272x722@(100,50)|1272x717@(100,50)|높이가 5 어긋남
nearest|1920x1032|1268x717@(100,50)||너비가 4 어긋남
nearest|1920x1032|1267x717@(100,50)|1272x717@(100,50)|너비가 5 어긋남
nearest|0,48 1920x1032|1272x717@(100,10)|1272x717@(100,48)|작업 표시줄이 위에 있음
nearest|48,0 1872x1080|1272x717@(10,100)|1272x717@(48,100)|작업 표시줄이 왼쪽에 있음
nearest|48,30 1872x1050|1272x717@(800,500)|1272x717@(648,363)|왼쪽과 위에 작업 표시줄 · 오른쪽 아래로 나감
recommended|1920x1008|1908x1015@(19,0)|1272x717@(19,0)|납작한 창
recommended|1920x1032|848x478@(100,50)|1272x717@(100,50)|작아진 창
recommended|1920x1032|1276x719@(100,50)||어긋남이 4 안
recommended|1920x1032|1277x717@(100,50)|1272x717@(100,50)|너비만 5 어긋남
recommended|1920x1032|1272x721@(100,50)||높이가 4 어긋남
recommended|1920x1032|1272x722@(100,50)|1272x717@(100,50)|높이만 5 어긋남
recommended|2560x1392|1272x717@(100,50)|1908x1076@(100,50)|큰 화면
recommended|2099x1392|1908x1076@(0,0)|1272x717@(0,0)|너비 경계 바로 아래
recommended|2100x1149|1908x1076@(0,0)|1272x717@(0,0)|높이 경계 바로 아래
recommended|2100x1150|1272x717@(0,0)|1908x1076@(0,0)|경계
recommended|1920x1032|1272x717@(800,500)|1272x717@(648,315)|화면 밖으로 나감
recommended|2560x1392|1272x717@(1288,675)|1908x1076@(652,316)|커지며 밖으로 나감
recommended|0,48 1920x1032|1272x717@(100,10)|1272x717@(100,48)|작업 표시줄이 위에 있음
recommended|1024x728|852x480@(100,50)|1272x717@(0,11)|화면이 창보다 좁음
fixed|1920x1008|1908x1015@(0,0)|1908x1076@(0,0)|화면보다 커서 늘 다시 옮김
fixed|1920x1032|1908x1076@(0,0)||설정과 같음
fixed|1920x1032|1272x717@(100,50)|1908x1076@(0,0)|설정과 다름
'@
foreach ($row in ($fitRows -split "`r?`n" | Where-Object { $_ })) {
  $windowMode, $area, $before, $after, $note = $row.Split('|')
  $name = "가 $windowMode · 화면 $area · $before ($note)"
  $moves = $(if ($after) { "True · [창맞춤 $($after.Replace('(', '').Replace(')', ''))] · 0.8초 · [준비] 게임 창 정렬($windowMode): $before -> $after" } else { $stays })
  Reset-World; Set-WorkArea $area; Set-GameWindow $before
  Check-Equal "${name}: 맞출 것이 있나 묻기만" (Invoke-Fit { Invoke-GameWindowFit -Game $fakeGame -CheckOnly }) $stays.Replace('False', [string][bool]$after)
  Check-Equal "${name}: 맞춤" (Invoke-Fit { Invoke-GameWindowFit -Game $fakeGame }) $moves
  Reset-World; Set-WorkArea $area; Set-GameWindow $before
  Check-Equal "${name}: 이름이 같은 변수를 가진 함수가 불러도" (Invoke-Fit { Invoke-FitFromNoisyCaller -Game $fakeGame }) $moves
}

# 설정에 적은 자리와 크기를 정말 쓰는지 (처음 값의 자리는 0,0 이라 안 쓰여도 안 드러남)
$windowMode = 'fixed'; $windowX = 10; $windowY = 20; $windowWidth = 1272; $windowHeight = 717
Reset-World; Set-WorkArea '1920x1032'; Set-GameWindow '1908x1076@(0,0)'
Check-Equal '가 fixed · 설정 1272x717@(10,20): 그 자리와 크기로' (Invoke-Fit { Invoke-GameWindowFit -Game $fakeGame }) 'True · [창맞춤 1272x717@10,20] · 0.8초 · [준비] 게임 창 정렬(fixed): 1908x1076@(0,0) -> 1272x717@(10,20)'
Reset-World; Set-WorkArea '1920x1032'; Set-GameWindow '1272x717@(10,21)'
Check-Equal '가 fixed · 크기는 같고 자리만 1 어긋남: 옮김' (Invoke-Fit { Invoke-GameWindowFit -Game $fakeGame }) 'True · [창맞춤 1272x717@10,20] · 0.8초 · [준비] 게임 창 정렬(fixed): 1272x717@(10,21) -> 1272x717@(10,20)'
Reset-World; Set-WorkArea '1920x1032'; Set-GameWindow '1273x717@(10,20)'
Check-Equal '가 fixed · 너비만 1 어긋남: 옮김 (4 안을 봐주지 않음)' (Invoke-Fit { Invoke-GameWindowFit -Game $fakeGame }) 'True · [창맞춤 1272x717@10,20] · 0.8초 · [준비] 게임 창 정렬(fixed): 1273x717@(10,20) -> 1272x717@(10,20)'
Reset-World; Set-WorkArea '1920x1032'; Set-GameWindow '1272x718@(10,20)'
Check-Equal '가 fixed · 높이만 1 어긋남: 옮김 (4 안을 봐주지 않음)' (Invoke-Fit { Invoke-GameWindowFit -Game $fakeGame }) 'True · [창맞춤 1272x717@10,20] · 0.8초 · [준비] 게임 창 정렬(fixed): 1272x718@(10,20) -> 1272x717@(10,20)'
$windowX = 0; $windowY = 0; $windowWidth = 1908; $windowHeight = 1076

# 못 재는 때 · 꺼 둔 때
$windowMode = 'nearest'
foreach ($how in '묻기만', '맞춤') {
  $call = $(if ($how -eq '맞춤') { { Invoke-GameWindowFit -Game $fakeGame } } else { { Invoke-GameWindowFit -Game $fakeGame -CheckOnly } })
  Reset-World; Set-WorkArea '1920x1008'; Set-GameWindow '1908x1015@(19,0)'
  [HoneyNogiInput]::WindowReadable = $false
  Check-Equal "가 창 좌표를 못 읽음 · ${how}: 안 옮기고 오류도 안 냄" (Invoke-Fit $call) $stays
  Reset-World; Set-WorkArea '1920x1008'; Set-GameWindow '1908x1015@(19,0)'
  $windowNormalize = $false
  Check-Equal "가 설정에서 창 맞춤을 꺼 둠 · ${how}: 어긋나 있어도 안 옮김" (Invoke-Fit $call) $stays
  $windowNormalize = $true
}
Reset-World; Set-WorkArea '1920x1008'; Set-GameWindow '1908x1015@(19,0)'
[HoneyNogiInput]::WorkReadable = $false
Check-Equal '가 작업 영역을 못 읽음: 화면 전체(1920x1080)로 대신함' (Invoke-Fit { Invoke-GameWindowFit -Game $fakeGame }) 'True · [창맞춤 1908x1076@12,0] · 0.8초 · [준비] 게임 창 정렬(nearest): 1908x1015@(19,0) -> 1908x1076@(12,0)'
Reset-World; Set-WorkArea '1920x1008'; Set-GameWindow '1908x1015@(19,0)'
[HoneyNogiInput]::WorkReadable = $false; [HoneyNogiInput]::ScreenWidth = 1366; [HoneyNogiInput]::ScreenHeight = 768
Check-Equal '가 작업 영역을 못 읽음 · 낮은 화면(1366x768): 화면 높이에 맞춰 줄임' (Invoke-Fit { Invoke-GameWindowFit -Game $fakeGame }) 'True · [창맞춤 1362x768@4,0] · 0.8초 · [준비] 게임 창 정렬(nearest): 1908x1015@(19,0) -> 1362x768@(4,0)'

# ── 판 시작의 두 줄 (워커 본문) ──
# 접속 이름을 창 맞춤보다 먼저 적습니다. 맞춘 뒤 0.8초를 쉬는데, 나중에 적으면 그 사이 본체로 넘어간 것을 '이미 본 것' 으로 적어 놓칩니다
$fitCall = '[void](Invoke-GameWindowFit -Game $game)'
$fitCalls = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.PipelineAst] -and $node.Extent.Text -ceq $fitCall }, $true))
Check-Equal '판 시작: 워커 본문이 창을 맞추는 곳은 하나' $fitCalls.Count 1
if ($fitCalls.Count -ne 1) { exit [Math]::Max($fails, 1) }
$startLines = @($fitCalls[0].Parent.Statements)
$at = $startLines.IndexOf($fitCalls[0])
function Get-StartLineName {
  param($Statement)
  $line = $Statement.Extent.Text
  if ($line.Contains('HONEYNOGI_FIRST_RUN')) { return '게임을 앞으로' }
  if ($line.StartsWith('$script:windowStationName = ')) { return '접속 이름 적기' }
  if ($line -ceq $fitCall) { return '창 맞추기' }
  if ($line.Contains('[준비] 게임 창 정보: ')) { return '창 정보 한 줄' }
  return "모르는 문장($($line.Substring(0, [Math]::Min(40, $line.Length))))"
}
Check-Equal '판 시작: 게임을 앞으로 올린 뒤 접속 이름을 적고, 창을 맞추고, 창 정보를 남김' (@(($at - 2)..($at + 1) | ForEach-Object { Get-StartLineName $startLines[$_] }) -join ' → ') '게임을 앞으로 → 접속 이름 적기 → 창 맞추기 → 창 정보 한 줄'
$startBlock = [scriptblock]::Create((@($startLines[($at - 1)..$at] | ForEach-Object { $_.Extent.Text }) -join "`n"))
$game = $fakeGame
$script:nowStation = ''
function Get-SessionStationName { [HoneyNogiInput]::Sent.Add('이름 물음'); return $script:nowStation }
function Invoke-StartLines {
  param($Station, [string]$Before)
  Reset-World; Set-WorkArea '1920x1008'; Set-GameWindow $Before
  $script:nowStation = $Station; $script:windowStationName = 'POISON'
  Add-WorldEvent -At 0.4 -Do { $script:nowStation = 'console' }   # 맞춘 뒤 쉬는 0.8초 사이에 본체로 넘어감
  try { $output = @(. $startBlock) } catch { return "던짐 '$($_.Exception.Message)'" }
  $kept = $(if ($null -eq $script:windowStationName) { '없음' } else { "'$($script:windowStationName)'" })
  return ('{0} · 적어 둔 이름 {1} · 내보낸 값 {2}개' -f (Get-SentText), $kept, $output.Count)
}
Check-Equal '판 시작: 이름을 먼저 적고 맞춤 · 쉬는 사이 넘어간 것은 적지 않음' (Invoke-StartLines 'rdp-tcp#0' '1908x1015@(19,0)') "이름 물음 → 창맞춤 1788x1008@19,0 · 적어 둔 이름 'rdp-tcp#0' · 내보낸 값 0개"
Check-Equal '판 시작: 맞출 것이 없어도 이름은 적음' (Invoke-StartLines 'console' '1272x717@(100,50)') "이름 물음 · 적어 둔 이름 'console' · 내보낸 값 0개"
Check-Equal "판 시작: 이름을 못 읽으면 빈 글자 ('꺼 둠' 과 다름)" (Invoke-StartLines $null '1272x717@(100,50)') "이름 물음 · 적어 둔 이름 '' · 내보낸 값 0개"
$windowNormalize = $false
Check-Equal '판 시작: 창 맞춤을 꺼 두면 이름도 안 묻고 없음으로 둠' (Invoke-StartLines 'rdp-tcp#0' '1908x1015@(19,0)') ' · 적어 둔 이름 없음 · 내보낸 값 0개'
$windowNormalize = $true

# ══ 판 도중에 본체 화면으로 넘어옴 ═══════════════════════════════════════════
# 읽는 입구(글자 Get-GameRegionCapture · 색 Get-GamePixel)와 그 안에서 부르는 것을 모두 소스 그대로 돌립니다. 그림을 뜨는 줄만 바꿔, 언제 · 어느 창에서 · 화면의 어느 칸을 찍은 그림인지를 남깁니다.
# 게임을 앞으로 올리기도 진짜 함수라 한 번에 1.16초가 흐릅니다 (앞으로 0.51초 · 쉼 0.65초)
Add-Type -AssemblyName System.Drawing
$copyPattern = '\$(\w+)\.CopyFromScreen\(([^,()]+), ([^,()]+), 0, 0, ([^,()]+)\)'   # 어느 그림에 · 화면의 왼쪽 · 위 · 크기
$handoverFunctions = @('Get-GameWindowPlaceText', 'Invoke-WindowFitAfterHandover')
$missingFunctions = @($handoverFunctions | Where-Object { try { [void](Get-WorkerFunctionText $_); $false } catch { $true } })
Check-Equal '준비: 넘어온 뒤 창을 살펴보는 함수가 소스에 있음' ($missingFunctions -join ', ') ''
$copyLines = 0; $copyLeft = 0
foreach ($text in Import-WorkerFunctions -Names ($coverWorldFunctions + @('Focus-Game', 'Invoke-AutoRefocus', 'Get-GameRegionCapture', 'Get-GamePixel', 'Get-ScaledScreenPoint', 'Register-CaptureFailure', 'Register-CaptureSuccess') +
    @($handoverFunctions | Where-Object { $missingFunctions -notcontains $_ }))) {
  $copyLines += [regex]::Matches($text, $copyPattern).Count
  $text = [regex]::Replace($text, $copyPattern, 'Copy-WorldScreen $$$1 ($2) ($3) ($4)')   # 소스가 넘기는 자리와 크기를 그대로 받음
  $copyLeft += [regex]::Matches($text, 'CopyFromScreen\(').Count
  . ([scriptblock]::Create($text))
}
. $wrapFocus
Check-Equal '준비: 가짜 시계 2 (기다리기 · 살펴보기) · 멈춤 3' "$($script:swappedClocks) · $($script:swappedExits)" '2 · 3'
Check-Equal '준비: 그림을 뜨는 줄 2 를 바꿈 · 진짜 화면을 읽는 줄 0' "$copyLines · $copyLeft" '2 · 0'
if ($copyLines -ne 2 -or $copyLeft -ne 0) { exit [Math]::Max($fails, 1) }   # 남은 채로 이어 가면 이 PC 의 진짜 화면을 읽습니다
function Test-BlankCapture { param($Bitmap) return $false }
function Test-DesktopRenderingAlive { return $true }
function Get-SessionStationName { return $script:nowStation }
function Get-CaptureFailInfo { param([string]$GameWindowIssue) return @{ Cause = 'copyFailed'; Message = "모의 실패($GameWindowIssue)" } }
function Get-CaptureRecoveryMessage { param([string]$FailCause) return '모의 복구' }

# ── 나. 접속 이름이 바뀐 것을 앎 (화면이 찍힐 때마다) ───────────────────────────
# 앞 이름 = 창을 맞출 때 적어 둔 이름 · 안내가 기억하는 이름은 따로 (새 판 앞에서 이미 바뀌었을 수 있음). - 는 없음(창 맞춤을 끔), (빈) 은 못 읽음
$seenOnConsole = '[안내] 본체 화면 전환이 감지됐습니다 (캡처 중단 없음). 감지를 계속합니다.'
$seenOnRemote = '[안내] RDP 재접속이 감지됐습니다 (캡처 중단 없음). 감지를 계속합니다.'
$nameRows = @'
-|rdp-tcp#0|console|끊김|꺼짐|꺼짐|-|모의 복구|창 맞춤을 꺼 둠
rdp-tcp#0|rdp-tcp#0|console|끊김|꺼짐|켜짐|console|모의 복구|끊겼다 본체로
rdp-tcp#0|rdp-tcp#0|console|이어짐|꺼짐|켜짐|console|본체 안내|끊김 없이 본체로
rdp-tcp#0|rdp-tcp#0|Console|끊김|꺼짐|켜짐|Console|모의 복구|이름의 첫 글자가 큼
(빈)|(빈)|console|끊김|꺼짐|켜짐|console|모의 복구|끊긴 채 판을 시작함
(빈)|(빈)|console|이어짐|꺼짐|켜짐|console||판을 시작할 때 이름을 못 읽음 · 본체
(빈)|(빈)|rdp-tcp#0|이어짐|꺼짐|꺼짐|rdp-tcp#0||판을 시작할 때 이름을 못 읽음 · 원격
rdp-tcp#0|rdp-tcp#0|rdp-tcp#3|끊김|꺼짐|꺼짐|rdp-tcp#3|모의 복구|다른 원격으로
console|console|rdp-tcp#1|끊김|꺼짐|꺼짐|rdp-tcp#1|모의 복구|원격으로 다시 이음
console|console|rdp-tcp#1|끊김|켜짐|꺼짐|rdp-tcp#1|모의 복구|맞출 일이 남은 채 원격으로
console|console|rdp-tcp#1|이어짐|켜짐|꺼짐|rdp-tcp#1|원격 안내|맞출 일이 남은 채 끊김 없이 원격으로
console|console|console|이어짐|꺼짐|꺼짐|console||본체 그대로
console|console|console|이어짐|켜짐|켜짐|console||맞출 일이 남은 채 본체 그대로
rdp-tcp#0|rdp-tcp#0|-|이어짐|꺼짐|꺼짐|rdp-tcp#0||이번에 이름을 못 읽음
rdp-tcp#0|rdp-tcp#0|(빈)|이어짐|꺼짐|꺼짐|rdp-tcp#0||이번 이름이 빈 글자
rdp-tcp#0|console|console|이어짐|꺼짐|켜짐|console||새 판 앞에서 넘어온 것을 안내가 이미 앎
'@
function ConvertFrom-NameMark { param([string]$Mark) if ($Mark -eq '-') { return $null }; if ($Mark -eq '(빈)') { return '' }; return $Mark }
function ConvertTo-NameMark { param($Name) if ($null -eq $Name) { return '-' }; if ($Name -eq '') { return '(빈)' }; return "$Name" }
foreach ($row in ($nameRows -split "`r?`n" | Where-Object { $_ })) {
  $last, $noticed, $now, $how, $flagBefore, $flagAfter, $lastAfter, $log, $note = $row.Split('|')
  Reset-World
  $script:windowStationName = ConvertFrom-NameMark $last; $script:lastGoodStationName = ConvertFrom-NameMark $noticed; $script:nowStation = ConvertFrom-NameMark $now
  $script:windowFitPending = ($flagBefore -eq '켜짐')
  if ($how -eq '끊김') { $script:screenCaptureFailing = $true; $script:captureFailingSince = Get-Date }
  Register-CaptureSuccess
  Check-Equal "나 $last → $now · $how · 맞출 일 $flagBefore ($note)" ('맞출 일 {0} · 적어 둔 이름 {1} · 안내의 이름 {2} · {3}' -f $(if ($script:windowFitPending) { '켜짐' } else { '꺼짐' }), (ConvertTo-NameMark $script:windowStationName),
    (ConvertTo-NameMark $script:lastGoodStationName), ($script:worldLogs -join ' ⏎ ')) ('맞출 일 {0} · 적어 둔 이름 {1} · 안내의 이름 {2} · {3}' -f $flagAfter, $lastAfter, $(if ($now -in '-', '(빈)') { $noticed } else { $now }),
    $log.Replace('본체 안내', $seenOnConsole).Replace('원격 안내', $seenOnRemote))
}

# ── 넘어오는 장면 ──
function Get-WindowPlace { $rect = [HoneyNogiInput]::Window; return ('{0}x{1}@({2},{3})' -f ($rect.Right - $rect.Left), ($rect.Bottom - $rect.Top), $rect.Left, $rect.Top) }
function Copy-WorldScreen {
  # 그림을 뜨는 줄 대신: 화면이 안 찍히는 중이면 0.03초 뒤 던지고, 찍히면 때와 창 자리 · 찍은 칸을 적은 뒤 몇 번째인지를 빨강으로 남깁니다(0.06초). 부른 함수가 만든 그림도 모아 두었다가 치웠는지 봅니다
  param($Graphics, [int]$Left, [int]$Top, $Size)
  Sync-World
  foreach ($name in 'sourceCapture', 'scaledCapture', 'bitmap') {
    $made = Get-Variable -Name $name -ValueOnly -ErrorAction SilentlyContinue
    if ($made -is [System.Drawing.Bitmap]) { $script:pictures += $made }
  }
  if ($script:screenDark) { Start-Sleep -Milliseconds 30; throw '모의: 화면이 안 찍힘' }
  $script:shots += @{ At = (Get-WorldSeconds); Place = (Get-WindowPlace); Crop = ('{0},{1} {2}x{3}' -f $Left, $Top, $Size.Width, $Size.Height) }
  $Graphics.Clear([System.Drawing.Color]::FromArgb(255, $script:shots.Count, 0, 40))
  Start-Sleep -Milliseconds 60
}
function Get-CropIn {
  # 기준 1272x717 의 한 칸을 그 창('1788x1008@(19,0)')에 옮긴 것: '왼쪽,위 너비x높이'. 찍은 칸이 옛 창의 것인지 견주는 데 씀 (아래 몇 행은 손으로 셈한 숫자와도 견줌)
  param([string]$Place, [int]$X, [int]$Y, [int]$Width, [int]$Height)
  $w, $h, $left, $top = @([regex]::Matches($Place, '-?\d+') | ForEach-Object { [int]$_.Value })
  return ('{0},{1} {2}x{3}' -f ($left + [Math]::Round($X * $w / 1272)), ($top + [Math]::Round($Y * $h / 717)), [Math]::Round($Width * $w / 1272), [Math]::Round($Height * $h / 717))
}
function Get-Marks { return @{ Fail = $script:captureFailSerial; Loss = $script:captureLossSerial; Yield = [double]$script:userYieldTotalMs; Touch = [double]$script:userTouchTotalMs; Fit = [double]$script:windowFitTotalMs } }
function Get-LedgerSince { param($Marks) return ('{0} · {1} · {2}' -f (Format-Seconds ($script:userYieldTotalMs - $Marks.Yield)), (Format-Seconds ($script:userTouchTotalMs - $Marks.Touch)), (Format-Seconds ($script:windowFitTotalMs - $Marks.Fit))) }
function Get-FitText {
  # 창을 옮긴 때와 자리: '7.29초 1788x1008@19,0 → …'
  $places = @([HoneyNogiInput]::Sent | Where-Object { $_ -like '창맞춤 *' } | ForEach-Object { $_.Substring(4) })
  return (@(for ($index = 0; $index -lt $places.Count; $index++) { '{0}초 {1}' -f [Math]::Round(([HoneyNogiInput]::MovedAt[$index] - $script:worldStart) / 1000.0, 2), $places[$index] }) -join ' → ')
}
function Get-WatchLines { return (@($script:worldLogs | Where-Object { $_.StartsWith('[진단]') }) -join ' ⏎ ') }
$nameLine = [scriptblock]::Create($startLines[$at - 1].Extent.Text)   # 판 시작에 접속 이름을 적는 줄 (소스 그대로)
$script:nowStation = ''; $script:scene = @{}; $script:shots = @(); $script:pictures = @(); $script:screenDark = $false
function Invoke-Handover {
  # 원격에서 돌던 판이 본체로 넘어오는 한 장면. 글자를 되풀이해 읽다가, 본체 화면이 붙은 뒤에 찍은 그림을 처음 돌려받으면 끝냅니다 (Until 초까지는 더 읽음).
  # Plan 에는 바꿀 것만 - 접속 이름 From → To · 화면이 안 찍히는 때 LostAt ~ ConsoleAt(본체 화면이 붙는 때. LostAt 이 없으면 끊김 없이) · 창 Before → After (ChangeAt 에) ·
  # 본체의 작업 영역 Area (AreaAt 에 자리 잡음) · 창을 맞추는 설정 Fit · Mode · 손을 뗀 지 Idle 초
  # 돌려주는 것: 그 그림을 받은 읽기 하나의 앞뒤를 견준 글들. 던졌으면 Threw
  param([hashtable]$Plan = @{}, [scriptblock]$Do = { }, [double]$Until = 0)
  $script:scene = @{ From = 'rdp-tcp#0'; To = 'console'; LostAt = 3.0; ConsoleAt = 6.0; Before = '1272x717@(100,50)'; After = '1908x1015@(19,0)'; ChangeAt = 6.0; Area = '1920x1008'; AreaAt = 6.0; Fit = $true; Mode = 'nearest'; Idle = 61 }
  foreach ($key in $Plan.Keys) { $script:scene[$key] = $Plan[$key] }
  Reset-World -IdleSeconds $script:scene.Idle -Front
  $script:world.CursorAway = $true   # 커서는 게임 밖 - 읽기 앞의 커서 치우기가 손이 멈추기를 기다리지 않게
  [HoneyNogiInput]::WindowLimited = $true
  Set-WorkArea '2560x1392'; Set-GameWindow $script:scene.Before
  $script:windowNormalize = $script:scene.Fit; $script:windowMode = $script:scene.Mode
  $script:shots = @(); $script:pictures = @(); $script:screenDark = $false
  $script:nowStation = $script:scene.From; $script:lastGoodStationName = $script:scene.From
  . $nameLine
  if ($null -ne $script:scene.LostAt) { Add-WorldEvent -At $script:scene.LostAt -Do { $script:screenDark = $true } }
  Add-WorldEvent -At $script:scene.ConsoleAt -Do {
    $script:screenDark = $false; $script:nowStation = $script:scene.To
    Set-WorkArea $(if ($script:scene.AreaAt -gt $script:scene.ConsoleAt) { '1920x1080' } else { $script:scene.Area })   # 작업 표시줄이 아직 자리를 안 잡았으면 화면 전체
  }
  if ($script:scene.AreaAt -gt $script:scene.ConsoleAt) { Add-WorldEvent -At $script:scene.AreaAt -Do { Set-WorkArea $script:scene.Area } }
  Add-WorldEvent -At $script:scene.ChangeAt -Do { Set-GameWindow $script:scene.After }
  . $Do
  $whole = Get-Marks
  $seen = @{ Threw = ''; New = ''; Serial = ''; Ledger = ''; WrongCrop = '' }
  while ($true) {
    $marks = Get-Marks
    $script:clickHoldAfterWait = $false
    try { $picture = Get-GameRegionCapture -Game $fakeGame -ReferenceX 100 -ReferenceY 60 -RegionWidth 40 -RegionHeight 20 -Scale 2 }
    catch { $seen.Threw = "던짐 '$($_.Exception.Message)' · $(Get-WorldSeconds)초"; $picture = $null; break }
    if ($picture) {
      $shot = $script:shots[$picture.Bitmap.GetPixel(40, 20).R - 1]
      $given = '{0},{1} {2}x{3}' -f $picture.CropLeft, $picture.CropTop, $picture.CropWidth, $picture.CropHeight
      if (-not $seen.WrongCrop -and ($shot.Crop -ne $given -or $shot.Crop -ne (Get-CropIn $shot.Place 100 60 40 20))) { $seen.WrongCrop = " · 그 창의 칸이 아님 (찍은 칸 $($shot.Crop) · 돌려준 칸 $given · 창 $($shot.Place))" }
      if (-not $seen.New -and $shot.At -ge $script:scene.ConsoleAt) {
        $seen.New = '{0}초 뒤 {1}' -f [Math]::Round($shot.At - $script:scene.ConsoleAt, 2), $shot.Place
        $seen.Serial = '판독 +{0} · 끊김 +{1} · 물림 {2}' -f ($script:captureFailSerial - $marks.Fail), ($script:captureLossSerial - $marks.Loss), $script:clickHoldAfterWait
        $seen.Ledger = Get-LedgerSince $marks
      }
      if ($seen.New -and (Get-WorldSeconds) -ge $Until) { break }
      $picture.Bitmap.Dispose()
    }
    Start-Sleep -Milliseconds $(if ((Get-WorldSeconds) -lt $script:scene.ConsoleAt) { 400 } else { 200 })
  }
  $left = @($script:pictures | Where-Object { try { [void]$_.GetPixel(0, 0); $true } catch { $false } })   # 치운 그림은 메서드가 던짐
  $seen.Left = $(if ($left.Count -eq 0) { '없음' } elseif ($picture -and $left.Count -eq 1 -and [object]::ReferenceEquals($left[0], $picture.Bitmap)) { '돌려준 것만' } else { "$($left.Count)장" })
  foreach ($one in $left) { $one.Dispose() }
  $seen.WholeSerial = ($script:captureFailSerial - $whole.Fail) - ($script:captureLossSerial - $whole.Loss)   # 화면이 끊긴 것 말고 오른 판독 번호
  $seen.WholeLedger = Get-LedgerSince $whole
  $seen.New += $seen.WrongCrop
  return $seen
}
function Get-TouchText { if ($script:enterSentTouchMs -eq -1) { return '만졌을 수 있음' }; if ($script:enterSentTouchMs -eq 2000) { return '그대로' }; return "모르는 값($($script:enterSentTouchMs))" }

# ── 다. 살펴보다 맞추기 ────────────────────────────────────────────────────
# 본체 화면은 6초에 붙고, 첫 읽기가 6.29초에 그것을 앎. 그때부터 1초는 보기만, 2초까지 살펴본 뒤 0.35초를 쉬고 새로 찍음.
# Fit 창을 옮긴 때와 자리 · New 본체 화면이 붙은 때부터 쓸 그림을 찍기까지와 그때의 창 · Serial 오른 판독 번호(끊김 번호는 늘 0, 올랐으면 물림도 섬) · Ledger 총 · 손댐 · 창 확인 장부(초) ·
# Line [진단] 줄 · Touched '입장하기' 를 누른 뒤 만졌을 수 있다는 표시 · Pending 맞출 일이 남음 · Log 로그 전체
$flatFit = '7.29초 1788x1008@19,0'
$flatNew = '2.64초 뒤 1788x1008@(19,0)'
$flatLine = '처음 1908x1015@(19,0) · 바뀐 때 없음 · 맞춤 1번 · 끝 1788x1008@(19,0) · 2.0초'
$sameLine = '처음 1272x717@(100,50) · 바뀐 때 없음 · 맞춤 0번 · 끝 1272x717@(100,50) · 2.0초'
$flatFitLog = '[준비] 게임 창 정렬(nearest): 1908x1015@(19,0) -> 1788x1008@(19,0)'
$watchLine = '[진단] 본체로 넘어온 뒤 창 확인: '
$hideGame = { $script:world.State = 1; $script:world.Front = $false; [HoneyNogiInput]::Minimized = $true }
$showGame = { $script:world.State = 0; $script:world.Front = $true; [HoneyNogiInput]::Minimized = $false }
$handoverRows = @(
  @{ Note = '1272 창이 넘어오자마자 납작해짐 (실제로 멈춘 꼴)'; Fit = $flatFit; New = $flatNew; Line = $flatLine; Log = "모의 실패() ⏎ 모의 복구 ⏎ $flatFitLog ⏎ $watchLine$flatLine" },
  @{ Note = '1908 창이 납작해짐'; Plan = @{ Before = '1908x1076@(100,50)'; After = '1934x1015@(19,0)' }; Fit = $flatFit; New = $flatNew; Line = $flatLine.Replace('1908x1015', '1934x1015') },
  @{ Note = '창이 0.6초 뒤에 바뀜'; Plan = @{ ChangeAt = 6.6 }; Fit = $flatFit; New = $flatNew; Line = '처음 1272x717@(100,50) · 바뀐 때 0.4초 · 맞춤 1번 · 끝 1788x1008@(19,0) · 2.0초' },
  @{ Note = '창이 1.5초 뒤에 바뀜'; Plan = @{ ChangeAt = 7.5 }; Fit = '7.69초 1788x1008@19,0'; New = '2.84초 뒤 1788x1008@(19,0)'; Ledger = '2.2 · 0 · 2.2'; Line = '처음 1272x717@(100,50) · 바뀐 때 1.4초 · 맞춤 1번 · 끝 1788x1008@(19,0) · 2.2초' },
  @{ Note = '창이 2.5초 뒤에 바뀜 (막지 않는 꼴 - 다음 판 시작이 맞춤)'; Plan = @{ ChangeAt = 8.5 }; New = '2.64초 뒤 1908x1015@(19,0)'; Line = $sameLine },
  @{ Note = '배율이 같아 1272 창이 안 바뀜'; Plan = @{ After = '1272x717@(100,50)' }; New = '2.64초 뒤 1272x717@(100,50)'; Line = $sameLine; Log = "모의 실패() ⏎ 모의 복구 ⏎ $watchLine$sameLine" },
  @{ Note = '배율이 같아 1908 창이 안 바뀜 · 본체 화면이 더 작음'; Plan = @{ Before = '1908x1076@(100,50)'; After = '1908x1076@(100,50)' }; Fit = '7.29초 1788x1008@100,0'; New = '2.64초 뒤 1788x1008@(100,0)'
    Line = '처음 1908x1076@(100,50) · 바뀐 때 없음 · 맞춤 1번 · 끝 1788x1008@(100,0) · 2.0초' },
  @{ Note = '작업 표시줄이 0.8초 늦게 자리 잡음 (한 번만 맞춤)'; Plan = @{ Before = '1908x1076@(100,50)'; After = '1934x1015@(19,0)'; AreaAt = 6.8 }; Fit = $flatFit; New = $flatNew; Line = $flatLine.Replace('1908x1015', '1934x1015') },
  @{ Note = '작업 표시줄이 1.6초 늦게 자리 잡음 (맞춘 뒤에 바뀌어 한 번 더 맞춤)'; Plan = @{ Before = '1908x1076@(100,50)'; After = '1934x1015@(19,0)'; AreaAt = 7.6 }; Fit = '7.29초 1916x1080@4,0 → 8.09초 1788x1008@4,0'; New = '3.24초 뒤 1788x1008@(4,0)'
    Ledger = '2.6 · 0 · 2.6'; Line = '처음 1934x1015@(19,0) · 바뀐 때 없음 · 맞춤 2번 · 끝 1788x1008@(4,0) · 2.6초' },
  @{ Note = '본체가 100% · 창이 848x478 로 작아짐'; Plan = @{ After = '848x478@(19,0)'; Area = '1920x1032' }; Fit = '7.29초 1272x717@19,0'; New = '2.64초 뒤 1272x717@(19,0)'
    Line = '처음 848x478@(19,0) · 바뀐 때 없음 · 맞춤 1번 · 끝 1272x717@(19,0) · 2.0초' },
  @{ Note = '본체가 100% · 창이 1276x719 로 작아짐 (어긋남이 4 안)'; Plan = @{ Before = '1914x1079@(100,50)'; After = '1276x719@(19,0)'; Area = '1920x1032' }; New = '2.64초 뒤 1276x719@(19,0)'
    Line = '처음 1276x719@(19,0) · 바뀐 때 없음 · 맞춤 0번 · 끝 1276x719@(19,0) · 2.0초' },
  @{ Note = '본체 화면이 1024x768 · 창이 852x480'; Plan = @{ Before = '1278x720@(100,50)'; After = '852x480@(19,0)'; Area = '1024x720' }; Fit = '7.29초 1024x577@0,0'; New = '2.64초 뒤 1024x577@(0,0)'
    Line = '처음 852x480@(19,0) · 바뀐 때 없음 · 맞춤 1번 · 끝 1024x577@(0,0) · 2.0초' },
  @{ Note = '권장 크기 모드'; Plan = @{ Mode = 'recommended' }; Fit = '7.29초 1272x717@19,0'; New = '2.64초 뒤 1272x717@(19,0)'; Line = $flatLine.Replace('1788x1008', '1272x717') },
  @{ Note = '고정 모드 · 화면보다 커서 늘 어긋남 (세 번에서 그침)'; Plan = @{ Mode = 'fixed' }; Fit = '7.29초 1908x1076@0,0 → 8.09초 1908x1076@0,0 → 8.89초 1908x1076@0,0'; New = '4.04초 뒤 1908x1015@(0,0)'; Ledger = '3.4 · 0 · 3.4'
    Line = '처음 1908x1015@(19,0) · 바뀐 때 없음 · 맞춤 3번 · 끝 1908x1015@(0,0) · 3.4초' },
  @{ Note = '고정 모드 · 셋째로 맞춘 바로 뒤부터 10초 만짐 (더 할 일이 없으니 손을 안 기다림)'; Plan = @{ Mode = 'fixed' }; Do = { Add-Hands -From 9.2 -To 19.2 }; Fit = '7.29초 1908x1076@0,0 → 8.09초 1908x1076@0,0 → 8.89초 1908x1076@0,0'
    New = '4.04초 뒤 1908x1015@(0,0)'; Ledger = '3.4 · 0 · 3.4'; Touched = $true; Line = '처음 1908x1015@(19,0) · 바뀐 때 없음 · 맞춤 3번 · 끝 1908x1015@(0,0) · 3.4초' },
  # 손
  @{ Note = '넘어온 뒤 4초 동안 만짐 (손을 뗀 뒤 맞춤)'; Do = { Add-Hands -From 5.5 -To 10 }; Fit = '13.29초 1788x1008@19,0'; New = '8.44초 뒤 1788x1008@(19,0)'; Ledger = '7.8 · 6 · 1.8'; Touched = $true; Line = $flatLine.Replace('2.0초', '7.8초')
    Log = "모의 실패() ⏎ 모의 복구 ⏎ [안내] 사용자 입력 감지(키/버튼 입력) - 조작이 끝날 때까지 창 크기 맞추기를 멈추고 기다립니다 ⏎ [안내] 사용자 조작 종료 - 창 크기 맞추기를 다시 진행합니다 (6초 양보) ⏎ $flatFitLog ⏎ $watchLine$($flatLine.Replace('2.0초', '7.8초'))" },
  @{ Note = '원격 창을 닫느라 5초 앞에 만짐 (살펴보는 동안의 손이 아님)'; Do = { Add-Hands -From 0 -To 1.2 }; Fit = $flatFit; New = $flatNew; Line = $flatLine },
  @{ Note = '살펴보기 시작한 뒤에 5초 동안 만짐'; Do = { Add-Hands -From 6.5 -To 11.5 }; Fit = '14.29초 1788x1008@19,0'; New = '9.44초 뒤 1788x1008@(19,0)'; Ledger = '8.8 · 7 · 1.8'; Touched = $true; Line = $flatLine.Replace('2.0초', '8.8초') },
  @{ Note = '작업 표시줄이 1.6초 늦게 자리 잡음 · 두 맞춤 사이에 손을 댐 (남은 맞춤을 그만두지 않고 손을 뗀 뒤에)'; Plan = @{ Before = '1908x1076@(100,50)'; After = '1934x1015@(19,0)'; AreaAt = 7.6 }; Do = { Add-Hands -From 7.5 -To 10 }
    Fit = '7.29초 1916x1080@4,0 → 13.09초 1788x1008@4,0'; New = '8.24초 뒤 1788x1008@(4,0)'; Ledger = '7.6 · 5 · 2.6'; Touched = $true; Line = '처음 1934x1015@(19,0) · 바뀐 때 없음 · 맞춤 2번 · 끝 1788x1008@(4,0) · 7.6초' },
  @{ Note = '창이 안 바뀜 · 살펴보는 동안 입력 하나'; Plan = @{ After = '1272x717@(100,50)' }; Do = { Add-WorldEvent -At 7 -Touch }; New = '2.64초 뒤 1272x717@(100,50)'; Touched = $true; Line = $sameLine },
  @{ Note = '창이 안 바뀜 · 살펴본 뒤 쉬는 사이 입력 하나'; Plan = @{ After = '1272x717@(100,50)' }; Do = { Add-WorldEvent -At 8.4 -Touch }; New = '2.64초 뒤 1272x717@(100,50)'; Touched = $true; Line = $sameLine },
  @{ Note = '창이 안 바뀜 · 입력 하나 뒤 다른 창이 덮었다 걷힘 (그 입력을 잊지 않음)'; Plan = @{ After = '1272x717@(100,50)' }; Do = { Add-WorldEvent -At 7 -Touch; Add-WorldEvent -At 8 -Do { Open-UserWindow }; Add-WorldEvent -At 12 -Do { Close-Covers } }
    New = '6.64초 뒤 1272x717@(100,50)'; Ledger = '6 · 0 · 2'; Touched = $true; Line = $sameLine },
  # 다른 창 · 최소화
  @{ Note = '다른 창에 가려진 채 넘어옴 · 손은 한참 앞에 뗌 (맞춘 뒤 곧바로 올림)'; Do = { Add-WorldEvent -At 5 -Do { Open-UserWindow } }; Fit = $flatFit; New = '3.8초 뒤 1788x1008@(19,0)'; Ledger = '3.16 · 0 · 2'; Line = $flatLine
    Log = "모의 실패() ⏎ 모의 복구 ⏎ $flatFitLog ⏎ $watchLine$flatLine ⏎ [안내] 다른 창(chrome)이 게임을 가려 게임을 앞으로 올렸습니다" },
  @{ Note = '가려 두고 다른 창에 10초 글을 씀 (1분 뒤 올린 다음 맞춤)'; Do = { Add-WorldEvent -At 5 -Do { Open-UserWindow }; Add-Hands -From 5 -To 16 }; Fit = '77.45초 1788x1008@19,0'; New = '72.6초 뒤 1788x1008@(19,0)'; Ledger = '71.96 · 0 · 1.8'; Touched = $true
    Line = $flatLine.Replace('2.0초', '72.0초') },
  @{ Note = '넘어오며 창이 커져 옆의 창과 겹침 · 5초 앞에 만짐'; Do = { Add-WorldEvent -At 6 -Do { Open-UserWindow }; Add-Hands -From 0 -To 1 }; Fit = $flatFit; New = '56.8초 뒤 1788x1008@(19,0)'; Ledger = '56.16 · 0 · 2'; Line = $flatLine },
  @{ Note = '끊기 앞부터 덮여 있어 기다리던 중에 넘어옴'; Do = { Add-WorldEvent -At 1 -Do { Open-UserWindow }; Add-Hands -From 0 -To 2 }; Fit = '65.01초 1788x1008@19,0'; New = '60.36초 뒤 1788x1008@(19,0)'; Serial = 2; Ledger = '64.16 · 0 · 2'; Line = $flatLine },
  @{ Note = '최소화된 채 넘어옴 · 20초 뒤 사용자가 되살림'; Plan = @{ Idle = 10 }; Do = { Add-WorldEvent -At 5 -Do $hideGame; Add-WorldEvent -At 26 -Do $showGame -Touch }; Fit = '28.78초 1788x1008@19,0'; New = '23.93초 뒤 1788x1008@(19,0)'
    Serial = 2; Ledger = '23.8 · 2 · 1.8'; Touched = $true; Line = $flatLine.Replace('2.0초', '2.8초') },
  @{ Note = '최소화된 채 넘어옴 · 아무도 안 만짐 (1분 뒤 되살린 다음 맞춤)'; Plan = @{ Idle = 10 }; Do = { Add-WorldEvent -At 5 -Do $hideGame }; Fit = '52.94초 1788x1008@19,0'; New = '48.29초 뒤 1788x1008@(19,0)'; Serial = 2; Ledger = '48.16 · 0 · 2'; Line = $flatLine },
  @{ Note = '살펴보는 사이 최소화됨 (남겨 두었다가 되살린 뒤 처음부터 살펴봄)'; Do = { Add-WorldEvent -At 6.6 -Do $hideGame }; Fit = '9.26초 1788x1008@19,0'; New = '4.61초 뒤 1788x1008@(19,0)'; Serial = 2; Ledger = '3.56 · 0 · 2.4'; Line = $flatLine
    Log = "모의 실패() ⏎ 모의 복구 ⏎ [안내] 게임 창이 최소화되어 있어 게임을 앞으로 올렸습니다 ⏎ $flatFitLog ⏎ $watchLine$flatLine" },
  @{ Note = '살펴보는 사이 최소화됨 · 15초 뒤 저절로 되살아남'; Plan = @{ Idle = 10 }; Do = { Add-WorldEvent -At 6.6 -Do $hideGame; Add-WorldEvent -At 21 -Do $showGame }; Fit = '23.1초 1788x1008@19,0'; New = '18.45초 뒤 1788x1008@(19,0)'
    Serial = 2; Ledger = '17.4 · 0 · 2.4'; Line = $flatLine },
  @{ Note = '살펴보는 사이 창 좌표를 2.5초 못 읽음 (던지지 않고 이어 감)'; Do = { Add-WorldEvent -At 6.5 -Do { $script:world.State = 2; [HoneyNogiInput]::WindowReadable = $false }; Add-WorldEvent -At 9 -Do { $script:world.State = 0; [HoneyNogiInput]::WindowReadable = $true } }
    New = '3.99초 뒤 1908x1015@(19,0)'; Ledger = '3 · 0 · 2'; Line = '처음 1908x1015@(19,0) · 바뀐 때 0.4초 · 맞춤 0번 · 끝 측정 불가 · 2.0초' },
  # 넘어온 것을 아는 길
  @{ Note = '끊김 없이 넘어옴'; Plan = @{ LostAt = $null }; Fit = '7.04초 1788x1008@19,0'; New = '2.39초 뒤 1788x1008@(19,0)'; Line = $flatLine; Log = "$seenOnConsole ⏎ $flatFitLog ⏎ $watchLine$flatLine" },
  @{ Note = '판을 시작할 때 접속 이름을 못 읽음 · 처음부터 본체'; Plan = @{ From = ''; LostAt = $null; ConsoleAt = 0; AreaAt = 0; After = '1272x717@(100,50)' }; New = '2.41초 뒤 1272x717@(100,50)'; Line = $sameLine },
  # 안 맞추는 때
  @{ Note = '처음부터 본체'; Plan = @{ From = 'console'; LostAt = $null; ConsoleAt = 0; AreaAt = 0; After = '1272x717@(100,50)' }; New = '0초 뒤 1272x717@(100,50)'; Serial = 0; Ledger = '0 · 0 · 0' },
  @{ Note = '다른 원격으로 다시 이음'; Plan = @{ To = 'rdp-tcp#3' }; New = '0.23초 뒤 1908x1015@(19,0)'; Serial = 0; Ledger = '0 · 0 · 0' },
  @{ Note = '설정에서 창 맞춤을 꺼 둠'; Plan = @{ Fit = $false }; New = '0.23초 뒤 1908x1015@(19,0)'; Serial = 0; Ledger = '0 · 0 · 0' },
  @{ Note = '우리 클릭 뒤의 확인 고리 안 (일을 남겨 둠)'; Do = { $script:coverConfirmWindow = $true }; New = '0.23초 뒤 1908x1015@(19,0)'; Serial = 0; Ledger = '0 · 0 · 0'; Pending = $true },
  @{ Note = '멈추기 앞에 진단을 모으는 중 (일을 남겨 둠)'; Do = { $script:coverWaitSuspended = $true }; New = '0.23초 뒤 1908x1015@(19,0)'; Serial = 0; Ledger = '0 · 0 · 0'; Pending = $true }
)
$stateText = '창 맞춤 [{0}] · 새 그림 {1} · {2} · 장부 {3} · 맞출 일 {4} · 만짐 표시 {5} · 안 치운 그림 {6}'
foreach ($row in $handoverRows) {
  $given = @{}
  foreach ($key in 'Plan', 'Do') { if ($row.ContainsKey($key)) { $given[$key] = $row[$key] } }
  $seen = Invoke-Handover @given
  $serial = $(if ($row.ContainsKey('Serial')) { $row.Serial } else { 1 })
  Check-Equal "다 $($row.Note)" ($stateText -f (Get-FitText), $(if ($seen.Threw) { $seen.Threw } else { $seen.New }), $seen.Serial, $seen.Ledger, $script:windowFitPending, (Get-TouchText), $seen.Left) `
    ($stateText -f $row.Fit, $row.New, "판독 +$serial · 끊김 +0 · 물림 $($serial -gt 0)", $(if ($row.Ledger) { $row.Ledger } else { '2 · 0 · 2' }), [bool]$row.Pending, $(if ($row.Touched) { '만졌을 수 있음' } else { '그대로' }), '돌려준 것만')
  Check-Equal "다 $($row.Note) - [진단] 줄" (Get-WatchLines) $(if ($row.Line) { $watchLine + $row.Line } else { '' })
  if ($row.Log) { Check-Equal "다 $($row.Note) - 로그 전체" (Get-LogText) $row.Log }
}
$seen = Invoke-Handover
Check-Equal '다 다시 찍을 때는 자리와 크기도 맞춘 뒤의 창으로 셈함 (기준 100,60 의 40x20)' (@($script:shots[-2, -1] | ForEach-Object { "$($_.Place) 의 $($_.Crop)" }) -join ' → ') `
  '1908x1015@(19,0) 의 169,85 60x28 → 1788x1008@(19,0) 의 160,84 56x28'
Check-Equal '다 맞춘 뒤 다시 찍기 전에 커서를 치움' $script:parks 1
$seen = Invoke-Handover -Do { Add-WorldEvent -At 7 -Do { $script:world.State = 2; $script:world.Gone = $true; [HoneyNogiInput]::WindowReadable = $false } }
Check-Equal '다 살펴보는 사이 게임이 꺼짐: 오류(코드 1)가 아니라 정상 정지(코드 4)' "$($seen.Threw) · 창 맞춤 [$(Get-FitText)] · 안 치운 그림 $($seen.Left) · $($script:worldLogs[-1].StartsWith('[완료] 게임 프로세스가 종료되어'))" "던짐 '멈춤 4' · 8.64초 · 창 맞춤 [] · 안 치운 그림 없음 · True"
$seen = Invoke-Handover -Until 20 -Do {
  Add-WorldEvent -At 10 -Do { $script:nowStation = 'rdp-tcp#1'; Set-WorkArea '2560x1392' }
  Add-WorldEvent -At 14 -Do { $script:nowStation = 'console'; Set-WorkArea '1920x1008' }
}
Check-Equal '다 본체 → 10초에 원격 → 14초에 다시 본체: 두 번째도 살펴봄 (맞출 것은 없음)' "창 맞춤 [$(Get-FitText)] · 판독 +$($seen.WholeSerial) · 장부 $($seen.WholeLedger) · $(Get-LogText)" `
  "창 맞춤 [$flatFit] · 판독 +2 · 장부 4 · 0 · 4 · 모의 실패() ⏎ 모의 복구 ⏎ $flatFitLog ⏎ $watchLine$flatLine ⏎ $seenOnRemote ⏎ $seenOnConsole ⏎ ${watchLine}처음 1788x1008@(19,0) · 바뀐 때 없음 · 맞춤 0번 · 끝 1788x1008@(19,0) · 2.0초"

# ── 라. 색 읽기 ──
# 색 읽기는 접속 이름을 보지 않습니다 (한 자리를 수십 번 읽음). 글자 읽기가 이미 넘어온 것을 알고 일을 남겨 둔 때만 맞추고, 그 앞에 읽은 색은 버리고 자리부터 다시 셈해 읽습니다
function Invoke-ColorReads {
  # 납작해진 창에서 색을 Times 번 읽음 → '마지막 색을 찍은 차례와 창 · 찍은 점 · 찍은 수 · 창 맞춤 · 맞출 일 · 판독 번호'
  param([bool]$Pending, [int]$Times = 1)
  Reset-World -Front
  $script:world.CursorAway = $true
  Set-WorkArea '1920x1008'; Set-GameWindow '1908x1015@(19,0)'
  $script:shots = @(); $script:pictures = @(); $script:screenDark = $false
  $script:windowStationName = $(if ($Pending) { 'console' } else { 'rdp-tcp#0' }); $script:nowStation = 'console'; $script:windowFitPending = $Pending
  for ($count = 1; $count -le $Times; $count++) { $color = Get-GamePixel -Game $fakeGame -ReferenceX 640 -ReferenceY 360 }
  return ('{0}번째 {1} 의 {2} · 찍기 {3} · 창 맞춤 [{4}] · 맞출 일 {5} · 판독 +{6}' -f $color.R, $script:shots[$color.R - 1].Place, $script:shots[$color.R - 1].Crop, $script:shots.Count, (Get-FitText), $script:windowFitPending, ($script:captureFailSerial - 7))
}
Check-Equal '라 맞출 일이 남아 있음: 맞춘 뒤의 창에서 다시 읽은 색' (Invoke-ColorReads -Pending $true) '2번째 1788x1008@(19,0) 의 919,506 1x1 · 찍기 2 · 창 맞춤 [1.06초 1788x1008@19,0] · 맞출 일 False · 판독 +1'
Check-Equal '라 넘어왔지만 글자 읽기가 아직 모름: 색 읽기는 맞추지 않음' (Invoke-ColorReads -Pending $false) '1번째 1908x1015@(19,0) 의 979,510 1x1 · 찍기 1 · 창 맞춤 [] · 맞출 일 False · 판독 +0'
Check-Equal '라 63번 읽어도 한 번만 맞춤' (Invoke-ColorReads -Pending $true -Times 63) '64번째 1788x1008@(19,0) 의 919,506 1x1 · 찍기 64 · 창 맞춤 [1.06초 1788x1008@19,0] · 맞출 일 False · 판독 +1'

# ── 마. 넘어왔나 4 · 창 모양 6 · 손 3 = 72 ──
# 안 넘어왔거나 원격으로 간 것은 창이 어긋나 있어도 안 맞추고, 이 일 때문에 오르는 번호와 장부가 없음. 번호와 장부는 9초 넘게까지 읽은 전체에서 셈 (번호는 화면이 끊겨 오른 것을 뺌)
$arrivals = [ordered]@{
  '안 넘어옴' = @{ To = 'rdp-tcp#0'; LostAt = $null }
  '끊겼다 본체로' = @{}
  '끊김 없이 본체로' = @{ LostAt = $null }
  '본체에서 원격으로' = @{ From = 'console'; To = 'rdp-tcp#1' }
}
$shapes = [ordered]@{
  '창 그대로' = @{ Plan = @{ After = '1272x717@(100,50)' }; Fit = '' }
  '이미 납작함' = @{ Plan = @{}; Fit = '1788x1008@19,0' }
  '0.6초 뒤 납작해짐' = @{ Plan = @{ ChangeAt = 6.6 }; Fit = '1788x1008@19,0' }
  '848x478' = @{ Plan = @{ After = '848x478@(19,0)'; Area = '1920x1032' }; Fit = '1272x717@19,0' }
  '1276x719' = @{ Plan = @{ After = '1276x719@(19,0)'; Area = '1920x1032' }; Fit = '' }
  '1024x577' = @{ Plan = @{ After = '1024x577@(19,0)'; Area = '1920x1032' }; Fit = '1272x717@19,0' }
}
$hands = [ordered]@{
  '안 만짐' = { }
  '4초 만짐' = { Add-Hands -From 5.5 -To 10 }
  '가려 두고 다른 창' = { Add-WorldEvent -At 5 -Do { Open-UserWindow }; Add-Hands -From 5 -To 16 }
}
# '넘어왔나 · 손' → '맞출 것이 있을 때 / 없을 때' 의 판독 번호 | 총 · 손댐 · 창 확인
$wanted = @{
  '안 넘어옴 · 안 만짐' = '0 | 0 · 0 · 0', '0 | 0 · 0 · 0'
  '안 넘어옴 · 4초 만짐' = '0 | 0 · 0 · 0', '0 | 0 · 0 · 0'
  '안 넘어옴 · 가려 두고 다른 창' = '1 | 72.16 · 0 · 0', '1 | 72.16 · 0 · 0'
  '끊겼다 본체로 · 안 만짐' = '1 | 2 · 0 · 2', '1 | 2 · 0 · 2'
  '끊겼다 본체로 · 4초 만짐' = '1 | 7.8 · 6 · 1.8', '1 | 2 · 0 · 2'
  '끊겼다 본체로 · 가려 두고 다른 창' = '1 | 71.96 · 0 · 1.8', '1 | 71.16 · 0 · 2'
  '끊김 없이 본체로 · 안 만짐' = '1 | 2 · 0 · 2', '1 | 2 · 0 · 2'
  '끊김 없이 본체로 · 4초 만짐' = '1 | 7.8 · 6 · 1.8', '1 | 2 · 0 · 2'
  '끊김 없이 본체로 · 가려 두고 다른 창' = '2 | 74.16 · 0 · 2', '2 | 74.16 · 0 · 2'
  '본체에서 원격으로 · 안 만짐' = '0 | 0 · 0 · 0', '0 | 0 · 0 · 0'
  '본체에서 원격으로 · 4초 만짐' = '0 | 0 · 0 · 0', '0 | 0 · 0 · 0'
  '본체에서 원격으로 · 가려 두고 다른 창' = '1 | 71.16 · 0 · 0', '1 | 71.16 · 0 · 0'
}
$combos = 0
foreach ($arrival in $arrivals.Keys) {
  foreach ($shape in $shapes.Keys) {
    foreach ($hand in $hands.Keys) {
      $combos++
      $plan = @{} + $arrivals[$arrival]
      foreach ($key in $shapes[$shape].Plan.Keys) { $plan[$key] = $shapes[$shape].Plan[$key] }
      $seen = Invoke-Handover -Plan $plan -Do $hands[$hand] -Until 9.01
      $fit = $(if ($arrival -like '*본체로') { $shapes[$shape].Fit } else { '' })
      $counts = $wanted["$arrival · $hand"][$(if ($shapes[$shape].Fit) { 0 } else { 1 })]
      $end = $(if ($fit) { $fit -replace '@(.+)$', '@($1)' } elseif ($shapes[$shape].Plan.After) { $shapes[$shape].Plan.After } else { '1908x1015@(19,0)' })
      Check-Equal "마 $arrival · $shape · $hand" ('[{0}] · 끝 {1} · {2} | {3} · 맞출 일 {4}{5}' -f ((Get-FitText) -replace '[\d.]+초 ', ''), (Get-WindowPlace), $seen.WholeSerial, $seen.WholeLedger, $script:windowFitPending, ($seen.Threw + $seen.WrongCrop)) `
        "[$fit] · 끝 $end · $counts · 맞출 일 False"
    }
  }
}
Check-Equal '마 돌린 꼴의 수' $combos 72

# ── 바. 미뤄 둔 일은 벗어난 뒤 첫 읽기에서 ──
foreach ($hold in @(
    @{ Name = '우리 클릭 뒤의 확인 고리'; On = { $script:coverConfirmWindow = $true }; Off = { $script:coverConfirmWindow = $false } },
    @{ Name = '진단을 모으는 중'; On = { $script:coverWaitSuspended = $true }; Off = { $script:coverWaitSuspended = $false } })) {
  $seen = Invoke-Handover -Until 12 -Do { . $hold.On; Add-WorldEvent -At 8 -Do $hold.Off }
  Check-Equal "바 $($hold.Name) → 8초에 벗어남: 그 앞에서는 안 맞추고, 벗어난 뒤 첫 읽기에서 1초를 본 다음 맞춤" "[$(Get-FitText)] · 판독 +$($seen.WholeSerial) · 장부 $($seen.WholeLedger) · 맞출 일 $($script:windowFitPending)" `
    '[9.11초 1788x1008@19,0] · 판독 +1 · 장부 2 · 0 · 2 · 맞출 일 False'
}
$seen = Invoke-Handover -Plan @{ Idle = 10 } -Until 12 -Do { $script:coverConfirmWindow = $true; Add-WorldEvent -At 6.5 -Do { Open-UserWindow }; Add-WorldEvent -At 9 -Do { Close-Covers } }
Check-Equal '바 확인 고리 안에서 가려졌다 걷힘: 걷히기만 기다리고 창은 그대로 · 일은 남음' "[$(Get-FitText)] · 끝 $(Get-WindowPlace) · 판독 +$($seen.WholeSerial) · 장부 $($seen.WholeLedger) · 맞출 일 $($script:windowFitPending)" `
  '[] · 끝 1908x1015@(19,0) · 판독 +1 · 장부 3 · 0 · 0 · 맞출 일 True'

# ── 사. 배선 ──
$workerCode = Remove-SourceComments $workerAst.Extent.Text
Check-Equal '배선: 창을 옮기는 줄은 워커에 하나 (맞추는 함수 안)' ('{0} · {1}' -f [regex]::Matches($workerCode, '::MoveWindow\(').Count, [regex]::Matches((Remove-SourceComments (Get-WorkerFunctionText 'Invoke-GameWindowFit')), '::MoveWindow\(').Count) '1 · 1'
foreach ($name in @('Invoke-GameWindowFit') + $handoverFunctions) {
  $raising = $(if ($missingFunctions -contains $name) { '함수가 없음' } else { [regex]::Matches((Remove-SourceComments (Get-WorkerFunctionText $name)), 'Focus-Game|SetForegroundWindow|SetWindowPos|ShowWindow').Count })
  Check-Equal "배선: $name 은 게임을 앞으로 올리지 않음 (올리는 것은 기다리는 함수가)" $raising 0
}
function Get-OwnerName {
  param($Node)
  $parent = $Node.Parent
  while ($parent -and $parent -isnot [System.Management.Automation.Language.FunctionDefinitionAst]) { $parent = $parent.Parent }
  return $(if ($parent) { $parent.Name } else { '맨 바깥' })
}
function Get-CallOwners {
  # 그 함수를 부르는 곳을 이름 차례로: '함수 몇 번 · …'
  param([string]$Command)
  $owners = @($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq $Command }, $true) | ForEach-Object { Get-OwnerName $_ })
  return (@($owners | Group-Object | Sort-Object Name | ForEach-Object { "$($_.Name) $($_.Count)" }) -join ' · ')
}
function Get-AssignText {
  # 그 변수에 적는 곳을 소스 차례로: '함수: 적는 값 / …'
  param([string]$Variable)
  return (@($workerAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.AssignmentStatementAst] -and $node.Left.Extent.Text -eq $Variable }, $true) |
        ForEach-Object { '{0}: {1}' -f (Get-OwnerName $_), $_.Right.Extent.Text }) -join ' / ')
}
Check-Equal '배선: 넘어온 뒤 살펴보는 함수를 부르는 곳은 읽는 입구 하나' (Get-CallOwners 'Invoke-WindowFitAfterHandover') 'Wait-GameUncoveredForRead 1'
Check-Equal '배선: 창을 맞추는 함수를 부르는 곳 (묻기 1 · 맞춤 1 · 판 시작 1)' (Get-CallOwners 'Invoke-GameWindowFit') 'Invoke-WindowFitAfterHandover 2 · 맨 바깥 1'
Check-Equal '배선: 맞출 일을 켜는 줄은 하나 · 끄는 것은 살펴보기를 마친 자리' (Get-AssignText '$script:windowFitPending') "맨 바깥: `$false / Register-CaptureSuccess: (`$currentStation -like 'Console*') / Invoke-WindowFitAfterHandover: `$false"
Check-Equal '배선: 창 확인 장부에 더하는 곳은 하나' (Get-AssignText '$script:windowFitTotalMs') '맨 바깥: [double]0 / Invoke-WindowFitAfterHandover: [double]$script:windowFitTotalMs + $watchMs'
$stationCode = Remove-SourceComments (Get-WorkerFunctionText 'Get-SessionStationName')   # 위에서는 이 함수를 가짜로 바꿔 돌리므로 소스의 글로 봄
Check-Equal '배선: 접속 이름은 지금 접속(-1)의 이름(6)을 물어 유니코드 글로 읽음' ('{0} · {1}' -f [regex]::Matches($stationCode, [regex]::Escape('[IntPtr]::Zero, -1, 6,')).Count, [regex]::Matches($stationCode, 'PtrToStringUni\(').Count) '1 · 1'

if ($fails -gt 0) { "FAIL $fails" }
exit $fails
